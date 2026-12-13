-- ModuleScript → Server.Nights.Night3.Objectives
-- Night 3's stages, as a player lives them. Built for a group: every stage has jobs to split up
-- for, and the heavy things want two pairs of hands (each has a slower, riskier way alone).
--
--   Bound    (after the opening cutscene) you wake tied to a post around the summoning pit.
--            Struggle free (three goes), or a friend cuts you loose in one.
--   Seal     the teacher rises from the pit (cutscene). Three SIGIL STONES: one lying somewhere in
--            the catacombs, one hidden in something you can search, one locked in the reliquary
--            cage in the ossuary (its key is in yet another container). Set them into the seal.
--   Grate    an iron grate behind the seal. One holds the WINCH while the others go through,
--            then someone jams it open with the beam from the far side. Alone: a slow crank,
--            and it only stays up for a few seconds once you let go.
--   Temple   up into the ruined temple. One HAMMER lies in the locked vestry (search the temple
--            for its key); with friends, more lie around. Several of you can pry the six planks
--            off the main doors at once (each is loud).
--            The bar is too heavy for one: LIFT BOTH ENDS together (alone: wedge one end up and
--            race to the other).
--   Island   (cutscene) out into the storm. The boat at the dock needs FUEL (FuelNeeded cans: lying
--            at the landmarks, hidden in containers, one in the padlocked locker on the dock), its
--            SPARK PLUG, buried with the lighthouse keeper in his tomb in the cliff graveyard (the
--            tomb's key is in a container somewhere on the island), and BAILING: it's half full of
--            rainwater (BailScoops scoops; two people bailing at once go twice as fast). Split up.
--   Engine   one keeps the PRIMER bulb squeezed while another pulls the CORD (alone: squeeze,
--            let go, pull before it drains). Every pull is heard across the island.
--   Escape   GET IN THE BOAT before it leaves. The shore candles go out one by one. The last one
--            aboard sees the boat pull away (cutscene).
--
-- Husks (Game.Minions) appear once each: nests that wake as you come near, ambushes on events,
-- one curled up in a container here and there. What's searchable and the loot: see Loot.
-- The living Choir (Cultists): masked ones kneeling at their prayers or walking their rooms, the
-- sexton (with the vestry key on his belt on half the rounds), one coming down when the first
-- cage is wrenched open, and the last of them down the path to the dock once the motor runs.
-- A few rats at the refectory's unfinished supper (Rats).
--
-- The HUD: every stage's objective line, a second line with the next clue, and markers on the
-- places that matter (never on hidden loot): refresh(), twice a second.
--
-- Never really safe: it follows a chase by ear, every loud job finished draws it from wherever it
-- is (Demon.drawTo), and it comes to listen at a hiding place someone stays in too long. While the
-- Choir has the island (doors open → the cord's first pull) it keeps to the temple and its
-- forecourt (Demon.setGround); out there the Choir searches for you instead (Attention).
--
-- What the HUD says is only ever what you could know: the opening (the boat, the barred temple,
-- the sealed stair), what you've seen (the seal, the cage, the doors, the boat, the tomb gate:
-- `known`, set as someone first comes near) and what you've read (the note by the doors, the
-- notice on the dock).
--
-- All along: lit candle circles are safe (it can't step into the light), but they burn down and
-- it snuffs the ones it's kept out of. Whoever carries a TINDERBOX can keep them lit for the
-- others, and a SALT POUCH pours a ring it can't cross for a few seconds: a real job while the
-- rest work. Anything you carry can be handed to a friend (hold G on them).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Night3)
local Kit = require(script.Parent.Kit)
local Wards = require(script.Parent.Wards)
local Demon = require(script.Parent.Demon)
local Coop = require(script.Parent.Coop)
local Husks = require(script.Parent.Husks)
local Cultists = require(script.Parent.Cultists)
local Rats = require(script.Parent.Rats)
local Loot = require(script.Parent.Loot)
local Hides = require(script.Parent.Hides)

local Objectives = {}

local gs = Net.gameState()
local Game
local data: { [string]: any }
local diff: { [string]: any } = Shared.Difficulty
local roundFolder: Folder
local token = 0
local stage = "None"

local GOLD = Color3.fromRGB(255, 204, 110)
local PALE = Color3.fromRGB(226, 222, 206)
local WARM = Color3.fromRGB(236, 214, 190) -- (the boat leaving: urgent, still quiet)

local REWARD = {
	Free = 3,
	Untie = 3,
	Sigil = 4,
	Seal = 8,
	Winch = 3,
	Prop = 4,
	Plank = 2,
	Bar = 4,
	Doors = 8,
	Fuel = 5,
	Plug = 5,
	Primer = 4,
	Engine = 8,
	Relight = 2,
	Bail = 4,
}

local ESCAPE_TEXT = "Out into the storm. Behind you, Blackwick's candles go out."

-- Round state
local bound: { [Player]: any } = {}
local struggles: { [Player]: number } = {}
local sigilsSet = 0
local planksOff = 0
local barLifted = false
local fuelIn = 0
local plugIn = false
local pulls = 0
local gratePropped = false
local escaping = false
local departed = false
local bailed = 0
local bailDone = false
local hammerFound = false
local awakened = false
local hinted: { [string]: boolean } = {}
local rider: Player? = nil -- the last one aboard, riding out with the boat
local skipCutscenes = false -- Studio testing (debug "cuts")
-- Proximity events this round: { pos, radius, fn, fired }.
local triggers: { { [string]: any } } = {}
local coinList: { BasePart } = {}
-- Where each hiding survivor would step out (sampled in runTriggers; see dropAll).
local hideExit: { [Player]: Vector3 } = {}
-- What the party has found out this round (the HUD only says what someone could know).
local known: { [string]: boolean } = {}
local sextonRound = false -- the vestry key is on the sexton's belt this round

-- Helpers ----------------------------------------------------------------------------------------

local function sfx(name: string, pos: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, pos, props)
end

local function notify(p: Player?, text: string, color: Color3?)
	Game.Nights.notify(p, text, color)
end

local function hintOnce(key: string, p: Player?, text: string, color: Color3?)
	local k = key .. (if p then p.UserId else "")
	if hinted[k] then
		return
	end
	hinted[k] = true
	notify(p, text, color)
end

local refresh: () -> ()

-- The stage's objective line, second line and markers all come from refresh() (see HUD below).
local function setStage(id: string)
	stage = id
	refresh()
end

local function alive(p: Player): boolean
	return Game.Survivors.isAlive(p)
end

local function rootOf(p: Player): BasePart?
	return Game.Survivors.root(p)
end

local function count(p: Player, item: string): number
	return Config.itemCount(p, item)
end

