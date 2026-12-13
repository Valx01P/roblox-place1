-- Rare, local-only unease at the campfire between nights. Nothing here can hurt you, and
-- nobody else necessarily sees or hears what you do ("...did you hear that?"). Every couple of
-- minutes or so (never in the first ~50 s back at camp), one of:
--   • (retired) the Watcher: the monster among the trees just past
--     the clearing, off to one side of where you're looking, red eyes in the dark. Look straight at it and it
--     holds still; look away and it's gone. Stare it out and it steps back into the dark.
--     Walk toward it and it's simply not there.
--   • something circling: slow steps through the brush behind you at the treeline, moving
--     around the clearing, then a dry branch snapping.
--   • a cold gust: the wind rises in the trees, the fire gutters right down and the sparks fly,
--     then it comes back.
-- Only in the Lobby phase, alive, not in a cutscene, and only while the camera is at the camp.
-- No music: every sound is something out in the woods.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Audio)

local LobbyOmens = {}

local CENTER = Vector3.new(0, 2, 1600) -- the fire (Map/Lobby CENTER)
local CAMP_RADIUS = 240 -- client Atmosphere's lobby grade radius
local FIRST_AFTER = { 50, 80 } -- seconds back at camp before anything happens
local BETWEEN = { 75, 150 } -- seconds between omens after that

local player = Players.LocalPlayer
local gs = Net.gameState()

local atmosphere: any = nil
do
	local mod = script.Parent:FindFirstChild("Atmosphere")
	if mod then
		local ok, m = pcall(require, mod)
		if ok then
			atmosphere = m
		end
	end
end

local busy = false

local function rand(lo: number, hi: number): number
	return lo + math.random() * (hi - lo)
end

local function allowed(): boolean
	if gs:GetAttribute("Phase") ~= "Lobby" or player:GetAttribute("InCutscene") then
		return false
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return false
	end
	local p = cam.CFrame.Position
	return Vector2.new(p.X - CENTER.X, p.Z - CENTER.Z).Magnitude < CAMP_RADIUS
end

-- The terrain (and only the terrain) under a spot.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }
local function groundAt(x: number, z: number): Vector3?
	local hit = workspace:Raycast(Vector3.new(x, CENTER.Y + 40, z), Vector3.new(0, -80, 0), groundParams)
	return if hit then hit.Position else nil
end

-- Does the segment a→b cross a box (cf, size)? (Slab test.)
local function segmentHitsBox(a: Vector3, b: Vector3, cf: CFrame, size: Vector3): boolean
	local half = size / 2
	local p0 = cf:PointToObjectSpace(a)
	local d = cf:PointToObjectSpace(b) - p0
	local tmin, tmax = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local o, dir, h = (p0 :: any)[axis], (d :: any)[axis], (half :: any)[axis]
		if math.abs(dir) < 1e-6 then
			if o < -h or o > h then
				return false
			end
		else
			local t1, t2 = (-h - o) / dir, (h - o) / dir
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tmin, tmax = math.max(tmin, t1), math.min(tmax, t2)
			if tmin > tmax then
				return false
			end
		end
	end
	return true
end

-- Does the segment a→b pass through a party tent? Rays can't see the canvas mesh or the
-- invisible walls standing in for it (all CanQuery off), so the walls' boxes are tested here:
-- sides, roof slopes and ends trace the canvas closely.
local tentWalls: { BasePart }? = nil
local function throughTent(a: Vector3, b: Vector3): boolean
	if not tentWalls then
		local map = workspace:FindFirstChild("Map")
		local lobby = map and map:FindFirstChild("Lobby")
		local tents = lobby and lobby:FindFirstChild("Tents")
		if not tents then
			return false
		end
		local list = {}
		for _, d in tents:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "TentWall" then
				table.insert(list, d)
			end
		end
		tentWalls = list
	end
	for _, w in tentWalls :: { BasePart } do
		if segmentHitsBox(a, b, w.CFrame, w.Size) then
			return true
		end
	end
	return false
end

