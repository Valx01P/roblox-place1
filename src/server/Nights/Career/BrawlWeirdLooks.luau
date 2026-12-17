-- ModuleScript → Server.Nights.Career.BrawlWeirdLooks
-- What the town brawl's weird guns look like in the hand (Shared.CareerBrawlWeird; server
-- Career/BrawlWeird holds them and shows them). Built here from plain shaped parts, nothing
-- uploaded: one Model a gun in the gun's own frame (the grip at the origin, the barrel along -Z,
-- up +Y: server/Gun's), every part welded to its "Grip". Each carries its weapon's colour.
--   the swerve gun      a barrel in four lengths that bends right and comes back, gold at each
--                       joint, three gold fins down its left
--   the ricochet laser  a long ivory tube in three rose rings to a glass prism, a mirror plate
--                       tilted under the muzzle
--   the popper          a fat short barrel with a lime mouth, four lime orbs racked down its
--                       left, a button box by the thumb
--   the disc launcher   two flat rails with a teal disc lying between them on a spindle
--   the trail gun       a thin barrel to a flared nozzle with a purple ring, a purple tank slung
--                       on its left and a hose up to it
--   the geyser          a stubby barrel opening into a wide bell, magenta at the mouth, three
--                       fins round it
--   the swarm           a shaft to a sapphire hub with prongs standing out of it every way
--   the fuse orb        a wide mortar tube in three bands with a white orb sat in its mouth, a
--                       dial on its left
--   the ring laser      a slim barrel through three scarlet hoops, each wider than the last, the
--                       widest standing round the muzzle
--   the cube gun        a square box of a launcher with a green cube sat in its open mouth and
--                       two more racked on its left
--   the triangle laser  a slim barrel through three amethyst triangles, each bigger than the
--                       last, the biggest standing round the muzzle
--   the homing launcher an olive shoulder tube, flared at the back, two amber bands round it, a
--                       rocket's amber nose in its mouth, a seeker's eye in a pod on its left
--   the plasma bomb     a glass ball of indigo with a pink heart in it between two collars, a
--                       short fat barrel in three indigo coils, a dish round a pink mouth
-- (Nothing stands on top of one: held to the eye, that's between you and who you're aiming at.)
-- BrawlWeirdLooks.build(id) -> Model?, its Grip, the muzzle (a point in that frame)

local Shared = require(game:GetService("ReplicatedStorage").Shared.CareerBrawlWeird)

local Looks = {}

local METAL = Enum.Material.Metal
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local RUBBER = Enum.Material.Rubber
local GLASS = Enum.Material.Glass
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball
local ALONG = CFrame.Angles(0, math.rad(90), 0) -- a cylinder's axis (local X) down the barrel
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- ...and standing up

local BLACK = Color3.fromRGB(30, 30, 33)
local STEEL = Color3.fromRGB(58, 60, 66)
local DARK = Color3.fromRGB(40, 41, 45)
local GRAPHITE = Color3.fromRGB(52, 50, 62)
local NAVY = Color3.fromRGB(36, 44, 66)
local IVORY = Color3.fromRGB(220, 214, 200)
local PALE = Color3.fromRGB(176, 182, 196)
local MIRROR = Color3.fromRGB(214, 220, 230)
local OLIVE = Color3.fromRGB(78, 86, 62)
local C = Shared.Colors

type Piece = (
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
) -> Part

-- A new model and what adds a part to it: the first is its Grip, the rest are welded to that.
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
		shape: Enum.PartType?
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
		local base: BasePart? = handle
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

