-- The fire on screen (server/Flame resolves it all): the flamethrower's stream, the napalm
-- launcher's globs, the oxygen's fireballs and their explosions, and every fire's flicker.
--   The FLAMETHROWER's stream (Config.Guns.Flamethrower): a jet of fire from the nozzle to where it
--   ends, its smoke, a glow that goes with it and the gas roaring, while it's held. Yours from the
--   click (Flame.fired, from client/Gun: it follows your crosshair every frame); everyone else's
--   from server/Flame's "FlameFx" (shooter, from, to), each tick of it. Each particle lives as long
--   as it takes to reach the stream's end: no flames through the wall you're hosing.
--   2026-12-14: a police officer's too (Career/CopTiers' flamethrowers; server/Flame's
--   policeStream sends "FlameFx" with his body for the shooter): the same jet, from the nozzle of
--   the gun on him (his "Gun" model's Muzzle; else the `from` the server sent), no item to hold.
--   His launcher's globs come the same way ("NapalmFx" with his body, or nobody, for the shooter).
--   The NAPALM LAUNCHER's glob (Config.Guns.NapalmLauncher): a ball of burning napalm wrapped in
--   flame, a short trail of fire and smoke behind it, its own glow, and a hiss as it goes (the gas
--   loop, higher than the stream's; a few at a time). It follows the server's arc (from, vel, the
--   gun's GlobGravity), drawn from the shooter's nozzle onto that arc over its first CONVERGE
--   seconds. Yours from the click (Flame.lob, from client/Gun: a hollow thump and a whoosh);
--   everyone else's from server/Flame's "NapalmFx" (shooter, id, from, vel), the server's echo of
--   yours matched to it by direction, not drawn twice.
--   Where it comes down (what it meets in the world here, or server/Flame's "NapalmHit": id, at,
--   normal, what, whichever is first): a swell of flame, burning gobs flung out, sparks, smoke, a
--   flash of light, a low whoomph and a short roar; into water, a hiss and steam. The server's
--   spot more than AGAIN studs from ours gets a quieter burst of its own (the fire is there:
--   server/Flame's patch).
--   The oxygen's FIREBALL (server Career/Oxygen): a big ball of fire with a long tail, straight
--   from the hand to where the server has it land. Yours from the click (Flame.fireball, from
--   client Career/Oxygen); everyone else's from "FireballFx" (shooter, from, to, speed). At most
--   MAX_FIREBALLS drawn at once.
--   Its EXPLOSION ("FireBlast": centre, the fire's radius, normal, on something), on top of the
--   blast every grenade has (client Career/Throw's "CareerBlast"): a white-hot core and a fireball
--   swelling the fire's width across, a ring of fire racing out over the ground, flames flung out
--   and a column of them rolling up into black smoke, burning debris raining back, a flash that
--   lights the street, a second, deeper boom and a roar. Spammed, at most one a FULL_GAP gets all
--   of it; the rest a lighter one (the ball, the ring, the flash), so a storm of them still runs.
--   Every light tagged "FlameLight" (the fire patches, burning creatures, the pilot flame)
--   flickers here, around its "Base" brightness.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the clone ring: a clone's fire is drawn from the clone)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Trails = require(script.Parent.Trails) -- (GUN_TRAILS: the ribbon a glob leaves in the air)

local Flame = {}

local player = Players.LocalPlayer
local deps: any
local STREAM = Config.Guns.Flamethrower -- (the stream's gun)
local NAPALM = Config.Guns.NapalmLauncher -- (the globs')
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SPEED = 50 -- studs/s down the stream (a particle lives as long as it takes to reach the end)
local STREAM_LIFE = STREAM.Range / SPEED + 0.05 -- s: the longest any of it lives (the full reach)
local HOLD = 0.22 -- a stream keeps going this long after its last tick
local FLICKER_RANGE = 240
-- The napalm's.
local HOT = Color3.fromRGB(255, 226, 160)
local FLAME = Color3.fromRGB(255, 140, 50)
local EMBER = Color3.fromRGB(170, 46, 16)
local FIRE_LIGHT = Color3.fromRGB(255, 150, 70)
local CONVERGE = 0.22 -- s: a glob drawn from the nozzle onto the server's arc
local ECHO_WINDOW = 1.5 -- s: the server's echo of your own glob comes back within this
local MAX_GLOBS = 28 -- drawn in the air at once (a cap on the effect, not on the game)
local MAX_HISS = 4 -- of them heard hissing
local AGAIN = 6 -- studs: the server's burst this far from where ours was is drawn too
local KEEP = 4 -- s an ended glob is remembered (for the server's word on where it ended)
local INHERIT_MAX = 140 -- studs/s of a flier's own speed a glob carries (server/Flame's)

-- The stream (the flamethrower's: its reach is the gun's Range) ------------------------------------

type Stream = {
	holder: BasePart,
	core: ParticleEmitter,
	fire: ParticleEmitter,
	smoke: ParticleEmitter,
	glowPart: BasePart,
	light: PointLight,
	sound: Sound?,
	untilT: number,
	to: Vector3?, -- (someone else's: where their stream ended, last tick)
	from: Vector3?, -- (an officer's: where the server had his nozzle, last tick)
	on: boolean,
}
local streams: { [Instance]: Stream } = {} -- (a player's, or an officer's body: the police's)

local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.IgnoreWater = true

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function holder(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = workspace -- (not under Terrain: lights there never light terrain)
	return p
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.EmissionDirection = Enum.NormalId.Front
	e.Enabled = false
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function makeStream(): Stream
	local h = holder("GigglesFlameStream")
	local core = emitter(h, {
		Name = "Core",
		Texture = FIRE,
		Color = ColorSequence.new(Color3.fromRGB(170, 200, 255), Color3.fromRGB(255, 220, 150)),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(0.25, 0.7),
		Transparency = seq(0.2, 1),
		Lifetime = NumberRange.new(0.06, 0.1),
		Speed = NumberRange.new(14, 18),
		SpreadAngle = Vector2.new(3, 3),
		Rate = 60,
	})
	local fire = emitter(h, {
		Name = "Fire",
		Texture = FIRE,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 190)),
			ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 160, 50)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 36, 14)),
		}),
		LightEmission = 1,
		LightInfluence = 0,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.5, 2.2),
			NumberSequenceKeypoint.new(1, 3.6),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(0.15, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.45, 0.55),
		Speed = NumberRange.new(SPEED * 0.92, SPEED),
		SpreadAngle = Vector2.new(6, 6),
		Acceleration = Vector3.new(0, 7, 0),
		RotSpeed = NumberRange.new(-120, 120),
		Rotation = NumberRange.new(0, 360),
		Rate = 130,
	})
	local smoke = emitter(h, {
		Name = "Smoke",
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(46, 42, 40)),
		LightInfluence = 1,
		Size = seq(1, 5),
		Transparency = seq(0.6, 1),
		Lifetime = NumberRange.new(0.9, 1.5),
		Speed = NumberRange.new(SPEED * 0.45, SPEED * 0.6),
		SpreadAngle = Vector2.new(9, 9),
		Acceleration = Vector3.new(0, 3, 0),
		Drag = 1.5,
		Rate = 16,
	})
	local glowPart = holder("GigglesFlameGlow")
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 150, 70)
	light.Range = 30
	light.Brightness = 3
	light.Shadows = false
	light.Enabled = false
	light.Parent = glowPart
	return {
		holder = h,
		core = core,
		fire = fire,
		smoke = smoke,
		glowPart = glowPart,
		light = light,
		sound = nil,
		untilT = 0,
		to = nil,
		from = nil,
		on = false,
	}
end

local function streamOf(p: Instance): Stream
	local s = streams[p]
	if not s or not s.holder.Parent or not s.glowPart.Parent then
		if s then
			s.holder:Destroy()
			s.glowPart:Destroy()
		end
		s = makeStream()
		streams[p] = s
	end
	return s
end

-- The nozzle of gun `id` in `p`'s hands (server/Gun's held model), if it's out.
local function muzzleOf(p: Player, id: string): Vector3?
	local c = Clones.held(p) or p.Character -- (a clone ring's clone is firing: its body's)
	local held = c and c:FindFirstChild("Held" .. id)
	local m = held and held:FindFirstChild("Muzzle", true)
	if m and m:IsA("BasePart") then
		return m.Position
	elseif m and m:IsA("Attachment") then
		return m.WorldPosition
	end
	return nil
end

local function setOn(s: Stream, on: boolean)
	if s.on == on then
		return
	end
	s.on = on
	s.core.Enabled = on
	s.fire.Enabled = on
	s.smoke.Enabled = on
	s.light.Enabled = on
	if on then
		if not s.sound and deps and deps.Audio then
			s.sound = deps.Audio.loopAt(
				STREAM.Sound,
				s.holder,
				{ Volume = STREAM.Volume, PlaybackSpeed = 0.55, RollOffMinDistance = 8, RollOffMaxDistance = 90 }
			)
		end
	elseif s.sound then
		local sound = s.sound
		s.sound = nil
		TweenService:Create(sound, TweenInfo.new(0.18), { Volume = 0 }):Play()
		task.delay(0.2, function()
			sound:Destroy()
		end)
	end
end

-- Where your own stream's headed right now: whatever's under the crosshair, out to its reach.
local function myTarget(from: Vector3): Vector3?
	local cam = workspace.CurrentCamera
	local c = player.Character
	if not cam or not c then
		return nil
	end
	local look = cam.CFrame.LookVector
	local origin = cam.CFrame.Position
	local start = origin + look * math.max(0, (from - origin):Dot(look))
	local skip: { Instance } = { c }
	local flames = workspace:FindFirstChild("Flames")
	if flames then
		table.insert(skip, flames)
	end
	aimParams.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(start, look * STREAM.Range, aimParams)
	return if hit then hit.Position else start + look * STREAM.Range
end

local function step()
	local t = os.clock()
	for p, s in streams do
		if not p.Parent then
			setOn(s, false)
			s.holder:Destroy()
			s.glowPart:Destroy()
			streams[p] = nil
			continue
		end
		-- (An officer's: his body is the shooter, and his gun's on him: no item to have out.)
		local who = if p:IsA("Player") then p else nil
		local c = if who then who.Character else p
		local head = c and c:FindFirstChild("Head") :: BasePart?
		local active = t < s.untilT and head ~= nil and (who == nil or who:GetAttribute("Equipped") == STREAM.Id)
		if not active or not head then
			setOn(s, false)
			continue
		end
		local from: Vector3?
		if who then
			from = muzzleOf(who, STREAM.Id)
		else
			local gun = p:FindFirstChild("Gun") or p:FindFirstChild("Held" .. STREAM.Id) -- (...or a clone ring's clone)
			local m = gun and gun:FindFirstChild("Muzzle", true)
			from = if m and m:IsA("BasePart")
				then m.Position
				elseif m and m:IsA("Attachment") then m.WorldPosition
				else s.from
		end
		from = from or ((head :: BasePart).Position + (head :: BasePart).CFrame.LookVector * 1.5)
		local to = if p == player then myTarget(from) else s.to
		if not to or (to - from).Magnitude < 0.5 then
			to = from + (head :: BasePart).CFrame.LookVector * STREAM.Range
		end
		local d = to - from
		local len = math.clamp(d.Magnitude, 1, STREAM.Range)
		local dir = d.Unit
		s.holder.CFrame = CFrame.lookAt(from, from + dir)
		-- (Each particle lives as long as it takes to reach where the stream ends: no flames
		-- through the wall you're hosing.)
		local life = math.clamp(len / SPEED, 0.08, STREAM_LIFE)
		s.fire.Lifetime = NumberRange.new(life * 0.85, life)
		s.smoke.Lifetime = NumberRange.new(life * 1.6, life * 2.6)
		s.glowPart.CFrame = CFrame.new(from + dir * math.min(len * 0.5, 8))
		s.light.Brightness = 2.6 + math.noise(t * 9, 0.3) * 1.2
		s.light.Range = 28 + math.noise(t * 5, 1.7) * 3
		setOn(s, true)
	end
end

-- The fire's lights, flickering about their Base brightness.
local lights: { [Light]: number } = {}
local function watchLight(l: Instance)
	if l:IsA("Light") then
		lights[l] = math.random() * 100
	end
end

local function flicker()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local eye = cam.CFrame.Position
	local t = os.clock()
	for l, seed in lights do
		local parent = l.Parent
		if not parent then
			lights[l] = nil
			continue
		end
		local base = l:GetAttribute("Base")
		if typeof(base) ~= "number" then
			continue
		end
		local at = if parent:IsA("BasePart")
			then parent.Position
			elseif parent:IsA("Attachment") then parent.WorldPosition
			else nil
		if at and (at - eye).Magnitude < FLICKER_RANGE then
			local n = math.noise(t * 6.5, seed) + 0.5 * math.noise(t * 17, seed + 3)
			l.Brightness = base * math.clamp(0.86 + n * 0.32, 0.55, 1.2)
		end
	end
end

-- Your own click (client/Gun.fire, each tick of the cooldown while it's held).
function Flame.fired(_look: Vector3)
	local s = streamOf(player)
	s.untilT = os.clock() + HOLD
end

-- (shooter, from, to) from server/Flame, every tick of anyone's stream.
local function onFx(shooter: any, from: any, to: any)
	if typeof(shooter) ~= "Instance" or typeof(from) ~= "Vector3" then
		return
	end
	shooter = Clones.held(shooter) or shooter -- (a clone ring's clone: its body is the shooter, as an officer's is)
	local officer = shooter:IsA("Model") -- (the police's: server/Flame's policeStream)
	if not officer and not shooter:IsA("Player") then
		return
	end
	local s = streamOf(shooter)
	if shooter ~= player then
		s.to = if typeof(to) == "Vector3" then to else nil
	end
	if officer then
		s.from = from
	end
	-- (An officer's ticks come five a second, not ten: held a little longer between them.)
	s.untilT = os.clock() + (if officer then HOLD + 0.16 else HOLD)
end

-- Napalm ------------------------------------------------------------------------------------------

type Glob = {
	id: number?, -- (the server's: yours has none till its echo comes back)
	from: Vector3, -- the arc: from, vel and fall (the server's)
	vel: Vector3,
	fall: Vector3,
	offset: Vector3, -- (the nozzle off the arc's start, drawn out over CONVERGE)
	t0: number,
	life: number,
	at: Vector3, -- (where it was drawn last)
	part: BasePart?,
	light: PointLight?,
	hiss: Sound?,
	seed: number,
	ended: boolean,
	endAt: Vector3?,
	endT: number,
}
local globs: { Glob } = {} -- (in the air, and ended a moment ago)
local byId: { [number]: Glob } = {}
local pending: { { glob: Glob, t: number, dir: Vector3 } } = {} -- (yours, not yet echoed)
local drawn = 0
local hissing = 0

-- What a glob meets here (near enough server/Flame's Gun.cast): past every player, the panes and
-- anything you'd walk through; creatures, people, the teacher, the world and water stop it.
local globParams = RaycastParams.new()
globParams.FilterType = Enum.RaycastFilterType.Exclude
globParams.IgnoreWater = false
globParams.RespectCanCollide = false

local function globSkip(): { Instance }
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local flames = workspace:FindFirstChild("Flames")
	if flames then
		table.insert(skip, flames)
	end
	if workspace.CurrentCamera then
		table.insert(skip, workspace.CurrentCamera)
	end
	for _, pane in CollectionService:GetTagged("CareerWindow") do
		table.insert(skip, pane)
	end
	return skip
end

local function meets(a: Vector3, b: Vector3, skip: { Instance }): RaycastResult?
	local list = table.clone(skip)
	for _ = 1, 8 do
		globParams.FilterDescendantsInstances = list
		local r = workspace:Raycast(a, b - a, globParams)
		if not r then
			return nil
		end
		local part = r.Instance
		if part == workspace.Terrain then
			return r
		end
		local model = part:FindFirstAncestorOfClass("Model")
		if (model and model:FindFirstChildOfClass("Humanoid")) or (part.CanCollide and part.Transparency < 0.9) then
			return r
		end
		table.insert(list, part)
	end
	return nil
end

local function arcAt(g: Glob, t: number): Vector3
	local k = math.clamp(t / CONVERGE, 0, 1)
	local left = (1 - k) * (1 - k) -- (most of the way onto it at once, the last of it gently)
	return g.from + g.vel * t + g.fall * (0.5 * t * t) + g.offset * left
end

-- The ball of burning napalm: flames wrapping it, fire and smoke left behind, its own glow.
local function globPart(at: Vector3): (Part, PointLight)
	local p = holder("GigglesNapalm")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.75, 0.75, 0.75)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 165, 80)
	p.Transparency = 0.05
	p.CFrame = CFrame.new(at)
	emitter(p, {
		Name = "Ball",
		Enabled = true,
		LockedToPart = true, -- (round it, not left behind)
		Texture = FIRE,
		Color = ColorSequence.new(HOT, FLAME),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(1.6, 0.5),
		Transparency = seq(0.15, 1),
		Lifetime = NumberRange.new(0.1, 0.2),
		Speed = NumberRange.new(0.5, 2),
		SpreadAngle = Vector2.new(180, 180),
		RotSpeed = NumberRange.new(-200, 200),
		Rotation = NumberRange.new(0, 360),
		Rate = 80,
	})
	emitter(p, {
		Name = "FireTrail",
		Enabled = true,
		Texture = FIRE,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, FLAME),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(220, 90, 30)),
			ColorSequenceKeypoint.new(1, EMBER),
		}),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(1.1, 0.2),
		Transparency = seq(0.25, 1),
		Lifetime = NumberRange.new(0.25, 0.45),
		Speed = NumberRange.new(0, 0.6),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 4, 0),
		Rotation = NumberRange.new(0, 360),
		Rate = 70,
	})
	emitter(p, {
		Name = "SmokeTrail",
		Enabled = true,
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(40, 36, 34)),
		LightInfluence = 1,
		Size = seq(0.7, 3),
		Transparency = seq(0.55, 1),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(0.3, 1),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 2, 0),
		Drag = 1,
		Rotation = NumberRange.new(0, 360),
		Rate = 22,
	})
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.22, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.22, 0)
	a1.Parent = p
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Color = ColorSequence.new(HOT, EMBER)
	tr.Transparency = seq(0.2, 1)
	tr.LightEmission = 1
	tr.LightInfluence = 0
	tr.Lifetime = 0.2
	tr.FaceCamera = true
	tr.Parent = p
	local l = Instance.new("PointLight")
	l.Color = FIRE_LIGHT
	l.Range = 16
	l.Brightness = 2.4
	l.Shadows = false
	l.Parent = p
	return p, l
