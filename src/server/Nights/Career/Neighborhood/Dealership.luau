-- ModuleScript → Server.Nights.Career.Neighborhood.Dealership
-- The car dealership (kind "Dealership", tier 2.5), written as Neighborhood/BurgerPlace is: a
-- landmark on LandmarkKit, on a plot of 150 × 104 at the least with a road along its front.
-- Closed for the night: dark inside, its doors locked, its signs and its lot's lamps lit. The
-- owner, 2026-12-18: "another cool place to have on the map would be like a car dealership with
-- some lots full of cars, like real life, this would be fun for players wanting to blow up lots
-- of cars", and of every new building: "some nice assets for them that aren't just simple
-- shapes", "ensure they're breakable".
--
-- THE SWITCH is Dealership.ON below. false: `build` builds nothing and answers nil (Landmarks
-- warns and goes on; `night career dealer` says so), and the town is as it was. Its plot is
-- Layout.DEALERSHIP's.
--
-- An original, plain dealership: no name, no make and no badge on it anywhere (no sign in this
-- game has lettering); its signs show a car as a plain shape. White panels over glass, one
-- colour: a band of red.
--   • The lot: one flat asphalt apron from the road to the back of the plot. Two rows of bays
--     back to back along the road (the front row's noses to the street), a way in through them,
--     and a row down the right side of the building. Posts and a low chain along the road that
--     a car knocks down, lamp posts with a line of pennants from top to top, a pylon sign, a
--     tube man and balloons at the way in.
--   • The cars are not built here. `house.carBays` lists where each stands (the lot's bays, the
--     showroom's turntables, the service bay's lift) and Career/DealerLot stands the game's own
--     cars on them at a job's start: Career/Parked's, so each is locked, picked, hot-wired, shot,
--     burnt, rammed and blown up exactly as a car on a driveway is.
--   • The building, 76 × 38 under one flat roof: the showroom behind tall glass on the front and
--     the left side (panes the game's window-breaking handles, a car goes through them), three
--     low turntables, the reception desk by the door, two sales desks, brochure stands and a
--     waiting corner; the sales manager's office behind its own locked door (his desk, the key
--     cabinet, the safe with the night's takings); and the service bay behind two roller doors:
--     a lift, tool chests, tyre racks, a bench, a compressor and oil drums (loose drums, as the
--     ones by the truck: this game has no barrel that explodes).
--   • Every wall, band and roof slab is under 60 studs long (Career/Demolish never moves a
--     longer part): the front and the back walls are built in two lengths that meet behind a
--     pier, the roof in twelve slabs.
--   • Five cameras (two on the lot), two guard routes (the showroom's floor, the lot).
-- Plot frame (LandmarkKit): local -Z faces the street; local x = LEFT is the plot's left edge
-- and local z = BACK its back edge. A deeper plot gets a wider aisle between the rows and the
-- building, a wider one more bays at the right. No state is kept between builds.

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local PropLooks = require(script.Parent.PropLooks)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local OutLooks = require(script.Parent.OutLooks)

local Dealership = {}

-- THE SWITCH (2026-12-18). false: no dealership is ever built.
Dealership.ON = true
Dealership.KIND = "Dealership"
Dealership.SIZE = Vector2.new(150, 104) -- the least plot: across, deep

local M = Parts.M
local K = Kit.C
local T = PropLooks.tools
local at, dark, pale = T.at, T.dark, T.pale
local solid, trim, rod, post = T.solid, T.trim, T.rod, T.post
local V3 = Vector3.new
local SMOOTH = M.SmoothPlastic

local FLOOR = 0.6 -- the floor above the ground
local H = 14 -- the storey's height: a showroom's
local BX0, BX1, BZ0, BZ1 = -66, 10, 13, 51 -- the outside walls' centre lines
local PART_X = -16 -- the showroom left of this wall, the service bay right of it
local OFF_Z = 39 -- the manager's office behind this wall...
local OFF_X = -48 -- ...and left of this one
local LEFT = -70 -- the plot's left edge (local x)
local BACK = 53 -- its back edge (local z)
local IN = 0.4 -- half an outside wall
local IW = 0.25 -- half an inside wall
local DOOR_X = -20 -- the front door's middle
local GLASS_TOP = 12 -- a showroom pane's head over the floor
local PITCH = 11 -- a bay, across
local ROW_D = 22.5 -- a front row's bay, deep (no pickup stands there: a pickup is 26.6 long)
local SIDE_D = 27 -- the side row's
local ENTRY0, ENTRY1 = 12, 32 -- the way in through the rows (local x)
local BAY_DOORS = { -9.5, 3.5 } -- the roller doors' middles
local BAY_DOOR_W = 11.2
local BAY_DOOR_H = 11.5
local TABLES = { { -58, 26.5 }, { -45, 26.5 }, { -32, 26.5 } } -- the turntables' middles
local TABLE_YAW = math.rad(-14) -- how a car stands on one (its nose to the glass, turned a little)
local LIFT_X, LIFT_Z = -9.5, 29 -- the lift's middle
local LIFT_UP = 3.2 -- its deck over the floor

local PANEL = Color3.fromRGB(226, 228, 230) -- the walls: white panels
local INNER = Color3.fromRGB(232, 232, 228)
local ACCENT = Color3.fromRGB(176, 40, 44) -- the one colour: a band of red
local WHITE = Color3.fromRGB(240, 240, 238)
local TILE = Color3.fromRGB(206, 208, 212) -- the showroom's floor: pale, polished
local SCREED = Color3.fromRGB(128, 128, 126) -- the service bay's
local WOOD = Color3.fromRGB(112, 82, 58)
local STEEL = Color3.fromRGB(176, 178, 182)
local ALU = Color3.fromRGB(58, 60, 64)
local INK = Color3.fromRGB(30, 32, 36)
local GLOW = Color3.fromRGB(255, 240, 220) -- a lit sign's face
local COLD = Color3.fromRGB(232, 240, 255)
local RUBBER = Color3.fromRGB(26, 26, 28)
local CHEST = Color3.fromRGB(170, 36, 36) -- a tool chest's red
local SAFETY = Color3.fromRGB(232, 180, 40)
local WATER = Color3.fromRGB(170, 210, 235)
local PENNANTS = {
	Color3.fromRGB(196, 44, 44),
	Color3.fromRGB(240, 240, 236),
	Color3.fromRGB(40, 90, 180),
	Color3.fromRGB(240, 196, 50),
}

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

local function piece(name: string, p: Instance): Model
	local m = Parts.model(name, p)
	m:SetAttribute("PropLook", "build")
	return m
end

-- Signs -------------------------------------------------------------------------------------------------------

-- A car as a plain shape `k` long, no letters: `c` its middle on the sign's face, the face -Z.
-- `ground`: the sign's own colour (the windows are cut out of the cabin). `lit`: it glows (Neon,
-- named "LightBox": Career/Brawl's daylight puts it out with the box behind it).
local function glyph(m: Instance, c: CFrame, k: number, ink: Color3, ground: Color3, lit: boolean?)
	local mat = if lit then M.Neon else SMOOTH
	local name = if lit then "LightBox" else "Sign"
	local function bar(x: number, y: number, sx: number, sy: number, color: Color3?, turn: number?, z: number?)
		local cf = at(c, x * k, y * k, z or -0.012)
		if turn then
			cf *= CFrame.Angles(0, 0, math.rad(turn))
		end
		Parts.deco(m, V3(sx * k, sy * k, 0.02), cf, color or ink, if color then SMOOTH else mat, {
			Name = if color then "Sign" else name,
		})
	end
	bar(0, -0.05, 1.0, 0.16) -- the body
	bar(-0.04, 0.1, 0.5, 0.16) -- the cabin
	bar(-0.33, 0.085, 0.2, 0.05, nil, 38) -- the rear glass's slope
	bar(0.26, 0.085, 0.2, 0.05, nil, -38) -- the windscreen's
	bar(-0.13, 0.1, 0.17, 0.09, ground, nil, -0.03)
	bar(0.07, 0.1, 0.17, 0.09, ground, nil, -0.03)
	for _, x in { -0.3, 0.3 } do
		rod(m, at(c, x * k, -0.14 * k, -0.03), 0.2 * k, 0.02, "z", ground, SMOOTH, "Sign")
		rod(m, at(c, x * k, -0.14 * k, -0.044), 0.14 * k, 0.02, "z", ink, mat, name)
	end
end

-- A lit sign's face on `cf` (its middle, the face -Z), `w` by `h`, `t` thick: the lit box, an
-- aluminium frame round it, a red field on it and the car along it, glowing.
local function signFace(m: Instance, cf: CFrame, w: number, h: number, t: number): Part
	local box = trim(m, cf, 0, 0, t / 2, w, h, t, GLOW, M.Neon, "LightBox")
	for _, y in { -(h / 2 + 0.05), h / 2 + 0.05 } do
		trim(m, cf, 0, y, t / 2, w + 0.2, 0.1, t + 0.1, ALU, M.Metal, "Frame")
	end
	for _, x in { -(w / 2 + 0.05), w / 2 + 0.05 } do
		trim(m, cf, x, 0, t / 2, 0.1, h, t + 0.1, ALU, M.Metal, "Frame")
	end
	trim(m, cf, 0, 0, -0.03, w - 0.4, h - 0.4, 0.06, ACCENT, SMOOTH, "Face")
	glyph(m, at(cf, 0, 0, -0.06), math.min((w - 0.4) * 0.8, (h - 0.4) * 2.2), GLOW, ACCENT, true)
	return box
end

-- Rows of small dark bars, as print reads from across a room (no letters): `n` rows down from
-- `cf`, the face -Z.
local function lines(m: Instance, cf: CFrame, w: number, n: number, gap: number, ink: Color3)
	local own = Parts.own(cf)
	for i = 1, n do
		local len = w * own:NextNumber(0.5, 0.95)
		trim(m, cf, -w / 2 + len / 2, -(i - 1) * gap, -0.01, len, gap * 0.4, 0.02, ink, SMOOTH, "Line")
	end
end

-- Outside -----------------------------------------------------------------------------------------------------

-- A length of the lot's chain from local `a` to `b` (on the paving): a post at each end with a
-- ball on it and a flange under it, and the chain hung between them in three runs. One Model a
-- car knocks down (Career/Ram's "Sign").
local function chain(parent: Instance, a: CFrame, b: CFrame)
	local m = piece("LotChain", parent)
	for i, cf in { a, b } do
		local p = post(m, at(cf, 0, 1.2, 0), 0.5, 2.4, WHITE, M.Metal, "ChainPost")
		if i == 1 then
			m.PrimaryPart = p
		end
		rod(m, at(cf, 0, 0.06, 0), 0.9, 0.12, "y", ALU, M.Metal, "Flange")
		rod(m, at(cf, 0, 1.7, 0), 0.54, 0.3, "y", ACCENT, SMOOTH, "Band")
		Parts.deco(m, V3(0.62, 0.62, 0.62), at(cf, 0, 2.5, 0), WHITE, M.Metal, {
			Name = "Ball",
			Shape = Enum.PartType.Ball,
		})
	end
	local pa, pb = a.Position + Vector3.new(0, 2.0, 0), b.Position + Vector3.new(0, 2.0, 0)
	local last = pa
	for i = 1, 3 do
		local f = i / 3
		local p = pa:Lerp(pb, f) - Vector3.new(0, 0.7 * 4 * f * (1 - f), 0)
		local len = (p - last).Magnitude
		Parts.deco(
			m,
			V3(len, 0.14, 0.14),
			CFrame.lookAt((last + p) / 2, p) * CFrame.Angles(0, math.pi / 2, 0),
			ALU,
			M.Metal,
			{
				Name = "Chain",
				Shape = Enum.PartType.Cylinder,
			}
		)
		last = p
	end
	Parts.breakable(m, "Sign")
end

-- A line of pennants from `a` to `b` (world), sagging `sag` in the middle: the cord in short
-- runs and a flag under each, its point down, the colours in turn. In lengths of 16 studs or
-- less, each its own Model (a blast takes a Model up to 18 across as one piece).
local function pennants(parent: Instance, a: Vector3, b: Vector3, sag: number)
	local span = (b - a).Magnitude
	local n = math.max(2, math.floor(span / 2.2 + 0.5))
	local per = math.max(1, math.floor(16 / (span / n)))
	local function point(i: number): Vector3
		local f = i / n
		return a:Lerp(b, f) - Vector3.new(0, sag * 4 * f * (1 - f), 0)
	end
	local m: Model? = nil
	for i = 1, n do
		if (i - 1) % per == 0 then
			m = piece("Pennants", parent)
		end
		local p0, p1 = point(i - 1), point(i)
		local mid = (p0 + p1) / 2
		local len = (p1 - p0).Magnitude
		local run = CFrame.lookAt(mid, p1)
		local cord = Parts.deco(m :: Model, V3(len, 0.07, 0.07), run * CFrame.Angles(0, math.pi / 2, 0), INK, SMOOTH, {
			Name = "Cord",
			Shape = Enum.PartType.Cylinder,
		})
		if (i - 1) % per == 0 then
			(m :: Model).PrimaryPart = cord
		end
		local color = PENNANTS[(i - 1) % #PENNANTS + 1]
		local w, h = math.min(1.5, len * 0.8), 1.7
		for _, back in { false, true } do
			local f = if back then CFrame.lookAt(mid, p0) else run
			Parts.wedge(
				m :: Model,
				V3(0.04, h, w / 2),
				f * CFrame.new(0, -h / 2 - 0.03, -w / 4) * CFrame.Angles(0, 0, math.pi),
				color,
				M.Fabric,
				{ Name = "Pennant", CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
			)
		end
	end
end

-- A bunch of balloons tied at `cf` (a post's top): three on their strings, leaning apart.
local function balloons(parent: Instance, cf: CFrame, colors: { Color3 })
	local m = piece("Balloons", parent)
	for i, color in colors do
		local lean = cf * CFrame.Angles(0, (i - 1) * math.rad(120) + 0.4, 0) * CFrame.Angles(math.rad(13 + i * 3), 0, 0)
		local up = 4.2 + i * 0.5
		local s = rod(m, at(lean, 0, up / 2, 0), 0.04, up, "y", WHITE, SMOOTH, "String")
		if i == 1 then
			m.PrimaryPart = s
		end
		Parts.deco(m, V3(1.5, 1.8, 1.5), at(lean, 0, up + 0.85, 0), color, SMOOTH, {
			Name = "Balloon",
			Shape = Enum.PartType.Ball,
			Reflectance = 0.12,
		})
		rod(m, at(lean, 0, up - 0.03, 0), 0.18, 0.14, "y", dark(color, 0.2), SMOOTH, "Knot")
	end
end

-- The tube man on `cf` (the paving), its face -Z: a blower in its cage, the tube up from it in
-- three lengths that lean (one arm up, one out), a fringe on its head and on its hands, two
-- eyes and a mouth. Still: this game's wind moves nothing. One Model a car knocks down.
local function tubeMan(parent: Instance, cf: CFrame, color: Color3)
	local m = piece("TubeMan", parent)
	m.PrimaryPart = solid(m, cf, 0, 0.7, 0, 2.2, 1.4, 2.2, ALU, M.Metal, "Blower")
	for _, s in { -1, 1 } do
		trim(m, cf, s * 1.11, 0.7, 0, 0.03, 1.0, 1.6, INK, M.DiamondPlate, "Grille")
		rod(m, at(cf, s * 0.8, 0.12, -1.0), 0.5, 0.24, "x", RUBBER, SMOOTH, "Wheel")
	end
	rod(m, at(cf, 0, 1.5, 0), 1.9, 0.24, "y", dark(color, 0.3), SMOOTH, "Collar")
	local body = at(cf, 0, 1.6, 0)
	local leans = { { 5, 4.2 }, { -9, 4.0 }, { 14, 3.6 } }
	for i, l in leans do
		body *= CFrame.Angles(0, 0, math.rad(l[1]))
		rod(m, at(body, 0, l[2] / 2, 0), 1.7 - i * 0.1, l[2], "y", color, M.Fabric, "Tube")
		if i == 2 then
			-- (the arms, from the shoulders)
			for _, s in { -1, 1 } do
				local arm = at(body, s * 0.7, l[2] - 0.6, 0)
					* CFrame.Angles(0, 0, math.rad(if s == 1 then -62 else 128))
				rod(m, at(arm, 0, 1.9, 0), 0.7, 3.8, "y", color, M.Fabric, "Arm")
				for k = -1, 1 do
					rod(
						m,
						at(arm, k * 0.2, 4.1, 0) * CFrame.Angles(0, 0, math.rad(k * 16)),
						0.12,
						0.9,
						"y",
						pale(color, 0.3),
						M.Fabric,
						"Fringe"
					)
				end
			end
		end
		body = at(body, 0, l[2], 0)
	end
	local face = at(body, 0, -1.4, -0.76)
	for _, s in { -1, 1 } do
		rod(m, at(face, s * 0.3, 0.4, 0), 0.34, 0.04, "z", WHITE, SMOOTH, "Eye")
		rod(m, at(face, s * 0.3, 0.38, -0.02), 0.16, 0.04, "z", INK, SMOOTH, "Pupil")
	end
	trim(m, face, 0, -0.2, 0, 0.7, 0.14, 0.04, INK, SMOOTH, "Mouth")
	for k = -2, 2 do
		rod(
			m,
			at(body, k * 0.26, 0.5, 0) * CFrame.Angles(0, 0, math.rad(k * -13)),
			0.14,
			1.1,
			"y",
			pale(color, 0.3),
			M.Fabric,
			"Fringe"
		)
	end
	Parts.breakable(m, "Sign")
end

-- The pylon sign by the way in on `cf` (the paving), its faces -Z and +Z: a concrete base, two
-- legs, a tall lit cabinet with the car on both faces, a red cap, and under it a smaller board
-- of printed lines. One rigid piece to a blast.
local function pylon(parent: Instance, cf: CFrame)
	local m = piece("PylonSign", parent)
	solid(m, cf, 0, 0.5, 0, 5.2, 1.0, 1.8, K.Concrete, M.Concrete, "SignBase")
	for _, s in { -1, 1 } do
		solid(m, cf, s * 1.9, 9.0, 0, 0.6, 16, 0.6, ALU, M.Metal, "SignLeg")
		trim(m, cf, s * 1.9, 1.1, 0, 1.0, 0.2, 1.0, ALU, M.Metal, "LegPlate")
	end
	m.PrimaryPart = solid(m, cf, 0, 19.5, 0, 8.4, 5.0, 1.0, WHITE, M.Metal, "SignCabinet")
	trim(m, cf, 0, 22.2, 0, 8.8, 0.5, 1.3, ACCENT, M.Metal, "Cap")
	solid(m, cf, 0, 14.6, 0, 6.0, 2.6, 0.5, WHITE, M.Metal, "Board")
	for _, turn in { 0, math.pi } do
		local face = cf * CFrame.Angles(0, turn, 0)
		signFace(m, at(face, 0, 19.5, -0.55), 7.6, 4.2, 0.05)
		trim(m, face, 0, 14.6, -0.26, 5.6, 2.2, 0.03, PANEL, SMOOTH, "Print")
		trim(m, face, 0, 15.4, -0.28, 5.2, 0.3, 0.02, ACCENT, SMOOTH, "Sign")
		lines(m, at(face, 0, 14.8, -0.28), 4.8, 3, 0.4, INK)
	end
end

-- The lot: the paving, the bays and their paint, the chain along the road, the lamps and the
-- pennants, the pylon, the tube man. Fills `bays` (the cars' places: Career/DealerLot).
local function lot(b: Kit.B, XR: number, FE: number, roadEdge: number, bays: { any })
	local grounds = b.grounds
	local XL, BE = LEFT, BACK
	Kit.paint(b, XL + 1, FE + 1, XR - 1, BE - 1, M.Concrete)
	Kit.slab(b, grounds, XL, XR, FE, BE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Forecourt" })
	if roadEdge < FE - 0.5 then
		Kit.slab(b, grounds, ENTRY0 - 4, ENTRY1 + 4, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, {
			Name = "Apron",
		})
	end
	-- The walks: along the showroom's front and down its left side.
	local walk = { Name = "Walk" }
	Kit.slab(b, grounds, BX0 - 2.6, PART_X, BZ0 - 2.6, BZ0 - IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, walk)
	Kit.slab(b, grounds, BX0 - 2.6, BX0 - IN, BZ0 - IN, BZ1 + IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, walk)

	-- The two rows along the road, back to back: the front row's noses to the street.
	local za = FE + 1.5 + ROW_D / 2
	local zb = za + ROW_D + 0.5
	local mid = (za + zb) / 2
	local xs: { number } = {}
	local x = XL + 3
	while x + PITCH <= ENTRY0 + 0.01 do
		table.insert(xs, x + PITCH / 2)
		x += PITCH
	end
	local leftEnd = x
	x = ENTRY1
	while x + PITCH <= XR - 3 + 0.01 do
		table.insert(xs, x + PITCH / 2)
		x += PITCH
	end
	local rightEnd = x
	for i, cx in xs do
		table.insert(bays, { cf = Kit.cf(b, cx, 0.2, za, 0), row = "A", n = i, where = "lot" })
		table.insert(bays, { cf = Kit.cf(b, cx, 0.2, zb, math.pi), row = "B", n = i, where = "lot" })
		Kit.stripe(b, grounds, cx - PITCH / 2 - 0.15, cx - PITCH / 2 + 0.15, za - ROW_D / 2, zb + ROW_D / 2, 0.2)
	end
	for _, e in { leftEnd, rightEnd } do
		Kit.stripe(b, grounds, e - 0.15, e + 0.15, za - ROW_D / 2, zb + ROW_D / 2, 0.2)
	end
	Kit.stripe(b, grounds, XL + 3, leftEnd, mid - 0.15, mid + 0.15, 0.2)
	Kit.stripe(b, grounds, ENTRY1, rightEnd, mid - 0.15, mid + 0.15, 0.2)
	-- The row down the right side of the building, noses to the aisle (the long ones stand here).
	local zs = BE - 2 - SIDE_D / 2
	local n = math.floor((XR - 3 - (BX1 + 4.5)) / PITCH)
	local sx = XR - 3 - n * PITCH
	for i = 1, n do
		local cx = sx + (i - 0.5) * PITCH
		table.insert(bays, { cf = Kit.cf(b, cx, 0.2, zs, 0), row = "S", n = i, where = "lot", long = true })
		Kit.stripe(b, grounds, cx - PITCH / 2 - 0.15, cx - PITCH / 2 + 0.15, zs - SIDE_D / 2, BE - 2, 0.2)
		OutLooks.wheelStop(grounds, Kit.cf(b, cx, 0.2, BE - 2.6), 5)
	end
	Kit.stripe(b, grounds, XR - 3 - 0.15, XR - 3 + 0.15, zs - SIDE_D / 2, BE - 2, 0.2)

	-- The chain along the road, a length a bay, open at the way in.
	local cz = FE + 0.6
	for _, cx in xs do
		chain(grounds, Kit.cf(b, cx - PITCH / 2 + 0.6, 0.2, cz), Kit.cf(b, cx + PITCH / 2 - 0.6, 0.2, cz))
	end

	-- Lamp posts on the line between the rows and at the way in, and the pennants from top to
	-- top (hung under the lamps' arms).
	local tops: { Vector3 } = {}
	local posts = { XL + 3, XL + 3 + 3 * PITCH, leftEnd, ENTRY1, ENTRY1 + 2 * PITCH, rightEnd }
	for i, px in posts do
		if i > 1 and px - posts[i - 1] < 4 then
			continue
		end
		Kit.lampPost(b, grounds, px, mid, 20, V3(0, 0, if i % 2 == 0 then 1 else -1), 46, 1.9, { angle = 130 })
		table.insert(tops, Kit.pos(b, px, 18.6, mid))
	end
	for i = 2, #tops do
		pennants(grounds, tops[i - 1], tops[i], math.min(3.2, (tops[i] - tops[i - 1]).Magnitude * 0.09))
	end
	-- Over the side row: a lamp at each end of it, a line of pennants between.
	local s0 = Kit.pos(b, sx - 0.4, 18.6, zs - SIDE_D / 2 - 1)
	local s1 = Kit.pos(b, XR - 3, 18.6, zs - SIDE_D / 2 - 1)
	Kit.lampPost(b, grounds, sx - 0.4, zs - SIDE_D / 2 - 1, 20, V3(1, 0, 1), 46, 1.9, { angle = 130 })
	Kit.lampPost(b, grounds, XR - 3, zs - SIDE_D / 2 - 1, 20, V3(-1, 0, 1), 46, 1.9, { angle = 130 })
	pennants(grounds, s0, s1, math.min(3.2, (s1 - s0).Magnitude * 0.09))

	-- At the way in: the pylon on its left, the tube man on its right, balloons on the two
	-- nearest chain posts.
	pylon(grounds, Kit.cf(b, ENTRY0 - 1, 0.2, FE + 4.2, math.pi / 2))
	tubeMan(grounds, Kit.cf(b, ENTRY1 - 1.6, 0.2, FE + 3), ACCENT)
	balloons(grounds, Kit.cf(b, leftEnd - 0.6, 2.7, cz), { PENNANTS[1], PENNANTS[2], PENNANTS[4] })
	balloons(grounds, Kit.cf(b, ENTRY1 + 0.6, 2.7, cz), { PENNANTS[3], PENNANTS[2], PENNANTS[1] })

	-- Behind the service bay: the dumpster on its pad, worn tyres stacked by the back door.
	local green = Color3.fromRGB(46, 84, 62)
	if not OutLooks.dumpster(grounds, Kit.cf(b, BX1 + 2.4, 0.2, BZ1 - 5, -math.pi / 2), 6, 3, 4.17, green) then
		Kit.box(b, grounds, BX1 + 0.9, BX1 + 3.9, 0.2, 4.4, BZ1 - 8, BZ1 - 2, green, M.Metal, { Name = "Dumpster" })
	end
	-- By the door: two planters.
	local pot = Color3.fromRGB(96, 92, 86)
	for _, px in { DOOR_X - 3.6, DOOR_X + 3.6 } do
		if not OutLooks.planter(grounds, Kit.cf(b, px, 0.5, BZ0 - 1.5), 1.6, 1.8, 1.8, pot, K.Hedge) then
			Kit.box(b, grounds, px - 0.8, px + 0.8, 0.5, 2.3, BZ0 - 2.3, BZ0 - 0.7, pot, M.Concrete, {
				Name = "Planter",
			})
		end
	end
end

-- The building --------------------------------------------------------------------------------------------------

-- A roller door in the opening `info` (Kit.wall's): five ribbed steel sections one over the
-- other (each a part of the building's own: a blast or a car takes them one by one), a row of
-- small lights in the fourth, a lift handle and the lock at the foot.
local function rollerDoor(b: Kit.B, info: Kit.OpeningInfo)
	local shell = b.shell
	local n = 5
	local sh = info.h / n
	local face = info.cf * CFrame.new(0, -info.h / 2, 0)
	local out = if info.cf.LookVector:Dot(info.outward) > 0 then -1 else 1 -- (the face's z that looks out)
	for i = 1, n do
		local y = (i - 0.5) * sh
		Parts.part(shell, V3(info.w, sh - 0.04, 0.3), at(face, 0, y, 0), WHITE, M.Metal, { Name = "RollerDoor" })
		for k = 1, 2 do
			Parts.deco(
				shell,
				V3(info.w - 0.2, 0.08, 0.06),
				at(face, 0, y + (k - 1.5) * sh * 0.45, out * 0.17),
				dark(WHITE, 0.14),
				M.Metal,
				{ Name = "Rib" }
			)
		end
		if i == 4 then
			for k = -2, 2 do
				Parts.deco(
					shell,
					V3(1.3, sh * 0.42, 0.34),
					at(face, k * 2.0, y, 0),
					Color3.fromRGB(70, 96, 120),
					M.Glass,
					{
						Name = "DoorLight",
						Transparency = 0.35,
					}
				)
			end
		end
	end
	Parts.deco(shell, V3(1.4, 0.16, 0.2), at(face, 0, 0.9, out * 0.25), ALU, M.Metal, { Name = "DoorHandle" })
	Parts.deco(shell, V3(0.3, 0.4, 0.12), at(face, info.w / 2 - 0.6, 0.5, out * 0.2), ALU, M.Metal, {
		Name = "DoorLock",
	})
	Parts.deco(shell, V3(info.w + 0.3, 0.12, 0.5), at(face, 0, 0.02, 0), RUBBER, SMOOTH, { Name = "DoorSeal" })
end

-- The walls, the roof and what's on them.
local function walls(b: Kit.B)
	local shell = b.shell
	Kit.box(b, shell, BX0 - IN, BX1 + IN, -0.8, FLOOR - 0.2, BZ0 - IN, BZ1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	Kit.box(b, shell, BX0 - IN, PART_X, FLOOR - 0.2, FLOOR, BZ0 - IN, BZ1 + IN, TILE, SMOOTH, {
		Name = "Floor",
		Reflectance = 0.12,
	})
	Kit.box(b, shell, PART_X, BX1 + IN, FLOOR - 0.2, FLOOR, BZ0 - IN, BZ1 + IN, SCREED, M.Concrete, { Name = "Floor" })
	b.model.PrimaryPart = shell:FindFirstChild("Foundation") :: BasePart
	local function glass(c: number, w: number): Kit.Op
		return { c = c, w = w, kind = "store", bottom = 0.05, top = GLASS_TOP }
	end
	local function high(c: number, w: number): Kit.Op
		return { c = c, w = w, kind = "window", bottom = 8, top = 11.4 }
	end
	local function ext(a: Vector2, bb: Vector2, out: number, ops: { Kit.Op }, onOpening: any?)
		Kit.wall(b, {
			a = a,
			b = bb,
			y0 = FLOOR,
			h = H,
			floor = 0,
			ext = true,
			out = out,
			color = PANEL,
			mat = M.Metal,
			inColor = INNER,
			ops = ops,
			onOpening = onOpening,
		})
	end
	-- The front: the showroom's glass and its door, then the service bay's two roller doors.
	local front: { Kit.Op } = {}
	for i = 0, 5 do
		table.insert(front, glass(-61.95 + i * 6.95, 6.5))
	end
	table.insert(front, {
		c = DOOR_X,
		w = 4.6,
		kind = "door",
		style = "glass",
		doorKind = "Front",
		key = Kit.KEY,
		label = "Showroom door",
	})
	ext(V(BX0, BZ0), V(PART_X, BZ0), -1, front)
	ext(V(PART_X, BZ0), V(BX1, BZ0), -1, {
		{ c = BAY_DOORS[1], w = BAY_DOOR_W, kind = "gap", bottom = 0, top = BAY_DOOR_H, sill = false },
		{ c = BAY_DOORS[2], w = BAY_DOOR_W, kind = "gap", bottom = 0, top = BAY_DOOR_H, sill = false },
	}, function(_op: Kit.Op, info: Kit.OpeningInfo)
		rollerDoor(b, info)
	end)
	-- The back, in two lengths: high windows, the service bay's steel door.
	ext(V(BX0, BZ1), V(-28, BZ1), 1, { high(-57, 4), high(-40, 4) })
	ext(V(-28, BZ1), V(BX1, BZ1), 1, {
		high(-22, 4),
		high(-8, 4),
		{
			c = 5,
			w = 3.6,
			kind = "door",
			doorKind = "Back",
			key = Kit.KEY,
			label = "Service door",
			leaf = Color3.fromRGB(110, 114, 118),
			leafMaterial = M.Metal,
		},
	})
	-- The left side: glass along the showroom, the office's window. The right: high windows.
	ext(V(BX0, BZ0), V(BX0, BZ1), -1, {
		glass(17.6, 6.4),
		glass(24.5, 6.4),
		glass(31.4, 6.4),
		{ c = 45, w = 4, kind = "window", bottom = 3.4, top = 8 },
	})
	ext(V(BX1, BZ0), V(BX1, BZ1), 1, { high(20, 5), high(32, 5), high(44, 5) })
	-- Inside: the wall between the showroom and the service bay (a window to watch the work
	-- through, a door); the manager's office (a window onto the floor, its locked door).
	Kit.wall(b, {
		a = V(PART_X, BZ0),
		b = V(PART_X, BZ1),
		y0 = FLOOR,
		h = H,
		floor = 0,
		inset = IN,
		color = INNER,
		ops = {
			{ c = 27, w = 9, kind = "window", bottom = 3, top = 8, sill = false },
			{ c = 45.5, w = 3.6, kind = "door", doorKind = "Inner", label = "Service bay", swing = 1, inside = 1 },
		},
	})
	Kit.wall(b, {
		a = V(BX0 + IN, OFF_Z),
		b = V(OFF_X + IW, OFF_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		color = INNER,
		ops = { { c = -58, w = 8, kind = "window", bottom = 3, top = 8, sill = false } },
	})
	Kit.wall(b, {
		a = V(OFF_X, OFF_Z + IW),
		b = V(OFF_X, BZ1 - IN),
		y0 = FLOOR,
		h = H,
		floor = 0,
		color = INNER,
		ops = {
			{
				c = 44,
				w = 3.6,
				kind = "door",
				doorKind = "Inner",
				key = Kit.KEY,
				label = "Manager's office",
				swing = -1,
				inside = -1,
			},
		},
	})
	-- Piers where the two lengths of the front and of the back meet, and at the corners.
	for _, p in { { PART_X, BZ0 - IN - 0.12 }, { -28, BZ1 + IN + 0.12 }, { -28, BZ1 - IN - 0.12 } } do
		Kit.dbox(b, shell, p[1] - 0.5, p[1] + 0.5, FLOOR - 0.2, FLOOR + H, p[2] - 0.12, p[2] + 0.12, PANEL, M.Metal, {
			Name = "Pier",
		})
	end
	-- The roof in twelve slabs (none over 60 studs: Career/Demolish), each a car is put down
	-- through (CarIgnore: FreeCar looks for the floor under a new car from 40 studs up), its
	-- parapet, and the red band along the front and the left side.
	local roofY = FLOOR + H + 0.6
	local nx, nz = 4, 3
	local rw, rd = (BX1 - BX0 + 2 * IN) / nx, (BZ1 - BZ0 + 2 * IN) / nz
	for i = 0, nx - 1 do
		local x0 = BX0 - IN + i * rw
		for j = 0, nz - 1 do
			local z0 = BZ0 - IN + j * rd
			Kit.box(b, shell, x0, x0 + rw, FLOOR + H, roofY, z0, z0 + rd, INNER, SMOOTH, { Name = "Roof" })
				:SetAttribute("CarIgnore", true)
		end
		Kit.dbox(b, shell, x0, x0 + rw, roofY, roofY + 1.2, BZ0 - IN, BZ0, PANEL, M.Metal, { Name = "Parapet" })
		Kit.dbox(b, shell, x0, x0 + rw, roofY, roofY + 1.2, BZ1, BZ1 + IN, PANEL, M.Metal, { Name = "Parapet" })
		Kit.dbox(
			b,
			shell,
			x0,
			x0 + rw,
			FLOOR + GLASS_TOP + 0.5,
			roofY + 1.2,
			BZ0 - IN - 0.1,
			BZ0 - IN,
			ACCENT,
			SMOOTH,
			{
				Name = "Band",
			}
		)
	end
	for j = 0, nz - 1 do
		local z0 = BZ0 + j * (BZ1 - BZ0) / nz
		local z1 = z0 + (BZ1 - BZ0) / nz
		Kit.dbox(b, shell, BX0 - IN, BX0, roofY, roofY + 1.2, z0, z1, PANEL, M.Metal, { Name = "Parapet" })
		Kit.dbox(b, shell, BX1, BX1 + IN, roofY, roofY + 1.2, z0, z1, PANEL, M.Metal, { Name = "Parapet" })
		Kit.dbox(b, shell, BX0 - IN - 0.1, BX0 - IN, FLOOR + GLASS_TOP + 0.5, roofY + 1.2, z0, z1, ACCENT, SMOOTH, {
			Name = "Band",
		})
	end
	-- A canopy over the door on two rods, the sign on the roof's front edge, one on the left wall.
	Kit.box(b, shell, DOOR_X - 4, DOOR_X + 4, FLOOR + 9.2, FLOOR + 9.5, BZ0 - 3.6, BZ0 - IN, WHITE, M.Metal, {
		Name = "Canopy",
	})
	Kit.dbox(b, shell, DOOR_X - 4, DOOR_X + 4, FLOOR + 8.9, FLOOR + 9.5, BZ0 - 3.7, BZ0 - 3.6, ACCENT, M.Metal)
	for _, s in { -1, 1 } do
		local a = Kit.pos(b, DOOR_X + s * 3.6, FLOOR + 9.5, BZ0 - 3.3)
		local c = Kit.pos(b, DOOR_X + s * 3.6, FLOOR + 12.4, BZ0 - IN)
		Parts.deco(
			shell,
			V3((c - a).Magnitude, 0.1, 0.1),
			CFrame.lookAt((a + c) / 2, c) * CFrame.Angles(0, math.pi / 2, 0),
			ALU,
			M.Metal,
			{ Name = "CanopyRod", Shape = Enum.PartType.Cylinder }
		)
	end
	local sign = piece("RoofSign", shell)
	sign.PrimaryPart = signFace(sign, Kit.cf(b, -41, roofY + 3.2, BZ0 - 0.2), 14, 3.6, 0.5)
	for _, sx in { -46.5, -35.5 } do
		trim(sign, Kit.cf(b, sx, roofY + 0.7, BZ0 + 0.05), 0, 0, 0, 0.3, 1.5, 0.3, ALU, M.Metal, "Standoff")
	end
	local side = piece("WallSign", shell)
	side.PrimaryPart =
		signFace(side, Kit.cf(b, BX0 - IN, FLOOR + 10, 44, math.pi / 2) * CFrame.new(0, 0, -0.3), 6, 2.6, 0.3)
	-- On the roof and the walls: the condenser, the service bay's exhausts, the meter; a lamp
	-- over the door, over each roller door and over the back door.
	OutLooks.condenser(shell, Kit.cf(b, -30, roofY, 44), 4.6, 3.2, 2.4)
	OutLooks.roofVent(shell, Kit.cf(b, -4, roofY, 40), 1.6, 2.6)
	OutLooks.roofVent(shell, Kit.cf(b, 4, roofY, 24), 1.0, 1.8)
	OutLooks.meter(shell, Kit.cf(b, BX1 + IN, FLOOR + 4.6, 26, -math.pi / 2), 7.2, 4.2)
	Kit.spot(b, shell, V3(DOOR_X, FLOOR + 9.1, BZ0 - 2.0), V3(DOOR_X, 0, BZ0 - 3), 20, 120, 1.0, {
		head = V3(1.0, 1.0, 0.2),
		color = GLOW,
		headColor = GLOW,
	})
	for _, dx in BAY_DOORS do
		Kit.wallPack(b, shell, V3(dx, FLOOR + 12.6, BZ0 - IN - 0.4), V3(0, 0, -1), 30, 1.3)
	end
	Kit.wallPack(b, shell, V3(5, FLOOR + 9, BZ1 + IN + 0.4), V3(0, 0, 1), 26, 1.2)
	Kit.wallPack(b, shell, V3(BX1 + IN + 0.4, FLOOR + 12, 32), V3(1, 0, 0), 34, 1.4)
end

-- The showroom ---------------------------------------------------------------------------------------------------

-- A turntable `dia` across on `cf` (the floor), `h` high: the deck a car's wheels stand on
-- (it collides), a bright rim, a dark skirt, a ring of small lights let into the floor round
-- it and four quarter marks. Returns the middle of its top.
local function turntable(parent: Instance, cf: CFrame, dia: number, h: number): CFrame
	local m = piece("Turntable", parent)
	m.PrimaryPart = post(m, at(cf, 0, h / 2, 0), dia, h, Color3.fromRGB(64, 66, 72), M.DiamondPlate, "Deck")
	rod(m, at(cf, 0, h - 0.02, 0), dia + 0.3, 0.1, "y", STEEL, M.Metal, "Rim")
	rod(m, at(cf, 0, 0.05, 0), dia + 0.5, 0.1, "y", INK, SMOOTH, "Skirt")
	rod(m, at(cf, 0, h + 0.006, 0), dia * 0.3, 0.012, "y", ACCENT, SMOOTH, "Hub")
	for i = 0, 11 do
		local a = i * math.pi / 6
		local c = cf * CFrame.Angles(0, a, 0)
		rod(m, at(c, 0, 0.02, dia / 2 + 0.7), 0.3, 0.04, "y", GLOW, M.Neon, "Light")
		if i % 3 == 0 then
			trim(m, c, 0, h + 0.006, dia / 2 - 0.9, 0.2, 0.012, 1.4, WHITE, SMOOTH, "Mark")
		end
	end
	return at(cf, 0, h, 0)
end

-- A price stand on `cf`, its face -Z: a printed board on a slim post with a weighted foot.
local function priceStand(parent: Instance, cf: CFrame)
	local m = piece("PriceStand", parent)
	m.PrimaryPart = post(m, at(cf, 0, 1.6, 0), 0.14, 3.2, STEEL, M.Metal, "Post")
	rod(m, at(cf, 0, 0.05, 0), 1.1, 0.1, "y", ALU, M.Metal, "Foot")
	local face = at(cf, 0, 3.5, 0) * CFrame.Angles(math.rad(-14), 0, 0)
	trim(m, face, 0, 0, 0.03, 1.5, 1.9, 0.06, ALU, M.Metal, "Frame")
	trim(m, face, 0, 0, -0.005, 1.36, 1.76, 0.02, WHITE, SMOOTH, "Print")
	trim(m, face, 0, 0.62, -0.02, 1.2, 0.3, 0.02, ACCENT, SMOOTH, "Sign")
	lines(m, at(face, 0, 0.2, -0.02), 1.1, 5, 0.22, INK)
end

-- An office chair on `cf`, facing -Z: a padded seat and back on a gas column, a five-star base
-- with castors, two arms. The seat and the back collide; the base is trim.
local function chair(parent: Instance, cf: CFrame, color: Color3)
	local m = piece("Chair", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.7, 0, 1.7, 0.3, 1.6, color, M.Fabric, "Seat")
	rod(m, at(cf, 0, 1.7, -0.8), 0.3, 1.7, "x", color, M.Fabric, "SeatRoll")
	solid(m, cf, 0, 3.1, 0.82, 1.6, 1.9, 0.22, color, M.Fabric, "Back")
	rod(m, at(cf, 0, 4.05, 0.82), 0.22, 1.6, "x", color, M.Fabric, "BackRoll")
	trim(m, cf, 0, 2.0, 0.86, 0.3, 0.9, 0.1, INK, SMOOTH, "Spine")
	rod(m, at(cf, 0, 0.95, 0), 0.22, 1.3, "y", STEEL, M.Metal, "Column")
	for i = 0, 4 do
		local leg = cf * CFrame.Angles(0, i * math.rad(72), 0)
		trim(m, leg, 0, 0.3, 0.55, 0.16, 0.12, 1.1, INK, SMOOTH, "Star")
		rod(m, at(leg, 0, 0.13, 1.05), 0.26, 0.14, "x", RUBBER, SMOOTH, "Castor")
	end
	for _, s in { -1, 1 } do
		trim(m, cf, s * 0.9, 2.2, 0.2, 0.1, 0.7, 0.1, INK, SMOOTH, "ArmPost")
		trim(m, cf, s * 0.9, 2.6, 0.0, 0.2, 0.1, 1.0, INK, SMOOTH, "Arm")
	end
end

-- A sales desk `w` wide on `cf`, the customer at -Z and the seller at +Z: a top on two panel
-- ends with a modesty panel, a drawer pedestal, a monitor on its stand with a keyboard and a
-- mouse, a tray of papers, a pen pot. The top, the ends and the pedestal collide. Returns the
-- places loot goes (the top, the customer's side).
local function salesDesk(parent: Instance, cf: CFrame, w: number): { CFrame }
	local m = piece("SalesDesk", parent)
	local top = 2.9
	m.PrimaryPart = solid(m, cf, 0, top - 0.08, 0, w, 0.16, 3.0, WOOD, M.Wood, "Desk")
	for _, s in { -1, 1 } do
		rod(m, at(cf, 0, top - 0.08, s * 1.5), 0.16, w, "x", WOOD, M.Wood, "Nose")
		solid(m, cf, s * (w / 2 - 0.1), (top - 0.16) / 2, 0, 0.2, top - 0.16, 2.7, WHITE, SMOOTH, "End")
	end
	trim(m, cf, 0, 1.7, -1.1, w - 0.4, 1.9, 0.1, WHITE, SMOOTH, "Modesty")
	solid(m, cf, w / 2 - 1.2, 1.3, 0.4, 1.6, 2.5, 1.9, WHITE, SMOOTH, "Pedestal")
	for i = 0, 2 do
		trim(m, cf, w / 2 - 1.2, 0.6 + i * 0.8, 1.36, 1.44, 0.7, 0.03, pale(STEEL, 0.4), SMOOTH, "Drawer")
		rod(m, at(cf, w / 2 - 1.2, 0.85 + i * 0.8, 1.4), 0.07, 0.7, "x", STEEL, M.Metal, "Pull")
	end
	local c = at(cf, -0.6, top, 0.3)
	rod(m, at(c, 0, 0.03, 0.3), 0.9, 0.06, "y", INK, SMOOTH, "MonitorFoot")
	trim(m, c, 0, 0.5, 0.36, 0.16, 0.9, 0.1, INK, SMOOTH, "MonitorNeck")
	trim(m, c, 0, 1.3, 0.3, 2.4, 1.4, 0.1, INK, SMOOTH, "Monitor")
	trim(m, c, 0, 1.3, 0.36, 2.2, 1.2, 0.02, Color3.fromRGB(70, 96, 120), M.Neon, "Screen")
	trim(m, c, 0, 0.04, 1.0, 1.7, 0.07, 0.6, INK, SMOOTH, "Keyboard")
	trim(m, c, 1.3, 0.04, 1.0, 0.26, 0.08, 0.4, INK, SMOOTH, "Mouse")
	local tray = at(cf, -w / 2 + 1.2, top, -0.5)
	trim(m, tray, 0, 0.06, 0, 1.1, 0.12, 1.5, INK, SMOOTH, "Tray")
	trim(m, tray, 0, 0.14, 0, 0.95, 0.05, 1.35, WHITE, SMOOTH, "Papers")
	rod(m, at(cf, w / 2 - 0.5, top + 0.25, -0.9), 0.3, 0.5, "y", ACCENT, SMOOTH, "PenPot")
	for i = -1, 1 do
		rod(
			m,
			at(cf, w / 2 - 0.5 + i * 0.07, top + 0.62, -0.9) * CFrame.Angles(0, 0, math.rad(i * 9)),
			0.04,
			0.5,
			"y",
			if i == 0 then INK else Color3.fromRGB(40, 90, 180),
			SMOOTH,
			"Pen"
		)
	end
	return { at(cf, 0.9, top, -0.7), at(cf, -1.6, top, 0.9) }
end

-- A brochure stand on `cf`, its face -Z: a slim cabinet leaning back on a foot, four tiers of
-- pockets with the leaflets standing in them, a header.
local function brochures(parent: Instance, cf: CFrame)
	local m = piece("BrochureStand", parent)
	m.PrimaryPart = solid(m, cf, 0, 2.5, 0.2, 2.6, 5.0, 0.3, ALU, M.Metal, "Stand")
	solid(m, cf, 0, 0.1, 0, 2.8, 0.2, 1.4, ALU, M.Metal, "Foot")
	trim(m, cf, 0, 4.7, 0.02, 2.4, 0.5, 0.06, ACCENT, SMOOTH, "Header")
	glyph(m, at(cf, 0, 4.7, -0.02), 1.6, WHITE, ACCENT)
	local own = Parts.own(cf)
	for tier = 0, 3 do
		local y = 0.7 + tier * 0.95
		trim(m, cf, 0, y, -0.12, 2.4, 0.1, 0.5, STEEL, M.Metal, "Pocket")
		trim(m, cf, 0, y + 0.22, -0.36, 2.4, 0.34, 0.03, STEEL, M.Metal, "PocketLip")
		for i = -1, 1 do
			local color = PENNANTS[own:NextInteger(1, #PENNANTS)]
			local leaf = at(cf, i * 0.78, y + 0.45, -0.14) * CFrame.Angles(math.rad(-8), 0, 0)
			trim(m, leaf, 0, 0, 0, 0.64, 0.84, 0.08, WHITE, SMOOTH, "Leaflet")
			trim(m, leaf, 0, 0.2, -0.045, 0.6, 0.36, 0.012, color, SMOOTH, "LeafletCover")
		end
	end
end

-- The key cabinet on `cf` (the wall, its face -Z): a steel box with its door stood open, rows
-- of hooks and a key on most with a coloured tag.
local function keyCabinet(parent: Instance, cf: CFrame)
	local m = piece("KeyCabinet", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.12, 3.2, 3.8, 0.24, STEEL, M.Metal, "KeyCabinet")
	trim(m, cf, 0, 0, -0.245, 3.0, 3.6, 0.02, Color3.fromRGB(70, 74, 80), SMOOTH, "Felt")
	local door = at(cf, 1.6, 0, -0.24) * CFrame.Angles(0, math.rad(-105), 0)
	trim(m, door, 1.6, 0, 0, 3.2, 3.8, 0.06, STEEL, M.Metal, "CabinetDoor")
	trim(m, door, 2.9, 0, -0.06, 0.12, 0.3, 0.08, INK, SMOOTH, "Lock")
	local own = Parts.own(cf)
	for row = 0, 3 do
		local y = 1.3 - row * 0.85
		trim(m, cf, 0, y + 0.18, -0.27, 2.8, 0.06, 0.04, ALU, M.Metal, "HookRail")
		for i = 0, 6 do
			local x = -1.2 + i * 0.4
			rod(m, at(cf, x, y + 0.14, -0.31), 0.04, 0.1, "z", STEEL, M.Metal, "Hook")
			if own:NextNumber() < 0.75 then
				rod(m, at(cf, x, y, -0.33), 0.2, 0.03, "z", STEEL, M.Metal, "KeyRing")
				trim(m, cf, x, y - 0.26, -0.33, 0.07, 0.34, 0.02, STEEL, M.Metal, "Key")
				trim(
					m,
					cf,
					x + 0.09,
					y - 0.2,
					-0.345,
					0.14,
					0.26,
					0.02,
					PENNANTS[own:NextInteger(1, 4)],
					SMOOTH,
					"KeyTag"
				)
			end
		end
	end
end

-- The showroom: the turntables and their price stands, the reception desk, the sales desks, the
-- brochure stands, the waiting corner. Fills `bays`; returns the room's loot spots.
local function showroom(b: Kit.B, bays: { any }): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	for i, p in TABLES do
		local top = turntable(inner, Kit.cf(b, p[1], FLOOR, p[2]), 17, 0.35)
		table.insert(bays, { cf = top * CFrame.Angles(0, TABLE_YAW, 0), row = "T", n = i, where = "showroom" })
		priceStand(inner, Kit.cf(b, p[1] + 6.2, FLOOR, p[2] - 10.6, math.rad(12)))
	end
	-- The reception desk, facing the door; a chair behind it.
	local rx, rz = -21.6, 33
	local desk = LandmarkLooks.frontDesk(
		inner,
		Kit.cf(b, rx, FLOOR, rz),
		6,
		{ color = WHITE, panel = ACCENT, top = Color3.fromRGB(60, 62, 66), screens = { 1.2 } }
	)
	if not desk then
		Kit.box(b, inner, rx - 3, rx + 3, FLOOR, FLOOR + 3.6, rz - 1, rz + 1, WHITE, SMOOTH, { Name = "FrontDesk" })
	end
	chair(inner, Kit.cf(b, rx + 1.2, FLOOR, rz + 2.6), INK)
	table.insert(loot, Kit.cf(b, rx - 2.0, FLOOR + 3.6, rz + 0.3))
	table.insert(loot, Kit.cf(b, rx + 2.4, FLOOR + 3.6, rz + 0.3))
	Kit.mark(loot, "desk", 2)
	-- Two sales desks at the back of the floor, a chair each side of each.
	for _, dx in { -42, -33 } do
		local cf = Kit.cf(b, dx, FLOOR, 45.5)
		Kit.add(loot, salesDesk(inner, cf, 6.4))
		Kit.mark(loot, "desk", 2)
		chair(inner, at(cf, -0.4, 0, 2.9), INK)
		chair(inner, at(cf, -1.5, 0, -3.0) * CFrame.Angles(0, math.pi + 0.2, 0), ACCENT)
		chair(inner, at(cf, 1.5, 0, -3.0) * CFrame.Angles(0, math.pi - 0.25, 0), ACCENT)
	end
	brochures(inner, Kit.cf(b, OFF_X + IW + 0.75, FLOOR, OFF_Z + 3, -math.pi / 2))
	brochures(inner, Kit.cf(b, PART_X - IW - 0.75, FLOOR, BZ0 + 7.4, math.pi / 2))
	-- The waiting corner, against the service bay's wall: seats, a low table, the water cooler,
	-- a drinks machine, a plant.
	local wx = PART_X - IW
	local backIn = BZ1 - IN
	if not LandmarkLooks.seats(inner, Kit.cf(b, wx - 1.0, FLOOR, 39.4, math.pi / 2), 6, ACCENT) then
		Kit.box(b, inner, wx - 1.8, wx - 0.2, FLOOR, FLOOR + 1.7, 36.4, 42.4, ACCENT, SMOOTH, { Name = "Seats" })
	end
	if not LandmarkLooks.seats(inner, Kit.cf(b, wx - 5.6, FLOOR, backIn - 1.0, 0), 6, ACCENT) then
		Kit.box(b, inner, wx - 8.6, wx - 2.6, FLOOR, FLOOR + 1.7, backIn - 1.8, backIn - 0.2, ACCENT, SMOOTH, {
			Name = "Seats",
		})
	end
	if not LandmarkLooks.table(inner, Kit.cf(b, wx - 6.2, FLOOR, 44.2), 3.6, 2.2, { color = WOOD, h = 1.6 }) then
		Kit.box(b, inner, wx - 8, wx - 4.4, FLOOR, FLOOR + 1.6, 43.1, 45.3, WOOD, M.Wood, { Name = "Table" })
	end
	table.insert(loot, Kit.cf(b, wx - 6.2, FLOOR + 1.6, 44.2))
	Kit.mark(loot, "table")
	if
		not LandmarkLooks.waterCooler(inner, Kit.cf(b, -30.8, FLOOR, backIn - 0.8, 0), { color = WHITE, water = WATER })
	then
		Kit.box(b, inner, -31.5, -30.1, FLOOR, FLOOR + 3.4, backIn - 1.5, backIn - 0.1, WHITE, SMOOTH, {
			Name = "WaterCooler",
		})
	end
	local vend = { color = Color3.fromRGB(40, 90, 180), glow = Color3.fromRGB(214, 232, 255), accent = ACCENT }
	if not LandmarkLooks.vending(inner, Kit.cf(b, -27.6, FLOOR, backIn - 1.3, 0), 3.2, 2.4, 6.4, vend) then
		Kit.box(b, inner, -29.2, -26, FLOOR, FLOOR + 6.4, backIn - 2.5, backIn - 0.1, K.PoliceBlue, M.Metal, {
			Name = "Vending",
		})
	end
	if not LandmarkLooks.planter(inner, Kit.cf(b, wx - 1.1, FLOOR, 31.6), { pot = WHITE, leaf = K.Hedge }) then
		Kit.column(b, inner, wx - 1.1, FLOOR, 31.6, 1.2, 1.3, WHITE, M.Concrete)
	end
	-- A mat inside the door, a red line on the floor round the display.
	Kit.dbox(b, inner, DOOR_X - 2.2, DOOR_X + 2.2, FLOOR, FLOOR + 0.04, BZ0 + IN, BZ0 + 3.2, INK, M.Fabric)
	Kit.dbox(b, inner, BX0 + IN, -24, FLOOR, FLOOR + 0.02, 37.6, 38.0, ACCENT, SMOOTH)
	return loot
end

-- The manager's office: his desk and chair, two chairs for visitors, the safe, the filing, the
-- key cabinet on the wall. Returns its loot spots.
local function office(b: Kit.B): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local cf = Kit.cf(b, -58, FLOOR, 44.6)
	Kit.add(loot, salesDesk(inner, cf, 7))
	Kit.mark(loot, "desk", 2)
	chair(inner, at(cf, -0.4, 0, 2.9), INK)
	chair(inner, at(cf, 1.6, 0, -3.1) * CFrame.Angles(0, math.pi - 0.2, 0), ACCENT)
	if Kit.real then
		Kit.safe(b, inner, BX0 + IN + 2.0, FLOOR, BZ1 - IN - 1.6, 0, 0.9) -- (the takings: Career/LootPlaces)
	end
	Kit.piece(b, inner, "filing", OFF_X - IW - 1.1, FLOOR, BZ1 - IN - 2.6, math.pi / 2, { w = 2, d = 2, h = 4.5 })
	Kit.piece(b, inner, "filing", OFF_X - IW - 1.1, FLOOR, BZ1 - IN - 4.8, math.pi / 2, { w = 2, d = 2, h = 4.5 })
	keyCabinet(inner, Kit.cf(b, -54, FLOOR + 5.2, BZ1 - IN))
	if
		not LandmarkLooks.planter(
			inner,
			Kit.cf(b, BX0 + IN + 1.3, FLOOR, OFF_Z + IW + 1.3),
			{ pot = WHITE, leaf = K.Hedge }
		)
	then
		Kit.column(b, inner, BX0 + IN + 1.3, FLOOR, OFF_Z + IW + 1.3, 1.2, 1.3, WHITE, M.Concrete)
	end
	Kit.dbox(b, inner, -64, -50, FLOOR, FLOOR + 0.04, 41, 50, Color3.fromRGB(70, 74, 86), M.Fabric)
	return loot
end

-- The service bay ---------------------------------------------------------------------------------------------

-- The lift on `cf` (the floor), a car's length along z: a deck `up` over the floor (it
-- collides: a car stands on it) with a ramp plate at each end and a tread strip down each
-- side, on two scissor frames over a base, a hydraulic ram between them, the pump on its post.
-- In two halves, each a Model (a blast takes a Model up to 18 across as one piece). Returns
-- the middle of the deck's top.
local function lift(parent: Instance, cf: CFrame, up: number): CFrame
	local w, len = 9.6, 22
	for half = -1, 1, 2 do
		local m = piece("Lift", parent)
		local c = at(cf, 0, 0, half * len / 4)
		m.PrimaryPart = solid(m, c, 0, up - 0.2, 0, w, 0.4, len / 2, SAFETY, M.Metal, "LiftDeck")
		for _, s in { -1, 1 } do
			trim(m, c, s * 3.4, up + 0.006, 0, 2.4, 0.012, len / 2 - 0.2, INK, M.DiamondPlate, "Tread")
			trim(m, c, s * (w / 2 - 0.1), up + 0.1, 0, 0.2, 0.2, len / 2, dark(SAFETY, 0.25), M.Metal, "Kerb")
			solid(m, c, s * 3.0, 0.15, 0, 1.2, 0.3, len / 2 - 0.6, ALU, M.Metal, "Base")
			-- (a scissor: two arms crossed on a pin)
			local span = len / 2 - 1.6
			local rise = up - 0.7
			local arm = math.sqrt(span * span + rise * rise)
			local tilt = math.atan2(rise, span)
			for _, d in { -1, 1 } do
				trim(
					m,
					at(c, s * 3.0 + d * 0.22, 0.3 + rise / 2, 0) * CFrame.Angles(d * tilt, 0, 0),
					0,
					0,
					0,
					0.2,
					0.36,
					arm,
					dark(SAFETY, 0.1),
					M.Metal,
					"Scissor"
				)
			end
			rod(m, at(c, s * 3.0, 0.3 + rise / 2, 0), 0.3, 0.8, "x", STEEL, M.Metal, "Pin")
		end
		rod(
			m,
			at(c, 0, 0.3 + (up - 0.7) / 2, 0) * CFrame.Angles(math.rad(half * 28), 0, 0),
			0.5,
			up + 1.2,
			"y",
			STEEL,
			M.Metal,
			"Ram"
		)
		trim(
			m,
			at(c, 0, up - 0.25, half * (len / 4 + 0.7)) * CFrame.Angles(math.rad(half * 16), 0, 0),
			0,
			0,
			0,
			w - 0.4,
			0.12,
			1.6,
			SAFETY,
			M.DiamondPlate,
			"RampPlate"
		)
	end
	local pump = piece("LiftPump", parent)
	local pc = at(cf, w / 2 + 1.6, 0, -4)
	pump.PrimaryPart = solid(pump, pc, 0, 1.9, 0, 0.5, 3.8, 0.5, SAFETY, M.Metal, "PumpPost")
	trim(pump, pc, 0, 0.1, 0, 1.4, 0.2, 1.4, ALU, M.Metal, "PumpFoot")
	trim(pump, pc, 0, 3.6, -0.4, 1.1, 1.3, 0.5, ALU, M.Metal, "Control")
	rod(pump, at(pc, -0.25, 3.9, -0.67), 0.3, 0.06, "z", Color3.fromRGB(60, 160, 80), SMOOTH, "Button")
	rod(pump, at(pc, 0.25, 3.9, -0.67), 0.3, 0.06, "z", ACCENT, SMOOTH, "Button")
	trim(pump, pc, 0, 3.3, -0.67, 0.14, 0.5, 0.14, INK, SMOOTH, "Lever")
	return at(cf, 0, up, 0)
end

-- A rolling tool chest `w` wide on `cf`, its front -Z: a cabinet of drawers on castors, a top
-- chest of shallower ones on it with its lid, a pull across every drawer, a side handle. The
-- two bodies collide. Returns the middle of its top.
local function toolChest(parent: Instance, cf: CFrame, w: number): CFrame
	local m = piece("ToolChest", parent)
	local d = 2.0
	m.PrimaryPart = solid(m, cf, 0, 2.0, 0, w, 3.2, d, CHEST, M.Metal, "ToolChest")
	solid(m, cf, 0, 4.4, 0.1, w - 0.2, 1.5, d - 0.3, CHEST, M.Metal, "TopChest")
	trim(m, cf, 0, 5.2, 0.1, w - 0.1, 0.12, d - 0.2, dark(CHEST, 0.2), M.Metal, "Lid")
	trim(m, cf, 0, 3.63, 0, w + 0.06, 0.08, d + 0.06, INK, SMOOTH, "Mat")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			rod(m, at(cf, sx * (w / 2 - 0.3), 0.2, sz * (d / 2 - 0.3)), 0.4, 0.2, "x", RUBBER, SMOOTH, "Castor")
		end
	end
	local hs = { 0.5, 0.5, 0.6, 0.7, 0.7 }
	local y = 3.5
	for _, h in hs do
		y -= h
		trim(m, cf, 0, y + h / 2, -d / 2 - 0.012, w - 0.16, h - 0.06, 0.03, dark(CHEST, 0.08), M.Metal, "Drawer")
		rod(m, at(cf, 0, y + h - 0.14, -d / 2 - 0.06), 0.07, w - 0.4, "x", STEEL, M.Metal, "Pull")
	end
	for i = 0, 2 do
		local ty = 3.75 + i * 0.44
		trim(m, cf, 0, ty + 0.2, -d / 2 + 0.14, w - 0.36, 0.38, 0.03, dark(CHEST, 0.08), M.Metal, "Drawer")
		rod(m, at(cf, 0, ty + 0.32, -d / 2 + 0.1), 0.06, w - 0.6, "x", STEEL, M.Metal, "Pull")
	end
	rod(m, at(cf, w / 2 + 0.16, 2.9, 0), 0.1, d - 0.5, "z", STEEL, M.Metal, "Handle")
	return at(cf, 0, 5.26, 0.1)
end

-- A tyre rack `w` wide on `cf`, its front -Z: two tiers of tyres standing on rails between
-- four uprights, each tyre a tread, a pale wall and a dark well. The uprights and the tyres
-- collide.
local function tyreRack(parent: Instance, cf: CFrame, w: number)
	local m = piece("TyreRack", parent)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = solid(m, cf, sx * (w / 2 - 0.1), 3.4, sz * 1.1, 0.2, 6.8, 0.2, ALU, M.Metal, "Upright")
			if sx == -1 and sz == -1 then
				m.PrimaryPart = p
			end
		end
		trim(m, cf, sx * (w / 2 - 0.1), 6.7, 0, 0.2, 0.2, 2.4, ALU, M.Metal, "Tie")
	end
	local n = math.floor((w - 0.6) / 1.05)
	for tier = 0, 1 do
		local y = 0.5 + tier * 3.3
		for _, sz in { -1, 1 } do
			rod(m, at(cf, 0, y, sz * 0.8), 0.16, w - 0.2, "x", STEEL, M.Metal, "Rail")
		end
		for i = 1, n do
			local x = -w / 2 + 0.3 + (i - 0.5) * (w - 0.6) / n
			local c = at(cf, x, y + 1.42, 0)
			local tyre = rod(m, c, 2.8, 0.9, "x", RUBBER, SMOOTH, "Tyre")
			tyre.CanCollide = true
			tyre.CanQuery = true
			rod(m, c, 1.7, 0.92, "x", Color3.fromRGB(44, 44, 46), SMOOTH, "TyreWall")
			rod(m, c, 1.3, 0.94, "x", INK, SMOOTH, "TyreWell")
		end
	end
end

-- The compressor on `cf`, its front -Z: a tank lying on two feet, the motor and the pump on
-- its back with their belt guard, a gauge, the coiled hose on its hook.
local function compressor(parent: Instance, cf: CFrame)
	local m = piece("Compressor", parent)
	m.PrimaryPart = post(m, at(cf, 0, 1.5, 0) * CFrame.Angles(0, 0, math.pi / 2), 1.8, 4.6, CHEST, M.Metal, "Tank")
	for _, s in { -1, 1 } do
		Parts.deco(m, V3(1.8, 1.8, 1.8), at(cf, s * 2.3, 1.5, 0), CHEST, M.Metal, {
			Name = "TankEnd",
			Shape = Enum.PartType.Ball,
		})
		trim(m, cf, s * 1.5, 0.35, 0, 0.3, 0.7, 1.6, INK, M.Metal, "Foot")
	end
	trim(m, cf, -0.9, 2.9, 0, 1.6, 1.0, 1.2, ALU, M.Metal, "Motor")
	rod(m, at(cf, -0.9, 2.9, -0.66), 0.9, 0.12, "z", STEEL, M.Metal, "MotorEnd")
	trim(m, cf, 1.0, 3.0, 0, 1.0, 1.2, 1.0, STEEL, M.Metal, "Pump")
	for i = 0, 3 do
		trim(m, cf, 1.0, 2.6 + i * 0.28, 0, 1.12, 0.08, 1.12, ALU, M.Metal, "Fin")
	end
	trim(m, cf, 0.05, 2.9, -0.7, 2.6, 1.3, 0.1, INK, M.DiamondPlate, "BeltGuard")
	rod(m, at(cf, 2.0, 2.7, -0.5), 0.5, 0.1, "z", WHITE, SMOOTH, "Gauge")
	rod(m, at(cf, 2.0, 2.7, -0.56), 0.4, 0.02, "z", INK, SMOOTH, "GaugeFace")
	for i = 0, 3 do
		rod(m, at(cf, -2.2, 3.0 + i * 0.14, -0.8), 1.1 - i * 0.06, 0.12, "z", SAFETY, SMOOTH, "Hose")
	end
end

-- An oil drum on `cf`: the game's rusty one (a loose drum to a car, as the ones by the truck:
-- Career/Ram), else its own. Nothing in this game makes a barrel explode.
local function drum(parent: Instance, cf: CFrame, color: Color3)
	local m = Parts.store("RustyDrum", parent, cf, 3.6)
	if not m then
		m = piece("OilDrum", parent)
		m.PrimaryPart = post(m, at(cf, 0, 1.8, 0), 2.3, 3.6, color, M.Metal, "Drum")
		for _, y in { 0.06, 1.2, 2.4, 3.54 } do
			rod(m, at(cf, 0, y, 0), 2.42, 0.12, "y", dark(color, 0.25), M.Metal, "Hoop")
		end
		rod(m, at(cf, 0.6, 3.62, 0.3), 0.36, 0.06, "y", ALU, M.Metal, "Bung")
	end
	Parts.breakable(m, "Barrel")
end

-- The service bay: the lift, the chests, the bench, the racks, the drums. Fills `bays`;
-- returns its loot spots.
local function service(b: Kit.B, bays: { any }): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local deck = lift(inner, Kit.cf(b, LIFT_X, FLOOR, LIFT_Z), LIFT_UP)
	table.insert(bays, { cf = deck * CFrame.Angles(0, math.pi, 0), row = "L", n = 1, where = "lift" })
	-- Along the right wall, from the back: the bench under its pegboard, two chests, the
	-- compressor, the parts rack.
	local backIn = BZ1 - IN
	local rightIn = BX1 - IN
	local bench = Kit.cf(b, rightIn - 1.2, FLOOR, 38.2, math.pi / 2)
	if not LandmarkLooks.table(inner, bench, 8, 2.2, { color = STEEL, h = 3.2, metal = true }) then
		Kit.box(b, inner, rightIn - 2.3, rightIn - 0.1, FLOOR, FLOOR + 3.2, 34.2, 42.2, STEEL, M.Metal, {
			Name = "Bench",
		})
	end
	for _, x in { -2.6, 0, 2.6 } do
		table.insert(loot, at(bench, x, 3.2, 0))
	end
	Kit.mark(loot, "bench", 3)
	-- (a vice on the bench's end, a pegboard of tools over it)
	local vice = piece("Vice", inner)
	local vc = at(bench, -3.4, 3.2, -0.6)
	vice.PrimaryPart = trim(vice, vc, 0, 0.25, 0, 0.7, 0.5, 0.9, Color3.fromRGB(40, 70, 130), M.Metal, "Vice")
	trim(vice, vc, 0, 0.62, -0.2, 0.9, 0.3, 0.2, STEEL, M.Metal, "Jaw")
	trim(vice, vc, 0, 0.62, 0.2, 0.9, 0.3, 0.2, STEEL, M.Metal, "Jaw")
	rod(vice, at(vc, 0, 0.3, -0.75), 0.08, 1.0, "x", STEEL, M.Metal, "ViceBar")
	local board = piece("Pegboard", inner)
	local bc = Kit.cf(b, rightIn, FLOOR + 6.2, 38.2, math.pi / 2)
	board.PrimaryPart = trim(board, bc, 0, 0, -0.06, 7.6, 3.2, 0.1, Color3.fromRGB(150, 130, 100), SMOOTH, "Pegboard")
	for i = 0, 5 do
		local x = -3.1 + i * 1.2
		local len = 1.5 - (i % 3) * 0.3
		rod(board, at(bc, x, 0.9, -0.14), 0.1, len, "y", STEEL, M.Metal, "Spanner")
		trim(board, bc, x, 0.9 - len / 2, -0.14, 0.3, 0.24, 0.06, STEEL, M.Metal, "SpannerHead")
		trim(board, bc, x + 0.3, -0.8, -0.14, 0.16, 0.9, 0.1, if i % 2 == 0 then ACCENT else SAFETY, SMOOTH, "Grip")
		rod(board, at(bc, x + 0.3, -0.15, -0.14), 0.07, 0.6, "y", STEEL, M.Metal, "Shaft")
	end
	table.insert(loot, toolChest(inner, Kit.cf(b, rightIn - 1.1, FLOOR, 31.2, math.pi / 2), 3.6))
	Kit.mark(loot, "bench")
	toolChest(inner, Kit.cf(b, rightIn - 1.1, FLOOR, 27.3, math.pi / 2), 3.6)
	compressor(inner, Kit.cf(b, rightIn - 1.0, FLOOR, 22.6, math.pi / 2))
	Kit.add(loot, Kit.piece(b, inner, "shelfrack", rightIn - 1.0, FLOOR, 16.8, math.pi / 2, { w = 6 }).loot)
	Kit.mark(loot, "shelf", 4)
	-- Along the back wall: two tyre racks, the drums in the corner past the door.
	tyreRack(inner, Kit.cf(b, -8, FLOOR, backIn - 1.3), 7)
	tyreRack(inner, Kit.cf(b, -0.6, FLOOR, backIn - 1.3), 6)
	for i, z in { backIn - 1.5, backIn - 4.0, backIn - 6.4 } do
		drum(
			inner,
			Kit.cf(b, rightIn - 1.4, FLOOR, z, i * 0.7),
			if i == 2 then Color3.fromRGB(40, 70, 130) else Color3.fromRGB(60, 110, 70)
		)
	end
	Parts.store("FireExtinguisher", inner, Kit.cf(b, PART_X + IW + 0.5, FLOOR, 41.6), 2.0)
	-- Paint on the floor: each bay's lines.
	for _, dx in BAY_DOORS do
		for _, s in { -1, 1 } do
			Kit.dbox(
				b,
				inner,
				dx + s * 5.6 - 0.12,
				dx + s * 5.6 + 0.12,
				FLOOR,
				FLOOR + 0.02,
				BZ0 + 1,
				41,
				SAFETY,
				SMOOTH
			)
		end
	end
	-- Three stains where cars have stood.
	local own = Parts.own(Kit.cf(b, 3.5, FLOOR, 28))
	for _ = 1, 3 do
		Parts.deco(
			inner,
			V3(0.02, own:NextNumber(1.6, 3.4), own:NextNumber(1.6, 3.4)),
			Kit.cf(b, 3.5 + own:NextNumber(-2.5, 2.5), FLOOR + 0.012, 28 + own:NextNumber(-7, 7))
				* CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(20, 20, 22),
			SMOOTH,
			{ Name = "Oil", Shape = Enum.PartType.Cylinder, Transparency = 0.3 }
		)
	end
	return loot
end

function Dealership.build(parent: Instance, plot: Kit.Plot): { [string]: any }?
	if not Dealership.ON then
		return nil
	end
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "Dealership",
		name = "the car dealership",
		kind = Dealership.KIND,
		tier = 2.5,
		floors = 1,
		seed = 5521,
		trim = WHITE,
	})
	local house = b.house
	-- The plot's left and back edges are where the numbers above say: a deeper plot gets a
	-- wider aisle, a wider one more bays at the right.
	b.frame = plot.cf * CFrame.new(-W / 2 - LEFT, 0, D / 2 - BACK)
	local FE = BACK - D -- the plot's front edge (local)
	local XR = LEFT + W -- its right edge
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)

	local bays: { any } = {}
	lot(b, XR, FE, roadEdge, bays)
	walls(b)
	Kit.room(b, "dealer showroom", 0, showroom(b, bays))
	Kit.room(b, "dealer office", 0, office(b))
	Kit.room(b, "dealer service bay", 0, service(b, bays))
	house.carBays = bays

	-- The ceiling lights: a cold grid over the floor (none straight over a turntable's middle:
	-- a car is put down there from above), warm in the office, strips in the service bay.
	local inner = b.interior
	for _, p in { { -51.5, 20 }, { -38.5, 20 }, { -25, 22 }, { -51.5, 34 }, { -38.5, 34 }, { -25, 36 }, { -38, 46 } } do
		Kit.ceiling(b, inner, p[1], FLOOR + H, p[2], 30, { panel = V3(4, 0.15, 1.4), color = COLD, brightness = 1.0 })
	end
	Kit.ceiling(b, inner, -24, FLOOR + H, 46, 22, { panel = V3(4, 0.15, 1.4), color = COLD, brightness = 0.9 })
	Kit.ceiling(b, inner, -57, FLOOR + H, 44.5, 22, {
		panel = V3(3, 0.15, 1.4),
		color = Color3.fromRGB(255, 232, 200),
		brightness = 0.9,
	})
	for _, p in { { -3, 20 }, { -3, 38 }, { 7.6, 30 }, { 4, 46 } } do
		Kit.ceiling(b, inner, p[1], FLOOR + H, p[2], 30, { panel = V3(1.0, 0.15, 5), color = COLD, brightness = 1.0 })
	end

	-- Inside boxes; the cameras (the floor from two corners, the service bay, two on the lot).
	Kit.inside(b, BX0 + IN, PART_X - IW, FLOOR, FLOOR + H, BZ0 + IN, OFF_Z - IW, 0)
	Kit.inside(b, OFF_X + IW, PART_X - IW, FLOOR, FLOOR + H, OFF_Z - IW, BZ1 - IN, 0)
	Kit.inside(b, BX0 + IN, OFF_X - IW, FLOOR, FLOOR + H, OFF_Z + IW, BZ1 - IN, 0)
	Kit.inside(b, PART_X + IW, BX1 - IN, FLOOR, FLOOR + H, BZ0 + IN, BZ1 - IN, 0)
	Kit.camera(b, V3(BX0 + 1.6, FLOOR + 12.6, OFF_Z - 1.6), V3(-36, FLOOR, BZ0 + 6), V3(1, 0, 0))
	Kit.camera(b, V3(PART_X - 1.6, FLOOR + 12.6, BZ1 - 1.6), V3(-40, FLOOR, 40), V3(-1, 0, 0))
	Kit.camera(b, V3(BX1 - 1.6, FLOOR + 12.6, BZ1 - 1.6), V3(-4, FLOOR, 26), V3(-1, 0, 0))
	Kit.camera(b, V3(BX0 + 2, FLOOR + 13.2, BZ0 - IN - 1.4), V3(-30, 0, FE + 24), V3(0, 0, -1))
	Kit.camera(b, V3(BX1 + IN + 1.4, FLOOR + 13.2, BZ0 + 2), V3(40, 0, BZ0 - 4), V3(1, 0, 0))

	-- Guards: one round the showroom's floor, one round the lot.
	Kit.route(b, FLOOR, { { -62, 17 }, { -26, 17 }, { -28, 37 }, { -46, 42 }, { -62, 36.5 } })
	local az = (FE + 1.5 + 2 * ROW_D + 0.5 + BZ0 - 2.6) / 2 -- (the aisle's middle)
	Kit.route(b, 0.2, { { LEFT + 4, az }, { XR - 6, az }, { BX1 + 6, BZ0 + 6 }, { ENTRY0 + 10, FE + 6 } })

	-- Corners (somewhere to cower), the front (cops), the leash (the plot).
	for _, p in
		{ { BX0 + 1.6, BZ0 + 1.6 }, { PART_X - 1.6, BZ0 + 1.6 }, { BX0 + 1.6, BZ1 - 1.6 }, { BX1 - 1.6, BZ1 - 1.6 } }
	do
		Kit.corner(b, p[1], FLOOR, p[2])
	end
	house.front = Kit.facing(b, DOOR_X, 0.5, BZ0 - 3.4, DOOR_X, BZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	-- (places to stand and look, for a test or a picture: Career/DealerLot's `dealer go <name>`)
	house.views = {
		road = Kit.facing(b, -20, 3, FE - 16, -20, FE + 14),
		rows = Kit.facing(b, LEFT + 2, 6, FE - 4, -20, FE + 26),
		entry = Kit.facing(b, (ENTRY0 + ENTRY1) / 2, 3, FE - 8, (ENTRY0 + ENTRY1) / 2, BZ0),
		aisle = Kit.facing(b, ENTRY1 + 6, 3, az, LEFT, az),
		front = Kit.facing(b, -40, 3, BZ0 - 12, -40, BZ0),
		door = Kit.facing(b, DOOR_X, FLOOR + 3, BZ0 - 6, DOOR_X, BZ0),
		showroom = Kit.facing(b, DOOR_X - 1, FLOOR + 3, BZ0 + 5, -58, 30),
		desks = Kit.facing(b, -30, FLOOR + 3, 39.5, -42, 46),
		office = Kit.facing(b, OFF_X - 3, FLOOR + 3, 42, -62, 50),
		service = Kit.facing(b, 4.5, FLOOR + 3, BZ0 + 4, -9, 40),
		bays = Kit.facing(b, 3.5, 3, BZ0 - 12, -3, BZ0),
		side = Kit.facing(b, BX1 + 8, 3, BZ0 - 6, XR - 20, BACK - 14),
		sign = Kit.facing(b, ENTRY0 + 14, 3, FE - 14, ENTRY0 - 1, FE + 4),
		back = Kit.facing(b, 5, 3, BACK + 8, 5, BZ1),
	}
	return Kit.finish(b)
end

return Dealership
