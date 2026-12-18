-- ModuleScript → Server.Nights.Career.LootLooks.Flat
-- The sixth batch (Career/LootLooks): the flat things, built here from parts because the mesh
-- generator makes bricks of them (docs/LOOT-MODELS.md, "Tried and rejected"): the four bank
-- cards, the gift cards on their stand, the cheap phone, the new phone in its box and the
-- silverware in its case. And the evening dress, folded in its box: the generator refused that
-- prompt, and a refused prompt isn't reworded.
-- No name or mark of any real bank, card network, maker or shop on any of them.

local Kit = require(script.Parent.Kit)

local box, ycyl, zcyl, ball, egg = Kit.box, Kit.ycyl, Kit.zcyl, Kit.ball, Kit.egg
local V = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local WOOD = Enum.Material.Wood
local FOIL = Enum.Material.Foil
local NEON = Enum.Material.Neon
local CARDBOARD = Enum.Material.Cardboard

local GOLD = rgb(214, 182, 100)
local SILVER = rgb(208, 208, 214)

local builds: { [string]: () -> (Model, BasePart) } = {}

-- A slab lying flat with rounded corners: w wide, t thick, l long, corner radius r, its middle at
-- (x, y, z). The first box is returned (a Handle).
local function slab(
	m: Model,
	w: number,
	t: number,
	l: number,
	r: number,
	x: number,
	y: number,
	z: number,
	c: Color3,
	mat: Enum.Material?,
	rf: number?
): Part
	local first = box(m, w, t, l - 2 * r, x, y, z, c, mat, { rf = rf })
	box(m, w - 2 * r, t - 0.002, l, x, y, z, c, mat, { rf = rf })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			ycyl(m, t - 0.002, 2 * r, x + sx * (w / 2 - r), y, z + sz * (l / 2 - r), c, mat, rf)
		end
	end
	return first
end

