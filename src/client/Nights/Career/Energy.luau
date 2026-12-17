-- ModuleScript → Client.Nights.Career.Energy
-- The police's energy weapons, client side: what they look and sound like (server Career/Tesla
-- says what they do). 2026-12-14, the owner: "some tesla gun that shoots lighting ... it randomly
-- makes electrical bolts in multiple directions ... and it can stun you as well as do damage".
-- Everything here is drawn from the server's "CareerEnergy" events and none of it matters to the
-- game: with this file gone the bolts still land, unseen.
--   "charge", officer, seconds     his gun's core flares and whines and the ground round him
--                                  turns blue, further out as it builds: it's about to go
--   "arc", from, bolts             a shot's bolts ({ { corner, ... }, ... }: straight runs between
--                                  the server's corners). Drawn as lightning: every run broken
--                                  into short jags, forks thrown off some of them, a white core
--                                  in a wide blue glow, twice in a fifth of a second (it jumps),
--                                  sparks where one ends on something. Camera-facing ribbons
--                                  (Beams), no parts: thin and bright from any side.
--   "stun", seconds                you're held: the screen flashes blue-white and keeps a faint
--                                  pulse and a hum till you're let go, and the view shudders. No
--                                  words (the owner: "i dont want that text popup ... or any in
--                                  general of that style").
--   "shock", character, seconds    sparks crawl over that body, lit blue: who's held, for everyone.
--   "plasma", pos, radius          a plasma grenade's burst, over the blast every grenade has
--                                  (client Career/Throw's): a green flash, a shell of sparks out
--                                  to its reach, green arcs through it, embers that hang a moment.
-- The Prism unit's (server Career/Prism), 2026-12-14, the owner: "crazy scattering laser and plasma
-- weapons, as well as other energy weapons, diffused, defracted":
--   "aim", officer, seconds, character, look   a thin sight line from his gun to that body: the
--                                  prism laser's tell (and a rising tone)
--   "prism", from, split, ends, landed   the prism laser: a white-magenta beam to `split`, a flash
--                                  there, and a ray on to each of `ends`, each its own colour of
--                                  the spectrum; sparks where one landed. Straight, thin, gone in
--                                  a fifth of a second.
--   "shot", id, from, vel, gravity, life, look   something of theirs in the air (a plasma bolt): a
--                                  lit ball with a tail, flown here along the server's own path
--   "shotEnd", id, pos             ...and where it ended
--   "burst", pos, radius, look     a bolt's burst: a small green flash, shell and sparks
--   "flare", officer, seconds, look   his gun's lit part flares that long ("plasma": the caster's
--                                  chamber before a volley; "lance": the lance's head, crackling,
--                                  before a strike)
--   "zap", from, to, hit           the lance's strike: a short arc from its head
--   "field", officer, from, seconds   a Prism officer's field stopped a hit: a pale shell round
--                                  him that fades over `seconds`, a ripple on it toward `from`
--                                  (where it was struck from), a short ring
-- The Prism unit's rocket launcher (server Career/Launchers), 2026-12-14, the owner: "one person
-- with a rocket launcher, this one tries to stay far away and aim carefully":
--   "aim" with look "rocket"       a red line from his launcher's sight to that body's chest, a red
--                                  glint on them, the lens brightening and a tone that rises the
--                                  whole time: he's about to fire
--   "aimEnd", officer              ...called off: the line's gone
--   "shot" with look "rocket"      the rocket: a dark body nose first along its path, its motor lit
--                                  behind it, a thin grey smoke trail, a hiss. Its blast is a
--                                  grenade's own (client Career/Throw), bigger.
-- ...and its plasma bomb launcher, 2026-12-14, the owner: "as they load up the gun the area around
-- them starts to glow green like how the electric tesla gun has its area turn blue ... the green
-- glow around the office should start glowing and increasing the area while it charges fully, the
-- blast for the plasma bomb should cause a huge green electric like explosion, maybe if you could
-- have some green electrical bolts coming out also":
--   "charge" with look "bomb"      green round him from the first moment: a light and a dome of
--                                  it at his feet that widen and brighten at a steady rate the
--                                  whole `seconds`, small bolts off the gun's cell, more of them
--                                  as it fills, and a tone that climbs all the way
--   "aimEnd", officer              ...called off, or he's been put down: all of it's gone
--   "shot" with look "bomb"        the bomb in the air: a big lit green ball, sparks off it
--   "bomb", pos, radius            its blast, over the blast every grenade has: a white-green
--                                  ball of light, two shells out to its reach, a ring along the
--                                  ground, long green bolts out of its middle struck four times,
--                                  sparks, embers that hang, thunder; your screen washed green
--                                  if you're near
-- (The green fire after it is the server's own parts: server Career/Launchers.)
-- The gunship's (server Career/Helicopter), 2026-12-14, the owner: "at level 5 the helicopter
-- appears, but maybe it also tries shooting at you":
--   "gunTell", heli, mark, seconds, reach, firing  its sights: a red line from each pod's Muzzle
--                                  to `mark` on the ground, that patch lit red, a disc that
--                                  tightens to `reach` studs and a tone that climbs the whole
--                                  `seconds`: its burst falls there next. Its searchlight is red
--                                  from now until the burst (`firing` seconds more) is over
--   "gunBolt", from, to, hit       one of its bolts: a red beam from the pod to where it ended, a
--                                  red flash and sparks there (more where it burned someone)
-- The laser guns' (server Career/Lasers), 2026-12-14, the owner: "can set you on fire very briefly":
--   "alight", character, seconds   that body's alight that long: small flames up off its chest
--                                  and legs, an amber light on it, a hiss. (The bolts themselves
--                                  are client Career/Cops': they're the gun's rounds.)

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Trails = require(script.Parent.Parent.Parent.Trails) -- (GUN_TRAILS: what a player's shot leaves in the air)

local Energy = {}

-- Tunables ---------------------------------------------------------------------------------------------

local ARC = Color3.fromRGB(205, 235, 255) -- a bolt's core
local ARC_GLOW = Color3.fromRGB(95, 140, 255) -- ...and the glow round it
local JAG = 2.8 -- studs between a bolt's corners as drawn
local SWAY = 0.5 -- of JAG: how far a corner sits off the straight run
local FORK = 0.16 -- chance a corner throws a fork
local LIFE = 0.2 -- seconds a shot's bolts are seen (drawn twice in that)
local PLASMA = Color3.fromRGB(110, 255, 150) -- the plasma grenade's green (server Grenades' ball)
local PLASMA_CORE = Color3.fromRGB(225, 255, 235)
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local PRISM = Color3.fromRGB(255, 90, 215) -- the prism laser's beam, before it breaks
local PRISM_CORE = Color3.fromRGB(255, 225, 250)
-- ...and the rays it breaks into, across the spectrum.
local SPECTRUM = {
	Color3.fromRGB(255, 80, 95),
	Color3.fromRGB(255, 170, 70),
	Color3.fromRGB(255, 240, 110),
	Color3.fromRGB(110, 255, 150),
	Color3.fromRGB(90, 220, 255),
	Color3.fromRGB(190, 110, 255),
}
local BEAM_LIFE = 0.2 -- seconds a laser's beams are seen
local FIELD = Color3.fromRGB(190, 150, 255) -- a Prism officer's field: its shell...
local FIELD_RIM = Color3.fromRGB(235, 215, 255) -- ...and the ripple where it was struck
local LASER = Color3.fromRGB(255, 60, 50) -- the rocket launcher's sight line
local MOTOR = Color3.fromRGB(255, 190, 110) -- a rocket's motor
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

-- State ----------------------------------------------------------------------------------------------

local Audio: any = nil
local rng = Random.new()
local gui: ScreenGui? = nil
local stunRun = 0
-- What of the police's is in the air (the server's "shot"): id → { ball, from, vel, gravity, t0, life }.
local flying: { [number]: any } = {}
local flyingBound = false
-- An officer's sight line while he aims ("aim"): officer → what to take down when it's over.
local aims: { [Instance]: { Instance } } = setmetatable({}, { __mode = "k" }) :: any

-- Lightning ----------------------------------------------------------------------------------------------

local function host(at: Vector3, life: number): Part
	local p = Instance.new("Part")
	p.Name = "EnergyFx"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(at)
	p.Parent = workspace
	Debris:AddItem(p, life)
	return p
end

local function pin(h: Part, at: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position = at - h.Position
	a.Parent = h
	return a
end

local function ribbon(h: Part, a: Attachment, b: Attachment, color: Color3, w0: number, w1: number, clear: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.Color = ColorSequence.new(color)
	beam.Width0 = w0
	beam.Width1 = w1
	beam.Transparency = NumberSequence.new(clear)
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Brightness = 3
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Parent = h
	return beam
end

-- A unit vector square to `dir`, any way round it.
local function across(dir: Vector3): Vector3
	local side = dir:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
	local up = side:Cross(dir).Unit
	local a = rng:NextNumber(0, math.pi * 2)
	return side * math.cos(a) + up * math.sin(a)
end

-- One jagged run from `a` to `b` on host `h`: its corners every `jag` studs, each off the line; a
-- core and (wide) a glow. Returns the corners.
local function run(
	h: Part,
	a: Vector3,
	b: Vector3,
	jag: number,
	width: number,
	glow: boolean,
	core: Color3?,
	halo: Color3?
): { Vector3 }
	local len = (b - a).Magnitude
	local n = math.max(1, math.ceil(len / jag))
	local dir = if len > 0.01 then (b - a).Unit else Vector3.zAxis
	local corners = { a }
	for i = 1, n - 1 do
		table.insert(corners, a + (b - a) * (i / n) + across(dir) * rng:NextNumber(-1, 1) * jag * SWAY)
	end
	table.insert(corners, b)
	local last = pin(h, a)
	for i = 2, #corners do
		local at = pin(h, corners[i])
		ribbon(h, last, at, core or ARC, width, width, 0)
		if glow then
			ribbon(h, last, at, halo or ARC_GLOW, width * 4, width * 4, 0.8)
		end
		last = at
	end
	return corners
end

-- A bolt along the server's corners, with its forks.
local function lightning(h: Part, points: { Vector3 })
	for i = 1, #points - 1 do
		local corners = run(h, points[i], points[i + 1], JAG, 0.13, true)
		for j = 2, #corners - 1 do
			if rng:NextNumber() < FORK then
				-- (A fork: off to one side and on, a few studs, thinner, with a jag or two of its own.)
				local along = (corners[j + 1] - corners[j - 1]).Unit
				local out = (along + across(along) * rng:NextNumber(0.5, 1.1)).Unit
				local tip = corners[j] + out * rng:NextNumber(3, 9)
				run(h, corners[j], tip, 1.6, 0.06, false)
			end
		end
	end
end

local function sparks(h: Part, at: Vector3, n: number, color: Color3?)
	local a = pin(h, at)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKLE
	e.Color = ColorSequence.new(color or ARC)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.12, 0.3)
	e.Speed = NumberRange.new(6, 18)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 4
	e.Rate = 0
	e.Parent = a
	e:Emit(n)
end

local function arc(from: any, bolts: any, hold: any)
	if typeof(from) ~= "Vector3" or type(bolts) ~= "table" then
		return
	end
	local function draw(life: number, clear: boolean)
		local h = host(from, life)
		for _, points in bolts do
			if type(points) == "table" and #points >= 2 then
				lightning(h, points)
				if clear then
					sparks(h, points[#points], 7)
				end
			end
		end
		return h
	end
	if type(hold) == "number" then
		draw(hold, true) -- (debug, career tesla show: one strike left standing, to be looked at)
		return
	end
	local first = draw(LIFE * 0.5, true)
	local flash = Instance.new("PointLight")
	flash.Color = ARC_GLOW
	flash.Brightness = 7
	flash.Range = 30
	flash.Shadows = false
	flash.Parent = first
	task.delay(LIFE * 0.45, function()
		-- (The same bolts, struck again along a new path: lightning's flicker.)
		local second = draw(LIFE * 0.6, false)
		task.delay(LIFE * 0.35, function()
			for _, d in second:GetDescendants() do
				if d:IsA("Beam") then
					d.Brightness = 1.2
					d.Width0 *= 0.6
					d.Width1 *= 0.6
				end
			end
		end)
	end)
	if Audio then
		Audio.playAt("TeslaCrack", from, {
			Volume = 0.9,
			PlaybackSpeed = rng:NextNumber(1.5, 2.0),
			RollOffMaxDistance = 240,
		})
		Audio.playAt("Thunder", from, { Volume = 0.22, PlaybackSpeed = 2.6, RollOffMaxDistance = 240 })
	end
end

-- A plasma grenade's burst at `pos`, out to `radius`.
local function plasma(pos: any, radius: any)
	if typeof(pos) ~= "Vector3" or type(radius) ~= "number" then
		return
	end
	local h = host(pos, 2.2)
	local flash = Instance.new("PointLight")
	flash.Color = PLASMA
	flash.Brightness = 14
	flash.Range = math.min(60, radius * 2.2)
	flash.Shadows = false
	flash.Parent = h
	TweenService:Create(flash, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
	}):Play()
	-- (The shell: a green skin of light that swells out to its reach and thins to nothing.)
	local shell = Instance.new("Part")
	shell.Name = "PlasmaShell"
	shell.Shape = Enum.PartType.Ball
	shell.Material = Enum.Material.ForceField
	shell.Color = PLASMA
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.CanTouch = false
	shell.CastShadow = false
	shell.Size = Vector3.one * 3
	shell.CFrame = CFrame.new(pos)
	shell.Parent = h
	TweenService:Create(shell, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * radius * 2,
		Transparency = 1,
	}):Play()
	local a = pin(h, pos)
	local function puff(n: number, speed: NumberRange, life: NumberRange, size: number, drag: number)
		local e = Instance.new("ParticleEmitter")
		e.Texture = SPARKLE
		e.Color = ColorSequence.new(PLASMA)
		e.LightEmission = 0.55
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = life
		e.Speed = speed
		e.SpreadAngle = Vector2.new(180, 180)
		e.Drag = drag
		e.Rate = 0
		e.Parent = a
		e:Emit(n)
	end
	-- (The shell: out to its reach in a third of a second. Then the embers.)
	puff(70, NumberRange.new(radius * 2.6, radius * 3.2), NumberRange.new(0.28, 0.36), 2.2, 0)
	puff(40, NumberRange.new(3, 12), NumberRange.new(1.0, 2.0), 1.3, 2)
	for _ = 1, 7 do
		local way = rng:NextUnitVector()
		way = Vector3.new(way.X, math.abs(way.Y) * 0.5, way.Z).Unit
		run(h, pos, pos + way * radius * rng:NextNumber(0.45, 0.9), 2.4, 0.12, true, PLASMA_CORE, PLASMA)
	end
	task.delay(0.16, function()
		for _, d in h:GetDescendants() do
			if d:IsA("Beam") then
				d:Destroy()
			end
		end
	end)
end

-- The plasma bomb launcher's charge: green round him, wider and brighter the whole `seconds`.
local function bombCharge(officer: Instance, seconds: number)
	local gun = officer:FindFirstChild("Gun")
	local core = gun and gun:FindFirstChild("Core")
	local root = officer:FindFirstChild("HumanoidRootPart")
	if not (core and core:IsA("BasePart") and root and root:IsA("BasePart")) then
		return
	end
	local steady = TweenInfo.new(seconds, Enum.EasingStyle.Linear)
	-- (From the first moment: it starts lit, and only grows.)
	local light = Instance.new("PointLight")
	light.Color = PLASMA
	light.Brightness = 1.5
	light.Range = 12
	light.Shadows = false
	light.Parent = core
	TweenService:Create(light, steady, { Brightness = 8, Range = 52 }):Play()
	local feet = root.Position - Vector3.new(0, 2.8, 0)
	local dome = Instance.new("Part")
	dome.Name = "PlasmaCharge"
	dome.Shape = Enum.PartType.Ball
	dome.Material = Enum.Material.ForceField
	dome.Color = PLASMA
	dome.Anchored = true
	dome.CanCollide = false
	dome.CanQuery = false
	dome.CanTouch = false
	dome.CastShadow = false
	dome.Size = Vector3.one * 5
	dome.Transparency = 0.35
	dome.CFrame = CFrame.new(feet)
	dome.Parent = workspace
	TweenService:Create(dome, steady, { Size = Vector3.one * 32, Transparency = -0.6 }):Play()
	-- (It stays round whoever's charging: an officer stands for it, a player may walk through his
	-- own, Shared's BOMB_CHARGE_MOVING.)
	local follow = RunService.RenderStepped:Connect(function()
		if dome.Parent and root.Parent then
			dome.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.8, 0))
		end
	end)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKLE
	e.Color = ColorSequence.new(PLASMA_CORE, PLASMA)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.15, 0.4)
	e.Speed = NumberRange.new(3, 10)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 25
	e.Parent = core
	TweenService:Create(e, steady, { Rate = 160 }):Play()
	local made: { Instance } = { light, dome, e }
	if Audio then
		local s = Audio.playAt("TeslaHum", core, { Volume = 0.35, PlaybackSpeed = 0.7, RollOffMaxDistance = 240 })
		if s then
			TweenService:Create(s, steady, { PlaybackSpeed = 3.6, Volume = 1 }):Play()
			table.insert(made, s)
		end
	end
	aims[officer] = made
	-- (Bolts off the cell, out as far as the green's got: one at first, three by the end.)
	task.spawn(function()
		local t0 = os.clock()
		while aims[officer] == made and core.Parent and os.clock() - t0 < seconds do
			local k = (os.clock() - t0) / seconds
			local h = host(core.Position, 0.1)
			for _ = 1, 1 + math.floor(k * 2.5) do
				local way = rng:NextUnitVector()
				way = Vector3.new(way.X, math.abs(way.Y) * 0.4 - 0.15, way.Z).Unit
				run(
					h,
					core.Position,
					core.Position + way * (2.5 + 13.5 * k) * rng:NextNumber(0.5, 1),
					1.4,
					0.07,
					true,
					PLASMA_CORE,
					PLASMA
				)
			end
			task.wait(0.22 - 0.12 * k)
		end
	end)
	task.delay(seconds + 0.1, function()
		follow:Disconnect()
		if aims[officer] == made then
			aims[officer] = nil
		end
		for _, x in made do
			if x.Parent then
				x:Destroy()
			end
		end
	end)
end

-- His gun's core (Armed's part-built Tesla gun: Gun.Core), flaring for `seconds`.
local function charge(officer: any, seconds: any, look: any)
	if typeof(officer) ~= "Instance" or type(seconds) ~= "number" then
		return
	end
	if look == "bomb" then
		bombCharge(officer, seconds)
		return
	end
	local gun = officer:FindFirstChild("Gun")
	local core = gun and gun:FindFirstChild("Core")
	if not (core and core:IsA("BasePart")) then
		return
	end
	-- (The area round him turns blue as it builds: the owner, "how the electric tesla gun has its
	-- area turn blue".)
	local light = Instance.new("PointLight")
	light.Color = ARC_GLOW
	light.Brightness = 0
	light.Range = 10
	light.Shadows = false
	light.Parent = core
	TweenService:Create(light, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Brightness = 5,
		Range = 34,
	}):Play()
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKLE
	e.Color = ColorSequence.new(ARC)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.1, 0.22)
	e.Speed = NumberRange.new(2, 6)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 45
	e.Parent = core
	Debris:AddItem(light, seconds + 0.15)
	Debris:AddItem(e, seconds + 0.05)
	if Audio then
		local s = Audio.playAt("TeslaHum", core, { Volume = 0.55, PlaybackSpeed = 1.6, RollOffMaxDistance = 120 })
		if s then
			TweenService:Create(s, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				PlaybackSpeed = 3.4,
			}):Play()
			task.delay(seconds + 0.05, function()
				if s.Parent then
					s:Stop()
					s:Destroy()
				end
			end)
		end
	end
