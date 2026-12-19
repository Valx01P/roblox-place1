-- ModuleScript → Server.Nights.Career.Jetpacks
-- The lockdown's jetpack officers, for Career/Lockdown (its helper: not one of Career/init's
-- parts). 2026-12-18, the owner: "maybe there's even some like jetpack cops with the level 5
-- gear, so not only do they have those strong weapons, but they can attack you from the sky
-- rapidly and follow and do air tactics, like maybe 2 or 3 of them, not a whole fleet".
--
-- Who     a tier 5 officer (Career/Prism's row through Career/CopTiers: its plate, its field
--         that stops half of what hits him, its dress) with the plasma caster in his hands and
--         a jetpack on his back: Career/PackLooks' own (two rockets, the tank between them, its
--         pipes and harness, a flame under each nozzle), in the police's dark plate and blue.
-- Flies   a body the server moves: the root pulled to a point by an AlignPosition and turned by
--         an AlignOrientation, the server its owner, so every client sees one smooth flight (as
--         the police helicopter's body is flown). Its pilot flames burn the whole time and the
--         rockets light for a dive.
--           Round   he circles whoever he is after, N.RING studs out and N.HIGH up, one way and
--                   then the other, each on a ring and at a height of his own.
--           Dive    every N.DIVE_GAP seconds he comes in at them to N.DIVE_NEAR studs and
--                   N.DIVE_HIGH up, fires on the way, and pulls up and away over them to the far
--                   side of his ring.
--           With nobody wanted he holds his ring over where he last had someone.
--         He never goes through a building: the way to where he is headed is looked along
--         (a ball his own size) and he rises over what is in it, and he keeps N.OVER studs over
--         whatever is under him, a roof as well as the ground. His body is solid besides.
-- Fires   the plasma caster's volley, as a Prism officer on the ground fires it (Career/Prism's
--         launch and splash): its chamber flares N.TELL seconds, then N.BOLTS green bolts fanned
--         N.FAN degrees apart at N.BOLT_SPEED, each a thing in the air to step out of, bursting
--         on what it meets for N.SHARE of a player's max health at its middle. Only with his own
--         line on them, from N.FIRE_RANGE studs or nearer, N.GAP seconds apart; never at someone
--         who is down or hidden. Nothing of it reaches an officer or a police car.
-- Shot    a round takes its gun's damage off his plate (CopTiers.armor: the field first), a blast
--         that kills anyone kills him; with his plate gone his rockets die and he falls where he
--         is, limp (Bystanders.kill). Whoever shoots at one is wanted, as for any officer.
-- Its sound is the players' jetpack's loop, kept low (N.LOUD).
--
--   Jetpacks.N                         the numbers
--   Jetpacks.bind(kit)                 Career/Lockdown's kit (K: Cops' kit; armor, launch, splash, ...)
--   Jetpacks.send(n, over) -> number   n more into the air, on their way in to `over`
--   Jetpacks.alive() -> number · Jetpacks.list() -> { jet }
--   Jetpacks.clear()                   a heist's start / end
--   Jetpacks.text() -> string          each one's state, for `night career lockdown`
--   Jetpacks.hurt(model, ...) -> boolean   a blow that isn't a round (Cops.hurt), through his plate
--   Jetpacks.hit(i, n)                 n off the i-th one's plate, as a round of yours (debug)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)

local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)
local Police = require(script.Parent.Police)
local Armed = require(script.Parent.Armed)
local PackLooks = require(script.Parent.PackLooks)

local Jetpacks = {}

