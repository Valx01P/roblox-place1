-- ModuleScript → Client.Nights.Night3.Demon
-- Brings the Unlit (server rig: Server.Nights.Night3.Rig) to life on every client: Motor6D
-- Transforms set each Stepped from its State attribute and speed. It never walks: it glides,
-- robe panels swaying, arms hanging to the floor, head on its long neck sweeping side to side.
--
--   Inactive  knelt in the pit, bowed, breathing      Rising    unfolds and stands, head last
--   Patrol    glide, slow head sweep, the odd twitch   Stare     dead still, head tilting
--   Chase     pitched forward, arms reaching           Repelled  recoils, arm up against the light
--   Snuff     stoops to the flames, jaw wide           Kill      lunges
--
-- It stoops under low ceilings (antlers ~12.6 up) and its jaw works while it speaks. Its voice
-- is text-to-speech pushed down and through distortion and a long reverb.

local Net = require(game:GetService("ReplicatedStorage").Shared.Net)
local RunService = game:GetService("RunService")

local Demon = {}

type Rig = {
	model: Model,
	root: BasePart,
	head: BasePart,
	m: { [string]: Motor6D },
	seed: number,
	pose: { [string]: CFrame },
	rise0: number?,
	lastState: string,
	stateAt: number,
	stoop: number,
	stoopTarget: number,
	nextRay: number,
	twitchAt: number,
	twitch: number,
	glow: PointLight?,
	core: BasePart?,
	eyes: { BasePart },
}

local rig: Rig? = nil
local talkUntil = 0

local function find(model: Model): Rig?
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = model:FindFirstChild("Head", true) :: BasePart?
	if not root or not head then
		return nil
	end
	local motors = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end
	if not motors.Hips or not motors.Neck then
		return nil
	end
	local eyes = {}
	for _, d in head:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Eye" then
			table.insert(eyes, d)
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Eye" and not table.find(eyes, d) then
			table.insert(eyes, d)
		end
	end
	local core = model:FindFirstChild("Core", true) :: BasePart?
	return {
		model = model,
		root = root,
		head = head,
		m = motors,
		seed = math.random() * 100,
		pose = {},
		rise0 = nil,
		lastState = "",
		stateAt = os.clock(),
		stoop = 0,
		stoopTarget = 0,
		nextRay = 0,
		twitchAt = os.clock() + 3,
		twitch = 0,
		glow = core and core:FindFirstChildOfClass("PointLight")
			or model:FindFirstChild("CoreGlow", true) :: PointLight?,
		core = core,
		eyes = eyes,
	}
end

local function A(x: number, y: number, z: number): CFrame
	return CFrame.Angles(x, y, z)
end