end

-- Held -------------------------------------------------------------------------------------------------

local function screen(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local g = Instance.new("ScreenGui")
	g.Name = "CareerEnergyFx"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 40
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g
	return g
end

-- You're held for `seconds`: the flash, the pulse and hum till it's over, the shudder.
local function stun(seconds: any)
	if type(seconds) ~= "number" then
		return
	end
	stunRun += 1
	local mine = stunRun
	local g = screen()
	local wash = Instance.new("Frame")
	wash.Name = "Stun"
	wash.Size = UDim2.fromScale(1, 1)
	wash.BorderSizePixel = 0
	wash.BackgroundColor3 = ARC
	wash.BackgroundTransparency = 0.3
	wash.Active = false
	wash.Parent = g
	TweenService:Create(wash, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 0.86,
		BackgroundColor3 = ARC_GLOW,
	}):Play()
	local hum = nil
	if Audio then
		Audio.play("TeslaCrack", { Volume = 0.8, PlaybackSpeed = 2.2 })
		hum = Audio.loop("TeslaHum", { Volume = 0.45, PlaybackSpeed = 2.4 })
	end
	local t0 = os.clock()
	local name = "CareerEnergyStun" .. mine
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 2, function()
		local t = os.clock() - t0
		if t >= seconds or stunRun ~= mine then
			RunService:UnbindFromRenderStep(name)
			if hum and hum.Parent then
				hum:Stop()
				hum:Destroy()
			end
			TweenService:Create(wash, TweenInfo.new(0.18), { BackgroundTransparency = 1 }):Play()
			Debris:AddItem(wash, 0.25)
			return
		end
		if t > 0.3 then
			wash.BackgroundTransparency = 0.86 + 0.06 * math.sin(t * 38)
		end
		-- (The shudder: a degree at the most, dying away.)
		local k = math.rad(1.1) * (1 - t / seconds)
		local cam = workspace.CurrentCamera
		if cam then
			cam.CFrame *= CFrame.Angles(rng:NextNumber(-k, k), rng:NextNumber(-k, k), rng:NextNumber(-k, k) * 0.5)
		end
	end)
