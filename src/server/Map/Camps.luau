-- ModuleScript → Server.Map.Camps
-- Night 1: small campsites left in the woods round the school, each in a clearing a short walk
-- off a trail. A cold fire ring, a tent (standing or fallen in), a log bench along the ring, a
-- camp chair or a cooler, and whatever else got left behind. The props are the Creator Store's
-- (ServerStorage.CreatorStore, as Map/Props places them); the fire ring is built here. Every piece
-- is snapped down onto the terrain, so nothing floats.
--
-- Each camp is fitted near its anchor (searched outward in rings) on level ground clear of the
-- trails, the landmarks, the hiding places, the yard, the creek, the road and the crash (all read
-- from Woods' table, Map.Woods). Whatever grew in the clearing is cleared away and the ground round
-- the fire is trodden down to dirt. The landmark Campsite at (-330, -60) (Map/Landmarks, dressed by
-- Map/Props) counts as one more.
--
--   Camps.build(map) -> { Camp }   (Map.Camps; built once, after Map/Props)
--
-- Each camp's `rests` are CFrames (+Y up) on a cooler's lid or along a log where a box of rounds can
-- lie: server/Gun.campRounds puts one out at Config.CampRounds of them every round.
--
-- And a porta-potty at the edge of each clearing, round the back, its door to the fire (Map/Hides:
-- one you bolt yourself into). It joins Woods' HideSpots, HideZones and Lockable (Main registers
-- HideSpots with Survivors after the map's built), kept as far from the yard as Woods keeps its own
-- (woods.LockWall).

local ServerStorage = game:GetService("ServerStorage")

local Build = require(script.Parent.Build)
local Hides = require(script.Parent.Hides)
local Nature = require(script.Parent.Nature)
local Props = require(script.Parent.Props)

local Camps = {}

-- Props a camp leaves loose to be knocked over (Map/Props LOOSE / CLATTER, client/Clutter). The
-- coolers and backpacks stay put: Night 1 makes those searchable (Night1 wireWoods).
local KICKABLE = { CampChair = true }

export type Camp = { name: string, centre: Vector3, folder: Instance, rests: { CFrame } }

local R = 14 -- a camp's reach from its fire: the clearing
local RINGS = { 0, 8, 16, 24, 32, 40 } -- searched outward from each anchor
local STEPS = 12 -- spots per ring
local LEVEL = 2.2 -- at most this between the highest and the lowest ground in the clearing
local TRAIL_NEAR, TRAIL_FAR = R + 8, 64 -- off the trail, but not far off it
local APART = 140 -- between camps
-- Clear of (beyond R, studs): a landmark's clearing, a hiding place, the yard wall, the road, the
-- creek, a container / note / nest, the world's edge; and the crash from the camp's centre.
local KEEP_LANDMARK, KEEP_HIDE, KEEP_YARD, KEEP_ROAD, KEEP_CREEK, KEEP_SPOT, KEEP_EDGE = 30, 6, 30, 30, 20, 8, 30
local KEEP_CRASH = 80
-- Vegetation taken out of a clearing, by folder (Map/Woods), and how far each thing reaches from
-- its pivot (trees only count by their trunks).
local CLEAR = { Trees = 1.5, Bushes = 3, Rocks = 3, ForestFloor = 3 }
local STONE = Color3.fromRGB(70, 69, 66)
local ASH = Color3.fromRGB(46, 43, 40)
local CHAR = Color3.fromRGB(32, 27, 24)

-- Where each camp goes, and what's in it. Camp space: the fire at the origin, -Z toward the trail
-- you come in from. Each prop: { template, x, z, face, tip = ?, rest = ? }. `face` "fire" turns its
-- front (-Z) to the fire (a log bench then lies along the ring); a number is a yaw in camp space,
-- degrees. `tip`: knocked over ("side" | "back"). `rest`: a box of rounds can lie on it.
type PropSpec = { [any]: any }
local CAMPS: { { name: string, at: Vector3, props: { PropSpec } } } = {
	{
		name = "BusTrail", -- west of the trail from the bus yard up to the fire tower
		at = Vector3.new(334, 0, 192),
		props = {
			{ "Tent", 0, 9.5, "fire" },
			{ "LogBench", -6.2, 0, "fire", rest = true },
			{ "CampChair", 5.2, -1.8, "fire" },
			{ "Cooler", -5.5, -5.8, 25, rest = true },
			{ "LogPile", 8.4, 4.2, 15 },
			{ "Backpack", 3.4, -4.6, 40, tip = "side" },
		},
	},
	{
		name = "ShedTrail", -- north of the trail from the janitor's shed out to the burned cabin
		at = Vector3.new(324, 0, -307),
		props = {
			{ "CollapsedTent", 1, 8.8, 160 },
			{ "LogBench", 6, -0.5, "fire", rest = true },
			{ "Cooler", -5.6, -2.4, -20, rest = true },
			{ "CampChair", -6.8, 1, "fire", tip = "back" },
			{ "LogPile", -1.5, -9.5, 60 },
		},
	},
	{
		name = "GraveyardTrail", -- east of the trail up to the graveyard
		at = Vector3.new(-25, 0, 215),
		props = {
			{ "Tent", -1, 9.5, "fire" },
			{ "LogBench", -6.2, -1.5, "fire", rest = true },
			{ "CampChair", 5.2, 0.8, "fire" },
			{ "Cooler", 6.4, 5.4, 200, tip = "side" },
			{ "BackpackB", 3.8, -4.6, 120, tip = "side" },
		},
	},
}

local lib: Instance? = nil

local terrainRay = RaycastParams.new()
terrainRay.FilterType = Enum.RaycastFilterType.Include
terrainRay.IgnoreWater = false
local onRay = RaycastParams.new()
onRay.FilterType = Enum.RaycastFilterType.Include
onRay.IgnoreWater = true
local solid = OverlapParams.new()
solid.FilterType = Enum.RaycastFilterType.Exclude
solid.RespectCanCollide = false

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatDist(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

local function distToSegment(p: Vector3, a: Vector3, b: Vector3): number
	local ab = flat(b - a)
	local ap = flat(p - a)
	local len2 = ab:Dot(ab)
	local t = if len2 > 0 then math.clamp(ap:Dot(ab) / len2, 0, 1) else 0
	return (ap - ab * t).Magnitude
end

-- The terrain under (x, z): (its height, its up), or nil over water or nothing.
local function ground(x: number, z: number): (number?, Vector3?)
	terrainRay.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -500, 0), terrainRay)
	if not hit or hit.Material == Enum.Material.Water then
		return nil, nil
	end
	return hit.Position.Y, hit.Normal
