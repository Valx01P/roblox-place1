-- ModuleScript → Server.Nights.Career.Neighborhood.JewelryStore
-- The jewelry store (kind "JewelryStore", tier 4; phase 2d): on the shop plot instead of the
-- electronics store, as the town's seed picks. A pale stone box, 44 × 30, at the back of its plot
-- behind a parking lot.
--   • The glass storefront: six tall panes from the floor up (CareerWindow + CarSmash) either
--     side of a locked glass door, under a canopy, with no wall in front: you can drive in.
--   • The showroom: lit glass display cases along both side walls and the back, four island
--     cases in the middle, a service counter with the till. Each case is a cabinet with a velvet
--     deck under a glass box; its lid is a breakable pane (CareerWindow, attr Case = true: break
--     it or cut it, then reach in). Warm ceiling lights; two cameras.
--   • Behind it (a locked staff door): the stock room (racks, the jeweller's bench, the locked
--     back door, a camera) and the locked back office (desk, CCTV monitors, the CareerSafe).
--   • Two guards' patrols: one round the island cases, one round the building and the lot.
-- Plot frame (LandmarkKit): local -Z faces the street. The building keeps 6 studs behind it; a
-- deeper plot just gets a longer lot. Layout is for the minimum plot, 80 × 60.

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local Furniture = require(script.Parent.Furniture)
local ShopLooks = require(script.Parent.ShopLooks)
local OutLooks = require(script.Parent.OutLooks)

local JewelryStore = {}

local M = Parts.M
local C = Parts.C
local K = Kit.C

local FLOOR = 1.0 -- the shop floor above the ground
local H = 13 -- storey height (floor to ceiling)
local BX0, BX1, BZ0, BZ1 = -22, 22, -6, 24 -- outside walls' centre lines
local PART_Z = 12 -- the showroom in front of this wall, the stock room and the office behind
local OFFICE_X = 4 -- the stock room west of this wall, the office east
local IN = 0.4 -- half an outside wall
local IW = 0.25 -- half an inside wall
local DECK = FLOOR + 2.2 -- a display case's velvet deck
local LID = FLOOR + 3.7 -- the top of its glass

