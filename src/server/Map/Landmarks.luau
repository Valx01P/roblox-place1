-- ModuleScript → Server.Map.Landmarks
-- The places worth walking to in Night 1's woods. Each one is a clearing with something to
-- find (containers the round fills at random, a note to read) and a reason to go there.
--
--   Shed · Campsite · Bus yard · Well · Graveyard   (the old five, rebuilt on the real ground)
--   Playground   an abandoned park in the south-west; the swings still move
--   Cabin        the groundskeeper's burned-out cabin; his keys are in the cellar
--   Tower        a ranger's fire tower with a dim red beacon, climbable
--   Blind        a hunter's blind on stilts, climbable
--   Shrine       a dead tree hung with dolls across the creek; candles that someone lights
--   Bridge       the footbridge over the creek
--
-- Everything stands on the terrain (raycast per piece) so nothing floats. Builders record
-- anchors in `out` for the night's gameplay code (Server.Nights.Night1):
--   out.Containers  { part, label, landmark, time?, lid?, lidOpen? }
--   out.Notes       { part, id, landmark }
--   out.Spots       named CFrames (kid nests, triggers) + out.Hatch (the cabin's cellar hatch)

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local Nature = require(script.Parent.Nature)

local Landmarks = {}

local WOOD = Color3.fromRGB(78, 58, 40)
local DARK_WOOD = Color3.fromRGB(52, 40, 30)
local CHAR = Color3.fromRGB(30, 26, 23)
local STONE = Color3.fromRGB(80, 80, 78)
local RUST = Color3.fromRGB(104, 50, 36)
local IRON = Color3.fromRGB(34, 33, 32)
local PAPER = Color3.fromRGB(170, 162, 138) -- (a shade down: in a flashlight's spot it read as a lamp)
local DEAD_BARK = Color3.fromRGB(86, 82, 76)
local CANDLE = Color3.fromRGB(206, 198, 176)

local SMOOTH = Enum.Material.SmoothPlastic

local out: { [string]: any } = { Containers = {}, Notes = {}, Spots = {} }
local current = ""

local function groundY(x: number, z: number): number
	return Nature.surfaceY(x, z, 200) or 2
end

-- A world frame standing on the terrain at (x, z), turned `yaw` radians.
local function floorAt(x: number, z: number, yaw: number?): CFrame
	return CFrame.new(x, groundY(x, z), z) * CFrame.Angles(0, yaw or 0, 0)
end

-- Landmark-local (lx, lz) dropped onto the terrain there (keeps the landmark's yaw).
local function on(base: CFrame, lx: number, lz: number, yawDeg: number?): CFrame
	local p = base:PointToWorldSpace(Vector3.new(lx, 0, lz))
	local _, yaw, _ = base:ToEulerAnglesYXZ()
	return CFrame.new(p.X, groundY(p.X, p.Z), p.Z) * CFrame.Angles(0, yaw + math.rad(yawDeg or 0), 0)
end

local function part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Build.part({ Size = size, CFrame = cf, Color = color, Material = material or SMOOTH })
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- Small dressing: never collides, never blocks a ray or a path.
local function deco(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = part(parent, size, cf, color, material, props)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	if not (props and props.CastShadow) then
		p.CastShadow = false
	end
	return p
end

local function cyl(
	parent: Instance,
	a: Vector3,
	b: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Nature.limb(parent, a, b, d, color, props)
	p.Material = material or Enum.Material.Wood
	return p
end

-- An upright cylinder (Roblox cylinders run along X): `cf` is the bottom centre.
local function drum(
	parent: Instance,
	cf: CFrame,
	h: number,
	d: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	return part(
		parent,
		Vector3.new(h, d, d),
		cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		props
	)
end

local function container(p: BasePart, label: string, opts: { [string]: any }?): BasePart
	local entry = { part = p, label = label, landmark = current }
	for k, v in opts or {} do
		entry[k] = v
	end
	table.insert(out.Containers, entry)
	return p
end

-- A readable note. `cf` is its centre; lying flat when `flat`, else facing along -Z.
local function note(parent: Instance, cf: CFrame, id: string, flat: boolean?): BasePart
	local size = if flat then Vector3.new(1.1, 0.08, 1.4) else Vector3.new(1.1, 1.4, 0.08)
	local p = part(parent, size, cf, PAPER, SMOOTH, { Name = "Note", CanCollide = false, CastShadow = false })
	table.insert(out.Notes, { part = p, id = id, landmark = current })
	return p
end

-- Candle standing on the ground at world (x, z). Returns the flame.
local function candle(parent: Instance, x: number, z: number, h: number, lit: boolean, light: boolean?): BasePart
	local y = groundY(x, z) - 0.05
	drum(parent, CFrame.new(x, y, z), h, 0.3, CANDLE, SMOOTH, { CanCollide = false, CastShadow = false })
	local flame = deco(
		parent,
		Vector3.new(0.1, 0.22, 0.1),
		CFrame.new(x, y + h + 0.1, z),
		if lit then Color3.fromRGB(255, 182, 92) else Color3.fromRGB(40, 36, 30),
		if lit then Enum.Material.Neon else SMOOTH,
		{ Name = if lit then "CandleFlame" else "Wick" }
	)
	if lit and light then
		local l = Build.new("PointLight", {
			Color = Color3.fromRGB(255, 160, 80),
			Range = 10,
			Brightness = 0.85,
			Shadows = false,
			Parent = flame,
		})
		l:SetAttribute("Flicker", 0.32)
		CollectionService:AddTag(l, "FlameLight")
	end
	return flame
end

-- A chest / footlocker with a hinged lid. `cf` is the bottom centre. Returns body, lid, lidOpen.
local function chest(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	d: number,
	color: Color3,
	material: Enum.Material?
): (BasePart, BasePart, CFrame)
	local body = part(parent, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), color, material or Enum.Material.Wood)
	body.Name = "Chest"
	local lidCf = cf * CFrame.new(0, h + 0.12, 0)
	local lid =
		part(parent, Vector3.new(w + 0.1, 0.25, d + 0.1), lidCf, color:Lerp(Color3.new(), 0.25), Enum.Material.Wood)
	lid.Name = "Lid"
	for _, x in { -w * 0.3, w * 0.3 } do
		deco(parent, Vector3.new(0.18, h + 0.1, d + 0.06), cf * CFrame.new(x, h / 2, 0), IRON, Enum.Material.Metal)
	end
	-- Opens about the back edge.
	local hinge = cf * CFrame.new(0, h + 0.12, d / 2)
	local open = hinge * CFrame.Angles(math.rad(-105), 0, 0) * hinge:ToObjectSpace(lidCf)
	return body, lid, open
end

-- A metal toolbox standing on `cf` (bottom centre).
local function toolbox(parent: Instance, cf: CFrame, color: Color3?): BasePart
	local body = part(
		parent,
		Vector3.new(2, 0.9, 0.9),
		cf * CFrame.new(0, 0.45, 0),
		color or Color3.fromRGB(128, 30, 26),
		Enum.Material.Metal,
		{ Name = "Toolbox" }
	)
	deco(parent, Vector3.new(1.2, 0.14, 0.14), cf * CFrame.new(0, 0.96, 0), IRON, Enum.Material.Metal)
	return body
end

local function lantern(parent: Instance, cf: CFrame, range: number?)
	return Nature.lantern(parent, cf * CFrame.new(0, -0.03, 0), Color3.fromRGB(255, 166, 82), range or 22)
end

-- A grubby little doll hanging by a string from `at` (a point inside a branch).
local function hangingDoll(parent: Instance, at: Vector3, drop: number, rng: Random)
	local headY = at.Y - drop
	cyl(parent, at, Vector3.new(at.X, headY + 0.2, at.Z), 0.06, Color3.fromRGB(70, 66, 60), Enum.Material.Fabric, {
		Name = "String",
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	local cloth = ({
		Color3.fromRGB(120, 70, 70),
		Color3.fromRGB(80, 90, 110),
		Color3.fromRGB(150, 140, 110),
		Color3.fromRGB(90, 110, 80),
	})[rng:NextInteger(1, 4)]
	local turn = CFrame.Angles(0, rng:NextNumber() * math.pi * 2, math.rad(rng:NextNumber(-12, 12)))
	local head = CFrame.new(at.X, headY, at.Z) * turn
	deco(parent, Vector3.new(0.55, 0.55, 0.55), head, Color3.fromRGB(200, 186, 168), SMOOTH, {
		Shape = Enum.PartType.Ball,
		Name = "DollHead",
	})
	deco(parent, Vector3.new(0.6, 0.85, 0.35), head * CFrame.new(0, -0.68, 0), cloth, Enum.Material.Fabric)
	for _, s in { -1, 1 } do
		deco(
			parent,
			Vector3.new(0.16, 0.6, 0.16),
			head * CFrame.new(s * 0.36, -0.75, 0) * CFrame.Angles(0, 0, s * 0.25),
			cloth,
			Enum.Material.Fabric
		)
		deco(
			parent,
			Vector3.new(0.18, 0.55, 0.18),
			head * CFrame.new(s * 0.14, -1.35, 0),
			Color3.fromRGB(180, 168, 150),
			Enum.Material.Fabric
		)
	end
end

-- Landmark builders -------------------------------------------------------------------------
-- Each gets (model, base CFrame on the ground, rng). Local +Y is up from the ground.

local B = {}

function B.Shed(m: Model, base: CFrame, _rng: Random)
	local function w(x, y, z, sx, sy, sz)
		return part(m, Vector3.new(sx, sy, sz), base * CFrame.new(x, y, z), WOOD, Enum.Material.WoodPlanks)
	end
	w(0, 4.7, 6, 14, 10.4, 0.6)
	w(-7, 4.7, 0, 0.6, 10.4, 12.6)
	w(7, 4.7, 0, 0.6, 10.4, 12.6)
	w(-4.5, 4.7, -6, 5, 10.4, 0.6)
	w(4.5, 4.7, -6, 5, 10.4, 0.6)
	w(0, 8.45, -6, 4, 2.9, 0.6)
	part(
		m,
		Vector3.new(15.6, 0.5, 13.6),
		base * CFrame.new(0, 10.1, 0),
		Color3.fromRGB(50, 40, 34),
		Enum.Material.CorrodedMetal
	)
	local sign =
		part(m, Vector3.new(6, 1.2, 0.2), base * CFrame.new(0, 10.6 - 1.2, -6.35), DARK_WOOD, Enum.Material.Wood)
	Build.label(sign, "GROUNDS - KEEP OUT", { Face = Enum.NormalId.Front, TextColor3 = Color3.fromRGB(170, 160, 140) })
	local bench =
		part(m, Vector3.new(8, 3, 3), base * CFrame.new(0, 1.3, 4.2), Color3.fromRGB(60, 44, 30), Enum.Material.Wood)
	container(bench, "Workbench drawers")
	container(toolbox(m, base * CFrame.new(-2.4, 2.8, 4.2)), "Toolbox")
	lantern(m, base * CFrame.new(2.6, 2.8, 4.4), 24)
	local cab = part(
		m,
		Vector3.new(2.4, 6.2, 1.8),
		base * CFrame.new(-5.2, 2.9, 3.6),
		Color3.fromRGB(66, 74, 70),
		Enum.Material.Metal
	)
	container(cab, "Metal cabinet", { time = 1.8 })
	-- Shelf on the left wall with old paint tins.
	part(m, Vector3.new(0.8, 0.2, 8), base * CFrame.new(-6.3, 5.5, -0.5), DARK_WOOD, Enum.Material.Wood)
	for i = 0, 3 do
		drum(
			m,
			base * CFrame.new(-6.3, 5.6, -3.5 + i * 2),
			0.9,
			0.7,
			Color3.fromRGB(90 + i * 12, 80, 60),
			Enum.Material.Metal,
			{ CanCollide = false }
		)
	end
	-- A rake leaning on the front wall.
	cyl(m, (base * CFrame.new(5.5, -0.2, -7.6)).Position, (base * CFrame.new(5.2, 6.5, -6.4)).Position, 0.18, WOOD)
end

function B.Campsite(m: Model, base: CFrame, rng: Random)
	-- An A-frame tent (WedgeParts are tall on their +Z face: turn that face inward).
	for _, s in { 1, -1 } do
		local wedge = Build.new("WedgePart", {
			Size = Vector3.new(8, 5, 4),
			CFrame = base * CFrame.new(s * 2, 2.2, 6) * CFrame.Angles(0, -s * math.pi / 2, 0),
			Color = Color3.fromRGB(60, 80, 50),
			Material = Enum.Material.Fabric,
		})
		wedge.Parent = m
	end
	-- Fire ring, charred logs and embers.
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local c = on(base, math.cos(a) * 3, math.sin(a) * 3, math.deg(a))
		part(
			m,
			Vector3.new(1.4, 1.0, 1.2),
			c * CFrame.new(0, 0.3, 0) * CFrame.Angles(rng:NextNumber() * 0.3, 0, rng:NextNumber() * 0.3),
			Color3.fromRGB(62, 62, 60),
			Enum.Material.Slate
		)
	end
	local gy = base.Position.Y
	local centre = base.Position
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + 0.4
		cyl(
			m,
			Vector3.new(centre.X + math.cos(a) * 1.9, gy + 0.25, centre.Z + math.sin(a) * 1.9),
			Vector3.new(centre.X + math.cos(a) * 0.2, gy + 0.55, centre.Z + math.sin(a) * 0.2),
			0.55,
			Color3.fromRGB(26, 22, 20),
			Enum.Material.Slate,
			{ CanCollide = false }
		)
	end
	local embers = deco(
		m,
		Vector3.new(0.3, 2.6, 2.6),
		CFrame.new(centre + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(190, 62, 18),
		Enum.Material.Neon,
		{ Name = "Embers", Shape = Enum.PartType.Cylinder, Transparency = 0.15 }
	)
	local glow = Build.new("PointLight", {
		Name = "EmberGlow",
		Color = Color3.fromRGB(255, 104, 38),
		Range = 15,
		Brightness = 0.9,
		Shadows = false,
		Parent = embers,
	})
	glow:SetAttribute("Flicker", 0.45)
	CollectionService:AddTag(glow, "FlameLight")
	Build.new(
		"Smoke",
		{ Opacity = 0.04, RiseVelocity = 2, Size = 2, Color = Color3.fromRGB(70, 70, 70), Parent = embers }
	)
	-- Log seats round the fire.
	local seats = {}
	for _, a in { 0.3, 2.2, 4.1 } do
		local c = on(base, math.cos(a) * 8, math.sin(a) * 8)
		local log = part(
			m,
			Vector3.new(6, 1.6, 1.6),
			CFrame.new(c.Position + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, -a + math.pi / 2, 0),
			WOOD,
			Enum.Material.Wood,
			{ Shape = Enum.PartType.Cylinder }
		)
		table.insert(seats, log)
	end
	-- The camper's note, left on a log.
	note(m, CFrame.new(seats[1].Position + Vector3.new(0, 0.82, 0)) * CFrame.Angles(0, 0.4, 0), "camper", true)
	-- A stump with a lantern on it.
	local stump = on(base, -6, -4)
	drum(m, stump * CFrame.new(0, -0.3, 0), 1.9, 1.5, Color3.fromRGB(70, 54, 38), Enum.Material.Wood)
	lantern(m, stump * CFrame.new(0, 1.6, 0), 22)
	-- A duffel bag dumped by the tent.
	local bag = part(
		m,
		Vector3.new(2.6, 1.1, 1.2),
		on(base, 4.6, 2.5, 20) * CFrame.new(0, 0.5, 0),
		Color3.fromRGB(46, 56, 40),
		Enum.Material.Fabric
	)
	container(bag, "Duffel bag")
end

local function bus(m: Model, cf: CFrame, glass: boolean): BasePart
	local yellow = Color3.fromRGB(150, 110, 20)
	local body = part(m, Vector3.new(9, 8, 30), cf * CFrame.new(0, 5, 0), yellow, Enum.Material.CorrodedMetal)
	body.Name = "BusBody"
	if glass then
		part(m, Vector3.new(9.1, 2.2, 26), cf * CFrame.new(0, 6.5, 1), Color3.fromRGB(20, 24, 28), Enum.Material.Glass)
	else
		part(m, Vector3.new(9.1, 2.2, 26), cf * CFrame.new(0, 6.5, 1), Color3.fromRGB(14, 14, 16), SMOOTH)
	end
	part(m, Vector3.new(8.8, 4, 5), cf * CFrame.new(0, 3, -17), yellow, Enum.Material.CorrodedMetal)
	for _, wx in { -4.5, 4.5 } do
		for _, wz in { -12, 10 } do
			part(
				m,
				Vector3.new(1.2, 3.4, 3.4),
				cf * CFrame.new(wx, 1.4, wz),
				Color3.fromRGB(20, 20, 20),
				Enum.Material.Rubber,
				{
					Shape = Enum.PartType.Cylinder,
				}
			)
		end
	end
	return body
end

function B.Bus(m: Model, base: CFrame, _rng: Random)
	-- The old bus, sunk on its flat tyres and leaning.
	local cf = base * CFrame.new(0, -0.45, 0) * CFrame.Angles(0, 0, math.rad(6))
	bus(m, cf, true)
	local stop = part(m, Vector3.new(0.2, 2, 2), cf * CFrame.new(-4.6, 5, -1.5), Color3.fromRGB(150, 20, 20))
	Build.label(stop, "STOP", { Face = Enum.NormalId.Left, Font = Enum.Font.GothamBlack })
	local hazard = part(
		m,
		Vector3.new(0.8, 0.8, 0.2),
		cf * CFrame.new(3, 8.5, -15.05),
		Color3.fromRGB(255, 90, 0),
		Enum.Material.Neon,
		{
			Name = "Hazard",
			CastShadow = false,
		}
	)
	Build.new("PointLight", { Color = Color3.fromRGB(255, 100, 0), Range = 18, Brightness = 1, Parent = hazard })
	CollectionService:AddTag(hazard, "Blinker")
	-- The door's jammed half open, down on the low side: you search the seats from it. (It used to
	-- be an invisible spot inside the body, so there was nothing to see and nothing to aim at.)
	local doorway =
		part(m, Vector3.new(0.1, 5, 2.6), cf * CFrame.new(-4.58, 3.5, -7.6), Color3.fromRGB(12, 12, 14), SMOOTH, {
			Name = "BusDoor",
		})
	container(doorway, "Bus seats", { time = 2 })
	-- One folding leaf pushed back against the side, its glass long gone dark.
	part(
		m,
		Vector3.new(0.12, 4.8, 1.25),
		cf * CFrame.new(-4.66, 3.5, -9.55),
		Color3.fromRGB(150, 110, 20),
		Enum.Material.CorrodedMetal,
		{
			Name = "DoorLeaf",
			CanCollide = false,
		}
	)
	deco(
		m,
		Vector3.new(0.14, 2.6, 0.85),
		cf * CFrame.new(-4.67, 4.4, -9.55),
		Color3.fromRGB(20, 24, 28),
		Enum.Material.Glass
	)
	out.Spots.BusDoor = cf * CFrame.new(-6.4, 1.6, -7.6)
	-- (The lunchbox and the newspaper lie away from the door, so its prompt is the one you get there.)
	local lunch = part(
		m,
		Vector3.new(1.3, 0.9, 0.6),
		on(base, -6.4, 11.5, 30) * CFrame.new(0, 0.42, 0),
		Color3.fromRGB(150, 40, 36),
		Enum.Material.Metal
	)
	container(lunch, "Lunchbox", { time = 1 })
	note(m, on(base, -3, -21.5, 70) * CFrame.new(0, 0.03, 0), "gazette", true)
	-- A second bus lying on its side.
	local side = on(base, 17, 17, 70) * CFrame.new(0, 4.1, 0) * CFrame.Angles(0, 0, math.rad(90))
	bus(m, side * CFrame.new(0, -5, 0), false)
	-- A third, stripped to its chassis.
	local strip = on(base, -16, 21, -20)
	for _, x in { -2.5, 2.5 } do
		part(m, Vector3.new(0.6, 0.8, 26), strip * CFrame.new(x, 1.6, 0), RUST, Enum.Material.CorrodedMetal)
	end
	for _, wx in { -3.2, 3.2 } do
		for _, wz in { -9, 9 } do
			part(
				m,
				Vector3.new(1.2, 3.4, 3.4),
				strip * CFrame.new(wx, 1.3, wz),
				Color3.fromRGB(22, 22, 22),
				Enum.Material.Rubber,
				{
					Shape = Enum.PartType.Cylinder,
				}
			)
		end
	end
	part(
		m,
		Vector3.new(8, 5, 6),
		strip * CFrame.new(0, 4.2, -13),
		Color3.fromRGB(130, 96, 22),
		Enum.Material.CorrodedMetal
	)
	-- The axle housing, bolted across both rails.
	part(m, Vector3.new(5.6, 1.4, 3), strip * CFrame.new(0, 2.5, -7), IRON, Enum.Material.CorrodedMetal)
	local box = part(
		m,
		Vector3.new(1.8, 1.4, 1.4),
		on(base, -10, 1, 12) * CFrame.new(0, 0.62, 0),
		Color3.fromRGB(120, 96, 64),
		Enum.Material.Cardboard
	)
	Build.label(box, "LOST PROPERTY", { Face = Enum.NormalId.Front, TextColor3 = Color3.fromRGB(40, 30, 20) })
	container(box, "Lost property box")
end

function B.Well(m: Model, base: CFrame, _rng: Random)
	drum(m, base * CFrame.new(0, -0.2, 0), 3.4, 8, STONE, Enum.Material.Cobblestone)
	drum(m, base * CFrame.new(0, 2.9, 0), 0.2, 6.4, Color3.fromRGB(5, 5, 6))
	for _, x in { -3.6, 3.6 } do
		part(m, Vector3.new(0.6, 9, 0.6), base * CFrame.new(x, 4, 0), WOOD, Enum.Material.Wood)
	end
	part(m, Vector3.new(8.4, 0.5, 0.5), base * CFrame.new(0, 8.25, 0), DARK_WOOD, Enum.Material.Wood)
	for _, s in { -1, 1 } do
		part(
			m,
			Vector3.new(9, 0.4, 3.4),
			base * CFrame.new(0, 8.01, s * 0.7) * CFrame.Angles(s * math.rad(35), 0, 0),
			Color3.fromRGB(56, 40, 30),
			Enum.Material.WoodPlanks
		)
	end
	-- Windlass, crank and rope down into the dark.
	cyl(m, (base * CFrame.new(-4.1, 6.2, 0)).Position, (base * CFrame.new(4.4, 6.2, 0)).Position, 0.4, DARK_WOOD)
	cyl(
		m,
		(base * CFrame.new(4.3, 6.2, 0)).Position,
		(base * CFrame.new(4.3, 5.0, 0.7)).Position,
		0.18,
		IRON,
		Enum.Material.Metal
	)
	cyl(
		m,
		(base * CFrame.new(0, 6.2, 0)).Position,
		(base * CFrame.new(0, 2.95, 0)).Position,
		0.1,
		Color3.fromRGB(110, 96, 70),
		Enum.Material.Fabric,
		{
			CanCollide = false,
		}
	)
	local bucket =
		drum(m, base * CFrame.new(0, 3.2, 3.55), 1.3, 1.2, Color3.fromRGB(80, 70, 56), Enum.Material.WoodPlanks)
	container(bucket, "Bucket", { time = 1.2 })
	lantern(m, on(base, 4.8, 3.2), 22)
	out.Spots.WellMouth = base * CFrame.new(0, 3.6, 0)
end

function B.Graveyard(m: Model, base: CFrame, rng: Random)
	local tombs = 0
	local tries = 0
	while tombs < 16 and tries < 80 do
		tries += 1
		local x, z = rng:NextNumber(-16, 16), rng:NextNumber(-11, 11)
		-- Keep the gate path and the crypt clear.
		if (math.abs(x) < 3 and z < 0) or (x < -7 and z > 2) then
			continue
		end
		tombs += 1
		local h = 2.6 + rng:NextNumber() * 1.6
		local c = on(base, x, z, rng:NextNumber(-10, 10))
			* CFrame.new(0, h / 2 - 0.5, 0)
			* CFrame.Angles(math.rad(rng:NextNumber(-10, 10)), 0, math.rad(rng:NextNumber(-7, 7)))
		if tombs % 5 == 0 then
			part(
				m,
				Vector3.new(0.6, h + 0.6, 0.5),
				c * CFrame.new(0, 0.3, 0),
				Color3.fromRGB(86, 86, 86),
				Enum.Material.Slate
			)
			part(
				m,
				Vector3.new(2.2, 0.55, 0.5),
				c * CFrame.new(0, h * 0.25, 0),
				Color3.fromRGB(86, 86, 86),
				Enum.Material.Slate
			)
		else
			local tomb = part(m, Vector3.new(2.4, h, 0.55), c, Color3.fromRGB(86, 86, 86), Enum.Material.Slate)
			if tombs % 4 == 0 then
				Build.label(
					tomb,
					"R.I.P.",
					{ Face = Enum.NormalId.Front, Font = Enum.Font.Antique, TextColor3 = Color3.fromRGB(40, 40, 40) }
				)
			end
		end
	end
	-- Iron railing: posts with two rails, a gap at the gate.
	local iron = Color3.fromRGB(20, 20, 22)
	for x = -20, 20, 2.5 do
		for _, z in { -14, 14 } do
			if z < 0 and math.abs(x) < 4 then
				continue
			end
			part(m, Vector3.new(0.2, 4, 0.2), on(base, x, z) * CFrame.new(0, 1.7, 0), iron, Enum.Material.Metal)
		end
	end
	for _, y in { 1.0, 3.3 } do
		part(m, Vector3.new(40.2, 0.16, 0.16), base * CFrame.new(0, y, 14), iron, Enum.Material.Metal)
		part(m, Vector3.new(15.2, 0.16, 0.16), base * CFrame.new(-12.5, y, -14), iron, Enum.Material.Metal)
		part(m, Vector3.new(15.2, 0.16, 0.16), base * CFrame.new(12.5, y, -14), iron, Enum.Material.Metal)
	end
	-- A small crypt at the back with an offering box at its door.
	local crypt = base * CFrame.new(-12.5, 0, 8)
	part(m, Vector3.new(7, 6.5, 8), crypt * CFrame.new(0, 2.9, 0), Color3.fromRGB(72, 72, 70), Enum.Material.Slate)
	part(m, Vector3.new(7.8, 0.6, 8.8), crypt * CFrame.new(0, 6.45, 0), Color3.fromRGB(60, 60, 58), Enum.Material.Slate)
	part(m, Vector3.new(2.6, 4.5, 0.2), crypt * CFrame.new(0, 1.95, -4.05), IRON, Enum.Material.CorrodedMetal)
	local plate = part(
		m,
		Vector3.new(4, 0.8, 0.2),
		crypt * CFrame.new(0, 5.2, -4.05),
		Color3.fromRGB(64, 64, 62),
		Enum.Material.Slate
	)
	Build.label(
		plate,
		"AT REST",
		{ Face = Enum.NormalId.Front, Font = Enum.Font.Antique, TextColor3 = Color3.fromRGB(150, 146, 136) }
	)
	local box = part(
		m,
		Vector3.new(1.8, 1.0, 1.1),
		crypt * CFrame.new(0, 0.4, -5.2),
		Color3.fromRGB(96, 94, 90),
		Enum.Material.Slate
	)
	container(box, "Offering box", { time = 1.6, sound = "Rummage" })
	local boxTop = box.Position.Y + 0.5
	for i, dx in { -0.5, 0.45 } do
		local p = box.CFrame * CFrame.new(dx, 0.5, 0)
		drum(
			m,
			CFrame.new(p.X, boxTop - 0.02, p.Z),
			0.5 + i * 0.15,
			0.26,
			CANDLE,
			SMOOTH,
			{ CanCollide = false, CastShadow = false }
		)
	end
	Nature.deadTree(m, base:PointToWorldSpace(Vector3.new(12, -0.4, 6)), rng, 1.2)
	-- Gate lantern on a post, and the memorial plaque.
	part(m, Vector3.new(0.4, 5.5, 0.4), base * CFrame.new(-2.6, 2.25, -14.6), WOOD, Enum.Material.Wood)
	lantern(m, base * CFrame.new(-2.6, 5.0, -14.6), 24)
	part(m, Vector3.new(1.4, 3, 0.6), base * CFrame.new(3, 1.2, -15.4), Color3.fromRGB(78, 78, 76), Enum.Material.Slate)
	note(m, base * CFrame.new(3, 2.1, -15.74), "plaque")
	-- Candles at the foot of a small grave near the gate.
	local c0 = base:PointToWorldSpace(Vector3.new(-7, 0, -6))
	for i, off in { Vector2.new(0, 0), Vector2.new(0.7, 0.3), Vector2.new(-0.5, 0.5), Vector2.new(0.2, -0.6) } do
		candle(m, c0.X + off.X, c0.Z + off.Y, 0.95 - i * 0.15, i ~= 3, i == 1)
	end
end

function B.Playground(m: Model, base: CFrame, _rng: Random)
	local red = Color3.fromRGB(112, 42, 36)
	-- Swing set: two A-frames and a top bar; three swings (the middle one moves).
	local bar = 9.2
	for _, x in { -6.5, 6.5 } do
		for _, z in { -3, 3 } do
			cyl(
				m,
				(on(base, x, z) * CFrame.new(0, -0.4, 0)).Position,
				(base * CFrame.new(x, bar, 0)).Position,
				0.45,
				red,
				Enum.Material.CorrodedMetal
			)
		end
	end
	cyl(
		m,
		(base * CFrame.new(-7.1, bar, 0)).Position,
		(base * CFrame.new(7.1, bar, 0)).Position,
		0.5,
		red,
		Enum.Material.CorrodedMetal
	)
	for i, x in { -3.5, 0, 3.5 } do
		local swing = Build.model(if i == 2 then "Swing" else "SwingStill", m)
		for _, dx in { -0.8, 0.8 } do
			part(
				swing,
				Vector3.new(0.1, 6.3, 0.1),
				base * CFrame.new(x + dx, bar - 3.1, 0),
				Color3.fromRGB(60, 60, 60),
				Enum.Material.Metal,
				{
					CanCollide = false,
				}
			)
		end
		local seat = part(
			swing,
			Vector3.new(2, 0.25, 0.9),
			base * CFrame.new(x, bar - 6.3, 0),
			Color3.fromRGB(30, 30, 30),
			Enum.Material.Rubber
		)
		-- All three rock by themselves (client: Night1 stepPlayground), the middle one hardest and
		-- the others out of step with it, until somebody comes close: then they stop dead.
		swing.PrimaryPart = seat
		swing:SetAttribute("PivotY", bar)
		swing:SetAttribute("Amp", ({ 0.36, 0.55, 0.28 })[i])
		swing:SetAttribute("Phase", ({ 1.9, 0, 4.1 })[i])
		CollectionService:AddTag(swing, "N1Swing")
	end
	-- Merry-go-round, turning by itself (client).
	local mgr = Build.model("MerryGoRound", m)
	local c = on(base, -14, -6)
	cyl(mgr, (c * CFrame.new(0, -0.5, 0)).Position, (c * CFrame.new(0, 1.05, 0)).Position, 1, IRON, Enum.Material.Metal)
	local disc = drum(mgr, c * CFrame.new(0, 0.8, 0), 0.4, 10, Color3.fromRGB(96, 70, 40), Enum.Material.DiamondPlate)
	mgr.PrimaryPart = disc
	for k = 0, 3 do
		local a = k * math.pi / 2
		local rim = (c * CFrame.new(math.cos(a) * 3.8, 1.15, math.sin(a) * 3.8)).Position
		local top = rim + Vector3.new(0, 2.4, 0)
		cyl(mgr, rim, top, 0.2, red, Enum.Material.Metal)
		cyl(mgr, top, (c * CFrame.new(0, 3.55, 0)).Position, 0.2, red, Enum.Material.Metal)
	end
	CollectionService:AddTag(mgr, "N1Spin")
	-- Slide: platform on legs, ladder, chute down to the dirt.
	local s = base * CFrame.new(14, 0, 6)
	part(m, Vector3.new(3.2, 0.4, 3.2), s * CFrame.new(0, 6, 0), red, Enum.Material.CorrodedMetal)
	for _, x in { -1.4, 1.4 } do
		for _, z in { -1.4, 1.4 } do
			part(
				m,
				Vector3.new(0.35, 6.5, 0.35),
				on(base, 14 + x, 6 + z) * CFrame.new(0, 2.75, 0),
				red,
				Enum.Material.CorrodedMetal
			)
		end
		cyl(
			m,
			(s * CFrame.new(x * 0.65, -0.3, 3.4)).Position,
			(s * CFrame.new(x * 0.65, 6, 1.3)).Position,
			0.2,
			red,
			Enum.Material.Metal
		)
	end
	for k = 1, 5 do
		local f = k / 6
		local y = -0.3 + f * 6.3
		local z = 3.4 - f * 2.1
		part(m, Vector3.new(1.85, 0.15, 0.15), s * CFrame.new(0, y, z), red, Enum.Material.Metal)
	end
	local top = (s * CFrame.new(0, 6.05, -1.4)).Position
	local footW = s:PointToWorldSpace(Vector3.new(0, 0, -11))
	local foot = Vector3.new(footW.X, groundY(footW.X, footW.Z) + 0.12, footW.Z)
	local chute = CFrame.lookAt((top + foot) / 2, foot)
	part(m, Vector3.new(2.6, 0.3, (foot - top).Magnitude), chute, Color3.fromRGB(130, 110, 40), Enum.Material.Metal)
	for _, x in { -1.25, 1.25 } do
		part(
			m,
			Vector3.new(0.15, 0.6, (foot - top).Magnitude),
			chute * CFrame.new(x, 0.35, 0),
			Color3.fromRGB(120, 100, 36),
			Enum.Material.Metal,
			{
				CanCollide = false,
			}
		)
	end
	-- Seesaw, one end in the dirt.
	local ss = on(base, -4, -14, 90)
	part(m, Vector3.new(1.2, 1.4, 1.2), ss * CFrame.new(0, 0.6, 0), IRON, Enum.Material.Metal)
	part(
		m,
		Vector3.new(0.9, 0.25, 10),
		ss * CFrame.new(0, 1.42, 0) * CFrame.Angles(math.rad(16), 0, 0),
		Color3.fromRGB(90, 70, 46),
		Enum.Material.Wood
	)
	-- Sandbox with something half buried in it.
	local sb = on(base, 6, -10, 8)
	for _, e in { { 0, 3.85, 8, 0.5 }, { 0, -3.85, 8, 0.5 } } do
		part(m, Vector3.new(e[3], 0.8, e[4]), sb * CFrame.new(e[1], 0.3, e[2]), DARK_WOOD, Enum.Material.Wood)
	end
	for _, x in { -3.85, 3.85 } do
		part(m, Vector3.new(0.5, 0.8, 7.2), sb * CFrame.new(x, 0.3, 0), DARK_WOOD, Enum.Material.Wood)
	end
	local sand = part(
		m,
		Vector3.new(7.2, 0.3, 7.2),
		sb * CFrame.new(0, 0.1, 0),
		Color3.fromRGB(120, 110, 86),
		Enum.Material.Sand
	)
	container(sand, "Sandbox", { time = 2.2, sound = "Pickup" })
	deco(m, Vector3.new(0.8, 0.8, 0.8), sb * CFrame.new(1.4, 0.35, 1.2), Color3.fromRGB(198, 184, 166), SMOOTH, {
		Shape = Enum.PartType.Ball,
		Name = "DollHead",
	})
	deco(
		m,
		Vector3.new(0.2, 0.9, 0.2),
		sb * CFrame.new(2.0, 0.55, 1.0) * CFrame.Angles(0, 0, -0.6),
		Color3.fromRGB(188, 174, 156)
	)
	out.Spots.PlaygroundNest = sb * CFrame.new(0, 0.5, 0)
	-- A bench and the lost & found box.
	local bench = on(base, -13, 11, 180)
	part(
		m,
		Vector3.new(5, 0.3, 1.4),
		bench * CFrame.new(0, 1.6, 0),
		Color3.fromRGB(80, 60, 40),
		Enum.Material.WoodPlanks
	)
	for _, x in { -2.1, 2.1 } do
		part(m, Vector3.new(0.3, 1.9, 1.2), bench * CFrame.new(x, 0.6, 0), IRON, Enum.Material.Metal)
	end
	local lf = part(
		m,
		Vector3.new(1.8, 1.4, 1.4),
		on(base, -9.2, 11.4, 15) * CFrame.new(0, 0.62, 0),
		Color3.fromRGB(120, 96, 64),
		Enum.Material.Cardboard
	)
	Build.label(
		lf,
		"LOST & FOUND",
		{ Face = Enum.NormalId.Front, TextColor3 = Color3.fromRGB(40, 30, 20), Font = Enum.Font.PermanentMarker }
	)
	container(lf, "Lost & found box")
	-- The park sign at the trail end, with a child's drawing taped to it.
	local sign = on(base, 22, -16, 90)
	for _, x in { -2.2, 2.2 } do
		part(m, Vector3.new(0.4, 6.5, 0.4), sign * CFrame.new(x, 2.75, 0), WOOD, Enum.Material.Wood)
	end
	local board = part(m, Vector3.new(5, 2, 0.3), sign * CFrame.new(0, 5, 0), DARK_WOOD, Enum.Material.WoodPlanks)
	Build.label(
		board,
		"WILLOW CREEK PARK",
		{ Face = Enum.NormalId.Front, Font = Enum.Font.Antique, TextColor3 = Color3.fromRGB(176, 166, 136) }
	)
	Build.label(
		board,
		"WILLOW CREEK PARK",
		{ Face = Enum.NormalId.Back, Font = Enum.Font.Antique, TextColor3 = Color3.fromRGB(176, 166, 136) }
	)
	-- The drawing's taped to a lower rail between the posts (it used to hang in the air under the
	-- board, touching nothing).
	part(m, Vector3.new(4.6, 1.7, 0.25), sign * CFrame.new(0, 3.05, 0), DARK_WOOD, Enum.Material.WoodPlanks)
	note(m, sign * CFrame.new(0, 3.05, -0.175), "drawing_park")
	out.Spots.Playground = base
end

function B.Cabin(m: Model, base: CFrame, rng: Random)
	local floorC = Color3.fromRGB(42, 36, 31)
	-- Stone footings and a charred plank floor with a cellar hatch in it.
	for _, x in { -7.5, 0, 7.5 } do
		for _, z in { -5.5, 5.5 } do
			part(m, Vector3.new(1, 0.9, 1), on(base, x, z) * CFrame.new(0, 0.15, 0), STONE, Enum.Material.Cobblestone)
		end
	end
	local function slab(x0, x1, z0, z1)
		part(
			m,
			Vector3.new(x1 - x0, 0.5, z1 - z0),
			base * CFrame.new((x0 + x1) / 2, 0.45, (z0 + z1) / 2),
			floorC,
			Enum.Material.WoodPlanks
		)
	end
	slab(-8, 0.8, -6, 6)
	slab(5.2, 8, -6, 6)
	slab(0.8, 5.2, -6, -0.2)
	slab(0.8, 5.2, 4.2, 6)
	-- The cellar: a pit dug under the hatch, a ladder, and a chest at the bottom.
	local pit = base * CFrame.new(3, 0, 2)
	workspace.Terrain:FillBlock(
		CFrame.new(pit.Position + Vector3.new(0, -2, 0)),
		Vector3.new(7, 8, 7),
		Enum.Material.Air
	)
	-- The carve's floor (a raycast would still see the ground from before the carve).
	local floorY = pit.Position.Y - 6
	Build.new("TrussPart", {
		Size = Vector3.new(2, 8, 2),
		CFrame = base * CFrame.new(3, -3.4, 3.2),
		Color = DARK_WOOD,
		Material = Enum.Material.Wood,
		Parent = m,
	})
	local chestCf = CFrame.new(pit.Position.X, floorY - 0.15, pit.Position.Z)
		* (pit - pit.Position)
		* CFrame.new(-0.6, 0, -0.9)
	local body, lid, lidOpen = chest(m, chestCf, 2.6, 1.3, 1.5, Color3.fromRGB(70, 50, 34))
	-- (reach: searchable from the ladder or the hatch's edge, looking down, not only from the
	-- cramped pit floor.)
	container(body, "Cellar chest", { lid = lid, lidOpen = lidOpen, time = 1.6, fixed = "cellar", reach = 10 })
	local hatch = part(
		m,
		Vector3.new(4.4, 0.3, 4.4),
		base * CFrame.new(3, 0.55, 2),
		Color3.fromRGB(58, 44, 32),
		Enum.Material.WoodPlanks,
		{
			Name = "CellarHatch",
		}
	)
	deco(m, Vector3.new(0.9, 0.12, 0.9), base * CFrame.new(3, 0.75, 0.6), IRON, Enum.Material.Metal, { Name = "Ring" })
	out.Hatch = {
		part = hatch,
		hinge = base * CFrame.new(3, 0.7, 4.2),
		cellar = CFrame.new(pit.Position.X, floorY + 2.6, pit.Position.Z),
	}
	-- Burned wall stubs, corner posts, the chimney still standing.
	local function wall(x0, x1, z0, z1, h)
		local sx, sz = math.max(0.6, x1 - x0), math.max(0.6, z1 - z0)
		part(
			m,
			Vector3.new(sx, h, sz),
			base * CFrame.new((x0 + x1) / 2, 0.2 + h / 2, (z0 + z1) / 2),
			CHAR,
			Enum.Material.WoodPlanks
		)
	end
	wall(-8, -3, 6, 6, 7)
	wall(-3, 1, 6, 6, 3.4)
	wall(1, 8, 6, 6, 5.6)
	wall(-8, -8, -6, 0, 4)
	wall(-8, -8, 0, 6, 8)
	wall(8, 8, -6, -1, 2.5)
	wall(8, 8, 2, 6, 6)
	wall(-8, -4, -6, -6, 6)
	wall(-1.5, 8, -6, -6, 3)
	for _, x in { -8, 8 } do
		for _, z in { -6, 6 } do
			part(
				m,
				Vector3.new(0.8, 8.6, 0.8),
				base
					* CFrame.new(x, 4.5, z)
					* CFrame.Angles(math.rad(rng:NextNumber(-4, 4)), 0, math.rad(rng:NextNumber(-4, 4))),
				Color3.fromRGB(22, 19, 17),
				Enum.Material.Wood
			)
		end
	end
	part(
		m,
		Vector3.new(3, 18, 3),
		base * CFrame.new(-9.6, 8.7, 0),
		Color3.fromRGB(70, 66, 62),
		Enum.Material.Cobblestone
	)
	part(m, Vector3.new(1.2, 2.4, 2.2), base * CFrame.new(-8.6, 1.9, 0), Color3.fromRGB(8, 8, 8), SMOOTH)
	local hearth = part(
		m,
		Vector3.new(3, 0.4, 4),
		base * CFrame.new(-6.5, 0.9, 0),
		Color3.fromRGB(64, 62, 58),
		Enum.Material.Slate
	)
	note(m, hearth.CFrame * CFrame.new(0.2, 0.24, 0.4) * CFrame.Angles(0, 0.5, 0), "pike", true)
	-- Roof beams that came down.
	for _, x in { -6, -4.6 } do
		cyl(
			m,
			(base * CFrame.new(x, 7, 6)).Position,
			(base * CFrame.new(x + 0.6, 0.95, -5)).Position,
			0.7,
			Color3.fromRGB(20, 18, 16)
		)
	end
	cyl(
		m,
		(base * CFrame.new(-2.5, 0.95, -4)).Position,
		(base * CFrame.new(0.4, 0.95, 4.6)).Position,
		0.5,
		Color3.fromRGB(24, 20, 18)
	)
	local tb, tl, to = chest(m, base * CFrame.new(-5.2, 0.7, 4.4), 3, 1.5, 1.5, Color3.fromRGB(40, 32, 26))
	container(tb, "Charred trunk", { lid = tl, lidOpen = to })
	out.Spots.Cabin = base
end

function B.Tower(m: Model, base: CFrame, _rng: Random)
	local steel = Color3.fromRGB(70, 70, 72)
	local H = 34
	local function corner(sx: number, sz: number, y: number): Vector3
		local r = 5.5 + (3.4 - 5.5) * ((y + 0.6) / (H + 0.6))
		return (base * CFrame.new(sx * r, y, sz * r)).Position
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			cyl(m, corner(sx, sz, -0.6), corner(sx, sz, H + 0.2), 0.7, steel, Enum.Material.CorrodedMetal)
		end
	end
	-- Cross bracing, two levels per side, and a ring at mid height.
	local sides = { { 1, 1, 1, -1 }, { 1, -1, -1, -1 }, { -1, -1, -1, 1 }, { -1, 1, 1, 1 } }
	for _, s in sides do
		for _, lv in { { 3, 18 }, { 18, 32 } } do
			cyl(m, corner(s[1], s[2], lv[1]), corner(s[3], s[4], lv[2]), 0.3, steel, Enum.Material.Metal)
			cyl(m, corner(s[3], s[4], lv[1]), corner(s[1], s[2], lv[2]), 0.3, steel, Enum.Material.Metal)
		end
		cyl(m, corner(s[1], s[2], 18), corner(s[3], s[4], 18), 0.35, steel, Enum.Material.Metal)
	end
	-- The ladder: a truss straight up through a hole in the cab floor.
	Build.new("TrussPart", {
		Size = Vector3.new(2, 36, 2),
		CFrame = base * CFrame.new(2.5, 17.4, 2.5),
		Color = steel,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	local fy = H
	local floorC = Color3.fromRGB(70, 56, 42)
	local function slab(x0, x1, z0, z1)
		part(
			m,
			Vector3.new(x1 - x0, 0.5, z1 - z0),
			base * CFrame.new((x0 + x1) / 2, fy, (z0 + z1) / 2),
			floorC,
			Enum.Material.WoodPlanks
		)
	end
	slab(-4.5, 1.3, -4.5, 4.5)
	slab(3.7, 4.5, -4.5, 4.5)
	slab(1.3, 3.7, -4.5, 1.3)
	slab(1.3, 3.7, 3.7, 4.5)
	-- Low walls, corner posts, a roof and a dim red beacon.
	local cab = Color3.fromRGB(92, 80, 64)
	for _, e in { { 0, -4.3, 9, 0.4 }, { 0, 4.3, 9, 0.4 } } do
		part(m, Vector3.new(e[3], 3.4, e[4]), base * CFrame.new(e[1], fy + 1.95, e[2]), cab, Enum.Material.WoodPlanks)
	end
	for _, x in { -4.3, 4.3 } do
		part(m, Vector3.new(0.4, 3.4, 8.2), base * CFrame.new(x, fy + 1.95, 0), cab, Enum.Material.WoodPlanks)
	end
	for _, x in { -4.3, 4.3 } do
		for _, z in { -4.3, 4.3 } do
			part(m, Vector3.new(0.4, 7.6, 0.4), base * CFrame.new(x, fy + 4.05, z), DARK_WOOD, Enum.Material.Wood)
		end
	end
	part(
		m,
		Vector3.new(10, 0.5, 10),
		base * CFrame.new(0, fy + 8.05, 0),
		Color3.fromRGB(46, 40, 36),
		Enum.Material.CorrodedMetal
	)
	part(
		m,
		Vector3.new(5, 1.2, 5),
		base * CFrame.new(0, fy + 8.9, 0),
		Color3.fromRGB(46, 40, 36),
		Enum.Material.CorrodedMetal
	)
	part(m, Vector3.new(0.2, 1, 0.2), base * CFrame.new(0, fy + 9.9, 0), IRON, Enum.Material.Metal)
	local beacon = part(
		m,
		Vector3.new(0.8, 0.8, 0.8),
		base * CFrame.new(0, fy + 10.6, 0),
		Color3.fromRGB(180, 24, 20),
		Enum.Material.Neon,
		{
			Name = "Beacon",
			Shape = Enum.PartType.Ball,
			CastShadow = false,
		}
	)
	Build.new(
		"PointLight",
		{ Color = Color3.fromRGB(255, 40, 30), Range = 26, Brightness = 0.9, Shadows = false, Parent = beacon }
	)
	CollectionService:AddTag(beacon, "Blinker")
	-- Inside: the ranger's desk and log, a footlocker, a first-aid kit on the wall.
	local desk =
		part(m, Vector3.new(3.4, 0.3, 1.6), base * CFrame.new(-1.2, fy + 2.6, 3.2), DARK_WOOD, Enum.Material.Wood)
	for _, x in { -1.5, 1.5 } do
		part(m, Vector3.new(0.25, 2.4, 1.4), desk.CFrame * CFrame.new(x, -1.3, 0), DARK_WOOD, Enum.Material.Wood)
	end
	note(m, desk.CFrame * CFrame.new(-0.6, 0.19, 0) * CFrame.Angles(0, 0.2, 0), "ranger", true)
	local radio = part(
		m,
		Vector3.new(1.2, 0.7, 0.7),
		desk.CFrame * CFrame.new(0.9, 0.5, 0.2),
		Color3.fromRGB(44, 46, 40),
		Enum.Material.Metal,
		{
			CanCollide = false,
		}
	)
	local led = deco(
		m,
		Vector3.new(0.1, 0.1, 0.05),
		radio.CFrame * CFrame.new(0.4, 0.15, -0.37),
		Color3.fromRGB(255, 40, 30),
		Enum.Material.Neon
	)
	CollectionService:AddTag(led, "Blinker")
	local fl, fll, flo = chest(
		m,
		base * CFrame.new(-2.6, fy + 0.25, -2.6),
		2.4,
		1.1,
		1.3,
		Color3.fromRGB(56, 70, 50),
		Enum.Material.Metal
	)
	container(fl, "Ranger's footlocker", { lid = fll, lidOpen = flo })
	local kit = part(
		m,
		Vector3.new(1.3, 0.9, 0.45),
		base * CFrame.new(4.3 - 0.42, fy + 2.6, -1.5) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(200, 196, 186),
		Enum.Material.Metal
	)
	Build.label(
		kit,
		"+",
		{ Face = Enum.NormalId.Front, TextColor3 = Color3.fromRGB(170, 30, 30), Font = Enum.Font.GothamBlack }
	)
	container(kit, "First-aid kit", { time = 1 })
	out.Spots.TowerTop = base * CFrame.new(-1, fy + 3.5, -1)
end

function B.Blind(m: Model, base: CFrame, _rng: Random)
	local camo = Color3.fromRGB(58, 62, 44)
	for _, x in { -2.4, 2.4 } do
		for _, z in { -2.4, 2.4 } do
			part(m, Vector3.new(0.6, 10, 0.6), on(base, x, z) * CFrame.new(0, 4.5, 0), WOOD, Enum.Material.Wood)
		end
	end
	local fy = 9.5
	part(m, Vector3.new(5.6, 0.4, 5.6), base * CFrame.new(0, fy, 0), DARK_WOOD, Enum.Material.WoodPlanks)
	-- Walls: a shooting slit at the front, a gap at the back where the ladder comes up.
	part(m, Vector3.new(5.6, 1.6, 0.3), base * CFrame.new(0, fy + 1.0, -2.65), camo, Enum.Material.WoodPlanks)
	part(m, Vector3.new(5.6, 0.9, 0.3), base * CFrame.new(0, fy + 3.35, -2.65), camo, Enum.Material.WoodPlanks)
	for _, x in { -2.65, 2.65 } do
		part(m, Vector3.new(0.3, 3.8, 5.6), base * CFrame.new(x, fy + 2.1, 0), camo, Enum.Material.WoodPlanks)
	end
	for _, x in { -1.9, 1.9 } do
		part(m, Vector3.new(1.8, 3.8, 0.3), base * CFrame.new(x, fy + 2.1, 2.65), camo, Enum.Material.WoodPlanks)
	end
	part(
		m,
		Vector3.new(6.4, 0.3, 6.4),
		base * CFrame.new(0, fy + 4.1, 0) * CFrame.Angles(math.rad(4), 0, 0),
		Color3.fromRGB(46, 50, 36),
		Enum.Material.WoodPlanks
	)
	Build.new("TrussPart", {
		Size = Vector3.new(2, 12, 2),
		CFrame = base * CFrame.new(0, 5.4, 3.8),
		Color = WOOD,
		Material = Enum.Material.Wood,
		Parent = m,
	})
	local can, cl, co = chest(
		m,
		base * CFrame.new(-1.4, fy + 0.2, -1.2),
		1.4,
		0.8,
		0.7,
		Color3.fromRGB(64, 70, 46),
		Enum.Material.Metal
	)
	container(can, "Ammo can", { lid = cl, lidOpen = co, time = 1 })
	note(m, base * CFrame.new(1.2, fy + 0.24, -1.4) * CFrame.Angles(0, -0.3, 0), "hunter", true)
	local pack = part(
		m,
		Vector3.new(1.5, 1.9, 0.9),
		on(base, -3.3, -2.0, 25) * CFrame.new(0, 0.85, 0) * CFrame.Angles(math.rad(-12), 0, 0),
		Color3.fromRGB(70, 60, 40),
		Enum.Material.Fabric
	)
	container(pack, "Hunter's pack")
end

function B.Shrine(m: Model, base: CFrame, rng: Random)
	-- The shrine tree: a pale dead trunk splitting into four limbs, hung with dolls.
	local fork = (base * CFrame.new(0, 10.5, 0)).Position
	cyl(m, (base * CFrame.new(0, -2, 0)).Position, fork + Vector3.new(0, 0.8, 0), 3.2, DEAD_BARK)
	for k = 0, 3 do
		local a = k * math.pi / 2 + 0.5
		local tip = fork + Vector3.new(math.cos(a) * 10, 5 + (k % 2) * 3, math.sin(a) * 10)
		cyl(m, fork, tip, 1.1, DEAD_BARK, Enum.Material.Wood, { CanCollide = false })
		for _, f in { 0.45, 0.78 } do
			if rng:NextNumber() < 0.85 then
				local at = fork:Lerp(tip, f)
				hangingDoll(m, at, 2.4 + rng:NextNumber() * 2.2, rng)
			end
		end
		local twigDir = (tip - fork).Unit + Vector3.new(0, 0.6, 0)
		cyl(m, tip, tip + twigDir.Unit * 3, 0.35, DEAD_BARK, Enum.Material.Wood, {
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	end
	-- Roots splaying into the ground.
	for k = 0, 3 do
		local a = k * math.pi / 2 + 1.2
		local foot = base:PointToWorldSpace(Vector3.new(math.cos(a) * 3.6, 0, math.sin(a) * 3.6))
		cyl(
			m,
			(base * CFrame.new(0, 1.4, 0)).Position,
			Vector3.new(foot.X, groundY(foot.X, foot.Z) - 0.3, foot.Z),
			1.1,
			DEAD_BARK
		)
	end
	-- Candles in an arc on the ground in front of it; some still burning.
	for k = 0, 7 do
		local a = math.rad(-150 + k * 17)
		local p = base:PointToWorldSpace(Vector3.new(math.cos(a) * 4.6, 0, math.sin(a) * 4.6))
		candle(m, p.X, p.Z, 0.5 + rng:NextNumber() * 0.6, k % 3 ~= 1, k == 2 or k == 6)
	end
	-- A toy box, a child-size chair facing the tree, and the painted sign.
	local tb, tl, to = chest(m, on(base, 4.4, -3.6, 30), 2.4, 1.3, 1.4, Color3.fromRGB(70, 96, 120))
	container(tb, "Toy box", { lid = tl, lidOpen = to, time = 1.6 })
	local chair = on(base, -1.5, -7.5, 180)
	part(m, Vector3.new(1.4, 0.2, 1.4), chair * CFrame.new(0, 1.2, 0), Color3.fromRGB(120, 60, 50), Enum.Material.Wood)
	for _, x in { -0.55, 0.55 } do
		for _, z in { -0.55, 0.55 } do
			part(
				m,
				Vector3.new(0.18, 1.6, 0.18),
				chair * CFrame.new(x, 0.45, z),
				Color3.fromRGB(110, 54, 46),
				Enum.Material.Wood
			)
		end
		part(
			m,
			Vector3.new(0.18, 1.5, 0.18),
			chair * CFrame.new(x, 2.0, 0.6),
			Color3.fromRGB(110, 54, 46),
			Enum.Material.Wood
		)
	end
	part(
		m,
		Vector3.new(1.3, 0.5, 0.15),
		chair * CFrame.new(0, 2.5, 0.6),
		Color3.fromRGB(120, 60, 50),
		Enum.Material.Wood
	)
	local stake = on(base, -4.5, -5, 200)
	part(m, Vector3.new(0.25, 4.2, 0.25), stake * CFrame.new(0, 1.6, 0), WOOD, Enum.Material.Wood)
	local board = part(
		m,
		Vector3.new(3.2, 1.6, 0.15),
		stake * CFrame.new(0, 3.1, -0.2),
		Color3.fromRGB(150, 140, 120),
		Enum.Material.WoodPlanks
	)
	Build.label(
		board,
		"COME HOME",
		{ Face = Enum.NormalId.Front, Font = Enum.Font.PermanentMarker, TextColor3 = Color3.fromRGB(120, 26, 22) }
	)
	note(m, stake * CFrame.new(0, 1.55, -0.175), "shrine") -- (nailed to the stake, not hanging in front of it)
	out.Spots.ShrineNest = base * CFrame.new(0, 1, 7)
	out.Spots.Shrine = base
end

function B.Bridge(m: Model, base: CFrame, _rng: Random)
	-- `base` local Z runs across the creek. Deck height from the higher bank.
	local a = base:PointToWorldSpace(Vector3.new(0, 0, -13))
	local b = base:PointToWorldSpace(Vector3.new(0, 0, 13))
	local deckY = math.max(groundY(a.X, a.Z), groundY(b.X, b.Z)) + 0.45
	local yaw = select(2, base:ToEulerAnglesYXZ())
	local deck = CFrame.new(base.Position.X, deckY, base.Position.Z) * CFrame.Angles(0, yaw, 0)
	part(m, Vector3.new(5, 0.4, 30), deck, DARK_WOOD, Enum.Material.WoodPlanks)
	for _, x in { -2.3, 2.3 } do
		part(
			m,
			Vector3.new(0.5, 0.7, 30),
			deck * CFrame.new(x, -0.45, 0),
			Color3.fromRGB(44, 34, 26),
			Enum.Material.Wood
		)
	end
	for _, z in { -13, 0, 13 } do
		for _, x in { -2.7, 2.7 } do
			local p = deck:PointToWorldSpace(Vector3.new(x, 0, z))
			local bottom = groundY(p.X, p.Z) - 0.8
			local topY = deckY + 3
			part(
				m,
				Vector3.new(0.6, topY - bottom, 0.6),
				CFrame.new(p.X, (topY + bottom) / 2, p.Z) * CFrame.Angles(0, yaw, 0),
				WOOD,
				Enum.Material.Wood
			)
		end
	end
	for _, x in { -2.7, 2.7 } do
		part(m, Vector3.new(0.3, 0.3, 26.6), deck * CFrame.new(x, 2.7, 0), WOOD, Enum.Material.Wood)
		part(m, Vector3.new(0.6, 1.1, 0.4), deck * CFrame.new(x * 0.86, -0.05, 0), WOOD, Enum.Material.Wood)
	end
	local box = part(
		m,
		Vector3.new(1.6, 0.8, 0.8),
		deck * CFrame.new(1.4, 0.6, -11.5) * CFrame.Angles(0, 0.3, 0),
		Color3.fromRGB(50, 80, 56),
		Enum.Material.Metal
	)
	container(box, "Tackle box", { time = 1 })
	cyl(
		m,
		(deck * CFrame.new(1.9, 0.25, -9)).Position,
		(deck * CFrame.new(2.6, 2.75, -5)).Position,
		0.1,
		Color3.fromRGB(60, 50, 40),
		Enum.Material.Wood,
		{
			CanCollide = false,
		}
	)
	out.Spots.Bridge = deck
end

-- Public ------------------------------------------------------------------------------------

function Landmarks.reset()
	out = { Containers = {}, Notes = {}, Spots = {} }
	return out
end

function Landmarks.result()
	return out
end

-- Builds landmark `name` at (x, z) facing `yawDeg` under `parent`. Returns its base CFrame.
function Landmarks.build(parent: Instance, name: string, x: number, z: number, yawDeg: number, rng: Random): CFrame
	local builder = B[name]
	local base = floorAt(x, z, math.rad(yawDeg))
	if not builder then
		return base
	end
	current = name
	local m = Build.model(name, parent)
	builder(m, base, rng)
	return base
end

-- Shared helpers for Woods.luau (crash site, notice board, janitor's shed).
Landmarks.helpers = {
	part = part,
	deco = deco,
	cyl = cyl,
	drum = drum,
	note = function(parent: Instance, cf: CFrame, id: string, flat: boolean?, landmark: string?): BasePart
		current = landmark or current
		return note(parent, cf, id, flat)
	end,
	container = function(p: BasePart, label: string, landmark: string, opts: { [string]: any }?): BasePart
		current = landmark
		return container(p, label, opts)
	end,
	toolbox = toolbox,
	chest = chest,
	candle = candle,
	floorAt = floorAt,
	on = on,
	groundY = groundY,
}

return Landmarks
