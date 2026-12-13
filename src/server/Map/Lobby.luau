-- Cozy campfire lobby, far from the school. Players gather here, get into one of the camp tents
-- around the edge of the clearing with their friends (server/Tents reads the Tents returned
-- below: who's in, the host's night/mode, leaving), and troll each other before heading out.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Build = require(script.Parent.Build)
local Nature = require(script.Parent.Nature)

local Lobby = {}

-- The clearing's ground (where every part here stands). Smooth terrain settles its surface half
-- a voxel (2 studs) above where a fill stops, so the terrain is filled up to SOIL, 2 below.
-- (A raycast in the same frame as a terrain write misses it, so nothing here can measure the
-- ground while building; Props' lobby fallback assumes y = 2 too.)
local CENTER = Vector3.new(0, 2, 1600)
local SOIL = CENTER - Vector3.new(0, 2, 0)
local RADIUS = 60

-- Party tents ----------------------------------------------------------------------------------
-- Walk-in canvas wall tents, doors facing the fire. Each is CreatorStore.LobbyTent (DevCrispy's
-- "camp tent" mesh from the Creator Store, sanitized into assets/CreatorStore.rbxm, scaled so
-- four people stand inside, double-sided so the canvas still reads from within) with its left
-- door flap tied open. The mesh is only looked at: invisible walls and roof slopes just inside
-- it are what you bump into. Without the asset, a ridge tent built from parts stands in (same
-- footprint, door in the middle). Inside: a ground sheet, two bedrolls and a lantern on a
-- crate (Props adds a pack). Everything stands on the ground or on something that does.
local TENT_W, TENT_D, TENT_H = 12, 13.6, 9.1 -- wall to wall, gable to gable, ridge height
local TENT_EAVE = 2.8 -- the mesh tent's canvas walls, under the eaves
local TENT_DOOR = { 0.3, 3.3 } -- the mesh tent's open flap: base-space x across the front gable
local TENT_RING = 43 -- centre distance from the fire (outside the string-light poles at 30)
local TENT_ANGLES = { 39, 73, 107, 141 } -- degrees, across the fire from the spawn; guy ropes clear
local CANVAS = { -- the part-built stand-in's canvas, one per tent
	Color3.fromRGB(150, 112, 62), -- ochre
	Color3.fromRGB(88, 104, 72), -- faded olive
	Color3.fromRGB(132, 66, 44), -- rust
	Color3.fromRGB(78, 90, 108), -- dusty blue
}
-- What the mesh tent's canvas is, as far as anyone's body is concerned.
local WALL = { Name = "TentWall", Transparency = 1, CanQuery = false, CanTouch = false, CastShadow = false }
local INVISIBLE = {
	Transparency = 1,
	CanCollide = false,
	CanQuery = false,
	CanTouch = false,
	CastShadow = false,
}

local function tentTemplate(): Model?
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local tpl = store and store:FindFirstChild("LobbyTent")
	return if tpl and tpl:IsA("Model") then tpl else nil
end

-- A box running from a to b (both in `base` space, same z): `thick` across, `depth` along Z.
local function slab(parent: Instance, base: CFrame, a: Vector3, b: Vector3, thick: number, depth: number, props)
	local d = b - a
	local p = Build.part(props)
	p.Size = Vector3.new(d.Magnitude, thick, depth)
	p.CFrame = base * CFrame.new((a + b) / 2) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X))
	p.Parent = parent
	return p
end

