-- ModuleScript → Server.Nights.Career.BrawlRides
-- The town brawl's flying broom and flying carpet, server side (shared BrawlRides: the switch, the
-- numbers, the squares; client Career/BrawlRides flies one and shows everyone's).
--   • The squares are lent here: every tick a fighter in a brawl has both (player attributes
--     BrawlRide_Broom / BrawlRide_Carpet, never saved), and nobody else has either. Brawl's own
--     loan isn't touched.
--   • Its square pressed ("Drive" { career = "BrawlRide", act = "toggle", id }): the ride is built
--     under you (the model BrawlRideWorn in your character, welded on, nothing of it solid or in a
--     shot's way) and player attribute BrawlRide says which. A pack that's on or the scooter under
--     you is switched off first; one switched on later takes you off the ride. The square again,
--     E ("off"), a fall (Brawl's `fall` tells this part as it tells the packs), a seat, a new
--     body, the brawl's end: off it, wherever you are.
--   • The broom into a rival at its RamSpeed or more: the brawl's blow for a pack (Brawl.ram).
--     The way you came since the last tick is what's measured, so a fast pass isn't missed.
--   • Into things (shared BrawlRides' RIDE_RAM, a ride's Ram): going that fast or faster, its
--     rider's client says what the body's about to meet ("Drive" { career = "BrawlRide", act =
--     "ram", part, at, vel, normal }: client Career/Packs' own look ahead) and that word goes to
--     Career/Packs' crash, the packs' own judge (its header's "Into things"): the same things
--     give, the same things stop you, the same costs (Shared.PackCrash), the same answer to the
--     client (Event "PackCrash"). The rider's record here is that judge's Flyer: the best speed
--     seen of the body in the last second, the body Career/Ram measures. One thing isn't asked of
--     it: a rival's body met by a ride with a blow of its own (the broom) is that blow's alone.
--   • Flying on one isn't falling (shared Nights/Career's `flying` reads BrawlRide), so Career/Body
--     takes nothing for the height while you're on it and counts the drop from where you got off.
--
-- Studio: `night career broom` (what you're on, how fast and the best of the last second, whether
-- Sprint's held, the blows, what it takes to break something and the last things you flew into
-- with what each cost) · `career broom on [broom|carpet]` / `off` (as the square does). From
-- tools/studio/dbg.py the words after `broom` are one argument: `dbg.py night career broom "on
-- carpet"`.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local R = require(ReplicatedStorage.Shared.BrawlRides)

local Rides = {}

local TICK = 0.1
local TOGGLE_GAP = 0.3 -- s between one player's presses
local JUMP = 60 -- studs in a tick: moved by something else (a respawn), nothing's measured across it
local PEAK_FALL = 30 -- studs/s a second: how fast the best speed seen is forgotten (Career/Packs' own)
local BLOCKERS = {
	"Ragdoll",
	"Hidden",
	"CareerDowned",
	"CareerCuffing",
	"Grabbed",
	"Crawling",
	"InCutscene",
	"AtComputer",
	"BrawlBackAt", -- (fallen: Career/Brawl's)
}
local SPARK = "rbxasset://textures/particles/sparkles_main.dds" -- (built in)
local FIRE = "rbxasset://textures/particles/fire_main.dds" -- (...as these: a jetpack's own)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

-- What they look like (original: a plain broom, a plain patterned rug).
local WOOD = Color3.fromRGB(124, 82, 46)
local WOOD_DARK = Color3.fromRGB(78, 50, 30)
local LEATHER = Color3.fromRGB(58, 40, 30)
local CORD = Color3.fromRGB(132, 44, 36)
local STRAW = { Color3.fromRGB(214, 172, 92), Color3.fromRGB(198, 154, 78), Color3.fromRGB(226, 188, 112) }
local BROOM_TIP = 10 -- degrees its nose is carried up
local FIELD = Color3.fromRGB(146, 30, 44)
local GOLD = Color3.fromRGB(214, 168, 64)
local NAVY = Color3.fromRGB(28, 62, 104)
local CREAM = Color3.fromRGB(236, 224, 196)
local ROWS = 10 -- the strips a carpet's made of, front to back (each ripples: the client's)
local LONG, WIDE, THICK = 7.6, 5, 0.18

type Riding = {
	id: string,
	char: Model,
	hum: Humanoid,
	root: BasePart,
	model: Model,
	weld: Weld,
	since: number,
	last: Vector3, -- where the root was a tick ago
	rams: { [Instance]: number }, -- when each rival last took the broom
	hits: number,
	best: number, -- studs/s, the fastest this ride
	-- (Into things, RIDE_RAM: the rest of what Career/Packs' crash reads of a flyer, its Flyer.)
	peak: number, -- studs/s, the best of the last second
	ramAt: number, -- (when the client last said it flew into something)
	body: Model?, -- (what Career/Ram takes for the car: Packs.bodyFor; nil: this ride breaks nothing)
	crashes: number, -- things that gave to it, this ride
	let: number, -- ...and the standing pieces its client was told to let it through
	boost: boolean, -- Sprint's held, by its client's word
	boostEnd: number, -- when it was last let go
}

local Game: any = nil
local inited = false
local on: { [Player]: Riding } = {}
local lastAct: { [Player]: number } = {}
local lastWhat: { [Player]: string } = {}
local denied: { [Player]: number } = {}
local siblings: { [string]: any } = {}

-- Helpers ------------------------------------------------------------------------------------------

local function bodyOf(p: Player): (Model?, Humanoid?, BasePart?)
	local c = p.Character
	if not c then
		return nil, nil, nil
	end
	return c, c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function sibling(name: string): any
	local m = siblings[name]
	if m == nil then
		local mod = script.Parent:FindFirstChild(name)
		local ok, got = pcall(function()
			return if mod then require(mod) :: any else false
		end)
		m = if ok and typeof(got) == "table" then got else false
		siblings[name] = m
	end
	return m or nil
end

local function sfx(name: string, at: Vector3 | BasePart, props: { [string]: any })
	Net.Event:FireAllClients("Sfx", name, at, props)
end

-- A fighter in a town brawl that's on: the only one a ride is for.
local function fighter(p: Player): boolean
	local B = Game and Game.Brawl
	return R.On and B ~= nil and Shared.Brawl ~= nil and B.on() == true and p:GetAttribute(Shared.Brawl.Attr) == true
end

-- Why `p` can't be on one right now (nil: nothing stops it).
local function blocked(p: Player, h: Humanoid, root: BasePart): string?
	if p:GetAttribute("Status") ~= "Alive" then
		return "not alive in the round"
	elseif
		h.SeatPart
		or h.Sit
		or p:GetAttribute("FreeCarSeat")
		or p:GetAttribute("Riding")
		or p:GetAttribute("ChopperSeat")
	then
		return "seated"
	end
	for _, a in BLOCKERS do
		if p:GetAttribute(a) then
			return a
		end
	end
	if root.Anchored then
		return "held still"
	elseif Shared.oxygenActive(p) then
		return "on oxygen" -- (its own flight has you)
	end
	return nil
end

-- The looks ----------------------------------------------------------------------------------------

local function piece(
	model: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false -- (nothing of a ride is in a shot's way: its rider's the target)
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = size.Magnitude > 2
	p.Parent = model
	return p
end

local function fix(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

local function sparks(parent: Instance, name: string, colors: ColorSequence): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = SPARK
	e.Color = colors
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.35, 0.8)
	e.Speed = NumberRange.new(2, 6)
	e.Drag = 2
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-120, 120)
	e.Rate = 0 -- (the client's: by how fast it's going)
	e.Parent = parent
	return e
end

local function ribbon(
	parent: Instance,
	a: Attachment,
	b: Attachment,
	colors: ColorSequence,
	life: number,
	flat: boolean
): Trail
	local t = Instance.new("Trail")
	t.Name = "Wake"
	t.Attachment0 = a
	t.Attachment1 = b
	t.Color = colors
	t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
	t.Lifetime = life
	t.MinLength = 0.2
	t.LightEmission = 1
	t.LightInfluence = 0
	t.FaceCamera = not flat
	t.Parent = parent
	return t
end

-- A piece of a run's blaze (shared BrawlRides' RIDE_BLAZE), off as built: the client lights it
-- while its rider holds Sprint.
local function blaze(parent: Instance, texture: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = R.BlazeFlame
	e.Texture = texture
	e.Enabled = false
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = parent
	return e
end

local function blazeWake(t: Trail, life: number)
	t.Name = R.BlazeWake
	t.Enabled = false
	t.Lifetime = life
	t.LightEmission = 0.5 -- (its own colour, not a white sheet under the bloom)
	t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
end

local function mark(parent: BasePart, name: string, cf: CFrame): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = cf
	a.Parent = parent
	return a
end

-- The broom, about where it's sat on (Mount: -Z ahead, +Y up): a long shaft with a wrapped grip,
-- the nose carried a little up, a bound head of straw fanning out behind, and embers off its tail.
local function buildBroom(): (Model, BasePart)
	local m = Instance.new("Model")
	local mount = piece(m, "Mount", Vector3.new(0.2, 0.2, 0.2), CFrame.identity, WOOD)
	mount.Transparency = 1
	m.PrimaryPart = mount
	local tip = CFrame.Angles(math.rad(BROOM_TIP), 0, 0)
	-- (a cylinder's axis is its X: turned to lie along the shaft)
	local function along(z: number): CFrame
		return tip * CFrame.new(0, 0, z) * CFrame.Angles(0, math.rad(90), 0)
	end
	local cyl, wood, cloth = Enum.PartType.Cylinder, Enum.Material.Wood, Enum.Material.Fabric
	fix(mount, piece(m, "Shaft", Vector3.new(7.2, 0.26, 0.26), along(-0.7), WOOD, wood, cyl))
	fix(mount, piece(m, "Grip", Vector3.new(1, 0.34, 0.34), along(-1.9), LEATHER, cloth, cyl))
	fix(
		mount,
		piece(
			m,
			"Knob",
			Vector3.new(0.42, 0.42, 0.42),
			tip * CFrame.new(0, 0, -4.35),
			WOOD_DARK,
			wood,
			Enum.PartType.Ball
		)
	)
	fix(mount, piece(m, "Bind", Vector3.new(0.6, 0.54, 0.54), along(2.8), CORD, cloth, cyl))
	fix(mount, piece(m, "Band", Vector3.new(0.14, 0.72, 0.72), along(3.85), CORD, cloth, cyl))
	-- The head: one straw down the middle and two rings fanned round it, the outer the shorter.
	local head = tip * CFrame.new(0, 0, 2.85)
	local n = 0
	for ring, count in { 1, 6, 11 } do
		local fan = math.rad((ring - 1) * 6)
		for i = 1, count do
			n += 1
			local round = (i + ring * 0.37) / count * math.pi * 2
			local long = 3.05 - ring * 0.15 + (n % 3) * 0.1
			local d = Vector3.new(math.sin(fan) * math.cos(round), math.sin(fan) * math.sin(round), math.cos(fan))
			local cf = head * CFrame.lookAt(Vector3.zero, -d) * CFrame.new(0, 0, long / 2)
			local straw = piece(m, "Straw", Vector3.new(0.17, 0.17, long), cf, STRAW[n % #STRAW + 1], wood)
			straw:SetAttribute(R.BlazeHot, R.Blaze or nil) -- (a run: the head glows)
			fix(mount, straw)
		end
	end
	-- Its tail: embers, a warm glow, a streak.
	local tail = mark(mount, "Tail", tip * CFrame.new(0, 0, 5.5))
	local e = sparks(
		tail,
		"Sparks",
		ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 170)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 170, 70)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 70, 30)),
		})
	)
	e.EmissionDirection = Enum.NormalId.Back
	e.SpreadAngle = Vector2.new(24, 24)
	e.Acceleration = Vector3.new(0, -6, 0)
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Color = Color3.fromRGB(255, 190, 96)
	glow.Range = 9
	glow.Brightness = 0.8
	glow.Shadows = false
	glow.Parent = tail
	ribbon(
		mount,
		mark(mount, "WakeA", tip * CFrame.new(0, 0.32, 5.3)),
		mark(mount, "WakeB", tip * CFrame.new(0, -0.32, 5.3)),
		ColorSequence.new(Color3.fromRGB(255, 214, 130), Color3.fromRGB(255, 120, 50)),
		0.45,
		false
	)
	if R.Blaze then
		-- A run (RIDE_BLAZE): a flame out of the straw, a dozen studs of it behind the tail at any
		-- speed (on its part, as a jetpack's), smoke left where it was, and a broad streak.
		local out = mark(mount, "Burn", tip * CFrame.new(0, 0, 4.4))
		local flame = blaze(out, FIRE)
		flame.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 210)),
			ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 176, 64)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 62, 24)),
		})
		flame.LightEmission = 0.9
		flame.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8),
			NumberSequenceKeypoint.new(0.3, 2),
			NumberSequenceKeypoint.new(1, 0.35),
		})
		flame.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.7, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		flame.Lifetime = NumberRange.new(0.3, 0.5)
		flame.Speed = NumberRange.new(26, 34)
		flame.EmissionDirection = Enum.NormalId.Back
		flame.SpreadAngle = Vector2.new(8, 8)
		flame.RotSpeed = NumberRange.new(-140, 140)
		flame.Rate = 120
		flame.LockedToPart = true
		local smoke = blaze(tail, SMOKE)
		smoke.Color = ColorSequence.new(Color3.fromRGB(186, 178, 168), Color3.fromRGB(92, 88, 86))
		smoke.LightEmission = 0
		smoke.LightInfluence = 1
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 4.2) })
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.6, 0.8),
			NumberSequenceKeypoint.new(1, 1),
		})
		smoke.Lifetime = NumberRange.new(1.1, 1.8)
		smoke.Speed = NumberRange.new(8, 14)
		smoke.Drag = 2.2
		smoke.EmissionDirection = Enum.NormalId.Back
		smoke.SpreadAngle = Vector2.new(14, 14)
		smoke.RotSpeed = NumberRange.new(-50, 50)
		smoke.Acceleration = Vector3.new(0, 2, 0)
		smoke.Rate = 70
		blazeWake(
			ribbon(
				mount,
				mark(mount, "BlazeA", tip * CFrame.new(0, 0.5, 5.6)),
				mark(mount, "BlazeB", tip * CFrame.new(0, -0.5, 5.6)),
				ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 190, 80)),
					ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 120, 36)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 36, 16)),
				}),
				0.9,
				false
			),
			0.9
		)
	end
	return m, mount
