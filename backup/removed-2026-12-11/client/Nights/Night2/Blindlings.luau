-- ModuleScript → Client.Nights.Night2.Blindlings
-- Animates the blindlings (Server.Nights.Night2.Blindlings, spawned through Game.Minions):
--   • a tripod skitter on six legs that turns into a scramble as they speed up
--   • listening: dead still, the blind head snapping side to side, then a twitch
--   • the mouth splitting open sideways and chattering when one is onto you
--   • a spasm when the bat lands (Hurt); the server lets the joints go limp when they die
-- Sounds up close: leg clicks as they run, and an echolocating click while they listen.
-- Only models near the camera are animated; joints are found once per model.

local RunService = game:GetService("RunService")

local Blindlings = {}

local KIND = "Blindling"
local RANGE = 110

type Rig = {
	model: Model,
	root: BasePart,
	motors: { [string]: Motor6D },
	hips: { Motor6D },
	knees: { Motor6D },
	group: { number },
	seed: number,
	phase: number,
	step: number,
	look: Vector2,
	lookGoal: Vector2,
	nextLook: number,
	nextClick: number,
	twitchLeg: number,
	twitchUntil: number,
	nextTwitch: number,
}

local rigs: { [Model]: Rig } = {}
local Audio: any
local clickBudget = 0

local function bind(model: Model)
	if rigs[model] or model:GetAttribute("Minion") ~= KIND then
		return
	end
	local root = model:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not root or not model.Parent then
		return
	end
	local motors: { [string]: Motor6D } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end
	local hips, knees, group = {}, {}, {}
	for _, side in { "L", "R" } do
		for i = 1, 3 do
			local hip, knee = motors["Hip" .. side .. i], motors["Knee" .. side .. i]
			if hip and knee then
				table.insert(hips, hip)
				table.insert(knees, knee)
				-- Tripods: L1 R2 L3 move together, R1 L2 R3 opposite.
				table.insert(group, if (side == "L") == (i % 2 == 1) then 0 else 1)
			end
		end
	end
	rigs[model] = {
		model = model,
		root = root,
		motors = motors,
		hips = hips,
		knees = knees,
		group = group,
		seed = math.random() * 100,
		phase = math.random() * 6.28,
		step = 0,
		look = Vector2.zero,
		lookGoal = Vector2.zero,
		nextLook = 0,
		nextClick = os.clock() + math.random() * 3,
		twitchLeg = 1,
		twitchUntil = 0,
		nextTwitch = os.clock() + 2 + math.random() * 4,
	}
end

local function click(name: string, at: BasePart, volume: number, pitch: number)
	if clickBudget <= 0 or not Audio then
		return
	end
	clickBudget -= 1
	Audio.playAt(name, at, { Volume = volume, PlaybackSpeed = pitch, RollOffMaxDistance = 60 })
end

local function animate(rig: Rig, dt: number, t: number, near: boolean)
	local m = rig.motors
	local state = rig.model:GetAttribute("MinionState") or "Idle"
	local v = rig.root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local amp = math.clamp(speed / 7, 0, 1.15)
	local hurt = state == "Hurt"
	local chase = state == "Chase"
	rig.phase += dt * (if speed > 0.6 then 5 + speed * 1.05 else 0)

	-- Legs.
	local twitching = t < rig.twitchUntil
	for i, hip in rig.hips do
		local ph = rig.phase + rig.group[i] * math.pi
		local swing = math.sin(ph) * 0.45 * amp
		local lift = math.max(0, math.cos(ph)) * 0.6 * amp
		if hurt then
			lift = 0.9 + math.sin(t * 47 + i) * 0.3
			swing = math.sin(t * 31 + i * 2) * 0.4
		elseif twitching and i == rig.twitchLeg then
			lift = 0.7
		end
		hip.Transform = CFrame.Angles(0, swing, lift)
		rig.knees[i].Transform = CFrame.Angles(0, 0, -lift * 0.55)
	end
	if not twitching and t > rig.nextTwitch and speed < 0.6 then
		rig.twitchLeg = math.random(1, math.max(1, #rig.hips))
		rig.twitchUntil = t + 0.12
		rig.nextTwitch = t + 1.5 + math.random() * 5
	end

	-- Body: a low bob while running, pitched down on the hunt, writhing when hit.
	local body = m.Body
	if body then
		local bob = math.abs(math.sin(rig.phase)) * 0.09 * amp
		local pitch = if chase then -0.14 else 0
		body.Transform = if hurt
			then CFrame.Angles(0.35 * math.sin(t * 38), 0, 0.3 * math.sin(t * 29))
			else CFrame.new(0, bob, 0) * CFrame.Angles(pitch, 0, math.sin(rig.phase) * 0.07 * amp)
	end

	-- Head: listening sweeps when still, low and steady when it's onto you.
	local neck = m.Neck
	if neck then
		if t > rig.nextLook then
			rig.nextLook = t + (if chase then 0.25 else 0.6 + math.random() * 1.8)
			rig.lookGoal = if chase
				then Vector2.new((math.random() - 0.5) * 0.25, -0.1)
				else Vector2.new((math.random() - 0.5) * 1.5, (math.random() - 0.3) * 0.6)
		end
		-- Snappy, not smooth: they jerk their heads around.
		rig.look = rig.look:Lerp(rig.lookGoal, math.min(1, dt * (if chase then 10 else 22)))
		local tilt = math.sin(t * 0.7 + rig.seed) * 0.25
		neck.Transform = CFrame.Angles(rig.look.Y, rig.look.X, if chase then 0 else tilt)
	end

	-- The split mouth.
	local open = if chase
		then 0.4 + 0.28 * math.sin(t * 27 + rig.seed)
		elseif hurt then 0.75
		else math.max(0, rig.nextClick - t - 2.6) * 1.5
	open = math.clamp(open, 0, 0.8)
	if m.JawL then
		m.JawL.Transform = CFrame.Angles(0, open, 0)
	end
	if m.JawR then
		m.JawR.Transform = CFrame.Angles(0, -open, 0)
	end

	-- Tail.
	local sway = math.sin(t * 2.3 + rig.seed) * 0.2 + math.sin(rig.phase) * 0.35 * amp
	if m.Tail1 then
		m.Tail1.Transform = CFrame.Angles(0.05, sway, 0)
	end
	if m.Tail2 then
		m.Tail2.Transform = CFrame.Angles(0, sway * 1.3, 0)
	end

	-- Sound: a click per footfall while running, an echolocating click while listening.
	if near then
		local stepNow = math.floor(rig.phase / math.pi)
		if speed > 3 and stepNow ~= rig.step then
			click("N2Click", rig.root, 0.22, 2.1 + math.random() * 0.5)
		end
		rig.step = stepNow
		if t > rig.nextClick and not chase then
			rig.nextClick = t + 2.8 + math.random() * 3.5
			click("N2Click2", rig.root, 0.4, 2.6 + math.random() * 0.4)
		end
	end
end

function Blindlings.init(audio: any)
	Audio = audio
	local function watch(folder: Instance)
		for _, c in folder:GetChildren() do
			if c:IsA("Model") then
				task.spawn(bind, c)
			end
		end
		folder.ChildAdded:Connect(function(c)
			if c:IsA("Model") then
				-- Attributes may land a moment after the model.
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
		clickBudget = math.min(4, clickBudget + dt * 12)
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
				local ok, err = pcall(animate, rig, dt, t, d < 45)
				if not ok then
					warn("[Night2] blindling:", err)
					rigs[model] = nil
				end
			end
		end
	end)
end

return Blindlings
