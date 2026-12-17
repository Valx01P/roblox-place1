-- ModuleScript → Server.Nights.Career.BrawlGunLooks
-- What the town brawl's own guns look like (Shared.CareerBrawlGuns; server Career/BrawlGuns holds
-- them and shows them). Built here from plain shaped parts, nothing uploaded: one Model a gun in
-- the gun's own frame (the grip at the origin, the barrel along -Z, up +Y: server/Gun's), every
-- part welded to its "Grip". Each carries its weapon's colour (Shared's Colors).
--   the flak cannon     a fat barrel in an olive jacket with a hazard band, a slotted brake, a
--                       box of red-tipped shells slung on its left
--   the scatter gun     seven thin barrels in two brass clamps, a brass drum under it, a green
--                       feed light down its left
-- (Nothing stands on top of one: held to the eye, that's between you and who you're aiming at.)
--   the nova            a rod in three coils to a violet orb with four prongs round it
--   the seeker          two rails with a cyan orb riding between them
--   the napalm minigun  six barrels round a spindle that turn (a Motor6D, Shared's Spin: the
--                       client's Transform), a fuel tank under it with a hose, a pilot flame
--   the super laser     (Shared's BRAWL_SUPER_LASER) carried at the hip as the minigun is: an
--                       ivory body, a lit magenta rod in an open cage of four rails through three
--                       focusing rings to a white lens, a power cell on its left, cooling fins on
--                       its right
--   the spiral laser minigun   (Shared's BRAWL_SPIRAL_LASER) at the hip too: a graphite body with
--                       a gold band, a power cell on its left and a motor on its right, and three
--                       fat emitter barrels round a spindle that turns (the napalm minigun's
--                       Motor6D, Shared's Spin), each ending in a lit gold lens: a beam a barrel.
--                       They sit Shared's Spiral.Start from the bore, where the three strands begin
--   the giant laser     (Shared's BRAWL_GIANT_LASER) at the hip too, and the fattest of them: a
--                       navy body with a blue power cell down each side, a thick barrel through
--                       three lit coils, opening in a stepped bell round a white lens
-- BrawlGunLooks.build(id) -> Model?, its Grip, the muzzle (a point in that frame)

local Shared = require(game:GetService("ReplicatedStorage").Shared.CareerBrawlGuns)

local Looks = {}

local METAL = Enum.Material.Metal
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local RUBBER = Enum.Material.Rubber
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball
local ALONG = CFrame.Angles(0, math.rad(90), 0) -- a cylinder's axis (local X) down the barrel
local FIRE = "rbxasset://textures/particles/fire_main.dds" -- (built in)

local BLACK = Color3.fromRGB(30, 30, 33)
local STEEL = Color3.fromRGB(58, 60, 66)
local DARK = Color3.fromRGB(40, 41, 45)
local OLIVE = Color3.fromRGB(84, 96, 58)
local OLIVE_DARK = Color3.fromRGB(58, 68, 42)
local HAZARD = Color3.fromRGB(232, 190, 40)
local BRASS = Color3.fromRGB(186, 146, 70)
local GRAPHITE = Color3.fromRGB(52, 50, 62)
local NAVY = Color3.fromRGB(36, 44, 66)
local IVORY = Color3.fromRGB(220, 214, 200)
local TANK = Color3.fromRGB(150, 44, 30)
local C = Shared.Colors

type Piece = (
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	on: BasePart?
) -> Part

-- A new model and what adds a part to it: the first is its Grip, the rest are welded to that (or
-- to `on`, a part that moves by itself).
local function begin(id: string): (Model, Piece)
	local m = Instance.new("Model")
	m.Name = id
	local handle: Part? = nil
	local function piece(
		name: string,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?,
		on: BasePart?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = at
		local base: BasePart? = on or handle
		if base then
			local w = Instance.new("Weld")
			w.Name = "Fixed"
			w.Part0 = base
			w.Part1 = p
			w.C0 = base.CFrame:ToObjectSpace(at)
			w.Parent = p
		else
			handle = p -- (no PrimaryPart: the model's pivot stays the frame's origin, Looks.build)
		end
		p.Parent = m
		return p
	end
	return m, piece
end

-- What every one of them has: the grip, the trigger and its guard.
local function grip(piece: Piece): Part
	local handle = piece(
		"Grip",
		Vector3.new(0.13, 0.44, 0.2),
		CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
		BLACK,
		SMOOTH
	)
	piece("Guard", Vector3.new(0.035, 0.03, 0.2), CFrame.new(0, 0.02, -0.14), BLACK, SMOOTH)
	piece("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.08, -0.1), DARK, METAL)
	return handle
end

-- ...and the shouldered ones a stock and its pad.
local function furniture(piece: Piece, body: Color3): Part
	local handle = grip(piece)
	piece("Stock", Vector3.new(0.13, 0.28, 0.7), CFrame.new(0, 0.15, 0.58), body, SMOOTH)
	piece("ButtPad", Vector3.new(0.14, 0.36, 0.06), CFrame.new(0, 0.13, 0.96), DARK, RUBBER)
	return handle
end

local function glow(part: BasePart, color: Color3, range: number)
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = color
	light.Brightness = 1.1
	light.Range = range
	light.Shadows = false
	light.Parent = part
end

local BUILD: { [string]: (piece: Piece) -> (Part, Vector3) } = {}

function BUILD.BrawlFlak(piece: Piece): (Part, Vector3)
	local bore = 0.24
	local handle = furniture(piece, OLIVE_DARK)
	piece("Receiver", Vector3.new(0.26, 0.34, 1.0), CFrame.new(0, 0.22, -0.25), OLIVE, METAL)
	piece("Jacket", Vector3.new(0.7, 0.42, 0.42), CFrame.new(0, bore, -1.05) * ALONG, OLIVE, METAL, CYL)
	piece("Barrel", Vector3.new(0.86, 0.3, 0.3), CFrame.new(0, bore, -1.8) * ALONG, STEEL, METAL, CYL)
	piece("BandA", Vector3.new(0.09, 0.44, 0.44), CFrame.new(0, bore, -1.36) * ALONG, HAZARD, SMOOTH, CYL)
	piece("BandB", Vector3.new(0.09, 0.44, 0.44), CFrame.new(0, bore, -1.27) * ALONG, BLACK, SMOOTH, CYL)
	piece("Brake", Vector3.new(0.34, 0.46, 0.46), CFrame.new(0, bore, -2.3) * ALONG, DARK, METAL, CYL)
	piece("BrakeSlot", Vector3.new(0.5, 0.07, 0.12), CFrame.new(0, bore, -2.3), BLACK, SMOOTH)
	piece("Bore", Vector3.new(0.03, 0.22, 0.22), CFrame.new(0, bore, -2.47) * ALONG, BLACK, SMOOTH, CYL)
	-- (Slung low on the left: anything on top of a gun stands between your eye and who you're
	-- aiming at.)
	piece("ShellBox", Vector3.new(0.16, 0.24, 0.46), CFrame.new(-0.2, 0.18, -0.3), OLIVE_DARK, METAL)
	for i = 1, 3 do
		piece("Shell", Vector3.new(0.1, 0.1, 0.1), CFrame.new(-0.2, 0.32, -0.58 + i * 0.14), C.Flak, NEON, BALL)
	end
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.06, -1.0), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -2.5)
end

function BUILD.BrawlScatter(piece: Piece): (Part, Vector3)
	local bore = 0.22
	local handle = furniture(piece, BLACK)
	piece("Receiver", Vector3.new(0.24, 0.3, 0.84), CFrame.new(0, 0.2, -0.2), STEEL, METAL)
	piece("Drum", Vector3.new(0.3, 0.62, 0.62), CFrame.new(0, -0.17, -0.5), BRASS, METAL, CYL)
	piece("DrumHub", Vector3.new(0.34, 0.16, 0.16), CFrame.new(0, -0.17, -0.5), DARK, METAL, CYL)
	piece("Barrel", Vector3.new(1.36, 0.09, 0.09), CFrame.new(0, bore, -1.28) * ALONG, DARK, METAL, CYL)
	for i = 0, 5 do
		local a = i * math.pi / 3
		piece(
			"Barrel",
			Vector3.new(1.36, 0.09, 0.09),
			CFrame.new(math.cos(a) * 0.13, bore + math.sin(a) * 0.13, -1.28) * ALONG,
			DARK,
			METAL,
			CYL
		)
	end
	piece("ClampA", Vector3.new(0.09, 0.42, 0.42), CFrame.new(0, bore, -0.86) * ALONG, BRASS, METAL, CYL)
	piece("ClampB", Vector3.new(0.09, 0.42, 0.42), CFrame.new(0, bore, -1.7) * ALONG, BRASS, METAL, CYL)
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.08, -1.25), BLACK, SMOOTH)
	piece("Feed", Vector3.new(0.04, 0.05, 0.3), CFrame.new(-0.13, 0.28, -0.3), C.Tracer, NEON)
	piece("Sight", Vector3.new(0.05, 0.12, 0.05), CFrame.new(0, 0.5, -1.7), C.Tracer, NEON)
	return handle, Vector3.new(0, bore, -1.98)
end

function BUILD.BrawlNova(piece: Piece): (Part, Vector3)
	local bore = 0.22
	local handle = furniture(piece, GRAPHITE)
	piece("Body", Vector3.new(0.22, 0.28, 0.8), CFrame.new(0, 0.2, -0.2), GRAPHITE, METAL)
	piece("Rod", Vector3.new(0.86, 0.13, 0.13), CFrame.new(0, bore, -0.98) * ALONG, IVORY, METAL, CYL)
	for i = 1, 3 do
		piece("Coil", Vector3.new(0.09, 0.4, 0.4), CFrame.new(0, bore, -0.55 - i * 0.2) * ALONG, C.NovaGlow, METAL, CYL)
	end
	local orb = piece("Orb", Vector3.new(0.46, 0.46, 0.46), CFrame.new(0, bore, -1.66), C.NovaGlow, NEON, BALL)
	glow(orb, C.NovaGlow, 8)
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local out = Vector3.new(math.cos(a), math.sin(a), 0)
		local at = Vector3.new(0, bore, -1.52) + out * 0.3
		-- (Each leans in over the orb: its far end a little nearer the middle.)
		piece(
			"Prong",
			Vector3.new(0.05, 0.05, 0.62),
			CFrame.lookAt(at, at + Vector3.new(0, 0, -1) - out * 0.22),
			DARK,
			METAL
		)
		piece(
			"ProngTip",
			Vector3.new(0.08, 0.08, 0.08),
			CFrame.new(at + Vector3.new(0, 0, -0.3) - out * 0.07),
			C.Nova,
			NEON,
			BALL
		)
	end
	return handle, Vector3.new(0, bore, -1.66)
end

function BUILD.BrawlSeeker(piece: Piece): (Part, Vector3)
	local bore = 0.22
	local handle = furniture(piece, NAVY)
	piece("Body", Vector3.new(0.26, 0.3, 0.9), CFrame.new(0, 0.2, -0.2), NAVY, METAL)
	for _, side in { -1, 1 } do
		piece("Rail", Vector3.new(0.06, 0.12, 1.5), CFrame.new(side * 0.15, bore, -1.4), IVORY, METAL)
	end
	for i = 0, 2 do
		local z = -0.85 - i * 0.6
		piece("BracketTop", Vector3.new(0.38, 0.04, 0.08), CFrame.new(0, bore + 0.08, z), C.Seeker, METAL)
		piece("BracketLow", Vector3.new(0.38, 0.04, 0.08), CFrame.new(0, bore - 0.08, z), C.Seeker, METAL)
	end
	local orb = piece("Orb", Vector3.new(0.22, 0.22, 0.22), CFrame.new(0, bore, -1.15), C.Seeker, NEON, BALL)
	glow(orb, C.Seeker, 7)
	piece("Cell", Vector3.new(0.34, 0.13, 0.13), CFrame.new(-0.17, 0.24, -0.2) * ALONG, C.Seeker, NEON, CYL)
	piece("CellCap", Vector3.new(0.42, 0.1, 0.1), CFrame.new(-0.17, 0.24, -0.2) * ALONG, DARK, METAL, CYL)
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.06, -0.95), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -2.15)
end

function BUILD.BrawlNapalm(piece: Piece): (Part, Vector3)
	local bore = 0.24
	local handle = grip(piece)
	piece("Spade", Vector3.new(0.14, 0.34, 0.42), CFrame.new(0, 0.14, 0.42), BLACK, SMOOTH)
	piece("SpadePad", Vector3.new(0.16, 0.4, 0.06), CFrame.new(0, 0.14, 0.65), DARK, RUBBER)
	piece("Receiver", Vector3.new(0.36, 0.38, 0.9), CFrame.new(0, bore, -0.3), STEEL, METAL)
	piece("Motor", Vector3.new(0.46, 0.24, 0.24), CFrame.new(0.27, 0.2, -0.2) * ALONG, DARK, METAL, CYL)
	piece("CarryHandle", Vector3.new(0.06, 0.06, 0.5), CFrame.new(0, 0.56, -0.42), BLACK, METAL)
	piece("CarryPostBack", Vector3.new(0.06, 0.14, 0.06), CFrame.new(0, 0.47, -0.2), BLACK, METAL)
	piece("CarryPostFront", Vector3.new(0.06, 0.14, 0.06), CFrame.new(0, 0.47, -0.64), BLACK, METAL)
	piece("FrontGrip", Vector3.new(0.12, 0.32, 0.15), CFrame.new(0, -0.08, -1.3), BLACK, SMOOTH)
	piece("FrontGripMount", Vector3.new(0.14, 0.08, 0.2), CFrame.new(0, 0.08, -1.3), DARK, METAL)
	-- The fuel: a red tank slung beside the receiver, a band of the fire's colour, a hose up to it.
	piece("Tank", Vector3.new(0.9, 0.4, 0.4), CFrame.new(-0.36, -0.02, -0.34) * ALONG, TANK, METAL, CYL)
	piece("TankBand", Vector3.new(0.12, 0.42, 0.42), CFrame.new(-0.36, -0.02, -0.34) * ALONG, C.Napalm, NEON, CYL)
	piece("TankCap", Vector3.new(0.06, 0.3, 0.3), CFrame.new(-0.36, -0.02, -0.82) * ALONG, DARK, METAL, CYL)
	piece(
		"Hose",
		Vector3.new(0.07, 0.07, 0.4),
		CFrame.new(-0.26, 0.2, -0.62) * CFrame.Angles(math.rad(40), 0, math.rad(30)),
		BLACK,
		RUBBER
	)
	-- The barrels: all of them on the spindle, which turns on a Motor6D about the bore.
	local at = CFrame.new(0, bore, -1.72) * ALONG
	local spindle = piece("Spindle", Vector3.new(1.95, 0.09, 0.09), at, DARK, METAL, CYL)
	local fixed = spindle:FindFirstChild("Fixed")
	if fixed then
		fixed:Destroy() -- (its Motor6D holds it)
	end
	local spin = Instance.new("Motor6D")
	spin.Name = Shared.Spin
	spin.Part0 = handle
	spin.Part1 = spindle
	spin.C0 = handle.CFrame:ToObjectSpace(at)
	spin.Parent = spindle
	for i = 0, 5 do
		local a = i * math.pi / 3
		piece(
			"Barrel",
			Vector3.new(1.95, 0.08, 0.08),
			CFrame.new(math.cos(a) * 0.125, bore + math.sin(a) * 0.125, -1.72) * ALONG,
			DARK,
			METAL,
			CYL,
			spindle
		)
	end
	for _, z in { -0.8, -1.55, -2.58 } do
		piece("Clamp", Vector3.new(0.07, 0.38, 0.38), CFrame.new(0, bore, z) * ALONG, STEEL, METAL, CYL, spindle)
	end
	-- (One clamp's notch in the fire's colour: the turning is seen.)
	piece("Mark", Vector3.new(0.08, 0.1, 0.12), CFrame.new(0, bore + 0.19, -2.58), C.Napalm, NEON, nil, spindle)
	-- The pilot flame under the muzzle: lit while the gun's in hand (client/Avatar's held effects).
	local pilot =
		piece("Pilot", Vector3.new(0.09, 0.09, 0.09), CFrame.new(0, bore - 0.24, -2.66), C.NapalmCore, NEON, BALL)
	piece("PilotPipe", Vector3.new(0.05, 0.05, 0.5), CFrame.new(0, bore - 0.24, -2.4), DARK, METAL)
	local flame = Instance.new("ParticleEmitter")
	flame.Name = "PilotFlame"
	flame.Texture = FIRE
	flame.Color = ColorSequence.new(C.NapalmCore, C.Napalm)
	flame.LightEmission = 1
	flame.LightInfluence = 0
	flame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) })
	flame.Lifetime = NumberRange.new(0.18, 0.3)
	flame.Speed = NumberRange.new(0.6, 1.4)
	flame.SpreadAngle = Vector2.new(20, 20)
	flame.EmissionDirection = Enum.NormalId.Top
	flame.Rate = 14
	flame.Parent = pilot
	return handle, Vector3.new(0, bore, -2.72)
