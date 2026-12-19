-- ModuleScript → Server.Nights.Career (folder-module)
-- The game (shown as Night Shift): career mode. A crew of 1–4 starts in the back of a box
-- truck at base camp, picks a job, robs a neighborhood at night, and is driven home at 7 AM with
-- whatever made it into the truck; at base they sell the haul and spend it on upgrades. The
-- contract between its parts is docs/CAREER.md; the night contract is docs/NIGHTS.md.
--
--   Session      phases, the clock, a job out and back, selling (part A)
--   Base         the base camp yard and the truck (A)
--   Upgrades     the shop: upgrades, gear (Game.CareerGear), saves through Data (A)
--   Neighborhood the rural town: roads, street lights, houses, the landmarks (T, L)
--   Loot, Storage, Handling, Tools, Grenades   loot, bag / car / truck, holding and throwing,
--                windows, the lockpick / torch / cutter / axe, grenades (C)
--   Residents, Party, Guards, Cameras, ZipTies   people, the party, security, zip ties (P)
--   ShopAlarm    the shops' burglar alarm: a box by the door that calls the police by itself
--   Scanner      the police scanner perk: where the police cars are, written for the crew's map (Shared.CareerDefenses)
--   Spikes       spike strips laid on the road: a police car over one stops a while (Shared.CareerDefenses)
--   Wounds, Cops, Police   hits, armor, downed and medkits; the police and the five-car pool (K)
--   Monsters, Creatures   what's out in the dark (M)
--   SpellBook    the spell book: cave creeps called up on the crew's side (server/Minions summon)
--   Wrecks       Career cars' wear, and a 40 mph crash going up (fire, the blast, the trunk spilt); the rusty old
--                cars nobody drives, shot up and blown the same
--   Pumps        the gas station's fuel pumps: shot, one goes up, and the rest of the forecourt after it
--   Ram          what a car's driven into: street furniture knocked down (a lamp's light with it), a
--                building's wall broken in (Demolish's bite), a pump set off, a police car hurt
--   Parked       cars on driveways to steal (lockpick or a bat through the glass, Hotwiring), the chop spot
--   DealerLot    the dealership's lot, showroom and lift cars (Parked's cars, stood on Neighborhood/Dealership's bays)
--   Layby        the lay-by by the truck on a job: the drop-off bay a parked car's trunk is unloaded from, and the
--                crew's car back there with its trunk when it's gone up (Shared.CareerHaul)
--   BaseCars     base camp's parked cars, live Career cars (shot, burnt, blown up; new at 7 AM), the truck's show
--   Chopper      the station's helicopter, parked on its helipad (Neighborhood/PoliceStation's STATION_ROOF)
--   Hacker       the Hacking perk: stolen cards run for cash, the card skimmer, the town's ATM (client Career/Hacker)
--   Demolish     a fireball's blast tearing a house apart (loose debris, settled, put back at 7 AM)
--   Oxygen       100% oxygen: the mask, 45 s of flight, fire from the fingertips (client Career/Oxygen)
--   Scooter      the electric scooter: built under your feet, crashes, bails, its headlight (client Career/Scooter)
--   Packs        the flying packs, worn on your back and switched on and off (PackLooks: what they look like; client Career/Packs)
--   Mask         the monster mask, worn on your face and switched on and off (MaskLooks: what it looks like; client Career/Mask)
--   Body         fall damage, the body upgrades' effects (Recovery, Conditioning), the headlamp
--   Revive       the revive fee: out of hearts on a job, back up for cash or Robux; the truck's wait with everybody out
--   TownMap      the town's roads and buildings as the map on screen draws them (client Career/Map, Career/Crew)
--
-- The parts are loaded defensively, in that order (PARTS): a missing or broken one is skipped
-- with a warning, and the rest still runs. Each may export any of these (all optional, all
-- pcall'd, called in PARTS order):
--   init(Game, out, ctx)            once, after the map's built (ctx: see `ctx` below)
--   reset(difficulty) · stop()      a session's start / end (Night.reset, Night.stop)
--   start(out)                      a heist's start (after Loot.spawnHeist / Residents.spawn, the
--                                   phase-1 names, for a part that has them)
--   clear() · stop()                7 AM (after Loot.clearHeist): both if a part has both
--   onPlayerDied(player, pos?) · onPlayerRespawned(player)
--   onRequest(player, value): boolean?   client "Drive" requests whose table has a `career` field
--   debug(d)                        add Studio helpers to Night.debug (or `career <sub>` handlers)
--   rebuild(out)                    a new town was just built into the same `out` (below): drop
--                                   whatever was tied to the old one and take the new one's
-- Session runs the job-time ones (its startParts / clearParts), with Storage's
-- truckItems / endHeist? / clearTruck first at 7 AM.
--
-- A different town every heist (docs/CAREER.md, phase 2d): the first is built at Night.build, then
-- Session calls Night.rebuildTown after every heist, behind the return fade and before the job
-- board reopens: every part's clear(), Neighborhood.destroy(root), Search.prune("Career"),
-- Neighborhood.build(root, out, { seed }) (refilling the same `out` table in place: every part
-- holds it), base camp's ground again, then every part's rebuild(out). gs CareerTownSeed is the
-- seed (clients rescan on it); CareerTownBuilding is true while it runs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Session = require(script.Session)
local Base = require(script.Base)
local Upgrades = require(script.Upgrades)
local TeacherRig = require(script.Parent.Parent.TeacherRig)
local Search = require(script.Parent.Parent.Search)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Night = {}

