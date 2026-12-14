-- ModuleScript → ServerScriptService.Server.EnemyRig
-- Bodies for the nights' enemies (everything but the teacher, see TeacherRig): models made the
-- way he was (Hunyuan3D 2.1 from an image, decimated + normal-baked in Blender:
-- assets/enemies/<Name>), kept in ServerStorage.CreatorStore.Enemies.<Name> with their feet at
-- the origin, facing -Z, scripts stripped.
--
--   • R15 bodies (rigged by Roblox's avatar auto-setup): walk / run / idle keyframe animations
--     on the server (they replicate), matched to how fast it's really going, plus a lunge when
--     it bites (Minions' BiteAt) and a dead stop while it's Frozen. They ragdoll on death.
--   • Pieces (the bat and the rat: a Body + WingL/WingR or Tail1/Tail2 MeshParts): joined here
--     with Motor6Ds at the cuts; client/EnemyFX flaps, sways and bobs them.
--
-- Use with Game.Minions:
--   Game.Minions.define("Cultist", {
--     build = EnemyRig.builder("Cultist"),        -- or EnemyRig.builder("Cultist", { scale = 1.2 })
--     onSpawn = EnemyRig.animate,                  -- (pieces need nothing: the client animates them)
--     health = 4, ...
--   })
-- Until a template is imported, `build` borrows another body if EnemyRig.BORROWS names one (at
-- this one's own size), else gives a stand-in of the right size (a dark, faceless block body;
-- StandIn = true), so a night still plays; EnemyRig.available(name) says whether there's a body.

local ServerStorage = game:GetService("ServerStorage")

local EnemyRig = {}

export type Spec = {
	scale: number, -- template (5.6 studs tall as generated) -> in game
	kind: string, -- "R15" | "Bat" | "Rat"
	root: Vector3?, -- R15: HumanoidRootPart X/Z at this scale (narrower than the shoulders; Y stays
	-- the template's, which sets how high the body stands)
	hover: number?, -- Bat: body height above the ground
	reach: Vector3?, -- R15: (to a side, ahead, behind) of the root's middle, animated (see SPECS)
	lunge: Vector2?, -- R15: (to a side, ahead) in its attack
}

-- How big each one stands in the game. (5.6 studs tall as generated; the teacher is 8.4.)
-- `reach` and `lunge` (2026-12-14, server/Clearance: what keeps a body's arms out of walls): how
-- far the body gets from its root's middle at this scale. reach: to either side, ahead and behind,
-- over its idle, walk and run. lunge: to a side and ahead in its attack (it throws the arms out:
-- a hall creep's 2 studs to a side become 6.4) and stood looking about. Measured live from the
-- limbs' boxes (so a little over) while each one walked, ran and bit.
EnemyRig.SPECS = {
	-- 6.7 tall, a lost miner
	CaveCreep = {
		scale = 1.2,
		kind = "R15",
		root = Vector3.new(2, 0, 1.2),
		reach = Vector3.new(1.9, 2.8, 1.9),
		lunge = Vector2.new(4.5, 3.8),
	},
	-- 7.0 tall
	CaveCreepPale = {
		scale = 1.25,
		kind = "R15",
		root = Vector3.new(2, 0, 1.2),
		reach = Vector3.new(2.5, 2.95, 1.95),
		lunge = Vector2.new(4.95, 4),
	},
	-- 6.2 tall
	Cultist = {
		scale = 1.1,
		kind = "R15",
		root = Vector3.new(2, 0, 1.2),
		reach = Vector3.new(2, 2.7, 2.1),
		lunge = Vector2.new(3.6, 2.7),
	},
	-- 9.8 tall
	Bigfoot = {
		scale = 1.75,
		kind = "R15",
		root = Vector3.new(3.4, 0, 2),
		reach = Vector3.new(6, 5.2, 3.85), -- (4.5 to a side walking; 6 reared up, 7.2 calling)
		lunge = Vector2.new(8.2, 6.6),
	},
	-- 7.8 tall, all limbs
	ForestCreep = {
		scale = 1.4,
		kind = "R15",
		root = Vector3.new(1.8, 0, 1.1),
		reach = Vector3.new(1.85, 2.7, 3.25),
		lunge = Vector2.new(5, 4.1),
	},
	-- 8.1 tall
	HallCreep = {
		scale = 1.45,
		kind = "R15",
		root = Vector3.new(1.8, 0, 1.1),
		reach = Vector3.new(2.1, 3.75, 2.5),
		lunge = Vector2.new(6.4, 5),
	},
	-- 2.5 tall
	Gnome = {
		scale = 0.45,
		kind = "R15",
		root = Vector3.new(1.2, 0, 1),
		reach = Vector3.new(1.25, 1.5, 0.95),
		lunge = Vector2.new(1.6, 1.45),
	},
	GhostKid = { scale = 0.6, kind = "R15", root = Vector3.new(1.3, 0, 0.9) }, -- 3.4 tall
	-- 9.5 tall, covered in faces
	FleshKing = {
		scale = 1.7,
		kind = "R15",
		root = Vector3.new(3.2, 0, 2),
		reach = Vector3.new(4.9, 4.8, 2.7),
		lunge = Vector2.new(7.8, 6.35),
	},
	-- 7.0 tall, black, a white mask
	Shade = {
		scale = 1.25,
		kind = "R15",
		root = Vector3.new(1.8, 0, 1.1),
		reach = Vector3.new(2.25, 2.6, 2.95),
		lunge = Vector2.new(4.2, 3.6),
	},
	-- 7.3 tall, pale, grinning
	Skinwalker = {
		scale = 1.3,
		kind = "R15",
		root = Vector3.new(1.8, 0, 1.1),
		reach = Vector3.new(2.85, 3.3, 3),
		lunge = Vector2.new(5.15, 4.05),
	},
	Rat = { scale = 0.14, kind = "Rat" }, -- ~2.6 long nose to tail tip
	Bat = { scale = 0.28, kind = "Bat", hover = 4.2 }, -- ~3.3 wingspan, flies at head height
} :: { [string]: Spec }

-- Roblox's own R15 cycles, and the lunge generated on the teacher's (R15) rig.
EnemyRig.ANIMS = {
	idle = "rbxassetid://16562317918",
	walk = "rbxassetid://16562332340",
	run = "rbxassetid://16562326358",
	attack = "rbxassetid://130514355911240",
	look = "rbxassetid://122073865582192",
}
-- Studs/s at which a default avatar's walk / run cycles don't slide (R15 Animate's numbers);
-- a body's are scaled by its hip height against a default avatar's 2.
local WALK_NATURAL = 6.4
local RUN_NATURAL = 12.8

-- A body that was never made wears one that was, at its own size (SPECS[name]). 2026-12-13: the
-- flesh king's and the skinwalker's drawings were turned down by Roblox's mesh generator (too
-- gory) and let go: the walker wears the pale cave creep's body (thin, pale, grinning: close to
-- its own drawing), the king Bigfoot's (the one hulking body there is). A template put in the
-- store under their own names takes over at once.
EnemyRig.BORROWS = { Skinwalker = "CaveCreepPale", FleshKing = "Bigfoot" } :: { [string]: string }

local function template(name: string): Model?
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local folder = store and store:FindFirstChild("Enemies")
	local t = folder and folder:FindFirstChild(name)
	if not t and folder and EnemyRig.BORROWS[name] then
		t = folder:FindFirstChild(EnemyRig.BORROWS[name])
	end
	return if t and t:IsA("Model") then t else nil
end

function EnemyRig.available(name: string): boolean
	return template(name) ~= nil
end

local function spec(name: string, opts: { [string]: any }?): Spec
	local base = EnemyRig.SPECS[name] or { scale = 1, kind = "R15" }
	local s = table.clone(base) :: any
	for k, v in opts or {} do
		s[k] = v
	end
	return s
end

local function strip(m: Model)
	-- (Never anything runnable from an imported model.)
	for _, d in m:GetDescendants() do
		if
			d:IsA("LuaSourceContainer")
			or d:IsA("BindableEvent")
			or d:IsA("BindableFunction")
			or d:IsA("RemoteEvent")
		then
			d:Destroy()
		end
	end
end

local function humanoidSetup(h: Humanoid)
	h.AutomaticScalingEnabled = false
	h.MaxHealth = 100
	h.Health = 100
	h.BreakJointsOnDeath = false
	h.RequiresNeck = false
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	h.UseJumpPower = true
	h.JumpPower = 0
	if not h:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = h
	end
end

-- A faceless stand-in of about the right size, until the real body is imported.
local warned: { [string]: boolean } = {}
local function standIn(name: string, at: CFrame, s: Spec): Model
	if not warned[name] then
		warned[name] = true
		warn("[EnemyRig] no CreatorStore.Enemies." .. name .. " yet: using a stand-in")
	end
	local m = Instance.new("Model")
	m.Name = name
	local tall = if s.kind == "R15" then 5.6 * s.scale elseif s.kind == "Bat" then 0.8 else 0.7
	local wide = if s.kind == "R15" then math.max(1, tall * 0.28) elseif s.kind == "Bat" then 3 else 0.8
	local long = if s.kind == "Rat" then 2.2 else math.max(0.6, wide * 0.5)
	local up = if s.kind == "Bat" then (s.hover or 4) else 0
	local rootSize = Vector3.new(
		if s.root then s.root.X else math.min(wide, 2),
		math.max(0.6, tall * 0.4),
		if s.root then s.root.Z else math.min(long, 1.4)
	)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = rootSize
	root.Transparency = 1
	root.CanTouch = false
	root.CFrame = at * CFrame.new(0, rootSize.Y / 2 + (if s.kind == "R15" then tall * 0.3 else 0), 0)
	root.Parent = m
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(wide, tall, long)
	body.Color = Color3.fromRGB(28, 24, 24)
	body.Material = Enum.Material.SmoothPlastic
	body.CanCollide = false
	body.CanTouch = false
	body.Massless = true
	body.CFrame = at * CFrame.new(0, tall / 2 + up, 0)
	body.Parent = m
	local w = Instance.new("Weld")
	w.Part0 = root
	w.Part1 = body
	w.C0 = root.CFrame:ToObjectSpace(body.CFrame)
	w.Parent = root
	if s.kind == "R15" then
		local head = Instance.new("Part")
		head.Name = "Head"
		head.Size = Vector3.new(wide * 0.6, wide * 0.6, wide * 0.6)
		head.Color = body.Color
		head.CanCollide = false
		head.CanTouch = false
		head.Massless = true
		head.CFrame = at * CFrame.new(0, tall + head.Size.Y / 2, 0)
		head.Parent = m
		local hw = Instance.new("Weld")
		hw.Part0 = body
		hw.Part1 = head
		hw.C0 = body.CFrame:ToObjectSpace(head.CFrame)
		hw.Parent = body
	end
	local h = Instance.new("Humanoid")
	h.HipHeight = if s.kind == "R15" then tall * 0.3 else 0
	h.Parent = m
	humanoidSetup(h)
	m.PrimaryPart = root
	root.PivotOffset = CFrame.new(0, -(rootSize.Y / 2 + h.HipHeight), 0) -- (pivot = the feet)
	m:SetAttribute("StandIn", true)
	m:SetAttribute("AnimRig", "StandIn")
	return m
end

-- R15 body from an auto-setup template.
local function buildR15(name: string, tpl: Model, at: CFrame, s: Spec): Model
	local m = tpl:Clone()
	m.Name = name
	strip(m)
	local h = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	h.AutomaticScalingEnabled = false -- (its R15 scale values would re-size the parts when parented)
	m:PivotTo(CFrame.new())
	m:ScaleTo(s.scale)
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart
	if s.root then
		root.Size = Vector3.new(s.root.X, root.Size.Y, s.root.Z) -- (same centre, same height)
	end
	root.Transparency = 1
	root.CanCollide = true
	m.PrimaryPart = root
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanTouch = false
			if p ~= root then
				p.CanCollide = false
				p.Massless = true
			end
		end
	end
	humanoidSetup(h)
	m:SetAttribute("AnimRig", "Enemy")
	m:PivotTo(at)
	return m
end

-- A creature in rigid pieces: Body (+ WingL/WingR, or Tail1/Tail2). The model pivot sits on the
-- ground under the body, facing -Z. Joints go where each piece meets the one it hangs from.
local function hinge(part: BasePart, toward: BasePart, axis: Vector3): Vector3
	-- The middle of `part`'s bounding-box face that's nearest `toward`, along `axis` (world).
	local rel = part.CFrame:VectorToObjectSpace(axis)
	local half = part.Size / 2
	local local_ = Vector3.new(rel.X * half.X, rel.Y * half.Y, rel.Z * half.Z)
	local sideA = part.CFrame:PointToWorldSpace(local_)
	local sideB = part.CFrame:PointToWorldSpace(-local_)
	return if (sideA - toward.Position).Magnitude < (sideB - toward.Position).Magnitude then sideA else sideB
end

local function motor(name: string, p0: BasePart, p1: BasePart, at: CFrame)
	local j = Instance.new("Motor6D")
	j.Name = name
	j.Part0 = p0
	j.Part1 = p1
	j.C0 = p0.CFrame:ToObjectSpace(at)
	j.C1 = p1.CFrame:ToObjectSpace(at)
	j.Parent = p0
	return j
end

local function buildPieces(name: string, tpl: Model, at: CFrame, s: Spec): Model
	local m = tpl:Clone()
	m.Name = name
	strip(m)
	for _, d in m:GetDescendants() do
		if d:IsA("Humanoid") or d:IsA("JointInstance") or d:IsA("Constraint") then
			d:Destroy()
		end
	end
	m:PivotTo(CFrame.new())
	m:ScaleTo(s.scale)
	local body = m:FindFirstChild("Body") :: BasePart
	assert(body and body:IsA("BasePart"), name .. " template needs a Body part")
	local up = if s.kind == "Bat" then (s.hover or 4) else 0
	-- Lift the bat to flying height (its template rests on the ground).
	if up > 0 then
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.CFrame = CFrame.new(0, up, 0) * p.CFrame
			end
		end
	end
	local frame = CFrame.new() -- (the model's own axes: -Z forward, +Y up)
	local bsize = body.Size
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = if s.kind == "Bat"
		then Vector3.new(1.2, 1, 1.2)
		else Vector3.new(math.max(0.6, bsize.X * 0.9), math.max(0.5, bsize.Y * 0.7), math.max(0.8, bsize.Z * 0.6))
	root.Transparency = 1
	root.CanTouch = false
	root.CFrame = CFrame.new(body.Position.X, root.Size.Y / 2, body.Position.Z)
	root.Parent = m
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanTouch = false
			if p ~= root then
				p.CanCollide = false
				p.Massless = true
				p.CastShadow = true
			end
		end
	end
	motor("Root", root, body, frame.Rotation + body.Position)
	if s.kind == "Bat" then
		for _, wn in { "WingL", "WingR" } do
			local w = m:FindFirstChild(wn)
			if w and w:IsA("BasePart") then
				local side = if (w.Position - body.Position).X >= 0 then 1 else -1
				local h = hinge(w, body, Vector3.xAxis * side)
				local j = motor(wn, body, w, frame.Rotation + h)
				j:SetAttribute("Side", side)
			end
		end
	else
		local t1 = m:FindFirstChild("Tail1")
		local t2 = m:FindFirstChild("Tail2")
		if t1 and t1:IsA("BasePart") then
			motor("Tail1", body, t1, frame.Rotation + hinge(t1, body, Vector3.zAxis))
			if t2 and t2:IsA("BasePart") then
				motor("Tail2", t1, t2, frame.Rotation + hinge(t2, t1, Vector3.zAxis))
			end
		end
	end
	local h = Instance.new("Humanoid")
	h.HipHeight = 0
	h.Parent = m
	humanoidSetup(h)
	m.PrimaryPart = root
	root.PivotOffset = CFrame.new(0, -root.Size.Y / 2, 0) -- (pivot = the ground under it)
	m:SetAttribute("AnimRig", s.kind) -- "Bat" | "Rat" (client/EnemyFX)
	m:SetAttribute("RigidDeath", true)
	m:SetAttribute("Scale", s.scale)
	m:PivotTo(at)
	return m
end

-- The body `name` standing at `at` (its feet / the ground under it on at's Y, facing at's look).
function EnemyRig.build(name: string, at: CFrame, opts: { [string]: any }?): Model
	local s = spec(name, opts)
	local tpl = template(name)
	local m
	if not tpl then
		m = standIn(name, at, s)
	elseif s.kind == "R15" then
		m = buildR15(name, tpl, at, s)
	else
		m = buildPieces(name, tpl, at, s)
	end
	m:SetAttribute("Enemy", name)
	-- Its reach (server/Clearance.body reads these), at the size it's built: a scale of its own
	-- (Career's bigger big one) reaches that much further.
	local base = EnemyRig.SPECS[name]
	if s.reach and s.kind == "R15" then
		local k = if base and base.scale > 0 then s.scale / base.scale else 1
		m:SetAttribute("ReachSide", s.reach.X * k)
		m:SetAttribute("ReachAhead", s.reach.Y * k)
		m:SetAttribute("ReachBehind", s.reach.Z * k)
		m:SetAttribute("ReachTall", 5.6 * s.scale)
		if s.lunge then
			m:SetAttribute("LungeSide", s.lunge.X * k)
			m:SetAttribute("LungeAhead", s.lunge.Y * k)
		end
	end
	return m
end

-- A Minions def `build`: (cf) -> Model.
function EnemyRig.builder(name: string, opts: { [string]: any }?): (CFrame) -> Model
	return function(cf: CFrame): Model
		return EnemyRig.build(name, cf, opts)
	end
end

-- Drives an R15 body's animations from Minions' attributes (MinionState, BiteAt, Frozen) and its
-- real speed, until it leaves the world. A Minions def's onSpawn. Pieces and stand-ins: no-op.
-- opts.runFrom: faster than this it runs (default 1.4x its natural walk); opts.lookIdle: stood
-- still, it sometimes looks around; opts.rises: it can get back up after it's "Dead" (Minions'
-- second wind), so it keeps watching instead of stopping for good.
function EnemyRig.animate(m: Model, opts: { [string]: any }?)
	if m:GetAttribute("AnimRig") ~= "Enemy" then
		return
	end
	local humanoid = m:FindFirstChildOfClass("Humanoid")
	local root = m.PrimaryPart
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not humanoid or not root or not animator then
		return
	end
	local o = opts or {}
	local tracks: { [string]: AnimationTrack } = {}
	for name, id in EnemyRig.ANIMS do
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, track = pcall(function()
			return animator:LoadAnimation(a)
		end)
		if ok and track then
			track.Priority = if name == "attack"
				then Enum.AnimationPriority.Action
				elseif name == "look" or name == "idle" then Enum.AnimationPriority.Idle
				else Enum.AnimationPriority.Movement
			track.Looped = name ~= "attack"
			tracks[name] = track
		end
	end
	local scale = math.max(0.2, humanoid.HipHeight / 2)
	local walkNatural = WALK_NATURAL * scale
	local runNatural = RUN_NATURAL * scale
	local runFrom = o.runFrom or walkNatural * 1.4
	local current: string? = nil
	local frozen = false
	local function play(name: string, speed: number)
		local t = tracks[name]
		if not t then
			return
		end
		if current ~= name then
			for other, tr in tracks do
				if other ~= name and other ~= "attack" and tr.IsPlaying then
					tr:Stop(0.25)
				end
			end
			t:Play(0.25, 1, speed)
			current = name
			m:SetAttribute("Gait", name)
		elseif math.abs(t.Speed - speed) > 0.05 then
			t:AdjustSpeed(speed)
		end
	end
	-- How much of the lunge fits where it stands (Minions' BiteFit, server/Clearance: 1 with no wall
	-- near): the swing plays at that weight, over whatever its legs are doing, so its arms stop
	-- short of the wall; none of it fits, and there's no swing (the bite lands all the same).
	local function swing(a: AnimationTrack, fade: number, speed: number)
		local fit = m:GetAttribute("BiteFit")
		local weight = if typeof(fit) == "number" then math.clamp(fit, 0, 1) else 1
		if weight <= 0 then
			if a.IsPlaying then
				a:Stop(0.15)
			end
			return
		end
		a:Play(fade, weight, speed)
	end
	m:GetAttributeChangedSignal("BiteAt"):Connect(function()
		local a = tracks.attack
		if a and not frozen and m:GetAttribute("MinionState") ~= "Dead" then
			swing(a, 0.1, 1.7)
		end
	end)
	-- A finisher (server/Minions.finisher, KillAt/KillDur): a slow wind-up, then the two blows
	-- the server lands at 50% and 82% of its time.
	m:GetAttributeChangedSignal("KillAt"):Connect(function()
		local a = tracks.attack
		local at = m:GetAttribute("KillAt")
		if not a or typeof(at) ~= "number" then
			return
		end
		local dur = m:GetAttribute("KillDur") or 2
		for name, tr in tracks do
			if name ~= "attack" and name ~= "idle" and tr.IsPlaying then
				tr:Stop(0.2)
			end
		end
		play("idle", 0.4)
		if m:GetAttribute("KillSeq") then
			return -- (a scripted hold: it strikes on its KillBeat cues instead, below)
		end
		for _, when in { 0.5, 0.82 } do
			task.delay(math.max(0, dur * when - 0.3), function()
				if m:GetAttribute("KillAt") == at then
					swing(a, 0.08, 1.4)
				end
			end)
		end
	end)
	-- A scripted finisher's beats (Minions' Finisher sequences): a "slam" or "strike" swings.
	m:GetAttributeChangedSignal("KillBeat"):Connect(function()
		local a = tracks.attack
		local beat = m:GetAttribute("KillBeat")
		if a and typeof(beat) == "string" and (string.find(beat, "^slam") or string.find(beat, "^strike")) then
			swing(a, 0.05, 1.8)
		end
	end)
	local nextLook = os.clock() + 4 + math.random() * 6
	local down = false
	task.spawn(function()
		while m.Parent do
			local state = m:GetAttribute("MinionState")
			if state == "Dead" then
				if not down then
					down = true
					current = nil
					for _, tr in tracks do
						tr:Stop(0.1)
					end
				end
				if not o.rises then
					break
				end
				task.wait(0.25) -- (it may yet get up: Minions' second wind)
				continue
			end
			down = false
			local f = m:GetAttribute("Frozen") == true
			if f ~= frozen then
				frozen = f
				for _, tr in tracks do
					if tr.IsPlaying then
						tr:AdjustSpeed(if f then 0 else 1)
					end
				end
			end
			if not frozen then
				local v = root.AssemblyLinearVelocity
				local speed = Vector3.new(v.X, 0, v.Z).Magnitude
				local t = os.clock()
				if speed > runFrom then
					play("run", math.clamp(speed / runNatural, 0.6, 1.8))
				elseif speed > 0.6 then
					play("walk", math.clamp(speed / walkNatural, 0.5, 1.8))
				elseif
					o.lookIdle
					and tracks.look
					and (current == "look" or t > nextLook)
					and not m:GetAttribute("NearWall") -- (its arms come out to look: not beside a wall, server/Clearance)
				then
					if current ~= "look" then
						nextLook = t + 9 + math.random() * 8
						play("look", 1)
						task.delay(3.5, function()
							if current == "look" then
								current = nil
							end
						end)
					end
				else
					play("idle", 1)
				end
			end
			task.wait(0.15)
		end
	end)
end

return EnemyRig