-- What every one of them has: the grip, the trigger and its guard, a stock and its pad.
local function furniture(piece: Piece, body: Color3): Part
	local handle = piece(
		"Grip",
		Vector3.new(0.13, 0.44, 0.2),
		CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
		BLACK,
		SMOOTH
	)
	piece("Guard", Vector3.new(0.035, 0.03, 0.2), CFrame.new(0, 0.02, -0.14), BLACK, SMOOTH)
	piece("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.08, -0.1), DARK, METAL)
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

function BUILD.BrawlSwerve(piece: Piece): (Part, Vector3)
	local bore = 0.22
	local handle = furniture(piece, BLACK)
	piece("Receiver", Vector3.new(0.24, 0.3, 0.9), CFrame.new(0, 0.2, -0.2), STEEL, METAL)
	-- The barrel: four lengths, out to the right and back again.
	local bends = {
		{ Vector3.new(0, bore, -0.92), 0 },
		{ Vector3.new(0.06, bore, -1.34), -14 },
		{ Vector3.new(0.12, bore, -1.76), 0 },
		{ Vector3.new(0.06, bore, -2.18), 14 },
	}
	for i, bend in bends do
		local at = CFrame.new(bend[1]) * CFrame.Angles(0, math.rad(bend[2]), 0)
		piece("Barrel", Vector3.new(0.46, 0.15, 0.15), at * ALONG, DARK, METAL, CYL)
		piece(
			"Joint",
			Vector3.new(0.07, 0.22, 0.22),
			at * CFrame.new(0, 0, 0.22) * ALONG,
			if i == 1 then STEEL else C.Swerve,
			if i == 1 then METAL else NEON,
			CYL
		)
	end
	local mouth = piece("Mouth", Vector3.new(0.07, 0.24, 0.24), CFrame.new(0, bore, -2.42) * ALONG, C.Swerve, NEON, CYL)
	glow(mouth, C.Swerve, 6)
	for i = 0, 2 do
		piece(
			"Fin",
			Vector3.new(0.03, 0.12, 0.24),
			CFrame.new(-0.15, 0.24, -0.34 - i * 0.2) * CFrame.Angles(0, math.rad(-12 - i * 10), 0),
			C.Swerve,
			NEON
		)
	end
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.06, -0.95), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -2.46)
end

function BUILD.BrawlRicochet(piece: Piece): (Part, Vector3)
	local bore = 0.22
	local handle = furniture(piece, GRAPHITE)
	piece("Body", Vector3.new(0.22, 0.28, 0.9), CFrame.new(0, 0.2, -0.2), GRAPHITE, METAL)
	piece("Tube", Vector3.new(1.5, 0.16, 0.16), CFrame.new(0, bore, -1.3) * ALONG, IVORY, METAL, CYL)
	for _, z in { -0.8, -1.25, -1.7 } do
		piece("Ring", Vector3.new(0.06, 0.3, 0.3), CFrame.new(0, bore, z) * ALONG, C.Ricochet, NEON, CYL)
	end
	local prism = piece(
		"Prism",
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(0, bore, -2.14) * CFrame.Angles(0, 0, math.rad(45)),
		C.RicochetCore,
		GLASS
	)
	prism.Transparency = 0.25
	local core = piece("PrismCore", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, bore, -2.14), C.Ricochet, NEON, BALL)
	glow(core, C.Ricochet, 6)
	-- (The mirror: under the muzzle, tilted up at whatever is ahead.)
	piece(
		"Mirror",
		Vector3.new(0.3, 0.02, 0.36),
		CFrame.new(0, bore - 0.22, -1.96) * CFrame.Angles(math.rad(28), 0, 0),
		MIRROR,
		METAL
	)
	piece("MirrorArm", Vector3.new(0.04, 0.2, 0.04), CFrame.new(0, bore - 0.12, -1.8), DARK, METAL)
	piece("Cell", Vector3.new(0.34, 0.12, 0.12), CFrame.new(-0.16, 0.24, -0.2) * ALONG, C.Ricochet, NEON, CYL)
	piece("CellCap", Vector3.new(0.42, 0.09, 0.09), CFrame.new(-0.16, 0.24, -0.2) * ALONG, DARK, METAL, CYL)
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.06, -0.95), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -2.26)
end

