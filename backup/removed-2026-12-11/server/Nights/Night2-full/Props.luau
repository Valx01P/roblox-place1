-- ModuleScript → Server.Nights.Night2.Props
-- Part builders for the mine: timber sets, rails, lanterns, mine carts, stalagmites and
-- stalactites, miners' remains, crates, chalk arrows and scratched writing, hiding spots.
-- Everything is anchored and built from primitives, plus a few sanitized Creator Store meshes
-- (barrels, drums, crates, a collapsed tent, a timber pile: Props.store, scripts stripped on
-- clone too). Placement helpers raycast against Terrain only, so props sit on the carved rock.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Props = {}

Props.C = {
	Timber = Color3.fromRGB(64, 46, 32),
	TimberDark = Color3.fromRGB(42, 31, 23),
	TimberWet = Color3.fromRGB(52, 42, 34),
	Rust = Color3.fromRGB(78, 52, 38),
	Iron = Color3.fromRGB(48, 46, 44),
	Bone = Color3.fromRGB(196, 186, 160),
	BoneDark = Color3.fromRGB(150, 138, 112),
	Stone = Color3.fromRGB(104, 98, 88),
	StonePale = Color3.fromRGB(128, 120, 104),
	StoneDark = Color3.fromRGB(70, 66, 62),
	Chalk = Color3.fromRGB(228, 226, 214),
	Canvas = Color3.fromRGB(92, 84, 64),
	Flame = Color3.fromRGB(255, 170, 80),
	Rope = Color3.fromRGB(120, 100, 70),
	Red = Color3.fromRGB(150, 36, 28),
}
local C = Props.C

local rng = Random.new(2)
function Props.seed(n: number)
	rng = Random.new(n)
end
function Props.rand(a: number?, b: number?): number
	if a and b then
		return a + rng:NextNumber() * (b - a)
	end
	return rng:NextNumber()
end
local R = Props.rand

-- Terrain-only rays (props never land on other props).
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.IgnoreWater = true
local withWater = RaycastParams.new()
withWater.FilterType = Enum.RaycastFilterType.Include
withWater.IgnoreWater = false

function Props.cast(from: Vector3, dir: Vector3, water: boolean?): RaycastResult?
	local params = if water then withWater else terrainOnly
	params.FilterDescendantsInstances = { workspace.Terrain }
	return workspace:Raycast(from, dir, params)
end

-- Floor under p (searching from `up` studs above it). Returns position + normal, or nil.
function Props.floor(p: Vector3, up: number?, water: boolean?): (Vector3?, Vector3?, Enum.Material?)
	local hit = Props.cast(p + Vector3.new(0, up or 6, 0), Vector3.new(0, -((up or 6) + 30), 0), water)
	if hit then
		return hit.Position, hit.Normal, hit.Material
	end
	return nil, nil, nil
end

function Props.ceiling(p: Vector3, reach: number?): Vector3?
	local hit = Props.cast(p, Vector3.new(0, reach or 80, 0))
	return hit and hit.Position
end

-- Creator Store meshes ------------------------------------------------------------------------
-- ServerStorage.CreatorStore (assets/CreatorStore.rbxm): anchored Models, pivot at the centre
-- of the base, front along -Z. Anything that could run code or talk to clients is stripped from
-- the clone, whatever the file says. nil when the asset (or that template) isn't there: callers
-- fall back to their own part builders.
local STRIP = {
	"Script",
	"LocalScript",
	"ModuleScript",
	"RemoteEvent",
	"RemoteFunction",
	"UnreliableRemoteEvent",
	"BindableEvent",
	"BindableFunction",
}
function Props.store(name: string, cf: CFrame, parent: Instance, scale: number?): Model?
	local lib = ServerStorage:FindFirstChild("CreatorStore")
	local tpl = lib and lib:FindFirstChild(name)
	if not tpl or not tpl:IsA("Model") then
		return nil
	end
	local m = tpl:Clone()
	for _, d in m:GetDescendants() do
		for _, cls in STRIP do
			if d:IsA(cls) then
				d:Destroy()
				break
			end
		end
	end
	if scale and scale ~= 1 then
		m:ScaleTo(m:GetScale() * scale)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- The biggest part of a model (what a prompt hangs on).
function Props.mainPart(m: Model): BasePart?
	local best, bestV = nil, -1
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > bestV then
				best, bestV = d, v
			end
		end
	end
	return best
end

-- Generic part -------------------------------------------------------------------------------

