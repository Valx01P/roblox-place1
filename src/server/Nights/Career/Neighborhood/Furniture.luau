-- ModuleScript → Server.Nights.Career.Neighborhood.Furniture
-- Cheap part-built furniture for the neighborhood's houses, and the furnisher that lays a room
-- out: pieces go against the walls clear of doorways, door swings, stairs and (for tall pieces)
-- windows; tables and rugs go in the middle. Every piece reports the surfaces loot can sit on.
--
-- Coordinates: a piece is built at `cf`, a CFrame on the floor at the centre of its footprint
-- whose front (-Z) faces into the room; its back is at +Z, against the wall. Spot CFrames are on
-- the surface (an item's base goes there), facing the same way as the piece.
--
-- Loot spots never hold built "loot-looking" props: no TVs, laptops, microwaves, paintings or
-- guitars are built here (Career/Loot spawns those on the spots).
--
-- Phase 2 (docs/CAREER.md "T's own building mix"): safes ("CareerSafe") and party speakers
-- ("CareerSpeaker") come out of the furnisher too, so they never block a doorway or a window;
-- the house tags them with its HouseId. The furnisher also hands back each room's hiding
-- corners (clear floor in its corners, where a frightened resident crouches). Sofas, beds and
-- fridges use CreatorStore.Career models when the lead has stocked them (Parts.fit).

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)
local SafeLook = require(script.Parent.Parent.SafeLook)

local Furniture = {}

