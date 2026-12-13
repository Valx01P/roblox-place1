-- ModuleScript → Server.Nights.Night3.Island
-- Blackwick Isle itself: a Terrain heightfield island in a Terrain sea, cliffs to the north
-- (behind the temple), beaches everywhere else; layered jungle built from parts (palms leaning
-- out to sea, broadleaf trees, stranglers, a few giant emergent trees hung with lianas); the
-- landmarks (the fisherman's shack, the bell stones, the wreck, the watchtower, the wayside
-- shrine, the Choir's ruined village, the keeper's graveyard on the cliffs) with things to search
-- at each; and the dock on the south beach where the boat is moored.
--
-- Terrain is written only inside Night 3's box (never Terrain:Clear()). Island-local coordinates
-- are night-local (origin O); the island's centre is (0, -10).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Wards = require(script.Parent.Wards)
local Hides = require(script.Parent.Hides)
local Nature = require(script.Parent.Parent.Parent.Map.Nature)
local Data = require(ReplicatedStorage.Shared.Nights.Night3)

local Island = {}

local O = Data.Layout.Origin
local C = Kit.C
local W = Kit.W
local M = Enum.Material
local rng = Random.new(1313)

local LIFT = 2 -- smooth terrain renders solid voxels ~2 studs proud of their cells (measured)
local SEA = 0 -- water surface (world y)
local PLATEAU = 15.6 -- ground around the temple
local IC = Vector2.new(0, -10)

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function coastR(a: number): number
	return 300
		+ 30 * math.noise(math.cos(a) * 1.3 + 11.2, math.sin(a) * 1.3 + 3.7, 0.5)
		+ 12 * math.noise(math.cos(a) * 4 + 2.1, math.sin(a) * 4 + 9.3, 1.5)
end

local CLIFF_A, CLIFF_W = 1.2, 1.15 -- cliffs face NNE, behind the temple
local function cliffW(a: number): number
	local d = math.abs((a - CLIFF_A + math.pi) % (2 * math.pi) - math.pi)
	return smooth((1 - d / CLIFF_W) * 2)
end

local function onRay(deg: number, e: number): Vector2
	local a = math.rad(deg)
	local r = coastR(a) * e
	return Vector2.new(IC.X + math.cos(a) * r, IC.Y + math.sin(a) * r)
end

-- Landmarks (island-local XZ) -----------------------------------------------------------------------
local SPOT = {
	Dock = onRay(-90, 0.9),
	Shack = onRay(-168, 0.8),
	Bell = onRay(-10, 0.6),
	Wreck = onRay(-128, 0.955),
	Tower = onRay(52, 0.84),
	Shrine = Vector2.new(12, -98),
	Cross = Vector2.new(-2, -36),
	Village = onRay(152, 0.62),
	Grave = onRay(100, 0.8),
}

local function toward(from: Vector2, to: Vector2, d: number): Vector2
	return from + (to - from).Unit * d
end

local PATHS = {
	{
		Vector2.new(0, 12),
		Vector2.new(-1, -14),
		SPOT.Cross,
		Vector2.new(-6, -96),
		Vector2.new(-3, -160),
		SPOT.Dock + Vector2.new(0, 6),
	},
	{ SPOT.Cross, Vector2.new(-70, -50), Vector2.new(-130, -56), toward(SPOT.Shack, IC, 12) },
	{ SPOT.Cross, Vector2.new(60, -26), toward(SPOT.Bell, IC, 14) },
	{ Vector2.new(-4, -150), Vector2.new(-60, -172), toward(SPOT.Wreck, IC, 12) },
	{ Vector2.new(22, 16), Vector2.new(60, 36), Vector2.new(94, 96), toward(SPOT.Tower, IC, 10) },
	-- West: the shack path on to the Choir's village.
	{ Vector2.new(-130, -56), Vector2.new(-152, 4), toward(SPOT.Village, IC, 6) },
	-- Round the temple's west side, up to the graveyard on the cliffs, and along to the tower.
	{ Vector2.new(-24, 14), Vector2.new(-82, 30), Vector2.new(-106, 96), Vector2.new(-104, 160) },
	{ SPOT.Village, Vector2.new(-104, 160), Vector2.new(-70, 204), SPOT.Grave },
	{ SPOT.Grave, Vector2.new(40, 226), toward(SPOT.Tower, IC, 9) },
}