end

local function sound(name: string, at: Vector3, props: { [string]: any })
	local A = deps and deps.Audio
	if A then
		pcall(A.playAt, name, at, props)
	end
end

-- Out of the nozzle: a hollow thump and a whoosh.
local function launchSound(at: Vector3, mine: boolean)
	local v = if mine then 0.75 else 1
	sound("PropBump", at, {
		Volume = 0.8 * v,
		PlaybackSpeed = 0.42 + math.random() * 0.05,
		RollOffMinDistance = 8,
		RollOffMaxDistance = 140,
	})
	sound("Swing", at, {
		Volume = 0.35 * v,
		PlaybackSpeed = 0.55 + math.random() * 0.08,
		RollOffMinDistance = 6,
		RollOffMaxDistance = 90,
	})
end

-- Where a glob comes down (`what`: server/Flame's, "Water" for a pond; `quiet`: a second burst, where
-- the server had it, off from ours).
local function splash(at: Vector3, normal: Vector3, what: string, quiet: boolean)
	local p = holder("GigglesNapalmBurst")
	p.CFrame = CFrame.lookAt(at, at + normal)
	if what == "Water" then
		local steam = emitter(p, {
			Texture = SMOKE,
			Color = ColorSequence.new(Color3.fromRGB(196, 196, 192)),
			LightInfluence = 1,
			Size = seq(1, 4),
			Transparency = seq(0.45, 1),
			Lifetime = NumberRange.new(0.8, 1.6),
			Speed = NumberRange.new(2, 5),
			SpreadAngle = Vector2.new(35, 35),
			Acceleration = Vector3.new(0, 3, 0),
			Drag = 1.5,
		})
		steam:Emit(8)
		if not quiet then
			sound("FlameLoop", at, { Volume = 0.4, PlaybackSpeed = 1.1, RollOffMaxDistance = 70, FadeAfter = 0.7 })
		end
		task.delay(2.5, function()
			p:Destroy()
		end)
		return
	end
	local l = Instance.new("PointLight")
	l.Color = FIRE_LIGHT
	l.Range = 26
	l.Brightness = 4
	l.Shadows = false
	l.Parent = p
	TweenService:Create(l, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Brightness = 0 })
		:Play()
	-- The swell of flame as it bursts.
	local ball = holder("GigglesNapalmFlash")
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = FLAME
	ball.Transparency = 0.3
	ball.Size = Vector3.new(1.2, 1.2, 1.2)
	ball.CFrame = CFrame.new(at + normal * 0.8)
	TweenService:Create(ball, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(5, 5, 5),
		Transparency = 1,
	}):Play()
	local fire = emitter(p, {
		Texture = FIRE,
		Color = ColorSequence.new(HOT, EMBER),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(2.6, 0.5),
		Transparency = seq(0.05, 1),
		Lifetime = NumberRange.new(0.3, 0.7),
		Speed = NumberRange.new(5, 12),
		SpreadAngle = Vector2.new(75, 75),
		Acceleration = Vector3.new(0, 9, 0),
		Drag = 2.5,
		RotSpeed = NumberRange.new(-120, 120),
		Rotation = NumberRange.new(0, 360),
	})
	fire:Emit(22)
	-- Burning gobs of it thrown out, falling back.
	local gobs = emitter(p, {
		Texture = FIRE,
		Color = ColorSequence.new(FLAME, EMBER),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(0.8, 0.3),
		Transparency = seq(0.1, 0.9),
		Lifetime = NumberRange.new(0.6, 1.1),
		Speed = NumberRange.new(12, 22),
		SpreadAngle = Vector2.new(60, 60),
		Acceleration = Vector3.new(0, -workspace.Gravity * 0.35, 0),
		Drag = 0.6,
	})
	gobs:Emit(14)
	local sparks = emitter(p, {
		Texture = SPARK,
		Color = ColorSequence.new(HOT),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(0.22, 0),
		Lifetime = NumberRange.new(0.4, 0.9),
		Speed = NumberRange.new(10, 20),
		SpreadAngle = Vector2.new(80, 80),
		Acceleration = Vector3.new(0, -workspace.Gravity * 0.25, 0),
	})
	sparks:Emit(12)
	local smoke = emitter(p, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(44, 40, 38)),
		LightInfluence = 1,
		Size = seq(1.5, 5.5),
		Transparency = seq(0.45, 1),
		Lifetime = NumberRange.new(1.2, 2.2),
		Speed = NumberRange.new(1.5, 4),
		SpreadAngle = Vector2.new(50, 50),
		Acceleration = Vector3.new(0, 3, 0),
		Drag = 1.2,
	})
	smoke:Emit(6)
	-- A low whoomph, and a short roar.
	local v = if quiet then 0.45 else 1
	sound("Swing", at, {
		Volume = 0.75 * v,
		PlaybackSpeed = 0.4 + math.random() * 0.05,
		RollOffMinDistance = 10,
		RollOffMaxDistance = 150,
	})
	sound("FlameLoop", at, {
		Volume = 0.5 * v,
		PlaybackSpeed = 0.62 + math.random() * 0.06,
		RollOffMinDistance = 8,
		RollOffMaxDistance = 110,
		FadeAfter = 0.9,
	})
	task.delay(2.6, function()
		p:Destroy()
		ball:Destroy()
	end)