-- Teammates' modules, in the order their hooks run (docs/CAREER.md, phase 2's wiring).
local PARTS = {
	"Neighborhood",
	"Loot",
	"Storage",
	"Handling",
	"Tools",
	"Grenades",
	"Arms", -- (the fire staff's bolt, the molotov's fire, the minigun's belt)
	"Demolish", -- (a fireball tearing a house apart: debris, settled, put back at 7 AM)
	"RoomLights", -- (the town's room lights and switches: after Demolish, whose pieces are back before the lights are set)
	"Oxygen", -- (100% oxygen: the mask, flight, fire from the fingertips; after Demolish and Grenades)
	"Residents",
	"Diner", -- (the burger place's counter and pick-up window, 2026-12-18: after Residents, whose staff sell)
	"Lodging", -- (the hotel's, the motel's and the truck stop's Studio words, 2026-12-18: after Residents and Loot)
	"Party",
	"Wounds", -- (before Guards and Cops: they shoot through it)
	"Guards",
	"Gang", -- (the Block: a run-down street held by an armed gang; after Residents, whose kit it uses, and Wounds)
	"Jail", -- (the prison, 2026-12-18: an arrest ends in a cell, the keys, the other prisoners, the shiv; after Guards, whose men they are)
	"Cameras",
	"ShopAlarm", -- (the shops' burglar alarm, 2026-12-18: after Residents, whose kit it uses, and Guards, whom it sends)
	"ZipTies",
	"Cops",
	"Scanner", -- (the police scanner, 2026-12-18: Shared.CareerDefenses' SCANNER. Where the police cars are, for the map)
	"Spikes", -- (spike strips, 2026-12-18: Shared.CareerDefenses' SPIKE_STRIP. After Cops, whose cars it stops)
	"Police",
	"Wrecks", -- (cars going up: after Grenades, whose blast it sets off)
	"Pumps", -- (the gas station's pumps going up: after Grenades and Demolish, whose blast and debris it sets off)
	"Ram", -- (what a car's driven into: after Demolish, whose bite it takes and whose morning comes first, and Pumps)
	"Parked", -- (cars on driveways to steal, the chop spot: after Wrecks and Storage)
	"DealerLot", -- (the dealership's cars, 2026-12-18: after Parked, whose cars they are)
	"Layby", -- (the drop-off bay by the truck: after Parked, whose chop spot it stays clear of)
	"BaseCars", -- (base camp's parked cars, live, the truck's show: after Wrecks, whose hp they get, and Grenades)
	"Chopper", -- (the station's helicopter, on its roof: after Cops, whose station it is)
	"Hacker", -- (cards run for cash, the skimmer, the ATM: after Loot, whose cards it counts, and Cops)
	"Monsters",
	"Creatures",
	"SpellBook", -- (the spell book's creeps, on the crew's side: after Monsters and Creatures)
	"Scooter", -- (the electric scooter: ridden, crashed, folded away; before Body, which still hurts falls)
	"Packs", -- (the flying packs: worn, switched on and off; after Scooter, which folds under one, before Body)
	"Body", -- (falls, Recovery, Conditioning, the headlamp: after everything that hurts or moves you)
	"Revive", -- (Shared.Economy's REVIVE_FEE: out of hearts, back up for a fee; the truck's wait when everybody's out)
	"RoomCheck", -- (Studio helpers only: `career rooms`, `career shove`)
}
-- (The arsenal, Shared's ARSENAL: the players' own of the police's weapons. Listed only while it's
-- on, and before Grenades, whose throw the plasma grenade is: its request is answered here first.)
if Shared.Arsenal then
	table.insert(PARTS, table.find(PARTS, "Grenades") or (#PARTS + 1), "Arsenal")
end
-- (The town brawl, Shared's PVP: the fight on the board's second card. Listed only while it's on,
-- and last: its start hands out the loan after every other part has set the job up.)
-- (Mopeds by the houses and the crew's own by their car, Shared's MOPEDS, 2026-12-15. Listed only
-- while it's on; after Parked, whose cars are stood on the driveways first, and before Brawl.)
if Shared.Moped then
	table.insert(PARTS, "Moped")
end
-- (The drop boxes along a job's roads, Shared.CareerHaul's DROP_BOXES, 2026-12-16. Listed only
-- while it's on; after Parked, Layby and Moped, whose cars, bay and mopeds its spots stay clear
-- of, and Storage, which it gives its say on a thing let go.)
if require(ReplicatedStorage.Shared.CareerHaul).DROP_BOXES then
	table.insert(PARTS, "DropBoxes")
end
-- (The orbital strike, Shared's ORBITAL_STRIKE, 2026-12-15. Listed only while it's on; after
-- Grenades and Demolish, whose blasts it calls, and before Brawl.)
if Shared.Orbit then
	table.insert(PARTS, "Orbit")
end
-- (The monster mask, Shared's MONSTER_MASK, 2026-12-16. Listed only while it's on; nothing of
-- another part's is needed first.)
if Shared.Mask then
	table.insert(PARTS, "Mask")
end
-- (The brawl's flying broom and carpet, shared BrawlRides' BRAWL_RIDES, 2026-12-16. Before Brawl,
-- whose `fall` takes a rider off one; with its switch off the part does nothing.)
if Shared.Brawl then
	table.insert(PARTS, "BrawlRides")
end
-- (The brawl's car, moped and attack helicopter, each from a square: shared BrawlGarage's
-- BRAWL_GARAGE, 2026-12-16. With its switch off the part does nothing.)
if Shared.Brawl then
	table.insert(PARTS, "BrawlGarage")
end
-- (The brawl's weather, Shared's BRAWL_WEATHER, 2026-12-17: the host's pick, a match's weather and
-- its lightning. Listed only while it's on; nothing of another part's is needed first.)
if Shared.Brawl and Shared.Brawl.Weathers then
	table.insert(PARTS, "BrawlWeather")
end
if Shared.Brawl then
	table.insert(PARTS, "Brawl")
	-- (The brawl's turrets, Shared.BrawlTurrets' BRAWL_TURRETS, 2026-12-16. Listed only while both
	-- are on, and after Brawl, which it hangs its own on.)
	if require(ReplicatedStorage.Shared.BrawlTurrets).On then
		table.insert(PARTS, "Turrets")
	end
end
-- (The brawl's own guns, Shared.CareerBrawlGuns' BRAWL_AIR_GUNS, 2026-12-16. Listed only while
-- they're on and there's a brawl to have them in; after Brawl, whose fighters they're lent to.)
if Shared.Brawl and require(ReplicatedStorage.Shared.CareerBrawlGuns).On then
	table.insert(PARTS, "BrawlGuns")
end
-- (The brawl's clone ring, Shared.BrawlClones' BRAWL_CLONES, 2026-12-17. Listed only while it's on
-- and there's a brawl to wear it in; after Brawl, whose fighters it's lent to.)
if Shared.Brawl and require(ReplicatedStorage.Shared.BrawlClones).On then
	table.insert(PARTS, "Clones")
end
-- (The brawl's weird guns, Shared.CareerBrawlWeird's BRAWL_WEIRD_GUNS, 2026-12-17. Listed only
-- while they're on and there's a brawl to have them in; after Brawl, whose fighters they're lent to.)
if Shared.Brawl and require(ReplicatedStorage.Shared.CareerBrawlWeird).On then
	table.insert(PARTS, "BrawlWeird")
end
-- (The brawl's lightning gun, Shared.BrawlBolt's BRAWL_BOLT, 2026-12-17. Listed only while it's
-- on and there's a brawl to have it in; after Brawl, whose fighters it's lent to.)
if Shared.Brawl and require(ReplicatedStorage.Shared.BrawlBolt).On then
	table.insert(PARTS, "BrawlBolt")
end
-- (The brawl's cheeseburger gun, Shared.BrawlBurger's BRAWL_BURGER, 2026-12-17: the same.)
if Shared.Brawl and require(ReplicatedStorage.Shared.BrawlBurger).On then
	table.insert(PARTS, "BrawlBurger")
end
-- (The brawl's nuke, Shared.BrawlNuke's BRAWL_NUKE, 2026-12-17: the same. After Brawl, Turrets and
-- Demolish, which it asks.)
if Shared.Brawl and require(ReplicatedStorage.Shared.BrawlNuke).On then
	table.insert(PARTS, "BrawlNuke")
end
-- (The map on screen and the others' marks, 2026-12-16: Config.MiniMap, BigMap, PlayerMarks,
-- TruckMark. Listed only while one of them is on: the town's picture for the clients (GameState
-- CareerMap), and `night career map`. It changes nothing in play.)
if Config.MiniMap or Config.BigMap or Config.PlayerMarks or Config.TruckMark then
	table.insert(PARTS, "TownMap")
end
-- (Nothing of the game's: `night career perf`, the server's counters. It runs only when asked.)
table.insert(PARTS, "Perf")
local mods: { [string]: any } = { Upgrades = Upgrades }
local loadedNames: { string } = {}

for _, name in PARTS do
	local mod = script:FindFirstChild(name)
	if not mod then
		continue
	end
	local ok, m = pcall(require, mod)
	if ok and typeof(m) == "table" then
		mods[name] = m
		table.insert(loadedNames, name)
	else
		warn("[Career] " .. name .. " failed to load: " .. tostring(m))
	end
end

local FreeCar: any = nil
do
	local ok, fc = pcall(require, ServerScriptService.Server.Vehicles.FreeCar)
	if ok then
		FreeCar = fc
	end
end

local out: { [string]: any } = {}
local gs = Net.gameState()
local SEARCH_GROUP = "Career" -- (the town's doors: Neighborhood's Search group)

-- What every part gets at init: the map, the base, and the session's state.
local ctx = {
	root = nil :: Folder?,
	out = out,
	base = nil :: any, -- Base.build's output (truck, crate, prompts...)
	truck = Base.truck,
	inTruck = Base.inTruck,
	phase = Session.phase, -- "Base" | "Heist" | "Return"
	car = Session.car, -- the job's FreeCar (or nil)
	newCar = Session.newCar, -- (at): a new job car stood there, the old one gone up (Career/Layby)
	payOut = Session.payOut, -- (puller, total, count, what?): split between the crew (Career/Parked)
	benchDrop = Base.benchDrop, -- (): CFrame? on the truck's floor by the workbench (a buy with no room)
	profile = nil :: any, -- (set below: Night.monster)
	rebuildTown = nil :: any, -- (set below: Night.rebuildTown; Session runs it after every heist)
	townBusy = nil :: any,
	brawlOver = Session.brawlOver, -- (): a town brawl's won, the truck goes home (Career/Brawl)
}

local function each(fn: string, ...)
	for _, name in PARTS do
		local m = mods[name]
		local f = m and m[fn]
		if typeof(f) == "function" then
			local ok, err = pcall(f, ...)
			if not ok then
				warn(string.format("[Career] %s.%s failed: %s", name, fn, tostring(err)))
			end
		end
	end
end

-- The town -----------------------------------------------------------------------------------------

local seedRng = Random.new()
local building = false

local function newSeed(): number
	return seedRng:NextInteger(1, 999999)
end

-- Neighborhood.build into `root` with `seed`, refilling `out` in place. False if it failed.
local function buildTown(root: Folder, seed: number): boolean
	local hood = mods.Neighborhood
	if not hood or typeof(hood.build) ~= "function" then
		warn("[Career] no Neighborhood: base camp only")
		return false
	end
	local ok, err = pcall(hood.build, root, out, { seed = seed })
	if not ok then
		warn("[Career] Neighborhood.build failed: " .. tostring(err))
	end
	gs:SetAttribute("CareerTownSeed", if typeof(out.Seed) == "number" then out.Seed else seed)
	return ok
end

-- The town's share of the map (everything under the root but base camp, the loot and a heist's
-- own folder).
local SKIP_COUNT = { BaseCamp = true, Heist = true, CareerLoot = true }
local function townCounts(root: Instance): (number, number)
	local parts, lights = 0, 0
	for _, child in root:GetChildren() do
		if SKIP_COUNT[child.Name] then
			continue
		end
		for _, x in child:GetDescendants() do
			if x:IsA("BasePart") then
				parts += 1
			elseif x:IsA("Light") then
				lights += 1
			end
		end
	end
	return parts, lights
end

-- `fn` on every part but the town itself (its own lifecycle is destroy / build).
local function eachPart(fn: string, ...)
	for _, name in PARTS do
		if name == "Neighborhood" then
			continue
		end
		local m = mods[name]
		local f = m and m[fn]
		if typeof(f) == "function" then
			local ok, err = pcall(f, ...)
			if not ok then
				warn(string.format("[Career] %s.%s failed: %s", name, fn, tostring(err)))
			end
		end
	end
end

-- Tear the town down and build another (`seed`, or a fresh one), into the same `out`. Yields for
-- the build (a few seconds). Nobody should be out there: Session runs it with the crew at base,
-- behind the return fade. Returns { seed, parts, lights, secs } or nil and why not.
function Night.rebuildTown(seed: number?): ({ [string]: any }?, string?)
	local root = ctx.root
	local hood = mods.Neighborhood
	if not root or not root.Parent then
		return nil, "the map isn't built"
	end
	if building then
		return nil, "already rebuilding"
	end
	if not hood or typeof(hood.destroy) ~= "function" or typeof(hood.build) ~= "function" then
		-- (Without its own teardown there's no telling what of the terrain was the town's: leave it.)
		warn("[Career] Neighborhood.destroy missing: the town stays as it is")
		return nil, "Neighborhood.destroy missing"
	end
	building = true
	gs:SetAttribute("CareerTownBuilding", true)
	local t0 = os.clock()
	local s = if typeof(seed) == "number" then math.floor(seed) else newSeed()
	eachPart("clear")
	local ok, err = pcall(hood.destroy, root)
	if not ok then
		warn("[Career] Neighborhood.destroy failed: " .. tostring(err))
		-- (Its folders at least: the next town must not land on top of what's left of this one.)
		for _, name in { "Neighborhood", "Landmarks" } do
			local f = root:FindFirstChild(name)
			if f then
				f:Destroy()
			end
		end
	end
	local okP, pruned = pcall(Search.prune, SEARCH_GROUP)
	local built = buildTown(root, s)
	s = if typeof(out.Seed) == "number" then out.Seed else s
	pcall(Base.reground)
	eachPart("rebuild", out)
	root:SetAttribute("Parts", #root:GetDescendants()) -- (client/NightReady: a late joiner's target)
	gs:SetAttribute("CareerTownBuilding", nil)
	building = false
	local parts, lights = townCounts(root)
	local secs = os.clock() - t0
	print(
		string.format(
			"[Career] new town: seed %s%s, %d parts, %d lights, %d old doors dropped, %.2fs",
			tostring(s),
			if built then "" else " (build failed)",
			parts,
			lights,
			if okP then pruned else -1,
			secs
		)
	)
	return { seed = s, built = built, parts = parts, lights = lights, secs = secs }
end

function Night.townBusy(): boolean
	return building
end

function Night.build(game_, root: Folder)
	ctx.root = root
	local t0 = os.clock()
	buildTown(root, newSeed())
	local t1 = os.clock()
	local B = Base.build(root)
	ctx.base = B
	Upgrades.init(game_, ctx) -- (Game.CareerGear: there before the parts' init)
	each("init", game_, out, ctx)
	Session.init(game_, ctx, mods, Base, B, PARTS)
	-- Inside the truck or a house nothing outside sees you (Creatures.sheltered): the creatures,
	-- the teacher. Only in a career round.
	local C = mods.Creatures
	if C and typeof(C.sheltered) == "function" then
		local function shelter(at: Vector3, from: Vector3): boolean
			return gs:GetAttribute("Mode") == "Career" and C.sheltered(at, from)
		end
		if game_.Minions then
			game_.Minions.shelter = shelter
		end
		if game_.Monster then
			game_.Monster.shelter = shelter
		end
	end
	-- Where one goes to look at somewhere indoors from, and whether it heard that at all
	-- (Creatures.lookFrom: a spot outside, short of the wall; 2026-12-14).
	if C and typeof(C.lookFrom) == "function" and game_.Minions then
		game_.Minions.lookFrom = function(model: Model, pos: Vector3, radius: number?): (any, number?)
			if gs:GetAttribute("Mode") ~= "Career" then
				return nil
			end
			return C.lookFrom(model, pos, radius)
		end
	end
	print(
		string.format(
			"[Career] neighborhood %.2fs, base %.2fs · parts: %s",
			t1 - t0,
			os.clock() - t1,
			if #loadedNames > 0 then table.concat(loadedNames, ", ") else "none"
		)
	)
end

function Night.spawns(): { CFrame }
	return Session.spawns()
end

function Night.respawns(): { CFrame }
	return Session.respawns()
end

-- The teacher's profile out there (part D's Monsters.profile), or a plain one walking the woods.
function Night.monster()
	if not Config.Teacher then
		return { id = "Career", none = true } -- (he's out of the game: no body is built)
	end
	local m = mods.Monsters
	if m and typeof(m.profile) == "function" then
		local ok, p = pcall(m.profile)
		if ok and typeof(p) == "table" then
			return p
		end
		warn("[Career] Monsters.profile failed: " .. tostring(p))
	end
	local patrol = {}
	for _, w in (out.Wilds or {}) :: { any } do
		if typeof(w) == "table" and typeof(w.center) == "Vector3" then
			table.insert(patrol, w.center + Vector3.new(0, 5, 0))
		end
	end
	if #patrol == 0 then
		local o = Shared.Origin
		for _, off in { Vector3.new(-800, 7, -800), Vector3.new(800, 7, -800), Vector3.new(-800, 7, 600) } do
			table.insert(patrol, o + off)
		end
	end
	return {
		id = "Career",
		build = TeacherRig.build,
		spawn = patrol[1],
		patrol = patrol,
		attributes = TeacherRig.attributes(),
		lines = TeacherRig.lines(),
		chaseByEar = true,
		grabEscape = true,
		pacing = true,
	}
end
ctx.profile = Night.monster
ctx.rebuildTown = Night.rebuildTown
ctx.townBusy = Night.townBusy

function Night.reset(difficulty)
	Session.reset(difficulty)
	each("reset", difficulty)
end

function Night.start()
	Session.start()
end

function Night.stop()
	Session.stop()
	each("stop")
end

function Night.onPlayerDied(player: Player, position: Vector3?)
	if FreeCar then
		pcall(FreeCar.onPlayerDied, player)
	end
	each("onPlayerDied", player, position)
end

-- Round.leave: `player` heads back to camp mid-session ("Back to the lobby") while the crew carries
-- on. The career comes off them here (the last one out gets Night.stop's): the upgrades' stats
-- and MaxHealth, the computer, and their gear left lying about (theirs again: Storage.forgiveGear).
function Night.onPlayerLeft(player: Player)
	pcall(Session.playerLeft, player)
	pcall(Upgrades.clear, player)
	local St = mods.Storage
	if St and typeof(St.forgiveGear) == "function" then
		pcall(St.forgiveGear, player)
	end
	each("onPlayerLeft", player)
end

-- Round: attacked with a life to spare, you'd come to where you fell; in a career you wake in the
-- truck instead, as any catch (Session.respawns).
function Night.comeToAt(_player: Player, _at: Vector3): Vector3?
	return nil
end

function Night.onPlayerRespawned(player: Player)
	Session.onPlayerRespawned(player)
	each("onPlayerRespawned", player)
end

-- Everyone's caught with no lives left (server/Round, career only): the truck goes home early.
function Night.allOut()
	Session.allOut()
end

-- "Drive" requests: tables with a `career` field are the career mode's own (the job picker, the
-- shop computer, the parts' input); everything else is the car (FreeCar).
function Night.onRequest(player: Player, action: string, value: any)
	if typeof(value) == "table" and value.career ~= nil then
		if Session.onRequest(player, value) or Upgrades.onRequest(player, value) then
			return
		end
		for _, name in PARTS do
			local m = mods[name]
			if m and typeof(m.onRequest) == "function" then
				local ok, res = pcall(m.onRequest, player, value)
				if not ok then
					warn(string.format("[Career] %s.onRequest failed: %s", name, tostring(res)))
				elseif res == true then
					return
				end
			end
		end
		return
	end
	if FreeCar then
		FreeCar.onRequest(player, action, value)
	end
end

-- Studio helpers: `night career <sub> <arg>` (phase Base|Heist, clock 6:40, sell, coins 500, and
-- the parts' own subcommands), plus whatever the parts add to this table.
Night.debug = {}
local d = Night.debug
Upgrades.debug(d) -- (career gear all|reset)
require(script.Parent.Parent.Dodge).debug(d) -- (career dodge [state | roll | numbers]: server/Dodge, the engine's own)
require(script.Parent.Parent.Harm).debug(d) -- (career harm [state | mate on | mate off]: server/Harm, friendly fire)
each("debug", d)
-- (`night props [lit | dark | old] [kind,...] | go | clear | list`: every kind of furniture and
-- fitting stood in rows, Career/PropGallery. Loaded when asked for, like the loot's gallery.)
d.props = function(player: Player, what: any, arg: any): any
	return require(script.PropGallery).run(player, what, arg)
end
-- (`night career lab [stand | go <where> | clear]`: the research lab, Neighborhood/Lab, stood on
-- open ground in the town that's there. Career/LabSite, loaded when asked for.)
d.lab = function(player: Player, arg: any): any
	return require(script.LabSite).run(
		player,
		arg,
		{ root = ctx.root, out = out, mods = mods, phase = Session.phase() }
	)
end
-- (`night career casino [stand | go <where> | clear]`: the casino stood on open ground in the town
-- that is up, Career/CasinoStand. Loaded when asked for.)
d.casino = function(player: Player, what: any, arg: any): any
	return require(script.CasinoStand).run(player, what, arg, {
		root = ctx.root,
		out = out,
		phase = ctx.phase,
		refresh = function()
			eachPart("clear")
			eachPart("rebuild", out)
		end,
	})
end
-- (`night career looks ["old <kind,kind,...>" | new]`: for this Studio session, the kinds
-- Shared.CareerLooks keeps old (its OLD_PROPS), to see a look beside the build it replaced and to
-- time the two in one playtest: `old` keeps these and no others, `new` none, no word says what's
-- kept. The next `career town <seed>` builds by it. Only the kinds read as a piece is built
-- answer: the landmarks', the shops' and what stands outside (LandmarkLooks, ShopLooks,
-- OutLooks). A house's furniture is settled once, when the server starts, and base camp is not
-- rebuilt.)
d.looks = function(_player: Player, what: any): any
	local Looks = require(game:GetService("ReplicatedStorage").Shared.CareerLooks)
	local words = string.split(tostring(what or ""), " ")
	local verb = string.lower(words[1] or "")
	if verb == "old" or verb == "new" then
		table.clear(Looks.OLD_PROPS)
		if verb == "old" then
			for _, kind in string.split(words[2] or "", ",") do
				if kind ~= "" then
					Looks.OLD_PROPS[kind] = true
				end
			end
		end
	end
	local kept = {}
	for kind, on in Looks.OLD_PROPS do
		if on then
			table.insert(kept, kind)
		end
	end
	table.sort(kept)
	return string.format(
		"NEW_HOUSE_PROPS %s · kept old (%d): %s",
		tostring(Looks.NEW_HOUSE_PROPS),
		#kept,
		if #kept > 0 then table.concat(kept, ",") else "none"
	)
end
for _, name in PARTS do -- (a part's `debug` may be a table of helpers instead)
	local m = mods[name]
	if m and typeof(m.debug) == "table" then
		for k, f in m.debug do
			if d[k] == nil then
				d[k] = f
			end
		end
	end
end
-- (Shared's ORBITAL_STRIKE off: its part isn't loaded, and its command says why there's nothing.)
if not Shared.Orbit then
	d.orbit = function(): string
		return "ORBITAL_STRIKE is off"
	end
end
-- (Shared's MONSTER_MASK off: the same.)
if not Shared.Mask then
	d.mask = function(): string
		return "MONSTER_MASK is off: no mask in this build"
	end
end
local partsCareer = d.career -- (a part may have its own `career` dispatcher: it gets the rest)
d.career = function(player: Player, sub: any, arg: any): any
	local s = string.lower(tostring(sub or ""))
	local r = Session.debug(player, s, arg)
	if r ~= nil then
		return r
	end
	local f = d[s] or d["career_" .. s]
	if typeof(f) == "function" and f ~= d.career then
		return f(player, arg)
	end
	if typeof(partsCareer) == "function" then
		return partsCareer(player, sub, arg)
	end
	local names = {}
	for k in d do
		if k ~= "career" then
			table.insert(names, k)
		end
	end
	table.sort(names)
	return "career phase|clock|sell|coins|town · also: " .. table.concat(names, ", ")
end
d.state = function(): any
	return {
		Phase = gs:GetAttribute("CareerPhase"),
		Clock = gs:GetAttribute("CareerClock"),
		Heist = gs:GetAttribute("CareerHeist"),
		Nights = gs:GetAttribute("CareerNights"),
		TownSeed = gs:GetAttribute("CareerTownSeed"),
		Parts = table.concat(loadedNames, ", "),
		Map = (function()
			local keys = {}
			for k in out do
				table.insert(keys, tostring(k))
			end
			table.sort(keys)
			return table.concat(keys, ", ")
		end)(),
	}
end

return Night
