-- ModuleScript → Server.Nights.Career.SpellBook
-- The spell book (docs/CAREER.md): bought gear (Shared.Gear "SpellBook", a tool: bought once,
-- saved, in the kit, the bring toggle, droppable), held as the hotbar's CareerSpellBook.
--
-- Click with it: a puff of dark ash a few studs ahead, a low breath, and a cave creep climbs up
-- out of it on your side (Minions.summon: server/Minions, "Summoned"). Up to MAX each, COOLDOWN
-- apart. They keep at your heel, and go for the people out here on their own (anyone within
-- Minions' ALLY.sight of them, near you): residents, guests, guards, the police. Click with it
-- aimed at one of those people (client Career/SpellBook: a "Drive" { career = "Spell", target })
-- and every one of yours goes for them first. Never for a player.
--   A survivor's blow (yours, a friend's: bat, gun, anything) sends one back: a puff of ash, no
-- body. The police's and the guards' rounds (server Career/Cops, Guards: they shoot at them on
-- sight) kill them as any creep, and those leave a body; let be 8 s, a wounded one heals back up
-- (Minions' regen, as the creatures').
--   They defend you (DEFEND, 2026-12-14): any creature out here that's after one of the crew
-- (chasing them, or a stalker trailing them) they go for as they go for people, the nearest they
-- can see, and bite (FIGHT.bite a bite, a bat's blow). The creature turns on the one biting it
-- (Minions' Fighting back) and bites back with its own bite, three of a cave creep's kill one, one
-- of the bigger one's does; either can die, and theirs leaves a body. One that's after nobody they
-- let be: the big one wandering, the cultists staring, anything that hasn't noticed you. Never
-- each other, never a player, whoever's they are. The teacher isn't a Minions creature: not him.
--   They go when you die, respawn, leave, are taken far off (the cells), and at 7 AM (clear/stop).
-- Player attr CareerSummons = how many of yours are up (the client reads it).
--
-- Studio: `night career summon [n]` (n of yours, no cooldown; heist only) · `career summons`
-- (who's up and after whom, whether DEFEND is on and how many creatures are after someone now) ·
-- `career summons dismiss` (all of them) · `career summons sic` (yours at the nearest person or
-- creature they may go for) · `career spellbook` (the book: yours, brought) · `career spellbook take`.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Server = script.Parent.Parent.Parent
local EnemyRig = require(Server.EnemyRig)

local SpellBook = {}

local KIND = "CareerSummonCreep"
local ITEM = "CareerSpellBook"
local GEAR = "SpellBook"
local MAX = 10 -- each (meant to be a bit much)
local MAX_ALL = 30 -- the whole crew's, at once (the server's own limit)
local COOLDOWN = 0.15 -- (Shared.Items.CareerSpellBook.Cooldown: server Items holds to it)
local FAN = { 0, -32, 32, -64, 64, -96, 96 } -- degrees off the aim, the 1st, 2nd... rising at once
local RISE = 0.35 -- seconds from the ash to it standing in it
local SEND_RANGE = 160 -- a click on someone this far off at most (the client aims 150)
local SEND_MARK = 60 -- seconds someone you sent them at stays fair game (even tied up)
local FAR_JUMP = 150 -- studs in a quarter second: you were taken somewhere (they don't follow)
-- Defending their summoner (2026-12-14). The owner: "also when i summon my monsters from my
-- spellbook, they should defend me from and fight other monsters that werent summoned by the
-- spellbook".
-- The switch. true: they fight the creatures that are after any of the crew, and those fight them
-- back (see the header). false: as it was until 2026-12-14: they go for people only, and they and
-- the creatures let each other be (nothing bites a creature, so nothing turns on them).
local DEFEND = true
local FIGHT = {
	bite = 1, -- what one bite takes off a creature: a bat's blow (a cave creep has 3, the big one 28)
	flinch = 0.35, -- ...with this share of a blow's knock and stagger (a punch's is about that): a
	-- pack of them doesn't pin a creature where it stands, it gets its own bites in
}
local QUIET = Color3.fromRGB(214, 206, 186)
local ASH = "rbxasset://textures/particles/smoke_main.dds"

local Game: any = nil
local ctx: any = nil
local inited = false
local token = 0 -- (clear() bumps it: a rise still on its way doesn't land)
local lastCast: { [Player]: number } = {}
local lastSend: { [Player]: number } = {}
local lastSaid: { [Player]: number } = {}
local pending: { [Player]: number } = {}
local lastPos: { [Player]: Vector3 } = {}
local marked: { [Model]: number } = {} -- someone sent at → until when
local preyCache: { [Model]: BasePart } = {}
local preyAt = -1
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

local function phase(): string?
	if ctx and typeof(ctx.phase) == "function" then
		local ok, p = pcall(ctx.phase)
		return if ok then p else nil
	end
	return Net.gameState():GetAttribute("CareerPhase")
end

local function onHeist(): boolean
	return Net.gameState():GetAttribute("Mode") == "Career" and phase() == "Heist"
end

local function rootOf(p: Player): BasePart?
	return Game and Game.Survivors and Game.Survivors.root(p)
end

local function alive(p: Player): boolean
	return p.Parent ~= nil and Game ~= nil and Game.Survivors ~= nil and Game.Survivors.isAlive(p)
end

local function seated(p: Player): boolean
	if p:GetAttribute("Riding") then
		return true
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

local function say(p: Player, text: string)
	local t = os.clock()
	if t - (lastSaid[p] or -99) < 2.5 then
		return
	end
	lastSaid[p] = t
	Net.Event:FireClient(p, "Notify", text, QUIET)
end

local function mine(p: Player?): { [Model]: BasePart }
	return if Game and Game.Minions then Game.Minions.summoned(p) else {}
end

local function count(p: Player?): number
	local n = 0
	for _ in mine(p) do
		n += 1
	end
	return n
end

-- Ash and breath ----------------------------------------------------------------------------------

-- Dark smoke out of the ground at `pos` (feet height), and a few specks of ash: `big` for one
-- rising, smaller for one going (or turning up at your side).
local function ash(pos: Vector3, big: boolean)
	local p = Instance.new("Part")
	p.Name = "SpellAsh"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = if big then Vector3.new(2.6, 0.3, 2.6) else Vector3.new(1.8, 0.3, 1.8)
	p.CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 0))
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = ASH
	smoke.Color = ColorSequence.new(Color3.fromRGB(26, 24, 24), Color3.fromRGB(58, 54, 52))
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.35),
		NumberSequenceKeypoint.new(0.7, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, if big then 3.6 else 2.6),
	})
	smoke.Lifetime = NumberRange.new(1.1, 1.9)
	smoke.Speed = NumberRange.new(2, if big then 4.5 else 3)
	smoke.SpreadAngle = Vector2.new(22, 22)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Acceleration = Vector3.new(0, 1.2, 0)
	smoke.Drag = 1.2
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-35, 35)
	smoke.LightInfluence = 1
	smoke.LightEmission = 0
	smoke.Rate = if big then 34 else 0
	smoke.Parent = p
	local specks = Instance.new("ParticleEmitter")
	specks.Texture = ASH
	specks.Color = ColorSequence.new(Color3.fromRGB(70, 66, 62))
	specks.Transparency = NumberSequence.new(0.25, 1)
	specks.Size = NumberSequence.new(0.14, 0.08)
	specks.Lifetime = NumberRange.new(1.6, 2.8)
	specks.Speed = NumberRange.new(1.5, 4)
	specks.SpreadAngle = Vector2.new(50, 50)
	specks.EmissionDirection = Enum.NormalId.Top
	specks.Acceleration = Vector3.new(0, -1.4, 0)
	specks.Drag = 0.8
	specks.LightInfluence = 1
	specks.Rate = 0
	specks.Parent = p
	p.Parent = workspace
	smoke:Emit(if big then 22 else 12)
	specks:Emit(if big then 14 else 6)
	if big then
		task.delay(0.7, function()
			smoke.Enabled = false
		end)
	end
	Debris:AddItem(p, 4)
