-- ModuleScript → Server.Nights.Night4.Kit
-- Part helpers for Camp Sundown: timber, shingle, canvas, rust. Everything is anchored; decorative
-- bits ("deco") never collide, never block raycasts and cast no shadows. Map builders (World, Camp,
-- Roadside) record what the night's logic needs into `out` (see the OUT CONTRACT below) instead of
-- touching Game: Objectives registers containers, notes, doors and hides from it.
--
-- Coordinates: night-local (x, y, z) → world with Kit.W / Kit.CF. A building is built in a FRAME:
-- a world CFrame at its floor centre whose -Z (LookVector) is the way its front faces; helpers
-- that take `frame` work in that frame's local studs.
--
-- OUT CONTRACT (every builder appends; Objectives / Loot / Hazards consume):
--   out.Containers  { { part = BasePart, label = string, area = string, time = number?,
--                       noise = number?, lid = BasePart?, lidOpen = CFrame?, sound = string?,
--                       tag = string? } }            -- searchable (Game.Search.container)
--                     area: "Gas" | "Motel" | "Tower" | "RV" | "Road" | "Lodge" | "Director" |
--                           "Office" | "Mess" | "Cabin" | "Infirmary" | "Barn" | "Boathouse" |
--                           "Garage" | "Chapel" | "Camp" | "Island" | "Ranger"
--                     tag: a specific job (e.g. "MedCabinet", "Safe") — Objectives finds it by tag
--   out.Notes       { { part = BasePart, title = string, text = string | () -> string, area = string } }
--   out.Doors       { { model = Model | BasePart, hinge = CFrame (world), label = string,
--                       key = string?, angle = number?, area = string, tag = string? } }
--   out.Hides       { Spot }                       -- Survivors.registerLockers format (Kit.hide*)
--   out.Nodes       { [zone]: { Vector3 } }        -- monster patrol points (world, ground + 2):
--                     zones: "Gas" "Motel" "Tower" "RV" "Junction" "Camp" "Lodge" "Director" ...
--   out.Spots       { [name]: CFrame }             -- named world CFrames Objectives places things at
--   out.Parts       { [name]: BasePart | Model }   -- named things Objectives drives (fuse box...)
--   out.Lights      { Light }                      -- camp lights the generator powers (start off)
--   out.Floors      { { a = Vector3, b = Vector3, y = number, area = string } } -- upstairs floor
--                     strips (world min/max corners, top y) Hazards may rot through
--   out.Docks       { { cf = CFrame, size = Vector3 } }   -- dock planks over water (Hazards)
--   out.Glass       { { cf = CFrame, size = Vector2 } }   -- floor spots broken glass may lie on
--   out.Indoors     { { min = Vector3, max = Vector3, name = string } } -- room boxes (world)
--   out.Footprints  { { c = Vector2, r = number } } -- local XZ circles World keeps trees out of
--   out.Coins       { Vector3 }                    -- loose-change spots (world, on a floor)
--   out.Respawns    { CFrame }                     -- where caught players get back up (camp)
--   out.Horns       { BasePart }                   -- PA horn speakers (tag "N4Horn")

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Data = require(ReplicatedStorage.Shared.Nights.Night4)

local Kit = {}

local L = Data.Layout
local O = L.Origin
Kit.O = O
Kit.GROUND = L.Ground
Kit.L = L
Kit.GROUP = "Night4"

local M = Enum.Material
Kit.M = M

-- Palette ------------------------------------------------------------------------------------------
Kit.C = {
	-- timber
	Log = Color3.fromRGB(104, 76, 52), -- peeled log walls, old varnish
	LogDark = Color3.fromRGB(74, 54, 38),
	Plank = Color3.fromRGB(122, 96, 70),
	PlankDark = Color3.fromRGB(82, 64, 48),
	Siding = Color3.fromRGB(96, 84, 66), -- weathered board-and-batten
	Trim = Color3.fromRGB(180, 168, 140), -- old white trim, gone cream
	Green = Color3.fromRGB(58, 78, 56), -- camp green shutters and doors
	Red = Color3.fromRGB(122, 44, 36), -- barn red
	Floor = Color3.fromRGB(110, 86, 62),
	FloorDark = Color3.fromRGB(78, 62, 46),
	Shingle = Color3.fromRGB(58, 54, 52),
	ShingleGreen = Color3.fromRGB(52, 62, 50),
	Tin = Color3.fromRGB(104, 100, 94),
	Rust = Color3.fromRGB(110, 62, 40),
	Stone = Color3.fromRGB(96, 92, 86),
	StoneDark = Color3.fromRGB(70, 68, 64),
	Concrete = Color3.fromRGB(112, 110, 104),
	Plaster = Color3.fromRGB(170, 160, 138),
	Wallpaper = Color3.fromRGB(132, 118, 92),
	-- things
	Canvas = Color3.fromRGB(150, 136, 104),
	Mattress = Color3.fromRGB(140, 132, 110),
	Blanket = Color3.fromRGB(96, 52, 44),
	Iron = Color3.fromRGB(46, 44, 42),
	Steel = Color3.fromRGB(92, 96, 96),
	Chrome = Color3.fromRGB(150, 150, 146),
	Glass = Color3.fromRGB(60, 72, 80),
	Paper = Color3.fromRGB(196, 186, 156),
	Char = Color3.fromRGB(34, 30, 28), -- burnt
	Soot = Color3.fromRGB(54, 48, 44),
	Asphalt = Color3.fromRGB(58, 58, 60),
	SignGreen = Color3.fromRGB(40, 86, 58),
	SignBrown = Color3.fromRGB(86, 58, 36),
	SignWhite = Color3.fromRGB(214, 210, 198),
	SunYellow = Color3.fromRGB(226, 172, 52),
	SunOrange = Color3.fromRGB(210, 110, 40),
	Bulb = Color3.fromRGB(255, 214, 150),
	Lamp = Color3.fromRGB(255, 196, 128),
	Flame = Color3.fromRGB(255, 168, 76),
}
local C = Kit.C

