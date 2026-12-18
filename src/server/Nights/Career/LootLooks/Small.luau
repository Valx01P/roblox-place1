-- ModuleScript → Server.Nights.Career.LootLooks.Small
-- The first batch (Career/LootLooks): what a house has most of. Built here from parts: the phone,
-- the tablet, the smartwatch and the earbuds (thin or tiny: the generator made bricks of them),
-- their lit screens drawn with a SurfaceGui.
-- Generated meshes (`meshes`: their templates are in ServerStorage.CreatorStore.Loot): the rest.

local Kit = require(script.Parent.Kit)

local box, ycyl, ball, egg = Kit.box, Kit.ycyl, Kit.ball, Kit.egg
local V = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon

local builds: { [string]: () -> (Model, BasePart) } = {}

-- A slab lying flat with rounded corners (a phone's body): w wide, t thick, l long, corner radius
-- r, its middle at height y (and at x, z when given). The first box is returned (a Handle).
local function slab(
	m: Model,
	w: number,
	t: number,
	l: number,
	r: number,
	y: number,
	c: Color3,
	mat: Enum.Material?,
	rf: number?,
	x: number?,
	z: number?
): Part
	local ox, oz = x or 0, z or 0
	local first = box(m, w, t, l - 2 * r, ox, y, oz, c, mat, { rf = rf })
	box(m, w - 2 * r, t - 0.002, l, ox, y, oz, c, mat, { rf = rf })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			ycyl(m, t - 0.002, 2 * r, ox + sx * (w / 2 - r), y, oz + sz * (l / 2 - r), c, mat, rf)
		end
	end
	return first
end

-- Screens -------------------------------------------------------------------------------------------
-- A lit screen is drawn on a part's top face with a SurfaceGui: frames, gradients and a clock's
-- digits (no image is uploaded), lit by itself the way a screen is. Places are fractions of the
-- screen as its owner sees it, the device's top end away at +Z: u across from the left, v down
-- from the top. (On a top face the gui's own x runs from +Z to -Z and its y from -X to +X, so
-- everything here is turned a quarter.)
-- A bag icon's viewport draws no SurfaceGui: there the part itself is the screen, so it wears
-- `tint`, the wallpaper's colour, and the gui starts with black glass over the whole face (so
-- the tint never shows round the picture's rounded corners).

type Screen = { gui: SurfaceGui, w: number, h: number, z: number }
type T = { t: number?, round: number? }

local GLASS = rgb(8, 9, 12)

local function screenOn(on: BasePart, pps: number, tint: Color3): Screen
	local g = Instance.new("SurfaceGui")
	g.Name = "Screen"
	g.Face = Enum.NormalId.Top
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.LightInfluence = 0
	g.ClipsDescendants = true
	g.MaxDistance = 120
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = on
	on.CastShadow = false
	on.Color = tint
	local under = Instance.new("Frame")
	under.BorderSizePixel = 0
	under.Size = UDim2.fromScale(1, 1)
	under.BackgroundColor3 = GLASS
	under.ZIndex = 0
	under.Parent = g
	return { gui = g, w = on.Size.X * pps, h = on.Size.Z * pps, z = 0 }
end

-- A block, its middle at (u, v), su of the screen's width wide and sv of its height tall.
-- round: its corners' radius as a share of its shorter side (0.5: a pill).
local function tile(sc: Screen, u: number, v: number, su: number, sv: number, color: Color3, o: T?): Frame
	sc.z += 1
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(v * sc.h, (1 - u) * sc.w)
	f.Size = UDim2.fromOffset(sv * sc.h, su * sc.w)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = if o and o.t then o.t else 0
	f.ZIndex = sc.z
	if o and o.round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(o.round, 0)
		corner.Parent = f
	end
	f.Parent = sc.gui
	return f
end

-- A disc, its radius r of the screen's width.
local function dot(sc: Screen, u: number, v: number, r: number, color: Color3, t: number?): Frame
	return tile(sc, u, v, 2 * r, 2 * r * sc.w / sc.h, color, { t = t, round = 0.5 })
end

-- A ring (a watch face's): a disc's outline, `thick` of the screen's width.
local function ring(sc: Screen, u: number, v: number, r: number, thick: number, color: Color3)
	local f = dot(sc, u, v, r, color, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thick * sc.w
	stroke.Color = color
	stroke.Parent = f
end

-- A block's colour run from `a` at its top to `b` at its bottom (through `mid`, when given).
local function shade(f: Frame, a: Color3, b: Color3, mid: Color3?)
	local g = Instance.new("UIGradient")
	g.Color = if mid
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, a),
			ColorSequenceKeypoint.new(0.5, mid),
			ColorSequenceKeypoint.new(1, b),
		})
		else ColorSequence.new(a, b)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	g.Parent = f
