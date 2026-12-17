-- ModuleScript → Client.Nights.Career.Turrets
-- The town brawl's turrets, as they're seen and heard (Shared.BrawlTurrets: the switch
-- BRAWL_TURRETS, every number and the owner's words; 2026-12-16). The server keeps one ball, an
-- ObjectValue and a few attributes a turret (server Career/Turrets); everything else is made
-- here, on each client, round that ball:
--   • the body (Shared.BrawlTurretLooks): what stays put, and a head that turns. The head's aim
--     is worked out here as the server works its own out: from the same start (the model's Aim
--     attribute, set as it takes a target), toward the same target (the ObjectValue), by the
--     same sums (Shared.BrawlTurrets.lead and turn). With nobody to be on it looks from side to
--     side.
--   • its fire, by kind. Laser: a beam down its aim to what it's on (thicker and brighter the
--     longer it burns), or to the world while it's still coming round. Gun: tracers at its own
--     rate and spread down its aim (the server's rounds are scattered the same way, not the
--     same ones). Plasma: the very bolts of each burst, from the aim and seed the server sends
--     ("BrawlTurret" "burst"). Fire: a jet of flame down its aim.
--   • what's heard: a loop on the nearest few that are firing (T.Loud), a clank and sparks as
--     one is hit, the burst and the crash as one goes ("BrawlTurret" "pop").
--   • a small white mark over your own, so you know which are with you.
--   • the recall (Shared.BrawlTurrets' TURRET_RECALL, 2026-12-17): while you're a fighter, R (a
--     pad's left trigger) with one of the four squares in hand asks the server to take back
--     every turret of that kind that's yours ("Drive" { career = "Turrets", act = "recall",
--     item }). With anything else in hand the key is passed on untouched: it stays whatever
--     else's it is. What went is drawn when the server says so ("BrawlTurret" "recall"): a disc
--     of the kind's colour closing on each, a thin line of light going up, one quiet sound for
--     the lot. No words.
-- Nothing is made per shot: tracers and bolts are parts kept and used again, moved all at once
-- (BulkMoveTo) by the one render step, which is only connected while there's a turret or a shot.
-- Past T.Far from the camera a turret's fire isn't drawn and its head turns a few times a second.
-- workspace's BrawlTurretsClient (set here once a second) says what this costs: for measuring.
-- Inert with BRAWL_TURRETS off.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local TS = require(ReplicatedStorage.Shared.BrawlTurrets)
local Looks = require(ReplicatedStorage.Shared.BrawlTurretLooks)

local Turrets = {}

local T = TS.T
local KINDS: { [string]: any } = T.Kinds
local AIM_UP = Vector3.new(0, T.Body, 0)
local PARK = CFrame.new(0, -4000, 0) -- where a spare tracer waits
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local FLAME = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SWAY = math.rad(T.Sway) -- how far either side its head looks with nobody to be on
local LIGHT = 1.1 -- a turret's own light, and how far it reaches
local LIGHT_RANGE = 15
local MAX_SHOTS = { Gun = 220, Plasma = 200 } -- tracers and bolts in the air at once, at the most
local FX = "BrawlTurretFx"
local RECALL = "BrawlTurretRecall" -- the recall key's action
local STUDIO = RunService:IsStudio()

type View = {
	model: Model,
	core: BasePart,
	kind: string,
	spec: any,
	pos: Vector3,
	value: ObjectValue,
	head: BasePart,
	muzzle: Attachment,
	light: PointLight,
	sparks: ParticleEmitter,
	aim: Vector3, -- where it points, as the server has it
	sway: number, -- 0..1: how much of its idle look is on it
	phase: number,
	on: Instance?,
	onPos: Vector3?,
	onAt: number,
	drift: Vector3,
	lockAt: number,
	firing: boolean,
	heat: number,
	acc: number,
	side: number,
	hp: number,
	clankAt: number,
	flareAt: number,
	burstAt: number,
	rayAt: number,
	reach: number,
	away: number,
	sound: Sound?,
	beams: { Beam }?,
	tip: Attachment?,
	tipLight: PointLight?,
	tipSparks: ParticleEmitter?,
	flash: ParticleEmitter?,
	jet: ParticleEmitter?,
	hot: ParticleEmitter?,
	glare: PointLight?,
	conns: { RBXScriptConnection },
}

type Shot = {
	kind: string,
	part: BasePart,
	trail: Trail?,
	pos: Vector3,
	dir: Vector3,
	left: number,
	speed: number,
	wall: boolean, -- it ends on the world (sparks there)
	view: View?,
	fresh: boolean, -- just let go: drawn at the muzzle for a frame, so its streak starts there
	dead: boolean, -- where it ended, for a frame (its streak reaches it), then put away
}

local Audio: any = nil
local Hotbar: any = nil
local Controls: any = nil
local recallBound = false
local askedAt = -99
local keyPresses = 0
local inited = false
local me = Players.LocalPlayer
local views: { [Instance]: View } = {}
local count = 0
local shots: { Shot } = {}
local spare: { [string]: { Shot } } = { Gun = {}, Plasma = {} }
local madeShots: { [string]: number } = { Gun = 0, Plasma = 0 }
local conn: RBXScriptConnection? = nil
local rng = Random.new()
local frame = 0
local soundAt = 0
local skipAt = 0
local spent, steps, saidAt = 0, 0, 0
local fxFolder: Folder? = nil
local PUFFS = 10
local puffs: { { at: Attachment, by: { [string]: ParticleEmitter } } } = {}
local puffNext = 0
local world = RaycastParams.new()
world.FilterType = Enum.RaycastFilterType.Exclude
world.RespectCanCollide = true
world.IgnoreWater = true

