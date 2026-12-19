-- ModuleScript → Server.Nights.Career.Neighborhood.BurgerPlace
-- The burger place (kind "BurgerPlace", tier 0.4), written as Neighborhood/GasStation is: a
-- landmark on LandmarkKit, on a plot of 80 × 60 at the least with a road along its front. Open
-- all night and lit: a cashier at the counter and a worker at the drive-thru window (`posts`).
-- The owner, 2026-12-18: "another building which is like a fast food place that sells burgers,
-- open at night, and you can go in the drive thru, maybe it has glass window walls so you can
-- see in, the tables, etc, and a counter ... some nice assets for them that aren't just simple
-- shapes, and then ensure they're breakable".
--
-- THE SWITCH is BurgerPlace.ON below. false: `build` builds nothing and answers nil (Landmarks
-- warns and goes on; `night career diner` says so), and the town is as it was.
--
-- An original, plain burger restaurant: no name on it anywhere (no sign in this game has
-- lettering), cream brick under a deep green band, and its signs show what it sells as plain
-- shapes (a burger, a carton of fries, a cup).
--   • The lot: one flat asphalt apron from the road to the back of the plot, as the gas
--     station's. A car park of four bays along the left edge; a pylon sign by the road; the
--     dumpster at the back left.
--   • The drive-thru: a lane LANE_W studs wide (the crew's car is 8.9 across and 21.4 long;
--     at the corner the paving is open to the plot's edges for its swing) from the car park
--     round the back of the building and down its right side to the road, the building on the
--     driver's left all the way. At its mouth a clearance bar; on the kerb behind the building
--     the order board and its speaker post; in the right wall the pick-up window (a pane the
--     game's window-breaking handles), a shelf under it and an awning over it.
--   • The building, 30 × 28: shop glass from a low knee wall on the front and the left side, so
--     the dining room shows from the road; an unlocked glass door. Inside: booths along the
--     glass, a bar with stools at the front window, two tables with chairs, a bin station, the
--     drinks machine (soft drinks), the counter with the register (the same `Till` the gas
--     station's is: Career/LootPlaces) and the menu board over it; behind it a wall with the
--     pass and a doorway to the kitchen (a grill under its hood, a fryer, a prep table, a
--     fridge, a rack of stock, a small safe, the pick-up window's own register) and the locked
--     back door.
--   • Where a burger is bought: the parts tagged ORDER_TAG (the pad on the counter, the shelf
--     at the pick-up window: attr DriveUp). Career/Diner hangs the prompts on them.
--   • One camera (over the counter), no guards.
-- Plot frame (LandmarkKit): local -Z faces the street; local x = LEFT is the plot's left edge
-- and local z = BACK its back edge. A deeper plot gets a deeper apron in front, a wider one
-- more room right of the lane. No state is kept between builds.

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local PropLooks = require(script.Parent.PropLooks)
local ShopLooks = require(script.Parent.ShopLooks)
local OutLooks = require(script.Parent.OutLooks)

local BurgerPlace = {}

-- THE SWITCH (2026-12-18). false: no burger place is ever built.
BurgerPlace.ON = true
BurgerPlace.KIND = "BurgerPlace"
BurgerPlace.SIZE = Vector2.new(80, 60) -- the least plot: across, deep
BurgerPlace.ORDER_TAG = "CareerBurgerOrder"

local M = Parts.M
local C = Parts.C
local K = Kit.C
local T = PropLooks.tools
local at, dark, pale = T.at, T.dark, T.pale
local solid, trim, rod, post = T.solid, T.trim, T.rod, T.post
local V3 = Vector3.new
local SMOOTH = M.SmoothPlastic

local FLOOR = 0.6 -- the floor above the ground
local H = 11 -- the storey's height
local SX0, SX1, SZ0, SZ1 = -8, 22, -12, 16 -- the outside walls' centre lines
local PART_Z = 9 -- the dining room and the counter in front of this wall, the kitchen behind
local LEFT = -37 -- the plot's left edge (local x)
local BACK = 36 -- its back edge (local z)
local IN = 0.4 -- half an outside wall
local IW = 0.25 -- half an inside wall
local DOOR_X = 16 -- the front door's middle
local COUNTER_Z = 4.1 -- the counter's middle (1.8 deep: the customers at -z, the staff at +z)
local COUNTER_H = 3.6
local PICKUP_Z = 11.2 -- the pick-up window's middle, in the right wall
local LANE_W = 13.4 -- the drive-thru lane, kerb to its far edge (the crew's car is 8.9 wide, 21.4 long)
local LANE_Z = SZ1 + 2.2 -- its inner edge behind the building...
local LANE_X = SX1 + 1.6 -- ...and down the right side

local BRICK = Color3.fromRGB(206, 196, 176) -- cream brick
local INNER = Color3.fromRGB(236, 230, 218)
local ACCENT = Color3.fromRGB(40, 92, 70) -- the one colour: a deep green band
local WHITE = Color3.fromRGB(234, 234, 230)
local TILE = Color3.fromRGB(176, 150, 122) -- the floor: warm quarry tile
local WOOD = Color3.fromRGB(132, 92, 60)
local SEAT = Color3.fromRGB(150, 62, 50) -- the booths' vinyl
local TOP = Color3.fromRGB(226, 222, 210) -- a table's laminate
local STEEL = Color3.fromRGB(176, 178, 182)
local ALU = Color3.fromRGB(58, 60, 64)
local INK = Color3.fromRGB(30, 32, 36)
local COLD = Color3.fromRGB(236, 242, 255)
local GLOW = Color3.fromRGB(255, 236, 206) -- a lit sign's face
local BOARD = Color3.fromRGB(150, 140, 118) -- the order board's, lit low
local PANEL = Color3.fromRGB(226, 216, 192) -- a printed one's
local BUN = Color3.fromRGB(206, 150, 84)
local PATTY = Color3.fromRGB(92, 58, 40)
local CHEESE = Color3.fromRGB(240, 190, 60)
local LEAF = Color3.fromRGB(96, 160, 70)
local TOMATO = Color3.fromRGB(196, 62, 48)

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

local function piece(name: string, p: Instance): Model
	local m = Parts.model(name, p)
	m:SetAttribute("PropLook", "build")
	return m
end

-- Food --------------------------------------------------------------------------------------------------------

-- A burger `k` across standing on `cf`: both halves of the bun (the top one domed), the patty,
-- a slice of cheese with its corners over the edge, a leaf. All details.
local function burger(m: Instance, cf: CFrame, k: number)
	rod(m, at(cf, 0, 0.11 * k, 0), 0.92 * k, 0.22 * k, "y", BUN, SMOOTH, "Bun")
	rod(m, at(cf, 0, 0.25 * k, 0), 1.0 * k, 0.06 * k, "y", LEAF, SMOOTH, "Leaf")
	rod(m, at(cf, 0, 0.36 * k, 0), 0.96 * k, 0.16 * k, "y", PATTY, M.Slate, "Patty")
	trim(
		m,
		cf * CFrame.Angles(0, math.rad(45), 0),
		0,
		0.46 * k,
		0,
		0.84 * k,
		0.04 * k,
		0.84 * k,
		CHEESE,
		SMOOTH,
		"Cheese"
	)
	rod(m, at(cf, 0, 0.56 * k, 0), 0.92 * k, 0.16 * k, "y", BUN, SMOOTH, "Bun")
	Parts.deco(m, V3(0.92 * k, 0.92 * k, 0.92 * k), at(cf, 0, 0.4 * k, 0), BUN, SMOOTH, {
		Name = "BunTop",
		Shape = Enum.PartType.Ball,
	})
end

-- A carton of fries `k` high on `cf`, its face -Z.
local function fries(m: Instance, cf: CFrame, k: number)
	trim(m, cf, 0, 0.3 * k, 0, 0.5 * k, 0.6 * k, 0.26 * k, TOMATO, SMOOTH, "Carton")
	trim(m, cf, 0, 0.4 * k, -0.135 * k, 0.3 * k, 0.2 * k, 0.01, WHITE, SMOOTH, "Patch")
	for i = -2, 2 do
		local lean = at(cf, i * 0.09 * k, 0.6 * k, (i % 2) * 0.06 * k) * CFrame.Angles(0, 0, math.rad(i * -7))
		trim(m, lean, 0, 0.16 * k, 0, 0.07 * k, 0.42 * k, 0.07 * k, CHEESE, SMOOTH, "Fry")
	end
end

-- A paper cup `k` high on `cf`: its lid and a straw.
local function cup(m: Instance, cf: CFrame, k: number, color: Color3)
	rod(m, at(cf, 0, 0.4 * k, 0), 0.42 * k, 0.8 * k, "y", color, SMOOTH, "Cup")
	rod(m, at(cf, 0, 0.6 * k, 0), 0.43 * k, 0.12 * k, "y", WHITE, SMOOTH, "CupBand")
	rod(m, at(cf, 0, 0.83 * k, 0), 0.47 * k, 0.06 * k, "y", WHITE, SMOOTH, "Lid")
	rod(
		m,
		at(cf, 0.06 * k, 1.02 * k, 0) * CFrame.Angles(0, 0, math.rad(-8)),
		0.05 * k,
		0.4 * k,
		"y",
		TOMATO,
		SMOOTH,
		"Straw"
	)
end

-- A meal on a tray on `cf` (a table's top), the tray's long side along x.
local function tray(m: Instance, cf: CFrame, drink: Color3)
	trim(m, cf, 0, 0.03, 0, 1.5, 0.06, 1.05, Color3.fromRGB(110, 76, 58), SMOOTH, "Tray")
	trim(m, cf, 0, 0.065, 0, 1.36, 0.012, 0.9, Color3.fromRGB(238, 232, 214), SMOOTH, "TrayPaper")
	burger(m, at(cf, -0.34, 0.07, 0.05), 0.62)
	fries(m, at(cf, 0.2, 0.07, 0.2), 0.62)
	cup(m, at(cf, 0.46, 0.07, -0.22), 0.72, drink)
end

-- What it sells as a plain shape `k` times life size, no letters: `c` its middle on the sign's
-- face, the face -Z. Kinds: "burger", "fries", "cup". `ground`: the sign's own colour, for what
-- is cut out of a shape. `lit`: the shape glows (Neon, and named "LightBox": Career/Brawl's
-- daylight puts it out with the box behind it).
local function glyph(m: Instance, c: CFrame, kind: string, k: number, ink: Color3, ground: Color3, lit: boolean?)
	local z, z2, z3 = -0.012, -0.03, -0.044
	local mat = if lit then M.Neon else SMOOTH
	local name = if lit then "LightBox" else "Sign"
	-- (dark shapes on a lit panel: what's cut out of one glows as the panel does)
	local cut = if lit or ground ~= GLOW then SMOOTH else M.Neon
	local function bar(x: number, y: number, sx: number, sy: number, color: Color3?, turn: number?, zz: number?)
		local cf = at(c, x * k, y * k, zz or z)
		if turn then
			cf *= CFrame.Angles(0, 0, math.rad(turn))
		end
		Parts.deco(m, V3(sx * k, sy * k, 0.02), cf, color or ink, if color then cut else mat, {
			Name = if color then (if cut == M.Neon then "Light" else "Sign") else name,
		})
	end
	if kind == "burger" then
		rod(m, at(c, 0, 0.08 * k, z), 0.96 * k, 0.02, "z", ink, mat, name)
		bar(0, -0.2, 1.1, 0.56, ground, nil, z2) -- (the dome's lower half, cut away)
		bar(0, 0.03, 1.06, 0.07, nil, nil, z3)
		bar(0, -0.1, 0.98, 0.13, nil, nil, z3)
		bar(0, -0.27, 0.92, 0.15, nil, nil, z3)
	elseif kind == "fries" then
		bar(0, -0.16, 0.52, 0.5)
		bar(0, -0.1, 0.3, 0.2, ground, nil, z2)
		for i = -2, 2 do
			bar(i * 0.11, 0.22, 0.07, 0.46, nil, i * -8)
		end
	else
		bar(0, -0.1, 0.44, 0.62)
		bar(0, 0.0, 0.46, 0.1, ground, nil, z2)
		bar(0, 0.25, 0.54, 0.07)
		bar(0.07, 0.46, 0.05, 0.4, nil, -10)
	end
end

-- A lit sign's face on `cf` (its middle, the face -Z), `w` by `h`, `t` thick: the lit box, an
-- aluminium frame round it, a dark field on it and what the place sells along it, glowing.
local function signFace(m: Instance, cf: CFrame, w: number, h: number, t: number, kinds: { string }): Part
	local box = trim(m, cf, 0, 0, t / 2, w, h, t, GLOW, M.Neon, "LightBox")
	for _, y in { -(h / 2 + 0.05), h / 2 + 0.05 } do
		trim(m, cf, 0, y, t / 2, w + 0.2, 0.1, t + 0.1, ALU, M.Metal, "Frame")
	end
	for _, x in { -(w / 2 + 0.05), w / 2 + 0.05 } do
		trim(m, cf, x, 0, t / 2, 0.1, h, t + 0.1, ALU, M.Metal, "Frame")
	end
	trim(m, cf, 0, 0, -0.03, w - 0.4, h - 0.4, 0.06, ACCENT, SMOOTH, "Face")
	local n = #kinds
	local k = math.min((h - 0.4) * 0.8, (w - 0.4) / n * 0.8)
	for i, kind in kinds do
		glyph(m, at(cf, -(w - 0.4) / 2 + (i - 0.5) * (w - 0.4) / n, 0, -0.06), kind, k, GLOW, ACCENT, true)
	end
	return box
end

-- Rows of small dark bars on a lit panel, as a menu's lines read from across a room (no
-- letters): `n` rows down from `cf`, each a name and a price.
local function lines(m: Instance, cf: CFrame, w: number, n: number, gap: number)
	local own = Parts.own(cf)
	for i = 1, n do
		local y = -(i - 1) * gap
		local len = w * own:NextNumber(0.42, 0.62)
		trim(m, cf, -w / 2 + len / 2, y, -0.01, len, 0.1, 0.02, INK, SMOOTH, "Line")
		trim(m, cf, w / 2 - 0.2, y, -0.01, 0.4, 0.1, 0.02, ACCENT, SMOOTH, "Line")
	end
end

-- Furniture ---------------------------------------------------------------------------------------------------

-- A booth's bench `w` long (along x) on `cf`, its back at +z: a plinth, a cushion with a rolled
-- front, a padded back with its stitched channels between a rail and a cap, and an end panel
-- on the aisle (`aisle`: +1 or -1, the end at that x). The plinth, the cushion and the back
-- collide: the cushion is one part (a seat of separate boards holds a body at the gaps).
local function bench(parent: Instance, cf: CFrame, w: number, aisle: number)
	local m = piece("BoothSeat", parent)
	m.PrimaryPart = solid(m, cf, 0, 0.5, 0.05, w, 1.0, 1.3, dark(WOOD, 0.35), SMOOTH, "Plinth")
	solid(m, cf, 0, 1.3, -0.05, w, 0.6, 1.4, SEAT, SMOOTH, "Seat")
	rod(m, at(cf, 0, 1.3, -0.75), 0.6, w, "x", SEAT, SMOOTH, "SeatRoll")
	solid(m, cf, 0, 2.9, 0.6, w, 2.6, 0.3, WOOD, M.Wood, "Back")
	trim(m, cf, 0, 2.85, 0.4, w - 0.3, 2.1, 0.16, SEAT, SMOOTH, "BackPad")
	rod(m, at(cf, 0, 3.92, 0.42), 0.24, w - 0.3, "x", SEAT, SMOOTH, "BackRoll")
	rod(m, at(cf, 0, 4.26, 0.6), 0.3, w, "x", WOOD, M.Wood, "Cap")
	local n = math.max(2, math.floor(w / 1.05 + 0.5))
	for i = 1, n - 1 do
		trim(m, cf, -w / 2 + i * w / n, 2.85, 0.315, 0.04, 2.0, 0.02, dark(SEAT, 0.3), SMOOTH, "Stitch")
	end
	trim(m, cf, aisle * (w / 2 + 0.05), 2.1, -0.02, 0.12, 4.2, 1.6, WOOD, M.Wood, "EndPanel")
	trim(m, cf, aisle * (w / 2 + 0.115), 2.3, -0.02, 0.02, 3.2, 1.1, pale(WOOD, 0.1), M.Wood, "EndField")
end

-- A booth's table `w` long (along x) and `d` deep on `cf`, one end on the wall at -x: a laminate
-- top with a metal edge, a pedestal on a spreading foot, a cleat on the wall, and on it a napkin
-- holder and two sauce bottles; `meal`: a tray somebody left.
local function boothTable(parent: Instance, cf: CFrame, w: number, d: number, meal: Color3?)
	local m = piece("BoothTable", parent)
	m.PrimaryPart = solid(m, cf, 0, 2.86, 0, w, 0.16, d, TOP, SMOOTH, "Table")
	for _, s in { -1, 1 } do
		rod(m, at(cf, 0, 2.86, s * d / 2), 0.16, w, "x", ALU, M.Metal, "Edge")
	end
	rod(m, at(cf, w / 2, 2.86, 0), 0.16, d, "z", ALU, M.Metal, "Edge")
	post(m, at(cf, 0.5, 1.45, 0), 0.4, 2.66, ALU, M.Metal, "Pedestal")
	rod(m, at(cf, 0.5, 0.06, 0), 1.7, 0.12, "y", ALU, M.Metal, "Foot")
	rod(m, at(cf, 0.5, 0.16, 0), 0.9, 0.1, "y", ALU, M.Metal, "Foot")
	trim(m, cf, -w / 2 + 0.06, 2.68, 0, 0.12, 0.2, d - 0.3, ALU, M.Metal, "Cleat")
	local c = at(cf, -w / 2 + 0.5, 2.94, 0)
	trim(m, c, 0, 0.26, 0, 0.24, 0.52, 0.5, STEEL, M.Metal, "Napkins")
	trim(m, c, 0.125, 0.3, 0, 0.012, 0.3, 0.36, WHITE, SMOOTH, "Napkin")
	for i, col in { TOMATO, CHEESE } do
		local bz = if i == 1 then -0.45 else 0.45
		rod(m, at(c, 0.05, 0.24, bz), 0.2, 0.48, "y", col, SMOOTH, "Sauce")
		rod(m, at(c, 0.05, 0.55, bz), 0.08, 0.16, "y", WHITE, SMOOTH, "SauceCap")
	end
	if meal then
		tray(m, at(cf, 0.7, 2.94, 0) * CFrame.Angles(0, math.rad(12), 0), meal)
	end
end

-- A round table `dia` across on `cf`: a top with a metal edge on a column and a weighted foot.
-- The top and the column collide.
local function roundTable(parent: Instance, cf: CFrame, dia: number, meal: Color3?)
	local m = piece("Table", parent)
	m.PrimaryPart = post(m, at(cf, 0, 2.86, 0), dia, 0.16, TOP, SMOOTH, "Table")
	rod(m, at(cf, 0, 2.86, 0), dia + 0.08, 0.1, "y", ALU, M.Metal, "Edge")
	post(m, at(cf, 0, 1.45, 0), 0.4, 2.66, ALU, M.Metal, "Pedestal")
	rod(m, at(cf, 0, 0.06, 0), dia * 0.62, 0.12, "y", ALU, M.Metal, "Foot")
	rod(m, at(cf, 0, 0.17, 0), dia * 0.3, 0.12, "y", ALU, M.Metal, "Foot")
	if meal then
		tray(m, at(cf, 0.1, 2.94, -0.2) * CFrame.Angles(0, math.rad(-20), 0), meal)
	end
end

-- A café chair on `cf`, facing -z: a moulded seat with a rolled front and a curved back on two
-- stiles, on four tube legs with glides and a stretcher each side. The seat and the back
-- collide; the legs are trim (legs that splay and collide are a ramp).
local function chair(parent: Instance, cf: CFrame, color: Color3)
	local m = piece("Chair", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.62, 0, 1.5, 0.16, 1.5, color, SMOOTH, "Seat")
	rod(m, at(cf, 0, 1.6, -0.75), 0.2, 1.5, "x", color, SMOOTH, "SeatRoll")
	solid(m, cf, 0, 3.0, 0.72, 1.5, 0.9, 0.14, color, SMOOTH, "Back")
	rod(m, at(cf, 0, 3.45, 0.72), 0.16, 1.5, "x", color, SMOOTH, "BackRoll")
	for _, sx in { -1, 1 } do
		trim(m, cf, sx * 0.62, 2.2, 0.72, 0.1, 1.1, 0.1, ALU, M.Metal, "Stile")
		for _, sz in { -1, 1 } do
			rod(m, at(cf, sx * 0.62, 0.78, sz * 0.62), 0.1, 1.56, "y", ALU, M.Metal, "Leg")
			rod(m, at(cf, sx * 0.62, 0.03, sz * 0.62), 0.16, 0.06, "y", INK, SMOOTH, "Glide")
		end
		rod(m, at(cf, sx * 0.62, 0.7, 0), 0.07, 1.24, "z", ALU, M.Metal, "Stretcher")
	end
end

-- A bar stool on `cf`: a padded round seat on a column with a foot ring and a weighted foot.
local function stool(parent: Instance, cf: CFrame)
	local m = piece("Stool", parent)
	m.PrimaryPart = post(m, at(cf, 0, 2.32, 0), 1.3, 0.3, SEAT, SMOOTH, "Seat")
	rod(m, at(cf, 0, 2.14, 0), 1.36, 0.1, "y", ALU, M.Metal, "SeatRim")
	post(m, at(cf, 0, 1.12, 0), 0.26, 2.0, STEEL, M.Metal, "Column")
	rod(m, at(cf, 0, 0.85, 0), 1.1, 0.07, "y", STEEL, M.Metal, "FootRing")
	rod(m, at(cf, 0, 0.06, 0), 1.2, 0.12, "y", ALU, M.Metal, "Foot")
end

-- The bar along the front window, `len` long (along x) and `d` deep on `cf`, the glass at -z:
-- a wooden top with a rounded edge to the room on steel brackets off the knee wall.
local function windowBar(parent: Instance, cf: CFrame, len: number, d: number)
	local m = piece("WindowBar", parent)
	m.PrimaryPart = solid(m, cf, 0, 3.3, 0, len, 0.18, d, WOOD, M.Wood, "Bar")
	rod(m, at(cf, 0, 3.3, d / 2), 0.18, len, "x", WOOD, M.Wood, "Nose")
	local n = math.max(2, math.floor(len / 3.2 + 0.5))
	for i = 0, n do
		local x = -len / 2 + 0.3 + i * (len - 0.6) / n
		trim(m, cf, x, 3.12, 0, 0.1, 0.18, d - 0.2, ALU, M.Metal, "Bracket")
		trim(
			m,
			at(cf, x, 2.6, -d / 2 + 0.36) * CFrame.Angles(math.rad(40), 0, 0),
			0,
			0,
			0,
			0.1,
			0.1,
			1.2,
			ALU,
			M.Metal,
			"Brace"
		)
	end
end

-- The bin station `w` wide on `cf`, its back at +z: a cabinet on a kick with two flaps in dark
-- surrounds, a shelf over it and the trays stacked there.
local function binStation(parent: Instance, cf: CFrame, w: number)
	local m = piece("BinStation", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.95, 0.05, w, 3.5, 1.5, WOOD, M.Wood, "Cabinet")
	trim(m, cf, 0, 0.1, 0.1, w - 0.1, 0.2, 1.3, dark(WOOD, 0.5), SMOOTH, "Kick")
	solid(m, cf, 0, 3.78, 0.05, w + 0.1, 0.16, 1.6, TOP, SMOOTH, "Top")
	for _, s in { -1, 1 } do
		local x = s * w / 4
		trim(m, cf, x, 2.7, -0.71, w / 2 - 0.3, 1.0, 0.03, INK, SMOOTH, "Mouth")
		trim(
			m,
			at(cf, x, 3.15, -0.74) * CFrame.Angles(math.rad(-10), 0, 0),
			0,
			-0.42,
			0,
			w / 2 - 0.4,
			0.84,
			0.03,
			STEEL,
			M.Metal,
			"Flap"
		)
		trim(m, cf, x, 1.2, -0.71, w / 2 - 0.3, 1.5, 0.02, pale(WOOD, 0.08), M.Wood, "Door")
		rod(m, at(cf, x, 1.85, -0.75), 0.06, 0.5, "x", STEEL, M.Metal, "Pull")
	end
	for i = 0, 3 do
		trim(
			m,
			cf,
			0,
			3.9 + i * 0.07,
			0.05,
			1.5,
			0.06,
			1.05,
			if i % 2 == 0 then Color3.fromRGB(110, 76, 58) else Color3.fromRGB(96, 66, 50),
			SMOOTH,
			"Tray"
		)
	end
end

-- The drinks machine on `cf` (a counter's top), its front -z: a steel cabinet over a drip tray,
-- five valves under a lit header, each with its lever and a badge of its drink's colour (soft
-- drinks: no marks, no letters), the ice chute between them; beside it the cups in their
-- tubes, a stack of lids and a box of straws.
local DRINKS = {
	Color3.fromRGB(96, 56, 36),
	Color3.fromRGB(226, 130, 44),
	Color3.fromRGB(120, 190, 90),
	Color3.fromRGB(230, 206, 90),
	Color3.fromRGB(80, 140, 210),
}
local function drinks(parent: Instance, cf: CFrame)
	local m = piece("DrinksMachine", parent)
	m.PrimaryPart = solid(m, cf, -0.5, 1.5, 0.25, 3.0, 2.2, 1.2, STEEL, M.Metal, "DrinksMachine")
	trim(m, cf, -0.5, 2.3, -0.36, 2.9, 0.5, 0.04, GLOW, M.Neon, "Light")
	trim(m, cf, -0.5, 2.3, -0.385, 2.5, 0.2, 0.012, ACCENT, SMOOTH, "Band")
	trim(m, cf, -0.5, 0.2, 0.1, 3.0, 0.4, 1.5, dark(STEEL, 0.25), M.Metal, "Base")
	trim(m, cf, -0.5, 0.42, -0.4, 2.8, 0.05, 0.5, INK, M.DiamondPlate, "DripTray")
	for i, col in DRINKS do
		local x = -0.5 + (i - 3) * 0.52
		trim(m, cf, x, 1.86, -0.37, 0.34, 0.3, 0.03, col, SMOOTH, "Badge")
		trim(m, cf, x, 1.52, -0.43, 0.2, 0.26, 0.16, INK, SMOOTH, "Valve")
		rod(m, at(cf, x, 1.34, -0.43), 0.1, 0.12, "y", STEEL, M.Metal, "Nozzle")
		trim(
			m,
			at(cf, x, 1.22, -0.5) * CFrame.Angles(math.rad(-18), 0, 0),
			0,
			-0.14,
			0,
			0.14,
			0.3,
			0.03,
			WHITE,
			SMOOTH,
			"Lever"
		)
	end
	trim(m, cf, -0.5, 1.0, -0.36, 0.5, 0.5, 0.03, INK, SMOOTH, "IceChute")
	for i = 0, 2 do
		rod(m, at(cf, 1.3 + i * 0.36, 0.75, 0.3), 0.34, 1.5, "y", pale(ALU, 0.5), M.Metal, "CupTube")
		rod(m, at(cf, 1.3 + i * 0.36, 0.06, 0.3), 0.3, 0.12, "y", WHITE, SMOOTH, "Cups")
	end
	rod(m, at(cf, 1.45, 0.22, -0.35), 0.44, 0.44, "y", WHITE, SMOOTH, "Lids")
	trim(m, cf, 2.0, 0.2, -0.35, 0.4, 0.4, 0.5, ACCENT, SMOOTH, "Straws")
	for i = -1, 1 do
		rod(m, at(cf, 2.0 + i * 0.09, 0.5, -0.35), 0.04, 0.3, "y", TOMATO, SMOOTH, "Straw")
	end
end

-- The menu board on `cf` (the middle of its foot, the faces -z), hung `drop` under the ceiling:
-- three lit panels in an aluminium frame, each what it sells as a plain shape over its lines.
local function menuBoard(parent: Instance, cf: CFrame, w: number, h: number, drop: number)
	local m = piece("MenuBoard", parent)
	m.PrimaryPart = trim(m, cf, 0, h / 2, 0.1, w, h, 0.2, ALU, M.Metal, "MenuBoard")
	local pw = w / 3
	for i, kind in { "burger", "fries", "cup" } do
		local c = at(cf, -w / 2 + (i - 0.5) * pw, h / 2, 0)
		-- (a printed panel under the room's lights, not a lit one: lit, its pictures are lost in the glare)
		trim(m, c, 0, 0, -0.02, pw - 0.24, h - 0.24, 0.04, PANEL, SMOOTH, "Panel")
		glyph(m, at(c, 0, h * 0.22, -0.05), kind, h * 0.4, ACCENT, PANEL)
		lines(m, at(c, 0, -h * 0.08, -0.045), pw - 0.7, 3, 0.26)
		for _, s in { -1, 1 } do
			rod(m, at(c, s * (pw / 2 - 0.5), h / 2 + drop / 2, 0.1), 0.06, drop, "y", STEEL, M.Metal, "Hanger")
		end
	end
	trim(m, cf, 0, -0.06, 0.1, w + 0.1, 0.12, 0.3, ACCENT, SMOOTH, "Band")
end

-- The kitchen ------------------------------------------------------------------------------------------------

-- The grill `w` wide on `cf`, its front -z, its back on the wall: a steel body on legs, the
-- griddle plate with patties and buns on it between splash guards, the grease trough, a row of
-- knobs; over it (`ceil` above the floor) the hood with its filters, its lamps and its duct.
local function grill(parent: Instance, cf: CFrame, w: number, ceil: number)
	local m = piece("Grill", parent)
	local d = 1.8
	m.PrimaryPart = solid(m, cf, 0, 2.0, 0, w, 2.2, d, STEEL, M.Metal, "Grill")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			rod(m, at(cf, sx * (w / 2 - 0.2), 0.45, sz * (d / 2 - 0.2)), 0.16, 0.9, "y", STEEL, M.Metal, "Leg")
		end
		trim(m, cf, sx * (w / 2 - 0.03), 3.3, 0.1, 0.06, 0.5, d - 0.2, STEEL, M.Metal, "Guard")
	end
	trim(m, cf, 0, 3.4, d / 2 - 0.03, w, 0.7, 0.06, STEEL, M.Metal, "Guard")
	trim(m, cf, 0, 3.13, 0.06, w - 0.16, 0.06, d - 0.3, Color3.fromRGB(44, 44, 46), M.Metal, "Griddle")
	trim(m, cf, 0, 3.08, -d / 2 + 0.1, w - 0.1, 0.1, 0.16, dark(STEEL, 0.4), M.Metal, "Trough")
	trim(m, cf, 0, 2.6, -d / 2 - 0.02, w - 0.1, 0.5, 0.04, dark(STEEL, 0.2), M.Metal, "Panel")
	local n = math.max(2, math.floor(w / 1.1))
	for i = 1, n do
		local x = -w / 2 + (i - 0.5) * w / n
		rod(m, at(cf, x, 2.6, -d / 2 - 0.08), 0.22, 0.1, "z", INK, SMOOTH, "Knob")
		trim(m, cf, x, 2.6, -d / 2 - 0.135, 0.04, 0.16, 0.012, WHITE, SMOOTH, "KnobMark")
	end
	local own = Parts.own(cf)
	for i = 1, 6 do
		local x = -w / 2 + 0.5 + ((i - 1) % 3) * 0.75
		local z = if i > 3 then 0.45 else -0.25
		rod(
			m,
			at(cf, x + own:NextNumber(-0.06, 0.06), 3.2, z),
			0.56,
			0.09,
			"y",
			if i % 3 == 0 then dark(PATTY, 0.2) else PATTY,
			M.Slate,
			"Patty"
		)
	end
	for i = 0, 1 do
		rod(m, at(cf, w / 2 - 0.6 - i * 0.7, 3.24, 0.3), 0.58, 0.16, "y", BUN, SMOOTH, "Bun")
	end
	trim(
		m,
		at(cf, w / 2 - 0.7, 3.2, -0.4) * CFrame.Angles(0, math.rad(24), 0),
		0,
		0,
		0,
		0.9,
		0.03,
		0.3,
		STEEL,
		M.Metal,
		"Spatula"
	)
	-- The hood: a canopy that widens downward, its filters sloping to the back, two lamps, the duct.
	local hy = 7.2
	solid(m, cf, 0, hy + 0.5, -0.1, w + 0.5, 1.0, d + 0.5, STEEL, M.Metal, "Hood")
	trim(m, cf, 0, hy - 0.05, -0.1, w + 0.6, 0.12, d + 0.6, dark(STEEL, 0.15), M.Metal, "HoodLip")
	local fn = math.max(2, math.floor(w / 1.3))
	for i = 1, fn do
		local x = -w / 2 + (i - 0.5) * w / fn
		local f = at(cf, x, hy + 0.3, 0.45) * CFrame.Angles(math.rad(-35), 0, 0)
		trim(m, f, 0, 0, 0, w / fn - 0.1, 0.05, 0.9, dark(STEEL, 0.35), M.DiamondPlate, "Filter")
	end
	for _, s in { -1, 1 } do
		trim(m, cf, s * w / 4, hy - 0.02, -0.5, 0.7, 0.06, 0.3, GLOW, M.Neon, "Light")
	end
	solid(m, cf, 0, (hy + 1.0 + ceil) / 2, 0.2, 1.4, ceil - hy - 1.0, 1.2, STEEL, M.Metal, "Duct")
	trim(m, cf, 0, hy + 1.06, 0.2, 1.6, 0.12, 1.4, dark(STEEL, 0.15), M.Metal, "DuctCollar")
end

-- The fryer `w` wide on `cf`, its front -z: two vats of oil, a wire basket hung over each on
-- the back rail, the controls, two doors with their handles, on legs.
local function fryer(parent: Instance, cf: CFrame, w: number)
	local m = piece("Fryer", parent)
	local d = 1.8
	m.PrimaryPart = solid(m, cf, 0, 1.9, 0, w, 2.4, d, STEEL, M.Metal, "Fryer")
	solid(m, cf, 0, 3.7, d / 2 - 0.1, w, 1.2, 0.2, STEEL, M.Metal, "FryerBack")
	local vw = w / 2 - 0.25
	for i, s in { -1, 1 } do
		local x = s * w / 4
		for _, sz in { -1, 1 } do
			rod(m, at(cf, x + s * 0.3, 0.35, sz * (d / 2 - 0.2)), 0.16, 0.7, "y", STEEL, M.Metal, "Leg")
		end
		trim(m, cf, x, 3.11, -0.05, vw, 0.03, d - 0.6, INK, SMOOTH, "Vat")
		trim(m, cf, x, 3.125, -0.05, vw - 0.12, 0.012, d - 0.72, Color3.fromRGB(190, 140, 50), M.Glass, "Oil")
		-- (a basket: a wire box hung on the rail, its handle forward)
		local by = if i == 1 then 3.5 else 3.2
		local c = at(cf, x, by, 0.1)
		for _, e in { -1, 1 } do
			trim(m, c, e * (vw / 2 - 0.12), 0, 0, 0.03, 0.4, 0.9, STEEL, M.DiamondPlate, "Basket")
			trim(m, c, 0, 0, e * 0.45, vw - 0.24, 0.4, 0.03, STEEL, M.DiamondPlate, "Basket")
		end
		trim(m, c, 0, -0.2, 0, vw - 0.24, 0.03, 0.9, STEEL, M.DiamondPlate, "Basket")
		rod(m, at(c, 0, 0.2, -0.8), 0.07, 0.8, "z", INK, SMOOTH, "BasketGrip")
		if i == 1 then
			trim(m, c, 0, -0.08, 0, vw - 0.34, 0.2, 0.8, CHEESE, SMOOTH, "Fries")
		end
		trim(m, cf, x, 1.5, -d / 2 - 0.015, vw, 1.5, 0.03, dark(STEEL, 0.12), M.Metal, "Door")
		rod(m, at(cf, x, 2.1, -d / 2 - 0.07), 0.06, vw - 0.5, "x", INK, SMOOTH, "Pull")
		rod(m, at(cf, x - 0.2, 2.7, -d / 2 - 0.04), 0.2, 0.08, "z", INK, SMOOTH, "Dial")
		trim(m, cf, x + 0.25, 2.7, -d / 2 - 0.02, 0.12, 0.12, 0.03, Color3.fromRGB(230, 120, 50), M.Neon, "Light")
	end
	rod(m, at(cf, 0, 4.0, d / 2 - 0.26), 0.07, w - 0.2, "x", STEEL, M.Metal, "Rail")
end

-- The prep table `w` long on `cf`, the pass at -z and the cook at +z: a steel top on four legs
-- with a shelf low between them, a board, a rail of six pans (leaves, tomato, cheese, onion,
-- pickle, sauce), a stack of wrappers; on the pass's sill (`sill` above the floor, `back` studs
-- to -z) two trays ready to go under two heat lamps hung `drop` from the ceiling.
local PANS = {
	LEAF,
	TOMATO,
	CHEESE,
	Color3.fromRGB(232, 226, 210),
	Color3.fromRGB(110, 140, 60),
	Color3.fromRGB(150, 56, 44),
}
local function prep(parent: Instance, cf: CFrame, w: number, sill: number, back: number, ceil: number)
	local m = piece("PrepTable", parent)
	local d = 1.6
	m.PrimaryPart = solid(m, cf, 0, 3.2, 0, w, 0.16, d, STEEL, M.Metal, "PrepTable")
	trim(m, cf, 0, 3.32, d / 2 - 0.04, w, 0.2, 0.08, STEEL, M.Metal, "Upstand")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			solid(m, cf, sx * (w / 2 - 0.2), 1.56, sz * (d / 2 - 0.2), 0.2, 3.12, 0.2, STEEL, M.Metal, "TableLeg")
			rod(m, at(cf, sx * (w / 2 - 0.2), 0.04, sz * (d / 2 - 0.2)), 0.3, 0.08, "y", INK, SMOOTH, "Glide")
		end
	end
	trim(m, cf, 0, 0.9, 0, w - 0.5, 0.1, d - 0.3, dark(STEEL, 0.15), M.Metal, "Undershelf")
	for i = 0, 2 do
		trim(m, cf, -w / 2 + 1.2 + i * 1.3, 1.3, 0, 1.0, 0.7, 0.9, Parts.C.Cardboard, SMOOTH, "Carton")
	end
	trim(m, cf, -w / 2 + 1.5, 3.31, 0, 1.8, 0.06, 1.1, Color3.fromRGB(232, 228, 214), SMOOTH, "Board")
	for i, col in PANS do
		local x = -w / 2 + 3.2 + (i - 1) * 0.62
		trim(m, cf, x, 3.33, 0.3, 0.56, 0.1, 0.8, dark(STEEL, 0.3), M.Metal, "Pan")
		trim(m, cf, x, 3.385, 0.3, 0.46, 0.012, 0.7, col, SMOOTH, "PanFill")
	end
	for i = 0, 3 do
		trim(m, cf, w / 2 - 1.0, 3.3 + i * 0.03, -0.2, 0.9, 0.025, 0.9, pale(BUN, 0.6 - i * 0.05), SMOOTH, "Wrapper")
	end
	-- The pass: a steel sill through the wall, the trays on it, the lamps over them.
	local py = sill
	solid(m, cf, 0, py - 0.06, -back, w - 0.2, 0.12, 1.2, STEEL, M.Metal, "PassSill")
	for i, x in { -w / 4, w / 4 } do
		tray(m, at(cf, x, py, -back) * CFrame.Angles(0, math.rad(if i == 1 then 8 else -6), 0), DRINKS[i + 1])
		local lamp = at(cf, x, py + 2.3, -back + 0.6)
		rod(m, at(lamp, 0, (ceil - py - 2.3) / 2 + 0.2, 0), 0.06, ceil - py - 2.3, "y", STEEL, M.Metal, "LampStem")
		rod(m, at(lamp, 0, 0.3, 0), 0.5, 0.4, "y", STEEL, M.Metal, "LampShade")
		rod(m, at(lamp, 0, 0.1, 0), 0.9, 0.16, "y", STEEL, M.Metal, "LampShade")
		rod(m, at(lamp, 0, 0.0, 0), 0.6, 0.06, "y", Color3.fromRGB(255, 170, 90), M.Neon, "Light")
	end
end

-- Outside -----------------------------------------------------------------------------------------------------

-- An arrow painted on the paving at `cf` (on its top), pointing -z.
local function arrow(parent: Instance, cf: CFrame)
	Parts.deco(parent, V3(0.6, 0.04, 3.2), at(cf, 0, 0.02, 0.8), K.Stripe, SMOOTH, { Name = "Stripe" })
	for _, s in { -1, 1 } do
		Parts.deco(
			parent,
			V3(0.6, 0.04, 2.0),
			at(cf, s * 0.6, 0.02, -0.9) * CFrame.Angles(0, s * math.rad(40), 0),
			K.Stripe,
			SMOOTH,
			{ Name = "Stripe" }
		)
	end
end

-- The order board on `cf` (the kerb), its face -z: a lit menu cabinet on a post under a small
-- hood, and beside it at +x the speaker post (a grille, a lit button, a little screen). One
-- Model a car knocks down (Career/Ram's "Sign").
local function orderBoard(parent: Instance, cf: CFrame)
	local m = piece("OrderBoard", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.4, 0.1, 0.5, 2.8, 0.4, ALU, M.Metal, "Post")
	trim(m, cf, 0, 0.08, 0.1, 1.2, 0.16, 0.9, ALU, M.Metal, "Foot")
	local c = at(cf, 0, 4.7, 0)
	solid(m, c, 0, 0, 0.14, 3.6, 3.8, 0.28, ALU, M.Metal, "Cabinet")
	-- (lit from behind, but low: at a sign's full glow its pictures are lost from the wheel)
	trim(m, c, 0, 0, -0.02, 3.3, 3.5, 0.04, BOARD, M.Neon, "LightBox")
	for i, kind in { "burger", "fries", "cup" } do
		local y = 1.75 - (i - 0.5) * 1.16
		glyph(m, at(c, -1.0, y, -0.045), kind, 0.9, ACCENT, BOARD)
		lines(m, at(c, 0.55, y + 0.2, -0.045), 1.7, 2, 0.3)
	end
	trim(m, c, 0, 2.0, -0.25, 3.9, 0.14, 0.9, ACCENT, M.Metal, "Hood")
	-- The speaker post.
	local s = at(cf, 2.9, 0, 0)
	solid(m, s, 0, 1.9, 0.1, 0.9, 3.8, 0.6, ACCENT, M.Metal, "Speaker")
	trim(m, s, 0, 0.08, 0.1, 1.2, 0.16, 0.9, ALU, M.Metal, "Foot")
	trim(m, s, 0, 2.9, -0.21, 0.66, 0.6, 0.02, INK, M.DiamondPlate, "Grille")
	trim(m, s, 0, 2.2, -0.21, 0.6, 0.4, 0.02, Color3.fromRGB(70, 96, 120), M.Neon, "LightBox")
	rod(m, at(s, 0, 1.7, -0.22), 0.22, 0.05, "z", Color3.fromRGB(230, 120, 50), M.Neon, "LightBox")
	trim(m, s, 0, 3.86, 0.05, 1.0, 0.12, 0.8, ALU, M.Metal, "Cap")
	Parts.breakable(m, "Sign")
end

-- The clearance bar across the lane's mouth: two posts `span` apart (along x, about `cf` on the
-- paving), a beam over them `h` up and a striped bar hung under it on two chains.
local function clearance(parent: Instance, cf: CFrame, span: number, h: number)
	local m = piece("ClearanceBar", parent)
	for _, s in { -1, 1 } do
		local p = post(m, at(cf, s * span / 2, h / 2, 0), 0.5, h, ACCENT, M.Metal, "Post")
		if s == -1 then
			m.PrimaryPart = p
		end
		rod(m, at(cf, s * span / 2, 0.1, 0), 1.0, 0.2, "y", ALU, M.Metal, "Flange")
		rod(m, at(cf, s * (span / 2 - 1.2), h - 0.75, 0), 0.05, 1.1, "y", STEEL, M.Metal, "Chain")
	end
	trim(m, cf, 0, h, 0, span + 0.6, 0.4, 0.4, ACCENT, M.Metal, "Beam")
	rod(m, at(cf, 0, h - 1.4, 0), 0.36, span - 1.6, "x", CHEESE, SMOOTH, "Bar")
	local n = math.floor((span - 1.6) / 1.4)
	for i = 1, n do
		rod(
			m,
			at(cf, -(span - 1.6) / 2 + (i - 0.5) * (span - 1.6) / n, h - 1.4, 0),
			0.37,
			0.4,
			"x",
			INK,
			SMOOTH,
			"BarBand"
		)
	end
	Parts.breakable(m, "Sign")
end

-- The pylon sign by the road on `cf` (the paving), its faces -z and +z: a concrete base, two
-- legs, a lit cabinet with what the place sells on both faces and, on top of it, a burger.
local function pylon(parent: Instance, cf: CFrame)
	local m = piece("PylonSign", parent)
	solid(m, cf, 0, 0.5, 0, 4.4, 1.0, 1.8, K.Concrete, M.Concrete, "SignBase")
	for _, s in { -1, 1 } do
		solid(m, cf, s * 1.5, 6.0, 0, 0.5, 10, 0.5, ALU, M.Metal, "SignLeg")
		trim(m, cf, s * 1.5, 1.1, 0, 0.9, 0.2, 0.9, ALU, M.Metal, "LegPlate")
	end
	trim(m, cf, 0, 7.0, 0, 2.6, 0.24, 0.3, ALU, M.Metal, "Tie")
	m.PrimaryPart = solid(m, cf, 0, 13.0, 0, 6.4, 4.0, 0.9, ACCENT, M.Metal, "SignCabinet")
	for _, turn in { 0, math.pi } do
		signFace(m, at(cf, 0, 13.0, 0) * CFrame.Angles(0, turn, 0) * CFrame.new(0, 0, -0.5), 5.8, 3.4, 0.05, {
			"burger",
			"fries",
			"cup",
		})
	end
	trim(m, cf, 0, 15.1, 0, 4.0, 0.2, 1.4, ALU, M.Metal, "Plinth")
	burger(m, at(cf, 0, 15.2, 0), 4.4)
end

-- Where a burger is bought (Career/Diner hangs its prompt on the part): tagged, with the place
-- it's of; `drive`: one a driver can reach from the wheel.
local function orderPoint(p: BasePart, id: string, drive: boolean?)
	p:SetAttribute("HouseId", id)
	if drive then
		p:SetAttribute("DriveUp", true)
	end
	CollectionService:AddTag(p, BurgerPlace.ORDER_TAG)
end

-- The lot: the paving, the car park, the lane's paint and what stands on it.
local function lot(b: Kit.B, XR: number, FE: number, roadEdge: number)
	local grounds = b.grounds
	local XL, BE = LEFT, BACK
	Kit.paint(b, XL + 1, FE + 1, XR - 1, BE - 1, M.Concrete)
	Kit.slab(b, grounds, XL, XR, FE, BE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Forecourt" })
	if roadEdge < FE - 0.5 then
		Kit.slab(b, grounds, XL + 2, XR - 2, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Apron" })
	end
	-- The walks: in front, down the left side; the kerb behind (the order board's) and the
	-- narrow one under the pick-up window.
	local walk = { Name = "Walk" }
	Kit.slab(b, grounds, SX0 - 3.6, SX1 + IN, SZ0 - 4, SZ0 - IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, walk)
	Kit.slab(b, grounds, SX0 - 3.6, SX0 - IN, SZ0 - IN, SZ1 + IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, walk)
	Kit.slab(b, grounds, SX0 - 3.6, LANE_X, SZ1 + IN, LANE_Z, 0.5, 1.5, K.Concrete, M.Concrete, nil, walk)
	Kit.slab(b, grounds, SX1 + IN, LANE_X, SZ0 - 4, SZ1 + IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, walk)
	-- The car park: four bays nose in to the left edge, a wheel stop in each.
	for i = 0, 4 do
		local z = -13 + i * 8
		Kit.stripe(b, grounds, XL + 1, XL + 13, z - 0.15, z + 0.15, 0.2)
		if i < 4 then
			OutLooks.wheelStop(grounds, Kit.cf(b, XL + 2.4, 0.2, z + 4, math.pi / 2), 4.4)
		end
	end
	-- The lane: arrows along it, the clearance bar at its mouth, the order board on the kerb.
	arrow(grounds, Kit.cf(b, SX0 - 12, 0.2, LANE_Z + LANE_W / 2, -math.pi / 2))
	arrow(grounds, Kit.cf(b, 12, 0.2, LANE_Z + LANE_W / 2, -math.pi / 2))
	arrow(grounds, Kit.cf(b, LANE_X + LANE_W / 2, 0.2, 2, 0))
	arrow(grounds, Kit.cf(b, LANE_X + LANE_W / 2, 0.2, SZ0 - 8, 0))
	clearance(grounds, Kit.cf(b, SX0 - 5.2, 0.2, LANE_Z + LANE_W / 2 - 0.1, math.pi / 2), LANE_W - 0.8, 11)
	orderBoard(grounds, Kit.cf(b, 5.6, 0.5, SZ1 + IN + 0.9, math.pi))
	for _, x in { 0.2, 8.0 } do
		if not OutLooks.bollard(grounds, Kit.cf(b, x, 0.5, LANE_Z - 0.5), 3, 0.5, C.Yellow) then
			Kit.column(b, grounds, x, 0.5, LANE_Z - 0.5, 3, 0.5, C.Yellow, M.Metal)
		end
	end
	for _, z in { PICKUP_Z - 3.2, PICKUP_Z + 3.2 } do
		if not OutLooks.bollard(grounds, Kit.cf(b, LANE_X - 0.5, 0.5, z), 3, 0.5, C.Yellow) then
			Kit.column(b, grounds, LANE_X - 0.5, 0.5, z, 3, 0.5, C.Yellow, M.Metal)
		end
	end
	-- A hedge along the right edge, the dumpster on its pad at the back left, two lamps.
	if XR - (LANE_X + LANE_W) > 3 then
		-- (short of the lane's corner: a long car swings wide there, and the paving's open to the plot's edges)
		Kit.hedge(b, grounds, XR - 3, XR - 0.8, SZ0 - 2, SZ1 - 2, 2.6)
	end
	local green = Color3.fromRGB(46, 84, 62)
	Kit.dbox(b, grounds, XL + 1.4, XL + 9, 0.2, 0.23, BE - 5, BE - 0.6, K.Concrete, M.Concrete)
	if not OutLooks.dumpster(grounds, Kit.cf(b, XL + 5.2, 0.23, BE - 2.6), 6, 3, 4.17, green) then
		Kit.box(b, grounds, XL + 2.2, XL + 8.2, 0.23, 4.4, BE - 4.1, BE - 1.1, green, M.Metal, { Name = "Dumpster" })
	end
	Kit.lampPost(b, grounds, XL + 1.5, 3, 16, V3(1, 0, 0), 40, 1.6, { angle = 120 })
	Kit.lampPost(b, grounds, XL + 11, BE - 1.2, 16, V3(1, 0, -1), 40, 1.6, { angle = 120 })
	pylon(grounds, Kit.cf(b, XL + 6, 0.2, FE + 3.5))
	-- By the door: two planters, a bin.
	local pot = Color3.fromRGB(96, 92, 86)
	for _, x in { DOOR_X - 3.6, DOOR_X + 3.6 } do
		if not OutLooks.planter(grounds, Kit.cf(b, x, 0.5, SZ0 - 1.5), 1.6, 1.8, 1.8, pot, K.Hedge) then
			Kit.box(b, grounds, x - 0.8, x + 0.8, 0.5, 2.3, SZ0 - 2.3, SZ0 - 0.7, pot, M.Concrete, { Name = "Planter" })
		end
	end
	if not Parts.breakable(Parts.store("TrashCan", grounds, Kit.cf(b, 9, 0.5, SZ0 - 1.4), 2.6), "Bin") then
		local can = Parts.model("TrashCan", grounds)
		Kit.column(b, can, 9, 0.5, SZ0 - 1.4, 2.6, 1.3, INK, M.Metal)
		Parts.breakable(can, "Bin")
	end
end

-- The walls, the roof and what's on them.
local function walls(b: Kit.B)
	local shell = b.shell
	Kit.box(b, shell, SX0 - IN, SX1 + IN, -0.8, FLOOR - 0.2, SZ0 - IN, SZ1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	Kit.box(b, shell, SX0 - IN, SX1 + IN, FLOOR - 0.2, FLOOR, SZ0 - IN, SZ1 + IN, TILE, SMOOTH, { Name = "Floor" })
	b.model.PrimaryPart = shell:FindFirstChild("Foundation") :: BasePart
	local function glass(c: number, w: number): Kit.Op
		return { c = c, w = w, kind = "store", bottom = 1.0, top = 8.8 }
	end
	Kit.shell(b, (SX0 + SX1) / 2, (SZ0 + SZ1) / 2, SX1 - SX0, SZ1 - SZ0, FLOOR, H, 0, BRICK, M.Brick, INNER, {
		front = {
			glass(-4.4, 6.4),
			glass(2.4, 6.4),
			glass(9.2, 6.4),
			{ c = DOOR_X, w = 4.4, kind = "door", style = "glass", doorKind = "Front", label = "Front door" },
		},
		left = {
			glass(-8.4, 6.4),
			glass(-1.6, 6.4),
			{ c = 6, w = 3, kind = "window", bottom = 4.2, top = 7.0 },
		},
		right = {
			{ c = PICKUP_Z, w = 3.6, kind = "window", bottom = 3.0, top = 6.6 },
		},
		back = {
			{
				c = 16.6,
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
	-- The wall between the counter and the kitchen: the pass, and a doorway at the right.
	Kit.wall(b, {
		a = V(SX0, PART_Z),
		b = V(SX1, PART_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		inset = IN,
		color = INNER,
		ops = {
			{ c = 5, w = 9, kind = "gap", bottom = 3.4, top = 6.8, sill = false },
			{ c = 17, w = 3.6, kind = "arch" },
		},
	})
	-- Roof and parapet, the green band, the awning over the front walk.
	local roofY = FLOOR + H + 0.6
	Kit.box(b, shell, SX0 - IN, SX1 + IN, FLOOR + H, roofY, SZ0 - IN, SZ1 + IN, INNER, SMOOTH, { Name = "Roof" })
	for _, r in
		{
			{ SX0 - IN, SX1 + IN, SZ0 - IN, SZ0 },
			{ SX0 - IN, SX1 + IN, SZ1, SZ1 + IN },
			{ SX0 - IN, SX0, SZ0, SZ1 },
			{ SX1, SX1 + IN, SZ0, SZ1 },
		}
	do
		Kit.dbox(b, shell, r[1], r[2], roofY, roofY + 1.0, r[3], r[4], BRICK, M.Brick)
	end
	Kit.dbox(b, shell, SX0 - IN, SX1 + IN, FLOOR + 9.8, roofY + 1.0, SZ0 - IN - 0.08, SZ0 - IN, ACCENT, SMOOTH)
	Kit.dbox(b, shell, SX0 - IN - 0.08, SX0 - IN, FLOOR + 9.8, roofY + 1.0, SZ0 - IN, SZ1 + IN, ACCENT, SMOOTH)
	Kit.dbox(b, shell, SX1 + IN, SX1 + IN + 0.08, FLOOR + 9.8, roofY + 1.0, SZ0 - IN, SZ1 + IN, ACCENT, SMOOTH)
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
	-- The sign on the roof's front edge; a smaller one on the right wall, over the lane.
	local sign = piece("RoofSign", shell)
	sign.PrimaryPart = signFace(sign, Kit.cf(b, 6, roofY + 2.6, SZ0 - 0.2), 9, 2.8, 0.5, { "burger", "fries", "cup" })
	for _, x in { 2.5, 9.5 } do
		trim(sign, Kit.cf(b, x, roofY + 0.6, SZ0 + 0.05), 0, 0, 0, 0.3, 1.4, 0.3, ALU, M.Metal, "Standoff")
	end
	local side = piece("WallSign", shell)
	side.PrimaryPart = signFace(
		side,
		Kit.cf(b, SX1 + IN, FLOOR + 8.4, -3, -math.pi / 2) * CFrame.new(0, 0, -0.3),
		3.2,
		2.6,
		0.3,
		{ "burger" }
	)
	-- The pick-up window: a steel shelf under it, an awning over it.
	local shelf = Kit.box(
		b,
		shell,
		SX1 + IN,
		SX1 + IN + 1.0,
		FLOOR + 2.86,
		FLOOR + 3.0,
		PICKUP_Z - 2.0,
		PICKUP_Z + 2.0,
		STEEL,
		M.Metal,
		{ Name = "PickupShelf" }
	)
	orderPoint(shelf, b.id, true)
	for _, z in { PICKUP_Z - 1.6, PICKUP_Z + 1.6 } do
		Parts.deco(
			shell,
			V3(0.1, 0.1, 1.2),
			Kit.cf(b, SX1 + IN + 0.45, FLOOR + 2.45, z, math.pi / 2) * CFrame.Angles(math.rad(-40), 0, 0),
			ALU,
			M.Metal,
			{ Name = "Brace" }
		)
	end
	Kit.box(b, shell, SX1 + IN, SX1 + IN + 2.4, FLOOR + 7.4, FLOOR + 7.7, PICKUP_Z - 3, PICKUP_Z + 3, ACCENT, M.Metal, {
		Name = "Awning",
	})
	Kit.dbox(
		b,
		shell,
		SX1 + IN + 2.3,
		SX1 + IN + 2.44,
		FLOOR + 7.0,
		FLOOR + 7.7,
		PICKUP_Z - 3,
		PICKUP_Z + 3,
		WHITE,
		M.Metal
	)
	-- On the roof and the walls: the coolers' condenser, the grill's and the fryer's exhausts,
	-- the meter and its mast; a lamp over the door, one over the lane each side.
	OutLooks.condenser(shell, Kit.cf(b, 14, roofY, 0), 4.6, 3.2, 2.4)
	OutLooks.roofVent(shell, Kit.cf(b, 0.2, roofY, 14.2), 1.6, 2.6)
	OutLooks.roofVent(shell, Kit.cf(b, 5, roofY, 14.2), 1.0, 1.8)
	OutLooks.meter(shell, Kit.cf(b, SX0 - IN, FLOOR + 4.6, 12.5, math.pi / 2), 7.2, 4.2)
	Kit.spot(b, shell, V3(DOOR_X, FLOOR + 9.3, SZ0 - 2.0), V3(DOOR_X, 0, SZ0 - 3), 20, 120, 1.0, {
		head = V3(1.0, 1.0, 0.2),
		color = GLOW,
		headColor = GLOW,
	})
	Kit.wallPack(b, shell, V3(SX1 + IN + 0.4, FLOOR + 8.6, 4), V3(1, 0, 0), 28, 1.2)
	Kit.wallPack(b, shell, V3(8, FLOOR + 8.6, SZ1 + IN + 0.4), V3(0, 0, 1), 28, 1.2)
end

-- The dining room: the booths, the bar at the window, the tables, the bins.
local function dining(b: Kit.B)
	local inner = b.interior
	local bx = (SX0 + IN + 0.1 + SX0 + IN + 4.3) / 2 -- (a booth's middle: 4.2 long from the left wall)
	for i, z in { -8.4, -2.5 } do
		bench(inner, Kit.cf(b, bx, FLOOR, z - 2.25, math.pi), 4.2, -1)
		boothTable(inner, Kit.cf(b, bx, FLOOR, z), 4.2, 1.8, if i == 1 then DRINKS[2] else nil)
		bench(inner, Kit.cf(b, bx, FLOOR, z + 2.25), 4.2, 1)
	end
	windowBar(inner, Kit.cf(b, 5, FLOOR, SZ0 + IN + 0.65), 14.8, 1.3)
	for _, x in { -0.9, 2.1, 5.1, 8.1, 11.1 } do
		stool(inner, Kit.cf(b, x, FLOOR, SZ0 + IN + 2.0))
	end
	for i, x in { 3, 10.5 } do
		roundTable(inner, Kit.cf(b, x, FLOOR, -4.2), 3.4, if i == 2 then DRINKS[5] else nil)
		for k = 0, 3 do
			local a = k * math.pi / 2 + math.rad(if i == 1 then 8 else -6)
			chair(
				inner,
				Kit.cf(b, x, FLOOR, -4.2) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 2.3),
				if (k + i) % 2 == 0 then ACCENT else dark(WOOD, 0.1)
			)
		end
	end
	binStation(inner, Kit.cf(b, SX1 - IN - 0.85, FLOOR, -9.8, math.pi / 2), 2.6)
	-- A mat inside the door, a band of darker tile down the room; a poster of the house special.
	Kit.dbox(b, inner, DOOR_X - 1.9, DOOR_X + 1.9, FLOOR, FLOOR + 0.04, SZ0 + IN, SZ0 + 3, INK, M.Fabric)
	Kit.dbox(b, inner, SX0 + IN, SX1 - IN, FLOOR, FLOOR + 0.02, 1.2, 2.6, ACCENT, SMOOTH)
	local poster = piece("Poster", inner)
	local pc = Kit.cf(b, SX1 - IN - 0.02, FLOOR + 5.6, -3.4, math.pi / 2)
	poster.PrimaryPart = trim(poster, pc, 0, 0, 0.04, 3.0, 3.6, 0.06, ALU, M.Metal, "Frame")
	trim(poster, pc, 0, 0, 0.0, 2.7, 3.3, 0.04, pale(BUN, 0.7), SMOOTH, "Print")
	glyph(poster, at(pc, 0, 0.3, -0.03), "burger", 1.9, PATTY, pale(BUN, 0.7))
	lines(poster, at(pc, 0, -1.0, -0.03), 1.8, 2, 0.3)
end

-- The counter: its two runs, the register, the order pad, the drinks; the menu board over it.
-- Returns the cashier's post.
local function counter(b: Kit.B): CFrame
	local inner = b.interior
	local look = { color = WOOD, material = M.Wood, top = K.Marble, topMaterial = M.Marble, inlay = STEEL }
	for _, r in { { SX0 + IN, 3.0 }, { 3.0, 13.6 }, { 17.0, SX1 - IN } } do
		local x0, x1 = r[1], r[2]
		if not ShopLooks.counter(inner, Kit.cf(b, (x0 + x1) / 2, FLOOR, COUNTER_Z), x1 - x0, 1.8, COUNTER_H, look) then
			Kit.box(b, inner, x0, x1, FLOOR, FLOOR + COUNTER_H, COUNTER_Z - 0.9, COUNTER_Z + 0.9, WOOD, M.Wood, {
				Name = "Counter",
			})
		end
	end
	local loot: { CFrame } = {}
	local top = FLOOR + COUNTER_H
	local tillCf = Kit.cf(b, 8.3, top, COUNTER_Z + 0.1, math.pi)
	if Kit.real then
		table.insert(loot, tillCf) -- (the register is the till itself, always there: Career/LootPlaces)
		Kit.mark(loot, "register")
	elseif not Kit.store("CashRegister", inner, tillCf, V3(1.8, 1.4, 1.6)) then
		Parts.part(inner, V3(1.6, 0.6, 1.4), tillCf * CFrame.new(0, 0.3, 0), C.Black, SMOOTH, { Name = "Till" })
	end
	table.insert(loot, Kit.cf(b, 11.6, top, COUNTER_Z + 0.2, math.pi)) -- (the tips)
	-- The order pad: where a burger's bought at the counter.
	local pad = piece("OrderPad", inner)
	local pc = Kit.cf(b, 5.4, top, COUNTER_Z - 0.4)
	local body = solid(pad, pc, 0, 0.25, 0, 0.7, 0.5, 0.5, INK, SMOOTH, "OrderPad")
	pad.PrimaryPart = body
	trim(
		pad,
		at(pc, 0, 0.56, -0.02) * CFrame.Angles(math.rad(-35), 0, 0),
		0,
		0,
		0,
		0.6,
		0.04,
		0.5,
		GLOW,
		M.Neon,
		"Light"
	)
	orderPoint(body, b.id)
	local ready = piece("Ready", inner)
	ready.PrimaryPart =
		trim(ready, Kit.cf(b, -3.2, top, COUNTER_Z), 0, 0.01, 0, 0.1, 0.02, 0.1, K.Marble, SMOOTH, "Mark")
	tray(ready, Kit.cf(b, -3.2, top, COUNTER_Z, math.rad(170)), DRINKS[3])
	drinks(inner, Kit.cf(b, 19.3, top, COUNTER_Z + 0.1))
	menuBoard(inner, Kit.cf(b, 5, FLOOR + 7.4, COUNTER_Z + 1.4), 10.8, 2.6, H - 10)
	local post0 = Kit.facing(b, 8.3, FLOOR, COUNTER_Z + 2.5, 8.3, COUNTER_Z)
	Kit.room(b, "burger counter", 0, loot, { post0 })
	return post0
end

-- The kitchen: the grill, the fryer, the prep table at the pass, the fridge, the stock, the
-- safe, the pick-up window's counter and its register. Returns the window worker's post.
local function kitchen(b: Kit.B): CFrame
	local inner = b.interior
	local backIn = SZ1 - IN
	local loot: { CFrame } = {}
	Kit.piece(b, inner, "fridge", -5.6, FLOOR, backIn - 1.5, 0)
	grill(inner, Kit.cf(b, 0.2, FLOOR, backIn - 0.9), 5, H)
	fryer(inner, Kit.cf(b, 5, FLOOR, backIn - 0.9), 3.4)
	Kit.add(loot, Kit.piece(b, inner, "shelfrack", 10.4, FLOOR, backIn - 1.0, 0, { w = 5 }).loot)
	Kit.mark(loot, "shelf", 2)
	prep(inner, Kit.cf(b, 5, FLOOR, PART_Z + IW + 0.8), 9, 3.4, 1.05, H)
	-- The pick-up window's counter, against the right wall; its register.
	local look = { color = WOOD, material = M.Wood, top = STEEL, topMaterial = M.Metal, wall = true }
	if not ShopLooks.counter(inner, Kit.cf(b, SX1 - IN - 0.8, FLOOR, PICKUP_Z, math.pi / 2), 3.6, 1.6, 3.0, look) then
		Kit.box(b, inner, SX1 - IN - 1.6, SX1 - IN, FLOOR, FLOOR + 3.0, PICKUP_Z - 1.8, PICKUP_Z + 1.8, WOOD, M.Wood, {
			Name = "Counter",
		})
	end
	local tillCf = Kit.cf(b, SX1 - IN - 0.8, FLOOR + 3.0, PICKUP_Z - 1.0, math.pi / 2)
	if Kit.real then
		table.insert(loot, tillCf)
		Kit.mark(loot, "register")
		Kit.safe(b, inner, SX1 - IN - 1.1, FLOOR, backIn - 1.25, math.pi / 2, 0.75) -- (the takings: Career/LootPlaces)
	elseif not Kit.store("CashRegister", inner, tillCf, V3(1.8, 1.4, 1.6)) then
		Parts.part(inner, V3(1.6, 0.6, 1.4), tillCf * CFrame.new(0, 0.3, 0), C.Black, SMOOTH, { Name = "Till" })
	end
	local bag = piece("BagToGo", inner)
	local bc = Kit.cf(b, SX1 - IN - 0.7, FLOOR + 3.0, PICKUP_Z + 1.0, math.rad(20))
	bag.PrimaryPart = trim(bag, bc, 0, 0.45, 0, 0.7, 0.9, 0.45, pale(BUN, 0.45), SMOOTH, "Bag")
	trim(bag, bc, 0, 0.95, 0, 0.72, 0.14, 0.2, pale(BUN, 0.35), SMOOTH, "BagFold")
	cup(bag, at(bc, 0.1, 0, -0.75), 0.8, DRINKS[1])
	Parts.store("FireExtinguisher", inner, Kit.cf(b, 13.9, FLOOR, PART_Z + IW + 0.5), 2.0)
	local post0 = Kit.facing(b, SX1 - IN - 3.0, FLOOR, PICKUP_Z, SX1, PICKUP_Z)
	Kit.room(b, "burger kitchen", 0, loot, { post0 })
	return post0
end

function BurgerPlace.build(parent: Instance, plot: Kit.Plot): { [string]: any }?
	if not BurgerPlace.ON then
		return nil
	end
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "BurgerPlace",
		name = "the burger place",
		kind = BurgerPlace.KIND,
		tier = 0.4,
		floors = 1,
		seed = 4409,
		trim = WHITE,
	})
	local house = b.house
	-- The plot's left and back edges are where the numbers above say: a deeper plot gets a
	-- deeper apron in front, a wider one more room right of the lane.
	b.frame = plot.cf * CFrame.new(-W / 2 - LEFT, 0, D / 2 - BACK)
	local FE = BACK - D -- the plot's front edge (local)
	local XR = LEFT + W -- its right edge
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)

	lot(b, XR, FE, roadEdge)
	walls(b)
	dining(b)
	local cashier = counter(b)
	local worker = kitchen(b)
	house.posts = { cashier, worker }

	-- The ceiling lights: warm over the tables and the counter, cold in the kitchen.
	local inner = b.interior
	for _, p in { { -2, -6 }, { 8, -6 }, { 17, -5 }, { 6.5, 5.8 } } do
		Kit.ceiling(b, inner, p[1], FLOOR + H, p[2], 22, {
			panel = V3(4, 0.15, 1.2),
			color = Color3.fromRGB(255, 232, 200),
			brightness = 0.8,
		})
	end
	for _, x in { 2, 15 } do
		Kit.ceiling(b, inner, x, FLOOR + H, 12.4, 18, { panel = V3(4, 0.15, 0.8), color = COLD, brightness = 0.9 })
	end

	-- Inside boxes, the camera; corners (the staff's places to cower), the front (cops), the leash.
	Kit.inside(b, SX0 + IN, SX1 - IN, FLOOR, FLOOR + H, SZ0 + IN, PART_Z - IW, 0)
	Kit.inside(b, SX0 + IN, SX1 - IN, FLOOR, FLOOR + H, PART_Z + IW, SZ1 - IN, 0)
	Kit.camera(b, V3(SX1 - IN - 1.2, FLOOR + 9.4, SZ0 + 1.2), V3(8, FLOOR, COUNTER_Z - 1), V3(1, 0, 0))
	for _, p in { { 19.8, -5.5 }, { -5.8, 1.4 }, { -5.8, 11.6 }, { 13.6, 11.8 } } do
		Kit.corner(b, p[1], FLOOR, p[2])
	end
	house.front = Kit.facing(b, DOOR_X, 0.5, SZ0 - 2.4, DOOR_X, SZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	-- (the lane, for whoever wants to drive it or draw it: its way in, the order board, the
	-- pick-up window and its way out, each a spot on the paving facing the way a car goes)
	local mid = LANE_W / 2
	house.laneWidth = LANE_W
	house.driveThru = {
		Kit.facing(b, SX0 - 12, 0.2, LANE_Z + mid, SX0, LANE_Z + mid),
		Kit.facing(b, 5.6, 0.2, LANE_Z + mid, SX1, LANE_Z + mid),
		Kit.facing(b, LANE_X + mid, 0.2, PICKUP_Z, LANE_X + mid, SZ0),
		Kit.facing(b, LANE_X + mid, 0.2, FE + 2, LANE_X + mid, FE - 10),
	}
	-- (places to stand and look, for a test or a picture: Career/Diner's `diner go <name>`)
	house.views = {
		front = Kit.facing(b, 2, 3, FE - 14, 8, SZ0),
		door = Kit.facing(b, DOOR_X, FLOOR + 3, SZ0 - 5, DOOR_X, SZ0),
		inside = Kit.facing(b, DOOR_X + 2, FLOOR + 3, SZ0 + 3, 0, COUNTER_Z),
		counter = Kit.facing(b, 8.3, FLOOR + 3, COUNTER_Z - 3.2, 8.3, COUNTER_Z),
		kitchen = Kit.facing(b, 17, FLOOR + 3, PART_Z + 3.4, 0, PART_Z + 3.4),
		lane = Kit.facing(b, SX0 - 10, 3, LANE_Z + mid, SX1, LANE_Z + mid),
		board = Kit.facing(b, 5.6, 3, LANE_Z + mid + 2, 5.6, SZ1),
		window = Kit.facing(b, LANE_X + mid, 3, PICKUP_Z, SX1, PICKUP_Z),
		sign = Kit.facing(b, LEFT + 20, 3, FE - 12, LEFT + 6, FE + 3.5),
		side = Kit.facing(b, XR + 6, 3, FE - 6, SX1, 4),
	}
	return Kit.finish(b)
end

return BurgerPlace
