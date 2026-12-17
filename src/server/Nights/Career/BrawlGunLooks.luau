-- ModuleScript → Server.Nights.Career.BrawlGunLooks
-- What the town brawl's own guns look like (Shared.CareerBrawlGuns; server Career/BrawlGuns holds
-- them and shows them). Built here from plain shaped parts, nothing uploaded: one Model a gun in
-- the gun's own frame (the grip at the origin, the barrel along -Z, up +Y: server/Gun's), every
-- part welded to its "Grip". Each carries its weapon's colour (Shared's Colors).
--   the flak cannon     a fat barrel in an olive jacket with a hazard band, a slotted brake, a
--                       box of red-tipped shells on top
--   the scatter gun     seven thin barrels in two brass clamps, a brass drum under it, a green
--                       feed light
--   the nova            a rod in three coils to a violet orb with four prongs round it
--   the seeker          two rails with a cyan orb riding between them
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
	piece("ShellBox", Vector3.new(0.22, 0.3, 0.52), CFrame.new(0, 0.54, -0.3), OLIVE_DARK, METAL)
	for i = 1, 3 do
		piece("Shell", Vector3.new(0.13, 0.13, 0.13), CFrame.new(0, 0.71, -0.62 + i * 0.16), C.Flak, NEON, BALL)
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
	piece("Feed", Vector3.new(0.26, 0.05, 0.3), CFrame.new(0, 0.37, -0.3), C.Tracer, NEON)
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
	piece("Cell", Vector3.new(0.4, 0.2, 0.2), CFrame.new(0, 0.44, -0.2) * ALONG, C.Seeker, NEON, CYL)
	piece("CellCap", Vector3.new(0.5, 0.16, 0.16), CFrame.new(0, 0.44, -0.2) * ALONG, DARK, METAL, CYL)
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.06, -0.95), BLACK, SMOOTH)
	return handle, Vector3.new(0, bore, -2.15)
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