function BUILD.BrawlPopper(piece: Piece): (Part, Vector3)
	local bore = 0.24
	local handle = furniture(piece, BLACK)
	piece("Receiver", Vector3.new(0.3, 0.34, 0.8), CFrame.new(0, 0.22, -0.2), STEEL, METAL)
	piece("Barrel", Vector3.new(1.0, 0.44, 0.44), CFrame.new(0, bore, -1.15) * ALONG, DARK, METAL, CYL)
	piece("Band", Vector3.new(0.1, 0.48, 0.48), CFrame.new(0, bore, -0.78) * ALONG, STEEL, METAL, CYL)
	local mouth = piece("Mouth", Vector3.new(0.08, 0.5, 0.5), CFrame.new(0, bore, -1.66) * ALONG, C.Popper, NEON, CYL)
	glow(mouth, C.Popper, 6)
	piece("Bore", Vector3.new(0.03, 0.34, 0.34), CFrame.new(0, bore, -1.71) * ALONG, BLACK, SMOOTH, CYL)
	-- (The orbs it throws, racked low on the left.)
	piece("Rack", Vector3.new(0.03, 0.2, 0.86), CFrame.new(-0.2, 0.2, -0.36), DARK, METAL)
	for i = 0, 3 do
		piece("Orb", Vector3.new(0.17, 0.17, 0.17), CFrame.new(-0.29, 0.2, -0.04 - i * 0.21), C.Popper, NEON, BALL)
	end
	-- (...and the second button: a box by the thumb.)
	piece("ButtonBox", Vector3.new(0.12, 0.1, 0.16), CFrame.new(0.19, 0.3, 0.02), DARK, METAL)
	piece("Button", Vector3.new(0.09, 0.09, 0.09), CFrame.new(0.19, 0.36, 0.02), C.PopperCore, NEON, BALL)
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.08, -1.05), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -1.74)
end

function BUILD.BrawlDisc(piece: Piece): (Part, Vector3)
	local bore = 0.2
	local handle = furniture(piece, NAVY)
	piece("Body", Vector3.new(0.26, 0.3, 0.9), CFrame.new(0, 0.2, -0.2), NAVY, METAL)
	piece("RailLow", Vector3.new(0.74, 0.04, 1.3), CFrame.new(0, bore - 0.09, -1.35), STEEL, METAL)
	piece("RailTop", Vector3.new(0.74, 0.04, 1.3), CFrame.new(0, bore + 0.09, -1.35), STEEL, METAL)
	local disc = piece("Disc", Vector3.new(0.06, 0.62, 0.62), CFrame.new(0, bore, -1.5) * UPRIGHT, C.Disc, NEON, CYL)
	glow(disc, C.Disc, 7)
	piece("DiscCore", Vector3.new(0.08, 0.2, 0.2), CFrame.new(0, bore, -1.5) * UPRIGHT, C.DiscCore, NEON, CYL)
	piece("Spindle", Vector3.new(0.26, 0.07, 0.07), CFrame.new(0, bore, -1.5) * UPRIGHT, DARK, METAL, CYL)
	for _, side in { -1, 1 } do
		piece("Prong", Vector3.new(0.06, 0.24, 0.14), CFrame.new(side * 0.34, bore, -1.98), DARK, METAL)
		piece("Edge", Vector3.new(0.03, 0.05, 1.2), CFrame.new(side * 0.37, bore, -1.32), C.Disc, NEON)
	end
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.08, -1.0), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -2.05)
end

