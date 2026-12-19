-- ModuleScript → Server.Nights.Career.Base
-- The career mode's base camp and the crew's box truck (docs/CAREER.md, part A).
--
-- The base is a freight depot's fenced lot in Career's south-east corner (x 4600..4950, z 600..950),
-- seen by day (the crew's back at 7 am; client Career/Session lights it): asphalt with painted bays
-- and a few parked cars (live ones stand in their place, to shoot up: Career/BaseCars), where the
-- truck parks, the giant sell crate with its lever, the depot (an office block and a warehouse
-- with dock doors) with its generator, a container, light poles, and the gate with the "back to
-- the lobby" sign; grass and conifers round the outside. The fence is closed: you only come and go
-- in the truck (Session fades between the base and a job).
--
-- The truck is one anchored model that moves (Base.moveTruck): parked here between jobs, at the
-- job's TruckSpot during one. Its frame: the pivot is on the ground under it; LookVector is the
-- cab's way. The cab's front is 13.5 studs ahead of the pivot, the cargo box runs from 5.5 ahead
-- to 11 behind, and its ramp reaches the ground 19 behind (the truck's 10 wide). Inside the box:
-- a lamp, a bench, the job board on the left wall (its prompt opens the job picker), and across the
-- front wall a workbench (Creator Store "Workbench") with the store's computer on it (Base.screen:
-- client Career/Session's store view; usable at base only) and a shop stool before it (Base.stool:
-- Session sits you on it while you browse).
-- For the loot code (part C): the model is tagged "CareerTruck"; its "LoadZone" part (invisible,
-- CanCollide/CanQuery off, CanTouch on) is the cargo box's inside, and its "BackPrompt" part
-- (invisible) sits in the open back for the truck's prompts.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Haul = require(ReplicatedStorage.Shared.CareerHaul) -- (2026-12-16: the sell crate's way in)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Nature = require(script.Parent.Parent.Parent.Map.Nature)
local TruckLook = require(script.Parent.Parent.Parent.Map.TruckLook)
local YardLook = require(script.Parent.Parent.Parent.Map.YardLook)
local Parts = require(script.Parent.Neighborhood.Parts)

