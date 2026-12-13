-- ModuleScript → ServerScriptService.Server.Nights.Night1 (folder module)
-- Night 1, Willow Creek Elementary. The map itself is built by Server.Map (Woods + School +
-- Landmarks) and the objective chain lives in Server.Objectives; this module plugs both into
-- the night contract (docs/NIGHTS.md) and adds everything that makes the night a night:
--   • searching: ~70 drawers, desks, lockers, boxes, bags and chests, re-rolled every round
--     (fuses, keys, batteries, change, notes, and now and then something that bites)
--   • keys + doors: Pike's keys (the cabin's cellar) open the maintenance shed, whose key
--     board has the BOILER KEY; the PRINCIPAL'S KEY is in one of the staff desks
--   • the bolt cutters: at one of two places the gate notice names (random each round)
--   • co-op: the cellar hatch (two heave it up in a second, alone it takes long and LOUD),
--     the generator choke (see Objectives), and the kids, who freeze in a flashlight beam
--   • the kids (Classmates.luau): class 2B. Each turns up once, at an event, and stays dead
--   • the night's other things that bite (Enemies.luau), each once, at a place or a moment: rats
--     in the school's dark corners (the shed's padlock, the kitchen cupboards, the restroom, the
--     generator's racket), the tall thing in the halls once the power's back, and the grinning
--     things on long legs in the woods (dens off the trails from the start, by the creek, and for
--     whoever goes back out there). Once a child's voice counts to twenty out in the woods (while
--     you hunt for the bolt cutters), they stalk you (EVENTS.Counting → Enemies.setStalking)
--   • story notes (Story.luau) and the cutscenes: the crash, the monster waking, the call, the van
--   • the opening (Prologue.luau): you start IN the crashed car, radio playing (Radio.luau); the
--     key won't turn it over, you get out and look, there's no signal, there's a school...
--   • the car route (Car.luau): what the crash broke is rolled per round (a jack, a fan belt, a
--     gas can, a battery); fix it and it drives you out
--   • the monster's lair moves (gym / music room / cafeteria) and he bursts through closed doors

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local TeacherRig = require(script.Parent.Parent.TeacherRig)
local Attention = require(script.Attention)
local Car = require(script.Car)
local Classmates = require(script.Classmates)
local Enemies = require(script.Enemies)
local Creeps = require(script.Creeps)
local Bigfoot = require(script.Bigfoot)
local Footlocker = require(script.Footlocker)
local Hazards = require(script.Hazards)
local Prologue = require(script.Prologue)
local Radio = require(script.Radio)
local Story = require(script.Story)

local Night = {}

local GROUP = "Night1"
local MAX_KIDS = 12 -- the whole of class 2B, and not one more
local CUTTER_PLACES = { "Campsite", "Bus", "Well", "Graveyard", "Playground", "Tower", "Blind" }
-- Too small for a pair of bolt cutters.
local NO_CUTTERS = { ["Lunchbox"] = true, ["First-aid kit"] = true, ["Ammo can"] = true }
-- The parts the crash can call for, and every place one might turn up (each with its own find).
local CAR_PARTS = {
	{
		key = "fuel",
		item = "GasCan",
		places = {
			{
				at = "Bus",
				prefer = "Bus seats",
				text = "Behind the driver's seat: a GAS CAN. Half full.",
			},
			{ at = "Campsite", text = "Under a tarp by the fire pit: a GAS CAN. Still heavy." },
			{ at = "Tower", text = "A ranger's GAS CAN, out of the rain. It sloshes." },
			{ at = "Blind", text = "A hunter's GAS CAN, for a quad bike long gone." },
			{ at = "Graveyard", text = "Behind a headstone: the groundskeeper's GAS CAN. Half full." },
		},
	},
	{
		key = "battery",
		item = "CarBattery",
		places = {
			{
				at = "Campsite",
				prefer = "Duffel bag",
				text = "Wrapped in a jumper: a CAR BATTERY, wires still clipped on.",
			},
			{
				at = "Bus",
				text = "A spare BATTERY under the back seat. Someone meant to come back.",
			},
			{
				at = "Tower",
				text = "The tower radio's BATTERY. Green terminals, but still good.",
			},
			{ at = "Blind", text = "A CAR BATTERY wired to a dead spotlight. Still holds a charge." },
		},
	},
}
-- Creator Store props that look like you could open them, so you can (Map/Props, Map/Camps).
-- Anything else (a chair, a stand, a waste basket) only gets kicked over.
local WOODS_PROPS = {
	Cooler = "Cooler",
	Backpack = "Backpack",
	BackpackB = "Backpack",
	Crate = "Crate",
	WoodBarrel = "Barrel",
}
local SCHOOL_PROPS = {
	Backpack = "Backpack",
	BackpackB = "Backpack",
	CardboardBox = "Cardboard box",
	OpenBox = "Box",
	Crate = "Crate",
	FilingCabinet = "Filing cabinet",
	JanitorCart = "Janitor's cart",
	TrashCan = "Trash can",
}
-- Where at each place the bolt cutters can be: only that place's own, obvious containers (Map/
-- Landmarks builds them; the well's crate is Map/Props'), never a crate somewhere off in the
-- trees. And what you think when you get there (once the notice has named it), which says where
-- to look without giving it away: { labels, thought }.
local CUTTER_SPOTS: { [string]: { labels: { string }, thought: string } } = {
	Campsite = {
		labels = { "Duffel bag" },
		thought = "The campsite. If they left them here, they'll be in that bag by the tent.",
	},
	Bus = {
		labels = { "Bus seats", "Lost property box" },
		thought = "The old bus. If they're here, they're on board, or in that lost property box.",
	},
	Well = {
		labels = { "Bucket", "Crate" },
		thought = "The well. If they're here: the crate by it, or the bucket up on the rim.",
	},
	Graveyard = {
		labels = { "Offering box" },
		thought = "The graveyard. If anyone left them here, it's up by that crypt.",
	},
	Playground = {
		labels = { "Sandbox", "Lost & found box" },
		thought = "The old park. If they're here: the lost and found, or that sandbox.",
	},
	Tower = {
		labels = { "Ranger's footlocker" },
		thought = "The fire tower. If the ranger kept any tools, they're up in the cab.",
	},
	Blind = {
		labels = { "Hunter's pack" },
		thought = "The hunting blind. If he left them here, they're in that pack of his.",
	},
}
local SWING_STOP = 22 -- studs from the swings: they stop dead, and the kids come (once a round)
-- Going back out to one of these once the school's open, something on long legs is waiting.
local RETURN_LANDMARKS = { "Cabin", "Bus", "Tower", "Blind", "Campsite", "Graveyard", "Shed" }
local LAIRS = {
	{ id = "Gym", at = Vector3.new(0, 4.6, 48), weight = 0.5 },
	{ id = "Music", at = Vector3.new(-28, 4.6, -58), weight = 0.25 }, -- the conductor, facing the chairs
	{ id = "Cafeteria", at = Vector3.new(84, 4.6, -40), weight = 0.25 },
}

local Game
local gs = Net.gameState()
local token = 0
local diff: any = Config.getDifficulty("Night1")

local fixed: { [string]: any } = {} -- cellar / glovebox / boot / keyboard
local byLandmark: { [string]: { any } } = {}
local woodsAll: { any } = {}
local schoolAll: { any } = {}
local teacherDesks: { any } = {}
local lockedIn: { [string]: { any } } = { Boiler = {}, Principal = {} }
local principalDesk: any = nil
local lunchbox: any = nil
local doors: { [string]: any } = {}
local doorParts: { [string]: BasePart } = {}
local patrol: { Vector3 } = {}
local basePatrol: { Vector3 } = {}
local roomPatrol: { [string]: { Vector3 } } = { Boiler = {}, Principal = {} }
local lair = LAIRS[1]
-- Prompts behind a locked door stay off until it's unlocked (so nobody searches through a wall).
local behind: { [string]: { ProximityPrompt } } = { Boiler = {}, Principal = {}, Shed = {} }
local events: { [string]: boolean } = {}
local retryAt: { [string]: number } = {} -- (an event that found nowhere to happen tries again after this)
-- Where the monster caught someone: their drop point if they quit before the body hits the floor.
local caughtAt: { [Player]: Vector3 } = {}
local kidsSpawned = 0
local wellKid = false
local cellarKid = false
local cutterAt: any = nil
local cutterWatch: { RBXScriptConnection } = {} -- (this round's "searched them all" listeners)

-- Helpers ---------------------------------------------------------------------------------------

local function alive(): { Player }
	return Game.Survivors.alivePlayers()
end

local function notify(player: Player?, text: string, color: Color3?)
	Game.Nights.notify(player, text, color)
end

local function sfx(name: string, where: Vector3 | BasePart, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, where, props)
end

-- A child's voice from somewhere (client: text-to-speech from a point in the world).
local function whisper(text: string, where: Vector3, volume: number?)
	Net.Event:FireAllClients("N1Whisper", text, where, volume or 0.8)
end

local function shuffle<T>(list: { T }, rng: Random): { T }
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

local function biggestPart(model: Instance): BasePart?
	if model:IsA("BasePart") then
		return model
	end
	local best, size = nil, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > size then
				best, size = d, v
			end
		end
	end
	return best
end

local function inBoilerRoom(p: Vector3): boolean
	return p.X < -80 and p.X > -120 and p.Z < -8 and p.Z > -72
end

local function inPrincipalOffice(p: Vector3): boolean
	return p.X > 8 and p.X < 48 and p.Z < -46 and p.Z > -72
end

local function inRestroom(p: Vector3): boolean
	return p.X > -80 and p.X < -48 and p.Z > -72 and p.Z < -8 and p.Y < 14
end

-- The school's open (someone's been in): the woods are where you go BACK to now.
local function schoolStage(): boolean
	local stage = Game.Objectives.stage
	return stage == "FindPhone" or stage == "Fuses" or stage == "Generator" or stage == "Phone" or stage == "Survive"
end

-- Kids -------------------------------------------------------------------------------------------

local function kids(id: string, cf: CFrame, n: number, spread: number?): { Model }
	n = math.min(n, MAX_KIDS - kidsSpawned)
	if n <= 0 then
		return {}
	end
	local spawned = Classmates.spawn(id, cf, n, spread)
	kidsSpawned += #spawned
	return spawned
end

-- Kids out with a scream: it rides the first one's body and stops dead with it (Minions.scream).
-- None could come (too many out already): only the scream.
local function screaming(list: { Model }, at: Vector3, props: { [string]: any })
	if list[1] then
		Game.Minions.scream(list, props)
	else
		sfx("N1KidAlert", at, props)
	end
end

local function fire(name: string): boolean
	if events[name] then
		return false
	end
	events[name] = true
	return true
end

local function spot(name: string): CFrame?
	return Game.Map.Woods.Spots[name]
end

-- The playground's middle swing (Map/Landmarks tags all three "N1Swing"; this one's "Swing").
local function mainSwing(): Model?
	local first: Model? = nil
	for _, m in CollectionService:GetTagged("N1Swing") do
		if m:IsA("Model") then
			if m.Name == "Swing" then
				return m
			end
			first = first or m
		end
	end
	return first
end

-- Every swing rocking by itself (`on`), or still; `halted`: stopped dead, not swinging down.
local function setSwings(on: boolean, halted: boolean)
	for _, swing in CollectionService:GetTagged("N1Swing") do
		swing:SetAttribute("Rocking", on)
		swing:SetAttribute("Halted", halted)
	end
end

local EVENTS = {}