-- Is `to` visible from `from`? People, the watcher itself and invisible parts (the clearing's
-- boundary ring) don't block the view; the tents do.
local function clear(from: Vector3, to: Vector3, ignore: { Instance }): boolean
	if throughTent(from, to) then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local list = table.clone(ignore)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _ = 1, 8 do
		params.FilterDescendantsInstances = list
		local hit = workspace:Raycast(from, to - from, params)
		if not hit then
			return true
		end
		local inst = hit.Instance
		if inst:IsA("BasePart") and inst.Transparency > 0.9 then
			table.insert(list, inst)
		else
			return false
		end
	end
	return false
end

-- Horizontal angle (radians) of the camera's look.
local function camYaw(cam: Camera): number
	local look = cam.CFrame.LookVector
	return math.atan2(look.Z, look.X)
end

-- The Watcher ---------------------------------------------------------------------------------

local function watcher(): boolean
	local tpl = ReplicatedStorage:FindFirstChild("LobbyWatcher")
	local cam = workspace.CurrentCamera
	if not (tpl and tpl:IsA("Model") and cam) then
		return false
	end
	local bbCf, bbSize = tpl:GetBoundingBox()
	local lift = tpl:GetPivot().Y - (bbCf.Y - bbSize.Y / 2)
	local tplHead = tpl:FindFirstChild("Head", true)
	local eyeH = if tplHead and tplHead:IsA("BasePart")
		then tplHead.Position.Y - (bbCf.Y - bbSize.Y / 2)
		else bbSize.Y - 2.6
	local camPos = cam.CFrame.Position
	local yaw = camYaw(cam)
	-- Off to one side of the view, a little way into the trees, where it can actually be seen.
	local spot: Vector3? = nil
	for _ = 1, 14 do
		local a = yaw + (if math.random() < 0.5 then -1 else 1) * math.rad(rand(24, 48))
		local r = rand(66, 82)
		local x, z = CENTER.X + math.cos(a) * r, CENTER.Z + math.sin(a) * r
		local g = groundAt(x, z)
		if g and (g - camPos).Magnitude > 45 then
			local face = g + Vector3.new(0, eyeH, 0)
			if clear(camPos, face, {}) or clear(camPos, g + Vector3.new(0, eyeH * 0.6, 0), {}) then
				spot = g
				break
			end
		end
	end
	if not spot then
		return false
	end
	local m = tpl:Clone()
	local facing = Vector3.new(camPos.X, spot.Y, camPos.Z)
	-- A slight lean, as if it had been peering round the trunk.
	m:PivotTo(CFrame.lookAt(spot, facing) * CFrame.Angles(0, 0, math.rad(rand(-7, 7))) * CFrame.new(0, lift, 0))
	local parts: { [BasePart]: number } = {}
	local lights: { [Light]: number } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			parts[d] = d.Transparency
		elseif d:IsA("Light") then
			lights[d] = d.Brightness
		end
	end
	m.Parent = workspace
	-- (A figure with a Humanoid breathes: its idle, played on this copy only.)
	local idle = m:GetAttribute("IdleAnim")
	local hum = m:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator and typeof(idle) == "string" then
		local a = Instance.new("Animation")
		a.AnimationId = idle
		pcall(function()
			local tr = animator:LoadAnimation(a)
			tr.Looped = true
			tr:Play(0)
			tr:AdjustSpeed(0.6)
		end)
	end
	local head = m:FindFirstChild("Head", true)
	local facePos = if head and head:IsA("BasePart") then head.Position else spot + Vector3.new(0, eyeH, 0)

	local function fade(k: number)
		for p, t0 in parts do
			p.Transparency = t0 + (1 - t0) * k
		end
		for l, b in lights do
			l.Brightness = b * (1 - k)
		end
	end

	local t0 = os.clock()
	local seenFor, noticed, stareFor = 0, false, 0
	local fadeFrom: number? = nil
	local fadeTime = 1.4
	local done = false
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		local c = workspace.CurrentCamera
		local t = os.clock()
		if done then
			return
		end
		local function vanish()
			done = true
			conn:Disconnect()
			m:Destroy()
		end
		if not c or not allowed() then
			vanish()
			return
		end
		if fadeFrom then
			local k = math.clamp((t - fadeFrom) / fadeTime, 0, 1)
			fade(k)
			if k >= 1 then
				vanish()
			end
			return
		end
		local eye = c.CFrame.Position
		local to = facePos - eye
		local angle = math.deg(math.acos(math.clamp(c.CFrame.LookVector:Dot(to.Unit), -1, 1)))
		-- Walk toward it and there's nothing there.
		if Vector2.new(to.X, to.Z).Magnitude < 38 then
			fadeTime = 0.35
			fadeFrom = t
			return
		end
		local centred = angle < 11 and clear(eye, facePos, { m })
		if centred then
			seenFor += dt
		else
			seenFor = math.max(0, seenFor - dt)
		end
		if not noticed and seenFor > 0.3 then
			noticed = true
		end
		if noticed then
			if angle > 32 then
				-- Looked away: when you look back, it's gone.
				vanish()
				return
			end
			stareFor += dt
			if stareFor > rand(2.6, 4) then
				-- Stared out: it steps back into the dark, the eyes last.
				fadeTime = 1.6
				fadeFrom = t
				if math.random() < 0.4 then
					Audio.playAt("MonsterBreath", facePos, {
						Volume = 0.5,
						PlaybackSpeed = rand(0.45, 0.55),
						RollOffMinDistance = 20,
						RollOffMaxDistance = 220,
					})
				end
			end
		elseif t - t0 > 12 then
			-- Never noticed: it was never there.
			vanish()
		end
	end)
	return true
