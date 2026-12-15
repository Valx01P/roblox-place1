-- ModuleScript → Server.Nights.Career.LootLooks.Goods
-- The looks of the kinds Career/LootPlaces adds (2026-12-15, the owner: "try to make loot
-- realistic"): what the gas station sells off its shelves (a phone charger in its box, a socket
-- set, jumper cables, a pack of sports drinks), where money is kept (a cash box, a bank's deposit
-- bag, an envelope of notes), the boutique's knitwear, the jeweller's tray of rings, and the
-- station's kit (a radio, handcuffs, body armor, a riot helmet, a riot shield).
--
-- All built here from parts: a new generated mesh would have to go into
-- assets/CreatorStore.rbxm, which only Studio writes. Each is put together to be told at a glance
-- by torch: its own outline, and the details a hand would find on the real thing. No maker's
-- name, mark or lettering on any of them.

local Kit = require(script.Parent.Kit)

local box, ycyl, zcyl, ball, rod, egg = Kit.box, Kit.ycyl, Kit.zcyl, Kit.ball, Kit.rod, Kit.egg
local V = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local GLASS = Enum.Material.Glass
local CARDBOARD = Enum.Material.Cardboard

local CHROME = rgb(206, 208, 214)
local STEEL = rgb(150, 154, 160)
local BLACK = rgb(26, 27, 31)
local GOLD = rgb(214, 182, 100)

local builds: { [string]: () -> (Model, BasePart) } = {}

-- A box placed by a whole CFrame (a lid swung open, a jaw, a strap).
local function put(
	m: Model,
	cf: CFrame,
	sx: number,
	sy: number,
	sz: number,
	c: Color3,
	mat: Enum.Material?,
	o: Kit.O?
): Part
	local q = box(m, sx, sy, sz, 0, 0, 0, c, mat, o)
	q.CFrame = cf
	return q
end

-- A ring of round rods about (x, y, z): radius r, d thick, n rods. `flat`: lying (in the XZ
-- plane), else standing with its face to the front. a0..a1 (degrees): an arc of it.
local function ring(
	m: Model,
	x: number,
	y: number,
	z: number,
	r: number,
	d: number,
	n: number,
	c: Color3,
	mat: Enum.Material?,
	rf: number?,
	flat: boolean?,
	a0: number?,
	a1: number?
)
	local from, to = rad(a0 or 0), rad(a1 or 360)
	local step = (to - from) / n
	local function pt(a: number): Vector3
		local u, v = math.cos(a) * r, math.sin(a) * r
		return if flat then V(x + u, y, z + v) else V(x + u, y + v, z)
	end
	for i = 0, n - 1 do
		-- (each rod a little long, so the joints close)
		rod(m, pt(from + step * (i - 0.08)), pt(from + step * (i + 1.08)), d, c, mat, rf)
	end
end

-- Phone charger -----------------------------------------------------------------------------------
-- A charger in its shop box, standing: a white box with a coloured band, the plug and its coiled
-- cable shown on a dark panel on the front, a hang tab on top.
builds.PhoneCharger = function()
	local m = Instance.new("Model")
	local white = rgb(204, 206, 202)
	local band = rgb(34, 128, 138)
	local cable = rgb(214, 214, 208)
	local handle = box(m, 0.46, 0.62, 0.14, 0, 0.31, 0, white, SMOOTH, { rf = 0.04 })
	box(m, 0.47, 0.13, 0.15, 0, 0.085, 0, band)
	box(m, 0.47, 0.035, 0.15, 0, 0.585, 0, band)
	box(m, 0.36, 0.37, 0.03, 0, 0.36, -0.068, rgb(36, 40, 48), SMOOTH, { rf = 0.12 })
	-- (the plug: its body, two pins, the socket on its side)
	box(m, 0.13, 0.16, 0.035, -0.085, 0.34, -0.092, cable)
	for _, x in { -0.115, -0.055 } do
		box(m, 0.022, 0.055, 0.014, x, 0.445, -0.094, CHROME, METAL, { rf = 0.2 })
	end
	box(m, 0.05, 0.02, 0.037, -0.085, 0.3, -0.093, rgb(200, 200, 204))
	-- (the cable: two turns of a coil, the lead down to the plug end)
	ring(m, 0.075, 0.385, -0.094, 0.085, 0.024, 12, cable)
	ring(m, 0.075, 0.385, -0.1, 0.055, 0.022, 10, rgb(190, 190, 186))
	rod(m, V(0.075, 0.3, -0.096), V(0.075, 0.25, -0.096), 0.024, cable)
	box(m, 0.05, 0.045, 0.03, 0.075, 0.24, -0.094, cable)
	box(m, 0.034, 0.04, 0.016, 0.075, 0.205, -0.094, CHROME, METAL, { rf = 0.25 })
	-- (the hang tab and its slot; a price dot on the band)
	box(m, 0.2, 0.1, 0.014, 0, 0.665, 0.055, rgb(196, 198, 194))
	box(m, 0.09, 0.024, 0.02, 0, 0.675, 0.055, rgb(40, 42, 48))
	zcyl(m, 0.012, 0.07, 0.16, 0.085, -0.076, rgb(240, 196, 60))
	return m, handle
end

