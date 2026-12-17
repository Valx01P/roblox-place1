-- ModuleScript → Client.Nights.Career.Arms
-- The heavy weapons on screen (server Career/Arms; docs/CAREER.md, phase 2e "Arms").
--   • The fire staff's bolt: a small ball of fire with a short trail and its own light, flying
--     straight at the server's speed. Yours from the click (client/Gun's Gun.onBolt: from the
--     staff's coal to whatever's under the crosshair, through the glass); everyone else's from
--     "CareerBolt" (shooter, from, to, speed), the server's echo of yours skipped. Where it gets
--     to: a burst of flame and sparks, a hiss and a low whoomph. (The fire left there is
--     server/Flame's, drawn by client/Flame.)
--   • "CareerMolotov" (at): a bottle breaking there: the glass, the whoomph, a short roar of
--     flame, a fireball's flash and the fuel splashing out alight. (Its fires: server/Flame's.)
-- Inert until something's thrown or fired: these come in Career rounds only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the clone ring: a clone's bolt is drawn from the clone)
local Gun = require(script.Parent.Parent.Parent.Gun)
local Trails = require(script.Parent.Parent.Parent.Trails) -- (GUN_TRAILS: the ribbon a bolt leaves in the air)

local Arms = {}

local player = Players.LocalPlayer
local ctx: any = nil
local inited = false

