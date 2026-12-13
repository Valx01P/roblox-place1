-- ModuleScript → Server.Nights.Night3.Cultists
-- What's left of the Choir of the Last Candle. When what they called up (the teacher) came out of
-- the pit it took the Choir, all but the few with their gold masks on: it passes over a face it
-- cannot see. They are still here, barefoot in their torn black robes and rope belts, and they
-- want their offering back on its post.
--
-- They can be fought: seven bat hits (Game.Minions, body: EnemyRig "Cultist"). The candle circles
-- and the salt don't stop them: they lit the circles themselves, to keep IT off them.
--
--   Vigil    most kneel at their prayers, murmuring the hymn (client/Nights/Night3/Cultists). In
--            the trance they see nothing. The hymn breaks for a NOISE close by (a walk within ~7
--            studs, a run within ~22, a bat blow, a cage wrenched open...), a LIGHT held on the
--            gold of the mask (from in front, about a second), someone bumping into them, or a
--            blow. Crouch, keep your light off the masks, and you can pass right by. Left in peace
--            for a while, a woken one kneels again where it stands.
--   Patrol   a couple walk their rooms awake, humming now and then: ordinary sight and hearing.
--   The call when one sees you it calls out: the teacher hears that (Minions' shriek), and every
--            cultist within CALL_RADIUS rises and comes to the spot (a "Choir" noise the teacher
--            ignores, see Demon.onHear). Husks near enough come too.
--   The keys on half the rounds the sexton kneeling before the idol has the VESTRY KEY on his
--            belt instead of it being hidden in the temple: lift it off him while he prays
--            (crouched, hold E), or take it off his body.
--
-- Once each (Minions.spawnOnce): at round start one kneels in the open catacomb passage (opposite
-- the rockfall) and one walks the robing room (and with three or more of you, one more kneels in
-- the crypt); once someone is past the grate, the sexton kneels in the sanctum and one walks the
-- west aisle by the vestry; the first cage wrenched open brings one down the passages; and when
-- the boat's motor starts, the last of them come down the path to the dock.
--
-- Seekers (kind "ChoirSeeker", same body): out on the island the Choir is searching for its
-- offering. Night3/Attention leases them (lease / drive / hush / free / despawn): one walks in
-- toward where your light or your noise last gave you away, searches around it in closing
-- circles, stops singing to listen when it's near, and once it has you it's an ordinary Minions
-- chase (lose its sight and it loses you). Unleased, one wanders where it was left.
-- Meeting one: it doesn't always come straight at you (Night3/Tactics): it may turn away and come
-- round to your back, quiet (no hymn), or back off into the dark for a while; a bullet may send it
-- off too. A kill pays out at once (Minions' drops; the sexton's VESTRY KEY goes straight to his
-- killer), and its body can be looked over (Inspect).
-- The shriek: awake ones (patrols, hunters, seekers; never one at prayer) come to look when a
-- HUSK shrieks nearby (answersShriek): a rat's squeal brings nobody, and nobody comes to a
-- shriek inside the temple (its ambushes are busy enough).

local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(ReplicatedStorage.Shared.Nights.Night3)
local Kit = require(script.Parent.Kit)
local Tactics = require(script.Parent.Tactics)
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)

local Cultists = {}

Cultists.KIND = "Cultist"
Cultists.SEEKER = "ChoirSeeker"

local BF, TF = Data.Layout.BF, Data.Layout.TF
local KIND = Cultists.KIND
local SEEKER = Cultists.SEEKER