end

-- The box round a model's parts (as Map/Props: works before it's parented), in world space or in
-- `frame`'s.
local function aabb(m: Instance, frame: CFrame?): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local cf, s = if frame then frame:ToObjectSpace(d.CFrame) else d.CFrame, d.Size / 2
			local ex = Vector3.new(
				math.abs(cf.XVector.X) * s.X + math.abs(cf.YVector.X) * s.Y + math.abs(cf.ZVector.X) * s.Z,
				math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z,
				math.abs(cf.XVector.Z) * s.X + math.abs(cf.YVector.Z) * s.Y + math.abs(cf.ZVector.Z) * s.Z
			)
			lo = lo:Min(cf.Position - ex)
			hi = hi:Max(cf.Position + ex)
		end
	end
	return lo, hi
end

-- Fitting a camp ---------------------------------------------------------------------------------

type Keep = { p: Vector3, r: number }

-- Everything a camp must keep clear of, from Woods' table (read defensively: any part may be missing).
local function keepOuts(woods: { [string]: any }): { Keep }
	local list: { Keep } = {}
	local info = woods.LandmarkInfo or {}
	for name, base in woods.Landmarks or {} do
		if typeof(base) == "CFrame" then
			local lm = info[name]
			local r = if name == "Crash" then KEEP_CRASH - R else (if lm then lm[4] else 24) + KEEP_LANDMARK
			table.insert(list, { p = base.Position, r = r })
		end
	end
	for _, z in woods.HideZones or {} do
		if typeof(z.p) == "Vector3" then
			table.insert(list, { p = z.p, r = (z.r or 3) + KEEP_HIDE })
		end
		if typeof(z.exit) == "Vector3" then
			table.insert(list, { p = z.exit, r = 3 })
		end
	end
	for _, s in woods.Spawns or {} do
		if typeof(s) == "CFrame" then
			table.insert(list, { p = s.Position, r = KEEP_CRASH - R })
		end
	end
	for _, list_ in { woods.Containers or {}, woods.Notes or {} } do
		for _, c in list_ do
			local part = c.part
			if typeof(part) == "Instance" and part:IsA("BasePart") then
				table.insert(list, { p = part.Position, r = KEEP_SPOT })
			end
		end
	end
	for _, s in woods.Spots or {} do
		local p = if typeof(s) == "CFrame" then s.Position elseif typeof(s) == "Vector3" then s else nil
		if p then
			table.insert(list, { p = p, r = KEEP_SPOT })
		end
	end
	for _, p in woods.OutsidePatrol or {} do
		if typeof(p) == "Vector3" then
			table.insert(list, { p = p, r = 6 })
		end
	end
	return list
