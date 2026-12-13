-- ModuleScript → Server.Nights.Night2
-- Night 2, Widow's Reach Mine (contract: docs/NIGHTS.md).
--   Map         Terrain caverns + timbered drifts, the Warrens maze, the Teeth, the Black Pool,
--               the powder store, the cave-in and the main shaft (Map.luau, Props.luau); the
--               miners' camp, chapel, grotto, shaft yard, containers and notes (Areas.luau)
--   Objectives  the stages, pickups, items, the blast and the climb out (Objectives.luau)
--   Hazards     loose roof, rotten boards over the pool, bad air, tin-can wires (Hazards.luau)
--   Lurker      the teacher's behaviour down here, on top of the shared Monster AI (Lurker.luau)
--   Enemies     the blindlings (Blindlings.luau), the lost miners (Miners.luau) and the bats
--               (Bats.luau), all Game.Minions; Beam.luau says who's carrying a light; what
--               the dead drop never sinks in the Black Pool (Minions dryNear)
--   Tactics     what a miner or a blindling does on spotting you: straight in, round behind
--               you, or off into the dark (Tactics.luau)
--   Attention   the noise you make carries: wandering miners come out of the dark to listen
--               (Attention.luau)
--   Caches      boxes of rounds lying about the mine (Caches.luau)
-- Client side: client/Nights/Night2 (grade, sound beds, candle light, the creature's crawl).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Map = require(script.Map)
local Objectives = require(script.Objectives)
local Lurker = require(script.Lurker)
local Bats = require(script.Bats)
local Blindlings = require(script.Blindlings)
local Miners = require(script.Miners)
local Props = require(script.Props)
local Tactics = require(script.Tactics)

local Night = {}

local Game
local data: Map.Data

function Night.build(game_, root: Folder)
	Game = game_
	data = Map.build(root)
	Game.Survivors.registerLockers(data.Lockers)
	Objectives.init(Game, data, root)
	Lurker.init(Game, {
		patrol = Objectives.patrol,
		outside = Objectives.outside,
		lanterns = Objectives.lanterns,
		look = Objectives.look,
		snuff = Objectives.snuff,
		snuffLantern = Objectives.snuffLantern,
		notify = function(p: Player?, text: string, color: Color3?)
			Game.Nights.notify(p, text, color)
		end,
	})
	Night.debug = Objectives.debug
	Night.debug.lurker = function()
		return Lurker.debugState()
	end
	-- Studio: enemies ~12 studs in front of you, on the floor: "LostMiner 2", "CaveBat 4",
	-- "Blindling", "Wanderer" (a wandering miner, as Attention sends; n defaults to 1;
	-- "miner" / "bat" / "blind" / "wandering" work too).
	Night.debug.enemy = function(p: Player, arg: any)
		local kind, n = "LostMiner", 1
		if typeof(arg) == "table" then
			kind = tostring(arg.kind or arg[1] or kind)
			n = tonumber(arg.n or arg[2]) or n
		elseif typeof(arg) == "string" then
			local a, b = string.match(arg, "^%s*(%S+)%s*(%S*)")
			kind = a or kind
			n = tonumber(b) or n
		elseif typeof(arg) == "number" then
			n = arg
		end
		n = math.clamp(math.floor(n), 1, 12)
		local k = string.lower(kind)
		local r = Game.Survivors.root(p)
		if not r then
			return "no character"
		end
		local look = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
		look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
		local at = r.Position + look * 12
		local ground = Props.floor(at, 4) or (at - Vector3.new(0, 3, 0))
		local wanderer = k == "wanderer" or k == "wandering" or k == "wanderingminer"
		if k == "lostminer" or k == "miner" or k == "miners" or wanderer then
			local side = Vector3.new(-look.Z, 0, look.X)
			local made = 0
			for i = 1, n do
				local off = side * ((i - (n + 1) / 2) * 3.2)
				local face = r.Position - (ground + off)
				if Miners.spawnAt(ground + off, face, nil, if wanderer then Miners.ROAMER else Miners.KIND) then
					made += 1
				end
			end
			return made .. (if wanderer then " WanderingMiner" else " LostMiner")
		elseif k == "cavebat" or k == "bat" or k == "bats" then
			return Bats.spawnAt(ground, n) .. " CaveBat"
		elseif k == "blindling" or k == "blind" or k == "blindlings" then
			return #Blindlings.spawn({ ground }, n, 1.5) .. " Blindling"
		end
		return "kinds: LostMiner, Wanderer, CaveBat, Blindling"
	end
	-- Studio: the bat roosts. "wake" wakes the nearest one, "Teeth" / "Camp" takes you under it,
	-- anything else lists them.
	Night.debug.roost = function(p: Player, what: any)
		local r = Game.Survivors.root(p)
		if what == "wake" and r then
			return Bats.wakeNearest(r.Position, p)
		end
		local at = typeof(what) == "string" and Bats.places()[what]
		if at and p.Character then
			p.Character:PivotTo(CFrame.new(at + Vector3.new(12, 3.2, 0)))
			return at
		end
		return Bats.debugState()
	end
	-- Studio: every lost miner alive, its state and whether it's flinching or listening.
	Night.debug.miners = function()
		return Miners.debugState()
	end
	-- Studio: "night tactic charge | back | flee | auto": what every lost miner and blindling
	-- does on spotting someone from now on (auto: the roll; blindlings never "back"). Then
	-- "night miners" shows each one's move ("Stalk / back:creep", "Idle / flee").
	Night.debug.tactic = function(_p: Player, arg: any)
		return { tactic = Tactics.force(arg), miners = Miners.debugState() }
	end
	-- Studio: "night shoot n": up to n pistol rounds from you into the nearest live miner or
	-- blindling within 80, as real hits (the damage, the one-in-five it bolts), stopping once it
	-- bolts or dies.
	Night.debug.shoot = function(p: Player, n: any)
		local r = Game.Survivors.root(p)
		local folder = workspace:FindFirstChild("Minions")
		if not r or not folder then
			return "no character / no minions"
		end
		local best, bestD = nil, 80
		for _, m in folder:GetChildren() do
			local kind = m:GetAttribute("Minion")
			local mr = m:IsA("Model") and m.PrimaryPart
			if
				mr
				and (kind == Miners.KIND or kind == Miners.ROAMER or kind == "Blindling")
				and m:GetAttribute("MinionState") ~= "Dead"
			then
				local d = (mr.Position - r.Position).Magnitude
				if d < bestD then
					best, bestD = m, d
				end
			end
		end
		if not best then
			return "no miner or blindling within 80"
		end
		local hits = 0
		for _ = 1, math.clamp(tonumber(n) or 1, 1, 12) do
			hits += 1
			local opts = { source = "Gun", gun = "Pistol" }
			if Game.Minions.damage(best, r.Position, Config.Guns.Pistol.Damage, p, opts) then
				return { hits = hits, result = "dead" }
			elseif Tactics.modeOf(best) == "flee" then
				return { hits = hits, result = "bolted" }
			end
		end
		return { hits = hits, result = tostring(best:GetAttribute("MinionState")) }
	end
end

function Night.spawns(): { CFrame }
	return data.Spawns
end

-- Getting back up after a caught: not always the far end of the mine (Objectives picks
-- somewhere open, away from it, near the others).
function Night.respawns(): { CFrame }
	return Objectives.respawns()
end

-- Called every round before reset: the teacher starts somewhere different each time.
function Night.monster()
	local list = data.MonsterSpawns
	local at = if list and #list > 0 then list[math.random(1, #list)] else data.MonsterSpawn
	Objectives.monsterSpawn = at
	return Lurker.profile(at)
end

function Night.reset(difficulty)
	Objectives.reset(difficulty)
end

function Night.start()
	Objectives.start()
end

function Night.stop()
	Objectives.stop()
end

function Night.onPlayerRespawned(player: Player)
	Objectives.onPlayerRespawned(player)
end

function Night.onPlayerDied(player: Player, position: Vector3?)
	Objectives.onPlayerDied(player, position)
end

return Night