local function segDist(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return (p - (a + ab * t)).Magnitude
end

local function pathDist(x: number, z: number): number
	local p = Vector2.new(x, z)
	local best = math.huge
	for _, path in PATHS do
		for i = 1, #path - 1 do
			best = math.min(best, segDist(p, path[i], path[i + 1]))
		end
	end
	return best
end

local function rectDist(x: number, z: number, x0: number, z0: number, x1: number, z1: number): number
	local dx = math.max(x0 - x, 0, x - x1)
	local dz = math.max(z0 - z, 0, z - z1)
	return math.sqrt(dx * dx + dz * dz)
end

-- The raw island shape: hills inland, sloping beaches, sheer cliffs to the north.
local function raw(x: number, z: number, calm: number): (number, number, number)
	local dx, dz = x - IC.X, z - IC.Y
	local a = math.atan2(dz, dx)
	local e = math.sqrt(dx * dx + dz * dz) / coastR(a)
	local cw = cliffW(a)
	local hills = 7 + 6 * math.noise(x / 130 + 0.31, z / 130 + 0.77, 2.1) + 4 * smooth(1 - e / 0.75)
	local inland = hills + 2.4 * math.noise(x / 36 + 0.13, z / 36 + 0.41, 4.4) * (1 - calm)
	local beach
	if e < 0.76 then
		beach = inland
	elseif e < 0.92 then
		beach = lerp(inland, 2.4, smooth((e - 0.76) / 0.16))
	elseif e < 1 then
		beach = lerp(2.4, 0.4, (e - 0.92) / 0.08)
	elseif e < 1.12 then
		beach = lerp(0.4, -8, smooth((e - 1) / 0.12))
	else
		beach = lerp(-8, -18, smooth((e - 1.12) / 0.25))
	end
	local top = math.max(inland, 15) + 7 * smooth((e - 0.55) / 0.35) + 3 * math.noise(x / 20 + 0.5, z / 20 + 0.5, 7.7)
	local cliff
	if e < 0.95 then
		cliff = lerp(inland, top, smooth((e - 0.5) / 0.42))
	elseif e < 1.01 then
		cliff = lerp(top, -14, smooth((e - 0.95) / 0.06))
	else
		cliff = -14 - 6 * smooth((e - 1.01) / 0.2)
	end
	return lerp(beach, cliff, cw), e, cw
end

local PADS = {
	{ pos = SPOT.Shack, r = 13 },
	{ pos = SPOT.Bell, r = 19 },
	{ pos = SPOT.Tower, r = 11 },
	{ pos = SPOT.Shrine, r = 7 },
	{ pos = SPOT.Cross, r = 9 },
	{ pos = SPOT.Dock, r = 8, h = 2.6 },
	{ pos = SPOT.Village, r = 22 },
	{ pos = SPOT.Grave, r = 20 },
}
for _, p in PADS do
	if not p.h then
		p.h = (raw(p.pos.X, p.pos.Y, 1))
	end
end

-- The final surface height (night-local y) and some facts about the spot.
local function field(x: number, z: number): (number, number, number, number)
	local pd = pathDist(x, z)
	local calm = smooth(1 - (pd - 3) / 5)
	local h, e, cw = raw(x, z, calm)
	for _, p in PADS do
		local d = (Vector2.new(x, z) - p.pos).Magnitude
		if d < p.r + 12 then
			h = lerp(h, p.h, smooth(1 - (d - p.r) / 12))
		end
	end
	-- The temple's plateau and the ground over the catacombs.
	h = lerp(h, PLATEAU, smooth(1 - rectDist(x, z, -66, 6, 66, 200) / 28))
	h = lerp(h, math.max(h, 15.6), smooth(1 - rectDist(x, z, -134, -12, 134, 142) / 22))
	return h, e, cw, pd
end
Island.field = field

local SAND = { [M.Sand] = true }
local function surfaceMaterial(x: number, z: number, h: number, e: number, cw: number, pd: number, slope: number)
	if cw > 0.45 and e > 0.9 then
		return if slope > 0.9 then M.Basalt else M.Rock
	end
	if slope > 1.15 then
		return M.Rock
	end
	if h < 3.4 and e > 0.78 then
		return M.Sand
	end
	if pd < 2.8 + math.noise(x / 6, z / 6, 1.7) * 1.6 then
		return M.Mud
	end
	if pd < 5 then
		return M.Ground
	end
	local n = math.noise(x / 24 + 0.2, z / 24 + 0.9, 3.3)
	if e > 0.72 and h < 5.5 then
		return if n > -0.1 then M.Sand else M.Grass
	end
	if n > 0.2 then
		return M.LeafyGrass
	elseif n < -0.28 then
		return M.Ground
	end
	return M.Grass
end

-- Terrain -------------------------------------------------------------------------------------------------
local X0, X1, Z0, Z1, Y0, Y1 = -392, 392, -400, 384, -24, 40
local FAR = 720

local function terrain()
	local T = workspace.Terrain
	local nx, ny, nz = (X1 - X0) / 4, (Y1 - Y0) / 4, (Z1 - Z0) / 4
	local H = table.create(nx + 2)
	local info = table.create(nx + 2)
	for i = 0, nx + 1 do
		local col, inf = table.create(nz + 2), table.create(nz + 2)
		local x = X0 + (i - 0.5) * 4
		for k = 0, nz + 1 do
			local z = Z0 + (k - 0.5) * 4
			local h, e, cw, pd = field(x, z)
			col[k] = h
			inf[k] = { e, cw, pd }
		end
		H[i], info[i] = col, inf
	end
	local mats, occ = table.create(nx), table.create(nx)
	for i = 1, nx do
		local mi, oi = table.create(ny), table.create(ny)
		for j = 1, ny do
			mi[j], oi[j] = table.create(nz), table.create(nz)
		end
		local x = X0 + (i - 0.5) * 4
		for k = 1, nz do
			local z = Z0 + (k - 0.5) * 4
			local h = H[i][k] - LIFT
			local f = info[i][k]
			local slope = (math.abs(H[i + 1][k] - H[i - 1][k]) + math.abs(H[i][k + 1] - H[i][k - 1])) / 8
			local top = surfaceMaterial(x, z, H[i][k], f[1], f[2], f[3], slope)
			local deep = if SAND[top] then M.Sand elseif top == M.Basalt or top == M.Rock then M.Rock else M.Ground
			for j = 1, ny do
				local y0 = Y0 + (j - 1) * 4
				local o = math.clamp((h - y0) / 4, 0, 1)
				local m, oc = M.Air, 0
				if y0 + 4 <= SEA then
					if (y0 + 4 == SEA and o < 0.5) or o <= 0 then
						m, oc = M.Water, 1
					else
						m, oc = (if f[1] > 0.98 then M.Sand else deep), o
					end
				elseif o > 0 then
					m, oc = (if h - y0 < 4 then top else deep), o
				end
				mi[j][k], oi[j][k] = m, oc
			end
		end
		mats[i], occ[i] = mi, oi
	end
	local region = Region3.new(O + Vector3.new(X0, Y0, Z0), O + Vector3.new(X1, Y1, Z1))
	T:WriteVoxels(region, 4, mats, occ)
	-- The open sea all around.
	local depth = SEA - Y0
	local function sea(x0: number, z0: number, x1: number, z1: number)
		local c = W((x0 + x1) / 2, Y0 + depth / 2, (z0 + z1) / 2)
		T:FillBlock(CFrame.new(c), Vector3.new(x1 - x0, depth, z1 - z0), M.Water)
	end
	sea(-FAR, -FAR, X0, FAR)
	sea(X1, -FAR, FAR, FAR)
	sea(X0, -FAR, X1, Z0)
	sea(X0, Z1, X1, FAR)
	-- Hollow out the catacombs, the stairwell and the temple's footprint.
	local function air(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number)
		T:FillBlock(
			CFrame.new(W((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)),
			Vector3.new(x1 - x0, y1 - y0, z1 - z0),
			M.Air
		)
	end
	air(-128, -12, -8, 128, 12, 140)
	air(-36, -12, 64, 36, 12, 184)
	air(-40, 12, 36, 40, 72, 196)
	air(-64, 12, 60, 64, 72, 100)
	-- The forecourt: under the paving.
	air(-32, 12, 8, 32, 40, 36)
end

-- Ground lookups --------------------------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain }

-- The terrain surface (world position) under island-local (x, z).
local function ground(x: number, z: number): Vector3
	local hit = workspace:Raycast(W(x, 90, z), Vector3.new(0, -140, 0), rayParams)
	if hit then
		return hit.Position
	end
	return W(x, (field(x, z)), z)
end
Island.ground = ground

-- Vegetation ------------------------------------------------------------------------------------------------
local LEAVES = {
	Color3.fromRGB(26, 44, 28),
	Color3.fromRGB(20, 36, 24),
	Color3.fromRGB(32, 46, 26),
	Color3.fromRGB(24, 40, 32),
	Color3.fromRGB(36, 42, 24),
}
local BARK = { Color3.fromRGB(58, 50, 40), Color3.fromRGB(50, 44, 38), Color3.fromRGB(66, 60, 50) }
local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function flatDir(): Vector3
	local a = rng:NextNumber() * math.pi * 2
	return Vector3.new(math.cos(a), 0, math.sin(a))
end

-- A flared foot where a trunk meets the ground (also what keeps it "standing on" the terrain).
local function rootFlare(m: Instance, base: Vector3, d: number, color: Color3)
	Kit.disc(m, base - Vector3.new(0, 0.4, 0), d, 1.1, color:Lerp(Color3.new(), 0.1), M.Wood, { CanCollide = false })
end

-- A palm: a ringed, curving trunk (leaning out to sea on the beaches), a crown of drooping fronds,
-- a dead brown frond hanging down the trunk, and a clump of nuts.
local function palm(parent: Instance, base: Vector3, s: number, lean: Vector3?)
	local m = Instance.new("Model")
	m.Name = "Palm"
	local dir = lean or flatDir()
	local h = (17 + rng:NextNumber() * 11) * s
	local bend = rng:NextNumber(0.16, 0.42)
	local bark = pick(BARK)
	local p = base - Vector3.new(0, 1.2, 0)
	for k = 1, 4 do
		local t = k / 4
		local q = base + Vector3.new(0, h * t, 0) + dir * (h * bend * t * t)
		local ring = if k % 2 == 0 then bark else bark:Lerp(Color3.new(), 0.14)
		Kit.limb(m, p, q, (1.5 - 0.45 * t) * s, ring, M.Wood, { CanCollide = k == 1 })
		p = q
	end
	rootFlare(m, base, 2.5 * s, bark)
	local leaf = pick(LEAVES)
	local n = rng:NextInteger(6, 7)
	for i = 1, n do
		local a = i * (math.pi * 2 / n) + rng:NextNumber(-0.3, 0.3)
		local len = (8 + rng:NextNumber() * 4) * s
		local cf = CFrame.new(p)
			* CFrame.Angles(0, a, 0)
			* CFrame.Angles(-math.rad(rng:NextNumber(16, 50)), 0, 0)
			* CFrame.new(0, 0, -len / 2)
		Kit.deco(
			m,
			Vector3.new((2.2 + rng:NextNumber() * 0.8) * s, 0.12, len),
			cf,
			leaf:Lerp(Color3.fromRGB(46, 52, 26), rng:NextNumber() * 0.3),
			M.LeafyGrass,
			{ CastShadow = true }
		)
	end
	-- One dead frond hanging straight down, the colour of old rope.
	local dead = (6 + rng:NextNumber() * 2) * s
	Kit.deco(
		m,
		Vector3.new(1.8 * s, 0.1, dead),
		CFrame.new(p)
			* CFrame.Angles(0, rng:NextNumber() * 6.28, 0)
			* CFrame.Angles(-math.rad(76), 0, 0)
			* CFrame.new(0, 0, -dead / 2),
		Color3.fromRGB(92, 76, 50),
		M.Grass
	)
	Kit.ball(
		m,
		p + Vector3.new(0.5, -0.9, 0.3),
		1.2 * s,
		Color3.fromRGB(58, 44, 30),
		M.Wood,
		{ CanCollide = false, CanQuery = false }
	)
	m.Parent = parent
end

-- A lumpy ellipsoid of leaves (a block with a sphere mesh, so it can be squashed).
local function canopy(parent: Instance, pos: Vector3, d: number, h: number, color: Color3)
	local p = Kit.part(
		parent,
		Vector3.new(d, h * 1.9, d * rng:NextNumber(0.75, 0.95)),
		CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), rng:NextNumber() * 6, rng:NextNumber(-0.15, 0.15)),
		color,
		M.LeafyGrass,
		{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = true, Name = "Canopy" }
	)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function broadleaf(parent: Instance, base: Vector3, s: number)
	local m = Instance.new("Model")
	m.Name = "JungleTree"
	local h = (26 + rng:NextNumber() * 14) * s
	local d = (2.2 + rng:NextNumber() * 0.9) * s
	local bark = pick(BARK):Lerp(Color3.fromRGB(84, 80, 70), 0.25)
	local mid = base + Vector3.new(rng:NextNumber(-1, 1), h * 0.55, rng:NextNumber(-1, 1))
	local top = mid + Vector3.new(rng:NextNumber(-1.5, 1.5), h * 0.45, rng:NextNumber(-1.5, 1.5))
	Kit.limb(m, base - Vector3.new(0, 1.5, 0), mid, d, bark, M.Wood)
	Kit.limb(m, mid, top, d * 0.72, bark, M.Wood, { CanCollide = false })
	rootFlare(m, base, d * 2.1, bark)
	for i = 1, 3 do
		local a = i * 2.1 + rng:NextNumber()
		local foot = base + Vector3.new(math.cos(a) * d * 1.7, -0.8, math.sin(a) * d * 1.7)
		Kit.limb(m, base + Vector3.new(0, 4.5 * s, 0), foot, d * 0.42, bark, M.Wood, { CanCollide = false })
	end
	local leaf = pick(LEAVES)
	for i = 1, 3 do
		local a = i * 2.1 + rng:NextNumber()
		local from = mid:Lerp(top, 0.35 + 0.2 * i)
		local tip = from + Vector3.new(math.cos(a) * 8 * s, 4.5 * s, math.sin(a) * 8 * s)
		Kit.limb(m, from, tip, d * 0.34, bark, M.Wood, { CanCollide = false, CanQuery = false })
		canopy(
			m,
			tip + Vector3.new(0, 1.2, 0),
			(11 + rng:NextNumber() * 6) * s,
			3 * s,
			leaf:Lerp(Color3.new(0, 0, 0), rng:NextNumber() * 0.2)
		)
	end
	canopy(m, top + Vector3.new(0, 1, 0), (15 + rng:NextNumber() * 6) * s, 4 * s, leaf)
	if rng:NextNumber() < 0.7 then
		local from = top + flatDir() * 5 * s
		Kit.limb(
			m,
			from,
			from - Vector3.new(0, h * rng:NextNumber(0.4, 0.75), 0),
			0.25,
			C.Vine,
			M.Grass,
			{ CanCollide = false, CanQuery = false, CastShadow = false }
		)
	end
	m.Parent = parent
end

-- A strangler tree: a squat trunk under a wide canopy, with roots hanging down all round it.
local function strangler(parent: Instance, base: Vector3, s: number)
	local m = Instance.new("Model")
	m.Name = "Strangler"
	local h = (17 + rng:NextNumber() * 6) * s
	local bark = Color3.fromRGB(74, 70, 60):Lerp(pick(BARK), 0.5)
	local top = base + Vector3.new(rng:NextNumber(-1, 1), h, rng:NextNumber(-1, 1))
	Kit.limb(m, base - Vector3.new(0, 1.5, 0), top, 3.3 * s, bark, M.Wood)
	rootFlare(m, base, 6.4 * s, bark)
	local leaf = pick(LEAVES)
	canopy(m, top + Vector3.new(0, 1.5, 0), (24 + rng:NextNumber() * 6) * s, 4 * s, leaf)
	canopy(
		m,
		top + flatDir() * 5 * s + Vector3.new(0, 4.5, 0),
		(14 + rng:NextNumber() * 5) * s,
		3.5 * s,
		leaf:Lerp(Color3.new(0, 0, 0), 0.15)
	)
	for i = 1, 6 do
		local a = i * (math.pi / 3) + rng:NextNumber(-0.3, 0.3)
		local r = rng:NextNumber(4, 10) * s
		local from = top + Vector3.new(math.cos(a) * r, -0.5, math.sin(a) * r)
		local to = Vector3.new(from.X + rng:NextNumber(-1.5, 1.5), base.Y - 1, from.Z + rng:NextNumber(-1.5, 1.5))
		Kit.limb(m, from, to, rng:NextNumber(0.35, 0.8) * s, bark, M.Wood, { CanCollide = false, CanQuery = false })
	end
	for _ = 1, 2 do
		local dir = flatDir()
		Kit.limb(
			m,
			top - Vector3.new(0, 3, 0),
			top + dir * 9 * s + Vector3.new(0, 2, 0),
			1.1 * s,
			bark,
			M.Wood,
			{ CanCollide = false, CanQuery = false }
		)
	end
	m.Parent = parent
end