-- THE SWITCH for the detailed builds (2026-12-14). The owner: "ideally if you can, you'd also
-- make things like sinks and toilets look more detailed too, even though they are destroyable".
-- true: the plumbing is built in detail (the toilet, the vanity and its mirror, the tub, the
-- kitchen counter's sink, the gas station's mop sink, the cells' steel toilets), still out of
-- plain parts that break like the rest. false: every piece is built exactly as it was before
-- that day. The old builds are kept, each one under its builder's `if not DETAILED_FIXTURES`.
-- Other files read it as `Furniture.detailed` (GasStation's mop sink).
local DETAILED_FIXTURES = true
Furniture.detailed = DETAILED_FIXTURES

local M = Parts.M
local C = Parts.C
local part, deco = Parts.part, Parts.deco

export type Spots = { loot: { CFrame }, big: { CFrame }, safe: Model?, speaker: BasePart? }
type Builder = (parent: Instance, cf: CFrame, rng: Random, o: { [string]: any }) -> Spots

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

-- Pieces go straight into the room's folder (a Model each would only cost instances);
-- chairs stay Models: they can be picked up as one.
local function grp(_name: string, p: Instance): Instance
	return p
end

local function at(cf: CFrame, x: number, y: number, z: number): CFrame
	return cf * CFrame.new(x, y, z)
end

local function spots(): Spots
	return { loot = {}, big = {} }
end

-- Detailed pieces (DETAILED_FIXTURES) -----------------------------------------------------------------
-- A detailed piece is one Model with its body as the PrimaryPart. Career/Demolish takes a
-- furniture Model as one rigid piece (welded to that part), so the taps, lids and knobs go with
-- the body they are on: nothing small is left hanging where the piece stood, and the morning
-- puts all of it back. (The old builds are loose parts in the room's folder, each its own piece.)
-- Names: nothing here is called "Inside" (Demolish never moves that) or holds one of Albedo's
-- skip words (Hole, Pit, Gap, Slot...), so every colour goes through Map/Albedo like the rest.
local SMOOTH = M.SmoothPlastic
local CHROME = Color3.fromRGB(214, 218, 222) -- taps, handles, levers (Metal reads darker than its colour)
local DRAIN = Color3.fromRGB(74, 76, 80)
local SEAT = Color3.fromRGB(178, 180, 178) -- a toilet's seat and lid: a shade off the porcelain
local BOWL = Color3.fromRGB(136, 144, 150) -- the shade inside a bowl or a basin
local WATER = Color3.fromRGB(80, 114, 134)

-- A cylinder `len` long and `d` across, centred on `cf`, its axis along the piece's "x", "y" or
-- "z". `solid`: it collides and casts a shadow (Parts.part); otherwise a detail (Parts.deco).
local function rod(
	m: Instance,
	cf: CFrame,
	d: number,
	len: number,
	axis: string,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?,
	props: { [string]: any }?
): Part
	local turn = if axis == "y"
		then CFrame.Angles(0, 0, math.rad(90))
		elseif axis == "z" then CFrame.Angles(0, math.rad(90), 0)
		else CFrame.identity
	local p = (if solid then part else deco)(m, Vector3.new(len, d, d), cf * turn, color, material, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- Pieces -------------------------------------------------------------------------------------------

local B: { [string]: Builder } = {}

function B.sofa(p, cf, rng, o)
	local w = o.w or 7
	local s = spots()
	table.insert(s.loot, at(cf, -w / 4, 1.3, -0.3))
	table.insert(s.loot, at(cf, w / 4, 1.3, -0.3))
	if Parts.fit("Sofa", p, cf, Vector3.new(w, 3.3, 3.2)) then
		return s
	end
	local m = grp("Sofa", p)
	local col = Parts.pick(rng, FABRICS)
	part(m, Vector3.new(w, 1.3, 3), at(cf, 0, 0.65, 0), col, M.Fabric)
	part(m, Vector3.new(w, 2.1, 0.8), at(cf, 0, 2.2, 1.1), col, M.Fabric)
	for _, x in { -(w / 2 - 0.35), w / 2 - 0.35 } do
		part(m, Vector3.new(0.7, 1, 3), at(cf, x, 1.8, 0), col:Lerp(Color3.new(), 0.08), M.Fabric)
	end
	return s
end

function B.armchair(p, cf, rng, _o)
	local m = grp("Armchair", p)
	local col = Parts.pick(rng, FABRICS)
	part(m, Vector3.new(3.2, 1.3, 3.2), at(cf, 0, 0.65, 0), col, M.Fabric)
	part(m, Vector3.new(3.2, 2.1, 0.7), at(cf, 0, 2.2, 1.25), col, M.Fabric)
	for _, x in { -1.3, 1.3 } do
		part(m, Vector3.new(0.6, 0.9, 3.2), at(cf, x, 1.75, 0), col, M.Fabric)
	end
	local s = spots()
	table.insert(s.loot, at(cf, 0, 1.3, -0.3))
	return s
end

function B.coffeetable(p, cf, rng, _o)
	local m = grp("CoffeeTable", p)
	local wood = Parts.jitter(rng, C.Wood, 0.2)
	part(m, Vector3.new(4.6, 0.25, 2.4), at(cf, 0, 1.475, 0), wood, M.Wood)
	part(m, Vector3.new(3.9, 1.35, 1.8), at(cf, 0, 0.675, 0), wood:Lerp(Color3.new(), 0.25), M.Wood)
	local s = spots()
	table.insert(s.loot, at(cf, -1.2, 1.6, 0))
	table.insert(s.loot, at(cf, 1.2, 1.6, 0))
	return s
end

function B.tvstand(p, cf, rng, _o)
	local m = grp("TVStand", p)
	local wood = Parts.jitter(rng, C.DarkWood, 0.2)
	part(m, Vector3.new(5.2, 2.2, 1.8), at(cf, 0, 1.1, 0), wood, M.Wood)
	deco(m, Vector3.new(4.8, 1.6, 0.05), at(cf, 0, 1.05, -0.92), wood:Lerp(Color3.new(), 0.3), M.Wood)
	local s = spots()
	table.insert(s.big, at(cf, 0, 2.2, 0.1))
	return s
end

function B.bookshelf(p, cf, rng, _o)
	local m = grp("Bookshelf", p)
	local wood = Parts.jitter(rng, C.Wood, 0.25)
	part(m, Vector3.new(4, 7, 0.2), at(cf, 0, 3.5, 0.6), wood, M.Wood)
	for _, x in { -1.9, 1.9 } do
		part(m, Vector3.new(0.2, 7, 1.4), at(cf, x, 3.5, 0), wood, M.Wood)
	end
	for _, y in { 0.15, 2.45, 4.75 } do
		part(m, Vector3.new(3.6, 0.2, 1.4), at(cf, 0, y, 0), wood, M.Wood)
	end
	-- A few rows of books (one flat block of spines each).
	deco(m, Vector3.new(2.6, 1.6, 1), at(cf, -0.4, 1.05, 0.1), Parts.pick(rng, BOOKS), M.SmoothPlastic)
	deco(m, Vector3.new(1.8, 1.5, 1), at(cf, -0.8, 5.6, 0.1), Parts.pick(rng, BOOKS), M.SmoothPlastic)
	local s = spots()
	table.insert(s.loot, at(cf, 0.9, 2.55, -0.1))
	table.insert(s.loot, at(cf, 0, 4.85, -0.1))
	table.insert(s.loot, at(cf, 1.1, 0.25, -0.1))
	return s
end

function B.endtable(p, cf, rng, _o)
	local m = grp("EndTable", p)
	local wood = Parts.jitter(rng, C.Wood, 0.2)
	part(m, Vector3.new(1.9, 2.2, 1.9), at(cf, 0, 1.1, 0), wood, M.Wood)
	local s = spots()
	table.insert(s.loot, at(cf, 0, 2.2, 0))
	return s
end

function B.floorlamp(p, cf, _rng, o)
	local m = grp("FloorLamp", p)
	Parts.disc(m, at(cf, 0, 0.1, 0).Position, 1.2, 0.2, C.Black, M.Metal)
	Parts.post(m, at(cf, 0, 0.2, 0).Position, 4.8, 0.2, C.Black, M.Metal)
	local shade = Parts.post(m, at(cf, 0, 4.6, 0).Position, 1.3, 1.5, Color3.fromRGB(226, 214, 190), M.Fabric)
	shade.CastShadow = false
	if o.lit ~= false then
		Parts.pointLight(shade, 10, 0.55, C.Warm, false)
	end
	return spots()
end

-- The kitchen counter, detailed: the worktop is four slabs round a steel sink sunk into it (two
-- bowls, a drain, a swan-neck tap with its lever), on the cabinet. The sink is where the old one
-- was (the same end, the same 2 studs of worktop), so the loot spots are the old ones, on the
-- long slab. `o.old`: the abandoned house's (dull steel, a stained bowl).
local function counter(p: Instance, cf: CFrame, rng: Random, o: { [string]: any }): Spots
	local len = o.w or 10
	local cab = Parts.jitter(rng, o.cabinet or C.Cabinet, 0.08)
	local steel = if o.old then Color3.fromRGB(112, 108, 100) else CHROME
	local m = Parts.model("Counter", p)
	m.PrimaryPart = part(m, Vector3.new(len, 2.8, 2.2), at(cf, 0, 1.4, 0.1), cab, M.Wood, { Name = "Cabinet" })
	local sx = len / 2 - 1.8
	local x0, x1 = -len / 2 - 0.05, len / 2 + 0.05
	local a, b = sx - 1, sx + 1
	local top = { Name = "Worktop" }
	part(m, Vector3.new(a - x0, 0.3, 2.5), at(cf, (x0 + a) / 2, 2.95, 0), C.Counter, M.Marble, top)
	part(m, Vector3.new(x1 - b, 0.3, 2.5), at(cf, (x1 + b) / 2, 2.95, 0), C.Counter, M.Marble, top)
	part(m, Vector3.new(2, 0.3, 0.5), at(cf, sx, 2.95, -1), C.Counter, M.Marble, top)
	part(m, Vector3.new(2, 0.3, 0.8), at(cf, sx, 2.95, 0.85), C.Counter, M.Marble, top)
	local basin = if o.old then Color3.fromRGB(96, 92, 84) else C.Steel
	deco(m, Vector3.new(2, 0.05, 1.2), at(cf, sx, 2.825, -0.15), basin, M.Metal, { Name = "Basin" })
	deco(m, Vector3.new(0.1, 0.2, 1.2), at(cf, sx + 0.2, 2.95, -0.15), basin, M.Metal, { Name = "Basin" })
	rod(m, at(cf, sx - 0.45, 2.86, -0.15), 0.28, 0.02, "y", DRAIN, M.Metal, false, { Name = "Drain" })
	rod(m, at(cf, sx, 3.55, 0.82), 0.16, 0.9, "y", steel, M.Metal, false, { Name = "Tap" })
	rod(m, at(cf, sx, 3.94, 0.5), 0.13, 0.76, "z", steel, M.Metal, false, { Name = "Tap" })
	deco(m, Vector3.new(0.42, 0.08, 0.1), at(cf, sx + 0.3, 3.22, 0.82), steel, M.Metal, { Name = "Tap" })
	-- (the wall cabinets over it: their own piece, on the wall, as they were)
	deco(p, Vector3.new(len, 2.4, 1.2), at(cf, 0, 7.3, 0.6), cab, M.Wood)
	local s = spots()
	local x = -len / 2 + 1.4
	while x < sx - 2 do
		table.insert(s.loot, at(cf, x, 3.1, -0.1))
		x += 2.6
	end
	return s
end

function B.counter(p, cf, rng, o)
	if DETAILED_FIXTURES then
		return counter(p, cf, rng, o)
	end
	local len = o.w or 10
	local m = grp("Counter", p)
	local cab = Parts.jitter(rng, o.cabinet or C.Cabinet, 0.08)
	part(m, Vector3.new(len, 2.9, 2.2), at(cf, 0, 1.45, 0.1), cab, M.Wood)
	part(m, Vector3.new(len + 0.1, 0.2, 2.5), at(cf, 0, 3.0, 0), C.Counter, M.Marble)
	deco(m, Vector3.new(len, 2.4, 1.2), at(cf, 0, 7.3, 0.6), cab, M.Wood)
	-- Sink + faucet at one end.
	local sx = len / 2 - 1.8
	deco(m, Vector3.new(2.2, 0.06, 1.4), at(cf, sx, 3.12, -0.05), C.Steel, M.Metal)
	deco(m, Vector3.new(0.2, 0.9, 0.2), at(cf, sx, 3.5, 0.75), C.Steel, M.Metal)
	local s = spots()
	local x = -len / 2 + 1.4
	while x < sx - 2 do
		table.insert(s.loot, at(cf, x, 3.1, -0.1))
		x += 2.6
	end
	return s
end

function B.fridge(p, cf, rng, _o)
	if Parts.fit("Fridge", p, cf, Vector3.new(3, 6.8, 2.9)) then
		return spots()
	end
	local m = grp("Fridge", p)
	local col = Parts.jitter(rng, C.Appliance, 0.05)
	part(m, Vector3.new(3, 6.8, 2.8), at(cf, 0, 3.4, 0), col, M.SmoothPlastic)
	deco(m, Vector3.new(0.2, 2.6, 0.2), at(cf, 1.2, 4.2, -1.5), C.Steel, M.Metal)
	deco(m, Vector3.new(2.9, 0.06, 0.05), at(cf, 0, 4.6, -1.42), col:Lerp(Color3.new(), 0.25), M.SmoothPlastic)
	return spots()
end

function B.stove(p, cf, _rng, _o)
	local m = grp("Stove", p)
	part(m, Vector3.new(3, 3, 2.4), at(cf, 0, 1.5, 0), C.Appliance, M.SmoothPlastic)
	deco(m, Vector3.new(2.8, 0.06, 2.2), at(cf, 0, 3.03, 0), C.Black, M.Metal)
	deco(m, Vector3.new(3, 0.9, 0.3), at(cf, 0, 3.45, 1.05), C.Appliance, M.SmoothPlastic)
	deco(m, Vector3.new(2.2, 1.2, 0.05), at(cf, 0, 1.4, -1.22), C.Black, M.Glass)
	return spots()
end

local function chair(p: Instance, cf: CFrame, wood: Color3): Model
	local m = Parts.model("Chair", p)
	local seat = part(m, Vector3.new(1.6, 0.25, 1.6), at(cf, 0, 1.55, 0), wood, M.Wood, { Name = "Seat" })
	part(m, Vector3.new(1.6, 1.8, 0.2), at(cf, 0, 2.55, 0.7), wood, M.Wood)
	for _, x in { -0.7, 0.7 } do
		part(m, Vector3.new(0.18, 1.45, 1.5), at(cf, x, 0.72, 0), wood, M.Wood)
	end
	m.PrimaryPart = seat
	-- Small and loose: you can pick it up (Career/Handling).
	CollectionService:AddTag(m, "CareerLoose")
	return m
end

-- Dining table, chairs on its long sides (o.chairs = 2 or 4, default 4).
function B.diningtable(p, cf, rng, o)
	local w, d = o.w or 6, o.d or 3.6
	local m = grp("DiningTable", p)
	local wood = Parts.jitter(rng, C.PaleWood, 0.2)
	part(m, Vector3.new(w, 0.25, d), at(cf, 0, 2.55, 0), wood, M.Wood)
	for _, x in { -(w / 2 - 0.8), w / 2 - 0.8 } do
		part(m, Vector3.new(0.5, 2.42, d - 0.8), at(cf, x, 1.21, 0), wood:Lerp(Color3.new(), 0.2), M.Wood)
	end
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

function B.bed(p, cf, rng, o)
	local w = o.w or 5
	if Parts.fit("Bed", p, cf, Vector3.new(w + 0.2, 3.8, 7.2)) then
		local s = spots()
		table.insert(s.loot, at(cf, 0, 2.0, -1.4))
		return s
	end
	local m = grp("Bed", p)
	local wood = Parts.jitter(rng, C.Wood, 0.2)
	part(m, Vector3.new(w, 1, 7), at(cf, 0, 0.5, 0), wood, M.Wood)
	part(m, Vector3.new(w - 0.2, 0.9, 6.6), at(cf, 0, 1.45, -0.1), C.Mattress, M.Fabric)
	part(m, Vector3.new(w + 0.2, 3.8, 0.4), at(cf, 0, 1.9, 3.3), wood, M.Wood)
	deco(m, Vector3.new(w - 1.2, 0.45, 1.1), at(cf, 0, 2.1, 2.4), C.Mattress:Lerp(Color3.new(1, 1, 1), 0.3), M.Fabric)
	deco(m, Vector3.new(w + 0.05, 0.12, 4.4), at(cf, 0, 1.95, -1.2), Parts.pick(rng, BLANKETS), M.Fabric)
	local s = spots()
	table.insert(s.loot, at(cf, 0, 2.0, -1.4))
	return s
end

function B.nightstand(p, cf, rng, _o)
	local m = grp("Nightstand", p)
	local wood = Parts.jitter(rng, C.Wood, 0.2)
	part(m, Vector3.new(1.8, 2.2, 1.6), at(cf, 0, 1.1, 0), wood, M.Wood)
	deco(m, Vector3.new(1.4, 0.06, 0.05), at(cf, 0, 1.6, -0.82), wood:Lerp(Color3.new(), 0.4), M.Wood)
	local s = spots()
	table.insert(s.loot, at(cf, 0, 2.2, 0))
	return s
end

function B.dresser(p, cf, rng, o)
	local w = o.w or 5
	local m = grp("Dresser", p)
	local wood = Parts.jitter(rng, C.DarkWood, 0.25)
	part(m, Vector3.new(w, 3.4, 1.8), at(cf, 0, 1.7, 0), wood, M.Wood)
	for _, y in { 1.1, 2.3 } do
		deco(m, Vector3.new(w - 0.4, 0.06, 0.05), at(cf, 0, y, -0.92), wood:Lerp(Color3.new(), 0.4), M.Wood)
	end
	local s = spots()
	table.insert(s.loot, at(cf, -w / 4, 3.4, 0))
	table.insert(s.loot, at(cf, w / 4, 3.4, 0))
	return s
end

function B.wardrobe(p, cf, rng, _o)
	local m = grp("Wardrobe", p)
	local wood = Parts.jitter(rng, C.Wood, 0.25)
	part(m, Vector3.new(4, 7, 2), at(cf, 0, 3.5, 0), wood, M.Wood)
	deco(m, Vector3.new(0.06, 6.4, 0.05), at(cf, 0, 3.5, -1.02), wood:Lerp(Color3.new(), 0.4), M.Wood)
	return spots()
end

function B.desk(p, cf, rng, _o)
	local m = grp("Desk", p)
	local wood = Parts.jitter(rng, C.PaleWood, 0.25)
	-- (The footprint is 3.8 deep: the desk against the wall at the back, its chair in front.)
	part(m, Vector3.new(4.6, 0.2, 2.2), at(cf, 0, 2.6, 0.8), wood, M.Wood)
	for _, x in { -2.1, 2.1 } do
		part(m, Vector3.new(0.3, 2.5, 2.1), at(cf, x, 1.25, 0.8), wood, M.Wood)
	end
	chair(p, at(cf, 0.4, 0, -0.75) * CFrame.Angles(0, math.pi + 0.3, 0), wood)
	local s = spots()
	table.insert(s.loot, at(cf, -1.1, 2.7, 0.9))
	table.insert(s.loot, at(cf, 1.1, 2.7, 0.9))
	return s
end

-- The tub, detailed: hollow (a floor and four walls: you can step into it), a panel on its front,
-- a drain and an overflow, and at one end a spout between two taps.
local function tub(p: Instance, cf: CFrame): Spots
	local m = Parts.model("Tub", p)
	local white = C.Porcelain
	m.PrimaryPart = part(m, Vector3.new(6, 0.55, 2.8), at(cf, 0, 0.275, 0), white, SMOOTH, { Name = "Base" })
	for _, z in { -1.25, 1.25 } do
		part(m, Vector3.new(6, 1.45, 0.3), at(cf, 0, 1.275, z), white, SMOOTH, { Name = "Rim" })
	end
	for _, x in { -2.825, 2.825 } do
		part(m, Vector3.new(0.35, 1.45, 2.2), at(cf, x, 1.275, 0), white, SMOOTH, { Name = "Rim" })
	end
	deco(m, Vector3.new(5.5, 1.5, 0.05), at(cf, 0, 0.95, -1.425), white:Lerp(Color3.new(), 0.12), SMOOTH, {
		Name = "Panel",
	})
	rod(m, at(cf, 2.1, 0.56, 0), 0.3, 0.02, "y", DRAIN, M.Metal, false, { Name = "Drain" })
	rod(m, at(cf, 2.635, 1.5, 0), 0.26, 0.03, "x", CHROME, M.Metal, false, { Name = "Overflow" })
	rod(m, at(cf, 2.82, 2.2, 0), 0.2, 0.4, "y", CHROME, M.Metal, false, { Name = "Tap" })
	rod(m, at(cf, 2.55, 2.33, 0), 0.15, 0.6, "x", CHROME, M.Metal, false, { Name = "Tap" })
	for _, z in { -0.6, 0.6 } do
		rod(m, at(cf, 2.82, 2.09, z), 0.24, 0.18, "y", CHROME, M.Metal, false, { Name = "Tap" })
	end
	return spots()
end

function B.tub(p, cf, _rng, _o)
	if DETAILED_FIXTURES then
		return tub(p, cf)
	end
	local m = grp("Tub", p)
	part(m, Vector3.new(6, 2, 2.8), at(cf, 0, 1, 0), C.Porcelain, M.SmoothPlastic)
	deco(m, Vector3.new(5.3, 0.06, 2.1), at(cf, 0, 2.02, 0), Color3.fromRGB(190, 196, 196), M.SmoothPlastic)
	return spots()
end

-- The toilet, detailed: a foot, the bowl on it (round at the front, a deck at the back), the seat
-- down and the lid up against the tank, water in the bowl, the tank on the deck with its own lid
-- and a flush lever. `o.cell`: a police cell's (steel, no seat or lid, a push button).
local function toilet(p: Instance, cf: CFrame, o: { [string]: any }): Spots
	local cell = o.cell == true
	local body = if cell then C.Steel else C.Porcelain
	local mat = if cell then M.Metal else SMOOTH
	local m = Parts.model("Toilet", p)
	part(m, Vector3.new(0.85, 0.7, 1.6), at(cf, 0, 0.35, 0.05), body, mat, { Name = "Foot" })
	m.PrimaryPart = part(m, Vector3.new(1.4, 0.75, 1.8), at(cf, 0, 1.075, 0.35), body, mat, { Name = "Bowl" })
	rod(m, at(cf, 0, 1.075, -0.55), 1.4, 0.75, "y", body, mat, true, { Name = "Bowl" })
	local rim = 1.45 -- (the bowl's top)
	if not cell then
		deco(m, Vector3.new(1.46, 0.08, 0.95), at(cf, 0, 1.49, -0.075), SEAT, SMOOTH, { Name = "Seat" })
		rod(m, at(cf, 0, 1.49, -0.55), 1.46, 0.08, "y", SEAT, SMOOTH, false, { Name = "Seat" })
		rim = 1.53
		deco(m, Vector3.new(1.3, 0.6, 0.07), at(cf, 0, 1.83, 0.475), SEAT, SMOOTH, { Name = "Lid" })
		rod(m, at(cf, 0, 2.13, 0.475), 1.3, 0.07, "z", SEAT, SMOOTH, false, { Name = "Lid" })
	end
	-- (the bowl's own shade and the water in it, flat on the rim: from above, the way down)
	rod(m, at(cf, 0, rim + 0.01, -0.5), 1.04, 0.02, "y", if cell then DRAIN else BOWL, mat, false, { Name = "Well" })
	rod(m, at(cf, 0, rim + 0.03, -0.5), 0.62, 0.02, "y", WATER, SMOOTH, false, {
		Name = "Water",
		Transparency = 0.15,
		Reflectance = 0.12,
	})
	part(m, Vector3.new(1.7, 1.2, 0.7), at(cf, 0, 2.05, 0.9), body, mat, { Name = "Tank" })
	if cell then
		rod(m, at(cf, 0, 2.2, 0.52), 0.24, 0.08, "z", CHROME, M.Metal, false, { Name = "Button" })
	else
		deco(m, Vector3.new(1.8, 0.13, 0.8), at(cf, 0, 2.715, 0.9), body, mat, { Name = "TankLid" })
		deco(m, Vector3.new(0.26, 0.08, 0.12), at(cf, -0.7, 2.44, 0.5), CHROME, M.Metal, { Name = "Lever" })
	end
	return spots()
end

function B.toilet(p, cf, _rng, o)
	if DETAILED_FIXTURES then
		return toilet(p, cf, o)
	end
	local m = grp("Toilet", p)
	part(m, Vector3.new(1.5, 1.4, 1.8), at(cf, 0, 0.7, -0.3), C.Porcelain, M.SmoothPlastic)
	part(m, Vector3.new(1.8, 1.6, 0.7), at(cf, 0, 1.9, 0.9), C.Porcelain, M.SmoothPlastic)
	deco(m, Vector3.new(1.5, 0.1, 1.7), at(cf, 0, 1.45, -0.3), C.Porcelain:Lerp(Color3.new(), 0.05), M.SmoothPlastic)
	return spots()
end

-- The vanity, detailed: a cabinet with two doors and their knobs, a thick ceramic top in four
-- slabs round a basin sunk into it (its floor, a drain), a tap with a spout between two handles,
-- and the mirror in a frame on the wall over it (its own piece: it stays on the wall when the
-- cabinet goes). The loot spot is the old one, on the wide slab beside the basin.
local function vanity(p: Instance, cf: CFrame, rng: Random): Spots
	local wood = Parts.jitter(rng, C.Cabinet, 0.1)
	local m = Parts.model("Vanity", p)
	m.PrimaryPart = part(m, Vector3.new(3, 2.35, 1.8), at(cf, 0, 1.175, 0), wood, M.Wood, { Name = "Cabinet" })
	local top = { Name = "Top" }
	part(m, Vector3.new(0.4, 0.5, 1.9), at(cf, -1.35, 2.6, 0), C.Porcelain, SMOOTH, top)
	part(m, Vector3.new(1.3, 0.5, 1.9), at(cf, 0.9, 2.6, 0), C.Porcelain, SMOOTH, top)
	part(m, Vector3.new(1.4, 0.5, 0.35), at(cf, -0.45, 2.6, -0.775), C.Porcelain, SMOOTH, top)
	part(m, Vector3.new(1.4, 0.5, 0.65), at(cf, -0.45, 2.6, 0.625), C.Porcelain, SMOOTH, top)
	deco(m, Vector3.new(1.4, 0.06, 0.9), at(cf, -0.45, 2.38, -0.15), BOWL, SMOOTH, { Name = "Basin" })
	rod(m, at(cf, -0.45, 2.42, -0.15), 0.22, 0.02, "y", DRAIN, M.Metal, false, { Name = "Drain" })
	rod(m, at(cf, -0.45, 3.1, 0.62), 0.16, 0.5, "y", CHROME, M.Metal, false, { Name = "Tap" })
	rod(m, at(cf, -0.45, 3.29, 0.36), 0.12, 0.62, "z", CHROME, M.Metal, false, { Name = "Tap" })
	for _, x in { -0.87, -0.03 } do
		rod(m, at(cf, x, 2.94, 0.62), 0.2, 0.18, "y", CHROME, M.Metal, false, { Name = "Tap" })
	end
	local door = wood:Lerp(Color3.new(), 0.12)
	for _, x in { -0.74, 0.74 } do
		deco(m, Vector3.new(1.4, 1.95, 0.05), at(cf, x, 1.2, -0.925), door, M.Wood, { Name = "Door" })
	end
	for _, x in { -0.16, 0.16 } do
		rod(m, at(cf, x, 1.6, -0.98), 0.13, 0.08, "z", CHROME, M.Metal, false, { Name = "Knob" })
	end
	local mm = Parts.model("Mirror", p)
	mm.PrimaryPart = deco(mm, Vector3.new(2.64, 2.84, 0.05), at(cf, 0, 4.8, 0.915), door, M.Wood, { Name = "Frame" })
	deco(mm, Vector3.new(2.4, 2.6, 0.08), at(cf, 0, 4.8, 0.86), Color3.fromRGB(170, 184, 190), M.Glass, {
		Reflectance = 0.25,
	})
	local s = spots()
	table.insert(s.loot, at(cf, 1, 2.85, 0.2))
	return s
end

function B.vanity(p, cf, rng, _o)
	if DETAILED_FIXTURES then
		return vanity(p, cf, rng)
	end
	local m = grp("Vanity", p)
	local wood = Parts.jitter(rng, C.Cabinet, 0.1)
	part(m, Vector3.new(3, 2.7, 1.8), at(cf, 0, 1.35, 0), wood, M.Wood)
	part(m, Vector3.new(3.1, 0.15, 1.9), at(cf, 0, 2.77, 0), C.Porcelain, M.Marble)
	deco(m, Vector3.new(1.4, 0.06, 1), at(cf, 0, 2.86, -0.1), Color3.fromRGB(190, 196, 196), M.SmoothPlastic)
	deco(m, Vector3.new(2.4, 2.6, 0.08), at(cf, 0, 4.8, 0.86), Color3.fromRGB(170, 184, 190), M.Glass, {
		Reflectance = 0.25,
	})
	local s = spots()
	table.insert(s.loot, at(cf, 1, 2.85, 0.2))
	return s
end

-- A mop sink (the gas station's back room; built only with DETAILED_FIXTURES on: the station
-- keeps its old plain block for when it's off): a low floor basin, hollow, with a drain, and a
-- service tap on the wall over it. 2.4 wide, 1.4 deep, its back to the wall.
function B.mopsink(p, cf, _rng, _o)
	local m = Parts.model("MopSink", p)
	local c = C.Porcelain:Lerp(Color3.fromRGB(150, 140, 120), 0.3) -- (well used)
	m.PrimaryPart = part(m, Vector3.new(2.4, 0.3, 1.4), at(cf, 0, 0.15, 0), c, SMOOTH, { Name = "Base" })
	for _, z in { -0.61, 0.61 } do
		part(m, Vector3.new(2.4, 0.7, 0.18), at(cf, 0, 0.65, z), c, SMOOTH, { Name = "Rim" })
	end
	for _, x in { -1.11, 1.11 } do
		part(m, Vector3.new(0.18, 0.7, 1.04), at(cf, x, 0.65, 0), c, SMOOTH, { Name = "Rim" })
	end
	rod(m, at(cf, 0, 0.31, 0), 0.3, 0.02, "y", DRAIN, M.Metal, false, { Name = "Drain" })
	rod(m, at(cf, 0, 3, 0.58), 0.16, 0.9, "x", CHROME, M.Metal, false, { Name = "Tap" })
	rod(m, at(cf, 0, 2.94, 0.3), 0.13, 0.6, "z", CHROME, M.Metal, false, { Name = "Tap" })
	for _, x in { -0.5, 0.5 } do
		rod(m, at(cf, x, 3.16, 0.58), 0.22, 0.14, "y", CHROME, M.Metal, false, { Name = "Tap" })
	end
	return spots()
end

function B.workbench(p, cf, rng, o)
	local w = o.w or 8
	local m = grp("Workbench", p)
	local wood = Parts.jitter(rng, C.PaleWood, 0.2)
	part(m, Vector3.new(w, 0.3, 2.6), at(cf, 0, 3.05, 0), wood, M.WoodPlanks)
	for _, x in { -(w / 2 - 0.3), w / 2 - 0.3 } do
		part(m, Vector3.new(0.4, 2.9, 2.4), at(cf, x, 1.45, 0), wood, M.Wood)
	end
	part(m, Vector3.new(w - 0.8, 0.2, 2.2), at(cf, 0, 0.8, 0), wood, M.WoodPlanks)
	deco(m, Vector3.new(w, 3, 0.15), at(cf, 0, 5, 1.2), Color3.fromRGB(150, 128, 96), M.Wood)
	local s = spots()
	table.insert(s.loot, at(cf, -w / 3, 3.2, -0.1))
	table.insert(s.loot, at(cf, 0, 3.2, -0.1))
	table.insert(s.loot, at(cf, w / 3, 3.2, -0.1))
	table.insert(s.big, at(cf, 0, 0.9, -0.1))
	return s
end

function B.shelfrack(p, cf, _rng, o)
	local w = o.w or 6
	local m = grp("ShelfRack", p)
	for _, x in { -(w / 2 - 0.15), w / 2 - 0.15 } do
		part(m, Vector3.new(0.3, 7, 2), at(cf, x, 3.5, 0), C.Steel, M.Metal)
	end
	for _, y in { 0.3, 2.6, 4.9 } do
		part(m, Vector3.new(w - 0.3, 0.2, 2), at(cf, 0, y, 0), C.Steel, M.DiamondPlate)
	end
	local s = spots()
	table.insert(s.loot, at(cf, -w / 4, 2.7, 0))
	table.insert(s.loot, at(cf, w / 4, 5.0, 0))
	table.insert(s.big, at(cf, 0, 0.4, 0))
	return s
end

function B.hutch(p, cf, rng, _o)
	local m = grp("Hutch", p)
	local wood = Parts.jitter(rng, C.DarkWood, 0.2)
	part(m, Vector3.new(5, 3, 2), at(cf, 0, 1.5, 0), wood, M.Wood)
	part(m, Vector3.new(5, 3.4, 1.1), at(cf, 0, 4.7, 0.45), wood, M.Wood)
	deco(m, Vector3.new(4.4, 2.8, 0.05), at(cf, 0, 4.7, -0.12), Color3.fromRGB(150, 168, 178), M.Glass, {
		Transparency = 0.4,
	})
	local s = spots()
	table.insert(s.loot, at(cf, -1.3, 3.0, -0.5))
	table.insert(s.loot, at(cf, 1.3, 3.0, -0.5))
	return s
end

function B.washer(p, cf, _rng, _o)
	local m = grp("Washer", p)
	for _, x in { -1.6, 1.6 } do
		part(m, Vector3.new(3, 3.2, 2.6), at(cf, x, 1.6, 0), C.Appliance, M.SmoothPlastic)
		deco(m, Vector3.new(1.6, 1.6, 0.05), at(cf, x, 1.7, -1.32), Color3.fromRGB(120, 130, 136), M.Glass)
	end
	local s = spots()
	table.insert(s.loot, at(cf, -1.6, 3.2, 0))
	return s
end

function B.rug(p, cf, rng, o)
	deco(
		p,
		Vector3.new(o.w or 7, 0.05, o.d or 5),
		at(cf, 0, 0.03, 0),
		Parts.jitter(rng, Parts.pick(rng, FABRICS), 0.2),
		M.Fabric,
		{ Name = "Rug" }
	)
	return spots()
end

-- Phase 2 pieces -----------------------------------------------------------------------------------

-- A floor safe (the house tags it "CareerSafe" with its HouseId; Career/Tools opens it). Its
-- PrimaryPart "Body" is the floor plate, with the shell round it; "Door" closes the front and
-- swings on its left edge (Attachment "Hinge" on that edge; attribute Hinge = the same CFrame in
-- world space). The dial is welded to the door so it swings with it. Attachment "Loot" in Body
-- marks the floor inside, where the premium loot goes.
function B.safe(p, cf, _rng, _o)
	local s = spots()
	local w, h, d = 3, 3.6, 2.6
	-- (the new look, Career/SafeLook, unless Shared.CareerLooks says the old one: then as before)
	local m = SafeLook.build(p, cf, Vector3.new(w, h, d), 0.4, "home") or Parts.fit("Safe", p, cf, Vector3.new(w, h, d))
	if m then
		local body = m:FindFirstChild("Body", true)
		local door = m:FindFirstChild("Door", true)
		if body and body:IsA("BasePart") and door and door:IsA("BasePart") then
			m.PrimaryPart = body
		else
			-- (A stocked model without the named parts can't open: build our own.)
			m:Destroy()
			m = nil
		end
	end
	if not m then
		local safe = Parts.model("Safe", p)
		local steel = C.Safe
		local body = part(safe, Vector3.new(w, 0.4, d), at(cf, 0, 0.2, 0), steel, M.Metal, { Name = "Body" })
		safe.PrimaryPart = body
		part(safe, Vector3.new(w, 0.4, d), at(cf, 0, h - 0.2, 0), steel, M.Metal, { Name = "Shell" })
		for _, x in { -(w / 2 - 0.175), w / 2 - 0.175 } do
			part(safe, Vector3.new(0.35, h - 0.8, d), at(cf, x, h / 2, 0), steel, M.Metal, { Name = "Shell" })
		end
		part(safe, Vector3.new(w - 0.7, h - 0.8, 0.35), at(cf, 0, h / 2, d / 2 - 0.175), steel, M.Metal, {
			Name = "Shell",
		})
		local door = part(safe, Vector3.new(w - 0.1, h - 0.1, 0.3), at(cf, 0, h / 2, -d / 2 - 0.15), steel, M.Metal, {
			Name = "Door",
		})
		local hinge = at(cf, -w / 2 + 0.05, h / 2, -d / 2 - 0.15)
		local a = Instance.new("Attachment")
		a.Name = "Hinge"
		a.CFrame = door.CFrame:ToObjectSpace(hinge)
		a.Parent = door
		door:SetAttribute("Hinge", hinge)
		local dial = part(
			safe,
			Vector3.new(0.14, 0.75, 0.75),
			door.CFrame * CFrame.new(0.45, 0.5, -0.2) * CFrame.Angles(0, math.rad(90), 0),
			C.Steel,
			M.Metal,
			{ Name = "Dial", Shape = Enum.PartType.Cylinder, Anchored = false, CanCollide = false, Massless = true }
		)
		Parts.weld(door, dial)
		local handle = part(
			safe,
			Vector3.new(0.18, 0.18, 1.1),
			door.CFrame * CFrame.new(0.45, -0.55, -0.22) * CFrame.Angles(0, math.rad(90), 0),
			C.Steel,
			M.Metal,
			{ Name = "Handle", Anchored = false, CanCollide = false, Massless = true }
		)
		Parts.weld(door, handle)
		local loot = Instance.new("Attachment")
		loot.Name = "Loot"
		loot.CFrame = body.CFrame:ToObjectSpace(at(cf, 0, 0.4, 0))
		loot.Parent = body
		m = safe
	end
	CollectionService:AddTag(m :: Model, "CareerSafe")
	s.safe = m
	return s
end

-- A tall party speaker (the house tags it "CareerSpeaker"; Career/Party plays the music from it
-- and breaks it). The tagged part is the cabinet, or an invisible hit box round a Creator Store
-- model when there is one, so shots and thrown things land on it either way.
function B.speaker(p, cf, _rng, _o)
	local s = spots()
	local size = Vector3.new(2.2, 4.4, 2)
	local box = part(p, size, at(cf, 0, size.Y / 2, 0), C.Black, M.SmoothPlastic, { Name = "Speaker" })
	if Parts.fit("PartySpeaker", box, cf, size) then
		box.Transparency = 1
	else
		for _, y in { 1.1, 3.05 } do
			deco(
				box,
				Vector3.new(0.08, 1.5, 1.5),
				at(cf, 0, y, -1.02) * CFrame.Angles(0, math.rad(90), 0),
				Color3.fromRGB(24, 24, 26),
				M.Fabric,
				{ Name = "Cone", Shape = Enum.PartType.Cylinder }
			)
		end
		deco(box, Vector3.new(0.12, 0.12, 0.05), at(cf, 0.8, 4.1, -1.02), Color3.fromRGB(90, 200, 120), M.Neon, {
			Name = "Led",
		})
	end
	CollectionService:AddTag(box, "CareerSpeaker")
	s.speaker = box
	return s
end

function B.djtable(p, cf, rng, _o)
	local s = spots()
	if Parts.fit("DJTable", p, cf, Vector3.new(5, 3.4, 2.6)) then
		table.insert(s.loot, at(cf, 1.6, 3.2, 0.3))
		return s
	end
	local m = grp("DJTable", p)
	local wood = Parts.jitter(rng, C.Black, 0.1)
	part(m, Vector3.new(5, 0.25, 2.4), at(cf, 0, 2.9, 0), wood, M.Wood)
	for _, x in { -2.3, 2.3 } do
		part(m, Vector3.new(0.3, 2.8, 2.2), at(cf, x, 1.4, 0), wood, M.Wood)
	end
	-- The decks and the mixer between them.
	for _, x in { -1.4, 1.4 } do
		deco(m, Vector3.new(1.7, 0.2, 1.5), at(cf, x, 3.12, 0), Color3.fromRGB(30, 30, 32), M.Metal)
		deco(
			m,
			Vector3.new(0.06, 1.2, 1.2),
			at(cf, x, 3.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(16, 16, 18),
			M.SmoothPlastic,
			{ Shape = Enum.PartType.Cylinder }
		)
	end
	deco(m, Vector3.new(0.9, 0.24, 1.3), at(cf, 0, 3.14, 0), Color3.fromRGB(44, 44, 48), M.Metal)
	table.insert(s.loot, at(cf, 0, 3.02, 0.8))
	return s
end

-- A stack of storage boxes (basements).
function B.boxes(p, cf, rng, _o)
	local m = grp("Boxes", p)
	local c = Parts.jitter(rng, C.Cardboard, 0.15)
	part(m, Vector3.new(3, 1.8, 2.4), at(cf, 0, 0.9, 0), c, M.SmoothPlastic, { Name = "Box" })
	part(
		m,
		Vector3.new(2.2, 1.4, 1.8),
		at(cf, rng:NextNumber(-0.3, 0.3), 2.5, 0) * CFrame.Angles(0, rng:NextNumber(-0.25, 0.25), 0),
		Parts.jitter(rng, C.Cardboard, 0.15),
		M.SmoothPlastic,
		{ Name = "Box" }
	)
	local s = spots()
	table.insert(s.loot, at(cf, 0, 3.2, 0))
	return s
end

-- A water heater (basements).
function B.heater(p, cf, _rng, _o)
	local m = grp("Heater", p)
	Parts.post(m, at(cf, 0, 0, 0).Position, 5, 2.2, Color3.fromRGB(196, 194, 186), M.Metal)
	Parts.post(m, at(cf, 0, 5, 0).Position, 1.2, 0.4, C.Steel, M.Metal)
	return spots()
end

function B.pooltable(p, cf, rng, _o)
	local m = grp("PoolTable", p)
	local wood = Parts.jitter(rng, C.DarkWood, 0.15)
	part(m, Vector3.new(8, 0.6, 4.4), at(cf, 0, 2.5, 0), wood, M.Wood)
	deco(m, Vector3.new(7.2, 0.05, 3.6), at(cf, 0, 2.82, 0), C.Felt, M.Fabric)
	part(m, Vector3.new(6.4, 2.2, 3), at(cf, 0, 1.1, 0), wood:Lerp(Color3.new(), 0.2), M.Wood)
	local s = spots()
	table.insert(s.loot, at(cf, -2.4, 2.85, 0))
	return s
end

-- A long table against the wall with drinks on it (the party).
function B.buffet(p, cf, rng, o)
	local w = o.w or 6
	local m = grp("Buffet", p)
	local wood = Parts.jitter(rng, C.PaleWood, 0.2)
	part(m, Vector3.new(w, 0.2, 2.2), at(cf, 0, 2.6, 0), wood, M.Wood)
	for _, x in { -(w / 2 - 0.3), w / 2 - 0.3 } do
		part(m, Vector3.new(0.3, 2.5, 2), at(cf, x, 1.25, 0), wood, M.Wood)
	end
	for i = 1, 3 do
		deco(
			m,
			Vector3.new(0.9, 0.45, 0.45),
			at(cf, -w / 2 + i * w / 4, 3.15, rng:NextNumber(-0.4, 0.4)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(170, 44, 40),
			M.SmoothPlastic,
			{ Shape = Enum.PartType.Cylinder, Name = "Cup" }
		)
	end
	local s = spots()
	table.insert(s.loot, at(cf, -w / 3, 2.72, 0.2))
	table.insert(s.loot, at(cf, w / 3, 2.72, 0.2))
	return s
end

Furniture.builders = B

-- Room layouts ----------------------------------------------------------------------------------------

-- What goes in each kind of room, in order. against = along a wall; low = may sit under a window;
-- center = in the middle of the room; w/d = footprint (x along the wall, z out from it); h = height.
type Item = { kind: string, w: number, d: number, h: number, low: boolean?, center: boolean?, opts: { [string]: any }? }

local function I(kind: string, w: number, d: number, h: number, extra: { [string]: any }?): Item
	local it: Item = { kind = kind, w = w, d = d, h = h }
	if extra then
		it.low = extra.low
		it.center = extra.center
		it.opts = extra.opts
	end
	return it
end

local LOW = { low = true }
local CENTER = { center = true }

local LAYOUTS: { [string]: { Item } } = {
	living = {
		I("sofa", 7, 3.2, 3.3, LOW),
		I("tvstand", 5.2, 1.9, 2.2, LOW),
		I("bookshelf", 4, 1.5, 7),
		I("armchair", 3.2, 3.3, 3.3, LOW),
		I("endtable", 1.9, 1.9, 2.2, LOW),
		I("floorlamp", 1.4, 1.4, 6),
		I("rug", 7, 5, 0.1, CENTER),
		I("coffeetable", 4.6, 2.4, 1.6, CENTER),
	},
	kitchen = {
		I("counter", 10, 2.5, 3.2, { low = true, opts = { w = 10 } }),
		I("fridge", 3, 2.9, 6.8),
		I("stove", 3, 2.4, 3.2, LOW),
		I("counter", 6, 2.5, 3.2, { low = true, opts = { w = 6 } }),
		I("diningtable", 6.4, 7.8, 2.6, { center = true, opts = { w = 6, d = 3.6, chairs = 4 } }),
	},
	great = {
		I("counter", 8, 2.5, 3.2, { low = true, opts = { w = 8 } }),
		I("fridge", 3, 2.9, 6.8),
		I("stove", 3, 2.4, 3.2, LOW),
		I("sofa", 7, 3.2, 3.3, LOW),
		I("tvstand", 5.2, 1.9, 2.2, LOW),
		I("armchair", 3.2, 3.3, 3.3, LOW),
		I("bookshelf", 4, 1.5, 7),
		I("rug", 6, 4.5, 0.1, CENTER),
		I("coffeetable", 4.6, 2.4, 1.6, CENTER),
		I("diningtable", 4.8, 5.6, 2.6, { center = true, opts = { w = 4.4, d = 3, chairs = 2 } }),
	},
	bedroom = {
		I("bed", 5, 7, 2.4, { low = true, opts = { w = 5 } }),
		I("nightstand", 1.8, 1.7, 2.2, LOW),
		I("dresser", 5, 1.9, 3.4, LOW),
		I("wardrobe", 4, 2.1, 7),
		I("nightstand", 1.8, 1.7, 2.2, LOW),
		I("rug", 5, 4, 0.1, CENTER),
	},
	kidroom = {
		I("bed", 3.4, 7, 2.4, { low = true, opts = { w = 3.4 } }),
		I("desk", 4.6, 3.8, 2.7, LOW),
		I("bookshelf", 4, 1.5, 7),
		I("dresser", 4, 1.9, 3.4, { low = true, opts = { w = 4 } }),
		I("rug", 4.5, 3.5, 0.1, CENTER),
	},
	office = {
		I("desk", 4.6, 3.8, 2.7, LOW),
		I("bookshelf", 4, 1.5, 7),
		I("bookshelf", 4, 1.5, 7),
		I("armchair", 3.2, 3.3, 3.3, LOW),
		I("endtable", 1.9, 1.9, 2.2, LOW),
		I("rug", 5, 4, 0.1, CENTER),
	},
	bath = {
		I("tub", 6, 2.9, 2.1, LOW),
		I("toilet", 1.8, 2.7, 2.7, LOW),
		I("vanity", 3, 1.9, 2.9, LOW),
	},
	hall = {
		I("endtable", 1.9, 1.9, 2.2, LOW),
		I("bookshelf", 4, 1.5, 7),
	},
	landing = {
		I("bookshelf", 4, 1.5, 7),
		I("endtable", 1.9, 1.9, 2.2, LOW),
	},
	dining = {
		I("hutch", 5, 2.1, 6.5),
		I("dresser", 5, 1.9, 3.4, LOW),
		I("washer", 6.2, 2.7, 3.2, LOW),
		I("diningtable", 6.4, 7.8, 2.6, { center = true, opts = { w = 6, d = 3.6, chairs = 4 } }),
	},
	garage = {
		I("workbench", 8, 2.7, 3.3, { low = true, opts = { w = 8 } }),
		I("shelfrack", 6, 2.1, 7),
		I("shelfrack", 5, 2.1, 7, { opts = { w = 5 } }),
	},
	-- Phase 2 rooms.
	storage = { -- a basement's unfinished half
		I("shelfrack", 6, 2.1, 7),
		I("heater", 2.4, 2.4, 6.2),
		I("washer", 6.2, 2.7, 3.2, LOW),
		I("shelfrack", 5, 2.1, 7, { opts = { w = 5 } }),
		I("boxes", 3.2, 2.6, 3.4, LOW),
		I("workbench", 8, 2.7, 3.3, { low = true, opts = { w = 8 } }),
		I("boxes", 3.2, 2.6, 3.4, LOW),
	},
	rec = { -- a finished basement: the old sofa, the old TV, a pool table
		I("sofa", 7, 3.2, 3.3, LOW),
		I("tvstand", 5.2, 1.9, 2.2, LOW),
		I("armchair", 3.2, 3.3, 3.3, LOW),
		I("shelfrack", 6, 2.1, 7),
		I("boxes", 3.2, 2.6, 3.4, LOW),
		I("rug", 7, 5, 0.1, CENTER),
		I("pooltable", 8.4, 4.8, 2.9, CENTER),
	},
	den = { -- an upstairs sitting room
		I("armchair", 3.2, 3.3, 3.3, LOW),
		I("bookshelf", 4, 1.5, 7),
		I("armchair", 3.2, 3.3, 3.3, LOW),
		I("endtable", 1.9, 1.9, 2.2, LOW),
		I("bookshelf", 4, 1.5, 7),
		I("rug", 6, 4.5, 0.1, CENTER),
		I("coffeetable", 4.6, 2.4, 1.6, CENTER),
	},
	foyer = {
		I("hutch", 5, 2.1, 6.5),
		I("endtable", 1.9, 1.9, 2.2, LOW),
		I("endtable", 1.9, 1.9, 2.2, LOW),
		I("rug", 6, 8, 0.1, CENTER),
	},
	partyroom = { -- the party's great room: furniture round the walls, the middle kept clear
		I("speaker", 2.4, 2.2, 4.4),
		I("djtable", 5, 2.6, 3.2, LOW),
		I("speaker", 2.4, 2.2, 4.4),
		I("sofa", 7, 3.2, 3.3, LOW),
		I("buffet", 6, 2.4, 3.3, { low = true, opts = { w = 6 } }),
		I("sofa", 7, 3.2, 3.3, LOW),
		I("armchair", 3.2, 3.3, 3.3, LOW),
		I("endtable", 1.9, 1.9, 2.2, LOW),
		I("bookshelf", 4, 1.5, 7),
		I("armchair", 3.2, 3.3, 3.3, LOW),
		I("endtable", 1.9, 1.9, 2.2, LOW),
	},
}

-- Extra pieces a house can ask a room for (`room.add`), placed before the room's own.
local EXTRA: { [string]: Item } = {
	safe = I("safe", 3.2, 3, 3.8),
}

-- Furnishing --------------------------------------------------------------------------------------------

export type Rect = { x0: number, x1: number, z0: number, z1: number }
export type Opening = {
	axis: string, -- "z": the wall runs along X at z = c · "x": along Z at x = c
	c: number,
	a0: number, -- along-wall range of the opening
	a1: number,
	kind: string, -- "door" | "arch" | "window" | "small"
	bottom: number,
}
export type Room = {
	name: string,
	kind: string,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	y: number, -- floor height (frame-local)
	floor: number,
	add: { string }?, -- extra pieces (EXTRA: "safe")
}

local INNER = 0.42 -- half a wall: the room's usable floor starts this far in from the wall line

local function overlaps(a: Rect, b: Rect, m: number): boolean
	return a.x0 < b.x1 + m and a.x1 > b.x0 - m and a.z0 < b.z1 + m and a.z1 > b.z0 - m
end

local function free(r: Rect, taken: { Rect }, m: number): boolean
	for _, t in taken do
		if overlaps(r, t, m) then
			return false
		end
	end
	return true
end

-- Floor kept clear in front of every doorway (both rooms), and the swing of a hinged door.
local function clearances(room: Room, openings: { Opening }): { Rect }
	local out = {}
	for _, o in openings do
		if o.kind == "door" or o.kind == "arch" then
			local depth = if o.kind == "door" then 4.9 else 3.2
			if o.axis == "z" and o.a1 > room.x0 and o.a0 < room.x1 then
				if math.abs(o.c - room.z0) < 0.6 then
					table.insert(out, { x0 = o.a0 - 0.5, x1 = o.a1 + 0.5, z0 = room.z0, z1 = room.z0 + depth })
				elseif math.abs(o.c - room.z1) < 0.6 then
					table.insert(out, { x0 = o.a0 - 0.5, x1 = o.a1 + 0.5, z0 = room.z1 - depth, z1 = room.z1 })
				end
			elseif o.axis == "x" and o.a1 > room.z0 and o.a0 < room.z1 then
				if math.abs(o.c - room.x0) < 0.6 then
					table.insert(out, { x0 = room.x0, x1 = room.x0 + depth, z0 = o.a0 - 0.5, z1 = o.a1 + 0.5 })
				elseif math.abs(o.c - room.x1) < 0.6 then
					table.insert(out, { x0 = room.x1 - depth, x1 = room.x1, z0 = o.a0 - 0.5, z1 = o.a1 + 0.5 })
				end
			end
		end
	end
	return out
end

-- Windows on one side of the room: { a0, a1 } along that side.
local function windowsOn(room: Room, openings: { Opening }, side: string): { { number } }
	local out = {}
	for _, o in openings do
		if o.kind == "window" or o.kind == "small" then
			local on = false
			if side == "N" then
				on = o.axis == "z" and math.abs(o.c - room.z0) < 0.6
			elseif side == "S" then
				on = o.axis == "z" and math.abs(o.c - room.z1) < 0.6
			elseif side == "W" then
				on = o.axis == "x" and math.abs(o.c - room.x0) < 0.6
			else
				on = o.axis == "x" and math.abs(o.c - room.x1) < 0.6
			end
			if on then
				table.insert(out, { o.a0, o.a1, o.bottom })
			end
		end
	end
	return out
end

local SIDE_YAW = { S = 0, N = math.pi, W = -math.pi / 2, E = math.pi / 2 }

-- Where an item of footprint w × d stands against `side` at `pos` along it: centre (x, z),
-- its rect and the yaw that turns its front into the room.
local function placeOn(room: Room, side: string, pos: number, w: number, d: number): (number, number, Rect)
	if side == "S" then
		local z = room.z1 - INNER - d / 2
		return pos, z, { x0 = pos - w / 2, x1 = pos + w / 2, z0 = z - d / 2, z1 = z + d / 2 }
	elseif side == "N" then
		local z = room.z0 + INNER + d / 2
		return pos, z, { x0 = pos - w / 2, x1 = pos + w / 2, z0 = z - d / 2, z1 = z + d / 2 }
	elseif side == "W" then
		local x = room.x0 + INNER + d / 2
		return x, pos, { x0 = x - d / 2, x1 = x + d / 2, z0 = pos - w / 2, z1 = pos + w / 2 }
	end
	local x = room.x1 - INNER - d / 2
	return x, pos, { x0 = x - d / 2, x1 = x + d / 2, z0 = pos - w / 2, z1 = pos + w / 2 }
end

local function shuffle<T>(list: { T }, rng: Random): { T }
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

export type Furnished = {
	loot: { CFrame },
	big: { CFrame },
	people: { CFrame },
	taken: { Rect },
	corners: { Vector3 }, -- hiding corners (world, on the floor)
	safes: { Model },
	speakers: { BasePart },
}

-- Lays out `room` (frame-local) with its kind's pieces. `blocked` = rects already in use (stairs).
function Furniture.furnish(
	parent: Instance,
	frame: CFrame,
	room: Room,
	openings: { Opening },
	blocked: { Rect }?,
	rng: Random
): Furnished
	local result: Furnished = { loot = {}, big = {}, people = {}, taken = {}, corners = {}, safes = {}, speakers = {} }
	local items = LAYOUTS[room.kind]
	if not items then
		return result
	end
	if room.add then
		local list = {}
		for _, name in room.add do
			if EXTRA[name] then
				table.insert(list, EXTRA[name])
			end
		end
		for _, it in items do
			table.insert(list, it)
		end
		items = list
	end
	local taken: { Rect } = {}
	for _, r in blocked or {} do
		table.insert(taken, r)
	end
	local keepClear = clearances(room, openings)
	local inner: Rect = { x0 = room.x0 + INNER, x1 = room.x1 - INNER, z0 = room.z0 + INNER, z1 = room.z1 - INNER }
	local function inside(r: Rect): boolean
		return r.x0 >= inner.x0 - 0.01
			and r.x1 <= inner.x1 + 0.01
			and r.z0 >= inner.z0 - 0.01
			and r.z1 <= inner.z1 + 0.01
	end
	local function ok(r: Rect, margin: number): boolean
		return inside(r) and free(r, taken, margin) and free(r, keepClear, 0)
	end
	local function addSpots(s: Spots)
		for _, cf in s.loot do
			table.insert(result.loot, cf)
		end
		for _, cf in s.big do
			table.insert(result.big, cf)
		end
		if s.safe then
			table.insert(result.safes, s.safe)
		end
		if s.speaker then
			table.insert(result.speakers, s.speaker)
		end
	end
	local function toWorld(x: number, z: number, yaw: number): CFrame
		return frame * CFrame.new(x, room.y, z) * CFrame.Angles(0, yaw, 0)
	end
	local sofaAt: { x: number, z: number, yaw: number }? = nil

	for _, it in items do
		local build = B[it.kind]
		if it.center then
			-- Near the sofa for the coffee table; otherwise the middle, then nearby.
			local cx, cz = (room.x0 + room.x1) / 2, (room.z0 + room.z1) / 2
			if it.kind == "coffeetable" and sofaAt then
				local s = sofaAt :: { x: number, z: number, yaw: number }
				local fx, fz = -math.sin(s.yaw), -math.cos(s.yaw)
				cx, cz = s.x + fx * 3.8, s.z + fz * 3.8
			end
			local yaw = if (room.x1 - room.x0) >= (room.z1 - room.z0) then 0 else math.pi / 2
			local w, d = it.w, it.d
			if yaw ~= 0 then
				w, d = d, w
			end
			local placed = false
			for _, off in
				{ { 0, 0 }, { 1.5, 0 }, { -1.5, 0 }, { 0, 1.5 }, { 0, -1.5 }, { 3, 0 }, { -3, 0 }, { 0, 3 }, { 0, -3 } }
			do
				local x, z = cx + off[1], cz + off[2]
				local r: Rect = { x0 = x - w / 2, x1 = x + w / 2, z0 = z - d / 2, z1 = z + d / 2 }
				if it.kind == "rug" then
					if inside(r) then
						build(parent, toWorld(x, z, yaw), rng, it.opts or {})
						placed = true
						break
					end
				elseif ok(r, 0.6) then
					addSpots(build(parent, toWorld(x, z, yaw), rng, it.opts or {}))
					table.insert(taken, r)
					placed = true
					break
				end
			end
			if not placed and it.kind == "diningtable" then
				-- A small table for two if the big one doesn't fit.
				local x, z = cx, cz
				local r: Rect = { x0 = x - 2.3, x1 = x + 2.3, z0 = z - 2.8, z1 = z + 2.8 }
				if ok(r, 0.5) then
					addSpots(build(parent, toWorld(x, z, 0), rng, { w = 4, d = 2.8, chairs = 2 }))
					table.insert(taken, r)
				end
			end
		else
			local sides = shuffle({ "N", "S", "W", "E" }, rng)
			local done = false
			for _, side in sides do
				local lo, hi
				if side == "N" or side == "S" then
					lo, hi = inner.x0, inner.x1
				else
					lo, hi = inner.z0, inner.z1
				end
				local span = hi - lo - it.w - 0.6
				if span >= 0 then
					local wins = windowsOn(room, openings, side)
					local steps = math.floor(span / 0.5)
					local start = rng:NextInteger(0, steps)
					for k = 0, steps do
						local pos = lo + 0.3 + it.w / 2 + ((start + k) % (steps + 1)) * 0.5
						local x, z, r = placeOn(room, side, pos, it.w, it.d)
						local blocksWindow = false
						if not it.low or it.h > 3.5 then
							for _, wnd in wins do
								if
									pos + it.w / 2 > wnd[1] - 0.2
									and pos - it.w / 2 < wnd[2] + 0.2
									and it.h > wnd[3] - 0.1
								then
									blocksWindow = true
									break
								end
							end
						end
						if not blocksWindow and ok(r, 0.3) then
							local yaw = SIDE_YAW[side]
							addSpots(build(parent, toWorld(x, z, yaw), rng, it.opts or {}))
							table.insert(taken, r)
							if it.kind == "sofa" then
								sofaAt = { x = x, z = z, yaw = yaw }
							end
							done = true
							break
						end
					end
				end
				if done then
					break
				end
			end
		end
	end

	-- Bare floor along the walls for big things (a guitar case, a box), and where people stand.
	local floorSpots: { Vector3 } = {}
	local standSpots: { Vector3 } = {}
	local x = inner.x0 + 1.2
	while x <= inner.x1 - 1.2 do
		local z = inner.z0 + 1.2
		while z <= inner.z1 - 1.2 do
			local r: Rect = { x0 = x - 1.1, x1 = x + 1.1, z0 = z - 1.1, z1 = z + 1.1 }
			if free(r, taken, 0.2) and free(r, keepClear, 0) then
				local nearWall = x < inner.x0 + 2 or x > inner.x1 - 2 or z < inner.z0 + 2 or z > inner.z1 - 2
				if nearWall then
					table.insert(floorSpots, Vector3.new(x, 0, z))
				else
					table.insert(standSpots, Vector3.new(x, 0, z))
				end
			end
			z += 1.5
		end
		x += 1.5
	end
	shuffle(floorSpots, rng)
	shuffle(standSpots, rng)
	local cx, cz = (room.x0 + room.x1) / 2, (room.z0 + room.z1) / 2
	for i = 1, math.min(#floorSpots, 2) do
		local p = floorSpots[i]
		table.insert(result.big, toWorld(p.X, p.Z, math.atan2(-(cx - p.X), -(cz - p.Z))))
	end
	local people: { Vector3 } = {}
	for _, p in standSpots do
		local spaced = true
		for _, q in people do
			if (p - q).Magnitude < 4 then
				spaced = false
				break
			end
		end
		if spaced then
			table.insert(people, p)
			if #people >= 2 then
				break
			end
		end
	end
	if #people == 0 and floorSpots[3] then
		table.insert(people, floorSpots[3])
	end
	for _, p in people do
		-- Facing the middle of the room (or any way, at the middle itself).
		local yaw = rng:NextNumber() * math.pi * 2
		local dx, dz = cx - p.X, cz - p.Z
		if dx * dx + dz * dz > 1 then
			yaw = math.atan2(-dx, -dz)
		end
		table.insert(result.people, toWorld(p.X, p.Z, yaw))
	end
	-- Hiding corners: each of the room's four, nudged along its walls until it's clear of the
	-- furniture and the doorways (a resident crouches there, back to the walls).
	for _, c in
		{
			{ inner.x0, inner.z0, 1, 1 },
			{ inner.x1, inner.z0, -1, 1 },
			{ inner.x0, inner.z1, 1, -1 },
			{ inner.x1, inner.z1, -1, -1 },
		}
	do
		for _, off in { { 1, 1 }, { 2.6, 1 }, { 1, 2.6 }, { 4.2, 1 }, { 1, 4.2 } } do
			local px, pz = c[1] + c[3] * off[1], c[2] + c[4] * off[2]
			local r: Rect = { x0 = px - 0.9, x1 = px + 0.9, z0 = pz - 0.9, z1 = pz + 0.9 }
			if inside(r) and free(r, taken, 0) and free(r, keepClear, 0) then
				table.insert(result.corners, toWorld(px, pz, 0).Position)
				break
			end
		end
	end
	result.taken = taken
	return result
end

return Furniture