end

-- Something circling ----------------------------------------------------------------------------

local function circling(): boolean
	local cam = workspace.CurrentCamera
	if not cam then
		return false
	end
	task.spawn(function()
		busy = true
		local a = camYaw(cam) + math.pi + math.rad(rand(-40, 40))
		local dir = if math.random() < 0.5 then -1 else 1
		local r = rand(64, 74)
		local last = CENTER
		for _ = 1, math.random(5, 7) do
			if not allowed() then
				break
			end
			local x, z = CENTER.X + math.cos(a) * r, CENTER.Z + math.sin(a) * r
			local g = groundAt(x, z) or Vector3.new(x, CENTER.Y, z)
			last = g + Vector3.new(0, 0.6, 0)
			Audio.playAt("LeafStep", last, {
				Volume = rand(1.1, 1.5),
				PlaybackSpeed = rand(0.78, 0.92),
				RollOffMinDistance = 14,
				RollOffMaxDistance = 160,
			})
			a += dir * math.rad(rand(5, 8))
			r += rand(-1.5, 1.5)
			task.wait(rand(0.62, 0.95))
		end
		task.wait(rand(0.9, 1.6))
		if allowed() then
			Audio.playAt("TwigSnap", last, {
				Volume = 1.6,
				PlaybackSpeed = rand(0.9, 1.05),
				RollOffMinDistance = 16,
				RollOffMaxDistance = 180,
			})
		end
		busy = false
	end)
	return true
end

-- A cold gust -----------------------------------------------------------------------------------

