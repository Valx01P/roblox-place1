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
-- The plasma bomb launcher (PRISM_BOMB). 2026-12-14, the owner: "there may also be another level 5
-- cop with some sort of plasma bomb launcher, as they load up the gun the area around them starts
-- to glow green like how the electric tesla gun has its area turn blue, and the plasma launcher
-- takes like 5 seconds for them to charge it, but when they do, it's a devastating explosion with
-- a huge aoe and it releases green plasma residual fires in the area it striked that linger for a
-- minute and can burn you twice as bad as regular fire" ... "that's if the main blast didnt take
-- you out" ... "while the plasma bomb launcher charges, the green glow around the office should
-- start glowing and increasing the area while it charges fully, the blast for the plasma bomb
-- should cause a huge green electric like explosion, maybe if you could have some green
-- electrical bolts coming out also, and then green fire, maybe it could spread slowly over two
-- times the area of the blast".
--   Who   BOMB_CHANCE of a tier 5 unit has one, never two, rolled apart from the rocket: a unit has
--         either, both or neither. He stands off as the rocket officer does, nearer (BOMB_HOLD).
--   The charge   with them in his sight between BOMB_MIN and BOMB_RANGE studs off he stops and
--         charges it BOMB_CHARGE seconds: the ground round him glows green from the first moment,
--         wider and brighter at a steady rate till it's full, small bolts off the gun's cell and a
--         tone that climbs the whole time (no words). It ends early, nothing fired, when he's
--         killed or knocked off his feet (a blast, a blow, a car), and when they're out of his
--         sight BOMB_LOSE seconds or inside BOMB_MIN. A hit his field stops doesn't end it, nor
--         one that only takes his plate or his health: the way to stop it is to put him down, or
--         to get out of his sight.
--   The bomb   leaves when the charge is full, lobbed at where they stand then (BOMB_PACE studs a
--         second over the ground, at least BOMB_AIR_MIN seconds in the air): a lit green ball
--         that goes off where it lands, or on the first player it passes within BOMB_TOUCH of.
--   The blast   a police blast (CopTiers.blast: no officer, no police car, nothing of theirs; no
--         wall is brought down, no car set off, no safe blown; glass goes): BOMB_CENTRE of your
--         max health at its middle, falling evenly to BOMB_EDGE at BOMB_RADIUS studs and nothing
--         past it; 0.4 of that with something solid between, 0.35 in a car (every blast's rule).
--         More than all of a full health at the middle: the one thing of theirs that kills
--         outright ("a devastating explosion"), which is why it takes five seconds and shows.
--   The fire   BOMB_FIRE_WAIT seconds on, green fire runs out from the middle over the ground the
--         blast covered (BOMB_FIRE_RUSH studs a second), then creeps on at BOMB_FIRE_SPREAD till it
--         covers BOMB_FIRE_AREA times the blast's area (its radius × √2) and stops. It's patches,
--         BOMB_FIRE_SPOT studs round each, on a grid BOMB_FIRE_GRID apart: on ground it has a clear
--         line to from the middle (never through a wall, so never into a house whose wall's
--         whole), on nothing that moves (no car, police or anyone's). It burns a player on foot
--         in a patch BOMB_FIRE_BURN times what the game's fire does (Flame.PlayerBurn), nobody
--         else: no officer, no car's heat, no loot. All of it goes out BOMB_FIRE_LIFE seconds
--         after the blast (the last BOMB_FIRE_FADE dying down); at most BOMB_FIRE_FIELDS burn at
--         once (the oldest goes out). Creatures keep out of it (server/Steer's GroundFire).
-- PRISM_BOMB = false: no unit ever has one.
--
--   Launchers.GUNS                    its guns' rows for CopTiers' GUNS (kind "rocket", kind "bomb")
--   Launchers.seats(truck) -> { seat }   the seats more a tier 5 crew gets (CopTiers.crew)
--   Launchers.recruit(tac, member)    an officer's own state, into his tac (CopTiers.recruit)
--   Launchers.bind(kit)               CopTiers' helpers (as Prism's, and blast)
--   Launchers.fight(o, p, r, d, t) -> boolean   his whole tick with his weapon (CopTiers.fight)
--   Launchers.advance(o, p, r, goal, t) -> (goal, pace)   where he stands (CopTiers.advance)
--   Launchers.clear()                 a heist's end
--   Launchers.debug(d)                career rocket [on | off | chance | fire]
--                                     career bomb [on | off | chance | fire | <studs> | patch | bonk | kill]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: what Armor leaves of this)
local Dodge = require(script.Parent.Parent.Parent.Dodge) -- (the dodge roll: plasma fire takes nothing off someone mid-roll)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)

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

