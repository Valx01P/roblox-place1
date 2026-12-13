-- ModuleScript → Server.Nights.Night4 (folder-module)
-- Night 4, Camp Sundown. A letter said the camp was reopening and wanted counselors by sundown.
-- Part 1 is the drive up the lake road in Dad's old wagon (free driving: the roads, the
-- roadside stops, the woods, the water if you're unlucky); Part 2 is the camp itself, on foot,
-- with SUNNY — the camp's mascot, a big man in a lifeguard's windbreaker under a cracked
-- papier-mâché sun — keeping the camp rules over the PA. Get the camp truck going and drive out.
--
--   Kit        shared builders + the OUT CONTRACT every map builder fills
--   World      terrain, lakes, creek, ridges, roads, boundary, the forest
--   Roadside   Part 1's stops: gas station, motel + diner, fire tower, RV park, bridges, gates
--   Camp       the camp: lodge, director's house, mess hall, cabins, infirmary, boathouse, barn,
--              chapel, docks, garage, the island memorial, the ranger station
--   Sunny      the killer's brain: the teacher's Night 4 profile hooks for Server.Monster (he keeps
--              to the camp: profile.territory, until the finale)
--   Rules      the PA's camp rules and how he enforces them (on his ground)
--   Dogs       feral camp dogs (guards) and boathouse rats (Game.Minions)
--   Pack       the woods dogs: the same dogs run wild, Attention's to send
--   Attention  the roads' attention director: torch / running / noise out there on foot (and the
--              car's lights and engine, a little) and the pack takes an interest (Night 1's woods)
--   Caches     boxes of rounds lying out at the stops and in the camp (Gun.ammoBox)
--   Bigfoot    the thing in the deep woods by the Forest Service wreck off the camp road (one,
--              once: a set-piece; its wreck holds the second pair of bolt cutters)
--   Gnomes     the director's lawn gnomes (and a pair by the cabins): they only move unwatched
--   Hazards    rotten planks, weak floorboards, twigs, tin cans, glass, wasps, deep water
--   Objectives stages, pickups, cars (Server.Vehicles.FreeCar), cutscenes, the escape

local Kit = require(script.Kit)
local World = require(script.World)
local Sunny = require(script.Sunny)
local Rules = require(script.Rules)
local Dogs = require(script.Dogs)
local Bigfoot = require(script.Bigfoot)
local Gnomes = require(script.Gnomes)
local Hazards = require(script.Hazards)
local Objectives = require(script.Objectives)
local Pack = require(script.Pack)
local Attention = require(script.Attention)
local Caches = require(script.Caches)
local Data = require(game:GetService("ReplicatedStorage").Shared.Nights.Night4)

local Night = {}

local CAP = 15200 -- build-time descendants; the round adds ~450 more (two cars, the launch, the cut-off pine, coins)

local map: { [string]: any } = {}
local Game: any = nil

local function builder(name: string, root: Folder, out)
	local mod = script:FindFirstChild(name)
	if not mod then
		warn("[Night4] missing builder " .. name)
		return
	end
	local t0 = os.clock()
	local ok, err = pcall(function()
		local m = require(mod) :: any
		m.build(root, out)
	end)
	if not ok then
		warn("[Night4] " .. name .. " failed: " .. tostring(err))
	end
	print(string.format("[Night4] %s %.2fs", name, os.clock() - t0))
end