-- Bank cards --------------------------------------------------------------------------------------
-- A card lying face up, a little larger than life (so it reads on a dresser): rounded corners, a
-- band across the top, the chip with its contacts, the embossed number in four groups, a name
-- and a date, a hologram. The tiers differ by colour and by what they're made of (plastic for the
-- debit card, metal for the rest). (Career/Hacker: the Hacking perk runs them.)
local function card(
	face: Color3,
	band: Color3,
	digits: Color3,
	sheen: number,
	mat: Enum.Material,
	edge: Color3?
): (Model, BasePart)
	local m = Instance.new("Model")
	local handle = slab(m, 0.66, 0.03, 0.42, 0.045, 0, 0.015, 0, face, mat, sheen)
	local y = 0.031
	if edge then
		-- (a metal card's bright rim, just under its face)
		slab(m, 0.672, 0.012, 0.432, 0.05, 0, 0.012, 0, edge, METAL, 0.3)
	end
	box(m, 0.656, 0.004, 0.07, 0, y, -0.12, band, mat, { rf = sheen })
	box(m, 0.656, 0.004, 0.008, 0, y, -0.076, digits)
	-- (the chip: its plate, the lines between its contacts)
	box(m, 0.105, 0.01, 0.085, -0.2, y + 0.003, -0.012, GOLD, METAL, { rf = 0.3 })
	box(m, 0.107, 0.012, 0.005, -0.2, y + 0.003, -0.012, rgb(140, 112, 52), METAL)
	box(m, 0.005, 0.012, 0.087, -0.218, y + 0.003, -0.012, rgb(140, 112, 52), METAL)
	box(m, 0.005, 0.012, 0.087, -0.182, y + 0.003, -0.012, rgb(140, 112, 52), METAL)
	for i = 0, 3 do
		box(m, 0.11, 0.009, 0.03, -0.21 + i * 0.14, y + 0.002, 0.078, digits, mat, { rf = sheen })
	end
	box(m, 0.22, 0.007, 0.018, -0.155, y + 0.001, 0.142, digits)
	box(m, 0.07, 0.007, 0.018, 0.05, y + 0.001, 0.142, digits)
	box(m, 0.085, 0.006, 0.062, 0.225, y + 0.001, -0.012, rgb(204, 212, 230), FOIL, { rf = 0.45 })
	box(m, 0.04, 0.007, 0.03, 0.225, y + 0.001, -0.012, rgb(150, 200, 226), FOIL, { rf = 0.45 })
	m.WorldPivot = CFrame.identity
	return m, handle
end

builds.DebitCard = function()
	return card(rgb(44, 88, 146), rgb(118, 160, 208), rgb(226, 230, 236), 0.06, SMOOTH)
end

builds.GoldCard = function()
	return card(rgb(196, 158, 78), rgb(234, 208, 140), rgb(250, 240, 214), 0.2, METAL, rgb(236, 214, 150))
end

builds.PlatinumCard = function()
	return card(rgb(178, 182, 190), rgb(120, 126, 138), rgb(240, 242, 246), 0.25, METAL, rgb(232, 234, 240))
end

builds.BlackCard = function()
	return card(rgb(26, 26, 30), rgb(64, 64, 72), rgb(196, 196, 202), 0.14, METAL, rgb(150, 152, 160))
end

-- Gift cards --------------------------------------------------------------------------------------
-- A counter stand of gift cards: two rows of three leaning back, each a bright card with a gold
-- ribbon tied round it and a pale strip for the amount.
builds.GiftCards = function()
	local m = Instance.new("Model")
	local stand = rgb(46, 46, 52)
	local handle = box(m, 0.6, 0.04, 0.22, 0, 0.02, 0.02, stand, SMOOTH, { rf = 0.05 })
	box(m, 0.6, 0.5, 0.025, 0, 0.27, 0.105, stand, SMOOTH, { r = V(10, 0, 0) })
	box(m, 0.58, 0.05, 0.035, 0, 0.065, -0.07, stand)
	box(m, 0.58, 0.16, 0.05, 0, 0.12, 0.01, stand)
	local colours = {
		rgb(206, 60, 64),
		rgb(60, 124, 214),
		rgb(72, 172, 96),
		rgb(232, 176, 56),
		rgb(150, 92, 206),
		rgb(40, 168, 176),
	}
	for row = 0, 1 do
		for col = 0, 2 do
			local cf = CFrame.new((col - 1) * 0.19, 0.17 + row * 0.13, -0.03 + row * 0.07)
				* CFrame.Angles(math.rad(10), 0, 0)
			local function on(
				dx: number,
				dy: number,
				dz: number,
				sx: number,
				sy: number,
				sz: number,
				c: Color3,
				mat: Enum.Material?,
				rf: number?
			)
				local p = cf * V(dx, dy, dz)
				box(m, sx, sy, sz, p.X, p.Y, p.Z, c, mat, { r = V(10, 0, 0), rf = rf })
			end
			on(0, 0, 0, 0.16, 0.2, 0.012, colours[row * 3 + col + 1], SMOOTH, 0.08)
			on(0, -0.07, -0.007, 0.13, 0.035, 0.003, rgb(244, 240, 230))
			on(0, 0.03, -0.007, 0.162, 0.022, 0.004, GOLD, FOIL, 0.3)
			on(-0.035, 0, -0.007, 0.022, 0.202, 0.004, GOLD, FOIL, 0.3)
			local knot = cf * V(-0.035, 0.03, -0.014)
			ball(m, 0.04, knot.X, knot.Y, knot.Z, rgb(236, 204, 120), FOIL, 0.3)
		end
	end
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- Phones ------------------------------------------------------------------------------------------
-- A cheap old phone with buttons, lying face up: a small pale green screen (lit), the call and
-- hang-up keys, a number pad and a stub of an aerial.
builds.BurnerPhone = function()
	local m = Instance.new("Model")
	local shell = rgb(58, 60, 66)
	local handle = slab(m, 0.34, 0.07, 0.66, 0.06, 0, 0.035, 0.01, shell, SMOOTH, 0.04)
	zcyl(m, 0.04, 0.05, 0.11, 0.035, -0.335, shell)
	box(m, 0.1, 0.008, 0.014, 0, 0.072, -0.285, rgb(18, 18, 20))
	box(m, 0.27, 0.008, 0.21, 0, 0.072, -0.155, rgb(16, 18, 20), SMOOTH, { rf = 0.1 })
	box(m, 0.22, 0.006, 0.16, 0, 0.076, -0.155, rgb(150, 190, 132), NEON)
	box(m, 0.12, 0.007, 0.02, -0.035, 0.077, -0.195, rgb(44, 62, 44))
	box(m, 0.17, 0.007, 0.02, -0.01, 0.077, -0.155, rgb(44, 62, 44))
	box(m, 0.08, 0.007, 0.02, 0.055, 0.077, -0.112, rgb(44, 62, 44))
	-- (the round key between the green one and the red one)
	ycyl(m, 0.012, 0.095, 0, 0.073, 0, rgb(126, 128, 134), METAL, 0.1)
	ycyl(m, 0.014, 0.045, 0, 0.074, 0, rgb(40, 42, 46))
	box(m, 0.065, 0.012, 0.035, -0.11, 0.073, 0, rgb(60, 150, 80))
	box(m, 0.065, 0.012, 0.035, 0.11, 0.073, 0, rgb(184, 60, 56))
	for row = 0, 3 do
		for col = 0, 2 do
			box(m, 0.075, 0.012, 0.048, (col - 1) * 0.095, 0.073, 0.085 + row * 0.066, rgb(198, 200, 206))
		end
	end
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- A new phone in its box: a white lidded box, shrink-wrapped, with the phone pictured on the lid
-- (a dark slab, its screen a sweep of colour), a seal on the front and a stock label.
builds.BoxedPhone = function()
	local m = Instance.new("Model")
	local handle = box(m, 0.53, 0.05, 0.93, 0, 0.025, 0, rgb(214, 214, 220), CARDBOARD)
	box(m, 0.55, 0.13, 0.95, 0, 0.105, 0, rgb(244, 244, 246), SMOOTH, { rf = 0.08 })
	local y = 0.172
	slab(m, 0.3, 0.006, 0.62, 0.045, 0, y, -0.08, rgb(14, 15, 18), SMOOTH, 0.12)
	local sweep = { rgb(126, 74, 204), rgb(78, 108, 230), rgb(58, 170, 214), rgb(112, 214, 178) }
	for i, c in sweep do
		box(m, 0.25, 0.006, 0.136, 0, y + 0.002, -0.284 + (i - 1) * 0.136, c)
	end
	box(m, 0.09, 0.007, 0.02, 0, y + 0.003, -0.33, rgb(240, 240, 244))
	-- (the stock label: bars of different widths)
	box(m, 0.26, 0.004, 0.09, 0, y, 0.37, rgb(250, 250, 250))
	for i, w in { 0.012, 0.006, 0.016, 0.006, 0.01, 0.014, 0.006, 0.012 } do
		box(m, w, 0.005, 0.06, -0.1 + (i - 1) * 0.028, y + 0.001, 0.37, rgb(20, 20, 22))
	end
	box(m, 0.1, 0.05, 0.004, 0, 0.1, -0.477, rgb(204, 212, 230), FOIL, { rf = 0.45 })
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- Silverware --------------------------------------------------------------------------------------

-- A fork, a spoon or a knife lying along Z on a felt at height y, its business end to the front.
local function fork(m: Model, x: number, y: number)
	box(m, 0.036, 0.02, 0.34, x, y, 0.15, SILVER, METAL, { rf = 0.25 })
	box(m, 0.075, 0.018, 0.1, x, y, -0.07, SILVER, METAL, { rf = 0.25 })
	for _, s in { -1, 0, 1 } do
		box(m, 0.014, 0.016, 0.14, x + s * 0.028, y, -0.19, SILVER, METAL, { rf = 0.25 })
	end
end

local function spoon(m: Model, x: number, y: number, bowl: number)
	box(m, 0.036, 0.02, 0.4, x, y, 0.12, SILVER, METAL, { rf = 0.25 })
	ycyl(m, 0.022, bowl, x, y, -0.13, SILVER, METAL, 0.3)
	ycyl(m, 0.022, bowl * 0.8, x, y, -0.13 - bowl * 0.28, SILVER, METAL, 0.3)
end

-- A silverware case, open: walnut with brass corners and a clasp, lined in burgundy felt; forks
-- and spoons laid out in the tray with a ladle between them, three knives strapped inside the
-- lid.
builds.Silverware = function()
	local m = Instance.new("Model")
	local walnut = rgb(92, 58, 40)
	local felt = rgb(112, 30, 40)
	local brass = rgb(196, 160, 88)
	local handle = box(m, 1.6, 0.3, 0.9, 0, 0.15, 0, walnut, WOOD)
	box(m, 1.5, 0.012, 0.8, 0, 0.304, 0, felt)
	box(m, 0.02, 0.02, 0.76, -0.14, 0.31, 0, rgb(86, 22, 30))
	box(m, 0.02, 0.02, 0.76, 0.14, 0.31, 0, rgb(86, 22, 30))
	local y = 0.322
	for i = 0, 2 do
		fork(m, -0.6 + i * 0.16, y)
		spoon(m, 0.28 + i * 0.16, y, 0.13)
	end
	spoon(m, 0, y, 0.19)
	-- (brass: the clasp, its catch, the tray's front corners)
	box(m, 0.16, 0.11, 0.03, 0, 0.21, -0.462, brass, METAL, { rf = 0.2 })
	box(m, 0.05, 0.05, 0.04, 0, 0.2, -0.47, rgb(150, 118, 60), METAL)
	for _, s in { -1, 1 } do
		box(m, 0.1, 0.304, 0.1, s * 0.755, 0.152, -0.405, brass, METAL, { rf = 0.2 })
	end
	-- (the lid, thrown back past upright)
	local lid = CFrame.new(0, 0.735, 0.616) * CFrame.Angles(math.rad(15), 0, 0)
	local function on(
		dx: number,
		dy: number,
		dz: number,
		sx: number,
		sy: number,
		sz: number,
		c: Color3,
		mat: Enum.Material?,
		rf: number?
	)
		local p = lid * V(dx, dy, dz)
		box(m, sx, sy, sz, p.X, p.Y, p.Z, c, mat, { r = V(15, 0, 0), rf = rf })
	end
	on(0, 0, 0, 1.6, 0.9, 0.1, rgb(100, 64, 44), WOOD)
	on(0, 0, -0.052, 1.5, 0.8, 0.01, felt)
	for _, s in { -1, 1 } do
		on(s * 0.755, 0.405, 0, 0.1, 0.1, 0.104, brass, METAL, 0.2)
	end
	for i = -1, 1 do
		on(i * 0.2, -0.17, -0.066, 0.05, 0.3, 0.026, rgb(60, 40, 30), WOOD)
		on(i * 0.2, 0.15, -0.062, 0.052, 0.36, 0.012, SILVER, METAL, 0.3)
	end
	on(0, -0.02, -0.07, 0.72, 0.05, 0.02, rgb(86, 22, 30))
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- The dress ---------------------------------------------------------------------------------------
-- An evening dress folded in a shop's box, the lid under it: tissue paper, deep red satin, the
-- strapless bodice to the front with a sequinned neckline, a sash tied in a bow at the waist
-- with a gold brooch on the knot, the skirt fanning out in pleats behind it, its hem folded
-- back. About 45 parts.
builds.Dress = function()
	local m = Instance.new("Model")
	local carton = rgb(236, 230, 218)
	local tissue = rgb(250, 248, 244)
	local satin = rgb(134, 24, 46)
	local deep = rgb(104, 18, 36)
	local fold = rgb(118, 20, 40)
	local dark = rgb(60, 12, 24)
	local handle = box(m, 1.2, 0.04, 1.5, 0, 0.02, 0, rgb(26, 26, 30), CARDBOARD)
	box(m, 1.16, 0.03, 1.46, 0, 0.055, 0, carton, CARDBOARD)
	for _, s in { -1, 1 } do
		box(m, 0.025, 0.08, 1.46, s * 0.5675, 0.08, 0, carton, CARDBOARD)
		box(m, 1.11, 0.08, 0.025, 0, 0.08, s * 0.7175, carton, CARDBOARD)
	end
	-- (the tissue: two sheets under the dress, and one turned up against each long side)
	box(m, 1.08, 0.008, 1.38, 0, 0.074, 0, tissue, SMOOTH, { r = V(0, 2, 0) })
	box(m, 1.02, 0.008, 1.3, 0, 0.08, 0, rgb(240, 236, 230), SMOOTH, { r = V(0, -3, 0) })
	for _, s in { -1, 1 } do
		box(m, 0.16, 0.008, 0.9, s * 0.476, 0.106, 0.06 * s, tissue, SMOOTH, { r = V(0, 0, s * 24) })
	end
	-- The skirt: seven pleats fanning out from the waist, each a little turned so they catch the
	-- light one after another, light and dark by turns.
	for i = -3, 3 do
		local a = math.rad(i * 7.5)
		local c = if i % 2 == 0 then satin else fold
		local y = 0.104 + (3 - math.abs(i)) * 0.005 + i * 0.0007
		box(
			m,
			0.17,
			0.03,
			0.8,
			math.sin(a) * 0.42,
			y,
			-0.2 + math.cos(a) * 0.42,
			c,
			SMOOTH,
			{ r = V(0, i * 7.5, if i % 2 == 0 then 3 else -3), rf = 0.14 }
		)
	end
	-- (its hem, too long for the box, folded back over it: the roll of the fold, the turned-back
	-- length and its scalloped edge)
	box(m, 0.8, 0.05, 0.05, 0, 0.125, 0.645, deep, SMOOTH, { sh = "Cyl", rf = 0.14 })
	box(m, 0.8, 0.02, 0.2, 0, 0.142, 0.545, deep, SMOOTH, { rf = 0.14 })
	for i = 0, 3 do
		ycyl(m, 0.018, 0.2, -0.3 + i * 0.2, 0.1415, 0.445, deep, SMOOTH, 0.14)
	end
	-- (the waist: a dark sash tied in a bow, a gold brooch on its knot, the two ends lying on
	-- the skirt)
	box(m, 0.5, 0.05, 0.075, 0, 0.125, -0.21, dark, SMOOTH, { rf = 0.1 })
	for _, s in { -1, 1 } do
		egg(m, 0.17, 0.05, 0.1, s * 0.095, 0.15, -0.21, satin, SMOOTH, 0.14)
		box(m, 0.05, 0.012, 0.2, s * 0.035, 0.151, -0.105, satin, SMOOTH, { r = V(0, s * 14, 0), rf = 0.14 })
	end
	ball(m, 0.055, 0, 0.158, -0.21, GOLD, METAL, 0.3)
	-- (the bodice, wider to the bust: its panel, a gusset down each side, the two shallow curves
	-- of a strapless neckline, small gold sequins sewn along them)
	box(m, 0.44, 0.05, 0.3, 0, 0.112, -0.39, satin, SMOOTH, { rf = 0.14 })
	for _, s in { -1, 1 } do
		box(m, 0.1, 0.046, 0.3, s * 0.235, 0.11, -0.39, deep, SMOOTH, { r = V(0, -s * 9, 0), rf = 0.14 })
		ycyl(m, 0.054, 0.3, s * 0.11, 0.114, -0.52, satin, SMOOTH, 0.14)
		for _, deg in { -25, 5, 35, 62 } do
			local f = math.rad(deg)
			ycyl(
				m,
				0.008,
				0.026,
				s * (0.11 + 0.135 * math.sin(f)),
				0.146,
				-0.52 - 0.135 * math.cos(f),
				rgb(226, 196, 120),
				FOIL,
				0.4
			)
		end
	end
	m.WorldPivot = CFrame.identity
	return m, handle
end

return { builds = builds }
