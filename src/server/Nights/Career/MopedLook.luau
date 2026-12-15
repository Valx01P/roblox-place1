-- ModuleScript → Server.Nights.Career.MopedLook
-- What a moped looks like (docs/CAREER.md; 2026-12-15, the owner: "we should have like mopeds in
-- the game around houses sometimes", and of everything new: "ensure it looks good and not too
-- blocky or simplistic"). A small step-through of no make at all, built from parts here (the
-- Creator Store file has none): two spoked wheels, a fork under a rounded nose, a leg shield, a
-- floorboard, a two-step saddle over a rounded tail, bars with grips, levers and two mirrors, a
-- round headlight and a tail lamp, an engine case, an exhaust, a grab rail, a blank plate and a
-- side stand. No name, badge or mark of any real maker on it.
--   MopedLook.build(paint?) -> Model: the template server Career/Moped hands to FreeCar.spawn. Its
--     frame: the ground under its middle, nose -Z, the rider's right +X. An invisible "Root"
--     (PrimaryPart), an invisible "Hull" (all of it that's solid: FreeCar's body box), two Seats
--     ("DriveSeat", "Pillion"), and the rest for show. What moves is marked by the attribute
--     Group: "Fork" (turns with the bars), "WheelF" / "WheelR" (roll), "Stand" (folds); none: the
--     body. The part each group hangs off is named Fork, RollF, RollR, Stand, and the body's is
--     Frame. Career/Moped puts the joints in once FreeCar has rigged it (MopedLook.Joints: where
--     each turns, in that frame); client Career/Moped moves them.
--   MopedLook.loot(paint?) -> Model, BasePart: the same as a thing to carry (Career/LootLooks'
--     pack "Moped"): no seats, no root, and one invisible box, the handle, that's solid.
--   MopedLook.paint(seed) -> number: which of PAINTS a town's dice give.
-- Lamps: "Headlight" and "Taillight" are the names FreeCar's rig reads as lenses.

local MopedLook = {}

