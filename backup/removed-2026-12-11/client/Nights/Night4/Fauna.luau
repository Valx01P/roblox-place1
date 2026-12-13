-- ModuleScript → Client.Nights.Night4.Fauna
-- Animates Night 4's small enemies (server: Game.Minions; rigs built by Server.Nights.Night4):
--   CampDog  half-wild guard dogs (and the woods dogs, Server.Nights.Night4.Pack: the same body,
--            AnimRig "CampDog"). Idle: breathing, tail low, head scanning, and a low growl if you
--            creep too close; Stalk (trailing you, or a guard staring you down): head low, lips
--            back, and that growl from further off; Chase: a gallop, jaw snapping; Hurt: a flinch.
--            Dead: the server drops its joints and it lies where it fell (left alone here).
--   Rat      the boathouse rats: a scurrying wobble and a swishing tail, the odd squeak. Only the
--            part-built ones (AnimRig "CampRat"); the real rat body (AnimRig "Rat", from
--            server/EnemyRig) is client/EnemyFX's to animate: here it only squeaks.
--   Bigfoot  (an R15 body that animates itself): you hear it breathing, low, before you see it.
--   Gnome    (likewise): the scrape of a ceramic base when one starts moving near you.
-- Joints (Motor6D, pivots axis-aligned with the model, body facing -Z):
--   dog  HumanoidRootPart ─Root→ Body; Body ─Neck→ Head ─Jaw→ Jaw; Body ─Tail→ Tail;
--        Body ─FrontLeftHip / FrontRightHip / BackLeftHip / BackRightHip→ legs (hanging down)
--   rat  HumanoidRootPart ─Root→ Body; Body ─Tail→ Tail

local RunService = game:GetService("RunService")

local Fauna = {}

type Beast = {
	model: Model,
	kind: string,
	root: BasePart?,
	head: BasePart?,
	motors: { [string]: Motor6D },
	phase: number,
	seed: number,
	nextSound: number,
	lastState: string,
	stateAt: number,
	moving: boolean,
}

local list: { [Model]: Beast } = {}
local Audio: any

local ANIM_RANGE = 160
local KINDS = { CampDog = true, CampRat = true } -- (part-built: their joints are ours)
-- Bodies something else animates; here they only make their noises (by Minion kind).
local SOUND_ONLY = { Rat = "RatFX", Bigfoot = "Bigfoot", Gnome = "Gnome" }

local function A(x: number, y: number, z: number): CFrame
	return CFrame.Angles(x, y, z)
end

local function track(model: Instance)
	if not model:IsA("Model") or list[model] then
		return
	end
	local rig = model:GetAttribute("AnimRig")
	local kind: string? = nil
	if typeof(rig) == "string" and KINDS[rig] then
		kind = rig
	else
		local minion = model:GetAttribute("Minion")
		if typeof(minion) == "string" and SOUND_ONLY[minion] and rig ~= "CampRat" and rig ~= "CampDog" then
			kind = SOUND_ONLY[minion]
		end
	end
	if not kind then
		return
	end
	local animated = KINDS[kind] == true
	local motors = {}
	if animated then
		for _, d in model:GetDescendants() do
			if d:IsA("Motor6D") then
				motors[d.Name] = d
			end
		end
	end
	list[model] = {
		model = model,
		kind = kind,
		root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") :: BasePart?,
		head = model:FindFirstChild("Head", true) :: BasePart?,
		motors = motors,
		phase = math.random() * 6,
		seed = math.random() * 100,
		nextSound = os.clock() + 2 + math.random() * 4,
		lastState = "",
		stateAt = os.clock(),
		moving = false,
	}
	if animated then
		model.DescendantAdded:Connect(function(d)
			local b = list[model]
			if b and d:IsA("Motor6D") then
				b.motors[d.Name] = d
			end
		end)
	end
end

