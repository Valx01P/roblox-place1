-- ModuleScript → Client.Nights.Night4.Sunny
-- Brings Sunny (server rig: Server.Nights.Night4.Rig) to life on every client: Motor6D
-- Transforms set each Stepped from the model's State attribute and its speed. A big, heavy man
-- in a soaked windbreaker under a cracked papier-mâché sun: he walks flat-footed and deliberate,
-- the boat hook swinging, the head a fraction late on every step.
--
--   Inactive / Lurk  stands, arms hanging, breathing, the head tipping slowly
--   Patrol           heavy walk                    Investigate / Search  slower, looking about
--   Chase / Hunt     running hard, hook across the body     Pursue (after a car) the same, harder
--   Stalk            slow walk, head cocked         Watch    dead still, head tilting side to side
--   Whistle          stops, left hand lifts the whistle to the mask (also on the "Whistle" event)
--   Reveal           stands tall, the hook raised overhead
--   Grab / Kill      lunge, the hook swings forward and down     Slash  crouched, stabbing down
--
-- Any model with AnimRig = "Sunny" is animated (the server may stand still copies of him by the
-- road). Wet boot steps at his feet, breathing behind the mask when you're close, and his voice
-- (when the server sets VoiceTTS = false) muffled by the head.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Sunny = {}

type Rig = {
	model: Model,
	root: BasePart,
	head: BasePart?,
	feet: { BasePart? },
	m: { [string]: Motor6D },
	pose: { [string]: CFrame },
	seed: number,
	phase: number,
	stepIndex: number,
	lastState: string,
	stateAt: number,
	whistleUntil: number,
	talkUntil: number,
	stoop: number,
	stoopTarget: number,
	nextRay: number,
	nextBreath: number,
}

local rigs: { [Model]: Rig } = {}
local ctx: any
local player = Players.LocalPlayer

local IDENT = CFrame.identity
local ANIM_RANGE = 260
local STEP_RANGE = 70
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function A(x: number, y: number, z: number): CFrame
	return CFrame.Angles(x, y, z)
end

-- Rotate X first, then about the parent's Y (an arm raised forward, then swung across).
local function YX(x: number, y: number, z: number?): CFrame
	return CFrame.fromEulerAnglesYXZ(x, y, z or 0)
end

