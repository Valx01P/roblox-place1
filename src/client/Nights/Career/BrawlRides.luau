-- ModuleScript → Client.Nights.Career.BrawlRides
-- The town brawl's flying broom and flying carpet, client side (shared BrawlRides: the switch, the
-- numbers, the squares; server Career/BrawlRides builds one under you, says which with player
-- attribute BrawlRide, and takes you off it).
--   • The switch: each one's hotbar square (a switch square: UI/Hotbar.addSwitch, as a pack's)
--     asks the server ("Drive" { career = "BrawlRide", act = "toggle", id }). What you hold stays
--     held. A press the server won't take blinks the square red (no words).
--   • Your own flight: while BrawlRide names one, client Career/Flight has you with that ride's
--     numbers: forward where you look, Space up, C down, and it never sets you down (at your feet
--     it lifts you again: you're on it till you get off). Sprint held: its Boost, forward along
--     your look with nothing else held. E (a pad's X, a touch button) gets you off, in the air too.
--     A run you feel (shared BrawlRides' RIDE_RUN, its Run): past flat out the view widens and
--     the air rushes louder, by how far toward its Boost the ride is going; a whoosh at the
--     press; and Shift held from before you got on counts (its press went to your legs).
--   • Into things (shared BrawlRides' RIDE_RAM, a ride's Ram): as a pack goes, by the packs' own
--     path (client Career/Packs' header, "Into things"): going its Ram or more, Packs.crashStep
--     looks ahead and tells the server ("Drive" { career = "BrawlRide", act = "ram", ... }), and
--     the server's answer (Event "PackCrash": Packs' own listener) takes its share off your
--     speed, carries you on wobbling (Packs.staggerWord) and lets you through what's left.
--   • Everyone's: the rider's legs are posed on it (astride the broom, a wide stance on the
--     carpet: the joints' Transform, after the Animator), the carpet's rows ripple, and the sparks,
--     the glow and the wake go by how fast it's flying and whether Sprint's held (BrawlRideBoost).
--     A run lights it (shared BrawlRides' RIDE_BLAZE: the pieces the server built off): the
--     broom's flame, smoke and streak, the carpet's stardust and ribbons, the parts marked Hot
--     glowing, a hotter light; and at the press a burst of its sparks and a thump for those near.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local R = require(ReplicatedStorage.Shared.BrawlRides)
local Flight = require(script.Parent.Flight)
local Packs = require(script.Parent.Packs) -- (into things: the packs' own look ahead and stagger)

local Rides = {}

local OFF = "BrawlRideOff" -- ContextActionService's action for E / X
local FAST = "BrawlRideFast" -- ...and for Sprint
local PRIORITY = 3000 -- (as Flight's own keys: over what E does on your feet)
local POSE_TIME = 0.25 -- s for the legs to come onto it
local BLOCKED = {
	"Ragdoll",
	"CareerDowned",
	"CareerCuffing",
	"Hidden",
	"InCutscene",
	"Grabbed",
	"Riding",
	"FreeCarSeat",
	"ChopperSeat",
	"AtComputer",
	"Crawling",
	"BrawlBackAt",
}

-- How the rider sits each: the joints' Transform (R15's; another rig is left as it is).
local POSES: { [string]: { [string]: CFrame } } = {
	Broom = {
		LeftHip = CFrame.Angles(1.05, 0, -0.3),
		RightHip = CFrame.Angles(1.05, 0, 0.3),
		LeftKnee = CFrame.Angles(-1.7, 0, 0),
		RightKnee = CFrame.Angles(-1.7, 0, 0),
		LeftAnkle = CFrame.Angles(0.45, 0, 0),
		RightAnkle = CFrame.Angles(0.45, 0, 0),
		Waist = CFrame.Angles(-0.26, 0, 0),
	},
	Carpet = {
		LeftHip = CFrame.Angles(0.22, 0, -0.2),
		RightHip = CFrame.Angles(0.22, 0, 0.2),
		LeftKnee = CFrame.Angles(-0.42, 0, 0),
		RightKnee = CFrame.Angles(-0.42, 0, 0),
		LeftAnkle = CFrame.Angles(0.2, 0, 0.2),
		RightAnkle = CFrame.Angles(0.2, 0, -0.2),
	},
}

-- Each ride's flight, to client Career/Flight.
local SPECS: { [string]: Flight.Spec } = {}
for id, ride in R.Rides do
	SPECS[id] = {
		Name = "BrawlRideFly",
		Up = "BrawlRideUp",
		Down = "BrawlRideDown",
		Speed = ride.Speed,
		Rise = ride.Rise,
		Ramp = ride.Ramp,
		Ceiling = R.Ceiling,
		Lean = ride.Lean,
		LeanFP = ride.LeanFP,
		Wind = "CareerOxygenWind", -- (the air past you: the oxygen's)
	}
end

type View = {
	model: Model,
	char: Model,
	id: string,
	mount: BasePart,
	root: BasePart?,
	rows: { { joint: Motor6D, i: number, cf: CFrame } }, -- (a carpet's strips)
	count: number,
	sparks: { ParticleEmitter },
	glow: PointLight?,
	range: number, -- (the glow's reach as built)
	blaze: { ParticleEmitter | Trail }, -- a run's pieces (RIDE_BLAZE): lit while Sprint's held...
	rush: BasePart?, -- ...your own ride's: what carries the air's lines (in the camera, at your root)
	hot: { { part: BasePart, color: Color3, material: Enum.Material } }, -- ...and what glows with them
	lit: boolean, -- (they're on, as last set)
	joints: { [string]: any }, -- (the rider's own: hips, knees, ankles, waist; Motor6D | AnimationConstraint)
	parts: { BasePart },
	phase: number,
	pose: number, -- 0..1: how far onto it the legs have come
	k: number, -- its speed, of flat out (smoothed)
}

local player = Players.LocalPlayer
local gs = Net.gameState()
local ctx: any = nil
local inited = false
local views: { [Player]: View } = {}
local lastPressed: string? = nil -- (the square pressed last: the one that blinks if it's refused)
local fastHeld = false -- (Sprint, held while one's flying you)
local boosting = false -- (...and it's going its Boost, as the server was last told)
local keysBound = false
local word: Flight.Step = {} -- (a frame's word to Flight.step)
local RUN = R.Run -- (how a run feels: shared BrawlRides' RIDE_RUN; nil: as it was)
-- A run, seen (RIDE_BLAZE): what its Hot parts turn, the sparks thrown at the press, the light.
local BLAZE_HOT: { [string]: Color3 } = {
	Broom = Color3.fromRGB(255, 170, 72),
	Carpet = Color3.fromRGB(255, 220, 128),
}
local BLAZE_BURST = 26 -- sparks from each of its emitters at the press
local BLAZE_GLOW = 1 -- the light's brightness more with it lit (a run's sparks alone: 0.9)...
local BLAZE_REACH = 1.5 -- ...and its reach, times (more, and a pale shirt on the broom whites out)
-- ...and out of the rider's own eyes, where the tail is behind you (first person: nothing of it
-- to see): the air streaking past, thin lines from ahead, round the middle of the view and never
-- in it. Yours only: nobody else's ride has them.
local RUSH = {
	Count = 8, -- emitters, in a ring round your line of flight...
	Ahead = 18, -- ...this many studs ahead of you...
	Wide = 5.5, -- ...this far out to the sides...
	Tall = 3.6, -- ...and up and down, about your eyes
	Eyes = 1.5, -- (studs over the root)
	Rate = 15, -- lines a second from each
	Speed = NumberRange.new(150, 200), -- studs/s, past you
	Life = NumberRange.new(0.16, 0.24),
	Size = 1.1, -- (squashed thin: a line some five studs long...
	Squash = -2.2, -- ...along the way it goes; seen 2026-12-17: over zero they lie across it)
	Colors = {
		Broom = ColorSequence.new(Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 170, 80)),
		Carpet = ColorSequence.new(Color3.fromRGB(255, 232, 170), Color3.fromRGB(190, 140, 255)),
	},
}
local BLAZE_EARSHOT = 260 -- studs: the thump at the press is played for a camera this near
local FOV, FOV_RUN = 70, 80 -- (the view's width on your feet, walking and running: client Controls')
local runK = 0 -- (0..1: how far past flat out toward its Boost the ride's going, smoothed)
local viewWide = false -- (the view's wider for it, this frame)

local function bodyOf(): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return c, h, r
end

-- Your own flight ----------------------------------------------------------------------------------

-- Is a ride flying you right now (and which Spec)?
local function flyingSpec(): Flight.Spec?
	for _, spec in SPECS do
		if Flight.is(spec) then
			return spec
		end
	end
	return nil
end

-- You're on one, and nothing has hold of you.
local function armed(): boolean
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	for _, a in BLOCKED do
		if player:GetAttribute(a) then
			return false
		end
	end
	local _, h, r = bodyOf()
	return h ~= nil and r ~= nil and h.Health > 0 and not r.Anchored and h.SeatPart == nil and not h.Sit
end

-- E and its button, yours while you're on one.
local function bindKeys(on: boolean)
	if on == keysBound then
		return
	end
	keysBound = on
	if not on then
		ContextActionService:UnbindAction(OFF)
		return
	end
	ContextActionService:BindActionAtPriority(OFF, function(_, state)
		if state == Enum.UserInputState.Begin then
			Net.Request:FireServer("Drive", { career = "BrawlRide", act = "off" })
		end
		return Enum.ContextActionResult.Sink
	end, true, PRIORITY, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	pcall(function()
		ContextActionService:SetTitle(OFF, "Get off")
		ContextActionService:SetPosition(OFF, UDim2.new(1, -370, 1, -310)) -- (beside Flight's Down)
	end)
end

-- Shift, down on the keyboard right now (and not typed into a box). (RIDE_RUN: one held from
-- before you got on never came to FAST below as a press: it went to your legs.)
local function shiftDown(): boolean
	return UserInputService:GetFocusedTextBox() == nil
		and (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift))
end

-- A run's feel, this frame (RIDE_RUN): the view as wide as the ride's far past flat out, `k`
-- (0..1 of the way to its Boost), eased; narrow again, and left alone, once it's back.
local function runView(dt: number, k: number, snap: boolean?)
	if not RUN then
		return
	end
	runK = if snap then k else runK + (k - runK) * math.min(1, dt * RUN.FovRate)
	local cam = workspace.CurrentCamera
	if not cam or (runK <= 0.004 and not viewWide) then
		return
	end
	local C = ctx and ctx.Controls
	local base = if C ~= nil and typeof(C.isSprinting) == "function" and C.isSprinting() == true then FOV_RUN else FOV
	viewWide = runK > 0.004
	if not viewWide then
		runK = 0
	end
	cam.FieldOfView = base + RUN.Fov * runK
end

local function fly(dt: number)
	local id = R.on(player)
	local want = if id then SPECS[id] else nil
	local have = flyingSpec()
	bindKeys(want ~= nil)
	-- Sprint, held on it: its Boost (everyone's sparks go by the server's word of it).
	local C = ctx and ctx.Controls
	local held = fastHeld or (C ~= nil and typeof(C.isSprinting) == "function" and C.isSprinting() == true)
	if RUN and not held and have ~= nil then
		held = shiftDown()
	end
	local fast = held and have ~= nil and have == want
	if fast ~= boosting then
		boosting = fast
		Net.Request:FireServer("Drive", { career = "BrawlRide", act = "boost", on = fast })
		local A = ctx and ctx.Audio
		if fast and RUN and A and typeof(A.play) == "function" then
			pcall(A.play, "Swing", { Volume = RUN.Whoosh, PlaybackSpeed = RUN.WhooshPitch })
		end
	end
	if have then
		local ride = if id then R.Rides[id] else nil
		if have ~= want or not armed() or not ride then
			Flight.disengage()
			runView(dt, 0, true)
		elseif RUN or ride.Ram then
			-- This frame's word to Flight.step: Sprint held, its Boost; a run's wind (RIDE_RUN);
			-- staggered by a crash, carried on and thrown about (RIDE_RAM: the packs' own).
			local say = fast
			word.speed, word.ramp, word.lean, word.thrust = nil, nil, nil, nil
			word.gust, word.gustPitch, word.coast, word.tilt = nil, nil, nil, nil
			if fast then
				word.speed, word.ramp, word.lean, word.thrust = ride.Boost, ride.BoostRamp, ride.BoostLean, true
			end
			if RUN then
				-- (How far past flat out it's going, of the way to its Boost: the view, the wind.)
				local over = (Flight.velocity().Magnitude - ride.Speed) / math.max(ride.Boost - ride.Speed, 1)
				runView(dt, math.clamp(over, 0, 1))
				word.gust, word.gustPitch = RUN.Wind * runK, RUN.WindPitch * runK
				say = say or runK > 0.004
			end
			if ride.Ram and Packs.staggerWord(word) then
				say = true
			end
			if Flight.step(dt, if say then word else nil) and ride.Ram then
				-- (Going its Ram or more: what the body's about to meet, told to the server.)
				local c, _, r = bodyOf()
				if c and r then
					Packs.crashStep(ride.Ram, c, r, "BrawlRide")
				end
			end
		elseif fast then
			word.speed, word.ramp, word.lean, word.thrust = ride.Boost, ride.BoostRamp, ride.BoostLean, true
			Flight.step(dt, word)
		else
			Flight.step(dt, nil)
		end
		return
	end
	runView(dt, 0, true)
	if not want then
		return
	end
	local c, h, r = bodyOf()
	if c and h and r and armed() and not Flight.is() then
		-- (On your feet: up off the ground. In the air: caught as you are, with the speed you had.)
		local drop, stand = Flight.heights(c, h, r)
		Flight.engage(want, drop <= stand + 1.5)
	end
end

-- The switch ---------------------------------------------------------------------------------------

local function canPress(): boolean
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	local _, h = bodyOf()
	if not h or h.Health <= 0 then
		return false
	end
	local C = ctx and ctx.Controls
	if C and ((C.inScene and C.inScene()) or (C.isMenuOpen and C.isMenuOpen())) then
		return false
	end
	return not player:GetAttribute("AtComputer") and not player:GetAttribute("Hidden")
end

local function press(id: string)
	lastPressed = R.Rides[id].item
	local A = ctx and ctx.Audio
	if A and typeof(A.play) == "function" then
		pcall(A.play, "Click", { Volume = 0.3, PlaybackSpeed = 0.7 })
	end
	Net.Request:FireServer("Drive", { career = "BrawlRide", act = "toggle", id = id })
end

-- Everyone's rides ---------------------------------------------------------------------------------

local function drop(p: Player)
	local v = views[p]
	if not v then
		return
	end
	views[p] = nil
	if v.rush then
		v.rush:Destroy()
	end
	for _, j in v.joints do
		if j.Parent then
			j.Transform = CFrame.identity -- (their legs are the Animator's again)
		end
	end
end

-- The joints as the view has them. (Before physics, where a Motor6D's Transform counts, and again
-- after it, over whatever else posed the body this frame: stepViews, Rides.init. As a pack's rotor.)
local function pose(v: View)
	for _, row in v.rows do
		row.joint.Transform = row.cf
	end
	local to = POSES[v.id]
	if to and v.pose > 0 then
		for name, j in v.joints do
			local cf = to[name]
			if cf and j.Parent then
				j.Transform = if v.pose >= 1 then cf else CFrame.new():Lerp(cf, v.pose)
			end
		end
	end
end

-- The view of `model`, once all of it has arrived. Nil: not yet.
local function bind(model: Model, char: Model): View?
	local id = model:GetAttribute("Ride")
	local mount = model:FindFirstChild("Mount")
	local count = model:GetAttribute("Count")
	if typeof(id) ~= "string" or not R.Rides[id] or not mount or not mount:IsA("BasePart") then
		return nil
	elseif typeof(count) ~= "number" or #model:GetDescendants() < count then
		return nil -- (still on its way in)
	end
	local v: View = {
		model = model,
		char = char,
		id = id,
		mount = mount,
		root = char:FindFirstChild("HumanoidRootPart") :: BasePart?,
		rows = {},
		count = 0,
		sparks = {},
		range = 0,
		blaze = {},
		hot = {},
		lit = false,
		joints = {},
		parts = {},
		phase = math.random() * 6,
		pose = 0,
		k = 0,
	}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Name == "Ripple" then
			local part = d.Part1
			local i = part and part:GetAttribute("Row")
			if typeof(i) == "number" then
				table.insert(v.rows, { joint = d, i = i, cf = CFrame.identity })
				v.count = math.max(v.count, i)
			end
		elseif d:IsA("ParticleEmitter") and d.Name == "Sparks" then
			table.insert(v.sparks, d)
		elseif d:IsA("PointLight") and d.Name == "Glow" then
			v.glow = d
			v.range = d.Range
		elseif (d:IsA("ParticleEmitter") and d.Name == R.BlazeFlame) or (d:IsA("Trail") and d.Name == R.BlazeWake) then
			table.insert(v.blaze, d)
		elseif d:IsA("BasePart") and d ~= mount then
			table.insert(v.parts, d)
			if d:GetAttribute(R.BlazeHot) == true then
				table.insert(v.hot, { part = d, color = d.Color, material = d.Material })
			end
		end
	end
	-- Your own, with RIDE_BLAZE: the air's lines, lit with the rest. On a part of their own in the
	-- camera, kept at your root (ownView): in first person nothing on your own body is drawn, its
	-- particles neither (seen 2026-12-17: on the Mount they showed in third person only).
	local root = v.root
	local cam = workspace.CurrentCamera
	if R.Blaze and char == player.Character and root and cam then
		local carry = Instance.new("Part")
		carry.Name = "BrawlRideRush"
		carry.Size = Vector3.one
		carry.Transparency = 1
		carry.Anchored = true
		carry.CanCollide = false
		carry.CanQuery = false
		carry.CanTouch = false
		carry.CastShadow = false
		carry.CFrame = root.CFrame
		for i = 1, RUSH.Count do
			local a = (i - 0.5) / RUSH.Count * math.pi * 2
			local at = Instance.new("Attachment")
			at.Name = "Rush"
			at.CFrame = CFrame.new(math.cos(a) * RUSH.Wide, RUSH.Eyes + math.sin(a) * RUSH.Tall, -RUSH.Ahead)
			local e = Instance.new("ParticleEmitter")
			e.Name = R.BlazeFlame
			e.Enabled = false
			e.Color = RUSH.Colors[id] or RUSH.Colors.Broom
			e.LightEmission = 1
			e.LightInfluence = 0
			e.Size = NumberSequence.new(RUSH.Size)
			e.Squash = NumberSequence.new(RUSH.Squash)
			e.Orientation = Enum.ParticleOrientation.VelocityParallel
			e.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 0.35),
				NumberSequenceKeypoint.new(0.8, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			})
			e.Lifetime = RUSH.Life
			e.Speed = RUSH.Speed
			e.EmissionDirection = Enum.NormalId.Back
			e.SpreadAngle = Vector2.new(3, 3)
			e.Rate = RUSH.Rate
			e.LockedToPart = true
			e.Parent = at
			at.Parent = carry
			table.insert(v.blaze, e)
		end
		carry.Parent = cam
		v.rush = carry
	end
	local want = POSES[id]
	for _, d in char:GetDescendants() do
		-- (a classic rig's Motor6Ds or the newer avatar joints, as client Avatar's own poses)
		if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and want[d.Name] and not d:IsDescendantOf(model) then
			v.joints[d.Name] = d
		end
	end
	return v
end

local function viewStep(v: View, p: Player, dt: number)
	local ride = R.Rides[v.id]
	local root = v.root
	local speed = if root and root.Parent then root.AssemblyLinearVelocity.Magnitude else 0
	local fast = p:GetAttribute(R.Boost) == true
	local k = math.clamp(speed / ride.Speed, 0, 1.5)
	v.k += (k - v.k) * math.min(1, dt * 8)
	v.pose = math.min(1, v.pose + dt / POSE_TIME)
	local carpet = #v.rows > 0
	-- The sparks, the glow: a few at a hover, a stream flat out, more with Sprint held.
	local rate = if carpet then 3 + 14 * v.k + (if fast then 12 else 0) else 6 + 60 * v.k + (if fast then 70 else 0)
	for _, e in v.sparks do
		e.Rate = rate
	end
	-- A run lights it (RIDE_BLAZE): the pieces built off come on, what's marked Hot glows, and at
	-- the press its sparks burst and it thumps.
	local lit = fast and R.Blaze
	if lit ~= v.lit then
		v.lit = lit
		for _, e in v.blaze do
			e.Enabled = lit
		end
		local hot = BLAZE_HOT[v.id]
		for _, h in v.hot do
			h.part.Material = if lit then Enum.Material.Neon else h.material
			h.part.Color = if lit and hot then hot else h.color
		end
		if lit then
			for _, e in v.sparks do
				e:Emit(BLAZE_BURST)
			end
			local cam = workspace.CurrentCamera
			local A = ctx and ctx.Audio
			local near = cam ~= nil and (v.mount.Position - cam.CFrame.Position).Magnitude < BLAZE_EARSHOT
			if near and A and typeof(A.playAt) == "function" then
				pcall(A.playAt, "CareerPackBurst", v.mount, {
					Volume = if p == player then 0.26 else 0.45,
					PlaybackSpeed = if carpet then 2.3 else 1.5,
					RollOffMinDistance = 12,
					RollOffMaxDistance = 220,
				})
			end
		end
	end
	if v.glow then
		v.glow.Brightness = 0.6 + 1.1 * math.min(v.k, 1) + (if lit then BLAZE_GLOW elseif fast then 0.9 else 0)
		v.glow.Range = v.range * (if lit then BLAZE_REACH else 1)
	end
	-- A carpet's rows: a wave down it, front to back, quicker and deeper the faster it goes, and
	-- least under the rider's feet.
	if carpet then
		v.phase += dt * (3 + 9 * math.min(v.k, 1.2))
		local amp = 0.05 + 0.15 * math.min(v.k, 1)
		local mid = (v.count + 1) / 2
		for _, row in v.rows do
			local a = v.phase - row.i * 0.75
			local share = 0.3 + 0.7 * math.abs(row.i - mid) / math.max(mid - 1, 1)
			row.cf = CFrame.new(0, math.sin(a) * amp * share, 0) * CFrame.Angles(math.cos(a) * amp * share, 0, 0)
		end
	end
	pose(v)
end

local function stepViews(dt: number)
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local model = char and char:FindFirstChild(R.Worn)
		local v = views[p]
		if v and (v.model ~= model or v.char ~= char or not v.mount.Parent) then
			drop(p)
			v = nil
		end
		if model and model:IsA("Model") and char then
			if not v then
				v = bind(model, char)
				if v then
					views[p] = v
				end
			end
			if v then
				local ok, err = pcall(viewStep, v, p, dt)
				if not ok then
					warn("[Career/BrawlRides] view:", err)
					drop(p)
				end
			end
		end
	end
end

-- Out of your own eyes: yours shows, as your body does (client Avatar shows that; the camera
-- would hide everything in your character).
local function ownView()
	local v = views[player]
	if not v then
		return
	end
	for _, part in v.parts do
		if part.LocalTransparencyModifier ~= 0 then
			part.LocalTransparencyModifier = 0
		end
	end
	if v.rush and v.root and v.root.Parent then
		v.rush.CFrame = v.root.CFrame -- (the air's lines: from ahead of you, wherever you face)
	end
end

function Rides.init(c: any)
	if inited then
		return
	end
	inited = true
	ctx = c or {}
	if not R.On then
		return -- (BRAWL_RIDES is off, or there's no brawl in this build: nothing here)
	end
	Flight.init(ctx)
	-- (Into things, RIDE_RAM: the packs' answer to a crash counts while a ride flies you, and
	-- what a hit brought down lets you through while you're on one.)
	for _, ride in R.Rides do
		if ride.Ram then
			Packs.crashFor(SPECS, function(): boolean
				return R.on(player) ~= nil
			end)
			break
		end
	end
	local hotbar = ctx.Hotbar
	if hotbar and typeof(hotbar.addSwitch) == "function" then
		for id, ride in R.Rides do
			hotbar.addSwitch(ride.item, function()
				if canPress() then
					press(id)
				end
			end, function(): boolean
				return R.on(player) == id
			end)
		end
	end
	player:GetAttributeChangedSignal(R.Denied):Connect(function()
		if lastPressed and hotbar and typeof(hotbar.blink) == "function" then
			hotbar.blink(lastPressed)
		end
	end)
	player.CharacterAdded:Connect(function()
		fastHeld = false -- (a new body: Flight let go of the old one's constraints with it)
	end)
	RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(fly, dt)
		if not ok then
			warn("[Career/BrawlRides] flight:", err)
			pcall(Flight.disengage)
		end
	end)
	RunService.Stepped:Connect(function(_, dt)
		local ok, err = pcall(stepViews, dt)
		if not ok then
			warn("[Career/BrawlRides] views:", err)
		end
	end)
	RunService.Heartbeat:Connect(function()
		for _, v in views do
			pose(v)
		end
	end)
	Players.PlayerRemoving:Connect(drop)
	-- (After client Avatar's own step, Camera + 10: it has just shown your body.)
	RunService:BindToRenderStep("BrawlRideView", Enum.RenderPriority.Camera.Value + 12, function()
		local ok, err = pcall(ownView)
		if not ok then
			warn("[Career/BrawlRides] own view:", err)
		end
	end)
	-- Sprint, while one's flying you: its Boost (and no run started under it: its press is kept
	-- from Controls; a release always goes on to it). As a jetpack's rockets.
	ContextActionService:BindActionAtPriority(
		FAST,
		function(_, state)
			if state ~= Enum.UserInputState.Begin then
				fastHeld = false
				return Enum.ContextActionResult.Pass
			end
			if not flyingSpec() then
				return Enum.ContextActionResult.Pass
			end
			fastHeld = true
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.LeftShift,
		Enum.KeyCode.RightShift,
		Enum.KeyCode.ButtonL3
	)
end

return Rides