-- Socket set --------------------------------------------------------------------------------------
-- A mechanic's socket set in its moulded case, open: two rows of chrome sockets and a ratchet in
-- the tray, a rail of bits in the lid, two latches and a grip on the front.
builds.ToolSet = function()
	local m = Instance.new("Model")
	local shell = rgb(34, 58, 102)
	local tray = rgb(24, 25, 29)
	local handle = box(m, 1.1, 0.13, 0.66, 0, 0.065, 0, shell)
	box(m, 1.0, 0.035, 0.56, 0, 0.14, 0, tray)
	local top = 0.1575
	-- (the lid, swung up and a little back on its hinge)
	local hinge = CFrame.new(0, 0.13, 0.33) * CFrame.Angles(rad(102), 0, 0)
	put(m, hinge * CFrame.new(0, 0.05, -0.33), 1.1, 0.1, 0.66, shell)
	put(m, hinge * CFrame.new(0, -0.008, -0.33), 1.0, 0.035, 0.56, tray)
	for _, x in { -0.42, 0.42 } do
		box(m, 0.12, 0.05, 0.05, x, 0.13, 0.33, rgb(22, 38, 70))
	end
	-- (a row of sockets, big to small; a row of deep ones behind)
	local x = -0.44
	for i = 0, 7 do
		local d = 0.115 - i * 0.008
		ycyl(m, 0.1, d, x + d / 2, top + 0.05, -0.17, CHROME, METAL, 0.22)
		ycyl(m, 0.012, d * 0.62, x + d / 2, top + 0.1, -0.17, BLACK)
		x += d + 0.022
	end
	x = -0.44
	for i = 0, 5 do
		local d = 0.1 - i * 0.008
		ycyl(m, 0.17, d, x + d / 2, top + 0.085, -0.02, CHROME, METAL, 0.22)
		ycyl(m, 0.012, d * 0.6, x + d / 2, top + 0.17, -0.02, BLACK)
		x += d + 0.024
	end
	-- (the ratchet: a rubber grip, the shaft, the round head with its square drive; an extension)
	rod(m, V(-0.44, top + 0.035, 0.17), V(-0.1, top + 0.035, 0.17), 0.066, rgb(196, 48, 40))
	rod(m, V(-0.12, top + 0.035, 0.17), V(0.22, top + 0.035, 0.17), 0.04, CHROME, METAL, 0.22)
	ycyl(m, 0.06, 0.15, 0.28, top + 0.035, 0.17, CHROME, METAL, 0.22)
	box(m, 0.045, 0.04, 0.045, 0.28, top + 0.085, 0.17, STEEL, METAL)
	box(m, 0.03, 0.022, 0.06, 0.2, top + 0.066, 0.17, BLACK)
	rod(m, V(0.14, top + 0.025, -0.02), V(0.46, top + 0.025, -0.02), 0.04, CHROME, METAL, 0.22)
	ycyl(m, 0.05, 0.06, 0.44, top + 0.03, -0.02, STEEL, METAL)
	-- (in the lid: a red rail of bits)
	put(m, hinge * CFrame.new(0, -0.036, -0.4), 0.84, 0.03, 0.07, rgb(190, 44, 38))
	for i = 0, 8 do
		put(
			m,
			hinge * CFrame.new(-0.36 + i * 0.09, -0.085, -0.4) * CFrame.Angles(0, 0, rad(90)),
			0.08,
			0.036,
			0.036,
			CHROME,
			METAL,
			{ sh = "Cyl", rf = 0.2 }
		)
	end
	-- (the latches and the grip)
	for _, lx in { -0.32, 0.32 } do
		box(m, 0.11, 0.07, 0.03, lx, 0.095, -0.343, rgb(232, 180, 40))
		box(m, 0.07, 0.02, 0.034, lx, 0.115, -0.345, BLACK)
	end
	box(m, 0.3, 0.05, 0.05, 0, 0.06, -0.35, rgb(22, 38, 70))
	return m, handle
end

-- Jumper cables -----------------------------------------------------------------------------------
-- A coiled pair of jumper cables, red and black, in the card band they're sold in, a clamp of
-- each colour lying out in front with its copper teeth.
builds.JumperCables = function()
	local m = Instance.new("Model")
	local red = rgb(198, 38, 34)
	local black = rgb(28, 28, 32)
	local copper = rgb(196, 124, 72)
	-- (the card band round the coil: what you grab it by)
	local handle = box(m, 0.26, 0.24, 0.84, 0, 0.12, 0.04, rgb(232, 200, 64), CARDBOARD)
	box(m, 0.264, 0.08, 0.844, 0, 0.12, 0.04, rgb(34, 36, 42))
	for turn = 0, 1 do
		ring(m, 0, 0.065 + turn * 0.085, 0.04, 0.36, 0.08, 12, red, SMOOTH, 0.04, true)
		ring(m, 0, 0.065 + turn * 0.085, 0.04, 0.275, 0.08, 10, black, SMOOTH, 0.04, true)
	end
	-- A clamp at `cf` (its jaws to -Z): two handles, two jaws with teeth, the pivot.
	local function clamp(cf: CFrame, c: Color3)
		for _, s in { -1, 1 } do
			local arm = cf * CFrame.Angles(0, rad(s * 9), 0)
			put(m, arm * CFrame.new(s * 0.035, 0.035, 0.15), 0.05, 0.05, 0.26, c)
			put(m, arm * CFrame.new(s * 0.03, 0.035, -0.12), 0.045, 0.06, 0.22, c)
			put(m, arm * CFrame.new(s * 0.012, 0.035, -0.2), 0.016, 0.062, 0.08, copper, METAL, { rf = 0.2 })
		end
		local at = cf.Position
		ycyl(m, 0.075, 0.06, at.X, at.Y + 0.035, at.Z, STEEL, METAL)
	end
	local redAt = CFrame.new(-0.2, 0, -0.5) * CFrame.Angles(0, rad(18), 0)
	local blackAt = CFrame.new(0.2, 0, -0.48) * CFrame.Angles(0, rad(-16), 0)
	clamp(redAt, red)
	clamp(blackAt, black)
	rod(m, (redAt * CFrame.new(0, 0.04, 0.26)).Position, V(-0.26, 0.07, -0.2), 0.07, red, SMOOTH, 0.04)
	rod(m, (blackAt * CFrame.new(0, 0.04, 0.26)).Position, V(0.2, 0.07, -0.14), 0.07, black, SMOOTH, 0.04)
	return m, handle