local VIGIL_HEARING = 0.5 -- at prayer a noise wakes one within (its radius × this)...
local VIGIL_MAX = 40 -- ...but no further off than this (the seal grinding open, far off, doesn't)
local CALL_HEAR = 0.5 -- awake (= the def's hearing: lost in the hymn, they hear less than husks)
local CALL_RADIUS = 55 -- one's call brings every cultist within this
local CALL_GAP = 14 -- seconds before the same one calls again
local BUMP = 2.8 -- this close and you've walked into it
local LIGHT_RANGE = 34
local LIGHT_TIME = 1.1 -- seconds of light on the mask before it looks up
local COS_BEAM = math.cos(math.rad(20)) -- the torch pointed at its face...
local COS_FRONT = math.cos(math.rad(70)) -- ...from somewhere in front of it
local RISE = 0.9 -- getting up off its knees
local REVIGIL = 40 -- left in peace this long, a woken one kneels again
local KNEEL_DROP = 1.6
local ANSWER_RANGE = 110 -- an awake cultist comes to a husk's shriek this close (Minions: the 2 nearest)
local SEEKER_ANSWER = 130 -- ...a seeker, out on the island, from this far
local AGENT = { AgentRadius = 1.2, AgentHeight = 6, AgentCanJump = false, Costs = { Water = math.huge } }
local CUE_VOLUME = { rustle = 0.85, step = 0.9, brush = 1, crack = 1.3, run = 1.2 } -- (as Minions)
-- A seeker's body out in the jungle (ProSoundEffects foley in Shared.Sounds; bare feet, wet leaves).
local SEEKER_WARN = {
	range = 85,
	rustle = { "StalkRustle1", "StalkRustle2", "StalkRustle3", "StalkRustle4", "LeafStep" },
	step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
	brush = { "StalkBrush1", "StalkBrush2", "StalkBrush3" },
	crack = { "StalkCrack1", "StalkCrack2", "StalkCrack3", "StalkCrack4", "TwigSnap" },
	run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
	crackChance = 0.14,
	pitch = 0.96,
	volume = 0.85,
}

local PALE = Color3.fromRGB(226, 222, 206)
local GOLD = Color3.fromRGB(255, 204, 110)

-- What one calls out when it sees you (client/Nights/Night3/Cultists speaks it from its head).
local LINES = {
	"The offering is loose.",
	"There you are.",
	"Back to your post, child.",
	"You were promised.",
	"Sing with us.",
	"It is still hungry.",
}

type Cult = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	role: string, -- "Vigil" | "Patrol" | "Hunter" | "Seeker"
	vigil: boolean,
	face: Vector3, -- (flat) which way it kneels
	home: Vector3,
	hip: number, -- standing HipHeight
	riseUntil: number,
	lit: number,
	lastSense: number,
	idleSince: number,
	lastCall: number,
	keys: boolean,
	ring: { BasePart },
	prompt: ProximityPrompt?,
	tween: Tween?,
}

local Game
local data: { [string]: any }
local api: { [string]: any } = {}
local cults: { [Model]: Cult } = {}
local token = 0
local sextonKey = false -- this round the sexton has the vestry key on his belt
local keyLoose = false -- ...and it has fallen off him
local sexton: Model? = nil
local listening = false
local pendingRole: string? = nil

-- Helpers ----------------------------------------------------------------------------------------

local function sfx(name: string, pos: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, pos, props)
end

local function notify(p: Player?, text: string, color: Color3?)
	if api.notify then
		api.notify(p, text, color)
	end
end

local function hintOnce(key: string, p: Player?, text: string, color: Color3?)
	if api.hintOnce then
		api.hintOnce(key, p, text, color)
	end
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function movers(): { Instance }
	local ignore: { Instance } = {}
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(ignore, minions)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local m = Game and Game.Monster and Game.Monster.model()
	if m then
		table.insert(ignore, m)
	end
	return ignore
end

-- The floor under `pos` (searching from `up` above it, `down` below that), never the sea.
local function floorAt(pos: Vector3, up: number?, down: number?): Vector3?
	rayParams.FilterDescendantsInstances = movers()
	local from = pos + Vector3.new(0, up or 3, 0)
	local hit = workspace:Raycast(from, Vector3.new(0, -(down or 12), 0), rayParams)
	if not hit or hit.Material == Enum.Material.Water then
		return nil
	end
	return hit.Position
end

-- Open ground out on the island under `pos` (terrain, not a tree or a roof, never the sea).
local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Exclude
landParams.IgnoreWater = false

local function groundAt(pos: Vector3): Vector3?
	local ignore = movers()
	for _ = 1, 6 do
		landParams.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(pos + Vector3.new(0, 120, 0), Vector3.new(0, -260, 0), landParams)
		if not hit or hit.Material == Enum.Material.Water then
			return nil
		end
		if hit.Instance == workspace.Terrain then
			return hit.Position
		end
		table.insert(ignore, hit.Instance)
	end
	return nil
end

local function clear(from: Vector3, to: Vector3, ignore: { Instance }): boolean
	rayParams.FilterDescendantsInstances = ignore
	return workspace:Raycast(from, to - from, rayParams) == nil
end

local function headOf(c: Cult): BasePart
	local h = c.model:FindFirstChild("Head")
	return if h and h:IsA("BasePart") then h else c.root
end

local function lookOf(player: Player, root: BasePart): Vector3
	local f = root.CFrame.LookVector
	local pitch = player:GetAttribute("LookPitch")
	if typeof(pitch) == "number" then
		local h = flat(f)
		h = if h.Magnitude > 0.01 then h.Unit else Vector3.zAxis
		return (h * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)).Unit
	end
	return f
end

local function setHip(c: Cult, to: number, seconds: number)
	if c.tween then
		c.tween:Cancel()
		c.tween = nil
	end
	if seconds <= 0 then
		c.humanoid.HipHeight = to
		return
	end
	local tw = TweenService:Create(
		c.humanoid,
		TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ HipHeight = to }
	)
	c.tween = tw
	tw:Play()
end

local function turnTo(c: Cult, dir: Vector3)
	local d = flat(dir)
	if d.Magnitude < 0.05 then
		return
	end
	local p = c.root.Position
	c.root.CFrame = CFrame.lookAt(p, p + d.Unit)
end

-- At prayer and back up --------------------------------------------------------------------------

