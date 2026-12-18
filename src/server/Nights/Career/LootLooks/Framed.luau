-- ModuleScript → Server.Nights.Career.LootLooks.Framed
-- Framed and flat things (Career/LootLooks): the three paintings, the mirror, the television and
-- the monitor. Straight edges and flat faces are what the mesh generator can't do (it melts a
-- frame and makes a brick of a screen), so these are parts. A painting's picture is drawn on its
-- canvas with a SurfaceGui: frames, circles and gradients, lit by the room like the canvas is (a
-- torch shows it, the dark hides it). No image is uploaded.

local Kit = require(script.Parent.Kit)

local box, ycyl, zcyl, ball, rod = Kit.box, Kit.ycyl, Kit.zcyl, Kit.ball, Kit.rod
local V = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local WOOD = Enum.Material.Wood
local NEON = Enum.Material.Neon

local builds: { [string]: () -> (Model, BasePart) } = {}

-- Pictures ------------------------------------------------------------------------------------------
-- Drawn on a part's front with a SurfaceGui: lit by the room like the part is (a torch shows it,
-- the dark hides it). Places are fractions of the canvas: x across, y down from the top.

type Canvas = { gui: SurfaceGui, w: number, h: number, z: number }
type G = { t: number?, rot: number?, round: number?, into: GuiObject? }

local function canvasOn(on: BasePart, pps: number): Canvas
	local g = Instance.new("SurfaceGui")
	g.Name = "Picture"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.LightInfluence = 1
	g.ClipsDescendants = true
	g.MaxDistance = 160
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = on
	return { gui = g, w = on.Size.X * pps, h = on.Size.Y * pps, z = 0 }
end

-- A rectangle, its middle at (x, y), w of the width wide and h of the height tall. round: its
-- corners' radius as a share of its shorter side (0.5: a pill).
local function rect(cv: Canvas, x: number, y: number, w: number, h: number, color: Color3, o: G?): Frame
	cv.z += 1
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x * cv.w, y * cv.h)
	f.Size = UDim2.fromOffset(w * cv.w, h * cv.h)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = if o and o.t then o.t else 0
	f.Rotation = if o and o.rot then o.rot else 0
	f.ZIndex = cv.z
	if o and o.round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(o.round, 0)
		corner.Parent = f
	end
	f.Parent = if o and o.into then o.into else cv.gui
	return f
end

-- A disc, its radius r of the canvas's height.
local function disc(cv: Canvas, x: number, y: number, r: number, color: Color3, t: number?): Frame
	return rect(cv, x, y, 2 * r * cv.h / cv.w, 2 * r, color, { t = t, round = 0.5 })
end

-- The lower half of a disc (a bowl), its flat top at height y.
local function bowl(cv: Canvas, x: number, y: number, r: number, color: Color3)
	cv.z += 1
	local clip = Instance.new("Frame")
	clip.BorderSizePixel = 0
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.AnchorPoint = Vector2.new(0.5, 0)
	clip.Position = UDim2.fromOffset(x * cv.w, y * cv.h)
	clip.Size = UDim2.fromOffset(2 * r * cv.h, r * cv.h)
	clip.ZIndex = cv.z
	clip.Parent = cv.gui
	local d = Instance.new("Frame")
	d.BorderSizePixel = 0
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.fromOffset(r * cv.h, 0)
	d.Size = UDim2.fromOffset(2 * r * cv.h, 2 * r * cv.h)
	d.BackgroundColor3 = color
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = d
	d.Parent = clip
end

-- A frame's colour run from `a` to `b` (through `mid`, when given), turned `rotation` degrees
-- (90: top to bottom).
local function blend(f: Frame, rotation: number, a: Color3, b: Color3, mid: Color3?)
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	g.Color = if mid
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, a),
			ColorSequenceKeypoint.new(0.55, mid),
			ColorSequenceKeypoint.new(1, b),
		})
		else ColorSequence.new(a, b)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	g.Parent = f
end

-- A frame that shows only where `points` ({ place 0..1, transparency }) say.
local function fade(f: Frame, rotation: number, points: { { number } })
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	g.Transparency = NumberSequence.new(keys)
	f.BackgroundTransparency = 0
	g.Parent = f
