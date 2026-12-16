-- ModuleScript → Server.Nights.Career.Creeps
-- The cave creep's def (bodies EnemyRig CaveCreep / CaveCreepPale, mixed): pale, half-blind
-- shamblers. Career/Creatures builds its own kind from it (defs.Creep: Creeps.def, then its own
-- alias, leash, sight and hold on top).
--
--   • Not one of them is much: three bat hits, a weak scratch, and slow (well under your walk).
--     The danger is a group: stop paying attention and you're boxed in from three sides.
--   • Half blind: in the dark they only make you out close up; a flashlight that's on shows
--     from further (Minions' TORCH_SIGHT). Crouch with your light off and you can slip by.
--   • You hear them first. Moving, they crunch through the brush and snap branches (Minions'
--     warn cues, a lot of cracks); and the first time you come close to one it treads on
--     something loud (NEAR_SNAP), so a group gives itself away before it's on you.
--   • They don't scream for the teacher (a low groan, close by only).
--
-- From the horror game's Night 1 (server/Nights/Night1/Creeps; before that the cut mine night's
-- miners). When the two games were split, 2026-12-13 (tag split-base; the horror game is
-- https://github.com/Valx01P/nightmare-survival-simulator), Night 1's own use of it (its kind
-- "CaveCreep", the
-- groups scattered through its woods, the big one calling more) went with that night; the def
-- Career reads stayed here, unchanged.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)

local Creeps = {}

Creeps.KIND = "CaveCreep"

local BODIES = { "CaveCreep", "CaveCreepPale" }
local NEAR_SNAP = 20 -- studs: someone this close, it treads on a branch...
local SNAP_GAP = { 9, 16 } -- ...again at most this often

local Game
local nextBody = 0
local snapAt: { [Model]: number } = {}

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

-- Someone close: a branch snaps under it (and you know they're there).
local function hold(model: Model, t: number): boolean
	local root = model.PrimaryPart
	if not root or t < (snapAt[model] or 0) then
		return false
	end
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r and (r.Position - root.Position).Magnitude < NEAR_SNAP then
			snapAt[model] = t + rand(SNAP_GAP[1], SNAP_GAP[2])
			local list = { "StalkCrack1", "StalkCrack2", "StalkCrack3", "StalkCrack4", "TwigSnap" }
			Net.Event:FireAllClients("Sfx", list[math.random(1, #list)], root, {
				Volume = 1.1,
				PlaybackSpeed = rand(0.8, 0.95),
				RollOffMode = Enum.RollOffMode.InverseTapered,
				RollOffMinDistance = 10,
				RollOffMaxDistance = 70,
			})
			break
		end
	end
	return false
end

-- The kind's def, a fresh table each call (Career/Creatures). `game_` is the shared Game.
function Creeps.def(game_): { [string]: any }
	Game = Game or game_
	return {
		build = function(cf: CFrame): Model
			nextBody += 1
			return EnemyRig.build(BODIES[nextBody % #BODIES + 1], cf)
		end,
		onSpawn = function(m: Model)
			snapAt[m] = 0
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
			end
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 3, -- (three bat hits)
		speed = 8.5, -- slow: you can walk away from one (12), never mind run (20)
		wander = 7,
		sight = 16, -- half blind in the dark (x TORCH_SIGHT with your light on)
		hearing = 0.7,
		reach = 4.2,
		damage = 11,
		biteCooldown = 1.6,
		knock = 0, -- (never knocks you flat: it's the numbers that get you)
		knockback = 0.6,
		stagger = 0.7,
		shriek = 30, -- a low groan: only the teacher close by hears it
		drops = { coins = { 0.35, 1, 3 } },
		leash = 70,
		voice = 0.8, -- (deep: Minions plays its sounds lower)
		sounds = { Alert = "N1CaveAlert", Bite = "N1CaveBite", Hit = "N1CaveHit", Die = "N1CaveDie" },
		-- Crunching through the brush, cracking branches: you hear a group before you see it.
		warn = {
			range = 60,
			near = 10,
			rustle = { "StalkRustle1", "StalkRustle2", "StalkRustle3", "StalkRustle4", "LeafStep" },
			step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
			brush = { "StalkBrush1", "StalkBrush2", "StalkBrush3" },
			crack = { "StalkCrack1", "StalkCrack2", "StalkCrack3", "StalkCrack4", "TwigSnap" },
			run = { "StalkBrush1", "StalkBrush2", "StalkBrush3" },
			crackChance = 0.5,
			pitch = 0.82,
			volume = 0.9,
		},
		killTitle = "SURROUNDED",
		killText = "You heard them coming. You just didn't count them.",
		feedText = "was pulled down by the pale things in the trees",
		resultText = "Pulled down in the woods",
		rewardName = "cave creep",
		inspect = {
			"Mud to the knees. It came up out of the ground somewhere.",
			"Its eyes are milky. It could barely see me.",
			"Scratches all over. It walks straight into things.",
			"Cold, and it smells like a cellar.",
		},
		agent = { AgentRadius = 1.3, AgentHeight = 6, AgentCanJump = false },
		hold = hold,
		onDeath = function(model: Model)
			snapAt[model] = nil
		end,
	}
end

return Creeps