end

-- The vegetation folders a clearing may take things out of.
local function vegetation(woods: { [string]: any }): { Instance }
	local out = {}
	local model = woods.Model
	for name in CLEAR do
		local f = model and model:FindFirstChild(name)
		if f then
			table.insert(out, f)
		end
	end
	return out
end

-- Is a camp at `p` (its fire) allowed? Returns (ok, its score: higher is better, why not).
local function fits(
	p: Vector3,
	woods: { [string]: any },
	keep: { Keep },
	placed: { Vector3 },
	trunks: { Vector3 },
	veg: { Instance }
): (boolean, number, string?)
	local world = (woods.World or 680) - R - KEEP_EDGE
	if math.abs(p.X) > world or math.abs(p.Z) > world then
		return false, 0, "edge"
	end
	local yard = woods.Yard
	if yard then
		local m = R + KEEP_YARD
		if p.X > yard.minX - m and p.X < yard.maxX + m and p.Z > yard.minZ - m and p.Z < yard.maxZ + m then
			return false, 0, "yard"
		end
	end
	if math.abs(p.Z - (woods.RoadZ or -175)) < R + KEEP_ROAD then
		return false, 0, "road"
	end
	local creek = woods.Creek or {}
	for i = 1, #creek - 1 do
		if distToSegment(p, creek[i], creek[i + 1]) < R + KEEP_CREEK then
			return false, 0, "creek"
		end
	end
	local nearTrail = math.huge
	for _, t in woods.Trails or {} do
		nearTrail = math.min(nearTrail, distToSegment(p, t[1], t[2]))
	end
	if nearTrail < TRAIL_NEAR or nearTrail > TRAIL_FAR then
		return false, 0, "trail"
	end
	for _, k in keep do
		if flatDist(p, k.p) < k.r + R then
			return false, 0, "keep"
		end
	end
	for _, q in placed do
		if flatDist(p, q) < APART then
			return false, 0, "another camp"
		end
	end
	-- Level, dry ground all across it.
	local lo, hi = math.huge, -math.huge
	for _, ring in { { 0, 1 }, { 7, 8 }, { R, 10 } } do
		for k = 1, ring[2] do
			local a = k / ring[2] * math.pi * 2
			local y = ground(p.X + math.cos(a) * ring[1], p.Z + math.sin(a) * ring[1])
			if not y then
				return false, 0, "water"
			end
			lo, hi = math.min(lo, y), math.max(hi, y)
		end
	end
	if hi - lo > LEVEL then
		return false, 0, "slope"
	end
	-- Nothing that isn't vegetation standing in it (a hide, a prop, a wall).
	local exclude = { workspace.Terrain } :: { Instance }
	for _, f in veg do
		table.insert(exclude, f)
	end
	solid.FilterDescendantsInstances = exclude
	for _, hit in workspace:GetPartBoundsInBox(CFrame.new(p.X, lo + 4.5, p.Z), Vector3.new(R * 2, 7, R * 2), solid) do
		if hit.CanCollide or hit.Transparency < 1 then
			if flatDist(hit.Position, p) < R + math.max(hit.Size.X, hit.Size.Z) / 2 then
				return false, 0, "blocked by " .. hit:GetFullName()
			end
		end
	end
	local trees = 0
	for _, t in trunks do
		if flatDist(t, p) < R + 1.5 then
			trees += 1
		end
	end
	return true, -trees * 2 - (hi - lo) * 3 - nearTrail * 0.05, nil
end

-- The best spot near `anchor` (nil if there's none).
local function fit(
	anchor: Vector3,
	woods: { [string]: any },
	keep: { Keep },
	placed: { Vector3 },
	trunks: { Vector3 },
	veg: { Instance }
): (Vector3?, string?)
	local best, bestScore, why = nil, -math.huge, nil
	for _, rr in RINGS do
		for k = 1, if rr == 0 then 1 else STEPS do
			local a = k / STEPS * math.pi * 2
			local p = anchor + Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr)
			local ok, score, reason = fits(p, woods, keep, placed, trunks, veg)
			if ok and score - rr * 0.1 > bestScore then
				best, bestScore = p, score - rr * 0.1
			elseif not ok and not why then
				why = reason
			end
		end
	end
	if not best then
		return nil, why
	end
	local y = ground(best.X, best.Z) or 2
	return Vector3.new(best.X, y, best.Z), nil
end

