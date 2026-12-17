-- ModuleScript → ReplicatedStorage.Shared.BrawlTurretLooks
-- What each of the town brawl's turrets looks like (Shared.BrawlTurrets: the switch, the numbers
-- and the owner's words). All of it parts, built by code: no model, no mesh, no asset id.
-- One list of pieces a kind, in the turret's own frame: its middle at the origin, forward -Z, up
-- +Y. Whoever builds it says what a piece becomes (`piece` below), so the live turret (client
-- Career/Turrets), the hotbar's picture and the one in your hand (server Career/Turrets) are the
-- same shapes at three sizes.
--   Looks.shape(kind, piece)
--   piece(group, name, size, cf, color, material, shape?) -> BasePart?
--     group "Core"   the body: the one ball the server owns on a live turret (a round strikes it)
--           "Base"   what stays put round it: the belt, the skirt and its lit halo, the mast
--           "Head"   what turns with its aim: the barrels and everything on them
-- Each kind is its colour first (Shared.BrawlTurrets' Color: red, yellow, green, orange), lit all
-- round by the same halo and beacon so it reads from far off and from underneath, and then its
-- own outline: the laser one long thin barrel with rings, the machine gun two barrels, a drum and
-- a box, the plasma scatter a wide dish with a caged orb, the fire turret two tanks and a fat
-- nozzle.

local Turrets = require(script.Parent.BrawlTurrets)

local Looks = {}

type Piece = (string, string, Vector3, CFrame, Color3, Enum.Material, Enum.PartType?) -> BasePart?

local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon
local PLASTIC = Enum.Material.SmoothPlastic
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder
-- (A cylinder runs along its own X.)
local ALONG_Z = CFrame.Angles(0, math.rad(90), 0)
local ALONG_Y = CFrame.Angles(0, 0, math.rad(90))
local DARK = Color3.fromRGB(24, 25, 29)
local STEEL = Color3.fromRGB(96, 100, 108)

local function at(x: number, y: number, z: number, turn: CFrame?): CFrame
	return if turn then CFrame.new(x, y, z) * turn else CFrame.new(x, y, z)
end

local function shade(c: Color3, k: number): Color3
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

-- What every kind has: the body, its lit belt, the skirt and halo it hangs over, the mast.
local function common(spec: any, piece: Piece)
	local d: number = Turrets.T.Core
	piece("Core", "Core", Vector3.new(d, d, d), CFrame.identity, spec.Shell, METAL, BALL)
	piece("Base", "Belt", Vector3.new(0.24, d + 0.34, d + 0.34), at(0, 0, 0, ALONG_Y), spec.Color, NEON, CYL)
	piece("Base", "Skirt", Vector3.new(0.3, 4.6, 4.6), at(0, -1.72, 0, ALONG_Y), shade(spec.Shell, 0.7), METAL, CYL)
	piece("Base", "Halo", Vector3.new(0.12, 5.2, 5.2), at(0, -1.9, 0, ALONG_Y), spec.Color, NEON, CYL)
	piece("Base", "Thruster", Vector3.new(1.1, 1.1, 1.1), at(0, -2.3, 0), spec.Core, NEON, BALL)
	piece("Base", "Mast", Vector3.new(1.5, 0.16, 0.16), at(0, 2.45, 0, ALONG_Y), DARK, METAL, CYL)
	piece("Base", "Beacon", Vector3.new(0.44, 0.44, 0.44), at(0, 3.3, 0), spec.Color, NEON, BALL)
end

local heads: { [string]: (any, Piece) -> () } = {}

-- The laser: one long thin barrel, three lit rings down it, a bright lens, a fin each side.
function heads.Laser(spec: any, piece: Piece)
	piece("Head", "Hood", Vector3.new(0.6, 1.35, 1.35), at(0, 0, -1.85, ALONG_Z), DARK, METAL, CYL)
	piece("Head", "Barrel", Vector3.new(4, 0.55, 0.55), at(0, 0, -3.4, ALONG_Z), shade(spec.Shell, 1.5), METAL, CYL)
	for i, z in { -2.5, -3.5, -4.5 } do
		piece("Head", "Ring" .. i, Vector3.new(0.14, 1.15, 1.15), at(0, 0, z, ALONG_Z), spec.Color, NEON, CYL)
	end
	piece("Head", "Lens", Vector3.new(0.85, 0.85, 0.85), at(0, 0, -5.4), spec.Core, NEON, BALL)
	for _, side in { -1, 1 } do
		piece("Head", "Fin", Vector3.new(0.18, 1.5, 1.9), at(side * 1.98, 0, -0.2), DARK, METAL)
		piece("Head", "FinLight", Vector3.new(0.22, 0.22, 1.6), at(side * 2.0, 0, -0.2), spec.Color, NEON)
	end
end

-- The machine gun: two barrels out of a square shroud, lit at the tips, a drum one side and a
-- box the other.
function heads.Gun(spec: any, piece: Piece)
	piece("Head", "Shroud", Vector3.new(2, 1.15, 2.3), at(0, 0, -2.1), STEEL, METAL)
	piece("Head", "Stripe", Vector3.new(2.04, 0.16, 0.7), at(0, 0.56, -2.1), spec.Color, NEON)
	for _, side in { -1, 1 } do
		piece("Head", "Barrel", Vector3.new(3, 0.42, 0.42), at(side * 0.48, 0, -3.7, ALONG_Z), DARK, METAL, CYL)
		piece("Head", "Tip", Vector3.new(0.22, 0.64, 0.64), at(side * 0.48, 0, -5.1, ALONG_Z), spec.Color, NEON, CYL)
	end
	piece("Head", "Drum", Vector3.new(0.9, 1.7, 1.7), at(1.9, -0.1, -1.6), spec.Shell, METAL, CYL)
	piece("Head", "Hub", Vector3.new(0.94, 0.6, 0.6), at(1.9, -0.1, -1.6), spec.Color, NEON, CYL)
	piece("Head", "Box", Vector3.new(0.8, 1, 1.4), at(-1.8, -0.1, -1.5), spec.Shell, METAL)
end

-- The plasma scatter: a wide dish with a lit rim, the orb in front of it, four prongs caging it.
function heads.Plasma(spec: any, piece: Piece)
	piece("Head", "Dish", Vector3.new(0.3, 2.9, 2.9), at(0, 0, -1.75, ALONG_Z), shade(spec.Shell, 1.3), METAL, CYL)
	piece("Head", "Rim", Vector3.new(0.12, 3.3, 3.3), at(0, 0, -1.6, ALONG_Z), spec.Color, NEON, CYL)
	piece("Head", "Orb", Vector3.new(1.7, 1.7, 1.7), at(0, 0, -2.7), spec.Color, NEON, BALL)
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			piece("Head", "Prong", Vector3.new(0.3, 0.3, 2.6), at(x * 0.98, y * 0.98, -2.95), DARK, METAL)
			piece("Head", "ProngTip", Vector3.new(0.5, 0.5, 0.5), at(x * 0.98, y * 0.98, -4.3), spec.Core, NEON, BALL)
		end
	end
end

-- The fire turret: a fat burnt nozzle with a lit mouth, a painted fuel tank each side, a pipe.
function heads.Fire(spec: any, piece: Piece)
	local paint = Color3.fromRGB(190, 58, 30)
	piece("Head", "Nozzle", Vector3.new(2.3, 1.25, 1.25), at(0, 0, -2.45, ALONG_Z), DARK, METAL, CYL)
	piece("Head", "Flare", Vector3.new(0.45, 1.85, 1.85), at(0, 0, -3.5, ALONG_Z), shade(spec.Shell, 0.8), METAL, CYL)
	piece("Head", "Mouth", Vector3.new(0.1, 1.3, 1.3), at(0, 0, -3.76, ALONG_Z), spec.Color, NEON, CYL)
	for _, side in { -1, 1 } do
		piece("Head", "Tank", Vector3.new(2.4, 1.15, 1.15), at(side * 2.0, 0, -0.3, ALONG_Y), paint, PLASTIC, CYL)
		piece("Head", "TankCap", Vector3.new(1.15, 1.15, 1.15), at(side * 2.0, 1.2, -0.3), paint, PLASTIC, BALL)
		piece(
			"Head",
			"TankBand",
			Vector3.new(0.2, 1.24, 1.24),
			at(side * 2.0, -0.5, -0.3, ALONG_Y),
			spec.Color,
			NEON,
			CYL
		)
	end
	piece("Head", "Pipe", Vector3.new(4, 0.3, 0.3), at(0, -0.95, -0.75), DARK, METAL, CYL)
end

-- Every piece of a `kind`'s turret to `piece`, the body first.
function Looks.shape(kind: string, piece: Piece)
	local spec = (Turrets.T.Kinds :: any)[kind]
	if not spec then
		return
	end
	common(spec, piece)
	heads[kind](spec, piece)
end

return Looks
