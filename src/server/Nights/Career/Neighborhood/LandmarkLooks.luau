-- ModuleScript → Server.Nights.Career.Neighborhood.LandmarkLooks
-- The new looks of what the landmarks' files still laid down as boxes (2026-12-18): the police
-- station's lobby (its front desk and gate, the waiting seats, the vending machine, the water
-- cooler, the boards, the plants), the estate's pedestals, tables, sideboards and cellar racks,
-- and a few fittings (the cellar boiler's flue, the brackets under a wall handrail). The owner:
-- "just go through a complete pass of the entire game and all the indoor parts and make any
-- furniture, objects in basements, attics, rooms, bathrooms, kitchens and whatever more detailed
-- like i said, whether it's objects we can't grab, or grabbable ones, or furniture, etc, and
-- tables, just to make everything feel more quality".
--
-- THE SWITCH is Shared.CareerLooks' NEW_HOUSE_PROPS, as Neighborhood/PropLooks' and ShopLooks':
-- with it off nothing here builds anything. Each piece has a kind of its own for Looks.OLD_PROPS
-- (in quotes at each function): listed there, that piece alone is the build it was. A landmark's
-- file calls one where it used to lay its boxes down, and builds what it always built when the
-- answer is false. The rules are ShopLooks':
--   • the footprint and the heights of the old build; what collided still collides in the same
--     places and nothing more does (the rest is detail: Parts.deco);
--   • the loot spots stay the landmark file's, where they were, and nothing here stands on one;
--   • NO DRAWS from the building's dice; what varies a piece is Parts.own(cf);
--   • one Model a piece, its PrimaryPart its body, nothing invisible in it and no tag on it
--     (Career/Demolish takes it as one rigid piece when it's 18 studs or less across: a long desk
--     is built in sections that size). No part is named for a plant Demolish leaves standing
--     ("Leaves", "Trunk", "Bush"...): a potted plant goes with its pot;
--   • nothing lettered, no marks, nothing regulated: a vending machine sells plain snacks and
--     soft drinks, a wanted sheet shows a grey head and shoulders.
-- Every function: `cf` is the piece's base centre on the floor, its front -Z, unless it says.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.CareerLooks)
local Parts = require(script.Parent.Parts)
local PropLooks = require(script.Parent.PropLooks)
local ShopLooks = require(script.Parent.ShopLooks)

local M = Parts.M
local T = PropLooks.tools
local at, dark, pale = T.at, T.dark, T.pale
local solid, trim, rod, post = T.solid, T.trim, T.rod, T.post
local deco = Parts.deco

local LandmarkLooks = {}

local SMOOTH = M.SmoothPlastic
local STEEL = Color3.fromRGB(150, 152, 154)
local ALU = Color3.fromRGB(58, 60, 64)
local INK = Color3.fromRGB(30, 32, 36)
local SCREEN = Color3.fromRGB(22, 26, 32)
local BRASS = Color3.fromRGB(176, 150, 90)
local GREY = Color3.fromRGB(120, 124, 128)
local LINE = Color3.fromRGB(150, 152, 150)

local function piece(name: string, p: Instance): Model
	local m = Parts.model(name, p)
	m:SetAttribute("PropLook", "build")
	return m
end

-- The police lobby ---------------------------------------------------------------------------------------------

-- A desk monitor on a top at `c` (under its foot), its screen to +Z (off: dark glass, no glow),
-- a keyboard and a mouse in front of it.
local function monitor(m: Model, c: CFrame)
	trim(m, c, 0, 0.02, 0, 0.7, 0.04, 0.4, INK, SMOOTH, "Foot")
	trim(m, c, 0, 0.3, -0.06, 0.14, 0.56, 0.06, INK, SMOOTH, "Neck")
	trim(m, c, 0, 1.0, 0, 1.9, 1.2, 0.1, INK, SMOOTH, "Monitor")
	local glass = trim(m, c, 0, 1.0, 0.056, 1.74, 1.04, 0.02, SCREEN, SMOOTH, "Display")
	glass.Reflectance = 0.12
	trim(m, c, 0, 0.03, 0.62, 1.2, 0.05, 0.38, INK, SMOOTH, "Keyboard")
	trim(m, c, 0, 0.06, 0.62, 1.1, 0.02, 0.3, Color3.fromRGB(64, 66, 70), SMOOTH, "Keys")
	trim(m, c, 0.95, 0.03, 0.62, 0.16, 0.06, 0.24, INK, SMOOTH, "Mouse")
end

-- "frontdesk": a public hall's front desk `w` long (along x), the public's side -Z, 2 deep and
-- 3.6 high with its top (2.4 deep, as the old slab): built in sections of 16 studs or less, each
-- a recessed kick, the body with a steel strip above the kick and a raised panel a bay in
-- `o.panel` on the public's side, a drawer over a cupboard door a bay on the staff's, and the top
-- with a rounded nose along both edges. The last section's +x end is panelled (the gate's end).
-- `o.screens`: where along the desk (x, from its middle) an officer's place is: a monitor
-- facing the staff with its keyboard and mouse, a tray of papers beside it, and at the first a
-- bell on the public's side. Opts: color (the body's), panel, top.
function LandmarkLooks.frontDesk(parent: Instance, cf: CFrame, w: number, o: { [string]: any }): boolean
	if not Looks.prop("frontdesk") then
		return false
	end
	local col: Color3, blue: Color3, top: Color3 = o.color, o.panel, o.top
	local face = pale(col, 0.08)
	local n = math.max(1, math.ceil(w / 16))
	local sw = w / n
	for k = 1, n do
		local sx = -w / 2 + sw * (k - 0.5)
		local s = at(cf, sx, 0, 0)
		local m = piece("FrontDesk", parent)
		solid(m, s, 0, 0.16, 0, sw, 0.32, 1.8, dark(col, 0.5), SMOOTH, "Kick")
		m.PrimaryPart = solid(m, s, 0, 1.86, 0, sw, 3.08, 2, col, SMOOTH, "FrontDesk")
		solid(m, s, 0, 3.5, 0, sw, 0.2, 2.4, top, M.Marble, "FrontDeskTop")
		for _, side in { -1, 1 } do
			rod(m, at(s, 0, 3.5, side * 1.2), 0.2, sw, "x", top, M.Marble, "Nose")
		end
		trim(m, s, 0, 0.4, -1.012, sw, 0.1, 0.03, STEEL, M.Metal, "Inlay")
		local nb = math.max(1, math.floor(sw / 2.5 + 0.5))
		local pw = sw / nb
		for i = 1, nb do
			local x = -sw / 2 + (i - 0.5) * pw
			trim(m, s, x, 1.8, -1.025, pw - 0.3, 2.5, 0.05, blue, SMOOTH, "Panel")
			trim(m, s, x, 1.8, -1.06, pw - 0.86, 1.94, 0.03, pale(blue, 0.1), SMOOTH, "Field")
			trim(m, s, x, 2.86, 1.012, pw - 0.2, 0.52, 0.03, face, SMOOTH, "Drawer")
			rod(m, at(s, x, 2.86, 1.06), 0.06, 0.5, "x", STEEL, M.Metal, "Pull")
			trim(m, s, x, 1.5, 1.012, pw - 0.2, 2.0, 0.03, face, SMOOTH, "Door")
			rod(m, at(s, x + pw / 2 - 0.3, 2.2, 1.05), 0.09, 0.06, "z", STEEL, M.Metal, "Knob")
		end
		if k == n then
			trim(m, s, sw / 2 + 0.012, 1.8, 0, 0.03, 2.5, 1.5, blue, SMOOTH, "Panel")
		end
		for i, x in o.screens or {} do
			local lx = x - sx
			if math.abs(lx) < sw / 2 - 2 then
				monitor(m, at(s, lx, 3.6, 0.2))
				trim(m, s, lx - 1.7, 3.63, 0.45, 0.9, 0.06, 0.66, INK, SMOOTH, "Tray")
				trim(m, s, lx - 1.7, 3.68, 0.45, 0.8, 0.05, 0.56, Color3.fromRGB(232, 232, 226), SMOOTH, "Papers")
				if i == 1 then
					rod(m, at(s, lx + 1.5, 3.62, -0.75), 0.36, 0.04, "y", INK, SMOOTH, "BellBase")
					deco(m, Vector3.new(0.3, 0.3, 0.3), at(s, lx + 1.5, 3.66, -0.75), BRASS, M.Metal, {
						Name = "Bell",
						Shape = Enum.PartType.Ball,
					})
					rod(m, at(s, lx + 1.5, 3.84, -0.75), 0.07, 0.08, "y", BRASS, M.Metal, "BellButton")
				end
			end
		end
	end
	return true
