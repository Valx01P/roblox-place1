-- ModuleScript → ServerScriptService.Server.Vehicles.FreeCar
-- Free-roam cars any night can put down (Night 4's camp roads first). The server owns the motion:
-- Sim steps every car each Heartbeat over the real world (raycasts for the wheels, blockcasts for
-- the body), and rigid aligns carry the model there with the server owning its physics, so every
-- client sees it glide (Night 1's wagon trick). Parked (stopped, nothing pressed), it's anchored
-- and solid; moving, its colliders are off and the sim keeps it out of everything.
--
--   local FreeCar = require(ServerScriptService.Server.Vehicles.FreeCar)
--   FreeCar.init(Game)
--   local car = FreeCar.spawn(template, at, { group = "Night4", respawnPoints = { ... } })
--   night.onRequest = function(player, action, value) FreeCar.onRequest(player, action, value) end
--   night.onPlayerDied → FreeCar.onPlayerDied(player) · night cleanup → FreeCar.stopAll("Night4")
--
-- The driver's client sends Net.Request:FireServer("Drive", { car = true, throttle, steer, brake,
-- horn, lights, exit }) (a table, so it's never Night 1's plain number). Into deep water: it
-- floats a moment and goes down; whoever's still inside drowns through the normal death flow.
-- Getting out is at any speed: out of a moving car it's a jump (Vehicles.Car.Bail), and the car
-- rolls on with nobody at the wheel until it stops or hits something, the jumper's doing all the way.
-- Everything clients need (sound, wheels, camera, HUD) is in model attributes + "FreeCar" events
-- (Net.Event:FireAllClients("FreeCar", sub, model, ...)); see Client.Vehicles.FreeCar.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Rig = require(script.Rig)
local Sim = require(script.Sim)
local Harm = require(script.Parent.Parent.Harm) -- (who a car knocks flat or throws: friendly fire)

local T = Vehicles.Car
local W = Vehicles.Water
local N = Vehicles.Noise
local F = Vehicles.Fuel

local TAG = "FreeCar"
local RIDER_GROUP = "FreeCarRider"
local PARK_AFTER = 0.6 -- still this long with nothing pressed: anchored
local INPUT_TIMEOUT = 2 -- no packets from the driver this long: hands off
local SINK_NOTIFY_AFTER = 6 -- onSink by now even if it never settles
local WARM = Color3.fromRGB(255, 200, 120)

local FreeCar = {}

