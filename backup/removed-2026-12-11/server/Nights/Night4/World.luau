-- ModuleScript → Server.Nights.Night4.World
-- The land: terrain (a flat forest floor, Lake Sundown, Mirror Lake, Sundown Creek, the rock
-- ridges that wall the camp in, rolling hills, the mountains at the edges), the roads painted
-- into it, invisible boundary walls, and (after the buildings are up) the forest itself.
--
--   World.build(root, out)        terrain + roads + walls; yields a few frames (raycasts need it)
--   World.finish(root, out, cap)  paths, trees, brush, rocks and the far treeline, planted until
--                                 the night's folder holds `cap` descendants
--   World.roadNearest(x, z)       → distance, road name, closest point (local Vector2), tangent
--   World.waterAt(x, z)           → "Lake" | "Creek" | nil (local coords) and the surface height
--
-- Terrain stays inside the night's box (|x|, |z| ≤ Layout.Half around the origin). Never
-- Terrain:Clear(). The land sits at surface y ≈ 2 (Layout.Ground); water surfaces at y = 0.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Data = require(ReplicatedStorage.Shared.Nights.Night4)
local Kit = require(script.Parent.Kit)
local Nature = require(script.Parent.Parent.Parent.Map.Nature)

local World = {}

local L = Data.Layout
local O = L.Origin
local M = Enum.Material
local HALF = L.Half
local LIFT = 2 -- rendered surface sits ~2 studs above the solid voxel top
local WATER = L.Water
local LAND = L.Ground

local function W(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Geometry ------------------------------------------------------------------------------------------------

local function segDist(px: number, pz: number, ax: number, az: number, bx: number, bz: number): (number, number)
	local dx, dz = bx - ax, bz - az
	local len2 = dx * dx + dz * dz
	local t = if len2 > 0 then math.clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0, 1) else 0
	local cx, cz = ax + dx * t, az + dz * t
	return math.sqrt((px - cx) ^ 2 + (pz - cz) ^ 2), t
end

local function polyDist(points: { Vector2 }, px: number, pz: number): (number, Vector2, Vector2)
	local best, bp, bt = math.huge, points[1], Vector2.new(1, 0)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local d, t = segDist(px, pz, a.X, a.Y, b.X, b.Y)
		if d < best then
			best = d
			bp = a:Lerp(b, t)
			bt = (b - a).Unit
		end
	end
	return best, bp, bt
end
World.polyDist = polyDist

local ROAD_NAMES = {}
for name in L.Roads do
	table.insert(ROAD_NAMES, name)
end
table.sort(ROAD_NAMES)
World.ROAD_NAMES = ROAD_NAMES

-- Nearest road: distance from its edge (negative = on it), name, closest centreline point, tangent.
function World.roadNearest(x: number, z: number): (number, string?, Vector2?, Vector2?)
	local best, bn, bp, bt = math.huge, nil, nil, nil
	for _, name in ROAD_NAMES do
		local r = L.Roads[name]
		local d, p, t = polyDist(r.points, x, z)
		d -= r.half
		if d < best then
			best, bn, bp, bt = d, name, p, t
		end
	end
	return best, bn, bp, bt
end

local function ellipseE(lake, x: number, z: number): number
	local dx, dz = (x - lake.c.X) / lake.r.X, (z - lake.c.Y) / lake.r.Y
	local e = math.sqrt(dx * dx + dz * dz)
	-- The far (south) shores wander a little; the camp side stays exactly where Layout says.
	if dz < 0 then
		local a = math.atan2(dz, dx)
		e /= 1 + 0.045 * math.sin(a * 3 + 1.1) * math.min(1, -dz * 2) + 0.025 * math.sin(a * 7 + 2.3)
	end
	return e
end

