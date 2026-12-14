-- ModuleScript → Server.Nights.Career.Police
-- The police's look, for Career/Cops (docs/CAREER.md, parts D and K): the patrol cruiser, a strong
-- unit's armored SUV, and the officers' uniforms. A helper of Cops only. It has none of the part
-- hooks (init, start, clear, debug...), so Career/init loading it as a part does nothing.
--
--   Police.vehicle(kind) -> Model       "Cruiser" | "SUV": a scripted car (one anchored root, the rest
--                                         welded, massless), pivot on the ground under its middle, nose
--                                         toward -Z, tagged CareerPoliceCar, attr PoliceKind, light-bar
--                                         parts BarRed / BarBlue (client Career/Cops flashes them;
--                                         unseen on a body with a bar of its own: the light alone)
--   Police.setCollide(car, on) · Police.headlights(car, on)
--   Police.siren(car, on)                the siren: a looped Sound on the root, played from here so
--                                         everyone hears it where the car is (SIREN: loud, a long
--                                         tapered roll-off); the car's Siren attribute stays off
--   Police.TAG                           "CareerPoliceCar"
--   Police.doors(kind) -> { CFrame }     where the crew gets out (car space, on the ground)
--   Police.looks(kind) -> { look }       Bystanders looks: "Patrol" (also the station's) | "Tactical"
--                                         | "Super" (also "Elite": Career/CopTiers' two top tiers);
--                                         all in long sleeves the colour of the shirt (navy)
--   Police.dress(kind) -> (model) -> ()  welded uniform bits: cap, badge and belt ("Patrol", "Station":
--                                         no torch indoors) or helmet, vest and slung rifle ("Tactical")
--
-- Models: ServerStorage.CreatorStore.Career.PoliceCruiser / .SwatSUV when the lead has stocked them
-- (fitted to the car's length, pivot assumed facing forward), else the old Cars.PoliceCar or the
-- FamilyCar wagon painted black (the cruiser), else a primitive build.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Police = {}

local BLACK = Color3.fromRGB(22, 24, 30)
local WHITE = Color3.fromRGB(226, 226, 222)
local CHARCOAL = Color3.fromRGB(34, 36, 38)
local GLASS = Color3.fromRGB(20, 26, 32)
local TAG = "CareerPoliceCar"
local LENGTH = { Cruiser = 18, SUV = 19.5 } -- studs, nose to tail (a Creator Store model is fitted to it)
-- The siren: heard well down the street, positional on the car.
local SIREN = { Volume = 1.5, RollOffMinDistance = 25, RollOffMaxDistance = 350 }

Police.TAG = TAG

local function strip(m: Instance)
	for _, d in m:GetDescendants() do
		if
			d:IsA("LuaSourceContainer")
			or d:IsA("RemoteEvent")
			or d:IsA("RemoteFunction")
			or d:IsA("UnreliableRemoteEvent")
			or d:IsA("BindableEvent")
			or d:IsA("BindableFunction")
			or d:IsA("Sound")
			or d:IsA("ValueBase")
		then
			d:Destroy()
		end
	end
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- The station wagon template in black (the old Caprice was a police car anyway): the body goes
-- dark; glass, chrome, lights and tyres keep theirs.
local SKIP_PAINT =
	{ "window", "glass", "light", "lamp", "highlight", "tire", "tyre", "wheel", "rim", "chrome", "mirror" }
local function paint(m: Model)
	local body = m:FindFirstChild("Body") or m
	for _, d in body:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.5 then
			local n = string.lower(d.Name .. " " .. (if d.Parent then d.Parent.Name else ""))
			local skip = false
			for _, w in SKIP_PAINT do
				if string.find(n, w, 1, true) then
					skip = true
					break
				end
			end
			if not skip and d.Material ~= Enum.Material.Glass and d.Material ~= Enum.Material.Neon then
				d.Color = BLACK
				if d:IsA("MeshPart") then
					d.TextureID = ""
				end
				local sa = d:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					sa:Destroy()
				end
			end
		end
	end
end

local function decal(parent: Instance, name: string, size: Vector3, cf: CFrame, text: string)
	local p = part(parent, name, size, cf, WHITE)
	p.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(size.X * 60, size.Y * 60)
	gui.LightInfluence = 1
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBlack
	l.TextScaled = true
	l.TextColor3 = WHITE
	l.Text = text
	l.Parent = gui
	gui.Parent = p
end

-- A red or a blue lamp the client flashes (its "Flash" light off until then). `seen` false: the
-- light alone, on a part nobody sees (a body with a bar of its own on the roof: dressUp).
local function strobe(parent: Instance, red: boolean, size: Vector3, cf: CFrame, range: number, seen: boolean)
	local lamp = part(
		parent,
		if red then "BarRed" else "BarBlue",
		size,
		cf,
		if red then Color3.fromRGB(120, 20, 22) else Color3.fromRGB(20, 34, 120),
		Enum.Material.Glass
	)
	lamp.Transparency = if seen then 0.15 else 1
	lamp.CastShadow = seen
	local light = Instance.new("PointLight")
	light.Name = "Flash"
	light.Color = if red then Color3.fromRGB(255, 40, 40) else Color3.fromRGB(50, 90, 255)
	light.Range = range
	light.Brightness = 0
	light.Shadows = false
	light.Parent = lamp
end

-- Light bar, door lettering: around the cabin's top and the hull's sides (pivot frame: forward -Z).
-- `ownBar`: the body has a light bar of its own (the store's cruiser, the armored truck), so there's
-- no housing and no lamp to see from here, only the red and the blue light over its roof. (A second
-- bar stood on top of the model's own: lead, 2026-12-13, "just keep the red and blue lights".)
local function dressUp(m: Model, pivot: CFrame, ownBar: boolean)
	local _, size = m:GetBoundingBox()
	local hull = m:FindFirstChild("Hull") :: BasePart?
	local cabin = m:FindFirstChild("Cabin") :: BasePart?
	local roofY = if cabin then pivot:PointToObjectSpace(cabin.Position).Y + cabin.Size.Y / 2 else size.Y
	local roofZ = if cabin then pivot:PointToObjectSpace(cabin.Position).Z else 0
	local width = if hull then hull.Size.X else size.X
	local bar = Instance.new("Model")
	bar.Name = "LightBar"
	bar.Parent = m
	local at = pivot * CFrame.new(0, roofY + 0.12, roofZ - 1.2)
	if ownBar then
		-- (Clear of the roof by a hand: the light falls on it and on the road, from nothing.)
		for _, side in { -1, 1 } do
			strobe(bar, side < 0, Vector3.new(0.4, 0.4, 0.4), at * CFrame.new(side * 1.16, 0.6, 0), 30, false)
		end
	else
		part(bar, "BarBase", Vector3.new(4.6, 0.22, 1.0), at, BLACK, Enum.Material.Metal)
		for _, side in { -1, 1 } do
			strobe(bar, side < 0, Vector3.new(2.1, 0.36, 0.86), at * CFrame.new(side * 1.16, 0.28, 0), 30, true)
		end
	end
	local doorY = if hull then pivot:PointToObjectSpace(hull.Position).Y else size.Y * 0.35
	for _, side in { -1, 1 } do
		local x = side * (width / 2 + 0.06)
		local cf = pivot * CFrame.new(x, doorY, -0.6) * CFrame.Angles(0, side * math.pi / 2, 0)
		decal(m, "Lettering", Vector3.new(5.2, 1.0, 0.05), cf, "POLICE")
	end
end

local function lamps(m: Model, pivot: CFrame, x: number, y: number, z: number)
	for _, sx in { -x, x } do
		local head =
			part(m, "Headlight", Vector3.new(1.2, 0.5, 0.1), pivot * CFrame.new(sx, y, -z), WHITE, Enum.Material.Neon)
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Front
		s.Range = 55
		s.Angle = 55
		s.Brightness = 2.2
		s.Color = Color3.fromRGB(255, 236, 200)
		s.Enabled = false
		s.Parent = head
		part(
			m,
			"Taillight",
			Vector3.new(1.2, 0.5, 0.1),
			pivot * CFrame.new(sx, y, z),
			Color3.fromRGB(150, 20, 20),
			Enum.Material.Neon
		)
	end
end

local function tyres(m: Model, pivot: CFrame, x: number, z: number, d: number)
	for _, sx in { -x, x } do
		for _, sz in { -z, z } do
			part(
				m,
				"Tire",
				Vector3.new(1.1, d, d),
				pivot * CFrame.new(sx, d / 2, sz),
				Color3.fromRGB(20, 20, 20),
				Enum.Material.Rubber,
				Enum.PartType.Cylinder
			)
		end
	end
end

-- No template: a plain black-and-white sedan of parts, pivot on the ground under its middle.
local function primitiveCruiser(): Model
	local m = Instance.new("Model")
	m.Name = "PoliceCar"
	local pivot = CFrame.new()
	local root = part(m, "Root", Vector3.new(1, 1, 1), pivot, BLACK)
	root.Transparency = 1
	part(m, "Hull", Vector3.new(7, 2.6, 18), pivot * CFrame.new(0, 2.3, 0), BLACK, Enum.Material.Metal).CanCollide =
		true
	part(m, "DoorPanels", Vector3.new(7.06, 1.2, 8.5), pivot * CFrame.new(0, 2.6, 0), WHITE, Enum.Material.Metal)
	local cabin =
		part(m, "Cabin", Vector3.new(6.4, 2.2, 9), pivot * CFrame.new(0, 4.7, 0.8), BLACK, Enum.Material.Metal)
	cabin.CanCollide = true
	local glass =
		part(m, "Windows", Vector3.new(6.5, 1.5, 8.6), pivot * CFrame.new(0, 4.75, 0.8), GLASS, Enum.Material.Glass)
	glass.Transparency = 0.3
	tyres(m, pivot, 3.1, 5.5, 2.6)
	lamps(m, pivot, 2.4, 2.7, 9.02)
	m.PrimaryPart = root
	return m
end

-- No template: a boxy armored SUV in charcoal with a push bar and grille strobes.
local function primitiveSUV(): Model
	local m = Instance.new("Model")
	m.Name = "PoliceSUV"
	local pivot = CFrame.new()
	local root = part(m, "Root", Vector3.new(1, 1, 1), pivot, CHARCOAL)
	root.Transparency = 1
	part(m, "Hull", Vector3.new(7.8, 3.4, 19.5), pivot * CFrame.new(0, 3.0, 0), CHARCOAL, Enum.Material.Metal).CanCollide =
		true
	part(m, "Skirt", Vector3.new(7.9, 0.7, 17.6), pivot * CFrame.new(0, 1.5, 0), BLACK, Enum.Material.Metal)
	local cabin =
		part(m, "Cabin", Vector3.new(7.4, 3.0, 13.4), pivot * CFrame.new(0, 6.2, 2.6), CHARCOAL, Enum.Material.Metal)
	cabin.CanCollide = true
	local glass =
		part(m, "Windows", Vector3.new(7.5, 1.5, 12.6), pivot * CFrame.new(0, 6.5, 2.4), GLASS, Enum.Material.Glass)
	glass.Transparency = 0.35
	-- (Plate over the windscreen's lower half: the armor.)
	part(m, "Armor", Vector3.new(7.3, 0.9, 0.3), pivot * CFrame.new(0, 5.2, -4.2), BLACK, Enum.Material.DiamondPlate)
	part(m, "PushBar", Vector3.new(6.6, 1.8, 0.5), pivot * CFrame.new(0, 2.6, -10.05), BLACK, Enum.Material.Metal)
	for _, x in { -2.6, 2.6 } do
		part(
			m,
			"PushBarPost",
			Vector3.new(0.4, 2.4, 0.9),
			pivot * CFrame.new(x, 2.4, -9.85),
			BLACK,
			Enum.Material.Metal
		)
	end
	part(m, "Grille", Vector3.new(5.2, 1.3, 0.1), pivot * CFrame.new(0, 3.6, -9.8), BLACK, Enum.Material.Metal)
	strobe(m, true, Vector3.new(0.9, 0.35, 0.12), pivot * CFrame.new(-1.4, 3.6, -9.86), 22, true)
	strobe(m, false, Vector3.new(0.9, 0.35, 0.12), pivot * CFrame.new(1.4, 3.6, -9.86), 22, true)
	part(
		m,
		"SpareWheel",
		Vector3.new(0.9, 2.8, 2.8),
		pivot * CFrame.new(0, 4.0, 10.2) * CFrame.Angles(0, math.pi / 2, 0),
		BLACK,
		Enum.Material.Rubber,
		Enum.PartType.Cylinder
	)
	tyres(m, pivot, 3.5, 6.2, 3.1)
	lamps(m, pivot, 2.7, 3.5, 9.77)
	m.PrimaryPart = root
	return m
end

-- A Creator Store model to the car's length, with a root on the ground under its middle.
local function fit(m: Model, length: number)
	m:PivotTo(CFrame.new())
	local _, size = m:GetBoundingBox()
	local long = math.max(size.X, size.Z)
	if long > 0.5 and math.abs(long - length) > 0.5 then
		pcall(function()
			m:ScaleTo(m:GetScale() * length / long)
		end)
	end
	local root = m:FindFirstChild("Root")
	if not (root and root:IsA("BasePart")) then
		local box, s = m:GetBoundingBox()
		local r = part(m, "Root", Vector3.new(1, 1, 1), CFrame.new(box.Position - Vector3.new(0, s.Y / 2, 0)), BLACK)
		r.Transparency = 1
		root = r
	end
	m.PrimaryPart = root :: BasePart
end

-- The store's body for `kind`, and whether it has a light bar of its own (all but the wagon).
local function fromStore(kind: string): (Model?, boolean)
	local store = ServerStorage:FindFirstChild("CreatorStore")
	if not store then
		return nil, false
	end
	local career = store:FindFirstChild("Career")
	local own = career and career:FindFirstChild(if kind == "SUV" then "SwatSUV" else "PoliceCruiser")
	if own and own:IsA("Model") then
		local m = own:Clone()
		strip(m)
		fit(m, LENGTH[kind])
		return m, true
	end
	if kind ~= "Cruiser" then
		return nil, false
	end
	local cars = store:FindFirstChild("Cars")
	local old = cars and cars:FindFirstChild("PoliceCar")
	local wagon = cars and cars:FindFirstChild("FamilyCar")
	local tpl = old or wagon
	if not (tpl and tpl:IsA("Model")) then
		return nil, false
	end
	local m = tpl:Clone()
	strip(m)
	if not old then
		paint(m)
	end
	if not m.PrimaryPart then
		local r = m:FindFirstChild("Root")
		if r and r:IsA("BasePart") then
			m.PrimaryPart = r
		end
	end
	return m, old ~= nil
end

function Police.vehicle(kind: string): Model
	local stored, ownBar = fromStore(kind)
	local m = stored or (if kind == "SUV" then primitiveSUV() else primitiveCruiser())
	m.Name = if kind == "SUV" then "PoliceSUV" else "PoliceCar"
	m:SetAttribute("Kind", nil) -- (it's nobody's to drive)
	m:SetAttribute("AssetId", nil)
	m:SetAttribute("PoliceKind", kind)
	m:SetAttribute("Floating", true) -- (on its wheels: the map audit's float check skips it)
	for _, d in m:GetDescendants() do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then
			d.Disabled = true
		end
	end
	m:PivotTo(CFrame.new())
	if not m.PrimaryPart then
		local root = part(m, "Root", Vector3.new(1, 1, 1), m:GetPivot(), BLACK)
		root.Transparency = 1
		m.PrimaryPart = root
	end
	if not m:FindFirstChild("LightBar") then
		dressUp(m, m:GetPivot(), ownBar)
	end
	-- Everything welded to the one anchored root: moving it moves the car.
	local root = m.PrimaryPart :: BasePart
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = d
			w.Parent = d
			d.Anchored = false
			d.Massless = true
			d.CanTouch = false
		elseif d:IsA("SpotLight") then
			d.Enabled = false
		end
	end
	root.Anchored = true
	local siren = Instance.new("Sound")
	siren.Name = "PoliceSiren"
	siren.SoundId = Sounds.Siren or ""
	siren.Looped = true
	siren.Volume = SIREN.Volume
	siren.RollOffMode = Enum.RollOffMode.InverseTapered
	siren.RollOffMinDistance = SIREN.RollOffMinDistance
	siren.RollOffMaxDistance = SIREN.RollOffMaxDistance
	siren.Parent = root
	CollectionService:AddTag(m, TAG)
	return m
end

-- On the way to a call (and a while at the scene): Career/Cops says when. (Client Career/Cops would
-- play its own loop on the Siren attribute; that's kept off, so it's only ever this one.)
function Police.siren(car: Model, on: boolean)
	car:SetAttribute("Siren", nil)
	local root = car.PrimaryPart
	local s = root and root:FindFirstChild("PoliceSiren")
	if s and s:IsA("Sound") and s.Playing ~= on then
		s.Playing = on
	end
end

function Police.setCollide(car: Model, on: boolean)
	for _, n in { "Hull", "Cabin" } do
		local p = car:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			p.CanCollide = on
		end
	end
end

function Police.headlights(car: Model, on: boolean)
	for _, d in car:GetDescendants() do
		if d:IsA("SpotLight") then
			d.Enabled = on
		end
	end
end

function Police.doors(kind: string): { CFrame }
	if kind == "SUV" then
		return {
			CFrame.new(-5.9, 0, -2.8),
			CFrame.new(5.9, 0, -2.8),
			CFrame.new(-5.9, 0, 2.8),
			CFrame.new(5.9, 0, 2.8),
		}
	end
	return { CFrame.new(-5.6, 0, -1.4), CFrame.new(5.6, 0, -1.4) }
end

-- Officers -------------------------------------------------------------------------------------------

-- Free Roblox-made catalog faces and hair (as Night 4's locals); the uniform is the body's own colour.
local FACES = { 144075659, 7074764 }
local HAIR = { 4637254498, 376548738 } -- (short and spiked, or swept: never the "Pal Hair")
local HAIR_COLORS = {
	Color3.fromRGB(64, 44, 32),
	Color3.fromRGB(30, 28, 28),
	Color3.fromRGB(150, 110, 62),
	Color3.fromRGB(96, 62, 40),
}
-- Skin: pink through to dark brown, none pale enough to wash out white under a torch or the sun
-- (Bystanders.humanSkin holds every body to that anyway).
local SKINS = {
	Color3.fromRGB(204, 128, 106),
	Color3.fromRGB(184, 114, 88),
	Color3.fromRGB(150, 98, 70),
	Color3.fromRGB(104, 68, 48),
}
local NAVY = Color3.fromRGB(30, 38, 60)
local NAVY_DARK = Color3.fromRGB(22, 26, 40)
local GOLD = Color3.fromRGB(196, 164, 92)
local OLIVE_DARK = Color3.fromRGB(40, 42, 38)

-- Long sleeves the colour of the shirt on every officer (Bystanders' look.sleeves, as the residents
-- have): a bare body's arms are skin otherwise, which read as a uniform with the sleeves torn off.
-- Patrol and the station wear navy; the tactical unit a darker navy under its black vest (it was
-- charcoal: blue says police from across the street).
local LOOKS: { [string]: { any } } = { Patrol = {}, Tactical = {}, Super = {} }
for i, skin in SKINS do
	table.insert(LOOKS.Patrol, {
		face = FACES[(i - 1) % #FACES + 1],
		hair = HAIR[(i - 1) % #HAIR + 1],
		hairColor = HAIR_COLORS[(i - 1) % #HAIR_COLORS + 1],
		skin = skin,
		torso = NAVY,
		legs = NAVY_DARK,
		sleeves = NAVY,
	})
	table.insert(LOOKS.Tactical, {
		face = FACES[(i - 1) % #FACES + 1],
		skin = skin,
		torso = NAVY_DARK,
		legs = OLIVE_DARK,
		sleeves = NAVY_DARK,
	})
	-- (2026-12-14, Career/CopTiers' Super SWAT and Elite: black under the plates, head to foot.)
	table.insert(LOOKS.Super, {
		face = FACES[(i - 1) % #FACES + 1],
		skin = skin,
		torso = BLACK,
		legs = BLACK,
		sleeves = BLACK,
	})
end

function Police.looks(kind: string): { any }
	if kind == "Super" or kind == "Elite" or kind == "Prism" then
		return LOOKS.Super
	end
	return if kind == "Tactical" then LOOKS.Tactical else LOOKS.Patrol
end

local function bit(
	model: Model,
	onto: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part?
	local base = model:FindFirstChild(onto) :: BasePart?
	if not base then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = "Dress"
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.Color = color
	p.Material = material or Enum.Material.Fabric
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = base.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = base
	w.Part1 = p
	w.Parent = p
	p.Parent = base
	return p
end

local function torch(m: Model, range: number, angle: number)
	local head = m:FindFirstChild("Head")
	if head then
		local s = Instance.new("SpotLight")
		s.Name = "Torch"
		s.Face = Enum.NormalId.Front
		s.Range = range
		s.Angle = angle
		s.Brightness = 1.8
		s.Color = Color3.fromRGB(255, 244, 222)
		-- (2026-12-14: an officer's torch stops at walls, as a guard's does: Guards' TORCH_SHADOWS.
		-- false here: through walls, as it was.)
		s.Shadows = true
		s.Parent = head
	end
end

-- Peaked cap, badge, duty belt, holster, shoulder radio; a torch shining where he looks (out on a
-- call: the station's officers are under the lights).
local function patrol(m: Model, lit: boolean)
	bit(
		m,
		"Head",
		Vector3.new(0.42, 1.3, 1.3),
		CFrame.new(0, 0.55, 0.02) * CFrame.Angles(0, 0, math.rad(90)),
		NAVY_DARK,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	bit(m, "Head", Vector3.new(1.1, 0.07, 0.55), CFrame.new(0, 0.36, -0.78) * CFrame.Angles(math.rad(-10), 0, 0), BLACK)
	bit(m, "Head", Vector3.new(0.22, 0.2, 0.04), CFrame.new(0, 0.62, -0.66), GOLD, Enum.Material.Metal)
	bit(m, "UpperTorso", Vector3.new(0.26, 0.3, 0.05), CFrame.new(-0.42, 0.28, -0.52), GOLD, Enum.Material.Metal)
	bit(m, "UpperTorso", Vector3.new(0.28, 0.4, 0.16), CFrame.new(0.62, 0.55, -0.3), BLACK, Enum.Material.SmoothPlastic)
	bit(m, "LowerTorso", Vector3.new(2.08, 0.32, 1.12), CFrame.new(0, 0.12, 0), BLACK, Enum.Material.SmoothPlastic)
	bit(m, "LowerTorso", Vector3.new(0.3, 0.7, 0.5), CFrame.new(1.08, -0.2, 0), BLACK, Enum.Material.SmoothPlastic)
	if lit then
		torch(m, 46, 34)
	end
end

-- Helmet and visor band, plate vest with pouches, knee pads, a rifle slung across the chest, and
-- the rifle's light.
local function tactical(m: Model)
	bit(
		m,
		"Head",
		Vector3.new(1.42, 1.0, 1.42),
		CFrame.new(0, 0.42, 0.04),
		BLACK,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	bit(m, "Head", Vector3.new(1.3, 0.12, 0.2), CFrame.new(0, 0.18, -0.62), CHARCOAL, Enum.Material.Metal)
	bit(m, "UpperTorso", Vector3.new(2.15, 1.7, 1.3), CFrame.new(0, 0.05, 0), BLACK, Enum.Material.Fabric)
	for _, x in { -0.55, 0, 0.55 } do
		bit(m, "UpperTorso", Vector3.new(0.42, 0.46, 0.22), CFrame.new(x, -0.42, -0.7), CHARCOAL, Enum.Material.Fabric)
	end
	bit(
		m,
		"UpperTorso",
		Vector3.new(0.28, 0.4, 0.16),
		CFrame.new(0.62, 0.62, -0.62),
		BLACK,
		Enum.Material.SmoothPlastic
	)
	bit(
		m,
		"UpperTorso",
		Vector3.new(0.24, 0.36, 3.1),
		CFrame.new(0.1, 0.05, -0.86) * CFrame.Angles(0, math.rad(90), math.rad(-38)),
		Color3.fromRGB(28, 28, 30),
		Enum.Material.Metal
	)
	bit(m, "LowerTorso", Vector3.new(2.1, 0.34, 1.16), CFrame.new(0, 0.12, 0), BLACK, Enum.Material.SmoothPlastic)
	for _, leg in { "LeftLowerLeg", "RightLowerLeg" } do
		bit(m, leg, Vector3.new(1.06, 0.5, 0.5), CFrame.new(0, 0.45, -0.42), BLACK, Enum.Material.SmoothPlastic)
	end
	torch(m, 52, 30)
end

-- 2026-12-14, the Super SWAT (Career/CopTiers; the owner: "super swat police who are jacked and
-- even more armored"). A full helmet with a dark face shield and a neck guard, a thick plate
-- carrier wider than the body with steel plates front and back and a collar, pauldrons and
-- forearm guards, a wide belt, thigh, knee and shin plates, and an ammunition pack on the back.
-- Then the whole of him, plates and all, is scaled up `scale` times (Model:ScaleTo): taller and
-- broader than anyone else out there. Career/Armed gives him a gun that much bigger.
-- `elite` (the tier above, Career/CopTiers: "essentially ... super soldiers on like the
-- nitrogen"): the same, in gunmetal, with the pale blue of the nitrogen in the visor's slit and
-- in two canisters on the pack.
-- `style` "Prism" (the tier above that, Career/Prism: "crazy scattering laser and plasma weapons
-- ... diffused, defracted"): the same again in pale ceramic over black, the visor's slit and the
-- pack's two cells lit magenta, and a cut crystal on the chest plate (PrismGlow parts).
local GUNMETAL = Color3.fromRGB(58, 62, 70)
local CERAMIC = Color3.fromRGB(206, 210, 222)
local PRISM = Color3.fromRGB(255, 90, 215)
local STRIP = Color3.fromRGB(120, 124, 130) -- (the name strip: grey, not white: a torch on white glares)
local NITRO = Color3.fromRGB(150, 215, 255)
local function super(m: Model, scale: number, style: string)
	local prism = style == "Prism"
	local elite = style == "Elite" or prism
	local plate = if prism then CERAMIC elseif elite then GUNMETAL else CHARCOAL
	local lit = if prism then PRISM else NITRO
	local litName = if prism then "PrismGlow" else "NitroGlow"
	local metal, hard = Enum.Material.Metal, Enum.Material.SmoothPlastic
	bit(m, "Head", Vector3.new(1.52, 1.14, 1.52), CFrame.new(0, 0.4, 0.03), BLACK, hard, Enum.PartType.Ball)
	bit(m, "Head", Vector3.new(1.34, 0.66, 0.12), CFrame.new(0, 0.0, -0.66), GLASS, Enum.Material.Glass)
	bit(m, "Head", Vector3.new(1.46, 0.34, 1.34), CFrame.new(0, -0.52, 0.08), BLACK, hard)
	if elite then
		local slit = bit(m, "Head", Vector3.new(1.0, 0.09, 0.05), CFrame.new(0, 0.12, -0.74), lit, Enum.Material.Neon)
		if slit then
			slit.Name = litName -- (NitroGlow: CopTiers pulses these while he's down for his second life)
		end
	end
	if prism then
		-- (The crystal: a cube stood on its corner in the middle of the chest plate.)
		local gem = bit(
			m,
			"UpperTorso",
			Vector3.new(0.34, 0.34, 0.12),
			CFrame.new(0, 0.05, -0.97) * CFrame.Angles(0, 0, math.rad(45)),
			lit,
			Enum.Material.Neon
		)
		if gem then
			gem.Name = litName
		end
	end
	bit(m, "UpperTorso", Vector3.new(2.5, 1.86, 1.56), CFrame.new(0, 0.05, 0), BLACK, hard)
	bit(m, "UpperTorso", Vector3.new(1.74, 1.22, 0.2), CFrame.new(0, 0.12, -0.84), plate, metal)
	bit(m, "UpperTorso", Vector3.new(1.74, 1.3, 0.2), CFrame.new(0, 0.1, 0.84), plate, metal)
	bit(m, "UpperTorso", Vector3.new(1.56, 0.42, 1.34), CFrame.new(0, 1.0, 0.02), BLACK, hard)
	bit(m, "UpperTorso", Vector3.new(1.24, 0.2, 0.04), CFrame.new(0, 0.5, -0.95), STRIP, hard)
	for _, x in { -0.62, 0, 0.62 } do
		bit(m, "UpperTorso", Vector3.new(0.46, 0.5, 0.24), CFrame.new(x, -0.52, -0.86), plate, Enum.Material.Fabric)
	end
	bit(m, "UpperTorso", Vector3.new(0.3, 0.42, 0.18), CFrame.new(0.7, 0.66, -0.8), BLACK, hard)
	-- The pack: the belt's drum (or, the elite's, the canisters).
	bit(m, "UpperTorso", Vector3.new(1.6, 1.5, 0.66), CFrame.new(0, 0.08, 1.26), OLIVE_DARK, Enum.Material.Fabric)
	if elite then
		for _, x in { -0.42, 0.42 } do
			local across = CFrame.Angles(0, 0, math.rad(90))
			bit(
				m,
				"UpperTorso",
				Vector3.new(1.3, 0.5, 0.5),
				CFrame.new(x, 0.1, 1.72) * across,
				plate,
				metal,
				Enum.PartType.Cylinder
			)
			local band = bit(
				m,
				"UpperTorso",
				Vector3.new(0.16, 0.54, 0.54),
				CFrame.new(x, 0.42, 1.72) * across,
				lit,
				Enum.Material.Neon,
				Enum.PartType.Cylinder
			)
			if band then
				band.Name = litName
			end
		end
	end
	for _, side in { "Left", "Right" } do
		local out = if side == "Left" then -1 else 1
		bit(m, side .. "UpperArm", Vector3.new(1.3, 0.78, 1.34), CFrame.new(out * 0.1, 0.4, 0), BLACK, hard)
		bit(m, side .. "UpperArm", Vector3.new(0.3, 0.6, 1.0), CFrame.new(out * 0.62, 0.3, 0), plate, metal)
		bit(m, side .. "LowerArm", Vector3.new(1.12, 0.72, 1.12), CFrame.new(0, 0.05, 0), plate, hard)
		bit(m, side .. "UpperLeg", Vector3.new(1.08, 0.9, 0.3), CFrame.new(0, 0.05, -0.5), plate, metal)
		bit(m, side .. "UpperLeg", Vector3.new(0.3, 0.8, 0.9), CFrame.new(out * 0.56, 0.05, 0), plate, metal)
		bit(m, side .. "LowerLeg", Vector3.new(1.12, 0.52, 0.56), CFrame.new(0, 0.5, -0.4), BLACK, hard)
		bit(m, side .. "LowerLeg", Vector3.new(1.04, 0.86, 0.3), CFrame.new(0, -0.2, -0.48), plate, metal)
	end
	bit(m, "LowerTorso", Vector3.new(2.34, 0.42, 1.34), CFrame.new(0, 0.12, 0), BLACK, hard)
	torch(m, 52, 30)
	-- Jacked: all of it, the plates with him. (His hips' height off the floor with it, if the
	-- engine didn't work that out for itself.)
	if scale > 1.001 then
		local h = m:FindFirstChildOfClass("Humanoid")
		local hip = if h then h.HipHeight else 0
		pcall(function()
			m:ScaleTo(m:GetScale() * scale)
		end)
		if h and math.abs(h.HipHeight - hip) < 0.001 then
			h.HipHeight = hip * scale
		end
	end
end

-- kind "Super" / "Elite" / "Prism": `scale` times anyone else's size (Career/CopTiers' SUPER_SCALE).
function Police.dress(kind: string, scale: number?): (Model) -> ()
	if kind == "Tactical" then
		return tactical
	end
	if kind == "Super" or kind == "Elite" or kind == "Prism" then
		return function(m: Model)
			super(m, scale or 1, kind)
		end
	end
	local lit = kind ~= "Station"
	return function(m: Model)
		patrol(m, lit)
	end
end

return Police