-- Small things ------------------------------------------------------------------------------------

local function fx(): Folder
	local f = fxFolder
	if not f or not f.Parent then
		f = Instance.new("Folder")
		f.Name = FX
		f.Parent = workspace
		fxFolder = f
	end
	return f
end

local function plain(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end

local function facing(pos: Vector3, aim: Vector3): CFrame
	return CFrame.lookAt(pos, pos + aim, if math.abs(aim.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
end

local function seq(a: Color3, b: Color3?, c: Color3?): ColorSequence
	if b and c then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, a),
			ColorSequenceKeypoint.new(0.4, b),
			ColorSequenceKeypoint.new(1, c),
		})
	end
	return ColorSequence.new(a, b or a)
end

local function fade(from: number, to: number): NumberSequence
	return NumberSequence.new(from, to)
end

-- What a shot's line looks past: every body, the turrets themselves, what's drawn here.
local function refreshSkip(now: number)
	skipAt = now + 0.6
	local skip: { Instance } = { fx() }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, m in CollectionService:GetTagged("BrawlStandIn") do
		table.insert(skip, m)
	end
	for _, name in { T.Folder, "Minions", "Flames" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	world.FilterDescendantsInstances = skip
end

-- How far along `dir` from `from` before the world's in the way, `most` at the most.
local function reachOf(from: Vector3, dir: Vector3, most: number): (number, boolean)
	local r = workspace:Raycast(from, dir * most, world)
	if r then
		return r.Distance, true
	end
	return most, false
end

-- A few sparks of `kind`'s colour at `pos`. (A handful of emitters taken in turn, each put there
-- and asked for `n`: two in one frame are never the same one.)
local function puff(kind: string, pos: Vector3, n: number)
	puffNext = puffNext % PUFFS + 1
	local slot = puffs[puffNext]
	if not slot or not slot.at.Parent then
		local at = Instance.new("Attachment")
		at.Name = "BrawlTurretPuff"
		at.Parent = workspace.Terrain
		slot = { at = at, by = {} }
		puffs[puffNext] = slot
	end
	local e = slot.by[kind]
	if not e then
		local spec = KINDS[kind]
		e = Instance.new("ParticleEmitter")
		e.Name = kind
		e.Enabled = false
		e.Texture = SPARKLE
		e.Color = seq(spec.Core, spec.Color)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(1, 0),
		})
		e.Transparency = fade(0, 1)
		e.Lifetime = NumberRange.new(0.25, 0.6)
		e.Speed = NumberRange.new(14, 38)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Drag = 2.5
		e.Acceleration = Vector3.new(0, -30, 0)
		e.Parent = slot.at
		slot.by[kind] = e
	end
	slot.at.WorldPosition = pos
	e:Emit(n)
end

-- Shots: tracers and bolts ------------------------------------------------------------------------

local function newShot(kind: string): Shot?
	local spec = KINDS[kind]
	if madeShots[kind] >= MAX_SHOTS[kind] then
		return nil
	end
	madeShots[kind] += 1
	local p = Instance.new("Part")
	p.Name = kind
	p.Material = Enum.Material.Neon
	plain(p)
	-- (Its streak: a ribbon between two points on it, left behind as it flies and fading. It's
	-- what's seen of a round that crosses the street in two or three frames.)
	local wide: number
	if kind == "Gun" then
		p.Size = Vector3.new(0.3, 0.3, 6)
		p.Color = spec.Core
		wide = 0.2
	else
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(1.9, 1.9, 1.9)
		p.Color = spec.Color
		wide = 0.85
		local glow = Instance.new("PointLight")
		glow.Color = spec.Color
		glow.Brightness = 1.6
		glow.Range = 9
		glow.Shadows = false
		glow.Parent = p
	end
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, wide, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -wide, 0)
	a1.Parent = p
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = seq(spec.Color)
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Lifetime = if kind == "Gun" then 0.11 else 0.34
	trail.Transparency = fade(if kind == "Gun" then 0.05 else 0.15, 1)
	trail.WidthScale = NumberSequence.new(1, if kind == "Gun" then 0.5 else 0.1)
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = p
	p.CFrame = PARK
	p.Parent = fx()
	return {
		kind = kind,
		part = p,
		trail = trail,
		pos = Vector3.zero,
		dir = Vector3.zAxis,
		left = 0,
		speed = 0,
		wall = false,
		fresh = false,
		dead = false,
	}
end

-- A tracer or a bolt of `v`'s on its way along `dir` (drawn only: the server flies its own).
local function launch(v: View, dir: Vector3, from: Vector3)
	local spec = v.spec
	local s = table.remove(spare[v.kind]) or newShot(v.kind)
	if not s then
		return
	end
	local most = spec.Range - spec.Muzzle
	local reach, wall = reachOf(from, dir, most)
	s.pos, s.dir, s.left, s.speed, s.wall, s.view = from, dir, reach, spec.Speed, wall, v
	s.fresh, s.dead = true, false
	s.part.CFrame = facing(from, dir)
	local trail = s.trail
	if trail then
		trail:Clear()
		trail.Enabled = true
	end
	table.insert(shots, s)
end

local moveParts: { BasePart } = {}
local moveTo: { CFrame } = {}