end

local function breath(pos: Vector3, volume: number, speed: number, far: number)
	Net.Event:FireAllClients("Sfx", "MonsterBreath", pos, {
		Volume = volume,
		PlaybackSpeed = speed * (0.96 + math.random() * 0.08),
		RollOffMinDistance = 6,
		RollOffMaxDistance = far,
	})
end

-- Who they go for --------------------------------------------------------------------------------

-- The people out here, standing and alive (the night's say for Minions' preys): tied ones only
-- once someone sent them at them.
local function preys(): { [Model]: BasePart }
	local t = os.clock()
	if t - preyAt < 0.15 then
		return preyCache
	end
	preyAt = t
	local out: { [Model]: BasePart } = {}
	local B = Game and Game.Bystanders
	if B then
		for model, r in B.roots() do
			if model:GetAttribute("BystanderDead") or B.isDead(model) then
				continue
			end
			if model:GetAttribute("Tied") and (marked[model] or 0) < t then
				continue
			end
			out[model] = r
		end
	end
	-- (DEFEND: and whatever's after one of the crew, or fighting one of theirs back.)
	if DEFEND and Game and Game.Minions and Game.Minions.threats then
		for model, r in Game.Minions.threats() do
			out[model] = r
		end
	end
	preyCache = out
	return out
end

-- A bite: as a round from nobody in particular (residents die of it; guards and the police count
-- it as a hit, the way server Career/Residents, Guards and Cops take Bystanders.shot).
local function bite(model: Model, prey: Model, owner: Player)
	local B = Game and Game.Bystanders
	local root = model.PrimaryPart
	local pr = prey.PrimaryPart
	-- A creature (DEFEND): a blow, from the one that bit it (so it's that one it turns on, not a
	-- player). The blow that finishes it is its summoner's kill, as a kill of their own would be.
	local left = if Game and Game.Minions then Game.Minions.healthOf(prey) else nil
	if left ~= nil then
		if DEFEND and root then
			local by = if left <= FIGHT.bite then owner else nil
			Game.Minions.damage(
				prey,
				root.Position,
				FIGHT.bite,
				by,
				{ source = "Summon", attacker = model, flinch = FIGHT.flinch }
			)
			preyAt = -1
		end
		return
	end
	if not B or not root or not pr or B.isDead(prey) then
		return
	end
	local away = Vector3.new(pr.Position.X - root.Position.X, 0, pr.Position.Z - root.Position.Z)
	away = if away.Magnitude > 0.05 then away.Unit else root.CFrame.LookVector
	B.shot(prey, root.Position, nil, away * 14 + Vector3.new(0, 8, 0))
	preyAt = -1 -- (whoever went down is out of the list now)
end

local function feetOf(model: Model): Vector3?
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -10, 0), rayParams)
	return if hit then hit.Position else root.Position - Vector3.new(0, root.Size.Y / 2, 0)
