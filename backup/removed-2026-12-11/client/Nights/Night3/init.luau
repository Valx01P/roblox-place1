-- ModuleScript → Client.Nights.Night3
-- Night 3, Blackwick Isle, client side (contract: docs/NIGHTS.md):
--   • area grades: the cult basement in red-orange candlelight, the temple cold and dusty with
--     the storm showing through its roof, the island black, wet and lit by lightning
--   • sound beds per area (the crypt's drone; temple wind and muffled rain; rain, storm wind,
--     surf and the jungle outside) plus whispers, rattling bones, a bell that shouldn't be
--     ringing, and thunder after every flash
--   • hazard effects (server: Hazards): grit trickling from a loose vault stone, the dust of it
--     landing, spray off a big wave
--   • the storm: rain around the camera (none under a roof), rain through the hole in the temple
--     roof, a heavy cloud cover over the moon, rough water
--   • the candle circles: they gutter before they die, smoke when snuffed, and a small HUD tally
--     of how many are still lit (the darker it gets, the faster it is)
--   • the Unlit's rise, blinks and snuffing; its body animation lives in Demon.luau
--   • the living Choir's hymn and their calls, the temple rats' squeaks (Cultists.luau)

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Night3)
local NightReady = require(script.Parent.Parent.NightReady)
local Demon = require(script.Demon)
local Husks = require(script.Husks)
local Cultists = require(script.Cultists)
local Atmosphere = require(script.Parent.Parent.Atmosphere)

local Night = {}

local player = Players.LocalPlayer
local Layout = Shared.Layout
local gs = Net.gameState()
local ctx: any
local Audio: any

local function inBox(p: Vector3, b): boolean
	return p.X > b.min.X and p.X < b.max.X and p.Y > b.min.Y and p.Y < b.max.Y and p.Z > b.min.Z and p.Z < b.max.Z
end

local function inBasement(p: Vector3): boolean
	return inBox(p, Layout.Crypt) or inBox(p, Layout.Chamber) or inBox(p, Layout.Stair)
end

local function inTemple(p: Vector3): boolean
	return inBox(p, Layout.Temple) and not inBasement(p)
end

local function inIsle(p: Vector3): boolean
	return inBox(p, Layout.Isle)
end

