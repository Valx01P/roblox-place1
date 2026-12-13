-- Procedurally builds "Willow Creek Elementary": the abandoned school.
-- Origin is the school's center; the front entrance faces -Z (south).
--
-- Layout (top-down, +Z is north):
--   z  72 ┌────────┬────────┬──────────────────┬────────┬────────┐
--         │ Class  │ Class  │       GYM        │Library │ Class  │
--         │  1A    door 2B  door (monster spawn) door   door 3C  │
--         │        │   [A]  │       [S1]       │        │ [B]    │
--   z   8 ├──door──┴─door───┴──door──────door──┴──door──┴──door──┤
--         │                 MAIN CORRIDOR                        │
--   z  -8 ├──door──┬─door───┬─door──┬ ─ ─ ─┬─door──┬──door──door─┤
--         │Generat.│Restroom│ Music │Entr. │Office │  Cafeteria  │
--         │ +fuses │   [A]  door[S2]│ hall │+phone │ [B]         │
--         │        │        │       │      │ [C]   │             │
--   z -72 └────────┴────────┴───────┴[door]┴───────┴─────────────┘
--        x-120   -80     -48      -8     8      48            120
--
-- Under it (y -10.4, see "Basement" below): a furnace room under the corridor (x -16..16) that
-- both stairs land in, S1 from the gym (x 7..13, top at z 26.5) and S2 from the music room
-- (x -14.5..-8.5, top at z -26.5); an old classroom turned archive under the gym's south end
-- (x -16..6, z 9.5..30); a storage room under the entrance hall (x -8..8, z -32..-9.5).
--   z  31 ┌──────────────┬──┐
--         │   ARCHIVE    │S1│        Vents (crawl, the teacher can't follow; Survivors.crawl):
--   z 9.5 ├────door──────┴──┴┐         A  2B (-52, 12) ↔ restroom (-52, -20), under the corridor
--         │   FURNACE ROOM   │         B  3C (92, 12) ↔ cafeteria (92, -12)
--   z-9.5 ├─S2─┬───door──────┘         C  office (18, -16) ↔ the storage room's east wall
--         │    │ STORAGE  ◄─C            (a duct high up, a ladder down)
--   z -33 └────┴──────────┘
--       x -16  -8         9
-- Side doors (no backtracking through the corridor): 1A ↔ 2B, 2B ↔ gym, gym ↔ library,
-- library ↔ 3C, restroom ↔ music, music ↔ entrance ↔ office ↔ cafeteria. None into the
-- boiler room or the principal's office but their own locked doors.
--
-- Lighting / fidelity notes:
--   • The moon hangs to the north (+Z) about 32° up (the client nudges the real sky to match),
--     so north windows get faked moon shafts (Beams) plus a soft SpotLight floor patch; the
--     gym and the corridor each have a collapsed patch of roof pouring moonlight in.
--   • Before the power returns the only cues are dim red emergency lamps and EXIT signs.
--   • Ceiling fixtures: a troffer housing, the "CeilingLight" panel + SurfaceLight that
--     Objectives toggles (shadowed, so no light bleeds through walls), and a "Fill" PointLight
--     the client mirrors.
--   • Grime, water stains, ceiling-tile grids and posters are SurfaceGuis (no image assets);
--     papers, hanging tiles and debris are non-colliding, non-queryable parts.
--   • All decoration uses its own Random so the gameplay layout (lockers, fuses, windows)
--     stays exactly as before.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Build = require(script.Parent.Build)

local School = {}

local FLOOR = 0.6 -- top surface of the school floor
local H = 15 -- floor-to-ceiling height
local DOOR_H = 11
local MIN_X, MAX_X, MIN_Z, MAX_Z = -120, 120, -72, 72

local C = {
	Brick = Color3.fromRGB(98, 50, 42),
	BrickDark = Color3.fromRGB(70, 38, 32),
	Plaster = Color3.fromRGB(132, 134, 120),
	PlasterWarm = Color3.fromRGB(146, 136, 114),
	Ceiling = Color3.fromRGB(70, 70, 66),
	Tile = Color3.fromRGB(104, 100, 88),
	Wood = Color3.fromRGB(112, 80, 52),
	DarkWood = Color3.fromRGB(64, 44, 30),
	Locker = Color3.fromRGB(58, 74, 88),
	LockerDark = Color3.fromRGB(24, 28, 32),
	Metal = Color3.fromRGB(88, 90, 94),
	Trim = Color3.fromRGB(54, 40, 30),
	Chalk = Color3.fromRGB(34, 54, 42),
	White = Color3.fromRGB(196, 196, 186),
	Black = Color3.fromRGB(18, 18, 20),
	Red = Color3.fromRGB(150, 28, 28),
	Housing = Color3.fromRGB(74, 74, 70),
	WindowFrame = Color3.fromRGB(122, 116, 102),
	CeilingTile = Color3.fromRGB(98, 96, 88),
	Grime = Color3.fromRGB(30, 26, 20),
	Stain = Color3.fromRGB(64, 52, 32),
	Mold = Color3.fromRGB(34, 42, 30),
	Moon = Color3.fromRGB(160, 186, 232),
	MoonLight = Color3.fromRGB(150, 174, 230),
	Emergency = Color3.fromRGB(255, 46, 34),
	Fluorescent = Color3.fromRGB(242, 236, 220), -- tired cool-white tubes (was a sepia yellow)
}

-- Direction moonlight travels (from the moon in the north, ~32° above the horizon).
local MOON_ELEVATION = math.rad(32)
local MOON_TRAVEL = Vector3.new(0, -math.sin(MOON_ELEVATION), -math.cos(MOON_ELEVATION))

-- Collapsed patches of roof (lattice-aligned to the 4-stud ceiling tile grid).
local ROOF_HOLES = {
	{ x0 = -4, x1 = 4, z0 = 60, z1 = 68 }, -- gym: the shaft lands on the party table
	{ x0 = 28, x1 = 36, z0 = -4, z1 = 4 }, -- corridor, by the office door
}

local ROOMS = {
	{
		id = "Class1A",
		kind = "Classroom",
		min = Vector2.new(-120, 8),
		max = Vector2.new(-80, 72),
		label = "1A",
		board = "YOU CAN'T HIDE FOREVER",
	},
	{
		id = "Class2B",
		kind = "Classroom",
		min = Vector2.new(-80, 8),
		max = Vector2.new(-40, 72),
		label = "2B",
		board = "HE IS STILL HERE.\nDON'T LET HIM SEE YOUR LIGHT",
	},
	{ id = "Gym", kind = "Gym", min = Vector2.new(-40, 8), max = Vector2.new(40, 72), label = "GYM" },
	{ id = "Library", kind = "Library", min = Vector2.new(40, 8), max = Vector2.new(80, 72), label = "LIBRARY" },
	{
		id = "Class3C",
		kind = "Classroom",
		min = Vector2.new(80, 8),
		max = Vector2.new(120, 72),
		label = "3C",
		board = "NO RUNNING IN THE HALLS",
	},
	{ id = "Corridor", kind = "Corridor", min = Vector2.new(-120, -8), max = Vector2.new(120, 8) },
	{
		id = "Generator",
		kind = "Generator",
		min = Vector2.new(-120, -72),
		max = Vector2.new(-80, -8),
		label = "BOILER ROOM",
	},
	{ id = "Restroom", kind = "Restroom", min = Vector2.new(-80, -72), max = Vector2.new(-48, -8), label = "RESTROOM" },
	{ id = "Music", kind = "Music", min = Vector2.new(-48, -72), max = Vector2.new(-8, -8), label = "MUSIC" },
	{ id = "Entrance", kind = "Entrance", min = Vector2.new(-8, -72), max = Vector2.new(8, -8) },
	{ id = "Office", kind = "Office", min = Vector2.new(8, -72), max = Vector2.new(48, -8), label = "OFFICE" },
	{
		id = "Cafeteria",
		kind = "Cafeteria",
		min = Vector2.new(48, -72),
		max = Vector2.new(120, -8),
		label = "CAFETERIA",
	},
}

local FLOORS = {
	Classroom = { Enum.Material.CeramicTiles, Color3.fromRGB(118, 112, 96) },
	Gym = { Enum.Material.WoodPlanks, Color3.fromRGB(150, 108, 66) },
	Library = { Enum.Material.Carpet, Color3.fromRGB(86, 34, 34) },
	Corridor = { Enum.Material.CeramicTiles, C.Tile },
	Entrance = { Enum.Material.Marble, Color3.fromRGB(96, 94, 90) },
	Generator = { Enum.Material.Concrete, Color3.fromRGB(78, 78, 78) },
	Restroom = { Enum.Material.CeramicTiles, Color3.fromRGB(150, 152, 142) },
	Music = { Enum.Material.Carpet, Color3.fromRGB(38, 46, 76) },
	Office = { Enum.Material.Carpet, Color3.fromRGB(70, 64, 52) },
	Cafeteria = { Enum.Material.CeramicTiles, Color3.fromRGB(122, 120, 104) },
}

-- Interior walls. Doors are given by their absolute coordinate along the wall.
-- { x1, z1, x2, z2, doors = { {center, width} } }
local WALLS = {
	{ -120, 8, 120, 8, doors = { { -100, 6 }, { -60, 6 }, { -20, 8 }, { 20, 8 }, { 60, 6 }, { 100, 6 } } },
	{ -120, -8, -8, -8, doors = { { -100, 6 }, { -64, 6 }, { -28, 6 } } },
	{ 8, -8, 120, -8, doors = { { 28, 6 }, { 72, 8 }, { 104, 8 } } },
	{ -8, -72, -8, -8, doors = { { -50, 6 } } },
	{ 8, -72, 8, -8, doors = { { -24, 6 } } },
	{ -80, 8, -80, 72, doors = { { 42, 6 } } }, -- 1A ↔ 2B
	{ -40, 8, -40, 72, doors = { { 45, 6 } } },
	{ 40, 8, 40, 72, doors = { { 45, 6 } } },
	{ 80, 8, 80, 72, doors = { { 30, 6 } } },
	{ -80, -72, -80, -8, doors = {} },
	{ -48, -72, -48, -8, doors = { { -40, 6 } } }, -- restroom ↔ music
	{ 48, -72, 48, -8, doors = { { -30, 6 } } },
	{ 8, -46, 48, -46, doors = { { 30, 6 } } },
}

-- Basement + stairs (built at the end of School.build; the floor holes are cut in buildShell) ---
local B_FLOOR = FLOOR - 11 -- -10.4: top of the basement floor
local B_CEIL = -1.2 -- underside of the basement's concrete ceiling (the floor slabs rest on it)
local B_DOOR_H = 8.2
-- Holes in the floor above, `topZ` the stairs' upper end. 6 wide, 18 long, 11 down: the
-- teacher's path agent (radius 1.3, 7.5 tall) follows you down.
local STAIRS = {
	{ name = "GymStairs", room = "Gym", x0 = 7, x1 = 13, z0 = 8.5, z1 = 26.5, topZ = 26.5, rails = { 6.8, 13.2 } },
	{
		name = "MusicStairs",
		room = "Music",
		x0 = -14.5,
		x1 = -8.5,
		z0 = -26.5,
		z1 = -8.5,
		topZ = -26.5,
		rails = { -14.7 }, -- (the east side is the music room's wall)
	},
}

-- Results collected while building ---------------------------------------------
local data
local deco: Random = Random.new(7331) -- decoration only; reseeded in School.build

local function box(
	parent: Instance,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Build.part({
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	})
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, FLOOR + y, z)
end

local function rand(rng: Random, a: number, b: number): number
	return a + rng:NextNumber() * (b - a)
end

local function addFuseSpawn(roomId: string, cf: CFrame)
	table.insert(data.FuseSpawns, { Room = roomId, CFrame = cf })
end

local function addPatrol(x: number, z: number)
	table.insert(data.PatrolPoints, Vector3.new(x, FLOOR + 3, z))
end

-- Something the night's Search layer turns into a container (Server.Nights.Night1).
local function searchable(part: BasePart, label: string, room: string, opts: { [string]: any }?): BasePart
	local entry = { part = part, label = label, room = room }
	for k, v in opts or {} do
		entry[k] = v
	end
	table.insert(data.Searchables, entry)
	return part
end

local CEIL_Y = FLOOR + H

-- Decoration helpers ------------------------------------------------------------------

-- A purely visual part: no collisions, raycasts or touches (and no shadow unless asked).
local function decoBox(
	parent: Instance,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = box(parent, cf, size, color, material, props)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	if not (props and props.CastShadow) then
		p.CastShadow = false
	end
	return p
end

local function seq(points: { { number } }): NumberSequence
	local kps = {}
	for _, p in points do
		table.insert(kps, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(kps)
end

-- Invisible holder for shafts/spot lights, looking along `dir`.
local function anchorPart(parent: Instance, pos: Vector3, dir: Vector3, name: string): Part
	return decoBox(
		parent,
		CFrame.lookAt(pos, pos + dir),
		Vector3.new(0.2, 0.2, 0.2),
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		{ Name = name, Transparency = 1 }
	)
end

-- Fake volumetric light: an additive, camera-facing ribbon between two world points.
local function shaft(
	anchor: BasePart,
	p0: Vector3,
	p1: Vector3,
	w0: number,
	w1: number,
	color: Color3,
	fade: { { number } },
	name: string?
): Beam
	local a0 = Build.new("Attachment", { Name = (name or "Shaft") .. "Start", Parent = anchor })
	local a1 = Build.new("Attachment", { Name = (name or "Shaft") .. "End", Parent = anchor })
	a0.CFrame = anchor.CFrame:ToObjectSpace(CFrame.new(p0))
	a1.CFrame = anchor.CFrame:ToObjectSpace(CFrame.new(p1))
	return Build.new("Beam", {
		Name = name or "Shaft",
		Attachment0 = a0,
		Attachment1 = a1,
		Width0 = w0,
		Width1 = w1,
		FaceCamera = true,
		Segments = 1,
		LightEmission = 1,
		LightInfluence = 0,
		Color = ColorSequence.new(color),
		Transparency = seq(fade),
		Parent = anchor,
	})
end

-- A moonbeam from `start` along `dir` down to just above the floor, with an optional
-- non-shadowed SpotLight to paint the patch it lands on.
local function moonbeam(parent: Instance, start: Vector3, dir: Vector3, width: number, spot: { [string]: any }?)
	local len = (start.Y - (FLOOR + 0.3)) / math.max(0.05, -dir.Y)
	local stop = start + dir * len
	local anchor = anchorPart(parent, start, dir, "MoonShaft")
	shaft(anchor, start, stop, width * 0.8, width * 0.95, C.Moon, {
		{ 0, 0.86 },
		{ 0.12, 0.8 },
		{ 0.7, 0.9 },
		{ 1, 1 },
	}, "Core")
	shaft(anchor, start, stop, width * 1.3, width * 1.7, C.Moon, {
		{ 0, 0.95 },
		{ 0.2, 0.92 },
		{ 0.8, 0.96 },
		{ 1, 1 },
	}, "Halo")
	if spot then
		Build.new("SpotLight", {
			Name = "Moonlight",
			Face = Enum.NormalId.Front,
			Angle = spot.Angle or 50,
			Range = spot.Range or math.min(60, len + 8),
			Brightness = spot.Brightness or 1,
			Color = C.MoonLight,
			Shadows = spot.Shadows == true,
			Parent = anchor,
		})
	end
	return anchor
end

-- SurfaceGui helpers (all in stud units; y is measured down from the top of the face).
local function faceDims(part: BasePart, face: Enum.NormalId): (number, number)
	local s = part.Size
	if face == Enum.NormalId.Front or face == Enum.NormalId.Back then
		return s.X, s.Y
	elseif face == Enum.NormalId.Left or face == Enum.NormalId.Right then
		return s.Z, s.Y
	end
	return s.X, s.Z
end

local function faceFor(normal: Vector3): Enum.NormalId
	if normal.Z < -0.5 then
		return Enum.NormalId.Front
	elseif normal.Z > 0.5 then
		return Enum.NormalId.Back
	elseif normal.X < -0.5 then
		return Enum.NormalId.Left
	elseif normal.X > 0.5 then
		return Enum.NormalId.Right
	elseif normal.Y > 0.5 then
		return Enum.NormalId.Top
	end
	return Enum.NormalId.Bottom
end

local function surface(part: BasePart, face: Enum.NormalId, pps: number, name: string?): SurfaceGui
	return Build.new("SurfaceGui", {
		Name = name or "Grime",
		Face = face,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = pps,
		LightInfluence = 1,
		Parent = part,
	})
end

local function patch(
	gui: Instance,
	w: number,
	h: number,
	x: number,
	y: number,
	pw: number,
	ph: number,
	color: Color3,
	transparency: number
): Frame
	return Build.new("Frame", {
		BorderSizePixel = 0,
		BackgroundColor3 = color,
		BackgroundTransparency = transparency,
		Position = UDim2.fromScale(x / w, y / h),
		Size = UDim2.fromScale(pw / w, ph / h),
		Parent = gui,
	})
end

-- Vertical fade: transparency at the top edge → bottom edge.
local function fadeY(frame: Frame, top: number, bottom: number)
	Build.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(top, bottom), Parent = frame })
end

local function blob(frame: Frame)
	Build.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = frame })
end

export type GrimeOptions = {
	floorY: number?, -- world height of the floor line on this face
	ceilY: number?, -- world height of the ceiling line
	baseboard: boolean?,
	streaks: number?,
	streakLen: number?,
	ivy: boolean?,
	avoid: ((x: number, width: number, faceWidth: number) -> boolean)?,
}

-- Dirt rising from the floor, water stains running down from the ceiling, scuffs and mould.
local function grimeFace(part: BasePart, face: Enum.NormalId, o: GrimeOptions)
	local w, h = faceDims(part, face)
	if w < 1.5 or h < 1.5 then
		return
	end
	local top = part.Position.Y + part.Size.Y / 2
	local gui = surface(part, face, 5)
	if o.floorY then
		local fy = top - o.floorY
		fadeY(patch(gui, w, h, 0, fy - 3.4, w, 3.4, C.Grime, 0), 1, 0.4)
		if o.baseboard then
			patch(gui, w, h, 0, fy - 0.5, w, 0.5, Color3.fromRGB(34, 30, 26), 0.1)
		end
		for _ = 1, math.max(1, math.floor(w / 9)) do
			if deco:NextNumber() < 0.6 then
				patch(
					gui,
					w,
					h,
					deco:NextNumber() * math.max(0, w - 1.5),
					fy - 1 - deco:NextNumber() * 2.6,
					0.4 + deco:NextNumber() * 1.4,
					0.08 + deco:NextNumber() * 0.18,
					Color3.fromRGB(20, 18, 16),
					0.55
				)
			end
		end
		if deco:NextNumber() < (if o.ivy then 0.9 else 0.45) then
			local s = 1.2 + deco:NextNumber() * (if o.ivy then 4 else 2.4)
			blob(
				patch(
					gui,
					w,
					h,
					deco:NextNumber() * math.max(0, w - s),
					fy - s * 0.75,
					s * 1.4,
					s,
					if o.ivy then Color3.fromRGB(26, 38, 24) else C.Mold,
					0.4
				)
			)
		end
	end
	local startY = 0
	if o.ceilY then
		startY = top - o.ceilY
		fadeY(patch(gui, w, h, 0, startY, w, 2.4, C.Stain, 0), 0.5, 1)
	end
	for _ = 1, o.streaks or 0 do
		local sw = 0.35 + deco:NextNumber() * 1.6
		local x = deco:NextNumber() * math.max(0.1, w - sw)
		if not (o.avoid and o.avoid(x, sw, w)) then
			local len = 2 + deco:NextNumber() * (o.streakLen or 6)
			fadeY(patch(gui, w, h, x, startY, sw, len, C.Stain, 0), 0.42 + deco:NextNumber() * 0.25, 1)
		end
	end
	return gui
end

-- Drop-ceiling grid on an invisible plate just under the ceiling. Every plate is aligned to
-- the 4-stud lattice, so the pattern lines up however the face is mapped.
local function tileGrid(parent: Instance, x0: number, z0: number, x1: number, z1: number)
	local w, d = x1 - x0, z1 - z0
	if w < 3.9 or d < 3.9 then
		return
	end
	local p = decoBox(
		parent,
		CFrame.new((x0 + x1) / 2, CEIL_Y - 0.03, (z0 + z1) / 2),
		Vector3.new(w, 0.04, d),
		C.CeilingTile,
		Enum.Material.SmoothPlastic,
		{ Name = "TileGrid", Transparency = 1 }
	)
	local gui = surface(p, Enum.NormalId.Bottom, 5, "Tiles")
	local line = Color3.fromRGB(40, 39, 36)
	for i = 1, math.floor(w / 4 + 0.5) - 1 do
		Build.new("Frame", {
			BorderSizePixel = 0,
			BackgroundColor3 = line,
			BackgroundTransparency = 0.15,
			Position = UDim2.fromScale(i * 4 / w, 0),
			Size = UDim2.new(0, 1, 1, 0),
			Parent = gui,
		})
	end
	for j = 1, math.floor(d / 4 + 0.5) - 1 do
		Build.new("Frame", {
			BorderSizePixel = 0,
			BackgroundColor3 = line,
			BackgroundTransparency = 0.15,
			Position = UDim2.fromScale(0, j * 4 / d),
			Size = UDim2.new(1, 0, 0, 1),
			Parent = gui,
		})
	end
	-- Water-stained tiles.
	for _ = 1, math.max(1, math.floor(w * d / 260)) do
		local tx = deco:NextInteger(0, math.max(0, math.floor(w / 4) - 1))
		local tz = deco:NextInteger(0, math.max(0, math.floor(d / 4) - 1))
		local s = 1.6 + deco:NextNumber() * 2
		blob(patch(gui, w, d, tx * 4 + 2 - s / 2, tz * 4 + 2 - s / 2, s, s, C.Stain, 0.35 + deco:NextNumber() * 0.35))
	end
end

-- Splits rectangle r minus the holes into strips (all edges stay on the input coordinates).
local function subtractRects(r, holes)
	local xs, zs = { r.x0, r.x1 }, { r.z0, r.z1 }
	for _, h in holes do
		if h.x1 > r.x0 and h.x0 < r.x1 and h.z1 > r.z0 and h.z0 < r.z1 then
			table.insert(xs, math.clamp(h.x0, r.x0, r.x1))
			table.insert(xs, math.clamp(h.x1, r.x0, r.x1))
			table.insert(zs, math.clamp(h.z0, r.z0, r.z1))
			table.insert(zs, math.clamp(h.z1, r.z0, r.z1))
		end
	end
	table.sort(xs)
	table.sort(zs)
	local out = {}
	for j = 1, #zs - 1 do
		local za, zb = zs[j], zs[j + 1]
		if zb - za > 1e-3 then
			local runStart, runEnd = nil, nil
			for i = 1, #xs - 1 do
				local xa, xb = xs[i], xs[i + 1]
				if xb - xa > 1e-3 then
					local cx, cz = (xa + xb) / 2, (za + zb) / 2
					local inHole = false
					for _, h in holes do
						if cx > h.x0 and cx < h.x1 and cz > h.z0 and cz < h.z1 then
							inHole = true
						end
					end
					if inHole then
						if runStart then
							table.insert(out, { x0 = runStart, x1 = runEnd, z0 = za, z1 = zb })
							runStart = nil
						end
					else
						runStart = runStart or xa
						runEnd = xb
					end
				end
			end
			if runStart then
				table.insert(out, { x0 = runStart, x1 = runEnd, z0 = za, z1 = zb })
			end
		end
	end
	return out
end

local PAPER = {
	Color3.fromRGB(204, 200, 184),
	Color3.fromRGB(190, 182, 156),
	Color3.fromRGB(176, 180, 186),
	Color3.fromRGB(212, 204, 176),
	Color3.fromRGB(158, 148, 118),
}

