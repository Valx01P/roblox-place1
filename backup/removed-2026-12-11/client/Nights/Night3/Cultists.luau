-- ModuleScript → Client.Nights.Night3.Cultists
-- What you hear of the living Choir (server: Night3.Cultists; their bodies animate themselves on
-- the server, EnemyRig). Each one murmurs the hymn: steadily while it kneels at prayer (the swell
-- and fall of it is how you find one in the dark), in phrases now and then while it walks, and
-- not at all once it's after someone. When one sees you it calls out (server "CultCall"), in a
-- flat, low voice from under the mask. The temple rats squeak while they eat.
-- Seekers (kind "ChoirSeeker": the Choir searching the island) sing as they walk, louder and
-- further-carrying, in longer phrases: you hear them coming through the jungle. Near where they
-- think you are they stop singing to listen (attribute "Hush", server Night3/Attention): the
-- silence is the warning. One creeping round to your back, or backing off (attribute "Sneaking",
-- server Night3/Tactics), doesn't sing either.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)

local Cultists = {}

type Singer = {
	model: Model,
	part: BasePart,
	hymn: Sound?,
	vol: number,
	seed: number,
	singing: boolean,
	nextSwitch: number,
	praying: boolean,
	hushUntil: number,
	seeker: boolean,
}

type Rat = { model: Model, root: BasePart, nextSqueak: number }

local singers: { [Model]: Singer } = {}
local rats: { [Model]: Rat } = {}
local Audio: any

local VIGIL_VOL = 0.3
local WALK_VOL = 0.24
local SEEKER_VOL = 0.34
local SEEKER_REACH = 64
local CALL_RANGE = 90
local SQUEAK_RANGE = 36

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

local function bodyPart(model: Model): BasePart?
	local h = model:FindFirstChild("Head")
	if h and h:IsA("BasePart") then
		return h
	end
	local r = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function track(model: Instance, tries: number?)
	if not model:IsA("Model") or not model.Parent then
		return
	end
	local kind = model:GetAttribute("Minion")
	if (kind == "Cultist" or kind == "ChoirSeeker") and not singers[model] then
		local part = bodyPart(model)
		if not part then
			-- (Its parts may still be streaming in.)
			if (tries or 0) < 6 then
				task.delay(0.5, track, model, (tries or 0) + 1)
			end
			return
		end
		local s: Singer = {
			model = model,
			part = part,
			hymn = nil,
			vol = 0,
			seed = math.random() * 10,
			singing = false,
			nextSwitch = os.clock() + rand(1, 5),
			praying = false,
			hushUntil = 0,
			seeker = kind == "ChoirSeeker",
		}
		if Audio then
			s.hymn = Audio.loopAt("N3CultHymn", part, {
				Volume = 0,
				PlaybackSpeed = rand(0.78, 0.9),
				RollOffMinDistance = if s.seeker then 8 else 5,
				RollOffMaxDistance = if s.seeker then SEEKER_REACH else 42,
			})
			local hymn = s.hymn
			if hymn then
				-- (Each one somewhere else in the hymn: never a choir in unison.)
				local function scatter()
					if hymn.Parent and hymn.TimeLength > 1 then
						hymn.TimePosition = rand(0, hymn.TimeLength * 0.9)
					end
				end
				if hymn.IsLoaded then
					scatter()
				else
					hymn.Loaded:Once(scatter)
				end
			end
		end
		singers[model] = s
	elseif kind == "TempleRat" and not rats[model] then
		local r = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") then
			rats[model] = { model = model, root = r, nextSqueak = os.clock() + rand(1, 5) }
		end
	end
end

local function update(dt: number)
	local t = os.clock()
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	for model, s in singers do
		if not model.Parent then
			if s.hymn then
				s.hymn:Destroy()
			end
			singers[model] = nil
			continue
		end
		local state = model:GetAttribute("MinionState") or "Idle"
		local praying = model:GetAttribute("Vigil") == true
		if s.praying and not praying then
			-- The hymn breaks off, and it listens for a while before it hums again.
			s.singing = false
			s.nextSwitch = t + rand(8, 12)
			s.hushUntil = t + 1
		end
		s.praying = praying
		local want = 0
		local rate = 1.2
		if state == "Dead" or state == "Chase" or state == "Hurt" then
			-- The hymn stops dead.
			rate = 9
		elseif model:GetAttribute("Hush") == true or model:GetAttribute("Sneaking") == true then
			-- Listening: the hymn breaks off.
			rate = 6
			s.singing = false
			s.nextSwitch = t + rand(1.5, 3)
		elseif praying then
			want = VIGIL_VOL * (0.7 + 0.3 * math.sin(t * 0.55 + s.seed))
		else
			if t > s.nextSwitch then
				s.singing = not s.singing
				s.nextSwitch = t
					+ (
						if s.seeker
							then (if s.singing then rand(6, 11) else rand(2.5, 6))
							else (if s.singing then rand(4, 8) else rand(6, 14))
					)
			end
			want = if s.singing then (if s.seeker then SEEKER_VOL else WALK_VOL) else 0
			rate = if s.singing then 1.4 elseif t < s.hushUntil then 9 else 0.9
		end
		s.vol += (want - s.vol) * math.min(1, dt * rate)
		if s.hymn then
			s.hymn.Volume = s.vol
			if state == "Dead" and s.vol < 0.01 then
				s.hymn:Destroy()
				s.hymn = nil
			end
		end
	end
	for model, r in rats do
		if not model.Parent or model:GetAttribute("MinionState") == "Dead" then
			rats[model] = nil
			continue
		end
		if t > r.nextSqueak then
			r.nextSqueak = t + rand(2.5, 7)
			if
				model:GetAttribute("MinionState") == "Idle"
				and (r.root.Position - camPos).Magnitude < SQUEAK_RANGE
				and Audio
			then
				Audio.playAt("N3RatSqueak", r.root, {
					Volume = rand(0.25, 0.4),
					PlaybackSpeed = rand(0.95, 1.25),
					RollOffMaxDistance = SQUEAK_RANGE,
				})
			end
		end
	end
end

-- One of them saw someone: it says so.
local function onEvent(kind: string, what: any, head: any, line: any)
	if kind ~= "Night3" or what ~= "CultCall" then
		return
	end
	if typeof(head) ~= "Instance" or not head:IsA("BasePart") or typeof(line) ~= "string" then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam or (head.Position - cam.CFrame.Position).Magnitude > CALL_RANGE then
		return
	end
	if Audio and Audio.speak then
		-- (Just after its cry, not over it.)
		task.delay(0.6, function()
			if head.Parent then
				Audio.speak(
					line,
					head,
					{ Pitch = 0.82, Speed = 0.8, Volume = 1.8, Deep = 0.74, Grit = 0.22, Echo = 1.2 }
				)
			end
		end)
	end
end

function Cultists.init(ctx)
	Audio = ctx.Audio
	local function watch(folder: Instance)
		for _, m in folder:GetChildren() do
			task.defer(track, m)
		end
		folder.ChildAdded:Connect(function(m)
			-- (Attributes and parts arrive with it; give replication a beat anyway.)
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
	Net.Event.OnClientEvent:Connect(onEvent)
	RunService.Heartbeat:Connect(update)
end

return Cultists