-- Takes out whatever grew where the camp goes: trees by their trunks, the rest by their bounds.
local function clearing(p: Vector3, veg: { Instance }): number
	local removed = 0
	for _, folder in veg do
		local reach = CLEAR[folder.Name] or 3
		for _, c in folder:GetChildren() do
			local at = if c:IsA("Model") then c:GetPivot().Position elseif c:IsA("BasePart") then c.Position else nil
			if not at or flatDist(at, p) > R + 40 then
				continue
			end
			local gone = flatDist(at, p) < R + reach
			if not gone and folder.Name ~= "Trees" and c:IsA("Model") then
				-- (A fallen log or an outcrop reaches well past its pivot.)
				local cf, size = c:GetBoundingBox()
				local q = cf:PointToObjectSpace(p)
				local near =
					Vector3.new(math.clamp(q.X, -size.X / 2, size.X / 2), 0, math.clamp(q.Z, -size.Z / 2, size.Z / 2))
				gone = (Vector3.new(q.X, 0, q.Z) - near).Magnitude < R + 1
			end
			if gone then
				c:Destroy()
				removed += 1
			end
		end
	end
	return removed
end

-- The ground round the fire trodden to bare dirt (and leaf litter further out): the top soil
-- voxel of each column repainted, its occupancy untouched, so the ground stays where it was.
local SOFT = {
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Mud] = true,
}
local function trample(centre: Vector3, r: number, rng: Random)
	local t = workspace.Terrain
	local lo = Vector3.new(
		math.floor((centre.X - r) / 4) * 4,
		math.floor((centre.Y - 12) / 4) * 4,
		math.floor((centre.Z - r) / 4) * 4
	)
	local hi = Vector3.new(
		math.ceil((centre.X + r) / 4) * 4,
		math.ceil((centre.Y + 8) / 4) * 4,
		math.ceil((centre.Z + r) / 4) * 4
	)
	local region = Region3.new(lo, hi)
	local ok, mats, occ = pcall(function()
		return t:ReadVoxels(region, 4)
	end)
	if not ok or not mats then
		return
	end
	for x = 1, #mats do
		for z = 1, #mats[x][1] do
			local wx, wz = lo.X + (x - 0.5) * 4, lo.Z + (z - 0.5) * 4
			local d = math.sqrt((wx - centre.X) ^ 2 + (wz - centre.Z) ^ 2)
			if d <= r then
				local mat = if d < r * 0.6 or rng:NextNumber() < 0.35
					then Enum.Material.Ground
					else Enum.Material.LeafyGrass
				local painted = 0
				for y = #mats[x], 1, -1 do
					if occ[x][y][z] > 0 then
						if not SOFT[mats[x][y][z]] then
							break
						end
						mats[x][y][z] = mat
						painted += 1
						if painted >= 2 then
							break
						end
					end
				end
			end
		end
	end
	pcall(function()
		t:WriteVoxels(region, 4, mats, occ)
	end)
end

-- Building one -----------------------------------------------------------------------------------

type Box = { lo: Vector3, hi: Vector3 }

local TIPS = {
	side = CFrame.Angles(0, 0, math.rad(90)),
	back = CFrame.Angles(math.rad(-90), 0, 0),
}

local function overlaps(lo: Vector3, hi: Vector3, taken: { Box }): boolean
	for _, b in taken do
		if hi.X - 0.15 > b.lo.X and lo.X + 0.15 < b.hi.X and hi.Z - 0.15 > b.lo.Z and lo.Z + 0.15 < b.hi.Z then
			return true
		end
	end
	return false
end