end

-- A glob in the air from `from` at `vel` (the server's arc), drawn from `start` (the nozzle) onto it.
local function newGlob(id: number?, from: Vector3, vel: Vector3, start: Vector3?): Glob
	local near = start ~= nil and (start - from).Magnitude < 6
	local g: Glob = {
		id = id,
		from = from,
		vel = vel,
		fall = Vector3.new(0, -(NAPALM.GlobGravity or 55), 0),
		offset = if near and start then start - from else Vector3.zero,
		t0 = os.clock(),
		life = NAPALM.GlobLife or 10,
		at = if near and start then start else from,
		seed = math.random() * 100,
		ended = false,
		endT = 0,
	}
	if drawn < MAX_GLOBS then
		drawn += 1
		local p, l = globPart(g.at)
		g.part, g.light = p, l
		Trails.follow(p, Trails.Colors.Napalm, 3) -- (its arc, by day and by night: its smoke is dark)
		local A = deps and deps.Audio
		if hissing < MAX_HISS and A then
			local s = A.loopAt(NAPALM.Sound, p, {
				Volume = 0.2,
				PlaybackSpeed = 0.78 + math.random() * 0.1,
				RollOffMinDistance = 6,
				RollOffMaxDistance = 90,
			})
			if s then
				hissing += 1
				g.hiss = s
			end
		end
	end
	table.insert(globs, g)
	if id then
		byId[id] = g
	end
	return g
end

-- It's come down (`what` "Gone": out of the air with no burst).
local function finish(g: Glob, at: Vector3, normal: Vector3, what: string, quiet: boolean)
	g.ended = true
	g.endAt = at
	g.endT = os.clock()
	local p = g.part
	if p then
		drawn -= 1
		g.part = nil
		p.CFrame = CFrame.new(at)
		p.Transparency = 1
		if g.light then
			g.light.Enabled = false
		end
		for _, e in p:GetChildren() do
			if e:IsA("ParticleEmitter") then
				e.Enabled = false -- (the ball goes at once; its trail dies away)
			end
		end
		task.delay(1.6, function()
			p:Destroy()
		end)
	end
	local s = g.hiss
	if s then
		hissing -= 1
		g.hiss = nil
		s:Destroy()
	end
	if what ~= "Gone" then
		splash(at, normal, what, quiet)
	end
end

local function stepGlobs()
	if #globs == 0 then
		return
	end
	local t = os.clock()
	local skip: { Instance }? = nil
	for i = #globs, 1, -1 do
		local g = globs[i]
		if g.ended then
			if t - g.endT > KEEP then
				table.remove(globs, i)
				if g.id and byId[g.id] == g then
					byId[g.id] = nil
				end
			end
			continue
		end
		local age = t - g.t0
		local pos = arcAt(g, age)
		skip = skip or globSkip()
		local r = meets(g.at, pos, skip :: { Instance })
		if r then
			local wet = r.Instance == workspace.Terrain and r.Material == Enum.Material.Water
			finish(g, r.Position, r.Normal, if wet then "Water" else "World", false)
		elseif age > g.life then
			finish(g, pos, Vector3.yAxis, "Gone", false)
		else
			local d = pos - g.at
			g.at = pos
			local p = g.part
			if p then
				p.CFrame = if d.Magnitude > 0.01 then CFrame.lookAt(pos, pos + d) else CFrame.new(pos)
			end
			if g.light then
				g.light.Brightness = 2.2 + math.noise(t * 9, g.seed) * 0.9
			end
		end
	end
end

-- Your click (client/Gun.fire): the glob you see at once, from the nozzle (`muzzle`) onto the arc
-- server/Flame will fly, from where your head meets the camera's line (`origin`, `look`: as Gun.use
-- lines it up). Flying on 100% oxygen, from the camera, with your own speed in it.
function Flame.lob(gun: any, muzzle: Vector3?, origin: Vector3, look: Vector3)
	local c = player.Character
	local head = c and c:FindFirstChild("Head") :: BasePart?
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not head or not root then
		return
	end
	local from = head.Position
	if (origin - from).Magnitude < 24 then
		local onRay = origin + look * math.max(0, (from - origin):Dot(look))
		if (onRay - from).Magnitude < 1.5 then
			from = onRay
		end
	end
	local vel = look * (gun.GlobSpeed or 110)
	if CareerShared.oxygenActive(player) then
		local v = root.AssemblyLinearVelocity
		if v.Magnitude > INHERIT_MAX then
			v = v.Unit * INHERIT_MAX
		end
		vel += v
		if (origin - head.Position).Magnitude < 6 + v.Magnitude * 0.35 then
			from = origin
		end
	end
	local g = newGlob(nil, from, vel, muzzle)
	table.insert(pending, { glob = g, t = os.clock(), dir = vel.Unit })
	launchSound(muzzle or from, true)
