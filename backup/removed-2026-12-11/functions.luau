-- from src/server/Nights/Night1/Car.luau
function Car.isRiding(): boolean
	return riding
end

-- from src/server/Nights/Night3/Demon.luau
function Demon.isAwake(): boolean
	local s = Game.Monster.state()
	return s ~= "Inactive" and s ~= "Rising"
end

-- from src/server/Tents.luau
-- The tent `player` is in (its id), if any.
function Tents.of(player: Player): string?
	local tent = tentOf[player]
	return tent and tent.id
end

-- from src/server/Trolls.luau
-- Items.use calls this for the slap (it predates the generic hook).
function Trolls.slap(player: Player)
	Trolls.use(player, "Slap")
end

-- from src/server/Vehicles/FreeCar/init.luau
-- (Additions.) Every car (of a group).
function FreeCar.cars(group: string?): { Car }
	local out = {}
	for _, c in cars do
		if group == nil or c.group == group then
			table.insert(out, c.api)
		end
	end
	return out
end

-- from src/server/Map/Nature.luau
-- Kept for older callers: a broad-leaf tree with a clumpy canopy of leafy spheres.
function Nature.oak(parent: Instance, base: Vector3, rng: Random, scale: number?)
	local s = (scale or 1) * (0.8 + rng:NextNumber() * 0.4)
	local m = Build.model("Oak", parent)
	local color = pick(rng, BARK)
	local top = base + Vector3.new(rng:NextNumber() - 0.5, 16 * s, rng:NextNumber() - 0.5)
	limb(m, base - Vector3.new(0, 2, 0), top, 2.4 * s, color)
	local leaf = pick(rng, LEAF)
	for _ = 1, rng:NextInteger(4, 6) do
		local offset = Vector3.new(rng:NextNumber() - 0.5, rng:NextNumber() * 0.6, rng:NextNumber() - 0.5) * 12 * s
		local size = (8 + rng:NextNumber() * 6) * s
		Build.part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			CFrame = CFrame.new(top + offset + Vector3.new(0, 3 * s, 0)),
			Color = jitter(rng, leaf, 0.2),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			Parent = m,
		})
	end
	return m
end

-- from src/server/Struggle.luau
function Struggle.isStruggling(player: Player): boolean
	return active[player] ~= nil
end


-- From src/server/Nights/Night1/init.luau (the opening omen shot was cut, 2026-12-11):
-- A spot out in the trees, low down, that can still see `target`: the opening's "watched" shot.
-- (Never inside a trunk or a bush, preferably with leaves close in front of the lens; a random
-- one of the good ones, so it isn't the same angle every round.)
local function watcherSpot(target: Vector3, dist: number, rng: Random): Vector3
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { workspace.Terrain }
	local found: { { eye: Vector3, score: number } } = {}
	local bestScore = -1
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local base = target + Vector3.new(math.cos(a), 0, math.sin(a)) * dist
		local g = workspace:Raycast(base + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0), ground)
		if not g then
			continue
		end
		local eye = g.Position + Vector3.new(0, 2.4, 0)
		if #workspace:GetPartBoundsInRadius(eye, 1.4) > 0 then
			continue
		end
		local toCar = target - eye
		local hit = workspace:Raycast(eye, toCar, camParams)
		local clear = not hit or (hit.Position - target).Magnitude < 6
		if not clear then
			continue
		end
		local leaves = #workspace:GetPartBoundsInRadius(eye + toCar.Unit * 4, 3)
		local score = 1 + math.min(leaves, 4)
		bestScore = math.max(bestScore, score)
		table.insert(found, { eye = eye, score = score })
	end
	local good = {}
	for _, f in found do
		if f.score >= bestScore - 1 then
			table.insert(good, f.eye)
		end
	end
	return if #good > 0 then good[rng:NextInteger(1, #good)] else target + Vector3.new(dist, 3, 0)
end
