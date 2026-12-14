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

-- (the same lists as Furniture's: a piece's colour is the one the old build would have drawn)
local FABRICS = {
	Color3.fromRGB(104, 110, 124),
	Color3.fromRGB(124, 96, 76),
	Color3.fromRGB(96, 112, 92),
	Color3.fromRGB(128, 118, 100),
	Color3.fromRGB(116, 78, 74),
	Color3.fromRGB(86, 92, 104),
}
local BLANKETS = {
	Color3.fromRGB(138, 74, 70),
	Color3.fromRGB(80, 98, 130),
	Color3.fromRGB(180, 170, 150),
	Color3.fromRGB(96, 120, 96),
	Color3.fromRGB(150, 128, 160),
}
local BOOKS = {
	Color3.fromRGB(120, 60, 50),
	Color3.fromRGB(60, 80, 110),
	Color3.fromRGB(150, 130, 90),
	Color3.fromRGB(70, 100, 70),
}

local SMOOTH = M.SmoothPlastic
local CHROME = Color3.fromRGB(214, 218, 222) -- taps, handles, levers (Metal reads darker than its colour)
local BRASS = Color3.fromRGB(190, 160, 100) -- the knobs and pulls on wooden furniture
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

-- The colour `k` places after `c` in `list` (another book, never the same one).
local function after(list: { Color3 }, c: Color3, k: number): Color3
	local i = table.find(list, c) or 1
	return list[(i + k - 1) % #list + 1]
end

local D: { [string]: Builder } = {}

-- The living room ------------------------------------------------------------------------------------------

-- A sofa or an armchair, `w` wide with `n` seats: a base on a dark plinth, a back, two arms with
-- rolled tops, a seat cushion and a back cushion a seat. The seat is 1.3 up, as it was.
local function seating(name: string, p: Instance, cf: CFrame, w: number, col: Color3, n: number): Model
	local m = Parts.model(name, p)
	local cushion = pale(col, 0.07)
	slim(m, cf, 0, 0.15, 0.1, w - 0.5, 0.3, 2.4, C.DarkWood, M.Wood, "Plinth")
	m.PrimaryPart = solid(m, cf, 0, 0.575, 0.05, w, 0.55, 3, dark(col, 0.14), M.Fabric, "Base")
	solid(m, cf, 0, 2.05, 1.3, w, 2.4, 0.6, col, M.Fabric, "Back")
	for _, x in { -(w / 2 - 0.3), w / 2 - 0.3 } do
		solid(m, cf, x, 1.5, -0.2, 0.6, 1.3, 2.5, col, M.Fabric, "Arm")
		rod(m, at(cf, x, 2.15, -0.2), 0.62, 2.5, "z", col, M.Fabric, false, { Name = "Arm" })
	end
	local span = w - 1.2
	local cw = span / n
	for i = 1, n do
		local x = -span / 2 + cw * (i - 0.5)
		slim(m, cf, x, 1.075, -0.3, cw - 0.06, 0.45, 2.3, cushion, M.Fabric, "Cushion")
		deco(
			m,
			Vector3.new(cw - 0.1, 1.5, 0.45),
			at(cf, x, 2.1, 0.78) * CFrame.Angles(math.rad(8), 0, 0),
			cushion,
			M.Fabric,
			{ Name = "Cushion" }
		)
	end
	return m
end

-- (The game shows the stocked Creator Store sofa when there is one: this is what stands in.)
function D.sofa(p, cf, rng, o)
	local w = o.w or 7
	local s = spots()
	table.insert(s.loot, at(cf, -w / 4, 1.3, -0.3))
	table.insert(s.loot, at(cf, w / 4, 1.3, -0.3))
	if Parts.fit("Sofa", p, cf, Vector3.new(w, 3.3, 3.2)) then
		return s
	end
	seating("Sofa", p, cf, w, Parts.pick(rng, FABRICS), if w >= 6 then 3 else 2)
	return s
end

function D.armchair(p, cf, rng, _o)
	seating("Armchair", p, cf, 3.2, Parts.pick(rng, FABRICS), 1)
	local s = spots()
	table.insert(s.loot, at(cf, 0, 1.3, -0.3))
	return s
end

-- A top on four legs with a shelf under it.
function D.coffeetable(p, cf, rng, _o)
	local wood = Parts.jitter(rng, C.Wood, 0.2)
	local under = dark(wood, 0.25)
	local m = Parts.model("CoffeeTable", p)
	m.PrimaryPart = solid(m, cf, 0, 1.475, 0, 4.6, 0.25, 2.4, wood, M.Wood, "Top")
	legs(m, cf, 2, 0.9, 1.35, 0.28, under, M.Wood)
	slim(m, cf, 0, 0.5, 0, 3.9, 0.14, 1.7, under, M.Wood, "Shelf")
	local s = spots()
	table.insert(s.loot, at(cf, -1.2, 1.6, 0))
	table.insert(s.loot, at(cf, 1.2, 1.6, 0))
	return s
end

-- A low cabinet: a top that overhangs, a door with its knob at each end, an open bay between.
function D.tvstand(p, cf, rng, _o)
	local wood = Parts.jitter(rng, C.DarkWood, 0.2)
	local m = Parts.model("TVStand", p)
	m.PrimaryPart = solid(m, cf, 0, 1.025, 0.03, 5.1, 2.05, 1.7, wood, M.Wood, "Body")
	solid(m, cf, 0, 2.125, 0, 5.2, 0.15, 1.8, pale(wood, 0.1), M.Wood, "Top")
	for _, x in { -1.7, 1.7 } do
		trim(m, cf, x, 1.05, -0.845, 1.5, 1.7, 0.05, pale(wood, 0.06), M.Wood, "Door")
		rod(m, at(cf, x * 0.63, 1.3, -0.9), 0.13, 0.08, "z", BRASS, M.Metal, false, { Name = "Knob" })
	end
	trim(m, cf, 0, 1.05, -0.83, 1.7, 1.7, 0.03, dark(wood, 0.6), M.Wood, "Bay")
	local s = spots()
	table.insert(s.big, at(cf, 0, 2.2, 0.1))
	return s
end

-- Uprights, three shelves and a cap, with books on them: two rows of spines down low, a row and
-- one leaning book in the middle, a row on top. The loot spots are the clear ends of the shelves.
function D.bookshelf(p, cf, rng, _o)
	local wood = Parts.jitter(rng, C.Wood, 0.25)
	local a = Parts.pick(rng, BOOKS)
	local b = Parts.pick(rng, BOOKS)
	local m = Parts.model("Bookshelf", p)
	m.PrimaryPart = solid(m, cf, 0, 3.4, 0.6, 4, 6.8, 0.2, dark(wood, 0.15), M.Wood, "Back")
	for _, x in { -1.9, 1.9 } do
		solid(m, cf, x, 3.4, 0, 0.2, 6.8, 1.4, wood, M.Wood, "Side")
	end
	for _, y in { 0.15, 2.45, 4.75 } do
		solid(m, cf, 0, y, 0, 3.6, 0.2, 1.4, wood, M.Wood, "Shelf")
	end
	solid(m, cf, 0, 6.9, -0.03, 4.2, 0.2, 1.56, wood, M.Wood, "Cap")
	trim(m, cf, -0.95, 1.05, 0.1, 1.5, 1.6, 1, a, SMOOTH, "Books")
	trim(m, cf, 0.3, 0.9, 0.15, 1, 1.3, 0.9, after(BOOKS, a, 1), SMOOTH, "Books")
	trim(m, cf, -1, 3.3, 0.1, 1.4, 1.5, 1, after(BOOKS, b, 2), SMOOTH, "Books")
	deco(
		m,
		Vector3.new(0.26, 1.35, 0.9),
		at(cf, -0.08, 3.21, 0.1) * CFrame.Angles(0, 0, math.rad(14)),
		after(BOOKS, a, 3),
		SMOOTH,
		{ Name = "Books" }
	)
	trim(m, cf, -0.8, 5.6, 0.1, 1.8, 1.5, 1, b, SMOOTH, "Books")
	local s = spots()
	table.insert(s.loot, at(cf, 0.9, 2.55, -0.1))
	table.insert(s.loot, at(cf, 0, 4.85, -0.1))
	table.insert(s.loot, at(cf, 1.1, 0.25, -0.1))
	return s
end

-- A round side table: a top on a stem, a wide foot.
function D.endtable(p, cf, rng, _o)
	local wood = Parts.jitter(rng, C.Wood, 0.2)
	local under = dark(wood, 0.2)
	local m = Parts.model("EndTable", p)
	m.PrimaryPart = rod(m, at(cf, 0, 2.11, 0), 1.9, 0.18, "y", wood, M.Wood, true, { Name = "Top" })
	rod(m, at(cf, 0, 1.93, 0), 0.8, 0.18, "y", under, M.Wood, false, { Name = "Collar" })
	rod(m, at(cf, 0, 1, 0), 0.32, 1.7, "y", under, M.Wood, true, { Name = "Stem", CastShadow = false })
	rod(m, at(cf, 0, 0.09, 0), 1.3, 0.18, "y", under, M.Wood, true, { Name = "Foot", CastShadow = false })
	local s = spots()
	table.insert(s.loot, at(cf, 0, 2.2, 0))
	return s
end

-- The old lamp (the same shade, holding the same light), with a stepped foot and the shade's rims.
function D.floorlamp(p, cf, _rng, o)
	local m = Parts.model("FloorLamp", p)
	m.PrimaryPart = Parts.disc(m, at(cf, 0, 0.1, 0).Position, 1.2, 0.2, C.Black, M.Metal, { Name = "Base" })
	rod(m, at(cf, 0, 0.3, 0), 0.5, 0.2, "y", C.Black, M.Metal, false, { Name = "Base" })
	Parts.post(m, at(cf, 0, 0.2, 0).Position, 4.8, 0.2, C.Black, M.Metal, { Name = "Pole" })
	local shade =
		Parts.post(m, at(cf, 0, 4.6, 0).Position, 1.3, 1.5, Color3.fromRGB(226, 214, 190), M.Fabric, { Name = "Shade" })
	shade.CastShadow = false
	for _, y in { 4.63, 5.87 } do
		rod(m, at(cf, 0, y, 0), 1.56, 0.07, "y", Color3.fromRGB(150, 134, 104), M.Fabric, false, { Name = "Rim" })
	end
	if o.lit ~= false then
		Parts.pointLight(shade, 10, 0.55, C.Warm, false)
	end
	return spots()
end

-- A border, the field, a pale panel in the middle. Loose flat parts, like the old one.
function D.rug(p, cf, rng, o)
	local w, d = o.w or 7, o.d or 5
	local col = Parts.jitter(rng, Parts.pick(rng, FABRICS), 0.2)
	deco(p, Vector3.new(w, 0.05, d), at(cf, 0, 0.03, 0), dark(col, 0.3), M.Fabric, { Name = "Rug" })
	deco(p, Vector3.new(w - 0.8, 0.02, d - 0.8), at(cf, 0, 0.062, 0), col, M.Fabric, { Name = "Rug" })
	deco(p, Vector3.new(w - 2.4, 0.02, d - 2.4), at(cf, 0, 0.078, 0), pale(col, 0.2), M.Fabric, { Name = "Rug" })
	return spots()
end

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

-- The bedroom ------------------------------------------------------------------------------------------------

-- A frame on legs, the mattress, a headboard and a low footboard, pillows, the blanket and a
-- folded one at its head. (The game shows the stocked Creator Store bed for a double, its loot
-- spot read off the fitted model; a single is this one, whose colours then come from a stream of
-- its own: see Furniture's B.bed.)
function D.bed(p, cf, rng, o)
	local w = o.w or 5
	local s = spots()
	local stocked = Parts.template("Career/Bed") ~= nil
	if stocked and w >= 4.5 then
		local bed = Parts.fit("Bed", p, cf, Vector3.new(w + 0.2, 3.8, 7.2))
		if bed then
			local spot = Parts.bedSpot(bed, cf)
			if spot then
				table.insert(s.loot, spot)
			end
			return s
		end
	end
	if stocked then
		rng = Parts.own(cf)
	end
	table.insert(s.loot, at(cf, 0, 2.0, -1.4))
	local wood = Parts.jitter(rng, C.Wood, 0.2)
	local blanket = Parts.pick(rng, BLANKETS)
	local linen = pale(C.Mattress, 0.3)
	local m = Parts.model("Bed", p)
	m.PrimaryPart = solid(m, cf, 0, 0.75, -0.1, w - 0.1, 0.5, 6.6, wood, M.Wood, "Frame")
	legs(m, cf, w / 2 - 0.25, 3.1, 0.5, 0.3, dark(wood, 0.2), M.Wood)
	solid(m, cf, 0, 1.45, -0.1, w - 0.2, 0.9, 6.6, C.Mattress, SMOOTH, "Mattress")
	solid(m, cf, 0, 1.9, 3.3, w + 0.2, 3.8, 0.4, wood, M.Wood, "Headboard")
	slim(m, cf, 0, 1.05, -3.4, w + 0.1, 2.1, 0.2, wood, M.Wood, "Footboard")
	for _, x in if w >= 4.5 then { -w / 4, w / 4 } else { 0 } do
		trim(m, cf, x, 2.1, 2.4, if w >= 4.5 then 2 else w - 1.4, 0.42, 1.1, linen, SMOOTH, "Pillow")
	end
	-- (the blanket hangs down both sides; the sheet is turned back over it at the head)
	trim(m, cf, 0, 1.66, -1.2, w + 0.1, 0.7, 4.4, blanket, SMOOTH, "Blanket")
	trim(m, cf, 0, 1.7, 1.3, w + 0.12, 0.72, 0.8, linen, SMOOTH, "Sheet")
	return s
end

-- Two drawers with their knobs under an overhanging top.
function D.nightstand(p, cf, rng, _o)
	local wood = Parts.jitter(rng, C.Wood, 0.2)
	local m = Parts.model("Nightstand", p)
	m.PrimaryPart = solid(m, cf, 0, 1.025, 0.03, 1.7, 2.05, 1.5, wood, M.Wood, "Body")
	solid(m, cf, 0, 2.125, 0, 1.8, 0.15, 1.6, dark(wood, 0.12), M.Wood, "Top")
	for _, y in { 0.62, 1.52 } do
		trim(m, cf, 0, y, -0.745, 1.45, 0.82, 0.05, pale(wood, 0.08), M.Wood, "Drawer")
		rod(m, at(cf, 0, y, -0.8), 0.14, 0.08, "z", BRASS, M.Metal, false, { Name = "Knob" })
	end
	local s = spots()
	table.insert(s.loot, at(cf, 0, 2.2, 0))
	return s
end

-- Three wide drawers, a pull on each, under an overhanging top.
function D.dresser(p, cf, rng, o)
	local w = o.w or 5
	local wood = Parts.jitter(rng, C.DarkWood, 0.25)
	local m = Parts.model("Dresser", p)
	m.PrimaryPart = solid(m, cf, 0, 1.625, 0.03, w - 0.1, 3.25, 1.7, wood, M.Wood, "Body")
	solid(m, cf, 0, 3.325, 0, w, 0.15, 1.8, pale(wood, 0.1), M.Wood, "Top")
	for _, y in { 0.62, 1.66, 2.7 } do
		trim(m, cf, 0, y, -0.845, w - 0.4, 0.96, 0.05, pale(wood, 0.07), M.Wood, "Drawer")
		rod(m, at(cf, 0, y + 0.12, -0.9), 0.1, w * 0.3, "x", BRASS, M.Metal, false, { Name = "Handle" })
	end
	local s = spots()
	table.insert(s.loot, at(cf, -w / 4, 3.4, 0))
	table.insert(s.loot, at(cf, w / 4, 3.4, 0))
	return s
end

-- Two tall doors over a drawer, a pull on each, under a cornice.
function D.wardrobe(p, cf, rng, _o)
	local wood = Parts.jitter(rng, C.Wood, 0.25)
	local face = pale(wood, 0.07)
	local m = Parts.model("Wardrobe", p)
	m.PrimaryPart = solid(m, cf, 0, 3.375, 0.03, 3.9, 6.75, 1.9, wood, M.Wood, "Body")
	solid(m, cf, 0, 6.875, 0, 4, 0.25, 2.04, dark(wood, 0.15), M.Wood, "Cornice")
	for _, x in { -0.95, 0.95 } do
		trim(m, cf, x, 4.05, -0.945, 1.8, 5, 0.05, face, M.Wood, "Door")
		rod(m, at(cf, x * 0.2, 3.9, -1), 0.1, 0.9, "y", BRASS, M.Metal, false, { Name = "Handle" })
	end
	trim(m, cf, 0, 0.8, -0.945, 3.7, 1.2, 0.05, face, M.Wood, "Drawer")
	rod(m, at(cf, 0, 0.95, -1), 0.1, 1.3, "x", BRASS, M.Metal, false, { Name = "Handle" })
	return spots()
end

-- A top on a pedestal of two drawers and a panel leg, a panel across the back; its chair.
-- (The footprint is 3.8 deep: the desk against the wall at the back, its chair in front.)
function D.desk(p, cf, rng, _o)
	local wood = Parts.jitter(rng, C.PaleWood, 0.25)
	local m = Parts.model("Desk", p)
	m.PrimaryPart = solid(m, cf, 0, 2.6, 0.8, 4.6, 0.2, 2.2, wood, M.Wood, "Top")
	solid(m, cf, -1.55, 1.25, 0.8, 1.3, 2.5, 2, wood, M.Wood, "Pedestal")
	for _, y in { 0.75, 1.85 } do
		trim(m, cf, -1.55, y, -0.225, 1.1, 1, 0.05, dark(wood, 0.12), M.Wood, "Drawer")
		rod(m, at(cf, -1.55, y, -0.28), 0.13, 0.08, "z", BRASS, M.Metal, false, { Name = "Knob" })
	end
	solid(m, cf, 2.15, 1.25, 0.8, 0.2, 2.5, 2, wood, M.Wood, "Leg")
	slim(m, cf, 0.575, 1.7, 1.75, 2.95, 1.5, 0.1, dark(wood, 0.1), M.Wood, "Panel")
	chair(p, at(cf, 0.4, 0, -0.75) * CFrame.Angles(0, math.pi + 0.3, 0), wood)
	local s = spots()
	table.insert(s.loot, at(cf, -1.1, 2.7, 0.9))
	table.insert(s.loot, at(cf, 1.1, 2.7, 0.9))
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

-- The rest ---------------------------------------------------------------------------------------------------

-- A top on four legs with an apron and a shelf, a vise at one end; on the wall over it a
-- pegboard (its own piece) with a level, a hand saw and a coil of cord.
function D.workbench(p, cf, rng, o)
	local w = o.w or 8
	local wood = Parts.jitter(rng, C.PaleWood, 0.2)
	local frame = dark(wood, 0.18)
	local m = Parts.model("Workbench", p)
	m.PrimaryPart = solid(m, cf, 0, 3.05, 0, w, 0.3, 2.6, wood, M.WoodPlanks, "Top")
	legs(m, cf, w / 2 - 0.35, 1, 2.9, 0.4, frame, M.Wood)
	solid(m, cf, 0, 0.8, 0, w - 0.8, 0.2, 2.2, wood, M.WoodPlanks, "Shelf")
	slim(m, cf, 0, 2.7, -1.05, w - 1.1, 0.4, 0.15, frame, M.Wood, "Apron")
	trim(m, cf, w / 2 - 0.45, 3.42, -0.95, 0.6, 0.44, 0.9, Color3.fromRGB(70, 84, 110), M.Metal, "Vise")
	rod(m, at(cf, w / 2 - 0.45, 3.42, -1.5), 0.08, 0.8, "x", C.Steel, M.Metal, false, { Name = "Vise" })
	local b = Parts.model("Pegboard", p)
	b.PrimaryPart = trim(b, cf, 0, 5, 1.2, w, 3, 0.15, Color3.fromRGB(150, 128, 96), M.Wood, "Board")
	trim(b, cf, -w / 4, 5.7, 1.09, 2.4, 0.26, 0.08, C.Yellow, SMOOTH, "Level")
	trim(b, cf, 0.9, 4.9, 1.1, 1.9, 0.5, 0.04, C.Steel, M.Metal, "Saw")
	trim(b, cf, 2.05, 4.95, 1.08, 0.55, 0.62, 0.1, C.Wood, M.Wood, "Saw")
	rod(b, at(cf, w / 4 + 1.1, 5.5, 1.08), 1, 0.12, "z", Color3.fromRGB(196, 110, 50), SMOOTH, false, {
		Name = "Cord",
	})
	local s = spots()
	table.insert(s.loot, at(cf, -w / 3, 3.2, -0.1))
	table.insert(s.loot, at(cf, 0, 3.2, -0.1))
	table.insert(s.loot, at(cf, w / 3, 3.2, -0.1))
	table.insert(s.big, at(cf, 0, 0.9, -0.1))
	return s
end

-- A steel rack: four posts, three shelves, a paint can and a bucket where no loot goes.
function D.shelfrack(p, cf, _rng, o)
	local w = o.w or 6
	local m = Parts.model("ShelfRack", p)
	for _, x in { -(w / 2 - 0.1), w / 2 - 0.1 } do
		for _, z in { -0.9, 0.9 } do
			slim(m, cf, x, 3.5, z, 0.2, 7, 0.2, C.Steel, M.Metal, "Post")
		end
	end
	for i, y in { 0.3, 2.6, 4.9 } do
		local shelf = solid(m, cf, 0, y, 0, w - 0.1, 0.2, 2, C.Steel, M.DiamondPlate, "Shelf")
		if i == 2 then
			m.PrimaryPart = shelf
		end
	end
	local r = Parts.own(cf)
	local paint = { Color3.fromRGB(206, 204, 196), Color3.fromRGB(120, 136, 150), Color3.fromRGB(150, 96, 76) }
	rod(
		m,
		at(cf, w / 4 + r:NextNumber(-0.3, 0.3), 3.1, 0.25),
		0.75,
		0.8,
		"y",
		paint[r:NextInteger(1, 3)],
		M.Metal,
		false,
		{
			Name = "Can",
		}
	)
	rod(
		m,
		at(cf, -w / 4 + r:NextNumber(-0.3, 0.3), 5.45, 0.1),
		1,
		0.9,
		"y",
		Color3.fromRGB(70, 96, 130),
		SMOOTH,
		false,
		{
			Name = "Bucket",
		}
	)
	local s = spots()
	table.insert(s.loot, at(cf, -w / 4, 2.7, 0))
	table.insert(s.loot, at(cf, w / 4, 5.0, 0))
	table.insert(s.big, at(cf, 0, 0.4, 0))
	return s
end

-- A sideboard (two doors, a top) under a glazed cabinet (two panes, a post between, a cornice).
function D.hutch(p, cf, rng, _o)
	local wood = Parts.jitter(rng, C.DarkWood, 0.2)
	local face = pale(wood, 0.07)
	local m = Parts.model("Hutch", p)
	m.PrimaryPart = solid(m, cf, 0, 1.425, 0, 5, 2.85, 2, wood, M.Wood, "Base")
	solid(m, cf, 0, 2.925, -0.02, 5.1, 0.15, 2.04, pale(wood, 0.1), M.Wood, "Top")
	solid(m, cf, 0, 4.65, 0.45, 5, 3.3, 1.1, wood, M.Wood, "Upper")
	solid(m, cf, 0, 6.4, 0.4, 5.1, 0.2, 1.24, dark(wood, 0.15), M.Wood, "Cornice")
	for _, x in { -1.2, 1.2 } do
		trim(m, cf, x, 1.35, -1.025, 2.2, 2.2, 0.05, face, M.Wood, "Door")
		rod(m, at(cf, x * 0.14, 1.7, -1.08), 0.13, 0.08, "z", BRASS, M.Metal, false, { Name = "Knob" })
		deco(m, Vector3.new(2, 2.7, 0.05), at(cf, x * 0.925, 4.65, -0.12), Color3.fromRGB(150, 168, 178), M.Glass, {
			Name = "Pane",
			Transparency = 0.4,
		})
	end
	trim(m, cf, 0, 4.65, -0.125, 0.22, 3.1, 0.07, face, M.Wood, "Mullion")
	local s = spots()
	table.insert(s.loot, at(cf, -1.3, 3.0, -0.5))
	table.insert(s.loot, at(cf, 1.3, 3.0, -0.5))
	return s
end

-- A washer and a dryer, each its own piece: a round door with its window, a control strip with
-- a dial and a display.
function D.washer(p, cf, _rng, _o)
	for i, x in { -1.6, 1.6 } do
		local side = if i == 1 then 1 else -1
		local m = Parts.model(if i == 1 then "Washer" else "Dryer", p)
		m.PrimaryPart = solid(m, cf, x, 1.6, 0, 3, 3.2, 2.6, C.Appliance, SMOOTH, "Body")
		trim(m, cf, x, 2.85, -1.32, 2.9, 0.5, 0.05, Color3.fromRGB(168, 170, 172), SMOOTH, "Panel")
		rod(m, at(cf, x, 1.4, -1.33), 1.9, 0.07, "z", Color3.fromRGB(176, 178, 180), SMOOTH, false, { Name = "Door" })
		rod(m, at(cf, x, 1.4, -1.36), 1.4, 0.07, "z", Color3.fromRGB(96, 108, 116), M.Glass, false, { Name = "Window" })
		rod(m, at(cf, x + side * 0.95, 2.85, -1.38), 0.32, 0.1, "z", CHROME, M.Metal, false, { Name = "Dial" })
		trim(m, cf, x - side * 0.6, 2.85, -1.35, 1.1, 0.24, 0.03, Color3.fromRGB(56, 62, 68), SMOOTH, "Display")
	end
	local s = spots()
	table.insert(s.loot, at(cf, -1.6, 3.2, 0))
	return s
end

-- A stack of two taped boxes, a label on the top one (basements).
function D.boxes(p, cf, rng, _o)
	local c = Parts.jitter(rng, C.Cardboard, 0.15)
	local dx = rng:NextNumber(-0.3, 0.3)
	local yaw = rng:NextNumber(-0.25, 0.25)
	local c2 = Parts.jitter(rng, C.Cardboard, 0.15)
	local tape = Color3.fromRGB(198, 178, 134)
	local m = Parts.model("Boxes", p)
	m.PrimaryPart = solid(m, cf, 0, 0.9, 0, 3, 1.8, 2.4, c, M.Cardboard, "Box")
	trim(m, cf, 0, 0.9, -1.21, 0.4, 1.8, 0.03, tape, SMOOTH, "Tape")
	local up = at(cf, dx, 2.5, 0) * CFrame.Angles(0, yaw, 0)
	part(m, Vector3.new(2.2, 1.4, 1.8), up, c2, M.Cardboard, { Name = "Box" })
	deco(m, Vector3.new(0.4, 0.02, 1.82), up * CFrame.new(0, 0.7, 0), tape, SMOOTH, { Name = "Tape" })
	deco(m, Vector3.new(0.75, 0.5, 0.02), up * CFrame.new(-0.5, -0.1, -0.91), Color3.fromRGB(214, 210, 198), SMOOTH, {
		Name = "Label",
	})
	local s = spots()
	table.insert(s.loot, at(cf, 0, 3.2, 0))
	return s
end

-- A water heater (basements): the tank on a base, a seam round it, the two pipes out of its top,
-- the gas control with its knob, a label.
function D.heater(p, cf, _rng, _o)
	local m = Parts.model("Heater", p)
	local tank = Color3.fromRGB(196, 194, 186)
	m.PrimaryPart = rod(m, at(cf, 0, 2.65, 0), 2.2, 4.7, "y", tank, M.Metal, true, { Name = "Tank" })
	rod(m, at(cf, 0, 0.15, 0), 2, 0.3, "y", C.Black, M.Metal, true, { Name = "Base", CastShadow = false })
	rod(m, at(cf, 0, 5.06, 0), 2.26, 0.12, "y", C.Steel, M.Metal, false, { Name = "Cap" })
	rod(m, at(cf, 0, 1.5, 0), 2.26, 0.08, "y", C.Steel, M.Metal, false, { Name = "Band" })
	rod(m, at(cf, -0.55, 5.65, 0), 0.24, 1.1, "y", Color3.fromRGB(160, 104, 70), M.Metal, false, { Name = "Pipe" })
	rod(m, at(cf, 0.55, 5.65, 0), 0.24, 1.1, "y", C.Steel, M.Metal, false, { Name = "Pipe" })
	trim(m, cf, 0, 0.95, -1.14, 0.7, 0.55, 0.22, Color3.fromRGB(70, 72, 76), SMOOTH, "Control")
	rod(m, at(cf, 0, 0.95, -1.28), 0.24, 0.08, "z", Color3.fromRGB(170, 60, 50), SMOOTH, false, { Name = "Knob" })
	trim(m, cf, 0, 3.3, -1.1, 0.9, 0.7, 0.03, Color3.fromRGB(206, 190, 120), SMOOTH, "Label")
	return spots()
end

-- A slate bed in its rails on four legs, the felt, six pockets; a cue and three balls left on it.
function D.pooltable(p, cf, rng, _o)
	local wood = Parts.jitter(rng, C.DarkWood, 0.15)
	local under = dark(wood, 0.2)
	local m = Parts.model("PoolTable", p)
	m.PrimaryPart = solid(m, cf, 0, 2.5, 0, 8, 0.6, 4.4, wood, M.Wood, "Bed")
	trim(m, cf, 0, 2.82, 0, 7.2, 0.05, 3.6, C.Felt, M.Fabric, "Felt")
	for _, z in { -2, 2 } do
		slim(m, cf, 0, 2.93, z, 8, 0.26, 0.4, wood, M.Wood, "Rail")
	end
	for _, x in { -3.8, 3.8 } do
		slim(m, cf, x, 2.93, 0, 0.4, 0.26, 3.6, wood, M.Wood, "Rail")
	end
	for _, x in { -3.5, 0, 3.5 } do
		for _, z in { -1.72, 1.72 } do
			rod(
				m,
				at(cf, x, 2.865, z),
				0.5,
				0.04,
				"y",
				Color3.fromRGB(20, 20, 22),
				SMOOTH,
				false,
				{ Name = "PocketHole" }
			)
		end
	end
	solid(m, cf, 0, 1.85, 0, 7, 0.7, 3.6, under, M.Wood, "Apron")
	legs(m, cf, 3, 1.4, 1.5, 0.7, under, M.Wood)
	rod(m, at(cf, 1.3, 2.9, 0.7) * CFrame.Angles(0, math.rad(18), 0), 0.09, 4.4, "x", C.PaleWood, M.Wood, false, {
		Name = "Cue",
	})
	for _, b in
		{
			{ 2.3, -0.5, Color3.fromRGB(226, 224, 214) },
			{ 1.4, -1, Color3.fromRGB(170, 44, 40) },
			{ 2.8, -0.1, Color3.fromRGB(206, 170, 60) },
		}
	do
		deco(m, Vector3.new(0.3, 0.3, 0.3), at(cf, b[1], 2.995, b[2]), b[3], SMOOTH, {
			Name = "Ball",
			Shape = Enum.PartType.Ball,
		})
	end
	local s = spots()
	table.insert(s.loot, at(cf, -2.4, 2.85, 0))
	return s
end

-- A long table against the wall under a cloth, with cups, a stack of plates and a plastic bowl
-- (the party).
function D.buffet(p, cf, rng, o)
	local w = o.w or 6
	local wood = Parts.jitter(rng, C.PaleWood, 0.2)
	local cloth = Color3.fromRGB(206, 202, 190)
	local m = Parts.model("Buffet", p)
	m.PrimaryPart = solid(m, cf, 0, 2.6, 0, w, 0.2, 2.2, wood, M.Wood, "Top")
	legs(m, cf, w / 2 - 0.3, 0.85, 2.5, 0.26, dark(wood, 0.15), M.Wood)
	trim(m, cf, 0, 2.71, 0, w + 0.1, 0.02, 2.3, cloth, SMOOTH, "Cloth")
	trim(m, cf, 0, 2.2, -1.14, w + 0.1, 1.04, 0.03, cloth, SMOOTH, "Cloth")
	for i = 1, 3 do
		deco(
			m,
			Vector3.new(0.9, 0.45, 0.45),
			at(cf, -w / 2 + i * w / 4, 3.15, rng:NextNumber(-0.4, 0.4)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(170, 44, 40),
			SMOOTH,
			{ Shape = Enum.PartType.Cylinder, Name = "Cup" }
		)
	end
	rod(m, at(cf, -0.75, 2.82, -0.6), 0.7, 0.2, "y", Color3.fromRGB(214, 212, 204), SMOOTH, false, { Name = "Plates" })
	rod(m, at(cf, 0.75, 2.86, -0.6), 0.85, 0.28, "y", Color3.fromRGB(70, 96, 130), SMOOTH, false, { Name = "Bowl" })
	local s = spots()
	table.insert(s.loot, at(cf, -w / 3, 2.72, 0.2))
	table.insert(s.loot, at(cf, w / 3, 2.72, 0.2))
	return s
end

-- The landmarks' own fittings, and the abandoned house's cellar -------------------------------------------
-- (Pieces of this module only, asked for by name through LandmarkKit's `Kit.piece` where
-- `Furniture.detailed` says so: each landmark keeps its old plain build for when the switch is off.
-- None of these draws from the building's random stream.)

-- A steel filing cabinet (`o.w` wide, `o.d` deep, `o.h` tall): four drawers and their pulls.
function D.filing(p, cf, _rng, o)
	local w, d, h = o.w or 2, o.d or 2, o.h or 4.4
	local col = o.color or Color3.fromRGB(120, 124, 128)
	local m = Parts.model("FilingCabinet", p)
	m.PrimaryPart = solid(m, cf, 0, h / 2, 0, w, h, d, col, M.Metal, "Body")
	local dh = (h - 0.2) / 4
	for i = 1, 4 do
		local y = 0.1 + dh * (i - 0.5)
		trim(m, cf, 0, y, -d / 2 - 0.02, w - 0.16, dh - 0.1, 0.05, pale(col, 0.1), M.Metal, "Drawer")
		trim(m, cf, 0, y + dh * 0.2, -d / 2 - 0.07, w * 0.4, 0.09, 0.08, CHROME, M.Metal, "Handle")
	end
	return spots()
end

-- A bench `o.w` long, its seat `o.h` up: planks on leg frames with a stretcher between them.
-- `o.padded`: a cushion of that colour on a dark frame. `o.steel`: steel legs (a locker room's).
function D.bench(p, cf, _rng, o)
	local w, d, h = o.w or 6, o.d or 1.6, o.h or 1.6
	local wood = o.color or C.PaleWood
	local frame = if o.steel then C.Steel else dark(if o.padded then C.DarkWood else wood, 0.2)
	local fm = if o.steel then M.Metal else M.Wood
	local m = Parts.model("Bench", p)
	local under = h - 0.2
	if o.padded then
		under = h - 0.7
		m.PrimaryPart = solid(m, cf, 0, h - 0.5, 0, w, 0.4, d, C.DarkWood, M.Wood, "Seat")
		slim(m, cf, 0, h - 0.15, 0, w - 0.1, 0.3, d - 0.1, o.padded, M.Fabric, "Cushion")
	else
		m.PrimaryPart = solid(m, cf, 0, h - 0.1, 0, w, 0.2, d, wood, M.WoodPlanks, "Seat")
	end
	local n = math.max(2, math.floor(w / 4 + 0.5) + 1)
	for i = 1, n do
		local x = -(w / 2 - 0.4) + (w - 0.8) * (i - 1) / (n - 1)
		slim(m, cf, x, under / 2, 0, 0.25, under, d - 0.3, frame, fm, "Leg")
	end
	slim(m, cf, 0, under * 0.4, 0, w - 0.8, 0.2, 0.2, frame, fm, "Stretcher")
	return spots()
end

-- A police cell's steel bunk (5.8 by 2.8, as it was) with a thin mattress, a pillow and a folded
-- blanket on it.
function D.bunk(p, cf, _rng, _o)
	local m = Parts.model("Bunk", p)
	m.PrimaryPart = solid(m, cf, 0, 1.95, 0, 5.8, 0.3, 2.8, C.Steel, M.Metal, "Bunk")
	for _, x in { -2.75, 2.75 } do
		solid(m, cf, x, 0.9, 0, 0.3, 1.8, 2.8, C.Steel, M.Metal, "Bunk")
	end
	trim(m, cf, 0, 2.2, 0, 5.4, 0.2, 2.5, Color3.fromRGB(96, 110, 104), SMOOTH, "Mattress")
	trim(m, cf, -1.95, 2.42, 0, 1.1, 0.24, 1.8, Color3.fromRGB(176, 174, 164), SMOOTH, "Pillow")
	trim(m, cf, 1.9, 2.41, 0, 1.3, 0.22, 2.1, Color3.fromRGB(104, 100, 92), M.Fabric, "Blanket")
	return spots()
end

-- An oil lantern (the cellar's, on the key's table): a font, a burner, a glass chimney between
-- two tubes, a cap and a wire handle. What other code knows it by is as Map/Nature's lantern has
-- it: a Model "Lantern", its flame "Glow", in it the PointLight "LanternLight" (tagged
-- "FlameLight", its Flicker attribute), the same colour, range and brightness, no halo.
function D.lantern(p, cf, _rng, o)
	local flame = o.color or Color3.fromRGB(255, 170, 80)
	local metal = Color3.fromRGB(32, 30, 28)
	local m = Parts.model("Lantern", p)
	m.PrimaryPart =
		rod(m, at(cf, 0, 0.05, 0), 0.95, 0.1, "y", metal, M.Metal, true, { Name = "Base", CastShadow = false })
	rod(m, at(cf, 0, 0.2, 0), 0.72, 0.2, "y", metal, M.Metal, false, { Name = "Font" })
	rod(m, at(cf, 0, 0.34, 0), 0.4, 0.08, "y", metal, M.Metal, false, { Name = "Burner" })
	rod(m, at(cf, 0, 0.74, 0), 0.56, 0.72, "y", flame:Lerp(Color3.new(1, 1, 1), 0.5), M.Glass, false, {
		Name = "Glass",
		Transparency = 0.55,
	})
	local glow = deco(m, Vector3.new(0.2, 0.42, 0.2), at(cf, 0, 0.6, 0), flame, M.Neon, { Name = "Glow" })
	rod(m, at(cf, 0, 1.16, 0), 0.95, 0.12, "y", metal, M.Metal, false, { Name = "Cap" })
	rod(m, at(cf, 0, 1.31, 0), 0.4, 0.18, "y", metal, M.Metal, false, { Name = "Cap" })
	for _, x in { -0.42, 0.42 } do
		rod(m, at(cf, x, 0.7, 0), 0.07, 1, "y", metal, M.Metal, false, { Name = "Tube" })
		deco(
			m,
			Vector3.new(0.05, 0.62, 0.05),
			at(cf, x * 0.82, 1.5, 0) * CFrame.Angles(0, 0, math.rad(if x > 0 then 13 else -13)),
			metal,
			M.Metal,
			{ Name = "Handle" }
		)
	end
	trim(m, cf, 0, 1.8, 0, 0.6, 0.05, 0.05, metal, M.Metal, "Handle")
	local light = Instance.new("PointLight")
	light.Name = "LanternLight"
	light.Color = flame
	light.Range = o.range or 20
	light.Brightness = o.brightness or 1.5
	light.Shadows = true
	light:SetAttribute("Flicker", o.flicker or 0.14)
	light.Parent = glow
	CollectionService:AddTag(light, "FlameLight")
	return spots()
end

-- The cell's cot (2.4 by 6.2, its head at +Z, as it was): an iron frame with a rail at its head
-- and its foot, a striped mattress, a pillow, a blanket thrown over the foot and down the side.
function D.cot(p, cf, _rng, _o)
	local iron = Color3.fromRGB(44, 42, 40)
	local wool = Color3.fromRGB(80, 74, 66)
	local m = Parts.model("Cot", p)
	m.PrimaryPart = solid(m, cf, 0, 1.325, 0, 2.4, 0.25, 6.2, iron, M.Metal, "Cot")
	for _, z in { -2.95, 2.95 } do
		local top = if z > 0 then 2.7 else 2
		for _, x in { -1.05, 1.05 } do
			slim(m, cf, x, top / 2, z, 0.24, top, 0.24, iron, M.Metal, "Cot")
		end
		slim(m, cf, 0, top - 0.1, z, 2.1, 0.14, 0.14, iron, M.Metal, "Cot")
	end
	trim(m, cf, 0, 1.56, -0.05, 2.2, 0.22, 5.6, Color3.fromRGB(128, 118, 98), SMOOTH, "Mattress")
	for _, x in { -0.5, 0.5 } do
		trim(m, cf, x, 1.675, -0.05, 0.14, 0.02, 5.6, Color3.fromRGB(72, 68, 62), SMOOTH, "Stripe")
	end
	trim(m, cf, 0, 1.8, 2.15, 1.6, 0.28, 0.9, Color3.fromRGB(150, 142, 124), SMOOTH, "Pillow")
	trim(m, cf, 0.1, 1.79, -1.9, 2.3, 0.24, 1.5, wool, M.Fabric, "Blanket")
	trim(m, cf, 1.22, 1.3, -1.9, 0.06, 1, 1.4, wool, M.Fabric, "Blanket")
	return spots()
end

-- A shackle on the wall (the piece's back): a plate with its ring, a chain down to the floor,
-- the cuff lying open at its end.
function D.shackle(p, cf, _rng, _o)
	local iron = Color3.fromRGB(44, 42, 40)
	local m = Parts.model("Shackle", p)
	m.PrimaryPart = trim(m, cf, 0, 3.4, -0.05, 0.6, 0.6, 0.1, iron, M.CorrodedMetal, "Plate")
	rod(m, at(cf, 0, 3.4, -0.16), 0.34, 0.12, "z", iron, M.Metal, false, { Name = "Ring" })
	for i = 1, 6 do
		deco(
			m,
			Vector3.new(0.07, 0.52, 0.22),
			at(cf, 0, 3.15 - (i - 1) * 0.45, -0.2) * CFrame.Angles(0, if i % 2 == 0 then math.rad(90) else 0, 0),
			iron,
			M.Metal,
			{ Name = "Link" }
		)
	end
	deco(m, Vector3.new(0.5, 0.07, 0.22), at(cf, 0.2, 0.6, -0.3) * CFrame.Angles(0, 0, math.rad(-55)), iron, M.Metal, {
		Name = "Link",
	})
	rod(m, at(cf, 0.5, 0.09, -0.5), 0.6, 0.16, "y", iron, M.CorrodedMetal, false, { Name = "Cuff" })
	return spots()
end

-- The cell's bucket: its rim, the dark in it, the handle fallen across it.
function D.bucket(p, cf, _rng, _o)
	local col = Color3.fromRGB(78, 74, 68)
	local m = Parts.model("Bucket", p)
	m.PrimaryPart = rod(m, at(cf, 0, 0.6, 0), 1, 1.2, "y", col, M.CorrodedMetal, true, { Name = "Bucket" })
	rod(m, at(cf, 0, 1.22, 0), 1.12, 0.08, "y", dark(col, 0.25), M.CorrodedMetal, false, { Name = "Rim" })
	rod(m, at(cf, 0, 1.265, 0), 0.92, 0.02, "y", Color3.fromRGB(34, 32, 30), SMOOTH, false, { Name = "Dark" })
	rod(m, at(cf, 0.15, 1.3, 0) * CFrame.Angles(0, 0.5, 0), 0.06, 1.14, "x", dark(col, 0.25), M.Metal, false, {
		Name = "Handle",
	})
	return spots()
end

-- The cellar's boiler, cold for years (3.2 across, 6.2 tall, as it was; its flue is the house's):
-- the shell on a base under a stepped dome, two riveted bands, a firebox door with its latch, a
-- pressure gauge.
function D.boiler(p, cf, _rng, _o)
	local col = Color3.fromRGB(70, 66, 60)
	local iron = Color3.fromRGB(44, 42, 40)
	local m = Parts.model("Boiler", p)
	m.PrimaryPart = rod(m, at(cf, 0, 3, 0), 3.2, 5.2, "y", col, M.CorrodedMetal, true, { Name = "Boiler" })
	rod(m, at(cf, 0, 0.2, 0), 2.6, 0.4, "y", iron, M.CorrodedMetal, true, { Name = "Base", CastShadow = false })
	rod(m, at(cf, 0, 5.8, 0), 2.7, 0.4, "y", col, M.CorrodedMetal, false, { Name = "Dome" })
	rod(m, at(cf, 0, 6.1, 0), 1.6, 0.2, "y", col, M.CorrodedMetal, false, { Name = "Dome" })
	for _, y in { 1.9, 4.3 } do
		rod(m, at(cf, 0, y, 0), 3.28, 0.14, "y", iron, M.CorrodedMetal, false, { Name = "Band" })
	end
	trim(m, cf, 0, 1.2, -1.56, 1.1, 1, 0.14, iron, M.CorrodedMetal, "Door")
	trim(m, cf, 0.38, 1.2, -1.66, 0.1, 0.5, 0.1, Color3.fromRGB(104, 100, 92), M.Metal, "Latch")
	rod(m, at(cf, -0.7, 3.5, -1.45), 0.62, 0.1, "z", iron, M.Metal, false, { Name = "Gauge" })
	rod(m, at(cf, -0.7, 3.5, -1.5), 0.5, 0.06, "z", Color3.fromRGB(124, 120, 106), M.Metal, false, { Name = "Gauge" })
	return spots()
end

return D