end

-- Sparks over a body for `seconds`: three short jags between its own parts, redrawn 14 times a
-- second, and a blue light on it that flickers.
local function shock(character: any, seconds: any)
	if typeof(character) ~= "Instance" or type(seconds) ~= "number" then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local light = Instance.new("PointLight")
	light.Color = ARC_GLOW
	light.Range = 10
	light.Brightness = 3
	light.Shadows = false
	light.Parent = root
	Debris:AddItem(light, seconds + 0.1)
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds and root.Parent do
			local parts = {}
			for _, d in character:GetChildren() do
				if d:IsA("BasePart") and d ~= root then
					table.insert(parts, d)
				end
			end
			if #parts >= 2 then
				local h = host(root.Position, 0.09)
				for _ = 1, 3 do
					local a = parts[rng:NextInteger(1, #parts)]
					local b = parts[rng:NextInteger(1, #parts)]
					if a ~= b then
						local out = function(p: BasePart): Vector3
							return p.Position
								+ Vector3.new(
									rng:NextNumber(-0.5, 0.5),
									rng:NextNumber(-0.5, 0.5),
									rng:NextNumber(-0.5, 0.5)
								)
						end
						run(h, out(a), out(b), 0.8, 0.045, false)
					end
				end
			end
			light.Brightness = rng:NextNumber(1.5, 5)
			task.wait(0.07)
		end
	end)
end

-- The Prism unit's -------------------------------------------------------------------------------------

local function coreOf(officer: any): BasePart?
	local gun = typeof(officer) == "Instance" and officer:FindFirstChild("Gun")
	local core = gun and gun:FindFirstChild("Core")
	return if core and core:IsA("BasePart") then core else nil
end

-- The sight line: his gun's core to that body's chest, for `seconds`.
local function aimLine(officer: any, seconds: any, character: any, look: any)
	local core = coreOf(officer)
	if not core or type(seconds) ~= "number" or typeof(character) ~= "Instance" then
		return
	end
	local chest = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
	if not (chest and chest:IsA("BasePart")) then
		return
	end
	local rocket = look == "rocket"
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = core, chest
	local line = Instance.new("Beam")
	line.Attachment0, line.Attachment1 = a, b
	line.Color = ColorSequence.new(if rocket then LASER elseif look == "prism" then PRISM else ARC)
	line.Width0, line.Width1 = if rocket then 0.09 else 0.05, if rocket then 0.09 else 0.05
	line.Transparency = NumberSequence.new(if rocket then 0.15 else 0.35)
	line.LightEmission = 1
	line.LightInfluence = 0
	line.Brightness = if rocket then 3 else 2
	line.FaceCamera = true
	line.Segments = 1
	line.Parent = core
	local made: { Instance } = { line, a, b }
	if rocket then
		-- (The glint on them, and the lens it comes from, brighter as he settles.)
		local glint = Instance.new("ParticleEmitter")
		glint.Texture = SPARKLE
		glint.Color = ColorSequence.new(LASER)
		glint.LightEmission = 1
		glint.LightInfluence = 0
		glint.Size = NumberSequence.new(0.7)
		glint.Lifetime = NumberRange.new(0.12)
		glint.Speed = NumberRange.new(0)
		glint.Rate = 30
		glint.LockedToPart = true
		glint.Parent = b
		local lens = Instance.new("PointLight")
		lens.Color = LASER
		lens.Brightness = 1
		lens.Range = 6
		lens.Shadows = false
		lens.Parent = core
		TweenService:Create(lens, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Brightness = 8,
			Range = 14,
		}):Play()
		table.insert(made, glint)
		table.insert(made, lens)
	end
	if Audio then
		local s = Audio.playAt("TeslaHum", core, {
			Volume = if rocket then 0.5 else 0.35,
			PlaybackSpeed = if rocket then 1.3 else 3,
			RollOffMaxDistance = if rocket then 170 else 110,
		})
		if s then
			TweenService:Create(s, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				PlaybackSpeed = if rocket then 4.2 else 4.6,
			}):Play()
			table.insert(made, s)
		end
	end
	aims[officer] = made
	task.delay(seconds, function()
		if aims[officer] == made then
			aims[officer] = nil
		end
		for _, x in made do
			if x.Parent then
				x:Destroy()
			end
		end
	end)
end

-- ...called off before its time.
local function aimEnd(officer: any)
	local made = typeof(officer) == "Instance" and aims[officer]
	if made then
		aims[officer] = nil
		for _, x in made do
			if x.Parent then
				x:Destroy()
			end
		end
	end
end

local function dot(h: Part, at: Vector3, color: Color3, n: number, size: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKLE
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.12, 0.3)
	e.Speed = NumberRange.new(4, 14)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 4
	e.Rate = 0
	e.Parent = pin(h, at)
	e:Emit(n)
end

-- The prism laser's shot.
local function prism(from: any, split: any, ends: any, landed: any, hold: any)
	if typeof(from) ~= "Vector3" or typeof(split) ~= "Vector3" or type(ends) ~= "table" then
		return
	end
	local h = host(split, if type(hold) == "number" then hold else BEAM_LIFE + 0.35)
	local a, s = pin(h, from), pin(h, split)
	ribbon(h, a, s, PRISM_CORE, 0.14, 0.14, 0)
	ribbon(h, a, s, PRISM, 0.7, 0.7, 0.78)
	local flash = Instance.new("PointLight")
	flash.Color = PRISM
	flash.Brightness = 6
	flash.Range = 18
	flash.Shadows = false
	flash.Parent = s
	dot(h, split, PRISM_CORE, 10, 0.5)
	for i, to in ends do
		if typeof(to) == "Vector3" then
			local color = SPECTRUM[(i - 1) % #SPECTRUM + 1]
			local e = pin(h, to)
			ribbon(h, s, e, color, 0.1, 0.05, 0)
			ribbon(h, s, e, color, 0.5, 0.25, 0.82)
			if type(landed) == "table" and landed[i] then
				dot(h, to, color, 8, 0.4)
			end
		end
	end
	if type(hold) == "number" then
		return -- (debug, career prism show: one shot left standing, to be looked at)
	end
	task.delay(BEAM_LIFE * 0.5, function()
		for _, d in h:GetDescendants() do
			if d:IsA("Beam") then
				d.Width0 *= 0.5
				d.Width1 *= 0.5
			end
		end
	end)
	task.delay(BEAM_LIFE, function()
		for _, d in h:GetDescendants() do
			if d:IsA("Beam") or d:IsA("PointLight") then
				d:Destroy()
			end
		end
	end)
	if Audio then
		Audio.playAt("TeslaCrack", from, {
			Volume = 0.55,
			PlaybackSpeed = rng:NextNumber(3.0, 3.6),
			RollOffMaxDistance = 200,
		})
	end
end

-- A small burst: a bolt's.
local function burst(pos: any, radius: any, _look: any)
	if typeof(pos) ~= "Vector3" or type(radius) ~= "number" then
		return
	end
	local h = host(pos, 1.2)
	local flash = Instance.new("PointLight")
	flash.Color = PLASMA
	flash.Brightness = 8
	flash.Range = radius * 3
	flash.Shadows = false
	flash.Parent = h
	TweenService:Create(flash, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
	}):Play()
	local shell = Instance.new("Part")
	shell.Name = "PlasmaShell"
	shell.Shape = Enum.PartType.Ball
	shell.Material = Enum.Material.ForceField
	shell.Color = PLASMA
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.CanTouch = false
	shell.CastShadow = false
	shell.Size = Vector3.one * 1.5
	shell.CFrame = CFrame.new(pos)
	shell.Parent = h
	TweenService:Create(shell, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * radius * 2,
		Transparency = 1,
	}):Play()
	dot(h, pos, PLASMA, 22, 0.9)
	for _ = 1, 3 do
		local way = rng:NextUnitVector()
		way = Vector3.new(way.X, math.abs(way.Y) * 0.6, way.Z).Unit
		run(h, pos, pos + way * radius * rng:NextNumber(0.5, 0.9), 1.6, 0.08, true, PLASMA_CORE, PLASMA)
	end
	task.delay(0.14, function()
		for _, d in h:GetDescendants() do
			if d:IsA("Beam") then
				d:Destroy()
			end
		end
	end)
	if Audio then
		Audio.playAt(
			"TeslaCrack",
			pos,
			{ Volume = 0.45, PlaybackSpeed = rng:NextNumber(0.9, 1.1), RollOffMaxDistance = 160 }
		)
	end
