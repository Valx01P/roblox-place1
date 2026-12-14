-- ModuleScript → Server.Nights.Career.Residents
-- The people who live in the town's buildings (docs/CAREER.md, part D, and phase 2 "P"): homes,
-- hood homes, rich homes, apartments, the mansion's family, and the party's guests. They're
-- server/Bystanders bodies, awake and about the place at their rooms' `people` spots. They don't
-- fight.
--   Walk into their home where one can see you: a cry (a voice only, the clients' text-to-speech;
--   never any text over their heads), then they run to a corner of the house away from you
--   (house.corners), crouch there and dial 911 on their phone. DIAL_TIME seconds after the phone
--   comes out the call goes through: Cops.dispatch(house, "911"). One caller at a time per house
--   (a panicking party: two or three at once); the rest hide in corners.
--   Stopping a call: knock them out (bat, axe, a thrown rock), kill them, zip-tie them (ZipTies),
--   or stand over them with a gun or an axe: frozen in fear, hands up, the phone dropped.
--   They never leave the house (plain homes: its `inside` boxes; the bigger places: house.leash).
--   Nobody stands, crouches or wanders within WALL_MARGIN of a wall, and nobody walks straight
--   through one: a straight walk is swept for a whole body, else it's a path, else they stay put.
--   The bat takes two blows: the first knocks one over for STAGGER_TIME (the call dropped; up again
--   they cry out and run for a corner), a second within 25 s knocks them out cold for KO_TIME (the
--   axe, a car or a hard throw does it at once): limp on the floor where they fell. On their feet
--   again they cower, and if you're still there they dial again. Guns, grenades and run-overs
--   kill them; the body stays all night.
--   A gunshot or an explosion near a house frightens everyone in it (someone dials); any other
--   loud noise puts them on edge (they look farther for a while).
--   Party guests (kind "Party") mind strangers as anyone does (2026-12-13; once only a gun or an
--   axe): the first guest to see you cries out and the whole party scatters (Residents.scatter;
--   Party cuts the music, and has its own triggers too). A guest knocked down in front of them
--   does it as well.
--   Whoever can see you also tells any police already out where you are (kit.point → K's
--   Cops.alarm: the officers at that building come looking there), every TIP_GAP seconds.
-- Crouched in a dark corner they see you from much closer. They see out of their windows too: seen
-- from outside, through the glass, it's "Help!" and the phone just the same (the user's call).
-- Anything they hear (a step, glass, a thud, a door...) within its reach (half through the walls),
-- each one who's calm turns to it and asks "What was that?", on edge a while (they look farther).
--
-- The rest of the people (Guards, Party, Cameras, ZipTies) share this file's kit: Residents.kit.
--
--   Residents.init(Game, out) | Residents.init(out)   once, at build
--   Residents.spawn(out?) · Residents.start(out?)      heist start (start: only if not yet spawned)
--   Residents.clear() · Residents.stop()               heist over (bodies too)
--   Residents.rebuild(out?)                            a new town in `out` (its street lights)
--   Residents.houseAt(pos) -> house?    whose building a point is in (out.Houses[i].inside)
--   Residents.litHouseAt(pos) -> house?  the same, skipping the abandoned house
--   Residents.peopleOf(house) -> { Person } · Residents.stateOf(model) -> string?
--   Residents.homeOf(model) -> house?
--   Residents.scatter(house, at?, by?, why?)   the whole house panics (the party's ruined)
--   Residents.calmHouse(house)                 everyone there settles down again
--   Residents.onScatter(fn(house, by?, why?)) · Residents.onAttacked(fn(house, by?, model, how))
--   Residents.debug(d)                         night debug: residents [spawn|scare|calm]

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)

local Residents = {}

-- Tunables ---------------------------------------------------------------------------------------------

local DIAL_TIME = 5 -- from the phone coming out to the call going through
local KO_TIME = 15 -- knocked out (a second bat blow, the axe, a car...) they're down this long
local STAGGER_TIME = 2.4 -- a first bat blow knocks them over this long (a second within 25 s: out)
local CALL_GAP = 20 -- a house calls again no sooner than this after its last call
local SIGHT = 22 -- (about four of them lying end to end: nobody spots you from across the street)
local SIGHT_DARK = 10 -- crouched, light off
local EDGE_SIGHT = 1.25 -- on edge (EDGE), they look this much farther
local NOTICE = 8 -- this close they notice you whichever way they face
local WATCH_OUT = 30 -- studs from a house's front: someone outside can be seen through its windows
local WHAT_GAP = 5 -- one "What was that?" a person this often (9 once: too few of them, lead 2026-12-13)
local HELP_GAP = 5 -- ...and one "Help!", while they can see you or are on the phone
local FROZEN_GAP = 7 -- ...and one with their hands up, a gun on them
local TIP_GAP = 4 -- someone who can see you tells the police on the scene where, this often
local PARTY_EAR = 0.5 -- of a noise's reach, what a guest hears of it over the music
local EDGE = 12 -- seconds on edge after a loud noise (sight x EDGE_SIGHT)
local WALL_MARGIN = 1.6 -- where anyone stands or crouches, their middle is this far off any wall
local CALM_AFTER = 45 -- a fright lasts this long after they last saw you
local WALK = 7
local FLEE_SPEED = 13 -- (a sprint is 20: you can catch them)
local FLEE_MAX = 7 -- seconds to reach a corner before they crouch wherever they are
local FREEZE_NEAR = 5 -- a gun or an axe this close: hands up
local FREEZE_HOLD = 3 -- ...until it's been gone this long
local PHONE_BACK = 4 -- a dropped phone: this long before they can dial again
local HEAR_CRY = 34 -- housemates within this hear the cry
local WITNESS = 24 -- someone knocked down or killed within this, in sight, is seen
local THROWN_KO = 28 -- studs/s: a thrown thing this fast knocks them out (slower: a fright)
local THROWN_STARTLE = 10
local GROUP = "CareerResidents"