local IDENT = CFrame.identity
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- Target pose for this frame: joint name → Transform.
local function poseFor(r: Rig, state: string, t: number, speed: number): { [string]: CFrame }
	local p: { [string]: CFrame } = {}
	local s = r.seed
	local n1 = math.noise(t * 0.4, s)
	local n2 = math.noise(t * 0.7, s + 3)
	local breath = math.sin(t * 1.3)
	local move = math.clamp(speed / 16, 0, 1.4)
	local age = t - r.stateAt

	-- Defaults: the glide.
	local bob = math.sin(t * 2.2) * 0.12 * move
	p.Hips = CFrame.new(0, bob, 0) * A(-0.05 - 0.12 * move, n1 * 0.06, math.sin(t * 1.1) * 0.03)
	p.Waist = A(-0.06 + breath * 0.02, 0, 0)
	p.Spine = A(-0.08 + breath * 0.03, n2 * 0.08, 0)
	p.Neck = A(-0.15, n1 * 0.5, 0)
	p.Neck2 = A(0.1 + n2 * 0.1, n1 * 0.25, n2 * 0.12)
	p.Jaw = IDENT
	local swing = math.sin(t * 1.6) * (0.06 + 0.12 * move)
	p.LeftShoulder = A(0.12 * move + swing, 0, -0.06)
	p.RightShoulder = A(0.12 * move - swing, 0, 0.06)
	p.LeftElbow = A(-0.12, 0, 0)
	p.RightElbow = A(-0.12, 0, 0)
	p.LeftWrist = A(-0.1, 0, 0)
	p.RightWrist = A(-0.1, 0, 0)
	local curl = 0.25 + math.sin(t * 0.9 + s) * 0.1
	for f = 1, 4 do
		p["LeftFinger" .. f] = A(-curl - f * 0.04, 0, 0)
		p["RightFinger" .. f] = A(-curl - f * 0.04, 0, 0)
	end

	if state == "Inactive" or state == "Dormant" then
		-- Knelt in the pit, folded over, its face to the floor.
		p.Hips = CFrame.new(0, -2.3 + breath * 0.05, 0.6) * A(-0.75, 0, 0)
		p.Waist = A(-0.35, 0, 0)
		p.Spine = A(-0.3 + breath * 0.04, 0, 0)
		p.Neck = A(-0.5, 0, 0)
		p.Neck2 = A(-0.35, 0, n1 * 0.05)
		p.LeftShoulder = A(-0.9, 0, -0.25)
		p.RightShoulder = A(-0.9, 0, 0.25)
		p.LeftElbow = A(-0.4, 0, 0)
		p.RightElbow = A(-0.4, 0, 0)
		p.LeftWrist = A(0.9, 0, 0)
		p.RightWrist = A(0.9, 0, 0)
	elseif state == "Rising" then
		-- Unfolds over ~5 s: body first, then the arms, the head snaps up last.
		local k = math.clamp(age / 4.2, 0, 1)
		local e = k * k * (3 - 2 * k)
		local h = math.clamp((age - 3.6) / 0.35, 0, 1)
		p.Hips = CFrame.new(0, -2.3 * (1 - e), 0.6 * (1 - e))
			* A(-0.75 * (1 - e), 0, math.sin(age * 9) * 0.02 * (1 - e))
		p.Waist = A(-0.35 * (1 - e) + 0.1 * e, 0, 0)
		p.Spine = A(-0.3 * (1 - e) + 0.12 * e, 0, 0)
		p.Neck = A(-0.5 * (1 - h) + 0.2 * h, 0, 0)
		p.Neck2 = A(-0.35 * (1 - h) + 0.15 * h, 0, (1 - h) * 0.3)
		local arms = math.clamp((age - 1.5) / 2, 0, 1)
		p.LeftShoulder = A(-0.9 * (1 - arms), 0, -0.25 - 0.6 * arms * (1 - h))
		p.RightShoulder = A(-0.9 * (1 - arms), 0, 0.25 + 0.6 * arms * (1 - h))
		p.Jaw = A(0.5 * h * (1 - math.clamp(age - 4.4, 0, 1)), 0, 0)
	elseif state == "Stare" then
		-- Utterly still, the skull tipping slowly sideways.
		local k = math.clamp(age / 1.1, 0, 1)
		p.Hips = A(-0.04, 0, 0)
		p.Waist = A(-0.05, 0, 0)
		p.Spine = A(-0.12, 0, 0)
		p.Neck = A(-0.25, 0, 0)
		p.Neck2 = A(0.15, 0, 0.55 * k)
		p.Jaw = A(0.18 * k, 0, 0)
		p.LeftShoulder = A(0, 0, -0.04)
		p.RightShoulder = A(0, 0, 0.04)
	elseif state == "Chase" or state == "Kill" or state == "Hunt" then
		local lunge = if state == "Kill" then math.clamp(age / 0.25, 0, 1) else 0
		local reach = if state == "Hunt" then 0.6 else 1
		p.Hips = CFrame.new(0, bob, 0) * A(-0.28 * reach - 0.2 * lunge, n1 * 0.08, math.sin(t * 6) * 0.03)
		p.Waist = A(-0.2 * reach, 0, 0)
		p.Spine = A(-0.22 * reach - 0.15 * lunge, n2 * 0.06, 0)
		p.Neck = A(-0.15, n1 * 0.15, 0)
		p.Neck2 = A(0.35 * reach + 0.2 * lunge, 0, math.sin(t * 13) * 0.04)
		p.Jaw = A(0.35 + 0.3 * lunge + math.abs(math.sin(t * 7)) * 0.15, 0, 0)
		local claw = math.sin(t * 5.5) * 0.25
		p.LeftShoulder = A(-1.25 * reach - 0.4 * lunge + claw, 0.2, -0.25)
		p.RightShoulder = A(-1.25 * reach - 0.4 * lunge - claw, -0.2, 0.25)
		p.LeftElbow = A(-0.35 + claw * 0.5, 0, 0)
		p.RightElbow = A(-0.35 - claw * 0.5, 0, 0)
		for f = 1, 4 do
			p["LeftFinger" .. f] = A(0.25 - f * 0.05, 0, 0)
			p["RightFinger" .. f] = A(0.25 - f * 0.05, 0, 0)
		end
	elseif state == "Repelled" then
		-- Recoils from the light: leans back, an arm thrown across its face, trembling.
		local shake = math.sin(t * 31) * 0.03
		p.Hips = A(0.1, 0, shake)
		p.Waist = A(0.12, 0, 0)
		p.Spine = A(0.14 + shake, 0.25, 0)
		p.Neck = A(-0.1, -0.4, 0)
		p.Neck2 = A(-0.2, -0.3, 0.2)
		p.Jaw = A(0.25 + math.abs(math.sin(t * 9)) * 0.15, 0, 0)
		p.LeftShoulder = A(-2.3, 0.3, -0.6)
		p.LeftElbow = A(-1.5, 0, 0)
		p.RightShoulder = A(-0.6 + shake * 4, 0, 0.5)
		p.RightElbow = A(-0.5, 0, 0)
		for f = 1, 4 do
			p["LeftFinger" .. f] = A(0.3, 0, 0)
			p["RightFinger" .. f] = A(-0.6, 0, 0)
		end
	elseif state == "Snuff" then
		-- Bends to the circle and breathes the flames out.
		local k = math.clamp(age / 0.8, 0, 1)
		p.Hips = A(-0.35 * k, 0, 0)
		p.Waist = A(-0.3 * k, 0, 0)
		p.Spine = A(-0.3 * k, 0, 0)
		p.Neck = A(-0.25 * k, 0, 0)
		p.Neck2 = A(-0.1 * k, 0, 0)
		p.Jaw = A(0.65 * k, 0, 0)
		p.LeftShoulder = A(-0.5 * k, 0, -0.4)
		p.RightShoulder = A(-0.5 * k, 0, 0.4)
	elseif state == "Investigate" or state == "Search" then
		-- Head cocked, listening.
		p.Neck = A(-0.2, n1 * 0.9, 0)
		p.Neck2 = A(0.15, n2 * 0.3, 0.3 * math.sin(t * 0.5 + s))
	end

	-- A sudden twitch of the skull now and then (not while dormant or staring).
	if state ~= "Inactive" and state ~= "Stare" and state ~= "Rising" then
		if t > r.twitchAt then
			r.twitchAt = t + 2.5 + math.random() * 5
			r.twitch = 1
		end
		if r.twitch > 0.01 then
			p.Neck2 = (p.Neck2 or IDENT) * A(0, r.twitch * 0.35, r.twitch * 0.5)
		end
	end
	-- Jaw while it speaks.
	if t < talkUntil then
		p.Jaw = A(0.2 + math.abs(math.sin(t * 11)) * 0.45, 0, 0)
	end
	-- Skirt panels: sway, flutter with speed, drag behind it.
	for i = 1, 6 do
		local a = (i - 1) / 6 * math.pi * 2
		local flutter = math.sin(t * (3 + move * 6) + i * 1.7) * (0.04 + 0.1 * move)
		local out = Vector3.new(math.cos(a), 0, -math.sin(a)) -- tangent: rotating about it flares the panel
		p["Skirt" .. i] = CFrame.fromAxisAngle(out, 0.08 * move + flutter) * A(-0.28 * move, 0, flutter * 0.4)
	end
	-- Stoop under low ceilings.
	if r.stoop > 0.01 and state ~= "Inactive" then
		p.Waist = (p.Waist :: CFrame) * A(-0.35 * r.stoop, 0, 0)
		p.Spine = (p.Spine :: CFrame) * A(-0.3 * r.stoop, 0, 0)
		p.Neck = (p.Neck :: CFrame) * A(-0.25 * r.stoop, 0, 0)
	end
	return p
