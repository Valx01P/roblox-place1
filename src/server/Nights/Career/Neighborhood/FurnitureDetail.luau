-- ModuleScript → Server.Nights.Career.Neighborhood.FurnitureDetail
-- The detailed builds of the houses' furniture and fittings (2026-12-14): the same pieces as
-- Neighborhood/Furniture's own builders, on the same footprints, with the same loot spots and the
-- same draws from the room's random stream (so every layout is the one it was), but built to read
-- as the real thing by torchlight: cushions and arms, legs and aprons, doors, drawers and knobs,
-- sunk basins and taps. Still plain parts (boxes, cylinders, balls): nothing here is a mesh, and
-- everything breaks (Career/Demolish) and comes back in the morning like the rest.
--
-- Furniture.luau holds THE SWITCH (DETAILED_FIXTURES). When it is on, each builder here replaces
-- the builder of the same name there; when it is off, this module builds nothing.
--
-- A detailed piece is one Model with its body as the PrimaryPart. Demolish takes a furniture
-- Model as one rigid piece (welded to that part), so the taps, knobs and cushions go with the
-- body they are on: nothing small is left hanging where the piece stood. (The old builds are
-- loose parts in the room's folder, each its own piece.) What hangs on the wall over a piece is
-- its own Model (a mirror, the wall cabinets, a pegboard): it stays up when the piece goes. A rug
-- stays loose, flat parts: a blast just takes it, as before.
-- Names: nothing here is called "Inside" (Demolish never moves that) or holds one of Albedo's
-- skip words (Hole, Pit, Gap, Slot...), so every colour goes through Map/Albedo like the rest;
-- but a pool table's "PocketHole", which is meant to stay black.
-- Small parts cast no shadow. Nothing here adds a light (the floor lamp keeps its own).
-- Clutter (books, cans, a cue) is never something Career/Loot sells.

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)

local M = Parts.M
local C = Parts.C
local part, deco = Parts.part, Parts.deco

type Spots = { loot: { CFrame }, big: { CFrame }, safe: Model?, speaker: BasePart? }
type Builder = (parent: Instance, cf: CFrame, rng: Random, o: { [string]: any }) -> Spots

local SMOOTH = M.SmoothPlastic
local CHROME = Color3.fromRGB(214, 218, 222) -- taps, handles, levers (Metal reads darker than its colour)
local DRAIN = Color3.fromRGB(74, 76, 80)
local SEAT = Color3.fromRGB(178, 180, 178) -- a toilet's seat and lid: a shade off the porcelain
local BOWL = Color3.fromRGB(136, 144, 150) -- the shade inside a bowl or a basin
local WATER = Color3.fromRGB(80, 114, 134)

local function at(cf: CFrame, x: number, y: number, z: number): CFrame
	return cf * CFrame.new(x, y, z)
end

local function spots(): Spots
	return { loot = {}, big = {} }
end

local function dark(c: Color3, k: number): Color3
	return c:Lerp(Color3.new(), k)
end

local function pale(c: Color3, k: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), k)
end

