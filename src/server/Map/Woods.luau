-- The dark woods around the school: terrain, trees, the walled schoolyard with its chained
-- gate, the road where rescue arrives, the crash site where players start, a creek, and the
-- landmarks worth walking to (Map/Landmarks): sheds, camps, a playground, a burned cabin, a
-- fire tower, a hunter's blind, a shrine of dolls.
--
-- Look: rolling ground with leaf-litter and mud patches, conifer groves mixed with dead
-- wood (dead woods round the burned cabin and the ravine, spruce down the creek valley),
-- brush, stumps and fallen logs, warm lantern pools at the landmarks and one buzzing sodium
-- streetlight by the gate. The edges are natural: a ravine to the south, rock cliffs to the
-- east (the road runs through a cut), ridges and a black treeline north and west.

local CollectionService = game:GetService("CollectionService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Build = require(script.Parent.Build)
local Hides = require(script.Parent.Hides)
local Layout = require(ReplicatedStorage.Shared.Nights.Night1).Layout
local Landmarks = require(script.Parent.Landmarks)
local Nature = require(script.Parent.Nature)

local Woods = {}

local WORLD = Layout.World -- half-size of the playable woods
local INNER = 470 -- the old woods: full tree density inside this, thinner out past it
local YARD = { minX = -170, maxX = 170, minZ = -140, maxZ = 120 }
local ROAD_Z = -175
local ROAD_Y = 2 -- walking surface of the road (terrain draws ~2 studs above its fill line)
local CRASH = Vector3.new(-200, 0, -330)

-- name = { x, z, yaw (deg), clearing radius }
local LANDMARKS = {
	Shed = { 230, -300, 15, 22 },
	Campsite = { -330, -60, 0, 24 },
	Bus = { 320, 80, 35, 36 },
	Well = { -280, 230, 0, 20 },
	Graveyard = { -60, 290, 0, 30 },
	Playground = { -470, -430, 0, 32 },
	Cabin = { 520, -420, 20, 28 },
	Tower = { 470, 420, 10, 20 },
	Blind = { -570, 70, 90, 16 },
	Shrine = { -430, 600, 200, 24 },
	Bridge = { -330, 470, 0, 18 }, -- yaw set across the creek below
}

-- The creek: a shallow stream across the north-west, crossed by the footbridge (shared with
-- the client, which hangs a running-water sound on it).
local CREEK = Layout.Creek
do
	local a, b = CREEK[3], CREEK[5]
	local d = (b - a).Unit
	LANDMARKS.Bridge[3] = math.deg(math.atan2(-d.Z, d.X))
end

-- The car's way out to the road (Server.Nights.Night1.Car drives it): kept clear of trees.
local DRIVE = {
	{ CRASH + Vector3.new(-12, 0, 18), Vector3.new(-190, 0, -291) },
	{ Vector3.new(-190, 0, -291), Vector3.new(-185, 0, -252) },
	{ Vector3.new(-185, 0, -252), Vector3.new(-170, 0, -191) },
	{ Vector3.new(-170, 0, -191), Vector3.new(-149, 0, -171) },
}

-- Trails are carved as mud strips; trees avoid them.
local TRAILS = {
	{ CRASH, Vector3.new(-185, 0, -250) },
	{ Vector3.new(-185, 0, -250), Vector3.new(-170, 0, ROAD_Z - 10) },
	{ Vector3.new(200, 0, ROAD_Z - 10), Vector3.new(225, 0, -290) },
	{ Vector3.new(-190, 0, ROAD_Z + 8), Vector3.new(-310, 0, -70) },
	{ Vector3.new(190, 0, ROAD_Z + 8), Vector3.new(300, 0, 70) },
	{ Vector3.new(-185, 0, 40), Vector3.new(-270, 0, 220) },
	{ Vector3.new(-185, 0, 40), Vector3.new(-185, 0, ROAD_Z + 8) },
	{ Vector3.new(-60, 0, 135), Vector3.new(-60, 0, 280) },
	{ Vector3.new(-185, 0, 135), Vector3.new(-60, 0, 135) },
	{ Vector3.new(-185, 0, 40), Vector3.new(-185, 0, 135) },
	-- Out to the newer landmarks.
	{ CRASH, Vector3.new(-330, 0, -388) },
	{ Vector3.new(-330, 0, -388), Vector3.new(-446, 0, -424) },
	{ Vector3.new(238, 0, -306), Vector3.new(380, 0, -372) },
	{ Vector3.new(380, 0, -372), Vector3.new(498, 0, -412) },
	{ Vector3.new(326, 0, 100), Vector3.new(404, 0, 252) },
	{ Vector3.new(404, 0, 252), Vector3.new(462, 0, 402) },
	{ Vector3.new(-346, 0, -52), Vector3.new(-460, 0, 22) },
	{ Vector3.new(-460, 0, 22), Vector3.new(-556, 0, 66) },
	{ Vector3.new(-282, 0, 242), Vector3.new(-312, 0, 360) },
	{ Vector3.new(-312, 0, 360), Vector3.new(-331, 0, 452) },
	{ Vector3.new(-333, 0, 488), Vector3.new(-386, 0, 546) },
	{ Vector3.new(-386, 0, 546), Vector3.new(-418, 0, 582) },
}

local function distToSegment(p: Vector3, a: Vector3, b: Vector3): number
	local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local ap = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
	local t = math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1)
	return (ap - ab * t).Magnitude
end

local function creekDist(p: Vector3): number
	local best = math.huge
	for i = 1, #CREEK - 1 do
		best = math.min(best, distToSegment(p, CREEK[i], CREEK[i + 1]))
	end
	return best
end

local function blocked(p: Vector3, margin: number): boolean
	if
		p.X > YARD.minX - margin
		and p.X < YARD.maxX + margin
		and p.Z > YARD.minZ - margin
		and p.Z < YARD.maxZ + margin
	then
		return true
	end
	if math.abs(p.Z - ROAD_Z) < 16 + margin then
		return true
	end
	if (p - CRASH).Magnitude < 28 + margin then
		return true
	end
	for _, lm in LANDMARKS do
		local dx, dz = p.X - lm[1], p.Z - lm[2]
		if dx * dx + dz * dz < (lm[4] + margin) ^ 2 then
			return true
		end
	end
	for _, t in TRAILS do
		if distToSegment(p, t[1], t[2]) < 5 + margin then
			return true
		end
	end
	-- The old logging track the car drives out on (Night1.Car) is kept wider: a car's width
	-- either side of the trail, so nothing grows through it.
	for _, t in DRIVE do
		if distToSegment(p, t[1], t[2]) < 9 + margin then
			return true
		end
	end
	if creekDist(p) < 9 + margin then
		return true
	end
	return false
end

-- Which forest grows here.
local function biomeAt(p: Vector3): string
	local cabin = LANDMARKS.Cabin
	local dx, dz = p.X - cabin[1], p.Z - cabin[2]
	if dx * dx + dz * dz < 170 * 170 then
		return "dead" -- the fire took the woods round the groundskeeper's cabin
	end
	if p.Z < -WORLD + 80 then
		return "dead" -- along the ravine lip
	end
	if creekDist(p) < 110 then
		return "spruce"
	end
	local n = math.noise(p.X / 240, p.Z / 240, 4.2)
	if n > 0.32 then
		return "spruce"
	elseif n < -0.38 then
		return "dead"
	end
	return "mixed"
end

-- Terrain bumps (FillBall) are recorded so logs can stay on flat ground.
local HILLS: { { c: Vector3, r: number } } = {}

local function heightAt(x: number, z: number): number
	local h = 0
	for _, hill in HILLS do
		local dx, dz = x - hill.c.X, z - hill.c.Z
		local d2 = dx * dx + dz * dz
		local r2 = hill.r * hill.r
		if d2 < r2 then
			local y = hill.c.Y + math.sqrt(r2 - d2)
			if y > h then
				h = y
			end
		end
	end
	return h
end

-- The real walking surface (terrain raycast), sunk by `sink`.
local function ground(p: Vector3, sink: number?): Vector3
	local y = Nature.surfaceY(p.X, p.Z, 220) or (heightAt(p.X, p.Z) + 2)
	return Vector3.new(p.X, y - (sink or 0.3), p.Z)
end

-- Repaints the top soil layer (y -4..0, under the surface the ground fill leaves at y = 2) where
-- `inside(x, z)` says, voxel by voxel. Terrain Fill* used as paint only recolours voxels wholly
-- inside the shape: a 7-stud trail at an angle covers next to none, so the trails came out grass.
-- Only soft ground is repainted (not the road, the yard paving or the creek).
local SOFT = {
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Mud] = true,
}
local function paintSoil(
	t: Terrain,
	min: Vector2,
	max: Vector2,
	material: Enum.Material,
	inside: (x: number, z: number) -> boolean
)
	local lo = Vector3.new(math.floor(min.X / 4) * 4, -4, math.floor(min.Y / 4) * 4)
	local hi = Vector3.new(math.ceil(max.X / 4) * 4, 0, math.ceil(max.Y / 4) * 4)
	local region = Region3.new(lo, hi)
	local mats, occ = t:ReadVoxels(region, 4)
	for x = 1, #mats do
		local column, filled = mats[x][1], occ[x][1]
		for z = 1, #column do
			if filled[z] > 0 and SOFT[column[z]] and inside(lo.X + (x - 0.5) * 4, lo.Z + (z - 0.5) * 4) then
				column[z] = material
			end
		end
	end
	t:WriteVoxels(region, 4, mats, occ)
end

local function paintStrip(t: Terrain, a: Vector3, b: Vector3, half: number, material: Enum.Material)
	local min = Vector2.new(math.min(a.X, b.X) - half - 4, math.min(a.Z, b.Z) - half - 4)
	local max = Vector2.new(math.max(a.X, b.X) + half + 4, math.max(a.Z, b.Z) + half + 4)
	paintSoil(t, min, max, material, function(x, z)
		return distToSegment(Vector3.new(x, 0, z), a, b) <= half
	end)
end

local function paintDisc(t: Terrain, x0: number, z0: number, r: number, material: Enum.Material)
	paintSoil(t, Vector2.new(x0 - r, z0 - r), Vector2.new(x0 + r, z0 + r), material, function(x, z)
		return (x - x0) ^ 2 + (z - z0) ^ 2 <= r * r
	end)
end

