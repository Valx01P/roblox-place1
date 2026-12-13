-- ModuleScript → Client.Nights.Night3.Husks
-- Animates the Choir's husks (server: Night3.Husks via Game.Minions): a low, scuttling crawl on
-- diagonal limb pairs, the hooded head cocking and twitching as if listening, a flinch when a
-- bat lands. While they wander they hum the hymn, softly and slightly off; the humming stops
-- dead when one spots you (then it shrieks).

local RunService = game:GetService("RunService")

local Husks = {}

type Husk = {
	model: Model,
	root: BasePart?,
	motors: { [string]: Motor6D },
	phase: number,
	seed: number,
	twitch: CFrame,
	nextTwitch: number,
	hum: Sound?,
	humVol: number,
}

local list: { [Model]: Husk } = {}
local Audio: any

local HUM_VOLUME = 0.32
local ANIM_RANGE = 150

local function track(model: Instance)
	if not model:IsA("Model") or list[model] or model:GetAttribute("Minion") ~= "Husk" then
		return
	end
	local motors = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end
	local h: Husk = {
		model = model,
		root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") :: BasePart?,
		motors = motors,
		phase = math.random() * 6,
		seed = math.random() * 100,
		twitch = CFrame.new(),
		nextTwitch = os.clock() + math.random() * 2,
		hum = nil,
		humVol = 0,
	}
	local head = model:FindFirstChild("Head")
	if Audio and head and head:IsA("BasePart") then
		h.hum = Audio.loopAt("N3HuskHum", head, {
			Volume = 0,
			PlaybackSpeed = 0.5 + math.random() * 0.12,
			RollOffMinDistance = 4,
			RollOffMaxDistance = 46,
		})
	end
	list[model] = h
end

local function set(h: Husk, name: string, target: CFrame, k: number)
	local m = h.motors[name]
	if m then
		m.Transform = m.Transform:Lerp(target, k)
	end
end

local function update(dt: number)
	local t = os.clock()
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	for model, h in list do
		if not model.Parent then
			list[model] = nil
			continue
		end
		local root = h.root
		if not root then
			continue
		end
		local state = model:GetAttribute("MinionState") or "Idle"
		-- The hum: on while it wanders, gone the moment it's after someone (or dead).
		if h.hum then
			local want = if state == "Idle" then HUM_VOLUME else 0
			h.humVol += (want - h.humVol) * math.min(1, dt * (if want > h.humVol then 1.5 else 8))
			h.hum.Volume = h.humVol
		end
		if state == "Dead" then
			-- Its joints go limp on the server; leave them be.
			continue
		end
		if (root.Position - camPos).Magnitude > ANIM_RANGE then
			continue
		end
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local move = math.clamp(speed / 12, 0, 1.3)
		h.phase += dt * (1.5 + speed * 0.95)
		local s = math.sin(h.phase)
		local k = math.min(1, dt * 16)
		local chase = state == "Chase"
		local hurt = state == "Hurt"

		-- Twitches: a sudden snap of the head, then it eases back.
		if t > h.nextTwitch then
			h.nextTwitch = t + (if chase then 0.3 + math.random() * 0.6 else 0.8 + math.random() * 2.4)
			h.twitch =
				CFrame.Angles((math.random() - 0.5) * 0.8, (math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.1)
		end
		h.twitch = h.twitch:Lerp(CFrame.new(), math.min(1, dt * 5))

		local sw = 0.75 * move
		set(h, "ArmL", CFrame.Angles(s * sw, 0, 0), k)
		set(h, "ArmR", CFrame.Angles(-s * sw, 0, 0), k)
		set(h, "LegL", CFrame.Angles(-s * sw * 0.8, 0, 0), k)
		set(h, "LegR", CFrame.Angles(s * sw * 0.8, 0, 0), k)
		local torso = CFrame.new(0, math.abs(s) * 0.14 * move, 0)
			* CFrame.Angles((if chase then -0.12 else 0.05) + (if hurt then 0.55 else 0), 0, s * 0.07 * move)
		set(h, "Torso", torso, k)
		local head
		if hurt then
			head = CFrame.Angles(-0.7, 0, 0.4)
		elseif chase then
			head = CFrame.Angles(-0.3 + math.sin(t * 9 + h.seed) * 0.05, 0, math.sin(t * 6 + h.seed) * 0.12)
		else
			-- Listening: slow cocks of the head, side to side.
			head = CFrame.Angles(
				math.sin(t * 0.7 + h.seed) * 0.18,
				math.sin(t * 0.43 + h.seed) * 0.55,
				math.sin(t * 0.9 + h.seed * 2) * 0.35
			)
		end
		set(h, "Head", head * h.twitch, k)
	end
end

function Husks.init(ctx)
	Audio = ctx.Audio
	local function watch(folder: Instance)
		for _, m in folder:GetChildren() do
			track(m)
		end
		folder.ChildAdded:Connect(function(m)
			-- Attributes and parts arrive with it; give replication a beat anyway.
			task.defer(track, m)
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
	RunService.Stepped:Connect(function(_, dt)
		update(dt)
	end)
end

return Husks