local function kneel(c: Cult, instant: boolean?)
	c.vigil = true
	c.lit = 0
	c.lastSense = os.clock()
	c.model:SetAttribute("Vigil", true)
	c.root.AssemblyLinearVelocity = Vector3.zero
	c.humanoid:MoveTo(c.root.Position)
	turnTo(c, c.face)
	-- (Sinking to its knees: the robe pools on the floor.)
	local low = math.max(0.4, c.hip - math.min(KNEEL_DROP, c.hip * 0.6))
	setHip(c, low, if instant then 0 else 1.2)
	if c.prompt then
		c.prompt.Enabled = c.keys
	end
end

local function wake(c: Cult, t: number, why: string, where: Vector3?)
	if not c.vigil then
		return
	end
	c.vigil = false
	c.idleSince = t
	c.model:SetAttribute("Vigil", false)
	if c.prompt then
		c.prompt.Enabled = false
	end
	if why == "hit" then
		c.riseUntil = 0
		setHip(c, c.hip, 0.25)
	else
		c.riseUntil = t + RISE
		setHip(c, c.hip, RISE * 0.9)
		if where then
			turnTo(c, where - c.root.Position)
		end
	end
end

-- Bring every awake cultist within `reach` to `at` (a noise only the Choir and the husks act on:
-- Demon.onHear swallows it). kind "Choir" is one of them calling out, which also breaks the vigil
-- of any within CALL_RADIUS; "ChoirStep" only sends the awake ones.
local function summon(at: Vector3, reach: number, by: Player?, kind: string?)
	Game.Noise.emit(at, reach / CALL_HEAR, kind or "ChoirStep", by)
end