local function smooth(a: number, b: number, x: number): number
	local k = math.clamp((x - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end

local function camPos(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

local function track(model: Instance)
	if not model:IsA("Model") or rigs[model] or model:GetAttribute("AnimRig") ~= "Sunny" then
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local motors = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end
	if not motors.Hips then
		return
	end
	rigs[model] = {
		model = model,
		root = root,
		head = model:FindFirstChild("Head") :: BasePart?,
		feet = {
			model:FindFirstChild("LeftFoot") :: BasePart?,
			model:FindFirstChild("RightFoot") :: BasePart?,
		},
		m = motors,
		pose = {},
		seed = math.random() * 100,
		phase = 0,
		stepIndex = 0,
		lastState = "",
		stateAt = os.clock(),
		whistleUntil = 0,
		talkUntil = 0,
		stoop = 0,
		stoopTarget = 0,
		nextRay = 0,
		nextBreath = os.clock() + 4,
	}
	-- Joints might stream in after the model; pick up late ones.
	model.DescendantAdded:Connect(function(d)
		local r = rigs[model]
		if r and d:IsA("Motor6D") then
			r.m[d.Name] = d
		elseif r and d:IsA("BasePart") then
			if d.Name == "Head" then
				r.head = d
			elseif d.Name == "LeftFoot" then
				r.feet[1] = d
			elseif d.Name == "RightFoot" then
				r.feet[2] = d
			end
		end
	end)
end

local function bind(inst: Instance)
	if inst:IsA("Model") then
		task.defer(function()
			if inst.Parent and inst:GetAttribute("AnimRig") == "Sunny" then
				track(inst)
			end
		end)
	end
end

-- Footsteps -----------------------------------------------------------------------------------------

local function footstep(r: Rig, side: number, loud: number)
	local foot = r.feet[side] or r.root
	if not ctx or not ctx.Audio or (foot.Position - camPos()).Magnitude > STEP_RANGE then
		return
	end
	ctx.Audio.playAt("MonsterStep", foot, {
		Volume = 0.35 + 0.35 * loud,
		PlaybackSpeed = 0.78 + math.random() * 0.12,
		RollOffMinDistance = 6,
		RollOffMaxDistance = 60,
	})
	-- The boots never dry out: a squelch with every step.
	if Sounds.N4Squelch then
		ctx.Audio.playAt("N4Squelch", foot, {
			Volume = 0.16 + 0.14 * loud,
			PlaybackSpeed = 1.25 + math.random() * 0.25,
			RollOffMinDistance = 4,
			RollOffMaxDistance = 45,
		})
	end
end

-- Poses ----------------------------------------------------------------------------------------------

local MOVING =
	{ Patrol = true, Investigate = true, Search = true, Chase = true, Hunt = true, Pursue = true, Stalk = true }

local function poseFor(r: Rig, state: string, t: number, speed: number): { [string]: CFrame }
	local p: { [string]: CFrame } = {}
	local s = r.seed
	local age = t - r.stateAt
	local breath = math.sin(t * 1.5 + s)
	local n1 = math.noise(t * 0.35, s)
	local n2 = math.noise(t * 0.6, s + 5)
	local move = math.clamp(speed / 9, 0, 1.25)
	local runK = smooth(11, 16.5, speed)
	local ph = r.phase
	local sn, cs = math.sin(ph), math.cos(ph)

	-- Gait (legs, hips, a little of the arms): used whenever he's moving.
	local legSwing = (0.42 + 0.4 * runK) * move
	p.LeftHip = A(sn * legSwing, 0, 0)
	p.RightHip = A(-sn * legSwing, 0, 0)
	p.LeftKnee = A(-(0.06 + (0.55 + 0.65 * runK) * move * math.max(0, cs)), 0, 0)
	p.RightKnee = A(-(0.06 + (0.55 + 0.65 * runK) * move * math.max(0, -cs)), 0, 0)
	p.LeftAnkle = A(0.22 * move * math.max(0, cs) - 0.1 * move * math.max(0, -cs), 0, 0)
	p.RightAnkle = A(0.22 * move * math.max(0, -cs) - 0.1 * move * math.max(0, cs), 0, 0)
	local bob = (math.abs(sn) * (0.1 + 0.12 * runK) - 0.06) * move
	p.Hips = CFrame.new(0, bob - 0.1 * runK, 0) * A(-0.04 - 0.08 * runK * move, sn * 0.07 * move, cs * 0.035 * move)
	p.Waist = A(-0.03 + breath * 0.012 - 0.1 * runK, -sn * 0.05 * move, 0)
	p.Spine = A(-0.05 + breath * 0.02 - 0.08 * runK, -sn * 0.06 * move, 0)
	-- The head lags a beat behind each step (it's heavy, and it isn't his).
	p.Neck = A(-0.05 + math.abs(math.sin(ph - 0.5)) * 0.05 * move, n1 * 0.12, n2 * 0.05)
	-- Arms: the left swings, the right carries the hook.
	local armSwing = (0.28 + 0.5 * runK) * move
	p.LeftShoulder = A(-sn * armSwing, 0, -0.06)
	p.LeftElbow = A(0.15 + 0.25 * move + 0.9 * runK, 0, 0)
	p.LeftWrist = A(0.05, 0, 0)
	p.RightShoulder = A(sn * 0.14 * move + 0.08, 0, 0.06)
	p.RightElbow = A(0.35 + 0.1 * move, 0, 0)
	p.RightWrist = A(0, 0, 0)

	if state == "Inactive" or state == "Lurk" or state == "Idle" or (MOVING[state] and speed < 0.5) then
		-- Stood still, arms hanging, breathing; the head tips slowly to one side and back.
		p.Hips = CFrame.new(0, breath * 0.02, 0) * A(-0.02, 0, 0)
		p.Waist = A(-0.03 + breath * 0.015, 0, 0)
		p.Spine = A(-0.07 + breath * 0.025, 0, 0)
		p.Neck = A(-0.12, n1 * 0.15, math.sin(t * 0.25 + s) * 0.22)
		p.LeftShoulder = A(0, 0, -0.04)
		p.RightShoulder = A(0.06, 0, 0.05)
		p.LeftElbow = A(0.1, 0, 0)
		p.RightElbow = A(0.32, 0, 0)
	end

	if state == "Investigate" or state == "Search" then
		-- Slower, turning his whole head to look, leaning into it.
		local look = math.sin(t * 0.6 + s)
		p.Spine = (p.Spine :: CFrame) * A(-0.05, look * 0.22, 0)
		p.Neck = A(-0.04, look * 0.65 + n1 * 0.15, math.sin(t * 0.4 + s) * 0.14)
	elseif state == "Stalk" then
		-- Slow and patient, the sun cocked to one side.
		p.Spine = (p.Spine :: CFrame) * A(-0.06, 0, 0)
		p.Neck = A(-0.1, n1 * 0.1, 0.36 + n2 * 0.05)
		p.LeftShoulder = A(-sn * 0.12 * move, 0, -0.03)
	elseif state == "Watch" then
		-- Dead still, staring, the head tilting slowly from side to side.
		p.Hips = CFrame.new(0, breath * 0.015, 0)
		p.Waist = A(breath * 0.01, 0, 0)
		p.Spine = A(-0.04 + breath * 0.015, 0, 0)
		p.Neck = A(-0.03, 0, math.sin(t * 0.5 + s) * 0.42)
		p.LeftShoulder = A(0, 0, -0.03)
		p.RightShoulder = A(0.05, 0, 0.04)
		p.LeftElbow = A(0.08, 0, 0)
		p.RightElbow = A(0.3, 0, 0)
		for _, j in { "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle" } do
			p[j] = IDENT
		end
	elseif state == "Chase" or state == "Hunt" or state == "Pursue" then
		-- Running hard, the hook held across his body.
		local hard = if state == "Pursue" then 1.25 else 1
		p.Waist = A(-0.16 * hard, -sn * 0.08, 0)
		p.Spine = A(-0.12 * hard, -sn * 0.1, 0)
		p.Neck = A(0.1 + math.abs(sn) * 0.04, n1 * 0.08, 0)
		p.LeftShoulder = A(-sn * 0.85 * math.max(move, 0.6), 0, -0.1)
		p.LeftElbow = A(1.15, 0, 0)
		p.RightShoulder = YX(0.95 + sn * 0.08, 0.5, 0.05)
		p.RightElbow = A(1.1, 0, 0)
		p.RightWrist = A(-0.2, 0, 0)
	elseif state == "Reveal" then
		-- Stands tall, raises the hook over his head.
		local k = smooth(0, 1.2, age)
		p.Hips = CFrame.new(0, breath * 0.02, 0)
		p.Waist = A(0.04 * k, 0, 0)
		p.Spine = A(0.1 * k, 0, 0)
		p.Neck = A(0.12 * k, 0, math.sin(t * 0.6) * 0.1 * k)
		p.RightShoulder = A(0.06 + 2.65 * k, 0, 0.15 * k)
		p.RightElbow = A(0.32 - 0.1 * k, 0, 0)
		p.LeftShoulder = A(0.15 * k, 0, -0.35 * k)
		p.LeftElbow = A(0.25, 0, 0)
		for _, j in { "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle" } do
			p[j] = IDENT
		end
	elseif state == "Grab" or state == "Kill" then
		-- A lunge: the hook comes up, then forward and down.
		local up = smooth(0, 0.12, age)
		local down = smooth(0.12, 0.42, age)
		p.Hips = CFrame.new(0, -0.3 * down, -0.6 * down) * A(-0.12 * down, 0, 0)
		p.Waist = A(-0.32 * down, 0.1 * up, 0)
		p.Spine = A(-0.25 * down + 0.08 * up * (1 - down), 0.15 * up * (1 - down), 0)
		p.Neck = A(0.15 * down, 0, 0)
		p.RightShoulder = A(2.4 * up * (1 - down) + 0.55 * down, 0, 0.1)
		p.RightElbow = A(0.5 * (1 - down) + 0.15, 0, 0)
		p.LeftShoulder = A(1.25 * down, 0, -0.1)
		p.LeftElbow = A(0.35, 0, 0)
		p.LeftHip = A(0.6 * down, 0, 0)
		p.LeftKnee = A(-0.55 * down, 0, 0)
		p.RightHip = A(-0.4 * down, 0, 0)
		p.RightKnee = A(-0.25 * down, 0, 0)
	elseif state == "Slash" then
		-- Crouched by a tyre, stabbing down, again and again.
		local stab = math.sin(t * 7)
		p.Hips = CFrame.new(0, -1.1, 0.1) * A(-0.18, 0, 0)
		p.LeftHip = A(1.35, 0, -0.08)
		p.LeftKnee = A(-1.9, 0, 0)
		p.LeftAnkle = A(0.5, 0, 0)
		p.RightHip = A(0.35, 0, 0.06)
		p.RightKnee = A(-2.1, 0, 0)
		p.RightAnkle = A(-0.4, 0, 0)
		p.Waist = A(-0.42, 0, 0)
		p.Spine = A(-0.28 + stab * 0.04, 0.08, 0)
		p.Neck = A(-0.35, 0, 0.1)
		p.RightShoulder = A(1.55 + stab * 0.65, 0, 0.1)
		p.RightElbow = A(0.6 - stab * 0.35, 0, 0)
		p.LeftShoulder = A(0.9, 0, -0.25)
		p.LeftElbow = A(0.55, 0, 0)
	end

	-- The whistle: the left hand lifts it up under the mask (on top of whatever he's doing).
	if state == "Whistle" or t < r.whistleUntil then
		local since = if state == "Whistle" then age else 1
		local k = smooth(0, 0.35, since)
		p.LeftShoulder = IDENT:Lerp(YX(1.3, -0.75, 0), k)
		p.LeftElbow = IDENT:Lerp(A(1.95, 0, 0), k)
		p.LeftWrist = A(0.3 * k, 0, 0)
		p.Neck = (p.Neck :: CFrame):Lerp(A(0.1, 0, 0), k)
		p.Spine = (p.Spine :: CFrame) * A(0.04 + math.abs(math.sin(t * 6)) * 0.03 * k, 0, 0)
		if state == "Whistle" then
			for _, j in { "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle" } do
				p[j] = IDENT
			end
		end
	end

	-- Nodding along to whatever he's saying.
	if t < r.talkUntil then
		p.Neck = (p.Neck :: CFrame) * A(math.abs(math.sin(t * 7)) * 0.07, 0, math.sin(t * 3) * 0.06)
	end

	-- Ducking under a low beam (doors are tall enough; porch roofs and lofts sometimes aren't).
	if r.stoop > 0.01 then
		p.Waist = (p.Waist :: CFrame) * A(-0.28 * r.stoop, 0, 0)
		p.Neck = (p.Neck :: CFrame) * A(-0.3 * r.stoop, 0, 0)
	end
	return p
end

local function step(dt: number)
	local t = os.clock()
	local cam = camPos()
	for model, r in rigs do
		if not model.Parent or not r.root.Parent then
			rigs[model] = nil
			continue
		end
		local dist = (r.root.Position - cam).Magnitude
		if dist > ANIM_RANGE then
			continue
		end
		local state = model:GetAttribute("State")
			or (if model:FindFirstChildOfClass("Humanoid") then "Inactive" else "Lurk")
		if state ~= r.lastState then
			r.lastState = state
			r.stateAt = t
		end
		local v = r.root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		if r.root.Anchored then
			speed = 0
		end
		-- Gait clock: ~4.2 studs a step walking, ~6 running.
		if speed > 0.6 then
			local stride = 4.2 + 1.8 * smooth(11, 16.5, speed)
			r.phase += dt * math.pi * speed / stride
			local idx = math.floor((r.phase - math.pi / 2) / math.pi)
			if idx ~= r.stepIndex then
				r.stepIndex = idx
				footstep(r, if idx % 2 == 0 then 1 else 2, smooth(9, 18, speed))
			end
		end
		-- Low ceilings (a few times a second).
		if t > r.nextRay then
			r.nextRay = t + 0.3
			rayParams.FilterDescendantsInstances = { model }
			local hit = workspace:Raycast(r.root.Position, Vector3.new(0, 9, 0), rayParams)
			local clearance = if hit then hit.Position.Y - (r.root.Position.Y - 3.2) else 99
			r.stoopTarget = math.clamp((9.8 - clearance) / 1.6, 0, 1)
		end
		r.stoop += (r.stoopTarget - r.stoop) * math.min(1, dt * 5)
		-- Breathing behind the mask, when you're close enough to hear it.
		if t > r.nextBreath then
			r.nextBreath = t + 5 + math.random() * 5
			if
				dist < 20
				and r.head
				and ctx
				and ctx.Audio
				and state ~= "Chase"
				and state ~= "Hunt"
				and state ~= "Inactive"
			then
				ctx.Audio.playAt("N4Breath", r.head, {
					Volume = 0.45,
					PlaybackSpeed = 0.72 + math.random() * 0.1,
					RollOffMinDistance = 3,
					RollOffMaxDistance = 22,
				})
			end
		end
		local target = poseFor(r, state, t, speed)
		local fast = state == "Grab" or state == "Kill" or state == "Slash"
		local k = math.min(1, dt * (if fast then 16 else 8))
		for name, cf in target do
			local motor = r.m[name]
			if motor then
				local cur = r.pose[name] or IDENT
				local nxt = cur:Lerp(cf, k)
				r.pose[name] = nxt
				motor.Transform = nxt
			end
		end
	end
end

-- Voice: text-to-speech muffled by the papier-mâché head (a cheerful counselor voice from inside
-- a mask). Only when the rig says so (VoiceTTS = false: MonsterFX then shows subtitles only).
local function speak(text: string, head: BasePart)
	task.spawn(function()
		pcall(function()
			local holder = Instance.new("Folder")
			holder.Name = "N4Voice"
			holder.Parent = head
			local tts = Instance.new("AudioTextToSpeech")
			tts.Text = text
			tts.VoiceId = "2"
			tts.Pitch = 0.74 -- (cheerful, but far too low: something else is in that mask)
			tts.Speed = 0.84
			tts.Volume = 2.4
			local eq = Instance.new("AudioEqualizer")
			eq.LowGain = 2
			eq.MidGain = -3
			eq.HighGain = -22
			pcall(function()
				eq.MidRange = NumberRange.new(300, 1800)
			end)
			local verb = Instance.new("AudioReverb")
			pcall(function()
				verb.DecayTime = 0.5
				verb.WetLevel = -12
				verb.DryLevel = 0
			end)
			local emitter = head:FindFirstChild("N4VoiceEmitter") :: AudioEmitter?
			if not emitter then
				emitter = Instance.new("AudioEmitter")
				emitter.Name = "N4VoiceEmitter"
				emitter.Parent = head
			end
			local chain: { Instance } = { tts, eq, verb, emitter :: Instance }
			for i = 1, #chain - 1 do
				local w = Instance.new("Wire")
				w.SourceInstance = chain[i]
				w.TargetInstance = chain[i + 1]
				w.Parent = holder
			end
			for i = 1, #chain - 1 do
				chain[i].Parent = holder
			end
			tts:LoadAsync()
			tts:Play()
			task.delay(math.max(tts.TimeLength, 1) + 1.5, function()
				holder:Destroy()
			end)
		end)
	end)
end

local function rigOf(part: Instance): Rig?
	for model, r in rigs do
		if part:IsDescendantOf(model) then
			return r
		end
	end
	return nil
end

-- The "Whistle" event: three short blasts (or `blasts`), heard a long way off.
function Sunny.whistle(head: BasePart, blasts: number)
	local r = rigOf(head)
	local n = math.clamp(math.floor(blasts or 3), 1, 6)
	if r then
		r.whistleUntil = math.max(r.whistleUntil, os.clock() + n * 0.5 + 0.9)
	end
	task.spawn(function()
		task.wait(0.35)
		for i = 1, n do
			if not head.Parent then
				return
			end
			if ctx and ctx.Audio then
				ctx.Audio.playAt("N4Whistle", head, {
					Volume = 1.5,
					PlaybackSpeed = 0.97 + math.random() * 0.05,
					RollOffMode = Enum.RollOffMode.InverseTapered,
					RollOffMinDistance = 30,
					RollOffMaxDistance = 600,
				})
			end
			if i < n then
				task.wait(0.5)
			end
		end
	end)
end

function Sunny.models(): { Model }
	local out = {}
	for m in rigs do
		table.insert(out, m)
	end
	return out
end

function Sunny.init(c)
	ctx = c
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("AnimRig") == "Sunny" then
			track(d)
		end
	end
	workspace.DescendantAdded:Connect(bind)
	RunService.Stepped:Connect(function(_, dt)
		step(dt)
	end)
	Net.Event.OnClientEvent:Connect(function(kind: string, a: any, b: any)
		if kind ~= "MonsterVoice" or typeof(a) ~= "string" or typeof(b) ~= "Instance" then
			return
		end
		local r = rigOf(b)
		if not r then
			return
		end
		r.talkUntil = os.clock() + math.clamp(#a * 0.08 + 0.5, 1, 5)
		if r.model:GetAttribute("VoiceTTS") == false and b:IsA("BasePart") then
			if (b.Position - camPos()).Magnitude < 160 then
				speak(a, b)
			end
		end
	end)
	player.CharacterAdded:Connect(function()
		for _, r in rigs do
			r.nextBreath = os.clock() + 4
		end
	end)
end

return Sunny
