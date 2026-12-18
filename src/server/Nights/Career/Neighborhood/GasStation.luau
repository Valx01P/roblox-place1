-- ModuleScript → Server.Nights.Career.Neighborhood.GasStation
-- The gas station (kind "GasStation", tier 0.4; phase 2d additions), every town, on the plot T
-- reserves for it on a through road (76 × 54). Open all night: one clerk, poor pickings.
--   • The forecourt: one flat asphalt apron from the road to the back of the plot, with no kerb
--     in the way: a car pulls straight in between the pumps. Two pump islands (two pumps each,
--     bollards at the ends) under a tall white canopy lit from beneath; a lit price sign on its
--     pylon by the road (blank panels, no lettering); an air machine; parking bays and the
--     dumpster at the back. Each pump is one Model tagged "CareerPump" in Grounds: a player's
--     weapon blows it, and the rest of the forecourt after it (Career/Pumps).
--   • The shop, 36 × 22, at the back right: an unlocked glass door, shop windows, an ice chest
--     and a propane cage out front. Inside: four gondolas of snacks, two banks of drinks coolers
--     along the back, a coffee counter, and the counter with the register, the gift-card stand
--     and the stock rack behind it (the clerk's post: `posts`, and that room's one people spot).
--   • Behind a locked staff door: the back room (stock racks, boxes, the office desk with the
--     CCTV screen, a mop sink) and the locked back door out to the side walk.
--   • One camera (over the counter), no guards.
-- Plot frame (LandmarkKit): local -Z faces the street, and local x = LEFT is the plot's left edge.
-- The shop keeps 2 studs behind it; a deeper plot just gets a deeper forecourt, a wider one more
-- room right of the shop. Layout is for the minimum plot, 76 × 54. No state is kept between
-- builds.

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local Furniture = require(script.Parent.Furniture)
local ShopLooks = require(script.Parent.ShopLooks)
local OutLooks = require(script.Parent.OutLooks)

local GasStation = {}

local M = Parts.M
local C = Parts.C
local K = Kit.C

