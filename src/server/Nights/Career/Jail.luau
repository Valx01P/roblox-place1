--!strict
-- Career: what happens in the prison (the building is Neighborhood/Prison). 2026-12-18, the owner:
-- "if your character gets arrested, they dont lost their life just yet, they end up in the prison,
-- and there are other prisoners and guards with guns, your player spawns inside a jail cell but
-- with all their gear, the door is locked though, in front of them is a guard with the key that
-- they can reach and pickpocket, and then they can potentially escape ... the other prisoner in
-- the jail aren't aggressive until you attack them, they have prison shivs, if you kill a
-- prisoner you get their shiv and unlock it as a permanent item for yourself in the nightshift
-- mode, brawl mode does not have shivs ... guards in prison dont rearrest you, they shoot to kill".
--
--   • The arrest (Shared.Prison.ARREST_TO_PRISON; Cops' `arrest` asks Jail.take first): with a
--     prison in town, the cuffs end in a holding cell on the second tier, not a life: everything
--     they carried still on them, the police's interest in them gone, the cell's door locked. Two
--     of a crew arrested get cells side by side. No prison, a town brawl, or the switch off:
--     Jail.take says no and the arrest is what it always was.
--   • The keys: the guard whose round is the walkway past those cells carries a ring on his hip.
--     Hold E on him ("Take the keys") from behind or beside him and it's yours: Shared.Prison.Ring
--     keys, one used up by each lock (a cell, the yard's gate, the gatehouse). In front of him he
--     feels it: no keys, and the whole prison is after you. The lockpick, the blowtorch and the
--     rest open a cell as they open any locked door (Career/Tools), but a door forced is heard.
--   • The guards are Career/Guards' (its "Prison" row); `Jail.calm` is how they tell a prisoner
--     who's nobody's business (unarmed, where prisoners may be: the block, the mess hall, the
--     yard) from one to shoot (anything in his hand, the staff's side, the fence line, a door he
--     forced, the keys he was caught taking). Once one has shot at them it's every guard's fight.
--   • Out past the fence they're free. Nobody outside was told unless the prison was after them:
--     then the police get the call (kit.dispatch) and it's a chase like any other.
--   • Shot down in there, it's the life the arrest didn't take. 7 AM in a cell ends the job like
--     7 AM anywhere.
--   • The other prisoners (Bystanders, in orange): they amble where they stand. Hit one, or one
--     beside him who can see it, and they come at you with shivs (a share of your health a stab,
--     the last of it by Wounds' rules: down, not dead, with a crew). Killing one makes the shiv
--     yours for good (Shared.Prison.SHIV, the player attribute Data saves): a quiet blade, from
--     behind it ends whoever it's put into.
--
-- Debug: `night career prison [go <where>|state]`, `night career jail [arrest|keys|take|door|free|
-- state]`, `night career shiv [give|take|stab]`.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Server = ServerScriptService:WaitForChild("Server")
local Bystanders = require(Server.Bystanders)
local Dodge = require(Server.Dodge)
local HpBar = require(Server.HpBar)
local Residents = require(script.Parent.Residents)
local kit = Residents.kit

local P = Shared.Prison
local Jail = {}

local GROUP = "CareerPrisoners"
local ORANGE = Color3.fromRGB(226, 112, 34)
local RUN = 15 -- a prisoner coming at you
local OTHER_DAMAGE = 10 -- off a prisoner for a hit that has no number of its own
local WARN = Color3.fromRGB(255, 200, 120)
local GOOD = Color3.fromRGB(170, 230, 170)
local SKINS = {
	Color3.fromRGB(238, 196, 160),
	Color3.fromRGB(198, 146, 106),
	Color3.fromRGB(140, 90, 62),
	Color3.fromRGB(108, 68, 44),
	Color3.fromRGB(222, 170, 130),
}
local FACES = { 144075659, 7074764 }
local HAIR: { number | false } = { 4637254498, false }

type Inmate = {
	model: Model,
	root: BasePart,
	head: BasePart?,
	walker: any,
	hp: number,
	state: string, -- "Calm" | "Angry" | "Dead"
	target: Player?,
	seenAt: number,
	stabAt: number,
	blade: { BasePart },
	where: string,
}
type Held = { cell: any, flagged: boolean, why: string?, at: number }

local Game: any = nil
local map: any = nil
local prison: any = nil
local active = false
local started = false
local token = 0
local gs = Net.gameState()

local jailed: { [Player]: Held } = {}
local inmates: { Inmate } = {}
local byModel: { [Model]: Inmate } = {}
local keyGuard: Model? = nil
local ring: Model? = nil
local alarmAt = -math.huge -- (the last time the prison had reason to be after someone)

local function looks(): { any }
	local out = {}
	for i, skin in SKINS do
		local hair = HAIR[(i - 1) % #HAIR + 1]
		table.insert(out, {
			face = FACES[(i - 1) % #FACES + 1],
			hair = if hair then hair else nil,
			skin = skin,
			torso = ORANGE,
			sleeves = ORANGE,
			legs = ORANGE,
		})
	end
	return out
end
local LOOKS = looks()

-- Helpers ---------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function humanoidOf(p: Player): Humanoid?
	local c = p.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function fair(p: Player?): boolean
	if not p or not p.Parent then
		return false
	end
	local h = humanoidOf(p)
	return h ~= nil
		and h.Health > 0
		and p:GetAttribute("Status") == "Alive"
		and not p:GetAttribute("Hidden")
		and not p:GetAttribute("InCutscene")
		and not p:GetAttribute("CareerDowned")
end

local function notify(p: Player, text: string, color: Color3?)
	Net.Event:FireClient(p, "Notify", text, color or WARN)
end

local function brawl(): boolean
	return gs:GetAttribute("CareerBrawl") == true
end

local function inBoxes(list: any, l: Vector3): boolean
	for _, r in list or {} do
		if l.X >= r.x0 and l.X <= r.x1 and l.Y >= r.y0 and l.Y <= r.y1 and l.Z >= r.z0 and l.Z <= r.z1 then
			return true
		end
	end
	return false
end

local function find(out: any): any?
	for _, house in (out and out.Houses) or {} do
		if house.kind == "Prison" and type(house.cells) == "table" then
			return house
		end
	end
	return nil
end

-- The town's prison, and what an eye goes through in it (Residents' kit.seeThrough).
local function setPrison(out: any)
	prison = find(out)
	kit.seeThrough = if prison and type(prison.seeThrough) == "table" then prison.seeThrough else {}
	if prison then
		for _, cell in prison.cells do
			if not cell.state and cell.door then
				local i = table.find(prison.doors, cell.door)
				cell.state = i and prison.doorStates[i]
			end
			cell.who = nil
		end
	end
end

local function held(p: Player): string
	local e = p:GetAttribute("Equipped")
	return if typeof(e) == "string" then e else ""
end

-- The prison has reason to be after `p` from now on (a prisoner's flag: Jail.calm).
local function flag(p: Player?, why: string)
	alarmAt = os.clock()
	local j = p and jailed[p]
	if j and not j.flagged then
		j.flagged = true
		j.why = why
	end
end

-- The guards' question (Career/Guards, its row's `jail`): nil, `p` isn't a prisoner here (the
-- usual rules); true, a prisoner who's nobody's business where he is; false, one to shoot.
function Jail.calm(house: any, p: Player, pos: Vector3): boolean?
	local j = jailed[p]
	if not j or house ~= prison or not prison then
		return nil
	end
	if j.flagged then
		return false
	end
	if kit.armed(p) or held(p) == P.Shiv then
		flag(p, "something in his hand")
		return false
	end
	local l = prison.frame:PointToObjectSpace(pos)
	if inBoxes(prison.allowed, l) and not inBoxes(prison.staff, l) then
		return true
	end
	flag(p, "where prisoners aren't let")
	return false
end

function Jail.jailed(p: Player): boolean
	return jailed[p] ~= nil
end

-- The cells ---------------------------------------------------------------------------------------------------

local function lock(cell: any)
	local s = cell.state
	if not s then
		return
	end
	if type(s.set) == "function" then
		pcall(s.set, false)
	end
	s.locked = true
	if s.prompt then
		s.prompt:SetAttribute("Needs", P.Key)
	end
end

local function freeCell(): any?
	local spare: any = nil
	for _, cell in prison.cells do
		if cell.holding and cell.state then
			local who: Player? = cell.who
			if not who or not jailed[who] or jailed[who].cell ~= cell then
				return cell
			end
			spare = spare or cell
		end
	end
	return spare -- (more of them than cells: two share)
end

local function part(name: string, fn: string, ...: any)
	local m = kit.part(name)
	if m and type(m[fn]) == "function" then
		local ok, err = pcall(m[fn], ...)
		if not ok then
			warn("[Career/Jail] " .. name .. "." .. fn .. ":", err)
		end
	end
end

-- An arrest (Cops' `arrest`, before anything else of it): true, they're in a cell and the arrest
-- is done; false, nothing happened here and the arrest goes on as it always has.
function Jail.take(player: Player): boolean
	if not P.ARREST_TO_PRISON or not prison or not prison.model.Parent or brawl() then
		return false
	end
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = kit.rootOf(player)
	local cell = freeCell()
	if not c or not h or h.Health <= 0 or not r or not cell then
		return false
	end
	Net.Event:FireClient(player, "CareerCops", "arrest")
	Net.Event:FireClient(
		player,
		"Card",
		"ARRESTED",
		"They've put you in a cell. The guard on the walkway has the keys on his hip.",
		4
	)
	Net.Event:FireAllClients("Feed", player.DisplayName .. " was arrested and taken to the prison.")
	Net.Event:FireAllClients("Sfx", "CareerCuff", r.Position, { Volume = 0.9, PlaybackSpeed = 1.1 })
	-- (Nobody's after them now: the police, the building they were caught at, the Block; whatever
	-- they were carrying in both hands is put down, a scooter's left where it was.)
	part("Handling", "onPlayerDied", player)
	part("Scooter", "onPlayerDied", player)
	part("Cops", "onPlayerRespawned", player)
	part("Guards", "onPlayerDied", player)
	part("Gang", "onPlayerDied", player)
	-- (Out of any seat first, the way a fall does it: Career/Wounds.)
	local car = Game and Game.FreeCar and Game.FreeCar.carOf and Game.FreeCar.carOf(player)
	if car then
		pcall(car.eject, player)
	end
	local seat = h.SeatPart
	if seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		h.Sit = false
	end
	h.Health = math.max(h.Health, h.MaxHealth * 0.5) -- (patched up at intake: half, if they'd less)
	lock(cell)
	cell.who = player
	jailed[player] = { cell = cell, flagged = false, why = nil, at = os.clock() }
	r.AssemblyLinearVelocity = Vector3.zero
	local to = cell.inside * CFrame.new(0, 3.2, 0)
	c:PivotTo(to)
	player:SetAttribute("CareerJailed", true)
	-- (a seat lets go a frame late: put there again if the first didn't take)
	task.delay(0.3, function()
		local j = jailed[player]
		local now = kit.rootOf(player)
		if j and j.cell == cell and now and c.Parent and (now.Position - to.Position).Magnitude > 8 then
			h.Sit = false
			now.AssemblyLinearVelocity = Vector3.zero
			c:PivotTo(to)
			j.flagged, j.why = false, nil
		end
	end)
	return true
end

local function release(player: Player)
	local j = jailed[player]
	if j and j.cell.who == player then
		j.cell.who = nil
	end
	jailed[player] = nil
	if player.Parent then
		player:SetAttribute("CareerJailed", nil)
	end
end

-- The keys ----------------------------------------------------------------------------------------------------

local function dropRing()
	if ring then
		ring:Destroy()
		ring = nil
	end
	keyGuard = nil
end

local function takeKeys(player: Player): string
	local g = keyGuard
	local groot = g and g:FindFirstChild("HumanoidRootPart") :: BasePart?
	local r = kit.rootOf(player)
	if not g or not groot or not r or not fair(player) or not prison then
		return "nobody to take them from"
	end
	if (groot.Position - r.Position).Magnitude > P.TakeReach + 4 then
		return "too far"
	end
	local st = tostring(g:GetAttribute("GuardState"))
	local down = Bystanders.isDown(g) or Bystanders.isDead(g) or st == "Out" or st == "Tied" or st == "Dead"
	local to = flat(r.Position - groot.Position)
	local facing = if to.Magnitude > 0.05 then flat(groot.CFrame.LookVector).Unit:Dot(to.Unit) else 1
	if not down and (facing > 0.5 or st == "Fight" or st == "Watch") then
		notify(player, "He felt it. The whole prison knows.")
		kit.sfx("LockRattle", groot.Position, { Volume = 0.7 })
		flag(player, "caught at the keys")
		part("Guards", "attacked", prison, player, r.Position)
		return string.format("noticed (facing %.2f, %s)", facing, st)
	end
	Game.Items.give(player, P.Key, P.Ring)
	kit.sfx("Unlock", groot.Position, { Volume = 0.35, PlaybackSpeed = 1.4 })
	notify(player, string.format("You have the keys: %d locks' worth. E on the cell door.", P.Ring), GOOD)
	g:SetAttribute("RingTaken", true)
	dropRing()
	return string.format("taken (facing %.2f, %s)", facing, st)
end

-- The ring on his hip, and the E on it.
local function giveRing(g: Model)
	local hip = (g:FindFirstChild("LowerTorso") or g:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not hip then
		return
	end
	local m = Instance.new("Model")
	m.Name = "KeyRing"
	local at = hip.CFrame * CFrame.new(hip.Size.X / 2 + 0.08, -0.05, 0.1)
	local function bit(name: string, size: Vector3, off: CFrame, color: Color3, shape: Enum.PartType?): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = at * off
		p.Color = color
		p.Material = Enum.Material.Metal
		p.Shape = shape or Enum.PartType.Block
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = hip, p
		w.Parent = p
		p.Parent = m
		return p
	end
	local brass = Color3.fromRGB(196, 164, 84)
	local steel = Color3.fromRGB(168, 172, 178)
	local hoop = bit("Hoop", Vector3.new(0.06, 0.5, 0.5), CFrame.new(), steel, Enum.PartType.Cylinder)
	bit("Clip", Vector3.new(0.1, 0.22, 0.12), CFrame.new(-0.04, 0.3, 0), Color3.fromRGB(40, 40, 44))
	for i, a in { -28, -6, 16, 38 } do
		local swing = CFrame.Angles(math.rad(a), 0, 0)
		bit("Key", Vector3.new(0.04, 0.5, 0.09), swing * CFrame.new(0.03 * (i % 2), -0.42, 0), brass)
		bit(
			"Bow",
			Vector3.new(0.05, 0.2, 0.2),
			swing * CFrame.new(0.03 * (i % 2), -0.2, 0),
			brass,
			Enum.PartType.Cylinder
		)
		bit("Bit", Vector3.new(0.04, 0.1, 0.14), swing * CFrame.new(0.03 * (i % 2), -0.6, 0.06), brass)
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TakeKeys"
	prompt.ActionText = "Take the keys"
	prompt.ObjectText = "Guard"
	prompt.HoldDuration = P.Take
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = P.TakeReach
	prompt.RequiresLineOfSight = false
	prompt.Parent = hoop
	prompt.Triggered:Connect(function(player: Player)
		if keyGuard == g then
			takeKeys(player)
		end
	end)
	m.Parent = g
	ring = m
	keyGuard = g
end

-- Who carries them: the guard nearest the walkway past the holding cells whose ring's still on
-- him (the next nearest, once one's been lifted: a crewmate's cell needs keys too).
local function pickGuard()
	if not prison or not prison.keyPost then
		return
	end
	local best: Model?, bestD = nil, math.huge
	for _, m in kit.folder():GetChildren() do
		if
			m:IsA("Model")
			and m:GetAttribute("Guard") == prison.id
			and not m:GetAttribute("RingTaken")
			and not m:GetAttribute("BystanderDead")
		then
			local root = m:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local d = (root.Position - prison.keyPost).Magnitude
				if d < bestD then
					best, bestD = m, d
				end
			end
		end
	end
	if best then
		giveRing(best)
	end
end

-- The other prisoners -------------------------------------------------------------------------------------------

local function showBlade(m: Inmate, on: boolean)
	for _, p in m.blade do
		p.Transparency = if on then 0 else 1
	end
end

local function settle(m: Inmate)
	if m.state ~= "Angry" then
		return
	end
	m.state = "Calm"
	m.target = nil
	kit.halt(m.walker)
	showBlade(m, false)
	m.model:SetAttribute("PrisonerState", "Calm")
	Bystanders.setScripted(m.model, false)
end

local function anger(m: Inmate, by: Player?)
	if m.state == "Dead" or not by or not fair(by) then
		return
	end
	local t = os.clock()
	m.target = by
	m.seenAt = t
	if m.state ~= "Angry" then
		m.state = "Angry"
		m.stabAt = t + 0.5
		showBlade(m, true)
		m.model:SetAttribute("PrisonerState", "Angry")
		Bystanders.setScripted(m.model, true)
	end
end

-- The ones beside him who can see it.
local function rouse(m: Inmate, by: Player?)
	if not by then
		return
	end
	local at = m.root.Position
	for _, o in inmates do
		if o ~= m and o.state == "Calm" and not Bystanders.isDown(o.model) then
			local eye = (o.head or o.root).Position
			if
				(eye - at).Magnitude <= P.Sight
				and kit.clearLine(eye, at + Vector3.new(0, 1, 0), { o.model, m.model })
			then
				anger(o, by)
			end
		end
	end
end

local function hurt(m: Inmate, by: Player?, dmg: number, from: Vector3, impulse: Vector3?)
	if m.state == "Dead" then
		return
	end
	m.hp -= dmg
	HpBar.set(m.model, math.max(m.hp, 0), P.PrisonerHealth)
	rouse(m, by)
	if m.hp <= 0 then
		Bystanders.kill(m.model, from, by, impulse) -- (the shiv's theirs: the onKilled hook below)
	else
		anger(m, by)
	end
end

local function gunDamage(by: Player?, head: boolean): number
	local F = Game and Game.Flame
	if F and F.searing == true then
		return OTHER_DAMAGE
	end
	local gun = (Game and Game.Gun and Game.Gun.mounted) or (by and Config.Guns[held(by)])
	if typeof(gun) == "table" then
		local dmg = if head then gun.HeadDamage or gun.Damage else gun.Damage
		if typeof(dmg) == "number" and dmg > 0 then
			return dmg
		end
	end
	return OTHER_DAMAGE
end

-- A prisoner's stab on `p`: a share of their health; the last of it Wounds' way (down first).
local function stab(m: Inmate, p: Player)
	local h = humanoidOf(p)
	local r = kit.rootOf(p)
	if not h or not r or not fair(p) then
		return
	end
	local from = m.root.Position
	kit.sfx("Swing", from, { Volume = 0.3, PlaybackSpeed = 1.5 })
	if Dodge.refuse(p, "Blade") then
		return
	end
	kit.sfx("CareerThud", r.Position, { Volume = 0.6, PlaybackSpeed = 1.3, RollOffMaxDistance = 50 })
	local dmg = h.MaxHealth * P.Stab
	if h.Health - dmg > 1 then
		Net.Event:FireClient(p, "Bitten", from, 30)
		h:TakeDamage(dmg)
		return
	end
	local cause = "Stabbed in the prison"
	local wounds = kit.part("Wounds")
	if wounds and type(wounds.shot) == "function" then
		for _ = 1, 3 do
			local ok, res = pcall(wounds.shot, p, from, cause)
			if not ok or (res ~= "Wounded" and res ~= "Bar") then
				break
			end
		end
		return
	end
	p:SetAttribute("DeathCause", cause)
	h.Health = 0
end

local function tick(m: Inmate, t: number)
	if m.state == "Dead" then
		return
	end
	if not m.model.Parent or Bystanders.isDead(m.model) then
		m.state = "Dead"
		return
	end
	if m.state ~= "Angry" then
		return
	end
	local p = m.target
	local r = p and kit.rootOf(p)
	if not p or not r or not fair(p) or not prison or not kit.onPlot(prison, r.Position) or t - m.seenAt > P.Lose then
		settle(m)
		return
	end
	if Bystanders.isDown(m.model) then
		m.seenAt = t -- (on the floor: he hasn't forgotten who put him there)
		return
	end
	local eye = (m.head or m.root).Position
	local clear = kit.clearLine(eye, r.Position, { m.model })
	if clear then
		m.seenAt = t
	end
	if clear and (m.root.Position - r.Position).Magnitude <= P.StabReach then
		kit.halt(m.walker)
		kit.face(m.root, r.Position)
		if t >= m.stabAt then
			m.stabAt = t + P.StabGap
			stab(m, p)
		end
	else
		kit.walk(m.walker, r.Position, RUN, t)
	end
end

local function spawnOne(s: any, index: number, mine: number)
	local me: Inmate? = nil
	local model = Bystanders.spawn(s.cf, {
		group = GROUP,
		name = "a prisoner",
		parent = kit.folder(),
		look = LOOKS[(index - 1) % #LOOKS + 1],
		pose = if s.wander > 0 then "wander" else "stand",
		wander = math.max(s.wander, 1),
		speed = 5,
		downTime = 9,
		stagger = 2.2,
		lines = {},
		onShot = function(by: Player?, from: Vector3, impulse: Vector3?, head: boolean?): boolean
			local m = me
			if m then
				hurt(m, by, gunDamage(by, head == true), from, impulse)
			end
			return true
		end,
		onBonk = function(by: Player?)
			local m = me
			if m and by then
				rouse(m, by)
				anger(m, by)
			end
		end,
	})
	if not model then
		return
	end
	if mine ~= token then
		model:Destroy()
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local hand = (model:FindFirstChild("RightHand") or root) :: BasePart
	-- (the shiv: a ground-down strip of steel, its grip wound in rag; in his fist, out of sight
	-- till he means it)
	local blade: { BasePart } = {}
	local grip = hand.CFrame * CFrame.new(0, -0.15, -0.1)
	for _, row in
		{
			{
				"ShivGrip",
				Vector3.new(0.16, 0.16, 0.5),
				CFrame.new(0, 0, 0),
				Color3.fromRGB(196, 186, 160),
				Enum.Material.Fabric,
			},
			{
				"ShivBlade",
				Vector3.new(0.05, 0.13, 0.62),
				CFrame.new(0, 0, -0.52),
				Color3.fromRGB(150, 154, 160),
				Enum.Material.Metal,
			},
			{
				"ShivTip",
				Vector3.new(0.04, 0.08, 0.2),
				CFrame.new(0, 0.01, -0.9),
				Color3.fromRGB(176, 180, 186),
				Enum.Material.Metal,
			},
		} :: { any }
	do
		local p = Instance.new("Part")
		p.Name = row[1]
		p.Size = row[2]
		p.CFrame = grip * row[3]
		p.Color = row[4]
		p.Material = row[5]
		p.Transparency = 1
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = hand, p
		w.Parent = p
		p.Parent = model
		table.insert(blade, p)
	end
	local m: Inmate = {
		model = model,
		root = root,
		head = model:FindFirstChild("Head") :: BasePart?,
		walker = kit.walker(model),
		hp = P.PrisonerHealth,
		state = "Calm",
		target = nil,
		seenAt = -math.huge,
		stabAt = 0,
		blade = blade,
		where = tostring(s.where),
	}
	me = m
	byModel[model] = m
	table.insert(inmates, m)
	model:SetAttribute("Role", "prisoner")
	model:SetAttribute("PrisonerState", "Calm")
end

-- The shiv ----------------------------------------------------------------------------------------------------

local function award(player: Player)
	if not P.SHIV or brawl() or not player.Parent then
		return
	end
	if player:GetAttribute(P.ShivAttr) == true then
		return
	end
	player:SetAttribute(P.ShivAttr, true)
	notify(player, "You took his shiv. It's yours for good: it's on your hotbar.", GOOD)
end

-- A click with it in hand: whoever's in front and in reach. From behind it ends them (a prisoner,
-- a guard, anyone: the one quiet way); from the front it's a blow (off a prisoner's health, a
-- knock for anyone else). Nothing to another player: they've nothing to fear from it.
local function useShiv(player: Player, look: Vector3): string
	if not P.SHIV or brawl() or not fair(player) then
		return "not now"
	end
	local r = kit.rootOf(player)
	local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	if not r or not head then
		return "no body"
	end
	kit.sfx("Swing", r.Position, { Volume = 0.25, PlaybackSpeed = 1.6 })
	local aim = flat(look)
	aim = if aim.Magnitude > 0.1 then aim.Unit else flat(r.CFrame.LookVector).Unit
	local npc, d = Bystanders.inFront(r, aim, P.ShivReach)
	if not npc then
		return "nobody in reach"
	end
	local nroot = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not nroot or not Game.Items.clearReach(player, head.Position, npc, nroot.Position) then
		return "something's in the way"
	end
	local to = flat(nroot.Position - r.Position)
	local behind = to.Magnitude > 0.05 and flat(nroot.CFrame.LookVector).Unit:Dot(to.Unit) >= P.ShivBehind
	local m = byModel[npc]
	kit.sfx("CareerThud", nroot.Position, { Volume = 0.45, PlaybackSpeed = 1.5, RollOffMaxDistance = 30 })
	if behind or Bystanders.isDown(npc) then
		if m then
			rouse(m, player)
		end
		Bystanders.kill(npc, r.Position, player, aim * 8)
		return string.format("from behind: down for good (%.1f st)", d)
	end
	if m then
		hurt(m, player, P.ShivDamage, r.Position, aim * 8)
		return string.format("from the front: %d left of %d (%.1f st)", math.max(m.hp, 0), P.PrisonerHealth, d)
	end
	Bystanders.bonk(npc, r.Position, player)
	return string.format("from the front: a blow (%.1f st)", d)
end

local function buildShiv(character: Model, hand: BasePart, isR6: boolean)
	local items = Game.Items
	local grip = if isR6 then CFrame.new(0, -1.0, -0.15) else CFrame.new(0, -0.25, -0.15)
	local _, bit = items.prop(character, P.Shiv, hand, grip * CFrame.Angles(0, math.rad(90), 0))
	bit("Grip", Vector3.new(0.5, 0.17, 0.17), CFrame.new(0, 0, 0), Color3.fromRGB(196, 186, 160), Enum.Material.Fabric)
	bit("Wrap", Vector3.new(0.08, 0.2, 0.2), CFrame.new(0.2, 0, 0), Color3.fromRGB(150, 140, 118), Enum.Material.Fabric)
	bit(
		"Blade",
		Vector3.new(0.62, 0.13, 0.05),
		CFrame.new(0.54, 0, 0),
		Color3.fromRGB(150, 154, 160),
		Enum.Material.Metal
	)
	bit(
		"Edge",
		Vector3.new(0.5, 0.03, 0.06),
		CFrame.new(0.56, -0.07, 0),
		Color3.fromRGB(206, 210, 216),
		Enum.Material.Metal
	)
	bit(
		"Tip",
		Vector3.new(0.2, 0.08, 0.04),
		CFrame.new(0.93, 0.015, 0),
		Color3.fromRGB(176, 180, 186),
		Enum.Material.Metal
	)
end

-- The night's hooks -------------------------------------------------------------------------------------------

function Jail.clear()
	token += 1
	active = false
	for p in jailed do
		if p.Parent and Game and Game.Items then
			Game.Items.take(p, P.Key, Config.itemCount(p, P.Key)) -- (the ring stays with the prison)
		end
		release(p)
	end
	table.clear(jailed)
	table.clear(inmates)
	table.clear(byModel)
	dropRing()
	alarmAt = -math.huge
	Bystanders.clear(GROUP)
end

function Jail.stop()
	Jail.clear()
end

function Jail.start(out: any?)
	if out then
		map = out
	end
	Jail.clear()
	setPrison(map)
	if not prison or brawl() then
		return
	end
	active = true
	local mine = token
	for i, s in prison.prisoners or {} do
		if i > P.Prisoners then
			break
		end
		task.spawn(spawnOne, s, i, mine)
	end
end

function Jail.rebuild(out: any?)
	if out then
		map = out
	end
	Jail.clear()
	setPrison(map)
end

-- A life gone in there (or anywhere): they aren't the prison's any more.
function Jail.onPlayerDied(player: Player)
	if jailed[player] and Game and Game.Items then
		Game.Items.take(player, P.Key, Config.itemCount(player, P.Key)) -- (the ring stays with the prison)
	end
	release(player)
	for _, m in inmates do
		if m.target == player then
			settle(m)
		end
	end
end

local function step()
	if not active or not prison then
		return
	end
	if not keyGuard or not keyGuard.Parent then
		dropRing()
		pickGuard()
	end
	for p, j in jailed do
		local r = kit.rootOf(p)
		if not p.Parent or p:GetAttribute("Status") ~= "Alive" then
			if p.Parent and Game and Game.Items then
				Game.Items.take(p, P.Key, Config.itemCount(p, P.Key))
			end
			release(p)
		elseif r and not kit.onPlot(prison, r.Position) then
			-- (Out past the fence: free. The police hear of it only if the prison was after them.)
			local hot = j.flagged or os.clock() - alarmAt < 90
			release(p)
			if hot then
				notify(p, "You're out, and they know it. The police are on their way.")
				Net.Event:FireAllClients("Feed", p.DisplayName .. " broke out of the prison.")
				kit.dispatch(prison, "a prison break", p)
			else
				notify(p, "You're out. Nobody saw you go.", GOOD)
				Net.Event:FireAllClients("Feed", p.DisplayName .. " walked out of the prison.")
			end
		end
	end
end

function Jail.describe(): string
	if not prison then
		return "no prison in this town"
	end
	local alive, angry = 0, 0
	for _, m in inmates do
		if m.state ~= "Dead" then
			alive += 1
		end
		if m.state == "Angry" then
			angry += 1
		end
	end
	local guards = 0
	for _, m in kit.folder():GetChildren() do
		if m:GetAttribute("Guard") == prison.id and not m:GetAttribute("BystanderDead") then
			guards += 1
		end
	end
	local who = {}
	for p, j in jailed do
		table.insert(
			who,
			string.format(
				"%s cell %d%s keys %d",
				p.Name,
				j.cell.n,
				if j.flagged then " FLAGGED (" .. tostring(j.why) .. ")" else " calm",
				Config.itemCount(p, P.Key)
			)
		)
	end
	local at = prison.frame.Position
	local kg = keyGuard
	local kroot = kg and kg:FindFirstChild("HumanoidRootPart") :: BasePart?
	return string.format(
		"prison %s at (%.0f, %.0f, %.0f) · %d cells · %d guards up · %d prisoners (%d angry) · key guard %s · jailed: %s",
		tostring(prison.id),
		at.X,
		at.Y,
		at.Z,
		#prison.cells,
		guards,
		alive,
		angry,
		if kg and kroot
			then string.format(
				"%s %.0f st from his walkway",
				tostring(kg:GetAttribute("GuardState")),
				(kroot.Position - prison.keyPost).Magnitude
			)
			else "none",
		if #who > 0 then table.concat(who, " | ") else "nobody"
	)
end

local function nearestInmate(player: Player): (Inmate?, number)
	local r = kit.rootOf(player)
	local best: Inmate?, bestD = nil, math.huge
	for _, m in inmates do
		if r and m.state ~= "Dead" then
			local d = (m.root.Position - r.Position).Magnitude
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best, bestD
end

function Jail.debug(d: { [string]: any })
	local function words(arg: any): { string }
		return string.split(string.lower(tostring(arg or "")), " ")
	end
	local function put(player: Player, cf: CFrame)
		local c = player.Character
		local r = kit.rootOf(player)
		if c and r then
			r.AssemblyLinearVelocity = Vector3.zero
			c:PivotTo(cf * CFrame.new(0, 3.2, 0))
		end
	end
	d.prison = function(player: Player, arg: any): string
		local w = words(arg)
		if not prison then
			return Jail.describe()
		end
		if w[1] == "go" then
			local cf = prison.spots[w[2] or ""]
			local n = tonumber(w[3] or "")
			if w[2] == "cell" and n and prison.cells[n] then
				cf = prison.cells[n].inside
			end
			if typeof(cf) ~= "CFrame" then
				local names = {}
				for k in prison.spots do
					table.insert(names, k)
				end
				table.sort(names)
				return "where? cell <n> · " .. table.concat(names, " · ")
			end
			put(player, cf)
			return "at " .. tostring(w[2])
		end
		return Jail.describe()
	end
	d.jail = function(player: Player, arg: any): string
		local w = words(arg)
		if not prison then
			return Jail.describe()
		end
		local j = jailed[player]
		if w[1] == "arrest" then
			-- (Jail.take itself; the cuffs' own path is `night career arrest`)
			return if Jail.take(player) then "in a cell · " .. Jail.describe() else "Jail.take said no"
		elseif w[1] == "keys" then
			Game.Items.give(player, P.Key, P.Ring)
			return string.format("keys: %d", Config.itemCount(player, P.Key))
		elseif w[1] == "take" then
			-- (the E on the guard, as its prompt runs it; `front` / `behind` stands you there first)
			local g = keyGuard
			local groot = g and g:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not groot then
				return "no key guard yet"
			end
			if w[2] == "front" or w[2] == "behind" then
				local way = flat(groot.CFrame.LookVector).Unit * (if w[2] == "front" then 3.5 else -3.5)
				local at = groot.Position + way
				put(player, CFrame.lookAt(at, groot.Position) * CFrame.new(0, -3, 0))
				task.wait(0.3)
			end
			return takeKeys(player)
		elseif w[1] == "door" then
			-- (E on your own cell's door, as its prompt runs it)
			local cell = if j then j.cell else prison.cells[tonumber(w[2] or "") or 0]
			if not cell or not cell.state then
				return "no cell"
			end
			cell.state.use(player)
			return string.format(
				"cell %d: %s, %s · keys left %d",
				cell.n,
				if cell.state.locked then "locked" else "unlocked",
				if cell.state.open then "open" else "shut",
				Config.itemCount(player, P.Key)
			)
		elseif w[1] == "free" then
			if not j then
				return "not in a cell"
			end
			j.cell.state.unlock()
			j.cell.state.set(true)
			return "cell " .. j.cell.n .. " open"
		elseif w[1] == "angry" then
			local m = nearestInmate(player)
			if m then
				rouse(m, player)
				anger(m, player)
			end
			return Jail.describe()
		end
		local r = kit.rootOf(player)
		local was = j and j.flagged
		local calm = if r then Jail.calm(prison, player, r.Position) else nil
		if j and not was then
			j.flagged, j.why = false, nil -- (asking isn't being seen)
		end
		local l = if r then prison.frame:PointToObjectSpace(r.Position) else Vector3.zero
		return string.format(
			"%s · you: local (%.0f, %.0f, %.0f) · calm %s · on the plot %s",
			Jail.describe(),
			l.X,
			l.Y,
			l.Z,
			tostring(calm),
			tostring(r ~= nil and kit.onPlot(prison, r.Position))
		)
	end
	d.shiv = function(player: Player, arg: any): string
		local w = words(arg)
		if w[1] == "give" then
			player:SetAttribute(P.ShivAttr, true)
		elseif w[1] == "take" then
			player:SetAttribute(P.ShivAttr, nil)
		elseif w[1] == "stab" then
			-- (the click with it in hand, as Items runs it; `behind` / `front` stands you by the
			-- nearest prisoner first)
			local m = nearestInmate(player)
			local r = kit.rootOf(player)
			if m and (w[2] == "behind" or w[2] == "front") then
				local way = flat(m.root.CFrame.LookVector).Unit * (if w[2] == "front" then 3 else -3)
				put(player, CFrame.lookAt(m.root.Position + way, m.root.Position) * CFrame.new(0, -3, 0))
				task.wait(0.3)
				r = kit.rootOf(player)
			end
			if not r then
				return "no body"
			end
			return useShiv(player, r.CFrame.LookVector)
		end
		return string.format(
			"shiv: %s · in reach %s · has %s · switch %s",
			tostring(player:GetAttribute(P.ShivAttr) == true),
			tostring(Config.itemInReach(player, P.Shiv, gs:GetAttribute("Mode"))),
			tostring(Game.Items.has(player, P.Shiv)),
			tostring(P.SHIV)
		)
	end
end

function Jail.init(game_: any, out: any, _ctx: any)
	Game, map = game_, out
	setPrison(map)
	if started then
		return
	end
	started = true
	Bystanders.preload(LOOKS)
	Bystanders.onKilled(function(model: Model, by: Player?)
		local m = byModel[model]
		if not m then
			return
		end
		m.state = "Dead"
		m.target = nil
		showBlade(m, false)
		model:SetAttribute("PrisonerState", "Dead")
		if by then
			award(by)
		end
	end)
	local items = Game.Items
	if P.SHIV and items and items.registerUse and items.registerProp and items.prop then
		items.registerUse(P.Shiv, function(player: Player, look: Vector3)
			useShiv(player, look)
		end)
		items.registerProp(P.Shiv, buildShiv)
	end
	-- (A prison door forced, by anyone, with anything: it's heard, and whoever did it is to shoot.)
	local tools = kit.part("Tools")
	if tools and type(tools.onForced) == "function" then
		tools.onForced(function(what: string, model: Instance, _house: any, by: Player?, _how: string)
			if what ~= "door" or not prison or not by or model:GetAttribute("HouseId") ~= prison.id then
				return
			end
			local r = kit.rootOf(by)
			flag(by, "forced a door")
			part("Guards", "attacked", prison, by, if r then r.Position else prison.frame.Position)
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		release(p)
	end)
	local acc, slow = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		slow += dt
		if slow >= 0.5 then
			slow = 0
			local ok, err = pcall(step)
			if not ok then
				warn("[Career/Jail]", err)
			end
		end
		if acc < 0.15 or #inmates == 0 then
			return
		end
		acc = 0
		local t = os.clock()
		for _, m in inmates do
			local ok, err = pcall(tick, m, t)
			if not ok then
				warn("[Career/Jail]", err)
			end
		end
	end)
end

return Jail