end

-- The carpet, about the middle of its top (Mount): ROWS strips front to back, each on a joint of
-- its own (Ripple: the client waves them), a gold border, a stepped diamond in the middle with
-- another inside it, a fringe at both ends, and a shimmer under it.
local function buildCarpet(): (Model, BasePart)
	local m = Instance.new("Model")
	local mount = piece(m, "Mount", Vector3.new(0.2, 0.2, 0.2), CFrame.identity, FIELD)
	mount.Transparency = 1
	m.PrimaryPart = mount
	local cloth = Enum.Material.Fabric
	local row = LONG / ROWS
	local shimmer = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 228, 160)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 128, 255)),
	})
	for i = 1, ROWS do
		local z = -LONG / 2 + (i - 0.5) * row -- (row 1 is the front)
		local at = CFrame.new(0, -THICK / 2, z)
		local strip = piece(m, "Row", Vector3.new(WIDE, THICK, row + 0.02), at, FIELD, cloth)
		strip:SetAttribute("Row", i)
		local joint = Instance.new("Motor6D")
		joint.Name = "Ripple"
		joint.Part0 = mount
		joint.Part1 = strip
		joint.C0 = at
		joint.Parent = strip
		for _, side in { -1, 1 } do
			local edge = Vector3.new(0.34, THICK + 0.04, row + 0.02)
			local gold = piece(m, "Edge", edge, at * CFrame.new(side * (WIDE / 2 - 0.17), 0, 0), GOLD, cloth)
			gold:SetAttribute(R.BlazeHot, R.Blaze or nil) -- (a run: its gold lights up)
			fix(strip, gold)
		end
		local last = i == 1 or i == ROWS
		if last then
			local out = if i == 1 then -1 else 1
			local band = Vector3.new(WIDE - 0.68, THICK + 0.04, 0.34)
			local gold = piece(m, "End", band, at * CFrame.new(0, 0, out * (row / 2 - 0.17)), GOLD, cloth)
			gold:SetAttribute(R.BlazeHot, R.Blaze or nil)
			fix(strip, gold)
			for k = 1, 9 do
				local x = -WIDE / 2 + (k - 0.5) * WIDE / 9
				local tassel = piece(
					m,
					"Fringe",
					Vector3.new(0.16, 0.1, 0.44),
					at * CFrame.new(x, 0, out * (row / 2 + 0.2)),
					CREAM,
					cloth
				)
				fix(strip, tassel)
			end
		else
			-- (the diamond: as wide as the row is near the middle, and a gold one inside it)
			local k = 1 - math.abs(i - (ROWS + 1) / 2) / (ROWS / 2)
			local w = (WIDE - 1.4) * k
			if w > 0.5 then
				fix(strip, piece(m, "Figure", Vector3.new(w, THICK + 0.03, row + 0.02), at, NAVY, cloth))
			end
			if w > 1.7 then
				local gold = piece(m, "Heart", Vector3.new(w - 1.4, THICK + 0.06, row + 0.02), at, GOLD, cloth)
				gold:SetAttribute(R.BlazeHot, R.Blaze or nil)
				fix(strip, gold)
			end
		end
		if i % 3 == 0 then
			local e = sparks(strip, "Sparks", shimmer)
			e.EmissionDirection = Enum.NormalId.Bottom
			e.SpreadAngle = Vector2.new(40, 40)
			e.Speed = NumberRange.new(1, 3)
			e.Lifetime = NumberRange.new(0.5, 1)
			e.Acceleration = Vector3.new(0, -2, 0)
		end
		if i == ROWS then
			ribbon(
				strip,
				mark(strip, "WakeA", CFrame.new(-WIDE / 2 + 0.2, 0, row / 2)),
				mark(strip, "WakeB", CFrame.new(WIDE / 2 - 0.2, 0, row / 2)),
				shimmer,
				0.35,
				true
			)
			if R.Blaze then
				-- A run (RIDE_BLAZE): stardust off the whole back edge, left glittering where the
				-- carpet was, between a tall ribbon from each back corner.
				local dust = blaze(strip, SPARK)
				dust.Color = shimmer
				dust.LightEmission = 1
				dust.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1.3),
					NumberSequenceKeypoint.new(0.5, 0.8),
					NumberSequenceKeypoint.new(1, 0),
				})
				dust.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.05),
					NumberSequenceKeypoint.new(1, 1),
				})
				dust.Lifetime = NumberRange.new(0.7, 1.3)
				dust.Speed = NumberRange.new(6, 14)
				dust.Drag = 1.5
				dust.EmissionDirection = Enum.NormalId.Back
				dust.SpreadAngle = Vector2.new(24, 24)
				dust.RotSpeed = NumberRange.new(-160, 160)
				dust.Acceleration = Vector3.new(0, -3, 0)
				dust.Rate = 150
				for _, side in { -1, 1 } do
					local x = side * (WIDE / 2 - 0.2)
					blazeWake(
						ribbon(
							strip,
							mark(strip, "BlazeA", CFrame.new(x, 0.45, row / 2)),
							mark(strip, "BlazeB", CFrame.new(x, -0.45, row / 2)),
							shimmer,
							1.1,
							false
						),
						1.1
					)
				end
			end
		end
	end
	local under = mark(mount, "Tail", CFrame.new(0, -0.8, 0))
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Color = Color3.fromRGB(196, 156, 255)
	glow.Range = 11
	glow.Brightness = 0.9
	glow.Shadows = false
	glow.Parent = under
	return m, mount
