-- ModuleScript → Server.Nights.Career.Neighborhood.PoliceStation
-- The police station (kind "Police", tier 3): a one-storey brick and concrete block, 60 × 52,
-- with a five-bay parking lot beside it.
--   • In front: the lobby, a public hall 36 × 26 under its own higher roof (16 to the ceiling;
--     12 everywhere else). Its glass front: two floor-to-ceiling storefront panes, 11 wide each
--     and edge to edge (CareerWindow + CarSmash, a car fits through), the glass door at their
--     east end, no pier between: ram a car in or blow it out. Across the hall the front desk, a
--     long counter with a gate at its east end (STAFF ONLY over it: the public's floor ends at
--     the desk, STATION_LOBBY_SAFE), the crest on the wall behind it; west of the
--     glass the waiting bay (two rows of seats, a vending machine, a water cooler, the wanted
--     board), out of a car's way in. Either side of the hall: the offices (four desks) and the
--     chief's office. A corridor across the middle (a locked staff door from behind the desk; a
--     locked back door out to the lot). Behind: the locker room, the cell block (three barred
--     cells) and the evidence room (Key_CareerEvidence; racks and a table of seized goods).
--   • Outside: a front plaza with a flagpole and bollards (none before the glass: a paved apron
--     and a shallow ramp run from the road straight up to it), an entrance canopy hung from the
--     wall under a blue-white lamp and the hall's sign, lot light poles, wall packs; 5 bays
--     nose-out toward the street (out.PoliceStation).
--   • 4 cameras, 8 officer posts (two behind the front desk, the waiting bay, the desk's gate,
--     the offices, the corridor, the chief's office, the cell block), no guards.
-- Plot frame (LandmarkKit): local -Z faces the street. Layout is for the minimum plot, 120 × 90:
-- the building on the left (x -56..4), the lot on the right (x 8..58).

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local Furniture = require(script.Parent.Furniture)

local PoliceStation = {}

local M = Parts.M
local C = Parts.C
local K = Kit.C

local FLOOR = 1.0
local H = 12
local HALL_H = 16 -- the lobby's own ceiling: a public hall, its roof above the rest's
local BX0, BX1, BZ0, BZ1 = -56, 4, -22, 30 -- outside walls' centre lines
local FRONT_Z, BACK_Z = 4, 11 -- the corridor runs between these walls
local IN = 0.4
local IW = 0.25
local LX0 = 8 -- the lot's west edge
local LOBBY_X0, LOBBY_X1 = -42, -6 -- the lobby's side walls
local HALL_X = (LOBBY_X0 + LOBBY_X1) / 2 -- its middle: the sign, the crest and the lights hang on it
-- Its glass front, from the east wall's pier westward: the door, then two panes edge to edge.
-- (West of them the front wall is brick: the waiting bay behind it is out of a car's way in.)
local PANE_W, DOOR_W = 11, 4.6
local GLASS_X1 = LOBBY_X1 - 0.7
local GLASS_X0 = GLASS_X1 - DOOR_W - 2 * PANE_W
local BAY_W = 9.6
local BAYS = 5
-- The lobby's the public's (2026-12-14, the owner: "also you should be able to go into the police
-- station without being attacked, only if you pass the lobby door and go deeper in do they attack
-- you, or if you get hostile"). The hall has no door of its own further in but the staff door
-- behind the desk, locked; the line the public keeps to is the front desk's: the counter, and the
-- gate at its east end. So the station's record says where its public floor is (house.lobby: the
-- hall from the glass to the desk's back edge, DESK_BACK, wall to wall, and LOBBY_STEP of the
-- plaza before the glass: the doorstep), Career/Cops and Cameras leave a visitor there be (Cops'
-- `visiting`: at no crime, and the station's alarm not gone up on them), and the gate says where
-- it ends: STAFF ONLY on a blade over it and a line on the floor under it.
-- `false`: no house.lobby, no blade and no line: anyone inside is the officers', as it was.
local STATION_LOBBY_SAFE = true
local DESK_BACK = -3.2 -- the front desk's back edge (its top's), and the gate's line
local LOBBY_STEP = 6 -- studs out from the front wall (a camera minds whoever's within 5 of the building)

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- Lettering on one face of a sign (as the town's street-name blades). `lit`: it reads in the
-- dark (a lit box sign), else it takes the room's light.
local function lettering(sign: BasePart, face: Enum.NormalId, text: string, lit: boolean?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = if lit then 0 else 1
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.SourceSansBold
	label.TextColor3 = Color3.fromRGB(226, 230, 224)
	label.Parent = gui
end

-- A row of waiting-room seats along Z (z0..z1): one moulded bench on a steel frame, its back
-- at x = `back`, facing `dir` (+1 / -1 along X), arm rests between the places.
local function seats(b: Kit.B, parent: Instance, back: number, dir: number, z0: number, z1: number)
	local front = back + dir * 1.6
	Kit.box(b, parent, back + dir * 0.3, front, FLOOR + 1.3, FLOOR + 1.7, z0, z1, K.PoliceBlue, M.SmoothPlastic, {
		Name = "Seat",
	})
	Kit.box(b, parent, back, back + dir * 0.3, FLOOR + 1.3, FLOOR + 3.7, z0, z1, K.PoliceBlue, M.SmoothPlastic, {
		Name = "Seat",
	})
	for _, z in { z0 + 0.5, z1 - 0.5 } do
		Kit.box(
			b,
			parent,
			back + dir * 0.3,
			front - dir * 0.2,
			FLOOR,
			FLOOR + 1.3,
			z - 0.15,
			z + 0.15,
			K.DarkAlu,
			M.Metal,
			{
				Name = "Seat",
			}
		)
	end
	local n = math.floor((z1 - z0) / 1.8 + 0.5)
	for i = 1, n - 1 do
		local z = z0 + (z1 - z0) * i / n
		Kit.dbox(b, parent, back + dir * 0.3, front, FLOOR + 1.7, FLOOR + 2.4, z - 0.08, z + 0.08, K.DarkAlu, M.Metal)
	end
end

-- A potted plant on the floor at local (x, z).
local function plant(b: Kit.B, parent: Instance, x: number, z: number)
	Kit.column(b, parent, x, FLOOR, z, 1.4, 1.5, Color3.fromRGB(70, 72, 76), M.Concrete)
	for _, l in { { 0, 2.3, 0, 2.2 }, { 0.3, 3.6, -0.2, 1.6 } } do
		local r = l[4] / 2
		Kit.dbox(
			b,
			parent,
			x + l[1] - r,
			x + l[1] + r,
			FLOOR + l[2] - r,
			FLOOR + l[2] + r,
			z + l[3] - r,
			z + l[3] + r,
			K.Hedge,
			M.Grass,
			{ Name = "Leaves", Shape = Enum.PartType.Ball }
		)
	end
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
	local gx0, gx1 = GLASS_X0 - 0.3, GLASS_X1 + 0.45 -- the glass front's outside edges, frames and all
	local doorX = GLASS_X1 - DOOR_W / 2

	-- Ground: paint, the plaza and the lot. ------------------------------------------------------------
	Kit.paint(b, BX0 - 2, FE + 1, BX1 + 2, BZ1 + 3, M.Concrete)
	Kit.paint(b, LX0, FE + 1, LX1, BE - 1, M.Asphalt)
	Kit.slab(b, grounds, BX0 - IN, BX1 + IN, FE, BZ0 - IN, 0.3, 1.2, K.Concrete, M.Concrete, nil, { Name = "Plaza" })
	-- A shallow ramp up to the lobby's glass (the plaza to the floor over 4 studs), as wide as
	-- the glass: no step for a car to stop on.
	Parts.wedge(
		grounds,
		Vector3.new(gx1 - gx0, FLOOR - 0.3, 4),
		b.frame * CFrame.new((gx0 + gx1) / 2, 0.3 + (FLOOR - 0.3) / 2, BZ0 - IN - 2),
		K.Concrete,
		M.Concrete,
		{ Name = "Ramp" }
	)
	Kit.slab(b, grounds, LX0, LX1, FE, BE - 3, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Lot" })
	Kit.slab(b, grounds, BX1 + IN, LX0, BZ0 - IN, BZ1 + 3, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	if roadEdge < FE - 0.5 then
		Kit.slab(b, grounds, LX0 + 4, LX1 - 4, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Apron" })
		-- (the lobby's approach: as wide as its glass, paved to the road)
		Kit.slab(b, grounds, gx0, gx1, roadEdge, FE, 0.3, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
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
		LOBBY_X0 + IW,
		LOBBY_X1 - IW,
		FLOOR,
		FLOOR + 0.04,
		BZ0 + IN,
		FRONT_Z - IW,
		Color3.fromRGB(150, 150, 146),
		M.Marble
	)
	Kit.dbox(b, inner, BX0 + IN, LOBBY_X0 - IW, FLOOR, FLOOR + 0.04, BZ0 + IN, FRONT_Z - IW, K.Carpet, M.Fabric)
	-- The roof, and the hall's own: the lobby's four walls go on up through a hole in the roof to
	-- a second slab, HALL_H over the floor (its ceiling), with its own parapet.
	local roofY = FLOOR + H + 0.8
	local hallY = FLOOR + HALL_H
	local hx0, hx1, hz1 = LOBBY_X0 - IN, LOBBY_X1 + IN, FRONT_Z + IN -- (the hall's outside faces)
	local roofWhite = Color3.fromRGB(230, 230, 226)
	Kit.slab(b, shell, BX0 - IN, BX1 + IN, BZ0 - IN, BZ1 + IN, roofY, 0.8, roofWhite, M.SmoothPlastic, {
		{ x0 = hx0, x1 = hx1, z0 = BZ0 - IN, z1 = hz1 },
	}, { Name = "Roof" })
	Kit.shell(
		b,
		HALL_X,
		(BZ0 + FRONT_Z) / 2,
		LOBBY_X1 - LOBBY_X0,
		FRONT_Z - BZ0,
		FLOOR + H,
		HALL_H - H,
		0,
		brick,
		M.Brick,
		plaster,
		{}
	)
	Kit.box(b, shell, hx0, hx1, hallY, hallY + 0.8, BZ0 - IN, hz1, roofWhite, M.SmoothPlastic, { Name = "Roof" })
	for _, r in
		{
			{ hx0, hx1, BZ0 - IN, BZ0 },
			{ hx0, hx1, FRONT_Z, hz1 },
			{ hx0, LOBBY_X0, BZ0, FRONT_Z },
			{ LOBBY_X1, hx1, BZ0, FRONT_Z },
		}
	do
		Kit.dbox(b, shell, r[1], r[2], hallY + 0.8, hallY + 2, r[3], r[4], K.Concrete, M.Concrete)
	end
	for _, r in
		{
			{ BX0 - IN, BX1 + IN, BZ0 - IN, BZ0 },
			{ BX0 - IN, BX1 + IN, BZ1, BZ1 + IN },
			{ BX0 - IN, BX0, BZ0, BZ1 },
			{ BX1, BX1 + IN, BZ0, BZ1 },
		}
	do
		local front = r[3] == BZ0 - IN
		-- The parapet (in front it stops either side of the hall, whose own wall stands there).
		for _, s in if front then { { r[1], hx0 }, { hx1, r[2] } } else { { r[1], r[2] } } do
			Kit.dbox(b, shell, s[1], s[2], roofY, roofY + 1.8, r[3], r[4], K.Concrete, M.Concrete)
		end
		-- A thin blue band round the building (the only colour on it), broken by the lobby's glass.
		for _, s in if front then { { r[1], gx0 }, { gx1, r[2] } } else { { r[1], r[2] } } do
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
			win(-52.5, 4),
			win(-45.5, 4),
			win(-37, 4), -- (the waiting bay's)
			-- The lobby's glass front: two big storefront panes edge to edge (only a deco mullion
			-- between them), floor to near the rooms' ceiling, each wide enough for a car (~8
			-- with its mirrors), and the door hard against them (no pier to jam on).
			{ c = GLASS_X0 + PANE_W / 2, w = PANE_W, kind = "store", bottom = 0.05, top = 11.2 },
			{ c = GLASS_X0 + PANE_W * 1.5, w = PANE_W, kind = "store", bottom = 0.05, top = 11.2 },
			{ c = doorX, w = DOOR_W, kind = "door", style = "glass", doorKind = "Front", label = "Front door" },
			win(-1, 4),
		},
		back = {},
		left = { win(-15), win(-6), win(27, 3, 5.6, 8.4) },
		right = {
			win(-9, 4),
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

	-- Dark frames up the glass front's edges and joints, and along its head (decoration: the
	-- mullions stop nothing).
	for _, x in { GLASS_X0 - 0.15, GLASS_X0 + PANE_W, GLASS_X1 - DOOR_W, GLASS_X1 + 0.3 } do
		Kit.dbox(b, shell, x - 0.12, x + 0.12, FLOOR, FLOOR + 11.5, BZ0 - IN - 0.1, BZ0 + IN, K.DarkAlu, M.Metal)
	end
	Kit.dbox(b, shell, gx0 + 0.03, gx1 - 0.03, FLOOR + 11.2, FLOOR + 11.5, BZ0 - IN - 0.1, BZ0 + IN, K.DarkAlu, M.Metal)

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
			{ c = -49, w = 5, kind = "arch" },
			{ c = -15, w = 4.2, kind = "door", label = "Staff door", key = Kit.KEY, swing = 1, inside = 1 },
			{ c = -1, w = 4.2, kind = "door", label = "Office", swing = -1 },
		},
	})
	for _, x in { LOBBY_X0, LOBBY_X1 } do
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
				inside = 1,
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
		if Furniture.detailed then -- (the same bunk with a mattress, a pillow and a blanket on it)
			Kit.piece(b, inner, "bunk", x0 + 3.5, FLOOR, (bz0 + bz1) / 2, 0)
		else
			Kit.box(
				b,
				inner,
				x0 + 0.6,
				x0 + 6.4,
				FLOOR + 1.8,
				FLOOR + 2.1,
				bz0,
				bz1,
				C.Steel,
				M.Metal,
				{ Name = "Bunk" }
			)
			Kit.box(b, inner, x0 + 0.6, x0 + 0.9, FLOOR, FLOOR + 1.8, bz0, bz1, C.Steel, M.Metal, { Name = "Bunk" })
			Kit.box(b, inner, x0 + 6.1, x0 + 6.4, FLOOR, FLOOR + 1.8, bz0, bz1, C.Steel, M.Metal, { Name = "Bunk" })
		end
		-- (cell = true: Furniture's detailed toilet in steel, no seat or lid; the old build takes no options)
		Kit.piece(b, inner, "toilet", x1 - 1.1, FLOOR, BZ1 - IN - 1.3, 0, { cell = true })
	end
	Kit.room(b, "cell block", 0)

	-- Rooms. ----------------------------------------------------------------------------------------------------------------
	-- The lobby, a public hall. Across it the front desk: a long counter from the west wall with
	-- a gate at its east end (two low leaves standing open: decoration, the way through stays
	-- clear) and the staff door behind it. From the glass to the desk the floor is bare, ~16
	-- studs for a car coming in: only the crest let into the marble and a mat at the door.
	local lobbyLoot: { CFrame } = {}
	do
		local x0, x1 = LOBBY_X0 + IW, LOBBY_X1 - IW -- (the side walls' faces)
		local wz = FRONT_Z - IW -- (the wall behind the desk)
		local deskX = -12 -- the counter's east end: the gate from here to the wall
		local slate, cork = Color3.fromRGB(90, 92, 98), Color3.fromRGB(150, 120, 90)
		local paper = Color3.fromRGB(226, 226, 220)
		Kit.box(b, inner, x0, deskX, FLOOR, FLOOR + 3.4, -5.4, -3.4, slate, M.SmoothPlastic, { Name = "FrontDesk" })
		Kit.box(b, inner, x0, deskX + 0.05, FLOOR + 3.4, FLOOR + 3.6, -5.6, -3.2, K.Marble, M.Marble, {
			Name = "FrontDeskTop",
		})
		Kit.dbox(b, inner, x0 + 0.15, deskX - 0.2, FLOOR + 0.4, FLOOR + 3.0, -5.46, -5.4, K.PoliceBlue, M.SmoothPlastic)
		Kit.dbox(b, inner, deskX - 0.1, deskX + 0.1, FLOOR + 0.3, FLOOR + 3.2, -3.2, -0.4, slate, M.SmoothPlastic)
		Kit.dbox(b, inner, x1 - 0.2, x1, FLOOR + 0.3, FLOOR + 3.2, -5.5, -2.7, slate, M.SmoothPlastic)
		for _, x in { -31, -21 } do -- (a screen at each officer's place)
			Kit.dbox(b, inner, x - 0.9, x + 0.9, FLOOR + 4.0, FLOOR + 5.2, -3.75, -3.65, C.Black, M.SmoothPlastic)
			Kit.dbox(b, inner, x - 0.15, x + 0.15, FLOOR + 3.6, FLOOR + 4.0, -3.8, -3.6, C.Black, M.SmoothPlastic)
		end
		table.insert(lobbyLoot, Kit.cf(b, -26, FLOOR + 3.6, -4.4, math.pi))
		for _, x in { -37.4, -35.2 } do -- (the desk's files, on the wall behind its far end)
			if Furniture.detailed then -- (drawers and pulls on it)
				Kit.piece(b, inner, "filing", x + 1, FLOOR, wz - 1, 0, { w = 2, d = 2, h = 4.4 })
			else
				Kit.box(b, inner, x, x + 2, FLOOR, FLOOR + 4.4, wz - 2, wz, Color3.fromRGB(120, 124, 128), M.Metal, {
					Name = "FilingCabinet",
				})
			end
		end
		-- The crest on the wall behind the desk (a brass disc, a blue one, an eight-point star),
		-- "POLICE" under it; the same crest flat in the floor, in the middle of the public side.
		for _, d in { { 5, 0.06, C.Yellow }, { 4.3, 0.14, K.PoliceBlue } } do
			Parts.deco(
				inner,
				Vector3.new(0.12, d[1], d[1]),
				Kit.cf(b, HALL_X, FLOOR + 9.2, wz - d[2], math.pi / 2),
				d[3],
				M.Metal,
				{ Name = "Crest", Shape = Enum.PartType.Cylinder }
			)
		end
		local flat = { Name = "Crest", CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
		Parts.disc(inner, Kit.pos(b, HALL_X, FLOOR + 0.05, -13.6), 10, 0.04, K.PoliceBlue, M.Marble, flat)
		Parts.disc(inner, Kit.pos(b, HALL_X, FLOOR + 0.07, -13.6), 8.8, 0.04, K.Marble, M.Marble, flat)
		for _, a in { 0, math.pi / 4 } do
			Parts.deco(
				inner,
				Vector3.new(2.3, 2.3, 0.1),
				Kit.cf(b, HALL_X, FLOOR + 9.2, wz - 0.25) * CFrame.Angles(0, 0, a),
				C.Yellow,
				M.Metal,
				{ Name = "Crest" }
			)
			Parts.deco(
				inner,
				Vector3.new(3.4, 0.04, 3.4),
				Kit.cf(b, HALL_X, FLOOR + 0.11, -13.6, a),
				K.PoliceBlue,
				M.Marble,
				{ Name = "Crest" }
			)
		end
		lettering(
			Kit.dbox(
				b,
				inner,
				HALL_X - 4,
				HALL_X + 4,
				FLOOR + 4.9,
				FLOOR + 6.3,
				wz - 0.08,
				wz,
				K.PoliceBlue,
				M.SmoothPlastic
			),
			Enum.NormalId.Front,
			"POLICE"
		)
		Kit.dbox(
			b,
			inner,
			doorX - 2.7,
			doorX + 2.6,
			FLOOR + 0.04,
			FLOOR + 0.1,
			BZ0 + IN + 0.1,
			BZ0 + 5,
			C.Black,
			M.Fabric,
			{
				Name = "Mat",
			}
		)
		-- The waiting bay, west of the glass: two rows of seats face to face (the east one's
		-- back to the hall), the wanted board over the wall row, a vending machine and a water
		-- cooler in the corner by the street.
		seats(b, inner, x0, 1, -16.4, -7.6)
		seats(b, inner, GLASS_X0 - 0.7, -1, -16.4, -7.6)
		Kit.dbox(b, inner, x0, x0 + 0.15, FLOOR + 4.4, FLOOR + 8.4, -15.5, -8.5, cork, M.Fabric)
		lettering(
			Kit.dbox(b, inner, x0 + 0.15, x0 + 0.2, FLOOR + 7.4, FLOOR + 8.2, -14, -10, K.PoliceBlue, M.SmoothPlastic),
			Enum.NormalId.Right,
			"WANTED"
		)
		for i = 0, 3 do
			local z = -14.6 + i * 1.75
			Kit.dbox(
				b,
				inner,
				x0 + 0.15,
				x0 + 0.19,
				FLOOR + 4.9,
				FLOOR + 7.0,
				z - 0.65,
				z + 0.65,
				paper,
				M.SmoothPlastic
			)
		end
		Kit.box(b, inner, x0, x0 + 2.4, FLOOR, FLOOR + 6.4, BZ0 + IN, BZ0 + IN + 3, slate, M.Metal, {
			Name = "VendingMachine",
		})
		Kit.dbox(b, inner, x0 + 2.4, x0 + 2.46, FLOOR + 2.2, FLOOR + 5.9, BZ0 + IN + 0.3, BZ0 + IN + 2, K.Cold, M.Neon)
		Kit.dbox(
			b,
			inner,
			x0 + 2.4,
			x0 + 2.46,
			FLOOR + 0.5,
			FLOOR + 1.5,
			BZ0 + IN + 0.3,
			BZ0 + IN + 2.7,
			C.Black,
			M.Metal
		)
		Kit.box(
			b,
			inner,
			x0,
			x0 + 1.3,
			FLOOR,
			FLOOR + 3.4,
			BZ0 + IN + 3.5,
			BZ0 + IN + 4.8,
			C.Appliance,
			M.SmoothPlastic,
			{
				Name = "WaterCooler",
			}
		)
		local bottle = Kit.column(b, inner, x0 + 0.65, FLOOR + 3.4, BZ0 + IN + 4.15, 1.5, 1, K.Water, M.Glass)
		bottle.Transparency = 0.4
		-- The notice board by the door (east wall), its sheets pinned up and down.
		Kit.dbox(b, inner, x1 - 0.15, x1, FLOOR + 4, FLOOR + 7.5, -15.5, -9.5, cork, M.Fabric)
		for i = 0, 3 do
			local z, y = -14.6 + i * 1.4, FLOOR + 4.5 + (i % 2) * 0.6
			Kit.dbox(b, inner, x1 - 0.19, x1 - 0.15, y, y + 1.7, z - 0.5, z + 0.5, paper, M.SmoothPlastic)
		end
		-- Plants: the bay's corner by the glass, the desk's west end, past the notice board.
		plant(b, inner, GLASS_X0 - 1, BZ0 + IN + 1)
		plant(b, inner, x0 + 1, -6.6)
		plant(b, inner, x1 - 1, -8.2)
		if STATION_LOBBY_SAFE then
			-- The gate's line: a blade out from the east wall over it, lettered on the hall's side,
			-- and a yellow line across the floor from the counter's end to the wall.
			lettering(
				Kit.dbox(
					b,
					inner,
					x1 - 4.6,
					x1,
					FLOOR + 7.1,
					FLOOR + 8.2,
					DESK_BACK - 0.1,
					DESK_BACK,
					K.PoliceBlue,
					M.SmoothPlastic,
					{ Name = "StaffOnly" }
				),
				Enum.NormalId.Front,
				"STAFF ONLY"
			)
			Kit.dbox(
				b,
				inner,
				deskX,
				x1,
				FLOOR + 0.04,
				FLOOR + 0.07,
				DESK_BACK - 0.3,
				DESK_BACK,
				C.Yellow,
				M.SmoothPlastic,
				{
					Name = "StaffLine",
				}
			)
			-- (The public floor, for Career/Cops: a box, its Y the hall's height.)
			local z0 = BZ0 - IN - LOBBY_STEP
			house.lobby = {
				cf = Kit.cf(b, HALL_X, FLOOR + HALL_H / 2, (z0 + DESK_BACK) / 2),
				size = Vector3.new(LOBBY_X1 - LOBBY_X0, HALL_H, DESK_BACK - z0),
			}
		end
	end
	Kit.room(b, "lobby", 0, lobbyLoot)
	-- The offices: four desks along the side walls (an aisle down the middle from the arch), a
	-- filing cabinet between each pair.
	local officeLoot: { CFrame } = {}
	for _, side in { { BX0 + IN, -1 }, { LOBBY_X0 - IW, 1 } } do
		local wx, dir = side[1], side[2] -- (the wall's face, and which way it is)
		for _, z in { -15, -6 } do
			local s = Kit.piece(b, inner, "desk", wx - dir * 1.9, FLOOR, z, dir * math.pi / 2)
			Kit.add(officeLoot, s.loot)
		end
		if Furniture.detailed then
			Kit.piece(b, inner, "filing", wx - dir, FLOOR, -10.5, dir * math.pi / 2, { w = 2, d = 2, h = 4.4 })
		else
			Kit.box(
				b,
				inner,
				wx - dir * 2,
				wx,
				FLOOR,
				FLOOR + 4.4,
				-11.5,
				-9.5,
				Color3.fromRGB(120, 124, 128),
				M.Metal,
				{
					Name = "FilingCabinet",
				}
			)
		end
	end
	Kit.room(b, "offices", 0, officeLoot)
	-- The chief's office: a desk under the east window, bookshelves, a sofa under the front one.
	local chiefLoot: { CFrame } = {}
	Kit.add(chiefLoot, Kit.piece(b, inner, "desk", BX1 - IN - 1.9, FLOOR, -9, math.pi / 2).loot)
	for _, z in { -15, -10 } do
		Kit.add(chiefLoot, Kit.piece(b, inner, "bookshelf", LOBBY_X1 + IW + 0.75, FLOOR, z, -math.pi / 2).loot, 2)
	end
	Kit.piece(b, inner, "sofa", (LOBBY_X1 + BX1) / 2, FLOOR, BZ0 + IN + 1.6, math.pi) -- (no loot on it)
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
		if Furniture.detailed then -- (planks on steel legs; the seat is where the block's top was)
			Kit.piece(b, inner, "bench", x, FLOOR, 20, math.pi / 2, { w = 10, d = 1.6, h = 1.6, steel = true })
		else
			Kit.box(b, inner, x - 0.8, x + 0.8, FLOOR, FLOOR + 1.6, 15, 25, C.PaleWood, M.Wood, { Name = "Bench" })
		end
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
			{ -49, -15, 20 },
			{ -49, -4, 20 },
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
	-- The hall's: six, hung on rods just over the other rooms' ceiling height (hung from its own
	-- ceiling they'd leave the floor dim).
	for _, x in { HALL_X - 12, HALL_X, HALL_X + 12 } do
		for _, z in { -14, -1 } do
			Kit.ceiling(b, inner, x, FLOOR + H + 0.6, z, 20, cold)
			for _, s in { -1.6, 1.6 } do
				Kit.dbox(
					b,
					inner,
					x + s - 0.05,
					x + s + 0.05,
					FLOOR + H + 0.6,
					hallY,
					z - 0.05,
					z + 0.05,
					K.DarkAlu,
					M.Metal
				)
			end
		end
	end
	Kit.ceiling(b, inner, -1, FLOOR + H, -9, 20, { color = Color3.fromRGB(255, 220, 182) })

	-- Outside: the canopy (over the whole glass front), its lamps and the blue-white one, the
	-- hall's sign, the flagpole, bollards, lot poles, wall packs.
	local cy = FLOOR + 9.6
	Kit.box(
		b,
		shell,
		gx0,
		GLASS_X1 + 0.3,
		cy,
		cy + 0.5,
		BZ0 - 4.6,
		BZ0 - IN,
		Color3.fromRGB(70, 72, 76),
		M.Metal,
		{ Name = "Canopy" }
	)
	-- (hung from the wall on four tie rods: no posts in a car's way)
	for i = 0, 3 do
		local x = GLASS_X0 + 0.1 + i * (GLASS_X1 - GLASS_X0 - 0.2) / 3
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
	for _, x in { GLASS_X0 + PANE_W, doorX } do -- (one over the panes, one over the door)
		Kit.spot(b, shell, Vector3.new(x, cy - 0.1, BZ0 - 2.4), Vector3.new(x, 0, BZ0 - 3), 22, 120, 1.3, {
			head = Vector3.new(1.2, 1.2, 0.2),
			color = K.Cold,
			headColor = K.Cold,
		})
	end
	Kit.bulb(b, shell, HALL_X, FLOOR + 10.8, BZ0 - IN - 0.5, 26, 1.2, {
		size = Vector3.new(1.0, 1.0, 1.0),
		glow = Color3.fromRGB(200, 220, 255),
		color = Color3.fromRGB(190, 210, 255),
		ball = true,
		name = "StationLamp",
	})
	lettering(
		Kit.dbox(
			b,
			shell,
			HALL_X - 6,
			HALL_X + 6,
			FLOOR + 12.6,
			FLOOR + 14.8,
			BZ0 - IN - 0.15,
			BZ0 - IN,
			K.PoliceBlue,
			M.SmoothPlastic,
			{ Name = "Sign" }
		),
		Enum.NormalId.Front,
		"POLICE",
		true
	)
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
		if x < GLASS_X0 - 3 or x > GLASS_X1 + 3 then -- (none in front of the lobby's glass)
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

	-- Inside boxes, cameras, posts, corners. ----------------------------------------------------------------------------------
	Kit.inside(b, BX0 + IN, BX1 - IN, FLOOR, FLOOR + H, BZ0 + IN, BZ1 - IN, 0)
	-- (The hall's upper air as well: a player's camera gets up there, and the client takes
	-- "indoors" from these boxes.)
	Kit.inside(b, LOBBY_X0 + IW, LOBBY_X1 - IW, FLOOR + H, hallY, BZ0 + IN, FRONT_Z - IW, 0)
	-- (The lobby's: in the corner over the door, aimed at the hall's middle; its sweep takes in
	-- the desk, the gate and the waiting bay.)
	Kit.camera(
		b,
		Vector3.new(LOBBY_X1 - 1.4, FLOOR + 10, BZ0 + 1.4),
		Vector3.new(HALL_X, FLOOR, (BZ0 + FRONT_Z) / 2),
		Vector3.new(-1, 0, 0)
	)
	Kit.camera(b, Vector3.new(BX0 + 1.4, FLOOR + 10, FRONT_Z + 1.2), Vector3.new(0, FLOOR, 7.5), Vector3.new(1, 0, 0))
	Kit.camera(b, Vector3.new(BX1 - 1.4, FLOOR + 10, BACK_Z + 1.4), Vector3.new(-10, FLOOR, 28), Vector3.new(-1, 0, 0))
	Kit.camera(
		b,
		Vector3.new(BX1 + IN + 1.2, FLOOR + 9, 22),
		Vector3.new((LX0 + LX1) / 2, 0, bayZ0 + 9),
		Vector3.new(1, 0, 0)
	)
	-- (One officer each, Career/Cops. Each on open floor, 1.6 or more (the game's WALL_MARGIN)
	-- from any wall, door swing and piece of furniture, and none where a car comes in: the desk's
	-- are behind it, the bay's is west of the glass.)
	house.posts = {
		Kit.facing(b, -31, FLOOR, -0.6, -31, BZ0), -- behind the front desk (two)
		Kit.facing(b, -21, FLOOR, -0.6, -21, BZ0),
		Kit.facing(b, -37.9, FLOOR, -12, doorX, BZ0), -- the waiting bay, an eye on the door
		Kit.facing(b, -9.3, FLOOR, 0.6, -9.3, BZ0), -- inside the desk's gate, by the staff door
		Kit.facing(b, -48.9, FLOOR, -10.5, -48.9, FRONT_Z), -- the offices' aisle
		Kit.facing(b, -9.5, FLOOR, 7.5, BX0, 7.5), -- the corridor, by the evidence door
		Kit.facing(b, -1.6, FLOOR, -3, BX1, -9), -- the chief's office
		Kit.facing(b, -31.3, FLOOR, 14.1, -31.3, BZ1), -- the cell block's walkway, facing the cells
	}
	for _, p in
		{
			{ LOBBY_X0 - 1.4, FRONT_Z - 1.2 },
			{ LOBBY_X0 + 1.4, FRONT_Z - 1.4 }, -- (the lobby's: behind the desk's far end)
			{ LOBBY_X1 + 1.4, FRONT_Z - 1.4 },
			{ BX0 + 1.4, BZ1 - 1.4 },
			{ -38.6, BACK_Z + 1.3 },
			{ -15.2, BACK_Z + 1.3 },
		}
	do
		Kit.corner(b, p[1], FLOOR, p[2])
	end

	house.front = Kit.facing(b, doorX, 0.3, BZ0 - 6, doorX, BZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	return Kit.finish(b), { bays = bays, exit = exit }
end

return PoliceStation
