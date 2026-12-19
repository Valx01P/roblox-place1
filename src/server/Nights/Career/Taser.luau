-- ModuleScript → Server.Nights.Career.Taser
-- The low tiers' tasers, for Career/CopTiers (its helper, as Tesla and Prism are: not one of
-- Career/init's parts). 2026-12-14, the owner: "level one and two cops should also have tasers
-- that they can switch to at close range to stun you so they can cuff you".
--
-- Who: every officer of tiers 1 and 2 (the patrol, the station's, SWAT: TIER_MAX) carries one on
-- his left hip beside his gun (Career/Armed's second weapon). Tier 3 and up: none ("cops level 3
-- and above dont try and arrest you, they shoot to kill").
-- The switch to it: while the one he's after (wanted or not) is on foot, in his sight and within
-- DRAW studs, his gun goes away and the taser's in both hands; past HOLSTER studs, out of his
-- sight for LOST seconds, or once they're no longer his to take (down, in a seat, gone), it's the
-- gun again. Nobody in a car, the helicopter or any seat, on the scooter, or with a pack or the
-- oxygen's flight switched on is on foot: at those he keeps his gun.
-- The shot: SWAP seconds after it's out, with the taser loaded, he stands and aims WIND_UP
-- seconds: the arc between its contacts crackles louder and higher and a red line from its lens
-- is on them (the tell; client Career/Taser). Then two wires leave it for where they are now.
--   Whether they land is the police's own way of deciding any hit: nothing solid between the
--   taser and their chest (people aren't solid; a pane, a fence or a car is), their chest within
--   REACH studs of it, and one roll of Wounds.hitChance as the patrolman rolls for a round (0.30,
--   ×1.3 this close, ×0.7 at a sprint, ×0.2 through smoke), × SHARE. Every tier rolls the same
--   ("accuracy however doesnt improve among cops").
--   A miss is seen: the wires go past them, fall short at REACH or stop on what was in the way,
--   and lie on the ground a few seconds.
--   Then RELOAD (+ up to RELOAD_JITTER) seconds before he can try again, and no two tasers'
--   wind-ups at one player begin within BETWEEN seconds of each other: with four SWAT officers
--   round you it's still one tell at a time.
-- The stun: STUN seconds limp where they stood (Items.ragdoll: the players' own knocked-flat, so
-- weapons, tools, the bag, a car door and hiding are all out of reach for it), twitching, blue
-- white sparks on them (client Career/Energy's "shock"), their screen flashing and humming (its
-- "stun"). No health lost. No words (the owner: "i dont want that text popup ... or any in
-- general of that style").
--   Then the arrest is Cops' own, by the path it always had: an officer within its CUFF_REACH
--   starts the cuffs. Limp, there's nothing to fight them with (LIMP: Cops' slate.canFight asks
--   Taser.limp), so they close in its CUFF_TIME, as on someone shot down, not the CUFF_FIGHT of
--   the struggle. Nobody of tiers 1 and 2 fires a round at someone who's tased: they're to be
--   cuffed. If no officer gets there in time they get up and can run.
--   It can't chain: for GRACE seconds after a stun ends no taser is fired at that player and
--   none can stun them (an officer close by keeps his out, and still has his hands for the
--   cuffs); a wind-up never starts on someone who's limp, in an officer's cuffs or in
--   something's grip, and one that's begun is called off if the cuffs are on them before the
--   wires leave: the struggle against the cuffs (Space) is never taken away by a taser.
-- Only players are ever aimed at or touched: no officer, resident, creature or car. `career dry
-- on` covers it: a shot that lands is counted and the wires are seen, and nobody's stunned.
-- Nothing's saved; in a town brawl there are no police.
-- POLICE_TASERS (Shared.Nights.Career) false: nobody's given one and none of this runs.
--
--   Taser.ON                          the switch (Shared.Nights.Career's PoliceTasers)
--   Taser.bind(kit)                   CopTiers' helpers (K: Cops' kit; wall, used, fighting, chance)
--   Taser.recruit(o, tac)             an officer as he's spawned: one on his hip, if his tier has them
--   Taser.fight(o, p, r, d, t) -> boolean?   his tick after `p` (CopTiers.fight, before anything his
--                                     gun does): nil, the taser has no say; true, the wind-up took
--                                     his tick; false, it's out (or `p` is tased): no round from
--                                     his gun, and Cops' cuffs and feet go on
--   Taser.stun(p, seconds, from?) -> boolean   limp, with the cues; false: it didn't take
--   Taser.limp(p) -> boolean          tased, and so with nothing to fight the cuffs with
--   Taser.clear()                     a heist's start / end
--   Taser.debug(d)                    career taser [reset | on | off | who | stun [s] | grace |
--                                     draw [s] | holster | fire [studs] [hit|miss]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Defenses = require(ReplicatedStorage.Shared.CareerDefenses)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Armed = require(script.Parent.Armed)

local Taser = {}

-- Tunables ---------------------------------------------------------------------------------------------

local TIER_MAX = 2 -- the highest tier that carries one
local DRAW = 13 -- studs (flat) from the one he's after, on foot and in his sight: the gun away, the taser out
local HOLSTER = 17 -- ...and past this it's the gun again (the gap keeps him from swapping back and forth)
local LOST = 1.2 -- seconds out of his sight before it's put away
local SWAP = 0.6 -- seconds from drawing it to the first wind-up, and from putting it away to his gun's next round
local WIND_UP = 0.8 -- seconds of the tell before the wires leave
local AFTER = 0.3 -- seconds he stands on after the shot
local AGAIN = 1.5 -- seconds from a wind-up he called off (nothing fired) to his next
local REACH = 15 -- studs the wires run, from its mouth to their chest
local SHARE = 1 -- × the patrolman's chance of a round landing (Wounds.hitChance)
local RELOAD = 6 -- seconds from a shot to his next wind-up...
local RELOAD_JITTER = 2 -- ...and up to this many more
local BETWEEN = 1.5 -- seconds between two tasers' wind-ups at the same player, at the least
local STUN = 3 -- seconds limp
local GRACE = 6 -- seconds after a stun ends before a taser can stun, or be fired at, that player again
-- Limp, they've nothing to fight the cuffs with: Cops closes them in its CUFF_TIME (1.2 s), as on
-- someone shot down. false: a tased player still gets the struggle (CUFF_FIGHT, 2.5 s, and Space).
local LIMP = true
local LAPSE = 0.5 -- seconds without a tick of his after them before it's back on his hip by itself
local KNOCK = 3 -- studs/s it pushes them as they drop (a bat's is 30: this is a fall, not a blow)
-- Where it rides, put away: the left hip (LowerTorso), barrel down, grip out the back (Cops'
-- HOLSTER for the pistol, mirrored).
local REST = CFrame.new(-1.0, 0.3, 0.42) * CFrame.Angles(-math.pi / 2, 0, 0)

Taser.ON = Shared.PoliceTasers == true

-- State ----------------------------------------------------------------------------------------------

local T: any = nil -- CopTiers' kit (bind)
local rng = Random.new()
local live = true -- (career taser off: every one stays on its hip, for a count with and without)
local stunned: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any -- os.clock() it ends
local graceUntil: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local lastAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any -- os.clock() of the last wind-up at them
-- The tally (career taser).
local tally = {
	drawn = 0,
	tells = 0,
	off = 0, -- wind-ups called off (he lost them, went down, or it was put away)
	fired = 0,
	landed = 0,
	dry = 0, -- ...of those, counted and not felt (career dry)
	vest = 0, -- ...or stopped by an insulated vest (Shared.CareerDefenses' INSULATED)
	short = 0,
	blocked = 0,
	missed = 0,
	stuns = 0,
	cuffed = 0,
	up = 0, -- stuns that ended with them on their feet and free
	died = 0, -- ...or dead of something else meanwhile
}

-- Helpers ----------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function humanoidOf(p: Player): Humanoid?
	local c = p.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

-- On their own feet, and the police's to take: not in a car, the helicopter or any seat, not on
-- the scooter, no pack or oxygen flight switched on, not hidden, not in a brawl.
local function afoot(p: Player): boolean
	local h = humanoidOf(p)
	return h ~= nil
		and h.Health > 0
		and h.SeatPart == nil
		and p:GetAttribute("Status") == "Alive"
		and p:GetAttribute("CareerScooter") ~= true
		and not Shared.flying(p)
		and Shared.packOn(p) == nil
		and not p:GetAttribute("Hidden")
		and not p:GetAttribute("InCutscene")
		and not p:GetAttribute("Brawl")
end

local function chestOf(p: Player, r: BasePart): Vector3
	local torso = p.Character and p.Character:FindFirstChild("UpperTorso")
	return if torso and torso:IsA("BasePart") then torso.Position else r.Position + Vector3.new(0, 1, 0)
end

-- What's under `at` (past every body): where a wire that falls comes to rest.
local function floorUnder(at: Vector3): Vector3
	return T.wall(at + Vector3.new(0, 0.5, 0), at - Vector3.new(0, 40, 0)) or at
end

-- The stun -----------------------------------------------------------------------------------------------

function Taser.limp(p: Player): boolean
	return LIMP and stunned[p] ~= nil
end

-- Limp for `seconds`, with the cues: the players' own knocked-flat (Items.ragdoll, no words:
-- client UI/Scares' kind "Taser"), the sparks on the body for everyone, the flash and hum on their
-- own screen, the twitch. False: it didn't take (in a seat, hidden, down, flat already, tased or
-- within GRACE of the last one).
function Taser.stun(p: Player, seconds: number, from: Vector3?): boolean
	local K = T and T.K
	local game_ = K and K.game()
	local Items = game_ and game_.Items
	local c = p.Character
	local h = humanoidOf(p)
	local r = K and K.rootOf(p)
	local t = os.clock()
	if
		not Items
		or not c
		or not h
		or not r
		or h.Health <= 0
		or stunned[p]
		or t < (graceUntil[p] or 0)
		or p:GetAttribute("Brawl")
	then
		return false
	end
	local away = if from then flat(r.Position - from) else Vector3.zero
	away = if away.Magnitude > 0.5 then away.Unit * KNOCK else Vector3.zero
	if not Items.ragdoll(p, away + Vector3.new(0, 2, 0), seconds, "", "Taser") then
		return false
	end
	local untilT = t + seconds
	stunned[p] = untilT
	graceUntil[p] = untilT + GRACE
	tally.stuns += 1
	T.used("taser stuns")
	p:SetAttribute("CareerTased", true)
	Net.Event:FireClient(p, "CareerEnergy", "stun", seconds)
	Net.Event:FireAllClients("CareerEnergy", "shock", c, seconds)
	Net.Event:FireClient(p, "CareerTaser", "twitch", seconds)
	-- How it ended: the cuffs (Cops' arrest: DeathCause "Arrested"), on their feet, or dead of
	-- something else meanwhile. The cuffs may still be closing as the stun ends.
	task.spawn(function()
		local how: string? = nil
		while p.Parent and not how do
			task.wait(0.1)
			local now_ = os.clock()
			if now_ >= untilT and stunned[p] == untilT then
				stunned[p] = nil
				p:SetAttribute("CareerTased", nil)
			end
			if p.Character ~= c or h.Health <= 0 or p:GetAttribute("Status") ~= "Alive" then
				how = if p:GetAttribute("DeathCause") == "Arrested" then "cuffed" else "died"
			elseif now_ >= untilT and (not p:GetAttribute("CareerCuffing") or now_ >= untilT + 6) then
				how = "up"
			end
		end
		if stunned[p] == untilT then
			stunned[p] = nil
		end
		if p.Parent then
			p:SetAttribute("CareerTased", nil)
		end
		if how == "cuffed" then
			tally.cuffed += 1
			T.used("taser stuns that ended in cuffs")
		elseif how == "up" then
			tally.up += 1
		else
			tally.died += 1
		end
	end)
	return true
end

-- A shot ---------------------------------------------------------------------------------------------------

-- The insulated vest (2026-12-18, Shared.CareerDefenses' INSULATED: a perk bought at the base
-- computer): its wearer isn't stunned by the wires.
local function insulated(p: Player): boolean
	if not Defenses.INSULATED then
		return false
	end
	local level = p:GetAttribute("Career" .. Defenses.Insulated.Perk)
	return typeof(level) == "number" and level >= 1
end

-- The wires leave: from officer `o`'s taser (or, with none, from `bare`) at `p`. `force` "hit" /
-- "miss": the roll's answer given (debug). Returns how it went: "hit" | "dry" | "vest" | "miss" | "short" |
-- "blocked", and the chance it had.
local function shoot(o: any?, p: Player, bare: Vector3?, force: string?): (string, number)
	local K = T.K
	local r = K.rootOf(p)
	if not r then
		return "nobody", 0
	end
	local chest = chestOf(p, r)
	local from = bare or chest
	if o then
		K.face(o, chest)
		from = K.muzzle(o, chest)
	end
	local off = chest - from
	local dist = off.Magnitude
	local dir = if dist > 0.1 then off.Unit else Vector3.new(0, 0, -1)
	local chance = T.chance(from, p) * SHARE
	tally.fired += 1
	T.used("taser shots")
	local how = "miss"
	local to = chest
	local stop = T.wall(from, from + dir * math.min(dist, REACH))
	if force ~= "hit" and stop then
		how, to = "blocked", stop
	elseif force ~= "hit" and dist > REACH then
		how, to = "short", from + dir * REACH
	elseif force == "hit" or (force ~= "miss" and afoot(p) and rng:NextNumber() < chance) then
		if K.dry() then
			how = "dry" -- (counted, not felt)
		elseif insulated(p) then
			-- (Shared.CareerDefenses' INSULATED: the wires land and do nothing.)
			how = "vest"
			tally.vest += 1
			Net.Event:FireAllClients("Sfx", "CareerThud", chest, { Volume = 0.5, PlaybackSpeed = 1.5 })
		elseif Taser.stun(p, STUN, from) then
			how = "hit"
		end
	end
	local side = dir:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
	if how == "miss" then
		-- (Past them: a couple of studs to one side, on to the end of the wire or the first wall.)
		local wide = chest
			+ side * rng:NextNumber(1.4, 2.6) * (if rng:NextNumber() < 0.5 then -1 else 1)
			+ Vector3.new(0, rng:NextNumber(-1.2, 0.4), 0)
		local past = (wide - from).Unit
		to = T.wall(from, from + past * REACH) or (from + past * REACH)
	end
	local landed = how == "hit" or how == "dry" or how == "vest"
	if landed then
		tally.landed += 1
		T.used("taser shots landed")
		if how == "dry" then
			tally.dry += 1
		end
	elseif how == "short" then
		tally.short += 1
	elseif how == "blocked" then
		tally.blocked += 1
	else
		tally.missed += 1
	end
	-- (Two wires. On them: the clients pin them to the body. Else where each came to rest: on the
	-- ground under where it stopped, or in what stopped it.)
	local ends = { to + side * 0.3, to - side * 0.3 }
	if not landed and how ~= "blocked" then
		ends = { floorUnder(ends[1]), floorUnder(ends[2]) }
	end
	Net.Event:FireAllClients(
		"CareerTaser",
		"shot",
		o and o.model,
		from,
		ends,
		floorUnder(from),
		if landed then p.Character else nil,
		if how == "hit" then STUN else 0.7
	)
	return how, chance
end

local function holster(o: any, own: any, t: number)
	own.out = false
	own.target = nil
	Armed.draw(o.model, nil)
	o.nextShot = math.max(o.nextShot, t + SWAP)
end

local function draw(o: any, own: any, p: Player, t: number)
	own.out = true
	own.outAt = t
	own.target = p
	tally.drawn += 1
	T.used("tasers drawn")
	Armed.draw(o.model, LAPSE)
	Net.Event:FireAllClients("CareerTaser", "draw", o.model)
end

-- The tell, then the shot.
local function windUp(o: any, own: any, p: Player, r: BasePart, t: number)
	local K = T.K
	own.readyAt = t + WIND_UP + RELOAD + rng:NextNumber(0, RELOAD_JITTER)
	lastAt[p] = t
	o.holdUntil = math.max(o.holdUntil, t + WIND_UP + AFTER)
	own.seen = t + WIND_UP + AFTER -- (stood aiming, he has no tick of his own: it's still out after)
	K.stand(o)
	Armed.draw(o.model, WIND_UP + AFTER + LAPSE)
	local chest = chestOf(p, r)
	K.face(o, chest)
	K.muzzle(o, chest)
	tally.tells += 1
	Net.Event:FireAllClients("CareerTaser", "aim", o.model, p.Character, WIND_UP)
	-- (He follows them with it: once more half way through.)
	task.delay(WIND_UP * 0.5, function()
		local now_ = K.rootOf(p)
		if now_ and own.out and T.fighting(o, p) then
			K.face(o, now_.Position)
			K.muzzle(o, chestOf(p, now_))
		end
	end)
	task.delay(WIND_UP, function()
		-- (Called off: he lost them, it was put away, someone else's wires got there first, or an
		-- officer has the cuffs on them by now. Nobody fires into that: the struggle against the
		-- cuffs stays theirs. The cartridge is still in it: he can try again in AGAIN seconds.)
		if
			not own.out
			or not T.fighting(o, p)
			or stunned[p]
			or p:GetAttribute("CareerCuffing")
			or p:GetAttribute("Grabbed")
		then
			tally.off += 1
			own.readyAt = math.min(own.readyAt, K.now() + AGAIN)
			Net.Event:FireAllClients("CareerTaser", "aimEnd", o.model)
			return
		end
		shoot(o, p, nil, nil)
	end)
end

-- An officer's tick after `p` (the header).
function Taser.fight(o: any, p: Player, r: BasePart, d: number, t: number): boolean?
	local own = o.tac and o.tac.taser
	if not own then
		return nil
	end
	if own.out and t - own.seen > LAPSE then
		own.out = false -- (he was off after something else meanwhile: Armed put it back by itself)
	end
	own.seen = t
	local unseen = t - o.lastSeenAt
	local theirs = live and afoot(p) and not p:GetAttribute("CareerDowned")
	if own.out then
		if not theirs or own.target ~= p or d > HOLSTER or unseen > LOST then
			holster(o, own, t)
		end
	elseif theirs and d <= DRAW and unseen < 0.4 then
		draw(o, own, p, t)
	end
	local limp = stunned[p] ~= nil
	if not own.out then
		if limp and theirs then
			-- (Dropped by another officer's taser: his to cuff too, not to shoot.)
			o.nextShot = math.max(o.nextShot, t + SWAP)
			return false
		end
		return nil
	end
	-- It's out and his gun's away: no round leaves that. The cuffs and his feet are Cops' as ever.
	Armed.draw(o.model, LAPSE)
	o.nextShot = math.max(o.nextShot, t + SWAP)
	if
		t < own.readyAt
		or t - own.outAt < SWAP
		or unseen >= 0.4
		or d > DRAW
		or limp
		or o.cuff ~= nil
		or p:GetAttribute("CareerCuffing")
		or p:GetAttribute("Grabbed")
		or t < (graceUntil[p] or 0)
		or t - (lastAt[p] or -math.huge) < BETWEEN
	then
		return false
	end
	windUp(o, own, p, r, t)
	return true
end

-- An officer as he's spawned (CopTiers.recruit): the taser on his hip, if his tier carries them.
function Taser.recruit(o: any, tac: any)
	if not Taser.ON or (tac.tier or 1) > TIER_MAX or not o.model then
		return
	end
	if Armed.equip(o.model, "Taser", { part = "LowerTorso", at = REST }, true) then
		tac.taser = { out = false, outAt = 0, seen = 0, readyAt = 0, target = nil }
	end
end

function Taser.bind(kit: any)
	T = kit
end

function Taser.clear()
	for key in tally do
		(tally :: any)[key] = 0
	end
	table.clear(stunned)
	table.clear(graceUntil)
	table.clear(lastAt)
	live = true
	for _, p in Players:GetPlayers() do
		p:SetAttribute("CareerTased", nil)
	end
end

-- Debug ------------------------------------------------------------------------------------------------

local function carriers(): { any }
	local list = {}
	if T then
		for _, o in T.K.officers do
			if o.tac and o.tac.taser and T.K.canTask(o) then
				table.insert(list, o)
			end
		end
	end
	return list
end

local function nearest(player: Player): (any?, number)
	local r = T.K.rootOf(player)
	local best, bestD = nil, math.huge
	if r then
		for _, o in carriers() do
			local dist = (o.root.Position - r.Position).Magnitude
			if dist < bestD then
				best, bestD = o, dist
			end
		end
	end
	return best, bestD
end

local function tallyText(player: Player?): string
	local list = carriers()
	local out = 0
	for _, o in list do
		if o.tac.taser.out then
			out += 1
		end
	end
	local t = os.clock()
	local you = ""
	if player then
		local s, g = stunned[player], graceUntil[player]
		you = if s
			then string.format(" · you: tased, %.1f s left", math.max(s - t, 0))
			elseif g and g > t then string.format(" · you: no taser can stun you for %.1f s", g - t)
			else " · you: can be tased"
	end
	return string.format(
		"tasers %s · %d officers carry one, %d have it out · drawn %d · tells %d (%d called off) · fired %d: landed %d%s, fell short %d, stopped by something %d, missed %d · stuns %d: ended in cuffs %d, got up %d, died of something else %d%s",
		if not Taser.ON then "OFF (POLICE_TASERS)" elseif live then "on" else "held on their hips (career taser on)",
		#list,
		out,
		tally.drawn,
		tally.tells,
		tally.off,
		tally.fired,
		tally.landed,
		if tally.dry > 0 then string.format(" (%d of them dry: not felt)", tally.dry) else "",
		tally.short,
		tally.blocked,
		tally.missed,
		tally.stuns,
		tally.cuffed,
		tally.up,
		tally.died,
		you
	)
end

-- Night debug (`career taser <sub>`):
--   (nothing)           the tally: who carries one, drawn, tells, fired and how each shot went,
--                       stuns and how each ended; and whether you can be tased now
--   reset               the tally from nought, and your own stun and grace forgotten
--   on | off            off: every taser stays on its hip (they shoot and cuff as before), for a
--                       count with and without in one session; the switch itself is POLICE_TASERS
--   who                 every officer with one: tier, gun, state, how far off, out or away, loaded in
--   stun [s]            the stun alone, on you (STUN seconds)
--   grace               your grace over now (and any stun's count)
--   draw [s]            the nearest officer with one draws it and stands facing you s seconds (8),
--                       wherever he is: to be looked at
--   holster             ...and puts it away
--   fire [studs] [hit|miss]   the nearest officer with one is stood that far in front of you (as he
--                       is, with no number), draws, gives the tell and fires, by the real roll (or
--                       its answer given). With no such officer out: the two wires alone, from
--                       that far in front of you (10)
function Taser.debug(d: { [string]: any })
	d.taser = function(player: Player, arg: any): string
		if not Taser.ON then
			return "POLICE_TASERS is off: nobody carries one"
		elseif not T then
			return "POLICE_TIERS is off: nobody carries one"
		end
		local K = T.K
		local a = string.lower(tostring(arg or ""))
		local n = tonumber(string.match(a, "%-?%d+%.?%d*"))
		local r = K.rootOf(player)
		if a == "" then
			return tallyText(player)
		elseif a == "reset" then
			for key in tally do
				(tally :: any)[key] = 0
			end
			stunned[player], graceUntil[player], lastAt[player] = nil, nil, nil
			return tallyText(player)
		elseif a == "on" or a == "off" then
			live = a == "on"
			return tallyText(player)
		elseif a == "who" then
			local rows = {}
			for _, o in carriers() do
				local own = o.tac.taser
				table.insert(
					rows,
					string.format(
						"tier %d %s %s %.0f studs, %s, loaded %s",
						o.tac.tier or 1,
						o.spec.weapon or o.spec.gun,
						o.state,
						if r then (o.root.Position - r.Position).Magnitude else 0,
						if own.out then "taser out" else "gun",
						if own.readyAt > K.now() then string.format("in %.1f s", own.readyAt - K.now()) else "now"
					)
				)
			end
			return if #rows > 0 then table.concat(rows, " · ") else "no officer with a taser out"
		elseif not r then
			return "no character"
		elseif string.sub(a, 1, 4) == "stun" then
			local secs = math.clamp(n or STUN, 0.5, 20)
			return if Taser.stun(player, secs, nil)
				then string.format("tased %.1f s, then %d s no taser can stun you", secs, GRACE)
				else "it didn't take (tased, within the grace, flat already, in a seat or hidden) · " .. tallyText(
					player
				)
		elseif a == "grace" then
			graceUntil[player], lastAt[player] = nil, nil
			return tallyText(player)
		end
		local o, far = nearest(player)
		local chest = chestOf(player, r)
		if string.sub(a, 1, 4) == "draw" then
			if not o then
				return "no officer with a taser out (career tier 1, and wait for the car)"
			end
			local secs = math.clamp(n or 8, 1, 120)
			o.holdUntil = K.now() + secs
			K.stand(o)
			K.face(o, chest)
			Armed.draw(o.model, secs)
			K.muzzle(o, chest)
			tally.drawn += 1
			Net.Event:FireAllClients("CareerTaser", "draw", o.model)
			return string.format("an officer %.0f studs off has his taser out for %.0f s", far, secs)
		elseif a == "holster" then
			if not o then
				return "no officer with a taser out"
			end
			o.holdUntil = 0
			Armed.draw(o.model, nil)
			return "put away"
		elseif string.sub(a, 1, 4) == "fire" then
			local force = if string.find(a, "hit") then "hit" elseif string.find(a, "miss") then "miss" else nil
			local look = flat(r.CFrame.LookVector)
			look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
			local how, chance
			if o then
				if n then
					local dist = math.clamp(n, 2, 60)
					local spot = K.ground(r.Position + look * dist + Vector3.new(0, 3, 0))
					o.root.CFrame =
						CFrame.lookAt(spot + Vector3.new(0, 3, 0), Vector3.new(r.Position.X, spot.Y + 3, r.Position.Z))
					far = dist
				end
				K.pursue(o, player, r.Position, K.now()) -- (and after it he's after you: the cuffs are Cops')
				o.holdUntil = K.now() + WIND_UP + 1.5
				K.stand(o)
				K.face(o, chest)
				Armed.draw(o.model, WIND_UP + 2)
				K.muzzle(o, chest)
				tally.drawn += 1
				tally.tells += 1
				Net.Event:FireAllClients("CareerTaser", "draw", o.model)
				Net.Event:FireAllClients("CareerTaser", "aim", o.model, player.Character, WIND_UP)
				task.wait(WIND_UP)
				how, chance = shoot(o, player, nil, force)
			else
				far = math.clamp(n or 10, 2, 60)
				task.wait(WIND_UP)
				local now_ = K.rootOf(player) or r
				how, chance = shoot(nil, player, chestOf(player, now_) + look * far, force)
			end
			return string.format(
				"%s from %.0f studs: %s (its chance was %.2f%s) · %s",
				if o then "an officer's taser" else "two wires and no officer",
				far,
				if how == "hit"
					then string.format("landed, tased %d s", STUN)
					elseif how == "dry" then "landed, dry: counted, not felt"
					elseif how == "vest" then "landed on an insulated vest: no stun"
					elseif how == "short" then string.format("fell short (the wires run %d studs)", REACH)
					elseif how == "blocked" then "stopped by something solid"
					else "missed",
				chance,
				if force then ", the roll's answer given: " .. force else "",
				tallyText(player)
			)
		end
		return "career taser [reset | on | off | who | stun [s] | grace | draw [s] | holster | fire [studs] [hit|miss]]"
	end
end

return Taser
