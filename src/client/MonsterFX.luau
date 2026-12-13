-- Client side of the monster: its voice (text-to-speech only, never on-screen text), its footsteps, and the dread
-- you feel when it's near (heartbeat, vignette strength, camera shake, the chase music cue).
--
-- The monster (any workspace model with the IsMonster attribute) animates itself: the teacher's
-- keyframe animations play on the server and replicate (server/TeacherRig). The one thing done
-- here is a bend on top of them when he's shot (server Monster's shot): a jerk of the waist and
-- neck at each hit (attribute Flinch), and while he's Stunned the reel (Reel / ReelFor / HitDir):
-- thrown back away from the blow, then hunched and swaying, dazed, until he's up. Several can be
-- out at once: dread follows the nearest, the chase cue whoever is after you.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Audio = require(script.Parent.Audio)

local MonsterFX = {}

local player = Players.LocalPlayer
local proximity = 0 -- 0 (far) .. 1 (on top of you)
local chasingNear = false
local chasingMe = false
local heartbeat: Sound? = nil

MonsterFX.onSubtitle = nil :: ((string) -> ())?

local SOUND_DISTANCE = 140 -- footsteps beyond this aren't worth playing

local monsters: { Model } = {}

local function prune()
	for i = #monsters, 1, -1 do
		if not monsters[i].Parent then
			table.remove(monsters, i)
		end
	end
end

local function isMonster(c: Instance): boolean
	return c:IsA("Model") and c:GetAttribute("IsMonster") == true
end

local function track(m: Model)
	if not table.find(monsters, m) then
		table.insert(monsters, m)
	end
end

-- The nearest monster to the camera (the one that matters for dread).
local function current(): Model?
	prune()
	if #monsters <= 1 then
		return monsters[1]
	end
	local cam = workspace.CurrentCamera
	local at = if cam then cam.CFrame.Position else Vector3.zero
	local best, bestD = nil, math.huge
	for _, m in monsters do
		local d = (m:GetPivot().Position - at).Magnitude
		if d < bestD then
			best, bestD = m, d
		end
	end
	return best
end

local function playNear(sound: string, where: BasePart?, props: { [string]: any })
	local cam = workspace.CurrentCamera
	if where and cam and (cam.CFrame.Position - where.Position).Magnitude < SOUND_DISTANCE then
		Audio.playAt(sound, where, props)
	end
end

-- Footsteps: a monster that asks for them (attribute Footsteps = a Sounds name) lands a step every
-- StepLength studs it really travels (RunStepLength while its Gait is "run"), on alternate feet.
local striders: { [Model]: { last: Vector3, acc: number, side: number } } = {}
local function strideSteps(m: Model, dt: number)
	local sound = m:GetAttribute("Footsteps")
	local root = m.PrimaryPart
	if typeof(sound) ~= "string" or not root then
		return
	end
	local p = root.Position
	local strider = striders[m]
	if not strider then
		striders[m] = { last = p, acc = 0, side = 1 }
		return
	end
	local d = Vector3.new(p.X - strider.last.X, 0, p.Z - strider.last.Z).Magnitude
	strider.last = p
	if d > 20 then
		return -- (teleported)
	end
	local v = d / math.max(dt, 1 / 240)
	local gait = m:GetAttribute("Gait")
	local running = if typeof(gait) == "string" then gait == "run" else v > (tonumber(m:GetAttribute("RunFrom")) or 14)
	local len = if running
		then tonumber(m:GetAttribute("RunStepLength")) or 6
		else tonumber(m:GetAttribute("StepLength")) or 3.5
	strider.acc += d
	if strider.acc >= len then
		strider.acc = math.min(strider.acc - len, len)
		strider.side = -strider.side
		local foot = m:FindFirstChild(if strider.side < 0 then "LeftFoot" else "RightFoot")
		playNear(sound, if foot and foot:IsA("BasePart") then foot else root, {
			Volume = if running then 0.95 else 0.6,
			PlaybackSpeed = 0.78 + math.random() * 0.16,
		})
	end
end

-- Shot: the flinch and the reel ---------------------------------------------------------------------
-- An offset multiplied onto his Waist and Neck joints' Transform after the animations have posed
-- them this frame (Stepped). If nothing animated a joint since our last bend, the last offset is
-- taken back out first, so it never piles up; at rest it's removed.

local FLINCH_TIME = 0.35
local REEL_IN = 0.3 -- seconds to the deepest lean back
local POSE_DISTANCE = 160

type Bend = { offset: CFrame, written: CFrame }
local bends: { [Instance]: Bend } = {}
local rigJoints: { [Model]: { waist: Instance?, neck: Instance?, retry: number } } = {}