end

-- Sports drinks -----------------------------------------------------------------------------------
-- A tray of six sports drinks: squat bottles of bright drink (three flavours), each with its
-- wrap and a wide cap, in a low card tray.
builds.SportsDrinks = function()
	local m = Instance.new("Model")
	local card = rgb(176, 142, 96)
	local handle = box(m, 0.78, 0.05, 0.52, 0, 0.025, 0, card, CARDBOARD)
	for _, z in { -0.26, 0.26 } do
		box(m, 0.8, 0.13, 0.022, 0, 0.065, z, card, CARDBOARD)
	end
	for _, x in { -0.39, 0.39 } do
		box(m, 0.022, 0.13, 0.5, x, 0.065, 0, card, CARDBOARD)
	end
	local drinks = { rgb(36, 134, 232), rgb(248, 138, 36), rgb(146, 212, 56) }
	local caps = { rgb(20, 60, 140), rgb(190, 70, 20), rgb(52, 120, 40) }
	for col = 0, 2 do
		for row = 0, 1 do
			local i = (col + row) % 3 + 1
			local x, z = (col - 1) * 0.25, (row - 0.5) * 0.24
			ycyl(m, 0.32, 0.2, x, 0.21, z, drinks[i], SMOOTH, 0.06)
			ycyl(m, 0.13, 0.208, x, 0.22, z, rgb(206, 206, 200))
			ycyl(m, 0.035, 0.212, x, 0.22, z, drinks[i])
			egg(m, 0.2, 0.16, 0.2, x, 0.37, z, drinks[i], SMOOTH, 0.06)
			ycyl(m, 0.05, 0.1, x, 0.455, z, drinks[i])
			ycyl(m, 0.055, 0.125, x, 0.5, z, caps[i])
		end
	end
	return m, handle
end

-- Cash box ----------------------------------------------------------------------------------------
-- A steel cash box, its lid stood open: a coin tray of five wells in the front, banded notes
-- behind, the key in its lock, a folding handle on the lid.
builds.CashBox = function()
	local m = Instance.new("Model")
	local enamel = rgb(150, 32, 34)
	local inside = rgb(58, 16, 18)
	local note = rgb(108, 150, 104)
	local handle = box(m, 0.9, 0.24, 0.62, 0, 0.12, 0, enamel, SMOOTH, { rf = 0.1 })
	box(m, 0.82, 0.03, 0.54, 0, 0.24, 0, inside)
	-- (the coin tray, its dividers, a short stack in each well)
	box(m, 0.8, 0.05, 0.24, 0, 0.275, -0.14, rgb(150, 152, 158))
	for i = 0, 5 do
		box(m, 0.014, 0.085, 0.24, -0.4 + i * 0.16, 0.29, -0.14, rgb(118, 120, 126))
	end
	for _, z in { -0.26, -0.02 } do
		box(m, 0.8, 0.085, 0.014, 0, 0.29, z, rgb(118, 120, 126))
	end
	local metals = { rgb(214, 176, 82), rgb(200, 202, 208), rgb(178, 106, 64), rgb(214, 176, 82), rgb(200, 202, 208) }
	for i = 0, 4 do
		local x = -0.32 + i * 0.16
		ycyl(m, 0.03 + (i % 3) * 0.012, 0.1, x, 0.315 + (i % 3) * 0.006, -0.17, metals[i + 1], METAL, 0.2)
		ycyl(m, 0.022, 0.085, x + 0.01, 0.311, -0.07, metals[(i + 2) % 5 + 1], METAL, 0.2)
	end
	-- (two banded stacks of notes behind)
	for _, x in { -0.2, 0.2 } do
		box(m, 0.36, 0.08, 0.2, x, 0.295, 0.14, note)
		box(m, 0.32, 0.008, 0.16, x, 0.339, 0.14, rgb(128, 170, 122))
		box(m, 0.09, 0.115, 0.22, x, 0.2975, 0.14, rgb(238, 232, 214))
		ycyl(m, 0.008, 0.09, x + 0.11, 0.35, 0.14, rgb(160, 196, 150))
	end
	-- (the lid, open; its liner; the folding handle on its top)
	local hinge = CFrame.new(0, 0.24, 0.31) * CFrame.Angles(rad(100), 0, 0)
	put(m, hinge * CFrame.new(0, 0.035, -0.31), 0.9, 0.07, 0.62, enamel, SMOOTH, { rf = 0.1 })
	put(m, hinge * CFrame.new(0, -0.008, -0.31), 0.82, 0.03, 0.54, inside)
	for _, x in { -0.13, 0.13 } do
		put(m, hinge * CFrame.new(x, 0.09, -0.31), 0.035, 0.05, 0.035, CHROME, METAL)
	end
	put(m, hinge * CFrame.new(0, 0.125, -0.31), 0.32, 0.03, 0.04, CHROME, METAL, { rf = 0.15 })
	for _, x in { -0.36, 0.36 } do
		box(m, 0.1, 0.045, 0.045, x, 0.24, 0.31, CHROME, METAL)
	end
	-- (the lock: a plate, the key left in it)
	box(m, 0.12, 0.11, 0.024, 0, 0.15, -0.312, CHROME, METAL, { rf = 0.15 })
	rod(m, V(0, 0.15, -0.32), V(0, 0.15, -0.39), 0.026, GOLD, METAL, 0.2)
	box(m, 0.016, 0.085, 0.07, 0, 0.15, -0.425, GOLD, METAL, { rf = 0.2 })
	return m, handle
