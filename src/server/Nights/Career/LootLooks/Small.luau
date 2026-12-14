-- ModuleScript → Server.Nights.Career.LootLooks.Small
-- The first batch (Career/LootLooks): what a house has most of. Built here from parts: the phone,
-- the tablet, the smartwatch and the earbuds (thin or tiny: the generator made bricks of them).
-- Generated meshes (`meshes`: their templates are in ServerStorage.CreatorStore.Loot): the rest.

local Kit = require(script.Parent.Kit)

local box, ycyl, ball = Kit.box, Kit.ycyl, Kit.ball
local V = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon

local builds: { [string]: () -> (Model, BasePart) } = {}

-- A slab lying flat with rounded corners (a phone's body): w wide, t thick, l long, corner radius
-- r, its middle at height y. The first box is returned (a Handle).
local function slab(
	m: Model,
	w: number,
	t: number,
	l: number,
	r: number,
	y: number,
	c: Color3,
	mat: Enum.Material?,
	rf: number?
): Part
	local first = box(m, w, t, l - 2 * r, 0, y, 0, c, mat, { rf = rf })
	box(m, w - 2 * r, t - 0.002, l, 0, y, 0, c, mat, { rf = rf })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			ycyl(m, t - 0.002, 2 * r, sx * (w / 2 - r), y, sz * (l / 2 - r), c, mat, rf)
		end
	end
	return first
end

-- A phone lying face up, its screen lit: a clock, two notifications.
builds.Phone = function()
	local m = Instance.new("Model")
	local handle = slab(m, 0.4, 0.05, 0.82, 0.07, 0.025, rgb(30, 30, 34), METAL)
	slab(m, 0.36, 0.008, 0.78, 0.055, 0.054, rgb(8, 9, 12), SMOOTH, 0.12)
	box(m, 0.31, 0.006, 0.66, 0, 0.058, 0, rgb(34, 62, 118), NEON)
	box(m, 0.15, 0.007, 0.05, 0, 0.059, -0.2, rgb(214, 226, 246), NEON)
	box(m, 0.25, 0.007, 0.09, 0, 0.059, 0.02, rgb(96, 124, 176))
	box(m, 0.25, 0.007, 0.09, 0, 0.059, 0.14, rgb(84, 110, 160))
	box(m, 0.012, 0.014, 0.1, 0.203, 0.03, -0.12, rgb(60, 60, 66), METAL)
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- A tablet lying face up, its screen lit: rows of app squares over a dock.
builds.Tablet = function()
	local m = Instance.new("Model")
	local handle = slab(m, 0.78, 0.04, 1.04, 0.08, 0.02, rgb(186, 188, 194), METAL, 0.1)
	slab(m, 0.74, 0.008, 1.0, 0.065, 0.044, rgb(8, 9, 12), SMOOTH, 0.12)
	box(m, 0.66, 0.006, 0.9, 0, 0.048, 0, rgb(30, 52, 100), NEON)
	local apps = {
		rgb(236, 96, 80),
		rgb(250, 190, 70),
		rgb(96, 200, 120),
		rgb(90, 170, 240),
		rgb(190, 120, 230),
		rgb(240, 240, 244),
	}
	for row = 0, 3 do
		for col = 0, 2 do
			local c = apps[(row * 3 + col) % #apps + 1]
			box(m, 0.11, 0.007, 0.11, (col - 1) * 0.2, 0.049, -0.33 + row * 0.17, c)
		end
	end
	box(m, 0.56, 0.007, 0.12, 0, 0.049, 0.37, rgb(120, 140, 180))
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- A smartwatch on its charging puck, its face lit.
builds.Smartwatch = function()
	local m = Instance.new("Model")
	local handle = ycyl(m, 0.06, 0.46, 0, 0.03, 0, rgb(236, 236, 232), SMOOTH, 0.05)
	local strap = rgb(34, 36, 42)
	box(m, 0.22, 0.03, 0.3, 0, 0.075, -0.27, strap, Enum.Material.Fabric, { r = V(-16, 0, 0) })
	box(m, 0.22, 0.03, 0.3, 0, 0.075, 0.27, strap, Enum.Material.Fabric, { r = V(16, 0, 0) })
	box(m, 0.32, 0.1, 0.3, 0, 0.11, 0, rgb(40, 40, 46), METAL, { rf = 0.1 })
	box(m, 0.28, 0.1, 0.36, 0, 0.11, 0, rgb(40, 40, 46), METAL, { rf = 0.1 })
	box(m, 0.27, 0.008, 0.31, 0, 0.164, 0, rgb(8, 9, 12), SMOOTH, { rf = 0.12 })
	box(m, 0.22, 0.008, 0.25, 0, 0.167, 0, rgb(24, 84, 80), NEON)
	box(m, 0.12, 0.009, 0.04, 0, 0.168, -0.04, rgb(220, 240, 236), NEON)
	box(m, 0.16, 0.009, 0.025, 0, 0.168, 0.05, rgb(110, 190, 170))
	box(m, 0.05, 0.05, 0.07, 0.17, 0.115, -0.05, rgb(190, 190, 196), METAL, { sh = "Cyl" })
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- Wireless earbuds in their open case.
builds.Earbuds = function()
	local m = Instance.new("Model")
	local shell = rgb(40, 42, 48)
	local handle = box(m, 0.42, 0.14, 0.2, 0, 0.07, 0, shell, SMOOTH, { rf = 0.06 })
	for _, s in { -1, 1 } do
		box(m, 0.42, 0.14, 0.14, 0, 0.07, s * 0.1, shell, SMOOTH, { sh = "Cyl", rf = 0.06 })
	end
	-- (the lid thrown back, the two buds standing in their wells, a charge light)
	box(m, 0.42, 0.26, 0.05, 0, 0.24, 0.17, shell, SMOOTH, { r = V(-18, 0, 0), rf = 0.06 })
	box(m, 0.38, 0.01, 0.26, 0, 0.142, 0, rgb(20, 20, 24))
	for _, s in { -1, 1 } do
		ball(m, 0.13, s * 0.1, 0.19, -0.01, rgb(240, 240, 238), SMOOTH, 0.08)
		box(m, 0.045, 0.1, 0.045, s * 0.1, 0.16, 0.04, rgb(240, 240, 238))
	end
	box(m, 0.03, 0.02, 0.012, 0, 0.07, -0.171, rgb(90, 255, 130), NEON)
	m.WorldPivot = CFrame.identity
	return m, handle
end

return {
	builds = builds,
	meshes = {
		"Cash",
		"Wallet",
		"LooseCash",
		"Lamp",
		"Laptop",
		"Purse",
		"Snacks",
		"MokaPot",
		"Watch",
		"Camera",
		"Pearls",
		"Ring",
		"Headphones",
		"Console",
		"Sneakers",
		"EvidenceBox",
	},
}
