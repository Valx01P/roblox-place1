-- ModuleScript → Server.Nights.Career.Launchers
-- The Prism unit's launchers, for Career/CopTiers (its helper, as Tesla, Helicopter and Prism are:
-- not one of Career/init's parts). An officer more in a tier 5 unit, by chance, who fights from
-- far off with one heavy weapon.
--
-- The rocket launcher (PRISM_ROCKET). 2026-12-14, the owner: "level 5 cops may also have one person
-- with a rocket launcher, this one tries to stay far away and aim carefully".
--   Who   ROCKET_CHANCE of a tier 5 unit has one, never two: a sixth officer, in the unit's plate,
--         with its field, its suit and its way with the downed (he's a Prism officer in all else).
--   Far   he keeps ROCKET_HOLD studs off whoever they're after and stands there: he doesn't go
--         round them as the rest do. Closer to him than ROCKET_GIVE less than that, he backs off
--         (ROCKET_RETREAT studs a second: slower than a sprint, so he can be run down), away from
--         them or off to a side when there's a wall behind him. With no line to them from where he
--         stands he steps round them a little at a time till he has one; and while he can't see
--         them at all (a dark yard: an officer's eyes reach less there) his hold closes, as far as
--         ROCKET_CLOSE, and opens again once he can. His launcher's sight is ROCKET_SIGHT times an
--         officer's own.
--   Aim   with them in his sight between ROCKET_MIN and ROCKET_RANGE studs off he stops, shoulders
--         it and aims ROCKET_AIM seconds: a red line from its sight to your chest, a red glint on
--         you, its lens brightening and a tone that rises the whole time (the tell: no words). Out
--         of his sight ROCKET_LOSE seconds in that time, or inside ROCKET_MIN, and he calls it off.
--   The rocket   leaves when the aim's done, for where you stand then (ROCKET_LEAD seconds on at
--         the speed you're making: none): a thing in the air at ROCKET_SPEED studs a second (Prism's
--         launch: stepped by the server, drawn by the clients with its motor lit and its smoke
--         behind it) that goes off on the first wall, the ground, or the first player it passes
--         within ROCKET_TOUCH studs of. Moving on once he's fired is the way out of it.
--   The blast   CopTiers.blast: a police blast (hurts no officer, no police car, calls nobody),
--         ROCKET_SHARE of your max health at its middle falling to nothing ROCKET_SCALE × 12 studs
--         out, less through a wall and in a car, as every blast (Grenades.explode). A player's own
--         grenade takes 0.7 at its middle; this takes less: it never kills from full health.
--   Then ROCKET_RELOAD (+ up to ROCKET_JITTER) seconds before he aims again.
-- PRISM_ROCKET = false: no unit ever has one.
--
--   Launchers.GUNS                    its guns' rows for CopTiers' GUNS (kind "rocket")
--   Launchers.seats(truck) -> { seat }   the seats more a tier 5 crew gets (CopTiers.crew)
--   Launchers.recruit(tac, member)    an officer's own state, into his tac (CopTiers.recruit)
--   Launchers.bind(kit)               CopTiers' helpers (as Prism's, and blast)
--   Launchers.fight(o, p, r, d, t) -> boolean   his whole tick with his weapon (CopTiers.fight)
--   Launchers.advance(o, p, r, goal, t) -> (goal, pace)   where he stands (CopTiers.advance)
--   Launchers.clear()                 a heist's end
--   Launchers.debug(d)                career rocket [on | off | chance | fire]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Prism = require(script.Parent.Prism)

local Launchers = {}

-- Tunables ---------------------------------------------------------------------------------------------