-- Creatures (Minions kinds) a car can't run down: it hits them like a wall and they throw it
-- (hurl). The teacher (any Monster model) is one too.
local BIG = { Bigfoot = true }
local SMASH_SPEED = 8 -- studs/s: faster than this, glass in the way (CarSmash / CareerWindow) breaks
local FLOOR_STEP = 0.5 -- studs over a wheel: ground this much higher is a step up (world.ground asks if it's a floor)
local FLOOR_DROP = 0.8 -- studs under a wheel: ground this much lower, or none, and a floor's looked for over the probe...
local FLOOR_OVER = 2.4 -- ...this far up from its top
local KILL_SPEED = 26 -- studs/s: a person hit this fast is killed, slower only knocked flat
local RUN_SPEED = 9 -- studs/s: over this a car knocks a person flat (pedestrians), and runs a bystander down (isIgnorable)
local HURL_COOLDOWN = 2.5
local HURL_SOFT = 3 -- s after a creature throws a car: nothing it lands on or into takes anything off it
-- FreeCar.onSmash(fn(part, carModel, speed, driver?)): a night that has breakable glass (Career's
-- Handling) breaks it; with nothing registered glass is just a wall. FreeCar.onBigHit(fn(model,
-- carModel)): a night's monsters react to being driven into (a roar, a swing).
local smashHandlers: { (BasePart, Model, number, Player?) -> () } = {}
local bigHitHandlers: { (Model, Model) -> () } = {}
-- FreeCar.onKnock(fn): something solid in a moving car's way that a night says gives (Career/Ram:
-- street furniture knocked down, a building's wall broken in). world.knock, further down, has what
-- it costs the car.
local knockHandlers: {
	(
		BasePart,
		Model,
		Vector3,
		Vector3,
		number,
		Player?,
		boolean?
	) -> (number?, number?, number?, boolean?, boolean?)
} =
	{}
-- FreeCar.onSoft(fn(part) -> boolean): something solid a night says is soft (Career/Ram: a fence,
-- a lamp post, a little thing in a yard). It's a wall still, the car stops against it with a
-- crash's bounce and sound, but it takes nothing off the car and can't blow it. Asked only with
-- Shared.Vehicles.Wreck.SoftWear off.
local softHandlers: { (BasePart) -> boolean } = {}
local floorHandlers: { (BasePart, number?) -> (boolean, number?) } = {}
-- Wear and wrecks (opt-in: FreeCar.setDamage(group, cfg), or the spawn opts hp / explodeSpeed).
-- FreeCar.onExplode(fn(car, pos, speed, dead, driver?)): a night's own part of a car going up.
type DamageCfg = { hp: number?, explodeSpeed: number? }
local damageCfg: { [string]: DamageCfg } = {}
local explodeHandlers: { (any, Vector3, number, { Player }, Player?, Player?) -> () } = {}

export type Opts = {
	group: string,
	parent: Instance?,
	maxSpeed: number?,
	-- top speed multiplier per material (replaces Shared.Vehicles.Surfaces' speed), or one number: the
	-- top speed on grass, every other loose surface scaled to match (0.6 = the defaults)
	offroadMult: ({ [Enum.Material]: number } | number)?,
	fuel: number?, -- 0..1; nil = it never runs dry
	engineOn: boolean?,
	locked: boolean?,
	respawnPoints: { CFrame }?,
	noiseScale: number?,
	onSink: ((car: Car, occupants: { Player }) -> ())?,
	onCrash: ((car: Car, speed: number) -> ())?,
	onBoard: ((car: Car, player: Player, seat: number) -> ())?,
	onLeave: ((car: Car, player: Player) -> ())?,
	-- (additions)
	canStart: ((car: Car, player: Player) -> (boolean, string?))?, -- turning the key: false = it won't
	lights: boolean?, -- headlights on from the start
	hp: number?, -- wear: crashes, bumps, bodies and glass take it down; at 0 the engine's done
	explodeSpeed: number?, -- studs/s: a crash into something solid this fast and it goes up
	onExplode: ((car: Car, pos: Vector3, speed: number, dead: { Player }, driver: Player?) -> ())?,
	onWreck: ((car: Car) -> ())?, -- (hp ran out: it coasts to a stop and won't start again)
	-- Someone tried a locked door: true = handled (no rattle, no "It's locked."); a string = the
	-- rattle, and that said instead.
	onLocked: ((car: Car, player: Player, seat: number) -> (boolean | string)?)?,
	-- A player's weapon hit it (before the damage lands): `amount`, who. (Career/Parked: a bat
	-- through a locked car's window.)
	onWeaponHit: ((car: Car, amount: number, by: Player?) -> ())?,
	-- `template` itself becomes the car (no copy of it: the model that's out there already, rigged
	-- where it stands and moved to `parent`). It's the car's from then on: destroy() takes it.
	-- (Career/Cops: a police car driven off.)
	adopt: boolean?,
}

export type Car = {
	Model: Model,
	id: number,
	group: string,
	board: (player: Player, seat: number?) -> boolean,
	unboard: (player: Player) -> (),
	eject: (player: Player, at: CFrame?) -> (),
	occupants: () -> { Player },
	driver: () -> Player?,
	setEngine: (on: boolean) -> (),
	crank: () -> (),
	engineOn: () -> boolean,
	setFuel: (f: number) -> (),
	fuel: () -> number,
	setLocked: (on: boolean) -> (),
	setLights: (on: boolean) -> (),
	speed: () -> number,
	velocity: () -> Vector3, -- (the sim's: the body's AssemblyLinearVelocity reads zero under the rigid aligns)
	position: () -> Vector3,
	teleport: (cf: CFrame) -> (),
	setEnabled: (on: boolean) -> (),
	destroy: () -> (),
	-- (additions)
	seatOf: (player: Player) -> number?,
	isSinking: () -> boolean,
	lightsOn: () -> boolean,
	isLocked: () -> boolean,
	isEnabled: () -> boolean,
	hp: () -> number?, -- 0..1 (nil: it doesn't wear)
	hpMax: () -> number?,
	damage: (amount: number, weapon: boolean?, by: Player?, what: string?) -> (),
	spared: (what: string, amount: number, by: Player?) -> (), -- (Wreck.OnlyAttacks: the log's)
	log: () -> { any },
	lit: () -> any,
	douse: () -> (),
	gapTo: (pos: Vector3) -> number,
	explode: (speed: number?) -> (),
	isWrecked: () -> boolean,
	isBurnt: () -> boolean,
}

type Rider = { car: any, seat: number, char: Model?, died: RBXScriptConnection? }

local Game: any = nil
local inited = false
local cars: { any } = {}
local riders: { [Player]: Rider } = {}
local playerList: { Player } = {}
local nextId = 0

-- Helpers ------------------------------------------------------------------------------------------

local function clampNum(v: any, lo: number, hi: number): number
	if typeof(v) ~= "number" or v ~= v then
		return 0
	end
	return math.clamp(v, lo, hi)
end

local function round(v: number, step: number): number
	return math.floor(v / step + 0.5) * step
end

local function bodyOf(player: Player): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	if not c then
		return nil, nil, nil
	end
	return c, c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function canAct(player: Player): boolean
	local st = player:GetAttribute("Status")
	return (st == nil or st == "Alive" or st == "Lobby")
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("Ragdoll")
end

local function notify(player: Player, text: string)
	Net.Event:FireClient(player, "Notify", text, WARM)
end

local function fire(sub: string, c: any, a: any?, b: any?, d: any?)
	Net.Event:FireAllClients("FreeCar", sub, c.model, a, b, d)
end

-- Whose doing it is, what the car does: whoever's at the wheel, else whoever jumped out from behind
-- it while it's still rolling (c.jumper: bail sets it, stepCar drops it once it's stopped or
-- somebody else has the wheel). The noise, the run-down, the broken glass, the blast: theirs.
local function driverOf(c: any): Player?
	return c.seatPlayers[1] or c.jumper
end

-- (`kind`: "Engine", a car running, rolling, sounding its horn: nobody's business in a town at
-- night; "Crash", one that's hit something, which is (the scooter's crash is a "Crash" too).)
local function noise(c: any, radius: number, who: Player?, kind: string?)
	if Game and Game.Noise then
		Game.Noise.emit(c.rig.Root.Position, radius * c.noiseScale, kind or "Engine", who)
	end
end

-- Hitting something solid-feeling at speed (a body, a creature, a shop window): the full crash,
-- not just the thud. At most one every IMPACT_GAP a car, so ploughing through a crowd doesn't
-- stack them.
local IMPACT_GAP = 0.35
local function impact(c: any, pos: Vector3, speed: number)
	local now = os.clock()
	if speed < T.CrashSpeed or now - (c.impactT or 0) < IMPACT_GAP then
		return
	end
	c.impactT = now
	fire("Crash", c, pos, math.max(speed, 24))
	noise(c, N.Crash, driverOf(c), "Crash")
end

local function callback(fn: any, ...: any)
	if typeof(fn) == "function" then
		task.spawn(fn, ...)
	end
end

local function setAttr(c: any, key: string, value: any)
	if c.attrs[key] ~= value then
		c.attrs[key] = value
		c.model:SetAttribute(key, value)
	end
end

local function setGroup(char: Model, group: string)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

local function flatten(cf: CFrame): CFrame
	return Sim.poseOf(cf.Position, Sim.yawOf(cf), 0, 0)
end

-- The world, as Sim sees it --------------------------------------------------------------------------
-- Cars and players' characters are never obstacles (cars meet in Sim.overlap, people get knocked
-- over), and neither is small or loose clutter: a can on the road, a kicked box, a lantern. Trees,
-- rocks, buildings, fences, the monster: solid. (CarSolid / CarIgnore attributes override.) A
-- burnt-out shell is no car any more: its hull (WreckHull, CarSolid) is a wall like any other.

local groundParams = RaycastParams.new() -- parts + terrain
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true
groundParams.RespectCanCollide = true
local partsParams = RaycastParams.new() -- parts only
partsParams.FilterType = Enum.RaycastFilterType.Exclude
partsParams.IgnoreWater = true
partsParams.RespectCanCollide = true
local terrainParams = RaycastParams.new() -- terrain only
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.IgnoreWater = true
local waterParams = RaycastParams.new() -- terrain, water included
waterParams.FilterType = Enum.RaycastFilterType.Include
waterParams.IgnoreWater = false
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Exclude
overlapParams.RespectCanCollide = true

local filterDirty = true
local ignorable: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local downForNow: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- A floor a car's body rides over (a night's, FreeCar.onFloor: isFloor): out of the body's sweeps,
-- and ground to the wheels still.
local overFloor: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local world = {}

local function isIgnorable(part: BasePart): boolean
	local known = ignorable[part]
	if known ~= nil then
		return known
	end
	local v: boolean
	if part:GetAttribute("CarSolid") then
		v = false
	elseif part:GetAttribute("CarIgnore") then
		v = true
	else
		local model = part:FindFirstAncestorOfClass("Model")
		local kind = model and model:GetAttribute("Minion")
		-- A body on the road (a dead bystander or creature, the teacher dead or shot down) is
		-- driven over, not a wall. Someone alive isn't cached: they can die.
		local dead = model ~= nil
			and (
				model:GetAttribute("BystanderDead") == true
				or model:GetAttribute("Dead") == true
				or model:GetAttribute("Downed") == true
				or (kind ~= nil and model:GetAttribute("MinionState") == "Dead")
			)
		-- (A creature is run down, not a wall: creatures() knocks it dead. The teacher and Bigfoot
		-- are something to hit, and they throw the car: hurl.)
		local runDown = kind ~= nil and not BIG[kind]
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		-- (A night's bystander on their feet, in the way of the car being stepped, and it's going
		-- fast enough to knock them flat: run down, as a player is (pedestrians), not a wall.
		-- Wreck.RunDown. Asked again every time: slower, they're a wall. And one who's down, knocked
		-- out where the car left them (BystanderDown, till they get up): a body on the road, driven
		-- over at any speed, to the wheels as to the body. Seen in Studio: the homeowner it had run
		-- down lay against its tail, and it couldn't back off the lawn, 6 s on the pedal.)
		if model ~= nil and not dead and Vehicles.Wreck.RunDown and model:GetAttribute("Bystander") ~= nil then
			local c = (world :: any).by
			if model:GetAttribute("BystanderDown") == true or (c and c.sim.vel.Magnitude > RUN_SPEED) then
				downForNow[part] = true
				return true
			end
		end
		local through = dead or runDown or (model ~= nil and model:GetAttribute("CarIgnore") == true)
		if through then
			v = true
		elseif humanoid then
			v = false
		else
			local s = part.Size
			local m = math.max(s.X, s.Y, s.Z)
			v = m < 1.25 or (s.X * s.Y * s.Z < 2.5 and m < 3) or (not part.Anchored and m < 4)
		end
		-- (Alive, or down for now: the teacher shot down, Bigfoot playing dead. They get up, so
		-- they're asked again next time, not cached as a body for good.)
		local forNow = model ~= nil
			and (model:GetAttribute("Downed") == true or (kind ~= nil and BIG[kind] ~= nil))
			and model:GetAttribute("Dead") ~= true
			and model:GetAttribute("BystanderDead") ~= true
		if forNow then
			if v then
				downForNow[part] = true
			end
			return v
		elseif not dead and (humanoid or kind ~= nil) then
			return v
		end
	end
	ignorable[part] = v
	return v
end

local function addIgnored(part: BasePart)
	groundParams:AddToFilter(part)
	partsParams:AddToFilter(part)
	overlapParams:AddToFilter(part)
	if downForNow[part] then
		downForNow[part] = nil
		filterDirty = true -- (not a body for good: next step's filter is built without it)
	end
end

local function rebuildFilter()
	filterDirty = false
	local list: { Instance } = {}
	for _, c in cars do
		if not c.burnt then
			table.insert(list, c.model)
		end
	end
	for _, p in playerList do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for part, v in ignorable do
		if v and part.Parent then
			table.insert(list, part)
		end
	end
	groundParams.FilterDescendantsInstances = list
	-- (The floors the body rides over: no wall to it, and the wheels' ground still.)
	local body = table.clone(list)
	for part in overFloor do
		if part.Parent then
			table.insert(body, part)
		end
	end
	overlapParams.FilterDescendantsInstances = body
	local withTerrain = table.clone(body)
	table.insert(withTerrain, workspace.Terrain)
	partsParams.FilterDescendantsInstances = withTerrain
	terrainParams.FilterDescendantsInstances = { workspace.Terrain }
	waterParams.FilterDescendantsInstances = { workspace.Terrain }
end

local function cast(origin: Vector3, dir: Vector3, params: RaycastParams): RaycastResult?
	for _ = 1, 6 do
		local r = workspace:Raycast(origin, dir, params)
		if not r then
			return nil
		end
		local inst = r.Instance
		if inst == workspace.Terrain or not inst:IsA("BasePart") or not isIgnorable(inst) then
			return r
		end
		addIgnored(inst)
	end
	return nil
end

-- The creature `part` is the body of, alive: one of Minions' (the big one is the only kind that's
-- something to hit: isIgnorable), or a night's monster.
local function creatureOf(part: BasePart): Model?
	local x: Instance? = part.Parent
	while x and x ~= workspace do
		if x:IsA("Model") and x:GetAttribute("Minion") ~= nil then
			return x
		end
		x = x.Parent
	end
	if Game and Game.Monster and Game.Monster.models then
		for _, model in Game.Monster.models() do
			if part:IsDescendantOf(model) then
				return model
			end
		end
	end
	return nil
end

-- Is `inst` what a night says is soft (FreeCar.onSoft: a fence, a lamp post)?
local function isSoft(inst: BasePart): boolean
	for _, fn in softHandlers do
		local ok, soft = pcall(fn, inst)
		if ok and soft == true then
			return true
		end
	end
	return false
end

-- Is `inst` what a night says is a building's floor (FreeCar.onFloor: Career's foundations,
-- slabs and porches, on a job)? A car's never through one: its body's over the edge (world.sweep)
-- and its wheels go up it (world.ground).
-- (`wheelY`: a wheel's asking, at that height. The second answer: how much more than
-- Wreck.Knock.FloorLift it may climb to it, the night's to say: Career's, by how far the wheel
-- is under the town's ground, in the dip along a basement's wall.)
local function isFloor(inst: BasePart, wheelY: number?): (boolean, number)
	for _, fn in floorHandlers do
		local ok, floor, more = pcall(fn, inst, wheelY)
		if ok and floor == true then
			return true, if typeof(more) == "number" then more else 0
		end
	end
	return false, 0
end

-- What the car being stepped (world.by) ran into this step that didn't give: something soft
-- (c.metSoft: a creature's body, c.metBy, or a night's fence) or anything else (c.metHard: `inst`
-- nil is the terrain). Only what Sim takes for a wall: a face that looks up is ground to it.
-- stepCar reads them once Sim's done: a crash or a scrape against nothing but soft things costs
-- the car nothing, and a creature it ran into throws it (creatures). With Wreck.SoftWear on
-- nothing's soft: the old rules. And how it's heard (Wreck.LightCrash under 1, whatever SoftWear
-- says): c.metLight, a night's soft thing, a fence or a lamp post; c.metHeavy, anything else. A
-- crash into nothing but light things is heard at that share of a crash.
local function met(inst: BasePart?, n: Vector3, terrain: boolean)
	local c = world.by
	if not c or n.Y >= (if terrain then 0.8 else 0.72) then
		return
	end
	local wears = Vehicles.Wreck.SoftWear
	if inst and not wears then
		local by = creatureOf(inst)
		if by then
			c.metSoft, c.metBy, c.metHeavy = true, by, true
			return
		end
	end
	if inst and (not wears or Vehicles.Wreck.LightCrash < 1) and isSoft(inst) then
		c.metLight = true
		if not wears then
			c.metSoft = true
			return
		end
	else
		c.metHeavy = true
	end
	c.metHard = true
end

-- (`step`: a wheel of the car being stepped asks, and can climb no higher than that. A part
-- taller, a ledge, that a night says gives is asked as anything in the car's way is, world.knock:
-- a piece of a building come down under the wheel. Then it's no ground to any car, and what's
-- under it is. Wreck.Knock.BackOut; off, a ledge is a ledge.
-- A building's floor (isFloor) is ground, never gone through: a step up onto one is taken though
-- it's Wreck.Knock.FloorLift taller than the wheel climbs, and more by the night's say (the
-- fourth answer, true), and it's no landing (c.floorUp: stepCar).)
function world.ground(origin: Vector3, length: number, step: number?): (number?, Vector3?, string?, boolean?)
	local down = Vector3.new(0, -length, 0)
	for _ = 1, 4 do
		local r = cast(origin, down, groundParams)
		local c = world.by
		-- (A building's floor over the probe's own top: the wheel's in a dip at its foot, the
		-- probe starts inside the foundation and sees what's under the house, or nothing, and the
		-- car, whose body's over a floor's edge, sank through it into the basement. 2026-12-14,
		-- seen in Studio at a house with one: the ground slopes 1.8 studs down to its wall. Looked
		-- for only when the ground's dropped away under the wheel.)
		if
			step ~= nil
			and c ~= nil
			and #floorHandlers > 0
			and (not r or r.Position.Y < step - T.MaxStep - FLOOR_DROP)
		then
			local over = cast(origin + Vector3.new(0, FLOOR_OVER, 0), Vector3.new(0, -FLOOR_OVER, 0), groundParams)
			local oi = over and over.Instance
			if over and oi and oi ~= workspace.Terrain and oi:IsA("BasePart") then
				local floor, more = isFloor(oi, step - T.MaxStep)
				if floor and over.Position.Y - step <= Vehicles.Wreck.Knock.FloorLift + more then
					c.floorUp = true
					return over.Position.Y, over.Normal, over.Material.Name, true
				end
			end
		end
		if not r then
			return nil, nil, nil
		end
		local inst = r.Instance
		local part = inst ~= workspace.Terrain and inst:IsA("BasePart")
		if step ~= nil and c ~= nil and part and r.Position.Y - (step - T.MaxStep) > FLOOR_STEP then
			local floor, more = false, 0
			if #floorHandlers > 0 then
				floor, more = isFloor(inst :: BasePart, step - T.MaxStep)
			end
			if floor then
				local climb = r.Position.Y - step <= Vehicles.Wreck.Knock.FloorLift + more
				if climb then
					c.floorUp = true
				end
				return r.Position.Y, r.Normal, r.Material.Name, climb
			end
		end
		local ledge = step ~= nil and r.Position.Y > step and c ~= nil and Vehicles.Wreck.Knock.BackOut and part
		if ledge and world.knock(inst :: BasePart, r.Position, nil) then
			addIgnored(inst :: BasePart)
		else
			return r.Position.Y, r.Normal, r.Material.Name
		end
	end
	return nil, nil, nil
end

function world.sweep(cf: CFrame, size: Vector3, disp: Vector3, terrain: boolean): (number?, Vector3?)
	if disp.Magnitude < 1e-4 then
		return nil, nil
	end
	local params = if terrain then terrainParams else partsParams
	for _ = 1, 6 do
		local r = workspace:Blockcast(cf, size, disp, params)
		if not r then
			return nil, nil
		end
		local inst = r.Instance
		if terrain or not inst:IsA("BasePart") then
			met(nil, r.Normal, terrain)
			return r.Distance, r.Normal
		elseif not isIgnorable(inst) and #floorHandlers > 0 and isFloor(inst) then
			-- (A building's floor's edge: the body's over it, and it's the wheels' ground still.)
			overFloor[inst] = true
			partsParams:AddToFilter(inst)
			overlapParams:AddToFilter(inst)
		elseif isIgnorable(inst) or world.knock(inst, r.Position, r.Normal) then
			addIgnored(inst)
		else
			met(inst, r.Normal, false)
			return r.Distance, r.Normal -- (solid, and it doesn't give: world.knock, with the wear)
		end
	end
	return nil, nil
end

function world.ray(from: Vector3, dir: Vector3, terrain: boolean): boolean
	return cast(from, dir, if terrain then groundParams else partsParams) ~= nil
end

function world.water(x: number, z: number, y: number): number?
	local r = workspace:Raycast(Vector3.new(x, y + 40, z), Vector3.new(0, -60, 0), waterParams)
	if r and r.Material == Enum.Material.Water then
		return r.Position.Y
	end
	return nil
end

local ROOM = Vector3.new(2, 4.6, 1.4)
function world.room(pos: Vector3): boolean
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(pos), ROOM, overlapParams) do
		if p ~= workspace.Terrain and p.CanCollide and not isIgnorable(p) then
			return false
		end
	end
	-- (Terrain: nothing through the body, top to bottom.)
	return workspace:Raycast(pos + Vector3.new(0, 2.3, 0), Vector3.new(0, -4.4, 0), terrainParams) == nil
end

FreeCar.world = world -- (for the Lune harness / debugging)

-- Modes ----------------------------------------------------------------------------------------------

local function ownByServer(c: any)
	local root = c.rig.Root
	if not root.Anchored then
		pcall(root.SetNetworkOwner, root, nil)
	end
end

local function wake(c: any)
	if c.awake then
		return
	end
	c.awake = true
	c.still = 0
	local b = c.rig
	for _, p in b.Colliders do
		p.CanCollide = false
	end
	b.Align.Position = b.Root.Position
	b.Orient.CFrame = b.Root.CFrame
	b.Align.Enabled = true
	b.Orient.Enabled = true
	b.Root.Anchored = false
	ownByServer(c)
end

local function park(c: any)
	if not c.awake then
		return
	end
	c.awake = false
	local b = c.rig
	b.Align.Enabled = false
	b.Orient.Enabled = false
	b.Root.Anchored = true
	b.Root.CFrame = Sim.pose(c.sim) * b.Lift
	for _, p in b.Colliders do
		p.CanCollide = true
	end
	c.sim.vel = Vector3.zero
end

local function placeNow(c: any)
	-- (Straight there, this frame: a teleport, a respawn.)
	local b = c.rig
	local cf = Sim.pose(c.sim) * b.Lift
	b.Root.CFrame = cf
	b.Align.Position = cf.Position
	b.Orient.CFrame = cf
end

local function lampsOn(c: any): boolean
	if not c.lights then
		return false
	end
	if c.sinking then
		-- the water gets into the wiring: a flicker, then dark
		local t = c.sim.sinkT
		return t < 1.6 and math.floor(t * 7) % 3 ~= 0
	end
	return true
end

local function refreshPrompts(c: any)
	for i, p in c.rig.Prompts do
		local seat = c.rig.Seats[i]
		local free = c.seatPlayers[i] == nil and seat.Occupant == nil
		p.Enabled = c.alive and c.enabled and not c.sinking and free
		p.ActionText = if c.locked then "Try the door" elseif i == 1 then "Drive" else "Get in"
	end
end

local function refreshRiderLights(c: any)
	local on = lampsOn(c)
	for _, p in c.seatPlayers do
		if p.Parent then
			p:SetAttribute("CarLights", on or nil)
		end
	end
end

-- Engine ---------------------------------------------------------------------------------------------

local function setEngine(c: any, on: boolean, stalled: boolean?)
	if c.engine == on then
		return
	end
	c.engine = on
	c.crankToken += 1
	c.cranking = false
	setAttr(c, "Engine", on)
	if not on and stalled then
		fire("Stall", c)
	end
end

local function tryStart(c: any, player: Player)
	if c.engine or c.cranking or c.sinking or not c.enabled then
		return
	end
	if c.wrecked then
		fire("CrankFail", c)
		notify(player, Vehicles.Wreck.NoStartText)
		return
	end
	c.cranking = true
	c.crankToken += 1
	local token = c.crankToken
	noise(c, N.Crank, player)
	local ok, why = true, nil
	if typeof(c.opts.canStart) == "function" then
		local pok, a, b = pcall(c.opts.canStart, c.api, player)
		ok, why = pok and a ~= false, if pok then b else nil
	end
	if ok and c.fuelFinite and c.fuel <= 0 then
		ok, why = false, "It turns over and dies. Out of fuel."
	end
	if not ok then
		fire("CrankFail", c)
		if typeof(why) == "string" then
			notify(player, why)
		end
		task.delay(1.6, function()
			if c.crankToken == token then
				c.cranking = false
			end
		end)
		return
	end
	fire("Start", c)
	task.delay(1.1, function()
		if c.crankToken == token and c.alive and not c.sinking then
			c.cranking = false
			setEngine(c, true)
		end
	end)
end

-- Getting in and out ---------------------------------------------------------------------------------

-- Where whoever sits at seat i gets out: beside their door on solid ground (Sim.exitSpot), the roof
-- if it's boxed in, the water's surface if it's going down.
local function exitFor(c: any, i: number): CFrame
	local s = c.sim
	local at = c.rig.SeatAt[i] or Vector3.zero
	if c.sinking then
		local side = if at.X < 0 then -1 else 1
		local hx = math.max(-s.spec.box.min.X, s.spec.box.max.X)
		local flat = Sim.poseOf(s.pos, s.yaw, 0, 0)
		local p = flat:PointToWorldSpace(Vector3.new(side * (hx + 2.2), 0, at.Z))
		local y = (s.waterY or (s.pos.Y + 3)) + 0.6
		return Sim.poseOf(Vector3.new(p.X, y, p.Z), s.yaw, 0, 0)
	end
	local spot = Sim.exitSpot(s, at, world)
	if spot then
		return spot
	end
	local top = Sim.pose(s):PointToWorldSpace(Vector3.new(at.X * 0.3, s.spec.box.max.Y + 3.2, at.Z))
	return Sim.poseOf(top, s.yaw, 0, 0)
end

-- how: "exit" / "eject" (put beside the car), "died" (the body too), "gone" (leave it be).
-- `vel`: what they leave it going at (a jump out of a rolling car: bail), else stood still.
local function release(c: any, player: Player, how: string, at: CFrame?, vel: Vector3?)
	local r = riders[player]
	if not r or r.car ~= c then
		return
	end
	riders[player] = nil
	if c.seatPlayers[r.seat] == player then
		c.seatPlayers[r.seat] = nil
	end
	if r.died then
		r.died:Disconnect()
	end
	local seat = c.rig.Seats[r.seat]
	local char, h, root = bodyOf(player)
	local spot = at
	if not spot and how ~= "gone" and root and c.alive then
		spot = exitFor(c, r.seat)
	end
	local weld = seat and seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	if player.Parent then
		player:SetAttribute("Riding", nil)
		player:SetAttribute("CarLights", nil)
		player:SetAttribute("FreeCarSeat", nil)
	end
	if char and char == r.char and char.Parent then
		if h then
			h.Sit = false
		end
		setGroup(char, "Default")
		if spot then
			char:PivotTo(spot)
		end
		if root and h and h.Health > 0 then
			root.Anchored = false
			root.AssemblyLinearVelocity = vel or Vector3.zero -- (set before the body's handed back to them)
			pcall(root.SetNetworkOwner, root, player)
			if player:GetAttribute("InCutscene") and Game and Game.Survivors then
				Game.Survivors.freeze(player, true) -- (a cutscene still holds everyone else)
			end
		end
	end
	if how ~= "gone" and seat then
		fire("Door", c, seat.Position)
	end
	refreshPrompts(c)
	callback(c.opts.onLeave, c.api, player)
end

local function seatIsFree(c: any, i: number): boolean
	local seat = c.rig.Seats[i]
	return seat ~= nil and c.seatPlayers[i] == nil and seat.Occupant == nil
end

local function board(c: any, player: Player, want: number?, strict: boolean): boolean
	local char, h, root = bodyOf(player)
	if not char or not h or not root or h.Health <= 0 or not c.alive or not c.enabled or c.sinking then
		return false
	end
	local cur = riders[player]
	if cur then
		if cur.car == c and (want == nil or cur.seat == want) then
			return true
		end
		release(cur.car, player, "gone")
	end
	local idx: number? = nil
	if want and seatIsFree(c, want) then
		idx = want
	elseif want and strict then
		notify(player, "Someone's already in that seat.")
		return false
	else
		for i = 1, #c.rig.Seats do
			if seatIsFree(c, i) then
				idx = i
				break
			end
		end
	end
	if not idx then
		notify(player, "There's no room left in the car.")
		return false
	end
	local seat = c.rig.Seats[idx] :: Seat
	-- Out of anything else they're sitting in, and loose (a frozen root would anchor the car).
	if h.SeatPart and h.SeatPart ~= seat then
		local old = h.SeatPart:FindFirstChild("SeatWeld")
		if old then
			old:Destroy()
		end
	end
	root.Anchored = false
	c.seatPlayers[idx] = player
	riders[player] = { car = c, seat = idx, char = char, died = nil }
	player:SetAttribute("Riding", true)
	player:SetAttribute("FreeCarSeat", idx)
	if idx == 1 then
		player:SetAttribute("FlashlightOn", false) -- (hands on the wheel: the headlights light the way)
		if not c.lightsTouched and not c.lights and not c.sinking and c.api then
			c.api.setLights(true) -- (first time at the wheel: headlights on; L still turns them off)
		end
	end
	setGroup(char, RIDER_GROUP)
	seat:Sit(h)
	local weld = seat:FindFirstChild("SeatWeld") :: Weld?
	if weld and weld.Part1 == root then
		-- Straight into the seat: the weld alone won't drag the body across a gap in one frame.
		root.CFrame = seat.CFrame * weld.C0 * weld.C1:Inverse()
	end
	ownByServer(c)
	local r = riders[player]
	r.died = h.Died:Connect(function()
		task.defer(FreeCar.onPlayerDied, player)
	end)
	fire("Door", c, seat.Position)
	refreshPrompts(c)
	refreshRiderLights(c)
	if idx == 1 then
		c.input.at = 0 -- (fresh hands on the wheel: nothing pressed until they press it)
	end
	callback(c.opts.onBoard, c.api, player, idx)
	return true
end

local function onDoor(c: any, player: Player, i: number)
	if riders[player] or not c.alive or not c.enabled or c.sinking then
		return
	end
	if not canAct(player) or player:GetAttribute("InCutscene") then
		return
	end
	if c.locked then
		local text = "It's locked."
		if typeof(c.opts.onLocked) == "function" then
			local ok, handled = pcall(c.opts.onLocked, c.api, player, i)
			if ok and handled == true then
				return
			elseif ok and typeof(handled) == "string" then
				text = handled
			end
		end
		fire("Rattle", c, c.rig.Doors[i] and c.rig.Doors[i].Position)
		notify(player, text)
		return
	end
	if Sim.speed(c.sim) > T.BoardSpeed then
		notify(player, "Not while it's moving.")
		return
	end
	board(c, player, i, true)
end

-- Out of a car that's rolling (T.Bail): beside their own door as ever (exitFor: never in a wall or
-- under the ground), but going the car's way. Faster than a run and they land rolling
-- (Items.ragdoll, as someone thrown out of one is); only near the top of the speedo does the road
-- take a little health, never the last of it. Whoever's left in it stays in it, and the car rolls
-- on: nothing here slows it.
local function bail(c: any, player: Player, seat: number)
	local J = T.Bail
	local s = c.sim
	local vel = Vector3.new(s.vel.X, 0, s.vel.Z)
	local speed = vel.Magnitude
	local spot = exitFor(c, seat)
	local out = spot.Position - s.pos
	out = Vector3.new(out.X, 0, out.Z)
	out = if out.Magnitude > 0.5 then out.Unit else Vector3.zero -- (the roof: straight up)
	local carry = vel * J.Carry + out * J.Out + Vector3.new(0, J.Hop, 0)
	c.pedT[player] = os.clock() + J.Clear -- (landing beside it: not run down by their own car)
	release(c, player, "exit", spot, carry)
	local _, h = bodyOf(player)
	if not h or h.Health <= 0 then
		return
	end
	if speed > J.HurtSpeed then
		local share = math.min(J.HurtMax, (speed - J.HurtSpeed) * J.HurtPerSpeed)
		local amount = math.min(share * h.MaxHealth, h.Health - 1)
		if amount >= 1 then
			h:TakeDamage(amount)
		end
	end
	if speed > J.TumbleSpeed and Game and Game.Items then
		local secs = math.min(J.TumbleMax, J.Tumble + (speed - J.TumbleSpeed) * J.TumblePerSpeed)
		-- (A beat later, as throwRider: nobody's knocked flat while the seat still has them.)
		task.delay(0.05, function()
			if player.Parent then
				pcall(Game.Items.ragdoll, player, carry, secs, "the road", "Bail")
			end
		end)
	end
end

-- E / Space / X in a car: out, at any speed (the sinking car's rule is its own). The driver out
-- of one that's moving leaves a runaway: it rolls on with nothing pressed (stepCar) and what it
-- does is theirs (driverOf) until it has stopped.
local function requestExit(c: any, player: Player)
	local r = riders[player]
	if not r or r.car ~= c then
		return
	end
	if c.sinking then
		if c.sim.sinkT < W.DrownAt then
			release(c, player, "exit")
		end
		return
	end
	local speed = if c.alive and c.enabled and c.awake then Sim.speed(c.sim) else 0
	if r.seat == 1 and speed > 0.5 then
		c.jumper = player -- (left rolling: a runaway, and theirs)
		c.jumpSpeed = speed -- (blows)
	end
	if speed > T.Bail.StepOut then
		bail(c, player, r.seat)
		return
	end
	release(c, player, "exit")
end

-- A seat that lost its rider some other way (a respawn, a broken weld): tidy up after them.
local function onOccupant(c: any, i: number)
	task.defer(function()
		if not c.alive then
			return
		end
		local p = c.seatPlayers[i]
		if p then
			local _, h = bodyOf(p)
			if not h or c.rig.Seats[i].Occupant ~= h then
				release(c, p, if h and h.Health > 0 then "exit" else "gone")
			end
		end
		refreshPrompts(c)
	end)
end

-- Into the lake -----------------------------------------------------------------------------------

local function drown(c: any, token: number)
	if c.sinkToken ~= token or not c.alive then
		return
	end
	for i = 1, #c.rig.Seats do
		local p = c.seatPlayers[i]
		if p then
			local _, h = bodyOf(p)
			if h and h.Health > 0 then
				table.insert(c.drowned, p)
				Net.Event:FireClient(p, "Card", W.Card, W.CardText, 3.5)
				Net.Event:FireAllClients(
					"Feed",
					p.DisplayName .. " " .. (if i == 1 then W.Feed else W.FeedPassenger) .. "."
				)
				p:SetAttribute("DeathCause", W.Cause)
				h.Health = 0 -- (Survivors → Round: a life lost, a respawn or the spectator view)
			end
		end
	end
end

local function beginSink(c: any)
	if c.sinking then
		return
	end
	c.sinking = true
	c.sinkDone = false
	c.sinkToken += 1
	c.drowned = {}
	local s = c.sim
	s.sinking = true
	s.sinkT = 0
	c.input.horn = false
	setAttr(c, "Sinking", true)
	setAttr(c, "Horn", false)
	fire("Splash", c, c.rig.Root.Position, Sim.speed(s), true)
	noise(c, N.Splash, driverOf(c))
	setEngine(c, false, true)
	task.delay(W.DrownAt, drown, c, c.sinkToken)
	refreshPrompts(c)
end

-- The nearest respawn point it can sit at: ground under it, no water, room for it, no car there.
local function respawnSpot(c: any): CFrame
	local from = c.sim.pos
	local list = {}
	for _, cf in c.opts.respawnPoints or {} do
		if typeof(cf) == "CFrame" then
			table.insert(list, cf)
		end
	end
	table.sort(list, function(a, b)
		return (a.Position - from).Magnitude < (b.Position - from).Magnitude
	end)
	local box = c.sim.spec.box
	local size = Vector3.new(box.max.X - box.min.X, 3, box.max.Z - box.min.Z)
	for _, cf in list do
		local p = cf.Position
		local gy = world.ground(p + Vector3.new(0, 30, 0), 80)
		if gy then
			local wy = world.water(p.X, p.Z, gy)
			local clear = not (wy and wy > gy + W.Shallow)
			if clear then
				for _, o in cars do
					if o ~= c and (o.sim.pos - Vector3.new(p.X, gy, p.Z)).Magnitude < 12 then
						clear = false
						break
					end
				end
			end
			if clear then
				local spot = Sim.poseOf(Vector3.new(p.X, gy, p.Z), Sim.yawOf(cf), 0, 0)
				local zc = (box.max.Z + box.min.Z) / 2
				for _, part in
					workspace:GetPartBoundsInBox(spot * CFrame.new(0, T.StepHeight + 1.6, zc), size, overlapParams)
				do
					if part ~= workspace.Terrain and part.CanCollide and not isIgnorable(part) then
						clear = false
						break
					end
				end
				if clear then
					return spot
				end
			end
		end
	end
	return c.spawnAt
end

local function resetAt(c: any, cf: CFrame)
	c.sinking = false
	c.sinkDone = false
	c.sinkToken += 1
	Sim.teleport(c.sim, cf)
	setAttr(c, "Sinking", false)
	wake(c)
	placeNow(c)
	ownByServer(c)
end

local function respawnAfterSink(c: any, token: number)
	if c.sinkToken ~= token or not c.alive or c.burnt then
		return
	end
	-- The drowned stay down there.
	for _, body in c.bodies do
		if body.Parent then
			for _, seat in c.rig.Seats do
				local w = seat:FindFirstChild("SeatWeld") :: Weld?
				if w and w.Part1 and w.Part1:IsDescendantOf(body) then
					w:Destroy()
				end
			end
			for _, d in body:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
		end
	end
	table.clear(c.bodies)
	local still = {}
	for _, p in c.seatPlayers do
		table.insert(still, p)
	end
	for _, p in still do
		release(c, p, "eject")
	end
	c.lights = false
	resetAt(c, respawnSpot(c))
	refreshPrompts(c)
	fire("Respawn", c)
end

-- Pedestrians ----------------------------------------------------------------------------------------

-- Driven into Bigfoot or the teacher: it doesn't go down, it throws the car. Up and back, rolled
-- over, everyone in it thrown out (ragdolled). Night hooks (onBigHit) get a beat of their own.
local function hurl(c: any, by: Model, now: number)
	if (c.hurlT or 0) > now then
		return
	end
	c.hurlT = now + HURL_COOLDOWN
	c.thrownT = now + HURL_SOFT
	local s = c.sim
	local away = s.pos - by:GetPivot().Position
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude > 0.1 then away.Unit else -Vector3.new(-math.sin(s.yaw), 0, -math.cos(s.yaw))
	local driver = driverOf(c)
	s.vel = away * 26
	s.vy = 34
	s.pos += Vector3.new(0, 1.5, 0)
	s.air = true
	s.roll += (if math.random() < 0.5 then -1 else 1) * 1.1
	s.pitch -= 0.25
	fire("Crash", c, c.rig.Root.Position, 30)
	noise(c, N.Crash, driver, "Crash")
	callback(c.opts.onCrash, c.api, 30)
	for i = #c.seatPlayers, 1, -1 do
		local p = c.seatPlayers[i]
		if p then
			release(c, p, "exit")
			task.defer(function()
				if Game and Game.Items and p.Parent then
					local impulse = away * (38 + math.random() * 10) + Vector3.new(0, 30, 0)
					Game.Items.ragdoll(p, impulse, 2.2, "Something", "Thrown")
				end
			end)
		end
	end
	for _, fn in bigHitHandlers do
		task.spawn(fn, by, c.model)
	end
end

-- Wear and wrecks ---------------------------------------------------------------------------------
-- A car with hp (setDamage / opts.hp) wears down: a crash by how hard it went in, a body or a
-- creature run down a little, glass next to nothing, a hard landing, a scrape. At 0 the engine's
-- done: it coasts to a stop and never starts again (nothing blows). A crash into something solid
-- at explodeSpeed or more is something else: it goes up. Whoever's inside is thrown out of it,
-- flung and badly hurt (dead only if they were hurt already); the shell is thrown on real physics (it rolls, it flips) and stays where it lands, a
-- burnt-out wreck for the rest of the night. The night does the fire and the blast (onExplode).
-- With Wreck.SoftWear off (Shared.Vehicles, 2026-12-14: "monsters too, no damage"; "fences
-- included") two of those take nothing off the car and can't blow it: a creature of any kind (one
-- run down still dies and still takes a tenth of the car's speed; Bigfoot and the teacher still
-- throw the car and everyone in it, at any speed now, where at explodeSpeed or more it went up
-- on them: their body's a crash that costs nothing, creatureOf, and so is whatever the car comes
-- down on or into for HURL_SOFT s after the throw), and a crash or a scrape against nothing but
-- what a night calls soft (onSoft: Career's fences, its street furniture and the little things in
-- a yard, when they're a wall to it), which stops the car as any wall does. People run down,
-- glass, every other landing, wall, rock, tree and car: as ever.
-- With Wreck.OnlyAttacks on (Shared.Vehicles, 2026-12-17: "it should only take damage if a player
-- purposely hits it") none of the above takes anything off a car, and no crash blows one: every
-- line of it goes through `wear`, which refuses it, and `blows` answers no. What's left is
-- weaponHurt, a player's weapon on it. And with Wreck.NoKill ("the explosion wont kill them") a
-- wreck's rider is thrown and hurt but never killed (throwRider). Each car keeps what it last
-- took and what it was spared (note; Car.log: `night career carlog`).

local WR = Vehicles.Wreck
local function crashDamage(hit: number): number
	return math.max(0, hit - WR.CrashFree) * WR.CrashMult
end

-- What a car took, and what it was spared (Wreck.OnlyAttacks): its last LOG_KEEP, oldest first.
-- `took`: it came off its hp; `what`: the weapon, or what happened to it; `by`: whose weapon it
-- was (an attack on it), or with `drove` who was at its wheel (wear: nobody's attack); `left`: its
-- hp after. The same thing again and again (fire under it is asked about twice a second, a scrape
-- every 0.4 s, a magazine of rounds) is one line that counts them and adds them up, LOG_SAME s
-- apart at the most.
local LOG_KEEP = 12
local LOG_SAME = 5
local function note(c: any, took: boolean, what: string, amount: number, by: Player?, drove: boolean?)
	local log = c.log
	local now = os.clock()
	local last = log[#log]
	local left = if c.hpMax then c.hp else nil
	local wheel = drove == true
	if
		last
		and last.took == took
		and last.what == what
		and last.by == by
		and last.drove == wheel
		and now - last.t < LOG_SAME
	then
		last.t, last.left = now, left
		last.amount += amount
		last.times += 1
		return
	end
	table.insert(
		log,
		{ t = now, took = took, what = what, amount = amount, by = by, drove = wheel, left = left, times = 1 }
	)
	if #log > LOG_KEEP then
		table.remove(log, 1)
	end
end

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

-- A plume from under the bonnet (thin while it's hurt, thick once it's dead).
local function hoodSmoke(c: any, thick: boolean)
	local b = c.rig
	local box = c.sim.spec.box
	local at = c.hoodAt
	if not at then
		at = Instance.new("Attachment")
		at.Name = "WreckSmokeAt"
		local local_ = Vector3.new(0, box.max.Y * 0.72, box.min.Z + 1.6)
		at.Position = (b.Lift:Inverse() * CFrame.new(local_)).Position
		at.Parent = b.Root
		c.hoodAt = at
	end
	local e = at:FindFirstChild("Smoke") :: ParticleEmitter?
	if not e then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Smoke"
		pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
		pe.LightInfluence = 0.6
		pe.Lifetime = NumberRange.new(2.2, 3.6)
		pe.Speed = NumberRange.new(2, 4)
		pe.SpreadAngle = Vector2.new(18, 18)
		pe.Acceleration = Vector3.new(0, 3, 0)
		pe.Drag = 0.8
		pe.Rotation = NumberRange.new(0, 360)
		pe.RotSpeed = NumberRange.new(-30, 30)
		pe.EmissionDirection = Enum.NormalId.Top
		pe.Parent = at
		e = pe
	end
	local pe = e :: ParticleEmitter
	pe.Color = ColorSequence.new(if thick then Color3.fromRGB(45, 43, 41) else Color3.fromRGB(150, 148, 144))
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, if thick then 0.35 else 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Size = NumberSequence.new(if thick then 1.6 else 0.9, if thick then 5 else 3)
	pe.Rate = if thick then 14 else 5
end

-- Out of hp: the engine dies for good.
local function wreck(c: any)
	if c.wrecked then
		return
	end
	c.wrecked = true
	setAttr(c, "Wrecked", true)
	setEngine(c, false, true)
	hoodSmoke(c, true)
	for _, p in c.seatPlayers do
		notify(p, WR.DeadText)
	end
	callback(c.opts.onWreck, c.api)
end

local function hurt(c: any, amount: number)
	if not c.hpMax or c.wrecked or amount <= 0 then
		return
	end
	c.hp = math.max(0, c.hp - amount)
	setAttr(c, "CarHP", round(c.hp / c.hpMax, 0.01))
	if c.hp <= 0 then
		wreck(c)
	elseif c.hp / c.hpMax < WR.SmokeBelow and not c.smoking then
		c.smoking = true
		hoodSmoke(c, false)
	end
end

-- Wear that's nobody's attack on the car: a crash, a scrape, a landing, glass, a body, something
-- knocked down, a round at whoever's sat in it (`what`: the log's word for it). With
-- Wreck.OnlyAttacks it takes nothing off the car, and the car's told what it was spared.
local function wear(c: any, amount: number, what: string)
	if not c.hpMax or c.wrecked or c.burnt or amount <= 0 then
		return
	end
	if WR.OnlyAttacks then
		note(c, false, what, amount, c.seatPlayers[1] or c.jumper, true)
		return
	end
	hurt(c, amount)
	note(c, true, what, amount, c.seatPlayers[1] or c.jumper, true)
end

-- The wear a creature costs (run down, or one that throws the car): none with Wreck.SoftWear off.
local function creatureHurt(c: any, amount: number)
	if WR.SoftWear then
		wear(c, amount, "a creature")
	end
end

-- A dead rider, thrown clear: limp on its ball sockets (the joints off), solid against the world,
-- flung up and away from the blast. The server owns the body from here (nobody's driving it).
local function limp(char: Model)
	for _, j in char:GetDescendants() do
		if j:IsA("AnimationConstraint") and j.Name ~= "Root" then
			j.Enabled = false
		elseif j:IsA("Motor6D") and j.Name ~= "Root" and j.Name ~= "RootJoint" and j.Part0 and j.Part1 then
			local a0 = j.Part0:FindFirstChild(j.Name .. "RigAttachment") :: Attachment?
			local a1 = j.Part1:FindFirstChild(j.Name .. "RigAttachment") :: Attachment?
			if a0 and a1 then
				local s = Instance.new("BallSocketConstraint")
				s.Name = "WreckRagdoll"
				s.Attachment0 = a0
				s.Attachment1 = a1
				s.LimitsEnabled = true
				s.UpperAngle = 70
				s.Parent = j.Part1
				j.Enabled = false
			end
		end
	end
	for _, p in char:GetChildren() do
		if p:IsA("BasePart") then
			if p.Name ~= "HumanoidRootPart" then
				p.CanCollide = true
			end
			pcall(function()
				p.CollisionGroup = "Ragdoll" -- (Items': solid against the world, not itself)
			end)
		end
	end
end

-- A rider when it goes up: thrown clear and flung (a ragdoll), most of their health gone
-- (Wreck.RiderShare of their max). Only someone already hurt dies of it; their body goes limp and
-- is flung the same way. `by`: whose weapon blew it, if one did (a crash has nobody). With
-- friendly fire off, server/Harm, a crew mate's weapon costs a rider nothing: they're out of
-- it, on their feet beside it.
local function throwRider(p: Player, at: Vector3, vel: Vector3, by: Player?)
	local char, h, root = bodyOf(p)
	if not char or not h or not root or h.Health <= 0 or Harm.spares(by, p) then
		return
	end
	local away = Vector3.new(root.Position.X - at.X, 0, root.Position.Z - at.Z)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(rand(-1, 1), 0, rand(-1, 1)).Unit
	local push = away * rand(28, 42) + Vector3.new(vel.X, 0, vel.Z) * 0.3 + Vector3.new(0, rand(34, 46), 0)
	local amount = h.MaxHealth * WR.RiderShare
	-- (Wreck.NoKill, 2026-12-17: "the explosion wont kill them". All but the last of their health
	-- at the most, so the branch below that kills is never reached. A town brawl's fighter by the
	-- brawl's own switch, Wreck.NoKillBrawl.)
	if if Harm.fighting(p) then WR.NoKillBrawl else WR.NoKill then
		amount = math.clamp(amount, 0, math.max(0, h.Health - 1))
	end
	p:SetAttribute("BlastAt", workspace:GetServerTimeNow()) -- (Career/Grenades: no second blast on top)
	if amount < h.Health then
		if amount > 0 then
			h:TakeDamage(amount)
		end
		task.delay(0.05, function()
			if Game and Game.Items and p.Parent and h.Health > 0 then
				pcall(Game.Items.ragdoll, p, push, 2.6, "the blast", "Car")
			end
		end)
		return
	end
	p:SetAttribute("DeathCause", WR.Cause)
	Net.Event:FireClient(p, "Card", WR.Card, WR.CardText, 3.5)
	Net.Event:FireAllClients("Feed", p.DisplayName .. " " .. WR.Feed .. ".")
	h.Health = 0 -- (Survivors → Round: a life lost, a respawn or the spectator view)
	task.defer(function()
		if not char.Parent or not root.Parent then
			return
		end
		limp(char)
		local spin = Vector3.new(rand(-8, 8), rand(-4, 4), rand(-8, 8))
		for _, part in char:GetChildren() do
			if part:IsA("BasePart") then
				-- (every limb's its own assembly with the joints off: all the server's, or the
				-- sockets stretch between two owners)
				pcall(part.SetNetworkOwner, part, nil)
				part.AssemblyLinearVelocity = push
				part.AssemblyAngularVelocity = spin
			end
		end
	end)
end

-- The shell, off the sim and onto real physics: a box hull the size of the car (the model's own
-- parts are massless and don't collide while it drives), kicked up and spun by the blast, then
-- anchored where it comes to rest.
local function tumble(c: any, vel: Vector3, n: Vector3?)
	local b = c.rig
	local s = c.sim
	local box = s.spec.box
	c.awake = false
	b.Align.Enabled = false
	b.Orient.Enabled = false
	local pose = Sim.pose(s)
	local lo, hi = box.min, box.max
	local hull = Instance.new("Part")
	hull.Name = "WreckHull"
	hull.Size = Vector3.new(hi.X - lo.X, math.max(1.5, (hi.Y - lo.Y) - 0.6), hi.Z - lo.Z)
	hull.CFrame = pose * CFrame.new((lo.X + hi.X) / 2, (lo.Y + hi.Y) / 2 + 0.3, (lo.Z + hi.Z) / 2)
	hull.Transparency = 1
	hull.CanCollide = true
	hull.CanQuery = true -- (there all night: the other cars' casts, a landing, a ground check)
	hull.CanTouch = false
	hull.Massless = false
	hull.CustomPhysicalProperties = PhysicalProperties.new(1.4, 0.55, 0.12, 1, 1)
	hull:SetAttribute("CarSolid", true)
	hull.Parent = c.model
	filterDirty = true -- (out of the cars' filter: rebuildFilter)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = b.Root
	weld.Part1 = hull
	weld.Parent = hull
	for _, p in b.Colliders do
		p.CanCollide = false
	end
	b.Root.Anchored = false
	ownByServer(c)
	local flatV = Vector3.new(vel.X, 0, vel.Z)
	local back = if n then Vector3.new(n.X, 0, n.Z) else Vector3.zero
	b.Root.AssemblyLinearVelocity = flatV * 0.22 + back * 16 + Vector3.new(0, rand(46, 60), 0)
	local sign = if math.random() < 0.5 then -1 else 1
	local axis = if math.random() < 0.6 then pose.LookVector * rand(3.5, 6.5) else pose.RightVector * rand(3, 5)
	b.Root.AssemblyAngularVelocity = axis * sign + Vector3.new(0, rand(-1.5, 1.5), 0)
	task.spawn(function()
		local t0 = os.clock()
		while c.alive and b.Root.Parent and os.clock() - t0 < 20 do
			task.wait(0.5)
			local still = b.Root.AssemblyLinearVelocity.Magnitude < 0.8
				and b.Root.AssemblyAngularVelocity.Magnitude < 0.4
			if os.clock() - t0 > 3 and still then
				break
			end
		end
		if c.alive and b.Root.Parent then
			b.Root.Anchored = true
			s.pos = hull.Position - Vector3.new(0, hull.Size.Y / 2, 0)
		end
	end)
end

-- It goes up: `at` the crash, `speed` what it hit at, `n` the outward face it hit (if any).
-- `what`: the log's words for what blew it, when that's no crash (a weapon's, weaponHurt; a car
-- driven into it; the debug's).
local function explode(c: any, at: Vector3, speed: number, n: Vector3?, by: Player?, what: string?)
	if c.burnt or not c.alive then
		return
	end
	c.burnt = true
	c.wrecked = true
	c.sinkToken += 1 -- (sunk and shot: no respawn on the road for the husk)
	local had = if c.hpMax then c.hp else 0
	if c.hpMax then
		c.hp = 0
	end
	local s = c.sim
	local vel = s.vel
	local driver = driverOf(c)
	if c.hpMax then
		if what then
			note(c, true, what, had, by)
		else
			note(c, true, string.format("a crash at %.0f studs/s (it went up)", speed), had, driver, true)
		end
	end
	setEngine(c, false)
	c.lights = false
	c.enabled = false
	c.input.horn = false
	setAttr(c, "CarHP", if c.hpMax then 0 else nil)
	setAttr(c, "Wrecked", true)
	setAttr(c, "Burnt", true)
	setAttr(c, "Enabled", false)
	setAttr(c, "Horn", false)
	setAttr(c, "Lights", false)
	setAttr(c, "Engine", false)
	Rig.lamps(c.rig, false, false, false, false)
	fire("Crash", c, at, math.max(speed, 60))
	noise(c, N.Crash * 2, driver, "Crash")
	local thrown: { Player } = {}
	for i = #c.rig.Seats, 1, -1 do
		local p = c.seatPlayers[i]
		if p then
			table.insert(thrown, p)
			release(c, p, "eject")
		end
	end
	refreshPrompts(c)
	tumble(c, vel, n)
	hoodSmoke(c, true)
	for _, p in thrown do
		throwRider(p, at, vel, by)
	end
	callback(c.opts.onExplode, c.api, at, speed, thrown, driver, by)
	for _, fn in explodeHandlers do
		task.spawn(fn, c.api, at, speed, thrown, driver, by)
	end
end

-- A player's weapon (a bullet, a bat, a blast, fire): past its hp it goes up, and a dead engine
-- goes up at the first hit. (Only crashes ever just kill the engine: wreck.)
-- `what`: which weapon (the log's word; one of Wreck.Lights leaves it alight, which is what lets
-- fire on it or under it burn it with Wreck.OnlyAttacks: Career/Wrecks).
local function weaponHurt(c: any, amount: number, by: Player?, what: string?)
	if not c.hpMax or c.burnt or not c.alive or amount <= 0 then
		return
	end
	local word = if typeof(what) == "string" and what ~= "" then what else "a weapon"
	if WR.Lights[word] then
		c.litBy = by or true
	end
	callback(c.opts.onWeaponHit, c.api, amount, by)
	if c.wrecked or c.hp - amount <= 0 then
		local mid = Sim.pose(c.sim):PointToWorldSpace(Vector3.new(0, c.sim.spec.box.max.Y * 0.45, 0))
		explode(c, mid, 30, nil, by, word .. " (it went up)")
		return
	end
	hurt(c, amount)
	note(c, true, word, amount, by)
end

-- Did hitting something solid at `speed` (head on at `impact`) blow it?
local function blows(c: any, speed: number, headOn: number): boolean
	local ex = c.explodeSpeed
	if ex == nil or c.burnt then
		return false
	end
	-- A runaway its driver left at that speed or more (the lead: "if you jump out going 40 plus
	-- and the car explodes") still goes up on the next thing it meets, slower by then: at
	-- Bail.BlowShare of what a driven car needs.
	if c.jumper and (c.jumpSpeed or 0) >= ex then
		ex *= T.Bail.BlowShare
	end
	if not (speed >= ex and headOn >= ex * WR.HeadOn) then
		return false
	end
	-- (Wreck.OnlyAttacks: no crash blows a car. It's told what it was spared: all it had.)
	if WR.OnlyAttacks then
		note(
			c,
			false,
			string.format("a crash at %.0f studs/s that would have blown it", speed),
			if c.hpMax then c.hp else 0,
			c.seatPlayers[1] or c.jumper,
			true
		)
		return false
	end
	return true
end

-- Is `c` in a building it broke into? From the last time a night said a wall gave to it (a
-- knock's `wall`) till it's Knock.BackClear studs from where that was. (Wreck.Knock.BackOut.)
local function breached(c: any): boolean
	local at = c.breachAt
	if not at then
		return false
	elseif (c.sim.pos - at).Magnitude >= WR.Knock.BackClear then
		c.breachAt = nil
		return false
	end
	return true
end

-- Something solid in the way of the car being stepped (world.by: stepCar), found by its body's
-- sweep: `inst`, met `at`, on the face `n` (nil: found under a wheel, a ledge too tall for it,
-- world.ground). A night may say it gives (FreeCar.onKnock: Career's
-- street furniture, a building's wall). Then the car's through it from here on, with `slow` of its
-- speed gone and `hp` off it, and Sim never hears of it: it's no crash, so nothing that gives can
-- blow the car. `felt`: the speed it's heard and felt as a crash at (nil: a knock; and nothing at
-- all for what cost nothing). `light` (the handler's fifth): something light, heard at
-- Wreck.LightCrash of that. c.knockV: what it came out of it going (stepCar: a real wall right
-- behind it was hit at that, not at what it went in at).
-- Wreck.Knock.BackOut (2026-12-14: a car that's gone into a building can always back out): the
-- night's asked at any speed, not at SMASH_SPEED or more only, so that what it calls debris gives
-- to a car at a crawl too; and told, its seventh, when the car's in a building it broke into
-- (breached) and this is no floor under it: there a wall gives at a crawl as well.
function world.knock(inst: BasePart, at: Vector3, n: Vector3?): boolean
	local c = world.by
	if not c or not c.alive or #knockHandlers == 0 then
		return false
	end
	-- (A car with its own say in what gives to it, opts.gives(part, soft) -> boolean: Career/Moped's,
	-- to which a building's wall never does. `soft`: what a night calls soft, onSoft. false: a wall.)
	if typeof(c.opts.gives) == "function" and not c.opts.gives(inst, isSoft(inst)) then
		return false
	end
	local s = c.sim
	local v = Vector3.new(s.vel.X, 0, s.vel.Z)
	local speed = v.Magnitude
	local backOut = WR.Knock.BackOut == true
	if speed < SMASH_SPEED and not backOut then
		return false
	end
	-- (How hard it went in: against the face. A face that looks up is ground, to Sim: 0. A ledge
	-- under a wheel: all of its speed.)
	local into = speed
	local upward = false
	if n then
		local flatN = Vector3.new(n.X, 0, n.Z)
		upward = n.Y >= 0.72
		into = if not upward and flatN.Magnitude > 1e-3 then math.max(0, -v:Dot(flatN.Unit)) else 0
	end
	local inside = backOut and not upward and breached(c)
	local driver = driverOf(c)
	for _, fn in knockHandlers do
		local ok, slow, hp, felt, wall, light = pcall(fn, inst, c.model, v, at, into, driver, inside)
		if not ok then
			if not c.knockWarned then
				c.knockWarned = true
				warn("[FreeCar] a knock failed:", slow)
			end
		elseif typeof(slow) == "number" then
			ignorable[inst] = true
			-- A building's wall that gave (`wall`) is still what blows a runaway, its driver gone out
			-- of the door at 40 mph or more: the wall's broken and the car goes up against it, both
			-- (the lead: "jump out going 40 plus and the car explodes"). Sim hears of that one as
			-- the solid crash it is. With someone at the wheel a building's butter at any speed
			-- ("i can go in one way and out the other").
			if wall == true and c.seatPlayers[1] == nil and c.jumper and blows(c, speed, into) then
				return false
			end
			if wall == true and backOut then
				c.breachAt = s.pos -- (in a building: breached)
			end
			local k = math.clamp(slow, 0, 0.95)
			s.vel *= 1 - k
			c.knockV = speed * (1 - k)
			if typeof(hp) == "number" then
				wear(c, hp, "something knocked down or broken through")
			end
			local now = os.clock()
			-- (How loud, of what it was: something light at Wreck.LightCrash. nil: all of it.)
			local vol = if light == true and WR.LightCrash < 1 then WR.LightCrash else nil
			if typeof(felt) == "number" and felt > 0 then
				if now - (c.impactT or 0) >= IMPACT_GAP then
					c.impactT = now
					fire("Crash", c, at, felt, vol)
					noise(c, N.Crash, driver, "Crash")
					callback(c.opts.onCrash, c.api, felt)
				end
			elseif (k > 0 or (typeof(hp) == "number" and hp > 0)) and now - c.scrapeT > 0.4 then
				c.scrapeT = now
				fire("Scrape", c, speed, vol)
				noise(c, N.Scrape, driver)
			end
			return true
		end
	end
	return false
end

-- The way out of the car's box for something stood in it: `rel`, in the car's own space, `pad`
-- its own half width. Where it should be instead (the same height), or nil: it's not in it.
-- `aside`: only ever to the left or right (out of a rolling car's way), else by the nearest face.
local function wayOut(box: any, rel: Vector3, pad: number, aside: boolean): Vector3?
	local x0, x1 = box.min.X - pad, box.max.X + pad
	local z0, z1 = box.min.Z - pad, box.max.Z + pad
	if rel.X <= x0 or rel.X >= x1 or rel.Z <= z0 or rel.Z >= z1 then
		return nil
	end
	local x = if rel.X - x0 < x1 - rel.X then x0 else x1
	local z = if rel.Z - z0 < z1 - rel.Z then z0 else z1
	if aside or math.abs(x - rel.X) <= math.abs(z - rel.Z) then
		return Vector3.new(x, rel.Y, rel.Z)
	end
	return Vector3.new(rel.X, rel.Y, z)
end

-- Creatures in the car's path: knocked dead at speed (`BIG` kinds and the teacher throw it
-- instead). They're driven through (isIgnorable), so this is what stops them; slower than that
-- they're kept out of its body (wayOut). `struck`: one whose body the car ran into this step
-- (c.metBy, Wreck.SoftWear off): in its path wherever the crash left the two of them.
local function creatures(c: any, now: number, speed: number, struck: Model?)
	local s = c.sim
	local box = s.spec.box
	local x0, x1, z0, z1 = box.min.X - 1.4, box.max.X + 1.4, box.min.Z - 1.4, box.max.Z + 1.4
	local flat = Sim.poseOf(s.pos, s.yaw, 0, 0)
	local function inBox(pos: Vector3): boolean
		local rel = flat:PointToObjectSpace(pos)
		return rel.X > x0 and rel.X < x1 and rel.Z > z0 and rel.Z < z1 and rel.Y > -2 and rel.Y < box.max.Y + 6
	end
	local driver = driverOf(c)
	local folder = workspace:FindFirstChild("Minions")
	if folder and Game and Game.Minions then
		for _, model in folder:GetChildren() do
			local kind = model:GetAttribute("Minion")
			if not kind or model:GetAttribute("MinionState") == "Dead" or not model:IsA("Model") then
				continue
			end
			local root = (model :: Model).PrimaryPart
			if not root then
				continue
			elseif model ~= struck and ((root.Position - s.pos).Magnitude > 22 or not inBox(root.Position)) then
				continue
			end
			-- (Summoned by someone in it: at their heel, so under the car. Theirs: left be.)
			local summoner = model:GetAttribute("Summoned")
			local ours = false
			if summoner ~= nil then
				for _, p in c.seatPlayers do
					if p.UserId == summoner then
						ours = true
						break
					end
				end
			end
			if ours then
				continue
			end
			-- Too slow to run it down, and it's no wall to them: awake, the car's colliders are off,
			-- and they walk into it (after the engine's noise, or whoever's in it). So it's kept out
			-- of the body, every step, by the nearest way out: it stands at the door, not in the
			-- seat. (What it can do to who's inside is its own rule, whatever side of the glass.)
			if speed <= 9 and not BIG[kind] then
				local rel = flat:PointToObjectSpace(root.Position)
				local out = wayOut(box, rel, math.clamp(math.max(root.Size.X, root.Size.Z) / 2, 0.5, 1.4), false)
				if out and rel.Y < box.max.Y + 1 then -- (not one on a porch roof over it)
					model:PivotTo(model:GetPivot() + (flat:PointToWorldSpace(out) - root.Position))
				end
				continue
			end
			if (c.pedT[model] or 0) > now then
				continue
			end
			c.pedT[model] = now + 0.6
			if BIG[kind] then
				-- (Wreck.SoftWear off: a creature never blows the car. It's thrown, whatever the speed.)
				if WR.SoftWear and blows(c, speed, speed) then
					explode(c, root.Position, speed, nil)
					return
				elseif speed > 9 then
					hurl(c, model, now)
					creatureHurt(c, WR.Hurl)
				end
			elseif speed > 9 then
				Game.Minions.damage(model, s.pos, 999, driver, { source = "Car" })
				fire("Thud", c, root.Position, speed)
				impact(c, root.Position, speed)
				creatureHurt(c, WR.Body + speed * WR.BodyPerSpeed)
				s.vel *= 0.9
			end
		end
	end
	if speed > 9 and Game and Game.Monster and Game.Monster.models then
		for _, model in Game.Monster.models() do
			if model:GetAttribute("Dead") or model:GetAttribute("Downed") then
				continue -- (lying in the road: driven over)
			end
			local pos = model:GetPivot().Position
			if model == struck or ((pos - s.pos).Magnitude < 22 and inBox(pos + Vector3.new(0, 2.5, 0))) then
				if WR.SoftWear and blows(c, speed, speed) then
					explode(c, pos, speed, nil)
					return
				end
				hurl(c, model, now)
				creatureHurt(c, WR.Hurl)
			end
		end
	end
end

-- Glass in the way (a storefront: CarSmash, or any CareerWindow pane) breaks when a night has
-- registered a breaker (onSmash) and the car's going fast enough; then it's driven through.
local smashParams = RaycastParams.new()
smashParams.FilterType = Enum.RaycastFilterType.Exclude
local function smashAhead(c: any, dt: number)
	if #smashHandlers == 0 then
		return
	end
	local s = c.sim
	local v = Vector3.new(s.vel.X, 0, s.vel.Z)
	local speed = v.Magnitude
	-- (In a building it broke into, glass gives at a crawl too: Wreck.Knock.BackOut.)
	if speed < (if WR.Knock.BackOut and breached(c) then 0.5 else SMASH_SPEED) then
		return
	end
	local box = s.spec.box
	local flat = Sim.poseOf(s.pos, s.yaw, 0, 0)
	local forward = s.vel:Dot(flat.LookVector) >= 0
	local edgeZ = if forward then box.min.Z else box.max.Z
	local dir = v.Unit * (speed * dt + 2.5)
	smashParams.FilterDescendantsInstances = { c.model }
	for _, x in { box.min.X + 0.4, (box.min.X + box.max.X) / 2, box.max.X - 0.4 } do
		for _, y in { 1.4, 3.2 } do
			local origin = flat:PointToWorldSpace(Vector3.new(x, y, edgeZ))
			local r = workspace:Raycast(origin, dir, smashParams)
			local part = r and r.Instance
			if
				part
				and part:IsA("BasePart")
				and (part:GetAttribute("CarSmash") or CollectionService:HasTag(part, "CareerWindow"))
			then
				ignorable[part] = true
				addIgnored(part)
				for _, fn in smashHandlers do
					task.spawn(fn, part, c.model, speed, driverOf(c))
				end
				-- (Wreck.Knock.CleanBreak, 2026-12-14: a house's own window is its wall's, and with
				-- someone at the wheel a building's butter at any speed, "i can go in one way and out
				-- the other". Seen in Studio: these rays pass under a window's sill from the lawn and
				-- meet the pane from the floor inside, so a car that went in through the mansion's wall
				-- at 45 mph went up on the window it came to on its way out, 2 runs of 2. A
				-- storefront's pane, CarSmash, blows it as it always has, and a runaway goes up on
				-- either, as on a wall: world.knock.)
				local runaway = c.seatPlayers[1] == nil and c.jumper ~= nil
				local butter = WR.Knock.CleanBreak and not runaway and not part:GetAttribute("CarSmash")
				if not butter and blows(c, speed, speed) then
					explode(c, r.Position, speed, r.Normal)
					return
				end
				impact(c, r.Position, speed)
				wear(c, WR.Glass, "glass driven through")
				s.vel *= 0.85
			end
		end
	end
end

local function pedestrians(c: any, now: number)
	local s = c.sim
	local speed = s.vel.Magnitude
	-- (Standing, nobody's in its way. But awake it has no colliders, and a bystander walks into its
	-- body as a creature does: those are put back at its side, below, ten times a second.)
	local rolling = speed >= 1
	if not rolling then
		if now < (c.standT or 0) then
			return
		end
		c.standT = now + 0.1
	end
	local box = s.spec.box
	local x0, x1, z0, z1 = box.min.X - 0.9, box.max.X + 0.9, box.min.Z - 0.9, box.max.Z + 0.9
	local flat: CFrame? = nil
	for _, p in playerList do
		if not rolling or riders[p] or p:GetAttribute("Status") == "Dead" then
			continue -- (riders; a body on the road isn't shoved about)
		end
		local ch = p.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not ch or not hrp or (s.pos - hrp.Position).Magnitude > 16 then
			continue
		end
		flat = flat or Sim.poseOf(s.pos, s.yaw, 0, 0)
		local rel = (flat :: CFrame):PointToObjectSpace(hrp.Position)
		if rel.X <= x0 or rel.X >= x1 or rel.Z <= z0 or rel.Z >= z1 or rel.Y < -1 or rel.Y > box.max.Y + 3.5 then
			continue
		end
		if (c.pedT[p] or 0) > now then
			continue
		end
		local driver = driverOf(c)
		local knocked = false
		-- (Not a crew mate of whoever's driving, with friendly fire off, server/Harm: they're
		-- shoved aside, as below. A car with nobody to answer for it knocks anyone flat.)
		if speed > 9 and Game and Game.Items and not Harm.spares(driver, p, "ram") then
			local away = hrp.Position - s.pos
			away = Vector3.new(away.X, 0, away.Z)
			away = if away.Magnitude > 0.1 then away.Unit else (flat :: CFrame).LookVector
			local impulse = s.vel * 1.15 + away * 14 + Vector3.new(0, 22 + speed * 0.3, 0)
			local by = if driver then driver.DisplayName .. "'s car" else "a runaway car"
			knocked = Game.Items.ragdoll(p, impulse, 1.4, by, "Car") == true
			if knocked then
				c.pedT[p] = now + 1.5
				fire("Thud", c, hrp.Position, speed)
				impact(c, hrp.Position, speed)
				wear(c, WR.Body + speed * WR.BodyPerSpeed, "a player run down")
				s.vel *= 0.9
			end
		end
		if not knocked then
			-- Slow (or they can't go down): shoved aside, out of the car's way.
			c.pedT[p] = now + 0.12
			local side = if rel.X < (box.min.X + box.max.X) / 2 then x0 - 0.7 else x1 + 0.7
			local out = (flat :: CFrame):PointToWorldSpace(Vector3.new(side, rel.Y, rel.Z))
			ch:PivotTo(CFrame.new(out) * hrp.CFrame.Rotation)
		end
	end
	-- A night's bystanders (server/Bystanders): knocked flat the same way, or shoved aside.
	local by = Game and Game.Bystanders
	if not by then
		return
	end
	for model, hrp in by.roots() do
		if (s.pos - hrp.Position).Magnitude > 16 then
			continue
		end
		flat = flat or Sim.poseOf(s.pos, s.yaw, 0, 0)
		local rel = (flat :: CFrame):PointToObjectSpace(hrp.Position)
		if rel.X <= x0 or rel.X >= x1 or rel.Z <= z0 or rel.Z >= z1 or rel.Y < -1 or rel.Y > box.max.Y + 3.5 then
			continue
		end
		if not rolling then
			local out = if rel.Y < box.max.Y + 1 then wayOut(box, rel, 0.5, false) else nil
			if out then
				model:PivotTo(model:GetPivot() + ((flat :: CFrame):PointToWorldSpace(out) - hrp.Position))
			end
			continue
		end
		if (c.pedT[model] or 0) > now then
			continue
		end
		if speed > 9 then
			local away = hrp.Position - s.pos
			away = Vector3.new(away.X, 0, away.Z)
			away = if away.Magnitude > 0.1 then away.Unit else (flat :: CFrame).LookVector
			local impulse = s.vel * 1.15 + away * 14 + Vector3.new(0, 22 + speed * 0.3, 0)
			-- (Fast enough, it's a kill, not a knock: run over.)
			local hit = if speed >= KILL_SPEED and by.kill
				then by.kill(model, s.pos, driverOf(c), impulse)
				else by.bonk(model, s.pos, driverOf(c), impulse)
			if hit then
				c.pedT[model] = now + 1.5
				fire("Thud", c, hrp.Position, speed)
				impact(c, hrp.Position, speed)
				wear(c, WR.Body + speed * WR.BodyPerSpeed, "a person run down")
				s.vel *= 0.9
			end
		else
			c.pedT[model] = now + 0.12
			local side = if rel.X < (box.min.X + box.max.X) / 2 then x0 - 0.7 else x1 + 0.7
			local out = (flat :: CFrame):PointToWorldSpace(Vector3.new(side, rel.Y, rel.Z))
			model:PivotTo(CFrame.new(out) * hrp.CFrame.Rotation)
		end
	end
end

-- The step ---------------------------------------------------------------------------------------------

local function recoverLost(c: any)
	-- Fell out of the world: back to the last good spot (then a respawn point).
	c.lost += 1
	local cf = if c.lost < 3 then c.sim.safe else respawnSpot(c)
	resetAt(c, cf)
end

local function stepCar(c: any, dt: number)
	if not c.alive then
		return
	end
	local s = c.sim
	local now = os.clock()
	local atWheel = c.seatPlayers[1]
	-- A runaway (its driver jumped out: bail) is theirs until it has stopped or somebody else has
	-- the wheel. Nothing's pressed meanwhile, so it rolls on as any car let go of does: the wheel
	-- comes back straight, it slows by its own drag, and it crashes, runs things down and goes up
	-- by the same rules (`driver` below is who that's put down to).
	if c.jumper and (atWheel or not c.awake or not c.jumper.Parent) then
		c.jumper = nil
		c.jumpSpeed = nil
	end
	local driver = atWheel or c.jumper
	local inp = c.input
	local live = c.enabled
		and not c.sinking
		and atWheel ~= nil
		and now - inp.at < INPUT_TIMEOUT
		and not atWheel:GetAttribute("InCutscene")
	local throttle = if live then inp.throttle else 0
	local steer = if live then inp.steer else 0
	local handbrake = live and inp.handbrake
	local horn = live and inp.horn
	c.live = live
	-- (Debug, api.hold: the pedals and the wheel held by a test for some seconds, whoever's sat in it.)
	local hold = c.hold
	if hold then
		if now < hold.till and c.enabled and not c.sinking then
			throttle, steer, handbrake = hold.throttle, hold.steer, hold.handbrake
		else
			c.hold = nil
		end
	end

	-- Turning the key: W with the engine off.
	local gas = throttle > 0.5
	if gas and not c.lastGas and not c.engine and driver then
		tryStart(c, driver)
	end
	c.lastGas = gas

	-- The horn (heard on the press, then every second it's held).
	if horn and (not c.hornOn or now >= c.hornNext) then
		c.hornNext = now + 1
		noise(c, N.Horn, driver)
	end
	c.hornOn = horn
	setAttr(c, "Horn", horn)

	-- Fuel, and the engine's noise.
	if c.engine then
		if c.fuelFinite then
			local load = math.max(math.abs(throttle), math.min(1, math.abs(s.vF) / s.maxSpeed))
			c.fuel = math.max(0, c.fuel - dt * (F.Idle + (F.Full - F.Idle) * load))
			if c.fuel <= 0 then
				setEngine(c, false, true)
				if atWheel then
					notify(atWheel, "The engine coughs and dies. Out of fuel.")
				end
			end
			setAttr(c, "Fuel", round(c.fuel, 0.005))
		end
		c.noiseT -= dt
		if c.noiseT <= 0 then
			c.noiseT = N.Period
			noise(c, if Sim.speed(s) > 4 then N.Drive else N.Idle, driver)
		end
	end

	local brakeLit = live
		and ((throttle < -0.05 and not s.reversing and s.vF > -0.5) or (throttle > 0.05 and s.vF < -0.5))
	Rig.lamps(c.rig, lampsOn(c), brakeLit, s.reversing and live, c.engine or lampsOn(c))

	c.idle = math.abs(throttle) < 0.05 and math.abs(steer) < 0.05 and not handbrake
	if not c.enabled then
		return
	end
	if not c.awake then
		if c.sinking or (c.engine and math.abs(throttle) > 0.05) or math.abs(steer) > 0.05 or handbrake then
			wake(c)
		else
			return
		end
	end

	local si = c.simInput
	si.throttle, si.steer, si.handbrake, si.engine = throttle, steer, handbrake, c.engine
	si.runaway = atWheel == nil and c.jumper ~= nil -- (no engine braking: Sim)
	smashAhead(c, dt)
	if c.burnt then
		return -- (it went up going through the glass)
	end
	if c.wrecked then
		s.vel *= math.max(0, 1 - dt * WR.WreckDrag) -- (dead engine: it rolls to a stop)
	end
	local preSpeed = Vector3.new(s.vel.X, 0, s.vel.Z).Magnitude -- (before a crash takes it away)
	-- (What gives to it this step is its doing: world.knock. And what it came out of that going is
	-- what anything solid behind it was hit at.)
	world.by, c.knockV, c.metSoft, c.metHard, c.metBy = c, nil, false, false, nil
	c.metLight, c.metHeavy = false, false
	-- (Up onto a building's floor this step, world.ground, and not out of the air: no landing.)
	c.floorUp = false
	local wasAir = s.air
	Sim.step(s, si, world, dt)
	world.by = nil
	if c.knockV then
		preSpeed = math.min(preSpeed, c.knockV)
	end

	if s.lost then
		recoverLost(c)
		return
	end
	-- (Nothing in its way this step but what's soft, a fence or a creature's body: it's stopped by
	-- it as by any wall, heard and felt, but nothing comes off the car and it can't go up of it. And
	-- one a creature's just thrown, nobody in it: whatever it comes down on or into is the
	-- creature's doing, and costs it nothing either. Wreck.SoftWear off.)
	local thrown = not WR.SoftWear and (c.thrownT or 0) > now
	local soft = thrown or (c.metSoft and not c.metHard)
	-- (Stopped by nothing but what's light, a lamp post off a job, the field's fence: heard at
	-- Wreck.LightCrash of what a wall's heard at. nil: all of it.)
	local vol = if c.metLight and not c.metHeavy and WR.LightCrash < 1 then WR.LightCrash else nil
	if s.crash > 0 then
		if not soft and blows(c, preSpeed, s.crash) then
			local n = s.crashN
			local box = s.spec.box
			local front = Sim.pose(s):PointToWorldSpace(Vector3.new(0, box.max.Y * 0.5, box.min.Z))
			explode(c, front, preSpeed, n)
			return
		end
		fire("Crash", c, c.rig.Root.Position, s.crash, vol)
		noise(c, N.Crash, driver, "Crash")
		callback(c.opts.onCrash, c.api, s.crash)
		if not soft then
			wear(c, crashDamage(s.crash), "a crash")
		end
	elseif s.scrape > 3 and now - c.scrapeT > 0.4 then
		c.scrapeT = now
		fire("Scrape", c, s.scrape, vol)
		if s.scrape > 6 then
			noise(c, N.Scrape, driver)
			if not soft then
				wear(c, WR.Scrape, "a scrape")
			end
		end
	end
	if s.land > T.LandSoft then
		fire("Land", c, s.land)
		-- (A wheel going up a building's floor: the ground under it rose a stud in a step, which
		-- Sim reports as it does a touchdown. 2026-12-14, seen in Studio: 14 and 21 hp, an axle
		-- each, for driving up into a house. Heard, and nothing off the car. Nor for whatever else
		-- a wheel goes up in a building the car broke into (breached), which isn't the floor to
		-- world.ground: a fallen jamb lying along the slab's edge, met before the slab was, 5 and
		-- 11 hp backing out over it. Out of the air, a landing's a landing.)
		local rose = not wasAir and (c.floorUp or (WR.Knock.CleanBreak and breached(c)))
		if not thrown and not rose then
			wear(c, math.max(0, s.land - WR.LandFree) * WR.LandMult, "a hard landing")
		end
	end
	if s.splash > 2 and not s.deep then
		fire("Splash", c, c.rig.Root.Position, s.splash, false)
	end
	if s.deep and not c.sinking then
		beginSink(c)
	end
	if c.sinking and not c.sinkDone and s.sinkT > W.DrownAt + 0.2 and (s.sunk or s.sinkT > SINK_NOTIFY_AFTER) then
		c.sinkDone = true
		local list = table.clone(c.drowned)
		callback(c.opts.onSink, c.api, list)
		task.delay(W.RespawnDelay, respawnAfterSink, c, c.sinkToken)
	end
	if not c.sinking then
		pedestrians(c, now)
		creatures(c, now, math.max(preSpeed, Vector3.new(s.vel.X, 0, s.vel.Z).Magnitude), c.metBy)
	end
end

-- Wreck.Knock.RamHurts (Shared.Vehicles' RAM_HURTS_CARS, 2026-12-18: "if it crashes hard into
-- another car it does that other car damage, and that other car can explode ... tho the brown
-- car we have still takes no damage"): whose attack on `c` it is that `other` was driven into it,
-- `theirs` studs/s of the closing speed being the other's. The player at the other's wheel (or
-- who jumped out of it), when it brought Knock.RamHard or more; nobody when `c` is the crew's own
-- car, has somebody sat in it or has no health to lose, and once in RAM_GAP seconds a car.
local RAM_PROOF = "CareerCar" -- (Career/Session's tag for the crew's car)
local RAM_GAP = 1.5 -- (one ram is one hit, however long the two are pressed together)
local function rammedBy(c: any, other: any, theirs: number): Player?
	if not (WR.OnlyAttacks and WR.Knock.RamHurts) or not c.hpMax or c.burnt or theirs < WR.Knock.RamHard then
		return nil
	end
	local who = driverOf(other)
	if not who or c.jumper or next(c.seatPlayers) ~= nil or CollectionService:HasTag(c.model, RAM_PROOF) then
		return nil
	end
	local now = os.clock()
	if now - (c.ramAt or 0) < RAM_GAP then
		return nil
	end
	c.ramAt = now
	return who
end

-- Car against car (after every car has moved): pushed apart, a crash if it was fast.
local function resolvePairs()
	for i = 1, #cars do
		local a = cars[i]
		for j = i + 1, #cars do
			local b = cars[j]
			if
				not (a.awake or b.awake)
				or a.sinking
				or b.sinking
				or not a.alive
				or not b.alive
				or not a.enabled
				or not b.enabled
			then
				continue
			end
			local hit, n, depth = Sim.overlap(a.sim, b.sim)
			if not hit or not n then
				continue
			end
			local closing = (a.sim.vel - b.sim.vel):Dot(-n)
			local aInto = a.sim.vel:Dot(-n) -- (how much of that a brought: the rest is b's)
			local push = depth + 0.02
			if a.awake and b.awake then
				a.sim.pos += n * (push / 2)
				b.sim.pos -= n * (push / 2)
				Sim.collide(a.sim, n)
				Sim.collide(b.sim, -n)
			elseif a.awake then
				a.sim.pos += n * push
				Sim.collide(a.sim, n)
				wake(b)
				b.sim.vel += -n * math.max(0, closing) * 0.45
			else
				b.sim.pos -= n * push
				Sim.collide(b.sim, -n)
				wake(a)
				a.sim.vel += n * math.max(0, closing) * 0.45
			end
			if closing > T.CrashSpeed then
				local at = (a.rig.Root.Position + b.rig.Root.Position) / 2
				for _, c in { a, b } do
					if blows(c, closing, closing) then
						explode(c, at, closing, if c == a then n else -n)
						continue
					end
					-- (Shared.Vehicles' CRASH_HALF, Wreck.CrashVol under 1: heard once in IMPACT_GAP a car,
					-- as every other crash is. Two cars pressed together were a crash a frame: seen in
					-- Studio, one ram into a parked car played the clip 10 times for each of them.)
					local nowT = os.clock()
					if WR.CrashVol >= 1 or nowT - (c.impactT or 0) >= IMPACT_GAP then
						c.impactT = nowT
						fire("Crash", c, at, closing)
						noise(c, N.Crash, driverOf(c), "Crash")
						callback(c.opts.onCrash, c.api, closing)
					end
					-- A car's no wall: the one that was run into (the other brought its share of the
					-- closing speed) goes up there and then if this is all it had left, or its engine
					-- was dead already. The other's doing; and the blast is at the end of it that was
					-- hit, for the other to take as it takes any blast (the night's: Career/Wrecks).
					local other = if c == a then b else a
					local theirs = if c == a then closing - aInto else aInto
					-- (Wreck.OnlyAttacks: a car driven into is no attack on it. Neither takes anything,
					-- and the one run into never goes up of it: wear refuses both.)
					local cost = math.max(crashDamage(closing), WR.Knock.RamMin)
					-- (Wreck.Knock.RamHurts: unless the other was a player's, driven hard into this one.
					-- Then it's their attack on it, a weapon's: off its health, and out of it, it goes up.)
					local rammer = rammedBy(c, other, theirs)
					if rammer then
						weaponHurt(c, cost, rammer, "a car driven into it")
					elseif
						not WR.OnlyAttacks
						and c.hpMax
						and theirs >= closing * WR.Knock.RamShare
						and (c.wrecked or c.hp - cost <= 0)
					then
						local box = c.sim.spec.box
						local pose = Sim.pose(c.sim)
						local z = pose:PointToObjectSpace(other.sim.pos).Z
						z = math.clamp(z, box.min.Z * 0.6, box.max.Z * 0.6)
						explode(
							c,
							pose:PointToWorldSpace(Vector3.new(0, box.max.Y * 0.45, z)),
							closing,
							nil,
							driverOf(other),
							"a car driven into it (it went up)"
						)
					else
						wear(c, cost, if theirs >= closing * 0.5 then "a car driven into it" else "driven into a car")
					end
				end
			elseif closing > 2 then
				fire("Scrape", a, closing)
				fire("Scrape", b, closing)
			end
		end
	end
end

local function finishCar(c: any, dt: number)
	if not c.alive or not c.awake then
		return
	end
	local s = c.sim
	local b = c.rig
	local target = Sim.pose(s) * b.Lift
	b.Align.Position = target.Position
	b.Orient.CFrame = target
	local bob = s.bob
	if
		not c.sinking
		and c.idle
		and s.vel.Magnitude < 0.05
		and not s.air
		and s.hits == #s.spec.wheels
		and math.abs(bob.hv) < 0.05
		and math.abs(bob.pv) < 0.05
		and math.abs(bob.rv) < 0.05
	then
		c.still += dt
		if c.still > PARK_AFTER then
			park(c)
		end
	else
		c.still = 0
	end
	setAttr(c, "Throttle", if c.live then round(c.input.throttle, 0.1) else 0)
	setAttr(c, "Steer", round(s.steerAngle, 0.02))
	setAttr(c, "Reverse", s.reversing)
	setAttr(c, "Handbrake", c.live and c.input.handbrake)
	setAttr(c, "Sliding", s.sliding > 6)
	local surf = Vehicles.Surfaces[s.surface] or Vehicles.Surfaces.Default
	setAttr(c, "Surface", surf.sound)
	setAttr(c, "Rough", round(s.rough, 0.05))
	setAttr(c, "Water", if s.shallow then "Shallow" else "")
	setAttr(c, "Air", s.air)
	-- (Awake, so not solid, and too slow to run anything down: walkers go round it all the same,
	-- as they do one that's parked. server/Steer.)
	setAttr(c, "Standing", not c.sinking and s.vel.Magnitude <= 9)
end

local function heartbeat(dt: number)
	dt = math.min(dt, 1 / 20)
	if filterDirty then
		rebuildFilter()
	end
	for i = #cars, 1, -1 do
		local c = cars[i]
		if c then
			local ok, err = pcall(stepCar, c, dt)
			if not ok and not c.warned then
				c.warned = true
				warn("[FreeCar] step failed:", err)
			end
		end
	end
	local ok, err = pcall(resolvePairs)
	if not ok then
		warn("[FreeCar] pairs failed:", err)
	end
	for i = #cars, 1, -1 do
		local c = cars[i]
		if c then
			local fok, ferr = pcall(finishCar, c, dt)
			if not fok and not c.warned then
				c.warned = true
				warn("[FreeCar] step failed:", ferr)
			end
		end
	end
end

-- Lifecycle ---------------------------------------------------------------------------------------------

local function destroyCar(c: any)
	if not c.alive then
		return
	end
	local still = {}
	for _, p in c.seatPlayers do
		table.insert(still, p)
	end
	for _, p in still do
		release(c, p, "eject")
	end
	c.alive = false
	c.sinkToken += 1
	c.crankToken += 1
	for _, body in c.bodies do
		for _, d in body:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
	end
	table.clear(c.bodies)
	for _, conn in c.conns do
		conn:Disconnect()
	end
	table.clear(c.conns)
	local i = table.find(cars, c)
	if i then
		table.remove(cars, i)
	end
	filterDirty = true
	c.model:Destroy()
end

local function onCharacterChange(player: Player)
	filterDirty = true
	local r = riders[player]
	if r then
		release(r.car, player, "gone")
	end
end

local function ensureInit()
	if inited then
		return
	end
	inited = true
	pcall(function()
		PhysicsService:RegisterCollisionGroup(RIDER_GROUP)
	end)
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(RIDER_GROUP, "Default", false)
		PhysicsService:CollisionGroupSetCollidable(RIDER_GROUP, RIDER_GROUP, false)
	end)
	local function added(p: Player)
		if not table.find(playerList, p) then
			table.insert(playerList, p)
		end
		p.CharacterAdded:Connect(function()
			onCharacterChange(p)
		end)
		p.CharacterRemoving:Connect(function()
			onCharacterChange(p)
		end)
	end
	for _, p in Players:GetPlayers() do
		added(p)
	end
	Players.PlayerAdded:Connect(added)
	Players.PlayerRemoving:Connect(function(p)
		local r = riders[p]
		if r then
			release(r.car, p, "gone")
		end
		local i = table.find(playerList, p)
		if i then
			table.remove(playerList, i)
		end
		for _, c in cars do
			c.pedT[p] = nil
		end
		filterDirty = true
	end)
	RunService.Heartbeat:Connect(heartbeat)
end

function FreeCar.init(game_: any)
	if game_ ~= nil then
		Game = game_
	end
	ensureInit()
end

local function makeApi(c: any): Car
	local api = {} :: any
	api.Model = c.model
	api.id = c.id
	api.group = c.group
	function api.board(player: Player, seat: number?): boolean
		return board(c, player, if typeof(seat) == "number" then seat else nil, false)
	end
	function api.unboard(player: Player)
		release(c, player, "exit")
	end
	function api.eject(player: Player, at: CFrame?)
		release(c, player, "eject", if typeof(at) == "CFrame" then at else nil)
	end
	function api.occupants(): { Player }
		local out = {}
		for i = 1, #c.rig.Seats do
			if c.seatPlayers[i] then
				table.insert(out, c.seatPlayers[i])
			end
		end
		return out
	end
	function api.driver(): Player?
		return c.seatPlayers[1]
	end
	function api.setEngine(on: boolean)
		if on and c.sinking then
			return
		end
		setEngine(c, on == true)
	end
	-- Turn it over now, no key asked (Career/Parked's hotwire): the start, then it runs.
	function api.crank()
		if c.engine or not c.alive or not c.enabled or c.sinking or c.wrecked then
			return
		end
		c.cranking = true
		c.crankToken += 1
		local tok = c.crankToken
		fire("Start", c)
		task.delay(1.1, function()
			if c.crankToken == tok and c.alive and not c.sinking then
				c.cranking = false
				setEngine(c, true)
			end
		end)
	end
	function api.engineOn(): boolean
		return c.engine
	end
	function api.setFuel(f: number)
		c.fuelFinite = true
		c.fuel = clampNum(f, 0, 1)
		setAttr(c, "Fuel", round(c.fuel, 0.005))
		if c.fuel <= 0 then
			setEngine(c, false, true)
		end
	end
	function api.fuel(): number
		return c.fuel
	end
	function api.setLocked(on: boolean)
		c.locked = on == true
		setAttr(c, "Locked", c.locked)
		refreshPrompts(c)
	end
	function api.setLights(on: boolean)
		c.lights = on == true
		setAttr(c, "Lights", c.lights)
		refreshRiderLights(c)
	end
	function api.speed(): number
		return Sim.speed(c.sim)
	end
	function api.velocity(): Vector3
		return c.sim.vel
	end
	function api.position(): Vector3
		return c.sim.pos
	end
	function api.teleport(cf: CFrame)
		if typeof(cf) ~= "CFrame" or not c.alive or c.burnt then
			return
		end
		resetAt(c, flatten(cf))
		refreshPrompts(c)
	end
	function api.setEnabled(on: boolean)
		if c.burnt then
			return -- (a burnt-out shell stays one)
		end
		c.enabled = on == true
		setAttr(c, "Enabled", c.enabled)
		if not c.enabled then
			c.sim.vel = Vector3.zero
			park(c)
		end
		refreshPrompts(c)
	end
	function api.destroy()
		destroyCar(c)
	end
	function api.seatOf(player: Player): number?
		local r = riders[player]
		return if r and r.car == c then r.seat else nil
	end
	function api.isSinking(): boolean
		return c.sinking
	end
	function api.lightsOn(): boolean
		return c.lights
	end
	function api.isLocked(): boolean
		return c.locked
	end
	function api.isEnabled(): boolean
		return c.enabled
	end
	function api.hp(): number?
		return if c.hpMax then c.hp / c.hpMax else nil
	end
	function api.hpMax(): number? -- (what it has whole, in hp: nil if it doesn't wear)
		return c.hpMax
	end
	-- `weapon`: a player's weapon did it (past the hp it goes up); else wear, like a crash, which
	-- Wreck.OnlyAttacks refuses. `what`: the log's word for it (which weapon, what kind of wear).
	function api.damage(amount: number, weapon: boolean?, by: Player?, what: string?)
		if typeof(amount) ~= "number" then
			return
		end
		if weapon then
			weaponHurt(c, amount, if typeof(by) == "Instance" and by:IsA("Player") then by else nil, what)
		else
			wear(c, amount, if typeof(what) == "string" and what ~= "" then what else "wear")
		end
	end
	-- Something a night kept off the car (Wreck.OnlyAttacks: a blast that wasn't aimed at it, fire
	-- under it that no weapon put on it): `amount` it would have cost, `by` whose it was. The log's.
	function api.spared(what: string, amount: number, by: Player?)
		if c.hpMax and not c.burnt and typeof(what) == "string" and typeof(amount) == "number" then
			note(c, false, what, amount, if typeof(by) == "Instance" and by:IsA("Player") then by else nil)
		end
	end
	-- What it last took and was spared, oldest first: { t (os.clock), took, what, amount, by,
	-- drove (`by` was at its wheel, not attacking it), left (its hp then), times }. The car's own
	-- table: read it, don't keep it.
	function api.log(): { any }
		return c.log
	end
	-- Whose fire weapon left it alight (a Player, or true for nobody's), nil if none has since the
	-- fire on it last went out; api.douse() says it has.
	function api.lit(): any
		return c.litBy
	end
	function api.douse()
		c.litBy = nil
	end
	-- How far `pos` is from its body (0: in it). Its box, where the sim has it.
	function api.gapTo(pos: Vector3): number
		local box = c.sim.spec.box
		local l = Sim.pose(c.sim):PointToObjectSpace(pos)
		local near = Vector3.new(
			math.clamp(l.X, box.min.X, box.max.X),
			math.clamp(l.Y, box.min.Y, box.max.Y),
			math.clamp(l.Z, box.min.Z, box.max.Z)
		)
		return (l - near).Magnitude
	end
	function api.explode(speed: number?)
		local s = c.sim
		local box = s.spec.box
		local front = Sim.pose(s):PointToWorldSpace(Vector3.new(0, box.max.Y * 0.5, box.min.Z))
		explode(c, front, if typeof(speed) == "number" then speed else 60, nil, nil, "set off (it went up)")
	end
	-- (Debug: what's left of its hp set outright, `frac` of full, 0.01 at the least: a car one
	-- knock from done, for trying what finishes it. Not one that's dead or burnt already.)
	function api.setHp(frac: number)
		if not c.hpMax or c.wrecked or c.burnt or typeof(frac) ~= "number" then
			return
		end
		c.hp = math.clamp(frac, 0.01, 1) * c.hpMax
		setAttr(c, "CarHP", round(c.hp / c.hpMax, 0.01))
		if c.hp / c.hpMax < WR.SmokeBelow and not c.smoking then
			c.smoking = true
			hoodSmoke(c, false)
		end
	end
	-- (Debug: send it along its nose at `speed` studs/s, as if it had got there itself.)
	function api.push(speed: number)
		if not c.alive or c.burnt or not c.enabled then
			return
		end
		wake(c)
		local s = c.sim
		local fwd = Sim.pose(s).LookVector
		s.vel = Vector3.new(fwd.X, 0, fwd.Z).Unit * speed
	end
	-- (Debug: the pedals and the wheel held for `seconds`, as a driver's input: throttle and steer
	-- -1 to 1. Career/Ram's `night career drive`.)
	function api.hold(throttle: number, steer: number, seconds: number, handbrake: boolean?)
		if not c.alive or c.burnt or not c.enabled then
			return
		end
		c.hold = {
			throttle = math.clamp(throttle, -1, 1),
			steer = math.clamp(steer, -1, 1),
			handbrake = handbrake == true,
			till = os.clock() + math.clamp(seconds, 0, 60),
		}
		wake(c)
	end
	-- (Debug: what the sim has: its speed along its nose, how fast it's turning, what it's on.)
	function api.simState(): { [string]: any }
		local s = c.sim
		return {
			vF = s.vF,
			yawRate = s.yawRate,
			yaw = s.yaw,
			steerAngle = s.steerAngle,
			steer = s.steer,
			surface = s.surface,
			speedMult = s.speedMult,
			grip = s.grip,
			drag = s.drag,
			air = s.air,
			base = s.spec.base,
			maxSpeed = s.maxSpeed,
		}
	end
	function api.bail(player: Player)
		requestExit(c, player)
	end
	-- (Debug: where the seats are, a line each, in the car's own space: x to its right, y up from
	-- where the wheels stand, z back from its middle. How far along the body from the nose, how far
	-- behind the front of the cabin's glass, the rider's eye height against the windows'.)
	function api.seats(): { string }
		local b = c.rig
		local lo, hi = b.BoxMin, b.BoxMax
		local w = b.Cabin
		local out = {
			string.format(
				"%s%s: body z %.1f (nose) .. %.1f, x %.1f .. %.1f, top %.1f · seats %s",
				c.model.Name,
				if c.model:GetAttribute("PoliceKind")
					then " (" .. tostring(c.model:GetAttribute("PoliceKind")) .. ")"
					else "",
				lo.Z,
				hi.Z,
				lo.X,
				hi.X,
				hi.Y,
				if b.SeatsMade
					then "made up" .. (if b.SeatsDropped > 0 then ", its own " .. b.SeatsDropped .. " dropped" else "")
					else "its own"
			),
			if w
				then string.format("windows: y %.1f .. %.1f, z %.1f (front) .. %.1f", w.lo, w.hi, w.front, w.back)
				else "windows: none found",
		}
		for i, at in b.SeatAt do
			local p = c.seatPlayers[i]
			table.insert(
				out,
				string.format(
					"seat %d: x %.1f y %.1f z %.1f · %.0f%% of the way back%s · eye y %.1f%s",
					i,
					at.X,
					at.Y,
					at.Z,
					(at.Z - lo.Z) / (hi.Z - lo.Z) * 100,
					if w then string.format(" · %.1f behind the glass's front", at.Z - w.front) else "",
					at.Y + 2.2,
					if p then " · " .. p.Name else ""
				)
			)
		end
		return out
	end
	function api.isWrecked(): boolean
		return c.wrecked
	end
	function api.isBurnt(): boolean
		return c.burnt
	end
	return api
end

function FreeCar.spawn(template: Model, at: CFrame, opts: Opts?): Car
	assert(typeof(template) == "Instance" and template:IsA("Model"), "FreeCar.spawn: template must be a Model")
	assert(typeof(at) == "CFrame", "FreeCar.spawn: at must be a CFrame")
	ensureInit()
	local o: any = opts or {}
	nextId += 1
	local id = nextId
	local start = flatten(at)
	local rig = Rig.build(template, start, Vehicles, o.adopt == true)
	local model = rig.Model
	model.Name = "FreeCar_" .. template.Name
	local offroad = {}
	if typeof(o.offroadMult) == "number" then
		local k = o.offroadMult / Vehicles.Surfaces.Grass.speed
		for name, surf in Vehicles.Surfaces do
			if surf.speed < 0.95 then
				offroad[name] = math.clamp(surf.speed * k, 0.1, 1)
			end
		end
	elseif typeof(o.offroadMult) == "table" then
		for k, v in o.offroadMult do
			local key = if typeof(k) == "EnumItem" then k.Name elseif typeof(k) == "string" then k else nil
			if key and typeof(v) == "number" then
				offroad[key] = v
			end
		end
	end
	local spec = Sim.spec(rig.SimWheels, rig.BoxMin, rig.BoxMax, rig.Radius, T)
	-- (Shared.Vehicles' OFFROAD_AS_ROAD: a car is as fast off the road as on it. Every FreeCar
	-- that handles as a car: the crew's, one stolen off a drive, a police car a player's driven
	-- off, a brawl's. Not one with handling of its own, `tune`: Career/Moped's.)
	local flat = T.OffroadAsRoad == true and typeof(o.tune) ~= "table"
	local s = Sim.new(spec, Vehicles, start, { maxSpeed = o.maxSpeed, offroad = offroad, flat = flat })
	if typeof(o.tune) == "table" then
		s.T = o.tune -- (its own handling, in Shared.Vehicles.Car's shape: Career/Moped's)
	end
	local c = {
		id = id,
		group = if typeof(o.group) == "string" then o.group else "Default",
		opts = o,
		rig = rig,
		model = model,
		sim = s,
		spawnAt = start,
		alive = true,
		enabled = true,
		awake = false,
		still = 0,
		engine = false,
		cranking = false,
		crankToken = 0,
		fuelFinite = typeof(o.fuel) == "number",
		fuel = if typeof(o.fuel) == "number" then math.clamp(o.fuel, 0, 1) else 1,
		lights = o.lights == true,
		locked = o.locked == true,
		sinking = false,
		sinkDone = false,
		sinkToken = 0,
		drowned = {},
		bodies = {},
		seatPlayers = {} :: { [number]: Player },
		input = { throttle = 0, steer = 0, handbrake = false, horn = false, at = 0 },
		simInput = { throttle = 0, steer = 0, handbrake = false, engine = false },
		live = false,
		idle = true,
		lastGas = false,
		hornOn = false,
		hornNext = 0,
		noiseT = 0,
		scrapeT = 0,
		lightsT = 0,
		lightsTouched = false, -- (anyone pressed L on this car: no more automatic headlights)
		lost = 0,
		pedT = {} :: { [any]: number }, -- (players and bystander models)
		attrs = {},
		conns = {},
		noiseScale = if typeof(o.noiseScale) == "number" then o.noiseScale else 1,
		warned = false,
		api = nil :: any,
		hpMax = nil :: number?,
		hp = 0,
		explodeSpeed = nil :: number?,
		wrecked = false,
		burnt = false,
		smoking = false,
		log = {} :: { any }, -- (what it last took and was spared: note)
		litBy = nil :: any, -- (whose fire weapon left it alight: weaponHurt, api.lit)
		hoodAt = nil :: Attachment?,
		jumper = nil :: Player?, -- (who jumped out from behind the wheel, while it's still rolling: driverOf)
	}
	do
		local dc = damageCfg[c.group] or {}
		local hp = if typeof(o.hp) == "number" then o.hp else dc.hp
		if typeof(hp) == "number" and hp > 0 then
			c.hpMax, c.hp = hp, hp
		end
		local ex = if typeof(o.explodeSpeed) == "number" then o.explodeSpeed else dc.explodeSpeed
		c.explodeSpeed = if typeof(ex) == "number" and ex > 0 then ex else nil
	end
	c.api = makeApi(c)
	model:SetAttribute("Floating", true) -- (on its wheels: the map audit's float check skips it)
	setAttr(c, "FreeCar", id)
	setAttr(c, "Group", c.group)
	setAttr(c, "Engine", false)
	setAttr(c, "Lights", c.lights)
	setAttr(c, "Locked", c.locked)
	setAttr(c, "Enabled", true)
	setAttr(c, "Sinking", false)
	setAttr(c, "Fuel", round(c.fuel, 0.005))
	setAttr(c, "MaxSpeed", s.maxSpeed)
	setAttr(c, "Radius", rig.Radius)
	if c.hpMax then
		setAttr(c, "CarHP", 1)
	end
	for i, seat in rig.Seats do
		table.insert(
			c.conns,
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				onOccupant(c, i)
			end)
		)
	end
	for i, prompt in rig.Prompts do
		table.insert(
			c.conns,
			prompt.Triggered:Connect(function(player)
				onDoor(c, player, i)
			end)
		)
	end
	CollectionService:AddTag(model, TAG)
	model.Parent = o.parent or workspace
	table.insert(cars, c)
	filterDirty = true
	refreshPrompts(c)
	if o.engineOn == true then
		setEngine(c, true)
	end
	wake(c) -- (settles onto the ground, then parks)
	return c.api
end

-- Requests and hooks ------------------------------------------------------------------------------------

-- From Main.server's "Drive" (through the night's onRequest). Returns true if it was a car's.
function FreeCar.onRequest(player: Player, action: string, value: any): boolean
	if action ~= "Drive" or typeof(value) ~= "table" or value.car ~= true then
		return false
	end
	local r = riders[player]
	if not r then
		return true
	end
	local c = r.car
	if value.exit == true then
		requestExit(c, player)
		return true
	end
	if r.seat ~= 1 then
		return true
	end
	local inp = c.input
	inp.throttle = clampNum(value.throttle, -1, 1)
	inp.steer = clampNum(value.steer, -1, 1)
	inp.handbrake = value.brake == true
	inp.horn = value.horn == true
	inp.at = os.clock()
	if value.lights == true and os.clock() - c.lightsT > 0.3 and not c.sinking then
		c.lightsT = os.clock()
		c.lightsTouched = true
		c.api.setLights(not c.lights)
	end
	return true
end

-- Destroy every car of a night (nil = all of them), getting everyone out first.
function FreeCar.stopAll(group: string?)
	for i = #cars, 1, -1 do
		local c = cars[i]
		if c and (group == nil or c.group == group) then
			destroyCar(c)
		end
	end
end

-- From the night's onPlayerDied (FreeCar hears Humanoid.Died itself too; either is fine).
function FreeCar.onPlayerDied(player: Player)
	local r = riders[player]
	if not r then
		return
	end
	local c = r.car
	if c.sinking then
		-- The body goes down with the car (it's left on the bottom when the car comes back).
		riders[player] = nil
		if c.seatPlayers[r.seat] == player then
			c.seatPlayers[r.seat] = nil
		end
		if r.died then
			r.died:Disconnect()
		end
		if r.char then
			table.insert(c.bodies, r.char)
		end
		if player.Parent then
			player:SetAttribute("Riding", nil)
			player:SetAttribute("CarLights", nil)
			player:SetAttribute("FreeCarSeat", nil)
		end
		callback(c.opts.onLeave, c.api, player)
		return
	end
	release(c, player, "died")
end

-- Breakable glass (Career: Handling.breakWindow). fn(part, carModel, speed, driver?)
function FreeCar.onSmash(fn: (BasePart, Model, number, Player?) -> ())
	table.insert(smashHandlers, fn)
end

-- Bigfoot / the teacher driven into (the car's already thrown): fn(model, carModel)
function FreeCar.onBigHit(fn: (Model, Model) -> ())
	table.insert(bigHitHandlers, fn)
end

-- Something solid in a moving car's way (SMASH_SPEED or more: its body's sweep met `part`, `at`):
-- a night may say it gives. fn(part, carModel, vel, at, into, driver?, inside?) -> slow?, hp?,
-- felt?, wall?, light? (`vel` flat, `into` how hard against the face it met, studs/s; `driver`: at
-- the wheel, or who jumped out of it). With Shared.Vehicles.Wreck.Knock.BackOut on it's asked at
-- any speed, down to a standstill's first push, and of a ledge too tall for a wheel (`into` the
-- car's speed); `inside`: the car's in a building it broke into (a `wall` gave to it, and it's
-- not Knock.BackClear studs from there yet), and this is no floor under it. nil: a wall, as
-- ever (the crash rules). `slow` (0..0.95 of its speed gone): it gave, the car's through that
-- part from here on, `hp` off it, heard as a crash at `felt`
-- studs/s (nil: a knock). `wall` true: a building's, which a car going fast enough to blow still
-- blows against, broken or not. `light` true: something light (a lamp post, a fence), heard at
-- Shared.Vehicles.Wreck.LightCrash of what it would be. The first to answer has it. The night
-- does the breaking, and tells FreeCar.through what else of it is no wall any more.
type Knock = (
	BasePart,
	Model,
	Vector3,
	Vector3,
	number,
	Player?,
	boolean?
) -> (number?, number?, number?, boolean?, boolean?)
function FreeCar.onKnock(fn: Knock)
	table.insert(knockHandlers, fn)
end

-- Something solid a night says is soft (Career/Ram: a fence, a lamp post, a little thing in a
-- yard): fn(part) -> boolean. A car that runs into nothing but soft things is stopped as by any
-- wall, with a crash's bounce and sound, and takes no wear for it and never goes up of it. Asked
-- only while Shared.Vehicles.Wreck.SoftWear is off; with it on nothing's soft.
function FreeCar.onSoft(fn: (BasePart) -> boolean)
	table.insert(softHandlers, fn)
end

-- A building's floor, a night says (Career/Ram, with Shared.Vehicles' CLEAN_BREAK: a foundation,
-- a ground floor's slab, a porch, on a job): fn(part, wheelY?) -> boolean, number?. A car's
-- never through one. Its body's sweep goes over the floor's edge, where it stopped it or
-- (Career) was let through the floor itself and sank into the room; its wheels go up it,
-- Wreck.Knock.FloorLift more than they climb anything else, and as much more again as fn's second
-- answer for a wheel at wheelY; and going up it is no hard landing (no wear).
function FreeCar.onFloor(fn: (BasePart, number?) -> (boolean, number?))
	table.insert(floorHandlers, fn)
end

-- Every part of `inst` (itself too) driven through by every car from now on (`on`), or back to
-- the usual rules (not `on`: it's put back where it stood).
function FreeCar.through(inst: Instance, on: boolean)
	local function set(p: Instance)
		if p:IsA("BasePart") then
			if on then
				ignorable[p] = true
				addIgnored(p)
			else
				ignorable[p] = nil
				overFloor[p] = nil
				filterDirty = true
			end
		end
	end
	set(inst)
	for _, d in inst:GetDescendants() do
		set(d)
	end
end

-- Wear for every car of `group` spawned from now on (spawn opts override): { hp, explodeSpeed }.
function FreeCar.setDamage(group: string, cfg: DamageCfg?)
	damageCfg[group] = cfg
end

-- A car went up (after its riders were thrown clear): fn(car, pos, speed, riders, driver?, by?)
-- (`by`: whoever's weapon did it, when one did.)
function FreeCar.onExplode(fn: (any, Vector3, number, { Player }, Player?, Player?) -> ())
	table.insert(explodeHandlers, fn)
end

-- The car `inst` is part of (any descendant of its model), if any.
local function carOfPart(inst: Instance?): any
	if not inst then
		return nil
	end
	for _, c in cars do
		if c.alive and (inst == c.model or inst:IsDescendantOf(c.model)) then
			return c
		end
	end
	return nil
end

function FreeCar.carAt(inst: Instance?): Car?
	local c = carOfPart(inst)
	return if c then c.api else nil
end

-- A player's weapon hit the car `inst` belongs to, for `amount` hp (Vehicles.Wreck: a bullet is
-- the gun's Damage × GunMult, a bat swing Bat). Past its hp it goes up; a dead engine goes up at
-- the first hit. True if `inst` was a car's.
-- `what`: which weapon, for the car's log (and one of Shared.Vehicles.Wreck.Lights leaves it alight).
function FreeCar.weaponHit(inst: Instance?, amount: number, by: Player?, what: string?): boolean
	local c = carOfPart(inst)
	if not c then
		return false
	end
	weaponHurt(c, amount, by, what)
	return true
end

-- Every live car (of `group`, if given).
function FreeCar.all(group: string?): { Car }
	local out = {}
	for _, c in cars do
		if c.alive and (group == nil or c.group == group) then
			table.insert(out, c.api)
		end
	end
	return out
end

function FreeCar.carOf(player: Player): Car?
	local r = riders[player]
	return if r then r.car.api else nil
end

-- How much easier this player is to spot: ×LightsSightMult in a car with its headlights on (for a
-- monster profile's sight range; riders also carry the "CarLights" attribute).
function FreeCar.sightMult(player: Player): number
	local r = riders[player]
	return if r and lampsOn(r.car) then Vehicles.LightsSightMult else 1
end

-- Studio / MCP debugging: a snapshot of every car.
function FreeCar.debug(): { { [string]: any } }
	local out = {}
	for _, c in cars do
		local s = c.sim
		local names = {}
		for i = 1, #c.rig.Seats do
			local p = c.seatPlayers[i]
			names[i] = if p then p.Name else false
		end
		table.insert(out, {
			id = c.id,
			group = c.group,
			pos = s.pos,
			speed = Sim.speed(s),
			awake = c.awake,
			engine = c.engine,
			fuel = c.fuel,
			lights = c.lights,
			surface = s.surface,
			air = s.air,
			slope = math.deg(s.slope),
			water = s.depth,
			sinking = c.sinking,
			hp = if c.hpMax then c.hp else nil,
			wrecked = c.wrecked,
			burnt = c.burnt,
			seats = names,
			jumper = if c.jumper then c.jumper.Name else nil, -- (a runaway: who jumped out of it)
			still = c.still,
			idle = c.idle,
			hits = s.hits,
			bob = s.bob,
		})
	end
	return out
end

return FreeCar