-- A giant emergent tree standing over the canopy: buttress fins at its foot, a middle storey of
-- leaves on its branches, a wide flat crown far above, lianas hanging all the way down.
local function giant(parent: Instance, base: Vector3, s: number)
	local m = Instance.new("Model")
	m.Name = "GiantTree"
	local h = (46 + rng:NextNumber() * 14) * s
	local d = 4.4 * s
	local bark = Color3.fromRGB(100, 96, 84):Lerp(pick(BARK), 0.45)
	local mid = base + Vector3.new(rng:NextNumber(-1.5, 1.5), h * 0.5, rng:NextNumber(-1.5, 1.5))
	local top = mid + Vector3.new(rng:NextNumber(-2, 2), h * 0.5, rng:NextNumber(-2, 2))
	Kit.limb(m, base - Vector3.new(0, 1.5, 0), mid, d, bark, M.Wood)
	Kit.limb(m, mid, top, d * 0.64, bark, M.Wood, { CanCollide = false })
	rootFlare(m, base, d * 2.3, bark)
	for i = 1, 5 do
		local a = i * (math.pi * 2 / 5) + rng:NextNumber(-0.3, 0.3)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local len = (5 + rng:NextNumber() * 3.5) * s
		local fh = (7 + rng:NextNumber() * 5) * s
		local centre = base + out * (d * 0.35 + len / 2) + Vector3.new(0, fh / 2 - 0.9, 0)
		local fin = Instance.new("WedgePart")
		fin.Anchored = true
		fin.Size = Vector3.new(0.9 * s, fh, len)
		fin.CFrame = CFrame.lookAt(centre, centre + out)
		fin.Color = bark
		fin.Material = M.Wood
		fin.TopSurface = Enum.SurfaceType.Smooth
		fin.BottomSurface = Enum.SurfaceType.Smooth
		fin.Parent = m
	end
	local leaf = pick(LEAVES):Lerp(Color3.new(), 0.1)
	for i = 1, 3 do
		local a = i * 2.1 + rng:NextNumber()
		local from = base:Lerp(top, 0.58 + 0.08 * i)
		local tip = from + Vector3.new(math.cos(a) * 10 * s, 3 * s, math.sin(a) * 10 * s)
		Kit.limb(m, from, tip, d * 0.26, bark, M.Wood, { CanCollide = false, CanQuery = false })
		canopy(m, tip + Vector3.new(0, 1, 0), (13 + rng:NextNumber() * 5) * s, 2.6 * s, leaf)
	end
	canopy(m, top + Vector3.new(0, 1.5, 0), (30 + rng:NextNumber() * 8) * s, 4.5 * s, pick(LEAVES))
	for _ = 1, 3 do
		local from = top + flatDir() * rng:NextNumber(6, 13) * s
		local to = Vector3.new(from.X + rng:NextNumber(-2, 2), base.Y - 0.6, from.Z + rng:NextNumber(-2, 2))
		Kit.limb(
			m,
			from,
			to,
			rng:NextNumber(0.3, 0.5),
			C.Vine:Lerp(bark, 0.3),
			M.Wood,
			{ CanCollide = false, CanQuery = false, CastShadow = false }
		)
	end
	m.Parent = parent
end

local function fern(parent: Instance, base: Vector3)
	local leaf = pick(LEAVES):Lerp(Color3.fromRGB(50, 60, 30), rng:NextNumber() * 0.3)
	for i = 1, 4 do
		local a = i * 1.57 + rng:NextNumber() * 0.5
		local len = 2.5 + rng:NextNumber() * 2.4
		local cf = CFrame.new(base)
			* CFrame.Angles(0, a, 0)
			* CFrame.Angles(math.rad(20 + rng:NextNumber() * 25), 0, 0)
			* CFrame.new(0, 0, -len / 2)
		Kit.deco(parent, Vector3.new(0.9, 0.08, len), cf, leaf, M.LeafyGrass)
	end
end

local function bigLeaf(parent: Instance, base: Vector3)
	local leaf = pick(LEAVES)
	for i = 1, 3 do
		local a = i * 2.09 + rng:NextNumber(-0.4, 0.4)
		local len = 3.5 + rng:NextNumber() * 2.4
		local cf = CFrame.new(base + Vector3.new(0, 0.3, 0))
			* CFrame.Angles(0, a, 0)
			* CFrame.Angles(math.rad(30 + rng:NextNumber() * 25), 0, 0)
			* CFrame.new(0, 0, -len / 2)
		Kit.deco(parent, Vector3.new(2.6, 0.08, len), cf, leaf, M.Grass)
	end
end

-- Totems: a stake with a skull and rags, the Choir's way markers.
local function totem(parent: Instance, base: Vector3)
	local top = base + Vector3.new(rng:NextNumber(-0.4, 0.4), 6.5, rng:NextNumber(-0.4, 0.4))
	Kit.limb(parent, base - Vector3.new(0, 1, 0), top, 0.45, C.WoodDark, M.Wood)
	Kit.limb(
		parent,
		top - Vector3.new(1.4, 1.2, 0),
		top + Vector3.new(1.4, -1, 0.2),
		0.3,
		C.WoodDark,
		M.Wood,
		{ CanCollide = false }
	)
	Kit.skull(parent, CFrame.new(top + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, rng:NextNumber() * 6, 0), 1.1)
	Kit.deco(
		parent,
		Vector3.new(1.4, 2.6, 0.1),
		CFrame.new(top + Vector3.new(0.9, -2.4, 0.3)) * CFrame.Angles(0, rng:NextNumber(), 0.1),
		C.Robe,
		M.Fabric
	)
end

-- Landmarks -----------------------------------------------------------------------------------------------

local function g(v: Vector2): Vector3
	return ground(v.X, v.Y)
end

local function faceTo(from: Vector3, to: Vector3): CFrame
	return CFrame.lookAt(from, Vector3.new(to.X, from.Y, to.Z))
end

-- A cupboard you can hide in (shack). `cf` = floor centre, facing out (-Z).
local function cupboard(parent: Instance, cf: CFrame, lockers)
	local m = Instance.new("Model")
	m.Name = "Cupboard"
	local wood = Color3.fromRGB(70, 56, 42)
	Kit.part(m, Vector3.new(3.6, 7.6, 0.3), cf * CFrame.new(0, 3.8, 1.2), wood, M.WoodPlanks)
	Kit.part(m, Vector3.new(0.3, 7.6, 2.6), cf * CFrame.new(-1.8, 3.8, 0), wood, M.WoodPlanks)
	Kit.part(m, Vector3.new(0.3, 7.6, 2.6), cf * CFrame.new(1.8, 3.8, 0), wood, M.WoodPlanks)
	Kit.part(m, Vector3.new(3.9, 0.3, 2.9), cf * CFrame.new(0, 7.7, 0), wood, M.WoodPlanks)
	local door = Kit.part(
		m,
		Vector3.new(1.7, 7.2, 0.2),
		cf * CFrame.new(-0.88, 3.7, -1.2),
		wood:Lerp(Color3.new(), 0.2),
		M.WoodPlanks
	)
	Kit.part(
		m,
		Vector3.new(1.7, 7.2, 0.2),
		cf * CFrame.new(0.88, 3.7, -1.25) * CFrame.Angles(0, 0.12, 0),
		wood:Lerp(Color3.new(), 0.2),
		M.WoodPlanks
	)
	Kit.hideSpot(
		m,
		door,
		"Hide",
		"Cupboard",
		cf * CFrame.new(0, 3.1, 0.1),
		cf * CFrame.new(0, 3.1, -3.4),
		cf * CFrame.new(0.05, 5.4, -1.0),
		lockers,
		"DoorCreak"
	)
	m.Parent = parent
end

-- The fisherman's stilt shack on the west beach.
local function shack(parent: Instance, out)
	local f = Instance.new("Model")
	f.Name = "Shack"
	f.Parent = parent
	local c = g(SPOT.Shack)
	local cf = faceTo(c + Vector3.new(0, 3, 0), W(IC.X, 0, IC.Y)) -- floor top, front (-Z) to the island
	local plank = Color3.fromRGB(88, 74, 58)
	local dark = Color3.fromRGB(58, 48, 38)
	Kit.part(f, Vector3.new(14, 0.6, 12), cf * CFrame.new(0, -0.3, 0), plank, M.WoodPlanks)
	for _, sx in { -6.5, 6.5 } do
		for _, sz in { -5.5, 0, 5.5 } do
			Kit.part(f, Vector3.new(0.8, 8, 0.8), cf * CFrame.new(sx, -4.5, sz), dark, M.Wood)
		end
	end
	-- Walls: back, sides, front with a doorway; a window on one side.
	Kit.part(f, Vector3.new(14, 9.5, 0.5), cf * CFrame.new(0, 4.75, 5.75), plank, M.WoodPlanks)
	Kit.part(f, Vector3.new(0.5, 9.5, 12), cf * CFrame.new(6.75, 4.75, 0), plank, M.WoodPlanks)
	Kit.part(f, Vector3.new(0.5, 3, 12), cf * CFrame.new(-6.75, 1.5, 0), plank, M.WoodPlanks)
	Kit.part(f, Vector3.new(0.5, 3, 12), cf * CFrame.new(-6.75, 8, 0), plank, M.WoodPlanks)
	Kit.part(f, Vector3.new(0.5, 3.5, 4), cf * CFrame.new(-6.75, 4.75, -4), plank, M.WoodPlanks)
	Kit.part(f, Vector3.new(0.5, 3.5, 4), cf * CFrame.new(-6.75, 4.75, 4), plank, M.WoodPlanks)
	Kit.part(f, Vector3.new(4.5, 9.5, 0.5), cf * CFrame.new(-4.75, 4.75, -5.75), plank, M.WoodPlanks)
	Kit.part(f, Vector3.new(4.5, 9.5, 0.5), cf * CFrame.new(4.75, 4.75, -5.75), plank, M.WoodPlanks)
	Kit.part(f, Vector3.new(5, 1, 0.5), cf * CFrame.new(0, 9, -5.75), plank, M.WoodPlanks)
	-- Sagging roof.
	Kit.part(
		f,
		Vector3.new(16, 0.5, 8),
		cf * CFrame.new(0, 10.6, -3) * CFrame.Angles(math.rad(14), 0, 0),
		dark,
		M.WoodPlanks
	)
	Kit.part(
		f,
		Vector3.new(16, 0.5, 8),
		cf * CFrame.new(0, 10.6, 3) * CFrame.Angles(math.rad(-14), 0, 0.03),
		dark,
		M.WoodPlanks
	)
	-- Steps up from the sand.
	local s0 = cf * CFrame.new(0, -3, -12)
	local s1 = cf * CFrame.new(0, 0, -6)
	Kit.part(
		f,
		Vector3.new(4.6, 0.6, (s1.Position - s0.Position).Magnitude + 0.5),
		CFrame.lookAt((s0.Position + s1.Position) / 2, s1.Position) * CFrame.new(0, -0.3, 0),
		plank,
		M.WoodPlanks
	)
	-- Inside: a cot, a table, nets, a cold lantern, the cupboard.
	Kit.part(f, Vector3.new(3, 1.2, 6.5), cf * CFrame.new(4.6, 0.6, 1.5), dark, M.Wood)
	Kit.part(f, Vector3.new(2.8, 0.3, 6.2), cf * CFrame.new(4.6, 1.35, 1.5), Color3.fromRGB(80, 72, 60), M.Fabric)
	Kit.part(f, Vector3.new(3.5, 2.8, 2.5), cf * CFrame.new(-3, 1.4, 3.5), dark, M.Wood)
	for _ = 1, 3 do
		Kit.deco(
			f,
			Vector3.new(rng:NextNumber(2, 4), rng:NextNumber(2, 4), 0.1),
			cf * CFrame.new(rng:NextNumber(-5, 5), rng:NextNumber(3, 7), 5.4),
			Color3.fromRGB(110, 100, 80),
			M.Fabric,
			{ Transparency = 0.3 }
		)
	end
	cupboard(f, cf * CFrame.new(-4.4, 0, 0.5) * CFrame.Angles(0, math.rad(-90), 0), out.Lockers)
	local chest, lid, open =
		Kit.chest(f, cf * CFrame.new(4.5, 0, -3.6) * CFrame.Angles(0, math.rad(90), 0), 3, 1.7, 1.9)
	Kit.searchable(out, chest, { label = "Sea chest", lid = lid, lidOpen = open, area = "Island", place = "Shack" })
	local box, boxLid, boxOpen = Kit.chest(f, cf * CFrame.new(-3, 2.8, 3.4), 1.6, 0.7, 1, Color3.fromRGB(60, 74, 70))
	Kit.searchable(
		out,
		box,
		{ label = "Tackle box", time = 1, lid = boxLid, lidOpen = boxOpen, area = "Island", place = "Shack" }
	)
	local log = Kit.book(f, cf * CFrame.new(4.6, 1.5, 2.6) * CFrame.Angles(0, 0.3, 0), Color3.fromRGB(56, 50, 40))
	Kit.readable(
		out,
		log,
		"Logbook",
		"A fisherman's log: \"Old Marrow had the boat's spark plug buried with him. His tomb's up past the temple.\""
	)
	Kit.scrawl(
		f,
		cf * CFrame.new(0, 5.5, 5.45) * CFrame.Angles(0, math.pi, 0),
		Vector2.new(8, 1.6),
		"THEY COME AT DUSK IN THEIR ROBES",
		C.BloodWet
	)
	table.insert(out.FuelSpots, { CFrame = cf * CFrame.new(1.5, 0, 3.2), Place = "the fisherman's shack" })
	Wards.add(f, { pos = (cf * CFrame.new(0, -3, -16)).Position, radius = 5, kind = "Lantern", zone = "Island" })
	table.insert(out.Nodes.Island, (cf * CFrame.new(0, 2, 0)).Position)
	table.insert(out.IslandCoins, (cf * CFrame.new(-3, 3.2, 3.5)).Position)
