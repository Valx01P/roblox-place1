-- ModuleScript → Server.Nights.Night3.Clutter
-- Things to walk into in the dark under (and in) the temple: clay pots, iron candle stands, the
-- Choir's stools, brass offering bowls, well buckets. Each is a LOOSE kind (server/Map/Props:
-- unanchored, colliding, kicked by client/Clutter, back where it was every round), so running
-- into one sends it over with a clatter the Choir at prayer, the husks and the teacher can hear
-- (Noise "Prop"); crouched, you only nudge it. A few per room, by the walls and the furniture
-- where you walk, never across a doorway or a passage: each spot is checked for floor under it
-- and for room around it, and a spot with neither is skipped.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Nights.Night3)
local Kit = require(script.Parent.Kit)
local LooseProps = require(script.Parent.Parent.Parent.Map.Props)

local Clutter = {}

local BF, TF = Data.Layout.BF, Data.Layout.TF
local M = Enum.Material
local CLAY = Color3.fromRGB(112, 78, 56)
local CLAY_DARK = Color3.fromRGB(84, 58, 42)
local IRON = Color3.fromRGB(44, 42, 40)
local BRASS = Color3.fromRGB(150, 116, 60)
local WOOD = Color3.fromRGB(78, 58, 42)
local WOOD_DARK = Color3.fromRGB(52, 38, 28)
local WAX = Color3.fromRGB(214, 202, 176)

-- (night-local x, z) on the basement floor (BF) or the temple's (TF), and what stands there.
local SPOTS: { { any } } = {
	-- The ritual chamber: stands by the walls, round the pit.
	{ "CandleStand", -28, 75, BF },
	{ "CandleStand", 28, 125, BF },
	{ "ClayPot", -29, 122, BF },
	-- The refectory (south hall): stools pushed back from the tables, a pot, a bucket.
	{ "CultStool", -19.5, 13.2, BF },
	{ "CultStool", 19.5, 23, BF },
	{ "CultStool", 6, 23.2, BF },
	{ "WellBucket", -8, 4.5, BF },
	{ "ClayPot", 20, 5, BF },
	-- The robing room.
	{ "CultStool", 60, 4.5, BF },
	{ "WellBucket", 42, 27, BF },
	{ "CandleStand", 72, 26, BF },
	-- The cistern.
	{ "WellBucket", -64, 22, BF },
	{ "ClayPot", -70, 30, BF },
	-- The ossuary.
	{ "OfferingBowl", 100, 90, BF },
	{ "CandleStand", 110, 106, BF },
	-- The west crypt.
	{ "ClayPot", -100, 86, BF },
	{ "OfferingBowl", -110, 72, BF },
	-- The temple: the hall's aisles, the narthex, the scriptorium, the vestry, the sanctum.
	{ "CultStool", -26, 60, TF },
	{ "CultStool", 26, 100, TF },
	{ "CandleStand", -24, 118, TF },
	{ "CandleStand", 24, 76, TF },
	{ "OfferingBowl", -6, 128, TF },
	{ "WellBucket", -16, 44, TF },
	{ "ClayPot", 14, 46, TF },
	{ "CultStool", 48, 80, TF },
	{ "ClayPot", -48, 80, TF },
	{ "CandleStand", -18, 150, TF },
	{ "CandleStand", 18, 170, TF },
	{ "OfferingBowl", 8, 176, TF },
}