end

-- Deposit bag -------------------------------------------------------------------------------------
-- A bank's night-deposit bag lying full: a zipped vinyl pouch with piped edges, a brass zip along
-- one side with its lock and a red seal, a slip window on top, notes showing at the open end.
builds.DepositBag = function()
	local m = Instance.new("Model")
	local vinyl = rgb(34, 58, 108)
	local piping = rgb(20, 34, 68)
	local note = rgb(108, 150, 104)
	-- (a full pouch: a flat middle with round edges and corners)
	local handle = box(m, 0.72, 0.18, 0.4, 0, 0.09, 0, vinyl, SMOOTH, { rf = 0.06 })
	for _, z in { -0.2, 0.2 } do
		rod(m, V(-0.36, 0.09, z), V(0.36, 0.09, z), 0.18, vinyl, SMOOTH, 0.06)
		rod(m, V(-0.36, 0.09, z * 1.42), V(0.36, 0.09, z * 1.42), 0.035, piping)
	end
	for _, x in { -0.36, 0.36 } do
		rod(m, V(x, 0.09, -0.2), V(x, 0.09, 0.2), 0.18, vinyl, SMOOTH, 0.06)
		rod(m, V(x * 1.235, 0.09, -0.2), V(x * 1.235, 0.09, 0.2), 0.035, piping)
		for _, z in { -0.2, 0.2 } do
			ball(m, 0.18, x, 0.09, z, vinyl, SMOOTH, 0.06)
		end
	end
	-- (the zip along the front of the top: its tape, the teeth, the pull, the lock, a red seal)
	box(m, 0.74, 0.014, 0.08, 0, 0.186, -0.12, piping)
	for i = 0, 13 do
		box(m, 0.028, 0.016, 0.04, -0.27 + i * 0.044, 0.199, -0.12, GOLD, METAL, { rf = 0.2 })
	end
	box(m, 0.05, 0.02, 0.12, 0.33, 0.205, -0.15, CHROME, METAL, { r = V(0, 20, 0), rf = 0.2 })
	box(m, 0.1, 0.06, 0.1, -0.36, 0.2, -0.12, GOLD, METAL, { rf = 0.2 })
	ycyl(m, 0.01, 0.035, -0.36, 0.234, -0.12, BLACK)
	box(m, 0.045, 0.022, 0.12, -0.27, 0.21, -0.16, rgb(204, 44, 40), SMOOTH, { r = V(0, -24, 0) })
	-- (the slip window on top: a clear pocket, a white slip with two ruled lines)
	box(m, 0.42, 0.01, 0.2, 0.04, 0.184, 0.07, rgb(176, 196, 214), SMOOTH, { rf = 0.2 })
	box(m, 0.36, 0.01, 0.15, 0.04, 0.192, 0.07, rgb(244, 242, 232))
	for _, z in { 0.04, 0.1 } do
		box(m, 0.26, 0.006, 0.014, 0.02, 0.199, z, rgb(60, 62, 70))
	end
	-- (notes at the open end of the zip)
	for i = 0, 2 do
		box(m, 0.2, 0.008, 0.13, 0.4 + i * 0.012, 0.2 + i * 0.012, -0.11, note, SMOOTH, { r = V(0, 24 - i * 16, -14) })
	end
	return m, handle
end