end

-- "NapalmFx" (shooter, id, from, vel): anyone's glob leaving, from server/Flame. Yours is already
-- in the air: this gives it the server's id.
local function onLaunch(shooter: any, id: any, from: any, vel: any)
	if typeof(id) ~= "number" or typeof(from) ~= "Vector3" or typeof(vel) ~= "Vector3" or vel.Magnitude < 0.1 then
		return
	end
	if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") then
		-- (The police's, server/Flame's policeLob: an officer's body or nobody. From where it says.)
		newGlob(id, from, vel, nil)
		launchSound(from, false)
		return
	end
	if shooter == player and not Clones.firing(shooter) then -- (your clone's glob is drawn as anyone's)
		local t = os.clock()
		for i = #pending, 1, -1 do
			if t - pending[i].t > ECHO_WINDOW then
				table.remove(pending, i) -- (too old: that one's echo never came)
			end
		end
		local dir = vel.Unit
		local best, bestDot = nil, 0.85
		for i, p in pending do
			local d = p.dir:Dot(dir)
			if d > bestDot then
				best, bestDot = i, d
			end
		end
		if best then
			local mine = table.remove(pending, best)
			if mine then
				mine.glob.id = id
				byId[id] = mine.glob
			end
			return
		end
	end
	local muzzle = muzzleOf(shooter, NAPALM.Id)
	newGlob(id, from, vel, muzzle)
	launchSound(if muzzle and (muzzle - from).Magnitude < 6 then muzzle else from, false)
end

-- "NapalmHit" (id, at, normal, what): where server/Flame had it come down ("World", "Minion",
-- "Monster", "Bystander", "Car", "Water"; "Gone": out of the air, no burst).
local function onBurst(id: any, at: any, normal: any, what: any)
	if typeof(at) ~= "Vector3" then
		return
	end
	local n = if typeof(normal) == "Vector3" and normal.Magnitude > 0.5 then normal.Unit else Vector3.yAxis
	local kind = if typeof(what) == "string" then what else "World"
	local g = if typeof(id) == "number" then byId[id] else nil
	if g and not g.ended then
		finish(g, at, n, kind, false)
	elseif kind ~= "Gone" and (not g or not g.endAt or (g.endAt - at).Magnitude > AGAIN) then
		splash(at, n, kind, g ~= nil)
	end
end

-- The oxygen's fireballs ---------------------------------------------------------------------------

local MAX_FIREBALLS = 24 -- drawn in the air at once (a cap on the effect, not on the game)
local FULL_GAP = 0.2 -- s: one explosion this often gets all of it; the ones between, the lighter one
local FAR_BLAST = 500 -- studs from the camera: further than this, the lighter one too
local WHITE_HOT = Color3.fromRGB(255, 246, 220)

type Fireball = {
	part: BasePart,
	light: PointLight,
	from: Vector3,
	d: Vector3,
	t0: number,
	time: number,
	seed: number,
}
local fireballs: { Fireball } = {}
local lastFull = -99

-- The ball of fire: flames rolling round it, a long tail of fire and smoke, its own glow.
local function fireballPart(at: Vector3): (Part, PointLight)
	local p = holder("GigglesFireball")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(1.7, 1.7, 1.7)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 190, 110)
	p.Transparency = 0.05
	p.CFrame = CFrame.new(at)
	emitter(p, {
		Name = "Ball",
		Enabled = true,
		LockedToPart = true, -- (round it, not left behind)
		Texture = FIRE,
		Color = ColorSequence.new(HOT, FLAME),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(3.4, 1),
		Transparency = seq(0.1, 1),
		Lifetime = NumberRange.new(0.1, 0.22),
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(180, 180),
		RotSpeed = NumberRange.new(-200, 200),
		Rotation = NumberRange.new(0, 360),
		Rate = 70,
	})
	emitter(p, {
		Name = "Tail",
		Enabled = true,
		Texture = FIRE,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, FLAME),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(220, 90, 30)),
			ColorSequenceKeypoint.new(1, EMBER),
		}),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(2.6, 0.4),
		Transparency = seq(0.2, 1),
		Lifetime = NumberRange.new(0.3, 0.5),
		Speed = NumberRange.new(0, 1.5),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 3, 0),
		Rotation = NumberRange.new(0, 360),
		Rate = 110,
	})
	emitter(p, {
		Name = "Smoke",
		Enabled = true,
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(40, 36, 34)),
		LightInfluence = 1,
		Size = seq(1.2, 4.5),
		Transparency = seq(0.5, 1),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(0.3, 1.2),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 2, 0),
		Drag = 1,
		Rotation = NumberRange.new(0, 360),
		Rate = 14,
	})
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.7, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.7, 0)
	a1.Parent = p
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Color = ColorSequence.new(HOT, EMBER)
	tr.Transparency = seq(0.15, 1)
	tr.LightEmission = 1
	tr.LightInfluence = 0
	tr.Lifetime = 0.3
	tr.FaceCamera = true
	tr.Parent = p
	local l = Instance.new("PointLight")
	l.Color = FIRE_LIGHT
	l.Range = 26
	l.Brightness = 3.2
	l.Shadows = false
	l.Parent = p
	return p, l