end

local function step(dt: number)
	local r = rig
	if not r then
		return
	end
	if not r.model.Parent or not r.root.Parent then
		rig = nil
		return
	end
	local t = os.clock()
	local state = r.model:GetAttribute("State") or "Inactive"
	if state ~= r.lastState then
		r.lastState = state
		r.stateAt = t
	end
	local v = r.root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	-- Low ceilings (every quarter second).
	if t > r.nextRay then
		r.nextRay = t + 0.25
		rayParams.FilterDescendantsInstances = { r.model }
		local hit = workspace:Raycast(r.root.Position, Vector3.new(0, 14, 0), rayParams)
		local clearance = if hit then hit.Position.Y - (r.root.Position.Y - 3.5) else 99
		r.stoopTarget = math.clamp((13.2 - clearance) / 4, 0, 1)
	end
	r.stoop += (r.stoopTarget - r.stoop) * math.min(1, dt * 4)
	r.twitch *= math.exp(-dt * 7)
	local target = poseFor(r, state, t, speed)
	local k = math.min(1, dt * (if state == "Rising" or state == "Kill" then 14 else 7))
	for name, cf in target do
		local motor = r.m[name]
		if motor then
			local cur = r.pose[name] or IDENT
			local nxt = cur:Lerp(cf, k)
			r.pose[name] = nxt
			motor.Transform = nxt
		end
	end
	-- The core and eyes burn brighter when it hunts.
	local hot = if state == "Chase"
			or state == "Kill"
			or state == "Hunt"
		then 1
		elseif state == "Stare" then 0.8
		else 0.35
	if r.glow then
		r.glow.Brightness = 0.6 + hot * 1.6 + math.noise(t * 3, r.seed) * 0.3
	end
	for _, e in r.eyes do
		e.Transparency = if state == "Inactive" then 0.6 else 0
	end