-- The paint the next MopedLook.loot is to wear (Career/LootLooks' pack reads and clears it: a
-- kind's look is asked for by its id alone). nil: the first.
MopedLook.nextPaint = nil :: number?

local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local GLASS = Enum.Material.Glass
local RUBBER = Enum.Material.Rubber
local LEATHER = Enum.Material.Leather

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- The body's colour, the saddle's, and the stripe's.
local PAINTS: { { body: Color3, seat: Color3, trim: Color3 } } = {
	{ body = rgb(126, 190, 172), seat = rgb(150, 108, 72), trim = rgb(236, 228, 206) }, -- mint, tan
	{ body = rgb(172, 44, 40), seat = rgb(30, 30, 32), trim = rgb(232, 226, 210) }, -- red, black
	{ body = rgb(228, 216, 186), seat = rgb(84, 52, 38), trim = rgb(150, 44, 40) }, -- cream, brown
	{ body = rgb(88, 140, 190), seat = rgb(40, 38, 40), trim = rgb(236, 232, 220) }, -- blue, black
	{ body = rgb(212, 164, 50), seat = rgb(52, 40, 34), trim = rgb(40, 40, 44) }, -- mustard, brown
	{ body = rgb(36, 38, 42), seat = rgb(120, 78, 50), trim = rgb(196, 160, 84) }, -- black, tan
}
MopedLook.PAINTS = PAINTS

local TYRE = rgb(22, 22, 24)
local CHROME = rgb(196, 198, 204)
local STEEL = rgb(112, 114, 120)
local DARK = rgb(44, 44, 48)
local BLACK = rgb(26, 26, 28)

local R = 0.68 -- a wheel's radius
local AXLE_F = Vector3.new(0, R, -1.9)
local AXLE_R = Vector3.new(0, R, 1.75)
local RAKE = math.rad(24) -- the fork's, back from upright
local HEAD = Vector3.new(0, 2.45, -1.1) -- a point on the steering axis
local STAND_TOP = Vector3.new(-0.22, 0.66, 0.1)
local STAND_FOOT = Vector3.new(-0.74, 0.04, 0.24)

-- A point on the steering axis at height `y`.
local function onAxis(y: number): Vector3
	return Vector3.new(0, y, HEAD.Z + (y - HEAD.Y) * math.tan(RAKE))
end

-- Where each group turns, in the model's frame (Career/Moped: the joints).
--   Lean: about its Z, on the ground under the middle. Steer: about its Y, the fork's axis.
--   Stand: about its X, at the stand's top (its -Y runs down the leg). Axles: about their X.
local function standPivot(): CFrame
	local leg = (STAND_FOOT - STAND_TOP).Unit
	local hinge = leg:Cross(Vector3.zAxis).Unit
	return CFrame.fromMatrix(STAND_TOP, hinge, -leg, hinge:Cross(-leg))
end
MopedLook.Joints = {
	Lean = CFrame.new(0, 0, 0),
	Steer = CFrame.new(HEAD) * CFrame.Angles(RAKE, 0, 0),
	Stand = standPivot(),
	WheelF = CFrame.new(AXLE_F),
	WheelR = CFrame.new(AXLE_R),
	Radius = R,
}

type Maker = {
	model: Model,
	group: string?,
}

local function new(
	k: Maker,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or SMOOTH
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = size.Magnitude > 0.8
	p:SetAttribute("Group", k.group or "Body")
	p.Parent = k.model
	return p
end

local function box(
	k: Maker,
	name: string,
	sx: number,
	sy: number,
	sz: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	return new(k, name, Vector3.new(sx, sy, sz), cf, color, material)
end

-- A round bar from `a` to `b`, `d` thick (a cylinder's own axis is its X).
local function rod(
	k: Maker,
	name: string,
	a: Vector3,
	b: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material?
): Part
	local dir = (b - a).Unit
	local up = if math.abs(dir.Y) > 0.98 then Vector3.zAxis else Vector3.yAxis
	local cf = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.rad(90), 0)
	return new(k, name, Vector3.new((b - a).Magnitude, d, d), cf, color, material, Enum.PartType.Cylinder)
end

-- A round plate `d` across and `t` thick, its face along `n`.
local function disc(
	k: Maker,
	name: string,
	at: Vector3,
	n: Vector3,
	d: number,
	t: number,
	color: Color3,
	material: Enum.Material?
): Part
	local u = n.Unit
	return rod(k, name, at - u * (t / 2), at + u * (t / 2), d, color, material)
end

-- A mudguard: `n` flat pieces round `axle`, `r` out from it, from `a0` to `a1` degrees up and
-- over from straight ahead.
local function guard(k: Maker, axle: Vector3, r: number, a0: number, a1: number, n: number, wide: number, color: Color3)
	local span = math.rad(a1 - a0) / n
	for i = 1, n do
		local a = math.rad(a0) + span * (i - 0.5)
		local out = Vector3.new(0, math.sin(a), -math.cos(a))
		local along = Vector3.new(0, math.cos(a), math.sin(a))
		local c = axle + out * r
		local len = 2 * r * math.tan(span / 2) + 0.05
		new(k, "Guard", Vector3.new(wide, 0.06, len), CFrame.lookAt(c, c + along, out), color)
	end
end

-- A wheel on `axle`: the tyre (the group's own part, `name`), a rim, three spokes across it (so
-- it's seen to turn) and a hub.
local function wheel(k: Maker, name: string, axle: Vector3)
	local at = CFrame.new(axle)
	new(k, name, Vector3.new(0.36, R * 2, R * 2), at, TYRE, RUBBER, Enum.PartType.Cylinder)
	new(k, "Hoop", Vector3.new(0.38, 0.86, 0.86), at, CHROME, METAL, Enum.PartType.Cylinder)
	for i = 0, 2 do
		box(k, "Spoke", 0.4, 0.8, 0.07, at * CFrame.Angles(math.rad(60 * i), 0, 0), STEEL, METAL)
	end
	new(k, "Hub", Vector3.new(0.46, 0.26, 0.26), at, DARK, METAL, Enum.PartType.Cylinder)
end

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function make(paint: number?): Model
	local c = PAINTS[math.clamp(math.floor(paint or 1), 1, #PAINTS)]
	local model = Instance.new("Model")
	model.Name = "Moped"
	local k: Maker = { model = model, group = nil }

	-- The body ---------------------------------------------------------------------------------
	box(k, "Frame", 0.34, 0.2, 2.9, CFrame.new(0, 0.72, -0.2), DARK, METAL)
	-- (the leg shield: a hair forward at the top, its edge rolled, a raised rib down its face)
	local shield = CFrame.new(0, 1.735, -1.07) * CFrame.Angles(math.rad(-5.8), 0, 0)
	box(k, "Shield", 1.06, 1.78, 0.12, shield, c.body)
	rod(k, "ShieldRoll", v(-0.53, 2.62, -1.16), v(0.53, 2.62, -1.16), 0.15, c.body)
	box(k, "ShieldRib", 0.16, 1.5, 0.05, shield * CFrame.new(0, -0.06, -0.075), c.trim)
	for _, s in { -1, 1 } do
		-- (its sides rounded off, and a small amber lamp on each)
		rod(k, "ShieldEdge", v(s * 0.53, 0.9, -0.985), v(s * 0.53, 2.6, -1.158), 0.12, c.body)
		disc(k, "Amber", v(s * 0.4, 2.3, -1.2), v(0, 0, -1), 0.14, 0.05, rgb(232, 150, 40), GLASS)
	end
	-- (the nose over the fork)
	rod(k, "Nose", v(0, 1.78, -1.48), v(0, 2.5, -1.16), 0.44, c.body)
	new(k, "NoseTip", v(0.44, 0.44, 0.44), CFrame.new(0, 1.78, -1.48), c.body, SMOOTH, Enum.PartType.Ball)
	-- (the floorboard and its mat)
	box(k, "Floor", 0.92, 0.14, 1.56, CFrame.new(0, 0.86, -0.25), c.body)
	box(k, "Mat", 0.78, 0.03, 1.3, CFrame.new(0, 0.945, -0.27), BLACK, RUBBER)
	for i = 0, 4 do
		box(k, "MatRib", 0.7, 0.02, 0.05, CFrame.new(0, 0.965, -0.77 + i * 0.25), rgb(40, 40, 42), RUBBER)
	end
	for _, s in { -1, 1 } do
		rod(k, "FloorEdge", v(s * 0.46, 0.86, -1.0), v(s * 0.46, 0.86, 0.5), 0.14, c.body)
	end
	-- (the tail: under the saddle, round at the back, sloped down to the floor in front)
	box(k, "Rump", 0.98, 0.9, 1.7, CFrame.new(0, 1.42, 1.25), c.body)
	rod(k, "RumpEnd", v(-0.49, 1.42, 2.1), v(0.49, 1.42, 2.1), 0.9, c.body)
	local slope = Instance.new("WedgePart")
	slope.Name = "RumpSlope"
	slope.Size = v(0.98, 0.9, 0.56)
	slope.CFrame = CFrame.new(0, 1.42, 0.12)
	slope.Color = c.body
	slope.Material = SMOOTH
	slope.Anchored = true
	slope.CanCollide = false
	slope.CanQuery = false
	slope.CanTouch = false
	slope:SetAttribute("Group", "Body")
	slope.Parent = model
	for _, s in { -1, 1 } do
		box(k, "Stripe", 0.02, 0.07, 1.9, CFrame.new(s * 0.495, 1.66, 1.2), c.trim)
		for i = 0, 2 do
			box(k, "Vent", 0.02, 0.05, 0.5, CFrame.new(s * 0.495, 1.24 + i * 0.1, 1.45), DARK)
		end
	end
	-- (the saddle: the rider's, and a step up for whoever's behind)
	box(k, "Saddle", 0.84, 0.22, 1.05, CFrame.new(0, 1.99, 0.66), c.seat, LEATHER)
	rod(k, "SaddleNose", v(-0.42, 1.99, 0.135), v(0.42, 1.99, 0.135), 0.22, c.seat, LEATHER)
	box(k, "SaddleBack", 0.84, 0.28, 0.95, CFrame.new(0, 2.04, 1.65), c.seat, LEATHER)
	rod(k, "SaddleEnd", v(-0.42, 2.04, 2.125), v(0.42, 2.04, 2.125), 0.28, c.seat, LEATHER)
	box(k, "SaddleBand", 0.86, 0.05, 0.06, CFrame.new(0, 2.1, 1.19), c.trim)
	-- (the grab rail)
	for _, s in { -1, 1 } do
		rod(k, "Grab", v(s * 0.36, 1.96, 1.95), v(s * 0.36, 2.04, 2.52), 0.06, CHROME, METAL)
	end
	rod(k, "GrabEnd", v(-0.39, 2.04, 2.52), v(0.39, 2.04, 2.52), 0.06, CHROME, METAL)
	-- (the tail lamp, the plate on its flap: blank)
	box(k, "Taillight", 0.44, 0.2, 0.1, CFrame.new(0, 1.58, 2.52), rgb(170, 22, 18), GLASS)
	box(k, "LampRim", 0.5, 0.26, 0.06, CFrame.new(0, 1.58, 2.48), CHROME, METAL)
	box(k, "Flap", 0.5, 0.56, 0.05, CFrame.new(0, 1.0, 2.5) * CFrame.Angles(math.rad(12), 0, 0), DARK)
	box(k, "Plate", 0.56, 0.3, 0.03, CFrame.new(0, 1.1, 2.555) * CFrame.Angles(math.rad(12), 0, 0), rgb(228, 228, 220))
	guard(k, AXLE_R, R + 0.14, 70, 170, 4, 0.5, DARK)
	-- (the engine on the left, its round cover, the exhaust on the right, a shock each side)
	box(k, "Engine", 0.26, 0.42, 1.35, CFrame.new(-0.33, 0.72, 1.1), rgb(72, 74, 78), METAL)
	disc(k, "Cover", v(-0.49, 0.72, 0.72), v(-1, 0, 0), 0.62, 0.08, rgb(104, 106, 110), METAL)
	disc(k, "CoverCap", v(-0.53, 0.72, 0.72), v(-1, 0, 0), 0.26, 0.05, CHROME, METAL)
	disc(k, "AxleCap", v(-0.48, R, 1.75), v(-1, 0, 0), 0.4, 0.07, rgb(104, 106, 110), METAL)
	rod(k, "Exhaust", v(0.42, 0.64, 0.85), v(0.42, 0.8, 2.3), 0.27, rgb(150, 152, 158), METAL)
	rod(k, "ExhaustPipe", v(0.3, 0.7, 0.2), v(0.42, 0.64, 0.9), 0.1, STEEL, METAL)
	rod(k, "ExhaustTip", v(0.42, 0.8, 2.28), v(0.42, 0.82, 2.46), 0.13, DARK, METAL)
	box(
		k,
		"ExhaustShield",
		0.04,
		0.2,
		0.8,
		CFrame.new(0.57, 0.74, 1.6) * CFrame.Angles(math.rad(-6), 0, 0),
		CHROME,
		METAL
	)
	for _, s in { -1, 1 } do
		rod(k, "Shock", v(s * 0.3, 0.74, 1.75), v(s * 0.38, 1.3, 1.5), 0.11, rgb(176, 40, 36), METAL)
	end
	wheel({ model = model, group = "WheelR" }, "RollR", AXLE_R)

	-- The fork: everything that turns with the bars ---------------------------------------------
	k = { model = model, group = "Fork" }
	rod(k, "Fork", onAxis(1.45), onAxis(3.08), 0.16, DARK, METAL)
	for _, s in { -1, 1 } do
		rod(k, "ForkLeg", v(s * 0.27, R, AXLE_F.Z), v(s * 0.27, 1.5, onAxis(1.5).Z), 0.1, CHROME, METAL)
		disc(k, "ForkCap", v(s * 0.3, R, AXLE_F.Z), v(s, 0, 0), 0.2, 0.06, STEEL, METAL)
	end
	box(k, "ForkBridge", 0.68, 0.1, 0.16, CFrame.new(onAxis(1.5)), STEEL, METAL)
	guard(k, AXLE_F, R + 0.13, 30, 168, 5, 0.46, c.body)
	-- (the lamp's housing on the bars, the lamp, its ring, the dial on top)
	new(k, "Housing", v(0.72, 0.72, 0.72), CFrame.new(0, 3.0, -1.0), c.body, SMOOTH, Enum.PartType.Ball)
	disc(k, "LampRing", v(0, 3.0, -1.31), v(0, 0, -1), 0.6, 0.08, CHROME, METAL)
	disc(k, "Headlight", v(0, 3.0, -1.35), v(0, 0, -1), 0.5, 0.08, rgb(255, 244, 214), GLASS)
	disc(k, "DialRim", v(0, 3.34, -0.9), v(0, 0.85, 0.53), 0.36, 0.05, CHROME, METAL)
	disc(k, "Dial", v(0, 3.36, -0.888), v(0, 0.85, 0.53), 0.3, 0.04, rgb(232, 228, 214))
	rod(k, "Bars", v(-0.98, 3.12, -0.8), v(0.98, 3.12, -0.8), 0.1, CHROME, METAL)
	for _, s in { -1, 1 } do
		-- (Side: which hand's it is, -1 the left: client Career/Moped puts the rider's hands on them)
		rod(k, "Grip", v(s * 0.62, 3.12, -0.8), v(s * 1.0, 3.12, -0.8), 0.17, BLACK, RUBBER):SetAttribute("Side", s)
		rod(k, "Lever", v(s * 0.56, 3.12, -0.9), v(s * 0.94, 3.1, -0.97), 0.045, CHROME, METAL)
		rod(k, "MirrorStalk", v(s * 0.5, 3.12, -0.8), v(s * 0.74, 3.66, -0.74), 0.05, CHROME, METAL)
		disc(k, "MirrorBack", v(s * 0.76, 3.74, -0.75), v(0, 0, 1), 0.32, 0.06, DARK)
		local glass = disc(k, "Mirror", v(s * 0.76, 3.74, -0.715), v(0, 0, 1), 0.27, 0.02, rgb(186, 204, 216), GLASS)
		glass.Reflectance = 0.35
	end
	wheel({ model = model, group = "WheelF" }, "RollF", AXLE_F)

	-- The side stand, down ----------------------------------------------------------------------
	k = { model = model, group = "Stand" }
	rod(k, "Stand", STAND_TOP, STAND_FOOT, 0.07, DARK, METAL)
	box(k, "StandFoot", 0.2, 0.04, 0.14, CFrame.new(STAND_FOOT), DARK, METAL)
	return model
end

-- The template FreeCar rigs: the look, a root, its one solid box, two seats.
function MopedLook.build(paint: number?): Model
	local model = make(paint)
	local k: Maker = { model = model, group = nil }
	local root = box(k, "Root", 1, 1, 1, CFrame.new(0, 0, 0), BLACK)
	root.Transparency = 1
	root.CastShadow = false
	root:SetAttribute("Group", nil)
	model.PrimaryPart = root
	-- (All of it that's solid, from the ground up to the saddle; a hair longer at the back, so
	-- the rider's seat is ahead of its middle: FreeCar's rig takes a driver's seat only there.)
	local hull = box(k, "Hull", 1.2, 2.2, 5.2, CFrame.new(0, 1.1, 0.1), BLACK)
	hull.Transparency = 1
	hull.CastShadow = false
	hull.CanCollide = true
	hull.CanQuery = true
	hull:SetAttribute("Group", nil)
	for _, s in { { "DriveSeat", 2.1, 0.55 }, { "Pillion", 2.18, 1.62 } } do
		local seat = Instance.new("Seat")
		seat.Name = s[1] :: string
		seat.Size = v(0.8, 0.1, 0.8)
		seat.CFrame = CFrame.new(0, s[2] :: number, s[3] :: number)
		seat.Transparency = 1
		seat.Anchored = true
		seat.CanCollide = false
		seat.Parent = model
	end
	return model
end

-- The same, to carry: one solid box for a handle (Career/Loot welds the rest to it).
function MopedLook.loot(paint: number?): (Model, BasePart)
	local model = make(paint)
	local handle = box({ model = model, group = nil }, "Handle", 0.9, 2.0, 4.6, CFrame.new(0, 1.3, 0.1), BLACK)
	handle.Transparency = 1
	handle.CastShadow = false
	model.WorldPivot = CFrame.new(0, 0, 0)
	return model, handle
end

-- Which paint a town's dice give its k-th moped.
function MopedLook.paint(rng: Random): number
	return rng:NextInteger(1, #PAINTS)
end

return MopedLook
