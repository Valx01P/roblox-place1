-- ModuleScript → Server.Nights.Career.Neighborhood.CasinoLooks
-- What stands in the casino (Neighborhood/Casino, 2026-12-18; the owner: "ensure the assets are
-- quality though"): its card tables, wheel tables and machines, their seats, the bar's back
-- shelf, the chandeliers, the pillars, the railings, the carpets, the palms outside and the
-- lettering on its sign.
--
-- ALL OF IT IS SCENERY. Nothing here has a prompt, takes a click or holds a value: no table
-- deals, no wheel turns, no machine pays and the chips are painted discs. Roblox allows a casino
-- to be shown and forbids one that is played, with the game's money or any other, so nothing in
-- this file may ever be given a way to stake anything.
--
-- The rules are Neighborhood/ShopLooks' (PropLooks' tools): a piece is one Model with its
-- PrimaryPart its body, nothing invisible in it and no tag on it, so Career/Demolish takes it as
-- one rigid piece (each is under 18 studs across); `cf` is its base centre on the floor, its
-- front -Z; what collides is its body, and the small things on it are details. A kind that
-- stands many times is built once and cloned (`stamp`): the first of a kind costs its parts,
-- every other a clone and a move.

local Parts = require(script.Parent.Parts)
local PropLooks = require(script.Parent.PropLooks)

local M = Parts.M
local T = PropLooks.tools
local at, dark, pale = T.at, T.dark, T.pale
local solid, slim, trim, rod = T.solid, T.slim, T.trim, T.rod

local CasinoLooks = {}

