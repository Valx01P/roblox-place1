-- Rain (client-only). The server sets GameState "Rain" to a 0-1 target (Night 1 sets it once
-- someone is inside the school, see Objectives); here it builds over ~30 s from the first
-- drops to steady rain, opened by a thunder roll.
--   • Outdoors: streaks from an emitter riding above and a little ahead of the camera, and
--     the cloud thickens over the stars. The streaks glow faintly on their own: particles
--     pick up almost nothing from local lights, so scene-lit rain vanished in the dark.
--   • Under a roof the camera rain stops. The school keeps rain where you can see it from
--     inside: columns through its collapsed roof patches ("RainHole" anchors, with splashes
--     and a positional splatter) and curtains just past the outer walls ("RainCurtain"),
--     seen through the windows and doors. Both kinds of anchor come from Map/School.
--   • Sound: rain on the leaves outdoors, a muffled drumming on the roof under cover.
--   • Never in the lobby, or in a night map with its own areas (Night 3 runs its own storm).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Areas = require(script.Parent.Areas)
local Atmosphere = require(script.Parent.Atmosphere)
local Audio = require(script.Parent.Audio)
local World = require(script.Parent.World)

local Rain = {}

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local BUILD_TIME = 30 -- seconds from the first drops to steady rain
local FADE_TIME = 4 -- seconds to clear once the target drops
local LOBBY_CENTER, LOBBY_RADIUS = Vector3.new(0, 0, 1600), 240
-- Drops per second per square stud at full rain. A column or curtain is seen through only a
-- few studs of rain (the open woods through dozens), so they run much denser; curtains are cut
-- into chunks and only the ones near the camera run.
local DENSITY = 0.15
local HOLE_DENSITY = 5
local CURTAIN_DENSITY = 1.6
local CURTAIN_CHUNK = 24 -- studs
local CURTAIN_REACH = 60 -- studs from the camera
local CAMERA_BOX = 90 -- studs; the camera emitter's footprint
local CAMERA_LIFT = 32 -- studs above the camera
local CAMERA_LEAD = 14 -- studs ahead of the camera (where you look is where rain matters)
local FALL = 80 -- studs/s
local SPLASH_RATE = 2.2 -- splashes per second per square stud under the roof holes
local OUT_VOLUME, ROOF_VOLUME, SPLAT_VOLUME = 0.5, 0.55, 0.8
-- Overcast at full rain (Atmosphere's clear-night layer is the base).
local STORM_COVER, STORM_DENSITY, STORM_CLOUD = 0.86, 0.7, Color3.fromRGB(36, 40, 48)

local gs = Net.gameState()
local player = Players.LocalPlayer

local function inLobby(p: Vector3): boolean
	return Vector2.new(p.X - LOBBY_CENTER.X, p.Z - LOBBY_CENTER.Z).Magnitude < LOBBY_RADIUS
end

local function anchorPart(name: string, cf: CFrame, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function drops(parent: BasePart, lifetime: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Rain"
	e.Texture = SPARK
	-- Studio-tuned at night: additive, dimmed through the colour (transparency alone thinned the
	-- far streaks below the grade's black point). Squash < 0 stretches along the velocity.
	e.Color = ColorSequence.new(Color3.fromRGB(150, 164, 186))
	e.Transparency = NumberSequence.new(0.2)
	e.Size = NumberSequence.new(0.5)
	e.Squash = NumberSequence.new(-3)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Lifetime = NumberRange.new(lifetime * 0.95, lifetime * 1.05)
	e.Speed = NumberRange.new(FALL, FALL * 1.1)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(4, 4)
	e.Acceleration = Vector3.new(3, 0, 1.5)
	e.LightInfluence = 0
	e.LightEmission = 1
	e.Rate = 0
	e.Parent = parent
	return e
end

local function splashes(parent: BasePart): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Splash"
	e.Texture = SPARK
	e.Color = ColorSequence.new(Color3.fromRGB(130, 142, 160))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.05) })
	e.Lifetime = NumberRange.new(0.12, 0.24)
	e.Speed = NumberRange.new(3, 6)
	e.SpreadAngle = Vector2.new(60, 60)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -60, 0)
	e.LightInfluence = 0
	e.LightEmission = 1
	e.Rate = 0
	e.Parent = parent
	return e
end

-- Emitters on the school's anchors -----------------------------------------------------------

type Emit = { emitter: ParticleEmitter, rate: number, at: Vector3? }
local holeEmits: { Emit } = {}
local curtainEmits: { Emit } = {}
local holeSounds: { Sound } = {}
local built: { [Instance]: { Instance } } = {}

local downParams = RaycastParams.new()
downParams.FilterType = Enum.RaycastFilterType.Exclude