local function terrain()
	local t = workspace.Terrain
	t:Clear()
	pcall(function()
		t.Decoration = true
	end)
	table.clear(HILLS)
	-- Real-world dark ground, not black paint: the night's darkness comes from the lighting.
	-- (Near-black terrain swallowed the flashlight; grass at ~2% reflectance never lit up.)
	t:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(70, 84, 54))
	t:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(74, 80, 50))
	t:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(70, 58, 46))
	t:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(80, 68, 54))
	t:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(90, 90, 92))
	t:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(78, 78, 82))
	t:SetMaterialColor(Enum.Material.Asphalt, Color3.fromRGB(58, 58, 60))
	t:SetMaterialColor(Enum.Material.Pavement, Color3.fromRGB(98, 98, 94))
	t:SetMaterialColor(Enum.Material.Concrete, Color3.fromRGB(92, 92, 88))
	t.WaterWaveSize = 0
	t.WaterColor = Color3.fromRGB(14, 20, 22)
	t.WaterTransparency = 0.6
	t.WaterReflectance = 0.4
	-- Ground runs well past the edges so the backdrop treeline stands on something.
	local SPAN = WORLD * 2 + 520
	t:FillBlock(CFrame.new(0, -6, 0), Vector3.new(SPAN, 12, SPAN), Enum.Material.Grass)
	-- Under the school building: no grass blades poking through the floor.
	t:FillBlock(CFrame.new(0, -2, 0), Vector3.new(252, 4, 156), Enum.Material.Concrete)
	-- Yard ground, path to the door, road.
	t:FillBlock(CFrame.new(0, -2, -108), Vector3.new(16, 4, 68), Enum.Material.Pavement)
	t:FillBlock(CFrame.new(0, -2, ROAD_Z), Vector3.new(SPAN, 4, 26), Enum.Material.Asphalt)
	t:FillBlock(CFrame.new(0, -2, -150), Vector3.new(20, 4, 24), Enum.Material.Pavement)
	local rng = Random.new(77)
	-- Leaf litter, bare dirt and mud patches break up the grass (flush with the surface).
	for _ = 1, 300 do
		local p = Vector3.new(rng:NextNumber(-WORLD, WORLD), 0, rng:NextNumber(-WORLD, WORLD))
		local r = rng:NextNumber(6, 22)
		if not blocked(p, r) then
			local roll = rng:NextNumber()
			local mat = if roll < 0.55
				then Enum.Material.LeafyGrass
				elseif roll < 0.85 then Enum.Material.Ground
				else Enum.Material.Mud
			t:FillCylinder(CFrame.new(p.X, -2, p.Z), 4, r, mat)
		end
	end
	-- The schoolyard: trampled dirt and leaf drifts along the wall.
	for _ = 1, 26 do
		local p =
			Vector3.new(rng:NextNumber(YARD.minX + 8, YARD.maxX - 8), 0, rng:NextNumber(YARD.minZ + 8, YARD.maxZ - 8))
		local r = rng:NextNumber(5, 14)
		if not (p.X > -126 and p.X < 126 and p.Z > -78 and p.Z < 78) and math.abs(p.X) > 12 + r then
			t:FillCylinder(
				CFrame.new(p.X, -2, p.Z),
				4,
				r,
				if rng:NextNumber() < 0.6 then Enum.Material.LeafyGrass else Enum.Material.Ground
			)
		end
	end
	-- The car's way out (Night1.Car): bare packed earth a car's width wide, so no grass blades
	-- grow up through its floor. The trail's mud goes down the middle of it below.
	for _, seg in DRIVE do
		paintStrip(t, seg[1], seg[2], 6.5, Enum.Material.Ground)
	end
	-- Packed dirt in the clearings: bare where people (and things) have trodden.
	-- (Axis-aligned on the voxel grid, so this one fill does land.)
	t:FillBlock(CFrame.new(CRASH.X, -2, CRASH.Z), Vector3.new(32, 4, 32), Enum.Material.Ground)
	-- Where the car sits and backs out (it's longer than the clearing's dirt patch).
	paintDisc(t, CRASH.X + 3, CRASH.Z + 14, 19, Enum.Material.Ground)
	for _, name in { "Playground", "Cabin", "Bus", "Campsite", "Shed", "Well", "Tower", "Shrine" } do
		local lm = LANDMARKS[name]
		paintDisc(
			t,
			lm[1],
			lm[2],
			lm[4] - 6,
			if name == "Shrine" then Enum.Material.LeafyGrass else Enum.Material.Ground
		)
	end
	-- The trails: a mud ribbon you can follow by flashlight (and the monster can follow you along).
	for _, trail in TRAILS do
		paintStrip(t, trail[1], trail[2], 3.4, Enum.Material.Mud)
	end
	local function hill(c: Vector3, r: number, mat: Enum.Material?)
		table.insert(HILLS, { c = c, r = r })
		t:FillBall(c, r, mat or Enum.Material.Grass)
	end
	-- Rolling hills away from the trails and landmarks.
	for _ = 1, 96 do
		local p = Vector3.new(rng:NextNumber(-WORLD, WORLD), 0, rng:NextNumber(-WORLD, WORLD))
		local r = rng:NextNumber(16, 32)
		if not blocked(p, r + 2) then
			hill(p + Vector3.new(0, -(r - rng:NextNumber(2.5, 10)), 0), r)
		end
	end
	-- Low mounds for a bit of unevenness everywhere.
	for _ = 1, 180 do
		local p = Vector3.new(rng:NextNumber(-WORLD, WORLD), 0, rng:NextNumber(-WORLD, WORLD))
		local r = rng:NextNumber(7, 13)
		if not blocked(p, r + 1) then
			hill(p + Vector3.new(0, -(r - rng:NextNumber(0.8, 2.6)), 0), r)
		end
	end
	-- North and west: ridges just past the playable edge close off the horizon.
	for side = 1, 2 do
		for k = 0, 12 do
			local along = -WORLD + 40 + k * ((WORLD * 2 - 80) / 12) + rng:NextNumber(-25, 25)
			local out = WORLD + rng:NextNumber(18, 40)
			local p = if side == 1 then Vector3.new(-out, 0, along) else Vector3.new(along, 0, out)
			local r = rng:NextNumber(42, 64)
			if math.abs(p.Z - ROAD_Z) > r + 18 and creekDist(p) > r * 0.5 then
				hill(p + Vector3.new(0, -(r - rng:NextNumber(14, 30)), 0), r)
			end
		end
	end
	-- East: a wall of rock cliffs, with the road running out through a cut.
	for k = 0, 30 do
		local z = -WORLD - 220 + k * ((WORLD * 2 + 440) / 30) + rng:NextNumber(-12, 12)
		if math.abs(z - ROAD_Z) > 48 then
			local r = rng:NextNumber(30, 44)
			local c = Vector3.new(WORLD + 34 + rng:NextNumber(-8, 14), rng:NextNumber(4, 18), z)
			t:FillBall(c, r, Enum.Material.Rock)
			table.insert(HILLS, { c = c, r = r })
			if rng:NextNumber() < 0.6 then
				t:FillBall(
					c + Vector3.new(rng:NextNumber(-10, 6), r * 0.6, rng:NextNumber(-14, 14)),
					r * 0.55,
					Enum.Material.Slate
				)
			end
		end
	end
	-- The cut's walls: lower, broken rock on both sides of the road.
	for _, s in { -1, 1 } do
		for k = 0, 3 do
			local c = Vector3.new(WORLD + 6 + k * 18, rng:NextNumber(-2, 4), ROAD_Z + s * (28 + rng:NextNumber(0, 6)))
			t:FillBall(c, rng:NextNumber(10, 15), Enum.Material.Rock)
		end
	end
	-- South: the ravine. A deep cut with rock walls and a floor far below, just past the edge.
	local rz0, rz1 = -WORLD - 18, -WORLD - 64
	local rMid, rW = (rz0 + rz1) / 2, rz0 - rz1
	t:FillBlock(CFrame.new(0, -6, rMid), Vector3.new(SPAN, 12, rW), Enum.Material.Air)
	t:FillBlock(CFrame.new(0, -60, rMid), Vector3.new(SPAN, 8, rW + 16), Enum.Material.Rock)
	for _, z in { rz0 + 4, rz1 - 4 } do
		t:FillBlock(CFrame.new(0, -30, z), Vector3.new(SPAN, 60, 8), Enum.Material.Rock)
	end
	-- Jagged lip and fallen boulders.
	for k = 0, 60 do
		local x = -SPAN / 2 + k * (SPAN / 60) + rng:NextNumber(-10, 10)
		if rng:NextNumber() < 0.7 then
			t:FillBall(
				Vector3.new(x, rng:NextNumber(-4, 0), rz0 + rng:NextNumber(-2, 4)),
				rng:NextNumber(4, 8),
				Enum.Material.Rock
			)
		end
		if rng:NextNumber() < 0.5 then
			t:FillBall(
				Vector3.new(x, rng:NextNumber(-30, -14), rz0 - rng:NextNumber(0, 6)),
				rng:NextNumber(5, 10),
				Enum.Material.Rock
			)
		end
		if rng:NextNumber() < 0.4 then
			t:FillBall(
				Vector3.new(x, -56 + rng:NextNumber(0, 4), rMid + rng:NextNumber(-12, 12)),
				rng:NextNumber(4, 9),
				Enum.Material.Slate
			)
		end
	end
	-- Lumps of bare rock on a few of the bigger hills.
	for i = 1, #HILLS, 5 do
		local h = HILLS[i]
		if h.r > 20 and h.r < 40 and h.c.Y < 0 then
			local top = Vector3.new(h.c.X, h.c.Y + h.r, h.c.Z)
			t:FillBall(
				top + Vector3.new(rng:NextNumber(-6, 6), -2, rng:NextNumber(-6, 6)),
				rng:NextNumber(4, 7),
				Enum.Material.Rock
			)
		end
	end
	-- The creek: a channel cut into the ground, a muddy bed and a shallow run of water.
	for i = 1, #CREEK - 1 do
		local a, b = CREEK[i], CREEK[i + 1]
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Z), Vector3.new(b.X, 0, b.Z))
		t:FillBlock(cf * CFrame.new(0, -1, 0), Vector3.new(14, 6, len + 8), Enum.Material.Air)
		t:FillBlock(cf * CFrame.new(0, -6, 0), Vector3.new(15, 4, len + 8), Enum.Material.Mud)
		t:FillBlock(cf * CFrame.new(0, -3, 0), Vector3.new(9, 2, len + 6), Enum.Material.Water)
		-- Stones along the banks.
		for _ = 1, math.floor(len / 18) do
			local q = a:Lerp(b, rng:NextNumber())
			local side = cf.RightVector * (if rng:NextNumber() < 0.5 then 7.5 else -7.5)
			t:FillBall(Vector3.new(q.X, -1.5, q.Z) + side, rng:NextNumber(1.8, 3.2), Enum.Material.Slate)
		end
	end
	-- Smooth terrain draws a solid top voxel ~2 studs above its fill line, so the ground out
	-- here walks at y≈2. Inside the school that would bury the floor slabs (top at y=0.6), so
	-- carve the top layer out of the building's footprint and out of the slot for the entrance
	-- ramp (School.luau) — the floors themselves are the walking surface in there.
	-- The layer left exposed underneath must not be Grass, or its blades poke up through the floor.
	t:FillBlock(CFrame.new(0, -6, 0), Vector3.new(252, 4, 156), Enum.Material.Concrete)
	t:FillBlock(CFrame.new(0, -6, -76), Vector3.new(16, 4, 8), Enum.Material.Concrete)
	t:FillBlock(CFrame.new(0, -2, 0), Vector3.new(240, 4, 144), Enum.Material.Air)
	t:FillBlock(CFrame.new(0, -2, -76), Vector3.new(16, 4, 8), Enum.Material.Air)
end

local function invisibleWall(parent: Instance, cf: CFrame, size: Vector3)
	Build.part({
		Name = "Boundary",
		Size = size,
		CFrame = cf,
		Transparency = 1,
		CanCollide = true,
		CastShadow = false,
		Parent = parent,
	})
end

