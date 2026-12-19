-- ModuleScript → Server.Nights.Career.Parked
-- Cars to steal (docs/CAREER.md, "Parked cars"). Every heist two or three of the Creator Store cars
-- (ServerStorage.CreatorStore.Cars, never the job's FamilyCar) stand on driveways nothing else is
-- on (Neighborhood's house.drive / driveTaken; never the party house's), nose in or backed in,
-- locked, keys gone. At a home with a garage the car stands in the garage instead (house.
-- garageBay). They're Career FreeCars like the job's: they wear, crash, burn and blow up
-- (Career/Wrecks), and each has a trunk (Storage.attachCar).
--   • In: a Lockpick on the driver's door ("Pick the lock", hold PICK_TIME s, less with the
--     Locksmith perk: Shared.pickTime; silent, soft ticks only you hear, as at a door: Tools.
--     pickStart. Tools' tool-prompt contract, so it shows only to whoever brought a pick and
--     steps over the door's own prompt). Or force: any weapon of a player's on a locked one (a
--     bat, a round, a blast) puts the glass in and it's open, and the alarm goes: the horn and
--     the lights for ALARM_TIME s, Noise every ALARM_GAP s (residents hear it), and a neighbour
--     calls it in after ALARM_CALL s (Cops.dispatch(house, "alarm")).
--   • Starting it: no keys. Without Hotwiring (Shared upgrade "Hotwire") W only gets "No keys";
--     with it, W puts you under the dash for its `seconds` and it turns over (stay in the seat).
--     Once wired it starts like any car.
--   • The chop spot: a tarp beside the truck, a work lamp over it. A stolen car stopped on it:
--     "Chop it" on the car, out of it (G; hold CHOP_HOLD s, the car's name and price on the
--     prompt): whatever's in its trunk is put down on the tarp's edge (Storage.spillCar), everyone
--     in it is put out, it's gone, and its price is split between the crew (Session.payOut
--     through ctx.payOut).
--     Price: the model's value × (CHOP_FLOOR + the rest × its hp); a burnt one's worth nothing.
--   Parked.init(Game, out, ctx) · start(out) · clear() · stop() · debug(d):
--   `career parked [list | here | pick | smash | chop | sell | clear]` · `career hotwire [0|1]`

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Parts = require(script.Parent.Neighborhood.Parts)

local Parked = {}