end

-- Old varnish: the edges darker (by `dark`, 0..1), and one faint streak of shine across.
local function varnish(cv: Canvas, dark: number)
	local edge = 1 - dark
	fade(rect(cv, 0.5, 0.5, 1, 1, Color3.new(0, 0, 0)), 0, { { 0, edge }, { 0.22, 1 }, { 0.78, 1 }, { 1, edge } })
	fade(rect(cv, 0.5, 0.5, 1, 1, Color3.new(0, 0, 0)), 90, { { 0, edge }, { 0.22, 1 }, { 0.78, 1 }, { 1, edge } })
	fade(
		rect(cv, 0.5, 0.5, 1, 1, Color3.new(1, 1, 1)),
		35,
		{ { 0, 1 }, { 0.4, 1 }, { 0.48, 0.88 }, { 0.56, 1 }, { 1, 1 } }
	)
end

-- A landscape: hills, a river and trees under an evening sky.
local function landscape(on: BasePart)
	local cv = canvasOn(on, 120)
	blend(rect(cv, 0.5, 0.5, 1, 1, rgb(226, 176, 128)), 90, rgb(64, 100, 160), rgb(252, 222, 164), rgb(228, 178, 130))
	disc(cv, 0.68, 0.5, 0.21, rgb(255, 228, 172), 0.6)
	disc(cv, 0.68, 0.5, 0.085, rgb(255, 246, 214))
	rect(cv, 0.22, 0.17, 0.26, 0.05, rgb(250, 228, 204), { t = 0.25, round = 0.5 })
	rect(cv, 0.31, 0.225, 0.18, 0.04, rgb(250, 228, 204), { t = 0.3, round = 0.5 })
	rect(cv, 0.82, 0.13, 0.2, 0.045, rgb(244, 214, 196), { t = 0.35, round = 0.5 })
	-- (far mountains, then the hills nearer and darker)
	disc(cv, 0.16, 0.95, 0.46, rgb(108, 116, 154))
	disc(cv, 0.47, 1.06, 0.5, rgb(122, 124, 156))
	disc(cv, 0.93, 1.0, 0.48, rgb(98, 108, 148))
	disc(cv, 0.3, 1.27, 0.66, rgb(106, 138, 80))
	disc(cv, 0.86, 1.33, 0.7, rgb(90, 126, 72))
	-- (the river, wider as it comes nearer)
	rect(cv, 0.57, 0.665, 0.16, 0.03, rgb(196, 218, 230), { round = 0.5 })
	rect(cv, 0.52, 0.735, 0.26, 0.05, rgb(186, 212, 228), { round = 0.5, rot = -5 })
	rect(cv, 0.45, 0.85, 0.42, 0.09, rgb(172, 204, 224), { round = 0.5, rot = -7 })
	disc(cv, 0.06, 1.48, 0.72, rgb(62, 98, 58))
	disc(cv, 1.02, 1.52, 0.7, rgb(54, 90, 54))
	-- (an oak on the left, two cypresses on the right)
	rect(cv, 0.165, 0.7, 0.014, 0.13, rgb(60, 44, 30))
	disc(cv, 0.165, 0.61, 0.09, rgb(38, 72, 44))
	disc(cv, 0.125, 0.655, 0.062, rgb(44, 80, 48))
	disc(cv, 0.205, 0.66, 0.062, rgb(48, 86, 50))
	rect(cv, 0.86, 0.6, 0.034, 0.21, rgb(34, 62, 40), { round = 0.5 })
	rect(cv, 0.905, 0.63, 0.028, 0.16, rgb(40, 70, 44), { round = 0.5 })
	varnish(cv, 0.4)
end