end

-- A leaf of the desk's gate, standing open ("frontdesk" too: it's the desk's): `cf` is on the
-- floor at its hinges, the leaf `len` along +x and 0.2 through, from 0.3 to 3.2 up as the slab
-- was: two stiles, a top and a bottom rail, a panel in `panel` between them, a rounded cap, two
-- hinges and a latch plate. Decoration, as the slab: the way through stays clear.
function LandmarkLooks.gate(parent: Instance, cf: CFrame, len: number, color: Color3, panel: Color3): boolean
	if not Looks.prop("frontdesk") then
		return false
	end
	local m = piece("DeskGate", parent)
	m.PrimaryPart = trim(m, cf, len / 2, 1.75, 0, len - 0.4, 2.3, 0.1, panel, SMOOTH, "Panel")
	for _, x in { 0.11, len - 0.11 } do
		trim(m, cf, x, 1.75, 0, 0.22, 2.9, 0.2, color, SMOOTH, "Stile")
	end
	trim(m, cf, len / 2, 3.08, 0, len - 0.44, 0.24, 0.2, color, SMOOTH, "Rail")
	trim(m, cf, len / 2, 0.44, 0, len - 0.44, 0.28, 0.2, color, SMOOTH, "Rail")
	rod(m, at(cf, len / 2, 3.2, 0), 0.24, len, "x", color, SMOOTH, "Cap")
	for _, y in { 0.9, 2.6 } do
		rod(m, at(cf, -0.02, y, 0), 0.14, 0.36, "y", STEEL, M.Metal, "Hinge")
	end
	trim(m, cf, len - 0.11, 2.2, -0.11, 0.14, 0.3, 0.03, STEEL, M.Metal, "Latch")
	return true
end

-- "waitseats": a row of waiting-room seats `len` long (along x), 1.6 deep, their backs at +z:
-- a steel beam on two legs with long feet, and on it a place every 1.8 studs or so, each a
-- moulded seat with a rolled front edge and a separate back shell leaning a little, rolled
-- along its top, on two stems; between the places an arm rest on two posts. The seats, the
-- backs, the beam and the legs collide, as the slabs did.
function LandmarkLooks.seats(parent: Instance, cf: CFrame, len: number, color: Color3): boolean
	if not Looks.prop("waitseats") then
		return false
	end
	local m = piece("WaitingSeats", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.12, -0.05, len - 0.4, 0.24, 0.3, ALU, M.Metal, "Beam")
	for _, s in { -1, 1 } do
		local x = s * (len / 2 - 0.5)
		solid(m, cf, x, 0.57, -0.05, 0.26, 0.86, 0.3, ALU, M.Metal, "Leg")
		solid(m, cf, x, 0.07, -0.05, 0.3, 0.14, 1.3, ALU, M.Metal, "Foot")
	end
	local n = math.max(1, math.floor(len / 1.8 + 0.5))
	local pw = len / n
	for i = 1, n do
		local x = -len / 2 + (i - 0.5) * pw
		trim(m, cf, x, 1.32, -0.1, 0.5, 0.16, 0.9, ALU, M.Metal, "Saddle")
		solid(m, cf, x, 1.5, -0.15, pw - 0.14, 0.2, 1.2, color, SMOOTH, "Seat")
		rod(m, at(cf, x, 1.47, -0.75), 0.26, pw - 0.14, "x", color, SMOOTH, "SeatRoll")
		local back = at(cf, x, 1.8, 0.4) * CFrame.Angles(math.rad(9), 0, 0)
		solid(m, back, 0, 1.0, 0, pw - 0.14, 1.7, 0.18, color, SMOOTH, "SeatBack")
		rod(m, at(back, 0, 1.85, 0), 0.2, pw - 0.14, "x", color, SMOOTH, "BackRoll")
		for _, s in { -1, 1 } do
			trim(m, cf, x + s * (pw / 2 - 0.42), 1.7, 0.38, 0.1, 0.6, 0.08, ALU, M.Metal, "Stem")
		end
	end
	for i = 1, n - 1 do
		local x = -len / 2 + i * pw
		trim(m, cf, x, 1.95, -0.6, 0.1, 0.7, 0.1, ALU, M.Metal, "ArmPost")
		trim(m, cf, x, 1.95, 0.2, 0.1, 0.7, 0.1, ALU, M.Metal, "ArmPost")
		trim(m, cf, x, 2.33, -0.2, 0.16, 0.08, 1.1, INK, SMOOTH, "ArmRest")
	end
	return true