local PRISM_ROCKET = true -- false: no unit ever has a rocket officer
local ROCKET_CHANCE = 0.5 -- of a tier 5 unit having one (never two)
local ROCKET_SIGHT = 3 -- × an officer's own sight (72 studs lit, 47 in a dark yard): his launcher's
local ROCKET_HOLD = 60 -- studs off them he stands
local ROCKET_GIVE = 15 -- studs nearer than his hold before he backs off
local ROCKET_SLACK = 10 -- ...and further than it before he comes in
local ROCKET_CLOSE = 30 -- studs his hold closes to while he can't see them
local ROCKET_IN = 4 -- studs a second it closes
local ROCKET_OUT = 6 -- ...and opens again once he can
local ROCKET_RETREAT = 18 -- studs/s backing off (a sprint is 20: he can be run down)
local ROCKET_STEP = 28 -- degrees round them a step for a clear line takes him
local ROCKET_MIN = 22 -- studs: nearer than this he won't fire it
local ROCKET_RANGE = 90 -- ...nor from further
local ROCKET_AIM = 2.2 -- seconds he aims, the line on you
local ROCKET_LOSE = 0.7 -- seconds out of his sight in that time that call it off
local ROCKET_RETRY = 2 -- seconds after one called off before he aims again
local ROCKET_RELOAD = 9 -- seconds after one fired before he aims again...
local ROCKET_JITTER = 3 -- ...and up to this many more
local ROCKET_SPEED = 55 -- studs a second (60 studs off: 1.1 s in the air: a walk of 12 studs a second is 13 studs on by then)
local ROCKET_LIFE = 2.4 -- seconds in the air at the most (132 studs)
local ROCKET_LEAD = 0 -- seconds of your own speed it's aimed ahead of you (none: it goes for where you stand as it leaves)
local ROCKET_TOUCH = 3 -- studs from its path that it's met someone
local ROCKET_SHARE = 0.6 -- of a player's max health at the blast's middle (a player's grenade: 0.7; a police one: 0.35)
local ROCKET_SCALE = 1.25 -- × a grenade's reach: 15 studs to a player

Launchers.GUNS = {
	Rocket = {
		kind = "rocket",
		gun = "Rocket",
		damage = 0,
		range = 0, -- (no rounds: Cops' own shot never fires)
		reach = ROCKET_RANGE,
		gap = ROCKET_RELOAD,
		jitter = ROCKET_JITTER,
		sight = ROCKET_SIGHT,
	},
}

-- State ----------------------------------------------------------------------------------------------

local T: any = nil -- CopTiers' kit (bind)
local rng = Random.new()
local force: { [string]: boolean } = {} -- (career rocket on | off: every unit to come has one, or none)
local lastEnd: string? = nil -- (career rocket: where the last one went off)

-- Helpers ----------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function turned(v: Vector3, deg: number): Vector3
	return CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(v)
end

local function healthOf(p: Player): (number, number)
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if h then
		return h.Health, h.MaxHealth
	end
	return 0, 100
end

-- A blast of theirs at `pos`: what it took off everyone, counted under `what` (in hundredths of
-- their max health).
local function blast(pos: Vector3, opts: { [string]: any }, what: string)
	local before: { [Player]: number } = {}
	for _, p in Players:GetPlayers() do
		before[p] = (healthOf(p))
	end
	T.blast(pos, opts)
	for p, hp in before do
		local now_, max = healthOf(p)
		local lost = (hp - now_) / math.max(max, 1) * 100
		if lost >= 0.5 then
			T.used(what .. " that caught someone")
			T.used(what .. ": % of max health taken", math.floor(lost + 0.5))
		end
	end
end

-- Seats ------------------------------------------------------------------------------------------------

local function has(what: string, chance: number): boolean
	if force[what] ~= nil then
		return force[what]
	end
	return rng:NextNumber() < chance
end

-- The seats more a tier 5 crew gets (CopTiers.crew), rolled as the truck's outfitted.
function Launchers.seats(truck: number): { any }
	local out = {}
	if PRISM_ROCKET and has("rocket", ROCKET_CHANCE) then
		table.insert(
			out,
			{ gun = "Rocket", role = "far", side = if truck % 2 == 0 then 1 else -1, launcher = "rocket" }
		)
	end
	return out
end

function Launchers.recruit(tac: any, m: any)
	tac.launcher = m.launcher
	tac.mobile = false -- (he stops to aim: nothing of the unit's that's fired on the move is his)
	tac.hold = ROCKET_HOLD
end

-- Standing far off -------------------------------------------------------------------------------------

-- Is the way from where he is to `to` clear at chest height?
local function open(me: Vector3, to: Vector3): boolean
	return T.wall(me + Vector3.new(0, 1, 0), to + Vector3.new(0, 3, 0)) == nil
end

-- Where he stands after `p` (CopTiers.advance): his hold off them, further when they come at him,
-- a step round them when he has no line. `r` nil: hunting, toward where they were last seen and
-- no nearer than his hold.
function Launchers.advance(o: any, _p: Player, r: BasePart?, goal: Vector3, t: number): (Vector3, number)
	local K = T.K
	local tac, spec = o.tac, o.spec
	local me = o.root.Position
	local dt = math.clamp(t - (tac.holdAt or t), 0, 0.5)
	tac.holdAt = t
	local seen = r ~= nil and t - o.lastSeenAt < 1
	if seen then
		tac.hold = math.min(ROCKET_HOLD, tac.hold + ROCKET_OUT * dt)
	else
		tac.hold = math.max(ROCKET_CLOSE, tac.hold - ROCKET_IN * dt)
	end
	local off = flat(me - goal)
	local d = off.Magnitude
	local bearing = if d > 1 then off.Unit else -flat(o.root.CFrame.LookVector).Unit
	if not r then
		if d > tac.hold + 2 then
			return K.ground(goal + bearing * tac.hold), spec.hunt
		end
		K.face(o, goal)
		return me, 0
	end
	if d < tac.hold - ROCKET_GIVE then
		-- (They've come at him: out again, straight back or round whatever's behind him.)
		tac.lookAt = nil
		for _, turn in { 0, 45 * tac.side, -45 * tac.side, 90 * tac.side, -90 * tac.side } do
			local to = K.ground(me + turned(bearing, turn) * 12)
			if math.abs(to.Y - me.Y) < 6 and open(me, to) then
				return to, ROCKET_RETREAT
			end
		end
		K.face(o, r.Position)
		return me, 0 -- (cornered: he stands)
	end
	if d > tac.hold + ROCKET_SLACK then
		tac.lookAt = nil
		return K.ground(goal + bearing * tac.hold), spec.pursue
	end
	if seen then
		tac.lookAt, tac.stepTo = nil, nil
		K.face(o, r.Position)
		return me, 0 -- (he has them, from far enough: he stands)
	end
	-- No line to them from here. A look their way first; then a step round them, and another look.
	if tac.stepTo and t < tac.stepUntil and flat(tac.stepTo - me).Magnitude > 2 then
		return tac.stepTo, spec.pursue
	end
	tac.stepTo = nil
	tac.lookAt = tac.lookAt or t
	if t - tac.lookAt < 0.8 then
		K.face(o, r.Position)
		return me, 0
	end
	tac.lookAt = nil
	for _ = 1, 2 do
		local to = K.ground(goal + turned(bearing, tac.side * ROCKET_STEP) * math.max(d, tac.hold - ROCKET_GIVE + 4))
		if math.abs(to.Y - me.Y) < 6 and open(me, to) then
			tac.stepTo, tac.stepUntil = to, t + 2.5
			return to, spec.pursue
		end
		tac.side = -tac.side -- (something in his way: the other way round)
	end
	K.face(o, r.Position)
	return me, 0
end

-- The rocket --------------------------------------------------------------------------------------------

local function fireRocket(o: any, p: Player)
	local K = T.K
	local r = K.rootOf(p)
	if not r or not o.model.Parent then
		return
	end
	-- (Its mark: the ground where they stand, a little on the way they're going.)
	local vel = flat(r.AssemblyLinearVelocity)
	local mark = r.Position + vel * ROCKET_LEAD - Vector3.new(0, 2.6, 0)
	K.face(o, mark)
	local from = K.muzzle(o, mark)
	local off = mark - from
	local dir = if off.Magnitude > 0.5 then off.Unit else o.root.CFrame.LookVector
	T.used("rockets fired")
	Prism.launch(from, dir * ROCKET_SPEED, {
		life = ROCKET_LIFE,
		touch = ROCKET_TOUCH,
		look = "rocket",
		onEnd = function(pos: Vector3, hit: Player?)
			if hit then
				T.used("rockets that met someone in the air")
			end
			local now_ = K.rootOf(p)
			lastEnd = string.format(
				"the last rocket went off %.0f studs from its mark%s, %.0f from them",
				(pos - mark).Magnitude,
				if hit then " (on someone)" else "",
				if now_ then (pos - now_.Position).Magnitude else -1
			)
			-- (A stud back along its path: off the wall or the ground it struck.)
			blast(pos - dir, { share = ROCKET_SHARE, scale = ROCKET_SCALE }, "rocket blasts")
		end,
	})
end

-- His whole tick with the launcher after `p`, `d` studs off (CopTiers.fight). True: it took his
-- tick (he's aiming). False: nothing to fire at from here; CopTiers.advance says where he goes.
function Launchers.fight(o: any, p: Player, r: BasePart, d: number, t: number): boolean
	local K = T.K
	local tac = o.tac
	local w = o.spec.g
	if not K.wanted[p] or p:GetAttribute("CareerDowned") then
		return false
	end
	local seen = t - o.lastSeenAt < 0.4
	if tac.aimUntil then
		if seen then
			tac.aimSeen = t
		end
		if t - tac.aimSeen > ROCKET_LOSE or d < ROCKET_MIN then
			-- (Called off: they're out of his sight, or on top of him.)
			tac.aimUntil = nil
			o.nextShot = t + ROCKET_RETRY
			T.used("rocket aims called off")
			Net.Event:FireAllClients("CareerEnergy", "aimEnd", o.model)
			return false
		end
		K.stand(o)
		K.face(o, r.Position)
		K.muzzle(o, r.Position)
		if t >= tac.aimUntil then
			tac.aimUntil = nil
			o.nextShot = t + w.gap + rng:NextNumber(0, w.jitter)
			o.holdUntil = t + 0.6
			fireRocket(o, p)
		end
		return true
	end
	if seen and t >= o.nextShot and d >= ROCKET_MIN and d <= w.reach then
		tac.aimUntil, tac.aimSeen = t + ROCKET_AIM, t
		K.stand(o)
		K.face(o, r.Position)
		K.muzzle(o, r.Position)
		T.used("rocket aims")
		Net.Event:FireAllClients("CareerEnergy", "aim", o.model, ROCKET_AIM, p.Character, "rocket")
		return true
	end
	return false
end

function Launchers.bind(kit: any)
	T = kit
end

function Launchers.clear()
	table.clear(force)
	lastEnd = nil
end

-- Debug ------------------------------------------------------------------------------------------------
--   night career rocket           every rocket officer out: his state, how far off he is, his hold, whether
--                                 he's aiming or how long till he can, and what's been fired tonight
--   night career rocket on | off | chance   every tier 5 unit to come has one / none has / ROCKET_CHANCE
--   night career rocket fire      the nearest one aims at you now, wherever he is, and fires
function Launchers.debug(d: { [string]: any })
	d.rocket = function(player: Player, arg: any): string
		if not PRISM_ROCKET then
			return "PRISM_ROCKET is off"
		end
		local K = T.K
		local a = string.lower(tostring(arg or ""))
		if a == "on" or a == "off" then
			force.rocket = a == "on"
			return "every tier 5 unit to come has " .. (if a == "on" then "a rocket officer" else "none")
		elseif a == "chance" then
			force.rocket = nil
			return string.format("a tier 5 unit to come has one %d times in a hundred", ROCKET_CHANCE * 100)
		end
		local r = K.rootOf(player)
		if not r then
			return "no character"
		end
		local t = K.now()
		local rows, best, bestD = {}, nil, math.huge
		for _, o in K.officers do
			if o.tac and o.tac.launcher == "rocket" and K.canTask(o) then
				local dist = flat(o.root.Position - r.Position).Magnitude
				if dist < bestD then
					best, bestD = o, dist
				end
				table.insert(
					rows,
					string.format(
						"#%d hp%g %s %.0f studs off (hold %.0f) seen %.1fs ago, %s",
						o.unit.id,
						o.hp,
						o.state,
						dist,
						o.tac.hold or 0,
						math.min(t - o.lastSeenAt, 99),
						if o.tac.aimUntil
							then string.format("AIMING, fires in %.1fs", math.max(o.tac.aimUntil - t, 0))
							else string.format("can aim in %.1fs", math.max(o.nextShot - t, 0))
					)
				)
			end
		end
		if a == "fire" then
			if not best then
				return "no rocket officer out (career rocket on, then career tier 5)"
			end
			best.tac.aimUntil, best.tac.aimSeen = t + ROCKET_AIM, t + ROCKET_AIM -- (whatever he sees)
			best.lastSeenAt = t
			K.face(best, r.Position)
			K.muzzle(best, r.Position)
			T.used("rocket aims")
			Net.Event:FireAllClients("CareerEnergy", "aim", best.model, ROCKET_AIM, player.Character, "rocket")
			task.delay(ROCKET_AIM, function()
				if best.tac.aimUntil and K.canTask(best) then
					best.tac.aimUntil = nil
					best.nextShot = K.now() + ROCKET_RELOAD
					fireRocket(best, player)
				end
			end)
			return string.format("he aims from %.0f studs, and fires in %.1f s", bestD, ROCKET_AIM)
		end
		local counts = T.counts()
		local tally = {}
		for _, k in
			{
				"rocket aims",
				"rocket aims called off",
				"rockets fired",
				"rockets that met someone in the air",
				"rocket blasts that caught someone",
				"rocket blasts: % of max health taken",
			}
		do
			table.insert(tally, string.format("%s %d", k, counts[k] or 0))
		end
		return (if #rows > 0 then table.concat(rows, " · ") else "no rocket officer out")
			.. " · "
			.. table.concat(tally, ", ")
			.. (if lastEnd then " · " .. lastEnd else "")
			.. (
				if force.rocket ~= nil
					then " · every unit to come: " .. (if force.rocket then "one" else "none")
					else ""
			)
	end
end

return Launchers