end

-- The plasma bomb's blast at `pos`, out to `radius`.
local function bomb(pos: any, radius: any)
	if typeof(pos) ~= "Vector3" or type(radius) ~= "number" then
		return
	end
	local h = host(pos, 4.5)
	local flash = Instance.new("PointLight")
	flash.Color = PLASMA
	flash.Brightness = 26
	flash.Range = 60
	flash.Shadows = false
	flash.Parent = h
	TweenService:Create(flash, TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
	}):Play()
	local function ball(name: string, material: Enum.Material, color: Color3, from: number, clear: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Ball
		p.Material = material
		p.Color = color
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = Vector3.one * from
		p.Transparency = clear
		p.CFrame = CFrame.new(pos)
		p.Parent = h
		return p
	end
	local out = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	-- (The ball of light at its middle: white-green, out to a third of its reach, and gone.)
	local heart = ball("PlasmaHeart", Enum.Material.Neon, PLASMA_CORE, 3, 0.05)
	TweenService:Create(heart, out, { Size = Vector3.one * radius * 0.7, Color = PLASMA }):Play()
	task.delay(0.3, function()
		TweenService:Create(heart, TweenInfo.new(0.45), { Transparency = 1 }):Play()
	end)
	-- (Two shells out to its reach, one behind the other.)
	for i = 1, 2 do
		local shell = ball("PlasmaShell", Enum.Material.ForceField, PLASMA, 4, -0.5)
		TweenService:Create(shell, TweenInfo.new(0.45 + 0.35 * i, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.one * radius * 2,
			Transparency = 1,
		}):Play()
	end
	-- (A ring of it along the ground. A cylinder's axis is its X: stood up.)
	local ring = Instance.new("Part")
	ring.Name = "PlasmaRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = PLASMA
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Size = Vector3.new(0.25, 4, 4)
	ring.Transparency = 0.25
	ring.CFrame = CFrame.new(pos - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = h
	TweenService:Create(ring, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.25, radius * 2, radius * 2),
		Transparency = 1,
	}):Play()
	local a = pin(h, pos)
	local function puff(n: number, speed: NumberRange, life: NumberRange, size: number, drag: number, fall: number)
		local e = Instance.new("ParticleEmitter")
		e.Texture = SPARKLE
		e.Color = ColorSequence.new(PLASMA_CORE, PLASMA)
		e.LightEmission = 0.8
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = life
		e.Speed = speed
		e.SpreadAngle = Vector2.new(180, 180)
		e.Drag = drag
		e.Acceleration = Vector3.new(0, -fall, 0)
		e.Rate = 0
		e.Parent = a
		e:Emit(n)
	end
	puff(110, NumberRange.new(radius * 2.4, radius * 3), NumberRange.new(0.3, 0.42), 3.2, 0, 0)
	puff(70, NumberRange.new(8, 30), NumberRange.new(1.6, 3.2), 1.8, 2, 4)
	-- (The bolts: long ones out of its middle, along the ground and up, struck four times.)
	for strike = 0, 3 do
		task.delay(strike * 0.13, function()
			if not h.Parent then
				return
			end
			local hb = host(pos, 0.12)
			for _ = 1, 12 - strike * 2 do
				local way = rng:NextUnitVector()
				way = Vector3.new(way.X, math.abs(way.Y) * 0.55, way.Z).Unit
				local tip = pos + way * radius * rng:NextNumber(0.5, 1.05)
				local corners = run(hb, pos, tip, 3.4, 0.24, true, PLASMA_CORE, PLASMA)
				-- (A fork off the middle of each.)
				local mid = corners[math.max(2, math.floor(#corners / 2))]
				run(hb, mid, mid + (way + across(way) * 0.9).Unit * radius * 0.3, 2, 0.1, false, PLASMA_CORE, PLASMA)
			end
		end)
	end
	if Audio then
		Audio.playAt(
			"CareerBlast",
			pos,
			{ Volume = 2, PlaybackSpeed = 0.55, RollOffMaxDistance = 700, RollOffMinDistance = 30 }
		)
		Audio.playAt("Thunder", pos, { Volume = 1.2, PlaybackSpeed = 1.5, RollOffMaxDistance = 600 })
		Audio.playAt("TeslaCrack", pos, { Volume = 1.4, PlaybackSpeed = 0.6, RollOffMaxDistance = 400 })
	end
	-- (Near it: the screen's washed green a moment. No words.)
	local cam = workspace.CurrentCamera
	local near = if cam then 1 - (cam.CFrame.Position - pos).Magnitude / (radius * 2.2) else 0
	if near > 0 then
		local wash = Instance.new("Frame")
		wash.Name = "Bomb"
		wash.Size = UDim2.fromScale(1, 1)
		wash.BorderSizePixel = 0
		wash.BackgroundColor3 = PLASMA_CORE
		wash.BackgroundTransparency = 1 - 0.75 * math.min(near * 1.6, 1)
		wash.Active = false
		wash.Parent = screen()
		TweenService:Create(wash, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
			BackgroundColor3 = PLASMA,
		}):Play()
		Debris:AddItem(wash, 1)
	end
end

-- A body alight for `seconds`: a laser's bolt set it burning.
local function alightFx(character: any, seconds: any)
	if typeof(character) ~= "Instance" or type(seconds) ~= "number" then
		return
	end
	local made: { Instance } = {}
	for _, name in { "UpperTorso", "LeftUpperLeg", "RightUpperLeg" } do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local e = Instance.new("ParticleEmitter")
			e.Name = "Alight"
			e.Texture = "rbxasset://textures/particles/fire_main.dds"
			e.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 170)),
				ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 150, 50)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 40, 16)),
			})
			e.LightEmission = 1
			e.LightInfluence = 0
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0.3) })
			e.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.3),
				NumberSequenceKeypoint.new(0.2, 0.1),
				NumberSequenceKeypoint.new(1, 1),
			})
			e.Lifetime = NumberRange.new(0.35, 0.7)
			e.Speed = NumberRange.new(0.3, 1.2)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Acceleration = Vector3.new(0, 11, 0)
			e.RotSpeed = NumberRange.new(-60, 60)
			e.Rotation = NumberRange.new(0, 360)
			e.Rate = if name == "UpperTorso" then 22 else 10
			e.Parent = part
			table.insert(made, e)
			if name == "UpperTorso" then
				local light = Instance.new("PointLight")
				light.Color = MOTOR
				light.Brightness = 3
				light.Range = 14
				light.Shadows = false
				light.Parent = part
				table.insert(made, light)
				if Audio then
					local s =
						Audio.playAt("FlameLoop", part, { Volume = 0.5, PlaybackSpeed = 1.2, RollOffMaxDistance = 90 })
					if s then
						table.insert(made, s)
					end
				end
			end
		end
	end
	task.delay(seconds, function()
		for _, x in made do
			if x:IsA("ParticleEmitter") then
				x.Enabled = false -- (what's in the air burns out)
			elseif x.Parent then
				x:Destroy()
			end
		end
		task.wait(0.8)
		for _, x in made do
			if x.Parent then
				x:Destroy()
			end
		end
	end)
end

-- Something of theirs in the air: flown every frame along the path the server gave, while there is one.
local function fly()
	local t = os.clock()
	local any = false
	for id, s in flying do
		local k = t - s.t0
		if k > s.life + 0.4 or not s.ball.Parent then
			s.ball:Destroy()
			flying[id] = nil
		else
			any = true
			local at = s.from + s.vel * k - Vector3.new(0, 0.5 * s.gravity * k * k, 0)
			if s.nose then
				-- (Nose first, the way it's going now.)
				s.ball.CFrame = CFrame.lookAt(at, at + s.vel - Vector3.new(0, s.gravity * k, 0))
			else
				s.ball.CFrame = CFrame.new(at)
			end
		end
	end
	if not any then
		flyingBound = false
		RunService:UnbindFromRenderStep("CareerEnergyShots")
	end
end

-- A rocket: the body (its front is -Z), the motor's light behind it, its smoke.
local function rocketBody(from: Vector3, vel: Vector3): Part
	local body = Instance.new("Part")
	body.Name = "EnergyShot"
	body.Material = Enum.Material.Metal
	body.Color = Color3.fromRGB(64, 70, 52)
	body.Size = Vector3.new(0.45, 0.45, 1.9)
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.CastShadow = false
	body.CFrame = CFrame.lookAt(from, from + vel)
	local tail = Instance.new("Attachment")
	tail.Position = Vector3.new(0, 0, 1.05)
	tail.Parent = body
	local glow = Instance.new("PointLight")
	glow.Color = MOTOR
	glow.Brightness = 6
	glow.Range = 22
	glow.Shadows = false
	glow.Parent = tail
	local flame = Instance.new("ParticleEmitter")
	flame.Texture = SPARKLE
	flame.Color = ColorSequence.new(Color3.fromRGB(255, 245, 220), MOTOR)
	flame.LightEmission = 1
	flame.LightInfluence = 0
	flame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0.2) })
	flame.Lifetime = NumberRange.new(0.06, 0.12)
	flame.Speed = NumberRange.new(10, 16)
	flame.EmissionDirection = Enum.NormalId.Back
	flame.SpreadAngle = Vector2.new(8, 8)
	flame.Rate = 90
	flame.Parent = tail
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(Color3.fromRGB(205, 205, 205), Color3.fromRGB(120, 120, 124))
	smoke.LightEmission = 0.1
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 2.2) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(0.9, 1.4)
	smoke.Speed = NumberRange.new(0.5, 1.5)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Rate = 120
	smoke.Parent = tail
	body.Parent = workspace
	if Audio then
		Audio.playAt("Swing", from, { Volume = 1, PlaybackSpeed = 0.55, RollOffMaxDistance = 260 })
		Audio.loopAt("FlameLoop", body, { Volume = 0.7, PlaybackSpeed = 1.7, RollOffMaxDistance = 220 })
	end
	return body
