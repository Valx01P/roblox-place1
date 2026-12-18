-- ModuleScript → Server.Nights.Career.Neighborhood.RoomLooks
-- The last plain pieces indoors (2026-12-18, the props' third pass). The owner: "just props /
-- decor / furniture outside or inside these buildings, we dont want just simple 3d shapes
-- everywhere of cylinders, spheres or squares". Here: the abandoned house's rooms and cellar,
-- the police station's small pieces indoors and its windsock, the apartments' lobby.
--
-- THE SWITCH is Shared.CareerLooks' NEW_HOUSE_PROPS; each piece here has an id of its own in its
-- OLD_PROPS, and a piece kept old is the boxes its own file lays (every function here answers
-- false or nil then, and builds nothing).
--
-- The rules are Neighborhood/PropLooks' (its head): the old build's footprint and loot spots,
-- the same draws from the building's dice (the caller draws them, as it always did, and hands
-- the colours over; what a piece varies by itself is drawn from Parts.own), one untagged Model
-- a piece (attr PropLook), its PrimaryPart its body, nothing invisible in it. Nothing here
-- collides outside the box the old build's colliding parts filled.
--
-- Three ways a piece is made:
--   • a generated mesh already in the store (ServerStorage.CreatorStore.Props: the dining
--     chair, the dining table, the sideboard), made to the old piece's size and tinted down to
--     the old house's wood;
--   • a stocked model nothing else used (CreatorStore's SheetedFurniture, Bookcase, Crib,
--     RockingHorse, BookPile), cloned bare and aged: a dust sheet's and a bookcase's own picture
--     is taken off, so the sheet is the old sheet's colour and the wood the old wood's;
--   • a finer build from parts, where the piece is made to the house (the fireplace, the cell).
-- Without its template a piece answers false too: a place whose store wasn't stocked is
-- furnished as it was.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.CareerLooks)
local Parts = require(script.Parent.Parts)
local PropLooks = require(script.Parent.PropLooks)

local M = Parts.M
local T = PropLooks.tools
local at, dark, pale, solid, trim, rod, item = T.at, T.dark, T.pale, T.solid, T.trim, T.rod, T.item
local deco = Parts.deco

local RoomLooks = {}

local IRON = Color3.fromRGB(44, 42, 40)
local RUST = Color3.fromRGB(58, 54, 50)
local BRASS = Color3.fromRGB(150, 122, 70) -- (tarnished)
local SOOT = Color3.fromRGB(26, 24, 23)
local LEATHER = Color3.fromRGB(58, 44, 36)
local IVORY = Color3.fromRGB(196, 188, 164)
local THREAD = Color3.fromRGB(226, 226, 220)
local SMOOTH = M.SmoothPlastic
-- (Fabric is drawn as a dark knit: a dust sheet is the speckled grey of old plaster dust)
local SHEET = M.Concrete

