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
--   • STATION_ROOF: behind the locker room the ready room, 26 × 13 (an arch from the locker
--     room's aisle; a briefing table under a whiteboard, the key board, a sofa, the flight
--     helmets), a concrete stair along its back wall up through the roof into a brick stair
--     housing, and the roof door out of that; on the roof the helipad (24 × 24, a ring and an H,
--     edge lights, two floods, a windsock) with the station's helicopter on it (Career/Chopper
--     parks it there: house.heli.pad), a fifth camera on the housing minding the pad. The roof
--     is the station's to Cops and Cameras (two more of house.inside's boxes, not the client's
--     "indoors").
-- Plot frame (LandmarkKit): local -Z faces the street. Layout is for the minimum plot, 120 × 90:
-- the building on the left (x -56..4), the lot on the right (x 8..58).

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local Furniture = require(script.Parent.Furniture)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local OutLooks = require(script.Parent.OutLooks)
local RoomLooks = require(script.Parent.RoomLooks)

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
-- The roof's the helicopter's (2026-12-14, the owner: "great, now it'd also be cool if the police
-- station had some more room in the back with stairs that go up to the room, and there's a
-- helicopter on the roof"). Behind the locker room the building grows a ready room (an arch from
-- the locker room's aisle); a stair along its back wall goes up through the roof into a brick
-- housing with the roof door in it, and on the roof, behind the hall's, is the helipad. The
-- parapets are solid with it on (people walk this roof now, and a helicopter can clip one); the
-- back wall's lamp moves along to the middle of what's left of that wall. The record says where
-- the pad is (house.heli), and the roof counts as the station (house.inside).
-- `false`: no back room, no stair, nothing on the roof and no house.heli: the station is part
-- for part what it was.
local STATION_ROOF = true
local AX1, AZ1 = -30, 43 -- the ready room's east and back walls' centre lines (its west wall is the building's, BX0)
local STEPS, RUN = 16, 1.1 -- the stair: 16 steps of 0.8 up, 1.1 along
local STAIR_X0 = -52.4 -- its foot (it climbs east, along the back wall)
local STAIR_X1 = STAIR_X0 + STEPS * RUN -- its head: the landing from here to the east wall
local STAIR_Z0, STAIR_Z1 = 39.6, AZ1 - IN
local WELL_X0 = STAIR_X0 + 6 * RUN -- the hole in the roof starts over the seventh step (7 studs under the slab before it)
local HUT_X0, HUT_Z0 = WELL_X0 - 0.8, STAIR_Z0 - 0.8 -- the stair housing's outside faces (its others are the room's)
local HUT_KNEE = -35.4 -- its roof slopes up from the low end to here, then runs level over the landing
local HUT_LOW, HUT_H = 2.2, 8.4 -- its walls' height over the roof: the low end, the landing's
local PAD_X, PAD_Z, PAD, PAD_T = -13, 17.2, 24, 0.3 -- the helipad: its middle, its side, how far it stands off the roof
local ROOF_AIR = 12 -- studs over the roof that are still the station (Cops, Cameras)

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
	-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "waitseats": moulded seats on a beam. LandmarkLooks'.)
	local mid = Kit.cf(b, back + dir * 0.8, FLOOR, (z0 + z1) / 2, -dir * math.pi / 2)
	if LandmarkLooks.seats(parent, mid, z1 - z0, K.PoliceBlue) then
		return
	end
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
	-- ("planter": a turned pot and a rubber plant)
	local look = { pot = Color3.fromRGB(70, 72, 76), leaf = Color3.fromRGB(40, 84, 46) }
	if LandmarkLooks.planter(parent, Kit.cf(b, x, FLOOR, z), look) then
		return
	end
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

-- The ready room behind the locker room, the stair up its back wall and the stair's housing on
-- the roof (STATION_ROOF). Called last: its furniture draws on the building's rng after every
-- other room's, so those stay as they were.
local function backRoom(b: Kit.B, brick: Color3, plaster: Color3, roofY: number, roofWhite: Color3)
	local shell, inner = b.shell, b.interior
	local steel = Color3.fromRGB(70, 72, 76)
	local x0, x1 = BX0, AX1
	local ix0, ix1 = x0 + IN, x1 - IN -- (the room's own faces)
	local iz0 = BZ1 + IN -- (its south wall: the old back wall's brick)
	local rise = (roofY - FLOOR) / STEPS
	local slope = rise / RUN
	-- The height of the line through the steps' noses, at x.
	local function nose(x: number): number
		return FLOOR + rise + (x - STAIR_X0) * slope
	end

	-- Floor, walls, roof. ----------------------------------------------------------------------------
	Kit.paint(b, x0 - 2, BZ1 + 3, x1 + 2, math.min(AZ1 + 3, b.size.Y / 2), M.Concrete)
	Kit.box(b, shell, x0 - IN, x1 + IN, -0.8, FLOOR - 0.2, iz0, AZ1 + IN, K.Concrete, M.Concrete, {
		Name = "AnnexFoundation",
	})
	Kit.box(b, shell, x0 - IN, x1 + IN, FLOOR - 0.2, FLOOR, iz0, AZ1 + IN, K.Lino, M.Slate, { Name = "Floor" })
	local function wall(a: Vector2, bb: Vector2, out: number, ops: { Kit.Op })
		Kit.wall(b, {
			a = a,
			b = bb,
			y0 = FLOOR,
			h = H,
			floor = 0,
			ext = true,
			out = out,
			color = brick,
			mat = M.Brick,
			inColor = plaster,
			ops = ops,
		})
	end
	wall(V(x0, iz0), V(x0, AZ1), -1, { { c = 36.6, w = 4, kind = "window", bottom = 2.6, top = 8 } })
	wall(V(x1, iz0), V(x1, AZ1), 1, { { c = 35, w = 4, kind = "window", bottom = 2.6, top = 8 } })
	wall(V(x0, AZ1), V(x1, AZ1), 1, {})
	Kit.slab(b, shell, x0 - IN, x1 + IN, iz0, AZ1 + IN, roofY, 0.8, roofWhite, M.SmoothPlastic, {
		{ x0 = WELL_X0, x1 = STAIR_X1, z0 = STAIR_Z0, z1 = STAIR_Z1 },
	}, { Name = "Roof" })
	-- Its parapet (the west one from the old back corner; the back and east ones as far as the
	-- stair housing, whose walls stand on their lines) and the blue band on round it.
	for _, r in
		{
			{ x0 - IN, x0, BZ1, AZ1 },
			{ x0 - IN, HUT_X0, AZ1, AZ1 + IN },
			{ x1, x1 + IN, iz0, HUT_Z0 },
		}
	do
		Kit.box(b, shell, r[1], r[2], roofY, roofY + 1.8, r[3], r[4], K.Concrete, M.Concrete, {
			Name = "Parapet",
			CastShadow = false,
		})
	end
	for _, r in
		{
			{ x0 - IN, x0, BZ1 + 0.1, AZ1 },
			{ x0 - IN, x1 + IN, AZ1, AZ1 + IN },
			{ x1, x1 + IN, iz0 + 0.1, AZ1 },
		}
	do
		Kit.dbox(
			b,
			shell,
			r[1] - 0.05,
			r[2] + 0.05,
			FLOOR + 9.2,
			FLOOR + 9.8,
			r[3] - 0.05,
			r[4] + 0.05,
			K.PoliceBlue,
			M.SmoothPlastic
		)
	end

	-- The stair: concrete steps along the back wall, a steel stringer down their open side with a
	-- balustrade on it (and an unseen wall behind that: nobody steps off the side), a handrail on
	-- the wall.
	Kit.stairs(
		b,
		shell,
		{ x0 = STAIR_X0, x1 = STAIR_X1, z0 = STAIR_Z0, z1 = STAIR_Z1 },
		FLOOR,
		roofY,
		"+x",
		STEPS,
		K.Concrete,
		M.Concrete,
		nil,
		nil,
		{ plain = true } -- (its nosings, its stringer and its balustrade are built just below)
	)
	for i = 1, STEPS do
		local xa = STAIR_X0 + (i - 1) * RUN
		local top = FLOOR + rise * i
		local edge = i == 1 or i == STEPS -- (the first and the last are marked)
		Kit.dbox(
			b,
			shell,
			xa - 0.03,
			xa + 0.22,
			top - 0.1,
			top + 0.03,
			STAIR_Z0 + 0.02,
			STAIR_Z1,
			if edge then C.Yellow else K.DarkAlu,
			M.Metal,
			{ Name = "Nosing" }
		)
	end
	local sz = STAIR_Z0 - 0.125
	Parts.beam(
		shell,
		Kit.pos(b, STAIR_X0, FLOOR - 0.4, sz),
		Kit.pos(b, STAIR_X1, roofY - 0.4, sz),
		0.25,
		2,
		steel,
		M.Metal,
		{ Name = "Stringer" }
	)
	local rz = STAIR_Z0 + 0.1
	local railEnd = STAIR_X0 + (FLOOR + H - 3.4 - FLOOR - rise) / slope -- where the top rail meets the ceiling
	local midEnd = STAIR_X0 + (FLOOR + H - 1.7 - FLOOR - rise) / slope
	-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "stairrail": the posts and the two rails are round
	-- tube, each post clamped to the stringer, a collar at the middle rail, a ball under the top
	-- one. Neighborhood/RoomLooks'. Kept old: square sticks.)
	local tubeRail = RoomLooks.stairRail()
	for k = 0, 4 do
		local x = STAIR_X0 + 0.2 + k * 2 * RUN
		if tubeRail then
			RoomLooks.railPost(shell, Kit.cf(b, x, nose(x) - 0.8, rz), 0.2, 4.2, 2.5, steel)
		else
			Kit.dbox(b, shell, x - 0.1, x + 0.1, nose(x) - 0.8, nose(x) + 3.4, rz - 0.1, rz + 0.1, steel, M.Metal, {
				Name = "RailPost",
			})
		end
	end
	for _, r in { { 3.4, railEnd, 0.22 }, { 1.7, midEnd, 0.14 } } do
		local from = Kit.pos(b, STAIR_X0 + 0.1, nose(STAIR_X0 + 0.1) + r[1], rz)
		local to = Kit.pos(b, r[2], nose(r[2]) + r[1], rz)
		if tubeRail then
			RoomLooks.rail(shell, from, to, r[3], steel, "Rail")
		else
			Parts.beam(
				shell,
				from,
				to,
				r[3],
				r[3],
				steel,
				M.Metal,
				{ Name = "Rail", CanCollide = false, CastShadow = false }
			)
		end
	end
	Parts.beam(
		shell,
		Kit.pos(b, STAIR_X0, nose(STAIR_X0) + 1.7, rz),
		Kit.pos(b, STAIR_X1, nose(STAIR_X1) + 1.7, rz),
		0.2,
		2.8,
		steel,
		M.Metal,
		{ Name = "StairGuard", Transparency = 1, CanQuery = false, CastShadow = false }
	)
	-- (The handrail on the wall, "stairrail" too: round, on a rose, an arm and a knuckle at each
	-- place a square stick held the square one.)
	local hz = STAIR_Z1 - 0.3
	local hFrom = Kit.pos(b, STAIR_X0 + 0.1, nose(STAIR_X0 + 0.1) + 3.2, hz)
	local hTo = Kit.pos(b, STAIR_X1 - 0.4, nose(STAIR_X1 - 0.4) + 3.2, hz)
	if tubeRail then
		RoomLooks.rail(shell, hFrom, hTo, 0.2, steel, "Handrail")
	else
		Parts.beam(shell, hFrom, hTo, 0.2, 0.2, steel, M.Metal, {
			Name = "Handrail",
			CanCollide = false,
			CastShadow = false,
		})
	end
	for k = 0, 5 do
		local x = STAIR_X0 + 0.6 + k * 3 * RUN
		if tubeRail then
			RoomLooks.railBracket(shell, Kit.cf(b, x, nose(x) + 3.2, hz), STAIR_Z1 - hz, 0.2, steel)
		else
			Kit.dbox(b, shell, x - 0.07, x + 0.07, nose(x) + 3.02, nose(x) + 3.16, hz, STAIR_Z1, steel, M.Metal, {
				Name = "Bracket",
			})
		end
	end

	-- The stair housing on the roof: brick, its roof sloping up with the stair to level off over
	-- the landing; the roof door in its south wall, locked from the roof's side.
	local low, high = roofY + HUT_LOW, roofY + HUT_H
	local run = HUT_KNEE - HUT_X0
	local turned = CFrame.Angles(0, math.pi / 2, 0) -- (a wedge's high edge to the east)
	for _, z in { { HUT_Z0, STAIR_Z0 }, { STAIR_Z1, AZ1 + IN } } do
		Kit.box(b, shell, HUT_X0, HUT_KNEE, roofY, low, z[1], z[2], brick, M.Brick, { Name = "Wall" })
		Parts.wedge(
			shell,
			Vector3.new(z[2] - z[1], HUT_H - HUT_LOW, run),
			b.frame * CFrame.new((HUT_X0 + HUT_KNEE) / 2, (low + high) / 2, (z[1] + z[2]) / 2) * turned,
			brick,
			M.Brick,
			{ Name = "Wall" }
		)
	end
	Kit.box(b, shell, HUT_KNEE, x1 + IN, roofY, high, STAIR_Z1, AZ1 + IN, brick, M.Brick, { Name = "Wall" })
	Kit.box(b, shell, ix1, x1 + IN, roofY, high, STAIR_Z0, STAIR_Z1, brick, M.Brick, { Name = "Wall" })
	Kit.box(b, shell, HUT_X0, WELL_X0, roofY, low, STAIR_Z0, STAIR_Z1, brick, M.Brick, { Name = "Wall" })
	local doorX = (STAIR_X1 + ix1) / 2
	Kit.wall(b, {
		a = V(HUT_KNEE, (HUT_Z0 + STAIR_Z0) / 2),
		b = V(x1 + IN, (HUT_Z0 + STAIR_Z0) / 2),
		y0 = roofY,
		h = HUT_H,
		floor = 1,
		t = STAIR_Z0 - HUT_Z0,
		color = brick,
		mat = M.Brick,
		ops = {
			{
				c = doorX,
				w = 3.6,
				kind = "door",
				label = "Roof door",
				key = Kit.KEY,
				swing = -1,
				inside = 1,
				leaf = Color3.fromRGB(110, 114, 118),
				leafMaterial = M.Metal,
			},
		},
	})
	local lid = Color3.fromRGB(58, 60, 64)
	Kit.box(b, shell, HUT_KNEE, x1 + IN + 0.4, high, high + 0.4, HUT_Z0 - 0.4, AZ1 + IN + 0.4, lid, M.Metal, {
		Name = "HutRoof",
	})
	local angle = math.atan2(HUT_H - HUT_LOW, run)
	local len = math.sqrt(run * run + (HUT_H - HUT_LOW) ^ 2) + 0.9 -- (0.6 over the low wall, 0.3 under the level part)
	local along = Vector3.new(math.cos(angle), math.sin(angle), 0)
	local mid = Vector3.new((HUT_X0 + HUT_KNEE) / 2, (low + high) / 2, (HUT_Z0 + AZ1 + IN) / 2)
		- along * 0.15
		+ Vector3.new(-along.Y, along.X, 0) * 0.2
	Parts.part(
		shell,
		Vector3.new(len, 0.4, AZ1 + IN - HUT_Z0 + 0.8),
		b.frame * CFrame.new(mid) * CFrame.Angles(0, 0, angle),
		lid,
		M.Metal,
		{ Name = "HutRoof" }
	)
	-- (a lamp inside over the landing; one outside by the door, on the roof's side)
	Kit.bulb(b, shell, doorX, high - 1.1, STAIR_Z1 - 0.35, 16, 0.9, {
		size = Vector3.new(0.8, 0.5, 0.5),
		glow = K.Cold,
		color = K.Cold,
		name = "LandingLamp",
	})
	Kit.wallPack(b, shell, Vector3.new(HUT_KNEE - 1.4, roofY + 6.3, HUT_Z0 - 0.4), Vector3.new(0, 0, -1), 30, 1.2)

	-- The room. Where the arch comes in the floor's clear to the stair's foot (north-west); the
	-- briefing table stands before the whiteboard, the sofa under the east window.
	local loot: { CFrame } = {}
	local big: { CFrame } = {}
	local alu, paper = K.Alu, Color3.fromRGB(226, 226, 220)
	-- The whiteboard, on the old back wall's brick: a framed board, its tray, a sketch of the
	-- town's roads on it with the station ringed, three sheets pinned beside that.
	local wx0, wx1, wy0, wy1 = -44.8, -38.4, FLOOR + 3.1, FLOOR + 7.1
	Kit.dbox(b, inner, wx0, wx1, wy0, wy1, iz0, iz0 + 0.1, Color3.fromRGB(236, 238, 236), M.SmoothPlastic, {
		Name = "Whiteboard",
	})
	for _, r in
		{
			{ wx0 - 0.15, wx1 + 0.15, wy1, wy1 + 0.15 },
			{ wx0 - 0.15, wx1 + 0.15, wy0 - 0.15, wy0 },
			{ wx0 - 0.15, wx0, wy0, wy1 },
			{ wx1, wx1 + 0.15, wy0, wy1 },
		}
	do
		Kit.dbox(b, inner, r[1], r[2], r[3], r[4], iz0, iz0 + 0.16, alu, M.Metal)
	end
	Kit.dbox(b, inner, wx0 + 0.6, wx1 - 0.6, wy0 - 0.25, wy0 - 0.15, iz0, iz0 + 0.45, alu, M.Metal)
	-- (the duty roster drawn on it: a ruled table under a blue heading, a magnet in most squares)
	local ink = Color3.fromRGB(96, 104, 120)
	local tx0, ty1 = wx0 + 0.4, wy1 - 0.75 -- (the table's left edge, and its first rule)
	Kit.dbox(b, inner, tx0, tx0 + 4, ty1, ty1 + 0.4, iz0 + 0.1, iz0 + 0.12, K.PoliceBlue, M.SmoothPlastic)
	for k = 0, 5 do
		local y = ty1 - k * 0.56
		Kit.dbox(b, inner, tx0, tx0 + 4, y - 0.02, y + 0.02, iz0 + 0.1, iz0 + 0.115, ink, M.SmoothPlastic)
	end
	for j = 0, 4 do
		local x = tx0 + j
		Kit.dbox(b, inner, x - 0.02, x + 0.02, ty1 - 2.8, ty1, iz0 + 0.1, iz0 + 0.115, ink, M.SmoothPlastic)
	end
	local magnets = {
		Color3.fromRGB(190, 52, 46),
		Color3.fromRGB(52, 96, 170),
		Color3.fromRGB(64, 150, 84),
		Color3.fromRGB(214, 176, 60),
	}
	for k = 0, 4 do
		for j = 0, 3 do
			if (j * 3 + k * 5) % 7 ~= 0 then
				local x, y = tx0 + j + 0.5, ty1 - k * 0.56 - 0.28
				Kit.dbox(
					b,
					inner,
					x - 0.3,
					x + 0.3,
					y - 0.11,
					y + 0.11,
					iz0 + 0.1,
					iz0 + 0.14,
					magnets[(j + k * 2) % #magnets + 1],
					M.SmoothPlastic,
					{ Name = "Magnet" }
				)
			end
		end
	end
	local pinned: { { number } } = {}
	for i = 0, 2 do
		local y = wy0 + 0.5 + i * 1.1
		Kit.dbox(b, inner, wx1 - 1.5, wx1 - 0.4, y, y + 0.9, iz0 + 0.1, iz0 + 0.13, paper, M.SmoothPlastic)
		table.insert(pinned, { (wx1 - wx0) / 2 - 0.95, y + 0.78 - wy0 })
	end
	-- ("whiteboard": corner pieces and clips on its frame, pens and an eraser on its tray, a
	-- magnet on each sheet. RoomLooks'; kept old, none of them.)
	RoomLooks.boardKit(inner, Kit.cf(b, (wx0 + wx1) / 2, wy0, iz0), wx1 - wx0, wy1 - wy0, pinned)
	-- The key board beside it: a row of pegs over a row of pegs, a tag on most of them.
	local kx0, kx1, ky = -36.6, -33, FLOOR + 3.9
	-- ("keyboard": a framed board, round pegs, and on a peg a ring, a key and its tag, where the
	-- pegs and the tags were. RoomLooks'; kept old, a slab, square sticks and flat tags.)
	local tags = { C.Yellow, Color3.fromRGB(170, 60, 52), Color3.fromRGB(70, 110, 160), paper }
	local hooks: { { any } } = {}
	for row = 0, 1 do
		for i = 0, 4 do
			local x, y = kx0 + 0.5 + i * 0.65, ky + 1.8 - row * 1
			local tag = if (i + row * 2) % 3 ~= 1 then tags[(i + row) % #tags + 1] else nil
			table.insert(hooks, { x - (kx0 + kx1) / 2, y - (ky + 1.15), tag })
		end
	end
	local keyBoard = RoomLooks.keyBoard(
		inner,
		Kit.cf(b, (kx0 + kx1) / 2, ky + 1.15, iz0),
		kx1 - kx0,
		2.3,
		C.DarkWood,
		C.Yellow,
		hooks
	)
	if not keyBoard then
		Kit.dbox(b, inner, kx0, kx1, ky, ky + 2.3, iz0, iz0 + 0.12, C.DarkWood, M.Wood, { Name = "KeyBoard" })
	end
	lettering(
		Kit.dbox(b, inner, kx0 + 0.9, kx1 - 0.9, ky + 2.4, ky + 3, iz0, iz0 + 0.08, K.PoliceBlue, M.SmoothPlastic),
		Enum.NormalId.Back,
		"KEYS"
	)
	for row = 0, if keyBoard then -1 else 1 do
		for i = 0, 4 do
			local x, y = kx0 + 0.5 + i * 0.65, ky + 1.8 - row * 1
			Kit.dbox(b, inner, x - 0.04, x + 0.04, y - 0.04, y + 0.04, iz0 + 0.12, iz0 + 0.3, C.Yellow, M.Metal, {
				Name = "Peg",
			})
			if (i + row * 2) % 3 ~= 1 then
				Kit.dbox(
					b,
					inner,
					x - 0.13,
					x + 0.13,
					y - 0.55,
					y - 0.08,
					iz0 + 0.2,
					iz0 + 0.24,
					tags[(i + row) % #tags + 1],
					M.SmoothPlastic,
					{ Name = "KeyTag" }
				)
			end
		end
	end
	Kit.add(loot, Kit.piece(b, inner, "diningtable", (wx0 + wx1) / 2, FLOOR, 35.4, 0).loot, 2)
	Kit.add(loot, Kit.piece(b, inner, "sofa", ix1 - 1.6, FLOOR, 35, math.pi / 2).loot)
	Kit.add(loot, Kit.piece(b, inner, "coffeetable", ix1 - 5.4, FLOOR, 35, math.pi / 2).loot, 1)
	-- The flight helmets on a shelf over two filing cabinets, by the west window.
	for _, z in { 31.45, 33.5 } do
		Kit.piece(b, inner, "filing", ix0 + 1, FLOOR, z, -math.pi / 2, { w = 2, d = 2, h = 4.4 })
	end
	-- ("wallshelf": the same shelf with a lip, on two brackets with their webs and screws.
	-- RoomLooks'; kept old, a slab on two plates.)
	local shelfAt = Kit.cf(b, ix0, FLOOR + 5.7, 32.55, math.pi / 2)
	if not RoomLooks.shelf(inner, shelfAt, 3.7, 1.3, C.Steel, { -1.35, 1.35 }) then
		Kit.dbox(b, inner, ix0, ix0 + 1.3, FLOOR + 5.7, FLOOR + 5.85, 30.7, 34.4, C.Steel, M.Metal, { Name = "Shelf" })
		for _, z in { 31.2, 33.9 } do
			Kit.dbox(b, inner, ix0, ix0 + 1.1, FLOOR + 5.2, FLOOR + 5.7, z - 0.05, z + 0.05, C.Steel, M.Metal)
		end
	end
	for i = 0, 2 do
		local z = 31.4 + i * 1.15
		-- ("flighthelmet": a shell with a dark visor, a stripe, ear cups and a boom. Kept old, a ball
		-- and a slip of glass.)
		local white = Color3.fromRGB(226, 228, 226)
		if LandmarkLooks.helmet(inner, Kit.cf(b, ix0 + 0.65, FLOOR + 5.85, z, -math.pi / 2), white, K.PoliceBlue) then
			continue
		end
		Kit.dbox(
			b,
			inner,
			ix0 + 0.15,
			ix0 + 1.15,
			FLOOR + 5.85,
			FLOOR + 6.85,
			z - 0.5,
			z + 0.5,
			white,
			M.SmoothPlastic,
			{
				Name = "Helmet",
				Shape = Enum.PartType.Ball,
			}
		)
		Kit.dbox(b, inner, ix0 + 0.95, ix0 + 1.2, FLOOR + 6.2, FLOOR + 6.55, z - 0.36, z + 0.36, C.Black, M.Glass, {
			Name = "Visor",
		})
	end
	-- Under the stair's high end: a rack, and boxes in the nook under the landing.
	do
		local s = Kit.piece(b, inner, "shelfrack", -37.8, FLOOR, STAIR_Z1 - 1, 0, { w = 6 })
		Kit.add(loot, s.loot)
		Kit.add(big, s.big)
	end
	Kit.add(loot, Kit.piece(b, inner, "boxes", ix1 - 2, FLOOR, 41.2, 0.3).loot)
	if Kit.real then
		-- (2026-12-15, "try to make loot realistic": the riot shields stand against the west wall,
		-- between the cabinets and the stair's foot: two floor spots of their own. Career/LootPlaces.)
		for _, z in { 36.1, 37.7 } do
			table.insert(loot, Kit.cf(b, ix0 + 0.55, FLOOR, z, -math.pi / 2))
			Kit.mark(loot, "floor")
		end
	end
	Kit.room(b, "ready room", 0, loot, nil, big)
	-- Signs: over the arch on the locker room's side, and at the stair's foot.
	lettering(
		Kit.dbox(
			b,
			inner,
			-50.2,
			-45.8,
			FLOOR + 8.4,
			FLOOR + 9.3,
			BZ1 - IN - 0.08,
			BZ1 - IN,
			K.PoliceBlue,
			M.SmoothPlastic
		),
		Enum.NormalId.Front,
		"READY ROOM"
	)
	lettering(
		Kit.dbox(b, inner, ix0, ix0 + 0.08, FLOOR + 6.4, FLOOR + 7.3, 39.2, 42.3, K.PoliceBlue, M.SmoothPlastic),
		Enum.NormalId.Right,
		"HELIPAD"
	)
	local cold = { panel = Vector3.new(4, 0.15, 1.2), color = K.Cold, brightness = 1.05 }
	for _, x in { -49, -37 } do
		Kit.ceiling(b, inner, x, FLOOR + H, 35, 18, cold)
	end

	-- Indoors: the room (from the old back wall's inside face: the arch is in it) and the stair
	-- housing over the landing.
	Kit.inside(b, ix0, ix1, FLOOR, FLOOR + H, BZ1 - IN, AZ1 - IN, 0)
	Kit.inside(b, -40, ix1, FLOOR + H, roofY + HUT_H, STAIR_Z0, STAIR_Z1, 1)
end

-- The roof (STATION_ROOF): the helipad behind the hall's roof, its lights and its windsock, the
-- way to it painted from the roof door, the plant on the west side, a camera on the stair
-- housing, and the record: house.heli = { pad = on the pad, facing the way a helicopter's nose
-- points (east, over the lot), roof = a place to stand between the door and the pad, keys = the
-- places its key may lie }.
local function roofWorks(b: Kit.B, roofY: number)
	local shell = b.shell
	local house = b.house
	local top = roofY + PAD_T
	local x0, x1 = PAD_X - PAD / 2, PAD_X + PAD / 2
	local z0, z1 = PAD_Z - PAD / 2, PAD_Z + PAD / 2
	local steel = Color3.fromRGB(70, 72, 76)
	local deck = Color3.fromRGB(62, 66, 70)
	local white, yellow = Color3.fromRGB(226, 228, 222), Color3.fromRGB(214, 176, 60)
	local green = Color3.fromRGB(110, 255, 150)
	local flat = { Name = "PadMark", CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	Kit.box(b, shell, x0, x1, roofY, top, z0, z1, deck, M.Concrete, { Name = "Helipad" })
	for _, r in
		{
			{ x0 + 0.5, x1 - 0.5, z0 + 0.5, z0 + 0.9 },
			{ x0 + 0.5, x1 - 0.5, z1 - 0.9, z1 - 0.5 },
			{ x0 + 0.5, x0 + 0.9, z0 + 0.9, z1 - 0.9 },
			{ x1 - 0.9, x1 - 0.5, z0 + 0.9, z1 - 0.9 },
		}
	do
		Kit.dbox(b, shell, r[1], r[2], top, top + 0.03, r[3], r[4], white, M.SmoothPlastic, flat)
	end
	Parts.disc(shell, Kit.pos(b, PAD_X, top + 0.02, PAD_Z), 19, 0.04, yellow, M.SmoothPlastic, flat)
	Parts.disc(shell, Kit.pos(b, PAD_X, top + 0.04, PAD_Z), 17.4, 0.04, deck, M.Concrete, flat)
	-- (the H: its legs along the way the helicopter stands)
	for _, r in
		{
			{ PAD_X - 3.6, PAD_X + 3.6, PAD_Z - 3, PAD_Z - 1.8 },
			{ PAD_X - 3.6, PAD_X + 3.6, PAD_Z + 1.8, PAD_Z + 3 },
			{ PAD_X - 0.6, PAD_X + 0.6, PAD_Z - 1.8, PAD_Z + 1.8 },
		}
	do
		Kit.dbox(b, shell, r[1], r[2], top + 0.06, top + 0.1, r[3], r[4], white, M.SmoothPlastic, flat)
	end
	-- Edge lights: a green stud at each corner (lit) and at the middle of each side.
	local studs: { CFrame } = {}
	for ix = 0, 2 do
		for iz = 0, 2 do
			if ix ~= 1 or iz ~= 1 then
				local x, z = x0 + 0.25 + ix * (PAD - 0.5) / 2, z0 + 0.25 + iz * (PAD - 0.5) / 2
				table.insert(studs, Kit.cf(b, x, top + 0.15, z))
				if ix ~= 1 and iz ~= 1 then
					Kit.bulb(b, shell, x, top + 0.15, z, 9, 0.7, {
						size = Vector3.new(0.5, 0.5, 0.5),
						glow = green,
						color = green,
						ball = true,
						name = "PadLight",
					})
				else
					Kit.dbox(b, shell, x - 0.25, x + 0.25, top - 0.1, top + 0.4, z - 0.25, z + 0.25, green, M.Neon, {
						Name = "PadLight",
						Shape = Enum.PartType.Ball,
					})
				end
			end
		end
	end
	OutLooks.padLights(shell, studs, 0.5) -- (a bolted seat and a guard for each)
	-- Two floods on masts at the pad's west corners, on the helicopter.
	for _, z in { z0 + 0.6, z1 - 0.6 } do
		Parts.post(shell, Kit.pos(b, x0 - 1.4, roofY, z), 7.2, 0.32, steel, M.Metal, { Name = "FloodMast" })
		OutLooks.mastFoot(shell, Kit.cf(b, x0 - 1.4, roofY, z), 0.32, false, 7.2)
		Kit.dbox(b, shell, x0 - 1.9, x0 - 0.9, roofY, roofY + 0.2, z - 0.5, z + 0.5, steel, M.Metal)
		local at, aim = Vector3.new(x0 - 1.2, roofY + 7.3, z), Vector3.new(PAD_X, roofY + 3, PAD_Z)
		Kit.spot(b, shell, at, aim, 48, 70, 1.5, {
			head = Vector3.new(0.9, 0.55, 0.2),
			color = K.Cold,
			headColor = Color3.fromRGB(176, 186, 204),
		})
		-- (its housing, behind the lens)
		Parts.deco(
			shell,
			Vector3.new(1.3, 0.9, 0.6),
			CFrame.lookAt(Kit.pos(b, at.X, at.Y, at.Z), Kit.pos(b, aim.X, aim.Y, aim.Z)) * CFrame.new(0, 0, 0.36),
			steel,
			M.Metal,
			{ Name = "FloodHousing" }
		)
	end
	-- The windsock, at the roof's back corner by the lot: a mast, a hoop, the sock in four bands.
	do
		local wx, wz = BX1 - 1.8, BZ1 - 2
		Parts.post(shell, Kit.pos(b, wx, roofY, wz), 9, 0.3, steel, M.Metal, { Name = "WindsockMast" })
		OutLooks.mastFoot(shell, Kit.cf(b, wx, roofY, wz), 0.3, true, 9)
		local from = Kit.pos(b, wx, roofY + 8.6, wz)
		local dir = b.frame:VectorToWorldSpace(Vector3.new(0.5, -0.32, -0.8).Unit)
		local orange = Color3.fromRGB(226, 110, 40)
		local at = 0.2
		-- ("windsock": a hoop on three stays from a swivel, the sock tapering along its length.
		-- RoomLooks'; kept old, four drums.)
		for i = 1, if RoomLooks.windsock(shell, from, dir, { orange, white }, steel) then 0 else 4 do
			local l, d = 1.15, 1.5 - i * 0.24
			local c = from + dir * (at + l / 2)
			Parts.deco(
				shell,
				Vector3.new(l, d, d),
				CFrame.lookAt(c, c + dir) * CFrame.Angles(0, math.pi / 2, 0),
				if i % 2 == 1 then orange else white,
				M.Fabric,
				{ Name = "Windsock", Shape = Enum.PartType.Cylinder }
			)
			at += l
		end
	end
	-- The way from the roof door to the pad: two yellow lines, round one corner.
	do
		local dx = (STAIR_X1 + AX1 - IN) / 2
		local y0, y1 = roofY, roofY + 0.03
		local zc = PAD_Z + 6 -- (the walk's middle, where it turns for the pad)
		for _, r in
			{
				{ dx - 1.6, dx - 1.35, zc - 1.6, HUT_Z0 - 0.6 },
				{ dx + 1.35, dx + 1.6, zc + 1.6, HUT_Z0 - 0.6 },
				{ dx - 1.6, x0, zc - 1.6, zc - 1.35 },
				{ dx + 1.35, x0, zc + 1.35, zc + 1.6 },
			}
		do
			Kit.dbox(b, shell, r[1], r[2], y0, y1, r[3], r[4], yellow, M.SmoothPlastic, flat)
		end
	end
	-- The plant, on the west side: two condensers on rails (a fan under a guard on each, a grille
	-- on its side), and a pair of vent stacks.
	local grey = Color3.fromRGB(150, 154, 156)
	for _, z in { 9.5, 17 } do
		local cx = -50
		for _, s in { -1.6, 1.6 } do
			Kit.dbox(b, shell, cx - 2.4, cx + 2.4, roofY, roofY + 0.4, z + s - 0.2, z + s + 0.2, steel, M.Metal)
		end
		Kit.box(b, shell, cx - 2.6, cx + 2.6, roofY + 0.4, roofY + 3.8, z - 2.2, z + 2.2, grey, M.Metal, {
			Name = "Condenser",
		})
		Parts.disc(shell, Kit.pos(b, cx, roofY + 3.84, z), 3.6, 0.08, C.Black, M.Metal, flat)
		Parts.disc(shell, Kit.pos(b, cx, roofY + 3.9, z), 1, 0.12, steel, M.Metal, flat)
		for _, a in { 0, math.pi / 2 } do
			Parts.deco(
				shell,
				Vector3.new(3.7, 0.08, 0.12),
				Kit.cf(b, cx, roofY + 3.95, z, a),
				steel,
				M.Metal,
				{ Name = "FanGuard" }
			)
		end
		for i = 0, 5 do
			local y = roofY + 1 + i * 0.42
			Kit.dbox(b, shell, cx + 2.6, cx + 2.66, y, y + 0.22, z - 1.8, z + 1.8, steel, M.Metal, { Name = "Grille" })
		end
	end
	for _, p in { { -52, 25 }, { -49.6, 26.2 } } do
		Kit.column(b, shell, p[1], roofY, p[2], 2.4, 0.8, grey, M.Metal)
		OutLooks.stackTrim(shell, Kit.cf(b, p[1], roofY, p[2]), 0.8, 2.4)
		Parts.disc(shell, Kit.pos(b, p[1], roofY + 2.5, p[2]), 1.3, 0.2, steel, M.Metal, flat)
	end

	-- A camera on the stair housing, on the pad.
	Kit.camera(
		b,
		Vector3.new(HUT_KNEE - 3.6, roofY + 5.6, HUT_Z0 - 1),
		Vector3.new(PAD_X, roofY, PAD_Z),
		Vector3.new(0, 0, -1)
	)
	-- The roof is the station (Career/Cops' houseAt, Cameras): the air over the old building and
	-- over the back room, ROOF_AIR up. The server's boxes only: no "CareerInside" tag, so the
	-- client doesn't take a roof for a room.
	for _, r in { { BX0 - IN, BX1 + IN, BZ0 - IN, BZ1 + IN }, { BX0 - IN, AX1 + IN, BZ1 + IN, AZ1 + IN } } do
		local box = Kit.box(
			b,
			b.insideFolder,
			r[1],
			r[2],
			roofY,
			roofY + ROOF_AIR,
			r[3],
			r[4],
			Color3.new(1, 1, 1),
			M.SmoothPlastic,
			{
				Name = "RoofInside",
				Transparency = 1,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
			}
		)
		box:SetAttribute("HouseId", b.id)
		box:SetAttribute("Floor", 1)
		table.insert(house.inside, box)
	end
	house.heli = {
		pad = Kit.cf(b, PAD_X, top, PAD_Z, -math.pi / 2),
		roof = Kit.facing(b, x0 - 5, roofY, PAD_Z + 6, PAD_X, PAD_Z),
		-- Where the helicopter's key may lie, all past the staff door (Career/Chopper lays it at one
		-- of them, by the town's seed: its HELI_STEAL). `at`: on what it lies on, clear of that
		-- room's loot spots; `hang`: on the key board's one bare peg, flat to the wall.
		keys = {
			{
				name = "the key board in the ready room",
				at = Kit.cf(b, -35.45, FLOOR + 5.7, BZ1 + IN + 0.22, 0), -- (the peg itself)
				hang = true,
			},
			{
				name = "a desk in the offices",
				at = Kit.cf(b, BX0 + IN + 1.9, FLOOR, -6, -math.pi / 2) * CFrame.new(0, 2.7, 0.15),
			},
			{
				name = "the chief's desk",
				at = Kit.cf(b, BX1 - IN - 1.9, FLOOR, -9, math.pi / 2) * CFrame.new(0, 2.7, 0.15),
			},
			{ name = "the table in the evidence room", at = Kit.cf(b, -3.1, FLOOR + 3, 18.8, 0.5) },
			{ name = "a bench in the locker room", at = Kit.cf(b, -45.5, FLOOR + 1.6, 20, 1.1) },
		},
	}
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
		-- (STATION_ROOF: the back wall's stop at the ready room, whose own carry them on round it.)
		local annex = STATION_ROOF and r[3] == BZ1
		-- The parapet (in front it stops either side of the hall, whose own wall stands there).
		for _, s in
			if front then { { r[1], hx0 }, { hx1, r[2] } } elseif annex then { { AX1, r[2] } } else { { r[1], r[2] } }
		do
			if STATION_ROOF then
				-- (solid: people walk this roof now, and it's something to fly a helicopter into)
				Kit.box(b, shell, s[1], s[2], roofY, roofY + 1.8, r[3], r[4], K.Concrete, M.Concrete, {
					Name = "Parapet",
					CastShadow = false,
				})
			else
				Kit.dbox(b, shell, s[1], s[2], roofY, roofY + 1.8, r[3], r[4], K.Concrete, M.Concrete)
			end
		end
		-- A thin blue band round the building (the only colour on it), broken by the lobby's glass.
		for _, s in
			if front
				then { { r[1], gx0 }, { gx1, r[2] } }
				elseif annex then { { AX1 + IN, r[2] } }
				else { { r[1], r[2] } }
		do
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
		-- (STATION_ROOF: an arch from the locker room's aisle into the ready room behind it)
		back = if STATION_ROOF then { { c = -48, w = 4.6, kind = "arch" } } else {},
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
	-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "stationbars": the bars are round, and each cell's
	-- front is a piece of its own with a flat against the ceiling and a bolt through each rail's
	-- ends. Neighborhood/RoomLooks'. Kept old: square sticks, every one loose.)
	local roundBars = RoomLooks.stationBars()
	for i = 1, 3 do
		local c = cx0 + cw * (i - 0.5)
		local x0, x1 = cx0 + cw * (i - 1), cx0 + cw * i
		local front: Model? = if roundBars then RoomLooks.barRun(inner) else nil
		local into: Instance = front or inner
		local n = math.floor((x1 - x0) / 0.6)
		for k = 0, n do
			local x = x0 + 0.15 + (x1 - x0 - 0.3) * k / n
			local y0 = if math.abs(x - c) < 1.9 then FLOOR + 7.6 else FLOOR
			if front then
				RoomLooks.thinBar(front, Kit.cf(b, x, (y0 + FLOOR + H) / 2, cellZ), 0.16, FLOOR + H - y0, K.Iron)
			else
				Kit.dbox(b, inner, x - 0.08, x + 0.08, y0, FLOOR + H, cellZ - 0.08, cellZ + 0.08, K.Iron, M.Metal)
			end
		end
		for _, y in { FLOOR + 7.75, FLOOR + H - 0.3 } do
			local rail = Kit.dbox(b, into, x0, x1, y - 0.15, y + 0.15, cellZ - 0.12, cellZ + 0.12, K.Iron, M.Metal)
			if front and not front.PrimaryPart then
				front.PrimaryPart = rail
			end
		end
		for _, r in { { x0, c - 1.8 }, { c + 1.8, x1 } } do
			Kit.dbox(b, into, r[1], r[2], FLOOR + 0.05, FLOOR + 0.35, cellZ - 0.12, cellZ + 0.12, K.Iron, M.Metal)
		end
		if front then
			RoomLooks.barTrim(front, Kit.cf(b, (x0 + x1) / 2, FLOOR, cellZ), x1 - x0, H, { 7.75, H - 0.3 }, false, true)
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
		-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "frontdesk": the desk in two sections, panelled,
		-- its drawers and doors on the staff's side, a monitor with its keyboard at each
		-- officer's place, and the gate's leaves framed. LandmarkLooks'; else the slabs.)
		local deskMid = (x0 + deskX) / 2
		local deskLook =
			{ color = slate, panel = K.PoliceBlue, top = K.Marble, screens = { -31 - deskMid, -21 - deskMid } }
		if not LandmarkLooks.frontDesk(inner, Kit.cf(b, deskMid, FLOOR, -4.4), deskX - x0, deskLook) then
			Kit.box(b, inner, x0, deskX, FLOOR, FLOOR + 3.4, -5.4, -3.4, slate, M.SmoothPlastic, { Name = "FrontDesk" })
			Kit.box(b, inner, x0, deskX + 0.05, FLOOR + 3.4, FLOOR + 3.6, -5.6, -3.2, K.Marble, M.Marble, {
				Name = "FrontDeskTop",
			})
			Kit.dbox(
				b,
				inner,
				x0 + 0.15,
				deskX - 0.2,
				FLOOR + 0.4,
				FLOOR + 3.0,
				-5.46,
				-5.4,
				K.PoliceBlue,
				M.SmoothPlastic
			)
			for _, x in { -31, -21 } do -- (a screen at each officer's place)
				Kit.dbox(b, inner, x - 0.9, x + 0.9, FLOOR + 4.0, FLOOR + 5.2, -3.75, -3.65, C.Black, M.SmoothPlastic)
				Kit.dbox(b, inner, x - 0.15, x + 0.15, FLOOR + 3.6, FLOOR + 4.0, -3.8, -3.6, C.Black, M.SmoothPlastic)
			end
		end
		if not LandmarkLooks.gate(inner, Kit.cf(b, deskX, FLOOR, -3.2, -math.pi / 2), 2.8, slate, K.PoliceBlue) then
			Kit.dbox(b, inner, deskX - 0.1, deskX + 0.1, FLOOR + 0.3, FLOOR + 3.2, -3.2, -0.4, slate, M.SmoothPlastic)
		end
		if not LandmarkLooks.gate(inner, Kit.cf(b, x1 - 0.1, FLOOR, -2.7, math.pi / 2), 2.8, slate, K.PoliceBlue) then
			Kit.dbox(b, inner, x1 - 0.2, x1, FLOOR + 0.3, FLOOR + 3.2, -5.5, -2.7, slate, M.SmoothPlastic)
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
		-- ("crest": studs round the wall crest's rim, a ridge along each point of its star and a
		-- boss at its heart; a round of diamonds and a roundel in the floor's. RoomLooks'; kept
		-- old, none of them.)
		RoomLooks.crestTrim(inner, Kit.cf(b, HALL_X, FLOOR + 9.2, wz, math.pi), 2.5, C.Yellow, K.PoliceBlue)
		RoomLooks.crestInlay(inner, Kit.cf(b, HALL_X, FLOOR, -13.6), 5, K.PoliceBlue, K.Marble)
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
		-- ("doormat": the same mat with a rubber edge and ribs. RoomLooks'; kept old, a slab.)
		local matAt = Kit.cf(b, doorX - 0.05, FLOOR + 0.04, BZ0 + (IN + 5.1) / 2)
		if not RoomLooks.mat(inner, matAt, 5.3, 4.9 - IN, C.Black) then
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
		end
		-- The waiting bay, west of the glass: two rows of seats face to face (the east one's
		-- back to the hall), the wanted board over the wall row, a vending machine and a water
		-- cooler in the corner by the street.
		seats(b, inner, x0, 1, -16.4, -7.6)
		seats(b, inner, GLASS_X0 - 0.7, -1, -16.4, -7.6)
		-- ("noticeboard": a framed board, each sheet on a pin with what's on it drawn; "vending",
		-- "watercooler": the machines. LandmarkLooks'; else the slabs. The sheets are where they were.)
		local boardLook = { cork = cork, frame = C.DarkWood, paper = paper, accent = K.PoliceBlue, wanted = false }
		local wantedLook = { cork = cork, frame = C.DarkWood, paper = paper, accent = K.PoliceBlue, wanted = true }
		local wanted: { { number } } = {}
		for i = 0, 3 do
			table.insert(wanted, { -2.6 + i * 1.75, -0.45, 1.3, 2.1 })
		end
		if
			not LandmarkLooks.noticeBoard(
				inner,
				Kit.cf(b, x0, FLOOR + 6.4, -12, -math.pi / 2),
				7,
				4,
				wanted,
				wantedLook
			)
		then
			Kit.dbox(b, inner, x0, x0 + 0.15, FLOOR + 4.4, FLOOR + 8.4, -15.5, -8.5, cork, M.Fabric)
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
		end
		lettering(
			Kit.dbox(b, inner, x0 + 0.15, x0 + 0.2, FLOOR + 7.4, FLOOR + 8.2, -14, -10, K.PoliceBlue, M.SmoothPlastic),
			Enum.NormalId.Right,
			"WANTED"
		)
		local vendLook = { color = slate, glow = K.Cold, accent = K.PoliceBlue }
		local vendAt = Kit.cf(b, x0 + 1.2, FLOOR, BZ0 + IN + 1.5, -math.pi / 2)
		if not LandmarkLooks.vending(inner, vendAt, 3, 2.4, 6.4, vendLook) then
			Kit.box(b, inner, x0, x0 + 2.4, FLOOR, FLOOR + 6.4, BZ0 + IN, BZ0 + IN + 3, slate, M.Metal, {
				Name = "VendingMachine",
			})
			Kit.dbox(
				b,
				inner,
				x0 + 2.4,
				x0 + 2.46,
				FLOOR + 2.2,
				FLOOR + 5.9,
				BZ0 + IN + 0.3,
				BZ0 + IN + 2,
				K.Cold,
				M.Neon
			)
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
		end
		local coolerAt = Kit.cf(b, x0 + 0.65, FLOOR, BZ0 + IN + 4.15, -math.pi / 2)
		if not LandmarkLooks.waterCooler(inner, coolerAt, { color = C.Appliance, water = K.Water }) then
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
		end
		-- The notice board by the door (east wall), its sheets pinned up and down.
		local notices: { { number } } = {}
		for i = 0, 3 do
			table.insert(notices, { 2.1 - i * 1.4, -0.4 + (i % 2) * 0.6, 1.0, 1.7 })
		end
		if
			not LandmarkLooks.noticeBoard(
				inner,
				Kit.cf(b, x1, FLOOR + 5.75, -12.5, math.pi / 2),
				6,
				3.5,
				notices,
				boardLook
			)
		then
			Kit.dbox(b, inner, x1 - 0.15, x1, FLOOR + 4, FLOOR + 7.5, -15.5, -9.5, cork, M.Fabric)
			for i = 0, 3 do
				local z, y = -14.6 + i * 1.4, FLOOR + 4.5 + (i % 2) * 0.6
				Kit.dbox(b, inner, x1 - 0.19, x1 - 0.15, y, y + 1.7, z - 0.5, z + 0.5, paper, M.SmoothPlastic)
			end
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
			-- ("staffsign": a frame round the blade's edge, a plate on the wall and a stay down to
			-- it. RoomLooks'; kept old, none of them.)
			RoomLooks.signTrim(inner, Kit.cf(b, x1 - 2.3, FLOOR + 7.65, DESK_BACK - 0.05), 4.6, 1.1, 0.1)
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
	-- ("worktable": a steel table with a rim and a mat, on four legs. LandmarkLooks'.)
	if not LandmarkLooks.table(inner, Kit.cf(b, -5, FLOOR, 18), 5, 2.6, { color = C.Steel, metal = true }) then
		Kit.box(b, inner, -7.5, -2.5, FLOOR + 2.8, FLOOR + 3.0, 16.7, 19.3, C.Steel, M.Metal, { Name = "Table" })
		for _, x in { -7.1, -2.9 } do
			Kit.box(
				b,
				inner,
				x - 0.15,
				x + 0.15,
				FLOOR,
				FLOOR + 2.8,
				16.9,
				19.1,
				C.Steel,
				M.Metal,
				{ Name = "TableLeg" }
			)
		end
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
				-- ("hangrod": round, a cup at the ceiling, a socket on the light. RoomLooks'.)
				local rodAt = Kit.cf(b, x + s, (FLOOR + H + 0.6 + hallY) / 2, z)
				if not RoomLooks.hangRod(inner, rodAt, 0.1, hallY - (FLOOR + H + 0.6), K.DarkAlu) then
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
	-- (OutLooks: the canopy's edge with a blue line on it and the ribs under it (its own four
	-- tie rods hold it, and no downpipe: its ends are at the door and at the glass); the blue
	-- lamp's cap, bands and arm; the sign's frame.)
	OutLooks.awning(
		shell,
		Kit.cf(b, (gx0 + GLASS_X1 + 0.3) / 2, cy, BZ0 - IN),
		GLASS_X1 + 0.3 - gx0,
		4.6 - IN,
		0.5,
		{ color = Color3.fromRGB(70, 72, 76), accent = K.PoliceBlue, rise = 0 }
	)
	OutLooks.globe(shell, Kit.cf(b, HALL_X, FLOOR + 10.8, BZ0 - IN - 0.5), 1.0, 0.5)
	OutLooks.shopSign(
		shell,
		Kit.cf(b, HALL_X, FLOOR + 13.7, BZ0 - IN - 0.15),
		12,
		2.2,
		0.15,
		{},
		K.PoliceBlue,
		K.PoliceBlue,
		Color3.fromRGB(70, 72, 76)
	)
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
	-- (OutLooks' "flagpole": its foot, its head, a halyard, and a flag that ripples. Kept old, a
	-- bare pole and a flat sheet.)
	local poleGrey, flagWhite = Color3.fromRGB(200, 200, 196), Color3.fromRGB(226, 226, 220)
	local flag = { field = K.PoliceBlue, stripe = flagWhite, w = 6, h = 4, y = 24 }
	if not OutLooks.flagpole(grounds, Kit.cf(b, fpx, 0.3, fpz), 28, 0.4, poleGrey, flag) then
		Parts.post(grounds, Kit.pos(b, fpx, 0.3, fpz), 28, 0.4, poleGrey, M.Metal, { Name = "Flagpole" })
		Kit.dbox(b, grounds, fpx + 0.25, fpx + 0.35, 22.3, 26.3, fpz, fpz + 6, K.PoliceBlue, M.Fabric)
		Kit.dbox(b, grounds, fpx + 0.24, fpx + 0.36, 24.0, 24.6, fpz, fpz + 6, flagWhite, M.Fabric)
	end
	Kit.spot(b, grounds, Vector3.new(fpx + 1.5, 0.6, fpz - 1.5), Vector3.new(fpx, 26, fpz + 2), 32, 25, 0.9, {
		head = Vector3.new(0.7, 0.5, 0.4),
	})
	for i = 0, 5 do
		local x = BX0 + 4 + i * ((BX1 - BX0 - 8) / 5)
		if x < GLASS_X0 - 3 or x > GLASS_X1 + 3 then -- (none in front of the lobby's glass)
			local steel = Color3.fromRGB(70, 72, 76)
			if not OutLooks.bollard(grounds, Kit.cf(b, x, 0.3, FE + 2), 3, 0.8, steel) then
				Kit.column(b, grounds, x, 0.3, FE + 2, 3, 0.8, steel, M.Metal)
			end
		end
	end
	-- (poles on the lot's edges, clear of the cars pulling out)
	for _, p in { { LX0 + 0.8, FE + 20, 1 }, { LX1 - 0.8, FE + 20, -1 }, { LX1 - 0.8, bayZ0 + 2, -1 } } do
		Kit.lampPost(b, grounds, p[1], p[2], 16, Vector3.new(p[3], 0, 0), 46, 1.7, { angle = 130, arm = 3.2 })
	end
	Kit.wallPack(b, shell, Vector3.new(BX1 + IN + 0.4, FLOOR + 8.4, BACK_Z - 1.2), Vector3.new(1, 0, 0), 30, 1.3)
	Kit.wallPack(b, shell, Vector3.new(BX0 - IN - 0.4, FLOOR + 8.4, 6), Vector3.new(-1, 0, 0), 30, 1.2)
	-- (STATION_ROOF: the back wall's, at the middle of what the ready room leaves of that wall)
	local backLamp = if STATION_ROOF then (AX1 + BX1) / 2 else -27
	Kit.wallPack(b, shell, Vector3.new(backLamp, FLOOR + 8.4, BZ1 + IN + 0.4), Vector3.new(0, 0, 1), 30, 1.2)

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

	if STATION_ROOF then
		backRoom(b, brick, plaster, roofY, roofWhite)
		roofWorks(b, roofY)
	end

	house.front = Kit.facing(b, doorX, 0.3, BZ0 - 6, doorX, BZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	return Kit.finish(b), { bays = bays, exit = exit }
end

return PoliceStation