local function camPos(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

local function zone(): string?
	local p = camPos()
	if not inIsle(p) then
		return nil
	end
	if inBox(p, Layout.Chamber) then
		return "Chamber"
	elseif inBasement(p) then
		return "Crypt"
	elseif inTemple(p) then
		return "Temple"
	end
	return "Island"
end

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

-- A client-only anchored part (lights and emitters ride these; never under Terrain).
local function anchor(name: string, at: Vector3, size: Vector3?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size or Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = CFrame.new(at)
	p.Parent = workspace
	return p
end

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local function puff(at: Vector3, color: Color3, n: number, size: number, speed: number?)
	local p = anchor("N3Puff", at)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SMOKE
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1.2, 2.4)
	e.Speed = NumberRange.new(speed or 2, (speed or 2) * 2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 1.5, 0)
	e.Drag = 2
	e.Rate = 0
	e.LightInfluence = 1
	e.Parent = p
	e:Emit(n)
	task.delay(3, function()
		p:Destroy()
	end)
end

-- Grades -----------------------------------------------------------------------------------------

local function registerAreas()
	local A = ctx.Areas
	A.register({
		name = "N3Chamber",
		contains = function(p)
			return inBox(p, Layout.Chamber)
		end,
		woods = 0,
		reverb = Enum.ReverbType.Cave,
		priority = 5,
		grade = {
			tint = Color3.new(1, 0.84, 0.72),
			saturation = 0.02,
			contrast = 0.2,
			brightness = -0.01,
			density = -0.14,
			haze = -1.2,
			fog = Color3.new(0.05, 0.018, 0.012),
			decay = Color3.new(0.03, 0.012, 0.008),
			ambient = 0.32,
			outdoor = Vector3.new(0.05, 0.035, 0.03),
			exposure = 0.12,
			bloom = 1.5,
			dof = 0,
			fogRate = 4,
			dustRate = 26,
		},
	})
	A.register({
		name = "N3Crypt",
		contains = inBasement,
		woods = 0,
		reverb = Enum.ReverbType.StoneCorridor,
		priority = 4,
		grade = {
			tint = Color3.new(1, 0.86, 0.76),
			saturation = -0.06,
			contrast = 0.18,
			brightness = -0.015,
			density = -0.12,
			haze = -1.2,
			fog = Color3.new(0.03, 0.015, 0.012),
			decay = Color3.new(0.02, 0.01, 0.008),
			ambient = 0.26,
			outdoor = Vector3.new(0.04, 0.03, 0.03),
			exposure = 0.08,
			bloom = 1.4,
			dof = 0,
			fogRate = 2,
			dustRate = 20,
		},
	})
	A.register({
		name = "N3Temple",
		contains = inTemple,
		woods = 0,
		reverb = Enum.ReverbType.Auditorium,
		priority = 3,
		grade = {
			tint = Color3.new(0.84, 0.9, 1),
			saturation = -0.22,
			contrast = 0.16,
			brightness = -0.01,
			-- Indoors: thin enough that a torch beam still reads down the hall (at the base 0.42
			-- the beam vanished a few studs out, as in the school before its grade).
			density = -0.11,
			haze = -1.1,
			fog = Color3.new(0.06, 0.07, 0.085),
			decay = Color3.new(0.03, 0.035, 0.045),
			ambient = 0.42,
			outdoor = Vector3.new(0.32, 0.38, 0.5),
			exposure = 0,
			bloom = 1.2,
			dof = 0.04,
			fogRate = 3,
			dustRate = 70,
			lightning = true,
		},
	})
	A.register({
		name = "N3Isle",
		contains = inIsle,
		woods = 0,
		reverb = Enum.ReverbType.Forest,
		priority = 2,
		grade = {
			tint = Color3.new(0.8, 0.88, 0.97),
			saturation = -0.28,
			contrast = 0.14,
			brightness = -0.02,
			density = 0.03,
			haze = 0.25,
			fog = Color3.new(0.085, 0.095, 0.115),
			decay = Color3.new(0.035, 0.045, 0.055),
			ambient = 0.7,
			outdoor = Vector3.new(0.36, 0.42, 0.55),
			exposure = -0.04,
			bloom = 1,
			dof = 0.14,
			fogRate = 9,
			dustRate = 0,
			lightning = true,
		},
	})
end

-- Sound ------------------------------------------------------------------------------------------

type Bed = { sound: Sound?, vols: { [string]: number }, cur: number, lfo: number? }
local beds: { Bed } = {}

local function bed(name: string, vols: { [string]: number }, speed: number?, lfo: number?)
	local s = Audio.loop(name, { Volume = 0, PlaybackSpeed = speed or 1 })
	table.insert(beds, { sound = s, vols = vols, cur = 0, lfo = lfo })
end

local function startBeds()
	bed("N3CryptDrone", { Chamber = 0.5, Crypt = 0.42, Temple = 0.08 }, 0.85)
	bed("N3TempleWind", { Temple = 0.4, Island = 0.12, Chamber = 0.04 }, 0.9)
	bed("N3Rain", { Island = 0.55 }, 1)
	bed("N3RainFar", { Temple = 0.4, Chamber = 0.03 }, 0.95)
	bed("N3StormWind", { Island = 0.42, Temple = 0.1 }, 0.9)
	bed("N3Jungle", { Island = 0.22 }, 0.85)
	bed("N3Surf", { Island = 0.3 }, 0.9)
end

local surfBed: Bed?

local function updateBeds(dt: number, z: string?, t: number)
	local here = gs:GetAttribute("Mode") == "Night3" or z ~= nil
	for _, b in beds do
		local target = if here and z then (b.vols[z] or 0) else 0
		if b == surfBed and z == "Island" then
			-- Louder toward the beaches.
			local c = Layout.IslandCenter
			local p = camPos()
			local d = Vector2.new(p.X - c.X, p.Z - c.Z).Magnitude / Layout.IslandRadius
			target = 0.08 + math.clamp((d - 0.55) / 0.4, 0, 1) * 0.6
		end
		if b.lfo then
			-- Comes and goes, like voices through stone.
			target *= 0.35 + 0.65 * math.clamp(math.noise(t * b.lfo, 3.3) + 0.5, 0, 1)
		end
		b.cur += (target - b.cur) * math.min(1, dt * 0.9)
		if b.sound then
			b.sound.Volume = b.cur
		end
	end
end

local nextWhisper, nextBones, nextDrip, nextBell, nextScrape = 0, 0, 0, 0, 0

local function oneShots(t: number, z: string?)
	if not z then
		return
	end
	local p = camPos()
	local function around(r0: number, r1: number, up: number): Vector3
		local a = math.random() * math.pi * 2
		local r = rand(r0, r1)
		return p + Vector3.new(math.cos(a) * r, up, math.sin(a) * r)
	end
	if z == "Chamber" or z == "Crypt" then
		if t > nextDrip then
			nextDrip = t + rand(2, 7)
			Audio.playAt(
				"Drip",
				around(6, 24, rand(2, 6)),
				{ Volume = rand(0.25, 0.55), PlaybackSpeed = rand(0.75, 1.2), RollOffMaxDistance = 45 }
			)
		end
		if t > nextBones then
			nextBones = t + rand(18, 45)
			Audio.playAt(
				"N3Bones",
				around(16, 34, 2),
				{ Volume = rand(0.4, 0.75), PlaybackSpeed = rand(0.8, 1.1), RollOffMaxDistance = 70 }
			)
		end
		if t > nextScrape then
			nextScrape = t + rand(30, 70)
			Audio.playAt(
				"N3StoneScrape",
				around(20, 40, 3),
				{ Volume = rand(0.3, 0.55), PlaybackSpeed = rand(0.5, 0.75), RollOffMaxDistance = 90 }
			)
		end
	end
	if z ~= "Island" and t > nextWhisper then
		-- Someone whispering just behind you. Nobody is there.
		nextWhisper = t + rand(40, 90)
		local cam = workspace.CurrentCamera
		local back = if cam then -cam.CFrame.LookVector else Vector3.zAxis
		back = Vector3.new(back.X, 0, back.Z)
		back = if back.Magnitude > 0.1 then back.Unit else Vector3.zAxis
		Audio.playAt(
			"N3Whisper",
			p + back * rand(4, 8) + Vector3.new(0, 1.5, 0),
			{ Volume = 0.45, PlaybackSpeed = rand(0.85, 1), RollOffMaxDistance = 25 }
		)
	end
	if (z == "Temple" or z == "Island") and t > nextBell then
		-- The bell from the bell stones. It lies on its side in the grass.
		nextBell = t + rand(80, 160)
		Audio.playAt(
			"N3Bell",
			around(150, 220, 20),
			{ Volume = rand(0.4, 0.7), PlaybackSpeed = rand(0.7, 0.8), RollOffMaxDistance = 600 }
		)
	end
end

-- Storm --------------------------------------------------------------------------------------------

local rainPart: Part
local rain: ParticleEmitter
local holeRain: ParticleEmitter
local holePart: Part
local flashCC: ColorCorrectionEffect
local covered = false
local nextCover = 0
local coverParams = RaycastParams.new()
coverParams.FilterType = Enum.RaycastFilterType.Exclude
-- Only a roof keeps the rain off, not a palm trunk leaning overhead: the jungle is ignored (its
-- canopy never blocked raycasts anyway; the trunks and limbs did, so rain cut out under them).
local openSky: { Instance } = {}
local function findOpenSky()
	if #openSky > 0 then
		return
	end
	local map = workspace:FindFirstChild("Map")
	local night = map and map:FindFirstChild("Night3")
	local island = night and night:FindFirstChild("Island")
	local jungle = island and island:FindFirstChild("Jungle")
	if jungle then
		table.insert(openSky, jungle)
	end
end

local function makeRain(parent: BasePart, rate: number, speed: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "N3Rain"
	e.Texture = SPARK
	-- Same recipe as Night 1's rain (client/Rain): additive and dimmed through the colour, and
	-- Squash < 0 stretches along the velocity (> 0 had flattened the drops into smears).
	e.Color = ColorSequence.new(Color3.fromRGB(150, 164, 186))
	e.Transparency = NumberSequence.new(0.2)
	e.Size = NumberSequence.new(0.5)
	e.Squash = NumberSequence.new(-3)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Lifetime = NumberRange.new(0.7, 0.9)
	e.Speed = NumberRange.new(speed, speed * 1.15)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(6, 6)
	e.Acceleration = Vector3.new(6, 0, 3)
	e.LightInfluence = 0
	e.LightEmission = 1
	e.Rate = rate
	e.Parent = parent
	return e
end

local function startStorm()
	rainPart = anchor("N3RainRig", Vector3.zero, Vector3.new(90, 1, 90))
	rain = makeRain(rainPart, 0, 85)
	local hole = Layout.RoofHole
	holePart = anchor(
		"N3HoleRain",
		(hole.min + hole.max) / 2 * Vector3.new(1, 0, 1) + Vector3.new(0, hole.max.Y - 4, 0),
		Vector3.new(hole.max.X - hole.min.X, 1, hole.max.Z - hole.min.Z)
	)
	holeRain = makeRain(holePart, 0, 70)
	-- Falls from the roof (TF + 26) to the floor (TF): ~26 studs at 70-80 studs/s. (0.45-0.5 s had
	-- every drop run ~10 studs on through the floor.)
	holeRain.Lifetime = NumberRange.new(0.32, 0.36)
	flashCC = Instance.new("ColorCorrectionEffect")
	flashCC.Name = "N3Flash"
	flashCC.Parent = Lighting
end

-- Lightning envelope (bright strike, flicker, afterglow).
local PULSES = { { 0, 1, 0.07 }, { 0.16, 0.6, 0.05 }, { 0.38, 0.9, 0.14 }, { 0.7, 0.35, 0.22 } }
local function lightningLevel(age: number): number
	local v = 0
	for _, p in PULSES do
		if age >= p[1] then
			v += p[2] * math.exp(-(age - p[1]) / p[3])
		end
	end
	return math.min(v, 1.2)
end

local strikeAt = -math.huge
local nextStrike = 0
local strikePower = 1

local function updateStorm(t: number, z: string?)
	local outside = z == "Island"
	if t > nextCover then
		nextCover = t + 0.3
		local char = player.Character
		findOpenSky()
		local ignore = table.clone(openSky)
		if char then
			table.insert(ignore, char)
		end
		coverParams.FilterDescendantsInstances = ignore
		covered = workspace:Raycast(camPos(), Vector3.new(0, 60, 0), coverParams) ~= nil
	end
	local p = camPos()
	rainPart.CFrame = CFrame.new(p + Vector3.new(0, 34, 0))
	rain.Rate = if outside and not covered then 900 else 0
	holeRain.Rate = if z == "Temple" or (z == "Island" and (p - holePart.Position).Magnitude < 60) then 260 else 0
	-- Lightning, much more often than over Night 1's woods.
	if (z == "Island" or z == "Temple") and t > nextStrike then
		-- (Under 20 s apart: Atmosphere holds its own strikes back for 20 s after one of ours, so
		-- a longer gap let its full-power flash and thunder land on top of the storm's.)
		nextStrike = t + rand(9, 19)
		strikeAt = t
		strikePower = if z == "Island" then rand(0.7, 1) else rand(0.25, 0.4)
		Atmosphere.strike(strikePower)
		local delay = rand(0.3, 2.6)
		task.delay(delay, function()
			Audio.play(
				"N3ThunderNear",
				{ Volume = rand(0.6, 1.1) * (if delay < 1 then 1.3 else 0.9), PlaybackSpeed = rand(0.8, 1.05) }
			)
		end)
	end
	local age = t - strikeAt
	local flash = if age < 2.5 and z then lightningLevel(age) * strikePower else 0
	flashCC.Brightness = flash * 0.22
	flashCC.Contrast = flash * 0.15
	flashCC.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(205, 220, 255), math.min(1, flash))
end

-- Cutscenes: the night is too dark to film, so a cold key light rides the camera (a soft fill plus a
-- wide beam where it looks, like a lantern held behind the lens), and a cut to outside opens on a
-- lightning strike.
local fillPart: Part? = nil
local fillLights: { Light } = {}
local cutOn = false
local lastCamPos = Vector3.zero

local function updateCutLight(t: number, z: string?)
	local on = z ~= nil and player:GetAttribute("InCutscene") == true
	if on and not fillPart then
		local part = anchor("N3CutFill", camPos())
		local fill = Instance.new("PointLight")
		fill.Color = Color3.fromRGB(190, 200, 226)
		fill.Brightness = 1.6
		fill.Range = 40
		fill.Shadows = false
		fill.Parent = part
		local beam = Instance.new("SpotLight")
		beam.Color = Color3.fromRGB(206, 212, 232)
		beam.Brightness = 2.6
		beam.Range = 70
		beam.Angle = 75
		beam.Face = Enum.NormalId.Front
		beam.Shadows = true
		beam.Parent = part
		fillPart = part
		fillLights = { fill, beam }
	end
	if on ~= cutOn then
		cutOn = on
		for _, l in fillLights do
			l.Enabled = on
		end
	end
	if not on or not fillPart then
		return
	end
	local cam = workspace.CurrentCamera
	local cf = cam.CFrame
	fillPart.CFrame = cf * CFrame.new(0, 2.5, 1.5)
	-- A cut (the camera jumps) to somewhere outside: lightning.
	local jumped = (cf.Position - lastCamPos).Magnitude > 12
	lastCamPos = cf.Position
	-- (a cut from inside the temple out through its doors counts: the shot looks outside)
	local outside = z == "Island" or cf.LookVector.Z < -0.6 and cf.Position.Y > Shared.Layout.Origin.Y + 10
	if jumped and outside and t - strikeAt > 3 then
		strikeAt = t
		strikePower = 1
		Atmosphere.strike(1)
		nextStrike = t + rand(6, 12)
		task.delay(rand(0.4, 0.9), function()
			Audio.play("N3ThunderNear", { Volume = 1.2, PlaybackSpeed = rand(0.85, 1) })
		end)
	end
end

-- Local sky/water while on the island: heavy cloud over the moon, rough black water.
local saved: { [string]: any }? = nil

local function stormSky(on: boolean)
	local sky = Lighting:FindFirstChildOfClass("Sky")
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	local T = workspace.Terrain
	if on and not saved then
		saved = {
			celestial = sky and sky.CelestialBodiesShown,
			stars = sky and sky.StarCount,
			cover = clouds and clouds.Cover,
			density = clouds and clouds.Density,
			ccolor = clouds and clouds.Color,
			wave = T.WaterWaveSize,
			speed = T.WaterWaveSpeed,
			wcolor = T.WaterColor,
			refl = T.WaterReflectance,
			trans = T.WaterTransparency,
			sand = T:GetMaterialColor(Enum.Material.Sand),
			basalt = T:GetMaterialColor(Enum.Material.Basalt),
		}
		if sky then
			sky.CelestialBodiesShown = false
			sky.StarCount = 0
		end
		if clouds then
			clouds.Cover = 0.92
			clouds.Density = 0.75
			clouds.Color = Color3.fromRGB(40, 44, 52)
		end
		T.WaterWaveSize = 0.45
		T.WaterWaveSpeed = 16
		T.WaterColor = Color3.fromRGB(14, 22, 26)
		T.WaterReflectance = 0.45
		T.WaterTransparency = 0.25
		T:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(96, 88, 72))
		T:SetMaterialColor(Enum.Material.Basalt, Color3.fromRGB(62, 62, 66))
	elseif not on and saved then
		local s = saved
		if sky then
			sky.CelestialBodiesShown = s.celestial
			sky.StarCount = s.stars
		end
		if clouds then
			clouds.Cover = s.cover
			clouds.Density = s.density
			clouds.Color = s.ccolor
		end
		T.WaterWaveSize = s.wave
		T.WaterWaveSpeed = s.speed
		T.WaterColor = s.wcolor
		T.WaterReflectance = s.refl
		T.WaterTransparency = s.trans
		T:SetMaterialColor(Enum.Material.Sand, s.sand)
		T:SetMaterialColor(Enum.Material.Basalt, s.basalt)
		saved = nil
	end
end

-- Candle circles ------------------------------------------------------------------------------------

type WardFx = { anchor: BasePart, lights: { Light }, flames: { BasePart }, model: Instance }
local wards: { [BasePart]: WardFx } = {}

local function wardAdded(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local model = inst.Parent
	if not model then
		return
	end
	local fx: WardFx = { anchor = inst, lights = {}, flames = {}, model = model }
	for _, d in model:GetDescendants() do
		if d:IsA("Light") then
			table.insert(fx.lights, d)
		elseif d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			table.insert(fx.flames, d)
		end
	end
	wards[inst] = fx
end

local nextGutter = 0

local function updateWards(t: number)
	if t < nextGutter then
		return
	end
	nextGutter = t + 0.07
	local p = camPos()
	for a, fx in wards do
		if not a.Parent then
			wards[a] = nil
			continue
		end
		if a:GetAttribute("Lit") and a:GetAttribute("Guttering") and (a.Position - p).Magnitude < 160 then
			-- Guttering: the flames choke and catch, more and more often.
			local off = math.random() < 0.35
			for _, l in fx.lights do
				l.Enabled = not off
			end
			for _, f in fx.flames do
				f.Transparency = if off then 0.85 else 0
			end
			fx.model:SetAttribute("N3Gutter", true)
		elseif fx.model:GetAttribute("N3Gutter") then
			fx.model:SetAttribute("N3Gutter", nil)
			local lit = a:GetAttribute("Lit") == true
			for _, l in fx.lights do
				l.Enabled = lit
			end
			for _, f in fx.flames do
				f.Transparency = if lit then 0 else 1
			end
		end
	end
end

-- HUD: how many circles are still burning.
local tally: TextLabel

local function makeTally()
	local gui = Instance.new("ScreenGui")
	gui.Name = "N3Candles"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 3
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0, 0)
	label.Position = UDim2.fromOffset(24, 18)
	label.Size = UDim2.fromOffset(260, 26)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Fondamento
	label.TextSize = 22
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = Color3.fromRGB(255, 196, 120)
	label.TextStrokeTransparency = 0.5
	label.Text = ""
	label.Visible = false
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	tally = label
end

local nextTally = 0
local function updateTally(t: number)
	if t < nextTally or not tally then
		return
	end
	nextTally = t + 0.5
	local show = gs:GetAttribute("Mode") == "Night3"
		and gs:GetAttribute("Phase") == "Playing"
		and player:GetAttribute("Status") == "Alive"
	tally.Visible = show
	if show then
		local lit, total = 0, 0
		for a in wards do
			if a:GetAttribute("Kind") ~= "Salt" then
				total += 1
				if a:GetAttribute("Lit") then
					lit += 1
				end
			end
		end
		tally.Text = string.format("🕯 %d / %d circles lit", lit, total)
		local k = if total > 0 then lit / total else 1
		tally.TextColor3 = Color3.fromRGB(255, 120, 90):Lerp(Color3.fromRGB(255, 200, 130), k)
	end
end

-- Events -------------------------------------------------------------------------------------------

local function onEvent(kind: string, a: any, b: any, c: any)
	if kind ~= "Night3" then
		return
	end
	local what = a
	if what == "Look" then
		-- After a cutscene: face what matters (the pit, when you wake on your post).
		local cam = workspace.CurrentCamera
		if typeof(b) == "Vector3" and cam then
			task.defer(function()
				cam.CFrame = CFrame.lookAt(cam.CFrame.Position, b)
			end)
		end
	elseif what == "WardOut" then
		local anc = b :: BasePart?
		if typeof(anc) == "Instance" and anc:IsA("BasePart") then
			local by = c
			puff(
				anc.Position,
				Color3.fromRGB(40, 38, 36),
				if by == "Unlit" then 26 else 14,
				if by == "Unlit" then 5 else 3
			)
			Audio.playAt("N3Snuff", anc.Position, {
				Volume = if by == "Unlit" then 1.3 else 0.8,
				PlaybackSpeed = rand(0.85, 1.05),
				RollOffMaxDistance = 90,
			})
			if by == "Unlit" then
				Audio.playAt(
					"N3Breath",
					anc.Position + Vector3.new(0, 4, 0),
					{ Volume = 1.2, PlaybackSpeed = 0.7, RollOffMaxDistance = 80 }
				)
			end
		end
	elseif what == "Snuffing" then
		-- It leans in and breathes on the flames: they bend and choke.
		local anc, head = b, c
		if typeof(anc) == "Instance" and anc:IsA("BasePart") then
			Audio.playAt(
				"N3Breath",
				if typeof(head) == "Instance" then head else anc,
				{ Volume = 1.4, PlaybackSpeed = 0.62, RollOffMaxDistance = 90 }
			)
			local fx = wards[anc]
			if fx then
				task.spawn(function()
					for _ = 1, 10 do
						for _, l in fx.lights do
							l.Enabled = math.random() < 0.6
						end
						task.wait(0.09)
					end
					local lit = anc:GetAttribute("Lit") == true
					for _, l in fx.lights do
						l.Enabled = lit
					end
				end)
			end
		end
	elseif what == "Blink" then
		-- Gone in a gust of black smoke; somewhere else it steps out of one.
		local from, at = b, c
		if typeof(from) == "Vector3" then
			puff(from + Vector3.new(0, 5, 0), Color3.fromRGB(14, 10, 10), 36, 7, 4)
			Audio.playAt(
				"N3Blink",
				from + Vector3.new(0, 5, 0),
				{ Volume = 1, PlaybackSpeed = rand(0.8, 0.95), RollOffMaxDistance = 120 }
			)
		end
		if typeof(at) == "Vector3" then
			puff(at + Vector3.new(0, 5, 0), Color3.fromRGB(14, 10, 10), 30, 6, 3)
			Audio.playAt(
				"N3Blink",
				at + Vector3.new(0, 5, 0),
				{ Volume = 0.8, PlaybackSpeed = rand(0.6, 0.75), RollOffMaxDistance = 90 }
			)
			-- Nearby flames shy away from it.
			for anc, fx in wards do
				if (anc.Position - at).Magnitude < 40 then
					task.spawn(function()
						for _ = 1, 6 do
							for _, l in fx.lights do
								l.Enabled = math.random() < 0.5
							end
							task.wait(0.08)
						end
						local lit = anc:GetAttribute("Lit") == true
						for _, l in fx.lights do
							l.Enabled = lit
						end
					end)
				end
			end
		end
	elseif what == "Rise" then
		local m = b
		if typeof(m) == "Instance" and m:IsA("Model") then
			local pos = m:GetPivot().Position
			local p = anchor("N3RiseFx", pos + Vector3.new(0, 1, 0))
			local glow = Instance.new("PointLight")
			glow.Color = Color3.fromRGB(255, 70, 30)
			glow.Range = 30
			glow.Brightness = 0
			glow.Parent = p
			local e = Instance.new("ParticleEmitter")
			e.Texture = SPARK
			e.Color = ColorSequence.new(Color3.fromRGB(255, 110, 40))
			e.LightEmission = 1
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
			e.Lifetime = NumberRange.new(1.5, 3)
			e.Speed = NumberRange.new(3, 9)
			e.SpreadAngle = Vector2.new(50, 50)
			e.EmissionDirection = Enum.NormalId.Top
			e.Acceleration = Vector3.new(0, 2, 0)
			e.Rate = 60
			e.Parent = p
			puff(pos + Vector3.new(0, 2, 0), Color3.fromRGB(30, 14, 12), 40, 9, 2)
			task.spawn(function()
				local t0 = os.clock()
				while os.clock() - t0 < 6 do
					local k = (os.clock() - t0) / 6
					glow.Brightness = math.sin(k * math.pi) * 3 + math.random() * 0.4
					task.wait()
				end
				e.Rate = 0
				task.wait(3)
				p:Destroy()
			end)
		end
	elseif what == "Dust" then
		-- A loose vault stone: grit trickling down first (amount 1), then the dust of it landing.
		if typeof(b) == "Vector3" then
			local heavy = (tonumber(c) or 1) > 1
			if heavy then
				puff(b, Color3.fromRGB(70, 64, 56), 30, 6, 4)
			else
				local p = anchor("N3Grit", b)
				local e = Instance.new("ParticleEmitter")
				e.Texture = SMOKE
				e.Color = ColorSequence.new(Color3.fromRGB(92, 84, 74))
				e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.6) })
				e.Transparency =
					NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
				e.Lifetime = NumberRange.new(0.9, 1.3)
				e.Speed = NumberRange.new(0.5, 1.5)
				e.SpreadAngle = Vector2.new(25, 25)
				e.EmissionDirection = Enum.NormalId.Bottom
				e.Acceleration = Vector3.new(0, -14, 0)
				e.LightInfluence = 1
				e.Rate = 40
				e.Parent = p
				task.delay(1.4, function()
					e.Rate = 0
					task.wait(1.5)
					p:Destroy()
				end)
			end
		end
	elseif what == "Wave" then
		-- A big set breaking up the beach: spray, and a wash of foam.
		if typeof(b) == "Vector3" then
			puff(b + Vector3.new(0, 1, 0), Color3.fromRGB(196, 204, 206), 40, 8, 6)
			local cam = workspace.CurrentCamera
			if cam and (cam.CFrame.Position - b).Magnitude < 40 then
				local k = 0.02
				cam.CFrame *= CFrame.Angles(rand(-k, k), rand(-k, k), 0)
			end
		end
	end
