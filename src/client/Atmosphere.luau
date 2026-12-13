-- Client-side atmosphere and light behaviour (purely local, nothing here replicates).
--
--   • Per-area grading: cold moonlit woods, a sickly green-grey school interior with thicker
--     fog (a touch warmer once the power is back), and a warm campfire lobby. Areas blend
--     smoothly and snap on teleports. The grade lives in its own "AreaGrade" colour
--     correction stacked on the project's one; fog/ambient are offsets from the values the
--     place starts with.
--   • Low drifting ground fog and dust motes on an anchored rig under the camera. The dust is
--     additive and fully lit-by-scene, so it only shows where light hits it (flashlight beams,
--     moon shafts).
--   • "Night eyes": a faint, cool, shadowless glow around the player in grades that set `eyes`,
--     so unlit ground and trunks nearby stay very slightly visible and fade to black with
--     distance (a flat ambient lit the far treeline as much as your feet).
--   • Now and then a lightning flash over the woods, followed by a thunder clap (Sounds.Thunder).
--   • Tag-driven lights: "FlameLight" flicker, "EmergencyLight" breathing / dying batteries,
--     "Blinker" hazard lights, the "BuzzLight" sodium lamp, "PoweredLight" glows that come on
--     with the generator, and school fixtures' "Fill" light (+ legacy "GlowCone") mirroring their
--     SurfaceLight (so the server-side power logic stays the single source of truth).
--   • Nudges the moon to ~32° above the northern (+Z) horizon so the school's faked window
--     shafts agree with the real moonlight. Skipped if the engine's moon doesn't respond.
--
-- init() never yields; anything that has to wait runs in its own thread.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Areas = require(script.Parent.Areas)

local Atmosphere = {}

local LOBBY_CENTER = Vector3.new(0, 0, 1600)
local LOBBY_RADIUS = 240
local MOON_ELEVATION = 32 -- degrees; matches the school's faked moon shafts
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
-- Night eyes: two stacked point lights over the head (a local light is flat to ~0.75 of its
-- range, then fades), so the glow steps down twice; the ground also dims with distance as
-- the light grazes it. Studio-tuned in the camp with the lobby's ambient: grass at your feet
-- ~sRGB 8, trunks readable to ~30 studs, black past ~40.
local EYES_LAYERS = { { 0.5, 18 }, { 0.35, 40 } } -- { brightness at eyes = 1, range }
local EYES_LIFT = 3 -- studs above the head
local EYES_COLOR = Color3.fromRGB(170, 186, 224)

local function inSchool(p: Vector3): boolean
	return p.X > -120 and p.X < 120 and p.Z > -72 and p.Z < 72 and p.Y < 16
end

local function inLobby(p: Vector3): boolean
	return Vector2.new(p.X - LOBBY_CENTER.X, p.Z - LOBBY_CENTER.Z).Magnitude < LOBBY_RADIUS
end

-- Grades ------------------------------------------------------------------------------------

type Grade = {
	tint: Color3,
	saturation: number,
	contrast: number,
	brightness: number,
	density: number, -- added to the base Atmosphere.Density
	haze: number, -- added to the base Atmosphere.Haze
	fog: Color3, -- Atmosphere.Color
	decay: Color3, -- Atmosphere.Decay
	ambient: number, -- multiplier on the base Lighting.Ambient
	outdoor: Vector3, -- per-channel (RGB) multiplier on the base Lighting.OutdoorAmbient
	exposure: number, -- added to the base ExposureCompensation
	bloom: number, -- multiplier on the base bloom intensity
	dof: number, -- DepthOfField.FarIntensity
	fogRate: number,
	dustRate: number,
	-- Multiplier on the place's own ColorCorrection contrast (default 1). That base contrast
	-- crushes everything below ~sRGB 20 to pure black, which suits the nights but not a camp
	-- whose woods should read as "very dark", not void.
	baseContrast: number?,
	-- Strength of the night-eyes glow around the player (default 0: off).
	eyes: number?,
}