-- An upright round part that stops a body, its middle on `cf`: as the old build's posts and
-- bars were, it can be touched and throws a shadow.
local function post(
	m: Instance,
	cf: CFrame,
	d: number,
	len: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	local p = T.post(m, cf, d, len, color, material, name)
	p.CanTouch = true
	p.CastShadow = true
	return p
end

local function piece(name: string, parent: Instance): Model
	local m = Parts.model(name, parent)
	m:SetAttribute("PropLook", "build")
	return m
end

local function ball(m: Instance, cf: CFrame, d: number, color: Color3, material: Enum.Material, name: string): Part
	return deco(m, Vector3.new(d, d, d), cf, color, material, { Name = name, Shape = Enum.PartType.Ball })
end

-- A square bar `w` thick from a to b: a detail.
local function strut(
	m: Instance,
	a: Vector3,
	b: Vector3,
	w: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	local d = b - a
	local up = if math.abs(d.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	return deco(m, Vector3.new(w, w, d.Magnitude), CFrame.lookAt((a + b) / 2, b, up), color, material, { Name = name })
end

-- A round bar `d` thick from a to b: a detail.
local function tube(
	m: Instance,
	a: Vector3,
	b: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	local up = if math.abs((b - a).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.pi / 2, 0)
	local p = deco(m, Vector3.new((b - a).Magnitude, d, d), cf, color, material, { Name = name })
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- The stocked models ---------------------------------------------------------------------------------------

local KEEP = { SurfaceAppearance = true, Texture = true, Decal = true }

local function untag(x: Instance)
	for _, tag in CollectionService:GetTags(x) do
		CollectionService:RemoveTag(x, tag)
	end
end

-- A copy of `from` (a part of a stocked model) with nothing in it but its own look: no script,
-- sound, weld, tag or note. Anchored; not yet anywhere.
local function bare(from: BasePart): BasePart
	local c = from:Clone()
	untag(c)
	for _, k in c:GetDescendants() do
		if not KEEP[k.ClassName] then
			k:Destroy()
		end
	end
	for k in c:GetAttributes() do
		c:SetAttribute(k, nil)
	end
	c.Anchored = true
	return c
end

-- The first part of ServerStorage.CreatorStore's `path` that `pick` takes (any, without it).
local function stockPart(path: string, pick: ((BasePart) -> boolean)?): BasePart?
	local t = Parts.template(path)
	if not t then
		return nil
	end
	for _, d in if t:IsA("BasePart") then { t :: Instance } else t:GetDescendants() do
		if d:IsA("BasePart") and (not pick or pick(d)) then
			return d
		end
	end
	return nil
end

local function detail(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

-- Every part of the stocked model `path` set into `m` as it lies in its own model, `k` times the
-- size, the middle of the model's foot on `cf`: details (a heap of books). Nil without it.
local function heap(path: string, m: Model, cf: CFrame, k: number): BasePart?
	local t = Parts.template(path)
	if not t or not t:IsA("Model") then
		return nil
	end
	local box, size = t:GetBoundingBox()
	local biggest: BasePart? = nil
	for _, d in t:GetDescendants() do
		if d:IsA("BasePart") then
			local c = bare(d)
			local r = box:ToObjectSpace(d.CFrame)
			c.Size = d.Size * k
			c.CFrame = cf * CFrame.new(0, size.Y * k / 2, 0) * (r.Rotation + r.Position * k)
			detail(c)
			c.Name = "Book"
			c.Parent = m
			if not biggest or c.Size.Magnitude > biggest.Size.Magnitude then
				biggest = c
			end
		end
	end
	return biggest
end

-- A generated mesh's wood taken down to the old house's: `col` is what the old build drew round
-- `base` (Parts.jitter), so a piece is as much lighter or darker than its neighbour as it was.
local function aged(mesh: Instance?, col: Color3, base: Color3)
	local sa = mesh and mesh:FindFirstChildWhichIsA("SurfaceAppearance", true)
	if sa then
		local k = math.clamp((col.R + col.G + col.B) / math.max(base.R + base.G + base.B, 0.01), 0.75, 1.25)
		sa.Color = Color3.new(math.min(0.45 * k, 1), math.min(0.375 * k, 1), math.min(0.32 * k, 1))
	end
end

local function topOf(id: string, default: number): number
	local t = Parts.template("Props/" .. id)
	local v = t and t:GetAttribute("Top1")
	return if typeof(v) == "number" then v else default
end

-- The abandoned house ------------------------------------------------------------------------------------

-- "ruinchair": a ladder-back chair gone dark, its base centre on `cf` (which lays a fallen one
-- on its back, as the old one's did). Kept old: a seat, a back and two side boards.
function RoomLooks.chair(parent: Instance, cf: CFrame, col: Color3, base: Color3): boolean
	if not (Looks.prop("ruinchair") and PropLooks.has("Chair")) then
		return false
	end
	local m = piece("Chair", parent)
	local mesh = item("Chair", m, cf, nil, true)
	m.PrimaryPart = mesh
	aged(mesh, col, base)
	return true
end

-- "ruintable": a plank table on turned legs, `w` by `d`, its top `h` up (where the old slab's
-- was: what stood on it still does). Kept old: a slab on slab or stick legs. Answers its Model
-- (for what a table has under it: RoomLooks.treadle).
function RoomLooks.table(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	col: Color3,
	base: Color3,
	name: string?
): Model?
	if not (Looks.prop("ruintable") and PropLooks.has("DiningTable")) then
		return nil
	end
	local m = piece(name or "Table", parent)
	local mesh = item("DiningTable", m, cf, Vector3.new(w / 6, h / topOf("DiningTable", 2.674), d / 3.6), true)
	m.PrimaryPart = mesh
	aged(mesh, col, base)
	return m
end

-- What makes a table a sewing table: the iron treadle under it, its flywheel and the rod
-- between them, a drawer under the top. Details of the table's Model `m`.
function RoomLooks.treadle(m: Model, cf: CFrame, w: number, d: number, h: number, col: Color3)
	local iron = M.CorrodedMetal
	local wx = w / 2 - 0.5
	trim(m, cf * CFrame.Angles(0.16, 0, 0), 0, 0.42, 0, 1.2, 0.06, 0.85, RUST, iron, "Treadle")
	for _, z in { -0.3, 0.3 } do
		trim(m, cf * CFrame.Angles(0.16, 0, 0), 0, 0.46, z, 1.1, 0.03, 0.05, IRON, iron, "Rib")
	end
	rod(m, at(cf, 0, 0.4, 0), 0.07, w - 0.5, "x", IRON, M.Metal, "Pivot")
	rod(m, at(cf, wx, 1.2, 0.15), 1.1, 0.07, "x", RUST, iron, "Flywheel")
	rod(m, at(cf, wx, 1.2, 0.15), 0.8, 0.09, "x", SOOT, SMOOTH, "Well")
	rod(m, at(cf, wx, 1.2, 0.15), 0.24, 0.16, "x", IRON, M.Metal, "Hub")
	for k = 0, 2 do
		trim(
			m,
			at(cf, wx, 1.2, 0.15) * CFrame.Angles(k * math.pi / 3 + 0.3, 0, 0),
			0,
			0,
			0,
			0.1,
			0.06,
			0.84,
			RUST,
			iron,
			"Spoke"
		)
	end
	local function p(x: number, y: number, z: number): Vector3
		return (cf * CFrame.new(x, y, z)).Position
	end
	strut(m, p(wx - 0.12, 0.5, 0.36), p(wx - 0.12, 1.45, 0.4), 0.05, IRON, M.Metal, "Pitman")
	trim(m, cf, -w / 2 + 0.85, h - 0.42, 0, 1.0, 0.3, d - 0.16, dark(col, 0.15), M.Wood, "Drawer")
	ball(m, at(cf, -w / 2 + 0.85, h - 0.42, -(d - 0.16) / 2 - 0.05), 0.12, BRASS, M.Metal, "Knob")
end

-- "ruinsideboard": the dining room's sideboard, dark and dull, on the old box. Kept old: a box.
function RoomLooks.sideboard(parent: Instance, cf: CFrame, w: number, d: number, h: number, col: Color3): boolean
	if not (Looks.prop("ruinsideboard") and PropLooks.has("Sideboard")) then
		return false
	end
	local m = piece("Sideboard", parent)
	local mesh = item("Sideboard", m, cf, Vector3.new(w / 5, h / topOf("Sideboard", 3), d / 2.04), true)
	m.PrimaryPart = mesh
	aged(mesh, col, col)
	return true
end

-- A dust sheet's cloth: the stocked draped sheet without its picture, `size` (its own x long, z
-- deep), the middle of its foot on `cf`. A detail: what stops a body is the furniture under it.
local function drape(m: Model, cf: CFrame, size: Vector3, col: Color3)
	local from = stockPart("Career/SheetedFurniture")
	if not from then
		return
	end
	local mesh = bare(from)
	mesh.Name = "Drape"
	if mesh:IsA("MeshPart") then
		mesh.TextureID = ""
	end
	mesh.Color = col
	mesh.Material = SHEET
	mesh.Size = size
	mesh.CFrame = cf * CFrame.new(0, size.Y / 2, 0)
	mesh.CanCollide = false
	mesh.CanQuery = false
	mesh.CanTouch = false
	mesh.Parent = m
end

-- A block `x` across and `z` deep, its middle at (cx, cz) of the frame `f`, made smaller till it
-- stands inside the box `sx` by `sz` on `cf`: what it comes to.
local function within(
	cf: CFrame,
	sx: number,
	sz: number,
	f: CFrame,
	cx: number,
	cz: number,
	x: number,
	z: number
): (number, number)
	for _ = 1, 40 do
		local inside = true
		for _, s in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			local p = cf:PointToObjectSpace(f * Vector3.new(cx + s[1] * x / 2, 0, cz + s[2] * z / 2))
			if math.abs(p.X) > sx / 2 or math.abs(p.Z) > sz / 2 then
				inside = false
				break
			end
		end
		if inside then
			break
		end
		x *= 0.95
		z *= 0.95
	end
	return x, z
end

-- "dustsheet": a sheet thrown over a piece of furniture, on the old box (`sx` by `sz`, `h` high).
--   • `lump` (the old lump's two draws: a shift, a turn): a seat is under it. The cloth is the
--     whole shape: it falls from a back, over a seat, and lies on the floor round it. `face`
--     turns the seat (its back is the cloth's own +Z). What stops a body is three blocks inside
--     the cloth (the foot, the seat, the back), inside the old box.
--   • none: a table or a console, and loot stands on it: the old box, as flat on top and as
--     high as it was, with the cloth falling round it both ways. `off` moves the cloth off a wall.
-- Kept old: a box with a skirt and a lump.
function RoomLooks.sheet(
	parent: Instance,
	cf: CFrame,
	sx: number,
	sz: number,
	h: number,
	col: Color3,
	lump: { number }?,
	face: number?,
	off: Vector3?
): boolean
	if not (Looks.prop("dustsheet") and stockPart("Career/SheetedFurniture")) then
		return false
	end
	local m = piece("Sheet", parent)
	local yaw = face or 0
	local f = cf * CFrame.new(off or Vector3.zero)
	if lump then
		local quarter = math.abs(math.sin(yaw)) > 0.7
		local long, deep = if quarter then sz else sx, if quarter then sx else sz
		local mx, mh, mz = long + 1.4, h + 0.2, deep + 1.4
		f = f * CFrame.Angles(0, yaw + lump[2], 0) * CFrame.new(lump[1], 0, 0)
		drape(m, f, Vector3.new(mx, mh, mz), col)
		-- (measured on the cloth: how far in it is this high everywhere; and no block leaves the
		-- old box, however the seat is turned)
		for i, k in { { 0, 0.66, 0.24, 0.44 }, { 0.027, 0.62, 0.54, 0.32 }, { 0.09, 0.48, 0.79, 0.17 } } do
			local x, z = within(cf, sx, sz, f, 0, k[1] * mz, k[2] * mx, k[4] * mz)
			local block = solid(m, f, 0, k[3] * mh / 2, k[1] * mz, x, k[3] * mh, z, col, SHEET, "Sheet")
			if i == 2 then
				m.PrimaryPart = block
			end
		end
	else
		m.PrimaryPart = solid(m, cf, 0, h / 2, 0, sx, h, sz, col, SHEET, "Sheet")
		-- (the cloth falls away from the top's edges: a slope down each side, a hip at each corner)
		local t = 0.22
		local off4 = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Name = "Fall" }
		for k = 0, 3 do
			local turn = cf * CFrame.Angles(0, k * math.pi / 2, 0)
			local across, out = if k % 2 == 0 then sx else sz, if k % 2 == 0 then sz else sx
			Parts.wedge(m, Vector3.new(across, h, t), turn * CFrame.new(0, h / 2, -(out / 2 + t / 2)), col, SHEET, off4)
			local hip = Instance.new("CornerWedgePart")
			hip.Name = "Fall"
			hip.Anchored = true
			hip.Size = Vector3.new(t, h, t)
			-- (its peak is over its own +X, -Z corner: turned to the box's corner)
			hip.CFrame = turn * CFrame.new(across / 2 + t / 2, h / 2, -(out / 2 + t / 2)) * CFrame.Angles(0, math.pi, 0)
			hip.Color = col
			hip.Material = SHEET
			detail(hip)
			hip.Parent = m
		end
		-- (and hangs in folds down each side: round ones, of unequal depth, one at each corner)
		local rng = Parts.own(cf)
		for k = 0, 3 do
			local turn = cf * CFrame.Angles(0, k * math.pi / 2, 0)
			local across, out = if k % 2 == 0 then sx else sz, if k % 2 == 0 then sz else sx
			local n = math.max(2, math.floor(across / 0.75 + 0.5))
			for i = 0, n - 1 do
				local d = rng:NextNumber(0.26, 0.5)
				local u = (i + 0.5 + rng:NextNumber(-0.22, 0.22)) / n - 0.5
				local fold = turn * CFrame.new(u * across, (h - 0.03) / 2, -(out / 2 + rng:NextNumber(0, 0.06)))
				rod(m, fold, d, h - 0.03, "y", col, SHEET, "Fold")
			end
			rod(m, turn * CFrame.new(across / 2, (h - 0.03) / 2, -out / 2), 0.4, h - 0.03, "y", col, SHEET, "Fold")
		end
		drape(m, f, Vector3.new(sx + 2, h * 0.96, sz + 1.4), col)
		drape(m, f * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(sz + 2, h * 0.96, sx + 1.4), col)
	end
	return true
end

-- "trunk": an old travelling trunk on the old chest's box, its front -Z: slats, a lid's seam,
-- iron straps with their buckles, corner irons, a hasp and a lock, a leather handle on each end
-- (one hanging by a mount, here and there). The old straps stand where they did, and as proud
-- of the lid: what lies on the lid lies on them. Kept old: a box and two straps.
function RoomLooks.trunk(parent: Instance, cf: CFrame, w: number, d: number, h: number, col: Color3): boolean
	if not Looks.prop("trunk") then
		return false
	end
	local rng = Parts.own(cf)
	local m = piece("Chest", parent)
	m.PrimaryPart = solid(m, cf, 0, h / 2, 0, w, h, d, col, M.Wood, "Chest")
	local seam = h * 0.68
	local slat = pale(col, 0.1)
	local fz = d / 2
	trim(m, cf, 0, 0.08, 0, w + 0.12, 0.16, d + 0.12, dark(col, 0.3), M.Wood, "Plinth")
	trim(m, cf, 0, seam, 0, w + 0.03, 0.05, d + 0.03, dark(col, 0.6), M.Wood, "Seam")
	for _, s in { -1, 1 } do
		for _, y in { 0.42, seam - 0.3, seam + 0.32 } do
			trim(m, cf, 0, y, s * (fz + 0.02), w, 0.18, 0.04, slat, M.Wood, "Slat")
		end
		trim(m, cf, 0, h + 0.012, s * d * 0.3, w, 0.024, 0.2, slat, M.Wood, "Slat")
	end
	for _, s in { -1, 1 } do
		local x = s * w * 0.3
		trim(m, cf, x, (h + 0.03) / 2, 0, 0.24, h + 0.03, d + 0.06, IRON, M.CorrodedMetal, "Strap")
		trim(m, cf, x, seam - 0.16, -(fz + 0.06), 0.34, 0.36, 0.05, BRASS, M.Metal, "Buckle")
		trim(m, cf, x, seam - 0.16, -(fz + 0.09), 0.1, 0.2, 0.03, IRON, M.Metal, "Tongue")
		for _, y in { 0.3, h - 0.25 } do
			rod(m, at(cf, x, y, -(fz + 0.04)), 0.09, 0.04, "z", BRASS, M.Metal, "Stud")
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			for _, y in { 0.17, h - 0.13 } do
				trim(m, cf, sx * (w / 2 - 0.13), y, sz * (fz - 0.13), 0.3, 0.3, 0.3, IRON, M.CorrodedMetal, "Corner")
			end
		end
	end
	trim(m, cf, 0, seam + 0.12, -(fz + 0.04), 0.3, 0.44, 0.05, BRASS, M.Metal, "Hasp")
	trim(m, cf, 0, seam - 0.3, -(fz + 0.07), 0.44, 0.4, 0.1, BRASS, M.Metal, "Lock")
	trim(m, cf, 0, seam - 0.32, -(fz + 0.125), 0.07, 0.14, 0.02, SOOT, SMOOTH, "Keyway")
	for _, s in { -1, 1 } do
		local x = s * (w / 2 + 0.05)
		for _, z in { -0.34, 0.34 } do
			trim(m, cf, x, h * 0.55, z, 0.1, 0.2, 0.14, IRON, M.Metal, "Mount")
		end
		if rng:NextNumber() < 0.3 then
			rod(m, at(cf, x + s * 0.06, h * 0.55 - 0.3, 0.34), 0.1, 0.62, "y", LEATHER, SMOOTH, "Handle")
		else
			rod(m, at(cf, x + s * 0.08, h * 0.55 - 0.05, 0), 0.1, 0.7, "z", LEATHER, SMOOTH, "Handle")
		end
	end
	return true
end

-- "longcaseclock": the parlor's clock, its foot on `cf`, its face -Z, in the old box (`w` by
-- `d`, `h` high): a base, a narrower waist whose door hangs open on a stopped pendulum, a hood
-- with a round dial (marks, no numerals: the hands stopped), columns, a cornice and finials.
-- Kept old: a box with a pale square on it.
function RoomLooks.clock(parent: Instance, cf: CFrame, w: number, d: number, h: number, col: Color3): boolean
	if not Looks.prop("longcaseclock") then
		return false
	end
	local m = piece("Clock", parent)
	local fz = d / 2
	local baseH, hoodH = 1.5, 1.9
	local waistH = h - baseH - hoodH - 0.2
	local y1 = baseH + waistH -- the hood's foot
	local shade = dark(col, 0.25)
	solid(m, cf, 0, baseH / 2, 0, w, baseH, d, col, M.Wood, "Clock")
	trim(m, cf, 0, 0.13, 0, w + 0.12, 0.26, d + 0.1, shade, M.Wood, "Plinth")
	trim(m, cf, 0, baseH * 0.56, -(fz + 0.02), w - 0.5, baseH - 0.6, 0.04, shade, M.Wood, "Panel")
	m.PrimaryPart = solid(m, cf, 0, baseH + waistH / 2, 0, w - 0.5, waistH, d - 0.3, col, M.Wood, "Clock")
	for _, y in { baseH + 0.07, y1 - 0.07 } do
		trim(m, cf, 0, y, 0, w - 0.26, 0.14, d - 0.12, shade, M.Wood, "Mould")
	end
	-- (the waist's door stands a little open on its hinges: the case is dark inside)
	local wz = (d - 0.3) / 2
	trim(m, cf, 0, baseH + waistH / 2, -(wz + 0.005), w - 0.9, waistH - 0.5, 0.01, SOOT, SMOOTH, "Dark")
	local hinge = cf * CFrame.new(-(w - 0.9) / 2, baseH + waistH / 2, -(wz + 0.03)) * CFrame.Angles(0, 0.5, 0)
	local dw = w - 0.9
	trim(m, hinge, dw / 2, 0, 0, dw, waistH - 0.5, 0.05, pale(col, 0.06), M.Wood, "Door")
	rod(m, at(hinge, dw / 2, -0.2, -0.03), 0.52, 0.03, "z", BRASS, M.Metal, "Rim")
	rod(m, at(hinge, dw / 2, -0.2, -0.04), 0.42, 0.03, "z", Color3.fromRGB(40, 46, 48), M.Glass, "Lenticle")
	ball(m, at(hinge, dw - 0.1, 0.5, -0.07), 0.1, BRASS, M.Metal, "Knob")
	trim(m, cf, 0.05, baseH + waistH * 0.62, -(wz + 0.02), 0.04, waistH * 0.6, 0.02, BRASS, M.Metal, "Pendulum")
	rod(m, at(cf, 0.05, baseH + waistH * 0.3, -(wz + 0.03)), 0.34, 0.04, "z", BRASS, M.Metal, "Bob")
	solid(m, cf, 0, y1 + hoodH / 2, 0, w, hoodH, d, col, M.Wood, "Clock")
	trim(m, cf, 0, y1 + hoodH + 0.08, 0, w + 0.16, 0.16, d + 0.12, shade, M.Wood, "Cornice")
	trim(m, cf, 0, y1 + 0.06, 0, w + 0.1, 0.12, d + 0.08, shade, M.Wood, "Mould")
	local cy = y1 + hoodH / 2 - 0.02
	local face = at(cf, 0, cy, -(fz + 0.02))
	trim(m, face, 0, 0, 0, w - 0.44, hoodH - 0.5, 0.03, shade, M.Wood, "DialBoard")
	rod(m, at(face, 0, 0, -0.03), 1.12, 0.03, "z", BRASS, M.Metal, "Bezel")
	rod(m, at(face, 0, 0, -0.045), 0.98, 0.03, "z", IVORY, SMOOTH, "Dial")
	for k = 0, 11 do
		local a = k * math.pi / 6
		local long = if k % 3 == 0 then 0.12 else 0.07
		trim(
			m,
			at(face, math.sin(a) * 0.4, math.cos(a) * 0.4, -0.063) * CFrame.Angles(0, 0, -a),
			0,
			0,
			0,
			0.03,
			long,
			0.01,
			SOOT,
			SMOOTH,
			"Mark"
		)
	end
	trim(m, at(face, 0, 0, -0.066) * CFrame.Angles(0, 0, 1.0), 0, 0.12, 0, 0.045, 0.3, 0.012, SOOT, SMOOTH, "Hand")
	trim(m, at(face, 0, 0, -0.07) * CFrame.Angles(0, 0, -2.2), 0, 0.17, 0, 0.03, 0.42, 0.012, SOOT, SMOOTH, "Hand")
	rod(m, at(face, 0, 0, -0.075), 0.08, 0.03, "z", BRASS, M.Metal, "Boss")
	for _, s in { -1, 1 } do
		rod(m, at(cf, s * (w / 2 - 0.1), cy, -(fz - 0.02)), 0.14, hoodH - 0.5, "y", shade, M.Wood, "Column")
		for _, y in { cy - (hoodH - 0.5) / 2, cy + (hoodH - 0.5) / 2 } do
			rod(m, at(cf, s * (w / 2 - 0.1), y, -(fz - 0.02)), 0.2, 0.06, "y", BRASS, M.Metal, "Cap")
		end
		ball(m, at(cf, s * (w / 2 - 0.16), y1 + hoodH + 0.27, 0), 0.2, BRASS, M.Metal, "Finial")
	end
	trim(m, cf, 0, y1 + hoodH + 0.25, -(fz - 0.1), w - 0.7, 0.2, 0.1, shade, M.Wood, "Crest")
	ball(m, at(cf, 0, y1 + hoodH + 0.45, -(fz - 0.1)), 0.24, BRASS, M.Metal, "Finial")
	return true
end

-- "hearth": the parlor's fireplace. `cf`: on the floor at the middle of the wall behind it, its
-- front -Z. Four pieces where the old four boxes were, and as big: the fireplace (two piers and
-- a breast round a firebox that is open now, sooted, a grate of burnt logs in it, a course of
-- bricks on end over its mouth), the hearth stone, the mantel shelf on its corbels (as high and
-- as wide as it was: what stood on it still does) and the chimney breast up to `top`. Kept old:
-- a block with a dark panel, a slab, a shelf, a block.
function RoomLooks.hearth(parent: Instance, cf: CFrame, stone: Color3, wood: Color3, top: number): boolean
	if not Looks.prop("hearth") then
		return false
	end
	local rng = Parts.own(cf)
	local W, H, D = 5, 4.4, 1.2 -- the old block
	local ow, oh = 2.2, 2.6 -- the firebox's mouth
	local soot = stone:Lerp(SOOT, 0.75)
	local m = piece("Fireplace", parent)
	local pw = (W - ow) / 2
	for _, s in { -1, 1 } do
		solid(m, cf, s * (ow / 2 + pw / 2), oh / 2, -D / 2, pw, oh, D, stone, M.Brick, "Fireplace")
		trim(m, cf, s * (ow / 2 - 0.015), oh / 2, -D / 2 - 0.15, 0.03, oh, D - 0.3, soot, M.Brick, "Cheek")
		trim(m, cf, s * (ow / 2 + pw / 2), 0.2, -D - 0.03, pw + 0.06, 0.4, 0.06, dark(stone, 0.15), M.Brick, "Foot")
	end
	m.PrimaryPart = solid(m, cf, 0, oh + (H - oh) / 2, -D / 2, W, H - oh, D, stone, M.Brick, "Fireplace")
	solid(m, cf, 0, oh / 2, -0.15, ow, oh, 0.3, soot, M.Brick, "Fireplace")
	trim(m, cf, 0, oh - 0.015, -D / 2 - 0.15, ow, 0.03, D - 0.3, soot, M.Brick, "Throat")
	trim(m, cf, 0, 0.015, -D / 2 - 0.15, ow, 0.03, D - 0.3, SOOT, M.Slate, "Floor")
	-- bricks on end over the mouth, the middle one a key
	local n = 11
	for i = 1, n do
		local x = -ow / 2 - 0.1 + (ow + 0.2) * (i - 0.5) / n
		local key = i == (n + 1) / 2
		trim(
			m,
			cf,
			x,
			oh + (if key then 0.3 else 0.26),
			-D - 0.025,
			(ow + 0.2) / n - 0.03,
			if key then 0.6 else 0.52,
			if key then 0.09 else 0.05,
			dark(stone, 0.1 + 0.25 * rng:NextNumber()),
			M.Brick,
			"Arch"
		)
	end
	-- the grate: two dogs, bars, the last fire's logs in their ash
	local gz = -D / 2 - 0.2
	for _, s in { -1, 1 } do
		trim(m, cf, s * 0.75, 0.3, gz, 0.07, 0.6, 0.7, IRON, M.CorrodedMetal, "Dog")
		ball(m, at(cf, s * 0.75, 0.68, gz - 0.35), 0.16, IRON, M.CorrodedMetal, "Knob")
	end
	for _, y in { 0.34, 0.5 } do
		rod(m, at(cf, 0, y, gz - 0.33), 0.06, 1.5, "x", IRON, M.CorrodedMetal, "Bar")
	end
	for k = -2, 2 do
		rod(m, at(cf, k * 0.3, 0.26, gz), 0.05, 0.7, "z", IRON, M.CorrodedMetal, "Bar")
	end
	trim(m, cf, 0, 0.1, gz, 1.5, 0.14, 0.8, Color3.fromRGB(104, 102, 98), M.Sand, "Ash")
	rod(m, at(cf, -0.1, 0.42, gz + 0.05) * CFrame.Angles(0, 0.12, 0), 0.26, 1.25, "x", SOOT, M.Wood, "Firewood")
	rod(m, at(cf, 0.2, 0.44, gz - 0.16) * CFrame.Angles(0, -0.3, 0.1), 0.2, 0.9, "x", SOOT, M.Wood, "Firewood")

	local hearth = piece("Hearth", parent)
	hearth.PrimaryPart = solid(hearth, cf, 0, 0.1, -D - 0.5, 3.4, 0.2, 1, stone, M.Slate, "Hearth")
	trim(hearth, cf, 0, 0.07, -D - 0.5, 3.56, 0.14, 1.08, dark(stone, 0.25), M.Slate, "Kerb")
	trim(hearth, cf, 0.2, 0.21, -D - 0.25, 1.3, 0.02, 0.45, Color3.fromRGB(88, 86, 82), M.Sand, "Ash")
	trim(
		hearth,
		at(cf, -1.1, 0.31, -D - 0.55) * CFrame.Angles(0, 0.5, 0),
		0,
		0,
		0,
		0.5,
		0.22,
		0.24,
		dark(stone, 0.2),
		M.Brick,
		"Brick"
	)

	local mantel = piece("Mantel", parent)
	mantel.PrimaryPart = solid(mantel, cf, 0, H + 0.15, -0.85, W + 0.8, 0.3, 1.7, wood, M.Wood, "Mantel")
	trim(mantel, cf, 0, H - 0.11, -D - 0.16, W + 0.3, 0.22, 0.32, dark(wood, 0.2), M.Wood, "Mould")
	trim(mantel, cf, 0, H + 0.02, -1.72, W + 0.84, 0.08, 0.06, pale(wood, 0.08), M.Wood, "Edge")
	for _, s in { -1, 1 } do
		trim(mantel, cf, s * (W / 2 - 0.35), H - 0.42, -D - 0.2, 0.42, 0.44, 0.4, dark(wood, 0.1), M.Wood, "Corbel")
		trim(mantel, cf, s * (W / 2 - 0.35), H - 0.78, -D - 0.12, 0.34, 0.3, 0.24, dark(wood, 0.1), M.Wood, "Corbel")
	end

	local breast = piece("Chimney", parent)
	breast.PrimaryPart =
		solid(breast, cf, 0, (H + 0.3 + top) / 2, -0.5, 3.8, top - H - 0.3, 1, stone, M.Brick, "Chimney")
	trim(breast, cf, 0, top - 0.18, -0.53, 4, 0.36, 1.06, dark(stone, 0.15), M.Brick, "Cornice")
	trim(breast, cf, 0, H + 0.5, -0.53, 3.9, 0.4, 1.06, dark(stone, 0.12), M.Brick, "Course")
	return true
end

-- A chain of `n` links hanging from `cf` (its top link's middle), a detail of `m`.
local function chain(m: Instance, cf: CFrame, n: number, color: Color3)
	for i = 1, n do
		local link = cf * CFrame.new(0, -(i - 0.5) * 0.2, 0) * CFrame.Angles(0, (i % 2) * math.pi / 2, 0)
		trim(m, link, 0, 0, 0, 0.14, 0.26, 0.04, color, M.Metal, "Link")
	end
end

-- "fallenchandelier": the dining room's, down on the floor at `cf`: an iron hoop on spokes
-- round a hub, a cup at each spoke's end with what's left of its candle, the chain it tore
-- loose with lying beside it. As wide and as low as the old disc, and what stops a foot is the
-- hoop and the hub. Kept old: a disc with four blocks on it.
function RoomLooks.chandelier(parent: Instance, cf: CFrame, col: Color3): boolean
	if not Looks.prop("fallenchandelier") then
		return false
	end
	local rng = Parts.own(cf)
	local iron = M.CorrodedMetal
	local m = piece("Chandelier", parent)
	local hub = post(m, at(cf, 0, 0.1, 0), 0.5, 0.2, col, iron, "Chandelier")
	m.PrimaryPart = hub
	local r = 1.26
	local n = 12
	local seg = 2 * r * math.tan(math.pi / n) + 0.02
	for i = 1, n do
		local a = i * 2 * math.pi / n
		solid(m, cf * CFrame.Angles(0, a, 0), 0, 0.1, -r, seg, 0.2, 0.2, col, iron, "Chandelier")
	end
	ball(m, at(cf, 0, 0.3, 0), 0.34, col, iron, "Boss")
	for i = 1, 6 do
		local a = i * math.pi / 3 + 0.4
		local f = cf * CFrame.Angles(0, a, 0)
		trim(m, f, 0, 0.12, -r / 2, 0.1, 0.1, r - 0.2, dark(col, 0.15), iron, "Spoke")
		rod(m, at(f, 0, 0.25, -r), 0.4, 0.1, "y", col, iron, "Cup")
		local roll = rng:NextNumber()
		if roll < 0.55 then
			local len = 0.3 + rng:NextNumber() * 0.25
			rod(m, at(f, 0, 0.3 + len / 2, -r), 0.15, len, "y", IVORY, SMOOTH, "Candle")
		elseif roll < 0.8 then
			-- (rolled off its cup)
			rod(
				m,
				at(f, 0.3, 0.08, -r - 0.55) * CFrame.Angles(0, rng:NextNumber() * 3, 0),
				0.15,
				0.5,
				"x",
				IVORY,
				SMOOTH,
				"Candle"
			)
		end
	end
	-- the chain, in a slack line across the floor from the hub's ring
	rod(m, at(cf, 0, 0.5, 0), 0.26, 0.05, "z", dark(col, 0.2), M.Metal, "Ring")
	local p = cf * CFrame.Angles(0, 2.2, 0) * CFrame.new(0, 0.08, -r - 0.3)
	for i = 1, 9 do
		p = p * CFrame.Angles(0, 0.28, 0) * CFrame.new(0, 0, -0.2)
		trim(
			m,
			p * CFrame.Angles(0, 0, (i % 2) * math.pi / 2),
			0,
			0,
			0,
			0.14,
			0.04,
			0.26,
			dark(col, 0.2),
			M.Metal,
			"Link"
		)
	end
	return true
end

-- What's left of the chandelier's chain on the ceiling: a rose at `cf` (the ceiling, over where
-- it hung) and `len` of chain under it. Its own piece, "fallenchandelier"'s. Kept old: a stick.
function RoomLooks.hook(parent: Instance, cf: CFrame, len: number, col: Color3): boolean
	if not Looks.prop("fallenchandelier") then
		return false
	end
	local m = piece("ChandelierChain", parent)
	m.PrimaryPart = rod(m, at(cf, 0, -0.04, 0), 0.8, 0.08, "y", dark(col, 0.1), M.CorrodedMetal, "Rose")
	rod(m, at(cf, 0, -0.14, 0), 0.34, 0.12, "y", col, M.CorrodedMetal, "Boss")
	chain(m, at(cf, 0, -0.2, 0), math.max(2, math.floor((len - 0.2) / 0.2)), IRON)
	return true
end

-- "coatstand": the hall's, on the old pole and foot (as thick, as tall, as wide): turned
-- collars, a ball on top, two rings of hooks, feet on the foot, a hat somebody left. Kept old:
-- a pole on a disc.
function RoomLooks.coatStand(parent: Instance, cf: CFrame, h: number, col: Color3): boolean
	if not Looks.prop("coatstand") then
		return false
	end
	local m = piece("CoatStand", parent)
	m.PrimaryPart = post(m, at(cf, 0, h / 2, 0), 0.3, h, col, M.Wood, "CoatStand")
	post(m, at(cf, 0, 0.06, 0), 1.4, 0.12, col, M.Wood, "Foot")
	local shade = dark(col, 0.2)
	for _, y in { 0.34, 0.5, 1.3, h - 1.9, h - 0.9 } do
		rod(m, at(cf, 0, y, 0), 0.44, 0.1, "y", shade, M.Wood, "Collar")
	end
	rod(m, at(cf, 0, 0.2, 0), 0.6, 0.18, "y", shade, M.Wood, "Boss")
	ball(m, at(cf, 0, h + 0.14, 0), 0.46, shade, M.Wood, "Finial")
	for k = 0, 3 do
		local f = cf * CFrame.Angles(0, k * math.pi / 2 + 0.4, 0)
		trim(
			m,
			f * CFrame.new(0, 0.2, -0.42) * CFrame.Angles(-0.35, 0, 0),
			0,
			0,
			0,
			0.16,
			0.14,
			0.6,
			shade,
			M.Wood,
			"Toe"
		)
		for tier, y in { h - 0.7, h - 1.7 } do
			local g = f * CFrame.Angles(0, (tier - 1) * math.pi / 4, 0)
			local reach = if tier == 1 then 0.5 else 0.36
			trim(
				m,
				g * CFrame.new(0, y, -reach / 2 - 0.1) * CFrame.Angles(0.5, 0, 0),
				0,
				0,
				0,
				0.08,
				0.08,
				reach,
				BRASS,
				M.Metal,
				"Hook"
			)
			ball(m, g * CFrame.new(0, y + reach * 0.3, -reach - 0.08), 0.15, BRASS, M.Metal, "Tip")
		end
	end
	-- a bowler on one of the top hooks
	local hat = cf * CFrame.Angles(0, 0.4, 0) * CFrame.new(0, h - 0.36, -0.62) * CFrame.Angles(0.5, 0, 0.1)
	local felt = Color3.fromRGB(40, 38, 38)
	rod(m, hat, 1.0, 0.05, "y", felt, M.Fabric, "Brim")
	rod(m, at(hat, 0, 0.17, 0), 0.6, 0.3, "y", felt, M.Fabric, "Crown")
	ball(m, at(hat, 0, 0.3, 0), 0.58, felt, M.Fabric, "Crown")
	rod(m, at(hat, 0, 0.07, 0), 0.63, 0.08, "y", Color3.fromRGB(70, 62, 56), M.Fabric, "Band")
	return true
end

-- "dressform": the stair room's dressmaker's form, on the old pole and foot: the cloth body is
-- a waisted one now (hips, waist, chest, shoulders, a neck with its wooden cap and knob), all
-- inside the drum the old one was; a collar and a hand wheel on the pole, three stays down to
-- the foot. Kept old: a drum on a pole on a disc.
function RoomLooks.dressForm(parent: Instance, cf: CFrame, col: Color3): boolean
	if not Looks.prop("dressform") then
		return false
	end
	local m = piece("DressForm", parent)
	post(m, at(cf, 0, 1.8, 0), 0.2, 3.6, IRON, M.Metal, "Pole")
	post(m, at(cf, 0, 0.06, 0), 1.4, 0.12, IRON, M.Metal, "Foot")
	-- (what stops a body: the body's core, inside its waist, up to the shoulders)
	m.PrimaryPart = post(m, at(cf, 0, 3.6 + 1.0, 0), 0.9, 2.0, col, M.Sand, "Form")
	-- (how wide the body is at each height, from the hips up to the neck: thin slices of it, so
	-- the eye sees one curve)
	local profile = {
		{ 0, 1.2 },
		{ 0.1, 1.3 },
		{ 0.4, 0.94 },
		{ 0.64, 1.3 },
		{ 0.78, 1.26 },
		{ 0.88, 0.96 },
		{ 0.94, 0.52 },
		{ 1, 0.46 },
	}
	local function wide(t: number): number
		for i = 2, #profile do
			local a, b = profile[i - 1], profile[i]
			if t <= b[1] then
				local u = (t - a[1]) / (b[1] - a[1])
				u = u * u * (3 - 2 * u)
				return a[2] + (b[2] - a[2]) * u
			end
		end
		return profile[#profile][2]
	end
	local tall, n = 2.4, 40
	for i = 1, n do
		local t = (i - 0.5) / n
		rod(m, at(cf, 0, 3.6 + t * tall, 0), wide(t), tall / n + 0.004, "y", col, M.Sand, "Form")
	end
	local y = 3.6 + tall
	local wood = Color3.fromRGB(96, 72, 52)
	rod(m, at(cf, 0, y + 0.03, 0), 0.54, 0.06, "y", wood, M.Wood, "Cap")
	ball(m, at(cf, 0, y + 0.16, 0), 0.22, wood, M.Wood, "Knob")
	-- seams down the front and the back, a hem band
	for _, s in { -1, 1 } do
		trim(m, cf, 0, 3.6 + 0.37, s * 0.655, 0.03, 0.3, 0.02, dark(col, 0.35), M.Sand, "Seam")
		trim(m, cf, 0, 3.6 + 1.82, s * 0.655, 0.03, 0.24, 0.02, dark(col, 0.35), M.Sand, "Seam")
	end
	rod(m, at(cf, 0, 3.63, 0), 1.27, 0.06, "y", dark(col, 0.3), M.Sand, "Hem")
	rod(m, at(cf, 0, 3.5, 0), 0.5, 0.2, "y", IRON, M.Metal, "Socket")
	rod(m, at(cf, 0, 2.3, 0), 0.34, 0.24, "y", RUST, M.CorrodedMetal, "Collar")
	rod(m, at(cf, 0.26, 2.3, 0), 0.36, 0.06, "x", RUST, M.CorrodedMetal, "Wheel")
	rod(m, at(cf, 0, 0.9, 0), 0.34, 0.2, "y", RUST, M.CorrodedMetal, "Collar")
	for k = 0, 2 do
		local f = cf * CFrame.Angles(0, k * 2 * math.pi / 3 + 0.5, 0)
		strut(
			m,
			(f * CFrame.new(0, 0.9, -0.1)).Position,
			(f * CFrame.new(0, 0.14, -0.62)).Position,
			0.09,
			IRON,
			M.Metal,
			"Stay"
		)
		rod(m, at(f, 0, 0.14, -0.62), 0.16, 0.08, "y", IRON, M.Metal, "Shoe")
	end
	return true
end

-- "leaningmirror": the attic's mirror. `glass` is the old pane, where it leant, as it was (its
-- name, its shine, what it stops): round it a moulded frame with corner blocks and a crest, a
-- board behind it, and a crack across it. Kept old: the bare pane.
function RoomLooks.mirror(parent: Instance, glass: Part, col: Color3): boolean
	if not Looks.prop("leaningmirror") then
		return false
	end
	local m = piece("Mirror", parent)
	glass.Parent = m
	m.PrimaryPart = glass
	local g = glass.CFrame
	local w, h, t = glass.Size.X, glass.Size.Y, glass.Size.Z
	local gilt = Color3.fromRGB(138, 112, 62)
	trim(m, g, 0, 0, t / 2 + 0.035, w + 0.3, h + 0.3, 0.07, dark(col, 0.3), M.Wood, "Back")
	for _, s in { -1, 1 } do
		trim(m, g, s * (w / 2 + 0.06), 0, -0.02, 0.32, h + 0.44, t + 0.2, col, M.Wood, "Frame")
		trim(m, g, 0, s * (h / 2 + 0.06), -0.02, w + 0.44, 0.32, t + 0.2, col, M.Wood, "Frame")
		trim(m, g, s * (w / 2 - 0.12), 0, -(t / 2 + 0.03), 0.06, h - 0.2, 0.06, gilt, M.Metal, "Bead")
		trim(m, g, 0, s * (h / 2 - 0.12), -(t / 2 + 0.03), w - 0.2, 0.06, 0.06, gilt, M.Metal, "Bead")
		for _, sy in { -1, 1 } do
			local c = at(g, s * (w / 2 + 0.06), sy * (h / 2 + 0.06), -0.04)
			trim(m, c, 0, 0, 0, 0.44, 0.44, t + 0.26, dark(col, 0.12), M.Wood, "Block")
			rod(m, at(c, 0, 0, -(t / 2 + 0.14)), 0.26, 0.04, "z", gilt, M.Metal, "Rosette")
		end
	end
	trim(m, g, 0, h / 2 + 0.36, -0.02, w * 0.62, 0.3, t + 0.14, col, M.Wood, "Crest")
	trim(m, g, 0, h / 2 + 0.6, -0.02, w * 0.34, 0.22, t + 0.1, col, M.Wood, "Crest")
	ball(m, at(g, 0, h / 2 + 0.82, -0.02), 0.28, gilt, M.Metal, "Finial")
	-- the crack: three lines from one knock
	local crack = Color3.fromRGB(64, 70, 74)
	local hit = at(g, w * 0.16, h * 0.14, -(t / 2 + 0.006))
	for _, c in { { 0.5, 1.5 }, { 2.3, 1.1 }, { 3.9, 1.7 }, { 5.3, 0.8 } } do
		trim(m, hit * CFrame.Angles(0, 0, c[1]), 0, c[2] / 2, 0, 0.025, c[2], 0.008, crack, SMOOTH, "Crack")
	end
	return true
end

-- "crib": the nursery's cot, the stocked one made to the old one's place: `cf` is the middle of
-- the old cot's foot, its length along the frame's z; `l` long, `d` deep, `h` high. Over it
-- (`drop` above the floor, up to the ceiling `ceil`) the mobile: its own piece. Kept old: a
-- slab, four posts, four rails and five slats; a stick and a bar.
function RoomLooks.crib(
	parent: Instance,
	cf: CFrame,
	l: number,
	d: number,
	h: number,
	drop: number,
	ceil: number
): boolean
	local frame = stockPart("Crib", function(p)
		return p.Size.Y > 1
	end)
	local bed = stockPart("Crib", function(p)
		return p.Size.Y < 1
	end)
	if not (Looks.prop("crib") and frame and bed) then
		return false
	end
	local m = piece("Crib", parent)
	local kl, kh, kd = l / frame.Size.X, h / frame.Size.Y, d / frame.Size.Z
	local f = cf * CFrame.Angles(0, math.pi / 2, 0) -- (the stocked cot is long along its own x)
	local body = bare(frame)
	body.Name = "Crib"
	body.Size = Vector3.new(l, h, d)
	body.CFrame = f * CFrame.new(0, h / 2, 0)
	body.Parent = m
	m.PrimaryPart = body
	local mat = bare(bed)
	mat.Name = "Mattress"
	-- (it lies a quarter turn round in its model: its z is the cot's length)
	mat.Size = Vector3.new(bed.Size.X * kd, bed.Size.Y * kh, bed.Size.Z * kl)
	mat.CFrame = f * CFrame.new(0, h / 2 - 0.44 * kh, 0) * CFrame.Angles(0, math.pi / 2, 0)
	detail(mat)
	mat.Parent = m

	local mob = piece("Mobile", parent)
	local top = at(cf, 0, drop, 0)
	local faded = {
		Color3.fromRGB(170, 160, 120),
		Color3.fromRGB(120, 134, 150),
		Color3.fromRGB(160, 122, 116),
		Color3.fromRGB(128, 146, 126),
	}
	mob.PrimaryPart = rod(mob, at(cf, 0, (drop + ceil) / 2, 0), 0.04, ceil - drop, "y", THREAD, SMOOTH, "String")
	rod(mob, at(cf, 0, ceil - 0.03, 0), 0.3, 0.06, "y", IRON, M.Metal, "Hook")
	ball(mob, top, 0.16, IRON, M.Metal, "Hub")
	for k = 0, 1 do
		local arm = top * CFrame.Angles(0, k * math.pi / 2 + 0.3, 0)
		rod(mob, arm, 0.05, 1.5, "x", Color3.fromRGB(150, 140, 122), M.Wood, "Arm")
		for i, s in { -1, 1 } do
			local n = k * 2 + i
			local len = 0.45 + 0.18 * n
			local hang = at(arm, s * 0.72, -len / 2, 0)
			rod(mob, hang, 0.02, len, "y", THREAD, SMOOTH, "Thread")
			local charm = at(arm, s * 0.72, -len - 0.1, 0)
			if n == 1 then
				ball(mob, charm, 0.26, faded[n], M.Wood, "Charm")
			elseif n == 2 then
				trim(
					mob,
					charm * CFrame.Angles(0.6, 0.4, math.pi / 4),
					0,
					0,
					0,
					0.22,
					0.22,
					0.22,
					faded[n],
					M.Wood,
					"Charm"
				)
			elseif n == 3 then
				rod(mob, charm, 0.3, 0.06, "z", faded[n], M.Wood, "Charm")
				rod(mob, at(charm, 0, 0, 0), 0.14, 0.08, "z", pale(faded[n], 0.3), M.Wood, "Charm")
			else
				ball(mob, charm, 0.2, faded[n], M.Wood, "Charm")
				ball(mob, at(charm, 0.07, 0.1, 0), 0.12, faded[n], M.Wood, "Charm")
				ball(mob, at(charm, -0.07, 0.1, 0), 0.12, faded[n], M.Wood, "Charm")
			end
		end
	end
	return true
end

-- "rockingchair": the nursery's, at `cf`: the ladder-back chair on two rockers (the old
-- runners where they lay, their ends turned up now), with arms and a flat old cushion, rocked
-- back a little as the runners were. Kept old: a seat, a back, two sticks and two runners.
function RoomLooks.rockingChair(parent: Instance, cf: CFrame, col: Color3, base: Color3): boolean
	if not (Looks.prop("rockingchair") and PropLooks.has("Chair")) then
		return false
	end
	local m = piece("RockingChair", parent)
	local f = cf * CFrame.Angles(0.08, 0, 0)
	local k = Vector3.new(1.8 / 1.6, 1.14, 1.8 / 1.6)
	local mesh = item("Chair", m, at(f, 0, 0.2, 0), k, true)
	m.PrimaryPart = mesh
	aged(mesh, col, base)
	local wood = dark(col, 0.1)
	for _, sx in { -0.75, 0.75 } do
		-- (the old runner, where it lay)
		solid(m, at(cf, sx, 0.1, 0) * CFrame.Angles(0.08, 0, 0), 0, 0, 0, 0.2, 0.2, 2.6, wood, M.Wood, "RockingChair")
		for _, s in { -1, 1 } do
			trim(
				m,
				at(f, sx, 0.19, s * 1.52) * CFrame.Angles(-s * 0.38, 0, 0),
				0,
				0,
				0,
				0.2,
				0.2,
				0.62,
				wood,
				M.Wood,
				"Rocker"
			)
		end
		local ax = if sx < 0 then -0.9 else 0.9
		trim(m, f, ax, 2.62, -0.02, 0.2, 0.1, 1.56, wood, M.Wood, "Arm")
		rod(m, at(f, ax, 2.2, -0.68), 0.12, 0.76, "y", wood, M.Wood, "ArmPost")
		ball(m, at(f, ax, 2.64, -0.82), 0.22, wood, M.Wood, "ArmEnd")
	end
	trim(m, f, 0, 2.04, -0.04, 1.4, 0.12, 1.36, Color3.fromRGB(112, 96, 90), M.Fabric, "Cushion")
	return true
end

-- "rockinghorse": the attic's, at `cf`, its head to -Z: the stocked wooden horse on its
-- rockers, as long as the old one's runners, the old one's colour. Kept old: six blocks.
function RoomLooks.rockingHorse(parent: Instance, cf: CFrame, col: Color3): boolean
	local from = stockPart("RockingHorse", function(p)
		return p:IsA("MeshPart") and p.TextureID == ""
	end)
	if not (Looks.prop("rockinghorse") and from) then
		return false
	end
	local m = piece("RockingHorse", parent)
	local mesh = bare(from)
	mesh.Name = "RockingHorse"
	mesh.Color = dark(col, 0.35)
	mesh.Material = M.Wood
	mesh.Size = mesh.Size * 1.1
	-- (its head is at its own -X; the old one's head reached a little further than its tail)
	mesh.CFrame = cf * CFrame.new(0, mesh.Size.Y / 2, -0.17) * CFrame.Angles(0, -math.pi / 2, 0)
	mesh.Parent = m
	m.PrimaryPart = mesh
	return true
end

-- "fallenbookcase": the study's, pulled down on its back: the stocked bookcase without its
-- picture, the old wood's colour, in the old slab's place (`slab`: its CFrame; `size`: as it
-- lay, x wide, y thick, z long). Kept old: a slab.
function RoomLooks.bookcase(parent: Instance, slab: CFrame, size: Vector3, col: Color3): boolean
	local from = stockPart("Bookcase")
	if not (Looks.prop("fallenbookcase") and from) then
		return false
	end
	local m = piece("Bookshelf", parent)
	local mesh = bare(from)
	mesh.Name = "Bookshelf"
	if mesh:IsA("MeshPart") then
		mesh.TextureID = ""
	end
	mesh.Color = dark(col, 0.2)
	mesh.Material = M.Wood
	mesh.Size = Vector3.new(size.X, size.Z, size.Y)
	-- (its shelves open to its own -Z: up, as it lies; its top to the slab's -Z)
	mesh.CFrame = slab * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	mesh.Parent = m
	m.PrimaryPart = mesh
	return true
end

-- The books that fell out of it, in a heap on the floor at `cf` ("fallenbookcase"'s; its own
-- piece). Kept old: a block.
function RoomLooks.books(parent: Instance, cf: CFrame): boolean
	if not (Looks.prop("fallenbookcase") and Parts.template("BookPile")) then
		return false
	end
	local m = piece("Books", parent)
	m.PrimaryPart = heap("BookPile", m, cf, 1.25)
	return true
end

-- "cobweb": a web across a corner under a ceiling: the old veil (from `pa` to `pb` along the
-- ceiling, hanging `h` at `pb`), thinner, with the web's own threads on it: its edge, three
-- spokes from the corner, two rounds across them, a couple of threads hanging loose. Kept old:
-- the veil.
function RoomLooks.web(parent: Instance, pa: Vector3, pb: Vector3, h: number): boolean
	if not Looks.prop("cobweb") then
		return false
	end
	local rng = Parts.own(CFrame.new(pa))
	local m = piece("Cobweb", parent)
	local zv = (pb - pa).Unit
	local yv = -Vector3.yAxis
	m.PrimaryPart = Parts.wedge(
		m,
		Vector3.new(0.03, h, (pb - pa).Magnitude),
		CFrame.fromMatrix((pa + pb) / 2 - Vector3.new(0, h / 2, 0), yv:Cross(zv), yv, zv),
		THREAD,
		SMOOTH,
		{
			Name = "Cobweb",
			Transparency = 0.86,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		}
	)
	local pc = pb - Vector3.new(0, h, 0)
	local function thread(a: Vector3, b: Vector3)
		if (b - a).Magnitude > 0.05 then
			strut(m, a, b, 0.02, THREAD, SMOOTH, "Thread").Transparency = 0.4
		end
	end
	thread(pa, pc)
	-- the spokes' far ends: along the ceiling, three down the edge, down the corner
	local ends = { pa, pa:Lerp(pc, 0.27), pa:Lerp(pc, 0.52), pa:Lerp(pc, 0.78), pc }
	for i = 2, 4 do
		thread(pb, ends[i])
	end
	for _, t in { 0.42, 0.72 } do
		for i = 1, 4 do
			local sag = 0.04 * rng:NextNumber()
			thread(pb:Lerp(ends[i], t - sag), pb:Lerp(ends[i + 1], t + sag))
		end
	end
	for _, t in { 0.35, 0.7 } do
		local p = pa:Lerp(pc, t + 0.1 * rng:NextNumber())
		thread(p, p - Vector3.new(0, 0.3 + 0.5 * rng:NextNumber(), 0))
	end
	return true
end

-- "tatters": what's left of a broken window's curtain. `cf`: the middle of its rod (x along
-- the wall, -Z into the room), over an opening `w` wide and `h` high: a round rod with ball
-- ends on two brackets, its rings, and the curtain in strips of unequal length, a scrap left on
-- the other side. Kept old: a square stick and one flat sheet.
function RoomLooks.tatters(parent: Instance, cf: CFrame, w: number, h: number, col: Color3): boolean
	if not Looks.prop("tatters") then
		return false
	end
	local rng = Parts.own(cf)
	local m = piece("Curtain", parent)
	local len = w + 0.9
	m.PrimaryPart = rod(m, cf, 0.14, len, "x", IRON, M.Metal, "Rod")
	for _, s in { -1, 1 } do
		ball(m, at(cf, s * (len / 2 + 0.06), 0, 0), 0.26, IRON, M.Metal, "Finial")
		trim(m, cf, s * (w / 2 + 0.2), 0, 0.06, 0.1, 0.12, 0.2, IRON, M.Metal, "Bracket")
	end
	local function strip(x: number, wide: number, long: number, lean: number, deep: number)
		local c = Parts.jitter(rng, col, 0.25)
		rod(m, at(cf, x, 0, 0), 0.24, 0.05, "x", BRASS, M.Metal, "Ring")
		local f = cf * CFrame.new(x, -0.1, deep) * CFrame.Angles(0, 0, lean)
		trim(m, f, 0, -long / 2, 0, wide, long, 0.05, c, M.Fabric, "Curtain")
		-- (a torn end: a narrower tongue under the strip)
		trim(m, f, wide * 0.18, -long - 0.12, 0, wide * 0.5, 0.26, 0.04, dark(c, 0.1), M.Fabric, "Curtain")
	end
	local full = h * 0.78
	local x = w / 2 - 0.05
	for i, k in { 1, 0.74, 0.94, 0.5, 0.82 } do
		local wide = 0.3 + 0.08 * rng:NextNumber()
		strip(x - wide / 2, wide, full * k, (rng:NextNumber() - 0.5) * 0.1, if i % 2 == 0 then -0.04 else -0.09)
		x -= wide - 0.02
	end
	strip(-w / 2 + 0.1, 0.34, full * 0.3, 0.07, -0.06)
	strip(-w / 2 + 0.42, 0.26, full * 0.16, -0.05, -0.05)
	return true
end

-- "cellbars": the cellar cell's ironwork. Whether its bars are the round ones (Abandoned lays
-- them: each run of bars its own piece, the upright bars round where they were square, the
-- rails as they were) or, kept old, square sticks every one.
function RoomLooks.bars(): boolean
	return Looks.prop("cellbars")
end

-- A run's piece.
function RoomLooks.barRun(parent: Instance): Model
	return piece("CellBars", parent)
end

-- An upright round bar in the place of the square one at `cf` (its middle), `d` thick, `len`
-- tall: it stops what the square one stopped.
function RoomLooks.roundBar(parent: Instance, cf: CFrame, d: number, len: number, color: Color3): Part
	return post(parent, cf, d, len, color, M.Metal, "Bar")
end

-- A run's fittings. `cf`: the middle of the run's foot, x along it; `len` long, `tall` high;
-- `rails`: how high its rails are over its foot. A flat on the floor under the bars (when the
-- run stands on it: `sill`) and one against the ceiling, and a bolt through each rail near
-- each end.
function RoomLooks.barTrim(
	m: Model,
	cf: CFrame,
	len: number,
	tall: number,
	rails: { number },
	sill: boolean,
	clean: boolean?
)
	local flat = Color3.fromRGB(52, 50, 48)
	local iron = if clean then M.Metal else M.CorrodedMetal -- (a kept station's are painted)
	if sill then
		trim(m, cf, 0, 0.03, 0, len, 0.06, 0.4, flat, iron, "Sill")
	end
	trim(m, cf, 0, tall - 0.04, 0, len, 0.08, 0.4, flat, iron, "Head")
	for _, y in rails do
		for _, s in { -1, 1 } do
			if len > 1 then
				rod(m, at(cf, s * (len / 2 - 0.3), y, 0), 0.14, 0.4, "z", flat, M.Metal, "Bolt")
			end
		end
	end
end

-- The post at the cell's corner: the old square post with a foot and a cap.
function RoomLooks.barPost(parent: Instance, cf: CFrame, w: number, tall: number, color: Color3): boolean
	if not Looks.prop("cellbars") then
		return false
	end
	local m = piece("CellPost", parent)
	m.PrimaryPart = solid(m, cf, 0, tall / 2, 0, w, tall, w, color, M.Metal, "Bar")
	for _, y in { 0.07, tall - 0.07 } do
		trim(m, cf, 0, y, 0, w + 0.2, 0.14, w + 0.2, Color3.fromRGB(52, 50, 48), M.CorrodedMetal, "Plate")
	end
	return true
end

-- "cellarpipe": the pipe under the cellar's ceiling. `cf`: its middle, x along it; `len` long,
-- `d` thick, the ceiling `drop` over its middle: a round pipe in lengths with collars between,
-- hung on straps, a flange at each wall, a valve with its wheel. Kept old: a square stick.
function RoomLooks.pipe(parent: Instance, cf: CFrame, len: number, d: number, drop: number, color: Color3): boolean
	if not Looks.prop("cellarpipe") then
		return false
	end
	local m = piece("Pipe", parent)
	local iron = M.CorrodedMetal
	m.PrimaryPart = rod(m, cf, d, len, "x", color, iron, "Pipe")
	for _, s in { -1, 1 } do
		rod(m, at(cf, s * (len / 2 - 0.05), 0, 0), d + 0.3, 0.1, "x", RUST, iron, "Flange")
	end
	local n = math.max(2, math.floor(len / 4 + 0.5))
	for i = 1, n - 1 do
		rod(m, at(cf, -len / 2 + len * i / n, 0, 0), d + 0.12, 0.34, "x", RUST, iron, "Collar")
	end
	for i = 1, n do
		local x = -len / 2 + len * (i - 0.5) / n
		rod(m, at(cf, x, 0, 0), d + 0.08, 0.12, "x", IRON, M.Metal, "Clamp")
		trim(m, cf, x, (drop + d / 2) / 2, 0, 0.1, drop - d / 2, 0.04, IRON, M.Metal, "Strap")
		trim(m, cf, x, drop - 0.03, 0, 0.3, 0.06, 0.3, IRON, M.Metal, "Plate")
	end
	local vx = -len / 2 + len * 0.5 / n + 1.2
	rod(m, at(cf, vx, 0, 0), d + 0.2, 0.5, "x", RUST, iron, "Valve")
	rod(m, at(cf, vx, 0, -(d / 2 + 0.2)), 0.1, 0.4, "z", IRON, M.Metal, "Stem")
	rod(m, at(cf, vx, 0, -(d / 2 + 0.4)), 0.7, 0.06, "z", Color3.fromRGB(120, 50, 40), iron, "Wheel")
	rod(m, at(cf, vx, 0, -(d / 2 + 0.41)), 0.5, 0.07, "z", SOOT, SMOOTH, "Well")
	for k = 0, 1 do
		trim(
			m,
			at(cf, vx, 0, -(d / 2 + 0.42)) * CFrame.Angles(0, 0, k * math.pi / 2 + 0.3),
			0,
			0,
			0,
			0.6,
			0.07,
			0.04,
			Color3.fromRGB(120, 50, 40),
			iron,
			"Spoke"
		)
	end
	return true
end

-- The police station -----------------------------------------------------------------------------------

-- "stationbars": the cells' bars are round (they are decoration there: an unseen wall holds
-- their line), each cell's front a piece of its own (RoomLooks.barRun, .barTrim).
function RoomLooks.stationBars(): boolean
	return Looks.prop("stationbars")
end

-- A round bar that is decoration, its middle on `cf`.
function RoomLooks.thinBar(parent: Instance, cf: CFrame, d: number, len: number, color: Color3): Part
	return rod(parent, cf, d, len, "y", color, M.Metal, "Bar")
end

-- "hangrod": a rod a ceiling light hangs on, its middle on `cf`: round, a cup against the
-- ceiling, a socket on the light. Kept old: a square stick.
function RoomLooks.hangRod(parent: Instance, cf: CFrame, d: number, len: number, color: Color3): boolean
	if not Looks.prop("hangrod") then
		return false
	end
	local m = piece("HangRod", parent)
	m.PrimaryPart = rod(m, cf, d, len, "y", color, M.Metal, "Rod")
	rod(m, at(cf, 0, len / 2 - 0.04, 0), d + 0.26, 0.08, "y", color, M.Metal, "Cup")
	rod(m, at(cf, 0, -len / 2 + 0.06, 0), d + 0.1, 0.12, "y", color, M.Metal, "Socket")
	return true
end

-- "keyboard": the ready room's key board. `cf`: the middle of its back, on the wall, +Z out into
-- the room; `w` by `h`. `pegs`: each peg's place on it (x, y from its middle) and, where a key
-- hangs there, its tag's colour. A framed board, a brass strip behind each row, round pegs with
-- a ball end, and on a peg a ring, a key and the tag (its top round, an eye in it, a blank
-- label). The pegs and the tags are where they were. Kept old: a slab, square sticks, flat tags.
function RoomLooks.keyBoard(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	wood: Color3,
	brass: Color3,
	pegs: { { any } }
): boolean
	if not Looks.prop("keyboard") then
		return false
	end
	local m = piece("KeyBoard", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, 0.06, w, h, 0.12, wood, M.Wood, "KeyBoard")
	local edge = dark(wood, 0.25)
	for _, s in { -1, 1 } do
		trim(m, cf, 0, s * (h / 2 - 0.06), 0.09, w, 0.12, 0.18, edge, M.Wood, "Frame")
		trim(m, cf, s * (w / 2 - 0.06), 0, 0.09, 0.12, h - 0.24, 0.18, edge, M.Wood, "Frame")
	end
	local rows: { [number]: boolean } = {}
	local steel = Color3.fromRGB(150, 152, 156)
	for _, p in pegs do
		local x: number, y: number, tag: Color3? = p[1], p[2], p[3]
		if not rows[y] then
			rows[y] = true
			trim(m, cf, 0, y, 0.125, w - 0.5, 0.16, 0.02, dark(brass, 0.4), M.Metal, "Strip")
		end
		rod(m, at(cf, x, y, 0.21), 0.07, 0.18, "z", brass, M.Metal, "Peg")
		ball(m, at(cf, x, y + 0.015, 0.3), 0.1, brass, M.Metal, "Peg")
		if tag then
			rod(m, at(cf, x, y - 0.07, 0.185), 0.2, 0.025, "z", steel, M.Metal, "Ring")
			local key = at(cf, x + 0.08, y - 0.2, 0.165) * CFrame.Angles(0, 0, 0.25)
			rod(m, key, 0.17, 0.03, "z", brass, M.Metal, "Key")
			trim(m, key, 0, -0.22, 0, 0.05, 0.3, 0.03, brass, M.Metal, "Key")
			trim(m, key, 0.05, -0.32, 0, 0.07, 0.08, 0.03, brass, M.Metal, "Key")
			trim(m, cf, x, y - 0.335, 0.22, 0.26, 0.43, 0.04, tag, SMOOTH, "KeyTag")
			rod(m, at(cf, x, y - 0.12, 0.22), 0.26, 0.04, "z", tag, SMOOTH, "KeyTag")
			rod(m, at(cf, x, y - 0.12, 0.2225), 0.08, 0.045, "z", SOOT, SMOOTH, "Eye")
			trim(m, cf, x, y - 0.37, 0.2405, 0.18, 0.2, 0.005, pale(tag, 0.65), SMOOTH, "Label")
		end
	end
	return true
end

-- "whiteboard": what a used board has on and round it. `cf`: the middle of the board's foot, on
-- the wall, +Z out; `w` by `h`; `sheets`: the top middle of each sheet pinned on it. Corner
-- pieces on its frame, two clips over it, pens and a felt eraser on its tray, a round magnet
-- on each sheet. Beside the board, which is as it was. Kept old: none of them.
function RoomLooks.boardKit(parent: Instance, cf: CFrame, w: number, h: number, sheets: { { number } }): boolean
	if not Looks.prop("whiteboard") then
		return false
	end
	local m = piece("BoardFittings", parent)
	local grey = Color3.fromRGB(96, 100, 106)
	for _, sx in { -1, 1 } do
		for _, sy in { 0, 1 } do
			local y = sy * h + (sy * 2 - 1) * 0.075
			trim(m, cf, sx * (w / 2 + 0.075), y, 0.09, 0.2, 0.2, 0.2, grey, SMOOTH, "Corner")
		end
		trim(m, cf, sx * w * 0.3, h + 0.2, 0.03, 0.3, 0.14, 0.06, grey, M.Metal, "Clip")
	end
	local ty = -0.15 -- (the tray's top)
	local inks = {
		Color3.fromRGB(190, 52, 46),
		Color3.fromRGB(52, 96, 170),
		Color3.fromRGB(64, 150, 84),
		Color3.fromRGB(40, 40, 44),
	}
	for i, c in inks do
		local p = at(cf, -w / 2 + 1.2 + i * 0.62, ty + 0.05, 0.3) * CFrame.Angles(0, (i % 2 - 0.5) * 0.24, 0)
		rod(m, p, 0.1, 0.5, "x", Color3.fromRGB(232, 232, 228), SMOOTH, "Pen")
		rod(m, at(p, 0.3, 0, 0), 0.11, 0.14, "x", c, SMOOTH, "PenCap")
		rod(m, at(p, -0.27, 0, 0), 0.07, 0.05, "x", c, SMOOTH, "PenEnd")
	end
	m.PrimaryPart =
		trim(m, cf, w / 2 - 1.3, ty + 0.1, 0.26, 0.6, 0.16, 0.26, Color3.fromRGB(52, 70, 110), SMOOTH, "Eraser")
	trim(m, cf, w / 2 - 1.3, ty + 0.015, 0.26, 0.62, 0.03, 0.28, Color3.fromRGB(60, 60, 62), M.Fabric, "Felt")
	for i, sheet in sheets do
		rod(m, at(cf, sheet[1], sheet[2], 0.145), 0.16, 0.03, "z", inks[(i - 1) % #inks + 1], SMOOTH, "Magnet")
	end
	return true
end

-- "crest": the lobby's crest on the wall. `cf`: its middle on the wall, +Z out; `r`: its outer
-- disc's reach. Studs round its rim, a ridge along each point of its star, a boss at its
-- heart. Beside the crest, which is as it was. Kept old: none of them.
function RoomLooks.crestTrim(parent: Instance, cf: CFrame, r: number, brass: Color3, blue: Color3): boolean
	if not Looks.prop("crest") then
		return false
	end
	local m = piece("CrestFittings", parent)
	local bright = pale(brass, 0.25)
	for k = 0, 23 do
		local a = k * math.pi / 12
		ball(m, at(cf, math.cos(a) * (r - 0.17), math.sin(a) * (r - 0.17), 0.14), 0.13, bright, M.Metal, "Stud")
	end
	for k = 0, 7 do
		local f = cf * CFrame.Angles(0, 0, k * math.pi / 4)
		trim(m, f, 0, 0.98, 0.305, 0.07, 1.1, 0.03, dark(brass, 0.25), M.Metal, "Ray")
	end
	m.PrimaryPart = rod(m, at(cf, 0, 0, 0.31), 0.9, 0.06, "z", blue, M.Metal, "Boss")
	rod(m, at(cf, 0, 0, 0.345), 0.6, 0.05, "z", brass, M.Metal, "Boss")
	ball(m, at(cf, 0, 0, 0.36), 0.26, bright, M.Metal, "Boss")
	return true
end

-- The same crest's inlay in the floor. `cf`: its middle on the floor; `r`: its outer ring's
-- reach. A round of diamonds in the ring, a roundel at the star's heart: flat in the floor.
function RoomLooks.crestInlay(parent: Instance, cf: CFrame, r: number, blue: Color3, stone: Color3): boolean
	if not Looks.prop("crest") then
		return false
	end
	local m = piece("CrestFittings", parent)
	for k = 0, 15 do
		local f = cf * CFrame.Angles(0, k * math.pi / 8, 0) * CFrame.new(0, 0.08, -(r - 0.3))
		trim(m, f * CFrame.Angles(0, math.pi / 4, 0), 0, 0, 0, 0.3, 0.02, 0.3, stone, M.Marble, "Inlay")
	end
	m.PrimaryPart = rod(m, at(cf, 0, 0.14, 0), 1.3, 0.02, "y", stone, M.Marble, "Roundel")
	rod(m, at(cf, 0, 0.145, 0), 0.8, 0.02, "y", blue, M.Marble, "Roundel")
	return true
end

-- "wallshelf": a steel shelf on a wall. `cf`: the middle of its back edge's underside, +Z out;
-- `len` long, `out` deep; `brackets`: where along it they are. The same shelf with a lip
-- along its front, and under it at each place an upright on the wall, an arm, the web between
-- them and two screws. Kept old: a slab on two plates.
function RoomLooks.shelf(
	parent: Instance,
	cf: CFrame,
	len: number,
	out: number,
	color: Color3,
	brackets: { number }
): boolean
	if not Looks.prop("wallshelf") then
		return false
	end
	local m = piece("Shelf", parent)
	m.PrimaryPart = trim(m, cf, 0, 0.075, out / 2, len, 0.15, out, color, M.Metal, "Shelf")
	trim(m, cf, 0, 0.09, out - 0.02, len, 0.24, 0.04, dark(color, 0.15), M.Metal, "Lip")
	local off = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Name = "Web" }
	for _, x in brackets do
		trim(m, cf, x, -0.3, 0.03, 0.1, 0.6, 0.06, color, M.Metal, "Bracket")
		trim(m, cf, x, -0.03, (out - 0.2) / 2, 0.1, 0.06, out - 0.2, color, M.Metal, "Bracket")
		-- (its flat side up under the arm, its tall edge at the wall)
		local web = cf * CFrame.new(x, -0.31, 0.06 + (out - 0.35) / 2) * CFrame.Angles(math.pi, 0, 0)
		Parts.wedge(m, Vector3.new(0.05, 0.5, out - 0.35), web, dark(color, 0.1), M.Metal, off)
		for _, y in { -0.12, -0.5 } do
			rod(m, at(cf, x, y, 0.065), 0.07, 0.02, "z", pale(color, 0.3), M.Metal, "Screw")
		end
	end
	return true
end

-- "doormat": the mat inside the front door. `cf`: the middle of its underside; `w` by `d`. The
-- same mat with a rubber edge round it and ribs across it. Kept old: a flat slab.
function RoomLooks.mat(parent: Instance, cf: CFrame, w: number, d: number, color: Color3): boolean
	if not Looks.prop("doormat") then
		return false
	end
	local m = piece("Mat", parent)
	local rubber = Enum.Material.Rubber
	local black = Color3.fromRGB(30, 30, 32)
	m.PrimaryPart = trim(m, cf, 0, 0.03, 0, w, 0.06, d, color, M.Fabric, "Mat")
	for _, s in { -1, 1 } do
		trim(m, cf, 0, 0.04, s * (d / 2 - 0.13), w + 0.04, 0.08, 0.26, black, rubber, "Edge")
		trim(m, cf, s * (w / 2 - 0.13), 0.04, 0, 0.26, 0.08, d - 0.52, black, rubber, "Edge")
	end
	local span = d - 0.9
	local n = math.max(2, math.floor(span / 0.3))
	for i = 0, n do
		local z = -span / 2 + span * i / n
		trim(m, cf, 0, 0.066, z, w - 0.8, 0.012, 0.1, Color3.fromRGB(62, 62, 66), rubber, "Rib")
	end
	return true
end

-- "staffsign": the blade over the staff gate. `cf`: its middle (the wall it stands out from is
-- at +X); `w` by `h`, `t` thick. A frame round its edge, a plate on the wall, a stay down to
-- it from the wall: nothing on its lettered face. Beside the blade, which is as it was. Kept
-- old: none of them.
function RoomLooks.signTrim(parent: Instance, cf: CFrame, w: number, h: number, t: number): boolean
	if not Looks.prop("staffsign") then
		return false
	end
	local m = piece("SignFittings", parent)
	local alu = Color3.fromRGB(150, 154, 160)
	m.PrimaryPart = trim(m, cf, 0, h / 2 + 0.04, 0, w + 0.08, 0.08, t + 0.08, alu, M.Metal, "Frame")
	trim(m, cf, 0, -h / 2 - 0.04, 0, w + 0.08, 0.08, t + 0.08, alu, M.Metal, "Frame")
	trim(m, cf, -w / 2 - 0.02, 0, 0, 0.04, h, t + 0.08, alu, M.Metal, "Frame")
	trim(m, cf, w / 2 - 0.03, 0.2, 0, 0.06, h + 0.9, 0.5, alu, M.Metal, "Plate")
	local from = (cf * CFrame.new(w / 2 - 0.06, h / 2 + 0.75, 0)).Position
	tube(m, from, (cf * CFrame.new(-w / 4, h / 2 + 0.1, 0)).Position, 0.06, alu, M.Metal, "Stay")
	return true
end

-- "stairrail": the roof stair's rails are round tube: the two along its open side on their
-- posts, and the handrail on the wall on its brackets.
function RoomLooks.stairRail(): boolean
	return Looks.prop("stairrail")
end

-- A post of it, its foot on `cf`, `d` thick, `len` tall: round, clamped to the stringer by a
-- plate and two bolts, a collar where the middle rail crosses (`mid` up), a ball under the
-- top rail.
function RoomLooks.railPost(parent: Instance, cf: CFrame, d: number, len: number, mid: number, color: Color3)
	local m = piece("RailPost", parent)
	m.PrimaryPart = rod(m, at(cf, 0, len / 2, 0), d, len, "y", color, M.Metal, "RailPost")
	trim(m, cf, 0, 0.3, -(d / 2 + 0.03), 0.34, 0.6, 0.06, color, M.Metal, "Clamp")
	for _, y in { 0.14, 0.46 } do
		rod(m, at(cf, 0, y, -(d / 2 + 0.07)), 0.1, 0.04, "z", pale(color, 0.2), M.Metal, "Bolt")
	end
	rod(m, at(cf, 0, mid, 0), d + 0.1, 0.16, "y", color, M.Metal, "Collar")
	ball(m, at(cf, 0, len, 0), d + 0.1, color, M.Metal, "Knuckle")
end

-- A rail of it from a to b, `d` thick: a round tube, loose as the square one was (it stops
-- nothing; a look or a shot meets it, as it met the square one).
function RoomLooks.rail(parent: Instance, a: Vector3, b: Vector3, d: number, color: Color3, name: string): Part
	local p = tube(parent, a, b, d, color, M.Metal, name)
	p.CanQuery = true
	p.CanTouch = true
	return p
end

-- What holds the wall's handrail: `cf` is the rail's middle there, the wall `reach` away at
-- +Z; the rail `d` thick. A rose on the wall with two screws, an arm out from it and a knuckle
-- under the rail. Kept old ("stairrail"): a square stick.
function RoomLooks.railBracket(parent: Instance, cf: CFrame, reach: number, d: number, color: Color3)
	local m = piece("RailBracket", parent)
	local low = -(d / 2 + 0.04)
	m.PrimaryPart = rod(m, at(cf, 0, low, reach - 0.025), 0.34, 0.05, "z", color, M.Metal, "Rose")
	rod(m, at(cf, 0, low, reach / 2), 0.08, reach, "z", color, M.Metal, "Arm")
	ball(m, at(cf, 0, low + 0.02, 0), 0.13, color, M.Metal, "Knuckle")
	for _, x in { -0.1, 0.1 } do
		rod(m, at(cf, x, low, reach - 0.06), 0.05, 0.02, "z", pale(color, 0.25), M.Metal, "Screw")
	end
end

-- "windsock": the roof's windsock, hung from `from` on its mast and blown along `dir`: a
-- steel hoop round its open mouth on three stays from a swivel, and the sock tapering evenly
-- to its tail and sagging a little on the way (two dozen short lengths; its four stripes are
-- as long as they were). Kept old: four drums, each smaller than the last.
function RoomLooks.windsock(parent: Instance, from: Vector3, dir: Vector3, stripes: { Color3 }, steel: Color3): boolean
	if not Looks.prop("windsock") then
		return false
	end
	local m = piece("Windsock", parent)
	local n, len = 24, 4.6
	local l = len / n
	local p = from + dir * 0.2
	for i = 1, n do
		local t = (i - 0.5) / n
		local way = (dir - Vector3.yAxis * (0.3 * t * t)).Unit
		local d = 1.3 - 0.8 * (i - 1) / (n - 1)
		local band = stripes[(math.ceil(i * 4 / n) - 1) % #stripes + 1]
		local q = p + way * l
		local length = tube(m, p - way * 0.01, q + way * 0.01, d, band, M.Fabric, "Windsock")
		if i == 1 then
			m.PrimaryPart = length
		end
		p = q
	end
	tube(m, from + dir * 0.14, from + dir * 0.24, 1.42, steel, M.Metal, "Hoop")
	tube(m, from + dir * 0.12, from + dir * 0.15, 1.24, SOOT, SMOOTH, "Mouth")
	local face = CFrame.lookAt(from + dir * 0.19, from + dir * 1.19)
	for k = 0, 2 do
		local rim = (face * CFrame.Angles(0, 0, k * 2 * math.pi / 3) * CFrame.new(0, 0.68, 0)).Position
		tube(m, from - dir * 0.1, rim, 0.04, steel, M.Metal, "Stay")
	end
	ball(m, CFrame.new(from - dir * 0.1), 0.26, steel, M.Metal, "Swivel")
	return true
end

-- The apartments' lobby --------------------------------------------------------------------------------

-- "lobbybench": the lobby's bench, on the old block. `cf`: the middle of its foot, its back
-- (the wall) at +Z; `len` long, `deep`, its seat `h` up. Five planks (what lies on it lies on
-- them, as high as the block's top was; the middle one is under the middle of the seat, where
-- the lobby's loot spot is) on two leg frames with a stretcher between, a rail along each long
-- side. Kept old: a block.
function RoomLooks.bench(parent: Instance, cf: CFrame, len: number, deep: number, h: number, wood: Color3): boolean
	if not Looks.prop("lobbybench") then
		return false
	end
	local m = piece("Bench", parent)
	local frame = dark(wood, 0.3)
	local gap = 0.05
	local pw = (deep - 4 * gap) / 5
	for i = 0, 4 do
		local z = -deep / 2 + pw / 2 + i * (pw + gap)
		local plank =
			solid(m, cf, 0, h - 0.07, z, len, 0.14, pw, if i % 2 == 0 then wood else pale(wood, 0.06), M.Wood, "Bench")
		if i == 2 then
			m.PrimaryPart = plank
		end
	end
	for _, s in { -1, 1 } do
		local x = s * (len / 2 - 0.3)
		for _, z in { -deep / 2 + 0.14, deep / 2 - 0.14 } do
			solid(m, cf, x, (h - 0.14) / 2, z, 0.18, h - 0.14, 0.18, frame, M.Wood, "Leg")
		end
		trim(m, cf, x, h - 0.24, 0, 0.14, 0.2, deep - 0.46, frame, M.Wood, "Apron")
		trim(m, cf, x, 0.34, 0, 0.12, 0.14, deep - 0.46, frame, M.Wood, "Foot")
	end
	trim(m, cf, 0, 0.34, 0, len - 0.72, 0.12, 0.14, frame, M.Wood, "Stretcher")
	for _, z in { -deep / 2 + 0.14, deep / 2 - 0.14 } do
		trim(m, cf, 0, h - 0.24, z, len - 0.78, 0.2, 0.1, frame, M.Wood, "Apron")
	end
	return true
end

-- "mailboxwall": the lobby's bank of mailboxes, on the old block (which is its body, as it
-- was). `cf`: the middle of its face, +Z out into the lobby; `w` wide, `h` high. A frame round
-- its face, and `rows` by `cols` doors: each a plate with a lock, a card holder (blank) and a
-- slot under it. Kept old: a block with three lines across it.
function RoomLooks.mailboxes(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	t: number,
	rows: number,
	cols: number,
	color: Color3
): boolean
	if not Looks.prop("mailboxwall") then
		return false
	end
	local m = piece("Mailboxes", parent)
	m.PrimaryPart = solid(m, cf, 0, 0, -t / 2, w, h, t, color, M.Metal, "Mailboxes")
	local edge = dark(color, 0.35)
	for _, s in { -1, 1 } do
		trim(m, cf, 0, s * (h / 2 - 0.06), 0.02, w, 0.12, 0.04, edge, M.Metal, "Frame")
		trim(m, cf, s * (w / 2 - 0.06), 0, 0.02, 0.12, h - 0.24, 0.04, edge, M.Metal, "Frame")
	end
	local cw, rh = (w - 0.24) / cols, (h - 0.24) / rows
	local door = pale(color, 0.12)
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			local x = -w / 2 + 0.12 + cw * (c + 0.5)
			local y = -h / 2 + 0.12 + rh * (r + 0.5)
			trim(m, cf, x, y, 0.015, cw - 0.08, rh - 0.08, 0.03, door, M.Metal, "BoxDoor")
			rod(
				m,
				at(cf, x + cw / 2 - 0.2, y, 0.035),
				0.12,
				0.02,
				"z",
				Color3.fromRGB(196, 190, 170),
				M.Metal,
				"BoxLock"
			)
			trim(
				m,
				cf,
				x - 0.08,
				y + rh / 2 - 0.26,
				0.033,
				cw - 0.5,
				0.16,
				0.012,
				Color3.fromRGB(222, 220, 210),
				SMOOTH,
				"Card"
			)
			trim(m, cf, x - 0.08, y - rh / 2 + 0.2, 0.032, cw - 0.4, 0.05, 0.01, SOOT, SMOOTH, "Slot")
		end
	end
	return true
end

-- "roundhandrail": a stair's handrail from a to b, `d` thick: round, loose on its brackets as
-- the square one was (it stops nothing; a look meets it).
function RoomLooks.handrail(parent: Instance, a: Vector3, b: Vector3, d: number, color: Color3): boolean
	if not Looks.prop("roundhandrail") then
		return false
	end
	local p = tube(parent, a, b, d, color, M.Wood, "Handrail")
	p.CanQuery = true
	p.CanTouch = true
	return true
end

return RoomLooks