end

-- A fireball from `from` straight to `to` at `speed` studs/s (client Career/Oxygen: your own, at
-- the click; anyone else's from "FireballFx"). It's gone where it ends: the explosion there is
-- the server's word ("FireBlast", and Career/Throw's "CareerBlast"), a moment after yours arrives.
function Flame.fireball(from: Vector3, to: Vector3, speed: number)
	sound("Swing", from, {
		Volume = 0.5,
		PlaybackSpeed = 0.58 + math.random() * 0.08,
		RollOffMinDistance = 8,
		RollOffMaxDistance = 110,
	})
	if #fireballs >= MAX_FIREBALLS then
		return -- (not drawn in the air; it still goes off where it lands)
	end
	local d = to - from
	local p, l = fireballPart(from)
	table.insert(fireballs, {
		part = p,
		light = l,
		from = from,
		d = d,
		t0 = os.clock(),
		time = d.Magnitude / math.max(speed, 1),
		seed = math.random() * 100,
	})
end

local function stepFireballs()
	if #fireballs == 0 then
		return
	end
	local t = os.clock()
	for i = #fireballs, 1, -1 do
		local f = fireballs[i]
		local p = f.part
		local k = if f.time > 0 then (t - f.t0) / f.time else 1
		if k < 1 and p.Parent then
			p.CFrame = CFrame.new(f.from + f.d * k)
			f.light.Brightness = 3 + math.noise(t * 9, f.seed) * 1.1
			continue
		end
		table.remove(fireballs, i)
		if p.Parent then
			-- (The ball goes at once; its tail dies away.)
			p.CFrame = CFrame.new(f.from + f.d)
			p.Transparency = 1
			f.light.Enabled = false
			for _, e in p:GetChildren() do
				if e:IsA("ParticleEmitter") then
					e.Enabled = false
				end
			end
			task.delay(1.6, function()
				p:Destroy()
			end)
		end
	end