function Night.build(game_, root: Folder)
	Game = game_
	local out = Kit.newOut(root)
	out.Paths = {}
	local t0 = os.clock()
	local stats = World.build(root, out)
	local t1 = os.clock()
	builder("Camp", root, out)
	builder("Roadside", root, out)
	builder("Bigfoot", root, out) -- (the wreck site; before World.finish so the trees keep off it)
	builder("Gnomes", root, out)
	local t2 = os.clock()
	-- (The client's generator loop looks for this name.)
	local gen = out.Parts.Generator
	if gen then
		gen.Name = "Generator"
	end
	game_.Survivors.registerLockers(out.Hides)
	Sunny.init(game_)
	Sunny.setNodes(out.Nodes)
	Dogs.define(game_)
	for name, mod in { Bigfoot = Bigfoot, Gnomes = Gnomes, Pack = Pack } do
		local ok, err = pcall(mod.define, game_)
		if not ok then
			warn("[Night4] " .. name .. ".define failed: " .. tostring(err))
		end
	end
	Objectives.init(game_, out)
	Hazards.init(game_, out, Objectives.inWater)
	Attention.build(game_, Night.debug, { stage = Objectives.stageName, map = out, inWater = Objectives.inWater })
	Caches.build(game_, root)
	local t3 = os.clock()
	local forest = World.finish(root, out, CAP)
	print(
		string.format(
			"[Night4] terrain %.2fs (hills %.2fs · %d, mountains %.2fs · %d, water %.2fs · %d chunks, roads %.2fs, %d ridge balls), buildings %.2fs, logic %.2fs, forest %.2fs (%d trees, %d cards, %d bushes; %d tries, %d rays; verges %.2fs, camp+shores %.2fs, cards %.2fs)",
			t1 - t0,
			stats.tHills or 0,
			stats.hills or 0,
			stats.tMountains or 0,
			stats.mountains or 0,
			stats.tWater or 0,
			stats.waterChunks or 0,
			stats.tRoads or 0,
			stats.ridge or 0,
			t2 - t1,
			t3 - t2,
			os.clock() - t3,
			forest.trees,
			forest.cards,
			forest.bushes,
			forest.tries or 0,
			forest.rays or 0,
			forest.tVerge or 0,
			forest.tMid or 0,
			forest.tCards or 0
		)
	)

	print(
		string.format(
			"[Night4] %d hiding places, %d searchables, %d notes, %d doors",
			#out.Hides,
			#out.Containers,
			#out.Notes,
			#out.Doors
		)
	)
	map = out
end

-- Everyone starts on the lake road beside Dad's wagon.
function Night.spawns(): { CFrame }
	local s = Data.Layout.Stops.Start
	local g = Kit.ground(s.pos.X, s.pos.Y)
	local f = Vector3.new(s.face.X, 0, s.face.Y)
	local right = Vector3.new(-f.Z, 0, f.X)
	local list = {}
	for _, off in { right * 6, -right * 6, right * 6 - f * 6, -right * 6 - f * 6 } do
		local at = g + off + Vector3.new(0, 3, 0)
		table.insert(list, CFrame.lookAt(at, at + f))
	end
	return list
end

function Night.respawns(): { CFrame }
	return Objectives.respawns()
end

function Night.onPlayerRespawned(player: Player)
	Objectives.onPlayerRespawned(player)
end

function Night.monster()
	return Sunny.profile()
end

function Night.reset(difficulty)
	Sunny.reset(difficulty)
	Rules.reset(difficulty)
	Pack.reset()
	Dogs.reset()
	Objectives.reset(difficulty)
	Caches.deal() -- (after Objectives' deal: Gun.scatter's boxes are in the containers by now)
	Hazards.reset(difficulty, Random.new())
	Attention.reset()
end

function Night.start()
	Objectives.start()
	Hazards.start()
end

function Night.stop()
	Attention.stop()
	Caches.clear()
	Hazards.stop()
	Objectives.stop() -- (also FreeCar.stopAll("Night4"))
	Rules.stop()
	Sunny.stop()
	Pack.reset()
	Dogs.reset()
end

function Night.onPlayerDied(player: Player, position: Vector3?)
	Hazards.onPlayerDied(player)
	Objectives.onPlayerDied(player, position) -- (FreeCar.onPlayerDied, then drops what they carried)
end

-- "Drive" requests: the radio here, everything else to FreeCar.
function Night.onRequest(player: Player, action: string, value: any)
	Objectives.onRequest(player, action, value)
end

Night.debug = Objectives.debug
Night.debug.hazards = function()
	return table.concat(Hazards.describe(), " · ")
end
Night.debug.map = function()
	local n = 0
	for _ in map.Parts or {} do
		n += 1
	end
	return string.format("%d named parts, %d respawns, %d rooms", n, #(map.Respawns or {}), #(map.Indoors or {}))
end

-- Studio: `enemy <Kind> [n] [dormant]` stands n of a Minions kind ~12 studs in front of you
-- (Bigfoot, Gnome, CampDog, WoodsDog, Rat; "dormant" gnomes stay lawn ornaments). They're
-- "Debug:" spawns: a woods dog trails whoever's near (Attention never sends or recalls it).
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true

local function groundAt(pos: Vector3): Vector3
	local ignore = {}
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(ignore, minions)
	end
	for _, pl in game:GetService("Players"):GetPlayers() do
		if pl.Character then
			table.insert(ignore, pl.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), groundParams)
	return if hit then hit.Position else pos - Vector3.new(0, 3, 0)
end

local debugSeq = 0

local KIND_NAMES = {
	bigfoot = "Bigfoot",
	gnome = "Gnome",
	gnomes = "Gnome",
	campdog = "CampDog",
	dog = "CampDog",
	dogs = "CampDog",
	rat = "Rat",
	rats = "Rat",
	woodsdog = "WoodsDog",
	wolf = "WoodsDog",
	pack = "WoodsDog",
}

Night.debug.enemy = function(p: Player, arg: any)
	local kind, n, dormant = "Bigfoot", 1, false
	if typeof(arg) == "table" then
		kind = tostring(arg.kind or arg[1] or kind)
		n = tonumber(arg.n or arg[2]) or n
		dormant = arg.dormant == true or arg[3] == "dormant"
	elseif typeof(arg) == "string" then
		local a, b, c = string.match(arg, "^%s*(%S+)%s*(%S*)%s*(%S*)")
		kind = a or kind
		n = tonumber(b) or n
		dormant = b == "dormant" or c == "dormant"
	elseif typeof(arg) == "number" then
		n = arg
	end
	kind = KIND_NAMES[string.lower(kind)] or kind
	n = math.clamp(math.floor(n), 1, 12)
	local c = p.Character
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then
		return "no character"
	end
	local look = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local side = Vector3.new(-look.Z, 0, look.X)
	local gap = if kind == "Bigfoot" then 9 else 3.5
	local made = 0
	for i = 1, n do
		local at =
			groundAt(r.Position + look * (if kind == "Bigfoot" then 18 else 12) + side * ((i - (n + 1) / 2) * gap))
		local cf = CFrame.lookAt(at, Vector3.new(r.Position.X, at.Y, r.Position.Z))
		local m
		if kind == "Gnome" then
			m = Gnomes.spawnAt(cf, dormant)
		else
			m = Game and Game.Minions.spawn(kind, cf)
		end
		if m then
			made += 1
			debugSeq += 1
			m:SetAttribute("SpawnId", "Debug:" .. debugSeq)
			m:SetAttribute("Home", at)
		end
	end
	if made == 0 then
		return "kinds: Bigfoot, Gnome [dormant], CampDog, WoodsDog, Rat"
	end
	return made .. " " .. kind
end
-- Wake both groups of gnomes (spawning them if Part 2 hasn't yet), and say where they are.
Night.debug.gnomes = function()
	Gnomes.spawnAll()
	Gnomes.wake("Lawn")
	Gnomes.wake("Cabins")
	return Gnomes.describe()
end
Night.debug.bigfoot = function()
	return Bigfoot.describe()
end
-- Stand on the camp road by the Forest Service wreck (it comes when you walk in on foot).
Night.debug.wreck = function(p: Player)
	return Bigfoot.debugTp(p)
end
-- Every woods dog out there and what it's doing (Attention's report: `attention`).
Night.debug.pack = function()
	return Pack.describe()
end
-- "night tactic charge | flank | flee | auto": what every woods dog and camp dog does on
-- spotting someone from now on (auto: the roll). No arg: what's set.
Night.debug.tactic = function(_p: Player, arg: any)
	return { woods = Pack.forceTactic(arg), camp = Dogs.forceTactic(arg) }
end
-- The boxes of rounds lying out this round ("deal": deal them again now).
Night.debug.rounds = function(_p: Player, arg: any)
	if string.lower(tostring(arg or "")) == "deal" then
		Caches.deal()
	end
	return Caches.describe()
end

return Night