local function papers(
	parent: Instance,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	n: number,
	floorY: number?
)
	for _ = 1, n do
		local x = minX + 1.5 + deco:NextNumber() * (maxX - minX - 3)
		local z = minZ + 1.5 + deco:NextNumber() * (maxZ - minZ - 3)
		decoBox(
			parent,
			CFrame.new(x, (floorY or FLOOR) + 0.015 + deco:NextNumber() * 0.02, z)
				* CFrame.Angles(
					(deco:NextNumber() - 0.5) * 0.06,
					deco:NextNumber() * 6.28,
					(deco:NextNumber() - 0.5) * 0.06
				),
			Vector3.new(1.1, 0.02, 1.4),
			PAPER[deco:NextInteger(1, #PAPER)],
			Enum.Material.SmoothPlastic,
			{ Name = "Paper" }
		)
	end
end

local function nearFixture(x: number, z: number): boolean
	for _, l in data.Lights do
		local p = l.Position
		if math.abs(p.X - x) < 5.5 and math.abs(p.Z - z) < 3.6 then
			return true
		end
	end
	for _, hole in ROOF_HOLES do
		if x > hole.x0 - 2 and x < hole.x1 + 2 and z > hole.z0 - 2 and z < hole.z1 + 2 then
			return true
		end
	end
	return false
end

-- A tile swinging down from one edge of its grid cell (stays above the 11-stud doorways).
local function hangingTile(parent: Instance, cx: number, cz: number)
	local theta = math.rad(26 + deco:NextNumber() * 26)
	decoBox(
		parent,
		CFrame.new(cx, CEIL_Y - 0.1, cz)
			* CFrame.Angles(0, deco:NextInteger(0, 3) * math.pi / 2, 0)
			* CFrame.new(-1.95, 0, 0)
			* CFrame.Angles(0, 0, -theta)
			* CFrame.new(1.9, -0.06, 0),
		Vector3.new(3.8, 0.12, 3.8),
		C.CeilingTile,
		Enum.Material.Plaster,
		{ Name = "HangingTile", CastShadow = true }
	)
end

-- Knocked-out ceiling tiles: black holes into the plenum, some still dangling, some lying
-- broken on the floor underneath.
local function brokenTiles(parent: Instance, minX: number, maxX: number, minZ: number, maxZ: number, n: number)
	local kx0, kx1 = math.ceil(minX / 4) + 1, math.floor(maxX / 4) - 2
	local kz0, kz1 = math.ceil(minZ / 4) + 1, math.floor(maxZ / 4) - 2
	if kx1 < kx0 or kz1 < kz0 then
		return
	end
	local used = {}
	for _ = 1, n do
		local kx, kz = deco:NextInteger(kx0, kx1), deco:NextInteger(kz0, kz1)
		local cx, cz = kx * 4 + 2, kz * 4 + 2
		local key = kx * 1000 + kz
		if not used[key] and not nearFixture(cx, cz) then
			used[key] = true
			decoBox(
				parent,
				CFrame.new(cx, CEIL_Y - 0.065, cz),
				Vector3.new(3.92, 0.03, 3.92),
				Color3.fromRGB(7, 7, 8),
				Enum.Material.SmoothPlastic,
				{ Name = "MissingTile" }
			)
			local roll = deco:NextNumber()
			if roll < 0.45 then
				hangingTile(parent, cx, cz)
			elseif roll < 0.85 then
				for k = 1, 2 do
					decoBox(
						parent,
						at(cx + (deco:NextNumber() - 0.5) * 3, 0.07 + k * 0.03, cz + (deco:NextNumber() - 0.5) * 3)
							* CFrame.Angles((deco:NextNumber() - 0.5) * 0.2, deco:NextNumber() * 6, 0),
						Vector3.new(1.6 + deco:NextNumber() * 1.6, 0.12, 1.4 + deco:NextNumber() * 1.6),
						C.CeilingTile,
						Enum.Material.Plaster,
						{ Name = "FallenTile" }
					)
				end
			end
			if deco:NextNumber() < 0.3 then
				-- A dangling wire.
				local len = 1.5 + deco:NextNumber() * 2
				decoBox(
					parent,
					CFrame.new(cx + 0.8, CEIL_Y - len / 2, cz) * CFrame.Angles(0, 0, (deco:NextNumber() - 0.5) * 0.5),
					Vector3.new(0.07, len, 0.07),
					Color3.fromRGB(16, 16, 16),
					Enum.Material.Rubber,
					{ Name = "Wire" }
				)
			end
		end
	end
end

-- Lights --------------------------------------------------------------------------

-- Fluorescent troffer. The "CeilingLight" panel + SurfaceLight are what Objectives switches;
-- the "Fill" PointLight (soft ceiling halo) starts disabled and the client mirrors it to the
-- SurfaceLight's Enabled state. `shadows` marks a room's main fixture (a touch brighter).
-- `ceilY`: another ceiling's underside (the basement's); its halo stays short, so it can't light
-- the undersides of things in the room above through the floor.
local function ceilingLight(parent: Instance, x: number, z: number, mode: string?, shadows: boolean?, ceilY: number?)
	local top = ceilY or CEIL_Y
	box(parent, CFrame.new(x, top - 0.11, z), Vector3.new(5.8, 0.22, 2.1), C.Housing, Enum.Material.Metal, {
		Name = "LightHousing",
		CastShadow = false,
	})
	local cf = CFrame.new(x, top - 0.25, z)
	if mode == "broken" then
		-- Hanging by one end from its wiring.
		cf = CFrame.new(x + 0.6, top - 1.35, z) * CFrame.Angles(math.rad(6), 0, math.rad(22))
	end
	local p = box(parent, cf, Vector3.new(5, 0.3, 1.4), Color3.fromRGB(170, 170, 160), Enum.Material.SmoothPlastic, {
		Name = "CeilingLight",
		CastShadow = false,
	})
	-- Every fixture casts shadows: without them a tube lit the next room's floor straight
	-- through the wall (lit patches with no lamp in sight, the "something's off" look).
	Build.new("SurfaceLight", {
		Face = Enum.NormalId.Bottom,
		Range = 25,
		Angle = 120,
		Brightness = if shadows then 1.4 else 1.3,
		Color = C.Fluorescent,
		Enabled = false,
		Shadows = true,
		Parent = p,
	})
	CollectionService:AddTag(p, Config.Tags.SchoolLight)
	if mode == "broken" then
		p:SetAttribute("Broken", true)
		p.Color = Color3.fromRGB(80, 80, 76)
		p.CanCollide = false
		for _, dx in { -1.6, 1.4 } do
			decoBox(
				parent,
				CFrame.new(x + dx, top - 0.55, z) * CFrame.Angles(0, 0, math.rad(dx * 6)),
				Vector3.new(0.06, 0.9, 0.06),
				Color3.fromRGB(14, 14, 14),
				Enum.Material.Rubber,
				{ Name = "Wire" }
			)
		end
	else
		-- Soft spill onto the ceiling around the tube (the SurfaceLight only shines down).
		-- Short enough to stay inside the room. (The old camera-facing "glow cone" beam read as
		-- a flat grey sheet hanging under every lamp, so it's gone.)
		Build.new("PointLight", {
			Name = "Fill",
			Range = if ceilY then 3.5 else 8,
			Brightness = 0.35,
			Color = C.Fluorescent,
			Shadows = false,
			Enabled = false,
			Parent = p,
		})
		if mode == "flicker" then
			CollectionService:AddTag(p, Config.Tags.FlickerLight)
		end
	end
	table.insert(data.Lights, p)
	return p
end

-- EXIT sign; the client lets its glow breathe like a dying battery ("EmergencyLight").
local function exitSign(parent: Instance, cf: CFrame, doubleSided: boolean?)
	local p = box(parent, cf, Vector3.new(2.4, 0.9, 0.25), Color3.fromRGB(30, 10, 10), Enum.Material.SmoothPlastic, {
		Name = "ExitSign",
		CastShadow = false,
		CanCollide = false,
	})
	for _, face in if doubleSided then { Enum.NormalId.Front, Enum.NormalId.Back } else { Enum.NormalId.Front } do
		local gui = Build.label(p, "EXIT", {
			TextColor3 = Color3.fromRGB(255, 52, 44),
			Font = Enum.Font.Arcade,
			LightInfluence = 0,
			Face = face,
		})
		gui.Brightness = 2.2
	end
	box(
		parent,
		cf * CFrame.new(0, 0.5, 0),
		Vector3.new(2.6, 0.12, 0.4),
		Color3.fromRGB(40, 36, 34),
		Enum.Material.Metal,
		{
			Name = "ExitHousing",
			CastShadow = false,
			CanCollide = false,
		}
	)
	local light = Build.new("PointLight", {
		Color = Color3.fromRGB(255, 34, 30),
		Range = 10,
		Brightness = 0.75,
		Shadows = false,
		Parent = p,
	})
	CollectionService:AddTag(light, "EmergencyLight")
	return p
end

-- Battery emergency light: a wall box with two red lamp heads. cf sits on the wall surface
-- with its LookVector pointing into the room.
local function emergencyLight(parent: Instance, cf: CFrame)
	local body = box(
		parent,
		cf * CFrame.new(0, 0, -0.25),
		Vector3.new(1.8, 0.7, 0.5),
		Color3.fromRGB(58, 58, 56),
		Enum.Material.SmoothPlastic,
		{ Name = "EmergencyLight", CastShadow = false, CanCollide = false }
	)
	for _, sx in { -0.72, 0.72 } do
		decoBox(
			parent,
			cf * CFrame.new(sx, -0.12, -0.66) * CFrame.Angles(math.rad(-25), 0, 0),
			Vector3.new(0.42, 0.42, 0.42),
			Color3.fromRGB(255, 72, 52),
			Enum.Material.Neon,
			{ Name = "EmergencyLamp" }
		)
	end
	decoBox(
		parent,
		cf * CFrame.new(0, 0.14, -0.52),
		Vector3.new(0.12, 0.12, 0.04),
		Color3.fromRGB(60, 255, 90),
		Enum.Material.Neon,
		{ Name = "ChargePip" }
	)
	local light = Build.new("PointLight", {
		Name = "EmergencyGlow",
		Color = C.Emergency,
		Range = 17,
		Brightness = 0.55,
		Shadows = false,
		Parent = body,
	})
	CollectionService:AddTag(light, "EmergencyLight")
	return body
end

-- Window trim: sill, head, jambs and a cross of glazing bars.
local function windowFrame(parent: Instance, center: Vector3, alongX: boolean, w: number, h: number)
	local cf = CFrame.new(center) * (if alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0))
	local T = 1.2
	local function piece(offset: Vector3, size: Vector3)
		box(parent, cf * CFrame.new(offset), size, C.WindowFrame, Enum.Material.Wood, { Name = "WindowFrame" })
	end
	-- The sill stands 0.04 proud of the wall below so their top faces don't z-fight.
	piece(Vector3.new(0, -h / 2 - 0.11, 0), Vector3.new(w + 0.8, 0.3, T + 0.8))
	piece(Vector3.new(0, h / 2 - 0.15, 0), Vector3.new(w, 0.3, T + 0.1))
	piece(Vector3.new(-w / 2 + 0.15, 0, 0), Vector3.new(0.3, h, T + 0.1))
	piece(Vector3.new(w / 2 - 0.15, 0, 0), Vector3.new(0.3, h, T + 0.1))
	piece(Vector3.new(0, 0, 0), Vector3.new(0.18, h, 0.26))
	piece(Vector3.new(0, -h / 2 + h * 0.62, 0), Vector3.new(w, 0.18, 0.26))
end

-- The night outside, read from within: a faint cool glow on the inner face of the glass.
local function windowGlow(glass: BasePart, inward: Vector3, bright: boolean)
	local gui = Build.new("SurfaceGui", {
		Name = "NightGlow",
		Face = faceFor(inward),
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 6,
		LightInfluence = 0,
		Brightness = if bright then 1.3 else 0.8,
		Parent = glass,
	})
	local f = Build.new("Frame", {
		BorderSizePixel = 0,
		BackgroundColor3 = C.Moon,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	fadeY(f, if bright then 0.74 else 0.86, if bright then 0.9 else 0.95)
	if deco:NextNumber() < 0.45 then
		for _ = 1, deco:NextInteger(2, 4) do
			Build.new("Frame", {
				BorderSizePixel = 0,
				BackgroundColor3 = Color3.fromRGB(215, 225, 240),
				BackgroundTransparency = 0.55,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.3 + deco:NextNumber() * 0.4, 0.3 + deco:NextNumber() * 0.4),
				Size = UDim2.new(0.25 + deco:NextNumber() * 0.5, 0, 0, 1),
				Rotation = deco:NextNumber() * 180,
				Parent = gui,
			})
		end
	end
end

-- Thin slivers of moonlight squeezing between the planks of a boarded window.
local function moonSlits(parent: Instance, center: Vector3, h: number, inward: Vector3)
	local first = center + inward * 0.9
	local anchor = anchorPart(parent, first, MOON_TRAVEL, "MoonSlits")
	for _, f in { 0.375, 0.625, 0.92 } do
		local s = Vector3.new(first.X, center.Y - h / 2 + f * h, first.Z)
		local len = (s.Y - (FLOOR + 0.3)) / -MOON_TRAVEL.Y
		shaft(anchor, s, s + MOON_TRAVEL * len, 0.9, 1.3, C.Moon, {
			{ 0, 0.8 },
			{ 0.2, 0.76 },
			{ 0.75, 0.9 },
			{ 1, 1 },
		}, "Slit")
	end
end

-- Furniture -----------------------------------------------------------------------

-- Student desk + chair. Origin at floor, student faces origin's look direction.
local function desk(parent: Instance, origin: CFrame, toppled: boolean)
	local m = Build.model("Desk", parent)
	local base = origin
	if toppled then
		base = origin * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.new(0, -1.5, 0)
	end
	box(m, base * CFrame.new(0, 2.6, 0), Vector3.new(3, 0.25, 2), C.Wood, Enum.Material.Wood)
	box(m, base * CFrame.new(-1.3, 1.25, 0), Vector3.new(0.2, 2.5, 1.7), C.Metal, Enum.Material.Metal)
	box(m, base * CFrame.new(1.3, 1.25, 0), Vector3.new(0.2, 2.5, 1.7), C.Metal, Enum.Material.Metal)
	box(m, base * CFrame.new(0, 2.2, 0.6), Vector3.new(2.4, 0.5, 0.8), C.Metal, Enum.Material.Metal)
	if not toppled then
		box(m, origin * CFrame.new(0, 1.55, -2), Vector3.new(2, 0.25, 1.8), C.Wood, Enum.Material.Wood)
		box(m, origin * CFrame.new(0, 2.6, -2.85), Vector3.new(2, 1.9, 0.2), C.Wood, Enum.Material.Wood)
		box(
			m,
			origin * CFrame.new(0, 0.72, -2),
			Vector3.new(1.6, 1.45, 1.4),
			C.Metal,
			Enum.Material.Metal,
			{ Transparency = 0.6 }
		)
	end
	return m
end

-- Hollow hiding locker. Origin at floor center; door faces origin.LookVector.
local function locker(parent: Instance, origin: CFrame, hideable: boolean, color: Color3?, width: number?)
	local W, HT, D = width or 3, 7, 2.5
	local col = color or C.Locker
	local material = if color then Enum.Material.WoodPlanks else Enum.Material.Metal
	local m = Build.model(if hideable then "HideLocker" else "Locker", parent)
	local function rel(x, y, z)
		return origin * CFrame.new(x, y, z)
	end
	if not hideable then
		local body = box(m, rel(0, HT / 2, 0), Vector3.new(W - 0.06, HT, D), col, material, { Name = "LockerBody" })
		table.insert(data.PlainLockers, body)
		for i = 0, 2 do
			box(m, rel(0, 5.2 + i * 0.28, -D / 2 - 0.02), Vector3.new(W * 0.55, 0.1, 0.05), C.LockerDark)
		end
		box(m, rel(W / 2 - 0.45, 3.6, -D / 2 - 0.06), Vector3.new(0.14, 0.6, 0.12), C.Metal, Enum.Material.Metal)
		return m
	end

	box(m, rel(0, HT / 2, D / 2 - 0.08), Vector3.new(W, HT, 0.16), col, material)
	box(m, rel(-W / 2 + 0.08, HT / 2, 0), Vector3.new(0.16, HT, D), col, material)
	box(m, rel(W / 2 - 0.08, HT / 2, 0), Vector3.new(0.16, HT, D), col, material)
	box(m, rel(0, HT - 0.08, 0), Vector3.new(W, 0.16, D), col, material)
	box(m, rel(0, 0.15, 0), Vector3.new(W, 0.3, D), col, material)
	local door = Build.model("Door", m)
	local doorLower =
		box(door, rel(0, 2.3, -D / 2 + 0.06), Vector3.new(W - 0.04, 4.6, 0.12), col, material, { Name = "DoorLower" })
	box(door, rel(0, 6.2, -D / 2 + 0.06), Vector3.new(W - 0.04, 1.6, 0.12), col, material)
	for i = 0, 2 do
		box(door, rel(0, 4.72 + i * 0.25, -D / 2 + 0.06), Vector3.new(W - 0.04, 0.1, 0.12), col, material)
	end
	box(door, rel(W / 2 - 0.45, 3.6, -D / 2 - 0.04), Vector3.new(0.14, 0.6, 0.12), C.Metal, Enum.Material.Metal)

	local prompt = Build.new("ProximityPrompt", {
		ActionText = "Hide",
		ObjectText = if color then "Closet" else "Locker",
		KeyboardKeyCode = Enum.KeyCode.E,
		HoldDuration = 0,
		MaxActivationDistance = 5.5,
		RequiresLineOfSight = false,
		Style = Enum.ProximityPromptStyle.Default,
		Parent = doorLower,
	})
	CollectionService:AddTag(m, Config.Tags.Locker)
	m:SetAttribute("Occupied", false)

	local eye = Build.new("Attachment", { Name = "Eye", Parent = doorLower })
	eye.WorldCFrame = rel(0, 4.95, -D / 2 + 0.45)
	m.PrimaryPart = doorLower

	table.insert(data.Lockers, {
		Model = m,
		Prompt = prompt,
		Inside = rel(0, 0.3 + 3.05, 0.1),
		Exit = rel(0, 3.2, -D / 2 - 2.2),
		Eye = eye,
	})
	return m
end

local function chalkboard(parent: Instance, cf: CFrame, text: string)
	local frame = box(parent, cf, Vector3.new(17, 6.6, 0.3), C.DarkWood, Enum.Material.Wood)
	local board = box(
		parent,
		cf * CFrame.new(0, 0, -0.1),
		Vector3.new(16, 6, 0.2),
		C.Chalk,
		Enum.Material.Slate,
		{ Name = "Chalkboard" }
	)
	Build.label(board, text, {
		Font = Enum.Font.PermanentMarker,
		TextColor3 = Color3.fromRGB(214, 214, 204),
		TextTransparency = 0.12,
	})
	return frame
end

local function doorPlate(parent: Instance, cf: CFrame, text: string)
	local p =
		box(parent, cf, Vector3.new(4, 1, 0.15), Color3.fromRGB(40, 36, 30), Enum.Material.Wood, { CastShadow = false })
	Build.label(p, text, { Font = Enum.Font.SpecialElite, TextColor3 = Color3.fromRGB(210, 200, 170) })
end

local LOCKER_TINTS = {
	C.Locker,
	Color3.fromRGB(64, 80, 92),
	Color3.fromRGB(52, 68, 80),
	Color3.fromRGB(70, 78, 84),
	Color3.fromRGB(56, 70, 74),
	Color3.fromRGB(78, 62, 58),
}

-- Varies the paint (only the body colour, never the layout) of a corridor locker.
local function tintLocker(m: Instance)
	local tint = LOCKER_TINTS[deco:NextInteger(1, #LOCKER_TINTS)]
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local c = d.Color
			if
				math.abs(c.R - C.Locker.R) < 0.01
				and math.abs(c.G - C.Locker.G) < 0.01
				and math.abs(c.B - C.Locker.B) < 0.01
			then
				d.Color = tint
			end
		end
	end
end

-- Rubble under a hole in the roof: chunks of ceiling and roof, a snapped joist, insulation.
-- (cx, cz) is where the pile is centred; baseY lifts it onto whatever is below.
local function holeDebris(parent: Instance, cx: number, cz: number, baseY: number, spreadZ: number, joist: boolean)
	for _ = 1, 6 do
		decoBox(
			parent,
			at(
				cx + (deco:NextNumber() - 0.5) * 5,
				baseY + 0.15 + deco:NextNumber() * 0.2,
				cz + (deco:NextNumber() - 0.5) * spreadZ
			)
				* CFrame.Angles((deco:NextNumber() - 0.5) * 0.6, deco:NextNumber() * 6, (deco:NextNumber() - 0.5) * 0.6),
			Vector3.new(1 + deco:NextNumber() * 2.2, 0.35 + deco:NextNumber() * 0.4, 0.8 + deco:NextNumber() * 1.8),
			if deco:NextNumber() < 0.5 then C.Ceiling else Color3.fromRGB(40, 40, 42),
			if deco:NextNumber() < 0.5 then Enum.Material.Plaster else Enum.Material.Asphalt,
			{ Name = "Rubble", CastShadow = true }
		)
	end
	for _ = 1, 3 do
		decoBox(
			parent,
			at(cx + (deco:NextNumber() - 0.5) * 4, baseY + 0.2, cz + (deco:NextNumber() - 0.5) * spreadZ * 0.75)
				* CFrame.Angles(0, deco:NextNumber() * 6, 0),
			Vector3.new(1.4, 0.4, 1),
			Color3.fromRGB(176, 150, 96),
			Enum.Material.Fabric,
			{ Name = "Insulation" }
		)
	end
	if joist then
		decoBox(
			parent,
			at(cx + 1, baseY + 1.6, cz + 1.5) * CFrame.Angles(math.rad(28), math.rad(20), 0),
			Vector3.new(0.6, 0.9, 7),
			Color3.fromRGB(78, 60, 42),
			Enum.Material.Wood,
			{ Name = "Joist", CastShadow = true }
		)
	end
end

-- Room builders ---------------------------------------------------------------------

local function buildClassroom(parent: Instance, room, rng: Random)
	local cx = (room.min.X + room.max.X) / 2
	local minZ, maxZ = room.min.Y, room.max.Y
	chalkboard(parent, at(cx, 7, maxZ - 0.7), room.board)
	-- Teacher's desk.
	local td = box(
		parent,
		at(cx + 6, 1.6, maxZ - 9),
		Vector3.new(7, 3.2, 3.2),
		C.DarkWood,
		Enum.Material.Wood,
		{ Name = "TeacherDesk" }
	)
	addFuseSpawn(room.id, td.CFrame * CFrame.new(1.5, 1.85, 0))
	searchable(td, "Teacher's desk", room.id, { teacher = true })
	box(parent, at(cx + 6, 1.4, maxZ - 6), Vector3.new(2.2, 0.3, 2.2), C.Wood, Enum.Material.Wood)
	box(parent, at(cx + 6, 0.62, maxZ - 6), Vector3.new(0.45, 1.26, 0.45), C.Metal, Enum.Material.Metal)
	box(parent, at(cx + 6, 0.06, maxZ - 6), Vector3.new(1.6, 0.12, 1.6), C.Metal, Enum.Material.Metal)
	-- Apple on the desk, because of course.
	box(
		parent,
		at(cx + 4, 3.5, maxZ - 9),
		Vector3.new(0.6, 0.6, 0.6),
		Color3.fromRGB(120, 20, 20),
		Enum.Material.SmoothPlastic,
		{
			Shape = Enum.PartType.Ball,
		}
	)
	for col = -1.5, 1.5 do
		for row = 0, 3 do
			local x = cx + col * 8 + rand(rng, -0.6, 0.6)
			local z = minZ + 15 + row * 8 + rand(rng, -0.6, 0.6)
			local yaw = math.rad(rand(rng, -14, 14))
			local toppled = rng:NextNumber() < 0.15
			desk(parent, CFrame.new(x, FLOOR, z) * CFrame.Angles(0, yaw, 0), toppled)
			if not toppled and rng:NextNumber() < 0.12 then
				addFuseSpawn(room.id, CFrame.new(x, FLOOR + 2.95, z))
			end
		end
	end
	-- Supply closet you can hide in, and a bookshelf.
	locker(
		parent,
		CFrame.new(room.min.X + 2.4, FLOOR, maxZ - 14) * CFrame.Angles(0, -math.pi / 2, 0),
		true,
		C.Wood,
		3.6
	)
	local shelf = box(
		parent,
		at(room.max.X - 1.6, 3, maxZ - 10),
		Vector3.new(2, 6, 8),
		C.DarkWood,
		Enum.Material.Wood,
		{ Name = "SupplyShelf" }
	)
	addFuseSpawn(room.id, shelf.CFrame * CFrame.new(0, 3.2, 1.5))
	searchable(shelf, "Supply shelf", room.id)
	ceilingLight(parent, cx, minZ + 20, if rng:NextNumber() < 0.1 then "flicker" else nil, true)
	ceilingLight(parent, cx, (minZ + 20 + maxZ - 16) / 2, nil)
	ceilingLight(parent, cx, maxZ - 16, nil)
	-- Alphabet strip over the chalkboard and crayon drawings by the door.
	local strip = decoBox(
		parent,
		at(cx, 11.6, maxZ - 0.66),
		Vector3.new(24, 1.3, 0.05),
		Color3.fromRGB(200, 190, 160),
		Enum.Material.SmoothPlastic,
		{ Name = "AlphabetStrip" }
	)
	Build.label(strip, "Aa Bb Cc Dd Ee Ff Gg Hh Ii Jj Kk", {
		Font = Enum.Font.Cartoon,
		TextColor3 = Color3.fromRGB(60, 70, 140),
		PixelsPerStud = 20,
	})
	local drawings = { "MY FAMILY", "\u{2665} MOM", "MY NEW TEACHER", "MY DOG", "SUMMER", "HE IS SO TALL :)" }
	for k = 1, 4 do
		local x = room.min.X + 3 + k * 2.8
		local d = decoBox(
			parent,
			CFrame.new(x, FLOOR + 6.2 + (deco:NextNumber() - 0.5) * 0.8, minZ + 0.53)
				* CFrame.Angles(0, math.pi, (deco:NextNumber() - 0.5) * 0.2),
			Vector3.new(2.2, 1.7, 0.03),
			PAPER[deco:NextInteger(1, #PAPER)],
			Enum.Material.SmoothPlastic,
			{ Name = "Drawing" }
		)
		Build.label(d, drawings[deco:NextInteger(1, #drawings)], {
			Font = Enum.Font.PermanentMarker,
			TextColor3 = Color3.fromHSV(deco:NextNumber(), 0.7, 0.6),
			PixelsPerStud = 30,
		})
	end
	if room.id == "Class2B" then
		emergencyLight(parent, at(room.max.X - 0.5, 11.8, minZ + 30) * CFrame.Angles(0, math.pi / 2, 0))
	end
	addPatrol(cx, minZ + 40)
	addPatrol(cx - 10, maxZ - 6)
	table.insert(data.CoinSpawns, Vector3.new(cx + rand(rng, -14, 14), FLOOR + 1.2, rand(rng, minZ + 8, maxZ - 8)))
end

local function buildGym(parent: Instance, room, rng: Random)
	local minX, maxX, minZ, maxZ = room.min.X, room.max.X, room.min.Y, room.max.Y
	-- Bleachers against the north wall.
	for i = 1, 4 do
		local z0 = maxZ - 0.5 - 2.5 * (5 - i)
		box(
			parent,
			CFrame.new(0, FLOOR + 0.6 * i, z0 + 1.25),
			Vector3.new(66, 1.2 * i, 2.5),
			Color3.fromRGB(120, 86, 56),
			Enum.Material.WoodPlanks
		)
	end
	-- Hoops.
	for _, side in { -1, 1 } do
		local wallX = if side < 0 then minX + 0.7 else maxX - 0.7
		box(parent, at(wallX, 11, 40), Vector3.new(0.3, 4, 6.5), C.White, Enum.Material.SmoothPlastic)
		local rim = box(
			parent,
			at(wallX - side * 1.6, 9.6, 40),
			Vector3.new(0.15, 2.4, 2.4),
			Color3.fromRGB(200, 80, 20),
			Enum.Material.Metal
		)
		rim.Shape = Enum.PartType.Cylinder
		rim.CFrame = at(wallX - side * 1.6, 9.6, 40) * CFrame.Angles(0, 0, math.rad(90))
		box(parent, at(wallX - side * 0.6, 9.6, 40), Vector3.new(1, 0.2, 0.35), C.Metal, Enum.Material.Metal)
	end
	-- The "party": a circle of chairs, party hats and a rotten cake in the middle of the court.
	local center = Vector3.new(0, FLOOR, 38)
	box(
		parent,
		CFrame.new(center + Vector3.new(0, 1.4, 0)),
		Vector3.new(4, 2.8, 4),
		C.White,
		Enum.Material.Fabric,
		{ Name = "PartyTable" }
	)
	local cake = box(
		parent,
		CFrame.new(center + Vector3.new(0, 3.3, 0)),
		Vector3.new(1.2, 2.2, 2.2),
		Color3.fromRGB(90, 60, 70),
		Enum.Material.Sand
	)
	cake.Shape = Enum.PartType.Cylinder
	cake.CFrame = CFrame.new(center + Vector3.new(0, 3.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * 9, 0, math.sin(a) * 9)
		local cf = CFrame.lookAt(p, Vector3.new(center.X, p.Y, center.Z))
		if rng:NextNumber() < 0.25 then
			cf *= CFrame.new(0, 1, 0) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.new(0, -1, 0)
		end
		box(parent, cf * CFrame.new(0, 1.5, 0), Vector3.new(2, 0.25, 2), C.Metal, Enum.Material.Metal)
		box(parent, cf * CFrame.new(0, 2.6, 0.9), Vector3.new(2, 2, 0.2), C.Metal, Enum.Material.Metal)
		box(parent, cf * CFrame.new(-0.9, 0.75, 0), Vector3.new(0.15, 1.5, 1.8), C.Metal, Enum.Material.Metal)
		box(parent, cf * CFrame.new(0.9, 0.75, 0), Vector3.new(0.15, 1.5, 1.8), C.Metal, Enum.Material.Metal)
		-- Deflated balloon on the floor.
		local b = box(
			parent,
			CFrame.new(p + Vector3.new(rand(rng, -2, 2), 0.35, rand(rng, -2, 2))),
			Vector3.new(0.7, 0.7, 0.7),
			Color3.fromHSV(rng:NextNumber(), 0.6, 0.45),
			Enum.Material.SmoothPlastic
		)
		b.Shape = Enum.PartType.Ball
	end
	-- Gym mats and loose balls.
	for i = 1, 3 do
		box(
			parent,
			at(-30 + i * 4, 0.4 * i - 0.2, 14),
			Vector3.new(6, 0.4, 3.5),
			Color3.fromRGB(40, 60, 110),
			Enum.Material.Fabric
		)
	end
	for _ = 1, 7 do
		local ball = box(
			parent,
			at(rand(rng, minX + 6, maxX - 6), 0.9, rand(rng, minZ + 6, maxZ - 14)),
			Vector3.new(1.8, 1.8, 1.8),
			Color3.fromRGB(180, 80, 30),
			Enum.Material.Rubber
		)
		ball.Shape = Enum.PartType.Ball
	end
	local crate = box(parent, at(maxX - 5, 1.6, minZ + 6), Vector3.new(5, 3.2, 3), C.Wood, Enum.Material.WoodPlanks)
	addFuseSpawn(room.id, crate.CFrame * CFrame.new(0, 1.85, 0))
	searchable(crate, "Equipment crate", room.id)
	addFuseSpawn(room.id, CFrame.new(0, FLOOR + 5.1, maxZ - 3))
	locker(parent, CFrame.new(minX + 2.4, FLOOR, minZ + 8) * CFrame.Angles(0, -math.pi / 2, 0), true)
	locker(parent, CFrame.new(maxX - 2.4, FLOOR, minZ + 16) * CFrame.Angles(0, math.pi / 2, 0), true)
	for _, x in { -24, 24 } do
		for _, z in { 26, 52 } do
			ceilingLight(parent, x, z, if x > 0 and z > 40 then "broken" else nil, z < 40)
		end
	end
	ceilingLight(parent, 0, 26, nil)
	ceilingLight(parent, 0, 50, nil)
	for _, x in { -32, -12, 12, 32 } do
		box(
			parent,
			CFrame.new(x, CEIL_Y - 0.6, (minZ + maxZ) / 2),
			Vector3.new(0.7, 1.2, maxZ - minZ - 1),
			Color3.fromRGB(52, 54, 58),
			Enum.Material.Metal,
			{ Name = "RoofBeam", CanCollide = false, CanQuery = false }
		)
	end
	local hole = ROOF_HOLES[1]
	local hx, hz = (hole.x0 + hole.x1) / 2, (hole.z0 + hole.z1) / 2
	moonbeam(
		parent,
		Vector3.new(hx, CEIL_Y + 1.2, hz),
		MOON_TRAVEL,
		7.2,
		{ Angle = 30, Range = 48, Brightness = 1.6, Shadows = true }
	)
	-- Rubble on the bleachers under the hole (tier tops are 1.2 studs apart).
	for tier = 1, 3 do
		local tz = maxZ - 0.5 - 2.5 * (5 - tier) + 1.25
		holeDebris(parent, hx + (deco:NextNumber() - 0.5) * 3, tz, 1.2 * tier, 1.2, false)
	end
	-- A snapped joist dangling from the north edge of the hole.
	local j0, j1 = Vector3.new(hx + 2, CEIL_Y + 0.4, hole.z1), Vector3.new(hx - 1, CEIL_Y - 4.6, hole.z1 - 2.5)
	decoBox(
		parent,
		CFrame.lookAt((j0 + j1) / 2, j1),
		Vector3.new(0.6, 0.9, (j1 - j0).Magnitude),
		Color3.fromRGB(78, 60, 42),
		Enum.Material.Wood,
		{ Name = "Joist", CastShadow = true }
	)
	hangingTile(parent, hole.x0 - 2, hole.z0 - 2)
	hangingTile(parent, hole.x1 + 2, hole.z1 - 2)
	emergencyLight(parent, at(minX + 0.5, 11.8, 30) * CFrame.Angles(0, -math.pi / 2, 0))
	emergencyLight(parent, at(maxX - 0.5, 11.8, 56) * CFrame.Angles(0, math.pi / 2, 0))
	for _, x in { -20, 20 } do
		exitSign(parent, at(x, DOOR_H + 1.2, minZ + 0.63) * CFrame.Angles(0, math.pi, 0))
	end
	data.MonsterSpawn = Vector3.new(0, FLOOR + 4, 48)
	addPatrol(0, 24)
	addPatrol(-28, 50)
	addPatrol(28, 50)
	addPatrol(0, 52)
	table.insert(data.CoinSpawns, Vector3.new(rand(rng, -30, 30), FLOOR + 1.2, rand(rng, 14, 56)))
	table.insert(data.CoinSpawns, Vector3.new(rand(rng, -30, 30), FLOOR + 1.2, rand(rng, 14, 56)))
end

local function buildLibrary(parent: Instance, room, rng: Random)
	local minX, maxX = room.min.X, room.max.X
	local bookColors = {
		Color3.fromRGB(110, 30, 30),
		Color3.fromRGB(30, 60, 90),
		Color3.fromRGB(40, 80, 40),
		Color3.fromRGB(120, 100, 50),
		Color3.fromRGB(70, 40, 80),
		Color3.fromRGB(90, 70, 55),
	}
	for _, z in { 22, 32, 56, 65 } do
		for _, xr in { { minX + 4, minX + 18 }, { minX + 22, maxX - 4 } } do
			local cx = (xr[1] + xr[2]) / 2
			local len = xr[2] - xr[1]
			local shelf = box(
				parent,
				at(cx, 4, z),
				Vector3.new(len, 8, 1.6),
				C.DarkWood,
				Enum.Material.Wood,
				{ Name = "Bookshelf" }
			)
			for _, side in { -1, 1 } do
				for row = 0, 3 do
					box(
						parent,
						at(cx + rand(rng, -0.4, 0.4), 1.3 + row * 1.9, z + side * 0.62),
						Vector3.new(len - 1.2 - rand(rng, 0, 2), 1.3, 0.45),
						bookColors[rng:NextInteger(1, #bookColors)],
						Enum.Material.Fabric,
						{ CastShadow = false }
					)
				end
			end
			if rng:NextNumber() < 0.4 then
				addFuseSpawn(room.id, shelf.CFrame * CFrame.new(rand(rng, -3, 3), 4.2, 0))
			end
		end
	end
	-- Reading tables in the middle aisle.
	for _, x in { minX + 10, minX + 28 } do
		local t = box(parent, at(x, 2.5, 44), Vector3.new(8, 0.4, 4), C.Wood, Enum.Material.Wood)
		box(parent, at(x, 1.15, 44), Vector3.new(0.6, 2.3, 0.6), C.DarkWood, Enum.Material.Wood)
		addFuseSpawn(room.id, t.CFrame * CFrame.new(2, 0.4, 0))
	end
	-- Librarian's desk near the corridor door.
	searchable(
		box(
			parent,
			at(minX + 8, 1.7, 13),
			Vector3.new(9, 3.4, 3),
			C.DarkWood,
			Enum.Material.Wood,
			{ Name = "LibrarianDesk" }
		),
		"Librarian's desk",
		room.id,
		{ teacher = true }
	)
	locker(parent, CFrame.new(maxX - 2.4, FLOOR, 50) * CFrame.Angles(0, math.pi / 2, 0), true, C.DarkWood, 3.6)
	ceilingLight(parent, (minX + maxX) / 2, 27, nil, true)
	ceilingLight(parent, (minX + maxX) / 2, 43.5, nil)
	ceilingLight(parent, (minX + maxX) / 2, 60, nil)
	emergencyLight(parent, at(maxX - 0.5, 11.8, 40) * CFrame.Angles(0, math.pi / 2, 0))
	exitSign(parent, at(60, DOOR_H + 1.2, room.min.Y + 0.63) * CFrame.Angles(0, math.pi, 0))
	addPatrol((minX + maxX) / 2, 44)
	addPatrol(maxX - 6, 14)
	table.insert(data.CoinSpawns, Vector3.new(rand(rng, minX + 4, maxX - 4), FLOOR + 1.2, 27))
end

local function buildCafeteria(parent: Instance, room, rng: Random)
	for _, x in { 66, 84, 102 } do
		for _, z in { -28, -52 } do
			if rng:NextNumber() < 0.9 then
				local top = box(
					parent,
					at(x, 2.6, z),
					Vector3.new(4.5, 0.35, 15),
					Color3.fromRGB(150, 140, 110),
					Enum.Material.SmoothPlastic
				)
				box(parent, at(x, 1.2, z - 5), Vector3.new(3.5, 2.4, 0.4), C.Metal, Enum.Material.Metal)
				box(parent, at(x, 1.2, z + 5), Vector3.new(3.5, 2.4, 0.4), C.Metal, Enum.Material.Metal)
				for _, s in { -1, 1 } do
					box(
						parent,
						at(x + s * 3.4, 1.5, z),
						Vector3.new(1.4, 0.3, 15),
						Color3.fromRGB(90, 70, 50),
						Enum.Material.Wood
					)
					box(parent, at(x + s * 3.4, 0.7, z), Vector3.new(0.3, 1.4, 12), C.Metal, Enum.Material.Metal)
				end
				-- Trays with mold.
				for _ = 1, rng:NextInteger(1, 4) do
					box(
						parent,
						top.CFrame
							* CFrame.new(rand(rng, -1.4, 1.4), 0.25, rand(rng, -6, 6))
							* CFrame.Angles(0, rand(rng, -0.4, 0.4), 0),
						Vector3.new(1.6, 0.15, 1.1),
						Color3.fromRGB(70, 90, 70),
						Enum.Material.Plastic
					)
				end
				if rng:NextNumber() < 0.35 then
					addFuseSpawn(room.id, top.CFrame * CFrame.new(0, 0.4, rand(rng, -5, 5)))
				end
			end
		end
	end
	-- Serving counter on the south wall.
	local counter = box(
		parent,
		at(86, 1.8, -68),
		Vector3.new(50, 3.6, 4),
		Color3.fromRGB(110, 112, 116),
		Enum.Material.DiamondPlate
	)
	box(parent, at(86, 5.5, -69.6), Vector3.new(50, 0.3, 1), C.Metal, Enum.Material.Metal)
	for _, dx in { -24, -8, 8, 24 } do
		box(parent, at(86 + dx, 4.5, -69.6), Vector3.new(0.2, 1.9, 0.2), C.Metal, Enum.Material.Metal)
	end
	addFuseSpawn(room.id, counter.CFrame * CFrame.new(-18, 1.95, 0))
	searchable(counter, "Kitchen cupboards", room.id)
	-- Vending machine (lights up when the power comes back).
	local vend = box(
		parent,
		at(116.5, 4, -14),
		Vector3.new(4, 8, 3.5),
		Color3.fromRGB(120, 20, 24),
		Enum.Material.Metal,
		{ Name = "Vending" }
	)
	searchable(vend, "Vending machine", room.id, { time = 1.2 })
	local glass = box(
		parent,
		vend.CFrame * CFrame.new(-2.05, 0.8, 0),
		Vector3.new(0.1, 4.5, 2.6),
		Color3.fromRGB(60, 80, 90),
		Enum.Material.Glass,
		{ Transparency = 0.2, Name = "VendingGlass", CastShadow = false }
	)
	CollectionService:AddTag(glass, "PoweredGlow")
	local vendLight = Build.new("PointLight", {
		Name = "PoweredLight",
		Color = Color3.fromRGB(150, 200, 255),
		Range = 12,
		Brightness = 0.9,
		Shadows = false,
		Enabled = false,
		Parent = glass,
	})
	CollectionService:AddTag(vendLight, "PoweredLight")
	emergencyLight(parent, at(MAX_X - 0.6, 11.8, -30) * CFrame.Angles(0, math.pi / 2, 0))
	exitSign(parent, at(72, DOOR_H + 1.2, -8.63))
	locker(parent, CFrame.new(118, FLOOR, -40) * CFrame.Angles(0, math.pi / 2, 0), true)
	locker(parent, CFrame.new(118, FLOOR, -44) * CFrame.Angles(0, math.pi / 2, 0), false)
	for _, x in { 66, 102 } do
		for _, z in { -24, -52 } do
			ceilingLight(parent, x, z, nil, z == -24)
		end
	end
	addPatrol(75, -40)
	addPatrol(110, -24)
	addPatrol(95, -60)
	for _ = 1, 2 do
		table.insert(data.CoinSpawns, Vector3.new(rand(rng, 56, 116), FLOOR + 1.2, rand(rng, -64, -14)))
	end
end

local function buildRestroom(parent: Instance, room, rng: Random)
	local minX, minZ = room.min.X, room.min.Y
	-- Stalls along the south wall.
	for k = 0, 4 do
		local x = minX + 1 + k * 5.5
		box(
			parent,
			at(x, 4.3, minZ + 4.5),
			Vector3.new(0.25, 6.6, 8),
			Color3.fromRGB(90, 110, 120),
			Enum.Material.Metal
		)
		if k < 4 then
			local open = rng:NextNumber() < 0.6
			local doorCF = at(x + 2.75, 4.3, minZ + 8.5)
			if open then
				doorCF = at(x + 0.3, 4.3, minZ + 8.5) * CFrame.Angles(0, math.rad(-70), 0) * CFrame.new(2.5, 0, 0)
			end
			box(parent, doorCF, Vector3.new(5.1, 6.6, 0.2), Color3.fromRGB(90, 110, 120), Enum.Material.Metal)
			box(parent, at(x + 2.75, 1.2, minZ + 2), Vector3.new(1.8, 2.4, 2.4), C.White, Enum.Material.SmoothPlastic)
			box(parent, at(x + 2.75, 3, minZ + 0.9), Vector3.new(1.8, 2, 0.8), C.White, Enum.Material.SmoothPlastic)
		end
	end
	-- Sinks and the mirror.
	box(parent, at(minX + 1.6, 3, -36), Vector3.new(2.6, 0.6, 22), C.White, Enum.Material.Marble)
	local mirror = box(
		parent,
		at(minX + 0.62, 7.5, -36),
		Vector3.new(0.15, 4, 20),
		Color3.fromRGB(150, 160, 170),
		Enum.Material.Glass,
		{ Reflectance = 0.45, Name = "Mirror" }
	)
	local gui = Build.label(mirror, "I SEE YOU", {
		Face = Enum.NormalId.Right,
		Font = Enum.Font.Creepster,
		TextColor3 = Color3.fromRGB(150, 10, 10),
	})
	gui.LightInfluence = 1
	addFuseSpawn(room.id, at(minX + 1.6, 3.5, -30))
	locker(
		parent,
		CFrame.new(room.max.X - 2.4, FLOOR, -30) * CFrame.Angles(0, math.pi / 2, 0),
		true,
		Color3.fromRGB(90, 110, 120)
	)
	ceilingLight(parent, -64, -20, nil)
	ceilingLight(parent, -64, -40, nil, true)
	ceilingLight(parent, -64, -60, nil)
	addPatrol(-64, -40)
end

local function buildMusic(parent: Instance, room, rng: Random)
	local cx = (room.min.X + room.max.X) / 2
	-- Piano.
	local piano = box(
		parent,
		at(-40, 2.2, -64),
		Vector3.new(7, 4.4, 2.6),
		C.Black,
		Enum.Material.SmoothPlastic,
		{ Reflectance = 0.1 }
	)
	box(parent, at(-40, 2.6, -62.4), Vector3.new(6.2, 0.2, 0.9), C.White, Enum.Material.SmoothPlastic)
	addFuseSpawn(room.id, piano.CFrame * CFrame.new(1.5, 2.35, 0))
	searchable(piano, "Piano", room.id)
	-- Chairs in arcs facing the conductor stand.
	for ring = 1, 2 do
		for i = -3, 3 do
			local a = math.rad(i * 18)
			local r = 10 + ring * 5
			local p = Vector3.new(cx + math.sin(a) * r, FLOOR, -60 + math.cos(a) * r)
			local cf = CFrame.lookAt(p, Vector3.new(cx, FLOOR, -60))
			if rng:NextNumber() < 0.8 then
				box(parent, cf * CFrame.new(0, 1.5, 0), Vector3.new(2, 0.25, 2), C.Metal, Enum.Material.Metal)
				box(parent, cf * CFrame.new(0, 2.6, 0.95), Vector3.new(2, 2, 0.2), C.Metal, Enum.Material.Metal)
				for _, lx in { -0.9, 0.9 } do
					box(parent, cf * CFrame.new(lx, 0.7, 0), Vector3.new(0.15, 1.42, 1.8), C.Metal, Enum.Material.Metal)
				end
			end
		end
	end
	-- Drum.
	local drum = box(
		parent,
		at(-14, 1.4, -66),
		Vector3.new(2.8, 2.8, 2.8),
		Color3.fromRGB(140, 30, 30),
		Enum.Material.SmoothPlastic
	)
	drum.Shape = Enum.PartType.Cylinder
	drum.CFrame = at(-14, 1.4, -66) * CFrame.Angles(0, 0, math.rad(90))
	locker(parent, CFrame.new(room.min.X + 2.4, FLOOR, -20) * CFrame.Angles(0, -math.pi / 2, 0), true, C.Wood, 3.6)
	ceilingLight(parent, cx, -20, nil)
	ceilingLight(parent, cx, -40, nil, true)
	ceilingLight(parent, cx, -60, nil)
	addPatrol(cx, -40)
	addPatrol(cx, -64)
	table.insert(data.CoinSpawns, Vector3.new(rand(rng, -44, -12), FLOOR + 1.2, rand(rng, -66, -14)))
end

local function buildGenerator(parent: Instance, room, rng: Random)
	local gen = Build.model("Generator", parent)
	-- A beaten-up portable industrial generator on a steel skid: frame, fuel tank, finned
	-- engine, alternator drum, control panel, muffler + exhaust stack, pull-start and wheels.
	local CX, CZ = -100, -44
	local steel = Color3.fromRGB(46, 47, 50)
	local yellow = Color3.fromRGB(196, 150, 28)
	local function cyl(
		cf: CFrame,
		len: number,
		dia: number,
		color: Color3,
		mat: Enum.Material,
		props: { [string]: any }?
	)
		local part = box(gen, cf, Vector3.new(len, dia, dia), color, mat, props)
		part.Shape = Enum.PartType.Cylinder
		return part
	end
	-- Skid + caution-striped base plate.
	box(gen, at(CX, 0.25, CZ), Vector3.new(11.6, 0.5, 6.4), steel, Enum.Material.DiamondPlate)
	for i = 0, 5 do
		box(
			gen,
			at(CX - 5.2 + i * 2.08, 0.52, CZ + 3.21) * CFrame.Angles(0, 0, math.rad(35)),
			Vector3.new(0.6, 0.04, 0.02),
			Color3.fromRGB(20, 20, 20),
			Enum.Material.SmoothPlastic,
			{ CanCollide = false }
		)
	end
	-- Engine block (named Body: the hum light + objective position use it).
	local body = box(
		gen,
		at(CX + 1, 2.6, CZ),
		Vector3.new(5, 3.8, 4.4),
		Color3.fromRGB(58, 60, 62),
		Enum.Material.Metal,
		{ Name = "Body" }
	)
	for i = 0, 6 do
		box(
			gen,
			at(CX + 1, 4.6, CZ - 1.8 + i * 0.6),
			Vector3.new(4.6, 0.35, 0.12),
			Color3.fromRGB(72, 74, 76),
			Enum.Material.Metal
		)
	end
	-- Alternator drum on the west end, with a faded label band.
	local alt = cyl(at(CX - 3.4, 2.6, CZ), 3.6, 3.6, Color3.fromRGB(150, 116, 30), Enum.Material.Metal)
	cyl(alt.CFrame * CFrame.new(-1.85, 0, 0), 0.15, 3.0, steel, Enum.Material.Metal)
	-- Fuel tank across the top.
	local tank = box(gen, at(CX - 0.5, 5.7, CZ), Vector3.new(8.4, 1.8, 4), yellow, Enum.Material.Metal)
	cyl(
		tank.CFrame * CFrame.new(-1.8, 1.0, 0.8) * CFrame.Angles(0, 0, math.rad(90)),
		0.35,
		0.8,
		Color3.fromRGB(30, 30, 30),
		Enum.Material.Metal
	)
	local warn = box(
		gen,
		tank.CFrame * CFrame.new(1.4, 0, 2.01) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(3.6, 1, 0.05),
		Color3.fromRGB(230, 190, 40),
		Enum.Material.SmoothPlastic
	)
	Build.label(
		warn,
		"⚠ DANGER · HIGH VOLTAGE",
		{ Font = Enum.Font.GothamBlack, TextColor3 = Color3.fromRGB(20, 20, 20) }
	)
	-- Steel roll frame.
	for _, x in { -5.4, 5.4 } do
		for _, z in { -3, 3 } do
			box(gen, at(CX + x, 3.4, CZ + z), Vector3.new(0.35, 6.4, 0.35), steel, Enum.Material.Metal)
		end
		box(gen, at(CX + x, 6.6, CZ), Vector3.new(0.35, 0.35, 6.35), steel, Enum.Material.Metal)
	end
	for _, z in { -3, 3 } do
		box(gen, at(CX, 6.6, CZ + z), Vector3.new(11.15, 0.35, 0.35), steel, Enum.Material.Metal)
	end
	-- Control panel facing the corridor (+Z) with gauges and the status light.
	local panel = box(
		gen,
		at(CX - 3.2, 3, CZ + 3.05),
		Vector3.new(3.4, 2.6, 0.25),
		Color3.fromRGB(28, 28, 30),
		Enum.Material.Metal
	)
	for i = 0, 1 do
		local g = cyl(
			panel.CFrame * CFrame.new(-0.7 + i * 1.3, 0.35, 0.15) * CFrame.Angles(0, math.rad(90), 0),
			0.08,
			0.8,
			Color3.fromRGB(220, 215, 190),
			Enum.Material.SmoothPlastic
		)
		box(
			gen,
			g.CFrame * CFrame.new(-0.05, 0.12, 0) * CFrame.Angles(0, 0, 0),
			Vector3.new(0.02, 0.3, 0.04),
			Color3.fromRGB(160, 20, 20),
			Enum.Material.SmoothPlastic,
			{ CanCollide = false }
		)
	end
	local status = box(
		gen,
		panel.CFrame * CFrame.new(0.9, -0.6, 0.15),
		Vector3.new(0.4, 0.4, 0.1),
		Color3.fromRGB(120, 0, 0),
		Enum.Material.Neon,
		{ Name = "StatusLight" }
	)
	box(
		gen,
		panel.CFrame * CFrame.new(-0.4, -0.65, 0.17),
		Vector3.new(0.7, 0.3, 0.12),
		Color3.fromRGB(150, 20, 20),
		Enum.Material.SmoothPlastic
	)
	-- The panel stands on a post bolted to the skid.
	box(gen, at(CX - 3.2, 1.08, CZ + 3.05), Vector3.new(0.4, 1.25, 0.25), steel, Enum.Material.Metal)
	-- Choke lever on the alternator end (west): somebody has to hold it while the cord is pulled.
	box(gen, at(CX - 5.38, 2.6, CZ), Vector3.new(0.2, 0.9, 0.9), steel, Enum.Material.Metal)
	local choke = box(
		gen,
		at(CX - 5.55, 3.15, CZ) * CFrame.Angles(math.rad(-20), 0, 0),
		Vector3.new(0.18, 1.4, 0.18),
		Color3.fromRGB(150, 20, 20),
		Enum.Material.Metal,
		{ Name = "Choke" }
	)
	local chokeKnob = box(
		gen,
		choke.CFrame * CFrame.new(0, 0.72, 0),
		Vector3.new(0.34, 0.34, 0.34),
		Color3.fromRGB(20, 20, 20),
		Enum.Material.Rubber,
		{ Shape = Enum.PartType.Ball, CanCollide = false }
	)
	local chokeLabel = box(
		gen,
		at(CX - 5.5, 2.6, CZ + 0.85) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(0.9, 0.3, 0.04),
		Color3.fromRGB(200, 190, 150),
		Enum.Material.SmoothPlastic,
		{ CanCollide = false }
	)
	Build.label(chokeLabel, "CHOKE", { Font = Enum.Font.GothamBlack, TextColor3 = Color3.fromRGB(30, 30, 30) })
	-- Muffler + exhaust stack up to the ceiling.
	cyl(at(CX + 2.2, 5.0, CZ - 2.6), 3.4, 1.1, Color3.fromRGB(70, 56, 46), Enum.Material.CorrodedMetal)
	local exhaust = cyl(
		at(CX + 3.7, 9.8, CZ - 2.6) * CFrame.Angles(0, 0, math.rad(90)),
		9.4,
		0.7,
		Color3.fromRGB(56, 48, 42),
		Enum.Material.CorrodedMetal,
		{ Name = "Exhaust" }
	)
	-- Wheels.
	for _, z in { -3.4, 3.4 } do
		cyl(
			at(CX + 4.2, 0.9, CZ + z) * CFrame.Angles(0, math.rad(90), 0),
			0.5,
			1.8,
			Color3.fromRGB(22, 22, 22),
			Enum.Material.Rubber
		)
	end
	-- Pull-start: recoil housing on the east face + T-handle (the prompt lives on it).
	cyl(at(CX + 3.65, 2.6, CZ), 0.4, 2.2, Color3.fromRGB(150, 20, 20), Enum.Material.Metal)
	box(
		gen,
		at(CX + 4.3, 2.75, CZ),
		Vector3.new(1.2, 0.06, 0.06),
		Color3.fromRGB(200, 200, 190),
		Enum.Material.Fabric,
		{ CanCollide = false }
	)
	local handle = box(
		gen,
		at(CX + 4.95, 2.75, CZ),
		Vector3.new(0.3, 0.3, 1.4),
		C.Black,
		Enum.Material.Rubber,
		{ Name = "PullCord" }
	)
	local prompt = Build.new("ProximityPrompt", {
		ActionText = "Pull Cord",
		ObjectText = "Generator",
		HoldDuration = 0.8,
		MaxActivationDistance = 9,
		RequiresLineOfSight = false,
		Enabled = false,
		Parent = handle,
	})
	local smoke = Build.new("Smoke", {
		Enabled = false,
		Opacity = 0.15,
		RiseVelocity = 3,
		Size = 2,
		Color = Color3.fromRGB(60, 60, 60),
		Parent = exhaust,
	})
	local hum = Build.new(
		"PointLight",
		{ Color = Color3.fromRGB(255, 190, 90), Range = 14, Brightness = 0.9, Enabled = false, Parent = body }
	)

	-- Fuse box on the west wall: one slot per fuse the difficulty needs (up to 4).
	local fb = Build.model("FuseBox", parent)
	local fbCF = at(MIN_X + 0.95, 5.5, -26) * CFrame.Angles(0, -math.pi / 2, 0)
	local fbBody =
		box(fb, fbCF, Vector3.new(7, 4.4, 0.9), Color3.fromRGB(70, 74, 72), Enum.Material.Metal, { Name = "Body" })
	local sign = box(
		fb,
		fbCF * CFrame.new(0, 2.8, -0.2),
		Vector3.new(5, 0.9, 0.1),
		Color3.fromRGB(180, 150, 30),
		Enum.Material.SmoothPlastic
	)
	Build.label(sign, "⚡ FUSES ⚡", { Font = Enum.Font.GothamBlack, TextColor3 = Color3.fromRGB(20, 20, 20) })
	local slots = {}
	for i = 1, 4 do
		local x = -2.4 + (i - 1) * 1.6
		box(
			fb,
			fbCF * CFrame.new(x, 0, -0.47),
			Vector3.new(0.9, 2.6, 0.08),
			Color3.fromRGB(14, 14, 14),
			Enum.Material.SmoothPlastic,
			{ Name = "Slot" .. i }
		)
		local fuse = box(
			fb,
			fbCF * CFrame.new(x, 0, -0.56),
			Vector3.new(0.6, 2.2, 0.3),
			Color3.fromRGB(255, 140, 30),
			Enum.Material.Neon,
			{
				Name = "Fuse" .. i,
				Transparency = 1,
				CastShadow = false,
			}
		)
		slots[i] = fuse
	end
	local fbPrompt = Build.new("ProximityPrompt", {
		ActionText = "Insert Fuse",
		ObjectText = "Fuse Box",
		HoldDuration = 0.6,
		MaxActivationDistance = 8,
		RequiresLineOfSight = false,
		Parent = fbBody,
	})

	-- Boiler + pipes for atmosphere.
	local boiler =
		box(parent, at(-111, 6, -63), Vector3.new(12, 9, 9), Color3.fromRGB(70, 54, 46), Enum.Material.CorrodedMetal)
	boiler.Shape = Enum.PartType.Cylinder
	boiler.CFrame = at(-111, 6, -63) * CFrame.Angles(0, 0, math.rad(90))
	for i = 0, 2 do
		local pipe = box(
			parent,
			at(-100, H - 1.2 - i * 0.9, -40 + i * 2),
			Vector3.new(38, 0.7, 0.7),
			Color3.fromRGB(80, 64, 52),
			Enum.Material.CorrodedMetal
		)
		pipe.Shape = Enum.PartType.Cylinder
		-- Hung from the ceiling on rods.
		for _, hx in { -114, -100, -86 } do
			local y0 = H - 1.2 - i * 0.9
			box(
				parent,
				at(hx, (y0 + H + 0.3) / 2, -40 + i * 2),
				Vector3.new(0.12, H + 0.3 - y0, 0.12),
				C.Metal,
				Enum.Material.Metal
			)
		end
	end
	for _ = 1, 3 do
		box(
			parent,
			at(rand(rng, -116, -86), 0.03, rand(rng, -66, -14)),
			Vector3.new(rand(rng, 3, 7), 0.05, rand(rng, 3, 7)),
			Color3.fromRGB(20, 22, 24),
			Enum.Material.Glass,
			{ Reflectance = 0.35, CanCollide = false, CastShadow = false }
		)
	end
	local crate =
		box(parent, at(-84, 1.5, -66), Vector3.new(4, 3, 4), C.Wood, Enum.Material.WoodPlanks, { Name = "BoilerCrate" })
	addFuseSpawn(room.id, at(-84, 3.2, -66))
	searchable(crate, "Crate", room.id, { locked = "Boiler" })
	locker(parent, CFrame.new(-82.4, FLOOR, -22) * CFrame.Angles(0, math.pi / 2, 0), true)
	ceilingLight(parent, -100, -24, nil, true)
	ceilingLight(parent, -100, -58, "flicker")
	emergencyLight(parent, at(-80.5, 11.8, -50) * CFrame.Angles(0, math.pi / 2, 0))
	exitSign(parent, at(-100, DOOR_H + 1.2, -8.63))
	addPatrol(-92, -24)
	addPatrol(-108, -50)

	data.Generator = {
		Model = gen,
		Choke = choke,
		ChokeKnob = chokeKnob,
		Prompt = prompt,
		Status = status,
		Smoke = smoke,
		Hum = hum,
		Position = body.Position,
	}
	data.FuseBox = { Model = fb, Prompt = fbPrompt, Slots = slots, Position = fbBody.Position }
end

local function buildOffice(parent: Instance, room, rng: Random)
	-- Reception counter.
	local reception = box(
		parent,
		at(19, 1.9, -30),
		Vector3.new(16, 3.8, 2.2),
		C.DarkWood,
		Enum.Material.Wood,
		{ Name = "ReceptionDesk" }
	)
	box(parent, at(19, 3.9, -30), Vector3.new(16.6, 0.25, 2.8), C.Wood, Enum.Material.Wood)
	searchable(reception, "Reception desk", room.id, { teacher = true })
	-- Filing cabinets.
	for i = 0, 3 do
		local cab = box(
			parent,
			at(46.4, 2.6, -12 - i * 2.6),
			Vector3.new(2.2, 5.2, 2.4),
			Color3.fromRGB(96, 100, 96),
			Enum.Material.Metal,
			{ Name = "FilingCabinet" }
		)
		if i == 2 then
			addFuseSpawn(room.id, cab.CFrame * CFrame.new(0, 2.75, 0))
		end
		if i % 2 == 0 then
			searchable(cab, "Filing cabinet", room.id)
		end
	end
	searchable(
		box(parent, at(36, 1.4, -24), Vector3.new(6, 2.8, 3), C.Wood, Enum.Material.Wood, { Name = "OfficeDesk" }),
		"Secretary's desk",
		room.id,
		{ teacher = true }
	)
	-- Water cooler.
	local jug = box(
		parent,
		at(11.5, 4.6, -12),
		Vector3.new(1.6, 1.6, 1.6),
		Color3.fromRGB(80, 120, 160),
		Enum.Material.Glass,
		{ Transparency = 0.4 }
	)
	jug.Shape = Enum.PartType.Ball
	box(parent, at(11.5, 1.9, -12), Vector3.new(1.6, 3.8, 1.6), C.White, Enum.Material.SmoothPlastic)
	locker(parent, CFrame.new(46, FLOOR, -40) * CFrame.Angles(0, math.pi / 2, 0), true, C.DarkWood, 3.6)

	-- Principal's office (south of the partition at z = -46).
	doorPlate(parent, at(30, DOOR_H + 1, -45.4), "PRINCIPAL")
	local pdesk = box(
		parent,
		at(28, 1.7, -62),
		Vector3.new(10, 3.4, 4),
		C.DarkWood,
		Enum.Material.Wood,
		{ Name = "PrincipalDesk" }
	)
	box(parent, at(28, 1.4, -66), Vector3.new(2.6, 2.8, 2.6), Color3.fromRGB(60, 20, 20), Enum.Material.Leather)
	local bookcase =
		box(parent, at(46.4, 4, -62), Vector3.new(2, 8, 10), C.DarkWood, Enum.Material.Wood, { Name = "Bookcase" })
	searchable(pdesk, "Principal's desk", room.id, { locked = "Principal" })
	searchable(bookcase, "Bookcase", room.id, { locked = "Principal" })
	local phone = Build.model("Phone", parent)
	-- Old rotary desk phone: sloped body, rotary dial, cradled handset, coiled cord.
	local phoneRed = Color3.fromRGB(128, 18, 18)
	local base = box(
		phone,
		pdesk.CFrame * CFrame.new(-2.5, 1.95, -0.4),
		Vector3.new(1.6, 0.5, 1.3),
		phoneRed,
		Enum.Material.SmoothPlastic,
		{ Name = "Base" }
	)
	box(
		phone,
		base.CFrame * CFrame.new(0, 0.32, 0.12) * CFrame.Angles(math.rad(-18), 0, 0),
		Vector3.new(1.4, 0.3, 1.0),
		phoneRed,
		Enum.Material.SmoothPlastic
	)
	local dial = box(
		phone,
		base.CFrame * CFrame.new(0, 0.5, 0.28) * CFrame.Angles(math.rad(-18), 0, math.rad(90)),
		Vector3.new(0.06, 0.78, 0.78),
		Color3.fromRGB(230, 225, 210),
		Enum.Material.SmoothPlastic
	)
	dial.Shape = Enum.PartType.Cylinder
	local hub = box(
		phone,
		dial.CFrame * CFrame.new(0.04, 0, 0),
		Vector3.new(0.05, 0.32, 0.32),
		phoneRed,
		Enum.Material.SmoothPlastic
	)
	hub.Shape = Enum.PartType.Cylinder
	-- Handset resting across the cradle: grip + earpiece + mouthpiece.
	local handset = box(
		phone,
		base.CFrame * CFrame.new(0, 0.62, -0.32),
		Vector3.new(1.9, 0.22, 0.32),
		phoneRed:Lerp(Color3.new(0, 0, 0), 0.15),
		Enum.Material.SmoothPlastic,
		{ Name = "Handset" }
	)
	for _, x in { -0.85, 0.85 } do
		local cup = box(
			phone,
			handset.CFrame * CFrame.new(x, -0.12, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Vector3.new(0.3, 0.46, 0.46),
			phoneRed:Lerp(Color3.new(0, 0, 0), 0.15),
			Enum.Material.SmoothPlastic
		)
		cup.Shape = Enum.PartType.Cylinder
	end
	-- Coiled cord hanging off the side of the desk.
	for i = 0, 6 do
		local ring = box(
			phone,
			base.CFrame * CFrame.new(-0.95 - i * 0.04, -0.05 - i * 0.22, 0.2) * CFrame.Angles(0, 0, math.rad(90)),
			Vector3.new(0.12, 0.2, 0.2),
			Color3.fromRGB(70, 12, 12),
			Enum.Material.SmoothPlastic,
			{ CanCollide = false }
		)
		ring.Shape = Enum.PartType.Cylinder
	end
	local light = box(
		phone,
		base.CFrame * CFrame.new(0.6, 0.26, -0.5),
		Vector3.new(0.18, 0.08, 0.18),
		Color3.fromRGB(30, 30, 30),
		Enum.Material.Neon,
		{ Name = "Light" }
	)
	local phonePrompt = Build.new("ProximityPrompt", {
		ActionText = "Call for Help",
		ObjectText = "Phone",
		HoldDuration = 2.5,
		MaxActivationDistance = 7,
		RequiresLineOfSight = false,
		Enabled = false,
		Parent = base,
	})
	addFuseSpawn(room.id, pdesk.CFrame * CFrame.new(3, 1.95, 0))
	ceilingLight(parent, 28, -24, nil, true)
	ceilingLight(parent, 28, -58, nil)
	emergencyLight(parent, at(47.5, 11.8, -22) * CFrame.Angles(0, math.pi / 2, 0))
	exitSign(parent, at(28, DOOR_H + 1.2, -8.63))
	addPatrol(28, -36)
	addPatrol(22, -58)
	table.insert(data.CoinSpawns, Vector3.new(rand(rng, 12, 44), FLOOR + 1.2, rand(rng, -44, -12)))
	data.Phone = { Model = phone, Prompt = phonePrompt, Light = light, Position = base.Position }
end

local function buildEntrance(parent: Instance, _room, _rng: Random)
	-- Trophy case against the east wall.
	box(parent, at(6.6, 3.5, -38), Vector3.new(2.2, 7, 12), C.DarkWood, Enum.Material.Wood)
	box(
		parent,
		at(5.45, 4, -38),
		Vector3.new(0.1, 5, 11),
		Color3.fromRGB(60, 70, 80),
		Enum.Material.Glass,
		{ Transparency = 0.6, CastShadow = false }
	)
	for i = -2, 2 do
		local t = box(
			parent,
			at(6.5, 4 + (i % 2), -38 + i * 2),
			Vector3.new(0.8, 1.4, 0.8),
			Color3.fromRGB(160, 130, 40),
			Enum.Material.Foil
		)
		t.Shape = Enum.PartType.Cylinder
		t.CFrame = at(6.5, 4 + (i % 2), -38 + i * 2) * CFrame.Angles(0, 0, math.rad(90))
	end
	-- Torn welcome banner.
	local banner = box(
		parent,
		at(0, 11, -58) * CFrame.Angles(0, 0, math.rad(6)),
		Vector3.new(15.4, 2.4, 0.1),
		Color3.fromRGB(170, 160, 120),
		Enum.Material.Fabric,
		{ CanCollide = false }
	)
	Build.label(
		banner,
		"WELCOME BACK STUDENTS!",
		{ Font = Enum.Font.Cartoon, TextColor3 = Color3.fromRGB(120, 30, 30) }
	)
	-- Missing posters board.
	local board =
		box(parent, at(-7.35, 6, -30), Vector3.new(0.2, 4, 7), Color3.fromRGB(150, 110, 70), Enum.Material.Cardboard)
	Build.label(board, "MISSING\n\nHAVE YOU SEEN OUR STUDENTS?\nLast seen: the end-of-year party, school gym.", {
		Face = Enum.NormalId.Right,
		Font = Enum.Font.SpecialElite,
		TextColor3 = Color3.fromRGB(30, 20, 14),
	})
	for _, z in { -24, -44, -64 } do
		ceilingLight(parent, 0, z, nil, z == -24)
	end
	exitSign(parent, at(0, DOOR_H + 1.2, MIN_Z + 0.85) * CFrame.Angles(0, math.pi, 0))
	emergencyLight(parent, at(-7.5, 11.8, -62) * CFrame.Angles(0, -math.pi / 2, 0))
	-- Dead leaves blown in through the broken front doors.
	for _ = 1, 26 do
		local spread = deco:NextNumber()
		decoBox(
			parent,
			at((deco:NextNumber() - 0.5) * (6 + spread * 8), 0.02, MIN_Z + 1 + spread * 16)
				* CFrame.Angles(0, deco:NextNumber() * 6.28, (deco:NextNumber() - 0.5) * 0.3),
			Vector3.new(0.55, 0.03, 0.4),
			Color3.fromHSV(0.05 + deco:NextNumber() * 0.07, 0.6, 0.25 + deco:NextNumber() * 0.2),
			Enum.Material.Fabric,
			{ Name = "Leaf" }
		)
	end
	addPatrol(0, -40)
	addPatrol(0, -64)
end

local function buildCorridor(parent: Instance, rng: Random)
	-- Lockers on both corridor walls, leaving gaps at doors and the entrance hall.
	local function nearDoor(x: number, doors): boolean
		for _, d in doors do
			if math.abs(x - d[1]) < d[2] / 2 + 2.2 then
				return true
			end
		end
		return false
	end
	local northDoors = WALLS[1].doors
	local southDoors = { table.unpack(WALLS[2].doors) }
	for _, d in WALLS[3].doors do
		table.insert(southDoors, d)
	end
	table.insert(southDoors, { 0, 16 })

	local count = 0
	for _, side in { 1, -1 } do
		local wallZ = 8 * side
		local doors = if side > 0 then northDoors else southDoors
		local x = -113.5
		while x <= 113.5 do
			if not nearDoor(x, doors) then
				count += 1
				-- Every few lockers leave a gap so the row reads as banks of lockers.
				if count % 7 ~= 0 then
					local cf = CFrame.new(x, FLOOR, wallZ - side * 1.8)
					if side < 0 then
						cf *= CFrame.Angles(0, math.pi, 0)
					end
					local m = locker(parent, cf, rng:NextNumber() < 0.3, nil, nil)
					tintLocker(m)
				end
			end
			x += 3.05
		end
	end
	-- Corridor ceiling lights.
	for i = -5, 5 do
		local mode = nil
		if i == -3 then
			mode = "flicker" -- one failing tube in the corridor; more than that just distracts
		elseif i == 1 then
			mode = "broken"
		end
		ceilingLight(parent, i * 21, 0, mode, i % 4 == 0)
		addPatrol(i * 21, 0)
	end
	-- Battery emergency lights: the only light before the power returns.
	emergencyLight(parent, at(-84, 11.8, 7.5))
	emergencyLight(parent, at(42, 11.8, 7.5))
	emergencyLight(parent, at(-88, 11.8, -7.5) * CFrame.Angles(0, math.pi, 0))
	emergencyLight(parent, at(-34, 11.8, -7.5) * CFrame.Angles(0, math.pi, 0))
	emergencyLight(parent, at(84, 11.8, -7.5) * CFrame.Angles(0, math.pi, 0))
	-- Double-sided EXIT sign hanging over the entrance hall junction.
	exitSign(parent, at(0, 12.6, -4) * CFrame.Angles(0, math.pi / 2, 0), true)
	for _, dz in { -0.9, 0.9 } do
		decoBox(
			parent,
			CFrame.new(0, (FLOOR + 13.15 + CEIL_Y) / 2, -4 + dz),
			Vector3.new(0.08, CEIL_Y - (FLOOR + 13.15), 0.08),
			C.Metal,
			Enum.Material.Metal,
			{ Name = "SignRod" }
		)
	end
	-- Bulletin boards above the lockers, and the party banner across from the gym.
	local notices = {
		{ "LOST CAT\nanswers to BISCUIT", Color3.fromRGB(30, 30, 30) },
		{ "BAKE SALE\nFRIDAY!", Color3.fromRGB(150, 40, 60) },
		{ "SPELLING BEE\nsign up here", Color3.fromRGB(30, 60, 120) },
		{ "FIELD TRIP\npermission slips due", Color3.fromRGB(40, 90, 40) },
		{ "FIRE DRILL\nRULES", Color3.fromRGB(160, 30, 20) },
		{ "SMILE! :)", Color3.fromRGB(190, 120, 20) },
		{ "HAVE YOU SEEN\nTOMMY?", Color3.fromRGB(30, 30, 30) },
		{ "HE CAN HEAR\nYOU", Color3.fromRGB(120, 8, 8) },
	}
	for _, bd in { { -80, 1 }, { -40, 1 }, { 40, 1 }, { 80, 1 }, { -82, -1 }, { 50, -1 } } do
		local side = bd[2]
		local look = if side > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
		local base = CFrame.new(bd[1], FLOOR + 9.3, side * 7.5 - side * 0.08) * look
		box(parent, base, Vector3.new(6.4, 3.2, 0.16), Color3.fromRGB(132, 96, 60), Enum.Material.Cardboard, {
			Name = "BulletinBoard",
			CastShadow = false,
		})
		for k = 1, 3 do
			local n = notices[deco:NextInteger(1, #notices)]
			local paper = decoBox(
				parent,
				base
					* CFrame.new(
						-2 + (k - 1) * 2 + (deco:NextNumber() - 0.5) * 0.4,
						(deco:NextNumber() - 0.5) * 0.6,
						-0.1
					)
					* CFrame.Angles(0, 0, (deco:NextNumber() - 0.5) * 0.25),
				Vector3.new(1.6, 2, 0.03),
				PAPER[deco:NextInteger(1, #PAPER)],
				Enum.Material.SmoothPlastic,
				{ Name = "Notice" }
			)
			Build.label(paper, n[1], { Font = Enum.Font.SpecialElite, TextColor3 = n[2], PixelsPerStud = 30 })
		end
	end
	local partyBanner = decoBox(
		parent,
		at(0, 9.3, 7.38) * CFrame.Angles(0, 0, math.rad(-3)),
		Vector3.new(14, 2, 0.05),
		Color3.fromRGB(196, 150, 60),
		Enum.Material.Fabric,
		{ Name = "PartyBanner" }
	)
	Build.label(partyBanner, "END OF YEAR PARTY!  GYM", {
		Font = Enum.Font.Cartoon,
		TextColor3 = Color3.fromRGB(150, 30, 60),
		PixelsPerStud = 24,
	})
	-- The collapsed roof by the office: a steep shaft of moonlight onto a pile of debris.
	local hole = ROOF_HOLES[2]
	local hx, hz = (hole.x0 + hole.x1) / 2, (hole.z0 + hole.z1) / 2
	local steep = math.rad(75)
	local dir = Vector3.new(0, -math.sin(steep), -math.cos(steep))
	moonbeam(parent, Vector3.new(hx, CEIL_Y + 1.2, hz), dir, 6.8, { Angle = 34, Range = 30, Brightness = 1.25 })
	holeDebris(parent, hx + 2, hz - 4.2, 0, 4, true)
	decoBox(
		parent,
		at(hx - 0.6, 0.02, hz - 4.6),
		Vector3.new(7, 0.04, 5),
		Color3.fromRGB(18, 20, 24),
		Enum.Material.Glass,
		{ Name = "Puddle", Reflectance = 0.3 }
	)
	-- (Sat low on the transom bar so the glazing above stays clear.)
	exitSign(parent, at(MIN_X + 0.9, DOOR_H + 0.5, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	exitSign(parent, at(MAX_X - 0.9, DOOR_H + 0.5, 0) * CFrame.Angles(0, math.pi / 2, 0))
	-- Debris: fallen ceiling tiles, a wet floor sign, a dead clock.
	for _ = 1, 8 do
		box(
			parent,
			at(rand(rng, -110, 110), 0.12, rand(rng, -4, 4)) * CFrame.Angles(0, rand(rng, 0, 3), rand(rng, -0.1, 0.1)),
			Vector3.new(2, 0.15, 2),
			Color3.fromRGB(120, 118, 108),
			Enum.Material.Plaster
		)
	end
	local sign = box(
		parent,
		at(-44, 1.3, 3) * CFrame.Angles(math.rad(10), 0.6, 0),
		Vector3.new(1.4, 2.6, 0.15),
		Color3.fromRGB(220, 190, 20),
		Enum.Material.Plastic
	)
	Build.label(sign, "CAUTION\nWET FLOOR", { Font = Enum.Font.GothamBlack, TextColor3 = Color3.fromRGB(20, 20, 20) })
	local clock = box(parent, at(0, 12.2, 7.35), Vector3.new(0.3, 2.2, 2.2), C.White, Enum.Material.SmoothPlastic)
	clock.Shape = Enum.PartType.Cylinder
	clock.CFrame = at(0, 12.2, 7.35) * CFrame.Angles(0, math.rad(90), 0)
	-- Scrawled warning on the wall across from the gym.
	local scrawl = box(
		parent,
		at(-46, 11.8, -7.45),
		Vector3.new(14, 3, 0.05),
		Color3.fromRGB(0, 0, 0),
		Enum.Material.SmoothPlastic,
		{ Transparency = 1, CanCollide = false }
	)
	local g = Build.label(
		scrawl,
		"DON'T LET THEM SEE YOU HIDE",
		{ Font = Enum.Font.Creepster, TextColor3 = Color3.fromRGB(120, 8, 8), Face = Enum.NormalId.Back }
	)
	g.LightInfluence = 1
	for _ = 1, 3 do
		table.insert(data.CoinSpawns, Vector3.new(rand(rng, -110, 110), FLOOR + 1.2, rand(rng, -3, 3)))
	end
end

-- Shell: floors, ceiling/roof, outer brick walls with windows, interior walls, entrance.
-- Darkened edges where mops never reached, plus scattered stains.
-- `edgesX` / `edgesZ` false: no dark fade along that pair of sides (a floor cut round a
-- stairwell: a fade along a seam between two pieces would draw a line across the room).
local function floorGrime(p: BasePart, edgesX: boolean?, edgesZ: boolean?)
	local w, d = p.Size.X, p.Size.Z
	local gui = surface(p, Enum.NormalId.Top, 3)
	local e = 3
	for i, edge in { { 0, 0, w, e, 90 }, { 0, d - e, w, e, 270 }, { 0, 0, e, d, 0 }, { w - e, 0, e, d, 180 } } do
		if (i <= 2 and edgesZ == false) or (i > 2 and edgesX == false) then
			continue
		end
		local f = patch(gui, w, d, edge[1], edge[2], edge[3], edge[4], C.Grime, 0)
		Build.new("UIGradient", { Rotation = edge[5], Transparency = NumberSequence.new(0.45, 1), Parent = f })
	end
	for _ = 1, 2 + math.floor(w * d / 420) do
		local sw, sd = 2 + deco:NextNumber() * 6, 1.5 + deco:NextNumber() * 5
		blob(
			patch(
				gui,
				w,
				d,
				deco:NextNumber() * (w - sw),
				deco:NextNumber() * (d - sd),
				sw,
				sd,
				if deco:NextNumber() < 0.7 then C.Grime else C.Stain,
				0.6 + deco:NextNumber() * 0.25
			)
		)
	end
end

-- Splits [a, b] into chunks no longer than `max`, cutting on the 4-stud lattice.
local function chunks(a: number, b: number, max: number): { { number } }
	local out = {}
	local s = a
	while b - s > max do
		local cut = s + max
		table.insert(out, { s, cut })
		s = cut
	end
	table.insert(out, { s, b })
	return out
end

local TILED = {
	Classroom = true,
	Library = true,
	Corridor = true,
	Restroom = true,
	Music = true,
	Entrance = true,
	Office = true,
	Cafeteria = true,
}

local function buildShell(parent: Instance, rng: Random)
	for _, room in ROOMS do
		local f = FLOORS[room.kind]
		local hole = nil
		for _, s in STAIRS do
			if s.room == room.id then
				hole = s
			end
		end
		local x0, x1, z0, z1 = room.min.X, room.max.X, room.min.Y, room.max.Y
		-- A stairwell: the floor in four pieces round it (each runs wall to wall in Z).
		local pieces = if hole
			then {
				{ x0, hole.x0, z0, z1 },
				{ hole.x1, x1, z0, z1 },
				{ hole.x0, hole.x1, z0, hole.z0 },
				{ hole.x0, hole.x1, hole.z1, z1 },
			}
			else { { x0, x1, z0, z1 } }
		for _, r in pieces do
			if r[2] - r[1] < 0.01 or r[4] - r[3] < 0.01 then
				continue
			end
			local floorPart = Build.block(parent, Vector3.new(r[1], -0.6, r[3]), Vector3.new(r[2], FLOOR, r[4]), {
				Name = room.id .. "Floor",
				Material = f[1],
				Color = f[2],
			})
			if not hole then
				floorGrime(floorPart)
			elseif r[2] - r[1] > 4 and r[4] - r[3] > 4 then
				-- (Its Z sides are walls or the stairwell's edge; an X side may be a seam.)
				floorGrime(floorPart, false, true)
			end
		end
	end
	-- Ceiling slab + roof, broken open over the gym and part of the corridor.
	-- A 0.2 eave past the walls' outer faces (flush, the slab's edge z-fought the brick).
	local whole = { x0 = MIN_X - 0.8, x1 = MAX_X + 0.8, z0 = MIN_Z - 0.8, z1 = MAX_Z + 0.8 }
	for _, r in subtractRects(whole, ROOF_HOLES) do
		Build.block(parent, Vector3.new(r.x0, FLOOR + H, r.z0), Vector3.new(r.x1, FLOOR + H + 1, r.z1), {
			Name = "Ceiling",
			Material = Enum.Material.Plaster,
			Color = C.Ceiling,
		})
		Build.block(parent, Vector3.new(r.x0, FLOOR + H + 1, r.z0), Vector3.new(r.x1, FLOOR + H + 1.4, r.z1), {
			Name = "Roof",
			Material = Enum.Material.Asphalt,
			Color = Color3.fromRGB(40, 40, 42),
		})
	end
	-- Drop-ceiling tile grids (the gym and boiler room have bare ceilings).
	local tiles = Build.folder("CeilingTiles", parent)
	for _, room in ROOMS do
		if TILED[room.kind] then
			local rect = { x0 = room.min.X, x1 = room.max.X, z0 = room.min.Y, z1 = room.max.Y }
			for _, r in subtractRects(rect, ROOF_HOLES) do
				for _, c in chunks(r.x0, r.x1, 120) do
					tileGrid(tiles, c[1], r.z0, c[2], r.z1)
				end
			end
		end
	end

	-- Outer walls: brick, from below the floor up to a parapet above the roof.
	local baseY = -0.6
	local height = (FLOOR + H + 1.4 + 2.6) - baseY
	local function windows(from: number, to: number, skip: { number }, doorList: { any }, avoid: ((number) -> boolean)?)
		local list = {}
		for _, d in doorList do
			table.insert(list, d)
		end
		local s = from + 8
		while s < to - 6 do
			local blocked = false
			for _, k in skip do
				if math.abs(s - k) < 6 then
					blocked = true
				end
			end
			for _, d in doorList do
				if math.abs(s - (d.at + from)) < 9 then
					blocked = true
				end
			end
			-- (Drawn before the board check, so leaving a window out never reshuffles the rest of the build.)
			local r = if blocked then 0 else rng:NextNumber()
			if not blocked and not (avoid and avoid(s)) then
				table.insert(list, {
					at = s - from,
					width = 6,
					bottom = 1.2 + 4.2,
					top = 1.2 + 11,
					glass = r > 0.25,
					boarded = r < 0.4,
				})
			end
			s += 12
		end
		return list
	end
	local function outer(a: Vector2, b: Vector2, openings, inward: Vector3)
		local parts = Build.wall(parent, a, b, {
			baseY = baseY,
			height = height,
			thickness = 1.2,
			material = Enum.Material.Brick,
			color = C.Brick,
			openings = openings,
			name = "OuterWall",
		})
		local alongX = math.abs(a.Y - b.Y) < 1e-3
		local from = if alongX then math.min(a.X, b.X) else math.min(a.Y, b.Y)
		local fixed = if alongX then a.Y else a.X
		local north = inward.Z < -0.5
		for _, o in openings do
			if o.bottom > 0 then
				local along = from + o.at
				local h = o.top - o.bottom
				local cy = baseY + (o.bottom + o.top) / 2
				local center = if alongX then Vector3.new(along, cy, fixed) else Vector3.new(fixed, cy, along)
				windowFrame(parent, center, alongX, o.width, h)
				for _, p in parts do
					if p.Name == "Window" and (p.Position - center).Magnitude < 0.5 then
						windowGlow(p, inward, north and not o.boarded)
					end
				end
				if north then
					if o.boarded then
						moonSlits(parent, center, h, inward)
					else
						moonbeam(
							parent,
							center + inward * 0.7,
							MOON_TRAVEL,
							o.width,
							{ Angle = 38, Range = 26, Brightness = 1.1 }
						)
					end
				end
			end
		end
		return parts
	end
	-- North (z = 72). No window is cut where a classroom chalkboard hangs: its sill, planks and
	-- upper pane would all poke through the board.
	local function underBoard(x: number): boolean
		for _, room in ROOMS do
			if room.kind == "Classroom" and math.abs(x - (room.min.X + room.max.X) / 2) < 8.5 + 3 + 0.8 then
				return true
			end
		end
		return false
	end
	outer(
		Vector2.new(MIN_X - 0.6, MAX_Z),
		Vector2.new(MAX_X + 0.6, MAX_Z),
		windows(MIN_X - 0.6, MAX_X + 0.6, { -80, -40, 40, 80 }, {}, underBoard),
		Vector3.new(0, 0, -1)
	)
	-- South (z = -72) with the front entrance in the middle.
	local front = { at = 0 - (MIN_X - 0.6), width = 10, bottom = 0, top = 1.2 + DOOR_H + 1 }
	outer(
		Vector2.new(MIN_X - 0.6, MIN_Z),
		Vector2.new(MAX_X + 0.6, MIN_Z),
		windows(MIN_X - 0.6, MAX_X + 0.6, { -80, -48, -8, 8, 48 }, { front }),
		Vector3.new(0, 0, 1)
	)
	-- West / East with boarded-up side exits at the corridor ends. The openings run up to a
	-- glazed transom just under the ceiling, so a little night light reaches the corridor.
	local sideExit = { at = 0 - (MIN_Z - 0.6), width = 8, bottom = 0, top = 1.2 + H - 0.2, boarded = true }
	local westSide = windows(MIN_Z - 0.6, MAX_Z + 0.6, { -8, 8 }, { sideExit })
	outer(Vector2.new(MIN_X, MIN_Z - 0.6), Vector2.new(MIN_X, MAX_Z + 0.6), westSide, Vector3.new(1, 0, 0))
	local eastExit = table.clone(sideExit)
	outer(
		Vector2.new(MAX_X, MIN_Z - 0.6),
		Vector2.new(MAX_X, MAX_Z + 0.6),
		windows(MIN_Z - 0.6, MAX_Z + 0.6, { -8, 8 }, { eastExit }),
		Vector3.new(-1, 0, 0)
	)
	for _, side in { -1, 1 } do
		local wx = if side < 0 then MIN_X else MAX_X
		local inward = Vector3.new(-side, 0, 0)
		local transomY = FLOOR + DOOR_H + 0.2
		box(parent, CFrame.new(wx, transomY, 0), Vector3.new(1.3, 0.4, 8), C.WindowFrame, Enum.Material.Wood, {
			Name = "Transom",
		})
		local glassH = (FLOOR + H - 0.2) - (transomY + 0.2)
		local glassY = transomY + 0.2 + glassH / 2
		local glass = box(
			parent,
			CFrame.new(wx, glassY, 0),
			Vector3.new(0.2, glassH, 8),
			Color3.fromRGB(40, 50, 60),
			Enum.Material.Glass,
			{ Name = "TransomGlass", Transparency = 0.5, CastShadow = false }
		)
		windowGlow(glass, inward, true)
		for _, z in { -2.67, 2.67 } do
			box(parent, CFrame.new(wx, glassY, z), Vector3.new(0.3, glassH, 0.2), C.WindowFrame, Enum.Material.Wood)
		end
		local tilt = math.rad(24)
		moonbeam(
			parent,
			Vector3.new(wx, glassY, 0) + inward * 0.7,
			Vector3.new(-side * math.cos(tilt), -math.sin(tilt), 0),
			6.5,
			{ Angle = 40, Range = 36, Brightness = 0.8 }
		)
	end

	-- Grime sheets hugging the outer walls (inside and out), split around the doors.
	local function grimeSheet(side: string, inside: boolean, s0: number, s1: number)
		if s1 - s0 < 1.5 then
			return
		end
		local alongX = side == "N" or side == "S"
		local wallC = if side == "N" then MAX_Z elseif side == "S" then MIN_Z elseif side == "W" then MIN_X else MAX_X
		local out = if side == "N" or side == "E" then 1 else -1
		local offset = if inside then -0.63 * out else 0.63 * out
		local y0 = if inside then FLOOR else -0.2
		local y1 = if inside then CEIL_Y else baseY + height
		local mid = (s0 + s1) / 2
		local pos = if alongX
			then Vector3.new(mid, (y0 + y1) / 2, wallC + offset)
			else Vector3.new(wallC + offset, (y0 + y1) / 2, mid)
		local size = if alongX then Vector3.new(s1 - s0, y1 - y0, 0.04) else Vector3.new(0.04, y1 - y0, s1 - s0)
		local sheet = decoBox(
			parent,
			CFrame.new(pos),
			size,
			C.Grime,
			Enum.Material.SmoothPlastic,
			{ Name = "Grime", Transparency = 1 }
		)
		local axis = if alongX then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
		local normal = axis * (if inside then -out else out)
		if inside then
			-- Short ceiling stains only, so they never run across the window glass.
			grimeFace(sheet, faceFor(normal), {
				floorY = FLOOR,
				ceilY = CEIL_Y,
				baseboard = true,
				streaks = math.floor((s1 - s0) / 5),
				streakLen = 1.6,
			})
		else
			grimeFace(sheet, faceFor(normal), {
				floorY = 0,
				streaks = math.floor((s1 - s0) / 4),
				streakLen = 5,
				ivy = true,
			})
		end
	end
	local inner = 0.6
	for _, seg in { { -120, -80 }, { -80, -40 }, { -40, 40 }, { 40, 80 }, { 80, 120 } } do
		grimeSheet("N", true, math.max(seg[1], MIN_X + inner), math.min(seg[2], MAX_X - inner))
	end
	for _, seg in { { -120, -80 }, { -80, -48 }, { -48, -8 }, { -8, -5 }, { 5, 8 }, { 8, 48 }, { 48, 120 } } do
		grimeSheet("S", true, math.max(seg[1], MIN_X + inner), math.min(seg[2], MAX_X - inner))
	end
	for _, side in { "W", "E" } do
		for _, seg in { { MIN_Z + inner, -8 }, { -8, -4 }, { 4, 8 }, { 8, MAX_Z - inner } } do
			grimeSheet(side, true, seg[1], seg[2])
		end
		grimeSheet(side, false, MIN_Z - 0.6, -4)
		grimeSheet(side, false, 4, MAX_Z + 0.6)
	end
	for _, c in chunks(MIN_X - 0.6, MAX_X + 0.6, 81) do
		grimeSheet("N", false, c[1], c[2])
	end
	for _, c in chunks(MIN_X - 0.6, -5, 60) do
		grimeSheet("S", false, c[1], c[2])
	end
	for _, c in chunks(5, MAX_X + 0.6, 60) do
		grimeSheet("S", false, c[1], c[2])
	end
	-- Roof coping and downspouts.
	local coping = Color3.fromRGB(84, 82, 78)
	local topY = baseY + height
	box(parent, CFrame.new(0, topY + 0.17, MAX_Z), Vector3.new(242.6, 0.34, 1.7), coping, Enum.Material.Concrete)
	box(parent, CFrame.new(0, topY + 0.17, MIN_Z), Vector3.new(242.6, 0.34, 1.7), coping, Enum.Material.Concrete)
	box(parent, CFrame.new(MIN_X, topY + 0.17, 0), Vector3.new(1.7, 0.34, 145.2), coping, Enum.Material.Concrete)
	box(parent, CFrame.new(MAX_X, topY + 0.17, 0), Vector3.new(1.7, 0.34, 145.2), coping, Enum.Material.Concrete)
	for _, corner in
		{
			{ MIN_X + 3, MIN_Z - 0.9 },
			{ MAX_X - 3, MIN_Z - 0.9 },
			{ MIN_X + 3, MAX_Z + 0.9 },
			{ MAX_X - 3, MAX_Z + 0.9 },
		}
	do
		local pipe = box(
			parent,
			CFrame.new(corner[1], topY / 2, corner[2]) * CFrame.Angles(0, 0, math.rad(90)),
			Vector3.new(topY, 0.55, 0.55),
			Color3.fromRGB(70, 72, 70),
			Enum.Material.CorrodedMetal,
			{ Name = "Downspout", Shape = Enum.PartType.Cylinder }
		)
		pipe.CanCollide = false
	end
	-- Side exits are chained shut: a solid door behind the planks.
	box(
		parent,
		at(MIN_X, DOOR_H / 2, 0),
		Vector3.new(0.4, DOOR_H, 8),
		Color3.fromRGB(60, 62, 66),
		Enum.Material.DiamondPlate,
		{ Name = "ChainedExit" }
	)
	box(
		parent,
		at(MAX_X, DOOR_H / 2, 0),
		Vector3.new(0.4, DOOR_H, 8),
		Color3.fromRGB(60, 62, 66),
		Enum.Material.DiamondPlate,
		{ Name = "ChainedExit" }
	)

	-- Interior walls with door openings and dark wood door frames.
	for _, w in WALLS do
		local a = Vector2.new(w[1], w[2])
		local b = Vector2.new(w[3], w[4])
		local alongX = w[2] == w[4]
		local startCoord = if alongX then math.min(w[1], w[3]) else math.min(w[2], w[4])
		local openings = {}
		for _, d in w.doors do
			table.insert(openings, { at = d[1] - startCoord, width = d[2], bottom = 0, top = DOOR_H })
			-- Door frame.
			local fixed = if alongX then w[2] else w[1]
			local function framePiece(along: number, y: number, sAlong: number, sY: number)
				local pos = if alongX
					then Vector3.new(along, FLOOR + y, fixed)
					else Vector3.new(fixed, FLOOR + y, along)
				local size = if alongX then Vector3.new(sAlong, sY, 1.4) else Vector3.new(1.4, sY, sAlong)
				box(parent, CFrame.new(pos), size, C.Trim, Enum.Material.Wood, { CastShadow = false })
			end
			-- Inset 0.06 into the opening, and the jambs stop under the head: no face of the
			-- frame lies in the plane of a wall face or another frame face (z-fighting shimmer).
			framePiece(d[1] - d[2] / 2 - 0.24, (DOOR_H - 0.06) / 2, 0.6, DOOR_H - 0.06)
			framePiece(d[1] + d[2] / 2 + 0.24, (DOOR_H - 0.06) / 2, 0.6, DOOR_H - 0.06)
			framePiece(d[1], DOOR_H + 0.24, d[2] + 1.3, 0.6)
		end
		local pieces = Build.wall(parent, a, b, {
			baseY = FLOOR,
			height = H,
			thickness = 1,
			material = Enum.Material.Plaster,
			color = if alongX and math.abs(w[2]) == 8 then C.Plaster else C.PlasterWarm,
			openings = openings,
			name = "InteriorWall",
		})
		for _, piece in pieces do
			local bottom = piece.Position.Y - piece.Size.Y / 2
			local width = if alongX then piece.Size.X else piece.Size.Z
			local faces = if alongX
				then { Enum.NormalId.Front, Enum.NormalId.Back }
				else { Enum.NormalId.Left, Enum.NormalId.Right }
			for _, face in faces do
				grimeFace(piece, face, {
					floorY = if bottom < FLOOR + 0.05 then FLOOR else nil,
					ceilY = CEIL_Y,
					baseboard = bottom < FLOOR + 0.05,
					streaks = math.floor(width / 6) + deco:NextInteger(0, 1),
					streakLen = 5,
				})
			end
		end
	end

	-- Door plates on the corridor side.
	local plates = {
		{ -100, 7.35, "1A", 0 },
		{ -60, 7.35, "2B", 0 },
		{ -20, 7.35, "GYM", 0 },
		{ 20, 7.35, "GYM", 0 },
		{ 60, 7.35, "LIBRARY", 0 },
		{ 100, 7.35, "3C", 0 },
		{ -100, -7.35, "BOILER ROOM", math.pi },
		{ -64, -7.35, "RESTROOM", math.pi },
		{ -28, -7.35, "MUSIC", math.pi },
		{ 28, -7.35, "OFFICE", math.pi },
		{ 72, -7.35, "CAFETERIA", math.pi },
	}
	for _, p in plates do
		doorPlate(parent, at(p[1], DOOR_H + 1, p[2]) * CFrame.Angles(0, p[4], 0), p[3])
	end

	-- Front entrance: steps, awning, sign, and the doors (one hanging, one fallen).
	-- Concrete ramp from the yard (terrain walks at y≈2, see Woods.luau) down to the floor.
	local RAMP_LEN, RAMP_TOP = 8, 2.1
	box(
		parent,
		CFrame.new(0, (FLOOR - 2.4) / 2, MIN_Z - RAMP_LEN / 2),
		Vector3.new(16, FLOOR + 2.4, RAMP_LEN),
		Color3.fromRGB(110, 110, 106),
		Enum.Material.Concrete,
		{ Name = "EntranceRampBase" }
	)
	Build.new("WedgePart", {
		Name = "EntranceRamp",
		-- A wedge rises toward its local +Z; turn it so the high end meets the yard.
		CFrame = CFrame.new(0, FLOOR + (RAMP_TOP - FLOOR) / 2, MIN_Z - RAMP_LEN / 2) * CFrame.Angles(0, math.pi, 0),
		Size = Vector3.new(16, RAMP_TOP - FLOOR, RAMP_LEN),
		Color = Color3.fromRGB(110, 110, 106),
		Material = Enum.Material.Concrete,
		Anchored = true,
		Parent = parent,
	})
	box(
		parent,
		CFrame.new(0, FLOOR + DOOR_H + 2.2, MIN_Z - 4),
		Vector3.new(20, 0.8, 8),
		Color3.fromRGB(60, 56, 52),
		Enum.Material.Concrete
	)
	for _, x in { -9, 9 } do
		box(
			parent,
			CFrame.new(x, (FLOOR + DOOR_H + 2) / 2, MIN_Z - 7.4),
			Vector3.new(0.8, FLOOR + DOOR_H + 2, 0.8),
			Color3.fromRGB(90, 90, 88),
			Enum.Material.Concrete
		)
	end
	local sign = box(
		parent,
		CFrame.new(0, FLOOR + H + 0.4, MIN_Z - 0.7),
		Vector3.new(36, 3, 0.3),
		Color3.fromRGB(46, 40, 34),
		Enum.Material.Wood
	)
	Build.label(
		sign,
		"WILLOW CREEK ELEMENTARY",
		{ Font = Enum.Font.Antique, TextColor3 = Color3.fromRGB(200, 186, 150) }
	)
	box(
		parent,
		CFrame.new(-6.4, FLOOR + DOOR_H / 2, MIN_Z - 2.6) * CFrame.Angles(0, math.rad(-78), 0),
		Vector3.new(5, DOOR_H, 0.3),
		C.DarkWood,
		Enum.Material.Wood,
		{ Name = "FrontDoorOpen" }
	)
	box(
		parent,
		CFrame.new(3.2, FLOOR + 0.2, MIN_Z + 4.5) * CFrame.Angles(0, math.rad(12), 0),
		Vector3.new(5, 0.3, DOOR_H),
		C.DarkWood,
		Enum.Material.Wood,
		{ Name = "FrontDoorFallen" }
	)

	-- Clock tower over the entrance (silhouette you can spot through the trees).
	local towerBase = FLOOR + H + 1.4
	box(parent, CFrame.new(0, towerBase + 7, MIN_Z + 8), Vector3.new(14, 14, 14), C.Brick, Enum.Material.Brick)
	box(
		parent,
		CFrame.new(0, towerBase + 14.6, MIN_Z + 8),
		Vector3.new(15.5, 1.2, 15.5),
		C.BrickDark,
		Enum.Material.Concrete
	)
	local face = box(
		parent,
		CFrame.new(0, towerBase + 8, MIN_Z + 0.9),
		Vector3.new(0.2, 8, 8),
		Color3.fromRGB(190, 180, 150),
		Enum.Material.SmoothPlastic
	)
	face.Shape = Enum.PartType.Cylinder
	face.CFrame = CFrame.new(0, towerBase + 8, MIN_Z + 0.9) * CFrame.Angles(0, math.rad(90), 0)
	box(
		parent,
		CFrame.new(0, towerBase + 9.2, MIN_Z + 0.75) * CFrame.Angles(0, 0, math.rad(-30)),
		Vector3.new(0.3, 2.8, 0.1),
		C.Black,
		Enum.Material.Metal
	)
	box(
		parent,
		CFrame.new(0.9, towerBase + 8, MIN_Z + 0.75) * CFrame.Angles(0, 0, math.rad(80)),
		Vector3.new(0.3, 2, 0.1),
		C.Black,
		Enum.Material.Metal
	)
	for i = 0, 3 do
		local wedge = Build.new("WedgePart", {
			Size = Vector3.new(15, 7, 7.5),
			Color = Color3.fromRGB(36, 34, 36),
			Material = Enum.Material.RoofShingles,
		})
		wedge.CFrame = CFrame.new(0, towerBase + 15.2 + 3.5, MIN_Z + 8)
			* CFrame.Angles(0, i * math.pi / 2, 0)
			* CFrame.new(0, 0, -3.75)
		wedge.Parent = parent
	end
end

-- A wooden door leaf in an interior doorway (the night locks some of them). Hinged on the west
-- edge; swings `swingDeg` about +Y (positive turns it towards -Z).
local function schoolDoor(parent: Instance, name: string, x: number, z: number, width: number, swingDeg: number)
	local m = Build.model(name, parent)
	local x0 = x - width / 2
	-- Built around a real window opening (rails + stiles + a pane), so the glass shows the
	-- room beyond instead of a black patch painted on solid wood. 0.12 clear of each jamb.
	local w, h, t = width - 0.24, DOOR_H - 0.12, 0.3
	local centre = CFrame.new(x, FLOOR + 0.02 + h / 2, z)
	local wood = Color3.fromRGB(92, 70, 50)
	local winW, winH, winY = 1.8, 2.4, 2.4 -- window size and centre height (from the leaf centre)
	local lo, hi = winY - winH / 2, winY + winH / 2
	local leaf = box(
		m,
		centre * CFrame.new(0, (-h / 2 + lo) / 2, 0),
		Vector3.new(w, lo + h / 2, t),
		wood,
		Enum.Material.Wood,
		{ Name = "Leaf" }
	)
	box(m, centre * CFrame.new(0, (hi + h / 2) / 2, 0), Vector3.new(w, h / 2 - hi, t), wood, Enum.Material.Wood, {
		Name = "TopRail",
	})
	local stile = (w - winW) / 2
	for _, side in { -1, 1 } do
		box(
			m,
			centre * CFrame.new(side * (winW / 2 + stile / 2), winY, 0),
			Vector3.new(stile, winH, t),
			wood,
			Enum.Material.Wood,
			{ Name = "Stile" }
		)
	end
	box(
		m,
		centre * CFrame.new(0, winY, 0),
		Vector3.new(winW, winH, 0.08),
		Color3.fromRGB(150, 160, 158),
		Enum.Material.Glass,
		{ Name = "Window", Transparency = 0.62, CanCollide = false, CastShadow = false }
	)
	box(
		m,
		centre * CFrame.new(w / 2 - 0.65, -1.9, 0),
		Vector3.new(0.3, 0.3, 0.75),
		Color3.fromRGB(150, 130, 76),
		Enum.Material.Metal,
		{ Name = "Knob", CanCollide = false }
	)
	box(
		m,
		centre * CFrame.new(0, -h / 2 + 0.6, 0),
		Vector3.new(w - 0.4, 1, 0.34),
		Color3.fromRGB(110, 106, 96),
		Enum.Material.Metal,
		{ Name = "KickPlate", CanCollide = false }
	)
	m.PrimaryPart = leaf
	local mod = Instance.new("PathfindingModifier")
	mod.Label = "Door"
	mod.PassThrough = false
	mod.Parent = leaf
	data.Doors[name] = {
		Model = m,
		Leaf = leaf,
		Modifier = mod,
		Hinge = CFrame.new(x0 + 0.06, FLOOR, z),
		Angle = swingDeg,
		Position = Vector3.new(x, FLOOR + 3, z),
	}
	return m
end

-- Rain anchors: client/Rain.luau hangs its emitters on these once GameState "Rain" is set. A
-- column under each collapsed roof patch, and curtains just past the outer walls so the rain
-- shows through the windows and doors from inside (the camera's own rain stops under a roof).
-- The south curtain leaves the entrance awning dry and picks up again past its front edge.
local function rainAnchors(parent: Instance)
	local folder = Build.folder("Rain", parent)
	local function anchor(tag: string, x0: number, x1: number, y: number, z0: number, z1: number)
		local p = Build.part({
			Name = tag,
			CFrame = CFrame.new((x0 + x1) / 2, y, (z0 + z1) / 2),
			Size = Vector3.new(x1 - x0, 0.2, z1 - z0),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = folder,
		})
		CollectionService:AddTag(p, tag)
	end
	for _, h in ROOF_HOLES do
		anchor("RainHole", h.x0 + 0.3, h.x1 - 0.3, FLOOR + H + 3, h.z0 + 0.3, h.z1 - 0.3)
	end
	-- Outer wall faces sit 0.6 past the bounds; the curtain starts 1.6 out and is 7 deep.
	local y = FLOOR + H + 7 -- a few studs over the parapet
	local near, far = 0.6 + 1.6, 0.6 + 1.6 + 7
	anchor("RainCurtain", MIN_X - far, MAX_X + far, y, MAX_Z + near, MAX_Z + far)
	anchor("RainCurtain", MIN_X - far, MIN_X - near, y, MIN_Z - 0.6, MAX_Z + 0.6)
	anchor("RainCurtain", MAX_X + near, MAX_X + far, y, MIN_Z - 0.6, MAX_Z + 0.6)
	anchor("RainCurtain", MIN_X - far, -11, y, MIN_Z - far, MIN_Z - near)
	anchor("RainCurtain", 11, MAX_X + far, y, MIN_Z - far, MIN_Z - near)
	anchor("RainCurtain", -11, 11, y, MIN_Z - 9 - 7, MIN_Z - 9) -- past the awning's front edge
end

-- Basement, stairs and vents -------------------------------------------------------------------
-- Built last, with its own decoration Random, so nothing above changes. The pocket under the
-- floor is carved out of the terrain (Woods fills it) and every surface down there is a part (a
-- light under terrain never lights it). Nothing is dug under the boiler room, the principal's
-- office or the restroom's stalls: Night 1 tells those rooms apart by X/Z alone.

local BC = {
	Wall = Color3.fromRGB(106, 112, 98), -- painted block, the old institutional green-grey
	Floor = Color3.fromRGB(84, 84, 80),
	Ceiling = Color3.fromRGB(64, 64, 60),
	Step = Color3.fromRGB(96, 96, 92),
	Iron = Color3.fromRGB(54, 50, 46),
	Rust = Color3.fromRGB(98, 64, 42),
	Pipe = Color3.fromRGB(82, 84, 80),
	Duct = Color3.fromRGB(112, 114, 116),
	DuctSeam = Color3.fromRGB(70, 72, 74),
	Grate = Color3.fromRGB(60, 62, 64),
	Rail = Color3.fromRGB(46, 48, 50),
	Shelf = Color3.fromRGB(86, 90, 94),
	Cardboard = Color3.fromRGB(150, 118, 78),
	Enamel = Color3.fromRGB(150, 146, 130),
}
local B_WALL_H = B_CEIL - B_FLOOR
local DUCT_EYE = -2.3 -- a crawler's eye in a duct (inside: y -3.8 .. -0.8)
local DUCT_HALF = 1.8 -- (3.6 wide inside)
local DECO = { CanCollide = false, CanQuery = false, CanTouch = false }

-- Floor + ceiling footprints, walls included (none overlap).
local B_RECTS = {
	{ x0 = -16.5, x1 = 16, z0 = -9.5, z1 = 9.5 }, -- furnace room
	{ x0 = -16.5, x1 = 7, z0 = 9.5, z1 = 31 }, -- archive
	{ x0 = 7, x1 = 14, z0 = 9.5, z1 = 27.5 }, -- gym stairwell
	{ x0 = -8.5, x1 = 9, z0 = -33, z1 = -9.5 }, -- storage
	{ x0 = -15.5, x1 = -8.5, z0 = -27.5, z1 = -9.5 }, -- music stairwell
}
-- Wall centre lines { x1, z1, x2, z2, doors = { { centre, width, open } } } ("open": floor to
-- ceiling, where a staircase comes through).
local B_WALLS = {
	{ -16, -9.5, -16, 31 },
	{ -16.5, -9, 16, -9, doors = { { -11.5, 6, true }, { 0, 6 } } }, -- music stairs, storage
	{ 15.5, -9.5, 15.5, 9.5 },
	{ -16.5, 9, 16, 9, doors = { { -5, 6 }, { 10, 6, true } } }, -- archive, gym stairs
	{ -16.5, 30.5, 7, 30.5 },
	{ 6.5, 9.5, 6.5, 31 },
	{ 13.5, 9.5, 13.5, 27.5 },
	{ 7, 27, 14, 27 },
	{ -8, -33, -8, -9.5 },
	{ -8.5, -32.5, 9, -32.5 },
	{ 8.5, -33, 8.5, -9.5, duct = -16 }, -- vent C comes out high up in this one
	{ -15, -27.5, -15, -9.5 },
	{ -15.5, -27, -7.5, -27 },
}
-- Where the teacher stops and looks round (patrol points), and the debug teleports.
local B_SPOTS = {
	Furnace = Vector3.new(-1, B_FLOOR + 3, 1),
	Archive = Vector3.new(-5, B_FLOOR + 3, 13),
	Storage = Vector3.new(0, B_FLOOR + 3, -21),
}

-- Vents: a straight duct under the floor between two grates (C: a grate, and the storage room's
-- wall). Crawling is scripted (Survivors.crawl + client/Crawl), so every avatar fits and the
-- teacher can't follow.
local VENTS = {
	{
		name = "A",
		from = Vector2.new(-52, 12),
		to = Vector2.new(-52, -20),
		rooms = { "Class2B", "Restroom" },
		scratch = "HE CAN'T FIT IN HERE",
	},
	{ name = "B", from = Vector2.new(92, 12), to = Vector2.new(92, -12), rooms = { "Class3C", "Cafeteria" } },
	{
		name = "C",
		from = Vector2.new(18, -16),
		to = Vector2.new(9, -16), -- the storage room wall's outer face
		rooms = { "Office", "Basement" },
		mouth = true,
		scratch = "IIII IIII IIII IIII II",
	},
}

-- Props.populate and School.addHides run after the build and only know the old doorways; these
-- stay clear of props and extra closets (invisible blockers, removed at the end of addHides).
-- { x0, x1, z0, z1 }; each vent grate adds its own.
local KEEP_CLEAR = {
	{ -85, -75, 38, 46 }, -- 1A ↔ 2B
	{ -53, -43, -44, -36 }, -- restroom ↔ music
	{ 6.2, 13.8, 8.5, 30.5 }, -- the gym stairs and the way onto them
	{ -15.2, -8.5, -30.5, -8.5 }, -- the music room's
}

local function carveUnderground()
	local t = workspace.Terrain
	-- (Voxel-aligned. The ducts: the Woods' concrete layer out, a clean floor under them.)
	for _, v in VENTS do
		local x0 = math.floor((math.min(v.from.X, v.to.X) - 4) / 4) * 4
		local x1 = math.ceil((math.max(v.from.X, v.to.X) + 4) / 4) * 4
		local z0 = math.floor((math.min(v.from.Y, v.to.Y) - 4) / 4) * 4
		local z1 = math.ceil((math.max(v.from.Y, v.to.Y) + 4) / 4) * 4
		local c = CFrame.new((x0 + x1) / 2, 0, (z0 + z1) / 2)
		t:FillBlock(c + Vector3.new(0, -10, 0), Vector3.new(x1 - x0, 4, z1 - z0), Enum.Material.Concrete)
		t:FillBlock(c + Vector3.new(0, -4, 0), Vector3.new(x1 - x0, 8, z1 - z0), Enum.Material.Air)
	end
	-- The basement's pocket (last: it also takes vent C's patch of concrete back out).
	t:FillBlock(CFrame.new(0, -6, -2), Vector3.new(40, 12, 68), Enum.Material.Air)
end

local function bBlock(
	parent: Instance,
	lo: Vector3,
	hi: Vector3,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Build.block(parent, lo, hi, { Color = color, Material = material or Enum.Material.Concrete })
	for k, v in props or {} do
		(p :: any)[k] = v
	end
	return p
end

local function merged(a: { [string]: any }, b: { [string]: any }): { [string]: any }
	local t = table.clone(a)
	for k, v in b do
		t[k] = v
	end
	return t
end

-- Dirt and water stains on a floor or ceiling face (blobs only: no edge fades to get backwards).
local function stains(part: BasePart, face: Enum.NormalId, n: number)
	local w, d = faceDims(part, face)
	local gui = surface(part, face, 3)
	for _ = 1, n do
		local sw, sd = 1.5 + deco:NextNumber() * 5, 1.2 + deco:NextNumber() * 4
		blob(
			patch(
				gui,
				w,
				d,
				deco:NextNumber() * math.max(0, w - sw),
				deco:NextNumber() * math.max(0, d - sd),
				sw,
				sd,
				if deco:NextNumber() < 0.7 then C.Grime else C.Stain,
				0.55 + deco:NextNumber() * 0.3
			)
		)
	end
end

-- A cylinder from a to b (a Cylinder's axis is its X). Solid unless props say otherwise.
local function pipe(parent: Instance, a: Vector3, b: Vector3, d: number, color: Color3, props: { [string]: any }?): Part
	local mid, len = (a + b) / 2, (b - a).Magnitude
	local dir = (b - a).Unit
	local cf = if math.abs(dir.Y) > 0.99
		then CFrame.new(mid) * CFrame.Angles(0, 0, math.pi / 2)
		else CFrame.lookAt(mid, b) * CFrame.Angles(0, math.pi / 2, 0)
	local p = box(parent, cf, Vector3.new(len, d, d), color, Enum.Material.Metal, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A Creator Store template (ServerStorage.CreatorStore, see Props.luau: pivot at its base centre,
-- front along -Z), or nil if the library isn't in the place.
local function creator(parent: Instance, name: string, cf: CFrame): Model?
	local lib = ServerStorage:FindFirstChild("CreatorStore")
	local tpl = lib and lib:FindFirstChild(name)
	if not tpl then
		return nil
	end
	local m = tpl:Clone() :: Model
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

local function biggestPart(m: Instance): BasePart?
	local best, size = nil, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > size then
				best, size = d, v
			end
		end
	end
	return best
end

-- The Creator prop, or a plain box of about its size if the library's missing. Returns the part
-- to search (the prop's biggest).
local function propOr(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3): BasePart
	local m = creator(parent, name, cf)
	local part = m and biggestPart(m)
	if part then
		return part
	end
	return box(parent, cf * CFrame.new(0, size.Y / 2, 0), size, color, Enum.Material.Metal, { Name = name })
end

local function basementWalls(shell: Instance)
	for _, w in B_WALLS do
		local alongX = w[2] == w[4]
		local start = if alongX then math.min(w[1], w[3]) else math.min(w[2], w[4])
		local fixed = if alongX then w[2] else w[1]
		local openings = {}
		for _, d in w.doors or {} do
			table.insert(
				openings,
				{ at = d[1] - start, width = d[2], bottom = 0, top = if d[3] then B_WALL_H else B_DOOR_H }
			)
			if not d[3] then
				-- Steel door frame (inset into the opening: no face flush with the wall's).
				local function frame(along: number, y: number, sAlong: number, sY: number)
					local pos = if alongX
						then Vector3.new(along, B_FLOOR + y, fixed)
						else Vector3.new(fixed, B_FLOOR + y, along)
					local size = if alongX then Vector3.new(sAlong, sY, 1.3) else Vector3.new(1.3, sY, sAlong)
					box(
						shell,
						CFrame.new(pos),
						size,
						BC.Rail,
						Enum.Material.Metal,
						{ Name = "DoorFrame", CastShadow = false }
					)
				end
				frame(d[1] - d[2] / 2 - 0.14, (B_DOOR_H - 0.06) / 2, 0.4, B_DOOR_H - 0.06)
				frame(d[1] + d[2] / 2 + 0.14, (B_DOOR_H - 0.06) / 2, 0.4, B_DOOR_H - 0.06)
				frame(d[1], B_DOOR_H + 0.14, d[2] + 1.1, 0.4)
			end
		end
		if w.duct then
			table.insert(
				openings,
				{ at = w.duct - start, width = DUCT_HALF * 2, bottom = -3.8 - B_FLOOR, top = B_WALL_H }
			)
		end
		local pieces = Build.wall(shell, Vector2.new(w[1], w[2]), Vector2.new(w[3], w[4]), {
			baseY = B_FLOOR,
			height = B_WALL_H,
			thickness = 1,
			material = Enum.Material.Concrete,
			color = BC.Wall,
			openings = openings,
			name = "BasementWall",
		})
		for _, piece in pieces do
			local bottom = piece.Position.Y - piece.Size.Y / 2
			local width = if alongX then piece.Size.X else piece.Size.Z
			for _, face in
				if alongX
					then { Enum.NormalId.Front, Enum.NormalId.Back }
					else { Enum.NormalId.Left, Enum.NormalId.Right }
			do
				grimeFace(piece, face, {
					floorY = if bottom < B_FLOOR + 0.05 then B_FLOOR else nil,
					ceilY = B_CEIL,
					streaks = math.floor(width / 5) + deco:NextInteger(0, 1),
					streakLen = 4,
				})
			end
		end
	end
end

-- Concrete stairs: an invisible wedge to walk on (smooth for feet and the path agent), the
-- steps you see under it, railings round the hole upstairs and a sign over the low end.
local function buildStairs(parent: Instance, s)
	local w, run, rise = s.x1 - s.x0, s.z1 - s.z0, FLOOR - B_FLOOR
	local cx, cz = (s.x0 + s.x1) / 2, (s.z0 + s.z1) / 2
	local up = if s.topZ > cz then 1 else -1 -- the way they climb (Z)
	Build.new("WedgePart", {
		Name = s.name,
		Size = Vector3.new(w, rise, run),
		-- (A wedge rises toward its local +Z.)
		CFrame = CFrame.new(cx, (FLOOR + B_FLOOR) / 2, cz)
			* (if up > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)),
		Material = Enum.Material.Concrete,
		Transparency = 1,
		CastShadow = false,
		Parent = parent,
	})
	local n = 14
	local stepRun, stepRise = run / n, rise / n
	local bottomZ = if up > 0 then s.z0 else s.z1
	for i = 1, n - 1 do
		-- Step i's nosing sits on the wedge's slope; its tread runs back under the next one.
		local za, zb = bottomZ + up * i * stepRun, bottomZ + up * (i + 1) * stepRun
		local top = B_FLOOR + i * stepRise
		box(
			parent,
			CFrame.new(cx, (B_FLOOR + top) / 2, (za + zb) / 2),
			Vector3.new(w, top - B_FLOOR, stepRun),
			BC.Step,
			Enum.Material.Concrete,
			merged(DECO, { Name = "Step", CastShadow = true })
		)
		decoBox(
			parent,
			CFrame.new(cx, top + 0.02, za + up * 0.25),
			Vector3.new(w - 0.2, 0.04, 0.5),
			BC.Rail,
			Enum.Material.DiamondPlate,
			{ Name = "Nosing" }
		)
	end
	for _, x in s.rails do
		local posts = math.floor(run / 3) + 1
		for k = 0, posts - 1 do
			local z = s.z0 + 0.3 + (run - 0.6) * k / (posts - 1)
			box(parent, CFrame.new(x, FLOOR + 1.75, z), Vector3.new(0.22, 3.5, 0.22), BC.Rail, Enum.Material.Metal, {
				Name = "RailPost",
			})
		end
		for _, y in { 3.45, 1.8 } do
			box(parent, CFrame.new(x, FLOOR + y, cz), Vector3.new(0.16, 0.16, run), BC.Rail, Enum.Material.Metal, {
				Name = "Rail",
			})
		end
		-- (What the path agent and a sprinting player actually bump into.)
		Build.block(parent, Vector3.new(x - 0.25, FLOOR, s.z0), Vector3.new(x + 0.25, FLOOR + 4, s.z1), {
			Name = "RailGuard",
			Transparency = 1,
			CanQuery = false,
			CastShadow = false,
		})
	end
	-- On the wall over the low end, where you look down from the top.
	local wallZ = if up > 0 then s.z0 + 0.075 else s.z1 - 0.075
	doorPlate(parent, CFrame.new(cx, FLOOR + 9, wallZ) * CFrame.Angles(0, if up > 0 then math.pi else 0, 0), "BASEMENT")
end

-- A metal shelving unit along a wall (x0..x1 deep, z0..z1 long) with boxes and paint tins on
-- it. `gap`: the middle shelf's slot left empty (a fuse can lie there). Returns that shelf.
local function shelving(parent: Instance, x0: number, x1: number, z0: number, z1: number, gap: number?): BasePart
	local m = Build.model("Shelving", parent)
	for _, x in { x0 + 0.1, x1 - 0.1 } do
		for _, z in { z0 + 0.1, z1 - 0.1 } do
			box(m, CFrame.new(x, B_FLOOR + 3.2, z), Vector3.new(0.2, 6.4, 0.2), BC.Shelf, Enum.Material.Metal, {
				Name = "Upright",
			})
		end
	end
	local middle: BasePart = nil :: any
	local slot = (z1 - z0) / 3
	for level, y in { 0.35, 2.2, 4.05, 5.9 } do
		local shelf = box(
			m,
			CFrame.new((x0 + x1) / 2, B_FLOOR + y, (z0 + z1) / 2),
			Vector3.new(x1 - x0, 0.12, z1 - z0),
			BC.Shelf,
			Enum.Material.Metal,
			{ Name = "Shelf" }
		)
		if level == 2 then
			middle = shelf
		end
		for k = 1, 3 do
			if (level == 2 and k == (gap or 0)) or deco:NextNumber() < 0.2 then
				continue
			end
			local zc = z0 + slot * (k - 0.5) + (deco:NextNumber() - 0.5) * 0.4
			if deco:NextNumber() < 0.3 then
				-- Paint tins.
				for t = -1, 1, 2 do
					pipe(
						m,
						Vector3.new((x0 + x1) / 2, B_FLOOR + y + 0.06, zc + t * 0.45),
						Vector3.new((x0 + x1) / 2, B_FLOOR + y + 0.86, zc + t * 0.45),
						0.75,
						Color3.fromHSV(deco:NextNumber(), 0.25, 0.45),
						merged(DECO, { Name = "Tin" })
					)
				end
			else
				local bh = 0.8 + deco:NextNumber() * (if level == 4 then 0.9 else 1.1)
				decoBox(
					m,
					CFrame.new((x0 + x1) / 2, B_FLOOR + y + 0.06 + bh / 2, zc)
						* CFrame.Angles(0, (deco:NextNumber() - 0.5) * 0.3, 0),
					Vector3.new(x1 - x0 - 0.3, bh, slot - 0.35),
					BC.Cardboard:Lerp(Color3.new(0, 0, 0), deco:NextNumber() * 0.3),
					Enum.Material.Cardboard,
					{ Name = "Box", CastShadow = true }
				)
			end
		end
	end
	return middle
end

-- A cardboard file box with its year on the end.
local function recordBox(parent: Instance, cf: CFrame, label: string)
	local p =
		box(parent, cf * CFrame.new(0, 0.8, 0), Vector3.new(2.2, 1.6, 1.6), BC.Cardboard, Enum.Material.Cardboard, {
			Name = "RecordBox",
		})
	Build.label(
		p,
		label,
		{ Font = Enum.Font.SpecialElite, TextColor3 = Color3.fromRGB(40, 32, 24), PixelsPerStud = 30 }
	)
	return p
end

local function buildBasement(parent: Instance)
	local shell = Build.folder("Shell", parent)
	local furn = Build.folder("Furnace", parent)
	local arch = Build.folder("Archive", parent)
	local store = Build.folder("Storage", parent)
	local creatorProps = Build.folder("BasementProps", parent)

	-- Floor and ceiling (open over the stairs), walls.
	for _, r in B_RECTS do
		local f = bBlock(
			shell,
			Vector3.new(r.x0, B_FLOOR - 1.2, r.z0),
			Vector3.new(r.x1, B_FLOOR, r.z1),
			BC.Floor,
			Enum.Material.Concrete,
			{ Name = "BasementFloor" }
		)
		stains(f, Enum.NormalId.Top, 2 + math.floor((r.x1 - r.x0) * (r.z1 - r.z0) / 140))
		for _, c in subtractRects(r, STAIRS) do
			local ceiling = bBlock(
				shell,
				Vector3.new(c.x0, B_CEIL, c.z0),
				Vector3.new(c.x1, -0.6, c.z1),
				BC.Ceiling,
				Enum.Material.Concrete,
				{ Name = "BasementCeiling" }
			)
			if c.x1 - c.x0 > 4 and c.z1 - c.z0 > 4 then
				stains(ceiling, Enum.NormalId.Bottom, 3)
			end
		end
	end
	basementWalls(shell)

	-- Furnace room (x -15.5..15, z -8.5..8.5): both staircases land here. ---------------------
	-- The old coal furnace at the east end, its flue and ducts along the ceiling.
	local fx, fz = 11, -4
	box(furn, CFrame.new(fx, B_FLOOR + 0.3, fz), Vector3.new(7, 0.6, 6), BC.Step, Enum.Material.Concrete, {
		Name = "FurnacePlinth",
	})
	local furnace = pipe(furn, Vector3.new(fx, B_FLOOR + 0.6, fz), Vector3.new(fx, B_FLOOR + 5.6, fz), 5.2, BC.Iron, {
		Name = "Furnace",
		Material = Enum.Material.CorrodedMetal,
	})
	box(furn, CFrame.new(fx, B_FLOOR + 5.6, fz), Vector3.new(5.2, 5.2, 5.2), BC.Iron, Enum.Material.CorrodedMetal, {
		Name = "FurnaceDome",
		Shape = Enum.PartType.Ball,
	})
	box(
		furn,
		CFrame.new(fx - 2.62, B_FLOOR + 2.6, fz),
		Vector3.new(0.24, 1.6, 1.9),
		BC.Rust,
		Enum.Material.CorrodedMetal,
		{
			Name = "FireDoor",
		}
	)
	box(
		furn,
		CFrame.new(fx - 2.62, B_FLOOR + 1.15, fz),
		Vector3.new(0.24, 0.7, 1.4),
		BC.Rust,
		Enum.Material.CorrodedMetal,
		{
			Name = "AshDoor",
		}
	)
	decoBox(
		furn,
		CFrame.new(fx - 2.8, B_FLOOR + 2.6, fz + 0.6),
		Vector3.new(0.16, 0.16, 0.6),
		C.Metal,
		Enum.Material.Metal,
		{
			Name = "Handle",
		}
	)
	searchable(furnace, "Furnace", "Basement", { time = 1.8 })
	pipe(
		furn,
		Vector3.new(fx, B_FLOOR + 7.6, fz),
		Vector3.new(fx, B_CEIL, fz),
		1.4,
		BC.Iron,
		merged(DECO, { Name = "Flue" })
	)
	pipe(furn, Vector3.new(fx, -1.85, fz), Vector3.new(-12, -1.85, fz), 1.1, BC.Pipe, merged(DECO, { Name = "Duct" }))
	pipe(furn, Vector3.new(fx, -1.85, fz), Vector3.new(fx, -1.85, 7.6), 1.1, BC.Pipe, merged(DECO, { Name = "Duct" }))
	-- Pipes along the ceiling.
	for _, z in { 7, -6.6 } do
		pipe(furn, Vector3.new(-15.5, -1.6, z), Vector3.new(15, -1.6, z), 0.8, BC.Pipe, merged(DECO, { Name = "Pipe" }))
	end
	-- The water heater in the corner, its pilot still burning.
	pipe(furn, Vector3.new(-13.2, B_FLOOR, 6.2), Vector3.new(-13.2, B_FLOOR + 6, 6.2), 2.4, BC.Enamel, {
		Name = "WaterHeater",
		Material = Enum.Material.SmoothPlastic,
	})
	pipe(
		furn,
		Vector3.new(-13.2, B_FLOOR + 6, 6.2),
		Vector3.new(-13.2, B_FLOOR + 6.3, 6.2),
		2,
		BC.Pipe,
		merged(DECO, { Name = "HeaterCap" })
	)
	pipe(
		furn,
		Vector3.new(-13.2, B_FLOOR + 6.3, 6.2),
		Vector3.new(-13.2, B_CEIL, 6.2),
		0.4,
		BC.Pipe,
		merged(DECO, {
			Name = "Pipe",
		})
	)
	local pilot = decoBox(
		furn,
		CFrame.new(-11.98, B_FLOOR + 0.8, 6.2),
		Vector3.new(0.06, 0.35, 0.5),
		Color3.fromRGB(90, 140, 255),
		Enum.Material.Neon,
		{ Name = "Pilot" }
	)
	Build.new("PointLight", {
		Name = "PilotLight",
		Range = 4,
		Brightness = 0.45,
		Color = Color3.fromRGB(120, 160, 255),
		Shadows = false,
		Parent = pilot,
	})
	-- Workbench on the west wall: pegboard, tools, a toolbox.
	box(furn, CFrame.new(-14.5, B_FLOOR + 2.9, -2), Vector3.new(2, 0.2, 6), C.Wood, Enum.Material.Wood, {
		Name = "Workbench",
	})
	box(furn, CFrame.new(-14.5, B_FLOOR + 0.6, -2), Vector3.new(1.8, 0.15, 5.6), C.Wood, Enum.Material.Wood)
	for _, x in { -15.3, -13.7 } do
		for _, z in { -4.8, 0.8 } do
			box(furn, CFrame.new(x, B_FLOOR + 1.4, z), Vector3.new(0.25, 2.8, 0.25), C.DarkWood, Enum.Material.Wood)
		end
	end
	decoBox(
		furn,
		CFrame.new(-15.46, B_FLOOR + 4.8, -2),
		Vector3.new(0.08, 3, 5.6),
		Color3.fromRGB(120, 96, 66),
		Enum.Material.Wood,
		{
			Name = "Pegboard",
		}
	)
	for k = 0, 4 do
		local len = 0.9 + deco:NextNumber() * 0.8
		decoBox(
			furn,
			CFrame.new(-15.38, B_FLOOR + 4.6 + (deco:NextNumber() - 0.5) * 1.4, -4.2 + k * 1.1)
				* CFrame.Angles(math.rad((deco:NextNumber() - 0.5) * 40), 0, 0),
			Vector3.new(0.08, len, 0.18),
			Color3.fromRGB(40, 40, 42),
			Enum.Material.Metal,
			{ Name = "Tool" }
		)
	end
	local toolbox = box(
		furn,
		CFrame.new(-14.4, B_FLOOR + 3.35, -0.4),
		Vector3.new(1, 0.7, 1.8),
		Color3.fromRGB(130, 30, 26),
		Enum.Material.Metal,
		{ Name = "Toolbox" }
	)
	searchable(toolbox, "Toolbox", "Basement")
	addFuseSpawn("Basement", CFrame.new(-14.5, B_FLOOR + 3.25, -3.6))
	-- Drums in the corner by the gym stairs.
	propOr(
		creatorProps,
		"RustyDrum",
		CFrame.new(14, B_FLOOR, 6.6) * CFrame.Angles(0, 0.4, 0),
		Vector3.new(2, 2.9, 2),
		BC.Rust
	)
	propOr(
		creatorProps,
		"RustyDrum",
		CFrame.new(13.9, B_FLOOR, 4.3) * CFrame.Angles(0, -0.9, 0),
		Vector3.new(2, 2.9, 2),
		BC.Rust
	)
	tintLocker(locker(furn, CFrame.new(5.2, B_FLOOR, -7.1) * CFrame.Angles(0, math.pi, 0), true))
	emergencyLight(furn, CFrame.new(15, B_FLOOR + 6.6, 1) * CFrame.Angles(0, math.pi / 2, 0))
	exitSign(furn, CFrame.new(10, B_CEIL - 0.6, 8), true)
	exitSign(furn, CFrame.new(-11.5, B_CEIL - 0.6, -8), true)
	ceilingLight(furn, -7, 0, "flicker", true, B_CEIL)
	ceilingLight(furn, 4, 3, nil, nil, B_CEIL)
	papers(furn, -15.5, 15, -8.5, 8.5, 5, B_FLOOR)
	table.insert(data.PatrolPoints, B_SPOTS.Furnace)
	table.insert(data.CoinSpawns, Vector3.new(-3, B_FLOOR + 1.2, 4))

	-- Archive (x -15.5..6, z 9.5..30): the school's first classroom, now its records. ----------
	local board =
		box(arch, CFrame.new(-5, B_FLOOR + 4.3, 29.8), Vector3.new(10.6, 4.8, 0.3), C.DarkWood, Enum.Material.Wood)
	local slate = box(
		arch,
		board.CFrame * CFrame.new(0, 0, -0.1),
		Vector3.new(10, 4.2, 0.2),
		C.Chalk,
		Enum.Material.Slate,
		{ Name = "Chalkboard" }
	)
	Build.label(slate, "EYES FORWARD.\nHANDS ON YOUR DESKS.", {
		Font = Enum.Font.PermanentMarker,
		TextColor3 = Color3.fromRGB(205, 205, 195),
		TextTransparency = 0.3,
	})
	local oldDesk =
		box(arch, CFrame.new(-5, B_FLOOR + 1.5, 26.8), Vector3.new(5, 3, 2.4), C.DarkWood, Enum.Material.Wood, {
			Name = "OldDesk",
		})
	searchable(oldDesk, "Old desk", "Basement")
	creator(creatorProps, "Globe", CFrame.new(-6.6, B_FLOOR + 3, 26.8) * CFrame.Angles(0, 2.4, 0))
	creator(creatorProps, "OldBooks", CFrame.new(-3.4, B_FLOOR + 3, 26.6) * CFrame.Angles(0, 0.3, 0))
	-- Two rows of desks facing the board, pushed about.
	for _, z in { 18, 23 } do
		for _, x in { -10, -4.5, 1 } do
			local cf = CFrame.new(x + (deco:NextNumber() - 0.5) * 0.8, B_FLOOR, z + (deco:NextNumber() - 0.5) * 0.6)
				* CFrame.Angles(0, math.rad((deco:NextNumber() - 0.5) * 30), 0)
			if not creator(creatorProps, "StudentDesk", cf * CFrame.Angles(0, math.pi, 0)) then
				desk(arch, cf, false)
			end
		end
	end
	-- Filing cabinets down the west wall, bookcases either side of the door.
	for k, z in { 18.1, 20.4, 22.7 } do
		local part = propOr(
			creatorProps,
			"FilingCabinet",
			CFrame.new(-14.45, B_FLOOR, z) * CFrame.Angles(0, -math.pi / 2, 0),
			Vector3.new(2.06, 4.4, 2.01),
			Color3.fromRGB(96, 100, 96)
		)
		if k < 3 then
			searchable(part, "Filing cabinet", "Basement")
		end
	end
	for k, x in { -12.5, 1.5 } do
		local part = propOr(
			creatorProps,
			"Bookcase",
			CFrame.new(x, B_FLOOR, 10.75) * CFrame.Angles(0, math.pi, 0),
			Vector3.new(4.41, 7.5, 2.44),
			C.DarkWood
		)
		if k == 2 then
			searchable(part, "Bookcase", "Basement")
		end
	end
	-- Every box down here opens (an empty one says so): a box you can't search is one you keep
	-- trying. A stack is one search, on its bottom box.
	local function searchBox(m: Model?, label: string)
		local part = m and biggestPart(m)
		if part then
			searchable(part, label, "Basement")
		end
	end
	local records =
		recordBox(arch, CFrame.new(2.8, B_FLOOR, 27.6) * CFrame.Angles(0, math.pi / 2 + 0.15, 0), "RECORDS\n1987")
	recordBox(arch, CFrame.new(2.7, B_FLOOR + 1.6, 27.5) * CFrame.Angles(0, math.pi / 2 - 0.2, 0), "RECORDS\n1986")
	searchable(records, "Record boxes", "Basement")
	searchBox(
		creator(creatorProps, "CardboardBox", CFrame.new(4.6, B_FLOOR, 25.6) * CFrame.Angles(0, -0.35, 0)),
		"Cardboard box"
	)
	locker(arch, CFrame.new(-13.1, B_FLOOR, 15) * CFrame.Angles(0, -math.pi / 2, 0), true, C.Wood, 3.6)
	emergencyLight(arch, CFrame.new(-15.5, B_FLOOR + 6.6, 26) * CFrame.Angles(0, -math.pi / 2, 0))
	ceilingLight(arch, -5, 15, nil, true, B_CEIL)
	ceilingLight(arch, -5, 24.5, nil, nil, B_CEIL)
	papers(arch, -15.5, 6, 9.5, 30, 10, B_FLOOR)
	table.insert(data.PatrolPoints, B_SPOTS.Archive)

	-- Storage (x -7.5..8, z -32..-9.5): shelving, crates, the nursery's old crib, lost property, ---
	-- and vent C's mouth high on the east wall (built with the vent).
	local shelfA = shelving(store, -7.4, -5.4, -27, -21)
	local shelfB = shelving(store, -7.4, -5.4, -19, -13, 2)
	searchable(shelfA, "Storage shelf", "Basement")
	searchable(shelfB, "Storage shelf", "Basement")
	addFuseSpawn("Basement", CFrame.new(-6.4, B_FLOOR + 2.51, -16))
	local crate = propOr(
		creatorProps,
		"Crate",
		CFrame.new(5.4, B_FLOOR, -11.7) * CFrame.Angles(0, math.rad(8), 0),
		Vector3.new(3, 3, 3),
		C.Wood
	)
	searchable(crate, "Crate", "Basement")
	creator(creatorProps, "Crate", CFrame.new(5.3, B_FLOOR + 3, -11.8) * CFrame.Angles(0, math.rad(-9), 0))
	searchBox(
		creator(creatorProps, "Crate", CFrame.new(-0.8, B_FLOOR, -30.4) * CFrame.Angles(0, math.rad(-6), 0)),
		"Crate"
	)
	creator(creatorProps, "CardboardBox", CFrame.new(-0.7, B_FLOOR + 3, -30.5) * CFrame.Angles(0, 0.4, 0))
	creator(creatorProps, "Crib", CFrame.new(-5.2, B_FLOOR, -30.6) * CFrame.Angles(0, math.pi, 0))
	searchBox(
		creator(creatorProps, "CardboardBox", CFrame.new(-5, B_FLOOR, -11.6) * CFrame.Angles(0, 0.35, 0)),
		"Cardboard box"
	)
	searchBox(
		creator(creatorProps, "CardboardBox", CFrame.new(-6.2, B_FLOOR, -20) * CFrame.Angles(0, 1.5, 0)),
		"Cardboard box"
	)
	searchBox(creator(creatorProps, "OpenBox", CFrame.new(-3.4, B_FLOOR, -27.5) * CFrame.Angles(0, -0.45, 0)), "Box")
	-- Lost property: a bin of children's coats and shoes nobody came back for.
	local bin =
		box(store, CFrame.new(6.6, B_FLOOR + 0.95, -22.5), Vector3.new(2, 1.9, 3), C.Wood, Enum.Material.WoodPlanks, {
			Name = "LostAndFound",
		})
	for _ = 1, 4 do
		decoBox(
			store,
			CFrame.new(6.6 + (deco:NextNumber() - 0.5) * 0.9, B_FLOOR + 1.98, -22.5 + (deco:NextNumber() - 0.5) * 2)
				* CFrame.Angles(0, deco:NextNumber() * 6.28, 0),
			Vector3.new(0.9 + deco:NextNumber() * 0.6, 0.12, 0.8 + deco:NextNumber() * 0.6),
			Color3.fromHSV(deco:NextNumber(), 0.45, 0.4),
			Enum.Material.Fabric,
			{ Name = "Clothes" }
		)
	end
	local tag = decoBox(
		store,
		CFrame.new(5.58, B_FLOOR + 1.3, -22.5) * CFrame.Angles(0, math.pi / 2, 0), -- (facing west, into the room)
		Vector3.new(1.8, 0.6, 0.03),
		Color3.fromRGB(200, 194, 170),
		Enum.Material.SmoothPlastic,
		{ Name = "Tag" }
	)
	Build.label(tag, "LOST & FOUND", { Font = Enum.Font.PermanentMarker, TextColor3 = Color3.fromRGB(40, 40, 60) })
	searchable(bin, "Lost and found", "Basement")
	tintLocker(locker(store, CFrame.new(5, B_FLOOR, -30.6) * CFrame.Angles(0, math.pi, 0), true))
	emergencyLight(store, CFrame.new(-3, B_FLOOR + 6.6, -32) * CFrame.Angles(0, math.pi, 0))
	ceilingLight(store, 0, -14.5, nil, true, B_CEIL)
	ceilingLight(store, 0, -26, nil, nil, B_CEIL)
	papers(store, -7.5, 8, -32, -9.5, 6, B_FLOOR)
	table.insert(data.PatrolPoints, B_SPOTS.Storage)
	table.insert(data.CoinSpawns, Vector3.new(2.5, B_FLOOR + 1.2, -24))
end

-- One vent: the duct, its grates (or vent C's mouth and ladder), the prompts, and what
-- Survivors needs to run the crawl. Adds its grates' keep-clear patches to `keep`.
local function buildVent(parent: Instance, v, keep: { { number } })
	local m = Build.model("Vent" .. v.name, parent)
	local a, b = v.from, v.to
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	local across = Vector2.new(-dir.Y, dir.X)
	local yIn0, yIn1, T, HALF = -3.8, -0.8, 0.2, DUCT_HALF
	-- (u along the duct from `a`, w across it.)
	local function plate(u0: number, u1: number, w0: number, w1: number, y0: number, y1: number, name: string): Part
		local p0, p1 = a + dir * u0 + across * w0, a + dir * u1 + across * w1
		return Build.block(
			m,
			Vector3.new(math.min(p0.X, p1.X), y0, math.min(p0.Y, p1.Y)),
			Vector3.new(math.max(p0.X, p1.X), y1, math.max(p0.Y, p1.Y)),
			{ Name = name, Color = BC.Duct, Material = Enum.Material.Metal, CastShadow = false }
		)
	end
	local uA = -HALF - T
	local uB = if v.mouth then len else len + HALF + T
	local floorPlate = plate(uA, uB, -HALF - T, HALF + T, yIn0 - T, yIn0, "DuctFloor")
	plate(uA, uB, -HALF - T, -HALF, yIn0, yIn1 + T, "DuctSide")
	plate(uA, uB, HALF, HALF + T, yIn0, yIn1 + T, "DuctSide")
	-- (Open under each grate, up to the floor slab.)
	plate(HALF, if v.mouth then len else len - HALF, -HALF, HALF, yIn1, yIn1 + T, "DuctTop")
	plate(uA, -HALF, -HALF, HALF, yIn0, yIn1 + T, "DuctEnd")
	if not v.mouth then
		plate(len + HALF, uB, -HALF, HALF, yIn0, yIn1 + T, "DuctEnd")
	end
	stains(floorPlate, Enum.NormalId.Top, 3)
	local look = CFrame.lookAt(Vector3.zero, Vector3.new(dir.X, 0, dir.Y)) -- local X across the duct
	for u = 2, len - 1, 4 do
		local c = a + dir * u
		local cf = CFrame.new(c.X, 0, c.Y) * look
		decoBox(
			m,
			cf + Vector3.new(0, yIn0 + 0.01, 0),
			Vector3.new(HALF * 2, 0.02, 0.12),
			BC.DuctSeam,
			Enum.Material.Metal,
			{
				Name = "Seam",
			}
		)
		for _, sx in { -1, 1 } do
			decoBox(
				m,
				cf * CFrame.new(sx * (HALF - 0.01), (yIn0 + yIn1) / 2, 0),
				Vector3.new(0.02, yIn1 - yIn0, 0.12),
				BC.DuctSeam,
				Enum.Material.Metal,
				{ Name = "Seam" }
			)
		end
	end
	if v.scratch then
		-- Scratched into the sheet metal by someone who waited in here.
		local c = a + dir * (len * 0.55) + across * (HALF - 0.012)
		local pos = Vector3.new(c.X, -2.4, c.Y)
		local scratches = decoBox(
			m,
			CFrame.lookAt(pos, pos - Vector3.new(across.X, 0, across.Y)),
			Vector3.new(3.2, 0.9, 0.02),
			BC.Duct,
			Enum.Material.Metal,
			{ Name = "Scratches", Transparency = 1 }
		)
		Build.label(scratches, v.scratch, {
			Font = Enum.Font.PermanentMarker,
			TextColor3 = Color3.fromRGB(170, 170, 166),
			TextTransparency = 0.35,
			PixelsPerStud = 30,
		})
	end

	local function prompt(cf: CFrame, action: string): ProximityPrompt
		local anchor = Build.part({
			Name = "VentPrompt",
			Size = Vector3.new(1, 1, 1),
			CFrame = cf,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = m,
		})
		return Build.new("ProximityPrompt", {
			ActionText = action,
			ObjectText = "Vent",
			KeyboardKeyCode = Enum.KeyCode.E,
			HoldDuration = 0.4,
			MaxActivationDistance = 6,
			RequiresLineOfSight = false,
			Parent = anchor,
		})
	end
	-- A floor grate (swings up when someone goes through: Survivors.crawl).
	local function grateEnd(c: Vector2, out: Vector2)
		local home = CFrame.lookAt(Vector3.new(c.X, FLOOR, c.Y), Vector3.new(c.X + out.X, FLOOR, c.Y + out.Y))
		local g = Build.model("VentGrate", m)
		local S = 4.2
		for _, e in
			{
				{ 0, S / 2 - 0.15, S, 0.3 },
				{ 0, -(S / 2 - 0.15), S, 0.3 },
				{ S / 2 - 0.15, 0, 0.3, S - 0.6 },
				{ -(S / 2 - 0.15), 0, 0.3, S - 0.6 },
			}
		do
			decoBox(
				g,
				home * CFrame.new(e[1], 0.06, e[2]),
				Vector3.new(e[3], 0.12, e[4]),
				BC.Grate,
				Enum.Material.Metal,
				{
					Name = "GrateFrame",
					CastShadow = true,
				}
			)
		end
		for k = -3, 3 do
			decoBox(
				g,
				home * CFrame.new(k * 0.5, 0.05, 0),
				Vector3.new(0.14, 0.08, S - 0.6),
				BC.Grate,
				Enum.Material.Metal,
				{
					Name = "Slat",
					CastShadow = true,
				}
			)
		end
		g.WorldPivot = home
		decoBox(m, home * CFrame.new(0, 0.006, 0), Vector3.new(S - 0.6, 0.012, S - 0.6), Color3.fromRGB(8, 8, 9), nil, {
			Name = "GrateDark",
		})
		-- From inside: the grille against the slab's underside, a little light through it.
		local under = decoBox(
			m,
			home * CFrame.new(0, -0.63 - FLOOR, 0),
			Vector3.new(HALF * 2, 0.05, HALF * 2),
			Color3.fromRGB(34, 38, 46),
			nil,
			{ Name = "GrateUnder" }
		)
		for k = -3, 3 do
			decoBox(m, under.CFrame * CFrame.new(k * 0.5, -0.06, 0), Vector3.new(0.14, 0.07, HALF * 2), BC.Grate, nil, {
				Name = "Slat",
			})
		end
		Build.new("PointLight", {
			Name = "GrateLeak",
			Range = 6,
			Brightness = 0.18,
			Color = Color3.fromRGB(150, 165, 200),
			Shadows = false,
			Parent = under,
		})
		local ext = 2
		table.insert(keep, {
			c.X - 2.2 + math.min(0, out.X) * ext,
			c.X + 2.2 + math.max(0, out.X) * ext,
			c.Y - 2.2 + math.min(0, out.Y) * ext,
			c.Y + 2.2 + math.max(0, out.Y) * ext,
		})
		return {
			Prompt = prompt(home * CFrame.new(0, 1.2, 0), "Crawl in"),
			Grate = g,
			Home = home,
			Hinge = CFrame.new(0, 0, S / 2 - 0.05), -- its inner edge: it swings up away from you
			Sound = home.Position,
		}
	end
	-- Vent C's end: the duct opens high in the storage room's wall; a ladder below, the
	-- grille that covered it lying where it was kicked off.
	local function mouthEnd(c: Vector2, out: Vector2)
		local wallIn = c + out -- the wall's inner face
		local foot = wallIn + out * 0.35
		for _, s in { -0.85, 0.85 } do
			local p = foot + across * s
			decoBox(
				m,
				CFrame.new(p.X, (B_FLOOR + yIn0) / 2, p.Y),
				Vector3.new(0.22, yIn0 - B_FLOOR, 0.22),
				BC.Rail,
				Enum.Material.Metal,
				{ Name = "LadderRail", CastShadow = true }
			)
		end
		for y = B_FLOOR + 0.9, yIn0 - 0.4, 0.9 do
			decoBox(
				m,
				CFrame.lookAt(Vector3.new(foot.X, y, foot.Y), Vector3.new(foot.X + out.X, y, foot.Y + out.Y)),
				Vector3.new(1.7, 0.14, 0.14),
				BC.Rail,
				Enum.Material.Metal,
				{ Name = "Rung", CastShadow = true }
			)
		end
		local g = wallIn + out * 0.3 + across * 2.9
		decoBox(
			m,
			CFrame.lookAt(Vector3.new(g.X, B_FLOOR + 1.28, g.Y), Vector3.new(g.X + out.X, B_FLOOR + 1.28, g.Y + out.Y))
				* CFrame.Angles(math.rad(10), 0, 0),
			Vector3.new(HALF * 2, 2.6, 0.1),
			BC.Grate,
			Enum.Material.Metal,
			{ Name = "FallenGrille", CastShadow = true }
		)
		local spot = foot + out * 0.6
		return {
			Prompt = prompt(CFrame.new(spot.X, B_FLOOR + 2.5, spot.Y), "Climb in"),
			Sound = Vector3.new(c.X, DUCT_EYE, c.Y),
		}
	end

	-- The crawler's eye follows this: down through the grate, along the duct, out again.
	local function at3(p: Vector2, y: number): Vector3
		return Vector3.new(p.X, y, p.Y)
	end
	local path = { at3(a, FLOOR + 1.8), at3(a, DUCT_EYE) }
	if v.mouth then
		table.insert(path, at3(b + dir * 0.6, DUCT_EYE)) -- in the mouth
		table.insert(path, at3(b + dir * 2, DUCT_EYE)) -- out over the ladder
		table.insert(path, at3(b + dir * 2, B_FLOOR + 4.2)) -- down it
	else
		table.insert(path, at3(b, DUCT_EYE))
		table.insert(path, at3(b, FLOOR + 1.8))
	end
	local cum = { 0 }
	for i = 2, #path do
		cum[i] = cum[i - 1] + (path[i] - path[i - 1]).Magnitude
	end
	-- Where the hidden body lies: well inside the duct, never under an open end.
	local b0, b1 = cum[2] + 2.5, cum[3] - (if v.mouth then 3.5 else 2.5)
	if b1 < b0 then
		b0 = (cum[2] + cum[3]) / 2
		b1 = b0
	end
	local function exitAt(p: Vector3, out: Vector2, floorY: number, d: number): CFrame
		local pos = Vector3.new(p.X + out.X * d, floorY + 3, p.Z + out.Y * d)
		return CFrame.lookAt(pos, pos + Vector3.new(out.X, 0, out.Y))
	end
	local e1 = grateEnd(a, -dir)
	e1.Exit = exitAt(path[1], -dir, FLOOR, 2.6)
	e1.Room = v.rooms[1]
	local e2 = if v.mouth then mouthEnd(b, dir) else grateEnd(b, dir)
	e2.Exit = if v.mouth then exitAt(path[#path], dir, B_FLOOR, 1.3) else exitAt(path[#path], dir, FLOOR, 2.6)
	e2.Room = v.rooms[2]
	table.insert(data.Vents, {
		Name = v.name,
		Model = m,
		Path = path,
		Cum = cum,
		Length = cum[#cum],
		Hold = { 2, 3 }, -- the stretch you crawl yourself (path points); the rest is climbing
		Body = { b0, b1 },
		Ends = { e1, e2 },
	})
end

-- Decoration the clutter pass dropped over a stairwell goes; a loose ball rolls off the top.
local function clearStairHoles(props: Instance)
	local function hole(p: Vector3, pad: number)
		for _, s in STAIRS do
			if p.X > s.x0 - pad and p.X < s.x1 + pad and p.Z > s.z0 - pad and p.Z < s.z1 + pad then
				return s
			end
		end
		return nil
	end
	for _, name in { "Gym", "Music", "Clutter" } do
		local folder = props:FindFirstChild(name)
		for _, d in if folder then folder:GetDescendants() else {} do
			if d:IsA("BasePart") and d.Position.Y > FLOOR - 0.5 and d.Position.Y < FLOOR + 3 then
				local s = hole(d.Position, 1.2)
				if s and d.CanCollide then
					local out = if s.topZ > (s.z0 + s.z1) / 2 then 1 else -1
					d.Position = Vector3.new(d.Position.X, d.Position.Y, s.topZ + out * 2.4)
				elseif s then
					d:Destroy()
				end
			end
		end
	end
	for i = #data.CoinSpawns, 1, -1 do
		local p = data.CoinSpawns[i]
		if p.Y > FLOOR - 0.5 and hole(p, 1) then
			table.remove(data.CoinSpawns, i)
		end
	end
end

local function buildUnderground(model: Instance, props: Instance, seed: number)
	local saved = deco
	deco = Random.new(seed + 303)
	carveUnderground()
	local basement = Build.model("Basement", model)
	buildBasement(basement)
	local stairs = Build.folder("Stairs", basement)
	for _, s in STAIRS do
		buildStairs(stairs, s)
	end
	local keep = table.clone(KEEP_CLEAR)
	local vents = Build.folder("Vents", model)
	for _, v in VENTS do
		buildVent(vents, v, keep)
	end
	clearStairHoles(props)
	local blockers = Build.folder("KeepClear", model)
	for _, r in keep do
		Build.block(blockers, Vector3.new(r[1], FLOOR + 0.05, r[3]), Vector3.new(r[2], FLOOR + 8, r[4]), {
			Name = "KeepClear",
			Transparency = 1,
			CastShadow = false,
			CanTouch = false,
		})
	end
	deco = saved
end

function School.build(parent: Instance, seed: number?)
	local rng = Random.new(seed or 1337)
	deco = Random.new((seed or 1337) + 101)
	data = {
		PatrolPoints = {},
		FuseSpawns = {},
		CoinSpawns = {},
		Lockers = {},
		PlainLockers = {},
		Searchables = {},
		Doors = {},
		Lights = {},
		Vents = {}, -- Survivors.registerVents (crawl-through ducts)
		Basement = table.clone(B_SPOTS), -- { Furnace, Archive, Storage } = a spot on each room's floor
		Floor = FLOOR,
		Bounds = { Min = Vector3.new(MIN_X, B_FLOOR - 2, MIN_Z), Max = Vector3.new(MAX_X, FLOOR + H, MAX_Z) },
		FrontDoor = Vector3.new(0, FLOOR + 3, MIN_Z + 4),
		Outside = Vector3.new(0, 3, MIN_Z - 10),
	}
	local model = Build.model("School", parent)
	local shell = Build.folder("Shell", model)
	local props = Build.folder("Props", model)
	buildShell(shell, rng)
	rainAnchors(model)
	buildCorridor(props, rng)
	for _, room in ROOMS do
		local roomFolder = Build.folder(room.id, props)
		if room.kind == "Classroom" then
			buildClassroom(roomFolder, room, rng)
		elseif room.kind == "Gym" then
			buildGym(roomFolder, room, rng)
		elseif room.kind == "Library" then
			buildLibrary(roomFolder, room, rng)
		elseif room.kind == "Cafeteria" then
			buildCafeteria(roomFolder, room, rng)
		elseif room.kind == "Restroom" then
			buildRestroom(roomFolder, room, rng)
		elseif room.kind == "Music" then
			buildMusic(roomFolder, room, rng)
		elseif room.kind == "Generator" then
			buildGenerator(roomFolder, room, rng)
		elseif room.kind == "Office" then
			buildOffice(roomFolder, room, rng)
		elseif room.kind == "Entrance" then
			buildEntrance(roomFolder, room, rng)
		end
	end
	-- The doors Night 1 locks: the boiler room and the principal's office.
	local doors = Build.folder("Doors", props)
	schoolDoor(doors, "BoilerDoor", -100, -8, 6, 95)
	schoolDoor(doors, "PrincipalDoor", 30, -46, 6, 95)
	-- Clutter: papers everywhere and knocked-out ceiling tiles (kept clear of fixtures).
	local clutter = Build.folder("Clutter", props)
	local PAPERS = {
		Classroom = 14,
		Corridor = 40,
		Library = 18,
		Office = 16,
		Cafeteria = 12,
		Entrance = 10,
		Music = 8,
		Gym = 8,
		Restroom = 4,
		Generator = 4,
	}
	local TILES =
		{ Classroom = 4, Corridor = 7, Library = 3, Office = 3, Cafeteria = 4, Entrance = 2, Music = 3, Restroom = 2 }
	for _, room in ROOMS do
		papers(clutter, room.min.X, room.max.X, room.min.Y, room.max.Y, PAPERS[room.kind] or 0)
		if TILES[room.kind] then
			brokenTiles(clutter, room.min.X, room.max.X, room.min.Y, room.max.Y, TILES[room.kind])
		end
	end
	-- The basement, its stairs, the vents (and what's kept clear for them until addHides).
	buildUnderground(model, props, seed or 1337)
	data.Model = model
	return data
end

-- More places to hide (Night 1 fields two monsters, and a room with one closet is a trap): extra
-- closets against free stretches of wall, added once everything else is built (props included).
-- A spot is only used if the closet's body and the space you step out into are both clear, the
-- wall behind is solid (no doorway, no window), and it isn't on top of another hiding place or a
-- fuse spawn. Deterministic: same spots every build.
local EXTRA_HIDES = {
	Classroom = 2,
	Gym = 3,
	Library = 2,
	Cafeteria = 3,
	Music = 1,
	Restroom = 1,
	Entrance = 1, -- (everyone comes in this way: a coat closet off the hall)
	-- (None in the boiler room or the office: Night 1 locks them, and a closet's prompt could be
	-- reached through the wall before the door's open.)
}
local HIDE_LOOK: { [string]: { any } } = {
	Classroom = { C.Wood, 3.6 },
	Library = { C.DarkWood, 3.6 },
	Office = { C.DarkWood, 3.6 },
	Music = { C.Wood, 3.6 },
	Entrance = { C.DarkWood, 3.6 },
	Gym = { Color3.fromRGB(90, 110, 120) },
	Restroom = { Color3.fromRGB(90, 110, 120) },
	Generator = { Color3.fromRGB(70, 74, 70) },
}

function School.addHides(): number
	local model = data.Model
	local folder = Build.folder("ExtraHides", model:FindFirstChild("Props") or model)
	local overlap = OverlapParams.new()
	overlap.RespectCanCollide = true
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	rays.IgnoreWater = true
	local taken: { Vector3 } = {}
	for _, l in data.Lockers do
		table.insert(taken, l.Inside.Position)
	end
	local fuses: { Vector3 } = {}
	for _, f in data.FuseSpawns do
		table.insert(fuses, f.CFrame.Position)
	end
	local function near(list: { Vector3 }, p: Vector3, d: number): boolean
		for _, q in list do
			-- (Same floor only: the basement's closets and fuses don't crowd the rooms above.)
			if (q.Y < FLOOR - 2) == (p.Y < FLOOR - 2) and Vector3.new(q.X - p.X, 0, q.Z - p.Z).Magnitude < d then
				return true
			end
		end
		return false
	end
	local pick = Random.new(4242)
	local added = 0
	for _, room in ROOMS do
		local want = EXTRA_HIDES[room.kind] or 0
		local look = HIDE_LOOK[room.kind] or {}
		local W = look[2] or 3
		local mn, mx = room.min, room.max
		local cands: { CFrame } = {}
		for z = mn.Y + 5, mx.Y - 5, 3 do
			table.insert(cands, CFrame.new(mn.X + 2.4, FLOOR, z) * CFrame.Angles(0, -math.pi / 2, 0))
			table.insert(cands, CFrame.new(mx.X - 2.4, FLOOR, z) * CFrame.Angles(0, math.pi / 2, 0))
		end
		for x = mn.X + 5, mx.X - 5, 3 do
			table.insert(cands, CFrame.new(x, FLOOR, mn.Y + 2.4) * CFrame.Angles(0, math.pi, 0))
			table.insert(cands, CFrame.new(x, FLOOR, mx.Y - 2.4))
		end
		-- (Shuffled so a room's extras spread round its walls instead of bunching on the first.)
		for i = #cands, 2, -1 do
			local j = pick:NextInteger(1, i)
			cands[i], cands[j] = cands[j], cands[i]
		end
		local placed = 0
		for _, cf in cands do
			if placed >= want then
				break
			end
			local p = cf.Position
			if near(taken, p, 7) or near(fuses, p, 3.5) then
				continue
			end
			-- The closet's own space and the space in front of it, both empty.
			if
				#workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3.75, 0), Vector3.new(W + 0.3, 6.5, 2.2), overlap) > 0
			then
				continue
			end
			if #workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3.2, -3.3), Vector3.new(3, 5.2, 2.8), overlap) > 0 then
				continue
			end
			-- Solid, opaque wall right behind it, all the way across (a doorway or window fails).
			local solid = true
			for _, ox in { -W / 2 + 0.3, 0, W / 2 - 0.3 } do
				for _, oy in { 2.5, 6.2 } do
					local from = (cf * CFrame.new(ox, oy, -0.2)).Position
					local hit = workspace:Raycast(from, -cf.LookVector * 3.4, rays)
					if not hit or hit.Instance.Transparency > 0.3 then
						solid = false
					end
				end
			end
			-- And floor under where you'd step out.
			local floorHit = workspace:Raycast((cf * CFrame.new(0, 2, -3.3)).Position, Vector3.new(0, -4, 0), rays)
			if not solid or not floorHit then
				continue
			end
			local m = locker(folder, cf, true, look[1], look[2])
			if not look[1] then
				tintLocker(m)
			end
			table.insert(taken, p)
			placed += 1
			added += 1
		end
	end
	-- The doorways, stairs and grates were only kept clear for Props and the closets above.
	local blockers = model:FindFirstChild("KeepClear")
	if blockers then
		blockers:Destroy()
	end
	return added
end

-- (No floor to it: the basement, down to y -10.4 under the footprint, is inside too.)
function School.isInside(position: Vector3): boolean
	return position.X > MIN_X
		and position.X < MAX_X
		and position.Z > MIN_Z
		and position.Z < MAX_Z
		and position.Y < FLOOR + H
end

return School
