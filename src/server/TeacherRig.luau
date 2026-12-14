-- The monster, every night: the teacher. A skinned R15 body made from a 3D scan-like model
-- (Hunyuan3D 2.1 on a GPU pod, decimated + normal-baked in Blender: assets/monster) and rigged by
-- Roblox's avatar auto-setup. The template is ServerStorage.CreatorStore.Monsters.Teacher (feet
-- at the origin, facing -Z, scripts stripped). He's scaled up so he stoops under doorways.
--
-- He moves with keyframe animations played on the server (they replicate to every client):
-- Roblox's own idle / walk / run, matched to how fast he's really going, plus three generated
-- for this rig: looking around (stopped while he searches), attacks and grabbing you (the kill).
-- Stunned (shot down, or torn free of) he stumbles back (the walk reversed), then looks about
-- slowly, dazed; client MonsterFX leans and sways his upper body over that (Reel / Flinch).
-- Shot DOWN (server/Monster, Config.Monster.Down: the model attribute Downed) he goes limp and
-- falls back the way the rounds pushed him (his pose joints off, his ball sockets left), lies
-- there, and then comes up stiffly from the ground in one piece, which is worse.
-- Killed (Career's killable profile: the model attribute Dead) he collapses the same way and
-- never gets up; a few seconds later the body is settled (anchored) where it lies.
-- Each night layers its own tricks on the shared Monster AI through profile hooks and custom
-- states (a stare, snuffing a candle, a whistle...): in those he faces wherever the night's code
-- turns him, and walks or runs by how fast he's going (RUN_STATES run).
--
-- TeacherRig.attributes / TeacherRig.lines give every night the same look and low voice.

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local TeacherRig = {}

TeacherRig.SCALE = 1.5
TeacherRig.ANIMS = {
	idle = "rbxassetid://16562317918", -- Roblox R15 idle
	walk = "rbxassetid://16562332340", -- Roblox R15 walk
	run = "rbxassetid://16562326358", -- Roblox R15 run
	look = "rbxassetid://122073865582192", -- generated on this rig: "looking around"
	attack = "rbxassetid://130514355911240", -- generated: "attacks"
	grab = "rbxassetid://127208102104957", -- generated: "grabbing you"
}

-- Studs/s at which a default-sized avatar's walk and run cycles don't slide (R15 Animate's
-- normalisation); his are scaled by his hip height against a default avatar's 2.
local WALK_NATURAL = 6.4
local RUN_NATURAL = 12.8
local RUN_FROM = 14 -- faster than this, he runs

-- Where he is relative to the ground at the default scale (model pivot = his feet): for nights
-- that place him or test what's at his feet / head.
TeacherRig.ROOT_UP = 4.99 -- HumanoidRootPart centre above the ground
TeacherRig.HEAD_UP = 7.58 -- head centre above the ground
TeacherRig.HEIGHT = 8.4
-- How far his body reaches from his root's middle at SCALE, in studs: to each side, ahead and
-- behind over his idle, walk and run (measured live, 2026-12-14: 2.5, 3.1 and 3.3; server/Clearance
-- keeps him that far off a wall, so no arm of his shows through one), how tall he stands, and how
-- far to a side and ahead his arms go in the kill (the grab 3.6 and 2.7, the strike 4.6 and 4.2:
-- beside a wall they play at the share of that which fits, the BiteFit server/Monster sets).
local REACH = Vector3.new(2.6, 3.2, 3.3)
local REACH_TALL = 8.5
local LUNGE = Vector2.new(4.6, 4.25)
local LUNGE_MIN = 0.3 -- (less of it than this fits: it isn't played. Clearance.LUNGE_MIN)

-- States he runs in (once he's going fast enough); stopped in LOOK_STATES he looks around.
local RUN_STATES = { Chase = true, Hunt = true, Flee = true, Pursue = true }
local LOOK_STATES = { Investigate = true, Search = true, Hunt = true, Rising = true }
-- The shared AI's own states: in any other (a night's custom state) the night's code faces him.
local SHARED_STATES = { Patrol = true, Investigate = true, Search = true, Chase = true, Hunt = true }

-- His look and voice on every night (Monster profile attributes): low, slow and gritty — TTS
-- pitched down, then shifted down again (client Audio.speak). Nights add their own on top.
function TeacherRig.attributes(extra: { [string]: any }?): { [string]: any }
	local a: { [string]: any } = {
		AnimRig = "Teacher",
		CaughtTitle = "YOU WERE RIPPED APART",
		CaughtText = "Nobody heard you scream.",
		VoiceTTS = true,
		VoicePitch = 0.72,
		VoiceSpeed = 0.78,
		VoiceDeep = 0.72,
		VoiceGrit = 0.3,
	}
	for k, v in extra or {} do
		a[k] = v
	end
	return a
end

-- His lines (Config.MonsterLines) with a night's own added to each category (and its own
-- categories, e.g. a "Whisper" its code says).
function TeacherRig.lines(extra: { [string]: { string } }?): { [string]: { string } }
	local out: { [string]: { string } } = {}
	for cat, list in Config.MonsterLines do
		out[cat] = table.clone(list)
	end
	for cat, list in extra or {} do
		out[cat] = out[cat] or {}
		for _, line in list do
			if not table.find(out[cat], line) then
				table.insert(out[cat], line)
			end
		end
	end
	return out
end

local function template(name: string?): Model?
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local folder = store and store:FindFirstChild("Monsters")
	local t = folder and folder:FindFirstChild(name or "Teacher")
	return if t and t:IsA("Model") then t else nil
end

function TeacherRig.available(name: string?): boolean
	return template(name) ~= nil
end

-- A speech bubble over his head, the same shape Monster.say writes into.
local function voice(head: BasePart)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Voice"
	bb.Size = UDim2.fromOffset(360, 70)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 90
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = head
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Creepster
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 70, 60)
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextTransparency = 1
	label.TextStrokeTransparency = 1
	label.Text = ""
	label.Parent = bb