local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds"
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local SPARK_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local CORE = Color3.fromRGB(255, 222, 160)
local FLAME = Color3.fromRGB(255, 140, 50)
local EMBER = Color3.fromRGB(190, 60, 20)
local GLASS = Color3.fromRGB(150, 170, 130)
local WINDOW_TAG = "CareerWindow"
local ECHO_WINDOW = 1.5 -- seconds: the server's echo of your own bolt comes back within this
-- (24 since the staff's bolts fly 3000 studs, 2026-12-13: held down, more of them are up at once.)
local MAX_BOLTS = 24 -- in the air at once (a cap on the effect, not on the game)

local ownBolts: { number } = {} -- (when you fired each one not yet echoed)
local live = 0

local function audio(): any
	return ctx and ctx.Audio
end

local function sound(name: string, at: Vector3, props: { [string]: any }): Sound?
	local A = audio()
	if not A or typeof(A.playAt) ~= "function" then
		return nil
	end
	local ok, s = pcall(A.playAt, name, at, props)
	return if ok then s else nil
end

-- A sound cut short: faded out over `fade` after `hold` seconds.
local function soundFor(name: string, at: Vector3, props: { [string]: any }, hold: number, fade: number)
	local s = sound(name, at, props)
	if not s then
		return
	end
	task.delay(hold, function()
		if s.Parent then
			TweenService:Create(s, TweenInfo.new(fade), { Volume = 0 }):Play()
		end
		task.delay(fade + 0.05, function()
			local holder = s.Parent
			s:Destroy()
			if holder and holder:IsA("Attachment") and holder.Parent == workspace.Terrain then
				holder:Destroy()
			end
		end)
	end)
end

-- A client-only holder, anchored and in nobody's way.
local function fxPart(cf: CFrame, size: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = workspace
	return p
end

local function ramp(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LightInfluence = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function light(parent: Instance, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = FLAME
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	return l
end

-- A flare of fire and sparks at `at` (the bolt's end; `size` 1 for a bolt, more for a bottle).
local function burst(at: Vector3, size: number)
	local p = fxPart(CFrame.new(at), Vector3.new(0.5, 0.5, 0.5) * size)
	local l = light(p, 14 * size, 3)
	TweenService:Create(l, TweenInfo.new(0.7), { Brightness = 0 }):Play()
	local fire = emitter(p, {
		Texture = FIRE_TEX,
		Color = ColorSequence.new(CORE, EMBER),
		LightEmission = 1,
		Size = ramp(1.4 * size, 0.3 * size),
		Transparency = ramp(0.1, 1),
		Lifetime = NumberRange.new(0.25, 0.55),
		Speed = NumberRange.new(4 * size, 10 * size),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 8, 0),
		Drag = 3,
	})
	fire:Emit(math.floor(16 * size))
	local sparks = emitter(p, {
		Texture = SPARK_TEX,
		Color = ColorSequence.new(CORE),
		LightEmission = 1,
		Size = ramp(0.25, 0),
		Lifetime = NumberRange.new(0.3, 0.8),
		Speed = NumberRange.new(8, 18),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -workspace.Gravity * 0.2, 0),
	})
	sparks:Emit(math.floor(10 * size))
	local smoke = emitter(p, {
		Texture = SMOKE_TEX,
		Color = ColorSequence.new(Color3.fromRGB(70, 66, 62)),
		LightInfluence = 0.8,
		Size = ramp(1 * size, 3.5 * size),
		Transparency = ramp(0.45, 1),
		Lifetime = NumberRange.new(0.8, 1.6),
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(60, 60),
		Acceleration = Vector3.new(0, 3, 0),
		Drag = 1.5,
	})
	smoke:Emit(math.floor(4 * size))
	task.delay(2, function()
		p:Destroy()
	end)
end

-- The fire staff's bolt -----------------------------------------------------------------------------

local function boltPart(at: Vector3): (Part, PointLight)
	local p = fxPart(CFrame.new(at), Vector3.new(0.55, 0.55, 0.55))
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 170, 80)
	p.Transparency = 0.1
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.2, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.2, 0)
	a1.Parent = p
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Color = ColorSequence.new(CORE, EMBER)
	t.Transparency = ramp(0.2, 1)
	t.LightEmission = 1
	t.LightInfluence = 0
	t.Lifetime = 0.22
	t.FaceCamera = true
	t.Parent = p
	emitter(p, {
		Texture = FIRE_TEX,
		Color = ColorSequence.new(CORE, EMBER),
		LightEmission = 1,
		Size = ramp(0.9, 0.1),
		Transparency = ramp(0.15, 1),
		Lifetime = NumberRange.new(0.15, 0.3),
		Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 70,
	})
	local l = light(p, 16, 2.4)
	return p, l
end

-- A bolt from `from` to `to` at `speed` studs/s: flown, then its burst where it ends.
local function flyBolt(from: Vector3, to: Vector3, speed: number)
	local d = to - from
	local dist = d.Magnitude
	local time = dist / math.max(speed, 1)
	if live >= MAX_BOLTS then
		task.delay(time, burst, to, 1) -- (not drawn in the air: its burst when it would have got there)
		return
	end
	local p, l = boltPart(from)
	live += 1
	Trails.follow(p, Trails.Colors.FireStaff, 3)
	sound("Swing", from, { Volume = 0.45, PlaybackSpeed = 0.7, RollOffMaxDistance = 80 })
	local t0 = os.clock()
	local conn: RBXScriptConnection
	local function done()
		conn:Disconnect()
		live -= 1
		burst(to, 1)
		soundFor("FlameLoop", to, { Volume = 0.55, PlaybackSpeed = 0.9, RollOffMaxDistance = 90 }, 0.25, 0.4)
		sound("Swing", to, { Volume = 0.55, PlaybackSpeed = 0.45, RollOffMaxDistance = 90 })
		-- (the ball goes at once; its trail and embers die away)
		p.Transparency = 1
		l.Enabled = false
		for _, e in p:GetChildren() do
			if e:IsA("ParticleEmitter") then
				e.Enabled = false
			end
		end
		-- (client/Trails' GUN_TRAILS: its ribbon hangs longer than its embers did.)
		task.delay(if Trails.On then 1 else 0.5, function()
			p:Destroy()
		end)
	end
	conn = RunService.RenderStepped:Connect(function()
		local k = if time > 0 then (os.clock() - t0) / time else 1
		if k >= 1 or not p.Parent then
			if p.Parent then
				p.CFrame = CFrame.new(to)
			end
			done()
			return
		end
		p.CFrame = CFrame.new(from + d * k)
	end)
end
Arms.flyBolt = flyBolt -- (for whoever draws one; the oxygen's fireballs are client/Flame's own now)

local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.IgnoreWater = true

-- Gun.onBolt: your click. Where it'll stop as the server casts it (through players and the glass),
-- drawn from the staff's coal.
local function onOwnBolt(gun: any, muzzle: Vector3, origin: Vector3, look: Vector3)
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, pane in CollectionService:GetTagged(WINDOW_TAG) do
		table.insert(skip, pane)
	end
	local cam = workspace.CurrentCamera
	if cam then
		table.insert(skip, cam)
	end
	aimParams.FilterDescendantsInstances = skip
	local range = Shared.fireReach(origin, look, gun.Range or 120) -- (as server Career/Arms flies it)
	local hit = workspace:Raycast(origin, look * range, aimParams)
	local to = if hit then hit.Position else origin + look * range
	table.insert(ownBolts, os.clock())
	flyBolt(muzzle, to, gun.BoltSpeed or 150)
end

-- "CareerBolt": anyone's bolt, from the server (your own already drawn: skipped).
local function onBolt(shooter: any, from: any, to: any, speed: any)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" or typeof(speed) ~= "number" then
		return
	end
	if shooter == player and not Clones.firing(shooter) then -- (your clone's bolt is drawn as anyone's)
		local t = os.clock()
		while #ownBolts > 0 and t - ownBolts[1] > ECHO_WINDOW do
			table.remove(ownBolts, 1) -- (too old: that one's echo never came)
		end
		if #ownBolts > 0 then
			table.remove(ownBolts, 1)
			return
		end
	end
	local start = from
	if typeof(shooter) == "Instance" and shooter:IsA("Player") then
		local muzzle = Gun.muzzleOf(shooter, "FireStaff")
		if muzzle and (muzzle - from).Magnitude < 6 then
			start = muzzle
		end
	end
	flyBolt(start, to, speed)
end

-- The molotov -----------------------------------------------------------------------------------------

local function onMolotov(at: any)
	if typeof(at) ~= "Vector3" then
		return
	end
	sound("CareerGlass" .. math.random(1, 3), at, {
		Volume = 0.85,
		PlaybackSpeed = 1.12 + math.random() * 0.16,
		RollOffMinDistance = 12,
		RollOffMaxDistance = 140,
	})
	sound("Swing", at, { Volume = 1, PlaybackSpeed = 0.38, RollOffMinDistance = 12, RollOffMaxDistance = 160 })
	soundFor("FlameLoop", at, { Volume = 0.7, PlaybackSpeed = 0.62, RollOffMaxDistance = 120 }, 0.9, 0.8)
	-- The fireball: a quick swell of flame and light, the fuel thrown out burning, glass flying.
	local ball = fxPart(CFrame.new(at + Vector3.new(0, 1, 0)), Vector3.new(1, 1, 1))
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = FLAME
	ball.Transparency = 0.25
	TweenService:Create(ball, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(7, 5, 7),
		Transparency = 1,
	}):Play()
	local l = light(ball, 34, 5)
	TweenService:Create(l, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Brightness = 0 })
		:Play()
	local base = fxPart(CFrame.new(at + Vector3.new(0, 0.3, 0)), Vector3.new(6, 0.4, 6))
	local fuel = emitter(base, {
		Texture = FIRE_TEX,
		Color = ColorSequence.new(CORE, EMBER),
		LightEmission = 1,
		Size = ramp(3, 0.6),
		Transparency = ramp(0.05, 1),
		Lifetime = NumberRange.new(0.4, 0.9),
		Speed = NumberRange.new(6, 14),
		SpreadAngle = Vector2.new(70, 70),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, 4, 0),
		Drag = 2,
	})
	fuel:Emit(46)
	local shards = emitter(base, {
		Texture = SPARK_TEX,
		Color = ColorSequence.new(GLASS),
		LightEmission = 0.4,
		LightInfluence = 0.6,
		Size = ramp(0.22, 0.12),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(10, 20),
		SpreadAngle = Vector2.new(80, 80),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -workspace.Gravity * 0.4, 0),
	})
	shards:Emit(16)
	burst(at + Vector3.new(0, 0.5, 0), 2.2)
	task.delay(2.5, function()
		ball:Destroy()
		base:Destroy()
	end)
end

function Arms.init(c: any)
	if inited then
		return
	end
	inited = true
	ctx = c
	Gun.onBolt = onOwnBolt
	Net.Event.OnClientEvent:Connect(function(kind: any, a: any, b: any, c2: any, d: any)
		if kind == "CareerBolt" then
			onBolt(a, b, c2, d)
		elseif kind == "CareerMolotov" then
			onMolotov(a)
		end
	end)
end

return Arms