end

-- Hand-over ---------------------------------------------------------------------------------------------
-- Every survivor carries a "Hand over" prompt (server: Coop). Show it only on friends, and only
-- while you're holding something of tonight's to give; name what you'd be giving.

local handPrompts: { [ProximityPrompt]: boolean } = {}

local function refreshHand(prompt: ProximityPrompt)
	local item = player:GetAttribute("Equipped")
	local info = item and Shared.Items[item]
	local mine = player.Character ~= nil and prompt:IsDescendantOf(player.Character)
	prompt.Enabled = info ~= nil and not mine
	if info then
		prompt.ActionText = "Give " .. info.Name
	end
end

local function refreshHands()
	for prompt in handPrompts do
		if prompt.Parent then
			refreshHand(prompt)
		else
			handPrompts[prompt] = nil
		end
	end
end

local function handAdded(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		handPrompts[inst] = true
		refreshHand(inst)
	end
end

-- Init ------------------------------------------------------------------------------------------------

function Night.init(c)
	ctx = c
	Audio = c.Audio
	registerAreas()
	startBeds()
	surfBed = beds[#beds]
	startStorm()
	makeTally()
	Demon.init(c)
	Husks.init(c)
	Cultists.init(c)
	for _, inst in CollectionService:GetTagged("N3Ward") do
		wardAdded(inst)
	end
	CollectionService:GetInstanceAddedSignal("N3Ward"):Connect(wardAdded)
	CollectionService:GetInstanceRemovedSignal("N3Ward"):Connect(function(inst)
		wards[inst :: any] = nil
	end)
	Net.Event.OnClientEvent:Connect(onEvent)
	for _, inst in CollectionService:GetTagged("N3Hand") do
		handAdded(inst)
	end
	CollectionService:GetInstanceAddedSignal("N3Hand"):Connect(handAdded)
	CollectionService:GetInstanceRemovedSignal("N3Hand"):Connect(function(inst)
		handPrompts[inst :: any] = nil
	end)
	player:GetAttributeChangedSignal("Equipped"):Connect(refreshHands)
	-- A post's bonds: "Struggle free" if they're yours, "Cut loose" if they're a friend's.
	-- Your own top band sits at chest height just under your eyes and reaches past your face:
	-- seen edge-on it covered most of the screen below the horizon (lit by your torch it read as
	-- white blotches over the floor). Hidden locally while you're the one tied; friends still
	-- see it, and the two lower bands still show when you look down at yourself.
	local function topRope(prompt: ProximityPrompt): BasePart?
		local mid = prompt.Parent
		if not (mid and mid:IsA("BasePart") and mid.Parent) then
			return nil
		end
		local best: BasePart? = nil
		for _, s in (mid.Parent :: Instance):GetChildren() do
			if
				s ~= mid
				and s:IsA("BasePart")
				and s.Size == mid.Size
				and s.Position.Y > mid.Position.Y
				and (s.Position - mid.Position).Magnitude < 3
			then
				best = s
			end
		end
		return best
	end
	ProximityPromptService.PromptShown:Connect(function(prompt)
		local bound = prompt:GetAttribute("Bound")
		if bound then
			prompt.ActionText = if bound == player.UserId then "Struggle free" else "Cut loose"
		end
	end)
	local watched: { [ProximityPrompt]: boolean } = {}
	local function watchBonds(prompt: ProximityPrompt)
		if watched[prompt] then
			return
		end
		watched[prompt] = true
		-- The rope is looked up when you're tied, not now: the night streams in piece by piece
		-- and the top band may not have arrived yet.
		local rope: BasePart? = nil
		local function update()
			rope = rope or topRope(prompt)
			if rope then
				rope.LocalTransparencyModifier = if prompt:GetAttribute("Bound") == player.UserId then 1 else 0
			end
		end
		prompt:GetAttributeChangedSignal("Bound"):Connect(update)
		if prompt:GetAttribute("Bound") then
			update()
		end
	end
	task.spawn(function()
		local night = NightReady.root("Night3") -- (may be built after you joined: DescendantAdded below)
		local function consider(d: Instance)
			-- (By name: a bound post's prompt is labelled with whoever is tied to it.)
			if d:IsA("ProximityPrompt") and (d.Name == "Bonds" or d.ObjectText == "Bonds") then
				watchBonds(d)
			end
		end
		night.DescendantAdded:Connect(consider)
		for _, d in night:GetDescendants() do
			consider(d)
		end
	end)
	player.CharacterAdded:Connect(function()
		task.defer(refreshHands)
	end)

	local lastZone: string? = nil
	RunService.Heartbeat:Connect(function(dt)
		local t = os.clock()
		local z = zone()
		if z ~= lastZone then
			stormSky(z == "Island" or z == "Temple")
			lastZone = z
		end
		updateBeds(dt, z, t)
		oneShots(t, z)
		updateCutLight(t, z)
		updateStorm(t, z)
		updateWards(t)
		updateTally(t)
	end)
end

return Night
