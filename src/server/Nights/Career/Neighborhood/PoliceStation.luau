-- ModuleScript → Server.Nights.Career.Neighborhood.PoliceStation
-- The police station (kind "Police", tier 3): a one-storey brick and concrete block, 60 × 48,
-- with a five-bay parking lot beside it.
--   • In front: the lobby behind a glass front (one floor-to-ceiling storefront pane, 12 wide:
--     CareerWindow + CarSmash, a car fits through; the glass door at its east end, no pier
--     between: ram a car in or blow it out), the front
--     desk, benches; the offices (four desks) and the chief's office. A corridor across the
--     middle (a locked staff door from the lobby; a locked back door out to the lot). Behind: the
--     locker room, the cell block (three barred cells) and the evidence room
--     (Key_CareerEvidence; racks and a table of seized goods).
--   • Outside: a front plaza with a flagpole and bollards (none before the lobby: a paved apron
--     and a shallow ramp run from the road straight up to its glass), an entrance canopy hung
--     from the wall under a blue-white lamp, lot light poles, wall packs; 5 bays nose-out toward
--     the street (out.PoliceStation).
--   • 4 cameras, 4 officer posts (front desk, offices, corridor, chief's office), no guards.
-- Plot frame (LandmarkKit): local -Z faces the street. Layout is for the minimum plot, 120 × 90:
-- the building on the left (x -56..4), the lot on the right (x 8..58).

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)

local PoliceStation = {}

local M = Parts.M
local C = Parts.C
local K = Kit.C

