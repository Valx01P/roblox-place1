-- ModuleScript → Client.Nights.Night4
-- Night 4, Camp Sundown, client side (contract: docs/NIGHTS.md):
--   • area grades: the lake road at late dusk sliding into night (blue-violet sky, cold moon,
--     the ridges still readable), the camp at full night with the moon over the lake (a faint
--     warm cast once the generator runs), cabins and lodges dark and dusty, basements near
--     black and damp, cold mist out on the water
--   • sound beds (no music): the woods at night (Night 1's crickets + wind via the area's
--     `woods` level), frogs and lapping water along the lake shores, the creek, room tone and
--     settling timber indoors, drips in the basements, the lodge generator once it runs; now
--     and then a loon far out on the lake, an owl, very rarely something howling in the hills
--   • the camp PA (server "PA" events): crackle and feedback from the horn speakers, then the
--     rule read out in a tinny, cheerful counselor's voice; through the car radio on the road
--   • the rule banner: CAMP RULE · <rule> · 0:42 while one holds
--   • events: Sunny's whistle, a rule broken, the cut-off tree coming down, wasps, splashes,
--     Sunny's reveal (Sunny.luau animates him; Fauna.luau the dogs and rats; Radio.luau the car)
--   • fireflies over the camp meadow and low mist drifting on the water, around the camera only
-- Everything here is inert unless GameState.Mode == "Night4".

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Night4)
local NightReady = require(script.Parent.Parent.NightReady)
local Sunny = require(script.Sunny)
local Fauna = require(script.Fauna)
local Radio = require(script.Radio)

local Night = {}

local player = Players.LocalPlayer
local Layout = Shared.Layout
local O: Vector3 = Layout.Origin
local WATER_Y: number = Layout.Water or 0
local gs = Net.gameState()
local ctx: any
local Audio: any

local AMBER = Color3.fromRGB(236, 170, 60)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local PA_VOICE = { Voice = "2", Pitch = 0.9, Speed = 0.88 }
local PA_RANGE = 450

local function here(): boolean
	return gs:GetAttribute("Mode") == "Night4"
end

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