local function piece(m: Model, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
	local p = Kit.part(m, size, cf, color, mat)
	if shape then
		p.Shape = shape
	end
	return p
end

-- (A cylinder standing up: Roblox cylinders run along X.)
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

-- Each builder: the model with its feet at `cf` (floor), and its footprint for the room check.
local BUILD: { [string]: (CFrame) -> (Model, Vector3) } = {
	ClayPot = function(cf)
		local m = Instance.new("Model")
		m.Name = "ClayPot"
		piece(m, Vector3.new(1.45, 1.45, 1.45), cf * CFrame.new(0, 0.72, 0), CLAY, M.Slate, Enum.PartType.Ball)
		piece(
			m,
			Vector3.new(0.35, 0.9, 0.9),
			cf * CFrame.new(0, 0.12, 0) * UPRIGHT,
			CLAY_DARK,
			M.Slate,
			Enum.PartType.Cylinder
		)
		piece(
			m,
			Vector3.new(0.55, 0.7, 0.7),
			cf * CFrame.new(0, 1.5, 0) * UPRIGHT,
			CLAY,
			M.Slate,
			Enum.PartType.Cylinder
		)
		piece(
			m,
			Vector3.new(0.14, 0.86, 0.86),
			cf * CFrame.new(0, 1.8, 0) * UPRIGHT,
			CLAY_DARK,
			M.Slate,
			Enum.PartType.Cylinder
		)
		return m, Vector3.new(1.6, 1.9, 1.6)
	end,
	CandleStand = function(cf)
		local m = Instance.new("Model")
		m.Name = "CandleStand"
		piece(
			m,
			Vector3.new(0.18, 1.3, 1.3),
			cf * CFrame.new(0, 0.09, 0) * UPRIGHT,
			IRON,
			M.Metal,
			Enum.PartType.Cylinder
		)
		piece(
			m,
			Vector3.new(0.4, 0.5, 0.5),
			cf * CFrame.new(0, 0.38, 0) * UPRIGHT,
			IRON,
			M.Metal,
			Enum.PartType.Cylinder
		)
		piece(
			m,
			Vector3.new(3.4, 0.16, 0.16),
			cf * CFrame.new(0, 2.15, 0) * UPRIGHT,
			IRON,
			M.Metal,
			Enum.PartType.Cylinder
		)
		piece(
			m,
			Vector3.new(0.14, 0.8, 0.8),
			cf * CFrame.new(0, 3.9, 0) * UPRIGHT,
			IRON,
			M.Metal,
			Enum.PartType.Cylinder
		)
		-- The candle burned down to a stub long ago (wax run down the dish).
		piece(
			m,
			Vector3.new(0.45, 0.32, 0.32),
			cf * CFrame.new(0, 4.18, 0) * UPRIGHT,
			WAX,
			M.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		piece(
			m,
			Vector3.new(0.06, 0.82, 0.82),
			cf * CFrame.new(0, 3.98, 0) * UPRIGHT,
			WAX,
			M.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		return m, Vector3.new(1.4, 4.4, 1.4)
	end,
	CultStool = function(cf)
		local m = Instance.new("Model")
		m.Name = "CultStool"
		piece(m, Vector3.new(0.2, 1.5, 1.5), cf * CFrame.new(0, 1.6, 0) * UPRIGHT, WOOD, M.Wood, Enum.PartType.Cylinder)
		for i = 0, 2 do
			local a = math.rad(i * 120 + 30)
			local off = Vector3.new(math.cos(a) * 0.5, 0, math.sin(a) * 0.5)
			piece(
				m,
				Vector3.new(0.18, 1.55, 0.18),
				cf
					* CFrame.new(off + Vector3.new(0, 0.76, 0))
					* CFrame.Angles(math.sin(a) * 0.12, 0, -math.cos(a) * 0.12),
				WOOD_DARK,
				M.Wood
			)
		end
		return m, Vector3.new(1.6, 1.8, 1.6)
	end,
	OfferingBowl = function(cf)
		local m = Instance.new("Model")
		m.Name = "OfferingBowl"
		piece(
			m,
			Vector3.new(0.4, 1.3, 1.3),
			cf * CFrame.new(0, 0.2, 0) * UPRIGHT,
			BRASS,
			M.Metal,
			Enum.PartType.Cylinder
		)
		piece(
			m,
			Vector3.new(0.1, 1.5, 1.5),
			cf * CFrame.new(0, 0.42, 0) * UPRIGHT,
			BRASS,
			M.Metal,
			Enum.PartType.Cylinder
		)
		-- Ash and a few bones left in it.
		piece(
			m,
			Vector3.new(0.06, 1.2, 1.2),
			cf * CFrame.new(0, 0.43, 0) * UPRIGHT,
			Color3.fromRGB(70, 66, 62),
			M.Sand,
			Enum.PartType.Cylinder
		)
		piece(
			m,
			Vector3.new(0.5, 0.1, 0.1),
			cf * CFrame.new(0.15, 0.5, 0.1) * CFrame.Angles(0, 0.7, 0),
			Kit.C.Bone,
			M.SmoothPlastic
		)
		return m, Vector3.new(1.6, 0.6, 1.6)
	end,
	WellBucket = function(cf)
		local m = Instance.new("Model")
		m.Name = "WellBucket"
		piece(
			m,
			Vector3.new(1.2, 1.1, 1.1),
			cf * CFrame.new(0, 0.6, 0) * UPRIGHT,
			WOOD,
			M.WoodPlanks,
			Enum.PartType.Cylinder
		)
		for _, y in { 0.25, 0.95 } do
			piece(
				m,
				Vector3.new(0.1, 1.16, 1.16),
				cf * CFrame.new(0, y, 0) * UPRIGHT,
				IRON,
				M.Metal,
				Enum.PartType.Cylinder
			)
		end
		-- The rope handle.
		piece(m, Vector3.new(0.08, 0.08, 1.1), cf * CFrame.new(0, 1.45, 0), Kit.C.Rope, M.Fabric)
		for _, z in { -0.55, 0.55 } do
			piece(m, Vector3.new(0.08, 0.3, 0.08), cf * CFrame.new(0, 1.3, z), Kit.C.Rope, M.Fabric)
		end
		return m, Vector3.new(1.3, 1.5, 1.3)
	end,
}

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
local down = RaycastParams.new()
down.FilterType = Enum.RaycastFilterType.Exclude

-- The floor under (x, z) near height `y` (its top), or nil.
local function floorAt(pos: Vector3, ignore: { Instance }): Vector3?
	down.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -7, 0), down)
	return if hit and hit.Normal.Y > 0.8 then hit.Position else nil
end

-- Room for a `size` footprint standing on `at` (nothing solid in the way, a little to spare).
local function roomAt(at: Vector3, size: Vector3, ignore: { Instance }): boolean
	overlap.FilterDescendantsInstances = ignore
	local box = Vector3.new(size.X + 0.8, size.Y - 0.2, size.Z + 0.8)
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, 0.2 + box.Y / 2, 0)), box, overlap) do
		if p.CanCollide or p.Transparency < 0.95 then
			return false
		end
	end
	return true