local function set(b: Beast, name: string, target: CFrame, k: number)
	local m = b.motors[name]
	if m then
		m.Transform = m.Transform:Lerp(target, k)
	end
end

local function dog(b: Beast, state: string, t: number, dt: number, speed: number, dist: number)
	local k = math.min(1, dt * 12)
	local chase = state == "Chase"
	local hurt = state == "Hurt"
	local move = math.clamp(speed / 14, 0, 1.3)
	b.phase += dt * (2 + speed * (if chase then 0.85 else 0.75))
	local ph = b.phase
	local sw = (if chase then 0.85 else 0.5) * move
	if chase and move > 0.3 then
		-- Gallop: the front pair and the back pair nearly together, out of phase with each other.
		set(b, "FrontLeftHip", A(math.sin(ph) * sw, 0, 0), k)
		set(b, "FrontRightHip", A(math.sin(ph + 0.45) * sw, 0, 0), k)
		set(b, "BackLeftHip", A(math.sin(ph + math.pi) * sw, 0, 0), k)
		set(b, "BackRightHip", A(math.sin(ph + math.pi + 0.45) * sw, 0, 0), k)
		set(b, "Root", CFrame.new(0, math.abs(math.sin(ph)) * 0.25, 0) * A(math.sin(ph) * 0.12, 0, 0), k)
	else
		-- Walk / trot: diagonal pairs.
		set(b, "FrontLeftHip", A(math.sin(ph) * sw, 0, 0), k)
		set(b, "BackRightHip", A(math.sin(ph) * sw, 0, 0), k)
		set(b, "FrontRightHip", A(-math.sin(ph) * sw, 0, 0), k)
		set(b, "BackLeftHip", A(-math.sin(ph) * sw, 0, 0), k)
		local breath = math.sin(t * (if move < 0.1 then 5 else 9) + b.seed) * 0.03
		set(b, "Root", CFrame.new(0, breath + math.abs(math.sin(ph)) * 0.06 * move, 0), k)
	end
	-- Head and jaw.
	local head: CFrame
	local jaw: CFrame
	if hurt then
		head = A(-0.5, 0, 0.35)
		jaw = A(-0.35, 0, 0)
		set(b, "Root", A(0.15, 0, 0.3), math.min(1, dt * 20))
	elseif chase then
		head = A(-0.1 + math.sin(t * 9) * 0.06, 0, 0)
		jaw = A(-(0.15 + math.abs(math.sin(t * 8 + b.seed)) * 0.45), 0, 0)
	elseif state == "Stalk" then
		-- Head down, watching you, lips drawn back.
		head = A(-0.42 + math.sin(t * 1.3 + b.seed) * 0.03, math.sin(t * 0.5 + b.seed) * 0.12, 0)
		jaw = A(-0.14, 0, 0)
	else
		-- Scanning the dark, nose low.
		head = A(-0.2 + math.sin(t * 0.8 + b.seed) * 0.1, math.sin(t * 0.45 + b.seed) * 0.6, 0)
		jaw = A(-0.08 - math.max(0, math.sin(t * 6)) * 0.05, 0, 0) -- panting
	end
	set(b, "Neck", head, k)
	set(b, "Jaw", jaw, k)
	-- Tail: low and still while it waits, stiff and up when it runs.
	local tail = if chase
		then A(-0.3, math.sin(t * 10) * 0.15, 0)
		elseif hurt then A(0.8, 0, 0)
		else A(0.55, math.sin(t * 1.5 + b.seed) * 0.25, 0)
	set(b, "Tail", tail, k)
	-- A low growl if you creep up on one that hasn't gone for you yet, or one's watching you.
	if ((state == "Idle" and dist < 24) or (state == "Stalk" and dist < 34)) and t > b.nextSound and Audio then
		b.nextSound = t + 5 + math.random() * 5
		Audio.playAt("N4Growl", b.head or b.root, {
			Volume = if state == "Stalk" then 0.45 else 0.35,
			PlaybackSpeed = 0.8 + math.random() * 0.1,
			RollOffMinDistance = 4,
			RollOffMaxDistance = 42,
		})
	end
