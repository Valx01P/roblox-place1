-- ModuleScript → Server.Nights.Career.Turrets
-- The town brawl's turrets, server side (Shared.BrawlTurrets: the switch BRAWL_TURRETS, every
-- number, the squares and the owner's words; 2026-12-16). Only listed in Career's PARTS while
-- that switch and the brawl itself are on: off, nothing requires it.
--
--   • The drop: a click with one of the four squares in hand (Items.registerUse) puts a turret of
--     that kind Up studs over the fighter's middle, wherever they are: on the ground it hangs
--     overhead, in the air it's left where they were. A spot that's taken or solid gives way to
--     the next free one round it (`spot`). Past Cap a fighter's oldest goes. Dropping one is an
--     attack: the protection you came back with ends (Brawl.attacked).
--   • What a turret is, here: a Model under workspace.BrawlTurrets holding one anchored ball that
--     nothing collides with (Core: the body, what a round strikes) and an ObjectValue (Target:
--     whose body, or which rival turret, it's on). Everything else of it, the look, the head
--     that turns, the fire, is each client's own (client Career/Turrets). Model attributes:
--     Kind, Owner (the UserId; 0 a stand-in's), Aim (the way it faced as it took its target:
--     the clients' heads turn from there), BrawlRival (server/Gun's `owner` finds it as it finds
--     the stand-in); tag BrawlTurret. Its health is server/HpBar's attribute on the model.
--   • One loop for all of them (`step`, a Heartbeat that's only connected while there's a turret
--     or a bolt): every fighter's place and speed once a frame, the bolts flown, bodies that went
--     through one, then each turret's own step every Tick seconds, staggered. A step: look for a
--     target every Scan (the nearest rival on their feet, not protected, in Range and in sight;
--     with none, the nearest rival turret), turn Turn degrees a second toward where a shot must
--     go to meet them, and after Lock seconds fire:
--       Laser   its line within Width of them and nothing between: a burn, hotter the longer
--       Gun     Rate rounds a second, each a point flown at Speed along a line Spread off its aim
--       Plasma  a burst of Bolts such points fanned across its aim; the clients are told its aim
--               and seed and fly the same bolts (Shared.BrawlTurrets.fan)
--       Fire    everyone of its owner's rivals in its cone and in sight burns
--     A flown point strikes whoever of its owner's rivals it passes within Radius of, or stops
--     where a ray found the world at the shot. No instance is made for any shot.
--   • Every hit is Brawl.hurt(victim, amount, owner, "Turret<Kind>"): the one way in, so the
--     roll's window, a protected fighter and a fallen one are respected there, and a kill is the
--     owner's. Brawl lets a turret's fire land whatever has become of its owner (down, or just
--     back and protected), and doesn't take it for them attacking.
--   • What hurts a turret: everything, by Brawl's own lines (Brawl.things, set in init): a round
--     (Gun.cast finds the ball; Brawl.shot), whatever asks Brawl.rivals (the flamethrower, fire
--     on the ground, the Tesla gun, the lance, a swing), a burst or a blast (Brawl.splash,
--     Brawl.blast), another turret, and a rival's body through it at speed (`rams`: a pack, a
--     scooter, a car). Never its owner's own: their rounds pass through it (Gun.cast is told to
--     look past theirs) and their blasts, fire and swings leave it be.
--   • Gone: at no health (a burst the clients draw), when its owner has one too many, when its
--     owner is no fighter any more (left, or the brawl's over), and all of them at the brawl's
--     end (clear, stop, reset, or the loop finding no brawl on).
--   • Taken back (Shared.BrawlTurrets' TURRET_RECALL, 2026-12-17): a fighter's R with one of the
--     squares in hand asks ("Drive" { career = "Turrets", act = "recall", item }) for every one
--     of theirs of that kind to go at once. The server looks only in its own list of that
--     fighter's turrets, and only with the brawl on, them a fighter and able as for a click, and
--     that very square in their hands (`onRequest`, `recall`). Each goes by `retire`, as any
--     other; the clients are told once where they were ("BrawlTurret" "recall"). It's nobody's
--     kill and nothing's scored; with none of that kind out nothing is done or sent.
--
-- Studio: `night career turrets <cmd>`: see Turrets.debug at the foot.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Net)
local TS = require(ReplicatedStorage.Shared.BrawlTurrets)
local Looks = require(ReplicatedStorage.Shared.BrawlTurretLooks)
local HpBar = require(ServerScriptService.Server.HpBar)

local Turrets = {}

local T = TS.T
local KINDS: { [string]: any } = T.Kinds
local AIM_UP = Vector3.new(0, T.Body, 0)
local KEEP = 1.08 -- × Range: how far the one it's on may go before it lets them be
local PROP = 0.2 -- the one in your hand, of a real one's size
-- (The one in your hand is these pieces only: a part on every fighter's body for each.)
local PROP_PIECES = {
	Core = true,
	Belt = true,
	Halo = true,
	Barrel = true,
	Lens = true,
	Shroud = true,
	Drum = true,
	Dish = true,
	Orb = true,
	Nozzle = true,
	Flare = true,
	Tank = true,
}

type Body = {
	who: Instance, -- a fighter's key: the Player, or a stand-in's Model (the debug's: a Part)
	model: Model?,
	root: BasePart,
	pos: Vector3,
	was: Vector3, -- where it was a frame ago
	vel: Vector3,
	drift: Vector3, -- its speed by where it's been (an anchored body has no other)
	at: number,
	stamp: number,
	safe: boolean, -- protected (Brawl's BrawlSafe): nothing's aimed at it, nothing strikes it
	seated: boolean,
	fake: boolean?, -- the debug's: counted, never hurt
}

type Turret = {
	id: number,
	kind: string,
	spec: any,
	weapon: string,
	owner: Instance,
	model: Model,
	core: BasePart,
	value: ObjectValue,
	entry: { who: Instance, model: Model, root: BasePart }, -- as Brawl.rivals lists it
	pos: Vector3,
	hp: number,
	max: number,
	aim: Vector3,
	armAt: number,
	scanAt: number,
	tickAt: number,
	dueAt: number,
	lockAt: number,
	burstAt: number,
	target: Body?,
	mark: Turret?, -- a rival's turret it's on, with no fighter to be on
	heat: number,
	acc: number,
	owed: number, -- a burn's share not yet a whole point (a fighter's health goes down by whole ones)
	burnAt: number,
	ramAt: number,
	dead: boolean,
}

type Bolt = {
	owner: Instance,
	weapon: string,
	pos: Vector3,
	dir: Vector3,
	speed: number,
	left: number,
	damage: number,
	radius: number,
	mark: Turret?,
}

local Game: any = nil
local list: { Turret } = {} -- every turret, the oldest first
local byModel: { [Instance]: Turret } = {}
local owned: { [Instance]: { Turret } } = {} -- a fighter's own, the oldest first...
local ownModels: { [Instance]: { Instance } } = {} -- ...and their models (Brawl.things.own)
local bolts: { Bolt } = {}
local seen: { [Instance]: Body } = {}
local bodies: { Body } = {}
local extras: { Body } = {} -- (the debug's stand-in bodies)
local skip: { Instance } = {} -- what a turret's ray looks past: every body, what they ride
local solid: { Instance } = {} -- ...and what a spot's own check does
local skipAt = 0
local stamp = 0
local serial = 0
local conn: RBXScriptConnection? = nil
local hooked = false
local rng = Random.new()
local dry = false -- (the debug's: every hit counted, none landed)
local stats = { secs = 0, frames = 0, worst = 0, rays = 0, shots = 0, hits = 0, dealt = 0, bursts = 0 }
local tally: { [Instance]: { hits: number, dealt: number } } = {}
local EMPTY: { Instance } = {}

local world = RaycastParams.new()
world.FilterType = Enum.RaycastFilterType.Exclude
world.RespectCanCollide = true
world.IgnoreWater = true
local room = OverlapParams.new()
room.FilterType = Enum.RaycastFilterType.Exclude
room.RespectCanCollide = true
room.MaxParts = 1

-- Helpers --------------------------------------------------------------------------------------------

local function brawl(): any
	local B = Game and Game.Brawl
	return if B and typeof(B.live) == "function" and B.live() == true then B else nil
end

local function sibling(name: string): any
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function folder(): Instance
	local f = workspace:FindFirstChild(T.Folder)
	if not f then
		f = Instance.new("Folder")
		f.Name = T.Folder
		f.Parent = workspace
	end
	return f
end

-- Nothing of the world between `a` and `b` (bodies, what they ride, creatures and fire aside)?
local function sees(a: Vector3, b: Vector3): boolean
	local d = b - a
	if d.Magnitude < 0.5 then
		return true
	end
	stats.rays += 1
	return workspace:Raycast(a, d, world) == nil
end

-- What the rays look past, afresh: every body there is and whatever each is sat in or on.
local function refreshSkip(now: number)
	skipAt = now + 0.5
	table.clear(skip)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, b in bodies do
		local m = b.model
		local h = if m then m:FindFirstChildOfClass("Humanoid") else nil
		local seat = if h then h.SeatPart else nil
		b.seated = seat ~= nil
		if m and not table.find(skip, m) then
			table.insert(skip, m)
		end
		if seat then
			-- (Sat in or on something: the model it's part of, or the whole car that model is in.)
			local ride = seat:FindFirstAncestorOfClass("Model")
			local up = ride
			while up do
				if CollectionService:HasTag(up, "FreeCar") then
					ride = up
					break
				end
				up = up:FindFirstAncestorOfClass("Model")
			end
			table.insert(skip, ride or seat)
		end
	end
	for _, name in { "Minions", "Flames", T.Folder } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	world.FilterDescendantsInstances = skip
	solid = table.clone(skip)
	table.insert(solid, workspace.Terrain) -- (its box is the whole map: a ray asks about the ground instead)
	room.FilterDescendantsInstances = solid
end

local function keyOf(by: any): Instance?
	if typeof(by) == "table" then
		by = by.key -- (one of Brawl's own fighters)
	end
	return if typeof(by) == "Instance" then by else nil
end

-- Is `owner` still a fighter (a player with the brawl's attribute, a stand-in that still stands)?
local function fights(owner: Instance): boolean
	if not owner.Parent then
		return false
	elseif owner:IsA("Player") then
		return owner:GetAttribute(T.Attr) == true
	end
	return true
end

-- Gone ---------------------------------------------------------------------------------------------

-- `t` is no more. `how`: "killed" (the clients' burst), "old" (one too many: a fizzle), nil (quietly).
local function retire(t: Turret, how: string?)
	if t.dead then
		return
	end
	t.dead = true
	byModel[t.model] = nil
	local i = table.find(list, t)
	if i then
		table.remove(list, i)
	end
	local mine = owned[t.owner]
	local j = if mine then table.find(mine, t) else nil
	if mine and j then
		table.remove(mine, j)
		table.remove(ownModels[t.owner], j)
		if #mine == 0 then
			owned[t.owner] = nil
			ownModels[t.owner] = nil
		end
	end
	if how then
		Net.Event:FireAllClients(T.Event, "pop", t.pos, t.kind, how)
	end
	t.model:Destroy()
end

local function stopLoop()
	if conn then
		conn:Disconnect()
		conn = nil
	end
end

-- Every turret and everything in the air, gone (a brawl's end; twice is fine).
function Turrets.clear()
	stopLoop()
	for _, t in table.clone(list) do
		retire(t, nil)
	end
	table.clear(list)
	table.clear(byModel)
	table.clear(owned)
	table.clear(ownModels)
	table.clear(bolts)
	table.clear(seen)
	table.clear(bodies)
	for _, x in extras do
		if x.root.Parent then
			x.root:Destroy()
		end
	end
	table.clear(extras)
	table.clear(tally)
	dry = false
	local f = workspace:FindFirstChild(T.Folder)
	if f then
		f:ClearAllChildren()
	end
end

local function clearOwner(owner: Instance)
	for _, t in table.clone(owned[owner] or {}) do
		retire(t, "old")
	end
	for i = #bolts, 1, -1 do
		if bolts[i].owner == owner then
			table.remove(bolts, i)
		end
	end
end

-- Taken back -----------------------------------------------------------------------------------------

type Recall = {
	by: Instance,
	item: string, -- the square the client said was in their hands
	kind: string?,
	ids: { number }, -- the ones that went, the oldest first
	why: string?, -- why none did
	at: number,
}

local recallAt: { [Player]: number } = {}
local recalls = { asked = 0, done = 0, gone = 0 } -- (the debug's: requests, the ones that took any, turrets taken)
local lastRecall: Recall? = nil

-- Every one of `owner`'s turrets of `kind`, gone at once, by the same end as any other (`retire`):
-- their ids, the oldest first. Only `owner`'s own list is looked in. The clients are told once
-- where they were (a disc of the kind's colour closing on each); with none, nothing is sent.
local function recall(owner: Instance, kind: string): { number }
	local ids: { number } = {}
	local at: { Vector3 } = {}
	for _, t in table.clone(owned[owner] or {}) do
		if t.kind == kind then
			table.insert(ids, t.id)
			table.insert(at, t.pos)
			retire(t, nil)
		end
	end
	if #at > 0 then
		Net.Event:FireAllClients(T.Event, "recall", kind, at)
	end
	return ids
end

local function forget(player: Player)
	clearOwner(player)
	recallAt[player] = nil
	if lastRecall and lastRecall.by == player then
		lastRecall = nil
	end
end

-- What hurts one ---------------------------------------------------------------------------------------

-- `amount` off `t`, `by`'s doing (Brawl.hurt's, by way of Brawl.things; another turret's fire).
-- False when it's `by`'s own, or a rival's ground fire burned it a moment ago.
local function hurt(t: Turret, amount: number, by: any?, weapon: string?): boolean
	if t.dead or not (amount > 0) or keyOf(by) == t.owner then
		return false
	end
	if weapon == "Fire" then
		local now = os.clock()
		if now - t.burnAt < T.BurnGap then
			return false
		end
		t.burnAt = now
	end
	t.hp -= amount
	HpBar.set(t.model, math.max(t.hp, 0), t.max)
	if t.hp <= 0 then
		retire(t, "killed")
	end
	return true
end

-- A turret's own hit: `amount` off a fighter (`body`) or a rival's turret (`mark`). True if it landed.
local function strike(Br: any, owner: Instance, weapon: string, amount: number, body: Body?, mark: Turret?): boolean
	local landed = false
	if body then
		if dry or body.fake then
			local row = tally[body.who] or { hits = 0, dealt = 0 }
			tally[body.who] = row
			row.hits += 1
			row.dealt += amount
			landed = true
		else
			landed = Br.hurt(body.who, amount, owner, weapon) == true
		end
	elseif mark then
		landed = if dry then not mark.dead else hurt(mark, amount, owner, weapon)
	end
	if landed then
		stats.hits += 1
		stats.dealt += amount
	end
	return landed
end

-- Who's out there -----------------------------------------------------------------------------------

local function note(who: Instance, model: Model?, root: BasePart, now: number, fake: boolean?)
	local pos = root.Position
	local b = seen[who]
	if not b then
		b = {
			who = who,
			model = model,
			root = root,
			pos = pos,
			was = pos,
			vel = Vector3.zero,
			drift = Vector3.zero,
			at = now,
			stamp = now,
			safe = false,
			seated = false,
			fake = fake,
		}
		seen[who] = b
	else
		local gap = now - b.at
		if gap > 1e-4 then
			local v = (pos - b.pos) / gap
			if v.Magnitude > T.Warp then
				b.drift = Vector3.zero -- (put somewhere else: no speed to read from it)
				b.was = pos
			else
				b.was = b.pos
				b.drift = b.drift:Lerp(v, 1 - math.exp(-gap / 0.12))
			end
			b.pos = pos
			b.at = now
		end
		b.model, b.root = model, root
	end
	local own = root.AssemblyLinearVelocity
	b.vel = if own.Magnitude > 1 then own else b.drift
	b.safe = who:GetAttribute("BrawlSafe") == true
	b.stamp = now
	table.insert(bodies, b)
end

-- Every fighter on their feet: where, and how fast.
local function sample(Br: any, now: number)
	stamp = now
	table.clear(bodies)
	for _, r in Br.rivals(nil) do
		if not byModel[r.who] then -- (Brawl lists the turrets with the fighters: not here)
			note(r.who, r.model, r.root, now)
		end
	end
	for _, x in extras do
		if x.root.Parent then
			note(x.who, nil, x.root, now, true)
		end
	end
	for who, b in seen do
		if b.stamp ~= now then
			seen[who] = nil
		end
	end
end

-- Aiming ---------------------------------------------------------------------------------------------

local function setTarget(t: Turret, body: Body?, mark: Turret?, now: number)
	if t.target == body and t.mark == mark then
		return
	end
	t.target, t.mark = body, mark
	t.heat = 0
	t.acc = 0
	t.owed = 0
	local on: Instance? = if body then (body.model or body.root) elseif mark then mark.model else nil
	if on then
		t.lockAt = now + (t.spec.Lock or T.Lock)
		t.model:SetAttribute("Aim", t.aim) -- (the way it faces as it takes them: the clients' heads turn from there)
	end
	if t.value.Value ~= on then
		t.value.Value = on
	end
end

-- Where what `t` is on is now and how fast it's going; nil when there's nothing, or no more.
local function quarry(t: Turret): (Vector3?, Vector3?)
	local b = t.target
	if b then
		if seen[b.who] ~= b or b.stamp ~= stamp or b.safe then
			return nil, nil
		end
		return b.pos + AIM_UP, b.vel
	end
	local m = t.mark
	if m and not m.dead then
		return m.pos, Vector3.zero
	end
	return nil, nil
end

-- The nearest rival `t` can see inside its range (the one it's on, while it still can), or with
-- none the nearest rival turret.
local function scan(t: Turret, now: number)
	local range: number = t.spec.Range
	local cur = t.target
	if
		cur
		and seen[cur.who] == cur
		and not cur.safe
		and (cur.pos - t.pos).Magnitude <= range * KEEP
		and sees(t.pos, cur.pos + AIM_UP)
	then
		return
	end
	local near: { { b: Body, d: number } } = {}
	for _, b in bodies do
		if b.who ~= t.owner and not b.safe then
			local d = (b.pos - t.pos).Magnitude
			if d <= range then
				table.insert(near, { b = b, d = d })
			end
		end
	end
	if #near > 1 then
		table.sort(near, function(x, y)
			return x.d < y.d
		end)
	end
	for _, c in near do
		if sees(t.pos, c.b.pos + AIM_UP) then
			setTarget(t, c.b, nil, now)
			return
		end
	end
	local m = t.mark
	if m and not m.dead and not t.target and (m.pos - t.pos).Magnitude <= range * KEEP and sees(t.pos, m.pos) then
		return
	end
	local best: Turret?, bestD = nil, range
	for _, o in list do
		if o.owner ~= t.owner then
			local d = (o.pos - t.pos).Magnitude
			if d <= bestD then
				best, bestD = o, d
			end
		end
	end
	if best and sees(t.pos, best.pos) then
		setTarget(t, nil, best, now)
	else
		setTarget(t, nil, nil, now)
	end
end

-- Firing ---------------------------------------------------------------------------------------------

-- A round or a bolt of `t`'s on its way along `dir`: a point, till it meets someone or the world.
local function fire(t: Turret, dir: Vector3)
	local spec = t.spec
	stats.rays += 1
	stats.shots += 1
	local r = workspace:Raycast(t.pos, dir * spec.Range, world)
	-- (From its middle, not its muzzle: somebody right up against it is in the way too.)
	table.insert(bolts, {
		owner = t.owner,
		weapon = t.weapon,
		pos = t.pos,
		dir = dir,
		speed = spec.Speed,
		left = if r then r.Distance else spec.Range,
		damage = spec.Damage,
		radius = spec.Radius,
		mark = t.mark,
	})
end

-- Everything in the air on by `dt`: whoever of its owner's rivals a point passes is struck.
local function fly(Br: any, dt: number)
	local i = 1
	while i <= #bolts do
		local b = bolts[i]
		local len = math.min(b.speed * dt, b.left)
		local done = false
		for _, body in bodies do
			if
				body.who ~= b.owner
				and not body.safe
				and TS.offLine(body.pos + AIM_UP, b.pos, b.dir, len) <= b.radius
			then
				strike(Br, b.owner, b.weapon, b.damage, body, nil)
				done = true
				break
			end
		end
		local m = b.mark
		if not done and m and not m.dead and TS.offLine(m.pos, b.pos, b.dir, len) <= T.Core / 2 + 0.6 then
			strike(Br, b.owner, b.weapon, b.damage, nil, m)
			done = true
		end
		b.pos += b.dir * len
		b.left -= len
		if done or b.left <= 0.01 then
			bolts[i] = bolts[#bolts]
			bolts[#bolts] = nil
		else
			i += 1
		end
	end
end

-- A rival's body through a turret at speed: broken, or nearly.
local function rams(Br: any, now: number)
	local R = T.Ram
	for _, b in bodies do
		-- (The faster of what it says it's going and what it's seen to be going.)
		local speed = math.max(b.vel.Magnitude, b.drift.Magnitude)
		if speed < R.Speed or b.fake then
			continue
		end
		local way = b.pos - b.was
		local len = way.Magnitude
		local dir = if len > 1e-3 then way / len else b.vel.Unit
		local reach = if b.seated then R.Seated else R.Reach
		for _, t in table.clone(list) do
			if t.owner ~= b.who and now - t.ramAt >= R.Gap and TS.offLine(t.pos, b.was, dir, len) <= reach then
				t.ramAt = now
				local k = math.clamp((speed - R.Speed) / (R.Full - R.Speed), 0, 1)
				Br.hurt(t.model, R.Min + (R.Max - R.Min) * k, b.who, "Ram")
			end
		end
	end
end

-- One turret's step: its look, its turn, its fire.
local function tick(Br: any, t: Turret, now: number)
	local gap = math.min(now - t.tickAt, 0.3)
	t.tickAt = now
	t.dueAt = now + T.Tick
	if now < t.armAt then
		return
	end
	if now >= t.scanAt then
		t.scanAt = now + T.Scan
		scan(t, now)
	end
	local to, vel = quarry(t)
	if not to or not vel then
		if t.target or t.mark then
			setTarget(t, nil, nil, now)
			t.scanAt = now -- (look again at once)
		end
		return
	end
	local spec = t.spec
	local want = TS.lead(spec, t.pos, to, vel)
	local off: number
	t.aim, off = TS.turn(t.aim, want, math.rad(spec.Turn) * gap)
	if now < t.lockAt then
		return
	end
	local open = off <= math.rad(spec.Open)
	local kind = t.kind
	if kind == "Laser" then
		local line = to - t.pos
		if
			line.Magnitude <= spec.Range
			and TS.offLine(to, t.pos, t.aim, spec.Range) <= spec.Width
			and sees(t.pos, to)
		then
			t.heat = math.min(spec.Heat, t.heat + gap)
			t.owed += (spec.Burn[1] + (spec.Burn[2] - spec.Burn[1]) * (t.heat / spec.Heat)) * gap
			local whole = math.floor(t.owed)
			if whole >= 1 then
				t.owed -= whole
				if not strike(Br, t.owner, t.weapon, whole, t.target, t.mark) then
					t.heat = 0 -- (a roll, a fall: the burn starts over)
				end
			end
		else
			t.heat = math.max(0, t.heat - gap * 2)
		end
	elseif kind == "Gun" then
		if open then
			t.acc += spec.Rate * gap
			while t.acc >= 1 do
				t.acc -= 1
				fire(t, TS.spread(rng, t.aim, spec.Spread))
			end
		else
			t.acc = math.min(t.acc, 1)
		end
	elseif kind == "Plasma" then
		if open and now >= t.burstAt then
			t.burstAt = now + spec.Burst
			local seed = rng:NextInteger(1, 2 ^ 30)
			for _, dir in TS.fan(spec, t.aim, seed) do
				fire(t, dir)
			end
			stats.bursts += 1
			Net.Event:FireAllClients(T.Event, "burst", t.model, t.aim, seed)
		end
	elseif kind == "Fire" and open then
		t.owed += spec.Burn * gap
		local whole = math.floor(t.owed)
		if whole < 1 then
			return
		end
		t.owed -= whole
		local cone = math.cos(math.rad(spec.Cone))
		for _, b in bodies do
			if b.who ~= t.owner and not b.safe then
				local line = b.pos + AIM_UP - t.pos
				local d = line.Magnitude
				if d <= spec.Range and (d < 3 or t.aim:Dot(line.Unit) >= cone) and sees(t.pos, b.pos + AIM_UP) then
					strike(Br, t.owner, t.weapon, whole, b, nil)
				end
			end
		end
		local m = t.mark
		if m and not m.dead then
			local line = m.pos - t.pos
			if line.Magnitude <= spec.Range and t.aim:Dot(line.Unit) >= cone then
				strike(Br, t.owner, t.weapon, whole, nil, m)
			end
		end
	end
end

local function step(dt: number)
	local t0 = os.clock()
	local Br = brawl()
	if not Br then
		Turrets.clear() -- (the brawl's over, however it ended)
		return
	end
	sample(Br, t0)
	if t0 >= skipAt then
		refreshSkip(t0)
		for owner in owned do
			if not fights(owner) then
				clearOwner(owner) -- (they left, or they're out of it)
			end
		end
	end
	fly(Br, dt)
	rams(Br, t0)
	for _, t in table.clone(list) do
		if not t.dead and t0 >= t.dueAt then
			tick(Br, t, t0)
		end
	end
	local took = os.clock() - t0
	stats.secs += took
	stats.frames += 1
	stats.worst = math.max(stats.worst, took)
	if #list == 0 and #bolts == 0 and #extras == 0 then
		stopLoop()
	end
end

local function startLoop()
	if not conn then
		conn = RunService.Heartbeat:Connect(step)
	end
end

-- The drop -------------------------------------------------------------------------------------------

local function free(p: Vector3): boolean
	for _, t in list do
		if (t.pos - p).Magnitude < T.Apart then
			return false
		end
	end
	return #workspace:GetPartBoundsInRadius(p, T.Room, room) == 0
end

-- Where a turret dropped by the body at `from` (facing `look`) hangs: overhead, or the nearest
-- free place round that (six about it, then three more above), or under a low roof in front of
-- them and to either side at chest height; nil with none.
local function spot(from: Vector3, look: Vector3?): Vector3?
	local tries = { Vector3.new(0, T.Up, 0) }
	local out = T.Apart + 0.4
	for i = 0, 5 do
		local a = math.rad(i * 60)
		table.insert(tries, Vector3.new(math.cos(a) * out, T.Up, math.sin(a) * out))
	end
	for i = 1, 3 do
		table.insert(tries, Vector3.new(0, T.Up + i * out, 0))
	end
	local flat = if look then Vector3.new(look.X, 0, look.Z) else Vector3.zero
	local fwd = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, -1)
	for _, turn in { 0, 55, -55, 110, -110 } do
		local way = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(fwd)
		table.insert(tries, way * (out + 0.6) + Vector3.new(0, T.Low, 0))
	end
	for _, off in tries do
		local p = from + off
		if free(p) and sees(from, p) then
			return p
		end
	end
	return nil
end

local function build(
	kind: string,
	spec: any,
	owner: Instance,
	at: Vector3,
	aim: Vector3
): (Model, BasePart, ObjectValue)
	local m = Instance.new("Model")
	m.Name = "BrawlTurret"
	local core = Instance.new("Part")
	core.Name = "Core"
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(T.Core, T.Core, T.Core)
	core.Color = spec.Shell
	core.Material = Enum.Material.Metal
	core.Anchored = true
	core.CanCollide = false -- (flown and walked through: a rival's body through it at speed breaks it, `rams`)
	core.CanTouch = false
	core.CastShadow = false
	core.CFrame = CFrame.new(at)
	core.Parent = m
	m.PrimaryPart = core
	local value = Instance.new("ObjectValue")
	value.Name = "Target"
	value.Parent = m
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Owner", if owner:IsA("Player") then owner.UserId else 0)
	m:SetAttribute("Aim", aim) -- (the way it faces first: the clients' heads start there)
	m:SetAttribute(T.Rival, true)
	CollectionService:AddTag(m, T.Tag)
	m.Parent = folder()
	return m, core, value
end

-- A turret of `kind`, `owner`'s (a fighter's key), at `at` (or over `from`, the nearest free
-- place), facing `look`. Nil and why not when there's no brawl, no such kind or no room.
function Turrets.drop(owner: Instance, kind: string, from: Vector3, look: Vector3?, at: Vector3?): (Turret?, string?)
	local spec = KINDS[kind]
	local Br = brawl()
	if not Br then
		return nil, "no brawl on"
	elseif not spec then
		return nil, "no such kind"
	end
	local now = os.clock()
	if not conn then
		sample(Br, now) -- (the first out: who's where, for what its rays look past)
		skipAt = 0
	end
	if now >= skipAt then
		refreshSkip(now)
	end
	local pos = at or spot(from, look)
	if not pos then
		return nil, "no room"
	end
	local mine = owned[owner] or {}
	owned[owner] = mine
	ownModels[owner] = ownModels[owner] or {}
	while #mine >= T.Cap do
		retire(mine[1], "old") -- (one too many: the oldest goes)
		mine = owned[owner] or {}
		owned[owner] = mine
		ownModels[owner] = ownModels[owner] or {}
	end
	local aim = if look and look.Magnitude > 0.5 then look.Unit else Vector3.new(0, 0, -1)
	local model, core, value = build(kind, spec, owner, pos, aim)
	serial += 1
	local t: Turret = {
		id = serial,
		kind = kind,
		spec = spec,
		weapon = TS.weapon(kind),
		owner = owner,
		model = model,
		core = core,
		value = value,
		entry = { who = model, model = model, root = core },
		pos = pos,
		hp = spec.Health,
		max = spec.Health,
		aim = aim,
		armAt = now + T.Arm,
		scanAt = now + T.Arm,
		tickAt = now,
		dueAt = now + T.Arm + (serial % 6) * (T.Tick / 6), -- (staggered: a few of them a frame)
		lockAt = 0,
		burstAt = 0,
		heat = 0,
		acc = 0,
		owed = 0,
		burnAt = 0,
		ramAt = 0,
		dead = false,
	}
	table.insert(list, t)
	byModel[model] = t
	table.insert(mine, t)
	table.insert(ownModels[owner], model)
	startLoop()
	return t, nil
end

-- A click with one of the squares in hand (Items.use: able, alive, not limp, off its cooldown).
local function use(player: Player, kind: string, look: Vector3)
	local Br = brawl()
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if not Br or not root or not root:IsA("BasePart") or player:GetAttribute(T.Attr) ~= true then
		return
	end
	local t = Turrets.drop(player, kind, root.Position, look)
	if not t then
		-- (No room for it here: a dry click, and nothing said.)
		Net.Event:FireClient(player, "Sfx", "GunDry", root, { Volume = 0.35, PlaybackSpeed = 1.3 })
		return
	end
	Br.attacked(player) -- (it's an attack: the protection you came back with is over)
end

-- Pictures and the one in hand ----------------------------------------------------------------------

type Piece = (string, string, Vector3, CFrame, Color3, Enum.Material, Enum.PartType?) -> BasePart?

-- Still copies for the hotbar's squares: client UI/ItemView shows ReplicatedStorage.ItemModels.<id>.
local function publish()
	local stills = ReplicatedStorage:FindFirstChild("ItemModels")
	if not stills then
		stills = Instance.new("Folder")
		stills.Name = "ItemModels"
		stills.Parent = ReplicatedStorage
	end
	for kind, spec in KINDS do
		if stills:FindFirstChild(spec.Item) then
			continue
		end
		local m = Instance.new("Model")
		m.Name = spec.Item
		local piece: Piece = function(_group, name, size, cf, color, material, shape)
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.Color = color
			p.Material = material
			if shape then
				p.Shape = shape
			end
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.CFrame = cf
			p.Parent = m
			if name == "Core" then
				m.PrimaryPart = p
			end
			return p
		end
		Looks.shape(kind, piece)
		m.Parent = stills
	end
end

local function handOf(character: Model): (BasePart?, boolean)
	local h = character:FindFirstChildOfClass("Humanoid")
	local isR6 = h ~= nil and h.RigType == Enum.HumanoidRigType.R6
	local hand = character:FindFirstChild(if isR6 then "Right Arm" else "RightHand")
	return (if hand and hand:IsA("BasePart") then hand else nil), isR6
end

-- A small one of `kind` in a fighter's hand while its square is the one they hold (client/Avatar
-- shows the held thing only). Nobody who isn't in a brawl carries one about unseen.
local function hold(kind: string, character: Model, hand: BasePart, isR6: boolean)
	local spec = KINDS[kind]
	local owner = Players:GetPlayerFromCharacter(character)
	if not owner or owner:GetAttribute(T.Attr) ~= true or character:FindFirstChild("Held" .. spec.Item) then
		return
	end
	-- (In the palm, its barrel down the fingers: the hand's -Y is out past them, its -Z up.)
	local frame = (if isR6 then CFrame.new(0, -1.25, -0.35) else CFrame.new(0, -0.45, -0.3))
		* CFrame.Angles(math.rad(-90), 0, 0)
	local _, part = Game.Items.prop(character, spec.Item, hand, frame)
	Looks.shape(kind, function(_group, name, size, cf, color, material, shape)
		if not PROP_PIECES[name] then
			return nil
		end
		return part(name, size * PROP, CFrame.new(cf.Position * PROP) * cf.Rotation, color, material, shape)
	end)
end

-- The four in `player`'s hand as they become a fighter, and out of it when they stop being one.
local function dress(player: Player)
	local c = player.Character
	if not c then
		return
	end
	if player:GetAttribute(T.Attr) == true then
		local hand, isR6 = handOf(c)
		for _, kind in T.Order do
			if hand then
				local ok, err = pcall(hold, kind, c, hand, isR6)
				if not ok then
					warn("[Career/Turrets] the turret in hand failed:", err)
				end
			end
		end
	else
		for _, kind in T.Order do
			local held = c:FindFirstChild("Held" .. KINDS[kind].Item)
			if held then
				held:Destroy()
			end
		end
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal(T.Attr):Connect(function()
		dress(player)
		if player:GetAttribute(T.Attr) ~= true then
			clearOwner(player)
		end
	end)
end

-- The part's hooks ----------------------------------------------------------------------------------

function Turrets.init(game_: any, _out: any?, _context: any?)
	Game = game_
	if not TS.On or not Game.Brawl then
		return
	end
	-- What Career/Brawl asks of what isn't a fighter but stands in the fight (its `things`).
	Game.Brawl.things = {
		-- `x` (a model a line found), if it's a turret.
		is = function(x: any): Turret?
			return if typeof(x) == "Instance" then byModel[x] else nil
		end,
		-- Every turret that isn't `by`'s: { who, model, root }, as Brawl.rivals lists a fighter.
		list = function(by: any?): { { who: Instance, model: Model, root: BasePart } }
			local key = keyOf(by)
			local out = {}
			for _, t in list do
				if t.owner ~= key then
					table.insert(out, t.entry)
				end
			end
			return out
		end,
		hurt = hurt,
		fires = TS.fires, -- (is that weapon a turret's own fire?)
		-- The models of `owner`'s own (server/Gun.cast: their rounds pass through them).
		own = function(owner: any): { Instance }
			local key = keyOf(owner)
			return (key and ownModels[key]) or EMPTY
		end,
	}
	publish()
	for _, kind in T.Order do
		local item = KINDS[kind].Item
		Game.Items.registerUse(item, function(player: Player, look: Vector3)
			use(player, kind, look)
		end)
		Game.Items.registerProp(item, function(character: Model, hand: BasePart, isR6: boolean)
			hold(kind, character, hand, isR6)
		end)
	end
	if not hooked then
		hooked = true
		for _, p in Players:GetPlayers() do
			watch(p)
		end
		Players.PlayerAdded:Connect(watch)
		Players.PlayerRemoving:Connect(forget)
	end
end

-- The recall's key (client Career/Turrets, TS.Recall): { career = "Turrets", act = "recall", item }.
-- `item` is the square the client says is in their hands. Every turret of that square's kind that
-- is `player`'s goes, and only if the server finds it so too: the brawl on, them a fighter, able
-- as for a click (Items.use's own: up, not limp, hands free) and that square in their hands. A
-- press that fails any of it does nothing and says nothing; so does one with none of that kind out.
-- It's no attack (the protection you came back with stays) and nobody's kill.
function Turrets.onRequest(player: Player, value: any): boolean?
	if not TS.Recall or typeof(value) ~= "table" or value.career ~= "Turrets" then
		return nil
	end
	if value.act ~= "recall" then
		return true
	end
	local now = os.clock()
	local item = value.item
	local kind: string? = if typeof(item) == "string" then TS.KindOf[item] else nil
	local row: Recall = { by = player, item = tostring(item), kind = kind, ids = {}, at = now }
	recalls.asked += 1
	lastRecall = row
	-- (The client keeps its asks T.RecallGap apart: less the network's slack here.)
	if now - (recallAt[player] or -99) < T.RecallGap * 0.6 then
		row.why = "too soon after the last"
		return true
	end
	recallAt[player] = now
	if not brawl() then
		row.why = "no brawl on"
	elseif not fights(player) then
		row.why = "not a fighter"
	elseif not kind then
		row.why = "not a turret's square"
	elseif
		not Game.Items.canAct(player)
		or player:GetAttribute("Ragdoll")
		or player:GetAttribute("CarryingHeavy") == true
	then
		row.why = "not able (down, limp or hands full)"
	elseif Game.Items.equipped(player) ~= item then
		row.why = "that square isn't in their hands"
	else
		row.ids = recall(player, kind)
		if #row.ids == 0 then
			row.why = "none of that kind out"
		else
			recalls.done += 1
			recalls.gone += #row.ids
		end
	end
	return true
end

function Turrets.start(_out: any?)
	Turrets.clear()
end

function Turrets.stop()
	Turrets.clear()
end

function Turrets.reset(_difficulty: any?)
	Turrets.clear()
end

function Turrets.onPlayerLeft(player: Player)
	forget(player)
end

-- Studio ---------------------------------------------------------------------------------------------

local function round(v: Vector3): string
	return string.format("%.0f, %.0f, %.0f", v.X, v.Y, v.Z)
end

local function describe(t: Turret, from: Vector3?): { [string]: any }
	local on = t.value.Value
	return {
		Id = t.id,
		Kind = t.kind,
		Owner = if t.owner:IsA("Player") then t.owner.Name else t.owner:GetAttribute("BrawlName") or t.owner.Name,
		Health = math.floor(t.hp * 10 + 0.5) / 10,
		Max = t.max,
		At = round(t.pos),
		Away = if from then math.floor((t.pos - from).Magnitude + 0.5) else nil,
		On = if on then (on:GetAttribute("BrawlName") or on.Name) else nil,
		Heat = if t.kind == "Laser" then math.floor(t.heat * 100 + 0.5) / 100 else nil,
		HpBar = t.model:GetAttribute("HpBar"),
	}
end

-- Whose `owner` is, for the debug's answers: the one asking is "you".
local function nameOf(owner: Instance, asker: Player?): string
	if owner == asker then
		return "you"
	end
	return if owner:IsA("Player") then owner.Name else owner:GetAttribute("BrawlName") or owner.Name
end

-- What's out: for each fighter with any, how many of each kind and in all (what counts toward Cap).
local function outBy(asker: Player?): { [string]: { [string]: number } }
	local owners = {}
	for owner, mine in owned do
		local row: { [string]: number } = { Total = #mine }
		for _, t in mine do
			row[t.kind] = (row[t.kind] or 0) + 1
		end
		owners[nameOf(owner, asker)] = row
	end
	return owners
end

-- The recall as it stands: how many were asked for, how many took any, the last one, what's out.
local function recallSaid(asker: Player?): { [string]: any }
	local r = lastRecall
	return {
		Recall = TS.Recall,
		Asked = recalls.asked,
		Done = recalls.done,
		Gone = recalls.gone,
		Last = if r
			then {
				By = nameOf(r.by, asker),
				Item = r.item,
				Kind = r.kind,
				Removed = #r.ids,
				Ids = table.concat(r.ids, " "),
				Why = r.why,
				Ago = math.floor((os.clock() - r.at) * 10 + 0.5) / 10,
			}
			else "none yet",
		Out = outBy(asker),
		Count = #list,
		Cap = T.Cap,
	}
end

-- A stretch of sky for one measurement: nobody else's fight reaches it.
local benches: { any } = {}
local benchSlot = 0

-- `kind` against a body `dist` studs off at its nearest, going `speed` studs/s back and forth
-- across its sight on a straight line (0: stood still), `passes` times. Nothing is hurt: what
-- would have landed is counted.
local function bench(player: Player, kind: string, dist: number, speed: number, passes: number): any
	local spec = KINDS[kind]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not spec or not root or not root:IsA("BasePart") then
		return "bench: needs a kind (" .. table.concat(T.Order, ", ") .. ") and a body"
	end
	benchSlot += 1
	local origin = root.Position + Vector3.new((benchSlot % 9 - 4) * 500, 320 + (benchSlot // 9 % 4) * 420, 0)
	local fwd, right = Vector3.new(0, 0, -1), Vector3.new(1, 0, 0)
	local half = if speed > 0 then math.sqrt(math.max(spec.Range ^ 2 - dist ^ 2, 0)) + 15 else 0
	local a = origin + fwd * dist - right * half - AIM_UP
	local part = Instance.new("Part")
	part.Name = "BenchBody"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(3, 3, 3)
	part.Color = Color3.fromRGB(240, 240, 240)
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CFrame = CFrame.new(a)
	part.Parent = folder()
	local body: any = { who = part, root = part }
	table.insert(extras, body)
	local t = Turrets.drop(player, kind, origin, fwd, origin)
	local row: { [string]: any } = { Kind = kind, Dist = dist, Speed = speed, Passes = passes, Done = false }
	table.insert(benches, row)
	if not t then
		row.Error = "no turret"
		return row
	end
	task.spawn(function()
		task.wait(T.Arm + (spec.Lock or T.Lock) + 0.6)
		tally[part] = nil
		local inRange, secs = 0, 0
		local function count(dt: number)
			secs += dt
			if (part.Position + AIM_UP - origin).Magnitude <= spec.Range then
				inRange += dt
			end
		end
		if speed <= 0 then
			local t0 = os.clock()
			while os.clock() - t0 < passes and part.Parent do
				count(RunService.Heartbeat:Wait())
			end
		else
			local way = 1
			for _ = 1, passes do
				local x = -half * way
				while x * way < half and part.Parent do
					local dt = RunService.Heartbeat:Wait()
					x += way * speed * dt
					part.CFrame = CFrame.new(origin + fwd * dist + right * x - AIM_UP)
					count(dt)
				end
				way = -way
			end
		end
		local got = tally[part] or { hits = 0, dealt = 0 }
		row.Secs = math.floor(secs * 100 + 0.5) / 100
		row.InRange = math.floor(inRange * 100 + 0.5) / 100
		row.Hits = got.hits
		row.Dealt = math.floor(got.dealt * 10 + 0.5) / 10
		row.PerPass = if speed > 0 then math.floor(got.dealt / passes * 10 + 0.5) / 10 else nil
		row.PerSecond = if inRange > 0 then math.floor(got.dealt / inRange * 10 + 0.5) / 10 else 0
		row.Done = true
		local i = table.find(extras, body)
		if i then
			table.remove(extras, i)
		end
		tally[part] = nil
		part:Destroy()
		if not t.dead then
			retire(t, nil)
		end
	end)
	return row
end

-- `night career turrets <cmd> [args]` (Studio; a brawl must be on):
--   state                   every turret (kind, owner, health, where, what it's on), the bolts in
--                           the air, the ceiling
--   use <Kind>              that kind's square into your hands and one click of it, by the game's
--                           own Items.use (the drop a player makes)
--   drop <Kind> [standin] [ahead] [up]   one of yours `ahead` studs in front of you and `up` over
--                           your middle (30, 6), or with `standin` the nearest stand-in's there:
--                           a rival's, to be shot at by and to shoot down
--   many <n> [Kind|mix] [mine]   n turrets in the sky round you, shared out between every fighter
--                           (you and the stand-ins), or all yours: past the ceiling a fighter's
--                           oldest go, as in play
--   shoot <Item> [id]       <Item> into your hands and one click of it at the nearest turret that
--                           isn't yours (or turret `id`), by Items.use: a gun's round, a swing
--   hit <Weapon> [id]       Shared.Brawl.Hit's <Weapon> off it, as yours (Brawl.hit)
--   blast <Key> [studs]     Grenades.explode as <Key> (Shared.Brawl.Blast's) `studs` from it, yours
--   ram [speed]             your body carried through it at `speed` studs/s (60), and put back
--   dry on|off              on: every hit is counted and none lands (for measuring: nobody falls)
--   perf                    the loop's own cost since this was last asked: milliseconds a frame
--                           (mean and worst), rays, shots, bursts and hits a second
--   bench <Kind> <studs> <speed> [passes]   that kind against a body `studs` off going `speed`
--                           across its sight, high over you (0: stood still, `passes` seconds):
--                           what would have landed. `bench` alone: every result so far
--   clear                   all of them gone
-- The recall (TS.Recall); these three answer with no brawl on too:
--   out                     what's out, by whose it is and by kind (and in all: what counts toward
--                           the ceiling); the one asking is "you"
--   recall <Kind> [asis]    that kind's square into your hands and the key's own request, as the
--                           client sends it: the server's checks and all (`asis`: what's in your
--                           hands stays there, so it's refused unless that's the square). Answers
--                           as `last`
--   last                    the recall: requests so far (Asked), the ones that took any (Done),
--                           turrets taken (Gone), the last request (whose, the square, the kind,
--                           how many went and their ids, or why none did), and what's out now
function Turrets.debug(d: { [string]: any })
	if not RunService:IsStudio() then
		return
	end
	d.turrets = function(player: Player, arg: any): any
		local words = string.split(tostring(arg or "state"), " ")
		local cmd, a, b, c = string.lower(words[1] or ""), words[2], words[3], words[4]
		local Br = brawl()
		local char = player.Character
		local myRoot = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local from = if myRoot then myRoot.Position else nil
		if not TS.On then
			return "BRAWL_TURRETS is off"
		end
		-- (The recall's: answered with no brawl on too, where that nothing went is the answer.)
		if cmd == "out" then
			return { Out = outBy(player), Count = #list, Cap = T.Cap }
		elseif cmd == "last" then
			return recallSaid(player)
		elseif cmd == "recall" then
			local spec = KINDS[a or ""]
			if not TS.Recall then
				return "TURRET_RECALL is off"
			elseif not spec then
				return "recall: a kind (" .. table.concat(T.Order, ", ") .. ")"
			end
			if b ~= "asis" then
				Game.Items.equip(player, spec.Item)
			end
			Turrets.onRequest(player, { career = "Turrets", act = "recall", item = spec.Item })
			local said = recallSaid(player)
			said.InHand = Game.Items.equipped(player)
			return said
		end
		if not Br then
			return "turrets: no brawl on (night career brawl start)"
		end
		local function standIn(): Instance?
			local best, bestD = nil, math.huge
			for _, m in CollectionService:GetTagged("BrawlStandIn") do
				local r = m:IsA("Model") and m.PrimaryPart
				local gap = if r and from then (r.Position - from).Magnitude else math.huge
				if r and gap <= bestD then
					best, bestD = m, gap
				end
			end
			return best
		end
		-- (The nearest that isn't yours, or the one with that id.)
		local function pick(id: any): Turret?
			local best, bestD = nil, math.huge
			for _, t in list do
				if tonumber(id) then
					if t.id == tonumber(id) then
						return t
					end
				elseif t.owner ~= player then
					local gap = if from then (t.pos - from).Magnitude else 0
					if gap <= bestD then
						best, bestD = t, gap
					end
				end
			end
			return best
		end
		if cmd == "state" then
			local rows = {}
			for _, t in list do
				table.insert(rows, describe(t, from))
			end
			local owners = {}
			for owner, mine in owned do
				owners[if owner:IsA("Player") then owner.Name else owner:GetAttribute("BrawlName") or owner.Name] =
					#mine
			end
			return {
				Turrets = rows,
				Count = #list,
				Owners = owners,
				Bolts = #bolts,
				Cap = T.Cap,
				Dry = dry,
				Loop = conn ~= nil,
			}
		elseif cmd == "use" then
			local spec = KINDS[a or ""]
			if not spec then
				return "use: a kind (" .. table.concat(T.Order, ", ") .. ")"
			end
			local n = #list
			Game.Items.equip(player, spec.Item)
			if Game.Items.equipped(player) ~= spec.Item then
				return "use: " .. spec.Item .. " isn't on you (in your hands: " .. Game.Items.equipped(player) .. ")"
			end
			local head = char and char:FindFirstChild("Head") :: BasePart?
			Game.Items.use(player, if myRoot then myRoot.CFrame.LookVector else Vector3.zAxis, head and head.Position)
			local t = list[#list]
			return { Used = spec.Item, Dropped = #list - n, Turret = if t and #list > n then describe(t, from) else nil }
		elseif cmd == "drop" then
			if not myRoot or not from then
				return "drop: no body"
			end
			local owner: Instance? = player
			local i = 3
			if b == "standin" then
				owner = standIn()
				i = 4
			end
			if not owner then
				return "drop: no stand-in (night career brawl standin)"
			end
			local ahead, up = tonumber(words[i]) or 30, tonumber(words[i + 1]) or 6
			local look = myRoot.CFrame.LookVector
			local at = from + look * ahead + Vector3.new(0, up, 0)
			local t, why = Turrets.drop(owner, a or "", from, if owner == player then look else -look, at)
			return if t then describe(t, from) else "drop: " .. tostring(why)
		elseif cmd == "many" then
			if not from then
				return "many: no body"
			end
			local n = math.clamp(math.floor(tonumber(a) or 10), 1, 80)
			local owners: { Instance } = { player }
			if c ~= "mine" then
				for _, m in CollectionService:GetTagged("BrawlStandIn") do
					table.insert(owners, m)
				end
			end
			local made = 0
			for i = 1, n do
				local kind = if KINDS[b or ""] then b :: string else T.Order[(i - 1) % #T.Order + 1]
				local ring = 28 + ((i - 1) // 12) * 16
				local angle = math.rad((i - 1) * 30 + ((i - 1) // 12) * 15)
				local at = from + Vector3.new(math.cos(angle) * ring, 14 + (i % 4) * 7, math.sin(angle) * ring)
				local owner = owners[(i - 1) % #owners + 1]
				if Turrets.drop(owner, kind, from, (from - at).Unit, at) then
					made += 1
				end
			end
			return string.format("many: %d dropped between %d fighters · %d out now", made, #owners, #list)
		elseif cmd == "shoot" or cmd == "hit" or cmd == "blast" or cmd == "ram" then
			local t = pick(if cmd == "blast" or cmd == "ram" then nil else b)
			if not t then
				return cmd .. ": no turret that isn't yours (turrets drop <Kind> standin)"
			end
			local before = t.hp
			local function after(extra: { [string]: any }): any
				extra.Turret = t.id
				extra.Kind = t.kind
				extra.Before = before
				extra.After = if t.dead then 0 else t.hp
				extra.Gone = t.dead
				return extra
			end
			if cmd == "hit" then
				return after({ Weapon = a, Landed = Br.hit(player, t.model, a or "") })
			elseif cmd == "blast" then
				local G = sibling("Grenades")
				if not G or not a then
					return "blast: needs a key"
				end
				local away = tonumber(b) or 0
				G.explode(t.pos + Vector3.new(away, 0, 0), player, { brawl = a })
				return after({ Key = a, Studs = away })
			elseif cmd == "ram" then
				if not char or not from then
					return "ram: no body"
				end
				local speed = tonumber(a) or 60
				local way = (t.pos - from) * Vector3.new(1, 0, 1)
				way = if way.Magnitude > 0.1 then way.Unit else Vector3.xAxis
				if not myRoot then
					return "ram: no body"
				end
				-- (Held and carried: the speed it's seen going at is the speed it's carried at.)
				local home = char:GetPivot()
				myRoot.Anchored = true
				myRoot.AssemblyLinearVelocity = Vector3.zero
				local x = -25
				while x < 25 do
					local dt = RunService.Heartbeat:Wait()
					x += speed * dt
					char:PivotTo(CFrame.new(t.pos + way * x))
				end
				char:PivotTo(home)
				myRoot.Anchored = false
				return after({ Speed = speed })
			end
			local head = char and char:FindFirstChild("Head") :: BasePart?
			if not char or not head or not myRoot then
				return "shoot: no body"
			end
			local flat = (t.pos - myRoot.Position) * Vector3.new(1, 0, 1)
			if flat.Magnitude > 0.1 then
				char:PivotTo(CFrame.lookAt(myRoot.Position, myRoot.Position + flat.Unit))
			end
			local item = tostring(a or "")
			Game.Items.equip(player, item)
			if Game.Items.equipped(player) ~= item then
				return "shoot: " .. item .. " isn't on you (in your hands: " .. Game.Items.equipped(player) .. ")"
			end
			Game.Items.use(player, (t.pos - head.Position).Unit, head.Position)
			return after({ Used = item, Away = math.floor((t.pos - head.Position).Magnitude * 10) / 10 })
		elseif cmd == "dry" then
			dry = a == "on"
			return "dry " .. (if dry then "on: hits are counted, none lands" else "off")
		elseif cmd == "perf" then
			local firing = 0
			for _, t in list do
				if t.target or t.mark then
					firing += 1
				end
			end
			local frames = math.max(stats.frames, 1)
			local res = {
				Turrets = #list,
				OnSomeone = firing,
				Bolts = #bolts,
				Frames = stats.frames,
				MsAFrame = math.floor(stats.secs / frames * 1e6 + 0.5) / 1000,
				WorstMs = math.floor(stats.worst * 1e6 + 0.5) / 1000,
				RaysAFrame = math.floor(stats.rays / frames * 100 + 0.5) / 100,
				ShotsAFrame = math.floor(stats.shots / frames * 100 + 0.5) / 100,
				Bursts = stats.bursts,
				Hits = stats.hits,
				Dealt = math.floor(stats.dealt + 0.5),
			}
			stats = { secs = 0, frames = 0, worst = 0, rays = 0, shots = 0, hits = 0, dealt = 0, bursts = 0 }
			return res
		elseif cmd == "bench" then
			if not a then
				return benches
			elseif a == "clear" then
				table.clear(benches)
				return "bench: cleared"
			end
			return bench(player, a, tonumber(b) or 60, tonumber(c) or 0, math.clamp(tonumber(words[5]) or 4, 1, 20))
		elseif cmd == "clear" then
			local n = #list
			Turrets.clear()
			return string.format("turrets: %d gone", n)
		end
		return "turrets state|use <Kind>|drop <Kind> [standin] [ahead] [up]|many <n> [Kind|mix] [mine]|shoot <Item> [id]"
			.. "|hit <Weapon> [id]|blast <Key> [studs]|ram [speed]|dry on|off|perf|bench <Kind> <studs> <speed> [passes]|clear"
			.. "|out|recall <Kind> [asis]|last"
	end
end

return Turrets
