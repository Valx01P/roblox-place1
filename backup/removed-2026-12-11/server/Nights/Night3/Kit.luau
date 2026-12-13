-- ModuleScript → Server.Nights.Night3.Kit
-- Part helpers for Blackwick Isle: stone, wax, bone, cloth. Everything is anchored; decorative
-- bits ("deco") never collide, never block raycasts and cast no shadows.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Nights.Night3)
local Build = require(script.Parent.Parent.Parent.Map.Build)

local Kit = {}

local O = Data.Layout.Origin
Kit.O = O
Kit.BF = Data.Layout.BF
Kit.TF = Data.Layout.TF
Kit.Build = Build

-- Local (night-space) → world.
function Kit.W(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

function Kit.CF(x: number, y: number, z: number): CFrame
	return CFrame.new(O + Vector3.new(x, y, z))
end

Kit.C = {
	-- basement
	CryptStone = Color3.fromRGB(62, 56, 50),
	CryptDark = Color3.fromRGB(40, 36, 33),
	CryptFloor = Color3.fromRGB(50, 45, 41),
	Niche = Color3.fromRGB(14, 12, 11),
	Bone = Color3.fromRGB(196, 186, 160),
	BoneDark = Color3.fromRGB(150, 138, 112),
	Blood = Color3.fromRGB(66, 14, 12),
	BloodWet = Color3.fromRGB(92, 10, 10),
	Sigil = Color3.fromRGB(120, 20, 10),
	Wax = Color3.fromRGB(222, 212, 186),
	WaxOld = Color3.fromRGB(196, 180, 150),
	WaxRed = Color3.fromRGB(120, 24, 20),
	Flame = Color3.fromRGB(255, 168, 76),
	FlameLight = Color3.fromRGB(255, 150, 70),
	Robe = Color3.fromRGB(62, 16, 18),
	RobeDark = Color3.fromRGB(24, 18, 18),
	Rope = Color3.fromRGB(120, 96, 64),
	Iron = Color3.fromRGB(38, 36, 36),
	Rust = Color3.fromRGB(84, 50, 36),
	-- temple
	TempleStone = Color3.fromRGB(86, 90, 82),
	TempleDark = Color3.fromRGB(58, 61, 56),
	TempleFloor = Color3.fromRGB(66, 68, 63),
	Column = Color3.fromRGB(98, 98, 90),
	Moss = Color3.fromRGB(42, 58, 34),
	Vine = Color3.fromRGB(30, 46, 26),
	Wood = Color3.fromRGB(70, 52, 38),
	WoodDark = Color3.fromRGB(46, 34, 26),
	Idol = Color3.fromRGB(38, 38, 40),
	-- island
	Sand = Color3.fromRGB(120, 110, 90),
	Leaf = Color3.fromRGB(28, 46, 28),
	LeafDark = Color3.fromRGB(20, 34, 22),
	Palm = Color3.fromRGB(66, 56, 42),
	Salt = Color3.fromRGB(236, 232, 222),
}

-- Parts ---------------------------------------------------------------------------------------

function Kit.part(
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
	p.Material = material or Enum.Material.Slate
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

function Kit.deco(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Kit.part(parent, size, cf, color, material, props)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	if not (props and props.CastShadow ~= nil) then
		p.CastShadow = false
	end
	return p
end

-- Axis-aligned block between two local corners.
function Kit.block(
	parent: Instance,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local a, b = Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1)
	local size = Vector3.new(math.abs(b.X - a.X), math.abs(b.Y - a.Y), math.abs(b.Z - a.Z))
	return Kit.part(parent, size, CFrame.new(O + (a + b) / 2), color, material, props)
end

-- Cylinder whose axis runs p0 → p1 (world).
function Kit.limb(
	parent: Instance,
	p0: Vector3,
	p1: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local len = (p1 - p0).Magnitude
	local cf = CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, math.rad(90), 0)
	local p = Kit.part(parent, Vector3.new(len, d, d), cf, color, material or Enum.Material.Wood, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A flat-lying disc (vertical-axis cylinder) centred at `pos` (world).
function Kit.disc(parent: Instance, pos: Vector3, d: number, h: number, color: Color3, material: Enum.Material?, props)
	local p = Kit.part(
		parent,
		Vector3.new(h, d, d),
		CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		props
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

function Kit.ball(parent: Instance, pos: Vector3, d: number, color: Color3, material: Enum.Material?, props)
	local p = Kit.part(parent, Vector3.new(d, d, d), CFrame.new(pos), color, material, props)
	p.Shape = Enum.PartType.Ball
	return p
end

-- Lights and prompts --------------------------------------------------------------------------

function Kit.flameLight(
	parent: Instance,
	color: Color3?,
	range: number?,
	brightness: number?,
	shadows: boolean?,
	flicker: number?
): PointLight
	local l = Instance.new("PointLight")
	l.Color = color or Kit.C.FlameLight
	l.Range = range or 12
	l.Brightness = brightness or 1.2
	l.Shadows = shadows == true
	l:SetAttribute("Flicker", flicker or 0.16)
	l.Parent = parent
	CollectionService:AddTag(l, "FlameLight")
	return l
end

function Kit.prompt(parent: Instance, action: string, object: string, hold: number?, dist: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold or 0.3
	p.MaxActivationDistance = dist or 8
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.Parent = parent
	return p
end

function Kit.label(part: BasePart, text: string, opts: { [string]: any }?)
	return Build.label(part, text, opts)
end

-- Scrawled writing on a wall: a thin invisible board at `cf` (facing its -Z / Front) with text.
function Kit.scrawl(parent: Instance, cf: CFrame, size: Vector2, text: string, color: Color3?, font: Enum.Font?)
	local board = Kit.deco(
		parent,
		Vector3.new(size.X, size.Y, 0.05),
		cf,
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		{ Transparency = 1 }
	)
	Build.label(board, text, {
		Font = font or Enum.Font.Creepster,
		TextColor3 = color or Kit.C.BloodWet,
		TextTransparency = 0.12,
		PixelsPerStud = 30,
	})
	return board
end

-- Wax and bone ----------------------------------------------------------------------------------

-- One candle standing on `base` (world CFrame at its foot). Returns the flame (nil if unlit).
function Kit.candle(parent: Instance, base: CFrame, height: number, lit: boolean, color: Color3?): Part?
	local d = 0.28 + height * 0.08
	local wax = color or (if math.random() < 0.25 then Kit.C.WaxOld else Kit.C.Wax)
	local stick = Kit.deco(
		parent,
		Vector3.new(height, d, d),
		base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		wax,
		Enum.Material.SmoothPlastic
	)
	stick.Shape = Enum.PartType.Cylinder
	stick.Name = "Wax"
	-- A drip pooled at the foot.
	local pool = Kit.deco(
		parent,
		Vector3.new(0.08, d * 1.8, d * 1.8),
		base * CFrame.new(0.05, 0.04, 0) * CFrame.Angles(0, 0, math.rad(90)),
		wax,
		Enum.Material.SmoothPlastic
	)
	pool.Shape = Enum.PartType.Cylinder
	if not lit then
		return nil
	end
	local flame = Kit.deco(
		parent,
		Vector3.new(0.14, 0.32, 0.14),
		base * CFrame.new(0, height + 0.18, 0),
		Kit.C.Flame,
		Enum.Material.Neon
	)
	flame.Name = "Flame"
	return flame
end

-- A cluster of candles of mixed heights around `center` (world, on the floor).
function Kit.candleCluster(parent: Instance, center: Vector3, rng: Random, n: number, spread: number, lit: boolean)
	local flames = {}
	for i = 1, n do
		local a = rng:NextNumber() * math.pi * 2
		local r = if i == 1 then 0 else rng:NextNumber() * spread
		local h = 0.5 + rng:NextNumber() * 1.8
		local f = Kit.candle(
			parent,
			CFrame.new(center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)),
			h,
			lit and rng:NextNumber() < 0.85
		)
		if f then
			table.insert(flames, f)
		end
	end
	return flames
end

-- `bare`: no jaw (skulls stacked in an ossuary wall, as they're really kept; three parts not four).
function Kit.skull(parent: Instance, cf: CFrame, s: number?, bare: boolean?)
	local k = s or 1
	local cranium = Kit.deco(parent, Vector3.new(0.9, 0.85, 1.0) * k, cf, Kit.C.Bone, Enum.Material.SmoothPlastic)
	cranium.Shape = Enum.PartType.Ball
	if not bare then
		Kit.deco(
			parent,
			Vector3.new(0.6, 0.35, 0.5) * k,
			cf * CFrame.new(0, -0.38 * k, -0.22 * k),
			Kit.C.BoneDark,
			Enum.Material.SmoothPlastic
		)
	end
	for _, x in { -0.19, 0.19 } do
		local eye = Kit.deco(
			parent,
			Vector3.new(0.24, 0.24, 0.1) * k,
			cf * CFrame.new(x * k, -0.02 * k, -0.47 * k),
			Kit.C.Niche,
			Enum.Material.SmoothPlastic
		)
		eye.Shape = Enum.PartType.Ball
	end
	return cranium
end

function Kit.bones(parent: Instance, base: CFrame, rng: Random, n: number?)
	for _ = 1, n or 3 do
		local len = 0.9 + rng:NextNumber() * 1.1
		Kit.deco(
			parent,
			Vector3.new(len, 0.16, 0.16),
			base
				* CFrame.new(rng:NextNumber(-0.6, 0.6), 0.08 + rng:NextNumber() * 0.1, rng:NextNumber(-0.6, 0.6))
				* CFrame.Angles(0, rng:NextNumber() * 6.28, rng:NextNumber(-0.2, 0.2)),
			if rng:NextNumber() < 0.5 then Kit.C.Bone else Kit.C.BoneDark,
			Enum.Material.SmoothPlastic
		).Shape =
			Enum.PartType.Cylinder
	end
end

-- An empty robe lying in a heap where someone simply stopped existing.
function Kit.robeHeap(parent: Instance, base: CFrame, rng: Random, collide: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "Robes"
	local color = if rng:NextNumber() < 0.7 then Kit.C.Robe else Kit.C.RobeDark
	for i = 1, 3 do
		local sz = Vector3.new(2.4 - i * 0.35, 0.5 + rng:NextNumber() * 0.3, 2.0 - i * 0.3)
		local p = Kit.part(
			m,
			sz,
			base
				* CFrame.new(rng:NextNumber(-0.4, 0.4), 0.2 + i * 0.22, rng:NextNumber(-0.4, 0.4))
				* CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber() * 6.28, rng:NextNumber(-0.25, 0.25)),
			color,
			Enum.Material.Fabric,
			{ CanCollide = collide == true, CastShadow = true }
		)
		p.CanQuery = collide == true
	end
	-- The hood, flopped over, and a sleeve.
	Kit.deco(
		m,
		Vector3.new(1.1, 0.7, 1.0),
		base * CFrame.new(0.9, 0.7, -0.7) * CFrame.Angles(0.5, rng:NextNumber() * 6, 0.3),
		color,
		Enum.Material.Fabric
	).Shape =
		Enum.PartType.Ball
	Kit.deco(
		m,
		Vector3.new(2.2, 0.35, 0.45),
		base * CFrame.new(-1.3, 0.25, 0.5) * CFrame.Angles(0, rng:NextNumber() * 6, 0),
		color,
		Enum.Material.Fabric
	)
	m.Parent = parent
	return m
end

function Kit.stain(parent: Instance, pos: Vector3, size: number, rng: Random, wet: boolean?)
	for i = 1, 3 do
		local s = size * (1 - i * 0.22)
		local p = Kit.deco(
			parent,
			Vector3.new(0.04, s * (0.8 + rng:NextNumber() * 0.5), s),
			CFrame.new(pos + Vector3.new(rng:NextNumber(-s, s) * 0.4, 0.02 + i * 0.004, rng:NextNumber(-s, s) * 0.4))
				* CFrame.Angles(0, rng:NextNumber() * 6, math.rad(90)),
			if wet then Kit.C.BloodWet else Kit.C.Blood,
			Enum.Material.SmoothPlastic,
			{ Reflectance = if wet then 0.12 else 0 }
		)
		p.Shape = Enum.PartType.Cylinder
	end
end

-- A ring of `segments` flat bars on the floor (world centre). Returns the bars.
function Kit.ring(
	parent: Instance,
	center: Vector3,
	radius: number,
	segments: number,
	width: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): { Part }
	local list = {}
	local seg = 2 * math.pi * radius / segments * 1.06
	for i = 0, segments - 1 do
		local a = (i + 0.5) / segments * math.pi * 2
		local p = Kit.deco(
			parent,
			Vector3.new(seg, 0.08, width),
			CFrame.new(center + Vector3.new(math.cos(a) * radius, 0.05, math.sin(a) * radius))
				* CFrame.Angles(0, -a + math.pi / 2, 0),
			color,
			material or Enum.Material.Salt,
			props
		)
		table.insert(list, p)
	end
	return list
end

-- Hiding spots ----------------------------------------------------------------------------------

-- Registers a generic hiding spot. `inside` is where the (anchored) character waits, `exit`
-- where it steps out, `eye` the camera while hidden. `sound` is what you hear getting in and out
-- (a Sounds name: client UI/Scares; without one it would be the school's steel locker slam).
function Kit.hideSpot(
	model: Model,
	promptParent: BasePart,
	action: string,
	object: string,
	inside: CFrame,
	exit: CFrame,
	eye: CFrame,
	list: { any },
	sound: string?
)
	local prompt = Kit.prompt(promptParent, action, object, 0, 5.5)
	CollectionService:AddTag(model, "HideLocker")
	model:SetAttribute("Occupied", false)
	model:SetAttribute("HideSound", sound or "Pickup")
	local att = Instance.new("Attachment")
	att.Name = "Eye"
	att.Parent = promptParent
	att.WorldCFrame = eye
	table.insert(list, { Model = model, Prompt = prompt, Inside = inside, Exit = exit, Eye = att })
	return prompt
end

-- An upright stone coffin standing against a wall; `cf` is its floor centre, facing out (-Z).
function Kit.uprightCoffin(parent: Instance, cf: CFrame, list: { any }, rng: Random): Model
	local m = Instance.new("Model")
	m.Name = "Sarcophagus"
	local stone = Kit.C.CryptStone:Lerp(Kit.C.Bone, 0.12)
	local W, H, D = 3.6, 8.2, 2.6
	Kit.part(m, Vector3.new(W, H, 0.4), cf * CFrame.new(0, H / 2, D / 2 - 0.2), stone, Enum.Material.Limestone)
	Kit.part(m, Vector3.new(0.4, H, D), cf * CFrame.new(-W / 2 + 0.2, H / 2, 0), stone, Enum.Material.Limestone)
	Kit.part(m, Vector3.new(0.4, H, D), cf * CFrame.new(W / 2 - 0.2, H / 2, 0), stone, Enum.Material.Limestone)
	Kit.part(m, Vector3.new(W, 0.5, D), cf * CFrame.new(0, H - 0.25, 0), stone, Enum.Material.Limestone)
	Kit.part(m, Vector3.new(W, 0.4, D), cf * CFrame.new(0, 0.2, 0), stone, Enum.Material.Limestone)
	-- The lid, ajar, in two cracked halves with a slit at eye height (you can peek out). A
	-- sleeping face is carved on the upper half.
	local lidCF = cf * CFrame.new(0.25, 0, -D / 2 + 0.1) * CFrame.Angles(0, math.rad(-7), 0)
	local lidColor = stone:Lerp(Color3.new(0, 0, 0), 0.08)
	local lid = Kit.part(
		m,
		Vector3.new(W - 0.5, 4.55, 0.45),
		lidCF * CFrame.new(0, 0.45 + 4.55 / 2, 0),
		lidColor,
		Enum.Material.Limestone
	)
	lid.Name = "Lid"
	local upper = Kit.part(
		m,
		Vector3.new(W - 0.5, H - 0.5 - 5.45, 0.45),
		lidCF * CFrame.new(0, 5.45 + (H - 0.5 - 5.45) / 2, 0) * CFrame.Angles(0, 0, math.rad(2)),
		lidColor,
		Enum.Material.Limestone
	)
	Kit.deco(
		m,
		Vector3.new(1.3, 1.4, 0.2),
		upper.CFrame * CFrame.new(0, 0.1, -0.3),
		stone:Lerp(Kit.C.Bone, 0.3),
		Enum.Material.Limestone
	)
	for _, x in { -0.3, 0.3 } do
		Kit.deco(
			m,
			Vector3.new(0.35, 0.08, 0.1),
			upper.CFrame * CFrame.new(x, 0.25, -0.42),
			Kit.C.Niche,
			Enum.Material.SmoothPlastic
		)
	end
	-- Cobwebs of old wax down the front.
	for _ = 1, 3 do
		Kit.deco(
			m,
			Vector3.new(0.12, rng:NextNumber(0.5, 1.6), 0.1),
			lid.CFrame * CFrame.new(rng:NextNumber(-1.2, 1.2), rng:NextNumber(-2, 2), -0.26),
			Kit.C.WaxRed,
			Enum.Material.SmoothPlastic
		)
	end
	Kit.hideSpot(
		m,
		lid,
		"Hide",
		"Sarcophagus",
		cf * CFrame.new(0, 3.1, 0.1),
		cf * CFrame.new(0, 3.1, -D / 2 - 2.4),
		cf * CFrame.new(0, 5.2, -D / 2 + 0.5),
		list,
		"N3StoneScrape"
	)
	m.PrimaryPart = lid
	m.Parent = parent
	return m
end

-- A heap of robes you can crawl under: the character waits under the floor, the camera peeks
-- out from the heap. `floor` is the floor height (world y) at `cf`.
function Kit.robeHide(parent: Instance, cf: CFrame, rng: Random, list: { any }): Model
	local m = Kit.robeHeap(parent, cf, rng, false)
	-- A bigger mound so it reads as something you could get under.
	local mound = Kit.part(
		m,
		Vector3.new(4.2, 1.6, 3.6),
		cf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, rng:NextNumber() * 6, 0),
		Kit.C.RobeDark,
		Enum.Material.Fabric,
		{ CanCollide = false, CanQuery = false }
	)
	mound.Shape = Enum.PartType.Ball
	mound.Name = "Mound"
	Kit.hideSpot(
		m,
		mound,
		"Hide",
		"Heap of Robes",
		cf * CFrame.new(0, -4.5, 0),
		cf * CFrame.new(0, 3, -3.4),
		cf * CFrame.new(0, 0.9, -1.2),
		list
	)
	return m
end

-- Searchables -------------------------------------------------------------------------------------
-- Props you can rummage through, notes you can read. The builders only make the parts; each map
-- piece records a spec in out.Containers / out.Notes and Loot registers them with Game.Search.
-- Container builders return (body, lid?, lidOpen?): lidOpen is the world CFrame the lid ends at,
-- always resting on the body or the floor (nothing hangs in mid-air).

function Kit.searchable(out: { [string]: any }, part: BasePart, spec: { [string]: any })
	spec.part = part
	table.insert(out.Containers, spec)
	return spec
end

-- A note or book: hold E to read it. `text` may be a function returning the line.
function Kit.readable(out: { [string]: any }, part: BasePart, title: string, text: any)
	table.insert(out.Notes, { part = part, title = title, text = text })
end

-- A wooden chest on `cf` (floor centre, front = -Z). The lid hinges up at the back.
function Kit.chest(parent: Instance, cf: CFrame, w: number?, h: number?, d: number?, color: Color3?)
	local cw, ch, cd = w or 3, h or 1.6, d or 1.9
	local wood = color or Kit.C.Wood
	local body =
		Kit.part(parent, Vector3.new(cw, ch, cd), cf * CFrame.new(0, ch / 2, 0), wood, Enum.Material.WoodPlanks)
	body.Name = "Chest"
	for _, x in { -cw * 0.32, cw * 0.32 } do
		Kit.deco(
			parent,
			Vector3.new(0.16, ch + 0.04, cd + 0.06),
			cf * CFrame.new(x, ch / 2, 0),
			Kit.C.Iron,
			Enum.Material.Metal
		)
	end
	Kit.deco(
		parent,
		Vector3.new(0.45, 0.5, 0.08),
		cf * CFrame.new(0, ch - 0.35, -cd / 2 - 0.03),
		Kit.C.Iron,
		Enum.Material.Metal
	)
	local lid = Kit.part(
		parent,
		Vector3.new(cw + 0.1, 0.3, cd + 0.1),
		cf * CFrame.new(0, ch + 0.15, 0),
		wood:Lerp(Color3.new(), 0.15),
		Enum.Material.WoodPlanks,
		{ CanCollide = false }
	)
	lid.Name = "Lid"
	local open = cf
		* CFrame.new(0, ch, cd / 2)
		* CFrame.Angles(math.rad(96), 0, 0)
		* CFrame.new(0, 0.15, -cd / 2 - 0.05)
	return body, lid, open
end

-- A clay urn with a lid (`cf` = floor centre). Opened, the lid leans against its belly.
function Kit.urn(parent: Instance, cf: CFrame, s: number?, color: Color3?)
	local k = s or 1
	local clay = color or Color3.fromRGB(92, 70, 54)
	local d, h = 1.7 * k, 2.4 * k
	local pot = Kit.part(
		parent,
		Vector3.new(h, d, d),
		cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		clay,
		Enum.Material.Slate
	)
	pot.Shape = Enum.PartType.Cylinder
	pot.Name = "Urn"
	local belly = Kit.deco(
		parent,
		Vector3.one * (d * 1.3),
		cf * CFrame.new(0, h * 0.42, 0),
		clay:Lerp(Color3.new(), 0.08),
		Enum.Material.Slate
	)
	belly.Shape = Enum.PartType.Ball
	local lid = Kit.part(
		parent,
		Vector3.new(0.26 * k, d * 0.82, d * 0.82),
		cf * CFrame.new(0, h + 0.13 * k, 0) * CFrame.Angles(0, 0, math.rad(90)),
		clay:Lerp(Color3.new(), 0.35),
		Enum.Material.Slate,
		{ CanCollide = false }
	)
	lid.Shape = Enum.PartType.Cylinder
	lid.Name = "Lid"
	local open = cf * CFrame.new(d * 0.66 + 0.3, d * 0.41, 0.2) * CFrame.Angles(0, 0, math.rad(18))
	return pot, lid, open
end

-- A plank crate (`cf` = floor centre). Opened, the lid is propped against its side.
function Kit.crate(parent: Instance, cf: CFrame, s: number?, color: Color3?)
	local k = s or 1
	local wood = color or Color3.fromRGB(86, 70, 50)
	local size = Vector3.new(2.6, 2.1, 2.4) * k
	local body = Kit.part(parent, size, cf * CFrame.new(0, size.Y / 2, 0), wood, Enum.Material.WoodPlanks)
	body.Name = "Crate"
	Kit.deco(
		parent,
		Vector3.new(size.X + 0.06, 0.3 * k, size.Z + 0.06),
		cf * CFrame.new(0, size.Y * 0.3, 0),
		wood:Lerp(Color3.new(), 0.3),
		Enum.Material.Wood
	)
	local lid = Kit.part(
		parent,
		Vector3.new(size.X + 0.1, 0.24 * k, size.Z + 0.1),
		cf * CFrame.new(0, size.Y + 0.12 * k, 0),
		wood:Lerp(Color3.new(), 0.2),
		Enum.Material.WoodPlanks,
		{ CanCollide = false }
	)
	lid.Name = "Lid"
	local open = cf * CFrame.new(size.X / 2 + 0.42 * k, size.Y * 0.5, 0) * CFrame.Angles(0, 0, math.rad(-72))
	return body, lid, open
end

-- A body wrapped in a stained shroud and tied with rope, lying on the floor (long axis = Z).
function Kit.shroud(parent: Instance, cf: CFrame, rng: Random): BasePart
	local cloth = Color3.fromRGB(146, 134, 108):Lerp(Color3.fromRGB(110, 96, 74), rng:NextNumber())
	local body = Kit.part(
		parent,
		Vector3.new(1.7, 0.85, 4.2),
		cf * CFrame.new(0, 0.42, 0) * CFrame.Angles(0, rng:NextNumber(-0.1, 0.1), 0),
		cloth,
		Enum.Material.Fabric,
		{ CanCollide = false }
	)
	body.Name = "Shroud"
	Kit.part(
		parent,
		Vector3.one * 1.15,
		cf * CFrame.new(0, 0.52, -2.55),
		cloth,
		Enum.Material.Fabric,
		{ CanCollide = false, Shape = Enum.PartType.Ball }
	)
	Kit.deco(parent, Vector3.new(1.1, 0.7, 1), cf * CFrame.new(0, 0.33, 2.45), cloth, Enum.Material.Fabric)
	for _, z in { -1.4, 0.2, 1.6 } do
		Kit.deco(
			parent,
			Vector3.new(1.78, 0.93, 0.16),
			body.CFrame * CFrame.new(0, 0, z),
			Kit.C.Rope,
			Enum.Material.Fabric
		)
	end
	Kit.deco(
		parent,
		Vector3.new(1.2, 0.04, 2),
		cf * CFrame.new(0.2, 0.02, 0.4),
		Kit.C.Blood,
		Enum.Material.SmoothPlastic,
		{ Transparency = 0.2 }
	)
	return body
end

-- Creator Store props -------------------------------------------------------------------------------
-- Detailed free models from assets/CreatorStore.rbxm (ServerStorage.CreatorStore, see Map/Props).
-- Each clone is stripped of anything that could run or talk (scripts, remotes, bindables), every
-- part anchored, and its base centre set down on `cf` (front = -Z) whatever pivot it came with.

local ServerStorage = game:GetService("ServerStorage")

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

-- Returns the model and its largest part (nil, nil without the asset file / template).
function Kit.store(name: string, parent: Instance, cf: CFrame, scale: number?): (Model?, BasePart?)
	local lib = ServerStorage:FindFirstChild("CreatorStore")
	local tpl = lib and lib:FindFirstChild(name)
	if not tpl or not tpl:IsA("Model") then
		return nil, nil
	end
	local m = tpl:Clone()
	strip(m)
	local main: BasePart? = nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			if not main or d.Size.Magnitude > main.Size.Magnitude then
				main = d
			end
		end
	end
	if not main then
		m:Destroy()
		return nil, nil
	end
	if scale and scale ~= 1 then
		m:ScaleTo(m:GetScale() * scale)
	end
	-- Base centre (from its bounds) onto cf.
	local box, size = m:GetBoundingBox()
	local pivot = m:GetPivot()
	local base = pivot:ToObjectSpace(box * CFrame.new(0, -size.Y / 2, 0))
	m:PivotTo(cf * CFrame.new(-base.Position))
	m.Parent = parent
	return m, main
end

-- A heap of old fishing net (`cf` = floor centre): lumps of tarred mesh, a couple of cork floats
-- and a coil of line. Returns the main lump (searchable: no lid, you dig through it).
function Kit.nets(parent: Instance, cf: CFrame, rng: Random): BasePart
	local tar = Color3.fromRGB(52, 48, 40)
	local twine = Color3.fromRGB(96, 84, 62)
	local main = Kit.part(
		parent,
		Vector3.new(2.6, 0.75, 2),
		cf * CFrame.new(0, 0.3, 0) * CFrame.Angles(0.05, rng:NextNumber(-0.3, 0.3), -0.06),
		tar:Lerp(twine, 0.35),
		Enum.Material.Fabric,
		{ Name = "Nets" }
	)
	for k = 1, 2 do
		Kit.deco(
			parent,
			Vector3.new(1.7, 0.6, 1.4),
			cf
				* CFrame.new(if k == 1 then 0.7 else -0.8, 0.5 + k * 0.08, if k == 1 then -0.4 else 0.5)
				* CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber() * 3, rng:NextNumber(-0.25, 0.25)),
			if k == 1 then twine else tar,
			Enum.Material.Fabric,
			{ CastShadow = true }
		)
	end
	for _, at in { Vector3.new(-1.1, 0.25, -0.8), Vector3.new(0.4, 0.95, 0.3) } do
		Kit.ball(parent, (cf * CFrame.new(at)).Position, 0.5, Color3.fromRGB(150, 104, 60), Enum.Material.Wood, {
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end
	Kit.disc(parent, (cf * CFrame.new(1.45, 0.12, 0.85)).Position, 1.2, 0.24, Kit.C.Rope, Enum.Material.Fabric, {
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	return main
end

-- A loose sheet of paper lying at `cf` (on whatever is there).
function Kit.paper(parent: Instance, cf: CFrame, w: number?, h: number?): BasePart
	local p = Kit.part(
		parent,
		Vector3.new(w or 1.1, 0.04, h or 1.4),
		cf * CFrame.new(0, 0.02, 0),
		Color3.fromRGB(190, 178, 146),
		Enum.Material.SmoothPlastic,
		{ CanCollide = false, CastShadow = false }
	)
	p.Name = "Note"
	return p
end

-- A heavy book lying open at `cf`.
function Kit.book(parent: Instance, cf: CFrame, color: Color3?): BasePart
	local cover = Kit.part(
		parent,
		Vector3.new(2.6, 0.12, 1.9),
		cf * CFrame.new(0, 0.06, 0),
		color or Color3.fromRGB(70, 22, 20),
		Enum.Material.Fabric,
		{ CanCollide = false }
	)
	cover.Name = "Book"
	for _, s in { -1, 1 } do
		Kit.deco(
			parent,
			Vector3.new(1.22, 0.16, 1.75),
			cf * CFrame.new(s * 0.63, 0.16, 0) * CFrame.Angles(0, 0, s * math.rad(-4)),
			Color3.fromRGB(196, 184, 150),
			Enum.Material.SmoothPlastic
		)
	end
	return cover
end

return Kit
