-- ModuleScript → Server.Nights.Career.Neighborhood.PropLooks
-- The new looks of the furniture and fittings in the houses (2026-12-17). The owner: "in the
-- basements and other parts of the house, the assets need to be more refined, like i dont like
-- generic shapes, that looks bad, update them all to be better, or make custom better ones with
-- blender or something". The bar is the loot's (docs/LOOT-MODELS.md): a silhouette no box has,
-- and the small true details a hand would find on the real thing.
--
-- THE SWITCH is Shared.CareerLooks' NEW_HOUSE_PROPS (false: nothing here builds anything, and
-- every piece is the build it was); a kind in its OLD_PROPS keeps its old build on its own.
--
-- A look takes the place of the furniture builder of the same name (Neighborhood/Furniture's B,
-- after FurnitureDetail's have taken theirs: `install`), and is handed the builder it replaces.
-- Two ways:
--   • a generated mesh, a template in ServerStorage.CreatorStore.Props (assets/props/prompts.json,
--     made with tools/studio/loot_gen.py --set props, as the loot's are). One MeshPart, fitted
--     to the box the old build filled; how high it stands where loot is set down was measured on
--     the mesh and is kept on the template (Top1, Top2...), so loot rests on it, not in it.
--     Without its template a look hands the job back to the old builder: a place whose store
--     wasn't stocked is just furnished as it was.
--   • a finer build from parts, where a mesh would be wrong: what's made to a length (a rack, a
--     kitchen counter's worktop), what loot stands inside (a bookcase), what hangs on a wall.
-- The rules every look keeps:
--   • the footprint and the height of the old build (rooms are laid out by them);
--   • the same loot spots, in the same order (a spot is as high as the new top there);
--   • THE SAME DRAWS from the room's dice, in the same order, before anything else: a room's
--     pieces share one stream, so one draw more or less would move every later piece of the room
--     (and its loot). A look that wants dice of its own takes Parts.own(cf);
--   • one Model a piece, its PrimaryPart the mesh (or the body), nothing invisible in it and no
--     tag on it: Career/Demolish takes a furniture Model as one rigid piece, leaves an invisible
--     part where it stood and never moves a tagged one. What hangs on the wall over a piece is its
--     own Model, as in FurnitureDetail;
--   • nothing here is loot, and nothing here is named "Inside".
-- A mesh is textured, so Map/Albedo and a part's Color leave it alone: where the old build drew a
-- colour (an armchair's fabric), the look tints the mesh through its SurfaceAppearance when the
-- template has one (`tint`), and is the template's own colour when it has none.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.CareerLooks)
local Parts = require(script.Parent.Parts)

local M = Parts.M
local C = Parts.C
local part, deco = Parts.part, Parts.deco

type Spots = { loot: { CFrame }, big: { CFrame }, safe: Model?, speaker: BasePart? }
type Builder = (parent: Instance, cf: CFrame, rng: Random, o: { [string]: any }) -> Spots
type Look = (old: Builder, parent: Instance, cf: CFrame, rng: Random, o: { [string]: any }) -> Spots

local PropLooks = {}

-- (Furniture's and FurnitureDetail's lists: the draws are theirs, and a tint is the colour drawn)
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
local CHROME = Color3.fromRGB(214, 218, 222)
local STEEL = Color3.fromRGB(150, 152, 154)
local DRAIN = Color3.fromRGB(74, 76, 80)
local WHITE = Color3.new(1, 1, 1)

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
	return c:Lerp(WHITE, k)
end

-- Parts of a build, as FurnitureDetail's: `solid` collides and casts a shadow, `slim` collides and
-- casts none, `trim` is a detail (Parts.deco). Centre (x, y, z) in the piece's frame.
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
-- "z": a detail (Parts.deco).
local function rod(
	m: Instance,
	cf: CFrame,
	d: number,
	len: number,
	axis: string,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	local turn = if axis == "y"
		then CFrame.Angles(0, 0, math.rad(90))
		elseif axis == "z" then CFrame.Angles(0, math.rad(90), 0)
		else CFrame.identity
	local p = deco(m, Vector3.new(len, d, d), cf * turn, color, material, { Name = name })
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A wedge that's a detail: `len` along the piece's x (its high end at +x if `rise` > 0, else at
-- -x), `tall` high at that end, `thick` through (the piece's z).
local function ramp(
	m: Instance,
	cf: CFrame,
	len: number,
	tall: number,
	thick: number,
	rise: number,
	color: Color3,
	material: Enum.Material,
	name: string
): WedgePart
	return Parts.wedge(
		m,
		Vector3.new(thick, tall, len),
		cf * CFrame.Angles(0, math.rad(if rise > 0 then 90 else -90), 0),
		color,
		material,
		{ Name = name, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	)
end

-- The templates --------------------------------------------------------------------------------------------

local function templateOf(id: string): (Model?, MeshPart?)
	local t = Parts.template("Props/" .. id)
	if t and t:IsA("Model") then
		local mesh = t:FindFirstChildWhichIsA("MeshPart", true)
		if mesh then
			return t, mesh
		end
	end
	return nil, nil
end

local function has(...: string): boolean
	for _, id in { ... } do
		if not templateOf(id) then
			return false
		end
	end
	return true
end
PropLooks.has = has

-- (The generator's tool leaves its own tag on what it makes, and a tag Demolish doesn't know
-- stops a piece ever moving: a clone carries none.)
local function untag(x: Instance)
	for _, tag in CollectionService:GetTags(x) do
		CollectionService:RemoveTag(x, tag)
	end
end

-- The mesh stretched `kx` times across, `kz` times deep and `ky` times high, about the piece's
-- base centre. (Called on a clone still where its template stands: on the origin, the piece's
-- frame the world's. The mesh's own axes may be turned in it, so each is matched to the side it
-- lies along.)
local function stretch(mesh: MeshPart, kx: number, kz: number, ky: number?)
	local r = mesh.CFrame
	local up = ky or 1
	local function k(axis: Vector3): number
		local ax, ay, az = math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)
		if ax >= ay and ax >= az then
			return kx
		elseif az >= ay then
			return kz
		end
		return up
	end
	mesh.Size = Vector3.new(mesh.Size.X * k(r.XVector), mesh.Size.Y * k(r.YVector), mesh.Size.Z * k(r.ZVector))
	mesh.CFrame = r.Rotation + Vector3.new(r.Position.X * kx, r.Position.Y * up, r.Position.Z * kz)
end

-- The template `id` stood in `p` as the Model `name`, its base centre on `cf`, its front -Z:
-- anchored, stripped of whatever could run, of its tags and of the generator's notes (its
-- triangle count and its tops stay). `kx`, `kz`, `ky`: stretched that many times across, deep
-- and high (a bench made to a length, a cabinet to a height). Nil without the template.
local function stand(id: string, name: string, p: Instance, cf: CFrame, kx: number?, kz: number?, ky: number?): Model?
	local tpl = templateOf(id)
	if not tpl then
		return nil
	end
	local m = tpl:Clone()
	m.Name = name
	Parts.strip(m)
	untag(m)
	for k in m:GetAttributes() do
		if k ~= "Triangles" and not string.match(k, "^Top%d+$") then
			m:SetAttribute(k, nil)
		end
	end
	local mesh: MeshPart? = nil
	for _, d in m:GetDescendants() do
		untag(d)
		if d:IsA("MeshPart") and not mesh then
			mesh = d
		end
	end
	if not mesh then
		m:Destroy()
		return nil
	end
	if (kx and kx ~= 1) or (kz and kz ~= 1) or (ky and ky ~= 1) then
		stretch(mesh, kx or 1, kz or 1, ky)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CFrame = cf * d.CFrame -- (a template stands on the origin: its parts' places are the piece's own)
		end
	end
	mesh.PivotOffset = mesh.CFrame:ToObjectSpace(cf) -- (the piece's pivot stays its base centre)
	m.PrimaryPart = mesh
	m:SetAttribute("PropLook", id)
	m.Parent = p
	return m
end

-- A template's mesh set into the Model `m` as one of its parts (clutter on a shelf, a row of
-- books, a unit of a counter: it goes where the piece goes), its base centre on `cf`. `k`:
-- stretched that many times across (X), high (Y) and deep (Z). `body`: it collides and casts a
-- shadow (a cabinet); otherwise a detail, as Parts.deco's.
local function item(id: string, m: Model, cf: CFrame, k: Vector3?, body: boolean?): MeshPart?
	local tpl, from = templateOf(id)
	if not tpl or not from then
		return nil
	end
	local mesh = from:Clone()
	Parts.strip(mesh)
	untag(mesh)
	mesh.Name = id
	if k then
		stretch(mesh, k.X, k.Z, k.Y)
	end
	mesh.Anchored = true
	if not body then
		mesh.CanCollide = false
		mesh.CanQuery = false
		mesh.CanTouch = false
		mesh.CastShadow = false
	end
	mesh.CFrame = cf * mesh.CFrame
	mesh.Parent = m
	local n = tpl:GetAttribute("Triangles")
	if typeof(n) == "number" then
		local was = m:GetAttribute("Triangles")
		m:SetAttribute("Triangles", (if typeof(was) == "number" then was else 0) + n)
	end
	return mesh
end

-- How high the piece stands at its `i`th loot spot (the template's measured TopN), else `default`.
local function top(m: Model, i: number, default: number): number
	local v = m:GetAttribute("Top" .. i)
	return if typeof(v) == "number" then v else default
end

-- The mesh's colours multiplied by `c` (a fabric, a wood's shade): through its SurfaceAppearance,
-- when the template was given one; nothing without.
local function tint(x: Instance?, c: Color3)
	if not x then
		return
	end
	local sa = x:FindFirstChildWhichIsA("SurfaceAppearance", true)
	if sa then
		sa.Color = c
	end
end

-- The tint that turns a mesh's pale cloth into the fabric `c`: the colour lifted to full
-- brightness (a tint only ever darkens), then drawn part of the way back down to itself.
local function cloth(c: Color3): Color3
	local k = 1 / math.max(c.R, c.G, c.B, 0.01)
	return Color3.new(c.R * k, c.G * k, c.B * k):Lerp(c, 0.35)
end

-- The tint for a piece of wood whose old build drew `c` round `base` (Parts.jitter): the same
-- lighter or darker, no brighter than the mesh's own.
local function shade(c: Color3, base: Color3): Color3
	local k = math.clamp((c.R + c.G + c.B) / math.max(base.R + base.G + base.B, 0.01), 0.7, 1.3)
	local v = math.clamp(0.86 + (k - 1) * 1.4, 0.6, 1)
	return Color3.new(v, v, v)
end

local NEW: { [string]: Look } = {}

-- The basement, the garage, the laundry ----------------------------------------------------------------------

-- A gas water heater: the tank on its feet, the flue and the two pipes out of its top, the gas
-- valve and its dial low on the front.
function NEW.heater(old, p, cf, rng, o)
	if not stand("WaterHeater", "Heater", p, cf) then
		return old(p, cf, rng, o)
	end
	return spots()
end

-- A washer (a porthole door) and a dryer (a console along its back), each its own piece.
function NEW.washer(old, p, cf, rng, o)
	if not has("Washer", "Dryer") then
		return old(p, cf, rng, o)
	end
	local w = stand("Washer", "Washer", p, at(cf, -1.6, 0, 0)) :: Model
	stand("Dryer", "Dryer", p, at(cf, 1.6, 0, 0))
	local s = spots()
	table.insert(s.loot, at(cf, -1.6, top(w, 1, 3.2), 0))
	return s
end

-- Two taped cardboard boxes, the smaller askew on the bigger. (The old build's four draws: its
-- two colours, the top box's shift and its turn. The shift now says which way round the stack is.)
function NEW.boxes(old, p, cf, rng, o)
	if not has("Boxes") then
		return old(p, cf, rng, o)
	end
	Parts.jitter(rng, C.Cardboard, 0.15)
	local dx = rng:NextNumber(-0.3, 0.3)
	rng:NextNumber(-0.25, 0.25)
	Parts.jitter(rng, C.Cardboard, 0.15)
	local m = stand("Boxes", "Boxes", p, if dx < 0 then cf * CFrame.Angles(0, math.pi, 0) else cf) :: Model
	local s = spots()
	table.insert(s.loot, at(cf, 0, top(m, 1, 3.2), 0))
	return s
end

-- Boltless garage shelving: four angle-iron posts on plastic feet, a board deck in a steel frame
-- at each level (the three the old rack had, where the loot goes, and one across the top), a
-- cross brace on the back, and on the shelves what a basement keeps: paint cans, a bucket and a
-- rag, a storage tote. Loot spots as they were; the clutter stands clear of them.
function NEW.shelfrack(_old, p, cf, _rng, o)
	local w = o.w or 6
	local m = Parts.model("ShelfRack", p)
	m:SetAttribute("PropLook", "build")
	local steel = Color3.fromRGB(70, 76, 84)
	local board = Color3.fromRGB(184, 160, 122)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			slim(m, cf, sx * (w / 2 - 0.11), 3.5, sz * 0.98, 0.22, 7, 0.04, steel, M.Metal, "Post")
			trim(m, cf, sx * (w / 2 - 0.02), 3.5, sz * 0.89, 0.04, 7, 0.22, steel, M.Metal, "Post")
			trim(m, cf, sx * (w / 2 - 0.11), 0.03, sz * 0.89, 0.27, 0.06, 0.27, C.Black, SMOOTH, "Foot")
		end
	end
	for i, y in { 0.4, 2.7, 5.0, 6.98 } do
		local deck = solid(m, cf, 0, y - 0.05, 0, w - 0.3, 0.1, 1.84, board, M.Wood, "Deck")
		deck.CastShadow = i < 4
		if i == 2 then
			m.PrimaryPart = deck
		end
		for _, z in { -0.935, 0.935 } do
			slim(m, cf, 0, y - 0.13, z, w - 0.1, 0.26, 0.05, steel, M.Metal, "Beam")
		end
		for _, x in { -(w / 2 - 0.07), w / 2 - 0.07 } do
			trim(m, cf, x, y - 0.13, 0, 0.05, 0.26, 1.82, steel, M.Metal, "Beam")
		end
	end
	for _, s in { -1, 1 } do
		local a = at(cf, -s * (w / 2 - 0.25), 2.8, 1.0).Position
		local b = at(cf, s * (w / 2 - 0.25), 4.8, 1.0).Position
		local brace = Parts.beam(m, a, b, 0.03, 0.12, steel, M.Metal, { Name = "Brace" })
		brace.CanCollide = false
		brace.CanQuery = false
		brace.CanTouch = false
		brace.CastShadow = false
	end
	-- (the loot's places: the middle shelf's left, the upper shelf's right, the bottom's middle)
	local r = Parts.own(cf)
	local side = if r:NextInteger(1, 2) == 1 then 1 else -1
	item(
		"PaintCans",
		m,
		at(cf, w / 4 + r:NextNumber(-0.2, 0.3), 2.7, 0.15) * CFrame.Angles(0, r:NextNumber(-0.4, 0.4), 0)
	)
	item("Bucket", m, at(cf, -w / 4 + r:NextNumber(-0.3, 0.2), 5.0, 0.1) * CFrame.Angles(0, r:NextNumber(-1, 1), 0))
	item("StorageTote", m, at(cf, side * (w / 2 - 1.15), 0.4, 0.05))
	local s = spots()
	table.insert(s.loot, at(cf, -w / 4, 2.7, 0))
	table.insert(s.loot, at(cf, w / 4, 5.0, 0))
	table.insert(s.big, at(cf, 0, 0.4, 0))
	return s
end

-- The pegboard on the wall over a workbench (its own piece: it stays up when the bench goes): a
-- framed board hung with a spirit level, a hand saw, a claw hammer, screwdrivers in a rail, two
-- spanners, a try square, a coil of cord on its hook and a roll of tape. `w` wide, as the bench.
local function pegboard(p: Instance, cf: CFrame, w: number)
	local b = Parts.model("Pegboard", p)
	b:SetAttribute("PropLook", "build")
	local k = w / 8
	local wood = Color3.fromRGB(150, 128, 96)
	local frame = dark(wood, 0.35)
	local z = 1.085 -- (what hangs on the board, just proud of its face)
	b.PrimaryPart = trim(b, cf, 0, 5, 1.2, w, 3, 0.15, wood, M.Wood, "Board")
	for _, y in { 3.56, 6.44 } do
		trim(b, cf, 0, y, 1.1, w, 0.12, 0.06, frame, M.Wood, "Frame")
	end
	for _, x in { -(w / 2 - 0.06), w / 2 - 0.06 } do
		trim(b, cf, x, 5, 1.1, 0.12, 2.76, 0.06, frame, M.Wood, "Frame")
	end
	-- a spirit level: its body, the three vials, the end caps
	local lx = -2 * k
	trim(b, cf, lx, 5.9, z, 2.4, 0.26, 0.08, C.Yellow, SMOOTH, "Level")
	for _, x in { -0.85, 0, 0.85 } do
		trim(b, cf, lx + x, 5.9, z - 0.02, 0.3, 0.13, 0.06, Color3.fromRGB(150, 196, 120), M.Glass, "Vial")
	end
	for _, x in { -1.22, 1.22 } do
		trim(b, cf, lx + x, 5.9, z, 0.06, 0.28, 0.1, C.Black, SMOOTH, "Level")
	end
	-- a hand saw: the blade (a strip and the taper over it), the handle and its grip hole
	local sx = 0.9 * k
	trim(b, cf, sx, 4.72, z + 0.02, 1.9, 0.2, 0.03, STEEL, M.Metal, "Saw")
	ramp(b, at(cf, sx, 4.97, z + 0.02), 1.9, 0.3, 0.03, 1, STEEL, M.Metal, "Saw")
	trim(b, cf, sx + 1.2, 4.9, z, 0.5, 0.66, 0.1, C.Wood, M.Wood, "SawHandle")
	trim(b, cf, sx + 1.24, 4.9, z - 0.01, 0.2, 0.34, 0.1, wood, M.Wood, "SawGrip")
	-- a claw hammer, head up
	local hx = -3.3 * k
	rod(b, at(cf, hx, 4.5, z), 0.12, 1.3, "y", C.PaleWood, M.Wood, "Hammer")
	rod(b, at(cf, hx, 4.08, z), 0.17, 0.5, "y", Color3.fromRGB(52, 54, 60), SMOOTH, "Hammer")
	trim(b, cf, hx + 0.04, 5.2, z, 0.56, 0.2, 0.16, Color3.fromRGB(96, 98, 104), M.Metal, "Hammer")
	-- three screwdrivers hung in a rail
	trim(b, cf, -2.1 * k, 4.78, z + 0.01, 1.3, 0.07, 0.12, STEEL, M.Metal, "Rail")
	for i, col in { Color3.fromRGB(170, 52, 44), Color3.fromRGB(206, 164, 52), Color3.fromRGB(52, 92, 150) } do
		local x = -2.1 * k + (i - 2) * 0.42
		rod(b, at(cf, x, 5.06, z - 0.02), 0.17, 0.5, "y", col, SMOOTH, "Screwdriver")
		rod(b, at(cf, x, 4.44, z - 0.02), 0.05, 0.74, "y", STEEL, M.Metal, "Screwdriver")
	end
	-- two spanners: the bar, the open jaw up, the ring down
	for i, x in { -1.05 * k, -0.6 * k } do
		local len = if i == 1 then 1.2 else 0.95
		trim(b, cf, x, 4.55, z + 0.02, 0.1, len, 0.04, STEEL, M.Metal, "Spanner")
		rod(b, at(cf, x, 4.55 + len / 2, z + 0.02), 0.26, 0.04, "z", STEEL, M.Metal, "Spanner")
		rod(b, at(cf, x, 4.55 - len / 2, z + 0.02), 0.22, 0.04, "z", STEEL, M.Metal, "Spanner")
	end
	-- a try square over the saw
	trim(b, cf, 0.75 * k, 6.05, z + 0.02, 1.0, 0.12, 0.03, STEEL, M.Metal, "Square")
	trim(b, cf, 0.75 * k - 0.5, 5.82, z, 0.14, 0.58, 0.09, C.Wood, M.Wood, "Square")
	-- a coil of cord on its hook, and a roll of tape
	local cx = w / 4 + 1.1
	rod(b, at(cf, cx, 5.4, z), 1.0, 0.12, "z", Color3.fromRGB(196, 110, 50), SMOOTH, "Cord")
	rod(b, at(cf, cx, 5.4, z - 0.03), 0.84, 0.1, "z", Color3.fromRGB(170, 92, 40), SMOOTH, "Cord")
	rod(b, at(cf, cx, 5.4, z - 0.035), 0.5, 0.1, "z", wood, M.Wood, "CordEye")
	trim(b, cf, cx, 5.86, z - 0.02, 0.08, 0.2, 0.14, STEEL, M.Metal, "Hook")
	rod(b, at(cf, 2.0 * k, 6.05, z), 0.46, 0.14, "z", Color3.fromRGB(176, 176, 170), SMOOTH, "Tape")
	rod(b, at(cf, 2.0 * k, 6.05, z - 0.01), 0.24, 0.14, "z", wood, M.Wood, "TapeEye")
end

-- A garage workbench: a butcher-block top on a painted steel frame, two drawers under it, a
-- steel shelf near the floor, a cast vise bolted on one end; made to the old bench's length.
-- (The vise stands where the old bench's left spot was: that spot is a little nearer the middle.)
function NEW.workbench(old, p, cf, rng, o)
	if not has("Workbench") then
		return old(p, cf, rng, o)
	end
	local w = o.w or 8
	Parts.jitter(rng, C.PaleWood, 0.2)
	local m = stand("Workbench", "Workbench", p, cf, w / 8) :: Model
	pegboard(p, cf, w)
	local s = spots()
	table.insert(s.loot, at(cf, -w / 5, top(m, 1, 3.2), -0.1))
	table.insert(s.loot, at(cf, 0, top(m, 2, 3.2), -0.1))
	table.insert(s.loot, at(cf, w / 3, top(m, 3, 3.2), -0.1))
	table.insert(s.big, at(cf, 0, top(m, 4, 0.9), -0.1))
	return s
end

-- A pool table: the body on its turned legs, the felt in its rails and cushions, six pockets;
-- a cue and three balls left on the felt.
function NEW.pooltable(old, p, cf, rng, o)
	if not has("PoolTable") then
		return old(p, cf, rng, o)
	end
	Parts.jitter(rng, C.DarkWood, 0.15)
	local m = stand("PoolTable", "PoolTable", p, cf) :: Model
	local felt = top(m, 2, 2.85)
	local cue = at(cf, 1.2, felt + 0.05, 0.55) * CFrame.Angles(0, math.rad(16), 0)
	rod(m, cue * CFrame.new(-0.9, 0, 0), 0.07, 2.6, "x", C.PaleWood, M.Wood, "Cue")
	rod(m, cue * CFrame.new(1.2, 0.01, 0), 0.1, 1.6, "x", Color3.fromRGB(52, 36, 28), M.Wood, "Cue")
	rod(m, cue * CFrame.new(-2.23, 0, 0), 0.07, 0.06, "x", Color3.fromRGB(86, 130, 170), SMOOTH, "Cue")
	for _, b in
		{
			{ 2.2, -0.5, Color3.fromRGB(226, 224, 214) },
			{ 1.3, -0.95, Color3.fromRGB(170, 44, 40) },
			{ 2.6, -0.1, Color3.fromRGB(206, 170, 60) },
		}
	do
		deco(m, Vector3.new(0.3, 0.3, 0.3), at(cf, b[1], felt + 0.15, b[2]), b[3], SMOOTH, {
			Name = "Ball",
			Shape = Enum.PartType.Ball,
		})
	end
	local s = spots()
	table.insert(s.loot, at(cf, -2.4, top(m, 1, 2.85), 0))
	return s
end

-- The living room ----------------------------------------------------------------------------------------------

-- An upholstered armchair: rolled arms, a seat and a back cushion, piped seams, short feet. Its
-- fabric is the one the old build drew.
function NEW.armchair(old, p, cf, rng, o)
	if not has("Armchair") then
		return old(p, cf, rng, o)
	end
	local col = Parts.pick(rng, FABRICS)
	local m = stand("Armchair", "Armchair", p, cf) :: Model
	tint(m, cloth(col))
	local s = spots()
	table.insert(s.loot, at(cf, 0, top(m, 1, 1.3), -0.3))
	return s
end

-- A low media cabinet: a door with its knob at each end, an open bay between, on short legs.
function NEW.tvstand(old, p, cf, rng, o)
	if not has("TVStand") then
		return old(p, cf, rng, o)
	end
	local wood = Parts.jitter(rng, C.DarkWood, 0.2)
	local m = stand("TVStand", "TVStand", p, cf) :: Model
	tint(m, shade(wood, C.DarkWood))
	local s = spots()
	table.insert(s.big, at(cf, 0, top(m, 1, 2.2), 0.1))
	return s
end

-- A coffee table: a plank top on four legs, a shelf under it.
function NEW.coffeetable(old, p, cf, rng, o)
	if not has("CoffeeTable") then
		return old(p, cf, rng, o)
	end
	local wood = Parts.jitter(rng, C.Wood, 0.2)
	local m = stand("CoffeeTable", "CoffeeTable", p, cf) :: Model
	tint(m, shade(wood, C.Wood))
	local s = spots()
	table.insert(s.loot, at(cf, -1.2, top(m, 1, 1.6), 0))
	table.insert(s.loot, at(cf, 1.2, top(m, 2, 1.6), 0))
	return s
end

-- A round side table on a turned stem and three feet.
function NEW.endtable(old, p, cf, rng, o)
	if not has("EndTable") then
		return old(p, cf, rng, o)
	end
	local wood = Parts.jitter(rng, C.Wood, 0.2)
	local m = stand("EndTable", "EndTable", p, cf) :: Model
	tint(m, shade(wood, C.Wood))
	local s = spots()
	table.insert(s.loot, at(cf, 0, top(m, 1, 2.2), 0))
	return s
end

-- A bookcase: the old one's case (its sides, its back, three shelves, a cap) with a face frame, a
-- rail under the cap and a moulding round it, and rows of books where the old blocks of colour
-- stood. The loot spots are the old ones, the clear ends of the shelves.
function NEW.bookshelf(old, p, cf, rng, o)
	if not has("BookRow") then
		return old(p, cf, rng, o)
	end
	local wood = Parts.jitter(rng, C.Wood, 0.25)
	local a = Parts.pick(rng, BOOKS)
	local b = Parts.pick(rng, BOOKS)
	local face = pale(wood, 0.06)
	local m = Parts.model("Bookshelf", p)
	m:SetAttribute("PropLook", "build")
	m.PrimaryPart = solid(m, cf, 0, 3.4, 0.6, 4, 6.8, 0.2, dark(wood, 0.2), M.Wood, "Back")
	for _, x in { -1.9, 1.9 } do
		solid(m, cf, x, 3.4, 0, 0.2, 6.8, 1.4, wood, M.Wood, "Side")
		trim(m, cf, x, 3.4, -0.72, 0.28, 6.8, 0.05, face, M.Wood, "Stile")
	end
	for _, y in { 0.15, 2.45, 4.75 } do
		solid(m, cf, 0, y, 0, 3.6, 0.2, 1.4, wood, M.Wood, "Shelf")
		trim(m, cf, 0, y, -0.72, 3.52, 0.26, 0.05, face, M.Wood, "Lip")
	end
	solid(m, cf, 0, 6.9, -0.03, 4.2, 0.2, 1.56, wood, M.Wood, "Cap")
	trim(m, cf, 0, 6.72, -0.02, 4.1, 0.16, 1.5, dark(wood, 0.12), M.Wood, "Moulding")
	trim(m, cf, 0, 6.42, -0.72, 3.52, 0.44, 0.05, face, M.Wood, "Rail")
	-- (a row is 1.76 wide as it comes: each is made to the gap it fills, and takes a wash of the
	-- colour the old block there had)
	for _, r in
		{
			{ -1.02, 0.25, 0.84, a },
			{ 0.28, 0.25, 0.56, BOOKS[(table.find(BOOKS, a) or 1) % #BOOKS + 1] },
			{ -1.08, 2.55, 0.78, b },
			{ -1.0, 4.85, 0.84, BOOKS[(table.find(BOOKS, b) or 1) % #BOOKS + 1] },
		}
	do
		local row = item("BookRow", m, at(cf, r[1], r[2], 0.05), Vector3.new(r[3], 1, 1))
		tint(row, pale(r[4], 0.72))
	end
	local s = spots()
	table.insert(s.loot, at(cf, 0.9, 2.55, -0.1))
	table.insert(s.loot, at(cf, 0, 4.85, -0.1))
	table.insert(s.loot, at(cf, 1.1, 0.25, -0.1))
	return s
end

-- A floor lamp: a weighted foot, a slim pole, a drum shade and its pull chain. The old lamp's
-- light, where its shade was.
function NEW.floorlamp(old, p, cf, rng, o)
	local m = stand("FloorLamp", "FloorLamp", p, cf)
	if not m then
		return old(p, cf, rng, o)
	end
	if o.lit ~= false and m.PrimaryPart then
		local bulb = Instance.new("Attachment")
		bulb.Name = "Bulb"
		bulb.Parent = m.PrimaryPart
		bulb.WorldPosition = at(cf, 0, 5.1, 0).Position
		Parts.pointLight(bulb, 10, 0.55, C.Warm, false)
	end
	return spots()
end

-- The kitchen --------------------------------------------------------------------------------------------------

-- The range: four burners under their grates, a row of knobs, the oven's window and its handle,
-- a back panel.
function NEW.stove(old, p, cf, rng, o)
	if not stand("Stove", "Stove", p, cf) then
		return old(p, cf, rng, o)
	end
	return spots()
end

-- A ladder-back chair you can pick up (one Model, "CareerLoose", as the old one).
local function chair(p: Instance, cf: CFrame, wood: Color3?): Model?
	local m = stand("Chair", "Chair", p, cf)
	if m then
		CollectionService:AddTag(m, "CareerLoose")
		if wood then
			tint(m, shade(wood, C.PaleWood))
		end
	end
	return m
end

-- The kitchen counter: a run of two-door cupboards on a dark kick, the worktop in four slabs
-- round a steel sink sunk into it (its bowl and a divider, a drain, a swan-neck tap with its
-- lever), an upstand along the wall; over it the wall cupboards, their own piece. The sink is
-- where the old one was, so the loot spots are the old ones. `o.cabinet`: the cupboards' colour;
-- `o.old`: the abandoned house's (dull steel, a stained bowl).
function NEW.counter(old, p, cf, rng, o)
	if not has("WallCabinet") then
		return old(p, cf, rng, o)
	end
	local len = o.w or 10
	local cab = Parts.jitter(rng, o.cabinet or C.Cabinet, 0.08)
	local steel = if o.old then Color3.fromRGB(112, 108, 100) else CHROME
	-- (the cupboard is cream as it comes: the old cabinets' own colour, near enough, so only a
	-- house that asks for another colour, or draws a darker one, is tinted)
	local wash = if o.cabinet then cloth(cab):Lerp(cab, 0.5) else shade(cab, C.Cabinet):Lerp(WHITE, 0.5)
	local m = Parts.model("Counter", p)
	m:SetAttribute("PropLook", "build")
	local n = math.max(2, math.floor(len / 2 + 0.5))
	local dw = len / n
	for i = 1, n do
		-- (a cupboard is 2 wide, 2.4 high and 1.2 deep as it comes: made a base unit, 2.5 high on the kick)
		local unit = item(
			"WallCabinet",
			m,
			at(cf, -len / 2 + dw * (i - 0.5), 0.3, 0.1),
			Vector3.new(dw / 2, 2.5 / 2.4, 2.2 / 1.2),
			true
		)
		tint(unit, wash)
		if unit and not m.PrimaryPart then
			m.PrimaryPart = unit
		end
	end
	slim(m, cf, 0, 0.15, 0.2, len - 0.1, 0.3, 1.9, dark(cab, 0.6), M.Wood, "Kick")
	local sx = len / 2 - 1.8
	local x0, x1 = -len / 2 - 0.05, len / 2 + 0.05
	local a, b = sx - 1, sx + 1
	solid(m, cf, (x0 + a) / 2, 2.95, 0, a - x0, 0.3, 2.5, C.Counter, M.Marble, "Worktop")
	solid(m, cf, (x1 + b) / 2, 2.95, 0, x1 - b, 0.3, 2.5, C.Counter, M.Marble, "Worktop")
	solid(m, cf, sx, 2.95, -1, 2, 0.3, 0.5, C.Counter, M.Marble, "Worktop")
	solid(m, cf, sx, 2.95, 0.85, 2, 0.3, 0.8, C.Counter, M.Marble, "Worktop")
	trim(m, cf, 0, 3.35, 1.2, len + 0.1, 0.5, 0.1, pale(C.Counter, 0.12), M.Marble, "Upstand")
	local basin = if o.old then Color3.fromRGB(96, 92, 84) else STEEL
	trim(m, cf, sx, 2.825, -0.15, 2, 0.05, 1.2, basin, M.Metal, "Basin")
	trim(m, cf, sx + 0.2, 2.95, -0.15, 0.1, 0.2, 1.2, basin, M.Metal, "Basin")
	for _, z in { -0.74, 0.44 } do
		trim(m, cf, sx, 3.105, z, 2, 0.03, 0.04, basin, M.Metal, "Rim")
	end
	rod(m, at(cf, sx - 0.45, 2.86, -0.15), 0.28, 0.02, "y", DRAIN, M.Metal, "Drain")
	rod(m, at(cf, sx + 0.65, 2.86, -0.15), 0.22, 0.02, "y", DRAIN, M.Metal, "Drain")
	rod(m, at(cf, sx, 3.16, 0.82), 0.3, 0.12, "y", steel, M.Metal, "Tap")
	rod(m, at(cf, sx, 3.6, 0.82), 0.14, 0.8, "y", steel, M.Metal, "Tap")
	rod(m, at(cf, sx, 3.97, 0.52), 0.12, 0.7, "z", steel, M.Metal, "Tap")
	rod(m, at(cf, sx, 3.9, 0.2), 0.12, 0.16, "y", steel, M.Metal, "Tap")
	trim(m, cf, sx + 0.3, 3.3, 0.82, 0.42, 0.07, 0.1, steel, M.Metal, "Tap")
	-- (the wall cupboards over it, on the wall where they were: each its own piece, as each is its
	-- own box on the wall. In one Model only the first of them was its body, the one part of a
	-- piece Career/Demolish makes solid when a blast takes it: the row came down on that one
	-- cupboard and lay askew, the others sunk in the floor or stuck in the air. "wallcupboards" in
	-- Looks.OLD_PROPS: the row is one Model again.)
	local apart = Looks.prop("wallcupboards")
	local wm: Model? = nil
	for i = 1, n do
		if apart or not wm then
			wm = Parts.model("WallCabinet", p)
			wm:SetAttribute("PropLook", "build")
		end
		local row = wm :: Model
		local unit =
			item("WallCabinet", row, at(cf, -len / 2 + dw * (i - 0.5), 6.1, 0.6), Vector3.new(dw / 2, 1, 1), false)
		tint(unit, wash)
		if unit and not row.PrimaryPart then
			row.PrimaryPart = unit
		end
	end
	local s = spots()
	local x = -len / 2 + 1.4
	while x < sx - 2 do
		table.insert(s.loot, at(cf, x, 3.1, -0.1))
		x += 2.6
	end
	return s
end

-- The dining table: a plank top over an apron on four turned legs, made to the old table's size
-- (a long one is two stood end to end), and its chairs on the long sides (o.chairs = 2 or 4).
function NEW.diningtable(old, p, cf, rng, o)
	if not has("DiningTable", "Chair") then
		return old(p, cf, rng, o)
	end
	local w, d = o.w or 6, o.d or 3.6
	local wood = Parts.jitter(rng, C.PaleWood, 0.2)
	local n = math.max(1, math.ceil(w / 8 - 0.01))
	local each = w / n
	local high = 2.68
	for i = 1, n do
		local m = stand("DiningTable", "DiningTable", p, at(cf, -w / 2 + each * (i - 0.5), 0, 0), each / 6, d / 3.6)
		tint(m, shade(wood, C.PaleWood))
		if m then
			high = top(m, 1, high)
		end
	end
	local chairs = o.chairs or 4
	for _, x in if chairs >= 4 then { -w / 4, w / 4 } else { 0 } do
		chair(p, at(cf, x, 0, -d / 2 - 0.6) * CFrame.Angles(0, math.pi, 0), wood)
		chair(p, at(cf, x, 0, d / 2 + 0.6), wood)
	end
	local s = spots()
	table.insert(s.loot, at(cf, -w / 4, high, 0))
	table.insert(s.loot, at(cf, w / 4, high, 0))
	return s
end

-- A hutch: a sideboard (two doors, a clear top), and on the back of its top a shallow glazed
-- cabinet of plates under a cornice. One piece: the cabinet goes where the sideboard goes.
function NEW.hutch(old, p, cf, rng, o)
	if not has("Sideboard", "HutchTop") then
		return old(p, cf, rng, o)
	end
	local wood = Parts.jitter(rng, C.DarkWood, 0.2)
	local wash = shade(wood, C.DarkWood)
	local m = stand("Sideboard", "Hutch", p, cf) :: Model
	tint(m, wash)
	local y = top(m, 1, 3.0)
	tint(item("HutchTop", m, at(cf, 0, y, 0.47), nil, true), wash)
	local s = spots()
	table.insert(s.loot, at(cf, -1.3, y, -0.5))
	table.insert(s.loot, at(cf, 1.3, top(m, 2, 3.0), -0.5))
	return s
end

-- The bedroom --------------------------------------------------------------------------------------------------

-- A single bed (a double is the stocked store bed, as before: the old builder's): a wooden frame
-- with its head and foot boards, a mattress, a pillow, a quilt turned back. Its dice are the old
-- single's: the room's when no store bed is stocked, none of the room's when one is.
function NEW.bed(old, p, cf, rng, o)
	local w = o.w or 5
	if w >= 4.5 or not has("BedSingle") then
		return old(p, cf, rng, o)
	end
	local own = if Parts.template("Career/Bed") ~= nil then Parts.own(cf) else rng
	Parts.jitter(own, C.Wood, 0.2)
	local blanket = Parts.pick(own, BLANKETS)
	local m = stand("BedSingle", "Bed", p, cf, (w + 0.2) / 3.6) :: Model
	tint(m, pale(cloth(blanket), 0.55))
	local s = spots()
	table.insert(s.loot, at(cf, 0, top(m, 1, 2.0), -1.4))
	return s
end

-- A bedside table: two drawers with their knobs under an overhanging top, on short legs.
function NEW.nightstand(old, p, cf, rng, o)
	if not has("Nightstand") then
		return old(p, cf, rng, o)
	end
	local wood = Parts.jitter(rng, C.Wood, 0.2)
	local m = stand("Nightstand", "Nightstand", p, cf) :: Model
	tint(m, shade(wood, C.Wood))
	local s = spots()
	table.insert(s.loot, at(cf, 0, top(m, 1, 2.2), 0))
	return s
end

-- A chest of drawers on a plinth, made to the old one's width.
function NEW.dresser(old, p, cf, rng, o)
	if not has("Dresser") then
		return old(p, cf, rng, o)
	end
	local w = o.w or 5
	local wood = Parts.jitter(rng, C.DarkWood, 0.25)
	local m = stand("Dresser", "Dresser", p, cf, w / 5) :: Model
	tint(m, shade(wood, C.DarkWood))
	local s = spots()
	table.insert(s.loot, at(cf, -w / 4, top(m, 1, 3.4), 0))
	table.insert(s.loot, at(cf, w / 4, top(m, 2, 3.4), 0))
	return s
end

-- A wardrobe: two panelled doors over a drawer, a cornice, bun feet.
function NEW.wardrobe(old, p, cf, rng, o)
	if not has("Wardrobe") then
		return old(p, cf, rng, o)
	end
	local wood = Parts.jitter(rng, C.Wood, 0.25)
	local m = stand("Wardrobe", "Wardrobe", p, cf)
	tint(m, shade(wood, C.Wood))
	return spots()
end

-- A writing desk (a pedestal of drawers, a gallery along the back of its top) and its chair. The
-- footprint is the old one: the desk against the wall, the chair in front, at the kneehole.
function NEW.desk(old, p, cf, rng, o)
	if not has("Desk", "Chair") then
		return old(p, cf, rng, o)
	end
	local wood = Parts.jitter(rng, C.PaleWood, 0.25)
	local m = stand("Desk", "Desk", p, at(cf, 0, 0, 0.8)) :: Model
	tint(m, shade(wood, C.PaleWood))
	chair(p, at(cf, -0.45, 0, -0.75) * CFrame.Angles(0, math.pi - 0.3, 0), wood)
	local s = spots()
	table.insert(s.loot, at(cf, -1.1, top(m, 1, 2.7), 0.9))
	table.insert(s.loot, at(cf, 1.1, top(m, 2, 2.7), 0.9))
	return s
end

-- The bathroom -------------------------------------------------------------------------------------------------

-- A roll-top tub with its taps on the rim.
function NEW.tub(old, p, cf, rng, o)
	if not stand("Tub", "Tub", p, cf) then
		return old(p, cf, rng, o)
	end
	return spots()
end

-- The toilet: the bowl on its foot, the seat and the lid, the cistern and its lever. `o.cell`: a
-- police cell's, one piece with no seat and a hand basin in its back.
function NEW.toilet(old, p, cf, rng, o)
	if not stand(if o.cell == true then "CellToilet" else "Toilet", "Toilet", p, cf) then
		return old(p, cf, rng, o)
	end
	return spots()
end

-- The mirror on the wall over a vanity (its own piece: it stays up when the cabinet goes): the
-- glass in a raised frame, a narrow shelf under it.
local function mirror(p: Instance, cf: CFrame, frame: Color3)
	local mm = Parts.model("Mirror", p)
	mm:SetAttribute("PropLook", "build")
	mm.PrimaryPart = trim(mm, cf, 0, 4.8, 0.915, 2.64, 2.84, 0.05, dark(frame, 0.1), SMOOTH, "Back")
	deco(mm, Vector3.new(2.4, 2.6, 0.04), at(cf, 0, 4.8, 0.87), Color3.fromRGB(170, 184, 190), M.Glass, {
		Name = "Glass",
		Reflectance = 0.25,
	})
	for _, y in { 3.44, 6.16 } do
		trim(mm, cf, 0, y, 0.86, 2.76, 0.14, 0.12, frame, SMOOTH, "Frame")
	end
	for _, x in { -1.31, 1.31 } do
		trim(mm, cf, x, 4.8, 0.86, 0.14, 2.6, 0.12, frame, SMOOTH, "Frame")
	end
	trim(mm, cf, 0, 3.3, 0.78, 2.3, 0.05, 0.3, Color3.fromRGB(190, 204, 208), M.Glass, "Shelf")
	for _, x in { -0.9, 0.9 } do
		trim(mm, cf, x, 3.25, 0.84, 0.06, 0.08, 0.2, CHROME, M.Metal, "Bracket")
	end
end

-- The vanity: a cabinet with two doors under a ceramic top, its basin and tap; the mirror over it.
function NEW.vanity(old, p, cf, rng, o)
	if not has("Vanity") then
		return old(p, cf, rng, o)
	end
	local wood = Parts.jitter(rng, C.Cabinet, 0.1)
	local m = stand("Vanity", "Vanity", p, cf) :: Model
	mirror(p, cf, pale(wood, 0.3))
	local s = spots()
	table.insert(s.loot, at(cf, 1, top(m, 1, 2.85), 0.2))
	return s
end

-- The party's table --------------------------------------------------------------------------------------------

-- The buffet: a long table under a runner, a punch bowl, plates and a stand of cakes in a row
-- along its middle. (The old build's draws: its wood's shade, and the three its cups took. The
-- two loot spots are where they were along the table, in front of the row of dishes.)
function NEW.buffet(old, p, cf, rng, o)
	if not has("BuffetTable") then
		return old(p, cf, rng, o)
	end
	local w = o.w or 6
	Parts.jitter(rng, C.PaleWood, 0.2)
	for _ = 1, 3 do
		rng:NextNumber(-0.4, 0.4)
	end
	local m = stand("BuffetTable", "Buffet", p, cf, w / 6) :: Model
	local s = spots()
	table.insert(s.loot, at(cf, -w / 3, top(m, 1, 2.51), -0.7))
	table.insert(s.loot, at(cf, w / 3, top(m, 2, 2.51), -0.7))
	return s
end

-- The landmarks' own pieces -----------------------------------------------------------------------------------
-- (Asked for by name through LandmarkKit's `Kit.piece`. None of them draws from the building's
-- dice, as the builds they replace.)

-- A steel filing cabinet made to `o.w` × `o.d` × `o.h`: its drawers, their pulls and label holders.
function NEW.filing(old, p, cf, rng, o)
	local w, d, h = o.w or 2, o.d or 2, o.h or 4.4
	local m = stand("FilingCabinet", "FilingCabinet", p, cf, w / 2, d / 2, h / 4.4)
	if not m then
		return old(p, cf, rng, o)
	end
	if o.color then
		tint(m, cloth(o.color))
	end
	return spots()
end

-- A police cell's bed: a steel frame with barred ends and back, a vinyl mattress, a pillow and a
-- folded blanket.
function NEW.bunk(old, p, cf, rng, o)
	if not stand("CellBunk", "Bunk", p, cf) then
		return old(p, cf, rng, o)
	end
	return spots()
end

-- A janitor's sink: a deep tub on legs under a splash back with its taps.
function NEW.mopsink(old, p, cf, rng, o)
	if not stand("MopSink", "MopSink", p, cf) then
		return old(p, cf, rng, o)
	end
	return spots()
end

-- The cellar cell's cot (its head at +Z, as it was): an iron frame, a striped mattress, a blanket.
function NEW.cot(old, p, cf, rng, o)
	if not stand("Cot", "Cot", p, cf) then
		return old(p, cf, rng, o)
	end
	return spots()
end

-- The cell's pail.
function NEW.bucket(old, p, cf, rng, o)
	if not stand("OldPail", "Bucket", p, cf) then
		return old(p, cf, rng, o)
	end
	return spots()
end

-- The cellar's boiler: riveted iron on a base, a firebox door, a valve wheel, its stack.
function NEW.boiler(old, p, cf, rng, o)
	if not stand("Boiler", "Boiler", p, cf) then
		return old(p, cf, rng, o)
	end
	return spots()
end

-- A cylinder that collides (a bench's leg), as `rod`'s otherwise.
local function post(
	m: Instance,
	cf: CFrame,
	d: number,
	len: number,
	color: Color3,
	material: Enum.Material,
	name: string
)
	local p = rod(m, cf, d, len, "y", color, material, name)
	p.CanCollide = true
	p.CanQuery = true
	return p
end

-- A bench `o.w` long, its seat `o.h` up, on the box the old one filled. Wood: planks with rounded
-- edges on leg frames (two legs, a rail under the seat and one low between them) and a stretcher.
-- `o.steel`: the frames are bent tube on floor flanges (a locker room's). `o.padded`: a cushion
-- of that colour, rolled at its edges and buttoned, on a dark frame with turned legs.
function NEW.bench(_old, p, cf, _rng, o)
	local w, d, h = o.w or 6, o.d or 1.6, o.h or 1.6
	local wood = o.color or C.PaleWood
	local m = Parts.model("Bench", p)
	m:SetAttribute("PropLook", "build")
	local n = math.max(2, math.floor(w / 4 + 0.5) + 1)
	local zl = d / 2 - 0.27
	local under = h - 0.2
	if o.padded then
		local fabric = o.padded :: Color3
		local frame = C.DarkWood
		under = h - 0.7
		m.PrimaryPart = solid(m, cf, 0, h - 0.5, 0, w, 0.4, d, frame, M.Wood, "Seat")
		slim(m, cf, 0, h - 0.17, 0, w - 0.3, 0.26, d - 0.3, fabric, M.Fabric, "Cushion")
		for _, z in { -(d / 2 - 0.17), d / 2 - 0.17 } do
			rod(m, at(cf, 0, h - 0.17, z), 0.32, w - 0.3, "x", fabric, M.Fabric, "Roll")
		end
		for _, x in { -(w / 2 - 0.17), w / 2 - 0.17 } do
			rod(m, at(cf, x, h - 0.17, 0), 0.32, d - 0.34, "z", fabric, M.Fabric, "Roll")
		end
		trim(m, cf, 0, h - 0.31, 0, w - 0.06, 0.05, d - 0.06, dark(fabric, 0.4), M.Fabric, "Piping")
		local buttons = math.max(2, math.floor(w / 1.1))
		for i = 1, buttons do
			local x = -(w / 2 - 0.6) + (w - 1.2) * (i - 1) / (buttons - 1)
			rod(m, at(cf, x, h - 0.035, 0), 0.14, 0.03, "y", dark(fabric, 0.3), M.Fabric, "Button")
		end
		for i = 1, n do
			local x = -(w / 2 - 0.4) + (w - 0.8) * (i - 1) / (n - 1)
			for _, z in { -zl, zl } do
				post(m, at(cf, x, under / 2 + 0.06, z), 0.26, under - 0.12, frame, M.Wood, "Leg")
				rod(m, at(cf, x, under - 0.1, z), 0.36, 0.1, "y", dark(frame, 0.15), M.Wood, "Collar")
				rod(m, at(cf, x, 0.07, z), 0.18, 0.14, "y", Color3.fromRGB(176, 150, 96), M.Metal, "Foot")
			end
		end
		return spots()
	end
	local steel = o.steel == true
	local frame = if steel then C.Steel else dark(wood, 0.2)
	local fm = if steel then M.Metal else M.Wood
	m.PrimaryPart = solid(m, cf, 0, h - 0.1, 0, w, 0.2, d - 0.2, wood, M.WoodPlanks, "Seat")
	for _, z in { -(d / 2 - 0.1), d / 2 - 0.1 } do
		rod(m, at(cf, 0, h - 0.1, z), 0.2, w, "x", wood, M.WoodPlanks, "Nose")
	end
	for _, z in { -d / 6, d / 6 } do
		trim(m, cf, 0, h + 0.002, z, w - 0.04, 0.006, 0.04, dark(wood, 0.5), SMOOTH, "Gap")
	end
	for i = 1, n do
		local x = -(w / 2 - 0.4) + (w - 0.8) * (i - 1) / (n - 1)
		if steel then
			for _, z in { -zl, zl } do
				post(m, at(cf, x, under / 2, z), 0.16, under, frame, fm, "Leg")
				rod(m, at(cf, x, 0.03, z), 0.38, 0.06, "y", dark(frame, 0.15), fm, "Flange")
			end
			trim(m, cf, x, under - 0.04, 0, 0.3, 0.08, d - 0.24, frame, fm, "Bar")
			for _, z in { -zl, zl } do
				rod(m, at(cf, x, h + 0.012, z), 0.12, 0.03, "y", dark(frame, 0.25), fm, "Bolt")
			end
		else
			for _, z in { -zl, zl } do
				slim(m, cf, x, under / 2, z, 0.24, under, 0.24, frame, fm, "Leg")
			end
			trim(m, cf, x, under - 0.11, 0, 0.2, 0.22, 2 * zl - 0.24, frame, fm, "Rail")
			trim(m, cf, x, 0.42, 0, 0.16, 0.16, 2 * zl - 0.24, frame, fm, "Rail")
		end
	end
	if steel then
		rod(m, at(cf, 0, under * 0.4, 0), 0.12, w - 0.8, "x", frame, fm, "Stretcher")
	else
		slim(m, cf, 0, 0.42, 0, w - 0.8 - 0.2, 0.16, 0.16, frame, fm, "Stretcher")
	end
	return spots()
end

-- The fittings -------------------------------------------------------------------------------------------------
-- Not furniture either: what a room is built with. Neighborhood/Houses calls these where it puts
-- up a room's ceiling light, a basement's shell, a garage's door and the party's light, and
-- LandmarkKit where it puts up a landmark's ceiling panel. Their kinds in Looks.OLD_PROPS:
-- "lights", "basement", "garagedoor". Nothing in this section collides.

local LIT = Color3.fromRGB(255, 232, 200) -- (Houses' own: a fixture lit, and one that isn't)
local UNLIT = Color3.fromRGB(150, 146, 136)
local BRONZE = Color3.fromRGB(96, 80, 60)
local BRASS = Color3.fromRGB(176, 150, 96)
local LUMBER = Color3.fromRGB(170, 142, 104)
local COPPER = Color3.fromRGB(176, 110, 74)
local IRON = Color3.fromRGB(54, 52, 50)
local TIN = Color3.fromRGB(164, 168, 172)
local ENAMEL = Color3.fromRGB(232, 230, 224)

PropLooks.JOIST = 0.6 -- how deep a basement's joists hang under its ceiling

-- Whether the fitting `kind` ("lights", "basement", "garagedoor", "stairs") wears its new look.
function PropLooks.on(kind: string): boolean
	return Looks.prop(kind)
end

-- A room's ceiling light on the ceiling at `cf` (the house's frame, turned as it), in place of
-- the bare disc. Returns the part that glows, named "Fixture" as the disc was (Career/RoomLights
-- and Career/Demolish know a ceiling light by that name and by the Light its builder puts in
-- it): Neon when `on`, else dull. One Model with the Fixture its PrimaryPart, so it comes down
-- in one piece. `kind`:
--   "room"  a glass bowl on a bronze pan, a finial under it
--   "bulb"  a basement's: a bare bulb in a porcelain holder on a board across the joists (`cf`
--           is at the joists' underside; `turn`: the joists run along the frame's x), a pull chain
--   "shop"  a garage's: two tubes in a white trough hung on chains, along the frame's z. (The
--           second tube glows with no Light in it: RoomLights takes such a part with its room.)
-- Nil when "lights" is kept old.
function PropLooks.fitting(parent: Instance, cf: CFrame, kind: string, on: boolean, turn: boolean?): Part?
	if not Looks.prop("lights") then
		return nil
	end
	local glass, mat = if on then LIT else UNLIT, if on then M.Neon else SMOOTH
	local m = Parts.model("CeilingLight", parent)
	m:SetAttribute("PropLook", "build")
	local fixture: Part
	if kind == "bulb" then
		local f = if turn then cf else cf * CFrame.Angles(0, math.pi / 2, 0)
		trim(m, f, 0, -0.06, 0, 0.55, 0.12, 3.1, dark(LUMBER, 0.1), M.Wood, "Board")
		rod(m, f * CFrame.new(0, -0.24, 0), 0.46, 0.24, "y", ENAMEL, SMOOTH, "Holder")
		rod(m, f * CFrame.new(0, -0.43, 0), 0.26, 0.16, "y", BRASS, M.Metal, "Socket")
		fixture = deco(m, Vector3.new(0.52, 0.52, 0.52), f * CFrame.new(0, -0.74, 0), glass, mat, {
			Name = "Fixture",
			Shape = Enum.PartType.Ball,
		})
		rod(m, f * CFrame.new(0.21, -0.8, 0), 0.03, 0.9, "y", BRASS, M.Metal, "Chain")
		rod(m, f * CFrame.new(0.21, -1.28, 0), 0.09, 0.09, "y", BRASS, M.Metal, "Pull")
	elseif kind == "shop" then
		trim(m, cf, 0, -0.72, 0, 1.1, 0.16, 4.4, ENAMEL, SMOOTH, "Trough")
		for _, side in { -1, 1 } do
			deco(
				m,
				Vector3.new(0.52, 0.05, 4.4),
				cf * CFrame.new(side * 0.74, -0.9, 0) * CFrame.Angles(0, 0, math.rad(side * 38)),
				ENAMEL,
				SMOOTH,
				{ Name = "Reflector" }
			)
			rod(m, cf * CFrame.new(0, -0.36, side * 1.5), 0.05, 0.72, "y", IRON, M.Metal, "Chain")
			trim(m, cf, 0, -0.84, side * 2.16, 1.0, 0.24, 0.1, TIN, M.Metal, "End")
		end
		fixture = rod(m, cf * CFrame.new(-0.25, -0.88, 0), 0.16, 4.1, "z", glass, mat, "Fixture")
		rod(m, cf * CFrame.new(0.25, -0.88, 0), 0.16, 4.1, "z", glass, mat, "Tube")
	else
		rod(m, cf * CFrame.new(0, -0.05, 0), 2.0, 0.1, "y", BRONZE, M.Metal, "Pan")
		fixture = deco(m, Vector3.new(1.7, 0.62, 1.7), cf * CFrame.new(0, -0.17, 0), glass, mat, { Name = "Fixture" })
		local bowl = Instance.new("SpecialMesh")
		bowl.MeshType = Enum.MeshType.Sphere
		bowl.Parent = fixture
		rod(m, cf * CFrame.new(0, -0.5, 0), 0.16, 0.12, "y", BRONZE, M.Metal, "Finial")
	end
	m.PrimaryPart = fixture
	return fixture
end

-- The tray round a landmark's ceiling panel (LandmarkKit's `Kit.ceiling`: the glowing panel is
-- `size`, centred on `cf`): four white sides standing a little proud of the glass and a bar
-- across its middle, so a ceiling light is a fitting and not a glowing tile. A panel thicker
-- than a tile (the mansion's chandelier) is not framed. Nothing when "lights" is kept old.
function PropLooks.troffer(parent: Instance, cf: CFrame, size: Vector3)
	if not Looks.prop("lights") or size.Y > 0.3 or math.min(size.X, size.Z) < 0.7 then
		return
	end
	local hx, hz, t = size.X / 2, size.Z / 2, size.Y + 0.1
	for _, s in { -1, 1 } do
		trim(parent, cf, 0, -0.05, s * (hz + 0.05), size.X + 0.2, t, 0.1, ENAMEL, SMOOTH, "Tray")
		trim(parent, cf, s * (hx + 0.05), -0.05, 0, 0.1, t, size.Z, ENAMEL, SMOOTH, "Tray")
	end
	if size.X >= size.Z then
		trim(parent, cf, 0, -0.04, 0, 0.07, t - 0.04, size.Z, ENAMEL, SMOOTH, "Tray")
	else
		trim(parent, cf, 0, -0.04, 0, size.X, t - 0.04, 0.07, ENAMEL, SMOOTH, "Tray")
	end
end

-- The mansion's chandelier round its light (LandmarkKit's `Kit.ceiling`, a panel thicker than a
-- tile: `cf` is its middle, `size` the box the glowing block filled): a brass hoop of six sides
-- on three arms and three chains, a candle on every corner (each flame glows with no Light in
-- it: RoomLights takes it with the room), and a glass drop under the middle. Returns the size
-- the glowing "Fixture" should be now, a globe the hoop hangs round; nil when "lights" is kept old.
-- `hoop` (the kind "chandelier" in Looks.OLD_PROPS keeps it the size of the rest): a big room's,
-- that many studs across: eight sides, an arm and a chain to every other one, and a second,
-- smaller hoop of six candles standing over the first.
function PropLooks.chandelier(parent: Instance, cf: CFrame, size: Vector3, lit: boolean, hoop: number?): Vector3?
	if not Looks.prop("lights") or size.Y <= 0.3 then
		return nil
	end
	local big = hoop ~= nil and Looks.prop("chandelier")
	-- (a hoop of `sides` round `c`, `r` out, a candle on every corner; `chains`: an arm in to the
	-- middle and a chain up to the rod from every other side)
	local function tier(c: CFrame, r: number, sides: number, chains: boolean)
		local half = math.pi / sides
		local side = 2 * r * math.tan(half)
		for i = 1, sides do
			local a = (i - 1) * 2 * half
			local spoke = c * CFrame.Angles(0, a, 0)
			trim(parent, spoke, 0, -0.1, r - 0.06, side + 0.1, 0.16, 0.12, BRASS, M.Metal, "Hoop")
			local corner = c * CFrame.Angles(0, a + half, 0) * CFrame.new(0, 0, r / math.cos(half) - 0.1)
			rod(parent, corner * CFrame.new(0, 0.2, 0), 0.16, 0.44, "y", ENAMEL, SMOOTH, "Candle")
			deco(
				parent,
				Vector3.new(0.3, 0.3, 0.3),
				corner * CFrame.new(0, 0.55, 0),
				if lit then Color3.fromRGB(255, 226, 180) else UNLIT,
				if lit then M.Neon else SMOOTH,
				{ Name = "Flame", Shape = Enum.PartType.Ball }
			)
			if i % 2 == 1 then
				rod(parent, spoke * CFrame.new(0, -0.1, r / 2), 0.07, r - 0.2, "z", BRASS, M.Metal, "Arm")
				if chains then
					-- (a chain from the hoop up to the rod the light hangs on)
					deco(
						parent,
						Vector3.new(0.05, math.sqrt((r - 0.06) ^ 2 + 1.44), 0.05),
						spoke * CFrame.new(0, 0.5, (r - 0.06) / 2) * CFrame.Angles(-math.atan2(r - 0.06, 1.2), 0, 0),
						BRASS,
						M.Metal,
						{ Name = "Chain" }
					)
				end
			end
		end
	end
	if big then
		local r = (hoop :: number) / 2
		tier(cf, r, 8, true)
		tier(cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, math.pi / 6, 0), r * 0.5, 6, false)
	else
		tier(cf, math.min(size.X, size.Z) / 2, 6, true)
	end
	rod(parent, cf * CFrame.new(0, -0.6, 0), 0.5, 0.12, "y", BRASS, M.Metal, "Boss")
	deco(parent, Vector3.new(0.36, 0.36, 0.36), cf * CFrame.new(0, -0.84, 0), Color3.fromRGB(214, 226, 232), M.Glass, {
		Name = "Drop",
		Shape = Enum.PartType.Ball,
		Transparency = 0.25,
		Reflectance = 0.3,
	})
	return Vector3.new(1.1, 1.1, 1.1)
end

-- The mirror ball's brighter tiles: which row of its mirrors (0: the first over its middle) and
-- which of the sixteen round it.
local GLINTS = {
	{ 0, 0 },
	{ 1, 3 },
	{ -1, 5 },
	{ 2, 7 },
	{ -2, 9 },
	{ 0, 11 },
	{ -3, 13 },
	{ 1, 15 },
	{ -1, 1 },
	{ 2, 10 },
	{ -2, 4 },
	{ 0, 8 },
	{ -3, 2 },
	{ -1, 14 },
}

-- The party's light is a mirror ball: `cf` is where the little glowing ball hangs (Houses'
-- "PartyGlow", which stays as it is, inside), `drop` how far under the ceiling that is. Nothing
-- when "lights" is kept old.
-- (2026-12-18, "mirrorball", the owner on plain shapes indoors: "we dont want just simple 3d
-- shapes everywhere of cylinders, spheres or squares". It was a bare ball on a stick under a
-- drum. The same ball, rod and drum are now one piece, the ball tiled: the seams between its
-- rows and columns of mirrors, a few tiles that catch the light, a cap and a swivel on top; the
-- drum is the motor on a ceiling plate, with its gearbox and spindle. Kept old: the three parts.)
function PropLooks.mirrorBall(parent: Instance, cf: CFrame, drop: number)
	if not Looks.prop("lights") then
		return
	end
	local m: Model? = nil
	if Looks.prop("mirrorball") then
		m = Parts.model("MirrorBall", parent)
		m:SetAttribute("PropLook", "build")
	end
	local into: Instance = m or parent
	local ball = deco(into, Vector3.new(1.3, 1.3, 1.3), cf, Color3.fromRGB(196, 200, 210), M.Foil, {
		Name = "MirrorBall",
		Shape = Enum.PartType.Ball,
		Reflectance = 0.35,
	})
	if drop > 0.8 then
		rod(into, cf * CFrame.new(0, (drop + 0.6) / 2, 0), 0.08, drop - 0.6, "y", IRON, M.Metal, "Rod")
		rod(into, cf * CFrame.new(0, drop - 0.12, 0), 0.5, 0.24, "y", IRON, M.Metal, "Motor")
	end
	if not m then
		return
	end
	m.PrimaryPart = ball
	local r, out = 0.65, 0.012
	local seam = Color3.fromRGB(72, 76, 88)
	for i = -4, 4 do
		local a = math.rad(i * 18)
		rod(m, cf * CFrame.new(0, r * math.sin(a), 0), 2 * (r * math.cos(a) + out), 0.022, "y", seam, M.Metal, "Seam")
	end
	for i = 0, 7 do
		rod(m, cf * CFrame.Angles(0, i * math.pi / 8, 0), 2 * (r + out), 0.022, "x", seam, M.Metal, "Seam")
	end
	for _, g in GLINTS do
		local up = math.rad((g[1] + 0.5) * 18)
		local on = cf * CFrame.Angles(0, math.rad((g[2] + 0.5) * 22.5), 0) * CFrame.Angles(-up, 0, 0)
		local wide = 2 * r * math.cos(up) * math.sin(math.rad(11.25)) - 0.04
		deco(m, Vector3.new(wide, 0.165, 0.012), on * CFrame.new(0, 0, r + 0.001), WHITE, M.Glass, {
			Name = "Tile",
			Reflectance = 0.5,
		})
	end
	rod(m, cf * CFrame.new(0, r + 0.02, 0), 0.34, 0.1, "y", CHROME, M.Metal, "Cap")
	if drop > 0.8 then
		deco(m, Vector3.new(0.16, 0.16, 0.16), cf * CFrame.new(0, r + 0.12, 0), CHROME, M.Metal, {
			Name = "Swivel",
			Shape = Enum.PartType.Ball,
		})
		rod(m, cf * CFrame.new(0, drop - 0.03, 0), 1.0, 0.06, "y", dark(IRON, 0.2), M.Metal, "Plate")
		trim(m, cf, 0.32, drop - 0.14, 0, 0.34, 0.16, 0.26, dark(IRON, 0.1), M.Metal, "Gearbox")
		rod(m, cf * CFrame.new(0, drop - 0.3, 0), 0.18, 0.12, "y", CHROME, M.Metal, "Spindle")
		for _, s in { -1, 1 } do
			rod(m, cf * CFrame.new(0.36 * s, drop - 0.075, 0.3), 0.07, 0.04, "y", CHROME, M.Metal, "Screw")
		end
	end
end

-- Which way a basement's joists run (true: along the frame's x) and how deep they hang (0 when
-- "basement" is kept old). They run across the first inner wall, which bears them; with no wall,
-- the short way over `rect`.
function PropLooks.joists(walls: { any }, rect: { x0: number, x1: number, z0: number, z1: number }): (number, boolean)
	local alongX = (rect.x1 - rect.x0) <= (rect.z1 - rect.z0)
	local w = walls[1]
	if w then
		alongX = math.abs(w.a.X - w.b.X) < 0.01
	end
	return if Looks.prop("basement") then PropLooks.JOIST else 0, alongX
end

-- What a basement is fitted with, between its concrete walls (2026-12-17, the owner on the
-- basements: "i dont like generic shapes"; they were bare boxes of concrete): joists under the
-- floor above, framed round the stairwell, and a rim board on the walls; a sheet-metal duct under
-- them with two branches; pipes along one wall to a drain stack in its corner; the electrical
-- panel with its conduits, on the wall at the foot of the stairs (or on the stairs' side where
-- that wall is far); a floor drain at the stairs' foot; and timber posts and a header at each
-- opening of the inner wall. `o`: the inside faces x0..z1 (the house's frame), `floor` and `ceil`
-- heights, the inner `walls` (a, b: Vector2 of x and z; ops: its openings), `down`: the flight.
-- Where things go: nothing stands on the floor where the furnisher may stand a piece (the stairs'
-- kept-clear foot, a doorway's posts, and the 0.4 between a piece's back and the concrete, which
-- the pipes and the panel keep inside), and nothing hangs lower than 6.5 over the floor nearer
-- than 2.6 to a wall, where a 7-stud rack may stand.
function PropLooks.basement(
	parent: Instance,
	frame: CFrame,
	o: {
		x0: number,
		x1: number,
		z0: number,
		z1: number,
		floor: number,
		ceil: number,
		walls: { any },
		down: { x0: number, x1: number, z0: number, z1: number, dir: number, axis: string? }?,
	}
)
	local drop, alongX = PropLooks.joists(o.walls, o)
	if drop <= 0 then
		return
	end
	local m = Parts.model("BasementFittings", parent)
	m:SetAttribute("PropLook", "build")
	-- (Career/Demolish leaves what carries a tag of its own alone. A basement never moves, and
	-- neither does the ground floor these joists carry, but they reach higher than its "under the
	-- ground" line: seen 2026-12-18, one blast at the stairs above dropped a 30-stud joist onto the
	-- basement's floor and left another through the floor above. So the fittings stay put too.)
	CollectionService:AddTag(m, "CareerBasement")
	local floor, ceil = o.floor, o.ceil
	local low = ceil - drop -- the joists' underside
	-- (u along the joists, v across them)
	local u0, u1 = if alongX then o.x0 else o.z0, if alongX then o.x1 else o.z1
	local v0, v1 = if alongX then o.z0 else o.x0, if alongX then o.z1 else o.x1
	local function cfAt(u: number, y: number, v: number): CFrame
		return if alongX
			then frame * CFrame.new(u, y, v)
			else frame * CFrame.new(v, y, u) * CFrame.Angles(0, -math.pi / 2, 0)
	end
	local function box(
		ua: number,
		ub: number,
		ya: number,
		yb: number,
		va: number,
		vb: number,
		color: Color3,
		material: Enum.Material,
		name: string
	)
		if ub - ua > 0.05 and vb - va > 0.05 then
			deco(
				m,
				Vector3.new(ub - ua, yb - ya, vb - va),
				cfAt((ua + ub) / 2, (ya + yb) / 2, (va + vb) / 2),
				color,
				material,
				{ Name = name }
			)
		end
	end
	-- The stairwell's hole, and the framing round it (0.26: a doubled board).
	local s = o.down
	local hu0, hu1, hv0, hv1 = math.huge, -math.huge, math.huge, -math.huge
	if s then
		if alongX then
			hu0, hu1, hv0, hv1 = s.x0 - 0.2, s.x1 + 0.2, s.z0 - 0.2, s.z1 + 0.2
		else
			hu0, hu1, hv0, hv1 = s.z0 - 0.2, s.z1 + 0.2, s.x0 - 0.2, s.x1 + 0.2
		end
	end
	local TRIM = 0.26
	-- (a board along u, or along v, left out where the hole and its framing are)
	local function alongU(va: number, vb: number, ya: number, color: Color3, name: string, ua: number, ub: number)
		if vb > hv0 - TRIM and va < hv1 + TRIM then
			box(ua, math.min(ub, hu0 - TRIM), ya, ceil, va, vb, color, M.Wood, name)
			box(math.max(ua, hu1 + TRIM), ub, ya, ceil, va, vb, color, M.Wood, name)
		else
			box(ua, ub, ya, ceil, va, vb, color, M.Wood, name)
		end
	end
	local function alongV(ua: number, ub: number, ya: number, color: Color3, name: string, va: number, vb: number)
		if ub > hu0 - TRIM and ua < hu1 + TRIM then
			box(ua, ub, ya, ceil, va, math.min(vb, hv0 - TRIM), color, M.Wood, name)
			box(ua, ub, ya, ceil, math.max(va, hv1 + TRIM), vb, color, M.Wood, name)
		else
			box(ua, ub, ya, ceil, va, vb, color, M.Wood, name)
		end
	end
	local RIM = 0.14
	local rimWood = dark(LUMBER, 0.14)
	local n = math.max(2, math.floor((v1 - v0) / 2.9 + 0.5))
	local gap = (v1 - v0) / n
	for i = 1, n do
		local v = v0 + gap * (i - 0.5)
		alongU(v - 0.13, v + 0.13, low, LUMBER, "Joist", u0 + RIM, u1 - RIM)
	end
	alongU(v0, v0 + RIM, low, rimWood, "Rim", u0, u1)
	alongU(v1 - RIM, v1, low, rimWood, "Rim", u0, u1)
	alongV(u0, u0 + RIM, low, rimWood, "Rim", v0 + RIM, v1 - RIM)
	alongV(u1 - RIM, u1, low, rimWood, "Rim", v0 + RIM, v1 - RIM)
	if s then
		local ua, ub = math.max(u0 + RIM, hu0 - TRIM), math.min(u1 - RIM, hu1 + TRIM)
		if hv0 - TRIM > v0 + RIM then
			box(ua, ub, low, ceil, hv0 - TRIM, hv0, rimWood, M.Wood, "Trimmer")
		end
		if hv1 + TRIM < v1 - RIM then
			box(ua, ub, low, ceil, hv1, hv1 + TRIM, rimWood, M.Wood, "Trimmer")
		end
		local va, vb = math.max(v0 + RIM, hv0), math.min(v1 - RIM, hv1)
		if hu0 - TRIM > u0 + RIM then
			box(hu0 - TRIM, hu0, low, ceil, va, vb, rimWood, M.Wood, "Trimmer")
		end
		if hu1 + TRIM < u1 - RIM then
			box(hu1, hu1 + TRIM, low, ceil, va, vb, rimWood, M.Wood, "Trimmer")
		end
	end

	-- The duct: across the joists, 3.6 off the inner wall on its roomier side, clear of the hole.
	local pu = (u0 + u1) / 2 - 3.6
	local toward = 1
	local bearing = o.walls[1]
	if bearing then
		pu = if alongX then bearing.a.X else bearing.a.Y
		toward = if u1 - pu >= pu - u0 then 1 else -1
	end
	local du = pu + toward * 3.6
	local da, db = v0 + 3, v1 - 3
	if s and du + 0.8 > hu0 - 0.5 and du - 0.8 < hu1 + 0.5 then
		if hv0 - v0 > v1 - hv1 then
			db = hv0 - 0.8
		else
			da = hv1 + 0.8
		end
	end
	if db - da > 4 and du - 0.8 > u0 + 2.6 and du + 0.8 < u1 - 2.6 then
		-- (galvanised sheet, painted on: as Metal it mirrored the dark room and read as a black beam)
		local sheet = Color3.fromRGB(178, 182, 186)
		local tin = dark(sheet, 0.14)
		box(du - 0.8, du + 0.8, low - 0.62, low - 0.02, da, db, sheet, SMOOTH, "Duct")
		local seams = math.max(2, math.floor((db - da) / 4 + 0.5))
		for i = 0, seams do
			local v = da + (db - da) * i / seams
			box(du - 0.84, du + 0.84, low - 0.66, low, v - 0.05, v + 0.05, tin, SMOOTH, "Seam")
		end
		-- (two branches off its far side, each up in a bay between two joists, to a boot at the floor)
		for _, k in { 0.25, 0.75 } do
			local bay = v0 + gap * math.floor((da + (db - da) * k - v0) / gap + 0.5)
			local far = du + toward * 3
			if far > u0 + 1 and far < u1 - 1 and (not s or bay < hv0 - 1 or bay > hv1 + 1) then
				rod(m, cfAt(du + toward * 1.9, low - 0.06, bay), 0.5, 2.2, "x", sheet, SMOOTH, "Branch")
				box(far - 0.3, far + 0.3, low + 0.1, ceil, bay - 0.4, bay + 0.4, tin, SMOOTH, "Boot")
			end
		end
	end

	-- The pipes: along the wall away from the stairs, inside the 0.4 behind a piece's back, to a
	-- drain stack in the corner further from the stairs.
	local farV = not s or (hv0 + hv1) / 2 < (v0 + v1) / 2
	local vw, sv = if farV then v1 else v0, if farV then -1 else 1
	local farU = not s or (hu0 + hu1) / 2 < (u0 + u1) / 2
	local uc, su = if farU then u1 else u0, if farU then -1 else 1
	local pa, pb = if farU then u0 + 0.5 else u0 + 0.9, if farU then u1 - 0.9 else u1 - 0.5
	rod(m, cfAt((pa + pb) / 2, floor + 6.3, vw + sv * 0.2), 0.22, pb - pa, "x", IRON, M.Metal, "GasPipe")
	for _, y in { 6.66, 6.92 } do
		rod(m, cfAt((pa + pb) / 2, floor + y, vw + sv * 0.14), 0.12, pb - pa, "x", COPPER, M.Metal, "WaterPipe")
	end
	local clips = math.max(2, math.floor((pb - pa) / 5))
	for i = 1, clips do
		local u = pa + (pb - pa) * (i - 0.5) / clips
		box(
			u - 0.05,
			u + 0.05,
			floor + 6.12,
			floor + 7.02,
			vw + sv * 0.02 - 0.02,
			vw + sv * 0.02 + 0.02,
			TIN,
			M.Metal,
			"Clip"
		)
	end
	local stack = cfAt(uc + su * 0.32, 0, vw + sv * 0.32)
	rod(m, stack * CFrame.new(0, (floor + ceil) / 2, 0), 0.42, ceil - floor, "y", IRON, M.Metal, "Stack")
	for _, y in { 2.6, 5.5 } do
		rod(m, stack * CFrame.new(0, floor + y, 0), 0.54, 0.14, "y", dark(IRON, 0.2), M.Metal, "Hub")
	end
	local out = cfAt(uc + su * 0.58, floor + 1.2, vw + sv * 0.32)
	rod(m, out, 0.36, 0.32, "x", IRON, M.Metal, "Cleanout")
	deco(
		m,
		Vector3.new(0.08, 0.2, 0.2),
		cfAt(uc + su * 0.78, floor + 1.2, vw + sv * 0.32),
		TIN,
		M.Metal,
		{ Name = "Plug" }
	)

	-- The inner wall's openings: a timber post each side and a header over them, on the wall's
	-- own ends (nothing stands within 0.5 of an opening).
	local timber = dark(LUMBER, 0.24)
	for _, wd in o.walls do
		local alongZ = math.abs(wd.a.X - wd.b.X) < 0.01
		local line = if alongZ then wd.a.X else wd.a.Y
		for _, op in wd.ops or {} do
			if op.kind == "arch" then
				local half = (op.w or 4) / 2
				local function piece(a0: number, a1: number, y0: number, y1: number, name: string)
					local size = if alongZ
						then Vector3.new(0.62, y1 - y0, a1 - a0)
						else Vector3.new(a1 - a0, y1 - y0, 0.62)
					local mid = (a0 + a1) / 2
					local at3 = if alongZ
						then Vector3.new(line, (y0 + y1) / 2, mid)
						else Vector3.new(mid, (y0 + y1) / 2, line)
					deco(m, size, frame * CFrame.new(at3), timber, M.Wood, { Name = name })
				end
				piece(op.c - half - 0.4, op.c - half, floor, low - 0.42, "Post")
				piece(op.c + half, op.c + half + 0.4, floor, low - 0.42, "Post")
				piece(op.c - half - 0.4, op.c + half + 0.4, low - 0.42, low, "Header")
			end
		end
	end

	-- The panel and the floor drain, by the stairs.
	if not s then
		return
	end
	local axisX = (s.axis or "x") == "x"
	local lo, hi = if axisX then s.x0 else s.z0, if axisX then s.x1 else s.z1
	local l0, l1 = if axisX then s.z0 else s.x0, if axisX then s.z1 else s.x1
	local w0, w1 = if axisX then o.z0 else o.x0, if axisX then o.z1 else o.x1
	local foot, head = if s.dir > 0 then lo else hi, if s.dir > 0 then hi else lo
	-- (a place in the house's frame: `a` along the flight, `l` across it)
	local function spot(a: number, y: number, l: number): Vector3
		return if axisX then Vector3.new(a, y, l) else Vector3.new(l, y, a)
	end
	local clear = foot - s.dir * 1.9
	local drain = frame * CFrame.new(spot(clear, floor, (l0 + l1) / 2))
	rod(m, drain * CFrame.new(0, 0.02, 0), 1.0, 0.04, "y", IRON, M.Metal, "Drain")
	rod(m, drain * CFrame.new(0, 0.03, 0), 0.76, 0.04, "y", dark(IRON, 0.35), M.Metal, "Grate")
	for _, x in { -0.2, 0, 0.2 } do
		trim(m, drain, x, 0.055, 0, 0.07, 0.01, 0.56, Color3.fromRGB(18, 18, 18), SMOOTH, "Slot")
	end
	-- (the mounting plane, and which way is out from it, across the flight)
	local a, l, side
	if l0 - w0 < 0.6 then
		a, l, side = clear, w0, 1
	elseif w1 - l1 < 0.6 then
		a, l, side = clear, w1, -1
	else
		side = if w1 - l1 >= l0 - w0 then 1 else -1
		a, l = head - s.dir * 1.0, if side > 0 then l1 + 0.09 else l0 - 0.09
	end
	local nx, nz = if axisX then 0 else side, if axisX then side else 0
	-- (the panel's own frame: on the plane at the floor, its front -Z out into the room)
	local pc = frame * CFrame.new(spot(a, floor, l)) * CFrame.Angles(0, math.atan2(-nx, -nz), 0)
	local grey = Color3.fromRGB(112, 118, 122)
	trim(m, pc, 0, 4.3, -0.15, 1.5, 2.2, 0.3, grey, M.Metal, "Panel")
	trim(m, pc, 0, 4.3, -0.32, 1.3, 2.0, 0.04, pale(grey, 0.14), M.Metal, "PanelDoor")
	trim(m, pc, 0.52, 4.3, -0.355, 0.07, 0.32, 0.04, IRON, M.Metal, "Latch")
	trim(m, pc, -0.3, 5.0, -0.345, 0.46, 0.3, 0.012, Color3.fromRGB(214, 180, 60), SMOOTH, "Label")
	for _, x in { -0.4, 0.1 } do
		rod(
			m,
			pc * CFrame.new(x, (5.4 + ceil - floor) / 2, -0.13),
			0.14,
			ceil - floor - 5.4,
			"y",
			TIN,
			M.Metal,
			"Conduit"
		)
	end
	rod(m, pc * CFrame.new(-0.5, 1.7, -0.13), 0.2, 3.0, "y", TIN, M.Metal, "Conduit")
	trim(m, pc, 1.3, 4.7, -0.1, 0.5, 0.5, 0.2, grey, M.Metal, "Box")
	rod(m, pc * CFrame.new(0.9, 4.7, -0.1), 0.1, 0.34, "x", TIN, M.Metal, "Conduit")
end

-- A garage's door, rolled up over its doorway (in place of the plain slab that hung there). `cf`
-- is the doorway's middle on the garage's floor, on the line of the front wall's inside face, +Z
-- into the garage; `w` the doorway's width between the side walls, `head` the height of the
-- doorway's head and `ceil` of the ceiling. A curtain of steel slats hangs 1.4 below the head as
-- the slab did, on a bottom bar with its seal, a lift handle and two slide bolts; over it the
-- roll in its hood between two end plates; down each side a guide; a hand chain. False (and
-- nothing built) when "garagedoor" is kept old.
function PropLooks.garageDoor(parent: Instance, cf: CFrame, w: number, head: number, ceil: number): boolean
	if not Looks.prop("garagedoor") then
		return false
	end
	local steel = Color3.fromRGB(190, 186, 176)
	local dim = dark(steel, 0.3)
	local wide = w - 0.5
	local z = 0.4 -- (the curtain's line: where the slab hung)
	local y0 = head - 1.4
	for i = 1, 4 do
		local y = y0 + 0.18 + 0.305 * (i - 0.5)
		local slat = if i % 2 == 0 then steel else dark(steel, 0.08)
		trim(parent, cf, 0, y, z + (if i % 2 == 0 then 0.03 else -0.03), wide, 0.3, 0.12, slat, M.Metal, "Slat")
	end
	trim(parent, cf, 0, y0 + 0.09, z, wide, 0.18, 0.3, dim, M.Metal, "BottomBar")
	trim(parent, cf, 0, y0 - 0.03, z, wide, 0.06, 0.2, Color3.fromRGB(28, 28, 30), SMOOTH, "Seal")
	trim(parent, cf, 0, y0 + 0.12, z + 0.2, 0.9, 0.1, 0.12, IRON, M.Metal, "Handle")
	for _, side in { -1, 1 } do
		trim(parent, cf, side * (wide / 2 - 0.9), y0 + 0.36, z + 0.1, 0.9, 0.08, 0.08, IRON, M.Metal, "Bolt")
		trim(parent, cf, side * (wide / 2 + 0.08), head / 2, z, 0.26, head, 0.36, dim, M.Metal, "Guide")
		trim(
			parent,
			cf,
			side * (wide / 2 + 0.06),
			(head + ceil) / 2,
			z + 0.25,
			0.1,
			ceil - head - 0.06,
			1.3,
			dim,
			M.Metal,
			"EndPlate"
		)
	end
	local roll = ceil - head - 0.14
	rod(parent, cf * CFrame.new(0, (head + ceil) / 2, z + 0.25), roll, wide, "x", dark(steel, 0.12), M.Metal, "Roll")
	local cx = wide / 2 - 0.7
	trim(parent, cf, cx, (head + ceil) / 2, z + 0.25 + roll / 2 + 0.12, 0.5, 0.5, 0.24, dim, M.Metal, "ChainBox")
	for _, x in { cx - 0.14, cx + 0.14 } do
		rod(
			parent,
			cf * CFrame.new(x, (head + ceil) / 2 - 2.2, z + 0.25 + roll / 2 + 0.12),
			0.04,
			4.0,
			"y",
			TIN,
			M.Metal,
			"Chain"
		)
	end
	return true
end

-- The stairs ---------------------------------------------------------------------------------------------------
-- Not furniture: Neighborhood/Houses calls these two where it builds a flight and the rails round
-- a stairwell. The kind "stairs" in Looks.OLD_PROPS keeps both as they were (a stack of bare
-- blocks, and a plank on edge for a rail).

local PAINT = Color3.fromRGB(226, 222, 212)
local JOINT = Color3.fromRGB(168, 164, 154) -- the shadow between two painted boards
local NOSE, LIP = 0.16, 0.22 -- a tread's overhang; how far the string stands over the nosings at the foot

-- The joinery on a flight of `n` solid blocks (Houses' `flight`: the blocks stay exactly as they
-- are, they're what is walked on, and nothing here collides): a nosing on every tread and a
-- painted riser under it, and down each side the flight is closed in, a painted panel under a
-- string board that follows the nosings, so the side of a staircase is no longer a stack of
-- blocks. `frame` is the house's; the flight runs over s.x0..s.x1 × s.z0..s.z1 from yBase up to
-- yTop, rising toward s.dir along s.axis. False (and nothing built) when "stairs" is kept old.
function PropLooks.flight(
	parent: Instance,
	frame: CFrame,
	s: { x0: number, x1: number, z0: number, z1: number, dir: number, axis: string? },
	yBase: number,
	yTop: number,
	n: number,
	color: Color3
): boolean
	if not Looks.prop("stairs") then
		return false
	end
	local axisX = (s.axis or "x") == "x"
	local lo, hi = if axisX then s.x0 else s.z0, if axisX then s.x1 else s.z1
	local wide = if axisX then s.z1 - s.z0 else s.x1 - s.x0
	local mid = if axisX then (s.z0 + s.z1) / 2 else (s.x0 + s.x1) / 2
	local foot = if s.dir > 0 then lo else hi
	local rise, run = (yTop - yBase) / n, (hi - lo) / n
	-- (the flight's own frame: x the way it climbs, y up from its foot, z across it)
	local f = if axisX
		then frame * CFrame.new(foot, yBase, mid) * CFrame.Angles(0, if s.dir > 0 then 0 else math.pi, 0)
		else frame * CFrame.new(mid, yBase, foot) * CFrame.Angles(0, -s.dir * math.pi / 2, 0)
	local wood = dark(color, 0.32)
	for i = 1, n do
		local u = (i - 1) * run
		trim(parent, f, u - NOSE / 2, i * rise - 0.06, 0, NOSE, 0.12, wide, wood, M.Wood, "Nosing")
		trim(parent, f, u - 0.02, (i - 0.5) * rise - 0.06, 0, 0.04, rise - 0.12, wide, PAINT, SMOOTH, "Riser")
	end
	local len = (n - 1) * run
	local base, tall = rise + LIP, (n - 1) * rise - LIP
	local slope = math.atan2(tall, len)
	for _, side in { -1, 1 } do
		local z = side * (wide / 2 + 0.04)
		trim(parent, f, len / 2, base / 2, z, len, base, 0.08, PAINT, SMOOTH, "StairPanel")
		ramp(parent, f * CFrame.new(len / 2, base + tall / 2, z), len, tall, 0.08, 1, PAINT, SMOOTH, "StairPanel")
		trim(parent, f, len + run / 2, n * rise / 2, z, run, n * rise, 0.08, PAINT, SMOOTH, "StairPanel")
		-- (the string: a board along the panel's sloping edge, proud of it)
		deco(
			parent,
			Vector3.new(math.sqrt(len * len + tall * tall), 0.62, 0.07),
			f * CFrame.new(len / 2, base + tall / 2 - 0.3, z + side * 0.06) * CFrame.Angles(0, 0, slope),
			wood,
			M.Wood,
			{ Name = "String" }
		)
		-- ("stairside": the closed side is boarded, not one flat sheet: a skirting along the floor
		-- and the joints of upright boards a stud apart, each up to the string over it)
		if Looks.prop("stairside") then
			local zb = z + side * 0.045
			trim(parent, f, (len + run) / 2, 0.21, z + side * 0.065, len + run, 0.42, 0.05, wood, M.Wood, "Skirting")
			local boards = math.max(1, math.floor(len + 0.5))
			for k = 0, boards do
				local u = len * k / boards
				local upTo = base + tall * (u / len) - 0.45
				if upTo > 0.6 then
					trim(parent, f, u, (0.42 + upTo) / 2, zb, 0.035, upTo - 0.42, 0.02, JOINT, SMOOTH, "BoardJoint")
				end
			end
			trim(
				parent,
				f,
				len + run - 0.02,
				(0.42 + n * rise) / 2,
				zb,
				0.035,
				n * rise - 0.42,
				0.02,
				JOINT,
				SMOOTH,
				"BoardJoint"
			)
		end
	end
	return true
end

-- (a corner two rails meet at gets one newel, whichever of them is built first)
local newels: { [Instance]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

-- A balustrade from (ax, az) to (bx, bz) of the building's frame, on a floor at `y`, as high as
-- the plank or low wall it replaces (3 studs; `o.h` another): a shoe on the floor, balusters, a
-- handrail, and a newel post with a cap at each end asked for (`postA`, `postB`: a corner's post
-- is built by one of the two rails that meet there). One Model, so it goes as one piece
-- (Career/Demolish); all of it collides, as the plank did, but what stood behind a plank is seen
-- between the balusters. `o` (a landmark's, LandmarkKit's `Kit.rail`): `h`; `style` "turned"
-- (round painted balusters and a ball on each newel, the mansion's), "iron" (thin dark bars, a
-- concrete stairwell's) or "worn" (bare old wood, a baluster gone here and there: the abandoned
-- house's); `once`: no second newel where one already stands. Nil when "stairs" is kept old.
function PropLooks.rail(
	parent: Instance,
	frame: CFrame,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	y: number,
	color: Color3,
	postA: boolean,
	postB: boolean,
	o: { h: number?, style: string?, once: boolean? }?
): Model?
	if not Looks.prop("stairs") then
		return nil
	end
	local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	if len < 0.5 then
		return nil
	end
	local h = if o and o.h then o.h else 3
	local style = if o then o.style else nil
	-- (the rail's own frame: x along it from its middle, y up from the floor)
	local a, b = frame * Vector3.new(ax, y, az), frame * Vector3.new(bx, y, bz)
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
	local m = Parts.model("Rail", parent)
	m:SetAttribute("PropLook", "build")
	local wood = dark(color, 0.2)
	local shoe = solid(m, cf, 0, 0.08, 0, len, 0.16, 0.3, wood, M.Wood, "Shoe")
	shoe.CastShadow = false
	m.PrimaryPart = shoe
	solid(m, cf, 0, h - 0.11, 0, len, 0.22, 0.38, wood, M.Wood, "Handrail")
	local tall = h - 0.38
	local step = if style == "iron" then 0.6 else 0.72
	local count = math.max(1, math.floor(len / step))
	local gap = len / count
	local dice = if style == "worn" then Parts.own(cf) else nil
	for i = 1, count do
		local x = -len / 2 + gap * (i - 0.5)
		if dice and dice:NextNumber() < 0.16 then
			continue -- (gone)
		elseif style == "turned" then
			local p = rod(m, at(cf, x, 0.16 + tall / 2, 0), 0.2, tall, "y", PAINT, SMOOTH, "Baluster")
			p.CanCollide = true
			p.CanQuery = true
			rod(m, at(cf, x, 0.16 + tall * 0.3, 0), 0.3, 0.3, "y", PAINT, SMOOTH, "Turning")
		elseif style == "iron" then
			slim(m, cf, x, 0.16 + tall / 2, 0, 0.1, tall, 0.1, Color3.fromRGB(46, 46, 48), M.Metal, "Baluster")
		else
			local c = if style == "worn" then color else PAINT
			slim(
				m,
				cf,
				x,
				0.16 + tall / 2,
				0,
				0.15,
				tall,
				0.15,
				c,
				if style == "worn" then M.Wood else SMOOTH,
				"Baluster"
			)
		end
	end
	local seen = newels[parent]
	if not seen then
		seen = {}
		newels[parent] = seen
	end
	for _, e in { { postA, -len / 2 }, { postB, len / 2 } } do
		if e[1] then
			local at3 = cf * Vector3.new(e[2] :: number, 0, 0)
			local key = string.format("%.1f %.1f %.1f", at3.X, at3.Y, at3.Z)
			if o and o.once and seen[key] then
				continue
			end
			seen[key] = true
			solid(m, cf, e[2] :: number, (h + 0.2) / 2, 0, 0.36, h + 0.2, 0.36, wood, M.Wood, "Newel")
			trim(m, cf, e[2] :: number, h + 0.26, 0, 0.48, 0.12, 0.48, wood, M.Wood, "Cap")
			if style == "turned" then
				deco(m, Vector3.new(0.44, 0.44, 0.44), at(cf, e[2] :: number, h + 0.5, 0), wood, M.Wood, {
					Name = "Ball",
					Shape = Enum.PartType.Ball,
				})
			end
		end
	end
	return m
end

-- The joinery on a landmark's flight (LandmarkKit's `Kit.stairs`: `n` blocks, each two rises
-- deep or built down to the floor; they stay exactly as they are, and nothing here collides).
-- `f` is the flight's own frame: x the way it climbs, y up from its foot, z across it. A nosing
-- on every tread that's there (`skip`: the ones that aren't), round and of the step's own stuff
-- on wood and stone, a dark metal edge on concrete; and along each side a string board on the
-- nosings' line, standing a little over them, a steel one on concrete (`kerb`: how thick,
-- outward from the steps' ends; the mansion's is a kerb its balusters stand on). False (nothing
-- built) when "stairs" is kept old.
function PropLooks.steps(
	parent: Instance,
	f: CFrame,
	n: number,
	rise: number,
	run: number,
	wide: number,
	color: Color3,
	material: Enum.Material,
	skip: { [number]: boolean }?,
	kerb: number?
): boolean
	if not Looks.prop("stairs") then
		return false
	end
	local concrete = material == M.Concrete
	local wooden = material == M.Wood or material == M.WoodPlanks
	local nose = if concrete then dark(color, 0.45) elseif wooden then dark(color, 0.28) else pale(color, 0.12)
	for i = 1, n do
		if not (skip and skip[i]) then
			local u = (i - 1) * run
			if concrete then
				trim(parent, f, u + 0.1, i * rise - 0.04, 0, 0.3, 0.1, wide - 0.16, nose, M.Metal, "Nosing")
			else
				rod(parent, f * CFrame.new(u, i * rise - 0.09, 0), 0.18, wide - 0.16, "z", nose, material, "Nosing")
			end
		end
	end
	local len = (n - 1) * run
	local slope = math.atan2(rise, run)
	local deep = math.min(1.4, (rise + LIP) / math.cos(slope) * 0.98, run / math.sin(slope))
	-- (the middle of the board's top edge, LIP over the nosings' line; its own middle is half
	-- its depth square down from there)
	local mx, my = len / 2, rise * (n - 1) / 2 + rise + LIP
	local cx, cy = mx + deep / 2 * math.sin(slope), my - deep / 2 * math.cos(slope)
	local thick = kerb or 0.1
	local board = if concrete then Color3.fromRGB(70, 72, 76) elseif wooden then dark(color, 0.3) else pale(color, 0.06)
	for _, side in { -1, 1 } do
		deco(
			parent,
			Vector3.new(len / math.cos(slope), deep, thick),
			f * CFrame.new(cx, cy, side * (wide / 2 - 0.08 + thick / 2)) * CFrame.Angles(0, 0, slope),
			board,
			if concrete then M.Metal else material,
			{ Name = "String" }
		)
	end
	return true
end

-- The balusters under a raked handrail (the mansion's grand stair, whose banisters hung in the
-- air): one on every step, from the string's top up to the rail, and a newel with a ball at the
-- foot. `f` as `steps`' but on the rail's own line; `h`: how high the rail's middle is over the
-- foot's floor at the flight's foot. Nothing here collides (the banister never did). False when
-- "stairs" is kept old.
function PropLooks.banister(
	parent: Instance,
	f: CFrame,
	n: number,
	rise: number,
	run: number,
	h: number,
	color: Color3
): boolean
	if not Looks.prop("stairs") then
		return false
	end
	local slope = rise / run
	for i = 1, n - 1 do
		local u = (i - 0.5) * run
		local y0 = slope * u + rise + LIP
		local y1 = h + slope * u - 0.17
		if y1 - y0 > 0.4 then
			rod(parent, f * CFrame.new(u, (y0 + y1) / 2, 0), 0.2, y1 - y0, "y", PAINT, SMOOTH, "Baluster")
			rod(parent, f * CFrame.new(u, y0 + (y1 - y0) * 0.3, 0), 0.3, 0.3, "y", PAINT, SMOOTH, "Turning")
		end
	end
	local wood = dark(color, 0.2)
	trim(parent, f, -0.3, (h + 0.5) / 2, 0, 0.5, h + 0.5, 0.5, wood, M.Wood, "Newel")
	trim(parent, f, -0.3, h + 0.56, 0, 0.64, 0.12, 0.64, wood, M.Wood, "Cap")
	deco(parent, Vector3.new(0.56, 0.56, 0.56), f * CFrame.new(-0.3, h + 0.88, 0), wood, M.Wood, {
		Name = "Ball",
		Shape = Enum.PartType.Ball,
	})
	return true
end

-- (Neighborhood/ShopLooks builds the shops' fixtures with the same parts)
PropLooks.tools = {
	at = at,
	dark = dark,
	pale = pale,
	solid = solid,
	slim = slim,
	trim = trim,
	rod = rod,
	ramp = ramp,
	post = post,
	item = item,
}

-- Install ------------------------------------------------------------------------------------------------------

-- Each kind of `B` (Furniture's builders) that has a look here and isn't kept old wears it: the
-- look is handed the builder it replaces. Furniture.luau calls this once, before it wraps its
-- builders for the loot's marks.
function PropLooks.install(B: { [string]: Builder })
	if not Looks.NEW_HOUSE_PROPS then
		return
	end
	for kind, look in NEW do
		local old = B[kind]
		if old and Looks.prop(kind) then
			B[kind] = function(p, cf, rng, o)
				return look(old, p, cf, rng, o or {})
			end
		end
	end
end

return PropLooks