end

local OPTS = {
	preys = preys,
	bite = bite,
	onDismiss = function(model: Model, _by: Player?)
		local at = feetOf(model)
		if at then
			ash(at, false)
			breath(at, 0.4, 0.6, 40)
		end
	end,
	onJump = function(model: Model, from: Vector3, _to: Vector3)
		ash(from - Vector3.new(0, 2.5, 0), false)
		local at = feetOf(model)
		if at then
			ash(at, false)
		end
	end,
}

-- Calling one up -----------------------------------------------------------------------------------

-- Ground a few studs ahead of you to stand one on (feet), or nil: not into a wall, not on water,
-- room to stand.
local function spotAhead(p: Player, look: Vector3): Vector3?
	local r = rootOf(p)
	if not r then
		return nil
	end
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z).Unit
	local filter: { Instance } = {}
	for _, q in Players:GetPlayers() do
		if q.Character then
			table.insert(filter, q.Character)
		end
	end
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(filter, minions)
	end
	rayParams.FilterDescendantsInstances = filter
	for _, dist in { 5, 3.5, 2 } do
		if workspace:Raycast(r.Position, flat * (dist + 1.4), rayParams) then
			continue
		end
		local top = r.Position + flat * dist
		local hit = workspace:Raycast(top + Vector3.new(0, 1, 0), Vector3.new(0, -9, 0), rayParams)
		if not hit or hit.Material == Enum.Material.Water then
			continue
		end
		if workspace:Raycast(hit.Position + Vector3.new(0, 0.2, 0), Vector3.new(0, 4.5, 0), rayParams) then
			continue -- (no headroom)
		end
		return hit.Position
	end
	return nil