local FLOOR = 0.6 -- the shop floor above the ground
local H = 11 -- the shop's storey height
-- The shop grew on 2026-12-13 (the lead: "a bit bigger"): 30 × 18 outside to 36 × 22, the sales
-- floor half as big again, on a plot 6 wider and 4 deeper. To undo: the old values below (the
-- GROW_ numbers follow them), Layout's SIZES.GasStation back to 70 × 50, and take out the pieces
-- marked "new" (a front window, a gondola row, a cooler bank, a stock rack).
local SX0, SX1, SZ0, SZ1 = -2, 34, 5, 27 -- the shop's outside walls' centre lines (was -2, 28, 5, 23)
local PART_Z = if Kit.ROOMS_ROOMIER then 19.25 else 20 -- the sales floor in front of this wall, the back room behind (was 17; 20 before Kit.ROOMS_ROOMIER)
local GROW_X = SX1 - 28 -- what stood right of the front door moved this far right with the wall
local GROW_Z = PART_Z - 17 -- how much deeper the sales floor is
local GROW_BACK = SZ1 - 23 -- how much further back the back wall is, and the bays beside the shop
local DOOR_X = 15.5 + GROW_X -- the front door's middle
local BACK_MID = (PART_Z + SZ1) / 2 -- the middle of the back room's depth: its door and its window
local LEFT = -35 -- the plot's left edge (local x): the forecourt keeps its numbers on a wider plot
local IN = 0.4 -- half an outside wall
local IW = 0.25 -- half an inside wall
local CX0, CX1, CZ0, CZ1 = -30, 6, -21, -7 -- the canopy
local CANOPY_Y = 14.5 -- its underside
local ISLANDS = { -21, -3 } -- the pump islands' centre lines (x), each along z
local ISLAND_Z0, ISLAND_Z1 = -19, -9
local ISLAND_TOP = 0.75
local PUMP_TAG = "CareerPump" -- (Career/Pumps: what a player's weapon blows up)

local BLOCK = Color3.fromRGB(190, 186, 176) -- painted block
local INNER = Color3.fromRGB(228, 226, 218)
local ACCENT = Color3.fromRGB(34, 96, 104) -- the one colour: a deep teal band
local WHITE = Color3.fromRGB(234, 234, 230)
local CAB = Color3.fromRGB(170, 162, 148)
local DARK = Color3.fromRGB(36, 38, 42)
local COLD = Color3.fromRGB(236, 242, 255)
-- Rows of products (no labels): crisps, sweets, cans.
local GOODS = {
	Color3.fromRGB(196, 64, 52),
	Color3.fromRGB(214, 176, 60),
	Color3.fromRGB(52, 96, 160),
	Color3.fromRGB(70, 140, 80),
	Color3.fromRGB(150, 60, 120),
	Color3.fromRGB(226, 120, 44),
	Color3.fromRGB(40, 40, 44),
	Color3.fromRGB(210, 210, 214),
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

-- A fuel pump on an island at local (x, z), its faces to the lanes either side (±X). A stocked
-- Career/GasPump wins. Either way it's one Model under `parent`, tagged PUMP_TAG (Career/Pumps: the
-- pumps under one parent are one forecourt).
local function pump(b: Kit.B, parent: Instance, x: number, z: number)
	local cf = Kit.cf(b, x, ISLAND_TOP, z, math.pi / 2)
	local model = Kit.store("GasPump", parent, cf, Vector3.new(2.6, 6.2, 1.5))
	if not model then
		local own = Parts.model("GasPump", parent)
		local V3 = Vector3.new
		put(own, cf, V3(2.6, 0.3, 1.5), V3(0, 0.15, 0), K.Concrete, M.Concrete, true, { Name = "PumpPlinth" })
		put(own, cf, V3(2.2, 4.2, 1.1), V3(0, 2.4, 0), WHITE, M.SmoothPlastic, true, { Name = "Pump" })
		put(own, cf, V3(2.4, 1.3, 1.2), V3(0, 5.15, 0), WHITE, M.SmoothPlastic, true, { Name = "PumpHead" })
		put(own, cf, V3(2.44, 0.3, 1.24), V3(0, 5.3, 0), ACCENT, M.SmoothPlastic, false)
		for _, s in { -1, 1 } do
			put(own, cf, V3(1.1, 0.7, 0.04), V3(0, 3.7, s * 0.57), Color3.fromRGB(60, 90, 110), M.Neon, false)
			put(own, cf, V3(0.36, 0.9, 0.3), V3(-s * 0.7, 2.4, s * 0.7), DARK, M.SmoothPlastic, false)
			put(own, cf, V3(0.12, 2.0, 0.12), V3(-s * 0.9, 1.4, s * 0.72), DARK, M.SmoothPlastic, false)
		end
		model = own
	end
	CollectionService:AddTag(model, PUMP_TAG)
end

-- A double-sided gondola of snacks along local z at x (z0..z1): a kick plinth, a spine, three
-- shelves; rows of goods on the low and high shelves, loot spots on the middle one (two a side).
local function gondola(b: Kit.B, parent: Instance, x: number, z0: number, z1: number, loot: { CFrame })
	-- (the rows' colours: the six draws the slabs of goods always took, in their order. ShopLooks'
	-- gondola, 2026-12-18, stocks its shelves in them; kept old, the slabs below)
	local colors: { Color3 } = {}
	for _ = 1, 6 do
		table.insert(colors, Parts.pick(b.rng, GOODS))
	end
	local new = ShopLooks.gondola(parent, Kit.cf(b, x, FLOOR, (z0 + z1) / 2, math.pi / 2), z1 - z0, colors, CAB)
	if not new then
		Kit.box(b, parent, x - 0.8, x + 0.8, FLOOR, FLOOR + 0.5, z0, z1, CAB, M.Metal, { Name = "Gondola" })
		Kit.box(b, parent, x - 0.08, x + 0.08, FLOOR + 0.5, FLOOR + 5.0, z0, z1, CAB, M.Metal, { Name = "Gondola" })
		for _, y in { FLOOR + 1.8, FLOOR + 3.1, FLOOR + 4.4 } do
			Kit.box(b, parent, x - 0.8, x + 0.8, y - 0.1, y, z0, z1, C.Steel, M.Metal, { Name = "Shelf" })
		end
	end
	for si, s in { -1, 1 } do
		local a, c = x + s * 0.12, x + s * 0.75
		for i, y in { FLOOR + 0.5, FLOOR + 1.8, FLOOR + 4.4 } do
			if new then
				break
			end
			Kit.dbox(
				b,
				parent,
				math.min(a, c),
				math.max(a, c),
				y,
				y + 0.7,
				z0 + 0.2,
				z1 - 0.2,
				colors[(si - 1) * 3 + i],
				M.SmoothPlastic
			)
		end
		for _, z in { z0 + 1.2, z1 - 1.2 } do
			table.insert(loot, Kit.cf(b, x + s * 0.45, FLOOR + 3.1, z, -s * math.pi / 2))
		end
	end
	Kit.mark(loot, "shelf", 4) -- (Kit.real: what the spots stand on, for Career/LootPlaces)
end

function GasStation.build(parent: Instance, plot: Kit.Plot): { [string]: any }
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "GasStation",
		name = "the gas station",
		kind = "GasStation",
		tier = 0.4,
		floors = 1,
		seed = 3307,
		trim = WHITE,
	})
	local house = b.house
	-- Anchor the shop to the back of the plot (a deeper plot gets a deeper forecourt) and the
	-- forecourt to its left edge (a wider one gets more room right of the shop).
	local oz = D / 2 - (SZ1 + 2)
	b.frame = plot.cf * CFrame.new(-W / 2 - LEFT, 0, oz)
	local FE = -D / 2 - oz -- the plot's front edge (local)
	local BE = D / 2 - oz -- its back edge
	local XL, XR = LEFT, LEFT + W -- its left and right edges
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)
	local shell, inner, grounds = b.shell, b.interior, b.grounds

	-- Ground: paint under the paving; one flat forecourt, the apron out to the road, the walks. -------
	Kit.paint(b, XL + 1, FE + 1, XR - 1, BE - 1, M.Concrete)
	Kit.slab(b, grounds, XL, XR, FE, BE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Forecourt" })
	if roadEdge < FE - 0.5 then
		Kit.slab(b, grounds, XL + 2, XR - 2, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, {
			Name = "Apron",
		})
	end
	Kit.dbox(b, grounds, CX0, CX1, 0.2, 0.23, CZ0, CZ1, K.Concrete, M.Concrete) -- the pumps' concrete
	Kit.slab(b, grounds, SX0 - IN, SX1 + IN, SZ0 - 3.6, SZ0 - IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, {
		Name = "Walk",
	})
	Kit.slab(b, grounds, SX1 + IN, SX1 + 4, SZ0 - 3.6, SZ1 + IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, {
		Name = "Walk",
	})
	-- Parking bays at the back left, nose in; the dumpster on its pad beside them.
	local gb = GROW_BACK
	for _, x in { -32, -26, -20, -14 } do
		Kit.stripe(b, grounds, x - 0.15, x + 0.15, 11 + gb, 23 + gb, 0.2)
	end
	Kit.dbox(b, grounds, -11.6, -4.4, 0.2, 0.23, 19.8 + gb, 24 + gb, K.Concrete, M.Concrete)
	-- (OutLooks, 2026-12-18: what stands outside is no longer a box, a post and a slab. Each
	-- answers false with its kind kept old, and the old piece is laid as it was.)
	local green = Color3.fromRGB(46, 84, 62)
	if not OutLooks.dumpster(grounds, Kit.cf(b, -8, 0.23, 21.9 + gb), 6, 3, 4.17, green) then
		Kit.box(b, grounds, -11, -5, 0.23, 4.4, 20.4 + gb, 23.4 + gb, green, M.Metal, {
			Name = "Dumpster",
		})
	end
	for _, x in { -29, -23, -17 } do
		OutLooks.wheelStop(grounds, Kit.cf(b, x, 0.2, 22.2 + gb), 4.4)
	end
	-- (the tanks' vents at the lot's left edge, their fill covers on the paving behind the canopy)
	OutLooks.tankVents(
		grounds,
		Kit.cf(b, XL + 1.3, 0.2, 8.5, math.pi / 2),
		11,
		{ Kit.cf(b, -14.5, 0.2, -3), Kit.cf(b, -12, 0.2, -3), Kit.cf(b, -9.5, 0.2, -3) }
	)

	-- The pump islands and the canopy. ---------------------------------------------------------------
	local islandMid, islandLen = (ISLAND_Z0 + ISLAND_Z1) / 2, ISLAND_Z1 - ISLAND_Z0
	for i, x in ISLANDS do
		if
			not OutLooks.island(
				grounds,
				Kit.cf(b, x, 0.2, islandMid),
				2.6,
				islandLen,
				ISLAND_TOP - 0.2,
				K.Concrete,
				{ -15.5 - islandMid, -12.5 - islandMid },
				1.5,
				2.6
			)
		then
			Kit.box(b, grounds, x - 1.3, x + 1.3, 0.2, ISLAND_TOP, ISLAND_Z0, ISLAND_Z1, K.Concrete, M.Concrete, {
				Name = "Island",
			})
		end
		for _, z in { ISLAND_Z0 + 0.4, ISLAND_Z1 - 0.4 } do
			if not OutLooks.bollard(grounds, Kit.cf(b, x, ISLAND_TOP, z), 3, 0.5, C.Yellow) then
				Kit.column(b, grounds, x, ISLAND_TOP, z, 3, 0.5, C.Yellow, M.Metal)
			end
		end
		for j, z in { ISLAND_Z0 + 1.4, ISLAND_Z1 - 1.4 } do
			-- (what's on each post: an extinguisher on the two a lane apart, a windscreen station on
			-- the other two, each on its outer lane; the canopy's downpipes down the back pair)
			local out = if i == 1 then -1 else 1
			local on: { [string]: number } = if (i + j) % 2 == 0 then { box = out } else { wash = out }
			if j == 2 then
				on.pipe = 1
			end
			if
				not OutLooks.canopyColumn(
					grounds,
					Kit.cf(b, x, ISLAND_TOP, z),
					0.9,
					CANOPY_Y - ISLAND_TOP,
					WHITE,
					ACCENT,
					on
				)
			then
				Kit.box(b, grounds, x - 0.45, x + 0.45, ISLAND_TOP, CANOPY_Y, z - 0.45, z + 0.45, WHITE, M.Metal, {
					Name = "CanopyColumn",
				})
			end
		end
		pump(b, grounds, x, -15.5)
		pump(b, grounds, x, -12.5)
	end
	Kit.box(b, shell, CX0, CX1, CANOPY_Y, CANOPY_Y + 0.6, CZ0, CZ1, WHITE, M.SmoothPlastic, {
		Name = "Canopy",
		CastShadow = true,
	})
	-- Its fascia all round, with the teal band.
	for _, r in
		{
			{ CX0 - 0.3, CX1 + 0.3, CZ0 - 0.3, CZ0 },
			{ CX0 - 0.3, CX1 + 0.3, CZ1, CZ1 + 0.3 },
			{ CX0 - 0.3, CX0, CZ0, CZ1 },
			{ CX1, CX1 + 0.3, CZ0, CZ1 },
		}
	do
		Kit.dbox(b, shell, r[1], r[2], CANOPY_Y - 0.4, CANOPY_Y + 1.8, r[3], r[4], WHITE, M.SmoothPlastic)
		Kit.dbox(
			b,
			shell,
			r[1] - 0.04,
			r[2] + 0.04,
			CANOPY_Y + 0.5,
			CANOPY_Y + 1.0,
			r[3] - 0.04,
			r[4] + 0.04,
			ACCENT,
			M.SmoothPlastic
		)
	end
	OutLooks.canopy(shell, Kit.cf(b, (CX0 + CX1) / 2, CANOPY_Y, (CZ0 + CZ1) / 2), CX1 - CX0, CZ1 - CZ0, 1.8, WHITE)
	-- Lit from beneath: four lamps over the lanes, dark panels over the islands.
	for _, p in { { -26, -14 }, { -12, -17.5 }, { -12, -10.5 }, { 1.6, -14 } } do
		Kit.spot(
			b,
			shell,
			Vector3.new(p[1], CANOPY_Y - 0.06, p[2]),
			Vector3.new(p[1], 0, p[2] + 0.5),
			32,
			140,
			1.6,
			{ head = Vector3.new(2.4, 1.2, 0.12), color = COLD, headColor = COLD }
		)
	end
	for _, x in ISLANDS do
		Kit.dbox(
			b,
			shell,
			x - 1.2,
			x + 1.2,
			CANOPY_Y - 0.12,
			CANOPY_Y,
			-14.6,
			-13.4,
			Color3.fromRGB(200, 204, 210),
			M.SmoothPlastic
		)
	end

	-- The price sign by the road: a pylon, a lit cabinet with blank price panels. ---------------------
	do
		local sx, sz = XR - 4, FE + 3.5
		-- (OutLooks' "pricesign": the sign's old parts, as they were, in one Model with its fittings)
		local fitted = OutLooks.holder("pricesign", "PriceSign", grounds)
		local sign: Instance = fitted or grounds
		Kit.box(
			b,
			sign,
			sx - 1.6,
			sx + 1.6,
			0.2,
			1.2,
			sz - 0.8,
			sz + 0.8,
			K.Concrete,
			M.Concrete,
			{ Name = "SignBase" }
		)
		for _, s in { -1, 1 } do
			Kit.box(b, sign, sx + s * 1.2 - 0.25, sx + s * 1.2 + 0.25, 1.2, 10, sz - 0.25, sz + 0.25, DARK, M.Metal, {
				Name = "SignLeg",
			})
		end
		local cabinet = Kit.box(
			b,
			sign,
			sx - 2.4,
			sx + 2.4,
			10,
			15.4,
			sz - 0.4,
			sz + 0.4,
			WHITE,
			M.SmoothPlastic,
			{ Name = "PriceSign" }
		)
		Kit.dbox(b, sign, sx - 2.42, sx + 2.42, 14.2, 15.42, sz - 0.42, sz + 0.42, ACCENT, M.SmoothPlastic)
		for _, s in { -1, 1 } do
			local z0, z1 = sz + s * 0.4, sz + s * 0.44
			Kit.dbox(
				b,
				sign,
				sx - 2.2,
				sx + 2.2,
				10.3,
				14.0,
				math.min(z0, z1),
				math.max(z0, z1),
				Color3.fromRGB(236, 238, 240),
				M.Neon,
				{ Name = "LightBox" } -- (Brawl's daylight: off in a day brawl)
			)
			for _, y in { 10.7, 11.9, 13.1 } do
				local a, c = sz + s * 0.44, sz + s * 0.47
				Kit.dbox(
					b,
					sign,
					sx - 1.6,
					sx + 2.0,
					y,
					y + 0.8,
					math.min(a, c),
					math.max(a, c),
					Color3.fromRGB(24, 26, 30),
					M.SmoothPlastic
				)
			end
		end
		if fitted then
			fitted.PrimaryPart = cabinet
			OutLooks.priceSign(fitted, Kit.cf(b, sx, 0, sz), {
				baseW = 3.2,
				baseD = 1.6,
				baseTop = 1.2,
				legX = 1.2,
				legW = 0.5,
				y0 = 10,
				y1 = 15.4,
				w = 4.8,
				t = 0.8,
				rows = { 10.7, 11.9, 13.1 },
				ph = 0.8,
				px0 = -1.6,
				px1 = 2.0,
			})
		end
	end
	-- The air machine at the left edge.
	do
		local ax = XL + 2.5
		local blue = Color3.fromRGB(70, 90, 120)
		-- (its face is the forecourt's side, +x: ShopLooks' front is -Z)
		if not ShopLooks.airMachine(grounds, Kit.cf(b, ax, 0.2, 2.0, -math.pi / 2), 1.0, 1.4, 4.2, blue) then
			Kit.box(b, grounds, ax - 0.7, ax + 0.7, 0.2, 4.4, 1.5, 2.5, blue, M.Metal, {
				Name = "AirMachine",
			})
			Kit.dbox(b, grounds, ax + 0.7, ax + 0.8, 1.0, 3.6, 1.9, 2.1, DARK, M.SmoothPlastic)
		end
	end

	-- The shop. ------------------------------------------------------------------------------------------
	Kit.box(b, shell, SX0 - IN, SX1 + IN, -0.8, FLOOR - 0.2, SZ0 - IN, SZ1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	Kit.box(b, shell, SX0 - IN, SX1 + IN, FLOOR - 0.2, FLOOR, SZ0 - IN, SZ1 + IN, K.Lino, M.SmoothPlastic, {
		Name = "Floor",
	})
	b.model.PrimaryPart = b.shell:FindFirstChild("Foundation") :: BasePart
	local function win(c: number, w: number, bottom: number?, top: number?): Kit.Op
		return { c = c, w = w, kind = "window", bottom = bottom or 2.2, top = top or 8.4 }
	end
	Kit.shell(b, (SX0 + SX1) / 2, (SZ0 + SZ1) / 2, SX1 - SX0, SZ1 - SZ0, FLOOR, H, 0, BLOCK, M.Concrete, INNER, {
		front = {
			win(2, 6),
			win(8.6, 5),
			win(14.6, 5), -- (new)
			{ c = DOOR_X, w = 4.4, kind = "door", style = "glass", doorKind = "Front", label = "Front door" },
			win(23.6 + GROW_X, 5),
		},
		left = { win(BACK_MID, 3, 4.2, 7.0) },
		right = {
			{
				c = BACK_MID,
				w = 3.6,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Back door",
				leaf = Color3.fromRGB(110, 114, 118),
				leafMaterial = M.Metal,
			},
		},
	})
	Kit.wall(b, {
		a = V(SX0, PART_Z),
		b = V(SX1, PART_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		inset = IN,
		color = INNER,
		ops = {
			{ c = 24.5 + GROW_X, w = 3.6, kind = "door", label = "Staff door", key = Kit.KEY, swing = -1, inside = 1 },
		},
	})
	-- Roof and parapet; the awning over the walk and the teal fascia band (no lettering).
	local roofY = FLOOR + H + 0.6
	Kit.box(b, shell, SX0 - IN, SX1 + IN, FLOOR + H, roofY, SZ0 - IN, SZ1 + IN, INNER, M.SmoothPlastic, {
		Name = "Roof",
	})
	for _, r in
		{
			{ SX0 - IN, SX1 + IN, SZ0 - IN, SZ0 },
			{ SX0 - IN, SX1 + IN, SZ1, SZ1 + IN },
			{ SX0 - IN, SX0, SZ0, SZ1 },
			{ SX1, SX1 + IN, SZ0, SZ1 },
		}
	do
		Kit.dbox(b, shell, r[1], r[2], roofY, roofY + 1.0, r[3], r[4], BLOCK, M.Concrete)
	end
	Kit.box(b, shell, SX0 - 0.6, SX1 + 0.6, FLOOR + 9.4, FLOOR + 9.8, SZ0 - 3.4, SZ0 - IN, WHITE, M.Metal, {
		Name = "Awning",
	})
	OutLooks.awning(
		shell,
		Kit.cf(b, (SX0 + SX1) / 2, FLOOR + 9.4, SZ0 - IN),
		SX1 - SX0 + 1.2,
		3.0,
		0.4,
		{ color = WHITE, accent = ACCENT, rise = 2.2, drop = FLOOR + 8.9 }
	)
	-- On the roof and the left wall: the coolers' condenser, two vents, the meter and its mast.
	OutLooks.condenser(shell, Kit.cf(b, 9, roofY, PART_Z + 3.4), 4.6, 3.2, 2.4)
	OutLooks.roofVent(shell, Kit.cf(b, 22, roofY, 10), 1.0, 1.9)
	OutLooks.roofVent(shell, Kit.cf(b, 28, roofY, PART_Z + 4), 0.7, 1.5)
	OutLooks.meter(shell, Kit.cf(b, SX0 - IN, FLOOR + 4.6, 18, math.pi / 2), 7.2, 4.2)
	Kit.dbox(b, shell, SX0 - IN, SX1 + IN, FLOOR + 9.8, roofY + 1.0, SZ0 - IN - 0.08, SZ0 - IN, ACCENT, M.SmoothPlastic)
	Kit.spot(b, shell, Vector3.new(DOOR_X, FLOOR + 9.3, SZ0 - 2.0), Vector3.new(DOOR_X, 0, SZ0 - 3), 20, 120, 1.0, {
		head = Vector3.new(1.0, 1.0, 0.2),
		color = COLD,
		headColor = COLD,
	})
	-- Out front: the ice chest, the propane cage, a bin.
	if not ShopLooks.iceChest(grounds, Kit.cf(b, 1.8, 0.5, 3.1), 3.6, 2.4, 3.1, WHITE, ACCENT) then
		Kit.box(b, grounds, 0, 3.6, 0.5, 3.6, 1.9, 4.3, WHITE, M.SmoothPlastic, { Name = "IceChest" })
		Kit.dbox(b, grounds, 0.3, 3.3, 1.4, 3.0, 1.86, 1.9, ACCENT, M.SmoothPlastic)
	end
	if not ShopLooks.cylinderCage(grounds, Kit.cf(b, 6.9, 0.5, 3.2), 3, 2.4, 3.7, C.Chainlink) then
		Kit.box(b, grounds, 5.4, 8.4, 0.5, 4.2, 2.0, 4.4, C.Chainlink, M.Metal, {
			Name = "PropaneCage",
			Transparency = 0.45,
		})
		for _, x in { 6.3, 7.5 } do
			Parts.post(grounds, Kit.pos(b, x, 0.5, 3.2), 1.9, 1.0, WHITE, M.Metal, {
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
			})
		end
	end
	-- (A Model either way: a car knocks it flying, Career/Ram.)
	local binX = 11.6 + GROW_X -- (left of the door, as it was)
	if not Parts.breakable(Parts.store("TrashCan", grounds, Kit.cf(b, binX, 0.5, 3.0), 2.6), "Bin") then
		local can = Parts.model("TrashCan", grounds)
		Kit.column(b, can, binX, 0.5, 3.0, 2.6, 1.3, DARK, M.Metal)
		Parts.breakable(can, "Bin")
	end

	-- The sales floor. -------------------------------------------------------------------------------------
	local aisleLoot: { CFrame } = {}
	local gz = GROW_Z / 2 -- (the rows stand in the middle of the deeper floor: wider aisles front and back)
	gondola(b, inner, 3.2, 7.4 + gz, 12.4 + gz, aisleLoot)
	gondola(b, inner, 8.6, 7.4 + gz, 12.4 + gz, aisleLoot)
	gondola(b, inner, 14.2, 7.4 + gz, 12.4 + gz, aisleLoot) -- (new: a full row where the short one stood)
	gondola(b, inner, 14.2 + GROW_X, 9.2 + gz, 12.4 + gz, aisleLoot) -- the short one, inside the door
	-- The drinks coolers along the back: glass doors (solid, see-through to prompts), lit shelves.
	-- Two banks side by side (the second is new).
	for _, x0 in { 1, 13 } do
		local x1, z0, z1 = x0 + 12, PART_Z - 2.05, PART_Z - IW
		-- (the rows' colours: the three draws the slabs of drinks always took. ShopLooks' cooler
		-- stocks its shelves in them; kept old, the build below)
		local colors: { Color3 } = {}
		for _ = 1, 3 do
			table.insert(colors, Parts.pick(b.rng, GOODS))
		end
		local new = ShopLooks.cooler(
			inner,
			Kit.cf(b, (x0 + x1) / 2, FLOOR, (z0 + z1) / 2),
			x1 - x0,
			colors,
			WHITE,
			ACCENT,
			COLD
		)
		if not new then
			Kit.box(b, inner, x0, x1, FLOOR, FLOOR + 0.6, z0, z1, WHITE, M.Metal, { Name = "Cooler" })
			Kit.box(b, inner, x0, x1, FLOOR + 6.8, FLOOR + 7.4, z0, z1, WHITE, M.Metal, { Name = "Cooler" })
			for _, x in { x0 + 0.1, x1 - 0.1 } do
				Kit.box(
					b,
					inner,
					x - 0.1,
					x + 0.1,
					FLOOR + 0.6,
					FLOOR + 6.8,
					z0,
					z1,
					WHITE,
					M.Metal,
					{ Name = "Cooler" }
				)
			end
			for _, y in { FLOOR + 2.2, FLOOR + 3.8, FLOOR + 5.4 } do
				Kit.box(b, inner, x0 + 0.2, x1 - 0.2, y - 0.08, y, z0 + 0.1, z1, C.Steel, M.Metal, { Name = "Shelf" })
			end
			for i, y in { FLOOR + 0.6, FLOOR + 2.2, FLOOR + 5.4 } do
				Kit.dbox(b, inner, x0 + 0.4, x1 - 0.4, y, y + 1.0, z0 + 0.3, z1 - 0.2, colors[i], M.SmoothPlastic)
			end
		end
		for _, x in { x0 + 1.5, x0 + 4.5, x0 + 7.5, x0 + 10.5 } do
			table.insert(aisleLoot, Kit.cf(b, x, FLOOR + 3.8, (z0 + z1) / 2 + 0.1, b.rng:NextNumber(-0.2, 0.2)))
		end
		Kit.mark(aisleLoot, "cooler", 4)
		if not new then
			Kit.box(b, inner, x0 + 0.2, x1 - 0.2, FLOOR + 0.6, FLOOR + 6.8, z0, z0 + 0.1, C.Glass, M.Glass, {
				Name = "CoolerDoors",
				Transparency = 0.55,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
			})
			for _, x in { x0 + 3, x0 + 6, x0 + 9 } do
				Kit.dbox(b, inner, x - 0.06, x + 0.06, FLOOR + 0.6, FLOOR + 6.8, z0 - 0.04, z0 + 0.1, WHITE, M.Metal)
			end
			Kit.dbox(b, inner, x0 + 0.2, x1 - 0.2, FLOOR + 6.68, FLOOR + 6.8, z0 + 0.1, z0 + 0.3, COLD, M.Neon)
		end
	end
	-- The coffee counter on the left wall.
	local counterLook = { color = CAB, material = M.Wood, top = K.Marble, topMaterial = M.Marble }
	if
		not ShopLooks.counter(
			inner,
			Kit.cf(b, (SX0 + IN + 0.4) / 2, FLOOR, 10, -math.pi / 2),
			6,
			0.4 - (SX0 + IN),
			3.4,
			{ color = CAB, material = M.Wood, top = K.Marble, topMaterial = M.Marble, wall = true }
		)
	then
		Kit.box(b, inner, SX0 + IN, 0.4, FLOOR, FLOOR + 3.2, 7, 13, CAB, M.Wood, { Name = "CoffeeCounter" })
		Kit.box(
			b,
			inner,
			SX0 + IN,
			0.45,
			FLOOR + 3.2,
			FLOOR + 3.4,
			6.95,
			13.05,
			K.Marble,
			M.Marble,
			{ Name = "CounterTop" }
		)
	end
	if not ShopLooks.coffee(inner, Kit.cf(b, -0.9, FLOOR + 3.4, 8.7, -math.pi / 2)) then
		Kit.dbox(b, inner, -1.5, -0.3, FLOOR + 3.4, FLOOR + 5.2, 8.0, 9.4, DARK, M.Metal) -- the coffee machine
		Kit.dbox(b, inner, -1.2, -0.6, FLOOR + 3.4, FLOOR + 4.4, 10.0, 10.6, WHITE, M.SmoothPlastic) -- cups
	end
	table.insert(aisleLoot, Kit.cf(b, -0.6, FLOOR + 3.4, 12.2, -math.pi / 2))
	Kit.mark(aisleLoot, "coffee")
	Kit.room(b, "shop aisles", 0, aisleLoot)

	-- The counter, the register, the gift-card stand, the stock rack; the clerk's post. ------ --------
	local counterLoot: { CFrame } = {}
	local gx = GROW_X -- (the counter, the till, the clerk and the rack behind: all where they were from the door)
	if not ShopLooks.counter(inner, Kit.cf(b, 20.9 + gx, FLOOR, 10.2, math.pi / 2), 6.4, 1.8, 3.6, counterLook) then
		Kit.box(b, inner, 20 + gx, 21.8 + gx, FLOOR, FLOOR + 3.4, 7.0, 13.4, CAB, M.Wood, { Name = "Counter" })
		Kit.box(b, inner, 19.9 + gx, 21.9 + gx, FLOOR + 3.4, FLOOR + 3.6, 6.9, 13.5, K.Marble, M.Marble, {
			Name = "CounterTop",
		})
	end
	local tillCf = Kit.cf(b, 21.0 + gx, FLOOR + 3.6, 11.4, -math.pi / 2)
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
	table.insert(counterLoot, Kit.cf(b, 20.9 + gx, FLOOR + 3.6, 9.4, -math.pi / 2))
	table.insert(counterLoot, Kit.cf(b, 20.9 + gx, FLOOR + 3.6, 12.9, -math.pi / 2))
	if not ShopLooks.cardStand(inner, Kit.cf(b, 20.9 + gx, FLOOR + 3.6, 7.8), GOODS) then
		Kit.dbox(
			b,
			inner,
			20.3 + gx,
			21.5 + gx,
			FLOOR + 3.6,
			FLOOR + 4.6,
			7.3,
			8.3,
			Color3.fromRGB(200, 210, 220),
			M.Glass,
			{
				Transparency = 0.4,
			}
		)
		Kit.dbox(
			b,
			inner,
			20.5 + gx,
			21.3 + gx,
			FLOOR + 3.7,
			FLOOR + 4.4,
			7.5,
			8.1,
			Color3.fromRGB(214, 176, 60),
			M.SmoothPlastic
		)
	end
	do
		local x0, x1, z0, z1 = 26.4 + gx, SX1 - IN, 7.0, 13.0
		-- (the two draws the slabs of stock always took; ShopLooks' rack stocks its shelves in them)
		local colors: { Color3 } = { Parts.pick(b.rng, GOODS), Parts.pick(b.rng, GOODS) }
		local rackCf = Kit.cf(b, (x0 + x1) / 2, FLOOR, (z0 + z1) / 2, math.pi / 2)
		if not ShopLooks.backRack(inner, rackCf, z1 - z0, x1 - x0, colors, CAB, DARK) then
			Kit.box(b, inner, x0, x1, FLOOR, FLOOR + 3.0, z0, z1, CAB, M.Wood, { Name = "BackCabinet" })
			Kit.dbox(b, inner, x1 - 0.08, x1, FLOOR + 3.0, FLOOR + 8.0, z0, z1, DARK, M.SmoothPlastic)
			for _, z in { z0, z1 } do
				Kit.box(
					b,
					inner,
					x0,
					x1,
					FLOOR + 3.0,
					FLOOR + 8.0,
					z - 0.06,
					z + 0.06,
					CAB,
					M.Wood,
					{ Name = "Upright" }
				)
			end
			Kit.box(b, inner, x0, x1, FLOOR + 8.0, FLOOR + 8.3, z0 - 0.06, z1 + 0.06, CAB, M.Wood, { Name = "RackTop" })
			for _, y in { FLOOR + 4.4, FLOOR + 5.8, FLOOR + 7.2 } do
				Kit.box(b, inner, x0 + 0.2, x1, y - 0.08, y, z0, z1, CAB, M.Wood, { Name = "Shelf" })
			end
			for i, y in { FLOOR + 5.8, FLOOR + 7.2 } do
				Kit.dbox(b, inner, x0 + 0.3, x1 - 0.1, y, y + 0.9, z0 + 0.2, z1 - 0.2, colors[i], M.SmoothPlastic)
			end
		end
		local mid = (x0 + x1) / 2 + 0.1
		table.insert(counterLoot, Kit.cf(b, mid, FLOOR + 3.0, (z0 + z1) / 2, math.pi / 2))
		for _, z in { z0 + 1.5, z1 - 1.5 } do
			table.insert(counterLoot, Kit.cf(b, mid, FLOOR + 4.4, z, math.pi / 2))
		end
		Kit.mark(counterLoot, "behind", 3)
	end
	local clerk = Kit.facing(b, 23.6 + gx, FLOOR, 10.2, 18 + gx, 10.2)
	house.posts = { clerk }
	Kit.room(b, "shop counter", 0, counterLoot, { clerk })
	-- A mat inside the door; cold ceiling lights.
	Kit.dbox(
		b,
		inner,
		DOOR_X - 1.9,
		DOOR_X + 1.9,
		FLOOR,
		FLOOR + 0.04,
		SZ0 + IN,
		SZ0 + 3,
		Color3.fromRGB(44, 46, 50),
		M.Fabric
	)
	for _, x in { 3, 12, 21, 30 } do -- (was three, at 4, 13 and 23.5)
		Kit.ceiling(
			b,
			inner,
			x,
			FLOOR + H,
			10.5 + gz,
			22,
			{ panel = Vector3.new(4, 0.15, 1.2), color = K.Cold, brightness = 1.1 }
		)
	end

	-- The back room. ---------------------------------------------------------------------------------------
	local backLoot: { CFrame } = {}
	local backIn = SZ1 - IN
	for _, x in { 1.8, 8.6, 15.2 } do -- (the third rack is new)
		Kit.add(backLoot, Kit.piece(b, inner, "shelfrack", x, FLOOR, backIn - 1.0, 0, { w = 6 }).loot)
	end
	local deskZ = backIn - 1.9
	local desk = Kit.store("OfficeDesk", inner, Kit.cf(b, 15 + gx, FLOOR, deskZ), Vector3.new(4.6, 3, 3.8))
	if desk then
		local top = Kit.topOf(desk) - b.frame.Position.Y
		table.insert(backLoot, Kit.cf(b, 13.9 + gx, top, deskZ + 0.9))
		table.insert(backLoot, Kit.cf(b, 16.1 + gx, top, deskZ + 0.9))
		Kit.mark(backLoot, "desk", 2)
	else
		Kit.add(backLoot, Kit.piece(b, inner, "desk", 15 + gx, FLOOR, deskZ, 0).loot)
	end
	-- The CCTV screen on the wall over the desk.
	Kit.dbox(b, inner, 14.3 + gx, 15.7 + gx, FLOOR + 5.0, FLOOR + 6.0, backIn - 0.12, backIn, DARK, M.SmoothPlastic)
	Kit.dbox(
		b,
		inner,
		14.4 + gx,
		15.6 + gx,
		FLOOR + 5.1,
		FLOOR + 5.9,
		backIn - 0.14,
		backIn - 0.12,
		Color3.fromRGB(70, 96, 120),
		M.Neon
	)
	Kit.add(backLoot, Kit.piece(b, inner, "boxes", 19.6 + gx, FLOOR, backIn - 1.3, 0).loot)
	-- (the mop sink: Furniture's detailed one, a hollow basin with a tap on the wall, or with
	-- Furniture's switch off the plain block it was)
	if Furniture.detailed then
		Kit.piece(b, inner, "mopsink", 22.6 + gx, FLOOR, backIn - 0.7, 0)
	else
		Kit.box(
			b,
			inner,
			21.4 + gx,
			23.8 + gx,
			FLOOR,
			FLOOR + 1.0,
			backIn - 1.4,
			backIn,
			C.Porcelain,
			M.SmoothPlastic,
			{
				Name = "MopSink",
			}
		)
	end
	Parts.store("FireExtinguisher", inner, Kit.cf(b, SX1 - IN - 0.5, FLOOR, PART_Z + IW + 0.5, math.pi / 2), 2.0)
	if Kit.real then
		-- (2026-12-15: a small safe for the takings, in the far corner under the high window, its
		-- door to the room. Career/LootPlaces says what it holds.)
		Kit.safe(b, inner, SX0 + IN + 1.15, FLOOR, PART_Z + IW + 1.5, -math.pi / 2, 0.75)
	end
	for _, x in { 7, 25 } do -- (was one, at 12)
		Kit.ceiling(
			b,
			inner,
			x,
			FLOOR + H,
			BACK_MID,
			18,
			{ panel = Vector3.new(4, 0.15, 0.8), color = K.Cold, brightness = 0.9 }
		)
	end
	Kit.room(b, "back room", 0, backLoot)

	-- Inside boxes, the camera, the walls' lights, a pole over the bays.
	Kit.inside(b, SX0 + IN, SX1 - IN, FLOOR, FLOOR + H, SZ0 + IN, PART_Z - IW, 0)
	Kit.inside(b, SX0 + IN, SX1 - IN, FLOOR, FLOOR + H, PART_Z + IW, SZ1 - IN, 0)
	Kit.camera(
		b,
		Vector3.new(SX1 - IN - 1.2, FLOOR + 9.4, SZ0 + 1.2),
		Vector3.new(14 + GROW_X / 2, FLOOR, 11 + gz),
		Vector3.new(-1, 0, 0)
	)
	Kit.wallPack(b, shell, Vector3.new(SX1 + IN + 0.4, FLOOR + 8, BACK_MID), Vector3.new(1, 0, 0), 28, 1.2)
	Kit.wallPack(b, shell, Vector3.new(SX0 - IN - 0.4, FLOOR + 8, 12 + gb / 2), Vector3.new(-1, 0, 0), 28, 1.2)
	Kit.lampPost(b, grounds, XL + 1.5, 16 + gb, 16, Vector3.new(1, 0, 0), 40, 1.6, { angle = 120 })

	-- Corners (the clerk's places to cower), the front (cops), the leash (the plot).
	for _, p in { { -0.4, 15.6 }, { 26.6 + gx, 15.6 }, { -0.4, 18.4 }, { 26.6 + gx, 19.0 } } do
		Kit.corner(b, p[1], FLOOR, p[2] + GROW_Z)
	end
	house.front = Kit.facing(b, DOOR_X, 0.5, SZ0 - 2.4, DOOR_X, SZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	return Kit.finish(b)
end

return GasStation