local function fly(dt: number)
	table.clear(moveParts)
	table.clear(moveTo)
	local i = 1
	while i <= #shots do
		local s = shots[i]
		table.insert(moveParts, s.part)
		if s.dead then
			-- (It was seen where it ended: away with it.)
			if s.trail then
				s.trail.Enabled = false
			end
			table.insert(moveTo, PARK)
			s.view = nil
			table.insert(spare[s.kind], s)
			shots[i] = shots[#shots]
			shots[#shots] = nil
			continue
		elseif s.fresh then
			s.fresh = false
			table.insert(moveTo, facing(s.pos, s.dir))
			i += 1
			continue
		end
		local len = math.min(s.speed * dt, s.left)
		local hitAt: Vector3? = nil
		-- (Whoever its turret is on: the one it most likely met. The server says who it really did.)
		local v = s.view
		local onPos = if v and v.on and v.onPos then v.onPos + AIM_UP else nil
		if onPos and TS.offLine(onPos, s.pos, s.dir, len) <= KINDS[s.kind].Radius then
			s.dead = true
			hitAt = onPos
			len = math.clamp((onPos - s.pos):Dot(s.dir), 0, len)
		end
		s.pos += s.dir * len
		s.left -= len
		if not s.dead and s.left <= 0.01 then
			s.dead = true
			hitAt = if s.wall then s.pos else nil
		end
		if hitAt then
			puff(s.kind, hitAt, if s.kind == "Plasma" then 8 else 3)
		end
		table.insert(moveTo, facing(s.pos, s.dir))
		i += 1
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveTo, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Building one ------------------------------------------------------------------------------------

local function emitter(parent: Instance, texture: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = texture
	e.LightEmission = 1
	e.LightInfluence = 0 -- (it's lit by itself: as bright at night as by day)
	e.Parent = parent
	return e
end

-- The laser's beam: a white core in a wide glow of its colour, from the lens to `tip`.
local function beamsFor(v: View)
	local spec = v.spec
	local tip = Instance.new("Attachment")
	tip.Name = "BrawlTurretBeamEnd"
	tip.WorldPosition = v.pos
	tip.Parent = workspace.Terrain
	local list = {}
	for i, color in { spec.Color, spec.Core } do
		local b = Instance.new("Beam")
		b.Name = if i == 1 then "Glow" else "Line"
		b.Attachment0 = v.muzzle
		b.Attachment1 = tip
		b.Color = seq(color)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Transparency = NumberSequence.new(if i == 1 then 0.45 else 0)
		b.FaceCamera = true
		b.Segments = 1
		b.Enabled = false
		b.Parent = v.head
		list[i] = b
	end
	local light = Instance.new("PointLight")
	light.Color = spec.Color
	light.Brightness = 2.4
	light.Range = 12
	light.Shadows = false
	light.Enabled = false
	light.Parent = tip
	local burn = emitter(tip, SPARKLE)
	burn.Color = seq(spec.Core, spec.Color)
	burn.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	burn.Lifetime = NumberRange.new(0.15, 0.4)
	burn.Speed = NumberRange.new(8, 22)
	burn.SpreadAngle = Vector2.new(180, 180)
	burn.Rate = 45
	v.beams, v.tip, v.tipLight, v.tipSparks = list, tip, light, burn
end

local function build(model: Model, core: BasePart, value: ObjectValue, kind: string, spec: any): View
	local pos = core.Position
	local aim0 = model:GetAttribute("Aim")
	local aim: Vector3 = if typeof(aim0) == "Vector3" and aim0.Magnitude > 0.5 then aim0.Unit else Vector3.new(0, 0, -1)
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(0.2, 0.2, 0.2)
	head.Transparency = 1
	plain(head)
	head.CFrame = facing(pos, aim)
	head.Parent = model
	Looks.shape(kind, function(group, name, size, cf, color, material, shape)
		if group == "Core" then
			return core
		end
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		plain(p)
		if group == "Head" then
			p.Massless = true
			p.CFrame = head.CFrame * cf
			p.Parent = model
			local w = Instance.new("WeldConstraint")
			w.Part0 = head
			w.Part1 = p
			w.Parent = p
			p.Anchored = false -- (it goes where the head goes)
		else
			p.CFrame = CFrame.new(pos) * cf
			p.Parent = model
		end
		return p
	end)
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	-- (A particle leaves along its attachment's +Y: turned so that's out of the barrel.)
	muzzle.CFrame = CFrame.new(0, 0, -spec.Muzzle) * CFrame.Angles(math.rad(-90), 0, 0)
	muzzle.Parent = head
	local light = Instance.new("PointLight")
	light.Color = spec.Color
	light.Brightness = LIGHT
	light.Range = LIGHT_RANGE
	light.Shadows = false
	light.Parent = core
	local at = Instance.new("Attachment")
	at.Name = "Sparks"
	at.Parent = core
	local sparks = emitter(at, SPARKLE)
	sparks.Color = seq(Color3.new(1, 1, 1), spec.Color)
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(0.2, 0.5)
	sparks.Speed = NumberRange.new(12, 30)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, -40, 0)
	local hp0 = model:GetAttribute("HpBar")
	local v: View = {
		model = model,
		core = core,
		kind = kind,
		spec = spec,
		pos = pos,
		value = value,
		head = head,
		muzzle = muzzle,
		light = light,
		sparks = sparks,
		aim = aim,
		sway = 0,
		phase = rng:NextNumber(0, 6.28),
		onAt = 0,
		drift = Vector3.zero,
		lockAt = 0,
		firing = false,
		heat = 0,
		acc = 0,
		side = 1,
		hp = if typeof(hp0) == "number" then hp0 else 1,
		clankAt = 0,
		flareAt = 0,
		burstAt = 0,
		rayAt = 0,
		reach = spec.Range,
		away = 0,
		conns = {},
	}
	if kind == "Laser" then
		beamsFor(v)
	elseif kind == "Gun" or kind == "Plasma" then
		local flash = emitter(muzzle, SPARKLE)
		flash.Color = seq(spec.Core, spec.Color)
		flash.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if kind == "Gun" then 2.2 else 3),
			NumberSequenceKeypoint.new(1, 0),
		})
		flash.Lifetime = NumberRange.new(0.05, if kind == "Gun" then 0.1 else 0.3)
		flash.Speed = NumberRange.new(4, if kind == "Gun" then 16 else 26)
		flash.SpreadAngle = if kind == "Gun" then Vector2.new(18, 18) else Vector2.new(60, 60)
		v.flash = flash
	elseif kind == "Fire" then
		-- The jet: gouts of flame the length of its reach, white-hot at the mouth; a thin bright
		-- core in it; and the light it throws on whatever's under it.
		local speed = 62
		local jet = emitter(muzzle, FLAME)
		jet.Color = seq(spec.Core, spec.Color, Color3.fromRGB(150, 34, 12))
		jet.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(0.45, 5),
			NumberSequenceKeypoint.new(1, 8.5),
		})
		jet.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(0.12, 0.02),
			NumberSequenceKeypoint.new(0.7, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		jet.Speed = NumberRange.new(speed * 0.9, speed * 1.1)
		jet.Lifetime = NumberRange.new(spec.Range / speed * 0.85, spec.Range / speed)
		jet.SpreadAngle = Vector2.new(spec.Cone * 0.7, spec.Cone * 0.7)
		jet.Rotation = NumberRange.new(0, 360)
		jet.RotSpeed = NumberRange.new(-120, 120)
		jet.Acceleration = Vector3.new(0, 5, 0)
		jet.Rate = 120
		jet.LightEmission = 0.6 -- (not all light: by day a flame of pure light washes out against the sky)
		jet.Brightness = 2
		v.jet = jet
		local hot = emitter(muzzle, FLAME)
		hot.Name = "Hot"
		hot.Color = seq(Color3.new(1, 1, 1), spec.Core)
		hot.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 2.6) })
		hot.Transparency = fade(0.1, 1)
		hot.Speed = NumberRange.new(speed * 1.2, speed * 1.4)
		hot.Lifetime = NumberRange.new(0.2, 0.3)
		hot.SpreadAngle = Vector2.new(4, 4)
		hot.Rate = 50
		v.hot = hot
		local out = Instance.new("Attachment")
		out.Name = "Jet"
		out.Position = Vector3.new(0, 0, -spec.Range * 0.4)
		out.Parent = head
		local glare = Instance.new("PointLight")
		glare.Color = spec.Color
		glare.Brightness = 3
		glare.Range = 30
		glare.Shadows = false
		glare.Enabled = false
		glare.Parent = out
		v.glare = glare
	end
	-- (The small white mark over your own.)
	if model:GetAttribute("Owner") == me.UserId then
		local gui = Instance.new("BillboardGui")
		gui.Name = "Mine"
		gui.Adornee = core
		gui.Size = UDim2.fromOffset(16, 16)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 6.3, 0)
		gui.AlwaysOnTop = false -- (as the health bars: and always-on-top wasn't drawn at all when looked at, 2026-12-16)
		gui.LightInfluence = 0
		gui.MaxDistance = T.Own
		local mark = Instance.new("Frame")
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.fromScale(0.5, 0.5)
		mark.Size = UDim2.fromOffset(10, 10)
		mark.Rotation = 45
		mark.BackgroundColor3 = Color3.new(1, 1, 1)
		mark.BorderSizePixel = 0
		mark.Parent = gui
		local edge = Instance.new("UIStroke")
		edge.Color = Color3.new(0, 0, 0)
		edge.Transparency = 0.35
		edge.Thickness = 1
		edge.Parent = mark
		gui.Parent = core
	end
	return v
end

-- A ring of its colour out from where it appeared, and the clunk of it locking in place.
local function arrive(v: View)
	local ring = Instance.new("Part")
	ring.Name = "Arrive"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = v.spec.Color
	ring.Size = Vector3.new(0.15, 2, 2)
	ring.Transparency = 0.2
	plain(ring)
	ring.CFrame = CFrame.new(v.pos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = fx()
	TweenService:Create(ring, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.15, 13, 13),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.5)
	v.flareAt = os.clock() + 0.35
	if Audio and v.away < 200 then
		Audio.playAt("CareerLever", v.pos, { Volume = 0.3, PlaybackSpeed = 1.25, RollOffMaxDistance = 140 })
	end
end

-- Its health went down: sparks off it, a clank, its light up for a moment.
local function struck(v: View)
	local k = v.model:GetAttribute("HpBar")
	if typeof(k) ~= "number" then
		return
	end
	local was = v.hp
	v.hp = k
	local now = os.clock()
	if k >= was or v.away > T.Far then
		return
	end
	v.sparks:Emit(math.clamp(math.floor((was - k) * 40), 3, 14))
	v.flareAt = now + 0.12
	if Audio and now - v.clankAt > 0.14 and v.away < 220 then
		v.clankAt = now
		Audio.playAt("CareerClank", v.pos, {
			Volume = 0.28,
			PlaybackSpeed = rng:NextNumber(1.3, 1.8),
			RollOffMaxDistance = 160,
			FadeAfter = 0.5,
		})
	end
end

local step: (number) -> ()

local function bind()
	if not conn then
		conn = RunService.RenderStepped:Connect(function(dt: number)
			step(dt)
		end)
	end
end

local function drop(model: Instance)
	local v = views[model]
	if not v then
		return
	end
	views[model] = nil
	count -= 1
	for _, c in v.conns do
		c:Disconnect()
	end
	if v.tip then
		v.tip:Destroy()
	end
	if v.sound then
		v.sound:Destroy()
	end
	for _, s in shots do
		if s.view == v then
			s.view = nil
		end
	end
end

local function add(model: Instance)
	if not model:IsA("Model") or views[model] then
		return
	end
	task.spawn(function()
		local core = model:WaitForChild("Core", 8)
		local value = model:WaitForChild("Target", 8)
		local kind = model:GetAttribute("Kind")
		local spec = if typeof(kind) == "string" then KINDS[kind] else nil
		if
			not core
			or not core:IsA("BasePart")
			or not value
			or not value:IsA("ObjectValue")
			or not spec
			or views[model]
			or not model:IsDescendantOf(workspace)
		then
			return
		end
		local v = build(model, core, value, kind :: string, spec)
		views[model] = v
		count += 1
		local cam = workspace.CurrentCamera
		v.away = if cam then (v.pos - cam.CFrame.Position).Magnitude else 0
		table.insert(
			v.conns,
			model:GetAttributeChangedSignal("HpBar"):Connect(function()
				struck(v)
			end)
		)
		arrive(v)
		bind()
	end)
end

-- One going up, or winking out -------------------------------------------------------------------

-- `how` "killed": the burst (a flash, a ring, sparks, shards, the crash). "old": a fizzle.
local function pop(pos: Vector3, kind: string, how: string)
	local spec = KINDS[kind]
	local cam = workspace.CurrentCamera
	if not spec or not cam or (pos - cam.CFrame.Position).Magnitude > T.Far then
		return
	end
	local away = (pos - cam.CFrame.Position).Magnitude
	if how ~= "killed" then
		puff(kind, pos, 14)
		if Audio and away < 160 then
			Audio.playAt("CareerSpark", pos, { Volume = 0.25, PlaybackSpeed = 1.4, RollOffMaxDistance = 120 })
		end
		return
	end
	local ball = Instance.new("Part")
	ball.Name = "Pop"
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = spec.Core
	ball.Size = Vector3.new(3, 3, 3)
	ball.Transparency = 0.05
	plain(ball)
	ball.CFrame = CFrame.new(pos)
	ball.Parent = fx()
	local glow = Instance.new("PointLight")
	glow.Color = spec.Color
	glow.Brightness = 6
	glow.Range = 34
	glow.Shadows = false
	glow.Parent = ball
	TweenService:Create(ball, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(17, 17, 17),
		Transparency = 1,
	}):Play()
	TweenService:Create(glow, TweenInfo.new(0.35), { Brightness = 0 }):Play()
	Debris:AddItem(ball, 0.45)
	local ring = Instance.new("Part")
	ring.Name = "PopRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = spec.Color
	ring.Size = Vector3.new(0.25, 4, 4)
	ring.Transparency = 0.1
	plain(ring)
	ring.CFrame = CFrame.new(pos)
		* CFrame.Angles(rng:NextNumber(-0.5, 0.5), 0, math.rad(90) + rng:NextNumber(-0.5, 0.5))
	ring.Parent = fx()
	TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.25, 34, 34),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.55)
	puff(kind, pos, 46)
	-- (What's left of it, thrown out and falling.)
	for _ = 1, 7 do
		local shard = Instance.new("Part")
		shard.Name = "Shard"
		shard.Size = Vector3.new(rng:NextNumber(0.5, 1.3), rng:NextNumber(0.25, 0.6), rng:NextNumber(0.6, 1.6))
		shard.Color = if rng:NextNumber() < 0.3 then spec.Color else spec.Shell
		shard.Material = if shard.Color == spec.Color then Enum.Material.Neon else Enum.Material.Metal
		plain(shard)
		shard.Anchored = false
		shard.CFrame = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		shard.Parent = fx()
		shard.AssemblyLinearVelocity = rng:NextUnitVector() * rng:NextNumber(28, 62) + Vector3.new(0, 22, 0)
		shard.AssemblyAngularVelocity = rng:NextUnitVector() * 14
		TweenService:Create(shard, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 1,
		}):Play()
		Debris:AddItem(shard, 1.15)
	end
	local smokeAt = Instance.new("Attachment")
	smokeAt.WorldPosition = pos
	smokeAt.Parent = workspace.Terrain
	local smoke = emitter(smokeAt, SMOKE)
	smoke.LightEmission = 0
	smoke.Color = seq(Color3.fromRGB(70, 70, 74), Color3.fromRGB(28, 28, 30))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 10) })
	smoke.Transparency = fade(0.45, 1)
	smoke.Lifetime = NumberRange.new(0.9, 1.6)
	smoke.Speed = NumberRange.new(4, 12)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke:Emit(9)
	Debris:AddItem(smokeAt, 2)
	if Audio then
		Audio.playAt("CareerSafeBlown", pos, { Volume = 0.4, PlaybackSpeed = 1.25, RollOffMaxDistance = 320 })
		Audio.playAt("CareerBlast", pos, { Volume = 0.4, PlaybackSpeed = 1.9, RollOffMaxDistance = 380 })
	end