local Base = {}
-- (2026-12-15, Shared.CareerTruck's RIDES_HOME: Career/TruckLoad sets these two. The load lying
-- in the cargo box moves with the truck, and nobody's stood in the box where a thing lies.)
Base.truckMoved = nil :: ((from: CFrame, to: CFrame) -> ())?
Base.standClear = nil :: ((spots: { CFrame }, truckAt: CFrame) -> { CFrame })?

local M = Enum.Material
local TOP = 2.4 -- the lot's top: where the truck and everything on the lot stand
local GROUND = 2 -- the terrain's surface (terrain fill top 0, rendered ~2 above it)
local CENTER = Vector3.new(4775, 0, 775)
-- The fenced yard (world x/z), the asphalt inside it (verges round its edges), the corner.
local YARD = Shared.BaseYard
local LOT = { x0 = 4708, x1 = 4844, z0 = 724, z1 = 832 }
local CORNER = { x0 = 4600, x1 = 4952, z0 = 600, z1 = 952 }
local ROAD_X = 4775 -- the drive in: from the gate north to the corner's edge
local HOME = CFrame.lookAt(Vector3.new(4748, TOP, 775), Vector3.new(4747, TOP, 775)) -- (cab faces west)
local CRATE_AT = Vector3.new(4801, TOP, 766)
local CRATE_SIZE = Vector3.new(16, 4.5, 12) -- outside: x, wall height, z
local CRATE_T = 0.6 -- its floor's and its walls' thickness
-- THE SWITCH (2026-12-17, the owner: "in the base camp, the sell crate gate borders kinda clip
-- with the wood, like the yellow parts"). The way in's two yellow posts shared faces with what
-- they met: the wall's planks ended flush with a post's inner side, and the beam over them filled
-- the posts' own tops, so yellow and wood flickered through each other. `true`: the posts stand
-- proud of the planks on both sides, the planks end inside them, the beam lies on top of them
-- with a little overhang, and the sign hangs clear in front. The way in is as wide as it was.
-- `false`: the frame as it was built.
local GATE_FRAME_FITS = true
local HEAP_AT = Vector3.new(4778, TOP, 776) -- where a job's haul is unloaded (behind the ramp)

local WARM = Color3.fromRGB(255, 222, 176)
local CONCRETE = Color3.fromRGB(146, 144, 138)
local LINE = Color3.fromRGB(204, 200, 188) -- (lot paint)
local YELLOW = Color3.fromRGB(196, 160, 58)
local STEEL = Color3.fromRGB(96, 100, 104)

local root: Folder? = nil
local truck: Model? = nil
local door: BasePart? = nil
local doorOpen = false
local doorTween: Tween? = nil
local lamp: PointLight? = nil
local lampPart: BasePart? = nil
local crateSign: TextLabel? = nil
local leverParts: { { part: BasePart, rel: CFrame } } = {}
local leverPivot: CFrame = CFrame.new()
local leverBusy = false
local LEVER_UP, LEVER_DOWN = 20, 115 -- degrees about the pivot's Z
local jobPrompt: ProximityPrompt? = nil

-- Builders -----------------------------------------------------------------------------------------

local function part(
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
	p.Material = material or M.SmoothPlastic
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- An invisible, non-colliding part (a zone, a prompt holder): clicks and rays pass through it.
local function ghost(parent: Instance, name: string, size: Vector3, cf: CFrame): Part
	return part(parent, size, cf, Color3.new(), M.SmoothPlastic, {
		Name = name,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
end

local function model(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function prompt(parent: Instance, action: string, object: string, hold: number?, dist: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold or 0.3
	p.MaxActivationDistance = dist or 8
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p:SetAttribute("Night", "Career")
	p.Parent = parent
	return p
end

local function surface(p: BasePart, face: Enum.NormalId, pps: number?): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps or 40
	gui.LightInfluence = 1
	gui.MaxDistance = 90
	gui.Parent = p
	return gui
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.TextWrapped = true
	l.Font = Enum.Font.Oswald
	l.TextColor3 = Color3.fromRGB(232, 224, 210)
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

-- Scripts and remotes never come along with a Creator Store model.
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

-- A part by its extents (world x0..x1, y0..y1, z0..z1), unturned.
local function slab(
	parent: Instance,
	name: string,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = part(
		parent,
		Vector3.new(x1 - x0, y1 - y0, z1 - z0),
		CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		color,
		material,
		props
	)
	p.Name = name
	return p
end

-- Decoration only: no collisions, rays or shadows.
local DECO = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }

-- A Creator Store prop (ServerStorage.CreatorStore.<name>) standing on `cf` (its base on cf's
-- position), anchored, then set down on whatever's under it (Parts.settle). Nil if the library
-- doesn't have it.
local function store(name: string, parent: Instance, cf: CFrame, scale: number?): Model?
	local lib = ServerStorage:FindFirstChild("CreatorStore")
	local tpl = lib and lib:FindFirstChild(name)
	if not tpl or not tpl:IsA("Model") then
		return nil
	end
	local m = tpl:Clone()
	strip(m)
	local any = false
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			any = true
		end
	end
	if not any then
		m:Destroy()
		return nil
	end
	if scale and scale ~= 1 then
		m:ScaleTo(m:GetScale() * scale)
	end
	local box, size = m:GetBoundingBox()
	local pivot = m:GetPivot()
	local baseOff = pivot:ToObjectSpace(box * CFrame.new(0, -size.Y / 2, 0))
	m:PivotTo(cf * CFrame.new(-baseOff.Position))
	m.Parent = parent
	Parts.settle(m)
	return m
end

-- The truck -----------------------------------------------------------------------------------------

-- Door states, in the truck's own frame.
local DOOR_SHUT = { size = Vector3.new(8.6, 7.6, 0.15), cf = CFrame.new(0, 7.4, 11.2) }
local DOOR_OPEN = { size = Vector3.new(8.6, 0.9, 0.9), cf = CFrame.new(0, 11.45, 10.3) }

local function buildTruck(parent: Instance, at: CFrame): Model
	local m = model("CareerTruck", parent)
	local function tp(
		name: string,
		size: Vector3,
		lcf: CFrame,
		color: Color3,
		mat: Enum.Material?,
		props: { [string]: any }?
	)
		local p = part(m, size, at * lcf, color, mat, props)
		p.Name = name
		return p
	end
	local PAINT = Color3.fromRGB(178, 176, 168) -- (an old white, never pure: the night grade blows pure white out)
	local TRIM = Color3.fromRGB(120, 122, 124)
	local DARK = Color3.fromRGB(34, 34, 36)
	local TIRE = Color3.fromRGB(26, 26, 28)
	local PLY = Color3.fromRGB(150, 118, 82)
	local GLASS = { Transparency = 0.45, Reflectance = 0.08, CastShadow = false }
	-- (Map/TruckLook's CLEAN_FACES, 2026-12-18: no two faces in one plane. The first of each pair
	-- is the piece now, the second what it was.)
	local proud = TruckLook.proud

	-- Chassis, wheels
	tp("Chassis", Vector3.new(7.6, 1.4, 24), CFrame.new(0, 2.3, -1.5), DARK, M.Metal)
	for _, z in { -9.8, 5.5, 8.8 } do
		local xs = if z < 0 then { 4.1 } else { 3.5, 4.75 }
		for _, x in xs do
			for _, side in { -1, 1 } do
				tp("Wheel", Vector3.new(1.2, 3.4, 3.4), CFrame.new(side * x, 1.7, z), TIRE, M.Rubber, {
					Shape = Enum.PartType.Cylinder,
				})
			end
		end
		for _, side in { -1, 1 } do
			local outer = if z < 0 then 4.1 else 4.75
			tp("Hub", Vector3.new(0.12, 1.7, 1.7), CFrame.new(side * (outer + 0.62), 1.7, z), TRIM, M.Metal, {
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
			})
		end
	end
	for _, side in { -1, 1 } do
		tp(
			"MudFlap",
			Vector3.new(1.4, 1.4, 0.1),
			CFrame.new(side * 4.1, 1.5, 10.6),
			TIRE,
			M.Rubber,
			{ CanCollide = false }
		)
	end
	tp(
		"FuelTank",
		Vector3.new(3.4, 1.6, 1.6),
		CFrame.new(-3.9, 2.4, -4.2) * CFrame.Angles(0, math.pi / 2, 0),
		TRIM,
		M.Metal,
		{
			Shape = Enum.PartType.Cylinder,
		}
	)
	tp("RearBumper", Vector3.new(9, 0.6, 0.5), CFrame.new(0, 2.2, 11.05), DARK, M.Metal)

	-- Cab
	tp("Cab", Vector3.new(9, 5.6, 6.3), CFrame.new(0, 6.2, -9.5), PAINT, M.SmoothPlastic)
	tp("Fascia", Vector3.new(9, 2.4, 1.2), CFrame.new(0, 3.4, -13), PAINT, M.SmoothPlastic)
	tp("Grille", Vector3.new(6.4, 1.6, 0.15), CFrame.new(0, 3.6, -13.65), DARK, M.DiamondPlate, { CanCollide = false })
	tp("Bumper", Vector3.new(9.6, 0.9, 0.6), CFrame.new(0, 2.3, -13.8), DARK, M.Metal)
	for _, side in { -1, 1 } do
		tp(
			"Headlamp",
			Vector3.new(1.4, 0.8, proud(0.19, 0.15)), -- (0.04 proud of the grille it overlaps)
			CFrame.new(side * 3.5, 3.9, proud(-13.67, -13.65)),
			Color3.fromRGB(196, 190, 170),
			M.SmoothPlastic,
			{
				CanCollide = false,
			}
		)
		tp(
			"SideWindow",
			Vector3.new(0.2, 2.2, 3.2),
			CFrame.new(side * 4.52, 7.4, -10.2),
			Color3.fromRGB(40, 46, 52),
			M.Glass,
			GLASS
		)
		tp(
			"Handle",
			Vector3.new(0.1, 0.2, 0.6),
			CFrame.new(side * 4.55, 6, -8.6),
			DARK,
			M.Metal,
			{ CanCollide = false }
		)
		tp(
			"MirrorArm",
			Vector3.new(0.9, 0.15, 0.15),
			CFrame.new(side * 4.9, 7.6, -11.6),
			DARK,
			M.Metal,
			{ CanCollide = false }
		)
		tp(
			"Mirror",
			Vector3.new(0.25, 1.3, 0.7),
			CFrame.new(side * 5.4, 7.6, -11.6),
			DARK,
			M.Metal,
			{ CanCollide = false }
		)
	end
	tp(
		"Windshield",
		Vector3.new(8, 2.5, 0.2),
		CFrame.new(0, 7.5, -12.7) * CFrame.Angles(math.rad(10), 0, 0),
		Color3.fromRGB(40, 46, 52),
		M.Glass,
		GLASS
	)
	for i = -1, 1 do
		tp(
			"Marker",
			Vector3.new(0.4, 0.2, 0.3),
			CFrame.new(i * 1.1, 9.1, -12.4),
			Color3.fromRGB(190, 120, 50),
			M.SmoothPlastic,
			{
				CanCollide = false,
			}
		)
	end

	-- Cargo box: an aluminium shell, plywood lining, an open back
	tp("Floor", Vector3.new(9.6, 0.5, 16.5), CFrame.new(0, 3.35, 2.75), Color3.fromRGB(110, 84, 60), M.WoodPlanks)
	for _, side in { -1, 1 } do
		tp("Wall", Vector3.new(0.3, 8.4, 16.5), CFrame.new(side * 4.65, 7.8, 2.75), PAINT, M.SmoothPlastic)
		tp("Lining", Vector3.new(0.08, 7.6, 16), CFrame.new(side * 4.46, 7.6, 2.75), PLY, M.Wood)
		for _, y in { 5, 7.4, 9.8 } do
			tp(
				"RubRail",
				Vector3.new(0.12, 0.35, 16),
				CFrame.new(side * 4.38, y, 2.75),
				Color3.fromRGB(96, 72, 50),
				M.Wood,
				{
					CanCollide = false,
				}
			)
		end
		tp(
			"ETrack",
			Vector3.new(0.06, 0.25, 16),
			CFrame.new(side * 4.4, 8.6, 2.75),
			TRIM,
			M.Metal,
			{ CanCollide = false }
		)
		-- (0.04 proud of the box's side, whose plane its outer face was in)
		tp("Post", Vector3.new(0.5, 8.4, 0.5), CFrame.new(side * proud(4.59, 4.55), 7.8, 11), TRIM, M.Metal)
		tp(
			"Corner",
			Vector3.new(0.4, 8.4, 0.4),
			CFrame.new(side * 4.7, 7.8, -5.4),
			TRIM,
			M.Metal,
			{ CanCollide = false }
		)
		tp(
			"RoofTrim",
			Vector3.new(0.4, 0.4, proud(16.56, 16.5)), -- (its ends were in the roof's)
			CFrame.new(side * 4.7, 12.2, 2.75),
			TRIM,
			M.Metal,
			{ CanCollide = false }
		)
		tp(
			"Skirt",
			Vector3.new(0.4, 0.6, proud(16.56, 16.5)), -- (its ends were in the floor's)
			CFrame.new(side * 4.75, 3.3, 2.75),
			DARK,
			M.Metal,
			{ CanCollide = false }
		)
	end
	tp("Bulkhead", Vector3.new(9.6, 8.4, 0.3), CFrame.new(0, 7.8, -5.35), PAINT, M.SmoothPlastic)
	tp("BulkheadLining", Vector3.new(8.8, 7.6, 0.08), CFrame.new(0, 7.6, -5.16), PLY, M.Wood)
	tp("Roof", Vector3.new(9.6, 0.3, 16.5), CFrame.new(0, 12.15, 2.75), PAINT, M.SmoothPlastic)
	-- (its ends were in the box's sides: 0.04 proud of the posts now)
	tp("Header", Vector3.new(proud(9.76, 9.6), 0.9, 0.5), CFrame.new(0, 11.6, 11), TRIM, M.Metal)
	door = tp("Door", DOOR_SHUT.size, DOOR_SHUT.cf, Color3.fromRGB(165, 163, 155), M.Metal)

	-- Inside: the lamp, a bench, blankets, the job board
	local dome = tp("Lamp", Vector3.new(1.4, 0.3, 0.8), CFrame.new(0, 11.85, 3), WARM, M.Neon, {
		CanCollide = false,
		CastShadow = false,
		Transparency = 0.15,
	})
	local light = Instance.new("PointLight")
	light.Range = 18
	light.Brightness = 1.3
	light.Color = WARM
	light.Shadows = true
	light.Parent = dome
	lamp, lampPart = light, dome
	-- (2026-12-18, Map/YardLook, the lobby's trucks' too: the lamp's fitting, a slatted bench, folded
	-- blankets. Each answers nil when its kind is kept old: then what was here is laid.)
	YardLook.dome(m, at * CFrame.new(0, 12, 3), 1.4, 0.8, 7.5)
	if not YardLook.bench(m, at * CFrame.new(-3.6, 3.6, 4.5), 7, 1.825) then
		tp("Bench", Vector3.new(1.3, 0.25, 7), CFrame.new(-3.6, 5.3, 4.5), Color3.fromRGB(104, 80, 56), M.WoodPlanks)
		for _, z in { 1.4, 7.6 } do
			tp("BenchLeg", Vector3.new(1.1, 1.45, 0.3), CFrame.new(-3.6, 4.45, z), Color3.fromRGB(80, 62, 44), M.Wood)
		end
	end
	-- (blankets folded on the bench's back end: the front wall is the workbench's, Base.build)
	local wool, wool2 = Color3.fromRGB(62, 70, 84), Color3.fromRGB(74, 66, 60)
	if not YardLook.blankets(m, at * CFrame.new(-3.6, 5.43, 6.6), wool, wool2) then
		tp("Blankets", Vector3.new(1.15, 0.5, 1.7), CFrame.new(-3.6, 5.68, 6.6), wool, M.Fabric)
		tp(
			"Blankets",
			Vector3.new(1.05, 0.32, 1.5),
			CFrame.new(-3.62, 6.09, 6.55) * CFrame.Angles(0, math.rad(6), 0),
			wool2,
			M.Fabric
		)
	end
	-- The job board on the left wall, forward of the bench (facing across the box).
	local onWall = CFrame.Angles(0, math.rad(90), 0)
	tp(
		"BoardFrame",
		Vector3.new(4.8, 3.4, proud(0.18, 0.1)), -- (its face was in the rub rail's behind it)
		CFrame.new(proud(-4.36, -4.37), 7.9, -0.6) * onWall,
		Color3.fromRGB(70, 52, 36),
		M.Wood,
		{ CanCollide = false }
	)
	local board = tp(
		"JobBoard",
		Vector3.new(4.4, 3.0, 0.15),
		CFrame.new(-4.25, 7.9, -0.6) * onWall,
		Color3.fromRGB(150, 112, 70),
		M.Fabric,
		{
			CanCollide = false,
		}
	)
	local gui = surface(board, Enum.NormalId.Back, 60)
	text(gui, {
		Size = UDim2.fromScale(1, 0.2),
		Position = UDim2.fromScale(0, 0.04),
		Text = "JOBS",
		TextColor3 = Color3.fromRGB(40, 30, 24),
	})
	local paper = Instance.new("Frame")
	paper.Size = UDim2.fromScale(0.62, 0.62)
	paper.Position = UDim2.fromScale(0.19, 0.28)
	paper.Rotation = -2
	paper.BackgroundColor3 = Color3.fromRGB(206, 194, 160)
	paper.BorderSizePixel = 0
	paper.Parent = gui
	text(paper, {
		Size = UDim2.fromScale(0.9, 0.3),
		Position = UDim2.fromScale(0.05, 0.08),
		Text = "RURAL TOWN",
		Font = Enum.Font.SpecialElite,
		TextColor3 = Color3.fromRGB(40, 30, 24),
	})
	-- A hand-drawn road: a loop and a spur, in pencil.
	for _, seg in
		{
			{ 0.15, 0.55, 0.7, 0.04 },
			{ 0.15, 0.55, 0.04, 0.3 },
			{ 0.15, 0.82, 0.7, 0.04 },
			{ 0.81, 0.55, 0.04, 0.31 },
			{ 0.47, 0.4, 0.04, 0.16 },
		}
	do
		local line = Instance.new("Frame")
		line.Position = UDim2.fromScale(seg[1], seg[2])
		line.Size = UDim2.fromScale(seg[3], seg[4])
		line.BackgroundColor3 = Color3.fromRGB(70, 66, 70)
		line.BackgroundTransparency = 0.2
		line.BorderSizePixel = 0
		line.Parent = paper
	end
	jobPrompt = prompt(board, "Pick a job", "The job board", 0.25, 9)

	-- Ramp down from the back (8 run, 3.6 rise)
	local run, rise = 8, 3.6
	local len = math.sqrt(run * run + rise * rise)
	local tilt = math.atan2(rise, run) -- (its -Z end, at the truck, is the high one)
	local rampCF = CFrame.new(0, rise / 2 - 0.22, 11 + run / 2) * CFrame.Angles(tilt, 0, 0)
	tp("Ramp", Vector3.new(5, 0.4, len), rampCF, TRIM, M.DiamondPlate)
	for _, side in { -1, 1 } do
		tp(
			"RampRail",
			Vector3.new(0.2, 0.5, len),
			rampCF * CFrame.new(side * 2.6, 0.35, 0),
			DARK,
			M.Metal,
			{ CanCollide = false }
		)
	end

	-- Its outside detail (Map/TruckLook, the lobby's trucks' too; TruckLook.ON = false: none).
	TruckLook.detail(tp)

	-- For part C (loot): the cargo box's inside and the back's prompt holder.
	local zone = ghost(m, "LoadZone", Vector3.new(8.6, 7.4, 15.6), at * CFrame.new(0, 7.4, 2.9))
	zone.CanTouch = true
	ghost(m, "BackPrompt", Vector3.new(4, 3, 0.5), at * CFrame.new(0, 5.2, 11.3))

	-- (With a PrimaryPart the model's pivot is that part's, the floor's middle: its PivotOffset keeps
	-- it on the ground under the truck, as Base's frames all assume. Without it every PivotTo sank the
	-- truck 3.35 into the ground.)
	local floor = m:FindFirstChild("Floor") :: BasePart
	floor.PivotOffset = floor.CFrame:ToObjectSpace(at)
	m.PrimaryPart = floor
	m.WorldPivot = at
	CollectionService:AddTag(m, "CareerTruck")
	return m
end

-- The yard ------------------------------------------------------------------------------------------

local function fence(parent: Instance)
	local f = model("Fence", parent)
	local POST = Color3.fromRGB(104, 106, 108)
	local MESH = Color3.fromRGB(120, 124, 126)
	local H = 9
	local function run(a: Vector3, b: Vector3, gateAt: number?)
		local d = b - a
		local n = math.max(1, math.floor(d.Magnitude / 10 + 0.5))
		local dir = d.Unit
		local look = CFrame.lookAt(Vector3.zero, dir)
		for i = 0, n do
			local p = a + d * (i / n)
			part(
				f,
				Vector3.new(0.45, H + 2, 0.45),
				CFrame.new(p.X, GROUND + H / 2 - 1, p.Z),
				POST,
				M.Metal,
				{ Name = "Post" }
			)
		end
		for i = 0, n - 1 do
			local mid = a + d * ((i + 0.5) / n)
			local seg = d.Magnitude / n
			local isGate = gateAt ~= nil and i == gateAt
			local cf = CFrame.new(mid.X, GROUND + H / 2 + 0.2, mid.Z) * look.Rotation * CFrame.Angles(0, math.pi / 2, 0)
			part(f, Vector3.new(seg - 0.1, H - 0.6, 0.08), cf, if isGate then POST else MESH, M.Metal, {
				Name = if isGate then "Gate" else "Mesh",
				Transparency = if isGate then 0.35 else 0.6,
				CastShadow = false,
			})
			if isGate then
				-- Chained shut.
				part(f, Vector3.new(0.5, 0.7, 0.35), cf * CFrame.new(0, -0.8, 0), Color3.fromRGB(70, 66, 60), M.Metal, {
					Name = "Padlock",
					CanCollide = false,
				})
				part(
					f,
					Vector3.new(0.25, 1.8, 0.25),
					cf * CFrame.new(0, -0.2, 0),
					Color3.fromRGB(80, 82, 84),
					M.Metal,
					{
						Name = "Chain",
						CanCollide = false,
					}
				)
			end
			part(f, Vector3.new(seg, 0.25, 0.25), CFrame.new(mid.X, GROUND + H, mid.Z) * cf.Rotation, POST, M.Metal, {
				Name = "Rail",
				CanCollide = false,
			})
		end
	end
	local y = YARD
	run(Vector3.new(y.x0, 0, y.z0), Vector3.new(y.x1, 0, y.z0), 7) -- north (the gate)
	run(Vector3.new(y.x1, 0, y.z0), Vector3.new(y.x1, 0, y.z1))
	run(Vector3.new(y.x1, 0, y.z1), Vector3.new(y.x0, 0, y.z1))
	run(Vector3.new(y.x0, 0, y.z1), Vector3.new(y.x0, 0, y.z0))
	-- The gate's own posts (its run's eighth bay, x 4770..4780), heavier, and a plate on its road side.
	for _, x in { y.x0 + 70, y.x0 + 80 } do
		part(
			f,
			Vector3.new(0.9, H + 4, 0.9),
			CFrame.new(x, GROUND + H / 2, y.z0),
			STEEL,
			M.Metal,
			{ Name = "GatePost" }
		)
		part(
			f,
			Vector3.new(1.2, 0.3, 1.2),
			CFrame.new(x, GROUND + H + 2.15, y.z0),
			STEEL,
			M.Metal,
			{ Name = "PostCap" }
		)
	end
	local plate = part(
		f,
		Vector3.new(4.6, 1.5, 0.08),
		CFrame.new(y.x0 + 75, GROUND + 5.4, y.z0 - 0.1),
		Color3.fromRGB(176, 170, 156),
		M.SmoothPlastic,
		{ Name = "GatePlate", CanCollide = false }
	)
	text(surface(plate, Enum.NormalId.Front, 40), {
		Size = UDim2.fromScale(0.9, 0.7),
		Position = UDim2.fromScale(0.05, 0.15),
		Text = "PRIVATE YARD · NO ENTRY",
		TextColor3 = Color3.fromRGB(44, 42, 40),
	})
	-- Invisible walls well above the mesh: nobody climbs out (the truck is the only way).
	local w, d = y.x1 - y.x0, y.z1 - y.z0
	local cx, cz = (y.x0 + y.x1) / 2, (y.z0 + y.z1) / 2
	for _, wall in
		{
			{ Vector3.new(w + 2, 60, 1), Vector3.new(cx, 30, y.z0) },
			{ Vector3.new(w + 2, 60, 1), Vector3.new(cx, 30, y.z1) },
			{ Vector3.new(1, 60, d + 2), Vector3.new(y.x0, 30, cz) },
			{ Vector3.new(1, 60, d + 2), Vector3.new(y.x1, 30, cz) },
		}
	do
		local p = ghost(f, "Barrier", wall[1], CFrame.new(wall[2]))
		p.CanCollide = true
	end
end

-- The lot: asphalt over the yard (a verge left inside the fence), kerbed; parking bays nose-in along
-- the north fence either side of the drive in, wheel stops, the dock doors' loading box, oil.
local function lot(parent: Instance)
	local m = model("Lot", parent)
	slab(m, "Pad", LOT.x0, LOT.x1, TOP - 2, TOP, LOT.z0, LOT.z1, Color3.fromRGB(62, 62, 64), M.Asphalt)
	-- Kerbs (the drive in left open).
	for _, k in
		{
			{ LOT.x0 - 0.6, ROAD_X - 8, LOT.z0 - 0.6, LOT.z0 },
			{ ROAD_X + 8, LOT.x1 + 0.6, LOT.z0 - 0.6, LOT.z0 },
			{ LOT.x0 - 0.6, LOT.x0, LOT.z0, LOT.z1 },
			{ LOT.x1, LOT.x1 + 0.6, LOT.z0, LOT.z1 },
			{ LOT.x0 - 0.6, LOT.x1 + 0.6, LOT.z1, LOT.z1 + 0.6 },
		}
	do
		slab(m, "Kerb", k[1], k[2], GROUND - 0.6, TOP + 0.25, k[3], k[4], CONCRETE, M.Concrete)
	end
	local function paint(name: string, x0: number, x1: number, z0: number, z1: number, color: Color3?)
		slab(m, name, x0, x1, TOP, TOP + 0.04, z0, z1, color or LINE, M.SmoothPlastic, DECO)
	end
	-- Bays: 12 wide, 24 deep (z 726..750), the stops at the fence end.
	for _, x in { 4710, 4722, 4734, 4746, 4758, 4790, 4802, 4814, 4826 } do
		paint("BayLine", x - 0.2, x + 0.2, 726, 750)
	end
	for _, x in { 4716, 4728, 4740, 4752, 4796, 4808, 4820 } do
		slab(m, "WheelStop", x - 3, x + 3, TOP, TOP + 0.45, 727.3, 728, CONCRETE, M.Concrete)
	end
	-- The loading box before the dock doors (its south side's the building).
	paint("DockBox", 4779, 4815, 795, 795.4, YELLOW)
	paint("DockBox", 4779, 4779.4, 795.4, 812, YELLOW)
	paint("DockBox", 4814.6, 4815, 795.4, 812, YELLOW)
	-- Oil where cars stand (and where the truck does).
	for _, s in { { 4741, 775, 4.4 }, { 4740, 742, 3.2 }, { 4716, 744, 2.6 }, { 4808, 741, 3 }, { 4797, 804, 2.4 } } do
		local p = part(
			m,
			Vector3.new(0.03, s[3], s[3]),
			CFrame.new(s[1], TOP + 0.02, s[2]) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(30, 30, 31),
			M.SmoothPlastic,
			DECO
		)
		p.Name = "Oil"
		p.Shape = Enum.PartType.Cylinder
		p.Transparency = 0.35
	end
end

-- A lot light: a steel pole on a concrete footing, an arm and a flat head (off by day).
local function lotLight(parent: Instance, x: number, z: number, armYaw: number)
	local m = model("LotLight", parent)
	local H = 24
	local foot = part(
		m,
		Vector3.new(2, 1.6, 1.6),
		CFrame.new(x, TOP + 0.3, z) * CFrame.Angles(0, 0, math.pi / 2),
		CONCRETE,
		M.Concrete,
		{ Name = "Footing", Shape = Enum.PartType.Cylinder }
	)
	part(m, Vector3.new(0.5, H, 0.5), CFrame.new(x, foot.Position.Y + 1 + H / 2, z), STEEL, M.Metal, { Name = "Pole" })
	local arm = CFrame.new(x, foot.Position.Y + 1 + H - 0.4, z) * CFrame.Angles(0, armYaw, 0)
	part(m, Vector3.new(0.3, 0.3, 4), arm * CFrame.new(0, 0, -2), STEEL, M.Metal, { Name = "Arm", CanCollide = false })
	part(m, Vector3.new(1.4, 0.45, 2.4), arm * CFrame.new(0, -0.2, -4.6), Color3.fromRGB(70, 72, 74), M.Metal, {
		Name = "Head",
		CanCollide = false,
	})
end

-- A shipping container along the west kerb, rust red, its doors to the north.
local function container(parent: Instance)
	local m = model("Container", parent)
	local X0, X1, Z0, Z1, H = 4710.5, 4719, 784, 824, 9.5
	local RUST = Color3.fromRGB(122, 60, 44)
	local EDGE = Color3.fromRGB(98, 48, 36)
	local cx = (X0 + X1) / 2
	slab(m, "Body", X0 + 0.2, X1 - 0.2, TOP + 0.5, TOP + H - 0.5, Z0 + 0.2, Z1 - 0.2, RUST, M.CorrodedMetal)
	for _, x in { X0, X1 - 0.6 } do
		for _, z in { Z0, Z1 - 0.6 } do
			slab(m, "Post", x, x + 0.6, TOP, TOP + H, z, z + 0.6, EDGE, M.Metal)
		end
		slab(m, "Rail", x, x + 0.6, TOP, TOP + 0.6, Z0 + 0.6, Z1 - 0.6, EDGE, M.Metal)
		slab(m, "Rail", x, x + 0.6, TOP + H - 0.6, TOP + H, Z0 + 0.6, Z1 - 0.6, EDGE, M.Metal)
	end
	-- Corrugation down its sides.
	local cz = (Z0 + Z1) / 2
	local wide, bars = {}, {}
	for i = 1, 6 do
		local z = Z0 + i * (Z1 - Z0) / 7
		table.insert(wide, z - cz)
		for _, x in { X0 + 0.05, X1 - 0.25 } do
			slab(m, "Rib", x, x + 0.2, TOP + 0.6, TOP + H - 0.6, z - 0.9, z + 0.9, RUST, M.CorrodedMetal, DECO)
		end
	end
	-- The doors: two leaves, their locking bars.
	for _, side in { -1, 1 } do
		local a, b = if side < 0 then X0 + 0.6 else cx + 0.05, if side < 0 then cx - 0.05 else X1 - 0.6
		slab(m, "Door", a, b, TOP + 0.6, TOP + H - 0.6, Z0 + 0.1, Z0 + 0.35, RUST, M.CorrodedMetal)
		for _, f in { 0.3, 0.7 } do
			local x = a + (b - a) * f
			table.insert(bars, x - cx)
			part(
				m,
				Vector3.new(H - 1.6, 0.18, 0.18),
				CFrame.new(x, TOP + H / 2, Z0 + 0.01) * CFrame.Angles(0, 0, math.pi / 2),
				STEEL,
				M.Metal,
				{ Name = "Bar", Shape = Enum.PartType.Cylinder, CanCollide = false }
			)
		end
	end
	-- (2026-12-18, Map/YardLook: corner castings, finer corrugation, the doors' gear)
	YardLook.containerFittings(m, CFrame.new(cx, TOP, cz), X1 - X0, Z1 - Z0, H, RUST, EDGE, wide, 1.8, bars)
end

local function crate(parent: Instance): (Model, CFrame, Vector3)
	local m = model("SellCrate", parent)
	local WOOD = Color3.fromRGB(128, 98, 64)
	local DARKWOOD = Color3.fromRGB(92, 70, 46)
	local sx, sy, sz = CRATE_SIZE.X, CRATE_SIZE.Y, CRATE_SIZE.Z
	local base = CFrame.new(CRATE_AT)
	local T = CRATE_T
	-- (2026-12-16, Shared.CareerHaul's BASE_BAG, where the owner's words are: a way in through the
	-- west wall, `gate` across and `gateAt` south of its middle. A step in empties your bag into
	-- the crate: Career/Storage. Off: the closed box it was.)
	local gate = if Haul.BASE_BAG then Haul.Crate.Gate else 0
	local gateAt = if Haul.BASE_BAG then Haul.Crate.GateAt else 0
	part(m, Vector3.new(sx, T, sz), base * CFrame.new(0, T / 2, 0), DARKWOOD, M.WoodPlanks, { Name = "Floor" })
	-- Walls: three planks each, with a gap between them.
	local function wall(size: Vector3, offset: Vector3, name: string)
		local plank = (sy - T) / 3
		for i = 0, 2 do
			part(
				m,
				Vector3.new(size.X, plank - 0.15, size.Z),
				base * CFrame.new(offset.X, T + plank * (i + 0.5), offset.Z),
				WOOD:Lerp(DARKWOOD, (i % 2) * 0.35),
				M.WoodPlanks,
				{ Name = name }
			)
		end
	end
	wall(Vector3.new(sx, 0, T), Vector3.new(0, 0, -(sz - T) / 2), "WallN")
	wall(Vector3.new(sx, 0, T), Vector3.new(0, 0, (sz - T) / 2), "WallS")
	if gate > 0 then
		-- (the west wall in two, north and south of the way in)
		local inner = (sz - 2 * T) / 2
		local north, south = inner + (gateAt - gate / 2), inner - (gateAt + gate / 2)
		if GATE_FRAME_FITS then
			-- (each ends inside its post, not flush with the post's inner side)
			north -= 0.2
			south -= 0.2
		end
		wall(Vector3.new(T, 0, north), Vector3.new(-(sx - T) / 2, 0, -inner + north / 2), "WallW")
		wall(Vector3.new(T, 0, south), Vector3.new(-(sx - T) / 2, 0, inner - south / 2), "WallW")
	else
		wall(Vector3.new(T, 0, sz - 2 * T), Vector3.new(-(sx - T) / 2, 0, 0), "WallW")
	end
	wall(Vector3.new(T, 0, sz - 2 * T), Vector3.new((sx - T) / 2, 0, 0), "WallE")
	for _, cx in { -1, 1 } do
		for _, cz in { -1, 1 } do
			part(
				m,
				Vector3.new(0.9, sy + 0.3, 0.9),
				base * CFrame.new(cx * (sx / 2 - 0.3), (sy + 0.3) / 2, cz * (sz / 2 - 0.3)),
				DARKWOOD,
				M.Wood,
				{ Name = "CornerPost" }
			)
		end
	end
	-- The sign on its west side (the side you carry things up to): what's in it.
	local plate = part(
		m,
		Vector3.new(0.1, if gate > 0 then 2 else 1.6, 5.4),
		-- (with the way in: hung over it, under the gate's beam, clear of a head)
		if gate > 0
			-- (GATE_FRAME_FITS: a tenth of a stud clear of the posts' faces, and under the beam's lip)
			then base * CFrame.new(
				-sx / 2 - (if GATE_FRAME_FITS then 0.3 else 0.12),
				if GATE_FRAME_FITS then 7.3 else 7.4,
				gateAt
			)
			else base * CFrame.new(-sx / 2 - 0.08, sy * 0.55, 0),
		Color3.fromRGB(40, 36, 32),
		M.SmoothPlastic,
		{ Name = "Sign", CanCollide = false }
	)
	local gui = surface(plate, Enum.NormalId.Left, 50)
	text(gui, {
		Size = UDim2.fromScale(1, if gate > 0 then 0.4 else 0.48),
		Position = UDim2.fromScale(0, if gate > 0 then 0.02 else 0.04),
		Text = "SELL CRATE",
	})
	crateSign = text(gui, {
		Size = UDim2.fromScale(1, if gate > 0 then 0.3 else 0.4),
		Position = UDim2.fromScale(0, if gate > 0 then 0.42 else 0.54),
		Text = "empty",
		TextColor3 = Color3.fromRGB(196, 186, 160),
		Font = Enum.Font.SpecialElite,
	})
	if gate > 0 then
		text(gui, {
			Size = UDim2.fromScale(0.96, 0.22),
			Position = UDim2.fromScale(0.02, 0.75),
			Text = "WALK IN · YOUR BAG DROPS IN",
			TextColor3 = Color3.fromRGB(226, 186, 72),
		})
		-- The way in: two posts and a beam over it (the sign hangs from that), a plank ramp up
		-- onto the crate's floor, a yellow sill.
		local wx = -(sx - T) / 2
		-- (GATE_FRAME_FITS: a post is wider than the wall is thick, and stops where the beam starts.)
		local postX = if GATE_FRAME_FITS then 0.9 else 0.7
		local postTop = if GATE_FRAME_FITS then 8.4 else 9
		for _, side in { -1, 1 } do
			part(
				m,
				Vector3.new(postX, postTop, 0.7),
				base * CFrame.new(wx, postTop / 2, gateAt + side * (gate / 2 + 0.35)),
				YELLOW,
				M.Wood,
				{ Name = "GatePost" }
			)
		end
		part(
			m,
			if GATE_FRAME_FITS then Vector3.new(postX + 0.2, 0.6, gate + 1.7) else Vector3.new(0.7, 0.6, gate + 1.4),
			base * CFrame.new(wx, 8.7, gateAt),
			DARKWOOD,
			M.Wood,
			{ Name = "GateBeam" }
		)
		local run = 2.4
		local tilt = math.atan2(T, run)
		part(
			m,
			Vector3.new(math.sqrt(run * run + T * T), 0.2, gate - 0.1),
			base * CFrame.new(-sx / 2 - run / 2, T / 2, gateAt) * CFrame.Angles(0, 0, tilt) * CFrame.new(0, -0.1, 0),
			WOOD,
			M.WoodPlanks,
			{ Name = "GateRamp" }
		)
		part(
			m,
			Vector3.new(0.5, 0.06, gate - 0.1),
			base * CFrame.new(-sx / 2 + 0.3, T + 0.03, gateAt),
			YELLOW,
			M.SmoothPlastic,
			{ Name = "GateSill", CanCollide = false, CanQuery = false, CastShadow = false }
		)
	end
	-- (2026-12-18, Map/YardLook: battens, caps and iron on the three walls that aren't the way
	-- in's. A piece of its own beside the crate, which is as it was.)
	YardLook.crateTrim(parent, base, sx, sy, sz, T, 0.9, 0.3)
	-- What counts as in it: the inside, and a little over the walls (a heap).
	local volCF = base * CFrame.new(0, T + 3.2, 0)
	local volSize = Vector3.new(sx - 2 * T - 0.2, 6.4, sz - 2 * T - 0.2)
	return m, volCF, volSize
end

local function lever(parent: Instance): ProximityPrompt
	local m = model("Lever", parent)
	local at = CRATE_AT + Vector3.new(-CRATE_SIZE.X / 2 - 2.2, 0, -CRATE_SIZE.Z / 2 + 1.2)
	local GREY = Color3.fromRGB(86, 88, 90)
	part(
		m,
		Vector3.new(1.4, 0.5, 1.4),
		CFrame.new(at + Vector3.new(0, 0.25, 0)),
		Color3.fromRGB(80, 80, 80),
		M.Concrete,
		{
			Name = "Footing",
		}
	)
	local box =
		part(m, Vector3.new(1, 2.6, 0.8), CFrame.new(at + Vector3.new(0, 1.8, 0)), GREY, M.Metal, { Name = "Box" })
	part(
		m,
		Vector3.new(0.3, 0.3, 2.6),
		CFrame.new(at + Vector3.new(0, 1.2, 1.8)),
		Color3.fromRGB(40, 40, 42),
		M.Rubber,
		{
			Name = "Conduit",
			CanCollide = false,
		}
	)
	-- The handle pivots on the box's west face (toward you): up = ready, swung down = pulled.
	leverPivot = CFrame.new(at + Vector3.new(-0.55, 2.4, 0))
	local arm =
		part(m, Vector3.new(0.25, 2.2, 0.25), leverPivot * CFrame.new(0, 1.1, 0), Color3.fromRGB(60, 60, 62), M.Metal, {
			Name = "Arm",
			CanCollide = false,
		})
	local knob = part(
		m,
		Vector3.new(0.6, 0.6, 0.6),
		leverPivot * CFrame.new(0, 2.25, 0),
		Color3.fromRGB(150, 40, 34),
		M.SmoothPlastic,
		{
			Name = "Knob",
			Shape = Enum.PartType.Ball,
			CanCollide = false,
		}
	)
	leverParts = {
		{ part = arm, rel = CFrame.new(0, 1.1, 0) },
		{ part = knob, rel = CFrame.new(0, 2.25, 0) },
	}
	-- (Leaning out a little at rest; +angles swing it down on your side, away from the box.)
	for _, lp in leverParts do
		lp.part.CFrame = leverPivot * CFrame.Angles(0, 0, math.rad(LEVER_UP)) * lp.rel
	end
	-- (2026-12-18, Map/YardLook: what the box is fitted with, and the conduit taken to the ground)
	YardLook.leverFittings(m, CFrame.new(at))
	return prompt(box, "Pull the lever", "Sell what's in the crate", 0.5, 8)
end

-- The shop computer --------------------------------------------------------------------------------
-- On the truck's workbench (below): a monitor showing the parts supplier's site, a keyboard, a
-- mouse, a clamp lamp. Its prompt ("Use computer") opens the store (client Career/Session eases the
-- camera onto "ShopScreen").

local SITE = "LATE SHIFT SUPPLY"
local SITE_URL = "lateshift-supply.example"
local screenPart: BasePart? = nil

-- ServerStorage.CreatorStore.Career.<name>, scaled to `width` across and standing on `cf`.
local function careerModel(name: string, parent: Instance, cf: CFrame, width: number): Model?
	local lib = ServerStorage:FindFirstChild("CreatorStore")
	local career = lib and lib:FindFirstChild("Career")
	local tpl = career and career:FindFirstChild(name)
	if not tpl or not tpl:IsA("Model") then
		return nil
	end
	local m = tpl:Clone()
	strip(m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	local _, size = m:GetBoundingBox()
	if size.X > 0.1 then
		m:ScaleTo(m:GetScale() * width / math.max(size.X, size.Z))
	end
	local box, s2 = m:GetBoundingBox()
	local baseOff = m:GetPivot():ToObjectSpace(box * CFrame.new(0, -s2.Y / 2, 0))
	m:PivotTo(cf * CFrame.new(-baseOff.Position))
	m.Parent = parent
	return m
end

-- The store's computer on a work surface: `on` is the surface's middle, its -Z toward whoever sits
-- at it (the monitor stands behind, its screen facing them; keyboard, mouse, a clamp lamp).
local function computerOn(m: Model, on: CFrame): ProximityPrompt
	local dark = Color3.fromRGB(24, 24, 26)
	-- The monitor, facing the yard.
	part(
		m,
		Vector3.new(0.9, 0.05, 0.6),
		on * CFrame.new(0, 0.025, 0.85),
		dark,
		M.SmoothPlastic,
		{ Name = "MonitorFoot" }
	)
	part(
		m,
		Vector3.new(0.18, 0.55, 0.12),
		on * CFrame.new(0, 0.3, 0.95),
		dark,
		M.SmoothPlastic,
		{ Name = "MonitorNeck" }
	)
	part(m, Vector3.new(2.9, 1.75, 0.14), on * CFrame.new(0, 1.35, 0.88), dark, M.SmoothPlastic, { Name = "Monitor" })
	local screen =
		part(m, Vector3.new(2.7, 1.55, 0.04), on * CFrame.new(0, 1.35, 0.8), Color3.fromRGB(14, 15, 18), M.Glass, {
			Name = "ShopScreen",
			CanCollide = false,
			CastShadow = false,
		})
	screenPart = screen
	local gui = surface(screen, Enum.NormalId.Front, 120)
	gui.LightInfluence = 0
	gui.MaxDistance = 60
	gui.Brightness = 1.2
	local page = Instance.new("Frame")
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundColor3 = Color3.fromRGB(18, 18, 21)
	page.BorderSizePixel = 0
	page.Parent = gui
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(1, 0.13)
	bar.BackgroundColor3 = Color3.fromRGB(34, 34, 38)
	bar.BorderSizePixel = 0
	bar.Parent = page
	text(bar, {
		Size = UDim2.fromScale(0.9, 0.7),
		Position = UDim2.fromScale(0.05, 0.15),
		Text = SITE_URL,
		Font = Enum.Font.Gotham,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(150, 146, 140),
	})
	text(page, {
		Size = UDim2.fromScale(0.86, 0.2),
		Position = UDim2.fromScale(0.07, 0.34),
		Text = SITE,
	})
	text(page, {
		Size = UDim2.fromScale(0.8, 0.1),
		Position = UDim2.fromScale(0.1, 0.56),
		Text = "Tools and kit for night work",
		Font = Enum.Font.SpecialElite,
		TextColor3 = Color3.fromRGB(170, 160, 146),
	})
	local glow = Instance.new("SurfaceLight")
	glow.Face = Enum.NormalId.Front
	glow.Range = 7
	glow.Brightness = 0.35
	glow.Angle = 80
	glow.Color = Color3.fromRGB(200, 210, 225)
	glow.Shadows = false
	glow.Parent = screen
	-- Keyboard and mouse.
	part(
		m,
		Vector3.new(1.9, 0.07, 0.62),
		on * CFrame.new(0, 0.035, -0.3),
		Color3.fromRGB(36, 36, 40),
		M.SmoothPlastic,
		{
			Name = "Keyboard",
		}
	)
	-- (Map/TruckLook's CLEAN_FACES: 0.05 thick, not 0.02, which flickered against the bench's top.)
	local pad = TruckLook.proud(0.05, 0.02)
	part(m, Vector3.new(0.95, pad, 0.8), on * CFrame.new(1.6, pad / 2, -0.3), Color3.fromRGB(28, 30, 34), M.Fabric, {
		Name = "MousePad",
	})
	part(
		m,
		Vector3.new(0.22, 0.07, 0.36),
		on * CFrame.new(1.6, 0.055, -0.3),
		Color3.fromRGB(40, 40, 44),
		M.SmoothPlastic,
		{
			Name = "Mouse",
		}
	)
	-- A lamp on the desk's far end, aimed down at the keys. (2026-12-18, Map/YardLook's "desklamp":
	-- a task lamp on a round base, with the same light. Kept old, the foot, the stick and the block.)
	if not YardLook.deskLamp(m, on, WARM) then
		part(m, Vector3.new(0.4, 0.1, 0.4), on * CFrame.new(-2.5, 0.05, 0.7), dark, M.Metal, { Name = "LampFoot" })
		part(m, Vector3.new(0.08, 1.4, 0.08), on * CFrame.new(-2.5, 0.75, 0.7), dark, M.Metal, { Name = "LampArm" })
		local shade = part(
			m,
			Vector3.new(0.5, 0.3, 0.5),
			on * CFrame.new(-2.2, 1.45, 0.4) * CFrame.Angles(math.rad(-30), 0, 0),
			dark,
			M.Metal,
			{ Name = "LampShade", CastShadow = false }
		)
		local lampLight = Instance.new("SpotLight")
		lampLight.Face = Enum.NormalId.Bottom
		lampLight.Range = 9
		lampLight.Brightness = 1
		lampLight.Angle = 75
		lampLight.Color = WARM
		lampLight.Shadows = false
		lampLight.Parent = shade
	end
	-- The prompt, over the keyboard (a press: you sit down at it).
	local hold = ghost(m, "ComputerPrompt", Vector3.new(2, 1, 1), on * CFrame.new(0, 0.6, -0.4))
	return prompt(hold, "Use computer", SITE_URL, 0, 6)
end

-- The workbench across the cargo box's front wall (the truck's frame `at`), the store's computer on
-- it left of the middle and a shop stool before it (Base.stool: the seat Session sits you on).
local FLOOR = 3.6 -- the cargo box's floor top, in the truck's frame
local BULKHEAD = -5.12 -- the front wall's lining face
local BENCH_W = 8.4
local PC_X = -1.5 -- (the bench's right end has its shelf, the middle its vise)
local stoolSeat: Seat? = nil
local benchFront = BULKHEAD + 2.6

local function workbench(t: Model, at: CFrame): ProximityPrompt
	local wood = Color3.fromRGB(104, 80, 56)
	local depth = 2.6
	local bench =
		careerModel("Workbench", t, at * CFrame.new(0, FLOOR, BULKHEAD + 1.3) * CFrame.Angles(0, math.pi, 0), BENCH_W)
	if bench then
		-- (its back to the wall: shift it by what the bounding box says)
		local box, size = bench:GetBoundingBox()
		local c = at:PointToObjectSpace(box.Position)
		depth = size.Z
		local shift = BULKHEAD + 0.03 - (c.Z - size.Z / 2)
		bench:PivotTo(bench:GetPivot() + at:VectorToWorldSpace(Vector3.new(0, 0, shift)))
		bench.Name = "Workbench"
	else
		depth = 2.4
		-- (2026-12-18, Map/YardLook: a workbench built round the same top and legs, tools on a
		-- pegboard over it. Its frame faces the box's back, so the computer's x is turned.)
		local deskAt = at * CFrame.new(0, FLOOR, BULKHEAD + depth / 2) * CFrame.Angles(0, math.pi, 0)
		if YardLook.desk(t, deskAt, BENCH_W, depth, -PC_X) then
			YardLook.pegboard(t, deskAt, BENCH_W, depth / 2, -PC_X)
		else
			part(
				t,
				Vector3.new(BENCH_W, 0.25, depth),
				at * CFrame.new(0, FLOOR + 2.55, BULKHEAD + depth / 2),
				wood,
				M.WoodPlanks,
				{
					Name = "BenchTop",
				}
			)
			for _, x in { -BENCH_W / 2 + 0.3, BENCH_W / 2 - 0.3 } do
				for _, z in { BULKHEAD + 0.3, BULKHEAD + depth - 0.3 } do
					part(
						t,
						Vector3.new(0.3, 2.45, 0.3),
						at * CFrame.new(x, FLOOR + 1.225, z),
						Color3.fromRGB(80, 62, 44),
						M.Wood,
						{
							Name = "BenchLeg",
						}
					)
				end
			end
		end
	end
	benchFront = BULKHEAD + depth
	-- Its top (a ray down near the front edge) and the pegboard behind it (a ray back over the top).
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { t }
	local top = FLOOR + 2.55
	local down =
		workspace:Raycast((at * CFrame.new(PC_X, FLOOR + 6, benchFront - 0.35)).Position, at.UpVector * -6, params)
	if down then
		top = at:PointToObjectSpace(down.Position).Y
	end
	local peg = BULKHEAD
	local back = workspace:Raycast(
		(at * CFrame.new(PC_X, top + 1.4, benchFront + 0.3)).Position,
		at.LookVector * (depth + 0.6),
		params
	)
	if back then
		peg = at:PointToObjectSpace(back.Position).Z
	end
	-- The surface frame: turned to face the back of the box, the monitor just off the pegboard.
	local onZ = math.min(peg + 1.15, benchFront - 0.7)
	local pr = computerOn(t, at * CFrame.new(PC_X, top, onZ) * CFrame.Angles(0, math.pi, 0))
	-- The stool, a step back from the edge (knees clear of the shelves).
	local stoolAt = at * CFrame.new(PC_X, FLOOR, benchFront + 1.3)
	local stool = careerModel("ShopStool", t, stoolAt, 2.1)
	local seatTop = 2.1
	if stool then
		stool.Name = "ShopStoolModel"
		local box, size = stool:GetBoundingBox()
		seatTop = at:PointToObjectSpace(box.Position).Y + size.Y / 2 - FLOOR
	elseif not YardLook.stool(t, stoolAt) then
		part(
			t,
			Vector3.new(0.3, 1.5, 1.5),
			stoolAt * CFrame.new(0, 1.95, 0) * CFrame.Angles(0, 0, math.pi / 2),
			wood,
			M.Wood,
			{
				Name = "StoolTop",
				Shape = Enum.PartType.Cylinder,
			}
		)
		for i = 0, 3 do
			local a = math.rad(45 + i * 90)
			part(
				t,
				Vector3.new(0.18, 1.85, 0.18),
				stoolAt * CFrame.new(math.cos(a) * 0.5, 0.92, math.sin(a) * 0.5),
				Color3.fromRGB(80, 62, 44),
				M.Wood,
				{ Name = "StoolLeg" }
			)
		end
	end
	-- What you sit on: an unseen seat on the stool's top, facing the bench (never by walking into it:
	-- Session sits you down when you use the computer).
	local seat = Instance.new("Seat")
	seat.Name = "ShopStool"
	seat.Size = Vector3.new(1.4, 0.2, 1.4)
	seat.CFrame = at * CFrame.new(PC_X, FLOOR + seatTop - 0.1, benchFront + 1.3)
	seat.Anchored = true
	seat.Transparency = 1
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CastShadow = false
	seat.Parent = t
	stoolSeat = seat
	return pr
end

-- The depot along the south fence, shut for the day: an office block (a glass door under a canopy,
-- windows up and down, the firm's sign) and a tall clad warehouse with two roll-up dock doors and a
-- side door on the yard. Nobody goes in: there's no inside (dark glass).
local function depot(parent: Instance)
	local m = model("Depot", parent)
	local Z0, Z1 = LOT.z1 - 20, LOT.z1 -- (its yard face; its back on the lot's edge)
	local OX0, OX1, WX1 = 4746, 4768, 4842 -- (the office's x, then the warehouse's on to WX1)
	local OH, WH = 17, 19.5
	local RENDER = Color3.fromRGB(170, 164, 152)
	local CLAD = Color3.fromRGB(112, 124, 132)
	local RIB = Color3.fromRGB(98, 108, 116)
	local TRIM = Color3.fromRGB(70, 74, 78)
	local GLASS = Color3.fromRGB(36, 46, 54)
	local FRAME = Color3.fromRGB(148, 150, 152)
	local DARK = Color3.fromRGB(40, 44, 46)
	local y0 = TOP
	-- The shells: the office rendered, banded at its floor line, coped; the warehouse on a plinth.
	slab(m, "Office", OX0, OX1, y0, y0 + OH, Z0, Z1, RENDER, M.Concrete)
	slab(m, "Band", OX0 - 0.1, OX1, y0 + 8.4, y0 + 8.9, Z0 - 0.1, Z1, CONCRETE, M.Concrete)
	slab(m, "Coping", OX0 - 0.3, OX1, y0 + OH, y0 + OH + 0.5, Z0 - 0.3, Z1, TRIM, M.Concrete)
	slab(m, "Warehouse", OX1, WX1, y0, y0 + WH, Z0, Z1, CLAD, M.Metal)
	slab(m, "Plinth", OX1, WX1 + 0.15, y0, y0 + 1.2, Z0 - 0.15, Z1, CONCRETE, M.Concrete)
	slab(m, "Roof", OX1, WX1 + 0.3, y0 + WH - 0.8, y0 + WH + 0.3, Z0 - 0.4, Z1, TRIM, M.Metal)
	for _, x in { 4778, 4797, 4816 } do
		slab(m, "Column", x - 0.4, x + 0.4, y0 + 1.2, y0 + WH - 0.8, Z0 - 0.25, Z0, RIB, M.Metal)
	end
	slab(m, "Corner", WX1 - 0.4, WX1 + 0.2, y0 + 1.2, y0 + WH - 0.8, Z0 - 0.25, Z0 + 0.4, RIB, M.Metal)
	-- Office windows (dark glass in a metal frame, a sill), the entrance between the lower two.
	local function window(x0: number, x1: number, wy0: number, wy1: number)
		slab(m, "WindowFrame", x0 - 0.25, x1 + 0.25, wy0 - 0.25, wy1 + 0.25, Z0 - 0.1, Z0, FRAME, M.Metal)
		slab(m, "Window", x0, x1, wy0, wy1, Z0 - 0.14, Z0 - 0.1, GLASS, M.Glass, {
			Reflectance = 0.25,
			CastShadow = false,
		})
		slab(m, "Sill", x0 - 0.45, x1 + 0.45, wy0 - 0.5, wy0 - 0.25, Z0 - 0.4, Z0, CONCRETE, M.Concrete)
		if x1 - x0 > 5 then
			local mx = (x0 + x1) / 2
			slab(m, "Mullion", mx - 0.12, mx + 0.12, wy0, wy1, Z0 - 0.2, Z0 - 0.14, FRAME, M.Metal)
		end
	end
	window(4747.8, 4755.2, y0 + 2.8, y0 + 7.2)
	window(4763.2, 4766.8, y0 + 2.8, y0 + 7.2)
	for _, x in { 4748, 4755, 4762 } do
		window(x, x + 4.6, y0 + 10.2, y0 + 13.8)
	end
	slab(m, "Walk", OX0 - 1, OX1, y0, y0 + 0.3, Z0 - 4.5, Z0, CONCRETE, M.Concrete)
	slab(m, "EntranceFrame", 4757.1, 4761.7, y0 + 0.3, y0 + 7.9, Z0 - 0.1, Z0, FRAME, M.Metal)
	slab(m, "EntranceDoor", 4757.4, 4761.4, y0 + 0.3, y0 + 7.6, Z0 - 0.14, Z0 - 0.1, GLASS, M.Glass, {
		Reflectance = 0.2,
		CastShadow = false,
	})
	slab(m, "PushBar", 4757.9, 4760.9, y0 + 3.5, y0 + 3.7, Z0 - 0.3, Z0 - 0.14, FRAME, M.Metal)
	slab(m, "Canopy", 4755.4, 4763.4, y0 + 8, y0 + 8.35, Z0 - 3.2, Z0, TRIM, M.Metal)
	-- The firm's sign along the office's top.
	local sign = slab(m, "Sign", OX0 + 1, OX1 - 1, y0 + 14.6, y0 + 16.6, Z0 - 0.15, Z0, DARK, M.SmoothPlastic)
	local gui = surface(sign, Enum.NormalId.Front, 40)
	gui.MaxDistance = 300
	text(gui, {
		Size = UDim2.fromScale(0.94, 0.56),
		Position = UDim2.fromScale(0.03, 0.06),
		Text = "COUNTY NINE FREIGHT",
	})
	local rule = Instance.new("Frame")
	rule.BorderSizePixel = 0
	rule.BackgroundColor3 = Color3.fromRGB(150, 44, 38)
	rule.Size = UDim2.fromScale(0.3, 0.035)
	rule.Position = UDim2.fromScale(0.35, 0.67)
	rule.Parent = gui
	text(gui, {
		Size = UDim2.fromScale(0.9, 0.2),
		Position = UDim2.fromScale(0.05, 0.75),
		Text = "DEPOT 2  ·  DELIVERIES AT THE DOCK",
		TextColor3 = Color3.fromRGB(196, 186, 160),
	})
	-- Dock doors, rolled down: frame, door and its slats, a number over it, a bollard each side.
	for i, dx in { 4782, 4800 } do
		slab(m, "DockFrame", dx - 0.5, dx + 12.5, y0, y0 + 14.5, Z0 - 0.2, Z0, TRIM, M.Metal)
		slab(m, "DockDoor", dx, dx + 12, y0, y0 + 14, Z0 - 0.3, Z0 - 0.2, Color3.fromRGB(150, 148, 138), M.Metal)
		for k = 1, 4 do
			local y = y0 + k * 2.8
			slab(m, "Slat", dx, dx + 12, y - 0.08, y + 0.08, Z0 - 0.36, Z0 - 0.3, TRIM, M.Metal, DECO)
		end
		local no = slab(m, "DockNo", dx + 5, dx + 7, y0 + 15.2, y0 + 16.8, Z0 - 0.1, Z0, DARK, M.SmoothPlastic)
		text(surface(no, Enum.NormalId.Front, 40), {
			Size = UDim2.fromScale(1, 0.9),
			Position = UDim2.fromScale(0, 0.05),
			Text = tostring(i),
		})
		for _, x in { dx - 1.4, dx + 13.4 } do
			part(
				m,
				Vector3.new(3.6, 0.8, 0.8),
				CFrame.new(x, y0 + 1.6, Z0 - 1.6) * CFrame.Angles(0, 0, math.pi / 2),
				YELLOW,
				M.Metal,
				{ Name = "Bollard", Shape = Enum.PartType.Cylinder }
			)
		end
	end
	-- The side door, a step before it.
	slab(m, "Step", 4770.2, 4775.3, y0, y0 + 0.3, Z0 - 2.4, Z0, CONCRETE, M.Concrete)
	slab(m, "DoorFrame", 4770.6, 4774.9, y0 + 0.3, y0 + 7.6, Z0 - 0.2, Z0, TRIM, M.Metal)
	slab(m, "SideDoor", 4771, 4774.5, y0 + 0.3, y0 + 7.3, Z0 - 0.26, Z0 - 0.2, Color3.fromRGB(86, 96, 104), M.Metal)
	-- Clerestory glazing high on the warehouse; wall lights (off by day); downpipes.
	slab(m, "Clerestory", 4818, 4840, y0 + 13, y0 + 15.5, Z0 - 0.06, Z0, GLASS, M.Glass, {
		Reflectance = 0.25,
		CastShadow = false,
	})
	for _, w in { { 4772.75, y0 + 8.2 }, { 4783.5, y0 + 15.5 }, { 4810.5, y0 + 15.5 } } do
		slab(m, "WallLight", w[1] - 0.6, w[1] + 0.6, w[2], w[2] + 0.8, Z0 - 0.6, Z0, DARK, M.Metal)
	end
	slab(m, "Downpipe", 4746.2, 4746.6, y0 + 0.3, y0 + OH, Z0 - 0.5, Z0 - 0.1, TRIM, M.Metal)
	for _, x in { 4768.3, 4840.6 } do
		slab(m, "Downpipe", x, x + 0.45, y0, y0 + WH - 0.8, Z0 - 0.6, Z0 - 0.15, TRIM, M.Metal)
	end
	-- On the roofs: plant near the front edges (so they show from the yard), vents.
	local roofW, roofO = y0 + WH + 0.3, y0 + OH + 0.5
	slab(m, "Plant", 4790, 4797, roofW, roofW + 3.1, Z0 + 2, Z0 + 7, Color3.fromRGB(150, 152, 150), M.Metal)
	slab(m, "Grille", 4790.6, 4796.4, roofW + 3.1, roofW + 3.3, Z0 + 2.6, Z0 + 6.4, TRIM, M.DiamondPlate, DECO)
	slab(m, "Plant", 4750, 4755, roofO, roofO + 2.5, Z0 + 3, Z0 + 7, Color3.fromRGB(150, 152, 150), M.Metal)
	for _, v in { { 4812, Z0 + 4 }, { 4826, Z0 + 6 }, { 4834, Z0 + 3.5 } } do
		part(
			m,
			Vector3.new(2.4, 1.1, 1.1),
			CFrame.new(v[1], roofW + 1.2, v[2]) * CFrame.Angles(0, 0, math.pi / 2),
			STEEL,
			M.Metal,
			{ Name = "Vent", Shape = Enum.PartType.Cylinder }
		)
	end
end

-- The site's generator off the office's end wall: switched off, silent (base camp by day is
-- birdsong: client Career/World). It was a yellow box on a skid with a panel and a pipe; with
-- GENERATOR_DETAIL (2026-12-14, the look pass) it has its louvres, radiator grille, service
-- doors, gauges and stop button, a silencer under the exhaust, a fuel cap and lifting eyes.
-- false: the box as it was.
local GENERATOR_DETAIL = true
local function generator(parent: Instance)
	local m = model("BaseGenerator", parent)
	local at = CFrame.new(4740, TOP, 822)
	part(m, Vector3.new(8.4, 0.5, 4.6), at * CFrame.new(0, 0.25, 0), STEEL, M.Metal, { Name = "Skid" })
	part(
		m,
		Vector3.new(7.8, 4.2, 4),
		at * CFrame.new(0, 2.6, 0),
		Color3.fromRGB(168, 146, 64),
		M.Metal,
		{ Name = "Body" }
	)
	part(m, Vector3.new(2.4, 2, 0.1), at * CFrame.new(-1.8, 2.8, -2.05), Color3.fromRGB(52, 54, 56), M.SmoothPlastic, {
		Name = "Panel",
		CanCollide = false,
	})
	part(m, Vector3.new(0.5, 2.2, 0.5), at * CFrame.new(2.6, 5.8, 0.8), Color3.fromRGB(46, 44, 42), M.CorrodedMetal, {
		Name = "Exhaust",
	})
	slab(m, "Cable", 4744.2, 4746, TOP, TOP + 0.25, 822.4, 822.7, Color3.fromRGB(26, 26, 28), M.Rubber, DECO)
	if not GENERATOR_DETAIL then
		return
	end
	-- Its fittings (all trim: nothing collides with them, no ray stops on them). The body is
	-- x ±3.9, y 0.5..4.7, z ±2 round `at`; the control panel is on the -Z face.
	local yellow = Color3.fromRGB(168, 146, 64)
	local shade = yellow:Lerp(Color3.new(), 0.3)
	local dark = Color3.fromRGB(38, 40, 42)
	local pale = Color3.fromRGB(214, 210, 196)
	local function d(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		local p = part(m, size, at * cf, color, material, DECO)
		p.Name = name
		return p
	end
	local function disc(name: string, dia: number, thick: number, cf: CFrame, color: Color3, material: Enum.Material?)
		-- (a cylinder's axis is its X: `cf` turns it to face the way it should)
		d(name, Vector3.new(thick, dia, dia), cf, color, material).Shape = Enum.PartType.Cylinder
	end
	local faceZ = CFrame.Angles(0, math.pi / 2, 0) -- a disc flat on a Z face
	local up = CFrame.Angles(0, 0, math.pi / 2) -- a disc flat on the top
	-- A dark band round the foot, a lip under the roof, and the roof's cap.
	d("Band", Vector3.new(7.84, 0.4, 4.04), CFrame.new(0, 0.75, 0), dark, M.Metal)
	d("Lip", Vector3.new(7.84, 0.14, 4.04), CFrame.new(0, 4.45, 0), shade, M.Metal)
	d("Cap", Vector3.new(8.1, 0.22, 4.3), CFrame.new(0, 4.81, 0), shade, M.Metal)
	-- Louvres across the back: the intake.
	for i = 0, 5 do
		d("Louvre", Vector3.new(3.4, 0.16, 0.1), CFrame.new(1.7, 1.75 + i * 0.4, 2.03), dark, M.Metal)
		d("Louvre", Vector3.new(3.4, 0.16, 0.1), CFrame.new(-1.9, 1.75 + i * 0.4, 2.03), dark, M.Metal)
	end
	-- The radiator's grille on the +X end.
	d("Grille", Vector3.new(0.08, 3.1, 3.2), CFrame.new(3.92, 2.75, 0), dark, M.DiamondPlate)
	for i = 0, 6 do
		d("GrilleBar", Vector3.new(0.1, 0.1, 3.3), CFrame.new(3.98, 1.4 + i * 0.45, 0), STEEL, M.Metal)
	end
	-- Two service doors on the front: their seams, hinges and handles.
	for _, x in { -0.45, 1.7, 3.84 } do
		d("DoorSeam", Vector3.new(0.07, 3.5, 0.06), CFrame.new(x, 2.65, -2.02), shade, M.Metal)
	end
	for _, x in { 1.45, 1.95 } do
		d("Handle", Vector3.new(0.12, 0.55, 0.14), CFrame.new(x, 2.65, -2.08), STEEL, M.Metal)
	end
	for _, x in { -0.3, 3.7 } do
		for _, y in { 1.5, 3.8 } do
			d("Hinge", Vector3.new(0.14, 0.4, 0.12), CFrame.new(x, y, -2.06), STEEL, M.Metal)
		end
	end
	-- The control panel: three gauges, a stop button, two switches, a plate.
	for i, x in { -2.55, -1.8, -1.05 } do
		disc("Gauge", 0.46, 0.06, CFrame.new(x, 3.4, -2.12) * faceZ, pale, M.SmoothPlastic)
		d("Needle", Vector3.new(0.04, 0.2, 0.03), CFrame.new(x, 3.42, -2.16) * CFrame.Angles(0, 0, 0.5 - i * 0.4), dark)
	end
	disc("Stop", 0.4, 0.16, CFrame.new(-2.55, 2.55, -2.16) * faceZ, Color3.fromRGB(150, 34, 30), M.SmoothPlastic)
	for _, x in { -1.9, -1.5 } do
		d("Switch", Vector3.new(0.16, 0.32, 0.12), CFrame.new(x, 2.55, -2.14), STEEL, M.Metal)
	end
	d("Plate", Vector3.new(1.0, 0.36, 0.04), CFrame.new(-1.2, 2.08, -2.11), pale, M.SmoothPlastic)
	-- On the roof: the silencer the exhaust rises from, its rain cap, the fuel filler, lifting eyes.
	local silencer = d(
		"Silencer",
		Vector3.new(2.8, 0.9, 0.9),
		CFrame.new(1.1, 5.36, 0.8),
		Color3.fromRGB(58, 52, 46),
		M.CorrodedMetal
	)
	silencer.Shape = Enum.PartType.Cylinder
	d(
		"ExhaustCap",
		Vector3.new(0.8, 0.08, 0.8),
		CFrame.new(2.6, 7.0, 0.8) * CFrame.Angles(0, 0, 0.3),
		Color3.fromRGB(46, 44, 42),
		M.CorrodedMetal
	)
	disc("FuelCap", 0.55, 0.2, CFrame.new(-2.9, 5.0, -1.0) * up, dark, M.Metal)
	for _, x in { -3.3, 3.3 } do
		for _, z in { -1.6, 1.6 } do
			d("LiftEye", Vector3.new(0.5, 0.42, 0.14), CFrame.new(x, 5.1, z), STEEL, M.Metal)
		end
	end
	-- The skid's fork pockets.
	for _, x in { -2.3, 2.3 } do
		d("ForkPocket", Vector3.new(1.0, 0.3, 0.06), CFrame.new(x, 0.25, -2.31), dark, M.Metal)
	end
end

local function exitSign(parent: Instance): ProximityPrompt
	local m = model("ExitSign", parent)
	local at = Vector3.new(4778, GROUND, YARD.z0 + 3) -- (inside the gate, on the drive in)
	for _, x in { -2.4, 2.4 } do
		part(
			m,
			Vector3.new(0.3, 7, 0.3),
			CFrame.new(at + Vector3.new(x, 2.5, 0)),
			Color3.fromRGB(90, 92, 94),
			M.Metal,
			{
				Name = "Leg", -- (a foot down into the ground)
			}
		)
	end
	local plate = part(
		m,
		Vector3.new(5.4, 2.2, 0.15),
		CFrame.new(at + Vector3.new(0, 4.8, 0)),
		Color3.fromRGB(44, 52, 46),
		M.SmoothPlastic,
		{
			Name = "Plate",
		}
	)
	local gui = surface(plate, Enum.NormalId.Back, 50) -- (+Z: faces into the yard)
	text(gui, {
		Size = UDim2.fromScale(0.9, 0.56),
		Position = UDim2.fromScale(0.05, 0.08),
		Text = "HEAD HOME",
	})
	text(gui, {
		Size = UDim2.fromScale(0.9, 0.3),
		Position = UDim2.fromScale(0.05, 0.64),
		Text = "back to the lobby",
		Font = Enum.Font.SpecialElite,
		TextColor3 = Color3.fromRGB(196, 186, 160),
	})
	return prompt(plate, "Back to the lobby", "Leave the crew", 1.2, 9)
end

-- Clutter that says "a yard people work in": pallets, drums, crates and tyres in the south-west
-- corner by the container, a skip and a dumpster down the east side.
local function clutter(parent: Instance)
	local m = model("Clutter", parent)
	local rng = Random.new(4775)
	-- (2026-12-18, Map/YardLook: a stack is pallets of boards on stringers; kept old, a slab each.
	-- The dice are drawn as they always were: a turn, then a wood, for each.)
	local function pallet(cf: CFrame, n: number)
		local stack, slabs = {}, {}
		for i = 0, n - 1 do
			local turn = CFrame.Angles(0, math.rad(rng:NextNumber(-4, 4)), 0)
			local wood = Color3.fromRGB(120, 96, 66):Lerp(Color3.fromRGB(90, 72, 50), rng:NextNumber())
			table.insert(stack, { cf = cf * CFrame.new(0, i * 0.55, 0) * turn, color = wood })
			table.insert(slabs, cf * CFrame.new(0, 0.275 + i * 0.55, 0) * turn)
		end
		if YardLook.pallets(m, stack, 4, 4, 0.55) then
			return
		end
		for i, p in stack do
			part(m, Vector3.new(4, 0.55, 4), slabs[i], p.color, M.WoodPlanks, { Name = "Pallet" })
		end
	end
	-- (The drums and the crates are loose, as a town's bins are: walked into, they move. Career/Ram's
	-- LOOSE_CLUTTER, 2026-12-14; the plain drum below, for a library without one, stays put.)
	local function drum(name: string, cf: CFrame)
		if Parts.breakable(store(name, m, cf), "Barrel") then
			return
		end
		part(
			m,
			Vector3.new(2.9, 2, 2),
			cf * CFrame.new(0, 1.45, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(90, 52, 36),
			M.CorrodedMetal,
			{
				Name = "Drum",
				Shape = Enum.PartType.Cylinder,
			}
		)
	end
	pallet(CFrame.new(4723.5, TOP, 828.4), 5)
	pallet(CFrame.new(4728.6, TOP, 828.8) * CFrame.Angles(0, 0.2, 0), 3)
	pallet(CFrame.new(4723.5, TOP, 822.6), 2)
	drum("RustyDrum", CFrame.new(4733.2, TOP, 829.4))
	drum("RustyDrum", CFrame.new(4735.8, TOP, 828.6) * CFrame.Angles(0, 1.1, 0))
	drum("RustyBarrel", CFrame.new(4734, TOP, 826.2))
	-- Crates, one up on the other two (it settles onto them).
	Parts.breakable(store("Crate", m, CFrame.new(4723.4, TOP, 816.4) * CFrame.Angles(0, 0.08, 0)), "Crate")
	Parts.breakable(store("Crate", m, CFrame.new(4726.8, TOP, 816.8) * CFrame.Angles(0, -0.2, 0)), "Crate")
	Parts.breakable(store("Crate", m, CFrame.new(4725.1, TOP + 6, 816.6) * CFrame.Angles(0, 0.45, 0)), "Crate")
	local tyres = {}
	for i = 0, 3 do
		table.insert(tyres, CFrame.new(4731.5 + i * 0.2, TOP + i * 1.1, 818.6))
	end
	if not YardLook.tyres(m, tyres, 3.2, 1.1) then
		for _, cf in tyres do
			part(
				m,
				Vector3.new(1.1, 3.2, 3.2),
				cf * CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.pi / 2),
				Color3.fromRGB(28, 28, 30),
				M.Rubber,
				{
					Name = "Tyre",
					Shape = Enum.PartType.Cylinder,
				}
			)
		end
	end
	-- A skip by the east fence, long side to it.
	local skip = CFrame.new(4837, TOP, 754) * CFrame.Angles(0, math.pi / 2, 0)
	local SKIP = Color3.fromRGB(78, 84, 64)
	part(
		m,
		Vector3.new(12, 0.5, 6),
		skip * CFrame.new(0, 0.25, 0),
		Color3.fromRGB(70, 72, 62),
		M.Metal,
		{ Name = "Skip" }
	)
	for _, z in { -2.85, 2.85 } do
		part(m, Vector3.new(12, 4, 0.3), skip * CFrame.new(0, 2.5, z), SKIP, M.Metal, { Name = "Skip" })
	end
	for _, x in { -5.85, 5.85 } do
		part(m, Vector3.new(0.3, 4, 5.4), skip * CFrame.new(x, 2.5, 0), SKIP, M.Metal, { Name = "Skip" })
	end
	YardLook.skipFittings(m, skip, 12, 6, 4.5, SKIP)
	-- A dumpster in the north-east corner, its lids shut.
	local bin = CFrame.new(4836, TOP, 731)
	part(m, Vector3.new(6.2, 0.3, 3.6), bin * CFrame.new(0, 0.15, 0), STEEL, M.Metal, { Name = "Dumpster" })
	local GREEN = Color3.fromRGB(52, 78, 58)
	part(m, Vector3.new(6.6, 4, 4), bin * CFrame.new(0, 2.3, 0), GREEN, M.Metal, { Name = "Dumpster" })
	local lids = {}
	for _, x in { -1.65, 1.65 } do
		local lid = bin * CFrame.new(x, 4.38, 0.05) * CFrame.Angles(math.rad(-5), 0, 0)
		part(m, Vector3.new(3.2, 0.2, 4.3), lid, Color3.fromRGB(34, 36, 36), M.Plastic, { Name = "Lid" })
		table.insert(lids, lid * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, math.pi, 0))
	end
	-- (its front is the yard's side, +Z, where the lids stand open a crack)
	YardLook.dumpsterFittings(
		m,
		bin * CFrame.Angles(0, math.pi, 0),
		6.6,
		4,
		0.3,
		4.3,
		GREEN,
		true,
		4.35,
		lids,
		3.2,
		4.3
	)
end

-- Parked: a Creator Store car (CreatorStore.Cars.<kind>) as scenery, its front along cf's look and its
-- tyres on what's under cf. Nothing in it runs or lights, nobody gets in; its invisible rig goes
-- (the hull that collides stays).
local function parkedCar(parent: Instance, kind: string, cf: CFrame): Model?
	local lib = ServerStorage:FindFirstChild("CreatorStore")
	local cars = lib and lib:FindFirstChild("Cars")
	local tpl = cars and cars:FindFirstChild(kind)
	if not tpl or not tpl:IsA("Model") then
		return nil
	end
	local m = tpl:Clone()
	strip(m)
	local rootPart = m.PrimaryPart or m:FindFirstChild("Root")
	local frame = if rootPart and rootPart:IsA("BasePart") then rootPart.CFrame else m:GetPivot()
	local drop: { Instance } = {}
	for _, d in m:GetDescendants() do
		for _, tag in CollectionService:GetTags(d) do
			CollectionService:RemoveTag(d, tag)
		end
		if
			d:IsA("ProximityPrompt")
			or d:IsA("ClickDetector")
			or d:IsA("Sound")
			or d:IsA("Light")
			or d:IsA("Constraint")
			or d:IsA("JointInstance")
			or d:IsA("WeldConstraint")
		then
			table.insert(drop, d)
		elseif d:IsA("BasePart") then
			d.Anchored = true
			if d.Material == M.Neon then
				d.Material = M.Glass -- (its lamps off)
			end
			if d:IsA("Seat") or d:IsA("VehicleSeat") then
				(d :: any).Disabled = true
			end
			if d.Transparency >= 1 and not d.CanCollide and not d:FindFirstChildWhichIsA("BasePart", true) then
				table.insert(drop, d)
			end
		end
	end
	for _, tag in CollectionService:GetTags(m) do
		CollectionService:RemoveTag(m, tag)
	end
	m:PivotTo(cf * frame:ToObjectSpace(m:GetPivot()))
	for _, d in drop do
		d:Destroy()
	end
	m.WorldPivot = cf
	m.Name = "Parked" .. kind
	m.Parent = parent
	Parts.settle(m)
	return m
end

-- The parked cars (nose in, a little crooked, as people park) and an old wreck by the container.
-- The three are scenery as built here; Career/BaseCars stands a live one (a Career FreeCar: shot,
-- burnt and blown up as the town's are) in each one's place, from `parked` (Base.parkedCars), and
-- the scenery stays wherever it can't.
local parked: { { kind: string, cf: CFrame, model: Model? } } = {}
local function cars(parent: Instance)
	local m = model("ParkedCars", parent)
	for _, c in { { "Minivan", 4716.3, 0.02 }, { "Sedan", 4739.6, -0.025 }, { "MuscleCar", 4808.2, 0.015 } } do
		local cf = CFrame.new(c[2], TOP, 739.6) * CFrame.Angles(0, c[3], 0)
		table.insert(parked, { kind = c[1], cf = cf, model = parkedCar(m, c[1], cf) })
	end
	local old = store("OldCar", m, CFrame.new(4730, TOP, 802) * CFrame.Angles(0, 0.4, 0), 1.15)
	if old then
		-- (Shot up and blown as the town's are, and whole again when the crew's back: Career/Wrecks.)
		CollectionService:AddTag(old, "CareerOldCar")
	end
end

-- Round the outside of the fence: grass, conifers and bushes, clear of the drive in. Planted a
-- moment after the ground's written (rays don't find terrain written that same frame).
local function outdoors(parent: Instance)
	local m = model("Outdoors", parent)
	local rng = Random.new(4776)
	local placed: { Vector2 } = {}
	local function clear(x: number, z: number, gap: number): boolean
		if z < YARD.z0 and math.abs(x - ROAD_X) < 18 then
			return false
		end
		for _, p in placed do
			if (p - Vector2.new(x, z)).Magnitude < gap then
				return false
			end
		end
		return true
	end
	-- Conifers, most within 60 of the fence, none nearer than 16.
	local trees = 0
	for _ = 1, 400 do
		if trees >= 26 then
			break
		end
		local x = rng:NextNumber(YARD.x0 - 60, YARD.x1 + 60)
		local z = rng:NextNumber(YARD.z0 - 60, YARD.z1 + 60)
		local near = x > YARD.x0 - 16 and x < YARD.x1 + 16 and z > YARD.z0 - 16 and z < YARD.z1 + 16
		if not near and clear(x, z, 15) then
			local y = Nature.surfaceY(x, z, 40)
			if y then
				pcall(Nature.pine, m, Vector3.new(x, y, z), rng, 0.9, { narrow = rng:NextNumber() < 0.35 })
				table.insert(placed, Vector2.new(x, z))
				trees += 1
			end
		end
	end
	-- Bushes along the fence's outside.
	local bushes = 0
	for _ = 1, 200 do
		if bushes >= 12 then
			break
		end
		local side, off = rng:NextInteger(1, 4), rng:NextNumber(5, 11)
		local along = rng:NextNumber()
		local x, z
		if side == 1 then
			x, z = YARD.x0 + along * (YARD.x1 - YARD.x0), YARD.z0 - off
		elseif side == 2 then
			x, z = YARD.x0 + along * (YARD.x1 - YARD.x0), YARD.z1 + off
		elseif side == 3 then
			x, z = YARD.x0 - off, YARD.z0 + along * (YARD.z1 - YARD.z0)
		else
			x, z = YARD.x1 + off, YARD.z0 + along * (YARD.z1 - YARD.z0)
		end
		if clear(x, z, 9) then
			local y = Nature.surfaceY(x, z, 40)
			if y then
				pcall(Nature.bush, m, Vector3.new(x, y, z), rng, false)
				table.insert(placed, Vector2.new(x, z))
				bushes += 1
			end
		end
	end
end

-- Public --------------------------------------------------------------------------------------------

export type BaseOut = {
	truck: Model,
	home: CFrame,
	crateModel: Model,
	crateCF: CFrame,
	crateSize: Vector3,
	jobPrompt: ProximityPrompt,
	leverPrompt: ProximityPrompt,
	shopPrompt: ProximityPrompt,
	leavePrompt: ProximityPrompt,
	yardSpawns: { CFrame },
}

-- No grass blades through floors: terrain grass under `model` (its world box, a margin round it,
-- from under the ground to just above it) becomes `mat` (bare earth by default).
local GRASSES = { Enum.Material.Grass, Enum.Material.LeafyGrass }
local function bareBox(lo: Vector3, hi: Vector3, mat: Enum.Material?)
	local region = Region3.new(lo, hi):ExpandToGrid(4)
	for _, g in GRASSES do
		workspace.Terrain:ReplaceMaterial(region, 4, g, mat or M.Ground)
	end
end
function Base.bareUnder(m: Model, margin: number?)
	local cf, size = m:GetBoundingBox()
	local half = size / 2
	local r, u, l = cf.RightVector * half.X, cf.UpVector * half.Y, cf.LookVector * half.Z
	local ext = Vector3.new(
		math.abs(r.X) + math.abs(u.X) + math.abs(l.X),
		math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y),
		math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z)
	)
	local k = margin or 3
	local bottom = cf.Position.Y - ext.Y
	bareBox(
		Vector3.new(cf.Position.X - ext.X - k, bottom - 8, cf.Position.Z - ext.Z - k),
		Vector3.new(cf.Position.X + ext.X + k, bottom + 4, cf.Position.Z + ext.Z + k)
	)
end

-- A placed model set down on what's under it (Neighborhood/Parts.settle: Parked's chop spot props).
Base.settle = Parts.settle

-- The corner's terrain, voxel by voxel (ReplaceMaterial and fills barely take here): bare earth
-- under the lot and a voxel round it (or blades grow in under its edge); the drive in asphalt
-- from the gate to the corner's edge, its shoulders earth; the rest grass, with patches of leafy
-- grass and worn earth. Then the truck's ground, wherever it is.
local function paintCorner()
	local T = workspace.Terrain
	local region = Region3.new(Vector3.new(CORNER.x0, -8, CORNER.z0), Vector3.new(CORNER.x1, 4, CORNER.z1))
	local ok, mats, occ = pcall(function()
		return T:ReadVoxels(region, 4)
	end)
	if ok and mats then
		local size = mats.Size
		for ix = 1, size.X do
			local x = CORNER.x0 + (ix - 0.5) * 4
			for iz = 1, size.Z do
				local z = CORNER.z0 + (iz - 0.5) * 4
				local mat
				local underLot = x >= LOT.x0 - 2 and x <= LOT.x1 + 2 and z >= LOT.z0 - 2 and z <= LOT.z1 + 2
				local drive = if z < LOT.z0 then math.abs(x - ROAD_X) else math.huge
				if drive < 8 then
					mat = M.Asphalt
				elseif underLot or drive < 12 then
					mat = M.Ground
				else
					local n = math.noise(x / 37, z / 37, 0.31)
					mat = if n > 0.3 then M.Ground elseif n > 0.08 then M.LeafyGrass else M.Grass
				end
				for iy = 1, size.Y do
					if occ[ix][iy][iz] > 0 then
						mats[ix][iy][iz] = mat
					end
				end
			end
		end
		pcall(T.WriteVoxels, T, region, 4, mats, occ)
	end
	if truck and truck.Parent then
		Base.bareUnder(truck)
	end
end

-- Ground: earth over the whole corner (Career's own box, docs/CAREER.md) under the lot, painted.
local function ground()
	local T = workspace.Terrain
	T:FillBlock(CFrame.new(CENTER + Vector3.new(0, -8, 0)), Vector3.new(348, 16, 348), M.Ground)
	paintCorner()
end

-- The base camp's ground again after the town's been rebuilt (a new one every heist): the
-- town's terrain fill covers the whole Career box, base camp's corner included. (Painted again a
-- moment later: terrain written this same frame doesn't always take paint yet.)
function Base.reground()
	ground()
	task.delay(1, paintCorner)
	task.delay(4, paintCorner)
end

function Base.build(parent: Instance): BaseOut
	local folder = Instance.new("Folder")
	folder.Name = "BaseCamp"
	folder.Parent = parent
	root = folder
	-- Ground: earth over the whole corner, painted; the lot in the yard.
	ground()
	lot(folder)
	fence(folder)
	local crateModel, volCF, volSize = crate(folder)
	local leverPrompt = lever(folder)
	depot(folder)
	generator(folder)
	for _, l in
		{ { 4760, 753, 0 }, { 4724, 765, -math.pi / 2 }, { 4826, 768, math.pi / 2 }, { 4826, 800, math.pi / 2 } }
	do
		lotLight(folder, l[1], l[2], l[3])
	end
	container(folder)
	cars(folder)
	local leavePrompt = exitSign(folder)
	clutter(folder)
	truck = buildTruck(folder, HOME)
	local shopPrompt = workbench(truck :: Model, HOME)
	paintCorner()
	task.delay(0.2, outdoors, folder)
	task.delay(1, paintCorner)
	task.delay(4, paintCorner)
	local spawns = {}
	-- (five: a full crew)
	for _, off in
		{
			Vector3.new(-6, 0, -12),
			Vector3.new(6, 0, -12),
			Vector3.new(-10, 0, -6),
			Vector3.new(10, 0, -6),
			Vector3.new(0, 0, -15),
		}
	do
		local p = HEAP_AT + off + Vector3.new(0, 3, 0)
		table.insert(spawns, CFrame.lookAt(p, p + Vector3.new(0, 0, 1)))
	end
	return {
		truck = truck :: Model,
		home = HOME,
		crateModel = crateModel,
		crateCF = volCF,
		crateSize = volSize,
		jobPrompt = jobPrompt :: ProximityPrompt,
		leverPrompt = leverPrompt,
		shopPrompt = shopPrompt,
		leavePrompt = leavePrompt,
		yardSpawns = spawns,
	}
end

function Base.truck(): Model?
	return truck
end

-- Where the crew stands in the back of the truck wherever it is now (facing the open back).
function Base.truckSpawns(): { CFrame }
	local m = truck
	if not m then
		return {}
	end
	local at = m:GetPivot()
	local list = {}
	for _, off in
		{
			Vector3.new(-2, 6.7, 2),
			Vector3.new(2, 6.7, 2),
			Vector3.new(-2, 6.7, 6),
			Vector3.new(2, 6.7, 6),
			Vector3.new(0, 6.7, 4), -- (a fifth: between them; forward is the workbench, z 10 the ramp)
		}
	do
		local p = at * off
		table.insert(list, CFrame.lookAt(p, p + at.LookVector * -1))
	end
	if Base.standClear then
		list = Base.standClear(list, at) -- (Career/TruckLoad: never where a thing lies in the box)
	end
	return list
end

-- Is `pos` inside the truck's cargo box?
function Base.inTruck(pos: Vector3): boolean
	local m = truck
	if not m then
		return false
	end
	local l = m:GetPivot():PointToObjectSpace(pos)
	return math.abs(l.X) < 4.5 and l.Y > 3 and l.Y < 12.2 and l.Z > -5.3 and l.Z < 11.6
end

function Base.moveTruck(cf: CFrame)
	if truck then
		if doorTween then
			doorTween:Cancel() -- (it's heading for where the door was)
			doorTween = nil
		end
		local from = truck:GetPivot()
		truck:PivotTo(cf)
		Base.bareUnder(truck)
		Base.setDoor(doorOpen, false)
		if Base.truckMoved then
			Base.truckMoved(from, cf) -- (Career/TruckLoad: what lies in its box goes with it)
		end
	end
end

function Base.home(): CFrame
	return HOME
end

-- The base's corner of the map (world x/z: the fenced yard and the grass round it), a copy to read:
-- Career/Creatures puts nothing out in it (its inBase).
function Base.corner(): { x0: number, x1: number, z0: number, z1: number }
	return table.clone(CORNER)
end

-- The roll-up door: open (rolled under the roof) or shut. `animate` rolls it (about 1.4 s).
function Base.setDoor(open: boolean, animate: boolean?)
	local d, m = door, truck
	if not d or not m then
		return
	end
	local want = if open then DOOR_OPEN else DOOR_SHUT
	local cf = m:GetPivot() * want.cf
	doorOpen = open
	if doorTween then
		doorTween:Cancel()
		doorTween = nil
	end
	if animate then
		local tw = TweenService:Create(d, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), {
			Size = want.size,
			CFrame = cf,
		})
		doorTween = tw
		tw:Play()
	else
		d.Size = want.size
		d.CFrame = cf
	end
	d.CanCollide = not open
end

function Base.doorPart(): BasePart?
	return door
end

function Base.setLamp(on: boolean)
	if lamp then
		lamp.Enabled = on
	end
	if lampPart then
		lampPart.Material = if on then M.Neon else M.SmoothPlastic
	end
end

function Base.setJobsOpen(on: boolean)
	if jobPrompt then
		jobPrompt.Enabled = on
	end
end

-- The lever: down and back up again (about a second). False while it's already moving.
function Base.pullLever(): boolean
	if leverBusy then
		return false
	end
	leverBusy = true
	task.spawn(function()
		local function swing(fromDeg: number, toDeg: number, secs: number)
			local t0 = os.clock()
			while true do
				local u = math.min(1, (os.clock() - t0) / secs)
				local k = u * u * (3 - 2 * u)
				local a = math.rad(fromDeg + (toDeg - fromDeg) * k)
				for _, lp in leverParts do
					lp.part.CFrame = leverPivot * CFrame.Angles(0, 0, a) * lp.rel
				end
				if u >= 1 then
					break
				end
				task.wait()
			end
		end
		swing(LEVER_UP, LEVER_DOWN, 0.35)
		task.wait(0.6)
		swing(LEVER_DOWN, LEVER_UP, 0.7)
		leverBusy = false
	end)
	return true
end

-- (Shared.CareerHaul's BASE_BAG; nil with it off.) The sell crate's inside, for Career/Storage:
-- `inside(pos)`, is a body's middle in it; and the space a bag emptied there is stood in
-- (Career/Stack's: `frame`, `lo`, `hi`, `face`): its floor but for the way in from the gate, its
-- z from the far (east) wall toward the gate, things facing the gate.
function Base.crateSpace(): { [string]: any }?
	if not Haul.BASE_BAG then
		return nil
	end
	local C = Haul.Crate
	local hx, hz = CRATE_SIZE.X / 2 - CRATE_T, CRATE_SIZE.Z / 2 - CRATE_T
	return {
		frame = CFrame.new(CRATE_AT) * CFrame.Angles(0, -math.pi / 2, 0),
		lo = Vector3.new(-(hz - 0.1), CRATE_T, -(hx - 0.1)),
		hi = Vector3.new(hz - 0.1, CRATE_T + C.High, hx - C.Lane),
		face = math.pi,
		inside = function(pos: Vector3): boolean
			local p = pos - CRATE_AT
			return math.abs(p.X) < hx and math.abs(p.Z) < hz and p.Y > 0 and p.Y < 9
		end,
	}
end

-- (Shared.CareerHaul's TRUNK_COMES_HOME.) The pad behind the truck's ramp, for Career/Storage:
-- the space what came home loose is stood in (Career/Stack's): about HEAP_AT on the world's
-- axes, filled from its far side (the high z: away from the walk between the ramp and the sell
-- crate's gate) and from the end away from the ramp, things facing that walk.
function Base.heapSpace(): { [string]: any }
	local H = Haul.Heap
	return {
		frame = CFrame.new(HEAP_AT),
		lo = Vector3.new(-H.Wide / 2, 0, -H.Deep / 2),
		hi = Vector3.new(H.Wide / 2, H.High, H.Deep / 2),
		face = 0,
		fromFar = true,
	}
end

-- Every loot model (tag "CareerLoot") with a part inside the crate.
function Base.crateContents(cf: CFrame, size: Vector3): { Model }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if truck then { truck } else {}
	local seen: { [Instance]: boolean } = {}
	local out = {}
	for _, p in workspace:GetPartBoundsInBox(cf, size, params) do
		local node: Instance? = p
		while node and node ~= workspace do
			if CollectionService:HasTag(node, "CareerLoot") then
				if not seen[node] and node:IsA("Model") then
					seen[node] = true
					table.insert(out, node)
				end
				break
			end
			node = node.Parent
		end
	end
	return out
end

function Base.setCrateSign(n: number, value: number)
	if crateSign then
		crateSign.Text = if n == 0
			then "empty"
			else string.format("%d %s · %s", n, if n == 1 then "thing" else "things", Config.money(value))
	end
end

-- Spots for `n` things unloaded off the back of the truck at base: a loose heap of rows on the pad.
function Base.heapSpots(n: number): { CFrame }
	local out = {}
	local rng = Random.new()
	local perRow, gap = 5, 2.8
	for i = 0, n - 1 do
		local layer = i // 25
		local k = i % 25
		local row, col = k // perRow, k % perRow
		local p = HEAP_AT
			+ Vector3.new(
				(col - 2) * gap + rng:NextNumber(-0.4, 0.4),
				1.6 + layer * 2.6,
				(row - 2) * gap + rng:NextNumber(-0.4, 0.4)
			)
		table.insert(out, CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	end
	return out
end

-- (The yard's bounds, for the client's area: Session publishes them.)
Base.YARD = YARD
Base.TOP = TOP

function Base.root(): Folder?
	return root
end

-- The three parked cars' spots (the list itself, for Career/BaseCars to keep): what stands on each
-- (CreatorStore.Cars.<kind>), where (its tyres on cf, its nose along cf's look), and the scenery
-- built there (nil once a live car has taken its place).
function Base.parkedCars(): { { kind: string, cf: CFrame, model: Model? } }
	return parked
end

-- The shop computer's screen (its Front face looks at whoever's using it).
function Base.screen(): BasePart?
	return screenPart
end

-- The stool at the workbench (a Seat: Session sits whoever uses the computer on it).
function Base.stool(): Seat?
	return stoolSeat
end

-- Where you stand when you get up off the stool: behind it in the aisle, facing the bench.
function Base.offStool(): CFrame?
	if not truck then
		return nil
	end
	local at = truck:GetPivot()
	return at * CFrame.new(PC_X, FLOOR + 3.1, benchFront + 3)
end

-- A spot on the truck's floor beside the stool, wherever the truck is: where a buy lands when
-- there's no room on you (ctx.benchDrop).
function Base.benchDrop(): CFrame?
	if not truck then
		return nil
	end
	local at = truck:GetPivot()
	return at * CFrame.new(PC_X + 2.6, FLOOR + 0.6, benchFront + 1.4)
end

return Base