function BUILD.BrawlTrail(piece: Piece): (Part, Vector3)
	local bore = 0.22
	local handle = furniture(piece, GRAPHITE)
	piece("Body", Vector3.new(0.22, 0.28, 0.84), CFrame.new(0, 0.2, -0.2), GRAPHITE, METAL)
	piece("Barrel", Vector3.new(1.2, 0.12, 0.12), CFrame.new(0, bore, -1.2) * ALONG, STEEL, METAL, CYL)
	piece("Nozzle", Vector3.new(0.2, 0.26, 0.26), CFrame.new(0, bore, -1.86) * ALONG, DARK, METAL, CYL)
	local ring = piece("Ring", Vector3.new(0.05, 0.32, 0.32), CFrame.new(0, bore, -1.98) * ALONG, C.Trail, NEON, CYL)
	glow(ring, C.Trail, 6)
	-- The tank: slung on the left, the purple seen between its two caps, a hose up to the barrel.
	piece("Tank", Vector3.new(0.6, 0.24, 0.24), CFrame.new(-0.24, 0.1, -0.62) * ALONG, C.Trail, NEON, CYL)
	for _, z in { -0.3, -0.94 } do
		piece("TankCap", Vector3.new(0.08, 0.28, 0.28), CFrame.new(-0.24, 0.1, z) * ALONG, DARK, METAL, CYL)
	end
	piece(
		"Hose",
		Vector3.new(0.06, 0.06, 0.42),
		CFrame.new(-0.14, 0.18, -1.1) * CFrame.Angles(math.rad(14), math.rad(-34), 0),
		BLACK,
		RUBBER
	)
	for i = 0, 2 do
		piece("Tick", Vector3.new(0.03, 0.04, 0.1), CFrame.new(0.08, bore, -0.9 - i * 0.3), C.TrailCore, NEON)
	end
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.06, -1.25), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -2.02)
end

function BUILD.BrawlGeyser(piece: Piece): (Part, Vector3)
	local bore = 0.24
	local handle = furniture(piece, BLACK)
	piece("Body", Vector3.new(0.28, 0.32, 0.84), CFrame.new(0, 0.22, -0.2), STEEL, METAL)
	piece("Barrel", Vector3.new(0.62, 0.3, 0.3), CFrame.new(0, bore, -0.95) * ALONG, DARK, METAL, CYL)
	-- The bell: three rings, each wider than the last.
	piece("BellA", Vector3.new(0.14, 0.4, 0.4), CFrame.new(0, bore, -1.33) * ALONG, STEEL, METAL, CYL)
	piece("BellB", Vector3.new(0.14, 0.52, 0.52), CFrame.new(0, bore, -1.47) * ALONG, DARK, METAL, CYL)
	piece("BellC", Vector3.new(0.12, 0.64, 0.64), CFrame.new(0, bore, -1.6) * ALONG, STEEL, METAL, CYL)
	local mouth = piece("Mouth", Vector3.new(0.04, 0.52, 0.52), CFrame.new(0, bore, -1.67) * ALONG, C.Geyser, NEON, CYL)
	glow(mouth, C.Geyser, 7)
	for i = 0, 2 do
		local a = math.rad(210 + i * 120) -- (none of them straight up)
		local out = Vector3.new(math.cos(a), math.sin(a), 0)
		local at = Vector3.new(0, bore, -0.98) + out * 0.23
		piece("Fin", Vector3.new(0.04, 0.18, 0.44), CFrame.lookAt(at, at + Vector3.new(0, 0, -1), out), DARK, METAL)
		piece(
			"FinTip",
			Vector3.new(0.05, 0.05, 0.3),
			CFrame.lookAt(at + out * 0.1, at + out * 0.1 + Vector3.new(0, 0, -1), out),
			C.Geyser,
			NEON
		)
	end
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.08, -0.72), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -1.7)
end