-- A box of the piece: centre (x, y, z) in the piece's frame, size (sx, sy, sz). `solid` collides
-- and casts a shadow; `slim` collides and casts none (legs, rails); `trim` is a detail (Parts.deco).
local function solid(
	m: Instance,
	cf: CFrame,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	return part(m, Vector3.new(sx, sy, sz), cf * CFrame.new(x, y, z), color, material, { Name = name })
end

local function slim(
	m: Instance,
	cf: CFrame,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	local p = part(m, Vector3.new(sx, sy, sz), cf * CFrame.new(x, y, z), color, material, { Name = name })
	p.CastShadow = false
	return p
end

local function trim(
	m: Instance,
	cf: CFrame,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	return deco(m, Vector3.new(sx, sy, sz), cf * CFrame.new(x, y, z), color, material, { Name = name })
end

-- A cylinder `len` long and `d` across, centred on `cf`, its axis along the piece's "x", "y" or
-- "z". `body`: it collides and casts a shadow (Parts.part); otherwise a detail (Parts.deco).
local function rod(
	m: Instance,
	cf: CFrame,
	d: number,
	len: number,
	axis: string,
	color: Color3,
	material: Enum.Material?,
	body: boolean?,
	props: { [string]: any }?
): Part
	local turn = if axis == "y"
		then CFrame.Angles(0, 0, math.rad(90))
		elseif axis == "z" then CFrame.Angles(0, math.rad(90), 0)
		else CFrame.identity
	local p = (if body then part else deco)(m, Vector3.new(len, d, d), cf * turn, color, material, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- Four square legs `t` thick and `h` tall, standing on the floor at (±hx, ±hz).
local function legs(
	m: Instance,
	cf: CFrame,
	hx: number,
	hz: number,
	h: number,
	t: number,
	color: Color3,
	material: Enum.Material
)
	for _, x in { -hx, hx } do
		for _, z in { -hz, hz } do
			slim(m, cf, x, h / 2, z, t, h, t, color, material, "Leg")
		end
	end
end

local D: { [string]: Builder } = {}

-- The kitchen ------------------------------------------------------------------------------------------------

-- The kitchen counter: a cabinet on a dark kick, doors with their knobs (in pairs), a worktop in
-- four slabs round a steel sink sunk into it (two bowls, a drain, a swan-neck tap with its
-- lever), an upstand along the wall. The sink is where the old one was (the same end, the same
-- 2 studs of worktop), so the loot spots are the old ones, on the long slab. Over it the wall
-- cabinets, their own piece, with their doors. `o.old`: the abandoned house's (dull steel, a
-- stained bowl).
function D.counter(p, cf, rng, o)
	local len = o.w or 10
	local cab = Parts.jitter(rng, o.cabinet or C.Cabinet, 0.08)
	local steel = if o.old then Color3.fromRGB(112, 108, 100) else CHROME
	local face = dark(cab, 0.08)
	local m = Parts.model("Counter", p)
	m.PrimaryPart = solid(m, cf, 0, 1.55, 0.1, len, 2.5, 2.2, cab, M.Wood, "Cabinet")
	slim(m, cf, 0, 0.15, 0.2, len - 0.1, 0.3, 1.9, dark(cab, 0.5), M.Wood, "Kick")
	-- (doors about 2 studs wide, hung in pairs: one panel a pair, its two knobs side by side)
	local n = math.max(2, math.floor(len / 2 + 0.5))
	local dw = len / n
	local i = 1
	while i <= n do
		local pair = i < n
		local w = if pair then dw * 2 else dw
		local x = -len / 2 + dw * (i - 1) + w / 2
		trim(m, cf, x, 1.5, -1.03, w - 0.1, 2.2, 0.06, face, M.Wood, "Door")
		for _, kx in if pair then { -0.14, 0.14 } else { -(w / 2 - 0.3) } do
			rod(m, at(cf, x + kx, 2.3, -1.09), 0.12, 0.08, "z", steel, M.Metal, false, { Name = "Knob" })
		end
		i += 2
	end
	local sx = len / 2 - 1.8
	local x0, x1 = -len / 2 - 0.05, len / 2 + 0.05
	local a, b = sx - 1, sx + 1
	solid(m, cf, (x0 + a) / 2, 2.95, 0, a - x0, 0.3, 2.5, C.Counter, M.Marble, "Worktop")
	solid(m, cf, (x1 + b) / 2, 2.95, 0, x1 - b, 0.3, 2.5, C.Counter, M.Marble, "Worktop")
	solid(m, cf, sx, 2.95, -1, 2, 0.3, 0.5, C.Counter, M.Marble, "Worktop")
	solid(m, cf, sx, 2.95, 0.85, 2, 0.3, 0.8, C.Counter, M.Marble, "Worktop")
	trim(m, cf, 0, 3.35, 1.2, len + 0.1, 0.5, 0.1, pale(C.Counter, 0.12), M.Marble, "Upstand")
	local basin = if o.old then Color3.fromRGB(96, 92, 84) else C.Steel
	trim(m, cf, sx, 2.825, -0.15, 2, 0.05, 1.2, basin, M.Metal, "Basin")
	trim(m, cf, sx + 0.2, 2.95, -0.15, 0.1, 0.2, 1.2, basin, M.Metal, "Basin")
	rod(m, at(cf, sx - 0.45, 2.86, -0.15), 0.28, 0.02, "y", DRAIN, M.Metal, false, { Name = "Drain" })
	rod(m, at(cf, sx, 3.55, 0.82), 0.16, 0.9, "y", steel, M.Metal, false, { Name = "Tap" })
	rod(m, at(cf, sx, 3.94, 0.5), 0.13, 0.76, "z", steel, M.Metal, false, { Name = "Tap" })
	trim(m, cf, sx + 0.3, 3.22, 0.82, 0.42, 0.08, 0.1, steel, M.Metal, "Tap")
	-- (the wall cabinets over it: their own piece, on the wall where they were)
	local wm = Parts.model("WallCabinet", p)
	wm.PrimaryPart = trim(wm, cf, 0, 7.3, 0.6, len, 2.4, 1.2, cab, M.Wood, "Cabinet")
	local doubles = math.max(1, math.floor(n / 2))
	local pw = len / doubles
	for k = 1, doubles do
		trim(wm, cf, -len / 2 + pw * (k - 0.5), 7.3, -0.02, pw - 0.12, 2.2, 0.05, face, M.Wood, "Door")
	end
	local s = spots()
	local x = -len / 2 + 1.4
	while x < sx - 2 do
		table.insert(s.loot, at(cf, x, 3.1, -0.1))
		x += 2.6
	end
	return s
end

-- (The game shows the stocked Creator Store fridge when there is one: this is what stands in.)
function D.fridge(p, cf, rng, _o)
	if Parts.fit("Fridge", p, cf, Vector3.new(3, 6.8, 2.9)) then
		return spots()
	end
	local col = Parts.jitter(rng, C.Appliance, 0.05)
	local m = Parts.model("Fridge", p)
	m.PrimaryPart = solid(m, cf, 0, 3.5, 0.1, 3, 6.6, 2.6, col, SMOOTH, "Body")
	slim(m, cf, 0, 0.1, 0.15, 2.8, 0.2, 2.3, C.Black, SMOOTH, "Kick")
	trim(m, cf, 0, 5.75, -1.25, 2.9, 1.9, 0.12, col, SMOOTH, "Door")
	trim(m, cf, 0, 2.5, -1.25, 2.9, 4.4, 0.12, col, SMOOTH, "Door")
	rod(m, at(cf, 1.15, 5.4, -1.38), 0.13, 0.9, "y", CHROME, M.Metal, false, { Name = "Handle" })
	rod(m, at(cf, 1.15, 3.7, -1.38), 0.13, 1.7, "y", CHROME, M.Metal, false, { Name = "Handle" })
	return spots()
end

-- The range: four burners on the cooktop, a row of knobs, the oven's window and its handle.
function D.stove(p, cf, _rng, _o)
	local m = Parts.model("Stove", p)
	m.PrimaryPart = solid(m, cf, 0, 1.5, 0, 3, 3, 2.4, C.Appliance, SMOOTH, "Body")
	trim(m, cf, 0, 3.03, 0, 2.8, 0.06, 2.2, C.Black, M.Metal, "Cooktop")
	trim(m, cf, 0, 3.45, 1.05, 3, 0.9, 0.3, C.Appliance, SMOOTH, "Backguard")
	trim(m, cf, 0, 1.4, -1.22, 2.2, 1.2, 0.05, C.Black, M.Glass, "Window")
	local iron = Color3.fromRGB(92, 92, 96)
	for _, b in { { -0.7, -0.5, 0.85 }, { 0.7, -0.5, 0.7 }, { -0.7, 0.4, 0.7 }, { 0.7, 0.4, 0.85 } } do
		rod(m, at(cf, b[1], 3.08, b[2]), b[3], 0.05, "y", iron, M.Metal, false, { Name = "Burner" })
	end
	rod(m, at(cf, 0, 2.3, -1.28), 0.14, 2.4, "x", CHROME, M.Metal, false, { Name = "Handle" })
	for _, x in { -1.05, -0.35, 0.35, 1.05 } do
		rod(m, at(cf, x, 2.72, -1.24), 0.22, 0.1, "z", Color3.fromRGB(64, 64, 68), SMOOTH, false, { Name = "Knob" })
	end
	return spots()
end

-- A chair you can pick up (one Model, "CareerLoose", its seat the PrimaryPart, as before): four
-- legs, the back two running up as the back's posts, a rest between them.
local function chair(p: Instance, cf: CFrame, wood: Color3): Model
	local m = Parts.model("Chair", p)
	local leg = dark(wood, 0.12)
	local seat = solid(m, cf, 0, 1.55, 0, 1.6, 0.25, 1.6, wood, M.Wood, "Seat")
	for _, x in { -0.68, 0.68 } do
		slim(m, cf, x, 0.7125, -0.68, 0.2, 1.425, 0.2, leg, M.Wood, "Leg")
		slim(m, cf, x, 1.725, 0.7, 0.2, 3.45, 0.2, leg, M.Wood, "Leg")
	end
	slim(m, cf, 0, 2.95, 0.7, 1.16, 0.85, 0.12, wood, M.Wood, "Backrest")
	m.PrimaryPart = seat
	CollectionService:AddTag(m, "CareerLoose")
	return m
end

-- Dining table (a top over an apron, on four legs), chairs on its long sides (o.chairs = 2 or 4).
function D.diningtable(p, cf, rng, o)
	local w, d = o.w or 6, o.d or 3.6
	local wood = Parts.jitter(rng, C.PaleWood, 0.2)
	local under = dark(wood, 0.2)
	local m = Parts.model("DiningTable", p)
	m.PrimaryPart = solid(m, cf, 0, 2.55, 0, w, 0.25, d, wood, M.Wood, "Top")
	slim(m, cf, 0, 2.25, 0, w - 1, 0.35, d - 1, under, M.Wood, "Apron")
	legs(m, cf, w / 2 - 0.45, d / 2 - 0.45, 2.425, 0.34, under, M.Wood)
	local n = o.chairs or 4
	local xs = if n >= 4 then { -w / 4, w / 4 } else { 0 }
	for _, x in xs do
		chair(p, at(cf, x, 0, -d / 2 - 0.6) * CFrame.Angles(0, math.pi, 0), wood)
		chair(p, at(cf, x, 0, d / 2 + 0.6), wood)
	end
	local s = spots()
	table.insert(s.loot, at(cf, -w / 4, 2.68, 0))
	table.insert(s.loot, at(cf, w / 4, 2.68, 0))
	return s
end

-- The bathroom -----------------------------------------------------------------------------------------------

-- The tub: hollow (a floor and four walls: you can step into it), a panel on its front, a drain
-- and an overflow, and at one end a spout between two taps.
function D.tub(p, cf, _rng, _o)
	local m = Parts.model("Tub", p)
	local white = C.Porcelain
	m.PrimaryPart = solid(m, cf, 0, 0.275, 0, 6, 0.55, 2.8, white, SMOOTH, "Base")
	for _, z in { -1.25, 1.25 } do
		solid(m, cf, 0, 1.275, z, 6, 1.45, 0.3, white, SMOOTH, "Rim")
	end
	for _, x in { -2.825, 2.825 } do
		solid(m, cf, x, 1.275, 0, 0.35, 1.45, 2.2, white, SMOOTH, "Rim")
	end
	trim(m, cf, 0, 0.95, -1.425, 5.5, 1.5, 0.05, dark(white, 0.12), SMOOTH, "Panel")
	rod(m, at(cf, 2.1, 0.56, 0), 0.3, 0.02, "y", DRAIN, M.Metal, false, { Name = "Drain" })
	rod(m, at(cf, 2.635, 1.5, 0), 0.26, 0.03, "x", CHROME, M.Metal, false, { Name = "Overflow" })
	rod(m, at(cf, 2.82, 2.2, 0), 0.2, 0.4, "y", CHROME, M.Metal, false, { Name = "Tap" })
	rod(m, at(cf, 2.55, 2.33, 0), 0.15, 0.6, "x", CHROME, M.Metal, false, { Name = "Tap" })
	for _, z in { -0.6, 0.6 } do
		rod(m, at(cf, 2.82, 2.09, z), 0.24, 0.18, "y", CHROME, M.Metal, false, { Name = "Tap" })
	end
	return spots()
end

-- The toilet: a foot, the bowl on it (round at the front, a deck at the back), the seat down and
-- the lid up against the tank, water in the bowl, the tank on the deck with its own lid and a
-- flush lever. `o.cell`: a police cell's (steel, no seat or lid, a push button).
function D.toilet(p, cf, _rng, o)
	local cell = o.cell == true
	local body = if cell then C.Steel else C.Porcelain
	local mat = if cell then M.Metal else SMOOTH
	local m = Parts.model("Toilet", p)
	solid(m, cf, 0, 0.35, 0.05, 0.85, 0.7, 1.6, body, mat, "Foot")
	m.PrimaryPart = solid(m, cf, 0, 1.075, 0.35, 1.4, 0.75, 1.8, body, mat, "Bowl")
	rod(m, at(cf, 0, 1.075, -0.55), 1.4, 0.75, "y", body, mat, true, { Name = "Bowl" })
	local rim = 1.45 -- (the bowl's top)
	if not cell then
		trim(m, cf, 0, 1.49, -0.075, 1.46, 0.08, 0.95, SEAT, SMOOTH, "Seat")
		rod(m, at(cf, 0, 1.49, -0.55), 1.46, 0.08, "y", SEAT, SMOOTH, false, { Name = "Seat" })
		rim = 1.53
		trim(m, cf, 0, 1.83, 0.475, 1.3, 0.6, 0.07, SEAT, SMOOTH, "Lid")
		rod(m, at(cf, 0, 2.13, 0.475), 1.3, 0.07, "z", SEAT, SMOOTH, false, { Name = "Lid" })
	end
	-- (the bowl's own shade and the water in it, flat on the rim: from above, the way down)
	rod(m, at(cf, 0, rim + 0.01, -0.5), 1.04, 0.02, "y", if cell then DRAIN else BOWL, mat, false, { Name = "Well" })
	rod(m, at(cf, 0, rim + 0.03, -0.5), 0.62, 0.02, "y", WATER, SMOOTH, false, {
		Name = "Water",
		Transparency = 0.15,
		Reflectance = 0.12,
	})
	solid(m, cf, 0, 2.05, 0.9, 1.7, 1.2, 0.7, body, mat, "Tank")
	if cell then
		rod(m, at(cf, 0, 2.2, 0.52), 0.24, 0.08, "z", CHROME, M.Metal, false, { Name = "Button" })
	else
		trim(m, cf, 0, 2.715, 0.9, 1.8, 0.13, 0.8, body, mat, "TankLid")
		trim(m, cf, -0.7, 2.44, 0.5, 0.26, 0.08, 0.12, CHROME, M.Metal, "Lever")
	end
	return spots()
end

-- The vanity: a cabinet with two doors and their knobs, a thick ceramic top in four slabs round a
-- basin sunk into it (its floor, a drain), a tap with a spout between two handles, and the
-- mirror in a frame on the wall over it (its own piece: it stays on the wall when the cabinet
-- goes). The loot spot is the old one, on the wide slab beside the basin.
function D.vanity(p, cf, rng, _o)
	local wood = Parts.jitter(rng, C.Cabinet, 0.1)
	local m = Parts.model("Vanity", p)
	m.PrimaryPart = solid(m, cf, 0, 1.175, 0, 3, 2.35, 1.8, wood, M.Wood, "Cabinet")
	solid(m, cf, -1.35, 2.6, 0, 0.4, 0.5, 1.9, C.Porcelain, SMOOTH, "Top")
	solid(m, cf, 0.9, 2.6, 0, 1.3, 0.5, 1.9, C.Porcelain, SMOOTH, "Top")
	solid(m, cf, -0.45, 2.6, -0.775, 1.4, 0.5, 0.35, C.Porcelain, SMOOTH, "Top")
	solid(m, cf, -0.45, 2.6, 0.625, 1.4, 0.5, 0.65, C.Porcelain, SMOOTH, "Top")
	trim(m, cf, -0.45, 2.38, -0.15, 1.4, 0.06, 0.9, BOWL, SMOOTH, "Basin")
	rod(m, at(cf, -0.45, 2.42, -0.15), 0.22, 0.02, "y", DRAIN, M.Metal, false, { Name = "Drain" })
	rod(m, at(cf, -0.45, 3.1, 0.62), 0.16, 0.5, "y", CHROME, M.Metal, false, { Name = "Tap" })
	rod(m, at(cf, -0.45, 3.29, 0.36), 0.12, 0.62, "z", CHROME, M.Metal, false, { Name = "Tap" })
	for _, x in { -0.87, -0.03 } do
		rod(m, at(cf, x, 2.94, 0.62), 0.2, 0.18, "y", CHROME, M.Metal, false, { Name = "Tap" })
	end
	local door = dark(wood, 0.12)
	for _, x in { -0.74, 0.74 } do
		trim(m, cf, x, 1.2, -0.925, 1.4, 1.95, 0.05, door, M.Wood, "Door")
	end
	for _, x in { -0.16, 0.16 } do
		rod(m, at(cf, x, 1.6, -0.98), 0.13, 0.08, "z", CHROME, M.Metal, false, { Name = "Knob" })
	end
	local mm = Parts.model("Mirror", p)
	mm.PrimaryPart = trim(mm, cf, 0, 4.8, 0.915, 2.64, 2.84, 0.05, door, M.Wood, "Frame")
	deco(mm, Vector3.new(2.4, 2.6, 0.08), at(cf, 0, 4.8, 0.86), Color3.fromRGB(170, 184, 190), M.Glass, {
		Reflectance = 0.25,
	})
	local s = spots()
	table.insert(s.loot, at(cf, 1, 2.85, 0.2))
	return s
end

-- A mop sink (the gas station's back room; a piece of this module only: the station keeps its
-- old plain block for when the switch is off): a low floor basin, hollow, with a drain, and a
-- service tap on the wall over it. 2.4 wide, 1.4 deep, its back to the wall.
function D.mopsink(p, cf, _rng, _o)
	local m = Parts.model("MopSink", p)
	local c = C.Porcelain:Lerp(Color3.fromRGB(150, 140, 120), 0.3) -- (well used)
	m.PrimaryPart = solid(m, cf, 0, 0.15, 0, 2.4, 0.3, 1.4, c, SMOOTH, "Base")
	for _, z in { -0.61, 0.61 } do
		solid(m, cf, 0, 0.65, z, 2.4, 0.7, 0.18, c, SMOOTH, "Rim")
	end
	for _, x in { -1.11, 1.11 } do
		solid(m, cf, x, 0.65, 0, 0.18, 0.7, 1.04, c, SMOOTH, "Rim")
	end
	rod(m, at(cf, 0, 0.31, 0), 0.3, 0.02, "y", DRAIN, M.Metal, false, { Name = "Drain" })
	rod(m, at(cf, 0, 3, 0.58), 0.16, 0.9, "x", CHROME, M.Metal, false, { Name = "Tap" })
	rod(m, at(cf, 0, 2.94, 0.3), 0.13, 0.6, "z", CHROME, M.Metal, false, { Name = "Tap" })
	for _, x in { -0.5, 0.5 } do
		rod(m, at(cf, x, 3.16, 0.58), 0.22, 0.14, "y", CHROME, M.Metal, false, { Name = "Tap" })
	end
	return spots()
end

return D