local function shuffle(list: { any }): { any }
	local t = table.clone(list)
	for i = #t, 2, -1 do
		local j = math.random(1, i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude

-- Characters, the monster and the husks: never the floor, never in the way of a dropped thing.
local function movers(): { Instance }
	local ignore: { Instance } = {}
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(ignore, minions)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local m = Game.Monster.model()
	if m then
		table.insert(ignore, m)
	end
	return ignore
end

-- The floor under a point (ignores characters, the monster and the husks).
local function floorAt(pos: Vector3): Vector3?
	floorParams.FilterDescendantsInstances = movers()
	local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), floorParams)
	-- (The sea's surface is no floor: a thing dropped there would bob on the waves forever.)
	if not hit or hit.Material == Enum.Material.Water then
		return nil
	end
	return hit.Position
end

-- Husks ----------------------------------------------------------------------------------------------
-- Nests and ambushes of the Choir's husks (see Husks). Never in every corridor: one nest in the
-- ossuary, a few behind the grate, ambushes while the doors are pried and the motor's pulled,
-- and two nests on the island.

local BF, TF = Shared.Layout.BF, Shared.Layout.TF

local function huskPoints(where: string): { Vector3 }
	if where == "Ossuary" then
		return { Kit.W(112, BF, 110), Kit.W(100, BF, 88) }
	elseif where == "Stair" then
		return { Kit.W(0, 6, 158), Kit.W(0, 8.5, 163), Kit.W(0, 11, 168) }
	elseif where == "Wings" then
		return { Kit.W(-50, TF, 72), Kit.W(41, TF, 78) }
	elseif where == "Sanctum" then
		return { Kit.W(-22, TF, 150), Kit.W(22, TF, 150) }
	elseif where == "Beach" then
		local land = data.Dock.Land
		return { land + Vector3.new(-9, 2, 1), land + Vector3.new(9, 2, 1) }
	elseif where == "Graves" then
		local out = {}
		for _, p in data.OpenGraves do
			table.insert(out, p + Vector3.new(0, 1, 0))
		end
		return out
	end
	-- An island landmark, by its fuel spot's name.
	for _, s in data.FuelSpots do
		if s.Place == where then
			return { s.CFrame.Position + Vector3.new(4, 2, 3), s.CFrame.Position + Vector3.new(-3, 2, 5) }
		end
	end
	return {}
end

-- Each nest or ambush happens once a round (Minions.spawnOnce), whatever sets it off.
local function husks(where: string, base: number, spread: number?)
	return Husks.spawn(huskPoints(where), Husks.scale(base), spread, "N3:" .. where)
end

local function batHint()
	hintOnce("Husks", nil, "Husks go down in two bat hits (2). Their shrieks carry.", GOLD)
end

-- Cutscenes -----------------------------------------------------------------------------------------
-- Short and in-engine (Game.Nights.cutscene): players freeze, the monster and the husks hold still.

local function cutscene(shots: { { [string]: any } }, opts: { [string]: any }?): number
	if skipCutscenes then
		return 0
	end
	return Game.Nights.cutscene(shots, opts)
end

local function look(from: Vector3, at: Vector3): CFrame
	return CFrame.lookAt(from, at)
end

-- The opening (about 30 s): why you're here and what you have to do. Out at sea, the boat at the
-- dock; up through the jungle to the Choir's barred temple; inside, rain through the broken roof
-- and a far-off bell; down the sanctum's stair to the chamber where they called it up; the ring
-- of empty robes; the pit; and you, tied to a post. Once everyone in the party has seen it (this
-- server), replays only show the last two shots.
local seenOpening: { [number]: boolean } = {}

local function openingShots(short: boolean?)
	local pit = data.PitCenter
	local W = Kit.W
	local boat = data.Boat.Home.Position
	local doors = data.Doors.Position
	local shots = {
		{
			from = look(boat + Vector3.new(-36, 15, -34), boat + Vector3.new(0, 2, 8)),
			to = look(boat + Vector3.new(-24, 9, -18), boat + Vector3.new(0, 2, 14)),
			time = 4.5,
			fadeIn = true,
			text = "Blackwick Isle. The summer's last boat is still at the dock.",
		},
		{
			from = look(W(28, 46, -74), doors + Vector3.new(0, 6, 0)),
			to = look(W(12, 34, -26), doors + Vector3.new(0, 4, 0)),
			time = 5.5,
			text = "Above the jungle, the Choir's temple. Barred from inside.",
		},
		{
			from = look(W(-12, TF + 10, 58), W(0, TF + 4, 96)),
			to = look(W(-7, TF + 7.5, 70), W(0, TF + 3, 104)),
			time = 4.5,
			sound = "N3Bell",
			volume = 0.4,
			text = "Each summer they read out the name of a visitor nobody would miss.",
		},
		{
			from = look(W(12, TF + 11, 136), W(0, TF - 2, 168)),
			to = look(W(5, TF + 7, 150), W(0, TF - 6, 176)),
			time = 4,
			text = "Under the temple, past a sealed stair, they called something up.",
		},
		{
			-- Low behind an empty robe at the pit's edge, in silhouette against the glowing sigil.
			from = look(W(17, BF + 1.7, 101.5), W(0, BF + 0.4, 97)),
			to = look(W(16, BF + 1.4, 104.5), W(0, BF + 0.4, 96)),
			time = 4,
			text = "It took all but a few of the Choir. The rest left only robes.",
		},
		{
			from = look(W(0, BF + 19, 73), pit + Vector3.new(0, 1, 0)),
			to = look(W(0, BF + 14, 79), pit + Vector3.new(0, 1, 0)),
			time = 3.5,
			text = "This summer, the name they read out was yours.",
		},
		{
			from = look(W(0, BF + 6.5, 82), pit),
			to = look(W(0, BF + 4.6, 88), pit),
			time = 4.5,
			shake = 0.006,
			fadeOut = true,
			text = "Get loose. Find the way up. The boat is the only way off.",
		},
	}
	if short then
		local last = { table.clone(shots[#shots - 1]), shots[#shots] }
		last[1].fadeIn = true
		last[1].time = 4.5
		return last
	end
	return shots
end

-- World items ------------------------------------------------------------------------------------

local ITEM_NAMES = {
	SigilStone = "Sigil Stone",
	Tinderbox = "Tinderbox",
	SaltPouch = "Salt Pouch",
	ClawHammer = "Claw Hammer",
	FuelCan = "Fuel Can",
	SparkPlug = "Spark Plug",
	Key_Reliquary = "Reliquary Key",
	Key_Vestry = "Vestry Key",
	Key_Tomb = "Tomb Key",
	Key_Locker = "Locker Key",
}

local function itemModel(item: string, cf: CFrame): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = item
	local main: BasePart
	local function deco(size, offset, color, mat, props)
		local p = Kit.part(m, size, cf * offset, color, mat, props)
		p.CanCollide = false
		return p
	end
	if item == "SigilStone" then
		main = deco(
			Vector3.new(1.3, 1.7, 0.45),
			CFrame.new(0, 0.85, 0) * CFrame.Angles(0.12, 0, 0.05),
			Color3.fromRGB(34, 30, 32),
			Enum.Material.Basalt
		)
		local glyph = Kit.deco(
			m,
			Vector3.new(0.7, 0.7, 0.05),
			main.CFrame * CFrame.new(0, 0.15, -0.24),
			Kit.C.Sigil,
			Enum.Material.Neon
		)
		Kit.deco(
			m,
			Vector3.new(0.1, 1.1, 0.05),
			main.CFrame * CFrame.new(0, 0.05, -0.25),
			Kit.C.Sigil,
			Enum.Material.Neon
		)
		local l = Instance.new("PointLight")
		l.Color = Kit.C.Sigil
		l.Range = 8
		l.Brightness = 0.9
		l.Parent = glyph
	elseif item == "Tinderbox" then
		main =
			deco(Vector3.new(1.3, 0.55, 0.85), CFrame.new(0, 0.28, 0), Color3.fromRGB(92, 64, 40), Enum.Material.Wood)
		deco(
			Vector3.new(1.34, 0.12, 0.89),
			CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, 0.08),
			Color3.fromRGB(70, 48, 30),
			Enum.Material.Wood
		)
		deco(
			Vector3.new(0.5, 0.3, 0.35),
			CFrame.new(1.1, 0.15, 0.2),
			Color3.fromRGB(120, 120, 116),
			Enum.Material.Slate
		)
		deco(
			Vector3.new(0.7, 0.12, 0.25),
			CFrame.new(-1.1, 0.06, -0.2) * CFrame.Angles(0, 0.6, 0),
			Kit.C.Iron,
			Enum.Material.Metal
		)
	elseif item == "SaltPouch" then
		main =
			deco(Vector3.new(1.4, 1.4, 1.4), CFrame.new(0, 0.6, 0), Color3.fromRGB(170, 156, 128), Enum.Material.Fabric)
		main.Shape = Enum.PartType.Ball
		deco(
			Vector3.new(0.5, 0.6, 0.6),
			CFrame.new(0, 1.35, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(150, 136, 110),
			Enum.Material.Fabric
		).Shape =
			Enum.PartType.Cylinder
		deco(Vector3.new(1.8, 0.06, 1.2), CFrame.new(0.6, 0.03, 0.5), Kit.C.Salt, Enum.Material.Salt)
	elseif item == "ClawHammer" then
		main =
			deco(Vector3.new(2.2, 0.26, 0.26), CFrame.new(0, 0.14, 0), Color3.fromRGB(110, 82, 54), Enum.Material.Wood)
		main.Shape = Enum.PartType.Cylinder
		deco(Vector3.new(0.4, 0.34, 1.1), CFrame.new(1.15, 0.18, 0), Kit.C.Iron, Enum.Material.Metal)
		deco(
			Vector3.new(0.3, 0.3, 0.6),
			CFrame.new(1.15, 0.2, 0.75) * CFrame.Angles(0.5, 0, 0),
			Kit.C.Iron,
			Enum.Material.Metal
		)
	elseif string.sub(item, 1, 4) == "Key_" then
		-- An old iron key on a scrap of red ribbon (so it can be seen at all).
		deco(
			Vector3.new(1.2, 0.04, 0.5),
			CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0.7, 0),
			Color3.fromRGB(120, 24, 20),
			Enum.Material.Fabric
		)
		main = deco(
			Vector3.new(1.1, 0.12, 0.12),
			CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0.2, 0),
			Kit.C.Iron,
			Enum.Material.Metal
		)
		deco(
			Vector3.new(0.12, 0.45, 0.45),
			CFrame.new(-0.6, 0.1, -0.1) * CFrame.Angles(0, 0.2, 0),
			Kit.C.Iron,
			Enum.Material.Metal
		).Shape =
			Enum.PartType.Cylinder
		deco(
			Vector3.new(0.12, 0.14, 0.3),
			CFrame.new(0.45, 0.1, 0.18) * CFrame.Angles(0, 0.2, 0),
			Kit.C.Iron,
			Enum.Material.Metal
		)
	elseif item == "SparkPlug" then
		-- On an oily rag, so it can be seen at all.
		deco(
			Vector3.new(1.6, 0.05, 1.3),
			CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0.4, 0),
			Color3.fromRGB(110, 40, 30),
			Enum.Material.Fabric
		)
		main = deco(
			Vector3.new(0.3, 1, 0.3),
			CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(226, 222, 210),
			Enum.Material.Glass
		)
		deco(
			Vector3.new(0.46, 0.36, 0.46),
			CFrame.new(-0.25, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Kit.C.Iron,
			Enum.Material.Metal
		)
		deco(
			Vector3.new(0.18, 0.4, 0.18),
			CFrame.new(-0.6, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(150, 150, 150),
			Enum.Material.Metal
		)
	else -- FuelCan
		main =
			deco(Vector3.new(1.5, 1.9, 0.8), CFrame.new(0, 0.95, 0), Color3.fromRGB(150, 30, 26), Enum.Material.Metal)
		deco(Vector3.new(0.9, 0.18, 0.18), CFrame.new(0, 2.05, 0), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
		deco(Vector3.new(0.18, 0.3, 0.18), CFrame.new(-0.4, 1.95, 0), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
		deco(Vector3.new(0.18, 0.3, 0.18), CFrame.new(0.4, 1.95, 0), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
		deco(Vector3.new(0.3, 0.35, 0.3), CFrame.new(0.55, 2, 0), Color3.fromRGB(180, 150, 40), Enum.Material.Metal)
		deco(Vector3.new(1.52, 0.5, 0.82), CFrame.new(0, 1, 0), Color3.fromRGB(120, 24, 20), Enum.Material.Metal)
	end
	m.PrimaryPart = main
	m.Parent = roundFolder
	return m, main
end

local onPickup: { [string]: (Player, number) -> () } = {}

-- A pickup lying in the world: hold E to take it (`n` of the item).
local function spawnItem(item: string, cf: CFrame, n: number?): (Model, ProximityPrompt)
	local m, main = itemModel(item, cf)
	local prompt = Kit.prompt(main, "Take", ITEM_NAMES[item] or item, 0.4, 7)
	local taken = false
	prompt.Triggered:Connect(function(p)
		if taken or not alive(p) then
			return
		end
		taken = true
		m:Destroy()
		Game.Items.give(p, item, n or 1)
		sfx("N3Pickup", main.Position, { Volume = 0.9 })
		if onPickup[item] then
			onPickup[item](p, n or 1)
		end
	end)
	return m, prompt
end

local function spawnCoins(points: { Vector3 }, n: number)
	for _, pos in shuffle(points) do
		if n <= 0 then
			break
		end
		n -= 1
		-- Lying flat on whatever is under the spot (nothing hovers on Blackwick).
		local floor = floorAt(pos + Vector3.new(0, 0.5, 0)) or pos
		local coin = Instance.new("Part")
		coin.Name = "Coin"
		coin.Shape = Enum.PartType.Cylinder
		coin.Size = Vector3.new(0.16, 1.1, 1.1)
		coin.CFrame = CFrame.new(floor + Vector3.new(0, 0.08, 0))
			* CFrame.Angles(0, math.random() * 6, math.rad(90) + (math.random() - 0.5) * 0.1)
		coin.Color = Color3.fromRGB(214, 170, 60)
		coin.Material = Enum.Material.Foil
		coin.Reflectance = 0.15
		coin.Anchored = true
		coin.CanCollide = false
		coin.Parent = roundFolder
		CollectionService:AddTag(coin, "Coin")
		-- (Picked up by walking over or reaching for it: see runTriggers.)
		table.insert(coinList, coin)
	end
end

local function collectCoins()
	for i = #coinList, 1, -1 do
		local coin = coinList[i]
		if not coin.Parent then
			table.remove(coinList, i)
			continue
		end
		for _, p in Game.Survivors.alivePlayers() do
			local r = rootOf(p)
			if r then
				local d = coin.Position - r.Position
				if Vector2.new(d.X, d.Z).Magnitude < 3.4 and math.abs(d.Y) < 4.5 then
					coin:Destroy()
					table.remove(coinList, i)
					Game.Round.reward(p, Config.Rewards.Coin, "Coin")
					break
				end
			end
		end
	end
end

-- Where something goes when there's no floor under the spot it was dropped (the sea, the void, a
-- body that's gone): back where it's still needed and can be reached at this stage. The sigil
-- stones and the cage key only ever matter in the basement (the stair up may still be sealed);
-- the boat's parts and the island's keys wash up at the dock.
local BASEMENT_ITEMS = { SigilStone = true, Key_Reliquary = true }
local ISLAND_ITEMS = { FuelCan = true, SparkPlug = true, Key_Tomb = true, Key_Locker = true }
local ON_ISLAND = { Island = true, Engine = true, Escape = true }
local EARLY = { None = true, Bound = true, Seal = true, Grate = true }

local function fallbackSpot(item: string, pos: Vector3?): Vector3
	local basement = BASEMENT_ITEMS[item] or EARLY[stage]
	local island = ISLAND_ITEMS[item]
		or (not basement and ON_ISLAND[stage] and (pos == nil or Demon.zoneOf(pos) == "Island"))
	local spot = if island
		then data.Dock.Land
		elseif basement then data.PitCenter + Vector3.new(0, 0, -4)
		else data.StairTop or data.PitCenter
	return floorAt(spot + Vector3.new(0, 1, 0)) or spot
end

-- Drop everything a player carried where they fell.
local function dropAll(p: Player, pos: Vector3?)
	-- Someone who quits while hiding is still down under the heap of robes (below the floor):
	-- drop it all where they'd have stepped out. (Survivors may already have pulled them out of
	-- the hiding spot by now, hence the last sample.)
	local hiding = Game.Survivors.lockerOf(p)
	pos = if hiding then hiding.Exit.Position else hideExit[p] or pos
	hideExit[p] = nil
	local at = pos and floorAt(pos)
	for _, item in Shared.ItemOrder do
		local n = count(p, item)
		if n > 0 then
			Game.Items.take(p, item, n)
			local spot = at or fallbackSpot(item, pos)
			local jitter = Vector3.new(math.random() * 2 - 1, 0, math.random() * 2 - 1) * 1.5
			spawnItem(item, CFrame.new(spot + jitter) * CFrame.Angles(0, math.random() * 6, 0), n)
		end
	end
end

-- Held props ---------------------------------------------------------------------------------

local function registerProps()
	local Items = Game.Items
	Items.registerProp("SigilStone", function(character, hand)
		local _, part = Items.prop(character, "SigilStone", hand, CFrame.new(0, -0.55, -0.15))
		part("Stone", Vector3.new(0.75, 0.95, 0.25), CFrame.new(), Color3.fromRGB(34, 30, 32), Enum.Material.Basalt)
		part("Glyph", Vector3.new(0.4, 0.4, 0.05), CFrame.new(0, 0.1, -0.14), Kit.C.Sigil, Enum.Material.Neon)
	end)
	Items.registerProp("Tinderbox", function(character, hand)
		local _, part = Items.prop(character, "Tinderbox", hand, CFrame.new(0, -0.5, -0.1))
		part("Box", Vector3.new(0.75, 0.32, 0.5), CFrame.new(), Color3.fromRGB(92, 64, 40), Enum.Material.Wood)
		part(
			"Flint",
			Vector3.new(0.3, 0.2, 0.2),
			CFrame.new(0.2, 0.25, 0),
			Color3.fromRGB(120, 120, 116),
			Enum.Material.Slate
		)
	end)
	Items.registerProp("SaltPouch", function(character, hand)
		local _, part = Items.prop(character, "SaltPouch", hand, CFrame.new(0, -0.7, 0))
		part(
			"Sack",
			Vector3.new(0.9, 0.9, 0.9),
			CFrame.new(),
			Color3.fromRGB(170, 156, 128),
			Enum.Material.Fabric,
			Enum.PartType.Ball
		)
		part(
			"Neck",
			Vector3.new(0.3, 0.4, 0.4),
			CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(150, 136, 110),
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
	end)
	Items.registerProp("ClawHammer", function(character, hand)
		local _, part = Items.prop(character, "ClawHammer", hand, CFrame.new(0, -0.2, 0) * Items.UP)
		part(
			"Handle",
			Vector3.new(1.7, 0.2, 0.2),
			CFrame.new(0.45, 0, 0),
			Color3.fromRGB(110, 82, 54),
			Enum.Material.Wood,
			Enum.PartType.Cylinder
		)
		part("Head", Vector3.new(0.32, 0.3, 0.9), CFrame.new(1.3, 0, 0.05), Kit.C.Iron, Enum.Material.Metal)
		part(
			"Claw",
			Vector3.new(0.24, 0.24, 0.5),
			CFrame.new(1.3, 0, 0.6) * CFrame.Angles(0.5, 0, 0),
			Kit.C.Iron,
			Enum.Material.Metal
		)
	end)
	for id in ITEM_NAMES do
		if string.sub(id, 1, 4) == "Key_" then
			Items.registerProp(id, function(character, hand)
				local _, part = Items.prop(character, id, hand, CFrame.new(0, -0.4, -0.1))
				part("Shank", Vector3.new(0.12, 0.75, 0.12), CFrame.new(), Kit.C.Iron, Enum.Material.Metal)
				part(
					"Bow",
					Vector3.new(0.1, 0.32, 0.32),
					CFrame.new(0, 0.45, 0) * CFrame.Angles(0, math.rad(90), 0),
					Kit.C.Iron,
					Enum.Material.Metal,
					Enum.PartType.Cylinder
				)
				part("Bit", Vector3.new(0.1, 0.16, 0.24), CFrame.new(0, -0.3, 0.12), Kit.C.Iron, Enum.Material.Metal)
			end)
		end
	end
	Items.registerProp("SparkPlug", function(character, hand)
		local _, part = Items.prop(character, "SparkPlug", hand, CFrame.new(0, -0.45, -0.1))
		part(
			"Porcelain",
			Vector3.new(0.22, 0.6, 0.22),
			CFrame.new(0, 0.2, 0),
			Color3.fromRGB(226, 222, 210),
			Enum.Material.Glass
		)
		part("Hex", Vector3.new(0.3, 0.22, 0.3), CFrame.new(0, -0.15, 0), Kit.C.Iron, Enum.Material.Metal)
	end)
	Items.registerProp("FuelCan", function(character, hand)
		local _, part = Items.prop(character, "FuelCan", hand, CFrame.new(0, -0.95, 0))
		part(
			"Can",
			Vector3.new(0.55, 1.4, 1.1),
			CFrame.new(0, -0.1, 0),
			Color3.fromRGB(150, 30, 26),
			Enum.Material.Metal
		)
		part(
			"Grip",
			Vector3.new(0.15, 0.15, 0.6),
			CFrame.new(0, 0.7, 0),
			Color3.fromRGB(40, 40, 40),
			Enum.Material.Metal
		)
	end)
end

-- Salt: a ring at your feet the teacher can't cross (or snuff) for a few seconds.
local function pourSalt(p: Player)
	local r = rootOf(p)
	if not r or count(p, "SaltPouch") <= 0 then
		return
	end
	local at = floorAt(r.Position)
	if not at then
		return
	end
	local here = Wards.at(at, 0)
	if here and here.kind == "Salt" then
		notify(p, "There's salt here already.", PALE)
		return
	end
	Game.Items.take(p, "SaltPouch", 1)
	Wards.salt(at, 5.5, 14)
	sfx("N3Salt", at, { Volume = 1.2 })
	Game.Noise.emit(at, 18, "Salt", p)
	local left = count(p, "SaltPouch")
	notify(
		p,
		if left > 0
			then string.format("Salt ring. It holds a few seconds. (%d left)", left)
			else "Your last handful of salt.",
		PALE
	)
end

-- Bound -------------------------------------------------------------------------------------------

local function dropRopes(post)
	for i, rope in post.Ropes do
		local home = post.RopeHome[i]
		local target = CFrame.new(home.Position.X, data.PitCenter.Y + 0.15, home.Position.Z)
			* CFrame.Angles(0, math.random() * 6, 0)
		TweenService:Create(
			rope,
			TweenInfo.new(0.35 + i * 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ CFrame = target }
		):Play()
	end
	post.Prompt.Enabled = false
	post.Prompt:SetAttribute("Bound", nil)
	post.Prompt.ObjectText = "Bonds"
end

local function resetRopes(post)
	for i, rope in post.Ropes do
		rope.CFrame = post.RopeHome[i]
	end
	post.Prompt.Enabled = false
end

local startSeal: () -> ()

local function anyBound(): boolean
	for p in bound do
		if p.Parent and alive(p) then
			return true
		end
	end
	return false
end

local function awaken(delaySeconds: number)
	if awakened then
		return
	end
	awakened = true
	local my = token
	task.delay(delaySeconds, function()
		if my ~= token then
			return
		end
		Game.Nights.feed("Something stirs in the pit...")
		sfx("N3Rise", data.PitCenter + Vector3.new(0, 3, 0), { Volume = 2.4, RollOffMaxDistance = 400 })
		Demon.awaken()
		local pit = data.PitCenter
		cutscene({
			{
				from = look(Kit.W(11, BF + 2.2, 84), pit + Vector3.new(0, 3, 0)),
				to = look(Kit.W(8, BF + 3.2, 88), pit + Vector3.new(0, 8, 0)),
				time = 5.5,
				fov = 55,
				shake = 0.012,
				fadeOut = true,
				text = "He rises from the pit. He's been waiting for you.",
			},
		})
	end)
end

local function free(p: Player, by: Player?)
	local post = bound[p]
	if not post then
		return
	end
	bound[p] = nil
	struggles[p] = nil
	dropRopes(post)
	Game.Survivors.freeze(p, false)
	if by and by ~= p then
		Game.Round.reward(by, REWARD.Untie, "Untied a friend")
		notify(by, "You cut " .. p.DisplayName .. " loose.", PALE)
		notify(p, by.DisplayName .. " cut you loose.", PALE)
	else
		Game.Round.reward(p, REWARD.Free, "Struggled free")
	end
	sfx("N3Struggle", post.Stand.Position, { Volume = 1.1, PlaybackSpeed = 1.15 })
	hintOnce("Circles", p, "Candles burn in rings around the chamber. The Choir knelt inside them.", PALE)
	if stage == "Bound" then
		startSeal()
	end
	if not anyBound() then
		awaken(5)
	end
end

local function bindPlayers()
	local taken = {}
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r then
			local best, bestD = nil, math.huge
			for _, post in data.Posts do
				local d = (post.Stand.Position - r.Position).Magnitude
				if d < bestD and not taken[post] then
					best, bestD = post, d
				end
			end
			if best and bestD < 12 then
				taken[best] = true
				bound[p] = best
				struggles[p] = 0
				p.Character:PivotTo(best.Stand)
				Game.Survivors.freeze(p, true)
				best.Prompt.Enabled = true
				-- (The client words it "Struggle free" for you and "Cut loose" for everyone else.)
				best.Prompt:SetAttribute("Bound", p.UserId)
				best.Prompt.ObjectText = p.DisplayName
				Net.Event:FireClient(p, "Night3", "Look", data.PitCenter + Vector3.new(0, 2, 0))
				notify(p, "You're tied to a post. Hold E to struggle free.", GOLD)
			end
		end
	end
	for _, post in data.Posts do
		if not taken[post] then
			dropRopes(post)
		end
	end
end

-- Seal ---------------------------------------------------------------------------------------------

local function sealText(): string
	return string.format("Set the SIGIL STONES in the seal behind the altar (%d/%d)", sigilsSet, diff.SigilsNeeded or 3)
end

-- One lies loose; the others are in a container and in the reliquary cage (see Loot).
local function spawnSigils()
	local need = math.max(1, (diff.SigilsNeeded or 3) - 2)
	local used = {}
	local picked = 0
	for pass = 1, 2 do
		for _, s in shuffle(data.SigilSpots) do
			if picked >= need then
				break
			end
			if not used[s] and (pass == 2 or not used[s.Room]) then
				used[s] = true
				used[s.Room] = true
				picked += 1
				spawnItem("SigilStone", s.CFrame)
			end
		end
	end
end

local startGrate: () -> ()
local startTemple: () -> ()

local function openSeal()
	local seal = data.Seal
	seal.Prompt.Enabled = false
	for _, s in seal.Sockets do
		s.Color = Kit.C.Sigil
		s.Material = Enum.Material.Neon
	end
	for _, c in seal.Carving do
		c.Color = Color3.fromRGB(255, 120, 60)
	end
	local pos = seal.Part.Position
	sfx("N3SealOpen", pos, { Volume = 2.2, RollOffMaxDistance = 500 })
	Game.Noise.emit(pos, 220, "Seal")
	Demon.drawTo(pos)
	local my = token
	task.delay(1.2, function()
		if my ~= token then
			return
		end
		local info = TweenInfo.new(4.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local down = CFrame.new(0, -12.4, 0)
		TweenService:Create(seal.Part, info, { CFrame = seal.Home * down }):Play()
		for _, s in seal.Sockets do
			TweenService:Create(s, info, { CFrame = s.CFrame * down }):Play()
		end
		for _, c in seal.Carving do
			TweenService:Create(c, info, { CFrame = c.CFrame * down }):Play()
		end
		task.wait(4.6)
		if my == token then
			seal.Part.CanCollide = false
			startGrate()
		end
	end)
end

local function setSigils(p: Player)
	local have = count(p, "SigilStone")
	local need = (diff.SigilsNeeded or 3) - sigilsSet
	if need <= 0 then
		return
	end
	if have <= 0 then
		notify(p, "Three hollows. You need the SIGIL STONES.", PALE)
		return
	end
	local n = math.min(have, need)
	Game.Items.take(p, "SigilStone", n)
	for i = sigilsSet + 1, sigilsSet + n do
		local s = data.Seal.Sockets[i]
		if s then
			s.Color = Color3.fromRGB(150, 30, 24)
			s.Material = Enum.Material.Neon
		end
	end
	sigilsSet += n
	Game.Round.reward(p, REWARD.Sigil * n, "Sigil stone")
	sfx("N3Sigil", data.Seal.Part.Position, { Volume = 1.4 })
	Game.Noise.emit(data.Seal.Part.Position, 40, "Sigil", p)
	if sigilsSet >= (diff.SigilsNeeded or 3) then
		Game.Nights.feed(p.DisplayName .. " set the last sigil stone. The seal opens.")
		-- (also covers nobody ever having been freed: don't skip the stage)
		setStage("Seal")
		for _, q in Game.Survivors.alivePlayers() do
			Game.Round.reward(q, REWARD.Seal, "Opened the seal")
		end
		openSeal()
	else
		Game.Nights.feed(
			string.format("%s set a sigil stone (%d/%d).", p.DisplayName, sigilsSet, diff.SigilsNeeded or 3)
		)
		setStage("Seal")
	end
end

startSeal = function()
	if stage ~= "Bound" then
		return
	end
	setStage("Seal")
	local my = token
	task.delay(4, function()
		if my == token then
			hintOnce("Search", nil, "Hold E to search urns, chests, shrouds. Searching makes noise.", GOLD)
		end
	end)
end

-- Grate --------------------------------------------------------------------------------------------
-- Behind the seal an iron grate bars the stair. Hold the winch and it rises; let go and it
-- slams. With a friend there, one holds while the others pass and jam it open with the beam on
-- the far side. Alone, the crank is slow, but the pawl holds it up for a few seconds once you
-- let go: time to run under it.

local grateHold
local grateValue: NumberValue
local grateTween: Tween?

local function grateApply(frac: number)
	local g = data.Grate
	g.Model:PivotTo(g.Home * CFrame.new(0, g.Lift * frac, 0))
	g.Wheel:PivotTo(g.WheelHome * CFrame.Angles(-frac * math.pi * 5, 0, 0))
	g.Block.CanCollide = frac < 0.6
end

local function grateTo(frac: number, seconds: number, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	if grateTween then
		grateTween:Cancel()
	end
	local tw = TweenService:Create(
		grateValue,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, dir or Enum.EasingDirection.InOut),
		{ Value = frac }
	)
	grateTween = tw
	tw:Play()
	return tw
end

local function grateAlone(p: Player?): boolean
	return Coop.alone(data.Grate.Drum.Position, p)
end

local function grateText(): string
	if Coop.aliveCount() <= 1 then
		return "Crank the WINCH by the seal. Let go, and the grate drops in seconds."
	end
	return "One HOLDS THE WINCH by the seal. The rest go under and jam the grate."
end

-- Past the grate: up the stair tunnel beyond it, or already in the temple.
local function pastGrate(pos: Vector3): boolean
	if Demon.zoneOf(pos) == "Temple" then
		return true
	end
	local l = pos - Shared.Layout.Origin
	return math.abs(l.X) < 6.5 and l.Z > data.Grate.Z + 1.2 and l.Z < 186 and l.Y > Shared.Layout.BF - 3
end

local function slam()
	local g = data.Grate
	local tw = grateTo(0, 0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local my = token
	tw.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and my == token then
			sfx("N3GrateSlam", g.Position, { Volume = 1.8, PlaybackSpeed = 0.8, RollOffMaxDistance = 360 })
			Game.Noise.emit(g.Position, 150, "Grate")
		end
	end)
end

local function propGrate(p: Player)
	local g = data.Grate
	if gratePropped or not grateHold.up or not alive(p) then
		return
	end
	gratePropped = true
	g.BeamPrompt.Enabled = false
	g.WinchPrompt.Enabled = false
	grateTo(1, 0.3)
	TweenService:Create(
		g.Beam,
		TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = g.BeamProp, Size = g.BeamPropSize }
	):Play()
	sfx("N3Plank", g.Position, { Volume = 1.4, PlaybackSpeed = 0.6 })
	Game.Noise.emit(g.Position, 60, "Prop", p)
	Game.Round.reward(p, REWARD.Prop, "Jammed the grate")
	Game.Nights.feed(p.DisplayName .. " jammed the grate open.")
	notify(nil, "The grate is jammed open. Everyone through.", GOLD)
end

local function setupGrate()
	local g = data.Grate
	grateValue = Instance.new("NumberValue")
	grateValue.Name = "GrateLift"
	grateValue.Parent = script
	grateValue.Changed:Connect(grateApply)
	local winch = Kit.prompt(g.Grip, "Hold the winch", "Iron Grate", nil, 8)
	winch.Enabled = false
	g.WinchPrompt = winch
	local beamPrompt = Kit.prompt(g.Beam, "Jam it open", "Beam", 1, 7)
	beamPrompt.Enabled = false
	g.BeamPrompt = beamPrompt
	beamPrompt.Triggered:Connect(propGrate)
	grateHold = Coop.hold(winch, {
		lift = function(p)
			return if grateAlone(p) then 4.5 else 1.6
		end,
		grace = function(p)
			return if grateAlone(p) then 6 else 0.5
		end,
		canHold = function()
			-- From the grate stage on, anyone left in the basement can still winch their way out.
			return not gratePropped and stage ~= "Bound" and stage ~= "Seal" and stage ~= "None"
		end,
		onBegin = function(p, lift)
			if not grateHold.up then
				grateTo(1, lift)
			end
			sfx("N3Winch", g.Drum.Position, { Volume = 1.3, PlaybackSpeed = if lift > 3 then 0.8 else 1 })
			Game.Noise.emit(g.Drum.Position, if lift > 3 then 120 else 70, "Winch", p)
			if lift > 3 then
				hintOnce("WinchAlone", p, "It's so heavy... keep cranking.", PALE)
			end
		end,
		onEnd = function(p, still)
			if still or gratePropped then
				return
			end
			if grateHold.up then
				-- Alone: the pawl holds it, sinking slowly. With friends around: it's going to slam.
				if grateAlone(p) then
					grateTo(0.8, 6, Enum.EasingStyle.Linear)
				end
			else
				grateTo(0, 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end,
		onUp = function(p)
			beamPrompt.Enabled = true
			if grateAlone(p) then
				notify(p, "The pawl catches. Let go and you have seconds. RUN.", GOLD)
			else
				notify(p, "Hold it! Someone jam it open with the beam.", GOLD)
				for _, q in Game.Survivors.alivePlayers() do
					if q ~= p then
						notify(q, p.DisplayName .. " is holding the grate. Go under and jam it open!", GOLD)
					end
				end
			end
		end,
		onDown = function()
			if gratePropped then
				return
			end
			beamPrompt.Enabled = false
			slam()
		end,
	})
end

local function resetGrate()
	local g = data.Grate
	gratePropped = false
	if grateTween then
		grateTween:Cancel()
		grateTween = nil
	end
	grateValue.Value = 0
	grateApply(0)
	g.Beam.CFrame = g.BeamHome
	g.Beam.Size = g.BeamSize
	g.WinchPrompt.Enabled = false
	g.BeamPrompt.Enabled = false
end

startGrate = function()
	if stage ~= "Seal" then
		return
	end
	setStage("Grate")
	-- (Not the temple yet: it can't get past the grate either.)
	Demon.setZones({ "Basement" })
	data.Grate.WinchPrompt.Enabled = true
	husks("Stair", 2, 1)
	task.delay(4, function()
		if stage == "Grate" then
			notify(nil, "Past the grate, up the stair, something hums.", PALE)
		end
	end)
	notify(
		nil,
		if Coop.aliveCount() <= 1
			then "Behind the seal: an iron grate. Its winch is beside the seal."
			else "Behind the seal: an iron grate. One holds it, another goes through.",
		GOLD
	)
	local my = token
	task.spawn(function()
		while my == token and stage == "Grate" do
			for _, p in Game.Survivors.alivePlayers() do
				local r = rootOf(p)
				if r and pastGrate(r.Position) then
					for holder in grateHold.holders do
						if holder ~= p then
							Game.Round.reward(holder, REWARD.Winch, "Held the grate")
						end
					end
					Game.Nights.feed(p.DisplayName .. " made it past the grate.")
					startTemple()
					return
				end
			end
			task.wait(0.4)
		end
	end)
end

-- Temple -------------------------------------------------------------------------------------------

local function templeText(): string
	if planksOff >= (diff.PlanksNeeded or 6) then
		if Coop.aliveCount() <= 1 then
			return "Lift one end of the bar till it wedges, then the other, quick."
		end
		return "The bar's too heavy for one. LIFT BOTH ENDS at once."
	end
	local hammer = hammerFound
	for _, p in Game.Survivors.alivePlayers() do
		hammer = hammer or Game.Items.has(p, "ClawHammer")
	end
	if hammer then
		return string.format(
			"Pry the planks off the MAIN DOORS (%d/%d). Each one is loud.",
			planksOff,
			diff.PlanksNeeded or 6
		)
	end
	return string.format(
		"Pry the planks off the MAIN DOORS (%d/%d). You need something to pry with.",
		planksOff,
		diff.PlanksNeeded or 6
	)
end

local startIsland: () -> ()

startTemple = function()
	if stage ~= "Seal" and stage ~= "Grate" then
		return
	end
	setStage("Temple")
	Demon.setZones({ "Basement", "Temple" })
	Cultists.startTemple()
	for _, pl in data.Doors.Planks do
		pl.Prompt.Enabled = pl.Part.Parent ~= nil and not pl.Off
	end
end

-- The bar: one hold point at each end. Each end rises while held; both up at once and it's off.
local barEnds: { any } = {}
local barVals: { NumberValue } = {}
local barTweens: { Tween? } = {}

local function barApply()
	if barLifted then
		return
	end
	local d = data.Doors
	local l, r = barVals[1].Value * 1.8, barVals[2].Value * 1.8
	d.Bar.CFrame = d.BarHome * CFrame.new(0, (l + r) / 2, 0) * CFrame.Angles(0, 0, math.atan2(r - l, 14))
end

local function barTo(i: number, frac: number, seconds: number, style: Enum.EasingStyle?)
	local old = barTweens[i]
	if old then
		old:Cancel()
	end
	local tw = TweenService:Create(
		barVals[i],
		TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ Value = frac }
	)
	barTweens[i] = tw
	tw:Play()
end

local function barAlone(p: Player?): boolean
	return Coop.alone(data.Doors.Position, p, 40)
end

local function openDoors()
	local d = data.Doors
	barLifted = true
	-- The hammers only ever had the planks to do: off the hotbar.
	for _, q in Game.Survivors.alivePlayers() do
		local n = Config.itemCount(q, "ClawHammer")
		if n > 0 then
			Game.Items.take(q, "ClawHammer", n)
		end
	end
	for i, e in barEnds do
		e.Prompt.Enabled = false
		local tw = barTweens[i]
		if tw then
			tw:Cancel()
		end
	end
	sfx("N3DoorsOpen", d.Position, { Volume = 2.4, RollOffMaxDistance = 700 })
	Game.Noise.emit(d.Position, 260, "Doors")
	cutscene({
		{
			from = look(Kit.W(4, TF + 7, 54), Kit.W(0, TF + 6, 39)),
			to = look(Kit.W(2, TF + 6, 47), Kit.W(0, TF + 5, 38)),
			time = 4.5,
			text = "The bar falls. The doors give.",
		},
		{
			from = look(Kit.W(0, TF + 9, 30), Kit.W(0, 6, -140)),
			to = look(Kit.W(0, TF + 13, 22), Kit.W(0, 4, -190)),
			time = 4,
			fadeOut = true,
			text = "Outside: the storm, the jungle, and below, the dock.",
		},
	})
	TweenService:Create(
		d.Bar,
		TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ CFrame = d.BarHome * CFrame.new(1.5, -11.6, 1.2) * CFrame.Angles(0.3, 0.4, math.rad(80)) }
	):Play()
	local my = token
	task.delay(0.9, function()
		if my ~= token then
			return
		end
		d.Block.CanCollide = false
		for _, leaf in d.Leaves do
			-- Swung on each client (server/Motion): a slow, smooth groan open.
			local open = leaf.Closed * CFrame.Angles(0, math.rad(-leaf.Side * 100), 0)
			Game.Motion.move(leaf.Model, open, 3.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
		task.wait(1.5)
		if my == token then
			startIsland()
		end
	end)
end

local function pryPlank(p: Player, pl)
	if pl.Off or stage ~= "Temple" then
		return
	end
	known.doors = true
	if not Game.Items.has(p, "ClawHammer") then
		notify(p, "Nailed tight. You need something to pry it with.", PALE)
		refresh()
		return
	end
	pl.Off = true
	pl.Prompt.Enabled = false
	planksOff += 1
	local part = pl.Part
	sfx(
		"N3Plank",
		part.Position,
		{ Volume = 1.6, PlaybackSpeed = 0.9 + math.random() * 0.25, RollOffMaxDistance = 300 }
	)
	Game.Noise.emit(part.Position, 90, "Plank", p)
	Game.Round.reward(p, REWARD.Plank, "Plank")
	TweenService:Create(part, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = CFrame.new(
			part.Position.X + (math.random() - 0.5) * 6,
			data.Doors.Position.Y - 4.6,
			part.Position.Z + 2 + math.random() * 2
		) * CFrame.Angles(0, math.random() * 6, math.rad(90)),
	}):Play()
	part.CanCollide = false
	if planksOff == 2 then
		husks("Wings", 2)
	elseif planksOff == 5 then
		husks("Sanctum", 1)
	end
	if planksOff >= (diff.PlanksNeeded or 6) then
		Demon.drawTo(part.Position)
		for _, e in barEnds do
			e.Prompt.Enabled = true
		end
		Game.Nights.feed(p.DisplayName .. " pried off the last plank.")
		notify(
			nil,
			if Coop.aliveCount() <= 1
				then "The last plank is off. Now the bar: it's heavy."
				else "The last plank is off. Now the bar: too heavy for one. An end each.",
			GOLD
		)
	end
	setStage("Temple")
end

-- Island and the boat ---------------------------------------------------------------------------

local function fuelNeed(): number
	return diff.FuelNeeded or 3
end

local function bailNeed(): number
	return diff.BailScoops or 0
end

local function boatNeeds(): string
	local need = {}
	if fuelIn < fuelNeed() then
		table.insert(need, string.format("FUEL (%d/%d)", fuelIn, fuelNeed()))
	end
	if not plugIn then
		table.insert(need, "its SPARK PLUG")
	end
	if not bailDone then
		table.insert(need, string.format("BAILING OUT (%d/%d)", bailed, bailNeed()))
	end
	return table.concat(need, ", ")
end

local function islandText(): string
	if not known.boat then
		return "Get down to the boat at the DOCK, on the south shore."
	end
	return "Fix the boat at the dock: " .. boatNeeds() .. "."
end

local function anyoneHolds(item: string): boolean
	for _, p in Game.Survivors.alivePlayers() do
		if Config.itemCount(p, item) > 0 then
			return true
		end
	end
	return false
end

-- The second line: the next clue for whatever's least obvious (only what someone could know: the
-- notice nailed up on the dock, the name over the tomb gate, a key's tag).
local function islandSide(): string?
	if not known.boat then
		return nil
	end
	if not plugIn then
		if anyoneHolds("SparkPlug") then
			return "Screw the spark plug into the motor."
		elseif anyoneHolds("Key_Tomb") then
			return "The key tagged MARROW: the keeper's tomb, up at the cliff graveyard."
		elseif known.tomb then
			local keyAt = Loot.keyPlace("Key_Tomb")
			return if keyAt
				then "Marrow's tomb is locked. Its key: " .. keyAt .. "."
				else "Marrow's tomb is locked. Its key must be somewhere on the island."
		elseif known.notice then
			return "The plug's buried with old Marrow, up at the cliff graveyard behind the temple."
		end
		return "Someone took her spark plug. There's a notice nailed up on the dock."
	elseif fuelIn < fuelNeed() then
		if known.locker and not Loot.lockerUnlocked() and not anyoneHolds("Key_Locker") then
			local keyAt = Loot.keyPlace("Key_Locker")
			return if keyAt
				then "Fuel's hidden in huts, crates, chests. The dock locker's key: " .. keyAt .. "."
				else "Her fuel's hidden around the island: huts, crates, chests. The dock locker is padlocked."
		end
		return "Her fuel's hidden around the island: huts, crates, chests."
	elseif not bailDone then
		return "Bail her out: hold E on the tin in the boat. Two bail twice as fast."
	end
	return nil
end

local primerHold

local function engineText(): string
	local need = diff.CordPulls or 3
	if Coop.aliveCount() <= 1 then
		return string.format("Squeeze the PRIMER (hold R), let go, then pull the CORD fast (%d/%d).", pulls, need)
	end
	return string.format("One squeezes the PRIMER (hold R), another pulls the CORD (%d/%d).", pulls, need)
end

startIsland = function()
	if stage == "Island" or stage == "Engine" or stage == "Escape" then
		return
	end
	setStage("Island")
	Demon.setZones({ "Temple", "Island" })
	-- The island is the Choir's now (Attention): it keeps to the temple and the forecourt until
	-- the motor's cord is pulled.
	Demon.setGround(true)
	Game.Nights.feed("The temple doors are open.")
	data.Boat.FixPrompt.Enabled = true
	data.Boat.BailPrompt.Enabled = not bailDone
end

-- The boat motors away from the dock (carrying whoever rides it).
local function sail()
	local b = data.Boat
	local my = token
	local seat = b.Home:ToObjectSpace(b.Seat)
	task.spawn(function()
		local t0 = os.clock()
		local home = b.Home
		while my == token and os.clock() - t0 < 26 do
			local t = os.clock() - t0
			local dist = 6 * t + 1.6 * t * t
			local sway = math.sin(t * 1.3) * 0.05
			local cf = home
				* CFrame.new(math.sin(t * 0.3) * t, math.sin(t * 2.1) * 0.25, -dist)
				* CFrame.Angles(math.rad(-4), 0, sway)
			b.Model:PivotTo(cf)
			local r = rider
			if r and r.Character then
				r.Character:PivotTo(cf * seat)
			end
			RunService.Heartbeat:Wait()
		end
	end)
end

local function depart()
	if departed then
		return
	end
	departed = true
	escaping = false
	Game.Nights.setTimer(0)
	local b = data.Boat
	b.Board.Enabled = false
	-- Anyone still ashore is left to it (for good: nobody gets back up on an island with no boat,
	-- and anyone waiting to stays down).
	Game.Round.lastCall()
	for _, p in Game.Survivors.alivePlayers() do
		Game.Nights.feed(p.DisplayName .. " was left behind on Blackwick Isle.")
		Game.Survivors.ripApart(p)
	end
	sail()
	local my = token
	task.delay(4, function()
		if my == token then
			Game.Round.checkEnd(true)
		end
	end)
end

-- The last one aboard rides the boat out (cutscene) before the round ends; anyone earlier escapes
-- at once (the camera follows the boat).
local function board(p: Player)
	if not escaping or departed or not alive(p) then
		return
	end
	local b = data.Boat
	-- Everyone still in it counts, including a friend who was caught and is about to get back
	-- up: the boat waits for them (until the timer runs out), it doesn't leave them stranded.
	local others = 0
	for _, q in Players:GetPlayers() do
		if q ~= p and Game.Round.inPlay(q) then
			others += 1
		end
	end
	if others > 0 or skipCutscenes then
		Game.Nights.escape(p, b.Model, ESCAPE_TEXT, "N3Engine")
		local waiting = false
		for _, q in Players:GetPlayers() do
			if Game.Round.inPlay(q) then
				waiting = true
				break
			end
		end
		if not waiting then
			task.delay(1.5, depart)
		elseif #Game.Survivors.alivePlayers() == 0 then
			notify(nil, "The boat's waiting... but not for long.", WARM)
		end
		return
	end
	departed = true
	escaping = false
	Game.Nights.setTimer(0)
	b.Board.Enabled = false
	rider = p
	Game.Survivors.freeze(p, true)
	if p.Character then
		p.Character:PivotTo(b.Seat)
	end
	sail()
	local hull = b.Model.PrimaryPart
	local total = cutscene({
		{
			from = b.Home * CFrame.new(-13, 6, 12),
			to = b.Home * CFrame.new(-11, 5, 3),
			focus = hull,
			time = 3.5,
			text = "Past the end of the dock. Out into the storm.",
		},
		{
			-- From the end of the dock: the boat's lamp shrinking into the storm.
			from = b.Home * CFrame.new(-5, 6, 9),
			to = b.Home * CFrame.new(-3, 7.5, 6),
			focus = hull,
			time = 4,
			fadeOut = true,
			text = "Behind you, the island goes dark. Nothing follows. Not yet.",
		},
	})
	local my = token
	task.delay(math.max(0.2, total - 0.25), function()
		if my == token and alive(p) then
			rider = nil
			Game.Nights.escape(p, b.Model, ESCAPE_TEXT, "N3Engine")
		end
	end)
end

local function startEscape()
	if escaping or departed then
		return
	end
	escaping = true
	local b = data.Boat
	b.Engine.Playing = true
	for _, l in b.Lamp:GetChildren() do
		if l:IsA("Light") then
			l.Enabled = true
		end
	end
	b.Lamp.Material = Enum.Material.Neon
	b.Board.Enabled = true
	setStage("Escape")
	Demon.setGround(false)
	Game.Monster.setEnraged(true)
	Game.Monster.hunt(data.Dock.Land)
	Game.Noise.emit(b.Motor.Position, 600, "Engine")
	-- The offering is leaving the island: the last of the Choir come down the path.
	Cultists.dock(data.Dock.Land, Kit.W(-3, 0, -160))
	local my = token
	-- The shore candles go out, one by one.
	task.spawn(function()
		local list = {}
		for _, w in Wards.list do
			if w.zone == "Island" and w.lit then
				table.insert(list, w)
			end
		end
		table.sort(list, function(a, c)
			return (a.pos - data.Dock.Land).Magnitude > (c.pos - data.Dock.Land).Magnitude
		end)
		for _, w in list do
			task.wait(3.5)
			if my ~= token or departed then
				return
			end
			Wards.extinguish(w, "Escape")
		end
	end)
	task.spawn(function()
		local remaining = diff.EscapeTime or 45
		while remaining > 0 and my == token and not departed do
			Game.Nights.setTimer(remaining, true)
			if remaining == 15 then
				notify(nil, "The boat is leaving.", WARM)
			end
			task.wait(1)
			remaining -= 1
		end
		if my == token and not departed then
			depart()
		end
	end)
end

local function startEngine()
	if stage ~= "Island" then
		return
	end
	local b = data.Boat
	b.FixPrompt.Enabled = false
	b.CordPrompt.Enabled = true
	b.PrimerPrompt.Enabled = true
	setStage("Engine")
	notify(
		nil,
		if Coop.aliveCount() <= 1
			then "Fuelled, plugged, bailed. Prime it and pull the cord."
			else "Fuelled, plugged, bailed. One squeezes the primer (R), one pulls the cord (E).",
		GOLD
	)
end

-- Fuel, plug and bailing all done: on to the motor.
local function checkBoat()
	if stage == "Island" and fuelIn >= fuelNeed() and plugIn and bailDone then
		startEngine()
	else
		refresh()
	end
end

-- The bilge water drains as it's bailed (the bilge part shrinks down into the hull).
local function setBilge()
	local b = data.Boat
	local left = if bailNeed() > 0 then 1 - math.clamp(bailed / bailNeed(), 0, 1) else 0
	local h = math.max(0.05, b.BilgeSize.Y * left)
	b.Bilge.Size = Vector3.new(b.BilgeSize.X, h, b.BilgeSize.Z)
	b.Bilge.CFrame = b.Model:GetPivot() * b.BilgeHome * CFrame.new(0, -(b.BilgeSize.Y - h) / 2, 0)
	b.Bilge.Transparency = if left <= 0.02 then 1 else 0.2
end

-- One scoop over the side (each hold of the prompt; two people bailing go twice as fast).
local function bail(p: Player)
	if stage ~= "Island" or bailDone or not alive(p) then
		return
	end
	local b = data.Boat
	bailed += 1
	sfx("N3Pour", b.Bilge.Position, { Volume = 1.2, PlaybackSpeed = 0.5 + math.random() * 0.15 })
	Game.Noise.emit(b.Bilge.Position, 45, "Bail", p)
	setBilge()
	if bailed >= bailNeed() then
		bailDone = true
		b.BailPrompt.Enabled = false
		Game.Round.reward(p, REWARD.Bail, "Bailed out the boat")
		Game.Nights.feed(p.DisplayName .. " bailed out the boat.")
		Demon.drawTo(b.Motor.Position)
		checkBoat()
		return
	end
	if bailed == 1 then
		hintOnce("Bail", nil, "Every scoop splashes. It carries a long way.", PALE)
	end
	refresh()
end

-- Someone's down at the boat: now everyone knows what she needs.
local function seeBoat(p: Player?)
	if known.boat then
		return
	end
	known.boat = true
	if stage == "Island" then
		notify(p, "The boat. Her tank's dry, the spark plug's gone, and she's half full of rainwater.", PALE)
		if p then
			Game.Nights.feed(p.DisplayName .. " reached the boat.")
		end
	end
	refresh()
end

local function fixBoat(p: Player)
	if stage ~= "Island" then
		return
	end
	seeBoat(p)
	local b = data.Boat
	local did = false
	local have = count(p, "FuelCan")
	if fuelIn < fuelNeed() and have > 0 then
		local n = math.min(have, fuelNeed() - fuelIn)
		Game.Items.take(p, "FuelCan", n)
		fuelIn += n
		did = true
		Game.Round.reward(p, REWARD.Fuel * n, "Fuel")
		sfx("N3Pour", b.Tank.Position, { Volume = 1.2, PlaybackSpeed = 0.8 })
		Game.Noise.emit(b.Tank.Position, 30, "Fuel", p)
		Game.Nights.feed(
			if fuelIn >= fuelNeed()
				then p.DisplayName .. " filled the boat's tank."
				else string.format("%s poured in fuel (%d/%d).", p.DisplayName, fuelIn, fuelNeed())
		)
		if fuelIn >= fuelNeed() then
			Demon.drawTo(b.Tank.Position)
		end
	end
	if not plugIn and Game.Items.has(p, "SparkPlug") then
		Game.Items.take(p, "SparkPlug", 1)
		plugIn = true
		did = true
		local s = b.Socket
		-- (The socket's +Y points out of the motor's side.)
		Kit.part(
			b.Model,
			Vector3.new(0.22, 0.7, 0.22),
			s.CFrame * CFrame.new(0, 0.32, 0),
			Color3.fromRGB(226, 222, 210),
			Enum.Material.Glass,
			{ CanCollide = false, Name = "FittedPlug" }
		)
		Game.Round.reward(p, REWARD.Plug, "Spark plug")
		sfx("Click", s.Position, { Volume = 1.1, PlaybackSpeed = 0.7 })
		Game.Nights.feed(p.DisplayName .. " screwed in the spark plug.")
	end
	if not did then
		notify(p, "The boat still needs " .. boatNeeds() .. ".", PALE)
		return
	end
	checkBoat()
end

local function pullCord(p: Player)
	if stage ~= "Engine" or escaping or departed then
		return
	end
	local b = data.Boat
	if not data.BeachAmbush then
		data.BeachAmbush = true
		husks("Beach", 2)
		notify(nil, "Husks, crawling up out of the surf.", PALE)
		-- The motor wakes the whole island: up at the temple, it steps out into the rain.
		if Demon.ground() then
			Demon.setGround(false)
			sfx("N3Rise", data.Doors.Position + Vector3.new(0, 4, -10), {
				Volume = 2.4,
				PlaybackSpeed = 0.8,
				RollOffMode = Enum.RollOffMode.InverseTapered,
				RollOffMaxDistance = 900,
			})
			task.delay(2, function()
				if escaping or stage == "Engine" then
					notify(nil, "Up at the temple, something answers the motor.", PALE)
				end
			end)
		end
	end
	if primerHold.holders[p] then
		notify(p, "You can't prime and pull at once.", PALE)
		return
	end
	Game.Noise.emit(b.Motor.Position, 140, "Cord", p)
	if pulls == 0 then
		Demon.drawTo(b.Motor.Position)
	end
	if not primerHold.up then
		sfx("N3Cord", b.Motor.Position, { Volume = 1.3, PlaybackSpeed = 0.62 })
		notify(
			p,
			if Coop.alone(b.Motor.Position, p)
				then "It splutters, dry. Squeeze the PRIMER first (hold R)."
				else "It splutters, dry. Someone must squeeze the PRIMER (hold R) as you pull.",
			PALE
		)
		return
	end
	pulls += 1
	if pulls >= (diff.CordPulls or 3) then
		b.CordPrompt.Enabled = false
		b.PrimerPrompt.Enabled = false
		sfx("N3Cord", b.Motor.Position, { Volume = 1.6, PlaybackSpeed = 1.1 })
		Game.Round.reward(p, REWARD.Engine, "Started the engine")
		for holder in primerHold.holders do
			Game.Round.reward(holder, REWARD.Primer, "Primed the motor")
		end
		Game.Nights.feed(p.DisplayName .. " got the motor running!")
		startEscape()
	else
		sfx("N3Cord", b.Motor.Position, { Volume = 1.5, PlaybackSpeed = 0.85 + pulls * 0.05 })
		notify(p, if pulls == 1 then "It coughs... and dies. Again!" else "Almost... again!", PALE)
		refresh()
	end
end

-- Relighting ------------------------------------------------------------------------------------------

local function relight(p: Player, w)
	if not w or w.lit or not alive(p) then
		return
	end
	if not Game.Items.has(p, "Tinderbox") then
		notify(p, "Cold wax. You need a TINDERBOX to light it.", PALE)
		return
	end
	Wards.light(w)
	sfx("N3Ignite", w.pos + Vector3.new(0, 2, 0), { Volume = 1.2 })
	Game.Noise.emit(w.pos, 16, "Ignite", p)
	Game.Round.reward(p, REWARD.Relight, "Relit a circle")
end

-- Lifecycle --------------------------------------------------------------------------------------------

local function resetMap()
	for _, post in data.Posts do
		resetRopes(post)
	end
	local seal = data.Seal
	seal.Part.CFrame = seal.Home
	seal.Part.CanCollide = true
	seal.Prompt.Enabled = true
	for i, s in seal.Sockets do
		s.CFrame = data.SocketHome[i]
		s.Color = Kit.C.Niche
		s.Material = Enum.Material.SmoothPlastic
	end
	for i, c in seal.Carving do
		c.CFrame = data.CarvingHome[i]
		c.Color = Kit.C.Sigil
	end
	local d = data.Doors
	for _, leaf in d.Leaves do
		Game.Motion.snap(leaf.Model, leaf.Closed)
	end
	for i, e in barEnds do
		local tw = barTweens[i]
		if tw then
			tw:Cancel()
		end
		barVals[i].Value = 0
		e.Prompt.Enabled = false
	end
	d.Bar.CFrame = d.BarHome
	d.Block.CanCollide = true
	for _, pl in d.Planks do
		pl.Off = false
		pl.Part.CFrame = pl.Home
		pl.Part.CanCollide = true
		pl.Prompt.Enabled = false
	end
	local b = data.Boat
	b.Model:PivotTo(b.Home)
	b.Engine.Playing = false
	for _, l in b.Lamp:GetChildren() do
		if l:IsA("Light") then
			l.Enabled = false
		end
	end
	b.Lamp.Material = Enum.Material.Glass
	b.Board.Enabled = false
	b.FixPrompt.Enabled = false
	b.CordPrompt.Enabled = false
	b.PrimerPrompt.Enabled = false
	b.BailPrompt.Enabled = false
	b.Bulb.Size = b.BulbSize
	local fitted = b.Model:FindFirstChild("FittedPlug")
	if fitted then
		fitted:Destroy()
	end
	resetGrate()
	Coop.reset()
end

-- Events -------------------------------------------------------------------------------------------
-- Things that happen when someone first comes near (checked twice a second), and the tomb.

local function trigger(pos: Vector3, radius: number, fn: (Player) -> ())
	table.insert(triggers, { pos = pos, radius = radius, fn = fn, fired = false })
end

-- A nest gives itself away first: from the edge of the landmark you hear the hymn, hummed low
-- somewhere ahead in the dark (NEST_HEAR). Come closer (55) and it stops dead; a breath later,
-- they come.
local NEST_HEAR = 100
local function nestNear(where: string, n: number)
	for _, s in data.FuelSpots do
		if s.Place == where then
			local at = s.CFrame.Position
			local key = "N3Nest:" .. where
			trigger(at, NEST_HEAR, function()
				Net.Event:FireAllClients(
					"SfxStart",
					key,
					"N3HuskHum",
					at + Vector3.new(0, 1.5, 0),
					{ Volume = 0.6, PlaybackSpeed = 0.82, RollOffMaxDistance = NEST_HEAR + 15, MaxTime = 30 }
				)
			end)
			trigger(at, 55, function()
				Net.Event:FireAllClients("SfxStop", key)
				local my = token
				task.delay(0.9, function()
					if my == token then
						husks(where, n)
					end
				end)
			end)
			return
		end
	end
end

local function setupTriggers(roll: Random)
	table.clear(triggers)
	-- Three of the island's landmarks have a nest this round.
	local places = { "the fisherman's shack", "the bell stones", "the wreck", "the watchtower", "the village" }
	for _, where in places do
		Net.Event:FireAllClients("SfxStop", "N3Nest:" .. where) -- (last round's hum, if it's still going)
	end
	for i = #places, 2, -1 do
		local j = roll:NextInteger(1, i)
		places[i], places[j] = places[j], places[i]
	end
	for i = 1, 3 do
		nestNear(places[i], if places[i] == "the village" or places[i] == "the wreck" then 2 else 1)
	end
	trigger(data.Village, 42, function(p)
		local bell = data.Root:FindFirstChild("VillageBell", true)
		if bell then
			sfx("N3Bell", bell.Position, { Volume = 1.3, PlaybackSpeed = 0.8, RollOffMaxDistance = 260 })
		end
		task.delay(1.2, function()
			if alive(p) then
				notify(p, "The bell rings once. Nobody is near it.", PALE)
			end
		end)
	end)
	trigger(data.Graveyard, 36, function(p)
		sfx("N3ThunderNear", data.Graveyard + Vector3.new(0, 40, 0), { Volume = 1.6, RollOffMaxDistance = 600 })
		notify(p, "Two of the graves have been dug open. From below.", PALE)
	end)
end

local function posOf(x: any): Vector3?
	if typeof(x) == "Vector3" then
		return x
	elseif typeof(x) == "Instance" then
		if x:IsA("Model") then
			return x:GetPivot().Position
		elseif x:IsA("BasePart") then
			return x.Position
		end
	end
	return nil
end

-- What someone has come near enough to see for themselves (the HUD's clues wait on these).
local function learn(p: Player, at: Vector3)
	local function near(x: any, d: number): boolean
		local q = posOf(x)
		return q ~= nil and (q - at).Magnitude < d
	end
	if not known.seal and near(data.Seal.Part, 12) then
		known.seal = true
	end
	if not known.cage and near(data.Reliquary.Door, 14) then
		known.cage = true
	end
	if not known.doors and stage == "Temple" and near(data.Doors.Position, 16) then
		known.doors = true
	end
	if not known.boat and ON_ISLAND[stage] and near(data.Boat.Motor, 16) then
		seeBoat(p)
	end
	if not known.tomb and near(data.TombGate.Position, 14) then
		known.tomb = true
	end
	if not known.locker and near(data.Locker.Body, 10) then
		known.locker = true
	end
end

-- The first husk to come for someone: how they go down (not before anyone's met one).
local function watchHusks()
	if hinted.Husks then
		return
	end
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		if m:GetAttribute("Minion") == "Husk" and m:GetAttribute("MinionState") == "Chase" then
			batHint()
			return
		end
	end
end

local function runTriggers(my: number)
	local beat = 0
	while my == token do
		beat += 1
		if beat % 2 == 0 then
			refresh()
		end
		collectCoins()
		watchHusks()
		for _, p in Game.Survivors.alivePlayers() do
			local spot = Game.Survivors.lockerOf(p)
			hideExit[p] = if spot then spot.Exit.Position else nil
			local r = rootOf(p)
			if r then
				learn(p, r.Position)
			end
		end
		-- (All of them are out on the island: the catacombs run right under the village.)
		for _, t in if ON_ISLAND[stage] then triggers else {} do
			if not t.fired then
				for _, p in Game.Survivors.alivePlayers() do
					local r = rootOf(p)
					if r and (r.Position - t.pos).Magnitude < t.radius then
						t.fired = true
						task.spawn(t.fn, p)
						break
					end
				end
			end
		end
		task.wait(0.25)
	end
end

local function onLootEvent(name: string, p: Player)
	if name == "Tomb" then
		Game.Nights.feed(p.DisplayName .. " opened the keeper's tomb.")
		sfx("N3Bones", data.Graveyard, { Volume = 1.6, PlaybackSpeed = 0.7, RollOffMaxDistance = 200 })
		Game.Noise.emit(data.Graveyard, 80, "Tomb", p)
		Demon.drawTo(data.Graveyard)
		local my = token
		task.delay(2.5, function()
			if my ~= token then
				return
			end
			notify(nil, "Something is clawing up out of the open graves.", PALE)
			husks("Graves", 2, 1)
		end)
	end
end

-- HUD ------------------------------------------------------------------------------------------------
-- The objective line, the second line (gs "SideObjective": the next clue) and the markers, for the
-- stage as it stands right now. Markers point at places (the seal, the cage, the winch, the vestry
-- door, the main doors, the boat, the graveyard), never at loot lying hidden somewhere.

local TITLES = {
	Bound = "THE OFFERING",
	Seal = "THE SEAL",
	Grate = "THE GRATE",
	Temple = "THE TEMPLE",
	Island = "THE ISLAND",
	Engine = "THE MOTOR",
	Escape = "GET IN THE BOAT",
}

local function anyoneHas(item: string): boolean
	for _, p in Game.Survivors.alivePlayers() do
		if count(p, item) > 0 then
			return true
		end
	end
	return false
end

local function objective(): (string, string?, { any })
	local where = {}
	if stage == "Bound" then
		return if #Game.Nights.participants() > 1
			then "Struggle free (hold E, 3 times). Once free, cut friends loose in one go."
			else "Struggle free (hold E, 3 times).",
			nil,
			where
	elseif stage == "Seal" then
		local need = diff.SigilsNeeded or 3
		table.insert(where, data.Seal.Part)
		if sigilsSet >= need then
			return "The last stone sinks home. Something below answers.", nil, where
		end
		if not known.seal and sigilsSet == 0 then
			-- (The opening: under the temple, past a sealed stair.)
			return "Find the way up. The stair is sealed, somewhere behind the altar.", nil, where
		end
		local caged = Loot.relicCaged() and known.cage
		if caged then
			table.insert(where, data.Reliquary.Door)
		end
		local keyAt = Loot.keyPlace("Key_Reliquary")
		return sealText(),
			if caged
				then (if anyoneHas("Key_Reliquary")
					then "The reliquary key: the padlocked cage in the ossuary."
					elseif keyAt then "Cage key: " .. keyAt
					else "One glows in the padlocked cage in the ossuary. Its key must be down here.")
				else "Search the catacombs for them: urns, chests, shrouds.",
			where
	elseif stage == "Grate" then
		table.insert(where, data.Grate.Drum)
		if grateHold and grateHold.up and not gratePropped then
			table.insert(where, data.Grate.Beam)
		end
		return grateText(), nil, where
	elseif stage == "Temple" then
		if planksOff >= (diff.PlanksNeeded or 6) then
			local bar = data.Doors.Bar
			for i, side in { -1, 1 } do
				local e = barEnds[i]
				if e and not e.Hold.up then
					table.insert(where, (bar.CFrame * CFrame.new(side * 6.6, -0.4, 0.8)).Position)
				end
			end
			return templeText(), nil, where
		end
		local hammer = hammerFound or anyoneHas("ClawHammer")
		table.insert(where, data.Doors.Position)
		if not known.doors then
			-- (The opening: the temple, barred from inside.)
			return "Get out through the MAIN DOORS, at the far end of the hall. They were barred from inside.",
				nil,
				where
		end
		local side: string? = nil
		if not hammer then
			local key = anyoneHas("Key_Vestry")
			if known.vestry or key then
				table.insert(where, data.VestryDoor.Model)
			end
			if key then
				side = "The vestry key opens the vestry, off the west aisle."
			elseif not known.vestry then
				side = "A page lies by the robes at the doors."
			elseif Cultists.sextonHasKey() then
				side = "The sexton praying before the idol keeps the vestry key on his belt."
			elseif Cultists.keyLoose() then
				side = "The sexton's vestry key fell where he did."
			elseif Loot.keyPlace("Key_Vestry") then
				side = "Vestry key: " .. Loot.keyPlace("Key_Vestry")
			elseif sextonRound then
				side = "The vestry key is somewhere in the temple."
			else
				side = "The vestry key is put away somewhere in the temple: pews, chests, urns, robes."
			end
		end
		return templeText(), side, where
	elseif stage == "Island" then
		local b = data.Boat
		table.insert(where, b.Motor)
		if not plugIn and known.boat and (known.notice or known.tomb or anyoneHas("Key_Tomb")) then
			table.insert(where, data.TombGate.Position)
		end
		if anyoneHas("Key_Locker") and not Loot.lockerUnlocked() then
			table.insert(where, data.Locker.Body)
		end
		return islandText(), islandSide(), where
	elseif stage == "Engine" then
		table.insert(where, data.Boat.Motor)
		table.insert(where, data.Boat.Bulb)
		return engineText(), nil, where
	elseif stage == "Escape" then
		table.insert(where, data.Boat.Model.PrimaryPart)
		return "The engine's running. GET IN THE BOAT before it leaves.", nil, where
	end
	return "", nil, where
end

-- The HUD's short goal (top left) for the stage as it stands, and the thought that comes with it.
local function goal(): (string?, string?)
	local alone = Coop.aliveCount() <= 1
	if stage == "Bound" then
		return if #Game.Nights.participants() > 1
			then "Struggle free (hold E, 3 times), then cut friends loose"
			else "Struggle free (hold E, 3 times)",
			"Rope. Tied to a post, down in the dark. I have to get loose."
	elseif stage == "Seal" then
		local need = diff.SigilsNeeded or 3
		if sigilsSet >= need then
			return "The seal's open", "The last stone sinks home. Something below answers."
		elseif not known.seal and sigilsSet == 0 then
			return "Find the way up: behind the altar",
				"Catacombs. The stair up is sealed off, somewhere behind the altar."
		end
		local keyAt = Loot.keyPlace("Key_Reliquary")
		if Loot.relicCaged() and known.cage and keyAt and not anyoneHas("Key_Reliquary") then
			return string.format("Sigil stones into the seal (%d/%d)", sigilsSet, need),
				"One's padlocked in a cage. Scratched on the bars: " .. string.upper(keyAt) .. "."
		end
		return string.format("Sigil stones into the seal (%d/%d)", sigilsSet, need),
			"The seal wants stones in it. Sigil stones. They'll be down here somewhere."
	elseif stage == "Grate" then
		if alone then
			return "Crank the winch, then get under the grate", "If I let go of the winch, it drops in seconds."
		end
		return "One holds the winch, the rest jam the grate",
			"One of us holds the winch. The rest get under and jam it."
	elseif stage == "Temple" then
		local need = diff.PlanksNeeded or 6
		if planksOff >= need then
			if alone then
				return "Lift one end of the bar, then the other", "One end till it wedges, then the other. Quick."
			end
			return "Lift both ends of the bar at once", "The bar's too heavy for one."
		elseif not known.doors then
			return "Get out through the main doors", "The main doors, at the far end of the hall. Barred from inside."
		end
		local hammer = hammerFound or anyoneHas("ClawHammer")
		if hammer then
			return string.format("Pry the planks off the doors (%d/%d)", planksOff, need),
				"Every plank's going to be loud."
		end
		return string.format("Find a pry bar for the planks (%d/%d)", planksOff, need),
			"Planks nailed across the doors. I need something to pry them with."
	elseif stage == "Island" then
		if not known.boat then
			return "Get to the boat (the dock, south shore)",
				"Outside. There's a boat at the dock. Our way off this island."
		end
		-- (All three, always, so the note's one line just fills in as they're done.)
		return string.format(
			"Fix the boat: fuel (%d/%d), plug (%d/1), bailing (%d/%d)",
			math.min(fuelIn, fuelNeed()),
			fuelNeed(),
			if plugIn then 1 else 0,
			if bailDone then bailNeed() else math.min(bailed, bailNeed()),
			bailNeed()
		),
			"She won't run like this."
	elseif stage == "Engine" then
		local need = diff.CordPulls or 3
		if alone then
			return string.format("Primer (hold R), then the cord (%d/%d)", pulls, need), "Prime it, then pull. Hard."
		end
		return string.format("Primer and cord, together (%d/%d)", pulls, need), "One on the primer, one on the cord."
	elseif stage == "Escape" then
		return "Get in the boat", "It's running. Get in, now."
	end
	return nil, nil
end

local shown = { stage = "", text = "" }

refresh = function()
	if stage == "None" then
		return
	end
	local text, side, where = objective()
	if shown.stage ~= stage or shown.text ~= text then
		shown.stage, shown.text = stage, text
		Game.Nights.setStage(stage, text, TITLES[stage])
	end
	Game.Nights.setGoal(goal())
	Game.Nights.setMarkers(where)
	if gs:GetAttribute("SideObjective") ~= side then
		gs:SetAttribute("SideObjective", side)
	end
end

local function clearHUD()
	shown.stage, shown.text = "", ""
	gs:SetAttribute("SideObjective", nil)
	Game.Nights.setMarkers(nil)
end

function Objectives.reset(difficulty)
	token += 1
	diff = difficulty
	roundFolder:ClearAllChildren()
	table.clear(coinList)
	table.clear(hideExit)
	table.clear(bound)
	table.clear(struggles)
	table.clear(hinted)
	table.clear(known)
	sigilsSet, planksOff, fuelIn, pulls, bailed = 0, 0, 0, 0, 0
	barLifted, escaping, departed, awakened, plugIn, bailDone, hammerFound =
		false, false, false, false, false, false, false
	rider = nil
	data.BeachAmbush = false
	resetMap()
	data.Boat.BailPrompt.HoldDuration = diff.BailHold or 2.2
	bailDone = bailNeed() <= 0
	setBilge()
	-- Everything searchable closed and re-dealt, one passage caved in (see Loot). Half the
	-- rounds the vestry key isn't hidden: the sexton wears it on his belt (Cultists).
	local roll = Random.new()
	local sextonKey = roll:NextNumber() < 0.5
	sextonRound = sextonKey
	Loot.reset(roll, diff, { vestryKey = not sextonKey })
	Cultists.reset(sextonKey)
	clearHUD()
	setStage("Bound")
	-- Pickups. One tinderbox and one salt pouch lie somewhere different down in the catacombs
	-- every round (more are dealt into containers: Loot); the vestry's salt and the
	-- scriptorium's tinderbox are always where the Choir kept them.
	spawnSigils()
	local tinder = shuffle(data.TinderSpots)
	spawnItem("Tinderbox", tinder[1])
	spawnItem("Tinderbox", data.TempleTinderSpots[1])
	local salt = shuffle(data.SaltSpots)
	spawnItem("SaltPouch", salt[1], 3)
	for _, s in data.TempleSaltSpots do
		spawnItem("SaltPouch", s, 3)
	end
	-- The vestry's hammer always (behind its locked door); with friends, one more each (up to
	-- three in all) lying around the temple, so the planks come off faster with more hands.
	spawnItem("ClawHammer", data.HammerSpots[1])
	local spare = { table.unpack(data.HammerSpots, 2) }
	spare = shuffle(spare)
	for i = 1, math.clamp(#Game.Nights.participants() - 1, 0, math.min(2, #spare)) do
		spawnItem("ClawHammer", spare[i])
	end
	-- FuelLying cans lie at the landmarks (FuelHidden more are in containers, one in the locker).
	local fuel = shuffle(data.FuelSpots)
	for i = 1, math.min(#fuel, diff.FuelLying or 2) do
		spawnItem("FuelCan", fuel[i].CFrame)
	end
	local coins = table.clone(data.CoinSpots)
	for _, c in data.TempleCoinSpots do
		table.insert(coins, c)
	end
	for _, c in data.IslandCoins do
		table.insert(coins, c)
	end
	spawnCoins(coins, 12)
	setupTriggers(roll)
end

function Objectives.start()
	local my = token
	Coop.startHandover(Shared.ItemOrder, ITEM_NAMES)
	husks("Ossuary", 2)
	Cultists.start(Loot.blockedPassage())
	Rats.start()
	task.spawn(runTriggers, my)
	task.spawn(function()
		local seen = true
		local party = Game.Nights.participants()
		for _, p in party do
			seen = seen and seenOpening[p.UserId] == true
		end
		cutscene(openingShots(seen and #party > 0), { wait = true, skippable = true })
		for _, p in party do
			seenOpening[p.UserId] = true
		end
		if my ~= token then
			return
		end
		bindPlayers()
		-- The ropes give on their own eventually.
		task.delay(32, function()
			if my ~= token then
				return
			end
			for p in table.clone(bound) do
				notify(p, "The rotten rope finally gives.", PALE)
				free(p)
			end
			if stage == "Bound" then
				startSeal()
			end
			awaken(3)
		end)
	end)
end

function Objectives.stop()
	token += 1
	Cultists.stop()
	for p in bound do
		if p.Parent then
			Game.Survivors.freeze(p, false)
		end
	end
	table.clear(bound)
	escaping = false
	Game.Nights.setTimer(0)
	local b = data.Boat
	b.Engine.Playing = false
	Coop.stopHandover()
	Coop.reset()
	roundFolder:ClearAllChildren()
	stage = "None"
	clearHUD()
end

-- Getting back up --------------------------------------------------------------------------------
-- Someone caught with a life to spare gets back up inside a candle circle in the part of the map
-- the night has reached (never at the posts: nobody is tied up twice), facing its light. Round
-- picks whichever spot is farthest from the monster.

local standParams = OverlapParams.new()
standParams.FilterType = Enum.RaycastFilterType.Exclude
standParams.RespectCanCollide = true

-- Room to stand at `floor` (world): nothing solid where a body would be.
local function roomAt(floor: Vector3, ignore: { Instance }): boolean
	standParams.FilterDescendantsInstances = ignore
	local box = CFrame.new(floor + Vector3.new(0, 3, 0))
	return #workspace:GetPartBoundsInBox(box, Vector3.new(2.2, 5, 2.2), standParams) == 0
end

-- Up to two standing spots inside ward `w`, clear of its candles, braziers and lanterns.
local function wardSpots(w, ignore: { Instance }): { CFrame }
	local out = {}
	local d = math.clamp(w.radius * 0.55, 2.4, w.radius - 1.4)
	for k = 0, 7 do
		local a = (k / 8 + w.id * 0.13) * math.pi * 2
		local p = w.pos + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local floor = floorAt(p + Vector3.new(0, 4, 0))
		if floor and math.abs(floor.Y - w.pos.Y) < 1.4 and roomAt(floor, ignore) then
			local stand = floor + Vector3.new(0, 3.1, 0)
			table.insert(out, CFrame.lookAt(stand, Vector3.new(w.pos.X, stand.Y, w.pos.Z)))
			if #out >= 2 then
				break
			end
		end
	end
	return out
end

local function respawnZone(): string
	if stage == "Temple" then
		return "Temple"
	elseif ON_ISLAND[stage] then
		return "Island"
	end
	return "Basement"
end

function Objectives.respawns(): { CFrame }
	if not data or stage == "None" then
		return {}
	end
	local zone = respawnZone()
	local ignore = movers()
	local lit, dark = {}, {}
	for _, w in Wards.list do
		if w.zone ~= zone or w.kind == "Altar" or w.kind == "Salt" then
			continue
		end
		local l = w.pos - Shared.Layout.Origin
		if zone == "Temple" and l.X < -36 then
			continue -- (the vestry: locked until someone finds its key)
		end
		if stage == "Escape" and (w.pos - data.Dock.Land).Magnitude > 230 then
			continue -- (within a run of the boat)
		end
		for _, cf in wardSpots(w, ignore) do
			table.insert(if w.lit then lit else dark, cf)
		end
	end
	if #lit > 0 then
		return lit
	elseif #dark > 0 then
		return dark
	end
	-- No circle with room round it: the monster's own patrol points (open floor, out of the way).
	local out = {}
	for _, n in data.Nodes[zone] or {} do
		local floor = floorAt(n)
		if floor and roomAt(floor, ignore) then
			table.insert(out, CFrame.new(floor + Vector3.new(0, 3.1, 0)))
		end
	end
	return out
end

local RESPAWN_HINT = {
	Seal = "Back on your feet in the catacombs, in the candlelight.",
	Grate = "Back on your feet in the catacombs. The grate behind the seal is the way up.",
	Temple = "Back on your feet in the temple, in the candlelight.",
	Island = "Back on your feet on the island, in the candlelight.",
	Engine = "Back on your feet. The motor's down at the dock.",
	Escape = "The boat is leaving. Get to the dock.",
}

function Objectives.onPlayerRespawned(p: Player)
	hideExit[p] = nil
	struggles[p] = nil
	bound[p] = nil
	-- (Coop attaches the hand-over prompt on CharacterAdded too; this one never doubles up.)
	Coop.attach(p)
	local my = token
	local hint = RESPAWN_HINT[stage]
	if hint then
		task.delay(2.5, function()
			if my == token and alive(p) then
				notify(p, hint, if stage == "Escape" then WARM else PALE)
			end
		end)
	end
	refresh()
end

local function unbindGone(player: Player)
	local post = bound[player]
	if not post then
		return
	end
	bound[player] = nil
	struggles[player] = nil
	dropRopes(post)
	if not anyBound() then
		if stage == "Bound" then
			startSeal()
		end
		awaken(5)
	end
end

function Objectives.onPlayerDied(player: Player, position: Vector3?)
	unbindGone(player)
	-- (Coming back with a life to spare, they keep what they had: Round.isRespawning.)
	if Game.Round.isRespawning(player) then
		hideExit[player] = nil
	else
		dropAll(player, position)
	end
	-- Nobody left to wait for? (Counting anyone about to get back up with a life to spare, this
	-- player too: Round has already decided they're coming back.)
	local anyone = false
	for _, q in Players:GetPlayers() do
		if Game.Round.inPlay(q) then
			anyone = true
			break
		end
	end
	if escaping and not anyone then
		task.delay(1.5, depart)
	end
end

function Objectives.init(game_, out)
	Game = game_
	data = out
	Coop.init(game_)
	roundFolder = Instance.new("Folder")
	roundFolder.Name = "Night3Round"
	roundFolder.Parent = out.Root
	-- Remember where the seal's pieces live so a new round can put them back.
	data.SocketHome, data.CarvingHome = {}, {}
	for i, s in out.Seal.Sockets do
		data.SocketHome[i] = s.CFrame
	end
	for i, c in out.Seal.Carving do
		data.CarvingHome[i] = c.CFrame
	end

	-- Bonds: your own post's prompt struggles (three times); anyone else's cuts them free.
	for _, post in out.Posts do
		post.Prompt.Triggered:Connect(function(p)
			if not alive(p) then
				return
			end
			for victim, at in bound do
				if at == post then
					if victim == p then
						struggles[p] = (struggles[p] or 0) + 1
						local rope = post.Ropes[struggles[p]]
						if rope then
							TweenService:Create(
								rope,
								TweenInfo.new(0.35),
								{ CFrame = rope.CFrame * CFrame.new(0, -1.2, -0.3) * CFrame.Angles(0.6, 0, 0) }
							):Play()
						end
						sfx(
							"N3Struggle",
							post.Stand.Position,
							{ Volume = 1, PlaybackSpeed = 0.9 + math.random() * 0.2 }
						)
						if struggles[p] >= 3 then
							free(p)
						else
							notify(
								p,
								if struggles[p] == 1 then "The rope gives a little. Again." else "One more...",
								PALE
							)
						end
					else
						free(victim, p)
					end
					return
				end
			end
		end)
	end

	out.Seal.Prompt.Triggered:Connect(function(p)
		if alive(p) and (stage == "Seal" or stage == "Bound") then
			setSigils(p)
		end
	end)

	-- Doors: planks, then the bar.
	for _, pl in out.Doors.Planks do
		pl.Prompt.Triggered:Connect(function(p)
			if alive(p) then
				pryPlank(p, pl)
			end
		end)
	end
	-- The bar: too heavy for one. A hold point at each end; both up at once and it comes off.
	local bar = out.Doors.Bar
	for i, side in { -1, 1 } do
		local v = Instance.new("NumberValue")
		v.Name = "BarEnd" .. i
		v.Parent = script
		v.Changed:Connect(barApply)
		barVals[i] = v
		local att = Instance.new("Attachment")
		att.Name = "BarEnd" .. i
		att.Position = Vector3.new(side * 6.6, -0.4, 0.8)
		att.Parent = bar
		local prompt = Kit.prompt(att, "Lift this end", "Door Bar", nil, 12)
		prompt.Enabled = false
		local e = { Prompt = prompt }
		barEnds[i] = e
		e.Hold = Coop.hold(prompt, {
			lift = 1.1,
			grace = function(p)
				return if barAlone(p) then 5 else 0.6
			end,
			canHold = function()
				return stage == "Temple" and not barLifted and planksOff >= (diff.PlanksNeeded or 6)
			end,
			onBegin = function(p)
				if not e.Hold.up then
					barTo(i, 1, 1.1)
				end
				sfx("N3Plank", (bar.CFrame * att.CFrame).Position, { Volume = 0.9, PlaybackSpeed = 0.5 })
				Game.Noise.emit(bar.Position, 50, "Bar", p)
			end,
			onEnd = function(p, still)
				if still or barLifted then
					return
				end
				if e.Hold.up then
					if barAlone(p) then
						barTo(i, 0.55, 5, Enum.EasingStyle.Linear)
					end
				else
					barTo(i, 0, 0.35)
				end
			end,
			onUp = function(p)
				local other = barEnds[3 - i]
				if other and other.Hold.up then
					-- Both ends: it's off.
					local lifters = {}
					for _, en in barEnds do
						for q in en.Hold.holders do
							lifters[q] = true
						end
						if en.Hold.by then
							lifters[en.Hold.by] = true
						end
					end
					local names = {}
					for q in lifters do
						Game.Round.reward(q, REWARD.Bar + REWARD.Doors, "Opened the doors")
						table.insert(names, q.DisplayName)
					end
					Game.Nights.feed(
						(if #names > 0 then table.concat(names, " and ") else "Someone")
							.. " threw the temple doors open."
					)
					openDoors()
				elseif barAlone(p) then
					notify(p, "Wedged, for a few seconds. The other end, quick!", GOLD)
				else
					notify(p, "Hold it! Someone take the other end!", GOLD)
				end
			end,
			onDown = function()
				if not barLifted then
					barTo(i, 0, 0.3, Enum.EasingStyle.Quad)
					sfx("N3Plank", bar.Position, { Volume = 1.1, PlaybackSpeed = 0.42 })
				end
			end,
		})
	end

	-- The boat: fix it (fuel and the spark plug), then prime it and pull the cord.
	local b = out.Boat
	local fixPrompt = Kit.prompt(b.Motor, "Fix the boat", "Boat", 1.6, 12)
	fixPrompt.Name = "FixPrompt"
	fixPrompt.Enabled = false
	b.FixPrompt = fixPrompt
	fixPrompt.Triggered:Connect(function(p)
		if alive(p) then
			fixBoat(p)
		end
	end)
	local bailPrompt = Kit.prompt(b.Tin, "Bail it out", "Bailing Tin", diff.BailHold or 2.2, 12)
	bailPrompt.Name = "BailPrompt"
	bailPrompt.Enabled = false
	b.BailPrompt = bailPrompt
	bailPrompt.PromptButtonHoldBegan:Connect(function(p)
		if alive(p) and stage == "Island" then
			sfx("N3Pour", b.Bilge.Position, { Volume = 0.6, PlaybackSpeed = 0.42 })
		end
	end)
	bailPrompt.Triggered:Connect(bail)
	local cordPrompt = Kit.prompt(b.Motor, "Pull the cord", "Motor", 0.9, 12)
	cordPrompt.Name = "CordPrompt"
	cordPrompt.Enabled = false
	b.CordPrompt = cordPrompt
	cordPrompt.Triggered:Connect(function(p)
		if alive(p) then
			pullCord(p)
		end
	end)
	local primerPrompt = Kit.prompt(b.Bulb, "Squeeze the primer", "Fuel Line", nil, 12)
	primerPrompt.Name = "PrimerPrompt"
	primerPrompt.KeyboardKeyCode = Enum.KeyCode.R -- (F is the flashlight)
	primerPrompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	primerPrompt.UIOffset = Vector2.new(0, 70)
	primerPrompt.Enabled = false
	b.PrimerPrompt = primerPrompt
	local function primerAlone(p: Player?): boolean
		return Coop.alone(b.Motor.Position, p, 30)
	end
	primerHold = Coop.hold(primerPrompt, {
		lift = 0.5,
		grace = function(p)
			return if primerAlone(p) then 6 else 0.6
		end,
		canHold = function()
			return stage == "Engine" and not escaping
		end,
		onBegin = function()
			b.Bulb.Size = b.BulbSize * Vector3.new(0.85, 0.7, 0.7)
			sfx("N3Pour", b.Bulb.Position, { Volume = 0.6, PlaybackSpeed = 1.6 })
		end,
		onEnd = function(_, still)
			if not still then
				b.Bulb.Size = b.BulbSize
			end
		end,
		onUp = function(p)
			if primerAlone(p) then
				notify(p, "Primed. Let go and pull the cord before it drains!", GOLD)
			else
				notify(p, "Keep it squeezed! Someone pull the cord!", GOLD)
			end
		end,
	})
	local boardPrompt = Kit.prompt(b.Model.PrimaryPart, "Get in!", "Boat", 0.3, 14)
	boardPrompt.Enabled = false
	b.Board = boardPrompt
	boardPrompt.Triggered:Connect(board)
	local engine = Instance.new("Sound")
	engine.Name = "Engine"
	engine.SoundId = Shared.Sounds.N3Engine
	engine.Looped = true
	engine.Volume = 1.4
	engine.RollOffMaxDistance = 260
	engine.Parent = b.Motor
	b.Engine = engine

	setupGrate()
	Wards.onRelight = relight
	registerProps()
	-- A page dropped by the robes at the doors: where the hammer went, and who has the vestry's key.
	local page = Kit.paper(out.Root, Kit.CF(12.5, TF, 45.5) * CFrame.Angles(0, math.rad(24), 0))
	page.Name = "OrderOfService"
	Kit.readable(out, page, "Order of service", function(): string
		return 'In a careful hand: "Doors barred and nailed, so none leave. The hammer is back in the VESTRY '
			.. "and the vestry locked. "
			.. (
				if sextonRound
					then 'The sexton keeps its key on his belt, at the idol."'
					else 'Its key is put away safe in the temple."'
			)
	end)
	out.Notes[#out.Notes].key = "vestry"
	-- (The notice nailed up on the dock, Hides.island: where the plug went.)
	for _, n in out.Notes do
		if n.title == "Notice" then
			n.key = "notice"
		end
	end
	Loot.init(game_, out, {
		spawnItem = spawnItem,
		notify = notify,
		onFound = function(item: string, p: Player)
			if onPickup[item] then
				onPickup[item](p, 1)
			end
		end,
		event = onLootEvent,
		onRead = function(key: string)
			if key == "vestry" and not known.vestry then
				known.vestry = true
				known.doors = true
				refresh()
			elseif key == "notice" and not known.notice then
				known.notice = true
				refresh()
			end
		end,
	})
	-- The first time it's kept out of a lit circle with you in it.
	Demon.onRepelled = function(victim: Player)
		if stage ~= "None" then
			hintOnce("Repelled", victim, "He stopped dead at the edge of the candlelight.", PALE)
		end
	end
	Cultists.init(out, {
		spawnItem = spawnItem,
		notify = notify,
		hintOnce = hintOnce,
		onFound = function(item: string, p: Player)
			if onPickup[item] then
				onPickup[item](p, 1)
			end
		end,
	})
	Game.Items.registerUse("SaltPouch", function(p)
		pourSalt(p)
	end)
	-- (With friends: the first thing you pick up, how to hand it over.)
	local function giveHint(p: Player)
		if #Game.Nights.participants() > 1 then
			hintOnce("Give", p, "Hold G on a friend to hand over what you carry.", GOLD)
		end
	end
	onPickup.SigilStone = function(p)
		hintOnce(
			"Sigil",
			p,
			if known.seal
				then "A SIGIL STONE. It fits one of the hollows in the seal."
				else "A SIGIL STONE. The same mark is cut into the seal behind the altar.",
			GOLD
		)
		giveHint(p)
	end
	onPickup.Tinderbox = function(p)
		hintOnce("Tinder", p, "A TINDERBOX. Hold E at a dark candle circle to relight it.", GOLD)
		giveHint(p)
	end
	onPickup.SaltPouch = function(p)
		hintOnce("Salt", p, "SALT. Equip and click: a ring he can't cross.", GOLD)
		giveHint(p)
	end
	onPickup.ClawHammer = function(p)
		hammerFound = true
		hintOnce(
			"Hammer",
			p,
			if known.doors
				then "A CLAW HAMMER. Pry the planks off the temple's main doors."
				else "A CLAW HAMMER. Good for pulling nails.",
			GOLD
		)
		giveHint(p)
	end
	onPickup.FuelCan = function(p)
		hintOnce("Fuel", p, "A can of FUEL. The boat's down at the dock, on the south shore.", GOLD)
		giveHint(p)
	end
	onPickup.SparkPlug = function(p)
		hintOnce("Plug", p, "The boat's SPARK PLUG. Get it to the motor at the dock.", GOLD)
	end
	onPickup.Key_Reliquary = function(p)
		hintOnce(
			"KeyR",
			p,
			if known.cage
				then "A key, its tag stamped RELIQUARY. The cage in the ossuary."
				else "A key, its tag stamped RELIQUARY.",
			GOLD
		)
	end
	onPickup.Key_Vestry = function(p)
		hintOnce(
			"KeyV",
			p,
			if known.vestry
				then "The VESTRY KEY. The hammer's in there, off the west aisle."
				else "A key, its tag stamped VESTRY. A door off the west aisle says the same.",
			GOLD
		)
	end
	onPickup.Key_Tomb = function(p)
		hintOnce(
			"KeyT",
			p,
			if known.notice or known.tomb
				then "A key, its tag stamped MARROW. The keeper's tomb, up at the cliff graveyard."
				else "A key, its tag stamped MARROW.",
			GOLD
		)
	end
	onPickup.Key_Locker = function(p)
		hintOnce("KeyL", p, "A small key, its tag stamped DOCK LOCKER.", GOLD)
	end

	Players.PlayerRemoving:Connect(function(p)
		-- (Not for someone already off the island: what they still carry went with them.)
		if Game.Round.mode == "Night3" and Game.Round.phase == "Playing" and p:GetAttribute("Status") ~= "Escaped" then
			local r = rootOf(p)
			dropAll(p, r and r.Position)
			unbindGone(p)
		end
	end)
end

-- The stage right now ("None" between rounds): Attention reads it.
function Objectives.stageName(): string
	return stage
end

-- Studio helpers (GigglesDebug "night") -------------------------------------------------------------

local SPOTS = {
	pit = function()
		return data.PitCenter + Vector3.new(6, 3, 0)
	end,
	seal = function()
		return data.Seal.Part.Position + Vector3.new(0, -3, -5)
	end,
	winch = function()
		return data.Grate.Drum.Position + Vector3.new(1.5, -1.5, -3.5)
	end,
	past = function()
		return data.Grate.Position + Vector3.new(0, 3, 5)
	end,
	stairtop = function()
		return data.StairTop
	end,
	doors = function()
		return data.Doors.Position + Vector3.new(0, 0, 6)
	end,
	outside = function()
		return data.Doors.Position + Vector3.new(0, 0, -14)
	end,
	dock = function()
		return data.Dock.Land + Vector3.new(0, 2, 0)
	end,
	boat = function()
		return data.Dock.BoardFrom
	end,
	motor = function()
		return data.Boat.Seat.Position
	end,
	village = function()
		return data.Village + Vector3.new(0, 2, -8)
	end,
	grave = function()
		return data.Graveyard + Vector3.new(0, 2, 0)
	end,
	tomb = function()
		return data.TombGate.Position + (data.GraveFrame.LookVector * 3)
	end,
	locker = function()
		return data.Locker.Body.Position + Vector3.new(2.5, 0, 0)
	end,
	vestry = function()
		return Kit.W(-33, TF + 2, 76)
	end,
	reliquary = function()
		return Kit.W(114, BF + 2, 117.5)
	end,
	-- The Choir: the sexton before the idol, the open catacomb passage, the robing room, the
	-- refectory's rats.
	sanctum = function()
		return Kit.W(-5, TF + 2, 112)
	end,
	passage = function()
		return Kit.W(if Loot.blockedPassage() == "East" then -40 else 40, BF + 2, 98)
	end,
	robing = function()
		return Kit.W(36, BF + 2, 18)
	end,
	refectory = function()
		return Kit.W(0, BF + 2, 30)
	end,
}

local function tp(p: Player, pos: Vector3)
	local c = p.Character
	if c then
		Game.Survivors.freeze(p, false)
		c:PivotTo(CFrame.new(pos + Vector3.new(0, 1, 0)))
	end
end

Objectives.debug = {
	free = function()
		for p in table.clone(bound) do
			free(p)
		end
		return "freed"
	end,
	seal = function(p)
		for victim in table.clone(bound) do
			free(victim)
		end
		Game.Items.give(p, "SigilStone", (diff.SigilsNeeded or 3) - sigilsSet)
		setSigils(p)
		return "seal opening"
	end,
	grate = function(p)
		if stage == "Bound" or stage == "Seal" then
			Objectives.debug.seal(p)
			task.wait(6.2)
		end
		grateHold.up = true
		propGrate(p)
		tp(p, SPOTS.past())
		task.wait(0.6)
		return "grate propped, stage " .. stage
	end,
	temple = function(p)
		Objectives.debug.grate(p)
		tp(p, SPOTS.stairtop())
		return "at the stair top, stage " .. stage
	end,
	hammer = function(p)
		Game.Items.give(p, "ClawHammer", 1)
		tp(p, SPOTS.doors())
		return "hammer + at the doors"
	end,
	door = function(p)
		if stage ~= "Temple" then
			Objectives.debug.grate(p)
		end
		Game.Items.give(p, "ClawHammer", 1)
		for _, pl in data.Doors.Planks do
			pryPlank(p, pl)
		end
		openDoors()
		return "doors opening"
	end,
	planks = function(p)
		if stage ~= "Temple" then
			Objectives.debug.grate(p)
		end
		Game.Items.give(p, "ClawHammer", 1)
		for _, pl in data.Doors.Planks do
			pryPlank(p, pl)
		end
		tp(p, SPOTS.doors())
		return "planks off, at the doors, stage " .. stage
	end,
	island = function(p)
		if stage ~= "Island" then
			Objectives.debug.door(p)
			task.wait(3)
		end
		tp(p, SPOTS.outside())
		return "outside, stage " .. stage
	end,
	fuel = function(p)
		Game.Items.give(p, "FuelCan", fuelNeed())
		Game.Items.give(p, "SparkPlug", 1)
		tp(p, SPOTS.dock())
		return fuelNeed() .. " fuel + plug + at the dock (still to bail: night bail)"
	end,
	bail = function(p)
		if stage ~= "Island" then
			return "only in the Island stage (now " .. stage .. ")"
		end
		for _ = 1, bailNeed() do
			bail(p)
		end
		return "bailed " .. tostring(bailDone) .. ", stage " .. stage
	end,
	motor = function(p)
		if stage ~= "Island" and stage ~= "Engine" then
			Objectives.debug.island(p)
		end
		if stage == "Island" then
			Game.Items.give(p, "FuelCan", math.max(0, fuelNeed() - fuelIn))
			if not plugIn then
				Game.Items.give(p, "SparkPlug", 1)
			end
			fixBoat(p)
			for _ = 1, bailNeed() do
				bail(p)
			end
		end
		tp(p, SPOTS.motor())
		return "boat fixed, stage " .. stage
	end,
	boat = function(p)
		if stage ~= "Engine" then
			Objectives.debug.motor(p)
		end
		primerHold.up = true
		for _ = 1, diff.CordPulls or 3 do
			pullCord(p)
		end
		tp(p, SPOTS.boat())
		return "engine running, stage " .. stage
	end,
	plug = function(p)
		Game.Items.give(p, "SparkPlug", 1)
		return "spark plug"
	end,
	escape = function(p)
		if not escaping then
			Objectives.debug.boat(p)
		end
		board(p)
		return "boarded"
	end,
	awaken = function()
		Demon.awaken()
		return "awake"
	end,
	-- Replay the opening (for the camera work; doesn't wait, doesn't rebind anyone).
	opening = function()
		local was = skipCutscenes
		skipCutscenes = false
		local total = cutscene(openingShots())
		skipCutscenes = was
		return string.format("opening cutscene, %.1fs", total)
	end,
	-- A loud job right here: does it come? (Demon.drawTo; false = it's chasing/busy.)
	draw = function(p)
		local r = rootOf(p)
		if not r then
			return "no character"
		end
		return "drawn: " .. tostring(Demon.drawTo(r.Position)) .. ", state " .. Game.Monster.state()
	end,
	-- Hiding places: counts per zone, or `hides <n>` to stand at the way out of the nth one.
	hides = function(p, n)
		local list = data.Lockers
		local i = tonumber(n)
		if i then
			local spot = list[math.clamp(math.floor(i), 1, #list)]
			tp(p, spot.Exit.Position)
			return string.format("at hide %d/%d: %s", i, #list, spot.Model.Name)
		end
		local zones = {}
		for _, spot in list do
			local z = Demon.zoneOf(spot.Exit.Position)
			zones[z] = (zones[z] or 0) + 1
		end
		local skipped = if #Hides.skipped > 0 then " | skipped: " .. table.concat(Hides.skipped, "; ") else ""
		return string.format(
			"%d hides: basement %d, temple %d, island %d (+%d bushes)%s",
			#list,
			zones.Basement or 0,
			zones.Temple or 0,
			zones.Island or 0,
			data.BushCount or 0,
			skipped
		)
	end,
	-- What the HUD shows right now.
	hud = function()
		local text, side, where = objective()
		return string.format("[%s] %s | side: %s | %d markers", stage, text, tostring(side), #where)
	end,
	-- What the party has found out (the HUD's clues wait on it). "all": as if they'd seen and read
	-- everything; "none": forget it all.
	know = function(_, arg)
		if arg == "all" then
			for _, k in { "seal", "cage", "doors", "vestry", "boat", "notice", "tomb", "locker" } do
				known[k] = true
			end
		elseif arg == "none" then
			table.clear(known)
		end
		refresh()
		local list = {}
		for k in known do
			table.insert(list, k)
		end
		table.sort(list)
		return "known: " .. (if #list > 0 then table.concat(list, ", ") else "nothing")
	end,
	-- The teacher's ground (the temple and its forecourt): "on" / "off", or no arg to see it.
	ground = function(_, arg)
		if arg == "on" then
			Demon.setGround(true)
		elseif arg == "off" then
			Demon.setGround(false)
		end
		local m = Game.Monster.model()
		local off = if m then Demon.offGround(m:GetPivot().Position) else 0
		return string.format(
			"ground %s · it is %s",
			if Demon.ground() then "on (temple + forecourt)" else "off (everywhere)",
			if off > 0 then string.format("%.0f studs outside it", off) else "on it"
		)
	end,
	-- How long everyone's been hiding; `sense <seconds>` changes how long before it comes to listen.
	sense = function(_, secs)
		local v = tonumber(secs)
		if v then
			diff.HideSenseTime = v
		end
		return string.format(
			"HideSenseTime %s | hidden: %s",
			tostring(diff.HideSenseTime),
			table.concat(Demon.hiders(), ", ")
		)
	end,
	husks = function(p, where)
		if where == "here" or where == nil then
			local r = rootOf(p)
			local list = Husks.spawn({ r.Position + r.CFrame.LookVector * 14 }, 2)
			return "husks " .. #list
		end
		return "husks " .. #husks(where, 2)
	end,
	-- `enemy <Kind> [n] [vigil]`: n of a Night 3 kind ~12 studs in front of you (Cultist kneels
	-- with "vigil"; TempleRat; Husk). One string: GigglesDebug:Invoke("night", "enemy", "Cultist 2").
	enemy = function(p, arg)
		local words = string.split(string.lower(tostring(arg or "cultist")), " ")
		local kind = words[1]
		local n = math.clamp(math.floor(tonumber(words[2]) or 1), 1, 8)
		local vigil = table.find(words, "vigil") ~= nil
		local r = rootOf(p)
		if not r then
			return "no character"
		end
		if kind == "cultist" then
			return string.format(
				"%d cultist(s)%s",
				Cultists.debugSpawn(p, n, vigil),
				if vigil then " at prayer" else ""
			)
		elseif kind == "seeker" or kind == "choirseeker" then
			return string.format("%d seeker(s), unleased", Cultists.debugSpawn(p, n, false, true))
		elseif kind == "templerat" or kind == "rat" then
			local k = 0
			for i = 1, n do
				local at = (r.CFrame * CFrame.new((i - (n + 1) / 2) * 2, 0, -12)).Position
				if Rats.spawnAt(nil, at - Vector3.new(0, 2, 0)) then
					k += 1
				end
			end
			return k .. " temple rat(s)"
		elseif kind == "husk" then
			return #Husks.spawn({ r.Position + r.CFrame.LookVector * 12 }, n) .. " husk(s)"
		end
		return "kinds: Cultist [n] [vigil] · TempleRat [n] · Husk [n]"
	end,
	-- Every cultist out this round (role, state, praying, the sexton's keys, where).
	cultists = function()
		return Cultists.describe()
	end,
	-- The vestry key on the sexton's belt this round, and you in the sanctum's arch behind him.
	sexton = function(p)
		local text = Cultists.debugSexton()
		tp(p, SPOTS.sanctum())
		return text
	end,
	-- Break every vigil at once.
	wake = function()
		Cultists.wakeAll()
		return Cultists.describe()
	end,
	calm = function(_, on)
		Demon.setCalm(on ~= false)
		return "calm " .. tostring(on ~= false)
	end,
	blink = function(p)
		return Demon.blinkNear(p)
	end,
	wardsOut = function()
		Wards.allOut()
		return "all out"
	end,
	wardsOn = function()
		for _, w in Wards.list do
			Wards.light(w)
		end
		return "all lit"
	end,
	tp = function(p, name)
		local f = SPOTS[name or "pit"]
		if f then
			tp(p, f())
			return "tp " .. tostring(name)
		end
		return "spots: pit seal winch past stairtop doors outside dock boat motor village grave tomb locker vestry reliquary sanctum passage robing refectory"
	end,
	salt = function(p)
		Game.Items.give(p, "SaltPouch", 3)
		return "salt x3"
	end,
	tinder = function(p)
		Game.Items.give(p, "Tinderbox", 1)
		return "tinderbox"
	end,
	loot = function()
		return table.concat(Loot.where(), " | ")
	end,
	keys = function(p)
		for _, k in { "Key_Reliquary", "Key_Vestry", "Key_Tomb", "Key_Locker" } do
			Game.Items.give(p, k, 1)
		end
		return "all four keys"
	end,
	find = function(p, id)
		local part = Loot.find(id or "Key_Reliquary")
		if not part then
			return "nothing holds " .. tostring(id)
		end
		tp(p, part.Position + Vector3.new(0, 1, 0) + (part.CFrame.LookVector * -3.5))
		return "at " .. part:GetFullName()
	end,
	rockfall = function(_, side)
		Loot.setBlocked(side or (if Loot.blockedPassage() == "West" then "East" else "West"))
		return "rockfall " .. Loot.blockedPassage()
	end,
	cuts = function(_, on)
		skipCutscenes = on == false
		return "cutscenes " .. tostring(not skipCutscenes)
	end,
	where = function(p)
		local r = rootOf(p)
		local pos = r and r.Position or Vector3.zero
		local lit, total = Wards.counts()
		return string.format(
			"%s zone=%s stage=%s wards %d/%d",
			tostring(pos - Shared.Layout.Origin),
			Demon.zoneOf(pos),
			stage,
			lit,
			total
		)
	end,
	demon = function()
		local m = Game.Monster.model()
		local pos = m and m:GetPivot().Position or Vector3.zero
		return string.format(
			"state=%s at %s zones=%s speed=%.1f/%.1f",
			Game.Monster.state(),
			tostring(pos - Shared.Layout.Origin),
			table.concat(Demon.zones(), ","),
			diff.MonsterPatrolSpeed or 0,
			diff.MonsterChaseSpeed or 0
		)
	end,
}

return Objectives