local function jointOf(m: Model, name: string): Instance?
	local j = m:FindFirstChild(name, true)
	if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
		return j
	end
	return nil
end

local function bend(joint: Instance?, offset: CFrame)
	if not joint then
		return
	end
	local j = joint :: any
	local cur: CFrame = j.Transform
	local prev = bends[joint]
	if prev and cur == prev.written then
		cur *= prev.offset:Inverse() -- (not re-posed since: undo our last bend)
	end
	if offset == CFrame.identity then
		if prev then
			if j.Transform == prev.written then
				j.Transform = cur
			end
			bends[joint] = nil
		end
		return
	end
	local w = cur * offset
	j.Transform = w
	bends[joint] = { offset = offset, written = w }
end

-- His waist and neck offsets right now (identity when nothing's happening).
local function shotPose(m: Model, t: number): (CFrame, CFrame)
	local waist, neck = CFrame.identity, CFrame.identity
	local reelAt, reelFor, flinchAt = m:GetAttribute("Reel"), m:GetAttribute("ReelFor"), m:GetAttribute("Flinch")
	local reeling = typeof(reelAt) == "number"
		and typeof(reelFor) == "number"
		and m:GetAttribute("State") == "Stunned"
		and t - reelAt >= 0
		and t - reelAt < reelFor + 0.6
	local flinching = typeof(flinchAt) == "number" and t - flinchAt >= 0 and t - flinchAt < FLINCH_TIME
	if not reeling and not flinching then
		return waist, neck
	end
	-- Which way the blow pushed him, in his own frame (+Z is back, +X his right).
	local lx, lz = 0, 1
	local root = m.PrimaryPart
	local dir = m:GetAttribute("HitDir")
	if root and typeof(dir) == "Vector3" then
		local l = root.CFrame:VectorToObjectSpace(dir)
		local f = Vector3.new(l.X, 0, l.Z)
		if f.Magnitude > 0.1 then
			f = f.Unit
			lx, lz = f.X, f.Z
		end
	end
	if reeling then
		local age = t - (reelAt :: number)
		local total = (reelFor :: number) + 0.6
		-- The blow throws him back fast and lets go over half a second...
		local hit = if age < REEL_IN
			then math.sin(age / REEL_IN * math.pi / 2)
			else math.max(0, 1 - (age - REEL_IN) / 0.5)
		-- ...then he's hunched and swaying until he's up, easing off at the end.
		local daze = math.clamp((age - REEL_IN) / 0.6, 0, 1) * math.clamp((total - age) / 0.8, 0, 1)
		local back = math.rad(24) * hit
		local sway = math.sin(age * 2.1) * math.rad(7) * daze
		waist = CFrame.Angles(back * lz - math.rad(13) * daze, 0, -back * lx + sway)
		neck = CFrame.Angles(
			math.rad(10) * hit - math.rad(15) * daze + math.sin(age * 1.4) * math.rad(4) * daze,
			math.sin(age * 0.9) * math.rad(12) * daze,
			sway * 0.8
		)
	end
	if flinching then
		local k = (1 - (t - (flinchAt :: number)) / FLINCH_TIME) ^ 2
		local jerk = math.rad(12) * k
		waist *= CFrame.Angles(jerk * lz, 0, -jerk * lx)
		neck *= CFrame.Angles(math.rad(9) * k, 0, 0)
	end
	return waist, neck
end

local function pose(m: Model, t: number)
	local joints = rigJoints[m]
	local clock = os.clock()
	-- (Found once, looked for again now and then while missing: parts can stream in late.)
	if
		not joints
		or (
			(not joints.waist or not joints.waist.Parent or not joints.neck or not joints.neck.Parent)
			and clock > joints.retry
		)
	then
		joints = { waist = jointOf(m, "Waist"), neck = jointOf(m, "Neck"), retry = clock + 2 }
		rigJoints[m] = joints
	end
	local found = joints :: { waist: Instance?, neck: Instance?, retry: number }
	local cam = workspace.CurrentCamera
	local far = cam ~= nil and (m:GetPivot().Position - cam.CFrame.Position).Magnitude > POSE_DISTANCE
	local waist, neck = CFrame.identity, CFrame.identity
	if not far then
		waist, neck = shotPose(m, t)
	end
	bend(found.waist, waist)
	bend(found.neck, neck)
end

-- Dread ---------------------------------------------------------------------------------------------

local function dread(dt: number)
	local m = current()
	local cam = workspace.CurrentCamera
	if not m or not m.Parent or not cam then
		proximity = math.max(0, proximity - dt)
		chasingNear = false
		chasingMe = false
		return
	end
	local head = m:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local dist = (head.Position - cam.CFrame.Position).Magnitude
	local target = math.clamp(1 - (dist - 8) / 70, 0, 1)
	local status = player:GetAttribute("Status")
	if status ~= "Alive" then
		target = 0
	end
	proximity += (target - proximity) * math.min(1, dt * 3)
	chasingNear, chasingMe = false, false
	if status ~= "Alive" then
		return
	end
	-- (With several monsters, the one after you needn't be the nearest.)
	for _, o in monsters do
		if o.Parent then
			local st = o:GetAttribute("State")
			if st == "Chase" and o:GetAttribute("TargetId") == player.UserId then
				chasingMe = true
				chasingNear = true
			elseif (st == "Chase" or st == "Hunt") and (o:GetPivot().Position - cam.CFrame.Position).Magnitude < 90 then
				chasingNear = true
			end
		end
	end
end

function MonsterFX.proximity(): number
	return proximity
end

function MonsterFX.chasing(): boolean
	return chasingNear
end

-- True only while the monster is chasing *this* player (not a friend).
function MonsterFX.chasingMe(): boolean
	return chasingMe
end

function MonsterFX.model(): Model?
	return current()
end

function MonsterFX.onEvent(kind: string, a: any, b: any)
	if kind == "MonsterVoice" then
		local text, head = a :: string, b :: BasePart?
		-- Each monster's voice: model attributes VoicePitch / VoiceSpeed / VoiceVolume / Voice /
		-- VoiceDeep / VoiceGrit, and VoiceTTS = false for subtitles only (the night speaks for it).
		local speaker = if typeof(head) == "Instance" then head:FindFirstAncestorWhichIsA("Model") else nil
		local function va(name: string, default: any): any
			local v = speaker and speaker:GetAttribute(name)
			return if v == nil then default else v
		end
		local cam = workspace.CurrentCamera
		if head and cam and (head.Position - cam.CFrame.Position).Magnitude > Config.Monster.VoiceRange then
			return
		end
		if va("VoiceTTS", true) ~= false then
			Audio.speak(text, head, {
				Pitch = va("VoicePitch", 0.72),
				Speed = va("VoiceSpeed", 0.78),
				Volume = va("VoiceVolume", 2.2),
				Voice = tostring(va("Voice", "1")),
				Deep = va("VoiceDeep", 0.72), -- extra pitch-down after the voice (AudioPitchShifter)
				Grit = va("VoiceGrit", 0.3), -- rasp (AudioDistortion level)
			})
		end
	end
end

function MonsterFX.init()
	for _, c in workspace:GetChildren() do
		if isMonster(c) then
			track(c :: Model)
		end
	end
	workspace.ChildAdded:Connect(function(c)
		if c:IsA("Model") then
			-- (The attribute can land a moment after the model does.)
			task.wait(0.2)
			if c.Parent == workspace and isMonster(c) then
				track(c :: Model)
			end
		end
	end)
	workspace.ChildRemoved:Connect(function(c)
		local i = table.find(monsters, c :: Model)
		if i then
			table.remove(monsters, i)
		end
		striders[c :: Model] = nil
		local joints = rigJoints[c :: Model]
		if joints then
			rigJoints[c :: Model] = nil
			for _, j in { joints.waist, joints.neck } do
				if j then
					bends[j] = nil
				end
			end
		end
	end)

	heartbeat = Audio.loop("Heartbeat", { Volume = 0 })

	local lookAgain = 0
	RunService.Stepped:Connect(function(_, dt)
		local serverNow = workspace:GetServerTimeNow()
		for _, m in monsters do
			pcall(strideSteps, m, dt)
			pcall(pose, m, serverNow)
		end
		-- In case a (re)spawned monster arrived while nothing was listening.
		local now = os.clock()
		if now > lookAgain then
			lookAgain = now + 1
			for _, c in workspace:GetChildren() do
				if isMonster(c) then
					track(c :: Model)
				end
			end
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		dread(dt)
		if heartbeat then
			heartbeat.Volume = proximity * 1.2
			heartbeat.PlaybackSpeed = 0.9 + proximity * 0.6
		end
	end)
	-- Camera shake when it's breathing down your neck.
	RunService:BindToRenderStep("MonsterShake", Enum.RenderPriority.Camera.Value + 1, function()
		local cam = workspace.CurrentCamera
		if not cam or proximity < 0.55 or not chasingMe then
			return
		end
		local k = (proximity - 0.55) * 0.03
		local t = os.clock() * 30
		cam.CFrame *= CFrame.Angles(math.noise(t, 1) * k, math.noise(t, 2) * k, math.noise(t, 3) * k * 0.5)
	end)
end

return MonsterFX
