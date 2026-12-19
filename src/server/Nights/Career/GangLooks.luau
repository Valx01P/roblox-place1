-- ModuleScript → Server.Nights.Career.GangLooks
-- What stands on the Block's street (Career/Gang, 2026-12-18: the run-down road the gangsters
-- run): a burn barrel with a fire in it, a couch dragged to the kerb, a tagged sheet of plywood
-- at each end, a line across the road with shoes strung on it, a wreck being stripped beside a
-- house. Career/Gang says where each goes; nothing here decides anything or draws dice of the
-- town's (what varies a piece is Parts.own(cf)).
--   • Every piece is one Model with the attribute PropLook = "build" (the count of plain shapes
--     skips it), nothing invisible in it and no tag on it but the wreck's own.
--   • Nothing stands on the road. What's on the verge collides only where a body would expect
--     it to (the barrel's drum, the couch, the wreck, the posts); every detail is Parts.deco: no
--     collisions, rays, touches or shadow.
--   • The marks on the boards are made up: two words and three bars. No real place's, crew's
--     or maker's name, sign or colours.
--   • A barrel's fire goes out the moment the barrel is loose (a blast): nothing broken glows.
--
--   GangLooks.barrel(parent, cf) -> Model      a burn barrel, its foot on cf
--   GangLooks.couch(parent, cf, rng) -> ()     the game's own sofa, set down on the kerb
--   GangLooks.board(parent, cf, top, bottom) -> Model   a tagged sheet on two stakes, its face cf's -Z
--   GangLooks.shoes(parent, a, b) -> Model     a post at a and at b (on the ground), the line, the shoes
--   GangLooks.wreck(parent, cf) -> Model?      an old car along cf's Z, blocks, a wheel and a jack by it

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Neighborhood.Parts)
local PropLooks = require(script.Parent.Neighborhood.PropLooks)
local Furniture = require(script.Parent.Neighborhood.Furniture)

local M = Parts.M
local T = PropLooks.tools
local at, dark, solid, trim, rod = T.at, T.dark, T.solid, T.trim, T.rod
local deco = Parts.deco

local GangLooks = {}

local RUST = Color3.fromRGB(112, 66, 44)
local SOOT = Color3.fromRGB(28, 26, 26)
local EMBER = Color3.fromRGB(255, 132, 44)
local PLY = Color3.fromRGB(150, 128, 96)
local STAKE = Color3.fromRGB(96, 76, 54)
local PAINT = Color3.fromRGB(232, 228, 214)
local MUSTARD = Color3.fromRGB(214, 168, 52)
local WIRE = Color3.fromRGB(24, 24, 26)
local BLOCK_GREY = Color3.fromRGB(132, 130, 124)

local function piece(name: string, parent: Instance): Model
	local m = Parts.model(name, parent)
	m:SetAttribute("PropLook", "build")
	return m
end