local FLOOR = 1.0
local H = 12
local BX0, BX1, BZ0, BZ1 = -56, 4, -18, 30 -- outside walls' centre lines
local FRONT_Z, BACK_Z = 4, 11 -- the corridor runs between these walls
local IN = 0.4
local IW = 0.25
local LX0 = 8 -- the lot's west edge
local LOBBY_X0, LOBBY_X1 = -34, -16 -- the lobby's side walls (its glass front between them)
local BAY_W = 9.6
local BAYS = 5

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- The station's record, plus its lot: { bays = { CFrame }, exit = CFrame }.
function PoliceStation.build(parent: Instance, plot: Kit.Plot): ({ [string]: any }, { [string]: any })
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "Police",
		name = "the police station",
		kind = "Police",
		tier = 3,
		floors = 1,
		seed = 7607,
		trim = Color3.fromRGB(176, 172, 164),
	})
	local house = b.house
	local rng = b.rng
	local shell, inner, grounds = b.shell, b.interior, b.grounds
	local FE, BE = -D / 2, D / 2
	local LX1 = W / 2 - 2
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)
	local brick, plaster = Color3.fromRGB(140, 96, 80), Color3.fromRGB(224, 224, 218)

	-- Ground: paint, the plaza and the lot. ------------------------------------------------------------
	Kit.paint(b, BX0 - 2, FE + 1, BX1 + 2, BZ1 + 3, M.Concrete)
	Kit.paint(b, LX0, FE + 1, LX1, BE - 1, M.Asphalt)
	Kit.slab(b, grounds, BX0 - IN, BX1 + IN, FE, BZ0 - IN, 0.3, 1.2, K.Concrete, M.Concrete, nil, { Name = "Plaza" })
	-- A shallow ramp up to the lobby's glass (the plaza to the floor over 4 studs): no step for a
	-- car to stop on.
	Parts.wedge(
		grounds,
		Vector3.new(LOBBY_X1 - LOBBY_X0 - 0.5, FLOOR - 0.3, 4),
		b.frame * CFrame.new((LOBBY_X0 + LOBBY_X1) / 2, 0.3 + (FLOOR - 0.3) / 2, BZ0 - IN - 2),
		K.Concrete,
		M.Concrete,
		{ Name = "Ramp" }
	)
	Kit.slab(b, grounds, LX0, LX1, FE, BE - 3, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Lot" })
	Kit.slab(b, grounds, BX1 + IN, LX0, BZ0 - IN, BZ1 + 3, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	if roadEdge < FE - 0.5 then
		Kit.slab(b, grounds, LX0 + 4, LX1 - 4, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Apron" })
		-- (the lobby's approach: as wide as its glass, paved to the road)
		Kit.slab(b, grounds, LOBBY_X0, LOBBY_X1, roadEdge, FE, 0.3, 1.2, K.Concrete, M.Concrete, nil, {
			Name = "Walk",
		})
	end
	-- The bays: along the back of the lot, nose out toward the street.
	local bays: { CFrame } = {}
	local bayZ0, bayZ1 = BE - 3 - 18, BE - 3
	for i = 0, BAYS do
		local x = LX0 + 1 + i * BAY_W
		Kit.stripe(b, grounds, x - 0.15, x + 0.15, bayZ0, bayZ1, 0.2)
	end
	for i = 1, BAYS do
		local x = LX0 + 1 + (i - 0.5) * BAY_W
		table.insert(bays, Kit.facing(b, x, 0.2, (bayZ0 + bayZ1) / 2 + 1, x, FE))
	end
	Kit.stripe(b, grounds, LX0 + 1, LX0 + 1 + BAYS * BAY_W, bayZ0 - 0.3, bayZ0, 0.2)
	-- The exit: the town's, else on the road straight out from the lot's mouth.
	local mouthX = (LX0 + LX1) / 2
	local exit = plot.exit
	if not exit then
		local p = Kit.pos(b, mouthX, 0, curbL.Z)
		local along = house.curb.LookVector
		exit = CFrame.lookAt(p, p + Vector3.new(along.X, 0, along.Z))
	end

	-- The building. ------------------------------------------------------------------------------------------
	Kit.box(b, shell, BX0 - IN, BX1 + IN, -0.8, FLOOR - 0.2, BZ0 - IN, BZ1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	b.model.PrimaryPart = b.shell:FindFirstChild("Foundation") :: BasePart
	Kit.box(b, shell, BX0 - IN, BX1 + IN, FLOOR - 0.2, FLOOR, BZ0 - IN, BZ1 + IN, K.Lino, M.Slate, { Name = "Floor" })
	Kit.dbox(
		b,
		inner,
		-33.75,
		-16.25,
		FLOOR,
		FLOOR + 0.04,
		BZ0 + IN,
		FRONT_Z - IW,
		Color3.fromRGB(150, 150, 146),
		M.Marble
	)
	Kit.dbox(b, inner, BX0 + IN, -34.25, FLOOR, FLOOR + 0.04, BZ0 + IN, FRONT_Z - IW, K.Carpet, M.Fabric)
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
		Color3.fromRGB(230, 230, 226),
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
		Kit.dbox(b, shell, r[1], r[2], roofY, roofY + 1.8, r[3], r[4], K.Concrete, M.Concrete)
		-- A thin blue band round the building (the only colour on it), broken by the lobby's glass.
		local spans = if r[3] == BZ0 - IN
			then { { r[1], LOBBY_X0 + IW }, { LOBBY_X1 - IW, r[2] } }
			else { { r[1], r[2] } }
		for _, s in spans do
			Kit.dbox(
				b,
				shell,
				s[1] - 0.05,
				s[2] + 0.05,
				FLOOR + 9.2,
				FLOOR + 9.8,
				r[3] - 0.05,
				r[4] + 0.05,
				K.PoliceBlue,
				M.SmoothPlastic
			)
		end
	end

	local function win(c: number, w: number?, bottom: number?, top: number?): Kit.Op
		return { c = c, w = w or 5, kind = "window", bottom = bottom or 2.6, top = top or 8 }
	end
	Kit.shell(b, (BX0 + BX1) / 2, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, FLOOR, H, 0, brick, M.Brick, plaster, {
		-- (ops sit at local along-wall coordinates: x on the front and back, z on the sides)
		front = {
			win(-50),
			win(-40),
			-- The lobby's glass front: one big storefront pane, floor to near the ceiling and wide
			-- enough for a car (~8 with its mirrors), the door hard against it (no pier to jam on).
			{ c = -27.375, w = 12.15, kind = "store", bottom = 0.05, top = 11.2 },
			{ c = -19, w = 4.6, kind = "door", style = "glass", doorKind = "Front", label = "Front door" },
			win(-10, 4),
			win(-1, 4),
		},
		back = {},
		left = { win(-12), win(-2), win(27, 3, 5.6, 8.4) },
		right = {
			win(-8, 4),
			{
				c = 7.5,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Back door",
				leaf = Color3.fromRGB(110, 114, 118),
				leafMaterial = M.Metal,
			},
		},
	})

	-- Dark frames up the glass front's edges and piers, and along its head.
	for _, x in { LOBBY_X0 + 0.4, -21.3, LOBBY_X1 - 0.4 } do
		Kit.dbox(b, shell, x - 0.12, x + 0.12, FLOOR, FLOOR + 11.5, BZ0 - IN - 0.1, BZ0 + IN, K.DarkAlu, M.Metal)
	end
	Kit.dbox(
		b,
		shell,
		LOBBY_X0 + 0.28,
		LOBBY_X1 - 0.28,
		FLOOR + 11.2,
		FLOOR + 11.5,
		BZ0 - IN - 0.1,
		BZ0 + IN,
		K.DarkAlu,
		M.Metal
	)

	-- Inside walls. ------------------------------------------------------------------------------------------
	Kit.wall(b, {
		a = V(BX0, FRONT_Z),
		b = V(BX1, FRONT_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		inset = IN,
		color = plaster,
		ops = {
			{ c = -45, w = 5, kind = "arch" },
			{ c = -25, w = 4.2, kind = "door", label = "Staff door", key = Kit.KEY, swing = 1 },
			{ c = -6, w = 4.2, kind = "door", label = "Office", swing = -1 },
		},
	})
	for _, x in { -34, -16 } do
		Kit.wall(b, { a = V(x, BZ0 + IN), b = V(x, FRONT_Z - IW), y0 = FLOOR, h = H, floor = 0, color = plaster })
	end
	Kit.wall(b, {
		a = V(BX0, BACK_Z),
		b = V(BX1, BACK_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		inset = IN,
		color = plaster,
		ops = {
			{ c = -48, w = 4, kind = "arch" },
			{ c = -27, w = 4.2, kind = "door", label = "Cell block", swing = 1 },
			{
				c = -5,
				w = 4.2,
				kind = "door",
				doorKind = "Evidence",
				key = Kit.KEY_EVIDENCE,
				label = "Evidence room",
				swing = 1,
				leaf = Color3.fromRGB(96, 100, 106),
				leafMaterial = M.Metal,
			},
		},
	})
	for _, x in { -40, -14 } do
		Kit.wall(b, { a = V(x, BACK_Z + IW), b = V(x, BZ1 - IN), y0 = FLOOR, h = H, floor = 0, color = plaster })
	end

	-- The cell block: three cells behind bars off a walkway. ---------------------------------------------------
	local cellZ = 17
	local cx0, cx1 = -40 + IW, -14 - IW
	local cw = (cx1 - cx0) / 3
	for i = 1, 2 do
		local x = cx0 + cw * i
		Kit.wall(
			b,
			{ a = V(x, cellZ), b = V(x, BZ1 - IN), y0 = FLOOR, h = H, floor = 0, color = Color3.fromRGB(200, 200, 194) }
		)
	end
	local doors: { Kit.Op } = {}
	for i = 1, 3 do
		table.insert(doors, {
			c = cx0 + cw * (i - 0.5),
			w = 3.6,
			kind = "door",
			style = "bars",
			label = "Cell door",
			swing = -1,
		})
	end
	-- (an invisible wall holds the bars' line; the bars themselves are decoration)
	Kit.wall(b, {
		a = V(cx0, cellZ),
		b = V(cx1, cellZ),
		y0 = FLOOR,
		h = H,
		floor = 0,
		t = 0.3,
		color = K.Iron,
		ops = doors,
		props = { Transparency = 1, CastShadow = false },
	})
	for i = 1, 3 do
		local c = cx0 + cw * (i - 0.5)
		local x0, x1 = cx0 + cw * (i - 1), cx0 + cw * i
		local n = math.floor((x1 - x0) / 0.6)
		for k = 0, n do
			local x = x0 + 0.15 + (x1 - x0 - 0.3) * k / n
			local y0 = if math.abs(x - c) < 1.9 then FLOOR + 7.6 else FLOOR
			Kit.dbox(b, inner, x - 0.08, x + 0.08, y0, FLOOR + H, cellZ - 0.08, cellZ + 0.08, K.Iron, M.Metal)
		end
		for _, y in { FLOOR + 7.75, FLOOR + H - 0.3 } do
			Kit.dbox(b, inner, x0, x1, y - 0.15, y + 0.15, cellZ - 0.12, cellZ + 0.12, K.Iron, M.Metal)
		end
		for _, r in { { x0, c - 1.8 }, { c + 1.8, x1 } } do
			Kit.dbox(b, inner, r[1], r[2], FLOOR + 0.05, FLOOR + 0.35, cellZ - 0.12, cellZ + 0.12, K.Iron, M.Metal)
		end
		-- A steel bunk along the back wall and a toilet beside it.
		local bz0, bz1 = BZ1 - IN - 2.8, BZ1 - IN
		Kit.box(b, inner, x0 + 0.6, x0 + 6.4, FLOOR + 1.8, FLOOR + 2.1, bz0, bz1, C.Steel, M.Metal, { Name = "Bunk" })
		Kit.box(b, inner, x0 + 0.6, x0 + 0.9, FLOOR, FLOOR + 1.8, bz0, bz1, C.Steel, M.Metal, { Name = "Bunk" })
		Kit.box(b, inner, x0 + 6.1, x0 + 6.4, FLOOR, FLOOR + 1.8, bz0, bz1, C.Steel, M.Metal, { Name = "Bunk" })
		Kit.piece(b, inner, "toilet", x1 - 1.1, FLOOR, BZ1 - IN - 1.3, 0)
	end
	Kit.room(b, "cell block", 0)

	-- Rooms. ----------------------------------------------------------------------------------------------------------------
	-- The lobby: the front desk across it, benches by the west wall, a notice board.
	local lobbyLoot: { CFrame } = {}
	Kit.box(
		b,
		inner,
		-33.75,
		-21,
		FLOOR,
		FLOOR + 3.4,
		-7,
		-5,
		Color3.fromRGB(90, 92, 98),
		M.SmoothPlastic,
		{ Name = "FrontDesk" }
	)
	Kit.box(
		b,
		inner,
		-33.8,
		-20.95,
		FLOOR + 3.4,
		FLOOR + 3.6,
		-7.2,
		-4.8,
		K.Marble,
		M.Marble,
		{ Name = "FrontDeskTop" }
	)
	Kit.dbox(b, inner, -33.6, -21.2, FLOOR + 0.4, FLOOR + 3.0, -7.06, -7.0, K.PoliceBlue, M.SmoothPlastic)
	table.insert(lobbyLoot, Kit.cf(b, -24, FLOOR + 3.6, -6, math.pi))
	for _, z in { -15.5, -11.5 } do
		Kit.box(b, inner, -33.75, -32.2, FLOOR, FLOOR + 1.7, z - 1.6, z + 1.6, C.DarkWood, M.Wood, { Name = "Bench" })
	end
	Kit.dbox(b, inner, -16.4, -16.25, FLOOR + 4, FLOOR + 7.5, -14, -8, Color3.fromRGB(150, 120, 90), M.Fabric) -- notice board
	Kit.room(b, "lobby", 0, lobbyLoot)
	-- The offices (four desks, filing cabinets).
	local officeLoot: { CFrame } = {}
	for _, x in { -50, -40 } do
		for _, z in { -12, -3 } do
			local s = Kit.piece(b, inner, "desk", x, FLOOR, z, math.pi)
			Kit.add(officeLoot, s.loot)
		end
	end
	for _, z in { -16.6, 2.6 } do
		Kit.box(
			b,
			inner,
			BX0 + IN,
			BX0 + IN + 2,
			FLOOR,
			FLOOR + 4.4,
			z - 1,
			z + 1,
			Color3.fromRGB(120, 124, 128),
			M.Metal,
			{
				Name = "FilingCabinet",
			}
		)
	end
	Kit.room(b, "offices", 0, officeLoot)
	-- The chief's office: a desk under the east window, bookshelves, a cabinet.
	local chiefLoot: { CFrame } = {}
	Kit.add(chiefLoot, Kit.piece(b, inner, "desk", BX1 - IN - 1.9, FLOOR, -8, math.pi / 2).loot)
	for _, z in { -14, -9 } do
		Kit.add(chiefLoot, Kit.piece(b, inner, "bookshelf", -16 + IW + 0.75, FLOOR, z, -math.pi / 2).loot, 2)
	end
	Kit.room(b, "chief's office", 0, chiefLoot)
	-- The locker room: a bank of lockers, two benches.
	local lockerLoot: { CFrame } = {}
	local lx = BX0 + IN
	local stocked = false
	for i = 0, 7 do
		local cf = Kit.cf(b, lx + 0.9, FLOOR, 13.4 + i * 1.6, -math.pi / 2)
		if not Kit.store("Locker", inner, cf, Vector3.new(1.6, 6.5, 1.8)) then
			break
		end
		stocked = true
	end
	if not stocked then
		Kit.box(
			b,
			inner,
			lx,
			lx + 1.8,
			FLOOR,
			FLOOR + 6.5,
			12.6,
			25.4,
			Color3.fromRGB(96, 110, 124),
			M.Metal,
			{ Name = "Lockers" }
		)
		for i = 0, 8 do
			local z = 12.6 + i * 1.6
			Kit.dbox(b, inner, lx + 1.8, lx + 1.84, FLOOR + 0.2, FLOOR + 6.3, z - 0.04, z + 0.04, C.Black, M.Metal)
		end
	end
	for _, x in { -50.5, -45.5 } do
		Kit.box(b, inner, x - 0.8, x + 0.8, FLOOR, FLOOR + 1.6, 15, 25, C.PaleWood, M.Wood, { Name = "Bench" })
		table.insert(lockerLoot, Kit.cf(b, x, FLOOR + 1.6, 17.5, rng:NextNumber(0, 6.28)))
		table.insert(lockerLoot, Kit.cf(b, x, FLOOR + 1.6, 22.5, rng:NextNumber(0, 6.28)))
	end
	Kit.room(b, "locker room", 0, lockerLoot)
	-- The evidence room: steel racks round the walls, a table of bagged evidence.
	local evidence: { CFrame } = {}
	local ex0, ex1 = -14 + IW, BX1 - IN
	for _, z in { 15, 22 } do
		local s = Kit.piece(b, inner, "shelfrack", ex1 - 1.0, FLOOR, z, math.pi / 2, { w = 6 })
		Kit.add(evidence, s.loot)
		Kit.add(evidence, s.big)
	end
	for _, x in { -10, -3 } do
		local s = Kit.piece(b, inner, "shelfrack", x, FLOOR, BZ1 - IN - 1.0, 0, { w = 6 })
		Kit.add(evidence, s.loot)
		Kit.add(evidence, s.big)
	end
	do
		local s = Kit.piece(b, inner, "shelfrack", ex0 + 1.0, FLOOR, 22, -math.pi / 2, { w = 6 })
		Kit.add(evidence, s.loot)
		Kit.add(evidence, s.big)
	end
	Kit.box(b, inner, -7.5, -2.5, FLOOR + 2.8, FLOOR + 3.0, 16.7, 19.3, C.Steel, M.Metal, { Name = "Table" })
	for _, x in { -7.1, -2.9 } do
		Kit.box(b, inner, x - 0.15, x + 0.15, FLOOR, FLOOR + 2.8, 16.9, 19.1, C.Steel, M.Metal, { Name = "TableLeg" })
	end
	Kit.grid(Kit.cf(b, -5, FLOOR + 3.0, 18), 3.6, 1.6, 2, 2, evidence, rng)
	Kit.room(b, "evidence", 0, evidence)

	-- Lights. -------------------------------------------------------------------------------------------------------------------
	local cold = { panel = Vector3.new(4, 0.15, 1.2), color = K.Cold, brightness = 1.05 }
	for _, p in
		{
			{ -25, -12, 20 },
			{ -25, -1, 16 },
			{ -45, -12, 20 },
			{ -45, -2, 20 },
			{ -40, 7.5, 18 },
			{ -14, 7.5, 18 },
			{ -48, 20, 18 },
			{ -33, 14, 16 },
			{ -21, 14, 16 },
			{ -5, 22, 20 },
		}
	do
		Kit.ceiling(b, inner, p[1], FLOOR + H, p[2], p[3], cold)
	end
	Kit.ceiling(b, inner, -6, FLOOR + H, -8, 18, { color = Color3.fromRGB(255, 220, 182) })

	-- Outside: the canopy and its blue-white lamp, the flagpole, bollards, lot poles, wall packs.
	local cy = FLOOR + 9.6
	Kit.box(
		b,
		shell,
		-31,
		-16.6,
		cy,
		cy + 0.5,
		BZ0 - 4.6,
		BZ0 - IN,
		Color3.fromRGB(70, 72, 76),
		M.Metal,
		{ Name = "Canopy" }
	)
	-- (hung from the wall on two tie rods: no posts in a car's way)
	for _, x in { -30.6, -17.2 } do
		Parts.beam(
			shell,
			Kit.pos(b, x, cy + 0.4, BZ0 - 4.4),
			Kit.pos(b, x, FLOOR + H - 0.6, BZ0 - IN),
			0.16,
			0.16,
			Color3.fromRGB(70, 72, 76),
			M.Metal,
			{ Name = "TieRod", CanCollide = false, CastShadow = false }
		)
	end
	Kit.spot(b, shell, Vector3.new(-25, cy - 0.1, BZ0 - 2.4), Vector3.new(-25, 0, BZ0 - 3), 22, 120, 1.3, {
		head = Vector3.new(1.2, 1.2, 0.2),
		color = K.Cold,
		headColor = K.Cold,
	})
	Kit.bulb(b, shell, -25, FLOOR + 10.8, BZ0 - IN - 0.5, 26, 1.2, {
		size = Vector3.new(1.0, 1.0, 1.0),
		glow = Color3.fromRGB(200, 220, 255),
		color = Color3.fromRGB(190, 210, 255),
		ball = true,
		name = "StationLamp",
	})
	local fpx, fpz = -44, FE + 10
	Parts.post(
		grounds,
		Kit.pos(b, fpx, 0.3, fpz),
		28,
		0.4,
		Color3.fromRGB(200, 200, 196),
		M.Metal,
		{ Name = "Flagpole" }
	)
	Kit.dbox(b, grounds, fpx + 0.25, fpx + 0.35, 22.3, 26.3, fpz, fpz + 6, K.PoliceBlue, M.Fabric)
	Kit.dbox(b, grounds, fpx + 0.24, fpx + 0.36, 24.0, 24.6, fpz, fpz + 6, Color3.fromRGB(226, 226, 220), M.Fabric)
	Kit.spot(b, grounds, Vector3.new(fpx + 1.5, 0.6, fpz - 1.5), Vector3.new(fpx, 26, fpz + 2), 32, 25, 0.9, {
		head = Vector3.new(0.7, 0.5, 0.4),
	})
	for i = 0, 5 do
		local x = BX0 + 4 + i * ((BX1 - BX0 - 8) / 5)
		if x < LOBBY_X0 - 3 or x > LOBBY_X1 + 3 then -- (none in front of the lobby's glass)
			Kit.column(b, grounds, x, 0.3, FE + 2, 3, 0.8, Color3.fromRGB(70, 72, 76), M.Metal)
		end
	end
	-- (poles on the lot's edges, clear of the cars pulling out)
	for _, p in { { LX0 + 0.8, FE + 20, 1 }, { LX1 - 0.8, FE + 20, -1 }, { LX1 - 0.8, bayZ0 + 2, -1 } } do
		Kit.lampPost(b, grounds, p[1], p[2], 16, Vector3.new(p[3], 0, 0), 46, 1.7, { angle = 130, arm = 3.2 })
	end
	Kit.wallPack(b, shell, Vector3.new(BX1 + IN + 0.4, FLOOR + 8.4, BACK_Z - 1.2), Vector3.new(1, 0, 0), 30, 1.3)
	Kit.wallPack(b, shell, Vector3.new(BX0 - IN - 0.4, FLOOR + 8.4, 6), Vector3.new(-1, 0, 0), 30, 1.2)
	Kit.wallPack(b, shell, Vector3.new(-27, FLOOR + 8.4, BZ1 + IN + 0.4), Vector3.new(0, 0, 1), 30, 1.2)

	-- Inside box, cameras, posts, corners. ----------------------------------------------------------------------------------
	Kit.inside(b, BX0 + IN, BX1 - IN, FLOOR, FLOOR + H, BZ0 + IN, BZ1 - IN, 0)
	Kit.camera(b, Vector3.new(-17.4, FLOOR + 10, BZ0 + 1.4), Vector3.new(-30, FLOOR, -4), Vector3.new(-1, 0, 0))
	Kit.camera(b, Vector3.new(BX0 + 1.4, FLOOR + 10, FRONT_Z + 1.2), Vector3.new(0, FLOOR, 7.5), Vector3.new(1, 0, 0))
	Kit.camera(b, Vector3.new(BX1 - 1.4, FLOOR + 10, BACK_Z + 1.4), Vector3.new(-10, FLOOR, 28), Vector3.new(-1, 0, 0))
	Kit.camera(
		b,
		Vector3.new(BX1 + IN + 1.2, FLOOR + 9, 22),
		Vector3.new((LX0 + LX1) / 2, 0, bayZ0 + 9),
		Vector3.new(1, 0, 0)
	)
	house.posts = {
		Kit.facing(b, -27, FLOOR, -1.5, -25, BZ0),
		Kit.facing(b, -45, FLOOR, -7.5, -45, BZ0),
		Kit.facing(b, -12, FLOOR, 7.5, BX0, 7.5),
		Kit.facing(b, -9, FLOOR, -4, BX1, -8),
	}
	for _, p in
		{
			{ -35.4, FRONT_Z - 1.2 },
			{ -17.4, BZ0 + 1.4 },
			{ -14.6, FRONT_Z - 1.4 },
			{ BX0 + 1.4, BZ1 - 1.4 },
			{ -38.6, BACK_Z + 1.3 },
			{ -15.2, BACK_Z + 1.3 },
		}
	do
		Kit.corner(b, p[1], FLOOR, p[2])
	end

	house.front = Kit.facing(b, -19, 0.3, BZ0 - 6, -19, BZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	return Kit.finish(b), { bays = bays, exit = exit }
end

return PoliceStation
