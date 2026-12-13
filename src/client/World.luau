-- Local-only world touches: flickering school lights, spinning coins, ambient sound beds.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Audio)
local Areas = require(script.Parent.Areas)

local World = {}

local gs = Net.gameState()
local player = Players.LocalPlayer

local function insideSchool(p: Vector3): boolean
	return p.X > -120 and p.X < 120 and p.Z > -72 and p.Z < 72 and p.Y < 16
end
World.insideSchool = insideSchool

-- The generator's engine block, found once the map exists (for its positional run loop).
local function generatorBody(): BasePart?
	local map = workspace:FindFirstChild("Map")
	if not map then
		return nil
	end
	for _, d in map:GetDescendants() do
		if d.Name == "Generator" and d:IsA("Model") then
			local body = d:FindFirstChild("Body")
			if body and body:IsA("BasePart") then
				return body
			end
		end
	end
	return nil
end

-- A random spot `lo`..`hi` studs from `from`, on roughly the same level.
local function around(from: Vector3, lo: number, hi: number): Vector3
	local a = math.random() * math.pi * 2
	local r = lo + math.random() * (hi - lo)
	return from + Vector3.new(math.cos(a) * r, math.random() * 4 - 1, math.sin(a) * r)
end

-- Occasional distant one-shots so the world never goes fully silent.
local OUTSIDE_SHOTS = {
	{ "Owl", 0.5, 40, 90, 0.9, 1.05 },
	{ "Owl", 0.35, 60, 120, 0.8, 0.95 },
}
local INSIDE_SHOTS = {
	{ "Drip", 0.45, 10, 30, 0.9, 1.1 },
	{ "Bang", 0.5, 30, 70, 0.7, 0.9 },
	{ "DoorCreak", 0.5, 18, 45, 0.85, 1.0 },
	{ "Drip", 0.4, 8, 24, 0.95, 1.15 },
}

function World.init()
	-- Natural night ambience only: crickets + wind in the trees (both recorded very quietly, so
	-- their volumes sit above 1).
	local woods = Audio.loop("Ambience", { Volume = 2.4 })
	local wind = Audio.loop("WoodsWind", { Volume = 1.2 })
	local drone = Audio.loop("SchoolDrone", { Volume = 0 })
	local hum = Audio.loop("LightHum", { Volume = 0 })
	local genLoop: Sound? = nil
	local genSearchAt = 0
	local lastReverb: Enum.ReverbType? = nil
	local nextShot = os.clock() + 8
	local rainHush = 0

	-- Failing fluorescent tubes: steady for a long while (10-25 s), then a short stutter or a
	-- single dropout, very rarely a second-long blackout. Kept rare on purpose: constant
	-- flashing in the corner of your eye is just distracting. The client's Atmosphere mirrors
	-- each fixture's Fill light from the SurfaceLight, so only the SurfaceLight is touched here.
	type Tube = { on: boolean, nextT: number, burst: number }
	local tubes: { [BasePart]: Tube } = setmetatable({}, { __mode = "k" }) :: any
	local wasPowered = false
	local function steady(t: number): number
		return t + 10 + math.random() * 15
	end
	local function setTube(part: BasePart, light: SurfaceLight, on: boolean)
		if light.Enabled ~= on then
			light.Enabled = on
			part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
	local function stepTube(part: BasePart, light: SurfaceLight, t: number)
		local s = tubes[part]
		if not s then
			s = { on = true, nextT = t + 3 + math.random() * 12, burst = 0 }
			tubes[part] = s
		end
		if t < s.nextT then
			return
		end
		if s.burst > 0 then
			s.burst -= 1
			s.on = not s.on
			s.nextT = t + 0.05 + math.random() * 0.08
			if s.burst == 0 then
				s.on = true
				s.nextT = steady(t)
			end
		elseif s.on then
			local r = math.random()
			s.on = false
			if r < 0.6 then
				s.burst = math.random(1, 2) * 2 + 1 -- 3 or 5 quick toggles
				s.nextT = t + 0.05 + math.random() * 0.05
			elseif r < 0.95 then
				s.nextT = t + 0.08 + math.random() * 0.15
			else
				s.nextT = t + 0.6 + math.random() * 0.8
			end
		else
			s.on = true
			s.nextT = steady(t)
		end
		setTube(part, light, s.on)
	end
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		-- Flicker lights once the power is on.
		local powered = gs:GetAttribute("PowerOn") == true
		if powered then
			for _, part in CollectionService:GetTagged(Config.Tags.FlickerLight) do
				if part:IsA("BasePart") and not part:GetAttribute("Broken") then
					local light = part:FindFirstChildOfClass("SurfaceLight")
					if light then
						stepTube(part, light, t)
					end
				end
			end
		elseif wasPowered then
			table.clear(tubes)
		end
		wasPowered = powered
		-- Generator engine loop at the machine while the power is on.
		if powered and not genLoop and t >= genSearchAt then
			genSearchAt = t + 2
			local body = generatorBody()
			if body then
				genLoop = Audio.loopAt("GeneratorRun", body, { Volume = 0.9, RollOffMaxDistance = 140 })
			end
		elseif not powered and genLoop then
			genLoop:Destroy()
			genLoop = nil
		end
		-- Crossfade ambience between the woods and the school's dead hum.
		local cam = workspace.CurrentCamera
		if cam then
			local camPos = cam.CFrame.Position
			-- Night 2/3 maps register their own areas (client/Areas) and run their own sound
			-- beds; Night 1's crickets/wind fade to the area's `woods` multiplier there.
			local area = Areas.at(camPos)
			local woodsMult = if area then (area.woods or 0) else 1
			local inside = area == nil and insideSchool(camPos)
			local k = math.min(1, dt)
			-- Crickets go quiet as the rain builds (client Rain eases it in over ~30 s).
			rainHush += ((if (tonumber(gs:GetAttribute("Rain")) or 0) > 0 then 1 else 0) - rainHush) * math.min(
				1,
				dt / 15
			)
			local crickets = 1 - 0.75 * rainHush
			if woods then
				woods.Volume += ((if inside then 0.35 else 2.4 * woodsMult) * crickets - woods.Volume) * k
			end
			if wind then
				wind.Volume += ((if inside then 0.25 else 1.2 * woodsMult) - wind.Volume) * k
			end
			if drone then
				drone.Volume += ((if inside then (if powered then 0.16 else 0.26) else 0) - drone.Volume) * k
			end
			if hum then
				hum.Volume += ((if inside and powered then 0.12 else 0) - hum.Volume) * k
			end
			local reverb = if area
				then (area.reverb or Enum.ReverbType.NoReverb)
				elseif inside then Enum.ReverbType.Hallway
				else Enum.ReverbType.Forest
			if reverb ~= lastReverb then
				lastReverb = reverb
				SoundService.AmbientReverb = reverb
			end
			if area then
				nextShot = math.max(nextShot, t + 4)
			elseif t >= nextShot then
				local pool = if inside then INSIDE_SHOTS else OUTSIDE_SHOTS
				local pick = pool[math.random(1, #pool)]
				local _, vol, lo, hi, p0, p1 = table.unpack(pick)
				if player:GetAttribute("Status") ~= "Dead" then
					Audio.playAt(pick[1], around(camPos, lo, hi), {
						Volume = vol,
						PlaybackSpeed = p0 + math.random() * (p1 - p0),
						RollOffMaxDistance = hi + 60,
						RollOffMinDistance = 12,
					})
				end
				nextShot = t + (if inside then 9 else 14) + math.random() * 16
			end
		end
	end)
end

return World