end

-- Its voice: TTS pitched down hard, a little torn, and a long tail of echo.
local function speak(text: string, head: BasePart)
	task.spawn(function()
		pcall(function()
			local tts = Instance.new("AudioTextToSpeech")
			tts.Text = text
			tts.VoiceId = "1"
			tts.Pitch = 0.62
			tts.Speed = 0.72
			tts.Volume = 2.6
			local chain: { Instance } = { tts }
			local shifter = Instance.new("AudioPitchShifter")
			shifter.Pitch = 0.72
			table.insert(chain, shifter)
			local dist = Instance.new("AudioDistortion")
			dist.Level = 0.28
			table.insert(chain, dist)
			local verb = Instance.new("AudioReverb")
			pcall(function()
				verb.DecayTime = 3.2
				verb.WetLevel = -4
				verb.DryLevel = -2
			end)
			table.insert(chain, verb)
			local emitter = head:FindFirstChild("N3VoiceEmitter") :: AudioEmitter?
			if not emitter then
				emitter = Instance.new("AudioEmitter")
				emitter.Name = "N3VoiceEmitter"
				emitter.Parent = head
			end
			table.insert(chain, emitter :: Instance)
			local holder = Instance.new("Folder")
			holder.Name = "N3Voice"
			holder.Parent = head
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
			task.delay(math.max(tts.TimeLength, 1) + 3.5, function()
				holder:Destroy()
			end)
		end)
	end)
end

function Demon.model(): Model?
	return rig and rig.model
end

function Demon.head(): BasePart?
	return rig and rig.head
end

function Demon.state(): string?
	return rig and rig.model:GetAttribute("State")
end

local function bind(m: Instance)
	if not m:IsA("Model") or m:GetAttribute("AnimRig") ~= "Unlit" then
		return
	end
	task.wait(0.3)
	if m.Parent then
		rig = find(m)
	end
end

function Demon.init(ctx)
	for _, c in workspace:GetChildren() do
		task.spawn(bind, c)
	end
	workspace.ChildAdded:Connect(function(c)
		task.spawn(bind, c)
	end)
	RunService.Stepped:Connect(function(_, dt)
		step(dt)
	end)
	Net.Event.OnClientEvent:Connect(function(kind: string, a: any, b: any)
		if kind ~= "MonsterVoice" then
			return
		end
		local r = rig
		if not r or typeof(b) ~= "Instance" or not b:IsDescendantOf(r.model) or typeof(a) ~= "string" then
			return
		end
		talkUntil = os.clock() + math.clamp(#a * 0.085 + 0.5, 1, 5)
		local cam = workspace.CurrentCamera
		if cam and (r.head.Position - cam.CFrame.Position).Magnitude < 160 then
			speak(a, r.head)
			if ctx and ctx.Audio then
				ctx.Audio.playAt(
					"N3Growl",
					r.head,
					{ Volume = 0.9, PlaybackSpeed = 0.7 + math.random() * 0.1, RollOffMaxDistance = 120 }
				)
			end
		end
	end)
end

return Demon
