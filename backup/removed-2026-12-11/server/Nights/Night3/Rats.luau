-- ModuleScript → Server.Nights.Night3.Rats
-- The temple's rats (body: EnemyRig "Rat"; client/EnemyFX sways the tail): a few of them are at the
-- Choir's unfinished supper in the refectory, down in the basement. One bat hit each. They squeak
-- now and then while they eat (client/Nights/Night3/Cultists), bite at your ankles when they see
-- you, and their squeals barely carry. Once each per round, at round start; a dead one stays.

local Players = game:GetService("Players")

local Data = require(game:GetService("ReplicatedStorage").Shared.Nights.Night3)
local Kit = require(script.Parent.Kit)
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)

local Rats = {}

Rats.KIND = "TempleRat" -- (Night 4 owns "Rat")

local BF = Data.Layout.BF

local Game

function Rats.define(game_)
	Game = game_
	Game.Minions.define(Rats.KIND, {
		build = EnemyRig.builder("Rat"),
		health = 1,
		speed = 14,
		wander = 2.5,
		sight = 20,
		hearing = 0.6,
		reach = 2.4,
		damage = 6,
		biteCooldown = 1,
		knock = 0,
		shriek = 24,
		leash = 40,
		-- (no `drops`: a rat has nothing on it)
		sounds = { Alert = "N3RatSqueak", Bite = "N3RatSqueak", Hit = "N3RatDie", Die = "N3RatDie" },
		killTitle = "THE RATS GOT YOU",
		killText = "They'd finished the Choir's supper. Then they started on you.",
		feedText = "was eaten by the temple's rats",
		resultText = "Eaten by rats",
		rewardName = "rat",
		agent = { AgentRadius = 0.8, AgentHeight = 1.5, AgentCanJump = false },
	})
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true

local function ground(at: Vector3): Vector3
	local ignore = {}
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(ignore, minions)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(at + Vector3.new(0, 2.5, 0), Vector3.new(0, -8, 0), groundParams)
	return if hit then hit.Position else at
end

-- One rat on whatever is under `at` (a table top or the floor). id = once a round.
function Rats.spawnAt(id: string?, at: Vector3): Model?
	local cf = CFrame.new(ground(at)) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	return if id then Game.Minions.spawnOnce(id, Rats.KIND, cf) else Game.Minions.spawn(Rats.KIND, cf)
end

-- The refectory: two on the long table among the plates, the rest under the benches.
local SUPPER = {
	Kit.W(-8.5, BF + 3, 18),
	Kit.W(6.5, BF + 3, 17.6),
	Kit.W(-20.5, BF, 21.5),
	Kit.W(19.5, BF, 14.5),
}

function Rats.start()
	local n = if #Game.Nights.participants() <= 1 then 2 else 3
	for i = 1, n do
		Rats.spawnAt("N3Rats:Supper:" .. i, SUPPER[i])
	end
end

return Rats