local function gust(): boolean
	local cam = workspace.CurrentCamera
	if not cam then
		return false
	end
	task.spawn(function()
		busy = true
		-- Upwind, in the trees.
		local a = rand(0, math.pi * 2)
		local from = CENTER + Vector3.new(math.cos(a) * 70, 12, math.sin(a) * 70)
		local wind = Audio.playAt("WoodsWind", from, {
			Volume = 0,
			TimePosition = rand(0, 20),
			RollOffMinDistance = 60,
			RollOffMaxDistance = 400,
		})
		local sparks: ParticleEmitter? = nil
		local lobby = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Lobby")
		local fire = lobby and lobby:FindFirstChild("Campfire")
		if fire then
			local s = fire:FindFirstChild("Sparks", true)
			if s and s:IsA("ParticleEmitter") then
				sparks = s
			end
		end
		local accel = if sparks then sparks.Acceleration else Vector3.zero
		local push = Vector3.new(-math.cos(a), 0, -math.sin(a)) * 9
		local t0 = os.clock()
		local LEN = 5.5
		local burst = false
		while os.clock() - t0 < LEN do
			local t = os.clock() - t0
			-- Wind swells over ~1.2 s, holds, dies away; the fire bows a moment behind it.
			local w = if t < 1.2 then t / 1.2 elseif t < 2.6 then 1 else math.max(0, 1 - (t - 2.6) / 2.9)
			local f = if t < 0.6
				then 0
				elseif t < 1.1 then (t - 0.6) / 0.5
				elseif t < 2.4 then 1
				else math.max(0, 1 - (t - 2.4) / 2.6)
			if wind then
				wind.Volume = 3.2 * w
			end
			if atmosphere and atmosphere.gutter then
				atmosphere.gutter(CENTER, 30, 1 - 0.72 * f)
			end
			if sparks then
				sparks.Acceleration = accel + push * f
				if not burst and f > 0.5 then
					burst = true
					sparks:Emit(28)
				end
			end
			RunService.Heartbeat:Wait()
		end
		if atmosphere and atmosphere.gutter then
			atmosphere.gutter(CENTER, 30, 1)
		end
		if sparks then
			sparks.Acceleration = accel
		end
		if wind then
			wind:Destroy()
		end
		busy = false
	end)
	return true
end

-- Scheduler -------------------------------------------------------------------------------------

-- (The Watcher is out of the rotation: the teacher appearing where he isn't broke the
-- immersion. It stays reachable only through DebugOmen in Studio.)
local KINDS = {
	{ fn = circling, weight = 0.6 },
	{ fn = gust, weight = 0.4 },
}

local function pick(): () -> boolean
	local r = math.random()
	for _, k in KINDS do
		r -= k.weight
		if r <= 0 then
			return k.fn
		end
	end
	return KINDS[1].fn
end

local function run(kind: string?): boolean
	if kind == "watcher" then
		return watcher()
	elseif kind == "circling" then
		return circling()
	elseif kind == "gust" then
		return gust()
	end
	return pick()()
end

-- The notice board's posters (Map/Lobby): every night you've lived through, something pale and
-- smiling stands at the back of that poster's photo. Only on your screen.
local function refreshPosters()
	local map = workspace:FindFirstChild("Map")
	local lobby = map and map:FindFirstChild("Lobby")
	local board = lobby and lobby:FindFirstChild("NoticeBoard")
	if not board then
		return false
	end
	local beaten = tonumber(player:GetAttribute("NightsBeaten")) or 0
	for _, p in board:GetChildren() do
		local night = p:GetAttribute("Night")
		local smile = typeof(night) == "number" and p:FindFirstChild("Smile", true)
		if smile and smile:IsA("GuiObject") then
			smile.Visible = beaten >= night
		end
	end
	return true
end

function LobbyOmens.init()
	player:GetAttributeChangedSignal("NightsBeaten"):Connect(refreshPosters)
	task.spawn(function()
		for _ = 1, 60 do
			if refreshPosters() then
				return
			end
			task.wait(1)
		end
	end)
	local nextAt = math.huge
	local wasHere = false
	RunService.Heartbeat:Connect(function()
		local here = allowed()
		local t = os.clock()
		if here and not wasHere then
			nextAt = t + rand(FIRST_AFTER[1], FIRST_AFTER[2])
		end
		wasHere = here
		if not here or busy or t < nextAt then
			return
		end
		-- (A watcher with nowhere to stand tries again shortly instead of wasting the slot.)
		if run() then
			nextAt = t + rand(BETWEEN[1], BETWEEN[2])
		else
			nextAt = t + 6
		end
	end)
	-- Studio testing: set the LocalPlayer's "DebugOmen" attribute to watcher / circling / gust.
	if RunService:IsStudio() then
		player:GetAttributeChangedSignal("DebugOmen"):Connect(function()
			local kind = player:GetAttribute("DebugOmen")
			if typeof(kind) == "string" and kind ~= "" then
				player:SetAttribute("DebugOmen", nil)
				print("[LobbyOmens]", kind, run(kind))
			end
		end)
	end
end

return LobbyOmens