-- The user's rule: heard but not seen, everyone says just "What was that?"; seeing you, just "Help!"
-- (then the phone). And more of both than there was (lead, 2026-12-13: "i dont hear enough npcs
-- saying help when they spot me and calling 911, or saying what was that"): "Help!" again every
-- HELP_GAP for as long as they can see you, as the phone comes out and as the call goes through;
-- "What was that?" every WHAT_GAP at whatever they hear, hiding or not.
-- And nobody's left out (lead, the same day: "without exception all the non cop or monster npcs
-- should say help when they see you and help the cops, and what was that if they hear you near
-- but dont see you yet"): a party's guests see a stranger as anyone does and hear over the music
-- what's close; hands up with a gun on them it's still "Help!" (FROZEN_GAP); and whoever sees you
-- points the police at you (TIP_GAP). Only a tied captive, and anyone out cold, says nothing:
-- that's what tying them is for.
local HELP = { "Help!" }
local WHAT = { "What was that?" }
local PANIC = HELP -- (a party's guests too)

-- Free Roblox-made catalog items (verified with MarketplaceService:GetProductInfo for Night 4's locals).
local SHIRT = {
	Denim = 144076436, -- Grey Striped Shirt with Denim Jacket
	Teal = 382537702, -- Teal Shirt
	Guitar = 382538295, -- Guitar Tee with Black Jacket
	Hoodie = 398633584, -- Denim Jacket with White Hoodie
	Jersey = 382538059, -- Green Jersey
}
local PANTS = {
	Black = 382537569, -- Black Jeans
	WhiteShoes = 398633812, -- Black Jeans with White Shoes
	Green = 144076760, -- Dark Green Jeans
	Sneakers = 382538503, -- Black Jeans with Sneakers
}
local HAIR = {
	Bun = 62724852,
	Charmer = 376548738,
	Updo = 451220849,
	ClassicM = 4637254498,
	ClassicF = 4637267557,
}
local FACE = { Smile = 144075659, Chill = 7074764 }
local GREY = Color3.fromRGB(170, 168, 160) -- (hair)
-- Long sleeves the colour of each shirt (its jacket's, where it has one): no bare arms.
local SLEEVE = {
	Denim = Color3.fromRGB(70, 94, 128), -- (the denim jacket)
	Teal = Color3.fromRGB(34, 118, 122),
	Guitar = Color3.fromRGB(30, 30, 34), -- (the black jacket)
	Hoodie = Color3.fromRGB(74, 98, 132), -- (the denim jacket over it)
	Jersey = Color3.fromRGB(40, 112, 62),
}
-- Natural skin: pink and peach through light to dark brown. (Deeper than a swatch of the real
-- thing: the paler ones washed out to white under a torch, the sun or the bloom, 2026-12-13.
-- Bystanders.humanSkin holds every body to that range anyway.)
local SKIN = {
	Pink = Color3.fromRGB(206, 128, 108),
	Peach = Color3.fromRGB(200, 128, 100),
	Fair = Color3.fromRGB(190, 120, 92),
	Tan = Color3.fromRGB(176, 110, 82),
	Olive = Color3.fromRGB(160, 102, 72),
	Brown = Color3.fromRGB(140, 90, 62),
	Umber = Color3.fromRGB(116, 74, 50),
	Dark = Color3.fromRGB(92, 58, 38),
}

local LOOKS = {
	{
		shirt = SHIRT.Denim,
		pants = PANTS.Black,
		hair = HAIR.ClassicM,
		face = FACE.Chill,
		skin = SKIN.Tan,
		sleeves = SLEEVE.Denim,
	},
	{
		shirt = SHIRT.Teal,
		pants = PANTS.Sneakers,
		hair = HAIR.Bun,
		face = FACE.Smile,
		skin = SKIN.Peach,
		sleeves = SLEEVE.Teal,
	},
	{
		shirt = SHIRT.Guitar,
		pants = PANTS.WhiteShoes,
		hair = HAIR.Charmer,
		hairColor = GREY,
		face = FACE.Chill,
		skin = SKIN.Fair,
		sleeves = SLEEVE.Guitar,
	},
	{
		shirt = SHIRT.Hoodie,
		pants = PANTS.Green,
		hair = HAIR.Updo,
		face = FACE.Smile,
		skin = SKIN.Pink,
		sleeves = SLEEVE.Hoodie,
	},
	{
		shirt = SHIRT.Jersey,
		pants = PANTS.Black,
		hair = HAIR.Charmer,
		face = FACE.Smile,
		skin = SKIN.Umber,
		sleeves = SLEEVE.Jersey,
	},
	{
		shirt = SHIRT.Teal,
		pants = PANTS.Black,
		hair = HAIR.ClassicF,
		face = FACE.Smile,
		skin = SKIN.Brown,
		sleeves = SLEEVE.Teal,
	},
	{
		shirt = SHIRT.Denim,
		pants = PANTS.WhiteShoes,
		hair = HAIR.ClassicF,
		face = FACE.Chill,
		skin = SKIN.Dark,
		sleeves = SLEEVE.Denim,
	},
	{
		shirt = SHIRT.Guitar,
		pants = PANTS.Green,
		hair = HAIR.ClassicM,
		face = FACE.Smile,
		skin = SKIN.Olive,
		sleeves = SLEEVE.Guitar,
	},
}

-- State ----------------------------------------------------------------------------------------------

export type Walker = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	path: Path,
	goal: Vector3?,
	waypoints: { PathWaypoint },
	wp: number,
	computing: boolean,
	nextPath: number,
	lastPath: number,
	failed: boolean,
	stuck: number,
	progressAt: number,
	progressPos: Vector3,
}

export type Person = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	head: BasePart?,
	home: any, -- its Home
	spot: CFrame,
	spotInside: boolean,
	role: string, -- "resident" | "guest"
	calmPose: string,
	state: string, -- Calm | Return | Flee | Cower | Frozen | Down (a first blow) | Out | Tied | Dead
	dialing: boolean,
	phoneOut: boolean,
	callAt: number,
	phoneBackAt: number,
	intruder: Player?,
	threatAt: Vector3?,
	corner: Vector3?,
	cornerI: number?,
	fleeUntil: number,
	calmAt: number,
	edgeUntil: number,
	frozenUntil: number,
	nextLine: number,
	seen: Player?,
	seenAt: Vector3?,
	phone: BasePart?,
	walker: Walker,
	voice: { [string]: any },
}

type Home = {
	house: any,
	kind: string,
	people: { Person },
	callers: number,
	maxCallers: number,
	calledAt: number,
	spots: { CFrame },
	corners: { Vector3 },
	cornerUse: { [number]: number },
	ruined: boolean,
	scatteredAt: number,
	deaths: number,
}

local Game: any = nil
local started = false -- (init's loops: once, whatever calls it again)
local live = false -- (spawned for this heist)
local map: any = nil
local homes: { Home } = {}
local byModel: { [Model]: Person } = {}
local token = 0
local folder: Folder? = nil
local rng = Random.new()
local scatterHooks: { (any, Player?, string?) -> () } = {}
local attackedHooks: { (any, Player?, Model, string) -> () } = {}
local lastShot: { [Player]: number } = {}
local lastSwing: { [Player]: number } = {}
local holders: { [Instance]: Player } = setmetatable({}, { __mode = "k" }) :: any
local lamps: { Vector3 } = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- The kit (shared with Guards, Party, Cameras, ZipTies) -----------------------------------------------

local kit = {}
Residents.kit = kit
kit.flat = flat
kit.LOOKS = LOOKS

function kit.game(): any
	return Game
end

function kit.map(): any
	return map
end

function kit.survivors(): { Player }
	return if Game and Game.Survivors then Game.Survivors.alivePlayers() else {}
end

function kit.rootOf(p: Player): BasePart?
	return if Game and Game.Survivors then Game.Survivors.root(p) else nil
end

-- The car (or any vehicle) a player sits in, or nil.
function kit.vehicleOf(p: Player): Model?
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	local seat = h and h.SeatPart
	if not seat then
		return nil
	end
	local car = Game and Game.FreeCar and Game.FreeCar.carOf and Game.FreeCar.carOf(p)
	if car and car.Model then
		return car.Model
	end
	return seat:FindFirstAncestorWhichIsA("Model")
end

-- Everybody's folder (residents, guests, guards): one, kept for good so one part's clear never
-- takes another's people with it. Cops and Monsters look past it for sight lines.
function kit.folder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = workspace:FindFirstChild("CareerResidents")
	if not (f and f:IsA("Folder")) then
		f = Instance.new("Folder")
		f.Name = "CareerResidents"
		f.Parent = workspace
	end
	folder = f :: Folder
	return f :: Folder
end

-- Another part of the night (Cops, ZipTies, Police...), required on first use: a part that's
-- missing or broken just isn't there (false), and nothing here fails to load because of it.
local lazyMods: { [string]: any } = {}
function kit.part(name: string): any?
	local m = lazyMods[name]
	if m == nil then
		local mod = script.Parent:FindFirstChild(name)
		m = false
		if mod and mod:IsA("ModuleScript") then
			local ok, res = pcall(require, mod)
			if ok and type(res) == "table" then
				m = res
			else
				warn("[Residents] " .. name .. " unavailable:", res)
			end
		end
		lazyMods[name] = m
	end
	return if m then m else nil
end

-- A call to the police for `house` (K's Cops.dispatch: false when no car can come).
function kit.dispatch(house: any, why: string, who: Player?): boolean
	local cops = kit.part("Cops")
	if cops and type(cops.dispatch) == "function" then
		local ok, res = pcall(cops.dispatch, house, why, who) -- (who: the one they saw, if they did)
		if not ok then
			warn("[Residents] Cops.dispatch:", res)
		end
		return ok and res == true
	end
	return false
end

-- Someone in `house` can see `who` at `pos`: the police already out are told (K's Cops.alarm: the
-- officers on the scene there go and look). Nothing with no car out: that's what the phone's for.
function kit.point(house: any, pos: Vector3, who: Player?)
	local cops = kit.part("Cops")
	if not cops or type(cops.alarm) ~= "function" or type(cops.active) ~= "function" then
		return
	end
	local ok, n = pcall(cops.active)
	if not ok or type(n) ~= "number" or n <= 0 then
		return
	end
	local fine, err = pcall(cops.alarm, house, pos, who)
	if not fine then
		warn("[Residents] Cops.alarm:", err)
	end
end

-- Houses ---------------------------------------------------------------------------------------------

function kit.inBox(box: BasePart, p: Vector3): boolean
	local l = box.CFrame:PointToObjectSpace(p)
	local h = box.Size / 2
	return math.abs(l.X) <= h.X and math.abs(l.Z) <= h.Z and l.Y >= -h.Y - 2 and l.Y <= h.Y + 1
end

function kit.inHouse(house: any, p: Vector3): boolean
	for _, box in house.inside or {} do
		if typeof(box) == "Instance" and box:IsA("BasePart") and box.Parent and kit.inBox(box, p) then
			return true
		end
	end
	return false
end

function kit.houseById(id: any): any?
	for _, house in (map and map.Houses) or {} do
		if house.id == id then
			return house
		end
	end
	return nil
end

-- The grounds: house.leash, else a circle round its inside boxes (they give the size).
function kit.leashOf(house: any): { center: Vector3, radius: number }?
	local l = house.leash
	if type(l) == "table" and typeof(l.center) == "Vector3" and type(l.radius) == "number" then
		return l
	end
	local sum, n, far = Vector3.zero, 0, 0
	for _, box in house.inside or {} do
		if typeof(box) == "Instance" and box:IsA("BasePart") then
			sum += box.Position
			n += 1
		end
	end
	if n == 0 then
		local f = house.front
		return if typeof(f) == "CFrame" then { center = f.Position, radius = 30 } else nil
	end
	local c = sum / n
	for _, box in house.inside do
		if typeof(box) == "Instance" and box:IsA("BasePart") then
			far = math.max(far, flat(box.Position - c).Magnitude + math.max(box.Size.X, box.Size.Z) / 2)
		end
	end
	return { center = c, radius = far + 22 }
end

-- On the grounds: in the house, or inside its leash (when the map gave one).
function kit.onGrounds(house: any, p: Vector3): boolean
	if kit.inHouse(house, p) then
		return true
	end
	local l = house.leash
	if type(l) == "table" and typeof(l.center) == "Vector3" and type(l.radius) == "number" then
		return flat(p - l.center).Magnitude <= l.radius
	end
	return false
end

-- How far a point is from a house (0 inside it; else from its front door).
function kit.nearHouse(house: any, p: Vector3): number
	if kit.inHouse(house, p) then
		return 0
	end
	local f = house.front
	return if typeof(f) == "CFrame" then (f.Position - p).Magnitude else math.huge
end

-- The town's street lights, where they stand (at init, and again for each new town: rebuild).
local function scanLamps()
	table.clear(lamps)
	for _, l in (map and map.StreetLights) or {} do
		if typeof(l) == "Instance" and l:IsA("BasePart") then
			table.insert(lamps, l.Position)
		end
	end
end

-- Lit: inside a building, or under a street light.
function kit.lit(p: Vector3): boolean
	for _, l in lamps do
		local dx, dz = l.X - p.X, l.Z - p.Z
		if dx * dx + dz * dz < 900 then
			return true
		end
	end
	return Residents.houseAt(p) ~= nil
end

-- What a survivor has out: "gun" (a gun or a grenade), "axe", "bat", or nil.
function kit.armed(p: Player): string?
	local e = p:GetAttribute("Equipped")
	if typeof(e) ~= "string" then
		return nil
	elseif Config.Guns[e] ~= nil or e == "CareerGrenade" then
		return "gun"
	elseif e == "CareerAxe" then
		return "axe"
	elseif e == "Bat" then
		return "bat"
	end
	return nil
end

-- Sight lines --------------------------------------------------------------------------------------

local sightParams = RaycastParams.new() -- (people, characters, creatures, glass: rebuilt twice a second)
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.IgnoreWater = true
local extraParams = RaycastParams.new()
extraParams.FilterType = Enum.RaycastFilterType.Exclude
extraParams.IgnoreWater = true
local walkParams = RaycastParams.new() -- (people and characters only: glass is a wall to walk into)
walkParams.FilterType = Enum.RaycastFilterType.Exclude
walkParams.IgnoreWater = true

local baseList: { Instance } = {}
local baseAt = -10

local function refreshFilters()
	local t = os.clock()
	if t - baseAt < 0.5 then
		return
	end
	baseAt = t
	local list: { Instance } = { kit.folder() }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, name in { "Minions", "CareerPolice" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	walkParams.FilterDescendantsInstances = list
	local all = table.clone(list)
	for _, w in CollectionService:GetTagged("CareerWindow") do
		table.insert(all, w)
	end
	baseList = all
	sightParams.FilterDescendantsInstances = all
end

-- What sight looks past: people, characters, creatures, window glass (+ `extra`).
function kit.blockers(extra: { Instance }?): { Instance }
	refreshFilters()
	if not extra or #extra == 0 then
		return baseList
	end
	local list = table.clone(baseList)
	for _, e in extra do
		table.insert(list, e)
	end
	return list
end

function kit.clearLine(a: Vector3, b: Vector3, extra: { Instance }?): boolean
	refreshFilters()
	local params = sightParams
	if extra and #extra > 0 then
		extraParams.FilterDescendantsInstances = kit.blockers(extra)
		params = extraParams
	end
	local hit = workspace:Raycast(a, b - a, params)
	return hit == nil or (hit.Instance.Transparency > 0.6 and not hit.Instance.CanCollide)
end

-- The floor under a point (within `depth` below it), or nil.
function kit.floorAt(p: Vector3, depth: number?): Vector3?
	refreshFilters()
	local hit = workspace:Raycast(p + Vector3.new(0, 1, 0), Vector3.new(0, -((depth or 10) + 1), 0), sightParams)
	return if hit and hit.Normal.Y > 0.6 then hit.Position else nil
end

-- A sight range for a survivor at `at`: a little farther with their light on, much less crouched
-- in the dark, a bit less out in an unlit yard; a car with its headlights on is easier to see.
-- (Never past half as far again as `base`: nobody spots you from far off.)
function kit.sightRange(p: Player, at: Vector3, base: number): number
	local r = base
	local lightOn = p:GetAttribute("FlashlightOn") == true
	local lit = kit.lit(at)
	if lightOn then
		r *= 1.15
	elseif p:GetAttribute("Crouching") then
		r *= if lit then 0.7 else 0.4
	end
	if not lightOn and not lit then
		r *= 0.7
	end
	if Game and Game.FreeCar and Game.FreeCar.sightMult then
		local ok, m = pcall(Game.FreeCar.sightMult, p)
		if ok and type(m) == "number" then
			r *= m
		end
	end
	return math.min(r, base * 1.5)
end

-- Room to stand: nobody stands, crouches or turns half inside a wall ---------------------------------

-- The nearest wall (furniture too) within `margin` of a floor point (math.huge: none), and the way
-- out from them.
function kit.room(feet: Vector3, margin: number?): (number, Vector3)
	refreshFilters()
	return Bystanders.wallRoom(feet, margin or WALL_MARGIN, walkParams)
end

-- A floor point eased out from the walls until it's WALL_MARGIN clear (a little less where the room
-- is tight), never through a wall, and in `house` when it's given. Nil: no room near it.
function kit.roomy(feet: Vector3, house: any?, margin: number?): Vector3?
	refreshFilters()
	local m = margin or WALL_MARGIN
	local within = if house
		then function(p: Vector3): boolean
			return kit.inHouse(house, p)
		end
		else nil
	return Bystanders.easeOff(feet, m, walkParams, within) or Bystanders.easeOff(feet, m * 0.8, walkParams, within)
end

-- Turned to `at`, unless that's into the wall right behind them (crouched in a corner, the knees
-- would be in it): then out into the room.
function kit.faceOut(root: BasePart, at: Vector3?, lift: number?)
	local feet = root.Position - Vector3.new(0, lift or 3, 0)
	local near, push = kit.room(feet, WALL_MARGIN + 0.8)
	local out = flat(push)
	if near < math.huge and out.Magnitude > 0.05 then
		local to = if at then flat(at - root.Position) else Vector3.zero
		if to.Magnitude < 0.1 or to.Unit:Dot(out.Unit) < 0.2 then
			kit.face(root, root.Position + out.Unit)
			return
		end
	end
	if at then
		kit.face(root, at)
	end
end

-- Walking: straight at it when the way's clear, else a path (rooms, stairs) -------------------------

function kit.walker(model: Model): Walker
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	return {
		model = model,
		humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = root,
		path = PathfindingService:CreatePath({
			AgentRadius = 1.2,
			AgentHeight = 5.2,
			AgentCanJump = false,
			AgentCanClimb = false,
			WaypointSpacing = 4,
		}),
		goal = nil,
		waypoints = {},
		wp = 1,
		computing = false,
		nextPath = 0,
		lastPath = -10,
		failed = false,
		stuck = 0,
		progressAt = os.clock(),
		progressPos = root.Position,
	}
end

function kit.halt(w: Walker)
	w.goal = nil
	w.waypoints = {}
	w.humanoid:Move(Vector3.zero)
	w.humanoid:MoveTo(w.root.Position)
end

-- One step toward `goal` at `speed` (call it every tick). True once they're there.
function kit.walk(w: Walker, goal: Vector3, speed: number, t: number): boolean
	local pos = w.root.Position
	w.humanoid.WalkSpeed = speed
	if flat(goal - pos).Magnitude < 2.2 and math.abs(goal.Y - pos.Y) < 4.5 then
		kit.halt(w)
		return true
	end
	if not w.goal or (w.goal - goal).Magnitude > 3 then
		local moved = w.goal ~= nil and (w.goal - goal).Magnitude < 12 -- (a moving target: same chase)
		w.goal = goal
		w.waypoints = {}
		w.wp = 1
		w.failed = false
		w.nextPath = math.max(t, w.lastPath + 0.6) -- (at most a path every 0.6 s)
		if not moved then
			w.stuck = 0
			w.progressAt = t
			w.progressPos = pos
		end
	end
	-- (Not getting anywhere: a fresh path, and the caller may give up.)
	if (pos - w.progressPos).Magnitude > 1.5 then
		w.progressAt = t
		w.progressPos = pos
	elseif t - w.progressAt > 2.5 then
		w.progressAt = t
		w.stuck += 1
		w.waypoints = {}
		w.nextPath = 0
	end
	refreshFilters()
	-- (Straight only on their own level, and only where a whole body fits: a ray down the middle
	-- let a shoulder through the door frames.)
	local lift = w.humanoid.HipHeight + w.root.Size.Y / 2
	local level = goal.Y > pos.Y - lift - 2.5 and goal.Y < pos.Y + 2.5
	if level and #w.waypoints == 0 and Bystanders.clearWalk(pos, goal, walkParams, lift) then
		w.humanoid:MoveTo(goal)
		return false
	end
	if #w.waypoints == 0 and not w.computing and t >= w.nextPath then
		w.computing = true
		w.lastPath = t
		w.nextPath = t + 1.5
		local from = pos
		local want = goal
		task.spawn(function()
			local ok = pcall(function()
				w.path:ComputeAsync(from, want)
			end)
			w.computing = false
			if w.goal ~= want then
				return
			end
			if ok and w.path.Status == Enum.PathStatus.Success then
				w.waypoints = w.path:GetWaypoints()
				w.wp = math.min(2, #w.waypoints)
				w.failed = false
			else
				w.failed = true
			end
		end)
	end
	local wp = w.waypoints[w.wp]
	while wp and flat(wp.Position - pos).Magnitude < 2 and math.abs(wp.Position.Y - pos.Y) < 4.5 do
		w.wp += 1
		wp = w.waypoints[w.wp]
	end
	if wp then
		w.humanoid:MoveTo(wp.Position)
	elseif #w.waypoints > 0 then
		w.humanoid:MoveTo(goal) -- (at the path's end: the last of it)
	elseif w.failed then
		-- (No path, and the straight way's through a wall: they stay put and try again, never
		-- through it. Standing there counts as stuck: the caller may give up on it.)
		w.humanoid:Move(Vector3.zero)
		w.humanoid:MoveTo(pos)
	end
	return false
end

-- Inside the grounds: a point pulled back inside `leash` (a margin in from its edge).
function kit.clampLeash(leash: { center: Vector3, radius: number }?, p: Vector3, margin: number?): Vector3
	if not leash then
		return p
	end
	local off = flat(p - leash.center)
	local r = math.max(leash.radius - (margin or 2), 1)
	if off.Magnitude <= r then
		return p
	end
	local c = leash.center + off.Unit * r
	return Vector3.new(c.X, p.Y, c.Z)
end

function kit.face(root: BasePart, at: Vector3)
	local p = root.Position
	local to = Vector3.new(at.X, p.Y, at.Z)
	if (to - p).Magnitude > 0.3 then
		root.CFrame = CFrame.lookAt(p, to)
	end
end

-- Poses: joint offsets on the R15 joints, on top of whatever animation plays ---------------------------
-- (A Motor6D's C0; an avatar AnimationConstraint's Attachment0, swapped for a posed copy of it so
-- the rig's own attachment, where the ragdoll's ball socket hangs, never moves.)

local JOINT_PART = {
	Root = "LowerTorso",
	Waist = "UpperTorso",
	Neck = "Head",
	LeftShoulder = "LeftUpperArm",
	LeftElbow = "LeftLowerArm",
	RightShoulder = "RightUpperArm",
	RightElbow = "RightLowerArm",
	LeftHip = "LeftUpperLeg",
	LeftKnee = "LeftLowerLeg",
	RightHip = "RightUpperLeg",
	RightKnee = "RightLowerLeg",
}

local A = CFrame.Angles
local R = math.rad

local POSES: { [string]: (Model) -> { [string]: CFrame } } = {
	-- Crouched low, knees up, leaning in (hiding in a corner).
	crouch = function(m: Model)
		local leg = m:FindFirstChild("LeftUpperLeg") :: BasePart?
		local drop = (if leg then leg.Size.Y else 1.3) * 0.8
		return {
			Root = CFrame.new(0, -drop, 0),
			Waist = A(R(-24), 0, 0),
			Neck = A(R(14), 0, 0),
			LeftHip = A(R(80), 0, 0),
			RightHip = A(R(80), 0, 0),
			LeftKnee = A(R(-100), 0, 0),
			RightKnee = A(R(-100), 0, 0),
		}
	end,
	-- The phone at the ear.
	phone = function()
		return { RightShoulder = A(R(105), 0, R(-28)), RightElbow = A(R(115), 0, 0) }
	end,
	-- Hands up.
	hands = function()
		return {
			LeftShoulder = A(R(160), 0, R(-12)),
			RightShoulder = A(R(160), 0, R(12)),
			LeftElbow = A(R(20), 0, 0),
			RightElbow = A(R(20), 0, 0),
		}
	end,
	-- Zip-tied: wrists behind the back, legs out on the floor (on a floor seat, sitting).
	tied = function()
		return {
			LeftShoulder = A(R(-38), 0, R(20)),
			RightShoulder = A(R(-38), 0, R(-20)),
			LeftElbow = A(R(22), 0, 0),
			RightElbow = A(R(22), 0, 0),
			LeftKnee = A(R(85), 0, 0),
			RightKnee = A(R(85), 0, 0),
			Neck = A(R(-12), 0, 0),
		}
	end,
	-- A pistol held out in both hands.
	aim = function()
		return {
			RightShoulder = A(R(88), 0, R(-6)),
			LeftShoulder = A(R(80), 0, R(32)),
			LeftElbow = A(R(18), 0, 0),
		}
	end,
	-- A hand at the shoulder radio.
	radio = function()
		return { LeftShoulder = A(R(70), 0, R(38)), LeftElbow = A(R(110), 0, 0) }
	end,
}
local POSE_ORDER = { "crouch", "tied", "hands", "phone", "aim", "radio" }

type Saved = { joint: Instance, c0: CFrame, att: Attachment?, copy: Attachment? }
local posed: { [Model]: { [string]: Saved } } = setmetatable({}, { __mode = "k" }) :: any

local function jointOf(m: Model, joint: string): Saved?
	local part = m:FindFirstChild(JOINT_PART[joint] or "")
	local j = part and part:FindFirstChild(joint)
	if not j then
		for _, d in m:GetDescendants() do
			if d.Name == joint and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
				j = d
				break
			end
		end
	end
	if j and j:IsA("Motor6D") then
		return { joint = j, c0 = j.C0 }
	elseif j and j:IsA("AnimationConstraint") and j.Attachment0 then
		return { joint = j, c0 = j.Attachment0.CFrame, att = j.Attachment0 }
	end
	return nil
end

-- The joint at its rest offset times `off` (nil: at rest).
local function setJoint(s: Saved, off: CFrame?)
	local j = s.joint
	if not j.Parent then
		return
	elseif j:IsA("Motor6D") then
		j.C0 = if off then s.c0 * off else s.c0
		return
	end
	local att = s.att
	if not j:IsA("AnimationConstraint") or not att or not att.Parent then
		return
	end
	if not off then
		j.Attachment0 = att
		return
	end
	local copy = s.copy
	if not copy or not copy.Parent then
		copy = Instance.new("Attachment")
		copy.Name = j.Name .. "PoseAttachment"
		copy.Parent = att.Parent
		s.copy = copy
	end
	(copy :: Attachment).CFrame = s.c0 * off
	j.Attachment0 = copy
end

-- Sets `model`'s pose to exactly the named ones that are true ({} stands them up straight).
function kit.pose(model: Model, active: { [string]: boolean })
	local saved = posed[model]
	if not saved then
		saved = {}
		posed[model] = saved
	end
	local want: { [string]: CFrame } = {}
	for _, name in POSE_ORDER do
		if active[name] then
			for joint, off in POSES[name](model) do
				want[joint] = (want[joint] or CFrame.identity) * off
			end
		end
	end
	for joint, s in saved do
		if not want[joint] then
			setJoint(s, nil)
		end
	end
	for joint, off in want do
		local s = saved[joint]
		if not s then
			s = jointOf(model, joint)
			if s then
				saved[joint] = s
			end
		end
		if s then
			setJoint(s, off)
		end
	end
end

-- Voices and sounds ----------------------------------------------------------------------------------

-- Voice only: no floating speech text (the user's rule: no hovering text, it ruins the immersion).
function kit.say(part: BasePart?, text: string, voice: { [string]: any }?)
	if part then
		Net.Event:FireAllClients("CareerPeople", "say", part, text, voice)
	end
end

function kit.sfx(name: string, at: Vector3 | BasePart, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

-- Hits on things (cameras, speakers) -----------------------------------------------------------------

-- A client says its shot or swing hit `part` (client People: server/Gun only tells the clients
-- where a bullet landed). True when that could be so: a shot fired just now with a clear line to
-- it, or a bat / axe in hand within reach.
function kit.validHit(player: Player, part: BasePart, how: string): boolean
	local c = player.Character
	local head = c and c:FindFirstChild("Head") :: BasePart?
	if not head or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	local t = os.clock()
	local d = (part.Position - head.Position).Magnitude
	if how == "shot" then
		if t - (lastShot[player] or -10) > 1.5 or d > 320 then
			return false
		end
	elseif how == "melee" then
		local e = player:GetAttribute("Equipped")
		if (e ~= "Bat" and e ~= "CareerAxe") or d > 10 or t - (lastSwing[player] or -10) < 0.3 then
			return false
		end
		lastSwing[player] = t
	else
		return false
	end
	local own: { Instance } = { part }
	local parent = part.Parent
	if parent and parent:IsA("Model") and parent:GetExtentsSize().Magnitude < 9 then
		table.insert(own, parent)
	end
	return kit.clearLine(head.Position, part.Position, own)
end

-- A thrown thing (a rock, loot, a held prop let fly: Handling's) touching a part: its speed and
-- who threw it, or nil (not a thrown thing, or still in someone's hands).
function kit.thrown(hit: BasePart): (number?, Player?)
	if hit.Anchored then
		return nil, nil
	end
	local node: Instance? = hit
	for _ = 1, 4 do
		if not node or node == workspace then
			break
		end
		if CollectionService:HasTag(node, "CareerHoldable") or CollectionService:HasTag(node, "CareerRock") then
			if node:GetAttribute("HeldBy") ~= nil then
				return nil, nil
			end
			return hit.AssemblyLinearVelocity.Magnitude, holders[node]
		end
		node = node.Parent
	end
	return nil, nil
end

-- fn(speed, by?, part) when something thrown hits this body (at most twice a second).
function kit.onThrownHit(model: Model, fn: (number, Player?, BasePart) -> ())
	local last = 0
	for _, name in { "Head", "UpperTorso", "LowerTorso" } do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.Touched:Connect(function(hit)
				local speed, by = kit.thrown(hit)
				if speed and os.clock() - last > 0.5 then
					last = os.clock()
					fn(speed, by, hit)
				end
			end)
		end
	end
end

-- A person ZipTies can tie up: handlers = { canTie = (player) -> boolean, onTied = (player) -> () }.
function kit.tieable(model: Model, handlers: { [string]: any })
	local z = kit.part("ZipTies")
	if z and type(z.register) == "function" then
		local ok, err = pcall(z.register, model, handlers)
		if not ok then
			warn("[Residents] ZipTies.register:", err)
		end
	end
end

-- Houses: who's home --------------------------------------------------------------------------------

function Residents.houseAt(p: Vector3): any?
	for _, house in (map and map.Houses) or {} do
		if kit.inHouse(house, p) then
			return house
		end
	end
	return nil
end

-- The same, but only a lived-in, lit one (not the abandoned house).
function Residents.litHouseAt(p: Vector3): any?
	for _, house in (map and map.Houses) or {} do
		if house.kind ~= "Abandoned" and kit.inHouse(house, p) then
			return house
		end
	end
	return nil
end

local function homeFor(house: any): Home?
	if type(house) == "string" then
		house = kit.houseById(house)
	end
	for _, h in homes do
		if h.house == house then
			return h
		end
	end
	return nil
end

-- Hiding corners: house.corners, else each inside box's own corners (a little in from the walls,
-- on the floor), else the people spots. Each one eased out from its walls (kit.roomy: the map's sit
-- a stud off them, and a crouched body there was half in the plaster); one with no room is dropped.
local function cornersOf(house: any, spots: { CFrame }): { Vector3 }
	local out: { Vector3 } = {}
	local function eased(list: { Vector3 }): { Vector3 }
		local ok: { Vector3 } = {}
		for _, c in list do
			local p = kit.roomy(c, house)
			if p then
				table.insert(ok, p)
			end
		end
		return if #ok > 0 then ok else list
	end
	for _, c in (if type(house.corners) == "table" then house.corners else {}) :: { any } do
		if typeof(c) == "Vector3" then
			table.insert(out, c)
		elseif typeof(c) == "CFrame" then
			table.insert(out, c.Position)
		end
	end
	if #out > 0 then
		return eased(out)
	end
	for _, box in house.inside or {} do
		if typeof(box) == "Instance" and box:IsA("BasePart") then
			local h = box.Size / 2
			for _, s in { Vector2.new(1, 1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(-1, -1) } do
				local x = math.max(h.X - 2.5, 0) * s.X
				local z = math.max(h.Z - 2.5, 0) * s.Y
				local p = box.CFrame:PointToWorldSpace(Vector3.new(x, -h.Y + 3, z))
				local floor = kit.floorAt(p, 8)
				if floor then
					table.insert(out, floor)
				end
			end
		end
	end
	if #out == 0 then
		for _, cf in spots do
			table.insert(out, cf.Position)
		end
	end
	return eased(out)
end

-- Seeing you -----------------------------------------------------------------------------------------

local function sees(r: Person, p: Player, t: number): boolean
	local pr = kit.rootOf(p)
	if not pr or p:GetAttribute("Hidden") or p:GetAttribute("InCutscene") or p:GetAttribute("Status") ~= "Alive" then
		return false
	end
	-- (In a car out on the street or the drive: a car going by is nobody's business (the lead,
	-- 2026-12-13: "when im driving my car ... it shouldnt be suspicious"). One that's come in
	-- through the wall is.)
	if p:GetAttribute("FreeCarSeat") ~= nil and not kit.inHouse(r.home.house, pr.Position) then
		return false
	end
	local eye = (r.head or r.root).Position
	local off = pr.Position - eye
	local d = off.Magnitude
	local range = if p:GetAttribute("Crouching") and not p:GetAttribute("FlashlightOn") then SIGHT_DARK else SIGHT
	if t < r.edgeUntil then
		range *= EDGE_SIGHT
	end
	if d > range then
		return false
	end
	-- (Calm, they see what's in front of them; frightened, they watch every way.)
	if d > NOTICE and (r.state == "Calm" or r.state == "Return") then
		local look = flat(r.root.CFrame.LookVector)
		local to = flat(off)
		if look.Magnitude > 0.01 and to.Magnitude > 0.01 and look.Unit:Dot(to.Unit) < -0.15 then
			return false
		end
	end
	local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
	return kit.clearLine(eye, if head then head.Position else pr.Position)
end

-- The phone ----------------------------------------------------------------------------------------

local function phoneFor(m: Model): BasePart?
	local hand = m:FindFirstChild("RightHand") :: BasePart?
	if not hand then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = "Phone"
	p.Size = Vector3.new(0.32, 0.62, 0.07)
	p.Color = Color3.fromRGB(18, 18, 20)
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = hand.CFrame * CFrame.new(0, -0.32, -0.12)
	local s = Instance.new("Part")
	s.Name = "Screen"
	s.Size = Vector3.new(0.27, 0.52, 0.02)
	s.Color = Color3.fromRGB(170, 205, 255)
	s.Material = Enum.Material.Neon
	s.Transparency = 1
	s.CanCollide = false
	s.CanQuery = false
	s.CanTouch = false
	s.Massless = true
	s.CastShadow = false
	s.CFrame = p.CFrame * CFrame.new(0, 0, -0.045)
	local w1 = Instance.new("WeldConstraint")
	w1.Part0 = hand
	w1.Part1 = p
	w1.Parent = p
	local w2 = Instance.new("WeldConstraint")
	w2.Part0 = p
	w2.Part1 = s
	w2.Parent = s
	s.Parent = p
	p.Parent = hand -- (not a direct child: Bystanders' ragdoll leaves it alone)
	CollectionService:AddTag(p, "CareerPhone")
	return p
end

local function showPhone(r: Person, up: boolean, dialAt: number?)
	local phone = r.phone
	if phone and phone.Parent then
		phone.Transparency = if up then 0 else 1
		local screen = phone:FindFirstChild("Screen") :: BasePart?
		if screen then
			screen.Transparency = if up then 0 else 1
		end
		phone:SetAttribute("PhoneUp", up)
		if dialAt then
			phone:SetAttribute("DialAt", dialAt)
		end
	end
end

-- The phone hits the floor (a hit, hands up, knocked out): a loose one lies there a while.
local function dropPhone(r: Person)
	local phone = r.phone
	if not phone or not phone.Parent or phone.Transparency >= 1 then
		return
	end
	local loose = Instance.new("Part")
	loose.Name = "DroppedPhone"
	loose.Size = phone.Size
	loose.Color = phone.Color
	loose.Material = phone.Material
	loose.CFrame = phone.CFrame
	loose.CanQuery = false
	loose.CanTouch = false
	loose.CastShadow = false
	loose.Parent = kit.folder()
	loose:ApplyImpulse((Vector3.new(rng:NextNumber(-1, 1), 0.6, rng:NextNumber(-1, 1))) * loose.AssemblyMass * 6)
	task.delay(40, function()
		loose:Destroy()
	end)
end

local function refreshPose(r: Person)
	if r.state == "Tied" or r.state == "Out" or r.state == "Down" or r.state == "Dead" then
		showPhone(r, false) -- (ZipTies poses the tied; the rest lie limp)
		return
	end
	kit.pose(r.model, {
		crouch = r.state == "Cower",
		phone = (r.dialing or r.phoneOut) and r.state ~= "Frozen",
		hands = r.state == "Frozen",
	})
	showPhone(r, (r.dialing or r.phoneOut) and r.state ~= "Frozen")
end

-- Fright ------------------------------------------------------------------------------------------

local function line(r: Person, list: { string }, t: number, gap: number?)
	if t < r.nextLine then
		return
	end
	r.nextLine = t + (gap or 4)
	kit.say(r.head or r.root, list[rng:NextInteger(1, #list)], r.voice)
end

local function releaseCorner(r: Person)
	local i = r.cornerI
	if i then
		local use = r.home.cornerUse
		use[i] = math.max(0, (use[i] or 1) - 1)
		r.cornerI = nil
	end
end

-- The nearest corner away from the trouble, on their own floor, not too crowded.
local function pickCorner(r: Person, from: Vector3?): Vector3?
	releaseCorner(r)
	local home = r.home
	local me = r.root.Position
	local best, bestI, bestScore = nil, nil, -math.huge
	for pass = 1, 2 do
		for i, c in home.corners do
			if pass == 1 and math.abs(c.Y - me.Y) > 7 then
				continue -- (their own floor: no stairs in a panic, unless there's nothing else)
			end
			local dMe = (c - me).Magnitude
			if dMe > 70 then
				continue
			end
			local score = -dMe * 0.7 - (home.cornerUse[i] or 0) * 14
			if from then
				local dThreat = flat(c - from).Magnitude
				score += dThreat
				if dThreat < 6 then
					score -= 60 -- (not where you are)
				end
			end
			if score > bestScore then
				best, bestI, bestScore = c, i, score
			end
		end
		if best then
			break
		end
	end
	if bestI then
		home.cornerUse[bestI] = (home.cornerUse[bestI] or 0) + 1
		r.cornerI = bestI
		local crowd = home.cornerUse[bestI] - 1
		if crowd > 0 and best then
			-- (Someone's there already: beside them, on clear floor in the house, not in the wall.)
			local at = best
			local a0 = rng:NextNumber(0, math.pi * 2)
			for k = 0, 5 do
				local a = a0 + k * math.pi / 3
				local p = at + Vector3.new(math.cos(a), 0, math.sin(a)) * math.min(1.6 * crowd, 3)
				local floor = kit.floorAt(p + Vector3.new(0, 1.5, 0), 3)
				if
					floor
					and kit.inHouse(home.house, floor)
					and kit.room(floor) >= WALL_MARGIN * 0.8
					and workspace:Raycast(at + Vector3.new(0, 1, 0), flat(floor - at), walkParams) == nil
				then
					best = floor
					break
				end
			end
		end
	end
	return best
end

local function startDial(r: Person, t: number)
	if r.dialing then
		return
	end
	r.dialing = true
	r.phoneOut = false
	r.home.callers += 1
	r.callAt = t + DIAL_TIME
	refreshPose(r)
	showPhone(r, true, workspace:GetServerTimeNow() + 0.7)
	line(r, HELP, t, HELP_GAP) -- (into the phone)
end

local function cancelDial(r: Person, dropped: boolean)
	if r.dialing then
		r.dialing = false
		r.home.callers = math.max(0, r.home.callers - 1)
	end
	if dropped then
		dropPhone(r)
		r.phoneBackAt = os.clock() + PHONE_BACK
	end
	r.phoneOut = false
	if r.state ~= "Dead" then
		refreshPose(r)
	end
end

local function canDial(r: Person, t: number): boolean
	local home = r.home
	return not r.dialing and t >= r.phoneBackAt and home.callers < home.maxCallers and t - home.calledAt > CALL_GAP
end

local function cower(r: Person)
	r.state = "Cower"
	kit.halt(r.walker)
	refreshPose(r)
	kit.faceOut(r.root, r.seenAt or r.threatAt, r.humanoid.HipHeight + r.root.Size.Y / 2)
end

-- They can see `p` at `at`: the police out there hear of it (kit.point), every TIP_GAP at the most.
local tipAt: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
local function tip(r: Person, p: Player, at: Vector3?, t: number)
	if at and t >= (tipAt[r] or 0) then
		tipAt[r] = t + TIP_GAP
		kit.point(r.home.house, at, p)
	end
end

local alarm: (Person, Player?, Vector3?, boolean) -> ()

-- They've seen you (or heard a shot: `p` nil): a cry, and off to a corner. `mayDial`: the first
-- to see you takes out the phone.
alarm = function(r: Person, p: Player?, at: Vector3?, mayDial: boolean)
	local t = os.clock()
	local home = r.home
	if p then
		tip(r, p, at, t)
	end
	if r.role == "guest" and not home.ruined then
		Residents.scatter(home.house, at, p, "fright")
		return
	end
	local wasCalm = r.state == "Calm" or r.state == "Return"
	if wasCalm then
		Bystanders.setScripted(r.model, true)
		Bystanders.setPose(r.model, "stand")
		line(r, if p then HELP else WHAT, t, 3)
	else
		line(r, if p then HELP else WHAT, t, if p then HELP_GAP else WHAT_GAP) -- (again, already hiding)
	end
	r.state = "Flee"
	r.intruder = p or r.intruder
	r.threatAt = at or r.threatAt
	r.calmAt = t + CALM_AFTER
	r.fleeUntil = t + FLEE_MAX
	r.corner = pickCorner(r, at)
	if at then
		kit.face(r.root, at)
	end
	refreshPose(r)
	if mayDial and canDial(r, t) then
		startDial(r, t)
	end
	if not wasCalm then
		return
	end
	-- (The others in the house hear it, and hide too.)
	for _, o in home.people do
		if o ~= r and (o.state == "Calm" or o.state == "Return") then
			if (o.root.Position - r.root.Position).Magnitude < HEAR_CRY then
				task.delay(rng:NextNumber(0.4, 1.1), function()
					if o.state == "Calm" or o.state == "Return" then
						alarm(o, p, at, false)
					end
				end)
			end
		end
	end
end

local function freeze(r: Person, by: Player, t: number)
	cancelDial(r, true)
	r.state = "Frozen"
	r.frozenUntil = t + FREEZE_HOLD
	r.intruder = by
	kit.halt(r.walker)
	refreshPose(r)
	local pr = kit.rootOf(by)
	if pr then
		kit.face(r.root, pr.Position)
	end
end

local function callThrough(r: Person, t: number)
	local home = r.home
	r.dialing = false
	home.callers = math.max(0, home.callers - 1)
	home.calledAt = t
	r.phoneOut = true
	r.calmAt = math.max(r.calmAt, t + CALM_AFTER)
	line(r, HELP, t, HELP_GAP) -- (someone's picked up)
	kit.dispatch(home.house, "911", r.intruder)
	task.delay(3.5, function()
		if r.phoneOut and not r.dialing then
			r.phoneOut = false
			if r.state ~= "Dead" and r.state ~= "Out" then
				refreshPose(r)
			end
		end
	end)
end

-- Their night goes on: back to where they were, then about the place as before.
local function calm(r: Person, t: number)
	cancelDial(r, false)
	releaseCorner(r)
	r.state = "Return"
	r.intruder = nil
	r.seen = nil
	r.fleeUntil = t + 20
	refreshPose(r)
end

local function settle(r: Person)
	r.state = "Calm"
	kit.halt(r.walker)
	kit.pose(r.model, {})
	showPhone(r, false)
	Bystanders.setPose(r.model, r.calmPose)
	Bystanders.setHome(r.model, r.spot.Position, if r.role == "guest" then 2.5 else 4)
	Bystanders.setScripted(r.model, false)
end

local function die(r: Person)
	if r.state == "Dead" then
		return
	end
	cancelDial(r, false)
	releaseCorner(r)
	r.state = "Dead"
	r.home.deaths += 1
	kit.pose(r.model, {})
	showPhone(r, false)
end

local function attacked(house: any, by: Player?, model: Model, how: string)
	for _, fn in attackedHooks do
		task.spawn(fn, house, by, model, how)
	end
end

-- Someone in the house saw that: a party scatters; anyone else is frightened.
local function witness(home: Home, victim: Person, by: Player?)
	local at = victim.root.Position
	for _, o in home.people do
		if o == victim or o.state == "Dead" or o.state == "Out" or o.state == "Down" or o.state == "Tied" then
			continue
		end
		local eye = (o.head or o.root).Position
		if (eye - at).Magnitude < WITNESS and kit.clearLine(eye, at + Vector3.new(0, 1, 0)) then
			if o.role == "guest" and not home.ruined then
				Residents.scatter(home.house, at, by, "knockdown")
				return
			end
			if o.state == "Calm" or o.state == "Return" then
				alarm(o, by, at, true)
			else
				o.calmAt = math.max(o.calmAt, os.clock() + CALM_AFTER)
			end
		end
	end
end

-- Out cold (a second bat blow, the axe, a car, a rock): limp on the floor, the call dropped.
local function knockedOut(r: Person)
	r.state = "Out" -- (first: the phone goes down with them, no pose on the way)
	cancelDial(r, true)
	releaseCorner(r)
	kit.halt(r.walker)
	kit.pose(r.model, {})
	showPhone(r, false)
end

-- A first bat blow: knocked over a moment, the call dropped. Up again they're frightened (they
-- cry out and run for a corner); one more blow soon and they're out (Bystanders' `stagger`).
local function staggered(r: Person, by: Player?)
	r.state = "Down"
	cancelDial(r, true)
	releaseCorner(r)
	Bystanders.setScripted(r.model, true)
	r.intruder = by or r.intruder
	local pr = by and kit.rootOf(by)
	if pr then
		r.threatAt = pr.Position
	end
	kit.halt(r.walker)
	kit.pose(r.model, {})
	showPhone(r, false)
end

-- An armed survivor right on top of them (a gun or an axe), in sight.
local function threatClose(r: Person, here: { Player }, reach: number): Player?
	for _, p in here do
		local a = kit.armed(p)
		local pr = kit.rootOf(p)
		if (a == "gun" or a == "axe") and pr and (pr.Position - r.root.Position).Magnitude <= reach then
			if kit.clearLine((r.head or r.root).Position, pr.Position + Vector3.new(0, 1, 0)) then
				return p
			end
		end
	end
	return nil
end

local function personTick(r: Person, t: number, here: { Player }, look: boolean, watch: { Player })
	local st = r.state
	if st == "Dead" then
		return
	end
	if not r.model.Parent or Bystanders.isDead(r.model) then
		die(r)
		return
	end
	if st == "Tied" then
		return
	end
	if Bystanders.isDown(r.model) then
		if Bystanders.isStaggered(r.model) then
			if st ~= "Down" then
				staggered(r, nil)
			end
		elseif st ~= "Out" then
			knockedOut(r)
		end
		return
	end
	if st == "Down" then
		-- (Up from a first blow: a cry, and off to a corner; the phone again once it's back.)
		r.state = "Return" -- (as if calm: alarm gives the cry and tells the housemates)
		alarm(r, r.intruder, r.threatAt, true)
		r.calmAt = t + CALM_AFTER
		st = r.state
	elseif st == "Out" then
		-- (Up again, shaken: they hide where they are, and if you're still there they dial again.)
		Bystanders.setScripted(r.model, true)
		r.calmAt = t + 25
		r.corner = nil
		cower(r)
		st = r.state
	end
	-- Who they can see (re-checked every other tick).
	if look then
		local seen, seenD, seenAt = nil, math.huge, nil
		for _, p in watch do -- (in the house, or near it: through the windows)
			if sees(r, p, t) then
				local pr = kit.rootOf(p)
				local d = if pr then (pr.Position - r.root.Position).Magnitude else math.huge
				if d < seenD then
					seen, seenD, seenAt = p, d, if pr then pr.Position else nil
				end
			end
		end
		r.seen, r.seenAt = seen, seenAt
	end
	local seen = r.seen
	if st == "Calm" or st == "Return" then
		if seen then
			if r.role == "guest" and not r.home.ruined then
				-- (A stranger at the party is a stranger, armed or not: nobody's left out. The one
				-- who saw you says so over the screams.)
				local a = kit.armed(seen)
				tip(r, seen, r.seenAt, t)
				Residents.scatter(
					r.home.house,
					r.seenAt,
					seen,
					if a == "gun" or a == "axe" then "weapon" else "stranger"
				)
				r.nextLine = 0
				line(r, HELP, t, HELP_GAP)
			else
				alarm(r, seen, r.seenAt, true)
			end
			return
		end
		if st == "Return" and (kit.walk(r.walker, r.spot.Position, WALK, t) or t > r.fleeUntil) then
			settle(r)
		elseif
			st == "Calm"
			and r.spotInside
			and (r.root.Position - r.spot.Position).Magnitude > 6
			and not kit.onGrounds(r.home.house, r.root.Position)
		then
			-- (Out of the house somehow: straight back in.)
			Bystanders.setScripted(r.model, true)
			r.state = "Return"
			r.fleeUntil = t + 20
		end
		return
	end
	if st == "Flee" or st == "Cower" then
		local threat = threatClose(r, here, FREEZE_NEAR)
		if threat then
			freeze(r, threat, t)
			return
		end
		if seen then
			r.intruder = seen
			r.calmAt = math.max(r.calmAt, t + 15)
			line(r, HELP, t, HELP_GAP + rng:NextNumber(0, 2)) -- (for as long as you're in sight)
			tip(r, seen, r.seenAt, t)
			if st == "Cower" and r.seenAt then
				kit.faceOut(r.root, r.seenAt, r.humanoid.HipHeight + r.root.Size.Y / 2)
			end
			if canDial(r, t) then
				startDial(r, t)
			end
		end
		if r.dialing and t >= r.callAt then
			callThrough(r, t)
		end
		if st == "Flee" then
			local goal = r.corner
			if not goal or kit.walk(r.walker, goal, FLEE_SPEED, t) or t > r.fleeUntil or r.walker.stuck >= 2 then
				cower(r)
			end
		elseif t >= r.calmAt and not r.dialing then
			calm(r, t)
		end
		return
	end
	if st == "Frozen" then
		local threat = threatClose(r, here, FREEZE_NEAR + 3)
		if threat then
			r.frozenUntil = t + FREEZE_HOLD
			line(r, HELP, t, FROZEN_GAP) -- (hands up, and still asking for it)
			local pr = kit.rootOf(threat)
			if pr then
				kit.face(r.root, pr.Position)
				tip(r, threat, pr.Position, t)
			end
		elseif t >= r.frozenUntil then
			r.calmAt = math.max(r.calmAt, t + 20)
			cower(r)
		end
	end
end

-- A noise near a house: a gunshot or an explosion frightens everyone in it (someone dials);
-- anything loud puts them on edge.
local function heard(pos: Vector3, radius: number, kind: string, source: Player?)
	local t = os.clock()
	if kind == "Gunshot" and source then
		lastShot[source] = t
	end
	for _, home in homes do
		local party = home.kind == "Party" and not home.ruined
		local d = kit.nearHouse(home.house, pos)
		local reach = if kind == "Explosion" then 90 elseif kind == "Gunshot" then 50 else 0
		if d < reach then
			if party then
				continue -- (the party's own triggers: Party)
			end
			local first = true
			for _, r in home.people do
				r.edgeUntil = t + EDGE
				if (r.state == "Flee" or r.state == "Cower") and not r.seen then
					line(r, WHAT, t, WHAT_GAP + rng:NextNumber(0, 2)) -- (hiding, and another one)
				end
				if r.state == "Calm" or r.state == "Return" then
					local dial = first
					task.delay(rng:NextNumber(0.1, 0.7), function()
						if r.state == "Calm" or r.state == "Return" then
							alarm(r, nil, pos, dial)
						end
					end)
					first = false
				end
			end
		elseif d < radius + 40 and (kind ~= "Engine" or d == 0) then
			-- (Not a car going by or pulling up outside, "Engine": nobody looks up at that. One that
			-- hits something is a "Crash", and one in the house is in the house.)
			-- (Anything else they could hear: each one in its reach, two thirds of it through the
			-- walls. All of it and half of it once: few of them ever said a word. A party's guests
			-- hear half of that over the music; someone hiding who can't see you asks too.)
			local inside = d == 0
			local ear = radius * (if inside then 1 else 0.65) * (if party then PARTY_EAR else 1)
			for _, r in home.people do
				if not r.root or not r.root.Parent or (r.root.Position - pos).Magnitude >= ear then
					continue
				end
				if r.state == "Calm" or r.state == "Return" then
					r.edgeUntil = t + EDGE
					kit.face(r.root, pos)
					line(r, WHAT, t, WHAT_GAP)
				elseif (r.state == "Flee" or r.state == "Cower") and not r.seen then
					line(r, WHAT, t, WHAT_GAP + rng:NextNumber(0, 2))
				end
			end
		end
	end
end

-- The whole house panics --------------------------------------------------------------------------

-- Everyone on their feet runs for a corner, a few of them scream, and two or three (a party; one
-- anywhere else) dial at once, each one to be stopped. Party (and the guests' own eyes) call it.
function Residents.scatter(house: any, at: Vector3?, by: Player?, why: string?)
	local home = homeFor(house)
	if not home then
		return
	end
	local t = os.clock()
	home.ruined = true
	home.scatteredAt = t
	local awake: { Person } = {}
	for _, r in home.people do
		if
			r.state ~= "Dead"
			and r.state ~= "Out"
			and r.state ~= "Down"
			and r.state ~= "Tied"
			and r.state ~= "Frozen"
		then
			table.insert(awake, r)
		end
	end
	if at then
		local from = at
		table.sort(awake, function(a, b)
			return (a.root.Position - from).Magnitude > (b.root.Position - from).Magnitude
		end)
	end
	local want = if home.kind == "Party" then rng:NextInteger(2, 3) else 1
	local screams = 0
	for i, r in awake do
		local wasCalm = r.state == "Calm" or r.state == "Return"
		if wasCalm then
			Bystanders.setScripted(r.model, true)
			Bystanders.setPose(r.model, "stand")
		end
		r.state = "Flee"
		r.intruder = by or r.intruder
		r.threatAt = at or r.threatAt
		r.calmAt = t + CALM_AFTER + rng:NextNumber(0, 20)
		r.fleeUntil = t + FLEE_MAX
		r.corner = pickCorner(r, at)
		r.nextLine = t + 2
		refreshPose(r)
		-- (The ones farthest from it get their phones out: they're not stopping to look.)
		if home.callers < want and not r.dialing and t >= r.phoneBackAt then
			startDial(r, t)
		end
		-- A few screams, staggered: real ones and the voices.
		if screams < 5 and (i <= 2 or rng:NextNumber() < 0.5) then
			screams += 1
			local n = screams
			task.delay(rng:NextNumber(0, 1.2) + n * 0.15, function()
				local head = r.head or r.root
				if r.state == "Dead" or not head.Parent then
					return
				end
				if n <= 2 then
					kit.sfx("CareerYell" .. rng:NextInteger(1, 2), head, {
						Volume = 0.9,
						PlaybackSpeed = rng:NextNumber(1.05, 1.45),
						RollOffMinDistance = 6,
						RollOffMaxDistance = 130,
					})
				else
					kit.say(head, PANIC[rng:NextInteger(1, #PANIC)], r.voice)
				end
			end)
		end
	end
	for _, fn in scatterHooks do
		task.spawn(fn, home.house, by, why)
	end
end

-- Everyone there settles again (the party picks back up).
function Residents.calmHouse(house: any)
	local home = homeFor(house)
	if not home then
		return
	end
	local t = os.clock()
	home.ruined = false
	for _, r in home.people do
		if (r.state == "Flee" or r.state == "Cower" or r.state == "Frozen") and not r.dialing then
			calm(r, t)
		end
	end
end

function Residents.onScatter(fn: (any, Player?, string?) -> ())
	table.insert(scatterHooks, fn)
end

function Residents.onAttacked(fn: (any, Player?, Model, string) -> ())
	table.insert(attackedHooks, fn)
end

function Residents.peopleOf(house: any): { Person }
	local home = homeFor(house)
	return if home then home.people else {}
end

function Residents.stateOf(model: Model): string?
	local r = byModel[model]
	return r and r.state
end

function Residents.homeOf(model: Model): any?
	local r = byModel[model]
	return r and r.home.house
end

function Residents.isRuined(house: any): boolean
	local home = homeFor(house)
	return home ~= nil and home.ruined
end

-- Spawning ---------------------------------------------------------------------------------------------

local function spotsOf(house: any): { CFrame }
	local out = {}
	for _, room in house.rooms or {} do
		for _, cf in room.people or {} do
			if typeof(cf) == "CFrame" then
				table.insert(out, cf)
			elseif typeof(cf) == "Vector3" then
				table.insert(out, CFrame.new(cf))
			end
		end
	end
	return out
end

local function shuffle<T>(list: { T }): { T }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = rng:NextInteger(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

-- A few more places to stand at a party: on its dance floor.
local function floorSpots(house: any, n: number): { CFrame }
	local out = {}
	local f = house.partyFloor
	if type(f) ~= "table" or typeof(f.center) ~= "Vector3" or typeof(f.size) ~= "Vector3" then
		return out
	end
	for _ = 1, n * 3 do
		if #out >= n then
			break
		end
		local p = f.center
			+ Vector3.new(
				rng:NextNumber(-0.42, 0.42) * f.size.X,
				math.max(f.size.Y, 4) / 2,
				rng:NextNumber(-0.42, 0.42) * f.size.Z
			)
		local floor = kit.floorAt(p, math.max(f.size.Y, 4) + 6)
		if floor then
			local a = rng:NextNumber(0, math.pi * 2)
			table.insert(out, CFrame.lookAt(floor, floor + Vector3.new(math.cos(a), 0, math.sin(a))))
		end
	end
	return out
end

type Pick = { cf: CFrame, role: string, name: string }

-- Who's home tonight, by the kind of place (docs/CAREER.md "P"): Hood 1–2, Home 1–3, Rich 2–3,
-- Apartments 1–2 a unit, the mansion's family 2–3, a party 12–18, the gas station's clerk; nobody
-- at the shops (tech, jewelry, boutique), the station or the abandoned house.
local function picksFor(house: any, spots: { CFrame }): { Pick }
	local kind = house.kind or "Home"
	local out: { Pick } = {}
	local function take(list: { CFrame }, n: number, role: string, first: string, rest: string)
		for i = 1, math.min(n, #list) do
			table.insert(out, { cf = list[i], role = role, name = if #out == 0 then first else rest })
		end
	end
	if
		kind == "TechShop"
		or kind == "JewelryStore"
		or kind == "Boutique"
		or kind == "Police"
		or kind == "Abandoned"
	then
		return out -- (shut for the night: guards only, or nobody)
	elseif kind == "GasStation" then
		-- Open all night: one clerk behind the counter (the map's post, else a room's spot).
		local at: { CFrame } = {}
		for _, cf in house.posts or {} do
			if typeof(cf) == "CFrame" then
				table.insert(at, cf)
			end
		end
		if #at == 0 then
			at = spots
		end
		take(at, 1, "resident", "the clerk", "the clerk")
	elseif kind == "Party" then
		local n = rng:NextInteger(12, 18)
		local pool = shuffle(spots)
		if #pool < n then
			for _, cf in floorSpots(house, n - #pool) do
				table.insert(pool, cf)
			end
		end
		take(pool, n, "guest", "the host", "a guest")
	elseif kind == "Apartment" then
		-- One to two a unit (rooms grouped by `unit` when the map says, else each room its own).
		local units: { [any]: { CFrame } } = {}
		local order: { any } = {}
		for i, room in house.rooms or {} do
			local key = if room.unit ~= nil then room.unit else i
			if not units[key] then
				units[key] = {}
				table.insert(order, key)
			end
			for _, cf in room.people or {} do
				if typeof(cf) == "CFrame" then
					table.insert(units[key], cf)
				end
			end
		end
		for _, key in order do
			local list = shuffle(units[key])
			local n = if rng:NextNumber() < 0.7 then 1 else 2
			for i = 1, math.min(n, #list) do
				table.insert(out, { cf = list[i], role = "resident", name = "a tenant" })
			end
		end
	else
		local n
		if kind == "Hood" then
			n = rng:NextInteger(1, 2)
		elseif kind == "Rich" or kind == "Mansion" then
			n = rng:NextInteger(2, 3)
		else
			local roll = rng:NextNumber()
			n = if roll < 0.35 then 1 elseif roll < 0.8 then 2 else 3
		end
		take(
			shuffle(spots),
			n,
			"resident",
			if kind == "Mansion" then "the owner" else "the homeowner",
			if kind == "Mansion" then "family" else "a resident"
		)
	end
	return out
end

local function newHome(house: any, spots: { CFrame }): Home
	local kind = if type(house.kind) == "string" then house.kind else "Home"
	return {
		house = house,
		kind = kind,
		people = {},
		callers = 0,
		maxCallers = if kind == "Party" then 3 else 1,
		calledAt = -math.huge,
		spots = spots,
		corners = cornersOf(house, spots),
		cornerUse = {},
		ruined = false,
		scatteredAt = -math.huge,
		deaths = 0,
	}
end

local function spawnOne(home: Home, pick: Pick, mine: number)
	local look = LOOKS[rng:NextInteger(1, #LOOKS)]
	local guest = pick.role == "guest"
	local me: Person? = nil
	local calmPose = if guest then "stand" elseif rng:NextNumber() < 0.6 then "wander" else "stand"
	-- (Their spot eased off the walls; in the house, they amble about only in its rooms.)
	local house = home.house
	local indoors = kit.inHouse(house, pick.cf.Position)
	local cf = pick.cf
	local eased = kit.roomy(cf.Position, if indoors then house else nil)
	if eased then
		cf = CFrame.new(eased) * cf.Rotation
	end
	local model = Bystanders.spawn(cf, {
		group = GROUP,
		name = pick.name,
		parent = kit.folder(),
		look = look,
		pose = calmPose,
		wander = if guest then 2.5 else 4,
		within = if indoors
			then function(p: Vector3): boolean
				return kit.inHouse(house, p)
			end
			else nil,
		speed = WALK,
		downTime = KO_TIME,
		stagger = STAGGER_TIME,
		lines = {},
		dress = function(m: Model)
			phoneFor(m)
		end,
		-- A bullet (or the flamethrower): down for good, and the body stays.
		onShot = function(by: Player?, from: Vector3, impulse: Vector3?): boolean
			local r = me
			if r and r.state ~= "Dead" then
				die(r)
				Bystanders.kill(r.model, from, by, impulse)
				witness(home, r, by)
				attacked(home.house, by, r.model, "shot")
			end
			return true
		end,
		-- The bat: a first blow knocks them over (STAGGER_TIME), a second within 25 s knocks them
		-- out; the axe, a car, a rock: out at once. (Bystanders gets them up again: KO_TIME.)
		onBonk = function(by: Player?, _count: number, out: boolean)
			local r = me
			if r and r.state ~= "Dead" then
				if r.state ~= "Tied" then
					if out then
						knockedOut(r)
					else
						staggered(r, by)
					end
				end
				witness(home, r, by)
				attacked(home.house, by, r.model, "bonk")
			end
		end,
	})
	if not model then
		return
	end
	if mine ~= token then
		model:Destroy() -- (cleared while their clothes loaded)
		return
	end
	local phone = model:FindFirstChild("Phone", true)
	local r: Person = {
		model = model,
		humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = model:FindFirstChild("HumanoidRootPart") :: BasePart,
		head = model:FindFirstChild("Head") :: BasePart?,
		home = home,
		spot = cf,
		spotInside = kit.onGrounds(home.house, cf.Position),
		role = pick.role,
		calmPose = calmPose,
		state = "Calm",
		dialing = false,
		phoneOut = false,
		callAt = 0,
		phoneBackAt = 0,
		intruder = nil,
		threatAt = nil,
		corner = nil,
		cornerI = nil,
		fleeUntil = 0,
		calmAt = 0,
		edgeUntil = 0,
		frozenUntil = 0,
		nextLine = 0,
		seen = nil,
		seenAt = nil,
		phone = if phone and phone:IsA("BasePart") then phone else nil,
		walker = kit.walker(model),
		-- (Everyone sounds a little different: the same voice, pitched.)
		voice = {
			Voice = "1",
			Pitch = if guest then rng:NextNumber(0.9, 1.3) else rng:NextNumber(0.88, 1.18),
			Speed = if guest then rng:NextNumber(1.15, 1.3) else rng:NextNumber(1.08, 1.22),
			Volume = 1.7,
		},
	}
	me = r
	byModel[model] = r
	model:SetAttribute("Resident", home.house.id)
	model:SetAttribute("Role", pick.role)
	table.insert(home.people, r)
	-- A thrown rock (or a laptop) to the head: hard enough, they're out; else a fright and the
	-- phone on the floor.
	kit.onThrownHit(model, function(speed: number, by: Player?, part: BasePart)
		if r.state == "Dead" or r.state == "Out" or r.state == "Down" or r.state == "Tied" then
			return
		end
		if speed >= THROWN_KO then
			Bystanders.bonk(model, part.Position, by, part.AssemblyLinearVelocity * 0.4)
		elseif speed >= THROWN_STARTLE then
			cancelDial(r, true)
			alarm(r, by, part.Position, false)
		end
	end)
	kit.tieable(model, {
		canTie = function(): boolean
			return r.state == "Out" or r.state == "Cower" or r.state == "Frozen"
		end,
		onTied = function(by: Player?)
			cancelDial(r, r.dialing)
			releaseCorner(r)
			r.state = "Tied"
			r.intruder = by
			kit.halt(r.walker)
			Bystanders.setScripted(model, true)
		end,
	})
end

function Residents.spawn(out: any?)
	if out then
		map = out
	end
	Residents.clear()
	token += 1
	live = true
	local mine = token
	for _, house in (map and map.Houses) or {} do
		local spots = spotsOf(house)
		local home = newHome(house, spots)
		table.insert(homes, home)
		for _, pick in picksFor(house, spots) do
			task.spawn(spawnOne, home, pick, mine)
		end
	end
end

-- (The generic heist-start hook: spawns only if Session hasn't already this heist.)
function Residents.start(out: any?)
	if live then
		if out then
			map = out
		end
		return
	end
	Residents.spawn(out)
end

function Residents.clear()
	token += 1
	live = false
	table.clear(homes)
	table.clear(byModel)
	Bystanders.clear(GROUP)
	local f = workspace:FindFirstChild("CareerResidents")
	if f then
		for _, c in f:GetChildren() do
			if c.Name == "DroppedPhone" then
				c:Destroy()
			end
		end
	end
end

function Residents.stop()
	Residents.clear()
end

-- A new town in the same `out` (Career/init's rebuild, after every part's clear): the street
-- lights are new, and the sight filter's glass is the old town's until it's read again.
function Residents.rebuild(out: any?)
	if out then
		map = out
	end
	Residents.clear()
	scanLamps()
	baseAt = -10
end

function Residents.describe(): string
	local lines = {}
	for _, home in homes do
		if #home.people == 0 then
			continue
		end
		local s = {}
		for _, r in home.people do
			table.insert(s, r.state .. (if r.dialing then "(911)" else ""))
		end
		table.insert(
			lines,
			string.format(
				"%s %s%s: %s",
				tostring(home.house.id),
				home.kind,
				if home.ruined then " (panicked)" else "",
				table.concat(s, "/")
			)
		)
	end
	return if #lines > 0 then table.concat(lines, " · ") else "nobody home"
end

-- Night debug: `career residents` lists them; `career residents spawn` brings them in now;
-- `career residents scare` frightens the house you're nearest; `career residents calm` settles it;
-- `career residents hear` makes a sprint's noise where you stand (what the people near hear).
function Residents.debug(d: { [string]: any })
	d.residents = function(player: Player?, arg: any): string
		local a = string.lower(tostring(arg or ""))
		if a == "hear" then
			local r = player and kit.rootOf(player)
			if not r or not Game or not Game.Noise then
				return "no body"
			end
			Game.Noise.emit(r.Position, Config.Noise.Sprint, "Sprint", player)
			return "a sprint's noise at " .. tostring(r.Position)
		end
		if a == "spawn" then
			Residents.spawn()
			return "residents spawning: " .. tostring(#homes) .. " buildings"
		end
		if a == "scare" or a == "calm" then
			local r = player and kit.rootOf(player)
			r = r or (player and player.Character and player.Character.PrimaryPart)
			local best, bestD = nil, math.huge
			for _, home in homes do
				local dd = if r then kit.nearHouse(home.house, r.Position) else 0
				if #home.people > 0 and dd < bestD then
					best, bestD = home, dd
				end
			end
			if not best then
				return "nobody home"
			end
			if a == "calm" then
				Residents.calmHouse(best.house)
			else
				Residents.scatter(best.house, r and r.Position, player, "debug")
			end
			return a .. ": " .. tostring(best.house.id)
		end
		return Residents.describe()
	end
	local sub = d._career
	if type(sub) == "table" then
		sub.residents = d.residents
	end
end

function Residents.init(a: any, b: any?)
	-- (Residents.init(Game, out) or Residents.init(out).)
	if b ~= nil then
		Game, map = a, b
	elseif type(a) == "table" and a.Houses ~= nil then
		map = a
	else
		Game = a
	end
	if not Game then
		Game = {
			Survivors = require(Server.Survivors),
			Noise = require(Server.Noise),
		}
	end
	scanLamps()
	Bystanders.preload(LOOKS)
	if started then
		return
	end
	started = true
	if Game.Noise then
		Game.Noise.listen(function(pos: Vector3, radius: number, kind: string, source: Player?)
			heard(pos, radius, kind, source)
		end)
	end
	-- (Killed any way at all, a car or a grenade too: their state follows.)
	Bystanders.onKilled(function(model: Model, by: Player?)
		local r = byModel[model]
		if r and r.state ~= "Dead" then
			die(r)
			witness(r.home, r, by)
			attacked(r.home.house, by, model, "killed")
		end
	end)
	-- Who last held each holdable (a thrown thing's thrower).
	local function track(inst: Instance)
		inst:GetAttributeChangedSignal("HeldBy"):Connect(function()
			local v = inst:GetAttribute("HeldBy")
			if typeof(v) == "number" then
				local p = Players:GetPlayerByUserId(v)
				if p then
					holders[inst] = p
				end
			end
		end)
	end
	for _, tag in { "CareerHoldable", "CareerRock" } do
		for _, inst in CollectionService:GetTagged(tag) do
			track(inst)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(track)
	end
	Players.PlayerRemoving:Connect(function(p)
		lastShot[p] = nil
		lastSwing[p] = nil
	end)
	local acc = 0
	local look = false
	local empty: { Player } = {}
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 or #homes == 0 then
			return
		end
		acc = 0
		look = not look
		local t = os.clock()
		-- Who's in which building ("in their home": what they do about you), and who's near enough
		-- to be seen from it (through the windows: sight's clear line looks past the glass).
		local inside: { [Home]: { Player } } = {}
		local near: { [Home]: { Player } } = {}
		for _, p in kit.survivors() do
			local pr = kit.rootOf(p)
			if pr then
				local inOne = false
				for _, home in homes do
					if #home.people == 0 then
						continue
					end
					if not inOne and kit.inHouse(home.house, pr.Position) then
						inOne = true
						local list = inside[home] or {}
						inside[home] = list
						table.insert(list, p)
						local nl = near[home] or {}
						near[home] = nl
						table.insert(nl, p)
					else
						local f = home.house.front
						if typeof(f) == "CFrame" and (f.Position - pr.Position).Magnitude < WATCH_OUT then
							local nl = near[home] or {}
							near[home] = nl
							table.insert(nl, p)
						end
					end
				end
			end
		end
		for _, home in homes do
			local here = inside[home] or empty
			local watch = near[home] or empty
			for _, r in home.people do
				local ok, err = pcall(personTick, r, t, here, look, watch)
				if not ok then
					warn("[Residents]", err)
				end
			end
		end
	end)
end

return Residents