end

-- A body standing at `at` (feet on its Y), from the template `name` (default the teacher) at
-- `scale`. Callers check TeacherRig.available(name) first.
local function make(name: string, at: CFrame, scale: number): Model
	local tpl = template(name)
	assert(tpl, "ServerStorage.CreatorStore.Monsters." .. name .. " is missing")
	local m = tpl:Clone()
	m.Name = name
	-- (Never anything runnable from an imported model.)
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("BindableEvent") or d:IsA("BindableFunction") then
			d:Destroy()
		end
	end
	-- (His R15 scale values would otherwise re-size the parts whenever he's parented.)
	local hum0 = m:FindFirstChildOfClass("Humanoid")
	if hum0 then
		hum0.AutomaticScalingEnabled = false
	end
	m:PivotTo(CFrame.new())
	m:ScaleTo(scale)
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart
	-- (Narrower than his shoulders so he doesn't snag on door frames; same centre, same height.)
	root.Size = Vector3.new(2.2, root.Size.Y, 1.2)
	root.Transparency = 1
	m.PrimaryPart = root
	local humanoid = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.WalkSpeed = 10
	humanoid.AutoRotate = true
	humanoid.MaxHealth = math.huge
	humanoid.Health = math.huge
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 0
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	local head = m:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		voice(head)
	end
	m:SetAttribute("AnimRig", "Teacher")
	-- Footsteps (client MonsterFX strideSteps): stride lengths for a man his size.
	local hs = humanoid.HipHeight / 2
	m:SetAttribute("Footsteps", "MonsterStep")
	m:SetAttribute("StepLength", 2.2 * hs)
	m:SetAttribute("RunStepLength", 3.8 * hs)
	m:SetAttribute("RunFrom", RUN_FROM) -- (fallback; animate() publishes the real Gait)
	-- How far he reaches from his root's middle (server/Clearance: he keeps that far off a wall).
	local k = scale / TeacherRig.SCALE
	m:SetAttribute("ReachSide", REACH.X * k)
	m:SetAttribute("ReachAhead", REACH.Y * k)
	m:SetAttribute("ReachBehind", REACH.Z * k)
	m:SetAttribute("ReachTall", REACH_TALL * k)
	m:SetAttribute("LungeSide", LUNGE.X * k)
	m:SetAttribute("LungeAhead", LUNGE.Y * k)
	m:PivotTo(at)
	return m
end

function TeacherRig.build(at: CFrame): Model
	return make("Teacher", at, TeacherRig.SCALE)
end

-- A Monster profile `build` for another body made like his.
function TeacherRig.builder(name: string, scale: number?): (CFrame) -> Model
	return function(at: CFrame): Model
		return make(name, at, scale or TeacherRig.SCALE)
	end
end

-- A copy that stands still (root anchored, no voice, no footsteps), e.g. the figure at the
-- lobby's treeline. It keeps its Humanoid + Animator so a client can play IdleAnim on it.
function TeacherRig.statue(at: CFrame): Model?
	if not template() then
		return nil
	end
	local m = TeacherRig.build(at)
	for _, d in m:GetDescendants() do
		if d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	for _, a in { "Footsteps", "StepLength", "RunStepLength", "RunFrom" } do
		m:SetAttribute(a, nil)
	end
	m:SetAttribute("IdleAnim", TeacherRig.ANIMS.idle)
	return m
end

-- Drives his animations from the monster's State attribute and his real speed, until the model
-- leaves the world. Call once per spawned model (Monster profile onSpawn).
function TeacherRig.animate(m: Model)
	local humanoid = m:FindFirstChildOfClass("Humanoid")
	local root = m.PrimaryPart
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not humanoid or not root or not animator then
		return
	end
	local tracks: { [string]: AnimationTrack } = {}
	for name, id in TeacherRig.ANIMS do
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, track = pcall(function()
			return animator:LoadAnimation(a)
		end)
		if ok and track then
			track.Priority = if name == "grab" or name == "attack"
				then Enum.AnimationPriority.Action
				elseif name == "look" then Enum.AnimationPriority.Idle
				else Enum.AnimationPriority.Movement
			track.Looped = name ~= "grab" and name ~= "attack"
			tracks[name] = track
		else
			warn("[Teacher] couldn't load animation", name, id)
		end
	end

	local current: string? = nil
	-- (A negative `speed` plays the clip backwards: his stumble back when he reels.)
	local function play(name: string, fade: number?, speed: number?)
		local t = tracks[name]
		if not t then
			return
		end
		if current ~= name then
			for other, tr in tracks do
				if other ~= name and tr.IsPlaying and other ~= "grab" and other ~= "attack" then
					tr:Stop(fade or 0.3)
				end
			end
			t:Play(fade or 0.3, 1, math.abs(speed or 1))
			if speed and speed < 0 then
				t:AdjustSpeed(speed)
			end
			current = name
			m:SetAttribute("Gait", name)
		elseif speed and math.abs(t.Speed - speed) > 0.03 then
			-- (Only real changes: each one replicates.)
			t:AdjustSpeed(speed)
		end
	end

	-- The kill: he grabs (the generated grab sped up, held at full reach while the victim
	-- struggles: KillPhase "Grab"), then on KillPhase "Attack" strikes, the lunge landing just
	-- before the server's 1.35 s when the body drops. Torn free, he lets go (State leaves Kill).
	local GRAB_HOLD = 1.35 -- clip time where his arms are out
	local ATTACK_FROM = 0.45 -- clip time to start the attack: its lunge is ~0.45 s later at 1.6x
	local lastState: string? = nil
	local killStart = 0
	-- (How much of his reach fits beside the wall he's at: 1 out in the open.)
	local function fit(): number
		local f = m:GetAttribute("BiteFit")
		return if type(f) == "number" then math.clamp(f, 0, 1) else 1
	end
	local function strike()
		local a, g = tracks.attack, tracks.grab
		local wait = math.max(0, 0.9 - (os.clock() - killStart))
		task.delay(wait, function()
			if m:GetAttribute("State") ~= "Kill" or not a then
				return
			end
			local w = fit()
			if w >= LUNGE_MIN then
				a:Play(0.15, w, 1.6)
				a.TimePosition = ATTACK_FROM
			end
			if g and g.IsPlaying then
				g:Stop(0.2)
			end
		end)
	end
	m:GetAttributeChangedSignal("KillPhase"):Connect(function()
		if m:GetAttribute("KillPhase") == "Attack" and m:GetAttribute("State") == "Kill" then
			strike()
		end
	end)
	local function onState(state: string)
		if state == "Kill" and lastState ~= "Kill" then
			killStart = os.clock()
			local g = tracks.grab
			local w = fit()
			if g and w >= LUNGE_MIN then
				g:Play(0.1, w, 1.8)
			end
			if m:GetAttribute("KillPhase") == "Attack" then
				strike()
			end
		elseif state == "Slash" and lastState ~= "Slash" then
			-- (Night 4: the tyres. A swing, not a grab.)
			local a = tracks.attack
			if a then
				a:Play(0.15, 1, 1.2)
			end
		elseif state ~= "Kill" and state ~= "Slash" then
			for _, n in { "grab", "attack" } do
				local tr = tracks[n]
				if tr and tr.IsPlaying then
					tr:Stop(0.4)
				end
			end
		end
		lastState = state
	end
	m:GetAttributeChangedSignal("State"):Connect(function()
		local st = m:GetAttribute("State")
		onState(if typeof(st) == "string" then st else "Inactive")
	end)

	-- (How much bigger than a default avatar he stands: the cycles' natural speeds scale with it.)
	local scale = humanoid.HipHeight / 2
	local walkNatural = WALK_NATURAL * scale
	local runNatural = RUN_NATURAL * scale

	-- Footsteps land where his feet do: a stride is half a cycle at the cycle's natural speed.
	task.spawn(function()
		local w, r = tracks.walk, tracks.run
		local t0 = os.clock()
		while (not w or w.Length == 0 or not r or r.Length == 0) and os.clock() - t0 < 10 and m.Parent do
			task.wait(0.2)
		end
		if w and w.Length > 0 then
			m:SetAttribute("StepLength", walkNatural * w.Length / 2)
		end
		if r and r.Length > 0 then
			m:SetAttribute("RunStepLength", runNatural * r.Length / 2)
		end
	end)

	-- Turning: the Humanoid's own AutoRotate snaps him round at every path corner, which on a man
	-- his size reads as robotic. Instead he eases toward where he's going; standing still he keeps
	-- his facing (so the brain's own turns, e.g. squaring up to a victim, stick); stopped to look
	-- around he slowly scans left and right.
	humanoid.AutoRotate = false
	m:SetAttribute("SmoothTurn", true) -- (Monster's step leaves the looking-around to us)
	local att = Instance.new("Attachment")
	att.Name = "TurnAttachment"
	att.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.RigidityEnabled = false
	align.MaxTorque = 1e8
	align.MaxAngularVelocity = math.rad(320)
	align.Responsiveness = 14
	align.Parent = root
	local function flatLook(cf: CFrame): Vector3
		local l = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		return if l.Magnitude > 0.01 then l.Unit else Vector3.new(0, 0, -1)
	end
	local facing = flatLook(root.CFrame)
	local scanFrom: Vector3? = nil
	local scanStart = 0

	local smooth = 0 -- speed, eased (raw velocity jitters around path waypoints)
	local gait = "idle"
	local acc = 0

	-- Down (attribute Downed): limp on his ball sockets, solid against the world (in the
	-- ragdoll group, which doesn't collide with itself), until it's cleared; then up.
	local isDown, rising = false, false
	local settled = false -- (dead: the body's been fixed where it lies)
	local limp: { Instance } = {}
	local savedParts: { [BasePart]: { any } } = {}
	local standLift = humanoid.HipHeight + root.Size.Y / 2
	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Exclude
	groundParams.FilterDescendantsInstances = { m }
	groundParams.IgnoreWater = true
	local function collapse()
		align.Enabled = false
		for _, tr in tracks do
			if tr.IsPlaying then
				tr:Stop(0.2)
			end
		end
		current = nil
		local below = workspace:Raycast(root.Position, Vector3.new(0, -30, 0), groundParams)
		standLift = if below then root.Position.Y - below.Position.Y else standLift
		for _, j in m:GetDescendants() do
			local fromRoot = j:IsA("AnimationConstraint")
				and j.Attachment0 ~= nil
				and (j.Attachment0.Parent == root or (j.Attachment1 ~= nil and j.Attachment1.Parent == root))
			if
				(j:IsA("AnimationConstraint") or j:IsA("Motor6D"))
				and j.Enabled
				and j.Name ~= "Root"
				and not fromRoot
			then
				j.Enabled = false
				table.insert(limp, j)
			end
		end
		local group = if PhysicsService:IsCollisionGroupRegistered("Ragdoll") then "Ragdoll" else nil
		for _, part in m:GetChildren() do
			if part:IsA("BasePart") then
				savedParts[part] = { part.CanCollide, part.CollisionGroup }
				part.CanCollide = part ~= root
				if group then
					part.CollisionGroup = group
				end
			end
		end
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		-- Knocked back the way the rounds came (HitDir), the knees going out from under him.
		local dir = m:GetAttribute("HitDir")
		local away = if typeof(dir) == "Vector3" and dir.Magnitude > 0.1 then dir.Unit else -flatLook(root.CFrame)
		for _, part in m:GetChildren() do
			if part:IsA("BasePart") then
				pcall(function()
					(part :: BasePart):SetNetworkOwner(nil)
				end)
				local high = part.Name == "Head"
					or string.find(part.Name, "Upper") ~= nil
					or string.find(part.Name, "Hand") ~= nil
				part.AssemblyLinearVelocity = if high then away * 14 + Vector3.new(0, 2, 0) else -away * 3
			end
		end
	end
	local function rise(seconds: number)
		rising = true
		for _, j in limp do
			if j.Parent then
				(j :: any).Enabled = true
			end
		end
		table.clear(limp)
		for part, saved in savedParts do
			if part.Parent then
				part.CanCollide = saved[1]
				part.CollisionGroup = saved[2]
			end
		end
		table.clear(savedParts)
		-- Up from where he lies, facing the way he fell from, in one stiff piece.
		local lower = m:FindFirstChild("LowerTorso") :: BasePart?
		local at = if lower then lower.Position else root.Position
		local hit = workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -16, 0), groundParams)
		local stand = Vector3.new(at.X, (if hit then hit.Position.Y else at.Y) + standLift, at.Z)
		local start = root.CFrame
		local goal = CFrame.lookAt(stand, stand + facing)
		root.Anchored = true
		local t0 = os.clock()
		task.spawn(function()
			while m.Parent and os.clock() - t0 < seconds do
				local k = (os.clock() - t0) / seconds
				k = k * k * (3 - 2 * k)
				root.CFrame = start:Lerp(goal, k)
				RunService.Heartbeat:Wait()
			end
			if not m.Parent then
				return
			end
			root.CFrame = goal
			root.Anchored = false
			pcall(function()
				root:SetNetworkOwner(nil)
			end)
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			align.CFrame = CFrame.lookAt(Vector3.zero, facing)
			align.Enabled = true
			rising = false
		end)
	end

	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		if not m.Parent then
			conn:Disconnect()
			return
		end
		local st = m:GetAttribute("State")
		local state = if typeof(st) == "string" then st else "Inactive"
		local dead = m:GetAttribute("Dead") == true
		local downed = m:GetAttribute("Downed") == true or dead
		if downed ~= isDown and not rising then
			isDown = downed
			if downed then
				collapse()
			else
				rise(Config.Monster.Down.RiseTime)
			end
		end
		if dead and isDown and not settled then
			-- Killed: down for good. Once he's come to rest, he stays exactly there.
			settled = true
			task.delay(5, function()
				if not m.Parent then
					return
				end
				for _, part in m:GetDescendants() do
					if part:IsA("BasePart") then
						part.Anchored = true
						part.CanCollide = false
						part.CanTouch = false
					end
				end
			end)
		end
		if isDown or rising then
			return
		end
		local v = root.AssemblyLinearVelocity
		local flatV = Vector3.new(v.X, 0, v.Z)
		local speed = flatV.Magnitude
		smooth += (speed - smooth) * math.min(1, dt / 0.18)

		-- Facing, every frame.
		-- (In a night's own states, stood still, its code turns him: e.g. to stare at you.)
		local custom = not SHARED_STATES[state] and state ~= "Rising"
		if state == "Kill" or state == "Stunned" or state == "Inactive" or (custom and speed <= 1.5) then
			facing = flatLook(root.CFrame)
			scanFrom = nil
		elseif speed > 1.5 then
			facing = flatV.Unit
			scanFrom = nil
		elseif gait == "look" then
			if not scanFrom then
				scanFrom, scanStart = facing, os.clock()
			end
			local base = scanFrom :: Vector3
			local yaw = math.sin((os.clock() - scanStart) * 0.9) * math.rad(65)
			facing = (CFrame.Angles(0, yaw, 0) * CFrame.lookAt(Vector3.zero, base)).LookVector
		end
		align.CFrame = CFrame.lookAt(Vector3.zero, facing)

		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		if state == "Kill" then
			play("idle", 0.2)
			local g = tracks.grab
			if
				g
				and g.IsPlaying
				and g.Speed > 0
				and g.TimePosition >= GRAB_HOLD
				and m:GetAttribute("KillPhase") == "Grab"
			then
				g:AdjustSpeed(0)
			end
			gait = "idle"
			return
		elseif state == "Stunned" then
			-- Reeling (server/Monster: shot down, or torn free of): knocked back a few steps (the
			-- walk played backwards while the blow carries him), then dazed, slowly looking about.
			-- (Client MonsterFX bends his waist and neck on top: the lean back, the sway.)
			local backing = speed > 0.8 and smooth > 1 and flatV.Unit:Dot(facing) < -0.3
			if backing then
				play("walk", 0.15, -math.clamp(smooth / walkNatural, 0.5, 1.2))
				gait = "walk"
			else
				play("look", 0.35, 0.55)
				gait = "look"
			end
			return
		end
		-- Which cycle: chosen by what he's doing (with hysteresis, so it never flickers between two
		-- at a threshold), then played at whatever rate keeps his feet planted.
		local s = smooth
		local still = if gait == "idle" or gait == "look" then s < 1.2 else s < 0.5
		local chasing = RUN_STATES[state] == true
		if still then
			-- (Beside a wall he doesn't throw his arms out to look about: server/Clearance's NearWall.)
			gait = if LOOK_STATES[state] and not m:GetAttribute("NearWall") then "look" else "idle"
		elseif chasing then
			-- Running, unless he's barely moving (a tight corner, a doorway).
			gait = if s > (if gait == "run" then 5 else 8) then "run" else "walk"
		else
			-- Walking pace; only something driving him faster than a brisk walk makes him run.
			gait = if s > (if gait == "run" then 15 else 17) then "run" else "walk"
		end
		if gait == "run" then
			play("run", 0.35, math.clamp(s / runNatural, 0.55, 1.3))
		elseif gait == "walk" then
			play("walk", 0.35, math.clamp(s / walkNatural, 0.55, 1.45))
		elseif gait == "look" then
			play("look", 0.5, 1)
		else
			play("idle", 0.5, 1)
		end
	end)
	play("idle", 0)
end

return TeacherRig