local function camPos(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

local function inBox(p: Vector3, b): boolean
	return p.X > b.min.X and p.X < b.max.X and p.Y > b.min.Y and p.Y < b.max.Y and p.Z > b.min.Z and p.Z < b.max.Z
end

local function nightFolder(): Instance?
	local map = workspace:FindFirstChild("Map")
	return map and map:FindFirstChild("Night4")
end

-- Geometry -----------------------------------------------------------------------------------------

-- Signed distance (studs, approx.) from p to the nearest lake shore: negative out on the water.
local function shoreDistance(p: Vector3): number
	local lx, lz = p.X - O.X, p.Z - O.Z
	local best = math.huge
	for _, lake in Layout.Lakes do
		local dx, dz = lx - lake.c.X, lz - lake.c.Y
		local e = math.sqrt((dx / lake.r.X) ^ 2 + (dz / lake.r.Y) ^ 2)
		local d = math.sqrt(dx * dx + dz * dz)
		local signed = if e > 1e-3 then d - d / e else -math.min(lake.r.X, lake.r.Y)
		if signed < best then
			best = signed
		end
	end
	return best
end

-- Distance from p to the creek's bank (0 inside the channel).
local function creekDistance(p: Vector3): number
	local pts = Layout.Creek.points
	local q = Vector2.new(p.X - O.X, p.Z - O.Z)
	local best = math.huge
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local ab = b - a
		local k = math.clamp((q - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		local d = (q - (a + ab * k)).Magnitude
		if d < best then
			best = d
		end
	end
	return math.max(0, best - Layout.Creek.half)
end

-- Rooms: the server publishes every indoor box on the night folder ("Rooms", JSON).
type Room = { name: string, min: Vector3, max: Vector3, basement: boolean }
local rooms: { Room } = {}

local function loadRooms(folder: Instance)
	local raw = folder:GetAttribute("Rooms")
	if typeof(raw) ~= "string" or raw == "" then
		return
	end
	local ok, list = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or typeof(list) ~= "table" then
		return
	end
	local out = {}
	for _, r in list do
		if typeof(r) == "table" and typeof(r.a) == "table" and typeof(r.b) == "table" then
			local a = Vector3.new(tonumber(r.a[1]) or 0, tonumber(r.a[2]) or 0, tonumber(r.a[3]) or 0)
			local b = Vector3.new(tonumber(r.b[1]) or 0, tonumber(r.b[2]) or 0, tonumber(r.b[3]) or 0)
			local name = tostring(r.n or "")
			local low = string.lower(name)
			table.insert(out, {
				name = name,
				min = a:Min(b),
				max = a:Max(b),
				basement = string.find(low, "basement", 1, true) ~= nil or string.find(low, "cellar", 1, true) ~= nil,
			})
		end
	end
	rooms = out
end

local function roomAt(p: Vector3): Room?
	for _, r in rooms do
		if p.X > r.min.X and p.X < r.max.X and p.Y > r.min.Y and p.Y < r.max.Y and p.Z > r.min.Z and p.Z < r.max.Z then
			return r
		end
	end
	return nil
end

-- Zones: "Basement" | "Indoor" | "Lake" | "Camp" | "Road" | nil (not in Night 4's box).
local cacheP: Vector3? = nil
local cacheZ: string? = nil

local function zoneOf(p: Vector3): string?
	if p == cacheP then
		return cacheZ
	end
	local z: string? = nil
	if inBox(p, Layout.Region) then
		local r = roomAt(p)
		if r then
			z = if r.basement then "Basement" else "Indoor"
		elseif shoreDistance(p) < 0 and p.Y < WATER_Y + 30 then
			z = "Lake"
		elseif inBox(p, Layout.CampBox) then
			z = "Camp"
		else
			z = "Road"
		end
	end
	cacheP, cacheZ = p, z
	return z
end

-- Grades -----------------------------------------------------------------------------------------------

local function lerpGrade(a: { [string]: any }, b: { [string]: any }, k: number): { [string]: any }
	local g = {}
	for key, va in a do
		local vb = b[key]
		if vb == nil then
			g[key] = va
		elseif typeof(va) == "number" then
			g[key] = va + (vb - va) * k
		elseif typeof(va) == "Color3" or typeof(va) == "Vector3" then
			g[key] = va:Lerp(vb, k)
		else
			g[key] = if k < 0.5 then va else vb
		end
	end
	return g
end

-- The lake road: late dusk (a little light left in the west, violet fog) → night.
local ROAD_DUSK = {
	tint = Color3.new(0.9, 0.86, 1),
	saturation = -0.08,
	contrast = 0.08,
	brightness = 0.005,
	density = -0.06,
	haze = 0.35,
	fog = Color3.new(0.17, 0.14, 0.27),
	decay = Color3.new(0.22, 0.11, 0.17),
	ambient = 1.2,
	outdoor = Vector3.new(1.0, 0.98, 1.3),
	exposure = 0.08,
	bloom = 1.1,
	dof = 0.06,
	fogRate = 10,
	dustRate = 2,
	eyes = 0.55,
	baseContrast = 0.4,
}
local ROAD_NIGHT = {
	tint = Color3.new(0.82, 0.88, 1),
	saturation = -0.2,
	contrast = 0.1,
	brightness = -0.008,
	density = -0.02,
	haze = 0.15,
	fog = Color3.new(0.075, 0.085, 0.13),
	decay = Color3.new(0.04, 0.05, 0.085),
	ambient = 0.95,
	outdoor = Vector3.new(0.78, 0.88, 1.15),
	exposure = -0.01,
	bloom = 1,
	dof = 0.1,
	fogRate = 12,
	dustRate = 3,
	eyes = 0.8,
	baseContrast = 0.35,
}
-- The camp: full night, the moon over the lake.
local CAMP_DARK = {
	tint = Color3.new(0.8, 0.87, 1),
	saturation = -0.22,
	contrast = 0.12,
	brightness = -0.01,
	density = 0,
	haze = 0.2,
	fog = Color3.new(0.075, 0.085, 0.12),
	decay = Color3.new(0.035, 0.045, 0.07),
	ambient = 0.85,
	outdoor = Vector3.new(0.72, 0.84, 1.12),
	exposure = -0.03,
	bloom = 1,
	dof = 0.1,
	fogRate = 12,
	dustRate = 3,
	eyes = 0.8,
	baseContrast = 0.35,
}
local CAMP_LIT = {
	tint = Color3.new(0.9, 0.88, 0.95),
	saturation = -0.16,
	contrast = 0.12,
	brightness = -0.005,
	density = 0,
	haze = 0.2,
	fog = Color3.new(0.09, 0.085, 0.1),
	decay = Color3.new(0.05, 0.045, 0.05),
	ambient = 0.92,
	outdoor = Vector3.new(0.8, 0.84, 1.02),
	exposure = -0.02,
	bloom = 1.1,
	dof = 0.1,
	fogRate = 12,
	dustRate = 3,
	eyes = 0.75,
	baseContrast = 0.35,
}
local INDOOR_DARK = {
	tint = Color3.new(1, 0.94, 0.86),
	saturation = -0.12,
	contrast = 0.12,
	brightness = -0.01,
	density = -0.12,
	haze = -1.2,
	fog = Color3.new(0.07, 0.065, 0.06),
	decay = Color3.new(0.035, 0.03, 0.028),
	ambient = 0.55,
	outdoor = Vector3.new(0.5, 0.52, 0.6),
	exposure = 0.02,
	bloom = 1.1,
	dof = 0,
	fogRate = 2,
	dustRate = 40,
	eyes = 0.6,
	baseContrast = 0.6,
}
local INDOOR_LIT = {
	tint = Color3.new(1, 0.91, 0.8),
	saturation = -0.06,
	contrast = 0.12,
	brightness = -0.005,
	density = -0.12,
	haze = -1.2,
	fog = Color3.new(0.085, 0.075, 0.06),
	decay = Color3.new(0.045, 0.035, 0.028),
	ambient = 0.72,
	outdoor = Vector3.new(0.55, 0.55, 0.6),
	exposure = 0.02,
	bloom = 1.2,
	dof = 0,
	fogRate = 2,
	dustRate = 34,
	eyes = 0.5,
	baseContrast = 0.6,
}
local BASEMENT = {
	tint = Color3.new(0.92, 0.96, 0.92),
	saturation = -0.15,
	contrast = 0.18,
	brightness = -0.02,
	density = -0.12,
	haze = -1.2,
	fog = Color3.new(0.03, 0.035, 0.03),
	decay = Color3.new(0.015, 0.02, 0.015),
	ambient = 0.25,
	outdoor = Vector3.new(0.1, 0.1, 0.1),
	exposure = 0.05,
	bloom = 1.3,
	dof = 0,
	fogRate = 2,
	dustRate = 24,
	eyes = 0.45,
	baseContrast = 0.8,
}
local LAKE = {
	tint = Color3.new(0.78, 0.88, 1),
	saturation = -0.25,
	contrast = 0.1,
	brightness = -0.005,
	density = 0.06,
	haze = 0.6,
	fog = Color3.new(0.1, 0.12, 0.15),
	decay = Color3.new(0.05, 0.06, 0.08),
	ambient = 0.85,
	outdoor = Vector3.new(0.78, 0.9, 1.2),
	exposure = -0.01,
	bloom = 1.15,
	dof = 0.16,
	fogRate = 18,
	dustRate = 0,
	eyes = 0.7,
	baseContrast = 0.35,
}

local function zoneIs(name: string): (Vector3) -> boolean
	return function(p: Vector3): boolean
		return zoneOf(p) == name
	end
end

local powered = false
local duskK = 0

local function registerCamp()
	ctx.Areas.register({
		name = "N4Camp",
		contains = zoneIs("Camp"),
		woods = 0.85,
		reverb = Enum.ReverbType.Forest,
		priority = 3,
		grade = if powered then CAMP_LIT else CAMP_DARK,
	})
	ctx.Areas.register({
		name = "N4Indoor",
		contains = zoneIs("Indoor"),
		woods = 0.12,
		reverb = Enum.ReverbType.Room,
		priority = 5,
		grade = if powered then INDOOR_LIT else INDOOR_DARK,
	})
end

local function registerRoad()
	ctx.Areas.register({
		name = "N4Road",
		contains = zoneIs("Road"),
		woods = 1,
		reverb = Enum.ReverbType.Forest,
		priority = 2,
		grade = lerpGrade(ROAD_DUSK, ROAD_NIGHT, duskK),
	})
end

local function registerAreas()
	ctx.Areas.register({
		name = "N4Basement",
		contains = zoneIs("Basement"),
		woods = 0,
		reverb = Enum.ReverbType.StoneRoom,
		priority = 6,
		grade = BASEMENT,
	})
	ctx.Areas.register({
		name = "N4Lake",
		contains = zoneIs("Lake"),
		woods = 0.3,
		reverb = Enum.ReverbType.Plain,
		priority = 4,
		grade = LAKE,
	})
	registerCamp()
	registerRoad()
end

-- Dusk falls over the first ~8 minutes on the road; it's full night by the camp.
local partOneAt: number? = nil
local nextDusk = 0
local function updateDusk(t: number)
	if t < nextDusk then
		return
	end
	nextDusk = t + 5
	local part = tonumber(gs:GetAttribute("N4Part")) or 0
	local k = duskK
	if not here() or part == 0 then
		partOneAt = nil
		k = 0
	elseif part >= 2 then
		k = 1
	else
		partOneAt = partOneAt or t
		k = math.clamp((t - (partOneAt :: number)) / 480, 0, 1)
	end
	if math.abs(k - duskK) > 0.015 then
		duskK = k
		registerRoad()
	end
end

-- Sound ------------------------------------------------------------------------------------------------

type Bed = { sound: Sound?, cur: number, want: (z: string?, p: Vector3) -> number }
local beds: { Bed } = {}
local shore = math.huge
local creek = math.huge

local function bed(name: string, speed: number, want: (z: string?, p: Vector3) -> number)
	local s = Audio.loop(name, { Volume = 0, PlaybackSpeed = speed })
	table.insert(beds, { sound = s, cur = 0, want = want })
end

local function outdoors(z: string?): boolean
	return z == "Camp" or z == "Road" or z == "Lake"
end

local function startBeds()
	-- Frogs and crickets all along the shores (muffled indoors).
	bed("N4Frogs", 1, function(z, _p)
		if not z or z == "Basement" then
			return 0
		end
		local lake = math.clamp(1 - math.abs(shore) / 160, 0, 1) * 0.5
		local brook = math.clamp(1 - creek / 90, 0, 1) * 0.22
		return math.max(lake, brook) * (if z == "Indoor" then 0.25 else 1)
	end)
	-- Water slapping the shore, and the docks.
	bed("N4LakeShore", 0.95, function(z, _p)
		if not outdoors(z) then
			return 0
		end
		return math.clamp(1 - math.abs(shore) / 55, 0, 1) * 0.42
	end)
	-- Out on the water: small waves all round.
	bed("N4Lake", 0.9, function(z, _p)
		if z == "Lake" then
			return 0.45
		end
		if not outdoors(z) then
			return 0
		end
		return math.clamp(1 - math.abs(shore) / 25, 0, 1) * 0.25
	end)
	bed("N4Creek", 1, function(z, _p)
		if not z or z == "Basement" then
			return 0
		end
		return math.clamp(1 - creek / 110, 0, 1) * 0.5 * (if z == "Indoor" then 0.3 else 1)
	end)
	-- Room tone: old timber, a house holding its breath.
	bed("SchoolDrone", 0.8, function(z, _p)
		return if z == "Basement" then 0.2 elseif z == "Indoor" then 0.1 else 0
	end)
end

local function updateBeds(dt: number, z: string?, p: Vector3)
	local on = here() and z ~= nil
	if on then
		shore = shoreDistance(p)
		creek = creekDistance(p)
	end
	local k = math.min(1, dt * 0.9)
	for _, b in beds do
		local target = if on then b.want(z, p) else 0
		b.cur += (target - b.cur) * k
		if b.sound then
			b.sound.Volume = b.cur
		end
	end
end

local nextLoon, nextOwl, nextHowl, nextCreak, nextDrip = 0, 0, 0, 0, 0

local function oneShots(t: number, z: string?, p: Vector3)
	if not z or not here() or player:GetAttribute("Status") == "Dead" then
		return
	end
	local function around(r0: number, r1: number, up: number): Vector3
		local a = math.random() * math.pi * 2
		local r = rand(r0, r1)
		return p + Vector3.new(math.cos(a) * r, up, math.sin(a) * r)
	end
	if nextLoon == 0 then
		nextLoon = t + rand(30, 70)
		nextOwl = t + rand(25, 60)
		nextHowl = t + rand(180, 360)
	end
	if t > nextLoon then
		nextLoon = t + rand(60, 150)
		if outdoors(z) and shore < 500 then
			-- Far out on the water.
			local best, bestD = nil, math.huge
			for _, lake in Layout.Lakes do
				local c = O + Vector3.new(lake.c.X, 0, lake.c.Y)
				local d = (Vector3.new(c.X, 0, c.Z) - Vector3.new(p.X, 0, p.Z)).Magnitude
				if d < bestD then
					best, bestD = c, d
				end
			end
			if best then
				local dir = Vector3.new(best.X - p.X, 0, best.Z - p.Z)
				dir = if dir.Magnitude > 1 then dir.Unit else Vector3.xAxis
				local at = p + dir * math.min(bestD, rand(180, 320)) + Vector3.new(rand(-60, 60), 0, rand(-60, 60))
				Audio.playAt("N4Loon", Vector3.new(at.X, WATER_Y + 2, at.Z), {
					Volume = rand(0.35, 0.55),
					PlaybackSpeed = rand(0.92, 1.04),
					RollOffMode = Enum.RollOffMode.InverseTapered,
					RollOffMinDistance = 60,
					RollOffMaxDistance = 700,
				})
			end
		end
	end
	if t > nextOwl then
		nextOwl = t + rand(45, 110)
		if z == "Camp" or z == "Road" then
			Audio.playAt("Owl", around(60, 120, 25), {
				Volume = rand(0.3, 0.5),
				PlaybackSpeed = rand(0.9, 1.05),
				RollOffMinDistance = 20,
				RollOffMaxDistance = 260,
			})
		end
	end
	if t > nextHowl then
		nextHowl = t + rand(220, 460)
		if z == "Road" then
			Audio.playAt("N4Howl", around(280, 420, 30), {
				Volume = rand(0.25, 0.4),
				PlaybackSpeed = rand(0.85, 0.95),
				RollOffMode = Enum.RollOffMode.InverseTapered,
				RollOffMinDistance = 60,
				RollOffMaxDistance = 800,
			})
		end
	end
	if (z == "Indoor" or z == "Basement") and t > nextCreak then
		-- The building settling (a door somewhere, timber ticking): never the floor-board cue.
		nextCreak = t + rand(18, 45)
		Audio.playAt("DoorCreak", around(8, 20, rand(1, 6)), {
			Volume = rand(0.12, 0.24),
			PlaybackSpeed = rand(0.55, 0.75),
			RollOffMaxDistance = 40,
		})
	end
	if z == "Basement" and t > nextDrip then
		nextDrip = t + rand(2, 7)
		Audio.playAt("Drip", around(5, 18, rand(2, 6)), {
			Volume = rand(0.2, 0.45),
			PlaybackSpeed = rand(0.8, 1.15),
			RollOffMaxDistance = 40,
		})
	end
end

-- The generator, once the power is on (found by name under the night folder).
local genLoop: Sound? = nil
local genSearchAt = 0
local function generatorBody(): BasePart?
	local f = nightFolder()
	local g = f and f:FindFirstChild("Generator", true)
	if not g then
		return nil
	end
	if g:IsA("BasePart") then
		return g
	end
	local best: BasePart? = nil
	for _, d in g:GetDescendants() do
		if d:IsA("BasePart") and (not best or d.Size.Magnitude > best.Size.Magnitude) then
			best = d
		end
	end
	return best
end

local function updateGenerator(t: number)
	local on = here() and gs:GetAttribute("N4Power") == true
	if on and not genLoop and t >= genSearchAt then
		genSearchAt = t + 2
		local body = generatorBody()
		if body then
			genLoop = Audio.loopAt("N4Generator", body, {
				Volume = 0.9,
				RollOffMinDistance = 8,
				RollOffMaxDistance = 140,
			})
		end
	elseif not on and genLoop then
		genLoop:Destroy()
		genLoop = nil
	elseif genLoop and not genLoop.Parent then
		genLoop = nil
	end
end

-- Swimming strokes for your own swim.
local swim: Sound? = nil
local swimVol = 0
local function updateSwim(dt: number)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local want = 0
	if here() and h and h:GetState() == Enum.HumanoidStateType.Swimming and h.MoveDirection.Magnitude > 0.1 then
		want = 0.5
	end
	if not swim and want > 0 then
		swim = Audio.loop("N4Swim", { Volume = 0 })
	end
	swimVol += (want - swimVol) * math.min(1, dt * 4)
	if swim then
		swim.Volume = swimVol
	end
end

-- FX -------------------------------------------------------------------------------------------------

-- A client-only anchored part (emitters ride these).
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

local function puff(at: Vector3, color: Color3, n: number, size: number, speed: number?)
	local p = anchor("N4Puff", at)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SMOKE
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1.4, 2.8)
	e.Speed = NumberRange.new(speed or 2, (speed or 2) * 2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 1.2, 0)
	e.Drag = 2
	e.Rate = 0
	e.LightInfluence = 1
	e.Parent = p
	e:Emit(n)
	task.delay(3.5, function()
		p:Destroy()
	end)
end

-- Camera shake (a tree coming down nearby).
local shakeUntil, shakeFor, shakeMag = 0, 1, 0
local function shake(mag: number, seconds: number)
	shakeUntil = os.clock() + seconds
	shakeFor = seconds
	shakeMag = mag
end

-- Fireflies over the camp meadow; mist on the water. Both ride the camera.
local flyPart: Part
local flies: ParticleEmitter
local mistPart: Part
local mist: ParticleEmitter

local function makeAmbientFx()
	flyPart = anchor("N4Fireflies", Vector3.new(0, -500, 0), Vector3.new(70, 6, 70))
	flies = Instance.new("ParticleEmitter")
	flies.Name = "Fireflies"
	flies.Texture = SPARK
	flies.Color = ColorSequence.new(Color3.fromRGB(214, 255, 120))
	flies.LightEmission = 1
	flies.LightInfluence = 0
	flies.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.5, 0.18),
		NumberSequenceKeypoint.new(1, 0.08),
	})
	flies.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.1),
		NumberSequenceKeypoint.new(0.3, 0.9),
		NumberSequenceKeypoint.new(0.45, 0.15),
		NumberSequenceKeypoint.new(0.7, 1),
		NumberSequenceKeypoint.new(0.85, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	flies.Lifetime = NumberRange.new(3, 6)
	flies.Speed = NumberRange.new(0.3, 0.9)
	flies.SpreadAngle = Vector2.new(180, 180)
	flies.Acceleration = Vector3.new(0, 0.05, 0)
	flies.Drag = 0.6
	flies.Rate = 0
	flies.Shape = Enum.ParticleEmitterShape.Box
	flies.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	flies.Parent = flyPart

	mistPart = anchor("N4Mist", Vector3.new(0, -500, 0), Vector3.new(180, 1, 180))
	mist = Instance.new("ParticleEmitter")
	mist.Name = "Mist"
	mist.Texture = SMOKE
	mist.Color = ColorSequence.new(Color3.fromRGB(176, 188, 204))
	mist.LightInfluence = 1
	mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 12), NumberSequenceKeypoint.new(1, 26) })
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.88),
		NumberSequenceKeypoint.new(0.7, 0.9),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Lifetime = NumberRange.new(10, 16)
	mist.Speed = NumberRange.new(0.2, 0.6)
	mist.SpreadAngle = Vector2.new(15, 15)
	mist.EmissionDirection = Enum.NormalId.Top
	mist.Acceleration = Vector3.new(0.12, 0, 0.08)
	mist.RotSpeed = NumberRange.new(-4, 4)
	mist.Rotation = NumberRange.new(0, 360)
	mist.Rate = 0
	mist.Shape = Enum.ParticleEmitterShape.Box
	mist.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	mist.Parent = mistPart