end

local function shot(id: any, from: any, vel: any, gravity: any, life: any, look: any)
	if type(id) ~= "number" or typeof(from) ~= "Vector3" or typeof(vel) ~= "Vector3" then
		return
	end
	-- (client/Trails' GUN_TRAILS: a player's leaves a ribbon behind it. Theirs are numbered below
	-- zero by server Career/Arsenal's `launch`, the officers' above.)
	local players = Trails.On and id < 0
	if look == "rocket" then
		local body = rocketBody(from, vel)
		flying[id] = {
			ball = body,
			far = if players then Trails.follow(body, MOTOR, 3.5, 1.1) else nil,
			from = from,
			vel = vel,
			gravity = if type(gravity) == "number" then gravity else 0,
			t0 = os.clock(),
			life = if type(life) == "number" then life else 2,
			nose = true,
		}
		if not flyingBound then
			flyingBound = true
			RunService:BindToRenderStep("CareerEnergyShots", Enum.RenderPriority.Last.Value, fly)
		end
		return
	end
	local big = look == "bomb" -- (the plasma bomb: the same ball, twice as wide and far brighter)
	local ball = Instance.new("Part")
	ball.Name = "EnergyShot"
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = PLASMA
	ball.Size = Vector3.one * (if big then 1.9 else 0.8)
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.CFrame = CFrame.new(from)
	local glow = Instance.new("PointLight")
	glow.Color = PLASMA
	glow.Brightness = if big then 8 else 3
	glow.Range = if big then 34 else 12
	glow.Shadows = false
	glow.Parent = ball
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position =
		Vector3.new(0, if big then 0.8 else 0.3, 0), Vector3.new(0, if big then -0.8 else -0.3, 0)
	a0.Parent, a1.Parent = ball, ball
	local tail = Instance.new("Trail")
	tail.Attachment0, tail.Attachment1 = a0, a1
	tail.Color = ColorSequence.new(PLASMA_CORE, PLASMA)
	tail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	tail.Lifetime = if big then 0.5 else 0.22
	tail.LightEmission = 1
	tail.LightInfluence = 0
	tail.FaceCamera = true
	tail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })
	tail.Parent = ball
	if big then
		local e = Instance.new("ParticleEmitter")
		e.Texture = SPARKLE
		e.Color = ColorSequence.new(PLASMA_CORE, PLASMA)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(0.2, 0.5)
		e.Speed = NumberRange.new(2, 8)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rate = 90
		e.Parent = ball
	end
	ball.Parent = workspace
	if big and Audio then
		Audio.playAt("Swing", from, { Volume = 1, PlaybackSpeed = 0.4, RollOffMaxDistance = 260 })
		Audio.loopAt("TeslaHum", ball, { Volume = 0.8, PlaybackSpeed = 2.6, RollOffMaxDistance = 220 })
	end
	flying[id] = {
		ball = ball,
		far = if players then Trails.follow(ball, PLASMA, if big then 4 else 3, 1) else nil,
		from = from,
		vel = vel,
		gravity = if type(gravity) == "number" then gravity else 0,
		t0 = os.clock(),
		life = if type(life) == "number" then life else 2,
	}
	if not flyingBound then
		flyingBound = true
		RunService:BindToRenderStep("CareerEnergyShots", Enum.RenderPriority.Last.Value, fly)
	end