function Props.part(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Wood
	p.Color = C.Timber
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end
local part = Props.part

-- Is the 4-stud terrain voxel around p solid rock all the way through?
local function solidAt(p: Vector3): boolean
	local lo = Vector3.new(math.floor(p.X / 4) * 4, math.floor(p.Y / 4) * 4, math.floor(p.Z / 4) * 4)
	local ok, mats, occ = pcall(function()
		return workspace.Terrain:ReadVoxels(Region3.new(lo, lo + Vector3.new(4, 4, 4)), 4)
	end)
	if not ok or not mats then
		return false
	end
	local m = mats[1][1][1]
	return m ~= Enum.Material.Air and m ~= Enum.Material.Water and occ[1][1][1] >= 0.95
end

-- How far along `dir` from `at` the rock is solid right through (nil: it's a thin shell).
function Props.solidDepth(at: Vector3, dir: Vector3): number?
	local d = dir.Unit
	for k = 4, 16, 2 do
		if solidAt(at + d * k) then
			return k
		end
	end
	return nil
end

-- A hidden iron pin driven from `at` into the rock along `dir` (up for things hung from the roof,
-- into the wall for signs). It's what holds them up, and it tells the build audit so: its middle
-- sits in solid rock (Props.solidDepth picks the length unless `len` is given).
function Props.pin(parent: Instance, at: Vector3, dir: Vector3, len: number?): Part
	local d = dir.Unit
	local l = len or 2 * (Props.solidDepth(at, d) or 6)
	return part(parent, {
		Name = "Pin",
		Size = Vector3.new(0.2, 0.2, l),
		CFrame = CFrame.lookAt(at + d * (l / 2), at + d * l),
		Color = C.Iron,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanTouch = false,
		CastShadow = false,
	})
end

function Props.egg(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(parent, { Size = size, CFrame = cf, Color = color, Material = material or Enum.Material.Slate })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- A plank/beam between two points.
function Props.beam(
	parent: Instance,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3?,
	material: Enum.Material?
): Part
	return part(parent, {
		Name = "Timber",
		Size = Vector3.new(w, h, (b - a).Magnitude),
		CFrame = CFrame.lookAt((a + b) / 2, b),
		Color = color or C.Timber,
		Material = material or Enum.Material.Wood,
	})
end

-- Lights ----------------------------------------------------------------------------------------

export type Lantern = {
	light: PointLight?,
	glow: PointLight?, -- the short inner layer (see glowLayer)
	flame: BasePart?,
	glass: BasePart?,
	lit: boolean,
	base: number,
	pos: Vector3,
}

-- Local lights don't dim with distance (flat out to ~0.75 x Range, then gone), so one flame
-- lights the far wall of a drift as hard as the timber it hangs from. A short, shadowless inner
-- layer on top of a dimmer outer one fakes the falloff: bright by the flame, dim further off.
local function glowLayer(holder: BasePart, outer: PointLight): PointLight
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Color = outer.Color
	glow.Range = math.max(5, outer.Range * 0.42)
	glow.Brightness = outer.Brightness * 0.55
	glow.Shadows = false
	glow:SetAttribute("Flicker", (outer:GetAttribute("Flicker") or 0.3) * 0.6)
	CollectionService:AddTag(glow, "FlameLight")
	glow.Parent = holder
	outer.Brightness *= 0.72
	return glow
end

-- An oil lantern hanging from `top` (a point on a beam or the rock). `lit` false = long dead.
-- opts.rock: `top` is on the rock itself (a pin goes up into it).
function Props.lantern(parent: Instance, top: Vector3, lit: boolean, opts: { [string]: any }?): Lantern
	local m = Instance.new("Model")
	m.Name = if lit then "Lantern" else "DeadLantern"
	m.Parent = parent
	local drop = (opts and opts.drop) or 1.2
	local c = top - Vector3.new(0, drop + 0.7, 0)
	local tilt = CFrame.Angles(math.rad(R(-6, 6)), R(0, 6.28), math.rad(R(-6, 6)))
	local base = CFrame.new(c) * tilt
	if opts and opts.rock then
		Props.pin(m, top, Vector3.yAxis)
	end
	part(m, {
		Name = "Wire",
		Size = Vector3.new(0.06, drop, 0.06),
		CFrame = CFrame.new(top - Vector3.new(0, drop / 2, 0)),
		Color = C.Iron,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = false,
	})
	part(m, {
		Name = "Cap",
		Size = Vector3.new(0.75, 0.25, 0.75),
		CFrame = base * CFrame.new(0, 0.55, 0),
		Color = C.Rust,
		Material = Enum.Material.CorrodedMetal,
		CanCollide = false,
	})
	part(m, {
		Name = "Base",
		Size = Vector3.new(0.8, 0.2, 0.8),
		CFrame = base * CFrame.new(0, -0.5, 0),
		Color = C.Rust,
		Material = Enum.Material.CorrodedMetal,
		CanCollide = false,
	})
	local glass = part(m, {
		Name = "Glass",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.85, 0.6, 0.6),
		CFrame = base * CFrame.Angles(0, 0, math.rad(90)),
		Color = if lit then Color3.fromRGB(255, 196, 120) else Color3.fromRGB(40, 36, 30),
		Material = Enum.Material.Glass,
		Transparency = 0.45,
		CanCollide = false,
		CastShadow = false,
	})
	local result: Lantern = { light = nil, glow = nil, flame = nil, glass = glass, lit = lit, base = 0, pos = c }
	if lit then
		local flame = part(m, {
			Name = "Flame",
			Size = Vector3.new(0.14, 0.3, 0.14),
			CFrame = base,
			Color = C.Flame,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
		})
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = flame
		local light = Instance.new("PointLight")
		light.Name = "Flame"
		light.Color = Color3.fromRGB(255, 160, 80)
		light.Range = (opts and opts.range) or 17
		light.Brightness = (opts and opts.brightness) or 1.1
		light.Shadows = true
		light.Parent = flame
		light:SetAttribute("Flicker", (opts and opts.flicker) or 0.32)
		result.glow = glowLayer(flame, light)
		CollectionService:AddTag(light, "FlameLight")
		result.light = light
		result.flame = flame
		result.base = light.Brightness
	end
	return result
end

-- A cluster of candle stubs on a rock (the dead miner's little shrine). Lit, flickering.
function Props.candles(parent: Instance, at: Vector3, n: number): Lantern
	local m = Instance.new("Model")
	m.Name = "Candles"
	m.Parent = parent
	local first: BasePart? = nil
	for i = 1, n do
		local a = i / n * math.pi * 2 + R(-0.4, 0.4)
		local r = R(0.2, 0.9)
		local h = R(0.3, 0.9)
		local p = at + Vector3.new(math.cos(a) * r, h / 2, math.sin(a) * r)
		part(m, {
			Name = "Stub",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(h, 0.26, 0.26),
			CFrame = CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(222, 214, 190),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
		local f = part(m, {
			Name = "Flame",
			Size = Vector3.new(0.1, 0.22, 0.1),
			CFrame = CFrame.new(p + Vector3.new(0, h / 2 + 0.12, 0)),
			Color = C.Flame,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
		})
		first = first or f
	end
	-- Old wax puddled on the rock.
	part(m, {
		Name = "Wax",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, 2.2, 2.2),
		CFrame = CFrame.new(at + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(206, 198, 172),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	local light = Instance.new("PointLight")
	light.Name = "Flame"
	light.Color = Color3.fromRGB(255, 150, 70)
	light.Range = 13
	light.Brightness = 0.9
	light.Shadows = true
	light:SetAttribute("Flicker", 0.25)
	light.Parent = first
	local glow = glowLayer(first :: BasePart, light)
	CollectionService:AddTag(light, "FlameLight")
	return { light = light, glow = glow, flame = first, glass = nil, lit = true, base = light.Brightness, pos = at }
end

-- Rock formations ---------------------------------------------------------------------------

local function stoneColor(): Color3
	local k = R(0.82, 1.1)
	local base = if R() < 0.5 then C.Stone else C.StonePale
	return Color3.new(math.min(1, base.R * k), math.min(1, base.G * k), math.min(1, base.B * k))
end

-- A tapered stalagmite (two stacked ellipsoids). Only the stubby base collides.
function Props.stalagmite(parent: Instance, floor: Vector3, h: number, r: number, wet: boolean?)
	local tilt = CFrame.Angles(math.rad(R(-7, 7)), R(0, 6.28), math.rad(R(-7, 7)))
	local cf = CFrame.new(floor) * tilt
	local color = stoneColor()
	local mat = if R() < 0.6 then Enum.Material.Limestone else Enum.Material.Slate
	local base = Props.egg(parent, Vector3.new(r * 2, h * 0.5, r * 2.1), cf * CFrame.new(0, h * 0.08, 0), color, mat)
	base.Name = "Stalagmite"
	base.CanCollide = r > 0.9
	base.Reflectance = if wet then 0.08 else 0.02
	local spire =
		Props.egg(parent, Vector3.new(r * 0.95, h, r), cf * CFrame.new(R(-0.15, 0.15) * r, h * 0.45, 0), color, mat)
	spire.Name = "Stalagmite"
	spire.CanCollide = false
	spire.CanQuery = false
	spire.Reflectance = base.Reflectance
end

-- A stalactite hanging from a ceiling point. Never collides. Not where the rock above is only a
-- thin shell (nothing to hang from).
function Props.stalactite(parent: Instance, ceiling: Vector3, h: number, r: number)
	local depth = Props.solidDepth(ceiling, Vector3.yAxis)
	if not depth then
		return
	end
	local tilt = CFrame.Angles(math.rad(R(-5, 5)), R(0, 6.28), math.rad(R(-5, 5)))
	local cf = CFrame.new(ceiling) * tilt
	local color = stoneColor()
	local root = Props.egg(
		parent,
		Vector3.new(r * 2, h * 0.45, r * 2),
		cf * CFrame.new(0, -h * 0.06, 0),
		color,
		Enum.Material.Limestone
	)
	root.Name = "Stalactite"
	root.CanCollide = false
	root.CanQuery = false
	root.Reflectance = 0.06
	local tip = Props.egg(
		parent,
		Vector3.new(r * 0.8, h, r * 0.8),
		cf * CFrame.new(0, -h * 0.45, 0),
		color,
		Enum.Material.Limestone
	)
	tip.Name = "Stalactite"
	tip.CanCollide = false
	tip.CanQuery = false
	tip.Reflectance = 0.06
	Props.pin(parent, ceiling, Vector3.yAxis, depth * 2).Name = "Stalactite"
end

-- A column where a stalactite met a stalagmite.
function Props.column(parent: Instance, floor: Vector3, ceiling: Vector3, r: number)
	local h = ceiling.Y - floor.Y
	local color = stoneColor()
	local mid = Props.egg(
		parent,
		Vector3.new(r * 1.3, h + 1, r * 1.3),
		CFrame.new((floor + ceiling) / 2),
		color,
		Enum.Material.Limestone
	)
	mid.Name = "Column"
	for _, y in { floor.Y + h * 0.12, ceiling.Y - h * 0.12 } do
		local flare = Props.egg(
			parent,
			Vector3.new(r * 2.4, h * 0.35, r * 2.4),
			CFrame.new(floor.X, y, floor.Z),
			color,
			Enum.Material.Limestone
		)
		flare.Name = "Column"
		flare.CanCollide = false
	end
end

-- Loose rocks and rubble.
function Props.rubble(parent: Instance, at: Vector3, n: number, spread: number, size: number?)
	for _ = 1, n do
		local s = (size or 1) * R(0.4, 1.4)
		local p = at + Vector3.new(R(-spread, spread), 0, R(-spread, spread))
		local f = Props.floor(p, 4)
		if f then
			local rock = part(parent, {
				Name = "Rubble",
				Size = Vector3.new(s * R(0.8, 1.6), s * R(0.5, 1), s * R(0.8, 1.5)),
				CFrame = CFrame.new(f + Vector3.new(0, s * 0.2, 0))
					* CFrame.Angles(R(-0.6, 0.6), R(0, 6.28), R(-0.6, 0.6)),
				Color = C.StoneDark:Lerp(C.Stone, R()),
				Material = if R() < 0.5 then Enum.Material.Slate else Enum.Material.Rock,
				CanCollide = s > 1.4,
			})
			rock.CastShadow = s > 0.8
		end
	end
end

-- Mine furniture ------------------------------------------------------------------------------

-- A timber set: two posts and a cap beam across a drift. `broken` sags and leans.
function Props.timberSet(
	parent: Instance,
	left: Vector3,
	right: Vector3,
	floorY: number,
	capY: number,
	broken: boolean?
)
	local sag = if broken then R(-0.9, -0.3) else 0
	local lean = if broken then math.rad(R(-14, 14)) else 0
	for i, p in { left, right } do
		local top = Vector3.new(p.X, capY - 0.4, p.Z)
		local bottom = Vector3.new(p.X, floorY - 0.6, p.Z)
		local post = part(parent, {
			Name = "Post",
			Size = Vector3.new(0.9, top.Y - bottom.Y, 0.9),
			CFrame = CFrame.new((top + bottom) / 2) * CFrame.Angles(if i == 1 then lean else 0, 0, 0),
			Color = if R() < 0.5 then C.Timber else C.TimberWet,
			Material = Enum.Material.Wood,
		})
		post.CastShadow = true
	end
	local a = Vector3.new(left.X, capY, left.Z)
	local b = Vector3.new(right.X, capY + sag, right.Z)
	local span = (b - a).Unit
	local cap = Props.beam(parent, a - span * 0.8, b + span * 0.8, 1, 1, if R() < 0.4 then C.TimberDark else C.Timber)
	cap.Name = "Cap"
	return cap
end

-- Rails + sleepers along a straight run (non-colliding so nothing trips on them).
function Props.rails(parent: Instance, a: Vector3, b: Vector3)
	local dir = (b - a)
	local len = dir.Magnitude
	if len < 1 then
		return
	end
	dir = dir.Unit
	local side = Vector3.new(-dir.Z, 0, dir.X)
	for _, s in { -1.6, 1.6 } do
		local ra = a + side * s + Vector3.new(0, 0.32, 0)
		local rb = b + side * s + Vector3.new(0, 0.32, 0)
		local rail = Props.beam(parent, ra, rb, 0.22, 0.26, C.Rust, Enum.Material.CorrodedMetal)
		rail.Name = "Rail"
		rail.CanCollide = false
		rail.CastShadow = false
	end
	local n = math.floor(len / 3.2)
	for i = 0, n do
		local p = a + dir * (i * 3.2 + 0.8)
		if R() < 0.92 then
			local at = p + Vector3.new(0, 0.1, 0)
			part(parent, {
				Name = "Sleeper",
				Size = Vector3.new(4.6, 0.25, 0.75),
				CFrame = CFrame.lookAt(at, at + dir) * CFrame.Angles(0, math.rad(R(-5, 5)), 0),
				Color = C.TimberDark,
				Material = Enum.Material.Wood,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
end

-- An ore cart. `overturned` lies on its side, spilling ore.
function Props.cart(parent: Instance, floor: Vector3, yaw: number, overturned: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "MineCart"
	m.Parent = parent
	local base = CFrame.new(floor) * CFrame.Angles(0, yaw, 0)
	if overturned then
		base *= CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, math.rad(96)) * CFrame.new(0, -2.2, 0)
	end
	local rust = C.Rust
	local function plate(size: Vector3, offset: CFrame, color: Color3?)
		return part(m, {
			Name = "Plate",
			Size = size,
			CFrame = base * offset,
			Color = color or rust,
			Material = Enum.Material.CorrodedMetal,
		})
	end
	plate(Vector3.new(3.6, 0.25, 5.6), CFrame.new(0, 1.2, 0))
	plate(Vector3.new(0.25, 2.4, 5.6), CFrame.new(-1.8, 2.3, 0))
	plate(Vector3.new(0.25, 2.4, 5.6), CFrame.new(1.8, 2.3, 0))
	plate(Vector3.new(3.6, 2.4, 0.25), CFrame.new(0, 2.3, -2.8))
	plate(Vector3.new(3.6, 2.4, 0.25), CFrame.new(0, 2.3, 2.8))
	for _, x in { -1.9, 1.9 } do
		plate(Vector3.new(0.3, 0.3, 5.9), CFrame.new(x, 3.45, 0), C.Iron)
	end
	for _, x in { -1.2, 1.2 } do
		for _, z in { -1.8, 1.8 } do
			local w = part(m, {
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.35, 1.3, 1.3),
				CFrame = base * CFrame.new(x * 1.35, 0.65, z),
				Color = C.Iron,
				Material = Enum.Material.Metal,
			})
			w.CanCollide = false
		end
	end
	if not overturned then
		Props.egg(m, Vector3.new(3.2, 1.6, 5.2), base * CFrame.new(0, 3.0, 0), C.StoneDark, Enum.Material.Slate).Name =
			"Ore"
	end
	return m
end

-- A wooden crate. `stencil` paints a warning on its front.
function Props.crate(parent: Instance, floor: Vector3, size: Vector3, yaw: number, stencil: string?): Part
	local cf = CFrame.new(floor + Vector3.new(0, size.Y / 2, 0)) * CFrame.Angles(0, yaw, 0)
	local box = part(parent, {
		Name = "Crate",
		Size = size,
		CFrame = cf,
		Color = Color3.fromRGB(92, 70, 46):Lerp(Color3.fromRGB(70, 56, 40), R()),
		Material = Enum.Material.WoodPlanks,
	})
	for _, y in { -size.Y / 2 + 0.25, size.Y / 2 - 0.25 } do
		part(parent, {
			Name = "Band",
			Size = Vector3.new(size.X + 0.08, 0.3, size.Z + 0.08),
			CFrame = cf * CFrame.new(0, y, 0),
			Color = C.TimberDark,
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end
	if stencil then
		Props.label(box, stencil, {
			Font = Enum.Font.Arcade,
			TextColor3 = Color3.fromRGB(150, 40, 30),
			TextTransparency = 0.25,
		})
	end
	return box
end

-- A SurfaceGui label on a part face.
function Props.label(p: BasePart, text: string, props: { [string]: any }?): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.SpecialElite
	label.TextColor3 = C.Chalk
	label.Parent = gui
	for k, v in props or {} do
		if k == "Face" or k == "LightInfluence" or k == "PixelsPerStud" then
			(gui :: any)[k] = v
		else
			(label :: any)[k] = v
		end
	end
	return gui
end

-- Writing on the rock ---------------------------------------------------------------------------

-- A thin invisible card flush with the wall hit by a ray from `from` along `dir`. Its Front
-- face looks out of the wall. Returns nil when the ray finds no wall.
local function wallCard(parent: Instance, from: Vector3, dir: Vector3, w: number, h: number): Part?
	local hit = Props.cast(from, dir.Unit * 30)
	if not hit then
		return nil
	end
	local n = hit.Normal
	if math.abs(n.Y) > 0.8 then
		return nil
	end
	local pos = hit.Position + n * 0.12
	local flatN = Vector3.new(n.X, 0, n.Z)
	flatN = if flatN.Magnitude > 0.01 then flatN.Unit else -dir.Unit
	return part(parent, {
		Name = "Writing",
		Size = Vector3.new(w, h, 0.05),
		CFrame = CFrame.lookAt(pos, pos + flatN),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
end

-- Chalk/scratched words on the wall (only readable in your own light: LightInfluence 1).
function Props.writing(
	parent: Instance,
	from: Vector3,
	dir: Vector3,
	text: string,
	w: number,
	h: number,
	opts: { [string]: any }?
)
	local card = wallCard(parent, from, dir, w, h)
	if not card then
		return nil
	end
	local scratched = opts and opts.scratched
	Props.label(card, text, {
		Font = if scratched then Enum.Font.Fondamento else Enum.Font.PermanentMarker,
		TextColor3 = if scratched then Color3.fromRGB(170, 160, 140) else C.Chalk,
		TextTransparency = if scratched then 0.25 else 0.12,
		Rotation = (opts and opts.rotation) or R(-6, 6),
		PixelsPerStud = 30,
	})
	return card
end

-- A chalk arrow on the wall pointing along `travel` (a horizontal direction).
function Props.arrow(parent: Instance, from: Vector3, toWall: Vector3, travel: Vector3, crossed: boolean?)
	local card = wallCard(parent, from, toWall, 3, 1.6)
	if not card then
		return nil
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	gui.Parent = card
	-- The viewer's right on the Front face is the card's -RightVector.
	local right = -card.CFrame.RightVector
	local pointsRight = travel:Dot(right) >= 0
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(100, 50)
	holder.BackgroundTransparency = 1
	holder.Rotation = (if pointsRight then 0 else 180) + R(-7, 7)
	holder.Parent = gui
	local function stroke(x: number, y: number, len: number, rot: number)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(len, 6)
		f.Rotation = rot
		f.BackgroundColor3 = C.Chalk
		f.BackgroundTransparency = 0.18
		f.BorderSizePixel = 0
		f.Parent = holder
	end
	stroke(44, 25, 76, R(-3, 3))
	stroke(74, 16, 26, 35)
	stroke(74, 34, 26, -35)
	if crossed then
		-- Scrubbed out: someone changed their mind.
		stroke(50, 25, 70, 70)
		stroke(50, 25, 70, -64)
	end
	return card
end

-- Miners' remains ---------------------------------------------------------------------------------

-- A skeleton slumped against the wall at `floor`, facing `facing` (horizontal unit vector).
function Props.skeleton(parent: Instance, floor: Vector3, facing: Vector3, opts: { [string]: any }?): Model
	local m = Instance.new("Model")
	m.Name = "Remains"
	m.Parent = parent
	local base = CFrame.lookAt(floor, floor + facing)
	local function bone(size: Vector3, offset: CFrame, color: Color3?, shape: Enum.PartType?)
		local p = part(m, {
			Name = "Bone",
			Size = size,
			CFrame = base * offset,
			Color = color or C.Bone,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
		if shape then
			p.Shape = shape
		end
		return p
	end
	-- Sitting: pelvis on the floor, back against the wall (+Z is behind).
	bone(Vector3.new(1.2, 0.45, 0.7), CFrame.new(0, 0.3, 0.9))
	for i = 0, 3 do
		bone(
			Vector3.new(0.28, 0.42, 0.28),
			CFrame.new(0, 0.8 + i * 0.42, 1.05 + i * 0.05) * CFrame.Angles(math.rad(-10), 0, 0),
			C.BoneDark
		)
	end
	for i = 0, 3 do
		local y = 1.25 + i * 0.3
		bone(Vector3.new(1.3 - i * 0.12, 0.09, 0.75), CFrame.new(0, y, 0.85) * CFrame.Angles(math.rad(-8), 0, 0))
	end
	local skullCF = CFrame.new(0.15, 2.65, 0.75) * CFrame.Angles(math.rad(25), math.rad(R(-30, 30)), math.rad(18))
	bone(Vector3.new(0.85, 0.85, 0.85), skullCF, C.Bone, Enum.PartType.Ball)
	bone(
		Vector3.new(0.55, 0.2, 0.45),
		skullCF * CFrame.new(0, -0.42, -0.2) * CFrame.Angles(math.rad(25), 0, 0),
		C.BoneDark
	)
	for _, s in { -1, 1 } do
		bone(
			Vector3.new(0.2, 0.2, 0.18),
			skullCF * CFrame.new(s * 0.18, 0.05, -0.38),
			Color3.fromRGB(20, 16, 14),
			Enum.PartType.Ball
		)
		-- Legs out in front.
		bone(Vector3.new(0.22, 0.22, 1.7), CFrame.new(s * 0.4, 0.25, -0.1) * CFrame.Angles(0, math.rad(s * 8), 0))
		bone(Vector3.new(0.2, 0.2, 1.6), CFrame.new(s * 0.55, 0.2, -1.65) * CFrame.Angles(0, math.rad(s * 4), 0))
		part(m, {
			Name = "Boot",
			Size = Vector3.new(0.6, 0.7, 1.1),
			CFrame = base * CFrame.new(s * 0.6, 0.35, -2.6) * CFrame.Angles(math.rad(-20), 0, 0),
			Color = Color3.fromRGB(34, 28, 24),
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
		-- Arms hanging down at the sides.
		bone(Vector3.new(0.18, 1.2, 0.18), CFrame.new(s * 0.78, 1.55, 0.8) * CFrame.Angles(0, 0, math.rad(s * 10)))
		bone(Vector3.new(0.16, 1.1, 0.16), CFrame.new(s * 0.92, 0.6, 0.45) * CFrame.Angles(math.rad(50), 0, 0))
	end
	-- Hard hat with its dead lamp, knocked askew.
	if not (opts and opts.nohat) then
		local hat = CFrame.new(R(-1.2, 1.2), 0.3, -0.6) * CFrame.Angles(math.rad(R(-20, 20)), R(0, 6.28), math.rad(70))
		part(m, {
			Name = "Hat",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.05, 1.05, 1.05),
			CFrame = base * hat,
			Color = Color3.fromRGB(96, 78, 40),
			Material = Enum.Material.Plastic,
			CanCollide = false,
		})
		part(m, {
			Name = "Brim",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.08, 1.4, 1.4),
			CFrame = base * hat * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(86, 70, 36),
			Material = Enum.Material.Plastic,
			CanCollide = false,
		})
	end
	return m
end

-- Hiding spots ------------------------------------------------------------------------------------

export type Locker = { Model: Model, Prompt: ProximityPrompt, Inside: CFrame, Exit: CFrame, Eye: Attachment }

local function hidePrompt(parent: BasePart, action: string, object: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

local function finishLocker(
	m: Model,
	doorPart: BasePart,
	prompt: ProximityPrompt,
	inside: CFrame,
	exit: CFrame,
	eyeCF: CFrame,
	sound: string?
): Locker
	CollectionService:AddTag(m, Config.Tags.Locker)
	m:SetAttribute("Occupied", false)
	if sound then
		-- (client UI/Scares plays it as you get in and out; the default is a steel locker slam)
		m:SetAttribute("HideSound", sound)
	end
	m.PrimaryPart = doorPart
	local eye = Instance.new("Attachment")
	eye.Name = "Eye"
	eye.Parent = doorPart
	eye.WorldCFrame = eyeCF
	return { Model = m, Prompt = prompt, Inside = inside, Exit = exit, Eye = eye }
end

-- An overturned ore skip you can crawl under. `floor` on the ground, the opening faces `out`.
function Props.cartHide(parent: Instance, floor: Vector3, out: Vector3): Locker
	local m = Instance.new("Model")
	m.Name = "HideLocker"
	m.Parent = parent
	local base = CFrame.lookAt(floor, floor + out) -- -Z (look) = out of the hide
	local function plate(size: Vector3, offset: Vector3, color: Color3?)
		return part(m, {
			Name = "Skip",
			Size = size,
			CFrame = base * CFrame.new(offset),
			Color = color or C.Rust,
			Material = Enum.Material.CorrodedMetal,
		})
	end
	-- Upside down: the "floor" plate is the roof now, walls go down into the dirt.
	plate(Vector3.new(6.4, 0.3, 4.6), Vector3.new(0, 4.4, 0))
	plate(Vector3.new(0.3, 4.6, 4.6), Vector3.new(-3.2, 2.1, 0))
	plate(Vector3.new(0.3, 4.6, 4.6), Vector3.new(3.2, 2.1, 0))
	plate(Vector3.new(6.4, 4.6, 0.3), Vector3.new(0, 2.1, 2.3))
	-- Front wall with a rusted-through slot at eye level.
	local door = plate(Vector3.new(6.4, 2.6, 0.3), Vector3.new(0, 1.1, -2.3))
	plate(Vector3.new(6.4, 0.9, 0.3), Vector3.new(0, 4.0, -2.3))
	plate(Vector3.new(2.6, 0.9, 0.3), Vector3.new(-1.9, 3.1, -2.3))
	plate(Vector3.new(2.6, 0.9, 0.3), Vector3.new(1.9, 3.1, -2.3))
	for _, x in { -2, 2 } do
		for _, z in { -1.4, 1.4 } do
			part(m, {
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.35, 1.3, 1.3),
				CFrame = base * CFrame.new(x, 4.9, z),
				Color = C.Iron,
				Material = Enum.Material.Metal,
				CanCollide = false,
			})
		end
	end
	local prompt = hidePrompt(door, "Crawl under", "Overturned cart")
	return finishLocker(
		m,
		door,
		prompt,
		base * CFrame.new(0, 2.2, 0.6),
		base * CFrame.new(0, 3, -4.6),
		base * CFrame.new(0, 3.1, -2.0),
		"N2Scrape"
	)
end

-- A narrow cleft between two slabs of rock against the wall; the mouth faces `out`.
function Props.creviceHide(parent: Instance, floor: Vector3, out: Vector3): Locker
	local m = Instance.new("Model")
	m.Name = "HideLocker"
	m.Parent = parent
	local base = CFrame.lookAt(floor, floor + out)
	local function slab(size: Vector3, offset: CFrame)
		return part(m, {
			Name = "Slab",
			Size = size,
			CFrame = base * offset,
			Color = C.StoneDark:Lerp(C.Stone, R(0, 0.4)),
			Material = Enum.Material.Slate,
		})
	end
	slab(Vector3.new(1.6, 9, 6.5), CFrame.new(-2.2, 4, 0.8) * CFrame.Angles(0, math.rad(6), math.rad(-5)))
	slab(Vector3.new(1.6, 9, 6.5), CFrame.new(2.2, 4, 0.8) * CFrame.Angles(0, math.rad(-6), math.rad(5)))
	slab(Vector3.new(5.6, 1.4, 6.8), CFrame.new(0, 8.2, 0.8) * CFrame.Angles(math.rad(-4), 0, math.rad(3)))
	slab(Vector3.new(5, 9, 1.4), CFrame.new(0, 4, 4))
	-- A hanging slab half closes the mouth.
	local door = slab(Vector3.new(4.4, 3.6, 0.8), CFrame.new(0, 6.6, -2.4) * CFrame.Angles(math.rad(8), 0, 0))
	local prompt = hidePrompt(door, "Squeeze in", "Crevice")
	return finishLocker(
		m,
		door,
		prompt,
		base * CFrame.new(0, 3, 1.6),
		base * CFrame.new(0, 3, -4.4),
		base * CFrame.new(0, 4.4, -1.6),
		"Pickup"
	)
end

-- A collapsed side drift: fallen timbers across a niche you can wedge yourself behind.
function Props.collapseHide(parent: Instance, floor: Vector3, out: Vector3): Locker
	local m = Instance.new("Model")
	m.Name = "HideLocker"
	m.Parent = parent
	local base = CFrame.lookAt(floor, floor + out)
	local door: BasePart? = nil
	for i = 1, 5 do
		local y = 0.8 + i * 1.25
		local p = Props.beam(
			m,
			(base * CFrame.new(-3.2, y + R(-0.5, 0.5), -1.6)).Position,
			(base * CFrame.new(3.2, y + R(-0.8, 0.8), -1.4 + R(-0.4, 0.4))).Position,
			0.9,
			0.9,
			if i % 2 == 0 then C.TimberDark else C.TimberWet
		)
		if i == 2 then
			door = p
		end
	end
	for _, s in { -1, 1 } do
		part(m, {
			Name = "Post",
			Size = Vector3.new(0.9, 8, 0.9),
			CFrame = base * CFrame.new(s * 3.2, 3.6, -1.2) * CFrame.Angles(0, 0, math.rad(s * R(4, 14))),
			Color = C.Timber,
			Material = Enum.Material.Wood,
		})
	end
	Props.rubble(m, (base * CFrame.new(0, 0, 0.8)).Position, 5, 2, 1)
	local d = door :: BasePart
	local prompt = hidePrompt(d, "Hide", "Collapsed drift")
	return finishLocker(
		m,
		d,
		prompt,
		base * CFrame.new(0, 3, 1.2),
		base * CFrame.new(0, 3, -4.2),
		base * CFrame.new(0.4, 4.4, -0.6),
		"N2Creak"
	)
end

-- A big wooden powder chest. Lid opening faces `out`.
function Props.chestHide(parent: Instance, floor: Vector3, out: Vector3): Locker
	local m = Instance.new("Model")
	m.Name = "HideLocker"
	m.Parent = parent
	local base = CFrame.lookAt(floor, floor + out)
	local function board(size: Vector3, offset: Vector3)
		return part(m, {
			Name = "Chest",
			Size = size,
			CFrame = base * CFrame.new(offset),
			Color = Color3.fromRGB(84, 62, 40),
			Material = Enum.Material.WoodPlanks,
		})
	end
	board(Vector3.new(4.4, 0.3, 3.2), Vector3.new(0, 5.6, 0))
	board(Vector3.new(0.3, 5.6, 3.2), Vector3.new(-2.2, 2.8, 0))
	board(Vector3.new(0.3, 5.6, 3.2), Vector3.new(2.2, 2.8, 0))
	board(Vector3.new(4.4, 5.6, 0.3), Vector3.new(0, 2.8, 1.6))
	local door = board(Vector3.new(4.4, 4.2, 0.3), Vector3.new(0, 2.1, -1.6))
	board(Vector3.new(4.4, 0.9, 0.3), Vector3.new(0, 5.2, -1.6))
	local front = Props.label(
		door,
		"DANGER\nBLASTING CAPS",
		{ Font = Enum.Font.Arcade, TextColor3 = C.Red, TextTransparency = 0.3 }
	)
	front.PixelsPerStud = 20
	local prompt = hidePrompt(door, "Climb in", "Powder chest")
	return finishLocker(
		m,
		door,
		prompt,
		base * CFrame.new(0, 2.9, 0.2),
		base * CFrame.new(0, 3, -3.8),
		base * CFrame.new(0, 4.6, -1.3),
		"N2Crate"
	)
end

-- Kickable clutter ------------------------------------------------------------------------------
-- Things lying about the drifts that you walk into in the dark and send clattering: a rusted ore
-- bucket, a miner's oil lamp, an oil can. Built anchored here; the caller makes them loose
-- (server/Map/Props.loosen: unanchored, colliding, tagged LooseProp, back home each round). The
-- model's name is its LOOSE / CLATTER kind there.
Props.LOOSE_KINDS = { "OreBucket", "MineLamp", "OilCan" }

local function cyl(
	m: Model,
	name: string,
	len: number,
	dia: number,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material
): Part
	-- (Cylinders run along X: `cf` stands it upright.)
	return part(m, {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(len, dia, dia),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = mat,
	})
end

function Props.clutter(parent: Instance, kind: string, floor: Vector3, yaw: number): Model?
	local m = Instance.new("Model")
	m.Name = kind
	local base = CFrame.new(floor) * CFrame.Angles(0, yaw, 0)
	local rust = C.Rust:Lerp(C.Iron, R(0, 0.5))
	if kind == "OreBucket" then
		cyl(m, "Body", 1.25, 1.2, base * CFrame.new(0, 0.66, 0), rust, Enum.Material.CorrodedMetal)
		cyl(m, "Rim", 0.12, 1.3, base * CFrame.new(0, 1.28, 0), C.Iron, Enum.Material.CorrodedMetal)
		part(m, {
			Name = "Handle",
			Size = Vector3.new(1.25, 0.08, 0.08),
			CFrame = base * CFrame.new(0, 1.42, 0) * CFrame.Angles(0, 0, math.rad(R(-25, 25))),
			Color = C.Iron,
			Material = Enum.Material.Metal,
		})
	elseif kind == "MineLamp" then
		cyl(m, "Font", 0.42, 0.62, base * CFrame.new(0, 0.23, 0), Color3.fromRGB(96, 78, 46), Enum.Material.Metal)
		local glass =
			cyl(m, "Glass", 0.55, 0.42, base * CFrame.new(0, 0.71, 0), Color3.fromRGB(70, 66, 52), Enum.Material.Glass)
		glass.Transparency = 0.45
		cyl(m, "Cap", 0.18, 0.5, base * CFrame.new(0, 1.06, 0), Color3.fromRGB(80, 66, 40), Enum.Material.Metal)
		part(m, {
			Name = "Bail",
			Size = Vector3.new(0.06, 0.5, 0.06),
			CFrame = base * CFrame.new(0, 1.38, 0),
			Color = C.Iron,
			Material = Enum.Material.Metal,
		})
	elseif kind == "OilCan" then
		cyl(
			m,
			"Body",
			0.8,
			0.85,
			base * CFrame.new(0, 0.42, 0),
			Color3.fromRGB(70, 72, 50),
			Enum.Material.CorrodedMetal
		)
		part(m, {
			Name = "Spout",
			Size = Vector3.new(0.12, 0.12, 0.8),
			CFrame = base * CFrame.new(0, 0.95, -0.3) * CFrame.Angles(math.rad(-40), 0, 0),
			Color = C.Iron,
			Material = Enum.Material.Metal,
		})
	else
		m:Destroy()
		return nil
	end
	m.Parent = parent
	return m
end

return Props