end

-- What a vending machine's five shelves hold, from the bottom up: soft drinks, cartons of
-- biscuits, bags of crisps, cans.
local VEND = {
	{ y = 2.0, kind = "bottles", color = Color3.fromRGB(70, 140, 200) },
	{ y = 3.12, kind = "boxes", color = Color3.fromRGB(214, 150, 60) },
	{ y = 3.92, kind = "bags", color = Color3.fromRGB(200, 70, 60) },
	{ y = 4.78, kind = "cans", color = Color3.fromRGB(90, 170, 90) },
	{ y = 5.36, kind = "cans", color = Color3.fromRGB(230, 200, 80) },
}

-- "vending": a vending machine `w` wide, `d` deep and `h` high, the box the old one was. The
-- cabinet stands back and its door fills the front 0.45: a kick section with the delivery bin
-- (a dark recess, a flap, its lip), a header with a band in `o.accent`, on the right the column
-- of controls (a readout, a keypad, a pay plate, the change cup, a lock) and on the left the
-- window: a pane over five shelves of snacks and soft drinks in front of the light, where the
-- glowing panel was (`o.glow`; a Neon part named "Light", so it goes dark with its room as the
-- panel did). Louvres low on its right side. The cabinet, the door and the pane collide.
function LandmarkLooks.vending(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	o: { [string]: any }
): boolean
	if not Looks.prop("vending") then
		return false
	end
	local col: Color3 = o.color
	local door = dark(col, 0.3)
	local F = 0.45
	local zf = -d / 2
	local zc = zf + F / 2
	local m = piece("VendingMachine", parent)
	m.PrimaryPart = solid(m, cf, 0, h / 2, F / 2, w, h, d - F, col, M.Metal, "VendingMachine")
	solid(m, cf, 0, 0.9, zc, w, 1.8, F, door, M.Metal, "Door")
	solid(m, cf, 0, h - 0.2, zc, w, 0.4, F, door, M.Metal, "Door")
	local cw = 0.78
	local wy, wh = (1.8 + h - 0.4) / 2, h - 2.2
	local cx = w / 2 - cw / 2
	solid(m, cf, cx, wy, zc, cw, wh, F, door, M.Metal, "Door")
	solid(m, cf, -w / 2 + 0.06, wy, zc, 0.12, wh, F, door, M.Metal, "Door")
	local gx0, gx1 = -w / 2 + 0.12, w / 2 - cw
	local gw, gx = gx1 - gx0, (gx0 + gx1) / 2
	local pane = solid(m, cf, gx, wy, zf + 0.04, gw, wh, 0.06, Color3.fromRGB(200, 222, 232), M.Glass, "Pane")
	pane.Transparency = 0.72
	pane.CastShadow = false
	trim(m, cf, gx, wy, zf + F - 0.012, gw - 0.1, wh - 0.2, 0.02, o.glow, M.Neon, "Light")
	local r = Parts.own(cf)
	for _, row in VEND do
		if row.y < h - 0.95 then
			trim(m, cf, gx, row.y - 0.025, zf + 0.27, gw, 0.05, 0.34, STEEL, M.Metal, "Shelf")
			ShopLooks.goods(m, at(cf, gx, row.y, zf + 0.26), gw - 0.16, row.kind, row.color, r)
		end
	end
	trim(m, cf, 0, 0.12, zf - 0.008, w, 0.24, 0.02, INK, SMOOTH, "Kick")
	trim(m, cf, gx, 1.0, zf - 0.008, gw - 0.2, 0.95, 0.02, INK, SMOOTH, "Bin")
	local flap = deco(
		m,
		Vector3.new(gw - 0.3, 0.7, 0.03),
		at(cf, gx, 1.06, zf - 0.035) * CFrame.Angles(math.rad(-8), 0, 0),
		Color3.fromRGB(52, 56, 62),
		SMOOTH,
		{ Name = "Flap" }
	)
	flap.Reflectance = 0.1
	rod(m, at(cf, gx, 0.68, zf - 0.07), 0.07, gw - 0.5, "x", STEEL, M.Metal, "FlapLip")
	trim(m, cf, 0, h - 0.2, zf - 0.008, w - 0.2, 0.2, 0.02, o.accent, SMOOTH, "Band")
	local readout = trim(m, cf, cx, 4.95, zf - 0.008, 0.5, 0.2, 0.02, SCREEN, SMOOTH, "Readout")
	readout.Reflectance = 0.12
	trim(m, cf, cx, 4.32, zf - 0.008, 0.5, 0.7, 0.02, INK, SMOOTH, "Keypad")
	for ky = 0, 3 do
		for kx = -1, 1 do
			trim(
				m,
				cf,
				cx + kx * 0.14,
				4.55 - ky * 0.155,
				zf - 0.025,
				0.1,
				0.1,
				0.02,
				Color3.fromRGB(196, 198, 200),
				SMOOTH,
				"Key"
			)
		end
	end
	trim(m, cf, cx, 3.55, zf - 0.008, 0.5, 0.5, 0.02, STEEL, M.Metal, "PayPlate")
	trim(m, cf, cx, 3.66, zf - 0.02, 0.3, 0.035, 0.02, INK, SMOOTH, "PayIn")
	trim(m, cf, cx, 3.42, zf - 0.02, 0.1, 0.14, 0.02, INK, SMOOTH, "PayIn")
	trim(m, cf, cx, 2.6, zf - 0.03, 0.42, 0.34, 0.06, INK, SMOOTH, "ChangeCup")
	rod(m, at(cf, cx + 0.2, 5.45, zf - 0.01), 0.1, 0.04, "z", STEEL, M.Metal, "Lock")
	for i = 0, 4 do
		trim(m, cf, w / 2 + 0.008, 0.6 + i * 0.16, 0.5, 0.02, 0.06, 1.0, INK, SMOOTH, "Louvre")
	end
	return true
