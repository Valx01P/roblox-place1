-- ModuleScript → Server.Nights.Career.Neighborhood.TechShop
-- The electronics store (kind "TechShop", tier 2.5): a one-storey brick box, 52 × 34, set at the
-- back of its plot behind a parking lot.
--   • The glass storefront: six tall panes from the floor up (CareerWindow + CarSmash) either
--     side of a locked glass door, under a canopy, with no wall in front: you can drive in.
--   • The sales floor: six display tables, wall counters, a TV bench, glass cases and the
--     checkout (lots of loot spots); cold LED panels; two cameras.
--   • Behind it, the stock room (steel racks, pallets, the locked back door, a camera) and the
--     locked back office (desk, CCTV monitors, the CareerSafe).
--   • Two guards' patrols: one round the sales floor, one round the building and the lot.
-- Plot frame (LandmarkKit): local -Z faces the street. The building keeps 6 studs behind it; a
-- deeper plot just gets a longer lot. Layout is for the minimum plot, 80 × 60.

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local Furniture = require(script.Parent.Furniture)
local ShopLooks = require(script.Parent.ShopLooks)
local OutLooks = require(script.Parent.OutLooks)

local TechShop = {}

local M = Parts.M
local C = Parts.C
local K = Kit.C

local FLOOR = 1.0 -- the shop floor above the ground
local H = 14 -- storey height (floor to ceiling)
local BX0, BX1, BZ0, BZ1 = -26, 26, -10, 24 -- outside walls' centre lines
local PART_Z = 12 -- sales floor in front of this wall, stock room and office behind
local OFFICE_X = 6 -- stock room west of this wall, office east
local IN = 0.4 -- half an outside wall
local IW = 0.25 -- half an inside wall

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- A display table (8 × 4, 3 tall) at local (x, z): a top on a plinth with a lit kick strip.
local function displayTable(b: Kit.B, parent: Instance, x: number, z: number, loot: { CFrame })
	local w, d, h = 8, 4, 3
	local top, base = Color3.fromRGB(226, 226, 222), Color3.fromRGB(168, 170, 172)
	-- (ShopLooks' table, 2026-12-18: the same top on the same plinth; kept old, the three boxes)
	if not ShopLooks.displayTable(parent, Kit.cf(b, x, FLOOR, z), w, d, h, top, base, K.Cold) then
		Kit.box(
			b,
			parent,
			x - w / 2,
			x + w / 2,
			FLOOR + h - 0.25,
			FLOOR + h,
			z - d / 2,
			z + d / 2,
			top,
			M.SmoothPlastic,
			{ Name = "DisplayTable" }
		)
		Kit.box(
			b,
			parent,
			x - w / 2 + 0.5,
			x + w / 2 - 0.5,
			FLOOR,
			FLOOR + h - 0.25,
			z - d / 2 + 0.5,
			z + d / 2 - 0.5,
			base,
			M.SmoothPlastic,
			{ Name = "DisplayTable" }
		)
		Kit.dbox(
			b,
			parent,
			x - w / 2 + 0.45,
			x + w / 2 - 0.45,
			FLOOR + 0.05,
			FLOOR + 0.2,
			z - d / 2 + 0.45,
			z + d / 2 - 0.45,
			K.Cold,
			M.Neon
		)
	end
	Kit.grid(Kit.cf(b, x, FLOOR + h, z), w - 2, d - 1.4, 2, 2, loot, b.rng)
	Kit.mark(loot, "table", 4) -- (Kit.real: what the spots stand on, for Career/LootPlaces)
end

-- A counter along a wall: `len` long, `d` deep, from local (x0, z0) to (x1, z1) (one of the two
-- spans is the depth), spots every ~2.8 facing `yaw`. `face`: the way its customers' side looks
-- (a yaw), `wall`: it stands with its back against one (ShopLooks' counter is told both).
local function counter(
	b: Kit.B,
	parent: Instance,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	h: number,
	yaw: number,
	loot: { CFrame },
	spacing: number?,
	face: number,
	wall: boolean
)
	local alongX = (x1 - x0) >= (z1 - z0)
	local len = if alongX then x1 - x0 else z1 - z0
	local body = Color3.fromRGB(72, 74, 78)
	local look = { color = body, material = M.SmoothPlastic, top = K.Marble, topMaterial = M.Marble, wall = wall }
	local at = Kit.cf(b, (x0 + x1) / 2, FLOOR, (z0 + z1) / 2, face)
	if not ShopLooks.counter(parent, at, len, if alongX then z1 - z0 else x1 - x0, h, look) then
		Kit.box(b, parent, x0, x1, FLOOR, FLOOR + h - 0.2, z0, z1, body, M.SmoothPlastic, { Name = "Counter" })
		Kit.box(
			b,
			parent,
			x0 - 0.05,
			x1 + 0.05,
			FLOOR + h - 0.2,
			FLOOR + h,
			z0 - 0.05,
			z1 + 0.05,
			K.Marble,
			M.Marble,
			{ Name = "CounterTop" }
		)
	end
	local gap = spacing or 2.8
	local n = math.max(1, math.floor(len / gap))
	for i = 1, n do
		local s = -len / 2 + len * (i - 0.5) / n
		local x = if alongX then (x0 + x1) / 2 + s else (x0 + x1) / 2
		local z = if alongX then (z0 + z1) / 2 else (z0 + z1) / 2 + s
		table.insert(loot, Kit.cf(b, x, FLOOR + h, z, yaw + b.rng:NextNumber(-0.2, 0.2)))
	end
end

function TechShop.build(parent: Instance, plot: Kit.Plot): { [string]: any }
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "TechShop",
		name = "the electronics store",
		kind = "TechShop",
		tier = 2.5,
		floors = 1,
		seed = 7301,
		trim = Color3.fromRGB(170, 166, 158),
	})
	local house = b.house
	-- Anchor the building to the back of the plot (a deeper plot gets a longer lot).
	local oz = D / 2 - 30
	b.frame = plot.cf * CFrame.new(0, 0, oz)
	local FE = -D / 2 - oz -- the plot's front edge (local)
	local BE = D / 2 - oz -- its back edge
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)
	local shell, inner, grounds = b.shell, b.interior, b.grounds

	-- Ground: paint under the paving, then the lot, the sidewalk and the service strip.
	Kit.paint(b, -W / 2 + 1, FE + 1, W / 2 - 1, BE - 1, M.Concrete)
	Kit.slab(b, grounds, -W / 2, W / 2, FE, BZ0 - 6, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Lot" })
	if roadEdge < FE - 0.5 then
		Kit.slab(b, grounds, -14, 14, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Apron" })
	end
	Kit.slab(b, grounds, BX0 - 4, BX1 + 4, BZ0 - 6, BZ0 - IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, {
		Name = "Sidewalk",
	})
	-- A walk round the sides and the back (the outside guard's beat).
	Kit.slab(b, grounds, -W / 2, BX0 - IN, BZ0 - IN, BE, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	Kit.slab(b, grounds, BX1 + IN, W / 2, BZ0 - IN, BE, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	Kit.slab(b, grounds, BX0 - IN, BX1 + IN, BZ1 + IN, BE, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	-- Parking stripes (eight bays, nose to the store), and a disabled-bay box by the door.
	for i = 0, 8 do
		local x = -24 + i * 6
		Kit.stripe(b, grounds, x - 0.15, x + 0.15, BZ0 - 18, BZ0 - 7, 0.2)
	end
	Kit.stripe(b, grounds, -24, 24, BZ0 - 18.3, BZ0 - 18, 0.2)

	-- Floor: tiles on the sales floor, sealed concrete behind.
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
		Color3.fromRGB(206, 206, 202),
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

	-- Outside walls.
	local brick, plaster = K.DarkBrick, Color3.fromRGB(226, 226, 222)
	local function store(c: number, w: number): Kit.Op
		return { c = c, w = w, kind = "store", bottom = 0.05, top = 10 }
	end
	local high = { bottom = 4.2, top = 9.2 }
	Kit.shell(b, 0, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, FLOOR, H, 0, brick, M.Brick, plaster, {
		front = {
			store(-20.45, 7.1),
			store(-13.35, 7.1),
			store(-6.25, 7.1),
			{
				c = 0,
				w = 4.6,
				kind = "door",
				style = "glass",
				doorKind = "Front",
				key = Kit.KEY,
				label = "Front door",
			},
			store(6.25, 7.1),
			store(13.35, 7.1),
			store(20.45, 7.1),
		},
		back = {
			{
				c = -10,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Back door",
				leaf = Color3.fromRGB(110, 114, 118),
				leafMaterial = M.Metal,
			},
			{ c = 16, w = 5, kind = "window", bottom = 3.0, top = 8.0 },
		},
		left = {
			{ c = -3, w = 5, kind = "window", bottom = high.bottom, top = high.top },
			{ c = 5, w = 5, kind = "window", bottom = high.bottom, top = high.top },
		},
		right = {
			{ c = -3, w = 5, kind = "window", bottom = high.bottom, top = high.top },
			{ c = 5, w = 5, kind = "window", bottom = high.bottom, top = high.top },
			{ c = 18, w = 5, kind = "window" },
		},
	})
	-- Storefront mullions at the pane seams.
	for _, x in { -23.95, -16.9, -9.8, 9.8, 16.9, 23.95 } do
		Kit.dbox(b, shell, x - 0.15, x + 0.15, FLOOR, FLOOR + 10.2, BZ0 - 0.7, BZ0 + 0.1, K.DarkAlu, M.Metal)
	end

	-- Inside walls.
	Kit.wall(b, {
		a = V(BX0, PART_Z),
		b = V(BX1, PART_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		inset = IN,
		color = plaster,
		ops = {
			{ c = -18, w = 4.2, kind = "door", label = "Stock room", swing = 1, leaf = Color3.fromRGB(150, 152, 150) },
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
			{ c = 15.5, w = 4.2, kind = "door", label = "Office", key = Kit.KEY, swing = 1, inside = 1 },
		},
	})

	-- Ceiling / roof, parapet, the canopy and the sign band.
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
		Color3.fromRGB(232, 232, 228),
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
		Kit.dbox(b, shell, r[1], r[2], roofY, roofY + 2.2, r[3], r[4], brick, M.Brick)
	end
	for _, x in { -14, 10 } do
		-- (OutLooks, 2026-12-18: a condenser on its rails. Kept old, the plain box.)
		if not OutLooks.condenser(shell, Kit.cf(b, x + 3, roofY, 16.5), 6, 5, 2.76) then
			Kit.dbox(b, shell, x, x + 6, roofY, roofY + 3, 14, 19, Color3.fromRGB(150, 152, 150), M.Metal) -- AC units
		end
	end
	local canopyY = FLOOR + 10.6
	Kit.box(b, shell, BX0 - 0.6, BX1 + 0.6, canopyY, canopyY + 0.5, BZ0 - 5.5, BZ0 - IN, K.DarkAlu, M.Metal, {
		Name = "Canopy",
		CastShadow = true,
	})
	Kit.dbox(
		b,
		shell,
		BX0 - IN,
		BX1 + IN,
		canopyY + 0.5,
		FLOOR + H,
		BZ0 - 1.0,
		BZ0 - IN,
		Color3.fromRGB(44, 46, 50),
		M.Metal
	)
	-- The light box (no lettering): a pale glowing panel, and a thin cold accent strip.
	Kit.dbox(
		b,
		shell,
		-11,
		11,
		canopyY + 0.9,
		canopyY + 3.0,
		BZ0 - 1.3,
		BZ0 - 1.0,
		Color3.fromRGB(226, 232, 240),
		M.Neon,
		{ Name = "LightBox" } -- (Brawl's daylight: off in a day brawl)
	)
	Kit.dbox(b, shell, BX0 - IN, BX1 + IN, canopyY + 0.55, canopyY + 0.7, BZ0 - 1.05, BZ0 - 0.95, K.Cold, M.Neon)
	-- (OutLooks: the canopy's edge, ribs, tie rods and downpipe; the sign's frame, and what the
	-- shop sells on it as plain shapes.)
	OutLooks.awning(
		shell,
		Kit.cf(b, (BX0 + BX1) / 2, canopyY, BZ0 - IN),
		BX1 - BX0 + 1.2,
		5.1,
		0.5,
		{ color = K.DarkAlu, rise = 2.4, back = 0.6, clear = { -12, 12 }, drop = canopyY - 0.5 }
	)
	OutLooks.shopSign(
		shell,
		Kit.cf(b, 0, canopyY + 1.95, BZ0 - 1.3),
		22,
		2.1,
		0.3,
		{ "phone", "laptop", "screen", "laptop", "phone" },
		Color3.fromRGB(226, 232, 240),
		Color3.fromRGB(22, 26, 34),
		K.DarkAlu,
		true
	)
	for _, x in { -14, 14 } do
		Kit.spot(b, shell, Vector3.new(x, canopyY - 0.1, BZ0 - 2.6), Vector3.new(x, 0, BZ0 - 4), 22, 120, 1.3, {
			head = Vector3.new(1.2, 1.2, 0.2),
			color = K.Cold,
			headColor = K.Cold,
		})
	end

	-- Sales floor ---------------------------------------------------------------------------------
	local salesLoot: { CFrame } = {}
	for _, x in { -14, 0, 14 } do
		for _, z in { -1, 6 } do
			displayTable(b, inner, x, z, salesLoot)
		end
	end
	-- Wall counters under the high windows (dark backboards with a strip light above).
	local tableSpots = #salesLoot
	counter(b, inner, BX0 + IN, BX0 + IN + 2.4, -4, 10, 3.2, -math.pi / 2, salesLoot, nil, -math.pi / 2, true)
	counter(b, inner, BX1 - IN - 2.4, BX1 - IN, -4, 10, 3.2, math.pi / 2, salesLoot, nil, math.pi / 2, true)
	Kit.mark(salesLoot, "wall", #salesLoot - tableSpots)
	for _, sx in { -1, 1 } do
		local x = if sx < 0 then BX0 + IN else BX1 - IN
		Kit.dbox(
			b,
			inner,
			x - sx * 0.1,
			x,
			FLOOR + 3.2,
			FLOOR + 4.0,
			-4,
			10,
			Color3.fromRGB(40, 42, 46),
			M.SmoothPlastic
		)
		Kit.dbox(b, inner, x - sx * 0.14, x - sx * 0.04, FLOOR + 3.9, FLOOR + 4.0, -4, 10, K.Cold, M.Neon)
	end
	-- The TV bench along the partition (big spots: TVs), a dark backboard behind.
	local benchZ1 = PART_Z - IW
	local benchCol, boardCol = Color3.fromRGB(56, 58, 62), Color3.fromRGB(34, 36, 40)
	if not ShopLooks.tvBench(inner, Kit.cf(b, 6, FLOOR, benchZ1 - 0.9), 32, 1.8, 1.6, 9, 5, benchCol, boardCol) then
		Kit.box(b, inner, -10, 22, FLOOR, FLOOR + 1.6, benchZ1 - 1.8, benchZ1, benchCol, M.SmoothPlastic, {
			Name = "TVBench",
		})
		Kit.dbox(b, inner, -10, 22, FLOOR + 1.6, FLOOR + 9, benchZ1 - 0.1, benchZ1, boardCol, M.SmoothPlastic)
	end
	for i = 0, 4 do
		table.insert(salesLoot, Kit.cf(b, -6.8 + i * 6.4, FLOOR + 1.6, benchZ1 - 0.9))
	end
	Kit.mark(salesLoot, "tvbench", 5)
	-- Glass cases by the door (small things on top).
	for _, x in { -20, -8 } do
		local cf = Kit.cf(b, x, FLOOR, -6.5)
		local m = Kit.store("DisplayCase", inner, cf, Vector3.new(4, 3.4, 2))
		local topY = FLOOR + 3.4
		if m then
			topY = Kit.topOf(m) - b.frame.Position.Y
		else
			Kit.box(
				b,
				inner,
				x - 2,
				x + 2,
				FLOOR,
				FLOOR + 1.4,
				-7.5,
				-5.5,
				Color3.fromRGB(60, 62, 66),
				M.SmoothPlastic,
				{
					Name = "DisplayCase",
				}
			)
			Kit.box(b, inner, x - 2, x + 2, FLOOR + 1.4, FLOOR + 3.3, -7.5, -5.5, C.Glass, M.Glass, {
				Name = "CaseGlass",
				Transparency = 0.6,
				CastShadow = false,
			})
			Kit.box(b, inner, x - 2.05, x + 2.05, FLOOR + 3.3, FLOOR + 3.4, -7.55, -5.45, K.DarkAlu, M.Metal, {
				Name = "CaseTop",
			})
			Kit.dbox(b, inner, x - 1.8, x + 1.8, FLOOR + 1.42, FLOOR + 1.5, -7.3, -5.7, K.Cold, M.Neon)
		end
		Kit.grid(Kit.cf(b, x, topY, -6.5), 2.4, 0, 2, 1, salesLoot, b.rng)
		Kit.mark(salesLoot, "case", 2)
	end
	-- The checkout, with the till.
	counter(b, inner, 10, 18, -8.5, -6.5, 3.4, 0, salesLoot, 8, math.pi, false)
	local tillCf = Kit.cf(b, 16.8, FLOOR + 3.4, -7.4, math.pi)
	if Kit.real then
		-- (2026-12-15, the shop's money is in its till: the register is the loot itself, on a spot
		-- of its own that's always full, where the dressing one stood. Career/LootPlaces.)
		table.insert(salesLoot, tillCf)
		Kit.mark(salesLoot, "register")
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
	-- Category boards hanging over the tables (plain colour, no lettering), an entrance mat.
	for i, col in { Color3.fromRGB(70, 96, 130), Color3.fromRGB(120, 70, 66), Color3.fromRGB(78, 108, 84) } do
		local x = -14 + (i - 1) * 14
		if not ShopLooks.categoryBoard(inner, Kit.cf(b, x, FLOOR + 10.25, 2.5), 5, 1.5, H - 11, col, i) then
			Kit.dbox(b, inner, x - 2.5, x + 2.5, FLOOR + 9.5, FLOOR + 11, 2.4, 2.6, col, M.SmoothPlastic)
			Kit.dbox(b, inner, x - 0.05, x + 0.05, FLOOR + 11, FLOOR + H, 2.45, 2.55, K.DarkAlu, M.Metal)
		end
	end
	Kit.dbox(b, inner, -3, 3, FLOOR, FLOOR + 0.04, BZ0 + IN, BZ0 + 4, Color3.fromRGB(46, 46, 50), M.Fabric)
	-- Panel lights (cold LED).
	for _, x in { -14, 0, 14 } do
		for _, z in { -3, 6.5 } do
			Kit.ceiling(b, inner, x, FLOOR + H, z, 24, {
				panel = Vector3.new(4, 0.15, 2),
				color = K.Cold,
				brightness = 1.0,
			})
		end
	end
	Kit.room(b, "sales floor", 0, salesLoot)

	-- Stock room --------------------------------------------------------------------------------------
	local stockLoot: { CFrame } = {}
	local backIn = BZ1 - IN
	for _, x in { -20, 0 } do
		local s = Kit.piece(b, inner, "shelfrack", x, FLOOR, backIn - 1.0, 0, { w = 6 })
		Kit.add(stockLoot, s.loot)
		Kit.add(stockLoot, s.big)
	end
	do
		local s = Kit.piece(b, inner, "shelfrack", BX0 + IN + 1.0, FLOOR, 18, -math.pi / 2, { w = 6 })
		Kit.add(stockLoot, s.loot)
		Kit.add(stockLoot, s.big)
	end
	-- Pallets of boxed stock (one end free for a loose item).
	for _, p in { { -15, 18.5 }, { -4, 17.5 } } do
		local x, z = p[1], p[2]
		if not ShopLooks.pallet(inner, Kit.cf(b, x, FLOOR, z)) then
			Kit.box(b, inner, x - 2, x + 2, FLOOR, FLOOR + 0.5, z - 2, z + 2, C.PaleWood, M.WoodPlanks, {
				Name = "Pallet",
			})
			Kit.box(
				b,
				inner,
				x - 1.9,
				x + 0.2,
				FLOOR + 0.5,
				FLOOR + 2.6,
				z - 1.9,
				z + 1.9,
				Color3.fromRGB(176, 142, 98),
				M.Cardboard,
				{
					Name = "Boxes",
				}
			)
			Kit.box(
				b,
				inner,
				x - 1.6,
				x - 0.1,
				FLOOR + 2.6,
				FLOOR + 3.8,
				z - 1.4,
				z + 1.2,
				Color3.fromRGB(166, 134, 92),
				M.Cardboard,
				{
					Name = "Boxes",
				}
			)
		end
		table.insert(stockLoot, Kit.cf(b, x + 1.1, FLOOR + 0.5, z, math.pi / 2))
		Kit.mark(stockLoot, "pallet")
	end
	for _, x in { -16, -2 } do
		Kit.ceiling(
			b,
			inner,
			x,
			FLOOR + H,
			18,
			18,
			{ panel = Vector3.new(4, 0.15, 0.8), color = K.Cold, brightness = 0.95 }
		)
	end
	Kit.room(b, "stock room", 0, stockLoot)

	-- Back office -------------------------------------------------------------------------------------
	local officeLoot: { CFrame } = {}
	local deskZ = backIn - 1.9
	local deskCf = Kit.cf(b, 14, FLOOR, deskZ)
	local desk = Kit.store("OfficeDesk", inner, deskCf, Vector3.new(4.6, 3, 3.8))
	if desk then
		local top = Kit.topOf(desk) - b.frame.Position.Y
		table.insert(officeLoot, Kit.cf(b, 12.9, top, deskZ + 0.9))
		table.insert(officeLoot, Kit.cf(b, 15.1, top, deskZ + 0.9))
		Kit.mark(officeLoot, "desk", 2)
	else
		local s = Kit.piece(b, inner, "desk", 14, FLOOR, deskZ, 0)
		Kit.add(officeLoot, s.loot)
	end
	Kit.safe(b, inner, BX1 - IN - 1.7, FLOOR, backIn - 1.5, 0)
	-- The CCTV desk: a bench of dark monitors on the partition, faintly lit.
	local cx = OFFICE_X + IW
	local cctv =
		ShopLooks.cctv(inner, Kit.cf(b, cx + 1.1, FLOOR, 21, -math.pi / 2), 4.8, { -1.6, -0.1, 1.4 }, C.DarkWood)
	if not cctv then
		Kit.box(b, inner, cx, cx + 2.2, FLOOR + 2.5, FLOOR + 2.7, 18.6, 23.4, C.DarkWood, M.Wood, {
			Name = "MonitorDesk",
		})
		Kit.box(b, inner, cx, cx + 2, FLOOR, FLOOR + 2.5, 18.8, 19.2, C.DarkWood, M.Wood, { Name = "MonitorDesk" })
		Kit.box(b, inner, cx, cx + 2, FLOOR, FLOOR + 2.5, 22.8, 23.2, C.DarkWood, M.Wood, { Name = "MonitorDesk" })
	end
	for i = 0, 2 do
		if cctv then
			break
		end
		local z = 19.4 + i * 1.5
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
	if Furniture.detailed then -- (drawers and pulls on it, as the jeweller's)
		Kit.piece(b, inner, "filing", 21.5, FLOOR, PART_Z + IW + 1, math.pi, { w = 2, d = 2, h = 4.5 })
	else
		Kit.box(
			b,
			inner,
			20.5,
			22.5,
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
	Kit.ceiling(b, inner, 16, FLOOR + H, 17.5, 16, { panel = Vector3.new(3, 0.15, 1.4), brightness = 1.0 })
	Kit.room(b, "back office", 0, officeLoot)

	-- Inside boxes.
	Kit.inside(b, BX0 + IN, BX1 - IN, FLOOR, FLOOR + H, BZ0 + IN, PART_Z - IW, 0)
	Kit.inside(b, BX0 + IN, OFFICE_X - IW, FLOOR, FLOOR + H, PART_Z + IW, BZ1 - IN, 0)
	Kit.inside(b, OFFICE_X + IW, BX1 - IN, FLOOR, FLOOR + H, PART_Z + IW, BZ1 - IN, 0)

	-- Outside lights: two lot poles, wall packs on the sides and over the back door.
	for _, x in { -24, 24 } do
		Kit.lampPost(b, grounds, x, FE + 5, 16, Vector3.new(0, 0, 1), 46, 1.8, { angle = 130 })
	end
	Kit.wallPack(b, shell, Vector3.new(BX0 - IN - 0.4, FLOOR + 9, 8), Vector3.new(-1, 0, 0), 30, 1.3)
	Kit.wallPack(b, shell, Vector3.new(BX1 + IN + 0.4, FLOOR + 9, 8), Vector3.new(1, 0, 0), 30, 1.3)
	Kit.wallPack(b, shell, Vector3.new(-10, FLOOR + 8.6, BZ1 + IN + 0.4), Vector3.new(0, 0, 1), 26, 1.3)
	-- A dumpster in the service strip.
	local green = Color3.fromRGB(46, 84, 62)
	if not OutLooks.dumpster(grounds, Kit.cf(b, 7, 0.2, BZ1 + IN + 1.4), 6, 2.4, 4.2, green, true) then
		Kit.box(b, grounds, 4, 10, 0.2, 4.4, BZ1 + IN + 0.2, BZ1 + IN + 2.6, green, M.Metal, { Name = "Dumpster" })
	end

	-- Cameras: the floor from the front-left corner, the door from the back-right, the back door
	-- from the stock room, and the lot from the canopy.
	Kit.camera(b, Vector3.new(BX0 + 1.6, FLOOR + 12.4, BZ0 + 1.4), Vector3.new(4, FLOOR, 6), Vector3.new(1, 0, 0))
	Kit.camera(
		b,
		Vector3.new(BX1 - 1.6, FLOOR + 12.4, PART_Z - 1.4),
		Vector3.new(-2, FLOOR, BZ0 + 2),
		Vector3.new(-1, 0, 0)
	)
	Kit.camera(
		b,
		Vector3.new(OFFICE_X - 1.6, FLOOR + 11.6, PART_Z + 1.4),
		Vector3.new(-10, FLOOR, BZ1 - 2),
		Vector3.new(0, 0, 1)
	)
	Kit.camera(b, Vector3.new(BX0 + 1.4, canopyY - 0.9, BZ0 - 1.6), Vector3.new(0, 0, FE + 8), Vector3.new(0, 0, -1))

	-- Guards: one round the tables, one round the building.
	Kit.route(b, FLOOR, { { -20.6, -4.3 }, { 20.6, -4.3 }, { 20.6, 9.1 }, { -20.6, 9.1 } })
	local ox = math.min(W / 2 - 4, BX1 + 7)
	Kit.route(b, 0.2, { { -ox, FE + 8 }, { ox, FE + 8 }, { ox, BZ1 + 4.2 }, { -ox, BZ1 + 4.2 } })

	-- Corners (somewhere to cower), the front (cops), the leash (the plot).
	for _, p in
		{
			{ BX0 + 4, PART_Z - 1.4 },
			{ BX1 - 1.4, -6.2 },
			{ BX0 + 1.4, BZ0 + 1.4 },
			{ BX1 - 1.4, BZ0 + 1.4 },
			{ BX0 + 1.4, PART_Z + 1.4 },
			{ OFFICE_X - 1.2, BZ1 - 1.4 },
			{ BX1 - 1.4, PART_Z + 1.4 },
		}
	do
		Kit.corner(b, p[1], FLOOR, p[2])
	end
	house.front = Kit.facing(b, 0, 0.5, BZ0 - 4, 0, BZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	return Kit.finish(b)
end

return TechShop