end

local function squeak(b: Beast, t: number, dist: number)
	if dist < 30 and t > b.nextSound and Audio then
		b.nextSound = t + 4 + math.random() * 5
		Audio.playAt("N4Rat", b.root :: BasePart, {
			Volume = 0.3,
			PlaybackSpeed = 0.9 + math.random() * 0.3,
			RollOffMinDistance = 3,
			RollOffMaxDistance = 30,
		})
	end
end

local function rat(b: Beast, state: string, t: number, dt: number, speed: number, dist: number)
	local k = math.min(1, dt * 18)
	local move = math.clamp(speed / 10, 0, 1.4)
	b.phase += dt * (3 + speed * 2.2)
	local ph = b.phase
	set(
		b,
		"Root",
		CFrame.new(0, math.abs(math.sin(ph)) * 0.08 * move, 0)
			* A(math.sin(ph * 2) * 0.08 * move, math.sin(ph) * 0.18 * move, math.sin(ph * 1.3) * 0.08 * move),
		k
	)
	local swish = if state == "Chase" then 0.6 else 0.35
	set(b, "Tail", A(0.1, math.sin(t * 8 + b.seed) * swish, 0), k)
	squeak(b, t, dist)
end

-- Somewhere close in the dark, something big breathing (while it hasn't come for you yet).
local function bigfoot(b: Beast, state: string, t: number, dist: number)
	if state ~= "Idle" or dist > 55 or t < b.nextSound or not Audio then
		return
	end
	b.nextSound = t + 7 + math.random() * 6
	Audio.playAt("N4BigfootBreath", b.head or b.root :: BasePart, {
		Volume = 0.55,
		PlaybackSpeed = 0.78 + math.random() * 0.1,
		RollOffMinDistance = 6,
		RollOffMaxDistance = 70,
	})
end

-- A ceramic base scraping on the path: one of them just started moving.
local function gnome(b: Beast, t: number, speed: number, dist: number)
	if speed > 1.5 then
		if not b.moving and dist < 45 and t > b.nextSound and Audio then
			b.nextSound = t + 1.6
			Audio.playAt("N4GnomeScrape", b.root :: BasePart, {
				Volume = 0.45,
				PlaybackSpeed = 1.3 + math.random() * 0.3,
				RollOffMinDistance = 3,
				RollOffMaxDistance = 40,
			})
		end
		b.moving = true
	elseif speed < 0.5 then
		b.moving = false
	end
end

local function update(dt: number)
	local t = os.clock()
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	for model, b in list do
		if not model.Parent then
			list[model] = nil
			continue
		end
		local root = b.root
		if not root then
			b.root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") :: BasePart?
			continue
		end
		local state = model:GetAttribute("MinionState") or "Idle"
		if state ~= b.lastState then
			b.lastState = state
			b.stateAt = t
		end
		if state == "Dead" then
			continue -- (its joints went limp on the server: it lies where it fell)
		end
		local dist = (root.Position - camPos).Magnitude
		if dist > ANIM_RANGE then
			continue
		end
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		if b.kind == "CampDog" then
			dog(b, state, t, dt, speed, dist)
		elseif b.kind == "CampRat" then
			rat(b, state, t, dt, speed, dist)
		elseif b.kind == "RatFX" then
			squeak(b, t, dist)
		elseif b.kind == "Bigfoot" then
			bigfoot(b, state, t, dist)
		elseif b.kind == "Gnome" then
			gnome(b, t, speed, dist)
		end
	end
end

function Fauna.init(ctx)
	Audio = ctx.Audio
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") then
			track(d)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			-- Attributes and parts arrive with it; give replication a beat anyway.
			task.defer(track, d)
		end
	end)
	RunService.Stepped:Connect(function(_, dt)
		update(dt)
	end)
end

return Fauna