end

-- "watercooler": a bottle water cooler on the 1.3 square the old block stood on, 3.4 high under
-- its bottle: a cabinet with a kick band, a dark niche with a cold tap and a hot one over a drip
-- tray and its grille, a collar on top and the bottle upside down in it (its neck, its
-- shoulder, the ribbed body, as tall as the old column near enough), and a tube of paper cups
-- on its left side. The cabinet and the bottle collide, as they did.
function LandmarkLooks.waterCooler(parent: Instance, cf: CFrame, o: { [string]: any }): boolean
	if not Looks.prop("watercooler") then
		return false
	end
	local col: Color3, water: Color3 = o.color, o.water
	local m = piece("WaterCooler", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.7, 0, 1.3, 3.4, 1.3, col, SMOOTH, "WaterCooler")
	trim(m, cf, 0, 0.14, -0.655, 1.3, 0.28, 0.02, GREY, SMOOTH, "Kick")
	trim(m, cf, 0, 2.35, -0.655, 0.96, 1.0, 0.02, Color3.fromRGB(70, 74, 80), SMOOTH, "Niche")
	for i, c in { Color3.fromRGB(60, 110, 200), Color3.fromRGB(200, 70, 60) } do
		local x = (i - 1.5) * 0.44
		trim(m, cf, x, 2.66, -0.72, 0.14, 0.14, 0.12, c, SMOOTH, "Tap")
		rod(m, at(cf, x, 2.54, -0.74), 0.07, 0.14, "y", STEEL, M.Metal, "Spout")
	end
	trim(m, cf, 0, 1.86, -0.8, 0.96, 0.07, 0.3, GREY, SMOOTH, "DripTray")
	trim(m, cf, 0, 1.9, -0.8, 0.86, 0.02, 0.22, INK, M.Metal, "Grille")
	rod(m, at(cf, 0, 3.47, 0), 0.8, 0.14, "y", GREY, SMOOTH, "Collar")
	local function glass(p: Part): Part
		p.Transparency = 0.4
		return p
	end
	glass(rod(m, at(cf, 0, 3.66, 0), 0.34, 0.3, "y", water, M.Glass, "BottleNeck"))
	glass(rod(m, at(cf, 0, 3.86, 0), 0.74, 0.14, "y", water, M.Glass, "BottleShoulder"))
	glass(post(m, at(cf, 0, 4.48, 0), 1.0, 1.1, water, M.Glass, "Bottle"))
	for _, y in { 4.25, 4.7 } do
		glass(rod(m, at(cf, 0, y, 0), 1.05, 0.07, "y", dark(water, 0.15), M.Glass, "BottleRib"))
	end
	rod(m, at(cf, -0.8, 2.6, -0.25), 0.3, 1.1, "y", Color3.fromRGB(236, 236, 232), SMOOTH, "CupTube")
	rod(m, at(cf, -0.8, 2.0, -0.25), 0.25, 0.12, "y", Color3.fromRGB(250, 250, 246), SMOOTH, "Cup")
	trim(m, cf, -0.68, 2.6, -0.25, 0.08, 0.3, 0.16, STEEL, M.Metal, "Bracket")
	return true
end

local PINS = { Color3.fromRGB(200, 60, 50), Color3.fromRGB(60, 110, 200), Color3.fromRGB(230, 190, 60) }

