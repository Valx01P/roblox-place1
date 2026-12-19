-- ModuleScript → Server.Nights.Career.Chopper
-- The station's helicopter (docs/CAREER.md, its last bullets: STATION_ROOF, HELI_STEAL).
-- 2026-12-14, the owner: "there's a helicopter on the roof, and somewhere in the police station
-- there's a key to it, so you can rob the helicopter and fly it around, if you crash it into a
-- building tho it explodes".
--
-- A heist's start stands one on the police station's helipad (Neighborhood/PoliceStation's
-- STATION_ROOF: out.PoliceStation.house.heli.pad, a CFrame on the pad facing the way its nose
-- points), shut down: rotors still, lights out, no sound. With no pad in the town (the switch
-- off) there's none, and this part does nothing.
-- The body is the police helicopter's (Career/Helicopter.build: the same hull, boom, skids and
-- rotors on their Motor6Ds), made the station's own here: another name and no police tag (so
-- nothing of Career/Helicopter's, server or client, takes it for the one in the air: no
-- searchlight, not one the wanted's guns are counted against), its searchlight's loose parts and
-- shafts taken off, its engine sounds stopped, its lights out, the rotors' blur hidden. That body
-- is all CanCollide false (it flies through anything), so this one gets unseen boxes welded on
-- that do collide while it stands: the cabin, the boom, the fin and the two skids.
--
-- Stolen and flown (Shared.Nights.Career's HELI_STEAL: Shared.Chopper, every number below is
-- there). `false`: the paragraph above is all of it.
--   The key. One a night, lying at one of the places the station's record names
--   (house.heli.keys: the key board in the ready room, a desk in the offices, the chief's desk,
--   the evidence room's table, a bench in the locker room; all past the staff door), picked by
--   the town's seed. "Take" (E) puts it on you as any key is held (Game.Items: player attr
--   Inv_Key_CareerHeli, a square on the hotbar); not through a wall (Shared.walled, the loot's
--   rule). 7 AM takes it back. Whoever leaves the game with it leaves it where it lay.
--   The doors. Two seats: the pilot's (front right) and one beside it (RIDERS; four as it was
--   first built, two more behind). Locked, a door
--   says "Try the door", rattles and tells you "It's locked. It needs the helicopter key." (as a
--   locked car's door does). With the key on you the same E unlocks it for the night (the key
--   stays in it: it's off your hotbar) and you're in; from then its doors read "Fly" (the
--   pilot's) and "Get in", for anyone. Taking the pilot's seat of the station's own is the
--   station's alarm (Cops.alarm, as a camera's: the station's officers come for you, and a car
--   is called).
--   The flight is the server's (as FreeCar's cars and the police helicopter: one body, the
--   server's to move, the same for everyone who sees it; the pilot's keys come in as "Drive"
--   requests, { career = "Chopper", f, t, u }, and with none for INPUT_TIMEOUT it hangs where
--   it is). Sat in the pilot's seat the rotors run up (SpinUp seconds) before they'll lift.
--   W / S fly it nose first / tail first (Speed / Back), A / D turn it (Turn), Space climbs
--   (Climb), C or Ctrl sinks (Sink: slower the last studs down, so a landing is a soft one).
--   Let go and it stops and hangs there. Flying, it holds itself Hover studs off whatever is
--   under the skids; C / Ctrl takes it down onto it. No higher than Ceiling over the ground,
--   and the town's edges push it back (Edge), as the oxygen's flight. Down, with nobody at the
--   stick, the rotors run down (SpinDown) and it's parked where it stands.
--   Steered by the view (Shared.Chopper.LookFly; 2026-12-15, the owner: "also i know how to go
--   higher on the airplane, but not lower, maybe make it like flying the helicopter backpack"):
--   the "Drive" request carries `look` too, the way the pilot's view looks (a direction and no
--   more: every speed is still worked out here, under the same Speed, Back, Climb, Sink, Turn,
--   Ceiling and Edge). W goes along that line, up and down too, S the other way; the nose comes
--   round to the view at Turn at most; A / D slide it sideways (Side); Space and C / Ctrl are
--   straight up and down on top. A line steeper than Climb or Sink allows is flown slower, not
--   flatter, and from a hover it comes down no faster than its way along has gathered, so not
--   under the line. It's held Hover off what's under it unless it's asked down (C, or the
--   look's share of W / S); asked down within Approach of that it slows along the ground as
--   well, the nearer the slower (and keeps its line), to under Bump as the skids touch: a
--   landing.
--   `false`: steered as the lines above this paragraph say, as it was.
--   What it meets (a box for the cabin, one for the boom and fin, one for the inner rotor,
--   swept along its way each step; the blades' outer third passes through things):
--     a building (a house's or a landmark's walls, roof, doors, panes) at Crash studs/s or
--     more straight at it: it goes up. Slower: stopped against it, and Wear hp a stud/s over
--     Bump off it.
--     the ground, the skids touching at GroundCrash studs/s or more along it, or a hillside
--     met that fast: it goes up. Slower than that and faster than Bump: it skids to a stop,
--     half the wear. Slower than Bump: a landing.
--     anything else solid (a tree, a pole, a fence, a car, a wreck): stopped against it, the
--     same wear; out of hp it goes up.
--     people and creatures: flown through (nobody is run down by it).
--   A player's weapons take its hp as a car's (server/Gun's carTarget: a round is the gun's
--   Damage × Vehicles.Wreck.GunMult; never its own riders'), a grenade's blast by a car's rule
--   (Vehicles.Wreck's BlastNear / BlastFar / BlastHp). It smokes from SmokeBelow of its hp, and
--   at nothing it goes up, wherever it is.
--   Going up: everyone aboard is out of their seat beside it and takes what a blast gives
--   (Grenades.explode × Blast, nobody spared: most of your health, never the last of it unless
--   you were hurt, and flung), burning fuel on the ground under it if that's near, and the
--   shell falls on real physics and burns out where it comes to rest, there till 7 AM.
--   The pilot out in the air (E): they fall as anyone does. The helicopter slows, comes straight
--   down on its own (Drift) and lands on whatever is under it, softly; who's still aboard rides
--   it down.
--   Stolen once, it's a starter vehicle (the owner: "once you steal the helicopter for the first
--   time, it now becomes an available starter vehicle for your missions like the car and it'll
--   be next to it"). The pilot who first takes the station's off its roof (LEFT studs from where
--   it stood, flat or up) has it for good: the player attribute Shared.Chopper.Attr, saved as
--   `Heli` in Data's Career record. From the next heist on, if anyone in the crew has it, one
--   stands beside the crew's car (besideCar: the first clear ground of BESIDE, nose the car's
--   way): no key, no alarm, anyone in the crew flies it. The station's own is still on its
--   roof, locked, its key in the building: two in a town, each as it is. Either one's hold is a
--   car's trunk (Storage.attachCar: its slots, "Load bag" and "Take out" at the hatch behind the
--   cabin, "Unload car" at the truck); the station's opens with its lock.
--   And in base camp (the owner: "it'll be in the base camp also, but not rideable there"):
--   once anyone at base has it, the same body stands in the parking row between the sedan and
--   the muscle car (showAtBase). A thing to look at and walk round: no seats, doors, prompts or
--   tag, not one of `crafts`, so nothing flies it, hurts it or blows it up.
--   Its guns (Shared's CHOPPER_GUNS: Shared.Chopper.Guns, every number is there; the owner:
--   "maybe the police copter on the roof is one of the gun variants"). The stolen helicopter is
--   the armed one, the station's and the crew's own alike: a pod under each side of the cabin
--   (parts GunPodL and GunPodR, straight under the model, each with an Attachment `Muzzle` at
--   its barrels' end, turned the way the nose points; `arm` puts them on after the body's
--   built, unless the body came with them). The pilot's fire button comes in with the keys
--   ("Drive": fire, and aim, the point their view's middle is on): while it's held and the
--   rotors are up, a volley every Gap seconds, one round from each muzzle toward that point,
--   no further round than Arc off the nose (past it the rounds go to the arc's edge) and up to
--   Spread off that. A round is the game's own (server/Gun's cast, then its resolve, with the
--   pod's gun: the minigun's numbers): a creature, a person, a crew mate, a pane, a car, a
--   police car or the police helicopter takes it as it takes a round from a gun in their
--   hands; an officer's plate reads the pod's gun and not what the pilot holds (Gun.mounted,
--   CopTiers' armor). Never this helicopter or anyone in it. Heard as gunfire (Noise, every
--   NoiseGap). Heat: Heat seconds of fire and they shut (a clunk), Cool seconds till they're
--   cold and open again; a shorter burst cools at the same pace. Model attributes Guns (true),
--   Heat (0..1) and Hot. The one in base camp has the pods and nothing that fires them.
--   Everyone sees a volley from the server's "ChopperGuns" (model, { { to, what, normal? } }
--   in muzzle order): client Career/Chopper draws it. `false`: no pods, no fire, as before.
--
--   Chopper.model() -> Model?        the one on the pad (nil: none tonight)
--   Debug: `career chopper [state | roof | key | nokey | where | unlock | lock | sit <seat> |
--   hold f,t,u,secs[,pitch[,yaw]] | fly | hp <n> | boom]` (state: each helicopter and tonight's
--   key; roof: puts you on the station's roof, by the pad; key / nokey: the key on you / off
--   you; where: puts you by tonight's key; unlock / lock: the starter helicopter yours / not
--   yours, from the next heist; sit: unlocks it and sits you in it; hold: the stick held for you
--   that long, 1,0,0,5 is five seconds flat out (LookFly: the second number slides it, and
--   1,0,0,5,-20 is with a look 20° under level, 1,0,0,5,0,90 one level and 90° right of the
--   nose; with no pitch the pilot's own view is the look); fly: the flight's numbers, for
--   timing it; hp: that much off it; boom: it goes up). Of two, the one you're in, else the
--   nearer. Its guns: `career chopper guns` (their heat, and what the rounds since the last
--   `fire` or `trigger` struck), `fire <secs> [ahead | officer [kind] | head [kind] | car |
--   heli | creature]` (the server holds the trigger that long, aimed dead ahead or at the
--   nearest the pods can bear on: an officer on his feet or his head, of that OfficerKind if
--   one's given (patrol, tactical, super, ...), a police car, the police helicopter, a
--   creature), `trigger <secs>` (the pilot's own client holds its fire button that long:
--   their view's aim, as a click).

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Helicopter = require(script.Parent.Helicopter)

local Chopper = {}

local H = Shared.Chopper
local STEAL = H.On == true
local TAG = H.Tag
local KEY = H.Key
local KEY_TAG = "CareerChopperKey" -- (the key where it lies: client Career/Chopper keeps its "E" off through a wall)
local SKID = 4.75 -- studs from the body's middle down to the skids' underside
local RIDER_GROUP = "FreeCarRider" -- (FreeCar's: a rider's body meets nothing)
local INPUT_TIMEOUT = 2 -- seconds with no word from the pilot: nothing's held
local LOST = H.Lost -- (Shared's HELI_PILOTLESS_CRASH: in the air with nobody at the stick)
local FLARE = 12 -- studs over what's under it from where it sinks slower
local BOARD_GRACE = 0.6 -- seconds a seat is given to take its rider before it's asked about them
local LEFT = 14 -- studs from where it stood on the pad, flat or up: it's been flown off the roof
local TRUNK = Vector3.new(0, -2.3, 7.4) -- its hold's hatch, body frame: under the boom, behind the cabin
-- Where one stands beside the crew's car: studs to the car's left and ahead of it, the first
-- that's clear (flat ground, no road, nothing solid within the rotor's reach or the tail's).
local BESIDE = { { 24, 0 }, { 24, -12 }, { 26, 12 }, { 30, -24 }, { 36, 0 }, { 0, -38 }, { 24, -38 }, { -48, 0 } }
local SLIP = 8 -- studs/s it slips off what its rotor or tail came down on, with nobody flying it
local SLIP_FOR = 4 -- seconds of that before it's left where it is
local EXIT_HOLD = 0.5 -- seconds someone put out of it is the server's to hold where they were put (release)
local WARM = Color3.fromRGB(255, 200, 120)
local BOX = Shared.Town
local GUNS = H.Guns -- (its pods: Shared's CHOPPER_GUNS)
local ARMED = STEAL and type(GUNS) == "table" and GUNS.On == true
local FIRE_TIMEOUT = 0.6 -- seconds with no word from the pilot: the trigger's let go
-- 2026-12-14, the owner: "maybe the police copter on the roof is one of the gun variants". The armed
-- one's pods are the police gunship's own (Career/Helicopter's build(at, { guns = true }): a stub
-- wing each side, the pod at its end, its red lens), so the one you steal looks like the one that
-- hunts you at tier 5. false: this file's own pods, slung under the belly (`arm` below), as they
-- were first built.
local PODS_AS_GUNSHIP = true
local POD = Vector3.new(4.3, -2.75, -1) -- a pod's middle, the body's frame (the right one; the left is its mirror)
local POD_DARK = Color3.fromRGB(40, 42, 46)
local POD_STEEL = Color3.fromRGB(122, 126, 132)

-- Where the one in base camp stands. 2026-12-18, the owner: "i dont like how the helicopter is
-- parked at base camp, put it somewhere else there, different spot". It stood in the parking
-- row, on the drive in from the gate between the sedan and the muscle car, its tail toward the
-- sell crate: across the walk from the truck's ramp to the gate and to the crate. `true`: on
-- the open asphalt before the warehouse's dock doors, in the yard's north-east, nose to the
-- yard (west): nothing is parked, sold, bought or walked through there, and its rotor is clear
-- of the lot's lamp posts, the sell crate and the depot's wall.
-- `false`: in the parking row, as it was.
local BASE_BY_THE_DOCK = true
local BASE_DOCK = CFrame.lookAt(Vector3.new(4802, 2.4, 791), Vector3.new(4801, 2.4, 791))

-- How many ride in it. The owner, 2026-12-15: "in the helicopter up to two players can ride at a
-- time, in a car, up to 4 typically, on a moped, only two". So the pilot and one beside them; 4
-- brings back the two cabin seats behind, as it was first built. (A car's four and a moped's two
-- were so already: FreeCar/Rig's front seats and back bench, Moped's DriveSeat and Pillion.)
local RIDERS = 2
-- The seats, in the body's frame (forward is its -Z), and what each door is called.
local SEATS = {
	{ at = Vector3.new(1.35, -2, -3), name = "Pilot's door" },
	{ at = Vector3.new(-1.35, -2, -3), name = "Co-pilot's door" },
	{ at = Vector3.new(1.35, -2, 0.6), name = "Cabin door" },
	{ at = Vector3.new(-1.35, -2, 0.6), name = "Cabin door" },
}
for i = #SEATS, RIDERS + 1, -1 do
	table.remove(SEATS, i)
end
-- What of it meets things in the air: { size, middle } in the body's frame. (The cabin's floor is
-- a little over the skids' underside: what's under it is the skids' business, floorUnder.)
local HULL = {
	{ Vector3.new(7.2, 10.6, 13.6), Vector3.new(0, 0.9, -0.4) }, -- the cabin, skids to rotor hub
	{ Vector3.new(1.8, 5.6, 16.4), Vector3.new(0, 2.8, 14.4) }, -- the boom and the fin
	{ Vector3.new(20, 1, 20), Vector3.new(0, 6.05, 0.6) }, -- the rotor, its inner part
}
-- Where its skids are felt for the floor (the body's frame).
local FEET = {
	Vector3.new(0, 0, -0.4),
	Vector3.new(-3.1, 0, -5.6),
	Vector3.new(3.1, 0, -5.6),
	Vector3.new(-3.1, 0, 4.8),
	Vector3.new(3.1, 0, 4.8),
}
local WALL_FOLDERS = { Shell = true, Windows = true, Doors = true, Boards = true, Cellar = true }

type Craft = {
	model: Model,
	root: BasePart,
	move: AlignPosition,
	turn: AlignOrientation,
	solids: { BasePart },
	seats: { Seat },
	doors: { BasePart },
	prompts: { ProximityPrompt },
	riders: { [number]: Player },
	kind: string, -- "Roof" (the station's, on its pad: its key, its alarm) | "Starter" (the crew's, by their car)
	home: Vector3, -- where it stood when the heist began
	left: boolean, -- flown off from there
	hold: boolean, -- its hold's open (Storage.attachCar: a car's trunk)
	state: string, -- "Whole" | "Wreck"
	locked: boolean,
	awake: boolean, -- (off its anchor: the sim has it)
	landed: boolean,
	perched: boolean, -- landed on something that isn't under its skids
	slip: number, -- seconds it's spent slipping off what its rotor or tail came down on, nobody flying
	lost: boolean, -- (Shared's HELI_PILOTLESS_CRASH) in the air with nobody at the stick: spinning down
	lostAt: number,
	lostDir: number, -- 1 or -1: the way it spins
	lostTurned: number, -- radians it has turned since
	pos: Vector3, -- the body's middle
	yaw: number,
	vel: Vector3, -- along the ground
	vy: number,
	spin: number, -- rad/s it's turning
	pitch: number,
	roll: number,
	rotor: number, -- 0 still .. 1 lifting
	hp: number,
	hpMax: number?, -- its full health when that isn't H.Hp (Chopper.stand: a town brawl's)
	blastMax: number?, -- ...and the most a blast beside it takes (nil: all of it)
	input: { f: number, t: number, u: number, at: number, fire: boolean, aim: Vector3?, look: Vector3? }, -- (look: LookFly)
	auto: { f: number, t: number, u: number, untilT: number, look: Vector3? }?, -- (career chopper hold)
	muzzles: { Attachment }, -- its pods' (none: unarmed)
	heat: number, -- 0 cold .. 1 shut
	hot: boolean, -- shut till they're cold
	volleyAt: number, -- when the next volley's due
	gunNoiseAt: number,
	autoFire: { untilT: number, at: string, kind: string? }?, -- (career chopper fire)
	tally: { [string]: number }, -- what its rounds struck, by kind; "rounds"; "off", the widest off the nose (career chopper guns)
	firedAt: { first: number, last: number },
	groundY: number, -- the ground under it (the ceiling's)
	groundAt: number,
	noiseAt: number,
	bumpAt: number,
	lastPilot: Player?,
	taken: boolean, -- (the station's alarm has been raised for it)
	top: number, -- studs/s, the fastest it's flown (career chopper state)
}
type Rider = { craft: Craft, seat: number, char: Model, since: number, died: RBXScriptConnection? }

local Game: any = nil
local ctx: any = nil
local map: any = nil
local crafts: { Craft } = {}
local byModel: { [Model]: Craft } = {}
local riders: { [Player]: Rider } = {}
local roofCraft: Craft? = nil
local baseCraft: Craft? = nil -- the one that only stands in base camp (showAtBase)
local starterCraft: Craft? = nil -- the crew's own, beside their car (once one of them has flown the station's off)
local key: Model? = nil -- tonight's, where it lies (nil: taken, or none)
local keySpot: any = nil -- its place: the station's record of it ({ name, at, hang? })
local night = 0
local conn: RBXScriptConnection? = nil
local hooked = false
local through: { [Instance]: boolean } = {} -- people and creatures a cast has met: looked past from then
local filterAt = 0
local Flame: any = nil
local GunMod: any = nil -- (server/Gun: its carTarget, and the pods' rounds go its way: cast, resolve)
local gunRng = Random.new()
local lostLog = "nobody's left one in the air yet" -- (career chopper lost: the last one left in the air)

local solid = RaycastParams.new() -- parts and the ground, what's solid
solid.FilterType = Enum.RaycastFilterType.Exclude
solid.RespectCanCollide = true
local earth = RaycastParams.new() -- the ground alone
earth.FilterType = Enum.RaycastFilterType.Include
earth.IgnoreWater = true
earth.FilterDescendantsInstances = { workspace.Terrain }

-- Helpers --------------------------------------------------------------------------------------------

local function sibling(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if m and m:IsA("ModuleScript") then
		local ok, r = pcall(require, m)
		if ok and type(r) == "table" then
			return r
		end
	end
	return nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function toward(v: Vector3, target: Vector3, step: number): Vector3
	local d = target - v
	local m = d.Magnitude
	return if m <= step then target else v + d / m * step
end

local function approach(x: number, target: number, step: number): number
	return if math.abs(target - x) <= step then target else x + math.sign(target - x) * step
end

local function clampNum(v: any, lo: number, hi: number): number
	local n = tonumber(v)
	if not n or n ~= n then
		return 0
	end
	return math.clamp(n, lo, hi)
end

local function lookOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

local function bodyOf(player: Player): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	if not c then
		return nil, nil, nil
	end
	return c, c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- On their feet and free to use their hands.
local function canAct(player: Player): boolean
	return player:GetAttribute("Status") == "Alive"
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("Ragdoll")
		and not player:GetAttribute("CareerDowned")
		and not player:GetAttribute("InCutscene")
		and not player:GetAttribute("Grabbed")
end

local function notify(player: Player, text: string)
	Net.Event:FireClient(player, "Notify", text, WARM)
end

local function sfx(name: string, at: Vector3 | Instance, props: { [string]: any }?)
	-- (Shared's HELI_HALF_AGAIN: every sound of it at H.Quiet of what it was.)
	if props and typeof(props.Volume) == "number" and typeof(H.Quiet) == "number" then
		props.Volume *= H.Quiet
	end
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function setGroup(char: Model, group: string)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

local function setAttr(c: Craft, name: string, value: any)
	if c.model:GetAttribute(name) ~= value then
		c.model:SetAttribute(name, value)
	end
end

-- The station's record of its roof: { pad = CFrame, roof = CFrame, keys = { ... } }, or nil.
local function roof(): any?
	local ps = map and map.PoliceStation
	local house = type(ps) == "table" and ps.house
	local h = type(house) == "table" and house.heli
	if type(h) == "table" and typeof(h.pad) == "CFrame" then
		return h
	end
	return nil
end

-- The body's frame where the sim has it (level: the lean is only drawn).
local function poseOf(c: Craft): CFrame
	return CFrame.new(c.pos) * CFrame.Angles(0, c.yaw, 0)
end

-- What a cast may meet ---------------------------------------------------------------------------------

local function refilter()
	filterAt = os.clock()
	local list: { Instance } = {}
	for _, c in crafts do
		if c.state ~= "Wreck" then
			table.insert(list, c.model)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for inst in through do
		if inst.Parent then
			table.insert(list, inst)
		else
			through[inst] = nil
		end
	end
	for _, name in { "Flames", "CareerPoliceAir" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	solid.FilterDescendantsInstances = list
end

-- People, creatures and small loose things are flown through: looked past, from the first time
-- one's met.
local function passes(inst: Instance): boolean
	if inst == workspace.Terrain or not inst:IsA("BasePart") then
		return false
	end
	local model = inst:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		through[model] = true
		solid:AddToFilter(model)
		return true
	end
	if not inst.Anchored and inst.Size.Magnitude < 4 then
		solid:AddToFilter(inst)
		return true
	end
	-- The neighbourhood's unseen walls (Neighborhood's "Boundary": they keep people on foot in, 70
	-- studs up; no ray's meant to meet them, but these casts go by CanCollide) are flown through
	-- too. A flight's kept in by the town's own box (Edge), which reaches past them, and nobody
	-- can see what they've struck: 2026-12-15, one took 76 of its 100 off it on its way down.
	if inst.Name == "Boundary" and not inst.CanQuery then
		through[inst] = true
		solid:AddToFilter(inst)
		return true
	end
	return false
end

local function cast(origin: Vector3, dir: Vector3): RaycastResult?
	for _ = 1, 5 do
		local r = workspace:Raycast(origin, dir, solid)
		if not r or not passes(r.Instance) then
			return r
		end
	end
	return nil
end

-- The nearest thing one of the hull's boxes meets, moved `move` from `at`, and which box met it
-- (1: the cabin).
local function sweep(at: CFrame, move: Vector3): (RaycastResult?, number)
	local best: RaycastResult? = nil
	local which = 0
	for i, box in HULL do
		for _ = 1, 5 do
			local r = workspace:Blockcast(at * CFrame.new(box[2]), box[1], move, solid)
			if not r or not passes(r.Instance) then
				if r and (not best or r.Distance < best.Distance) then
					best, which = r, i
				end
				break
			end
		end
	end
	return best, which
end

-- "building" (a house's or a landmark's own walls, roof, doors and panes: Shared.walled's rule
-- of what a building is), "ground", or "thing" (whatever else is solid).
local function kindOf(inst: Instance): string
	if inst == workspace.Terrain then
		return "ground"
	end
	local x = inst.Parent
	while x and x ~= workspace do
		if x:IsA("Folder") and WALL_FOLDERS[x.Name] then
			local name = if x.Parent then x.Parent.Name else ""
			if string.sub(name, 1, 6) == "House_" or string.sub(name, 1, 9) == "Landmark_" then
				return "building"
			end
		end
		x = x.Parent
	end
	return "thing"
end

-- The highest thing under its skids, within `reach` of their underside.
local function floorUnder(c: Craft, reach: number): number?
	local cf = poseOf(c)
	local best: number? = nil
	for _, foot in FEET do
		local r = cast(cf:PointToWorldSpace(foot), Vector3.new(0, -(SKID + reach), 0))
		if r and (not best or r.Position.Y > best) then
			best = r.Position.Y
		end
	end
	return best
end

-- The body ---------------------------------------------------------------------------------------------

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

local function unseen(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Parent = parent
	return p
end

local refreshPrompts: (c: Craft) -> ()
local onDoor: (c: Craft, player: Player, i: number) -> ()

-- Its guns (CHOPPER_GUNS): a pod under each side of the cabin, on a stub off the belly: the pod
-- itself (GunPodL on its left, GunPodR on its right, straight under the model), a collar, three
-- barrels, and at the barrels' end the pod's `Muzzle` (an Attachment, turned as the body is:
-- its look is the nose's). Welded on and as the rest of the body is: nothing collides.
local function arm(m: Model, root: BasePart)
	local function piece(name: string, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = if shape then Enum.Material.Metal else Enum.Material.SmoothPlastic
		p.Shape = shape or Enum.PartType.Block
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = root.CFrame * offset
		weld(root, p)
		p.Parent = m
		return p
	end
	local alongZ = CFrame.Angles(0, math.rad(90), 0) -- (a cylinder's axis is its X: this lays it fore and aft)
	local cyl = Enum.PartType.Cylinder
	for _, side in { { "L", -1 }, { "R", 1 } } do
		local x = POD.X * side[2]
		piece("PodStub", Vector3.new(2.2, 0.24, 1.7), CFrame.new(x - side[2] * 1, POD.Y + 0.2, POD.Z + 0.2), POD_DARK)
		local pod =
			piece("GunPod" .. side[1], Vector3.new(3.4, 1, 1), CFrame.new(x, POD.Y, POD.Z) * alongZ, POD_DARK, cyl)
		piece("PodCollar", Vector3.new(0.5, 0.74, 0.74), CFrame.new(x, POD.Y, POD.Z - 1.95) * alongZ, POD_STEEL, cyl)
		for i = 1, 3 do
			local a = math.rad(90 + 120 * (i - 1))
			local at = CFrame.new(x + math.cos(a) * 0.17, POD.Y + math.sin(a) * 0.17, POD.Z - 2.95)
			piece("PodBarrel", Vector3.new(1.5, 0.2, 0.2), at * alongZ, POD_STEEL, cyl)
		end
		local muzzle = Instance.new("Attachment")
		muzzle.Name = "Muzzle"
		muzzle.Parent = pod
		muzzle.WorldCFrame = root.CFrame * CFrame.new(x, POD.Y, POD.Z - 3.7)
	end
end

-- The body, standing with its skids on `at` (a CFrame on the ground, facing the way its nose
-- points), shut down and anchored. Not parented.
local function body(at: CFrame, kind: string): Craft
	local craft =
		Helicopter.build(at * CFrame.new(0, SKID, 0), if ARMED and PODS_AS_GUNSHIP then { guns = true } else nil)
	local m: Model = craft.model
	m:SetAttribute("Gunship", nil) -- (the police gunship's own mark: this one isn't theirs)
	local root: BasePart = craft.root
	if ARMED and not m:FindFirstChild("GunPodL") then
		arm(m, root) -- (the armed one. A body that came with its pods keeps its own.)
	end
	m.Name = if kind == "Starter"
		then "StarterHelicopter"
		elseif kind == "Base" then "BaseHelicopter"
		else "StationHelicopter"
	CollectionService:RemoveTag(m, Helicopter.TAG)
	m:SetAttribute("Hp", nil)
	m:SetAttribute("MaxHp", nil)
	craft.head:Destroy()
	craft.spot:Destroy()
	craft.move.Enabled = false
	craft.turn.Enabled = false
	for _, d in m:GetDescendants() do
		if d:IsA("Beam") or (d:IsA("ObjectValue") and d.Name == "Target") then
			d:Destroy()
		elseif d:IsA("Sound") then
			d:Stop()
		elseif d:IsA("PointLight") then
			d.Enabled = false
		elseif d:IsA("BasePart") and d.Name == "Disc" then
			d.Transparency = 1
		elseif STEAL and d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			d.Material = Enum.Material.SmoothPlastic -- (its lamps and its lens: unlit till it's flown)
		end
	end
	-- What of it is solid.
	local solids: { BasePart } = {}
	for _, s in
		{
			{ "Cabin", Vector3.new(6.4, 6, 12.6), CFrame.new(0, -0.2, -0.4) },
			{ "Boom", Vector3.new(1.8, 2, 14), CFrame.new(0, 1, 14.6) },
			{ "Fin", Vector3.new(0.6, 5, 2.6), CFrame.new(0, 3.2, 21.4) },
			{ "SkidL", Vector3.new(0.6, 0.6, 11.4), CFrame.new(-3.1, -4.45, -0.4) },
			{ "SkidR", Vector3.new(0.6, 0.6, 11.4), CFrame.new(3.1, -4.45, -0.4) },
		}
	do
		local p = unseen("Solid" .. s[1], s[2], root.CFrame * s[3], m)
		p.CanCollide = true
		-- (Not flown: a round finds the body it can see, not this. One that's flown is a thing a car
		-- must stop for, and a car's sim looks for what answers a ray.)
		p.CanQuery = STEAL and kind ~= "Base"
		weld(root, p)
		table.insert(solids, p)
	end
	root.Anchored = true
	local look = root.CFrame.LookVector
	local c: Craft = {
		model = m,
		root = root,
		move = craft.move,
		turn = craft.turn,
		solids = solids,
		seats = {},
		doors = {},
		prompts = {},
		riders = {},
		kind = kind,
		home = root.Position,
		left = false,
		hold = false,
		state = "Whole",
		locked = false,
		awake = false,
		landed = true,
		perched = false,
		slip = 0,
		lost = false,
		lostAt = 0,
		lostDir = 1,
		lostTurned = 0,
		pos = root.Position,
		yaw = math.atan2(-look.X, -look.Z),
		vel = Vector3.zero,
		vy = 0,
		spin = 0,
		pitch = 0,
		roll = 0,
		rotor = 0,
		hp = H.Hp,
		input = { f = 0, t = 0, u = 0, at = 0, fire = false, aim = nil, look = nil },
		auto = nil,
		muzzles = {},
		heat = 0,
		hot = false,
		volleyAt = 0,
		gunNoiseAt = 0,
		autoFire = nil,
		tally = {},
		firedAt = { first = 0, last = 0 },
		groundY = root.Position.Y - SKID,
		groundAt = 0,
		noiseAt = 0,
		bumpAt = 0,
		lastPilot = nil,
		taken = false,
		top = 0,
	}
	return c
end

-- One that can be flown (HELI_STEAL): its seats and doors, what holds it in the air, and the tag
-- the clients and a weapon know it by.
local function fit(c: Craft)
	local m, root = c.model, c.root
	c.move.MaxForce = math.huge
	c.move.MaxVelocity = math.huge
	c.move.Responsiveness = 200 -- (a stiff spring, as FreeCar's: a rigid one falls behind at speed)
	c.turn.RigidityEnabled = true
	c.turn.MaxTorque = math.huge
	c.turn.MaxAngularVelocity = math.huge
	for i, s in SEATS do
		local seat = Instance.new("Seat")
		seat.Name = if i == 1 then "PilotSeat" else "Seat" .. i
		seat.Size = Vector3.new(1.2, 0.06, 1.2)
		seat.CFrame = root.CFrame * CFrame.new(s.at)
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CanTouch = false -- (never sat in by walking into it)
		seat.CanQuery = false
		seat.Massless = true
		seat:SetAttribute("ChopperSeat", i) -- (1 = the pilot's: client Career/Chopper)
		weld(root, seat)
		seat.Parent = m
		c.seats[i] = seat
		local side = if s.at.X < 0 then -1 else 1
		local door = unseen("Door", Vector3.new(0.4, 0.4, 0.4), root.CFrame * CFrame.new(side * 4.1, -1.6, s.at.Z), m)
		weld(root, door)
		local p = Instance.new("ProximityPrompt")
		p.Name = "ChopperDoor"
		p.ObjectText = s.name
		p.KeyboardKeyCode = Enum.KeyCode.E
		p.GamepadKeyCode = Enum.KeyCode.ButtonX
		p.HoldDuration = 0
		p.MaxActivationDistance = 7
		p.RequiresLineOfSight = false
		p.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
		p.Parent = door
		p.Triggered:Connect(function(player: Player)
			onDoor(c, player, i)
		end)
		c.doors[i] = door
		c.prompts[i] = p
	end
	m:SetAttribute("Vehicle", true) -- (Shared.Seated: sat in it, only what's in it is in reach, and the view may pull back)
	m:SetAttribute("Rotor", false)
	m:SetAttribute("Hp", 1)
	-- (The game's health bars, client HealthBars: a model with the "HpBar" tag and a number
	-- attribute of that name, the share of its health left, gets a bar over it as it drops.)
	m:SetAttribute("HpBar", 1)
	CollectionService:AddTag(m, "HpBar")
	-- Its pods, if it has them (CHOPPER_GUNS): the pilot's to fire.
	if ARMED then
		for _, name in { "GunPodL", "GunPodR" } do
			local pod = m:FindFirstChild(name)
			local muzzle = pod and pod:FindFirstChild("Muzzle")
			if muzzle and muzzle:IsA("Attachment") then
				table.insert(c.muzzles, muzzle)
			end
		end
		if #c.muzzles > 0 then
			m:SetAttribute("Guns", true) -- (client Career/Chopper: the fire button, the aim, the heat)
			m:SetAttribute("Heat", 0)
			m:SetAttribute("Hot", false)
		end
	end
	CollectionService:AddTag(m, TAG)
	refreshPrompts(c)
end

local function add(c: Craft, parent: Instance)
	c.model.Parent = parent
	table.insert(crafts, c)
	byModel[c.model] = c
	refilter()
end

-- Its hold: a car's trunk (Storage: its slots, "Load bag" and "Take out" at the hatch behind the
-- cabin, and "Unload car" at the truck). Opened once: a locked one's stays shut.
local function openHold(c: Craft)
	if c.hold then
		return
	end
	c.hold = true
	local hatch = unseen("CareerTrunk", Vector3.new(0.4, 0.4, 0.4), c.root.CFrame * CFrame.new(TRUNK), c.model)
	weld(c.root, hatch)
	local Storage = sibling("Storage")
	if Storage and typeof(Storage.attachCar) == "function" then
		local ok, err = pcall(Storage.attachCar, c.model)
		if not ok then
			warn("[Chopper] no hold: " .. tostring(err))
		end
	end
end

-- Theirs to start a job with: they've flown one off the station's roof (saved: Data's Career
-- record, `Heli`).
local function owns(player: Player): boolean
	return player:GetAttribute(H.Attr) == true
end

local showAtBase: () -> () -- (below: the one that only stands in base camp)

local function grant(player: Player, yes: boolean)
	if owns(player) == yes then
		return
	end
	player:SetAttribute(H.Attr, if yes then true else nil)
	task.defer(showAtBase)
	local Data = Game and Game.Data
	if Data and typeof(Data.save) == "function" then
		task.spawn(pcall, Data.save, player)
	end
end

-- Awake and asleep -------------------------------------------------------------------------------------

local function own(c: Craft)
	if not c.root.Anchored then
		pcall(c.root.SetNetworkOwner, c.root, nil)
	end
end

-- Off its anchor: the sim has it from where it stands.
local function wake(c: Craft)
	if c.awake or c.state == "Wreck" then
		return
	end
	c.awake = true
	local cf = c.root.CFrame
	local look = cf.LookVector
	c.pos = cf.Position
	c.yaw = math.atan2(-look.X, -look.Z)
	c.vel, c.vy, c.spin, c.pitch, c.roll = Vector3.zero, 0, 0, 0, 0
	c.move.Position = c.pos
	c.turn.CFrame = CFrame.Angles(0, c.yaw, 0)
	c.move.Enabled = true
	c.turn.Enabled = true
	for _, p in c.solids do
		p.CanCollide = false -- (the sim keeps it out of things: its boxes would only fight what holds it)
	end
	c.root.Anchored = false
	own(c)
end

-- Parked where the sim left it.
local function sleep(c: Craft)
	if not c.awake then
		return
	end
	c.awake = false
	c.move.Enabled = false
	c.turn.Enabled = false
	c.root.Anchored = true
	c.root.CFrame = poseOf(c)
	c.root.AssemblyLinearVelocity = Vector3.zero
	c.root.AssemblyAngularVelocity = Vector3.zero
	c.vel, c.vy, c.spin = Vector3.zero, 0, 0
	for _, p in c.solids do
		p.CanCollide = true
	end
	setAttr(c, "Rotor", false)
end

-- Getting in and out -----------------------------------------------------------------------------------

function refreshPrompts(c: Craft)
	for i, p in c.prompts do
		local free = c.riders[i] == nil and c.seats[i].Occupant == nil
		p.Enabled = c.state == "Whole" and free
		p.ActionText = if c.locked then "Try the door" elseif i == 1 then "Fly" else "Get in"
	end
end

-- Where whoever sits at seat i gets out: beside their own door, on what's under it; the other
-- side if that one's against a wall; in the air, out of the door and down.
local function exitSpot(c: Craft, i: number): CFrame
	local s = SEATS[i]
	local cf = if c.awake then poseOf(c) else c.root.CFrame
	local side = if s.at.X < 0 then -1 else 1
	local mid = cf:PointToWorldSpace(Vector3.new(0, -1, s.at.Z))
	for _, k in { side, -side } do
		local out = cf:PointToWorldSpace(Vector3.new(k * 5.8, -1, s.at.Z))
		if not cast(mid, out - mid) then
			local under = cast(out, Vector3.new(0, -(SKID + 5), 0))
			if under then
				return CFrame.new(under.Position + Vector3.new(0, 3.1, 0)) * cf.Rotation
			elseif not c.landed then
				return CFrame.new(out) * cf.Rotation
			end
		end
	end
	return CFrame.new(cf:PointToWorldSpace(Vector3.new(side * 5.8, -1, s.at.Z))) * cf.Rotation
end

-- how: "exit" (put beside it), "gone" (left where they are: dead, downed, gone from the game).
local function release(c: Craft, player: Player, how: string)
	local r = riders[player]
	if not r or r.craft ~= c then
		return
	end
	riders[player] = nil
	if c.riders[r.seat] == player then
		c.riders[r.seat] = nil
	end
	if r.died then
		r.died:Disconnect()
	end
	local seat = c.seats[r.seat]
	local char, h, root = bodyOf(player)
	local spot = if how == "exit" and root then exitSpot(c, r.seat) else nil
	local w = seat and seat:FindFirstChild("SeatWeld")
	if w then
		w:Destroy()
	end
	if player.Parent then
		player:SetAttribute("Riding", nil)
		player:SetAttribute("ChopperSeat", nil)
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
			-- (Out in the air, they leave it going its way: set before the body's handed back to them.)
			root.AssemblyLinearVelocity = if c.awake and not c.landed
				then Vector3.new(c.vel.X, math.min(c.vy, 0), c.vel.Z)
				else Vector3.zero
			if spot then
				-- (Handed back in the frame it's moved, a client that hasn't heard of the move yet has
				-- it back in the seat a moment later: Cops' slate.pull has the same note. So for
				-- EXIT_HOLD the body's the server's, where it was put; then it's theirs again.)
				pcall(root.SetNetworkOwner, root, nil)
				local token = night
				local grounded = c.landed or not c.awake
				task.delay(EXIT_HOLD, function()
					if night ~= token or player.Character ~= char or not root.Parent or root.Anchored then
						return
					end
					if riders[player] then
						return
					end
					-- (On the ground it's put back if it strayed; out in the air it's falling, let it.)
					if grounded and (root.Position - spot.Position).Magnitude > 3 then
						char:PivotTo(spot)
						root.AssemblyLinearVelocity = Vector3.zero
					end
					pcall(root.SetNetworkOwner, root, player)
				end)
			else
				pcall(root.SetNetworkOwner, root, player)
			end
		end
	end
	if r.seat == 1 then
		c.input.f, c.input.t, c.input.u = 0, 0, 0
		c.input.fire, c.input.aim, c.input.look = false, nil, nil
		c.auto = nil
		c.autoFire = nil
		-- (Shared's HELI_PILOTLESS_CRASH.) The pilot's out of it in the air, higher than it can
		-- settle from by itself: nobody's flying it, and it goes down spinning (step).
		if LOST.On and c.state == "Whole" and c.awake and not c.landed and not c.lost then
			local floorY = floorUnder(c, LOST.Above + 2)
			local gap = if floorY then c.pos.Y - SKID - floorY else math.huge
			if gap > LOST.Above then
				c.lost = true
				c.lostAt = os.clock()
				c.lostDir = if math.random() < 0.5 then -1 else 1
				c.lostTurned = 0
				lostLog = string.format(
					"%s left it %s over what was under it (%s), going %.0f studs/s",
					player.Name,
					if gap == math.huge then "high" else string.format("%.0f studs", gap),
					how,
					c.vel.Magnitude
				)
				local smoke = c.model:FindFirstChild("Smoke", true)
				if smoke and smoke:IsA("ParticleEmitter") then
					smoke.Enabled = true
				end
			end
		end
	end
	if how == "exit" and seat then
		sfx("CareerCarDoor", seat.Position, { Volume = 0.5, PlaybackSpeed = 1.15 })
	end
	refreshPrompts(c)
end

local function board(c: Craft, player: Player, i: number): boolean
	local char, h, root = bodyOf(player)
	local seat = c.seats[i]
	if not char or not h or not root or h.Health <= 0 or c.state ~= "Whole" or not seat or riders[player] then
		return false
	end
	if c.riders[i] ~= nil or seat.Occupant ~= nil then
		notify(player, "Someone's already in that seat.")
		return false
	end
	-- Out of anything else they're sitting in, and loose (a frozen root would anchor it).
	if h.SeatPart and h.SeatPart ~= seat then
		local old = h.SeatPart:FindFirstChild("SeatWeld")
		if old then
			old:Destroy()
		end
	end
	root.Anchored = false
	c.riders[i] = player
	riders[player] = { craft = c, seat = i, char = char, since = os.clock(), died = nil }
	player:SetAttribute("Riding", true)
	player:SetAttribute("ChopperSeat", i)
	setGroup(char, RIDER_GROUP)
	if i == 1 then
		wake(c)
		c.input.f, c.input.t, c.input.u, c.input.at = 0, 0, 0, 0
		c.input.fire, c.input.aim = false, nil
		c.lastPilot = player
		c.slip = 0
	end
	seat:Sit(h)
	local w = seat:FindFirstChild("SeatWeld") :: Weld?
	if w and w.Part1 == root then
		-- Straight into the seat: the weld alone won't drag the body across a gap in one frame.
		root.CFrame = seat.CFrame * w.C0 * w.C1:Inverse()
	end
	own(c)
	riders[player].died = h.Died:Connect(function()
		task.defer(release, c, player, "gone")
	end)
	sfx("CareerCarDoor", seat.Position, { Volume = 0.5, PlaybackSpeed = 1.15 })
	refreshPrompts(c)
	-- The station's own, taken: its alarm, once (Cops.alarm, as a camera's).
	if i == 1 and c.kind == "Roof" and not c.taken then
		c.taken = true
		local Cops = (Game and Game.Cops) or sibling("Cops")
		local ps = map and map.PoliceStation
		if Cops and typeof(Cops.alarm) == "function" and type(ps) == "table" and ps.house then
			task.spawn(pcall, Cops.alarm, ps.house, c.root.Position, player)
		end
	end
	return true
end

function onDoor(c: Craft, player: Player, i: number)
	if riders[player] or c.state ~= "Whole" or not canAct(player) then
		return
	end
	local door = c.doors[i]
	local _, _, root = bodyOf(player)
	if not door or not root or (root.Position - door.Position).Magnitude > 14 then
		return
	end
	if c.locked then
		local Items = Game and Game.Items
		if not Items or not Items.has(player, KEY) then
			-- (As a locked car's door: the rattle, and the one line.)
			sfx("LockRattle", door.Position, { Volume = 0.6 })
			notify(player, "It's locked. It needs the helicopter key.")
			return
		end
		Items.take(player, KEY) -- (it stays in the lock: open to anyone from here)
		c.locked = false
		sfx("Unlock", door.Position, { Volume = 0.7 })
		openHold(c)
		refreshPrompts(c)
	end
	if c.awake and (not c.landed or c.vel.Magnitude > 3) then
		return -- (not while it's moving)
	end
	board(c, player, i)
end

-- Going up ---------------------------------------------------------------------------------------------

-- It goes up, `at` where it met what it met (or its middle). Everyone aboard is put out beside
-- it and takes the blast with it.
local function explode(c: Craft, at: Vector3, by: Player?)
	if c.state == "Wreck" then
		return
	end
	c.state = "Wreck"
	c.rotor = 0
	c.lost = false
	local token = night
	local m, root = c.model, c.root
	local who = by or c.riders[1] or c.lastPilot
	local vel = if c.awake then Vector3.new(c.vel.X, c.vy, c.vel.Z) else Vector3.zero
	for i = #SEATS, 1, -1 do
		local p = c.riders[i]
		if p then
			release(c, p, "exit")
		end
	end
	c.awake = false
	c.move.Enabled = false
	c.turn.Enabled = false
	CollectionService:RemoveTag(m, TAG) -- (a wreck takes no more, and nothing of it turns)
	m:SetAttribute("Rotor", false)
	m:SetAttribute("Wrecked", true)
	m:SetAttribute("Hp", 0)
	m:SetAttribute("HpBar", 0)
	m:SetAttribute("Vehicle", nil)
	m:SetAttribute("Guns", nil)
	m.Name = m.Name .. "Wreck"
	c.hp = 0
	refreshPrompts(c)
	for _, d in m:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			d.Enabled = d.Name == "Smoke"
		elseif d:IsA("PointLight") or d:IsA("SurfaceGui") then
			d.Enabled = false
		elseif d:IsA("Sound") then
			d:Stop()
		elseif d:IsA("BasePart") then
			if d.Material == Enum.Material.Neon then
				d.Material = Enum.Material.SmoothPlastic
			end
			if d.Name == "Disc" then
				d.Transparency = 1
			end
		end
	end
	-- The shell: loose, on real physics, till it comes to rest.
	for _, p in c.solids do
		p.CanCollide = true
		p.CanQuery = true
	end
	root.Anchored = false
	pcall(root.SetNetworkOwner, root, nil)
	root.AssemblyLinearVelocity = vel * 0.35 + Vector3.new(0, 6, 0)
	root.AssemblyAngularVelocity = Vector3.new(math.random() * 2 - 1, math.random() * 3 - 1.5, math.random() * 2 - 1)
	refilter()
	task.spawn(function()
		local t0 = os.clock()
		while root.Parent and night == token do
			task.wait(0.25)
			local t = os.clock() - t0
			local still = root.AssemblyLinearVelocity.Magnitude < 0.8 and root.AssemblyAngularVelocity.Magnitude < 0.8
			if t > 12 or (t > 1.5 and still) then
				break
			end
		end
		if root.Parent and night == token then
			root.Anchored = true
		end
	end)
	-- The blast, a beat on (nobody's knocked flat while a seat still has them), and the fire.
	task.delay(0.06, function()
		if night ~= token then
			return
		end
		local Grenades = sibling("Grenades")
		if Grenades and typeof(Grenades.explode) == "function" then
			local ok, err = pcall(Grenades.explode, at, who, { scale = H.Blast })
			if not ok then
				warn("[Chopper] the blast failed: " .. tostring(err))
			end
		end
		sfx("CareerCarDoor", at, { Volume = 1, PlaybackSpeed = 0.5 })
		if Flame then
			-- Burning fuel on the ground, if that's near under it.
			if typeof(Flame.patch) == "function" then
				for i = 1, 5 do
					local a = i / 5 * math.pi * 2 + math.random()
					local r = if i == 1 then 0 else 3 + math.random() * 5
					local under = cast(at + Vector3.new(math.cos(a) * r, 2, math.sin(a) * r), Vector3.new(0, -40, 0))
					if under then
						pcall(Flame.patch, under.Position, who, { life = 40 + math.random() * 15 })
					end
				end
			end
			if typeof(Flame.burn) == "function" and m.Parent then
				local hull = m:FindFirstChild("Hull")
				pcall(Flame.burn, m, 60, {
					parts = if hull then { hull } else nil,
					count = 1,
					rate = 80,
					size = 5.5,
					range = 44,
					smoke = true,
					charAfter = 2.5,
				})
			end
		end
	end)
end

-- hp off it (a knock, a weapon, a blast): it smokes from SmokeBelow, and at nothing it goes up.
local function hurt(c: Craft, amount: number, by: Player?)
	if c.state ~= "Whole" or amount <= 0 then
		return
	end
	local full = c.hpMax or H.Hp
	c.hp = math.max(0, c.hp - amount)
	setAttr(c, "Hp", math.floor(c.hp / full * 100 + 0.5) / 100)
	setAttr(c, "HpBar", c.hp / full)
	if c.hp <= full * H.SmokeBelow then
		local smoke = c.model:FindFirstChild("Smoke", true)
		if smoke and smoke:IsA("ParticleEmitter") then
			smoke.Enabled = true
		end
	end
	if c.hp <= 0 then
		explode(c, c.root.Position, by)
	end
end

local function clank(c: Craft, at: Vector3, speed: number)
	local now = os.clock()
	if now - c.bumpAt < 0.3 then
		return
	end
	c.bumpAt = now
	sfx("CareerClank", at, {
		Volume = math.clamp(0.4 + speed / 60, 0.4, 1),
		PlaybackSpeed = 0.6 + math.random() * 0.2,
		RollOffMaxDistance = 300,
	})
	if Game and Game.Noise then
		Game.Noise.emit(at, Vehicles.Noise.Crash, "Crash", c.riders[1] or c.lastPilot)
	end
end

-- A player's weapon on it (server/Gun's carTarget: the amount is the weapon's own).
local function weaponHit(model: Model, amount: number, by: Player?)
	local c = byModel[model]
	if not c or c.state ~= "Whole" then
		return
	end
	local r = by and riders[by]
	if r and r.craft == c then
		return -- (fired from a seat in it: not at it)
	end
	sfx("CareerClank", c.root.Position, {
		Volume = 0.7,
		PlaybackSpeed = 0.9 + math.random() * 0.4,
		RollOffMaxDistance = 300,
	})
	hurt(c, amount, by)
end

-- A blast near it (a grenade, a car going up), by a car's rule.
local function onBlast(pos: Vector3, by: Player?)
	local WR = Vehicles.Wreck
	for _, c in crafts do
		if c.state ~= "Whole" then
			continue
		end
		local d = (c.root.Position - pos).Magnitude
		local amount = if d <= WR.BlastNear
			then (c.blastMax or math.huge)
			elseif d <= WR.BlastFar then WR.BlastHp * (1 - (d - WR.BlastNear) / (WR.BlastFar - WR.BlastNear))
			else 0
		if amount > 0 then
			task.delay(0.25, hurt, c, amount, by)
		end
	end
end

-- Its guns --------------------------------------------------------------------------------------------

-- A round's line: up to `degrees` off `dir`, evenly over the cone (as server/Gun's spread).
local function scatter(dir: Vector3, degrees: number): Vector3
	if degrees <= 0 then
		return dir
	end
	local up = if math.abs(dir.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt(Vector3.zero, dir, up)
	local a = gunRng:NextNumber(0, math.pi * 2)
	local r = math.rad(degrees) * math.sqrt(gunRng:NextNumber())
	return (cf * CFrame.Angles(math.sin(a) * r, math.cos(a) * r, 0)).LookVector
end

-- (career chopper fire: what the server's own hand on the trigger aims at. The nearest of its
-- kind the pods can bear on; with none inside the arc, the nearest. `kind`: an officer's
-- OfficerKind, lower case: patrol, tactical, super, ...)
local function targetOf(c: Craft, at: string, kind: string?): Vector3?
	local from = c.root.Position
	local nose = c.root.CFrame.LookVector
	local best: Vector3?, bestD = nil, math.huge
	local function offer(p: Vector3)
		local off = p - from
		local d = off.Magnitude
		if d > 1 and math.deg(math.acos(math.clamp(off.Unit:Dot(nose), -1, 1))) > GUNS.Arc - 2 then
			d += 1e5 -- (past the arc: after every one inside it)
		end
		if d < bestD then
			best, bestD = p, d
		end
	end
	if at == "officer" or at == "head" then
		local Cops = (Game and Game.Cops) or sibling("Cops")
		local B = Game and Game.Bystanders
		if Cops and B and typeof(B.shootable) == "function" then
			for model, part in B.shootable() do
				local is = string.lower(tostring(model:GetAttribute("OfficerKind")))
				if Cops.isOfficer(model) and not B.isDown(model) and (not kind or is == kind) then
					local head = model:FindFirstChild("Head")
					offer(if at == "head" and head and head:IsA("BasePart") then head.Position else part.Position)
				end
			end
		end
	elseif at == "car" or at == "heli" then
		for _, m in CollectionService:GetTagged(if at == "car" then "CareerPoliceCar" else Helicopter.TAG) do
			if m:IsA("Model") and m:IsDescendantOf(workspace) then
				offer(m:GetPivot().Position)
			end
		end
	elseif at == "creature" then
		local minions = workspace:FindFirstChild("Minions")
		for _, m in (if minions then minions:GetChildren() else {}) do
			if m:IsA("Model") and m:GetAttribute("MinionState") ~= "Dead" then
				offer(m:GetPivot().Position)
			end
		end
	end
	return best
end

-- One volley: a round from each muzzle toward `aim` (nil: dead ahead), held to the arc, each on
-- its own line. server/Gun's own path: what it meets (cast) and what that takes (resolve).
local function volley(c: Craft, pilot: Player, aim: Vector3?, now: number)
	local G = GunMod
	if not G or typeof(G.cast) ~= "function" or typeof(G.resolve) ~= "function" then
		return
	end
	local nose = c.root.CFrame.LookVector
	local ignore: { Instance } = { c.model }
	for _, p in c.riders do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local inRound = pilot:GetAttribute("Status") == "Alive"
	local hits = {}
	for i, muzzle in c.muzzles do
		local from = muzzle.WorldPosition
		local dir = if aim and (aim - from).Magnitude > 1 then (aim - from).Unit else nose
		dir = scatter(GUNS.bear(dir, nose), GUNS.Spread) -- (the arc, then its own scatter)
		c.tally.off = math.max(c.tally.off or 0, math.deg(math.acos(math.clamp(dir:Dot(nose), -1, 1))))
		local hit = G.cast(pilot, from, dir * GUNS.Range, { ignore = ignore })
		-- (Which gun this is, for what asks: an officer's plate, CopTiers' armor, reads the gun in
		-- their hands otherwise.)
		G.mounted = GUNS
		local ok, what = pcall(G.resolve, pilot, GUNS, hit, dir, from, inRound, true)
		G.mounted = nil
		if not ok then
			warn("[Chopper] a round failed: " .. tostring(what))
			what = "Miss"
		end
		-- ("Car" reads "World" from resolve: told apart here for the count.)
		local kind = if hit and hit.kind == "Car" then "Car" else tostring(what)
		c.tally[kind] = (c.tally[kind] or 0) + 1
		hits[i] = {
			to = if hit then hit.position else from + dir * GUNS.Range,
			what = what,
			normal = hit and hit.normal,
		}
	end
	c.tally.rounds = (c.tally.rounds or 0) + #c.muzzles
	if c.firedAt.first == 0 then
		c.firedAt.first = now
	end
	c.firedAt.last = now
	Net.Event:FireAllClients("ChopperGuns", c.model, hits)
	if inRound and now >= c.gunNoiseAt and Game and Game.Noise then
		c.gunNoiseAt = now + GUNS.NoiseGap
		Game.Noise.emit(c.root.Position, GUNS.Noise, "Gunshot", pilot)
	end
end

-- Every step: the trigger, the heat, and the volleys that are due.
local function guns(c: Craft, dt: number)
	if #c.muzzles == 0 then
		return
	end
	local now = os.clock()
	local pilot = c.riders[1]
	local held = c.input.fire and now - c.input.at < FIRE_TIMEOUT
	local aim = c.input.aim
	local auto = c.autoFire
	if auto then
		if now < auto.untilT and pilot then
			held = true
			aim = targetOf(c, auto.at, auto.kind)
		else
			c.autoFire = nil
		end
	end
	local firing = held
		and pilot ~= nil
		and c.awake
		and c.rotor >= 1
		and not c.hot
		and pilot:GetAttribute("Status") == "Alive"
	if firing then
		c.heat = math.min(1, c.heat + dt / GUNS.Heat)
		if c.heat >= 1 then
			c.hot = true -- (shut till they're cold)
			sfx("GunDry", c.root, { Volume = 0.9, PlaybackSpeed = 0.6, RollOffMaxDistance = 90 })
		end
	else
		c.heat = math.max(0, c.heat - dt / GUNS.Cool)
		if c.hot and c.heat <= 0 then
			c.hot = false
		end
	end
	setAttr(c, "Heat", math.floor(c.heat * 20 + 0.5) / 20)
	setAttr(c, "Hot", c.hot)
	if not firing or not pilot then
		return
	end
	if now - c.volleyAt > 0.25 then
		c.volleyAt = now -- (the trigger's just been pulled: the first one goes at once)
	end
	local n = 0
	while now >= c.volleyAt and n < 2 do
		n += 1
		c.volleyAt += GUNS.Gap
		volley(c, pilot, aim, now)
	end
end

-- The flight -------------------------------------------------------------------------------------------

local function touchdown(c: Craft, speed: number)
	local at = c.pos - Vector3.new(0, SKID, 0)
	if speed >= H.GroundCrash then
		explode(c, at, nil)
		return
	end
	if speed > H.Bump then
		clank(c, at, speed)
		hurt(c, (speed - H.Bump) * H.Wear * 0.5, nil)
	else
		sfx("CareerThud", at, { Volume = 0.5, PlaybackSpeed = 0.8, RollOffMaxDistance = 120 })
	end
end

local function step(c: Craft, dt: number)
	local now = os.clock()
	local pilot = c.riders[1]
	local f, t, u = 0, 0, 0
	local line: Vector3? = nil -- (LookFly: the way the pilot's view looks, a unit vector)
	if pilot and now - c.input.at < INPUT_TIMEOUT then
		f, t, u = c.input.f, c.input.t, c.input.u
		line = c.input.look
	end
	local auto = c.auto
	if auto then
		if now < auto.untilT and pilot then
			f, t, u = auto.f, auto.t, auto.u
			line = auto.look or line
		else
			c.auto = nil
		end
	end
	-- The rotors: up with someone at the stick (or still in the air), down once it's landed alone.
	local turning = pilot ~= nil or not c.landed
	c.rotor = if turning then math.min(1, c.rotor + dt / H.SpinUp) else math.max(0, c.rotor - dt / H.SpinDown)
	setAttr(c, "Rotor", turning)
	if c.landed and not pilot and c.rotor <= 0 then
		sleep(c)
		return
	end
	local powered = pilot ~= nil and c.rotor >= 1
	local air = not c.landed
	if c.lost and (pilot or not air) then
		-- (Someone's got to the stick while it fell: theirs again. Its smoke goes by its health.)
		c.lost = false
		lostLog ..= string.format(
			" · %s took the stick %.1f s on",
			if pilot then pilot.Name else "nobody",
			now - c.lostAt
		)
		local smoke = c.model:FindFirstChild("Smoke", true)
		if smoke and smoke:IsA("ParticleEmitter") then
			smoke.Enabled = c.hp <= (c.hpMax or H.Hp) * H.SmokeBelow
		end
	end
	local lost = c.lost
	if now - filterAt > 2 then
		refilter()
	end
	-- What's under it: the floor the skids would meet, and the ground itself (the ceiling's).
	-- (LookFly looks further down: it slows on its way to a landing from Approach up.)
	local floorY = floorUnder(c, (if H.LookFly then math.max(H.Approach, FLARE) else FLARE) + 2)
	local gap = if floorY then c.pos.Y - SKID - floorY else math.huge
	if now - c.groundAt > 0.25 then
		c.groundAt = now
		local g = workspace:Raycast(c.pos + Vector3.new(0, 5, 0), Vector3.new(0, -2000, 0), earth)
		if g then
			c.groundY = g.Position.Y
		end
	end
	-- Round.
	local spinWas = c.spin
	if H.LookFly then
		-- (LookFly, Shared's CHOPPER: the owner, 2026-12-15, "i know how to go higher on the
		-- airplane, but not lower, maybe make it like flying the helicopter backpack".) The nose
		-- comes round to the pilot's view: as fast as it ever turned, easing in over the last of it.
		local to = 0
		local heading = if line then flat(line) else Vector3.zero
		if powered and air and heading.Magnitude > 0.05 then
			local off = (math.atan2(-heading.X, -heading.Z) - c.yaw + math.pi) % (2 * math.pi) - math.pi
			to = math.clamp(off * 4, -H.Turn, H.Turn)
		end
		c.spin = approach(c.spin, to, H.Turn * 5 * dt)
	else
		c.spin = approach(c.spin, if powered and air then -t * H.Turn else 0, H.Turn * 5 * dt)
	end
	if lost then
		-- (HELI_PILOTLESS_CRASH: nobody flying it. Round and round, faster: from the turn it had
		-- before the lines above slowed it.)
		c.spin = approach(spinWas, c.lostDir * LOST.Spin, LOST.Spin / LOST.SpinUp * dt)
		c.lostTurned += math.abs(c.spin) * dt
	end
	c.yaw += c.spin * dt
	-- Along: nose first or tail first, and the town's edges push back.
	local look = lookOf(c.yaw)
	local want = Vector3.zero
	local lineY = 0 -- (LookFly: forward's share of up and down, studs/s)
	local ahead = 0 -- (LookFly: how fast it's asked along its nose, studs/s)
	if powered and H.LookFly then
		-- Forward goes along the view's line, up and down too (S the other way): the nose's way
		-- along the ground, the view's pitch for the rest. Never faster up or down than Climb and
		-- Sink: a steeper line is flown slower, and stays the line. A / D slide it sideways.
		local top = if f >= 0 then f * H.Speed else f * H.Back
		local slope = 0 -- (radians over level)
		if line then
			local p = math.asin(math.clamp(line.Y, -1, 1))
			local level = math.rad(H.LookLevel)
			slope = if math.abs(p) <= level then 0 else p - math.sign(p) * level
		end
		local vy = top * math.sin(slope)
		local k = if vy > H.Climb then H.Climb / vy elseif vy < -H.Sink then H.Sink / -vy else 1
		lineY = vy * k
		if air then
			want = look * (top * math.cos(slope) * k) + Vector3.new(-look.Z, 0, look.X) * (t * H.Side)
			if want.Magnitude > H.Speed then
				want = want.Unit * H.Speed
			end
			-- Asked down (the look, or C) with something under the skids within Approach: no faster
			-- along the ground than the nearness allows, flat out at Approach and under Bump as the
			-- skids touch, and the look's share of down slows by as much, so it keeps its line.
			-- Then the last studs down are slow (below), and its way along slows with them.
			-- Looking down with W held sets it down where it's looked at: it doesn't skid in.
			local down = if u > 0 then u * H.Climb else u * H.Sink
			if gap < H.Approach and lineY + down < 0 then
				local slow = H.Bump - 1
				local cap = slow + (H.Speed - slow) * math.max(gap, 0) / H.Approach
				local along = want.Magnitude
				if along > cap then
					want *= cap / along
					lineY *= cap / along
				end
				local ask = math.max(lineY + down, -H.Sink)
				if gap < FLARE and ask < 0 then
					want *= math.min(1, math.max(3, gap * 1.5) / -ask)
				end
			end
			ahead = want:Dot(look)
		end
	elseif powered and air then
		want = look * (if f >= 0 then f * H.Speed else f * H.Back)
	end
	if air then
		local p = c.pos
		local push = Vector3.new(
			math.max(0, BOX.x0 + H.Edge - p.X) - math.max(0, p.X - (BOX.x1 - H.Edge)),
			0,
			math.max(0, BOX.z0 + H.Edge - p.Z) - math.max(0, p.Z - (BOX.z1 - H.Edge))
		)
		want += push * 1.5
	end
	if lost then
		-- (It keeps most of the way it had, and loses it slowly.)
		c.vel = c.vel * LOST.Keep ^ dt + want * dt
	else
		c.vel = toward(c.vel, want, (if c.landed then 70 else H.Speed / H.Ramp) * dt)
	end
	if lineY < 0 and math.abs(ahead) > 1 then
		-- (LookFly) The look's share of down is no more of itself than its way along is: from a
		-- hover it comes down the line that's looked along, not under it while it gathers way (it
		-- has weight). Up isn't held back so: W with the view up still lifts it over a wall.
		lineY *= math.clamp(c.vel:Dot(look) / ahead, 0, 1)
	end
	-- Up and down.
	local rise = 0
	if powered then
		rise = if u > 0 then u * H.Climb else u * H.Sink
		if H.LookFly then
			rise = math.clamp(rise + lineY, -H.Sink, H.Climb) -- (Space and C, and the look's share)
		end
		if air and (if H.LookFly then rise >= 0 else u >= 0) and gap < H.Hover then
			rise = math.max(rise, (H.Hover - gap) * 6) -- (held off what's under it)
		end
	elseif air then
		rise = -H.Drift
	end
	local above = c.pos.Y - SKID - c.groundY
	if above > H.Ceiling - 30 and rise > 0 then
		rise *= math.clamp((H.Ceiling - above) / 30, 0, 1)
	end
	if above > H.Ceiling then
		rise = math.min(rise, -(above - H.Ceiling) * 2)
	end
	if rise < 0 and gap < FLARE then
		rise = math.max(rise, -math.max(3, gap * 1.5)) -- (the last studs down: a soft one)
	end
	if c.landed and rise < 0 then
		rise = 0
	end
	if lost then
		c.vy = math.max(c.vy - LOST.Gravity * dt, -LOST.Fall) -- (it falls)
	else
		c.vy = approach(c.vy, rise, 90 * dt)
	end
	-- What's in the way.
	local v3 = Vector3.new(c.vel.X, c.vy, c.vel.Z)
	local move = v3 * dt
	if move.Magnitude > 1e-4 then
		local hit, box = sweep(poseOf(c), move)
		if hit then
			local n = hit.Normal
			local closing = -v3:Dot(n)
			if closing > 0 then
				local what = kindOf(hit.Instance)
				if
					lost
					or (what == "building" and closing >= H.Crash)
					or (what == "ground" and closing >= H.GroundCrash)
				then
					c.pos += move.Unit * math.max(0, hit.Distance - 0.1)
					if lost then
						lostLog ..= string.format(
							" · went up on %s (%s) %.1f s and %.1f turns on, at %.0f, %.0f, %.0f, %d aboard",
							what,
							hit.Instance.Name,
							now - c.lostAt,
							c.lostTurned / (2 * math.pi),
							hit.Position.X,
							hit.Position.Y,
							hit.Position.Z,
							(if c.riders[1] then 1 else 0) + (if c.riders[2] then 1 else 0)
						)
					end
					explode(c, hit.Position, nil)
					return
				end
				-- Stopped against it (a little of it back), and the wear.
				local sinking = c.vy <= 0
				v3 += n * closing * 1.1
				c.vel, c.vy = flat(v3), v3.Y
				move = move.Unit * math.max(0, hit.Distance - 0.1)
				if closing > H.Bump then
					clank(c, hit.Position, closing)
					hurt(c, (closing - H.Bump) * H.Wear, nil)
					if c.state ~= "Whole" then
						return
					end
				end
				if n.Y > 0.6 and sinking and not c.landed then
					if not pilot and box ~= 1 and c.slip < SLIP_FOR then
						-- Nobody flying it and its rotor or its tail's come down on something (a lamp
						-- post, a tree, a roof's edge): it slips off, away from where it touched.
						local away = flat(c.pos - hit.Position)
						c.vel = (if away.Magnitude > 0.5 then away.Unit else look) * SLIP
						c.slip += dt
					else
						-- Its belly on something the skids missed (or it never slipped free): it's
						-- down, there, till it's lifted off.
						c.landed = true
						c.perched = true
						c.vy = 0
					end
				end
			end
		end
		c.pos += move
	end
	-- The skids on the floor.
	local rest = if floorY then floorY + SKID else nil
	if rest and c.pos.Y <= rest + 0.02 and c.vy <= 0 then
		c.pos = Vector3.new(c.pos.X, rest, c.pos.Z)
		c.vy = 0
		c.perched = false
		c.slip = 0
		if lost then
			-- (HELI_PILOTLESS_CRASH: it came down on its skids with nobody flying it.)
			local at = c.pos - Vector3.new(0, SKID, 0)
			lostLog ..= string.format(
				" · went up on what was under its skids %.1f s and %.1f turns on, at %.0f, %.0f, %.0f, %d aboard",
				now - c.lostAt,
				c.lostTurned / (2 * math.pi),
				at.X,
				at.Y,
				at.Z,
				(if c.riders[1] then 1 else 0) + (if c.riders[2] then 1 else 0)
			)
			explode(c, at, nil)
			return
		end
		if not c.landed then
			c.landed = true
			touchdown(c, c.vel.Magnitude)
			if c.state ~= "Whole" then
				return
			end
		end
	elseif c.landed and (not rest or c.pos.Y > rest + 0.2) and (not c.perched or c.vy > 0) then
		c.landed = false
		c.perched = false
	end
	c.top = math.max(c.top, c.vel.Magnitude)
	-- Off the station's roof with someone at the stick: it's theirs to start a job with from now on.
	if c.kind == "Roof" and not c.left and pilot and not c.landed then
		local d = c.pos - c.home
		if flat(d).Magnitude > LEFT or d.Y > LEFT then
			c.left = true
			grant(pilot, true)
		end
	end
	-- Where it's drawn: leaning into its way and its turn.
	local along = math.clamp(c.vel:Dot(look) / H.Speed, -1, 1)
	local k = math.min(1, dt * 5)
	local nose = -along * math.rad(11)
	local bank = c.spin / H.Turn * math.rad(12) * math.clamp(c.vel.Magnitude / 40, 0.25, 1)
	if H.LookFly then
		-- (LookFly) Its nose a little further down in a dive and nearer level in a climb, and
		-- banked into a slide.
		nose += math.clamp(c.vy / H.Speed, -0.4, 0.4) * math.rad(15) * math.min(1, c.vel.Magnitude / 20)
		bank -= (if powered and air then t else 0) * math.rad(8)
	end
	if lost then
		-- (Nobody flying it: nose down and rocking as it turns.)
		local since = now - c.lostAt
		local rock = math.rad(LOST.Wobble) * math.min(1, since / LOST.SpinUp)
		nose = rock * (0.6 + 0.4 * math.sin(since * 5.3))
		bank = rock * math.sin(since * 3.7)
	end
	c.pitch += (nose - c.pitch) * k
	c.roll += (bank - c.roll) * k
	c.move.Position = c.pos
	c.turn.CFrame = CFrame.Angles(0, c.yaw, 0) * CFrame.Angles(c.pitch, 0, c.roll)
	-- Heard: an engine, as a car's is (louder).
	if now - c.noiseAt > Vehicles.Noise.Period and c.rotor > 0.3 then
		c.noiseAt = now
		if Game and Game.Noise then
			Game.Noise.emit(c.pos, Vehicles.Noise.Drive * 1.5, "Engine", pilot or c.lastPilot)
		end
	end
end

-- A seat that lost its rider some other way (shot down, a respawn, a broken weld): tidied up.
local function watchRiders(c: Craft)
	local now = os.clock()
	for i, p in c.riders do
		local r = riders[p]
		local _, h = bodyOf(p)
		if not r or r.craft ~= c then
			c.riders[i] = nil
			refreshPrompts(c)
		elseif not p.Parent or not h or h.Health <= 0 or (now - r.since > BOARD_GRACE and c.seats[i].Occupant ~= h) then
			release(c, p, "gone")
		end
	end
end

local function heartbeat(dt: number)
	dt = math.min(dt, 1 / 20)
	for _, c in crafts do
		if c.state ~= "Whole" then
			continue
		end
		watchRiders(c)
		if c.awake then
			local ok, err = pcall(step, c, dt)
			if not ok then
				warn("[Chopper] " .. tostring(err))
			end
		end
		if c.state == "Whole" then
			local ok, err = pcall(guns, c, dt)
			if not ok then
				warn("[Chopper] its guns: " .. tostring(err))
			end
		end
	end
end

-- The key ----------------------------------------------------------------------------------------------

local BRASS = Color3.fromRGB(196, 160, 72)
local FOB = Color3.fromRGB(34, 62, 120)
local STEEL = Color3.fromRGB(150, 154, 160)

local function dropKey()
	local k = key
	key = nil
	if k then
		k:Destroy()
	end
end

-- The key where it lies: `spot.at` on what it lies on (or, `spot.hang`, on its peg against the
-- wall). A ring, a brass key and a blue fob off it, and a "Take".
local function layKey(spot: any, parent: Instance)
	dropKey()
	local m = Instance.new("Model")
	m.Name = "HelicopterKey"
	-- (Built flat against a wall, hanging down from the ring: laid on a table, that's turned on its back.)
	local frame: CFrame = if spot.hang
		then spot.at
		else spot.at * CFrame.new(0, 0.05, -0.65) * CFrame.Angles(-math.pi / 2, 0, 0)
	local function piece(
		name: string,
		size: Vector3,
		off: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = frame * off
		p.Color = color
		p.Material = material
		p.Shape = shape or Enum.PartType.Block
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = m
		return p
	end
	local metal = Enum.Material.Metal
	local flatZ = CFrame.Angles(0, math.rad(90), 0) -- (a cylinder's axis is its X: this turns its face out)
	for i = 0, 5 do
		local a = i * math.pi / 3
		piece(
			"Ring",
			Vector3.new(0.21, 0.035, 0.035),
			CFrame.new(math.sin(a) * 0.17, -0.17 + math.cos(a) * 0.17, 0) * CFrame.Angles(0, 0, -a),
			STEEL,
			metal
		)
	end
	piece("Bow", Vector3.new(0.07, 0.34, 0.34), CFrame.new(-0.2, -0.5, 0) * flatZ, BRASS, metal, Enum.PartType.Cylinder)
	piece("Blade", Vector3.new(0.1, 0.62, 0.06), CFrame.new(-0.2, -0.94, 0), BRASS, metal)
	piece("Tooth", Vector3.new(0.12, 0.1, 0.06), CFrame.new(-0.11, -1.02, 0), BRASS, metal)
	piece("Tooth", Vector3.new(0.09, 0.08, 0.06), CFrame.new(-0.12, -1.18, 0), BRASS, metal)
	piece("Fob", Vector3.new(0.5, 0.86, 0.08), CFrame.new(0.2, -0.8, 0), FOB, Enum.Material.SmoothPlastic)
	piece(
		"FobStripe",
		Vector3.new(0.5, 0.14, 0.09),
		CFrame.new(0.2, -0.58, 0),
		Color3.fromRGB(214, 176, 60),
		Enum.Material.SmoothPlastic
	)
	local handle = piece("Handle", Vector3.new(1, 1.3, 0.3), CFrame.new(0, -0.7, 0), BRASS, metal)
	handle.Transparency = 1
	handle.CanQuery = false
	m.PrimaryPart = handle
	local p = Instance.new("ProximityPrompt")
	p.Name = "TakePrompt"
	p.ActionText = "Take"
	p.ObjectText = "Helicopter key"
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = 5
	p.RequiresLineOfSight = false
	p.Parent = handle
	p.Triggered:Connect(function(player: Player)
		local Items = Game and Game.Items
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		if key ~= m or not Items or not canAct(player) or not head or not head:IsA("BasePart") then
			return
		end
		if (head.Position - handle.Position).Magnitude > 12 then
			return
		end
		-- (Not through a wall: the loot's rule.)
		if Shared.walled(head.Position, handle.Position, { char :: Instance, m }) then
			return
		end
		key = nil
		m:Destroy()
		Items.give(player, KEY)
		sfx("KeyJingle", head.Position, { Volume = 0.6 })
	end)
	CollectionService:AddTag(m, KEY_TAG)
	m.Parent = parent
	key = m
end

-- Tonight's place for it: one of the station's, by the town's seed.
local function pickSpot(): any?
	local r = roof()
	local list = r and r.keys
	if type(list) ~= "table" or #list == 0 then
		return nil
	end
	local seed = if map and typeof(map.Seed) == "number" then map.Seed else 0
	return list[Random.new(seed + 7919):NextInteger(1, #list)]
end

-- Every one of it off them.
local function takeKey(p: Player)
	local Items = Game and Game.Items
	for _ = 1, 8 do
		if not Items or not Items.has(p, KEY) or not Items.take(p, KEY) then
			break
		end
	end
end

local function holder(): Player?
	local Items = Game and Game.Items
	for _, p in Players:GetPlayers() do
		if Items and Items.has(p, KEY) then
			return p
		end
	end
	return nil
end

-- The night -----------------------------------------------------------------------------------------------

local function remove()
	for p, r in riders do
		release(r.craft, p, "gone")
	end
	for _, c in crafts do
		c.model:Destroy()
	end
	table.clear(crafts)
	table.clear(byModel)
	table.clear(riders)
	roofCraft = nil
	starterCraft = nil
	dropKey()
	keySpot = nil
	if STEAL and Game and Game.Items then
		for _, p in Players:GetPlayers() do
			takeKey(p)
			p:SetAttribute("ChopperSeat", nil)
		end
	end
end

function Chopper.model(): Model?
	local c = roofCraft
	return if c and c.model.Parent then c.model else nil
end

local function hook()
	if hooked or not STEAL then
		return
	end
	hooked = true
	pcall(function()
		PhysicsService:RegisterCollisionGroup(RIDER_GROUP)
	end)
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(RIDER_GROUP, "Default", false)
		PhysicsService:CollisionGroupSetCollidable(RIDER_GROUP, RIDER_GROUP, false)
	end)
	local okF, fl = pcall(require, ServerScriptService.Server.Flame)
	Flame = if okF and type(fl) == "table" then fl else nil
	local Gun = Game and Game.Gun
	if not Gun then
		local ok, g = pcall(require, ServerScriptService.Server.Gun)
		Gun = if ok and type(g) == "table" then g else nil
	end
	GunMod = Gun
	if Gun and typeof(Gun.carTarget) == "function" then
		Gun.carTarget(TAG, weaponHit)
	end
	local Grenades = sibling("Grenades")
	if Grenades and typeof(Grenades.onExplode) == "function" then
		Grenades.onExplode(onBlast)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		local r = riders[p]
		if r then
			release(r.craft, p, "gone")
		end
		-- (Gone with the key on them: it's back where it lay.)
		local c = roofCraft
		local spot = keySpot
		local top = ctx and ctx.root
		local heist = top and top:FindFirstChild("Heist")
		if spot and heist and not key and c and c.locked and Game and Game.Items and Game.Items.has(p, KEY) then
			layKey(spot, heist)
		end
	end)
end

function Chopper.init(game_: any, out: any, context: any)
	Game = game_
	map = out
	ctx = context
	hook()
end

-- Is there room for one at `at` (its skids' frame, on the ground)? Level ground that isn't a road
-- (`roads`: a road will do, Chopper.stand's), and nothing solid a stud or more over it within the
-- rotor's reach or along the tail.
local function roomAt(at: CFrame, roads: boolean?): boolean
	local level: number? = nil
	for _, o in
		{ Vector3.zero, Vector3.new(7, 0, 7), Vector3.new(-7, 0, 7), Vector3.new(7, 0, -7), Vector3.new(-7, 0, -7) }
	do
		local r = workspace:Raycast(at:PointToWorldSpace(o) + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), solid)
		if not r then
			return false
		end
		local road = if roads then nil else r.Instance:FindFirstAncestor("Roads")
		if (road and road:IsA("Folder")) or math.abs(r.Position.Y - at.Position.Y) > 1.2 then
			return false
		end
		level = r.Position.Y
	end
	if not level then
		return false
	end
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = solid.FilterDescendantsInstances
	over.RespectCanCollide = true
	for _, box in
		{
			{ CFrame.new(0, 8.5, 0.6), Vector3.new(36, 13, 36) }, -- the rotor's reach, from two studs off the ground up
			{ CFrame.new(0, 8.5, 16), Vector3.new(6, 13, 16) }, -- the tail
		}
	do
		for _, part in workspace:GetPartBoundsInBox(at * box[1], box[2], over) do
			if part ~= workspace.Terrain and not passes(part) then
				return false
			end
		end
	end
	return true
end

-- Beside the crew's car: the first of BESIDE with room, nose the car's way (or the first, if
-- none has: a town that crowded is rare, and it can still lift straight up).
local function besideCar(): CFrame?
	local car = ctx and ctx.car and ctx.car()
	local m = car and car.Model
	if not m or not m:IsA("Model") or not m.Parent then
		return nil
	end
	local cf = m:GetPivot()
	local look = flat(cf.LookVector)
	if look.Magnitude < 0.1 then
		return nil
	end
	look = look.Unit
	local left = Vector3.new(look.Z, 0, -look.X)
	local first: CFrame? = nil
	refilter()
	for _, o in BESIDE do
		local p = cf.Position + left * o[1] + look * o[2]
		local g = workspace:Raycast(p + Vector3.new(0, 40, 0), Vector3.new(0, -120, 0), earth)
		if g then
			local at = CFrame.lookAt(g.Position, g.Position + look)
			first = first or at
			if roomAt(at) then
				return at
			end
		end
	end
	return first
end

-- A heist's start: the helicopter on the pad and its key somewhere in the station; and, once
-- anyone in the crew has flown one off that roof, the crew's own beside their car: no key, no
-- alarm, its hold open.
function Chopper.start(out: any?)
	remove()
	night += 1
	if type(out) == "table" then
		map = out
	end
	local top = ctx and ctx.root
	if not top then
		return
	end
	local parent = top:FindFirstChild("Heist") or top
	local r = roof()
	if r then
		local c = body(r.pad, "Roof")
		if STEAL then
			c.locked = true
			fit(c)
		end
		add(c, parent)
		roofCraft = c
		if STEAL then
			keySpot = pickSpot()
			if keySpot then
				layKey(keySpot, parent)
			end
		end
	end
	if STEAL then
		local theirs = false
		for _, p in (if Game and Game.Nights then Game.Nights.participants() else Players:GetPlayers()) do
			theirs = theirs or owns(p)
		end
		local at = if theirs then besideCar() else nil
		if at then
			local c = body(at, "Starter")
			fit(c)
			add(c, parent)
			openHold(c)
			starterCraft = c
		end
		if #crafts > 0 and not conn then
			conn = RunService.Heartbeat:Connect(heartbeat)
		end
	end
end

-- In base camp, once anyone there has it (the owner: "it'll be in the base camp also, but not
-- rideable there"): the same body in the parking row between the sedan and the muscle car, nose
-- to the fence as they are. Only a thing to look at and walk round: no seats, no doors, no
-- prompt, no tag, never in `crafts` (so it's never stepped, hurt, shot at or blown up, and
-- nothing about it can hurt anyone); it stands there, anchored, till nobody at base has it.
local function baseSpot(): CFrame
	if BASE_BY_THE_DOCK then
		return BASE_DOCK
	end
	local at, look = Vector3.new(4779, 2.4, 744), Vector3.new(0, 0, -1)
	local ok, cars = pcall(function()
		return require(script.Parent.Base).parkedCars()
	end)
	if ok and type(cars) == "table" then
		local a, b
		for _, c in cars do
			if c.kind == "Sedan" then
				a = c.cf
			elseif c.kind == "MuscleCar" then
				b = c.cf
			end
		end
		if a and b then
			-- (Five studs the muscle car's way of the middle: the row's lamp post is on the sedan's side.)
			local mid = a.Position:Lerp(b.Position, 0.5)
			local along = flat(b.Position - a.Position).Unit
			look = flat(a.LookVector).Unit
			at = mid + along * 5 - look * 4.4
		end
	end
	return CFrame.lookAt(at, at + look)
end

function showAtBase()
	local top = ctx and ctx.root
	local theirs = false
	if STEAL and top then
		for _, p in (if Game and Game.Nights then Game.Nights.participants() else Players:GetPlayers()) do
			theirs = theirs or owns(p)
		end
	end
	local c = baseCraft
	if c and (not theirs or not c.model.Parent) then
		c.model:Destroy()
		baseCraft = nil
		c = nil
	end
	if theirs and not c and top then
		local made = body(baseSpot(), "Base")
		made.model.Parent = top
		baseCraft = made
	end
end

function Chopper.clear()
	night += 1
	remove()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	showAtBase() -- (back from a job: whoever came by it tonight sees it in the yard)
end

function Chopper.rebuild(out: any)
	Chopper.clear()
	map = out
end

-- A session's start (at base) and its end.
function Chopper.reset(_difficulty: any?)
	showAtBase()
	task.delay(5, showAtBase) -- (and once the crew's all counted in)
end

function Chopper.stop()
	local c = baseCraft
	baseCraft = nil
	if c then
		c.model:Destroy()
	end
end

-- (Career/BrawlGarage, 2026-12-16: a town brawl's own, where the part isn't started. One that
-- flies at `at` (its skids' frame, on the ground) with `o.hp` for its health (`o.left` of it
-- left; `o.blast`: the most a blast beside it takes): no key, no alarm, no hold, and nobody's to
-- keep (only the station's, flown off its roof, is ever granted). Its model, or nil where there's
-- no room or nothing flies (HELI_STEAL). Chopper.unstand takes that one away, whole or wrecked.)
function Chopper.stand(at: CFrame, o: { [string]: any }): Model?
	local top = ctx and ctx.root
	refilter()
	if not STEAL or not top or not roomAt(at, true) then
		return nil
	end
	local c = body(at, "Starter")
	if typeof(o.hp) == "number" and o.hp > 0 then
		c.hpMax = o.hp
		c.hp = math.clamp(if typeof(o.left) == "number" then o.left else o.hp, 1, o.hp)
	end
	c.blastMax = if typeof(o.blast) == "number" then o.blast else nil
	fit(c)
	add(c, top:FindFirstChild("Heist") or top)
	setAttr(c, "Hp", math.floor(c.hp / (c.hpMax or H.Hp) * 100 + 0.5) / 100) -- (what's left of it, on its bar)
	setAttr(c, "HpBar", c.hp / (c.hpMax or H.Hp))
	if not conn then
		conn = RunService.Heartbeat:Connect(heartbeat)
	end
	return c.model
end

-- (...and `player` sat in seat `i` of that one, as its door does: Career/BrawlGarage's debug.)
function Chopper.seat(model: Instance, player: Player, i: number): boolean
	local c = byModel[model :: Model]
	return c ~= nil and board(c, player, math.clamp(i, 1, #SEATS))
end

function Chopper.unstand(model: Instance)
	local c = byModel[model :: Model]
	if not c then
		return
	end
	for i = #SEATS, 1, -1 do
		local p = c.riders[i]
		if p then
			release(c, p, "exit")
		end
	end
	byModel[c.model] = nil
	local i = table.find(crafts, c)
	if i then
		table.remove(crafts, i)
	end
	c.model:Destroy()
	refilter()
end

function Chopper.onPlayerDied(player: Player)
	local r = riders[player]
	if r then
		release(r.craft, player, "gone")
	end
end

-- The pilot's keys, and anyone's way out: "Drive" requests { career = "Chopper", f, t, u, exit }.
function Chopper.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "Chopper" then
		return nil
	end
	local r = riders[player]
	if not r then
		return true
	end
	local c = r.craft
	if value.exit == true then
		if os.clock() - r.since > 0.4 then
			release(c, player, "exit")
		end
		return true
	end
	if r.seat == 1 then
		c.input.f = clampNum(value.f, -1, 1)
		c.input.t = clampNum(value.t, -1, 1)
		c.input.u = clampNum(value.u, -1, 1)
		c.input.at = os.clock()
		-- (The fire button, and the point their view's middle is on: only a sane one is taken, and
		-- the pods' arc holds whatever it is.)
		local aim = value.aim
		c.input.fire = value.fire == true
		c.input.aim = if typeof(aim) == "Vector3"
				and aim.Magnitude == aim.Magnitude
				and aim.Magnitude < 1e6
			then aim
			else nil
		-- (LookFly: the way their view looks, where forward goes and the nose comes round to. Only
		-- a direction is taken from it: how fast it goes any way is the step's own, as ever.)
		local look = value.look
		local len = if typeof(look) == "Vector3" then look.Magnitude else 0
		c.input.look = if len == len and len > 0.5 and len < 2 then look.Unit else nil
	end
	return true
end

-- Debug --------------------------------------------------------------------------------------------------

local function describe(c: Craft, r: any?): string
	local p = c.root.Position
	local on = if r then p - r.pad.Position else Vector3.zero
	local who = {}
	for i, rider in c.riders do
		table.insert(who, string.format("%s in seat %d", rider.Name, i))
	end
	return string.format(
		"%s at %.0f, %.0f, %.0f (%.1f over the pad, %.1f off its middle) · %s%s · hp %.0f / %d · rotors %.0f%% · %.0f studs/s (%.0f the fastest), %.0f over the ground · %s",
		if c.state == "Wreck"
			then "a wreck"
			elseif not c.awake then "parked"
			elseif c.landed then "down"
			else "in the air",
		p.X,
		p.Y,
		p.Z,
		on.Y,
		flat(on).Magnitude,
		if STEAL then (if c.locked then "locked" else "unlocked") else "not flown (HELI_STEAL is off)",
		if c.taken then ", the alarm raised for it" else "",
		c.hp,
		c.hpMax or H.Hp,
		c.rotor * 100,
		Vector3.new(c.vel.X, c.vy, c.vel.Z).Magnitude,
		c.top,
		p.Y - SKID - c.groundY,
		if #who > 0 then table.concat(who, ", ") else "nobody in it"
	)
end

function Chopper.debug(d: { [string]: any })
	-- career chopper [state | roof | key | nokey | where | unlock | lock | sit <seat> | hold f,t,u,secs[,pitch[,yaw]] | fly | hp <n> | boom
	--   | guns | fire <secs> [ahead | officer [kind] | head [kind] | car | heli | creature] | trigger <secs>]
	d.chopper = function(player: Player, arg: any): string
		local words = {}
		for w in string.gmatch(string.lower(tostring(arg or "state")), "[^%s,]+") do
			table.insert(words, w)
		end
		local what = words[1] or "state"
		local r = roof()
		local c = roofCraft
		local char = player.Character
		if what == "roof" then
			if not r or typeof(r.roof) ~= "CFrame" then
				return "the station has no roof to stand on (STATION_ROOF is off, or no station)"
			elseif not char then
				return "no character"
			end
			char:PivotTo(r.roof + Vector3.new(0, 3.2, 0))
			return "on the station's roof, facing the pad"
		end
		if what == "unlock" or what == "lock" then
			if not STEAL then
				return "HELI_STEAL is off"
			end
			grant(player, what == "unlock")
			return if what == "unlock"
				then "the helicopter's yours: beside the car from the next heist, and in base camp"
				else "the helicopter's not yours any more: none beside the car from the next heist"
		end
		-- (The one they're in, else the nearer of the roof's and the crew's own.)
		local mine = riders[player]
		local crewOwn = starterCraft
		if mine then
			c = mine.craft
		elseif crewOwn and char then
			local at = char:GetPivot().Position
			if not c or (crewOwn.root.Position - at).Magnitude < (c.root.Position - at).Magnitude then
				c = crewOwn
			end
		end
		local yours = ""
		if STEAL then
			-- (and what the next save's Career record says of it: Data.careerPayload)
			local Data = Game and Game.Data
			local ok, rec = pcall(function()
				return Data.careerPayload(player)
			end)
			yours = string.format(
				" · %s (the save's Career.Heli: %s)",
				if owns(player) then "yours to start with" else "not yours to start with yet",
				if ok and type(rec) == "table" then tostring(rec.Heli) else "?"
			) .. (if baseCraft and baseCraft.model.Parent
				then " · one stands in base camp, to look at"
				else " · none in base camp")
		end
		if not c then
			return (
				if not r
					then "no helipad in this town (STATION_ROOF is off, or no station)"
					else "a pad, and nothing on it (no heist running)"
			) .. yours
		end
		if what == "state" then
			local keyLine = "no key (HELI_STEAL is off)"
			if STEAL then
				local has = holder()
				keyLine = if key and keySpot
					then "the key's on " .. tostring(keySpot.name)
					elseif has then "the key's on " .. has.Name
					elseif keySpot then "the key's gone (in the lock, or lost): it was on " .. tostring(
						keySpot.name
					)
					else "no key tonight"
			end
			local other = if c == roofCraft then crewOwn else roofCraft
			return (if c == crewOwn then "the crew's own, " else "")
				.. describe(c, r)
				.. " · "
				.. keyLine
				.. yours
				.. (
					if other
						then " · and " .. (if other == crewOwn then "the crew's own: " else "the roof's: ") .. describe(
							other,
							r
						)
						else ""
				)
		end
		if not STEAL then
			return "HELI_STEAL is off: it only stands there"
		end
		local Items = Game and Game.Items
		if what == "key" then
			if not Items then
				return "no Items"
			end
			if not Items.has(player, KEY) then
				Items.give(player, KEY)
			end
			return "the helicopter's key is on you"
		elseif what == "nokey" then
			takeKey(player)
			return "no key on you"
		elseif what == "where" then
			if not key or not key.PrimaryPart or not char then
				return "the key isn't lying anywhere"
			end
			local at = key.PrimaryPart.Position
			char:PivotTo(CFrame.new(at + Vector3.new(0, 4, 0)))
			return "by the key: " .. tostring(keySpot and keySpot.name)
		elseif what == "sit" then
			local i = math.clamp(math.floor(tonumber(words[2]) or 1), 1, #SEATS)
			c.locked = false
			refreshPrompts(c)
			return if board(c, player, i) then "in seat " .. i else "couldn't sit you in seat " .. i
		elseif what == "hold" then
			if not c.riders[1] then
				return "nobody at the stick (career chopper sit)"
			end
			local secs = math.clamp(tonumber(words[5]) or 3, 0.1, 120)
			-- (LookFly: a look held with it, `pitch` degrees over level and `yaw` degrees to the right
			-- of where its nose is now. With none given, the pilot's own view is the look.)
			local held: Vector3? = nil
			if H.LookFly and tonumber(words[6]) then
				local pitch = math.rad(math.clamp(tonumber(words[6]) or 0, -89, 89))
				local nose = c.root.CFrame.LookVector
				local yaw = math.atan2(-nose.X, -nose.Z) - math.rad(tonumber(words[7]) or 0)
				held = lookOf(yaw) * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)
			end
			c.auto = {
				f = clampNum(words[2], -1, 1),
				t = clampNum(words[3], -1, 1),
				u = clampNum(words[4], -1, 1),
				untilT = os.clock() + secs,
				look = held,
			}
			c.top = 0
			return string.format(
				"held for %.1f s: forward %g, %s %g, up %g%s",
				secs,
				c.auto.f,
				if H.LookFly then "slide" else "turn",
				c.auto.t,
				c.auto.u,
				if held then string.format(", the look %g° over level", tonumber(words[6]) or 0) else ""
			)
		elseif what == "fly" then
			-- (The flight's own numbers, for a test's stopwatch.)
			local look = c.input.look
			local floorY = floorUnder(c, 600)
			return string.format(
				"%s · y %.1f · %.1f over the floor, %.1f over the ground · along %.1f, up %.1f studs/s · nose %.0f°, drawn %.1f° nose down, %.1f° banked right · look %s · hp %.0f",
				if not c.awake then "parked" elseif c.landed then "down" else "air",
				c.pos.Y,
				if floorY then c.pos.Y - SKID - floorY else -1,
				c.pos.Y - SKID - c.groundY,
				c.vel.Magnitude,
				c.vy,
				math.deg(c.yaw) % 360,
				-math.deg(c.pitch),
				-math.deg(c.roll),
				if look
					then string.format(
						"%.1f° over level, %.0f° right of the nose",
						math.deg(math.asin(math.clamp(look.Y, -1, 1))),
						math.deg((c.yaw - math.atan2(-look.X, -look.Z) + math.pi) % (2 * math.pi) - math.pi)
					)
					else "none",
				c.hp
			)
		elseif what == "hp" then
			hurt(c, tonumber(words[2]) or 10, nil)
			return describe(c, r)
		elseif what == "boom" then
			explode(c, c.root.Position, nil)
			return "it goes up"
		elseif what == "out" then
			-- (As E in a seat: you're put out beside it, wherever it is.)
			if not mine then
				return "you're not in one (career chopper sit)"
			end
			release(c, player, "exit")
			return "out of seat " .. mine.seat .. " · " .. describe(c, r)
		elseif what == "lost" then
			return string.format(
				"HELI_PILOTLESS_CRASH %s (over %d studs) · this one %s · the last: %s",
				tostring(LOST.On),
				LOST.Above,
				if c.lost
					then string.format(
						"is going down, %.1f s and %.1f turns on",
						os.clock() - c.lostAt,
						c.lostTurned / (2 * math.pi)
					)
					else "isn't",
				lostLog
			)
		elseif what == "guns" or what == "fire" or what == "trigger" then
			if #c.muzzles == 0 then
				return "it has no guns (CHOPPER_GUNS is off, or it's the one that only stands there)"
			end
			if what == "guns" then
				local t = c.tally
				local n = t.rounds or 0
				local span = c.firedAt.last - c.firedAt.first
				local parts = {}
				for k, v in t do
					if k ~= "rounds" and k ~= "off" then
						table.insert(parts, string.format("%s %d", k, v))
					end
				end
				table.sort(parts)
				return string.format(
					"its guns: heat %.0f%%%s · %d rounds since the last fire or trigger, over %.2f s (%.1f a second) · %s · the widest %.1f° off the nose (arc %d°, scatter %g°), %d studs",
					c.heat * 100,
					if c.hot then ", shut till they're cold" else "",
					n,
					span,
					if span > 0 then (n - #c.muzzles) / span else 0,
					if #parts > 0 then table.concat(parts, ", ") else "nothing struck",
					t.off or 0,
					GUNS.Arc,
					GUNS.Spread,
					GUNS.Range
				)
			end
			if not c.riders[1] then
				return "nobody at the stick (career chopper sit)"
			end
			local secs = math.clamp(tonumber(words[2]) or 1, 0.05, 30)
			table.clear(c.tally)
			c.firedAt.first, c.firedAt.last = 0, 0
			if what == "trigger" then
				-- (Their own client's fire button, held: the view's aim, as a click.)
				Net.Event:FireClient(c.riders[1], "ChopperKey", "fire", secs)
				return string.format("the pilot's fire button held for %.1f s", secs)
			end
			local at = words[3] or "ahead"
			local aimed = if at == "ahead" then nil else targetOf(c, at, words[4])
			if at ~= "ahead" and not aimed then
				return "nothing of that kind to aim at: "
					.. at
					.. " (ahead | officer [kind] | head [kind] | car | heli | creature)"
			end
			c.autoFire = { untilT = os.clock() + secs, at = at, kind = words[4] }
			local off = if aimed then aimed - c.root.Position else nil
			return string.format(
				"the trigger held for %.1f s, aimed %s%s",
				secs,
				at,
				if off
					then string.format(
						": %.0f studs off, %.0f° off the nose",
						off.Magnitude,
						math.deg(math.acos(math.clamp(off.Unit:Dot(c.root.CFrame.LookVector), -1, 1)))
					)
					else ""
			)
		end
		return "career chopper state | roof | key | nokey | where | unlock | lock | sit <seat> | hold f,t,u,secs[,pitch[,yaw]] | fly | hp <n> | boom | out | lost | guns | fire <secs> [ahead | officer [kind] | head [kind] | car | heli | creature] | trigger <secs>"
	end
end

return Chopper