local STONE = Color3.fromRGB(198, 192, 180)
local CABINET = Color3.fromRGB(44, 38, 36)
local VELVET = Color3.fromRGB(58, 34, 44)
local GOLD = Color3.fromRGB(176, 146, 86)
local GLOW = Color3.fromRGB(255, 240, 220)

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- A lit glass display case over local x0..x1 × z0..z1: a dark cabinet, a velvet deck under a
-- glass box with a light strip, the lid a breakable pane. `wall` ("x0" | "x1" | "z1"): the side
-- standing against a wall (velvet backing there instead of glass). nx × nz loot spots on the deck.
local function displayCase(
	b: Kit.B,
	parent: Instance,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	nx: number,
	nz: number,
	loot: { CFrame },
	wall: string?
)
	local gt = 0.12
	local top = LID - 0.15
	-- (ShopLooks' case, 2026-12-18: the same cabinet, deck and panes in the same places, finer;
	-- the lid and the spots stay this file's. Kept old, the boxes below)
	local new = ShopLooks.displayCase(parent, Kit.cf(b, (x0 + x1) / 2, FLOOR, (z0 + z1) / 2), x1 - x0, z1 - z0, {
		cabinet = CABINET,
		metal = GOLD,
		cloth = VELVET,
		glow = GLOW,
		deck = DECK - FLOOR,
		top = top - FLOOR,
		lid = LID - FLOOR,
		wall = wall,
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
	local function backing(ax0: number, ax1: number, az0: number, az1: number)
		Kit.box(b, parent, ax0, ax1, DECK, top, az0, az1, VELVET, M.Fabric, { Name = "CaseBack" })
	end
	if not new then
		Kit.box(b, parent, x0, x1, FLOOR, DECK, z0, z1, CABINET, M.Wood, { Name = "DisplayCase" })
		Kit.dbox(b, parent, x0 - 0.04, x1 + 0.04, FLOOR + 0.1, FLOOR + 0.25, z0 - 0.04, z1 + 0.04, GOLD, M.Metal)
		Kit.dbox(b, parent, x0 + 0.12, x1 - 0.12, DECK, DECK + 0.04, z0 + 0.12, z1 - 0.12, VELVET, M.Fabric)
		glass(x0, x1, z0, z0 + gt)
		if wall == "z1" then
			backing(x0, x1, z1 - gt, z1)
		else
			glass(x0, x1, z1 - gt, z1)
		end
		if wall == "x0" then
			backing(x0, x0 + gt, z0 + gt, z1 - gt)
		else
			glass(x0, x0 + gt, z0 + gt, z1 - gt)
		end
		if wall == "x1" then
			backing(x1 - gt, x1, z0 + gt, z1 - gt)
		else
			glass(x1 - gt, x1, z0 + gt, z1 - gt)
		end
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
	-- Its light: a warm strip just under the lid along the front, and gilt edges round the glass.
	if not new then
		Kit.dbox(b, parent, x0 + 0.2, x1 - 0.2, top - 0.14, top - 0.04, z0 + gt, z0 + gt + 0.12, GLOW, M.Neon)
		for _, z in { z0, z1 } do
			Kit.dbox(b, parent, x0 - 0.03, x1 + 0.03, top - 0.05, LID + 0.03, z - 0.03, z + 0.03, GOLD, M.Metal)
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

function JewelryStore.build(parent: Instance, plot: Kit.Plot): { [string]: any }
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "JewelryStore",
		name = "the jewelry store",
		kind = "JewelryStore",
		tier = 4,
		floors = 1,
		seed = 7417,
		trim = Color3.fromRGB(214, 208, 196),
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
	-- Low hedges either side of the sidewalk.
	for _, sx in { -1, 1 } do
		Kit.hedge(b, grounds, sx * (BX1 + 4.4), sx * (BX1 + 6), BZ0 - 6, BZ0 + 10, 2.4)
	end

	-- Floor: polished stone in the showroom, sealed concrete behind. ------------------------------
	Kit.box(b, shell, BX0 - IN, BX1 + IN, -0.8, FLOOR - 0.2, BZ0 - IN, BZ1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	Kit.box(
		b,
		shell,
		BX0 - IN,
		BX1 + IN,
		FLOOR - 0.2,
		FLOOR,
		BZ0 - IN,
		PART_Z,
		Color3.fromRGB(224, 220, 212),
		M.Marble,
		{
			Name = "Floor",
		}
	)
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
		{
			Name = "Floor",
		}
	)
	b.model.PrimaryPart = b.shell:FindFirstChild("Foundation") :: BasePart

	-- Outside walls. --------------------------------------------------------------------------------
	local plaster = Color3.fromRGB(232, 228, 220)
	local function store(c: number, w: number): Kit.Op
		return { c = c, w = w, kind = "store", bottom = 0.05, top = 10 }
	end
	Kit.shell(b, 0, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, FLOOR, H, 0, STONE, M.Limestone, plaster, {
		front = {
			store(-19, 4.6),
			store(-13, 7),
			store(-6, 7),
			{
				c = 0,
				w = 4.6,
				kind = "door",
				style = "glass",
				doorKind = "Front",
				key = Kit.KEY,
				label = "Front door",
			},
			store(6, 7),
			store(13, 7),
			store(19, 4.6),
		},
		back = {
			{
				c = -12,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Back door",
				leaf = Color3.fromRGB(110, 114, 118),
				leafMaterial = M.Metal,
			},
			{ c = 13, w = 4, kind = "window", bottom = 4.2, top = 7.4 },
		},
		left = {
			{ c = 19, w = 4, kind = "window", bottom = 4.2, top = 7.4 },
		},
		right = {
			{ c = 16, w = 5, kind = "window" },
		},
	})
	-- Storefront mullions at the pane seams.
	for _, x in { -16.5, -9.5, -2.5, 2.5, 9.5, 16.5 } do
		Kit.dbox(b, shell, x - 0.15, x + 0.15, FLOOR, FLOOR + 10.2, BZ0 - 0.7, BZ0 + 0.1, K.DarkAlu, M.Metal)
	end
	-- The security grille's housing over the glass, inside (rolled up).
	Kit.dbox(b, inner, BX0 + IN, BX1 - IN, FLOOR + 10.2, FLOOR + 11.2, BZ0 + IN, BZ0 + 1.2, K.DarkAlu, M.Metal)

	-- Inside walls. ---------------------------------------------------------------------------------
	Kit.wall(b, {
		a = V(BX0, PART_Z),
		b = V(BX1, PART_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		inset = IN,
		color = plaster,
		ops = {
			{
				c = -16,
				w = 4.2,
				kind = "door",
				label = "Staff door",
				key = Kit.KEY,
				swing = 1,
				inside = 1, -- (the stock room, behind the wall)
				leaf = Color3.fromRGB(150, 140, 128),
			},
		},
	})
	Kit.wall(b, {
		a = V(OFFICE_X, PART_Z + IW),
		b = V(OFFICE_X, BZ1 - IN),
		y0 = FLOOR,
		h = H,
		floor = 0,
		color = plaster,
		ops = {
			{ c = 18, w = 4.2, kind = "door", label = "Office", key = Kit.KEY, swing = 1, inside = 1 },
		},
	})

	-- Ceiling / roof, parapet, the canopy and its light box. -----------------------------------------
	local roofY = FLOOR + H + 0.8
	Kit.box(
		b,
		shell,
		BX0 - IN,
		BX1 + IN,
		FLOOR + H,
		roofY,
		BZ0 - IN,
		BZ1 + IN,
		Color3.fromRGB(236, 234, 230),
		M.SmoothPlastic,
		{
			Name = "Roof",
		}
	)
	for _, r in
		{
			{ BX0 - IN, BX1 + IN, BZ0 - IN, BZ0 },
			{ BX0 - IN, BX1 + IN, BZ1, BZ1 + IN },
			{ BX0 - IN, BX0, BZ0, BZ1 },
			{ BX1, BX1 + IN, BZ0, BZ1 },
		}
	do
		Kit.dbox(b, shell, r[1], r[2], roofY, roofY + 2.2, r[3], r[4], STONE, M.Limestone)
	end
	-- (OutLooks, 2026-12-18: a condenser on its rails. Kept old, the plain box.)
	if not OutLooks.condenser(shell, Kit.cf(b, -3, roofY, 17.5), 6, 5, 2.76) then
		Kit.dbox(b, shell, -6, 0, roofY, roofY + 3, 15, 20, Color3.fromRGB(150, 152, 150), M.Metal) -- an AC unit
	end
	local canopyY = FLOOR + 10.6
	Kit.box(
		b,
		shell,
		BX0 - 0.6,
		BX1 + 0.6,
		canopyY,
		canopyY + 0.5,
		BZ0 - 4.5,
		BZ0 - IN,
		Color3.fromRGB(30, 30, 32),
		M.Metal,
		{
			Name = "Canopy",
			CastShadow = true,
		}
	)
	Kit.dbox(
		b,
		shell,
		BX0 - IN,
		BX1 + IN,
		canopyY + 0.5,
		FLOOR + H,
		BZ0 - 1.0,
		BZ0 - IN,
		Color3.fromRGB(28, 28, 30),
		M.Metal
	)
	-- The light box (no lettering): a warm glowing panel and a thin gilt strip.
	Kit.dbox(
		b,
		shell,
		-9,
		9,
		canopyY + 0.9,
		canopyY + 2.6,
		BZ0 - 1.3,
		BZ0 - 1.0,
		Color3.fromRGB(246, 236, 214),
		M.Neon,
		{
			Name = "LightBox", -- (Brawl's daylight: off in a day brawl)
		}
	)
	Kit.dbox(b, shell, BX0 - IN, BX1 + IN, canopyY + 0.55, canopyY + 0.7, BZ0 - 1.05, BZ0 - 0.95, GOLD, M.Metal)
	-- (OutLooks: the canopy's edge, ribs, tie rods and downpipe; the sign's frame, and what the
	-- shop sells on it as plain shapes.)
	OutLooks.awning(shell, Kit.cf(b, (BX0 + BX1) / 2, canopyY, BZ0 - IN), BX1 - BX0 + 1.2, 4.1, 0.5, {
		color = Color3.fromRGB(30, 30, 32),
		accent = GOLD,
		rise = 1.6,
		back = 0.6,
		clear = { -10, 10 },
		drop = canopyY - 0.5,
	})
	OutLooks.shopSign(
		shell,
		Kit.cf(b, 0, canopyY + 1.75, BZ0 - 1.3),
		18,
		1.7,
		0.3,
		{ "ring", "gem", "ring", "gem", "ring" },
		Color3.fromRGB(246, 236, 214),
		Color3.fromRGB(26, 22, 18),
		GOLD,
		true
	)
	for _, x in { -12, 12 } do
		Kit.spot(b, shell, Vector3.new(x, canopyY - 0.1, BZ0 - 2.4), Vector3.new(x, 0, BZ0 - 4), 22, 120, 1.2, {
			head = Vector3.new(1.0, 1.0, 0.2),
			color = Color3.fromRGB(255, 232, 204),
			headColor = GLOW,
		})
	end

	-- The showroom. ----------------------------------------------------------------------------------------
	local caseLoot: { CFrame } = {}
	-- Wall cases down both sides (three each) and along the back (four).
	for _, z in { -3, 1, 5 } do
		displayCase(b, inner, BX0 + IN, BX0 + IN + 2.2, z, z + 4, 1, 2, caseLoot, "x0")
		displayCase(b, inner, BX1 - IN - 2.2, BX1 - IN, z, z + 4, 1, 2, caseLoot, "x1")
	end
	for _, x in { -12, -6, 0, 6 } do
		displayCase(b, inner, x, x + 6, PART_Z - IW - 2.2, PART_Z - IW, 3, 1, caseLoot, "z1")
	end
	-- Four island cases, an aisle down the middle from the door.
	for _, x in { -9, 3 } do
		for _, z in { -1.7, 3.8 } do
			displayCase(b, inner, x, x + 6, z, z + 2.4, 3, 1, caseLoot)
		end
	end
	-- Velvet panels and mirrors on the side walls over the cases (no lettering anywhere).
	for _, sx in { -1, 1 } do
		local x = if sx < 0 then BX0 + IN else BX1 - IN
		Kit.dbox(b, inner, x - sx * 0.08, x, FLOOR + 4.4, FLOOR + 9.4, -3, 9, VELVET, M.Fabric)
		for _, z in { -1, 3, 7 } do
			-- (ShopLooks' mirror: the same glass in a gilt frame; kept old, the bare glass)
			local glassCf = Kit.cf(b, x - sx * 0.08, FLOOR + 6.8, z, sx * math.pi / 2)
			if not ShopLooks.mirror(inner, glassCf, 2.2, 3.2, GOLD) then
				Kit.dbox(
					b,
					inner,
					x - sx * 0.12,
					x - sx * 0.04,
					FLOOR + 5.2,
					FLOOR + 8.4,
					z - 1.1,
					z + 1.1,
					Color3.fromRGB(180, 188, 192),
					M.Glass,
					{
						Reflectance = 0.25,
					}
				)
			end
		end
	end
	Kit.dbox(b, inner, -12, 12, FLOOR + 4.4, FLOOR + 9.4, PART_Z - IW - 0.08, PART_Z - IW, VELVET, M.Fabric)
	-- The service counter and the till.
	local showLoot: { CFrame } = {}
	local counterLook = { color = CABINET, material = M.Wood, top = K.Marble, topMaterial = M.Marble, inlay = GOLD }
	if not ShopLooks.counter(inner, Kit.cf(b, 16.25, FLOOR, 8.8), 5.5, 1.6, 3.4, counterLook) then
		Kit.box(b, inner, 13.5, 19, FLOOR, FLOOR + 3.2, 8, 9.6, CABINET, M.Wood, { Name = "Counter" })
		Kit.box(b, inner, 13.45, 19.05, FLOOR + 3.2, FLOOR + 3.4, 7.95, 9.65, K.Marble, M.Marble, {
			Name = "CounterTop",
		})
	end
	local tillCf = Kit.cf(b, 17.6, FLOOR + 3.4, 8.8, math.pi)
	if Kit.real then
		-- (2026-12-15, the shop's money is in its till: the register is the loot itself, on a spot
		-- of its own that's always full, where the dressing one stood. Career/LootPlaces.)
		table.insert(showLoot, tillCf)
		Kit.mark(showLoot, "register")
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
	table.insert(showLoot, Kit.cf(b, 14.8, FLOOR + 3.4, 8.8, math.pi))
	-- An entrance mat, and a padded bench by the window to wait on.
	Kit.dbox(b, inner, -3, 3, FLOOR, FLOOR + 0.04, BZ0 + IN, BZ0 + 4, Color3.fromRGB(40, 30, 34), M.Fabric)
	if Furniture.detailed then -- (a cushion on a dark frame, the seat where the block's top was)
		Kit.piece(
			b,
			inner,
			"bench",
			-16.7,
			FLOOR,
			BZ0 + IN + 1.2,
			math.pi,
			{ w = 4.2, d = 1.6, h = 1.6, padded = VELVET }
		)
	else
		Kit.box(
			b,
			inner,
			-18.8,
			-14.6,
			FLOOR,
			FLOOR + 1.6,
			BZ0 + IN + 0.4,
			BZ0 + IN + 2,
			VELVET,
			M.Fabric,
			{ Name = "Bench" }
		)
	end
	-- Warm ceiling lights over the cases.
	for _, x in { -12, 0, 12 } do
		for _, z in { -1, 7 } do
			Kit.ceiling(b, inner, x, FLOOR + H, z, 24, {
				panel = Vector3.new(1.6, 0.15, 1.6),
				color = Color3.fromRGB(255, 236, 210),
				brightness = 1.15,
			})
		end
	end
	Kit.room(b, "display cases", 0, caseLoot)
	Kit.room(b, "showroom counter", 0, showLoot)

	-- The stock room: racks, the jeweller's bench. ------------------------------------------------------
	local stockLoot: { CFrame } = {}
	local backIn = BZ1 - IN
	do
		local s = Kit.piece(b, inner, "shelfrack", BX0 + IN + 1.0, FLOOR, 18, -math.pi / 2, { w = 6 })
		Kit.add(stockLoot, s.loot)
	end
	do
		local s = Kit.piece(b, inner, "workbench", -2, FLOOR, backIn - 1.3, 0, { w = 7 })
		Kit.add(stockLoot, s.loot)
	end
	-- A bench lamp, a loupe stand and a small press on the bench (decor).
	Kit.dbox(b, inner, -5.2, -4.8, FLOOR + 3.2, FLOOR + 4.8, backIn - 0.6, backIn - 0.3, C.Steel, M.Metal)
	Kit.dbox(b, inner, -5.4, -4.2, FLOOR + 4.6, FLOOR + 4.9, backIn - 1.4, backIn - 0.4, C.Steel, M.Metal)
	if Furniture.detailed then -- (drawers and pulls on it; its top, where the loot sits, is where it was)
		Kit.piece(b, inner, "filing", -7.5, FLOOR, PART_Z + IW + 0.8, math.pi, { w = 2, d = 1.6, h = 4.6 })
	else
		Kit.box(
			b,
			inner,
			-8.5,
			-6.5,
			FLOOR,
			FLOOR + 4.6,
			PART_Z + IW,
			PART_Z + IW + 1.6,
			Color3.fromRGB(120, 124, 128),
			M.Metal,
			{
				Name = "Cabinet",
			}
		)
	end
	table.insert(stockLoot, Kit.cf(b, -7.5, FLOOR + 4.6, PART_Z + IW + 0.8))
	Kit.ceiling(
		b,
		inner,
		-9,
		FLOOR + H,
		18,
		18,
		{ panel = Vector3.new(4, 0.15, 0.8), color = K.Cold, brightness = 0.95 }
	)
	Kit.room(b, "stock room", 0, stockLoot)

	-- The back office: desk, CCTV, the safe. -----------------------------------------------------------
	local officeLoot: { CFrame } = {}
	local deskZ = backIn - 1.9
	local desk = Kit.store("OfficeDesk", inner, Kit.cf(b, 12, FLOOR, deskZ), Vector3.new(4.6, 3, 3.8))
	if desk then
		local top = Kit.topOf(desk) - b.frame.Position.Y
		table.insert(officeLoot, Kit.cf(b, 10.9, top, deskZ + 0.9))
		table.insert(officeLoot, Kit.cf(b, 13.1, top, deskZ + 0.9))
		Kit.mark(officeLoot, "desk", 2) -- (Kit.real: what the spots stand on, for Career/LootPlaces)
	else
		Kit.add(officeLoot, Kit.piece(b, inner, "desk", 12, FLOOR, deskZ, 0).loot)
	end
	Kit.safe(b, inner, BX1 - IN - 1.7, FLOOR, backIn - 1.5, 0)
	local cx = OFFICE_X + IW
	local cctv = ShopLooks.cctv(inner, Kit.cf(b, cx + 1.1, FLOOR, 14.3, -math.pi / 2), 3, { -0.7, 0.9 }, C.DarkWood)
	if not cctv then
		Kit.box(b, inner, cx, cx + 2.2, FLOOR + 2.5, FLOOR + 2.7, 12.8, 15.8, C.DarkWood, M.Wood, {
			Name = "MonitorDesk",
		})
		Kit.box(b, inner, cx, cx + 2, FLOOR, FLOOR + 2.5, 13, 13.4, C.DarkWood, M.Wood, { Name = "MonitorDesk" })
		Kit.box(b, inner, cx, cx + 2, FLOOR, FLOOR + 2.5, 15.2, 15.6, C.DarkWood, M.Wood, { Name = "MonitorDesk" })
	end
	for i = 0, 1 do
		if cctv then
			break
		end
		local z = 13.6 + i * 1.6
		Kit.dbox(b, inner, cx + 0.3, cx + 0.5, FLOOR + 3.2, FLOOR + 4.3, z - 0.65, z + 0.65, C.Black, M.SmoothPlastic)
		Kit.dbox(
			b,
			inner,
			cx + 0.5,
			cx + 0.52,
			FLOOR + 3.3,
			FLOOR + 4.2,
			z - 0.55,
			z + 0.55,
			Color3.fromRGB(70, 96, 120),
			M.Neon,
			{ Name = "Screen" } -- (a monitor: it stays on with the room dark, Career/RoomLights)
		)
	end
	if Furniture.detailed then
		Kit.piece(b, inner, "filing", 19, FLOOR, PART_Z + IW + 1, math.pi, { w = 2, d = 2, h = 4.5 })
	else
		Kit.box(
			b,
			inner,
			18,
			20,
			FLOOR,
			FLOOR + 4.5,
			PART_Z + IW,
			PART_Z + IW + 2,
			Color3.fromRGB(120, 124, 128),
			M.Metal,
			{
				Name = "FilingCabinet",
			}
		)
	end
	Kit.ceiling(b, inner, 13, FLOOR + H, 17.5, 16, { panel = Vector3.new(3, 0.15, 1.4), brightness = 1.0 })
	Kit.room(b, "back office", 0, officeLoot)

	-- Inside boxes.
	Kit.inside(b, BX0 + IN, BX1 - IN, FLOOR, FLOOR + H, BZ0 + IN, PART_Z - IW, 0)
	Kit.inside(b, BX0 + IN, OFFICE_X - IW, FLOOR, FLOOR + H, PART_Z + IW, BZ1 - IN, 0)
	Kit.inside(b, OFFICE_X + IW, BX1 - IN, FLOOR, FLOOR + H, PART_Z + IW, BZ1 - IN, 0)

	-- Outside lights: two lot poles, wall packs on the sides and over the back door; a dumpster.
	for _, x in { -24, 24 } do
		Kit.lampPost(b, grounds, x, FE + 5, 16, Vector3.new(0, 0, 1), 46, 1.8, { angle = 130 })
	end
	Kit.wallPack(b, shell, Vector3.new(BX0 - IN - 0.4, FLOOR + 9, 8), Vector3.new(-1, 0, 0), 30, 1.3)
	Kit.wallPack(b, shell, Vector3.new(BX1 + IN + 0.4, FLOOR + 9, 8), Vector3.new(1, 0, 0), 30, 1.3)
	Kit.wallPack(b, shell, Vector3.new(-12, FLOOR + 8.6, BZ1 + IN + 0.4), Vector3.new(0, 0, 1), 26, 1.3)
	local green = Color3.fromRGB(46, 84, 62)
	if not OutLooks.dumpster(grounds, Kit.cf(b, 5, 0.2, BZ1 + IN + 1.4), 6, 2.4, 4.2, green, true) then
		Kit.box(b, grounds, 2, 8, 0.2, 4.4, BZ1 + IN + 0.2, BZ1 + IN + 2.6, green, M.Metal, { Name = "Dumpster" })
	end

	-- Cameras: the showroom from both front corners, the stock room, the office, the lot.
	Kit.camera(b, Vector3.new(BX0 + 1.6, FLOOR + 11.6, BZ0 + 1.6), Vector3.new(6, FLOOR, 8), Vector3.new(1, 0, 0))
	Kit.camera(b, Vector3.new(BX1 - 1.6, FLOOR + 11.6, BZ0 + 1.6), Vector3.new(-6, FLOOR, 8), Vector3.new(-1, 0, 0))
	Kit.camera(
		b,
		Vector3.new(OFFICE_X - 1.6, FLOOR + 11, PART_Z + 1.4),
		Vector3.new(-12, FLOOR, BZ1 - 2),
		Vector3.new(0, 0, 1)
	)
	Kit.camera(
		b,
		Vector3.new(BX1 - 1.6, FLOOR + 11, PART_Z + 1.4),
		Vector3.new(14, FLOOR, BZ1 - 2),
		Vector3.new(0, 0, 1)
	)
	Kit.camera(b, Vector3.new(BX0 + 1.4, canopyY - 0.9, BZ0 - 1.6), Vector3.new(0, 0, FE + 8), Vector3.new(0, 0, -1))

	-- Guards: one round the island cases, one round the building.
	Kit.route(b, FLOOR, { { -12, -3.9 }, { 12, -3.9 }, { 12, 7.6 }, { -12, 7.6 } })
	local ox = math.min(W / 2 - 4, BX1 + 7)
	Kit.route(b, 0.2, { { -ox, FE + 8 }, { ox, FE + 8 }, { ox, BZ1 + 4.2 }, { -ox, BZ1 + 4.2 } })

	-- Corners (somewhere to cower), the front (cops), the leash (the plot).
	for _, p in
		{
			{ BX0 + 1.4, BZ0 + 1.4 },
			{ BX1 - 1.4, BZ0 + 1.4 },
			{ 16.2, 10.8 },
			{ BX0 + 1.4, PART_Z + 1.4 },
			{ OFFICE_X - 1.2, BZ1 - 1.4 },
			{ OFFICE_X + 1.6, BZ1 - 1.4 },
		}
	do
		Kit.corner(b, p[1], FLOOR, p[2])
	end
	house.front = Kit.facing(b, 0, 0.5, BZ0 - 4, 0, BZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	return Kit.finish(b)
end

return JewelryStore