-- A still life: a jug, a bowl of fruit and a glass of wine on a dark table.
local function stillLife(on: BasePart)
	local cv = canvasOn(on, 120)
	blend(rect(cv, 0.5, 0.5, 1, 1, rgb(40, 30, 24)), 90, rgb(70, 50, 36), rgb(24, 18, 16))
	disc(cv, 0.36, 0.36, 0.5, rgb(126, 92, 58), 0.78)
	-- (the table and its lit edge, a white cloth)
	rect(cv, 0.5, 0.87, 1, 0.3, rgb(60, 38, 24))
	rect(cv, 0.5, 0.722, 1, 0.012, rgb(128, 90, 54))
	rect(cv, 0.74, 0.775, 0.46, 0.11, rgb(208, 198, 180), { rot = -3 })
	rect(cv, 0.9, 0.86, 0.2, 0.2, rgb(190, 180, 162), { rot = 6 })
	-- (the silver jug: foot, belly, neck, lip, handle, a line of shine)
	rect(cv, 0.2, 0.705, 0.14, 0.03, rgb(120, 126, 136), { round = 0.4 })
	disc(cv, 0.2, 0.57, 0.14, rgb(150, 156, 166))
	rect(cv, 0.2, 0.39, 0.085, 0.17, rgb(160, 166, 176), { round = 0.3 })
	rect(cv, 0.195, 0.305, 0.125, 0.032, rgb(176, 182, 190), { round = 0.5 })
	rect(cv, 0.285, 0.47, 0.022, 0.2, rgb(136, 142, 152), { round = 0.5, rot = -18 })
	rect(cv, 0.17, 0.54, 0.018, 0.16, rgb(238, 240, 244), { round = 0.5, t = 0.35 })
	-- (the fruit, then the bowl in front of it, grapes hanging over its rim)
	disc(cv, 0.47, 0.555, 0.078, rgb(170, 46, 38))
	disc(cv, 0.455, 0.535, 0.022, rgb(226, 130, 110), 0.4)
	disc(cv, 0.575, 0.54, 0.074, rgb(224, 140, 50))
	disc(cv, 0.56, 0.52, 0.02, rgb(248, 204, 130), 0.4)
	disc(cv, 0.665, 0.57, 0.058, rgb(198, 188, 86))
	disc(cv, 0.672, 0.515, 0.036, rgb(198, 188, 86))
	bowl(cv, 0.56, 0.605, 0.185, rgb(72, 92, 124))
	rect(cv, 0.56, 0.607, 0.5, 0.016, rgb(156, 176, 200), { round = 0.5 })
	rect(cv, 0.56, 0.725, 0.2, 0.02, rgb(60, 78, 106), { round = 0.5 })
	for i, at in { { 0.385, 0.615 }, { 0.42, 0.625 }, { 0.365, 0.655 }, { 0.4, 0.665 }, { 0.38, 0.7 }, { 0.415, 0.7 } } do
		disc(cv, at[1], at[2], 0.027, if i % 2 == 0 then rgb(98, 64, 118) else rgb(84, 52, 104))
	end
	disc(cv, 0.33, 0.745, 0.04, rgb(228, 200, 72))
	-- (the glass of wine)
	bowl(cv, 0.85, 0.42, 0.078, rgb(122, 26, 38))
	rect(cv, 0.85, 0.42, 0.21, 0.008, rgb(214, 214, 220), { round = 0.5, t = 0.3 })
	rect(cv, 0.85, 0.59, 0.01, 0.19, rgb(206, 206, 212), { t = 0.3 })
	rect(cv, 0.85, 0.69, 0.1, 0.016, rgb(206, 206, 212), { round = 0.5, t = 0.3 })
	varnish(cv, 0.55)
end

