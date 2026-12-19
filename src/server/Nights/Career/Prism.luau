-- ModuleScript → Server.Nights.Career.Prism
-- The police's fifth tier, for Career/CopTiers (its helper, as Tesla and Helicopter are: not one of
-- Career/init's parts). 2026-12-14, the owner: "actually there should be a tier 5 police as well,
-- these guys have crazy scattering laser and plasma weapons, as well as other energy weapons,
-- diffused, defracted, and these guys dont stay still waiting to get shot, they actively move
-- around you firing, and at least one of them will be a melee attacker who is fast and has some
-- electric lance or electric melee weapon that stuns you so the others have an easier attack,
-- these guys may also used the napalm, the electric tesla coil like weapon, and smoke bombs, and
-- plasma grenades, these are the most elite and high hp ones".
--
-- The Prism unit: once PRISM_AFTER elite (or heavier) officers have died tonight. An SUV of five
-- in pale ceramic plate lit magenta (Police's "Prism" dress), PRISM_HP of it: the most of any
-- tier. They have the elite's defences (the sidestep, the grenade thrown back, smoke to come in
-- under, plate that takes less of a blast and of fire, everything in the night keeping clear of
-- them) and one life. By seat:
--   1  the prism laser ("Scatter"). A thin sight line on you for SCATTER_TELL seconds (the tell),
--      then a beam from his gun to a point SCATTER_SPLIT of the way to you, where it breaks into
--      SCATTER_RAYS rays fanned SCATTER_FAN degrees either side, each its own colour. Every ray
--      rolls for itself: SCATTER_RAY_SHARE of the patrolman's chance (Wounds.hitChance: the
--      distance, your sprint and smoke all count as for any round), and one that lands takes
--      SCATTER_SHARE of your max health: many weak hits, never a wound a ray.
--   2  the plasma caster ("Caster"). FAN_BOLTS green bolts fanned FAN_SPREAD degrees apart, each
--      a thing in the air you can see coming and step out of (FAN_SPEED studs a second, to where
--      you were when he fired): it bursts on what it meets, FAN_SHARE of your max health at its
--      middle, less out to FAN_SPLASH studs. He throws the plasma grenades too.
--   3  the electric lance ("Lance"): "at least one of them will be a melee attacker who is fast".
--      He runs you down (LANCE_PACE: quicker than a sprint, not than the nitrogen), the lance's
--      head flares and crackles LANCE_WINDUP seconds (the tell: get out of its reach), and if
--      you're still within it the strike takes LANCE_SHARE of your max health and holds you
--      LANCE_STUN seconds where you stand (Tesla.stun: the same hold, cue and gap as the Tesla
--      gun's, so two of them can't keep you still). Then he's off round you again LANCE_GAP
--      seconds before the next.
--   4  the Tesla gun, or (every other truck) the napalm launcher.
--   5  a minigun.
-- "they actively move around you firing": nobody in the unit stands to fire. Each keeps to a ring
-- of his own round the one they're after (RING, by weapon), running round it one way and then
-- (every ORBIT_TURN seconds, or when something's in his way) the other, his eyes and his gun on
-- you the whole time; every weapon they carry is fired on the move (tac.mobile: CopTiers' volley,
-- throw and lob, Tesla.fire and the smoke all leave out their stop). The ring closes while he
-- can't see you (their sight's an officer's own: 42 studs at the most, 24 in a dark yard) and
-- opens again once he can.
-- What a tier changes is never its aim (CopTiers' header): a ray rolls a share of the patrolman's
-- chance, a bolt is slow enough to walk out of, the lance says it's coming. Measured numbers are
-- in docs/CAREER.md.
-- No friendly fire: a ray, a bolt's burst and the lance only ever look for players. Each passes
-- every officer, police car and creature as if they weren't there, hurts none and stuns none.
-- Their field (PRISM_FIELD). 2026-12-14, the owner: "also the level 5 cops have like energy force
-- fields, so when you attack them with any attack they have a 50% chance to take any damage ...
-- if you hit a cop level 5 and their force field / energy field reflects the attack, we might see
-- a glow of the shield, like it was just activated for a second". Every hit on a Prism officer
-- (a round, a pellet, a blow, a blast, fire, a car: all of it comes through Cops' hurt and
-- CopTiers.armor) is rolled once: FIELD_CHANCE that the field stops it whole and nothing comes off
-- his plate. A hit it stops shows the field for FIELD_GLOW seconds: a pale shell round him with a
-- ripple where it was struck, and a ring of sound, no words; a hit that gets through shows
-- nothing. "Reflects" is stopped: nothing's sent back. It stops the damage, not the fall: a blow
-- or a blast that knocks people flat still puts him on the ground. false: no field, every hit
-- lands on his plate.
-- PRISM_TIER = false: the response stops at the elite, as it did before, and nothing here runs.
--
--   Prism.ON · AFTER                  the switch; the elite dead it takes
--   Prism.ROW                         its row for CopTiers' TIERS
--   Prism.GUNS                        its guns' rows for CopTiers' GUNS (kinds "scatter", "fan", "lance")
--   Prism.seat(i, truck) -> seat      a crew seat's gun and part (CopTiers.crew)
--   Prism.recruit(tac, member)        an officer's own state, into his tac (CopTiers.recruit)
--   Prism.bind(kit)                   CopTiers' helpers (K: Cops' kit; wall, used, try, fighting, ...)
--   Prism.field(o, by, blast) -> boolean   his field stopped this hit (CopTiers.armor)
--   Prism.fire(o, p, r, d, t) -> boolean   a shot of one of its guns (CopTiers.fight)
--   Prism.lance(o, p, r, d, t) -> boolean  the lance officer's whole tick after someone (CopTiers.fight)
--   Prism.advance(o, p, r, goal, t) -> (goal, pace)   his place on his ring (CopTiers.advance)
--   Prism.tick(list, t)               five times a second, the unit's officers on their feet
--   Prism.launch(from, vel, opts) -> id    something of theirs in the air: { life, gravity, touch,
--                                     look, onEnd(pos, player?) }, stepped here, drawn by the clients
--   Prism.splash(pos, radius, share, look)   a burst that takes `share` of a player's max health
--                                     at its middle
--   Prism.clear()                     a heist's end
--   Prism.debug(d)                    career prism [scatter n | fan n | lance]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: what Armor leaves of this)
local Dodge = require(script.Parent.Parent.Parent.Dodge) -- (the dodge roll: no beam, burst or lance lands on someone mid-roll)

