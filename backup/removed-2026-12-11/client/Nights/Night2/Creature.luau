-- ModuleScript → Client.Nights.Night2.Creature
-- Animates The Tallow Man locally (MonsterFX only animates the monster) and gives it a voice of
-- clicks and breath. Everything is procedural Motor6D.Transform work on the rig from
-- server/Nights/Night2/Rig.luau:
--   • a spider-quick crawl: diagonal pairs at a walk, a bounding gallop when it chases, every
--     hand and foot placed by two-bone IK so they plant on the surface (knuckles click as they land)
--   • the ceiling: `Perch` (server) is the rock's height above the floor; the whole body rolls up
--     and hangs from it while the collider walks the floor. It drops for the chase (thud).
--   • stop-motion stutter while it lurks near you, random twitches, a head that turns far too far
--     when you watch it (`WatchedBy`), a recoil and shriek in a beam (`Frozen`), a rearing kill pose
--   • its ember flares after it drinks a flame (`Fed`)
-- Per frame: one model, ~19 joints, no descendant scans.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Creature = {}

local player = Players.LocalPlayer
local Audio: any

local TAU = math.pi * 2
local V3 = Vector3.new

-- Rest pivots in model space (ground y = 0, facing -Z). Must match Rig.luau.
local PIV = {
	Root = V3(0, 3, 0),
	Spine = V3(0, 3.3, 1.0),
	Chest = V3(0, 3.4, -0.65),
	Neck = V3(0, 3.75, -2.4),
	Jaw = V3(0, 3.72, -2.9),
}

type Limb = {
	side: number,
	arm: boolean,
	joints: { string },
	a: Vector3,
	b: Vector3,
	c: Vector3,
	walk: number, -- phase offsets
	gallop: number,
	swinging: boolean,
}

local function limb(side: number, arm: boolean, walk: number, gallop: number): Limb
	local s = if side < 0 then "Left" else "Right"
	if arm then
		return {
			side = side,
			arm = true,
			joints = { s .. "Shoulder", s .. "Elbow", s .. "Wrist" },
			a = V3(side * 0.9, 3.65, -2.0),
			b = V3(side * 2.35, 5.05, -2.7),
			c = V3(side * 2.05, 0.55, -4.0),
			walk = walk,
			gallop = gallop,
			swinging = false,
		}
	end
	return {
		side = side,
		arm = false,
		joints = { s .. "Hip", s .. "Knee", s .. "Ankle" },
		a = V3(side * 0.65, 3.15, 2.1),
		b = V3(side * 2.3, 5.2, 2.7),
		c = V3(side * 2.0, 0.5, 3.9),
		walk = walk,
		gallop = gallop,
		swinging = false,
	}
end

type Rig = {
	model: Model,
	root: BasePart,
	head: BasePart?,
	joints: { [string]: Motor6D },
	limbs: { Limb },
	ember: BasePart?,
	emberLight: PointLight?,
	phase: number,
	flip: number,
	perch: number,
	idlePerch: number,
	nextIdleRay: number,
	acc: number,
	yaw: number,
	pitch: number,
	jaw: number,
	twitchUntil: number,
	twitchYaw: number,
	nextTwitch: number,
	nextChitter: number,
	lastClick: number,
	fedAt: number,
	burnedAt: number,
	state: string,
	breath: Sound?,
	conns: { RBXScriptConnection },
}

local rig: Rig? = nil

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.IgnoreWater = true

