-- ModuleScript → Server.Nights.Career.CopTiers
-- The police's tiers, for Career/Cops (its helper, as Police and Armed are: not one of Career/init's
-- parts). 2026-12-14, the owner: "swat police all have rifles some have automatic rifles, regular
-- cops only have pistols, some might have a rifle ... they dont deal any damage to each other,
-- their weapons dont hurt each other ... accuracy however doesnt improve among cops, as we dont
-- want players to get killed too fast".
--
-- The response climbs as the crew keeps beating it (Cops' own rule, carried on: `killed`):
--   1  Patrol   a cruiser, two officers. Pistols; PATROL_RIFLE of them carry a rifle instead.
--   2  SWAT     once any officer has died tonight (as before: Cops' strong unit, the armored SUV
--               of four). Every one a rifle; SWAT_AUTO of the four fire theirs in bursts.
-- What a tier changes is its weapons, never its aim: every officer of every tier rolls Wounds'
-- hitChance as a patrolman (HIT: 0.30 a round at someone standing still; SWAT rolled 0.36 before
-- this), and a burst's rounds each roll a share of that (GUNS' `share`), so a gun that fires more
-- lands no more often a second than a pistol does. Measured 2026-12-14, 120 s at 30 studs on
-- someone standing still (career bench): a pistol lands 0.23 rounds a second, a rifle 0.21, an
-- automatic rifle 0.16 (11% of 1.45 rounds a second). A cruiser's two: 0.43 a second; an SUV's
-- four: 0.76 (four rifles at SWAT's old aim work out at 0.95). An officer's own sight still ends at 28
-- studs (16 in a dark yard, Cops' SIGHT): from further off than that nothing is fired at all.
-- No friendly fire: nothing of the police's hurts the police (officers, their cars).
--   Rounds never could: an officer's shot is a roll against the one he's shooting at, and the
--   line it's drawn along looks past every officer, car seat and body (Cops' lineClear).
--   A blast of theirs (Grenades.explode's opts.police) leaves officers standing and is no blast
--   to Cops (CopTiers.blast / ownBlast: no fallback kill, no car hurt, nobody sent to look).
--   Fire of theirs (Flame.patch's opts.police) burns no officer and cooks no car.
-- POLICE_TIERS = false: none of it. Cops asks nothing of this file and the police are as they
-- were on 2026-12-13 (two patrolmen with pistols, then SUVs of four with rifles at Swat's aim).
--
--   CopTiers.ON                         the switch, for Cops' hooks
--   CopTiers.bind(kit)                  Cops' own helpers and state (Cops.init), by name
--   CopTiers.start() · clear()          a heist's start / end
--   CopTiers.crew(vehicle) -> { member }   its crew, outfitted for its tier (member.tier / kind / gun)
--   CopTiers.spec(member?, kind) -> spec   Cops' Spec for that officer (the station's get theirs here)
--   CopTiers.rest(kind, spec) -> { part, at }?   where a gun sits put away, when not Cops' own place
--   CopTiers.recruit(officer) -> tac    his tier's own state (officer.tac)
--   CopTiers.fight(o, p, root, dist, t) -> boolean   his weapon's own way of firing (a burst): true
--                                       when it took his tick; false: Cops' single shot
--   CopTiers.advance(o, p, root, goal, t) -> (goal, pace)   where he heads after `p`, and how fast
--   CopTiers.tally(o, hit) -> boolean   every round an officer fires: counted (the bench), and
--                                       whether it lands (`dry`: counted, never felt)
--   CopTiers.fallen(officer) · lost(vehicle, n)   an officer died / n went up with their car
--   CopTiers.tier() -> number           the tier the next car out is
--   CopTiers.blast(pos, opts?)          a blast of the police's own, harmless to them
--   CopTiers.ownBlast(pos) -> boolean   was the blast just heard at `pos` theirs?
--   CopTiers.debug(d)                   career tier [n] | tierstats [reset] | dry [on|off] | bench [studs|off] | ff [control]

local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)
local Police = require(script.Parent.Police)

local CopTiers = {}

-- The switch ------------------------------------------------------------------------------------------

-- 2026-12-14: the police in tiers (the header). false: exactly as they were before it.
local POLICE_TIERS = true

-- Tunables ---------------------------------------------------------------------------------------------

-- 2026-12-14, the owner: "accuracy however doesnt improve among cops, as we dont want players to
-- get killed too fast". Wounds.hitChance's row for every officer of every tier: the patrolman's
-- (0.30 a round, ×1.3 within 15 studs, ×0.6 past 70, ×0.7 at a sprint, ×0.2 through smoke).
local HIT = "Police"
-- 2026-12-14, the owner: "regular cops only have pistols, some might have a rifle".
local PATROL_HP = 3 -- (as Cops' Patrol: the bat and the axe count it; a round is all he has)
local PATROL_CREW = 2 -- officers a cruiser
local PATROL_RIFLE = 0.25 -- a patrolman's (and a station officer's) chance of a rifle for his pistol
local PATROL_PURSUE = 14 -- studs/s after someone (Cops' PURSUE; a sprint is 20)
local PATROL_HUNT = 12 -- ...going to where they were last seen (Cops' HUNT)
-- 2026-12-14, the owner: "swat police all have rifles some have automatic rifles".
local SWAT_HP = 10 -- (as Cops' Tactical)
local SWAT_CREW = 4 -- officers an SUV
local SWAT_AUTO = 0.5 -- of an SUV's crew fire in bursts (two of the four); the rest a round at a time
local SWAT_PURSUE = 14
local SWAT_HUNT = 12

-- The guns. `gun`: the model in his hands (Career/Armed) and the crack the clients play (client
-- Career/Cops' SHOT). range / gap / jitter as Cops' own two (a round every gap + 0..jitter s).
-- burst: rounds a pull of the trigger, `each` seconds apart; share: × the patrolman's chance, a
-- round (so three rounds at 0.45 land 0.4 of a hit a burst, where one aimed round lands 0.3).
local GUNS: { [string]: any } = {
	Pistol = { gun = "Pistol", damage = 12, range = 95, gap = 1.05, jitter = 0.45 },
	Rifle = { gun = "Rifle", damage = 14, range = 130, gap = 1.2, jitter = 0.5 },
	AK = {
		gun = "Rifle",
		sound = "AK",
		damage = 14,
		range = 130,
		gap = 1.7,
		jitter = 0.6,
		burst = 3,
		each = 0.11,
		share = 0.45,
	},
}

local TIERS: { [number]: any } = {
	{
		name = "Patrol",
		kind = "Patrol",
		crew = PATROL_CREW,
		hp = PATROL_HP,
		pursue = PATROL_PURSUE,
		hunt = PATROL_HUNT,
		downTime = 1.4,
		creeps = "Police", -- (Cops' CREEP_HIT row: what he lands on a summoned creep)
	},
	{
		name = "SWAT",
		kind = "Tactical",
		crew = SWAT_CREW,
		hp = SWAT_HP,
		pursue = SWAT_PURSUE,
		hunt = SWAT_HUNT,
		downTime = 1.8,
		creeps = "Swat",
	},
}
local TIER_OF: { [string]: number } = { Patrol = 1, Station = 1, Tactical = 2 }
-- Where a rifle hangs on a patrolman (no vest under it: closer in than Cops' SLING on the tactical one).
local SLING_SHIRT =
	CFrame.fromMatrix(Vector3.new(0.48, -0.36, -0.7), Vector3.new(0, 0, -1), Vector3.new(0.643, 0.766, 0))

-- State ----------------------------------------------------------------------------------------------

local K: any = nil -- Cops' kit (bind)
local rng = Random.new()
local kills: { number } = { 0, 0 } -- officers dead tonight, by tier
local forced: number? = nil -- (career tier n: the tier held there)
local specs: { [string]: any } = {}
local ownBlasts: { { pos: Vector3, t: number } } = {}
-- The bench (career tierstats): every round the police fire, by gun, and what of it landed.
local bench = { t0 = os.clock(), shots = {} :: { [string]: number }, hits = {} :: { [string]: number }, dry = false }
local pinned: number? = nil -- (career bench: every officer stands where it put him)
local keepAt = 0 -- (...and when it next says the one they're after is still wanted)

CopTiers.ON = POLICE_TIERS

-- The tiers -------------------------------------------------------------------------------------------

-- The tier the next car out is: 1 till an officer's died tonight, then 2 (Cops' `killed`).
function CopTiers.tier(): number
	if forced then
		return forced
	end
	return if K and K.killed() > 0 then 2 else 1
end

local function gunFor(tier: number, i: number, n: number): string
	if tier == 1 then
		return if rng:NextNumber() < PATROL_RIFLE then "Rifle" else "Pistol"
	end
	-- (SWAT_AUTO of them, the first ones out of the doors: never a whole truck of one kind.)
	return if i <= math.floor(n * SWAT_AUTO + 0.5) then "AK" else "Rifle"
end

-- A vehicle's crew, outfitted for its tier (the cruiser's 1, the SUV's 2): Cops' members, with
-- each one's tier, kind (Police's looks and dress) and gun.
function CopTiers.crew(v: any): { any }
	local tier = v.tier or (if v.kind == "SUV" then 2 else 1)
	v.tier = tier
	local T = TIERS[tier] or TIERS[1]
	local looks = Police.looks(T.kind)
	local out = {}
	for i = 1, T.crew do
		table.insert(out, {
			look = looks[rng:NextInteger(1, #looks)],
			hp = T.hp,
			dead = false,
			tier = tier,
			kind = T.kind,
			gun = gunFor(tier, i, T.crew),
		})
	end
	return out
end

-- Cops' Spec for an officer: his tier's body and pace, his gun's numbers, the patrolman's aim. One
-- Cops made itself (the station's posted officers) is given his gun here.
function CopTiers.spec(member: any?, kind: string): any
	local tier = (member and member.tier) or TIER_OF[kind] or 1
	local gun = member and member.gun
	if not gun then
		gun = gunFor(tier, 1, 1)
		if member then
			member.tier, member.gun = tier, gun
		end
	end
	local key = tier .. gun
	local s = specs[key]
	if not s then
		local T, G = TIERS[tier] or TIERS[1], GUNS[gun] or GUNS.Pistol
		s = {
			hp = T.hp,
			gun = G.gun,
			sound = G.sound,
			weapon = gun,
			damage = G.damage,
			range = G.range,
			gap = G.gap,
			jitter = G.jitter,
			burst = G.burst,
			each = G.each,
			share = G.share,
			shooter = HIT,
			creeps = T.creeps,
			downTime = T.downTime,
			pursue = T.pursue,
			hunt = T.hunt,
			tier = tier,
		}
		specs[key] = s
	end
	return s
end

-- Where his gun sits put away, when it isn't where Cops puts that gun: a patrolman's rifle, on his
-- shirt.
function CopTiers.rest(kind: string, spec: any): { part: string, at: CFrame }?
	if spec.gun == "Rifle" and kind ~= "Tactical" then
		return { part = "UpperTorso", at = SLING_SHIRT }
	end
	return nil
end

-- An officer's own tier state (officer.tac), as he's spawned.
function CopTiers.recruit(o: any): any
	return { tier = o.spec.tier or 1 }
end

-- An officer died (Cops' died), n went up with their car (Cops' blowUp): the night's count, by tier.
function CopTiers.fallen(o: any)
	local tier = (o.spec and o.spec.tier) or 1
	kills[tier] = (kills[tier] or 0) + 1
end

function CopTiers.lost(v: any, n: number)
	local tier = v.tier or 1
	kills[tier] = (kills[tier] or 0) + n
end

-- Fighting --------------------------------------------------------------------------------------------

-- Every round an officer fires (Cops' fire): counted, and whether it lands.
function CopTiers.tally(o: any, hit: boolean): boolean
	local key = (o.spec and (o.spec.weapon or o.spec.gun)) or "Pistol"
	bench.shots[key] = (bench.shots[key] or 0) + 1
	if hit then
		bench.hits[key] = (bench.hits[key] or 0) + 1
	end
	return hit and not bench.dry
end

-- His weapon's own way of firing, in Cops' Pursue with `p` in his sights at `d` studs: a burst
-- (the automatic rifle's). True when it took his tick; false for a gun fired a round at a time
-- (Cops' own shot, as ever).
function CopTiers.fight(o: any, p: Player, r: BasePart, d: number, t: number): boolean
	local spec = o.spec
	if pinned then
		-- (The bench: he has them in sight from where it stood him, lit or not, however far. An
		-- officer's own sight ends at 28 studs, 16 in a dark yard: Cops' SIGHT and CHASE_SIGHT.)
		o.lastSeenAt, o.lastSeenPos = t, r.Position
		if t >= keepAt then
			keepAt = t + 1
			K.want(p, r.Position) -- (and they stay wanted: nobody wraps up and drives off mid-count)
		end
	end
	local n = spec.burst
	if not n then
		return false
	end
	if
		not K.wanted[p]
		or p:GetAttribute("CareerDowned")
		or d <= 5
		or d >= spec.range
		or t < o.nextShot
		or t - o.lastSeenAt >= 0.4
	then
		return false
	end
	o.nextShot = t + spec.gap + rng:NextNumber(0, spec.jitter)
	o.holdUntil = t + 0.4 + (n - 1) * spec.each
	K.stand(o)
	K.face(o, r.Position)
	task.delay(0.3, function()
		for i = 1, n do
			if o.state ~= "Pursue" or o.target ~= p or not o.model.Parent or Bystanders.isDown(o.model) then
				return
			end
			local now_ = K.rootOf(p)
			if now_ then
				K.face(o, now_.Position)
			end
			K.fire(o, p)
			if i < n then
				task.wait(spec.each)
			end
		end
	end)
	return true
end

-- Where he heads after `p` and how fast: Cops' own goal at his tier's pace (the bench: nowhere).
function CopTiers.advance(o: any, _p: Player, _r: BasePart, goal: Vector3, _t: number): (Vector3, number)
	if pinned then
		return o.root.Position, 0
	end
	return goal, o.spec.pursue
end

-- Their own blasts -------------------------------------------------------------------------------------

-- Was the blast just heard at `pos` the police's own (CopTiers.blast)? Then it's no blast to Cops:
-- no officer knocked down or killed by it, no police car hurt, nobody sent to look.
function CopTiers.ownBlast(pos: Vector3): boolean
	local t = os.clock()
	for i = #ownBlasts, 1, -1 do
		local b = ownBlasts[i]
		if t - b.t > 2 then
			table.remove(ownBlasts, i)
		elseif (b.pos - pos).Magnitude < 1 then
			return true
		end
	end
	return false
end

-- A blast of the police's own at `pos` (their grenades): Grenades.explode with opts.police, noted
-- here first so Cops knows it for theirs when it hears it.
function CopTiers.blast(pos: Vector3, opts: { [string]: any }?)
	local G = K and K.sibling("Grenades")
	if not G or typeof(G.explode) ~= "function" then
		return
	end
	table.insert(ownBlasts, { pos = pos, t = os.clock() })
	local o = if opts then table.clone(opts) else {}
	o.police = true
	local ok, err = pcall(G.explode, pos, nil, o)
	if not ok then
		warn("[CopTiers] a police blast failed: " .. tostring(err))
	end
end

-- A heist ---------------------------------------------------------------------------------------------

function CopTiers.bind(kit: any)
	K = kit
end

function CopTiers.clear()
	table.clear(kills)
	kills[1], kills[2] = 0, 0
	forced = nil
	pinned = nil
	table.clear(ownBlasts)
	table.clear(bench.shots)
	table.clear(bench.hits)
	bench.t0, bench.dry = os.clock(), false
end

function CopTiers.start()
	CopTiers.clear()
end

-- Debug -----------------------------------------------------------------------------------------------

local function benchText(): string
	local secs = math.max(os.clock() - bench.t0, 0.001)
	local rows = {}
	local shots, hits = 0, 0
	for gun, n in bench.shots do
		local h = bench.hits[gun] or 0
		shots += n
		hits += h
		table.insert(
			rows,
			string.format("%s %d fired, %d landed (%.0f%%)", gun, n, h, if n > 0 then h * 100 / n else 0)
		)
	end
	table.sort(rows)
	return string.format(
		"%.0f s%s · %d rounds, %d landed: %.2f rounds landed a second · %s",
		secs,
		if bench.dry then " (dry: counted, not felt)" else "",
		shots,
		hits,
		hits / secs,
		if #rows > 0 then table.concat(rows, " · ") else "nothing fired"
	)
end

local function officersOut(): { any }
	local list = {}
	for _, o in K.officers do
		if K.canTask(o) then
			table.insert(list, o)
		end
	end
	return list
end

-- Night debug (`career <sub>`), added to Cops' own:
--   tier [n]            the tier now, the night's dead by tier; n: the response held at tier n, and a
--                       unit of it sent to hunt you
--   tierstats [reset]   the bench: rounds fired and landed by gun since the last reset
--   dry [on|off]        rounds are rolled and counted but never felt (to stand in front of them)
--   bench [studs|off]   every officer out on an arc that far in front of you (30), stood there and
--                       after you with you in sight (their own sight ends at 28 studs, 16 in a dark
--                       yard), dry, the count reset: what they land a second from there. With
--                       nobody out yet: whoever comes stands where he first sees you (no cuffs)
--   ff [control]        no friendly fire: a police blast at every officer's feet and every police
--                       car, police fire under each for 3 s, and what it cost them (nothing).
--                       control: the same blast as nobody's, which does hurt them
function CopTiers.debug(d: { [string]: any })
	if not POLICE_TIERS then
		return
	end
	d.tier = function(player: Player, arg: any): string
		local n = tonumber(arg)
		local said = ""
		if n then
			n = math.clamp(math.floor(n), 1, #TIERS)
			forced = n
			K.setKilled(if n >= 2 then math.max(K.killed(), 1) else 0)
			local r = K.rootOf(player) or (player.Character and player.Character.PrimaryPart)
			if not r then
				return "no character"
			end
			K.want(player, r.Position)
			said = if K.dispatch(r.Position, "swat")
				then string.format("a tier %d unit's on its way · ", n)
				else "nothing left to send · "
		end
		local T = TIERS[CopTiers.tier()]
		local dead = {}
		for i, k in kills do
			table.insert(dead, string.format("tier %d: %d", i, k))
		end
		local out = {}
		for _, o in officersOut() do
			table.insert(out, string.format("%s %s hp%g", o.kind, o.spec.weapon or o.spec.gun, o.hp))
		end
		return string.format(
			"%stier %d (%s)%s · officers dead tonight %d (%s) · out: %s",
			said,
			CopTiers.tier(),
			T.name,
			if forced then ", held there" else "",
			K.killed(),
			table.concat(dead, ", "),
			if #out > 0 then table.concat(out, ", ") else "nobody"
		)
	end
	d.tierstats = function(_player: Player, arg: any): string
		if string.lower(tostring(arg or "")) == "reset" then
			table.clear(bench.shots)
			table.clear(bench.hits)
			bench.t0 = os.clock()
		end
		return benchText()
	end
	d.dry = function(_player: Player, arg: any): string
		local a = string.lower(tostring(arg or ""))
		bench.dry = if a == "" then not bench.dry else not (a == "off" or a == "no" or a == "0")
		return "police rounds are " .. (if bench.dry then "counted, not felt" else "live")
	end
	d.bench = function(player: Player, arg: any): string
		local a = string.lower(tostring(arg or ""))
		if a == "off" then
			pinned = nil
			return "officers move again · " .. benchText()
		end
		local r = K.rootOf(player)
		if not r then
			return "no character"
		end
		local dist = math.clamp(tonumber(a) or 30, 8, 120)
		local list = {}
		for _, o in officersOut() do
			if not o.post and not Bystanders.isDown(o.model) then
				table.insert(list, o)
			end
		end
		if #list == 0 then
			-- (Set before they arrive: nobody walks up and cuffs whoever is standing there to be shot at.)
			pinned = dist
			bench.dry = true
			return "no officer out yet: whoever comes stands where he first sees you, dry · career bench again to place them"
		end
		local t = K.now()
		local look = r.CFrame.LookVector
		local ahead = Vector3.new(look.X, 0, look.Z)
		ahead = if ahead.Magnitude > 0.01 then ahead.Unit else Vector3.new(0, 0, -1)
		local base = math.atan2(ahead.X, ahead.Z)
		K.want(player, r.Position)
		for i, o in list do
			-- (An arc across the front of them, 9 degrees apart: every one a clear line.)
			local a_ = base + math.rad(9) * (i - (#list + 1) / 2)
			local spot = K.ground(r.Position + Vector3.new(math.sin(a_), 0, math.cos(a_)) * dist + Vector3.new(0, 3, 0))
			o.root.CFrame =
				CFrame.lookAt(spot + Vector3.new(0, 3, 0), Vector3.new(r.Position.X, spot.Y + 3, r.Position.Z))
			o.holdUntil, o.nextShot = 0, t + rng:NextNumber(0.3, 1.2)
			K.pursue(o, player, r.Position, t)
		end
		pinned = dist
		bench.dry = true
		table.clear(bench.shots)
		table.clear(bench.hits)
		bench.t0 = os.clock()
		return string.format(
			"%d officers stood %d studs in front of you, after you, dry · career tierstats for the count, career bench off to let them go",
			#list,
			dist
		)
	end
	d.ff = function(_player: Player, arg: any): string
		local control = string.lower(tostring(arg or "")) == "control"
		local list = officersOut()
		local cars = K.cars()
		if #list == 0 and #cars == 0 then
			return "no officer and no police car out (career tier 2, and wait for the car)"
		end
		local hp, carHp = 0, 0
		for _, o in list do
			hp += o.hp
		end
		for _, c in cars do
			carHp += c.hp()
		end
		local G = K.sibling("Grenades")
		local F = K.flame()
		for _, o in list do
			local at = o.root.Position - Vector3.new(0, 2.5, 0)
			if control then
				pcall(G.explode, at, nil)
			else
				CopTiers.blast(at)
				if F then
					pcall(F.patch, at, nil, { life = 3, hurt = true, police = true })
				end
			end
		end
		for _, c in cars do
			local at = c.at()
			if control then
				pcall(G.explode, at, nil)
			else
				CopTiers.blast(at)
				if F then
					pcall(F.patch, at, nil, { life = 3, hurt = true, police = true })
				end
			end
		end
		task.wait(4) -- (the fallback's beat, a fire patch's ticks, a car's cooking)
		local hpAfter, carAfter, down, dead = 0, 0, 0, 0
		for _, o in list do
			hpAfter += math.max(o.hp, 0)
			if o.state == "Dead" then
				dead += 1
			elseif o.model.Parent and Bystanders.isDown(o.model) then
				down += 1
			end
		end
		for _, c in cars do
			carAfter += c.hp()
		end
		return string.format(
			"%s: %d officers and %d police cars each took a blast%s · officers' hp %g → %g (%d dead, %d knocked down) · cars' hp %g → %g",
			if control then "CONTROL, a blast that's nobody's" else "the police's own",
			#list,
			#cars,
			if control then "" else " and 3 s of fire",
			hp,
			hpAfter,
			dead,
			down,
			carHp,
			carAfter
		)
	end
end

return CopTiers