end

-- "FireballFx" (shooter, from, to, speed): someone else's fireball, from server Career/Oxygen.
local function onFireball(_shooter: any, from: any, to: any, speed: any)
	if typeof(from) == "Vector3" and typeof(to) == "Vector3" and typeof(speed) == "number" then
		Flame.fireball(from, to, speed)
	end
end

-- A ball of light swelling at `at` from `size0` to `size1` across and gone, over `time`.
local function swell(at: Vector3, color: Color3, size0: number, size1: number, time: number, clear: number): Part
	local ball = holder("GigglesFireBlastBall")
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = color
	ball.Transparency = clear
	ball.Size = Vector3.new(size0, size0, size0)
	ball.CFrame = CFrame.new(at)
	TweenService:Create(ball, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(size1, size1, size1),
		Transparency = 1,
	}):Play()
	return ball
end

-- A fireball goes off at `at` (`radius`: the fire's, the ground it leaves burning; `normal`: off
-- what it struck; `grounded`: on something, not out in the air). `full`: all of it, not the
-- lighter one.
local function fireBlast(at: Vector3, radius: number, normal: Vector3, grounded: boolean, full: boolean)
	local p = holder("GigglesFireBlast")
	p.CFrame = CFrame.new(at)
	local junk: { Instance } = { p }
	-- The flash: the whole street lit, a moment.
	local l = Instance.new("PointLight")
	l.Color = FIRE_LIGHT
	l.Range = 60
	l.Brightness = if full then 14 else 8
	l.Shadows = false
	l.Parent = p
	TweenService:Create(l, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Brightness = 0 })
		:Play()
	-- A white-hot core, then the fireball itself, as wide as the fire it leaves.
	table.insert(junk, swell(at, WHITE_HOT, 3, radius * 0.9, 0.16, 0))
	local ball = swell(at, FLAME, 4, radius * 2, 0.36, 0.15)
	TweenService:Create(ball, TweenInfo.new(0.36), { Color = EMBER }):Play()
	table.insert(junk, ball)
	-- A ring of fire racing out over what it struck.
	if grounded then
		local ring = holder("GigglesFireBlastRing")
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.Color = FLAME
		ring.Transparency = 0.25
		ring.Size = Vector3.new(0.5, 4, 4)
		-- (A cylinder's axis is its X: stood along the normal, it lies flat on the ground or the wall.)
		ring.CFrame = CFrame.lookAt(at, at + normal) * CFrame.Angles(0, math.rad(90), 0)
		TweenService:Create(ring, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.3, radius * 3.2, radius * 3.2),
			Transparency = 1,
		}):Play()
		table.insert(junk, ring)
	end
	-- Flames flung out every way.
	local flames = emitter(p, {
		Texture = FIRE,
		Color = ColorSequence.new(HOT, EMBER),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(radius * 0.5, radius * 0.12),
		Transparency = seq(0.05, 1),
		Lifetime = NumberRange.new(0.45, 0.95),
		Speed = NumberRange.new(radius * 1.6, radius * 3.4),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 8, 0),
		Drag = 3.2,
		RotSpeed = NumberRange.new(-120, 120),
		Rotation = NumberRange.new(0, 360),
	})
	flames:Emit(if full then 34 else 10)
	-- Burning debris thrown up, raining back.
	local gobs = emitter(p, {
		Texture = FIRE,
		Color = ColorSequence.new(FLAME, EMBER),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(1.1, 0.4),
		Transparency = seq(0.1, 0.9),
		Lifetime = NumberRange.new(0.8, 1.5),
		Speed = NumberRange.new(25, 55),
		SpreadAngle = Vector2.new(75, 75),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -workspace.Gravity * 0.4, 0),
		Drag = 0.4,
	})
	gobs:Emit(if full then 22 else 6)
	local sparks = emitter(p, {
		Texture = SPARK,
		Color = ColorSequence.new(HOT),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(0.3, 0),
		Lifetime = NumberRange.new(0.5, 1.2),
		Speed = NumberRange.new(30, 70),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -workspace.Gravity * 0.25, 0),
		Drag = 1,
	})
	sparks:Emit(if full then 36 else 8)
	local smoke = emitter(p, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(40, 36, 34), Color3.fromRGB(84, 80, 76)),
		LightInfluence = 1,
		Size = seq(radius * 0.5, radius * 1.5),
		Transparency = seq(0.35, 1),
		Lifetime = NumberRange.new(2.5, 4.5),
		Speed = NumberRange.new(4, 12),
		SpreadAngle = Vector2.new(70, 70),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, 4, 0),
		Drag = 1.6,
		RotSpeed = NumberRange.new(-25, 25),
		Rotation = NumberRange.new(0, 360),
	})
	smoke:Emit(if full then 12 else 3)
	if full then
		-- A column of fire rolling up out of it, into black smoke.
		local column = emitter(p, {
			Texture = FIRE,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, HOT),
				ColorSequenceKeypoint.new(0.4, FLAME),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 30, 20)),
			}),
			LightEmission = 0.7,
			LightInfluence = 0,
			Size = seq(radius * 0.45, radius * 0.8),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.1),
				NumberSequenceKeypoint.new(0.5, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Lifetime = NumberRange.new(0.9, 1.7),
			Speed = NumberRange.new(10, 22),
			SpreadAngle = Vector2.new(28, 28),
			EmissionDirection = Enum.NormalId.Top,
			Acceleration = Vector3.new(0, 5, 0),
			Drag = 1.2,
			RotSpeed = NumberRange.new(-60, 60),
			Rotation = NumberRange.new(0, 360),
		})
		column:Emit(16)
		-- A second, deeper boom under the blast's own, and the fire's roar.
		sound("CareerBlast", at, {
			Volume = 1.3,
			PlaybackSpeed = 0.55 + math.random() * 0.06,
			RollOffMinDistance = 30,
			RollOffMaxDistance = 900,
		})
		sound("FlameLoop", at, {
			Volume = 0.9,
			PlaybackSpeed = 0.5 + math.random() * 0.05,
			RollOffMinDistance = 14,
			RollOffMaxDistance = 220,
			FadeAfter = 1.1,
		})
	end
	task.delay(5, function()
		for _, x in junk do
			x:Destroy()
		end
	end)