end

function BUILD.BrawlLaser(piece: Piece): (Part, Vector3)
	local bore = 0.24
	local handle = grip(piece)
	piece("Spade", Vector3.new(0.14, 0.34, 0.42), CFrame.new(0, 0.14, 0.42), BLACK, SMOOTH)
	piece("SpadePad", Vector3.new(0.16, 0.4, 0.06), CFrame.new(0, 0.14, 0.65), DARK, RUBBER)
	piece("Body", Vector3.new(0.3, 0.36, 0.96), CFrame.new(0, 0.22, -0.24), IVORY, SMOOTH)
	piece("BodyUnder", Vector3.new(0.24, 0.1, 0.9), CFrame.new(0, 0.02, -0.3), DARK, METAL)
	piece("BodyBand", Vector3.new(0.31, 0.06, 0.5), CFrame.new(0, 0.3, -0.3), C.Laser, NEON)
	-- The emitter: a lit rod in an open cage of four rails, through three rings, to the lens.
	local rod = piece("Rod", Vector3.new(1.6, 0.13, 0.13), CFrame.new(0, bore, -1.5) * ALONG, C.Laser, NEON, CYL)
	glow(rod, C.Laser, 7)
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		piece(
			"Rail",
			Vector3.new(0.05, 0.05, 1.6),
			CFrame.new(math.cos(a) * 0.17, bore + math.sin(a) * 0.17, -1.5),
			DARK,
			METAL
		)
	end
	for i = 0, 2 do
		local z = -0.86 - i * 0.56
		piece("Ring", Vector3.new(0.1, 0.5, 0.5), CFrame.new(0, bore, z) * ALONG, STEEL, METAL, CYL)
		piece("RingLight", Vector3.new(0.03, 0.53, 0.53), CFrame.new(0, bore, z - 0.06) * ALONG, C.Laser, NEON, CYL)
	end
	piece("Collar", Vector3.new(0.16, 0.56, 0.56), CFrame.new(0, bore, -2.34) * ALONG, BLACK, METAL, CYL)
	local lens = piece("Lens", Vector3.new(0.34, 0.34, 0.34), CFrame.new(0, bore, -2.42), C.LaserCore, NEON, BALL)
	glow(lens, C.Laser, 9)
	-- (Low on its left and right: nothing stands on top, between your eye and who you're aiming at.)
	piece("Cell", Vector3.new(0.5, 0.17, 0.17), CFrame.new(-0.21, 0.2, -0.3) * ALONG, C.Laser, NEON, CYL)
	piece("CellCapBack", Vector3.new(0.08, 0.21, 0.21), CFrame.new(-0.21, 0.2, -0.02) * ALONG, DARK, METAL, CYL)
	piece("CellCapFront", Vector3.new(0.08, 0.21, 0.21), CFrame.new(-0.21, 0.2, -0.58) * ALONG, DARK, METAL, CYL)
	for i = 0, 3 do
		piece("Fin", Vector3.new(0.12, 0.24, 0.03), CFrame.new(0.2, 0.22, -0.08 - i * 0.14), STEEL, METAL)
	end
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.1, -1.1), BLACK, SMOOTH)
	piece("ForegripMount", Vector3.new(0.1, 0.12, 0.2), CFrame.new(0, 0.05, -1.1), DARK, METAL)
	return handle, Vector3.new(0, bore, -2.6)