end

local function shotEnd(id: any, _pos: any)
	local s = flying[id]
	if s then
		flying[id] = nil
		if s.nose or s.far then
			-- (A rocket: the body's gone, its smoke hangs where it flew a moment longer. And
			-- with client/Trails' GUN_TRAILS a player's ball: its ribbon hangs as long.)
			s.ball.Transparency = 1
			for _, d in s.ball:GetDescendants() do
				if d:IsA("ParticleEmitter") or d:IsA("PointLight") then
					d.Enabled = false
				elseif d:IsA("Sound") then
					d:Stop()
				end
			end
			Trails.rest(s.far)
			Debris:AddItem(s.ball, 1.6)
		else
			s.ball:Destroy()
		end
	end
end

-- His gun's lit part, flaring for `seconds`.
local function flare(officer: any, seconds: any, look: any)
	local core = coreOf(officer)
	if not core or type(seconds) ~= "number" then
		return
	end
	local color = if look == "plasma" then PLASMA else ARC
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 1
	light.Range = 8
	light.Shadows = false
	light.Parent = core
	TweenService:Create(light, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Brightness = 7,
		Range = 18,
	}):Play()
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKLE
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.1, 0.25)
	e.Speed = NumberRange.new(2, 7)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 60
	e.Parent = core
	Debris:AddItem(light, seconds + 0.15)
	Debris:AddItem(e, seconds + 0.05)
	if Audio then
		if look == "lance" then
			Audio.playAt("TeslaCrack", core, { Volume = 0.5, PlaybackSpeed = 2.6, RollOffMaxDistance = 100 })
		end
		local s = Audio.playAt("TeslaHum", core, { Volume = 0.45, PlaybackSpeed = 2, RollOffMaxDistance = 110 })
		if s then
			TweenService:Create(s, TweenInfo.new(seconds), { PlaybackSpeed = 3.4 }):Play()
			task.delay(seconds + 0.05, function()
				if s.Parent then
					s:Stop()
					s:Destroy()
				end
			end)
		end
	end
