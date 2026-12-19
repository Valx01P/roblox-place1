-- ModuleScript → Server.Nights.Career.Neighborhood.TruckStop
-- The truck stop (kind "TruckStop", tier 0.4): the town's big gas station, beside the small one
-- and never in place of it. 2026-12-18, the owner: "maybe you could have another gas station
-- somewhere on the map, a bigger one, and it has like a 7/11 like convenience store with it,
-- like a classic gas station" (the kind of shop is meant, not anybody's brand: the name on it,
-- COUNTY 9 TRAVEL STOP, is made up for this town's County Road 9, and its one colour is a
-- violet band no chain wears). Written as Neighborhood/GasStation is, on LandmarkKit, on a plot
-- of 94 × 72 at the least with a road along its front. Open all night: two clerks (`posts`).
--
-- THE SWITCH is Layout.TRUCKSTOP (no plot for it); TruckStop.ON = false builds nothing.
--
--   • The forecourt: one flat asphalt apron from the road to the back of the plot. Three pump
--     islands (two pumps each, bollards at their ends) under a wide white canopy lit from
--     beneath; each pump is one Model tagged "CareerPump" in Grounds, as the small station's:
--     a player's weapon blows it, and the rest of the forecourt after it (Career/Pumps: the
--     pumps under one parent are one forecourt). A tall price sign by the road; the air and
--     the water machines and the tanks' vents at the left edge; parking bays and the dumpster
--     at the back left.
--   • The car wash bay at the right: an open-fronted block with its brushes, a spray arch, a
--     top brush on its gantry and a signal lamp. A look: nothing in it runs.
--   • The shop, 46 × 24: shop glass and an unlocked glass door across the front, bollards
--     along the walk, an ice chest, a propane cage, newspaper boxes, a bench. Inside: four
--     gondolas of snacks, two banks of drinks coolers along the back, the coffee counter with
--     a frozen drinks machine and a hot food case, and the counter with two registers (each a
--     `Till`, the small station's: Career/LootPlaces), the gift-card stand and the stock rack
--     behind the clerks. Two restrooms off the floor. Behind a locked staff door: the stock
--     room and the locked back door; off it the office, locked: the desk, the CCTV desk, the
--     safe.
--   • Two cameras (over the counter, on the front looking at the pumps), no guards.
-- Built to come apart (Career/Demolish): the walls in panels between their openings, the roof
-- and the canopy in slabs no longer than 18 studs, every fitting its own Model.
-- Plot frame (LandmarkKit): local -Z faces the street; local x = LEFT is the plot's left edge
-- and local z = BACK its back edge. A deeper plot gets a deeper apron in front, a wider one
-- more room right of the car wash. No state is kept between builds.

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local Furniture = require(script.Parent.Furniture)
local ShopLooks = require(script.Parent.ShopLooks)
local OutLooks = require(script.Parent.OutLooks)
local RoomLooks = require(script.Parent.RoomLooks)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local PropLooks = require(script.Parent.PropLooks)
local L = require(script.Parent.LodgingLooks)

local TruckStop = {}

-- (false: `build` builds nothing and answers nil; Landmarks warns and goes on)
TruckStop.ON = true
TruckStop.KIND = "TruckStop"
TruckStop.SIZE = Vector2.new(94, 72) -- the least plot: across, deep

local M = Parts.M
local C = Parts.C
local K = Kit.C
local T = PropLooks.tools
local at, dark = T.at, T.dark
local solid, trim, rod = T.solid, T.trim, T.rod
local V3 = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = M.SmoothPlastic

local FLOOR = 0.6 -- the shop floor above the ground
local H = 11 -- the shop's storey height
local LEFT = -47 -- the plot's left edge (local x)
local BACK = 36 -- its back edge (local z)
local SX0, SX1, SZ0, SZ1 = -22, 24, 8, 32 -- the shop's outside walls' centre lines
local PART_Z = 24 -- the sales floor in front of this wall, the back rooms behind
local REST_X, OFFICE_X0, OFFICE_X1 = -15.5, -9, 6 -- the back rooms' walls: restrooms, the office, the stock room
local DOOR_X = 3 -- the front door's middle
local BACK_MID = (PART_Z + SZ1) / 2
local IN = 0.4 -- half an outside wall
local IW = 0.25 -- half an inside wall
local CX0, CX1, CZ0, CZ1 = -34, 18, -25, -5 -- the canopy
local CANOPY_Y = 15.5 -- its underside
local ISLANDS = { -26, -8, 10 } -- the pump islands' centre lines (x), each along z
local ISLAND_Z0, ISLAND_Z1 = -21, -9
local ISLAND_TOP = 0.75
local PUMPS_Z = { -17, -13 }
local PUMP_TAG = "CareerPump" -- (Career/Pumps: what a player's weapon blows up)
local WX0, WX1, WZ0, WZ1 = 31, 45, 8, 32 -- the car wash bay's walls' centre lines (open at WZ0)
local WASH_H = 12

local BLOCK = rgb(196, 192, 184) -- painted block
local INNER = rgb(230, 228, 220)
local ACCENT = rgb(86, 60, 132) -- the one colour: a violet band
local WHITE = rgb(236, 236, 232)
local CAB = rgb(170, 162, 148)
local DARK = rgb(36, 38, 42)
local COLD = rgb(236, 242, 255)
-- Rows of products (no labels): crisps, sweets, cans.
local GOODS = {
	rgb(196, 64, 52),
	rgb(214, 176, 60),
	rgb(52, 96, 160),
	rgb(70, 140, 80),
	rgb(150, 60, 120),
	rgb(226, 120, 44),
	rgb(40, 40, 44),
	rgb(210, 210, 214),
}

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- A fuel pump on an island at local (x, z), its faces to the lanes either side (±X): the small
-- station's own (the stocked Career/GasPump, else its parts), one Model under `parent` tagged
-- PUMP_TAG.
local function pump(b: Kit.B, parent: Instance, x: number, z: number)
	local cf = Kit.cf(b, x, ISLAND_TOP, z, math.pi / 2)
	local model = Kit.store("GasPump", parent, cf, V3(2.6, 6.2, 1.5))
	if not model then
		model = L.piece("GasPump", parent, cf, function(m, c)
			solid(m, c, 0, 0.15, 0, 2.6, 0.3, 1.5, K.Concrete, M.Concrete, "PumpPlinth")
			local body = solid(m, c, 0, 2.4, 0, 2.2, 4.2, 1.1, WHITE, SMOOTH, "Pump")
			solid(m, c, 0, 5.15, 0, 2.4, 1.3, 1.2, WHITE, SMOOTH, "PumpHead")
			trim(m, c, 0, 5.3, 0, 2.44, 0.3, 1.24, ACCENT, SMOOTH, "Band")
			for _, s in { -1, 1 } do
				trim(m, c, 0, 3.7, s * 0.57, 1.1, 0.7, 0.04, rgb(60, 90, 110), M.Neon, "Readout")
				trim(m, c, -s * 0.7, 2.4, s * 0.7, 0.36, 0.9, 0.3, DARK, SMOOTH, "Nozzle")
				trim(m, c, -s * 0.9, 1.4, s * 0.72, 0.12, 2.0, 0.12, DARK, SMOOTH, "Hose")
			end
			return body
		end)
		model:SetAttribute("PropLook", nil)
	end
	CollectionService:AddTag(model, PUMP_TAG)
end

-- A double-sided gondola of snacks along local z at x (z0..z1), the small station's: ShopLooks'
-- stocked gondola, and loot spots on its middle shelf (two a side).
local function gondola(b: Kit.B, parent: Instance, x: number, z0: number, z1: number, loot: { CFrame })
	local colors: { Color3 } = {}
	for _ = 1, 6 do
		table.insert(colors, Parts.pick(b.rng, GOODS))
	end
	if not ShopLooks.gondola(parent, Kit.cf(b, x, FLOOR, (z0 + z1) / 2, math.pi / 2), z1 - z0, colors, CAB) then
		Kit.box(b, parent, x - 0.8, x + 0.8, FLOOR, FLOOR + 0.5, z0, z1, CAB, M.Metal, { Name = "Gondola" })
		Kit.box(b, parent, x - 0.08, x + 0.08, FLOOR + 0.5, FLOOR + 5.0, z0, z1, CAB, M.Metal, { Name = "Gondola" })
		for _, y in { FLOOR + 1.8, FLOOR + 3.1, FLOOR + 4.4 } do
			Kit.box(b, parent, x - 0.8, x + 0.8, y - 0.1, y, z0, z1, C.Steel, M.Metal, { Name = "Shelf" })
		end
	end
	for _, s in { -1, 1 } do
		for _, z in { z0 + 1.2, z1 - 1.2 } do
			table.insert(loot, Kit.cf(b, x + s * 0.45, FLOOR + 3.1, z, -s * math.pi / 2))
		end
	end
	Kit.mark(loot, "shelf", 4)
end

-- The lot: the apron, the walks, the bays, what stands at its edges. ----------------------------------
local function lot(b: Kit.B, XL: number, XR: number, FE: number, roadEdge: number, cache: L.Cache)
	local grounds = b.grounds
	Kit.paint(b, XL + 1, FE + 1, XR - 1, BACK - 1, M.Concrete)
	Kit.slab(b, grounds, XL, XR, FE, BACK, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Forecourt" })
	if roadEdge < FE - 0.5 then
		Kit.slab(b, grounds, XL + 2, XR - 2, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Apron" })
	end
	Kit.dbox(b, grounds, CX0, CX1, 0.2, 0.23, CZ0, CZ1, K.Concrete, M.Concrete) -- the pumps' concrete
	Kit.slab(b, grounds, SX0 - IN, SX1 + IN, SZ0 - 3.6, SZ0 - IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, {
		Name = "Walk",
	})
	Kit.slab(b, grounds, SX1 + IN, WX0 - IN, SZ0 - 3.6, SZ1 + IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, {
		Name = "Walk",
	})
	-- Parking bays at the back left, nose to the plot's edge; the dumpster on its pad behind them.
	for _, z in { 9, 15, 21, 27 } do
		Kit.stripe(b, grounds, XL + 2, XL + 22, z - 0.15, z + 0.15, 0.2)
	end
	for _, z in { 12, 18, 24 } do
		OutLooks.wheelStop(grounds, Kit.cf(b, XL + 3.4, 0.2, z, math.pi / 2), 4.4)
	end
	local green = rgb(46, 84, 62)
	if not OutLooks.dumpster(grounds, Kit.cf(b, XL + 22, 0.2, BACK - 2.4), 6, 3, 4.17, green, true) then
		Kit.box(b, grounds, XL + 19, XL + 25, 0.2, 4.4, BACK - 3.9, BACK - 0.9, green, M.Metal, { Name = "Dumpster" })
	end
	-- The tanks' vents at the left edge, their fill covers on the paving behind the canopy.
	OutLooks.tankVents(
		grounds,
		Kit.cf(b, XL + 1.3, 0.2, -15, math.pi / 2),
		11,
		{ Kit.cf(b, -22, 0.2, -1.5), Kit.cf(b, -19, 0.2, -1.5), Kit.cf(b, -16, 0.2, -1.5), Kit.cf(b, -13, 0.2, -1.5) }
	)
	-- Air and water, side by side at the left edge (their faces to the forecourt, +x).
	for i, col in { rgb(70, 90, 120), rgb(170, 60, 50) } do
		local z = if i == 1 then -3 else 0.4
		if not ShopLooks.airMachine(grounds, Kit.cf(b, XL + 2.5, 0.2, z, -math.pi / 2), 1.0, 1.4, 4.2, col) then
			Kit.box(b, grounds, XL + 1.8, XL + 3.2, 0.2, 4.4, z - 0.5, z + 0.5, col, M.Metal, { Name = "AirMachine" })
		end
	end
	for _, z in { -5.2, 2.6 } do
		if not OutLooks.bollard(grounds, Kit.cf(b, XL + 4.2, 0.2, z), 3, 0.5, C.Yellow) then
			Kit.column(b, grounds, XL + 4.2, 0.2, z, 3, 0.5, C.Yellow, M.Metal)
		end
	end
	-- The road sign, and the lot's lamps.
	L.fuelSign(grounds, Kit.cf(b, XR - 8, 0.2, FE + 3.5), 30, "COUNTY 9", ACCENT)
	Kit.lampPost(b, grounds, XL + 1.5, 18, 16, V3(1, 0, 0), 40, 1.6, { angle = 120 })
	Kit.lampPost(b, grounds, XR - 1.5, -12, 16, V3(-1, 0, 0), 40, 1.6, { angle = 120 })
	-- Out front of the shop: the ice chest, the propane cage, newspaper boxes, a bin, a bench.
	if not ShopLooks.iceChest(grounds, Kit.cf(b, -18.6, 0.5, 6.1), 3.6, 2.4, 3.1, WHITE, ACCENT) then
		Kit.box(b, grounds, -20.4, -16.8, 0.5, 3.6, 4.9, 7.3, WHITE, SMOOTH, { Name = "IceChest" })
	end
	if not ShopLooks.cylinderCage(grounds, Kit.cf(b, -13.6, 0.5, 6.2), 3, 2.4, 3.7, C.Chainlink) then
		Kit.box(b, grounds, -15.1, -12.1, 0.5, 4.2, 5.0, 7.4, C.Chainlink, M.Metal, { Name = "PropaneCage" })
	end
	for i, col in { rgb(52, 84, 150), rgb(176, 58, 48), rgb(214, 170, 60) } do
		L.stamp(cache, "news" .. i, "NewsBox", grounds, Kit.cf(b, -10.2 + i * 1.9, 0.5, 6.7), L.newsBox(col))
	end
	if not Parts.breakable(Parts.store("TrashCan", grounds, Kit.cf(b, -1.4, 0.5, 6.6), 2.6), "Bin") then
		local can = Parts.model("TrashCan", grounds)
		Kit.column(b, can, -1.4, 0.5, 6.6, 2.6, 1.3, DARK, M.Metal)
		Parts.breakable(can, "Bin")
	end
	local benchAt = Kit.cf(b, 10.5, 0.5, 6.7)
	if not RoomLooks.bench(grounds, benchAt, 5, 1.4, 1.6, C.DarkWood) then
		Kit.box(b, grounds, 8, 13, 0.5, 2.1, 6.0, 7.4, C.DarkWood, M.Wood, { Name = "Bench" })
	end
	-- Bollards along the walk's edge, clear of the door.
	for _, x in { -20, -14, -8, -2, 8, 14, 20 } do
		if not OutLooks.bollard(grounds, Kit.cf(b, x, 0.2, 3.9), 3, 0.5, C.Yellow) then
			Kit.column(b, grounds, x, 0.2, 3.9, 3, 0.5, C.Yellow, M.Metal)
		end
	end
end

-- The pump islands and the canopy. ---------------------------------------------------------------------
local function forecourt(b: Kit.B)
	local shell, grounds = b.shell, b.grounds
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
				{ PUMPS_Z[1] - islandMid, PUMPS_Z[2] - islandMid },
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
			-- (an extinguisher or a windscreen station on each post; the downpipes down the back pair)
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
		for _, z in PUMPS_Z do
			pump(b, grounds, x, z)
		end
	end
	-- The canopy in three slabs, its fascia with the violet band, span by span.
	local xs = L.cuts(CX0, CX1, 18)
	for i = 1, #xs - 1 do
		local x0, x1 = xs[i], xs[i + 1]
		Kit.box(
			b,
			shell,
			x0,
			x1,
			CANOPY_Y,
			CANOPY_Y + 0.6,
			CZ0,
			CZ1,
			WHITE,
			SMOOTH,
			{ Name = "Canopy", CastShadow = true }
		)
		for _, z in { CZ0 - 0.15, CZ1 + 0.15 } do
			Kit.dbox(
				b,
				shell,
				x0,
				x1,
				CANOPY_Y - 0.4,
				CANOPY_Y + 1.8,
				z - 0.15,
				z + 0.15,
				WHITE,
				SMOOTH,
				{ Name = "Fascia" }
			)
			Kit.dbox(b, shell, x0, x1, CANOPY_Y + 0.4, CANOPY_Y + 1.1, z - 0.19, z + 0.19, ACCENT, SMOOTH, {
				Name = "FasciaBand",
			})
		end
	end
	for _, x in { CX0 - 0.15, CX1 + 0.15 } do
		Kit.dbox(b, shell, x - 0.15, x + 0.15, CANOPY_Y - 0.4, CANOPY_Y + 1.8, CZ0 - 0.3, CZ1 + 0.3, WHITE, SMOOTH, {
			Name = "Fascia",
		})
		Kit.dbox(b, shell, x - 0.19, x + 0.19, CANOPY_Y + 0.4, CANOPY_Y + 1.1, CZ0 - 0.3, CZ1 + 0.3, ACCENT, SMOOTH, {
			Name = "FasciaBand",
		})
	end
	OutLooks.canopy(shell, Kit.cf(b, (CX0 + CX1) / 2, CANOPY_Y, (CZ0 + CZ1) / 2), CX1 - CX0, CZ1 - CZ0, 1.8, WHITE)
	L.sign(shell, Kit.cf(b, (CX0 + CX1) / 2, CANOPY_Y + 0.75, CZ0 - 0.5), 13, 1.5, "COUNTY 9 TRAVEL STOP", {
		color = WHITE,
		tube = rgb(255, 214, 120),
		ground = ACCENT,
		t = 0.3,
	})
	-- Lit from beneath: four lamps over the lanes, and lit lenses over each island (no Light).
	for _, x in { -32, -17, 1, 16 } do
		Kit.spot(b, shell, V3(x, CANOPY_Y - 0.06, -15), V3(x, 0, -14.5), 34, 140, 1.6, {
			head = V3(2.4, 1.2, 0.12),
			color = COLD,
			headColor = COLD,
		})
	end
	for _, x in ISLANDS do
		for _, z in { -19, -11 } do
			Kit.dbox(
				b,
				shell,
				x - 1.2,
				x + 1.2,
				CANOPY_Y - 0.1,
				CANOPY_Y,
				z - 0.6,
				z + 0.6,
				COLD,
				M.Neon,
				{ Name = "LightBox" }
			)
		end
	end
end

-- The car wash bay. --------------------------------------------------------------------------------------
local function wash(b: Kit.B, cache: L.Cache)
	local shell, grounds = b.shell, b.grounds
	local mid = (WX0 + WX1) / 2
	Kit.slab(
		b,
		grounds,
		WX0 - IN,
		WX1 + IN,
		WZ0 - 5,
		WZ1 + IN,
		0.35,
		1.2,
		K.Concrete,
		M.Concrete,
		nil,
		{ Name = "WashPad" }
	)
	local side: { Kit.Op } = { { c = (WZ0 + WZ1) / 2, w = 7, kind = "window", bottom = 3.4, top = 8.4 } }
	for _, x in { WX0, WX1 } do
		Kit.wall(b, {
			a = V(x, WZ0),
			b = V(x, WZ1),
			y0 = 0.35,
			h = WASH_H,
			floor = 0,
			ext = true,
			out = if x == WX0 then -1 else 1,
			color = BLOCK,
			mat = M.Concrete,
			inColor = rgb(214, 222, 226),
			ops = side,
		})
	end
	Kit.wall(b, {
		a = V(WX0, WZ1),
		b = V(WX1, WZ1),
		y0 = 0.35,
		h = WASH_H,
		floor = 0,
		ext = true,
		out = 1,
		color = BLOCK,
		mat = M.Concrete,
		inColor = rgb(214, 222, 226),
	})
	local roofY = 0.35 + WASH_H + 0.6
	for _, z in { { WZ0 - IN, (WZ0 + WZ1) / 2 }, { (WZ0 + WZ1) / 2, WZ1 + IN } } do
		Kit.box(b, shell, WX0 - IN, WX1 + IN, roofY - 0.6, roofY, z[1], z[2], INNER, SMOOTH, { Name = "Roof" })
	end
	-- The portal over the way in, with the bay's own sign and a clearance bar on two chains.
	Kit.box(
		b,
		shell,
		WX0 - IN,
		WX1 + IN,
		roofY - 2.4,
		roofY + 0.8,
		WZ0 - IN,
		WZ0 + IN,
		ACCENT,
		SMOOTH,
		{ Name = "Portal" }
	)
	L.sign(shell, Kit.cf(b, mid, roofY - 0.8, WZ0 - IN - 0.2), 9, 1.8, "CAR WASH", {
		color = WHITE,
		tube = rgb(120, 220, 255),
		ground = dark(ACCENT, 0.3),
		t = 0.3,
	})
	L.piece("ClearanceBar", shell, Kit.cf(b, mid, roofY - 3.6, WZ0 - 0.9), function(m, c)
		local bar = rod(m, c, 0.34, 11, "x", C.Yellow, SMOOTH, "ClearanceBar")
		for i = 0, 4 do
			rod(m, at(c, -4.4 + i * 2.2, 0, 0), 0.36, 0.9, "x", DARK, SMOOTH, "BarBand")
		end
		for _, x in { -4.8, 4.8 } do
			rod(m, at(c, x, 0.7, 0), 0.05, 1.3, "y", C.Steel, M.Metal, "Chain")
		end
		return bar
	end)
	-- Inside: the wheel guides, the spray arch, the brushes, the top brush on its gantry.
	L.piece("WashGuides", grounds, Kit.cf(b, mid, 0.35, (WZ0 + WZ1) / 2), function(m, c)
		local len = WZ1 - WZ0 - 4
		local body = rod(m, at(c, -3.7, 0.2, -0.5), 0.3, len, "z", C.Yellow, M.Metal, "Guide")
		rod(m, at(c, 3.7, 0.2, -0.5), 0.3, len, "z", C.Yellow, M.Metal, "Guide")
		trim(m, c, 0, 0.02, 2, 2.2, 0.04, 6, rgb(60, 62, 66), M.DiamondPlate, "Drain")
		for i = -2, 2 do
			trim(m, c, 0, 0.045, 2 + i * 1.1, 2.0, 0.02, 0.2, DARK, SMOOTH, "DrainSlot")
		end
		return body
	end)
	L.piece("SprayArch", grounds, Kit.cf(b, mid, 0.35, WZ0 + 4), function(m, c)
		local body = rod(m, at(c, 0, 10, 0), 0.3, 11.4, "x", C.Steel, M.Metal, "ArchPipe")
		for _, x in { -5.7, 5.7 } do
			rod(m, at(c, x, 5, 0), 0.3, 10, "y", C.Steel, M.Metal, "ArchPipe")
			trim(m, c, x, 0.1, 0, 0.8, 0.2, 0.8, dark(C.Steel, 0.3), M.Metal, "ArchFoot")
			for k = 1, 4 do
				rod(m, at(c, x * 0.97, k * 2, 0.24), 0.12, 0.3, "z", rgb(60, 110, 190), SMOOTH, "Nozzle")
			end
		end
		for k = -3, 3 do
			rod(m, at(c, k * 1.5, 9.8, 0.24), 0.12, 0.3, "z", rgb(60, 110, 190), SMOOTH, "Nozzle")
		end
		return body
	end)
	local blue, red = rgb(52, 96, 170), rgb(190, 60, 56)
	for _, x in { mid - 5.3, mid + 5.3 } do
		L.stamp(cache, "brush", "WashBrush", grounds, Kit.cf(b, x, 0.35, WZ0 + 12), L.washBrush(9, blue, red))
	end
	L.piece("TopBrush", grounds, Kit.cf(b, mid, 0.35, WZ0 + 12), function(m, c)
		local body = solid(m, c, 0, 11.2, 0, 13.0, 0.5, 0.9, dark(C.Steel, 0.2), M.Metal, "Gantry")
		rod(m, at(c, 0, 9.3, 0), 0.3, 9.6, "x", C.Steel, M.Metal, "TopShaft")
		for i = 0, 10 do
			rod(
				m,
				at(c, -4.2 + i * 0.84, 9.3, 0),
				if i % 2 == 0 then 2.3 else 2.0,
				0.8,
				"x",
				if i % 2 == 0 then blue else red,
				M.Fabric,
				"Bristles"
			)
		end
		for _, x in { -4.9, 4.9 } do
			trim(m, c, x, 10.1, 0, 0.3, 1.8, 0.5, dark(C.Steel, 0.2), M.Metal, "Hanger")
		end
		return body
	end)
	-- The signal by the way in: a red lamp lit, a green one dark.
	L.piece("WashSignal", shell, Kit.cf(b, WX1 - IN - 0.2, 7.5, WZ0 + 1.2, math.pi / 2), function(m, c)
		local body = trim(m, c, 0, 0, 0, 0.9, 2.0, 0.4, DARK, SMOOTH, "Signal")
		rod(m, at(c, 0, 0.45, -0.22), 0.6, 0.06, "z", rgb(255, 70, 60), M.Neon, "LightBox")
		rod(m, at(c, 0, -0.45, -0.22), 0.6, 0.06, "z", rgb(40, 80, 50), SMOOTH, "Lamp")
		for _, y in { 0.86, -0.04 } do
			trim(m, c, 0, y, -0.3, 0.8, 0.06, 0.3, DARK, SMOOTH, "Visor")
		end
		return body
	end)
	Kit.wallPack(b, shell, V3(mid, roofY - 3.2, WZ1 - IN - 0.4), V3(0, 0, -1), 30, 1.2, COLD)
end

-- The shop's walls, roof, awning and sign. -------------------------------------------------------------
local function walls(b: Kit.B)
	local shell = b.shell
	Kit.box(b, shell, SX0 - IN, SX1 + IN, -0.8, FLOOR - 0.2, SZ0 - IN, SZ1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	Kit.box(b, shell, SX0 - IN, SX1 + IN, FLOOR - 0.2, FLOOR, SZ0 - IN, SZ1 + IN, K.Lino, SMOOTH, { Name = "Floor" })
	b.model.PrimaryPart = shell:FindFirstChild("Foundation") :: BasePart
	local function pane(c: number): Kit.Op
		return { c = c, w = 6, kind = "store", top = 8.6 }
	end
	local function high(c: number): Kit.Op
		return { c = c, w = 3, kind = "window", bottom = 5.4, top = 8.0 }
	end
	Kit.shell(b, (SX0 + SX1) / 2, (SZ0 + SZ1) / 2, SX1 - SX0, SZ1 - SZ0, FLOOR, H, 0, BLOCK, M.Concrete, INNER, {
		front = {
			pane(-18),
			pane(-11),
			pane(-4),
			{ c = DOOR_X, w = 4.4, kind = "door", style = "glass", doorKind = "Front", label = "Front door" },
			pane(10),
			pane(17),
		},
		back = { high(-18.8), high(-12.3), high(-1.5), high(15) },
		left = { high(16) },
		right = {
			{
				c = BACK_MID,
				w = 3.6,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Back door",
				leaf = rgb(110, 114, 118),
				leafMaterial = M.Metal,
			},
		},
	})
	-- The wall behind the sales floor: the restrooms' doors, the staff door.
	Kit.wall(b, {
		a = V(SX0, PART_Z),
		b = V(SX1, PART_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		inset = IN,
		color = INNER,
		ops = {
			{ c = -18.6, w = 3.4, kind = "door", label = "Restroom", swing = 1, inside = 1 },
			{ c = -12.3, w = 3.4, kind = "door", label = "Restroom", swing = 1, inside = 1 },
			{ c = 20, w = 3.6, kind = "door", label = "Staff door", key = Kit.KEY, swing = 1, inside = 1 },
		},
	})
	-- The back rooms' walls: between the restrooms, the office's two (its door off the stock room).
	for _, x in { REST_X, OFFICE_X0 } do
		Kit.wall(b, { a = V(x, PART_Z + IW), b = V(x, SZ1 - IN), y0 = FLOOR, h = H, floor = 0, color = INNER })
	end
	Kit.wall(b, {
		a = V(OFFICE_X1, PART_Z + IW),
		b = V(OFFICE_X1, SZ1 - IN),
		y0 = FLOOR,
		h = H,
		floor = 0,
		color = INNER,
		ops = { { c = BACK_MID, w = 3.6, kind = "door", label = "Office", key = Kit.KEY, swing = -1, inside = -1 } },
	})
	-- Roof (in slabs) and parapet; the awning over the walk, the violet band and the name.
	local roofY = FLOOR + H + 0.6
	local xs, zs = L.cuts(SX0 - IN, SX1 + IN, 16), L.cuts(SZ0 - IN, SZ1 + IN, 16)
	for i = 1, #xs - 1 do
		for j = 1, #zs - 1 do
			Kit.box(b, shell, xs[i], xs[i + 1], FLOOR + H, roofY, zs[j], zs[j + 1], INNER, SMOOTH, { Name = "Roof" })
		end
		for _, z in { SZ0 - IN + 0.2, SZ1 + IN - 0.2 } do
			Kit.dbox(
				b,
				shell,
				xs[i],
				xs[i + 1],
				roofY,
				roofY + 1.2,
				z - 0.2,
				z + 0.2,
				BLOCK,
				M.Concrete,
				{ Name = "Parapet" }
			)
		end
		Kit.dbox(b, shell, xs[i], xs[i + 1], FLOOR + 9.8, roofY + 1.2, SZ0 - IN - 0.08, SZ0 - IN, ACCENT, SMOOTH, {
			Name = "Band",
		})
		Kit.box(
			b,
			shell,
			xs[i],
			xs[i + 1],
			FLOOR + 9.4,
			FLOOR + 9.8,
			SZ0 - 3.4,
			SZ0 - IN,
			WHITE,
			M.Metal,
			{ Name = "Awning" }
		)
	end
	for _, x in { SX0 - IN + 0.2, SX1 + IN - 0.2 } do
		for j = 1, #zs - 1 do
			Kit.dbox(
				b,
				shell,
				x - 0.2,
				x + 0.2,
				roofY,
				roofY + 1.2,
				zs[j],
				zs[j + 1],
				BLOCK,
				M.Concrete,
				{ Name = "Parapet" }
			)
		end
	end
	OutLooks.awning(shell, Kit.cf(b, (SX0 + SX1) / 2, FLOOR + 9.4, SZ0 - IN), SX1 - SX0 + 0.8, 3.0, 0.4, {
		color = WHITE,
		accent = ACCENT,
		rise = 2.2,
		drop = FLOOR + 8.9,
	})
	L.sign(shell, Kit.cf(b, DOOR_X, roofY + 1.5, SZ0 - IN - 0.4), 22, 2.6, "COUNTY 9 TRAVEL STOP", {
		color = WHITE,
		tube = rgb(255, 214, 120),
		ground = ACCENT,
		t = 0.5,
		font = Enum.Font.GothamBlack,
	})
	OutLooks.condenser(shell, Kit.cf(b, -2, roofY, PART_Z + 3.6), 4.6, 3.2, 2.4)
	OutLooks.condenser(shell, Kit.cf(b, 10, roofY, PART_Z + 3.6), 4.6, 3.2, 2.4)
	OutLooks.roofVent(shell, Kit.cf(b, -18, roofY, 12), 1.0, 1.9)
	OutLooks.roofVent(shell, Kit.cf(b, 18, roofY, PART_Z + 4), 0.7, 1.5)
	OutLooks.meter(shell, Kit.cf(b, SX0 - IN, FLOOR + 4.6, 27, math.pi / 2), 7.2, 4.2)
	for _, x in { DOOR_X - 12, DOOR_X, DOOR_X + 12 } do
		Kit.spot(b, shell, V3(x, FLOOR + 9.3, SZ0 - 2.0), V3(x, 0, SZ0 - 3), 20, 120, 1.0, {
			head = V3(1.0, 1.0, 0.2),
			color = COLD,
			headColor = COLD,
		})
	end
end

-- The sales floor: the gondolas, the coolers, the coffee counter. --------------------------------------
local function sales(b: Kit.B, cache: L.Cache)
	local inner = b.interior
	local loot: { CFrame } = {}
	for _, x in { -12, -4.5, 3 } do
		gondola(b, inner, x, 12, 19, loot)
	end
	-- The drinks coolers along the back: two banks, glass doors, lit shelves.
	for _, x0 in { -8, 4 } do
		local x1, z0, z1 = x0 + 12, PART_Z - 2.05, PART_Z - IW
		local colors: { Color3 } = {}
		for _ = 1, 3 do
			table.insert(colors, Parts.pick(b.rng, GOODS))
		end
		if
			not ShopLooks.cooler(
				inner,
				Kit.cf(b, (x0 + x1) / 2, FLOOR, (z0 + z1) / 2),
				x1 - x0,
				colors,
				WHITE,
				ACCENT,
				COLD
			)
		then
			Kit.box(b, inner, x0, x1, FLOOR, FLOOR + 7.4, z0 + 0.4, z1, WHITE, M.Metal, { Name = "Cooler" })
		end
		for _, x in { x0 + 1.5, x0 + 4.5, x0 + 7.5, x0 + 10.5 } do
			table.insert(loot, Kit.cf(b, x, FLOOR + 3.8, (z0 + z1) / 2 + 0.1, b.rng:NextNumber(-0.2, 0.2)))
		end
		Kit.mark(loot, "cooler", 4)
	end
	-- The coffee counter along the left wall: the brewer, frozen drinks, the hot food case.
	local cx = SX0 + IN + 1.0
	if
		not ShopLooks.counter(inner, Kit.cf(b, cx, FLOOR, 15, -math.pi / 2), 12, 2.0, 3.4, {
			color = CAB,
			material = M.Wood,
			top = K.Marble,
			topMaterial = M.Marble,
			wall = true,
		})
	then
		Kit.box(b, inner, SX0 + IN, cx + 1.0, FLOOR, FLOOR + 3.4, 9, 21, CAB, M.Wood, { Name = "CoffeeCounter" })
	end
	ShopLooks.coffee(inner, Kit.cf(b, cx - 0.3, FLOOR + 3.4, 10.4, -math.pi / 2))
	L.piece(
		"SlushMachine",
		inner,
		Kit.cf(b, cx - 0.1, FLOOR + 3.4, 15.4, -math.pi / 2),
		L.slush(rgb(70, 130, 220), rgb(220, 70, 90))
	)
	L.piece("HotCase", inner, Kit.cf(b, cx - 0.1, FLOOR + 3.4, 19.2, -math.pi / 2), L.hotCase(3))
	table.insert(loot, Kit.cf(b, cx + 0.3, FLOOR + 3.4, 13.1, -math.pi / 2))
	Kit.mark(loot, "coffee")
	-- A bin by the counter's end, a mat inside the door.
	Parts.store("TrashCan", inner, Kit.cf(b, DOOR_X - 3.8, FLOOR, SZ0 + 1.3), 2.4)
	if not RoomLooks.mat(inner, Kit.cf(b, DOOR_X, FLOOR, SZ0 + 1.9), 3.8, 2.6, rgb(44, 46, 50)) then
		Kit.dbox(
			b,
			inner,
			DOOR_X - 1.9,
			DOOR_X + 1.9,
			FLOOR,
			FLOOR + 0.04,
			SZ0 + IN,
			SZ0 + 3,
			rgb(44, 46, 50),
			M.Fabric
		)
	end
	L.stamp(
		cache,
		"news1",
		"NewsBox",
		inner,
		Kit.cf(b, DOOR_X + 4.4, FLOOR, SZ0 + 1.3, math.pi),
		L.newsBox(rgb(52, 84, 150))
	)
	Kit.room(b, "shop aisles", 0, loot)
	for _, x in { -14, -2, 10 } do
		Kit.ceiling(b, inner, x, FLOOR + H, 15.5, 24, { panel = V3(4, 0.15, 1.2), color = K.Cold, brightness = 1.1 })
	end
	-- (lit lenses between the fittings: no Light in them)
	for _, x in { -8, 4 } do
		Kit.dbox(b, inner, x - 2, x + 2, FLOOR + H - 0.1, FLOOR + H, 14.9, 16.1, K.Cold, M.Neon, { Name = "Light" })
	end
end

-- The counter: two registers, the gift cards, the rack behind; the clerks' posts. ----------------------
local function counter(b: Kit.B): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local look = { color = CAB, material = M.Wood, top = K.Marble, topMaterial = M.Marble, inlay = C.Steel }
	local x = 17.5
	if not ShopLooks.counter(inner, Kit.cf(b, x, FLOOR, 14.5, math.pi / 2), 9, 1.8, 3.6, look) then
		Kit.box(b, inner, x - 0.9, x + 0.9, FLOOR, FLOOR + 3.6, 10, 19, CAB, M.Wood, { Name = "Counter" })
	end
	for _, z in { 12, 17 } do
		local tillCf = Kit.cf(b, x + 0.1, FLOOR + 3.6, z, -math.pi / 2)
		if Kit.real then
			table.insert(loot, tillCf)
			Kit.mark(loot, "register")
		else
			Kit.store("CashRegister", inner, tillCf, V3(1.8, 1.4, 1.6))
		end
	end
	table.insert(loot, Kit.cf(b, x, FLOOR + 3.6, 10.7, -math.pi / 2))
	table.insert(loot, Kit.cf(b, x, FLOOR + 3.6, 18.3, -math.pi / 2))
	ShopLooks.cardStand(inner, Kit.cf(b, x, FLOOR + 3.6, 14.5), GOODS)
	-- (a strip of sweets along the counter's front, at a child's height: a rack of its own)
	L.piece("ImpulseRack", inner, Kit.cf(b, x - 1.1, FLOOR, 14.5, math.pi / 2), function(m, c)
		local body = solid(m, c, 0, 0.9, 0, 5, 1.6, 0.36, C.Steel, M.Metal, "ImpulseRack")
		local r = Parts.own(c)
		for i, y in { 0.5, 1.2 } do
			trim(m, c, 0, y, -0.3, 5, 0.04, 0.4, C.Steel, M.Metal, "Shelf")
			ShopLooks.goods(m, at(c, 0, y + 0.02, -0.3), 4.6, if i == 1 then "boxes" else "bags", GOODS[i + 1], r)
		end
		return body
	end)
	do
		local x0, x1, z0, z1 = 22.2, SX1 - IN, 10, 19
		local colors: { Color3 } = { Parts.pick(b.rng, GOODS), Parts.pick(b.rng, GOODS) }
		local rackCf = Kit.cf(b, (x0 + x1) / 2, FLOOR, (z0 + z1) / 2, math.pi / 2)
		if not ShopLooks.backRack(inner, rackCf, z1 - z0, x1 - x0, colors, CAB, DARK) then
			Kit.box(b, inner, x0, x1, FLOOR, FLOOR + 3.0, z0, z1, CAB, M.Wood, { Name = "BackCabinet" })
		end
		local mid = (x0 + x1) / 2 + 0.1
		table.insert(loot, Kit.cf(b, mid, FLOOR + 3.0, (z0 + z1) / 2, math.pi / 2))
		for _, z in { z0 + 1.5, z1 - 1.5 } do
			table.insert(loot, Kit.cf(b, mid, FLOOR + 4.4, z, math.pi / 2))
		end
		Kit.mark(loot, "behind", 3)
	end
	local posts = { Kit.facing(b, 20.3, FLOOR, 12, 14, 12), Kit.facing(b, 20.3, FLOOR, 17, 14, 17) }
	Kit.room(b, "shop counter", 0, loot, posts)
	Kit.ceiling(
		b,
		inner,
		19,
		FLOOR + H,
		14.5,
		20,
		{ panel = V3(4, 0.15, 1.2), color = K.Cold, brightness = 1.1, yaw = math.pi / 2 }
	)
	return posts
end

-- The back rooms: two restrooms, the office, the stock room. -------------------------------------------
local function back(b: Kit.B)
	local inner = b.interior
	local backIn = SZ1 - IN
	-- The restrooms: a toilet, a basin and its mirror, a hand dryer.
	for i, r in { { SX0 + IN, REST_X - IW }, { REST_X + IW, OFFICE_X0 - IW } } do
		local x0, x1 = r[1], r[2]
		Kit.piece(b, inner, "toilet", x0 + 1.5, FLOOR, backIn - 1.35, 0)
		Kit.piece(b, inner, "vanity", x1 - 0.95, FLOOR, backIn - 2.2, math.pi / 2)
		L.piece("HandDryer", inner, Kit.cf(b, x1 - 0.2, FLOOR + 4.2, PART_Z + 2.4, math.pi / 2), function(m, c)
			local body = trim(m, c, 0, 0, 0, 0.9, 1.0, 0.4, WHITE, SMOOTH, "HandDryer")
			rod(m, at(c, 0, -0.5, -0.1), 0.3, 0.2, "y", C.Steel, M.Metal, "DryerNozzle")
			rod(m, at(c, 0, 0.1, -0.22), 0.3, 0.05, "z", C.Steel, M.Metal, "DryerButton")
			return body
		end)
		Kit.dbox(b, inner, x0, x1, FLOOR, FLOOR + 0.03, PART_Z + IW, backIn, rgb(150, 160, 164), M.Slate)
		Kit.ceiling(b, inner, (x0 + x1) / 2, FLOOR + H, BACK_MID, 14, {
			panel = V3(1.6, 0.15, 1.6),
			color = K.Cold,
			brightness = 0.8,
		})
		Kit.inside(b, x0, x1, FLOOR, FLOOR + H, PART_Z + IW, backIn, 0)
		Kit.room(b, "restroom " .. i, 0, {})
	end
	-- The office: the desk, the CCTV desk, the safe, a cabinet.
	local office: { CFrame } = {}
	local deskZ = backIn - 1.9
	local desk = Kit.store("OfficeDesk", inner, Kit.cf(b, -3.4, FLOOR, deskZ), V3(4.6, 3, 3.8))
	if desk then
		local top = Kit.topOf(desk) - b.frame.Position.Y
		table.insert(office, Kit.cf(b, -4.5, top, deskZ + 0.9))
		table.insert(office, Kit.cf(b, -2.3, top, deskZ + 0.9))
		Kit.mark(office, "desk", 2)
	else
		Kit.add(office, Kit.piece(b, inner, "desk", -3.4, FLOOR, deskZ, 0).loot)
	end
	if not ShopLooks.cctv(inner, Kit.cf(b, 2.6, FLOOR, backIn - 1.1), 4.4, { -1.1, 1.1 }, C.DarkWood) then
		Kit.box(b, inner, 0.4, 4.8, FLOOR, FLOOR + 3, backIn - 2.2, backIn, C.DarkWood, M.Wood, { Name = "CctvDesk" })
	end
	if Kit.real then
		Kit.safe(b, inner, OFFICE_X0 + IW + 1.15, FLOOR, PART_Z + IW + 1.5, -math.pi / 2, 0.75)
	end
	LandmarkLooks.cabinet(inner, Kit.cf(b, 0.5, FLOOR, PART_Z + IW + 0.9, math.pi), 5, 1.6, 3.2, CAB, { top = C.Steel })
	Kit.ceiling(b, inner, -1.5, FLOOR + H, BACK_MID, 16, { panel = V3(4, 0.15, 0.8), color = K.Cold, brightness = 0.9 })
	Kit.inside(b, OFFICE_X0 + IW, OFFICE_X1 - IW, FLOOR, FLOOR + H, PART_Z + IW, backIn, 0)
	Kit.room(b, "back room office", 0, office)
	-- The stock room: racks, cartons, the mop sink.
	local stock: { CFrame } = {}
	for _, x in { 10.4, 17.2 } do
		Kit.add(stock, Kit.piece(b, inner, "shelfrack", x, FLOOR, backIn - 1.0, 0, { w = 6 }).loot)
	end
	Kit.add(stock, Kit.piece(b, inner, "boxes", 8.2, FLOOR, PART_Z + IW + 1.4, math.pi).loot)
	if Furniture.detailed then
		Kit.piece(b, inner, "mopsink", 22.2, FLOOR, backIn - 0.7, 0)
	end
	Parts.store("FireExtinguisher", inner, Kit.cf(b, SX1 - IN - 0.5, FLOOR, PART_Z + IW + 0.5, math.pi / 2), 2.0)
	Kit.ceiling(b, inner, 15, FLOOR + H, BACK_MID, 18, { panel = V3(4, 0.15, 0.8), color = K.Cold, brightness = 0.9 })
	Kit.inside(b, OFFICE_X1 + IW, SX1 - IN, FLOOR, FLOOR + H, PART_Z + IW, backIn, 0)
	Kit.room(b, "back room", 0, stock)
end

function TruckStop.build(parent: Instance, plot: Kit.Plot): { [string]: any }?
	if not TruckStop.ON then
		return nil
	end
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "TruckStop",
		name = "the truck stop",
		kind = TruckStop.KIND,
		tier = 0.4,
		floors = 1,
		seed = 5519,
		trim = WHITE,
	})
	local house = b.house
	b.frame = plot.cf * CFrame.new(-W / 2 - LEFT, 0, D / 2 - BACK)
	local FE = BACK - D -- the plot's front edge (local)
	local XL, XR = LEFT, LEFT + W
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)
	local cache: L.Cache = {}

	lot(b, XL, XR, FE, roadEdge, cache)
	forecourt(b)
	wash(b, cache)
	walls(b)
	sales(b, cache)
	house.posts = counter(b)
	back(b)

	-- The sales floor's inside box, the cameras; corners (the clerks' places to cower), the
	-- front (cops), the leash (the plot).
	Kit.inside(b, SX0 + IN, SX1 - IN, FLOOR, FLOOR + H, SZ0 + IN, PART_Z - IW, 0)
	Kit.camera(b, V3(SX1 - IN - 1.2, FLOOR + 9.4, SZ0 + 1.2), V3(4, FLOOR, 15), V3(-1, 0, 0))
	Kit.camera(b, V3(-12, FLOOR + 9.0, SZ0 - IN - 1.0), V3(-10, 0, -14), V3(0, 0, -1))
	Kit.wallPack(b, b.shell, V3(SX0 - IN - 0.4, FLOOR + 8, 14), V3(-1, 0, 0), 28, 1.2)
	Kit.wallPack(b, b.shell, V3(SX1 + IN + 0.4, FLOOR + 8.4, BACK_MID), V3(1, 0, 0), 22, 1.1)
	for _, p in { { 22.4, 21.5 }, { 21, 8.9 }, { 22.5, 30.4 }, { 7.2, 30.6 } } do
		Kit.corner(b, p[1], FLOOR, p[2])
	end
	house.front = Kit.facing(b, DOOR_X, 0.5, SZ0 - 2.4, DOOR_X, SZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	-- (places to stand and look, for a test or a picture: `night career truckstop "go <name>"`)
	L.panels(b.shell, { "Wall" }, 16)
	house.views = {
		front = Kit.facing(b, -8, 4, FE - 16, -4, SZ0),
		pumps = Kit.facing(b, -42, 3, -32, -8, -15),
		pump = Kit.facing(b, -17, 0.4, -15, -8, -15),
		canopy = Kit.facing(b, -17, 0.4, -2, -17, -15),
		door = Kit.facing(b, DOOR_X, FLOOR + 0.4, SZ0 - 6, DOOR_X, SZ0),
		inside = Kit.facing(b, DOOR_X, FLOOR, SZ0 + 2.2, -8, 16),
		counter = Kit.facing(b, 13.5, FLOOR, 14.5, 20, 14.5),
		coffee = Kit.facing(b, -16, FLOOR, 15, -22, 15),
		coolers = Kit.facing(b, 3.2, FLOOR, 20.4, 3.2, PART_Z),
		restroom = Kit.facing(b, -18.6, FLOOR, PART_Z + 2, -18.6, SZ1),
		stock = Kit.facing(b, 20, FLOOR, PART_Z + 2.2, 10, 30),
		office = Kit.facing(b, 4, FLOOR, BACK_MID - 1, -8, BACK_MID),
		wash = Kit.facing(b, (WX0 + WX1) / 2, 0.6, WZ0 - 12, (WX0 + WX1) / 2, WZ1),
		sign = Kit.facing(b, XR - 26, 3, FE - 14, XR - 8, FE + 3.5),
		side = Kit.facing(b, XL - 6, 3, FE - 4, SX0, 10),
		back = Kit.facing(b, SX1 + 3.4, 0.9, BACK_MID - 6, SX1 + 3.4, BACK_MID),
	}
	return Kit.finish(b)
end

return TruckStop