local function smoothstep(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function approach(cur: number, goal: number, rate: number, dt: number): number
	return cur + (goal - cur) * (1 - math.exp(-rate * dt))
end

local function about(pivot: Vector3, t: CFrame): CFrame
	return CFrame.new(pivot) * t * CFrame.new(-pivot)
end

-- Two-bone IK in the chain parent's rest space. Returns the root joint's and the mid joint's
-- Transforms (the rig's joint frames are model-axis aligned at rest).
local function ik(a: Vector3, b: Vector3, c: Vector3, target: Vector3): (CFrame, CFrame)
	local l1 = (b - a).Magnitude
	local l2 = (c - b).Magnitude
	local to = target - a
	local d = math.clamp(to.Magnitude, math.abs(l1 - l2) + 0.05, l1 + l2 - 0.05)
	local dir = if to.Magnitude > 1e-4 then to.Unit else (c - a).Unit
	local cosA = math.clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
	local ang = math.acos(cosA)
	local pole = b - a
	local p = pole - dir * pole:Dot(dir)
	if p.Magnitude < 1e-4 then
		p = V3(0, 1, 0) - dir * dir.Y
	end
	p = p.Unit
	local e = a + (dir * math.cos(ang) + p * math.sin(ang)) * l1
	local w = a + dir * d
	local u0, u1 = (b - a).Unit, (e - a).Unit
	local n0 = u0:Cross(c - b)
	local n1 = u1:Cross(w - e)
	if n0.Magnitude < 1e-4 or n1.Magnitude < 1e-4 then
		return CFrame.identity, CFrame.identity
	end
	n0, n1 = n0.Unit, n1.Unit
	local b0 = CFrame.fromMatrix(Vector3.zero, u0, n0, u0:Cross(n0))
	local b1 = CFrame.fromMatrix(Vector3.zero, u1, n1, u1:Cross(n1))
	local rs = b1 * b0:Inverse()
	local f0 = rs:VectorToWorldSpace((c - b).Unit)
	local f1 = (w - e).Unit
	local bend = math.atan2(f0:Cross(f1):Dot(n1), f0:Dot(f1))
	return rs, CFrame.fromAxisAngle(n0, bend)
end

-- Gaits ------------------------------------------------------------------------------------------

type Gait = {
	freq: number,
	stance: number,
	lift: number,
	bob: number,
	roll: number,
	flex: number,
	height: number,
	gallop: boolean,
}

local function gaitFor(speed: number): Gait
	if speed > 12 then
		return {
			freq = 0.9 + speed * 0.075,
			stance = 0.42,
			lift = 1.5,
			bob = 0.28,
			roll = 0.03,
			flex = 0.22,
			height = -0.35,
			gallop = true,
		}
	end
	return {
		freq = 0.45 + speed * 0.1,
		stance = 0.62,
		lift = 0.9,
		bob = 0.1,
		roll = 0.06,
		flex = 0.05,
		height = 0,
		gallop = false,
	}
end

local function playAt(name: string, at: Vector3 | BasePart, props: { [string]: any })
	if Audio then
		Audio.playAt(name, at, props)
	end
end

-- Binding -----------------------------------------------------------------------------------------

local function unbind()
	local r = rig
	if not r then
		return
	end
	for _, c in r.conns do
		c:Disconnect()
	end
	if r.breath then
		r.breath:Destroy()
	end
	rig = nil
end

local function bind(m: Model)
	unbind()
	local hrp = m:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not hrp or not m.Parent then
		return
	end
	local joints = {}
	for _, d in m:GetDescendants() do
		if d:IsA("Motor6D") then
			joints[d.Name] = d
		end
	end
	local ember = m:FindFirstChild("Ember", true)
	local r: Rig = {
		model = m,
		root = hrp,
		head = m:FindFirstChild("Head") :: BasePart?,
		joints = joints,
		limbs = {
			limb(-1, true, 0, 0),
			limb(1, true, 0.5, 0.12),
			limb(-1, false, 0.5, 0.55),
			limb(1, false, 0, 0.65),
		},
		ember = if ember and ember:IsA("BasePart") then ember else nil,
		emberLight = if ember then ember:FindFirstChildOfClass("PointLight") else nil,
		phase = 0,
		flip = 0,
		perch = 0,
		idlePerch = 0,
		nextIdleRay = 0,
		acc = 0,
		yaw = 0,
		pitch = 0,
		jaw = 0,
		twitchUntil = 0,
		twitchYaw = 0,
		nextTwitch = os.clock() + 3,
		nextChitter = os.clock() + 6,
		lastClick = 0,
		fedAt = -100,
		burnedAt = -100,
		state = m:GetAttribute("State") or "Inactive",
		breath = nil,
		conns = {},
	}
	rig = r
	if r.head and Audio then
		r.breath = Audio.loopAt(
			"N2Breath",
			r.head,
			{ Volume = 0, PlaybackSpeed = 0.42, RollOffMaxDistance = 38, RollOffMinDistance = 3 }
		)
	end
	table.insert(
		r.conns,
		m:GetAttributeChangedSignal("Fed"):Connect(function()
			r.fedAt = os.clock()
		end)
	)
	table.insert(
		r.conns,
		m:GetAttributeChangedSignal("Burned"):Connect(function()
			r.burnedAt = os.clock()
			if r.head then
				playAt(
					"N2Shriek",
					r.head,
					{ Volume = 2, PlaybackSpeed = 0.85 + math.random() * 0.2, RollOffMaxDistance = 170 }
				)
			end
		end)
	)
	table.insert(
		r.conns,
		m:GetAttributeChangedSignal("Fled"):Connect(function()
			if r.head then
				playAt("N2Chitter", r.head, { Volume = 1.4, PlaybackSpeed = 1.05, RollOffMaxDistance = 120 })
			end
		end)
	)
	table.insert(
		r.conns,
		m:GetAttributeChangedSignal("State"):Connect(function()
			local s = m:GetAttribute("State")
			if not r.head then
				return
			end
			if s == "Chase" and r.state ~= "Chase" then
				playAt("N2Hiss", r.head, { Volume = 1.7, PlaybackSpeed = 0.72, RollOffMaxDistance = 140 })
			elseif s == "Kill" then
				playAt("N2Shriek", r.head, { Volume = 2.6, PlaybackSpeed = 0.62, RollOffMaxDistance = 200 })
			end
			r.state = s
		end)
	)
	table.insert(
		r.conns,
		m.AncestryChanged:Connect(function()
			if not m.Parent and rig == r then
				unbind()
			end
		end)
	)
end

-- Per-frame --------------------------------------------------------------------------------------

local function watcherHead(r: Rig): Vector3?
	local id = r.model:GetAttribute("WatchedBy")
	if typeof(id) ~= "number" or id == 0 then
		return nil
	end
	local p = Players:GetPlayerByUserId(id)
	if p == player then
		return workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position
	end
	local c = p and p.Character
	local h = c and c:FindFirstChild("Head") :: BasePart?
	return h and h.Position
end

local function nearestPlayerHead(from: Vector3, range: number): Vector3?
	local best, bestD = nil, range
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Status") == "Alive" and not p:GetAttribute("Hidden") then
			local c = p.Character
			local h = c and c:FindFirstChild("Head") :: BasePart?
			if h then
				local d = (h.Position - from).Magnitude
				if d < bestD then
					best, bestD = h.Position, d
				end
			end
		end
	end
	return best
end

local function step(dt: number)
	local r = rig
	if not r then
		return
	end
	local m, hrp = r.model, r.root
	local cam = workspace.CurrentCamera
	if not m.Parent or not cam then
		return
	end
	local t = os.clock()
	local dist = (hrp.Position - cam.CFrame.Position).Magnitude
	if dist > 240 then
		if r.breath then
			r.breath.Volume = 0
		end
		return
	end
	local st = m:GetAttribute("State") or "Inactive"
	local v = hrp.AssemblyLinearVelocity
	local speed = V3(v.X, 0, v.Z).Magnitude
	local lurking = st == "Patrol" or st == "Investigate" or st == "Search" or st == "Inactive"

	-- Stop-motion while it lurks near you: hold each pose, then snap to the next.
	if lurking and dist < 80 then
		r.acc += dt
		if r.acc < 1 / 9 then
			return
		end
		dt = r.acc
		r.acc = 0
	else
		r.acc = 0
	end
	dt = math.min(dt, 0.25)

	-- Where it hangs.
	local want = m:GetAttribute("Perch") or 0
	if st == "Inactive" then
		if t > r.nextIdleRay then
			r.nextIdleRay = t + 1
			terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
			local hit = workspace:Raycast(hrp.Position, V3(0, 50, 0), terrainOnly)
			local gap = if hit then hit.Position.Y - (hrp.Position.Y - 3) else 0
			r.idlePerch = if gap >= 9 and gap <= 48 then gap else 0
		end
		want = r.idlePerch
	elseif st == "Chase" or st == "Hunt" or st == "Kill" then
		want = 0
	end
	local wasUp = r.flip
	if want > 0 then
		r.perch = approach(r.perch, want, 3, dt)
		r.flip = math.min(1, r.flip + dt * 1.5)
	else
		r.flip = math.max(0, r.flip - dt * (if st == "Kill" or st == "Chase" then 4.5 else 2))
	end
	if wasUp > 0.55 and r.flip <= 0.55 and want == 0 then
		playAt("N2Thud", hrp.Position - V3(0, 2.5, 0), { Volume = 1.6, PlaybackSpeed = 0.8, RollOffMaxDistance = 90 })
	end
	local f = smoothstep(r.flip)
	local flipCF = CFrame.new(0, (r.perch - 6) * f, 0) * CFrame.Angles(0, 0, math.pi * f)

	-- Gait and body.
	local frozen = st == "Frozen"
	local killing = st == "Kill"
	local gait = gaitFor(speed)
	if speed > 0.5 and not frozen then
		r.phase = (r.phase + gait.freq * dt) % 1
	end
	local ph = r.phase * TAU
	local moving = speed > 0.5 and not frozen and not killing
	local stride = if moving then math.clamp(speed * gait.stance / gait.freq, 0.5, 5.5) else 0
	local bodyCF: CFrame
	if killing then
		bodyCF = CFrame.new(0, 1.0, 0.4) * CFrame.Angles(0.5, 0, 0)
	elseif frozen then
		local shake = math.noise(t * 22, 1) * 0.05
		bodyCF = CFrame.new(0, 0.5, 0.9) * CFrame.Angles(0.42 + shake, math.noise(t * 20, 2) * 0.06, shake)
	else
		local breathe = math.sin(t * 2.4) * 0.03
		local bob = if moving then math.sin(ph * 2) * gait.bob else breathe
		local roll = if moving then math.sin(ph) * gait.roll else 0
		local pitch = if moving and gait.gallop then math.sin(ph) * 0.07 - 0.05 else 0
		bodyCF = CFrame.new(0, gait.height * (if moving then 1 else 0) + bob, 0) * CFrame.Angles(pitch, 0, roll)
	end
	local j = r.joints
	if j.Root then
		j.Root.Transform = flipCF * bodyCF
	end
	local flex = if moving then math.sin(ph * 2 + 1) * gait.flex else 0
	local spineT = CFrame.Angles(flex, if moving then math.sin(ph) * 0.06 else 0, 0)
	local chestT = CFrame.Angles(-flex * 0.6 + (if moving then 0 else math.sin(t * 2.4) * 0.025), 0, 0)
	if j.Spine then
		j.Spine.Transform = spineT
	end
	if j.Chest then
		j.Chest.Transform = chestT
	end
	local cp = about(PIV.Root, bodyCF)
	local cc = cp * about(PIV.Spine, spineT) * about(PIV.Chest, chestT)

	-- Limbs.
	for _, L in r.limbs do
		local target: Vector3
		if killing and L.arm then
			target = V3(L.side * 3.4, 6.4, -2.6)
		elseif frozen and L.arm then
			-- Shielding its face from the light, trembling.
			target = V3(L.side * 1.1 + math.noise(t * 25, L.side) * 0.25, 5.2, -3.6)
		else
			local home = L.c
			local off = if gait.gallop then L.gallop else L.walk
			local lp = (r.phase + off) % 1
			local z, y = 0, 0
			if stride > 0 then
				if lp < gait.stance then
					z = -stride / 2 + stride * (lp / gait.stance)
					if L.swinging then
						L.swinging = false
						if L.arm and dist < 45 and t - r.lastClick > 0.14 then
							r.lastClick = t
							local hand = (hrp.CFrame * CFrame.new(0, -3, 0) * about(PIV.Root, flipCF)):PointToWorldSpace(
								home
							)
							playAt(if math.random() < 0.5 then "N2Click" else "N2Click2", hand, {
								Volume = 0.3 + math.random() * 0.35,
								PlaybackSpeed = 0.75 + math.random() * 0.5,
								RollOffMaxDistance = 45,
							})
						end
					end
				else
					local s = (lp - gait.stance) / (1 - gait.stance)
					z = stride / 2 - stride * s
					y = math.sin(math.pi * s) * gait.lift
					L.swinging = true
				end
			elseif not L.arm and frozen then
				z = 0.6
			end
			target = home + V3(0, y, z)
		end
		local space = if L.arm then cc else cp
		local local_ = space:PointToObjectSpace(target)
		local rs, re = ik(L.a, L.b, L.c, local_)
		local j1, j2, j3 = j[L.joints[1]], j[L.joints[2]], j[L.joints[3]]
		if j1 and j2 and j3 then
			j1.Transform = rs
			j2.Transform = re
			-- Keep hands and feet flat to the surface.
			j3.Transform = (space.Rotation * rs * re):Inverse()
		end
	end

	-- Head: watches, sweeps, twitches.
	local modelCF = hrp.CFrame * CFrame.new(0, -3, 0) * about(PIV.Root, flipCF)
	local chestWorld = modelCF * cc
	local lookAt: Vector3? = nil
	local maxYaw = 1.1
	local watcher = watcherHead(r)
	-- (Killing: the kill camera hangs off its head, so the head holds still. Chasing: head down.)
	local hunting = killing or st == "Chase" or st == "Hunt"
	if watcher and not killing then
		lookAt = watcher
		maxYaw = 2.7 -- far, far too far
	elseif not hunting and not frozen then
		lookAt = nearestPlayerHead(hrp.Position, 26)
	end
	local yawGoal, pitchGoal = 0, 0
	if killing then
		yawGoal, pitchGoal = 0, -0.4
	elseif frozen then
		yawGoal, pitchGoal = (if math.noise(t * 0.7, 9) > 0 then 1 else -1) * 1.0, -0.45
	elseif lookAt then
		local lp = chestWorld:PointToObjectSpace(lookAt) - PIV.Neck
		yawGoal = math.clamp(math.atan2(-lp.X, -lp.Z), -maxYaw, maxYaw)
		pitchGoal = math.clamp(math.atan2(lp.Y, V3(lp.X, 0, lp.Z).Magnitude), -0.8, 0.9)
	elseif st == "Chase" or st == "Hunt" then
		pitchGoal = -0.15
	else
		yawGoal = math.noise(t * 0.35, 3) * 1.4
		pitchGoal = math.noise(t * 0.3, 4) * 0.4
	end
	if t > r.nextTwitch then
		r.nextTwitch = t + 2.5 + math.random() * 5
		r.twitchUntil = t + 0.16
		r.twitchYaw = (math.random() - 0.5) * 1.6
	end
	local rate = if watcher then 1.1 elseif frozen then 9 else 4
	r.yaw = approach(r.yaw, yawGoal, rate, dt)
	r.pitch = approach(r.pitch, pitchGoal, rate, dt)
	local twitch = if t < r.twitchUntil and not killing then r.twitchYaw else 0
	if j.Neck then
		-- A slow, curious tilt while it lurks; a hard one while it watches you.
		local tilt = if hunting or frozen then 0 elseif watcher then 0.55 else math.noise(t * 0.25, 8) * 0.45
		j.Neck.Transform = CFrame.Angles(0, r.yaw + twitch, 0) * CFrame.Angles(r.pitch, 0, tilt + twitch * 0.4)
	end
	local jawGoal = if killing
		then 0.95
		elseif frozen then 0.75 + math.noise(t * 30, 5) * 0.15
		elseif st == "Chase" or st == "Hunt" then 0.35 + math.max(0, math.noise(t * 6, 6)) * 0.4
		else 0.08 + math.max(0, math.noise(t * 0.5, 7)) * 0.15
	r.jaw = approach(r.jaw, jawGoal, 10, dt)
	if j.Jaw then
		j.Jaw.Transform = CFrame.Angles(-r.jaw, 0, 0)
	end

	-- Its ember flares after it feeds, and while it burns in your beam.
	local fed = math.clamp(1 - (t - r.fedAt) / 9, 0, 1)
	if r.emberLight then
		r.emberLight.Brightness = 0.25 + fed * 2.4 + (if frozen then 0.6 else 0)
		r.emberLight.Range = 6 + fed * 7
	end
	if r.ember then
		r.ember.Color = Color3.fromRGB(255, 118, 40):Lerp(Color3.fromRGB(255, 210, 150), fed)
	end

	-- Breath and chitter.
	if r.breath then
		local vol = if frozen then 0 elseif st == "Chase" or st == "Hunt" then 1.1 elseif watcher then 0.8 else 0.5
		r.breath.Volume = approach(r.breath.Volume, vol, 3, dt)
		r.breath.PlaybackSpeed = if st == "Chase" then 0.6 else 0.42
	end
	if lurking and dist < 40 and t > r.nextChitter and r.head then
		r.nextChitter = t + 7 + math.random() * 10
		playAt(
			"N2Chitter",
			r.head,
			{ Volume = 0.55, PlaybackSpeed = 0.5 + math.random() * 0.2, RollOffMaxDistance = 45 }
		)
	end
end

function Creature.init(audio: any, monsterName: string)
	Audio = audio
	local function consider(c: Instance)
		if c:IsA("Model") and c:GetAttribute("IsMonster") and c.Name == "TallowMan" then
			task.spawn(bind, c)
		elseif c:IsA("Model") and c.Name == "TallowMan" then
			-- Attributes may land a moment after the model.
			task.delay(0.2, function()
				if c.Parent and c:GetAttribute("MonsterName") == monsterName then
					bind(c)
				end
			end)
		end
	end
	for _, c in workspace:GetChildren() do
		consider(c)
	end
	workspace.ChildAdded:Connect(consider)
	local lastWarn = 0
	RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok and os.clock() - lastWarn > 5 then
			lastWarn = os.clock()
			warn("[Night2] creature:", err)
		end
	end)
end

-- The visible head (the client's own pose), for candle guttering and dread checks.
function Creature.headPosition(): Vector3?
	local r = rig
	if r and r.head and r.model.Parent then
		return r.head.Position
	end
	return nil
end

function Creature.state(): string?
	local r = rig
	return r and r.model:GetAttribute("State")
end

return Creature