end

-- "FireBlast" (centre, the fire's radius, normal, on something): a fireball's gone off there.
local function onBlast(at: any, radius: any, normal: any, grounded: any)
	if typeof(at) ~= "Vector3" then
		return
	end
	local r = if typeof(radius) == "number" then math.clamp(radius, 4, 30) else 12
	local n = if typeof(normal) == "Vector3" and normal.Magnitude > 0.5 then normal.Unit else Vector3.yAxis
	local t = os.clock()
	local cam = workspace.CurrentCamera
	local near = cam == nil or (cam.CFrame.Position - at).Magnitude < FAR_BLAST
	local full = near and t - lastFull >= FULL_GAP
	if full then
		lastFull = t
	end
	fireBlast(at, r, n, grounded ~= false, full)
end

-- deps: { Audio }
function Flame.init(dependencies)
	deps = dependencies
	Net.Event.OnClientEvent:Connect(function(kind: string, ...)
		if kind == "NapalmFx" then
			onLaunch(...)
		elseif kind == "NapalmHit" then
			onBurst(...)
		elseif kind == "FlameFx" then
			onFx(...) -- (the flamethrower's stream)
		elseif kind == "FireballFx" then
			onFireball(...)
		elseif kind == "FireBlast" then
			onBlast(...)
		end
	end)
	for _, l in CollectionService:GetTagged("FlameLight") do
		watchLight(l)
	end
	CollectionService:GetInstanceAddedSignal("FlameLight"):Connect(watchLight)
	CollectionService:GetInstanceRemovedSignal("FlameLight"):Connect(function(l)
		lights[l :: Light] = nil
	end)
	RunService.RenderStepped:Connect(function()
		step()
		stepGlobs()
		stepFireballs()
		flicker()
	end)
end

return Flame