local GRADES: { [string]: Grade } = {
	Woods = {
		tint = Color3.new(0.86, 0.93, 1),
		saturation = -0.04,
		contrast = 0.05,
		brightness = 0,
		density = 0,
		haze = 0,
		fog = Color3.new(0.16, 0.19, 0.25),
		decay = Color3.new(0.07, 0.085, 0.12),
		ambient = 1,
		outdoor = Vector3.new(0.92, 1, 1.1),
		exposure = 0,
		bloom = 1,
		dof = 0.1,
		fogRate = 14,
		dustRate = 5,
		-- Unlit forest: nearby trunks just readable without the torch, black past ~30 studs
		-- (Studio-tuned with the torch off; the torch still does all the real seeing). Most
		-- of the base contrast goes so those faint values aren't crushed to pure black.
		eyes = 0.85,
		baseContrast = 0.3,
	},
	School = {
		-- Neutral, slightly cool moonlit dark. (It used to be tinted green, which turned the
		-- warm plaster a sickly olive.)
		tint = Color3.new(0.92, 0.95, 1),
		saturation = -0.15,
		contrast = 0.1,
		brightness = -0.01,
		-- Studio-tested: the base fog (0.42 / 1.7) indoors swallowed the flashlight beam past
		-- ~8 studs; ~0.30 / 0.4 keeps the murk but lets the beam reveal the corridor.
		density = -0.12,
		haze = -1.3,
		fog = Color3.new(0.085, 0.09, 0.105),
		decay = Color3.new(0.04, 0.045, 0.055),
		ambient = 1,
		outdoor = Vector3.new(0.8, 0.84, 0.9),
		exposure = -0.05,
		bloom = 1.1,
		dof = 0,
		fogRate = 4,
		-- Dust is scene-lit: it only sparkles inside a light. Enough to catch the flashlight
		-- beam, not so much it reads as snow.
		dustRate = 14,
	},
	SchoolLit = {
		-- Tired fluorescent light: near-neutral, a touch warm, with enough ambient "bounce" that
		-- a lit room reads as lit (not a few hard spotlights in a black box).
		tint = Color3.new(1, 0.985, 0.955),
		saturation = -0.06,
		contrast = 0.06,
		brightness = 0,
		density = -0.14,
		haze = -1.2,
		fog = Color3.new(0.13, 0.13, 0.135),
		decay = Color3.new(0.06, 0.06, 0.06),
		ambient = 2.4,
		outdoor = Vector3.new(0.92, 0.94, 0.96),
		exposure = 0,
		bloom = 0.8,
		dof = 0,
		fogRate = 3,
		dustRate = 8,
	},
	Lobby = {
		-- Warm by the fire, but the woods around the camp aren't black: a thin, cool moonlit
		-- haze (the base fog hid everything past ~30 studs, and the treeline starts at ~60) and
		-- a blue moon fill. Under the canopy Roblox counts the ground as indoors, so it's the
		-- (indoor) `ambient` that lifts the woods floor; `outdoor` only reaches open sky.
		tint = Color3.new(1, 0.94, 0.86),
		saturation = 0.04,
		contrast = 0.04,
		brightness = 0.01,
		density = -0.22,
		haze = -0.9,
		fog = Color3.new(0.09, 0.1, 0.135),
		decay = Color3.new(0.05, 0.055, 0.075),
		-- Studio-measured: with the base contrast on, the woods floor stayed at a flat 0 even
		-- under 0.3 of ambient (dark terrain texture x the tonemapper's toe x contrast), so
		-- it's off here. A flat ~0.6 fill made the camp readable but lit the far treeline as
		-- much as your feet; now a low fill (~0.25) plus the night-eyes glow: very slightly
		-- visible nearby, darker with distance, black deep in the trees. The moon shafts
		-- (Map/Lobby) add the "here and there".
		ambient = 8,
		outdoor = Vector3.new(2.8, 2.8, 2.65),
		baseContrast = 0,
		eyes = 1,
		exposure = 0.05,
		bloom = 1.05,
		dof = 0.06,
		fogRate = 5,
		dustRate = 6,
	},
}
local GRADE_NAMES = { "Woods", "School", "SchoolLit", "Lobby" }

-- Shared state ------------------------------------------------------------------------------

local gameState: Instance? = nil
local function powerOn(): boolean
	if not gameState then
		gameState = ReplicatedStorage:FindFirstChild("GameState")
	end
	return gameState ~= nil and gameState:GetAttribute("PowerOn") == true
end
-- Night 1's rain (client Rain) brings the storm closer: strikes come more often.
local function raining(): boolean
	return gameState ~= nil and (tonumber(gameState:GetAttribute("Rain")) or 0) > 0
end

local audio: any = nil
local function playThunder()
	if audio == nil then
		local module = script.Parent and script.Parent:FindFirstChild("Audio")
		local ok, result = pcall(function()
			return require(module :: any)
		end)
		audio = if ok and result then result else false
	end
	if audio then
		pcall(audio.play, "Thunder", { Volume = 0.5 + math.random() * 0.4 })
	end
end

local function near(a: number, b: number, eps: number): boolean
	return math.abs(a - b) <= eps
end

-- Writes only when *our* target moves (not whenever the live value differs), so another
-- system nudging the same property isn't stomped every frame while the grade is settled.
local written: { [Instance]: { [string]: any } } = setmetatable({}, { __mode = "k" }) :: any

local function lastWritten(inst: Instance, prop: string): any
	local t = written[inst]
	return t and t[prop]
end

local function remember(inst: Instance, prop: string, value: any)
	local t = written[inst]
	if not t then
		t = {}
		written[inst] = t
	end
	t[prop] = value
	local target: any = inst
	target[prop] = value
end

local function setNumber(inst: Instance, prop: string, value: number, eps: number?)
	local last = lastWritten(inst, prop)
	if typeof(last) ~= "number" or not near(last, value, eps or 1e-3) then
		remember(inst, prop, value)
	end
end

local function setColor(inst: Instance, prop: string, value: Color3)
	local last = lastWritten(inst, prop)
	if
		typeof(last) ~= "Color3"
		or not (near(last.R, value.R, 2e-3) and near(last.G, value.G, 2e-3) and near(last.B, value.B, 2e-3))
	then
		remember(inst, prop, value)
	end
end

local function scale(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

local function mul(a: Color3, r: number, g: number, b: number): Color3
	return Color3.new(math.min(1, a.R * r), math.min(1, a.G * g), math.min(1, a.B * b))
end

local function add(a: Color3, b: Color3): Color3
	return Color3.new(a.R + b.R, a.G + b.G, a.B + b.B)
end

-- Moon calibration ---------------------------------------------------------------------------

local function calibrateMoon()
	local ok = pcall(function()
		return Lighting:GetMoonDirection(), Lighting:GetSunDirection()
	end)
	if not ok then
		return
	end
	local origClock, origLat = Lighting.ClockTime, Lighting.GeographicLatitude
	local target = Vector3.new(0, math.sin(math.rad(MOON_ELEVATION)), math.cos(math.rad(MOON_ELEVATION)))
	local function score(clock: number, lat: number): number
		Lighting.ClockTime = clock
		Lighting.GeographicLatitude = lat
		local moon, sun = Lighting:GetMoonDirection(), Lighting:GetSunDirection()
		if sun.Y > -0.3 or moon.Y < 0.2 then
			return math.huge
		end
		return math.deg(math.acos(math.clamp(moon.Unit:Dot(target), -1, 1)))
	end
	-- Does the moon actually follow these properties (synchronously)?
	Lighting.ClockTime = 0
	local a = Lighting:GetMoonDirection()
	Lighting.ClockTime = 6
	local b = Lighting:GetMoonDirection()
	if (a - b).Magnitude < 1e-3 then
		Lighting.ClockTime, Lighting.GeographicLatitude = origClock, origLat
		return
	end
	-- All in one go (no yields), so no odd sky ever renders mid-search.
	local current = score(origClock, origLat)
	local best, bestClock, bestLat = math.huge, origClock, origLat
	for lat = -60, 60, 5 do
		for step = 0, 95 do
			local clock = step * 0.25
			local s = score(clock, lat)
			if s < best then
				best, bestClock, bestLat = s, clock, lat
			end
		end
	end
	local coarseClock, coarseLat = bestClock, bestLat
	for dl = -5, 5 do
		for dc = -6, 6 do
			local lat = math.clamp(coarseLat + dl, -66, 66)
			local clock = (coarseClock + dc * 0.05) % 24
			local s = score(clock, lat)
			if s < best then
				best, bestClock, bestLat = s, clock, lat
			end
		end
	end
	if best < 12 and best < current - 2 then
		Lighting.ClockTime, Lighting.GeographicLatitude = bestClock, bestLat
	else
		Lighting.ClockTime, Lighting.GeographicLatitude = origClock, origLat
	end
end

-- Particle rig ------------------------------------------------------------------------------

local function seq(points: { { number } }): NumberSequence
	local kps = {}
	for _, p in points do
		table.insert(kps, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(kps)
end

local function rigPart(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	return p
end

local function makeFog(): (Part, ParticleEmitter)
	local part = rigPart("AtmosphereFog", Vector3.new(110, 3, 110))
	local e = Instance.new("ParticleEmitter")
	e.Name = "GroundFog"
	e.Texture = SMOKE
	e.Rate = 0
	e.Lifetime = NumberRange.new(10, 16)
	e.Speed = NumberRange.new(0.3, 1.1)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0.12, 0, 0.06)
	e.Drag = 0.2
	e.Size = seq({ { 0, 6 }, { 0.5, 12 }, { 1, 15 } })
	e.Transparency = seq({ { 0, 1 }, { 0.25, 0.9 }, { 0.75, 0.92 }, { 1, 1 } })
	e.Color = ColorSequence.new(Color3.fromRGB(150, 160, 176))
	e.LightInfluence = 0.7
	e.LightEmission = 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-6, 6)
	e.LockedToPart = false
	e.Parent = part
	return part, e
end

local function makeDust(): (Part, ParticleEmitter)
	local part = rigPart("AtmosphereDust", Vector3.new(44, 20, 44))
	local e = Instance.new("ParticleEmitter")
	e.Name = "Dust"
	e.Texture = SPARKLE
	e.Rate = 0
	e.Lifetime = NumberRange.new(8, 14)
	e.Speed = NumberRange.new(0.05, 0.25)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0.05, -0.015, 0.03)
	e.Size = seq({ { 0, 0.07 }, { 0.5, 0.13 }, { 1, 0.06 } })
	e.Transparency = seq({ { 0, 1 }, { 0.15, 0.2 }, { 0.85, 0.3 }, { 1, 1 } })
	e.Color = ColorSequence.new(Color3.fromRGB(255, 244, 222))
	-- Additive and fully scene-lit: invisible in the dark, sparkling in a beam.
	e.LightInfluence = 1
	e.LightEmission = 1
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.LockedToPart = false
	e.Parent = part
	return part, e
end

-- Lightning envelope: a bright strike, a flicker, then a rolling afterglow.
local PULSES = { { 0, 1, 0.08 }, { 0.18, 0.55, 0.06 }, { 0.42, 0.85, 0.16 }, { 0.75, 0.3, 0.25 } }
local function lightningLevel(age: number): number
	local v = 0
	for _, p in PULSES do
		if age >= p[1] then
			v += p[2] * math.exp(-(age - p[1]) / p[3])
		end
	end
	return math.min(v, 1.2)
end

-- Tagged light behaviours ---------------------------------------------------------------------

type Flame = { base: number, color: Color3, amp: number, seed: number, range: number }
type Emergency = { base: number, seed: number, dying: boolean, nextDrop: number, dropUntil: number }
type Blinker = { material: Enum.Material, phase: number, on: boolean }
type Buzz = { material: Enum.Material, on: boolean, nextT: number, burst: number }
type Fixture = { surface: any, fill: any, cone: any, conn: RBXScriptConnection? }

local function watch(tag: string, onAdd: (Instance) -> (), onRemove: (Instance) -> ())
	for _, inst in CollectionService:GetTagged(tag) do
		onAdd(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(onAdd)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(onRemove)
end

local function lightOf(part: Instance, className: string): any
	return part:FindFirstChildOfClass(className)
end

-- Lightning on demand (outdoor grades with `lightning` only): `power` 0-1 scales the flash.
local external = { at = -math.huge, power = 1 }
function Atmosphere.strike(power: number?)
	external.at = os.clock()
	external.power = math.clamp(power or 1, 0, 1)
end

-- A gust guttering the flames within `radius` of `at` (client LobbyOmens): `k` is the share of
-- their brightness left, 1 = untouched. The caller eases it back to 1.
local gust = { at = Vector3.zero, radius = 0, k = 1 }
function Atmosphere.gutter(at: Vector3, radius: number, k: number)
	gust.at, gust.radius, gust.k = at, radius, math.clamp(k, 0, 1)
end

function Atmosphere.init()
	local camera = workspace.CurrentCamera

	-- Base values to grade from (whatever the place shipped with).
	local base = {
		ambient = Lighting.Ambient,
		outdoor = Lighting.OutdoorAmbient,
		exposure = Lighting.ExposureCompensation,
	}
	local baseCC: ColorCorrectionEffect? = nil
	for _, c in Lighting:GetChildren() do
		if c:IsA("ColorCorrectionEffect") and c.Name == "ColorCorrection" then
			baseCC = c
		end
	end
	local baseCCContrast = if baseCC then baseCC.Contrast else 0
	local atmo: Atmosphere? = Lighting:FindFirstChildOfClass("Atmosphere")
	local bloom: BloomEffect? = Lighting:FindFirstChildOfClass("BloomEffect")
	local dof: DepthOfFieldEffect? = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	local atmoBase = { density = 0.42, haze = 1.7 }
	local bloomBase = 0.8
	local function captureAtmo()
		if atmo then
			atmoBase.density = atmo.Density
			atmoBase.haze = atmo.Haze
		end
	end
	captureAtmo()
	if bloom then
		bloomBase = bloom.Intensity
	end
	local started = os.clock()

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "AreaGrade"
	grade.Parent = Lighting

	local eyesPart = Instance.new("Part")
	eyesPart.Name = "NightEyes"
	eyesPart.Anchored = true
	eyesPart.CanCollide = false
	eyesPart.CanQuery = false
	eyesPart.CanTouch = false
	eyesPart.CastShadow = false
	eyesPart.Transparency = 1
	eyesPart.Size = Vector3.one * 0.2
	eyesPart.Parent = camera
	local eyesLights: { PointLight } = {}
	for _, layer in EYES_LAYERS do
		local l = Instance.new("PointLight")
		l.Range = layer[2]
		l.Brightness = 0
		l.Shadows = false
		l.Color = EYES_COLOR
		l.Enabled = false
		l.Parent = eyesPart
		table.insert(eyesLights, l)
	end

	pcall(function()
		if not workspace.Terrain:FindFirstChildOfClass("Clouds") then
			local clouds = Instance.new("Clouds")
			clouds.Cover = 0.32
			clouds.Density = 0.22
			clouds.Color = Color3.fromRGB(30, 33, 40)
			clouds.Parent = workspace.Terrain
		end
	end)

	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		task.wait(0.5)
		local ok, err = pcall(calibrateMoon)
		if not ok then
			warn("[Atmosphere] moon calibration skipped:", err)
		end
	end)

	-- Particle rig under the camera (local only).
	local fogPart, fog = makeFog()
	local dustPart, dust = makeDust()
	local function parentRig()
		local cam = workspace.CurrentCamera
		if cam then
			camera = cam
			fogPart.Parent = cam
			dustPart.Parent = cam
		end
	end
	parentRig()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(parentRig)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	pcall(function()
		rayParams.RespectCanCollide = true
	end)
	local groundY = 0
	local nextRay = 0

	-- Grade weights (one-hot target, smoothed).
	local weights: { [string]: number } = { Woods = 1, School = 0, SchoolLit = 0, Lobby = 0 }
	-- Night maps add their own grades (client/Areas); missing fields fall back to Woods.
	Areas.onRegistered(function(area)
		if not area.grade then
			return
		end
		local g = table.clone(GRADES.Woods) :: any
		for k, v in area.grade do
			g[k] = v
		end
		GRADES[area.name] = g
		if not table.find(GRADE_NAMES, area.name) then
			table.insert(GRADE_NAMES, area.name)
			weights[area.name] = 0
		end
	end)
	local lastCam: Vector3? = nil

	-- Lightning.
	local nextStrike = os.clock() + 25 + math.random() * 40
	local strikeAt = -math.huge
	local strikePower = 1
	local seenExternal = external.at

	RunService.RenderStepped:Connect(function(dt)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local t = os.clock()
		local pos = cam.CFrame.Position

		-- Late-arriving or missing Lighting children.
		if not atmo then
			atmo = Lighting:FindFirstChildOfClass("Atmosphere")
			if atmo then
				captureAtmo()
			elseif t - started > 5 then
				local a = Instance.new("Atmosphere")
				a.Density = atmoBase.density
				a.Haze = atmoBase.haze
				a.Parent = Lighting
				atmo = a
			end
		end
		if not bloom then
			bloom = Lighting:FindFirstChildOfClass("BloomEffect")
			if bloom then
				bloomBase = bloom.Intensity
			end
		end
		if not dof then
			dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
		end

		-- Area weights.
		local target = "Woods"
		local area = Areas.at(pos)
		if area and area.grade and GRADES[area.name] then
			target = area.name
		elseif inLobby(pos) then
			target = "Lobby"
		elseif inSchool(pos) then
			target = if powerOn() then "SchoolLit" else "School"
		end
		local snap = lastCam == nil or (pos - (lastCam :: Vector3)).Magnitude > 200
		lastCam = pos
		local k = if snap then 1 else 1 - math.exp(-dt * 2.2)
		for _, name in GRADE_NAMES do
			local goal = if name == target then 1 else 0
			weights[name] += (goal - weights[name]) * k
		end

		-- Blend.
		local tr, tg, tb = 0, 0, 0
		local sat, con, bri, dens, haze, amb, expo, blm, df, fogRate, dustRate = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
		local fr, fg, fb, dr, dg, db, orr, og, ob = 0, 0, 0, 0, 0, 0, 0, 0, 0
		local baseCon, totalW, eyes = 0, 0, 0
		for _, name in GRADE_NAMES do
			local w = weights[name]
			if w > 1e-4 then
				local g = GRADES[name]
				tr += g.tint.R * w
				tg += g.tint.G * w
				tb += g.tint.B * w
				sat += g.saturation * w
				con += g.contrast * w
				bri += g.brightness * w
				dens += g.density * w
				haze += g.haze * w
				fr += g.fog.R * w
				fg += g.fog.G * w
				fb += g.fog.B * w
				dr += g.decay.R * w
				dg += g.decay.G * w
				db += g.decay.B * w
				amb += g.ambient * w
				orr += g.outdoor.X * w
				og += g.outdoor.Y * w
				ob += g.outdoor.Z * w
				expo += g.exposure * w
				blm += g.bloom * w
				df += g.dof * w
				fogRate += g.fogRate * w
				dustRate += g.dustRate * w
				baseCon += (g.baseContrast or 1) * w
				eyes += (g.eyes or 0) * w
				totalW += w
			end
		end

		-- Lightning over the woods only (and night areas whose grade sets `lightning = true`).
		local woodsW = weights.Woods
		for name, w in weights do
			if name ~= "Woods" and (GRADES[name] :: any).lightning then
				woodsW += w
			end
		end
		if t > nextStrike then
			nextStrike = t + (if raining() then 20 + math.random() * 30 else 35 + math.random() * 60)
			if woodsW > 0.7 then
				strikeAt, strikePower = t, 1
				task.delay(1.2 + math.random() * 3, playThunder)
			end
		end
		-- A strike asked for by a night (its own storm, a cutscene cut): no thunder here, the
		-- night plays its own.
		if external.at ~= seenExternal then
			seenExternal = external.at
			strikeAt, strikePower = external.at, external.power
			nextStrike = math.max(nextStrike, t + 20)
		end
		local flash = 0
		if t - strikeAt < 2.5 then
			flash = lightningLevel(t - strikeAt) * woodsW * strikePower
		end

		setColor(grade, "TintColor", Color3.new(tr, tg, tb))
		setNumber(grade, "Saturation", sat)
		setNumber(grade, "Contrast", con)
		-- Night eyes follow the head (not the camera, so a third-person camera doesn't light
		-- the character from behind).
		if eyesPart.Parent ~= cam then
			eyesPart.Parent = cam
		end
		local me = Players.LocalPlayer.Character
		local head = me and me:FindFirstChild("Head")
		local eyesAt = if head and head:IsA("BasePart") then head.Position else pos
		eyesPart.CFrame = CFrame.new(eyesAt + Vector3.new(0, EYES_LIFT, 0))
		for i, l in eyesLights do
			local b = EYES_LAYERS[i][1] * eyes
			if b > 0.005 then
				setNumber(l, "Brightness", b)
				l.Enabled = true
			elseif l.Enabled then
				l.Enabled = false
			end
		end
		if baseCC then
			-- (Weights can sum to < 1 mid-blend into "no area"; the remainder keeps the base.)
			setNumber(baseCC, "Contrast", baseCCContrast * (baseCon + math.max(0, 1 - totalW)))
		end
		setNumber(grade, "Brightness", bri + flash * 0.04)
		setColor(Lighting, "Ambient", scale(base.ambient, amb))
		setColor(
			Lighting,
			"OutdoorAmbient",
			add(mul(base.outdoor, orr, og, ob), Color3.new(0.3 * flash, 0.34 * flash, 0.42 * flash))
		)
		setNumber(Lighting, "ExposureCompensation", base.exposure + expo + flash * 0.45)
		if atmo then
			setNumber(atmo, "Density", math.clamp(atmoBase.density + dens, 0, 1))
			setNumber(atmo, "Haze", math.max(0, atmoBase.haze + haze))
			setColor(atmo, "Color", Color3.new(fr, fg, fb):Lerp(Color3.new(0.5, 0.56, 0.68), math.min(1, flash * 0.6)))
			setColor(atmo, "Decay", Color3.new(dr, dg, db))
		end
		if bloom then
			setNumber(bloom, "Intensity", bloomBase * blm)
		end
		if dof then
			setNumber(dof, "FarIntensity", df)
		end

		-- Particle rig follows the camera; fog hugs the ground below it.
		if t > nextRay then
			nextRay = t + 0.25
			local char = Players.LocalPlayer and Players.LocalPlayer.Character
			rayParams.FilterDescendantsInstances = if char then { cam, char } else { cam }
			local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -80, 0), rayParams)
			groundY = if hit then hit.Position.Y else pos.Y - 5
		end
		if fogPart.Parent ~= cam then
			parentRig()
		end
		fogPart.CFrame = CFrame.new(pos.X, groundY + 1.6, pos.Z)
		dustPart.CFrame = CFrame.new(pos)
		setNumber(fog, "Rate", fogRate, 0.25)
		setNumber(dust, "Rate", dustRate, 0.25)
	end)

	-- Light behaviours ------------------------------------------------------------------------

	local flames: { [Light]: Flame } = {}
	watch("FlameLight", function(inst)
		if inst:IsA("Light") then
			local amp = inst:GetAttribute("Flicker")
			flames[inst] = {
				base = inst.Brightness,
				color = inst.Color,
				amp = if typeof(amp) == "number" then amp else 0.15,
				seed = math.random() * 100,
				range = inst.Range,
			}
		end
	end, function(inst)
		flames[inst :: any] = nil
	end)

	local emergencies: { [Light]: Emergency } = {}
	watch("EmergencyLight", function(inst)
		if inst:IsA("Light") then
			emergencies[inst] = {
				base = inst.Brightness,
				seed = math.random() * 100,
				dying = math.random() < 0.15,
				nextDrop = os.clock() + 8 + math.random() * 20,
				dropUntil = 0,
			}
		end
	end, function(inst)
		emergencies[inst :: any] = nil
	end)

	local blinkers: { [BasePart]: Blinker } = {}
	watch("Blinker", function(inst)
		if inst:IsA("BasePart") then
			-- Lights on the same vehicle share a phase (or name one: the wagon's lamps sit in
			-- different sub-models).
			local root = inst:FindFirstAncestorOfClass("Model")
			local key = if root then #root:GetFullName() else 0
			local phase = inst:GetAttribute("BlinkPhase")
			blinkers[inst] = {
				material = inst.Material,
				phase = if typeof(phase) == "number" then phase else (key % 7) * 0.13,
				on = true,
			}
		end
	end, function(inst)
		blinkers[inst :: any] = nil
	end)

	local buzzers: { [BasePart]: Buzz } = {}
	watch("BuzzLight", function(inst)
		if inst:IsA("BasePart") then
			buzzers[inst] = { material = inst.Material, on = true, nextT = os.clock() + 3, burst = 0 }
		end
	end, function(inst)
		buzzers[inst :: any] = nil
	end)

	local powered: { [Light]: boolean } = {}
	watch("PoweredLight", function(inst)
		if inst:IsA("Light") then
			powered[inst] = true
			inst.Enabled = powerOn()
		end
	end, function(inst)
		powered[inst :: any] = nil
	end)

	-- School fixtures: mirror the SurfaceLight's state onto the Fill light + GlowCone.
	local fixtures: { [BasePart]: Fixture } = {}
	local function syncFixture(part: BasePart, f: Fixture)
		if not f.surface then
			f.surface = lightOf(part, "SurfaceLight")
		end
		if not f.fill then
			local fill = part:FindFirstChild("Fill")
			f.fill = if fill and fill:IsA("Light") then fill else nil
		end
		if not f.cone then
			local cone = part:FindFirstChild("GlowCone")
			f.cone = if cone and cone:IsA("Beam") then cone else nil
		end
		local s = f.surface
		if s and not f.conn then
			f.conn = s:GetPropertyChangedSignal("Enabled"):Connect(function()
				syncFixture(part, f)
			end)
		end
		local on = s ~= nil and s.Enabled == true
		if f.fill and f.fill.Enabled ~= on then
			f.fill.Enabled = on
		end
		if f.cone and f.cone.Enabled ~= on then
			f.cone.Enabled = on
		end
	end
	watch(Config.Tags.SchoolLight, function(inst)
		if inst:IsA("BasePart") then
			local f: Fixture = { surface = nil, fill = nil, cone = nil, conn = nil }
			fixtures[inst] = f
			syncFixture(inst, f)
		end
	end, function(inst)
		local f = fixtures[inst :: any]
		if f and f.conn then
			f.conn:Disconnect()
		end
		fixtures[inst :: any] = nil
	end)

	local acc, slow = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1 / 30 then
			return
		end
		acc = 0
		local t = os.clock()
		local camPos = if camera then camera.CFrame.Position else Vector3.zero
		local isPowered = powerOn()

		for light, f in flames do
			local holder = light.Parent
			if holder and (not holder:IsA("BasePart") or (holder.Position - camPos).Magnitude < 260) then
				-- A slow, breathing flicker: fast, deep swings (the old 13 Hz, up to +/-80%) read
				-- as a strobe and were distracting, so the depth is capped and the rate is low.
				local amp = math.min(f.amp, 0.4) * 0.7
				local n = math.noise(t * 2.6, f.seed) * 0.8 + math.noise(t * 6.5, f.seed + 9.7) * 0.2
				n = math.clamp(n * 1.6, -1, 1)
				local g = 1
				if gust.k < 1 and holder:IsA("BasePart") and (holder.Position - gust.at).Magnitude < gust.radius then
					g = gust.k
				end
				light.Brightness = f.base * (1 + amp * n) * g
				light.Color = f.color:Lerp(Color3.fromRGB(255, 118, 48), math.max(math.max(0, -n) * amp, 1 - g))
				if not light.Shadows then
					light.Range = f.range * (1 + amp * 0.15 * n) * (0.55 + 0.45 * g)
				end
			end
		end

		for light, e in emergencies do
			local level = 0.84 + 0.16 * math.sin(t * 1.1 + e.seed)
			if e.dying then
				if t > e.nextDrop then
					e.dropUntil = t + 0.08 + math.random() * 0.3
					e.nextDrop = t + 12 + math.random() * 25
				end
				if t < e.dropUntil then
					level = if math.random() < 0.5 then 0.08 else 0.45
				end
			end
			if isPowered then
				-- Mains back: the battery lamps drop to a faint standby glow instead of washing
				-- every lit room red.
				level *= 0.12
			end
			local b = e.base * level
			if math.abs(light.Brightness - b) > 0.005 then
				light.Brightness = b
			end
		end

		for part, b in blinkers do
			local on = ((t + b.phase) % 1.1) < 0.55
			if on ~= b.on then
				b.on = on
				part.Material = if on then b.material else Enum.Material.SmoothPlastic
				-- (A point light on the lamp, or a spot aimed out from it on a "Glow" attachment.)
				local light = part:FindFirstChildWhichIsA("Light", true)
				if light then
					light.Enabled = on
				end
			end
		end

		-- Sodium lamp: steady, then a stutter burst, occasionally a long blackout.
		for part, z in buzzers do
			if t >= z.nextT then
				if z.burst > 0 then
					z.burst -= 1
					z.on = not z.on
					z.nextT = t + 0.04 + math.random() * 0.12
					if z.burst == 0 then
						z.on = true
						z.nextT = t + 15 + math.random() * 20
					end
				elseif z.on then
					if math.random() < 0.85 then
						z.burst = math.random(3, 5)
						z.on = false
						z.nextT = t + 0.05
					else
						z.on = false
						z.nextT = t + 1 + math.random() * 2
					end
				else
					z.on = true
					z.nextT = t + 15 + math.random() * 20
				end
				part.Material = if z.on then z.material else Enum.Material.SmoothPlastic
				for _, child in part:GetChildren() do
					if child:IsA("Light") or child:IsA("Beam") then
						child.Enabled = z.on
					end
				end
			end
		end

		slow += 1 / 30
		if slow >= 1 then
			slow = 0
			for light in powered do
				if light.Enabled ~= isPowered then
					light.Enabled = isPowered
				end
			end
			for part, f in fixtures do
				syncFixture(part, f)
			end
		end
	end)
end

return Atmosphere