-- A roof hole: split into 2 × 2 cells, each falling to whatever is under it (the gym's party
-- table, the corridor floor) and splashing there.
local function buildHole(anchor: BasePart, folder: Instance)
	local made: { Instance } = {}
	local size = anchor.Size
	local cell = Vector3.new(size.X / 2, 0.2, size.Z / 2)
	local first: BasePart? = nil
	for i = 0, 1 do
		for j = 0, 1 do
			local top = anchor.Position + Vector3.new((i - 0.5) * cell.X, 0, (j - 0.5) * cell.Z)
			local hit = workspace:Raycast(top, Vector3.new(0, -60, 0), downParams)
			local landY = if hit then hit.Position.Y else top.Y - 18
			local fall = math.max(2, top.Y - landY)
			local column = anchorPart("RainColumn", CFrame.new(top), cell, folder)
			table.insert(
				holeEmits,
				{ emitter = drops(column, fall / (FALL * 1.05)), rate = HOLE_DENSITY * cell.X * cell.Z }
			)
			local floor = anchorPart("RainSplash", CFrame.new(top.X, landY + 0.1, top.Z), cell, folder)
			table.insert(holeEmits, { emitter = splashes(floor), rate = SPLASH_RATE * cell.X * cell.Z })
			table.insert(made, column)
			table.insert(made, floor)
			first = first or floor
		end
	end
	if first then
		local s = Audio.loopAt("RainSplatter", first, { Volume = 0, RollOffMinDistance = 6, RollOffMaxDistance = 55 })
		if s then
			table.insert(holeSounds, s)
			table.insert(made, s)
		end
	end
	built[anchor] = made
end

local function buildCurtain(anchor: BasePart, folder: Instance)
	-- Falls from over the parapet to just under the yard (the terrain hides the last bit).
	local made: { Instance } = {}
	local size = anchor.Size
	local alongX = size.X >= size.Z
	local length = if alongX then size.X else size.Z
	local n = math.max(1, math.ceil(length / CURTAIN_CHUNK))
	local step = length / n
	for i = 1, n do
		local offset = (i - 0.5) * step - length / 2
		local at = anchor.Position + (if alongX then Vector3.new(offset, 0, 0) else Vector3.new(0, 0, offset))
		local chunk = if alongX then Vector3.new(step, size.Y, size.Z) else Vector3.new(size.X, size.Y, step)
		local part = anchorPart("RainCurtain", CFrame.new(at), chunk, folder)
		local e = drops(part, at.Y / (FALL * 1.05))
		table.insert(curtainEmits, { emitter = e, rate = CURTAIN_DENSITY * chunk.X * chunk.Z, at = at })
		table.insert(made, part)
	end
	built[anchor] = made
end

local function forget(anchor: Instance)
	local made = built[anchor]
	if not made then
		return
	end
	built[anchor] = nil
	for _, inst in made do
		inst:Destroy()
	end
	for _, list in { holeEmits, curtainEmits } do
		for i = #list, 1, -1 do
			if list[i].emitter.Parent == nil then
				table.remove(list, i)
			end
		end
	end
	for i = #holeSounds, 1, -1 do
		if holeSounds[i].Parent == nil then
			table.remove(holeSounds, i)
		end
	end
end

-- Shelter ------------------------------------------------------------------------------------

local upParams = RaycastParams.new()
upParams.FilterType = Enum.RaycastFilterType.Exclude

-- Inside the school, or under anything broad overhead (the cabin, the shed). Lamp arms and
-- tree colliders don't count: rain still reaches you around them.
local function covered(p: Vector3): boolean
	if World.insideSchool(p) then
		return true
	end
	local char = player.Character
	upParams.FilterDescendantsInstances = if char then { char } else {}
	local hit = workspace:Raycast(p, Vector3.new(0, 80, 0), upParams)
	if not hit then
		return false
	end
	local part = hit.Instance
	if part:IsA("BasePart") and not part:IsA("Terrain") and part.Size.X * part.Size.Z < 24 then
		return false
	end
	return true
end

-- Sound helpers --------------------------------------------------------------------------------

local function setVolume(s: Sound?, v: number)
	if not s then
		return
	end
	s.Volume = v
	if v < 0.002 then
		if s.IsPlaying then
			s:Pause()
		end
	elseif not s.IsPlaying then
		s:Resume()
	end
end