end

local function cast(p: Player, look: Vector3, forced: boolean?): boolean
	if not onHeist() then
		if not forced then
			say(p, "Nothing answers.")
		end
		return false
	end
	if
		not alive(p)
		or seated(p)
		or p:GetAttribute("CareerDowned")
		or p:GetAttribute("CareerCuffing")
		or p:GetAttribute("Hidden")
		or p:GetAttribute("Grabbed")
		or p:GetAttribute("Ragdoll")
	then
		return false
	end
	local t = os.clock()
	if not forced and t - (lastCast[p] or -99) < COOLDOWN - 0.05 then
		return false
	end
	local have = count(p) + (pending[p] or 0)
	if have >= MAX then
		if not forced then
			say(p, "Ten is all the book will hold.")
		end
		return false
	end
	if count(nil) + (pending[p] or 0) >= MAX_ALL then
		say(p, "Nothing answers.")
		return false
	end
	-- (Clicked fast, they rise side by side: each still coming up turns the next one aside.)
	local fan = FAN[(pending[p] or 0) % #FAN + 1]
	local feet = spotAhead(p, CFrame.Angles(0, math.rad(fan), 0):VectorToWorldSpace(look))
		or (fan ~= 0 and spotAhead(p, look) or nil)
	if not feet then
		if not forced then
			say(p, "Not here. It needs open ground.")
		end
		return false
	end
	lastCast[p] = t
	pending[p] = (pending[p] or 0) + 1
	ash(feet, true)
	breath(feet, 0.8, 0.45, 70)
	Net.Event:FireAllClients("SfxStart", "spellbook" .. tostring(math.random(1, 1e9)), "CareerSmokeHiss", feet, {
		Volume = 0.3,
		PlaybackSpeed = 0.42,
		RollOffMaxDistance = 50,
		MaxTime = 1.4,
	})
	local mineToken = token
	task.delay(RISE, function()
		pending[p] = math.max(0, (pending[p] or 1) - 1)
		if mineToken ~= token or not alive(p) or not onHeist() or count(p) >= MAX then
			return
		end
		local r = rootOf(p)
		local toward = if r then Vector3.new(r.Position.X, feet.Y, r.Position.Z) else feet + look
		local cf = if (toward - feet).Magnitude > 0.1 then CFrame.lookAt(feet, toward) else CFrame.new(feet)
		local model = Game.Minions.summon(KIND, cf, p, OPTS)
		if model then
			model.Name = "Summoned_" .. p.UserId
		end
	end)
	return true
end

-- Sending them ---------------------------------------------------------------------------------------

local function send(p: Player, target: Model): number
	local n = Game.Minions.commandAll(p, target)
	if n > 0 then
		marked[target] = os.clock() + SEND_MARK
		preyAt = -1
		local r = rootOf(p)
		if r then
			breath(r.Position, 0.35, 0.55, 30) -- (low: a word to them, nothing anyone reads)
		end
	end
	return n
end

local function nearestPerson(p: Player): Model?
	local r = rootOf(p)
	if not r then
		return nil
	end
	local best, bestD = nil, SEND_RANGE
	for model, pr in preys() do
		local dist = (pr.Position - r.Position).Magnitude
		if dist < bestD then
			best, bestD = model, dist
		end
	end
	return best
end

-- Contract ---------------------------------------------------------------------------------------------

local function dismissAll(p: Player?)
	if Game and Game.Minions then
		Game.Minions.dismissAll(p)
	end
	if p then
		pending[p] = nil
	end
end

function SpellBook.init(game_: any, _out: any?, context: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	ctx = context
	local bodies = { "CaveCreep", "CaveCreepPale" }
	local n = 0
	Game.Minions.define(KIND, {
		alias = "CaveCreep", -- (Minion attr: everything that knows a cave creep knows this one)
		build = function(cf: CFrame): Model
			n += 1
			return EnemyRig.build(bodies[n % #bodies + 1], cf)
		end,
		onSpawn = function(m: Model)
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
			end
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 3, -- (the police's and the guards' rounds: three, as any cave creep)
		regen = true, -- (let be 8 s it heals, as any creature out here: server/Regen)
		speed = 15, -- going for someone (at heel: Minions' ALLY walk / trot / run)
		wander = 7,
		sight = 40,
		reach = 4.4,
		damage = 0, -- (never bites a player: Minions.summon)
		biteCooldown = 1.2,
		knock = 0,
		knockback = 0.6,
		stagger = 0.6,
		shriek = 0,
		reward = 0,
		voice = 0.72, -- (deep: lower than Night 1's)
		sounds = { Alert = "N1CaveAlert", Bite = "N1CaveBite", Hit = "N1CaveHit", Die = "N1CaveDie" },
		rewardName = "cave creep",
		agent = { AgentRadius = 1.3, AgentHeight = 6, AgentCanJump = false },
	})
	local items = Game.Items
	if items and items.registerUse then
		items.registerUse(ITEM, function(player: Player, look: Vector3)
			cast(player, look)
		end)
	end
	if items and items.registerProp and items.prop then
		items.registerProp(ITEM, function(character: Model, hand: BasePart, isR6: boolean)
			local grip = if isR6 then CFrame.new(0, -1.05, -0.15) else CFrame.new(0, -0.35, -0.15)
			local _, piece = items.prop(character, ITEM, hand, grip * CFrame.Angles(0, math.rad(90), 0))
			local leather = Color3.fromRGB(46, 30, 24)
			piece("Back", Vector3.new(0.08, 1.15, 0.85), CFrame.new(-0.16, 0, 0), leather, Enum.Material.Leather)
			piece("Front", Vector3.new(0.08, 1.15, 0.85), CFrame.new(0.16, 0, 0), leather, Enum.Material.Leather)
			piece(
				"Spine",
				Vector3.new(0.4, 1.15, 0.08),
				CFrame.new(0, 0, 0.42),
				Color3.fromRGB(36, 24, 20),
				Enum.Material.Leather
			)
			piece(
				"Pages",
				Vector3.new(0.26, 1.07, 0.8),
				CFrame.new(0, 0, -0.02),
				Color3.fromRGB(186, 172, 140),
				Enum.Material.Fabric
			)
			piece(
				"Clasp",
				Vector3.new(0.42, 0.16, 0.06),
				CFrame.new(0, 0, -0.43),
				Color3.fromRGB(122, 98, 58),
				Enum.Material.Metal
			)
			piece(
				"Sigil",
				Vector3.new(0.02, 0.34, 0.34),
				CFrame.new(0.2, 0.12, 0) * CFrame.Angles(math.rad(45), 0, 0),
				Color3.fromRGB(92, 78, 52),
				Enum.Material.Metal
			)
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		dismissAll(p)
		lastCast[p], lastSend[p], lastSaid[p], pending[p], lastPos[p] = nil, nil, nil, nil, nil
	end)
	-- The keeper: out of a heist they all go; so do yours when you're dead or taken far off.
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(function()
				local all = mine(nil)
				if next(all) ~= nil and not onHeist() then
					dismissAll(nil)
					all = {}
				end
				local per: { [Player]: number } = {}
				for model in all do
					local owner = Game.Minions.summonerOf(model)
					if owner then
						per[owner] = (per[owner] or 0) + 1
					end
				end
				for owner in per do
					if not alive(owner) then
						dismissAll(owner)
						per[owner] = nil
					end
				end
				local t = os.clock()
				for _, p in Players:GetPlayers() do
					local r = rootOf(p)
					local was = lastPos[p]
					lastPos[p] = if r then r.Position else nil
					if per[p] and r and was and not seated(p) and (r.Position - was).Magnitude > FAR_JUMP then
						dismissAll(p) -- (cuffed and taken to the cells, or the like: they don't follow)
						per[p] = nil
					end
					local now = per[p] or 0
					if (p:GetAttribute("CareerSummons") or 0) ~= now then
						p:SetAttribute("CareerSummons", if now > 0 then now else nil)
					end
				end
				for model, untilT in marked do
					if untilT < t or not model.Parent then
						marked[model] = nil
					end
				end
			end)
			if not ok then
				warn("[Career/SpellBook] keeper:", err)
			end
		end
	end)
end

function SpellBook.start(_out: any?)
	token += 1
	dismissAll(nil)
	table.clear(marked)
	table.clear(pending)
end

function SpellBook.clear()
	token += 1
	dismissAll(nil)
	table.clear(marked)
	table.clear(pending)
end

function SpellBook.stop()
	SpellBook.clear()
end

function SpellBook.onPlayerDied(player: Player, _pos: any?)
	dismissAll(player)
end

function SpellBook.onPlayerRespawned(player: Player)
	dismissAll(player)
end

-- { career = "Spell", target = Model }: the client's click on someone, the book in hand.
function SpellBook.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "Spell" then
		return nil
	end
	local target = value.target
	local t = os.clock()
	if
		typeof(target) ~= "Instance"
		or not target:IsA("Model")
		or t - (lastSend[player] or -99) < 0.3
		or not onHeist()
		or not alive(player)
		or not Game.Items
		or Game.Items.equipped(player) ~= ITEM
		or not Game.Items.has(player, ITEM)
	then
		return true
	end
	lastSend[player] = t
	local B = Game.Bystanders
	local pr = B and B.roots()[target]
	local r = rootOf(player)
	if not pr or not r or B.isDead(target) or (pr.Position - r.Position).Magnitude > SEND_RANGE then
		return true
	end
	send(player, target)
	return true
end

function SpellBook.debug(d: { [string]: any })
	d.summon = function(player: Player, arg: any): string
		if not onHeist() then
			return "not on a heist (career phase Heist first)"
		end
		local want = math.clamp(math.floor(tonumber(arg) or 1), 1, MAX)
		local r = rootOf(player)
		if not r then
			return "no body"
		end
		local made = 0
		for i = 1, want do
			if count(player) + (pending[player] or 0) >= MAX then
				break
			end
			local a = (i / want) * math.pi * 2
			local look = (r.CFrame * CFrame.Angles(0, a, 0)).LookVector
			if cast(player, look, true) then
				made += 1
			end
		end
		return string.format("%d rising (%d up, max %d)", made, count(player), MAX)
	end
	d.summons = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		if what == "dismiss" then
			return string.format("%d sent back", Game.Minions.dismissAll(nil))
		elseif what == "sic" then
			local who = nearestPerson(player)
			if not who then
				return "nobody near enough"
			end
			return string.format("%d sent at %s", send(player, who), who.Name)
		end
		local lines = {}
		for model, root in mine(nil) do
			table.insert(
				lines,
				string.format(
					"%s  %s  at (%.0f, %.0f, %.0f)",
					model.Name,
					Game.Minions.describe(model) or "?",
					root.Position.X,
					root.Position.Y,
					root.Position.Z
				)
			)
		end
		table.sort(lines)
		-- (DEFEND: what they'd fight right now, wherever it is.)
		local threats = 0
		if DEFEND and Game.Minions.threats then
			for _ in Game.Minions.threats() do
				threats += 1
			end
		end
		local defend = if DEFEND
			then string.format("defend on, %d creatures after someone now", threats)
			else "defend off"
		if #lines == 0 then
			return "none up · " .. defend
		end
		return string.format("%d up · %s:\n%s", #lines, defend, table.concat(lines, "\n"))
	end
	d.spellbook = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		if what == "take" then
			dismissAll(player)
			player:SetAttribute(Shared.toolAttr(GEAR), nil)
			player:SetAttribute(Shared.kitAttr(GEAR), nil)
			return "book taken"
		end
		Game.CareerGear.give(player, GEAR)
		player:SetAttribute(Shared.kitAttr(GEAR), true)
		return "the spell book is yours (brought): equip it on the hotbar"
	end
end

return SpellBook