function BUILD.BrawlSwarm(piece: Piece): (Part, Vector3)
	local bore = 0.22
	local handle = furniture(piece, NAVY)
	piece("Body", Vector3.new(0.24, 0.3, 0.86), CFrame.new(0, 0.2, -0.2), NAVY, METAL)
	piece("Shaft", Vector3.new(0.96, 0.13, 0.13), CFrame.new(0, bore, -1.1) * ALONG, IVORY, METAL, CYL)
	for _, z in { -0.76, -1.08, -1.4 } do
		piece("Collar", Vector3.new(0.07, 0.22, 0.22), CFrame.new(0, bore, z) * ALONG, C.Swarm, METAL, CYL)
	end
	local centre = Vector3.new(0, bore, -1.72)
	local hub = piece("Hub", Vector3.new(0.34, 0.34, 0.34), CFrame.new(centre), C.Swarm, NEON, BALL)
	glow(hub, C.Swarm, 8)
	-- (Prongs out of it every way but straight up and straight back.)
	local ways = {
		Vector3.new(1, 0.25, -0.2),
		Vector3.new(-1, 0.25, -0.2),
		Vector3.new(0.7, -0.7, -0.1),
		Vector3.new(-0.7, -0.7, -0.1),
		Vector3.new(0, -1, -0.3),
		Vector3.new(0.5, 0.45, -0.75),
		Vector3.new(-0.5, 0.45, -0.75),
		Vector3.new(0, -0.3, -1),
	}
	for _, way in ways do
		local dir = way.Unit
		local at = centre + dir * 0.3
		piece("Prong", Vector3.new(0.04, 0.04, 0.3), CFrame.lookAt(at, at + dir), DARK, METAL)
		piece("ProngTip", Vector3.new(0.08, 0.08, 0.08), CFrame.new(centre + dir * 0.47), C.SwarmCore, NEON, BALL)
	end
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.06, -0.95), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -1.95)
end

function BUILD.BrawlFuse(piece: Piece): (Part, Vector3)
	local bore = 0.26
	local handle = furniture(piece, DARK)
	piece("Body", Vector3.new(0.3, 0.36, 0.86), CFrame.new(0, 0.22, -0.2), PALE, METAL)
	piece("Tube", Vector3.new(1.1, 0.56, 0.56), CFrame.new(0, bore, -1.2) * ALONG, DARK, METAL, CYL)
	for _, z in { -0.74, -1.2, -1.66 } do
		piece("Band", Vector3.new(0.07, 0.62, 0.62), CFrame.new(0, bore, z) * ALONG, PALE, METAL, CYL)
	end
	local orb = piece("Orb", Vector3.new(0.46, 0.46, 0.46), CFrame.new(0, bore, -1.78), C.FuseHot, NEON, BALL)
	glow(orb, C.Fuse, 9)
	-- (The dial: a clock face on its left, one hand.)
	piece("Dial", Vector3.new(0.04, 0.3, 0.3), CFrame.new(-0.17, 0.26, -0.3), IVORY, SMOOTH, CYL)
	piece("DialRim", Vector3.new(0.03, 0.34, 0.34), CFrame.new(-0.16, 0.26, -0.3), DARK, METAL, CYL)
	piece(
		"DialHand",
		Vector3.new(0.02, 0.13, 0.025),
		CFrame.new(-0.2, 0.26, -0.3) * CFrame.Angles(math.rad(40), 0, 0) * CFrame.new(0, 0.05, 0),
		C.FuseDeep,
		NEON
	)
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.1, -1.0), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -1.86)
end

function BUILD.BrawlRing(piece: Piece): (Part, Vector3)
	local bore = 0.2
	local handle = furniture(piece, GRAPHITE)
	piece("Body", Vector3.new(0.26, 0.32, 0.8), CFrame.new(0, 0.2, -0.2), STEEL, METAL)
	piece("Barrel", Vector3.new(1.5, 0.14, 0.14), CFrame.new(0, bore, -1.3) * ALONG, DARK, METAL, CYL)
	-- (A hoop: ten short lengths set round the barrel, square to it.)
	local function hoop(z: number, r: number, thick: number)
		local n = 10
		local long = 2 * r * math.tan(math.pi / n) + thick * 0.5
		for i = 1, n do
			local a = (i - 0.5) / n * math.pi * 2
			local p = piece(
				"Hoop",
				Vector3.new(long, thick, thick),
				CFrame.new(math.cos(a) * r, bore + math.sin(a) * r, z) * CFrame.Angles(0, 0, a + math.pi / 2),
				C.Ring,
				NEON
			)
			if i == 1 and r > 0.2 then
				glow(p, C.Ring, 8)
			end
		end
	end
	hoop(-0.9, 0.13, 0.045)
	hoop(-1.45, 0.18, 0.05)
	hoop(-2.0, 0.24, 0.06)
	piece("Core", Vector3.new(0.12, 0.12, 0.12), CFrame.new(0, bore, -2.0), C.RingCore, NEON, BALL)
	piece("Foregrip", Vector3.new(0.12, 0.28, 0.14), CFrame.new(0, -0.08, -0.95), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -2.08)