end

-- A ring of standing stones with a toppled bell frame in the middle.
local function bellCircle(parent: Instance, out)
	local f = Instance.new("Model")
	f.Name = "BellCircle"
	f.Parent = parent
	local c = g(SPOT.Bell)
	local stone = Color3.fromRGB(78, 78, 74)
	for i = 1, 9 do
		local a = i * (math.pi * 2 / 9) + rng:NextNumber(-0.1, 0.1)
		local p = c + Vector3.new(math.cos(a) * 15, 0, math.sin(a) * 15)
		local h = rng:NextNumber(7, 12)
		if i == 4 or i == 7 then
			Kit.part(
				f,
				Vector3.new(3, 2.2, h),
				CFrame.new(p + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, -a + 0.4, 0.1),
				stone,
				M.Slate
			)
		else
			Kit.part(
				f,
				Vector3.new(3, h, 2.2),
				CFrame.new(p + Vector3.new(0, h / 2 - 1, 0))
					* CFrame.Angles(rng:NextNumber(-0.08, 0.08), -a + math.pi / 2, rng:NextNumber(-0.1, 0.1)),
				stone,
				M.Slate
			)
			Kit.deco(
				f,
				Vector3.new(2, 1.2, 0.1),
				CFrame.new(p + Vector3.new(0, h * 0.6, 0))
					* CFrame.Angles(0, -a - math.pi / 2, 0)
					* CFrame.new(0, 0, -1.15),
				C.Sigil,
				M.Neon,
				{ Transparency = 0.6 }
			)
		end
	end
	-- The bell frame, fallen over, and the bell on its side.
	local frame = Color3.fromRGB(64, 52, 40)
	Kit.limb(f, c + Vector3.new(-5, 0.6, 4), c + Vector3.new(-1, 0.6, 8), 1, frame, M.Wood)
	Kit.limb(f, c + Vector3.new(4, 0.6, 3), c + Vector3.new(7, 0.6, -2), 1, frame, M.Wood)
	Kit.limb(f, c + Vector3.new(-3, 0.6, 6), c + Vector3.new(6, 0.6, 0.5), 0.9, frame, M.Wood)
	local bell = Kit.part(
		f,
		Vector3.new(4.5, 4.2, 4.2),
		CFrame.new(c + Vector3.new(4.5, 2, 5)) * CFrame.Angles(0, 0.7, 0),
		Color3.fromRGB(76, 90, 72),
		M.CorrodedMetal
	)
	bell.Shape = Enum.PartType.Cylinder
	Kit.ball(f, bell.CFrame * CFrame.new(2.3, 0, 0).Position, 3.6, Color3.fromRGB(70, 84, 66), M.CorrodedMetal)
	Wards.add(f, { pos = c + Vector3.new(-3, 0, -3), radius = 6, kind = "Brazier", zone = "Island", shadows = true })
	table.insert(
		out.FuelSpots,
		{ CFrame = CFrame.new(c + Vector3.new(6.5, 0, 8.5)) * CFrame.Angles(0, 2, 0), Place = "the bell stones" }
	)
	table.insert(out.Nodes.Island, c + Vector3.new(9, 2, -8))
	table.insert(out.IslandCoins, c + Vector3.new(-9, 0.8, 6))
	out.Bell = bell
	local up = ground(c.X - O.X - 10, c.Z - O.Z + 4)
	local urn, lid, open = Kit.urn(f, CFrame.new(up - Vector3.new(0, 0.2, 0)), 1.1)
	Kit.searchable(out, urn, { label = "Offering urn", lid = lid, lidOpen = open, area = "Island", place = "Bell" })
end

-- A wreck on the south-west beach: ribs of a broken hull half in the sand.
local function wreck(parent: Instance, out)
	local f = Instance.new("Model")
	f.Name = "Wreck"
	f.Parent = parent
	local c = g(SPOT.Wreck)
	local cf = faceTo(c, W(IC.X, 0, IC.Y)) * CFrame.Angles(0, math.rad(70), 0) * CFrame.Angles(0, 0, math.rad(-18))
	local wood = Color3.fromRGB(70, 58, 46)
	Kit.part(f, Vector3.new(1.4, 1.2, 30), cf * CFrame.new(0, 0, 0), wood, M.Wood)
	for i = -3, 3 do
		local z = i * 4.2
		for _, s in { -1, 1 } do
			local p0 = cf * CFrame.new(0, 0, z)
			local p1 = cf * CFrame.new(s * 4.5, 2.5, z)
			local p2 = cf * CFrame.new(s * 5.2, 6.5 - math.abs(i) * 0.4, z + s * 0.2)
			Kit.limb(f, p0.Position, p1.Position, 0.6, wood, M.Wood)
			if (i + s) % 3 ~= 0 then
				Kit.limb(f, p1.Position, p2.Position, 0.5, wood, M.Wood, { CanCollide = false })
			end
		end
	end
	for _, s in { -1, 1 } do
		Kit.part(
			f,
			Vector3.new(0.4, 2.4, 16),
			cf * CFrame.new(s * 4.4, 1.8, -5) * CFrame.Angles(0, 0, s * math.rad(-30)),
			wood,
			M.WoodPlanks
		)
	end
	Kit.limb(f, (cf * CFrame.new(0, 1, 3)).Position, (cf * CFrame.new(-6, 3, 20)).Position, 0.9, wood, M.Wood)
	for i = 1, 4 do
		local p = c + flatDir() * rng:NextNumber(7, 16)
		local gp = ground(p.X - O.X, p.Z - O.Z)
		if i <= 2 then
			local body, lid, open =
				Kit.crate(f, CFrame.new(gp - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, rng:NextNumber() * 6, 0))
			Kit.searchable(out, body, { label = "Crate", lid = lid, lidOpen = open, area = "Island", place = "Wreck" })
			continue
		end
		-- (Washed up, stove in and half buried: it looks like a crate, so you can dig through it.)
		local broken = Kit.part(
			f,
			Vector3.new(2.4, 2.2, 2.4),
			CFrame.new(gp + Vector3.new(0, 0.7, 0))
				* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber() * 6, rng:NextNumber(-0.3, 0.3)),
			Color3.fromRGB(80, 66, 48),
			M.WoodPlanks
		)
		broken.Name = "Crate"
		Kit.searchable(out, broken, { label = "Broken crate", time = 1.2, area = "Island", place = "Wreck" })
	end
	table.insert(
		out.FuelSpots,
		{ CFrame = cf * CFrame.new(0, 0.6, 4) * CFrame.Angles(0, 0, math.rad(18)), Place = "the wreck" }
	)
	local wp = ground((cf * CFrame.new(10, 0, -6)).Position.X - O.X, (cf * CFrame.new(10, 0, -6)).Position.Z - O.Z)
	Wards.add(f, { pos = wp, radius = 4.6, kind = "Lantern", zone = "Island" })
	local np = ground((cf * CFrame.new(-10, 0, 8)).Position.X - O.X, (cf * CFrame.new(-10, 0, 8)).Position.Z - O.Z)
	table.insert(out.Nodes.Island, np + Vector3.new(0, 2, 0))
end

-- A ruined watchtower on the cliff top, looking out over the storm.
local function tower(parent: Instance, out)
	local f = Instance.new("Model")
	f.Name = "Watchtower"
	f.Parent = parent
	local c = g(SPOT.Tower)
	local inward = (W(IC.X, 0, IC.Y) - c) * Vector3.new(1, 0, 1)
	local doorA = math.atan2(inward.Z, inward.X)
	local stone = Color3.fromRGB(74, 72, 68)
	Kit.disc(f, c + Vector3.new(0, 0.2, 0), 15, 1, C.TempleDark, M.Cobblestone)
	for i = 0, 13 do
		local a = i * (math.pi * 2 / 14)
		local d = math.abs((a - doorA + math.pi) % (2 * math.pi) - math.pi)
		if d > 0.5 then
			local h = 8 + 10 * math.abs(math.noise(i * 0.7 + 0.3, 2.2)) * 2 + (if d > 2.4 then 8 else 0)
			local p = c + Vector3.new(math.cos(a) * 7.5, h / 2 - 0.5, math.sin(a) * 7.5)
			Kit.part(
				f,
				Vector3.new(2.2, h, 3.6),
				CFrame.new(p) * CFrame.Angles(0, -a, 0),
				stone:Lerp(C.Moss, rng:NextNumber() * 0.3),
				M.Cobblestone
			)
		end
	end
	for _ = 1, 6 do
		local p = c + flatDir() * rng:NextNumber(9, 14)
		Kit.part(
			f,
			Vector3.new(2.4, 1.6, 2),
			CFrame.new(p) * CFrame.Angles(rng:NextNumber(), rng:NextNumber() * 6, rng:NextNumber()),
			stone,
			M.Cobblestone
		)
	end
	Wards.add(f, {
		pos = c + Vector3.new(0, 0.7, 0),
		radius = 4.5,
		kind = "Brazier",
		zone = "Island",
		shadows = true,
		range = 22,
	})
	table.insert(out.FuelSpots, {
		CFrame = CFrame.new(c + Vector3.new(-math.cos(doorA) * 5.6, 0.7, -math.sin(doorA) * 5.6)),
		Place = "the watchtower",
	})
	local cp = c + Vector3.new(math.cos(doorA + 1.9) * 5, 0.7, math.sin(doorA + 1.9) * 5)
	local chest, lid, open = Kit.chest(f, CFrame.lookAt(cp, Vector3.new(c.X, cp.Y, c.Z)), 2.8, 1.6, 1.8)
	Kit.searchable(
		out,
		chest,
		{ label = "Keeper's chest", lid = lid, lidOpen = open, area = "Island", place = "Tower" }
	)
	table.insert(out.Nodes.Island, c + inward.Unit * 14 + Vector3.new(0, 2, 0))
	table.insert(out.IslandCoins, c + Vector3.new(math.cos(doorA + 2) * 5, 1.5, math.sin(doorA + 2) * 5))