local rgb = Color3.fromRGB
local SMOOTH = M.SmoothPlastic
local WOOD = rgb(66, 44, 32) -- walnut
local LEATHER = rgb(42, 32, 30)
local BRASS = rgb(190, 156, 84)
local CHROME = rgb(196, 200, 204)
local INK = rgb(26, 26, 30)
local CREAM = rgb(232, 224, 200)
local CARD = rgb(186, 180, 166) -- (dull: a white face blooms under the lamps)
local PLACE = rgb(150, 134, 76) -- a place marked on the felt
local FELT = rgb(30, 104, 70)
local FELT_BLUE = rgb(34, 78, 124)
local FELT_RED = rgb(122, 34, 44)
local GLOW = rgb(255, 226, 180)
local AMBER = rgb(214, 160, 96) -- (a lamp's glow: neon is as bright as its colour)
local LEAF = rgb(52, 104, 56)
-- (chips: painted discs in a tray, in the five colours a tray has)
local CHIPS = { rgb(186, 48, 48), rgb(40, 120, 70), rgb(30, 30, 34), rgb(46, 84, 160), rgb(232, 230, 222) }

CasinoLooks.C = {
	Wood = WOOD,
	Leather = LEATHER,
	Brass = BRASS,
	Chrome = CHROME,
	Cream = CREAM,
	Felt = FELT,
	FeltBlue = FELT_BLUE,
	FeltRed = FELT_RED,
	Glow = GLOW,
}

local function piece(name: string, p: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("PropLook", "build")
	m.Parent = p
	return m
end

-- The piece's body, and its pivot on its base centre (a clone is stood with PivotTo).
local function seal(m: Model, cf: CFrame, body: BasePart): Model
	m.PrimaryPart = body
	body.PivotOffset = body.CFrame:ToObjectSpace(cf)
	return m
end

-- A detail that collides all the same (a seat, a column).
local function hard(p: BasePart): BasePart
	p.CanCollide = true
	p.CanQuery = true
	return p
end

-- A half-round slab to -Z of `cf`'s origin, `r` out, its top at `y`: `n` boards fanned round
-- the middle (a half of a 2n-sided plate; a part can't be cut to a curve).
local function fan(
	m: Model,
	cf: CFrame,
	y: number,
	r: number,
	th: number,
	n: number,
	color: Color3,
	material: Enum.Material,
	name: string
)
	local phi = math.pi / (2 * n)
	local a = r * math.cos(phi)
	local w = 2 * r * math.sin(phi)
	for i = 1, n do
		local yaw = (i - 0.5) * math.pi / n - math.pi / 2
		trim(
			m,
			cf * CFrame.new(0, y - th / 2, 0) * CFrame.Angles(0, yaw, 0),
			0,
			0,
			-a / 2,
			w + 0.02,
			th,
			a,
			color,
			material,
			name
		)
	end
end

-- The padded rail round that half-round's edge: `n` lengths, `t` through and `h` high, its top
-- at `y`.
local function arc(
	m: Model,
	cf: CFrame,
	y: number,
	r: number,
	t: number,
	h: number,
	n: number,
	color: Color3,
	material: Enum.Material,
	name: string
)
	local phi = math.pi / (2 * n)
	local a = r * math.cos(phi)
	local len = 2 * (a + t) * math.tan(phi) + 0.02
	for i = 1, n do
		local yaw = (i - 0.5) * math.pi / n - math.pi / 2
		trim(
			m,
			cf * CFrame.new(0, y - h / 2, 0) * CFrame.Angles(0, yaw, 0),
			0,
			0,
			-(a + t / 2 - 0.06),
			len,
			h,
			t,
			color,
			material,
			name
		)
	end
end

-- A table top with round ends (`len` along x, `wid` across), its top at `y`: a board and a disc
-- at each end.
local function stadium(
	m: Model,
	cf: CFrame,
	y: number,
	len: number,
	wid: number,
	th: number,
	color: Color3,
	material: Enum.Material,
	name: string
)
	trim(m, cf, 0, y - th / 2, 0, len - wid, th, wid, color, material, name)
	for _, s in { -1, 1 } do
		rod(m, at(cf, s * (len - wid) / 2, y - th / 2, 0), wid, th, "y", color, material, name)
	end
end

-- The raised padded rail round such a top: two straights and a half-ring at each end.
local function stadiumRail(m: Model, cf: CFrame, y: number, len: number, wid: number, t: number, h: number)
	local r = wid / 2
	for _, s in { -1, 1 } do
		trim(m, cf, 0, y - h / 2, s * (r + t / 2 - 0.06), len - wid, h, t, LEATHER, M.Leather, "Rail")
		arc(
			m,
			cf * CFrame.new(s * (len - wid) / 2, 0, 0) * CFrame.Angles(0, -s * math.pi / 2, 0),
			y,
			r,
			t,
			h,
			5,
			LEATHER,
			M.Leather,
			"Rail"
		)
	end
end

-- A turned pedestal under a table: a column on a foot, its top at `h`.
local function pedestal(m: Model, cf: CFrame, x: number, z: number, h: number, foot: number)
	hard(rod(m, at(cf, x, h / 2, z), 0.8, h, "y", WOOD, M.Wood, "Pedestal"))
	rod(m, at(cf, x, h * 0.72, z), 1.05, 0.22, "y", WOOD, M.Wood, "Collar")
	rod(m, at(cf, x, 0.11, z), foot, 0.22, "y", dark(WOOD, 0.2), M.Wood, "Foot")
	rod(m, at(cf, x, 0.25, z), foot * 0.62, 0.1, "y", BRASS, M.Metal, "Ring")
end

-- The dealer's tray: a steel well with five rows of painted discs lying in it.
local function tray(m: Model, cf: CFrame, x: number, y: number, z: number, w: number)
	trim(m, cf, x, y + 0.04, z, w, 0.08, 0.74, INK, M.Metal, "Tray")
	local step = (w - 0.3) / 5
	for i = 1, 5 do
		rod(m, at(cf, x - (w - 0.3) / 2 + (i - 0.5) * step, y + 0.17, z), 0.3, 0.6, "z", CHIPS[i], SMOOTH, "Discs")
	end
end

-- A card shoe (a black box with a sloped mouth and the edge of a card showing).
local function shoe(m: Model, cf: CFrame, x: number, y: number, z: number, yaw: number)
	local c = at(cf, x, y, z) * CFrame.Angles(0, yaw, 0)
	trim(m, c, 0, 0.2, 0, 0.5, 0.4, 0.9, INK, SMOOTH, "Shoe")
	trim(m, c * CFrame.Angles(math.rad(-24), 0, 0), 0, 0.2, -0.52, 0.36, 0.03, 0.4, CARD, SMOOTH, "Card")
end

-- A playing card lying on the felt (its back: no face, no number).
local function card(m: Model, cf: CFrame, x: number, y: number, z: number, yaw: number)
	trim(m, at(cf, x, y + 0.012, z) * CFrame.Angles(0, yaw, 0), 0, 0, 0, 0.34, 0.016, 0.5, CARD, SMOOTH, "Card")
end

-- Seats ---------------------------------------------------------------------------------------------------

-- A swivel stool, its seat 2.3 up: a weighted base, a chrome column, a round padded seat and a
-- low back on a chrome stay. It faces -Z.
function CasinoLooks.stool(parent: Instance?, cf: CFrame, color: Color3?): Model
	local m = piece("Stool", parent)
	local pad = color or LEATHER
	rod(m, at(cf, 0, 0.07, 0), 1.35, 0.14, "y", INK, M.Metal, "Base")
	rod(m, at(cf, 0, 1.1, 0), 0.2, 2.0, "y", CHROME, M.Metal, "Column")
	local seat = hard(rod(m, at(cf, 0, 2.2, 0), 1.45, 0.3, "y", pad, M.Leather, "Seat"))
	trim(m, cf, 0, 2.7, 0.66, 0.5, 0.8, 0.08, CHROME, M.Metal, "Stay")
	trim(m, cf, 0, 3.12, 0.68, 1.3, 0.62, 0.2, pad, M.Leather, "Back")
	return seal(m, cf, seat)
end

-- A club chair for a seated table, its seat 1.9 up: a dark frame, a
-- cushion, a padded back with a brass rail along its top, and two arms. It faces -Z.
function CasinoLooks.chair(parent: Instance?, cf: CFrame, color: Color3?): Model
	local m = piece("Chair", parent)
	local pad = color or FELT_RED
	local frame = solid(m, cf, 0, 0.7, 0, 1.8, 1.4, 1.7, WOOD, M.Wood, "Frame")
	solid(m, cf, 0, 1.65, -0.08, 1.7, 0.5, 1.5, pad, M.Fabric, "Cushion")
	solid(m, cf, 0, 2.45, 0.72, 1.8, 2.1, 0.36, pad, M.Fabric, "Back")
	trim(m, cf, 0, 3.54, 0.72, 1.86, 0.1, 0.42, BRASS, M.Metal, "TopRail")
	for _, s in { -1, 1 } do
		trim(m, cf, s * 0.84, 2.05, 0, 0.26, 0.7, 1.5, WOOD, M.Wood, "Arm")
	end
	return seal(m, cf, frame)
end

-- Tables --------------------------------------------------------------------------------------------------

local TOP_STAND = 3.3 -- a table you stand or perch at
local TOP_SIT = 3.1 -- a table you sit at

-- Where the seats of each kind of table stand, and where its dealer does: { x, z } in the
-- table's frame; each faces the table's middle.
CasinoLooks.SEATS = {
	half = {},
	wheel = { { -1.6, -3.9 }, { 0.9, -3.9 }, { 3.4, -3.9 }, { 6.6, 0 } },
	long = { { -4.2, -4.5 }, { -1.4, -4.5 }, { 1.4, -4.5 }, { 4.2, -4.5 }, { -8.1, 0 }, { 8.1, 0 } },
	oval = { { -3, -4.4 }, { 0, -4.4 }, { 3, -4.4 }, { -3, 4.4 }, { 3, 4.4 }, { -6.9, 0 }, { 6.9, 0 } },
} :: { [string]: { { number } } }
for i = 1, 5 do
	local a = math.rad(i * 30)
	table.insert(CasinoLooks.SEATS.half, { 5.1 * math.cos(a), -5.1 * math.sin(a) })
end
CasinoLooks.DEALER = {
	half = { 0, 2.6 },
	wheel = { -1.2, 3.7 },
	long = { 0, 4.4 },
	oval = { 0, 4.3 },
} :: { [string]: { number } }

-- "half": a half-round card table, its players' side -Z: the felt under a padded rail, five
-- places marked on it and a few cards lying face down, a straight dealer's side with the tray,
-- the shoe and the discard rack, on two turned pedestals.
function CasinoLooks.half(parent: Instance?, cf: CFrame, felt: Color3?): Model
	local m = piece("CardTable", parent)
	local f = felt or FELT
	local r, top = 3.6, TOP_STAND
	local body = solid(m, cf, 0, top - 0.6, -0.9, 4.8, 0.6, 2.4, WOOD, M.Wood, "Apron")
	fan(m, cf, top, r, 0.32, 6, f, M.Fabric, "Felt")
	trim(m, cf, 0, top - 0.16, 0.46, 2 * r, 0.32, 0.92, f, M.Fabric, "Felt")
	arc(m, cf, top + 0.16, r, 0.55, 0.5, 6, LEATHER, M.Leather, "Rail")
	for _, s in { -1, 1 } do
		trim(m, cf, s * (r + 0.2), top - 0.09, 0.46, 0.55, 0.5, 1.1, LEATHER, M.Leather, "Rail")
	end
	trim(m, cf, 0, top - 0.12, 1.0, 2 * r + 0.9, 0.44, 0.2, WOOD, M.Wood, "Lip")
	for i = 1, 5 do
		local a = math.rad(i * 30)
		rod(m, at(cf, 2.35 * math.cos(a), top + 0.011, -2.35 * math.sin(a)), 0.6, 0.02, "y", PLACE, SMOOTH, "Place")
	end
	for _, i in { 1, 3, 4 } do
		local a = math.rad(i * 30)
		card(m, cf, 1.5 * math.cos(a), top, -1.5 * math.sin(a), a + 0.3)
	end
	card(m, cf, -0.3, top, -0.35, 0.1)
	card(m, cf, 0.12, top + 0.01, -0.3, -0.12)
	tray(m, cf, 0, top, 0.46, 2.6)
	shoe(m, cf, -2.5, top, 0.3, 0.5)
	local rack = trim(m, cf, 2.5, top + 0.16, 0.42, 0.46, 0.32, 0.66, rgb(170, 40, 46), SMOOTH, "Discards")
	rack.Transparency = 0.35
	for _, s in { -1, 1 } do
		pedestal(m, cf, s * 1.7, -0.9, top - 0.3, 1.9)
	end
	return seal(m, cf, body)
end

-- "long": a long table with round ends, thirteen studs by five and a half: felt under a raised
-- padded rail, the lines of its layout along both sides, the tray, the shoe and the discard
-- rack at the dealer's side (+Z), on two pedestals.
function CasinoLooks.long(parent: Instance?, cf: CFrame, felt: Color3?): Model
	local m = piece("LongTable", parent)
	local f = felt or FELT_RED
	local len, wid, top = 13, 5.6, TOP_SIT
	local body = solid(m, cf, 0, top - 0.62, 0, len - wid + 2.4, 0.6, wid - 1.6, WOOD, M.Wood, "Apron")
	stadium(m, cf, top, len, wid, 0.32, f, M.Fabric, "Felt")
	stadiumRail(m, cf, top + 0.16, len, wid, 0.55, 0.5)
	for _, z in { -1.25, -1.9, 1.9 } do
		trim(m, cf, 0, top + 0.008, z, len - wid + 1.6, 0.012, 0.06, CREAM, SMOOTH, "Line")
	end
	for i = -3, 3 do
		trim(m, cf, i * 1.3, top + 0.008, -1.58, 0.06, 0.012, 0.66, CREAM, SMOOTH, "Line")
	end
	tray(m, cf, 0, top, 1.15, 2.8)
	shoe(m, cf, -2.6, top, 1.0, 0.4)
	local rack = trim(m, cf, 2.6, top + 0.16, 1.1, 0.46, 0.32, 0.66, rgb(170, 40, 46), SMOOTH, "Discards")
	rack.Transparency = 0.35
	card(m, cf, -0.5, top, -0.4, 0.2)
	card(m, cf, 0.1, top, -0.45, -0.1)
	card(m, cf, 0.9, top, 0.2, 1.5)
	for _, s in { -1, 1 } do
		pedestal(m, cf, s * 3.2, 0, top - 0.3, 2.3)
	end
	return seal(m, cf, body)
end

-- "oval": a seated card table with round ends, ten and a half studs by five and a half: a
-- wooden racetrack with brass cup rings round the felt, a raised padded rail, five cards face
-- down along the middle, a few low stacks of painted discs and the dealer's tray (+Z), on two
-- pedestals.
function CasinoLooks.oval(parent: Instance?, cf: CFrame, felt: Color3?): Model
	local m = piece("OvalTable", parent)
	local f = felt or FELT_BLUE
	local len, wid, top = 10.5, 5.4, TOP_SIT
	local body = solid(m, cf, 0, top - 0.62, 0, len - wid + 2.2, 0.6, wid - 1.6, WOOD, M.Wood, "Apron")
	stadium(m, cf, top - 0.02, len, wid, 0.3, pale(WOOD, 0.12), M.Wood, "Racetrack")
	stadium(m, cf, top, len - 1.5, wid - 1.5, 0.3, f, M.Fabric, "Felt")
	stadiumRail(m, cf, top + 0.16, len, wid, 0.55, 0.5)
	for _, p in CasinoLooks.SEATS.oval do
		local v = Vector3.new(p[1], 0, p[2])
		local inn = v.Unit * (v.Magnitude - 2.35)
		rod(m, at(cf, inn.X + 0.7, top - 0.008, inn.Z), 0.42, 0.03, "y", BRASS, M.Metal, "CupRing")
	end
	for i = -2, 2 do
		card(m, cf, i * 0.5, top, 0, 0)
	end
	for i, p in { { -2.6, -1.1 }, { 0.4, -1.3 }, { 2.7, -0.9 }, { -2.4, 1.2 }, { 2.9, 1.1 } } do
		rod(m, at(cf, p[1], top + 0.09 + 0.03 * i, p[2]), 0.3, 0.18 + 0.06 * i, "y", CHIPS[i], SMOOTH, "Discs")
	end
	tray(m, cf, 0, top, 1.35, 1.9)
	rod(m, at(cf, 1.5, top + 0.03, 0.9), 0.36, 0.06, "y", CARD, SMOOTH, "Button")
	for _, s in { -1, 1 } do
		pedestal(m, cf, s * 2.6, 0, top - 0.3, 2.2)
	end
	return seal(m, cf, body)
end

-- The layout painted on a wheel table's felt: a green end cell, three rows of twelve cells in
-- two colours with cream lines between, and a row of plain boxes under them. No numbers, no
-- words: it is a pattern.
local function layout(felt: BasePart)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Layout"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 1
	gui.Parent = felt
	local function cell(x: number, y: number, w: number, h: number, color: Color3?)
		local fr = Instance.new("Frame")
		fr.Position = UDim2.fromScale(x, y)
		fr.Size = UDim2.fromScale(w, h)
		fr.BorderSizePixel = 0
		if color then
			fr.BackgroundColor3 = color
		else
			fr.BackgroundTransparency = 1
		end
		local line = Instance.new("UIStroke")
		line.Color = CREAM
		line.Thickness = 1.5
		line.Parent = fr
		fr.Parent = gui
	end
	local red, black = rgb(170, 40, 44), rgb(28, 28, 32)
	cell(0.03, 0.08, 0.07, 0.6, rgb(40, 150, 90))
	local cw = 0.86 / 12
	for i = 0, 11 do
		for j = 0, 2 do
			cell(0.1 + i * cw, 0.08 + j * 0.2, cw, 0.2, if (i * 2 + j) % 3 == 0 or (i + j) % 2 == 0 then red else black)
		end
	end
	for i = 0, 2 do
		cell(0.1 + i * cw * 4, 0.68, cw * 4, 0.12)
	end
	for i = 0, 5 do
		cell(0.1 + i * cw * 2, 0.8, cw * 2, 0.12)
	end
end

-- "wheel": a wheel table, eleven studs by four and a half, its players' side -Z and the wheel
-- at its -x end: a wooden top with a padded rail on three sides, the felt with its layout, a
-- few stacks of painted discs and a marker on it, and the wheel in a round housing: a bowl, a
-- dark track, eighteen spokes of colour, a brass cone and a turret. It stands still.
function CasinoLooks.wheel(parent: Instance?, cf: CFrame): Model
	local m = piece("WheelTable", parent)
	local top = TOP_STAND
	local body = solid(m, cf, 0.6, top - 0.2, 0, 9.4, 0.4, 4.6, WOOD, M.Wood, "Top")
	rod(m, at(cf, -4.1, top - 0.2, 0), 4.6, 0.4, "y", WOOD, M.Wood, "Housing")
	solid(m, cf, 0.4, top - 0.9, 0, 7.4, 1.0, 3.2, dark(WOOD, 0.15), M.Wood, "Apron")
	for _, x in { -3.3, 4.0 } do
		solid(m, cf, x, (top - 0.4) / 2, 0, 0.7, top - 0.4, 3.2, WOOD, M.Wood, "Leg")
		trim(m, cf, x, 0.1, 0, 1.1, 0.2, 3.6, dark(WOOD, 0.2), M.Wood, "Foot")
	end
	local felt = trim(m, cf, 1.6, top + 0.006, 0, 6.6, 0.012, 3.6, FELT, M.Fabric, "Felt")
	layout(felt)
	for _, s in { -1, 1 } do
		trim(m, cf, 0.6, top + 0.02, s * 2.42, 9.8, 0.5, 0.5, LEATHER, M.Leather, "Rail")
	end
	trim(m, cf, 5.42, top + 0.02, 0, 0.5, 0.5, 5.34, LEATHER, M.Leather, "Rail")
	-- (the wheel)
	local w = at(cf, -4.1, top, 0)
	rod(m, at(w, 0, 0.16, 0), 4.0, 0.32, "y", dark(WOOD, 0.25), M.Wood, "Bowl")
	rod(m, at(w, 0, 0.3, 0), 3.5, 0.08, "y", pale(WOOD, 0.2), M.Wood, "Rim")
	rod(m, at(w, 0, 0.33, 0), 3.0, 0.06, "y", INK, SMOOTH, "Track")
	for i = 0, 8 do
		trim(
			m,
			w * CFrame.Angles(0, i * math.pi / 9, 0),
			0,
			0.37,
			0,
			2.9,
			0.03,
			0.26,
			rgb(176, 40, 44),
			SMOOTH,
			"Spoke"
		)
	end
	rod(m, at(w, 0, 0.42, 0), 1.5, 0.14, "y", BRASS, M.Metal, "Cone")
	rod(m, at(w, 0, 0.72, 0), 0.26, 0.6, "y", BRASS, M.Metal, "Turret")
	local knob = trim(m, w, 0, 1.08, 0, 0.36, 0.36, 0.36, BRASS, M.Metal, "Knob")
	knob.Shape = Enum.PartType.Ball
	for i, p in { { 0.2, -0.9 }, { 1.5, 0.3 }, { 2.9, -0.5 }, { 3.6, 0.9 }, { 4.3, -1.2 } } do
		rod(m, at(cf, p[1], top + 0.1 + 0.03 * i, p[2]), 0.3, 0.18 + 0.06 * i, "y", CHIPS[i], SMOOTH, "Discs")
	end
	rod(m, at(cf, 2.2, top + 0.2, 0.9), 0.24, 0.38, "y", CHROME, M.Metal, "Marker")
	return seal(m, cf, body)
end

-- Machines ------------------------------------------------------------------------------------------------

-- A cabinet machine, 2.2 wide, 1.9 deep and 6.5 tall, its screen to -Z: a plinth, a lower
-- cabinet with a coloured panel, a sloped deck with a strip of buttons and one big one, an
-- upper cabinet with its screen (three pale columns on it), a lit panel over that, a rounded
-- topper, and an arm with a ball on its side. Its lights are steady and dim (a hall of them
-- must not outshine the room) and nothing on it can be pressed. `accent`: its panels' colour.
function CasinoLooks.machine(parent: Instance?, cf: CFrame, accent: Color3?, body: Color3?): Model
	local m = piece("Machine", parent)
	local a = accent or rgb(214, 60, 70)
	local cab = body or rgb(34, 30, 40)
	trim(m, cf, 0, 0.2, 0, 2.2, 0.4, 1.9, INK, M.Metal, "Plinth")
	local lower = solid(m, cf, 0, 1.55, 0.05, 2.1, 2.3, 1.7, cab, SMOOTH, "Cabinet")
	trim(m, cf, 0, 1.45, -0.82, 1.7, 1.3, 0.04, dark(a, 0.45), SMOOTH, "Panel")
	local deck = cf * CFrame.new(0, 2.84, -0.86) * CFrame.Angles(math.rad(16), 0, 0)
	trim(m, deck, 0, 0, 0, 2.1, 0.22, 0.95, dark(cab, 0.3), SMOOTH, "Deck")
	trim(m, deck, -0.3, 0.13, 0.05, 1.2, 0.05, 0.2, rgb(150, 134, 76), M.Neon, "Glow")
	rod(m, at(deck, 0.7, 0.14, 0.02), 0.36, 0.09, "y", rgb(70, 140, 90), M.Neon, "Glow")
	solid(m, cf, 0, 4.25, 0.3, 2.1, 3.1, 1.2, cab, SMOOTH, "Cabinet")
	trim(m, cf, 0, 3.85, -0.32, 1.76, 1.56, 0.05, rgb(22, 38, 70), M.Neon, "Screen")
	for _, x in { -0.56, 0, 0.56 } do
		trim(m, cf, x, 3.85, -0.355, 0.46, 1.2, 0.02, rgb(150, 140, 110), SMOOTH, "Screen")
	end
	trim(m, cf, 0, 5.2, -0.32, 1.76, 0.72, 0.05, dark(a, 0.4), M.Neon, "Glow")
	rod(m, at(cf, 0, 6.0, 0.3), 1.0, 2.0, "x", dark(a, 0.35), SMOOTH, "Topper")
	rod(m, at(cf, 1.24, 3.45, 0.1), 0.1, 1.1, "y", CHROME, M.Metal, "Arm")
	local ball = trim(m, cf, 1.24, 4.05, 0.1, 0.32, 0.32, 0.32, rgb(190, 40, 46), SMOOTH, "Ball")
	ball.Shape = Enum.PartType.Ball
	return seal(m, cf, lower)
end

-- The bar ---------------------------------------------------------------------------------------------------

-- The bar's island, `w` wide and 2.2 deep, served from both sides: a cabinet with doors, two
-- stepped shelves of cans, cartons and jugs (soft drinks: nothing here is a bottle of anything
-- else), a soda fountain with its row of taps, two juice dispensers and stacks of glasses.
-- `goods(m, cf, len, kind, colour, dice)`: ShopLooks' rows.
function CasinoLooks.backBar(parent: Instance, cf: CFrame, w: number, goods: any): Model
	local m = piece("BackBar", parent)
	local body = solid(m, cf, 0, 1.6, 0, w, 3.2, 2.2, WOOD, M.Wood, "Cabinet")
	trim(m, cf, 0, 0.16, 0, w + 0.06, 0.32, 2.26, INK, SMOOTH, "Kick")
	solid(m, cf, 0, 3.26, 0, w + 0.2, 0.12, 2.4, rgb(36, 34, 36), M.Marble, "Top")
	solid(m, cf, 0, 3.62, 0, w - 0.6, 0.6, 1.3, WOOD, M.Wood, "Step")
	solid(m, cf, 0, 4.22, 0, w - 1.2, 0.6, 0.5, WOOD, M.Wood, "Step")
	trim(m, cf, 0, 4.56, 0, w - 1.2, 0.08, 0.6, BRASS, M.Metal, "Cap")
	local n = math.max(2, math.floor(w / 2.2))
	for i = 1, n do
		local x = -w / 2 + (i - 0.5) * w / n
		for _, s in { -1, 1 } do
			trim(m, cf, x, 1.7, s * 1.11, w / n - 0.3, 2.4, 0.03, pale(WOOD, 0.08), M.Wood, "Door")
			rod(m, at(cf, x + w / n / 2 - 0.3, 2.3, s * 1.15), 0.08, 0.5, "y", BRASS, M.Metal, "Pull")
		end
	end
	local dice = Parts.own(cf)
	local kinds = { "cans", "cartons", "jugs", "cans" }
	local colours = { rgb(200, 60, 50), rgb(240, 170, 60), rgb(90, 160, 90), rgb(70, 110, 190) }
	local k = 0
	for _, s in { -1, 1 } do
		local turn = if s < 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
		for _, row in { { 3.32, 0.92 }, { 3.92, 0.45 } } do
			k += 1
			goods(m, at(cf, -w / 4, row[1], s * row[2]) * turn, w / 2 - 1.2, kinds[k], colours[k], dice)
		end
		-- (glasses, stacked two high, at the other end of that side)
		for i = 0, 3 do
			for j = 0, 1 do
				local g = rod(
					m,
					at(cf, s * (w / 4 - 0.6 + i * 0.4), 3.5 + j * 0.34, s * 0.9),
					0.3,
					0.34,
					"y",
					rgb(214, 226, 232),
					M.Glass,
					"Glass"
				)
				g.Transparency = 0.45
			end
		end
	end
	-- (the fountain at one end, the dispensers at the other)
	local fx = w / 2 - 1.1
	trim(m, cf, fx, 3.9, 0, 1.3, 1.2, 1.1, CHROME, M.Metal, "Fountain")
	trim(m, cf, fx, 4.58, 0, 1.4, 0.16, 1.2, INK, SMOOTH, "FountainTop")
	for i = -2, 2 do
		for _, s in { -1, 1 } do
			trim(m, cf, fx + i * 0.24, 3.75, s * 0.62, 0.1, 0.34, 0.14, INK, SMOOTH, "Tap")
		end
	end
	for i, col in { rgb(240, 150, 40), rgb(210, 60, 70) } do
		local x = -w / 2 + 0.7 + (i - 1) * 1.0
		rod(m, at(cf, x, 3.48, 0), 0.7, 0.3, "y", INK, SMOOTH, "DispenserBase")
		local tank = rod(m, at(cf, x, 4.2, 0), 0.62, 1.1, "y", col, M.Glass, "Juice")
		tank.Transparency = 0.25
		rod(m, at(cf, x, 4.8, 0), 0.7, 0.12, "y", INK, SMOOTH, "DispenserLid")
	end
	return seal(m, cf, body)
end

-- Fittings --------------------------------------------------------------------------------------------------

-- A square pillar `w` across and `h` tall: a marble shaft on a stepped base under a stepped
-- capital, a brass band under the capital. Its shaft collides.
function CasinoLooks.pillar(parent: Instance, cf: CFrame, w: number, h: number, color: Color3): Model
	local m = piece("Pillar", parent)
	local shaft = solid(m, cf, 0, h / 2, 0, w, h, w, color, M.Marble, "Shaft")
	trim(m, cf, 0, 0.35, 0, w + 0.5, 0.7, w + 0.5, dark(color, 0.12), M.Marble, "Base")
	trim(m, cf, 0, 0.85, 0, w + 0.24, 0.3, w + 0.24, color, M.Marble, "Base")
	trim(m, cf, 0, h - 0.35, 0, w + 0.5, 0.7, w + 0.5, dark(color, 0.08), M.Marble, "Capital")
	trim(m, cf, 0, h - 0.95, 0, w + 0.14, 0.2, w + 0.14, BRASS, M.Metal, "Band")
	return seal(m, cf, shaft)
end

-- A chandelier hung from `cf` (a point on the ceiling) on a stem `drop` long: three tiers, each
-- a brass plate over a glowing one, the widest `dia` across, glass drops round the upper two
-- and a glowing ball under the lowest. Its glow is the room's (Career/RoomLights takes a neon
-- part with the room's lamps); the caller hangs the Light in "Bulb". Nothing of it collides.
function CasinoLooks.chandelier(parent: Instance?, cf: CFrame, dia: number, drop: number): Model
	local m = piece("Chandelier", parent)
	rod(m, at(cf, 0, -drop / 2, 0), 0.22, drop, "y", BRASS, M.Metal, "Stem")
	rod(m, at(cf, 0, -0.1, 0), 1.2, 0.2, "y", BRASS, M.Metal, "Rose")
	local y = -drop
	for i, k in { 1, 0.66, 0.36 } do
		local d = dia * k
		rod(m, at(cf, 0, y, 0), d, 0.24, "y", BRASS, M.Metal, "Tier")
		rod(m, at(cf, 0, y - 0.2, 0), d * 0.45, 0.16, "y", AMBER, M.Neon, "Shade")
		if i < 3 then
			local n = if i == 1 then 10 else 8
			for j = 1, n do
				local a = (j - 0.5) / n * math.pi * 2
				local g = rod(
					m,
					at(cf, math.cos(a) * (d / 2 - 0.15), y - 0.75, math.sin(a) * (d / 2 - 0.15)),
					0.2,
					1.1,
					"y",
					rgb(226, 234, 238),
					M.Glass,
					"Drop"
				)
				g.Transparency = 0.3
			end
		end
		y -= 1.3
	end
	local bulb = trim(m, cf, 0, y + 0.6, 0, 0.9, 0.9, 0.9, AMBER, M.Neon, "Bulb")
	bulb.Shape = Enum.PartType.Ball
	m.PrimaryPart = bulb
	bulb.PivotOffset = bulb.CFrame:ToObjectSpace(cf)
	return m
end

-- A length of balustrade from `a` to `b` (world, on the floor), 3.6 high: a shoe, brass
-- balusters under two studs apart, a wooden handrail on a brass strip, and a post with a
-- cap at `a` (`last`: at `b` too). One Model a length: keep a length to twelve studs.
function CasinoLooks.balustrade(parent: Instance, a: Vector3, b: Vector3, last: boolean?): Model
	local m = piece("Balustrade", parent)
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
	local h = 3.6
	local shoe_ = slim(m, cf, 0, 0.1, 0, len, 0.2, 0.34, WOOD, M.Wood, "Shoe")
	solid(m, cf, 0, h - 0.13, 0, len, 0.26, 0.44, WOOD, M.Wood, "Handrail")
	trim(m, cf, 0, h - 0.3, 0, len, 0.08, 0.3, BRASS, M.Metal, "Strip")
	local n = math.max(1, math.floor(len / 1.8))
	for i = 1, n do
		local x = -len / 2 + (i - 0.5) * len / n
		slim(m, cf, x, (h - 0.14) / 2 + 0.05, 0, 0.13, h - 0.44, 0.13, BRASS, M.Metal, "Baluster")
	end
	local ends = if last then { -len / 2, len / 2 } else { -len / 2 }
	for _, x in ends do
		solid(m, cf, x, (h + 0.3) / 2, 0, 0.42, h + 0.3, 0.42, WOOD, M.Wood, "Post")
		trim(m, cf, x, h + 0.36, 0, 0.56, 0.12, 0.56, BRASS, M.Metal, "Cap")
	end
	m.PrimaryPart = shoe_
	return m
end

-- A steel strongroom rack `w` wide (along x), 2 deep and 7 high, its open front at -z: four
-- posts, a lipped shelf at 0.4, 2.7 and 5.0 and one across the top. Nothing kept on it: what's
-- on it is the loot. CasinoLooks.RACK: the three shelves' tops.
CasinoLooks.RACK = { 0.4, 2.7, 5.0 }
function CasinoLooks.rack(parent: Instance?, cf: CFrame, w: number): Model
	local m = piece("Rack", parent)
	local steel, post = rgb(112, 116, 122), rgb(58, 60, 66)
	local mid: BasePart? = nil
	for i, y in { 0.4, 2.7, 5.0, 6.95 } do
		local deck = solid(m, cf, 0, y - 0.06, 0, w - 0.24, 0.12, 1.9, steel, M.Metal, "Shelf")
		if i == 2 then
			mid = deck
		end
		if i < 4 then
			trim(m, cf, 0, y + 0.07, 0.93, w - 0.3, 0.14, 0.04, steel, M.Metal, "ShelfLip")
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			solid(m, cf, sx * (w / 2 - 0.1), 3.5, sz * 0.9, 0.2, 7, 0.2, post, M.Metal, "Post")
		end
	end
	return seal(m, cf, mid :: BasePart)
end

-- A queue post: a brass stanchion on a weighted foot with a ball on top.
function CasinoLooks.stanchion(parent: Instance?, cf: CFrame): Model
	local m = piece("Stanchion", parent)
	rod(m, at(cf, 0, 0.08, 0), 1.0, 0.16, "y", BRASS, M.Metal, "Foot")
	local post = hard(rod(m, at(cf, 0, 1.7, 0), 0.18, 3.1, "y", BRASS, M.Metal, "Post"))
	local ball = trim(m, cf, 0, 3.36, 0, 0.34, 0.34, 0.34, BRASS, M.Metal, "Ball")
	ball.Shape = Enum.PartType.Ball
	return seal(m, cf, post)
end

-- A velvet rope hung between two stanchions' tops (world points): three straight lengths, the
-- middle one lowest.
function CasinoLooks.rope(parent: Instance, a: Vector3, b: Vector3)
	local m = piece("Rope", parent)
	local sag = Vector3.new(0, 0.5, 0)
	local p = { a, a:Lerp(b, 0.3) - sag, a:Lerp(b, 0.7) - sag, b }
	for i = 1, 3 do
		local len = (p[i + 1] - p[i]).Magnitude
		local seg = rod(
			m,
			CFrame.lookAt((p[i] + p[i + 1]) / 2, p[i + 1]) * CFrame.Angles(0, math.pi / 2, 0),
			0.16,
			len + 0.05,
			"x",
			FELT_RED,
			M.Fabric,
			"Rope"
		)
		if i == 2 then
			m.PrimaryPart = seg
		end
	end
end

-- A carpet `w` by `d` lying on `cf` (the floor): its ground in `base`, a border line and a
-- lattice of diamonds in `accent`, small ones between the large. The pattern is drawn on the
-- carpet's own face (no part a diamond), so it costs one part whatever its size.
function CasinoLooks.carpet(parent: Instance, cf: CFrame, w: number, d: number, base: Color3, accent: Color3): Part
	local p =
		Parts.deco(parent, Vector3.new(w, 0.05, d), cf * CFrame.new(0, 0.025, 0), base, M.Fabric, { Name = "Carpet" })
	local pps = math.clamp(math.floor(1000 / math.max(w, d)), 4, 12)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Pattern"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.LightInfluence = 1
	gui.ClipsDescendants = true
	gui.Parent = p
	local W, D = w * pps, d * pps
	local function mark(x: number, y: number, sx: number, sy: number, turn: number, color: Color3)
		local fr = Instance.new("Frame")
		fr.AnchorPoint = Vector2.new(0.5, 0.5)
		fr.Position = UDim2.fromOffset(x, y)
		fr.Size = UDim2.fromOffset(sx, sy)
		fr.Rotation = turn
		fr.BorderSizePixel = 0
		fr.BackgroundColor3 = color
		fr.Parent = gui
	end
	local line = math.max(2, pps * 0.3)
	local inset = pps * 1.2
	for _, s in { 0, 1 } do
		mark(W / 2, if s == 0 then inset else D - inset, W - 2 * inset, line, 0, accent)
		mark(if s == 0 then inset else W - inset, D / 2, line, D - 2 * inset, 0, accent)
	end
	local pitch = 6
	local nx, nz = math.max(1, math.floor((w - 5) / pitch)), math.max(1, math.floor((d - 5) / pitch))
	local big, small = pps * 1.5, pps * 0.6
	local deep = base:Lerp(Color3.new(), 0.35)
	for i = 0, nx do
		for j = 0, nz do
			local x = W / 2 + (i - nx / 2) * pitch * pps
			local y = D / 2 + (j - nz / 2) * pitch * pps
			mark(x, y, big, big, 45, accent)
			mark(x, y, big * 0.55, big * 0.55, 45, deep)
			if i < nx and j < nz then
				mark(x + pitch * pps / 2, y + pitch * pps / 2, small, small, 45, accent)
			end
		end
	end
	return p
end

-- Lettering on one face of a sign. `lit`: it reads in the dark.
function CasinoLooks.lettering(sign: BasePart, face: Enum.NormalId, text: string, color: Color3, lit: boolean?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = if lit then 0 else 1
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.Bodoni
	label.TextColor3 = color
	label.Parent = gui
end

-- A star for the sign: five glowing bars crossed on `cf` (its face -Z), `r` out.
function CasinoLooks.star(parent: Instance, cf: CFrame, r: number, color: Color3)
	for i = 0, 4 do
		Parts.deco(
			parent,
			Vector3.new(2 * r, r * 0.16, 0.12),
			cf * CFrame.Angles(0, 0, i * math.pi / 5),
			color,
			M.Neon,
			{ Name = "LightBox" } -- (Brawl's daylight dulls it)
		)
	end
end

-- A palm in a stone planter, about fourteen studs tall: a stem in four lengths, leaning a
-- little, and a crown of seven long fronds drooping under four short ones standing. One Model; its planter collides.
function CasinoLooks.palm(parent: Instance?, cf: CFrame, stone: Color3): Model
	local m = piece("Palm", parent)
	local box = solid(m, cf, 0, 0.8, 0, 3.2, 1.6, 3.2, stone, M.Concrete, "Planter")
	trim(m, cf, 0, 1.66, 0, 3.5, 0.2, 3.5, dark(stone, 0.12), M.Concrete, "Coping")
	trim(m, cf, 0, 1.62, 0, 2.7, 0.1, 2.7, rgb(70, 54, 40), M.Ground, "Soil")
	local bark = rgb(122, 98, 70)
	local c = at(cf, 0, 1.6, 0)
	for i = 1, 4 do
		c = c * CFrame.Angles(0, 0, math.rad(if i == 1 then 3 else 2.5))
		hard(rod(m, at(c, 0, 1.4, 0), 0.8 - i * 0.07, 2.9, "y", bark, M.Wood, "Stem"))
		c = at(c, 0, 2.8, 0)
	end
	local head = trim(m, c, 0, 0.2, 0, 1.3, 1.1, 1.3, dark(LEAF, 0.2), M.Grass, "Crown")
	head.Shape = Enum.PartType.Ball
	for i = 1, 7 do
		local turn = c * CFrame.Angles(0, i * math.pi * 2 / 7, 0) * CFrame.Angles(math.rad(-26), 0, 0)
		trim(m, turn, 0, 0.5, -3.0, 1.5, 0.3, 5.6, LEAF, M.Grass, "Frond")
	end
	for i = 1, 4 do
		local turn = c * CFrame.Angles(0, i * math.pi / 2 + 0.4, 0) * CFrame.Angles(math.rad(24), 0, 0)
		trim(m, turn, 0, 0.5, -1.8, 1.2, 0.3, 3.4, pale(LEAF, 0.12), M.Grass, "Frond")
	end
	return seal(m, cf, box)
end

-- Stamps -----------------------------------------------------------------------------------------------------

-- A piece of `kind` (one of this file's builders that takes (parent, cf, colour)) stood on `cf`:
-- built once for each kind and colour, then cloned and moved.
local protos: { [string]: Model } = {}
function CasinoLooks.stamp(kind: string, parent: Instance, cf: CFrame, color: Color3?): Model
	local key = kind .. (if color then string.format(":%d,%d,%d", color.R * 255, color.G * 255, color.B * 255) else "")
	local proto = protos[key]
	if not proto then
		proto = (CasinoLooks :: any)[kind](nil, CFrame.identity, color)
		protos[key] = proto
	end
	local m = proto:Clone()
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

return CasinoLooks