local PRISM_BOMB = true -- false: no unit ever has a plasma bomb officer
local BOMB_CHANCE = 0.4 -- of a tier 5 unit having one (never two; rolled apart from the rocket)
local BOMB_SIGHT = 2.5 -- × an officer's own sight (60 studs lit): his launcher's
local BOMB_HOLD = 45 -- studs off them he stands
local BOMB_GIVE = 13 -- studs nearer than his hold before he backs off
local BOMB_SLACK = 10 -- ...and further than it before he comes in
local BOMB_CLOSE = 26 -- studs his hold closes to while he can't see them
local BOMB_MIN = 18 -- studs: nearer than this he won't charge it (or goes on charging)
local BOMB_RANGE = 70 -- ...nor from further
-- "the plasma launcher takes like 5 seconds for them to charge it"
local BOMB_CHARGE = 5 -- seconds, the green round him growing all the while
local BOMB_LOSE = 1.5 -- seconds out of his sight in that time that call it off
local BOMB_RETRY = 3 -- seconds after one called off before he charges again
local BOMB_RELOAD = 20 -- seconds after one fired before he charges again...
local BOMB_JITTER = 6 -- ...and up to this many more
local BOMB_PACE = 36 -- studs a second over the ground, lobbed
local BOMB_AIR_MIN = 1.1 -- seconds in the air at the least...
local BOMB_AIR_MAX = 2 -- ...and at the most
local BOMB_FALL = 60 -- studs/s²: how it falls (the world's own is 196: this is a slow, high lob)
local BOMB_TOUCH = 3 -- studs from its path that it's met someone
-- "a devastating explosion with a huge aoe" ... "that's if the main blast didnt take you out"
local BOMB_RADIUS = 32 -- studs it reaches a player (a grenade: 12; a plasma grenade: 24)
local BOMB_CENTRE = 1.2 -- of a player's max health at its middle: more than all of it
local BOMB_EDGE = 0.15 -- ...falling evenly to this at BOMB_RADIUS (all of it inside 6 studs)
-- "green plasma residual fires in the area it striked that linger for a minute and can burn you
-- twice as bad as regular fire" ... "maybe it could spread slowly over two times the area of the
-- blast"
local BOMB_FIRE_AREA = 2 -- × the blast's area it ends up covering (its radius × √2: 45 studs)
local BOMB_FIRE_WAIT = 1.5 -- seconds after the blast before the first of it lights
local BOMB_FIRE_RUSH = 12 -- studs a second it runs out over the blast's own ground
local BOMB_FIRE_SPREAD = 0.6 -- ...and creeps on past it (13 studs more: 22 s)
local BOMB_FIRE_LIFE = 60 -- seconds after the blast that all of it's out
local BOMB_FIRE_FADE = 4 -- ...the last of them dying down
local BOMB_FIRE_BURN = 2 -- × the game's fire to a player stood in it (Flame.PlayerBurn 10 hp/s: 20)
local BOMB_FIRE_GRID = 12 -- studs between its patches...
local BOMB_FIRE_SPOT = 4 -- ...and round each that burn: two fifths of the ground, with ways between them
local BOMB_FIRE_FIELDS = 2 -- of them burning at once (a third puts the oldest out)

-- How each stands off (Launchers.advance).
local STAND: { [string]: { hold: number, give: number, slack: number, close: number } } = {
	rocket = { hold = ROCKET_HOLD, give = ROCKET_GIVE, slack = ROCKET_SLACK, close = ROCKET_CLOSE },
	bomb = { hold = BOMB_HOLD, give = BOMB_GIVE, slack = BOMB_SLACK, close = BOMB_CLOSE },
}

Launchers.GUNS = {
	Bomb = {
		kind = "bomb",
		gun = "Bomb",
		damage = 0,
		range = 0, -- (no rounds: Cops' own shot never fires)
		reach = BOMB_RANGE,
		gap = BOMB_RELOAD,
		jitter = BOMB_JITTER,
		sight = BOMB_SIGHT,
	},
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
local lastBomb: string? = nil -- (career bomb: the last charge, and the last blast)
-- The officers charging a bomb now (and when each began: career bomb), and the green fires burning
-- (the oldest first). `watch` runs while there's either, and not otherwise.
local charging: { [any]: number } = {}
local fields: { any } = {}
local watching = false
local fireParams = RaycastParams.new()
fireParams.FilterType = Enum.RaycastFilterType.Exclude
fireParams.IgnoreWater = true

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
	if PRISM_BOMB and has("bomb", BOMB_CHANCE) then
		-- (The other side of them from the rocket, when there's both.)
		table.insert(out, { gun = "Bomb", role = "far", side = if truck % 2 == 0 then -1 else 1, launcher = "bomb" })
	end
	return out
end

function Launchers.recruit(tac: any, m: any)
	tac.launcher = m.launcher
	tac.mobile = false -- (he stops to aim: nothing of the unit's that's fired on the move is his)
	tac.hold = (STAND[m.launcher] or STAND.rocket).hold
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
	local S = STAND[tac.launcher] or STAND.rocket
	local me = o.root.Position
	local dt = math.clamp(t - (tac.holdAt or t), 0, 0.5)
	tac.holdAt = t
	local seen = r ~= nil and t - o.lastSeenAt < 1
	if seen then
		tac.hold = math.min(S.hold, tac.hold + ROCKET_OUT * dt)
	else
		tac.hold = math.max(S.close, tac.hold - ROCKET_IN * dt)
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
	if d < tac.hold - S.give then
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
	if d > tac.hold + S.slack then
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
		local to = K.ground(goal + turned(bearing, tac.side * ROCKET_STEP) * math.max(d, tac.hold - S.give + 4))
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

-- The plasma bomb ---------------------------------------------------------------------------------------

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

-- A patch of the green fire, at `a` (unlit: Enabled goes on as the fire gets to it).
local function greenFire(a: Attachment, rates: { [ParticleEmitter]: number })
	local e = Instance.new("ParticleEmitter")
	e.Name = "PlasmaFire"
	e.Texture = "rbxasset://textures/particles/fire_main.dds" -- (built in: server/Flame's own)
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(170, 255, 190)),
		ColorSequenceKeypoint.new(0.3, Color3.fromRGB(50, 255, 115)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 150, 70)),
	})
	e.LightEmission = 0.75
	e.LightInfluence = 0
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.8),
		NumberSequenceKeypoint.new(0.25, 3.8),
		NumberSequenceKeypoint.new(1, 0.9),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.2, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.7, 1.1)
	e.Speed = NumberRange.new(5, 9)
	e.SpreadAngle = Vector2.new(22, 22)
	e.Acceleration = Vector3.new(0, 5, 0)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Rotation = NumberRange.new(0, 360)
	e.Rate = 18
	e.Enabled = false
	e.Parent = a
	rates[e] = e.Rate
	-- (What makes it plasma and not paint: hard white-green sparks that jump off it.)
	local s = Instance.new("ParticleEmitter")
	s.Name = "PlasmaSparks"
	s.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	s.Color = ColorSequence.new(Color3.fromRGB(215, 255, 230))
	s.LightEmission = 1
	s.LightInfluence = 0
	s.Size = seq(0.55, 0)
	s.Lifetime = NumberRange.new(0.25, 0.6)
	s.Speed = NumberRange.new(6, 16)
	s.SpreadAngle = Vector2.new(70, 70)
	s.Acceleration = Vector3.new(0, -12, 0)
	s.Drag = 2
	s.Rate = 5
	s.Enabled = false
	s.Parent = a
	rates[s] = s.Rate