end

-- The gunship's sights, `seconds` before its burst: where it's about to fall.
local function gunTell(heli: any, mark: any, seconds: any, reach: any, firing: any)
	if typeof(heli) ~= "Instance" or typeof(mark) ~= "Vector3" or type(seconds) ~= "number" then
		return
	end
	local near = if type(reach) == "number" then reach else 3
	local h = host(mark, seconds + 0.2)
	local at = pin(h, mark + Vector3.new(0, 0.5, 0))
	for _, name in { "GunPodL", "GunPodR" } do
		local pod = heli:FindFirstChild(name)
		local muzzle = pod and pod:FindFirstChild("Muzzle")
		if muzzle and muzzle:IsA("Attachment") then
			ribbon(h, muzzle, at, LASER, 0.16, 0.3, 0.2).Brightness = 1.5
		end
	end
	-- (Its searchlight, red for the pass: the light they're standing in says so before the lines do.)
	local was: { [Instance]: any } = {}
	for _, d in heli:GetDescendants() do
		if d:IsA("SpotLight") or (d:IsA("Beam") and d.Name == "Shaft") then
			was[d] = d.Color
			d.Color = if d:IsA("SpotLight") then LASER else ColorSequence.new(LASER)
		end
	end
	task.delay(seconds + (if type(firing) == "number" then firing else 1.2) + 0.2, function()
		for d, color in was do
			if d.Parent then
				(d :: any).Color = color
			end
		end
	end)
	local disc = Instance.new("Part")
	disc.Name = "EnergyFx"
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.Shape = Enum.PartType.Cylinder
	disc.Material = Enum.Material.Neon
	disc.Color = LASER
	disc.Transparency = 0.7
	disc.Size = Vector3.new(0.1, near * 5, near * 5)
	disc.CFrame = CFrame.new(mark + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	disc.Parent = workspace
	Debris:AddItem(disc, seconds + 0.2)
	local steady = TweenInfo.new(seconds, Enum.EasingStyle.Linear)
	TweenService:Create(disc, steady, { Size = Vector3.new(0.1, near * 2, near * 2), Transparency = 0.15 }):Play()
	local glow = Instance.new("PointLight")
	glow.Color = LASER
	glow.Brightness = 3
	glow.Range = near * 5
	glow.Shadows = false
	glow.Parent = at
	TweenService:Create(glow, steady, { Brightness = 12 }):Play()
	if Audio then
		local s = Audio.playAt("TeslaHum", mark, { Volume = 0.6, PlaybackSpeed = 1.5, RollOffMaxDistance = 150 })
		if s then
			TweenService:Create(s, steady, { PlaybackSpeed = 4.4 }):Play()
			Debris:AddItem(s, seconds + 0.1)
		end
	end
end

-- One of the gunship's bolts, from its pod to where it ended.
local function gunBolt(from: any, to: any, hit: any)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	local h = host(to, 0.6)
	local a, b = pin(h, from), pin(h, to)
	ribbon(h, a, b, Color3.fromRGB(255, 110, 96), 0.2, 0.2, 0).Brightness = 1.6
	ribbon(h, a, b, LASER, 0.9, 0.9, 0.55).Brightness = 1.2
	local flash = Instance.new("PointLight")
	flash.Color = LASER
	flash.Brightness = 7
	flash.Range = if hit then 20 else 13
	flash.Shadows = false
	flash.Parent = b
	sparks(h, to + Vector3.new(0, 0.3, 0), if hit then 18 else 8, LASER)
	task.delay(0.1, function()
		for _, d in h:GetDescendants() do
			if d:IsA("Beam") or d:IsA("PointLight") then
				d:Destroy()
			end
		end
	end)
	if Audio then
		Audio.playAt("TeslaCrack", to, {
			Volume = if hit then 0.8 else 0.5,
			PlaybackSpeed = rng:NextNumber(2.5, 3),
			PlaybackRegionsEnabled = true,
			PlaybackRegion = NumberRange.new(0, 0.3),
			RollOffMaxDistance = 220,
		})
	end
end

-- The lance's strike: a short arc from its head to `to`.
local function zap(from: any, to: any, hit: any)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	local h = host(from, 0.5)
	run(h, from, to, 0.9, 0.1, true)
	run(h, from, to, 1.2, 0.05, false)
	local flash = Instance.new("PointLight")
	flash.Color = ARC_GLOW
	flash.Brightness = 6
	flash.Range = 16
	flash.Shadows = false
	flash.Parent = h
	if hit then
		sparks(h, to, 14)
	end
	task.delay(0.12, function()
		for _, d in h:GetDescendants() do
			if d:IsA("Beam") or d:IsA("PointLight") then
				d:Destroy()
			end
		end
	end)
	if Audio then
		Audio.playAt("TeslaCrack", from, {
			Volume = if hit then 0.9 else 0.5,
			PlaybackSpeed = rng:NextNumber(1.9, 2.3),
			RollOffMaxDistance = 160,
		})
	end
end

-- A Prism officer's field, shown for `seconds`: the shell, and the ripple toward `from`.
local function field(officer: any, from: any, seconds: any)
	if typeof(officer) ~= "Instance" or type(seconds) ~= "number" then
		return
	end
	local root = officer:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local function ride(p: Part, cf: CFrame)
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = cf
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
		p.Parent = workspace
	end
	local shell = Instance.new("Part")
	shell.Name = "EnergyField"
	shell.Shape = Enum.PartType.Ball
	shell.Material = Enum.Material.ForceField
	shell.Color = FIELD
	shell.Size = Vector3.one * 8.6
	shell.Transparency = 0
	ride(shell, root.CFrame)
	TweenService:Create(shell, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
	}):Play()
	Debris:AddItem(shell, seconds + 0.05)
	-- (The ripple: a ring that opens on the shell where it was struck, and a flash there.)
	local way = if typeof(from) == "Vector3" then from - root.Position else root.CFrame.LookVector
	way = if way.Magnitude > 0.5 then way.Unit else root.CFrame.LookVector
	local at = root.Position + way * 4.1
	for i = 1, 2 do
		local ring = Instance.new("Part")
		ring.Name = "EnergyFieldRipple"
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.ForceField
		ring.Color = FIELD_RIM
		ring.Size = Vector3.new(0.08, 0.6, 0.6)
		ring.Transparency = -0.5
		-- (A cylinder's axis is its X: laid along the way out from him.)
		ride(ring, CFrame.lookAt(at, at + way) * CFrame.Angles(0, math.rad(90), 0))
		TweenService:Create(
			ring,
			TweenInfo.new(0.35 + 0.2 * i, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(0.08, 2.6 + 2.4 * i, 2.6 + 2.4 * i), Transparency = 1 }
		):Play()
		Debris:AddItem(ring, 0.8)
	end
	local h = host(at, 0.6)
	local flash = Instance.new("PointLight")
	flash.Color = FIELD_RIM
	flash.Brightness = 5
	flash.Range = 14
	flash.Shadows = false
	flash.Parent = h
	TweenService:Create(flash, TweenInfo.new(0.4), { Brightness = 0 }):Play()
	dot(h, at, FIELD_RIM, 10, 0.4)
	if Audio then
		Audio.playAt(
			"CareerClank",
			at,
			{ Volume = 0.3, PlaybackSpeed = rng:NextNumber(2.2, 2.6), RollOffMaxDistance = 90 }
		)
		Audio.playAt("TeslaHum", at, { Volume = 0.3, PlaybackSpeed = 3.2, RollOffMaxDistance = 90, FadeAfter = 0.4 })
	end
end

-- (The arsenal's plasma bomb launcher, client Career/Arsenal: a player's charge is drawn by the
-- same two, handed a stand-in for the officer.)
Energy.charge = charge
Energy.aimEnd = aimEnd

-- Init ------------------------------------------------------------------------------------------------

function Energy.init(ctx)
	Audio = ctx.Audio
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any, e: any, f: any)
		if kind ~= "CareerEnergy" then
			return
		end
		if what == "prism" and f == true and Trails.On and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
			-- (client/Trails' GUN_TRAILS. `f`: a player's prism laser, server Career/Arsenal's. Its
			-- beam's line and each ray's hang after their flash.)
			Trails.shot(a, b, PRISM, 0.6)
			if type(c) == "table" then
				for i, to in c do
					if i > 8 or typeof(to) ~= "Vector3" then
						break
					end
					Trails.shot(b, to, PRISM, 0.6)
				end
			end
		end
		local ok, err = pcall(function()
			if what == "arc" then
				arc(a, b, c)
			elseif what == "charge" then
				charge(a, b, c)
			elseif what == "stun" then
				stun(a)
			elseif what == "shock" then
				shock(a, b)
			elseif what == "plasma" then
				plasma(a, b)
			elseif what == "bomb" then
				bomb(a, b)
			elseif what == "alight" then
				alightFx(a, b)
			elseif what == "aim" then
				aimLine(a, b, c, d)
			elseif what == "aimEnd" then
				aimEnd(a)
			elseif what == "prism" then
				prism(a, b, c, d, e)
			elseif what == "shot" then
				shot(a, b, c, d, e, f)
			elseif what == "shotEnd" then
				shotEnd(a, b)
			elseif what == "burst" then
				burst(a, b, c)
			elseif what == "flare" then
				flare(a, b, c)
			elseif what == "zap" then
				zap(a, b, c)
			elseif what == "gunTell" then
				gunTell(a, b, c, d, e)
			elseif what == "gunBolt" then
				gunBolt(a, b, c)
			elseif what == "field" then
				field(a, b, c)
			end
		end)
		if not ok then
			warn("[Career Energy]", what, err)
		end
	end)
end

return Energy