end

function BUILD.BrawlCube(piece: Piece): (Part, Vector3)
	local bore = 0.22
	local handle = furniture(piece, DARK)
	piece("Body", Vector3.new(0.34, 0.36, 0.9), CFrame.new(0, 0.2, -0.25), GRAPHITE, METAL)
	-- (The launcher: a square tube, open at the front, a cube sat in its mouth.)
	piece("TubeFloor", Vector3.new(0.46, 0.05, 1.0), CFrame.new(0, bore - 0.2, -1.2), STEEL, METAL)
	piece("TubeLeft", Vector3.new(0.05, 0.4, 1.0), CFrame.new(-0.23, bore, -1.2), STEEL, METAL)
	piece("TubeRight", Vector3.new(0.05, 0.4, 1.0), CFrame.new(0.23, bore, -1.2), STEEL, METAL)
	piece("TubeRoof", Vector3.new(0.46, 0.05, 0.5), CFrame.new(0, bore + 0.2, -0.95), STEEL, METAL)
	for _, z in { -0.74, -1.68 } do
		piece("Band", Vector3.new(0.54, 0.07, 0.07), CFrame.new(0, bore - 0.22, z), C.Cube, NEON)
	end
	local cube = piece("Cube", Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, bore, -1.6), C.Cube, NEON)
	glow(cube, C.Cube, 9)
	piece("CubeCore", Vector3.new(0.16, 0.16, 0.34), CFrame.new(0, bore, -1.6), C.CubeCore, NEON)
	-- (Two more racked down its left.)
	for _, z in { -0.95, -1.35 } do
		piece("Spare", Vector3.new(0.2, 0.2, 0.2), CFrame.new(-0.37, bore - 0.02, z), C.Cube, NEON)
		piece("SpareClip", Vector3.new(0.06, 0.06, 0.26), CFrame.new(-0.28, bore - 0.02, z), DARK, METAL)
	end
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.14, -1.05), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -1.8)
end

function BUILD.BrawlTri(piece: Piece): (Part, Vector3)
	local bore = 0.2
	local handle = furniture(piece, GRAPHITE)
	piece("Body", Vector3.new(0.26, 0.34, 0.8), CFrame.new(0, 0.2, -0.2), DARK, METAL)
	piece("Barrel", Vector3.new(1.45, 0.12, 0.12), CFrame.new(0, bore, -1.28) * ALONG, STEEL, METAL, CYL)
	-- (A triangle of three bars round the barrel, square to it, a corner up: `r` from the bore to
	-- a corner. Three of them, each bigger than the one behind it, as its shots grow.)
	local function frame(z: number, r: number, thick: number, lit: boolean)
		for i = 1, 3 do
			local a = math.rad(150 + 120 * (i - 1)) -- (the middle of a side: half way between two corners)
			local p = piece(
				"Bar",
				Vector3.new(r * math.sqrt(3) + thick, thick, thick),
				CFrame.new(math.cos(a) * r * 0.5, bore + math.sin(a) * r * 0.5, z)
					* CFrame.Angles(0, 0, a + math.pi / 2),
				C.Tri,
				NEON
			)
			if lit and i == 1 then
				glow(p, C.Tri, 8)
			end
		end
	end
	frame(-0.92, 0.17, 0.04, false)
	frame(-1.45, 0.25, 0.05, false)
	frame(-2.0, 0.35, 0.06, true)
	piece("Core", Vector3.new(0.12, 0.12, 0.12), CFrame.new(0, bore, -2.0), C.TriCore, NEON, BALL)
	piece("Foregrip", Vector3.new(0.12, 0.28, 0.14), CFrame.new(0, -0.08, -0.95), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -2.08)