-- A right-triangle wall in the plane z (base space): its upright edge at x = xTall (height h),
-- sloping down to the ground at x = xLow. (A WedgePart's slope rises toward its local +Z.)
local function triangle(parent: Instance, base: CFrame, xTall: number, xLow: number, z: number, h: number, props)
	local s = if xTall > xLow then 1 else -1
	local w = Build.new("WedgePart", props)
	w.Size = Vector3.new(0.25, h, math.abs(xTall - xLow))
	w.CFrame = base * CFrame.fromMatrix(Vector3.new((xTall + xLow) / 2, h / 2, z), Vector3.new(0, 0, -s), Vector3.yAxis)
	w.Parent = parent
	return w
end

-- An upright cylinder standing on the ground at (x, z) in base space.
local function upright(parent: Instance, base: CFrame, x: number, z: number, h: number, d: number, props)
	local p = Build.part(props)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(h, d, d)
	p.CFrame = base * CFrame.new(x, h / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
	p.Parent = parent
	return p
end

-- The Creator Store tent and the walls it stands for: both canvas sides, the roof from ridge to
-- eave (a jump inside stops at it), the closed back, and the front either side of the open
-- flap. Returns the ridge (the countdown hangs over it) and the door's centre x and width.
local function meshShell(m: Model, base: CFrame, tpl: Model): (BasePart, number, number)
	local W, D, H = TENT_W, TENT_D, TENT_H
	local shell = tpl:Clone()
	shell.Name = "Canvas"
	shell:PivotTo(base)
	shell.Parent = m
	local function wall(size: Vector3, x: number, y: number, z: number)
		local p = Build.part(WALL)
		p.Size = size
		p.CFrame = base * CFrame.new(x, y, z)
		p.Parent = m
	end
	for _, s in { -1, 1 } do
		wall(Vector3.new(0.4, TENT_EAVE + 0.2, D), s * (W / 2 + 0.1), (TENT_EAVE + 0.2) / 2, 0)
		slab(m, base, Vector3.new(0, H - 0.2, 0), Vector3.new(s * (W / 2 + 0.3), TENT_EAVE - 0.1, 0), 0.4, D, WALL)
	end
	wall(Vector3.new(W, H, 0.4), 0, H / 2, D / 2 + 0.1)
	local a, b = TENT_DOOR[1], TENT_DOOR[2]
	wall(Vector3.new(a + W / 2, H, 0.4), (a - W / 2) / 2, H / 2, -D / 2 - 0.1)
	wall(Vector3.new(W / 2 - b, H, 0.4), (b + W / 2) / 2, H / 2, -D / 2 - 0.1)
	local ridge = Build.part(INVISIBLE)
	ridge.Name = "Ridge"
	ridge.Size = Vector3.new(0.4, 0.4, D)
	ridge.CFrame = base * CFrame.new(0, H, 0)
	ridge.Parent = m
	return ridge, (a + b) / 2, b - a
end

-- The stand-in: two canvas slopes, a closed back, tied-back door flaps, A-frame poles under a
-- ridge pole, and guy ropes to stakes. Same returns as meshShell.
local function partShell(m: Model, index: number, base: CFrame, rng: Random): (BasePart, number, number)
	local W, D, H = TENT_W, TENT_D, TENT_H
	local canvas = CANVAS[(index - 1) % #CANVAS + 1]
	local shade = canvas:Lerp(Color3.new(0, 0, 0), 0.2)
	local wood = Color3.fromRGB(70, 52, 34)
	local cord = Color3.fromRGB(150, 138, 110)
	local function at(x: number, y: number, z: number): Vector3
		return (base * CFrame.new(x, y, z)).Position
	end
	local thin = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	-- Canvas slopes, ridge to eave, overhanging both ends a little.
	for _, s in { -1, 1 } do
		slab(m, base, Vector3.new(0, H + 0.12, 0), Vector3.new(s * (W / 2 + 0.25), -0.05, 0), 0.25, D + 1, {
			Name = "Canvas",
			Color = if s > 0 then shade else canvas,
			Material = Enum.Material.Fabric,
		})
	end
	-- Closed back; at the door, flaps tied back to leave the middle open.
	for _, s in { -1, 1 } do
		triangle(m, base, 0, s * W / 2, D / 2, H, { Name = "Back", Color = shade, Material = Enum.Material.Fabric })
		triangle(m, base, s * W / 4, s * W / 2, -D / 2, H / 2, {
			Name = "Flap",
			Color = canvas,
			Material = Enum.Material.Fabric,
		})
		upright(m, base, s * W / 4, -D / 2 - 0.2, H / 2, 0.55, {
			Name = "FlapRoll",
			Color = canvas:Lerp(Color3.new(1, 1, 1), 0.06),
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
	end
	-- A-frame poles at both ends, tracing the canvas edge up to the ridge pole they hold.
	local ridgeY = H - 0.25
	for _, z in { -D / 2 - 0.3, D / 2 + 0.3 } do
		for _, s in { -1, 1 } do
			Nature.limb(m, at(s * W / 2, -0.1, z), at(0, ridgeY + 0.15, z), 0.26, wood, {
				Name = "Pole",
				CanCollide = false,
			})
		end
	end
	local ridge = Nature.limb(m, at(0, ridgeY, -D / 2 - 0.45), at(0, ridgeY, D / 2 + 0.45), 0.3, wood, {
		Name = "Ridge",
		CanCollide = false,
	})
	-- Guy ropes from the corners (and the back of the ridge) out to stakes in the ground.
	local function guy(from: Vector3, x: number, z: number)
		local stake = at(x, 0, z)
		Build.part({
			Name = "Stake",
			Size = Vector3.new(0.2, 0.8, 0.2),
			CFrame = CFrame.new(stake + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, rng:NextNumber() * 3, 0),
			Color = Color3.fromRGB(96, 74, 50),
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = m,
		})
		Nature.limb(m, from, stake + Vector3.new(0, 0.6, 0), 0.07, cord, thin).Name = "GuyRope"
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			guy(at(sx * W / 2, 0.55, sz * (D / 2 + 0.3)), sx * (W / 2 + 1.8), sz * (D / 2 + 2.2))
		end
	end
	guy(at(0, ridgeY, D / 2 + 0.45), 0, D / 2 + 4.5)
	return ridge, 0, W / 2
end

local function buildTent(parent: Instance, index: number, base: CFrame, rng: Random, tpl: Model?)
	local W, D, H = TENT_W, TENT_D, TENT_H
	local m = Build.model("Tent" .. index, parent)
	local wood = Color3.fromRGB(70, 52, 34)
	local function at(x: number, y: number, z: number): Vector3
		return (base * CFrame.new(x, y, z)).Position
	end
	local ridge, doorX, doorW
	if tpl then
		ridge, doorX, doorW = meshShell(m, base, tpl)
	else
		ridge, doorX, doorW = partShell(m, index, base, rng)
	end

	Build.part({
		Name = "Floor",
		Size = Vector3.new(W - 0.6, 0.2, D - 0.4),
		CFrame = base * CFrame.new(0, 0.1, 0),
		Color = Color3.fromRGB(58, 60, 46),
		Material = Enum.Material.Fabric,
		Parent = m,
	})
	-- Inside: two bedrolls along the walls, a crate with the lantern at the back.
	for i, s in { -1, 1 } do
		local roll = Build.part({
			Name = "Bedroll",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(5.4, 0.85, 0.85),
			CFrame = base * CFrame.new(s * 3.4, 0.62, 0.8) * CFrame.Angles(0, math.pi / 2, 0),
			Color = if i == 1 then Color3.fromRGB(96, 40, 36) else Color3.fromRGB(52, 70, 58),
			Material = Enum.Material.Fabric,
			CanCollide = false,
			Parent = m,
		})
		Build.part({
			Name = "Pillow",
			Size = Vector3.new(1.3, 0.45, 0.9),
			CFrame = roll.CFrame * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(0, 0.1, 2.3),
			Color = Color3.fromRGB(170, 160, 140),
			Material = Enum.Material.Fabric,
			CanCollide = false,
			Parent = m,
		})
	end
	local crateCF = base * CFrame.new(-2.9, 0.8, D / 2 - 1.3)
	Build.part({
		Name = "Crate",
		Size = Vector3.new(1.6, 1.2, 1.4),
		CFrame = crateCF,
		Color = Color3.fromRGB(110, 84, 54),
		Material = Enum.Material.WoodPlanks,
		Parent = m,
	})
	local lantern =
		Nature.lantern(m, crateCF * CFrame.new(0, 0.6, 0), Color3.fromRGB(255, 168, 86), 12, { brightness = 0.6 })
	-- Brighter while someone's inside (server/Tents), so a party's tent glows out of its door.
	-- (Its own light, not the lantern's: the client flickers FlameLights from their first value.)
	local occupied = Build.new("PointLight", {
		Name = "Occupied",
		Color = Color3.fromRGB(255, 170, 96),
		Range = 16,
		Brightness = 0.9,
		Shadows = true,
		Enabled = false,
		Parent = lantern:FindFirstChild("Glow"),
	})

	-- Sign out front beside the door, with a lantern on the post: the tent's name and who's in
	-- it. Tall enough to read over the grass from across the clearing.
	local postX, postZ = if doorX > 0 then -4.2 else W / 2 + 1.4, -D / 2 - 2.2
	upright(m, base, postX, postZ, 6.2, 0.4, { Name = "SignPost", Color = wood, Material = Enum.Material.Wood })
	local plank = Build.part({
		Name = "Sign",
		Size = Vector3.new(3.8, 2.6, 0.2),
		CFrame = base * CFrame.new(postX, 4.5, postZ - 0.3),
		Color = Color3.fromRGB(44, 34, 24),
		Material = Enum.Material.Wood,
		Parent = m,
	})
	local sign = Build.label(plank, "TENT " .. index, {
		TextColor3 = Color3.fromRGB(226, 210, 180),
		LightInfluence = 0.25,
	})
	Nature.lantern(
		m,
		base * CFrame.new(postX, 6.2, postZ),
		Color3.fromRGB(255, 176, 96),
		10,
		{ shadows = false, brightness = 0.9 }
	)

	-- The door: walk up to it and you're in (server/Tents). The marker part is invisible.
	local door = Build.part({
		Name = "Door",
		Size = Vector3.new(doorW + 1, 5, 0.4),
		CFrame = base * CFrame.new(doorX, 2.5, -D / 2 - 0.7),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = m,
	})
	door:SetAttribute("Floating", true)
	-- Countdown over the ridge while a party is leaving.
	local board = Build.new("BillboardGui", {
		Name = "Countdown",
		Size = UDim2.fromOffset(260, 60),
		StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0),
		MaxDistance = 90,
		LightInfluence = 0,
		Adornee = ridge,
		Parent = ridge,
	})
	local countdown = Build.new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.Oswald,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(232, 224, 210),
		TextStrokeTransparency = 0.4,
		Text = "",
		Parent = board,
	})

	-- Where people stand inside (between the bedrolls, facing out of the door, heads clear of
	-- the canvas) and where leaving puts them (out past the door's reach: server/Tents DOOR_REACH).
	local slots = {}
	for _, p in { { -1.5, 3 }, { 1.5, 3 }, { -1.5, -0.2 }, { 1.5, -0.2 } } do
		local pos = at(p[1], 3, p[2])
		table.insert(slots, CFrame.lookAt(pos, pos + base.LookVector))
	end
	local out = at(doorX, 3, -D / 2 - 6.5)

	return {
		Id = "Tent" .. index,
		Index = index,
		Name = "Tent " .. index,
		Model = m,
		Base = base,
		Width = W,
		Depth = D,
		Height = H,
		Door = door,
		Sign = sign:FindFirstChildOfClass("TextLabel"),
		Countdown = countdown,
		Occupied = occupied,
		Slots = slots,
		Exit = CFrame.lookAt(out, out + base.LookVector),
	}
end

-- Repaints the soil's top layer (the voxels just under the ground) within `radius` of `at`, by
-- flat distance to each voxel's centre, occupancy untouched: it never raises the ground. (Terrain's
-- own Fill* repaints only voxels wholly inside the shape: a radius-11.5 cylinder recolours barely
-- 5 studs out, which is how grass came up through the tents and around their signs.)
local function paint(t: Terrain, at: Vector3, radius: number, material: Enum.Material)
	local lo = Vector3.new(math.floor((at.X - radius) / 4) * 4, SOIL.Y - 4, math.floor((at.Z - radius) / 4) * 4)
	local hi = Vector3.new(math.ceil((at.X + radius) / 4) * 4, SOIL.Y, math.ceil((at.Z + radius) / 4) * 4)
	local region = Region3.new(lo, hi)
	local mats, occ = t:ReadVoxels(region, 4)
	for x = 1, #mats do
		for z = 1, #mats[x][1] do
			local dx, dz = lo.X + (x - 0.5) * 4 - at.X, lo.Z + (z - 0.5) * 4 - at.Z
			if dx * dx + dz * dz <= radius * radius and occ[x][1][z] > 0 then
				mats[x][1][z] = material
			end
		end
	end
	t:WriteVoxels(region, 4, mats, occ)
end

-- The camp notice board -------------------------------------------------------------------------
-- Weathered MISSING posters, one per night, in Config.Nights order (Read: the story behind it).
-- Each photo hides a pale smiling face (Frame "Smile", off): client LobbyOmens shows it on the
-- posters of the nights you've lived through. Nothing else changes, and nobody says why.
local NOTICES = {
	{
		head = "MISSING",
		body = "WILLOW CREEK ELEMENTARY\nThe Field Day children\nLast seen June 12, 1987",
		read = "A school photo, the faces bleached to nothing. In felt pen: "
			.. '"COACH SAYS HE SAW HIM AT THE PARTY. NOBODY LISTENS TO COACH."',
	},
	{
		head = "WANTED",
		body = "NIGHT WORK\nDrivers, movers, no questions\nCash every morning",
		read = "A flyer with a phone number on tear-off strips. All of them are gone but one. "
			.. 'Under the number, in pencil: "WE LEAVE AT ELEVEN. BE IN THE TRUCK."',
	},
}

local PAPER = Color3.fromRGB(206, 194, 160)
local INK = Color3.fromRGB(40, 30, 24)

local function noticeBoard(model: Instance, base: CFrame)
	local m = Build.model("NoticeBoard", model)
	local wood = Color3.fromRGB(70, 52, 36)
	for _, x in { -4.1, 4.1 } do
		Build.part({
			Name = "Post",
			Size = Vector3.new(0.6, 8.6, 0.6),
			CFrame = base * CFrame.new(x, 4.3, 0),
			Color = wood,
			Material = Enum.Material.Wood,
			Parent = m,
		})
	end
	local cork = Build.part({
		Name = "Cork",
		Size = Vector3.new(8, 4.6, 0.3),
		CFrame = base * CFrame.new(0, 4.9, 0),
		Color = Color3.fromRGB(150, 112, 70),
		Material = Enum.Material.Cardboard,
		Parent = m,
	})
	local header = Build.part({
		Name = "Header",
		Size = Vector3.new(8.4, 0.9, 0.3),
		CFrame = base * CFrame.new(0, 7.7, 0),
		Color = Color3.fromRGB(52, 38, 26),
		Material = Enum.Material.WoodPlanks,
		Parent = m,
	})
	Build.label(header, "CAMP NOTICES", { Font = Enum.Font.SpecialElite, TextColor3 = Color3.fromRGB(196, 176, 130) })
	for _, side in { -1, 1 } do
		Build.part({
			Name = "Roof",
			Size = Vector3.new(4.8, 0.2, 1.6),
			CFrame = base * CFrame.new(side * 2.2, 8.65, 0) * CFrame.Angles(0, 0, math.rad(-side * 16)),
			Color = Color3.fromRGB(56, 44, 34),
			Material = Enum.Material.WoodPlanks,
			Parent = m,
		})
	end
	local rng = Random.new(1987)
	for i, n in NOTICES do
		local x = ((#NOTICES - 1) / 2 - (i - 1)) * 2.4 -- (centred, left to right as you face it: +X is your left)
		local poster = Build.part({
			Name = "Poster",
			Size = Vector3.new(1.7, 2.4, 0.03),
			CFrame = cork.CFrame * CFrame.new(x, -0.05, -0.17) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-4, 4))),
			Color = PAPER:Lerp(Color3.fromRGB(170, 150, 110), rng:NextNumber() * 0.6),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CastShadow = false,
			Parent = m,
		})
		poster:SetAttribute("Night", i)
		for _, px in { -0.72, 0.72 } do -- (in the corners, clear of the headline)
			Build.part({
				Name = "Pin",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.12, 0.12, 0.12),
				CFrame = poster.CFrame * CFrame.new(px, 1.1, -0.04),
				Color = Color3.fromRGB(170, 40, 34),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				Parent = m,
			})
		end
		local gui = Build.new("SurfaceGui", {
			Face = Enum.NormalId.Front,
			SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
			PixelsPerStud = 60,
			LightInfluence = 1,
			Parent = poster,
		})
		local function text(t: string, y: number, h: number, font: Enum.Font, color: Color3)
			Build.new("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromScale(0.06, y),
				Size = UDim2.fromScale(0.88, h),
				Text = t,
				TextScaled = true,
				Font = font,
				TextColor3 = color,
				Parent = gui,
			})
		end
		text(n.head, 0.03, 0.12, Enum.Font.SpecialElite, Color3.fromRGB(150, 30, 26))
		-- The photo: a sepia rectangle with a row of shoulders, and (hidden) the smile.
		local photo = Build.new("Frame", {
			Name = "Photo",
			Position = UDim2.fromScale(0.12, 0.17),
			Size = UDim2.fromScale(0.76, 0.42),
			BackgroundColor3 = Color3.fromRGB(96, 82, 62),
			BorderSizePixel = 0,
			ClipsDescendants = true,
			Parent = gui,
		})
		for k = 0, 3 do
			local px = 0.08 + k * 0.23
			Build.new("Frame", {
				Position = UDim2.fromScale(px, 0.55),
				Size = UDim2.fromScale(0.17, 0.5),
				BackgroundColor3 = Color3.fromRGB(64, 54, 42),
				BorderSizePixel = 0,
				Parent = photo,
			})
			local head = Build.new("Frame", {
				Position = UDim2.fromScale(px + 0.02, 0.3),
				Size = UDim2.fromScale(0.13, 0.26),
				BackgroundColor3 = Color3.fromRGB(150, 132, 104),
				BackgroundTransparency = 0.35,
				BorderSizePixel = 0,
				Parent = photo,
			})
			Build.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = head })
		end
		local smile = Build.new("Frame", {
			Name = "Smile",
			Visible = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(rng:NextNumber(0.3, 0.8), 0.24),
			Size = UDim2.fromScale(0.17, 0.3),
			BackgroundColor3 = Color3.fromRGB(226, 220, 204),
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			Parent = photo,
		})
		Build.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = smile })
		for _, ex in { 0.3, 0.7 } do
			local eye = Build.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(ex, 0.4),
				Size = UDim2.fromScale(0.2, 0.14),
				BackgroundColor3 = Color3.fromRGB(150, 18, 14),
				BorderSizePixel = 0,
				Parent = smile,
			})
			Build.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = eye })
		end
		for k = -2, 2 do
			Build.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + k * 0.13, 0.68 + (k * k) * -0.025),
				Size = UDim2.fromScale(0.14, 0.06),
				Rotation = k * 14,
				BackgroundColor3 = Color3.fromRGB(30, 10, 10),
				BorderSizePixel = 0,
				Parent = smile,
			})
		end
		text(n.body, 0.62, 0.32, Enum.Font.SpecialElite, INK)
		local prompt = Build.new("ProximityPrompt", {
			ActionText = "Read",
			ObjectText = "Notice",
			HoldDuration = 0,
			MaxActivationDistance = 8,
			RequiresLineOfSight = false,
			Parent = poster,
		})
		prompt.Triggered:Connect(function(player)
			Net.Event:FireClient(player, "Notify", n.read, PAPER)
		end)
	end
	return m
