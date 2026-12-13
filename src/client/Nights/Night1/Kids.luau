-- ModuleScript → Client.Nights.Night1.Kids
-- Class 2B (Server.Nights.Night1.Classmates, spawned through Game.Minions).
-- The GhostKid body (AnimRig "Enemy") animates itself on the server (EnemyRig.animate: walk / run
-- / idle, a dead stop while lit); all this adds is the head: frozen in your beam, it keeps
-- turning to follow YOU (its Neck joint's Transform, after the Animator has posed it).
-- The primitive fallback kid is posed here, Motor6D by Motor6D:
--   • stop-motion: poses only change ~8 times a second, so they move like a film with frames
--     missing. Walking is a stiff-kneed shuffle; running, the long arms reach out in front
--   • the head: tilts that snap to a new angle, now and then a full sideways crick
--   • lit (Frozen): the body stops dead mid-step, but the head keeps turning to follow YOU
--   • Hurt: a spasm. Dead: the server lets the joints go, the body stays where it fell
-- Both: a whisper now and then (text-to-speech, a child's voice) from one that's close and onto someone.

local RunService = game:GetService("RunService")

local Kids = {}

local KIND = "Classmate"
local RANGE = 120
local FPS = 8

type Rig = {
	model: Model,
	root: BasePart,
	head: BasePart?,
	r15: boolean, -- a skinned body that animates itself: only the frozen head turn + whispers here
	neck: Instance?, -- (r15) its Neck joint: a Motor6D or an AnimationConstraint
	neckBase: CFrame?, -- (r15) the Animator's neck pose when it froze
	headUp: number, -- how far the head sits above the root
	motors: { [string]: Motor6D },
	seed: number,
	phase: number,
	frame: number,
	pose: { [string]: CFrame },
	tilt: Vector3,
	nextTilt: number,
	look: number,
	nextWhisper: number,
	frozenAt: { [string]: CFrame }?,
}

local rigs: { [Model]: Rig } = {}
local Audio: any
local whisperBudget = 1
-- What a kid whispers when it's right behind you.
local WHISPERS = { "Tag.", "You're it.", "Found you.", "Don't run.", "Stay.", "Shh." }

local JOINTS = { "Waist", "Neck", "ShoulderL", "ShoulderR", "ElbowL", "ElbowR", "HipL", "HipR", "KneeL", "KneeR" }

local function bind(model: Model)
	if rigs[model] or model:GetAttribute("Minion") ~= KIND then
		return
	end
	local root = model:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not root or not model.Parent then
		return
	end
	-- (Any body EnemyRig made carries AnimRig; the primitive kid has none.)
	local r15 = model:GetAttribute("AnimRig") ~= nil
	local motors: { [string]: Motor6D } = {}
	local neck: Instance? = nil
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
		if r15 and d.Name == "Neck" and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
			neck = d
		end
	end
	if r15 then
		table.clear(motors) -- (never pose a skinned body's joints here)
	end
	local head = model:FindFirstChild("Head") :: BasePart?
	rigs[model] = {
		model = model,
		root = root,
		head = head,
		r15 = r15,
		neck = neck,
		neckBase = nil,
		headUp = if r15 and head then math.clamp(head.Position.Y - root.Position.Y, 0.5, 4) else 2.6,
		motors = motors,
		seed = math.random() * 100,
		phase = math.random() * 6.28,
		frame = -1,
		pose = {},
		tilt = Vector3.zero,
		nextTilt = 0,
		look = 0,
		nextWhisper = os.clock() + 2 + math.random() * 4,
		frozenAt = nil,
	}
end

-- A new key pose (called at FPS, not every frame).
local function pose(rig: Rig, t: number, speed: number, state: string): { [string]: CFrame }
	local out = {}
	local chase = state == "Chase"
	local amp = math.clamp(speed / 9, 0, 1.2)
	local ph = rig.phase
	local swing = math.sin(ph) * 0.75 * amp
	-- Legs: hips swing, the knees barely bend (a stiff, wrong walk).
	out.HipL = CFrame.Angles(swing, 0, 0)
	out.HipR = CFrame.Angles(-swing, 0, 0)
	out.KneeL = CFrame.Angles(-math.max(0, math.sin(ph + 1.2)) * 0.5 * amp, 0, 0)
	out.KneeR = CFrame.Angles(-math.max(0, math.sin(ph + 1.2 + math.pi)) * 0.5 * amp, 0, 0)
	-- Body: hunched and lurching side to side.
	local lean = if chase then -0.32 else -0.08
	out.Waist =
		CFrame.Angles(lean + math.abs(math.sin(ph)) * 0.06 * amp, math.sin(ph) * 0.12 * amp, math.sin(ph) * 0.1 * amp)
	if chase then
		-- Arms out in front, reaching, fingers first.
		local w = math.sin(t * 9 + rig.seed) * 0.12
		out.ShoulderL = CFrame.Angles(1.45 + w, 0, 0.12)
		out.ShoulderR = CFrame.Angles(1.5 - w, 0, -0.12)
		out.ElbowL = CFrame.Angles(0.15, 0, 0)
		out.ElbowR = CFrame.Angles(0.1, 0, 0)
	else
		-- Hanging, swinging a little out of step with the legs.
		out.ShoulderL = CFrame.Angles(-swing * 0.4, 0, 0.06)
		out.ShoulderR = CFrame.Angles(swing * 0.4, 0, -0.06)
		out.ElbowL = CFrame.Angles(0.12, 0, 0)
		out.ElbowR = CFrame.Angles(0.12, 0, 0)
	end
	-- Head: snapping to a new tilt every so often; sometimes the full crick to one side.
	if t > rig.nextTilt then
		local r = math.random()
		if r < 0.12 then
			rig.tilt = Vector3.new(-0.1, 0, (if math.random() < 0.5 then -1 else 1) * 1.15)
		else
			rig.tilt =
				Vector3.new((math.random() - 0.5) * 0.4, (math.random() - 0.5) * 0.9, (math.random() - 0.5) * 0.8)
		end
		rig.nextTilt = t + (if chase then 0.6 + math.random() * 0.8 else 1 + math.random() * 2.5)
	end
	local tilt = if chase then rig.tilt * Vector3.new(0.4, 0.2, 0.7) else rig.tilt
	out.Neck = CFrame.Angles(tilt.X - lean * 0.6, tilt.Y, tilt.Z)
	return out
end

local function hurtPose(t: number): { [string]: CFrame }
	local function j(a: number, b: number): number
		return math.sin(t * 41 + a) * b
	end
	return {
		Waist = CFrame.Angles(j(1, 0.3), j(2, 0.2), j(3, 0.25)),
		Neck = CFrame.Angles(j(4, 0.5), j(5, 0.6), j(6, 0.9)),
		ShoulderL = CFrame.Angles(j(7, 1.2), 0, 0.3),
		ShoulderR = CFrame.Angles(j(8, 1.2), 0, -0.3),
		ElbowL = CFrame.Angles(math.abs(j(9, 1)), 0, 0),
		ElbowR = CFrame.Angles(math.abs(j(10, 1)), 0, 0),
		HipL = CFrame.Angles(j(11, 0.4), 0, 0),
		HipR = CFrame.Angles(j(12, 0.4), 0, 0),
		KneeL = CFrame.Angles(-0.3, 0, 0),
		KneeR = CFrame.Angles(-0.3, 0, 0),
	}
end

-- Frozen: keep the body's last pose, but turn the head to the camera (as far as a neck goes,
-- and a bit further than it should).
local function trackHead(rig: Rig, camPos: Vector3, dt: number): CFrame
	local root = rig.root
	local rel = root.CFrame:PointToObjectSpace(camPos)
	local yaw = math.clamp(math.atan2(-rel.X, -rel.Z), -1.9, 1.9)
	local flat = Vector2.new(rel.X, rel.Z).Magnitude
	local pitch = math.clamp(math.atan2(rel.Y - rig.headUp, flat), -0.6, 0.6)
	-- Slow, then a jerk to catch up.
	local diff = yaw - rig.look
	rig.look += if math.abs(diff) > 0.5 then diff * math.min(1, dt * 14) else diff * math.min(1, dt * 1.6)
	return CFrame.Angles(pitch, rig.look, rig.tilt.Z * 0.6)
end

-- Close, and onto someone: now and then a whisper.
local function whisper(rig: Rig, t: number, near: boolean, state: string)
	if near and Audio and state == "Chase" and t > rig.nextWhisper and whisperBudget >= 1 then
		whisperBudget -= 1
		rig.nextWhisper = t + 6 + math.random() * 6
		local voice = table.clone(Audio.GHOST_CHILD)
		voice.Pitch += math.random() * 0.08
		voice.Volume = 0.5
		Audio.speak(WHISPERS[math.random(#WHISPERS)], rig.head or rig.root, voice)
	end
end

local function animate(rig: Rig, dt: number, t: number, camPos: Vector3, near: boolean)
	local model = rig.model
	local state = model:GetAttribute("MinionState") or "Idle"
	if rig.r15 then
		-- (It animates itself: see trackR15.)
		whisper(rig, t, near, state)
		return
	end
	local frozen = model:GetAttribute("Frozen") == true
	local v = rig.root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local m = rig.motors

	if frozen then
		-- Mid-step, perfectly still. Only the head moves.
		for name, cf in rig.pose do
			if name ~= "Neck" and m[name] then
				m[name].Transform = cf
			end
		end
		if m.Neck then
			m.Neck.Transform = trackHead(rig, camPos, dt)
		end
		return
	end

	rig.phase += dt * (if speed > 0.5 then 3 + speed * 0.75 else 0)
	local fps = if state == "Chase" then FPS + 3 else FPS
	local frame = math.floor((t + rig.seed) * fps)
	if frame ~= rig.frame then
		rig.frame = frame
		rig.pose = if state == "Hurt" then hurtPose(t) else pose(rig, t, speed, state)
		rig.look = 0
	end
	for _, name in JOINTS do
		local joint, cf = m[name], rig.pose[name]
		if joint and cf then
			joint.Transform = cf
		end
	end

	whisper(rig, t, near, state)
end

-- A skinned kid (r15), lit: the Animator holds the body in its dead stop; the head turns after
-- you on top of that frozen pose (run after the Animator, in PreSimulation). Unlit again, the
-- neck goes back to the Animator's pose.
local function trackR15(rig: Rig, dt: number, camPos: Vector3, near: boolean)
	local neck = rig.neck
	if not neck then
		return
	end
	local joint = neck :: any
	local frozen = near and rig.model:GetAttribute("Frozen") == true and rig.model:GetAttribute("MinionState") ~= "Dead"
	if frozen then
		if not rig.neckBase then
			rig.neckBase = joint.Transform
			rig.look = 0
		end
		joint.Transform = (rig.neckBase :: CFrame) * trackHead(rig, camPos, dt)
	elseif rig.neckBase then
		joint.Transform = rig.neckBase
		rig.neckBase = nil
	end
end

function Kids.init(audio: any)
	Audio = audio
	local function watch(folder: Instance)
		for _, c in folder:GetChildren() do
			if c:IsA("Model") then
				task.spawn(bind, c)
			end
		end
		folder.ChildAdded:Connect(function(c)
			if c:IsA("Model") then
				task.delay(0.1, bind, c)
			end
		end)
		folder.ChildRemoved:Connect(function(c)
			rigs[c :: Model] = nil
		end)
	end
	local existing = workspace:FindFirstChild("Minions")
	if existing then
		watch(existing)
	end
	workspace.ChildAdded:Connect(function(c)
		if c.Name == "Minions" and c:IsA("Folder") then
			watch(c)
		end
	end)

	-- The skinned kids' heads, after the Animator has posed them this frame.
	RunService.PreSimulation:Connect(function(dt)
		if next(rigs) == nil then
			return
		end
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local at = cam.CFrame.Position
		for model, rig in rigs do
			if rig.r15 and rig.neck and model.Parent then
				local ok, err = pcall(trackR15, rig, dt, at, (rig.root.Position - at).Magnitude < 60)
				if not ok then
					warn("[Night1] kid head:", err)
					rig.neck = nil
				end
			end
		end
	end)

	RunService.RenderStepped:Connect(function(dt)
		if next(rigs) == nil then
			return
		end
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local at = cam.CFrame.Position
		local t = os.clock()
		whisperBudget = math.min(2, whisperBudget + dt * 0.2)
		for model, rig in rigs do
			if not model.Parent then
				rigs[model] = nil
				continue
			end
			if model:GetAttribute("MinionState") == "Dead" then
				continue
			end
			local d = (rig.root.Position - at).Magnitude
			if d < RANGE then
				local ok, err = pcall(animate, rig, dt, t, at, d < 50)
				if not ok then
					warn("[Night1] kid:", err)
					rigs[model] = nil
				end
			end
		end
	end)
end

return Kids