end

-- Taken back (TS.Recall; the server's "recall"): where each of that kind hung, a disc of its colour
-- closes on the spot and a thin line of light goes up from it, with a few sparks. One quiet sound
-- for the lot, at the nearest of them: ten at once would be a noise.
local function recalled(kind: string, places: { any })
	local spec = KINDS[kind]
	local cam = workspace.CurrentCamera
	if not spec or not cam then
		return
	end
	local eye = cam.CFrame.Position
	local flat = CFrame.Angles(0, 0, math.rad(90)) -- (a cylinder's round faces, turned to face up and down)
	local near: Vector3?, nearD = nil, math.huge
	for i, pos in places do
		if i > T.Cap then
			break -- (a fighter never has more out)
		end
		local away = if typeof(pos) == "Vector3" then (pos - eye).Magnitude else math.huge
		if away > T.Far then
			continue
		end
		if away < nearD then
			near, nearD = pos, away
		end
		local disc = Instance.new("Part")
		disc.Name = "Recall"
		disc.Shape = Enum.PartType.Cylinder
		disc.Material = Enum.Material.Neon
		disc.Color = spec.Color
		-- (Wide and faint, then small and bright: its light gathered to a point, not a plate in the air.)
		disc.Size = Vector3.new(0.15, 10, 10)
		disc.Transparency = 0.82
		plain(disc)
		disc.CFrame = CFrame.new(pos) * flat
		disc.Parent = fx()
		TweenService:Create(disc, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = Vector3.new(0.15, 0.8, 0.8),
			Transparency = 0.15,
		}):Play()
		Debris:AddItem(disc, 0.32)
		local line = Instance.new("Part")
		line.Name = "RecallLine"
		line.Shape = Enum.PartType.Cylinder
		line.Material = Enum.Material.Neon
		line.Color = spec.Color
		line.Size = Vector3.new(3.6, 0.6, 0.6)
		line.Transparency = 0.2
		plain(line)
		line.CFrame = CFrame.new(pos) * flat
		line.Parent = fx()
		TweenService:Create(line, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(11, 0.1, 0.1),
			CFrame = CFrame.new(pos + Vector3.new(0, 5, 0)) * flat,
			Transparency = 1,
		}):Play()
		Debris:AddItem(line, 0.4)
		puff(kind, pos, 8)
	end
	if near and Audio and nearD < 160 then
		Audio.playAt("Swing", near, { Volume = 0.25, PlaybackSpeed = 1.5, RollOffMaxDistance = 120 })
	end