-- Template `name` stood at (x, z) turned `rot` (and knocked over by `tip`), its lowest corner on
-- the lowest ground under it and sunk a little, so no corner hangs over a dip. Kept out of the boxes
-- already `taken` (camp space: `frame`), nudged away from the fire if it has to be. Returns the
-- model or nil.
local function prop(
	parent: Instance,
	name: string,
	at: Vector3,
	rot: CFrame,
	tip: string?,
	frame: CFrame,
	taken: { Box }
): Model?
	local centre = frame.Position
	local tpl = lib and lib:FindFirstChild(name)
	if not tpl or not tpl:IsA("Model") then
		return nil
	end
	local m = tpl:Clone()
	local turn = if tip and TIPS[tip] then rot * TIPS[tip] else rot
	local out = flat(at - centre)
	out = if out.Magnitude > 0.1 then out.Unit else Vector3.zAxis
	-- A kickable one (the camp chair: Map/Props LOOSE) is set on the HIGHEST ground under it, a
	-- hair up, and drops into place: started inside the slope, the physics would shoot it out.
	local loose = KICKABLE[name] == true
	for nudge = 0, 2 do
		local p = at + out * (nudge * 1.2)
		m:PivotTo(CFrame.new(p) * turn)
		local lo, hi = aabb(m)
		local hx, hz = (hi.X - lo.X) / 2 - 0.3, (hi.Z - lo.Z) / 2 - 0.3
		local floor = if loose then -math.huge else math.huge
		for _, o in { { 0, 0 }, { hx, hz }, { -hx, hz }, { hx, -hz }, { -hx, -hz } } do
			local y = ground(p.X + o[1], p.Z + o[2])
			if y then
				floor = if loose then math.max(floor, y) else math.min(floor, y)
			end
		end
		if floor == math.huge or floor == -math.huge then
			break
		end
		local sink = if loose then -0.05 elseif name == "Tent" or name == "CollapsedTent" then 0.25 else 0.15
		local shift = Vector3.new(p.X - (lo.X + hi.X) / 2, floor - sink - lo.Y, p.Z - (lo.Z + hi.Z) / 2)
		m:PivotTo(CFrame.new(shift) * m:GetPivot())
		local llo, lhi = aabb(m, frame)
		if not overlaps(llo, lhi, taken) and flat((llo + lhi) / 2).Magnitude < R then
			table.insert(taken, { lo = llo, hi = lhi })
			m.Parent = parent
			if loose then
				Props.loosen(m)
			end
			return m
		end
	end
	m:Destroy()
	return nil
end

-- A cold fire ring: stones round a bed of ash, three charred logs fallen in.
local function fireRing(parent: Instance, centre: Vector3, rng: Random)
	local m = Build.model("FireRing", parent)
	local n = 9
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
		local x, z = centre.X + math.cos(a) * 2.6, centre.Z + math.sin(a) * 2.6
		local y = ground(x, z) or centre.Y
		local size = Vector3.new(rng:NextNumber(1, 1.4), rng:NextNumber(0.6, 0.85), rng:NextNumber(0.8, 1.1))
		local shade = rng:NextNumber(0.85, 1.12)
		Build.part({
			Name = "Stone",
			Size = size,
			CFrame = CFrame.new(x, y + size.Y / 2 - 0.25, z)
				* CFrame.Angles(0, -a, 0)
				* CFrame.Angles(rng:NextNumber(-0.2, 0.2), 0, rng:NextNumber(-0.2, 0.2)),
			Color = Color3.new(
				math.min(1, STONE.R * shade),
				math.min(1, STONE.G * shade),
				math.min(1, STONE.B * shade)
			),
			Material = Enum.Material.Slate,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			Parent = m,
		})
	end
	-- The ash, lying on the ground's own slope (a cylinder runs along its X: X up the normal).
	local y, up = ground(centre.X, centre.Z)
	local normal = up or Vector3.yAxis
	local side = normal:Cross(Vector3.xAxis)
	side = if side.Magnitude > 0.1 then side.Unit else normal:Cross(Vector3.zAxis).Unit
	Build.part({
		Name = "Ash",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.12, 3.9, 3.9),
		CFrame = CFrame.fromMatrix(Vector3.new(centre.X, (y or centre.Y) - 0.02, centre.Z), normal, side),
		Color = ASH,
		Material = Enum.Material.Slate,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = m,
	})
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + rng:NextNumber(0, 0.8)
		local p0 = centre + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.8
		local p1 = centre + Vector3.new(math.cos(a + 2.4), 0, math.sin(a + 2.4)) * 0.45
		local y0 = (ground(p0.X, p0.Z) or centre.Y) + 0.2
		local y1 = (ground(p1.X, p1.Z) or centre.Y) + 0.32
		Nature.limb(m, Vector3.new(p0.X, y0, p0.Z), Vector3.new(p1.X, y1, p1.Z), 0.42, CHAR, {
			Name = "CharredLog",
			Material = Enum.Material.Slate,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end
	return m
end

-- Rests on a cooler's lid: either side of the middle, along it.
local function coolerRests(m: Model, rests: { CFrame })
	local lo, hi = aabb(m)
	local _, yaw = m:GetPivot():ToEulerAnglesYXZ()
	local top = CFrame.new((lo.X + hi.X) / 2, hi.Y, (lo.Z + hi.Z) / 2) * CFrame.Angles(0, yaw, 0)
	for _, x in { -0.35, 0.35 } do
		table.insert(rests, top * CFrame.new(x, 0, 0.05))
	end
end

-- Rests along the top of a log (`body`, its long axis `axis`), `apart` either side of its middle:
-- each found by a ray onto the log itself (its crown), the box lying along it.
local function logRests(model: Instance, body: BasePart, axis: Vector3, apart: number, rests: { CFrame })
	local along = flat(axis)
	if along.Magnitude < 0.1 then
		return
	end
	along = along.Unit
	local top = body.Position.Y + math.min(body.Size.Y, body.Size.Z) / 2
	onRay.FilterDescendantsInstances = { model }
	for _, k in { -apart, apart } do
		local p = Vector3.new(body.Position.X, top, body.Position.Z) + along * k
		local hit = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0), onRay)
		local y = if hit and hit.Normal.Y > 0.6 and math.abs(hit.Position.Y - top) < 0.6 then hit.Position.Y else top
		table.insert(rests, CFrame.fromMatrix(Vector3.new(p.X, y, p.Z), along, Vector3.yAxis))
	end
