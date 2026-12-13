-- ModuleScript → Server.Nights.Night1.Creeps
-- The cave creeps (Game.Minions kind "CaveCreep"; bodies EnemyRig CaveCreep / CaveCreepPale,
-- mixed): pale, half-blind shamblers that came up out of the ground somewhere in the woods.
-- Brought over from the cut mine night (backup/removed-2026-12-11: Night2 Miners).
--
--   • Lots of them, in small groups (2-4) scattered through the trees off the trails, there
--     from the start (Creeps.groups, once a round). Not one of them is much: three bat hits,
--     a weak scratch, and slow (well under your walk). The danger is a group: stop paying
--     attention and you're boxed in from three sides.
--   • Half blind: in the dark they only make you out close up; a flashlight that's on shows
--     from further (Minions' TORCH_SIGHT). Crouch with your light off and you can slip by.
--   • You hear them first. Moving, they crunch through the brush and snap branches (Minions'
--     warn cues, a lot of cracks); and the first time you come close to one it treads on
--     something loud (NEAR_SNAP), so a group gives itself away before it's on you.
--   • They don't scream for the teacher (a low groan, close by only).
--   • More come when the big one in the woods calls them (Creeps.call, from Night1/Bigfoot).
-- Co-op: one lights them, the others bat. Alone: back off as they come, take them one at a time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)
local Enemies = require(script.Parent.Enemies)

local Creeps = {}

Creeps.KIND = "CaveCreep"

local BODIES = { "CaveCreep", "CaveCreepPale" }
local SIZE = Vector3.new(2.4, 6.6, 2.4) -- (spawn clearance)
local GROUPS = { Easy = 5, Medium = 7, Hard = 9 } -- groups a round (+1 per two extra players)
local MAX_GROUPS = 11
local GROUP_SIZE = { 2, 4 }
local OFF_TRAIL = { 12, 36 } -- studs off a trail: in the trees you walk past
local SPACING = 75 -- studs between groups
local FROM_SPAWN = 130 -- (none near the crash: the opening stays ordinary)
local FROM_YARD = 35 -- (the schoolyard is his)
local NEAR_SNAP = 20 -- studs: someone this close, it treads on a branch...
local SNAP_GAP = { 9, 16 } -- ...again at most this often

local Game
local nextBody = 0
local snapAt: { [Model]: number } = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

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

-- The kind's def, a fresh table each call: Creeps.define's, and another night's own copy of the
-- creeps (Career/Creatures). `game_` is the shared Game (Night 1 may not be built there).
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

function Creeps.define(game_)
	Game = game_
	Game.Minions.define(Creeps.KIND, Creeps.def(game_))
end

-- Spots for the groups: in the trees off the trails, apart, away from the crash, the schoolyard
-- and the landmarks' clearings.
local function groupSpots(n: number): { Vector3 }
	local woods = Game.Map.Woods
	local trails = woods.Trails or {}
	local yard = woods.Yard
	local edge = (woods.World or 600) - 30
	local out = {}
	if #trails == 0 then
		return out
	end
	for _ = 1, 600 do
		if #out >= n then
			break
		end
		local seg = trails[math.random(1, #trails)]
		local ab = flat(seg[2] - seg[1])
		if ab.Magnitude < 16 then
			continue
		end
		local dir = ab.Unit
		local side = if math.random() < 0.5 then 1 else -1
		local p = seg[1]:Lerp(seg[2], rand(0.1, 0.9))
			+ Vector3.new(-dir.Z, 0, dir.X) * side * rand(OFF_TRAIL[1], OFF_TRAIL[2])
		local ok = math.abs(p.X) < edge and math.abs(p.Z) < edge
		if
			ok
			and yard
			and p.X > yard.minX - FROM_YARD
			and p.X < yard.maxX + FROM_YARD
			and p.Z > yard.minZ - FROM_YARD
			and p.Z < yard.maxZ + FROM_YARD
		then
			ok = false
		end
		if ok then
			for _, cf in woods.Spawns or {} do
				if flat(cf.Position - p).Magnitude < FROM_SPAWN then
					ok = false
					break
				end
			end
		end
		if ok then
			for name, base in woods.Landmarks or {} do
				local info = woods.LandmarkInfo and woods.LandmarkInfo[name]
				if flat(base.Position - p).Magnitude < (if info then info[4] else 20) + 6 then
					ok = false
					break
				end
			end
		end
		if ok then
			for _, q in out do
				if flat(q - p).Magnitude < SPACING then
					ok = false
					break
				end
			end
		end
		if ok then
			local g = Enemies.groundAt(p)
			if g and not Enemies.refuge(g, nil) then
				table.insert(out, g)
			end
		end
	end
	return out
end

-- The groups, once a round: returns how many creeps came out.
function Creeps.groups(mode: string?, players: number): number
	local n =
		math.min(MAX_GROUPS, (GROUPS[mode or "Medium"] or GROUPS.Medium) + math.floor(math.max(0, players - 1) / 2))
	local made = 0
	for k, at in groupSpots(n) do
		local size = math.random(GROUP_SIZE[1], GROUP_SIZE[2]) + (if players >= 3 then 1 else 0)
		made += #Enemies.pack("Creeps:" .. k, Creeps.KIND, at, size, 7, SIZE)
	end
	return made
end

-- A few more out of the trees around `at` (the big one calling them: Night1/Bigfoot), once
-- per `id`. Returns them.
function Creeps.call(id: string, at: Vector3, n: number): { Model }
	return Enemies.pack(id, Creeps.KIND, at, n, 5, SIZE)
end

function Creeps.reset()
	table.clear(snapAt)
end

return Creeps