end

function BUILD.BrawlSpiral(piece: Piece): (Part, Vector3)
	local bore = 0.24
	local row = Shared.Row.BrawlSpiral
	local ring: number = (row and row.Spiral and row.Spiral.Start) or 0.16
	local handle = grip(piece)
	piece("Spade", Vector3.new(0.14, 0.34, 0.42), CFrame.new(0, 0.14, 0.42), BLACK, SMOOTH)
	piece("SpadePad", Vector3.new(0.16, 0.4, 0.06), CFrame.new(0, 0.14, 0.65), DARK, RUBBER)
	piece("Body", Vector3.new(0.34, 0.38, 0.92), CFrame.new(0, bore, -0.28), GRAPHITE, METAL)
	piece("BodyBand", Vector3.new(0.35, 0.07, 0.5), CFrame.new(0, 0.34, -0.3), C.Spiral, NEON)
	piece("Motor", Vector3.new(0.44, 0.24, 0.24), CFrame.new(0.27, 0.2, -0.2) * ALONG, DARK, METAL, CYL)
	-- (Low on its left: nothing stands on top, between your eye and who you're aiming at.)
	piece("Cell", Vector3.new(0.5, 0.18, 0.18), CFrame.new(-0.24, 0.16, -0.3) * ALONG, C.Spiral, NEON, CYL)
	piece("CellCapBack", Vector3.new(0.08, 0.22, 0.22), CFrame.new(-0.24, 0.16, -0.02) * ALONG, DARK, METAL, CYL)
	piece("CellCapFront", Vector3.new(0.08, 0.22, 0.22), CFrame.new(-0.24, 0.16, -0.58) * ALONG, DARK, METAL, CYL)
	piece("FrontGrip", Vector3.new(0.12, 0.32, 0.15), CFrame.new(0, -0.08, -1.2), BLACK, SMOOTH)
	piece("FrontGripMount", Vector3.new(0.14, 0.08, 0.2), CFrame.new(0, 0.08, -1.2), DARK, METAL)
	piece("Collar", Vector3.new(0.14, 0.56, 0.56), CFrame.new(0, bore, -0.78) * ALONG, STEEL, METAL, CYL)
	-- The barrels: all three on the spindle, which turns on a Motor6D about the bore.
	local at = CFrame.new(0, bore, -1.7) * ALONG
	local spindle = piece("Spindle", Vector3.new(1.8, 0.1, 0.1), at, C.Spiral, NEON, CYL)
	local fixed = spindle:FindFirstChild("Fixed")
	if fixed then
		fixed:Destroy() -- (its Motor6D holds it)
	end
	local spin = Instance.new("Motor6D")
	spin.Name = Shared.Spin
	spin.Part0 = handle
	spin.Part1 = spindle
	spin.C0 = handle.CFrame:ToObjectSpace(at)
	spin.Parent = spindle
	for i = 0, 2 do
		-- (The first straight over the bore: where Shared's spiralNode starts strand 0.)
		local a = math.pi / 2 + i * math.pi * 2 / 3
		local x, y = math.cos(a) * ring, bore + math.sin(a) * ring
		piece("Barrel", Vector3.new(1.8, 0.13, 0.13), CFrame.new(x, y, -1.7) * ALONG, DARK, METAL, CYL, spindle)
		piece("Sleeve", Vector3.new(0.3, 0.17, 0.17), CFrame.new(x, y, -2.36) * ALONG, IVORY, METAL, CYL, spindle)
		local lens =
			piece("Lens", Vector3.new(0.16, 0.16, 0.16), CFrame.new(x, y, -2.6), C.SpiralCore, NEON, BALL, spindle)
		if i == 0 then
			glow(lens, C.Spiral, 9)
		end
	end
	for _, z in { -0.98, -1.7 } do
		piece("Clamp", Vector3.new(0.07, 0.5, 0.5), CFrame.new(0, bore, z) * ALONG, STEEL, METAL, CYL, spindle)
	end
	piece("ClampLight", Vector3.new(0.04, 0.53, 0.53), CFrame.new(0, bore, -2.2) * ALONG, C.Spiral, NEON, CYL, spindle)
	-- (One clamp's notch in the beams' colour: the turning is seen.)
	piece("Mark", Vector3.new(0.08, 0.1, 0.12), CFrame.new(0, bore + 0.25, -1.7), C.Spiral, NEON, nil, spindle)
	return handle, Vector3.new(0, bore, -2.66)
end

function BUILD.BrawlGiant(piece: Piece): (Part, Vector3)
	local bore = 0.26
	local handle = grip(piece)
	piece("Spade", Vector3.new(0.14, 0.34, 0.42), CFrame.new(0, 0.14, 0.42), BLACK, SMOOTH)
	piece("SpadePad", Vector3.new(0.16, 0.4, 0.06), CFrame.new(0, 0.14, 0.65), DARK, RUBBER)
	piece("Body", Vector3.new(0.4, 0.42, 1.0), CFrame.new(0, bore, -0.3), NAVY, METAL)
	piece("BodyUnder", Vector3.new(0.3, 0.1, 0.9), CFrame.new(0, 0.02, -0.32), DARK, METAL)
	piece("BodyBand", Vector3.new(0.41, 0.07, 0.56), CFrame.new(0, 0.36, -0.3), C.Giant, NEON)
	-- (Low on its left and right: nothing stands on top, between your eye and who you're aiming at.)
	for _, x in { -0.27, 0.27 } do
		piece("Cell", Vector3.new(0.7, 0.2, 0.2), CFrame.new(x, 0.18, -0.34) * ALONG, C.Giant, NEON, CYL)
		piece("CellCapBack", Vector3.new(0.08, 0.24, 0.24), CFrame.new(x, 0.18, 0.04) * ALONG, DARK, METAL, CYL)
		piece("CellCapFront", Vector3.new(0.08, 0.24, 0.24), CFrame.new(x, 0.18, -0.72) * ALONG, DARK, METAL, CYL)
	end
	piece("FrontGrip", Vector3.new(0.12, 0.32, 0.15), CFrame.new(0, -0.1, -1.15), BLACK, SMOOTH)
	piece("FrontGripMount", Vector3.new(0.14, 0.1, 0.2), CFrame.new(0, 0.06, -1.15), DARK, METAL)
	-- The emitter: a fat barrel through three lit coils, opening in a stepped bell round the lens.
	piece("Barrel", Vector3.new(1.3, 0.46, 0.46), CFrame.new(0, bore, -1.4) * ALONG, STEEL, METAL, CYL)
	for i = 0, 2 do
		local z = -0.98 - i * 0.36
		piece("Coil", Vector3.new(0.12, 0.62, 0.62), CFrame.new(0, bore, z) * ALONG, DARK, METAL, CYL)
		piece("CoilLight", Vector3.new(0.04, 0.66, 0.66), CFrame.new(0, bore, z - 0.07) * ALONG, C.Giant, NEON, CYL)
	end
	for i = 0, 2 do
		local wide = 0.62 + i * 0.16
		piece(
			"Bell",
			Vector3.new(0.14, wide, wide),
			CFrame.new(0, bore, -2.1 - i * 0.13) * ALONG,
			if i == 2 then IVORY else GRAPHITE,
			METAL,
			CYL
		)
	end
	local lens = piece("Lens", Vector3.new(0.44, 0.44, 0.44), CFrame.new(0, bore, -2.36), C.GiantCore, NEON, BALL)
	glow(lens, C.Giant, 10)
	return handle, Vector3.new(0, bore, -2.6)
end

function Looks.build(id: string): (Model?, BasePart?, Vector3?)
	local make = BUILD[id]
	if not make then
		return nil, nil, nil
	end
	local m, piece = begin(id)
	local handle, tip = make(piece)
	m.WorldPivot = CFrame.identity -- (the grip's frame, wherever the box round its parts falls)
	return m, handle, tip
end

return Looks