end

function BUILD.BrawlRocket(piece: Piece): (Part, Vector3)
	local bore = 0.3
	local handle = furniture(piece, DARK)
	piece("Body", Vector3.new(0.3, 0.3, 0.8), CFrame.new(0, 0.14, -0.2), STEEL, METAL)
	-- (The tube: over the shoulder, flared at the back, a rocket's nose in its mouth.)
	piece("Tube", Vector3.new(2.5, 0.5, 0.5), CFrame.new(0, bore, -0.7) * ALONG, OLIVE, METAL, CYL)
	piece("Flare", Vector3.new(0.22, 0.66, 0.66), CFrame.new(0, bore, 0.62) * ALONG, DARK, METAL, CYL)
	piece("Mouth", Vector3.new(0.1, 0.58, 0.58), CFrame.new(0, bore, -1.95) * ALONG, DARK, METAL, CYL)
	for _, z in { -0.5, -1.5 } do
		piece("Band", Vector3.new(0.08, 0.54, 0.54), CFrame.new(0, bore, z) * ALONG, C.Rocket, NEON, CYL)
	end
	local nose = piece("Nose", Vector3.new(0.36, 0.36, 0.36), CFrame.new(0, bore, -2.0), C.Rocket, NEON, BALL)
	glow(nose, C.Rocket, 9)
	-- (The seeker: a pod on its left, an eye looking down the aim.)
	piece("Seeker", Vector3.new(0.16, 0.18, 0.5), CFrame.new(-0.34, bore - 0.02, -1.1), DARK, METAL)
	piece("Eye", Vector3.new(0.13, 0.13, 0.13), CFrame.new(-0.34, bore - 0.02, -1.37), C.RocketCore, NEON, BALL)
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.12, -1.05), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -2.2)
end

function BUILD.BrawlPlasma(piece: Piece): (Part, Vector3)
	local bore = 0.3
	local handle = furniture(piece, GRAPHITE)
	piece("Body", Vector3.new(0.34, 0.36, 0.86), CFrame.new(0, 0.16, -0.2), DARK, METAL)
	-- (The chamber: plasma in a glass ball, held between two collars.)
	local chamber = piece("Chamber", Vector3.new(0.6, 0.6, 0.6), CFrame.new(0, bore, -0.95), C.Plasma, GLASS, BALL)
	chamber.Transparency = 0.45
	local heart = piece("Heart", Vector3.new(0.32, 0.32, 0.32), CFrame.new(0, bore, -0.95), C.PlasmaCore, NEON, BALL)
	glow(heart, C.Plasma, 10)
	for _, z in { -0.64, -1.26 } do
		piece("Collar", Vector3.new(0.1, 0.54, 0.54), CFrame.new(0, bore, z) * ALONG, STEEL, METAL, CYL)
	end
	piece("Barrel", Vector3.new(0.76, 0.3, 0.3), CFrame.new(0, bore, -1.66) * ALONG, DARK, METAL, CYL)
	for _, z in { -1.44, -1.62, -1.8 } do
		piece("Coil", Vector3.new(0.06, 0.4, 0.4), CFrame.new(0, bore, z) * ALONG, C.Plasma, NEON, CYL)
	end
	piece("Dish", Vector3.new(0.07, 0.64, 0.64), CFrame.new(0, bore, -2.04) * ALONG, STEEL, METAL, CYL)
	piece("Mouth", Vector3.new(0.1, 0.36, 0.36), CFrame.new(0, bore, -2.07) * ALONG, C.PlasmaCore, NEON, CYL)
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.12, -1.0), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -2.16)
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