-- An old portrait: a stern woman in black, faded and cracked.
local function portrait(on: BasePart)
	local cv = canvasOn(on, 120)
	blend(rect(cv, 0.5, 0.5, 1, 1, rgb(50, 44, 34)), 90, rgb(78, 70, 50), rgb(28, 24, 20))
	disc(cv, 0.5, 0.4, 0.5, rgb(126, 110, 74), 0.8)
	-- (her dress and shoulders, her neck, her grey hair behind her head)
	disc(cv, 0.5, 1.24, 0.53, rgb(20, 19, 21))
	rect(cv, 0.5, 0.67, 0.14, 0.12, rgb(150, 128, 104))
	disc(cv, 0.5, 0.41, 0.185, rgb(92, 90, 88))
	rect(cv, 0.5, 0.5, 0.3, 0.31, rgb(178, 154, 128), { round = 0.5 })
	disc(cv, 0.41, 0.39, 0.085, rgb(104, 102, 100))
	disc(cv, 0.59, 0.39, 0.085, rgb(104, 102, 100))
	-- (her face: sunk cheeks, a frown, a thin mouth turned down)
	disc(cv, 0.41, 0.56, 0.035, rgb(150, 124, 100), 0.5)
	disc(cv, 0.59, 0.56, 0.035, rgb(150, 124, 100), 0.5)
	rect(cv, 0.43, 0.475, 0.085, 0.009, rgb(44, 38, 34), { rot = 13 })
	rect(cv, 0.57, 0.475, 0.085, 0.009, rgb(44, 38, 34), { rot = -13 })
	disc(cv, 0.435, 0.5, 0.012, rgb(30, 24, 20))
	disc(cv, 0.565, 0.5, 0.012, rgb(30, 24, 20))
	rect(cv, 0.5, 0.54, 0.016, 0.07, rgb(152, 128, 104))
	rect(cv, 0.5, 0.578, 0.05, 0.008, rgb(128, 102, 84), { round = 0.5 })
	rect(cv, 0.5, 0.612, 0.1, 0.008, rgb(98, 62, 56))
	rect(cv, 0.44, 0.617, 0.03, 0.007, rgb(98, 62, 56), { rot = -24 })
	rect(cv, 0.56, 0.617, 0.03, 0.007, rgb(98, 62, 56), { rot = 24 })
	-- (a lace collar and a brooch)
	for i = -2, 2 do
		disc(cv, 0.5 + i * 0.055, 0.725 + math.abs(i) * 0.006, 0.022, rgb(214, 206, 190))
	end
	disc(cv, 0.5, 0.765, 0.017, rgb(156, 124, 62))
	-- (the years: cracks, and a brown film over it all)
	for _, c in
		{
			{ 0.24, 0.2, 0.3, 38 },
			{ 0.72, 0.3, 0.22, -52 },
			{ 0.3, 0.8, 0.26, -28 },
			{ 0.78, 0.74, 0.3, 61 },
			{ 0.6, 0.12, 0.18, 12 },
		}
	do
		rect(cv, c[1], c[2], c[3], 0.004, rgb(18, 14, 12), { rot = c[4], t = 0.35 })
	end
	rect(cv, 0.5, 0.5, 1, 1, rgb(122, 100, 60), { t = 0.82 })
	varnish(cv, 0.6)
end

-- A looking glass: silver, with two streaks of shine.
local function glass(on: BasePart)
	local cv = canvasOn(on, 60)
	blend(rect(cv, 0.5, 0.5, 1, 1, rgb(170, 184, 198)), 100, rgb(214, 224, 232), rgb(136, 152, 170))
	rect(cv, 0.36, 0.34, 0.09, 0.9, rgb(255, 255, 255), { rot = 32, t = 0.55 })
	rect(cv, 0.5, 0.42, 0.03, 0.8, rgb(255, 255, 255), { rot = 32, t = 0.6 })
	varnish(cv, 0.3)
end

-- A switched-off screen: black glass with a faint slanted reflection.
local function screen(on: BasePart)
	local cv = canvasOn(on, 50)
	-- (not black: a dead screen still has a blue-grey shine a torch picks out across a room)
	blend(rect(cv, 0.5, 0.5, 1, 1, rgb(30, 34, 46)), 60, rgb(70, 80, 108), rgb(20, 22, 30))
	rect(cv, 0.3, 0.4, 0.12, 1.6, rgb(255, 255, 255), { rot = 28, t = 0.84 })
	rect(cv, 0.42, 0.4, 0.04, 1.6, rgb(255, 255, 255), { rot = 28, t = 0.88 })
end