end

-- Rests on a log bench's seat: the Creator Store bench is a log with its middle carved into a
-- seat, a flat board of fresh-cut wood; either side of its middle, along it.
local function seatRests(m: Model, rests: { CFrame }): boolean
	local seat, area = nil, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Size.Y <= 0.25 and d.CFrame.UpVector.Y > 0.95 then
			local a = d.Size.X * d.Size.Z
			if math.max(d.Size.X, d.Size.Z) >= 3 and math.min(d.Size.X, d.Size.Z) >= 0.8 and a > area then
				seat, area = d, a
			end
		end
	end
	if not seat then
		return false
	end
	local long = if seat.Size.X >= seat.Size.Z then seat.CFrame.RightVector else seat.CFrame.LookVector
	local top = (seat.CFrame * CFrame.new(0, seat.Size.Y / 2, 0)).Position
	for _, k in { -1.2, 1.2 } do
		table.insert(rests, CFrame.fromMatrix(top + long * k, long, Vector3.yAxis))
	end
	return true
end

-- The biggest part of a model, and that part's longest axis in world space (Map/Props' mainAxis).
local function mainAxis(m: Model): (BasePart?, Vector3)
	local best, bestV = nil, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > bestV then
				best, bestV = d, v
			end
		end
	end
	if not best then
		return nil, Vector3.xAxis
	end
	local s = best.Size
	local axis = if s.X >= s.Y and s.X >= s.Z
		then best.CFrame.RightVector
		elseif s.Z >= s.Y then best.CFrame.LookVector
		else best.CFrame.UpVector
	return best, axis
end

local function buildCamp(folder: Instance, spec, centre: Vector3, trail: Vector3, rng: Random): Camp
	local m = Build.model(spec.name, folder)
	m:SetAttribute("Camp", spec.name)
	-- Camp space: -Z toward the trail.
	local toward = flat(trail - centre)
	local frame = CFrame.lookAt(centre, centre + (if toward.Magnitude > 0.1 then toward.Unit else Vector3.zAxis))
	fireRing(m, centre, rng)
	local taken: { Box } = { { lo = Vector3.new(-3.4, 0, -3.4), hi = Vector3.new(3.4, 0, 3.4) } } -- (the ring)
	local rests: { CFrame } = {}
	for _, item in spec.props do
		local name, lx, lz, face = item[1], item[2], item[3], item[4]
		local at = frame:PointToWorldSpace(Vector3.new(lx, 0, lz))
		local rot = if face == "fire"
			then CFrame.lookAt(at, Vector3.new(centre.X, at.Y, centre.Z)).Rotation
			else frame.Rotation * CFrame.Angles(0, math.rad(tonumber(face) or 0), 0)
		local model = prop(m, name, at, rot, item.tip, frame, taken)
		if model and item.rest and not item.tip then
			if name == "Cooler" then
				coolerRests(model, rests)
			elseif not seatRests(model, rests) then
				local body, axis = mainAxis(model)
				if body then
					logRests(model, body, axis, 1.3, rests)
				end
			end
		end
	end
	return { name = spec.name, centre = centre, folder = m, rests = rests }
end