function EVENTS.Playground()
	local nest, play = spot("PlaygroundNest"), spot("Playground")
	if not nest or not play then
		return
	end
	-- The swings that have rocked on their own all night stop dead (client: Halted), and there's
	-- nothing for a moment. Somebody counts. Then they climb out of the sand, screaming, and come
	-- for you; the merry-go-round starts to turn behind them.
	setSwings(false, true)
	local myToken = token
	task.delay(1.1, function()
		if myToken == token then
			whisper("Ready or not...", nest.Position, 1)
		end
	end)
	task.delay(2.9, function()
		if myToken ~= token then
			return
		end
		screaming(
			kids("Playground", nest, Classmates.count(2, 0.5), 6),
			nest.Position,
			{ Volume = 0.9, PlaybackSpeed = 0.8 }
		)
		for _, spin in CollectionService:GetTagged("N1Spin") do
			spin:SetAttribute("Spinning", true)
		end
	end)
end

function EVENTS.Shrine()
	local nest = spot("ShrineNest")
	if not nest then
		return
	end
	whisper("You came home.", nest.Position, 1)
	local myToken = token
	task.delay(1.6, function()
		if myToken == token then
			screaming(
				kids("Shrine", nest * CFrame.new(0, 0, 4), Classmates.count(2, 0.5), 7),
				nest.Position,
				{ Volume = 1, PlaybackSpeed = 0.7 }
			)
		end
	end)
end

function EVENTS.Well()
	local mouth = spot("WellMouth")
	if not mouth then
		return
	end
	whisper("Is somebody up there?", mouth.Position - Vector3.new(0, 3, 0), 1)
	local myToken = token
	task.delay(2.6, function()
		if myToken ~= token then
			return
		end
		-- It hauls itself over the rim, on the side facing the closest of you.
		local best, bestD = nil, math.huge
		for _, p in alive() do
			local r = Game.Survivors.root(p)
			if r and (r.Position - mouth.Position).Magnitude < bestD then
				best, bestD = r, (r.Position - mouth.Position).Magnitude
			end
		end
		local dir = if best then (best.Position - mouth.Position) * Vector3.new(1, 0, 1) else Vector3.new(0, 0, 1)
		dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, 1)
		screaming(
			kids("Well", CFrame.new(mouth.Position + dir * 3.6), 1, 0.5),
			mouth.Position,
			{ Volume = 1, PlaybackSpeed = 0.84 }
		)
	end)
end

function EVENTS.Cellar()
	local hatch = Game.Map.Woods.Hatch
	if hatch and hatch.cellar then
		-- Crouched in the corner across from the ladder (spawned from below the floor so the
		-- drop ray finds the pit floor, not the ladder or the boards).
		local corner = CFrame.new(hatch.cellar.Position) * hatch.hinge.Rotation * CFrame.new(1.4, -2.6, -1.2)
		kids("Cellar", corner, 1, 0.1)
	end
end

function EVENTS.Lair()
	kids("Lair", CFrame.new(lair.at + Vector3.new(0, -4, 6)), Classmates.count(2, 0.34), 7)
end

function EVENTS.Boiler()
	kids("Boiler", CFrame.new(-96, 0.6, -30), Classmates.count(1, 0.5), 4)
end

function EVENTS.Phone()
	kids("Phone", CFrame.new(28, 0.6, -2), Classmates.count(1, 0.5), 6)
end

-- Rats (Enemies.luau): a pack in each of the school's dark corners, out once a round each.
local function ratCount(base: number): number
	local n = Classmates.count(base, 0.5)
	local mode = diff and diff.Mode
	if mode == "Hard" then
		n += 1
	elseif mode == "Easy" then
		n -= 1
	end
	return math.max(2, n)
end

-- A scrabble of claws first, then they come.
local function rats(id: string, at: Vector3, base: number, spread: number, delay: number)
	sfx("N1RatSkitter", at + Vector3.new(0, 1, 0), { Volume = 0.8 })
	local myToken = token
	task.delay(delay, function()
		if myToken == token then
			sfx("N1RatAlert", at + Vector3.new(0, 1, 0), { Volume = 0.6 })
			Enemies.rats(id, at, ratCount(base), spread)
		end
	end)
end

function EVENTS.RatsShed()
	-- The maintenance shed's been padlocked since '87. Something's been living in it.
	local shed = Game.Map.Woods.JanitorShed
	if shed and shed.Center then
		rats("RatsShed", shed.Center + Vector3.new(-2.5, 0, 0.5), 3, 2.5, 0.6)
	end
end

function EVENTS.RatsKitchen()
	-- Out of the kitchen cupboards behind the serving counter.
	rats("RatsKitchen", Vector3.new(86, 0.6, -62.5), 2, 6, 0.4)
end

function EVENTS.RatsRestroom()
	-- Under the stall doors.
	rats("RatsRestroom", Vector3.new(-66, 0.6, -60.5), 3, 5, 1.6)
end

function EVENTS.RatsBoiler()
	-- The generator's racket shakes them out from behind the boiler.
	rats("RatsBoiler", Vector3.new(-101, 0.6, -59), 3, 3, 0.8)
end

-- The tall thing in the halls: out when the lights come back on.
function EVENTS.HallCreep(): boolean?
	local at, toward = Enemies.hallSpot()
	if not at or not Enemies.spawnAt("HallCreep", Enemies.HALL, at, toward) then
		return false
	end
	sfx("N1CreepHiss", at + Vector3.new(0, 6, 0), { Volume = 0.9, PlaybackSpeed = 0.75 })
	notify(
		nil,
		"The lights stutter on... and in the main hall, something very tall starts to move.",
		Color3.fromRGB(255, 130, 120)
	)
	return nil
end

-- (Three or more of you: a second one, when the call goes out.)
function EVENTS.HallCreep2(): boolean?
	local at, toward = Enemies.hallSpot()
	if not at or not Enemies.spawnAt("HallCreep2", Enemies.HALL, at, toward) then
		return false
	end
	sfx("N1CreepHiss", at + Vector3.new(0, 6, 0), { Volume = 0.9, PlaybackSpeed = 0.7 })
	return nil
end

local function someoneAt(): Vector3?
	for _, p in alive() do
		local r = Game.Survivors.root(p)
		if r then
			return r.Position
		end
	end
	return nil
end

-- The woods creep at the creek: on the trail across the footbridge from whoever's coming.
function EVENTS.ForestCreek(from: Vector3?): boolean?
	local bridge = spot("Bridge")
	local who = from or someoneAt()
	if not bridge or not who then
		return false
	end
	local at = Enemies.creekSpot(bridge.Position, who)
	if not at or not Enemies.spawnAt("ForestCreek", Enemies.FOREST, at, bridge.Position) then
		return false
	end
	sfx("TwigSnap", at + Vector3.new(0, 2, 0), { Volume = 0.7, PlaybackSpeed = 0.8 })
	return nil
end

-- The other one: in the clearing of the first landmark someone heads back out to, once the
-- school's open (the far side of it from them).
function EVENTS.ForestReturn(name: string?, from: Vector3?): boolean?
	local woods = Game.Map.Woods
	local who = from or someoneAt()
	if not who then
		return false
	end
	if not name then
		local best = math.huge
		for _, id in RETURN_LANDMARKS do
			local base = woods.Landmarks[id]
			if base and (base.Position - who).Magnitude < best then
				name, best = id, (base.Position - who).Magnitude
			end
		end
	end
	local base = name and woods.Landmarks[name]
	if not base then
		return false
	end
	local info = woods.LandmarkInfo and woods.LandmarkInfo[name]
	local at = Enemies.landmarkSpot(base, if info then info[4] else 20, who)
	if not at or not Enemies.spawnAt("ForestReturn", Enemies.FOREST, at, who) then
		return false
	end
	sfx("TwigSnap", at + Vector3.new(0, 2, 0), { Volume = 0.7, PlaybackSpeed = 0.75 })
	return nil
end

-- The grinners' dens, in the trees off the trails (Enemies.dens): there from the start, more of
-- them on harder modes and with more of you.
local DENS = { Easy = 2, Medium = 3, Hard = 4 }
local MAX_DENS = 6

