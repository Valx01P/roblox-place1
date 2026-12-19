-- ModuleScript → Server.Nights.Career.Residents
-- The people who live in the town's buildings (docs/CAREER.md, part D, and phase 2 "P"): homes,
-- hood homes, rich homes, apartments, the mansion's family, and the party's guests. They're
-- server/Bystanders bodies, awake and about the place at their rooms' `people` spots. They don't
-- fight.
--   Come into their home, or right up to it (HOME_NEAR of its rooms: at a wall, a door, a window,
--   on the porch), where one can plainly see you: a cry (a voice only, the clients'
--   text-to-speech; never any text over their heads), then they run to a corner of the house away
--   from you (house.corners), crouch there and dial 911 on their phone. DIAL_TIME seconds after
--   the phone comes out the call goes through: Cops.dispatch(house, "911"). One caller at a time
--   per house (a panicking party: two or three at once); the rest hide in corners.
--   Who's worth that, and who isn't, is one rule for everyone in town (the lead, 2026-12-13;
--   "Witnesses" below, kit.notice): it's by sight alone; nobody minds someone going by on the road
--   or in a car, a guest at the party, or a customer at the gas station (open all night), till
--   they hit someone there or fire on its ground, or walk out of the shop with its goods unpaid
--   for (Shoplifting: the clerk calls); out on the lawn, or only glimpsed, it's a look
--   and "What was that?" and never a call; a crime in their sight is a cry and a call wherever
--   it is. Each of the two lines once, then not again from that person for LINE_COOLDOWN (the
--   cry at once, though, from someone knocked down who's up again): the voice only, what they do
--   doesn't wait on it.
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
--   Nobody hears a step, a sprint, a door, a blow or an engine. The few sounds nobody could miss
--   (LOUD: glass, a shot, a blast, an alarm, an axe through a door, a crash), on their own
--   property and nobody else's, put them on edge (they look farther for a while): they turn to
--   it and one of them asks "What was that?". A sound is never a call.
--   Party guests (kind "Party") take whoever walks in for one more guest, whatever they carry
--   out. Violence in front of them is something else: the first guest to see it cries out and
--   the whole party scatters (Residents.scatter; Party cuts the music, and has its own triggers
--   too). A guest knocked down in front of them does it as well.
--   Whoever can plainly see you also tells any police already out where you are (kit.point → K's
--   Cops.alarm: the officers at that building come looking there), every TIP_GAP seconds.
-- Crouched in a dark corner they see you from much closer. They see out of their windows too:
-- at the house, seen from inside through the glass, it's "Help!" and the phone just the same.
-- On another floor they see you only by a true line (a stairwell, a balcony), and not as far.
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
--   Residents.debug(d)                         night debug: residents [spawn|scare|calm|ko|shove] ·
--                                              witness [reset] (what the witness rules make of you)
--                                              · lines [studs] (who near you may say what, when)

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)
local Holdup = require(script.Parent.Holdup)
-- (Homeowners with a gun, 2026-12-18: the switch, the numbers and the shooting are Career/HomeGuns'.)
local HomeGuns = require(script.Parent.HomeGuns)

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
-- The states they look scared in (Bystanders.setMood: the face). Any other, calm; out cold and dead
-- are Bystanders' own.
local SCARED = { Flee = true, Cower = true, Frozen = true, Down = true, Tied = true }
local HELP_GAP = 5 -- after a "Help!" their voice rests this long (the cry itself: once a LINE_COOLDOWN)
local FROZEN_GAP = 7 -- ...and this long with their hands up, a gun on them
local TIP_GAP = 4 -- someone who can see you tells the police on the scene where, this often
local PARTY_EAR = 0.5 -- of a noise's reach, what a guest hears of it over the music
local EDGE = 12 -- seconds on edge after a loud noise or a glimpse (sight x EDGE_SIGHT)
-- Witnesses (the lead's rules of 2026-12-13: "Witnesses" below, kit.notice; Guards, Cameras, Party
-- and Cops go by the same ones).
local ROAD_VERGE = 5 -- studs past the carriageway's edge that are still the road: the pavement, the shoulder
local HOME_NEAR = 5 -- studs out from a building's rooms that are at it ("a few feet of their home")
local CRIME_FRESH = 10 -- seconds whoever fired, hit someone or broke something is still at it
local PLAIN = 0.55 -- of a sight range: nearer they see you plainly ("Help!"), farther it's a glimpse
local FLOOR_GAP = 7 -- studs of height that are a floor apart, where a building's rooms don't say
local FLOOR_SIGHT = 0.6 -- of a sight range: how far anyone sees onto another floor (by a true line)
local LINE_COOLDOWN = 120 -- once someone's said a line ("What was that?", "Help!"), not that line again for this long
local WHAT_HOME_GAP = 30 -- ...and "What was that?" from nobody else in that building for this long (no chorus)
local HELP_CROWD = 3 -- "Help!" from this many of one building's people at a time: the rest of a crowd run without a word...
local HELP_CROWD_GAP = 10 -- ...this many seconds from the first of them (a party's seventeen guests were a wall of it)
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

-- The user's rule: everyone has two lines and only these. Seeing you plainly, "Help!" (then the
-- phone); and whoever sees you points the police at you (TIP_GAP). A glimpse of you, or one of
-- the few loud sounds, "What was that?". Each line once, then not again from that person for
-- LINE_COOLDOWN, whatever sets them off again (the lead, 2026-12-13: "if an npc says that, they
-- cant say it again for let's say, 2 minutes"; "same with help, unless they got knocked out, and
-- came back to life because maybe a bat knocked them out, then they can say help again
-- immediately ... since they're going to try and call 911 again"): kit.maySay, kit.cameRound.
-- It's the voice only: they run, hide and dial as before, without a word. Only a tied captive,
-- and anyone out cold, says nothing at all: that's what tying them is for.
-- (It was "what was that if they hear you near but dont see you yet", at every step and door; the
-- lead since, the same day: "this detection mechanic should be solely on sight, maybe smashing a
-- window can alert ... if you are far away or mid away they might say what was that, but if
-- you're close and they easily see you they'll say help".)
local HELP = { "Help!" }
local WHAT = { "What was that?" }
local PANIC = HELP -- (a party's guests too)
-- The few sounds nobody could miss. Nobody hears anything else: a step, a sprint, a door, a blow,
-- a body falling, an engine, a scooter, a torch's light, a lock being cut.
local LOUD = { Glass = true, Gunshot = true, Flame = true, Explosion = true, CarAlarm = true, Axe = true, Crash = true }
-- What a noise says of whoever made it (kit.crime), and whether that's violence.
local CRIME_NOISE: { [string]: { why: string, violent: boolean } } = {
	Gunshot = { why = "fired a gun", violent = true },
	Flame = { why = "fired a flame", violent = true },
	Explosion = { why = "set off a blast", violent = true },
	Glass = { why = "broke glass", violent = false },
	Axe = { why = "took an axe to something", violent = false },
	Torch = { why = "cut into a lock", violent = false },
	Pry = { why = "pried a door open", violent = false },
}
-- Why a house scattered (Residents.scatter): for what someone there saw the phones come out; for
-- anything else (a shot or a blast heard, the speaker smashed: Party's) they only run and scream.
local SAW = { violence = true, knockdown = true, fright = true, debug = true }
-- Open all night: the whole of it and its forecourt are the public's (the lead, 2026-12-13:
-- "ideally if you go in the gas station cops wont be called on you also, since it should be open
-- at night"). The other shops are shut for the night: theirs is the common rule.
-- (2026-12-18: and the burger place, Neighborhood/BurgerPlace, which is open at night too.)
local OPEN = { GasStation = true, BurgerPlace = true, Casino = true, TruckStop = true } -- (TruckStop: Neighborhood/TruckStop)
-- The open places' staff: how many, at the map's posts (house.posts), and what each is called.
local STAFF: { [string]: { n: number, name: string } } = {
	GasStation = { n = 1, name = "the clerk" },
	BurgerPlace = { n = 2, name = "the cashier" },
	TruckStop = { n = 2, name = "the clerk" },
}
-- Lodging (2026-12-18, Neighborhood/Motel and Neighborhood/Hotel): a place with rooms to let. Its `staff` stands at the
-- map's post (house.posts) in its open part, which is anybody's as the apartments' halls are
-- (the inside boxes' Unit "core": kit.sharedHall), and so is its ground out of doors, where its
-- guests come and go; a room is its guest's own, as an apartment is its tenant's (the room's
-- `unit`). `full`: the chance that a room has somebody in it tonight.
local LODGING: { [string]: { staff: string, full: number } } = {
	Motel = { staff = "the night manager", full = 0.35 },
	Hotel = { staff = "the night clerk", full = 0.6 }, -- (Neighborhood/Hotel: the lobby and the lounge are its open part)
}
-- (The casino, 2026-12-18, the owner: "in the casino no one is hostile to you until you start going
-- crazy or robbing the place". Its staff's rooms aren't the public's: kit.staffOnly.)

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
	unit: any?, -- (a tenant's own apartment: kit.unitOf; nil where the whole building's theirs)
	calmPose: string,
	state: string, -- Calm | Return | Flee | Cower | Frozen | Down (a first blow) | Out | Tied | Dead | Armed (HomeGuns)
	gun: string?, -- (an armed homeowner's, Career/HomeGuns: "Pistol" | "Shotgun")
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
	lightAt: number?, -- when they next ask for the light where they are (RoomLights.person)
	frozenUntil: number,
	nextLine: number,
	nextGlance: number, -- (the next time a glimpse or a noise turns their head: `wonder`)
	seen: Player?, -- (whoever they can plainly see that's theirs to cry out at: `sees`' "help")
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

-- Career/RoomLights, for whoever looks: what a survivor at `at` with no light of their own is
-- seen at, of the usual distance, for the room they're in: RoomLights.DARK_ROOM_SIGHT (a half) in
-- a room whose light is off, else 1. (Guards and Intercept come by it through kit.sightRange;
-- Cops asks RoomLights itself.)
function kit.darkRoom(p: Player, at: Vector3): number
	local RL = kit.part("RoomLights")
	if RL and RL.darkFor(p, at) then
		return RL.DARK_ROOM_SIGHT
	end
	return 1
end

-- How far a resident sees a survivor at `at`, on their own floor and not on edge: SIGHT, or
-- SIGHT_DARK crouched with no light on; and in a room with its light off half of that, unless
-- their own light is on. (sees() goes by it; Career/RoomLights' `lights sight` prints it.)
function kit.personSight(p: Player, at: Vector3): number
	local lightOn = p:GetAttribute("FlashlightOn") == true
	local base = if p:GetAttribute("Crouching") and not lightOn then SIGHT_DARK else SIGHT
	if not lightOn then
		base *= kit.darkRoom(p, at)
	end
	return base
end

-- Lit: in a room with its light on (RoomLights says, for a room it knows: a house with its
-- lights off is dark inside, RoomLights.TRUE_LIT); else inside a building, or under a street light.
function kit.lit(p: Vector3): boolean
	local RL = kit.part("RoomLights")
	if RL then
		local room = RL.litAt(p)
		if room ~= nil then
			return room
		end
	end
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
	elseif Config.Guns[e] ~= nil or e == "CareerGrenade" or e == "CareerPlasmaGrenade" then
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

-- (Career/Jail's hook: what else sight goes through tonight. The prison's bars, chain link,
-- tier rails and tower glass are solid to a body and nothing to an eye or a round: a guard on the
-- ground floor sees and shoots someone in a cell on the third tier. Empty with no prison.)
kit.seeThrough = {} :: { Instance }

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
	for _, w in kit.seeThrough do -- (Career/Jail: the prison's bars and mesh)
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
	-- (A room with its light off: half of what the same room lit would be, standing or crouched,
	-- in place of the dark yard's share and not on top of it. Their own light gives them away.)
	local dark = if lightOn then 1 else kit.darkRoom(p, at)
	if lightOn then
		r *= 1.15
	elseif p:GetAttribute("Crouching") then
		r *= if lit or dark < 1 then 0.7 else 0.4
	end
	if dark < 1 then
		r *= dark
	elseif not lightOn and not lit then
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

-- Witnesses: who's worth a look, a cry or a call ---------------------------------------------------------
-- One rule for everyone in a building with eyes (residents, guests, guards, cameras), and for the
-- police where it says so. The lead, 2026-12-13:
--   "if you're on the road you shouldnt get the cops called on your if you're driving or walking
--   or scootering by ... if you're shooting up some place and there's witnesses, then it'd make
--   sense" · "this detection mechanic should be solely on sight" · "only if im on their property
--   should they be concerned" · "i shouldnt be getting the cops called on me unless im shooting at
--   someones home or im like with a few feet of their home" · a guard is "protecting the property
--   if i get on it, not getting aggroed just because im near them" · "if you go inside the party
--   house, no one should call the cops ... it's a party" · "if we're not on the same floor as an
--   npc, how would they know we're nearby" · "obv for parties and the gas station, npcs wont say
--   what was that when you're near or say help when they see you, unless you get aggressive and
--   start hitting them or shooting around the area, then they'll say help and call 911".
-- So, for someone in sight (kit.suspicion, then kit.notice):
--   at a crime (kit.criminal: a shot, a blast, a blow, glass or a door broken just now; something
--   heavy in their arms; wanted) they're everyone's business, wherever they are, the road too;
--   in the building, or within HOME_NEAR of it: that household's and its guards' (in the
--   apartment block: in a tenant's own apartment theirs, anywhere else in or at the block only
--   a look);
--   in a car out of doors, or on the road (its carriageway and ROAD_VERGE past it): nobody's;
--   on the plot but not at the building: its guards' as if they were in it, a household's only
--   for a look (never a call); anywhere else: nobody's;
--   at the party, or at a shop that's open (OPEN: the gas station): a guest, a customer,
--   nobody's, wherever in it they go and whatever's in their hands, until they hit someone there
--   or fire on its ground (kit.crime), or carry a shop's goods out of its door (Shoplifting,
--   2026-12-14): from then on that place is a house like any other to them. A crime in sight is
--   one there too: at the party only violence, at the shop any.
-- Theirs and plain to see (within PLAIN of the watcher's sight range; a shot or a blast, as far
-- as they can be seen): "Help!", and all that follows. Theirs but only glimpsed, or only on the
-- lawn: a look and "What was that?".

-- On the road: within its carriageway and ROAD_VERGE of a centre line (the town's out.RoadDist:
-- Neighborhood's; a turning circle counts whole). False with no town to ask.
function kit.onRoad(p: Vector3): boolean
	local dist = map and map.RoadDist
	if type(dist) ~= "function" then
		return false
	end
	local ok, d = pcall(dist, p)
	return ok and type(d) == "number" and d <= (tonumber(map.RoadHalf) or 11) + ROAD_VERGE
end

-- On their property: in the building, or on its plot (house.plot: the lot or the landmark's plot,
-- its yard, drive and car park); a map that gives no plot, on its grounds (kit.onGrounds).
function kit.onPlot(house: any, p: Vector3): boolean
	if kit.inHouse(house, p) then
		return true
	end
	local plot = house.plot
	if type(plot) == "table" and typeof(plot.cf) == "CFrame" and typeof(plot.size) == "Vector2" then
		local l = plot.cf:PointToObjectSpace(p)
		return math.abs(l.X) <= plot.size.X / 2 and math.abs(l.Z) <= plot.size.Y / 2
	end
	return kit.onGrounds(house, p)
end

-- At the building: in it, or within `margin` of its rooms on the flat (at a wall, a door, a
-- window, on the porch; over it counts too).
function kit.atBuilding(house: any, p: Vector3, margin: number): boolean
	for _, box in house.inside or {} do
		if typeof(box) == "Instance" and box:IsA("BasePart") and box.Parent then
			local l = box.CFrame:PointToObjectSpace(p)
			if math.abs(l.X) <= box.Size.X / 2 + margin and math.abs(l.Z) <= box.Size.Z / 2 + margin then
				return true
			end
		end
	end
	return false
end

-- A noise at `pos` of `source`'s making is `house`'s to mind: it's on their own ground, or
-- whoever made it is (a shot from their lawn that lands down the street).
function kit.onTheirs(house: any, pos: Vector3, source: Player?): boolean
	if kit.onPlot(house, pos) then
		return true
	end
	local sr = if typeof(source) == "Instance" and source:IsA("Player") then kit.rootOf(source) else nil
	return sr ~= nil and kit.onPlot(house, sr.Position)
end

-- The open shop (OPEN) whose property `pos` is on, if any: its building or its forecourt.
local function shopAt(pos: Vector3): any?
	for _, house in (map and map.Houses) or {} do
		if OPEN[house.kind] and kit.onPlot(house, pos) then
			return house
		end
	end
	return nil
end

-- Crimes: who did what just now. { at, why }: the last of anything; { hurtAt, hurtWhy }: the last
-- violence (a shot, a blast, a blow).
type Crime = { at: number, why: string, hurtAt: number, hurtWhy: string }
local crimes: { [Player]: Crime } = {}
-- ...and the open places (the party, an OPEN shop) that are done with them: whoever hits one of
-- its people, or fires on its ground, or leaves a shop with its goods (Shoplifting), is no guest
-- or customer there for the rest of the night.
local trouble: { [Player]: { [any]: boolean } } = {}
-- ...and the open shops each has unpaid goods of on them, still inside (Shoplifting).
local lifted: { [Player]: { [any]: boolean } } = {}

-- `p` did something for anyone watching to see (a noise of theirs: CRIME_NOISE; a blow, a round
-- or a rock on someone: Residents' and Guards' own hooks). They're at it for CRIME_FRESH.
-- `where`, of violence: the house of whoever was hurt, or the spot it went off at.
function kit.crime(p: Player?, why: string, violent: boolean?, where: any?)
	if typeof(p) ~= "Instance" or not p:IsA("Player") then
		return
	end
	local c = crimes[p]
	if not c then
		c = { at = -math.huge, why = "", hurtAt = -math.huge, hurtWhy = "" }
		crimes[p] = c
	end
	local t = os.clock()
	c.at, c.why = t, why
	if not violent then
		return
	end
	c.hurtAt, c.hurtWhy = t, why
	local pr = kit.rootOf(p)
	for _, house in (map and map.Houses) or {} do
		if
			(house.kind == "Party" or OPEN[house.kind])
			and (
				house == where
				or (typeof(where) == "Vector3" and kit.onPlot(house, where))
				or (pr ~= nil and kit.onPlot(house, pr.Position))
			)
		then
			local at = trouble[p]
			if not at then
				at = {}
				trouble[p] = at
			end
			at[house] = true
		end
	end
end

-- Whether `house` (an open place) is done with `p`: they've been violent there (kit.crime).
function kit.troubleAt(house: any, p: Player): boolean
	local at = trouble[p]
	return at ~= nil and at[house] == true
end

-- Why `p` is a criminal to look at right now (nil: they aren't), and whether it's violence.
-- What they did in the last CRIME_FRESH; else what they are: both hands on something heavy
-- (Handling's CarryingHeavy: a job's big loot, as the police's "caught at it"), wanted for hurting
-- an officer (Cops.isWanted), or wanted on the HUD (the police are after them now). Not a gun
-- merely held, a bag on their back or a tool in their hand: with what's out there at night
-- everyone goes armed, and passing by is passing by. The third result: it's something they did
-- just now (true), not something they are (carrying, wanted).
function kit.criminal(p: Player): (string?, boolean, boolean)
	local c = crimes[p]
	if c then
		local t = os.clock()
		if t - c.hurtAt <= CRIME_FRESH then
			return c.hurtWhy, true, true
		elseif t - c.at <= CRIME_FRESH then
			return c.why, false, true
		end
	end
	if p:GetAttribute("CarryingHeavy") == true then
		return "carrying something heavy", false, false
	end
	local cops = kit.part("Cops")
	if cops and type(cops.isWanted) == "function" and cops.isWanted(p) == true then
		return "wanted (hurt an officer)", false, false
	end
	local wantedUntil = p:GetAttribute("CareerWantedUntil")
	if typeof(wantedUntil) == "number" and wantedUntil > workspace:GetServerTimeNow() then
		return "wanted (the police are after them)", false, false
	end
	return nil, false, false
end

-- Going by: at no crime, and on the road, in a car out of doors, or a customer at a shop that's
-- open (on its floor or its forecourt). Nobody minds them, the police neither (Cops'
-- `interested`).
function kit.passing(p: Player, pos: Vector3): boolean
	if kit.criminal(p) ~= nil then
		return false
	end
	local shop = shopAt(pos)
	if shop then
		return kit.suspicion(p, pos, shop) == nil
	else
		local house = Residents.houseAt(pos)
		if house ~= nil then
			return kit.sharedHall(house, pos) -- (the apartments' halls are everyone's)
		end
	end
	return p:GetAttribute("FreeCarSeat") ~= nil or kit.onRoad(pos)
end

-- The apartment block's halls and stairs are shared (2026-12-15, the owner: "apartment halls are
-- a shared space, so you can go in the apartment and not get the cops called on you, but when
-- you break into someones room in there ... they call the cops"): someone there at no crime is
-- nobody's business, a tenant's or an officer's (kit.passing). A flat is its tenant's as before.
-- RoomLights.APARTMENT_OPEN off: as it was (a tenant is wary of anyone in the block).
function kit.sharedHall(house: any, pos: Vector3): boolean
	local RL = kit.part("RoomLights")
	return RL ~= nil
		and RL.APARTMENT_OPEN == true
		and house ~= nil
		and (house.kind == "Apartment" or LODGING[house.kind] ~= nil)
		and kit.unitOf(house, pos) == "core"
end

-- What `p` at `pos` is to the people of `house` (`guarded`: to its guards and cameras; `unit`:
-- to a tenant of that apartment, kit.unitOf): "alarm" (theirs to cry out at and call in), "wary"
-- (worth a look, never a call) or nil (nobody's business); then why, and whether it's violence.
-- The rule's in the section's head.
function kit.suspicion(p: Player, pos: Vector3, house: any, guarded: boolean?, unit: any?): (string?, string, boolean)
	local crime, violent, doing = kit.criminal(p)
	local kind = house.kind
	if (kind == "Party" or OPEN[kind]) and not kit.troubleAt(house, p) then
		-- (Open to them: a guest, a customer, wherever in it they go, whatever they hold or
		-- carry and whoever is after them. Violence in sight is still violence; and the shop
		-- minds its glass and its locks being broken in front of it, where the party doesn't
		-- care. The lead, 2026-12-13: nobody there cries out or calls "unless you get
		-- aggressive and start hitting them or shooting around the area".)
		if crime and (violent or (kind ~= "Party" and doing)) then
			return "alarm", crime, violent
		end
		if kit.staffOnly(house, pos) then
			return "alarm", "in a staff-only room", false
		end
		return nil, if kind == "Party" then "a guest at the party" else "a customer", false
	end
	if crime then
		return "alarm", crime, violent
	elseif kit.inHouse(house, pos) then
		if kit.sharedHall(house, pos) then
			return nil, "in the block's shared hall", false
		end
		if unit ~= nil and kit.unitOf(house, pos) ~= unit then
			return "wary", "in the block, not in their apartment", false
		end
		return "alarm", "in the building", false
	elseif p:GetAttribute("FreeCarSeat") ~= nil then
		return nil, "in a car", false
	elseif kit.onRoad(pos) then
		return nil, "on the road", false
	elseif LODGING[kind] then
		return nil, "outside, where its guests come and go", false
	elseif kit.atBuilding(house, pos, HOME_NEAR) then
		if unit ~= nil then
			return "wary", "outside the block", false
		end
		return "alarm", "at the building", false
	elseif kit.onPlot(house, pos) then
		if guarded then
			return "alarm", "on the property", false
		end
		return "wary", "on the lawn", false
	end
	return nil, "off the property", false
end

-- What someone of `house` who has `p` in sight at `pos` makes of them: "help" (the cry, and all
-- that follows), "what" (a look, "What was that?") or nil. `plain`: within PLAIN of their sight
-- range.
function kit.notice(p: Player, pos: Vector3, house: any, plain: boolean, guarded: boolean?, unit: any?): string?
	local s, _, violent = kit.suspicion(p, pos, house, guarded, unit)
	if not s then
		return nil
	end
	return if s == "alarm" and (plain or violent) then "help" else "what"
end

-- An attribute of the inside box of `house` that `p` is in: the one it's squarely in, before
-- one it's only in kit.inBox's slack above or below (the slab between two storeys).
local function boxAttr(house: any, p: Vector3, name: string): any
	local loose: any = nil
	for _, box in house.inside or {} do
		if typeof(box) == "Instance" and box:IsA("BasePart") and box.Parent and kit.inBox(box, p) then
			local v = box:GetAttribute(name)
			if v ~= nil then
				if math.abs(box.CFrame:PointToObjectSpace(p).Y) <= box.Size.Y / 2 then
					return v
				end
				if loose == nil then
					loose = v
				end
			end
		end
	end
	return loose
end

-- Whether a point in an open place is somewhere the public isn't let (its inside boxes' Staff:
-- the casino's cage, count room, vaults and offices). Being seen there is being seen in a shut
-- building.
function kit.staffOnly(house: any, p: Vector3): boolean
	return boxAttr(house, p, "Staff") == true
end

-- Floors: the storey of a point in `house` (its inside boxes' Floor: -1 the basement, 0 the
-- ground floor, 1 upstairs...), or nil out of its rooms.
function kit.floorOf(house: any, p: Vector3): number?
	local f = boxAttr(house, p, "Floor")
	return if type(f) == "number" then f else nil
end

-- The part of `house` a point is in, where the building is in parts (the apartment block's
-- inside boxes' Unit: "2A", and "core" for its halls and stairs); nil anywhere else. A tenant's
-- home is their own apartment, not the block: kit.suspicion's `unit`.
function kit.unitOf(house: any, p: Vector3): any?
	return boxAttr(house, p, "Unit")
end

-- A floor between two points: by the building's own storeys where both are in its rooms, else
-- by FLOOR_GAP of height (a yard under an upstairs window, a roof).
function kit.floorsApart(house: any, a: Vector3, b: Vector3): boolean
	local fa, fb = kit.floorOf(house, a), kit.floorOf(house, b)
	if fa ~= nil and fb ~= nil then
		return fa ~= fb
	end
	return math.abs(a.Y - b.Y) > FLOOR_GAP
end

-- A line of sight that minds the floors. On one floor, kit.clearLine. `across` (a floor between
-- them: kit.floorsApart): only a true line, nothing at all in the way but people and window
-- glass: down a stairwell, off a balcony, never through the slab.
function kit.sightLine(a: Vector3, b: Vector3, across: boolean, extra: { Instance }?): boolean
	if not across then
		return kit.clearLine(a, b, extra)
	end
	refreshFilters()
	local params = sightParams
	if extra and #extra > 0 then
		extraParams.FilterDescendantsInstances = kit.blockers(extra)
		params = extraParams
	end
	return workspace:Raycast(a, b - a, params) == nil
end

-- The two lines: whether `who` (a person, a guard) of `house` may say `what` ("what": "What was
-- that?"; "help": "Help!") now, and if so it's said. Not that line again from them for
-- LINE_COOLDOWN, whatever sets them off: a second noise, a second sighting, calming down and
-- taking fright again. It's kept by who they are, not by what they're doing. Nor the question
-- from anyone else in that building for WHAT_HOME_GAP (a window going in set the whole household
-- off, one after another). Only the voice: what they do about it (a look, going over, running,
-- hiding, the phone) is the caller's, whatever this says.
local spoke: { [string]: { [any]: number } } = {
	what = setmetatable({}, { __mode = "k" }) :: any,
	help = setmetatable({}, { __mode = "k" }) :: any,
}
-- (The cries of one building going on now: { at: when the first was, n: how many since }.)
local cries: { [any]: { at: number, n: number } } = setmetatable({}, { __mode = "k" }) :: any
-- (Up again after a knock: their cry is theirs whatever the crowd's doing, kit.cameRound.)
local roused: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
function kit.maySay(who: any, what: string, house: any, t: number): boolean
	local last = spoke[what]
	if t - (last[who] or -math.huge) < LINE_COOLDOWN then
		return false
	end
	if what == "what" then
		if t - (last[house] or -math.huge) < WHAT_HOME_GAP then
			return false
		end
		last[house] = t
	elseif house ~= nil and not roused[who] then
		-- (A crowd's "Help!": HELP_CROWD voices, and the others' is lost in theirs. It counts
		-- as said, so they don't take it up one after another as the first ones stop.)
		local c = cries[house]
		if not c or t - c.at >= HELP_CROWD_GAP then
			c = { at = t, n = 0 }
			cries[house] = c
		end
		if c.n >= HELP_CROWD then
			last[who] = t
			return false
		end
		c.n += 1
	end
	roused[who] = nil
	last[who] = t
	return true
end

-- Knocked down or out, and up again: they may cry "Help!" at once (the lead: "they're going to
-- try and call 911 again"). The question keeps its wait.
function kit.cameRound(who: any)
	spoke.help[who] = nil
	roused[who] = true
end

-- Seconds till `who` may say each line again (0: now): "What was that?", then "Help!".
function kit.lineLeft(who: any): (number, number)
	local t = os.clock()
	return math.max(0, LINE_COOLDOWN - (t - (spoke.what[who] or -math.huge))),
		math.max(0, LINE_COOLDOWN - (t - (spoke.help[who] or -math.huge)))
end

-- The same, to read (`career witness`, `career lines`).
function kit.lineText(who: any): string
	local what, help = kit.lineLeft(who)
	return string.format(
		'"What was that?" %s · "Help!" %s',
		if what > 0 then string.format("in %.0f s", what) else "ready",
		if help > 0 then string.format("in %.0f s", help) else "ready"
	)
end

-- A new heist (and `career witness reset`): nobody's done anything, nobody's said anything.
function kit.forget()
	table.clear(crimes)
	table.clear(trouble)
	table.clear(lifted)
	table.clear(spoke.what)
	table.clear(spoke.help)
end

kit.PLAIN = PLAIN
kit.FLOOR_SIGHT = FLOOR_SIGHT
kit.LOUD = LOUD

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
			-- (Career/CopsIndoor's labels on shut doors: a wall to a resident or a guard, as ever.)
			Costs = { CopDoor = math.huge, CopForce = math.huge },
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
			-- (2026-12-16, Shared.CareerCarry's SMOOTH: one flying on its thrower's own machine
			-- is seen here late, its velocity at the touch still what it was in their hands.
			-- Handling says how fast it's taken to be going instead: Handling.pace.)
			local handling = kit.part("Handling")
			local pace = if handling and type(handling.pace) == "function" then handling.pace(node) else nil
			return pace or hit.AssemblyLinearVelocity.Magnitude, holders[node]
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

-- What `r` makes of `p`, if they can see them: "help" (theirs to cry out at, and plain to see),
-- "what" (a glimpse, or only out on the lawn) or nil (out of sight, or nobody's business:
-- kit.notice, which has the car going by, the road and the party); and where they are.
local function sees(r: Person, p: Player, t: number): (string?, Vector3?)
	local pr = kit.rootOf(p)
	if not pr or p:GetAttribute("Hidden") or p:GetAttribute("InCutscene") or p:GetAttribute("Status") ~= "Alive" then
		return nil, nil
	end
	local house = r.home.house
	local at = pr.Position
	local eye = (r.head or r.root).Position
	local off = at - eye
	local d = off.Magnitude
	local base = kit.personSight(p, at)
	-- (A floor between them: not as far, only the way they face, and only by a true line.)
	local across = kit.floorsApart(house, eye, at)
	if across then
		base *= FLOOR_SIGHT
	end
	-- (On edge they glimpse farther; what's plain to see stays where it was.)
	if d > (if t < r.edgeUntil then base * EDGE_SIGHT else base) then
		return nil, nil
	end
	-- (Calm, they see what's in front of them; frightened, they watch every way.)
	local calm = r.state == "Calm" or r.state == "Return"
	if (d > NOTICE or across) and calm then
		local look = flat(r.root.CFrame.LookVector)
		local to = flat(off)
		if look.Magnitude > 0.01 and to.Magnitude > 0.01 and look.Unit:Dot(to.Unit) < -0.15 then
			return nil, nil
		end
	end
	-- (Whoever's frightened them already they know at any distance they can see.)
	local what = kit.notice(p, at, house, d <= base * PLAIN or (r.intruder == p and not calm), false, r.unit)
	if not what then
		return nil, nil
	end
	local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
	if not kit.sightLine(eye, if head then head.Position else at, across) then
		return nil, nil
	end
	return what, at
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
	if r.gun and r.state ~= "Armed" then
		HomeGuns.holster(r) -- (an armed homeowner's is away whatever else they're doing; down, it stays as they fell)
	end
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

-- Their voice: one of the two lines, if they've not said that one in the last LINE_COOLDOWN
-- (kit.maySay: every "Help!" and "What was that?" of theirs comes through here). Asking again
-- costs nothing: whoever calls this goes on with what they were doing, heard or not.
local function line(r: Person, list: { string }, t: number, gap: number?)
	if t < r.nextLine or not kit.maySay(r, if list == WHAT then "what" else "help", r.home.house, t) then
		return
	end
	r.nextLine = t + (gap or 4)
	kit.say(r.head or r.root, list[rng:NextInteger(1, #list)], r.voice)
end

-- "What was that?": from them once a LINE_COOLDOWN at the most, and from their house once a
-- WHAT_HOME_GAP (kit.maySay). Only the voice: what they do besides is the caller's.
local function ask(r: Person, t: number)
	line(r, WHAT, t, 4)
end

-- Something's there (a glimpse of someone, one of the few loud sounds): on edge, a look that way
-- if they were about their evening, and the question. Never a cry, a corner or a call.
local function wonder(r: Person, at: Vector3, t: number)
	local st = r.state
	if st == "Dead" or st == "Out" or st == "Down" or st == "Tied" or st == "Frozen" then
		return
	end
	r.edgeUntil = t + EDGE
	if (st == "Calm" or st == "Return") and t >= r.nextGlance then
		r.nextGlance = t + 2 -- (a look, not a stare: they go on with their evening between)
		kit.face(r.root, at)
	end
	if not r.seen then
		ask(r, t)
	end
end

local function releaseCorner(r: Person)
	local i = r.cornerI
	if i then
		local use = r.home.cornerUse
		use[i] = math.max(0, (use[i] or 1) - 1)
		r.cornerI = nil
	end
end

HomeGuns.bind(kit, { releaseCorner = releaseCorner })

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

-- They've seen you (or only heard a housemate's cry: `p` nil): a cry, and off to a corner.
-- `mayDial`: the first to see you takes out the phone.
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
	end
	if p then
		line(r, HELP, t, if wasCalm then 3 else HELP_GAP) -- (again, already hiding)
	else
		ask(r, t) -- (they haven't seen anyone: the question, if nobody there has just asked it)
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
	-- (The others in the house hear the cry, and hide too: in the block, only whoever shares
	-- the apartment. They haven't seen you: no "Help!" of their own and no word to the police
	-- till they do.)
	for _, o in home.people do
		if o ~= r and o.unit == r.unit and (o.state == "Calm" or o.state == "Return") then
			if (o.root.Position - r.root.Position).Magnitude < HEAR_CRY then
				task.delay(rng:NextNumber(0.4, 1.1), function()
					if o.state == "Calm" or o.state == "Return" then
						alarm(o, nil, at, false)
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

-- A shop's staff held up (Career/Holdup): hands up where they stand, the phone put away (a call
-- they were making is dropped), and from there Holdup has them till its robbers have gone.
Holdup.bind(kit, {
	staff = function(r: Person): boolean
		-- (a lodging's: whoever is at its desk, not a guest in a room)
		return r.role == "resident"
			and (STAFF[r.home.kind] ~= nil or (LODGING[r.home.kind] ~= nil and r.unit == "core"))
	end,
	hold = function(r: Person, by: Player, t: number)
		if r.state == "Calm" or r.state == "Return" then
			Bystanders.setScripted(r.model, true)
			Bystanders.setPose(r.model, "stand")
		end
		releaseCorner(r)
		freeze(r, by, t)
		r.phoneBackAt = 0 -- (it's in their pocket, not on the floor: theirs again the moment they're let be)
	end,
	alarm = function(r: Person, p: Player?, at: Vector3?, mayDial: boolean)
		r.state = "Return" -- (as if calm: alarm gives the cry and sends them to a corner)
		alarm(r, p, at, mayDial)
	end,
	peopleOf = function(house: any): { Person }
		local home = homeFor(house)
		return if home then home.people else {}
	end,
})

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
	kit.crime(by, "hurt someone", true, house) -- (whoever sees them next has seen who did it)
	for _, fn in attackedHooks do
		task.spawn(fn, house, by, model, how)
	end
end

-- Someone in the house saw that (on another floor: only by a true line, and not as far): a
-- party scatters; anyone else is frightened. Nobody who didn't see it knows.
local function witness(home: Home, victim: Person, by: Player?)
	local at = victim.root.Position
	for _, o in home.people do
		if o == victim or o.state == "Dead" or o.state == "Out" or o.state == "Down" or o.state == "Tied" then
			continue
		end
		local eye = (o.head or o.root).Position
		local across = kit.floorsApart(home.house, eye, at)
		local reach = if across then WITNESS * FLOOR_SIGHT else WITNESS
		if (eye - at).Magnitude < reach and kit.sightLine(eye, at + Vector3.new(0, 1, 0), across) then
			if o.role == "guest" and not home.ruined then
				Residents.scatter(home.house, at, by, "knockdown")
				return
			end
			if o.state == "Calm" or o.state == "Return" then
				alarm(o, by, at, true)
			else
				-- (Hiding already, from a cry or a party's panic: now they've seen something.)
				local t = os.clock()
				o.calmAt = math.max(o.calmAt, t + CALM_AFTER)
				o.intruder = by or o.intruder
				if o.state ~= "Frozen" and canDial(o, t) then
					startDial(o, t)
				end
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

-- Shoplifting ----------------------------------------------------------------------------------------
-- (2026-12-14, the owner: "when i steal from the gas station and walkout the door, they should
-- call the cops".) A shop that's open (OPEN) lets a customer go where they like with whatever's
-- in their hands; what it minds is its goods going out of the door unpaid for. Whoever takes
-- loot off its floor (Loot.onTaken: into the bag or into their arms) has it on them (`lifted`).
-- The moment they're out of the building with it, whoever of the shop is on their feet in there
-- and about their night (the clerk: not out cold, tied, or hiding already) shouts after them and
-- takes out the phone, as for anyone seen at a crime (`alarm`: the dial can be stopped as ever),
-- and the shop is done with them for the night (`trouble`: in there again they're an intruder).
-- The bell on the door tells the clerk: it doesn't take eyes on it. Nobody up to hear it: they
-- got away with it, and they're a customer still.
-- SHOP_MINDS_THEFT = false: as before, a customer whatever they carry out.
local SHOP_MINDS_THEFT = true
local THIEF = { "Hey! You didn't pay for that!", "Stop! Thief!", "Hey! Get back here!" }
-- Studs from the shop's front door: next seen outside it further off than this, it wasn't on
-- their own feet they left (arrested, the heist over): nothing.
local LIFT_NEAR = 80

-- Loot's hook: `p` took something that lay at `at`.
local function lootTaken(p: Player, at: Vector3)
	if not SHOP_MINDS_THEFT then
		return
	end
	for _, house in (map and map.Houses) or {} do
		if OPEN[house.kind] and kit.inHouse(house, at) and not kit.troubleAt(house, p) then
			local set = lifted[p]
			if not set then
				set = {}
				lifted[p] = set
			end
			set[house] = true
		end
	end
end

-- Out of the door with it, at `at`.
local function walkedOut(house: any, p: Player, at: Vector3, t: number)
	local home = homeFor(house)
	local heard = false
	for _, r in (home and home.people) or {} do
		if (r.state == "Calm" or r.state == "Return") and kit.inHouse(house, r.root.Position) then
			if not heard then
				heard = true
				kit.crime(p, "walked out without paying", false)
				local done = trouble[p]
				if not done then
					done = {}
					trouble[p] = done
				end
				done[house] = true
			end
			-- (Their own line for it, and no "Help!" on top of it: `alarm`'s comes later, into the phone.)
			r.nextLine = t + 3
			kit.say(r.head or r.root, THIEF[rng:NextInteger(1, #THIEF)], r.voice)
			alarm(r, p, at, true)
		end
	end
end

-- Each tick: whoever has a shop's goods on them and has just left its building.
local function shopTick(t: number)
	for p, set in lifted do
		local pr = if p.Parent then kit.rootOf(p) else nil
		for house in set do
			if not pr then
				set[house] = nil
			elseif not kit.inHouse(house, pr.Position) then
				set[house] = nil
				local off = kit.nearHouse(house, pr.Position)
				if off <= LIFT_NEAR or off == math.huge then -- (huge: a shop with no front given)
					walkedOut(house, p, pr.Position, t)
				end
			end
		end
		if next(set) == nil then
			lifted[p] = nil
		end
	end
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
	if st == "Down" or st == "Out" then
		kit.cameRound(r) -- (up again: "Help!" is theirs to cry at once, whenever they last did)
	end
	if st == "Down" then
		-- (Up from a first blow: a cry, and off to a corner; the phone again once it's back.)
		r.state = "Return" -- (as if calm: alarm gives the cry and tells the housemates)
		alarm(r, r.intruder, r.threatAt, true)
		r.calmAt = t + CALM_AFTER
		if r.intruder and HomeGuns.ready(r) then
			-- (An armed homeowner, HomeGuns: up from a first blow the gun comes up again.)
			cancelDial(r, false)
			HomeGuns.confront(r, r.intruder, t)
		end
		st = r.state
	elseif st == "Out" then
		-- (Up again, shaken: they hide where they are, and if you're still there they dial again.)
		Bystanders.setScripted(r.model, true)
		r.calmAt = t + 25
		r.corner = nil
		HomeGuns.shaken(r) -- (an armed homeowner who's been out cold has had enough of it)
		cower(r)
		st = r.state
	end
	-- (A shop's staff with a gun on them, Career/Holdup: hands up, and nothing else of theirs
	-- till the robbers have gone.)
	if Holdup.step(r, t) then
		return
	end
	st = r.state
	-- Up and about (on edge at a noise or a glimpse, running, on their way back), they put the
	-- light on where they are: Career/RoomLights (its PEOPLE; asked twice a second at the most).
	if (st == "Flee" or st == "Return" or (st == "Calm" and t < r.edgeUntil)) and t >= (r.lightAt or 0) then
		r.lightAt = t + 0.5
		local RL = kit.part("RoomLights")
		if RL then
			RL.person(r.root.Position, "person")
		end
	end
	-- Who they can see (re-checked every other tick).
	if look then
		local seen, seenD, seenAt = nil, math.huge, nil
		local glimpse, glimpseD = nil, math.huge
		for _, p in watch do -- (in the house, or near it: through the windows)
			local what, at = sees(r, p, t)
			if what and at then
				local d = (at - r.root.Position).Magnitude
				if what == "help" then
					if d < seenD then
						seen, seenD, seenAt = p, d, at
					end
				elseif d < glimpseD then
					glimpse, glimpseD = at, d
				end
			end
		end
		r.seen, r.seenAt = seen, seenAt
		if glimpse and not seen then
			wonder(r, glimpse, t) -- (too far to be sure, or only out on the lawn: a look, the question)
		end
	end
	local seen = r.seen
	if st == "Calm" or st == "Return" then
		if seen then
			if r.role == "guest" and not r.home.ruined then
				-- (Whoever walks in is one more guest: kit.suspicion. This is violence in their
				-- sight, or someone who's been violent here already: the one who saw them says so
				-- over the screams.)
				tip(r, seen, r.seenAt, t)
				Residents.scatter(r.home.house, r.seenAt, seen, "violence")
				r.nextLine = 0
				line(r, HELP, t, HELP_GAP)
			elseif HomeGuns.ready(r) then
				-- (An armed homeowner, HomeGuns: the cry and the housemates as ever, but they
				-- stand where they are and the gun comes up. The phone is for when they lose you.)
				alarm(r, seen, r.seenAt, false)
				HomeGuns.confront(r, seen, t)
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
	if st == "Armed" then
		-- (An armed homeowner with the gun up, HomeGuns. Lost you: a corner and the phone, as anyone.)
		if HomeGuns.step(r, t) == "lost" then
			r.calmAt = t + CALM_AFTER
			r.fleeUntil = t + FLEE_MAX
			r.state = "Flee"
			r.corner = pickCorner(r, r.threatAt)
			refreshPose(r)
			if canDial(r, t) then
				startDial(r, t)
			end
		end
		return
	end
	if st == "Flee" or st == "Cower" then
		local threat = threatClose(r, here, FREEZE_NEAR)
		if threat then
			freeze(r, threat, t)
			return
		end
		if seen and HomeGuns.ready(r) then
			-- (Hiding, and there you are again: an armed homeowner's gun comes up again.)
			cancelDial(r, false)
			HomeGuns.confront(r, seen, t)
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

-- A noise. Whoever made it is at a crime for anyone who has them in sight (CRIME_NOISE). And one
-- of the few sounds nobody could miss (LOUD), on a house's own property (kit.onTheirs), is heard
-- by whoever of that house it reaches (each one in its reach, two thirds of it from outside the
-- walls, half of that over a party's music): on edge, a look that way, the question from one of
-- them (`wonder`). Never a cry, a corner or a call: that takes eyes. No other house hears it.
-- (A shot within 50 studs of a house, a blast within 90, sent everyone in it to the corners and
-- one of them to the phone; any noise at all in its reach plus 40 got the question. The lead,
-- 2026-12-13: "this detection mechanic should be solely on sight, maybe smashing a window can
-- alert" · "if im at one house and start shooting in it, the other houses shouldnt be able to
-- hear that going on, like only if im on their property should they be concerned".)
local function heard(pos: Vector3, radius: number, kind: string, source: Player?)
	local t = os.clock()
	if kind == "Gunshot" and source then
		lastShot[source] = t
	end
	local crime = CRIME_NOISE[kind]
	if crime then
		kit.crime(source, crime.why, crime.violent, pos)
	end
	if not LOUD[kind] then
		return
	end
	for _, home in homes do
		if #home.people == 0 or not kit.onTheirs(home.house, pos, source) then
			continue
		end
		local party = home.kind == "Party" and not home.ruined
		local inside = kit.inHouse(home.house, pos)
		local ear = radius * (if inside then 1 else 0.65) * (if party then PARTY_EAR else 1)
		for _, r in home.people do
			if r.root and r.root.Parent and (r.root.Position - pos).Magnitude < ear then
				wonder(r, pos, t)
			end
		end
	end
end

-- The whole house panics --------------------------------------------------------------------------

-- Everyone on their feet runs for a corner, a few of them scream, and two or three (a party; one
-- anywhere else) dial at once, each one to be stopped. Party (and the guests' own eyes) call it.
-- The phones, and "Help!", only for something one of them saw (`why` in SAW): for a shot or a
-- blast they only heard, or the music cut, they run and scream, and whoever then sees who did it
-- dials (personTick).
function Residents.scatter(house: any, at: Vector3?, by: Player?, why: string?)
	local home = homeFor(house)
	if not home then
		return
	end
	local saw = SAW[why or ""] == true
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
		if saw and home.callers < want and not r.dialing and t >= r.phoneBackAt then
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
				elseif saw and kit.maySay(r, "help", home.house, os.clock()) then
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
	if house.block then
		return out -- (a house on the Block: Career/Gang's own people live there)
	end
	local function take(list: { CFrame }, n: number, role: string, first: string, rest: string)
		for i = 1, math.min(n, #list) do
			table.insert(out, { cf = list[i], role = role, name = if #out == 0 then first else rest })
		end
	end
	if typeof(house.crowd) == "table" then
		-- (A place that says who is in it and where: the casino's dealers, cashier, barman and
		-- guests, each { cf, role, name }. Neighborhood/Casino.)
		for _, pick in house.crowd do
			if typeof(pick) == "table" and typeof(pick.cf) == "CFrame" then
				table.insert(out, { cf = pick.cf, role = pick.role or "guest", name = pick.name or "a guest" })
			end
		end
		return out
	end
	if
		kind == "TechShop"
		or kind == "JewelryStore"
		or kind == "Boutique"
		or kind == "Bank"
		or kind == "Police"
		or kind == "Abandoned"
	then
		return out -- (shut for the night: guards only, or nobody)
	elseif STAFF[kind] then
		-- Open all night: one clerk behind the counter (the map's post, else a room's spot); the
		-- burger place, its cashier and the worker at the pick-up window.
		local at: { CFrame } = {}
		for _, cf in house.posts or {} do
			if typeof(cf) == "CFrame" then
				table.insert(at, cf)
			end
		end
		if #at == 0 then
			at = spots
		end
		take(at, STAFF[kind].n, "resident", STAFF[kind].name, STAFF[kind].name)
	elseif LODGING[kind] then
		-- Whoever's on the desk tonight, and a guest in some of the rooms (a room with a `unit`
		-- of its own and a place to be).
		for _, cf in house.posts or {} do
			if typeof(cf) == "CFrame" then
				table.insert(out, { cf = cf, role = "resident", name = LODGING[kind].staff })
				break
			end
		end
		for _, room in house.rooms or {} do
			local cf = room.people and room.people[1]
			if room.unit ~= nil and room.unit ~= "core" and typeof(cf) == "CFrame" then
				if rng:NextNumber() < LODGING[kind].full then
					table.insert(out, { cf = cf, role = "resident", name = "a guest" })
				end
			end
		end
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
		unit = kit.unitOf(home.house, cf.Position + Vector3.new(0, 2, 0)),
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
		nextGlance = 0,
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
	if pick.name == "the homeowner" and type(home.house.armed) == "string" then
		HomeGuns.arm(r, home.house.armed) -- (this house's owner has a gun: Career/HomeGuns, by the lot's own dice)
	end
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
			kit.crime(by, "threw something at someone", true, home.house)
			cancelDial(r, true)
			alarm(r, by, part.Position, false)
		end
	end)
	kit.tieable(model, {
		canTie = function(): boolean
			return r.state == "Out" or r.state == "Cower" or r.state == "Frozen"
		end,
		onTied = function(by: Player?)
			kit.crime(by, "tied someone up", false)
			cancelDial(r, r.dialing)
			releaseCorner(r)
			r.state = "Tied"
			r.intruder = by
			kit.halt(r.walker)
			Bystanders.setScripted(model, true)
		end,
		-- The tie's given (Career/ZipTies' LAST): as one who's come round, shaken. They hide where
		-- they are, and if you're still there they dial again.
		onFreed = function()
			if r.state ~= "Tied" then
				return
			end
			HomeGuns.shaken(r) -- (an armed homeowner who's been tied has had enough of it)
			kit.cameRound(r) -- ("Help!" is theirs to cry at once)
			Bystanders.setScripted(model, true)
			r.calmAt = os.clock() + 25
			r.corner = nil
			cower(r)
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

-- One more building in the town, after everyone's in (Career/Diner's debug word stands a
-- burger place up on a job): its people come in now. Nothing between jobs: `spawn` has it then.
function Residents.addHouse(house: any)
	if not live or homeFor(house) then
		return
	end
	local spots = spotsOf(house)
	local home = newHome(house, spots)
	table.insert(homes, home)
	for _, pick in picksFor(house, spots) do
		task.spawn(spawnOne, home, pick, token)
	end
end

-- ...and one taken away again: its people with it.
function Residents.dropHouse(house: any)
	for i, home in homes do
		if home.house == house then
			for _, r in home.people do
				byModel[r.model] = nil
				r.model:Destroy()
			end
			table.remove(homes, i)
			return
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
	Holdup.clear()
	kit.forget() -- (a new heist: nobody's done anything, nobody's said anything)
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
-- `career residents hear` makes a sprint's noise where you stand (nobody hears one any more:
-- that they don't is the check).
function Residents.debug(d: { [string]: any })
	Holdup.debug(d) -- (night career rob: holding up a shop's cashier, Career/Holdup)
	-- (night career homeguns: the armed homeowners, Career/HomeGuns.)
	HomeGuns.debug(d, function(): { any }
		local all = {}
		for _, home in homes do
			for _, r in home.people do
				table.insert(all, r)
			end
		end
		return all
	end)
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
		if a == "lifted" then
			-- (Shoplifting: who has an open shop's goods on them, still inside it.)
			local out: { string } = {}
			for p, set in lifted do
				for house in set do
					table.insert(out, p.Name .. " has goods of " .. tostring(house.id))
				end
			end
			for p, set in trouble do
				for house in set do
					table.insert(out, tostring(house.id) .. " is done with " .. p.Name)
				end
			end
			return if #out > 0 then table.concat(out, " · ") else "nobody has a shop's goods on them"
		end
		if a == "ko" or a == "shove" then
			-- (the nearest one on their feet takes a blow from `player`. "ko": a thrown thing's, out
			-- cold at once for KO_TIME, the countdown over them, client WakeTimers. "shove": the
			-- bat's first, knocked over a moment, no countdown. The reply: who, how far, how long.)
			local r = player and kit.rootOf(player)
			local best, bestD = nil, math.huge
			for _, home in homes do
				for _, o in home.people do
					local dd = if r then (o.root.Position - r.Position).Magnitude else 0
					if o.state ~= "Dead" and not Bystanders.isDown(o.model) and dd < bestD then
						best, bestD = o, dd
					end
				end
			end
			if not best then
				return "nobody on their feet"
			end
			local from = best.root.Position + best.root.CFrame.LookVector * 2
			local hit = Bystanders.bonk(best.model, from, player, if a == "ko" then Vector3.new(0, 4, 0) else nil)
			return string.format(
				"%s %s at %.0f studs: %s, wakes in %s s",
				best.model.Name,
				a,
				bestD,
				if hit then "down" else "not hit",
				tostring(best.model:GetAttribute("WakeFor") or "-")
			)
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
	-- `career witness`: what the witness rules make of you where you stand: the road, a crime, the
	-- nearest building and what you are to it, the nearest person (what they see of you, a floor
	-- between, how long till they may say each line again) and the nearest guard (Guards.view).
	-- `career witness reset`: nobody's said anything and nobody's done anything.
	d.witness = function(player: Player?, arg: any): string
		if string.lower(tostring(arg or "")) == "reset" then
			kit.forget()
			return "witness: every line said and every crime forgotten"
		end
		local pr = player and kit.rootOf(player)
		if not player or not pr then
			return "no body"
		end
		local pos = pr.Position
		local t = os.clock()
		local out: { string } = {}
		local rd: number? = nil
		if map and type(map.RoadDist) == "function" then
			local ok, v = pcall(map.RoadDist, pos)
			rd = if ok and type(v) == "number" then v else nil
		end
		table.insert(
			out,
			if rd
				then string.format(
					"road: %s (%.1f studs from a centre line; the road is %g)",
					if kit.onRoad(pos) then "ON it" else "off it",
					rd,
					(tonumber(map.RoadHalf) or 11) + ROAD_VERGE
				)
				else "road: no town to ask"
		)
		local why, violent = kit.criminal(player)
		table.insert(
			out,
			string.format(
				"crime: %s%s · in a car: %s · going by (nobody minds, the police neither): %s",
				why or "none",
				if violent then " (violence)" else "",
				tostring(player:GetAttribute("FreeCarSeat") ~= nil),
				tostring(kit.passing(player, pos))
			)
		)
		-- (The building they're in, else at, else on the plot of, else nearest the front door of.)
		local best, bestD = nil, math.huge
		for _, house in (map and map.Houses) or {} do
			local dd = if kit.inHouse(house, pos)
				then -3
				elseif kit.atBuilding(house, pos, HOME_NEAR) then -2
				elseif kit.onPlot(house, pos) then -1
				else kit.nearHouse(house, pos)
			if dd < bestD then
				best, bestD = house, dd
			end
		end
		if best then
			local s1, w1 = kit.suspicion(player, pos, best, false)
			local s2, w2 = kit.suspicion(player, pos, best, true)
			table.insert(
				out,
				string.format(
					"building: %s %s%s, you're %s · to its people: %s (%s) · to its guards and cameras: %s (%s)",
					tostring(best.id),
					tostring(best.kind),
					if best.kind ~= "Party" and not OPEN[best.kind]
						then ""
						elseif
							kit.troubleAt(best, player)
						then " (open, but it's done with you (violence here, or its goods carried out): a house like any other)"
						else " (open to you: only hitting someone or firing here ends that)",
					if bestD == -3
						then "inside it"
						elseif bestD == -2 then string.format("at it (within %g studs of its rooms)", HOME_NEAR)
						elseif bestD == -1 then "on its plot"
						else string.format("off its plot (%.0f studs from its front door)", bestD),
					s1 or "nothing",
					w1,
					s2 or "nothing",
					w2
				)
			)
		end
		local near, nearD = nil, math.huge
		for _, home in homes do
			for _, r in home.people do
				if r.state ~= "Dead" and r.root and r.root.Parent then
					local dd = (r.root.Position - pos).Magnitude
					if dd < nearD then
						near, nearD = r, dd
					end
				end
			end
		end
		if near then
			local house = near.home.house
			local what = sees(near, player, t)
			local f = house.front
			local s3, w3 = kit.suspicion(player, pos, house, false, near.unit)
			table.insert(
				out,
				string.format(
					"person: %s of %s%s, %s, %.0f studs · to them you are: %s (%s) · a floor between: %s · watching for you: %s · sees you as: %s · may say %s",
					near.role,
					tostring(house.id),
					if near.unit ~= nil then " apartment " .. tostring(near.unit) else "",
					near.state,
					nearD,
					s3 or "nothing",
					w3,
					tostring(kit.floorsApart(house, (near.head or near.root).Position, pos)),
					tostring(
						kit.inHouse(house, pos) or (typeof(f) == "CFrame" and (f.Position - pos).Magnitude < WATCH_OUT)
					),
					what or "nothing",
					kit.lineText(near)
				)
			)
		end
		local guards = kit.part("Guards")
		if guards and type(guards.view) == "function" then
			local ok, s = pcall(guards.view, player)
			if ok and type(s) == "string" then
				table.insert(out, s)
			end
		end
		return table.concat(out, "\n")
	end
	-- `career lines [studs]`: everyone alive within that of you (60), nearest first, and how long
	-- till each may say each of their two lines again (kit.maySay: LINE_COOLDOWN from when they
	-- last said it; "ready": they've not said it, or it's run out, or they've come round since).
	d.lines = function(player: Player?, arg: any): string
		local pr = player and kit.rootOf(player)
		if not pr then
			return "no body"
		end
		local pos = pr.Position
		local reach = tonumber(arg) or 60
		local rows: { { d: number, text: string } } = {}
		for _, home in homes do
			for _, r in home.people do
				local dd = if r.root and r.root.Parent then (r.root.Position - pos).Magnitude else math.huge
				if r.state ~= "Dead" and dd <= reach then
					table.insert(rows, {
						d = dd,
						text = string.format(
							"%s of %s, %s, %.0f studs · %s",
							r.role,
							tostring(home.house.id),
							r.state,
							dd,
							kit.lineText(r)
						),
					})
				end
			end
		end
		local guards = kit.part("Guards")
		if guards and type(guards.lines) == "function" then
			local ok, list = pcall(guards.lines, pos, reach)
			if ok and type(list) == "table" then
				for _, row in list do
					table.insert(rows, row)
				end
			end
		end
		table.sort(rows, function(a, b)
			return a.d < b.d
		end)
		local out = {
			string.format(
				"lines: %d within %g studs (a line said: not that one again for %g s)",
				#rows,
				reach,
				LINE_COOLDOWN
			),
		}
		for _, row in rows do
			table.insert(out, row.text)
		end
		return table.concat(out, "\n")
	end
	local sub = d._career
	if type(sub) == "table" then
		sub.residents = d.residents
		sub.witness = d.witness
		sub.lines = d.lines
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
		crimes[p] = nil
		trouble[p] = nil
		lifted[p] = nil
	end)
	-- (What leaves an open shop unpaid for: Shoplifting.)
	local loot = kit.part("Loot")
	if loot and type(loot.onTaken) == "function" then
		loot.onTaken(lootTaken)
	end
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
		local shopOk, shopErr = pcall(shopTick, t)
		if not shopOk then
			warn("[Residents]", shopErr)
		end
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
		local okH, errH = pcall(Holdup.tick, t)
		if not okH then
			warn("[Residents] Holdup.tick:", errH)
		end
		for _, home in homes do
			local here = inside[home] or empty
			local watch = near[home] or empty
			for _, r in home.people do
				local ok, err = pcall(personTick, r, t, here, look, watch)
				if not ok then
					warn("[Residents]", err)
				end
				-- (The face for it: Bystanders draws only on a change. Out cold and dead are its own.)
				Bystanders.setMood(r.model, if SCARED[r.state] then "scared" else "calm")
			end
		end
	end)
end

return Residents