-- The landmark Campsite (Map/Landmarks): its rests are Map/Props' cooler by the fire and the log
-- seats round it (not the one with the camper's note on it).
local function landmarkCamp(woods: { [string]: any }, folder: Instance): Camp?
	local base = woods.Landmarks and woods.Landmarks.Campsite
	if typeof(base) ~= "CFrame" or not woods.Model then
		return nil
	end
	local rests: { CFrame } = {}
	local props = woods.Model:FindFirstChild("CreatorProps")
	for _, m in if props then props:GetChildren() else {} do
		if
			m:IsA("Model")
			and m.Name == "Cooler"
			and flatDist(m:GetPivot().Position, base.Position) < 16
			and m:GetPivot().UpVector.Y > 0.95
		then
			coolerRests(m, rests)
		end
	end
	local landmarks = woods.Model:FindFirstChild("Landmarks")
	local site = landmarks and landmarks:FindFirstChild("Campsite")
	if site then
		local note = site:FindFirstChild("Note")
		for _, p in site:GetChildren() do
			if
				p:IsA("Part")
				and p.Shape == Enum.PartType.Cylinder
				and p.Material == Enum.Material.Wood
				and math.abs(p.Size.X - 6) < 0.3
				and math.abs(p.Size.Y - 1.6) < 0.2
				and not (note and note:IsA("BasePart") and flatDist(note.Position, p.Position) < 2.5)
			then
				logRests(site, p, p.CFrame.RightVector, 1.4, rests)
			end
		end
	end
	return { name = "Campsite", centre = base.Position, folder = folder, rests = rests }
end

-- The porta-potties: a placer (Map/Hides) that knows Woods' hides, paths and keep-outs, and one
-- spot per camp tried round its back edge (away from the trail), facing the fire.
local POTTY_RINGS = { R + 4, R + 7, R + 10 }
local POTTY_ANGLES = { 40, -40, 75, -75, 0, 110, -110 } -- (degrees off straight behind the fire)

local function pottyPlacer(woods: { [string]: any }, veg: { Instance })
	local info = woods.LandmarkInfo or {}
	local yard = woods.Yard
	local wall = woods.LockWall or 26
	local roadZ = woods.RoadZ or -175
	local lines = {}
	for _, t in woods.Trails or {} do
		table.insert(lines, { points = { t[1], t[2] }, half = 3.4 })
	end
	local world = woods.World or 680
	table.insert(lines, { points = { Vector3.new(-world, 0, roadZ), Vector3.new(world, 0, roadZ) }, half = 9 })
	local keep = {}
	for _, z in woods.HideZones or {} do
		if typeof(z.exit) == "Vector3" then
			table.insert(keep, { p = z.exit, r = 3 })
		end
	end
	for _, list in { woods.Containers or {}, woods.Notes or {} } do
		for _, c in list do
			local part = c.part
			if typeof(part) == "Instance" and part:IsA("BasePart") then
				table.insert(keep, { p = part.Position, r = 4 })
			end
		end
	end
	for _, sp in woods.Spots or {} do
		local q = if typeof(sp) == "CFrame" then sp.Position elseif typeof(sp) == "Vector3" then sp else nil
		if q then
			table.insert(keep, { p = q, r = 5 })
		end
	end
	local have = {}
	for _, h in woods.HideSpots or {} do
		table.insert(have, h.Inside.Position)
	end
	return Hides.placer({
		parent = woods.Model:FindFirstChild("Hides") or woods.Model,
		ground = function(x: number, z: number): number?
			return (ground(x, z))
		end,
		allowed = function(p: Vector3, r: number): boolean
			if yard then
				local dx = math.max(yard.minX - p.X, 0, p.X - yard.maxX)
				local dz = math.max(yard.minZ - p.Z, 0, p.Z - yard.maxZ)
				if math.sqrt(dx * dx + dz * dz) < wall + r then
					return false
				end
			end
			if math.abs(p.Z - roadZ) < 16 + r then
				return false
			end
			for name, base in woods.Landmarks or {} do
				if typeof(base) == "CFrame" then
					local lm = info[name]
					if flatDist(p, base.Position) < (if lm then lm[4] else 24) + 2 + r then
						return false
					end
				end
			end
			return true
		end,
		paths = lines,
		clear = veg,
		clearR = table.clone(CLEAR),
		clearSolid = { Trees = true },
		keep = keep,
		have = have,
		gap = 16,
	})
end

local function campPotty(placer, centre: Vector3, trail: Vector3): (any, string)
	local back = flat(centre - trail)
	back = if back.Magnitude > 0.1 then back.Unit else Vector3.zAxis
	local why = "nothing fits"
	for _, r in POTTY_RINGS do
		for _, deg in POTTY_ANGLES do
			local p = centre + CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(back) * r
			local spot, reason = placer.try("portaPotty", p, flat(centre - p))
			if spot then
				return spot, ""
			end
			why = reason
		end
	end
	return nil, why
end

function Camps.build(map: { [string]: any }): { Camp }
	local woods = map.Woods
	local out: { Camp } = {}
	if type(woods) ~= "table" or not woods.Model then
		return out
	end
	lib = ServerStorage:FindFirstChild("CreatorStore")
	-- (Raycasts can miss terrain written this frame: the school and the lobby just wrote some.)
	task.wait()
	local t0 = os.clock()
	local folder = Build.folder("Camps", woods.Model)
	local rng = Random.new(5150)
	local keep = keepOuts(woods)
	local veg = vegetation(woods)
	local trunks: { Vector3 } = {}
	local trees = woods.Model:FindFirstChild("Trees")
	for _, t in if trees then trees:GetChildren() else {} do
		if t:IsA("Model") then
			table.insert(trunks, t:GetPivot().Position)
		end
	end
	local placed: { Vector3 } = {}
	local landmark = landmarkCamp(woods, folder)
	if landmark then
		table.insert(out, landmark)
		table.insert(placed, landmark.centre)
	end
	local built, skipped, cleared = {}, {}, 0
	local toTrample: { Vector3 } = {}
	local faced: { { name: string, centre: Vector3, trail: Vector3 } } = {}
	for _, spec in CAMPS do
		local centre, why = fit(spec.at, woods, keep, placed, trunks, veg)
		if not centre then
			table.insert(skipped, spec.name .. " (" .. tostring(why) .. ")")
			continue
		end
		cleared += clearing(centre, veg)
		-- The nearest point on a trail: the camp faces it.
		local trail, best = centre + Vector3.new(0, 0, -1), math.huge
		for _, t in woods.Trails or {} do
			local a, b = t[1], t[2]
			local ab = flat(b - a)
			local len2 = ab:Dot(ab)
			local k = if len2 > 0 then math.clamp(flat(centre - a):Dot(ab) / len2, 0, 1) else 0
			local q = a + (b - a) * k
			local dist = flatDist(q, centre)
			if dist < best then
				trail, best = q, dist
			end
		end
		local camp = buildCamp(folder, spec, centre, trail, rng)
		table.insert(out, camp)
		table.insert(placed, centre)
		table.insert(toTrample, centre)
		table.insert(faced, { name = spec.name, centre = centre, trail = trail })
		table.insert(
			built,
			string.format(
				"%s (%d, %d, %d) %d rests",
				spec.name,
				math.floor(centre.X + 0.5),
				math.floor(centre.Y + 0.5),
				math.floor(centre.Z + 0.5),
				#camp.rests
			)
		)
	end
	-- Last (after every ray onto the ground): the dirt round each fire and leaf litter out to the
	-- tents (no grass blades up through a tent floor). Then a couple of frames, so anything that
	-- casts at the terrain next sees it.
	for _, c in toTrample do
		trample(c, R + 1, rng)
	end
	if #toTrample > 0 then
		task.wait()
		task.wait()
	end
	-- (After the trampling: they stand on the ground as it's left.)
	local potties = {}
	if #faced > 0 then
		local placer = pottyPlacer(woods, veg)
		woods.HideSpots = woods.HideSpots or {}
		woods.HideZones = woods.HideZones or {}
		woods.Lockable = woods.Lockable or {}
		for _, f in faced do
			local spot, why = campPotty(placer, f.centre, f.trail)
			if spot then
				local cf, size = spot.Model:GetBoundingBox()
				table.insert(woods.HideSpots, spot)
				table.insert(
					woods.HideZones,
					{ p = cf.Position, r = math.max(size.X, size.Z) / 2 + 1, exit = spot.Exit.Position }
				)
				table.insert(woods.Lockable, spot)
				local at = spot.Inside.Position
				table.insert(potties, string.format("%s (%.0f, %.0f)", f.name, at.X, at.Z))
			else
				table.insert(skipped, f.name .. "'s porta-potty (" .. why .. ")")
			end
		end
	end
	print(
		string.format(
			"[Camps] %d camps in the woods (%s%s), %d plants cleared, porta-potties at %s, in %.2fs%s",
			#out,
			if landmark then string.format("Campsite (-330, -60) %d rests; ", #landmark.rests) else "",
			table.concat(built, "; "),
			cleared,
			if #potties > 0 then table.concat(potties, ", ") else "none",
			os.clock() - t0,
			if #skipped > 0 then "; no room for " .. table.concat(skipped, ", ") else ""
		)
	)
	-- Every lockable out there now, Woods' and these.
	local nPotty, nShed = 0, 0
	for _, l in woods.Lockable or {} do
		if l.Model:GetAttribute("HideKind") == "shed" then
			nShed += 1
		else
			nPotty += 1
		end
	end
	print(string.format("[Woods] lockable hides in all: %d porta-potties, %d sheds", nPotty, nShed))
	return out
end

return Camps