-- A thin cylinder from a to b (world points): a detail.
local function pipe(
	m: Instance,
	a: Vector3,
	b: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material,
	name: string
)
	local dir = (b - a).Unit
	local up = if math.abs(dir.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local c = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.rad(90), 0)
	local p = deco(m, Vector3.new((b - a).Magnitude, d, d), c, color, material, { Name = name })
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- The burn barrel: an oil drum gone to rust, three rolled hoops, a row of punched vents low
-- down, a scorched lip, scrap wood standing out of it, embers under the flames and a warm light.
function GangLooks.barrel(parent: Instance, cf: CFrame): Model
	local m = piece("BurnBarrel", parent)
	local own = Parts.own(cf)
	local h, d = 3.4, 2.3
	local drum = Parts.post(m, cf.Position, h, d, RUST, M.CorrodedMetal, { Name = "Drum" })
	m.PrimaryPart = drum
	for _, y in { 0.12, h * 0.36, h * 0.68, h - 0.1 } do
		rod(m, at(cf, 0, y, 0), d + 0.14, 0.14, "y", dark(RUST, 0.25), M.Metal, "Hoop")
	end
	-- (the vents: dark slots round the foot, the fire's draught)
	for i = 0, 5 do
		local turn = CFrame.Angles(0, i / 6 * math.pi * 2 + 0.3, 0)
		trim(m, cf * turn, 0, 0.62, -(d / 2 + 0.005), 0.34, 0.24, 0.05, SOOT, M.Metal, "Vent")
	end
	-- (soot down from the lip, heavier on one side)
	for i = 0, 3 do
		local turn = CFrame.Angles(0, i * 1.45 + own:NextNumber(0, 0.6), 0)
		local long = own:NextNumber(0.5, 1.1)
		trim(m, cf * turn, 0, h - 0.1 - long / 2, -(d / 2 + 0.01), 0.5, long, 0.04, SOOT, M.Metal, "Scorch")
	end
	-- (the drum's a solid post: its open mouth is a black disc on top, the embers a smaller one on that)
	rod(m, at(cf, 0, h + 0.01, 0), d - 0.16, 0.06, "y", SOOT, M.Slate, "Ash")
	-- (scrap wood, burnt black at the foot)
	for i = 1, 3 do
		local lean = CFrame.Angles(0, i * 2.1 + own:NextNumber(0, 0.5), 0)
			* CFrame.Angles(math.rad(own:NextNumber(9, 20)), 0, 0)
		local long = own:NextNumber(2.2, 3.1)
		local plank = at(cf, 0, h - 0.9, 0) * lean
		trim(m, plank, 0, long / 2, 0, 0.34, long, 0.12, STAKE, M.Wood, "Scrap")
		trim(m, plank, 0, 0.35, 0, 0.36, 0.7, 0.14, SOOT, M.Wood, "Char")
	end
	-- (the lit part: named as every lit lens is, so a day brawl dulls it)
	local embers = rod(m, at(cf, 0, h + 0.05, 0), d - 0.7, 0.08, "y", EMBER, M.Neon, "LightBox")
	local light = Parts.pointLight(embers, 20, 1.5, Color3.fromRGB(255, 150, 70), false)
	light.Name = "BarrelGlow"
	local fire = Instance.new("ParticleEmitter")
	fire.Name = "BarrelFire"
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 196, 96), Color3.fromRGB(255, 84, 24))
	fire.LightEmission = 0.7
	fire.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.1),
		NumberSequenceKeypoint.new(0.5, 0.8),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	fire.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	fire.Lifetime = NumberRange.new(0.5, 0.9)
	fire.Rate = 16
	fire.Speed = NumberRange.new(2.4, 4)
	fire.SpreadAngle = Vector2.new(12, 12)
	fire.EmissionDirection = Enum.NormalId.Right -- (a Cylinder's axis: up, as Parts.post stands it)
	fire.Rotation = NumberRange.new(0, 360)
	fire.RotSpeed = NumberRange.new(-60, 60)
	fire.Parent = embers
	-- (Loose, it's out: a blast's piece never lies there glowing.)
	local function out()
		fire.Enabled = false
		light.Enabled = false
		embers.Material = M.Slate
		embers.Color = SOOT
	end
	drum:GetPropertyChangedSignal("Anchored"):Connect(function()
		if not drum.Anchored then
			out()
		end
	end)
	embers:GetPropertyChangedSignal("Anchored"):Connect(function()
		if not embers.Anchored then
			out()
		end
	end)
	return m
end

-- The couch on the kerb: the house's own kind of sofa (Furniture's, whatever look it wears).
function GangLooks.couch(parent: Instance, cf: CFrame, rng: Random)
	Furniture.builders.sofa(parent, cf, rng, { w = 6 })
end