end

-- A plasma burst: the server's own bolts, from its aim and its seed.
local function burst(model: any, aim: any, seed: any)
	local v = if typeof(model) == "Instance" then views[model] else nil
	if not v or typeof(aim) ~= "Vector3" or typeof(seed) ~= "number" then
		return
	end
	v.aim = aim
	v.burstAt = os.clock()
	if v.away > T.Far then
		return
	end
	for _, dir in TS.fan(v.spec, aim, seed) do
		launch(v, dir, v.pos + dir * v.spec.Muzzle)
	end
	if v.flash then
		v.flash:Emit(10)
	end
	v.flareAt = os.clock() + 0.16
	if Audio and v.away < 240 then
		Audio.playAt("TeslaCrack", v.pos, { Volume = 0.3, PlaybackSpeed = 0.6, RollOffMaxDistance = 220 })
		Audio.playAt("Swing", v.pos, { Volume = 0.3, PlaybackSpeed = 0.7, RollOffMaxDistance = 200 })
	end
end

-- The step ----------------------------------------------------------------------------------------

-- What `v` is on: where it is (the point a turret aims at) and how fast it's going.
local function quarry(v: View, now: number): (Vector3?, Vector3?)
	local on = v.value.Value
	if on ~= v.on then
		v.on = on
		v.onPos = nil
		v.drift = Vector3.zero
		v.heat = 0
		v.acc = 0
		if on then
			v.lockAt = now + (v.spec.Lock or T.Lock)
			local aim = v.model:GetAttribute("Aim") -- (the way the server's faced as it took them)
			if typeof(aim) == "Vector3" and aim.Magnitude > 0.5 then
				v.aim = aim.Unit
			end
		end
	end
	if not on then
		return nil, nil
	end
	local part: Instance? = if on:IsA("Model") then on.PrimaryPart else on
	if not part or not part:IsA("BasePart") then
		return nil, nil
	end
	local p = part.Position
	local was = v.onPos
	if was then
		local gap = now - v.onAt
		if gap > 1e-4 then
			local d = (p - was) / gap
			v.drift = if d.Magnitude > T.Warp then Vector3.zero else v.drift:Lerp(d, 1 - math.exp(-gap / 0.12))
		end
	end
	v.onPos, v.onAt = p, now
	local own = part.AssemblyLinearVelocity
	return (if views[on] then p else p + AIM_UP), (if own.Magnitude > 1 then own else v.drift)
end

-- The loops: one on each of the nearest few that are firing, none on the rest.
local function sounds()
	local loud: { View } = {}
	for _, v in views do
		if v.firing and v.kind ~= "Plasma" and v.away < 260 then
			table.insert(loud, v)
		end
	end
	table.sort(loud, function(a, b)
		return a.away < b.away
	end)
	for _, v in views do
		local i = table.find(loud, v)
		local s = v.sound
		if i and i <= T.Loud then
			if not s and Audio then
				if v.kind == "Laser" then
					s = Audio.loopAt(
						"TeslaHum",
						v.core,
						{ Volume = 0.22, PlaybackSpeed = 2.6, RollOffMaxDistance = 190 }
					)
				elseif v.kind == "Gun" then
					-- (The rifle's crack, its first moment over and over at the turret's own rate.)
					s = Audio.loopAt("RifleShot", v.core, {
						Volume = 0.2,
						PlaybackSpeed = 1.2,
						RollOffMaxDistance = 240,
						PlaybackRegionsEnabled = true,
						LoopRegion = NumberRange.new(0, 1.2 / v.spec.Rate),
					})
				else
					s = Audio.loopAt(
						"FlameLoop",
						v.core,
						{ Volume = 0.34, PlaybackSpeed = 0.62, RollOffMaxDistance = 170 }
					)
				end
				v.sound = s
			end
			if s then
				if v.kind == "Laser" then
					s.PlaybackSpeed = 2.6 + 1.1 * (v.heat / v.spec.Heat)
				end
				if not s.IsPlaying then
					s:Play()
				end
			end
		elseif s and s.IsPlaying then
			s:Stop()
		end
	end
end

function step(dt: number)
	local t0 = os.clock()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local eye = cam.CFrame.Position
	local now = t0
	frame += 1
	if now >= skipAt then
		refreshSkip(now)
	end
	for model, v in views do
		if not model.Parent then
			drop(model)
			continue
		end
		local spec = v.spec
		v.away = (v.pos - eye).Magnitude
		local far = v.away > T.Far
		local to, vel = quarry(v, now)
		local firing = false
		local off = 0
		if to and vel then
			v.aim, off = TS.turn(v.aim, TS.lead(spec, v.pos, to, vel), math.rad(spec.Turn) * dt)
			v.sway = math.max(0, v.sway - dt * 6)
		else
			v.sway = math.min(1, v.sway + dt * 0.8)
			v.heat = 0
		end
		local locked = to ~= nil and now >= v.lockAt
		local open = locked and off <= math.rad(spec.Open)
		local kind = v.kind
		if kind == "Laser" then
			local beams, tip = v.beams, v.tip
			local lit = false
			if to and locked and not far and (to - v.pos).Magnitude <= spec.Range then
				lit = true
				local burning = TS.offLine(to, v.pos, v.aim, spec.Range) <= spec.Width
				local stop: Vector3
				if burning then
					v.heat = math.min(spec.Heat, v.heat + dt)
					stop = to
				else
					v.heat = math.max(0, v.heat - dt * 2)
					if now >= v.rayAt then
						v.rayAt = now + 0.1
						v.reach = reachOf(v.pos, v.aim, spec.Range)
					end
					stop = v.pos + v.aim * v.reach
				end
				local hot = v.heat / spec.Heat
				local beat = 1 + 0.16 * math.sin(now * 46 + v.phase)
				if beams and tip then
					tip.WorldPosition = stop
					local glow, line = beams[1], beams[2]
					glow.Width0, glow.Width1 = (1.3 + 2 * hot) * beat, (1.1 + 2.4 * hot) * beat
					line.Width0, line.Width1 = (0.34 + 0.4 * hot) * beat, (0.3 + 0.5 * hot) * beat
				end
				if v.tipSparks then
					v.tipSparks.Enabled = burning
				end
				firing = true
			end
			if beams and beams[1].Enabled ~= lit then
				beams[1].Enabled = lit
				beams[2].Enabled = lit
				if v.tipLight then
					v.tipLight.Enabled = lit
				end
				if not lit and v.tipSparks then
					v.tipSparks.Enabled = false
				end
			end
		elseif kind == "Gun" then
			if open then
				firing = true
				v.acc += spec.Rate * dt
				while v.acc >= 1 do
					v.acc -= 1
					if not far then
						v.side = -v.side
						local dir = TS.spread(rng, v.aim, spec.Spread)
						local right = v.head.CFrame.RightVector * (0.48 * v.side)
						launch(v, dir, v.pos + v.aim * spec.Muzzle + right)
						if v.flash then
							v.flash:Emit(2)
						end
					end
				end
			else
				v.acc = math.min(v.acc, 1)
			end
		elseif kind == "Plasma" then
			firing = open
		elseif kind == "Fire" then
			firing = open
			local jet = v.jet
			if jet and jet.Enabled ~= (open and not far) then
				jet.Enabled = open and not far
				if v.hot then
					v.hot.Enabled = jet.Enabled
				end
				if v.glare then
					v.glare.Enabled = jet.Enabled
				end
			end
		end
		v.firing = firing
		-- (Its head: every frame near, a few times a second far off.)
		if not far or (frame + v.phase // 1) % 6 == 0 then
			local look = v.aim
			if v.sway > 0.01 then
				look = CFrame.Angles(0, math.sin(now * 0.8 + v.phase) * SWAY * v.sway, 0):VectorToWorldSpace(look)
			end
			v.head.CFrame = facing(v.pos, look)
			-- (Its light: up as it fires, right up for a moment as it's hit or lets a burst go.)
			local bright = LIGHT * (if firing then 1.9 else 1)
			if kind == "Plasma" and to then
				bright *= 0.7 + 1.3 * math.clamp((now - v.burstAt) / spec.Burst, 0, 1) -- (it gathers)
			elseif kind == "Fire" and firing then
				bright *= 1 + 0.35 * math.sin(now * 31 + v.phase)
			end
			if now < v.flareAt then
				bright = LIGHT * 4
			end
			v.light.Brightness = bright
			v.light.Enabled = not far
		end
	end
	fly(dt)
	if now >= soundAt then
		soundAt = now + 0.2
		sounds()
	end
	spent += os.clock() - t0
	steps += 1
	if now >= saidAt then
		saidAt = now + 1
		workspace:SetAttribute(
			"BrawlTurretsClient",
			string.format("turrets=%d shots=%d ms=%.4f", count, #shots, spent / math.max(steps, 1) * 1000)
		)
		spent, steps = 0, 0
	end
	if count == 0 and #shots == 0 then
		if conn then
			conn:Disconnect()
			conn = nil
		end
		workspace:SetAttribute("BrawlTurretsClient", nil)
		-- (Nothing of them is kept past the last one: the spare tracers and sparks go too, once
		-- the last burst has had its moment.)
		task.delay(3, function()
			if conn or count > 0 then
				return
			end
			if fxFolder then
				fxFolder:Destroy()
				fxFolder = nil
			end
			for _, slot in puffs do
				slot.at:Destroy()
			end
			table.clear(puffs)
			table.clear(spare.Gun)
			table.clear(spare.Plasma)
			madeShots.Gun, madeShots.Plasma = 0, 0
		end)
	end
end

-- The recall's key --------------------------------------------------------------------------------

-- The square in your hands, if it's a turret's and you're a fighter with your hands free: its
-- kind and the item. Nil with anything else: the key isn't the recall's then.
local function inHand(): (string?, string?)
	if me:GetAttribute(T.Attr) ~= true or me:GetAttribute("CarryingHeavy") == true then
		return nil, nil
	end
	local item: any = nil
	if Hotbar and typeof(Hotbar.equipped) == "function" then
		item = Hotbar.equipped() -- (what you just picked, before the server has said so too)
	else
		item = me:GetAttribute("Equipped")
	end
	local kind = if typeof(item) == "string" then TS.KindOf[item] else nil
	return kind, if kind then item else nil
end

-- Able to ask, as a brawl square's own press is (client Career/BrawlGarage's canPress): up and in
-- play, not in a scene, at the computer or under a card that takes the keys.
local function canAsk(): boolean
	if
		me:GetAttribute("Status") ~= "Alive"
		or me:GetAttribute("Hidden")
		or me:GetAttribute("Ragdoll")
		or me:GetAttribute("AtComputer")
	then
		return false
	end
	local c = me.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return false
	end
	local C = Controls
	return not (C and ((C.inScene and C.inScene()) or (C.isMenuOpen and C.isMenuOpen())))
end

-- (Studio: what became of the key's last press, for a test to read. workspace BrawlTurretsRecallKey.)
local function keySaid(what: string)
	if STUDIO then
		keyPresses += 1
		workspace:SetAttribute("BrawlTurretsRecallKey", string.format("%d %s", keyPresses, what))
	end
end

-- T.RecallKey / T.RecallPad. With a turret's square in hand it's the recall's alone (asked of the
-- server, no more often than T.RecallGap); with anything else it's passed on as if this weren't
-- here (R is a gun's reload, UI/Hotbar's, and whatever else's).
local function recallKey(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	local kind, item = inHand()
	if not kind then
		if state == Enum.UserInputState.Begin then
			keySaid("passed on")
		end
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin then
		local now = os.clock()
		if not canAsk() then
			keySaid("not able")
		elseif now - askedAt < T.RecallGap then
			keySaid("too soon")
		else
			askedAt = now
			Net.Request:FireServer("Drive", { career = "Turrets", act = "recall", item = item })
			keySaid("asked " .. kind)
		end
	end
	return Enum.ContextActionResult.Sink
end

-- Bound for exactly as long as you're a fighter: outside a brawl the key isn't here at all.
local function bindRecall()
	local on = me:GetAttribute(T.Attr) == true
	if on == recallBound then
		return
	end
	recallBound = on
	if on then
		-- (At the hotbar's own level, as its reload: what's above it keeps the key. The brawl
		-- helicopter's rocket, a carried thing's throw, a scooter's trick.)
		ContextActionService:BindAction(RECALL, recallKey, false, T.RecallKey, T.RecallPad)
	else
		ContextActionService:UnbindAction(RECALL)
	end
end

function Turrets.init(ctx: any)
	if inited or not TS.On then
		return
	end
	inited = true
	Audio = ctx and ctx.Audio
	Hotbar = ctx and ctx.Hotbar
	Controls = ctx and ctx.Controls
	if TS.Recall then
		me:GetAttributeChangedSignal(T.Attr):Connect(bindRecall)
		bindRecall()
	end
	CollectionService:GetInstanceAddedSignal(T.Tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(T.Tag):Connect(drop)
	for _, m in CollectionService:GetTagged(T.Tag) do
		add(m)
	end
	Net.Event.OnClientEvent:Connect(function(kind: any, what: any, a: any, b: any, c: any)
		if kind ~= T.Event then
			return
		end
		if what == "burst" then
			burst(a, b, c)
		elseif what == "pop" and typeof(a) == "Vector3" and typeof(b) == "string" then
			pop(a, b, tostring(c))
		elseif what == "recall" and typeof(a) == "string" and typeof(b) == "table" then
			recalled(a, b)
		end
	end)
end

return Turrets