local N = {
	FROM = 240, -- studs off they start from, coming in
	FROM_HIGH = 70, -- ...and this far up
	RING = { 30, 44 }, -- studs out from the one he's after: each his own, between these
	HIGH = { 20, 35 }, -- studs over them: each his own
	OVER = 9, -- studs he keeps over whatever is under him
	SPEED = 30, -- studs/s round his ring
	IN_SPEED = 52, -- ...coming in from far off, and after someone who has got away from him
	DIVE_SPEED = 46, -- ...in a dive, and pulling out of it
	DIVE_GAP = { 5, 9 }, -- seconds on his ring between dives
	DIVE_NEAR = 16, -- studs from them a dive ends
	DIVE_HIGH = 11, -- ...and this far over them
	TURN = { 6, 11 }, -- seconds one way round before he goes the other
	FIRE_RANGE = 48, -- studs from them he fires from
	GAP = 3, -- seconds between his volleys
	TELL = 0.35, -- seconds the caster's chamber flares first
	BOLTS = 3,
	FAN = 9, -- degrees between one bolt and the next
	BOLT_SPEED = 55, -- studs/s (Career/Prism's plasma caster: 55)
	BOLT_LIFE = 1.6,
	BOLT_TOUCH = 2.5,
	SPLASH = 6, -- studs a bolt's burst reaches
	SHARE = 0.05, -- of a player's max health at a burst's middle (the caster's on the ground: 0.07)
	KNOW = 1, -- seconds between his words to the ground while he has a line on them
	LOUD = 0.16, -- his rockets' loop (the players' own is 0.12 to 0.62)
	HEAR = 150, -- studs it carries
	BODY = 3.2, -- studs: the ball pushed along his way
}
Jetpacks.N = N

-- The pack on a police back: dark plate for the rockets' red, steel for the cream, the lamp blue.
local PAINT: { [string]: Color3 } = {
	Rocket = Color3.fromRGB(38, 42, 52),
	Dome = Color3.fromRGB(38, 42, 52),
	BandLow = Color3.fromRGB(22, 24, 30),
	Band = Color3.fromRGB(70, 130, 255),
	NoseBase = Color3.fromRGB(176, 180, 186),
	NoseMid = Color3.fromRGB(176, 180, 186),
	NoseTip = Color3.fromRGB(70, 130, 255),
	Fin = Color3.fromRGB(176, 180, 186),
	Stencil = Color3.fromRGB(226, 230, 236),
	ValveWheel = Color3.fromRGB(70, 130, 255),
}

type Jet = {
	model: Model,
	root: BasePart,
	move: AlignPosition,
	turn: AlignOrientation,
	pack: Model?,
	hp: number,
	max: number,
	tac: any, -- (what CopTiers.armor reads of an officer)
	spec: any,
	state: string, -- "In" | "Round" | "Dive" | "Pull" | "Dead"
	target: Player?,
	centre: Vector3, -- where his ring is
	angle: number,
	way: number, -- 1 | -1 round it
	ring: number,
	high: number,
	nextDive: number,
	nextTurn: number,
	nextShot: number,
	nextKnow: number,
	nextLoop: number,
	lit: boolean,
	fired: number, -- (volleys, for the debug word)
	by: Player?,
}

local T: any = nil -- Career/Lockdown's kit
local jets: { Jet } = {}
local folder: Folder? = nil
local conn: RBXScriptConnection? = nil
local rng = Random.new()
local serial = 0

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function home(): Folder
	local f = folder
	if not f or not f.Parent then
		f = Instance.new("Folder")
		f.Name = "CareerLockdownAir"
		f.Parent = workspace
		folder = f
	end
	return f :: Folder
end

local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
castParams.IgnoreWater = true
castParams.RespectCanCollide = true

local function passing()
	local list = table.clone(T.K.bodies())
	table.insert(list, home())
	castParams.FilterDescendantsInstances = list
end

-- The top of whatever is under `at` (a roof, the ground), from well over it.
local function floorAt(at: Vector3): number
	local hit = workspace:Raycast(Vector3.new(at.X, at.Y + 80, at.Z), Vector3.new(0, -400, 0), castParams)
	return if hit then hit.Position.Y else at.Y - 30
end

-- Where he may head for `want` from `from`: never under N.OVER of what's beneath it, and up over
-- anything in the way (a ball his size along the line; three tries, each higher).
local function clearTo(from: Vector3, want: Vector3): Vector3
	local to = Vector3.new(want.X, math.max(want.Y, floorAt(want) + N.OVER), want.Z)
	for _ = 1, 3 do
		local off = to - from
		if off.Magnitude < 1 then
			break
		end
		local hit = workspace:Spherecast(from, N.BODY, off.Unit * math.min(off.Magnitude, 40), castParams)
		if not hit then
			break
		end
		to += Vector3.new(0, 12, 0)
	end
	return to
end

-- The rockets: the pilot flames (on from the first), and lit for a dive.
local function burners(j: Jet, lit: boolean)
	local pack = j.pack
	if not pack or j.lit == lit then
		return
	end
	j.lit = lit
	local names = PackLooks.NAMES
	for _, d in pack:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			if d.Name == names.Pilot then
				d.Enabled = not lit
			elseif d.Name == names.Burn or d.Name == names.Smoke then
				d.Enabled = lit
			end
		elseif d:IsA("PointLight") and d.Name == names.Glow then
			d.Enabled = true
			d.Brightness = if lit then 2.4 else 1
		elseif d:IsA("BasePart") and d.Name == names.Throat then
			d.Material = Enum.Material.Neon
			d.Color = if lit then Color3.fromRGB(255, 190, 110) else Color3.fromRGB(255, 120, 50)
		end
	end
end

local function dark(j: Jet)
	local pack = j.pack
	if not pack then
		return
	end
	for _, d in pack:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			d.Enabled = d.Name == PackLooks.NAMES.Smoke -- (a last cough of smoke as he falls)
		elseif d:IsA("PointLight") then
			d.Enabled = false
		elseif d:IsA("BasePart") and d.Name == PackLooks.NAMES.Throat then
			d.Material = Enum.Material.SmoothPlastic
			d.Color = Color3.fromRGB(30, 28, 26)
		end
	end
	task.delay(1.5, function()
		for _, d in pack:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				d.Enabled = false
			end
		end
	end)
end

local function wear(model: Model): Model?
	local fit, torso = PackLooks.fitOf(model)
	if not fit or not torso then
		return nil
	end
	local ok, pack, mount = pcall(PackLooks.build, "Jetpack", fit)
	if not ok or not pack or not mount then
		warn("[Jetpacks] the pack wasn't built:", pack)
		return nil
	end
	for _, d in pack:GetDescendants() do
		if d:IsA("BasePart") then
			local c = PAINT[d.Name]
			if c then
				d.Color = c
			end
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
		end
	end
	-- (Out past the plate on a Prism officer's back: his own power pack is under it.)
	local seat = PackLooks.seat(torso) * CFrame.new(0, 0, 0.42 * model:GetScale())
	pack.Name = "PoliceJetpack"
	pack:PivotTo(torso.CFrame * seat)
	local weld = Instance.new("Weld")
	weld.Name = "AccessoryWeld"
	weld.Part0 = torso
	weld.Part1 = mount
	weld.C0 = seat
	weld.Parent = mount
	pack.Parent = model
	return pack
end

local function died(j: Jet, by: Player?, from: Vector3?)
	if j.state == "Dead" then
		return
	end
	j.state = "Dead"
	j.hp = 0
	j.move:Destroy()
	j.turn:Destroy()
	dark(j)
	Net.Event:FireAllClients("SfxStop", "jet" .. tostring(j.model:GetAttribute("Jet")))
	local h = j.model:FindFirstChildOfClass("Humanoid")
	if h then
		h.PlatformStand = false
	end
	if j.model.Parent and not Bystanders.isDead(j.model) then
		pcall(Bystanders.kill, j.model, from or j.root.Position, by, Vector3.new(0, -8, 0))
	end
	if T.jetFallen then
		T.jetFallen(j, by)
	end
end

-- A round on him (Bystanders' onShot, through server/Gun): its gun's damage off his plate.
local function shot(j: Jet, by: Player?, from: Vector3, head: boolean?, amount: number?)
	if j.state == "Dead" or not j.model.Parent then
		return
	end
	local K = T.K
	if by then
		local r = K.rootOf(by)
		K.want(by, if r then r.Position else from) -- (shooting at the police is shooting at the police)
	end
	j.tac.head = head == true
	local dmg = amount or T.armor(j, math.max(j.hp, 1), by, "Gun")
	j.hp = math.max(0, j.hp - dmg)
	j.model:SetAttribute("Hp", j.hp)
	if j.hp <= 0 then
		died(j, by, from)
	end
end

local function spawn(over: Vector3, i: number): Jet?
	local K = T.K
	local row = T.tiers[5] or T.tiers[#T.tiers]
	local spec = T.spec({ tier = 5, gun = "Caster", kind = row.kind }, row.kind)
	local a = rng:NextNumber(0, math.pi * 2)
	local at = over + Vector3.new(math.cos(a), 0, math.sin(a)) * N.FROM
	at = Vector3.new(at.X, math.max(over.Y + N.FROM_HIGH, floorAt(at) + N.OVER + 20), at.Z)
	local looks = Police.looks(row.kind)
	local me: Jet? = nil
	local model = Bystanders.spawn(CFrame.lookAt(at, Vector3.new(over.X, at.Y, over.Z)), {
		group = "CareerLockdown",
		name = "a jetpack officer",
		parent = home(),
		look = looks[rng:NextInteger(1, #looks)],
		pose = "stand",
		scripted = true,
		speed = 0,
		dress = (T.dress and T.dress(row.kind, spec)) or Police.dress(row.kind, spec.scale),
		lines = {},
		downTime = 1,
		onShot = function(by: Player?, from: Vector3, _impulse: Vector3?, head: boolean?): boolean
			if me then
				shot(me, by, from, head)
			end
			return true
		end,
		onBonk = function(by: Player?)
			if me then
				shot(me, by, me.root.Position, false, 1)
			end
		end,
	})
	if not model then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local h = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	serial += 1
	model:SetAttribute("Jet", serial)
	model:SetAttribute("Officer", true)
	model:SetAttribute("OfficerKind", row.kind)
	h.PlatformStand = true
	h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	model:PivotTo(CFrame.lookAt(at, Vector3.new(over.X, at.Y, over.Z)))
	local hold = Instance.new("Attachment")
	hold.Name = "Flight"
	hold.Parent = root
	local move = Instance.new("AlignPosition")
	move.Mode = Enum.PositionAlignmentMode.OneAttachment
	move.Attachment0 = hold
	move.MaxForce = 1e7
	move.MaxVelocity = N.IN_SPEED
	move.Responsiveness = 14
	move.Position = at
	move.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = hold
	turn.MaxTorque = 1e7
	turn.Responsiveness = 18
	turn.CFrame = root.CFrame.Rotation
	turn.Parent = root
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	Armed.equip(model, "Caster", { part = "UpperTorso", at = T.sling })
	local t = K.now()
	local jet: Jet = {
		model = model,
		root = root,
		move = move,
		turn = turn,
		pack = wear(model),
		hp = row.hp,
		max = row.hp,
		tac = { tier = 5, armor = true, prism = row.prism == true, elite = false },
		spec = spec,
		state = "In",
		target = nil,
		centre = over,
		angle = a,
		way = if i % 2 == 0 then 1 else -1,
		ring = N.RING[1] + (N.RING[2] - N.RING[1]) * ((i - 1) % 3) / 2,
		high = N.HIGH[1] + (N.HIGH[2] - N.HIGH[1]) * ((i + 1) % 3) / 2,
		nextDive = t + rng:NextNumber(N.DIVE_GAP[1], N.DIVE_GAP[2]) + i,
		nextTurn = t + rng:NextNumber(N.TURN[1], N.TURN[2]),
		nextShot = 0,
		nextKnow = 0,
		nextLoop = 0,
		lit = true, -- (so the first `burners` sets the pilot flames)
		fired = 0,
		by = nil,
	}
	me = jet
	burners(jet, false)
	model:SetAttribute("Hp", jet.hp)
	return jet
end

-- Whoever he's after: the nearest player on their feet or in a seat, not down, not hidden. The
-- town's on lockdown: whoever he gets a line on is wanted from then (not someone only just back
-- on their feet, Cops' grace), and he fires at nobody who isn't.
local function pick(j: Jet): (Player?, BasePart?)
	local K = T.K
	local best, bestR, bestD = nil, nil, math.huge
	for _, p in K.survivors() do
		local r = K.rootOf(p)
		if
			r
			and K.isAlive(p)
			and p:GetAttribute("Status") == "Alive"
			and not p:GetAttribute("CareerDowned")
			and not p:GetAttribute("Hidden")
			and not p:GetAttribute("InCutscene")
		then
			-- (Someone wanted before someone who isn't, and whoever he's on before another.)
			local d = flat(r.Position - j.root.Position).Magnitude
				* (if p == j.target then 0.7 else 1)
				* (if K.wanted[p] then 1 else 3)
			if d < bestD then
				best, bestR, bestD = p, r, d
			end
		end
	end
	return best, bestR
end

local function swung(dir: Vector3, yaw: number): Vector3
	return (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, math.rad(yaw), 0)).LookVector
end

-- A volley at `p` (the header's Fires).
local function fire(j: Jet, p: Player, t: number)
	local K = T.K
	j.nextShot = t + N.GAP + rng:NextNumber(0, 0.8)
	j.fired += 1
	Net.Event:FireAllClients("CareerEnergy", "flare", j.model, N.TELL, "plasma")
	task.delay(N.TELL, function()
		local r = K.rootOf(p)
		if j.state == "Dead" or not j.model.Parent or not r or p:GetAttribute("CareerDowned") then
			return
		end
		local aim = r.Position
		Armed.aim(j.model, true, aim)
		local from = Armed.muzzle(j.model) or (j.root.Position + j.root.CFrame.LookVector * 1.5)
		local off = aim - from
		local dir = if off.Magnitude > 0.5 then off.Unit else j.root.CFrame.LookVector
		for i = 1, N.BOLTS do
			local yaw = (i - (N.BOLTS + 1) / 2) * N.FAN + rng:NextNumber(-2, 2)
			T.launch(from, swung(dir, yaw) * N.BOLT_SPEED, {
				life = N.BOLT_LIFE,
				touch = N.BOLT_TOUCH,
				look = "plasma",
				onEnd = function(pos: Vector3)
					T.splash(pos, N.SPLASH, N.SHARE, "plasma")
				end,
			})
		end
		if T.K.game() and T.K.game().Noise then
			T.K.game().Noise.emit(from, 160, "Gunshot", nil)
		end
	end)
end

local function step(j: Jet, t: number, dt: number)
	local K = T.K
	if j.state == "Dead" then
		return
	end
	if not j.model.Parent or Bystanders.isDead(j.model) then
		died(j, nil, nil) -- (a blast's kill, or the heist's end)
		return
	end
	local me = j.root.Position
	local p, r = pick(j)
	j.target = p
	if r then
		j.centre = j.centre:Lerp(r.Position, math.min(1, dt * 3))
	end
	local centre = j.centre
	-- (His rockets' loop: a keyed sound the clients hold thirty seconds at the most.)
	if t >= j.nextLoop then
		j.nextLoop = t + 28
		Net.Event:FireAllClients("SfxStart", "jet" .. tostring(j.model:GetAttribute("Jet")), "CareerPackJet", j.root, {
			Volume = N.LOUD,
			PlaybackSpeed = 0.9,
			Looped = true,
			MaxTime = 30,
			RollOffMinDistance = 12,
			RollOffMaxDistance = N.HEAR,
		})
	end
	local sees = false
	if p and r then
		local head = p.Character and p.Character:FindFirstChild("Head")
		sees = K.lineClear(me, if head and head:IsA("BasePart") then head.Position else r.Position)
		if sees and t >= j.nextKnow and not K.grace(p) then
			j.nextKnow = t + N.KNOW
			K.want(p, r.Position)
		end
	end
	local far = flat(centre - me).Magnitude
	local want: Vector3
	local speed = N.SPEED
	if j.state == "In" then
		want = centre + Vector3.new(math.cos(j.angle), 0, math.sin(j.angle)) * j.ring + Vector3.new(0, j.high, 0)
		speed = N.IN_SPEED
		if far < j.ring + 25 then
			j.state = "Round"
		end
	elseif j.state == "Dive" and r then
		local out = flat(me - centre)
		local dir = if out.Magnitude > 1 then out.Unit else Vector3.new(math.cos(j.angle), 0, math.sin(j.angle))
		want = centre + dir * N.DIVE_NEAR + Vector3.new(0, N.DIVE_HIGH, 0)
		speed = N.DIVE_SPEED
		if (want - me).Magnitude < 7 or t >= j.nextDive then
			-- (Up and away over them, to the far side of his ring.)
			j.state = "Pull"
			j.angle = math.atan2(-dir.Z, -dir.X) + rng:NextNumber(-0.6, 0.6)
			j.nextDive = t + rng:NextNumber(N.DIVE_GAP[1], N.DIVE_GAP[2])
		end
	else
		if far > j.ring + 60 then
			speed = N.IN_SPEED -- (they've got away from him: after them)
		end
		if j.state == "Pull" then
			speed = N.DIVE_SPEED
			local to = centre + Vector3.new(math.cos(j.angle), 0, math.sin(j.angle)) * j.ring
			if flat(to - me).Magnitude < 12 then
				j.state = "Round"
			end
		else
			j.state = "Round"
			j.angle += j.way * (N.SPEED / j.ring) * dt
			if t >= j.nextTurn then
				j.nextTurn = t + rng:NextNumber(N.TURN[1], N.TURN[2])
				j.way = -j.way
			end
			if r and sees and t >= j.nextDive and far < j.ring + 20 then
				j.state = "Dive"
				j.nextDive = t + 4 -- (a dive is over by then, wherever it got to)
			end
		end
		want = centre + Vector3.new(math.cos(j.angle), 0, math.sin(j.angle)) * j.ring + Vector3.new(0, j.high, 0)
	end
	burners(j, j.state == "Dive" or j.state == "Pull" or speed > N.SPEED)
	j.move.MaxVelocity = speed
	j.move.Position = clearTo(me, want)
	-- (His eyes and his gun on them; into a dive he leans.)
	local face = if r then r.Position else centre
	local look = flat(face - me)
	if look.Magnitude > 0.5 then
		j.turn.CFrame = CFrame.lookAt(Vector3.zero, look.Unit)
			* CFrame.Angles(math.rad(if j.state == "Dive" then -24 else -8), 0, 0)
	end
	if p and r then
		Armed.aim(j.model, true, r.Position)
		if sees and K.wanted[p] and t >= j.nextShot and (r.Position - me).Magnitude <= N.FIRE_RANGE then
			fire(j, p, t)
		end
	end
end

local function tick(dt: number)
	if not T or #jets == 0 then
		return
	end
	passing()
	local t = T.K.now()
	for _, j in jets do
		local ok, err = pcall(step, j, t, dt)
		if not ok then
			warn("[Jetpacks] " .. tostring(err))
		end
	end
end

function Jetpacks.bind(kit: any)
	T = kit
end

function Jetpacks.send(n: number, over: Vector3): number
	if not T then
		return 0
	end
	passing()
	local made = 0
	for _ = 1, n do
		local ok, j = pcall(spawn, over, #jets + 1)
		if ok and j then
			table.insert(jets, j)
			made += 1
		elseif not ok then
			warn("[Jetpacks] one wasn't sent: " .. tostring(j))
		end
	end
	if made > 0 and not conn then
		local acc = 0
		conn = RunService.Heartbeat:Connect(function(dt: number)
			acc += dt
			if acc >= 0.066 then
				local stepped = acc
				acc = 0
				tick(stepped)
			end
		end)
	end
	return made
end

function Jetpacks.alive(): number
	local n = 0
	for _, j in jets do
		if j.state ~= "Dead" then
			n += 1
		end
	end
	return n
end

function Jetpacks.list(): { Jet }
	return jets
end

function Jetpacks.hit(i: number, n: number, by: Player?): string
	local j = jets[i]
	if not j then
		return "no such one"
	end
	shot(j, by, j.root.Position, false, n)
	return string.format("hp %g / %g%s", j.hp, j.max, if j.state == "Dead" then ": down" else "")
end

-- A blow that isn't a round (a blast, a fire: Cops.hurt's callers), through his plate as an
-- officer's on the ground is. False: `model` isn't one of them.
function Jetpacks.hurt(model: Model, damage: number, by: Player?, from: Vector3?, cause: string?): boolean
	for _, j in jets do
		if j.model == model then
			if j.state ~= "Dead" and T then
				shot(j, by, from or j.root.Position, false, T.armor(j, damage, by, cause or "Hit"))
			end
			return true
		end
	end
	return false
end

-- (Debug.) Rounds of `by`'s gun (`gun`: a Config.Guns row, else what's in their hands) into the
-- i-th one until he's down, as server/Gun's would land: how many it took, and how many of those
-- his field stopped.
function Jetpacks.rounds(i: number, by: Player, gun: any): string
	local j = jets[i]
	if not j or j.state == "Dead" then
		return "no such one alive"
	end
	local n, stopped = 0, 0
	while j.state ~= "Dead" and n < 500 do
		local was = j.hp
		j.tac.as = gun
		shot(j, by, j.root.Position, false, nil)
		j.tac.as = nil
		n += 1
		if j.hp == was then
			stopped += 1
		end
	end
	return string.format("%d rounds to put him down from %g (%d of them stopped by his field)", n, j.max, stopped)
end

function Jetpacks.clear()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	for _, j in jets do
		Net.Event:FireAllClients("SfxStop", "jet" .. tostring(j.model:GetAttribute("Jet")))
	end
	table.clear(jets)
	Bystanders.clear("CareerLockdown")
	local f = folder
	folder = nil
	if f then
		f:Destroy()
	end
end

function Jetpacks.text(player: Player?): string
	if #jets == 0 then
		return "none sent"
	end
	local r = player and T and T.K.rootOf(player)
	local lines = {}
	for i, j in jets do
		local at = j.root.Position
		table.insert(
			lines,
			string.format(
				"#%d %s hp %g/%g%s%s, %d volleys",
				i,
				j.state,
				j.hp,
				j.max,
				if j.state ~= "Dead" then string.format(", %.0f studs over the ground", at.Y - floorAt(at)) else "",
				if r then string.format(", %.0f studs off you", (at - r.Position).Magnitude) else "",
				j.fired
			)
		)
	end
	return table.concat(lines, " | ")
end

return Jetpacks