end

-- Digits (a clock's), in a box su wide and sv tall about (u, v).
local function digits(sc: Screen, u: number, v: number, su: number, sv: number, str: string, bold: boolean)
	sc.z += 1
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromOffset(v * sc.h, (1 - u) * sc.w)
	t.Size = UDim2.fromOffset(su * sc.w, sv * sc.h)
	t.Rotation = -90
	t.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
	t.Text = str
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextScaled = true
	t.ZIndex = sc.z
	t.Parent = sc.gui
end

local APPS = {
	rgb(250, 96, 84),
	rgb(252, 188, 66),
	rgb(84, 204, 120),
	rgb(72, 164, 246),
	rgb(176, 112, 236),
	rgb(240, 242, 246),
	rgb(255, 130, 170),
	rgb(64, 206, 208),
}

-- Rows of app squares (each with a pale mark on it), `cols` across from u0 every du, `rows`
-- down from v0 every dv, each su of the width across.
local function apps(sc: Screen, cols: number, rows: number, u0: number, du: number, v0: number, dv: number, su: number)
	for row = 0, rows - 1 do
		for col = 0, cols - 1 do
			local c = APPS[(row * 3 + col * 5) % #APPS + 1]
			local u, v = u0 + col * du, v0 + row * dv
			tile(sc, u, v, su, su * sc.w / sc.h, c, { round = 0.26 })
			dot(sc, u, v, su * 0.2, Color3.new(1, 1, 1), if c.G > 0.9 then 0.75 else 0.35)
		end
	end
end

local LENS = rgb(16, 18, 26)

-- A camera's lens on a device's back (under it): a metal ring round dark glass, at (x, z), d
-- across, its ring's face at depth y under the base.
local function lens(m: Model, x: number, z: number, d: number, y: number)
	ycyl(m, 0.014, d, x, y + 0.007, z, rgb(70, 74, 84), METAL, 0.2)
	ycyl(m, 0.014, d * 0.64, x, y + 0.004, z, LENS, SMOOTH, 0.45)
end

-- A phone lying face up, its screen lit: the time over a wallpaper, rows of apps and a dock. A
-- metal frame with its buttons, a charging port and speaker slots; turned over, a glass back
-- with a block of three lenses and a flash. 38 parts.
builds.Phone = function()
	local m = Instance.new("Model")
	local frame = rgb(58, 62, 74)
	local key = rgb(96, 100, 112)
	local handle = slab(m, 0.42, 0.05, 0.86, 0.09, 0.025, frame, METAL, 0.15)
	-- (the back: blue glass, standing just proud of the frame; the lenses' block in a corner)
	slab(m, 0.4, 0.012, 0.84, 0.08, -0.002, rgb(40, 66, 118), SMOOTH, 0.14)
	slab(m, 0.18, 0.014, 0.18, 0.05, -0.013, rgb(30, 50, 92), SMOOTH, 0.22, -0.1, 0.31)
	lens(m, -0.14, 0.355, 0.062, -0.026)
	lens(m, -0.14, 0.265, 0.062, -0.026)
	lens(m, -0.06, 0.31, 0.062, -0.026)
	ycyl(m, 0.012, 0.026, -0.055, -0.02, 0.37, rgb(250, 236, 180), SMOOTH, 0.2)
	-- (the front: black glass, the lit screen in it)
	slab(m, 0.39, 0.008, 0.83, 0.075, 0.053, GLASS, SMOOTH, 0.15)
	local sc = screenOn(box(m, 0.36, 0.006, 0.8, 0, 0.0585, 0, GLASS), 500, rgb(150, 70, 170))
	shade(tile(sc, 0.5, 0.5, 1, 1, GLASS, { round = 0.1 }), rgb(40, 34, 122), rgb(252, 156, 92), rgb(176, 70, 152))
	dot(sc, 0.78, 0.3, 0.42, rgb(255, 255, 255), 0.9)
	dot(sc, 0.16, 0.62, 0.5, rgb(255, 255, 255), 0.93)
	dot(sc, 0.5, 0.034, 0.03, Color3.new(0, 0, 0))
	digits(sc, 0.17, 0.034, 0.2, 0.03, "10:24", true)
	tile(sc, 0.85, 0.034, 0.1, 0.018, Color3.new(1, 1, 1), { round = 0.3 })
	tile(sc, 0.72, 0.034, 0.05, 0.014, Color3.new(1, 1, 1), { round = 0.5, t = 0.2 })
	digits(sc, 0.5, 0.16, 0.86, 0.13, "10:24", false)
	tile(sc, 0.5, 0.25, 0.42, 0.014, Color3.new(1, 1, 1), { round = 0.5, t = 0.25 })
	apps(sc, 4, 4, 0.17, 0.22, 0.37, 0.115, 0.16)
	tile(sc, 0.5, 0.9, 0.92, 0.1, Color3.new(1, 1, 1), { round = 0.3, t = 0.74 })
	apps(sc, 4, 1, 0.17, 0.22, 0.9, 0, 0.16)
	tile(sc, 0.5, 0.975, 0.34, 0.009, Color3.new(1, 1, 1), { round = 0.5 })
	-- (the frame's keys: power on the right, the volume rocker and a switch on the left)
	box(m, 0.014, 0.018, 0.1, -0.212, 0.028, 0.1, key, METAL)
	box(m, 0.014, 0.018, 0.16, 0.212, 0.028, 0.12, key, METAL)
	box(m, 0.014, 0.018, 0.045, 0.212, 0.028, 0.27, key, METAL)
	-- (the bottom edge: the charging port between two speaker slots)
	box(m, 0.08, 0.016, 0.014, 0, 0.025, -0.428, rgb(10, 10, 12))
	for _, s in { -1, 1 } do
		box(m, 0.07, 0.01, 0.014, s * 0.11, 0.025, -0.428, rgb(10, 10, 12))
	end
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- A tablet lying face up, its screen lit: two widgets over rows of apps and a dock, a camera in
-- its bezel. An aluminium body with its keys, port and speaker slots; turned over, a lens and
-- flash in a corner and a row of dock contacts. 38 parts.
builds.Tablet = function()
	local m = Instance.new("Model")
	local alu = rgb(190, 192, 198)
	local key = rgb(150, 152, 160)
	local handle = slab(m, 0.78, 0.045, 1.04, 0.08, 0.0225, alu, METAL, 0.12)
	-- (the back)
	slab(m, 0.76, 0.012, 1.02, 0.07, -0.002, rgb(204, 206, 212), METAL, 0.1)
	slab(m, 0.14, 0.014, 0.14, 0.045, -0.013, rgb(60, 62, 70), SMOOTH, 0.2, -0.28, 0.41)
	lens(m, -0.28, 0.41, 0.072, -0.026)
	ycyl(m, 0.012, 0.024, -0.2, -0.008, 0.44, rgb(250, 236, 180), SMOOTH, 0.2)
	for i = -1, 1 do
		ycyl(m, 0.012, 0.022, i * 0.04, -0.008, -0.44, rgb(206, 170, 88), METAL, 0.2)
	end
	-- (the front)
	slab(m, 0.75, 0.008, 1.01, 0.065, 0.049, GLASS, SMOOTH, 0.15)
	ycyl(m, 0.006, 0.02, 0, 0.0525, 0.486, rgb(40, 44, 60), SMOOTH, 0.3)
	local sc = screenOn(box(m, 0.69, 0.006, 0.93, 0, 0.0545, 0, GLASS), 300, rgb(48, 96, 210))
	shade(tile(sc, 0.5, 0.5, 1, 1, GLASS, { round = 0.06 }), rgb(20, 120, 150), rgb(120, 60, 190), rgb(40, 84, 200))
	dot(sc, 0.2, 0.78, 0.5, rgb(255, 255, 255), 0.92)
	dot(sc, 0.9, 0.42, 0.36, rgb(255, 255, 255), 0.92)
	-- (a clock, and the weather: a sun behind a cloud)
	tile(sc, 0.27, 0.14, 0.42, 0.18, Color3.new(0, 0, 0), { round = 0.2, t = 0.55 })
	digits(sc, 0.27, 0.125, 0.34, 0.1, "10:24", true)
	tile(sc, 0.27, 0.195, 0.24, 0.014, Color3.new(1, 1, 1), { round = 0.5, t = 0.3 })
	shade(tile(sc, 0.73, 0.14, 0.42, 0.18, GLASS, { round = 0.2 }), rgb(96, 176, 250), rgb(60, 110, 220))
	dot(sc, 0.67, 0.12, 0.07, rgb(255, 214, 80))
	tile(sc, 0.75, 0.16, 0.2, 0.05, Color3.new(1, 1, 1), { round = 0.5 })
	dot(sc, 0.72, 0.14, 0.05, Color3.new(1, 1, 1))
	apps(sc, 5, 4, 0.14, 0.18, 0.345, 0.125, 0.12)
	tile(sc, 0.5, 0.905, 0.84, 0.11, Color3.new(1, 1, 1), { round = 0.3, t = 0.74 })
	apps(sc, 6, 1, 0.175, 0.13, 0.905, 0, 0.1)
	tile(sc, 0.5, 0.977, 0.26, 0.008, Color3.new(1, 1, 1), { round = 0.5 })
	-- (the keys: power on the top edge, volume on the right; the port and speaker slots below)
	box(m, 0.09, 0.016, 0.014, -0.25, 0.022, 0.522, key, METAL)
	box(m, 0.014, 0.016, 0.07, -0.392, 0.022, 0.36, key, METAL)
	box(m, 0.014, 0.016, 0.07, -0.392, 0.022, 0.27, key, METAL)
	box(m, 0.08, 0.014, 0.014, 0, 0.022, -0.518, rgb(10, 10, 12))
	for _, s in { -1, 1 } do
		box(m, 0.1, 0.008, 0.014, s * 0.2, 0.022, -0.518, rgb(10, 10, 12))
	end
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- A smartwatch on its charging puck, its face lit: the time over three activity rings. A rounded
-- case with a crown and a key, and a strap with its buckle and holes. 26 parts.
builds.Smartwatch = function()
	local m = Instance.new("Model")
	local case = rgb(44, 46, 54)
	local strap = rgb(44, 74, 118)
	local steel = rgb(190, 190, 196)
	local handle = ycyl(m, 0.05, 0.42, 0, 0.025, 0, rgb(236, 236, 232), SMOOTH, 0.05)
	ycyl(m, 0.014, 0.3, 0, 0.052, 0, rgb(200, 202, 206), SMOOTH)
	slab(m, 0.34, 0.1, 0.38, 0.09, 0.11, case, METAL, 0.15)
	slab(m, 0.31, 0.01, 0.35, 0.08, 0.164, GLASS, SMOOTH, 0.15)
	local sc = screenOn(box(m, 0.25, 0.006, 0.29, 0, 0.1705, 0, GLASS), 600, rgb(30, 110, 130))
	tile(sc, 0.5, 0.5, 1, 1, rgb(10, 14, 24), { round = 0.2 })
	digits(sc, 0.5, 0.2, 0.8, 0.26, "10:24", true)
	ring(sc, 0.5, 0.63, 0.3, 0.05, rgb(250, 70, 96))
	ring(sc, 0.5, 0.63, 0.215, 0.05, rgb(140, 230, 80))
	ring(sc, 0.5, 0.63, 0.13, 0.05, rgb(70, 200, 240))
	-- (the crown and the key on its right side)
	box(m, 0.03, 0.075, 0.075, -0.182, 0.115, 0.07, steel, METAL, { sh = "Cyl", rf = 0.2 })
	box(m, 0.014, 0.03, 0.09, -0.176, 0.115, -0.07, case, METAL)
	-- (the strap: down from the case each way and out flat; holes one way, the buckle the other)
	for _, s in { -1, 1 } do
		box(m, 0.25, 0.03, 0.2, 0, 0.078, s * 0.275, strap, SMOOTH, { r = V(s * 28, 0, 0) })
		box(m, 0.25, 0.03, 0.1, 0, 0.016, s * 0.4, strap, SMOOTH)
	end
	for i = 0, 2 do
		ycyl(m, 0.008, 0.03, 0, 0.029, -0.37 - i * 0.035, rgb(14, 20, 34))
	end
	box(m, 0.29, 0.036, 0.03, 0, 0.019, 0.46, steel, METAL, { rf = 0.2 })
	box(m, 0.02, 0.02, 0.07, 0, 0.036, 0.43, steel, METAL, { rf = 0.2 })
	m.WorldPivot = CFrame.identity
	return m, handle
end

-- Wireless earbuds in their open case: the lid thrown back on its hinge, the two buds standing
-- in their wells, a charge light and a port. 17 parts. (No rubber tips: a pale ball with a dark
-- dot on it is an eye, and two of them in a box looked back at you.)
builds.Earbuds = function()
	local m = Instance.new("Model")
	local shell = rgb(40, 42, 48)
	local bud = rgb(240, 240, 238)
	local handle = box(m, 0.42, 0.14, 0.2, 0, 0.07, 0, shell, SMOOTH, { rf = 0.06 })
	for _, s in { -1, 1 } do
		box(m, 0.42, 0.14, 0.14, 0, 0.07, s * 0.1, shell, SMOOTH, { sh = "Cyl", rf = 0.06 })
	end
	-- (the lid thrown back, its top edge rounded, lined, with the two hollows the buds' heads
	-- sit in when it's shut; its hinge; the tray the buds stand in)
	box(m, 0.42, 0.26, 0.05, 0, 0.24, 0.17, shell, SMOOTH, { r = V(-18, 0, 0), rf = 0.06 })
	box(m, 0.42, 0.05, 0.05, 0, 0.3636, 0.1298, shell, SMOOTH, { sh = "Cyl", rf = 0.06 })
	box(m, 0.36, 0.2, 0.02, 0, 0.232, 0.143, rgb(70, 72, 80), SMOOTH, { r = V(-18, 0, 0) })
	for _, s in { -1, 1 } do
		box(m, 0.012, 0.1, 0.1, s * 0.1, 0.249, 0.131, rgb(44, 46, 54), SMOOTH, { sh = "Cyl", r = V(-18, 90, 0) })
	end
	box(m, 0.3, 0.045, 0.045, 0, 0.125, 0.172, rgb(150, 152, 160), METAL, { sh = "Cyl", rf = 0.2 })
	box(m, 0.38, 0.012, 0.26, 0, 0.142, 0, rgb(20, 20, 24))
	-- Each bud: a stem standing in its well with a metal end, the rounded head leaning forward
	-- off its top, and the soft grey tip that goes in the ear, turned to the other bud.
	local tip = rgb(206, 208, 214)
	for _, s in { -1, 1 } do
		ycyl(m, 0.012, 0.11, s * 0.1, 0.146, 0.01, rgb(60, 62, 70))
		ycyl(m, 0.12, 0.044, s * 0.1, 0.2, 0.04, bud, SMOOTH, 0.08)
		ball(m, 0.044, s * 0.1, 0.26, 0.04, bud, SMOOTH, 0.08)
		egg(m, 0.1, 0.088, 0.116, s * 0.1, 0.236, -0.008, bud, SMOOTH, 0.08)
		box(m, 0.03, 0.062, 0.062, s * 0.048, 0.23, -0.014, tip, SMOOTH, { sh = "Cyl" })
		ball(m, 0.05, s * 0.036, 0.23, -0.014, tip)
		-- (the stem's metal end)
		ycyl(m, 0.012, 0.062, s * 0.1, 0.156, 0.04, rgb(170, 172, 180), METAL, 0.2)
	end
	box(m, 0.03, 0.02, 0.014, 0, 0.07, -0.171, rgb(90, 255, 130), NEON)
	box(m, 0.07, 0.024, 0.014, 0, 0.03, 0.16, rgb(10, 10, 12))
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