-- A picture frame standing upright, w wide and h tall over all, its rails fw wide: a board
-- behind (the Handle), the rails, a bead round the outside and one round the opening, a liner,
-- a boss on each corner (`bosses`: 0 none, 1 the corners, 2 the rails' middles and a crest too).
-- Returns the model, its Handle and the canvas in the opening.
--
-- No two faces share a plane: the board sits inside the rails' depth, its back 0.04 short of
-- theirs (flush, the two flickered through each other all over the back), and the beads stand
-- in from the rails' edges instead of ending on them.
local function framed(
	w: number,
	h: number,
	fw: number,
	gold: Color3,
	bead: Color3,
	liner: Color3,
	mat: Enum.Material,
	bosses: number
): (Model, Part, Part)
	local m = Instance.new("Model")
	local D = 0.22
	local sheen = if mat == METAL then 0.12 else 0
	-- (the board: its rim is buried in the rails, its back shows 0.04 inside theirs)
	local board = rgb(64, 48, 36)
	local handle = box(m, w - 0.06, h - 0.06, 0.04, 0, h / 2, 0.05, board, WOOD)
	for _, s in { -1, 1 } do
		box(m, w, fw, D, 0, h / 2 + s * (h / 2 - fw / 2), 0, gold, mat, { rf = sheen })
		box(m, fw, h - 2 * fw, D, s * (w / 2 - fw / 2), h / 2, 0, gold, mat, { rf = sheen })
		-- (the bead round the outside, standing proud, 0.02 in from the rails' edge)
		box(m, w - 0.04, 0.05, 0.06, 0, h / 2 + s * (h / 2 - 0.045), -D / 2 - 0.02, bead, mat, { rf = sheen * 2 })
		box(m, 0.05, h - 0.14, 0.06, s * (w / 2 - 0.045), h / 2, -D / 2 - 0.02, bead, mat, { rf = sheen * 2 })
		-- (the bead round the opening, lapping 0.02 over its edge, and the liner set back inside it)
		box(m, w - 2 * fw + 0.04, 0.04, 0.05, 0, h / 2 + s * (h / 2 - fw), -D / 2 - 0.01, bead, mat, {
			rf = sheen * 2,
		})
		box(m, 0.04, h - 2 * fw - 0.04, 0.05, s * (w / 2 - fw), h / 2, -D / 2 - 0.01, bead, mat, { rf = sheen * 2 })
		box(m, w - 2 * fw, 0.06, 0.1, 0, h / 2 + s * (h / 2 - fw - 0.03), -0.03, liner)
		box(m, 0.06, h - 2 * fw - 0.12, 0.1, s * (w / 2 - fw - 0.03), h / 2, -0.03, liner)
	end
	-- The back, inside the recess: a hanging wire between two screw eyes, and the dealer's label.
	local brass = rgb(150, 124, 70)
	local wy, wx = h * 0.7, w / 2 - fw - 0.14
	for _, s in { -1, 1 } do
		zcyl(m, 0.03, 0.06, s * wx, wy, 0.082, brass, METAL, 0.1)
		Kit.rod(m, Vector3.new(s * wx, wy, 0.092), Vector3.new(0, wy + 0.1, 0.092), 0.016, rgb(96, 92, 86), METAL)
	end
	box(m, math.min(0.6, w * 0.3), 0.3, 0.03, 0, h * 0.34, 0.075, rgb(214, 204, 178))
	local z = -D / 2 - 0.035 -- (a boss's face stands 0.025 in front of the beads')
	if bosses >= 1 then
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				local x, y = sx * (w / 2 - fw / 2), h / 2 + sy * (h / 2 - fw / 2)
				zcyl(m, 0.08, fw * 1.25, x, y, z, gold, mat, sheen)
				ball(m, fw * 0.62, x, y, z - 0.02, bead, mat, sheen * 2)
			end
		end
	end
	if bosses >= 2 then
		for _, s in { -1, 1 } do
			local y = h / 2 + s * (h / 2 - fw / 2)
			zcyl(m, 0.08, fw * 1.05, 0, y, z, gold, mat, sheen)
			ball(m, fw * 0.5, 0, y, z - 0.02, bead, mat, sheen * 2)
			for _, t in { -1, 1 } do
				ball(m, fw * 0.36, t * fw * 0.8, y, z, bead, mat, sheen * 2)
			end
			local x = s * (w / 2 - fw / 2)
			zcyl(m, 0.08, fw * 1.05, x, h / 2, z, gold, mat, sheen)
			ball(m, fw * 0.5, x, h / 2, z - 0.02, bead, mat, sheen * 2)
			for _, t in { -1, 1 } do
				ball(m, fw * 0.36, x, h / 2 + t * fw * 0.8, z, bead, mat, sheen * 2)
			end
		end
	end
	local inner = box(m, w - 2 * fw - 0.1, h - 2 * fw - 0.1, 0.03, 0, h / 2, 0.01, rgb(60, 56, 50))
	inner.CastShadow = false
	m.WorldPivot = CFrame.identity
	return m, handle, inner
end

-- The crest over a mirror: a scrolled shield on the top rail.
local function crest(m: Model, y: number, gold: Color3, bead: Color3)
	zcyl(m, 0.1, 0.62, 0, y + 0.1, 0, gold, METAL, 0.12)
	ball(m, 0.26, 0, y + 0.14, -0.08, bead, METAL, 0.24)
	for _, s in { -1, 1 } do
		zcyl(m, 0.1, 0.34, s * 0.4, y - 0.02, 0, gold, METAL, 0.12)
		ball(m, 0.14, s * 0.4, y - 0.02, -0.07, bead, METAL, 0.24)
	end
end

-- A flat screen on a stand: w wide, its screen sh tall with its foot of height `leg` under it.
-- `round`: a round foot (a monitor's), else a long flat one (a television's).
local function flatScreen(w: number, sh: number, leg: number, round: boolean): (Model, Part)
	local m = Instance.new("Model")
	local case = rgb(26, 26, 30)
	local stand = rgb(120, 122, 130)
	local y = leg + sh / 2
	local handle = box(m, w, sh, 0.1, 0, y, 0, case)
	local pane = box(m, w - 0.1, sh - 0.16, 0.03, 0, y + 0.03, -0.055, rgb(30, 34, 46), SMOOTH, { rf = 0.1 })
	pane.CastShadow = false
	screen(pane)
	-- (the strip under the screen, in from the case's edges, and its standby light)
	box(m, w - 0.06, 0.03, 0.04, 0, leg + 0.04, -0.055, rgb(170, 172, 180), METAL, { rf = 0.2 })
	box(m, 0.045, 0.016, 0.04, w / 2 - 0.2, leg + 0.04, -0.078, rgb(255, 60, 50), NEON)
	-- The back: the electronics' hump with its vent slots, a panel of sockets, a rating label and
	-- the mains lead's plug. The hump is a shade off the case and slopes down to it on all four
	-- sides, so from the side the set is a thin panel with a swelling behind it, not a slab.
	local hw, hh = w * 0.62, sh * 0.6
	local hy = y - sh * 0.05
	local hump = rgb(46, 47, 52)
	box(m, hw, hh, 0.12, 0, hy, 0.1, hump)
	for _, s in { -1, 1 } do
		box(m, hw, 0.156, 0.02, 0, hy + s * (hh / 2 + 0.055), 0.098, hump, SMOOTH, { r = V(-s * 45, 0, 0) })
		box(m, 0.156, hh, 0.02, s * (hw / 2 + 0.055), hy, 0.098, hump, SMOOTH, { r = V(0, s * 45, 0) })
	end
	-- (the mains lead hanging from its plug to the floor, and the set's own buttons low on the
	-- back, by its edge)
	local px, py = -hw * 0.36, hy - hh * 0.34
	local lead = rgb(16, 16, 18)
	rod(m, V(px, py, 0.2), V(px, py - 0.22, 0.215), 0.03, lead)
	rod(m, V(px, py - 0.21, 0.215), V(px + 0.04, 0.03, 0.2), 0.03, lead)
	rod(m, V(px + 0.03, 0.03, 0.2), V(px + 0.3, 0.03, 0.14), 0.03, lead)
	for i = 0, 3 do
		box(m, 0.05, 0.03, 0.03, w / 2 - 0.2 - i * 0.085, leg + 0.1, 0.06, rgb(64, 65, 72))
	end
	for i = 0, 4 do
		box(m, hw * 0.5, 0.025, 0.04, -hw * 0.18, hy + hh * 0.36 - i * 0.07, 0.162, rgb(12, 12, 14))
	end
	box(m, 0.34, 0.24, 0.04, hw * 0.3, hy - hh * 0.2, 0.162, rgb(92, 94, 100), METAL)
	for i = 0, 2 do
		box(m, 0.07, 0.04, 0.04, hw * 0.3 - 0.1 + i * 0.1, hy - hh * 0.2 + 0.05, 0.182, rgb(14, 14, 16))
		zcyl(m, 0.04, 0.045, hw * 0.3 - 0.1 + i * 0.1, hy - hh * 0.2 - 0.05, 0.182, rgb(196, 160, 60), METAL)
	end
	box(m, 0.3, 0.16, 0.04, hw * 0.3, hy + hh * 0.26, 0.162, rgb(206, 206, 200))
	box(m, 0.12, 0.09, 0.07, -hw * 0.36, hy - hh * 0.34, 0.185, rgb(20, 20, 22))
	if round then
		-- (a monitor's stand: the neck with the hole its leads go through, the hinge it tilts
		-- on, a round foot with a raised middle)
		box(m, 0.22, leg + sh * 0.3, 0.1, 0, (leg + sh * 0.3) / 2, 0.14, stand, METAL)
		zcyl(m, 0.104, 0.1, 0, leg * 0.62, 0.14, rgb(22, 22, 26))
		box(m, 0.32, 0.12, 0.12, 0, leg + sh * 0.3, 0.17, rgb(84, 86, 94), METAL, { sh = "Cyl" })
		ycyl(m, 0.05, 0.95, 0, 0.025, 0.1, stand, METAL)
		ycyl(m, 0.03, 0.5, 0, 0.062, 0.1, rgb(98, 100, 108), METAL)
	else
		-- (a television's feet: under each end a bracket and two splayed legs, a rubber pad
		-- under each; four mount screws in the hump)
		for _, s in { -1, 1 } do
			local x = s * w * 0.3
			box(m, 0.18, 0.06, 0.14, x, leg - 0.012, 0.02, stand, METAL)
			for _, f in { -1, 1 } do
				rod(m, V(x, leg + 0.04, 0.02), V(x + s * 0.06, 0.04, f * 0.265), 0.07, stand, METAL)
				ycyl(m, 0.03, 0.1, x + s * 0.06, 0.015, f * 0.265, rgb(20, 20, 22))
				zcyl(m, 0.03, 0.05, s * 0.12, hy - 0.02 + f * 0.1, 0.168, rgb(150, 152, 160), METAL)
			end
		end
	end
	m.WorldPivot = CFrame.identity
	return m, handle
end

local GOLD = rgb(206, 170, 88)
local BRIGHT = rgb(232, 200, 112)

builds.TV = function()
	return flatScreen(3.2, 1.86, 0.3, false)
end

builds.Monitor = function()
	return flatScreen(2.6, 1.5, 0.42, true)
end

-- The oil painting: a landscape in a gilt frame.
builds.Painting = function()
	local m, handle, inner = framed(2.7, 2.0, 0.24, rgb(188, 148, 72), BRIGHT, rgb(226, 214, 186), METAL, 1)
	landscape(inner)
	return m, handle
end

-- The mansion's fine art: a still life in a heavy gilt frame.
builds.FineArt = function()
	local m, handle, inner = framed(2.6, 2.9, 0.3, GOLD, BRIGHT, rgb(92, 26, 30), METAL, 2)
	stillLife(inner)
	return m, handle
end

-- The abandoned house's portrait, in dark carved wood.
builds.OldPortrait = function()
	local m, handle, inner = framed(2.1, 2.6, 0.22, rgb(74, 52, 34), rgb(112, 84, 50), rgb(40, 34, 28), WOOD, 1)
	portrait(inner)
	return m, handle
end

-- The gold mirror: a tall glass with a crest.
builds.Mirror = function()
	local m, handle, inner = framed(1.9, 2.7, 0.2, GOLD, BRIGHT, rgb(150, 118, 56), METAL, 1)
	inner.Material = Enum.Material.Glass
	inner.Color = rgb(170, 184, 198)
	glass(inner)
	crest(m, 2.7, GOLD, BRIGHT)
	return m, handle
end

return { builds = builds }
