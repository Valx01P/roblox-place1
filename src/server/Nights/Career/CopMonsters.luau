-- ModuleScript → Server.Nights.Career.CopMonsters
-- The police shoot at the creatures they see, for Career/Cops (its helper, as Police, CopTiers and
-- Intercept are: not one of Career/init's parts). 2026-12-15, the owner: "also i changed my mind ,
-- if any cops see a monster they should attack it".
--
-- Before this the police and the creatures ignored each other (docs/CAREER.md, 2026-12-11, phase
-- 2d: "Cops and monsters ignore each other"): an officer walked past a grinner as if it weren't
-- there. The one exception was the spell book's summoned creeps (Cops' own "Summoned creeps",
-- 2026-12-14), which he shot at; that rule is as it was, and comes first.
-- Now, each tick of an officer on his feet (Cops' officerTick: a crew out on a call and the
-- station's posted ones alike), after that rule:
--   What    any creature of server/Minions that's in the fight (Minions.healthOf: not a body, not
--           one playing dead), whatever its kind: every kind Career/Creatures fields (creeps,
--           grinners, the hall thing, cultists, gnomes, dogs, the big one and the bigger, what
--           they call, the king and its pack, shades, the walker, the abandoned house's). Not a
--           summoned one (above), not a resident, a guard or a player, and not a kind in SPARE
--           (empty: the place to name one the police should let be).
--   Seen    in front of him within SIGHT studs (Cops' FOV; × his tier's eyes, as for a player), or
--           any way he faces within NEAR, with nothing solid between (Cops' lineClear). SIGHT is
--           the farthest he keeps a player with a light in sight (CHASE_SIGHT × LIT_SIGHT): a
--           creature isn't creeping about, but he sees no further for it than for anyone.
--   Which   the nearest; the one he's on counts as NEARER of its distance, so he doesn't swap
--           between two about as far off.
--   Or a suspect   with someone he's after in sight too (Pursue, seen this half second), it's the
--           nearer of the two, and whichever he's on (a round at the creature in the last STICK
--           seconds, else the suspect) counts as NEARER of its distance. Cuffs he has on someone
--           stay on, and on his way back to the car (Return) he walks on: both only until a
--           creature is within NEAR, which he turns and shoots whatever he was at.
--   How     he stands, faces it, gun up (a taser that's out goes back on his hip: that's for
--           people), and fires one aimed round every gap of his own gun's, PACE at the most (a
--           heavy gun's long gap is its burst's, and he spends no burst, flame, glob, bolt or
--           grenade on a creature: nothing that could catch a player beside it). The round is
--           Cops' own at a creep (fireAtCreep): the same muzzle, tracer, crack and noise, and the
--           chance it has always had there (CREEP_HIT: 0.5 a patrolman, 0.65 the rest, no better
--           with tier). No round of theirs hurts a player or another officer (it only ever lands
--           on the creature it was aimed at).
--   Hurt    a round that lands is DAMAGE off it through Minions.damage, the way a player's round
--           goes (server/Gun), from nobody: the knock, the stagger, its health bar, its death and
--           its body as for any shot. Nobody is credited (no reward, no big one called for a
--           grinner the police killed), nobody is wanted for it, and the creature's own rules say
--           what it does next: none of them has one for an officer, so it doesn't turn on him.
-- He doesn't go after it: he shoots from where he stands, and a police car on the road stops for
-- no creature (its crew are bodies only once it's pulled up). The helicopter's guns are as they were.
-- No words, no cue of its own.
-- COPS_ATTACK_MONSTERS = false: Cops asks nothing of this file and creatures are ignored as before.
--
--   CopMonsters.ON                    the switch, for Cops' hooks
--   CopMonsters.bind(kit)             Cops' own helpers (Cops.init), by name
--   CopMonsters.fight(o, t) -> boolean   an officer's tick; true: he spent it on a creature
--   CopMonsters.clear()               a heist's start / end
--   CopMonsters.debug(d)              career copmonsters [on | off | reset]

local Armed = require(script.Parent.Armed)

local CopMonsters = {}

-- The switch ------------------------------------------------------------------------------------------

-- 2026-12-15: the police shoot at the creatures they see (the header). false: exactly as before it.
local COPS_ATTACK_MONSTERS = true

-- Tunables ---------------------------------------------------------------------------------------------

local N = {
	SIGHT = 35, -- studs in front of him he sees one from (Cops' CHASE_SIGHT 28 × LIT_SIGHT 1.25), × his tier's eyes
	NEAR = 12, -- studs: this close he has it whichever way he faces, and drops what he's at for it (Cops' CREEP_NEAR)
	DAMAGE = 1, -- off it for a round that lands (a bat's blow: what their rounds take off a summoned creep)
	PACE = 1.4, -- seconds between his rounds at the most (his gun's own gap when that's shorter), + its jitter...
	JITTER = 0.5, -- ...up to this
	REACH = 95, -- studs a round that misses flies (a pistol's range), for a gun that has no range of its own
	STICK = 2.5, -- seconds after his last round at a creature that he's still "on" it...
	NEARER = 0.75, -- ...and what he's on counts as this much of its distance against the other
	SCAN = 0.3, -- seconds between his looks round for one
	ROSTER = 0.25, -- seconds the list of creatures in the fight is kept
	LOG = 12, -- deaths remembered (career copmonsters)
	SPARE = {} :: { [string]: boolean }, -- [the model's "Minion" attribute] = true: a kind the police let be
}

CopMonsters.ON = COPS_ATTACK_MONSTERS

-- State ----------------------------------------------------------------------------------------------

local K: any = nil -- Cops' kit (bind)
local live = true -- (career copmonsters off: nobody shoots at one, for a count with and without in one session)
local rng = Random.new()
-- [officer] = the creature he's looking at, when he looks round next, when he last fired at one
local watch: { [any]: { model: Model?, scan: number, firedAt: number } } = setmetatable({}, { __mode = "k" }) :: any
local roster: { { model: Model, root: BasePart } } = {}
local rosterAt = -1
-- [creature] = the first round at it, and how many since (for the time it took: debug)
local shotAt: { [Model]: { t: number, rounds: number, landed: number } } = setmetatable({}, { __mode = "k" }) :: any
local tally = { rounds = 0, landed = 0, kills = 0, byKind = {} :: { [string]: number } }
local log: { string } = {}

-- Helpers ----------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Every creature in the fight: not a summoned one, not a body, not one playing dead.
local function creatures(): { { model: Model, root: BasePart } }
	local t = os.clock()
	if t - rosterAt < N.ROSTER then
		return roster
	end
	rosterAt = t
	table.clear(roster)
	local folder = workspace:FindFirstChild("Minions")
	local game_ = K.game()
	local minions = game_ and game_.Minions
	if not folder or not minions or typeof(minions.healthOf) ~= "function" then
		return roster
	end
	for _, m in folder:GetChildren() do
		local kind = m:GetAttribute("Minion")
		if m:IsA("Model") and typeof(kind) == "string" and not N.SPARE[kind] and m:GetAttribute("Summoned") == nil then
			local r = m.PrimaryPart
			local ok, hp = pcall(minions.healthOf, m)
			if r and ok and typeof(hp) == "number" and hp > 0 then
				table.insert(roster, { model = m, root = r })
			end
		end
	end
	return roster
end

-- The creature he sees that's nearest (`keep`, the one he's on, as NEARER of its distance).
local function inSight(o: any, keep: Model?): Model?
	local eye = (o.head or o.root).Position
	local here = o.root.Position
	local look = flat(o.root.CFrame.LookVector)
	local reach = N.SIGHT * ((o.spec and o.spec.sight) or 1)
	local best, bestScore = nil, math.huge
	for _, c in creatures() do
		local off = c.root.Position - here
		local d = off.Magnitude
		local score = if c.model == keep then d * N.NEARER else d
		if d > reach or score >= bestScore then
			continue
		end
		local f = flat(off)
		if d > N.NEAR and f.Magnitude > 0.5 and look.Magnitude > 0.01 and look.Unit:Dot(f.Unit) < K.FOV then
			continue
		end
		if K.lineClear(eye, c.root.Position) then
			best, bestScore = c.model, score
		end
	end
	return best
end

local function note(text: string)
	table.insert(log, text)
	while #log > N.LOG do
		table.remove(log, 1)
	end
end

-- His round at it, now (Cops' own at a creep), counted.
local function round(o: any, model: Model)
	local kind = tostring(model:GetAttribute("Minion"))
	local s = shotAt[model]
	if not s then
		s = { t = os.clock(), rounds = 0, landed = 0 }
		shotAt[model] = s
	end
	local hit, died = K.shoot(o, model, N.DAMAGE, if o.spec.range > 0 then nil else N.REACH)
	tally.rounds += 1
	s.rounds += 1
	if hit then
		tally.landed += 1
		s.landed += 1
	end
	if died then
		tally.kills += 1
		tally.byKind[kind] = (tally.byKind[kind] or 0) + 1
		note(
			string.format(
				"%s: dead %.1f s after the first round at it, %d rounds, %d landed",
				kind,
				os.clock() - s.t,
				s.rounds,
				s.landed
			)
		)
		shotAt[model] = nil
	end
end

-- Hooks -------------------------------------------------------------------------------------------------

function CopMonsters.bind(kit: any)
	K = kit
end

function CopMonsters.fight(o: any, t: number): boolean
	if not live or not K then
		return false
	end
	local w = watch[o]
	if not w then
		w = { model = nil, scan = 0, firedAt = -100 }
		watch[o] = w
	end
	if t >= w.scan then
		w.scan = t + N.SCAN
		w.model = inSight(o, w.model)
	end
	local model = w.model
	local r = model and model.Parent and model.PrimaryPart
	if not model or not r then
		return false
	end
	local d = (r.Position - o.root.Position).Magnitude
	if d > N.NEAR then
		if o.cuff or o.state == "Return" then
			return false -- (the cuffs stay on, and he's on his way back to the car)
		end
		local p = o.target
		if o.state == "Pursue" and p and t - o.lastSeenAt < 0.5 then
			-- (A suspect in sight too: the nearer of the two, the one he's on as NEARER of its distance.)
			local pr = K.rootOf(p)
			local pd = if pr then (pr.Position - o.root.Position).Magnitude else math.huge
			local on = t - w.firedAt < N.STICK
			if (on and pd < d * N.NEARER) or (not on and d >= pd * N.NEARER) then
				return false
			end
		end
	end
	local own = o.tac and o.tac.taser
	if own and own.out then
		own.out, own.target = false, nil
		Armed.draw(o.model, nil) -- (the taser's for people: back on his hip, his gun for this)
	end
	K.dropCuff(o)
	K.stand(o)
	K.face(o, r.Position)
	o.creepAt = t -- (Cops' arm: his gun stays up a moment after)
	if t >= o.nextShot then
		local spec = o.spec
		o.nextShot = t + math.min(spec.gap, N.PACE) + rng:NextNumber(0, math.min(spec.jitter, N.JITTER))
		o.holdUntil = t + 0.4
		w.firedAt = t
		task.delay(0.3, function()
			local now_ = model.Parent and model.PrimaryPart
			if now_ and o.state ~= "Dead" and o.model.Parent and not K.isDown(o.model) then
				K.face(o, now_.Position)
				round(o, model)
			end
		end)
	end
	return true
end

function CopMonsters.clear()
	table.clear(watch)
	table.clear(roster)
	rosterAt = -1
	table.clear(shotAt)
	table.clear(log)
	tally.rounds, tally.landed, tally.kills = 0, 0, 0
	table.clear(tally.byKind)
	live = true
end

-- Debug ------------------------------------------------------------------------------------------------

-- Night debug (`career copmonsters <sub>`):
--   (nothing)     the switch, the numbers, the creatures in the fight, the officers on one now,
--                 the rounds fired at them, landed, the kills by kind, and the last deaths (how
--                 long each took from the first round at it)
--   on | off      off: no officer shoots at one (as before), for a count with and without in one
--                 session; the switch itself is COPS_ATTACK_MONSTERS
--   reset         the counts start again
function CopMonsters.debug(d: { [string]: any })
	d.copmonsters = function(_player: Player, arg: any): string
		if not CopMonsters.ON then
			return "COPS_ATTACK_MONSTERS is off: the police ignore creatures as they did"
		elseif not K then
			return "not bound (Cops.init hasn't run)"
		end
		local a = string.lower(tostring(arg or ""))
		if a == "on" or a == "off" then
			live = a == "on"
		elseif a == "reset" then
			tally.rounds, tally.landed, tally.kills = 0, 0, 0
			table.clear(tally.byKind)
			table.clear(log)
			table.clear(shotAt)
		end
		rosterAt = -1
		local kinds: { [string]: number } = {}
		local n = 0
		for _, c in creatures() do
			local kind = tostring(c.model:GetAttribute("Minion"))
			kinds[kind] = (kinds[kind] or 0) + 1
			n += 1
		end
		local list = {}
		for kind, count in kinds do
			table.insert(list, string.format("%s %d", kind, count))
		end
		table.sort(list)
		local on = 0
		local t = K.now()
		for _, w in watch do
			if w.model and w.model.Parent and t - w.firedAt < N.STICK then
				on += 1
			end
		end
		local killed = {}
		for kind, count in tally.byKind do
			table.insert(killed, string.format("%s %d", kind, count))
		end
		table.sort(killed)
		return string.format(
			"cops attack monsters %s · they see one %d studs in front (× tier's eyes), %d any way; a round that lands takes %g"
				.. " · creatures in the fight %d%s · officers on one now %d · rounds %d, landed %d%s · killed %d%s%s",
			if live then "on" else "held off (career copmonsters on)",
			N.SIGHT,
			N.NEAR,
			N.DAMAGE,
			n,
			if #list > 0 then " (" .. table.concat(list, ", ") .. ")" else "",
			on,
			tally.rounds,
			tally.landed,
			if tally.rounds > 0 then string.format(" (%.0f%%)", tally.landed * 100 / tally.rounds) else "",
			tally.kills,
			if #killed > 0 then " (" .. table.concat(killed, ", ") .. ")" else "",
			if #log > 0 then "\n" .. table.concat(log, "\n") else ""
		)
	end
end

return CopMonsters