-- Surface height of one lake at (x, z) (2 = dry land), and the studs-per-e scale used.
local function lakeH(lake, x: number, z: number): number
	-- Outside 1.25 radii nothing is lake (ellipseE's shore wobble is < 7%).
	if math.abs(x - lake.c.X) > lake.r.X * 1.25 or math.abs(z - lake.c.Y) > lake.r.Y * 1.25 then
		return LAND
	end
	local e = ellipseE(lake, x, z)
	if e > 1.2 then
		return LAND
	end
	-- Studs per unit of e along the local normal: blend of the radii by direction.
	local dx, dz = (x - lake.c.X), (z - lake.c.Y)
	local len = math.sqrt(dx * dx + dz * dz)
	local cx = if len > 0 then math.abs(dx) / len else 1
	local r = lake.r.X * cx + lake.r.Y * (1 - cx)
	local studs = (e - 1) * r -- + outside the shore, - inside
	if studs >= 0 then
		return LAND * smooth(studs / 12)
	end
	return -14 * smooth(-studs / 45)
end

-- The creek as flat number arrays plus a padded bounding box (the height field calls this ~200k times).
local CREEK_X, CREEK_Z = {}, {}
local CREEK_BOX = { math.huge, math.huge, -math.huge, -math.huge }
do
	local pad = L.Creek.half + 12
	for i, p in L.Creek.points do
		CREEK_X[i], CREEK_Z[i] = p.X, p.Y
		CREEK_BOX[1] = math.min(CREEK_BOX[1], p.X - pad)
		CREEK_BOX[2] = math.min(CREEK_BOX[2], p.Y - pad)
		CREEK_BOX[3] = math.max(CREEK_BOX[3], p.X + pad)
		CREEK_BOX[4] = math.max(CREEK_BOX[4], p.Y + pad)
	end
end

local function creekH(x: number, z: number): number
	if x < CREEK_BOX[1] or z < CREEK_BOX[2] or x > CREEK_BOX[3] or z > CREEK_BOX[4] then
		return LAND
	end
	local c = L.Creek
	local reach = c.half + 12
	local d = math.huge
	for i = 1, #CREEK_X - 1 do
		local ax, az, bx, bz = CREEK_X[i], CREEK_Z[i], CREEK_X[i + 1], CREEK_Z[i + 1]
		-- Cheap reject: the point is outside this segment's padded box.
		if
			x >= math.min(ax, bx) - reach
			and x <= math.max(ax, bx) + reach
			and z >= math.min(az, bz) - reach
			and z <= math.max(az, bz) + reach
		then
			local sd = segDist(x, z, ax, az, bx, bz)
			if sd < d then
				d = sd
			end
		end
	end
	if d > reach then
		return LAND
	end
	if d < c.half * 0.4 then
		return -8
	elseif d < c.half then
		return -8 * (1 - smooth((d - c.half * 0.4) / (c.half * 0.6)))
	end
	return LAND * smooth((d - c.half) / 10)
end

local ISLAND_X, ISLAND_Z, ISLAND_R = L.Island.c.X, L.Island.c.Y, L.Island.r
local function islandH(x: number, z: number): number
	local dx, dz = x - ISLAND_X, z - ISLAND_Z
	if math.abs(dx) > ISLAND_R + 22 or math.abs(dz) > ISLAND_R + 22 then
		return -math.huge -- far away: the island never raises anything
	end
	local d = math.sqrt(dx * dx + dz * dz)
	if d < ISLAND_R then
		return LAND + 2.5 * (1 - d / ISLAND_R)
	end
	return LAND - 16 * smooth((d - ISLAND_R) / 22)
end

local LAKES = { L.Lakes.Sundown, L.Lakes.Mirror }
local function surfaceH(x: number, z: number): (number, string?)
	local h, kind = LAND, nil
	for _, lake in LAKES do
		local lh = lakeH(lake, x, z)
		if lh < h then
			h, kind = lh, "Lake"
		end
	end
	local ch = creekH(x, z)
	if ch < h then
		h, kind = ch, "Creek"
	end
	local ih = islandH(x, z)
	if ih > h then
		h = ih
		if h > WATER then
			kind = nil
		end
	end
	return h, kind
end

function World.waterAt(x: number, z: number): (string?, number)
	local h, kind = surfaceH(x, z)
	if h < WATER then
		return kind, h
	end
	return nil, h
end

-- Terrain ---------------------------------------------------------------------------------------------------

local SOFT = { [M.Grass] = true, [M.LeafyGrass] = true, [M.Ground] = true, [M.Mud] = true }

local function inBeach(x: number, z: number): boolean
	local b = L.Camp.Beach
	return x > b.x0 - 20 and x < b.x1 + 20 and z > b.z0 - 70 and z < b.z1 + 6
end

-- Writes one 128×128 chunk of lake/creek terrain (y −16..4) from the height field.
local CH = 128
local Y0, NY = -16, 5
local function waterChunk(T: Terrain, x0: number, z0: number): boolean
	local n = CH / 4
	local H = table.create(n)
	local K = table.create(n)
	local anyWet, allDeep = false, true
	for i = 1, n do
		local col, kc = table.create(n), table.create(n)
		local x = x0 + (i - 0.5) * 4
		for k = 1, n do
			local z = z0 + (k - 0.5) * 4
			local h, kind = surfaceH(x, z)
			col[k], kc[k] = h, kind
			if h < LAND - 0.01 then
				anyWet = true
			end
			if h > -13.9 then
				allDeep = false
			end
		end
		H[i], K[i] = col, kc
	end
	if not anyWet then
		return false
	end
	if allDeep then
		-- Open water: bed at −16, water to the surface.
		T:FillBlock(CFrame.new(W(x0 + CH / 2, -8, z0 + CH / 2)), Vector3.new(CH, 16, CH), M.Water)
		return true
	end
	local mats, occ = table.create(n), table.create(n)
	for i = 1, n do
		local mi, oi = table.create(NY), table.create(NY)
		for j = 1, NY do
			mi[j], oi[j] = table.create(n), table.create(n)
		end
		local x = x0 + (i - 0.5) * 4
		for k = 1, n do
			local z = z0 + (k - 0.5) * 4
			local h = H[i][k]
			local s = h - LIFT
			local creek = K[i][k] == "Creek"
			local top = if h > 1.4
				then M.Grass
				elseif inBeach(x, z) then M.Sand
				elseif h > -0.5 then M.Mud
				elseif creek then (if (x + z) % 12 < 6 then M.Slate else M.Rock)
				else M.Mud
			local deep = if creek then M.Rock else M.Ground
			for j = 1, NY do
				local y0 = Y0 + (j - 1) * 4
				local o = math.clamp((s - y0) / 4, 0, 1)
				local m, oc = M.Air, 0
				if y0 + 4 <= WATER then
					if (y0 + 4 == WATER and o < 0.5) or o <= 0 then
						m, oc = M.Water, 1
					else
						m, oc = (if s - y0 < 4 then top else deep), o
					end
				elseif o > 0 then
					m, oc = (if s - y0 < 4 then top else deep), o
				end
				mi[j][k], oi[j][k] = m, oc
			end
		end
		mats[i], occ[i] = mi, oi
	end
	local region = Region3.new(W(x0, Y0, z0), W(x0 + CH, Y0 + NY * 4, z0 + CH))
	T:WriteVoxels(region, 4, mats, occ)
	return true
end

local function clampBox(x0: number, z0: number, x1: number, z1: number): (number, number, number, number)
	return math.max(x0, -HALF), math.max(z0, -HALF), math.min(x1, HALF), math.min(z1, HALF)
end

local function waterTerrain(T: Terrain): number
	local chunks = 0
	local function cover(x0: number, z0: number, x1: number, z1: number)
		x0, z0, x1, z1 = clampBox(x0, z0, x1, z1)
		local cx0 = math.floor(x0 / CH) * CH
		local cz0 = math.floor(z0 / CH) * CH
		for cx = cx0, x1 - 1, CH do
			for cz = cz0, z1 - 1, CH do
				if cx >= -HALF and cz >= -HALF and cx + CH <= HALF and cz + CH <= HALF then
					if waterChunk(T, cx, cz) then
						chunks += 1
					end
				end
			end
		end
	end
	local done: { [string]: boolean } = {}
	local function coverOnce(x0: number, z0: number, x1: number, z1: number)
		x0, z0, x1, z1 = clampBox(x0, z0, x1, z1)
		for cx = math.floor(x0 / CH) * CH, x1 - 1, CH do
			for cz = math.floor(z0 / CH) * CH, z1 - 1, CH do
				local key = cx .. "," .. cz
				if not done[key] then
					done[key] = true
					cover(cx, cz, cx + CH, cz + CH)
				end
			end
		end
	end
	for _, name in { "Sundown", "Mirror" } do
		local lake = L.Lakes[name]
		local pad = 1.25
		coverOnce(
			lake.c.X - lake.r.X * pad,
			lake.c.Y - lake.r.Y * pad,
			lake.c.X + lake.r.X * pad,
			lake.c.Y + lake.r.Y * pad
		)
	end
	local pts = L.Creek.points
	local pad = L.Creek.half + 16
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		coverOnce(
			math.min(a.X, b.X) - pad,
			math.min(a.Y, b.Y) - pad,
			math.max(a.X, b.X) + pad,
			math.max(a.Y, b.Y) + pad
		)
	end
	return chunks
end

-- The rock ridges walling the camp pocket (north and west), and the gap the camp road uses.
local function ridgeBalls(rng: Random): { { c: Vector3, r: number } }
	local balls = {}
	local function line(a: Vector2, b: Vector2, gap: { number }?)
		local len = (b - a).Magnitude
		local n = math.ceil(len / 22)
		for i = 0, n do
			local p = a:Lerp(b, i / n)
			local r = rng:NextNumber(30, 46)
			local side = (b - a).Unit
			local nrm = Vector2.new(-side.Y, side.X)
			for row = 0, 1 do
				local q = p + nrm * ((row - 0.5) * 34 + rng:NextNumber(-8, 8)) + side * rng:NextNumber(-6, 6)
				local rr = r * (if row == 0 then 1 else 0.82)
				local skip = false
				if gap then
					local g0, g1 = math.min(gap[1], gap[2]), math.max(gap[1], gap[2])
					if q.Y > g0 - rr * 0.8 and q.Y < g1 + rr * 0.8 then
						skip = true
					end
				end
				if not skip then
					table.insert(balls, { c = Vector3.new(q.X, rng:NextNumber(-18, -4), q.Y), r = rr })
				end
			end
		end
	end
	line(L.Ridges.North.a, L.Ridges.North.b)
	line(L.Ridges.West.a, L.Ridges.West.b, L.Ridges.West.gap)
	return balls
end

local function hillOK(x: number, z: number, reach: number): boolean
	if math.abs(x) > HALF - reach or math.abs(z) > HALF - reach then
		return false
	end
	local d = World.roadNearest(x, z)
	if d < reach + 30 then
		return false
	end
	local ca = L.CampArea
	if x > ca[1] - reach - 40 and x < ca[3] + reach + 40 and z > ca[2] - reach - 40 and z < ca[4] + reach + 40 then
		return false
	end
	for _, s in L.Stops do
		local p = s.pos or s.a
		if p and (Vector2.new(x, z) - p).Magnitude < reach + 90 then
			return false
		end
	end
	local _, h = World.waterAt(x, z)
	if h < LAND - 0.1 then
		return false
	end
	for _, name in { "Sundown", "Mirror" } do
		if ellipseE(L.Lakes[name], x, z) < 1 + (reach + 40) / L.Lakes[name].r.Y then
			return false
		end
	end
	if polyDist(L.Creek.points, x, z) < L.Creek.half + reach + 30 then
		return false
	end
	return true
end

-- Repaints the top soil layer over a local rectangle where `pick(x, z, current)` returns a
-- material (nil = leave it). Only soft ground changes.
local function paint(
	T: Terrain,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	pick: (number, number, Enum.Material) -> Enum.Material?
)
	x0, z0, x1, z1 = clampBox(x0, z0, x1, z1)
	local lo = W(math.floor(x0 / 4) * 4, -4, math.floor(z0 / 4) * 4)
	local hi = W(math.ceil(x1 / 4) * 4, 0, math.ceil(z1 / 4) * 4)
	if hi.X - lo.X < 4 or hi.Z - lo.Z < 4 then
		return
	end
	local region = Region3.new(lo, hi)
	local mats, occ = T:ReadVoxels(region, 4)
	local changed = false
	for i = 1, #mats do
		local column, filled = mats[i][1], occ[i][1]
		local x = lo.X - O.X + (i - 0.5) * 4
		for k = 1, #column do
			if filled[k] > 0 and SOFT[column[k]] then
				local z = lo.Z - O.Z + (k - 0.5) * 4
				local m = pick(x, z, column[k])
				if m and m ~= column[k] then
					column[k] = m
					changed = true
				end
			end
		end
	end
	if changed then
		T:WriteVoxels(region, 4, mats, occ)
	end
end

local function hash(x: number, z: number): number
	local n = math.sin(x * 12.9898 + z * 78.233) * 43758.5453
	return n - math.floor(n)
end

local function paintRoad(T: Terrain, road)
	local pts = road.points
	local half = road.half
	local asphalt = road.kind == "Asphalt"
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local pad = half + 3
		-- Chunk long segments so each read/write stays small.
		local len = (b - a).Magnitude
		local steps = math.max(1, math.ceil(len / 120))
		for s = 0, steps - 1 do
			local p0 = a:Lerp(b, s / steps)
			local p1 = a:Lerp(b, (s + 1) / steps)
			paint(
				T,
				math.min(p0.X, p1.X) - pad,
				math.min(p0.Y, p1.Y) - pad,
				math.max(p0.X, p1.X) + pad,
				math.max(p0.Y, p1.Y) + pad,
				function(x, z)
					local d = polyDist(pts, x, z)
					if d > half + 2 then
						return nil
					end
					local r = hash(x, z)
					if asphalt then
						if d > half then
							return if r < 0.5 then M.Ground else nil -- gravel shoulder
						elseif d > half - 3 and r < 0.3 then
							return M.LeafyGrass -- the verge creeping in over broken edges
						elseif r < 0.06 then
							return M.Ground -- potholes
						end
						return M.Asphalt
					end
					if d > half then
						return if r < 0.4 then M.Ground else nil
					end
					local rut = math.abs(math.abs(d) - half * 0.45)
					if rut < 1.6 then
						return M.Mud
					elseif d < half * 0.2 and r < 0.45 then
						return M.LeafyGrass -- grass down the middle of a little-used track
					end
					return M.Ground
				end
			)
		end
	end
end

local function paintRect(
	T: Terrain,
	c: Vector2,
	size: Vector2,
	face: Vector2?,
	pick: (number, number) -> Enum.Material?
)
	local f = face or Vector2.new(0, -1)
	local right = Vector2.new(-f.Y, f.X)
	local r = math.sqrt(size.X ^ 2 + size.Y ^ 2) / 2 + 4
	paint(T, c.X - r, c.Y - r, c.X + r, c.Y + r, function(x, z)
		local d = Vector2.new(x, z) - c
		local u, v = d:Dot(right), d:Dot(f)
		if math.abs(u) <= size.X / 2 and math.abs(v) <= size.Y / 2 then
			return pick(x, z)
		end
		return nil
	end)
end

local function terrain(rng: Random): { [string]: number }
	local T = workspace.Terrain
	local stats = {}
	local c0 = os.clock()
	-- The forest floor: Ground 24 deep, its top layer grass (surface ≈ y 2).
	T:FillBlock(CFrame.new(W(0, -14, 0)), Vector3.new(HALF * 2, 20, HALF * 2), M.Ground)
	T:FillBlock(CFrame.new(W(0, -2, 0)), Vector3.new(HALF * 2, 4, HALF * 2), M.Grass)
	-- Patches of leaf litter and bare earth.
	for _ = 1, 160 do
		local x, z = rng:NextNumber(-HALF + 40, HALF - 40), rng:NextNumber(-HALF + 40, HALF - 40)
		local w, d = rng:NextInteger(6, 30) * 4, rng:NextInteger(6, 30) * 4
		local lo = W(math.floor((x - w / 2) / 4) * 4, -4, math.floor((z - d / 2) / 4) * 4)
		local region = Region3.new(lo, lo + Vector3.new(w, 4, d))
		T:ReplaceMaterial(region, 4, M.Grass, if rng:NextNumber() < 0.7 then M.LeafyGrass else M.Ground)
	end

	-- Rolling hills (away from roads, stops, water and the camp).
	local hills = 0
	for _ = 1, 260 do
		if hills >= 70 then
			break
		end
		local r = rng:NextNumber(60, 150)
		local hgt = rng:NextNumber(10, 30)
		local reach = math.sqrt(math.max(0, r * r - (r - hgt) ^ 2))
		local x, z = rng:NextNumber(-HALF + reach, HALF - reach), rng:NextNumber(-HALF + reach, HALF - reach)
		if hillOK(x, z, reach) then
			T:FillBall(W(x, -r + hgt, z), r, M.Ground)
			local lo = W(x - reach - 4, -8, z - reach - 4)
			T:ReplaceMaterial(
				Region3.new(lo, lo + Vector3.new(reach * 2 + 8, hgt + 12, reach * 2 + 8)):ExpandToGrid(4),
				4,
				M.Ground,
				if rng:NextNumber() < 0.6 then M.Grass else M.LeafyGrass
			)
			hills += 1
		end
	end
	stats.hills = hills
	stats.tHills = os.clock() - c0

	-- Mountains along the edges, so the world ends in a wall of dark forested slopes. Gaps where
	-- the roads and the creek leave the map.
	-- (Only where a road comes within sight of the edge: a terrain ball's cost grows with r³, and
	-- nobody sees a mountain behind 500 studs of night forest.)
	local c2 = os.clock()
	local exits = { L.Roads.Route9.points[1], L.Stops.Exit.pos, L.Creek.points[1] }
	local mountains = 0
	for side = 0, 3 do
		for along = -HALF + 120, HALF - 120, 180 do
			local r = rng:NextNumber(120, 190)
			local inset = r * 0.55 + rng:NextNumber(0, 30)
			local p = if side == 0
				then Vector2.new(along, -HALF + inset)
				elseif side == 1 then Vector2.new(along, HALF - inset)
				elseif side == 2 then Vector2.new(-HALF + inset, along)
				else Vector2.new(HALF - inset, along)
			local ok = true
			for _, e in exits do
				if (p - e).Magnitude < r + 60 then
					ok = false
				end
			end
			local rd = World.roadNearest(p.X, p.Y)
			if ok and rd > r * 0.9 + 30 and rd < r + 520 then
				-- Keep the whole ball inside the box.
				local c = W(math.clamp(p.X, -HALF + r, HALF - r), -r * 0.62, math.clamp(p.Y, -HALF + r, HALF - r))
				if ellipseE(L.Lakes.Sundown, c.X - O.X, c.Z - O.Z) > 1.4 then
					T:FillBall(c, r, if rng:NextNumber() < 0.3 then M.Rock else M.Ground)
					mountains += 1
				end
			end
		end
	end
	stats.mountains = mountains
	stats.tMountains = os.clock() - c2

	-- Ridges.
	local balls = ridgeBalls(rng)
	for _, b in balls do
		T:FillBall(O + b.c, b.r, if rng:NextNumber() < 0.6 then M.Rock else M.Slate)
	end
	stats.ridge = #balls

	-- Lakes and the creek last (they cut through anything above).
	local c1 = os.clock()
	stats.waterChunks = waterTerrain(T)
	stats.tWater = os.clock() - c1
	c1 = os.clock()

	-- Roads, lots and the camp's open ground.
	for _, name in ROAD_NAMES do
		paintRoad(T, L.Roads[name])
	end
	local S = L.Stops
	paintRect(T, S.Gas.pos, S.Gas.size, S.Gas.face, function(x, z)
		return if hash(x, z) < 0.12 then M.Ground else M.Asphalt
	end)
	paintRect(T, S.Motel.pos, S.Motel.size, S.Motel.face, function(x, z)
		return if hash(x, z) < 0.1 then M.LeafyGrass else M.Asphalt
	end)
	paintRect(T, S.RV.pos, S.RV.size, S.RV.face, function(x, z)
		return if hash(x, z) < 0.5 then M.Ground else nil
	end)
	paintRect(T, S.Tower.pos, S.Tower.size, nil, function(x, z)
		return if hash(x, z) < 0.6 then M.Ground else M.LeafyGrass
	end)
	local C = L.Camp
	paintRect(T, C.BackLot.pos, C.BackLot.size, nil, function(x, z)
		return if hash(x, z) < 0.7 then M.Ground else M.Mud
	end)
	paintRect(T, C.Parade.pos, C.Parade.size, nil, function(x, z)
		return if hash(x, z) < 0.55 then M.Ground else nil
	end)
	paintRect(T, C.EastLot.pos, C.EastLot.size, nil, function(x, z)
		return if hash(x, z) < 0.2 then M.LeafyGrass else M.Asphalt
	end)
	-- The beach above the waterline.
	local b = C.Beach
	paint(T, b.x0, b.z0, b.x1, b.z1, function()
		return M.Sand
	end)
	stats.tRoads = os.clock() - c1
	return stats
end

-- Walls ---------------------------------------------------------------------------------------------------

local function wall(parent: Instance, a: Vector2, b: Vector2, h: number)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local p = Kit.part(
		parent,
		Vector3.new(2, h, len),
		CFrame.lookAt(W(mid.X, h / 2 - 10, mid.Y), W(b.X, h / 2 - 10, b.Y)),
		Color3.new(),
		M.SmoothPlastic,
		{ Name = "Boundary", Transparency = 1, CastShadow = false, CanQuery = false }
	)
	return p
end

local function walls(parent: Instance)
	local f = Kit.folder("Boundary", parent)
	local e = HALF - 6
	-- The map edge, open only where County Road 12 leaves (the escape) — that gap is the exit
	-- trigger's, and a wall beyond it stops anyone going further.
	wall(f, Vector2.new(-e, -e), Vector2.new(e, -e), 260)
	wall(f, Vector2.new(-e, e), Vector2.new(e, e), 260)
	wall(f, Vector2.new(e, -e), Vector2.new(e, e), 260)
	wall(f, Vector2.new(-HALF + 1, -e), Vector2.new(-HALF + 1, e), 260)
	-- The ridges: no climbing over into the camp.
	local N, Wr = L.Ridges.North, L.Ridges.West
	wall(f, N.a + Vector2.new(-10, 0), N.b + Vector2.new(70, 0), 140)
	local g0, g1 = math.max(Wr.gap[1], Wr.gap[2]), math.min(Wr.gap[1], Wr.gap[2])
	wall(f, Wr.a, Vector2.new(Wr.a.X, g0), 140)
	wall(f, Vector2.new(Wr.a.X, g1), Wr.b, 140)
end

-- The forest ------------------------------------------------------------------------------------------------

local templates: { [string]: { Model } }? = nil
local function treeTemplates(): { [string]: { Model } }
	if templates then
		return templates
	end
	local lib: { [string]: { Model } } = { conifer = {}, dead = {}, snag = {}, log = {} }
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local folder = store and store:FindFirstChild("Trees")
	if folder then
		for _, m in folder:GetChildren() do
			local k = m:GetAttribute("Kind")
			if m:IsA("Model") and type(k) == "string" and lib[k] then
				table.insert(lib[k], m)
			end
		end
	end
	for _, list in lib do
		table.sort(list, function(a, b)
			return a.Name < b.Name
		end)
	end
	templates = lib
	return lib
end

local function meshTree(parent: Instance, base: Vector3, rng: Random, kind: string, height: number): Model?
	local list = treeTemplates()[kind]
	if not list or #list == 0 then
		return nil
	end
	local template = list[rng:NextInteger(1, #list)]
	local m = template:Clone()
	Kit.strip(m)
	local k = height / ((template:GetAttribute("Height") :: number?) or 25)
	m:ScaleTo(k)
	local sink = 0.4 + 0.5 * math.min(k, 2.5)
	local yaw = rng:NextNumber() * math.pi * 2
	local tilt = math.rad(3) * rng:NextNumber() ^ 1.5
	m:PivotTo(
		CFrame.new(base - Vector3.new(0, sink, 0))
			* CFrame.Angles(0, yaw, 0)
			* CFrame.Angles(tilt, 0, 0)
			* CFrame.Angles(0, -yaw + rng:NextNumber() * math.pi * 2, 0)
	)
	m.Parent = parent
	return m
end

-- Forest trees don't need their Model wrapper (nothing addresses a tree as a whole), so the
-- parts go straight into the folder: one instance saved per tree buys ~17% more forest.
local function flatten(m: Instance, into: Instance): number
	local n = 0
	for _, c in m:GetChildren() do
		c.Parent = into
		n += #c:GetDescendants() + 1
	end
	m:Destroy()
	return n
end

-- One forest tree; returns its descendant count (0 if nothing planted).
local function tree(parent: Instance, base: Vector3, rng: Random, scale: number?): number
	local r = rng:NextNumber()
	local s = scale or 1
	local m: Instance? = nil
	if r < 0.8 then
		m = meshTree(parent, base, rng, "conifer", rng:NextNumber(28, 46) * s)
	elseif r < 0.9 then
		m = meshTree(parent, base, rng, "dead", rng:NextNumber(24, 40) * s)
	else
		m = meshTree(parent, base, rng, "snag", rng:NextNumber(14, 22) * s)
	end
	if m then
		return flatten(m, parent)
	end
	m = Nature.pine(parent, base, rng, 1.2 * s)
	return if m then #m:GetDescendants() + 1 else 0
end

-- Coarse spatial hash for trunk spacing.
local function spacing(cell: number)
	local cells: { [number]: { Vector2 } } = {}
	local function key(ix: number, iz: number): number
		return (ix + 2000) * 8192 + (iz + 2000)
	end
	local g = {}
	function g.free(p: Vector2, d: number): boolean
		local ix, iz = math.floor(p.X / cell), math.floor(p.Y / cell)
		for dx = -1, 1 do
			for dz = -1, 1 do
				local list = cells[key(ix + dx, iz + dz)]
				if list then
					for _, q in list do
						if (q - p).Magnitude < d then
							return false
						end
					end
				end
			end
		end
		return true
	end
	function g.add(p: Vector2)
		local k = key(math.floor(p.X / cell), math.floor(p.Y / cell))
		local list = cells[k]
		if not list then
			list = {}
			cells[k] = list
		end
		table.insert(list, p)
	end
	return g
end

local function makeBlocked(out)
	local foot = out.Footprints
	local paths = out.Paths or {}
	-- Bucket the footprints so a lookup only checks nearby ones.
	local buckets: { [number]: { any } } = {}
	local B = 64
	local function bkey(ix: number, iz: number): number
		return (ix + 200) * 1024 + (iz + 200)
	end
	for _, f in foot do
		local r = f.r
		for ix = math.floor((f.c.X - r) / B), math.floor((f.c.X + r) / B) do
			for iz = math.floor((f.c.Y - r) / B), math.floor((f.c.Y + r) / B) do
				local k = bkey(ix, iz)
				buckets[k] = buckets[k] or {}
				table.insert(buckets[k], f)
			end
		end
	end
	local stops = {}
	for _, s in L.Stops do
		if s.pos then
			local r = if s.size then math.max(s.size.X, s.size.Y) * 0.6 + 6 else 26
			table.insert(stops, { c = s.pos, r = r })
		elseif s.a and s.b then
			table.insert(stops, { c = (s.a + s.b) / 2, r = (s.a - s.b).Magnitude / 2 + 14 })
		end
	end
	return function(x: number, z: number, margin: number): boolean
		if math.abs(x) > HALF - 12 or math.abs(z) > HALF - 12 then
			return true
		end
		if World.roadNearest(x, z) < margin + 3 then
			return true
		end
		local kind, h = World.waterAt(x, z)
		if kind or h < LAND - 0.6 then
			return true
		end
		local p = Vector2.new(x, z)
		for _, s in stops do
			if (p - s.c).Magnitude < s.r + margin then
				return true
			end
		end
		local list = buckets[bkey(math.floor(x / B), math.floor(z / B))]
		if list then
			for _, f in list do
				if (p - f.c).Magnitude < f.r + margin then
					return true
				end
			end
		end
		for _, path in paths do
			if polyDist(path.points, x, z) < (path.half or 3) + margin then
				return true
			end
		end
		-- Ridge crests: rock, no trees.
		local N, Wr = L.Ridges.North, L.Ridges.West
		if segDist(x, z, N.a.X, N.a.Y, N.b.X, N.b.Y) < 40 or segDist(x, z, Wr.a.X, Wr.a.Y, Wr.b.X, Wr.b.Y) < 40 then
			return true
		end
		return false
	end
end

local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Include
groundRay.IgnoreWater = false

local function groundAt(x: number, z: number): Vector3?
	groundRay.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(W(x, 240, z), Vector3.new(0, -300, 0), groundRay)
	if not hit or hit.Material == M.Water or hit.Material == M.Rock or hit.Material == M.Slate then
		return nil
	end
	return hit.Position
end

function World.finish(root: Folder, out, cap: number)
	local rng = Random.new(1968)
	local T = workspace.Terrain
	-- Footpaths between the camp buildings.
	for _, path in out.Paths or {} do
		local pts = path.points
		local half = path.half or 3
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local pad = half + 2
			paint(
				T,
				math.min(a.X, b.X) - pad,
				math.min(a.Y, b.Y) - pad,
				math.max(a.X, b.X) + pad,
				math.max(a.Y, b.Y) + pad,
				function(x, z)
					local d = segDist(x, z, a.X, a.Y, b.X, b.Y)
					if d > half then
						return nil
					end
					return if hash(x, z) < 0.25 then M.Mud else M.Ground
				end
			)
		end
	end

	local nature = Kit.folder("Forest", root)
	local count = #root:GetDescendants()
	local blocked = makeBlocked(out)
	local grid = spacing(16)
	local stats = { trees = 0, cards = 0, bushes = 0, rocks = 0, logs = 0, tries = 0, rays = 0 }
	local tStart = os.clock()
	local function room(n: number): boolean
		return count + n <= cap
	end
	local function plantAt(x: number, z: number, minGap: number, margin: number, scale: number?): boolean
		local p = Vector2.new(x, z)
		stats.tries += 1
		if not room(6) or blocked(x, z, margin) or not grid.free(p, minGap) then
			return false
		end
		stats.rays += 1
		local g = groundAt(x, z)
		if not g then
			return false
		end
		grid.add(p)
		local n = tree(nature, g, rng, scale)
		count += n
		if n > 0 then
			stats.trees += 1
		end
		return n > 0
	end

	-- Shares of what's left after the buildings: verges 42%, camp 14%, shores 10%, the far
	-- treeline cards 12%, and the rest (~20%) for deep-forest trees.
	local avail = cap - count
	local function share(f: number): number
		return math.floor(avail * f)
	end
	-- 1. The verges: a close wall of trunks along every road (both sides), thinning outward.
	local roadBudget = share(0.42)
	local roadStart = count
	for _, name in ROAD_NAMES do
		local r = L.Roads[name]
		local pts = r.points
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local len = (b - a).Magnitude
			local dir = (b - a).Unit
			local nrm = Vector2.new(-dir.Y, dir.X)
			for s = 0, len, 9 do
				if count - roadStart > roadBudget then
					break
				end
				for _, side in { -1, 1 } do
					local off = r.half + 6 + (rng:NextNumber() ^ 1.7) * 70
					local q = a + dir * (s + rng:NextNumber(-4, 4)) + nrm * side * off
					plantAt(q.X, q.Y, 11, 3)
				end
			end
		end
	end
	stats.tVerge = os.clock() - tStart
	-- 2. The camp's own pines between the buildings.
	local ca = L.CampArea
	local campStart, campBudget = count, share(0.14)
	for _ = 1, 900 do
		if count - campStart > campBudget or not room(400) then
			break
		end
		plantAt(rng:NextNumber(ca[1], ca[3]), rng:NextNumber(ca[2], ca[4]), 15, 7)
	end
	-- 3. Lake shores.
	local shoreStart, shoreBudget = count, share(0.10)
	for _, name in { "Sundown", "Mirror" } do
		local lake = L.Lakes[name]
		for i = 1, 260 do
			if count - shoreStart > shoreBudget or not room(300) then
				break
			end
			local a = (i / 260) * math.pi * 2 + rng:NextNumber(-0.02, 0.02)
			local k = 1 + rng:NextNumber(0.04, 0.22) * (180 / lake.r.Y)
			plantAt(lake.c.X + math.cos(a) * lake.r.X * k, lake.c.Y + math.sin(a) * lake.r.Y * k, 12, 4)
		end
	end
	-- 4. Bushes you can duck into, beside roads and in the camp.
	local function bushAt(x: number, z: number)
		if not room(8) or blocked(x, z, 2) then
			return
		end
		local g = groundAt(x, z)
		if g then
			local m = Nature.bush(nature, g, rng)
			count += #m:GetDescendants() + 1
			stats.bushes += 1
		end
	end
	for _ = 1, 40 do
		bushAt(rng:NextNumber(ca[1], ca[3]), rng:NextNumber(ca[2], ca[4]))
	end
	for _, name in ROAD_NAMES do
		local r = L.Roads[name]
		local pts = r.points
		for _ = 1, 4 do
			local i = rng:NextInteger(1, #pts - 1)
			local a, b = pts[i], pts[i + 1]
			local dir = (b - a).Unit
			local q = a:Lerp(b, rng:NextNumber())
				+ Vector2.new(-dir.Y, dir.X) * (r.half + 7) * (if rng:NextNumber() < 0.5 then -1 else 1)
			bushAt(q.X, q.Y)
		end
	end
	-- 5. Rocks and fallen logs.
	for _ = 1, 70 do
		local _, name, p = World.roadNearest(rng:NextNumber(-HALF, HALF), rng:NextNumber(-HALF, HALF))
		if name and p and room(2) then
			local q = p + Vector2.new(rng:NextNumber(-90, 90), rng:NextNumber(-90, 90))
			if not blocked(q.X, q.Y, 2) then
				local g = groundAt(q.X, q.Y)
				if g then
					Nature.rock(nature, g, rng)
					count += 1
					stats.rocks += 1
				end
			end
		end
	end
	for _ = 1, 40 do
		if stats.logs >= 18 or not room(6) then
			break
		end
		local _, _, p = World.roadNearest(rng:NextNumber(-HALF, HALF), rng:NextNumber(-HALF, HALF))
		if p then
			local q = p + Vector2.new(rng:NextNumber(-60, 60), rng:NextNumber(-60, 60))
			if not blocked(q.X, q.Y, 12) then
				local g = groundAt(q.X, q.Y)
				if g then
					local m = Nature.fallenLog(nature, g, rng)
					count += #m:GetDescendants() + 1
					stats.logs += 1
				end
			end
		end
	end
	-- 6. The deep forest: far dark cards behind the verges (cheap, no collisions) and, with
	-- whatever's left, more real trees out in the woods.
	stats.tMid = os.clock() - tStart - stats.tVerge
	local tCards = os.clock()
	local cards = Kit.folder("Treeline", root)
	local cardBudget = share(0.12)
	local cardStart = count
	for _ = 1, 4000 do
		if count - cardStart > cardBudget or not room(4) then
			break
		end
		local x, z = rng:NextNumber(-HALF + 20, HALF - 20), rng:NextNumber(-HALF + 20, HALF - 20)
		local d, _, p = World.roadNearest(x, z)
		if p and d > 75 and d < 320 and not blocked(x, z, 6) then
			local g = groundAt(x, z)
			if g then
				local m = Nature.silhouette(
					cards,
					g - Vector3.new(0, 0.5, 0),
					rng,
					rng:NextNumber(1.1, 1.8),
					true,
					W(p.X, 0, p.Y)
				)
				count += #m:GetDescendants() + 1
				stats.cards += 1
			end
		end
	end
	stats.tCards = os.clock() - tCards
	for _ = 1, 3000 do
		if not room(6) then
			break
		end
		local x, z = rng:NextNumber(-HALF + 20, HALF - 20), rng:NextNumber(-HALF + 20, HALF - 20)
		local d = World.roadNearest(x, z)
		if d > 60 and d < 260 then
			plantAt(x, z, 20, 3, 1.15)
		end
	end
	return stats
end

-- Build -----------------------------------------------------------------------------------------------------

function World.build(root: Folder, out)
	local rng = Random.new(41968)
	local stats = terrain(rng)
	walls(root)
	-- Monster nodes along every road (Part 1: it lurks at the roadside), every ~110 studs.
	for _, name in ROAD_NAMES do
		local pts = L.Roads[name].points
		local half = L.Roads[name].half
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local len = (b - a).Magnitude
			local dir = (b - a).Unit
			local nrm = Vector2.new(-dir.Y, dir.X)
			for s = 0, len - 1, 110 do
				local q = a + dir * s + nrm * (half + 5) * (if (i + s // 110) % 2 == 0 then 1 else -1)
				Kit.node(out, "Road", W(q.X, LAND, q.Y))
				Kit.node(out, "Road_" .. name, W(q.X, LAND, q.Y))
			end
		end
	end
	-- Raycasts only see fresh terrain a frame or two later.
	for _ = 1, 3 do
		task.wait()
	end
	return stats
end

return World