local function call(c: Cult, t: number)
	c.lastCall = t
	local uid = c.model:GetAttribute("TargetId")
	local target = if typeof(uid) == "number" and uid ~= 0 then Players:GetPlayerByUserId(uid) else nil
	local r = target and Game.Survivors.root(target)
	-- (The teacher hears the shriek Minions lets out at the same moment, not this.)
	summon(if r then r.Position else c.root.Position, CALL_RADIUS, target, "Choir")
	Net.Event:FireAllClients("Night3", "CultCall", headOf(c), LINES[math.random(1, #LINES)])
	hintOnce(
		"CultFight",
		nil,
		"The masked take seven bat hits, and a blow only stops one now and then. If one sees you, it calls the Choir.",
		GOLD
	)
end

local function onState(c: Cult)
	local s = c.model:GetAttribute("MinionState")
	local t = os.clock()
	if s == "Hurt" then
		wake(c, t, "hit")
		c.idleSince = t
	elseif s == "Chase" then
		c.idleSince = t
		if t - c.lastCall > CALL_GAP then
			call(c, t)
		end
	elseif s == "Idle" then
		c.idleSince = t
	end
end

-- While it prays (Minions' hold, every 0.1 s): true = it stays on its knees, seeing nothing.
local function sense(c: Cult, t: number)
	local dt = math.clamp(t - c.lastSense, 0, 0.5)
	c.lastSense = t
	local lit = false
	local head = headOf(c)
	local facing = flat(c.root.CFrame.LookVector)
	facing = if facing.Magnitude > 0.01 then facing.Unit else Vector3.zAxis
	for _, p in Game.Survivors.alivePlayers() do
		if p:GetAttribute("Hidden") or p:GetAttribute("InCutscene") then
			continue
		end
		local r = Game.Survivors.root(p)
		if not r then
			continue
		end
		local offset = r.Position - c.root.Position
		local dist = offset.Magnitude
		if dist < BUMP then
			wake(c, t, "bump", r.Position)
			return
		end
		if not lit and dist < LIGHT_RANGE and p:GetAttribute("FlashlightOn") then
			local f = flat(offset)
			local ph = p.Character and p.Character:FindFirstChild("Head")
			if f.Magnitude > 0.5 and facing:Dot(f.Unit) > COS_FRONT and ph and ph:IsA("BasePart") then
				local to = head.Position - ph.Position
				if
					to.Magnitude > 0.1
					and lookOf(p, r):Dot(to.Unit) > COS_BEAM
					and clear(ph.Position, head.Position, movers())
				then
					lit = true
				end
			end
		end
	end
	c.lit = if lit then c.lit + dt else math.max(0, c.lit - dt * 0.5)
	if c.lit >= LIGHT_TIME then
		wake(c, t, "light", nil)
	end
end

-- Leased (Night3/Attention): where it's being walked, and how fast (0 = stand, facing `goal`).
type Lease = { goal: Vector3?, speed: number }
type Walk = { path: Path, points: { PathWaypoint }, i: number, goal: Vector3?, nextAt: number, busy: boolean }
local leases: { [Model]: Lease } = {}
local walks: { [Model]: Walk } = {}

-- Minions has just stood a held one still (WalkSpeed 0, MoveTo itself). Once its tick is done
-- (deferred: after the whole Minions step), walk it toward `goal` instead.
local function steer(model: Model, goal: Vector3, speed: number)
	task.defer(function()
		local h = model:FindFirstChildOfClass("Humanoid")
		if h and model.Parent and h.Health > 0 and model:GetAttribute("MinionState") ~= "Dead" then
			h.WalkSpeed = speed
			h:MoveTo(goal)
		end
	end)
end

-- Walk a held one to `goal`: straight when the way is clear, else along a path (its own).
local function walk(model: Model, root: BasePart, goal: Vector3, speed: number, t: number)
	if clear(root.Position, goal, movers()) then
		steer(model, goal, speed)
		return
	end
	local w = walks[model]
	if not w then
		local nw: Walk = {
			path = PathfindingService:CreatePath(AGENT),
			points = {},
			i = 0,
			goal = nil,
			nextAt = 0,
			busy = false,
		}
		walks[model] = nw
		w = nw
	end
	local ww = w :: Walk
	if not ww.busy and (not ww.goal or (ww.goal - goal).Magnitude > 4 or t >= ww.nextAt) then
		ww.goal = goal
		ww.nextAt = t + 1.5
		ww.busy = true
		local from = root.Position
		task.spawn(function()
			local ok = pcall(function()
				ww.path:ComputeAsync(from, goal)
			end)
			ww.busy = false
			if ok and ww.path.Status == Enum.PathStatus.Success then
				ww.points = ww.path:GetWaypoints()
				ww.i = math.min(2, #ww.points)
			else
				ww.points = {}
				ww.i = 0
			end
		end)
	end
	local wp = ww.points[ww.i]
	if wp and (flat(wp.Position) - flat(root.Position)).Magnitude < 2 then
		ww.i += 1
		wp = ww.points[ww.i]
	end
	steer(model, if wp then wp.Position else goal, speed)
end

local function hold(model: Model, t: number): boolean
	local c = cults[model]
	if not c then
		return false
	end
	if t < c.riseUntil then
		return true
	end
	local l = leases[model]
	if l and l.goal then
		local s = model:GetAttribute("MinionState")
		if s == "Chase" or s == "Hurt" or s == "Dead" then
			-- (It has someone, or someone has it: Minions' from here. Losing them is losing them.)
			l.goal = nil
		elseif l.speed <= 0 then
			turnTo(c, l.goal - c.root.Position)
			return true
		else
			walk(model, c.root, l.goal, l.speed, t)
			return true
		end
	end
	if not c.vigil then
		return false
	end
	sense(c, t)
	return c.vigil or t < c.riseUntil
end

-- The sexton's keys ------------------------------------------------------------------------------

local function dropRing(c: Cult)
	for _, p in c.ring do
		p:Destroy()
	end
	table.clear(c.ring)
	c.keys = false
	if c.prompt then
		c.prompt:Destroy()
		c.prompt = nil
	end
end

local function hang(c: Cult)
	local m = c.model
	local hip = m:FindFirstChild("LowerTorso") or m:FindFirstChild("Body") or c.root
	if not hip:IsA("BasePart") then
		return
	end
	local at = hip.CFrame * CFrame.new(hip.Size.X / 2 + 0.06, 0, -0.1)
	local function piece(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = "SextonKeys"
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.Metal
		p.Reflectance = 0.25
		if shape then
			p.Shape = shape
		end
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.Parent = m
		local w = Instance.new("WeldConstraint")
		w.Part0 = hip
		w.Part1 = p
		w.Parent = p
		table.insert(c.ring, p)
		return p
	end
	local brass = Color3.fromRGB(150, 118, 58)
	local iron = Color3.fromRGB(70, 66, 62)
	piece(Vector3.new(0.08, 0.55, 0.55), at * CFrame.new(0, -0.2, 0), iron, Enum.PartType.Cylinder)
	piece(Vector3.new(0.08, 0.75, 0.16), at * CFrame.new(0, -0.75, 0.08) * CFrame.Angles(0.15, 0, 0), brass)
	piece(Vector3.new(0.08, 0.6, 0.14), at * CFrame.new(0, -0.68, -0.12) * CFrame.Angles(-0.2, 0, 0), iron)
	local prompt = Kit.prompt(c.root, "Lift the keys", "Rope belt", 1.6, 5.5)
	prompt.Enabled = c.vigil
	c.prompt = prompt
	prompt.Triggered:Connect(function(p)
		if not c.vigil or not c.keys or not Game.Survivors.isAlive(p) then
			return
		end
		if p:GetAttribute("Crouching") ~= true then
			local r = Game.Survivors.root(p)
			wake(c, os.clock(), "bump", r and r.Position)
			notify(p, "His hand closes on your wrist.", PALE)
			return
		end
		dropRing(c)
		sextonKey = false
		Game.Items.give(p, "Key_Vestry", 1)
		sfx("KeyJingle", c.root.Position, { Volume = 0.25, PlaybackSpeed = 1.15 })
		notify(p, "You lift the VESTRY KEY. The hymn doesn't falter.", PALE)
		Game.Round.reward(p, 3, "Lifted the sexton's key")
		if api.onFound then
			api.onFound("Key_Vestry", p)
		end
	end)
end

local function giveKeys(c: Cult)
	c.keys = true
	hang(c)
end

-- The vestry key lying on the floor where `pos` is (or at the sexton's post if there's no floor).
local function dropKey(pos: Vector3)
	local post = Kit.W(-5, TF, 125.4)
	local spot = floorAt(pos, 3, 14) or floorAt(post, 3, 6) or post
	if api.spawnItem then
		keyLoose = true
		api.spawnItem(
			"Key_Vestry",
			CFrame.new(spot + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5))
				* CFrame.Angles(0, math.random() * 6, 0)
		)
	end
end

local function onDeath(model: Model, killer: Player?)
	local c = cults[model]
	cults[model] = nil
	if not c then
		return
	end
	c.vigil = false
	if c.tween then
		c.tween:Cancel()
	end
	if c.keys then
		local at = c.root.Position
		dropRing(c)
		sextonKey = false
		-- (Like everything a kill leaves: its killer has it at once. Nobody's: it falls.)
		if killer and killer.Parent and Game.Survivors.isAlive(killer) then
			Game.Items.give(killer, "Key_Vestry", 1)
			sfx("KeyJingle", at, { Volume = 0.3, PlaybackSpeed = 1.1 })
			notify(killer, "Off his rope belt: the VESTRY KEY.", PALE)
			if api.onFound then
				api.onFound("Key_Vestry", killer)
			end
		else
			dropKey(at)
		end
	elseif c.prompt then
		c.prompt:Destroy()
		c.prompt = nil
	end
end

-- Spawning -----------------------------------------------------------------------------------------

local function track(model: Model, role: string, face: Vector3, home: Vector3, keys: boolean?)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model.PrimaryPart :: BasePart
	local t = os.clock()
	local c: Cult = {
		model = model,
		humanoid = humanoid,
		root = root,
		role = role,
		vigil = false,
		face = face,
		home = home,
		hip = humanoid.HipHeight,
		riseUntil = 0,
		lit = 0,
		lastSense = t,
		idleSince = t,
		lastCall = -math.huge,
		keys = false,
		ring = {},
		prompt = nil,
		tween = nil,
	}
	cults[model] = c
	model:SetAttribute("CultRole", role)
	model:SetAttribute("Vigil", false)
	model:GetAttributeChangedSignal("MinionState"):Connect(function()
		-- (Deferred: Minions sets TargetId just after the state.)
		task.defer(function()
			if cults[model] == c then
				onState(c)
			end
		end)
	end)
	if keys then
		giveKeys(c)
	end
	if role == "Vigil" then
		kneel(c, true)
	end
	return c
end

-- One cultist with its feet at `feet` (snapped to the floor), facing `face`. id = once a round.
local function spawn(id: string?, role: string, feet: Vector3, face: Vector3, keys: boolean?): Model?
	local ground = floorAt(feet, 3, 10) or feet
	local f = flat(face)
	f = if f.Magnitude > 0.01 then f.Unit else -Vector3.zAxis
	local cf = CFrame.lookAt(ground, ground + f)
	pendingRole = role
	local kind = if role == "Seeker" then SEEKER else KIND
	local model = if id then Game.Minions.spawnOnce(id, kind, cf) else Game.Minions.spawn(kind, cf)
	pendingRole = nil
	if not model then
		return nil
	end
	track(model, role, f, ground, keys)
	return model
end

-- Back to their prayers, hints, and the like (twice a second while a round runs).
local function watch(my: number)
	while my == token do
		task.wait(0.5)
		local t = os.clock()
		for model, c in cults do
			if not model.Parent then
				cults[model] = nil
				continue
			end
			local s = model:GetAttribute("MinionState")
			if s == "Dead" then
				continue
			end
			if
				c.role == "Vigil"
				and not c.vigil
				and s == "Idle"
				and t - c.idleSince > REVIGIL
				and flat(c.root.Position - c.home).Magnitude < 14
			then
				kneel(c)
			end
			if c.vigil then
				for _, p in Game.Survivors.alivePlayers() do
					local r = Game.Survivors.root(p)
					if r and not p:GetAttribute("Hidden") then
						local dist = (r.Position - c.root.Position).Magnitude
						-- (Before a torch held on it from LIGHT_RANGE could break its trance.)
						if dist < LIGHT_RANGE + 2 and clear(r.Position, headOf(c).Position, movers()) then
							hintOnce(
								"CultSeen",
								p,
								"A gold mask kneels, praying. Crouch, stay quiet, keep your light off it.",
								GOLD
							)
							if c.keys and dist < 13 then
								hintOnce(
									"CultKeys",
									p,
									"Keys on his belt. Crouch behind him and hold E to lift them.",
									GOLD
								)
							end
						end
					end
				end
			end
		end
	end
end

-- API ----------------------------------------------------------------------------------------------

-- Was that shriek a husk's? (Minions lets it out at the husk's root, the same tick.)
local function huskAt(at: Vector3): boolean
	local folder = workspace:FindFirstChild("Minions")
	if not folder then
		return false
	end
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Minion") == "Husk" then
			local r = m.PrimaryPart
			if r and (r.Position - at).Magnitude < 3 then
				return true
			end
		end
	end
	return false
end

local function inTemple(p: Vector3): boolean
	local b = Data.Layout.Temple
	return p.X >= b.min.X and p.X <= b.max.X and p.Y >= b.min.Y and p.Y <= b.max.Y and p.Z >= b.min.Z and p.Z <= b.max.Z
end

-- Minions' answersShriek: awake (not at prayer, not being walked somewhere), a husk's, not in the temple.
local function answers(model: Model, at: Vector3): boolean
	local c = cults[model]
	if not c or c.vigil then
		return false
	end
	local l = leases[model]
	if l and l.goal then
		return false -- (Night3/Attention sends its own to look: see its shriek listener)
	end
	return not inTemple(at) and huskAt(at)
end

function Cultists.define(game_)
	Game = game_
	local base = {
		build = EnemyRig.builder("Cultist"),
		onSpawn = function(m: Model)
			EnemyRig.animate(m, { lookIdle = pendingRole ~= "Vigil" })
		end,
		health = 7,
		speed = 14,
		wander = 4.5,
		sight = 26,
		hearing = CALL_HEAR,
		reach = 4.4,
		damage = 22,
		biteCooldown = 1.35,
		knock = 0.4,
		knockback = 0.25,
		stagger = 0.4,
		poise = 1.3, -- (the first blow staggers one; batting on, it fights through)
		finisher = { reach = 2.5, time = 2 },
		shriek = 70,
		answersShriek = answers,
		answerRange = ANSWER_RANGE,
		drops = { ammo = { 0.5, 2, 4 }, coins = { 0.7, 2, 5 } }, -- (tithe money, and the odd few rounds)
		leash = 80,
		voice = 0.84, -- (deep: Minions plays its sounds lower)
		sounds = { Alert = "N3CultCall", Bite = "N3CultClaw", Hit = "N3CultGrunt", Die = "N3CultDie" },
		killTitle = "THE OFFERING, RETURNED",
		killText = "They sang over you all the way back to the pit.",
		feedText = "was carried back to the pit by the Choir",
		resultText = "Taken back by the Choir",
		rewardName = "cultist",
		reward = 2,
		agent = AGENT,
		hold = hold,
		onDeath = onDeath,
		-- (Its body, looked over: Minions' Inspect.)
		inspect = {
			"The mask's slipped. Under it, one of the islanders from the ferry. Still smiling.",
			"Gold paint on beaten tin. Behind it, a face I saw pouring drinks on the ferry.",
			"Bare feet cut to ribbons, a rope belt. He's walked these halls a long time.",
			"Wax under his nails. He lit those candles himself, to keep it off him.",
		},
	}
	-- A seeker: the same, searching the island. It ranges far (the director walks it there and
	-- back), and you hear it in the jungle before it's close.
	local seeker = table.clone(base)
	seeker.leash = 420
	seeker.answerRange = SEEKER_ANSWER
	seeker.warn = SEEKER_WARN
	seeker.killText = "Found in the dark, by people singing."
	seeker.feedText = "was found by the Choir"
	seeker.resultText = "Found by the Choir"
	seeker.inspect = {
		"Mud to the knees. He's been out searching the island all night. For me.",
		"He was humming right up to the end. I can still hear it.",
		"Rain's washed the gold half off his mask. The face under it is younger than mine.",
	}
	-- When one spots you: straight in, round to your back, or it backs off (Night3/Tactics). Out on
	-- the island a seeker creeping up makes the odd soft step in the leaves.
	Tactics.wrap(Game, base, {
		breakSpeed = 11,
		circleSpeed = 13,
		creepSpeed = 8,
		creepCatch = 12,
		fleeSpeed = 15,
		agent = AGENT,
	})
	Tactics.wrap(Game, seeker, {
		breakSpeed = 12,
		circleSpeed = 14,
		creepSpeed = 8.5,
		creepCatch = 12.5,
		fleeSpeed = 15,
		agent = AGENT,
		steps = SEEKER_WARN.step,
		stepVolume = 0.45,
	})
	Game.Minions.define(KIND, base)
	Game.Minions.define(SEEKER, seeker)
	-- A vigil breaks for a noise close by. ("Choir" is one of them calling: that carries further.)
	if listening then
		return
	end
	listening = true
	Game.Noise.listen(function(pos: Vector3, radius: number, kind: string)
		if kind == "Phone" or kind == "Snuff" or kind == "ChoirStep" then
			return
		end
		local reach = if kind == "Choir"
			then math.min(radius * CALL_HEAR, CALL_RADIUS)
			else math.min(radius * VIGIL_HEARING, VIGIL_MAX)
		local t = os.clock()
		for _, c in cults do
			if c.vigil and c.model.Parent and (pos - c.root.Position).Magnitude < reach then
				wake(c, t, "noise", pos)
			end
		end
	end)
end

-- `api`: { spawnItem(item, cf), notify(p?, text, color?), hintOnce(key, p?, text, color?),
--          onFound(item, p) }
function Cultists.init(out: { [string]: any }, api_: { [string]: any })
	data = out
	api = api_
end

-- New round: does the sexton have the vestry key this time?
function Cultists.reset(keyOnSexton: boolean)
	token += 1
	table.clear(cults)
	table.clear(leases)
	table.clear(walks)
	sextonKey = keyOnSexton
	keyLoose = false
	sexton = nil
end

function Cultists.sextonHasKey(): boolean
	return sextonKey
end

-- The sexton's key fell off him (he's dead) and nobody's carried it to the vestry yet.
function Cultists.keyLoose(): boolean
	return keyLoose
end

-- The basement, at round start.
function Cultists.start(blocked: string?)
	local my = token
	task.spawn(watch, my)
	-- The catacomb passage the rockfall left open: one kneels in it, facing the chamber.
	local side = if blocked == "East" then -1 else 1
	spawn("N3Cult:Passage", "Vigil", Kit.W(side * 74, BF, 98), Vector3.new(-side, 0, 0))
	-- The robing room, where they slept: one walks it.
	spawn("N3Cult:Robing", "Patrol", Kit.W(55, BF, 18), Vector3.new(-1, 0, 0.3))
	if #Game.Nights.participants() >= 3 then
		-- The crypt: one praying at the writing on the wall.
		spawn("N3Cult:Crypt", "Vigil", Kit.W(-107, BF, 117.5), Vector3.zAxis)
	end
end

-- Someone is past the grate: the temple's.
function Cultists.startTemple()
	-- The sexton, before the idol (with the vestry key on his belt, this round or not).
	local m = spawn("N3Cult:Sexton", "Vigil", Kit.W(-5, TF, 126.6), Vector3.zAxis, sextonKey)
	if m then
		sexton = m
	end
	if sextonKey and not m and not Cultists.sextonModel() then
		-- (Never lose the key: lay it at his post.)
		sextonKey = false
		dropKey(Kit.W(-5, TF, 125.4))
	end
	-- One walks the west aisle, by the vestry door.
	spawn("N3Cult:Aisle", "Patrol", Kit.W(-25, TF, 84), Vector3.new(0, 0, -1))
end

function Cultists.sextonModel(): Model?
	for model, c in cults do
		if c.keys then
			return model
		end
	end
	return nil
end

-- A cage wrenched open (Captives): the first one brings one of them down the passages to look.
function Cultists.cage(pos: Vector3, player: Player?)
	local nodes = data and data.Nodes and data.Nodes.Basement
	if not nodes or not Game then
		return
	end
	local my = token
	local filter = movers()
	local best, bestScore = nil, -math.huge
	for _, n in nodes do
		local d = (n - pos).Magnitude
		if d > 28 and d < 64 then
			local seen = false
			local nearest = math.huge
			for _, p in Game.Survivors.alivePlayers() do
				local r = Game.Survivors.root(p)
				if r then
					nearest = math.min(nearest, (r.Position - n).Magnitude)
					if not seen and clear(n + Vector3.new(0, 1, 0), r.Position, filter) then
						seen = true
					end
				end
			end
			if not seen and nearest > 24 then
				local score = -math.abs(d - 42)
				if score > bestScore then
					best, bestScore = n, score
				end
			end
		end
	end
	if not best then
		return
	end
	local m = spawn("N3Cult:Cage", "Hunter", best - Vector3.new(0, 2, 0), pos - best)
	if not m then
		return
	end
	task.delay(0.3, function()
		if my == token and m.Parent then
			summon(pos, (m:GetPivot().Position - pos).Magnitude + 6)
		end
	end)
	if player then
		notify(player, "Bare feet on stone, down the passages. Coming this way.", PALE)
	end
end

-- The motor's running: the last of the Choir come down the path to the dock for their offering.
function Cultists.dock(land: Vector3, toward: Vector3)
	if not Game then
		return
	end
	local my = token
	local alive = #Game.Survivors.alivePlayers()
	local n = if alive <= 1 then 1 elseif alive >= 4 then 3 else 2
	local dir = flat(toward - land)
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.zAxis
	local side = dir:Cross(Vector3.yAxis)
	local list = {}
	for i = 1, n do
		local lateral = (i - (n + 1) / 2) * 5
		local feet: Vector3? = nil
		for _, back in { 46, 38, 56 } do
			feet = groundAt(land + dir * back + side * lateral)
			if feet then
				break
			end
		end
		if feet then
			local m = spawn("N3Cult:Dock:" .. i, "Hunter", feet, -dir)
			if m then
				table.insert(list, m)
			end
		end
	end
	if #list == 0 then
		return
	end
	notify(nil, "Gold masks, coming down the path to the dock.", PALE)
	task.delay(0.3, function()
		if my ~= token then
			return
		end
		local far = 0
		for _, m in list do
			if m.Parent then
				far = math.max(far, (m:GetPivot().Position - land).Magnitude)
			end
		end
		summon(land, far + 8)
	end)
end

function Cultists.stop()
	token += 1
	table.clear(cults)
	table.clear(leases)
	table.clear(walks)
end

-- Seekers (Night3/Attention) ----------------------------------------------------------------------

-- One seeker standing at `feet`, facing `face`, already leased (standing still until driven).
function Cultists.spawnSeeker(feet: Vector3, face: Vector3): Model?
	if not Game then
		return nil
	end
	local m = spawn(nil, "Seeker", feet, face)
	if m then
		leases[m] = { goal = nil, speed = 0 }
	end
	return m
end

-- Take one over (false: it isn't one of the Choir's).
function Cultists.lease(model: Model): boolean
	if not cults[model] then
		return false
	end
	leases[model] = leases[model] or { goal = nil, speed = 0 }
	return true
end

-- Walk a leased one to `goal` at `speed` (speed 0: stand, facing it); goal nil: Minions' again for
-- now (it hunts, wanders), though it stays leased.
function Cultists.drive(model: Model, goal: Vector3?, speed: number?)
	local l = leases[model]
	if l then
		l.goal = goal
		l.speed = speed or 0
	end
end

function Cultists.free(model: Model)
	leases[model] = nil
	walks[model] = nil
	model:SetAttribute("Hush", nil)
end

function Cultists.leased(model: Model): boolean
	return leases[model] ~= nil
end

-- Stop its hymn (client/Nights/Night3/Cultists): it's listening. false: singing again.
function Cultists.hush(model: Model, on: boolean)
	model:SetAttribute("Hush", if on then true else nil)
end

-- Gone back into the jungle (a seeker nobody's looking at).
function Cultists.despawn(model: Model)
	leases[model] = nil
	walks[model] = nil
	cults[model] = nil
	model:Destroy()
end

-- Every living seeker.
function Cultists.seekers(): { Model }
	local out = {}
	for model, c in cults do
		if c.role == "Seeker" and model.Parent and model:GetAttribute("MinionState") ~= "Dead" then
			table.insert(out, model)
		end
	end
	return out
end

-- One of a seeker's body sounds (SEEKER_WARN: rustle / step / brush / crack / run) at `where`.
function Cultists.cue(where: Vector3 | BasePart, kind: string, volume: number?, maxDistance: number?)
	local list = (SEEKER_WARN :: any)[kind] or SEEKER_WARN.rustle
	Net.Event:FireAllClients("Sfx", list[math.random(1, #list)], where, {
		Volume = (CUE_VOLUME[kind] or 0.9) * SEEKER_WARN.volume * (volume or 1),
		PlaybackSpeed = SEEKER_WARN.pitch * (0.92 + math.random() * 0.14),
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = 14,
		RollOffMaxDistance = maxDistance or (SEEKER_WARN.range + 15),
	})
end

-- The island floor under `p` (terrain; nil in the sea).
function Cultists.groundAt(p: Vector3): Vector3?
	return groundAt(p)
end

-- Debug ----------------------------------------------------------------------------------------------

-- `n` of them ~12 studs in front of `player`, facing them (vigil = on their knees; seeker = the
-- island's kind, unleased).
function Cultists.debugSpawn(player: Player, n: number, vigil: boolean, seeker: boolean?): number
	local r = Game.Survivors.root(player)
	if not r then
		return 0
	end
	local count = 0
	for i = 1, n do
		local lateral = (i - (n + 1) / 2) * 3.5
		local at = (r.CFrame * CFrame.new(lateral, 0, -12)).Position
		local feet = floorAt(at, 4, 14) or (at - Vector3.new(0, 3, 0))
		local role = if seeker then "Seeker" elseif vigil then "Vigil" else "Patrol"
		if spawn(nil, role, feet, r.Position - feet) then
			count += 1
		end
	end
	return count
end

function Cultists.describe(): string
	local out = {}
	for model, c in cults do
		local p = c.root.Position - Data.Layout.Origin
		table.insert(
			out,
			string.format(
				"%s %s%s%s%s at (%d, %d, %d)",
				c.role,
				tostring(model:GetAttribute("MinionState")),
				if c.vigil then " (praying)" else "",
				if c.keys then " +keys" else "",
				if leases[model] then " (leased)" else "",
				math.floor(p.X),
				math.floor(p.Y),
				math.floor(p.Z)
			)
		)
	end
	return string.format(
		"%d cultists (body %s), sexton key %s: %s",
		#out,
		if EnemyRig.available("Cultist") then "imported" else "stand-in",
		tostring(sextonKey),
		table.concat(out, " · ")
	)
end

-- Put the vestry key on the sexton's belt this round (spawning the temple's two if they aren't out).
function Cultists.debugSexton(): string
	if not (sexton and sexton.Parent) then
		Cultists.startTemple()
	end
	local c = sexton and cults[sexton]
	if not c then
		return "no sexton (killed this round?)"
	end
	if not c.keys then
		sextonKey = true
		giveKeys(c)
	end
	return "the sexton has the vestry key" .. (if c.vigil then ", praying" else ", awake")
end

function Cultists.wakeAll()
	local t = os.clock()
	for _, c in cults do
		wake(c, t, "noise", nil)
	end
end

return Cultists