-- Coordinates ---------------------------------------------------------------------------------------

-- Night-local → world.
function Kit.W(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

-- Night-local → world CFrame, turned `yawDeg` about Y (0 = facing -Z, i.e. "north-facing back").
function Kit.CF(x: number, y: number, z: number, yawDeg: number?): CFrame
	return CFrame.new(O + Vector3.new(x, y, z)) * CFrame.Angles(0, math.rad(yawDeg or 0), 0)
end

-- A frame at local (x, y, z) whose front (-Z) faces `face` (a Vector2 local direction).
function Kit.frame(x: number, y: number, z: number, face: Vector2?): CFrame
	local at = O + Vector3.new(x, y, z)
	local f = face or Vector2.new(0, -1)
	return CFrame.lookAt(at, at + Vector3.new(f.X, 0, f.Y))
end

-- World position → night-local Vector2 (x, z).
function Kit.local2(p: Vector3): Vector2
	return Vector2.new(p.X - O.X, p.Z - O.Z)
end

-- Ground ------------------------------------------------------------------------------------------------

local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Include
groundRay.IgnoreWater = true

-- The terrain surface at night-local (x, z) (world position). Water is ignored (you get the bed);
-- `wet` = true stops at a water surface instead. Falls back to GROUND.
function Kit.ground(x: number, z: number, wet: boolean?): Vector3
	groundRay.FilterDescendantsInstances = { workspace.Terrain }
	groundRay.IgnoreWater = not wet
	local top = O + Vector3.new(x, 220, z)
	local hit = workspace:Raycast(top, Vector3.new(0, -300, 0), groundRay)
	groundRay.IgnoreWater = true
	if hit then
		return hit.Position
	end
	return O + Vector3.new(x, L.Ground, z)
end

-- Anything solid (terrain or parts) under a world point, searching down `depth` studs.
local anyRay = RaycastParams.new()
anyRay.FilterType = Enum.RaycastFilterType.Exclude
anyRay.IgnoreWater = true
function Kit.floorAt(p: Vector3, depth: number?, ignore: { Instance }?): Vector3?
	anyRay.FilterDescendantsInstances = ignore or {}
	local hit = workspace:Raycast(p, Vector3.new(0, -(depth or 30), 0), anyRay)
	return hit and hit.Position
end

-- Carve terrain to Air in a night-local axis-aligned box (basements, crawlspaces). Clamped to the
-- night's box: never writes outside it.
function Kit.carve(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, material: Enum.Material?)
	local h = L.Half
	x0, x1 = math.clamp(math.min(x0, x1), -h, h), math.clamp(math.max(x0, x1), -h, h)
	z0, z1 = math.clamp(math.min(z0, z1), -h, h), math.clamp(math.max(z0, z1), -h, h)
	if x1 - x0 < 0.5 or z1 - z0 < 0.5 then
		return
	end
	local c = O + Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	workspace.Terrain:FillBlock(CFrame.new(c), Vector3.new(x1 - x0, math.abs(y1 - y0), z1 - z0), material or M.Air)
end

-- Parts ------------------------------------------------------------------------------------------------

function Kit.part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.Wood
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

function Kit.deco(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Kit.part(parent, size, cf, color, material, props)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	if not (props and props.CastShadow ~= nil) then
		p.CastShadow = false
	end
	return p
end

-- WedgePart: the slope rises toward local +Z (high edge at +Z).
function Kit.wedge(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or M.Wood
	if props then
		for k, v in props do
			(w :: any)[k] = v
		end
	end
	w.Parent = parent
	return w
end

-- A cylinder between two world points (diameter d).
function Kit.rod(
	parent: Instance,
	a: Vector3,
	b: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local len = (b - a).Magnitude
	-- (lookAt straight up/down is degenerate with the default up vector: give it another.)
	local up = if len > 0 and math.abs((b - a).Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local p = Kit.part(
		parent,
		Vector3.new(len, d, d),
		CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.rad(90), 0),
		color,
		material,
		props
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A square beam between two world points (w × h cross-section, h along the beam's "up").
function Kit.beam(
	parent: Instance,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local len = (b - a).Magnitude
	local up = if math.abs((b - a).Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	return Kit.part(parent, Vector3.new(w, h, len), CFrame.lookAt((a + b) / 2, b, up), color, material, props)
end

function Kit.ball(
	parent: Instance,
	at: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Kit.part(parent, Vector3.new(d, d, d), CFrame.new(at), color, material, props)
	p.Shape = Enum.PartType.Ball
	return p
end

-- An upright disc (cylinder on its side → lying flat) centred at `at`: diameter d, thickness t.
function Kit.disc(
	parent: Instance,
	at: Vector3,
	d: number,
	t: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Kit.part(
		parent,
		Vector3.new(t, d, d),
		CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		props
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

function Kit.model(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function Kit.folder(name: string, parent: Instance): Folder
	local f = parent:FindFirstChild(name)
	if f and f:IsA("Folder") then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = name
	nf.Parent = parent
	return nf
end

-- Building in a frame ------------------------------------------------------------------------------------
-- `frame` = world CFrame at the floor centre, front toward -Z. Everything below is frame-local.

export type Opening = {
	at: number, -- along the wall from its start (a) to the opening's centre
	width: number,
	bottom: number, -- above the wall's base
	top: number,
	glass: boolean?, -- a pane in it (windows)
	boarded: boolean?, -- planks nailed across, both faces
	broken: boolean?, -- glass, but shattered (a few shards left in the frame)
}

export type WallOpts = {
	y0: number?, -- base height (frame-local)
	h: number, -- height
	t: number?, -- thickness (default 0.8)
	color: Color3?,
	material: Enum.Material?,
	openings: { Opening }?,
	trim: Color3?, -- window/door casing colour (adds thin frames; nil = no casing)
	name: string?,
}

-- A straight wall from frame-local (a.X, a.Y=z) to (b.X, b.Y) with door/window openings cut out.
-- Returns its parts.
function Kit.wall(parent: Instance, frame: CFrame, a: Vector2, b: Vector2, o: WallOpts): { BasePart }
	local t = o.t or 0.8
	local y0 = o.y0 or 0
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	local color = o.color or C.Siding
	local material = o.material or M.WoodPlanks
	-- Wall-local frame: X along the wall, Y up, Z through it.
	local mid = (a + b) / 2
	local wf = frame * CFrame.new(mid.X, y0, mid.Y) * CFrame.Angles(0, -math.atan2(dir.Y, dir.X), 0)
	local parts = {}
	local function piece(s0: number, s1: number, h0: number, h1: number, col: Color3, mat: Enum.Material, props)
		if s1 - s0 < 0.05 or h1 - h0 < 0.05 then
			return nil
		end
		local p = Kit.part(
			parent,
			Vector3.new(s1 - s0, h1 - h0, t),
			wf * CFrame.new((s0 + s1) / 2 - len / 2, (h0 + h1) / 2, 0),
			col,
			mat,
			props
		)
		p.Name = o.name or "Wall"
		table.insert(parts, p)
		return p
	end
	local openings = table.clone(o.openings or {})
	table.sort(openings, function(x, y)
		return x.at < y.at
	end)
	local cursor = 0
	for _, op in openings do
		local s0 = math.clamp(op.at - op.width / 2, 0, len)
		local s1 = math.clamp(op.at + op.width / 2, 0, len)
		piece(cursor, s0, 0, o.h, color, material)
		piece(s0, s1, 0, op.bottom, color, material)
		piece(s0, s1, op.top, o.h, color, material)
		local cx = (s0 + s1) / 2 - len / 2
		if op.glass then
			local g = piece(s0, s1, op.bottom, op.top, C.Glass, M.Glass, {
				Transparency = if op.broken then 0.85 else 0.55,
				CastShadow = false,
				Reflectance = 0.05,
			})
			if g then
				g.Name = "Window"
				g.Size = Vector3.new(g.Size.X, g.Size.Y, 0.12)
				if op.broken then
					g.CanCollide = false
				end
			end
		end
		if op.trim or o.trim then
			local tc = (o.trim or C.Trim) :: Color3
			for _, s in { -1, 1 } do
				Kit.deco(
					parent,
					Vector3.new(0.3, op.top - op.bottom + 0.3, t + 0.16),
					wf * CFrame.new(cx + s * (op.width / 2 + 0.05), (op.bottom + op.top) / 2, 0),
					tc,
					M.Wood
				)
			end
			Kit.deco(
				parent,
				Vector3.new(op.width + 0.7, 0.3, t + 0.2),
				wf * CFrame.new(cx, op.top + 0.1, 0),
				tc,
				M.Wood
			)
			if op.bottom > 0.5 then
				Kit.deco(
					parent,
					Vector3.new(op.width + 0.8, 0.22, t + 0.4),
					wf * CFrame.new(cx, op.bottom - 0.08, 0),
					tc,
					M.Wood
				)
			end
		end
		if op.boarded then
			for i = 1, 3 do
				local y = op.bottom + (op.top - op.bottom) * (i / 4)
				for _, side in { -1, 1 } do
					Kit.part(
						parent,
						Vector3.new(op.width + 1, 0.8, 0.25),
						wf
							* CFrame.new(cx, y, side * (t / 2 + 0.15))
							* CFrame.Angles(0, 0, math.rad(((i * 37) % 21) - 10)),
						C.PlankDark,
						M.WoodPlanks,
						{ Name = "Plank" }
					)
				end
			end
		end
		cursor = s1
	end
	piece(cursor, len, 0, o.h, color, material)
	return parts
end

-- A slab: frame-local rectangle x0..x1 × z0..z1, top at y, `thick` deep.
function Kit.slab(
	parent: Instance,
	frame: CFrame,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	y: number,
	thick: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local w, d = math.abs(x1 - x0), math.abs(z1 - z0)
	return Kit.part(
		parent,
		Vector3.new(w, thick, d),
		frame * CFrame.new((x0 + x1) / 2, y - thick / 2, (z0 + z1) / 2),
		color,
		material or M.WoodPlanks,
		props
	)
end

-- A gable roof over a w (x) × d (z) box whose eaves sit at height y; ridge runs along X, rising
-- `rise`; `over` overhang. Two sloped slabs + two gable-end wedges filling the triangles.
function Kit.gable(
	parent: Instance,
	frame: CFrame,
	w: number,
	d: number,
	y: number,
	rise: number,
	over: number,
	color: Color3,
	material: Enum.Material?,
	endColor: Color3?
): { BasePart }
	local out = {}
	local half = d / 2 + over
	local slope = math.sqrt(half * half + rise * rise)
	local ang = math.atan2(rise, half)
	for _, s in { -1, 1 } do
		local p = Kit.part(
			parent,
			Vector3.new(w + over * 2, 0.5, slope),
			frame * CFrame.new(0, y + rise / 2, s * half / 2) * CFrame.Angles(s * ang, 0, 0),
			color,
			material or M.Slate,
			{ Name = "Roof" }
		)
		table.insert(out, p)
	end
	-- Gable-end triangles (two wedges each end), inset a touch so they don't z-fight the walls.
	local ec = endColor or C.Siding
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local wdg = Kit.wedge(
				parent,
				Vector3.new(0.6, rise, d / 2),
				frame
					* CFrame.new(sx * (w / 2 - 0.3), y + rise / 2, sz * d / 4)
					* CFrame.Angles(0, if sz > 0 then math.pi else 0, 0),
				ec,
				M.WoodPlanks,
				{ Name = "Gable" }
			)
			table.insert(out, wdg)
		end
	end
	return out
end

-- Straight stairs climbing from frame-local `from` (bottom of the first step's front edge) to `to`
-- (top landing), `width` wide. Solid stringers so nothing reads as floating; steps are ~1 stud.
function Kit.stairs(
	parent: Instance,
	frame: CFrame,
	from: Vector3,
	to: Vector3,
	width: number,
	color: Color3?,
	material: Enum.Material?
): { BasePart }
	local out = {}
	local rise = to.Y - from.Y
	local run = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local n = math.max(2, math.floor(rise / 0.9 + 0.5))
	local step = rise / n
	local depth = run.Magnitude / n
	local dir = run.Unit
	local base = frame * CFrame.lookAt(from, from + dir)
	local col = color or C.Plank
	for i = 1, n do
		local p = Kit.part(
			parent,
			Vector3.new(width, step * i, depth),
			base * CFrame.new(0, step * i / 2, -(i - 0.5) * depth),
			col,
			material or M.WoodPlanks,
			{ Name = "Step" }
		)
		table.insert(out, p)
	end
	return out
end

-- A wooden ladder against a wall: from frame-local foot point up `h`, facing `-Z` of the frame
-- rotated by yawDeg. Returns its parts (a TrussPart rail so it's climbable).
function Kit.ladder(parent: Instance, cf: CFrame, h: number): BasePart
	local t = Instance.new("TrussPart")
	t.Anchored = true
	t.Size = Vector3.new(2, math.max(2, math.floor(h / 2) * 2), 2)
	t.CFrame = cf * CFrame.new(0, t.Size.Y / 2, 0)
	t.Color = C.PlankDark
	t.Material = M.Wood
	t.Transparency = 1
	t.Name = "LadderClimb"
	t.Parent = parent
	for _, s in { -1, 1 } do
		Kit.deco(
			parent,
			Vector3.new(0.25, h, 0.3),
			cf * CFrame.new(s * 0.85, h / 2, 0),
			C.Plank,
			M.Wood,
			{ CastShadow = true }
		)
	end
	for y = 0.8, h - 0.3, 1.2 do
		Kit.deco(parent, Vector3.new(1.7, 0.18, 0.18), cf * CFrame.new(0, y, 0), C.Plank, M.Wood)
	end
	return t
end

-- A ProximityPrompt (E) on `parent`.
function Kit.prompt(parent: Instance, action: string, object: string, hold: number?, dist: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold or 0.3
	p.MaxActivationDistance = dist or 8
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.Parent = parent
	return p
end

-- Signs and labels --------------------------------------------------------------------------------------

function Kit.label(part: BasePart, text: string, props: { [string]: any }?): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 1
	gui.MaxDistance = 140
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.Fondamento
	label.TextColor3 = C.SignWhite
	label.TextWrapped = true
	if props then
		for k, v in props do
			if k == "Face" or k == "LightInfluence" or k == "PixelsPerStud" or k == "MaxDistance" then
				(gui :: any)[k] = v
			else
				(label :: any)[k] = v
			end
		end
	end
	label.Parent = gui
	gui.Parent = part
	return gui
end

-- A painted plank sign on two posts, standing on the ground at world CFrame `cf` (front = -Z).
function Kit.sign(
	parent: Instance,
	cf: CFrame,
	text: string,
	w: number,
	h: number,
	color: Color3?,
	textColor: Color3?,
	postH: number?
): BasePart
	local m = Kit.model("Sign", parent)
	local ph = postH or 3
	for _, s in { -1, 1 } do
		Kit.part(
			m,
			Vector3.new(0.45, ph + h + 0.6, 0.45),
			cf * CFrame.new(s * (w / 2 - 0.4), (ph + h) / 2 - 0.3, 0.3),
			C.LogDark,
			M.Wood
		)
	end
	local board = Kit.part(m, Vector3.new(w, h, 0.3), cf * CFrame.new(0, ph + h / 2, 0), color or C.SignBrown, M.Wood)
	board.Name = "Board"
	Kit.label(board, text, { TextColor3 = textColor or C.SignWhite, Font = Enum.Font.Fondamento })
	return board
end

-- Lights ---------------------------------------------------------------------------------------------

-- A light on its own glowing bulb part. opts: { kind = "Point"|"Spot", angle, face (NormalId),
-- shadows, flicker (FlameLight amplitude), powered (true = joins out.Lights, starts OFF), name }
function Kit.lamp(
	parent: Instance,
	at: CFrame,
	color: Color3,
	range: number,
	brightness: number,
	opts: { [string]: any }?,
	out: any?
): Light
	local o = opts or {}
	local bulb = Kit.deco(parent, o.size or Vector3.new(0.5, 0.5, 0.5), at, color, M.Neon, { Name = o.name or "Bulb" })
	if o.round ~= false then
		bulb.Shape = Enum.PartType.Ball
	end
	local light: Light
	if o.kind == "Spot" then
		local s = Instance.new("SpotLight")
		s.Angle = o.angle or 90
		s.Face = o.face or Enum.NormalId.Bottom
		light = s
	else
		light = Instance.new("PointLight")
	end
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = o.shadows == true
	light.Parent = bulb
	if o.flicker then
		light:SetAttribute("Flicker", o.flicker)
		CollectionService:AddTag(light, "FlameLight")
	end
	if o.powered and out then
		light:SetAttribute("OnBrightness", brightness)
		light:SetAttribute("BulbColor", color)
		light.Enabled = false
		bulb.Material = M.Glass
		bulb.Color = Color3.fromRGB(120, 112, 96)
		table.insert(out.Lights, light)
	end
	return light
end

-- Creator Store props --------------------------------------------------------------------------------
-- Detailed free models from assets/CreatorStore.rbxm (ServerStorage.CreatorStore). Each clone is
-- stripped of anything that could run or talk (scripts, remotes, bindables), every part anchored,
-- and its base centre set down on `cf` (front = -Z) whatever pivot it came with.

local function strip(m: Instance)
	for _, d in m:GetDescendants() do
		if
			d:IsA("LuaSourceContainer")
			or d:IsA("RemoteEvent")
			or d:IsA("RemoteFunction")
			or d:IsA("UnreliableRemoteEvent")
			or d:IsA("BindableEvent")
			or d:IsA("BindableFunction")
		then
			d:Destroy()
		end
	end
end
Kit.strip = strip

-- Returns the model and its largest part (nil, nil without the template). `path` may be a name
-- ("Crate") or a folder path ("Cars/FamilyCar").
function Kit.template(path: string): Instance?
	local node: Instance? = ServerStorage:FindFirstChild("CreatorStore")
	for seg in string.gmatch(path, "[^/]+") do
		node = node and node:FindFirstChild(seg)
	end
	return node
end

function Kit.store(name: string, parent: Instance, cf: CFrame, scale: number?): (Model?, BasePart?)
	local tpl = Kit.template(name)
	if not tpl or not tpl:IsA("Model") then
		return nil, nil
	end
	local m = tpl:Clone()
	strip(m)
	local main: BasePart? = nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			if not main or d.Size.Magnitude > main.Size.Magnitude then
				main = d
			end
		end
	end
	if not main then
		m:Destroy()
		return nil, nil
	end
	if scale and scale ~= 1 then
		m:ScaleTo(m:GetScale() * scale)
	end
	local box, size = m:GetBoundingBox()
	local pivot = m:GetPivot()
	local base = pivot:ToObjectSpace(box * CFrame.new(0, -size.Y / 2, 0))
	m:PivotTo(cf * CFrame.new(-base.Position))
	m.Parent = parent
	return m, main
end

-- Furniture (part-built, cheap) ---------------------------------------------------------------------

-- A footlocker at floor CFrame `cf` (front = -Z). Returns body, lid, lid-open CFrame.
function Kit.footlocker(parent: Instance, cf: CFrame, color: Color3?): (BasePart, BasePart, CFrame)
	local col = color or Color3.fromRGB(58, 70, 54)
	local body =
		Kit.part(parent, Vector3.new(3, 1.5, 1.7), cf * CFrame.new(0, 0.75, 0), col, M.Wood, { Name = "Footlocker" })
	local lid = Kit.part(
		parent,
		Vector3.new(3.05, 0.25, 1.75),
		cf * CFrame.new(0, 1.62, 0),
		col:Lerp(Color3.new(0, 0, 0), 0.2),
		M.Wood,
		{
			Name = "Lid",
			CanCollide = false,
		}
	)
	Kit.deco(parent, Vector3.new(0.4, 0.35, 0.1), cf * CFrame.new(0, 1.35, -0.88), C.Chrome, M.Metal)
	local hinge = cf * CFrame.new(0, 1.62, 0.85)
	local open = hinge * CFrame.Angles(math.rad(-100), 0, 0) * hinge:Inverse() * lid.CFrame
	return body, lid, open
end

-- A metal bunk bed (two mattresses) at floor CFrame `cf`, long axis along X. Returns the frame.
function Kit.bunk(parent: Instance, cf: CFrame, blanket: Color3?): BasePart
	local m = Kit.model("Bunk", parent)
	local iron = C.Iron
	for _, x in { -3.3, 3.3 } do
		for _, z in { -1.4, 1.4 } do
			Kit.part(m, Vector3.new(0.25, 6.2, 0.25), cf * CFrame.new(x, 3.1, z), iron, M.Metal)
		end
	end
	local lower =
		Kit.part(m, Vector3.new(6.8, 0.6, 3), cf * CFrame.new(0, 1.6, 0), C.Mattress, M.Fabric, { Name = "Mattress" })
	Kit.part(m, Vector3.new(6.8, 0.6, 3), cf * CFrame.new(0, 4.6, 0), C.Mattress, M.Fabric, { Name = "Mattress" })
	Kit.deco(m, Vector3.new(4.2, 0.2, 3.05), cf * CFrame.new(0.9, 1.95, 0), blanket or C.Blanket, M.Fabric)
	Kit.deco(
		m,
		Vector3.new(3.4, 0.2, 3.05),
		cf * CFrame.new(1.4, 4.95, 0),
		(blanket or C.Blanket):Lerp(C.Canvas, 0.4),
		M.Fabric
	)
	Kit.deco(m, Vector3.new(1.3, 0.4, 2.2), cf * CFrame.new(-2.6, 2.1, 0), C.Paper, M.Fabric)
	for _, y in { 1.25, 4.25 } do
		for _, z in { -1.4, 1.4 } do
			Kit.part(m, Vector3.new(6.8, 0.2, 0.2), cf * CFrame.new(0, y, z), iron, M.Metal)
		end
	end
	return lower
end

-- A plain table (top at height h) at floor CFrame `cf`.
function Kit.table(parent: Instance, cf: CFrame, w: number, d: number, h: number?, color: Color3?): BasePart
	local hh = h or 2.8
	local col = color or C.Plank
	local top =
		Kit.part(parent, Vector3.new(w, 0.3, d), cf * CFrame.new(0, hh - 0.15, 0), col, M.Wood, { Name = "Table" })
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			Kit.part(
				parent,
				Vector3.new(0.3, hh - 0.3, 0.3),
				cf * CFrame.new(x * (w / 2 - 0.4), (hh - 0.3) / 2, z * (d / 2 - 0.4)),
				col:Lerp(C.LogDark, 0.3),
				M.Wood
			)
		end
	end
	return top
end

-- A bench (seat at 1.6) at floor CFrame `cf`, long along X.
function Kit.bench(parent: Instance, cf: CFrame, w: number, color: Color3?)
	local col = color or C.Plank
	Kit.part(parent, Vector3.new(w, 0.3, 1.3), cf * CFrame.new(0, 1.55, 0), col, M.Wood, { Name = "Bench" })
	for _, x in { -1, 1 } do
		Kit.part(
			parent,
			Vector3.new(0.3, 1.4, 1.1),
			cf * CFrame.new(x * (w / 2 - 0.5), 0.7, 0),
			col:Lerp(C.LogDark, 0.3),
			M.Wood
		)
	end
end

-- A shelf unit against a wall (back toward +Z) at floor CFrame `cf`: w wide, h tall, n shelves.
-- Returns the body (good to make searchable).
function Kit.shelves(parent: Instance, cf: CFrame, w: number, h: number, n: number, color: Color3?): BasePart
	local col = color or C.PlankDark
	local back =
		Kit.part(parent, Vector3.new(w, h, 0.2), cf * CFrame.new(0, h / 2, 0.6), col, M.Wood, { Name = "Shelves" })
	for _, s in { -1, 1 } do
		Kit.part(parent, Vector3.new(0.2, h, 1.4), cf * CFrame.new(s * (w / 2 - 0.1), h / 2, 0), col, M.Wood)
	end
	for i = 0, n do
		Kit.part(parent, Vector3.new(w, 0.15, 1.4), cf * CFrame.new(0, 0.1 + i * (h - 0.2) / n, 0), col, M.Wood)
	end
	return back
end

-- A desk with a drawer (searchable body) at floor CFrame `cf`.
function Kit.desk(parent: Instance, cf: CFrame, color: Color3?): (BasePart, BasePart)
	local col = color or C.PlankDark
	local top = Kit.part(parent, Vector3.new(5, 0.3, 2.6), cf * CFrame.new(0, 2.85, 0), col, M.Wood, { Name = "Desk" })
	local drawers = Kit.part(
		parent,
		Vector3.new(1.8, 2.7, 2.4),
		cf * CFrame.new(1.5, 1.35, 0),
		col:Lerp(C.LogDark, 0.2),
		M.Wood,
		{ Name = "Drawers" }
	)
	Kit.part(parent, Vector3.new(0.3, 2.7, 2.4), cf * CFrame.new(-2.3, 1.35, 0), col, M.Wood)
	for i = 0, 2 do
		Kit.deco(parent, Vector3.new(0.4, 0.12, 0.1), cf * CFrame.new(1.5, 0.5 + i * 0.85, -1.22), C.Chrome, M.Metal)
	end
	return top, drawers
end

-- A wardrobe / tall cabinet (2.8 × 1.8 × 7) at floor CFrame `cf`, doors on -Z.
function Kit.wardrobe(parent: Instance, cf: CFrame, color: Color3?): BasePart
	local col = color or C.PlankDark
	local body =
		Kit.part(parent, Vector3.new(3, 7, 1.8), cf * CFrame.new(0, 3.5, 0), col, M.Wood, { Name = "Wardrobe" })
	Kit.deco(parent, Vector3.new(0.05, 6.4, 0.06), cf * CFrame.new(0, 3.5, -0.92), C.LogDark, M.Wood)
	for _, s in { -1, 1 } do
		Kit.deco(parent, Vector3.new(0.12, 0.5, 0.1), cf * CFrame.new(s * 0.3, 3.6, -0.95), C.Chrome, M.Metal)
	end
	return body
end

-- A loose sheet of paper lying at `cf`.
function Kit.paper(parent: Instance, cf: CFrame, w: number?, h: number?): BasePart
	local p = Kit.part(
		parent,
		Vector3.new(w or 1.1, 0.05, h or 1.4),
		cf * CFrame.new(0, 0.025, 0),
		C.Paper,
		M.SmoothPlastic,
		{
			CanCollide = false,
			CastShadow = false,
			Name = "Note",
		}
	)
	return p
end

-- Out-contract helpers -----------------------------------------------------------------------------

function Kit.newOut(root: Instance): { [string]: any }
	return {
		Root = root,
		Containers = {},
		Notes = {},
		Doors = {},
		Hides = {},
		Nodes = {},
		Spots = {},
		Parts = {},
		Lights = {},
		Floors = {},
		Docks = {},
		Glass = {},
		Indoors = {},
		Footprints = {},
		Coins = {},
		Respawns = {}, -- { CFrame } safe spots to get back up at (porches, inside doors)
		Horns = {}, -- { BasePart } PA horn speakers (front face = the way they point)
		Rooms = {}, -- { [name]: { min, max } } same as Indoors, keyed (Objectives looks some up)
	}
end

function Kit.searchable(out, part: BasePart, label: string, area: string, extra: { [string]: any }?)
	local spec = { part = part, label = label, area = area }
	for k, v in extra or {} do
		spec[k] = v
	end
	table.insert(out.Containers, spec)
	return spec
end

function Kit.note(out, part: BasePart, title: string, text: string | () -> string, area: string)
	table.insert(out.Notes, { part = part, title = title, text = text, area = area })
end

-- A hinged door leaf in a doorway: `cf` = world CFrame at the bottom centre of the doorway, the
-- leaf hangs from its left edge (local -X) and swings toward -Z. Records it in out.Doors.
function Kit.door(
	parent: Instance,
	out,
	cf: CFrame,
	w: number,
	h: number,
	label: string,
	area: string,
	opts: { [string]: any }?
): Model
	local o = opts or {}
	local m = Kit.model("Door", parent)
	local col = o.color or C.Green
	local leaf = Kit.part(
		m,
		Vector3.new(w - 0.15, h - 0.1, 0.3),
		cf * CFrame.new(0, h / 2, 0),
		col,
		M.WoodPlanks,
		{ Name = "Leaf" }
	)
	-- Doorways the monster walks through: pathfinding ignores the leaf (it opens them itself).
	local mod = Instance.new("PathfindingModifier")
	mod.PassThrough = true
	mod.Parent = leaf
	Kit.deco(m, Vector3.new(0.3, 0.3, 0.5), cf * CFrame.new(w / 2 - 0.55, h * 0.47, 0), C.Chrome, M.Metal)
	if o.window then
		Kit.deco(
			m,
			Vector3.new(w * 0.45, h * 0.25, 0.32),
			cf * CFrame.new(0, h * 0.72, 0),
			C.Glass,
			M.Glass,
			{ Transparency = 0.5 }
		)
	end
	m.PrimaryPart = leaf
	table.insert(out.Doors, {
		model = m,
		hinge = cf * CFrame.new(-w / 2, 0, 0),
		label = label,
		key = o.key,
		angle = o.angle or -100,
		area = area,
		tag = o.tag,
		oneWay = o.oneWay,
	})
	return m
end

-- Monster patrol node at world position (stored at ground + 2, like Night 3).
function Kit.node(out, zone: string, p: Vector3)
	out.Nodes[zone] = out.Nodes[zone] or {}
	table.insert(out.Nodes[zone], p + Vector3.new(0, 2, 0))
end

-- A room box (world) clients and the rules use to tell "indoors".
function Kit.indoors(
	out,
	name: string,
	frame: CFrame,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number
)
	local a = frame * Vector3.new(x0, y0, z0)
	local b = frame * Vector3.new(x1, y1, z1)
	local c2 = frame * Vector3.new(x0, y0, z1)
	local d2 = frame * Vector3.new(x1, y1, z0)
	local mn = a:Min(b):Min(c2):Min(d2)
	local mx = a:Max(b):Max(c2):Max(d2)
	local box = { name = name, min = mn, max = mx }
	table.insert(out.Indoors, box)
	out.Rooms[name] = box
	return box
end

function Kit.footprint(out, c: Vector2, r: number)
	table.insert(out.Footprints, { c = c, r = r })
end

-- Hiding places (Survivors.registerLockers format) ---------------------------------------------------

local Config = require(ReplicatedStorage.Shared.Config)

local function finishHide(
	m: Model,
	door: BasePart,
	object: string,
	inside: CFrame,
	exit: CFrame,
	eye: CFrame,
	sound: string?,
	out
)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Hide"
	prompt.ObjectText = object
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.Parent = door
	CollectionService:AddTag(m, Config.Tags.Locker)
	m:SetAttribute("Occupied", false)
	if sound then
		m:SetAttribute("HideSound", sound)
	end
	m.PrimaryPart = door
	local att = Instance.new("Attachment")
	att.Name = "Eye"
	att.Parent = door
	att.WorldCFrame = eye
	local spot = { Model = m, Prompt = prompt, Inside = inside, Exit = exit, Eye = att }
	if out then
		table.insert(out.Hides, spot)
	end
	return spot
end
Kit.finishHide = finishHide

-- Under a bed / bunk: `cf` = floor CFrame at the bed's centre, long axis X; you slide under from
-- -Z. The "door" is an invisible part at the bed's edge.
function Kit.hideUnder(parent: Instance, cf: CFrame, out, object: string?): any
	local m = Kit.model("HideUnderBed", parent)
	local door = Kit.part(m, Vector3.new(5, 1.2, 0.2), cf * CFrame.new(0, 0.6, -1.6), Color3.new(), M.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Name = "Edge",
	})
	return finishHide(
		m,
		door,
		object or "Under the bunk",
		cf * CFrame.new(0, 0.9, 0) * CFrame.Angles(0, 0, math.rad(90)),
		cf * CFrame.new(0, 3, -3.6),
		cf * CFrame.new(0, 0.7, -1.2) * CFrame.Angles(math.rad(-4), 0, 0),
		"Pickup",
		out
	)
end

-- A wardrobe / locker you step into (`cf` floor, doors on -Z): builds the cabinet too.
function Kit.hideWardrobe(parent: Instance, cf: CFrame, out, object: string?, color: Color3?): any
	local m = Kit.model("HideWardrobe", parent)
	local col = color or C.PlankDark
	local W, D, H = 3.2, 2.2, 7.4
	Kit.part(m, Vector3.new(W, H, 0.2), cf * CFrame.new(0, H / 2, D / 2), col, M.Wood)
	for _, s in { -1, 1 } do
		Kit.part(m, Vector3.new(0.2, H, D), cf * CFrame.new(s * W / 2, H / 2, 0), col, M.Wood)
	end
	Kit.part(m, Vector3.new(W + 0.2, 0.25, D + 0.2), cf * CFrame.new(0, H, 0), col, M.Wood)
	Kit.part(m, Vector3.new(W, 0.25, D), cf * CFrame.new(0, 0.12, 0), col, M.Wood)
	local door: BasePart? = nil
	for _, s in { -1, 1 } do
		local leaf = Kit.part(
			m,
			Vector3.new(W / 2 - 0.05, H - 0.5, 0.12),
			cf * CFrame.new(s * W / 4, H / 2, -D / 2),
			col:Lerp(C.Plank, 0.2),
			M.Wood
		)
		door = door or leaf
		for i = 0, 3 do
			Kit.deco(
				m,
				Vector3.new(W / 2 - 0.4, 0.08, 0.14),
				cf * CFrame.new(s * W / 4, 4.7 + i * 0.24, -D / 2 - 0.03),
				C.LogDark,
				M.Wood
			)
		end
	end
	return finishHide(
		m,
		door :: BasePart,
		object or "Wardrobe",
		cf * CFrame.new(0, 3.1, 0.1),
		cf * CFrame.new(0, 3.1, -D / 2 - 2.3),
		cf * CFrame.new(0, 4.9, -D / 2 + 0.3),
		"DoorCreak",
		out
	)
end

-- An upturned canoe on the beach (`cf` = ground at its middle, long axis X): crawl under it.
function Kit.hideCanoe(parent: Instance, cf: CFrame, out, color: Color3?): any
	local m = Kit.model("HideCanoe", parent)
	local col = color or Color3.fromRGB(150, 60, 40)
	-- Hull: a long low ridge (upside down), ends tapering.
	Kit.part(m, Vector3.new(12, 0.3, 3), cf * CFrame.new(0, 2.05, 0), col, M.Wood, { Name = "Hull" })
	for _, s in { -1, 1 } do
		Kit.part(
			m,
			Vector3.new(12, 1.9, 0.25),
			cf * CFrame.new(0, 1.05, s * 1.45) * CFrame.Angles(s * math.rad(-12), 0, 0),
			col,
			M.Wood
		)
		Kit.wedge(
			m,
			Vector3.new(2.8, 1.9, 2.4),
			cf * CFrame.new(s * 7.1, 1.05, 0) * CFrame.Angles(0, s * math.rad(-90), 0),
			col,
			M.Wood
		)
	end
	local door = Kit.part(m, Vector3.new(6, 1.4, 0.2), cf * CFrame.new(0, 0.7, -1.7), Color3.new(), M.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Name = "Edge",
	})
	return finishHide(
		m,
		door,
		"Under the canoe",
		cf * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
		cf * CFrame.new(0, 3, -4),
		cf * CFrame.new(0, 0.7, -1.1),
		"Pickup",
		out
	)
end

return Kit