local GROUP = "Career" -- (Session's FreeCar group: Wrecks' wear and blasts)
local COUNT_MIN, COUNT_MAX = 2, 3
-- A car in a garage (house.garageBay): the ray that finds the slab starts this far over it, under
-- the ceiling (a driveway's starts 12 up), and the car is set down from this far over the slab (a
-- driveway's from 2.5, which would put a pickup's roof in the garage's ceiling).
local GARAGE_RAY_UP = 4
local GARAGE_DROP = 1
local PICK_TIME = 6
local PICK_REACH = 6
local ALARM_TIME = 24
local ALARM_CALL = 8
local ALARM_GAP = 1.5
local ALARM_NOISE = 230
local CHOP_RADIUS = 11 -- studs from the tarp's middle (flat)
local CHOP_HOLD = 3
local CHOP_REACH = 10 -- studs from the car's middle: from any door, either end
local CHOP_FLOOR = 0.4 -- of the value, a wreck on its last legs
local TICK = 0.25
local QUIET = Color3.fromRGB(220, 212, 196)
local TOOL_TAG = "CareerToolPrompt"

-- What each is worth at the chop spot, and its name in the feed.
local CARS: { [string]: { value: number, name: string } } = {
	Sedan = { value = 700, name = "the sedan" },
	SUV = { value = 950, name = "the SUV" },
	Minivan = { value = 550, name = "the minivan" },
	PickupBronze = { value = 450, name = "the old pickup" },
	PickupBlue = { value = 650, name = "the pickup" },
	MuscleCar = { value = 1400, name = "the muscle car" },
}
-- Which a house of that kind has.
local BY_KIND: { [string]: { string } } = {
	Rich = { "MuscleCar", "SUV", "Sedan" },
	Hood = { "PickupBronze", "Minivan", "PickupBlue" },
	default = { "Sedan", "SUV", "Minivan", "PickupBlue", "PickupBronze" },
}

type Entry = {
	car: any,
	model: Model,
	kind: string,
	name: string,
	value: number,
	house: any?,
	picks: { ProximityPrompt },
	hotwired: boolean,
	wiring: Player?,
	alarmUntil: number,
	alarmCalled: boolean,
	alarmAt: number,
	alarmNoiseAt: number,
	alarmBy: Player?,
	forced: boolean,
	token: number,
	chopPrompt: ProximityPrompt?,
}

local Game: any = nil
local ctx: any = nil
local FreeCar: any = nil
local entries: { Entry } = {}
local byModel: { [Model]: Entry } = {}
local folder: Folder? = nil
local chop: { model: Model, centre: Vector3 }? = nil
local holdStart: { [Player]: number } = {}
local lastLine: { [Player]: { [string]: number } } = {}
local tickConn: RBXScriptConnection? = nil
local token = 0
local rng = Random.new()

local gs = Net.gameState()

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function notify(player: Player, text: string, key: string?, gap: number?)
	if key then
		local seen = lastLine[player]
		if not seen then
			seen = {}
			lastLine[player] = seen
		end
		local t = os.clock()
		if t - (seen[key] or -math.huge) < (gap or 4) then
			return
		end
		seen[key] = t
	end
	Net.Event:FireClient(player, "Notify", text, QUIET)
end

local function sfx(name: string, at: Vector3 | Instance, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function noise(at: Vector3, radius: number, kind: string, by: Player?)
	if Game and Game.Noise then
		pcall(Game.Noise.emit, at, radius, kind, by)
	end
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function freeCar(): any
	if FreeCar == nil then
		local mod = ServerScriptService.Server:FindFirstChild("Vehicles")
		mod = mod and mod:FindFirstChild("FreeCar")
		local ok, m = pcall(require, mod)
		FreeCar = if ok and typeof(m) == "table" then m else false
	end
	return FreeCar or nil
end

local function hasGear(player: Player, id: string): boolean
	local Storage = sibling("Storage")
	return Storage ~= nil and typeof(Storage.hasGear) == "function" and Storage.hasGear(player, id) == true
end

local function hotwireLevel(player: Player): number
	local Upgrades = sibling("Upgrades")
	return if Upgrades and typeof(Upgrades.level) == "function" then Upgrades.level(player, "Hotwire") else 0
end

local function hotwireSeconds(): number
	for _, u in Shared.Upgrades do
		if u.id == "Hotwire" then
			return tonumber(u.seconds) or 5
		end
	end
	return 5
end

-- The floor straight down from `p` (nil over nothing), skipping `skip`.
local function groundAt(p: Vector3, skip: { Instance }, up: number?): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local hit = workspace:Raycast(p + Vector3.new(0, up or 12, 0), Vector3.new(0, -40, 0), params)
	return hit and hit.Position
end

local function bodies(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- The alarm ---------------------------------------------------------------------------------------

local function alarm(e: Entry, by: Player?)
	local t = os.clock()
	if e.alarmUntil > t then
		return
	end
	e.alarmUntil = t + ALARM_TIME
	e.alarmAt = t
	e.alarmNoiseAt = 0
	e.alarmBy = by
	e.alarmCalled = false
end

local function alarmStep(e: Entry, t: number)
	local m = e.model
	if not m.Parent then
		return
	end
	if e.alarmUntil <= t or e.car.isBurnt() then
		if m:GetAttribute("CarAlarm") then
			m:SetAttribute("CarAlarm", nil)
			m:SetAttribute("Horn", false)
			pcall(e.car.setLights, e.car.engineOn() and e.car.driver() ~= nil)
		end
		return
	end
	m:SetAttribute("CarAlarm", true)
	-- (half a second on, half off: the horn and the lights together)
	local on = math.floor((t - e.alarmAt) * 2) % 2 == 0
	if m:GetAttribute("Horn") ~= on then
		m:SetAttribute("Horn", on)
		pcall(e.car.setLights, on)
	end
	if t >= e.alarmNoiseAt then
		e.alarmNoiseAt = t + ALARM_GAP
		noise(e.car.position(), ALARM_NOISE, "CarAlarm", e.alarmBy)
	end
	if not e.alarmCalled and t - e.alarmAt >= ALARM_CALL then
		e.alarmCalled = true
		local Cops = sibling("Cops")
		if Cops and typeof(Cops.dispatch) == "function" then
			pcall(Cops.dispatch, e.house or e.car.position(), "alarm")
		end
	end
end

-- Getting in --------------------------------------------------------------------------------------

local function picksOff(e: Entry)
	for _, p in e.picks do
		p:SetAttribute("On", false)
		p.Enabled = false
	end
	table.clear(e.picks)
end

local function unlocked(e: Entry)
	pcall(e.car.setLocked, false)
	picksOff(e)
end

-- The glass in (a player's weapon on a locked one): open, and the alarm.
local function forceIn(e: Entry, by: Player?)
	if e.forced or e.car.isBurnt() then
		return
	end
	e.forced = true
	local at = e.car.position()
	sfx("CareerGlass" .. rng:NextInteger(1, 3), at, { Volume = 0.9, RollOffMaxDistance = 90 })
	noise(at, 70, "Glass", by)
	if e.car.isLocked() then
		unlocked(e)
	end
	alarm(e, by)
end

-- The pick at work on a car's lock, in the picker's own ears only: the same sound as a door's
-- (Career/Tools: soft ticks while it's worked, one low click as it gives). `fn`: "pickStart"
-- (player, where, the hold's seconds) | "pickStop" (player) | "pickGave" (player, where).
local function pickSfx(fn: string, player: Player, at: Vector3?, seconds: number?)
	local Tools = sibling("Tools")
	if Tools and typeof(Tools[fn]) == "function" then
		Tools[fn](player, at, seconds, 1.7) -- (pickStart's pitch: a shade under a house door's)
	end
end

local function pickPrompt(e: Entry, door: BasePart)
	local p = Instance.new("ProximityPrompt")
	p.Name = "LockpickPrompt"
	p.ActionText = "Pick the lock"
	p.ObjectText = if door:GetAttribute("Seat") == 1 then "Driver's door" else "Door"
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = PICK_TIME
	p.MaxActivationDistance = PICK_REACH
	p.RequiresLineOfSight = false
	p:SetAttribute("Tool", "Lockpick")
	p:SetAttribute("Action", "Pick the lock")
	p:SetAttribute("Hold", PICK_TIME)
	p:SetAttribute("On", true)
	p:SetAttribute("Over", true)
	p.Parent = door
	CollectionService:AddTag(p, TOOL_TAG)
	table.insert(e.picks, p)
	-- (PICK_TIME is the lock's own hold; each player's is Shared.pickTime's, less with the Locksmith
	-- perk, none at its top: `mine`. Client Career/Carry sets the prompt's hold to it on their screen.)
	p.PromptButtonHoldBegan:Connect(function(player)
		holdStart[player] = os.clock()
		local mine = Shared.pickTime(player, PICK_TIME)
		if mine > 0 and e.car.isLocked() and hasGear(player, "Lockpick") then
			pickSfx("pickStart", player, door.Position, mine)
		end
	end)
	p.PromptButtonHoldEnded:Connect(function(player)
		pickSfx("pickStop", player)
	end)
	p.Triggered:Connect(function(player)
		pickSfx("pickStop", player)
		local t0 = holdStart[player]
		holdStart[player] = nil
		local mine = Shared.pickTime(player, PICK_TIME)
		local r = rootOf(player)
		if
			not heist()
			or (mine > 0 and (not t0 or os.clock() - t0 < mine * 0.8)) -- (none: a press, nothing to last)
			or not e.car.isLocked()
			or e.car.isBurnt()
			or not r
			or (r.Position - door.Position).Magnitude > PICK_REACH + 4
			or not hasGear(player, "Lockpick")
		then
			return
		end
		unlocked(e)
		pickSfx("pickGave", player, door.Position)
	end)
end

-- Every door spot (FreeCar's rig: parts named FreeCarDoor, attribute Seat): a pick at each, so
-- whichever door you're at, it's the lock (and the door's own prompt steps aside: Over).
local function pickPrompts(e: Entry)
	for _, d in e.model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "FreeCarDoor" then
			pickPrompt(e, d)
		end
	end
end

-- Starting it: no keys. Hotwiring, or nothing.
local function canStart(e: Entry, player: Player): (boolean, string?)
	if e.hotwired then
		return true, nil
	end
	if hotwireLevel(player) <= 0 then
		return false, "No keys in it. You'd have to know how to hotwire it."
	end
	if e.wiring then
		return false, nil
	end
	e.wiring = player
	local secs = hotwireSeconds()
	local tok = e.token
	local key = "wire" .. e.token
	notify(player, "Under the dash for the wires...")
	Net.Event:FireClient(player, "SfxStart", key, "CareerPick", e.car.position(), {
		Volume = 0.25,
		PlaybackSpeed = 0.75,
		Looped = true,
		MaxTime = secs + 0.5,
		RollOffMaxDistance = 20,
	})
	task.delay(secs, function()
		Net.Event:FireClient(player, "SfxStop", key)
		e.wiring = nil
		if e.token ~= tok or not e.model.Parent or e.car.isBurnt() or e.car.isWrecked() then
			return
		end
		if e.car.driver() ~= player then
			notify(player, "You let go of the wires.")
			return
		end
		e.hotwired = true
		e.model:SetAttribute("Hotwired", true)
		e.car.crank()
		notify(player, "It turns over. The chop spot by the truck pays for it.", "chopHint", 600)
	end)
	return false, nil
end

-- "Chop it": on the car itself, so it's there wherever on the tarp it stopped. On G (the doors
-- keep E), and out of it: from a seat no prompt shows (client Vehicles/FreeCar). Off till the
-- tick finds it on the tarp.
local function addChopPrompt(e: Entry)
	local root = e.model.PrimaryPart
	if not root then
		return
	end
	local mid = e.model:GetBoundingBox()
	local at = Instance.new("Attachment")
	at.Name = "ChopAt"
	at.Position = root.CFrame:PointToObjectSpace(mid.Position)
	at.Parent = root
	local p = Instance.new("ProximityPrompt")
	p.Name = "ChopPrompt"
	p.ActionText = "Chop it"
	p.ObjectText = ""
	p.KeyboardKeyCode = Enum.KeyCode.G
	p.GamepadKeyCode = Enum.KeyCode.ButtonY
	p.HoldDuration = CHOP_HOLD
	p.MaxActivationDistance = CHOP_REACH
	p.RequiresLineOfSight = false
	p.Enabled = false
	p.Parent = at
	e.chopPrompt = p
	p.Triggered:Connect(function(player)
		Parked.chop(player)
	end)
end

-- Spawning -----------------------------------------------------------------------------------------

local function carLib(): Instance?
	local store = ServerStorage:FindFirstChild("CreatorStore")
	return store and store:FindFirstChild("Cars")
end

local function spawnAt(kind: string, cf: CFrame, house: any?, paved: boolean?): Entry?
	local F = freeCar()
	local lib = carLib()
	local tpl = lib and lib:FindFirstChild(kind)
	local info = CARS[kind]
	if not F or not tpl or not tpl:IsA("Model") or not info then
		return nil
	end
	token += 1
	local e: Entry = {
		car = nil,
		model = nil :: any,
		kind = kind,
		name = info.name,
		value = info.value,
		house = house,
		picks = {},
		hotwired = false,
		wiring = nil,
		alarmUntil = 0,
		alarmCalled = false,
		alarmAt = 0,
		alarmNoiseAt = 0,
		alarmBy = nil,
		forced = false,
		token = token,
		chopPrompt = nil,
	}
	local ok, car = pcall(F.spawn, tpl, cf, {
		group = GROUP,
		parent = folder,
		offroadMult = 0.6,
		engineOn = false,
		lights = false,
		locked = true,
		respawnPoints = { cf },
		noiseScale = 1,
		canStart = function(_car: any, player: Player)
			return canStart(e, player)
		end,
		onLocked = function(_car: any, player: Player, _seat: number): (boolean | string)?
			if hasGear(player, "Lockpick") then
				return "Locked. The driver's door: pick it."
			end
			return "Locked. A lockpick would do it, or the glass."
		end,
		onWeaponHit = function(_car: any, _amount: number, by: Player?)
			forceIn(e, by)
		end,
		onBoard = function(_car: any, player: Player, seat: number)
			if seat == 1 and not e.hotwired then
				notify(
					player,
					if hotwireLevel(player) > 0
						then "No keys. W, and work the wires under the dash."
						else "No keys in it.",
					"noKeys",
					20
				)
			end
		end,
	})
	if not ok or not car then
		warn("[Career/Parked] FreeCar.spawn failed:", car)
		return nil
	end
	e.car = car
	e.model = car.Model
	e.model.Name = "Parked_" .. kind
	e.model:SetAttribute("Parked", true)
	e.model:SetAttribute("ChopValue", info.value)
	local Storage = sibling("Storage")
	if Storage and typeof(Storage.attachCar) == "function" then
		pcall(Storage.attachCar, e.model)
	end
	local Base = sibling("Base")
	if not paved and Base and typeof(Base.bareUnder) == "function" then
		pcall(Base.bareUnder, e.model, 4)
	end
	pickPrompts(e)
	addChopPrompt(e)
	table.insert(entries, e)
	byModel[e.model] = e
	return e
end

-- Where a car is put down on a spot (house.drive, or house.garageBay with `garage`): nose up it
-- to the house, or (now and then) backed in. On a driveway a little askew; in a garage square to
-- it, the ray for the slab cast from under the ceiling and the car set down from just over the
-- slab.
local function driveCF(drive: CFrame, skip: { Instance }, garage: boolean?): CFrame?
	local at = drive.Position
	local g = groundAt(at, skip, if garage then GARAGE_RAY_UP else nil)
	if not g or (garage and math.abs(g.Y - at.Y) > 1) then
		return nil
	end
	local toHouse = -drive.LookVector -- (the spot's Z runs up the drive: the house is behind it)
	local look = if rng:NextNumber() < 0.35 then -toHouse else toHouse
	local p = g + Vector3.new(0, if garage then GARAGE_DROP else 2.5, 0)
	local yaw = if garage then 0 else rng:NextNumber(-0.06, 0.06)
	return CFrame.lookAt(p, p + flat(look)) * CFrame.Angles(0, yaw, 0)
end

-- Would a new car at `bay` come to rest on the garage's slab? FreeCar looks for the ground under a
-- new car from 40 studs up (Sim's first probe), through whatever is marked CarIgnore: Neighborhood
-- marks a garage's roof and ceiling (Houses.garage). Anything else over the bay, and it would land
-- on that: the centre and about where the wheels go are tried.
local function landsOnSlab(bay: CFrame, skip: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local list = table.clone(skip)
	for _, off in
		{
			Vector3.new(0, 40, 0),
			Vector3.new(4.5, 40, 9),
			Vector3.new(-4.5, 40, 9),
			Vector3.new(4.5, 40, -9),
			Vector3.new(-4.5, 40, -9),
		}
	do
		local landed = false
		for _ = 1, 8 do
			params.FilterDescendantsInstances = list
			local hit = workspace:Raycast(bay * off, Vector3.new(0, -60, 0), params)
			if not hit then
				break
			elseif math.abs(hit.Position.Y - bay.Position.Y) < 1 then
				landed = true
				break
			elseif hit.Instance == workspace.Terrain or not hit.Instance:GetAttribute("CarIgnore") then
				break
			end
			table.insert(list, hit.Instance)
		end
		if not landed then
			return false
		end
	end
	return true
end

-- Where a car goes at this house: in its garage if it has one (and a car can be put there),
-- else on its driveway.
local function spotCF(h: any, skip: { Instance }): CFrame?
	local bay = h.garageBay
	if typeof(bay) == "CFrame" and landsOnSlab(bay, skip) then
		local cf = driveCF(bay, skip, true)
		if cf then
			return cf
		end
	end
	return driveCF(h.drive, skip)
end

local function spawnParked(out: any)
	local houses = if out and typeof(out.Houses) == "table" then out.Houses else {}
	local spots = {}
	for _, h in houses do
		if typeof(h.drive) == "CFrame" and not h.driveTaken and h.kind ~= "Party" then
			table.insert(spots, h)
		end
	end
	for i = #spots, 2, -1 do
		local j = rng:NextInteger(1, i)
		spots[i], spots[j] = spots[j], spots[i]
	end
	local want = rng:NextInteger(COUNT_MIN, COUNT_MAX)
	local used: { [string]: boolean } = {}
	local skip = bodies()
	for _, h in spots do
		if #entries >= want then
			break
		end
		local cf = spotCF(h, skip)
		if not cf then
			continue
		end
		local pool = BY_KIND[h.kind] or BY_KIND.default
		-- (a different model each where it can)
		local kind = pool[rng:NextInteger(1, #pool)]
		for _ = 1, 4 do
			if not used[kind] then
				break
			end
			kind = pool[rng:NextInteger(1, #pool)]
		end
		used[kind] = true
		spawnAt(kind, cf, h)
	end
end

-- The chop spot --------------------------------------------------------------------------------------

local function priceOf(e: Entry): number
	if e.car.isBurnt() then
		return 0
	end
	local hp = e.car.hp() or 1
	local p = e.value * (CHOP_FLOOR + (1 - CHOP_FLOOR) * math.clamp(hp, 0, 1))
	return math.floor(p / 10 + 0.5) * 10
end

local function part(parent: Instance, props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		p.Shape = props.Shape -- (first: a shape change resizes)
	end
	for k, v in props do
		if k ~= "Shape" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function storeProp(name: string, parent: Instance, cf: CFrame): Model?
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local src = store and store:FindFirstChild(name)
	if not src then
		return nil
	end
	local m = src:Clone()
	local model: Model
	if m:IsA("Model") then
		model = m
	else
		model = Instance.new("Model")
		m.Parent = model
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("BaseScript") then
			d:Destroy()
		end
	end
	local _, size = model:GetBoundingBox()
	model:PivotTo(cf * CFrame.new(0, size.Y / 2, 0))
	model.Parent = parent
	return model
end

-- Beside the truck, on whichever side's clearer (and away from the job car's spot).
local function chopSpot(out: any): CFrame?
	local truck = ctx and typeof(ctx.truck) == "function" and ctx.truck() or nil
	if not truck then
		return nil
	end
	local cf, size = truck:GetBoundingBox()
	local carSpot = if out and typeof(out.CarSpot) == "CFrame" then out.CarSpot.Position else nil
	local skip: { Instance } = { truck }
	for _, b in bodies() do
		table.insert(skip, b)
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = skip
	overlap.RespectCanCollide = true
	local best, bestScore = nil, math.huge
	-- (The truck's long side is its bounding box's longer horizontal axis.)
	local wide = if size.X >= size.Z then cf.LookVector else cf.RightVector
	local half = if size.X >= size.Z then size.Z / 2 else size.X / 2
	local along = if size.X >= size.Z then cf.RightVector else cf.LookVector
	for _, side in { 1, -1 } do
		for _, shift in { 0, 8, -8 } do
			local c = cf.Position + wide * side * (half + 13) + along * shift
			local g = groundAt(c, skip)
			if g then
				local box = CFrame.lookAt(g + Vector3.new(0, 3.2, 0), g + Vector3.new(0, 3.2, 0) + flat(along))
				local n = #workspace:GetPartBoundsInBox(box, Vector3.new(13, 5, 19), overlap)
				local score = n * 10 + math.abs(g.Y - cf.Position.Y) * 2
				local fromCar = if carSpot then flat(g - carSpot).Magnitude else math.huge
				if fromCar < 32 then
					score += 100 - fromCar -- (the job car parks there: the far side)
				end
				if score < bestScore then
					best, bestScore = CFrame.lookAt(g, g + flat(along)), score
				end
			end
		end
	end
	return best
end

-- The spot's drums and crate stand clear of what's already there (2026-12-15, the owner: "next to
-- our truck there are like two barrels, one of them is like stuck in the lightpole, it looks off":
-- in some towns the lay-by's lamp stands on the tarp's edge, where a drum went). Each takes its own
-- place if nothing solid is in it, else the nearest free one along that edge, else along the other.
-- false: each on its own place, whatever stands there.
local CHOP_PROPS_CLEAR = true

local function buildChop(out: any)
	local at = chopSpot(out)
	if not at or not folder then
		return
	end
	local m = Instance.new("Model")
	m.Name = "ChopSpot"
	local tarp = part(m, {
		Name = "Tarp",
		Size = Vector3.new(12.5, 0.12, 18),
		CFrame = at * CFrame.new(0, 0.06, 0),
		Color = Color3.fromRGB(44, 52, 60),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
	-- (a fold along one edge, and the oil on it)
	part(m, {
		Name = "TarpFold",
		Size = Vector3.new(12.5, 0.16, 1.2),
		CFrame = at * CFrame.new(0, 0.1, 8.7) * CFrame.Angles(math.rad(6), 0, 0),
		Color = Color3.fromRGB(38, 45, 52),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
	for i = 1, 3 do
		part(m, {
			Name = "Oil",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.02, rng:NextNumber(1.6, 3.2), rng:NextNumber(1.6, 3.2)),
			CFrame = at
				* CFrame.new(rng:NextNumber(-3.5, 3.5), 0.13, rng:NextNumber(-6, 6))
				* CFrame.Angles(0, 0, math.pi / 2),
			Color = Color3.fromRGB(9, 9, 10),
			Material = Enum.Material.Plastic,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Transparency = 0.2 + i * 0.05,
		})
	end
	-- The work lamp: a pole at a corner, the head over the tarp.
	local pole = at * CFrame.new(7.3, 0, -9.2)
	part(m, {
		Name = "LampFoot",
		Size = Vector3.new(1.6, 0.25, 1.6),
		CFrame = pole * CFrame.new(0, 0.12, 0),
		Color = Color3.fromRGB(30, 30, 32),
		Material = Enum.Material.Metal,
	})
	part(m, {
		Name = "LampPole",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(8.4, 0.22, 0.22),
		CFrame = pole * CFrame.new(0, 4.3, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(176, 150, 52),
		Material = Enum.Material.Metal,
	})
	local head = part(m, {
		Name = "LampHead",
		Size = Vector3.new(1.4, 0.9, 0.7),
		CFrame = CFrame.lookAt((pole * CFrame.new(0, 8.6, 0)).Position, at.Position),
		Color = Color3.fromRGB(176, 150, 52),
		Material = Enum.Material.Metal,
	})
	local lens = part(m, {
		Name = "LampLens",
		Size = Vector3.new(1.15, 0.7, 0.05),
		CFrame = head.CFrame * CFrame.new(0, 0, -0.37),
		Color = Color3.fromRGB(255, 236, 196),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle = 80
	light.Range = 30
	light.Brightness = 2.6
	light.Color = Color3.fromRGB(255, 226, 180)
	light.Shadows = true
	light.Parent = lens
	-- Drums and a crate along the far edge. Loose, as a town's bins are (2026-12-14, the owner:
	-- "ideally the barrels or crate near the truck as well as trash cans can be moved over, like so
	-- if i hit them with my car it wont do any damage to my car either"): the tag and the kind are
	-- Neighborhood/Parts.breakable's, and Career/Ram does the rest (its LOOSE_CLUTTER).
	local props: { Model } = {}
	local taken = OverlapParams.new()
	taken.FilterType = Enum.RaycastFilterType.Exclude
	taken.FilterDescendantsInstances = { m }
	taken.RespectCanCollide = true
	local stood: { Vector3 } = {}
	-- (Where a prop meant for `own` goes: see CHOP_PROPS_CLEAR.)
	local function place(own: CFrame): CFrame
		if not CHOP_PROPS_CLEAR then
			return own
		end
		for _, side in { 1, -1 } do
			for _, along in { 0, -2.6, 2.6, -5.2, 5.2, -7.8, -10.4 } do
				local cf = CFrame.new(own.Position.X * side, 0, own.Position.Z + along) * own.Rotation
				local world = at * cf
				local clear = #workspace:GetPartBoundsInBox(
						world * CFrame.new(0, 2.3, 0),
						Vector3.new(3, 3, 3),
						taken
					) == 0
				for _, q in stood do
					if (q - world.Position).Magnitude < 2.5 then
						clear = false
					end
				end
				if clear then
					table.insert(stood, world.Position)
					return cf
				end
			end
		end
		return own
	end
	for _, p in
		{
			{ "RustyDrum", CFrame.new(-7.6, 0, 7.2), "Barrel" },
			{ "RustyBarrel", CFrame.new(-7.8, 0, 4.8), "Barrel" },
			{ "Crate", CFrame.new(7.6, 0, 7.6) * CFrame.Angles(0, 0.3, 0), "Crate" },
		}
	do
		local prop = storeProp(p[1], m, at * place(p[2]))
		if prop then
			table.insert(props, prop)
			Parts.breakable(prop, p[3])
		end
	end
	-- (The prompt's on each car: addChopPrompt.)
	m.Parent = folder
	local Base = sibling("Base")
	-- Each set down on what's under it (a store pivot's at its foot already, so storeProp's lift
	-- left them floating). Rays miss terrain written this same frame (the truck's and the cars'
	-- bare ground): nothing found, again a moment later.
	if Base and typeof(Base.settle) == "function" then
		local truck = ctx and typeof(ctx.truck) == "function" and ctx.truck() or nil
		local skip = if truck then { truck } else nil
		for _, prop in props do
			local ok, done = pcall(Base.settle, prop, skip)
			if not (ok and done) then
				task.delay(0.5, function()
					if prop.Parent then
						pcall(Base.settle, prop, skip)
					end
				end)
			end
		end
	end
	if Base and typeof(Base.bareUnder) == "function" then
		pcall(Base.bareUnder, m, 2) -- (no grass up through the tarp)
	end
	chop = { model = m, centre = tarp.Position }
end

-- The stolen car stopped on the tarp (nil if none).
local function onTarp(): Entry?
	local c = chop
	if not c then
		return nil
	end
	for _, e in entries do
		if e.model.Parent and not e.car.isBurnt() then
			local p = e.car.position()
			if flat(p - c.centre).Magnitude <= CHOP_RADIUS and e.car.speed() < 3 then
				return e
			end
		end
	end
	return nil
end

local function forget(e: Entry)
	local i = table.find(entries, e)
	if i then
		table.remove(entries, i)
	end
	byModel[e.model] = nil
	e.token = -1
end

-- Sold: its trunk put down, everyone out, gone, the money split.
function Parked.chop(player: Player?): boolean
	local c = chop
	local e = onTarp()
	if not c or not e or not heist() then
		return false
	end
	local price = priceOf(e)
	for _, p in e.car.occupants() do
		pcall(e.car.eject, p)
	end
	local Storage = sibling("Storage")
	if Storage and typeof(Storage.spillCar) == "function" then
		pcall(Storage.spillCar, e.model, c.centre)
	end
	local at = e.car.position()
	forget(e)
	sfx("CareerThud", at, { Volume = 0.8, PlaybackSpeed = 0.7 })
	sfx("CareerCash", c.centre + Vector3.new(0, 3, 0), { Volume = 0.7 })
	task.delay(0.2, function()
		pcall(e.car.destroy)
	end)
	if price > 0 and ctx and typeof(ctx.payOut) == "function" then
		pcall(ctx.payOut, player, price, 1, e.name)
	end
	return true
end

-- Every TICK: the alarms, the picks on a burnt one, the chop prompt.
local function step()
	local t = os.clock()
	for _, e in entries do
		if e.alarmUntil > 0 then
			alarmStep(e, t)
		end
		if #e.picks > 0 and e.car.isBurnt() then
			picksOff(e) -- (a shell: no lock left to pick)
		end
	end
	if chop then
		local on = onTarp()
		local live = on ~= nil and heist()
		for _, e in entries do
			if e.chopPrompt then
				e.chopPrompt.Enabled = live and e == on
			end
		end
		if on and live then
			if on.chopPrompt then
				on.chopPrompt.ObjectText = string.format("%s · %s", on.name, Config.money(priceOf(on)))
			end
			for _, p in on.car.occupants() do
				notify(p, "On the tarp. Get out and chop it.", "chopOut", 30)
			end
		end
	end
end

-- Lifecycle ----------------------------------------------------------------------------------------

local function wipe()
	for _, e in table.clone(entries) do
		forget(e)
		pcall(e.car.destroy)
	end
	table.clear(entries)
	table.clear(byModel)
	if chop then
		chop.model:Destroy()
		chop = nil
	end
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(holdStart)
end

function Parked.init(game_: any, _out: any?, ctx_: any?)
	Game = game_
	ctx = ctx_
	if not tickConn then
		local acc = 0
		tickConn = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc < TICK then
				return
			end
			acc = 0
			if #entries > 0 or chop then
				local ok, err = pcall(step)
				if not ok then
					warn("[Career/Parked] step:", err)
				end
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		holdStart[p] = nil
		lastLine[p] = nil
	end)
end

function Parked.start(out: any?)
	wipe()
	local o = out or (ctx and ctx.out)
	local f = Instance.new("Folder")
	f.Name = "ParkedCars"
	f.Parent = (ctx and ctx.root) or workspace
	folder = f
	local ok, err = pcall(spawnParked, o)
	if not ok then
		warn("[Career/Parked] cars:", err)
	end
	ok, err = pcall(buildChop, o)
	if not ok then
		warn("[Career/Parked] chop spot:", err)
	end
end

function Parked.clear()
	wipe()
end

function Parked.stop()
	wipe()
end

-- (Others: whether a model's one of these, and what it'd fetch.)
function Parked.isParked(model: Instance): boolean
	return typeof(model) == "Instance" and model:IsA("Model") and byModel[model :: Model] ~= nil
end

-- One more of these, stood at `cf` for another part (Career/DealerLot, 2026-12-18: the cars on
-- the dealership's lot): a parked car in every way, by the rules above (locked, the alarm, a
-- pick, hot-wired, the chop spot), and gone with the rest at clear(). `paved`: it stands on
-- paving or a floor, so no ground is bared under it. Its model and its FreeCar, or nil (no
-- job on, no such kind, no template).
function Parked.stand(kind: string, cf: CFrame, house: any?, paved: boolean?): (Model?, any?)
	if not folder then
		return nil, nil
	end
	local e = spawnAt(kind, cf, house, paved)
	if not e then
		return nil, nil
	end
	return e.model, e.car
end

-- Studio --------------------------------------------------------------------------------------------

local function describe(): string
	local rows = {}
	for _, e in entries do
		table.insert(
			rows,
			string.format(
				"%s at %s · locked %s · wired %s · hp %s · %s",
				e.kind,
				if e.house then tostring(e.house.id) else "-",
				tostring(e.car.isLocked()),
				tostring(e.hotwired),
				if e.car.hp() then string.format("%.0f%%", e.car.hp() * 100) else "-",
				Config.money(priceOf(e))
			)
		)
	end
	return (if #rows > 0 then table.concat(rows, " | ") else "no parked cars")
		.. (if chop then string.format(" · chop spot at %s", tostring(chop.centre)) else " · no chop spot")
end

function Parked.debug(d: { [string]: any })
	-- career parked [list | here | chop | clear]
	d.parked = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or "list"))
		local r = rootOf(player)
		if what == "here" then
			if not r or not folder then
				return "no character / not in a heist"
			end
			local look = flat(r.CFrame.LookVector).Unit
			local at = groundAt(r.Position + look * 14, bodies())
			if not at then
				return "no ground there"
			end
			local kinds = { "Sedan", "SUV", "Minivan", "PickupBlue", "PickupBronze", "MuscleCar" }
			local kind = kinds[rng:NextInteger(1, #kinds)]
			local p = at + Vector3.new(0, 2.5, 0)
			local e = spawnAt(kind, CFrame.lookAt(p, p + Vector3.new(look.Z, 0, -look.X)), nil)
			return if e then "a locked " .. kind .. " in front of you" else "couldn't spawn"
		elseif what == "chop" then
			local c = chop
			if not c then
				return "no chop spot"
			end
			local best, bd = nil, math.huge
			for _, e in entries do
				local dist = if r then (e.car.position() - r.Position).Magnitude else 0
				if dist < bd then
					best, bd = e, dist
				end
			end
			if not best then
				return "no parked cars"
			end
			best.car.teleport(CFrame.new(c.centre + Vector3.new(0, 3, 0)))
			return best.kind .. " on the tarp: " .. Config.money(priceOf(best))
		elseif what == "pick" or what == "smash" then
			local best, bd = nil, math.huge
			for _, e in entries do
				local dist = if r then (e.car.position() - r.Position).Magnitude else 0
				if dist < bd then
					best, bd = e, dist
				end
			end
			if not best then
				return "no parked cars"
			end
			if what == "pick" then
				unlocked(best)
				return best.kind .. " unlocked"
			end
			forceIn(best, player)
			return best.kind .. ": the glass in, the alarm going"
		elseif what == "sell" then
			return if Parked.chop(player) then "chopped" else "nothing on the tarp"
		elseif what == "clear" then
			wipe()
			return "cleared"
		end
		return describe()
	end
	-- career hotwire [0|1]: the Hotwiring upgrade's level, for this session (not saved).
	d.hotwire = function(player: Player, arg: any): string
		local n = tonumber(arg)
		if n then
			player:SetAttribute("CareerHotwire", math.clamp(math.floor(n), 0, 1))
		end
		return string.format("Hotwiring %d", hotwireLevel(player))
	end
end

return Parked
