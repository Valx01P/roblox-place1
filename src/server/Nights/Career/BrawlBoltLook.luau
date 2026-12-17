-- ModuleScript → Server.Nights.Career.BrawlBoltLook
-- What the town brawl's lightning gun looks like (Shared.BrawlBolt; server Career/BrawlBolt holds
-- it and shows it). Built here from plain shaped parts, nothing uploaded, as the brawl's other
-- guns are (Career/BrawlGunLooks): one Model in the gun's own frame (the grip at the origin, the
-- barrel along -Z, up +Y: server/Gun's), every part welded to its "Grip".
--   a short dark body with a stock, a copper rod through four pale insulator discs, and at its
--   end a two-pronged fork with a green arc standing between the prongs; a green cell slung on
--   its left. (Nothing stands on top of it: held to the eye, that's between you and who you're
--   aiming at.)
-- BrawlBoltLook.build() -> Model, its Grip, the muzzle (a point in that frame)

local Shared = require(game:GetService("ReplicatedStorage").Shared.BrawlBolt)

local Look = {}

local METAL = Enum.Material.Metal
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local RUBBER = Enum.Material.Rubber
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball
local ALONG = CFrame.Angles(0, math.rad(90), 0) -- a cylinder's axis (local X) down the barrel

local BLACK = Color3.fromRGB(30, 30, 33)
local DARK = Color3.fromRGB(40, 41, 45)
local SLATE = Color3.fromRGB(44, 54, 50)
local COPPER = Color3.fromRGB(184, 112, 66)
local IVORY = Color3.fromRGB(222, 218, 204)
local C = Shared.Colors

function Look.build(): (Model, BasePart, Vector3)
	local m = Instance.new("Model")
	m.Name = "BrawlBolt"
	local handle: Part? = nil
	-- A part of it: the first is its Grip, the rest are welded to that.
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
		local base = handle
		if base then
			local w = Instance.new("Weld")
			w.Name = "Fixed"
			w.Part0 = base
			w.Part1 = p
			w.C0 = base.CFrame:ToObjectSpace(at)
			w.Parent = p
		else
			handle = p -- (no PrimaryPart: the model's pivot stays the frame's origin)
		end
		p.Parent = m
		return p
	end

	local bore = 0.22
	local grip = piece(
		"Grip",
		Vector3.new(0.13, 0.44, 0.2),
		CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
		BLACK,
		SMOOTH
	)
	piece("Guard", Vector3.new(0.035, 0.03, 0.2), CFrame.new(0, 0.02, -0.14), BLACK, SMOOTH)
	piece("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.08, -0.1), DARK, METAL)
	piece("Stock", Vector3.new(0.13, 0.28, 0.7), CFrame.new(0, 0.15, 0.58), SLATE, SMOOTH)
	piece("ButtPad", Vector3.new(0.14, 0.36, 0.06), CFrame.new(0, 0.13, 0.96), DARK, RUBBER)
	piece("Body", Vector3.new(0.26, 0.32, 0.86), CFrame.new(0, 0.2, -0.2), SLATE, METAL)
	piece("Foregrip", Vector3.new(0.12, 0.3, 0.14), CFrame.new(0, -0.06, -0.95), BLACK, SMOOTH)
	-- The rod, and the discs it runs through.
	piece("Rod", Vector3.new(1.2, 0.1, 0.1), CFrame.new(0, bore, -1.2) * ALONG, COPPER, METAL, CYL)
	for i = 0, 3 do
		local wide = 0.44 - i * 0.05
		piece("Disc", Vector3.new(0.07, wide, wide), CFrame.new(0, bore, -0.74 - i * 0.24) * ALONG, IVORY, SMOOTH, CYL)
	end
	piece("Collar", Vector3.new(0.16, 0.24, 0.24), CFrame.new(0, bore, -1.78) * ALONG, DARK, METAL, CYL)
	-- The fork: two prongs opening out from the collar, a knob at the end of each.
	for _, side in { -1, 1 } do
		local root = Vector3.new(side * 0.07, bore, -1.82)
		local tip = Vector3.new(side * 0.19, bore, -2.46)
		piece(
			"Prong",
			Vector3.new(0.055, 0.055, (tip - root).Magnitude),
			CFrame.lookAt((root + tip) / 2, tip),
			COPPER,
			METAL
		)
		piece("Knob", Vector3.new(0.11, 0.11, 0.11), CFrame.new(tip), COPPER, METAL, BALL)
	end
	-- The arc standing between the prongs, and the light it gives.
	local arc = piece("Arc", Vector3.new(0.3, 0.05, 0.05), CFrame.new(0, bore, -2.46), C.Core, NEON)
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = C.Glow
	light.Brightness = 1.1
	light.Range = 8
	light.Shadows = false
	light.Parent = arc
	piece("Spark", Vector3.new(0.12, 0.12, 0.12), CFrame.new(0, bore, -2.46), C.Glow, NEON, BALL)
	-- The cell: slung low on the left, a green band round it.
	piece("Cell", Vector3.new(0.5, 0.2, 0.2), CFrame.new(-0.2, 0.2, -0.22) * ALONG, DARK, METAL, CYL)
	piece("CellBand", Vector3.new(0.2, 0.22, 0.22), CFrame.new(-0.2, 0.2, -0.22) * ALONG, C.Glow, NEON, CYL)
	piece("Lead", Vector3.new(0.04, 0.04, 0.34), CFrame.new(-0.13, 0.26, -0.58), COPPER, METAL)

	m.WorldPivot = CFrame.identity -- (the grip's frame, wherever the box round its parts falls)
	return m, grip, Vector3.new(0, bore, -2.5)
end

return Look