end

-- The green fire the blast at `pos` leaves: its patches laid out now (where there's ground it has a
-- clear line to from the middle, on nothing that moves), lit as the fire gets to each (burnFields).
local function ignite(pos: Vector3)
	local K = T.K
	fireParams.FilterDescendantsInstances = K.bodies()
	local under = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -16, 0), fireParams)
	if not under then
		return -- (it went off over nothing: no ground to burn)
	end
	local centre = under.Position
	local eye = centre + Vector3.new(0, 2.5, 0)
	local reach = BOMB_RADIUS * math.sqrt(BOMB_FIRE_AREA)
	while #fields >= BOMB_FIRE_FIELDS do
		fields[1].part:Destroy()
		table.remove(fields, 1)
	end
	local part = Instance.new("Part")
	part.Name = "PlasmaFire"
	part.Size = Vector3.new(1, 1, 1)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.CFrame = CFrame.new(centre + Vector3.new(0, 0.5, 0))
	local rates: { [ParticleEmitter]: number } = {}
	local spots: { any } = {}
	local row = BOMB_FIRE_GRID * 0.866
	local n = math.ceil(reach / row)
	for j = -n, n do
		for i = -n - 1, n + 1 do
			local x = (i + (if j % 2 == 0 then 0 else 0.5)) * BOMB_FIRE_GRID + rng:NextNumber(-2, 2)
			local z = j * row + rng:NextNumber(-2, 2)
			local d = math.sqrt(x * x + z * z)
			if d <= reach then
				local hit = workspace:Raycast(centre + Vector3.new(x, 5, z), Vector3.new(0, -9, 0), fireParams)
				if
					hit
					and hit.Instance.Anchored
					and hit.Normal.Y > 0.7
					and math.abs(hit.Position.Y - centre.Y) <= 3.5
					and (
						d < 3
						or workspace:Raycast(eye, hit.Position + Vector3.new(0, 2.5, 0) - eye, fireParams) == nil
					)
				then
					local a = Instance.new("Attachment")
					a.Name = "Patch"
					a.Parent = part
					a.WorldPosition = hit.Position + Vector3.new(0, 0.4, 0)
					greenFire(a, rates)
					table.insert(spots, { at = hit.Position, d = d, a = a })
				end
			end
		end
	end
	table.sort(spots, function(a: any, b: any): boolean
		return a.d < b.d
	end)
	-- (Its light: one over the middle, and one on every sixth patch. client/Flame flickers them.)
	local function glow(parent: Instance, range: number, bright: number): PointLight
		local l = Instance.new("PointLight")
		l.Name = "PlasmaLight"
		l.Color = Color3.fromRGB(60, 255, 120)
		l.Range = range
		l.Brightness = bright
		l.Shadows = false
		l.Enabled = false
		l:SetAttribute("Base", bright)
		CollectionService:AddTag(l, "FlameLight")
		l.Parent = parent
		return l
	end
	local over = Instance.new("Attachment")
	over.Name = "LightAt"
	over.Position = Vector3.new(0, 6, 0)
	over.Parent = part
	local lights = { glow(over, 60, 3) }
	for i, s in spots do
		if i % 6 == 0 then
			s.light = glow(s.a, 28, 2.6)
			table.insert(lights, s.light)
		end
	end
	for name, id in { Crackle = Sounds.FlameCrackle, Hum = Sounds.TeslaHum } do
		if id and id ~= "" then
			local s = Instance.new("Sound")
			s.Name = name
			s.SoundId = id
			s.Looped = true
			s.Volume = if name == "Hum" then 0.3 else 0.55
			s.PlaybackSpeed = if name == "Hum" then 0.8 else 0.5
			s.RollOffMinDistance = 16
			s.RollOffMaxDistance = 170
			s.Parent = part
		end
	end
	part:SetAttribute("Radius", reach) -- (creatures keep out of all it'll come to: server/Steer)
	CollectionService:AddTag(part, "GroundFire")
	part.Parent = workspace
	table.insert(fields, {
		part = part,
		at = centre,
		born = os.clock(),
		tick = os.clock(),
		reach = reach,
		lit = 0,
		next = 1,
		spots = spots,
		rates = rates,
		lights = lights,
	})
	T.used("plasma fires lit")
	T.used("plasma fire: patches laid", #spots)
end

-- Four times a second while any of it burns: the fire's got this far, it's this near its end, and
-- whoever's stood in a patch burns (once, however many fires lie over one another there).
local function burnFields(now: number)
	local Flame = T.K.flame()
	local rate = ((Flame and Flame.PlayerBurn) or 10) * BOMB_FIRE_BURN
	local burnt: { [Player]: boolean } = {}
	for i = #fields, 1, -1 do
		local f = fields[i]
		local age = now - f.born
		if age >= BOMB_FIRE_LIFE or not f.part.Parent then
			f.part:Destroy()
			table.remove(fields, i)
			continue
		end
		local dt = math.clamp(now - f.tick, 0, 0.5)
		f.tick = now
		-- (How far out it's lit: nothing, then over the blast's own ground, then creeping on.)
		local rushed = BOMB_FIRE_WAIT + BOMB_RADIUS / BOMB_FIRE_RUSH
		local lit = 0
		if age > rushed then
			lit = math.min(BOMB_RADIUS + (age - rushed) * BOMB_FIRE_SPREAD, f.reach)
		elseif age > BOMB_FIRE_WAIT then
			lit = (age - BOMB_FIRE_WAIT) * BOMB_FIRE_RUSH
		end
		f.lit = lit
		if not f.started and lit > 0 then
			f.started = true
			for _, l in f.lights do
				if l.Parent == f.part:FindFirstChild("LightAt") then
					l.Enabled = true
				end
			end
			for _, s in f.part:GetChildren() do
				if s:IsA("Sound") then
					s:Play()
				end
			end
		end
		while f.next <= #f.spots and f.spots[f.next].d <= lit do
			local s = f.spots[f.next]
			f.next += 1
			for _, e in s.a:GetChildren() do
				if e:IsA("ParticleEmitter") or e:IsA("PointLight") then
					e.Enabled = true
				end
			end
		end
		local left = BOMB_FIRE_LIFE - age
		local k = math.clamp(left / BOMB_FIRE_FADE, 0, 1)
		if k < 1 then
			for e, base in f.rates do
				e.Rate = base * k
			end
			for _, l in f.lights do
				local base = (if l.Range > 40 then 3 else 2.6) * k
				l:SetAttribute("Base", base)
				l.Brightness = base
			end
		end
		if k <= 0.3 or f.next == 1 then
			continue
		end
		for _, p in Players:GetPlayers() do
			local c = p.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if
				not (h and r and r:IsA("BasePart"))
				or burnt[p]
				or h.Health <= 0
				or h.SeatPart
				or p:GetAttribute("Status") ~= "Alive"
				or p:GetAttribute("Hidden")
			then
				continue
			end
			local pos = r.Position
			local far = lit + BOMB_FIRE_SPOT
			local ox, oz = pos.X - f.at.X, pos.Z - f.at.Z
			if ox * ox + oz * oz > far * far then
				continue
			end
			for j = 1, f.next - 1 do
				local off = pos - f.spots[j].at
				if
					off.Y > -2
					and off.Y < 7
					and off.X * off.X + off.Z * off.Z < BOMB_FIRE_SPOT * BOMB_FIRE_SPOT
					and not Dodge.refuse(p, "Fire", true) -- (mid dodge roll, server/Dodge)
				then
					local amount = Perks.taken(p, rate * dt) -- (Shared.CareerPerks' Armor: its share off it)
					if amount >= h.Health then
						p:SetAttribute("DeathCause", "Burned")
					end
					h:TakeDamage(amount)
					burnt[p] = true
					T.used("plasma fire: hp taken", amount)
					T.used("plasma fire: seconds someone stood in it", dt)
					break
				end
			end
		end
	end
end

-- His charge is over before its time (`why`: what's counted, and the clients told), or done (nil).
local function chargeOff(o: any, why: string?)
	if o.tac.chargeUntil then
		o.tac.chargeUntil = nil
		charging[o] = nil
		if why then
			T.used("bomb charges " .. why)
			lastBomb = "the last charge was " .. why
			Net.Event:FireAllClients("CareerEnergy", "aimEnd", o.model)
		end
	end
end

-- Runs while anyone's charging or anything burns (four times a second), and not otherwise: a
-- charge ended by what's happened to him (his own tick isn't run while he's down), the fires.
local function watch()
	if watching then
		return
	end
	watching = true
	task.spawn(function()
		while next(charging) ~= nil or #fields > 0 do
			local t = T.K.now()
			for o in charging do
				if o.state == "Dead" or not o.model.Parent then
					chargeOff(o, "ended by his death")
				elseif Bystanders.isDown(o.model) then
					o.nextShot = t + BOMB_RETRY
					chargeOff(o, "ended by a knock-down")
				elseif not o.tac.chargeUntil or t > o.tac.chargeUntil + 1 then
					chargeOff(o, "called off") -- (he's off after someone else, or back to the truck)
					charging[o] = nil
				end
			end
			T.try("the plasma fires", burnFields, os.clock())
			task.wait(0.25)
		end
		watching = false
	end)
end

-- The bomb's blast at `pos`, and the fire after it.
local function goOff(pos: Vector3)
	local G = T.K.sibling("Grenades")
	local reach = (G and G.PlayerRadius) or 12
	blast(pos, { share = BOMB_CENTRE, edge = BOMB_EDGE, scale = BOMB_RADIUS / reach }, "bomb blasts")
	Net.Event:FireAllClients("CareerEnergy", "bomb", pos, BOMB_RADIUS)
	T.try("a plasma fire", ignite, pos)
	watch()
end

local function fireBomb(o: any, p: Player)
	local K = T.K
	local r = K.rootOf(p)
	if not r or not o.model.Parent then
		return
	end
	-- (Its mark: the ground where they stand as it leaves.)
	local mark = r.Position - Vector3.new(0, 2.6, 0)
	K.face(o, mark)
	local from = K.muzzle(o, mark)
	local off = mark - from
	local air = math.clamp(flat(off).Magnitude / BOMB_PACE, BOMB_AIR_MIN, BOMB_AIR_MAX)
	local vel = flat(off) / air + Vector3.new(0, (off.Y + 0.5 * BOMB_FALL * air * air) / air, 0)
	T.used("bombs fired")
	Prism.launch(from, vel, {
		gravity = BOMB_FALL,
		life = air + 1.5,
		touch = BOMB_TOUCH,
		look = "bomb",
		onEnd = function(pos: Vector3, hit: Player?)
			if hit then
				T.used("bombs that met someone in the air")
			end
			local now_ = K.rootOf(p)
			lastBomb = string.format(
				"the last bomb went off %.0f studs from its mark%s, %.0f from them, %.1f s after it left",
				(pos - mark).Magnitude,
				if hit then " (on someone)" else "",
				if now_ then (pos - now_.Position).Magnitude else -1,
				air
			)
			goOff(pos + Vector3.new(0, 0.6, 0)) -- (off the ground it struck)
		end,
	})
end

-- His tick with the bomb launcher (Launchers.fight's, for kind "bomb").
local function bombFight(o: any, p: Player, r: BasePart, d: number, t: number): boolean
	local K = T.K
	local tac = o.tac
	local w = o.spec.g
	local seen = t - o.lastSeenAt < 0.4
	if tac.chargeUntil then
		if seen then
			tac.chargeSeen = t
		end
		if t - tac.chargeSeen > BOMB_LOSE or d < BOMB_MIN then
			-- (Called off: they're out of his sight, or on top of him.)
			o.nextShot = t + BOMB_RETRY
			chargeOff(o, "called off")
			return false
		end
		K.stand(o)
		K.face(o, r.Position)
		K.muzzle(o, r.Position)
		if t >= tac.chargeUntil then
			T.used("bomb charges: seconds", t - (charging[o] or t))
			chargeOff(o, nil)
			o.nextShot = t + w.gap + rng:NextNumber(0, w.jitter)
			o.holdUntil = t + 0.8
			fireBomb(o, p)
		end
		return true
	end
	if seen and t >= o.nextShot and d >= BOMB_MIN and d <= w.reach then
		tac.chargeUntil, tac.chargeSeen = t + BOMB_CHARGE, t
		charging[o] = t
		K.stand(o)
		K.face(o, r.Position)
		K.muzzle(o, r.Position)
		T.used("bomb charges")
		Net.Event:FireAllClients("CareerEnergy", "charge", o.model, BOMB_CHARGE, "bomb")
		watch()
		return true
	end
	return false
end

-- His whole tick with the launcher after `p`, `d` studs off (CopTiers.fight). True: it took his
-- tick (he's aiming). False: nothing to fire at from here; CopTiers.advance says where he goes.
function Launchers.fight(o: any, p: Player, r: BasePart, d: number, t: number): boolean
	local K = T.K
	local tac = o.tac
	local w = o.spec.g
	if not K.wanted[p] or p:GetAttribute("CareerDowned") then
		if tac.chargeUntil then
			chargeOff(o, "called off")
		end
		return false
	end
	if w.kind == "bomb" then
		return bombFight(o, p, r, d, t)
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
	table.clear(charging)
	for _, f in fields do
		f.part:Destroy()
	end
	table.clear(fields)
	lastEnd, lastBomb = nil, nil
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
	--   night career bomb           every bomb officer out (his state, how far off, charging or how long till
	--                               he can), what's been charged, fired and burnt tonight, and the fires burning
	--   night career bomb on | off | chance   every tier 5 unit to come has one / none has / BOMB_CHANCE
	--   night career bomb fire      the nearest one charges now, wherever he is, and fires at you
	--   night career bomb <studs>   the bomb's blast and its fire, that far in front of you, now
	--   night career bomb patch     a patch of the police's ordinary fire under you (20 s), to stand in beside it
	--   night career bomb bonk | kill   the nearest bomb officer is knocked off his feet as a blow would / killed
	d.bomb = function(player: Player, arg: any): string
		if not PRISM_BOMB then
			return "PRISM_BOMB is off"
		end
		local K = T.K
		local a = string.lower(tostring(arg or ""))
		if a == "on" or a == "off" then
			force.bomb = a == "on"
			return "every tier 5 unit to come has " .. (if a == "on" then "a plasma bomb officer" else "none")
		elseif a == "chance" then
			force.bomb = nil
			return string.format("a tier 5 unit to come has one %d times in a hundred", BOMB_CHANCE * 100)
		end
		local r = K.rootOf(player)
		if not r then
			return "no character"
		end
		local t = K.now()
		if tonumber(a) then
			local look = flat(r.CFrame.LookVector)
			look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
			local at = K.ground(r.Position + look * math.clamp(tonumber(a) :: number, 0, 200))
			local hp, max = healthOf(player)
			goOff(at + Vector3.new(0, 0.6, 0))
			local after = healthOf(player)
			return string.format(
				"a bomb went off %.1f studs from you: %.1f%% of your max health taken (%.0f of %.0f)",
				(at + Vector3.new(0, 0.6, 0) - r.Position).Magnitude,
				(hp - after) / math.max(max, 1) * 100,
				hp - after,
				max
			)
		end
		if a == "patch" then
			local Flame = K.flame()
			if not Flame then
				return "no Flame"
			end
			Flame.patch(K.ground(r.Position), nil, { hurt = true, police = true, life = 20 })
			return string.format("a patch of the police's ordinary fire under you: %g hp/s", Flame.PlayerBurn or -1)
		end
		local rows, best, bestD = {}, nil, math.huge
		for _, o in K.officers do
			if o.tac and o.tac.launcher == "bomb" and K.canTask(o) then
				local dist = flat(o.root.Position - r.Position).Magnitude
				if dist < bestD then
					best, bestD = o, dist
				end
				table.insert(
					rows,
					string.format(
						"#%d hp%g %s%s %.0f studs off (hold %.0f) seen %.1fs ago, %s",
						o.unit.id,
						o.hp,
						o.state,
						if Bystanders.isDown(o.model) then " DOWN" else "",
						dist,
						o.tac.hold or 0,
						math.min(t - o.lastSeenAt, 99),
						if o.tac.chargeUntil
							then string.format("CHARGING, fires in %.1fs", math.max(o.tac.chargeUntil - t, 0))
							else string.format("can charge in %.1fs", math.max(o.nextShot - t, 0))
					)
				)
			end
		end
		if a == "bonk" or a == "kill" then
			if not best then
				return "no bomb officer out (career bomb on, then career earn 5)"
			end
			local was = if best.tac.chargeUntil
				then string.format("%.1f s into a charge", BOMB_CHARGE - (best.tac.chargeUntil - t))
				else "not charging"
			if a == "kill" then
				-- (As career killcop does it: rifle rounds till he's dead, his field and plate in the way.)
				local n = 0
				while best.state ~= "Dead" and n < 600 do
					n += 1
					best.tac.as = Config.Guns.Rifle
					Bystanders.shot(best.model, r.Position, player, nil, false)
					best.tac.as = nil
				end
				was ..= string.format(" (%d rifle rounds)", n)
			else
				Bystanders.bonk(best.model, r.Position, player, Vector3.new(0, 10, 0))
			end
			return "the nearest bomb officer, " .. was .. ", was " .. (if a == "kill" then "killed" else "knocked down")
		end
		if a == "fire" then
			if not best then
				return "no bomb officer out (career bomb on, then career earn 5)"
			end
			best.tac.chargeUntil, best.tac.chargeSeen = t + BOMB_CHARGE, t + BOMB_CHARGE -- (whatever he sees)
			charging[best] = t
			K.face(best, r.Position)
			K.muzzle(best, r.Position)
			T.used("bomb charges")
			Net.Event:FireAllClients("CareerEnergy", "charge", best.model, BOMB_CHARGE, "bomb")
			watch()
			task.delay(BOMB_CHARGE, function()
				if best.tac.chargeUntil and K.canTask(best) and not Bystanders.isDown(best.model) then
					T.used("bomb charges: seconds", K.now() - (charging[best] or K.now()))
					chargeOff(best, nil)
					best.nextShot = K.now() + BOMB_RELOAD
					fireBomb(best, player)
				end
			end)
			return string.format("he charges it from %.0f studs, and fires in %.1f s", bestD, BOMB_CHARGE)
		end
		local counts = T.counts()
		local tally = {}
		for _, k in
			{
				"bomb charges",
				"bomb charges called off",
				"bomb charges ended by a knock-down",
				"bomb charges ended by his death",
				"bomb charges: seconds",
				"bombs fired",
				"bombs that met someone in the air",
				"bomb blasts that caught someone",
				"bomb blasts: % of max health taken",
				"plasma fires lit",
				"plasma fire: patches laid",
				"plasma fire: hp taken",
				"plasma fire: seconds someone stood in it",
			}
		do
			table.insert(tally, string.format("%s %.4g", k, counts[k] or 0))
		end
		local burning = {}
		for _, f in fields do
			table.insert(
				burning,
				string.format(
					"a fire %.0f s old, lit %.1f of %.1f studs out, %d of %d patches, %.0f studs from you",
					os.clock() - f.born,
					f.lit,
					f.reach,
					f.next - 1,
					#f.spots,
					flat(f.at - r.Position).Magnitude
				)
			)
		end
		return (if #rows > 0 then table.concat(rows, " · ") else "no bomb officer out")
			.. " · "
			.. table.concat(tally, ", ")
			.. (if #burning > 0 then " · " .. table.concat(burning, "; ") else " · nothing burning")
			.. (if lastBomb then " · " .. lastBomb else "")
			.. (if force.bomb ~= nil then " · every unit to come: " .. (if force.bomb then "one" else "none") else "")
	end
end

return Launchers