local Tesla = require(script.Parent.Tesla)

local Prism = {}

-- Tunables ---------------------------------------------------------------------------------------------

local PRISM_TIER = true -- false: the response stops at the elite
local PRISM_AFTER = 4 -- elite (or heavier) officers dead tonight before the Prism unit rolls out: a truck's worth
local PRISM_CREW = 5 -- officers an SUV: the laser, the caster, the lance, the Tesla gun or the napalm, a minigun
local PRISM_HP = 20 -- points of plate: "the most elite and high hp ones" (the elite's 14, and 10 more on their second life)
local PRISM_SCALE = 1.14
local PRISM_PURSUE = 24 -- studs/s coming in (the elite's 25; a sprint is 20, a player on the nitrogen 36)
local PRISM_HUNT = 22
local PRISM_SIGHT = 1.5 -- × Cops' sight (as the Super SWAT and the elite)
local PRISM_RESERVE = 2 -- SUVs of the tier's own, beyond Cops' pool
-- "they actively move around you firing".
local ORBIT_PACE = 17 -- studs/s round his ring (a sprint is 20: you can still run out of the middle of them)
local ORBIT_STEP = 38 -- degrees round you ahead of where he is that he heads for
local ORBIT_TURN = 4 -- seconds one way round, at the least, before he changes sides...
local ORBIT_TURN_MORE = 5 -- ...and up to this many more
local ORBIT_STUCK = 1.2 -- seconds getting nowhere before he turns back the other way
local ORBIT_MIN = 12 -- studs: the nearest his ring closes to
local ORBIT_IN = 5 -- studs a second it closes while he can't see them
local ORBIT_OUT = 2 -- ...and opens again once he can
local ORBIT_FAR = 12 -- studs outside his ring that he's still coming in, not yet going round
-- Each one's own ring, studs from the one they're after ("each on his own line").
local RING: { [string]: number } = { Scatter = 26, Caster = 20, Lance = 14, Tesla = 24, Napalm = 32, Minigun = 29 }
-- The prism laser.
local SCATTER_GAP = 2.6 -- seconds between his shots...
local SCATTER_JITTER = 1.2 -- ...and up to this many more
local SCATTER_TELL = 0.5 -- seconds the sight line's on you first
local SCATTER_RANGE = 60 -- studs from them he'll fire from, with them in his own sight
local SCATTER_SPLIT = 0.5 -- of the way to them that the beam breaks up
local SCATTER_RAYS = 6 -- rays it breaks into
local SCATTER_FAN = 22 -- degrees either side they fan out over
local SCATTER_PITCH = 4 -- ...and up or down
local SCATTER_REACH = 50 -- studs a ray runs from the break, or to the first wall
local SCATTER_RAY_SHARE = 0.6 -- of the patrolman's chance (0.30 a round at someone standing), each ray's own roll
local SCATTER_SHARE = 0.05 -- of a player's max health a ray that lands takes (5 of 100)
-- The plasma caster.
local FAN_GAP = 3.2
local FAN_JITTER = 1.5
local FAN_TELL = 0.35 -- seconds its chamber flares first
local FAN_RANGE = 65
local FAN_BOLTS = 3
local FAN_SPREAD = 11 -- degrees between one bolt and the next
local FAN_SPEED = 55 -- studs a second (30 studs off, half a second to step out of its way)
local FAN_LIFE = 1.6 -- seconds in the air at the most (88 studs)
local FAN_TOUCH = 2.5 -- studs from a bolt's path that it's met someone
local FAN_SPLASH = 6 -- studs its burst reaches
local FAN_SHARE = 0.07 -- of a player's max health at its middle (0.4 of that at its edge)
-- (His plasma grenades: the grenadier's own row, CopTiers' throw; plasma for every tier from 4 up.)
local FAN_NADE = { gap = 11, jitter = 5, near = 14, far = 48, scatter = 3.5, fuse = 2.5, share = 0.35 }
-- The electric lance.
local LANCE_PACE = 30 -- studs/s running someone down (a sprint is 20; a player on the nitrogen runs 36)
local LANCE_REACH = 6.5 -- studs: in this close he winds up
local LANCE_LUNGE = 2 -- ...and this much further the strike still reaches
local LANCE_WINDUP = 0.4 -- seconds its head flares and crackles first (the tell)
local LANCE_SHARE = 0.08 -- of a player's max health a strike takes (8 of 100)
local LANCE_STUN = 1.2 -- seconds they're held where they stand: "so the others have an easier attack"
local LANCE_GAP = 5 -- seconds from one strike to his next, at the least...
local LANCE_JITTER = 2 -- ...and up to this many more

-- Their field (the header).
local PRISM_FIELD = true -- false: no field
local FIELD_CHANCE = 0.5 -- of a hit being stopped whole (one roll a hit; a blast is one hit however often it reaches him)
local FIELD_GLOW = 1 -- seconds the shell's seen
local FIELD_GLOW_GAP = 0.25 -- seconds between two shows of it on one officer (a minigun's pellets)

Prism.ON = PRISM_TIER
Prism.AFTER = PRISM_AFTER
Prism.ROW = {
	name = "Prism",
	kind = "Prism",
	crew = PRISM_CREW,
	hp = PRISM_HP,
	pursue = PRISM_PURSUE,
	hunt = PRISM_HUNT,
	downTime = 1.2,
	creeps = "Swat",
	armor = true,
	scale = PRISM_SCALE,
	sight = PRISM_SIGHT,
	reserve = PRISM_RESERVE,
	elite = true, -- (the elite's defences and ways: CopTiers)
	lives = 1,
	prism = true,
}
Prism.GUNS = {
	Scatter = {
		kind = "scatter",
		gun = "Scatter",
		damage = 0,
		range = 0, -- (no rounds: Cops' own shot never fires)
		reach = SCATTER_RANGE,
		gap = SCATTER_GAP,
		jitter = SCATTER_JITTER,
	},
	Caster = {
		kind = "fan",
		gun = "Caster",
		damage = 0,
		range = 0,
		reach = FAN_RANGE,
		gap = FAN_GAP,
		jitter = FAN_JITTER,
		nade = FAN_NADE,
	},
	Lance = {
		kind = "lance",
		gun = "Lance",
		damage = 0,
		range = 0,
		reach = LANCE_REACH,
		gap = LANCE_GAP,
		jitter = LANCE_JITTER,
	},
}

-- State ----------------------------------------------------------------------------------------------

local T: any = nil -- CopTiers' kit (bind)
local rng = Random.new()
-- What of theirs is in the air (launch): id → { pos, vel, gravity, die, touch, onEnd }.
local shots: { [number]: any } = {}
local shotId = 0
local shotConn: RBXScriptConnection? = nil

-- Helpers ----------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- `dir` turned `yaw` degrees about the up axis and tipped `pitch` degrees up.
local function swung(dir: Vector3, yaw: number, pitch: number): Vector3
	local out = CFrame.Angles(0, math.rad(yaw), 0):VectorToWorldSpace(dir)
	if pitch ~= 0 then
		local f = flat(out)
		local len = f.Magnitude
		if len > 0.01 then
			local up = math.atan2(out.Y, len) + math.rad(pitch)
			out = f.Unit * math.cos(up) + Vector3.new(0, math.sin(up), 0)
		end
	end
	return out.Unit
end

-- How near `p` is to the stretch from `a` to `b`, and the spot on it that's nearest.
local function nearOn(p: Vector3, a: Vector3, b: Vector3): (number, Vector3)
	local ab = b - a
	local len2 = ab:Dot(ab)
	local k = if len2 > 0.0001 then math.clamp((p - a):Dot(ab) / len2, 0, 1) else 0
	local at = a + ab * k
	return (p - at).Magnitude, at
end

local function chestOf(p: Player, r: BasePart): Vector3
	local torso = p.Character and p.Character:FindFirstChild("UpperTorso")
	return if torso and torso:IsA("BasePart") then torso.Position else r.Position + Vector3.new(0, 1, 0)
end

-- `share` of their max health off a player, as fire deals its own (the body's health, the cause on
-- them first). False: nobody there to hurt.
local function hurt(p: Player, share: number): boolean
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 or Dodge.refuse(p, "Beam") then
		return false -- (nobody, or mid dodge roll: server/Dodge)
	end
	p:SetAttribute("DeathCause", "Shot by the police")
	h:TakeDamage(Perks.takenOfMax(p, h.MaxHealth * share)) -- (Shared.CareerPerks: Armor's share off it)
	return true
end

-- In the air ---------------------------------------------------------------------------------------------
-- A bolt (and whatever else of theirs flies): a point the server steps along its path while there
-- is one (nothing runs otherwise), ended by the first wall, the first player it passes within
-- `touch` of, or its time. The clients draw it from the same start, speed and fall ("shot"), and
-- are told where it ended ("shotEnd"). Officers, police cars and creatures aren't looked for:
-- it passes them.

local function stepShots(dt: number)
	local K = T.K
	local done: { any } = {}
	local any = false
	for id, s in shots do
		any = true
		local from = s.pos
		local to = from + s.vel * dt - Vector3.new(0, 0.5 * s.gravity * dt * dt, 0)
		s.vel -= Vector3.new(0, s.gravity * dt, 0)
		local hitAt = T.wall(from, to)
		local stop = hitAt or to
		local best, bestAt, bestK = nil, nil, math.huge
		for _, p in Players:GetPlayers() do
			local r = K.rootOf(p)
			if r and not p:GetAttribute("CareerDowned") and not p:GetAttribute("Hidden") then
				local d, at = nearOn(r.Position, from, stop)
				if d < s.touch and (d < 0.5 or T.wall(at, r.Position) == nil) then
					local k = (at - from).Magnitude
					if k < bestK then
						best, bestAt, bestK = p, at, k
					end
				end
			end
		end
		if best then
			table.insert(done, { id, s, bestAt, best })
		elseif hitAt then
			table.insert(done, { id, s, hitAt, nil })
		elseif os.clock() >= s.die then
			table.insert(done, { id, s, to, nil })
		else
			s.pos = to
		end
	end
	for _, e in done do
		shots[e[1]] = nil
		Net.Event:FireAllClients("CareerEnergy", "shotEnd", e[1], e[3])
		T.try("a shot's end", e[2].onEnd, e[3], e[4])
	end
	if not any and shotConn then
		shotConn:Disconnect()
		shotConn = nil
	end
end

function Prism.launch(from: Vector3, vel: Vector3, opts: { [string]: any }): number
	shotId += 1
	shots[shotId] = {
		pos = from,
		vel = vel,
		gravity = opts.gravity or 0,
		die = os.clock() + opts.life,
		touch = opts.touch or 2.5,
		onEnd = opts.onEnd,
	}
	Net.Event:FireAllClients("CareerEnergy", "shot", shotId, from, vel, opts.gravity or 0, opts.life, opts.look)
	if not shotConn then
		shotConn = RunService.Heartbeat:Connect(stepShots)
	end
	return shotId
end

-- A burst at `pos`: `share` of a player's max health at its middle, 0.4 of that at `radius`,
-- nothing past it or through a wall. Players only.
function Prism.splash(pos: Vector3, radius: number, share: number, look: string)
	local K = T.K
	for _, p in Players:GetPlayers() do
		local r = K.rootOf(p)
		if r and not p:GetAttribute("CareerDowned") and not p:GetAttribute("Hidden") then
			local d = (r.Position - pos).Magnitude
			if d < radius and (d < 1.5 or T.wall(pos, r.Position) == nil) then
				if hurt(p, share * (1 - 0.6 * d / radius)) then
					T.used(look .. " bursts that caught someone")
				end
			end
		end
	end
	Net.Event:FireAllClients("CareerEnergy", "burst", pos, radius, look)
end

-- The field ----------------------------------------------------------------------------------------------

-- Does his field stop this hit (CopTiers.armor, before anything's taken off his plate)? `blast`: a
-- blast's, which may reach him more than once: one roll for all of it.
function Prism.field(o: any, by: Player?, blast: boolean): boolean
	local tac = o.tac
	if not PRISM_FIELD or not tac.prism then
		return false
	end
	local K = T.K
	local t = K.now()
	if blast and t - (tac.fieldAt or -10) < 0.7 then
		return tac.fieldHeld == true
	end
	local held = rng:NextNumber() < FIELD_CHANCE
	if blast then
		tac.fieldAt, tac.fieldHeld = t, held
	end
	if not held then
		T.used("field: hits through")
		return false
	end
	T.used("field: hits stopped")
	if t - (tac.fieldGlowAt or -10) >= FIELD_GLOW_GAP then
		tac.fieldGlowAt = t
		-- (Where on the shell: toward the blast, or whoever struck him.)
		local from: Vector3? = nil
		if blast then
			local b = K.lastBlast()
			from = if b then b.pos else nil
		end
		if not from and by then
			local r = K.rootOf(by)
			from = if r then r.Position else nil
		end
		Net.Event:FireAllClients("CareerEnergy", "field", o.model, from, FIELD_GLOW)
	end
	return true
end

-- The prism laser -----------------------------------------------------------------------------------------

-- One shot at `p`: the sight line, then the beam, its break and its rays. `force` (debug): fired
-- whatever he's doing by then; `hold` (debug): its beams stay drawn that many seconds.
local function scatter(o: any, p: Player, r: BasePart, w: any, t: number, force: boolean?, hold: number?)
	local K = T.K
	o.nextShot = t + SCATTER_TELL + w.gap + rng:NextNumber(0, w.jitter)
	K.face(o, r.Position)
	K.muzzle(o, chestOf(p, r))
	Net.Event:FireAllClients("CareerEnergy", "aim", o.model, SCATTER_TELL, p.Character, "prism")
	task.delay(SCATTER_TELL, function()
		if not force and not T.fighting(o, p) then
			return
		end
		local now_ = K.rootOf(p)
		if not now_ or not o.model.Parent then
			return
		end
		local aim = chestOf(p, now_)
		K.face(o, aim)
		local from = K.muzzle(o, aim)
		local off = aim - from
		local dist = off.Magnitude
		local dir = if dist > 0.5 then off.Unit else o.root.CFrame.LookVector
		local split = from + dir * dist * SCATTER_SPLIT
		T.used("scatter shots")
		local stopped = T.wall(from, split)
		if stopped then
			-- (Something solid before the break: it ends there, whole.)
			Net.Event:FireAllClients("CareerEnergy", "prism", from, stopped, {}, {})
			return
		end
		local chance = T.chance(from, p) * SCATTER_RAY_SHARE
		local open = T.wall(split, aim) == nil -- (a wall they're behind, the car they're in)
		local ends, landed, n = {}, {}, 0
		for i = 1, SCATTER_RAYS do
			if open and rng:NextNumber() < chance then
				n += 1
				landed[i] = true
				ends[i] = aim
					+ Vector3.new(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.9, 0.7), rng:NextNumber(-0.5, 0.5))
			else
				-- (Its own place across the fan, a little off it; a miss never runs through them.)
				local yaw = (i - (SCATTER_RAYS + 1) / 2) / SCATTER_RAYS * 2 * SCATTER_FAN + rng:NextNumber(-4, 4)
				if math.abs(yaw) < 5 then
					yaw = if yaw < 0 then -5 - rng:NextNumber(0, 3) else 5 + rng:NextNumber(0, 3)
				end
				local to = split + swung(dir, yaw, rng:NextNumber(-SCATTER_PITCH, SCATTER_PITCH)) * SCATTER_REACH
				landed[i] = false
				ends[i] = T.wall(split, to) or to
			end
		end
		T.used("scatter rays", SCATTER_RAYS)
		if n > 0 and hurt(p, SCATTER_SHARE * n) then
			T.used("scatter rays landed", n)
		end
		Net.Event:FireAllClients("CareerEnergy", "prism", from, split, ends, landed, hold)
	end)
end

-- The plasma caster ---------------------------------------------------------------------------------------

local function fan(o: any, p: Player, r: BasePart, w: any, t: number, force: boolean?)
	local K = T.K
	o.nextShot = t + FAN_TELL + w.gap + rng:NextNumber(0, w.jitter)
	K.face(o, r.Position)
	K.muzzle(o, r.Position)
	Net.Event:FireAllClients("CareerEnergy", "flare", o.model, FAN_TELL, "plasma")
	task.delay(FAN_TELL, function()
		if not force and not T.fighting(o, p) then
			return
		end
		local now_ = K.rootOf(p)
		if not now_ or not o.model.Parent then
			return
		end
		local aim = now_.Position
		K.face(o, aim)
		local from = K.muzzle(o, aim)
		local off = aim - from
		local dir = if off.Magnitude > 0.5 then off.Unit else o.root.CFrame.LookVector
		T.used("plasma volleys")
		T.used("plasma bolts", FAN_BOLTS)
		for i = 1, FAN_BOLTS do
			local yaw = (i - (FAN_BOLTS + 1) / 2) * FAN_SPREAD + rng:NextNumber(-2, 2)
			Prism.launch(from, swung(dir, yaw, 0) * FAN_SPEED, {
				life = FAN_LIFE,
				touch = FAN_TOUCH,
				look = "plasma",
				onEnd = function(pos: Vector3, hit: Player?)
					if hit then
						T.used("plasma bolts that met someone")
					end
					Prism.splash(pos, FAN_SPLASH, FAN_SHARE, "plasma")
				end,
			})
		end
	end)
end

-- A shot of one of the unit's own guns at `p`, `d` studs off and in his sight (CopTiers.fight, his
-- trigger free). False: out of its reach.
function Prism.fire(o: any, p: Player, r: BasePart, d: number, t: number): boolean
	local w = o.spec.g
	if d >= w.reach then
		return false
	end
	if w.kind == "scatter" then
		scatter(o, p, r, w, t)
	elseif w.kind == "fan" then
		fan(o, p, r, w, t)
	else
		return false
	end
	return true
end

-- Moving ---------------------------------------------------------------------------------------------------

function Prism.recruit(tac: any, m: any)
	local t = T.K.now()
	tac.prism = true
	tac.mobile = true -- (nothing he fires stops him: CopTiers, Tesla)
	tac.ringOwn = m.ring or 24
	tac.ring = tac.ringOwn
	tac.turnAt = t + ORBIT_TURN + rng:NextNumber(0, ORBIT_TURN_MORE)
	tac.flipAt = 0
	tac.stuckAt = t
	tac.lanceAt = t + 1
end

-- His place after `p`: on his own ring round where they are, a step further round it every tick,
-- his eyes on them (he doesn't turn to where he's running: he's strafing). `r` nil: hunting, to
-- where they were last seen.
function Prism.advance(o: any, _p: Player, r: BasePart?, goal: Vector3, t: number): (Vector3, number)
	local K = T.K
	local tac, spec = o.tac, o.spec
	if not r then
		return goal, spec.hunt
	end
	local me = o.root.Position
	local dt = math.clamp(t - (tac.orbitAt or t), 0, 0.5)
	tac.orbitAt = t
	if t - o.lastSeenAt < 0.8 then
		tac.ring = math.min(tac.ringOwn, tac.ring + ORBIT_OUT * dt)
	else
		tac.ring = math.max(math.min(ORBIT_MIN, tac.ringOwn), tac.ring - ORBIT_IN * dt)
	end
	o.humanoid.AutoRotate = false
	tac.strafeAt = t
	K.face(o, r.Position)
	local off = flat(me - goal)
	local d = off.Magnitude
	local bearing = if d > 1 then off.Unit else Vector3.zAxis
	if d > tac.ring + ORBIT_FAR then
		-- (Still coming: in on his own side of them.)
		return K.ground(goal + CFrame.Angles(0, math.rad(tac.side * 25), 0):VectorToWorldSpace(bearing) * tac.ring),
			spec.pursue
	end
	if t >= tac.turnAt then
		tac.side = -tac.side
		tac.turnAt = t + ORBIT_TURN + rng:NextNumber(0, ORBIT_TURN_MORE)
	end
	if not tac.stuckPos or (me - tac.stuckPos).Magnitude > 2 then
		tac.stuckPos, tac.stuckAt = me, t
	elseif t - tac.stuckAt > ORBIT_STUCK then
		tac.side = -tac.side
		tac.stuckAt = t
		tac.turnAt = t + ORBIT_TURN + rng:NextNumber(0, ORBIT_TURN_MORE)
	end
	local feet = me.Y - 3 * (spec.scale or 1)
	for _ = 1, 2 do
		local way = CFrame.Angles(0, math.rad(tac.side * ORBIT_STEP), 0):VectorToWorldSpace(bearing)
		local to = K.ground(goal + way * tac.ring)
		if math.abs(to.Y - feet) < 4 and T.wall(me, to + Vector3.new(0, 3, 0)) == nil then
			-- (Off his ring by much, the player's run at him or away: quicker back onto it.)
			-- (tac.orbit: a lancer's own pace round them, Career/Squads.)
			return to, if math.abs(d - tac.ring) > 6 then spec.pursue else (tac.orbit or ORBIT_PACE)
		end
		if t < tac.flipAt then
			break
		end
		tac.side = -tac.side -- (something in his way: the other way round)
		tac.flipAt = t + 1
	end
	-- (Nothing clear either way: his ring closes, and he comes in on them.)
	tac.ring = math.max(math.min(ORBIT_MIN, tac.ringOwn), tac.ring - 2)
	return goal, tac.orbit or ORBIT_PACE
end

-- The lance officer's tick after `p` (CopTiers.fight, before anyone's "too close to fire"): he
-- runs them down, winds up inside LANCE_REACH and strikes; between strikes he's on his ring, as
-- the rest. True: it took his tick (he never cuffs someone on their feet). False: they're down,
-- or not wanted, or out of his sight (Cops' own way with those).
function Prism.lance(o: any, p: Player, r: BasePart, d: number, t: number): boolean
	local K = T.K
	local tac = o.tac
	if T.pinned() or not K.wanted[p] or p:GetAttribute("CareerDowned") or t - o.lastSeenAt >= 0.6 then
		return false
	end
	if tac.dodge and t < (tac.dodgeUntil or 0) then
		return false -- (an elite's sidestep first: CopTiers.advance)
	end
	if not tac.windUntil and t >= tac.lanceAt and d <= LANCE_REACH then
		tac.windUntil = t + LANCE_WINDUP
		T.used("lance wind-ups")
		Net.Event:FireAllClients("CareerEnergy", "flare", o.model, LANCE_WINDUP, "lance")
		task.delay(LANCE_WINDUP, function()
			tac.windUntil = nil
			tac.lanceAt = K.now() + LANCE_GAP + rng:NextNumber(0, LANCE_JITTER)
			local now_ = K.rootOf(p)
			if not now_ or not T.fighting(o, p) or p:GetAttribute("CareerDowned") then
				return
			end
			local reach = flat(now_.Position - o.root.Position).Magnitude
			local from = K.muzzle(o, now_.Position)
			local at = chestOf(p, now_)
			-- (Out of its reach by now, or something solid between: a wall, the car they got into.)
			if reach > LANCE_REACH + LANCE_LUNGE or T.wall((o.head or o.root).Position, at) ~= nil then
				Net.Event:FireAllClients("CareerEnergy", "zap", from, from + o.root.CFrame.LookVector * 4, false)
				return
			end
			if hurt(p, LANCE_SHARE) then
				T.used("lance strikes")
				if Tesla.stun(p, LANCE_STUN) then
					T.used("lance stuns")
				end
			end
			Net.Event:FireAllClients("CareerEnergy", "zap", from, at, true)
		end)
	end
	o.humanoid.AutoRotate = false
	tac.strafeAt = t
	K.face(o, r.Position)
	if tac.windUntil or t >= tac.lanceAt then
		-- (At them: to a point just short of them, on his side.)
		local off = flat(o.root.Position - r.Position)
		local short = if off.Magnitude > 1 then off.Unit * 2.5 else Vector3.zero
		K.moveTo(o, r.Position + short, tac.dash or LANCE_PACE, t) -- (tac.dash: Career/Squads' "very fast")
	else
		local to, pace = Prism.advance(o, p, r, r.Position, t)
		K.moveTo(o, to, math.max(pace, PRISM_PURSUE), t)
	end
	return true
end

-- Five times a second (CopTiers' elite loop), the unit's officers on their feet: one who's stopped
-- strafing (he's lost them, they're down, he's going home) turns the way he walks again.
function Prism.tick(list: { any }, t: number)
	for _, o in list do
		local tac = o.tac
		if tac.prism and o.humanoid.AutoRotate == false and t - (tac.strafeAt or 0) > 0.5 then
			o.humanoid.AutoRotate = true
		end
	end
end

-- A crew seat (CopTiers.crew): its gun, its ring, and which way round he starts.
function Prism.seat(i: number, truck: number): any
	local gun = "Minigun"
	if i == 1 then
		gun = "Scatter"
	elseif i == 2 then
		gun = "Caster"
	elseif i == 3 then
		gun = "Lance"
	elseif i == 4 then
		gun = if Tesla.ON and truck % 2 == 1 then "Tesla" else "Napalm"
	end
	return {
		gun = gun,
		role = if gun == "Lance" then "lance" else "orbit",
		side = if i % 2 == 1 then 1 else -1,
		ring = RING[gun] or 24,
	}
end

function Prism.bind(kit: any)
	T = kit
end

function Prism.clear()
	table.clear(shots)
	if shotConn then
		shotConn:Disconnect()
		shotConn = nil
	end
end

-- Debug ------------------------------------------------------------------------------------------------
--   night career prism            every Prism officer out: his gun, his ring (now / his own), which way
--                                 round he's going, how far off he is
--   night career prism "scatter n" | "fan n"   the nearest officer with that gun fires n shots (1) at you
--                                 now, wherever he is and whatever he sees: what landed and what it took
--   night career prism lance      every lance officer's next strike is due now
--   night career prism show       one shot of the nearest prism laser whose beams stay drawn 4 s (to be looked at)
function Prism.debug(d: { [string]: any })
	d.prism = function(player: Player, arg: any): string
		if not PRISM_TIER then
			return "PRISM_TIER is off"
		end
		local K = T.K
		local r = K.rootOf(player)
		if not r then
			return "no character"
		end
		local a = string.lower(tostring(arg or ""))
		local list = {}
		for _, o in K.officers do
			if o.tac and o.tac.prism and K.canTask(o) then
				table.insert(list, o)
			end
		end
		if #list == 0 then
			return "no Prism officer out (career tier 5, and wait for the truck)"
		end
		if a == "lance" then
			local n = 0
			for _, o in list do
				if o.spec.weapon == "Lance" then
					o.tac.lanceAt = 0
					n += 1
				end
			end
			return string.format("%d lance officer(s): the next strike is due now", n)
		end
		local kind = string.match(a, "^(%a+)")
		if kind == "show" then
			for _, o in list do
				if o.spec.weapon == "Scatter" then
					scatter(o, player, r, o.spec.g, K.now(), true, 4)
					return string.format(
						"one shot of the prism laser from %.0f studs, left standing 4 s",
						(o.root.Position - r.Position).Magnitude
					)
				end
			end
			return "no officer with the prism laser out"
		end
		if kind == "scatter" or kind == "fan" then
			local weapon = if kind == "scatter" then "Scatter" else "Caster"
			local best, bestD = nil, math.huge
			for _, o in list do
				local dist = (o.root.Position - r.Position).Magnitude
				if o.spec.weapon == weapon and dist < bestD then
					best, bestD = o, dist
				end
			end
			if not best then
				return "no officer with that gun out"
			end
			local n = math.clamp(math.floor(tonumber(string.match(a, "(%d+)")) or 1), 1, 40)
			local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local hp0 = if h then h.Health else 0
			local counts = T.counts()
			local key = if kind == "scatter" then "scatter rays landed" else "plasma bursts that caught someone"
			local c0 = counts[key] or 0
			for i = 1, n do
				local now_ = K.rootOf(player)
				if not now_ or not K.canTask(best) then
					break
				end
				if kind == "scatter" then
					scatter(best, player, now_, best.spec.g, K.now(), true)
					task.wait(SCATTER_TELL + 0.25)
				else
					fan(best, player, now_, best.spec.g, K.now(), true)
					task.wait(FAN_TELL + 0.25)
				end
				if i == n and kind == "fan" then
					task.wait(FAN_LIFE) -- (the last ones' flight)
				end
			end
			return string.format(
				"%d %s from %.0f studs: %d %s, %.1f%% of your health in all",
				n,
				if kind == "scatter"
					then string.format("shots of %d rays", SCATTER_RAYS)
					else string.format("volleys of %d bolts", FAN_BOLTS),
				bestD,
				(counts[key] or 0) - c0,
				if kind == "scatter" then "rays landed" else "bursts caught you",
				if h then math.max(0, hp0 - h.Health) / h.MaxHealth * 100 else 0
			)
		end
		local rows = {}
		for _, o in list do
			local tac = o.tac
			table.insert(
				rows,
				string.format(
					"#%d %s hp%g %s ring %.0f/%.0f %s %.0f studs",
					o.unit.id,
					o.spec.weapon,
					o.hp,
					o.state,
					tac.ring or 0,
					tac.ringOwn or 0,
					if (tac.side or 1) > 0 then "left-about" else "right-about",
					flat(o.root.Position - r.Position).Magnitude
				)
			)
		end
		return table.concat(rows, " · ")
	end
end

return Prism