local function sprayed(board: BasePart, face: Enum.NormalId, top: string, bottom: string)
	local g = Instance.new("SurfaceGui")
	g.Name = "Tag"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 1
	g.MaxDistance = 160
	local big = Instance.new("TextLabel")
	big.Size = UDim2.fromScale(0.94, 0.46)
	big.Position = UDim2.fromScale(0.03, 0.05)
	big.BackgroundTransparency = 1
	big.Font = Enum.Font.PermanentMarker
	big.Text = top
	big.TextScaled = true
	big.TextColor3 = PAINT
	big.Rotation = -3
	big.Parent = g
	local small = Instance.new("TextLabel")
	small.Size = UDim2.fromScale(0.62, 0.3)
	small.Position = UDim2.fromScale(0.05, 0.58)
	small.BackgroundTransparency = 1
	small.Font = Enum.Font.PermanentMarker
	small.Text = bottom
	small.TextScaled = true
	small.TextColor3 = MUSTARD
	small.Rotation = 2
	small.Parent = g
	-- (the crew's mark, made up: three bars, the middle one short)
	for i, wide in { 0.2, 0.12, 0.2 } do
		local bar = Instance.new("Frame")
		bar.Size = UDim2.fromScale(wide, 0.05)
		bar.Position = UDim2.fromScale(0.74, 0.58 + i * 0.085)
		bar.BackgroundColor3 = MUSTARD
		bar.BorderSizePixel = 0
		bar.Rotation = -4
		bar.Parent = g
	end
	g.Parent = board
end

-- A tagged sheet of plywood nailed to two stakes: `cf` on the ground, its face (-Z) the way it's
-- read from. Sprayed on both faces, with runs of paint under the letters.
function GangLooks.board(parent: Instance, cf: CFrame, top: string, bottom: string): Model
	local m = piece("TaggedBoard", parent)
	local own = Parts.own(cf)
	local w, h = 5.2, 3.2
	local tilt = CFrame.Angles(math.rad(own:NextNumber(-5, -2)), 0, math.rad(own:NextNumber(-3, 3)))
	local sheet = at(cf, 0, 1.1 + h / 2, 0) * tilt
	local board = solid(m, sheet, 0, 0, 0, w, h, 0.14, PLY, M.WoodPlanks, "Sheet")
	board.CanCollide = false
	m.PrimaryPart = board
	for _, x in { -(w / 2 - 0.6), w / 2 - 0.6 } do
		trim(m, cf, x, 2.3, 0.16, 0.22, 4.9, 0.16, STAKE, M.Wood, "Stake")
		trim(
			m,
			at(cf, x, -0.12, 0.16) * CFrame.Angles(0, 0, math.rad(45)),
			0,
			0,
			0,
			0.16,
			0.16,
			0.15,
			STAKE,
			M.Wood,
			"Point"
		)
		for _, y in { -h / 2 + 0.3, h / 2 - 0.3 } do
			rod(m, at(sheet, x, y, -0.08), 0.12, 0.04, "z", dark(BLOCK_GREY, 0.4), M.Metal, "Nail")
		end
	end
	-- (a split corner and a patch: an old sheet)
	trim(m, sheet, w / 2 - 0.5, -h / 2 + 0.45, -0.075, 0.9, 0.8, 0.02, dark(PLY, 0.18), M.WoodPlanks, "Patch")
	trim(m, sheet, 0, h / 2 + 0.03, 0, w + 0.06, 0.06, 0.18, dark(PLY, 0.3), M.Wood, "Edge")
	for _, x in { -1.6, -0.5, 0.9, 1.9 } do
		local long = own:NextNumber(0.25, 0.7)
		trim(m, sheet, x, 0.12 - long / 2, -0.074, 0.05, long, 0.01, PAINT, M.SmoothPlastic, "Run")
	end
	sprayed(board, Enum.NormalId.Front, top, bottom)
	sprayed(board, Enum.NormalId.Back, top, bottom)
	return m
end

-- One shoe hung by its lace, its toe down: a sole, an upper, a toe cap, a heel tab.
local function shoe(m: Instance, top: Vector3, long: number, turn: number, color: Color3)
	pipe(m, top, top - Vector3.new(0, long, 0), 0.04, PAINT, M.Fabric, "Lace")
	local f = CFrame.new(top - Vector3.new(0, long + 0.42, 0))
		* CFrame.Angles(0, turn, 0)
		* CFrame.Angles(math.rad(74), 0, 0)
	trim(m, f, 0, -0.14, 0, 0.36, 0.1, 0.92, PAINT, M.SmoothPlastic, "Sole")
	trim(m, f, 0, 0.04, 0.08, 0.34, 0.28, 0.7, color, M.Fabric, "Upper")
	trim(m, f, 0, -0.02, -0.34, 0.34, 0.16, 0.22, dark(color, 0.3), M.SmoothPlastic, "Toe")
	trim(m, f, 0, 0.2, 0.38, 0.3, 0.2, 0.12, dark(color, 0.2), M.Fabric, "Heel")
	trim(m, f, 0, 0.19, 0.02, 0.2, 0.03, 0.36, PAINT, M.Fabric, "Laces")
end

-- A line across the street between two leaning posts, and two pairs of shoes thrown over it.
-- `a` and `b`: the posts' feet, on the ground either side of the road.
function GangLooks.shoes(parent: Instance, a: Vector3, b: Vector3): Model
	local m = piece("ShoeLine", parent)
	local own = Parts.own(CFrame.new(a))
	local tall = 17
	local tops: { Vector3 } = {}
	for i, foot in { a, b } do
		local away = (foot - (if i == 1 then b else a)) * Vector3.new(1, 0, 1)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		local top = foot + Vector3.new(0, tall, 0) + away * 0.5 -- (leaning back a little from the pull)
		local post = pipe(m, foot - Vector3.new(0, 0.6, 0), top, 0.62, STAKE, M.Wood, "Post")
		post.CanCollide = true
		post.CanQuery = true
		if i == 1 then
			m.PrimaryPart = post
		end
		local head = CFrame.lookAt(top, top + away)
		trim(m, head, 0, -0.9, 0, 2.6, 0.26, 0.3, dark(STAKE, 0.15), M.Wood, "Arm")
		for _, x in { -1, 1 } do
			rod(m, at(head, x, -0.62, 0), 0.26, 0.34, "y", Color3.fromRGB(96, 124, 118), M.Glass, "Insulator")
		end
		rod(m, at(head, 0, 0.06, 0), 0.7, 0.1, "y", dark(BLOCK_GREY, 0.3), M.Metal, "Cap")
		rod(m, CFrame.new(foot + Vector3.new(0, 0.12, 0)), 1.2, 0.24, "y", BLOCK_GREY, M.Concrete, "Footing")
		table.insert(tops, top - Vector3.new(0, 0.9, 0))
	end
	-- (the line: eight straight runs along a sag)
	local n, sag = 8, 2.6
	local function along(k: number): Vector3
		local p = tops[1]:Lerp(tops[2], k)
		return p - Vector3.new(0, sag * 4 * k * (1 - k), 0)
	end
	for i = 1, n do
		pipe(m, along((i - 1) / n), along(i / n), 0.07, WIRE, M.Metal, "Line")
	end
	local across = (tops[2] - tops[1]) * Vector3.new(1, 0, 1)
	local turn = math.atan2(-across.X, -across.Z)
	local colors = { Color3.fromRGB(196, 190, 176), Color3.fromRGB(62, 84, 70) }
	for i, k in { 0.38, 0.61 } do
		local hang = along(k)
		local step = across.Unit * 0.22
		shoe(m, hang - step, own:NextNumber(0.7, 1.0), turn + own:NextNumber(-0.5, 0.5), colors[i])
		shoe(m, hang + step, own:NextNumber(1.1, 1.5), turn + own:NextNumber(-0.5, 0.5), colors[i])
		pipe(m, hang - step * 1.3, hang + step * 1.3, 0.12, PAINT, M.Fabric, "Knot")
	end
	return m
end

-- A wreck beside a house: the town's own old car (shot up and blown as the others are, Career/
-- Wrecks), cinder blocks stacked by its wing, a wheel lying by it and a jack left by the sill.
function GangLooks.wreck(parent: Instance, cf: CFrame): Model?
	local car = Parts.store("OldCar", parent, cf, 5.2)
	if not car then
		return nil
	end
	local _, size = car:GetBoundingBox()
	if size.X > size.Z then
		car:Destroy()
		car = Parts.store("OldCar", parent, cf * CFrame.Angles(0, math.pi / 2, 0), 5.2)
		if not car then
			return nil
		end
	end
	Parts.settle(car)
	CollectionService:AddTag(car, "SteerAround") -- (creatures walk round it: server/Steer)
	CollectionService:AddTag(car, "CareerOldCar") -- (Career/Wrecks' old cars)
	local box, s = car:GetBoundingBox()
	local floor = CFrame.new(box.Position.X, box.Position.Y - s.Y / 2, box.Position.Z) * cf.Rotation
	local m = piece("WreckBlocks", parent)
	-- (cinder blocks stacked by the front wing, two and two, the top pair turned)
	for k, z in { -(s.Z / 2 - 2.2), -(s.Z / 2 - 4) } do
		for i = 0, if k == 1 then 1 else 0 do
			local turn = CFrame.Angles(0, if i == 0 then 0 else math.rad(90), 0)
			local blockCF = at(floor, -(s.X / 2 + 1.1), 0.33 + i * 0.66, z) * turn
			local body = solid(m, blockCF, 0, 0, 0, 1.3, 0.66, 0.66, BLOCK_GREY, M.Concrete, "CinderBlock")
			m.PrimaryPart = m.PrimaryPart or body
			for _, hx in { -0.32, 0.32 } do
				trim(m, blockCF, hx, 0, 0, 0.4, 0.68, 0.36, dark(BLOCK_GREY, 0.45), M.Concrete, "Core")
			end
		end
	end
	-- (the wheel that came off, flat on the grass, and its nuts in the hub cap beside it)
	local wheel = at(floor, s.X / 2 + 2.1, 0.36, -(s.Z / 2 - 3.4))
	rod(m, wheel, 2.5, 0.72, "y", SOOT, M.Rubber, "Tyre")
	rod(m, at(wheel, 0, 0.2, 0), 1.4, 0.4, "y", Color3.fromRGB(118, 120, 124), M.Metal, "Rim")
	rod(m, at(wheel, 0, 0.42, 0), 0.5, 0.06, "y", dark(BLOCK_GREY, 0.5), M.Metal, "Hub")
	local cap = at(floor, s.X / 2 + 3.6, 0.05, -(s.Z / 2 - 1.8))
	rod(m, cap, 1.3, 0.1, "y", Color3.fromRGB(150, 152, 156), M.Metal, "HubCap")
	for i = 0, 3 do
		local a = i * 1.57 + 0.4
		rod(m, at(cap, math.cos(a) * 0.3, 0.1, math.sin(a) * 0.3), 0.14, 0.12, "y", RUST, M.Metal, "Nut")
	end
	-- (a scissor jack, wound right down)
	local jack = at(floor, s.X / 2 + 0.5, 0, -(s.Z / 2 - 4.6))
	trim(m, jack, 0, 0.06, 0, 0.5, 0.12, 1.2, Color3.fromRGB(150, 44, 38), M.Metal, "JackBase")
	trim(m, jack, 0, 0.26, 0, 0.3, 0.12, 0.9, Color3.fromRGB(150, 44, 38), M.Metal, "JackTop")
	rod(m, at(jack, 0, 0.16, 0), 0.08, 1.5, "z", dark(BLOCK_GREY, 0.4), M.Metal, "JackScrew")
	return car
end

return GangLooks
