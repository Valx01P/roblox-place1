-- ModuleScript → Server.Nights.Career.Neighborhood.Boutique
-- The designer boutique (kind "Boutique", tier 3; phase 2d additions): the shop plot's third
-- variant, with the electronics store and the jewelry store, as the town's seed picks. A charcoal
-- rendered box, 46 × 30, at the back of its plot behind a parking lot.
--   • The glass storefront: six tall panes from the floor up (CareerWindow + CarSmash) either
--     side of a locked glass door, under a black canopy, with no wall in front: you can drive in
--     through the middle panes. The outer panes are window displays: dressed mannequins on low
--     plinths.
--   • The shop floor: rails of designer clothes, two more mannequins on a round plinth, tables of
--     folded knitwear, a wall of handbags and purses in lit cubbies, a shoe wall with a fitting
--     bench, a lit glass case of sunglasses and watches (its lid a breakable pane: CareerWindow,
--     attr Case = true), the cash desk with the till, and three fitting rooms behind curtains in
--     the back corner (the curtains block sight, not feet).
--   • Behind a locked staff door: the stock room (racks of boxed stock, a rail of bagged
--     garments, the packing table, the manager's desk and filing cabinet, the CareerSafe) and the
--     locked back door.
--   • Four cameras; two guards' patrols (the shop floor; the building and the lot).
-- Plot frame (LandmarkKit): local -Z faces the street. The building keeps 6 studs behind it; a
-- deeper plot just gets a longer lot. Layout is for the minimum plot, 80 × 60. No state is kept
-- between builds.

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local Furniture = require(script.Parent.Furniture)
local ShopLooks = require(script.Parent.ShopLooks)
local OutLooks = require(script.Parent.OutLooks)

local Boutique = {}

local M = Parts.M
local C = Parts.C
local K = Kit.C

local FLOOR = 1.0 -- the shop floor above the ground
local H = 13 -- storey height (floor to ceiling)
local BX0, BX1, BZ0, BZ1 = -23, 23, -6, 24 -- outside walls' centre lines
local PART_Z = 13 -- the shop floor in front of this wall, the stock room behind
local IN = 0.4 -- half an outside wall
local IW = 0.25 -- half an inside wall
local DECK = FLOOR + 2.2 -- the glass case's velvet deck
local LID = FLOOR + 3.7 -- the top of its glass
local RAIL_H = 4.6 -- a clothes rail's tube above the floor

local RENDER = Color3.fromRGB(50, 50, 54) -- the charcoal front
local PLASTER = Color3.fromRGB(236, 232, 226)
local OAK = Color3.fromRGB(186, 154, 116)
local LACQUER = Color3.fromRGB(28, 28, 30)
local BRASS = Color3.fromRGB(176, 146, 86)
local TAUPE = Color3.fromRGB(122, 108, 98)
local SUEDE = Color3.fromRGB(150, 132, 118)
local SKIN = Color3.fromRGB(224, 220, 214) -- the mannequins' matte white
local GLOW = Color3.fromRGB(255, 240, 220)

-- Designer colours: garments, bags, shoes (muted, no logos anywhere).
local CLOTH = {
	Color3.fromRGB(176, 138, 96), -- camel
	Color3.fromRGB(30, 30, 32), -- black
	Color3.fromRGB(226, 220, 206), -- ivory
	Color3.fromRGB(40, 48, 72), -- navy
	Color3.fromRGB(100, 36, 46), -- burgundy
	Color3.fromRGB(92, 96, 64), -- olive
	Color3.fromRGB(70, 70, 74), -- charcoal
	Color3.fromRGB(204, 164, 156), -- blush
	Color3.fromRGB(92, 110, 130), -- slate blue
}
local LEATHER = {
	Color3.fromRGB(164, 112, 70),
	Color3.fromRGB(30, 28, 28),
	Color3.fromRGB(100, 36, 46),
	Color3.fromRGB(222, 212, 194),
	Color3.fromRGB(130, 60, 40),
	Color3.fromRGB(92, 96, 64),
}
-- The mannequins' outfits: a top and trousers, or (no bottom) a dress in the top's colour.
local OUTFITS: { { top: Color3, bottom: Color3? } } = {
	{ top = CLOTH[1], bottom = CLOTH[2] }, -- a camel coat over black trousers
	{ top = CLOTH[2] }, -- a black dress
	{ top = CLOTH[4], bottom = CLOTH[4] }, -- a navy suit
	{ top = CLOTH[5] }, -- a burgundy dress
	{ top = CLOTH[3], bottom = CLOTH[6] }, -- an ivory knit, olive trousers
	{ top = CLOTH[7], bottom = CLOTH[7] }, -- a charcoal suit
}

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- A part in the local frame `cf` (centre `at`), solid or decorative.
local function put(
	parent: Instance,
	cf: CFrame,
	size: Vector3,
	at: Vector3,
	color: Color3,
	material: Enum.Material,
	solid: boolean,
	props: { [string]: any }?
): Part
	if solid then
		return Parts.part(parent, size, cf * CFrame.new(at), color, material, props)
	end
	return Parts.deco(parent, size, cf * CFrame.new(at), color, material, props)
end

-- A dressed mannequin standing at local (x, y, z), facing `yaw` (0 = the street). Its legs and
-- torso are solid; the stand, arms, neck and head are trim. A stocked Career/Mannequin wins.
local function mannequin(b: Kit.B, parent: Instance, x: number, y: number, z: number, yaw: number, look: number)
	local cf = Kit.cf(b, x, y, z, yaw)
	if Kit.store("Mannequin", parent, cf, Vector3.new(2.3, 6.6, 1.3)) then
		return
	end
	local o = OUTFITS[(look - 1) % #OUTFITS + 1]
	local V3 = Vector3.new
	Parts.disc(parent, cf.Position + V3(0, 0.05, 0), 1.5, 0.1, LACQUER, M.Metal, {
		Name = "Stand",
		CastShadow = false,
	})
	local bottom = o.bottom
	if bottom then
		-- Trousers to the floor, and shoes.
		for _, sx in { -0.3, 0.3 } do
			put(parent, cf, V3(0.5, 3.1, 0.55), V3(sx, 1.65, 0), bottom, M.Fabric, true, { Name = "Leg" })
			put(parent, cf, V3(0.5, 0.25, 0.8), V3(sx, 0.225, -0.12), LACQUER, M.SmoothPlastic, false)
		end
	else
		-- A dress to the knee over bare calves.
		for _, sx in { -0.28, 0.28 } do
			put(parent, cf, V3(0.32, 1.5, 0.36), V3(sx, 0.85, 0), SKIN, M.SmoothPlastic, true, { Name = "Leg" })
		end
		put(parent, cf, V3(1.6, 1.8, 0.95), V3(0, 2.5, 0), o.top, M.Fabric, true, { Name = "Skirt" })
	end
	put(parent, cf, V3(1.5, 2.1, 0.8), V3(0, 4.25, 0), o.top, M.Fabric, true, { Name = "Torso" })
	for _, sx in { -0.93, 0.93 } do
		put(parent, cf, V3(0.36, 2.2, 0.42), V3(sx, 4.15, 0), o.top, M.Fabric, false)
	end
	put(parent, cf, V3(0.34, 0.45, 0.34), V3(0, 5.5, 0), SKIN, M.SmoothPlastic, false)
	put(parent, cf, V3(0.9, 0.9, 0.9), V3(0, 6.05, 0), SKIN, M.SmoothPlastic, false, {
		Shape = Enum.PartType.Ball,
		Reflectance = 0.08,
	})
end

-- A clothes rail from local (ax, az) to (bx, bz) (along X or along Z): two uprights on flat
-- feet, the tube, and garments hanging off it (solid: you push past clothes, not through them).
-- `bagged`: stock in pale garment bags.
local function rail(b: Kit.B, parent: Instance, ax: number, az: number, bx: number, bz: number, bagged: boolean?)
	local alongX = math.abs(bx - ax) >= math.abs(bz - az)
	local len = if alongX then math.abs(bx - ax) else math.abs(bz - az)
	local cf = Kit.cf(b, (ax + bx) / 2, FLOOR, (az + bz) / 2, if alongX then 0 else math.pi / 2)
	local V3 = Vector3.new
	-- (what hangs on it: each garment's length and colour, drawn as the slabs always were)
	local items: { { x: number, h: number, color: Color3 } } = {}
	local x = -len / 2 + 0.45
	while x <= len / 2 - 0.45 do
		local h, color
		if bagged then
			h = 3.4
			color = Color3.fromRGB(214, 214, 218)
		else
			h = Parts.pick(b.rng, { 2.4, 2.6, 3.0, 3.2 })
			color = Parts.jitter(b.rng, Parts.pick(b.rng, CLOTH), 0.08)
		end
		table.insert(items, { x = x, h = h, color = color })
		x += if bagged then 0.5 else 0.56
	end
	-- (ShopLooks' rail, 2026-12-18: clothes on hangers; kept old, the slabs below)
	if ShopLooks.clothesRail(parent, cf, len, RAIL_H, items, bagged) then
		return
	end
	for _, s in { -len / 2, len / 2 } do
		put(parent, cf, V3(0.16, RAIL_H, 0.16), V3(s, RAIL_H / 2, 0), C.Steel, M.Metal, true, { Name = "RailPost" })
		put(parent, cf, V3(0.2, 0.12, 1.7), V3(s, 0.06, 0), C.Steel, M.Metal, false)
	end
	put(parent, cf, V3(len + 0.1, 0.14, 0.14), V3(0, RAIL_H - 0.07, 0), C.Steel, M.Metal, true, {
		Name = "Rail",
		CastShadow = false,
	})
	local top = RAIL_H - 0.07
	for _, it in items do
		local props = if bagged
			then { Name = "GarmentBag", CastShadow = false, Transparency = 0.25 }
			else { Name = "Garment", CastShadow = false }
		put(parent, cf, V3(0.2, it.h, 1.45), V3(it.x, top - it.h / 2, 0), it.color, M.Fabric, true, props)
	end
end

-- A low oak table of folded knitwear over local x0..x1 × z0..z1: two stacks at the ends, two loot
-- spots between them.
local function knitTable(b: Kit.B, parent: Instance, x0: number, x1: number, z0: number, z1: number, loot: { CFrame })
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local half = (x1 - x0) / 2
	-- (the stacks' colours: the four draws the slabs always took, the -x stack's two first)
	local colors: { Color3 } = {}
	for _ = 1, 4 do
		table.insert(colors, Parts.pick(b.rng, CLOTH))
	end
	local look = { base = LACQUER, top = OAK, metal = BRASS }
	if not ShopLooks.knitTable(parent, Kit.cf(b, cx, FLOOR, cz), x1 - x0, z1 - z0, colors, look) then
		Kit.box(b, parent, x0 + 0.35, x1 - 0.35, FLOOR, FLOOR + 2.4, z0 + 0.35, z1 - 0.35, LACQUER, M.Wood, {
			Name = "TableBase",
		})
		Kit.box(b, parent, x0, x1, FLOOR + 2.4, FLOOR + 2.6, z0, z1, OAK, M.Wood, { Name = "Table" })
		for si, s in { -1, 1 } do
			local x = cx + s * (half - 0.65)
			for j = 0, 1 do
				local y = FLOOR + 2.6 + j * 0.24
				local col = colors[(si - 1) * 2 + j + 1]
				Kit.dbox(b, parent, x - 0.5, x + 0.5, y, y + 0.24, cz - 0.4, cz + 0.4, col, M.Fabric)
			end
		end
	end
	Kit.grid(Kit.cf(b, cx, FLOOR + 2.6, cz), 3.2, 0, 2, 1, loot, b.rng)
end

-- A handbag (trim) set down on local CFrame `cf`: the bag and its handle.
local function handbag(parent: Instance, cf: CFrame, color: Color3)
	local V3 = Vector3.new
	put(parent, cf, V3(1.0, 0.75, 0.42), V3(0, 0.375, 0), color, M.Fabric, false)
	put(parent, cf, V3(0.62, 0.08, 0.08), V3(0, 1.08, 0), color, M.Fabric, false)
	for _, sx in { -0.27, 0.27 } do
		put(parent, cf, V3(0.08, 0.36, 0.08), V3(sx, 0.9, 0), color, M.Fabric, false)
	end
end

-- A pair of shoes (trim) on local CFrame `cf`.
local function shoes(parent: Instance, cf: CFrame, color: Color3)
	for _, sx in { -0.22, 0.22 } do
		put(parent, cf, Vector3.new(0.34, 0.32, 0.95), Vector3.new(sx, 0.16, 0), color, M.SmoothPlastic, false)
	end
end

-- A lit glass display case over local x0..x1 × z0..z1 (as the jewelry store's): a lacquered
-- cabinet, a suede deck under a glass box with a light strip, the lid a breakable pane.
-- nx × nz loot spots on the deck.
local function displayCase(
	b: Kit.B,
	parent: Instance,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	nx: number,
	nz: number,
	loot: { CFrame }
)
	local gt = 0.12
	local top = LID - 0.15
	-- (ShopLooks' case, 2026-12-18: the same cabinet, deck and panes in the same places, finer;
	-- the lid and the spots stay this file's. Kept old, the boxes below)
	local new = ShopLooks.displayCase(parent, Kit.cf(b, (x0 + x1) / 2, FLOOR, (z0 + z1) / 2), x1 - x0, z1 - z0, {
		cabinet = LACQUER,
		metal = BRASS,
		cloth = SUEDE,
		glow = GLOW,
		deck = DECK - FLOOR,
		top = top - FLOOR,
		lid = LID - FLOOR,
		nx = nx,
		nz = nz,
	})
	local function glass(ax0: number, ax1: number, az0: number, az1: number)
		Kit.box(b, parent, ax0, ax1, DECK, top, az0, az1, C.Glass, M.Glass, {
			Name = "CaseGlass",
			Transparency = 0.72,
			CastShadow = false,
		})
	end
	if not new then
		Kit.box(b, parent, x0, x1, FLOOR, DECK, z0, z1, LACQUER, M.Wood, { Name = "DisplayCase" })
		Kit.dbox(b, parent, x0 - 0.04, x1 + 0.04, FLOOR + 0.1, FLOOR + 0.25, z0 - 0.04, z1 + 0.04, BRASS, M.Metal)
		Kit.dbox(b, parent, x0 + 0.12, x1 - 0.12, DECK, DECK + 0.04, z0 + 0.12, z1 - 0.12, SUEDE, M.Fabric)
		glass(x0, x1, z0, z0 + gt)
		glass(x0, x1, z1 - gt, z1)
		glass(x0, x0 + gt, z0 + gt, z1 - gt)
		glass(x1 - gt, x1, z0 + gt, z1 - gt)
	end
	-- The lid: a pane facing up (Handling finds its normal on its thin axis).
	local lid = Kit.box(b, b.windowsFolder, x0, x1, top, LID, z0, z1, C.Glass, M.Glass, {
		Name = "CaseLid",
		Transparency = 0.6,
		CastShadow = false,
	})
	CollectionService:AddTag(lid, "CareerWindow")
	lid:SetAttribute("HouseId", b.id)
	lid:SetAttribute("Floor", 0)
	lid:SetAttribute("Inward", -Vector3.yAxis)
	lid:SetAttribute("Case", true)
	table.insert(b.house.windows, lid)
	if not new then
		Kit.dbox(b, parent, x0 + 0.2, x1 - 0.2, top - 0.14, top - 0.04, z0 + gt, z0 + gt + 0.12, GLOW, M.Neon)
		for _, z in { z0, z1 } do
			Kit.dbox(b, parent, x0 - 0.03, x1 + 0.03, top - 0.05, LID + 0.03, z - 0.03, z + 0.03, BRASS, M.Metal)
		end
	end
	Kit.grid(
		Kit.cf(b, (x0 + x1) / 2, DECK + 0.04, (z0 + z1) / 2),
		(x1 - x0) - 1.2,
		(z1 - z0) - 0.9,
		nx,
		nz,
		loot,
		b.rng
	)
end

function Boutique.build(parent: Instance, plot: Kit.Plot): { [string]: any }
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "Boutique",
		name = "the boutique",
		kind = "Boutique",
		tier = 3,
		floors = 1,
		seed = 5113,
		trim = LACQUER,
	})
	local house = b.house
	-- Anchor the building to the back of the plot (a deeper plot gets a longer lot).
	local oz = D / 2 - 30
	b.frame = plot.cf * CFrame.new(0, 0, oz)
	local FE = -D / 2 - oz -- the plot's front edge (local)
	local BE = D / 2 - oz -- its back edge
	local SW = math.min(W / 2, BX1 + 8) -- the paved walks' outer edge
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)
	local shell, inner, grounds = b.shell, b.interior, b.grounds

	-- Ground: paint under the paving, then the lot, the sidewalk, the walks round it. -------------
	Kit.paint(b, -W / 2 + 1, FE + 1, W / 2 - 1, BZ0 - 1, M.Concrete)
	Kit.paint(b, -SW, BZ0 - 1, SW, BE - 1, M.Concrete)
	Kit.slab(b, grounds, -W / 2, W / 2, FE, BZ0 - 6, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Lot" })
	if roadEdge < FE - 0.5 then
		Kit.slab(b, grounds, -14, 14, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Apron" })
	end
	Kit.slab(b, grounds, BX0 - 4, BX1 + 4, BZ0 - 6, BZ0 - IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, {
		Name = "Sidewalk",
	})
	Kit.slab(b, grounds, -SW, BX0 - IN, BZ0 - IN, BE, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	Kit.slab(b, grounds, BX1 + IN, SW, BZ0 - IN, BE, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	Kit.slab(b, grounds, BX0 - IN, BX1 + IN, BZ1 + IN, BE, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	for i = 0, 7 do
		local x = -21 + i * 6
		Kit.stripe(b, grounds, x - 0.15, x + 0.15, BZ0 - 17, BZ0 - 7, 0.2)
	end
	Kit.stripe(b, grounds, -21, 21, BZ0 - 17.3, BZ0 - 17, 0.2)
	-- Low hedges either side of the sidewalk; a planter with a clipped ball at each front corner.
	for _, sx in { -1, 1 } do
		Kit.hedge(b, grounds, sx * (BX1 + 4.4), sx * (BX1 + 6), BZ0 - 6, BZ0 + 10, 2.4)
		local px = sx * (BX1 - 1.4)
		-- (OutLooks, 2026-12-18: a panelled planter with a two-tier ball. Kept old, a box and a ball.)
		if not OutLooks.planter(grounds, Kit.cf(b, px, 0.5, BZ0 - 1.6), 1.6, 1.4, 1.6, LACQUER, K.Hedge) then
			Kit.box(b, grounds, px - 0.8, px + 0.8, 0.5, 1.9, BZ0 - 2.4, BZ0 - 0.8, LACQUER, M.SmoothPlastic, {
				Name = "Planter",
			})
			Parts.part(grounds, Vector3.new(1.6, 1.6, 1.6), Kit.cf(b, px, 2.6, BZ0 - 1.6), K.Hedge, M.Grass, {
				Name = "Topiary",
				Shape = Enum.PartType.Ball,
			})
		end
	end

	-- Floor: pale oak on the shop floor, sealed concrete behind. ------------------------------------
	Kit.box(b, shell, BX0 - IN, BX1 + IN, -0.8, FLOOR - 0.2, BZ0 - IN, BZ1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	Kit.box(b, shell, BX0 - IN, BX1 + IN, FLOOR - 0.2, FLOOR, BZ0 - IN, PART_Z, OAK, M.WoodPlanks, { Name = "Floor" })
	Kit.box(
		b,
		shell,
		BX0 - IN,
		BX1 + IN,
		FLOOR - 0.2,
		FLOOR,
		PART_Z,
		BZ1 + IN,
		Color3.fromRGB(150, 148, 144),
		M.Concrete,
		{ Name = "Floor" }
	)
	b.model.PrimaryPart = b.shell:FindFirstChild("Foundation") :: BasePart

	-- Outside walls. --------------------------------------------------------------------------------
	local function store(c: number, w: number): Kit.Op
		return { c = c, w = w, kind = "store", bottom = 0.05, top = 10 }
	end
	Kit.shell(b, 0, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, FLOOR, H, 0, RENDER, M.Concrete, PLASTER, {
		front = {
			store(-19.5, 5),
			store(-13, 7),
			store(-6.25, 5.5),
			{
				c = 0,
				w = 4.6,
				kind = "door",
				style = "glass",
				doorKind = "Front",
				key = Kit.KEY,
				label = "Front door",
			},
			store(6.25, 5.5),
			store(13, 7),
			store(19.5, 5),
		},
		back = {
			{
				c = -14,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Back door",
				leaf = Color3.fromRGB(110, 114, 118),
				leafMaterial = M.Metal,
			},
			{ c = 14, w = 4, kind = "window", bottom = 4.2, top = 7.4 },
		},
		right = {
			{ c = 16.5, w = 4, kind = "window", bottom = 4.2, top = 7.4 },
		},
	})
	-- Black frames over the storefront's narrow piers.
	for _, x in { -16.75, -9.25, 9.25, 16.75 } do
		Kit.dbox(b, shell, x - 0.3, x + 0.3, FLOOR, FLOOR + 10.2, BZ0 - 0.7, BZ0 + 0.1, LACQUER, M.Metal)
	end
	Kit.dbox(b, inner, BX0 + IN, BX1 - IN, FLOOR + 10.2, FLOOR + 11.2, BZ0 + IN, BZ0 + 1.2, LACQUER, M.Metal)

	-- Inside wall: the staff door to the stock room. --------------------------------------------------
	Kit.wall(b, {
		a = V(BX0, PART_Z),
		b = V(BX1, PART_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		inset = IN,
		color = PLASTER,
		ops = {
			{
				c = -16,
				w = 4.2,
				kind = "door",
				label = "Staff door",
				key = Kit.KEY,
				swing = 1,
				inside = 1, -- (the stock room, behind the wall)
				leaf = Color3.fromRGB(64, 62, 60),
			},
		},
	})

	-- Ceiling / roof, parapet, the canopy. ---------------------------------------------------------------
	local roofY = FLOOR + H + 0.8
	Kit.box(b, shell, BX0 - IN, BX1 + IN, FLOOR + H, roofY, BZ0 - IN, BZ1 + IN, PLASTER, M.SmoothPlastic, {
		Name = "Roof",
	})
	for _, r in
		{
			{ BX0 - IN, BX1 + IN, BZ0 - IN, BZ0 },
			{ BX0 - IN, BX1 + IN, BZ1, BZ1 + IN },
			{ BX0 - IN, BX0, BZ0, BZ1 },
			{ BX1, BX1 + IN, BZ0, BZ1 },
		}
	do
		Kit.dbox(b, shell, r[1], r[2], roofY, roofY + 2.2, r[3], r[4], RENDER, M.Concrete)
	end
	-- (OutLooks: a condenser on its rails. Kept old, the plain box.)
	if not OutLooks.condenser(shell, Kit.cf(b, 7, roofY, 18.5), 6, 5, 2.76) then
		Kit.dbox(b, shell, 4, 10, roofY, roofY + 3, 16, 21, Color3.fromRGB(150, 152, 150), M.Metal) -- an AC unit
	end
	local canopyY = FLOOR + 10.6
	Kit.box(b, shell, BX0 - 0.6, BX1 + 0.6, canopyY, canopyY + 0.5, BZ0 - 4.5, BZ0 - IN, LACQUER, M.Fabric, {
		Name = "Canopy",
		CastShadow = true,
	})
	Kit.dbox(b, shell, BX0 - IN, BX1 + IN, canopyY + 0.5, FLOOR + H, BZ0 - 1.0, BZ0 - IN, LACQUER, M.Metal)
	-- A plain brass plate over the door (no lettering) and a brass edge along the canopy.
	Kit.dbox(b, shell, -7, 7, canopyY + 1.0, canopyY + 2.4, BZ0 - 1.12, BZ0 - 1.0, BRASS, M.Metal)
	Kit.dbox(b, shell, BX0 - 0.6, BX1 + 0.6, canopyY + 0.5, canopyY + 0.62, BZ0 - 4.6, BZ0 - 4.4, BRASS, M.Metal)
	-- (OutLooks: the cloth canopy's valance, ribs and tie rods; the plate's frame, and what the
	-- shop sells on it as plain shapes.)
	OutLooks.awning(
		shell,
		Kit.cf(b, (BX0 + BX1) / 2, canopyY, BZ0 - IN),
		BX1 - BX0 + 1.2,
		4.1,
		0.5,
		{ color = LACQUER, valance = LACQUER, accent = BRASS, rise = 1.6, back = 0.6, clear = { -8, 8 } }
	)
	OutLooks.shopSign(
		shell,
		Kit.cf(b, 0, canopyY + 1.7, BZ0 - 1.12),
		14,
		1.4,
		0.12,
		{ "hanger", "bag", "hanger" },
		LACQUER,
		BRASS,
		Color3.fromRGB(120, 98, 56)
	)
	for _, x in { -12, 12 } do
		Kit.spot(b, shell, Vector3.new(x, canopyY - 0.1, BZ0 - 2.4), Vector3.new(x, 0, BZ0 - 4), 22, 120, 1.2, {
			head = Vector3.new(1.0, 1.0, 0.2),
			color = Color3.fromRGB(255, 232, 204),
			headColor = GLOW,
		})
	end

	-- The window displays: a mannequin pair on a low plinth behind each outer pane. ----------------
	local look = 0
	for _, sx in { -1, 1 } do
		local x0, x1 = if sx < 0 then BX0 + 1.2 else 10.4, if sx < 0 then -10.4 else BX1 - 1.2
		-- (its front is the shop's side, +z: ShopLooks' front is -Z)
		local plinthCf = Kit.cf(b, (x0 + x1) / 2, FLOOR, (BZ0 + IN + BZ0 + 2.6) / 2, math.pi)
		local plinthLook = { w = x1 - x0, d = 2.6 - IN, color = OAK, metal = BRASS, felt = TAUPE }
		if not ShopLooks.plinth(inner, plinthCf, 0.4, plinthLook) then
			Kit.box(b, inner, x0, x1, FLOOR, FLOOR + 0.4, BZ0 + IN, BZ0 + 2.6, OAK, M.Wood, { Name = "WindowPlinth" })
		end
		for _, x in { 13.5, 18.5 } do
			look += 1
			mannequin(b, inner, sx * x, FLOOR + 0.4, BZ0 + 1.5, 0, look)
		end
	end

	-- The shop floor. -----------------------------------------------------------------------------------
	local floorLoot: { CFrame } = {}
	-- Rails of clothes (two down the left, one on the right) and two tables of knitwear.
	rail(b, inner, -17.2, -0.5, -17.2, 6.5)
	rail(b, inner, -12.6, -0.5, -12.6, 6.5)
	rail(b, inner, 12.2, -1, 12.2, 5)
	knitTable(b, inner, -9.5, -4.5, 1.6, 4.4, floorLoot)
	knitTable(b, inner, 3, 8, 5.0, 7.2, floorLoot)
	-- A round plinth with two more mannequins, back to back.
	if
		not ShopLooks.plinth(
			inner,
			Kit.cf(b, 7, FLOOR, 1.5),
			0.4,
			{ dia = 3.6, color = OAK, metal = BRASS, felt = TAUPE }
		)
	then
		Parts.post(inner, Kit.pos(b, 7, FLOOR, 1.5), 0.4, 3.6, OAK, M.Wood, { Name = "Plinth" })
	end
	mannequin(b, inner, 7, FLOOR + 0.4, 0.8, 0, 5)
	mannequin(b, inner, 7, FLOOR + 0.4, 2.3, math.pi, 6)
	-- A soft rug down the aisle from the door.
	Kit.dbox(b, inner, -2.6, 2.6, FLOOR, FLOOR + 0.04, BZ0 + IN, 8.6, TAUPE, M.Fabric)

	-- The handbag wall (left): lit oak cubbies over a lacquered plinth. -------------------------------
	local bagLoot: { CFrame } = {}
	do
		local x0, x1 = BX0 + IN, BX0 + IN + 1.6
		local z0, z1 = -1, 11
		local mid = (x0 + x1) / 2
		-- (the spots, and the bags' colours: a cubby's two spots, then its low bag's and its top
		-- bag's, the draws in the order they always came)
		local colors: { Color3 } = {}
		for i = 0, 3 do
			local z = z0 + 1.5 + i * 3
			for _, y in { FLOOR + 3.0, FLOOR + 5.0 } do
				table.insert(bagLoot, Kit.cf(b, mid, y, z, -math.pi / 2 + b.rng:NextNumber(-0.2, 0.2)))
			end
			table.insert(colors, Parts.pick(b.rng, LEATHER))
			table.insert(colors, Parts.pick(b.rng, LEATHER))
		end
		local bagLook = { base = LACQUER, wood = OAK, cloth = TAUPE, metal = BRASS, glow = GLOW }
		local wallCf = Kit.cf(b, mid, FLOOR, (z0 + z1) / 2, -math.pi / 2)
		-- (ShopLooks' wall, 2026-12-18; kept old, the build below)
		if not ShopLooks.bagWall(inner, wallCf, z1 - z0, x1 - x0, colors, bagLook) then
			Kit.box(b, inner, x0, x1, FLOOR, FLOOR + 1.0, z0 - 0.08, z1 + 0.08, LACQUER, M.Wood, { Name = "BagPlinth" })
			Kit.dbox(b, inner, x0, x0 + 0.08, FLOOR + 1.0, FLOOR + 7.0, z0, z1, TAUPE, M.Fabric)
			for _, y in { FLOOR + 3.0, FLOOR + 5.0, FLOOR + 7.0 } do
				Kit.box(b, inner, x0, x1, y - 0.12, y, z0 - 0.08, z1 + 0.08, OAK, M.Wood, { Name = "Shelf" })
				Kit.dbox(b, inner, x1 - 0.3, x1 - 0.12, y - 0.16, y - 0.12, z0, z1, GLOW, M.Neon)
			end
			for i = 0, 4 do
				local z = z0 + i * 3
				Kit.box(b, inner, x0, x1, FLOOR + 1.0, FLOOR + 6.88, z - 0.08, z + 0.08, OAK, M.Wood, {
					Name = "Divider",
				})
			end
			for i = 0, 3 do
				local z = z0 + 1.5 + i * 3
				handbag(inner, Kit.cf(b, mid, FLOOR + 1.0, z, -math.pi / 2), colors[i * 2 + 1])
				handbag(inner, Kit.cf(b, mid, FLOOR + 7.0, z, -math.pi / 2), colors[i * 2 + 2])
			end
		end
	end

	-- The shoe wall (right) and the fitting bench in front of it. --------------------------------------
	local shoeLoot: { CFrame } = {}
	do
		local x0, x1 = BX1 - IN - 1.3, BX1 - IN
		local z0, z1 = -2.6, 5.4
		local mid = (x0 + x1) / 2
		-- (the spots, and the pairs' colours: a half's two spots, then its three pairs', the
		-- draws in the order they always came)
		local colors: { Color3 } = {}
		for _, z in { z0 + 2, z1 - 2 } do
			for _, y in { FLOOR + 2.2, FLOOR + 3.6 } do
				table.insert(shoeLoot, Kit.cf(b, mid, y, z, math.pi / 2 + b.rng:NextNumber(-0.25, 0.25)))
			end
			for _ = 1, 3 do
				table.insert(colors, Parts.pick(b.rng, LEATHER))
			end
		end
		local shoeLook = { base = LACQUER, wood = OAK, cloth = TAUPE }
		local wallCf = Kit.cf(b, mid, FLOOR, (z0 + z1) / 2, math.pi / 2)
		-- (ShopLooks' wall, 2026-12-18; kept old, the build below)
		if not ShopLooks.shoeWall(inner, wallCf, z1 - z0, x1 - x0, colors, shoeLook) then
			Kit.box(
				b,
				inner,
				x0,
				x1,
				FLOOR,
				FLOOR + 0.8,
				z0 - 0.08,
				z1 + 0.08,
				LACQUER,
				M.Wood,
				{ Name = "ShoePlinth" }
			)
			Kit.dbox(b, inner, x1 - 0.08, x1, FLOOR + 0.8, FLOOR + 7.6, z0, z1, TAUPE, M.Fabric)
			for _, z in { z0, (z0 + z1) / 2, z1 } do
				Kit.box(b, inner, x0, x1, FLOOR + 0.8, FLOOR + 7.6, z - 0.08, z + 0.08, OAK, M.Wood, {
					Name = "Upright",
				})
			end
			for _, y in { FLOOR + 2.2, FLOOR + 3.6, FLOOR + 5.0, FLOOR + 6.4 } do
				Kit.box(b, inner, x0, x1, y - 0.1, y, z0 - 0.08, z1 + 0.08, OAK, M.Wood, { Name = "Shelf" })
			end
			for i, z in { z0 + 2, z1 - 2 } do
				for j, y in { FLOOR + 0.8, FLOOR + 5.0, FLOOR + 6.4 } do
					shoes(inner, Kit.cf(b, mid, y, z, math.pi / 2), colors[(i - 1) * 3 + j])
				end
			end
		end
		if Furniture.detailed then -- (a cushion on a dark frame, the seat where the block's top was)
			Kit.piece(b, inner, "bench", 18, FLOOR, 1.3, 0, { w = 2.8, d = 2.2, h = 1.5, padded = SUEDE })
		else
			Kit.box(b, inner, 16.6, 19.4, FLOOR, FLOOR + 1.5, 0.2, 2.4, SUEDE, M.Fabric, { Name = "FittingBench" })
		end
	end

	-- The fitting rooms: three cubicles in the back corner, curtains across their fronts. -----------
	local fitLoot: { CFrame } = {}
	do
		local fx0, fx1 = 13.4, BX1 - IN
		local fz0, fz1 = 8.2, PART_Z - IW
		local cw = (fx1 - fx0) / 3
		for i = 0, 2 do
			local x = fx0 + i * cw
			Kit.box(b, inner, x - 0.1, x + 0.1, FLOOR, FLOOR + 8, fz0, fz1, PLASTER, M.SmoothPlastic, {
				Name = "Partition",
			})
			local cx = x + cw / 2
			-- A bench and a long mirror at the back of each.
			if Furniture.detailed then -- (a cushion on a dark frame, the seat where the block's top was)
				Kit.piece(b, inner, "bench", cx, FLOOR, fz1 - 0.4, 0, { w = 2, d = 0.8, h = 1.6, padded = SUEDE })
			else
				Kit.box(
					b,
					inner,
					cx - 1.0,
					cx + 1.0,
					FLOOR,
					FLOOR + 1.6,
					fz1 - 0.8,
					fz1,
					LACQUER,
					M.Wood,
					{ Name = "Bench" }
				)
			end
			-- (ShopLooks' mirror: the same glass in a brass frame; kept old, the bare glass)
			if not ShopLooks.mirror(inner, Kit.cf(b, cx, FLOOR + 4.8, fz1 - 0.05), 1.6, 4.8, BRASS) then
				Kit.dbox(
					b,
					inner,
					cx - 0.8,
					cx + 0.8,
					FLOOR + 2.4,
					FLOOR + 7.2,
					fz1 - 0.07,
					fz1,
					Color3.fromRGB(184, 192, 196),
					M.Glass,
					{ Reflectance = 0.3 }
				)
			end
			table.insert(fitLoot, Kit.cf(b, cx, FLOOR + 1.6, fz1 - 0.4, math.pi + b.rng:NextNumber(-0.3, 0.3)))
			-- The curtain: drawn shut, half open, open (bunched at one side). It hides you from
			-- sight (CanQuery) but you walk through it.
			local open = ({ 0, 0.5, 0.82 })[i + 1]
			local c0, c1 = x + 0.12 + (cw - 0.24) * open, x + cw - 0.12
			Kit.box(b, inner, c0, c1, FLOOR + 0.5, FLOOR + 7.6, fz0 - 0.15, fz0 - 0.05, TAUPE, M.Fabric, {
				Name = "Curtain",
				CanCollide = false,
				CanTouch = false,
				CastShadow = false,
			})
			-- (ShopLooks' folds over the cloth, which still does the hiding)
			ShopLooks.curtain(inner, Kit.cf(b, (c0 + c1) / 2, FLOOR + 4.05, fz0 - 0.1), c1 - c0, 7.1, TAUPE)
		end
		Kit.dbox(b, inner, fx0 - 0.1, fx1, FLOOR + 7.6, FLOOR + 8, fz0 - 0.2, fz0 + 0.05, PLASTER, M.SmoothPlastic)
	end

	-- The case of sunglasses and watches, and the cash desk. ------------------------------------------
	local caseLoot: { CFrame } = {}
	displayCase(b, inner, 4.4, 10.8, 9.2, 11.6, 3, 2, caseLoot)
	local counterLoot: { CFrame } = {}
	local deskLook = { color = LACQUER, material = M.Wood, top = K.Marble, topMaterial = M.Marble, inlay = BRASS }
	if not ShopLooks.counter(inner, Kit.cf(b, -1, FLOOR, 10.1), 7, 1.8, 3.4, deskLook) then
		Kit.box(b, inner, -4.5, 2.5, FLOOR, FLOOR + 3.2, 9.2, 11.0, LACQUER, M.Wood, { Name = "Counter" })
		Kit.box(b, inner, -4.55, 2.55, FLOOR + 3.2, FLOOR + 3.4, 9.15, 11.05, K.Marble, M.Marble, {
			Name = "CounterTop",
		})
	end
	local tillCf = Kit.cf(b, 1.2, FLOOR + 3.4, 10.1, math.pi)
	if Kit.real then
		-- (2026-12-15, the shop's money is in its till: the register is the loot itself, on a spot
		-- of its own that's always full, where the dressing one stood. Career/LootPlaces.)
		table.insert(counterLoot, tillCf)
		Kit.mark(counterLoot, "register")
	elseif not Kit.store("CashRegister", inner, tillCf, Vector3.new(1.8, 1.4, 1.6)) then
		Parts.part(inner, Vector3.new(1.6, 0.6, 1.4), tillCf * CFrame.new(0, 0.3, 0), C.Black, M.SmoothPlastic, {
			Name = "Till",
		})
		Parts.deco(
			inner,
			Vector3.new(1.3, 0.9, 0.12),
			tillCf * CFrame.new(0, 1.0, 0.3) * CFrame.Angles(math.rad(-15), 0, 0),
			Color3.fromRGB(30, 34, 40),
			M.Glass
		)
	end
	table.insert(counterLoot, Kit.cf(b, -1.6, FLOOR + 3.4, 10.1, math.pi))
	-- Tissue and folded carrier bags at the far end (trim).
	local tissue = Color3.fromRGB(238, 234, 228)
	if not ShopLooks.tissue(inner, Kit.cf(b, -3.6, FLOOR + 3.4, 10.1, math.pi), tissue, BRASS) then
		Kit.dbox(b, inner, -4.2, -3.0, FLOOR + 3.4, FLOOR + 3.9, 9.5, 10.7, tissue, M.SmoothPlastic)
	end

	-- Warm ceiling lights over the floor.
	for _, x in { -12, 0, 12 } do
		for _, z in { -1, 7 } do
			Kit.ceiling(b, inner, x, FLOOR + H, z, 24, {
				panel = Vector3.new(1.6, 0.15, 1.6),
				color = Color3.fromRGB(255, 236, 210),
				brightness = 1.1,
			})
		end
	end
	Kit.room(b, "shop floor", 0, floorLoot)
	Kit.room(b, "handbag display", 0, bagLoot)
	Kit.room(b, "shoe display", 0, shoeLoot)
	Kit.room(b, "shop fitting rooms", 0, fitLoot)
	Kit.room(b, "display case", 0, caseLoot)
	Kit.room(b, "shop counter", 0, counterLoot)

	-- The stock room. -------------------------------------------------------------------------------------
	local stockLoot: { CFrame } = {}
	local backIn = BZ1 - IN
	Kit.add(stockLoot, Kit.piece(b, inner, "shelfrack", BX0 + IN + 1.0, FLOOR, 18.5, -math.pi / 2, { w = 6 }).loot)
	Kit.add(stockLoot, Kit.piece(b, inner, "shelfrack", -5.5, FLOOR, backIn - 1.0, 0, { w = 6 }).loot)
	Kit.add(stockLoot, Kit.piece(b, inner, "workbench", 3.5, FLOOR, backIn - 1.3, 0, { w = 7 }).loot)
	for _, x in { 0.5, 9 } do
		Kit.add(stockLoot, Kit.piece(b, inner, "boxes", x, FLOOR, PART_Z + IW + 1.4, 0).loot)
	end
	rail(b, inner, -9, 18.2, -2, 18.2, true)
	-- A garment steamer by the rail (trim on a solid foot).
	if not ShopLooks.steamer(inner, Kit.cf(b, -0.8, FLOOR, 18.2), 0.8, 0.6, 4.2, C.Steel) then
		Kit.box(b, inner, -1.2, -0.4, FLOOR, FLOOR + 0.6, 17.8, 18.6, C.Steel, M.Metal, { Name = "Steamer" })
		Kit.column(b, inner, -0.8, FLOOR + 0.6, 18.2, 4.2, 0.12, C.Steel, M.Metal)
	end
	-- The manager's corner: desk, filing cabinet, the safe.
	local deskZ = backIn - 1.9
	local desk = Kit.store("OfficeDesk", inner, Kit.cf(b, 12.5, FLOOR, deskZ), Vector3.new(4.6, 3, 3.8))
	if desk then
		local top = Kit.topOf(desk) - b.frame.Position.Y
		table.insert(stockLoot, Kit.cf(b, 11.4, top, deskZ + 0.9))
		table.insert(stockLoot, Kit.cf(b, 13.6, top, deskZ + 0.9))
		Kit.mark(stockLoot, "desk", 2) -- (Kit.real: what the spots stand on, for Career/LootPlaces)
	else
		Kit.add(stockLoot, Kit.piece(b, inner, "desk", 12.5, FLOOR, deskZ, 0).loot)
	end
	if Furniture.detailed then -- (drawers and pulls on it; its top, where the loot sits, is where it was)
		Kit.piece(b, inner, "filing", 16.5, FLOOR, backIn - 0.8, 0, { w = 1.8, d = 1.6, h = 4.5 })
	else
		Kit.box(
			b,
			inner,
			15.6,
			17.4,
			FLOOR,
			FLOOR + 4.5,
			backIn - 1.6,
			backIn,
			Color3.fromRGB(120, 124, 128),
			M.Metal,
			{ Name = "FilingCabinet" }
		)
	end
	table.insert(stockLoot, Kit.cf(b, 16.5, FLOOR + 4.5, backIn - 0.8))
	Kit.safe(b, inner, BX1 - IN - 1.7, FLOOR, backIn - 1.5, 0)
	for _, x in { -10, 10 } do
		Kit.ceiling(
			b,
			inner,
			x,
			FLOOR + H,
			18.5,
			18,
			{ panel = Vector3.new(4, 0.15, 0.8), color = K.Cold, brightness = 0.95 }
		)
	end
	Kit.room(b, "stock room", 0, stockLoot)

	-- Inside boxes.
	Kit.inside(b, BX0 + IN, BX1 - IN, FLOOR, FLOOR + H, BZ0 + IN, PART_Z - IW, 0)
	Kit.inside(b, BX0 + IN, BX1 - IN, FLOOR, FLOOR + H, PART_Z + IW, BZ1 - IN, 0)

	-- Outside lights: two lot poles, wall packs on the sides and over the back door; a dumpster.
	for _, x in { -24, 24 } do
		Kit.lampPost(b, grounds, x, FE + 5, 16, Vector3.new(0, 0, 1), 46, 1.8, { angle = 130 })
	end
	Kit.wallPack(b, shell, Vector3.new(BX0 - IN - 0.4, FLOOR + 9, 8), Vector3.new(-1, 0, 0), 30, 1.3)
	Kit.wallPack(b, shell, Vector3.new(BX1 + IN + 0.4, FLOOR + 9, 8), Vector3.new(1, 0, 0), 30, 1.3)
	Kit.wallPack(b, shell, Vector3.new(-14, FLOOR + 8.6, BZ1 + IN + 0.4), Vector3.new(0, 0, 1), 26, 1.3)
	local green = Color3.fromRGB(46, 84, 62)
	if not OutLooks.dumpster(grounds, Kit.cf(b, 5, 0.2, BZ1 + IN + 1.4), 6, 2.4, 4.2, green, true) then
		Kit.box(b, grounds, 2, 8, 0.2, 4.4, BZ1 + IN + 0.2, BZ1 + IN + 2.6, green, M.Metal, { Name = "Dumpster" })
	end

	-- Cameras: the floor from both front corners, the stock room, the lot.
	Kit.camera(b, Vector3.new(BX0 + 1.6, FLOOR + 11.6, BZ0 + 1.6), Vector3.new(6, FLOOR, 8), Vector3.new(1, 0, 0))
	Kit.camera(b, Vector3.new(BX1 - 1.6, FLOOR + 11.6, BZ0 + 1.6), Vector3.new(-6, FLOOR, 8), Vector3.new(-1, 0, 0))
	Kit.camera(b, Vector3.new(2, FLOOR + 11, PART_Z + 1.4), Vector3.new(-14, FLOOR, BZ1 - 2), Vector3.new(0, 0, 1))
	Kit.camera(b, Vector3.new(BX0 + 1.4, canopyY - 0.9, BZ0 - 1.6), Vector3.new(0, 0, FE + 8), Vector3.new(0, 0, -1))

	-- Guards: one round the shop floor, one round the building.
	Kit.route(b, FLOOR, { { -15, -2.2 }, { 15, -2.2 }, { 15, 7.5 }, { -15, 7.5 } })
	local ox = math.min(W / 2 - 4, BX1 + 7)
	Kit.route(b, 0.2, { { -ox, FE + 8 }, { ox, FE + 8 }, { ox, BZ1 + 4.2 }, { -ox, BZ1 + 4.2 } })

	-- Corners (somewhere to cower: the fitting rooms first), the front (cops), the leash (the plot).
	for _, p in
		{
			{ 13.4 + (BX1 - IN - 13.4) / 6, 10.8 },
			{ 13.4 + (BX1 - IN - 13.4) / 2, 10.8 },
			{ 13.4 + (BX1 - IN - 13.4) * 5 / 6, 10.8 },
			{ -20.0, 11.8 },
			{ -1.0, 11.88 },
			{ BX1 - 1.4, PART_Z + 1.4 },
			{ BX0 + 1.8, PART_Z + 1.4 },
		}
	do
		Kit.corner(b, p[1], FLOOR, p[2])
	end
	house.front = Kit.facing(b, 0, 0.5, BZ0 - 4, 0, BZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	return Kit.finish(b)
end

return Boutique
