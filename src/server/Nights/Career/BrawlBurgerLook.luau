-- ModuleScript → Server.Nights.Career.BrawlBurgerLook
-- What the town brawl's cheeseburger gun looks like, and the burger itself (Shared.BrawlBurger;
-- server Career/BrawlBurger holds the one and hands the clients the other).
--   The burger: ServerStorage.CreatorStore.Loot.Cheeseburger's one MeshPart (made with Studio's
--   mesh generator, docs/LOOT-MODELS.md: nobody else's model). Without that template, a
--   bun-coloured lump, so the gun still throws something.
--   The gun: built here from plain shaped parts as the brawl's other guns are
--   (Career/BrawlGunLooks), one Model in the gun's own frame (the grip at the origin, the barrel
--   along -Z, up +Y: server/Gun's), every part welded to its "Grip". A small black grill with a
--   red lid for a body, a wide steel barrel with a flared mouth and a burger sat in it, a
--   wooden stock, and a red and a yellow squeeze bottle strapped to its left.
-- BrawlBurgerLook.burger(across?) -> a burger (anchored, nothing touches it), `across` studs wide
-- BrawlBurgerLook.build()         -> Model, its Grip, the muzzle (a point in that frame)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = require(ReplicatedStorage.Shared.BrawlBurger)

local Look = {}

local METAL = Enum.Material.Metal
local SMOOTH = Enum.Material.SmoothPlastic
local RUBBER = Enum.Material.Rubber
local WOOD = Enum.Material.Wood
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball
local ALONG = CFrame.Angles(0, math.rad(90), 0) -- a cylinder's axis (local X) down the barrel
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- ...and standing up

local BLACK = Color3.fromRGB(30, 30, 33)
local GRILL = Color3.fromRGB(40, 41, 45)
local STEEL = Color3.fromRGB(128, 130, 134)
local LID = Color3.fromRGB(168, 40, 34)
local TIMBER = Color3.fromRGB(142, 96, 58)
local C = Shared.Colors

local function still(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
end

-- The store's burger, if it's there: its mesh.
local function template(): MeshPart?
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local loot = store and store:FindFirstChild("Loot")
	local t = loot and loot:FindFirstChild(Shared.Template)
	local mesh = t and t:FindFirstChildWhichIsA("MeshPart", true)
	return if mesh and mesh:IsA("MeshPart") then mesh else nil
end

function Look.burger(across: number?): BasePart
	local mesh = template()
	local p: BasePart
	if mesh then
		p = mesh:Clone()
		for _, d in p:GetChildren() do
			if not d:IsA("SurfaceAppearance") then
				d:Destroy() -- (welds, the loot's own bits: only the mesh and its skin)
			end
		end
		for name in p:GetAttributes() do
			p:SetAttribute(name, nil)
		end
		for _, tag in p:GetTags() do
			p:RemoveTag(tag)
		end
	else
		local lump = Instance.new("Part")
		lump.Shape = BALL
		lump.Size = Vector3.new(1.3, 1.3, 1.3)
		lump.Color = C.Bun
		lump.Material = SMOOTH
		lump.TopSurface = Enum.SurfaceType.Smooth
		lump.BottomSurface = Enum.SurfaceType.Smooth
		p = lump
	end
	p.Name = Shared.Model
	if across then
		p.Size *= across / math.max(p.Size.X, p.Size.Z)
	end
	still(p)
	return p
end

function Look.build(): (Model, BasePart, Vector3)
	local m = Instance.new("Model")
	m.Name = "BrawlBurger"
	local handle: BasePart? = nil
	-- A part of it: the first is its Grip, the rest are welded to that.
	local function fix(p: BasePart, at: CFrame): BasePart
		still(p)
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
	local function piece(
		name: string,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	): BasePart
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
		return fix(p, at)
	end

	local bore = 0.17 -- how high the barrel's middle is over the grip's top
	local grip = piece(
		"Grip",
		Vector3.new(0.2, 0.62, 0.3),
		CFrame.new(0, -0.3, 0.06) * CFrame.Angles(math.rad(12), 0, 0),
		BLACK,
		RUBBER
	)
	piece("Stock", Vector3.new(0.18, 0.26, 0.72), CFrame.new(0, 0.04, 0.5), TIMBER, WOOD)
	piece("Butt", Vector3.new(0.22, 0.36, 0.1), CFrame.new(0, 0.02, 0.88), BLACK, RUBBER)
	-- The grill: a slim black box under a red lid, vents down its right side.
	piece("Grill", Vector3.new(0.4, 0.32, 0.9), CFrame.new(0, bore - 0.02, -0.42), GRILL, METAL)
	piece("Lid", Vector3.new(0.44, 0.07, 0.94), CFrame.new(0, bore + 0.175, -0.42), LID, SMOOTH)
	piece("LidRail", Vector3.new(0.05, 0.05, 0.5), CFrame.new(0, bore + 0.23, -0.42), STEEL, METAL)
	for i = 0, 2 do
		piece("Vent", Vector3.new(0.02, 0.05, 0.18), CFrame.new(0.205, bore - 0.02, -0.18 - i * 0.24), BLACK, SMOOTH)
	end
	piece("Trigger", Vector3.new(0.05, 0.14, 0.05), CFrame.new(0, -0.09, -0.15), STEEL, METAL)
	-- The barrel: wide enough for a burger, a flared mouth, and the next one sat in it.
	piece("Barrel", Vector3.new(1.2, 0.46, 0.46), CFrame.new(0, bore, -1.46) * ALONG, STEEL, METAL, CYL)
	piece("Mouth", Vector3.new(0.12, 0.62, 0.62), CFrame.new(0, bore, -2.08) * ALONG, STEEL, METAL, CYL)
	piece("Bore", Vector3.new(0.02, 0.48, 0.48), CFrame.new(0, bore, -2.145) * ALONG, BLACK, SMOOTH, CYL)
	local next_ = Look.burger(0.5)
	next_.Name = "Loaded"
	fix(next_, CFrame.new(0, bore + 0.03, -2.26) * CFrame.Angles(math.rad(-24), 0, 0))
	-- The sauces: a red bottle and a yellow, stood on the left, each with its nozzle.
	for i, color in { LID, C.Cheese } do
		local z = -0.2 - (i - 1) * 0.28
		piece("Bottle", Vector3.new(0.3, 0.15, 0.15), CFrame.new(-0.29, bore - 0.02, z) * UPRIGHT, color, SMOOTH, CYL)
		piece("Nozzle", Vector3.new(0.1, 0.05, 0.05), CFrame.new(-0.29, bore + 0.17, z) * UPRIGHT, color, SMOOTH, CYL)
	end
	piece("Strap", Vector3.new(0.03, 0.05, 0.5), CFrame.new(-0.375, bore - 0.03, -0.34), BLACK, RUBBER)

	m.WorldPivot = CFrame.identity -- (the grip's frame, wherever the box round its parts falls)
	return m, grip, Vector3.new(0, bore, -2.32)
end

return Look