-- The cave creeps (Creeps.groups): small groups all through the trees, from the start.
function EVENTS.Creeps(): boolean?
	if Creeps.groups(diff and diff.Mode, #Game.Nights.participants()) == 0 then
		return false
	end
	return nil
end

function EVENTS.Dens(): boolean?
	local extra = math.floor(math.max(0, #Game.Nights.participants() - 1) * 0.67)
	local n = math.min(MAX_DENS, (DENS[diff and diff.Mode or "Medium"] or DENS.Medium) + extra)
	if Enemies.dens(n) == 0 then
		return false
	end
	return nil
end

-- Hide and seek. Somebody out in the dark counts to twenty... and then the things in the trees
-- come looking (Enemies.setStalking: the grinners trail you). It's heard by the graveyard, or a
-- while after the gate notice sends you out after the bolt cutters, or (if neither) once the
-- school's open, by whoever is next out in the woods.
local COUNT_LINE = "...seventeen... eighteen... nineteen... twenty."
local COUNT_TIME = 6 -- (about how long the slow child's voice takes over it)
local COUNT_AFTER = { 25, 45 } -- seconds after the gate notice is read
local countAt: number? = nil

local function outInWoods(pos: Vector3): boolean
	local yard = Game.Map.Woods.Yard
	return not (
		yard
		and pos.X > yard.minX - 40
		and pos.X < yard.maxX + 40
		and pos.Z > yard.minZ - 40
		and pos.Z < yard.maxZ + 40
	)
end

function EVENTS.Counting(from: Vector3?, atGraves: boolean?): boolean?
	local who = from
	if not who then
		for _, p in alive() do
			local r = Game.Survivors.root(p)
			if r and outInWoods(r.Position) then
				who = r.Position
				break
			end
		end
	end
	if not who then
		return false -- (nobody out there to hear it yet)
	end
	local woods = Game.Map.Woods
	local grave = woods.Landmarks and woods.Landmarks.Graveyard
	local at: Vector3
	if atGraves and grave then
		-- Out in the dark past the graves. Nobody's there.
		local g = grave.Position
		local away = (g - who) * Vector3.new(1, 0, 1)
		away = if away.Magnitude > 1 then away.Unit else Vector3.new(0, 0, 1)
		at = g + away * 30 + Vector3.new(0, 2, 0)
	else
		-- Deeper into the woods than you are, off to one side.
		local yard = woods.Yard
		local centre = if yard
			then Vector3.new((yard.minX + yard.maxX) / 2, who.Y, (yard.minZ + yard.maxZ) / 2)
			else Vector3.new(0, who.Y, 0)
		local out = (who - centre) * Vector3.new(1, 0, 1)
		out = if out.Magnitude > 1 then out.Unit else Vector3.new(0, 0, 1)
		local turn = CFrame.Angles(0, (math.random() - 0.5) * math.rad(110), 0)
		at = who + turn:VectorToWorldSpace(out) * 48 + Vector3.new(0, 3, 0)
	end
	whisper(COUNT_LINE, at, 1)
	local myToken = token
	task.delay(COUNT_TIME, function()
		if myToken == token then
			Enemies.setStalking(true)
			-- A long way off, something gets up.
			sfx("TwigSnap", at, { Volume = 0.6, PlaybackSpeed = 0.75 })
		end
	end)
	return nil
end

-- (An event that returns false found nowhere to happen: it can try again in a few seconds.)
local function event(name: string, ...: any)
	if (retryAt[name] or 0) > os.clock() then
		return
	end
	if fire(name) and EVENTS[name] then
		local ok, res = pcall(EVENTS[name], ...)
		if not ok then
			warn("[Night1] event", name, "failed:", res)
		elseif res == false then
			events[name] = nil
			retryAt[name] = os.clock() + 4
		end
	end
end

-- Cutscenes ---------------------------------------------------------------------------------------

local camParams = RaycastParams.new()
camParams.FilterType = Enum.RaycastFilterType.Exclude
camParams.IgnoreWater = true

-- A camera spot `dist` from `focus` along `dir`, pulled in so it never ends up inside a wall.
local function safeCam(focus: Vector3, dir: Vector3, dist: number): Vector3
	local filter: { Instance } = Game.Monster.models()
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(filter, p.Character)
		end
	end
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(filter, minions)
	end
	camParams.FilterDescendantsInstances = filter
	local hit = workspace:Raycast(focus, dir.Unit * dist, camParams)
	local d = if hit then math.max(1.5, (hit.Position - focus).Magnitude - 1.2) else dist
	return focus + dir.Unit * d
end

-- A temporary cold light so a shot reads at night (moonlight through a gap, a car's lamp...).
local function cutLight(
	from: Vector3,
	at: Vector3,
	seconds: number,
	brightness: number?,
	range: number?,
	angle: number?
)
	local part = Instance.new("Part")
	part.Name = "N1CutLight"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = CFrame.lookAt(from, at)
	part:SetAttribute("Floating", true)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Color = Color3.fromRGB(165, 182, 215)
	light.Brightness = brightness or 1.5
	light.Range = math.min(60, range or (from - at).Magnitude + 12)
	light.Angle = angle or 45
	light.Shadows = true
	light.Parent = part
	part.Parent = workspace
	CollectionService:AddTag(part, Game.Nights.CUTSCENE_ONLY) -- (a skipped opening clears it)
	task.delay(seconds, function()
		part:Destroy()
	end)
end

-- The opening's words: a few ways to say each beat, so no two rounds open quite the same.
local OPENING = {
	date = {
		"June 12, just after eleven. A shortcut through Willow Creek.",
		"June 12, near midnight. The old road through Willow Creek.",
		"June 12, 11:40. The back road through Willow Creek. It's quicker.",
	},
	swerve = {
		"You only looked down at the map for a second.",
		"A deer, maybe. You swerved before you could think.",
		"The road bent sooner than the map said it would.",
	},
	stall = {
		"The engine coughed once, and quit.",
		"The engine ran on for a second, then gave up.",
		"The tick of hot metal. Steam. Then nothing at all.",
	},
	tyre = {
		"Air hisses out of the front tire, slow and steady.",
		"The front left hit a root. You can hear it going flat.",
	},
	belt = {
		"Smoke curls from the hood. Something in there snapped.",
		"Under the hood, something rubber flaps and smokes.",
	},
	battery = {
		"The hazards blink twice... then everything dies.",
		"Then every light on the car flickers, and goes out.",
	},
	fuel = {
		"Something's dripping under the car. Gasoline.",
		"A rock punched the tank. Gas soaks into the dirt.",
	},
	school = {
		"Through the trees, a roof. Willow Creek Elementary. Closed since 1987.",
		"Above the trees, a bell tower. Willow Creek Elementary. Empty since 1987.",
		"A school out here: Willow Creek Elementary. Nobody's used it in years.",
	},
	phone = {
		"No signal. Your phone says so twice.",
		"One bar. Then none. Nobody knows you came this way.",
		"No signal. Just the time: 11:52.",
	},
}

-- The opening, built from what this round's crash actually broke: you see (and hear) each fault
-- for a moment before anyone knows what it means. The words and the angles change too.
local function openingShots(): { any }
	local rng = Random.new()
	local function say(key: string): string
		local list = OPENING[key]
		return list[rng:NextInteger(1, #list)]
	end
	local woods = Game.Map.Woods
	local crash = woods.Landmarks.Crash or CFrame.new(-194, 2, -320)
	local info = woods.Car
	local carCF = if info then info.Root.CFrame else crash
	local car = carCF.Position + Vector3.new(0, 1.6, 0)
	local function at(x: number, y: number, z: number): Vector3
		return carCF:PointToWorldSpace(Vector3.new(x, y, z))
	end
	local school = Vector3.new(0, 15, -72)
	local powered = Car.powered()
	local side = if rng:NextNumber() < 0.5 then 1 else -1
	local shots = {}
	local t = 0
	local function add(shot: { [string]: any })
		table.insert(shots, shot)
		t += shot.time
	end

	-- Black: the skid, then the tree.
	local overhead = CFrame.lookAt(at(16 * side, 30, 30), car)
	add({ black = true, from = overhead, time = 3.6, sound = "N1Skid", volume = 0.9, text = say("date") })
	add({ black = true, from = overhead, time = 2.4, sound = "N1Crash", volume = 1.1 })
	add({
		fadeIn = true,
		from = overhead,
		to = CFrame.lookAt(at(10 * side, 15, 19), car),
		time = 6,
		text = say("swerve"),
	})
	add({
		from = CFrame.lookAt(at(6 * side, 3.4, -17), at(0, 3, -9)),
		to = CFrame.lookAt(at(4 * side, 2.8, -14), at(0, 3, -9)),
		time = 4.5,
		sound = "N1CarCrank",
		volume = 0.45,
		text = say("stall"),
	})

	-- What broke, in a random order (only what did).
	local beats = {}
	if Car.needs("tyre") then
		table.insert(beats, function()
			local wheel = at(-4.2, 1.1, -6.5)
			add({
				from = CFrame.lookAt(at(-10, 1.5, -12.5), wheel),
				to = CFrame.lookAt(at(-8.6, 1.3, -10.8), wheel),
				time = 4.5,
				sound = "N1Steam",
				volume = 0.3,
				pitch = 1.6,
				text = say("tyre"),
			})
		end)
	end
	if Car.needs("belt") then
		table.insert(beats, function()
			local bonnet = at(0, 4, -8)
			add({
				from = CFrame.lookAt(at(5.5 * side, 6.8, -15.5), bonnet),
				to = CFrame.lookAt(at(4.2 * side, 6.2, -13.8), bonnet),
				time = 4.5,
				sound = "N1Steam",
				volume = 0.45,
				pitch = 0.8,
				text = say("belt"),
			})
		end)
	end
	if Car.needs("battery") then
		table.insert(beats, function()
			-- (Car.lightsOut keeps the hazards going until 2.4 s into this shot, then kills them.)
			Car.lightsOut(t + 2.4)
			add({
				from = CFrame.lookAt(at(-9 * side, 4.2, 16), at(0, 2.6, 0)),
				to = CFrame.lookAt(at(-8 * side, 3.9, 14), at(0, 2.6, 0)),
				time = 5,
				sound = "N1Hazard",
				volume = 0.5,
				soundFor = 2.5, -- (the relay stops when the lights die)
				text = say("battery"),
			})
		end)
	end
	if Car.needs("fuel") then
		table.insert(beats, function()
			local tank = at(-1.6, 0.4, 6.6)
			add({
				from = CFrame.lookAt(at(-6.5, 1.2, 14), tank),
				to = CFrame.lookAt(at(-5.6, 1, 12.4), tank),
				time = 4.5,
				sound = "N1Drip",
				volume = 0.7,
				cues = {
					{ at = 1.1, sound = "N1Drip", volume = 0.6, pitch = 0.94 },
					{ at = 1.9, sound = "N1Drip", volume = 0.65, pitch = 1.05 },
					{ at = 2.9, sound = "N1Drip", volume = 0.6 },
					{ at = 3.6, sound = "N1Drip", volume = 0.55, pitch = 0.9 },
				},
				text = say("fuel"),
			})
		end)
	end
	for _, beat in shuffle(beats, rng) do
		beat()
	end

	-- (No omen: no breathing in the trees, no swing moving on its own. The night starts ordinary
	-- and catches you off guard later; the opening never hints at what's out there.)
	-- (From the trees short of the gate: the clock tower and the sign, in the moon. High enough
	-- to look over the yard wall, the gate pillars and the road sign: below y 21 they cut in.)
	local schoolFrom = Vector3.new(12 + rng:NextNumber() * 10, 21 + rng:NextNumber() * 1.5, -177)
	add({
		from = CFrame.lookAt(schoolFrom, school),
		to = CFrame.lookAt(schoolFrom:Lerp(school, 0.09), school),
		time = 6.5,
		fov = 46,
		toFov = 40,
		text = say("school"),
	})
	add({
		from = CFrame.lookAt(at(1, 5.1, 3.6), at(-0.6, 3.9, -9)),
		to = CFrame.lookAt(at(1, 5, 3.1), at(-0.8, 3.7, -9)),
		time = 5.5,
		text = say("phone")
			.. (if powered then " The radio plays on, like nothing happened." else "")
			.. " Try the engine.",
		fadeOut = true,
	})

	-- The moon finds the school's face for a moment; a car that still has power, a little glow.
	cutLight(Vector3.new(-6, 34, -112), Vector3.new(0, 8, -72), t, 4.5, 60, 70)
	if powered then
		cutLight(car + Vector3.new(0, 7, 0), car, 30, 0.9, 18, 80)
	end
	return shots
end

local function revealShots(): { any }
	local m = Game.Monster.model()
	local head = m and m:FindFirstChild("Head") :: BasePart?
	if not m or not head then
		return {}
	end
	local cf = m:GetPivot()
	local h = head.Position
	local fwd = cf.LookVector * Vector3.new(1, 0, 1)
	fwd = if fwd.Magnitude > 0.1 then fwd.Unit else Vector3.new(0, 0, 1)
	local right = fwd:Cross(Vector3.yAxis)
	local wide = safeCam(h, fwd * 15 - right * 9 - Vector3.new(0, 1, 0), 20)
	local near = safeCam(h, fwd * 10 + Vector3.new(0, -1.2, 0), 11)
	-- The close-up slides in along the (clear) line from the mid shot.
	local close = near:Lerp(h, 0.5)
	-- Moonlight through the roof, then something closer and colder on the face.
	cutLight(safeCam(h, fwd * 6 - right * 4 + Vector3.new(0, 9, 0), 11), h, 10, 4, 26, 55)
	cutLight(safeCam(h, fwd * 4 + Vector3.new(0, -1.5, 0), 4.5), h, 10, 1.5, 10, 70)
	return {
		{
			from = CFrame.lookAt(wide, h),
			to = CFrame.lookAt(wide:Lerp(near, 0.3), h),
			time = 3.2,
			fadeIn = true,
			focus = head,
			sound = "CutsceneBoom",
			volume = 0.6,
			text = "Something in the dark has heard you.",
		},
		{
			from = CFrame.lookAt(near, h),
			to = CFrame.lookAt(near:Lerp(close, 0.45), h),
			time = 3.4,
			focus = head,
			sound = "MonsterGrowl",
			volume = 0.8,
			shake = 0.004,
			text = "There you are...",
		},
		{
			from = CFrame.lookAt(close, h),
			to = CFrame.lookAt(close:Lerp(h, 0.12), h),
			time = 2.4,
			focus = head,
			fov = 50,
			toFov = 38,
			shake = 0.012,
			text = "NOBODY LEAVES THIS SCHOOL.",
			fadeOut = true,
		},
	}
end

local function phoneShots(caller: Player): { any }
	local phone = Game.Map.School.Phone
	local r = Game.Survivors.root(caller)
	local p = phone.Position
	local shots = {}
	if r then
		local head = r.Position + Vector3.new(0, 1.6, 0)
		local back = safeCam(head, (r.Position - p) * Vector3.new(1, 0, 1) + Vector3.new(0, 2.2, 0), 4)
		table.insert(shots, {
			from = CFrame.lookAt(back, p),
			to = CFrame.lookAt(back:Lerp(p, 0.2), p),
			time = 2.6,
			fadeIn = true,
			text = "911, what's your emergency?",
		})
		local front = safeCam(head, r.CFrame.LookVector * Vector3.new(1, 0, 1) + Vector3.new(0, 0.3, 0), 5)
		table.insert(shots, {
			from = CFrame.lookAt(front, head),
			to = CFrame.lookAt(front:Lerp(head, 0.15), head),
			time = 2.6,
			text = "We're trapped in Willow Creek Elementary! Something's in here!",
		})
	end
	table.insert(shots, {
		from = CFrame.lookAt(Vector3.new(40, 7, -2), Vector3.new(-60, 4, 0)),
		to = CFrame.lookAt(Vector3.new(34, 6.5, -1), Vector3.new(-60, 4, 0)),
		time = 2.6,
		fadeIn = r == nil,
		text = "Stay calm. A rescue van is coming. Hide. Stay quiet.",
	})
	local m = Game.Monster.model()
	local head = m and m:FindFirstChild("Head") :: BasePart?
	if m and head then
		local h = head.Position
		local fwd = m:GetPivot().LookVector * Vector3.new(1, 0, 1)
		fwd = if fwd.Magnitude > 0.1 then fwd.Unit else Vector3.new(0, 0, 1)
		local mid = safeCam(h, fwd * 9 + Vector3.new(0, -1, 0), 9)
		local close = mid:Lerp(h, 0.45)
		cutLight(safeCam(h, fwd * 5 + Vector3.new(0, 6, 0), 8), h, 13, 3, 20, 55)
		table.insert(shots, {
			from = CFrame.lookAt(mid, h),
			to = CFrame.lookAt(mid:Lerp(close, 0.4), h),
			time = 2.6,
			focus = head,
			text = "...Hello? Who's that breathing on the line?",
		})
		table.insert(shots, {
			from = CFrame.lookAt(close, h),
			time = 1.8,
			focus = head,
			fov = 45,
			shake = 0.012,
			text = "NOBODY IS COMING FOR YOU.",
			fadeOut = true,
		})
	end
	return shots
end

local function rescueShots(van: Model): { any }
	local woods = Game.Map.Woods
	local body = van.PrimaryPart
	local stop = woods.RescueStop + Vector3.new(14, 2, 0)
	local gate = woods.Gate.Position
	return {
		{
			from = CFrame.lookAt(stop + Vector3.new(-26, 3.5, 7), stop + Vector3.new(200, 4, 0)),
			to = CFrame.lookAt(stop + Vector3.new(-24, 3.2, 6), stop + Vector3.new(60, 3, 0)),
			time = 3.6,
			focus = body,
			fadeIn = true,
			text = "Headlights. Through the trees.",
		},
		{
			from = CFrame.lookAt(gate + Vector3.new(-6, 7, 22), stop),
			to = CFrame.lookAt(gate + Vector3.new(-4, 6, 14), stop),
			time = 3.4,
			focus = body,
			text = "The van is at the gate. RUN.",
		},
	}
end

local function cutscene(shots: { any }, wait: boolean?, skippable: boolean?): number
	-- Never over the results card (a round can end while an objective is mid-flow).
	if #shots == 0 or gs:GetAttribute("Phase") ~= "Playing" then
		return 0
	end
	return Game.Nights.cutscene(shots, { wait = wait, skippable = skippable })
end

-- Wiring (once at boot) ----------------------------------------------------------------------

local function addContainer(part: BasePart, opts: { [string]: any }): any
	opts.group = GROUP
	return Game.Search.container(part, opts)
end

-- Props stacked or packed together (boxes piled up) are one container: with a prompt each, the
-- next box's identical "Search" pops up where the last one was, as if the search never took.
local function crowded(part: BasePart, label: string): boolean
	for _, c in Game.Search.containers(GROUP) do
		if c.label == label and (c.part.Position - part.Position).Magnitude < 4 then
			return true
		end
	end
	return false
end

local function wireWoods()
	local woods = Game.Map.Woods
	for _, e in woods.Containers or {} do
		-- (The crashed car's glovebox: only from a seat in the car. Its spot is in the car model.)
		local car = if e.fixed == "glovebox" then e.part.Parent else nil
		local c = addContainer(e.part, {
			label = e.label,
			time = e.time,
			lid = e.lid,
			lidOpen = e.lidOpen,
			sound = e.sound,
			reach = e.reach,
			noise = 10,
			canSearch = if car
				then function(p: Player): boolean
					local ch = p.Character
					local h = ch and ch:FindFirstChildOfClass("Humanoid")
					local seat = h and h.SeatPart
					return seat ~= nil and seat:IsDescendantOf(car)
				end
				else nil,
		})
		c.landmark = e.landmark
		if e.landmark == "JanitorShed" then
			table.insert(behind.Shed, c.prompt) -- behind a padlocked door
		end
		if e.fixed then
			fixed[e.fixed] = c
		else
			if e.label == "Lunchbox" then
				lunchbox = c
			elseif e.label == "Toy box" then
				-- Opening the shrine's toy box wakes whoever it belonged to.
				c.prompt.Triggered:Connect(function()
					event("Shrine")
				end)
			end
			local list = byLandmark[e.landmark] or {}
			byLandmark[e.landmark] = list
			table.insert(list, c)
			table.insert(woodsAll, c)
		end
	end
	-- Hiding places behind a locked door (the shed's cabinet) wait for it too.
	for _, h in woods.HideSpots or {} do
		if h.Behind and behind[h.Behind] then
			table.insert(behind[h.Behind], h.Prompt)
		end
	end
	-- Creator Store bags, boxes and coolers (Map/Props', and the camps' from Map/Camps: coolers and
	-- packs you couldn't open used to sit at every camp). One inside a landmark's clearing joins
	-- that landmark's containers; the rest (trail junk, the camps) are loot for whoever passes. (Only
	-- the clearing: a crate 40 studs off in the trees isn't "at the campsite", and nothing the night
	-- hides at a place should end up out there.)
	local info = woods.LandmarkInfo or {}
	local sources: { Instance } = {}
	local props = woods.Model:FindFirstChild("CreatorProps")
	for _, m in if props then props:GetChildren() else {} do
		table.insert(sources, m)
	end
	local camps = woods.Model:FindFirstChild("Camps")
	for _, camp in if camps then camps:GetChildren() else {} do
		for _, m in camp:GetChildren() do
			table.insert(sources, m)
		end
	end
	for _, m in sources do
		local label = WOODS_PROPS[m.Name]
		if not label or not m:IsA("Model") or m:FindFirstChildWhichIsA("ProximityPrompt", true) then
			continue
		end
		local part = biggestPart(m)
		if not part or crowded(part, label) then
			continue
		end
		local p = part.Position
		local nearest, nd = "Trail", math.huge
		for name, base in woods.Landmarks or {} do
			local lm = info[name]
			local r = (if lm then lm[4] else 26) + 4
			local d = (Vector3.new(base.Position.X, 0, base.Position.Z) - Vector3.new(p.X, 0, p.Z)).Magnitude
			if d < r and d < nd then
				nearest, nd = name, d
			end
		end
		local c = addContainer(part, { label = label, time = 1.3, noise = 10 })
		c.landmark = nearest
		local list = byLandmark[nearest] or {}
		byLandmark[nearest] = list
		table.insert(list, c)
		table.insert(woodsAll, c)
	end
end

-- A small padlock through the hasp under a locker's handle (Map/School `locker`: the door faces
-- the body's -Z, the handle sits 0.42 in from its right edge): this one doesn't open.
local function padlock(body: BasePart)
	local half = body.Size / 2
	local at = body.CFrame * CFrame.new(half.X - 0.42, -0.42, -half.Z - 0.09)
	local function piece(name: string, size: Vector3, cf: CFrame, color: Color3)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.Metal
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = body.Parent
	end
	piece("Padlock", Vector3.new(0.3, 0.34, 0.12), at, Color3.fromRGB(70, 66, 58))
	piece("Shackle", Vector3.new(0.18, 0.2, 0.05), at * CFrame.new(0, 0.26, 0), Color3.fromRGB(128, 126, 118))
end

local function wireSchool()
	local school = Game.Map.School
	for _, s in school.Searchables or {} do
		local sound = if s.label == "Vending machine" or s.label == "Filing cabinet" then "Locker" else nil
		local c = addContainer(s.part, { label = s.label, time = s.time, sound = sound, noise = 12 })
		c.room = s.room
		if s.locked then
			table.insert(behind[s.locked], c.prompt) -- behind a locked door
		end
		if s.label == "Kitchen cupboards" then
			-- Nobody's opened these since 1987. Something's been living in them.
			c.prompt.Triggered:Connect(function(player)
				if Game.Survivors.isAlive(player) and not events.RatsKitchen then
					event("RatsKitchen")
				end
			end)
		end
		if s.label == "Principal's desk" then
			principalDesk = c
		elseif s.locked then
			table.insert(lockedIn[s.locked], c)
		else
			table.insert(schoolAll, c)
			if s.teacher then
				table.insert(teacherDesks, c)
			end
		end
	end
	-- Some of the plain corridor lockers (not the hiding ones, not side by side).
	local hides = {}
	for _, info in school.Lockers or {} do
		if info.Inside then
			table.insert(hides, info.Inside.Position)
		end
	end
	local ok = {}
	for _, body in school.PlainLockers or {} do
		local far = true
		for _, h in hides do
			if (h - body.Position).Magnitude < 5 then
				far = false
				break
			end
		end
		if far then
			table.insert(ok, body)
		end
	end
	table.sort(ok, function(a, b)
		if math.abs(a.Position.Z - b.Position.Z) > 1 then
			return a.Position.Z < b.Position.Z
		end
		return a.Position.X < b.Position.X
	end)
	-- Every third one opens (never two side by side: the next one's "Search" would pop up where
	-- the last one's was). The rest are padlocked, so a locker you can't open looks it.
	local open: { [BasePart]: boolean } = {}
	for i = 1, #ok, 3 do
		local c = addContainer(ok[i], { label = "Locker", time = 1.2, sound = "Locker", noise = 16 })
		table.insert(schoolAll, c)
		open[ok[i]] = true
	end
	for _, body in school.PlainLockers or {} do
		if not open[body] then
			padlock(body)
		end
	end
	-- Creator Store boxes, bags and bins.
	local props = school.Model:FindFirstChild("CreatorProps")
	for _, m in if props then props:GetChildren() else {} do
		local label = SCHOOL_PROPS[m.Name]
		if not label or m:FindFirstChildWhichIsA("ProximityPrompt", true) then
			continue
		end
		local part = biggestPart(m)
		if not part or crowded(part, label) then
			continue
		end
		local c = addContainer(part, { label = label, time = 1.2, noise = 12 })
		local p = part.Position
		if inBoilerRoom(p) then
			table.insert(behind.Boiler, c.prompt)
		elseif inPrincipalOffice(p) then
			table.insert(behind.Principal, c.prompt)
		end
		if inBoilerRoom(p) then
			table.insert(lockedIn.Boiler, c)
		elseif inPrincipalOffice(p) then
			table.insert(lockedIn.Principal, c)
		else
			table.insert(schoolAll, c)
		end
	end
end

local function restorePatrol(room: string)
	for _, p in roomPatrol[room] do
		if not table.find(patrol, p) then
			table.insert(patrol, p)
		end
	end
end

local function reach(room: string, on: boolean)
	for _, p in behind[room] do
		-- Searched containers stay off (Search disabled them).
		local part = p.Parent
		p.Enabled = on and not (part and part:GetAttribute("Searched"))
	end
	Car.gates() -- (the jack's in the shed, the fan belt in the boiler room)
end

local function wireDoors()
	local school = Game.Map.School
	local flags = Game.Objectives.flags
	local boiler = school.Doors and school.Doors.BoilerDoor
	if boiler then
		doorParts.Boiler = boiler.Leaf
		doors.Boiler = Game.Search.door(boiler.Model, boiler.Hinge, {
			group = GROUP,
			key = "Key_Boiler",
			angle = boiler.Angle,
			label = "Boiler room",
			lockedText = "BOILER ROOM. Locked. Its key's in the yard's maintenance shed.",
			onUnlock = function(player: Player)
				flags.boilerOpen = true
				reach("Boiler", true)
				boiler.Modifier.PassThrough = true
				restorePatrol("Boiler")
				notify(nil, player.DisplayName .. " unlocked the BOILER ROOM.", Color3.fromRGB(255, 220, 150))
				Game.Objectives.refresh()
				local myToken = token
				-- Something was already waiting in there.
				task.delay(2.5, function()
					if myToken == token then
						sfx("N1KidAlert", Vector3.new(-100, 4, -40), { Volume = 0.9, PlaybackSpeed = 0.75 })
						event("Boiler")
					end
				end)
			end,
		})
	end
	local office = school.Doors and school.Doors.PrincipalDoor
	if office then
		doorParts.Principal = office.Leaf
		doors.Principal = Game.Search.door(office.Model, office.Hinge, {
			group = GROUP,
			key = "Key_Principal",
			angle = office.Angle,
			label = "Principal's office",
			lockedText = "PRINCIPAL'S OFFICE. Locked. The key's in a staff desk.",
			onUnlock = function(player: Player)
				flags.officeOpen = true
				reach("Principal", true)
				office.Modifier.PassThrough = true
				restorePatrol("Principal")
				notify(nil, player.DisplayName .. " unlocked the PRINCIPAL'S OFFICE.", Color3.fromRGB(255, 220, 150))
				Game.Objectives.refresh()
			end,
		})
	end
	local shed = Game.Map.Woods.JanitorShed
	if shed and shed.Door then
		doorParts.Shed = shed.Door.PrimaryPart
		doors.Shed = Game.Search.door(shed.Door, shed.Hinge, {
			group = GROUP,
			key = "Key_Janitor",
			angle = -95,
			label = "Maintenance shed",
			lockedText = "MAINTENANCE. Padlocked. Groundskeeper Pike had the keys.",
			onUnlock = function(player: Player)
				flags.shedOpen = true
				reach("Shed", true)
				notify(nil, player.DisplayName .. " opened the MAINTENANCE shed.", Color3.fromRGB(255, 220, 150))
				Game.Objectives.refresh()
				-- Padlocked since '87, and something's been nesting in there.
				local myToken = token
				task.delay(1.2, function()
					if myToken == token then
						event("RatsShed")
					end
				end)
			end,
		})
	end
end

local function onNoteRead(player: Player, id: string)
	if id == "gate" then
		if not Game.Objectives.flags.gateNoteRead then
			Game.Objectives.flags.gateNoteRead = true
			Game.Objectives.refresh()
			local places = Game.Objectives.flags.cutterPlaces
			notify(
				nil,
				string.format(
					"%s read the notice: bolt cutters at the %s or the %s.",
					player.DisplayName,
					string.upper(Story.PLACE[places[1]] or places[1]),
					string.upper(Story.PLACE[places[2]] or places[2])
				),
				Color3.fromRGB(150, 220, 255)
			)
		end
	elseif id == "shrine" then
		event("Shrine")
	end
end

local function wireNotes()
	local woods = Game.Map.Woods
	for _, n in woods.Notes or {} do
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Read"
		prompt.ObjectText = Story.title(n.id)
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 7
		prompt.RequiresLineOfSight = false
		if n.landmark == "JanitorShed" then
			table.insert(behind.Shed, prompt)
		end
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.Parent = n.part
		prompt.Triggered:Connect(function(player)
			if not Game.Survivors.isAlive(player) then
				return
			end
			Story.show(player, n.id)
			sfx("N1Paper", n.part.Position, { Volume = 0.45 })
			onNoteRead(player, n.id)
		end)
	end
end

-- The cabin's cellar hatch: two people heave it up in a second; alone it takes a while and
-- makes a racket.
local hatch: any = nil

local function wireHatch()
	local h = Game.Map.Woods.Hatch
	if not h or not h.part then
		return
	end
	local part: BasePart = h.part
	local ring = part.Parent and part.Parent:FindFirstChild("Ring") :: BasePart?
	if ring and (ring.Position - part.Position).Magnitude > 4 then
		ring = nil
	end
	hatch = {
		part = part,
		ring = ring,
		hinge = h.hinge,
		open = false,
		holders = {} :: { [Player]: number },
		-- Lid and ring swing on each client (server/Motion), so they lift as one piece.
		swings = { Game.Motion.hinge(part, h.hinge, Vector3.xAxis) },
	}
	if ring then
		table.insert(hatch.swings, Game.Motion.hinge(ring, h.hinge, Vector3.xAxis))
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Heave open"
	prompt.ObjectText = "Cellar hatch"
	prompt.HoldDuration = diff.HatchSoloTime or 7
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = part
	hatch.prompt = prompt

	local function openHatch(by: Player, team: boolean)
		if hatch.open then
			return
		end
		hatch.open = true
		prompt.Enabled = false
		table.clear(hatch.holders)
		for _, sw in hatch.swings do
			sw.to(math.rad(100), if team then 1.1 else 1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
		sfx("N1HatchCreak", part.Position, { Volume = 1, PlaybackSpeed = if team then 0.85 else 0.7 })
		Game.Noise.emit(part.Position, if team then 20 else 60, "Hatch", by)
		if fixed.cellar then
			fixed.cellar.prompt.Enabled = not fixed.cellar.searched
		end
		if team then
			notify(nil, "Together you heave it up. A ladder goes down into the dark.", Color3.fromRGB(220, 220, 200))
		else
			notify(
				nil,
				by.DisplayName .. " wrenched the cellar hatch up alone. That was LOUD.",
				Color3.fromRGB(255, 200, 120)
			)
		end
		if cellarKid then
			local myToken = token
			task.delay(1.5, function()
				if myToken == token then
					whisper("Shh. Hide and seek.", (hatch.part.Position - Vector3.new(0, 5, 0)), 0.8)
					event("Cellar")
				end
			end)
		end
	end
	hatch.openHatch = openHatch

	local function teamCheck()
		local now = os.clock()
		local list = {}
		for p, t in hatch.holders do
			if Game.Survivors.isAlive(p) then
				table.insert(list, { p, t })
			end
		end
		if #list < 2 then
			return
		end
		local myToken = token
		task.delay(diff.HatchTeamTime or 1.2, function()
			if myToken ~= token or hatch.open then
				return
			end
			local still, by = 0, nil
			for p, t in hatch.holders do
				if Game.Survivors.isAlive(p) and now - t < 30 then
					still += 1
					by = p
				end
			end
			if still >= 2 and by then
				openHatch(by, true)
			end
		end)
	end
	prompt.PromptButtonHoldBegan:Connect(function(player)
		if hatch.open or not Game.Survivors.isAlive(player) then
			return
		end
		hatch.holders[player] = os.clock()
		sfx("N1HatchCreak", part.Position, { Volume = 0.5, PlaybackSpeed = 0.55 })
		local n = 0
		for _ in hatch.holders do
			n += 1
		end
		if n == 1 and #alive() > 1 then
			notify(player, "Heavy. A second pair of hands makes it quick and quiet.", Color3.fromRGB(220, 220, 200))
		end
		teamCheck()
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		hatch.holders[player] = nil
	end)
	prompt.Triggered:Connect(function(player)
		if Game.Survivors.isAlive(player) then
			-- A friend got their hands on it before it gave: that's still a team lift.
			local team = false
			for p in hatch.holders do
				if p ~= player and Game.Survivors.isAlive(p) then
					team = true
				end
			end
			openHatch(player, team)
		end
	end)
end

local function resetHatch()
	if not hatch then
		return
	end
	hatch.open = false
	table.clear(hatch.holders)
	for _, sw in hatch.swings do
		sw.set(0)
	end
	hatch.prompt.Enabled = true
	hatch.prompt.HoldDuration = diff.HatchSoloTime or 7
	if fixed.cellar then
		fixed.cellar.prompt.Enabled = false
	end
end

-- Round loops ---------------------------------------------------------------------------------

local function near(pos: Vector3, cf: CFrame?, r: number): boolean
	return cf ~= nil and (pos - cf.Position).Magnitude < r
end

-- Once per player per place per round: a thought on getting to where a key item might be (the
-- two places the gate notice names, Pike's cabin), so you know what there is worth searching.
local thoughtsHad: { [Player]: { [string]: boolean } } = {}

local function anyoneHas(item: string): boolean
	for _, p in Players:GetPlayers() do
		if Game.Items.has(p, item) then
			return true
		end
	end
	return false
end

local function placeThought(player: Player, place: string, text: string)
	local had = thoughtsHad[player]
	if not had then
		had = {}
		thoughtsHad[player] = had
	end
	if not had[place] then
		had[place] = true
		Net.Event:FireClient(player, "Thought", text)
	end
end

local function cabinThought(): string
	if hatch and hatch.open then
		return "The cellar's open. If Pike kept his keys anywhere, it's down there."
	elseif Game.Objectives.flags.gateNoteRead then
		return "Pike's cabin, what's left of it. There's a hatch in the floor."
	end
	return "A burned-out cabin. There's a hatch in the floor."
end

-- Inside a landmark's clearing (Map/Landmarks' radius for it), give or take.
local function atLandmark(pos: Vector3, id: string, slack: number?): boolean
	local woods = Game.Map.Woods
	local base = woods.Landmarks and woods.Landmarks[id]
	local info = woods.LandmarkInfo and woods.LandmarkInfo[id]
	if not base then
		return false
	end
	local r = (if info then info[4] else 20) + (slack or 0)
	local d = pos - base.Position
	return Vector3.new(d.X, 0, d.Z).Magnitude < r
end

local function keyPlaceThoughts(p: Player, pos: Vector3)
	local flags = Game.Objectives.flags
	local stage = Game.Objectives.stage
	if stage ~= "Woods" and stage ~= "Enter" and stage ~= "Fuses" then
		return
	end
	if stage == "Woods" and flags.gateNoteRead and not anyoneHas("Cutters") then
		for _, place in flags.cutterPlaces or {} do
			local s = CUTTER_SPOTS[place]
			if s and atLandmark(pos, place) then
				placeThought(p, place, s.thought)
			end
		end
	end
	if not flags.shedOpen and not anyoneHas("Key_Janitor") and atLandmark(pos, "Cabin", -6) then
		placeThought(p, "Cabin", cabinThought())
	end
end

-- Where survivors are → events (each once per round).
local function proximityLoop(myToken: number)
	local woods = Game.Map.Woods
	local swing = mainSwing()
	local playground, shrine, well, grave =
		spot("Playground"), spot("Shrine"), spot("WellMouth"), woods.Landmarks and woods.Landmarks.Graveyard
	local swings = if swing then swing:GetPivot() else playground
	local bridge = spot("Bridge")
	local yard = woods.Yard
	while myToken == token do
		for _, p in alive() do
			local r = Game.Survivors.root(p)
			if not r then
				continue
			end
			local pos = r.Position
			-- The swings rock on their own from the start (seen from the trail); come within
			-- SWING_STOP of them, seen or not, and they stop dead and the kids come.
			if not events.Playground and near(pos, swings, SWING_STOP) then
				event("Playground")
			end
			keyPlaceThoughts(p, pos)
			if not events.Shrine and near(pos, shrine, 13) then
				event("Shrine")
			end
			if wellKid and not events.Well and near(pos, well, 9) then
				event("Well")
			end
			if not events.Counting and near(pos, grave, 30) then
				event("Counting", pos, true)
			end
			-- Enemies.luau: the woods creep by the footbridge, the other one waiting for whoever
			-- goes back out into the woods once the school's open, and the rats in the restroom.
			if not events.ForestCreek and near(pos, bridge, 70) then
				event("ForestCreek", pos)
			end
			if
				not events.ForestReturn
				and schoolStage()
				and not (
					yard
					and pos.X > yard.minX - 40
					and pos.X < yard.maxX + 40
					and pos.Z > yard.minZ - 60
					and pos.Z < yard.maxZ + 40
				)
			then
				for _, id in RETURN_LANDMARKS do
					local base = woods.Landmarks and woods.Landmarks[id]
					if base and (pos - base.Position).Magnitude < 95 then
						event("ForestReturn", id, pos)
						break
					end
				end
			end
			if not events.RatsRestroom and inRestroom(pos) then
				event("RatsRestroom")
			end
		end
		-- The grinners' dens (from the start), and the counting: a while into the search for the
		-- bolt cutters, or once the school's open, for whoever's out in the woods.
		if not events.Dens then
			event("Dens")
		end
		if not events.Creeps then
			event("Creeps")
		end
		-- The big one (Night1/Bigfoot): out of the trees a while after the first grinner's down.
		Bigfoot.tick()
		if not events.Counting then
			local stage = Game.Objectives.stage
			local past = stage ~= "Woods" and stage ~= "None"
			if Game.Objectives.flags.gateNoteRead or past then
				countAt = countAt or (os.clock() + COUNT_AFTER[1] + math.random() * (COUNT_AFTER[2] - COUNT_AFTER[1]))
				if past or os.clock() >= (countAt :: number) then
					event("Counting")
				end
			end
		end
		task.wait(0.5)
	end
end

-- The monsters don't knock: a closed door in their way bursts open.
local function doorLoop(myToken: number)
	while myToken == token do
		task.wait(0.25)
		for _, inst in Game.Monster.all() do
			local m = inst.model()
			if not m or inst.state() == "Inactive" then
				continue
			end
			local p = m:GetPivot().Position
			for name, d in doors do
				local part = doorParts[name]
				if part and not d.open and not d.locked and not d.busy and (part.Position - p).Magnitude < 7 then
					d.set(true)
					sfx("N1DoorBang", part.Position, { Volume = 1 })
					Game.Noise.emit(part.Position, 30, "Door", nil)
				end
			end
		end
	end
end

-- Studio playtest helpers (GigglesDebug "night" command): (player, a) -> any
local function dbgExtra()
	local d = Night.debug
	d.giveKeys = function(player: Player)
		for _, k in { "Key_Janitor", "Key_Boiler", "Key_Principal", "Cutters" } do
			Game.Items.give(player, k)
		end
		return "keys + cutters"
	end
	-- "night item <name> [n]": n (default 1) of any carried item ("Snack", "Battery"...).
	d.item = function(player: Player, name: any, n: any)
		Game.Items.give(player, tostring(name or "Snack"), tonumber(n) or 1)
		return name or "Snack"
	end
	d.kids = function(player: Player, n: any)
		local r = Game.Survivors.root(player)
		if not r then
			return 0
		end
		local list = Classmates.spawn("Debug" .. os.clock(), r.CFrame * CFrame.new(0, -2, -14), tonumber(n) or 1, 3)
		return #list
	end
	d.cutscene = function(player: Player, which: any)
		if which == "reveal" then
			return cutscene(revealShots(), false)
		elseif which == "phone" then
			return cutscene(phoneShots(player), false)
		elseif which == "rescue" then
			local van = workspace:FindFirstChild("RescueVan")
			return if van then cutscene(rescueShots(van :: Model), false) else "no van"
		end
		return cutscene(openingShots(), false)
	end
	d.hatch = function(player: Player)
		if hatch then
			hatch.openHatch(player, true)
		end
		return hatch ~= nil
	end
	d.event = function(player: Player, name: any)
		events[name] = nil
		retryAt[name] = nil
		local r = Game.Survivors.root(player)
		-- (ForestCreek / ForestReturn / Counting work from where you stand.)
		if name == "ForestCreek" or name == "Counting" then
			event(name, if r then r.Position else nil)
		elseif name == "ForestReturn" then
			event(name, nil, if r then r.Position else nil)
		else
			event(name)
		end
		return { kids = kidsSpawned, fired = events[name] == true }
	end
	-- GigglesDebug:Invoke("night", "enemy", "<Kind> [n]"): n of a kind ~12 studs in front of you, on
	-- the ground. Kinds: SchoolRat (rat), HallCreep (hall), ForestCreep (forest / grinner),
	-- Classmate (kid / GhostKid), Bigfoot (bigfoot).
	local ALIAS = {
		rat = Enemies.RAT,
		rats = Enemies.RAT,
		schoolrat = Enemies.RAT,
		hall = Enemies.HALL,
		hallcreep = Enemies.HALL,
		forest = Enemies.FOREST,
		forestcreep = Enemies.FOREST,
		grinner = Enemies.FOREST,
		kid = Classmates.KIND,
		kids = Classmates.KIND,
		ghostkid = Classmates.KIND,
		classmate = Classmates.KIND,
		bigfoot = Bigfoot.KIND,
	}
	d.enemy = function(player: Player, arg: any)
		local word, count = string.match(tostring(arg or ""), "^%s*(%S+)%s*(%d*)")
		local kind = word and ALIAS[string.lower(word)]
		if not kind then
			return "enemy <SchoolRat|HallCreep|ForestCreep|Classmate|Bigfoot> [n]"
		end
		local n = math.clamp(tonumber(count) or 1, 1, 12)
		local r = Game.Survivors.root(player)
		if not r then
			return 0
		end
		local made = 0
		for i = 1, n do
			local side = (i - (n + 1) / 2) * (if kind == Enemies.RAT then 1.6 else 3.2)
			local at = Enemies.ahead(player, 12, side)
			if at then
				local id = string.format("Debug:%s:%.3f:%d", kind, os.clock(), i)
				if Enemies.spawnAt(id, kind, at, r.Position) then
					made += 1
				end
			end
		end
		return made
	end
	-- GigglesDebug:Invoke("night", "enemies"): every minion out there (kind, state / mode, where),
	-- and which of the night's events have happened.
	d.enemies = function()
		local fired = {}
		for name in events do
			table.insert(fired, name)
		end
		table.sort(fired)
		return { live = Enemies.describe(), events = fired, stalking = Enemies.isStalking() }
	end
	-- GigglesDebug:Invoke("night", "stalk", "on" | "off"): the grinners trail you (or stop);
	-- no arg: whether they are, and what each is doing.
	d.stalk = function(_player: Player, arg: any)
		if arg == "on" or arg == true then
			Enemies.setStalking(true)
		elseif arg == "off" or arg == false then
			Enemies.setStalking(false)
		end
		return { stalking = Enemies.isStalking(), counted = events.Counting == true, live = Enemies.describe() }
	end
	-- GigglesDebug:Invoke("night", "stalker", n): n grinners ~80 studs behind you (stalking on).
	-- (One trails each of you at a time: the rest wait where they stand.)
	d.stalker = function(player: Player, n: any)
		Enemies.setStalking(true)
		local made = 0
		for i = 1, math.clamp(tonumber(n) or 1, 1, 4) do
			local at = Enemies.behind(player, 68 + i * 12)
			local id = string.format("Debug:Stalker:%.3f:%d", os.clock(), i)
			if at and Enemies.spawnAt(id, Enemies.FOREST, at, nil) then
				made += 1
			end
		end
		return made
	end
	-- GigglesDebug:Invoke("night", "tactic", "charge" | "flank" | "flee" | "auto"): what every
	-- grinner does on spotting someone from now on (auto: the roll). No arg: what's set.
	d.tactic = function(_player: Player, arg: any)
		return { tactic = Enemies.forceTactic(arg), live = Enemies.describe() }
	end
	-- (The grinner nearest `player` within `range`.)
	local function nearestGrinner(player: Player, range: number): Model?
		local r = Game.Survivors.root(player)
		local best, bestDist = nil, range
		for _, m in Enemies.grinners() do
			local mr = m.PrimaryPart
			local dist = if r and mr then (mr.Position - r.Position).Magnitude else math.huge
			if dist < bestDist then
				best, bestDist = m, dist
			end
		end
		return best
	end
	-- GigglesDebug:Invoke("night", "grab"): the nearest grinner within 40 (else one spawned in front
	-- of you) seizes you with its killing bite (Minions' finisher): swing or shoot your way free.
	-- Not broken off in time, it kills you.
	d.grab = function(player: Player)
		local m = nearestGrinner(player, 40)
		local r = Game.Survivors.root(player)
		if not m and r then
			local at = Enemies.ahead(player, 6)
			local id = string.format("Debug:Grab:%.3f", os.clock())
			m = if at then Enemies.spawnAt(id, Enemies.FOREST, at, r.Position) else nil
		end
		return m ~= nil and Game.Minions.finisher(m, player, true)
	end
	-- GigglesDebug:Invoke("night", "shoot", n): up to n pistol rounds from you into the nearest
	-- grinner within 80, as real hits (the damage, the chance it bolts), stopping once it bolts or dies.
	d.shoot = function(player: Player, n: any)
		local m = nearestGrinner(player, 80)
		local r = Game.Survivors.root(player)
		if not m or not r then
			return "no grinner within 80"
		end
		local hits = 0
		for _ = 1, math.clamp(tonumber(n) or 1, 1, 12) do
			hits += 1
			local opts = { source = "Gun", gun = "Pistol" }
			if Game.Minions.damage(m, r.Position, Config.Guns.Pistol.Damage, player, opts) then
				return { hits = hits, result = "dead" }
			elseif Enemies.tacticOf(m) == "flee" then
				return { hits = hits, result = "bolted" }
			end
		end
		return { hits = hits, result = Game.Minions.describe(m) }
	end
	d.tp = function(player: Player, name: any)
		local base = Game.Map.Woods.Landmarks[name]
		if base and player.Character then
			player.Character:PivotTo(base * CFrame.new(0, 4, -8))
		end
		return base and base.Position
	end
	-- "night playground": the swings rocking again and the event ready; you 30 studs off (the
	-- clearing's edge), facing them. Walk in: within SWING_STOP they stop dead and the kids come.
	d.playground = function(player: Player)
		events.Playground = nil
		retryAt.Playground = nil
		setSwings(true, false)
		local swing = mainSwing()
		local at = if swing then swing:GetPivot().Position else nil
		if at and player.Character then
			local from = at + Vector3.new(0, 4, 30)
			player.Character:PivotTo(CFrame.lookAt(from, Vector3.new(at.X, from.Y, at.Z)))
		end
		return { swings = at, stopAt = SWING_STOP }
	end
	-- "night cutters [1|2]": to this round's first / second named cutter place (by its own
	-- searchable spot), and where they really are.
	d.cutters = function(player: Player, n: any)
		local places = Game.Objectives.flags.cutterPlaces or {}
		local place = places[math.clamp(tonumber(n) or 1, 1, 2)]
		local base = place and Game.Map.Woods.Landmarks[place]
		if base and player.Character then
			player.Character:PivotTo(base * CFrame.new(0, 4, -8))
		end
		return {
			places = places,
			at = cutterAt and (cutterAt.label .. " @ " .. tostring(cutterAt.landmark)),
			pos = cutterAt and cutterAt.part.Position,
			spots = place and CUTTER_SPOTS[place] and CUTTER_SPOTS[place].labels,
		}
	end
	-- "night cabin": to the edge of Pike's cellar hatch.
	d.cabin = function(player: Player)
		local h = Game.Map.Woods.Hatch
		local part = h and h.part
		if part and player.Character then
			local from = part.Position + Vector3.new(0, 4, 5)
			player.Character:PivotTo(CFrame.lookAt(from, Vector3.new(part.Position.X, from.Y, part.Position.Z)))
		end
		return part and part.Position
	end
	d.loot = function()
		local out = {
			Cutters = cutterAt and (cutterAt.label .. " @ " .. tostring(cutterAt.landmark)),
			Places = Game.Objectives.flags.cutterPlaces,
			Lair = lair.id,
			WellKid = wellKid,
			CellarKid = cellarKid,
			Kids = kidsSpawned,
		}
		for _, c in Game.Search.containers(GROUP) do
			local l = c.contents
			if l and l.item then
				out[l.item] = (out[l.item] or "") .. c.label .. " " .. tostring(c.part.Position) .. "; "
			end
		end
		return out
	end
	d.flags = function()
		return Game.Objectives.flags
	end
	-- "night bigfoot [spawn|call|arm|troll [n]|grab]": the big one in the woods (Night1/Bigfoot):
	-- what it's doing; out of the trees ~45 studs from you now; call its creeps now; as if a grinner
	-- just died; the BIGFOOT troll after player n (default 1); or its kill on you.
	d.bigfoot = function(player: Player, arg: any, extra: any)
		return Bigfoot.debug(player, arg, extra)
	end
	d.unlock = function()
		local flags = Game.Objectives.flags
		flags.boilerOpen, flags.officeOpen, flags.shedOpen = true, true, true
		for name, door in doors do
			door.locked = false
			reach(name, true)
		end
		restorePatrol("Boiler")
		restorePatrol("Principal")
		return "unlocked"
	end
end

-- Once the whole world is built: a tree root left hanging over a dip (the ground under its
-- far end is lower than where it started) is pruned, so nothing in the woods floats.
local function pruneRoots(): number
	local trees = Game.Map.Woods.Model:FindFirstChild("Trees")
	if not trees then
		return 0
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local pruned = 0
	for _, part in trees:GetDescendants() do
		if part.Name ~= "Root" or not part:IsA("BasePart") then
			continue
		end
		-- A root is a limb along its longest axis; test the middle and both ends.
		local cf, size = part.CFrame, part.Size
		local axis = if size.X >= size.Y and size.X >= size.Z
			then cf.RightVector * size.X / 2
			elseif size.Y >= size.Z then cf.UpVector * size.Y / 2
			else cf.LookVector * size.Z / 2
		local r = math.min(size.X, size.Y, size.Z) / 2
		local worst = -math.huge
		for _, at in { cf.Position, cf.Position + axis * 0.8, cf.Position - axis * 0.8 } do
			local hit = workspace:Raycast(at + Vector3.new(0, 40, 0), Vector3.new(0, -120, 0), params)
			if hit then
				worst = math.max(worst, (at.Y - r) - hit.Position.Y)
			end
		end
		if worst > 0.8 then
			part:Destroy()
			pruned += 1
		end
	end
	return pruned
end

-- Contract ----------------------------------------------------------------------------------------

function Night.build(game_)
	Game = game_
	diff = Config.getDifficulty("Night1")
	Classmates.define(Game)
	Enemies.define(Game)
	Creeps.define(Game)
	Bigfoot.define(Game)
	Hazards.build(Game)
	-- (A few frames later: raycasts only see fresh terrain writes once it has settled.)
	task.delay(2, function()
		local pruned = pruneRoots()
		if pruned > 0 then
			print("[Night1] pruned", pruned, "hanging tree roots")
		end
	end)
	wireWoods()
	wireSchool()
	Footlocker.build(Game, GROUP)
	wireDoors()
	wireNotes()
	wireHatch()
	-- The generator's first pull: the racket shakes the rats out from behind the boiler.
	local gen = Game.Map.School.Generator
	if gen and gen.Prompt then
		gen.Prompt.Triggered:Connect(function(player)
			local O = Game.Objectives
			if
				events.RatsBoiler
				or not Game.Survivors.isAlive(player)
				or not O.flags.boilerOpen
				or O.powerOn
				or O.stage ~= "Generator"
			then
				return
			end
			local myToken = token
			task.delay(1.4, function()
				if myToken == token then
					event("RatsBoiler")
				end
			end)
		end)
	end

	for _, p in Game.Map.School.PatrolPoints do
		if inBoilerRoom(p) then
			table.insert(roomPatrol.Boiler, p)
		elseif inPrincipalOffice(p) then
			table.insert(roomPatrol.Principal, p)
		else
			table.insert(basePatrol, p)
		end
	end
	for _, p in basePatrol do
		table.insert(patrol, p)
	end

	local hooks = Game.Objectives.hooks
	hooks.placeName = function(id: string): string
		return Story.PLACE[id] or id
	end
	hooks.wake = function()
		event("Lair")
		cutscene(revealShots(), true)
	end
	hooks.phoneCall = function(player: Player)
		cutscene(phoneShots(player), true)
	end
	-- The lights come back on, and something tall in the halls starts to move (Enemies.luau).
	hooks.onPower = function()
		local myToken = token
		task.delay(4, function()
			if myToken == token then
				event("HallCreep")
			end
		end)
	end
	hooks.onCall = function()
		local myToken = token
		task.delay(4, function()
			if myToken == token then
				sfx("N1KidAlert", Vector3.new(28, 4, -2), { Volume = 1, PlaybackSpeed = 0.8 })
				event("Phone")
			end
		end)
		-- With three or more of you, a second tall thing comes out of the dark for the call.
		if #Game.Nights.participants() >= 3 then
			task.delay(10, function()
				if myToken == token then
					event("HallCreep2")
				end
			end)
		end
	end
	hooks.rescue = function(van: Model)
		cutscene(rescueShots(van), true)
	end
	Car.build(Game)
	hooks.sideText = Car.sideText
	hooks.sideWhere = Car.sideWhere
	local carInfo = Game.Map.Woods.Car
	if carInfo then
		Radio.build(Game, carInfo, Car.powered)
		Car.hooks.powered = Radio.powerChanged
	end
	Prologue.build(Game, Car)
	hooks.stageText = Prologue.text
	hooks.stageGoal = Prologue.goal
	hooks.stageWhere = Prologue.where

	Night.debug = table.clone(Game.Objectives.debug)
	dbgExtra()
	Attention.build(Game, Night.debug, Prologue.state) -- (the woods attention director)
	-- GigglesDebug:Invoke("night", "combo" [, "open"]): the coach's padlock code and its clue.
	Night.debug.combo = function(player: Player, what: any)
		if what == "open" then
			Footlocker.open(player)
		end
		return Footlocker.debug()
	end
	-- GigglesDebug:Invoke("night", "hazards"): where this round's traps, cans, crows and glass are.
	Night.debug.hazards = function()
		return Hazards.describe()
	end
	-- GigglesDebug:Invoke("night", "car", "give" | "fix" | "start" | "go" | "state" | "damage:<list>")
	-- ("damage:tyre,fuel": this round's crash broke exactly those.)
	Night.debug.car = function(player: Player, what: any)
		local cmd, arg = string.match(tostring(what or "state"), "^([^:]+):?(.*)$")
		local fn = Car.debug[cmd or "state"]
		return if fn then fn(player, arg) else "car: give | fix | start | go | state | damage:<list>"
	end
	local counts = {
		woods = #woodsAll,
		school = #schoolAll,
		teacher = #teacherDesks,
		boiler = #lockedIn.Boiler,
		principal = #lockedIn.Principal,
	}
	print(
		string.format(
			"[Night1] containers: woods %d, school %d (staff desks %d, boiler %d, office %d), fixed %d/4",
			counts.woods,
			counts.school,
			counts.teacher,
			counts.boiler,
			counts.principal,
			(if fixed.cellar then 1 else 0)
				+ (if fixed.glovebox then 1 else 0)
				+ (if fixed.boot then 1 else 0)
				+ (if fixed.keyboard then 1 else 0)
		)
	)
end

-- Client requests the night handles (Main routes them): the driver's throttle.
function Night.onRequest(player: Player, action: string, value: any)
	Car.onRequest(player, action, value)
end

-- This night's own troll (server/Trolls, Config.Shop `Night`): the BIGFOOT, sent after `victim`.
-- Returns whether it went (the charge is spent) and a quiet line for whoever sent it.
function Night.onTroll(player: Player, id: string, victim: Player): (boolean, string?)
	if id == "Bigfoot" then
		return Bigfoot.troll(player, victim)
	end
	return false, nil
end

function Night.spawns(): { CFrame }
	return Game.Map.Woods.Spawns
end

-- Its territory: the walled schoolyard (Woods' YARD), the school and its grounds. It never
-- leaves them (Monster's profile.territory): the woods belong to the things out there, and it
-- comes to the wall to stare at you instead. Out of the school it walks the yard (Woods.OutsidePatrol).
local SCHOOL_GROUNDS = { minX = -170, maxX = 170, minZ = -140, maxZ = 120, margin = 10, hearOutside = 40, y = 3 }

function Night.monster()
	-- A new lair every round (called before reset).
	local roll, acc = math.random(), 0
	lair = LAIRS[1]
	for _, l in LAIRS do
		acc += l.weight
		if roll <= acc then
			lair = l
			break
		end
	end
	table.clear(patrol)
	for _, p in basePatrol do
		table.insert(patrol, p)
	end
	return {
		grabEscape = true,
		-- (No name: the monster is never called anything.)
		build = TeacherRig.build,
		onSpawn = TeacherRig.animate,
		spawn = lair.at,
		patrol = patrol,
		outsidePatrol = table.clone(Game.Map.Woods.OutsidePatrol or {}),
		territory = SCHOOL_GROUNDS,
		chaseByEar = true,
		-- Room to search: after each encounter he gives the ones in it a breather on the far side
		-- of the school, then the pressure builds again (Monster pacing, Config.Monster.Pacing).
		pacing = true,
		lines = TeacherRig.lines({
			Patrol = {
				"Every room. Every locker. I'll check them all.",
				"Nobody leaves this school.",
				"The doors are locked. All of them.",
				"Class is still in session.",
			},
			Investigate = { "Was that you, in the hall?" },
			Called = { "WHO ARE YOU CALLING?" },
		}),
		attributes = TeacherRig.attributes(),
		-- With the school lights back on, it spots you from farther away.
		sightRange = function(_, r: number): number
			return if Game.Objectives.powerOn then r * 1.25 else r
		end,
		onKill = function(player: Player)
			local r = Game.Survivors.root(player)
			if r then
				caughtAt[player] = r.Position
			end
		end,
	}
end

local function fillRound(rng: Random)
	local S = Game.Search
	local flags = Game.Objectives.flags

	-- The fixed places.
	if fixed.cellar then
		S.fillAmong({ fixed.cellar }, {
			{ item = "Key_Janitor", text = "Under a rotten blanket: PIKE'S KEYS." },
		}, rng)
	end
	if fixed.glovebox then
		S.fillAmong({ fixed.glovebox }, {
			{
				-- (Batteries, the map, and a pistol for the night: Gun.lend says which.)
				fn = function(player)
					local b = player:GetAttribute("Battery") or 0
					player:SetAttribute("Battery", math.min(Config.BatteryMax, b + 30))
					Game.Gun.lend(player, "Pistol", 8, "Batteries, your road map... and")
					Story.show(player, "glovebox")
				end,
			},
		}, rng)
	end
	if fixed.boot then
		S.fillAmong({ fixed.boot }, {
			{
				text = if Car.needs("tyre")
					then "The spare's here. The JACK isn't. There's a shed out here..."
					else "The spare, a blanket, your bags. Nothing to get you out.",
			},
		}, rng)
	end
	if fixed.keyboard then
		S.fillAmong({ fixed.keyboard }, {
			{ item = "Key_Boiler", text = "One hook still has a key on it, tagged BOILER." },
		}, rng)
	end
	if principalDesk then
		S.fillAmong({ principalDesk }, {
			{
				coins = 6,
				fn = function(player)
					Story.show(player, "memo")
				end,
			},
		}, rng)
	end
	if lunchbox then
		S.fillAmong({ lunchbox }, {
			{
				text = "A mouldy sandwich and a folded note.",
				fn = function(player)
					Story.show(player, "lunchnote")
				end,
			},
		}, rng)
	end

	-- The bolt cutters: at one of the two places the gate notice names.
	local places = shuffle(table.clone(CUTTER_PLACES), rng)
	local a, b = places[1], places[2]
	flags.cutterPlaces = { a, b }
	Story.setCutterHint(a, b)
	local first = if rng:NextNumber() < 0.5 then a else b
	cutterAt = nil
	-- Searched every spot at a named place and no cutters: that place's marker goes, and you
	-- think of the other one (otherwise the dot sat over an emptied bus all night).
	for _, conn in cutterWatch do
		conn:Disconnect()
	end
	table.clear(cutterWatch)
	flags.cutterCleared = {}
	for _, place in { a, b } do
		local spots = CUTTER_SPOTS[place]
		local where, any = {}, {}
		for _, c in byLandmark[place] or {} do
			if not NO_CUTTERS[c.label] then
				table.insert(any, c)
				if spots and table.find(spots.labels, c.label) then
					table.insert(where, c)
				end
			end
		end
		if #where == 0 then
			where = any
		end
		local other = if place == a then b else a
		for _, c in where do
			table.insert(
				cutterWatch,
				c.part:GetAttributeChangedSignal("Searched"):Connect(function()
					if not c.part:GetAttribute("Searched") or flags.cutterCleared[place] or anyoneHas("Cutters") then
						return
					end
					for _, o in where do
						if not o.part:GetAttribute("Searched") then
							return
						end
					end
					flags.cutterCleared[place] = true
					local finder = nil
					for _, pl in Game.Survivors.alivePlayers() do
						local r = Game.Survivors.root(pl)
						if r and (r.Position - c.part.Position).Magnitude < 30 then
							finder = pl
						end
					end
					if finder and not flags.cutterCleared[other] then
						Net.Event:FireClient(finder, "Thought", "Nothing. They'll be at the other place, then.")
					end
					Game.Objectives.refresh()
				end)
			)
		end
	end
	for _, place in { first, if first == a then b else a } do
		-- Only that place's own obvious containers (CUTTER_SPOTS: the thing you think of when you
		-- get there), and only if it has none, anything there big enough.
		local spots = CUTTER_SPOTS[place]
		local pool, any = {}, {}
		for _, c in byLandmark[place] or {} do
			if not NO_CUTTERS[c.label] and not c.contents then
				table.insert(any, c)
				if spots and table.find(spots.labels, c.label) then
					table.insert(pool, c)
				end
			end
		end
		if #pool == 0 then
			pool = any
		end
		if #pool > 0 then
			cutterAt = pool[rng:NextInteger(1, #pool)]
			S.fillAmong({ cutterAt }, {
				{
					item = "Cutters",
					text = "BOLT CUTTERS! Rusty, but they'll cut a chain.",
					fn = function(player)
						notify(
							nil,
							player.DisplayName .. " found the bolt cutters! Cut the chain on the GATE.",
							Color3.fromRGB(150, 220, 255)
						)
						Game.Objectives.refresh()
					end,
				},
			}, rng)
			break
		end
	end

	-- What the crash broke, hidden where somebody out here would have kept one: a different
	-- place each round (after the cutters, so those always find a home first).
	local function free(place: string, prefer: string?): { any }
		local pool = {}
		for _, c in byLandmark[place] or {} do
			if not NO_CUTTERS[c.label] and not c.contents then
				if c.label == prefer then
					return { c }
				end
				table.insert(pool, c)
			end
		end
		return pool
	end
	local taken: { [string]: boolean } = {}
	for _, part in CAR_PARTS do
		if not Car.needs(part.key) then
			continue
		end
		local options = shuffle(table.clone(part.places), rng)
		local placed = false
		for _, place in options do
			local pool = if taken[place.at] then {} else free(place.at, place.prefer)
			if #pool > 0 then
				taken[place.at] = true
				S.fillAmong({ pool[rng:NextInteger(1, #pool)] }, { { item = part.item, text = place.text } }, rng)
				Car.setWhere(part.key, Story.PLACE[place.at] or string.lower(place.at))
				if RunService:IsStudio() then
					print("[Night1] the " .. part.item .. " is at the " .. place.at)
				end
				placed = true
				break
			end
		end
		if not placed then
			warn("[Night1] nowhere in the woods to hide the " .. part.item)
		end
	end

	-- Something lying about the crash (a bag thrown clear) always has a candy bar in it: the first
	-- search outside the car is worth it.
	S.fillAmong(byLandmark.Crash or {}, { { item = "Snack", text = Game.Nights.snackLine(rng) } }, rng)
	-- The woods: batteries, change, candy bars, a nasty surprise, and stories.
	local woodsLoot = {}
	for _ = 1, 4 do
		table.insert(woodsLoot, { battery = 35 })
	end
	for _ = 1, 4 do
		table.insert(woodsLoot, { item = "Snack", text = Game.Nights.snackLine(rng) })
	end
	for _ = 1, 6 do
		table.insert(woodsLoot, { coins = rng:NextInteger(2, 5) })
	end
	table.insert(woodsLoot, {
		text = "Something was curled up IN there!",
		fn = function(_, c)
			screaming(
				kids("WoodsBox", c.part.CFrame * CFrame.new(0, 0, -3), 1, 1),
				c.part.Position,
				{ Volume = 1, PlaybackSpeed = 0.82 }
			)
		end,
	})
	local flavour = shuffle(table.clone(Story.FLAVOUR), rng)
	for i = 1, math.min(5, #flavour) do
		table.insert(woodsLoot, { text = flavour[i] })
	end
	S.fillAmong(woodsAll, woodsLoot, rng)

	-- The school: the principal's key in a staff desk, fuses, batteries, notes.
	S.fillAmong(teacherDesks, {
		{
			item = "Key_Principal",
			text = "Taped under the drawer: a key tagged PRINCIPAL.",
		},
	}, rng)
	-- (One fuse is in the coach's footlocker, behind its combination: Footlocker.reset.)
	local deskClue = Footlocker.deskClue()
	if deskClue then
		S.fillAmong(teacherDesks, { deskClue }, rng)
	end
	local schoolLoot = {}
	for _ = 1, math.max(1, (diff.FusesInContainers or 3) - 1) do
		table.insert(schoolLoot, { item = "Fuse", text = "A FUSE. Still good." })
	end
	for _ = 1, 3 do
		table.insert(schoolLoot, { battery = 35 })
	end
	for _ = 1, 3 do
		table.insert(schoolLoot, { item = "Snack", text = Game.Nights.snackLine(rng) })
	end
	for _ = 1, 5 do
		table.insert(schoolLoot, { coins = rng:NextInteger(2, 6) })
	end
	table.insert(schoolLoot, {
		text = "Something was IN there!",
		fn = function(_, c)
			screaming(
				kids("SchoolBox", c.part.CFrame * CFrame.new(0, 0, -3), 1, 1),
				c.part.Position,
				{ Volume = 1, PlaybackSpeed = 0.82 }
			)
		end,
	})
	for _, id in { "diary1", "diary2", "diary3", "drawing_friend", "detention" } do
		table.insert(schoolLoot, {
			text = "Papers... " .. Story.title(id),
			fn = function(player)
				Story.show(player, id)
			end,
		})
	end
	for i = 6, math.min(9, #flavour) do
		table.insert(schoolLoot, { text = flavour[i] })
	end
	-- (The vending machine's stuck spiral still has one in it.)
	for _, c in schoolAll do
		if c.label == "Vending machine" then
			S.fillAmong(
				{ c },
				{ { item = "Snack", text = "A candy bar, stuck in the spiral. You work it loose." } },
				rng
			)
		end
	end
	S.fillAmong(schoolAll, schoolLoot, rng)

	-- Behind the locked doors.
	local spare = if rng:NextNumber() < 0.5
		then { item = "Fuse", text = "A spare FUSE, in a box marked BOILER." }
		else { battery = 40 }
	S.fillAmong(lockedIn.Boiler, { spare, { coins = 4 } }, rng)
	S.fillAmong(lockedIn.Principal, { { battery = 40 }, { coins = 8 } }, rng)

	-- Last, into whatever's still empty: a box or two of rounds for the guns (server/Gun).
	if Game.Gun then
		local all = table.clone(woodsAll)
		for _, list in { schoolAll, lockedIn.Boiler, lockedIn.Principal } do
			table.move(list, 1, #list, #all + 1, all)
		end
		Game.Gun.scatter(all)
		Game.Gun.campRounds() -- (and a box lying out at 2–3 of the woods camps: Map/Camps)
	end
end

function Night.reset(difficulty)
	token += 1
	diff = difficulty
	table.clear(events)
	table.clear(retryAt)
	table.clear(caughtAt)
	Enemies.reset(difficulty)
	Creeps.reset()
	Bigfoot.reset(difficulty)
	Attention.reset()
	countAt = nil
	kidsSpawned = 0
	Game.Objectives.reset(difficulty)
	Game.Search.reset(GROUP)
	local rng = Random.new()
	wellKid = rng:NextNumber() < 0.5
	cellarKid = rng:NextNumber() < 0.5
	-- (The car first: what it needs decides what the woods hide.)
	Car.reset(difficulty)
	Radio.reset()
	Prologue.reset()
	Footlocker.reset(rng) -- (first: its fuse comes out of the school's share)
	fillRound(rng)
	Hazards.reset(difficulty, rng)
	resetHatch()
	-- Locked rooms: nothing inside can be reached until their door is unlocked.
	local flags = Game.Objectives.flags
	flags.boilerOpen = doors.Boiler == nil
	flags.officeOpen = doors.Principal == nil
	flags.shedOpen = doors.Shed == nil
	reach("Boiler", flags.boilerOpen)
	reach("Principal", flags.officeOpen)
	reach("Shed", flags.shedOpen)
	for _, d in Game.Map.School.Doors or {} do
		d.Modifier.PassThrough = false
	end
	setSwings(false, false) -- (Night.start sets them rocking)
	table.clear(thoughtsHad)
	for _, spin in CollectionService:GetTagged("N1Spin") do
		spin:SetAttribute("Spinning", false)
	end
	gs:SetAttribute("N1Lair", lair.id)
	Game.Objectives.refresh()
	local myToken = token
	task.spawn(proximityLoop, myToken)
	task.spawn(doorLoop, myToken)
end

function Night.start()
	-- Everyone starts where the crash left them: in the car (driver first). Then the opening:
	-- the skid, the tree, the car in the dark, the school through the trees.
	Car.boardAll(Game.Survivors.alivePlayers())
	-- The playground's swings rock on their own all night, until someone walks up (proximityLoop).
	setSwings(true, false)
	cutscene(openingShots(), false, true) -- (skippable)
end

function Night.stop()
	token += 1
	Enemies.reset()
	Bigfoot.reset()
	Attention.stop()
	Car.stop()
	Radio.stop()
	Prologue.stop()
	Hazards.stop()
	Game.Objectives.stop()
	if hatch then
		table.clear(hatch.holders)
	end
	setSwings(false, false)
end

function Night.onPlayerDied(player: Player, position: Vector3?)
	-- (Caught by the monster, then quit before the body dropped: Round has no position by then.)
	Game.Objectives.onPlayerDied(player, position or caughtAt[player])
	Car.onPlayerDied(player, position or caughtAt[player])
	Hazards.onPlayerDied(player)
	caughtAt[player] = nil
	if hatch then
		hatch.holders[player] = nil
	end
end

return Night