end

local function updateAmbientFx(z: string?, p: Vector3)
	local on = here()
	-- Fireflies: outdoors in the camp, low over the grass.
	if on and z == "Camp" then
		flyPart.CFrame = CFrame.new(p.X, O.Y + Layout.Ground + 3.5, p.Z)
		flies.Rate = 5
	else
		flies.Rate = 0
	end
	-- Mist: on or near the water (the lakes, the creek).
	if on and outdoors(z) and (shore < 70 or creek < 40) then
		mistPart.CFrame = CFrame.new(p.X, WATER_Y + 0.8, p.Z)
		mist.Rate = if z == "Lake" then 5 else 3
	else
		mist.Rate = 0
	end
end

-- The rule banner -----------------------------------------------------------------------------------------

local ruleLabel: TextLabel? = nil
local lastRule = ""

local function makeRuleLabel()
	local gui = Instance.new("ScreenGui")
	gui.Name = "N4Rule"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.IgnoreGuiInset = true -- (as the HUD's: the same origin, to sit under its goal, top left)
	local label = Instance.new("TextLabel")
	label.Position = UDim2.fromOffset(24, 110)
	label.Size = UDim2.fromOffset(300, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Fondamento
	label.TextSize = 17
	label.TextColor3 = AMBER
	label.TextStrokeTransparency = 0.45
	label.Text = ""
	label.Visible = false
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	ruleLabel = label
end

local nextRuleTick = 0
local function updateRule(t: number)
	if t < nextRuleTick or not ruleLabel then
		return
	end
	nextRuleTick = t + 0.25
	local label = ruleLabel :: TextLabel
	local rule = tostring(gs:GetAttribute("N4Rule") or "")
	local show = here() and rule ~= "" and gs:GetAttribute("Phase") ~= "Results"
	label.Visible = show
	if not show then
		lastRule = ""
		return
	end
	-- Just under the HUD's goal checklist, top left (the paper grows and shrinks with its lines),
	-- not over it.
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("HUD")
	local panel = hud and hud:FindFirstChild("ObjectivePanel")
	if panel and panel:IsA("GuiObject") and panel.Visible then
		-- (Its own offset, not AbsolutePosition: that's measured below the top bar's inset even
		-- in a gui that ignores it, as both of these do. The gap clears the paper's slight tilt
		-- and its shadow.)
		label.Position =
			UDim2.fromOffset(panel.Position.X.Offset + 2, panel.Position.Y.Offset + panel.AbsoluteSize.Y + 14)
	end
	local text = tostring(gs:GetAttribute("N4RuleText") or rule)
	local ends = tonumber(gs:GetAttribute("N4RuleEnds"))
	local left = if ends then math.max(0, ends - workspace:GetServerTimeNow()) else 0
	if ends and left > 0 then
		label.Text = string.format("CAMP RULE · %s · %d:%02d", text, math.floor(left / 60), math.floor(left % 60))
	else
		label.Text = "CAMP RULE · " .. text
	end
	if rule ~= lastRule then
		-- A new rule: it flares, then settles.
		lastRule = rule
		label.TextColor3 = Color3.fromRGB(255, 226, 150)
		label.TextSize = 19
		task.delay(0.6, function()
			label.TextColor3 = AMBER
			label.TextSize = 17
		end)
	end
end

-- The camp PA -------------------------------------------------------------------------------------------------

local function hornEmitter(horn: BasePart): AudioEmitter
	local e = horn:FindFirstChild("N4PAEmitter") :: AudioEmitter?
	if not e then
		local ne = Instance.new("AudioEmitter")
		ne.Name = "N4PAEmitter"
		pcall(function()
			ne:SetDistanceAttenuation({ [0] = 1, [30] = 0.9, [120] = 0.55, [300] = 0.2, [PA_RANGE] = 0 })
		end)
		ne.Parent = horn
		e = ne
	end
	return e :: AudioEmitter
end

-- The announcement through the horns: tinny, overdriven, a slap of echo off the buildings.
local function speakHorns(text: string, horns: { BasePart })
	task.spawn(function()
		pcall(function()
			local holder = Instance.new("Folder")
			holder.Name = "N4PA"
			holder.Parent = horns[1]
			local tts = Instance.new("AudioTextToSpeech")
			tts.Text = text
			tts.VoiceId = PA_VOICE.Voice
			tts.Pitch = PA_VOICE.Pitch
			tts.Speed = PA_VOICE.Speed
			tts.Volume = 2.2
			local eq = Instance.new("AudioEqualizer")
			eq.LowGain = -36
			eq.MidGain = 4
			eq.HighGain = -16
			pcall(function()
				eq.MidRange = NumberRange.new(500, 3200)
			end)
			local dist = Instance.new("AudioDistortion")
			dist.Level = 0.42
			local echo = Instance.new("AudioEcho")
			pcall(function()
				echo.DelayTime = 0.24
				echo.Feedback = 0.3
				echo.WetLevel = -7
				echo.DryLevel = 0
			end)
			local verb = Instance.new("AudioReverb")
			pcall(function()
				verb.DecayTime = 1.6
				verb.WetLevel = -8
				verb.DryLevel = 0
			end)
			local chain: { Instance } = { tts, eq, dist, echo, verb }
			for i = 1, #chain - 1 do
				local w = Instance.new("Wire")
				w.SourceInstance = chain[i]
				w.TargetInstance = chain[i + 1]
				w.Parent = holder
			end
			for _, horn in horns do
				local w = Instance.new("Wire")
				w.SourceInstance = verb
				w.TargetInstance = hornEmitter(horn)
				w.Parent = holder
			end
			for _, inst in chain do
				inst.Parent = holder
			end
			tts:LoadAsync()
			tts:Play()
			task.delay(math.max(tts.TimeLength, 1) + 3, function()
				holder:Destroy()
			end)
		end)
	end)
end

local function hornSound(name: string, horn: BasePart, volume: number, stopAfter: number)
	local s = Audio.playAt(name, horn, {
		Volume = volume,
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = 25,
		RollOffMaxDistance = PA_RANGE,
	})
	if s then
		task.delay(stopAfter, function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end
end

local function announce(text: string)
	if not here() or typeof(text) ~= "string" or text == "" then
		return
	end
	if ctx.HUD and ctx.HUD.subtitle then
		ctx.HUD.subtitle("PA: " .. text)
	end
	-- On the road, in a car with the radio on: it comes through the radio instead.
	if (tonumber(gs:GetAttribute("N4Part")) or 0) == 1 and Radio.on() then
		Radio.bleed(text, PA_VOICE)
		return
	end
	local p = camPos()
	local near = {}
	for _, h in CollectionService:GetTagged("N4Horn") do
		if h:IsA("BasePart") and h:IsDescendantOf(workspace) then
			local d = (h.Position - p).Magnitude
			if d < PA_RANGE then
				table.insert(near, { h = h, d = d })
			end
		end
	end
	if #near == 0 then
		return
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local horns = {}
	for i = 1, math.min(4, #near) do
		table.insert(horns, near[i].h)
	end
	hornSound("N4PACrackle", horns[1], 0.55, 1.3)
	if horns[2] then
		hornSound("N4PACrackle", horns[2], 0.4, 1.1)
	end
	task.delay(0.35, function()
		hornSound("N4Feedback", horns[1], 0.28, 0.6)
	end)
	task.delay(1, function()
		speakHorns(text, horns)
	end)
end

-- Events -------------------------------------------------------------------------------------------------

local RULE_NAMES = {
	LightsOut = "lights out",
	NoSwimming = "no swimming after dark",
	NoRunning = "no running in the lodge",
	Buddy = "buddy system",
	Curfew = "curfew",
}

local wasps: { [BasePart]: { emitter: ParticleEmitter, att: Attachment, sounds: { Sound } } } = {}

local function setWasps(part: BasePart, on: boolean)
	local cur = wasps[part]
	if on and not cur then
		local att = Instance.new("Attachment")
		att.Name = "N4Swarm"
		att.Parent = part
		local e = Instance.new("ParticleEmitter")
		e.Texture = SPARK
		e.Color = ColorSequence.new(Color3.fromRGB(30, 26, 14))
		e.LightEmission = 0
		e.LightInfluence = 1
		e.Size = NumberSequence.new(0.1)
		e.Lifetime = NumberRange.new(0.4, 1)
		e.Speed = NumberRange.new(4, 9)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Drag = 5
		e.Acceleration = Vector3.new(0, -1, 0)
		e.Rate = 70
		e.Parent = att
		local sounds = {}
		local a = Audio.loopAt("N4Wasps", part, { Volume = 0.8, RollOffMinDistance = 4, RollOffMaxDistance = 48 })
		local b = Audio.loopAt("N4Buzz", part, {
			Volume = 0.45,
			PlaybackSpeed = 1.2,
			RollOffMinDistance = 3,
			RollOffMaxDistance = 30,
		})
		if a then
			table.insert(sounds, a)
		end
		if b then
			table.insert(sounds, b)
		end
		wasps[part] = { emitter = e, att = att, sounds = sounds }
	elseif not on and cur then
		wasps[part] = nil
		cur.emitter.Rate = 0
		for _, s in cur.sounds do
			s:Destroy()
		end
		task.delay(1.2, function()
			cur.att:Destroy()
		end)
	end
end

local function splash(pos: Vector3)
	local at = Vector3.new(pos.X, math.max(pos.Y, WATER_Y) + 0.3, pos.Z)
	local p = anchor("N4Splash", at)
	local drops = Instance.new("ParticleEmitter")
	drops.Texture = SPARK
	drops.Color = ColorSequence.new(Color3.fromRGB(200, 214, 224))
	drops.LightInfluence = 1
	drops.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.1) })
	drops.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	drops.Lifetime = NumberRange.new(0.5, 1)
	drops.Speed = NumberRange.new(8, 16)
	drops.SpreadAngle = Vector2.new(32, 32)
	drops.EmissionDirection = Enum.NormalId.Top
	drops.Acceleration = Vector3.new(0, -45, 0)
	drops.Rate = 0
	drops.Parent = p
	drops:Emit(40)
	task.delay(1.5, function()
		p:Destroy()
	end)
	puff(at, Color3.fromRGB(206, 214, 220), 12, 3, 2)
end

local function treeFall(model: Model)
	local base = model:GetPivot().Position
	local ok, cf, size = pcall(function()
		return model:GetBoundingBox()
	end)
	if ok and cf and size then
		base = Vector3.new(base.X, cf.Position.Y - size.Y / 2 + 1, base.Z)
	end
	-- The dust comes up along the trunk where it hit.
	local look = if ok and cf then cf.Position else base
	for i = 0, 3 do
		puff(base:Lerp(look, i / 3) + Vector3.new(0, 1, 0), Color3.fromRGB(92, 84, 70), 18, 7, 4)
	end
	local d = (camPos() - base).Magnitude
	if d < 120 then
		shake(0.03 * (1 - d / 120) + 0.006, 1.1)
	end
end

local function reveal(model: Model)
	local at = model:GetPivot().Position
	local f = nightFolder()
	if not f then
		return
	end
	local dimmed = {}
	for _, d in f:GetDescendants() do
		if d:IsA("Light") and d.Parent and d.Parent:IsA("BasePart") then
			if ((d.Parent :: BasePart).Position - at).Magnitude < 45 then
				table.insert(dimmed, { l = d, b = d.Brightness })
				d.Brightness *= 0.5
			end
		end
	end
	task.delay(2, function()
		for _, e in dimmed do
			if e.l.Parent then
				e.l.Brightness = e.b
			end
		end
	end)
	local head = model:FindFirstChild("Head", true)
	if head and head:IsA("BasePart") then
		Audio.playAt("N4Breath", head, { Volume = 0.6, PlaybackSpeed = 0.7, RollOffMaxDistance = 40 })
	end
end

local function handle(what: string, x: any, y: any)
	if what == "PA" then
		announce(x)
	elseif what == "Whistle" then
		if typeof(x) == "Instance" and x:IsA("BasePart") then
			Sunny.whistle(x, tonumber(y) or 3)
		end
	elseif what == "RuleBroken" then
		local name = RULE_NAMES[tostring(x)]
		if ctx.HUD then
			ctx.HUD.notify(if name then "Rule broken (" .. name .. "). He heard." else "Rule broken. He heard.", AMBER)
			ctx.HUD.flashRed(0.25)
		end
	elseif what == "TreeFall" then
		if typeof(x) == "Instance" and x:IsA("Model") then
			treeFall(x)
		end
	elseif what == "Wasps" then
		if typeof(x) == "Instance" and x:IsA("BasePart") then
			setWasps(x, y == true)
		end
	elseif what == "Splash" then
		if typeof(x) == "Vector3" then
			splash(x)
		end
	elseif what == "Reveal" then
		if typeof(x) == "Instance" and x:IsA("Model") then
			reveal(x)
		end
	end
end

-- Init ------------------------------------------------------------------------------------------------

function Night.init(c)
	ctx = c
	Audio = c.Audio
	registerAreas()
	startBeds()
	makeAmbientFx()
	task.spawn(makeRuleLabel)
	Sunny.init(c)
	Fauna.init(c)
	Radio.init(c)
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, x: any, y: any)
		if kind ~= "Night4" or typeof(what) ~= "string" then
			return
		end
		local ok, err = pcall(handle, what, x, y)
		if not ok then
			warn("[Night4]", what, err)
		end
	end)
	gs:GetAttributeChangedSignal("N4Power"):Connect(function()
		local on = gs:GetAttribute("N4Power") == true
		if on ~= powered then
			powered = on
			registerCamp()
		end
	end)
	task.spawn(function()
		local night = NightReady.root("Night4") -- (may be built after you joined; Rooms arrives last)
		loadRooms(night)
		night:GetAttributeChangedSignal("Rooms"):Connect(function()
			loadRooms(night)
			cacheP = nil
		end)
	end)
	RunService:BindToRenderStep("N4Shake", Enum.RenderPriority.Camera.Value + 2, function()
		local t = os.clock()
		if t < shakeUntil then
			local cam = workspace.CurrentCamera
			if cam then
				local k = shakeMag * (shakeUntil - t) / shakeFor
				cam.CFrame *= CFrame.Angles(rand(-k, k), rand(-k, k), rand(-k, k) * 0.5)
			end
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		local t = os.clock()
		local p = camPos()
		local z = zoneOf(p)
		updateDusk(t)
		updateBeds(dt, z, p)
		oneShots(t, z, p)
		updateAmbientFx(z, p)
		updateGenerator(t)
		updateSwim(dt)
		updateRule(t)
	end)
end

return Night
