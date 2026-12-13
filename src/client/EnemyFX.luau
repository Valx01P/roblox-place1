-- ModuleScript → Client.EnemyFX
-- Animates the enemies made of rigid pieces (server/EnemyRig: AnimRig "Bat" / "Rat"), wherever
-- they're spawned (workspace.Minions). Each joint is a Motor6D; this sets .Transform every frame:
--   • Bat: wings beat (faster on the attack), the body bobs with each beat and tips into the
--     direction it's flying; a beat now and then glides.
--   • Rat: the tail sways in two pieces, the body scurries (a quick bob and roll) when it moves
--     and sniffs (a small head-dip of the whole body) when it stands.
-- Only within RANGE of the camera; dead ones are left as they fell.
-- Also the victim's side of a finisher (server/Minions.finisher): the camera is pulled in onto the
-- enemy's face, shaking, until it lets go ("Finisher", nil) or they die. A scripted one (its
-- `cam` "eyes") sees it from your own head instead, wherever it's holding you, and jolts on
-- each "FinisherShake" (strength, seconds held) as you hit the ground.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)

local EnemyFX = {}

local RANGE = 160

type Rig = {
	model: Model,
	kind: string,
	root: BasePart,
	joints: { [string]: Motor6D },
	phase: number,
	glideUntil: number,
	nextGlide: number,
	beat: number, -- wing phase (radians)
	tilt: Vector3,
}

local rigs: { [Model]: Rig } = {}

local function bind(model: Model)
	if rigs[model] then
		return
	end
	local kind = model:GetAttribute("AnimRig")
	if kind ~= "Bat" and kind ~= "Rat" then
		return
	end
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local joints = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			joints[d.Name] = d
		end
	end
	rigs[model] = {
		model = model,
		kind = kind :: string,
		root = root,
		joints = joints,
		phase = math.random() * 6.28,
		glideUntil = 0,
		nextGlide = os.clock() + 2 + math.random() * 4,
		beat = math.random() * 6.28,
		tilt = Vector3.zero,
	}
end

local function bat(r: Rig, dt: number, t: number, state: string)
	local v = r.root.AssemblyLinearVelocity
	local flat = Vector3.new(v.X, 0, v.Z)
	local attacking = state == "Chase"
	-- Beats per second; a glide holds the wings out, slightly raised.
	local hz = if attacking then 7.5 else 5.2
	if t > r.nextGlide and not attacking then
		r.glideUntil = t + 0.5 + math.random() * 0.7
		r.nextGlide = t + 3 + math.random() * 5
	end
	local gliding = t < r.glideUntil
	r.beat += dt * hz * math.pi * 2
	local s = math.sin(r.beat)
	local wing = if gliding then math.rad(12) else math.rad(10) + s * math.rad(if attacking then 62 else 52)
	for _, name in { "WingL", "WingR" } do
		local j = r.joints[name]
		if j then
			local side = j:GetAttribute("Side") or (if name == "WingL" then 1 else -1)
			-- (Rotating about the forward axis: +side raises the tip on either side.)
			j.Transform = CFrame.Angles(0, 0, side * wing)
		end
	end
	-- The body rises on the downstroke; tips forward into its flight.
	local scale = r.model:GetAttribute("Scale") or 0.28
	local bob = if gliding then 0 else -s * 0.35 * scale / 0.28
	local fwd = if flat.Magnitude > 1 then r.root.CFrame:VectorToObjectSpace(flat.Unit) else Vector3.zero
	local want = Vector3.new(fwd.Z * math.rad(18), 0, -fwd.X * math.rad(14)) -- pitch, -, roll
	r.tilt = r.tilt:Lerp(want, math.min(1, dt * 4))
	local root = r.joints.Root
	if root then
		local drift = math.sin(t * 1.3 + r.phase) * 0.25
		root.Transform = CFrame.new(0, bob + drift, 0) * CFrame.Angles(r.tilt.X, 0, r.tilt.Z)
	end
end

local function rat(r: Rig, dt: number, t: number, state: string)
	local v = r.root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local moving = speed > 1
	local hz = if moving then 9 + math.min(speed, 20) * 0.4 else 2.2
	r.phase += dt * hz * math.pi * 2
	local p = r.phase
	local t1, t2 = r.joints.Tail1, r.joints.Tail2
	local amp = if moving then 1 else 0.6
	if t1 then
		t1.Transform = CFrame.Angles(math.rad(4) * math.sin(p * 0.5), math.rad(14) * amp * math.sin(p * 0.5), 0)
	end
	if t2 then
		t2.Transform = CFrame.Angles(0, math.rad(24) * amp * math.sin(p * 0.5 - 0.9), 0)
	end
	local root = r.joints.Root
	if root then
		local scale = r.model:GetAttribute("Scale") or 0.14
		if moving then
			local bob = math.abs(math.sin(p)) * 0.12 * scale / 0.14
			root.Transform = CFrame.new(0, bob, 0)
				* CFrame.Angles(math.rad(3) * math.sin(p), 0, math.rad(4) * math.sin(p * 0.5))
		else
			-- Sniffing: the front dips and lifts, a little twitchy.
			local sniff = math.max(0, math.sin(t * 7 + r.phase)) * math.rad(4)
			root.Transform = CFrame.Angles(-sniff, 0, 0)
		end
	end
	if state == "Chase" and not moving then
		-- (Rearing slightly as it bites.)
		if root then
			root.Transform = root.Transform * CFrame.Angles(math.rad(8), 0, 0)
		end
	end