end

-- A wayside shrine on the main path.
local function shrine(parent: Instance, out)
	local f = Instance.new("Model")
	f.Name = "Shrine"
	f.Parent = parent
	local c = g(SPOT.Shrine)
	local stone = Color3.fromRGB(84, 82, 76)
	for k = 0, 3 do
		local s = 3.2 - k * 0.6
		Kit.part(
			f,
			Vector3.new(s, 0.9, s),
			CFrame.new(c + Vector3.new(0, 0.45 + k * 0.9, 0)) * CFrame.Angles(0, rng:NextNumber(), 0),
			stone,
			M.Slate
		)
	end
	Kit.skull(f, CFrame.new(c + Vector3.new(0, 4.1, 0)) * CFrame.Angles(0, math.rad(90), 0), 1.2)
	Kit.candleCluster(f, c + Vector3.new(0, 3.6, 0), rng, 3, 0.9, false)
	Wards.add(f, { pos = c + Vector3.new(4, 0, 2), radius = 4.4, kind = "Lantern", zone = "Island" })
	Kit.bones(f, CFrame.new(c + Vector3.new(-1.5, 0, 1.5)), rng, 5)
	local bp = ground(c.X - O.X - 3, c.Z - O.Z - 2.4)
	local box, lid, open = Kit.chest(
		f,
		CFrame.lookAt(bp - Vector3.new(0, 0.1, 0), Vector3.new(c.X, bp.Y - 0.1, c.Z)),
		1.8,
		1,
		1.2,
		C.WoodDark
	)
	Kit.searchable(
		out,
		box,
		{ label = "Offering box", time = 1.1, lid = lid, lidOpen = open, area = "Island", place = "Shrine" }
	)
end

-- The Choir's village ------------------------------------------------------------------------------------------
-- Where they lived before they moved under the temple: plank huts round a cold fire pit, all
-- their doors turned to the post in the middle. Every hut was left in a hurry.

local HUT_KIT = { "urn", "crate", "chest", "basket", "chest" }

-- One hut on `cf` (floor centre, doorway = -Z). `kind` picks what's inside to search.
local function hut(parent: Instance, cf: CFrame, out, kind: string, collapsed: boolean, hide: boolean)
	local m = Instance.new("Model")
	m.Name = "Hut"
	m.Parent = parent
	local wood = Color3.fromRGB(76, 62, 46):Lerp(Color3.fromRGB(58, 54, 44), rng:NextNumber())
	local thatch = Color3.fromRGB(84, 74, 50):Lerp(Color3.fromRGB(58, 56, 38), rng:NextNumber())
	local hw, hd, hh = 9, 8, 6.5
	Kit.part(
		m,
		Vector3.new(hw + 0.6, 1.6, hd + 0.6),
		cf * CFrame.new(0, -0.62, 0),
		wood:Lerp(Color3.new(), 0.3),
		M.WoodPlanks
	)
	Kit.part(m, Vector3.new(hw, hh, 0.4), cf * CFrame.new(0, hh / 2, hd / 2), wood, M.WoodPlanks)
	for _, s in { -1, 1 } do
		Kit.part(m, Vector3.new(0.4, hh, hd), cf * CFrame.new(s * hw / 2, hh / 2, 0), wood, M.WoodPlanks)
		Kit.part(m, Vector3.new(3, hh, 0.4), cf * CFrame.new(s * 3, hh / 2, -hd / 2), wood, M.WoodPlanks)
	end
	Kit.part(m, Vector3.new(3, 1.4, 0.4), cf * CFrame.new(0, hh - 0.7, -hd / 2), wood, M.WoodPlanks)
	local run = hd / 2 + 0.8
	local rise = 3
	local ang = math.atan2(rise, run)
	local len = math.sqrt(run * run + rise * rise) + 0.4
	for _, s in { -1, 1 } do
		if collapsed and s == -1 then
			-- The front of the roof has come down into the hut, one edge on the floor.
			Kit.part(
				m,
				Vector3.new(hw - 0.6, 0.5, len),
				cf * CFrame.new(0.6, hh * 0.5 + 0.1, -0.6) * CFrame.Angles(math.rad(-38), 0.12, 0.08),
				thatch,
				M.Grass
			)
		else
			Kit.part(
				m,
				Vector3.new(hw + 1.6, 0.5, len),
				cf * CFrame.new(0, hh + rise / 2, s * run / 2) * CFrame.Angles(s * ang, 0, 0),
				thatch,
				M.Grass
			)
		end
	end
	-- A bedroll, kicked aside.
	Kit.deco(
		m,
		Vector3.new(2.2, 0.3, 5),
		cf * CFrame.new(-2.6, 0.15, -1.2) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0),
		Color3.fromRGB(70, 58, 46),
		M.Fabric
	)
	if hide then
		cupboard(m, cf * CFrame.new(2.4, 0, 2.3), out.Lockers)
	end
	local at = cf * CFrame.new(if hide then -2.4 else 2.4, 0, 2.4)
	local body, lid, open
	if kind == "urn" then
		body, lid, open = Kit.urn(m, at, 0.95)
	elseif kind == "crate" then
		body, lid, open = Kit.crate(m, at * CFrame.Angles(0, 0.3, 0), 0.9)
	elseif kind == "basket" then
		body, lid, open = Kit.urn(m, at, 0.85, Color3.fromRGB(110, 92, 58))
	else
		body, lid, open = Kit.chest(m, at, 2.6, 1.5, 1.7)
	end
	local label = if kind == "urn"
		then "Pot"
		elseif kind == "crate" then "Crate"
		elseif kind == "basket" then "Basket"
		else "Chest"
	Kit.searchable(out, body, { label = label, lid = lid, lidOpen = open, area = "Island", place = "Village" })
	if collapsed then
		Kit.robeHeap(m, cf * CFrame.new(1.5, 0, -1.5), rng)
	end
end