-- Cash envelope -----------------------------------------------------------------------------------
-- A fat manila envelope with its flap up and a fan of notes pushed half out of it; a string-tie
-- button on the flap and on the body.
builds.CashEnvelope = function()
	local m = Instance.new("Model")
	local manila = rgb(208, 178, 122)
	local dark = rgb(178, 146, 94)
	local note = rgb(108, 150, 104)
	local handle = box(m, 0.72, 0.04, 0.42, 0, 0.02, 0.06, manila, CARDBOARD)
	box(m, 0.62, 0.03, 0.32, 0, 0.05, 0.07, manila, CARDBOARD)
	box(m, 0.72, 0.012, 0.03, 0, 0.046, 0.255, dark, CARDBOARD)
	-- (the flap, up off the open edge)
	local hinge = CFrame.new(0, 0.04, -0.15) * CFrame.Angles(rad(38), 0, 0)
	put(m, hinge * CFrame.new(0, 0, -0.07), 0.72, 0.014, 0.14, manila, CARDBOARD)
	put(m, hinge * CFrame.new(0, 0, -0.165), 0.5, 0.014, 0.06, manila, CARDBOARD)
	put(
		m,
		hinge * CFrame.new(0, 0.012, -0.12) * CFrame.Angles(0, 0, rad(90)),
		0.012,
		0.06,
		0.06,
		rgb(150, 60, 44),
		SMOOTH,
		{
			sh = "Cyl",
		}
	)
	ycyl(m, 0.012, 0.06, 0, 0.071, 0.02, rgb(150, 60, 44))
	rod(m, V(0, 0.076, 0.02), V(0.05, 0.08, -0.1), 0.012, rgb(120, 44, 34))
	-- (the notes: four, fanned, each with its pale oval and edge bands)
	for i = 0, 3 do
		local cf = CFrame.new(-0.04 + i * 0.03, 0.046 + i * 0.009, -0.2) * CFrame.Angles(0, rad(16 - i * 11), 0)
		put(m, cf, 0.5, 0.007, 0.25, note)
		put(m, cf * CFrame.new(0, 0.0045, -0.03), 0.44, 0.003, 0.15, rgb(132, 172, 126))
		put(
			m,
			cf * CFrame.new(0, 0.007, -0.03) * CFrame.Angles(0, 0, rad(90)),
			0.004,
			0.1,
			0.1,
			rgb(176, 204, 166),
			SMOOTH,
			{
				sh = "Cyl",
			}
		)
	end
	-- (two ruled lines where a name goes)
	for _, z in { 0.1, 0.16 } do
		box(m, 0.26, 0.004, 0.014, 0.14, 0.067, z, rgb(90, 74, 52))
	end
	return m, handle
end

-- Knit sweater ------------------------------------------------------------------------------------
-- A folded cable-knit sweater as a shop lays it out: the body folded in three, the sleeves
-- crossed over the front, the ribbed crew neck on top with its label, a swing tag on a string.
builds.Sweater = function()
	local m = Instance.new("Model")
	local wool = rgb(150, 52, 58)
	local rib = rgb(124, 40, 46)
	local cable = rgb(172, 70, 74)
	local handle = box(m, 0.96, 0.1, 0.74, 0, 0.05, 0, wool)
	box(m, 0.92, 0.09, 0.7, 0, 0.14, 0.01, wool)
	box(m, 0.88, 0.07, 0.62, 0, 0.215, 0.03, wool)
	-- (rounded fold edges at the sides; the ribbed hem along the front)
	for _, x in { -0.47, 0.47 } do
		rod(m, V(x, 0.12, -0.33), V(x, 0.12, 0.35), 0.2, wool)
	end
	box(m, 0.9, 0.2, 0.035, 0, 0.125, -0.37, rib)
	for i = 0, 10 do
		box(m, 0.02, 0.2, 0.014, -0.4 + i * 0.08, 0.125, -0.392, wool)
	end
	-- (cables down the chest: three raised ropes, each a row of beads)
	for _, x in { -0.2, 0, 0.2 } do
		for i = 0, 6 do
			ball(m, 0.075, x, 0.25, -0.24 + i * 0.07, cable)
		end
		box(m, 0.03, 0.02, 0.5, x - 0.06, 0.252, -0.03, rib)
		box(m, 0.03, 0.02, 0.5, x + 0.06, 0.252, -0.03, rib)
	end
	-- (the sleeves folded across, their cuffs)
	for _, s in { -1, 1 } do
		local cf = CFrame.new(s * 0.3, 0.27, -0.06) * CFrame.Angles(0, rad(s * 24), 0)
		put(m, cf, 0.2, 0.05, 0.56, wool)
		put(m, cf * CFrame.new(0, 0, -0.3), 0.2, 0.06, 0.08, rib)
	end
	-- (the neck: a ribbed ring, the label inside it)
	ring(m, 0, 0.27, 0.24, 0.15, 0.07, 10, rib, SMOOTH, nil, true)
	ycyl(m, 0.02, 0.26, 0, 0.262, 0.24, rgb(92, 28, 34))
	box(m, 0.1, 0.012, 0.05, 0, 0.28, 0.33, rgb(238, 232, 218))
	-- (the swing tag)
	rod(m, V(0.14, 0.29, 0.22), V(0.36, 0.26, 0.12), 0.012, rgb(236, 230, 214))
	box(m, 0.13, 0.012, 0.2, 0.4, 0.258, 0.06, rgb(240, 236, 224), SMOOTH, { r = V(0, 24, 0) })
	return m, handle
end

