-- ModuleScript → Server.Nights.Career.Neighborhood.LodgingLooks
-- The fittings of the hotel, the motel and the truck stop (Neighborhood/Hotel, Motel, TruckStop;
-- 2026-12-18, the owner: "some nice assets for them that aren't just simple shapes", "ensure
-- they're breakable", "ensure the assets are quality though"). Fine builds from parts, with the
-- small true details of the real thing, by PropLooks' rules: one Model a piece (attr PropLook),
-- its PrimaryPart the body, nothing invisible in it and no tag on it, so Career/Demolish takes
-- each as one rigid piece; a piece is 18 studs across at the most.
--   • A piece is built by `build(m, cf) -> body` into the Model `m`, its base centre on `cf`,
--     its front -Z. `L.piece` makes one where it stands; `L.stamp` builds a kind once (off the
--     map, on the origin) and sets down a clone for every other: a hotel has thirteen minibars.
--     The cache is the caller's, one a build: nothing is kept here between builds.
--   • Signs: a word on a sign is a SurfaceGui on its face (as the bank's), each of the three
--     places under a name made up for this town; what glows is a part named "LightBox" (a day
--     brawl dulls it) and holds no Light.
-- Nothing here is loot, and nothing here draws the building's dice (Parts.own where a piece
-- wants its own).

local Parts = require(script.Parent.Parts)
local PropLooks = require(script.Parent.PropLooks)
local ShopLooks = require(script.Parent.ShopLooks)

local L = {}

local M = Parts.M
local T = PropLooks.tools
local at, dark, pale = T.at, T.dark, T.pale
local solid, trim, rod, post = T.solid, T.trim, T.rod, T.post
local V3 = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = M.SmoothPlastic

local INK = rgb(30, 31, 34)
local STEEL = rgb(150, 152, 154)
local CHROME = rgb(214, 218, 222)
local BRASS = rgb(196, 160, 84)
local WHITE = rgb(236, 234, 228)
local GLASS = rgb(190, 214, 226)
local RUBBER = rgb(24, 24, 26)
L.BRASS = BRASS
L.INK = INK
L.STEEL = STEEL
L.CHROME = CHROME

export type Build = (m: Model, cf: CFrame) -> BasePart
export type Cache = { [string]: Model }

-- Tools ------------------------------------------------------------------------------------------------

-- A Model for one piece, where it stands.
function L.piece(name: string, parent: Instance, cf: CFrame, build: Build): Model
	local m = Parts.model(name, parent)
	m:SetAttribute("PropLook", "build")
	m.PrimaryPart = build(m, cf)
	return m
end

-- The piece `key` set down on `cf`: built once on the origin, cloned for each.
function L.stamp(cache: Cache, key: string, name: string, parent: Instance, cf: CFrame, build: Build): Model
	local tpl = cache[key]
	if not tpl then
		tpl = Instance.new("Model")
		tpl.Name = name
		tpl:SetAttribute("PropLook", "build")
		local body = build(tpl, CFrame.identity)
		body.PivotOffset = body.CFrame:Inverse() -- (the piece's pivot: its base centre)
		tpl.PrimaryPart = body
		cache[key] = tpl
	end
	local m = tpl:Clone()
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- Where to cut a..b so that no piece is longer than `max`: the cuts, ends included.
function L.cuts(a: number, b: number, max: number): { number }
	local n = math.max(1, math.ceil((b - a) / max - 1e-6))
	local out = {}
	for i = 0, n do
		table.insert(out, a + (b - a) * i / n)
	end
	return out
end

-- Walls in panels (Career/Demolish: a piece longer than 24 studs only goes from close): every
-- part of `folder` named one of `names` that is longer than `max` along the ground is cut into
-- equal lengths no longer than it, each a copy of the whole. For a builder's walls after the
-- last of them is up and before anything is hung on them by name.
function L.panels(folder: Instance, names: { string }, max: number)
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") and table.find(names, p.Name) then
			local size = p.Size
			local alongX = size.X >= size.Z
			local len = if alongX then size.X else size.Z
			if len > max then
				local n = math.ceil(len / max - 1e-6)
				local each = len / n
				for i = 1, n do
					local q = p:Clone()
					local off = -len / 2 + (i - 0.5) * each
					q.Size = if alongX then V3(each, size.Y, size.Z) else V3(size.X, size.Y, each)
					q.CFrame = p.CFrame * (if alongX then CFrame.new(off, 0, 0) else CFrame.new(0, 0, off))
					q.Parent = folder
				end
				p:Destroy()
			end
		end
	end
end

local function ball(m: Instance, cf: CFrame, d: number, color: Color3, material: Enum.Material, name: string): Part
	return Parts.deco(m, V3(d, d, d), cf, color, material, { Name = name, Shape = Enum.PartType.Ball })
end

-- A word on a part's face (the bank's way): lit by itself, never by the room.
function L.lettering(on: BasePart, face: Enum.NormalId, text: string, color: Color3, font: Enum.Font?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0
	gui.Parent = on
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = font or Enum.Font.GothamBold
	label.TextColor3 = color
	label.Parent = gui
	return label
end

-- A sign `w` by `h`, `cf` its middle, its face -Z (`o.both`: +Z too): a dark cabinet `o.t`
-- through in a metal frame, the word on its face in `o.color`, and a tube of neon round the
-- face a little in from its edge (`o.tube`; parts named "LightBox").
function L.sign(parent: Instance, cf: CFrame, w: number, h: number, text: string, o: { [string]: any }): Model
	local t: number = o.t or 0.5
	local tube: Color3 = o.tube or o.color
	return L.piece("Sign", parent, cf, function(m, c)
		local body = solid(m, c, 0, 0, 0, w, h, t, o.ground or rgb(26, 28, 34), SMOOTH, "SignCabinet")
		for _, y in { -(h / 2 + 0.06), h / 2 + 0.06 } do
			trim(m, c, 0, y, 0, w + 0.24, 0.12, t + 0.1, o.frame or STEEL, M.Metal, "Frame")
		end
		for _, x in { -(w / 2 + 0.06), w / 2 + 0.06 } do
			trim(m, c, x, 0, 0, 0.12, h, t + 0.1, o.frame or STEEL, M.Metal, "Frame")
		end
		for _, s in if o.both then { -1, 1 } else { -1 } do
			local face = Parts.deco(m, V3(w - 0.5, h - 0.5, 0.04), at(c, 0, 0, s * (t / 2 + 0.02)), INK, SMOOTH, {
				Name = "Face",
			})
			L.lettering(face, if s < 0 then Enum.NormalId.Front else Enum.NormalId.Back, text, o.color, o.font)
			local z = s * (t / 2 + 0.07)
			for _, y in { -(h / 2 - 0.16), h / 2 - 0.16 } do
				rod(m, at(c, 0, y, z), 0.09, w - 0.3, "x", tube, M.Neon, "LightBox")
			end
			for _, x in { -(w / 2 - 0.16), w / 2 - 0.16 } do
				rod(m, at(c, x, 0, z), 0.09, h - 0.3, "y", tube, M.Neon, "LightBox")
			end
		end
		return body
	end)
end

-- A railing from `a` to `b` (world, on the floor), 3.5 high: posts with a foot and a cap, a
-- round top rail and three bars under it. One Model a span of 14 studs at the most; the rails
-- and the posts collide.
function L.railing(parent: Instance, a: Vector3, b: Vector3, color: Color3)
	local len = (b - a).Magnitude
	if len < 0.5 then
		return
	end
	local n = math.max(1, math.ceil(len / 14))
	local dir = (b - a) / len
	for i = 1, n do
		local p0 = a + dir * (len * (i - 1) / n)
		local p1 = a + dir * (len * i / n)
		local mid = (p0 + p1) / 2
		local span = (p1 - p0).Magnitude
		-- (the span's frame: x along it)
		local cf = CFrame.fromMatrix(mid, dir, Vector3.yAxis)
		L.piece("Railing", parent, cf, function(m, c)
			local top = rod(m, at(c, 0, 3.45, 0), 0.26, span, "x", color, M.Metal, "Rail")
			top.CanCollide = true
			top.CanQuery = true
			for _, y in { 0.5, 1.45, 2.4 } do
				local bar = trim(m, c, 0, y, 0, span, 0.12, 0.12, color, M.Metal, "Bar")
				bar.CanCollide = true
				bar.CanQuery = true
			end
			local posts = math.max(2, math.ceil(span / 4.7) + 1)
			for k = 1, posts do
				local x = -span / 2 + (k - 1) * span / (posts - 1)
				-- (the end posts are shared with the next span: half of each stands in this one)
				solid(m, c, x, 1.72, 0, 0.2, 3.44, 0.2, color, M.Metal, "Post")
				trim(m, c, x, 0.05, 0, 0.44, 0.1, 0.44, dark(color, 0.2), M.Metal, "Foot")
			end
			return top
		end)
	end
end

-- Rooms ------------------------------------------------------------------------------------------------

-- A flat television `w` wide standing on `cf` (a dresser's top), its screen to -Z: a thin shell,
-- the dark glass, a chin with the standby lamp, a neck and a wide foot.
function L.tv(w: number): Build
	return function(m, cf)
		local h = w * 0.56
		local body = trim(m, cf, 0, 0.5 + h / 2, 0, w, h, 0.14, INK, SMOOTH, "Television")
		trim(m, cf, 0, 0.5 + h / 2 + 0.03, -0.075, w - 0.12, h - 0.18, 0.02, rgb(14, 16, 20), M.Glass, "Screen")
		trim(m, cf, 0, 0.56, -0.08, w - 0.12, 0.1, 0.02, dark(STEEL, 0.5), SMOOTH, "Chin")
		trim(m, cf, w / 2 - 0.3, 0.56, -0.095, 0.06, 0.04, 0.01, rgb(220, 60, 50), M.Neon, "Standby")
		trim(m, cf, 0, 0.3, 0.06, 0.5, 0.44, 0.1, INK, SMOOTH, "Neck")
		trim(m, cf, 0, 0.04, 0.02, w * 0.5, 0.08, 0.7, INK, SMOOTH, "Foot")
		trim(m, cf, 0, 0.5 + h * 0.4, 0.12, w * 0.5, h * 0.5, 0.12, dark(INK, 0.2), SMOOTH, "Back")
		return body
	end
end

-- A minibar: a small fridge cabinet 2 wide, 1.8 deep and 2.6 high, its door to -Z with a bar
-- handle, hinges and a kick grille; on its top a tray with two glasses and two bottles of
-- water. The cabinet collides.
function L.minibar(wood: Color3): Build
	return function(m, cf)
		local body = solid(m, cf, 0, 1.3, 0.05, 2, 2.6, 1.7, wood, M.Wood, "Minibar")
		trim(m, cf, 0, 1.42, -0.82, 1.84, 2.2, 0.06, dark(wood, 0.12), M.Wood, "Door")
		trim(m, cf, 0, 1.42, -0.855, 1.5, 1.86, 0.02, pale(wood, 0.06), M.Wood, "Field")
		rod(m, at(cf, 0.74, 1.6, -0.92), 0.08, 1.1, "y", CHROME, M.Metal, "Handle")
		for _, y in { 1.1, 2.1 } do
			trim(m, cf, 0.74, y, -0.88, 0.1, 0.08, 0.1, CHROME, M.Metal, "Stud")
		end
		for _, y in { 0.6, 2.24 } do
			trim(m, cf, -0.9, y, -0.86, 0.1, 0.3, 0.06, STEEL, M.Metal, "Hinge")
		end
		trim(m, cf, 0, 0.14, -0.82, 1.84, 0.26, 0.04, INK, SMOOTH, "Kick")
		for i = 1, 5 do
			trim(m, cf, -0.75 + i * 0.25, 0.14, -0.845, 0.12, 0.16, 0.01, dark(STEEL, 0.4), M.Metal, "Louvre")
		end
		trim(m, cf, 0, 2.63, 0.05, 2.08, 0.06, 1.78, dark(wood, 0.25), M.Wood, "Top")
		-- the tray
		trim(m, cf, -0.2, 2.68, 0, 1.3, 0.04, 0.9, CHROME, M.Metal, "Tray")
		for _, x in { -0.62, -0.3 } do
			local g = rod(m, at(cf, x, 2.88, -0.18), 0.22, 0.36, "y", GLASS, M.Glass, "Glass")
			g.Transparency = 0.55
		end
		for _, x in { 0.02, 0.26 } do
			local bottle = rod(m, at(cf, x, 2.98, 0.14), 0.2, 0.56, "y", rgb(150, 200, 226), M.Glass, "Water")
			bottle.Transparency = 0.35
			rod(m, at(cf, x, 3.32, 0.14), 0.1, 0.14, "y", rgb(60, 110, 190), SMOOTH, "Cap")
		end
		return body
	end
end

-- A suitcase standing on its wheels, 1.9 wide, 2.7 high and 1.1 deep: the two shells with a
-- zip between, corner guards, two straps, the pull handle up on its rails, a grip on the top
-- and four castors. The shell collides.
function L.suitcase(color: Color3): Build
	return function(m, cf)
		local body = solid(m, cf, 0, 1.55, 0, 1.9, 2.5, 1.0, color, SMOOTH, "Suitcase")
		trim(m, cf, 0, 1.55, 0, 1.93, 2.53, 0.06, dark(color, 0.45), SMOOTH, "Zip")
		for _, x in { -0.5, 0.5 } do
			trim(m, cf, x, 1.55, 0, 0.16, 2.54, 1.04, dark(color, 0.25), SMOOTH, "Strap")
			rod(m, at(cf, x * 0.9, 3.25, 0.3), 0.07, 0.9, "y", CHROME, M.Metal, "PullRail")
		end
		trim(m, cf, 0, 3.72, 0.3, 1.1, 0.12, 0.16, INK, SMOOTH, "Pull")
		trim(m, cf, 0, 2.88, -0.1, 0.8, 0.12, 0.2, INK, SMOOTH, "Grip")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				rod(m, at(cf, sx * 0.75, 0.15, sz * 0.36), 0.3, 0.14, "x", RUBBER, SMOOTH, "Castor")
			end
		end
		trim(m, cf, 0.55, 2.1, -0.51, 0.5, 0.3, 0.02, WHITE, SMOOTH, "Tag")
		return body
	end
end

-- A framed picture `w` by `h` on a wall at +Z, `cf` its middle on the wall's face: a moulded
-- frame, a mount, and a plain landscape in three bands under a sun.
function L.picture(w: number, h: number, frame: Color3, sky: Color3): Build
	return function(m, cf)
		local body = trim(m, cf, 0, 0, -0.06, w, h, 0.1, frame, M.Wood, "Picture")
		trim(m, cf, 0, 0, -0.115, w - 0.3, h - 0.3, 0.02, WHITE, SMOOTH, "Mount")
		local iw, ih = w - 0.7, h - 0.7
		trim(m, cf, 0, ih * 0.2, -0.13, iw, ih * 0.6, 0.012, sky, SMOOTH, "Sky")
		trim(m, cf, 0, -ih * 0.17, -0.13, iw, ih * 0.16, 0.014, rgb(86, 110, 96), SMOOTH, "Hills")
		trim(m, cf, 0, -ih * 0.37, -0.13, iw, ih * 0.26, 0.012, rgb(120, 104, 74), SMOOTH, "Ground")
		rod(m, at(cf, iw * 0.24, ih * 0.24, -0.136), ih * 0.2, 0.012, "z", rgb(240, 214, 150), SMOOTH, "Sun")
		for _, y in { -(h / 2 - 0.05), h / 2 - 0.05 } do
			trim(m, cf, 0, y, -0.13, w + 0.06, 0.1, 0.06, pale(frame, 0.12), M.Wood, "Moulding")
		end
		return body
	end
end

-- A through-the-wall air conditioner under a window, 3.4 wide, 1.5 high and 0.8 out from the
-- wall at +Z: the cabinet, a discharge grille along its top, a louvred front, a control flap
-- with two knobs. The cabinet collides.
function L.acUnit(): Build
	return function(m, cf)
		local col = rgb(206, 202, 190)
		local body = solid(m, cf, 0, 0.85, -0.4, 3.4, 1.5, 0.8, col, SMOOTH, "AirConditioner")
		trim(m, cf, 0, 0.05, -0.4, 3.3, 0.1, 0.7, dark(col, 0.35), SMOOTH, "Foot")
		for i = 0, 3 do
			trim(m, cf, -0.5, 0.42 + i * 0.24, -0.81, 2.2, 0.08, 0.02, dark(col, 0.3), SMOOTH, "Louvre")
		end
		for i = 0, 4 do
			trim(m, cf, -1.3 + i * 0.65, 1.605, -0.42, 0.36, 0.02, 0.5, dark(col, 0.5), SMOOTH, "Grille")
		end
		trim(m, cf, 1.2, 0.95, -0.81, 0.8, 1.0, 0.02, pale(col, 0.2), SMOOTH, "Flap")
		for _, y in { 0.75, 1.15 } do
			rod(m, at(cf, 1.2, y, -0.84), 0.2, 0.06, "z", INK, SMOOTH, "Knob")
		end
		return body
	end
end

-- The hotel ----------------------------------------------------------------------------------------------

-- A bellman's luggage cart, 4.6 long (along x) and 2.2 wide: a carpeted deck with a brass rim
-- and rubber bumpers on four castors, a brass hoop at each end joined by a bar with a ball at
-- each hoop's crown, and on the deck two suitcases and a holdall. The deck collides.
function L.bellCart(carpet: Color3): Build
	return function(m, cf)
		local body = solid(m, cf, 0, 0.75, 0, 4.6, 0.3, 2.2, BRASS, M.Metal, "BellCart")
		trim(m, cf, 0, 0.92, 0, 4.3, 0.06, 1.9, carpet, M.Fabric, "Carpet")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				rod(m, at(cf, sx * 1.9, 0.28, sz * 0.8), 0.56, 0.2, "z", RUBBER, SMOOTH, "Castor")
				rod(m, at(cf, sx * 1.9, 0.28, sz * 0.8), 0.24, 0.24, "z", CHROME, M.Metal, "Hub")
				trim(m, cf, sx * 1.9, 0.52, sz * 0.8, 0.2, 0.2, 0.3, BRASS, M.Metal, "Fork")
			end
			trim(m, cf, sx * 2.34, 0.75, 0, 0.1, 0.34, 2.0, RUBBER, SMOOTH, "Bumper")
			-- the hoop: two uprights, a curve of five short lengths, a ball on its crown
			for _, sz in { -1, 1 } do
				rod(m, at(cf, sx * 2.1, 3.0, sz * 0.95), 0.16, 4.2, "y", BRASS, M.Metal, "Upright")
			end
			local r, cy = 0.95, 5.1
			for k = 0, 4 do
				local a0, a1 = math.rad(k * 36), math.rad((k + 1) * 36)
				local p0 = cf * V3(sx * 2.1, cy + math.sin(a0) * r, math.cos(a0) * r)
				local p1 = cf * V3(sx * 2.1, cy + math.sin(a1) * r, math.cos(a1) * r)
				Parts.beam(m, p0, p1, 0.16, 0.16, BRASS, M.Metal, {
					Name = "Hoop",
					CanCollide = false,
					CanQuery = false,
					CanTouch = false,
					CastShadow = false,
				})
			end
			ball(m, at(cf, sx * 2.1, cy + r + 0.16, 0), 0.34, BRASS, M.Metal, "Finial")
		end
		rod(m, at(cf, 0, 6.05, 0), 0.16, 4.2, "x", BRASS, M.Metal, "TopBar")
		for i = 1, 4 do
			rod(m, at(cf, -2.1 + i * 0.84, 5.86, 0), 0.05, 0.3, "y", BRASS, M.Metal, "Hook")
		end
		-- the luggage
		local tan, navy, green = rgb(150, 110, 70), rgb(40, 52, 84), rgb(50, 84, 66)
		trim(m, cf, -0.9, 1.5, 0, 2.2, 1.1, 1.5, tan, SMOOTH, "Case")
		trim(m, cf, -0.9, 1.5, 0, 2.23, 0.1, 1.53, dark(tan, 0.4), SMOOTH, "CaseSeam")
		trim(m, cf, -0.9, 1.5, -0.78, 0.6, 0.16, 0.08, dark(tan, 0.5), SMOOTH, "CaseGrip")
		trim(m, cf, -0.8, 2.42, 0.05, 1.8, 0.7, 1.3, navy, SMOOTH, "Case")
		trim(m, cf, -0.8, 2.42, 0.05, 1.83, 0.08, 1.33, dark(navy, 0.4), SMOOTH, "CaseSeam")
		rod(m, at(cf, 1.15, 1.52, 0), 1.1, 1.6, "z", green, M.Fabric, "Holdall")
		for _, sz in { -0.5, 0.5 } do
			trim(m, cf, 1.15, 1.56, sz, 1.14, 1.14, 0.08, dark(green, 0.4), M.Fabric, "HoldallStrap")
		end
		return body
	end
end

-- A lift's landing doors (a look only: they never open), in an opening `w` wide and `h` high
-- on a wall at +Z: a steel architrave, two brushed leaves with the seam between and a kick
-- band, a sill, the call plate at the right with its two buttons, and over the doors the
-- indicator: a dark glass with a row of lamps, one lit.
function L.lift(w: number, h: number, lit: number): Build
	return function(m, cf)
		local body = solid(m, cf, 0, h / 2, -0.12, w, h, 0.24, rgb(176, 180, 184), M.Metal, "LiftDoors")
		trim(m, cf, 0, h / 2, -0.245, 0.05, h, 0.02, dark(STEEL, 0.5), SMOOTH, "Seam")
		for _, s in { -1, 1 } do
			trim(m, cf, s * w / 4, 0.6, -0.25, w / 2 - 0.2, 1.0, 0.02, dark(STEEL, 0.15), M.Metal, "Kick")
			trim(m, cf, s * w / 4, h * 0.55, -0.25, w / 2 - 0.5, h * 0.5, 0.012, pale(STEEL, 0.25), M.Metal, "Field")
			trim(m, cf, s * (w / 2 + 0.25), h / 2, -0.2, 0.5, h + 0.5, 0.44, STEEL, M.Metal, "Architrave")
		end
		trim(m, cf, 0, h + 0.25, -0.2, w + 1.0, 0.5, 0.44, STEEL, M.Metal, "Architrave")
		trim(m, cf, 0, 0.03, -0.3, w, 0.06, 0.4, dark(STEEL, 0.3), M.Metal, "Sill")
		-- the indicator
		trim(m, cf, 0, h + 1.05, -0.06, 2.6, 0.7, 0.12, INK, SMOOTH, "Indicator")
		for i = 1, 3 do
			local on = i == lit
			trim(
				m,
				cf,
				-1.2 + i * 0.6,
				h + 1.05,
				-0.13,
				0.3,
				0.3,
				0.02,
				if on then rgb(255, 196, 96) else rgb(70, 66, 60),
				if on then M.Neon else SMOOTH,
				if on then "LightBox" else "Lamp"
			)
		end
		-- the call plate
		local px = w / 2 + 1.1
		trim(m, cf, px, 3.7, -0.03, 0.5, 1.1, 0.06, CHROME, M.Metal, "CallPlate")
		for i, y in { 3.95, 3.45 } do
			rod(m, at(cf, px, y, -0.07), 0.24, 0.05, "z", if i == 1 then rgb(240, 236, 220) else INK, SMOOTH, "Button")
		end
		return body
	end
end

-- A revolving door (a look only: the leaves either side of it are the way in), `dia` across and
-- `h` high, `cf` under its middle: a floor ring and a mat, a round head with a brass band, the
-- drum's curved glass in eight flats (the quarter toward the street and the one toward the
-- hall left open), the centre post and four glass wings with brass rails and push bars. The
-- wings and the drum collide.
function L.revolving(dia: number, h: number): Build
	return function(m, cf)
		local r = dia / 2
		local body = post(m, at(cf, 0, h + 0.4, 0), dia + 0.5, 0.8, rgb(52, 46, 40), M.Metal, "RevolvingHead")
		rod(m, at(cf, 0, h + 0.04, 0), dia + 0.6, 0.12, "y", BRASS, M.Metal, "HeadBand")
		rod(m, at(cf, 0, h + 0.84, 0), dia + 0.2, 0.1, "y", BRASS, M.Metal, "HeadBand")
		rod(m, at(cf, 0, 0.03, 0), dia + 0.4, 0.06, "y", rgb(60, 58, 56), M.Metal, "FloorRing")
		rod(m, at(cf, 0, 0.07, 0), dia - 0.3, 0.04, "y", rgb(72, 40, 36), M.Fabric, "Mat")
		post(m, at(cf, 0, h / 2, 0), 0.4, h, BRASS, M.Metal, "CentrePost")
		-- the wings, turned a little off the square as a door left mid-turn
		for i = 0, 3 do
			local w = cf * CFrame.Angles(0, math.rad(22 + i * 90), 0)
			local pane = solid(m, w, r / 2, h / 2, 0, r - 0.3, h - 0.5, 0.1, GLASS, M.Glass, "Wing")
			pane.Transparency = 0.6
			pane.CastShadow = false
			for _, y in { 0.2, h - 0.2 } do
				trim(m, w, r / 2, y, 0, r - 0.2, 0.4, 0.16, BRASS, M.Metal, "WingRail")
			end
			trim(m, w, r - 0.2, h / 2, 0, 0.14, h - 0.1, 0.18, BRASS, M.Metal, "WingStile")
			rod(m, at(w, r / 2, 3.4, -0.16), 0.1, r - 0.9, "x", BRASS, M.Metal, "PushBar")
		end
		-- the drum: the two side quarters, three flats each
		for _, side in { -1, 1 } do
			for k = -1, 1 do
				local a = math.rad(side * 90 + k * 30)
				local c = cf * CFrame.Angles(0, a, 0)
				local flat = solid(m, c, 0, h / 2, -r, 2 * r * math.tan(math.rad(15)), h, 0.12, GLASS, M.Glass, "Drum")
				flat.Transparency = 0.6
				flat.CastShadow = false
				trim(m, c, 0, 0.25, -r - 0.02, 2 * r * math.tan(math.rad(15)), 0.5, 0.16, BRASS, M.Metal, "DrumKick")
			end
			for _, e in { -45, 45 } do
				local c = cf * CFrame.Angles(0, math.rad(side * 90 + e), 0)
				trim(m, c, 0, h / 2, -r, 0.22, h, 0.22, BRASS, M.Metal, "DrumPost")
			end
		end
		return body
	end
end

-- The rack behind a reception desk, `w` wide and `h` high on a wall at +Z, `cf` its foot's
-- middle on the wall's face: a framed board of pigeonholes, in each a key on a brass fob or a
-- folded note, some empty; a clock in the middle of its cornice.
function L.keyRack(w: number, h: number, wood: Color3): Build
	return function(m, cf)
		local body = trim(m, cf, 0, h / 2, -0.08, w, h, 0.16, dark(wood, 0.2), M.Wood, "KeyRack")
		trim(m, cf, 0, h + 0.1, -0.2, w + 0.3, 0.2, 0.46, wood, M.Wood, "Cornice")
		trim(m, cf, 0, 0.06, -0.2, w + 0.2, 0.12, 0.42, wood, M.Wood, "Base")
		local cols, rows = math.max(2, math.floor(w / 0.8)), math.max(2, math.floor(h / 0.8))
		local cw, rh = w / cols, h / rows
		for i = 0, cols do
			trim(m, cf, -w / 2 + i * cw, h / 2, -0.26, 0.06, h, 0.3, wood, M.Wood, "Divider")
		end
		for j = 1, rows - 1 do
			trim(m, cf, 0, j * rh, -0.26, w, 0.06, 0.3, wood, M.Wood, "Shelf")
		end
		local r = Parts.own(cf)
		for i = 1, cols do
			for j = 1, rows do
				local x, y = -w / 2 + (i - 0.5) * cw, (j - 1) * rh + 0.04
				local roll = r:NextNumber()
				if roll < 0.55 then
					trim(m, cf, x, y + 0.1, -0.3, 0.2, 0.2, 0.05, BRASS, M.Metal, "Fob")
					rod(m, at(cf, x + 0.06, y + 0.26, -0.3), 0.05, 0.3, "y", STEEL, M.Metal, "Key")
				elseif roll < 0.72 then
					trim(m, cf, x, y + 0.12, -0.24, cw * 0.6, 0.02, 0.26, WHITE, SMOOTH, "Note")
				end
			end
		end
		rod(m, at(cf, 0, h + 0.75, -0.14), 1.0, 0.12, "z", BRASS, M.Metal, "Clock")
		rod(m, at(cf, 0, h + 0.75, -0.2), 0.84, 0.02, "z", WHITE, SMOOTH, "ClockFace")
		trim(m, cf, 0, h + 0.9, -0.22, 0.04, 0.32, 0.012, INK, SMOOTH, "Hand")
		trim(m, cf, 0.12, h + 0.75, -0.22, 0.24, 0.04, 0.012, INK, SMOOTH, "Hand")
		return body
	end
end

-- The shelves behind a bar, `w` wide on a wall at +Z: a low cabinet with doors and a steel
-- top, a mirror in a wooden frame over it and three glass shelves of bottles of soft drinks,
-- syrups and upturned glasses, a lit strip under the cornice. Nothing stronger than lemonade.
-- The cabinet collides.
function L.backBar(w: number, wood: Color3): Build
	return function(m, cf)
		local body = solid(m, cf, 0, 1.6, -0.75, w, 3.2, 1.5, wood, M.Wood, "BackBar")
		trim(m, cf, 0, 3.26, -0.78, w + 0.1, 0.12, 1.62, STEEL, M.Metal, "Top")
		trim(m, cf, 0, 0.16, -1.48, w, 0.32, 0.04, INK, SMOOTH, "Kick")
		local n = math.max(2, math.floor(w / 1.6))
		for i = 1, n do
			local x = -w / 2 + (i - 0.5) * w / n
			trim(m, cf, x, 1.75, -1.515, w / n - 0.2, 2.5, 0.03, pale(wood, 0.08), M.Wood, "Door")
			rod(m, at(cf, x + w / n / 2 - 0.26, 1.9, -1.56), 0.08, 0.5, "y", BRASS, M.Metal, "Pull")
		end
		trim(m, cf, 0, 6.2, -0.03, w - 0.4, 5.2, 0.04, rgb(170, 184, 190), M.Glass, "Mirror")
		for _, x in { -(w / 2 - 0.1), w / 2 - 0.1 } do
			trim(m, cf, x, 6.2, -0.2, 0.2, 5.6, 0.4, wood, M.Wood, "Stile")
		end
		trim(m, cf, 0, 9.1, -0.3, w + 0.3, 0.4, 0.7, wood, M.Wood, "Cornice")
		trim(m, cf, 0, 8.86, -0.4, w - 0.6, 0.06, 0.12, rgb(255, 222, 170), M.Neon, "Light")
		local r = Parts.own(cf)
		local drinks = { rgb(212, 150, 60), rgb(170, 60, 60), rgb(90, 150, 80), rgb(226, 206, 120), rgb(110, 70, 130) }
		for j, y in { 4.4, 5.9, 7.4 } do
			local shelf = trim(m, cf, 0, y, -0.42, w - 0.5, 0.06, 0.76, GLASS, M.Glass, "Shelf")
			shelf.Transparency = 0.45
			for _, x in { -(w / 2 - 0.5), 0, w / 2 - 0.5 } do
				trim(m, cf, x, y - 0.1, -0.2, 0.06, 0.14, 0.36, BRASS, M.Metal, "Bracket")
			end
			if j < 3 then
				ShopLooks.goods(m, at(cf, 0, y + 0.03, -0.44), w - 0.9, "bottles", drinks[r:NextInteger(1, #drinks)], r)
			else
				for k = 0, math.floor((w - 1.2) / 0.5) do
					local g = rod(
						m,
						at(cf, -w / 2 + 0.6 + k * 0.5, y + 0.25, -0.44),
						0.3,
						0.44,
						"y",
						GLASS,
						M.Glass,
						"Tumbler"
					)
					g.Transparency = 0.5
				end
			end
		end
		return body
	end
end

-- A bar stool: a round buttoned seat on a brass column, a foot ring, a weighted base. The seat
-- and the column collide.
function L.stool(seat: Color3): Build
	return function(m, cf)
		local body = post(m, at(cf, 0, 2.7, 0), 1.3, 0.36, seat, SMOOTH, "Stool")
		rod(m, at(cf, 0, 2.5, 0), 1.36, 0.1, "y", dark(seat, 0.35), SMOOTH, "SeatBand")
		rod(m, at(cf, 0, 2.9, 0), 0.14, 0.04, "y", BRASS, M.Metal, "Button")
		post(m, at(cf, 0, 1.3, 0), 0.24, 2.4, BRASS, M.Metal, "Column")
		rod(m, at(cf, 0, 1.0, 0), 1.2, 0.07, "y", BRASS, M.Metal, "FootRing")
		rod(m, at(cf, 0, 0.06, 0), 1.3, 0.12, "y", BRASS, M.Metal, "Base")
		rod(m, at(cf, 0, 0.16, 0), 0.7, 0.1, "y", BRASS, M.Metal, "Base")
		return body
	end
end

-- A lounge table `dia` across, its top 2.1 up: a marble top with a brass edge on a turned
-- stem and a round foot; a little lamp and a menu card on it. The top and the stem collide.
function L.loungeTable(dia: number): Build
	return function(m, cf)
		local body = post(m, at(cf, 0, 2.02, 0), dia, 0.16, rgb(226, 222, 214), M.Marble, "LoungeTable")
		rod(m, at(cf, 0, 2.02, 0), dia + 0.08, 0.1, "y", BRASS, M.Metal, "Edge")
		post(m, at(cf, 0, 1.02, 0), 0.3, 1.84, BRASS, M.Metal, "Stem")
		rod(m, at(cf, 0, 0.06, 0), dia * 0.6, 0.12, "y", BRASS, M.Metal, "Foot")
		rod(m, at(cf, 0.3, 2.25, 0.1), 0.16, 0.3, "y", BRASS, M.Metal, "LampStem")
		rod(m, at(cf, 0.3, 2.52, 0.1), 0.4, 0.26, "y", rgb(255, 226, 176), M.Neon, "Light")
		trim(
			m,
			at(cf, -0.35, 2.32, -0.1) * CFrame.Angles(math.rad(-12), math.rad(20), 0),
			0,
			0,
			0,
			0.4,
			0.44,
			0.03,
			WHITE,
			SMOOTH,
			"Card"
		)
		return body
	end
end

-- A steel luggage rack `w` long (along x), 2.4 deep and 6 high against a wall at +Z: four
-- uprights, two slatted decks, and on them the bags the hotel is keeping: cases on end and
-- flat, a holdall, a hat box. The decks collide. `spots`: where loot may stand on the low
-- deck (two, at its ends).
function L.luggageRack(w: number): Build
	return function(m, cf)
		local body = solid(m, cf, 0, 1.2, 0, w, 0.12, 2.4, STEEL, M.Metal, "LuggageRack")
		solid(m, cf, 0, 3.9, 0, w, 0.12, 2.4, STEEL, M.Metal, "Deck")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				trim(m, cf, sx * (w / 2 - 0.1), 3.0, sz * 1.1, 0.2, 6.0, 0.2, dark(STEEL, 0.25), M.Metal, "Upright")
			end
			trim(m, cf, sx * (w / 2 - 0.1), 5.9, 0, 0.16, 0.16, 2.2, dark(STEEL, 0.25), M.Metal, "Tie")
		end
		for _, y in { 1.28, 3.98 } do
			for i = 1, 5 do
				trim(m, cf, 0, y, -1.2 + i * 0.4, w - 0.3, 0.03, 0.12, pale(STEEL, 0.3), M.Metal, "Slat")
			end
		end
		local r = Parts.own(cf)
		local cols = {
			rgb(40, 52, 84),
			rgb(150, 110, 70),
			rgb(120, 44, 48),
			rgb(50, 84, 66),
			rgb(60, 60, 66),
			rgb(176, 150, 110),
		}
		for deck, y in { 1.3, 4.0 } do
			local x = -w / 2 + (if deck == 1 then 2.2 else 0.5)
			local stop = w / 2 - (if deck == 1 then 2.2 else 0.5)
			while x < stop - 1.2 do
				local c = cols[r:NextInteger(1, #cols)]
				local kind = r:NextInteger(1, 3)
				if kind == 1 then -- a case on end
					trim(m, cf, x + 0.5, y + 1.05, 0, 0.9, 2.1, 1.7, c, SMOOTH, "Case")
					trim(m, cf, x + 0.5, y + 1.05, 0, 0.93, 0.1, 1.73, dark(c, 0.4), SMOOTH, "CaseSeam")
					trim(m, cf, x + 0.5, y + 2.16, -0.2, 0.2, 0.12, 0.6, INK, SMOOTH, "Grip")
					x += 1.15
				elseif kind == 2 then -- a case laid flat
					trim(m, cf, x + 1.0, y + 0.45, 0, 1.9, 0.9, 1.8, c, SMOOTH, "Case")
					trim(m, cf, x + 1.0, y + 0.45, 0, 1.93, 0.08, 1.83, dark(c, 0.4), SMOOTH, "CaseSeam")
					trim(m, cf, x + 1.0, y + 0.45, -0.94, 0.6, 0.14, 0.08, INK, SMOOTH, "Grip")
					x += 2.2
				else -- a holdall
					rod(m, at(cf, x + 0.9, y + 0.5, 0), 1.0, 1.7, "x", c, M.Fabric, "Holdall")
					trim(m, cf, x + 0.9, y + 1.04, 0, 0.9, 0.08, 0.14, dark(c, 0.4), M.Fabric, "HoldallGrip")
					x += 2.0
				end
			end
		end
		return body
	end
end

-- The motel -----------------------------------------------------------------------------------------------

-- A sun lounger, 2.2 wide and 6.4 long (along z, its head at +z): a tube frame on four legs,
-- a slatted bed, the back raised, a rolled towel at its foot. The bed collides.
function L.lounger(cloth: Color3): Build
	return function(m, cf)
		local body = solid(m, cf, 0, 1.0, -0.9, 2.0, 0.16, 4.4, WHITE, SMOOTH, "Lounger")
		local back = at(cf, 0, 1.52, 2.1) * CFrame.Angles(math.rad(32), 0, 0)
		solid(m, back, 0, 0, 0, 2.0, 0.16, 2.2, WHITE, SMOOTH, "LoungerBack")
		for i = 0, 6 do
			trim(m, cf, 0, 1.09, -2.9 + i * 0.66, 1.9, 0.03, 0.5, cloth, M.Fabric, "Slat")
		end
		for i = 0, 2 do
			trim(m, back, 0, 0.09, -0.75 + i * 0.75, 1.9, 0.03, 0.56, cloth, M.Fabric, "Slat")
		end
		for _, sx in { -1, 1 } do
			rod(m, at(cf, sx * 1.05, 1.0, -0.9), 0.14, 4.5, "z", CHROME, M.Metal, "Tube")
			for _, z in { -2.8, 0.9 } do
				rod(m, at(cf, sx * 1.05, 0.5, z), 0.12, 1.0, "y", CHROME, M.Metal, "Leg")
			end
		end
		rod(m, at(cf, 0, 1.3, -2.6), 0.44, 1.5, "x", pale(cloth, 0.6), M.Fabric, "Towel")
		return body
	end
end

-- A garden umbrella, its canopy `dia` across and 8 up: a weighted base, a pole in two lengths
-- with a crank, eight ribs under a canopy of eight gores in two colours, a finial.
function L.umbrella(dia: number, a: Color3, b: Color3): Build
	return function(m, cf)
		local body = post(m, at(cf, 0, 0.2, 0), 1.8, 0.4, rgb(120, 118, 112), M.Concrete, "UmbrellaBase")
		post(m, at(cf, 0, 4.2, 0), 0.18, 7.6, CHROME, M.Metal, "Pole")
		trim(m, cf, 0.14, 3.6, 0, 0.14, 0.3, 0.14, INK, SMOOTH, "Crank")
		local r = dia / 2
		for i = 0, 7 do
			local c = cf * CFrame.Angles(0, math.rad(i * 45), 0)
			-- (a gore: a wedge-thin board from the crown down to the rim)
			local slope = at(c, 0, 8.0, -r / 2) * CFrame.Angles(math.rad(-16), 0, 0)
			trim(
				m,
				slope,
				0,
				0,
				0,
				2 * r * math.tan(math.rad(22.5)) * 0.62,
				0.06,
				r * 1.04,
				if i % 2 == 0 then a else b,
				M.Fabric,
				"Gore"
			)
			rod(m, at(slope, 0, -0.07, 0), 0.05, r, "z", CHROME, M.Metal, "Rib")
		end
		rod(m, at(cf, 0, 8.36, 0), 0.5, 0.12, "y", a, M.Fabric, "Crown")
		ball(m, at(cf, 0, 8.52, 0), 0.24, CHROME, M.Metal, "Finial")
		return body
	end
end

-- An ice machine, 3.4 wide, 2.8 deep and 6.4 high: the bin with its sloped lift door, a
-- handle and a scoop in its holder, the head over it with a louvred front and a lamp, a blank
-- plate with a snowflake of three bars. The cabinet collides.
function L.iceMachine(): Build
	return function(m, cf)
		local col = rgb(196, 200, 204)
		local body = solid(m, cf, 0, 1.7, 0.1, 3.4, 3.4, 2.6, col, M.Metal, "IceMachine")
		solid(m, cf, 0, 4.9, 0.1, 3.4, 3.0, 2.6, pale(col, 0.15), M.Metal, "IceHead")
		local door = at(cf, 0, 2.5, -1.24) * CFrame.Angles(math.rad(-18), 0, 0)
		trim(m, door, 0, 0, 0, 3.0, 1.5, 0.1, pale(col, 0.3), M.Metal, "BinDoor")
		rod(m, at(door, 0, -0.5, -0.1), 0.1, 2.2, "x", INK, SMOOTH, "Handle")
		trim(m, cf, 0, 0.15, -1.21, 3.4, 0.3, 0.02, INK, SMOOTH, "Kick")
		for i = 0, 7 do
			trim(m, cf, 0, 3.9 + i * 0.2, -1.21, 2.9, 0.08, 0.02, dark(col, 0.35), M.Metal, "Louvre")
		end
		trim(m, cf, 0, 5.9, -1.21, 1.3, 0.7, 0.02, rgb(64, 110, 170), SMOOTH, "Plate")
		for i = 0, 2 do
			trim(
				m,
				at(cf, 0, 5.9, -1.225) * CFrame.Angles(0, 0, math.rad(i * 60)),
				0,
				0,
				0,
				0.08,
				0.5,
				0.012,
				WHITE,
				SMOOTH,
				"Flake"
			)
		end
		trim(m, cf, 1.3, 6.1, -1.22, 0.16, 0.1, 0.02, rgb(120, 230, 140), M.Neon, "LightBox")
		trim(m, cf, 1.78, 2.6, -0.4, 0.14, 0.8, 0.5, STEEL, M.Metal, "ScoopHolder")
		trim(m, cf, 1.84, 3.1, -0.4, 0.1, 0.5, 0.2, INK, SMOOTH, "Scoop")
		for _, sx in { -1, 1 } do
			for _, sz in { -0.9, 1.1 } do
				rod(m, at(cf, sx * 1.4, 0.06, sz), 0.3, 0.12, "y", INK, SMOOTH, "Foot")
			end
		end
		return body
	end
end

-- A swimming pool `w` by `d`, `cf` the middle of its water's top (the paving's level): the
-- water (a pane of glass over a blue floor with three lane lines), a coping round it in
-- stones, a ladder of two bent rails and three treads at one end, a depth tile at each end.
-- One Model a side of the coping; the water and the floor are the caller's ground (never
-- moved). Nothing here is deep: the floor is 0.5 under the water.
function L.pool(parent: Instance, cf: CFrame, w: number, d: number, stone: Color3)
	local water = Parts.part(parent, V3(w, 0.1, d), at(cf, 0, -0.25, 0), rgb(70, 150, 190), M.Glass, {
		Name = "PoolWater",
		Transparency = 0.35,
		CanCollide = false,
		CastShadow = false,
	})
	water.Reflectance = 0.15
	Parts.part(parent, V3(w, 0.2, d), at(cf, 0, -0.6, 0), rgb(96, 170, 200), SMOOTH, { Name = "PoolFloor" })
	for i = 1, 3 do
		Parts.deco(parent, V3(0.4, 0.02, d - 2), at(cf, -w / 2 + i * w / 4, -0.49, 0), rgb(40, 80, 130), SMOOTH, {
			Name = "PoolLine",
		})
	end
	local function side(c: CFrame, len: number)
		L.piece("PoolCoping", parent, c, function(m, f)
			local body = solid(m, f, 0, 0.0, 0, len, 0.5, 1.2, stone, M.Concrete, "Coping")
			trim(m, f, 0, 0.26, -0.5, len, 0.06, 0.24, pale(stone, 0.25), M.Concrete, "Nosing")
			local n = math.max(1, math.floor(len / 2.4))
			for i = 1, n - 1 do
				trim(m, f, -len / 2 + i * len / n, 0.255, 0, 0.05, 0.02, 1.2, dark(stone, 0.3), SMOOTH, "Joint")
			end
			return body
		end)
	end
	side(at(cf, 0, 0, d / 2 + 0.6) * CFrame.Angles(0, math.pi, 0), w + 2.4)
	side(at(cf, 0, 0, -d / 2 - 0.6), w + 2.4)
	side(at(cf, -w / 2 - 0.6, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), d)
	side(at(cf, w / 2 + 0.6, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), d)
	L.piece("PoolLadder", parent, at(cf, w / 2 - 0.2, 0, d / 4), function(m, f)
		local body = rod(m, at(f, 0, 0.9, -0.7), 0.14, 3.0, "y", CHROME, M.Metal, "LadderRail")
		rod(m, at(f, 0, 0.9, 0.7), 0.14, 3.0, "y", CHROME, M.Metal, "LadderRail")
		for _, z in { -0.7, 0.7 } do
			rod(m, at(f, 0.45, 2.4, z), 0.14, 0.9, "x", CHROME, M.Metal, "LadderBend")
			rod(m, at(f, 0.9, 1.3, z), 0.14, 2.2, "y", CHROME, M.Metal, "LadderRail")
		end
		for _, y in { -0.3, 0.3 } do
			trim(m, f, 0, y, 0, 0.3, 0.08, 1.4, CHROME, M.Metal, "Tread")
		end
		return body
	end)
	for _, s in { -1, 1 } do
		Parts.deco(parent, V3(1.0, 0.02, 0.6), at(cf, 0, 0.26, s * (d / 2 + 0.7)), rgb(40, 80, 130), SMOOTH, {
			Name = "DepthTile",
		})
	end
end

-- The motel's road sign, `h` high, `cf` the ground under it, its faces -Z and +Z: two steel
-- posts on a concrete footing, the name's cabinet across their heads with a row of bulbs
-- along its top and an arrow of bulbs down one side pointing at the lot, and under it the
-- VACANCY board in red neon (a dark NO beside it), each a sign of its own. `name`: the word
-- on the cabinet.
function L.motelSign(parent: Instance, cf: CFrame, h: number, name: string, color: Color3)
	L.piece("SignPosts", parent, cf, function(m, f)
		local body = solid(m, f, 0, 0.5, 0, 9, 1.0, 2.2, rgb(128, 126, 120), M.Concrete, "SignFooting")
		for _, x in { -3.2, 3.2 } do
			solid(m, f, x, 1.0 + (h - 5) / 2, 0, 0.7, h - 5, 0.7, rgb(70, 74, 82), M.Metal, "SignPost")
			trim(m, f, x, 1.1, 0, 1.2, 0.2, 1.2, STEEL, M.Metal, "Shoe")
		end
		trim(m, f, 0, h * 0.45, 0, 6.0, 0.3, 0.3, rgb(70, 74, 82), M.Metal, "Brace")
		return body
	end)
	-- the name
	local top = L.sign(parent, at(cf, 0, h - 2.6, 0), 12, 4.6, name, {
		color = color,
		tube = color,
		both = true,
		t = 0.9,
		font = Enum.Font.Bangers,
		ground = rgb(22, 30, 52),
	})
	local amber = rgb(255, 204, 110)
	for i = 0, 11 do
		for _, s in { -1, 1 } do
			ball(top, at(cf, -5.5 + i, h - 0.05, s * 0.3), 0.3, amber, M.Neon, "LightBox")
		end
	end
	-- the arrow: a shaft of bulbs down the lot's side and a head of five
	for _, s in { -1, 1 } do
		for i = 0, 5 do
			ball(top, at(cf, -6.9, h - 1.0 - i * 0.7, s * 0.3), 0.3, amber, M.Neon, "LightBox")
		end
		for _, e in { { -0.6, 0.6 }, { 0.6, 0.6 }, { -1.1, 1.2 }, { 1.1, 1.2 } } do
			ball(top, at(cf, -6.9 + e[1], h - 5.2 + e[2], s * 0.3), 0.3, amber, M.Neon, "LightBox")
		end
		trim(top, cf, -6.9, h - 2.9, s * 0.2, 0.5, 5.2, 0.14, rgb(22, 30, 52), SMOOTH, "ArrowBoard")
	end
	-- vacancy
	L.sign(parent, at(cf, 0.9, h - 6.6, 0), 7.4, 2.0, "VACANCY", {
		color = rgb(255, 70, 70),
		tube = rgb(255, 70, 70),
		both = true,
		t = 0.9,
		font = Enum.Font.GothamBold,
	})
	L.sign(parent, at(cf, -4.3, h - 6.6, 0), 2.4, 2.0, "NO", {
		color = rgb(70, 40, 40),
		tube = rgb(60, 44, 44),
		both = true,
		t = 0.9,
		font = Enum.Font.GothamBold,
	}).Name =
		"SignDark"
end

-- The truck stop ------------------------------------------------------------------------------------------

-- A newspaper box, 1.6 wide, 1.4 deep and 3.8 high: a cabinet on a pedestal and a foot, the
-- pull-down door with its window, a stack of papers behind it, a handle, the coin plate and a
-- blank card on the top. The cabinet collides.
function L.newsBox(color: Color3): Build
	return function(m, cf)
		local body = solid(m, cf, 0, 2.6, 0, 1.6, 2.4, 1.4, color, M.Metal, "NewsBox")
		solid(m, cf, 0, 0.8, 0, 0.5, 1.4, 0.5, dark(color, 0.3), M.Metal, "Pedestal")
		trim(m, cf, 0, 0.06, 0, 1.3, 0.12, 1.1, dark(color, 0.4), M.Metal, "Foot")
		trim(m, cf, 0, 2.5, -0.71, 1.3, 1.5, 0.02, dark(color, 0.15), M.Metal, "Door")
		local pane = trim(m, cf, 0, 2.6, -0.725, 1.0, 1.0, 0.012, GLASS, M.Glass, "Window")
		pane.Transparency = 0.5
		for i = 0, 3 do
			trim(m, cf, 0, 2.2 + i * 0.07, -0.6, 0.9, 0.05, 0.14, WHITE, SMOOTH, "Paper")
		end
		trim(m, cf, 0, 2.6, -0.62, 0.9, 0.7, 0.012, pale(INK, 0.75), SMOOTH, "FrontPage")
		trim(m, cf, 0, 2.86, -0.63, 0.7, 0.12, 0.01, INK, SMOOTH, "Headline")
		rod(m, at(cf, 0, 3.36, -0.76), 0.08, 0.9, "x", CHROME, M.Metal, "Handle")
		trim(m, cf, 0.5, 3.62, -0.5, 0.36, 0.2, 0.3, STEEL, M.Metal, "CoinBox")
		trim(m, cf, 0.5, 3.74, -0.56, 0.16, 0.02, 0.03, INK, SMOOTH, "Slot")
		trim(m, cf, -0.2, 3.9, 0.1, 1.0, 0.2, 0.06, WHITE, SMOOTH, "Card")
		return body
	end
end

-- A frozen drinks machine on a counter's top, 2.6 wide: a steel base with two taps, a drip
-- tray and its grille, two clear bowls of slush in two colours each with its paddle and lid,
-- and a lit head with two blank plates. Nothing in it collides.
function L.slush(a: Color3, b: Color3): Build
	return function(m, cf)
		local body = trim(m, cf, 0, 0.5, 0, 2.6, 1.0, 1.5, STEEL, M.Metal, "SlushMachine")
		trim(m, cf, 0, 0.05, -0.95, 2.4, 0.1, 0.5, INK, SMOOTH, "DripTray")
		for i = 0, 6 do
			trim(m, cf, -0.9 + i * 0.3, 0.11, -0.95, 0.08, 0.02, 0.44, STEEL, M.Metal, "Grille")
		end
		for i, col in { a, b } do
			local x = if i == 1 then -0.65 else 0.65
			local bowl = trim(m, cf, x, 1.75, 0, 1.1, 1.5, 1.3, GLASS, M.Glass, "Bowl")
			bowl.Transparency = 0.6
			trim(m, cf, x, 1.6, 0, 1.0, 1.1, 1.2, col, M.Ice, "Slush")
			rod(m, at(cf, x, 1.6, 0), 0.5, 1.02, "x", pale(col, 0.4), SMOOTH, "Paddle")
			trim(m, cf, x, 2.54, 0, 1.16, 0.08, 1.36, INK, SMOOTH, "Lid")
			trim(m, cf, x, 0.72, -0.8, 0.2, 0.3, 0.2, INK, SMOOTH, "Tap")
			rod(m, at(cf, x, 0.94, -0.94), 0.07, 0.4, "y", CHROME, M.Metal, "TapLever")
			trim(m, cf, x, 2.9, -0.5, 1.0, 0.5, 0.04, col, M.Neon, "Light")
		end
		trim(m, cf, 0, 2.9, 0.05, 2.6, 0.64, 1.1, dark(STEEL, 0.4), M.Metal, "Head")
		return body
	end
end

-- A heated food case on a counter's top, `w` wide, 1.7 deep and 2.4 high: a steel base with a
-- control strip, a curved glass front in three flats, two wire shelves of wrapped rolls,
-- pastries and pies under a warm lamp, a sliding door at the back. Nothing in it collides.
function L.hotCase(w: number): Build
	return function(m, cf)
		local body = trim(m, cf, 0, 0.25, 0, w, 0.5, 1.7, STEEL, M.Metal, "HotCase")
		trim(m, cf, 0, 0.3, -0.86, w - 0.2, 0.26, 0.02, INK, SMOOTH, "Controls")
		for i = 1, 3 do
			rod(m, at(cf, -w / 2 + i * 0.5, 0.3, -0.88), 0.14, 0.04, "z", rgb(200, 60, 50), SMOOTH, "Knob")
		end
		local function glass(c: CFrame, sx: number, sy: number, sz: number, name: string)
			local g = trim(m, c, 0, 0, 0, sx, sy, sz, GLASS, M.Glass, name)
			g.Transparency = 0.6
		end
		glass(at(cf, 0, 1.1, -0.82), w - 0.1, 1.2, 0.04, "Front")
		glass(at(cf, 0, 1.95, -0.6) * CFrame.Angles(math.rad(50), 0, 0), w - 0.1, 0.7, 0.04, "Front")
		glass(at(cf, 0, 2.2, -0.05), w - 0.1, 0.04, 0.7, "Front")
		for _, s in { -1, 1 } do
			glass(at(cf, s * (w / 2 - 0.03), 1.35, 0), 0.04, 1.7, 1.6, "End")
			trim(m, cf, s * (w / 2 - 0.03), 1.35, 0.8, 0.08, 1.7, 0.08, STEEL, M.Metal, "Post")
		end
		trim(m, cf, 0, 2.28, 0.4, w, 0.12, 0.9, STEEL, M.Metal, "Top")
		trim(m, cf, 0, 2.18, 0.2, w - 0.4, 0.05, 0.2, rgb(255, 190, 110), M.Neon, "Light")
		local r = Parts.own(cf)
		local foods = { rgb(196, 140, 70), rgb(170, 110, 60), rgb(226, 196, 130), rgb(150, 84, 50) }
		for _, y in { 0.56, 1.36 } do
			trim(m, cf, 0, y, -0.05, w - 0.2, 0.03, 1.3, CHROME, M.Metal, "Shelf")
			local x = -w / 2 + 0.4
			while x < w / 2 - 0.5 do
				local col = foods[r:NextInteger(1, #foods)]
				if r:NextNumber() < 0.5 then
					rod(m, at(cf, x + 0.3, y + 0.17, -0.2), 0.3, 0.7, "z", col, SMOOTH, "Roll")
					trim(m, cf, x + 0.3, y + 0.17, -0.2, 0.32, 0.32, 0.3, WHITE, SMOOTH, "Wrap")
				else
					rod(m, at(cf, x + 0.3, y + 0.1, -0.2), 0.56, 0.16, "y", col, SMOOTH, "Pie")
					rod(m, at(cf, x + 0.3, y + 0.2, -0.2), 0.4, 0.06, "y", pale(col, 0.3), SMOOTH, "PieTop")
				end
				x += 0.72
			end
		end
		return body
	end
end

-- A car wash's upright brush, `h` high, `cf` its foot: a steel shaft on a bearing block, and
-- the brush in rings of two colours, each a little wider or narrower than the last. The shaft
-- collides.
function L.washBrush(h: number, a: Color3, b: Color3): Build
	return function(m, cf)
		local body = post(m, at(cf, 0, h / 2, 0), 0.4, h, STEEL, M.Metal, "BrushShaft")
		trim(m, cf, 0, 0.2, 0, 1.2, 0.4, 1.2, dark(STEEL, 0.3), M.Metal, "Bearing")
		local n = math.floor((h - 1.2) / 0.8)
		for i = 0, n - 1 do
			local d = if i % 2 == 0 then 2.4 else 2.1
			rod(m, at(cf, 0, 1.0 + i * 0.8, 0), d, 0.76, "y", if i % 2 == 0 then a else b, M.Fabric, "Bristles")
		end
		return body
	end
end

-- The truck stop's road sign, `h` high, `cf` the ground under it, its faces -Z and +Z: two
-- legs on a block with bolted shoes, the name's lit cabinet across their heads, and under it
-- three price boards, each a drop in the grade's colour and blank blocks where the figures
-- would stand (no figure and no letter on a price), and a small board for the shop.
function L.fuelSign(parent: Instance, cf: CFrame, h: number, name: string, accent: Color3)
	L.piece("SignLegs", parent, cf, function(m, f)
		local body = solid(m, f, 0, 0.6, 0, 10, 1.2, 2.4, rgb(128, 126, 120), M.Concrete, "SignBase")
		for _, x in { -3.9, 3.9 } do
			solid(m, f, x, 1.2 + (h - 5.2) / 2, 0, 0.8, h - 5.2, 0.8, rgb(48, 50, 56), M.Metal, "SignLeg")
			trim(m, f, x, 1.3, 0, 1.4, 0.2, 1.4, STEEL, M.Metal, "Shoe")
		end
		return body
	end)
	L.sign(parent, at(cf, 0, h - 2.2, 0), 11, 4.0, name, {
		color = WHITE,
		tube = accent,
		both = true,
		t = 1.0,
		ground = accent,
		font = Enum.Font.GothamBlack,
	})
	local drops = { rgb(226, 190, 70), rgb(90, 170, 110), rgb(70, 110, 190) }
	for i, drop in drops do
		local y = h - 4.5 - i * 1.9
		L.piece("PriceBoard", parent, at(cf, 0, y, 0), function(m, f)
			local body = solid(m, f, 0, 0, 0, 7.0, 1.7, 0.7, rgb(236, 238, 240), SMOOTH, "PriceBoard")
			for _, s in { -1, 1 } do
				local z = s * 0.36
				trim(m, f, 0, 0, z, 6.8, 1.5, 0.02, rgb(236, 238, 240), M.Neon, "LightBox")
				ball(m, at(f, -2.7, -0.1, z), 0.7, drop, SMOOTH, "Drop")
				trim(
					m,
					at(f, -2.7, 0.3, z) * CFrame.Angles(0, 0, math.rad(45)),
					0,
					0,
					0,
					0.44,
					0.44,
					0.3,
					drop,
					SMOOTH,
					"DropTip"
				)
				for k = 0, 3 do
					trim(m, f, -1.2 + k * 1.05, 0, z + s * 0.012, 0.8, 1.1, 0.02, rgb(24, 26, 30), SMOOTH, "Figure")
				end
			end
			return body
		end)
	end
	L.sign(parent, at(cf, 0, h - 12.6, 0), 7.0, 1.6, "MART · OPEN 24 HRS", {
		color = rgb(255, 232, 150),
		tube = rgb(255, 150, 60),
		both = true,
		t = 0.6,
	})
end

return L