local function yardWall(parent: Instance)
	local wallH, thick = 9, 2
	local brick = Color3.fromRGB(80, 44, 38)
	local function seg(a: Vector2, b: Vector2, openings)
		Build.wall(parent, a, b, {
			baseY = -1,
			height = wallH + 1,
			thickness = thick,
			material = Enum.Material.Brick,
			color = brick,
			openings = openings,
			name = "YardWall",
		})
	end
	local minX, maxX, minZ, maxZ = YARD.minX, YARD.maxX, YARD.minZ, YARD.maxZ
	seg(Vector2.new(minX, maxZ), Vector2.new(maxX, maxZ), {})
	seg(Vector2.new(minX, minZ), Vector2.new(minX, maxZ), {})
	seg(Vector2.new(maxX, minZ), Vector2.new(maxX, maxZ), {})
	seg(
		Vector2.new(minX, minZ),
		Vector2.new(maxX, minZ),
		{ { at = 0 - minX, width = 20, bottom = 0, top = wallH + 1 } }
	)
	-- Pillars with stone caps.
	local function pillar(x: number, z: number, h: number?)
		local ph = h or (wallH + 1.6)
		Build.part({
			Size = Vector3.new(3.2, ph, 3.2),
			CFrame = CFrame.new(x, ph / 2 - 0.5, z),
			Color = Color3.fromRGB(64, 36, 32),
			Material = Enum.Material.Brick,
			Parent = parent,
		})
		Build.part({
			Size = Vector3.new(3.8, 0.6, 3.8),
			CFrame = CFrame.new(x, ph - 0.2, z),
			Color = Color3.fromRGB(90, 88, 84),
			Material = Enum.Material.Concrete,
			Parent = parent,
		})
	end
	for x = minX, maxX, 20 do
		pillar(x, maxZ)
		if math.abs(x) > 12 then
			pillar(x, minZ)
		end
	end
	for z = minZ, maxZ, 20 do
		pillar(minX, z)
		pillar(maxX, z)
	end
	-- Gate pillars stand 0.1 proud of the wall ends (x = +/-10): flush, the brick z-fought.
	pillar(-11.5, minZ, 13)
	pillar(11.5, minZ, 13)
	-- Arch sign over the gate.
	local arch = Build.part({
		Size = Vector3.new(26, 2.4, 0.6),
		CFrame = CFrame.new(0, 13.9, minZ),
		Color = Color3.fromRGB(28, 28, 30),
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	Build.label(
		arch,
		"WILLOW CREEK ELEMENTARY",
		{ Font = Enum.Font.Antique, TextColor3 = Color3.fromRGB(170, 160, 130), Face = Enum.NormalId.Back }
	)
	Build.label(
		arch,
		"WILLOW CREEK ELEMENTARY",
		{ Font = Enum.Font.Antique, TextColor3 = Color3.fromRGB(170, 160, 130), Face = Enum.NormalId.Front }
	)
end

-- Iron gate leaf. Hinge on the outside edge; returns the model (pivot = hinge).
local function gateLeaf(parent: Instance, hingeX: number, dirX: number, z: number): Model
	local m = Build.model(if dirX > 0 then "LeftLeaf" else "RightLeaf", parent)
	local iron = Color3.fromRGB(26, 26, 28)
	local w = 10
	local hinge = Build.part({
		Name = "Hinge",
		Size = Vector3.new(0.5, 10, 0.5),
		CFrame = CFrame.new(hingeX, 5, z),
		Color = iron,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	m.PrimaryPart = hinge
	for _, y in { 0.8, 5, 9.2 } do
		Build.part({
			Size = Vector3.new(w, 0.35, 0.35),
			CFrame = CFrame.new(hingeX + dirX * w / 2, y, z),
			Color = iron,
			Material = Enum.Material.Metal,
			Parent = m,
		})
	end
	for i = 1, 9 do
		local x = hingeX + dirX * (i * w / 10)
		Build.part({
			Size = Vector3.new(0.25, 10.4, 0.25),
			CFrame = CFrame.new(x, 5.2, z),
			Color = iron,
			Material = Enum.Material.Metal,
			Parent = m,
		})
		local spike = Build.new("WedgePart", {
			Size = Vector3.new(0.25, 0.8, 0.4),
			CFrame = CFrame.new(x, 10.8, z),
			Color = iron,
			Material = Enum.Material.Metal,
		})
		spike.Parent = m
	end
	-- Full-size invisible collider so players can't squeeze through the bars.
	Build.part({
		Name = "Collider",
		Size = Vector3.new(w, 10, 0.6),
		CFrame = CFrame.new(hingeX + dirX * w / 2, 5, z),
		Transparency = 1,
		CastShadow = false,
		Parent = m,
	})
	return m
end

local function buildGate(parent: Instance)
	local gate = Build.model("Gate", parent)
	local z = YARD.minZ
	local left = gateLeaf(gate, -10, 1, z)
	local right = gateLeaf(gate, 10, -1, z)
	local chain = Build.part({
		Name = "Chain",
		Size = Vector3.new(1.6, 2.2, 1.2),
		CFrame = CFrame.new(0, 5, z - 0.4),
		Color = Color3.fromRGB(110, 110, 104),
		Material = Enum.Material.DiamondPlate,
		Parent = gate,
	})
	local lock = Build.part({
		Name = "Padlock",
		Size = Vector3.new(0.9, 1.1, 0.4),
		CFrame = CFrame.new(0, 3.6, z - 1),
		Color = Color3.fromRGB(150, 120, 40),
		Material = Enum.Material.Metal,
		Parent = gate,
	})
	local prompt = Build.new("ProximityPrompt", {
		ActionText = "Cut Chain",
		ObjectText = "Chained Gate",
		HoldDuration = 1.5,
		MaxActivationDistance = 9,
		RequiresLineOfSight = false,
		Parent = chain,
	})
	return {
		Model = gate,
		Left = left,
		Right = right,
		LeftClosed = left:GetPivot(),
		RightClosed = right:GetPivot(),
		Chain = chain,
		Lock = lock,
		Prompt = prompt,
		Position = chain.Position,
	}
end

local H = Landmarks.helpers

local function yardProps(parent: Instance, rng: Random)
	local gy = H.groundY(-60, 96)
	-- Hedge bushes along the inside of the wall (hiding spots on Hard where the monster roams outside).
	-- (In their own folders, so the yard's hiding places can make room among them: Map/Hides.)
	local hedges = Build.folder("Hedges", parent)
	local drift = Build.folder("Drift", parent)
	for _ = 1, 26 do
		local side = rng:NextInteger(1, 4)
		local p
		if side == 1 then
			p = Vector3.new(rng:NextNumber(YARD.minX + 8, YARD.maxX - 8), 0, YARD.maxZ - 6)
		elseif side == 2 then
			p = Vector3.new(YARD.minX + 6, 0, rng:NextNumber(YARD.minZ + 10, YARD.maxZ - 8))
		elseif side == 3 then
			p = Vector3.new(YARD.maxX - 6, 0, rng:NextNumber(YARD.minZ + 10, YARD.maxZ - 8))
		else
			local x = rng:NextNumber(30, YARD.maxX - 10) * (if rng:NextNumber() < 0.5 then -1 else 1)
			p = Vector3.new(x, 0, YARD.minZ + 7)
		end
		Nature.bush(hedges, p, rng)
	end
	-- Brush and dead leaves drifted against the inside of the wall.
	for _ = 1, 40 do
		local side = rng:NextInteger(1, 3)
		local p
		if side == 1 then
			p = Vector3.new(rng:NextNumber(YARD.minX + 4, YARD.maxX - 4), 0, YARD.maxZ - rng:NextNumber(2, 5))
		elseif side == 2 then
			p = Vector3.new(YARD.minX + rng:NextNumber(2, 5), 0, rng:NextNumber(YARD.minZ + 6, YARD.maxZ - 4))
		else
			p = Vector3.new(YARD.maxX - rng:NextNumber(2, 5), 0, rng:NextNumber(YARD.minZ + 6, YARD.maxZ - 4))
		end
		Nature.undergrowth(drift, p - Vector3.new(0, 0.5, 0), rng)
	end
	-- Rain puddles on the path up to the door: they catch the moon and the streetlight.
	for _, pz in { -88, -101, -117, -129, -146 } do
		local px = rng:NextNumber(-4, 4)
		Nature.deco({
			Name = "Puddle",
			Size = Vector3.new(rng:NextNumber(3, 6), 0.05, rng:NextNumber(2.5, 4.5)),
			CFrame = CFrame.new(px, H.groundY(px, pz) + 0.03, pz) * CFrame.Angles(0, rng:NextNumber() * 3, 0),
			Color = Color3.fromRGB(16, 18, 22),
			Material = Enum.Material.Glass,
			Reflectance = 0.25,
			Parent = parent,
		})
	end
	-- Swing set behind the school: A-frame legs up to the bar, chains hanging straight.
	local metal = Color3.fromRGB(110, 40, 36)
	local bar = gy + 8.6
	for _, x in { -72, -48 } do
		for _, dz in { -3, 3 } do
			Nature.limb(parent, Vector3.new(x, gy - 0.5, 96 + dz), Vector3.new(x, bar, 96), 0.5, metal, {
				Material = Enum.Material.CorrodedMetal,
			})
		end
	end
	Nature.limb(parent, Vector3.new(-72.6, bar, 96), Vector3.new(-47.4, bar, 96), 0.5, metal, {
		Material = Enum.Material.CorrodedMetal,
	})
	for _, x in { -66, -60, -54 } do
		for _, dx in { -0.8, 0.8 } do
			Build.part({
				Size = Vector3.new(0.1, 5.4, 0.1),
				CFrame = CFrame.new(x + dx, bar - 2.7, 96),
				Color = Color3.fromRGB(60, 60, 60),
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = parent,
			})
		end
		Build.part({
			Size = Vector3.new(2, 0.25, 0.9),
			CFrame = CFrame.new(x, bar - 5.35, 96),
			Color = Color3.fromRGB(30, 30, 30),
			Material = Enum.Material.Rubber,
			Parent = parent,
		})
	end
	-- Slide.
	Build.part({
		Size = Vector3.new(4, 0.4, 14),
		CFrame = CFrame.new(55, gy + 2.6, 96) * CFrame.Angles(math.rad(-28), 0, 0),
		Color = Color3.fromRGB(130, 110, 40),
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	Build.part({
		Size = Vector3.new(4, 6.6, 4),
		CFrame = CFrame.new(55, gy + 2.9, 104),
		Color = metal,
		Material = Enum.Material.CorrodedMetal,
		Parent = parent,
	})
	-- Flagpole with a tattered flag.
	Build.part({
		Size = Vector3.new(0.5, 26, 0.5),
		CFrame = CFrame.new(-34, 13, -104),
		Color = Color3.fromRGB(140, 140, 140),
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	Build.part({
		Size = Vector3.new(6, 3.4, 0.1),
		CFrame = CFrame.new(-31, 23, -104) * CFrame.Angles(0, 0, math.rad(-8)),
		Color = Color3.fromRGB(110, 40, 40),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Parent = parent,
	})
	-- Benches + dumpster, standing on the yard's surface.
	local by = H.groundY(38, -100)
	for _, x in { 30, 46 } do
		Build.part({
			Size = Vector3.new(6, 1.8, 1.6),
			CFrame = CFrame.new(x, by + 0.6, -100),
			Color = Color3.fromRGB(40, 40, 40),
			Material = Enum.Material.Concrete,
			Parent = parent,
		})
		Build.part({
			Size = Vector3.new(7, 0.4, 2),
			CFrame = CFrame.new(x, by + 1.7, -100),
			Color = Color3.fromRGB(80, 60, 40),
			Material = Enum.Material.WoodPlanks,
			Parent = parent,
		})
		Build.part({
			Size = Vector3.new(7, 2, 0.3),
			CFrame = CFrame.new(x, by + 2.85, -99.1),
			Color = Color3.fromRGB(80, 60, 40),
			Material = Enum.Material.WoodPlanks,
			Parent = parent,
		})
	end
	-- (The dumpster by the east wall is a hiding place now: yardHides.)
	for _ = 1, 6 do
		local p = Vector3.new(rng:NextNumber(-150, 150), 0, rng:NextNumber(82, 112))
		Nature.deadTree(parent, ground(p, 0.4), rng, 0.8)
	end
	for _, p in
		{ Vector3.new(-140, 0, -110), Vector3.new(140, 0, -100), Vector3.new(-150, 0, 20), Vector3.new(150, 0, 60) }
	do
		Nature.deadTree(parent, ground(p, 0.4), rng, 0.9)
	end
end

-- The groundskeeper's maintenance shed in the yard, west of the school. Locked: Pike's keys
-- (out at his cabin) open it. Inside: the boiler room key on the key board.
local SHED = { minX = -152, maxX = -138, minZ = -41, maxZ = -29, doorZ = -35 }

local function janitorShed(parent: Instance)
	local m = Build.model("JanitorShed", parent)
	local gy = H.groundY((SHED.minX + SHED.maxX) / 2, (SHED.minZ + SHED.maxZ) / 2)
	local cx, cz = (SHED.minX + SHED.maxX) / 2, (SHED.minZ + SHED.maxZ) / 2
	local brick = Color3.fromRGB(78, 46, 40)
	H.part(
		m,
		Vector3.new(14, 0.4, 12),
		CFrame.new(cx, gy + 0.1, cz),
		Color3.fromRGB(70, 70, 68),
		Enum.Material.Concrete
	)
	local wall = { baseY = gy - 0.5, height = 10.5, thickness = 0.8, material = Enum.Material.Brick, color = brick }
	Build.wall(m, Vector2.new(SHED.minX, SHED.minZ), Vector2.new(SHED.minX, SHED.maxZ), wall)
	Build.wall(m, Vector2.new(SHED.minX, SHED.maxZ), Vector2.new(SHED.maxX, SHED.maxZ), wall)
	Build.wall(m, Vector2.new(SHED.minX, SHED.minZ), Vector2.new(SHED.maxX, SHED.minZ), wall)
	local east = table.clone(wall)
	east.openings = { { at = SHED.doorZ - SHED.minZ, width = 4, bottom = 0, top = 8.6 } }
	Build.wall(m, Vector2.new(SHED.maxX, SHED.minZ), Vector2.new(SHED.maxX, SHED.maxZ), east)
	H.part(
		m,
		Vector3.new(15.2, 0.6, 13.2),
		CFrame.new(cx, gy + 10.25, cz),
		Color3.fromRGB(46, 44, 42),
		Enum.Material.Slate
	)
	local sign = H.part(
		m,
		Vector3.new(0.2, 1.1, 4.4),
		CFrame.new(SHED.maxX + 0.5, gy + 9.1, SHED.doorZ),
		Color3.fromRGB(60, 62, 58),
		Enum.Material.Metal
	)
	Build.label(
		sign,
		"MAINTENANCE",
		{ Face = Enum.NormalId.Right, Font = Enum.Font.GothamBold, TextColor3 = Color3.fromRGB(190, 186, 170) }
	)
	-- The door: hinged on its south edge, swings in.
	local door = Build.model("ShedDoor", m)
	local leaf = H.part(
		door,
		Vector3.new(0.3, 8.1, 3.9),
		CFrame.new(SHED.maxX, gy + 4.1, SHED.doorZ),
		Color3.fromRGB(70, 58, 44),
		Enum.Material.WoodPlanks,
		{
			Name = "Leaf",
		}
	)
	H.part(
		door,
		Vector3.new(0.5, 0.25, 0.25),
		CFrame.new(SHED.maxX + 0.3, gy + 4, SHED.doorZ + 1.4),
		Color3.fromRGB(150, 130, 70),
		Enum.Material.Metal,
		{
			CanCollide = false,
		}
	)
	door.PrimaryPart = leaf
	-- Shelves along the back wall with tins and bottles.
	local sx = SHED.minX + 6
	for _, x in { sx - 3, sx + 3 } do
		H.part(
			m,
			Vector3.new(0.3, 7, 1.4),
			CFrame.new(x, gy + 3.8, SHED.maxZ - 1.1),
			Color3.fromRGB(60, 60, 58),
			Enum.Material.Metal
		)
	end
	for _, y in { 1.6, 3.8, 6.0 } do
		H.part(
			m,
			Vector3.new(6.3, 0.2, 1.4),
			CFrame.new(sx, gy + y, SHED.maxZ - 1.1),
			Color3.fromRGB(70, 70, 66),
			Enum.Material.Metal
		)
		for k = 0, 3 do
			H.drum(
				m,
				CFrame.new(sx - 2.2 + k * 1.4, gy + y + 0.1, SHED.maxZ - 1.1),
				0.8 + (k % 2) * 0.4,
				0.6,
				Color3.fromRGB(110 - k * 12, 96, 70),
				Enum.Material.Metal,
				{
					CanCollide = false,
				}
			)
		end
	end
	-- Workbench with a toolbox, and the janitor's note.
	local bench = H.part(
		m,
		Vector3.new(6, 3, 2.2),
		CFrame.new(cx + 1, gy + 1.7, SHED.minZ + 1.6),
		Color3.fromRGB(70, 54, 38),
		Enum.Material.Wood
	)
	local tb = H.toolbox(m, bench.CFrame * CFrame.new(-1.6, 1.5, 0))
	H.container(tb, "Toolbox", "JanitorShed")
	H.note(m, bench.CFrame * CFrame.new(1.4, 1.54, 0) * CFrame.Angles(0, 0.3, 0), "janitor", true, "JanitorShed")
	-- The key board on the west wall.
	local board = H.part(
		m,
		Vector3.new(0.2, 2.4, 3.2),
		CFrame.new(SHED.minX + 0.5, gy + 5.4, cz),
		Color3.fromRGB(90, 72, 50),
		Enum.Material.Wood
	)
	Build.label(
		board,
		"KEYS",
		{ Face = Enum.NormalId.Right, Font = Enum.Font.GothamBold, TextColor3 = Color3.fromRGB(40, 30, 20) }
	)
	for k = 0, 3 do
		H.deco(
			m,
			Vector3.new(0.4, 0.08, 0.08),
			CFrame.new(SHED.minX + 0.75, gy + 4.9, cz - 1.1 + k * 0.75),
			Color3.fromRGB(140, 130, 100),
			Enum.Material.Metal
		)
	end
	H.container(board, "Key board", "JanitorShed", { time = 1, fixed = "keyboard" })
	-- Mop bucket and a dead bulb on a cord.
	H.drum(
		m,
		CFrame.new(cx - 2, gy + 0.3, SHED.minZ + 2.2),
		1.4,
		1.6,
		Color3.fromRGB(170, 140, 40),
		Enum.Material.Plastic
	)
	H.cyl(
		m,
		Vector3.new(cx - 2, gy + 1.2, SHED.minZ + 2.2),
		Vector3.new(cx - 2.4, gy + 6.5, SHED.minZ + 1.2),
		0.18,
		Color3.fromRGB(110, 90, 60)
	)
	H.cyl(
		m,
		Vector3.new(cx, gy + 10.0, cz),
		Vector3.new(cx, gy + 8.4, cz),
		0.06,
		Color3.fromRGB(20, 20, 20),
		Enum.Material.Fabric,
		{
			CanCollide = false,
		}
	)
	H.deco(
		m,
		Vector3.new(0.5, 0.5, 0.5),
		CFrame.new(cx, gy + 8.2, cz),
		Color3.fromRGB(70, 66, 56),
		Enum.Material.Glass,
		{
			Shape = Enum.PartType.Ball,
		}
	)
	return {
		Model = m,
		Door = door,
		Hinge = CFrame.new(SHED.maxX, gy, SHED.doorZ - 1.95),
		Center = Vector3.new(cx, gy, cz),
		-- A tool cabinet to hide in, in the north-east corner (behind the padlock too).
		Cabinet = (function()
			-- (Back to the north wall, doors facing into the shed.)
			local spot = Hides.cabinet(m, CFrame.new(SHED.maxX - 1.85, gy + 0.3, SHED.maxZ - 1.4))
			spot.Behind = "Shed"
			return spot
		end)(),
		-- On the floor in the corner by the door (the car route's jack: Night1.Car).
		JackSpot = CFrame.new(SHED.maxX - 1.7, gy + 0.3, SHED.minZ + 1.8) * CFrame.Angles(0, math.rad(84), 0),
	}
end

-- The district notice board by the gate. The pinned note says where the cutters might be.
local function noticeBoard(parent: Instance): BasePart
	local m = Build.model("NoticeBoard", parent)
	local x, z = -18, -151
	local gy = H.groundY(x, z)
	for _, dx in { -2.1, 2.1 } do
		H.part(
			m,
			Vector3.new(0.4, 7, 0.4),
			CFrame.new(x + dx, gy + 3, z),
			Color3.fromRGB(60, 46, 34),
			Enum.Material.Wood
		)
	end
	H.part(m, Vector3.new(4.8, 3.2, 0.25), CFrame.new(x, gy + 4.6, z), Color3.fromRGB(110, 86, 60), Enum.Material.Wood)
	H.part(
		m,
		Vector3.new(5.4, 0.25, 1.2),
		CFrame.new(x, gy + 6.6, z),
		Color3.fromRGB(46, 38, 30),
		Enum.Material.WoodPlanks
	)
	local head = H.part(m, Vector3.new(4.6, 0.5, 0.1), CFrame.new(x, gy + 6.0, z - 0.17), Color3.fromRGB(40, 40, 38))
	Build.label(
		head,
		"SCHOOL DISTRICT NOTICES",
		{ Face = Enum.NormalId.Front, Font = Enum.Font.GothamBold, TextColor3 = Color3.fromRGB(190, 180, 150) }
	)
	for i, off in { Vector2.new(-1.4, 0.3), Vector2.new(1.3, -0.5) } do
		H.deco(
			m,
			Vector3.new(1.1, 1.3, 0.05),
			CFrame.new(x + off.X, gy + 4.6 + off.Y, z - 0.15) * CFrame.Angles(0, 0, math.rad(i * 4 - 6)),
			Color3.fromRGB(170, 166, 140)
		)
	end
	return H.note(m, CFrame.new(x + 0.1, gy + 4.4, z - 0.17) * CFrame.Angles(0, 0, math.rad(3)), "gate", false, "Gate")
end

local function roadProps(parent: Instance, rng: Random)
	-- Dashed centre line.
	for x = -WORLD, WORLD, 16 do
		Build.part({
			Size = Vector3.new(7, 0.05, 0.5),
			CFrame = CFrame.new(x, ROAD_Y + 0.03, ROAD_Z),
			Color = Color3.fromRGB(150, 130, 50),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
	end
	-- Streetlights. Most of the road is dead, but a few sodium lamps still buzz and stutter (the
	-- client flickers anything tagged "BuzzLight"): one where the crash trail meets the road,
	-- then a string of them east to the one by the school gate, so "head for the lights" walks
	-- you straight into the school. Dead poles at either end.
	local LAMPS = {
		{ -300, false },
		{ -170, true },
		{ -120, true },
		{ -60, true },
		{ 40, true },
		{ 120, false },
		{ 200, false },
	}
	for _, lamp in LAMPS do
		local x, live = lamp[1], lamp[2]
		Build.part({
			Size = Vector3.new(0.6, 18, 0.6),
			CFrame = CFrame.new(x, 9, ROAD_Z + 15),
			Color = Color3.fromRGB(60, 60, 60),
			Material = Enum.Material.Metal,
			Parent = parent,
		})
		Build.part({
			Size = Vector3.new(0.5, 0.5, 5),
			CFrame = CFrame.new(x, 18, ROAD_Z + 12.5),
			Color = Color3.fromRGB(60, 60, 60),
			Material = Enum.Material.Metal,
			Parent = parent,
		})
		local head = Build.part({
			Name = "LampHead",
			Size = Vector3.new(1.4, 0.5, 2.4),
			CFrame = CFrame.new(x, 17.6, ROAD_Z + 10.6),
			Color = Color3.fromRGB(46, 46, 46),
			Material = Enum.Material.Metal,
			CastShadow = false,
			Parent = parent,
		})
		local lens = Build.part({
			Name = if live then "SodiumLamp" else "DeadLamp",
			Size = Vector3.new(1, 0.12, 1.9),
			CFrame = head.CFrame * CFrame.new(0, -0.3, 0),
			Color = if live then Color3.fromRGB(255, 160, 80) else Color3.fromRGB(70, 64, 54),
			Material = if live then Enum.Material.Neon else Enum.Material.Glass,
			CastShadow = false,
			CanCollide = false,
			Parent = parent,
		})
		if live then
			Build.new("SpotLight", {
				Face = Enum.NormalId.Bottom,
				Range = 44,
				Angle = 100,
				Brightness = 1.7,
				Color = Color3.fromRGB(255, 158, 84),
				Shadows = true,
				Parent = lens,
			})
			-- A faint glow hanging under the lamp (vertical, so the camera-facing card always
			-- reads as a cone; it fades out before the road).
			local a0 = Build.new("Attachment", { Name = "ConeTop", Parent = lens })
			local a1 = Build.new("Attachment", { Name = "ConeBottom", Parent = lens })
			a1.CFrame = CFrame.new(0, -15, 0)
			Build.new("Beam", {
				Name = "Cone",
				Attachment0 = a0,
				Attachment1 = a1,
				Width0 = 1.4,
				Width1 = 18,
				FaceCamera = true,
				Segments = 1,
				LightEmission = 1,
				LightInfluence = 0,
				Color = ColorSequence.new(Color3.fromRGB(255, 170, 95)),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.8),
					NumberSequenceKeypoint.new(0.55, 0.93),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Parent = lens,
			})
			CollectionService:AddTag(lens, "BuzzLight")
		end
	end

	-- A traffic signal on flashing amber (the power's out) where the crash trail meets the road:
	-- the first light you see climbing up from the wreck. One lens runs through the housing so
	-- it shows from the trail and from the road.
	do
		local sx, sz = -156, ROAD_Z - 12
		local metal = Color3.fromRGB(52, 54, 52)
		Build.part({
			Name = "SignalPole",
			Size = Vector3.new(0.7, 17, 0.7),
			CFrame = CFrame.new(sx, 8.5, sz),
			Color = metal,
			Material = Enum.Material.Metal,
			Parent = parent,
		})
		Build.part({
			Name = "SignalArm",
			Size = Vector3.new(0.4, 0.4, 9),
			CFrame = CFrame.new(sx, 16.4, sz + 4.3),
			Color = metal,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = parent,
		})
		local box = Build.part({
			Name = "SignalHead",
			Size = Vector3.new(1.3, 3.6, 1.1),
			CFrame = CFrame.new(sx, 14.4, sz + 8.4),
			Color = Color3.fromRGB(28, 30, 26),
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = parent,
		})
		local colors = {
			{ 1.1, Color3.fromRGB(90, 24, 20) }, -- red, dark
			{ 0, Color3.fromRGB(255, 170, 40) }, -- amber, flashing
			{ -1.1, Color3.fromRGB(24, 70, 40) }, -- green, dark
		}
		-- Two lens sets cross through the head: faces toward the trail (±Z) and along the road
		-- (±X; edge-on lenses read as two thin bars from the road). One amber carries the light;
		-- both blink together (same model, same phase in client Atmosphere).
		for set, turn in { CFrame.Angles(0, math.rad(90), 0), CFrame.new() } do
			local length = if set == 1 then 1.3 else 1.5
			for _, c in colors do
				local lit = c[1] == 0
				local lensPart = Build.part({
					Name = if lit then "SignalAmber" else "SignalLens",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(length, 0.8, 0.8),
					CFrame = box.CFrame * CFrame.new(0, c[1], 0) * turn,
					Color = c[2],
					Material = if lit then Enum.Material.Neon else Enum.Material.Glass,
					CanCollide = false,
					CastShadow = false,
					Parent = parent,
				})
				if lit then
					if set == 1 then
						Build.new("PointLight", {
							Color = Color3.fromRGB(255, 160, 50),
							Range = 18,
							Brightness = 1.3,
							Shadows = false,
							Parent = lensPart,
						})
					end
					CollectionService:AddTag(lensPart, "Blinker")
				end
			end
		end
	end
	-- Puddles on the road near the gate.
	for _, px in { -26, -9, 14, 31, 52 } do
		Nature.deco({
			Name = "Puddle",
			Size = Vector3.new(rng:NextNumber(4, 8), 0.05, rng:NextNumber(2.5, 5)),
			CFrame = CFrame.new(px, ROAD_Y + 0.03, ROAD_Z + rng:NextNumber(-8, 8))
				* CFrame.Angles(0, rng:NextNumber() * 3, 0),
			Color = Color3.fromRGB(14, 15, 18),
			Material = Enum.Material.Glass,
			Reflectance = 0.3,
			Parent = parent,
		})
	end
	-- Road closed barriers at both ends of the playable road.
	for _, x in { -WORLD + 10, WORLD - 10 } do
		for dz = -9, 9, 6 do
			Build.part({
				Size = Vector3.new(1, 3, 5.5),
				CFrame = CFrame.new(x, ROAD_Y + 1.2, ROAD_Z + dz),
				Color = Color3.fromRGB(180, 140, 30),
				Material = Enum.Material.Plastic,
				Parent = parent,
			})
		end
	end
end

-- The old primitive car: only used when the Creator Store wagon is missing (no repair route).
local function primitiveCar(m: Model, base: CFrame)
	local body = Color3.fromRGB(40, 50, 70)
	Build.part({
		Name = "CarBody",
		Size = Vector3.new(6.2, 2.4, 13),
		CFrame = base * CFrame.new(0, 2, 0),
		Color = body,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	Build.part({
		Size = Vector3.new(5.6, 2.2, 6.5),
		CFrame = base * CFrame.new(0, 4.3, 0.8),
		Color = body,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	Build.part({
		Size = Vector3.new(5.4, 1.8, 0.2),
		CFrame = base * CFrame.new(0, 4.3, -2.5),
		Color = Color3.fromRGB(30, 40, 50),
		Material = Enum.Material.Glass,
		Transparency = 0.4,
		Parent = m,
	})
	for _, wx in { -3.1, 3.1 } do
		for _, wz in { -4.2, 4.2 } do
			Build.part({
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1, 2.4, 2.4),
				CFrame = base * CFrame.new(wx, 1.2, wz),
				Color = Color3.fromRGB(20, 20, 20),
				Material = Enum.Material.Rubber,
				Parent = m,
			})
		end
	end
	local hood = Build.part({
		Name = "Hood",
		Size = Vector3.new(5.8, 0.3, 4),
		CFrame = base * CFrame.new(0, 3.5, -5.5) * CFrame.Angles(math.rad(-25), 0, 0),
		Color = body,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	Build.new(
		"Smoke",
		{ Opacity = 0.12, RiseVelocity = 2, Size = 3, Color = Color3.fromRGB(80, 80, 80), Parent = hood }
	)
	for _, hx in { -2.2, 2.2 } do
		local lamp = Build.part({
			Name = "Headlight",
			Size = Vector3.new(1.2, 0.6, 0.2),
			CFrame = base * CFrame.new(hx, 2.4, -6.55),
			Color = Color3.fromRGB(255, 250, 220),
			Material = Enum.Material.Neon,
			CastShadow = false,
			Parent = m,
		})
		Build.new("SpotLight", {
			Face = Enum.NormalId.Front,
			Range = 45,
			Angle = 50,
			Brightness = 2.2,
			Color = Color3.fromRGB(255, 245, 220),
			Shadows = true,
			Parent = lamp,
		})
		-- (No fake "beam" cards: a flat camera-facing ribbon read as a bright slab clipping into
		-- the grass from the side, and the player spawns inside it. The real cones light the
		-- road, and the scene-lit dust and ground fog show them in the air.)
	end
	for _, hx in { -2.6, 2.6 } do
		local tail = Build.part({
			Name = "Hazard",
			Size = Vector3.new(1, 0.5, 0.2),
			CFrame = base * CFrame.new(hx, 2.4, 6.55),
			Color = Color3.fromRGB(255, 120, 0),
			Material = Enum.Material.Neon,
			CastShadow = false,
			Parent = m,
		})
		Build.new("PointLight", { Color = Color3.fromRGB(255, 120, 0), Range = 12, Brightness = 1.1, Parent = tail })
		CollectionService:AddTag(tail, "Blinker")
	end
end

-- The family's station wagon (a Creator Store car, sanitized into assets/CreatorStore.rbxm:
-- anchored, no scripts or joints, pivot on the ground under the body centre, facing -Z). Night
-- 1's car route (Server.Nights.Night1.Car) repairs it and drives it away, so it's built as one
-- assembly here: everything welded to the invisible Root (the tyres on motors so the client can
-- spin them), and the Root stays anchored until it leaves.
local WAGON_WHEELS = {
	FL = Vector3.new(-3.14, 0, -6.49),
	FR = Vector3.new(3.18, 0, -6.49),
	RL = Vector3.new(-3.14, 0, 5.09),
	RR = Vector3.new(3.19, 0, 5.09),
}
local WAGON_HUBS = { FL = Vector3.new(-3.14, 1.3, -6.49) } -- (the rest share its height)
-- Headlight layers: { name, angle, range, brightness, shadows, dim fraction }.
-- (From the driver's seat the bonnet hides the road nearer than ~45 studs, so the mid cone
-- has to reach well past that.)
local HEAD_LAYERS = {
	{ "Near", 120, 22, 1.1, false, 0.3 },
	{ "Mid", 50, 75, 1.3, false, 0.2 },
	{ "Throw", 30, 110, 2.1, true, 0 },
}
local FLAT_DROP = 0.45 -- how much lower the corner with the flat tyre sits

-- The car standing on the terrain at (x, z) facing `yaw`, pitched and rolled to sit on all four
-- wheels (`drops` lowers a corner, e.g. { FL = 0.3 } for a flat).
local function wagonPose(x: number, z: number, yaw: number, drops: { [string]: number }?): CFrame
	local flat = CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0)
	local h: { [string]: number } = {}
	for name, off in WAGON_WHEELS do
		local p = flat:PointToWorldSpace(off)
		h[name] = (Nature.surfaceY(p.X, p.Z, 220) or (heightAt(p.X, p.Z) + 2)) - (drops and drops[name] or 0)
	end
	local front, rear = (h.FL + h.FR) / 2, (h.RL + h.RR) / 2
	local left, right = (h.FL + h.RL) / 2, (h.FR + h.RR) / 2
	local base = 11.58 -- wheelbase
	local pitch = math.atan2(front - rear, base)
	local roll = math.atan2(right - left, 6.32)
	-- Height under the pivot (z = 0), between the axles; sunk a hair into the dirt.
	local y = rear + (front - rear) * (5.09 / base) - 0.06
	return CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
end

local function wagon(parent: Instance, template: Model, base: CFrame): { [string]: any }
	local car = template:Clone()
	car.Name = "FamilyCar"
	car:SetAttribute("Vehicle", true) -- (sitting in it, only what's in it is in reach: Shared.Seated)
	car:PivotTo(base)
	local root = car.PrimaryPart :: BasePart
	-- A plain Seat for the driver: a VehicleSeat hands the player's controls and camera to the
	-- default vehicle scripts (the server drives this one; client/Car sends the throttle).
	local vs = car:FindFirstChild("DriveSeat")
	if vs and vs:IsA("VehicleSeat") then
		local seat = Instance.new("Seat")
		seat.Name = "DriveSeat"
		seat.Size = vs.Size
		seat.CFrame = vs.CFrame
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CanTouch = false
		seat.Disabled = true
		seat.Anchored = true
		seat.Parent = car
		vs:Destroy()
	end
	local function spot(name: string, offset: Vector3, size: Vector3?): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size or Vector3.new(1, 1, 1)
		p.CFrame = root.CFrame * CFrame.new(offset)
		p.Transparency = 1
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Anchored = true
		p.Parent = car
		return p
	end
	local spots = {
		Tyre = spot("TyreSpot", Vector3.new(-4.2, 1.3, -6.5)),
		Engine = spot("EngineSpot", Vector3.new(0, 4.1, -7.6)),
		DriverDoor = spot("DriverDoor", Vector3.new(-4.3, 3, -0.2)),
		PassengerDoor = spot("PassengerDoor", Vector3.new(4.3, 3, -0.2)),
		Smoke = spot("EngineSmoke", Vector3.new(0, 3.5, -8.2), Vector3.new(2, 0.2, 2)),
	}
	-- (Searched in place: the glovebox on the passenger side, the boot at the back.)
	local glovebox = spot("GloveboxSpot", Vector3.new(1.6, 3.2, -2.3), Vector3.new(1, 0.6, 1))
	local boot = spot("TrunkSpot", Vector3.new(0, 3.1, 9.6), Vector3.new(2, 0.6, 1))
	local smoke = Instance.new("Smoke")
	smoke.Opacity = 0.1
	smoke.RiseVelocity = 2
	smoke.Size = 2.5
	smoke.Color = Color3.fromRGB(86, 86, 86)
	smoke.Parent = spots.Smoke

	-- Lights: the template's are all off. Headlights (dim until the engine runs), tail lights,
	-- and the hazards: the front turn lenses + the rear lamps blink together (BlinkPhase).
	local body = car:FindFirstChild("Body")
	local function group(name: string): Instance?
		local g = body and body:FindFirstChild(name)
		return g and g:FindFirstChild("G1")
	end
	local heads, tails, hazards = {}, {}, {}
	for _, d in (group("Highlight") or car):GetDescendants() do
		if d:IsA("SpotLight") then
			-- Inside its lens mesh the light is shadowed out by the housing, so each beam comes
			-- from a bare part just ahead of the lens, aimed a touch down the road.
			local lens = d.Parent :: BasePart
			local beam = spot("HeadBeam", root.CFrame:PointToObjectSpace(lens.Position) + Vector3.new(0, 0, -0.6))
			beam.CFrame = beam.CFrame * CFrame.Angles(math.rad(-5), 0, 0)
			-- Layered like the flashlight (Roblox lights don't fade with distance, and shadowed
			-- lights barely touch the grass right in front of them): a wide shadowless pool on
			-- the road ahead, a mid cone, and a narrow shadowed throw down the trail.
			-- { angle, range, brightness, shadows } when it's running; the battery's dim glow
			-- before that keeps a fraction (Car.setLights reads the attributes).
			for _, layer in HEAD_LAYERS do
				local l = Instance.new("SpotLight")
				l.Name = layer[1]
				l.Face = Enum.NormalId.Front
				l.Angle = layer[2]
				l.Range = layer[3]
				l.Brightness = layer[4]
				l.Color = Color3.fromRGB(255, 232, 196)
				l.Shadows = layer[5]
				l.Enabled = false
				l:SetAttribute("OnRange", layer[3])
				l:SetAttribute("OnBrightness", layer[4])
				l:SetAttribute("DimBrightness", layer[4] * layer[6])
				l.Parent = beam
				table.insert(heads, l)
			end
			d:Destroy()
		end
	end
	-- Inside: a dome light over the front seats, and the gauges' glow once it's running.
	local dome = Instance.new("PointLight")
	dome.Color = Color3.fromRGB(255, 212, 160)
	dome.Range = 7
	dome.Brightness = 0.45
	dome.Shadows = false
	dome.Enabled = false
	dome.Parent = spot("DomeLight", Vector3.new(0, 5.1, 0.6), Vector3.new(0.4, 0.2, 0.4))
	-- (No dash glow: any light in front of the driver shows up as a blob on the windshield.)
	local dash = nil
	for _, d in (group("Headlight") or car):GetDescendants() do
		if d:IsA("SurfaceLight") then
			table.insert(tails, d)
		end
	end
	for _, side in { "Left", "Right" } do
		local g = group(side)
		for _, p in if g then g:GetChildren() else {} do
			if not p:IsA("BasePart") then
				continue
			end
			local front = string.sub(p.Name, 1, 4) == "turn"
			p.Color = if front then Color3.fromRGB(230, 96, 8) else Color3.fromRGB(190, 26, 16)
			for _, l in p:GetChildren() do
				if l:IsA("Light") then
					l:Destroy()
				end
			end
			-- A shadowless light glows through bodywork, so a point light here lit the footwells
			-- and the back seat from outside. A spot just past the lens, aimed out from the car's
			-- corner (and a little down onto the road), never faces into the cabin.
			local at = root.CFrame:PointToObjectSpace(p.Position)
			local aim = root.CFrame:VectorToWorldSpace(
				Vector3.new(if at.X < 0 then -0.75 else 0.75, -0.3, if front then -1 else 1).Unit
			)
			local glow = Instance.new("Attachment")
			glow.Name = "Glow"
			glow.Parent = p
			glow.WorldCFrame = CFrame.lookAt(p.Position + aim * 0.4, p.Position + aim * 1.4)
			local l = Instance.new("SpotLight")
			l.Face = Enum.NormalId.Front
			l.Angle = 130
			l.Color = if front then Color3.fromRGB(255, 140, 30) else Color3.fromRGB(255, 40, 20)
			l.Range = if front then 10 else 8
			l.Brightness = if front then 1.3 else 1
			l.Shadows = false
			l.Parent = glow
			p.Material = Enum.Material.Neon
			p:SetAttribute("BlinkPhase", 0)
			table.insert(hazards, p)
		end
	end

	-- One assembly: welds to the Root, the tyres on motors (axles along the car's X), rims and
	-- hubcaps welded to their tyre.
	local wheels = car:FindFirstChild("Wheels")
	local motors: { [string]: Motor6D } = {}
	local tyres: { [string]: BasePart } = {}
	for _, w in if wheels then wheels:GetChildren() else {} do
		local parts = w:FindFirstChild("Parts")
		local tire = parts and parts:FindFirstChild("tire") :: BasePart?
		if not (w:IsA("BasePart") and tire) then
			continue
		end
		local hub = root.CFrame * CFrame.new(root.CFrame:PointToObjectSpace(w.Position))
		local m = Instance.new("Motor6D")
		m.Name = "Spin"
		m.Part0 = root
		m.Part1 = tire
		m.C0 = root.CFrame:ToObjectSpace(hub)
		m.C1 = tire.CFrame:ToObjectSpace(hub)
		m.Parent = tire
		motors[w.Name] = m
		tyres[w.Name] = tire
		for _, p in parts:GetChildren() do
			if p:IsA("BasePart") and p ~= tire then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = tire
				weld.Part1 = p
				weld.Parent = p
			end
		end
	end
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") then
			if
				d ~= root
				and not d:FindFirstChildOfClass("Motor6D")
				and not d:FindFirstChildOfClass("WeldConstraint")
			then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = d
				weld.Parent = d
			end
			d.Anchored = d == root
			d.Massless = d ~= root
			d.CanTouch = false
		end
	end
	root.Anchored = true
	car.Parent = parent

	local seats = {}
	for _, name in { "DriveSeat", "Passenger3", "Passenger1", "Passenger2" } do
		local s = car:FindFirstChild(name)
		if s then
			table.insert(seats, s)
		end
	end
	local hull = car:FindFirstChild("Hull") :: BasePart?
	local cabin = car:FindFirstChild("Cabin") :: BasePart?
	return {
		Model = car,
		Root = root,
		Seats = seats, -- driver first, then front passenger, rear left, rear right
		Driver = car:FindFirstChild("DriveSeat"),
		Tyre = tyres.FL,
		TyreSize = tyres.FL and tyres.FL.Size,
		Motors = motors,
		Smoke = smoke,
		Headlights = heads,
		TailLights = tails,
		Hazards = hazards,
		Dome = dome,
		Dash = dash,
		Spots = spots,
		Colliders = { hull, cabin },
		Glovebox = glovebox,
		Boot = boot,
		Hub = WAGON_HUBS.FL,
		FlatDrop = FLAT_DROP,
		Wheels = WAGON_WHEELS,
		pose = wagonPose,
	}
end

local function crashSite(parent: Instance): ({ CFrame }, CFrame, { [string]: any }?)
	local m = Build.model("CrashedCar", parent)
	local yaw = math.rad(-20)
	local at = CRASH + Vector3.new(6, 0, 10)
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local cars = store and store:FindFirstChild("Cars")
	local template = cars and cars:FindFirstChild("FamilyCar") :: Model?
	if template and not template.PrimaryPart then
		-- (Rojo's live sync can drop the reference; the part's named.)
		template.PrimaryPart = template:FindFirstChild("Root") :: BasePart?
	end
	local base: CFrame
	local car: { [string]: any }? = nil
	local reach = -10 -- where the tree stands, off the front bumper
	if template and template.PrimaryPart then
		base = wagonPose(at.X, at.Z, yaw, { FL = FLAT_DROP })
		car = wagon(m, template, base)
		reach = -11.9
	else
		warn("[Woods] ServerStorage.CreatorStore.Cars.FamilyCar is missing: primitive car, no car route")
		base = CFrame.new(at.X, H.groundY(at.X, at.Z) - 0.15, at.Z)
			* CFrame.Angles(0, yaw, 0)
			* CFrame.Angles(math.rad(-4), 0, math.rad(3))
		primitiveCar(m, base)
	end
	-- The tree it hit.
	local treeAt = ground((base * CFrame.new(0, 0, reach)).Position, 0.4)
	Nature.deadTree(parent, treeAt, Random.new(3), 1.1)
	-- Search spots: the glovebox (front passenger side) and the boot (the spare's in there).
	local glovebox, boot = car and car.Glovebox, car and car.Boot
	if not (glovebox and boot) then
		local function spot(name: string, cf: CFrame): BasePart
			return Build.part({
				Name = name,
				Size = Vector3.new(1, 0.6, 1),
				CFrame = base * cf,
				Transparency = 1,
				CanCollide = false,
				CastShadow = false,
				Parent = m,
			})
		end
		glovebox = spot("GloveboxSpot", CFrame.new(1.6, 3.1, -2.2))
		boot = spot("TrunkSpot", CFrame.new(0, 2.6, 5.6))
	end
	H.container(glovebox, "Glovebox", "Crash", { time = 1, fixed = "glovebox" })
	H.container(boot, "Trunk", "Crash", { time = 1.4, fixed = "boot" })
	-- Spawns: on the trail side of the car, clear of its body and the tree, a few studs apart.
	local candidates = {}
	for _, r in { 10, 13, 16 } do
		for i = 0, 23 do
			local a = i / 24 * math.pi * 2
			local p = base.Position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local lp = base:PointToObjectSpace(p)
			local inCar = math.abs(lp.X) < 5.6 and math.abs(lp.Z) < 11.8
			local tree = Vector3.new(p.X - treeAt.X, 0, p.Z - treeAt.Z).Magnitude < 4.5
			if not inCar and not tree then
				table.insert(candidates, p)
			end
		end
	end
	local look = Vector3.new(-185, 0, -250)
	table.sort(candidates, function(a, b)
		return (a - look).Magnitude < (b - look).Magnitude
	end)
	local spawns = {}
	for _, p in candidates do
		local ok = true
		for _, s in spawns do
			if Vector3.new(s.Position.X - p.X, 0, s.Position.Z - p.Z).Magnitude < 3.6 then
				ok = false
				break
			end
		end
		if ok then
			local y = H.groundY(p.X, p.Z) + 3
			table.insert(spawns, CFrame.lookAt(Vector3.new(p.X, y, p.Z), Vector3.new(look.X, y, look.Z)))
			if #spawns >= 8 then
				break
			end
		end
	end
	return spawns, base, car
end

-- Coarse spatial hash so trunks keep a minimum spacing.
local function spacingGrid(cell: number)
	local cells: { [number]: { Vector3 } } = {}
	local function key(ix: number, iz: number): number
		return (ix + 1000) * 4096 + (iz + 1000)
	end
	local grid = {}
	function grid.free(p: Vector3, minDist: number): boolean
		local ix, iz = math.floor(p.X / cell), math.floor(p.Z / cell)
		for dx = -1, 1 do
			for dz = -1, 1 do
				local list = cells[key(ix + dx, iz + dz)]
				if list then
					for _, q in list do
						local ddx, ddz = q.X - p.X, q.Z - p.Z
						if ddx * ddx + ddz * ddz < minDist * minDist then
							return false
						end
					end
				end
			end
		end
		return true
	end
	function grid.add(p: Vector3)
		local k = key(math.floor(p.X / cell), math.floor(p.Z / cell))
		local list = cells[k]
		if not list then
			list = {}
			cells[k] = list
		end
		table.insert(list, p)
	end
	return grid
end

local function inWorld(p: Vector3, pad: number): boolean
	return math.abs(p.X) < WORLD - pad and math.abs(p.Z) < WORLD - pad
end

-- Past the old edge the forest thins a little (keeps the part count sane on a bigger map).
local function density(p: Vector3): number
	if math.abs(p.X) < INNER and math.abs(p.Z) < INNER then
		return 1
	end
	return 0.62
end

local function randomPoint(rng: Random, pad: number): Vector3
	return Vector3.new(rng:NextNumber(-WORLD + pad, WORLD - pad), 0, rng:NextNumber(-WORLD + pad, WORLD - pad))
end

-- Hiding places along the trails, the road and round the yard (Map/Hides) -------------------------
-- Wherever a trail (or the road by the school) is more than HIDE_REACH from somewhere to hide,
-- one goes in beside it, facing the trail: so a chase anywhere in the woods can be broken off
-- within a short sprint. Deterministic (same spots every build); vegetation in the way goes.

local HIDE_REACH = 46
local WOODS_KINDS =
	{ "thicket", "hollowLog", "treeHollow", "thicket", "leanTo", "hollowLog", "deerBlind", "thicket", "treeHollow" }

-- The school's grounds: the yard and everything within SCHOOL_GROUNDS of its wall (the wall's
-- outside, the gate, the road in front). Only what belongs by a school hides you there: rubble, a
-- dumpster, a thicket where bushes grow anyway. The placer holds every hide to that (its
-- `builtUp`, Hides.SETTING); the far woods keep their logs, hollow trees, lean-tos and blinds.
local SCHOOL_GROUNDS = 60

local function fromYard(p: Vector3): number
	local dx = math.max(YARD.minX - p.X, 0, p.X - YARD.maxX)
	local dz = math.max(YARD.minZ - p.Z, 0, p.Z - YARD.maxZ)
	return math.sqrt(dx * dx + dz * dz)
end

local function schoolGrounds(p: Vector3): boolean
	return fromYard(p) < SCHOOL_GROUNDS
end

-- Beside the school gate, on the verge: a heap of rubble to dive under (the first spot that fits;
-- the gate's swing and the walk out to the road stay clear).
local GATE_RUBBLE = { { 26, -151.5 }, { -32, -151.5 }, { 30, -153 }, { -38, -153 } }

-- The hides you bolt yourself into (Hides.portaPotty, Hides.shed: a creature after you tries the
-- door, then goes), where people have been out here. Each goes in as near its mark as fits:
-- somewhere `r` (min, max) round `at`, its door toward `face` (default: `at`, i.e. facing in).
-- None within LOCK_WALL of the yard: the teacher drags you out of a hide he watched you get into,
-- and out here he's long since stopped chasing (he keeps to the yard and a few studs past it).
-- Nor inside a landmark's clearing (only round its edge). Night 1's camps put a porta-potty
-- in each as well (Map/Camps).
local LOCK_WALL = 26
local LOCKABLES = {
	{ kind = "portaPotty", name = "bus yard", at = { 320, 80 }, r = { 40, 56 } },
	{ kind = "portaPotty", name = "east trailhead", at = { 214, -206 }, r = { 2, 16 }, face = { 202, -192 } },
	{ kind = "portaPotty", name = "roadside", at = { -96, -200 }, r = { 2, 14 }, face = { -96, -175 } },
	{ kind = "portaPotty", name = "west wall", at = { -206, 20 }, r = { 2, 14 }, face = { -185, 20 } },
	{ kind = "shed", name = "graveyard", at = { -60, 290 }, r = { 36, 56 } },
	{ kind = "shed", name = "cabin", at = { 520, -420 }, r = { 34, 54 } },
	{ kind = "shed", name = "well", at = { -280, 230 }, r = { 26, 44 } },
	{ kind = "shed", name = "bridge trail", at = { -298, 405 }, r = { 4, 22 }, face = { -321, 406 } },
}

local function nearestLandmark(p: Vector3): (string?, number)
	local best, bd = nil, math.huge
	for name, lm in LANDMARKS do
		local d = Vector2.new(p.X - lm[1], p.Z - lm[2]).Magnitude
		if d < bd then
			best, bd = name, d
		end
	end
	return best, bd
end

local function woodsKinds(n: number, at: Vector3): { string }
	local school = fromYard(at)
	if school < SCHOOL_GROUNDS then
		if math.abs(at.Z - ROAD_Z) < 30 then
			-- The road past the school: a dumped load of rubble, or a dumpster on the verge.
			return if n % 2 == 0 then { "dumpster", "rubble", "thicket" } else { "rubble", "dumpster", "thicket" }
		end
		return { "thicket", "rubble" } -- (round the wall's outside: a thicket only among bushes)
	end
	local kind = WOODS_KINDS[(n - 1) % #WOODS_KINDS + 1]
	local lm, d = nearestLandmark(at)
	if d < 90 and (lm == "Blind" or lm == "Tower") then
		kind = "deerBlind" -- (hunters' country)
	elseif d < 90 and (lm == "Campsite" or lm == "Playground") and kind ~= "thicket" then
		kind = "leanTo"
	elseif biomeAt(at) == "dead" and (kind == "thicket" or kind == "leanTo") then
		kind = if n % 2 == 0 then "treeHollow" else "hollowLog"
	end
	local kinds = if kind == "thicket" then { "thicket", "hollowLog" } else { kind, "thicket" }
	if school < SCHOOL_GROUNDS + 25 then
		-- (The spot, off to the side of the path, may still fall inside the grounds, where a log
		-- is refused: then rubble.)
		table.insert(kinds, "rubble")
	end
	return kinds
end

local function trailHides(model: Model, folder: Instance, spots: { any }, found, extraKeep: { Vector3 })
	local keep = {}
	for _, s in found.Spots or {} do
		local p = if typeof(s) == "CFrame" then s.Position elseif typeof(s) == "Vector3" then s else nil
		if p then
			table.insert(keep, { p = p, r = 5 })
		end
	end
	for _, c in found.Containers or {} do
		table.insert(keep, { p = c.part.Position, r = 3 })
	end
	for _, n in found.Notes or {} do
		table.insert(keep, { p = n.part.Position, r = 3 })
	end
	if found.Hatch then
		table.insert(keep, { p = found.Hatch.part.Position, r = 5 })
	end
	for _, p in extraKeep do
		table.insert(keep, { p = p, r = 4 })
	end
	local have = { CRASH } -- (the car's back seat: Night1.Car)
	for _, s in spots do
		table.insert(have, s.Inside.Position)
	end
	local lines = {}
	for i, t in TRAILS do
		table.insert(lines, { points = { t[1], t[2] }, half = 3.4, tag = "trail " .. i })
	end
	-- The road where it passes the school and the trailheads (beyond, nobody walks it).
	table.insert(
		lines,
		{ points = { Vector3.new(-340, 0, ROAD_Z), Vector3.new(340, 0, ROAD_Z) }, half = 9, tag = "road" }
	)
	local avoid = table.clone(lines)
	table.insert(avoid, {
		points = { Vector3.new(-WORLD, 0, ROAD_Z), Vector3.new(WORLD, 0, ROAD_Z) },
		half = 9,
		cover = false,
	})
	local placingLock = false -- (the lockables: kept off the teacher's ground and out of clearings)
	local function allowed(p: Vector3, r: number, line): boolean
		if not inWorld(p, 20 + r) then
			return false
		end
		if placingLock then
			if fromYard(p) < LOCK_WALL + r then
				return false
			end
			for _, lm in LANDMARKS do
				if Vector2.new(p.X - lm[1], p.Z - lm[2]).Magnitude < lm[4] + 2 then
					return false
				end
			end
		end
		if
			p.X > YARD.minX - 6 - r
			and p.X < YARD.maxX + 6 + r
			and p.Z > YARD.minZ - 6 - r
			and p.Z < YARD.maxZ + 6 + r
		then
			return false
		end
		local fromRoad = math.abs(p.Z - ROAD_Z)
		if fromRoad < (if line and line.tag == "road" then 11 else 16 + r) then
			return false
		end
		-- The gate's swing (its leaves open outward, 10 long) and the walk from it to the road.
		if math.abs(p.X) < 14 + r and p.Z > ROAD_Z and p.Z < YARD.minZ + 1 then
			return false
		end
		if Vector3.new(p.X - CRASH.X, 0, p.Z - CRASH.Z).Magnitude < 26 + r then
			return false
		end
		for _, t in DRIVE do
			if distToSegment(p, t[1], t[2]) < 9 + r then
				return false
			end
		end
		if creekDist(p) < 9 + r then
			return false
		end
		for _, lm in LANDMARKS do
			if Vector2.new(p.X - lm[1], p.Z - lm[2]).Magnitude < lm[4] * 0.5 then
				return false
			end
		end
		return true
	end
	local clear = {}
	for _, name in { "Trees", "Bushes", "Rocks", "ForestFloor", "CrashCover" } do
		local f = model:FindFirstChild(name)
		if f then
			table.insert(clear, f)
		end
	end
	local placer = Hides.placer({
		parent = folder,
		ground = function(x: number, z: number): number?
			return Nature.surfaceY(x, z, 200)
		end,
		allowed = allowed,
		builtUp = schoolGrounds,
		paths = avoid,
		clear = clear,
		clearR = { Trees = 1.5, Bushes = 4, CrashCover = 4, Rocks = 2.5, ForestFloor = 2.5 },
		clearSolid = { Trees = true },
		keep = keep,
		have = have,
		gap = 24,
	})
	local why = "nothing fits"
	for _, xz in GATE_RUBBLE do
		local c = Vector3.new(xz[1], 0, xz[2])
		local spot, reason = placer.try("rubble", c, Vector3.new(0, 0, -1)) -- (facing the road)
		if spot then
			why = ""
			break
		end
		why = reason
	end
	if why ~= "" then
		table.insert(placer.skipped, "rubble by the gate: " .. why)
	end
	-- The lockables first (the trail cover below counts them, and fills in round them).
	local lockable = {}
	placingLock = true
	for _, want in LOCKABLES do
		local c = Vector3.new(want.at[1], 0, want.at[2])
		local face = if want.face then Vector3.new(want.face[1], 0, want.face[2]) else c
		local spot, reason = placer.near({ want.kind }, c, want.r[1], want.r[2], face)
		if spot then
			table.insert(lockable, { kind = want.kind, name = want.name, spot = spot })
		else
			table.insert(placer.skipped, want.kind .. " (" .. want.name .. "): " .. reason)
		end
	end
	placingLock = false
	placer.cover(lines, HIDE_REACH, woodsKinds)
	for _, s in placer.spots do
		table.insert(spots, s)
	end
	local worst, at, over, n = placer.worst(lines, HIDE_REACH)
	return {
		placed = #placer.spots,
		kinds = placer.kinds,
		floors = placer.floors,
		skipped = placer.skipped,
		worst = worst,
		worstAt = at,
		over = over,
		samples = n,
		lockable = lockable, -- { kind, name, spot }
	}
end

-- The yard between the wall and the school: the dumpster by the east wall, and overgrown hedges
-- in the corners, or (where no hedge or brush grows near) a heap of the wall's fallen brick (the
-- shed's cabinet is behind its padlock). The yard is all school grounds: `builtUp`.
local YARD_HIDES = {
	{ kinds = { "dumpster" }, at = { { 150, -40 }, { 150, -30 }, { 150, -52 }, { 148, -64 } }, face = { 130, nil } },
	{
		kinds = { "thicket", "rubble" },
		at = { { -140, 100 }, { -118, 104 }, { -152, 84 }, { -96, 104 } },
		face = { nil, 80 },
	},
	{
		kinds = { "thicket", "rubble" },
		at = { { 140, 100 }, { 118, 104 }, { 152, 84 }, { 96, 104 } },
		face = { nil, 80 },
	},
	{
		kinds = { "thicket", "rubble" },
		at = { { -112, -126 }, { -140, -116 }, { -84, -128 }, { -150, -96 } },
		face = { nil, -100 },
	},
	{
		kinds = { "thicket", "rubble" },
		at = { { 112, -126 }, { 140, -116 }, { 84, -128 }, { 152, -92 } },
		face = { nil, -100 },
	},
	{ kinds = { "thicket", "rubble" }, at = { { -152, 44 }, { -152, 62 }, { -150, 26 } }, face = { -135, nil } },
	{ kinds = { "thicket", "rubble" }, at = { { 152, 22 }, { 152, 8 }, { 150, 40 } }, face = { 135, nil } },
}

local function yardHides(model: Model, yard: Instance, folder: Instance, spots: { any }, keepAt: { Vector3 })
	local keep = {}
	for _, p in keepAt do
		table.insert(keep, { p = p, r = 5 })
	end
	local have = {}
	for _, s in spots do
		table.insert(have, s.Inside.Position)
	end
	local clear = {}
	for _, name in { "Hedges", "Drift" } do
		local f = yard:FindFirstChild(name)
		if f then
			table.insert(clear, f)
		end
	end
	local placer = Hides.placer({
		parent = folder,
		ground = function(x: number, z: number): number?
			return Nature.surfaceY(x, z, 200)
		end,
		allowed = function(p: Vector3, r: number): boolean
			if
				p.X < YARD.minX + 4 + r
				or p.X > YARD.maxX - 4 - r
				or p.Z < YARD.minZ + 4 + r
				or p.Z > YARD.maxZ - 4 - r
			then
				return false
			end
			if math.abs(p.X) < 120 + 3 + r and math.abs(p.Z) < 72 + 3 + r then
				return false -- (the school)
			end
			return not (math.abs(p.X) < 8 + r and p.Z < -72) -- (the path up to the front doors)
		end,
		builtUp = function(_p: Vector3): boolean
			return true -- (all of the yard is school grounds)
		end,
		clear = clear,
		clearR = { Hedges = 4, Drift = 2.5 },
		keep = keep,
		have = have,
		gap = 16,
		scan = { model },
	})
	local made = 0
	for _, want in YARD_HIDES do
		local done = false
		for _, kind in want.kinds do
			for _, xz in want.at do
				local c = Vector3.new(xz[1], 0, xz[2])
				local face = Vector3.new(want.face[1] or xz[1], 0, want.face[2] or xz[2])
				if placer.try(kind, c, face - c) then
					made += 1
					done = true
					break
				end
			end
			if done then
				break
			end
		end
	end
	for _, s in placer.spots do
		table.insert(spots, s)
	end
	return made, placer.floors
end

function Woods.build(parent: Instance, seed: number?)
	local rng = Random.new(seed or 2024)
	local model = Build.model("Woods", parent)
	terrain()
	-- Raycasts only see fresh terrain writes a frame or two later (until then they hit
	-- whatever terrain the place was saved with), and everything below sits on raycasts.
	for _ = 1, 3 do
		task.wait()
	end

	-- Trees grow in loose groves (denser silhouettes) plus a scatter between them.
	local trees = Build.folder("Trees", model)
	local grid = spacingGrid(10)
	local placed = 0
	local attempts = 0
	local TREES = 1700
	local function plant(p: Vector3): boolean
		if not inWorld(p, 5) or blocked(p, 4) or not grid.free(p, 6) then
			return false
		end
		if rng:NextNumber() > density(p) then
			return false
		end
		grid.add(p)
		Nature.forestTree(trees, ground(p, 0.4), rng, biomeAt(p))
		placed += 1
		return true
	end
	while placed < TREES and attempts < 40000 do
		attempts += 1
		local c = randomPoint(rng, 5)
		if rng:NextNumber() < 0.65 then
			local n = rng:NextInteger(3, 7)
			local spread = rng:NextNumber(12, 26)
			for _ = 1, n do
				if placed >= TREES then
					break
				end
				plant(c + Vector3.new(rng:NextNumber(-spread, spread), 0, rng:NextNumber(-spread, spread)))
			end
		else
			plant(c)
		end
	end
	-- Dead trees leaning out over the ravine lip.
	for _ = 1, 16 do
		local p = Vector3.new(rng:NextNumber(-WORLD + 20, WORLD - 20), 0, -WORLD - rng:NextNumber(4, 12))
		Nature.deadTree(trees, ground(p, 0.4), rng, 1.1)
	end
	local bushes = Build.folder("Bushes", model)
	local bushCount = 0
	attempts = 0
	while bushCount < 130 and attempts < 5000 do
		attempts += 1
		local p = randomPoint(rng, 5)
		if not blocked(p, 0) then
			Nature.bush(bushes, ground(p, 0.2), rng)
			bushCount += 1
		end
	end
	-- Extra bushes right beside trails: handy places to duck into.
	for _, t in TRAILS do
		for _ = 1, 3 do
			local along = t[1]:Lerp(t[2], rng:NextNumber())
			local side = Vector3.new(-(t[2].Z - t[1].Z), 0, t[2].X - t[1].X).Unit
				* (if rng:NextNumber() < 0.5 then 9 else -9)
			local p = along + side
			if creekDist(p) > 10 and not blocked(p, -3) then
				Nature.bush(bushes, ground(p, 0.2), rng)
			end
		end
	end
	local rocks = Build.folder("Rocks", model)
	for _ = 1, 110 do
		local p = randomPoint(rng, 0)
		if not blocked(p, 0) then
			Nature.rock(rocks, ground(p, 0.6), rng)
		end
	end
	for _ = 1, 46 do
		local p = randomPoint(rng, 10)
		if not blocked(p, 6) and grid.free(p, 6) then
			Nature.rockCluster(rocks, ground(p, 1), rng)
		end
	end

	-- Forest floor: brush, stumps and fallen logs (kept off the trails and landmarks).
	local floor = Build.folder("ForestFloor", model)
	for _ = 1, 380 do
		local p = randomPoint(rng, 4)
		if not blocked(p, 1) then
			Nature.undergrowth(floor, ground(p, 0.5), rng)
		end
	end
	for _ = 1, 100 do
		local p = randomPoint(rng, 6)
		if not blocked(p, 3) and grid.free(p, 4) then
			Nature.stump(floor, ground(p, 0.3), rng)
		end
	end
	local logs = 0
	attempts = 0
	while logs < 75 and attempts < 1200 do
		attempts += 1
		local p = randomPoint(rng, 40)
		if not blocked(p, 4) and heightAt(p.X, p.Z) < 1 then
			local m = Nature.fallenLog(floor, ground(p, 0.2), rng)
			-- Keep the whole length on flat ground and clear of trails, paths and landmarks.
			-- (A mesh log's box Collider lies along its length on X, like the primitive's Log.)
			local log = (m:FindFirstChild("Collider") or m:FindFirstChild("Log")) :: BasePart?
			local ok = log ~= nil
			if log then
				for _, f in { -0.5, 0, 0.5 } do
					local q = log.Position + log.CFrame.RightVector * (log.Size.X * f)
					if blocked(q, 4) or heightAt(q.X, q.Z) > 1 then
						ok = false
					end
				end
			end
			if ok then
				logs += 1
			else
				m:Destroy()
			end
		end
	end

	-- Far treeline past the edges, so the forest never simply ends: a dense near wall of full
	-- silhouettes, then big single cards out to the horizon. South of the ravine they stand on
	-- its far side; east they stand on the cliffs.
	local backdrop = Build.folder("Treeline", model)
	local function ring(count: number, inner: number, outer: number, scale: number, far: boolean)
		local n = 0
		local tries = 0
		while n < count and tries < count * 3 do
			tries += 1
			local side = tries % 4
			local o0 = if side == 3 then math.max(inner, 72) else inner
			local out = WORLD + rng:NextNumber(o0, math.max(outer, o0 + 20))
			local along = rng:NextNumber(-out, out)
			local p = if side == 0
				then Vector3.new(out, 0, along)
				elseif side == 1 then Vector3.new(-out, 0, along)
				elseif side == 2 then Vector3.new(along, 0, out)
				else Vector3.new(along, 0, -out)
			if math.abs(p.Z - ROAD_Z) > 22 and creekDist(p) > 12 and not (p.Z < -WORLD + 4 and p.Z > -WORLD - 72) then
				local y = Nature.surfaceY(p.X, p.Z, 220)
				if y and y > -8 then
					Nature.silhouette(backdrop, Vector3.new(p.X, y - 0.5, p.Z), rng, scale, far)
					n += 1
				end
			end
		end
	end
	ring(720, 4, 70, 1.15, false)
	ring(460, 70, 250, 1.9, true)

	local yard = Build.folder("Yard", model)
	Landmarks.reset()
	yardWall(yard)
	local gate = buildGate(yard)
	yardProps(yard, rng)
	local shed = janitorShed(yard)
	local board = noticeBoard(yard)
	roadProps(Build.folder("Road", model), rng)
	local spawns, carBase, car = crashSite(model)

	local landmarks = Build.folder("Landmarks", model)
	local bases: { [string]: CFrame } = { Crash = carBase }
	local names = {}
	for name in LANDMARKS do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local lm = LANDMARKS[name]
		bases[name] = Landmarks.build(landmarks, name, lm[1], lm[2], lm[3], rng)
	end
	local found = Landmarks.result()

	-- Somewhere to hide out here (the school has its lockers): the shed's cabinet, an outhouse
	-- at the campsite and one by the playground, and cover round the crash where the car's
	-- fixed (the car's back seat is one more: Night1.Car).
	local hideSpots = { shed.Cabinet }
	local hides = Build.folder("Hides", model)
	for _, spot in { { "Campsite", -15, -12 }, { "Playground", 25, 21 } } do
		local base = bases[spot[1]]
		if base then
			local p = (base * CFrame.new(spot[2], 0, spot[3])).Position
			local at = Vector3.new(p.X, H.groundY(p.X, p.Z) - 0.1, p.Z)
			local centre = Vector3.new(base.Position.X, at.Y, base.Position.Z)
			table.insert(hideSpots, Hides.outhouse(hides, CFrame.lookAt(at, centre)))
		end
	end
	do
		local cover = Build.folder("CrashCover", model)
		local crng = Random.new(41)
		local carAt = carBase.Position
		local covered = 0
		for _ = 1, 80 do
			if covered >= 8 then
				break
			end
			local a = crng:NextNumber() * math.pi * 2
			local r = crng:NextNumber(17, 30)
			local p = carAt + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local onRoute = false
			for _, t in DRIVE do
				if distToSegment(p, t[1], t[2]) < 10 then
					onRoute = true
					break
				end
			end
			if not onRoute then
				Nature.bush(cover, ground(p, 0.2), crng)
				covered += 1
			end
		end
	end

	-- And a hiding place within a short sprint of every trail, the road by the school and the
	-- yard (Map/Hides): thickets, hollow logs and trees, lean-tos, hunting blinds out in the
	-- woods; rubble, dumpsters and thickets among bushes on the school's grounds.
	local patrol = {
		Vector3.new(-80, 3, -110),
		Vector3.new(80, 3, -110),
		Vector3.new(-145, 3, -60),
		Vector3.new(145, 3, -60),
		Vector3.new(-145, 3, 60),
		Vector3.new(145, 3, 60),
		Vector3.new(0, 3, 98),
		Vector3.new(-100, 3, 98),
		Vector3.new(100, 3, 98),
		Vector3.new(0, 3, -118),
	}
	local yardKeep = table.clone(patrol)
	table.insert(yardKeep, board.Position)
	table.insert(yardKeep, gate.Position)
	local yardMade = yardHides(model, yard, hides, hideSpots, yardKeep)
	local spawnAt = {}
	for _, s in spawns do
		table.insert(spawnAt, s.Position)
	end
	local report = trailHides(model, hides, hideSpots, found, spawnAt)
	local zones = {}
	local onGrounds: { [string]: number } = {} -- kind -> how many on the school's grounds
	for _, s in hideSpots do
		local m = s.Model :: Model
		local cf, size = m:GetBoundingBox()
		table.insert(zones, { p = cf.Position, r = math.max(size.X, size.Z) / 2 + 1, exit = s.Exit.Position })
		local kind = m:GetAttribute("HideKind")
		if typeof(kind) == "string" and schoolGrounds(cf.Position) then
			onGrounds[kind] = (onGrounds[kind] or 0) + 1
		end
	end
	local tally = {}
	for kind, k in onGrounds do
		table.insert(tally, string.format("%d %s", k, kind))
	end
	table.sort(tally)
	-- The lockables (Camps adds its porta-potties to this list).
	local lockSpots = {}
	local potties, sheds, where = 0, 0, {}
	for _, l in report.lockable do
		table.insert(lockSpots, l.spot)
		if l.kind == "shed" then
			sheds += 1
		else
			potties += 1
		end
		local at = l.spot.Inside.Position
		table.insert(where, string.format("%s %s (%.0f, %.0f)", l.kind, l.name, at.X, at.Z))
	end
	print(
		string.format(
			"[Woods] %d hiding places outside: %d along the trails and road, %d in the yard; farthest a trail gets from one: %.0f studs (%d of %d points past %d); on the school's grounds: %s; lockable: %d porta-potties, %d sheds%s",
			#hideSpots,
			report.placed,
			yardMade,
			report.worst,
			report.over,
			report.samples,
			HIDE_REACH,
			if #tally > 0 then table.concat(tally, ", ") else "none",
			potties,
			sheds,
			if #report.skipped > 0 then "; no room: " .. table.concat(report.skipped, " · ") else ""
		)
	)
	print("[Woods] lockable hides: " .. (if #where > 0 then table.concat(where, " · ") else "none"))

	local bounds = Build.folder("Bounds", model)
	invisibleWall(bounds, CFrame.new(WORLD, 50, 0), Vector3.new(2, 160, WORLD * 2))
	invisibleWall(bounds, CFrame.new(-WORLD, 50, 0), Vector3.new(2, 160, WORLD * 2))
	invisibleWall(bounds, CFrame.new(0, 50, WORLD), Vector3.new(WORLD * 2, 160, 2))
	invisibleWall(bounds, CFrame.new(0, 50, -WORLD), Vector3.new(WORLD * 2, 160, 2))
	-- Nobody over the yard wall or the gate (off a log, a crate, a friend's head): an unseen wall
	-- rises off the top of it all the way round, from just under the top of the brick (and of the
	-- gate's bars) up out of reach. The open gate is still the way in, under it.
	do
		local lo, hi = 8.5, 40
		local cy, h = (lo + hi) / 2, hi - lo
		local minX, maxX, minZ, maxZ = YARD.minX, YARD.maxX, YARD.minZ, YARD.maxZ
		local w, d = maxX - minX + 4, maxZ - minZ + 4
		invisibleWall(bounds, CFrame.new((minX + maxX) / 2, cy, minZ), Vector3.new(w, h, 3))
		invisibleWall(bounds, CFrame.new((minX + maxX) / 2, cy, maxZ), Vector3.new(w, h, 3))
		invisibleWall(bounds, CFrame.new(minX, cy, (minZ + maxZ) / 2), Vector3.new(3, h, d))
		invisibleWall(bounds, CFrame.new(maxX, cy, (minZ + maxZ) / 2), Vector3.new(3, h, d))
	end

	return {
		Model = model,
		Spawns = spawns,
		Gate = gate,
		RoadZ = ROAD_Z,
		RescueStop = Vector3.new(0, ROAD_Y - 2, ROAD_Z),
		World = WORLD,
		Trails = TRAILS,
		Creek = CREEK,
		Landmarks = bases,
		LandmarkInfo = LANDMARKS,
		Containers = found.Containers,
		Notes = found.Notes,
		Spots = found.Spots,
		Hatch = found.Hatch,
		JanitorShed = shed,
		Car = car, -- the wagon (nil without the Creator Store template): see Server.Nights.Night1.Car
		HideSpots = hideSpots, -- (Main registers them with Survivors, like the school's lockers)
		HideZones = zones, -- { p, r, exit }: Map/Props keeps its clutter out of them
		HideReport = report,
		Lockable = lockSpots, -- the porta-potties and sheds among HideSpots (Map/Camps adds its own)
		LockWall = LOCK_WALL, -- (no lockable nearer the yard than this: Map/Camps keeps to it too)
		NoticeBoard = board,
		OutsidePatrol = patrol,
		Yard = YARD,
	}
end

return Woods