-- Tray of rings -----------------------------------------------------------------------------------
-- A jeweller's ring tray: a velvet-lined tray with a gilt edge, three padded rolls, a dozen
-- rings stood in them, gold and white gold, each with its stone.
builds.RingTray = function()
	local m = Instance.new("Model")
	local velvet = rgb(30, 28, 54)
	local roll = rgb(44, 40, 78)
	local handle = box(m, 0.92, 0.07, 0.62, 0, 0.035, 0, rgb(60, 44, 30))
	box(m, 0.84, 0.03, 0.54, 0, 0.075, 0, velvet)
	for _, z in { -0.295, 0.295 } do
		box(m, 0.94, 0.05, 0.03, 0, 0.09, z, GOLD, METAL, { rf = 0.15 })
	end
	for _, x in { -0.455, 0.455 } do
		box(m, 0.03, 0.05, 0.56, x, 0.09, 0, GOLD, METAL, { rf = 0.15 })
	end
	local stones = {
		rgb(236, 244, 250),
		rgb(196, 36, 60),
		rgb(44, 96, 206),
		rgb(40, 160, 104),
		rgb(236, 244, 250),
		rgb(150, 90, 200),
	}
	local n = 0
	for row = 0, 2 do
		local z = -0.17 + row * 0.17
		rod(m, V(-0.4, 0.13, z), V(0.4, 0.13, z), 0.13, roll)
		for col = 0, 3 do
			n += 1
			local x = -0.3 + col * 0.2 + (row % 2) * 0.03
			local band = if (col + row) % 2 == 0 then GOLD else rgb(214, 216, 224)
			-- (a band standing in the roll's slot, its hole, the claw and the stone)
			zcyl(m, 0.028, 0.13, x, 0.23, z, band, METAL, 0.25)
			zcyl(m, 0.032, 0.085, x, 0.23, z, velvet)
			ycyl(m, 0.03, 0.05, x, 0.3, z, band, METAL, 0.25)
			local gem = ball(m, 0.07, x, 0.335, z, stones[(n - 1) % #stones + 1], GLASS, 0.25)
			gem.Transparency = 0.1
		end
	end
	return m, handle
end

-- Police radio ------------------------------------------------------------------------------------
-- A handheld police radio stood on its base: a stubby aerial and two knobs on top, an orange
-- alarm button, a small screen over a keypad, the speaker's slots, a side talk key, a belt clip.
builds.PoliceRadio = function()
	local m = Instance.new("Model")
	local body = rgb(30, 31, 36)
	local trim = rgb(52, 54, 62)
	local handle = box(m, 0.3, 0.6, 0.16, 0, 0.3, 0, body)
	box(m, 0.33, 0.05, 0.19, 0, 0.6, 0, trim)
	box(m, 0.33, 0.04, 0.19, 0, 0.02, 0, trim)
	-- (the aerial on its collar; the volume and channel knobs; the alarm button)
	ycyl(m, 0.07, 0.085, -0.09, 0.66, 0.02, trim)
	ycyl(m, 0.5, 0.05, -0.09, 0.94, 0.02, body)
	ball(m, 0.06, -0.09, 1.19, 0.02, body)
	ycyl(m, 0.08, 0.075, 0.03, 0.665, 0.02, rgb(70, 72, 80), METAL)
	ycyl(m, 0.02, 0.08, 0.03, 0.715, 0.02, rgb(110, 112, 120), METAL)
	ycyl(m, 0.06, 0.06, 0.11, 0.655, 0.02, rgb(70, 72, 80), METAL)
	ycyl(m, 0.03, 0.045, 0.11, 0.64, -0.05, rgb(236, 120, 30))
	-- (the screen, pale green, and the keypad under it)
	box(m, 0.2, 0.1, 0.02, 0, 0.5, -0.082, rgb(16, 18, 20))
	box(m, 0.17, 0.07, 0.02, 0, 0.5, -0.09, rgb(150, 190, 150), SMOOTH, { rf = 0.1 })
	for r = 0, 1 do
		for c = 0, 2 do
			box(m, 0.05, 0.035, 0.02, -0.07 + c * 0.07, 0.4 - r * 0.05, -0.084, rgb(84, 86, 96))
		end
	end
	-- (the speaker: five slots in a raised panel)
	box(m, 0.22, 0.22, 0.02, 0, 0.17, -0.082, trim)
	for i = 0, 4 do
		box(m, 0.17, 0.016, 0.02, 0, 0.09 + i * 0.04, -0.09, rgb(12, 12, 14))
	end
	-- (the talk key and a side button; the belt clip; a blue band)
	box(m, 0.025, 0.16, 0.08, -0.158, 0.42, 0, rgb(70, 72, 80))
	box(m, 0.025, 0.05, 0.06, -0.158, 0.27, 0, rgb(70, 72, 80))
	box(m, 0.14, 0.34, 0.025, 0, 0.36, 0.09, trim)
	box(m, 0.14, 0.05, 0.05, 0, 0.53, 0.1, trim)
	box(m, 0.325, 0.025, 0.185, 0, 0.555, 0, rgb(40, 90, 190))
	return m, handle
end

-- Handcuffs ---------------------------------------------------------------------------------------
-- A pair of steel handcuffs lying open on their chain: each cuff a double bow and a single
-- strand out of a lock case with its keyhole, three links between them.
builds.Handcuffs = function()
	local m = Instance.new("Model")
	local steel = rgb(198, 200, 208)
	local dull = rgb(160, 162, 170)
	local handle = box(m, 0.12, 0.07, 0.15, -0.115, 0.035, 0, steel, METAL, { rf = 0.2 })
	box(m, 0.12, 0.07, 0.15, 0.115, 0.035, 0.03, steel, METAL, { rf = 0.2 })
	for _, s in { -1, 1 } do
		local cx, cz = s * 0.31, if s < 0 then 0 else 0.03
		-- (the bow: two rings one over the other; the single strand inside it; the pivot)
		ring(m, cx, 0.022, cz, 0.18, 0.04, 10, steel, METAL, 0.2, true)
		ring(m, cx, 0.052, cz, 0.18, 0.03, 10, steel, METAL, 0.2, true)
		ring(m, cx + s * 0.03, 0.037, cz, 0.135, 0.032, 7, dull, METAL, 0.15, true, -100, 100)
		ycyl(m, 0.08, 0.07, cx + s * 0.18, 0.04, cz, dull, METAL)
		-- (the keyhole in the lock case)
		ycyl(m, 0.012, 0.04, s * 0.115, 0.074, cz - 0.02, BLACK)
		box(m, 0.014, 0.012, 0.04, s * 0.115, 0.074, cz + 0.012, BLACK)
	end
	-- (the chain: three links, the middle one on edge)
	ring(m, -0.035, 0.03, 0.01, 0.035, 0.02, 6, steel, METAL, 0.2, true)
	ring(m, 0, 0.038, 0.015, 0.035, 0.02, 6, steel, METAL, 0.2, false)
	ring(m, 0.035, 0.03, 0.02, 0.035, 0.02, 6, steel, METAL, 0.2, true)
	return m, handle
end

-- Body armor --------------------------------------------------------------------------------------
-- A police plate carrier stood up: front and back plates joined over the shoulders and by a
-- waist band each side, three pouches across the belly, a pale blank name strip and a badge patch
-- on the chest, a radio pouch on one shoulder, a drag handle behind the neck.
builds.BodyArmor = function()
	local m = Instance.new("Model")
	local cloth = rgb(30, 34, 46)
	local strap = rgb(18, 20, 28)
	local pouch = rgb(42, 47, 62)
	-- (the front plate, cut low at the neck: its body and two shoulder tabs; the back plate, high)
	local handle = box(m, 1.0, 0.88, 0.16, 0, 0.515, -0.21, cloth)
	for _, x in { -0.35, 0.35 } do
		box(m, 0.3, 0.24, 0.16, x, 1.07, -0.21, cloth)
	end
	box(m, 1.0, 1.12, 0.16, 0, 0.635, 0.21, cloth)
	box(m, 1.04, 0.07, 0.2, 0, 0.11, -0.21, strap)
	box(m, 1.04, 0.07, 0.2, 0, 0.11, 0.21, strap)
	-- (shoulder straps over the top; a buckle on each)
	for _, x in { -0.35, 0.35 } do
		box(m, 0.24, 0.09, 0.62, x, 1.22, 0, strap)
		box(m, 0.15, 0.05, 0.11, x, 1.28, -0.1, rgb(74, 78, 90))
	end
	-- (the waist band each side, with its webbing)
	for _, x in { -0.5, 0.5 } do
		box(m, 0.07, 0.36, 0.44, x, 0.38, 0, strap)
		for i = 0, 2 do
			box(m, 0.1, 0.035, 0.4, x, 0.27 + i * 0.11, 0, pouch)
		end
	end
	-- (three pouches with flaps and studs; rows of webbing above them)
	for i = -1, 1 do
		box(m, 0.27, 0.36, 0.11, i * 0.31, 0.33, -0.33, pouch)
		box(m, 0.29, 0.13, 0.13, i * 0.31, 0.46, -0.335, strap)
		zcyl(m, 0.02, 0.05, i * 0.31, 0.42, -0.405, rgb(124, 128, 140), METAL)
	end
	for i = 0, 1 do
		box(m, 0.9, 0.04, 0.03, 0, 0.62 + i * 0.09, -0.295, strap)
	end
	-- (the blank name strip, and a badge patch on the shoulder)
	box(m, 0.5, 0.12, 0.03, 0, 0.86, -0.295, rgb(132, 138, 150))
	box(m, 0.15, 0.15, 0.03, 0.34, 1.09, -0.295, GOLD, METAL, { rf = 0.15 })
	box(m, 0.09, 0.07, 0.034, 0.34, 0.99, -0.295, GOLD, METAL, { rf = 0.15 })
	-- (the radio pouch and its aerial; the drag handle behind the neck)
	box(m, 0.17, 0.27, 0.1, -0.35, 1.02, -0.33, pouch)
	box(m, 0.18, 0.06, 0.11, -0.35, 1.13, -0.333, strap)
	ycyl(m, 0.24, 0.035, -0.4, 1.27, -0.33, BLACK)
	ring(m, 0, 1.19, 0.24, 0.12, 0.045, 6, strap, SMOOTH, nil, false, 0, 180)
	return m, handle
end

-- Riot helmet -------------------------------------------------------------------------------------
-- A riot helmet: a dark shell with a ridge over the crown, a clear visor tipped up on its side
-- pivots, a padded neck guard behind, the chin strap hanging with its cup, a badge on the brow.
builds.RiotHelmet = function()
	local m = Instance.new("Model")
	local shell = rgb(28, 34, 52)
	local trim = rgb(16, 18, 26)
	local handle = egg(m, 0.96, 0.84, 1.08, 0, 0.5, 0, shell, SMOOTH, 0.12)
	-- (the rim, the ridge, the brow band)
	ycyl(m, 0.1, 0.84, 0, 0.19, 0.02, trim)
	box(m, 0.09, 0.05, 0.9, 0, 0.9, 0.02, trim, SMOOTH, { r = V(4, 0, 0) })
	box(m, 0.86, 0.1, 0.06, 0, 0.42, -0.5, trim)
	-- (the visor, up: three clear panes round the brow, their frame, the pivots)
	local visor = CFrame.new(0, 0.5, 0) * CFrame.Angles(rad(27), 0, 0)
	for i = -1, 1 do
		local cf = visor * CFrame.Angles(0, rad(-i * 38), 0) * CFrame.new(0, 0.0, -0.6)
		local pane = put(m, cf, 0.42, 0.5, 0.035, rgb(150, 176, 190))
		pane.Transparency = 0.6
		put(m, cf * CFrame.new(0, 0.26, 0), 0.43, 0.04, 0.05, trim)
		put(m, cf * CFrame.new(0, -0.26, 0), 0.43, 0.04, 0.05, trim)
	end
	for _, x in { -0.5, 0.5 } do
		box(m, 0.07, 0.17, 0.17, x, 0.5, -0.02, rgb(96, 100, 112), METAL, { sh = "Cyl" })
	end
	-- (the neck guard, in two padded rows)
	for i = 0, 1 do
		box(m, 0.78 - i * 0.08, 0.17, 0.09, 0, 0.14 - i * 0.12, 0.47 + i * 0.07, trim, SMOOTH, { r = V(-28, 0, 0) })
	end
	-- (the chin strap and its cup)
	for _, x in { -0.4, 0.4 } do
		rod(m, V(x, 0.26, -0.08), V(x * 0.45, 0.03, -0.26), 0.035, rgb(60, 62, 70))
	end
	box(m, 0.26, 0.06, 0.14, 0, 0.03, -0.27, rgb(60, 62, 70))
	-- (the badge)
	box(m, 0.13, 0.15, 0.03, 0, 0.6, -0.52, GOLD, METAL, { r = V(-18, 0, 0), rf = 0.15 })
	return m, handle
end

-- Riot shield -------------------------------------------------------------------------------------
-- A tall clear riot shield stood on end: three long panes bent round, black edging top and
-- bottom, a blank white strip across the chest, and on the back the grip, the arm strap and
-- their bolts showing through.
builds.RiotShield = function()
	local m = Instance.new("Model")
	local clear = rgb(150, 176, 190)
	local trim = rgb(22, 24, 30)
	local handle: Part? = nil
	for i = -1, 1 do
		-- (bent round an upright axis 1.9 behind the middle pane)
		local cf = CFrame.new(0, 1.7, 1.9) * CFrame.Angles(0, rad(i * 20), 0) * CFrame.new(0, 0, -1.9)
		local pane = put(m, cf, 0.66, 3.3, 0.06, clear)
		pane.Transparency = 0.6
		if i == 0 then
			handle = pane
		end
		put(m, cf * CFrame.new(0, 1.66, 0), 0.67, 0.08, 0.09, trim)
		put(m, cf * CFrame.new(0, -1.63, 0), 0.67, 0.08, 0.09, trim)
		put(m, cf * CFrame.new(0, 0.55, -0.035), 0.67, 0.3, 0.02, rgb(176, 180, 188))
		put(m, cf * CFrame.new(0, 0.72, -0.04), 0.67, 0.03, 0.02, rgb(40, 90, 190))
		put(m, cf * CFrame.new(0, 0.38, -0.04), 0.67, 0.03, 0.02, rgb(40, 90, 190))
		if i ~= 0 then
			put(m, cf * CFrame.new(-i * 0.33, 0, 0), 0.05, 3.3, 0.09, trim)
		end
	end
	-- (the back: a padded plate, the grip on two posts, the arm strap; four bolts through)
	box(m, 0.9, 1.3, 0.05, 0, 1.75, 0.07, rgb(48, 50, 58))
	for _, y in { 1.45, 2.05 } do
		box(m, 0.07, 0.07, 0.2, 0.26, y, 0.19, STEEL, METAL)
	end
	rod(m, V(0.26, 1.42, 0.28), V(0.26, 2.08, 0.28), 0.09, BLACK)
	ring(m, -0.22, 1.75, 0.1, 0.2, 0.045, 6, rgb(60, 62, 70), SMOOTH, nil, true, 0, 180)
	box(m, 0.07, 0.22, 0.03, -0.22, 1.75, 0.3, rgb(60, 62, 70))
	for _, x in { -0.34, 0.34 } do
		for _, y in { 1.25, 2.25 } do
			zcyl(m, 0.05, 0.08, x, y, -0.02, STEEL, METAL, 0.2)
		end
	end
	return m, handle :: Part
end

-- (every build's pivot on its base centre, as Career/Loot's own builds: it stands on a spot by it)
for id, build in builds do
	builds[id] = function()
		local m, handle = build()
		m.WorldPivot = CFrame.identity
		return m, handle
	end
end

return { builds = builds }
