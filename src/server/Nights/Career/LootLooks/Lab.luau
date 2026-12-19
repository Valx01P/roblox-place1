-- ModuleScript → Server.Nights.Career.LootLooks.Lab
-- The research lab's own loot (Career/LootLooks; the kinds are Career/LootPlaces', found only by
-- its "Lab" rules; the building is Neighborhood/Lab), built here from parts: a server blade, a
-- research drive, a sample case, a prototype power cell and an experimental device. Nothing
-- lettered, nothing of any real maker's. Take this file away and each is its kind's plain boxes.

local Kit = require(script.Parent.Kit)

local box, ycyl, zcyl, ball, rod, egg = Kit.box, Kit.ycyl, Kit.zcyl, Kit.ball, Kit.rod, Kit.egg
local V = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass

local builds: { [string]: () -> (Model, BasePart) } = {}

local INK = rgb(34, 36, 42)
local DARK = rgb(56, 60, 66)
local STEEL = rgb(176, 180, 186)
local PALE = rgb(214, 218, 222)
local CYAN = rgb(110, 226, 255)
local GREEN = rgb(90, 230, 130)
local AMBER = rgb(255, 178, 60)
local TEAL = rgb(44, 150, 160)
local YELLOW = rgb(226, 186, 52)

-- The server blade: a flat chassis out of its rack, lying on its belly: a perforated lid, the
-- drive sleds across the front with a lamp each, two ears with their thumbscrews, the fans and
-- the sockets at the back, the rails down its sides. About 40 parts.
builds.ServerBlade = function()
	local m = Instance.new("Model")
	local w, h, d = 1.5, 0.22, 2.0
	local handle = box(m, w, h, d, 0, h / 2, 0, DARK, METAL)
	box(m, w - 0.16, 0.012, d - 0.5, 0, h + 0.004, 0.14, INK, Enum.Material.DiamondPlate)
	box(m, w - 0.1, 0.014, 0.16, 0, h + 0.005, -d / 2 + 0.16, STEEL, METAL)
	-- (the front: six sleds, a lamp over each latch)
	for i = 0, 5 do
		local x = -0.5 + i * 0.2
		box(m, 0.17, h - 0.06, 0.03, x, h / 2, -d / 2 - 0.012, INK, SMOOTH)
		box(m, 0.11, 0.03, 0.02, x, 0.05, -d / 2 - 0.03, STEEL, METAL)
		box(m, 0.03, 0.03, 0.012, x + 0.05, h - 0.06, -d / 2 - 0.03, if i % 4 == 3 then AMBER else GREEN, NEON)
	end
	for _, s in { -1, 1 } do
		box(m, 0.14, h, 0.03, s * (w / 2 + 0.06), h / 2, -d / 2 - 0.01, STEEL, METAL)
		zcyl(m, 0.05, 0.07, s * (w / 2 + 0.06), h / 2, -d / 2 - 0.04, INK, METAL)
		box(m, 0.03, 0.08, d - 0.3, s * (w / 2 + 0.014), h / 2, 0.05, STEEL, METAL)
	end
	box(m, 0.05, 0.03, 0.012, w / 2 - 0.12, h / 2, -d / 2 - 0.03, CYAN, NEON)
	-- (the back: three fans, the supply's grille, a row of sockets)
	for i = 0, 2 do
		local x = -0.52 + i * 0.26
		zcyl(m, 0.02, 0.17, x, h / 2, d / 2 + 0.008, INK, METAL)
		zcyl(m, 0.024, 0.06, x, h / 2, d / 2 + 0.01, STEEL, METAL)
	end
	box(m, 0.36, h - 0.06, 0.02, 0.36, h / 2, d / 2 + 0.008, INK, Enum.Material.DiamondPlate)
	for i = 0, 2 do
		box(m, 0.07, 0.05, 0.02, 0.16 + i * 0.1, 0.05, d / 2 + 0.014, STEEL, METAL)
	end
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- The research drive: a brushed slab of a drive in a rubber bumper, on its back: a status bar
-- lit along one edge, a lock's keyway, a tamper seal across the seam, a tethered lead coiled
-- beside its socket. About 20 parts.
builds.ResearchDrive = function()
	local m = Instance.new("Model")
	local w, h, d = 0.62, 0.17, 0.92
	local handle = box(m, w - 0.06, h, d - 0.06, 0, h / 2, 0, STEEL, METAL)
	-- (the bumper: four corners and the bands between them)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			ycyl(m, h + 0.02, 0.12, sx * (w / 2 - 0.06), h / 2, sz * (d / 2 - 0.06), INK, SMOOTH)
		end
		box(m, 0.04, h * 0.6, d - 0.2, sx * (w / 2 - 0.015), h / 2, 0, INK, SMOOTH)
	end
	for _, sz in { -1, 1 } do
		box(m, w - 0.2, h * 0.6, 0.04, 0, h / 2, sz * (d / 2 - 0.015), INK, SMOOTH)
	end
	-- (the lid: a recessed plate, the status bar, the keyway, the seal)
	box(m, w - 0.2, 0.01, d - 0.34, 0, h + 0.004, 0.04, PALE, METAL)
	box(m, w - 0.24, 0.016, 0.03, 0, h + 0.008, -d / 2 + 0.11, CYAN, NEON)
	ycyl(m, 0.02, 0.09, w / 2 - 0.16, h + 0.01, d / 2 - 0.16, DARK, METAL)
	box(m, 0.012, 0.022, 0.05, w / 2 - 0.16, h + 0.012, d / 2 - 0.16, INK, SMOOTH)
	box(m, 0.16, 0.012, 0.07, -w / 2 + 0.12, h + 0.008, 0.1, YELLOW, SMOOTH, { r = V(0, 20, 0) })
	-- (the socket and its lead)
	box(m, 0.14, 0.05, 0.02, 0, h / 2, d / 2 - 0.005, INK, SMOOTH)
	rod(m, V(0, h / 2, d / 2), V(0.1, 0.03, d / 2 + 0.1), 0.035, INK, SMOOTH)
	rod(m, V(0.1, 0.03, d / 2 + 0.1), V(0.3, 0.03, d / 2 + 0.06), 0.035, INK, SMOOTH)
	box(m, 0.09, 0.04, 0.05, 0.34, 0.03, d / 2 + 0.055, STEEL, METAL)
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- The sample case: a ribbed alloy carrier standing on its feet, a window in its front showing
-- the rack of capped vials inside, two latches, a folding handle, a temperature lamp. About 35.
builds.SampleCase = function()
	local m = Instance.new("Model")
	local w, h, d = 1.3, 0.78, 0.56
	local handle = box(m, w, h - 0.08, d, 0, h / 2 + 0.04, 0, PALE, METAL)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			box(m, 0.14, 0.08, 0.1, sx * (w / 2 - 0.12), 0.04, sz * (d / 2 - 0.07), INK, SMOOTH)
		end
		box(m, 0.05, h - 0.04, d + 0.03, sx * (w / 2 - 0.03), h / 2 + 0.04, 0, STEEL, METAL)
	end
	-- (the lid's seam, the ribs)
	box(m, w + 0.02, 0.03, d + 0.02, 0, h * 0.66, 0, DARK, SMOOTH)
	for i = 0, 3 do
		box(m, 0.03, 0.2, d + 0.016, -0.42 + i * 0.28, h * 0.84, 0, STEEL, METAL)
	end
	-- (the window and the vials behind it: six, capped, their fill a different height each)
	box(m, 0.86, 0.3, 0.02, 0, 0.31, -d / 2 - 0.004, rgb(170, 200, 214), GLASS, { t = 0.45 })
	box(m, 0.9, 0.34, 0.012, 0, 0.31, -d / 2 + 0.002, INK, SMOOTH)
	local fills = { CYAN, rgb(160, 230, 150), CYAN, rgb(255, 210, 120), CYAN, rgb(160, 230, 150) }
	for i = 1, 6 do
		local x = -0.35 + (i - 1) * 0.14
		local f = 0.1 + (i * 37 % 5) * 0.02
		ycyl(m, 0.22, 0.08, x, 0.3, -d / 2 - 0.02, rgb(226, 236, 240), GLASS, 0.1).Transparency = 0.5
		ycyl(m, f, 0.062, x, 0.19 + f / 2, -d / 2 - 0.02, fills[i], NEON)
		ycyl(m, 0.04, 0.09, x, 0.43, -d / 2 - 0.02, DARK, SMOOTH)
	end
	for _, s in { -1, 1 } do
		box(m, 0.14, 0.16, 0.035, s * 0.42, h * 0.66, -d / 2 - 0.012, STEEL, METAL)
		box(m, 0.1, 0.05, 0.02, s * 0.42, h * 0.6, -d / 2 - 0.034, INK, SMOOTH)
		rod(m, V(s * 0.2, h + 0.04, 0), V(s * 0.2, h + 0.15, 0), 0.04, INK, METAL)
	end
	rod(m, V(-0.22, h + 0.15, 0), V(0.22, h + 0.15, 0), 0.07, INK, SMOOTH)
	box(m, 0.05, 0.05, 0.016, w / 2 - 0.16, h * 0.84, -d / 2 - 0.006, GREEN, NEON)
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- The prototype power cell: a glass tube of something bright between two machined end caps,
-- standing in a cradle: four tie rods, a coil round the core, cooling fins on the upper cap,
-- contacts on top, a carry bail. About 40 parts.
builds.PowerCell = function()
	local m = Instance.new("Model")
	local handle = ycyl(m, 0.1, 0.84, 0, 0.05, 0, INK, METAL)
	ycyl(m, 0.26, 0.74, 0, 0.23, 0, DARK, METAL)
	ycyl(m, 0.04, 0.8, 0, 0.36, 0, STEEL, METAL, 0.2)
	-- (the core in its tube, a coil round it)
	ycyl(m, 0.62, 0.26, 0, 0.69, 0, CYAN, NEON)
	ball(m, 0.34, 0, 0.69, 0, rgb(220, 250, 255), NEON)
	ycyl(m, 0.62, 0.56, 0, 0.69, 0, rgb(190, 230, 240), GLASS, 0.15).Transparency = 0.6
	for i = 0, 4 do
		ycyl(m, 0.03, 0.36, 0, 0.45 + i * 0.12, 0, rgb(196, 130, 70), METAL, 0.2).Transparency = 0.1
	end
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local x, z = math.cos(a) * 0.33, math.sin(a) * 0.33
		rod(m, V(x, 0.36, z), V(x, 1.02, z), 0.05, STEEL, METAL, 0.2)
		ball(m, 0.08, x, 1.18, z, STEEL, METAL)
	end
	-- (the upper cap: a collar, the fins, the contacts)
	ycyl(m, 0.04, 0.8, 0, 1.02, 0, STEEL, METAL, 0.2)
	ycyl(m, 0.14, 0.7, 0, 1.11, 0, DARK, METAL)
	for i = 0, 5 do
		local a = math.rad(i * 30)
		box(m, 0.78, 0.1, 0.025, 0, 1.11, 0, STEEL, METAL, { r = V(0, math.deg(a), 0) })
	end
	ycyl(m, 0.06, 0.4, 0, 1.21, 0, INK, SMOOTH)
	for _, s in { -1, 1 } do
		ycyl(m, 0.08, 0.09, s * 0.1, 1.28, 0, rgb(214, 182, 100), METAL, 0.3)
	end
	box(m, 0.06, 0.03, 0.03, 0, 1.25, -0.16, AMBER, NEON)
	-- (the bail, laid over)
	rod(m, V(-0.36, 1.1, 0), V(-0.3, 1.36, 0.14), 0.04, INK, METAL)
	rod(m, V(0.36, 1.1, 0), V(0.3, 1.36, 0.14), 0.04, INK, METAL)
	rod(m, V(-0.3, 1.36, 0.14), V(0.3, 1.36, 0.14), 0.06, INK, SMOOTH)
	-- (a warning band round the base)
	ycyl(m, 0.05, 0.76, 0, 0.14, 0, YELLOW, SMOOTH)
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- The experimental device: a bench prototype nobody's boxed up yet: an alloy base plate on
-- feet, a lit sphere held in a ring on three struts, a coil either side of it, an emitter's
-- barrel out of the front, an open control block with its dials and a small screen, leads from
-- the block to the coils, a heat sink at the back. The heavy piece. About 55 parts.
builds.Prototype = function()
	local m = Instance.new("Model")
	local w, d = 1.7, 1.1
	local handle = box(m, w, 0.1, d, 0, 0.13, 0, PALE, METAL)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			ycyl(m, 0.08, 0.14, sx * (w / 2 - 0.12), 0.04, sz * (d / 2 - 0.12), INK, SMOOTH)
			ycyl(m, 0.02, 0.07, sx * (w / 2 - 0.12), 0.19, sz * (d / 2 - 0.12), DARK, METAL)
		end
	end
	box(m, w - 0.1, 0.012, 0.05, 0, 0.186, -d / 2 + 0.06, TEAL, SMOOTH)
	-- (the core: the sphere in its ring, on three struts)
	local cx, cy = -0.28, 0.72
	ball(m, 0.44, cx, cy, 0, CYAN, NEON)
	egg(m, 0.6, 0.6, 0.6, cx, cy, 0, rgb(190, 230, 240), GLASS, 0.2).Transparency = 0.65
	for i = 0, 11 do
		local a = math.rad(i * 30)
		local b = math.rad(i * 30 + 30)
		rod(
			m,
			V(cx + math.cos(a) * 0.36, cy, math.sin(a) * 0.36),
			V(cx + math.cos(b) * 0.36, cy, math.sin(b) * 0.36),
			0.06,
			STEEL,
			METAL,
			0.2
		)
	end
	for i = 0, 2 do
		local a = math.rad(90 + i * 120)
		rod(
			m,
			V(cx + math.cos(a) * 0.36, cy, math.sin(a) * 0.36),
			V(cx + math.cos(a) * 0.46, 0.18, math.sin(a) * 0.46),
			0.05,
			DARK,
			METAL
		)
	end
	-- (a coil either side, wound on a core)
	for _, s in { -1, 1 } do
		zcyl(m, 0.2, 0.12, cx, cy, s * 0.42, DARK, METAL)
		for i = 0, 2 do
			zcyl(m, 0.04, 0.26, cx, cy, s * (0.36 + i * 0.06), rgb(196, 130, 70), METAL, 0.2)
		end
		box(m, 0.14, cy - 0.18, 0.06, cx, (cy + 0.18) / 2, s * 0.5, STEEL, METAL)
	end
	-- (the emitter: a stepped barrel out toward -x, a lens at its mouth)
	box(m, 0.3, 0.14, 0.14, cx - 0.42, cy, 0, DARK, METAL, { sh = "Cyl" })
	box(m, 0.16, 0.2, 0.2, cx - 0.6, cy, 0, STEEL, METAL, { sh = "Cyl", rf = 0.2 })
	box(m, 0.03, 0.15, 0.15, cx - 0.69, cy, 0, rgb(160, 240, 255), NEON, { sh = "Cyl" })
	-- (the control block: a sloped face with a screen, two dials, three lamps, a key switch)
	local bx = 0.5
	box(m, 0.56, 0.34, 0.7, bx, 0.35, 0, DARK, METAL)
	box(m, 0.5, 0.02, 0.62, bx, 0.56, 0, INK, SMOOTH, { r = V(0, 0, 0) })
	box(m, 0.26, 0.012, 0.2, bx - 0.06, 0.574, -0.16, CYAN, NEON)
	for i = 0, 1 do
		ycyl(m, 0.05, 0.1, bx - 0.1 + i * 0.16, 0.59, 0.1, STEEL, METAL)
		box(m, 0.012, 0.012, 0.05, bx - 0.1 + i * 0.16, 0.62, 0.085, INK, SMOOTH)
	end
	for i, c in { GREEN, AMBER, rgb(240, 80, 70) } do
		box(m, 0.04, 0.02, 0.04, bx + 0.16, 0.578, -0.2 + (i - 1) * 0.09, c, NEON)
	end
	ycyl(m, 0.04, 0.07, bx + 0.14, 0.59, 0.22, rgb(214, 182, 100), METAL, 0.3)
	-- (leads from the block to the coils, a heat sink behind it)
	for _, s in { -1, 1 } do
		rod(m, V(bx - 0.28, 0.4, s * 0.2), V(0.02, 0.26, s * 0.36), 0.04, if s < 0 then YELLOW else TEAL, SMOOTH)
		rod(m, V(0.02, 0.26, s * 0.36), V(cx, cy - 0.12, s * 0.46), 0.04, if s < 0 then YELLOW else TEAL, SMOOTH)
	end
	for i = 0, 5 do
		box(m, 0.02, 0.3, 0.6, bx + 0.3 + i * 0.04, 0.37, 0, STEEL, METAL)
	end
	-- (a carry bar over the block)
	for _, s in { -1, 1 } do
		rod(m, V(bx, 0.56, s * 0.33), V(bx, 0.76, s * 0.33), 0.04, INK, METAL)
	end
	rod(m, V(bx, 0.76, -0.33), V(bx, 0.76, 0.33), 0.06, INK, SMOOTH)
	m.WorldPivot = CFrame.identity
	return m, handle
end

return { builds = builds }