-- "noticeboard": a pin board on a wall: `cf` is its middle on the wall's face, the wall at +z;
-- `w` × `h` and 0.15 off the wall, as the cork slab was. A wooden frame round the cork, and
-- each of `sheets` ({ x, y, w, h }, its middle on the board) a sheet of paper hung a little
-- crooked from a coloured pin, with what's on it drawn and not lettered: `o.wanted`, a grey head
-- and shoulders in a box over two lines; otherwise a heading bar and four lines. Opts: cork,
-- frame, paper, accent (the heading bars). Nothing in it collides, as nothing did.
function LandmarkLooks.noticeBoard(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	sheets: { { number } },
	o: { [string]: any }
): boolean
	if not Looks.prop("noticeboard") then
		return false
	end
	local m = piece("NoticeBoard", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.075, w, h, 0.15, o.cork, M.Cardboard, "Cork")
	local fr: Color3 = o.frame
	for _, s in { -1, 1 } do
		trim(m, cf, 0, s * (h / 2 + 0.02), -0.11, w + 0.28, 0.16, 0.22, fr, M.Wood, "Frame")
		trim(m, cf, s * (w / 2 + 0.02), 0, -0.11, 0.16, h - 0.12, 0.22, fr, M.Wood, "Frame")
	end
	local r = Parts.own(cf)
	local shade = Color3.fromRGB(96, 98, 100)
	for i, sh in sheets do
		local sw, tall = sh[3], sh[4]
		local c = at(cf, sh[1], sh[2], -0.162) * CFrame.Angles(0, 0, math.rad(r:NextNumber(-3, 3)))
		trim(m, c, 0, 0, 0, sw, tall, 0.02, o.paper, SMOOTH, "Sheet")
		rod(m, at(c, 0, tall / 2 - 0.12, -0.03), 0.1, 0.05, "z", PINS[(i - 1) % #PINS + 1], SMOOTH, "Pin")
		if o.wanted then
			trim(m, c, 0, tall * 0.1, -0.012, sw * 0.62, tall * 0.4, 0.01, LINE, SMOOTH, "Picture")
			rod(m, at(c, 0, tall * 0.17, -0.02), sw * 0.2, 0.01, "z", shade, SMOOTH, "Picture")
			trim(m, c, 0, tall * 0.1 - tall * 0.14, -0.02, sw * 0.38, tall * 0.12, 0.01, shade, SMOOTH, "Picture")
			for k = 0, 1 do
				trim(m, c, 0, -tall * 0.22 - k * 0.16, -0.012, sw * 0.66, 0.06, 0.01, LINE, SMOOTH, "Line")
			end
		else
			trim(m, c, 0, tall * 0.22, -0.012, sw * 0.6, 0.1, 0.01, o.accent, SMOOTH, "Line")
			for k = 0, 3 do
				local short = (k % 2) * 0.1
				trim(
					m,
					c,
					-short * sw / 2,
					tall * 0.06 - k * 0.2,
					-0.012,
					sw * (0.72 - short),
					0.05,
					0.01,
					LINE,
					SMOOTH,
					"Line"
				)
			end
		end
	end
	return true
end

-- "flighthelmet": a flight helmet standing on a shelf at `cf`, its face -Z, a ball a stud
-- across as the old one was (nothing of it collides, as nothing did). The shell, a dark visor
-- that bulges from its face, a stripe of `accent` over the crown, an edge roll, an ear cup each
-- side, a boom and its microphone, and the chin strap hanging.
function LandmarkLooks.helmet(parent: Instance, cf: CFrame, color: Color3, accent: Color3): boolean
	if not Looks.prop("flighthelmet") then
		return false
	end
	local m = piece("Helmet", parent)
	local function ball(
		x: number,
		y: number,
		z: number,
		d: number,
		c: Color3,
		material: Enum.Material,
		name: string
	): Part
		return deco(m, Vector3.new(d, d, d), at(cf, x, y, z), c, material, { Name = name, Shape = Enum.PartType.Ball })
	end
	m.PrimaryPart = ball(0, 0.5, 0, 1.0, color, SMOOTH, "Helmet")
	-- (The visor a smaller ball well forward of the shell's middle, so the two meet at a clean
	-- line and not at a ragged one; dark, with a little shine and no sky in it.)
	local visor = ball(0, 0.4, -0.24, 0.7, INK, SMOOTH, "Visor")
	visor.Reflectance = 0.08
	rod(m, at(cf, 0, 0.5, 0), 1.02, 0.12, "x", accent, SMOOTH, "Stripe")
	rod(m, at(cf, 0, 0.1, 0.04), 0.84, 0.1, "y", INK, M.Fabric, "EdgeRoll")
	for _, s in { -1, 1 } do
		rod(m, at(cf, s * 0.47, 0.4, 0.04), 0.4, 0.1, "x", GREY, SMOOTH, "EarCup")
		trim(m, cf, s * 0.3, 0.03, -0.05, 0.05, 0.02, 0.4, INK, M.Fabric, "Strap")
	end
	local a, b = cf * Vector3.new(-0.5, 0.36, 0), cf * Vector3.new(-0.2, 0.2, -0.5)
	local boom = deco(
		m,
		Vector3.new(0.035, 0.035, (b - a).Magnitude),
		CFrame.lookAt((a + b) / 2, b),
		INK,
		M.Metal,
		{ Name = "Boom" }
	)
	boom.CastShadow = false
	ball(-0.2, 0.2, -0.5, 0.1, INK, M.Fabric, "Microphone")
	return true
end

-- "planter": a potted plant where the pot and its two green balls stood: a turned pot (a foot,
-- the body, a band, a rolled rim) of the old one's width and height, soil in it, and a rubber
-- plant, a stem with thirteen broad leaves round it, the low ones spread and the top ones
-- standing. The pot's body collides, as the pot did; the plant goes with its pot.
function LandmarkLooks.planter(parent: Instance, cf: CFrame, o: { [string]: any }): boolean
	if not Looks.prop("planter") then
		return false
	end
	local pot: Color3, green: Color3 = o.pot, o.leaf
	local m = piece("Planter", parent)
	rod(m, at(cf, 0, 0.08, 0), 1.16, 0.16, "y", dark(pot, 0.2), M.Concrete, "PotFoot")
	m.PrimaryPart = post(m, at(cf, 0, 0.66, 0), 1.36, 1.0, pot, M.Concrete, "Pot")
	rod(m, at(cf, 0, 1.2, 0), 1.5, 0.16, "y", pot, M.Concrete, "PotBand")
	rod(m, at(cf, 0, 1.33, 0), 1.62, 0.14, "y", pale(pot, 0.08), M.Concrete, "PotRim")
	rod(m, at(cf, 0, 1.39, 0), 1.36, 0.06, "y", Color3.fromRGB(52, 40, 30), M.Concrete, "Soil")
	rod(m, at(cf, 0, 2.5, 0), 0.14, 2.3, "y", Color3.fromRGB(86, 66, 44), M.Wood, "Stem")
	local r = Parts.own(cf)
	local N = 13
	for i = 1, N do
		local t = (i - 1) / (N - 1)
		local turn = i * 2.39996 + r:NextNumber(-0.2, 0.2)
		local tilt = math.rad(18 + 52 * t + r:NextNumber(-6, 6))
		local len = 1.2 - 0.3 * t + r:NextNumber(-0.08, 0.08)
		local c = at(cf, 0, 1.7 + t * 1.9, 0)
			* CFrame.Angles(0, turn, 0)
			* CFrame.Angles(tilt, 0, 0)
			* CFrame.new(0, 0, -(len / 2 + 0.05))
		local h, s, v = green:ToHSV()
		local p = deco(
			m,
			Vector3.new(len * 0.52, 0.07, len),
			c,
			Color3.fromHSV(h, s, math.clamp(v * r:NextNumber(0.85, 1.35), 0, 1)),
			SMOOTH,
			{ Name = "Leaf" }
		)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	return true
end

-- The estate -------------------------------------------------------------------------------------------------------

-- "pedestal": a display pedestal 3.6 high on the 1.6 square the old block stood on: a square
-- plinth, a base of two rings, a round reeded shaft (twelve reeds), a neck and a spreading ring
-- under the square cap (1.9, as the old cap). The plinth and the shaft collide. Opts: color (the
-- shaft's), cap (the plinth's, the rings' and the cap's).
function LandmarkLooks.pedestal(parent: Instance, cf: CFrame, o: { [string]: any }): boolean
	if not Looks.prop("pedestal") then
		return false
	end
	local stone: Color3, cap: Color3 = o.color, o.cap
	local m = piece("Pedestal", parent)
	solid(m, cf, 0, 0.17, 0, 1.6, 0.34, 1.6, cap, M.Marble, "Plinth")
	rod(m, at(cf, 0, 0.43, 0), 1.5, 0.18, "y", cap, M.Marble, "Base")
	rod(m, at(cf, 0, 0.57, 0), 1.34, 0.1, "y", stone, M.Marble, "Base")
	m.PrimaryPart = post(m, at(cf, 0, 1.86, 0), 1.14, 2.48, stone, M.Marble, "Pedestal")
	for i = 1, 12 do
		local spoke = cf * CFrame.Angles(0, i * math.pi / 6, 0)
		rod(m, spoke * CFrame.new(0, 1.86, 0.56), 0.15, 2.3, "y", pale(stone, 0.06), M.Marble, "Reed")
	end
	rod(m, at(cf, 0, 3.14, 0), 1.3, 0.1, "y", stone, M.Marble, "Neck")
	rod(m, at(cf, 0, 3.27, 0), 1.52, 0.16, "y", cap, M.Marble, "Echinus")
	trim(m, cf, 0, 3.475, 0, 1.9, 0.25, 1.9, cap, M.Marble, "Cap")
	return true
end

-- "worktable": a table `w` × `d`, its top `o.h` up (3), on the old one's footprint. Wood: a top
-- with rounded long edges, an apron, four square legs and an H of stretchers. `o.metal` (a
-- vault's, an evidence room's): a steel top with a turned-up rim and a dark mat let into it, on
-- four square tube legs with glides, a rail under each edge and a shelf low between the legs.
-- The top and the legs collide.
function LandmarkLooks.table(parent: Instance, cf: CFrame, w: number, d: number, o: { [string]: any }): boolean
	if not Looks.prop("worktable") then
		return false
	end
	local col: Color3 = o.color
	local h: number = o.h or 3
	local m = piece("Table", parent)
	if o.metal then
		m.PrimaryPart = solid(m, cf, 0, h - 0.08, 0, w, 0.16, d, col, M.Metal, "Table")
		for _, s in { -1, 1 } do
			trim(m, cf, 0, h + 0.03, s * (d / 2 - 0.04), w, 0.06, 0.08, col, M.Metal, "Rim")
			trim(m, cf, s * (w / 2 - 0.04), h + 0.03, 0, 0.08, 0.06, d - 0.16, col, M.Metal, "Rim")
			trim(m, cf, 0, h - 0.3, s * (d / 2 - 0.3), w - 0.86, 0.22, 0.12, col, M.Metal, "Apron")
			trim(m, cf, s * (w / 2 - 0.3), h - 0.3, 0, 0.12, 0.22, d - 0.86, col, M.Metal, "Apron")
		end
		trim(m, cf, 0, h + 0.006, 0, w - 0.3, 0.012, d - 0.3, Color3.fromRGB(34, 44, 40), M.Fabric, "Mat")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local x, z = sx * (w / 2 - 0.3), sz * (d / 2 - 0.3)
				solid(m, cf, x, (h - 0.16) / 2 + 0.04, z, 0.26, h - 0.16 - 0.08, 0.26, col, M.Metal, "TableLeg")
				rod(m, at(cf, x, 0.04, z), 0.34, 0.08, "y", INK, SMOOTH, "Glide")
			end
		end
		trim(m, cf, 0, 0.8, 0, w - 0.6, 0.1, d - 0.7, dark(col, 0.15), M.Metal, "Undershelf")
	else
		m.PrimaryPart = solid(m, cf, 0, h - 0.1, 0, w, 0.2, d, col, M.Wood, "Table")
		for _, s in { -1, 1 } do
			rod(m, at(cf, 0, h - 0.1, s * d / 2), 0.2, w, "x", col, M.Wood, "Nose")
			trim(m, cf, 0, h - 0.45, s * (d / 2 - 0.35), w - 1.04, 0.5, 0.1, dark(col, 0.1), M.Wood, "Apron")
			trim(m, cf, s * (w / 2 - 0.35), h - 0.45, 0, 0.1, 0.5, d - 1.04, dark(col, 0.1), M.Wood, "Apron")
			trim(m, cf, s * (w / 2 - 0.35), 0.6, 0, 0.16, 0.2, d - 1.04, col, M.Wood, "Stretcher")
		end
		trim(m, cf, 0, 0.6, 0, w - 0.86, 0.2, 0.16, col, M.Wood, "Stretcher")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				solid(
					m,
					cf,
					sx * (w / 2 - 0.35),
					(h - 0.2) / 2,
					sz * (d / 2 - 0.35),
					0.34,
					h - 0.2,
					0.34,
					col,
					M.Wood,
					"TableLeg"
				)
			end
		end
	end
	return true
end

-- "sideboard": a low cabinet `w` wide, `d` deep and `h` high against a wall at +z, the box the
-- old one was: a recessed kick, the body, a top with a rounded front edge, and across the front
-- its doors (an even number, each a raised door with a field and a knob at the meeting edge)
-- under a row of drawers with their pulls when it's 3 high or more; a raised panel on each end.
-- Opts: top, topMaterial, metal (the knobs' and pulls').
function LandmarkLooks.cabinet(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	color: Color3,
	o: { [string]: any }
): boolean
	if not Looks.prop("sideboard") then
		return false
	end
	local m = piece("Cabinet", parent)
	local hb = h - 0.14
	local top: Color3 = o.top or dark(color, 0.14)
	local topMat: Enum.Material = o.topMaterial or M.Wood
	local metal: Color3 = o.metal or BRASS
	local raised = pale(color, 0.07)
	solid(m, cf, 0, 0.15, 0.04, w - 0.12, 0.3, d - 0.16, dark(color, 0.5), M.Wood, "Kick")
	m.PrimaryPart = solid(m, cf, 0, (0.3 + hb) / 2, 0, w, hb - 0.3, d, color, M.Wood, "Cabinet")
	solid(m, cf, 0, h - 0.07, 0, w, 0.14, d, top, topMat, "CabinetTop")
	rod(m, at(cf, 0, h - 0.07, -d / 2), 0.14, w, "x", top, topMat, "Nose")
	local n = math.max(2, math.floor(w / 1.7 + 0.5))
	if n % 2 == 1 then
		n += 1
	end
	local pw = (w - 0.24) / n
	local drawers = h >= 3
	local d0, d1 = 0.42, if drawers then hb - 0.78 else hb - 0.14
	local zf = -d / 2 - 0.014
	for i = 1, n do
		local x = -(w - 0.24) / 2 + (i - 0.5) * pw
		if drawers then
			trim(m, cf, x, hb - 0.42, zf, pw - 0.14, 0.5, 0.035, raised, M.Wood, "Drawer")
			rod(m, at(cf, x, hb - 0.42, zf - 0.05), 0.07, 0.4, "x", metal, M.Metal, "Pull")
		end
		trim(m, cf, x, (d0 + d1) / 2, zf, pw - 0.14, d1 - d0, 0.035, raised, M.Wood, "Door")
		trim(m, cf, x, (d0 + d1) / 2, zf - 0.024, pw - 0.54, d1 - d0 - 0.4, 0.02, pale(color, 0.13), M.Wood, "Field")
		local kx = if i % 2 == 1 then x + pw / 2 - 0.2 else x - pw / 2 + 0.2
		rod(m, at(cf, kx, d1 - 0.35, zf - 0.05), 0.1, 0.07, "z", metal, M.Metal, "Knob")
	end
	for _, s in { -1, 1 } do
		trim(m, cf, s * (w / 2 + 0.012), (0.3 + hb) / 2, 0, 0.03, hb - 0.8, d - 0.4, raised, M.Wood, "Panel")
	end
	return true
end

-- "cellarrack": a storeroom's rack `w` wide, `d` deep and `h` high against a wall at +z, where
-- the box with a dark pane on it stood: a carcass standing back, and in front of it the open
-- face, four bays by five tiers between its sides, uprights and shelves, most of them holding a
-- slatted crate or two jars of preserves (which, by the rack's own dice). The carcass, the sides
-- and the uprights collide: the box it was, near enough.
function LandmarkLooks.cellarRack(parent: Instance, cf: CFrame, w: number, d: number, h: number, color: Color3): boolean
	if not Looks.prop("cellarrack") then
		return false
	end
	local m = piece("StorageRack", parent)
	local F = 0.55
	local zc = -d / 2 + F / 2
	m.PrimaryPart = solid(m, cf, 0, h / 2, F / 2, w, h, d - F, dark(color, 0.4), M.Wood, "StorageRack")
	local COLS, ROWS = 4, 5
	local cw, ch = (w - 0.16) / COLS, (h - 0.16) / ROWS
	for i = 0, COLS do
		local x = -w / 2 + 0.08 + i * cw
		solid(m, cf, x, h / 2, zc, 0.16, h, F, color, M.Wood, "Upright")
	end
	for j = 0, ROWS do
		trim(m, cf, 0, 0.08 + j * ch, zc, w - 0.16, 0.16, F - 0.02, color, M.Wood, "Shelf")
	end
	local r = Parts.own(cf)
	local crate = Color3.fromRGB(170, 140, 98)
	for i = 1, COLS do
		for j = 1, ROWS do
			local x = -w / 2 + 0.08 + (i - 0.5) * cw
			local y = 0.16 + (j - 1) * ch
			local roll = r:NextNumber()
			if roll < 0.5 then
				local bw, bh = cw * r:NextNumber(0.6, 0.78), (ch - 0.16) * r:NextNumber(0.5, 0.72)
				local c = Parts.jitter(r, crate, 0.3)
				trim(m, cf, x + r:NextNumber(-0.08, 0.08), y + bh / 2, zc, bw, bh, F - 0.12, c, M.WoodPlanks, "Crate")
				trim(
					m,
					cf,
					x,
					y + bh * 0.72,
					zc - (F - 0.12) / 2 - 0.012,
					bw + 0.02,
					bh * 0.16,
					0.03,
					dark(c, 0.25),
					M.Wood,
					"Slat"
				)
				trim(
					m,
					cf,
					x,
					y + bh * 0.28,
					zc - (F - 0.12) / 2 - 0.012,
					bw + 0.02,
					bh * 0.16,
					0.03,
					dark(c, 0.25),
					M.Wood,
					"Slat"
				)
			elseif roll < 0.72 then
				for k = -1, 1, 2 do
					local jh = (ch - 0.16) * r:NextNumber(0.42, 0.6)
					local jar = rod(
						m,
						at(cf, x + k * cw * 0.2, y + jh / 2, zc),
						0.36,
						jh,
						"y",
						Color3.fromHSV(r:NextNumber(0.02, 0.16), 0.6, 0.62),
						M.Glass,
						"Jar"
					)
					jar.Transparency = 0.15
					rod(m, at(cf, x + k * cw * 0.2, y + jh + 0.03, zc), 0.38, 0.06, "y", BRASS, M.Metal, "JarLid")
				end
			end
		end
	end
	return true
end

-- Fittings ----------------------------------------------------------------------------------------------------------

-- "boilerflue": the flue of the cellar's boiler, when the boiler is the generated one (its own
-- stack turns back with an elbow, 1.15 behind its middle and 5.95 up: the old square flue hung
-- over the middle and met nothing). `cf` is the boiler's (its front -Z), `rise` the ceiling over
-- its floor: a sleeve over the elbow's mouth with a band, a turn, and a round flue up to a
-- collar on the ceiling, banded twice. A detail, as the old flue hung over heads. False when
-- this or the boiler is kept old, or the boiler's mesh isn't in the store.
function LandmarkLooks.flue(parent: Instance, cf: CFrame, rise: number, color: Color3): boolean
	if not (Looks.prop("boilerflue") and Looks.prop("boiler") and PropLooks.has("Boiler")) then
		return false
	end
	local mat = M.CorrodedMetal
	local m = piece("BoilerFlue", parent)
	local Z, Y = 1.62, 6.14
	local sleeve = at(cf, 0, 6.02, 1.28) * CFrame.Angles(math.rad(-20), 0, 0)
	rod(m, sleeve, 0.6, 0.56, "z", color, mat, "Sleeve")
	rod(m, at(sleeve, 0, 0, -0.26), 0.68, 0.08, "z", dark(color, 0.2), mat, "Band")
	deco(m, Vector3.new(0.62, 0.62, 0.62), at(cf, 0, Y, Z), color, mat, { Name = "Elbow", Shape = Enum.PartType.Ball })
	local len = rise - Y
	m.PrimaryPart = rod(m, at(cf, 0, Y + len / 2, Z), 0.58, len, "y", color, mat, "Flue")
	for _, y in { Y + 0.5, Y + len * 0.58 } do
		rod(m, at(cf, 0, y, Z), 0.68, 0.1, "y", dark(color, 0.2), mat, "Band")
	end
	rod(m, at(cf, 0, rise - 0.04, Z), 1.1, 0.08, "y", dark(color, 0.1), mat, "Collar")
	return true
end

-- "railbrackets": the brackets a wall handrail hangs on, one every 3.4 studs or so from `a` to
-- `b` (the rail's two ends, the world's): a rose on the wall, an arm out from it under the rail
-- and a short post up into the rail. `wall`: the way to the wall from the rail (a unit, the
-- world's), `off` how far the wall's face is from the rail's middle.
function LandmarkLooks.brackets(
	parent: Instance,
	a: Vector3,
	b: Vector3,
	wall: Vector3,
	off: number,
	color: Color3
): boolean
	if not Looks.prop("railbrackets") then
		return false
	end
	local run = b - a
	local n = math.max(2, math.floor(run.Magnitude / 3.4 + 0.5))
	local m = piece("RailBrackets", parent)
	for i = 1, n do
		local p = a + run * ((i - 0.5) / n)
		local look = CFrame.lookAt(p, p + wall)
		local rose = rod(m, look * CFrame.new(0, -0.26, -(off - 0.025)), 0.44, 0.05, "z", color, M.Metal, "Rose")
		rod(m, look * CFrame.new(0, -0.26, -off / 2 + 0.02), 0.1, off + 0.04, "z", color, M.Metal, "Arm")
		rod(m, look * CFrame.new(0, -0.18, 0), 0.1, 0.2, "y", color, M.Metal, "Arm")
		if not m.PrimaryPart then
			m.PrimaryPart = rose
		end
	end
	return true
end

-- "storedboxes": what a storeroom keeps boxed, on the block the old one filled (`w` across by
-- `d` and `h` high, its front -Z): two long cartons side by side and three on them, one of
-- those lower and one turned a little, each taped along its lid and down its ends with a blank
-- label on its face. The cartons collide, as the block did.
function LandmarkLooks.storedBoxes(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	color: Color3
): boolean
	if not Looks.prop("storedboxes") then
		return false
	end
	local m = piece("StoredBoxes", parent)
	local r = Parts.own(cf)
	local tape = Color3.fromRGB(214, 198, 160)
	local function carton(x: number, y: number, z: number, sx: number, sy: number, sz: number, turn: number): Part
		local c = at(cf, x, y, z) * CFrame.Angles(0, turn, 0)
		local col = Parts.jitter(r, color, 0.14)
		local body = solid(m, c, 0, sy / 2, 0, sx, sy, sz, col, M.Cardboard, "Carton")
		trim(m, c, 0, sy + 0.004, 0, sx + 0.01, 0.01, 0.22, tape, SMOOTH, "Tape")
		for _, s in { -1, 1 } do
			trim(m, c, s * (sx / 2 + 0.004), sy - 0.2, 0, 0.01, 0.4, 0.22, tape, SMOOTH, "Tape")
		end
		trim(m, c, -sx * 0.2, sy * 0.55, -(sz / 2 + 0.004), 0.5, 0.34, 0.01, pale(col, 0.7), SMOOTH, "Label")
		return body
	end
	local lay = h / 2
	m.PrimaryPart = carton(-w / 4, 0, 0, w / 2 - 0.04, lay, d - 0.04, 0)
	carton(w / 4, 0, 0, w / 2 - 0.04, lay, d - 0.04, 0)
	carton(0, lay, d / 4, w - 0.12, lay, d / 2 - 0.08, r:NextNumber(-0.02, 0.02))
	carton(-w / 4, lay, -d / 4, w / 2 - 0.12, lay, d / 2 - 0.1, r:NextNumber(-0.08, 0.08))
	carton(w / 4, lay, -d / 4 + 0.03, w / 2 - 0.2, lay * 0.72, d / 2 - 0.16, r:NextNumber(-0.06, 0.06))
	return true
end

return LandmarkLooks