end

-- Build them (after the basement and the temple are up). Returns how many went down.
function Clutter.build(root: Instance): number
	local folder = Instance.new("Folder")
	folder.Name = "Clutter"
	folder.Parent = root
	local rng = Random.new(3131)
	local ignore: { Instance } = { folder }
	local placed, skipped = 0, {}
	for _, s in SPOTS do
		local kind, x, z, y = s[1], s[2], s[3], s[4]
		local build = BUILD[kind]
		local done = false
		-- (The spot, else a step or two either side of it.)
		for _, off in
			{ Vector2.zero, Vector2.new(1.5, 0), Vector2.new(-1.5, 0), Vector2.new(0, 1.5), Vector2.new(0, -1.5) }
		do
			local floor = floorAt(Kit.W(x + off.X, y, z + off.Y), ignore)
			if floor and math.abs(floor.Y - y) < 1.5 then
				local cf = CFrame.new(floor + Vector3.new(0, 0.05, 0))
					* CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0)
				local m, size = build(cf)
				if roomAt(floor, size, ignore) then
					m.Parent = folder
					LooseProps.loosen(m)
					placed += 1
					done = true
					break
				end
				m:Destroy()
			end
		end
		if not done then
			table.insert(skipped, string.format("%s at (%d, %d)", kind, x, z))
		end
	end
	if #skipped > 0 then
		warn("[Night3] clutter skipped (no floor or no room): " .. table.concat(skipped, ", "))
	end
	return placed
end

return Clutter