function Rain.init()
	local folder = Instance.new("Folder")
	folder.Name = "RainFX"
	folder.Parent = workspace

	local rig = anchorPart("RainRig", CFrame.new(0, -500, 0), Vector3.new(CAMERA_BOX, 1, CAMERA_BOX), folder)
	-- Long enough to fall well below the camera (the ground hides the rest).
	local camRain = drops(rig, (CAMERA_LIFT + 30) / (FALL * 1.05))
	local camRate = DENSITY * CAMERA_BOX * CAMERA_BOX

	local outLoop: Sound? = nil
	local roofLoop: Sound? = nil
	local function ensureLoops()
		if outLoop then
			return
		end
		outLoop = Audio.loop("RainLeaves", { Volume = 0 })
		roofLoop = Audio.loop("RainRoof", { Volume = 0 })
		if roofLoop then
			-- Through a ceiling: the hiss gone, the drumming kept.
			local eq = Instance.new("EqualizerSoundEffect")
			eq.LowGain = 2
			eq.MidGain = -4
			eq.HighGain = -16
			eq.Parent = roofLoop
		end
	end

	local anchorsReady = false
	local function ensureAnchors()
		if anchorsReady then
			return
		end
		anchorsReady = true
		for _, a in CollectionService:GetTagged("RainHole") do
			if a:IsA("BasePart") then
				buildHole(a, folder)
			end
		end
		for _, a in CollectionService:GetTagged("RainCurtain") do
			if a:IsA("BasePart") then
				buildCurtain(a, folder)
			end
		end
		CollectionService:GetInstanceAddedSignal("RainHole"):Connect(function(a)
			if a:IsA("BasePart") then
				task.defer(buildHole, a, folder) -- (once the rest of the map is in, for the raycast)
			end
		end)
		CollectionService:GetInstanceAddedSignal("RainCurtain"):Connect(function(a)
			if a:IsA("BasePart") then
				buildCurtain(a, folder)
			end
		end)
		CollectionService:GetInstanceRemovedSignal("RainHole"):Connect(forget)
		CollectionService:GetInstanceRemovedSignal("RainCurtain"):Connect(forget)
	end

	-- Cloud cover: blended from whatever the sky was when the rain first came (Night 3 keeps
	-- its own storm sky on the island, so night-map areas are left alone).
	local Lighting = game:GetService("Lighting")
	type SkyBase = { cover: number, density: number, color: Color3, stars: number }
	local skyBase: SkyBase? = nil
	local skyK = 0
	local function setSky(k: number)
		local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
		local sky = Lighting:FindFirstChildOfClass("Sky")
		if not skyBase then
			if k <= 0 then
				return
			end
			skyBase = {
				cover = if clouds then clouds.Cover else 0,
				density = if clouds then clouds.Density else 0,
				color = if clouds then clouds.Color else STORM_CLOUD,
				stars = if sky then sky.StarCount else 0,
			}
		end
		local b = skyBase :: SkyBase
		if clouds then
			clouds.Cover = b.cover + (STORM_COVER - b.cover) * k
			clouds.Density = b.density + (STORM_DENSITY - b.density) * k
			clouds.Color = b.color:Lerp(STORM_CLOUD, k)
		end
		if sky then
			sky.StarCount = math.floor(b.stars * (1 - k) + 0.5)
		end
		if k <= 0 then
			skyBase = nil -- back to the base: pick up any later change to it
		end
	end

	-- Joining mid-storm: already raining, no build-up or thunder.
	local level = tonumber(gs:GetAttribute("Rain")) or 0
	local lastTarget = level
	local cover = 0
	local isCovered = false
	local nextCover = 0

	RunService.RenderStepped:Connect(function(dt)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local t = os.clock()
		local target = math.clamp(tonumber(gs:GetAttribute("Rain")) or 0, 0, 1)
		if target > 0 and lastTarget <= 0 and level < 0.05 then
			-- The weather turns: a flash over the woods, then the thunder rolls in.
			task.delay(2 + math.random() * 1.5, function()
				Atmosphere.strike(0.85)
				task.delay(1 + math.random() * 1.2, function()
					Audio.play("Thunder", { Volume = 1.1, PlaybackSpeed = 0.92 })
				end)
			end)
		end
		lastTarget = target
		if target > level then
			level = math.min(target, level + dt / BUILD_TIME)
		else
			level = math.max(target, level - dt / FADE_TIME)
		end

		local camCF = cam.CFrame
		local pos = camCF.Position
		local here = level > 0.001 and not inLobby(pos) and Areas.at(pos) == nil
		if here then
			ensureAnchors()
			ensureLoops()
			if t >= nextCover then
				nextCover = t + 0.25
				isCovered = covered(pos)
			end
		else
			isCovered = false
		end
		local k = if here then level else 0
		-- The cloud comes in ahead of the rain (overcast by the halfway point of the build-up).
		-- Night-map areas keep their own sky (Night 3's storm).
		if Areas.at(pos) == nil then
			local want = math.min(1, level * 2)
			if math.abs(want - skyK) > 0.005 or (want ~= skyK and (want == 0 or want == 1)) then
				skyK = want
				setSky(skyK)
			end
		end
		cover += ((if isCovered then 1 else 0) - cover) * math.min(1, dt * 5)

		local look = camCF.LookVector * Vector3.new(1, 0, 1)
		local lead = if look.Magnitude > 0.1 then look.Unit * CAMERA_LEAD else Vector3.zero
		rig.CFrame = CFrame.new(pos + lead + Vector3.new(0, CAMERA_LIFT, 0))
		camRain.Rate = if isCovered then 0 else camRate * k
		-- Curtains only matter from inside, where the camera's own rain has stopped.
		local inside = World.insideSchool(pos)
		for _, e in curtainEmits do
			local near = inside and e.at ~= nil and ((e.at - pos) * Vector3.new(1, 0, 1)).Magnitude < CURTAIN_REACH
			e.emitter.Rate = if near then e.rate * k else 0
		end
		for _, e in holeEmits do
			e.emitter.Rate = e.rate * k
		end
		setVolume(outLoop, OUT_VOLUME * k * (1 - cover))
		setVolume(roofLoop, ROOF_VOLUME * k * cover)
		for _, s in holeSounds do
			setVolume(s, SPLAT_VOLUME * k)
		end
	end)
end

return Rain