end

function Lobby.build(parent: Instance)
	local rng = Random.new(99)
	local model = Build.model("Lobby", parent)
	local t = workspace.Terrain
	t:FillBlock(CFrame.new(SOIL + Vector3.new(0, -6, 0)), Vector3.new(320, 12, 320), Enum.Material.Grass)
	-- Trampled dirt around the fire, leaf litter under the trees, a ring of low hills behind.
	paint(t, CENTER, 24, Enum.Material.Ground)
	paint(t, CENTER, 7, Enum.Material.Mud)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2 + rng:NextNumber() * 0.3
		local r = RADIUS + 18 + rng:NextNumber() * 40
		t:FillCylinder(
			CFrame.new(SOIL + Vector3.new(math.cos(a) * r, -2, math.sin(a) * r)),
			4,
			10 + rng:NextNumber() * 12,
			Enum.Material.LeafyGrass
		)
	end
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2 + rng:NextNumber() * 0.4
		local r = 150 + rng:NextNumber() * 20
		local hr = 34 + rng:NextNumber() * 18
		t:FillBall(
			SOIL + Vector3.new(math.cos(a) * r, -(hr - 10 - rng:NextNumber() * 14), math.sin(a) * r),
			hr,
			Enum.Material.Grass
		)
	end

	-- Campfire.
	local fire = Build.model("Campfire", model)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		Build.part({
			Size = Vector3.new(1.4, 1, 1.4),
			CFrame = CFrame.new(CENTER + Vector3.new(math.cos(a) * 3, 0.4, math.sin(a) * 3)) * CFrame.Angles(0, a, 0),
			Color = Color3.fromRGB(80, 80, 80),
			Material = Enum.Material.Slate,
			Parent = fire,
		})
	end
	for i = 0, 3 do
		local a = i / 4 * math.pi
		Build.part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(4, 0.8, 0.8),
			CFrame = CFrame.new(CENTER + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, a, math.rad(12)),
			Color = Color3.fromRGB(60, 40, 26),
			Material = Enum.Material.Wood,
			Parent = fire,
		})
	end
	-- Teepee of split logs leaning into the flames.
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + 0.2
		Nature.limb(
			fire,
			CENTER + Vector3.new(math.cos(a) * 2.1, 0.2, math.sin(a) * 2.1),
			CENTER + Vector3.new(math.cos(a) * 0.25, 3.1, math.sin(a) * 0.25),
			0.5,
			Color3.fromRGB(48, 32, 22),
			{ CanCollide = false, CastShadow = false }
		)
	end
	local bed = Nature.deco({
		Name = "EmberBed",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.35, 3.6, 3.6),
		CFrame = CFrame.new(CENTER + Vector3.new(0, 0.18, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(220, 80, 24),
		Material = Enum.Material.Neon,
		Parent = fire,
	})
	local emberGlow = Build.new("PointLight", {
		Name = "EmberGlow",
		Color = Color3.fromRGB(255, 96, 34),
		Range = 14,
		Brightness = 1.1,
		Shadows = false,
		Parent = bed,
	})
	emberGlow:SetAttribute("Flicker", 0.4)
	CollectionService:AddTag(emberGlow, "FlameLight")
	local core = Build.part({
		Name = "Core",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(CENTER + Vector3.new(0, 1.2, 0)),
		Transparency = 1,
		CanCollide = false,
		Parent = fire,
	})
	Build.new("Fire", {
		Size = 6,
		Heat = 9,
		Color = Color3.fromRGB(255, 130, 40),
		SecondaryColor = Color3.fromRGB(255, 60, 20),
		Parent = core,
	})
	local fireLight = Build.new("PointLight", {
		Name = "FireLight",
		Color = Color3.fromRGB(255, 138, 58),
		Range = 44,
		Brightness = 2.4,
		Shadows = true,
		Parent = core,
	})
	-- The client flickers every "FlameLight" (brightness, range and a little colour drift).
	fireLight:SetAttribute("Flicker", 0.28)
	CollectionService:AddTag(fireLight, "FlameLight")
	Build.new("ParticleEmitter", {
		Name = "Sparks",
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 80, 20)),
		LightEmission = 1,
		LightInfluence = 0,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(1, 0.05),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.7, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(1.4, 2.8),
		Rate = 7,
		Speed = NumberRange.new(3, 6),
		SpreadAngle = Vector2.new(25, 25),
		Acceleration = Vector3.new(0.6, 1.5, 0.3),
		Drag = 0.6,
		RotSpeed = NumberRange.new(-90, 90),
		Parent = core,
	})
	Build.new(
		"Smoke",
		{ Opacity = 0.05, RiseVelocity = 4, Size = 4, Color = Color3.fromRGB(60, 60, 60), Parent = core }
	)

	-- (Somewhere to sit: the detailed log bench and camp chairs in Map/Props, with Sit prompts.)

	-- (No how-to-play, title board or shop stall: players work it out, trolls and guns are bought
	-- from the hotbar, and the game doesn't announce what's out in the woods.)

	-- Party tents around the far edge of the clearing, doors to the fire (you spawn facing them).
	local tents = {}
	local tentFolder = Build.folder("Tents", model)
	local tentTpl = tentTemplate()
	if not tentTpl then
		warn("[Lobby] ServerStorage.CreatorStore.LobbyTent is missing: part-built tents instead")
	end
	local doorX = if tentTpl then (TENT_DOOR[1] + TENT_DOOR[2]) / 2 else 0
	for i, deg in TENT_ANGLES do
		local a = math.rad(deg)
		-- (On the clearing's flat ground: see CENTER for why it isn't measured.)
		local spot = CENTER + Vector3.new(math.cos(a) * TENT_RING, 0, -math.sin(a) * TENT_RING)
		local base = CFrame.lookAt(spot, CENTER)
		-- Bare earth under the tent, its guy ropes and its sign, so no grass grows through them.
		paint(t, spot, 11.5, Enum.Material.Ground)
		local door = base * CFrame.new(doorX, 0, -TENT_D / 2 - 2.5)
		-- A trodden approach from the fire ring to the door, so nothing hides the sign from the
		-- fire, and mud where everyone's feet go in.
		for k = 1, 4 do
			paint(
				t,
				(base * CFrame.new(doorX - 1.5, 0, -TENT_D / 2 - k * 2.6)).Position,
				5.6 - k * 0.4,
				Enum.Material.Ground
			)
		end
		paint(t, door.Position, 3.2, Enum.Material.Mud)
		table.insert(tents, buildTent(tentFolder, i, base, rng, tentTpl))
	end

	-- String lights between poles around the clearing.
	local poles = {}
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local p = CENTER + Vector3.new(math.cos(a) * 30, 0, math.sin(a) * 30)
		Build.part({
			Size = Vector3.new(0.5, 10, 0.5),
			CFrame = CFrame.new(p + Vector3.new(0, 5, 0)),
			Color = Color3.fromRGB(60, 44, 30),
			Material = Enum.Material.Wood,
			Parent = model,
		})
		table.insert(poles, p + Vector3.new(0, 9.6, 0))
	end
	for i = 1, #poles do
		local a, b = poles[i], poles[i % #poles + 1]
		-- The wire itself: the bulbs hang on it, so nothing floats.
		local function sag(f: number): Vector3
			return a:Lerp(b, f) - Vector3.new(0, math.sin(f * math.pi) * 1.6, 0)
		end
		for k = 0, 5 do
			Nature.limb(model, sag(k / 6), sag((k + 1) / 6), 0.07, Color3.fromRGB(24, 24, 22), {
				Name = "Wire",
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
			})
		end
		for k = 1, 5 do
			local t2 = k / 6
			local p = a:Lerp(b, t2) - Vector3.new(0, math.sin(t2 * math.pi) * 1.6, 0)
			local bulb = Build.part({
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.5, 0.5, 0.5),
				CFrame = CFrame.new(p),
				Color = Color3.fromHSV((i * 5 + k) % 6 / 6, 0.5, 1),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
			if k == 3 then
				Build.new("PointLight", { Color = bulb.Color, Range = 10, Brightness = 0.5, Parent = bulb })
			end
		end
	end

	-- Moonlight finding gaps in the canopy: a few soft, cool, shadowless shafts just inside the
	-- treeline, so the woods around the camp read as very dark rather than black. Shadowless
	-- because a shadowed one is swallowed whole by the canopy above it.
	for _, spec in { { 15, 48 }, { 70, 56 }, { 125, 46 }, { 180, 52 }, { 235, 58 }, { 290, 50 }, { 335, 62 } } do
		local a = math.rad(spec[1])
		local at = CENTER + Vector3.new(math.cos(a) * spec[2], 0, math.sin(a) * spec[2])
		local holder = Build.part({
			Name = "MoonShaft",
			Size = Vector3.new(0.2, 0.2, 0.2),
			CFrame = CFrame.lookAt(at + Vector3.new(4, 26, 2), at),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = model,
		})
		Build.new("SpotLight", {
			Face = Enum.NormalId.Front,
			Angle = 55,
			Range = 40,
			Brightness = 2.2,
			Shadows = false,
			Color = Color3.fromRGB(150, 172, 220),
			Parent = holder,
		})
	end

	-- Ring of trees outside the clearing + invisible boundary.
	local trees = Build.folder("Trees", model)
	for _ = 1, 66 do
		local a = rng:NextNumber() * math.pi * 2
		local r = RADIUS + 6 + rng:NextNumber() * 64
		Nature.randomTree(trees, CENTER + Vector3.new(math.cos(a) * r, -0.4, math.sin(a) * r), rng)
	end
	for _ = 1, 24 do
		local a = rng:NextNumber() * math.pi * 2
		local r = RADIUS + 2 + rng:NextNumber() * 40
		Nature.undergrowth(trees, CENTER + Vector3.new(math.cos(a) * r, -0.5, math.sin(a) * r), rng)
	end
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + 1.1
		Nature.fallenLog(trees, CENTER + Vector3.new(math.cos(a) * (RADIUS + 10), 0, math.sin(a) * (RADIUS + 10)), rng)
	end
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		local p = CENTER + Vector3.new(math.cos(a) * RADIUS, 20, math.sin(a) * RADIUS)
		Build.part({
			Name = "Boundary",
			Size = Vector3.new(18, 60, 2),
			CFrame = CFrame.lookAt(p, Vector3.new(CENTER.X, 20, CENTER.Z)),
			Transparency = 1,
			CastShadow = false,
			Parent = model,
		})
	end
	for _ = 1, 10 do
		local a = rng:NextNumber() * math.pi * 2
		Nature.bush(model, CENTER + Vector3.new(math.cos(a) * (RADIUS - 6), 0, math.sin(a) * (RADIUS - 6)), rng, false)
	end

	-- Across the fire from the tents, so you spawn looking at them.
	local spawn = Build.new("SpawnLocation", {
		Name = "LobbySpawn",
		Size = Vector3.new(10, 1, 5),
		CFrame = CFrame.new(CENTER + Vector3.new(0, -0.45, 17)),
		Transparency = 1,
		CanCollide = false,
		Anchored = true,
		Neutral = true,
		Duration = 0,
		Parent = model,
	})
	for _, d in spawn:GetChildren() do
		if d:IsA("Decal") then
			d:Destroy()
		end
	end

	-- The notice board, at the clearing's east edge by the first tent, facing the fire.
	do
		local at = CENTER + Vector3.new(42, -2, -3)
		noticeBoard(model, CFrame.lookAt(at, Vector3.new(CENTER.X, at.Y, CENTER.Z)))
		-- A trodden patch in front, so the grass doesn't hide the posters.
		local toFire = (Vector3.new(CENTER.X, at.Y, CENTER.Z) - at).Unit
		paint(t, at, 5.5, Enum.Material.Ground)
		paint(t, at + toFire * 5, 6, Enum.Material.Ground)
		paint(t, at + toFire * 10, 4.5, Enum.Material.Ground)
	end

	-- The thing at the treeline (client LobbyOmens): a still copy of the teacher (TeacherRig.statue),
	-- which each client clones for itself now and then.
	local ok, watcher = pcall(function()
		local statue = require(script.Parent.Parent.TeacherRig).statue(CFrame.new(0, -400, 0))
		if statue then
			statue.Name = "LobbyWatcher"
			statue.Parent = ReplicatedStorage
		end
		return statue
	end)
	if not ok then
		warn("[Lobby] no watcher:", watcher)
	end

	return {
		Model = model,
		Center = CENTER,
		Spawn = spawn,
		SpawnCFrame = CFrame.lookAt(CENTER + Vector3.new(0, 3.5, 17), CENTER + Vector3.new(0, 3.5, 0)),
		Tents = tents,
	}
end

return Lobby