local function village(parent: Instance, out)
	local f = Instance.new("Model")
	f.Name = "Village"
	f.Parent = parent
	local c = g(SPOT.Village)
	for i = 1, 5 do
		local a = math.rad(i * 72 + 20)
		local p = ground(SPOT.Village.X + math.cos(a) * 15, SPOT.Village.Y + math.sin(a) * 15)
		local cf = CFrame.lookAt(p, Vector3.new(c.X, p.Y, c.Z))
		hut(f, cf, out, HUT_KIT[i], i == 3, i == 4)
	end
	-- The cold fire pit, ringed with stones, and the Choir's post with its robes and bell.
	Kit.disc(f, c + Vector3.new(0, 0.05, 0), 5, 0.3, Color3.fromRGB(30, 28, 26), M.Slate, { CanCollide = false })
	for k = 1, 7 do
		local a = k * (math.pi * 2 / 7)
		Kit.part(
			f,
			Vector3.new(1.4, 0.9, 1.1),
			CFrame.new(c + Vector3.new(math.cos(a) * 2.9, 0.2, math.sin(a) * 2.9))
				* CFrame.Angles(0, -a, rng:NextNumber(-0.2, 0.2)),
			Color3.fromRGB(70, 70, 66),
			M.Slate
		)
	end
	Kit.bones(f, CFrame.new(c + Vector3.new(0, 0.2, 0)), rng, 4)
	local postAt = c + Vector3.new(0, 0, 6.5)
	Kit.limb(f, postAt - Vector3.new(0, 1, 0), postAt + Vector3.new(0, 11, 0), 0.7, C.WoodDark, M.Wood)
	Kit.limb(f, postAt + Vector3.new(-2.6, 9, 0), postAt + Vector3.new(2.6, 9, 0), 0.45, C.WoodDark, M.Wood)
	for _, s in { -1, 1 } do
		Kit.deco(
			f,
			Vector3.new(1.6, 4.2, 0.15),
			CFrame.new(postAt + Vector3.new(s * 2, 6.7, 0)) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), s * 0.06),
			C.Robe,
			M.Fabric
		)
	end
	local bell = Kit.part(
		f,
		Vector3.new(1.2, 1.4, 1.4),
		CFrame.new(postAt + Vector3.new(0, 10.2, -0.6)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(76, 90, 72),
		M.CorrodedMetal,
		{ CanCollide = false, Shape = Enum.PartType.Cylinder }
	)
	bell.Name = "VillageBell"
	-- The notice board.
	local nb = ground(SPOT.Village.X - 7, SPOT.Village.Y - 5)
	local ncf = CFrame.lookAt(nb, Vector3.new(c.X, nb.Y, c.Z))
	for _, s in { -1, 1 } do
		Kit.part(f, Vector3.new(0.4, 6, 0.4), ncf * CFrame.new(s * 1.8, 2.4, 0), C.WoodDark, M.Wood)
	end
	local board = Kit.part(f, Vector3.new(4.2, 2.6, 0.25), ncf * CFrame.new(0, 4, 0), C.Wood, M.WoodPlanks)
	local notice = Kit.part(
		f,
		Vector3.new(1.8, 2, 0.05),
		board.CFrame * CFrame.new(-0.6, 0, -0.15) * CFrame.Angles(0, 0, 0.06),
		Color3.fromRGB(190, 178, 146),
		M.SmoothPlastic,
		{ CanCollide = false }
	)
	Kit.readable(out, notice, "Notice", 'Nailed up: "BY ORDER OF THE CHOIR. No boat leaves Blackwick until it is fed."')
	-- A drying rack of fish nobody came back for.
	local rk = ground(SPOT.Village.X + 6, SPOT.Village.Y - 7)
	local rcf = CFrame.lookAt(rk, Vector3.new(c.X, rk.Y, c.Z))
	for _, s in { -1, 1 } do
		Kit.part(f, Vector3.new(0.35, 5, 0.35), rcf * CFrame.new(s * 2.4, 2, 0), C.WoodDark, M.Wood)
	end
	Kit.limb(
		f,
		(rcf * CFrame.new(-2.6, 4.2, 0)).Position,
		(rcf * CFrame.new(2.6, 4.2, 0)).Position,
		0.25,
		C.WoodDark,
		M.Wood
	)
	for k = -1, 1 do
		Kit.deco(f, Vector3.new(0.5, 1.6, 0.12), rcf * CFrame.new(k * 1.4, 3.3, 0), C.BoneDark, M.SmoothPlastic)
	end
	local bp = ground(SPOT.Village.X + 8.5, SPOT.Village.Y - 4.5)
	local basket, lid, open = Kit.urn(f, CFrame.new(bp - Vector3.new(0, 0.15, 0)), 0.9, Color3.fromRGB(110, 92, 58))
	Kit.searchable(out, basket, { label = "Basket", lid = lid, lidOpen = open, area = "Island", place = "Village" })
	for _ = 1, 2 do
		local rp = ground(SPOT.Village.X + rng:NextNumber(-9, 9), SPOT.Village.Y + rng:NextNumber(-9, 9))
		Kit.robeHeap(f, CFrame.new(rp) * CFrame.Angles(0, rng:NextNumber() * 6, 0), rng)
	end
	Wards.add(f, { pos = c + Vector3.new(-4, 0, -3.5), radius = 5, kind = "Brazier", zone = "Island", shadows = true })
	Kit.scrawl(f, ncf * CFrame.new(0, 5.6, -0.15), Vector2.new(4, 0.7), "IT IS FED OR WE ARE", C.BloodWet)
	table.insert(out.FuelSpots, {
		CFrame = CFrame.new(ground(SPOT.Village.X - 3, SPOT.Village.Y + 7)) * CFrame.Angles(0, 1.2, 0),
		Place = "the village",
	})
	table.insert(out.Nodes.Island, c + Vector3.new(0, 2, -9))
	table.insert(out.Nodes.Island, ground(SPOT.Village.X + 26, SPOT.Village.Y + 4) + Vector3.new(0, 2, 0))
	out.Village = c
end

-- The keeper's graveyard on the cliffs behind the temple: a low wall, crooked stones (two graves
-- dug open from below), a dead tree, and the lighthouse keeper's tomb, locked with an iron gate.
local function graveyard(parent: Instance, out)
	local f = Instance.new("Model")
	f.Name = "Graveyard"
	f.Parent = parent
	local c = g(SPOT.Grave)
	local cf = faceTo(c, W(0, c.Y - O.Y, 90)) -- front (-Z) looks down at the temple
	local stone = Color3.fromRGB(80, 80, 76)
	local function onGround(lx: number, lz: number): CFrame
		local wp = (cf * CFrame.new(lx, 0, lz)).Position
		local gp = ground(wp.X - O.X, wp.Z - O.Z)
		return CFrame.new(gp) * (cf - cf.Position)
	end
	-- Low wall, with the way in at the front and a breach on the east side.
	for _, seg in
		{
			{ -18, -14, -3, -14 },
			{ 3, -14, 18, -14 },
			{ -18, 19, 18, 19 },
			{ -18, -14, -18, 19 },
			{ 18, -14, 18, 0 },
			{ 18, 6, 18, 19 },
		}
	do
		-- In short lengths, each set on the ground under it (the cliff top isn't flat).
		local a, b = Vector3.new(seg[1], 0, seg[2]), Vector3.new(seg[3], 0, seg[4])
		local len = (b - a).Magnitude
		local pieces = math.max(1, math.ceil(len / 6))
		for k = 0, pieces - 1 do
			local p0, p1 = a:Lerp(b, k / pieces), a:Lerp(b, (k + 1) / pieces)
			local mid = onGround((p0.X + p1.X) / 2, (p0.Z + p1.Z) / 2)
			local size =
				Vector3.new(math.max(1, math.abs(p1.X - p0.X) + 0.4), 2.6, math.max(1, math.abs(p1.Z - p0.Z) + 0.4))
			if rng:NextNumber() < 0.88 then
				Kit.part(
					f,
					size,
					mid * CFrame.new(0, 0.2, 0),
					stone:Lerp(C.Moss, rng:NextNumber() * 0.4),
					M.Cobblestone
				)
			end
		end
	end
	-- Rows of graves.
	local open = {}
	local n = 0
	for _, z in { -9, -4, 1 } do
		for _, x in { -14, -9.5, -5, 5, 9.5, 14 } do
			n += 1
			local base = onGround(x + rng:NextNumber(-0.6, 0.6), z)
			local h = rng:NextNumber(2.2, 3.4)
			Kit.part(
				f,
				Vector3.new(1.9, h, 0.45),
				base
					* CFrame.new(0, h / 2 - 0.7, 1.8)
					* CFrame.Angles(
						rng:NextNumber(-0.15, 0.15),
						rng:NextNumber(-0.15, 0.15),
						rng:NextNumber(-0.14, 0.14)
					),
				stone:Lerp(Color3.fromRGB(60, 62, 58), rng:NextNumber()),
				M.Slate
			)
			if n == 4 or n == 15 then
				-- Dug open from below: a black hole and the earth thrown up round it.
				Kit.deco(
					f,
					Vector3.new(1.8, 0.06, 3.6),
					base * CFrame.new(0, 0.05, -0.4),
					Color3.fromRGB(8, 7, 6),
					M.SmoothPlastic
				)
				for _, s in { -1, 1 } do
					Kit.part(
						f,
						Vector3.new(1, 0.7, 3.8),
						base * CFrame.new(s * 1.35, 0.15, -0.4) * CFrame.Angles(0, 0, s * 0.3),
						Color3.fromRGB(50, 40, 30),
						M.Mud,
						{ CanCollide = false }
					)
				end
				Kit.part(
					f,
					Vector3.new(1.8, 0.3, 3.6),
					base * CFrame.new(2.6, 0.25, -0.8) * CFrame.Angles(0, 0.5, 0.15),
					C.WoodDark,
					M.WoodPlanks,
					{ CanCollide = false }
				)
				table.insert(open, (base * CFrame.new(0, 0, -0.4)).Position)
			else
				Kit.part(
					f,
					Vector3.new(1.8, 0.5, 3.6),
					base * CFrame.new(0, 0.05, -0.4),
					Color3.fromRGB(46, 42, 34),
					M.Mud,
					{ CanCollide = false }
				)
			end
		end
	end
	out.OpenGraves = open
	-- Grave urns on the two front corners.
	for _, x in { -15.5, 15.5 } do
		local u, lid, opened =
			Kit.urn(f, onGround(x, -11.8) * CFrame.new(0, -0.15, 0), 0.9, stone:Lerp(Color3.new(), 0.25))
		Kit.searchable(
			out,
			u,
			{ label = "Grave urn", lid = lid, lidOpen = opened, area = "Island", place = "Graveyard" }
		)
	end
	local dt = (cf * CFrame.new(-12, 0, 12)).Position
	local treeBase = ground(dt.X - O.X, dt.Z - O.Z)
	local dead = Nature.deadTree(f, treeBase, rng, 1.05)
	rootFlare(dead, treeBase, 3.4, Color3.fromRGB(60, 56, 50))

	-- The tomb.
	local mcf = onGround(0, 11)
	local mstone = Color3.fromRGB(88, 88, 84)
	local T = Instance.new("Model")
	T.Name = "Tomb"
	T.Parent = f
	local mh = 9
	Kit.part(T, Vector3.new(15, 1.4, 13), mcf * CFrame.new(0, -0.5, 0), C.TempleDark, M.Slate)
	Kit.part(T, Vector3.new(7, 0.6, 2.4), mcf * CFrame.new(0, -0.1, -7.6), C.TempleDark, M.Slate)
	Kit.part(T, Vector3.new(15, mh, 1), mcf * CFrame.new(0, mh / 2, 6), mstone, M.Limestone)
	for _, s in { -1, 1 } do
		Kit.part(T, Vector3.new(1, mh, 13), mcf * CFrame.new(s * 7, mh / 2, 0), mstone, M.Limestone)
		Kit.part(T, Vector3.new(5, mh, 1), mcf * CFrame.new(s * 4.5, mh / 2, -6), mstone, M.Limestone)
		local col = Kit.part(
			T,
			Vector3.new(mh, 1.2, 1.2),
			mcf * CFrame.new(s * 2.7, mh / 2, -6.9) * CFrame.Angles(0, 0, math.rad(90)),
			mstone:Lerp(Color3.new(1, 1, 1), 0.08),
			M.Marble
		)
		col.Shape = Enum.PartType.Cylinder
	end
	Kit.part(T, Vector3.new(4, mh - 7, 1), mcf * CFrame.new(0, 7 + (mh - 7) / 2, -6), mstone, M.Limestone)
	Kit.part(T, Vector3.new(16.4, 1, 14.6), mcf * CFrame.new(0, mh + 0.5, -0.3), C.TempleDark, M.Slate)
	Kit.part(T, Vector3.new(12, 1, 11), mcf * CFrame.new(0, mh + 1.5, 0), C.TempleDark, M.Slate)
	Kit.scrawl(
		T,
		mcf * CFrame.new(0, 8, -6.55),
		Vector2.new(9, 1),
		"ELIAS MARROW · KEEPER OF THE LIGHT",
		Color3.fromRGB(170, 166, 150),
		Enum.Font.Garamond
	)
	-- The gate: iron bars on a stile, padlocked.
	local gate = Instance.new("Model")
	gate.Name = "TombGate"
	local stile = Kit.part(gate, Vector3.new(0.3, 7, 0.3), mcf * CFrame.new(-1.85, 3.5, -6), C.Iron, M.Metal)
	stile.Name = "Stile"
	for k = 1, 5 do
		Kit.part(gate, Vector3.new(0.16, 7, 0.16), mcf * CFrame.new(-1.85 + k * 0.65, 3.5, -6), C.Iron, M.Metal)
	end
	for _, y in { 0.5, 3.6, 6.7 } do
		Kit.part(gate, Vector3.new(3.9, 0.22, 0.22), mcf * CFrame.new(0, y, -6), C.Iron, M.Metal)
	end
	Kit.part(
		gate,
		Vector3.new(0.45, 0.55, 0.3),
		mcf * CFrame.new(1.7, 3.3, -6.25),
		C.Rust,
		M.CorrodedMetal,
		{ CanCollide = false }
	)
	gate.PrimaryPart = stile
	gate.Parent = T
	out.TombGate =
		{ Model = gate, Hinge = mcf * CFrame.new(-2, 3.5, -6), Position = (mcf * CFrame.new(0, 3, -6)).Position }
	-- Inside: two stone coffins either side of the aisle, an urn on a plinth at the back.
	out.TombContainers = {}
	for _, s in { -1, 1 } do
		local bcf = mcf * CFrame.new(s * 3.7, 0.2, 1.4)
		Kit.part(T, Vector3.new(3, 2.4, 7), bcf * CFrame.new(0, 1.2, 0), mstone:Lerp(C.Bone, 0.1), M.Limestone)
		local lid = Kit.part(T, Vector3.new(3.3, 0.5, 7.4), bcf * CFrame.new(0, 2.65, 0), mstone, M.Limestone)
		local opened = lid.CFrame * CFrame.new(-s * 1.3, 0.05, 0.7) * CFrame.Angles(0, -s * 0.16, s * 0.05)
		table.insert(
			out.TombContainers,
			Kit.searchable(out, lid, {
				label = "Stone coffin",
				time = 2.4,
				noise = 24,
				sound = "N3StoneScrape",
				lid = lid,
				lidOpen = opened,
				area = "Tomb",
				place = "Tomb",
			})
		)
		Kit.candleCluster(T, (bcf * CFrame.new(-s * 2.1, -0.2, -2.6)).Position, rng, 2, 0.4, s == 1)
	end
	Kit.part(T, Vector3.new(2.6, 2.2, 1.6), mcf * CFrame.new(0, 1.1 + 0.2, 4.6), mstone, M.Limestone)
	local urn, ulid, uopen = Kit.urn(T, mcf * CFrame.new(0, 2.2 + 0.2, 4.6), 0.75, Color3.fromRGB(60, 62, 58))
	table.insert(
		out.TombContainers,
		Kit.searchable(out, urn, { label = "Funeral urn", lid = ulid, lidOpen = uopen, area = "Tomb", place = "Tomb" })
	)
	Wards.add(f, { pos = onGround(5, -18).Position, radius = 4.6, kind = "Lantern", zone = "Island" })
	table.insert(out.FuelSpots, {
		CFrame = onGround(-8, -12.5) * CFrame.Angles(0, 0.7, 0),
		Place = "the graveyard",
	})
	table.insert(out.Nodes.Island, (cf * CFrame.new(0, 2, -6)).Position)
	table.insert(out.Nodes.Island, (cf * CFrame.new(0, 2, -24)).Position)
	out.Graveyard = c
	out.GraveFrame = cf
end

-- The dock and the boat ------------------------------------------------------------------------------------------
local function boat(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Boat"
	local paint = Color3.fromRGB(46, 62, 64)
	local wood = Color3.fromRGB(86, 70, 52)
	local hull =
		Kit.part(m, Vector3.new(5.6, 0.5, 11.6), cf * CFrame.new(0, 0.45, 1.2), wood, M.WoodPlanks, { Name = "Hull" })
	for _, s in { -1, 1 } do
		Kit.part(m, Vector3.new(0.4, 3, 12.2), cf * CFrame.new(s * 2.95, 0.9, 1), paint, M.WoodPlanks)
		Kit.part(
			m,
			Vector3.new(0.4, 3, 4.62),
			cf * CFrame.new(s * 1.47, 0.9, -6.8) * CFrame.Angles(0, s * 0.679, 0),
			paint,
			M.WoodPlanks
		)
		Kit.part(m, Vector3.new(0.5, 0.3, 12.4), cf * CFrame.new(s * 2.95, 2.5, 1), wood, M.Wood)
	end
	Kit.part(m, Vector3.new(6.3, 3, 0.4), cf * CFrame.new(0, 0.9, 7.2), paint, M.WoodPlanks)
	Kit.part(m, Vector3.new(2.6, 0.4, 2), cf * CFrame.new(0, 0.5, -5.6), wood, M.WoodPlanks)
	for _, z in { -1.5, 3.4 } do
		Kit.part(m, Vector3.new(5.5, 0.3, 1.3), cf * CFrame.new(0, 1.6, z), wood, M.Wood)
	end
	-- Outboard motor on the transom.
	local motor = Kit.part(
		m,
		Vector3.new(1.5, 1.9, 1.8),
		cf * CFrame.new(0, 3.2, 7.9),
		Color3.fromRGB(40, 40, 42),
		M.Metal,
		{ Name = "Motor" }
	)
	Kit.part(m, Vector3.new(1.55, 0.5, 1.85), cf * CFrame.new(0, 4.35, 7.9), Color3.fromRGB(120, 36, 30), M.Metal)
	Kit.part(m, Vector3.new(0.35, 3.6, 0.35), cf * CFrame.new(0, 0.6, 8.3), Color3.fromRGB(36, 36, 38), M.Metal)
	Kit.part(
		m,
		Vector3.new(0.4, 1.4, 0.2),
		cf * CFrame.new(0, -1, 8.6),
		Color3.fromRGB(50, 50, 52),
		M.Metal,
		{ CanCollide = false }
	)
	Kit.limb(
		m,
		(cf * CFrame.new(0, 3.4, 6.9)).Position,
		(cf * CFrame.new(0, 3.2, 5)).Position,
		0.25,
		Color3.fromRGB(30, 30, 30),
		M.Metal,
		{ CanCollide = false }
	)
	-- The fuel tank on the floorboards, its line to the motor and the rubber primer bulb on it.
	local tank = Kit.part(
		m,
		Vector3.new(1.4, 1.1, 2),
		cf * CFrame.new(1.6, 1.25, 5.4),
		Color3.fromRGB(130, 30, 26),
		M.Metal,
		{ Name = "Tank" }
	)
	Kit.part(m, Vector3.new(0.3, 0.25, 0.3), cf * CFrame.new(1.6, 1.9, 4.8), Color3.fromRGB(40, 40, 40), M.Metal)
	Kit.limb(
		m,
		(cf * CFrame.new(1.2, 1.5, 6.3)).Position,
		(cf * CFrame.new(0.3, 2.6, 7.1)).Position,
		0.16,
		Color3.fromRGB(26, 26, 26),
		M.Rubber,
		{ CanCollide = false }
	)
	local bulb = Kit.part(
		m,
		Vector3.new(0.6, 0.42, 0.42),
		CFrame.lookAt((cf * CFrame.new(0.8, 2, 6.7)).Position, (cf * CFrame.new(0.3, 2.6, 7.1)).Position)
			* CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(30, 30, 30),
		M.Rubber,
		{ CanCollide = false, Name = "Bulb", Shape = Enum.PartType.Ball }
	)
	bulb.Size = Vector3.new(0.62, 0.46, 0.46)
	-- An empty spark-plug socket on the motor's side, a wire hanging loose.
	local socket = Kit.part(
		m,
		Vector3.new(0.3, 0.3, 0.3),
		cf * CFrame.new(-0.85, 3.6, 7.9) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(20, 20, 20),
		M.Metal,
		{ CanCollide = false, Name = "PlugSocket", Shape = Enum.PartType.Cylinder }
	)
	Kit.limb(
		m,
		(cf * CFrame.new(-0.85, 4.1, 7.6)).Position,
		(cf * CFrame.new(-1.1, 3.2, 7.3)).Position,
		0.08,
		Color3.fromRGB(140, 30, 26),
		M.Plastic,
		{ CanCollide = false }
	)
	-- A lantern on a pole at the bow (comes on with the engine).
	Kit.part(m, Vector3.new(0.2, 4, 0.2), cf * CFrame.new(0, 2.6, -5.2), wood, M.Wood)
	local lamp = Kit.part(
		m,
		Vector3.new(0.7, 0.9, 0.7),
		cf * CFrame.new(0, 4.9, -5.2),
		Color3.fromRGB(255, 200, 120),
		M.Glass,
		{ Transparency = 0.35, CanCollide = false, Name = "Lamp" }
	)
	local light = Kit.flameLight(lamp, Color3.fromRGB(255, 190, 120), 22, 1.4, false, 0.08)
	light.Enabled = false
	m.PrimaryPart = hull
	m.Parent = parent
	return m, motor, lamp, tank, bulb, socket
end

local function dock(parent: Instance, out)
	local f = Instance.new("Model")
	f.Name = "Dock"
	f.Parent = parent
	local land = SPOT.Dock
	local deckY = 3.6
	local plank = Color3.fromRGB(92, 78, 62)
	local post = Color3.fromRGB(56, 46, 36)
	local z0, z1 = land.Y + 6, land.Y - 58
	-- Deck, plank by plank (a few missing), on posts.
	local n = 0
	for z = z0, z1 + 1, -2 do
		n += 1
		if n % 9 ~= 5 then
			Kit.part(
				f,
				Vector3.new(8, 0.4, 1.8),
				Kit.CF(land.X + rng:NextNumber(-0.15, 0.15), deckY - 0.2, z)
					* CFrame.Angles(0, rng:NextNumber(-0.03, 0.03), 0),
				plank:Lerp(post, rng:NextNumber() * 0.4),
				M.WoodPlanks
			)
		end
	end
	-- Hidden stringers so the gaps don't trip anyone.
	for _, s in { -1, 1 } do
		Kit.block(f, land.X + s * 3.2 - 0.4, deckY - 1.2, z1, land.X + s * 3.2 + 0.4, deckY - 0.4, z0 + 1, post, M.Wood)
	end
	Kit.block(
		f,
		land.X - 4,
		deckY - 0.6,
		z1,
		land.X + 4,
		deckY - 0.4,
		z0 + 1,
		post,
		M.Wood,
		{ Transparency = 1, CastShadow = false }
	)
	for z = z0 - 2, z1, -8 do
		for _, s in { -1, 1 } do
			Kit.part(f, Vector3.new(0.9, 14, 0.9), Kit.CF(land.X + s * 4.2, deckY - 6.5, z), post, M.Wood)
		end
	end
	-- A ramp up from the sand onto the deck.
	local gr = ground(land.X, land.Y + 12)
	local top = W(land.X, deckY, z0)
	Kit.part(
		f,
		Vector3.new(7, 0.5, (top - gr).Magnitude + 0.6),
		CFrame.lookAt((gr + top) / 2, top) * CFrame.new(0, -0.25, 0),
		plank,
		M.WoodPlanks
	)
	-- A post with a dead lamp at the far end, mooring posts, coiled rope.
	Kit.part(f, Vector3.new(0.6, 7, 0.6), Kit.CF(land.X - 3.6, deckY + 3.5, z1 + 4), post, M.Wood)
	Kit.part(
		f,
		Vector3.new(1, 1.2, 1),
		Kit.CF(land.X - 3.6, deckY + 7.4, z1 + 4),
		Color3.fromRGB(40, 40, 40),
		M.CorrodedMetal
	)
	Kit.disc(f, W(land.X - 2, deckY + 0.15, z1 + 8), 1.6, 0.3, C.Rope, M.Fabric, { CanCollide = false })
	-- The fisherman's locker, padlocked, on the west side of the deck.
	local lcf = Kit.CF(land.X - 2.6, deckY, z1 + 23) * CFrame.Angles(0, math.rad(-90), 0) -- front faces the deck
	local lwood = Color3.fromRGB(62, 74, 70)
	local body = Kit.part(f, Vector3.new(2.6, 4.6, 1.6), lcf * CFrame.new(0, 2.3, 0.1), lwood, M.WoodPlanks)
	body.Name = "Locker"
	local door = Kit.part(
		f,
		Vector3.new(2.5, 4.4, 0.15),
		lcf * CFrame.new(0, 2.3, -0.78),
		lwood:Lerp(Color3.new(), 0.2),
		M.WoodPlanks,
		{ CanCollide = false }
	)
	local doorOpen = lcf * CFrame.new(-1.25, 2.3, -0.78) * CFrame.Angles(0, math.rad(100), 0) * CFrame.new(1.25, 0, 0)
	local pad = Kit.part(f, Vector3.new(0.25, 0.5, 0.4), lcf * CFrame.new(1.4, 2.4, -0.7), C.Rust, M.CorrodedMetal, {
		CanCollide = false,
		Name = "Padlock",
	})
	Kit.searchable(
		out,
		body,
		{ label = "Fisherman's locker", lid = door, lidOpen = doorOpen, area = "Locker", place = "Dock" }
	)
	out.Locker = {
		Body = body,
		Padlock = pad,
		PadHome = pad.CFrame,
		PadDrop = lcf * CFrame.new(1.7, 0.15, -1.3) * CFrame.Angles(0, 0.6, math.rad(90)),
	}
	-- The boat, moored on the east side near the end.
	local bcf = Kit.CF(land.X + 8.3, SEA, z1 + 9)
	local b, motor, lamp, tank, bulb, socket = boat(f, bcf)
	Kit.limb(
		f,
		(bcf * CFrame.new(2.6, 2.4, -5)).Position,
		W(land.X + 4.2, deckY + 0.4, z1 + 2),
		0.18,
		C.Rope,
		M.Fabric,
		{ CanCollide = false, CanQuery = false }
	)
	out.Boat = {
		Model = b,
		Motor = motor,
		Lamp = lamp,
		Tank = tank,
		Bulb = bulb,
		BulbSize = bulb.Size,
		Socket = socket,
		Home = b:GetPivot(),
		Seat = bcf * CFrame.new(0, 2.2, 1),
	}
	out.Dock =
		{ Land = W(land.X, deckY, z0), End = W(land.X, deckY, z1 + 4), BoardFrom = W(land.X + 2.5, deckY + 2, z1 + 9) }
	Wards.add(f, {
		pos = ground(land.X + 9, land.Y + 14),
		radius = 6,
		kind = "Lantern",
		zone = "Island",
		shadows = true,
		range = 24,
	})
	table.insert(out.Nodes.Island, W(land.X, deckY + 2, z1 + 14))
	table.insert(out.Nodes.Island, W(land.X, deckY + 2, z0 - 6))
end

-- Boundary: invisible walls out in the water so nobody swims away from the island.
local function boundary(parent: Instance)
	local n = 56
	local r = 372
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * math.pi * 2
		local p = W(IC.X + math.cos(a) * r, 20, IC.Y + math.sin(a) * r)
		Kit.part(
			parent,
			Vector3.new(2 * math.pi * r / n + 2, 90, 3),
			CFrame.new(p) * CFrame.Angles(0, -a + math.pi / 2, 0),
			Color3.new(0, 0, 0),
			M.SmoothPlastic,
			{ Transparency = 1, CanQuery = false, CastShadow = false, Name = "Boundary" }
		)
	end
end

-- Build ------------------------------------------------------------------------------------------------------------
function Island.build(parent: Instance, out: { [string]: any })
	local f = Instance.new("Folder")
	f.Name = "Island"
	f.Parent = parent
	out.FuelSpots = {}
	out.IslandCoins = {}
	out.Nodes.Island = {}
	terrain()

	shack(f, out)
	bellCircle(f, out)
	wreck(f, out)
	tower(f, out)
	shrine(f, out)
	village(f, out)
	graveyard(f, out)
	dock(f, out)
	boundary(f)

	-- Path-side wards: an old candle circle at the crossroads and two jungle ritual clearings.
	Wards.add(f, { pos = ground(SPOT.Cross.X - 13, SPOT.Cross.Y - 4), radius = 5, kind = "Circle", zone = "Island" })
	for _, p in { Vector2.new(-96, -118), Vector2.new(104, 58), Vector2.new(-118, 52) } do
		Wards.add(f, { pos = ground(p.X, p.Y), radius = 5, kind = "Circle", zone = "Island" })
	end
	-- Patrol nodes all over the island (on the paths and in the trees between them).
	for _, p in
		{
			Vector2.new(0, 2),
			Vector2.new(-1, -60),
			Vector2.new(-5, -128),
			Vector2.new(-3, -190),
			Vector2.new(-60, -50),
			Vector2.new(-120, -58),
			Vector2.new(48, -26),
			Vector2.new(-50, -170),
			Vector2.new(70, -120),
			Vector2.new(-80, 10),
			Vector2.new(-130, 100),
			Vector2.new(80, 60),
			Vector2.new(130, 10),
			Vector2.new(-80, 200),
			Vector2.new(80, 190),
			Vector2.new(-160, -120),
			Vector2.new(150, -110),
			Vector2.new(-152, 4),
			Vector2.new(-106, 96),
			Vector2.new(-104, 160),
			Vector2.new(-70, 204),
			Vector2.new(40, 226),
			Vector2.new(200, -60),
			Vector2.new(214, 50),
			Vector2.new(-220, -140),
			Vector2.new(120, -196),
			Vector2.new(-110, -226),
			Vector2.new(-210, 110),
			Vector2.new(150, 130),
		}
	do
		table.insert(out.Nodes.Island, ground(p.X, p.Y) + Vector3.new(0, 2, 0))
	end

	-- What vegetation must keep clear of.
	local clear = {}
	for _, w in Wards.list do
		table.insert(clear, { p = Vector2.new(w.pos.X - O.X, w.pos.Z - O.Z), r = w.radius + 5 })
	end
	for _, n in out.Nodes.Island do
		table.insert(clear, { p = Vector2.new(n.X - O.X, n.Z - O.Z), r = 6 })
	end
	for _, p in PADS do
		table.insert(clear, { p = p.pos, r = p.r + 3 })
	end
	for _, s in out.FuelSpots do
		table.insert(clear, { p = Vector2.new(s.CFrame.X - O.X, s.CFrame.Z - O.Z), r = 5 })
	end
	local function blocked(x: number, z: number, margin: number): boolean
		if rectDist(x, z, -42, 0, 42, 200) < margin or rectDist(x, z, -66, 54, 66, 106) < margin then
			return true
		end
		if math.abs(x - SPOT.Dock.X) < 10 + margin and z < SPOT.Dock.Y + 14 then
			return true
		end
		if pathDist(x, z) < 4.5 + margin then
			return true
		end
		for _, c in clear do
			if (Vector2.new(x, z) - c.p).Magnitude < c.r + margin then
				return true
			end
		end
		return false
	end

	local veg = Instance.new("Folder")
	veg.Name = "Jungle"
	veg.Parent = f
	local CELL = 22
	for gx = -352, 352, CELL do
		for gz = -360, 340, CELL do
			local x = gx + rng:NextNumber(-CELL * 0.42, CELL * 0.42)
			local z = gz + rng:NextNumber(-CELL * 0.42, CELL * 0.42)
			local h, e, cw = field(x, z)
			if e > 0.95 or (cw > 0.4 and e > 0.88) or h < 1.5 then
				continue
			end
			if not blocked(x, z, 3) and rng:NextNumber() < 0.68 then
				local base = ground(x, z)
				local roll = rng:NextNumber()
				local s = rng:NextNumber(0.85, 1.2)
				if e > 0.74 then
					-- Beach palms lean out to sea.
					local outward = Vector3.new(x - IC.X, 0, z - IC.Y).Unit
					if roll < 0.82 then
						palm(veg, base, s, (outward + flatDir() * 0.6).Unit)
					else
						broadleaf(veg, base, s * 0.85)
					end
				elseif roll < 0.06 and e < 0.68 and not blocked(x, z, 9) then
					giant(veg, base, s)
				elseif roll < 0.46 then
					broadleaf(veg, base, s)
				elseif roll < 0.64 then
					strangler(veg, base, s)
				elseif roll < 0.8 then
					-- Young palms in the understorey.
					palm(veg, base, s * rng:NextNumber(0.55, 0.95))
				elseif roll < 0.9 then
					local dead = Nature.deadTree(veg, base, rng, s * 0.9)
					rootFlare(dead, base, 3 * s, Color3.fromRGB(64, 58, 50))
				end
			end
			-- Undergrowth between the trees.
			local ux, uz = x + rng:NextNumber(-7, 7), z + rng:NextNumber(-7, 7)
			if not blocked(ux, uz, 0.5) then
				local base = ground(ux, uz)
				local r = rng:NextNumber()
				if r < 0.45 then
					fern(veg, base)
				elseif r < 0.78 then
					bigLeaf(veg, base)
				elseif r < 0.9 then
					Nature.rockCluster(veg, base, rng)
				end
			end
		end
	end

	-- Hiding bushes along the paths and around the landmarks; totems marking the way.
	local bushes = 0
	for _, path in PATHS do
		for i = 1, #path - 1 do
			local a, b = path[i], path[i + 1]
			local len = (b - a).Magnitude
			local dir = (b - a).Unit
			local side = Vector2.new(-dir.Y, dir.X)
			local t = rng:NextNumber(6, 20)
			while t < len do
				local s = if rng:NextNumber() < 0.5 then -1 else 1
				local p = a + dir * t + side * s * rng:NextNumber(8, 11)
				if not blocked(p.X, p.Y, -2) then
					local h, e = field(p.X, p.Y)
					if e < 0.93 and h > 1.5 and rectDist(p.X, p.Y, -42, 0, 42, 200) > 2 then
						Nature.bush(veg, ground(p.X, p.Y), rng, true)
						bushes += 1
					end
				end
				if rng:NextNumber() < 0.3 then
					local q = a + dir * t - side * s * 5.5
					totem(veg, ground(q.X, q.Y))
				end
				t += rng:NextNumber(26, 40)
			end
		end
	end
	out.BushCount = bushes
	out.IslandCenter = W(IC.X, 0, IC.Y)

	-- More hiding places and more to search round the landmarks, fitted in among the trees that
	-- grew (Hides; its own Random, so the jungle above is the same as ever).
	local keepClear = {}
	for _, s in out.FuelSpots do
		table.insert(keepClear, { p = s.CFrame.Position, r = 3 })
	end
	for _, c in out.IslandCoins do
		table.insert(keepClear, { p = c, r = 1.5 })
	end
	table.insert(keepClear, { p = out.Dock.Land, r = 6 })
	local extra = Hides.island(f, out, {
		ground = ground,
		field = field,
		pathDist = pathDist,
		rectDist = rectDist,
		SPOT = SPOT,
		IC = IC,
		O = O,
		veg = veg,
		keep = keepClear,
	})
	for _, n in extra do
		table.insert(out.Nodes.Island, n)
	end
	-- The boat is sitting low, half full of rainwater (bail it out: Objectives).
	local b = out.Boat
	local hull = b.Model:FindFirstChild("Hull") :: BasePart
	local bilge = Kit.part(
		b.Model,
		Vector3.new(5, 0.6, 10.4),
		hull.CFrame * CFrame.new(0, 0.55, 0),
		Color3.fromRGB(18, 26, 28),
		M.Glass,
		{
			Transparency = 0.2,
			Reflectance = 0.18,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Name = "Bilge",
		}
	)
	local tin = Kit.part(
		b.Model,
		Vector3.new(0.9, 0.8, 0.8),
		hull.CFrame * CFrame.new(-1.6, 1.75, -2.7) * CFrame.Angles(0, 0, math.rad(90)), -- on the bow seat
		Color3.fromRGB(96, 92, 84),
		M.CorrodedMetal,
		{ CanCollide = false, Shape = Enum.PartType.Cylinder, Name = "BailingTin" }
	)
	b.Bilge, b.BilgeHome, b.BilgeSize, b.Tin = bilge, b.Home:ToObjectSpace(bilge.CFrame), bilge.Size, tin
end

return Island