end

local BUILD: { [string]: () -> (Model, BasePart) } = { Broom = buildBroom, Carpet = buildCarpet }

-- What it's welded to on `c`, and where on that: the broom under the hips (it's sat astride), the
-- carpet under the soles (it's stood on).
local function seatOf(id: string, c: Model, h: Humanoid, root: BasePart): (BasePart, CFrame)
	if id == "Carpet" then
		local stand = if h.RigType == Enum.HumanoidRigType.R15 then h.HipHeight + root.Size.Y / 2 else 3
		return root, CFrame.new(0, -stand, 0)
	end
	local hips = c:FindFirstChild("LowerTorso") or c:FindFirstChild("Torso")
	if hips and hips:IsA("BasePart") then
		return hips, CFrame.new(0, -hips.Size.Y / 2 - 0.14, 0)
	end
	return root, CFrame.new(0, -1.15, 0)
end

-- A still copy of each for the pictures (client UI/ItemView: ReplicatedStorage.ItemModels.<item>,
-- seen from its +X side): the broom side on, the carpet tipped to show its face.
local function publish()
	local folder = ReplicatedStorage:FindFirstChild("ItemModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ItemModels"
		folder.Parent = ReplicatedStorage
	end
	for _, id in R.Order do
		local name = R.Rides[id].item
		if folder:FindFirstChild(name) then
			continue
		end
		local ok, model = pcall(BUILD[id])
		if not ok or not model then
			warn("[Career/BrawlRides] no picture of", id, model)
			continue
		end
		model.Name = name
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Light") then
				d:Destroy()
			end
		end
		model:PivotTo(if id == "Carpet" then CFrame.Angles(0, 0, math.rad(-62)) else CFrame.identity)
		model.Parent = folder
	end
end

-- On and off ---------------------------------------------------------------------------------------

local function dismount(p: Player, why: string)
	local r = on[p]
	if not r then
		return
	end
	on[p] = nil
	lastWhat[p] = "off: " .. why
	r.model:Destroy()
	if p.Parent then
		p:SetAttribute(R.Attr, nil)
		p:SetAttribute(R.Boost, nil)
	end
	if r.root.Parent then
		sfx("CareerPackChop", r.root, { Volume = 0.35, PlaybackSpeed = 0.9, RollOffMaxDistance = 60 })
	end
end

local function dismountAll(why: string)
	for p in table.clone(on) do
		dismount(p, why)
	end
end

local function mount(p: Player, id: string): (boolean, string)
	local c, h, root = bodyOf(p)
	if not c or not h or not root or h.Health <= 0 then
		return false, "no body"
	elseif not R.Rides[id] then
		return false, "no such ride"
	elseif not fighter(p) then
		return false, "not a fighter in a town brawl"
	end
	local why = blocked(p, h, root)
	if why then
		return false, why
	end
	local was = on[p]
	if was and was.id == id then
		return true, "already on"
	elseif was then
		dismount(p, "the other ride")
	end
	-- (One thing flies you at a time: a pack that's on is switched off, the scooter's folded.)
	for _, name in { "Packs", "Scooter" } do
		local part = sibling(name)
		if part and typeof(part.onPlayerDied) == "function" then
			pcall(part.onPlayerDied, p)
		end
	end
	local stale = c:FindFirstChild(R.Worn)
	if stale then
		stale:Destroy()
	end
	local ok, model, mountPart = pcall(BUILD[id])
	if not ok or not model or not mountPart then
		warn("[Career/BrawlRides] build failed:", model)
		return false, "build failed"
	end
	-- (Into things: the body Career/Ram is given in a car's place, the packs' own. None, and the
	-- ride breaks nothing: RIDE_RAM off, or no Career/Packs to judge it.)
	local Packs = if R.Rides[id].Ram then sibling("Packs") else nil
	local body: Model? = nil
	if Packs and typeof(Packs.bodyFor) == "function" and typeof(Packs.crash) == "function" then
		body = Packs.bodyFor(p)
	end
	local seat, c0 = seatOf(id, c, h, root)
	model.Name = R.Worn
	model:SetAttribute("Ride", id)
	model:PivotTo(seat.CFrame * c0)
	local weld = Instance.new("Weld")
	weld.Name = "AccessoryWeld" -- (as a pack's: Survivors.ripApart spares these)
	weld.Part0 = seat
	weld.Part1 = mountPart
	weld.C0 = c0
	weld.Parent = mountPart
	model:SetAttribute("Count", #model:GetDescendants()) -- (the client waits for all of it)
	model.Parent = c
	on[p] = {
		id = id,
		char = c,
		hum = h,
		root = root,
		model = model,
		weld = weld,
		since = os.clock(),
		last = root.Position,
		rams = {},
		hits = 0,
		best = 0,
		peak = 0,
		ramAt = 0,
		body = body,
		crashes = 0,
		let = 0,
		boost = false,
		boostEnd = -99,
	}
	lastWhat[p] = "on: " .. id
	p:SetAttribute(R.Boost, nil)
	p:SetAttribute(R.Attr, id)
	sfx("CareerPackChop", root, { Volume = 0.5, PlaybackSpeed = 1.5, RollOffMaxDistance = 70 })
	return true, "on"
end

-- A press that didn't take: no words, a dull click and the square's blink (the client's).
local function deny(p: Player, why: string)
	lastWhat[p] = "refused: " .. why
	denied[p] = (denied[p] or 0) + 1
	p:SetAttribute(R.Denied, denied[p])
	local _, _, root = bodyOf(p)
	if root then
		Net.Event:FireClient(p, "Sfx", "Click", root, { Volume = 0.4, PlaybackSpeed = 0.45 })
	end
end

local function toggle(p: Player, id: string): (boolean, string)
	local r = on[p]
	if r and r.id == id then
		dismount(p, "off")
		return true, "off"
	end
	local ok, why = mount(p, id)
	if not ok then
		deny(p, why)
	end
	return ok, why
end

-- The keeper ---------------------------------------------------------------------------------------

-- The broom, flown into a rival: whoever stood within its reach of the way it came this tick.
local function ram(p: Player, r: Riding, ride: any, from: Vector3, to: Vector3, t: number)
	local way = to - from
	local long = way.Magnitude
	if long > JUMP then
		return
	end
	for _, rival in Game.Brawl.rivals(p) do
		if t - (r.rams[rival.who] or -99) < ride.RamGap then
			continue
		end
		local off = rival.root.Position - from
		local k = if long > 0.01 then math.clamp(off:Dot(way) / (long * long), 0, 1) else 0
		if (off - way * k).Magnitude <= ride.RamReach then
			r.rams[rival.who] = t
			if Game.Brawl.ram(p, rival.who, "Pack") then
				r.hits += 1
				sfx("CareerThud", rival.root.Position, { Volume = 0.7, PlaybackSpeed = 1.2, RollOffMaxDistance = 80 })
			end
		end
	end
end

local function keep(r: Riding, p: Player, t: number, dt: number)
	local c, h, root = bodyOf(p)
	local why: string? = nil
	if not c or c ~= r.char or not h or h ~= r.hum or h.Health <= 0 or not root or root ~= r.root then
		why = "a new body"
	elseif not fighter(p) then
		why = "no brawl"
	elseif Shared.packOn(p) or p:GetAttribute("CareerScooter") then
		why = "something else has you"
	elseif r.model.Parent ~= c or r.weld.Parent == nil or r.weld.Part0 == nil or r.weld.Part0.Parent == nil then
		why = "it came apart"
	else
		why = blocked(p, h, root)
	end
	if why then
		dismount(p, why)
		return
	end
	local body = root :: BasePart
	local at = body.Position
	local speed = body.AssemblyLinearVelocity.Magnitude
	r.best = math.max(r.best, speed)
	r.peak = math.max(speed, r.peak - dt * PEAK_FALL) -- (as a pack's: what a crash's speed is held to)
	local ride = R.Rides[r.id]
	if ride.RamSpeed and speed >= ride.RamSpeed then
		ram(p, r, ride, r.last, at, t)
	end
	r.last = at
end

-- Into things (the header; shared BrawlRides' RIDE_RAM): the rider's client's word that the body's
-- about to meet something, handed to the packs' own judge with the ride's numbers.
local function onRam(p: Player, value: any)
	local r = on[p]
	local ride = r and R.Rides[r.id]
	local Packs = sibling("Packs")
	if not r or not ride or not ride.Ram or not r.body or not Packs or not fighter(p) then
		return
	end
	-- (A rival's body, and a ride with a blow of its own, the broom: that blow is the one they
	-- take, in `keep`, once a RamGap. Asked of the packs' judge as well it would land twice.)
	local part = value.part
	if ride.RamSpeed and typeof(part) == "Instance" then
		for _, rival in Game.Brawl.rivals(p) do
			if part:IsDescendantOf(rival.model) then
				return
			end
		end
	end
	-- (Sprint held, or only just let go: its Boost is the fastest it could be going.)
	local top = if r.boost or os.clock() - r.boostEnd < 0.6 then ride.Boost else ride.Speed
	Packs.crash(p, r, value, ride.Ram, top)
end

-- The squares: a fighter's while a brawl's on, nobody's the rest of the time.
local function lend()
	for _, p in Players:GetPlayers() do
		local want = fighter(p)
		for _, id in R.Order do
			local have = R.Rides[id].have
			if (p:GetAttribute(have) == true) ~= want then
				p:SetAttribute(have, if want then true else nil)
			end
		end
	end
end

-- Contract -----------------------------------------------------------------------------------------

function Rides.init(game_: any, _out: any?, _context: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	if not R.On then
		return -- (BRAWL_RIDES is off, or there's no brawl in this build: nothing here)
	end
	publish()
	Players.PlayerRemoving:Connect(function(p)
		dismount(p, "gone")
		lastAct[p], lastWhat[p], denied[p] = nil, nil, nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < TICK then
			return
		end
		local span = acc
		acc = 0
		local t = os.clock()
		for p, r in table.clone(on) do
			local ok, err = pcall(keep, r, p, t, span)
			if not ok then
				warn("[Career/BrawlRides] keeper:", err)
				dismount(p, "error")
			end
		end
		local ok, err = pcall(lend)
		if not ok then
			warn("[Career/BrawlRides] lend:", err)
		end
	end)
end

function Rides.start(_out: any?)
	dismountAll("a new job")
end

function Rides.clear()
	dismountAll("the job's over")
end

function Rides.stop()
	dismountAll("the session's over")
end

function Rides.rebuild(_out: any?)
	dismountAll("a new town")
end

function Rides.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "BrawlRide" then
		return nil
	end
	if not R.On or not inited then
		return true
	end
	local act = value.act
	if act == "toggle" then
		local t = os.clock()
		if t - (lastAct[player] or -99) < TOGGLE_GAP then
			return true
		end
		lastAct[player] = t
		if typeof(value.id) == "string" and R.Rides[value.id] then
			toggle(player, value.id)
		end
	elseif act == "off" then
		dismount(player, "off")
	elseif act == "boost" then
		-- (Sprint held on it: everyone's sparks. The speed itself is its rider's own client's.)
		local r = on[player]
		local lit = r ~= nil and value.on == true
		if r and r.boost ~= lit then
			r.boost = lit
			if not lit then
				r.boostEnd = os.clock() -- (a crash's speed is taken up to its Boost a moment longer)
			end
		end
		player:SetAttribute(R.Boost, if lit then true else nil)
	elseif act == "ram" then
		local ok, err = pcall(onRam, player, value)
		if not ok then
			warn("[Career/BrawlRides] ram:", err)
		end
	end
	return true
end

-- (Career/Brawl's `fall`, and a death that isn't the brawl's: off it, then limp.)
function Rides.onPlayerDied(player: Player, _pos: any?)
	dismount(player, "fell")
end

function Rides.onPlayerRespawned(player: Player)
	dismount(player, "a new body")
end

function Rides.onPlayerLeft(player: Player)
	dismount(player, "left")
end

-- The ride `player` is on (its id), or nil. Other parts may ask.
function Rides.riding(player: Player): string?
	local r = on[player]
	return if r then r.id else nil
end

-- Studio -------------------------------------------------------------------------------------------

function Rides.debug(d: { [string]: any })
	d.broom = function(player: Player, arg: any): string
		if not R.On then
			return "no rides in this build (shared BrawlRides' BRAWL_RIDES is off, or there's no brawl)"
		end
		local what, rest = string.match(string.lower(tostring(arg or "")), "^(%a*)%s*(.-)%s*$")
		if what == "on" then
			local id = if rest == "carpet" then "Carpet" else "Broom"
			local ok, why = mount(player, id)
			return if ok then id .. ": " .. why else "can't: " .. why
		elseif what == "off" then
			if not on[player] then
				return "not on one"
			end
			dismount(player, "off")
			return "off"
		end
		local r = on[player]
		local have = {}
		for _, id in R.Order do
			table.insert(have, id .. "=" .. tostring(player:GetAttribute(R.Rides[id].have)))
		end
		local lines = {
			string.format(
				"fighter: %s · squares: %s · last: %s",
				tostring(fighter(player)),
				table.concat(have, " "),
				lastWhat[player] or "nothing"
			),
		}
		if r then
			local ride = R.Rides[r.id]
			table.insert(
				lines,
				string.format(
					"on the %s for %.1f s · %d pieces · going %.0f studs/s (best %.0f; flat out %d, Sprint %d) · %d blows · boost %s",
					r.id,
					os.clock() - r.since,
					#r.model:GetDescendants(),
					r.root.AssemblyLinearVelocity.Magnitude,
					r.best,
					ride.Speed,
					ride.Boost,
					r.hits,
					tostring(player:GetAttribute(R.Boost))
				)
			)
			table.insert(
				lines,
				if ride.Ram and r.body
					then string.format(
						"into things: through them at %d studs/s or more, as a pack (Sprint %s, by its client's word) · best of the last second %.0f · %d gave this ride, %d standing pieces let through",
						ride.Ram,
						if r.boost then "held" else "not held",
						r.peak,
						r.crashes,
						r.let
					)
					else "into things: it breaks nothing (shared BrawlRides' RIDE_RAM is off, or there's no Career/Packs)"
			)
		else
			table.insert(lines, "on nothing")
		end
		-- (What you flew into, on a ride or with a pack: Career/Packs keeps the one log.)
		local Packs = sibling("Packs")
		local log = if Packs and typeof(Packs.crashes) == "function" then Packs.crashes(player) else {}
		table.insert(
			lines,
			"flew into (the last few, oldest first): " .. (if #log > 0 then table.concat(log, " | ") else "nothing yet")
		)
		return table.concat(lines, "\n")
	end
end

return Rides
