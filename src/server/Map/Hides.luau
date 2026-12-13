-- ModuleScript → ServerScriptService.Server.Map.Hides
-- Hiding places out of doors (and a few in yards and lots), the same kind as the school's lockers
-- (Survivors.registerLockers: { Model, Prompt, Inside, Exit, Eye }). E hides you; the teacher and
-- the creatures can't see or hurt you unless the teacher watched you go in.
--   • outhouse    a plank privy with a vent slot in the door
--   • cabinet     a tall steel tool cabinet with louvred doors
--   • thicket     a bramble thicket with a dark hollow at its foot: you crawl in and look out
--                 between the stems (also a "HideBush" + "Concealment": crouching in it counts)
--   • hollowLog   a big fallen trunk, rotten hollow: you crawl in and watch from the mouth
--   • treeHollow  a dead snag, hollow to the roots and split open at the foot
--   • leanTo      a tarp lean-to on two poles, brush down the sides, a flap half across the front
--   • deerBlind   a plank hunting blind on skids, burlap over it, a shooting slit to look out of
--   • dumpster    a steel dumpster, one lid propped open a crack
--   • rubble      a concrete slab come down on broken brick: you crawl into the dark gap under it
--                 (also "Concealment": crouching in among it counts)
--   • portaPotty  a porta-potty (Creator Store): you step in, the door swings shut, you bolt it
--                 (the lock's window goes red), and look at the inside of the door
--   • shed        a wooden tool shed (Creator Store): you step in and drop the bar across its
--                 doors; a crack of moonlight between them. Both LOCK (see Locking below)
-- Every builder takes `floor`: a CFrame on the ground whose -Z (LookVector) is the way out.
-- The crawl-in kinds hold your body just under the ground while you hide (so nobody sees legs
-- sticking out of a bush); the camera sits at the Eye, in the hollow.
-- Hides.SETTING says where each kind belongs: a placer's `builtUp` area (a school's grounds, a
-- yard) takes only the built ones, and thickets only where bushes grow anyway.
--
-- Hides.placer(opts) puts them along paths for a night (Map/Woods, Night4/Camp, Night4/Roadside):
-- each spot is checked on the real ground (level enough, clear of buildings, props, paths, water,
-- prompts and other hides, a clear way out toward the path) and anything only vegetation that's in
-- the way (a tree, a bush, brush, a rock) is taken out. A spot that doesn't fit is skipped, never
-- forced: nothing floats, nothing clips. Same spots every build (no randomness in where).
--
-- Locking (portaPotty, shed, outhouse): the hide's Spot carries a `Lock`, and its model the attributes
-- Lockable (true) and Locked (bolted, someone inside). Survivors.hide / unhide flip the model's
-- Occupied, and that shuts and bolts the door (a click; the porta-potty's lock window turns red),
-- or unbolts it and lets you out. While you're locked in, a creature that was after you comes to
-- the door (Minions: `Lock.stand`, `Lock.face`) and tries it: each blow goes to `Lock.knock`,
-- which shakes the door (a porta-potty rocks on its skids). It never gets in; it gives up and
-- goes. The teacher still drags you out of one he watched you get into (Monster). Other nights:
--   local spot = Hides.portaPotty(folder, floorCFrame)  (or Hides.shed)
--   Game.Survivors.registerLockers({ spot })  -- (before the round; as every other hide)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Motion = require(script.Parent.Parent.Motion)
local Net = require(ReplicatedStorage.Shared.Net)

local Hides = {}

-- A hide whose door locks behind you (portaPotty, shed): what something outside needs to try it.
export type Lock = {
	kind: string, -- "portaPotty" | "shed" | "outhouse"
	stand: Vector3, -- where something trying the door stands: in front of it, 3 up
	face: Vector3, -- the door: what it faces, and where its blows sound
	pitch: number, -- its blows' pitch (a hollow plastic box rings higher than a plank door)
	knock: (how: string, strength: number) -> (), -- a blow ("rattle" | "bang" | "thump" | "scratch", 0..1)
}

export type Spot = {
	Model: Model,
	Prompt: ProximityPrompt,
	Inside: CFrame,
	Exit: CFrame,
	Eye: Attachment,
	Behind: string?, -- behind a locked door (Night1's reach() gates the prompt)
	Lock: Lock?, -- a door you bolt behind you (portaPotty, shed, outhouse)
}

local M = Enum.Material
local vary = Random.new(7331) -- looks only (colours, jitter): never where things go

local function R(a: number, b: number): number
	return a + vary:NextNumber() * (b - a)
end

local function pick<T>(list: { T }): T
	return list[vary:NextInteger(1, #list)]
end

local function part(
	m: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	props: { [string]: any }?
): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props or {} do
		(p :: any)[k] = v
	end
	p.Parent = m
	return p
end

-- Dressing: never collides, never blocks a ray, no shadow.
local function deco(
	m: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	props: { [string]: any }?
): Part
	local p = part(m, size, cf, color, material, props)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	if not (props and props.CastShadow) then
		p.CastShadow = false
	end
	return p
end

-- A cylinder from a to b (Roblox cylinders run along X).
local function limb(
	m: Instance,
	a: Vector3,
	b: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material,
	props: { [string]: any }?
): Part
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	local p = part(m, Vector3.new((b - a).Magnitude, d, d), cf, color, material, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(
	m: Instance,
	d: number,
	at: Vector3,
	color: Color3,
	material: Enum.Material,
	props: { [string]: any }?
): Part
	local p = part(m, Vector3.new(d, d, d), CFrame.new(at), color, material, props)
	p.Shape = Enum.PartType.Ball
	return p
end

-- A flat disc lying on the ground (`cf` its centre).
local function disc(m: Instance, cf: CFrame, d: number, thick: number, color: Color3, material: Enum.Material): Part
	local p = deco(m, Vector3.new(thick, d, d), cf * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- The invisible part a crawl-in hide's prompt and Eye hang on.
local function anchor(m: Instance, cf: CFrame): Part
	return part(m, Vector3.new(0.6, 0.6, 0.6), cf, Color3.new(), M.SmoothPlastic, {
		Name = "HidePrompt",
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

local function finish(
	m: Model,
	door: BasePart,
	action: string,
	object: string,
	inside: CFrame,
	exit: CFrame,
	eyeCF: CFrame,
	sound: string?
): Spot
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	-- Survivors.hide refuses anyone more than 10 studs from Inside: keep the prompt's reach inside
	-- that (a crawl-in hide holds you under the ground, a few studs below its prompt).
	prompt.MaxActivationDistance = math.clamp(9.4 - (door.Position - inside.Position).Magnitude, 4.5, 6)
	prompt.RequiresLineOfSight = false
	prompt.Parent = door
	CollectionService:AddTag(m, Config.Tags.Locker)
	m:SetAttribute("Occupied", false)
	if sound then
		m:SetAttribute("HideSound", sound) -- (client: the door you pull shut behind you)
	end
	m.PrimaryPart = door
	local eye = Instance.new("Attachment")
	eye.Name = "Eye"
	eye.Parent = door
	eye.WorldCFrame = eyeCF
	return { Model = m, Prompt = prompt, Inside = inside, Exit = exit, Eye = eye }
end

-- A plank outhouse, 4.4 square and 8 tall, the door on its -Z face with a vent slot you can
-- see out of. Lean-to roof, a moon cut in the door (well: a dark slot), a seat box inside.
-- (Wired after `lockable`, below: the outhouse's door bolts too.)
local lockOuthouse: (Model, Spot, Model, BasePart, CFrame, CFrame, CFrame, number, number) -> ()

function Hides.outhouse(parent: Instance, floor: CFrame): Spot
	local m = model("HideOuthouse", parent)
	local wood = Color3.fromRGB(86, 70, 52)
	local dark = Color3.fromRGB(52, 42, 32)
	local planks = M.WoodPlanks
	local W, D, H = 4.4, 4.4, 7.6
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	part(m, Vector3.new(W + 0.4, 0.3, D + 0.4), at(0, 0.05, 0), dark, M.Wood) -- sill
	part(m, Vector3.new(W, H, 0.25), at(0, H / 2, D / 2), wood, planks) -- back
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.25, H, D), at(s * W / 2, H / 2, 0), wood, planks)
	end
	-- Lean-to roof: higher at the front, overhanging.
	part(
		m,
		Vector3.new(W + 0.9, 0.22, D + 1.2),
		at(0, H + 0.25, -0.1) * CFrame.Angles(math.rad(-7), 0, 0),
		Color3.fromRGB(58, 56, 54),
		M.CorrodedMetal
	)
	-- Front frame above the door.
	part(m, Vector3.new(W, 0.9, 0.25), at(0, H - 0.45, -D / 2), wood, planks)
	-- The door (slightly ajar would read as "come in"; it hangs shut), with a dark vent slot. It
	-- hangs on its left edge and opens outward; inside, a wooden turn-button on the frame holds it.
	local leaf = Instance.new("Model")
	leaf.Name = "Door"
	leaf.Parent = m
	local door = part(leaf, Vector3.new(W - 0.6, 3.6, 0.18), at(0, 1.95, -D / 2 - 0.02), dark, planks)
	leaf.PrimaryPart = door
	part(leaf, Vector3.new(W - 0.6, 1.6, 0.18), at(0, 5.95, -D / 2 - 0.02), dark, planks)
	for _, s in { -1, 1 } do
		part(leaf, Vector3.new(0.55, 0.62, 0.18), at(s * 1.17, 4.06, -D / 2 - 0.02), dark, planks)
	end
	part(leaf, Vector3.new(0.12, 0.3, 0.1), at(1.35, 3.2, -D / 2 - 0.15), Color3.fromRGB(110, 96, 70), M.Metal, {
		CanCollide = false,
	})
	local latchBy = at(W / 2 - 0.42, 3.4, -D / 2 + 0.19)
	local latchAcross = latchBy * CFrame.Angles(0, 0, math.rad(90))
	local latch = part(m, Vector3.new(0.14, 0.62, 0.12), latchBy, wood, M.Wood, { CanCollide = false })
	latch.Name = "Latch"
	-- The seat box at the back.
	part(m, Vector3.new(W - 0.5, 1.8, 1.5), at(0, 0.9, D / 2 - 0.9), wood, M.Wood)
	local spot = finish(
		m,
		door,
		"Hide",
		"Outhouse",
		at(0, 3.1, -0.2),
		at(0, 3, -D / 2 - 2.4),
		at(0, 4.06, -D / 2 + 0.3),
		"DoorCreak"
	)
	lockOuthouse(m, spot, leaf, latch, latchBy, latchAcross, floor, W, D)
	return spot
end

-- A tall steel tool cabinet, 2.6 wide and 7 tall, its louvred double doors on the -Z face.
function Hides.cabinet(parent: Instance, floor: CFrame): Spot
	local m = model("HideCabinet", parent)
	local steel = Color3.fromRGB(64, 74, 70)
	local dark = Color3.fromRGB(30, 32, 32)
	local W, D, H = 2.6, 1.8, 7
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	part(m, Vector3.new(W, H, 0.12), at(0, H / 2, D / 2), steel, M.Metal)
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.12, H, D), at(s * W / 2, H / 2, 0), steel, M.Metal)
	end
	part(m, Vector3.new(W, 0.12, D), at(0, H, 0), steel, M.Metal)
	part(m, Vector3.new(W, 0.3, D), at(0, 0.15, 0), dark, M.Metal)
	local door: BasePart? = nil
	for _, s in { -1, 1 } do
		local leaf =
			part(m, Vector3.new(W / 2 - 0.04, H - 0.4, 0.08), at(s * W / 4, H / 2 + 0.1, -D / 2), steel, M.Metal)
		door = door or leaf
		-- Louvres at eye height (what you see out of).
		for i = 0, 3 do
			part(
				m,
				Vector3.new(W / 2 - 0.3, 0.07, 0.1),
				at(s * W / 4, 4.6 + i * 0.22, -D / 2 - 0.04),
				dark,
				M.Metal,
				{ CanCollide = false }
			)
		end
		part(m, Vector3.new(0.08, 0.5, 0.1), at(s * 0.18, 3.6, -D / 2 - 0.07), Color3.fromRGB(150, 146, 136), M.Metal, {
			CanCollide = false,
		})
	end
	return finish(
		m,
		door :: BasePart,
		"Hide",
		"Tool cabinet",
		at(0, 3.05, 0.05),
		at(0, 3.1, -D / 2 - 2.2),
		at(0, 4.9, -D / 2 + 0.25),
		"Locker"
	)
end

-- Out in the woods -------------------------------------------------------------------------------

local LEAVES = {
	Color3.fromRGB(24, 38, 26),
	Color3.fromRGB(30, 44, 28),
	Color3.fromRGB(22, 34, 24),
	Color3.fromRGB(34, 42, 26),
}
local BARK = {
	Color3.fromRGB(62, 57, 51),
	Color3.fromRGB(54, 50, 46),
	Color3.fromRGB(70, 64, 56),
	Color3.fromRGB(58, 52, 44),
}
local BRAMBLE = Color3.fromRGB(46, 36, 28)
local EARTH = Color3.fromRGB(40, 33, 26)
local SHADE = Color3.fromRGB(13, 14, 11) -- the dark inside a hollow (what reads as "a way in")
local MOSS = Color3.fromRGB(58, 72, 44)

local function shade(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

-- A bramble thicket (7 wide), mounded over a hollow at its foot: the opening (about 2.2 wide
-- and 2.6 high) on -Z, dark inside; a few bramble stems hang across it.
function Hides.thicket(parent: Instance, floor: CFrame): Spot
	local m = model("HideThicket", parent)
	local leaf = pick(LEAVES)
	local function at(x: number, y: number, z: number): Vector3
		return floor:PointToWorldSpace(Vector3.new(x, y, z))
	end
	local litter = disc(m, floor * CFrame.new(0, 0.1, 0.3), 7.6, 0.3, EARTH, M.Ground)
	litter:SetAttribute("Radius", 0)
	local back = deco(m, Vector3.new(3.6, 3.6, 3.6), CFrame.new(at(0, 1.3, 1.8)), SHADE, M.LeafyGrass)
	back.Shape = Enum.PartType.Ball
	back:SetAttribute("Radius", 0)
	-- { x, y, z, size }: round the hollow, never over the eye (kept 0.6+ clear of every clump).
	for _, c in
		{
			{ 0, 2.5, 2.7, 5.2 },
			{ -2.0, 2.0, 2.2, 4.4 },
			{ 2.0, 2.0, 2.2, 4.4 },
			{ -3.0, 1.6, 0.3, 4.2 },
			{ 3.0, 1.6, 0.3, 4.2 },
			{ -2.8, 1.3, -1.7, 3.4 },
			{ 2.8, 1.3, -1.7, 3.4 },
			{ 0, 4.0, 0.7, 4.6 },
			{ -1.4, 3.6, -0.7, 3.2 },
			{ 1.4, 3.6, -0.7, 3.2 },
		}
	do
		local d = c[4] * R(0.95, 1.04)
		local p = ball(
			m,
			d,
			at(c[1] + R(-0.15, 0.15), c[2] + R(-0.1, 0.1), c[3] + R(-0.15, 0.15)),
			shade(leaf, R(0.85, 1.15)),
			M.LeafyGrass,
			{ Name = "Leaves", CanCollide = false, CastShadow = true }
		)
		p:SetAttribute("Radius", d / 2)
	end
	-- Bramble stems across the top of the opening (each starts inside a front clump).
	for _, s in
		{
			{ -1.6, 2.9, -1.9, 0.7, 2.1, -2.35 },
			{ 1.7, 2.6, -1.8, 0.1, 1.6, -2.4 },
			{ -1.9, 1.0, -2.0, -0.6, 0.2, -2.3 },
		}
	do
		local stem = limb(m, at(s[1], s[2], s[3]), at(s[4], s[5], s[6]), 0.12, BRAMBLE, M.Wood, {
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
		stem:SetAttribute("Radius", 0)
	end
	local hollow = anchor(m, floor * CFrame.new(0, 1.1, -1.4))
	hollow:SetAttribute("Radius", 0)
	-- Crouching in it hides you too, like any bush (and from the creatures).
	CollectionService:AddTag(m, Config.Tags.Bush)
	CollectionService:AddTag(m, "Concealment")
	return finish(
		m,
		hollow,
		"Hide",
		"Thicket",
		floor * CFrame.new(0, -3, -0.4),
		floor * CFrame.new(0, 3, -5.6),
		floor * CFrame.new(0, 1.45, -0.8),
		"Pickup"
	)
end

-- A fallen trunk 12.4 long and 4.4 thick lying along Z, rotted hollow: the mouth on -Z, a root
-- plate closing the far end. Staves of bark round a dark inside; moss and shelf fungus on top.
function Hides.hollowLog(parent: Instance, floor: CFrame): Spot
	local m = model("HideHollowLog", parent)
	local bark = pick(BARK)
	local L, Rr = 12.4, 2.2
	local axisY = Rr - 0.4
	local N = 10
	local width = 2 * Rr * math.sin(math.pi / N) * 1.12
	for i = 1, N do
		local a = (i - 0.5) * 2 * math.pi / N
		local len = L + R(-0.5, 0.4)
		part(
			m,
			Vector3.new(width, 0.5, len),
			floor * CFrame.new(0, axisY, R(-0.25, 0.25)) * CFrame.Angles(0, 0, a) * CFrame.new(0, Rr - 0.25, 0),
			shade(bark, R(0.82, 1.1)),
			M.Wood
		)
	end
	-- The root plate at the far end, its roots into the ground behind.
	local plateZ = L / 2 + 0.2
	local plate = part(
		m,
		Vector3.new(0.9, 5.8, 5.8),
		floor * CFrame.new(0, axisY + 0.3, plateZ) * CFrame.Angles(0, math.rad(90), 0),
		EARTH,
		M.Ground
	)
	plate.Shape = Enum.PartType.Cylinder
	for k = 0, 3 do
		local a = math.rad(-60 + k * 40)
		limb(
			m,
			floor:PointToWorldSpace(Vector3.new(math.sin(a) * 1.8, axisY + math.cos(a) * 1.6, plateZ + 0.2)),
			floor:PointToWorldSpace(Vector3.new(math.sin(a) * 3.2, -0.4, plateZ + 1.6)),
			0.35,
			shade(bark, 0.8),
			M.Wood,
			{ CanCollide = false, CanQuery = false, CastShadow = false }
		)
	end
	-- The dark inside (what you see from the mouth), moss along the top, fungus on the side.
	local inner = deco(
		m,
		Vector3.new(0.2, 3.6, 3.6),
		floor * CFrame.new(0, axisY, L / 2 - 0.7) * CFrame.Angles(0, math.rad(90), 0),
		SHADE,
		M.Wood
	)
	inner.Shape = Enum.PartType.Cylinder
	for _, z in { -2.5, 2.2 } do
		deco(
			m,
			Vector3.new(1.6, 0.12, R(2.2, 3.4)),
			floor * CFrame.new(R(-0.3, 0.3), axisY + Rr + 0.03, z),
			MOSS,
			M.Grass
		)
	end
	for k = 0, 2 do
		local f = deco(
			m,
			Vector3.new(0.2, 1, 1),
			floor * CFrame.new(Rr - 0.05, axisY + 0.2 + k * 0.4, 1 + k * 0.8) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(150, 132, 100),
			M.SmoothPlastic
		)
		f.Shape = Enum.PartType.Cylinder
	end
	-- A broken stub at the mouth's lip.
	limb(
		m,
		floor:PointToWorldSpace(Vector3.new(-0.6, axisY + Rr - 0.1, -L / 2 + 0.8)),
		floor:PointToWorldSpace(Vector3.new(-1.1, axisY + Rr + 1.2, -L / 2 + 0.3)),
		0.3,
		shade(bark, 0.9),
		M.Wood,
		{ CanCollide = false, CanQuery = false, CastShadow = false }
	)
	local mouth = anchor(m, floor * CFrame.new(0, 1.4, -L / 2 + 0.8))
	return finish(
		m,
		mouth,
		"Hide",
		"Hollow log",
		floor * CFrame.new(0, -3, -L / 2 + 1.6),
		floor * CFrame.new(0, 3, -L / 2 - 2.4),
		floor * CFrame.new(0, axisY - 0.05, -L / 2 + 1.7),
		"Pickup"
	)
end

-- A dead snag, hollow down to its roots: seven bark staves round a dark inside, split open at the
-- foot on -Z (the trunk closes again over head height), roots flaring, a dead limb, moss.
function Hides.treeHollow(parent: Instance, floor: CFrame): Spot
	local m = model("HideTreeHollow", parent)
	local bark = pick(BARK)
	local Rr = 2.35
	local tops = {}
	for i = 1, 7 do
		local a = -math.pi / 2 + i * math.pi / 4
		local h = if i == 1 or i == 7 then 9 + R(0, 1.2) else 8 + R(0, 4)
		tops[i] = h
		local pos = Vector3.new(math.cos(a) * Rr, h / 2 - 0.8, math.sin(a) * Rr)
		part(
			m,
			Vector3.new(1.95, h, 0.7),
			floor * CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0)) * CFrame.Angles(R(-0.04, 0.04), 0, 0),
			shade(bark, R(0.85, 1.05)),
			M.Wood
		)
	end
	-- Over the split.
	local lintel = Vector3.new(0, 6.8, -Rr)
	part(m, Vector3.new(2.1, 2.8, 0.7), floor * CFrame.lookAt(lintel, Vector3.new(0, 6.8, 0)), bark, M.Wood)
	-- The dark inside (the camera sits in it: a part is invisible from within).
	local inner = deco(
		m,
		Vector3.new(7, 3.6, 3.6),
		floor * CFrame.new(0, 2.7, 0.3) * CFrame.Angles(0, 0, math.rad(90)),
		SHADE,
		M.Wood
	)
	inner.Shape = Enum.PartType.Cylinder
	-- Roots flaring into the ground (never across the split).
	for _, a in { -math.pi / 2 - 1.0, -math.pi / 2 + 1.0, math.pi / 2 - 0.7, math.pi / 2 + 0.7, math.pi / 2 } do
		limb(
			m,
			floor:PointToWorldSpace(Vector3.new(math.cos(a) * (Rr - 0.2), 0.9, math.sin(a) * (Rr - 0.2))),
			floor:PointToWorldSpace(Vector3.new(math.cos(a) * (Rr + 2.2), -0.5, math.sin(a) * (Rr + 2.2))),
			0.75,
			bark,
			M.Wood,
			{ CanCollide = false }
		)
	end
	local ba = math.pi / 2 + 0.35
	limb(
		m,
		floor:PointToWorldSpace(Vector3.new(math.cos(ba) * Rr, tops[4] - 1.4, math.sin(ba) * Rr)),
		floor:PointToWorldSpace(Vector3.new(math.cos(ba) * (Rr + 2.6), tops[4] + 2.4, math.sin(ba) * (Rr + 2.6))),
		0.45,
		bark,
		M.Wood,
		{ CanCollide = false, CanQuery = false }
	)
	for i = 1, 3 do
		local a = -math.pi / 2 + (i * 2) * math.pi / 4
		deco(
			m,
			Vector3.new(1.4, 1.8, 0.1),
			floor
				* CFrame.lookAt(
					Vector3.new(math.cos(a) * (Rr + 0.37), 1.4 + i * 0.6, math.sin(a) * (Rr + 0.37)),
					Vector3.new(0, 1.4 + i * 0.6, 0)
				),
			MOSS,
			M.Grass
		)
	end
	local split = anchor(m, floor * CFrame.new(0, 1.6, -1.9))
	return finish(
		m,
		split,
		"Hide",
		"Hollow tree",
		floor * CFrame.new(0, -2.8, -1.2),
		floor * CFrame.new(0, 3, -Rr - 2.6),
		floor * CFrame.new(0, 4.5, -1.0),
		"Pickup"
	)
end

local TARPS = { Color3.fromRGB(60, 68, 52), Color3.fromRGB(52, 62, 78), Color3.fromRGB(86, 74, 54) }

-- A tarp lean-to: a ridge pole on two forked poles at the front (-Z, 4.6 high), the tarp
-- pegged to the ground at the back, brush stacked down both sides, a second sheet hung across the
-- left of the front: you crouch in through the gap on the right.
function Hides.leanTo(parent: Instance, floor: CFrame): Spot
	local m = model("HideLeanTo", parent)
	local tarp = pick(TARPS)
	local pole = shade(pick(BARK), 0.9)
	local F, B = -2.4, 2.6
	local function at(x: number, y: number, z: number): Vector3
		return floor:PointToWorldSpace(Vector3.new(x, y, z))
	end
	for _, s in { -1, 1 } do
		limb(m, at(s * 2.7, -0.4, F - 0.1), at(s * 2.6, 4.9, F), 0.45, pole, M.Wood)
		limb(m, at(s * 2.6, 4.5, F), at(s * 2.95, 5.4, F - 0.15), 0.2, pole, M.Wood, { CanCollide = false })
	end
	limb(m, at(-3.2, 4.55, F), at(3.2, 4.55, F), 0.4, pole, M.Wood)
	-- The roof sheet, ridge to ground, and its pegs.
	local top, low = Vector3.new(0, 4.62, F + 0.15), Vector3.new(0, 0.05, B + 0.1)
	part(m, Vector3.new(6.4, 0.1, (low - top).Magnitude), floor * CFrame.lookAt((top + low) / 2, low), tarp, M.Fabric)
	for _, s in { -1, 1 } do
		deco(m, Vector3.new(0.15, 0.7, 0.15), floor * CFrame.new(s * 2.9, 0.1, B + 0.35), pole, M.Wood)
	end
	-- Brush stacked down the sides (wedges: tall at the front, down to the ground at the back).
	local brush = Color3.fromRGB(42, 46, 30)
	for _, s in { -1, 1 } do
		local side = Instance.new("WedgePart")
		side.Size = Vector3.new(0.6, 4.5, B - F)
		side.CFrame = floor * CFrame.new(s * 2.95, 2.25, (F + B) / 2) * CFrame.Angles(0, math.pi, 0)
		side.Color = shade(brush, R(0.85, 1.1))
		side.Material = M.LeafyGrass
		side.Anchored = true
		side.Parent = m
		limb(m, at(s * 3.3, -0.2, B - 0.4), at(s * 3.1, 4.2, F + 0.5), 0.22, pole, M.Wood, {
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
	end
	-- The front flap (left half), and the dark inside: a ground sheet and a bedroll.
	deco(
		m,
		Vector3.new(3.3, 4.1, 0.08),
		floor * CFrame.new(-1.3, 2.5, F - 0.12) * CFrame.Angles(math.rad(-4), 0, math.rad(2)),
		shade(tarp, 0.9),
		M.Fabric,
		{ CastShadow = true }
	)
	deco(m, Vector3.new(5.4, 0.08, 4.4), floor * CFrame.new(0, 0.04, (F + B) / 2), SHADE, M.Fabric)
	local roll =
		deco(m, Vector3.new(4.2, 0.9, 0.9), floor * CFrame.new(-0.2, 0.45, 0.9), Color3.fromRGB(70, 46, 40), M.Fabric)
	roll.Shape = Enum.PartType.Cylinder
	local gap = anchor(m, floor * CFrame.new(1.4, 1.2, F + 0.3))
	return finish(
		m,
		gap,
		"Hide",
		"Lean-to",
		floor * CFrame.new(1.0, -2.8, F + 1.0),
		floor * CFrame.new(1.2, 3, F - 2.4),
		floor * CFrame.new(1.3, 1.5, F + 0.9),
		"Pickup"
	)
end

-- A plank hunting blind on two skids, 5.2 square: burlap and cut brush over it, a shooting slit
-- across the front at eye height (what you watch from), the door below it.
function Hides.deerBlind(parent: Instance, floor: CFrame): Spot
	local m = model("HideBlind", parent)
	local wood = Color3.fromRGB(78, 66, 50):Lerp(Color3.fromRGB(64, 58, 48), R(0, 1))
	local dark = shade(wood, 0.7)
	local W, D, H = 5.2, 5.2, 6.4
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	for _, s in { -1, 1 } do
		local skid = part(
			m,
			Vector3.new(D + 0.6, 0.6, 0.6),
			at(s * 1.9, 0.22, 0) * CFrame.Angles(0, math.rad(90), 0),
			dark,
			M.Wood
		)
		skid.Shape = Enum.PartType.Cylinder
	end
	part(m, Vector3.new(W, 0.25, D), at(0, 0.62, 0), dark, M.WoodPlanks) -- floor
	local wallH = H - 0.5
	part(m, Vector3.new(W, wallH, 0.2), at(0, 0.5 + wallH / 2, D / 2 - 0.1), wood, M.WoodPlanks)
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.2, wallH, D), at(s * (W / 2 - 0.1), 0.5 + wallH / 2, 0), wood, M.WoodPlanks)
	end
	-- Front: the door, the slit (4.4–5.2), the board over it.
	local door = part(m, Vector3.new(W - 0.4, 3.9, 0.2), at(0, 2.45, -D / 2 + 0.1), wood, M.WoodPlanks)
	part(m, Vector3.new(W, 1.2, 0.2), at(0, 5.8, -D / 2 + 0.1), wood, M.WoodPlanks)
	part(m, Vector3.new(0.2, 0.8, 0.2), at(-W / 2 + 0.3, 4.8, -D / 2 + 0.1), wood, M.Wood)
	part(m, Vector3.new(0.2, 0.8, 0.2), at(W / 2 - 0.3, 4.8, -D / 2 + 0.1), wood, M.Wood)
	part(m, Vector3.new(W + 0.8, 0.2, D + 0.8), at(0, H + 0.1, 0.2), shade(wood, 0.85), M.WoodPlanks) -- roof
	-- Burlap over the sides and back, a strip over the door.
	local burlap = { Color3.fromRGB(78, 70, 48), Color3.fromRGB(52, 60, 40), Color3.fromRGB(66, 56, 40) }
	for _, s in { -1, 1 } do
		deco(m, Vector3.new(0.06, 4.4, D - 0.4), at(s * (W / 2 + 0.04), 3.6, 0), pick(burlap), M.Fabric)
	end
	deco(m, Vector3.new(W - 0.4, 4.6, 0.06), at(0, 3.5, D / 2 + 0.04), pick(burlap), M.Fabric)
	deco(m, Vector3.new(W - 0.6, 1.4, 0.06), at(0, 3.5, -D / 2 - 0.04), pick(burlap), M.Fabric)
	-- Cut brush on the roof and against the sides.
	for k = 0, 2 do
		local b = ball(
			m,
			R(1.8, 2.4),
			floor:PointToWorldSpace(Vector3.new(-1.6 + k * 1.6, H + 0.75, R(-0.8, 1.2))),
			shade(pick(LEAVES), R(0.9, 1.2)),
			M.LeafyGrass,
			{ CanCollide = false, CanQuery = false, CastShadow = false }
		)
		b.Name = "Brush"
	end
	for _, s in { -1, 1 } do
		limb(
			m,
			floor:PointToWorldSpace(Vector3.new(s * (W / 2 + 1.1), -0.2, R(-1.5, 1.5))),
			floor:PointToWorldSpace(Vector3.new(s * (W / 2 + 0.12), H - 0.6, R(-1, 1))),
			0.2,
			shade(pick(BARK), 0.9),
			M.Wood,
			{ CanCollide = false, CanQuery = false, CastShadow = false }
		)
	end
	part(m, Vector3.new(1.2, 1.4, 1.2), at(0.8, 1.45, 1.4), dark, M.Wood) -- the stool
	return finish(
		m,
		door,
		"Hide",
		"Hunting blind",
		at(0, 3.6, 0.7),
		at(0, 3, -D / 2 - 2.4),
		at(0, 4.8, -D / 2 + 0.45),
		"DoorCreak"
	)
end

local DUMPSTERS = { Color3.fromRGB(34, 64, 40), Color3.fromRGB(40, 56, 80), Color3.fromRGB(86, 58, 40) }

-- A steel dumpster on casters, 6.6 wide and 4.2 deep: the lid hinged at the back in two halves,
-- the right one propped open a crack on a stick (you look out under it).
function Hides.dumpster(parent: Instance, floor: CFrame): Spot
	local m = model("HideDumpster", parent)
	local steel = pick(DUMPSTERS)
	local dark = Color3.fromRGB(26, 26, 26)
	local W, D = 6.6, 4.2
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local wheel = part(m, Vector3.new(0.3, 0.55, 0.55), at(sx * 2.9, 0.25, sz * 1.65), dark, M.Rubber)
			wheel.Shape = Enum.PartType.Cylinder
		end
	end
	part(m, Vector3.new(W, 0.2, D), at(0, 0.6, 0), steel, M.CorrodedMetal) -- the bottom
	local front = part(m, Vector3.new(W, 3.7, 0.15), at(0, 2.5, -D / 2 + 0.075), steel, M.CorrodedMetal)
	part(m, Vector3.new(W, 4.1, 0.15), at(0, 2.7, D / 2 - 0.075), steel, M.CorrodedMetal)
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.15, 4.1, D), at(s * (W / 2 - 0.075), 2.7, 0), steel, M.CorrodedMetal)
		part(m, Vector3.new(0.5, 0.6, D - 0.6), at(s * (W / 2 + 0.25), 2.9, 0), shade(steel, 0.8), M.Metal) -- fork sleeves
	end
	part(m, Vector3.new(W + 0.2, 0.25, 0.3), at(0, 4.3, -D / 2 - 0.1), shade(steel, 0.85), M.Metal) -- rim
	-- The lids: hinged at the back top; left shut (sloping to the front), right propped up.
	local hingeY, lidL = 4.82, D + 0.3
	local lid = Color3.fromRGB(30, 32, 30)
	for _, s in { -1, 1 } do
		local tilt = if s < 0 then math.rad(-5.4) else math.rad(7)
		part(
			m,
			Vector3.new(W / 2 - 0.05, 0.12, lidL),
			at(s * W / 4, hingeY, D / 2) * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, 0.06, -lidL / 2),
			lid,
			M.Plastic
		)
	end
	limb(
		m,
		floor:PointToWorldSpace(Vector3.new(W / 2 - 0.5, 4.4, -D / 2 + 0.1)),
		floor:PointToWorldSpace(Vector3.new(W / 2 - 0.6, 5.3, -D / 2 + 0.4)),
		0.14,
		Color3.fromRGB(80, 62, 44),
		M.Wood,
		{ CanCollide = false, CanQuery = false, CastShadow = false }
	)
	-- Bags of rubbish inside.
	for _, b in { { -1.8, 1.6, 0.5, 2 }, { 0.6, 1.5, -0.6, 1.8 }, { 2, 1.7, 0.8, 2.1 } } do
		ball(m, b[4], floor:PointToWorldSpace(Vector3.new(b[1], b[2], b[3])), Color3.fromRGB(22, 22, 24), M.Plastic, {
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
	end
	return finish(
		m,
		front,
		"Hide",
		"Dumpster",
		at(0.4, 1.5, 0.4) * CFrame.Angles(0, 0, math.rad(90)),
		at(0, 3, -D / 2 - 2.4),
		at(1.6, 4.72, -D / 2 + 0.45) * CFrame.Angles(math.rad(-6), 0, 0),
		"Locker"
	)
end

-- The school's brick (Map/School's walls, the yard wall and its pillars) and its concrete.
local BRICKS = {
	Color3.fromRGB(98, 50, 42),
	Color3.fromRGB(80, 44, 38),
	Color3.fromRGB(70, 38, 32),
	Color3.fromRGB(64, 36, 32),
}
local CONCRETE = { Color3.fromRGB(92, 92, 88), Color3.fromRGB(90, 88, 84), Color3.fromRGB(104, 102, 94) }
local IRON = { Color3.fromRGB(88, 84, 76), Color3.fromRGB(96, 70, 50) }
local RUST = Color3.fromRGB(92, 54, 38)
local LOOSE = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }

-- A heap of rubble, 8.4 wide and 6.6 deep: a slab of concrete come down at a slant, its far end
-- in the dirt and its near end propped on a block of concrete and a chunk of brick wall that came
-- down whole, so a dark gap (about 2.4 wide, 2.5 high) opens under it on -Z. A sheet of
-- corrugated iron leans across the rest of the front, rebar hangs out of the slab's broken edge,
-- and broken brick and concrete lie round it and on top. It's the school's own brick: wall come
-- down, or a builder's load dumped and left. Every piece sits on the ground or on one that does.
function Hides.rubble(parent: Instance, floor: CFrame): Spot
	local m = model("HideRubble", parent)
	local s = pick({ -1, 1 }) -- (mirrors it: which side the iron sheet is on)
	local concrete = pick(CONCRETE)
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(s * x, y, z)
	end
	-- (Turns mirror with it: yaw and roll flip, pitch doesn't.)
	local function turn(rx: number, ry: number, rz: number): CFrame
		return CFrame.Angles(rx, s * ry, s * rz)
	end
	local function brick(): Color3
		return shade(pick(BRICKS), R(0.88, 1.08))
	end
	-- The slab: its underside runs from 2.9 up at the front (z -2.6) down into the ground at z 3.
	local fall = 2.9 / 5.6
	local slabCF = floor
		* CFrame.new(0, 1.45, 0.2)
		* CFrame.Angles(math.atan(fall), 0, math.rad(R(-2.5, 2.5)))
		* CFrame.new(0, 0.35, 0)
	part(m, Vector3.new(6.6, 0.7, 6.3), slabCF, concrete, M.Concrete)
	-- What props its near end: the concrete block (behind the iron) and the chunk of wall, its
	-- bricks still in their courses. The slab's edge rests on the back of each.
	part(
		m,
		Vector3.new(1.9, 2.75, 1.6),
		at(-2.45, 1.08, -1.7) * turn(0, math.rad(R(-4, 4)), 0),
		shade(concrete, 0.92),
		M.Concrete
	)
	part(
		m,
		Vector3.new(1.5, 2.65, 2.6),
		at(2.55, 1.05, -1.9) * turn(0, math.rad(R(-8, 8)), math.rad(-4)),
		brick(),
		M.Brick
	)
	-- A sheet of corrugated iron leant across the front of the block, its top on the slab's edge.
	local iron = pick(IRON)
	local sheetCF = floor
		* CFrame.fromMatrix(Vector3.new(s * -1.95, 1.425, -2.91), Vector3.xAxis, Vector3.new(0, 3.05, 0.58).Unit)
	part(m, Vector3.new(2.7, 3.1, 0.08), sheetCF, iron, M.CorrodedMetal)
	for k = 0, 5 do
		local x = -1.125 + k * 0.45
		limb(
			m,
			sheetCF:PointToWorldSpace(Vector3.new(x, -1.5, -0.05)),
			sheetCF:PointToWorldSpace(Vector3.new(x, 1.5, -0.05)),
			0.12,
			shade(iron, 0.85),
			M.CorrodedMetal,
			LOOSE
		)
	end
	-- Rebar out of the slab's broken edge, bent down where it hangs over the gap.
	for _, b in { { 0.4, -0.5 }, { 1.2, 0.3 }, { 2.3, -0.2 } } do
		local root = slabCF:PointToWorldSpace(Vector3.new(s * b[1], 0, -2.9))
		local bend = slabCF:PointToWorldSpace(Vector3.new(s * (b[1] + b[2] * 0.4), 0.1, -3.6))
		local tip = bend + floor:VectorToWorldSpace(Vector3.new(s * b[2] * 0.3, -1.05, -0.12))
		limb(m, root, bend, 0.12, RUST, M.CorrodedMetal, LOOSE)
		limb(m, bend, tip, 0.12, RUST, M.CorrodedMetal, LOOSE)
	end
	-- Broken brick and a lump of concrete lying on the slab.
	for _, c in { { 1.7, -1.6, 1.5, 0.7, 1.1 }, { 0.8, 1.3, 1.2, 0.6, 1.4 } } do
		part(
			m,
			Vector3.new(c[3], c[4], c[5]),
			slabCF * CFrame.new(s * c[1], 0.3 + c[4] / 2, c[2]) * turn(0, R(-0.6, 0.6), 0),
			brick(),
			M.Brick
		)
	end
	part(
		m,
		Vector3.new(1.1, 0.55, 0.9),
		slabCF * CFrame.new(s * -1.2, 0.3 + 0.275, -0.4) * turn(0, R(-0.6, 0.6), 0),
		shade(concrete, 1.06),
		M.Concrete
	)
	-- Broken brick heaped down its sides, a lump of concrete and a broken coping stone at the
	-- front corners, loose bricks about.
	for _, c in
		{
			{ -3.3, 0.3, 1.3, 1.0, 1.4 },
			{ -3.3, 2.1, 1.3, 0.8, 1.3 },
			{ 3.35, 0.4, 1.2, 1.1, 1.4 },
			{ 3.3, 2.2, 1.3, 0.9, 1.3 },
		}
	do
		part(
			m,
			Vector3.new(c[3], c[4], c[5]),
			at(c[1], c[4] / 2 - 0.22, c[2]) * turn(R(-0.12, 0.12), R(-0.35, 0.35), R(-0.12, 0.12)),
			brick(),
			M.Brick
		)
	end
	part(m, Vector3.new(0.6, 0.8, 1.2), at(-3.8, 0.18, -2.0) * turn(0.1, R(-0.15, 0.15), 0), concrete, M.Concrete)
	local coping = Instance.new("WedgePart")
	coping.Size = Vector3.new(0.8, 0.9, 1.4)
	coping.CFrame = at(3.7, 0.25, -2.4) * turn(0, R(-0.15, 0.15), 0)
	coping.Color = shade(concrete, 0.96)
	coping.Material = M.Concrete
	coping.Anchored = true
	coping.TopSurface = Enum.SurfaceType.Smooth
	coping.BottomSurface = Enum.SurfaceType.Smooth
	coping.Parent = m
	for _, b in { { -3.75, -2.9 }, { 3.75, -1.0 }, { 1.2, -2.9 }, { -3.75, 2.85 }, { 3.7, 2.85 } } do
		deco(
			m,
			Vector3.new(0.9, 0.45, 0.45),
			at(b[1], 0.32, b[2]) * turn(R(-0.2, 0.2), R(0, math.pi), 0),
			brick(),
			M.Brick
		)
	end
	-- The dark under it (what you see from outside), filling the slab's low end.
	local dark = Instance.new("WedgePart")
	dark.Size = Vector3.new(3, 1.75, 3.6)
	dark.CFrame = at(0.15, 0.875, 1.2) * CFrame.Angles(0, math.pi, 0)
	dark.Color = SHADE
	dark.Material = M.Ground
	dark.Anchored = true
	dark.CanCollide = false
	dark.CanQuery = false
	dark.CanTouch = false
	dark.CastShadow = false
	dark.Parent = m
	local gap = anchor(m, at(0.6, 1.3, -2.7))
	-- Crouching in among it hides you from the creatures too (its bounding box: Minions).
	CollectionService:AddTag(m, "Concealment")
	return finish(
		m,
		gap,
		"Hide",
		"Rubble",
		at(0.45, -3, -1.3),
		at(0.45, 3, -5.6),
		at(0.45, 1.6, -1.25) * CFrame.Angles(math.rad(-3), 0, 0),
		"Pickup"
	)
end

-- Lockable: the porta-potty and the tool shed ----------------------------------------------------

local OCCUPIED_RED = Color3.fromRGB(122, 40, 34) -- (a dull red: the lock's little window)
local MOON = Color3.fromRGB(146, 160, 186) -- (the crack of moonlight between the shed's doors)
local SHUT_TIME = 0.42 -- the door swinging shut behind you
local lockables: { [Model]: Spot } = setmetatable({}, { __mode = "k" }) :: any

-- Every porta-potty and shed built (and still in the world): the debug hook finds them here.
function Hides.lockables(): { Spot }
	local out = {}
	for m, spot in lockables do
		if m.Parent then
			table.insert(out, spot)
		end
	end
	return out
end

local function template(name: string): Model?
	local lib = ServerStorage:FindFirstChild("CreatorStore")
	local t = lib and lib:FindFirstChild(name)
	return if t and t:IsA("Model") then t else nil
end

-- A Creator Store copy, ready to stand in the world: every part anchored, anything that could
-- act on its own (scripts, prompts, click detectors) taken out.
local function cloneOf(tpl: Model): Model
	local c = tpl:Clone()
	for _, d in c:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
			d:Destroy()
		end
	end
	return c
end

-- The box round some parts (an Instance's, or a list), in `frame`'s space.
local function bounds(what: Instance | { BasePart }, frame: CFrame): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	local list: { Instance } = if typeof(what) == "Instance"
		then if what:IsA("BasePart") then { what } else what:GetDescendants()
		else what :: any
	for _, d in list do
		if d:IsA("BasePart") then
			local cf, s = frame:ToObjectSpace(d.CFrame), d.Size / 2
			local ex = Vector3.new(
				math.abs(cf.XVector.X) * s.X + math.abs(cf.YVector.X) * s.Y + math.abs(cf.ZVector.X) * s.Z,
				math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z,
				math.abs(cf.XVector.Z) * s.X + math.abs(cf.YVector.Z) * s.Y + math.abs(cf.ZVector.Z) * s.Z
			)
			lo = lo:Min(cf.Position - ex)
			hi = hi:Max(cf.Position + ex)
		end
	end
	return lo, hi
end

local function sfx(name: string, at: Vector3, props: { [string]: any })
	Net.Event:FireAllClients("Sfx", name, at, props)
end

-- A few quick nudges of a hinge (a door taking up the slack of its bolt), `step` seconds apart.
local function jiggle(h: Motion.Hinge, degs: { number }, step: number)
	for i, deg in degs do
		task.delay((i - 1) * step, function()
			h.to(math.rad(deg), step * 0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		end)
	end
end

type Doors = {
	shut: () -> number, -- swings shut behind whoever stepped in; how long that takes
	bolt: (on: boolean) -> (), -- the bolt (the bar) across, or back
	open: () -> (), -- swings open to let them out, and shut again
	knock: (how: string, strength: number) -> number, -- a blow from outside; how long it moves
	boltAt: Vector3, -- where the bolt sounds
	locked: { { any } }, -- { sound, props } played as it bolts
	unlocked: { { any } }, -- ...and as it's drawn back
}

-- Wires a built porta-potty or shed: Occupied (Survivors) shuts and bolts it or lets you out, and
-- its Spot gets its Lock.
local function lockable(m: Model, spot: Spot, kind: string, stand: Vector3, face: Vector3, pitch: number, doors: Doors)
	local seq = 0
	local busyUntil = 0
	m:SetAttribute("HideKind", kind)
	m:SetAttribute("Lockable", true)
	m:SetAttribute("Locked", false)
	local function play(list: { { any } })
		for _, s in list do
			sfx(s[1], doors.boltAt, s[2])
		end
	end
	m:GetAttributeChangedSignal("Occupied"):Connect(function()
		seq += 1
		local my = seq
		if m:GetAttribute("Occupied") == true then
			local shut = doors.shut()
			task.delay(shut + 0.08, function()
				if seq == my and m.Parent and m:GetAttribute("Occupied") == true then
					doors.bolt(true)
					m:SetAttribute("Locked", true)
					play(doors.locked)
				end
			end)
		else
			local was = m:GetAttribute("Locked") == true
			m:SetAttribute("Locked", false)
			if was then
				doors.bolt(false)
				play(doors.unlocked)
			end
			-- (A blow still shaking it plays out first: the door swings on a box at rest.)
			task.delay(math.max(if was then 0.16 else 0, busyUntil - os.clock()), function()
				if seq == my and m.Parent then
					doors.open()
				end
			end)
		end
	end)
	spot.Lock = {
		kind = kind,
		stand = stand,
		face = face,
		pitch = pitch,
		knock = function(how: string, strength: number)
			local now = os.clock()
			if now < busyUntil or m:GetAttribute("Locked") ~= true or not m.Parent then
				return
			end
			busyUntil = now + doors.knock(how, math.clamp(strength, 0, 1))
		end,
	}
	lockables[m] = spot
end

-- The outhouse (Hides.outhouse, above): lockable like the shed. In, the door pulled to and the
-- button turned across; the blows shove it in against the button, or rattle it out on its hinges.
lockOuthouse = function(
	m: Model,
	spot: Spot,
	leaf: Model,
	latch: BasePart,
	latchBy: CFrame,
	latchAcross: CFrame,
	floor: CFrame,
	W: number,
	D: number
)
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	local hinge = Motion.hinge(leaf, at(-(W - 0.6) / 2, 1.95, -D / 2 - 0.02), Vector3.yAxis)
	local OUT = 1 -- (+ swings it outward)
	lockable(
		m,
		spot,
		"outhouse",
		floor:PointToWorldSpace(Vector3.new(0, 3, -D / 2 - 0.9)),
		at(0, 3.8, -D / 2).Position,
		1,
		{
			shut = function(): number
				hinge.set(OUT * math.rad(14))
				hinge.to(0, SHUT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				return SHUT_TIME
			end,
			bolt = function(on: boolean)
				Motion.move(latch, if on then latchAcross else latchBy, if on then 0.22 else 0.18)
			end,
			open = function()
				-- Out you go: it swings wide, then falls to again on its own.
				hinge.to(OUT * math.rad(80), 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				task.delay(1.6, function()
					if m.Parent and m:GetAttribute("Occupied") ~= true then
						hinge.to(0, 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
					end
				end)
			end,
			knock = function(how: string, strength: number): number
				if how == "bang" or how == "thump" then
					hinge.to(-OUT * math.rad(1.6 * strength), 0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
					task.delay(0.07, function()
						hinge.to(0, 0.35, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
					end)
					return 0.45
				elseif how == "rattle" then
					jiggle(hinge, { OUT * 0.7, -OUT * 0.3, OUT * 0.55, 0 }, 0.08)
					return 0.4
				end
				return 0
			end,
			boltAt = latchAcross.Position,
			locked = {
				{ "PropBump", { Volume = 0.42, PlaybackSpeed = 1.55 } },
				{ "Click", { Volume = 0.28, PlaybackSpeed = 0.7 } },
			},
			unlocked = { { "PropBump", { Volume = 0.3, PlaybackSpeed = 1.75 } } },
		}
	)
end

-- A porta-potty (CreatorStore.PortaPotty: 4.9 by 4.6, 9.3 tall, its door on -Z, a toilet, a paper
-- holder and a sanitizer inside). The door swings on its hinge edge (worked out from the door's own
-- parts: its Hinge, else across from its lock); its slide bolt shoots across as you lock it and
-- the lock's little window turns red (its VACANT sign is taken off). Blows rattle the door against the bolt,
-- or rock the whole box back on its skids.
function Hides.portaPotty(parent: Instance, floor: CFrame): Spot
	local tpl = template("PortaPotty")
	if not tpl then
		warn("[Hides] ServerStorage.CreatorStore.PortaPotty is missing: an outhouse instead")
		return Hides.outhouse(parent, floor)
	end
	local m = model("HidePortaPotty", parent)
	local box = cloneOf(tpl)
	box:PivotTo(floor) -- (its pivot: the floor's centre, the door on -Z)
	box.Parent = m
	local lo, hi = bounds(box, floor)
	local door: Model? = nil
	for _, d in box:GetDescendants() do
		if d:IsA("Model") and d.Name == "Door" then
			door = d
			break
		end
	end
	-- The panel: the door's biggest visible part.
	local panel: BasePart? = nil
	local most = 0
	for _, d in if door then door:GetDescendants() else {} do
		if d:IsA("BasePart") and d.Transparency < 0.9 and d.Size.X * d.Size.Y * d.Size.Z > most then
			panel, most = d, d.Size.X * d.Size.Y * d.Size.Z
		end
	end
	local plo, phi = Vector3.new(-1.15, 0.15, lo.Z), Vector3.new(1.15, 7.7, lo.Z + 0.2)
	if panel then
		plo, phi = bounds(panel, floor)
	end
	local mid = (plo + phi) / 2
	-- Which edge it hangs on: its Hinge part's side, else the side away from its lock (else left).
	local side = -1
	local hingePart = door and door:FindFirstChild("Hinge", true)
	local lockModel = door and door:FindFirstChild("Lock", true)
	if hingePart and hingePart:IsA("BasePart") then
		side = if floor:PointToObjectSpace(hingePart.Position).X > mid.X then 1 else -1
	elseif lockModel then
		local llo, lhi = bounds(lockModel, floor)
		side = if (llo.X + lhi.X) / 2 > mid.X then -1 else 1
	end
	-- It opens outward, the free edge out toward -Z: about its Hinge part (the axis it was made to
	-- swing on), else the hinge edge of its outer face.
	local out = -side
	local hingeX, hingeZ = if side < 0 then plo.X else phi.X, plo.Z
	if hingePart and hingePart:IsA("BasePart") then
		local h = floor:PointToObjectSpace(hingePart.Position)
		hingeX, hingeZ = h.X, h.Z
	end
	local swing = if door then Motion.hinge(door, floor * CFrame.new(hingeX, mid.Y, hingeZ)) else nil
	-- The slide bolt inside (the thin bar on the lock's knob), the sign, the lock's window.
	local lever: BasePart? = nil
	local knob = door and door:FindFirstChild("Lock controller thingy", true)
	for _, d in if knob then knob:GetDescendants() else {} do
		if d:IsA("Part") then
			lever = d
			break
		end
	end
	local leverHome = if lever then lever.CFrame else nil
	local leverShot = if leverHome
		then CFrame.new(floor:VectorToWorldSpace(Vector3.new(out * 0.22, 0, 0))) * leverHome
		else nil
	-- (No VACANT / OCCUPIED sign on the door: nobody's out here checking. Only the lock's little
	-- window says it's bolted.)
	for _, d in box:GetDescendants() do
		if d:IsA("TextLabel") and d.Name == "Sign" then
			local gui = d:FindFirstAncestorWhichIsA("SurfaceGui")
			if gui then
				gui:Destroy()
			else
				d:Destroy()
			end
		end
	end
	local window: BasePart? = nil
	for _, d in if lockModel then lockModel:GetDescendants() else {} do
		if d:IsA("BasePart") and d.Color.G > d.Color.R * 1.5 and d.Color.G > d.Color.B * 1.5 then
			window = d -- (green: vacant)
			break
		end
	end
	local windowColor = if window then window.Color else Color3.new()

	local spot = finish(
		m,
		anchor(m, floor * CFrame.new(mid.X, 3.6, plo.Z - 0.35)),
		"Hide",
		"Porta-potty",
		floor * CFrame.new(mid.X, 3.1, phi.Z + 1.55),
		-- (Out on the latch side: clear of the door as it swings open past you.)
		floor * CFrame.new(mid.X + out * 1.35, 3, lo.Z - 2.5),
		floor * CFrame.new(mid.X, 4.85, phi.Z + 1.05),
		"DoorCreak"
	)
	-- Rocks back on the back edge of its skids (the front lifting a hair) when something hits the door.
	local rock = Motion.hinge(m, floor * CFrame.new(0, lo.Y, hi.Z), Vector3.xAxis)
	local OPEN = math.rad(72)
	local boltAt = if leverHome then leverHome.Position else floor:PointToWorldSpace(Vector3.new(mid.X, 4.3, phi.Z))
	lockable(
		m,
		spot,
		"portaPotty",
		floor:PointToWorldSpace(Vector3.new(mid.X, 3, plo.Z - 2.3)),
		floor:PointToWorldSpace(Vector3.new(mid.X, 4.2, plo.Z)),
		1.12,
		{
			shut = function(): number
				if not swing then
					return 0
				end
				-- (You pulled it to behind you: from open, shut.)
				swing.set(out * OPEN * 0.8)
				swing.to(0, SHUT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				return SHUT_TIME
			end,
			bolt = function(on: boolean)
				if window then
					window.Color = if on then OCCUPIED_RED else windowColor
				end
				if lever and leverHome and leverShot then
					Motion.move(lever, if on then leverShot else leverHome, 0.12)
				end
			end,
			open = function()
				if not swing then
					return
				end
				swing.to(out * OPEN, 0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				task.delay(1.1, function()
					if m.Parent and m:GetAttribute("Occupied") ~= true then
						-- (The spring pulls it to behind you.)
						swing.to(0, 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
						task.delay(0.55, function()
							if m.Parent and m:GetAttribute("Occupied") ~= true then
								sfx("PropBump", floor:PointToWorldSpace(Vector3.new(mid.X, 3.5, plo.Z)), {
									Volume = 0.3,
									PlaybackSpeed = 1.7,
								})
							end
						end)
					end
				end)
			end,
			knock = function(how: string, strength: number): number
				if how == "bang" or how == "thump" then
					rock.to(
						math.rad(1.8 * strength) * R(0.85, 1.15),
						0.07,
						Enum.EasingStyle.Quad,
						Enum.EasingDirection.Out
					)
					task.delay(0.08, function()
						rock.to(0, 0.42, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
					end)
					return 0.56
				elseif how == "rattle" and swing then
					local k = math.max(strength, 0.3)
					jiggle(swing, { out * 2.4 * k, out * 0.3, out * 1.8 * k, out * 0.5, out * 1.2 * k, 0 }, 0.075)
					return 0.5
				end
				return 0
			end,
			boltAt = boltAt,
			locked = {
				{ "Unlock", { Volume = 0.55, PlaybackSpeed = 1.22 } },
				{ "Click", { Volume = 0.3, PlaybackSpeed = 0.75 } },
			},
			unlocked = { { "Unlock", { Volume = 0.5, PlaybackSpeed = 1.05 } } },
		}
	)
	return spot
end

-- The Creator Store ToolShed as it's meant to stand (9.26 wide, 9.14 tall, 14 deep, its doors at
-- -Z): where its doorway, walls and floor are. The inside is laid out on these, scaled to the shed
-- as it comes. It has no floor (only joists) and its doors are part of its mesh (they can't swing,
-- and don't render from inside), so a plank floor and the inside of a pair of doors go in.
local SHED = {
	W = 9.26,
	H = 9.14,
	D = 14,
	doorZ = -5.7, -- the doors' plane
	doorHalf = 2.3, -- half the doorway
	doorTop = 6.22,
	inX = 4.18, -- inside the side walls
	backZ = 6.55, -- inside the back wall
	joist = 0.41, -- the top of its floor frame
	floor = 1.2, -- the top of the plank floor laid on it (the doorway's sill)
	bar = 3.0, -- the bar across the doors, this far over the floor
	-- Its roof is a plain gable: the underside 8.7 up under the ridge, falling 0.97 a stud out to
	-- the eaves (4.28 at the walls). The lining keeps under it (see `ceil`).
	ridge = 8.7,
	fall = 0.97,
}
local PLANK = Color3.fromRGB(86, 70, 52)
local HANDLE = Color3.fromRGB(128, 102, 70)
local STEEL = Color3.fromRGB(76, 78, 80)

-- Normalises the shed as it comes (raw from the Store it's ~11 times too big, its pivot in the
-- middle): scaled to SHED.D deep, its doors turned to -Z, the middle of its base on `floor`.
-- Returns its size.
local function standShed(box: Model, floor: CFrame): Vector3
	local cf, size = box:GetBoundingBox()
	if size.Z > SHED.D * 1.5 or size.Z < SHED.D * 0.6 then
		local k = SHED.D / size.Z
		pcall(function()
			box:ScaleTo(box:GetScale() * k)
		end)
		cf, size = box:GetBoundingBox()
	end
	-- Its doors: the thin, tall panels at one end.
	local ends = 0
	for _, d in box:GetDescendants() do
		if d:IsA("BasePart") then
			local plo, phi = bounds(d, cf)
			local c = (plo + phi) / 2
			if phi.Z - plo.Z < 0.6 and phi.Y - plo.Y > size.Y * 0.3 and math.abs(c.Z) > size.Z * 0.3 then
				ends += if c.Z > 0 then 1 else -1
			end
		end
	end
	local base = cf
		* (if ends > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
		* CFrame.new(0, -size.Y / 2, 0)
	box:PivotTo(floor * base:ToObjectSpace(box:GetPivot()))
	return size
end

-- A wooden tool shed (CreatorStore.ToolShed), its double doors on -Z. Inside: a plank floor, the
-- inside of its doors (boards, rails and braces, a crack of moonlight between them, a bar in
-- brackets to drop across), boarded walls and ceiling, and a shed's things: a shovel and a broom
-- leant by the door, a saw on a nail, a shelf of tins and jars, a workbench with a vice and a
-- toolbox, a drum and a box. You watch the doors from just inside them; blows from outside jolt
-- them against the bar.
function Hides.shed(parent: Instance, floor: CFrame): Spot
	local tpl = template("ToolShed")
	if not tpl then
		warn("[Hides] ServerStorage.CreatorStore.ToolShed is missing: an outhouse instead")
		return Hides.outhouse(parent, floor)
	end
	local m = model("HideShed", parent)
	local box = cloneOf(tpl)
	local size = standShed(box, floor)
	box.Parent = m
	local kx, ky, kz = size.X / SHED.W, size.Y / SHED.H, size.Z / SHED.D
	local function P(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x * kx, y * ky, z * kz)
	end
	local fy, dz, dh = SHED.floor, SHED.doorZ, SHED.doorHalf
	local inside = model("Inside", m)

	-- The plank floor, laid on the joists right across (no gap down to the ground).
	local boards = 9
	local bw = SHED.inX * 2 / boards
	local depth = SHED.backZ - (dz + 0.06)
	for i = 1, boards do
		deco(
			inside,
			Vector3.new(bw * kx - 0.02, (fy - SHED.joist) * ky, depth * kz),
			P(-SHED.inX + (i - 0.5) * bw, (fy + SHED.joist) / 2, dz + 0.06 + depth / 2),
			shade(PLANK, R(0.72, 0.92)),
			M.WoodPlanks
		)
	end

	-- The inside of the doors: each leaf boards, rails and a brace, hung on its jamb.
	local leafH = SHED.doorTop - fy
	local leafZ = dz + 0.09 -- (its outer face just inside the doors' plane)
	local leaves: { { hinge: Motion.Hinge, inward: number } } = {}
	for _, s in { -1, 1 } do
		local leaf = model(if s < 0 then "LeafL" else "LeafR", inside)
		local w = dh - 0.035 -- (the gap between them: the crack)
		local cx = s * (0.035 + w / 2)
		for b = 0, 2 do
			deco(
				leaf,
				Vector3.new(w / 3 * kx - 0.015, leafH * ky, 0.12),
				P(cx + (b - 1) * w / 3, fy + leafH / 2, leafZ),
				shade(PLANK, R(0.62, 0.8)),
				M.WoodPlanks
			)
		end
		for _, y in { fy + 0.55, SHED.doorTop - 0.55 } do
			deco(leaf, Vector3.new(w * kx - 0.1, 0.45 * ky, 0.07), P(cx, y, leafZ + 0.095), shade(PLANK, 0.58), M.Wood)
		end
		-- The brace: up from the bottom rail at the hinge side to the top rail at the gap.
		local a = P(cx - s * (w / 2 - 0.3), fy + 0.8, leafZ + 0.095).Position
		local b = P(cx + s * (w / 2 - 0.3), SHED.doorTop - 0.8, leafZ + 0.095).Position
		deco(
			leaf,
			Vector3.new(0.4 * kx, (b - a).Magnitude, 0.07),
			CFrame.fromMatrix((a + b) / 2, floor.LookVector:Cross((b - a).Unit), (b - a).Unit),
			shade(PLANK, 0.55),
			M.Wood
		)
		-- A bracket for the bar (an iron strap under it, and its lip in front).
		local bx = s * 1.35
		deco(leaf, Vector3.new(0.16, 0.05, 0.4), P(bx, fy + SHED.bar - 0.24, leafZ + 0.26), STEEL, M.CorrodedMetal)
		deco(leaf, Vector3.new(0.16, 0.62, 0.05), P(bx, fy + SHED.bar - 0.02, leafZ + 0.44), STEEL, M.CorrodedMetal)
		table.insert(leaves, {
			hinge = Motion.hinge(leaf, P(s * dh, fy + leafH / 2, leafZ - 0.06)),
			inward = s, -- (the left one swings in the negative way, the right the positive)
		})
	end
	-- The crack: moonlight in the gap between them, and a thin line of it across the floor. (One-
	-- sided, on the face in here: from outside a glowing part in the gap reads as a light tube.)
	local crack =
		deco(inside, Vector3.new(0.1, (leafH - 0.25) * ky, 0.02), P(0, fy + leafH / 2, dz + 0.015), MOON, M.Neon, {
			Name = "Crack",
			Transparency = 1,
		})
	local glow = Instance.new("SurfaceGui")
	glow.Face = Enum.NormalId.Back -- (+Z: into the shed)
	glow.LightInfluence = 0
	glow.Brightness = 1.4
	glow.PixelsPerStud = 20
	glow.Parent = crack
	local seam = Instance.new("Frame")
	seam.Size = UDim2.fromScale(1, 1)
	seam.BorderSizePixel = 0
	seam.BackgroundColor3 = MOON
	seam.BackgroundTransparency = 0.15
	seam.Parent = glow
	deco(inside, Vector3.new(0.08, 0.02, 2.2 * kz), P(0, fy + 0.012, dz + 1.25), MOON, M.Neon, {
		Name = "CrackLight",
		Transparency = 0.72,
	})
	-- Lined inside (whatever its mesh shows from in here, you only see boards): the front wall round
	-- the doors, up to the roof's slope; the two slopes of the ceiling; the side walls.
	local function ceil(x: number): number -- (the lining's top: just under the roof)
		return SHED.ridge - 0.08 - SHED.fall * math.abs(x)
	end
	local LINE = shade(PLANK, 0.5)
	local function gable(x0: number, x1: number, y0: number, y1: number, z: number)
		-- A right triangle of boarding in the front wall: the square corner at (x0, y0), along to
		-- x1 and up to y1.
		local w = Instance.new("WedgePart")
		w.Size = Vector3.new(0.12, math.abs(y1 - y0) * ky, math.abs(x1 - x0) * kx)
		local back = floor.XVector * (if x0 > x1 then 1 else -1)
		w.CFrame = CFrame.fromMatrix(
			P((x0 + x1) / 2, (y0 + y1) / 2, z).Position,
			floor.YVector:Cross(back),
			floor.YVector,
			back
		)
		w.Color = LINE
		w.Material = M.WoodPlanks
		w.Anchored = true
		w.CanCollide = false
		w.CanQuery = false
		w.CanTouch = false
		w.CastShadow = false
		w.Parent = inside
	end
	local eaveY = ceil(SHED.inX)
	local lineZ = dz + 0.09 -- (flush with the leaves)
	for _, s in { -1, 1 } do
		-- Beside the doorway: square up to the eaves, then the slope.
		deco(
			inside,
			Vector3.new((SHED.inX - dh) * kx, (eaveY - fy) * ky, 0.12),
			P(s * (dh + SHED.inX) / 2, (fy + eaveY) / 2, lineZ),
			LINE,
			M.WoodPlanks
		)
		gable(s * dh, s * SHED.inX, eaveY, ceil(dh), lineZ)
		-- Over the doors, up to the ridge (a hair inside the others where they overlap).
		gable(0, s * (ceil(0) - SHED.doorTop) / SHED.fall, SHED.doorTop, ceil(0), lineZ + 0.012)
		-- A jamb, its top cut to the slope.
		local jTop = ceil(dh + 0.42) - 0.02
		deco(
			inside,
			Vector3.new(0.42 * kx, (jTop - fy) * ky, 0.14),
			P(s * (dh + 0.21), (fy + jTop) / 2, dz + 0.1),
			shade(PLANK, 0.6),
			M.Wood
		)
		-- The ceiling's slope on this side, ridge to eave, from the front wall to the back.
		local run, drop = SHED.inX * kx, (ceil(0) - eaveY) * ky
		local z0, z1 = dz + 0.15, SHED.backZ + 0.05
		deco(
			inside,
			Vector3.new(math.sqrt(run * run + drop * drop) + 0.06, 0.12, (z1 - z0) * kz),
			P(s * SHED.inX / 2, (ceil(0) + eaveY) / 2, (z0 + z1) / 2)
				* CFrame.Angles(0, 0, -s * math.atan2(drop, run))
				* CFrame.new(0, -0.06, 0),
			LINE,
			M.WoodPlanks
		)
		-- The side wall, up to the eave.
		deco(
			inside,
			Vector3.new(0.1, (eaveY - fy) * ky, (z1 - dz - 0.03) * kz),
			P(s * (SHED.inX - 0.03), (fy + eaveY) / 2, (dz + 0.03 + z1) / 2),
			LINE,
			M.WoodPlanks
		)
	end
	-- A lintel board over the doors.
	local lintelY = SHED.doorTop + 0.1
	deco(
		inside,
		Vector3.new(2 * ((ceil(0) - lintelY - 0.1) / SHED.fall) * kx, 0.2 * ky, 0.06),
		P(0, lintelY, dz + 0.18),
		shade(PLANK, 0.6),
		M.Wood
	)
	-- The bar: stood on end by the right jamb while nobody's in; across the brackets once you are.
	local barAcross = P(0, fy + SHED.bar, leafZ + 0.26)
	local barBy = P(dh + 0.62, fy + 1.9, leafZ + 0.3) * CFrame.Angles(0, 0, math.rad(84))
	local bar = deco(inside, Vector3.new(3.6 * kx, 0.4, 0.22), barBy, shade(PLANK, 0.85), M.Wood, { Name = "Bar" })

	-- A shovel and a broom leant on the wall left of the door, a saw on a nail right of it.
	local function lean(a: Vector3, b: Vector3, d: number, color: Color3, material: Enum.Material): Part
		return limb(inside, P(a.X, a.Y, a.Z).Position, P(b.X, b.Y, b.Z).Position, d, color, material, LOOSE)
	end
	lean(Vector3.new(-2.88, fy + 1.05, dz + 0.78), Vector3.new(-3.05, fy + 3.85, dz + 0.28), 0.14, HANDLE, M.Wood)
	local blade = P(-2.86, fy + 0.55, dz + 0.86) * CFrame.Angles(math.rad(-10), 0, math.rad(-3))
	deco(inside, Vector3.new(0.8, 1.05, 0.05), blade, STEEL, M.CorrodedMetal)
	deco(inside, Vector3.new(0.36, 0.08, 0.08), P(-3.06, fy + 3.93, dz + 0.27), HANDLE, M.Wood) -- (its grip)
	lean(Vector3.new(-3.72, fy + 0.85, dz + 0.74), Vector3.new(-3.64, fy + 3.45, dz + 0.27), 0.12, HANDLE, M.Wood)
	deco(inside, Vector3.new(0.86, 0.2, 0.36), P(-3.73, fy + 0.86, dz + 0.78), shade(PLANK, 0.7), M.Wood) -- (its stock)
	deco(inside, Vector3.new(0.8, 0.72, 0.3), P(-3.73, fy + 0.38, dz + 0.8), Color3.fromRGB(112, 96, 64), M.Fabric)
	-- (A hand saw on its nail, the blade hanging down.)
	local saw = P(3.3, fy + 3.3, dz + 0.22)
	deco(inside, Vector3.new(0.42, 0.46, 0.09), saw, HANDLE, M.Wood)
	deco(
		inside,
		Vector3.new(0.5, 1.45, 0.03),
		saw * CFrame.new(0.02, -0.92, 0) * CFrame.Angles(0, 0, math.rad(4)),
		STEEL,
		M.Metal
	)
	-- A shelf on the left wall: tins and jars.
	local shelfX = -SHED.inX + 0.47
	deco(inside, Vector3.new(0.94, 0.1, 3.6 * kz), P(shelfX, fy + 2.25, dz + 2.3), shade(PLANK, 0.7), M.Wood)
	for _, z in { dz + 0.75, dz + 3.85 } do
		deco(inside, Vector3.new(0.08, 0.5, 0.08), P(shelfX - 0.36, fy + 1.95, z), STEEL, M.CorrodedMetal)
	end
	for i, c in
		{
			{ dz + 0.9, 0.55, 0.62, Color3.fromRGB(96, 84, 62), M.CorrodedMetal },
			{ dz + 1.55, 0.55, 0.62, Color3.fromRGB(70, 82, 92), M.CorrodedMetal },
			{ dz + 2.3, 0.38, 0.5, Color3.fromRGB(120, 116, 96), M.Glass },
			{ dz + 2.8, 0.34, 0.44, Color3.fromRGB(110, 104, 84), M.Glass },
			{ dz + 3.5, 0.6, 0.55, Color3.fromRGB(104, 62, 46), M.CorrodedMetal },
		}
	do
		local tin = deco(
			inside,
			Vector3.new(c[3], c[2], c[2]),
			P(shelfX + R(-0.1, 0.1), fy + 2.3 + c[3] / 2, c[1]) * CFrame.Angles(0, 0, math.rad(90)),
			c[4],
			c[5],
			{ Transparency = if c[5] == M.Glass then 0.3 else 0 }
		)
		tin.Shape = Enum.PartType.Cylinder
		tin.Name = "Tin" .. i
	end
	-- The workbench along the right wall: a vice and a toolbox on it, a box under it.
	local benchX = SHED.inX - 0.75
	local benchZ0, benchZ1 = dz + 0.85, dz + 5
	local benchZ = (benchZ0 + benchZ1) / 2
	deco(
		inside,
		Vector3.new(1.5, 0.22, (benchZ1 - benchZ0) * kz),
		P(benchX, fy + 2.48, benchZ),
		shade(PLANK, 0.8),
		M.Wood,
		{
			Name = "Workbench",
		}
	)
	deco(
		inside,
		Vector3.new(1.3, 0.12, (benchZ1 - benchZ0 - 0.3) * kz),
		P(benchX, fy + 0.6, benchZ),
		shade(PLANK, 0.66),
		M.Wood
	)
	for _, lx in { -0.6, 0.6 } do
		for _, lz in { benchZ0 + 0.2, benchZ1 - 0.2 } do
			deco(inside, Vector3.new(0.26, 2.37, 0.26), P(benchX + lx, fy + 1.185, lz), shade(PLANK, 0.55), M.Wood)
		end
	end
	local top = fy + 2.59
	deco(inside, Vector3.new(0.5, 0.42, 0.62), P(benchX - 0.5, top + 0.21, benchZ0 + 0.45), STEEL, M.CorrodedMetal) -- the vice
	deco(inside, Vector3.new(0.1, 0.1, 0.9), P(benchX - 0.8, top + 0.3, benchZ0 + 0.45), STEEL, M.Metal) -- (its handle)
	deco(
		inside,
		Vector3.new(0.6, 0.55, 1.25),
		P(benchX + 0.15, top + 0.275, benchZ0 + 2.2),
		Color3.fromRGB(112, 46, 38),
		M.CorrodedMetal
	) -- toolbox
	deco(inside, Vector3.new(0.08, 0.08, 0.7), P(benchX + 0.15, top + 0.62, benchZ0 + 2.2), STEEL, M.Metal)
	lean(
		Vector3.new(benchX - 0.45, top + 0.05, benchZ0 + 3.2),
		Vector3.new(benchX - 0.3, top + 0.05, benchZ0 + 3.95),
		0.09,
		HANDLE,
		M.Wood
	) -- a hammer
	deco(inside, Vector3.new(0.42, 0.14, 0.14), P(benchX - 0.3, top + 0.08, benchZ0 + 3.98), STEEL, M.Metal)
	-- Creator Store things on the floor (where there are any): a drum by the shelf's end, a box
	-- under the bench.
	for _, want in
		{
			{ "RustyDrum", -SHED.inX + 1.1, fy, dz + 5.3, 20 },
			{ "CardboardBox", SHED.inX - 0.9, fy + 0.66, benchZ0 + 2.1, 0 }, -- (on the bench's bottom shelf)
		}
	do
		local t = template(want[1])
		if t then
			local c = cloneOf(t)
			for _, d in c:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
				end
			end
			c:PivotTo(P(want[2], want[3], want[4]) * CFrame.Angles(0, math.rad(want[5]), 0))
			c.Parent = inside
		end
	end

	local spot = finish(
		m,
		anchor(m, P(0, 3.4, dz - 0.9)),
		"Hide",
		"Shed",
		P(0.45, fy + 3, dz + 3.3),
		floor * CFrame.new(0.9, 3, -size.Z / 2 - 1.9),
		P(0, fy + 4.6, dz + 2.7),
		"DoorCreak"
	)
	local barAt = barAcross.Position
	lockable(
		m,
		spot,
		"shed",
		floor:PointToWorldSpace(Vector3.new(0, 3, -size.Z / 2 - 0.8)),
		P(0, 3.8, dz - 0.15).Position,
		0.9,
		{
			shut = function(): number
				-- (From inside you see them pulled to: from ajar, shut.)
				for i, l in leaves do
					l.hinge.set(l.inward * math.rad(13))
					task.delay((i - 1) * 0.07, function()
						l.hinge.to(0, SHUT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					end)
				end
				return SHUT_TIME + 0.07
			end,
			bolt = function(on: boolean)
				Motion.move(
					bar,
					if on then barAcross else barBy,
					if on then 0.3 else 0.22,
					Enum.EasingStyle.Quad,
					if on then Enum.EasingDirection.In else Enum.EasingDirection.Out
				)
			end,
			open = function() end, -- (the doors you see from outside are the shed's own: they stay put)
			knock = function(how: string, strength: number): number
				if how == "bang" or how == "thump" then
					-- Shoved in against the bar, and back; the bar jumps in its brackets.
					for _, l in leaves do
						local a = l.inward * math.rad(1.5 * strength) * R(0.8, 1.2)
						l.hinge.to(a, 0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
						task.delay(0.07, function()
							l.hinge.to(0, 0.35, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
						end)
					end
					if strength > 0.5 then
						Motion.move(bar, barAcross * CFrame.new(0, 0.07, 0), 0.05)
						task.delay(0.06, function()
							Motion.move(bar, barAcross, 0.2, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
						end)
					end
					return 0.45
				elseif how == "rattle" then
					-- Pulled at: they give a hair, outward, and back against the bar.
					for _, l in leaves do
						local o = -l.inward
						jiggle(l.hinge, { o * 0.5, -o * 0.4, o * 0.45, 0 }, 0.08)
					end
					return 0.4
				end
				return 0
			end,
			boltAt = barAt,
			locked = {
				{ "PropBump", { Volume = 0.5, PlaybackSpeed = 1.45 } },
				{ "Click", { Volume = 0.3, PlaybackSpeed = 0.6 } },
			},
			unlocked = { { "PropBump", { Volume = 0.35, PlaybackSpeed = 1.7 } } },
		}
	)
	return spot
end

-- Placing them -----------------------------------------------------------------------------------

-- The footprint each kind needs, centred on its floor point: w across (local X), d deep (local
-- Z, the way out is -Z), h tall; `slope` is the most the ground may vary under it. `canopy`: a tree
-- whose crown reaches into it goes too (the tall ones, a canopy would cut through their roof).
export type Foot = { w: number, d: number, h: number, slope: number, sink: number, canopy: boolean? }
Hides.FOOT = {
	thicket = { w = 7.4, d = 6.8, h = 6, slope = 1.8, sink = 0.15 },
	hollowLog = { w = 5, d = 13.6, h = 4.6, slope = 1.0, sink = 0.2 },
	treeHollow = { w = 6.2, d = 6.2, h = 12, slope = 1.4, sink = 0.2 },
	leanTo = { w = 6.6, d = 6, h = 5.4, slope = 1.1, sink = 0.1 },
	deerBlind = { w = 6, d = 6, h = 7.4, slope = 0.7, sink = 0.05 },
	dumpster = { w = 7.4, d = 4.8, h = 5.6, slope = 0.6, sink = 0.05 },
	outhouse = { w = 5.2, d = 5.6, h = 8.2, slope = 0.8, sink = 0.05 },
	rubble = { w = 8.4, d = 6.6, h = 4.6, slope = 1.0, sink = 0.3 },
	portaPotty = { w = 5.6, d = 5.4, h = 9.8, slope = 0.5, sink = 0.05, canopy = true },
	shed = { w = 10, d = 14.6, h = 9.8, slope = 0.9, sink = 0.12, canopy = true },
} :: { [string]: Foot }

Hides.BUILD = {
	thicket = Hides.thicket,
	hollowLog = Hides.hollowLog,
	treeHollow = Hides.treeHollow,
	leanTo = Hides.leanTo,
	deerBlind = Hides.deerBlind,
	dumpster = Hides.dumpster,
	outhouse = Hides.outhouse,
	rubble = Hides.rubble,
	portaPotty = Hides.portaPotty,
	shed = Hides.shed,
} :: { [string]: (Instance, CFrame) -> Spot }

-- Where each kind belongs: "wild" ones only out in the woods, a "bush" (the thicket) wherever
-- bushes grow anyway, "built" ones anywhere people have been. Inside a placer's `builtUp` area (a
-- school's grounds, a yard) the wild ones are refused, and a thicket too unless a bush or some
-- brush (Nature.bush, Nature.undergrowth: one of its `clear` folders) stands within BUSHY of it.
Hides.SETTING = {
	thicket = "bush",
	hollowLog = "wild",
	treeHollow = "wild",
	leanTo = "wild",
	deerBlind = "wild",
	outhouse = "wild",
	cabinet = "built",
	dumpster = "built",
	rubble = "built",
	portaPotty = "built",
	shed = "built",
} :: { [string]: string }
local BUSHY = 20
local BUSHES = { Bush = true, Brush = true } -- (the models' names)

export type Line = { points: { Vector3 }, half: number, cover: boolean?, tag: string? }
export type PlacerOpts = {
	parent: Instance,
	ground: (x: number, z: number) -> number?, -- world surface y (nil: nothing to stand on)
	allowed: ((p: Vector3, r: number, line: Line?) -> boolean)?, -- the night's own keep-outs
	builtUp: ((p: Vector3) -> boolean)?, -- in here only built kinds, and bushy thickets (SETTING)
	paths: { Line }?, -- never stand on these
	clear: { Instance }?, -- vegetation folders: what of theirs is in the way is taken out
	clearR: { [string]: number }?, -- per clear folder: how far its things reach from their pivot
	clearSolid: { [string]: boolean }?, -- clear folders (trees) whose things only count by their trunk
	scan: { Instance }?, -- keep clear of every prompt under these
	keep: { { p: Vector3, r: number } }?, -- other points to keep clear (spawns, patrol points...)
	have: { Vector3 }?, -- hides already there (they count for coverage and spacing)
	gap: number?, -- least distance between two hides (default 22)
	onPlaced: ((spot: Spot, floor: CFrame, kind: string) -> ())?,
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function segDist(p: Vector3, a: Vector3, b: Vector3): number
	local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local ap = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
	local len2 = ab:Dot(ab)
	local t = if len2 > 1e-6 then math.clamp(ap:Dot(ab) / len2, 0, 1) else 0
	return (ap - ab * t).Magnitude
end

function Hides.lineDist(p: Vector3, line: Line): number
	local best = math.huge
	local pts = line.points
	for i = 1, #pts - 1 do
		best = math.min(best, segDist(p, pts[i], pts[i + 1]))
	end
	return best
end

-- A placer: `try(kind, centre, out)` fits one hide there (or says why not); `near(...)` looks
-- round a point; `cover(lines, reach, pick)` walks paths and puts one wherever the path is more
-- than `reach` from any hide. `spots` lists what it built, `centres` every hide it knows of.
function Hides.placer(opts: PlacerOpts)
	local P = {}
	P.spots = {} :: { Spot }
	P.kinds = {} :: { string }
	P.floors = {} :: { CFrame }
	P.centres = table.clone(opts.have or {}) :: { Vector3 }
	P.skipped = {} :: { string }
	local gap = opts.gap or 22
	local paths = opts.paths or {}
	local clear = opts.clear or {}
	local keep = table.clone(opts.keep or {})
	local prompts: { Vector3 } = {}
	for _, root in opts.scan or {} do
		for _, d in root:GetDescendants() do
			if d:IsA("ProximityPrompt") and d.Parent and d.Parent:IsA("BasePart") then
				table.insert(prompts, (d.Parent :: BasePart).Position)
			end
		end
	end

	-- Vegetation, bucketed: each thing's pivot and how far it reaches.
	local CELL = 24 -- (no less than BUSHY: a 3 by 3 block of cells reaches that far)
	local veg: { [number]: { { inst: Instance, p: Vector3, r: number, bush: boolean } } } = {}
	local clearSet: { [Instance]: boolean } = {}
	local soft, trunks = {} :: { Instance }, {} :: { Instance }
	for _, folder in clear do
		table.insert(if opts.clearSolid and opts.clearSolid[folder.Name] then trunks else soft, folder)
	end
	local function key(x: number, z: number): number
		return (math.floor(x / CELL) + 4000) * 8192 + (math.floor(z / CELL) + 4000)
	end
	for _, folder in clear do
		clearSet[folder] = true
		local r = (opts.clearR and opts.clearR[folder.Name]) or 2.5
		for _, c in folder:GetChildren() do
			local p = if c:IsA("Model") then c:GetPivot().Position elseif c:IsA("BasePart") then c.Position else nil
			if p then
				local k = key(p.X, p.Z)
				veg[k] = veg[k] or {}
				table.insert(veg[k], { inst = c, p = p, r = r, bush = BUSHES[c.Name] == true })
			end
		end
	end
	-- Does a bush (or brush) still stand within BUSHY of here?
	local function bushNear(c: Vector3): boolean
		for ix = -1, 1 do
			for iz = -1, 1 do
				for _, v in veg[key(c.X + ix * CELL, c.Z + iz * CELL)] or {} do
					if v.bush and v.inst.Parent and (flat(v.p) - c).Magnitude < BUSHY then
						return true
					end
				end
			end
		end
		return false
	end
	local function owner(inst: Instance): Instance?
		local node: Instance? = inst
		while node and node.Parent do
			if clearSet[node.Parent] then
				return node
			end
			node = node.Parent
		end
		return nil
	end

	local solid = OverlapParams.new()
	solid.FilterType = Enum.RaycastFilterType.Exclude
	solid.RespectCanCollide = false
	local exclude = { workspace.Terrain } :: { Instance }
	for _, f in clear do
		table.insert(exclude, f)
	end
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Exclude
	down.IgnoreWater = false

	-- Is anything not vegetation (a building, a prop, a wall, another hide) in this box?
	local function blocked(cf: CFrame, size: Vector3): boolean
		solid.FilterDescendantsInstances = exclude
		for _, hit in workspace:GetPartBoundsInBox(cf, size, solid) do
			if hit.Transparency < 1 or hit.CanCollide then
				return true
			end
		end
		return false
	end

	-- Is there a floor, a deck or water over the ground here (a hide stands on bare ground)?
	local function covered(x: number, z: number, gy: number): boolean
		down.FilterDescendantsInstances = clear
		local hit = workspace:Raycast(Vector3.new(x, gy + 30, z), Vector3.new(0, -32, 0), down)
		if not hit then
			return false
		end
		if hit.Instance ~= workspace.Terrain then
			return hit.Position.Y > gy + 0.25
		end
		return hit.Material == M.Water
	end

	function P.try(kind: string, centre: Vector3, out: Vector3, line: Line?): (Spot?, string)
		local foot = Hides.FOOT[kind]
		local build = Hides.BUILD[kind]
		if not foot or not build then
			return nil, "no such kind"
		end
		local o = flat(out)
		if o.Magnitude < 1e-3 then
			return nil, "no way out"
		end
		o = o.Unit
		local c = flat(centre)
		local rad = math.max(foot.w, foot.d) / 2
		if opts.allowed and not opts.allowed(c, rad, line) then
			return nil, "keep-out"
		end
		if opts.builtUp and opts.builtUp(c) then
			local setting = Hides.SETTING[kind] or "wild"
			if setting == "wild" then
				return nil, "too wild for here"
			elseif setting == "bush" and not bushNear(c) then
				return nil, "no bushes here"
			end
		end
		local f0 = CFrame.lookAt(c, c + o)
		local function corner(x: number, z: number): Vector3
			return f0:PointToWorldSpace(Vector3.new(x, 0, z))
		end
		-- Off every path (its corners and its middle).
		local hw, hd = foot.w / 2, foot.d / 2
		for _, q in { c, corner(-hw, -hd), corner(hw, -hd), corner(-hw, hd), corner(hw, hd), corner(0, hd) } do
			for _, ln in paths do
				if Hides.lineDist(q, ln) < ln.half + 0.5 then
					return nil, "on a path"
				end
			end
		end
		for _, h in P.centres do
			if (flat(h) - c).Magnitude < gap then
				return nil, "another hide"
			end
		end
		for _, k in keep do
			if (flat(k.p) - c).Magnitude < k.r + rad then
				return nil, "a spot kept clear"
			end
		end
		for _, p in prompts do
			if (flat(p) - c).Magnitude < rad + 3.5 then
				return nil, "a prompt"
			end
		end
		-- The ground under it: level enough, bare.
		local lo, hi = math.huge, -math.huge
		for _, xz in
			{
				{ 0, 0 },
				{ -0.9, -0.9 },
				{ 0.9, -0.9 },
				{ -0.9, 0.9 },
				{ 0.9, 0.9 },
				{ 0, -0.9 },
				{ 0, 0.9 },
				{ -0.9, 0 },
				{ 0.9, 0 },
			}
		do
			local q = corner(xz[1] * hw, xz[2] * hd)
			local y = opts.ground(q.X, q.Z)
			if not y then
				return nil, "no ground"
			end
			if covered(q.X, q.Z, y) then
				return nil, "a floor or water"
			end
			lo, hi = math.min(lo, y), math.max(hi, y)
		end
		if hi - lo > foot.slope then
			return nil, "too steep"
		end
		local floorY = lo - foot.sink
		local floor = CFrame.lookAt(Vector3.new(c.X, floorY, c.Z), Vector3.new(c.X, floorY, c.Z) + o)
		if blocked(floor * CFrame.new(0, foot.h / 2 + 0.4, 0), Vector3.new(foot.w, foot.h - 0.6, foot.d)) then
			return nil, "something stands there"
		end
		-- The way out: about level, and nothing in it.
		local e = floor:PointToWorldSpace(Vector3.new(0, 0, -hd - 2.4))
		local ey = opts.ground(e.X, e.Z)
		if not ey or math.abs(ey - floorY) > 1.8 or covered(e.X, e.Z, ey) then
			return nil, "no way out"
		end
		if blocked(floor * CFrame.new(0, 3.1, -hd - 2.2), Vector3.new(3, 4.4, 4)) then
			return nil, "the way out is blocked"
		end
		-- Clear the vegetation out of the footprint and the way out.
		local function inBox(p: Vector3, r: number): boolean
			local lp = floor:PointToObjectSpace(p)
			return math.abs(lp.X) < hw + r and lp.Z < hd + r and lp.Z > -hd - 4 - r
		end
		local gone: { [Instance]: boolean } = {}
		for ix = -1, 1 do
			for iz = -1, 1 do
				local list = veg[key(c.X + ix * CELL, c.Z + iz * CELL)]
				for _, v in list or {} do
					if not gone[v.inst] and v.inst.Parent and inBox(v.p, v.r) then
						gone[v.inst] = true
					end
				end
			end
		end
		-- (Trees by their trunks only: a canopy overhead is fine, unless it reaches into a tall one.)
		local box = floor * CFrame.new(0, foot.h / 2 + 0.3, -2)
		local boxSize = Vector3.new(foot.w + 1, foot.h, foot.d + 4.5)
		for _, group in { { list = soft, collide = false }, { list = trunks, collide = not foot.canopy } } do
			if #group.list > 0 then
				local inc = OverlapParams.new()
				inc.FilterType = Enum.RaycastFilterType.Include
				inc.FilterDescendantsInstances = group.list
				inc.RespectCanCollide = group.collide
				for _, hit in workspace:GetPartBoundsInBox(box, boxSize, inc) do
					local own = owner(hit)
					if own then
						gone[own] = true
					end
				end
			end
		end
		for inst in gone do
			inst:Destroy()
		end
		local spot = build(opts.parent, floor)
		spot.Model:SetAttribute("HideKind", kind)
		-- Step out onto the ground as it really lies there.
		local ex = spot.Exit.Position
		local exy = opts.ground(ex.X, ex.Z)
		if exy then
			spot.Exit = spot.Exit + Vector3.new(0, exy + 3 - ex.Y, 0)
		end
		table.insert(P.spots, spot)
		table.insert(P.kinds, kind)
		table.insert(P.floors, floor)
		table.insert(P.centres, c)
		table.insert(prompts, spot.Prompt.Parent and (spot.Prompt.Parent :: BasePart).Position or c)
		if opts.onPlaced then
			opts.onPlaced(spot, floor, kind)
		end
		return spot, ""
	end

	-- Somewhere round `centre`, rmin..rmax out, facing `face` (a point) or away from the centre.
	function P.near(kinds: { string }, centre: Vector3, rmin: number, rmax: number, face: Vector3?): (Spot?, string)
		local why = "nothing fits"
		local steps = math.max(1, math.floor((rmax - rmin) / 4))
		for i = 0, steps do
			local r = rmin + (rmax - rmin) * i / steps
			local n = math.max(8, math.floor(r * 2 * math.pi / 6))
			for k = 0, n - 1 do
				local a = (k + (i % 2) * 0.5) / n * 2 * math.pi
				local p = flat(centre) + Vector3.new(math.cos(a), 0, math.sin(a)) * r
				local out = if face then flat(face) - p else p - flat(centre)
				for _, kind in kinds do
					local spot, reason = P.try(kind, p, out)
					if spot then
						return spot, ""
					end
					why = reason
				end
			end
		end
		return nil, why
	end

	-- The point `s` studs along a polyline, and its direction there.
	local function along(pts: { Vector3 }, s: number): (Vector3, Vector3)
		local left = s
		for i = 1, #pts - 1 do
			local a, b = flat(pts[i]), flat(pts[i + 1])
			local len = (b - a).Magnitude
			if left <= len or i == #pts - 1 then
				local d = if len > 1e-3 then (b - a) / len else Vector3.xAxis
				return a + d * math.clamp(left, 0, len), d
			end
			left -= len
		end
		return flat(pts[1]), Vector3.xAxis
	end
	local function lengthOf(pts: { Vector3 }): number
		local t = 0
		for i = 1, #pts - 1 do
			t += (flat(pts[i + 1]) - flat(pts[i])).Magnitude
		end
		return t
	end
	local function nearestHide(p: Vector3): number
		local best = math.huge
		for _, h in P.centres do
			best = math.min(best, (flat(h) - p).Magnitude)
		end
		return best
	end

	-- Walks every line that's `cover`ed and, wherever it's more than `reach` from a hide, puts one
	-- a little ahead beside it (facing the path), trying the kinds `pick` gives in order.
	function P.cover(lines: { Line }, reach: number, pickKinds: (n: number, at: Vector3) -> { string })
		local STEP = 4
		for li, line in lines do
			if line.cover == false then
				continue
			end
			local pts = line.points
			local total = lengthOf(pts)
			local s = 0
			while s <= total do
				local p = along(pts, s)
				if nearestHide(p) <= reach then
					s += STEP
					continue
				end
				local placed = false
				local why = "nothing fits"
				for _, ahead in { 0.75, 0.55, 0.9, 0.35, 0.15, 1.0 } do
					local s2 = math.min(total, s + reach * ahead)
					local q, dir = along(pts, s2)
					local nrm = Vector3.new(-dir.Z, 0, dir.X)
					local kinds = pickKinds(#P.spots + 1, q)
					local first = if (#P.spots + li) % 2 == 0 then 1 else -1
					for _, kind in kinds do
						local foot = Hides.FOOT[kind]
						for _, side in { first, -first } do
							for _, extra in { 0, 2.5, 5 } do
								for _, slide in { 0, 4, -4 } do
									local off = line.half + 2.2 + foot.d / 2 + extra
									local c = q + dir * slide + nrm * side * off
									local spot, reason = P.try(kind, c, -nrm * side, line)
									if spot then
										placed = true
										break
									end
									why = reason
								end
								if placed then
									break
								end
							end
							if placed then
								break
							end
						end
						if placed then
							break
						end
					end
					if placed then
						break
					end
				end
				if not placed then
					table.insert(
						P.skipped,
						string.format("%s at (%d, %d): %s", line.tag or ("line " .. li), p.X, p.Z, why)
					)
					s += 14 -- (don't grind on the same bad stretch)
				else
					s += STEP
				end
			end
		end
	end

	-- How far the worst point of the covered lines is from a hide, and how many points are over
	-- `reach` (after placing).
	function P.worst(lines: { Line }, reach: number): (number, Vector3?, number, number)
		local worst, at, over, n = 0, nil, 0, 0
		for _, line in lines do
			if line.cover == false then
				continue
			end
			local total = lengthOf(line.points)
			local s = 0
			while s <= total do
				local p = along(line.points, s)
				local d = nearestHide(p)
				n += 1
				if d > reach then
					over += 1
				end
				if d > worst then
					worst, at = d, p
				end
				s += 4
			end
		end
		return worst, at, over, n
	end

	return P
end

return Hides