end

-- Finisher kill cam -----------------------------------------------------------------------------

local camConn: RBXScriptConnection?
local savedFov = 70

local function releaseCam()
	if camConn then
		camConn:Disconnect()
		camConn = nil
		local cam = workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			cam.FieldOfView = savedFov
		end
	end
end

-- Jolts on top of the build-up ("FinisherShake"): each `amp` held `hold` seconds, then dying away.
local JOLT = 0.11 -- radians of shake per unit of strength
local jolts: { { amp: number, at: number, hold: number } } = {}

local function joltNow(now: number): number
	local sum = 0
	for i = #jolts, 1, -1 do
		local j = jolts[i]
		local past = now - j.at - j.hold
		if past > 1.2 then
			table.remove(jolts, i)
		else
			sum += j.amp * (if past <= 0 then 1 else math.exp(-past * 6))
		end
	end
	return sum
end

local function killCam(head: BasePart?, dur: number?, mode: string?)
	releaseCam()
	table.clear(jolts)
	local cam = workspace.CurrentCamera
	if not head or not cam then
		return
	end
	savedFov = cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	local start = os.clock()
	local total = (dur or 2) + 1.5 -- (the server ends it first; this is only a backstop)
	local eyes = mode == "eyes"
	camConn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local t = now - start
		if not head.Parent or t > total then
			releaseCam()
			return
		end
		local j = joltNow(now) * JOLT
		local k = 0.02 + math.min(t, 2) * 0.035 + j
		local shake = CFrame.Angles(math.noise(t * 18, 1) * k, math.noise(t * 18, 2) * k, math.noise(t * 18, 3) * k)
		local char = Players.LocalPlayer.Character
		local mine = char and char:FindFirstChild("Head")
		if eyes and mine and mine:IsA("BasePart") then
			-- From your own eyes, wherever it has you, always on its face.
			local from = mine.Position
			local to = head.Position - from
			local u = if to.Magnitude > 0.1 then to.Unit else mine.CFrame.LookVector
			cam.CFrame = CFrame.lookAt(from + u * 0.45, head.Position) * shake
			cam.FieldOfView = savedFov - math.min(t, 1) * 6
			return
		end
		-- Close in on its face, the shake building as it goes.
		local front = head.CFrame * CFrame.new(0, -0.15, -(3.2 - math.min(t, 1.2) * 1.2) * head.Size.Y / 1.2)
		cam.CFrame = CFrame.lookAt(front.Position, head.Position) * shake
		cam.FieldOfView = savedFov - math.min(t, 1.4) * 14
	end)
end

function EnemyFX.init()
	Net.Event.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any)
		if kind == "Finisher" then
			if typeof(a) == "Instance" and a:IsA("BasePart") then
				killCam(a, b, if typeof(c) == "string" then c else nil)
			else
				releaseCam()
			end
		elseif kind == "FinisherShake" and camConn and typeof(a) == "number" then
			table.insert(jolts, { amp = a, at = os.clock(), hold = if typeof(b) == "number" then b else 0 })
		end
	end)
	local function watch(folder: Instance)
		for _, c in folder:GetChildren() do
			if c:IsA("Model") then
				task.defer(bind, c)
			end
		end
		folder.ChildAdded:Connect(function(c)
			if c:IsA("Model") then
				-- (Attributes and joints can land a moment after the model.)
				task.delay(0.1, bind, c)
			end
		end)
		folder.ChildRemoved:Connect(function(c)
			rigs[c :: Model] = nil
		end)
	end
	local folder = workspace:FindFirstChild("Minions")
	if folder then
		watch(folder)
	end
	workspace.ChildAdded:Connect(function(c)
		if c.Name == "Minions" and c:IsA("Folder") then
			watch(c)
		end
	end)
	local lastWarn = 0
	RunService.RenderStepped:Connect(function(dt)
		local cam = workspace.CurrentCamera
		if not cam or next(rigs) == nil then
			return
		end
		local at = cam.CFrame.Position
		local t = os.clock()
		for model, r in rigs do
			if not model.Parent then
				rigs[model] = nil
				continue
			end
			local state = model:GetAttribute("MinionState")
			if state == "Dead" then
				continue
			end
			if (r.root.Position - at).Magnitude > RANGE then
				continue
			end
			local ok, err = pcall(if r.kind == "Bat" then bat else rat, r, dt, t, tostring(state))
			if not ok and t - lastWarn > 5 then
				lastWarn = t
				warn("[EnemyFX]", err)
			end
		end
	end)
end

return EnemyFX
