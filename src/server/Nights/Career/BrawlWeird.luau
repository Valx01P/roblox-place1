-- ModuleScript → Server.Nights.Career.BrawlWeird
-- The town brawl's weird guns (the switch, the rows and every number: Shared.CareerBrawlWeird;
-- 2026-12-17, the owner: "some guns in brawl mode that are weird ... curved shoots ... richotchet
-- off the ground ... explode them on command mid air ... circular energy discs ... a trail mid air
-- that persists for 1 minute ... reflects upward as a wide spread into a ton of bullets ... energy
-- beams in all directions that try and go towards the player", "a massive ball of energy ...
-- persists for 5 seconds until it automatically blows up", "giant laser donuts like Os, so in
-- theory a player could fly thru them", "a floating laser bomb, that is like a cube and shoots a
-- laser from every side ... activate them ... and they start spinning", "shoots triangles rapidly
-- and as they get further in distance they expand ... a triangle hole in them", "an automatic
-- homing rocket launcher for middair ... it can be dodged though", "another 5 sec charge and it
-- shoots a giant plasma bomb into the sky that hoves for a second that explodes and releases dozens
-- of smaller plasma bombs ... covering a huge area of the sky for a minute"). Listed in
-- Career's PARTS only while that switch and the brawl are on, after Career/Brawl. Nothing here
-- touches the first five (Career/BrawlGuns): this is its own part, with its own loan, event and
-- debug command.
--
-- Whose they are. A fighter has them for exactly as long as Career/Brawl has them enrolled: this
-- follows the player's "Brawl" attribute and sets or clears each "Gear_<Id>" with it. The rows
-- aren't in Config.Gear: no store sells one, no save holds one, a tester isn't handed one. In the
-- hand: a model from Career/BrawlWeirdLooks; a still copy of each in ReplicatedStorage.ItemModels
-- is the hotbar square's picture.
--
-- What a shot does (server/Gun.use has checked the click and its cooldown, then calls the row's
-- hook, Gun.arsenalFor by its Arsenal word). Nothing happens with no brawl on. Every hit is
-- Career/Brawl's with the shooter named (Brawl.hit, Brawl.splash, Brawl.hurt) over Brawl.rivals:
-- none can reach its owner, and the brawl's own rules (the shield, a dodge, a fallen fighter)
-- hold for all of them. They hurt fighters (and a rival's turret) only.
-- Nothing in the air is a part or has physics: each thing is a few numbers in a table here,
-- stepped on Heartbeat while there's any, and the clients draw them. A rival is their body's
-- middle (its root); the world is one ray against whatever is solid (wallParams).
--   the swerve gun      a round stepped along its way, turned after a rival; it ends on the first
--                       rival within Touch of the step, on a wall or at its time
--   the ricochet laser  cast when it's fired: a leg to the first wall, then off it (a mirror's
--                       way, leant toward the nearest rival in sight of the spot), up to Bounces
--                       times; every rival within Touch of a leg, once
--   the popper          an orb's whole line is cast once when it's fired (it stays on what that
--                       found); it bursts on a rival it comes within Touch of, or on the command:
--                       "Drive" { career = "Weird", pop = true }, taken only with the gun in hand
--   the disc launcher   a disc's line cast once; every step each rival within its rim of the
--                       stretch it crossed takes it, once a disc; it goes on through them
--   the trail gun       a line cast once and kept Hang seconds; a rival whose own step came
--                       within Touch of what's been drawn of it takes a tick
--   the geyser          the bolt cast when it's fired; where it lands, Bullets lines off that
--                       surface, each cast once; their front is stepped out along them
--   the swarm           Beams heads stepped as the swerve gun's rounds, straight at first
--   the fuse orb        a point that slows to a stop along a line cast once; at its time, a blast
--                       (Brawl.splash) and Shards lines cast once and stepped as the geyser's fan
--   the ring laser      a ring's line cast once; every step each rival's own step is set against
--                       the ring's (`outlineGap`): on the tube, once a ring; in the hole, nothing
--   the triangle laser  the ring laser's code with another outline: three bars, their size by how
--                       far the triangle has flown (Shared's triRadius), not by its age
--   the laser cubes     a cube's line cast once; at rest, every step each rival's own step is set
--                       against its six beams as they turned in that step (`beamGap`, by Shared's
--                       cubeTurn), and a ray from the cube to a rival a beam is on asks for a wall
--                       between them. Set off by the popper's command with the cube gun in hand
--   the homing launcher a rocket stepped as the swerve gun's rounds, turned after the one fighter
--                       it locked on as it left, with only so much turning in it (Shared's
--                       `steer`); it bursts (Brawl.splash) on the first rival within Touch of
--                       the step, on a wall, or at its time
--   the plasma bomb     the hook is called for as long as the button's held, and that is the charge:
--                       begun by the first call, kept by each one after it, lost when they stop,
--                       and at its time the giant ball leaves: the fuse orb's stepping to where it
--                       hovers, then a burst (Brawl.splash) and a field of points, the small bombs.
--                       Every step each rival in a field is set against its points (one within
--                       Trip goes off), and the waves go off by Shared's `fieldAt`; a small bomb's
--                       blast is Brawl.splash, asked only with a rival in its reach
-- Switching guns changes none of it: what's out is the fighter's, whatever is in their hand. Only
-- firing a gun, and the popper's command, ask which gun that is.
-- Caps (a fighter's own oldest goes out to make room, unless said): 54 rounds of the swerve
-- gun's, 44 orbs, 20 discs, 12 lines (48 of everyone's), 80 swarm heads, 4 fuse orbs (a fifth
-- sets the oldest off), 48 rings, 12 cubes, 52 triangles, 24 rockets (the oldest bursts where it
-- is): what a fighter firing flat out puts in the air in the time one of them takes to cross the
-- town. And 3 plasma fields, 64 small bombs each (a fourth burst ends the oldest).
-- What's in the air is dropped at a job's start and end and whenever the brawl isn't on.
--
-- To the clients (Net.Event, kind Shared.CareerBrawlWeird.Event; client Career/BrawlWeird draws
-- them from fixed pools). `shooter` nil: the debug command's stand-in shooters.
--   "swerve", id, shooter?, from, way, target?
--   "swarm", firstId, shooter?, from, { ways }, target?        (ids firstId, firstId + 1, ...)
--   "rocket", id, shooter?, from, way, target?                 (who it locked on, if anyone)
--   "aims", { id, target or false, ... }                       (who a round, a head or a rocket turns
--                                                              after now)
--   "ends", { id, at, onSomeone, ... }                         (rounds and heads that ended; a rocket
--                                                              that burst, there)
--   "rico", shooter?, { the muzzle, each bounce, the end }, { where it struck someone }
--   "orb", id, shooter?, from, way, length                     "orbEnds", { id, at, burst, ... }
--   "pop", shooter?, { ids }, { where each burst }
--   "disc", id, shooter?, from, way, length                    "discEnd", id
--   "line", id, shooter?, from, way, length, seconds           "lineEnd", id
--   "geyser", shooter?, muzzle, at, turn?, normal?, lengths?   (no turn: the bolt found no surface)
--   "fuse", id, shooter?, from, way, length, gun?, seconds?   (gun, seconds: the plasma bomb's giant
--                                                              ball, and how long until it bursts)
--   "fuseEnd", id, at, { ways }, lengths                       (it blew: the blast and its shots)
--   "charge", id, shooter?, at, when, seconds                  (a plasma bomb's charge begun: `when`
--                                                              is the server's time)
--   "chargeEnd", id, fired, wait                               (lost, or the ball left: then the
--                                                              seconds before the next can begin)
--   "field", id, at, when, { places }                          (giant ball `id` burst at `at`: the
--                                                              small bombs and where each hangs)
--   "pops", { field, bomb, ... }                               (small bombs set off by someone near)
--   "fieldEnd", id, finale                                     (a field over before its time)
--   "ring", id, shooter?, from, way, length, gun?              "ringEnd", id
--                                                              (gun: the row's id when it's not the
--                                                              ring laser's: a triangle)
--   "cube", id, shooter?, from, way, length                    "cubeEnds", { ids }
--   "cubesOn", { id, when, ... }                               (set off: `when` is the server's time,
--                                                              workspace:GetServerTimeNow(), it spins from)
--   "sparks", { at, colour, ... }                              (something of that colour struck someone there)
--   "clear"                                                     (everything is gone)
-- Lengths: a buffer, two bytes a line, whole studs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local W = require(ReplicatedStorage.Shared.CareerBrawlWeird)
-- (The clone ring: a wearer's clones fire these too, as the wearer. What's launched is marked
-- as it goes, `Clones.mark`, and lands as the clone's that launched it, `Clones.run`.)
local Clones = require(ReplicatedStorage.Shared.BrawlClones)
local Looks = require(script.Parent.BrawlWeirdLooks)

local Weird = {}

local ROWS: { any } = W.Rows
local ROW: { [string]: any } = W.Row
local EVENT: string = W.Event
local B: any = Shared.Brawl or {}
local ATTR: string = B.Attr or "Brawl"
local GUN_FRAME = CFrame.Angles(-math.pi / 2, 0, 0) -- (server/Gun's: the gun's frame in the hand)
-- Studs down the aim that a thing leaves the muzzle towards. Far: a shot runs beside the line from
-- the eye, never more than the muzzle's own half stud and a bit off it, from here to the far side
-- of town. (At 300 a line aimed at someone 2,800 studs off passed 5 studs wide of them: seen
-- 2026-12-17.)
local AIM_AT = 1500
local BODY_SLACK = 1.5 -- (Career/Brawl's: a body's middle may be this far past a rim)
local PACE_SLACK = 0.06 -- seconds early a paced gun's next shot is let through (the network's jitter)
local SEEK_GAP = 0.25 -- seconds between two looks for someone to turn after
local WALLS_GAP = 0.5 -- seconds between two lists of what a ray passes
local AIM_CONE = 60 -- degrees of the aim that a swarm's volley looks for its rival in
local OFF_WALL = 0.4 -- studs off a surface that what leaves it starts
local SPARKS = 12 -- sparks told to the clients a step, at the most
local LEAP = 60 -- studs: a rival that moved further than this in a step was put there, not flown

local Game: any = nil
local inited = false
local rng = Random.new()
local job = 0 -- (a job's start and end drop whatever's still out)
local seq = 0
local tips: { [string]: Vector3 } = {} -- (a gun's muzzle in its own frame: BrawlWeirdLooks')
local lattices: { [string]: { Vector3 } } = {}
-- What's out, stepped while there's any.
local homers: { [number]: any } = {} -- the swerve gun's rounds, the swarm's heads and the rockets, by id
local orbs: { [number]: any } = {} -- the popper's
local discs: { [number]: any } = {}
local lines: { any } = {} -- the trail gun's, oldest first
local fans: { any } = {} -- the geyser's fans and the fuse orbs' shots: lines out of a point
local fuses: { [number]: any } = {}
local rings: { [number]: any } = {}
local cubes: { [number]: any } = {}
local fields: { [number]: any } = {} -- the plasma bombs' fields of small bombs, by their giant ball's id
local charges: { [any]: any } = {} -- who → the plasma bomb's charge they hold, or their wait after one
local paced: { [any]: { [string]: number } } = {} -- who → a paced gun's id → when it last fired
local popAt: { [any]: number } = {} -- who → when they last gave the command
local stung: { [any]: number } = {} -- a rival → when a line last burned them
local zapped: { [any]: number } = {} -- a rival → when a cube's beam last burned them
local wasAt: { [BasePart]: Vector3 } = {} -- a rival's root → where it was a step ago (a line's and a ring's sweep)
local wallsAt = 0
local stepConn: RBXScriptConnection? = nil
local storm = 0 -- (the debug command's run: a new one, or `stop`, ends the last)
local lastTrial: any = nil
local tally: { [string]: number } = {}
-- What the clients are told at the end of a step, each one event.
local outEnds: { any } = {}
local outAims: { any } = {}
local outOrbEnds: { any } = {}
local outSparks: { any } = {}
local outCubeEnds: { number } = {}
local outPops: { number } = {}

-- Helpers ----------------------------------------------------------------------------------------------

local function used(what: string, n: number?)
	tally[what] = (tally[what] or 0) + (n or 1)
end

-- Career/Brawl while a brawl is on.
local function brawl(): any?
	local Br = Game and Game.Brawl
	return if Br and Br.on() then Br else nil
end

-- The world alone: not a fighter, a creature or the fire.
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
wallParams.IgnoreWater = true

local function refreshWalls()
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local Br = brawl()
	if Br then
		for _, r in Br.rivals(nil) do
			table.insert(skip, r.model)
		end
	end
	for _, name in { "Minions", "Flames" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	wallParams.FilterDescendantsInstances = skip
	wallsAt = os.clock() + WALLS_GAP
end

-- Something solid between `a` and `b`.
local function walled(a: Vector3, b: Vector3): boolean
	local d = b - a
	if d.Magnitude < 0.5 then
		return false
	end
	return workspace:Raycast(a, d * 0.95, wallParams) ~= nil
end

-- How far `p` is from the stretch `a` to `b`.
local function segDist(a: Vector3, b: Vector3, p: Vector3): number
	local ab = b - a
	local len2 = ab:Dot(ab)
	local k = if len2 > 1e-6 then math.clamp((p - a):Dot(ab) / len2, 0, 1) else 0
	return (p - (a + ab * k)).Magnitude
end

-- Is `p` (a body's middle) cut by a flat disc that flew the stretch `a` to `b`, its face `up`
-- (Shared's DISC_FLAT): within `rim` studs of the stretch to the side, and `flat` over or under.
local function discCuts(a: Vector3, b: Vector3, p: Vector3, up: Vector3, rim: number, flat: number): boolean
	local ab = b - a
	local len2 = ab:Dot(ab)
	local k = if len2 > 1e-6 then math.clamp((p - a):Dot(ab) / len2, 0, 1) else 0
	local off = p - (a + ab * k)
	local high = off:Dot(up)
	return math.abs(high) <= flat and (off - up * high).Magnitude <= rim
end

-- How near the stretch `p1` to `q1` comes to the stretch `p2` to `q2`.
local function segSegDist(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3): number
	local d1, d2, r = q1 - p1, q2 - p2, p1 - p2
	local a, e, f = d1:Dot(d1), d2:Dot(d2), d2:Dot(r)
	if e < 1e-6 then
		return segDist(p1, q1, p2) -- (the second is a point: someone stood still)
	elseif a < 1e-6 then
		return segDist(p2, q2, p1)
	end
	local c, b = d1:Dot(r), d1:Dot(d2)
	local denom = a * e - b * b
	local s = if denom > 1e-6 then math.clamp((b * f - c * e) / denom, 0, 1) else 0
	local t = (b * s + f) / e
	if t < 0 then
		t = 0
		s = math.clamp(-c / a, 0, 1)
	elseif t > 1 then
		t = 1
		s = math.clamp((b - c) / a, 0, 1)
	end
	return ((p1 + d1 * s) - (p2 + d2 * t)).Magnitude
end

-- The first of `rivals` a thing going from `a` to `b` comes within `touch` studs of, and where on
-- its way it's nearest them.
local function touched(rivals: { any }, a: Vector3, b: Vector3, touch: number): (any?, Vector3?)
	local ab = b - a
	local len2 = ab:Dot(ab)
	local best: any, bestK, bestAt = nil, math.huge, nil
	for _, r in rivals do
		local p = r.root.Position
		local k = if len2 > 1e-6 then math.clamp((p - a):Dot(ab) / len2, 0, 1) else 0
		local at = a + ab * k
		if k < bestK and (p - at).Magnitude <= touch then
			best, bestK, bestAt = r, k, at
		end
	end
	return best, bestAt
end

-- `dir` as a mirror lying along `normal` would send it.
local function mirror(dir: Vector3, normal: Vector3): Vector3
	return dir - normal * (2 * dir:Dot(normal))
end

-- Where the gun's muzzle is as the clients hold it: the eyes at `from`, down `look`.
local function muzzleOf(row: any, from: Vector3, look: Vector3): Vector3
	local up = if math.abs(look.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local held = CFrame.lookAt(from, from + look, up) * (W.Holds[row.HoldAs] or W.Holds.Rifle)
	return held:PointToWorldSpace(tips[row.Id] or Vector3.new(0, 0.2, -2))
end

-- ...where something leaves from (that muzzle; the eyes when there's a wall between the two: the
-- barrel's through it), and its way: at what the aim's on, AIM_AT studs out.
local function leave(row: any, from: Vector3, look: Vector3): (Vector3, Vector3)
	local at = muzzleOf(row, from, look)
	if os.clock() >= wallsAt then
		refreshWalls()
	end
	if walled(from, at) then
		return from, look
	end
	return at, (from + look * AIM_AT - at).Unit
end

-- Who an event names as the shooter: the player; nil for the debug command's stand-in shooters.
local function shown(as: any): Player?
	return if typeof(as) == "Instance" then as else nil
end

local function lattice(kind: string, n: number, half: number?): { Vector3 }
	local key = kind .. n .. ":" .. (half or 0)
	local list = lattices[key]
	if not list then
		list = if kind == "cone" then W.cone(n, half or 30) else W.sphere(n)
		lattices[key] = list
	end
	return list
end

local function anyTurn(): CFrame
	return CFrame.Angles(rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, math.pi * 2))
end

local function spark(at: Vector3, colour: string)
	if #outSparks < SPARKS * 2 then
		table.insert(outSparks, at)
		table.insert(outSparks, colour)
	end
end

-- What a step (or a shot) has to tell the clients, each list one event.
local function flush()
	if #outEnds > 0 then
		Net.Event:FireAllClients(EVENT, "ends", outEnds)
		outEnds = {}
	end
	if #outAims > 0 then
		Net.Event:FireAllClients(EVENT, "aims", outAims)
		outAims = {}
	end
	if #outOrbEnds > 0 then
		Net.Event:FireAllClients(EVENT, "orbEnds", outOrbEnds)
		outOrbEnds = {}
	end
	if #outSparks > 0 then
		Net.Event:FireAllClients(EVENT, "sparks", outSparks)
		outSparks = {}
	end
	if #outCubeEnds > 0 then
		Net.Event:FireAllClients(EVENT, "cubeEnds", outCubeEnds)
		outCubeEnds = {}
	end
	if #outPops > 0 then
		Net.Event:FireAllClients(EVENT, "pops", outPops)
		outPops = {}
	end
end

local step: (dt: number) -> ()

local function arm()
	if not stepConn then
		stepConn = RunService.Heartbeat:Connect(function(dt)
			step(dt)
		end)
	end
end

-- Is anyone's plasma bomb charging (not: waiting out the gap after one)?
local function charging(): boolean
	for _, c in charges do
		if not c.waitUntil then
			return true
		end
	end
	return false
end

local function idle(): boolean
	return not next(homers)
		and not next(orbs)
		and not next(discs)
		and not next(fuses)
		and not next(rings)
		and not next(cubes)
		and not next(fields)
		and #lines == 0
		and #fans == 0
		and not charging()
end

-- Everything out gone, here and on every client.
local function drop()
	job += 1
	storm += 1
	local any = not idle()
	table.clear(homers)
	table.clear(orbs)
	table.clear(discs)
	table.clear(lines)
	table.clear(fans)
	table.clear(fuses)
	table.clear(rings)
	table.clear(cubes)
	table.clear(fields)
	table.clear(charges)
	table.clear(zapped)
	table.clear(paced)
	table.clear(popAt)
	table.clear(stung)
	table.clear(wasAt)
	outEnds, outAims, outOrbEnds, outSparks, outCubeEnds = {}, {}, {}, {}, {}
	outPops = {}
	if stepConn then
		stepConn:Disconnect()
		stepConn = nil
	end
	if any then
		Net.Event:FireAllClients(EVENT, "clear")
	end
end

-- The oldest of `list` (id → thing) that is `as`'s (and of `kind`, when one's named), with how
-- many of those there are.
local function oldest(list: { [number]: any }, as: any, kind: string?): (number?, number)
	local first: number? = nil
	local n = 0
	for id, k in list do
		if k.as == as and (kind == nil or k.kind == kind) then
			n += 1
			if not first or id < first then
				first = id
			end
		end
	end
	return first, n
end

-- Rounds and heads that turn ---------------------------------------------------------------------------

-- Is `root` among `rivals` (a rival on their feet)?
local function among(rivals: { any }, root: BasePart?): boolean
	for _, r in rivals do
		if r.root == root then
			return true
		end
	end
	return false
end

-- Who round or head `h` turns after: the one it has while they're still its to have. Else, a
-- round (the swerve gun's) takes whoever is most nearly dead ahead of it within its row's Cone and
-- Seek (who it was aimed at, not whoever stands nearest the muzzle), and a head (the swarm's),
-- which looks every way and any distance, whoever is nearest.
local function seek(h: any, rivals: { any })
	local row = h.row
	local round = h.kind == "swerve"
	local cone = if round then math.cos(math.rad(row.Cone)) else -2
	local far = if round then row.Seek else math.huge
	local best: BasePart? = nil
	local bestScore = math.huge
	for _, r in rivals do
		local rel = r.root.Position - h.pos
		local d = rel.Magnitude
		local ahead = if d < 1 then 1 else rel.Unit:Dot(h.dir)
		if d <= far and ahead >= cone then
			if r.root == h.target then
				return
			end
			local score = if round then -ahead else d
			if score < bestScore then
				best, bestScore = r.root, score
			end
		end
	end
	h.target = best
end

local function homerOut(id: number, at: Vector3, onSomeone: boolean)
	homers[id] = nil
	table.insert(outEnds, id)
	table.insert(outEnds, at)
	table.insert(outEnds, onSomeone)
end

local function swerve(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	local Br = brawl()
	if not Br then
		return
	end
	local start, way = leave(row, from, look)
	way = Game.Gun.spread(way, row.Spread or 0)
	local first, n = oldest(homers, as, "swerve")
	if first and n >= row.Live then
		homerOut(first, homers[first].pos, false)
	end
	seq += 1
	local now = os.clock()
	local h = {
		kind = "swerve",
		by = player,
		as = as,
		row = row,
		pos = start,
		dir = way,
		turn = math.rad(row.Turn),
		turnAt = now,
		die = now + row.Life,
		target = nil :: BasePart?,
		seekAt = now + SEEK_GAP,
		job = job,
	}
	homers[seq] = h
	Clones.mark(h)
	seek(h, Br.rivals(player))
	used("swerve rounds")
	Net.Event:FireAllClients(EVENT, "swerve", seq, shown(as), start, way, h.target)
	arm()
end

local function swarm(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	local Br = brawl()
	if not Br then
		return
	end
	local start, way = leave(row, from, look)
	local n: number = row.Beams
	-- (No more than Live of one fighter's heads in the air: the oldest go out where they are.)
	local _, have = oldest(homers, as, "swarm")
	while have + n > row.Live do
		local first = oldest(homers, as, "swarm")
		if not first then
			break
		end
		homerOut(first, homers[first].pos, false)
		have -= 1
	end
	-- Whose they are to hunt: the rival nearest the aim, else the nearest.
	local target: BasePart? = nil
	local nearest: BasePart? = nil
	local bestDot, nearD = math.cos(math.rad(AIM_CONE)), math.huge
	for _, r in Br.rivals(player) do
		local rel = r.root.Position - start
		local d = rel.Magnitude
		local dot = if d > 1 then rel.Unit:Dot(way) else 1
		if dot > bestDot then
			target, bestDot = r.root, dot
		end
		if d < nearD then
			nearest, nearD = r.root, d
		end
	end
	target = target or nearest
	local turn = anyTurn()
	local ways = table.create(n)
	local now = os.clock()
	local firstId = seq + 1
	for i, line in lattice("sphere", n) do
		local dir = turn:VectorToWorldSpace(line)
		-- (One that would start into the ground or a wall starts off it instead.)
		local wall = workspace:Raycast(start, dir * 30, wallParams)
		if wall then
			dir = mirror(dir, wall.Normal).Unit
		end
		ways[i] = dir
		seq += 1
		homers[seq] = {
			kind = "swarm",
			by = player,
			as = as,
			row = row,
			pos = start,
			dir = dir,
			turn = math.rad(row.Turn),
			turnAt = now + row.Out,
			die = now + row.Life,
			target = target,
			seekAt = now + row.Out,
			job = job,
		}
		Clones.mark(homers[seq])
	end
	used("swarm volleys")
	used("swarm heads", n)
	Net.Event:FireAllClients(EVENT, "swarm", firstId, shown(as), start, ways, target)
	arm()
end

-- The homing launcher --------------------------------------------------------------------------------

-- Who a rocket of `row` leaving `start` down `way` locks on: the rival fighter (not a turret)
-- most nearly on its aim within the row's Cone and in sight, one in the air before one on the
-- ground. nil: nobody (it flies straight).
local function lockOn(Br: any, player: Player, row: any, start: Vector3, way: Vector3): BasePart?
	local cone = math.cos(math.rad(row.Cone))
	local best: BasePart? = nil
	local bestScore = math.huge
	for _, r in Br.rivals(player) do
		local p: Vector3 = r.root.Position
		local rel = p - start
		if rel.Magnitude < 1 or (Br.things and Br.things.is(r.who) ~= nil) then
			continue
		end
		local ahead = rel.Unit:Dot(way)
		if ahead < cone or walled(start, p) then
			continue
		end
		local flying = workspace:Raycast(p, Vector3.new(0, -row.Air, 0), wallParams) == nil
		local score = (if flying then 0 else 10) - ahead
		if score < bestScore then
			best, bestScore = r.root, score
		end
	end
	return best
end

-- Rocket `id` bursts at `at` (`onSomeone`: on a rival, whose middle `at` is).
local function rocketBurst(Br: any, id: number, h: any, at: Vector3, onSomeone: boolean)
	used(if onSomeone then "rockets burst on someone" else "rockets burst on nobody")
	Clones.run(h, Br.splash, h.by, h.row.Id, at, h.row.Radius)
	homerOut(id, at, onSomeone)
end

local function rocket(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	local Br = brawl()
	if not Br then
		return
	end
	local start, way = leave(row, from, look)
	local first, n = oldest(homers, as, "rocket")
	if first and n >= row.Live then
		rocketBurst(Br, first, homers[first], homers[first].pos, false)
	end
	seq += 1
	local now = os.clock()
	local target = lockOn(Br, player, row, start, way)
	homers[seq] = {
		kind = "rocket",
		by = player,
		as = as,
		row = row,
		pos = start,
		dir = way,
		turn = math.rad(row.Turn),
		steer = math.rad(row.Steer), -- (what it has left to turn with)
		turnAt = now,
		die = now + row.Life,
		target = target,
		seekAt = now + SEEK_GAP,
		job = job,
	}
	Clones.mark(homers[seq])
	used("rockets")
	if target then
		used("rockets locked on someone")
	end
	Net.Event:FireAllClients(EVENT, "rocket", seq, shown(as), start, way, target)
	arm()
end

-- The ricochet laser ---------------------------------------------------------------------------------

local function ricochet(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	local Br = brawl()
	if not Br then
		return
	end
	local start, way = leave(row, from, look)
	way = Game.Gun.spread(way, row.Spread or 0)
	local rivals = Br.rivals(player)
	local points: { Vector3 } = { start }
	local hits: { Vector3 } = {}
	local struck: { [any]: boolean } = {}
	local left: number = row.Range
	local pos, dir = start, way
	for leg = 1, row.Bounces + 1 do
		local wall = workspace:Raycast(pos, dir * left, wallParams)
		local stop = if wall then wall.Position else pos + dir * left
		for _, r in rivals do
			if not struck[r.who] and segDist(pos, stop, r.root.Position) <= row.Touch then
				struck[r.who] = true
				used("ricochet beams on someone")
				if leg > 1 then
					used("ricochet bounces on someone")
				end
				Br.hit(player, r.who, row.Id)
				table.insert(hits, r.root.Position)
			end
		end
		table.insert(points, stop)
		left -= (stop - pos).Magnitude
		if not wall or leg > row.Bounces or left < 5 then
			break
		end
		-- Off the surface: as a mirror would send it, leant toward the nearest rival in sight of
		-- the spot.
		local normal = wall.Normal
		local off = stop + normal * OFF_WALL
		local out = mirror(dir, normal).Unit
		local best: Vector3? = nil
		local bestD: number = row.BounceSeek
		for _, r in rivals do
			local gap = r.root.Position - off
			local d = gap.Magnitude
			if
				not struck[r.who]
				and d > 1
				and d < bestD
				and gap:Dot(normal) > 0
				and not walled(off, r.root.Position)
			then
				best, bestD = gap / d, d
			end
		end
		if best then
			out = W.turn(out, best, math.rad(row.Bend))
		end
		if out:Dot(normal) < 0.03 then
			out = (out + normal * (0.06 - out:Dot(normal))).Unit -- (never back into what it left)
		end
		used("ricochet bounces")
		pos, dir = off, out
	end
	used("ricochet shots")
	Net.Event:FireAllClients(EVENT, "rico", shown(as), points, hits)
end

-- The popper -----------------------------------------------------------------------------------------

local function orbAt(o: any): Vector3
	return o.from + o.dir * o.d
end

local function popper(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	if not brawl() then
		return
	end
	local start, way = leave(row, from, look)
	way = Game.Gun.spread(way, row.Spread or 0)
	local full: number = row.Speed * row.Life
	local wall = workspace:Raycast(start, way * full, wallParams)
	local len = if wall then math.max(0, (wall.Position - start).Magnitude - 0.6) else full
	local first, n = oldest(orbs, as)
	if first and n >= row.Live then
		local o = orbs[first]
		orbs[first] = nil
		table.insert(outOrbEnds, first)
		table.insert(outOrbEnds, orbAt(o))
		table.insert(outOrbEnds, false)
	end
	seq += 1
	local now = os.clock()
	orbs[seq] = {
		by = player,
		as = as,
		row = row,
		from = start,
		dir = way,
		len = len,
		t0 = now,
		die = now + row.Life,
		d = 0,
		job = job,
	}
	Clones.mark(orbs[seq])
	used("popper orbs")
	Net.Event:FireAllClients(EVENT, "orb", seq, shown(as), start, way, len)
	arm()
end

-- The command: every orb of `as`'s still out bursts where it is, at once. Each rival takes the
-- nearest one's burst and PopExtra for every other within reach of them, PopMost in all. Returns
-- how many burst.
local function pop(player: Player, as: any): number
	local Br = brawl()
	local row = ROW.BrawlPopper
	if not Br or not row then
		return 0
	end
	local ids: { number } = {}
	local ats: { Vector3 } = {}
	for id, o in orbs do
		if o.as == as and o.job == job then
			table.insert(ids, id)
			table.insert(ats, orbAt(o))
			orbs[id] = nil
		end
	end
	if #ids == 0 then
		return 0
	end
	if shown(as) then
		Br.attacked(player) -- (an attack: the protection they came back with is over)
	end
	if os.clock() >= wallsAt then
		refreshWalls()
	end
	local full: number = (B.Hit and B.Hit[row.Id]) or 0
	local rim: number = (B.Hit and B.Hit[row.Id .. "Rim"]) or full
	for _, r in Br.rivals(player) do
		local p = r.root.Position
		local near, count = math.huge, 0
		for _, at in ats do
			local d = (p - at).Magnitude
			if d <= row.Radius + BODY_SLACK and not (d > 2.5 and walled(at, p)) then
				count += 1
				near = math.min(near, d)
			end
		end
		if count > 0 then
			local k = math.clamp(near / row.Radius, 0, 1)
			local amount = math.min(full + (rim - full) * k + row.PopExtra * (count - 1), row.PopMost)
			used("popper commands on someone")
			Br.hurt(r.who, math.floor(amount + 0.5), player, row.Id)
		end
	end
	used("popper commands")
	used("popper orbs burst on command", #ids)
	Net.Event:FireAllClients(EVENT, "pop", shown(as), ids, ats)
	return #ids
end

-- The disc launcher ----------------------------------------------------------------------------------

local function disc(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	if not brawl() then
		return
	end
	local start, way = leave(row, from, look)
	local full: number = row.Speed * row.Life
	local wall = workspace:Raycast(start, way * full, wallParams)
	local len = if wall then (wall.Position - start).Magnitude else full
	local first, n = oldest(discs, as)
	if first and n >= row.Live then
		discs[first] = nil
		Net.Event:FireAllClients(EVENT, "discEnd", first)
	end
	seq += 1
	discs[seq] = {
		by = player,
		as = as,
		row = row,
		from = start,
		dir = way,
		up = if W.DiscFlat then W.discUp(way) else nil, -- (flat: which way its face is)
		len = len,
		t0 = os.clock(),
		d = 0,
		struck = {},
		job = job,
	}
	Clones.mark(discs[seq])
	used("discs")
	Net.Event:FireAllClients(EVENT, "disc", seq, shown(as), start, way, len)
	arm()
end

-- The trail gun --------------------------------------------------------------------------------------

local function lineOut(i: number)
	local l = lines[i]
	table.remove(lines, i)
	Net.Event:FireAllClients(EVENT, "lineEnd", l.id)
end

local function trail(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	if not brawl() then
		return
	end
	local start, way = leave(row, from, look)
	local wall = workspace:Raycast(start, way * row.Reach, wallParams)
	local len = if wall then (wall.Position - start).Magnitude else row.Reach
	-- (The caps: Live of one fighter's, Total of everyone's. At either the oldest goes out.)
	local mine, firstMine = 0, nil
	for i, l in lines do
		if l.as == as then
			mine += 1
			firstMine = firstMine or i
		end
	end
	if firstMine and mine >= row.Live then
		lineOut(firstMine)
	end
	if #lines >= row.Total then
		lineOut(1)
	end
	seq += 1
	local now = os.clock()
	table.insert(lines, {
		id = seq,
		by = player,
		as = as,
		row = row,
		from = start,
		dir = way,
		len = len,
		t0 = now,
		untilT = now + row.Hang,
		job = job,
	})
	Clones.mark(lines[#lines])
	used("trail lines")
	Net.Event:FireAllClients(EVENT, "line", seq, shown(as), start, way, len, row.Hang)
	arm()
end

-- Lines out of a point -------------------------------------------------------------------------------

-- `ways` cast from `at` out to `reach`: a new fan (the geyser's rounds, a fuse orb's shots), and
-- its lengths as the clients are told them.
local function fan(player: Player, weapon: string, colour: string, at: Vector3, ways: { Vector3 }, opts: any): buffer
	local lens = table.create(#ways)
	local sent = buffer.create(#ways * 2)
	for i, dir in ways do
		local wall = workspace:Raycast(at, dir * opts.reach, wallParams)
		local len = math.floor((if wall then (wall.Position - at).Magnitude else opts.reach) + 0.5)
		lens[i] = len
		buffer.writeu16(sent, (i - 1) * 2, math.clamp(len, 0, 65535))
	end
	table.insert(fans, {
		by = player,
		weapon = weapon,
		colour = colour,
		at = at,
		ways = ways,
		lens = lens,
		t0 = os.clock(),
		speed = opts.speed,
		reach = opts.reach,
		touch = opts.touch,
		most = opts.most,
		reached = 0,
		got = {},
		struck = {},
		job = job,
	})
	Clones.mark(fans[#fans])
	arm()
	return sent
end

-- The front of fan `f` out from `r0` to `r1` studs: every rival a line of it passed within its
-- touch of, each line once a rival, `most` lines a rival.
local function fanStep(Br: any, f: any, rivals: { any }, r0: number, r1: number)
	for _, r in rivals do
		local got: number = f.got[r.who] or 0
		if got >= f.most then
			continue
		end
		local rel = r.root.Position - f.at
		local d = rel.Magnitude
		if d > r1 + f.touch or d < r0 - f.touch then
			continue
		end
		local struck = f.struck[r.who]
		for i, dir in f.ways do
			local len = f.lens[i]
			if len >= r0 and not (struck and struck[i]) then
				local t = math.clamp(rel:Dot(dir), r0, math.min(r1, len))
				if (rel - dir * t).Magnitude <= f.touch then
					if not struck then
						struck = {}
						f.struck[r.who] = struck
					end
					struck[i] = true
					got += 1
					f.got[r.who] = got
					used(f.weapon .. " on someone")
					Br.hit(f.by, r.who, f.weapon)
					spark(r.root.Position, f.colour)
					if got >= f.most then
						break
					end
				end
			end
		end
	end
end

-- The geyser -----------------------------------------------------------------------------------------

local function geyser(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	local Br = brawl()
	if not Br then
		return
	end
	local start, way = leave(row, from, look)
	local wall = workspace:Raycast(start, way * row.Range, wallParams)
	local stop = if wall then wall.Position else start + way * row.Range
	used("geyser bolts")
	-- (Someone in the bolt's way: it ends on them.)
	local who, at = touched(Br.rivals(player), start, stop, row.BoltTouch)
	if who and at then
		used("geyser bolts on someone")
		Br.hit(player, who.who, row.Id .. "Bolt")
		spark(who.root.Position, "Geyser")
		Net.Event:FireAllClients(EVENT, "geyser", shown(as), start, at)
		flush()
		return
	end
	if not wall then
		Net.Event:FireAllClients(EVENT, "geyser", shown(as), start, stop)
		return
	end
	-- Off the surface: a fan round the way a mirror would send the bolt, leant out of the surface,
	-- turned a new way about that each time. (Shared's `fanWays`: the clients make the same ones.)
	local normal = wall.Normal
	local axis = (mirror(way, normal).Unit + normal * row.Lean).Unit
	local up = if math.abs(axis.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local turn = CFrame.lookAt(Vector3.zero, axis, up) * CFrame.Angles(0, 0, rng:NextNumber(0, math.pi * 2))
	local origin = stop + normal * OFF_WALL
	local ways = W.fanWays(lattice("cone", row.Bullets, row.Cone), turn, normal)
	local sent = fan(player, row.Id, "Geyser", origin, ways, {
		speed = row.Speed,
		reach = row.Reach,
		touch = row.Touch,
		most = row.Most,
	})
	used("geyser fans")
	Net.Event:FireAllClients(EVENT, "geyser", shown(as), start, origin, turn, normal, sent)
end

-- Where something sent out to hang in the air stops: how far down `way` from `start` the first
-- of `rivals` that its line passes within `near` studs of is, no further off than `far`. Someone
-- near the shooter counts only if the aim is at them: within half as far off the line as they
-- are down it. nil: nobody is near that line.
local function abreast(rivals: { any }, start: Vector3, way: Vector3, near: number, far: number): number?
	local best: number? = nil
	for _, r in rivals do
		local rel = r.root.Position - start
		local along = rel:Dot(way)
		if along > 0 and along <= far and (not best or along < best) then
			if (rel - way * along).Magnitude <= math.min(near, along * 0.5) then
				best = along
			end
		end
	end
	return best
end

-- The fuse orb ---------------------------------------------------------------------------------------

local function fuseAt(k: any, now: number): Vector3
	return k.from + k.dir * W.fuseOut(k.row, now - k.t0, k.len)
end

-- The plasma bomb's fields ----------------------------------------------------------------------------

-- Small bomb `i` of field `f` goes off: it is whole again Reform seconds on, and its blast is on
-- whoever of `rivals` is in its reach. (Brawl.splash is asked only then: a blast on nobody is no
-- attack, and a field goes on bursting long after its owner has done anything.) True: on someone.
local function fieldBlast(Br: any, f: any, i: number, now: number, rivals: { any }): boolean
	local row = f.row
	local at: Vector3 = f.pos[i]
	f.ready[i] = now + row.Reform
	for _, r in rivals do
		if (r.root.Position - at).Magnitude <= row.BombRadius + BODY_SLACK then
			Clones.run(f, Br.splash, f.by, row.Id .. "Bomb", at, row.BombRadius)
			used("plasma small bombs on someone")
			return true
		end
	end
	return false
end

-- Field `id` over. `finale`: every small bomb of it still whole goes off as it ends.
local function fieldOut(Br: any, id: number, finale: boolean)
	local f = fields[id]
	if not f then
		return
	end
	fields[id] = nil
	if finale then
		local now = os.clock()
		local rivals = Br.rivals(f.by)
		for i in f.pos do
			if now >= f.ready[i] then
				fieldBlast(Br, f, i, now, rivals)
			end
		end
	end
	Net.Event:FireAllClients(EVENT, "fieldEnd", id, finale)
end

-- Giant ball `k` bursts at `at`: its blast, and the field of small bombs it throws out.
local function plasmaBurst(Br: any, id: number, k: any, at: Vector3)
	fuses[id] = nil
	local row = k.row
	used("plasma bombs burst")
	if os.clock() >= wallsAt then
		refreshWalls()
	end
	Br.splash(k.by, row.Id, at, row.Radius)
	-- (No more than Fields of one fighter's at once: the oldest ends, all of it going off.)
	local first, have = oldest(fields, k.as)
	if first and have >= row.Fields then
		used("plasma fields ended at the cap")
		fieldOut(Br, first, true)
	end
	local now = os.clock()
	local n: number = row.Bombs
	local turn = anyTurn()
	local pos, ripple, ready, order = table.create(n), table.create(n), table.create(n), table.create(n)
	local reach = 0
	for i, line in lattice("sphere", n) do
		-- (Scattered evenly through the ball of sky, none in the burst's own middle. Into open air
		-- only: one thrown at something solid goes up instead, and stops short of what's still in
		-- its way.)
		local dir = turn:VectorToWorldSpace(line)
		local far: number = row.Spread * math.max(0.2, rng:NextNumber() ^ (1 / 3))
		local wall = workspace:Raycast(at, dir * (far + 6), wallParams)
		if wall then
			dir = Vector3.new(dir.X, math.abs(dir.Y) + 0.35, dir.Z).Unit
			wall = workspace:Raycast(at, dir * (far + 6), wallParams)
			if wall then
				far = math.max(0, (wall.Position - at).Magnitude - 6)
			end
		end
		pos[i] = at + dir * far
		ripple[i] = far / row.Spread
		ready[i] = now + row.Arm
		order[i] = i
		reach = math.max(reach, far)
	end
	table.sort(order, function(a: number, b: number): boolean
		return ripple[a] < ripple[b]
	end)
	fields[id] = {
		by = k.by,
		as = k.as,
		row = row,
		at = at,
		t0 = now,
		pos = pos,
		ripple = ripple, -- (how far out each hangs, 0 to 1: when in a wave it goes off)
		ready = ready, -- (when each is whole: os.clock's)
		order = order, -- (nearest the middle first)
		wave = 1,
		cursor = 1,
		waves = W.fieldWaves(row),
		reach = reach + row.Trip + BODY_SLACK,
		job = job,
	}
	Clones.mark(fields[id])
	used("plasma fields")
	Net.Event:FireAllClients(EVENT, "field", id, at, workspace:GetServerTimeNow(), pos)
	arm()
end

-- Orb `k` blows at `at`: the blast, and its shots thrown out every way at random. (`toward`, the
-- debug command's: one of them goes that way exactly.) The plasma bomb's giant ball: its burst.
local function blow(Br: any, id: number, k: any, at: Vector3, toward: Vector3?)
	if k.row.Bombs then
		plasmaBurst(Br, id, k, at)
		return
	end
	fuses[id] = nil
	local row = k.row
	used("fuse orbs blown")
	if os.clock() >= wallsAt then
		refreshWalls()
	end
	Br.splash(k.by, row.Id, at, row.Radius)
	-- (Random, and none of the sky left empty: the even spread turned any way, each line then
	-- thrown up to a third of the gap to its neighbour off its place.)
	local n: number = row.Shards
	local turn = anyTurn()
	local wobble = math.sqrt(4 / n) * 0.6
	local ways = table.create(n)
	for i, line in lattice("sphere", n) do
		local dir = turn:VectorToWorldSpace(line)
		ways[i] = (dir + rng:NextUnitVector() * wobble).Unit
	end
	if toward and (toward - at).Magnitude > 1 then
		ways[1] = (toward - at).Unit
	end
	local sent = fan(k.by, row.Id .. "Shard", "Fuse", at, ways, {
		speed = row.ShardSpeed,
		reach = row.ShardReach,
		touch = row.ShardTouch,
		most = row.ShardMost,
	})
	Net.Event:FireAllClients(EVENT, "fuseEnd", id, at, ways, sent)
end

local function fuse(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	local Br = brawl()
	if not Br then
		return
	end
	local start, way = leave(row, from, look)
	-- (It hangs beside the first rival near its line, however far; with nobody there, Out studs
	-- out. It stops short of whatever is in its way by half its width.)
	local far: number = abreast(Br.rivals(player), start, way, row.Near, row.Range) or row.Out
	local half: number = row.Size * 0.5
	local wall = workspace:Raycast(start, way * (far + half), wallParams)
	local len = if wall then math.max(0, (wall.Position - start).Magnitude - half) else far
	local now = os.clock()
	local first, n = oldest(fuses, as, row.Id)
	if first and n >= row.Live then
		Clones.run(fuses[first], blow, Br, first, fuses[first], fuseAt(fuses[first], now)) -- (a new one sets the oldest off)
	end
	seq += 1
	fuses[seq] = {
		kind = row.Id,
		by = player,
		as = as,
		row = row,
		from = start,
		dir = way,
		len = len,
		t0 = now,
		fuse = row.Fuse, -- (seconds, all it has)
		blowAt = now + row.Fuse,
		burnAt = {},
		job = job,
	}
	Clones.mark(fuses[seq])
	used("fuse orbs")
	Net.Event:FireAllClients(EVENT, "fuse", seq, shown(as), start, way, len)
	arm()
end

-- The plasma bomb ------------------------------------------------------------------------------------

-- The giant ball of `as`'s leaves `from` down `look`: to where it hovers (see the row), there
-- Hover seconds, then its burst. Returns its id, where it hovers and how long until it bursts.
local function plasmaOut(
	Br: any,
	player: Player,
	row: any,
	from: Vector3,
	look: Vector3,
	as: any
): (number, Vector3, number)
	local start, way = leave(row, from, look)
	local half: number = row.Size * 0.5
	-- (Beside the first rival near its aim, however far; with nobody there, Out studs out; short
	-- of whatever is in its way by half its width.)
	local far: number = abreast(Br.rivals(player), start, way, row.Near, row.Range) or row.Out
	local wall = workspace:Raycast(start, way * (far + half), wallParams)
	if wall then
		far = math.max(0, (wall.Position - start).Magnitude - half)
	end
	local at = start + way * far
	-- (Into the sky: with ground less than Clear studs under that, and open air over it, it
	-- climbs to Clear over the ground instead.)
	local ground = workspace:Raycast(at, Vector3.new(0, -row.Clear, 0), wallParams)
	if ground then
		local lift = row.Clear - (at.Y - ground.Position.Y)
		if lift > 0 and not workspace:Raycast(at, Vector3.new(0, lift + half, 0), wallParams) then
			at += Vector3.new(0, lift, 0)
		end
	end
	local line = at - start
	local len = line.Magnitude
	if len > 1 then
		way = line.Unit
		local hit = workspace:Raycast(start, way * (len + half), wallParams)
		if hit then
			len = math.max(0, (hit.Position - start).Magnitude - half)
		end
	else
		len = 0
	end
	local now = os.clock()
	local first, n = oldest(fuses, as, row.Id)
	-- (Not a clone ring's clone's, which leaves beside its wearer's: three at once, then.)
	if first and n >= row.Live and Clones.as(player) == player then
		Clones.run(fuses[first], blow, Br, first, fuses[first], fuseAt(fuses[first], now))
	end
	seq += 1
	local secs = W.fuseTime(row, len) + row.Hover
	fuses[seq] = {
		kind = row.Id,
		by = player,
		as = as,
		row = row,
		from = start,
		dir = way,
		len = len,
		t0 = now,
		fuse = secs,
		blowAt = now + secs,
		burnAt = {},
		job = job,
	}
	Clones.mark(fuses[seq])
	used("plasma bombs")
	Net.Event:FireAllClients(EVENT, "fuse", seq, shown(as), start, way, len, row.Id, secs)
	arm()
	return seq, start + way * len, secs
end

-- The hook, called for as long as the button's held with this gun in hand (once a Cooldown): the
-- first call begins the charge, each one after it keeps it, and the one that finds it Charge
-- seconds old lets the ball go down the aim of that moment. (`step` loses a charge whose calls
-- have stopped for Hold seconds.) Then nothing for Wait seconds: the next charge begins with the
-- first call after that.
local function plasma(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	local Br = brawl()
	if not Br then
		return
	end
	local now = os.clock()
	local c = charges[as]
	if c and c.waitUntil then
		if now < c.waitUntil then
			return
		end
		c = nil
	end
	if not c then
		seq += 1
		charges[as] = { id = seq, by = player, as = as, row = row, t0 = now, last = now, job = job }
		used("plasma charges begun")
		Net.Event:FireAllClients(
			EVENT,
			"charge",
			seq,
			shown(as),
			muzzleOf(row, from, look),
			workspace:GetServerTimeNow(),
			row.Charge
		)
		arm()
		return
	end
	c.last = now
	if now - c.t0 >= row.Charge - PACE_SLACK then
		c.waitUntil = now + row.Wait
		Net.Event:FireAllClients(EVENT, "chargeEnd", c.id, true, row.Wait)
		plasmaOut(Br, player, row, from, look, as)
		-- (A clone ring's clones let one go with it, each from its own place: Shared.BrawlClones.
		-- As the wearer's: their fields count toward the wearer's Fields.)
		Clones.again(player, row, from, look, function(f: Vector3, l: Vector3)
			plasmaOut(Br, player, row, f, l, as)
		end, { marks = true })
	end
end

-- The ring laser -------------------------------------------------------------------------------------

-- How near a body came to a flat shot's outline in a step (a ring's tube, a triangle's bars).
-- `rel0`, `rel1`: where the body was from the shot's middle at the step's start and at its end
-- (both of them moving); `dir`: the shot's way (its face is square to it); `r0`, `r1`: its size
-- then; `across(k, flat, r)`: how far a point in its face, `flat` from its middle, is from the
-- outline at size `r`. Looked at where the body passed through the face, if it did in this step,
-- and at both ends of the step: a shot can't step over a body, and a body that went through the
-- hole is measured in the hole.
local function outlineGap(
	k: any,
	rel0: Vector3,
	rel1: Vector3,
	dir: Vector3,
	r0: number,
	r1: number,
	across: (any, Vector3, number) -> number
): number
	local function at(s: number): number
		local rel = rel0:Lerp(rel1, s)
		local along = rel:Dot(dir)
		local out = across(k, rel - dir * along, r0 + (r1 - r0) * s)
		return math.sqrt(out * out + along * along)
	end
	local a0, a1 = rel0:Dot(dir), rel1:Dot(dir)
	local gap = math.min(at(0), at(1))
	if (a0 > 0) ~= (a1 > 0) and math.abs(a0 - a1) > 1e-6 then
		gap = math.min(gap, at(a0 / (a0 - a1)))
	end
	return gap
end

-- A ring: from the circle its tube runs round.
local function ringAcross(_k: any, flat: Vector3, r: number): number
	return flat.Magnitude - r
end

-- A triangle: from the nearest of its three bars' lines (`k.right`, `k.up`: its face's own axes).
local TRI: { Vector3 } = W.TriCorners
local function triAcross(k: any, flat: Vector3, r: number): number
	local x, y = flat:Dot(k.right), flat:Dot(k.up)
	local best = math.huge
	for i = 1, 3 do
		local a, b = TRI[i], TRI[i % 3 + 1]
		local ax, ay = a.X * r, a.Y * r
		local ex, ey = b.X * r - ax, b.Y * r - ay
		local t = math.clamp(((x - ax) * ex + (y - ay) * ey) / (ex * ex + ey * ey), 0, 1)
		local dx, dy = x - (ax + ex * t), y - (ay + ey * t)
		best = math.min(best, dx * dx + dy * dy)
	end
	return math.sqrt(best)
end

-- A ring (or a triangle: `row.Shape`) out of `start` down `way` (no aim's spread: `ring` below
-- adds it), as `as`'s. Each kind keeps its own count toward its own cap.
local function ringOut(player: Player, row: any, start: Vector3, way: Vector3, as: any): number
	local full: number = row.Speed * row.Life
	local wall = workspace:Raycast(start, way * full, wallParams)
	local len = if wall then (wall.Position - start).Magnitude else full
	local first, n = oldest(rings, as, row.Id)
	if first and n >= row.Live then
		rings[first] = nil
		Net.Event:FireAllClients(EVENT, "ringEnd", first)
	end
	seq += 1
	local tri = row.Shape == "Triangle"
	local k: any = {
		by = player,
		as = as,
		kind = row.Id,
		row = row,
		tri = tri,
		from = start,
		dir = way,
		len = len,
		t0 = os.clock(),
		d = 0,
		age = 0,
		struck = {},
		job = job,
	}
	if tri then
		local face = W.faceOn(way, W.triRoll(row, seq))
		k.right, k.up = face.RightVector, face.UpVector
	end
	rings[seq] = k
	Clones.mark(k)
	used(if tri then "triangles" else "rings")
	Net.Event:FireAllClients(EVENT, "ring", seq, shown(as), start, way, len, if tri then row.Id else nil)
	arm()
	return seq
end

local function ring(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	if not brawl() then
		return
	end
	local start, way = leave(row, from, look)
	ringOut(player, row, start, Game.Gun.spread(way, row.Spread or 0), as)
end

-- The laser cubes ------------------------------------------------------------------------------------

local AXES = { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis }
local SWEEP = math.rad(11) -- a cube's turn in one look at it: a longer step is taken in pieces this big

-- How near a body came to any of the six beams of cube `id` in a step. `rel0`, `rel1`: where the
-- body was from the cube at the step's start and at its end; `t0`, `t1`: how long the cube had
-- been spinning then (0: at rest). The body's way is taken in the cube's own frame, where its
-- beams lie still along its six axes: a beam that swung across a body crossed it there.
local function beamGap(row: any, id: number, base: CFrame, t0: number, t1: number, rel0: Vector3, rel1: Vector3): number
	local pieces = math.clamp(math.ceil(math.rad(row.Spin) * (t1 - t0) / SWEEP), 1, 12)
	local reach: number = row.Reach
	local gap = math.huge
	local a = W.cubeTurn(row, id, base, t0):VectorToObjectSpace(rel0)
	for i = 1, pieces do
		local k = i / pieces
		local b = W.cubeTurn(row, id, base, t0 + (t1 - t0) * k):VectorToObjectSpace(rel0:Lerp(rel1, k))
		for _, axis in AXES do
			gap = math.min(gap, segSegDist(a, b, Vector3.zero, axis * reach))
		end
		a = b
	end
	return gap
end

-- A cube of `as`'s out of `start`, to come to rest `len` studs down `way`.
local function cubeOut(player: Player, row: any, start: Vector3, way: Vector3, len: number, as: any): number
	if row.Minute then
		-- (Shared's BRAWL_CUBES_MINUTE: no count of them is a rule; a ceiling keeps the frame.
		-- A fighter's are theirs and their clones' together. Past Most of theirs, or MostAll of
		-- everyone's, the oldest of those goes out.)
		local mine, all = 0, 0
		local firstMine: number? = nil
		local firstAll: number? = nil
		for id, k in cubes do
			all += 1
			if not firstAll or id < firstAll then
				firstAll = id
			end
			if k.by == player then
				mine += 1
				if not firstMine or id < firstMine then
					firstMine = id
				end
			end
		end
		local out = if mine >= row.Most then firstMine elseif all >= row.MostAll then firstAll else nil
		if out then
			cubes[out] = nil
			table.insert(outCubeEnds, out)
			used("cubes retired at the ceiling")
		end
	else
		local first, n = oldest(cubes, as)
		if first and n >= row.Live then
			cubes[first] = nil
			table.insert(outCubeEnds, first)
			used("cubes retired at the cap")
		end
	end
	seq += 1
	local now = os.clock()
	local arrive = now + len / row.Speed
	cubes[seq] = {
		by = player,
		as = as,
		row = row,
		at = start + way * len,
		base = W.cubeBase(way),
		arrive = arrive,
		-- (BRAWL_CUBES_MINUTE: a minute from when it was fired, whatever it does in it.)
		die = if row.Minute then now + row.Minute else arrive + row.Placed,
		spinAt = nil :: number?, -- (os.clock's)
		spun = 0,
		job = job,
	}
	Clones.mark(cubes[seq])
	used("cubes")
	Net.Event:FireAllClients(EVENT, "cube", seq, shown(as), start, way, len)
	arm()
	return seq
end

local function cube(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	local Br = brawl()
	if not Br then
		return
	end
	local start, way = leave(row, from, look)
	-- (Beside the first rival near its line this side of anything solid; else short of that; else
	-- Out studs out.)
	local wall = workspace:Raycast(start, way * row.Range, wallParams)
	local reach: number = if wall then (wall.Position - start).Magnitude else row.Range
	local len = abreast(Br.rivals(player), start, way, row.Near, reach)
		or (if wall then math.max(0, reach - row.Short) else row.Out)
	cubeOut(player, row, start, way, len, as)
end

-- The command: every cube of `as`'s that is waiting starts to spin (one still on its way, when it
-- gets there). Returns how many.
local function setOff(player: Player, as: any): number
	local row = ROW.BrawlCube
	if not brawl() or not row then
		return 0
	end
	local now = os.clock()
	local server = workspace:GetServerTimeNow()
	local list: { number } = {}
	for id, k in cubes do
		if k.as == as and k.job == job and not k.spinAt then
			local at = math.max(now, k.arrive)
			k.spinAt = at
			if not row.Minute then
				k.die = at + row.Spins -- (BRAWL_CUBES_MINUTE: it spins for what's left of its minute)
			end
			table.insert(list, id)
			table.insert(list, server + (at - now))
		end
	end
	if #list == 0 then
		return 0
	end
	if shown(as) then
		local Br = brawl()
		if Br then
			Br.attacked(player) -- (an attack: the protection they came back with is over)
		end
	end
	used("cube commands")
	used("cubes set off", #list / 2)
	Net.Event:FireAllClients(EVENT, "cubesOn", list)
	return #list / 2
end

-- In the air -----------------------------------------------------------------------------------------

function step(dt: number)
	local Br = brawl()
	if not Br then
		drop() -- (the brawl's over: nothing lands)
		return
	end
	local now = os.clock()
	if now >= wallsAt then
		refreshWalls()
	end
	-- (A fighter's rivals: asked once a step, for whichever of them has something out.)
	local lists: { [any]: { any } } = {}
	local function rivalsOf(by: Player): { any }
		local list = lists[by]
		if not list then
			list = Br.rivals(by)
			lists[by] = list
		end
		return list
	end

	for id, h in homers do
		if h.job ~= job or not h.by.Parent then
			homerOut(id, h.pos, false)
			continue
		end
		local row = h.row
		local rivals = rivalsOf(h.by)
		local isRocket = h.kind == "rocket"
		if now >= h.seekAt then
			h.seekAt = now + SEEK_GAP
			local was = h.target
			if not among(rivals, was) then
				h.target = nil
			end
			if not isRocket then
				seek(h, rivals) -- (a rocket keeps to the one it left with, or to nobody)
			end
			if h.target ~= was then
				table.insert(outAims, id)
				table.insert(outAims, h.target or false)
			end
		end
		local target: BasePart? = h.target
		if target and target.Parent and now >= h.turnAt then
			local want = target.Position - h.pos
			if want.Magnitude > 0.5 then
				if h.steer then
					h.dir, h.steer = W.steer(h.dir, want.Unit, h.turn * dt, h.steer)
				else
					h.dir = W.turn(h.dir, want.Unit, h.turn * dt)
				end
			end
		end
		local delta = h.dir * (row.Speed * dt)
		local wall = workspace:Raycast(h.pos, delta, wallParams)
		local stop = if wall then wall.Position else h.pos + delta
		local who, at = touched(rivals, h.pos, stop, row.Touch)
		if isRocket then
			-- (It bursts: on the one it came near, at their middle; on what it struck, just off it;
			-- where its fuel ran out.)
			if who then
				rocketBurst(Br, id, h, who.root.Position, true)
			elseif wall then
				rocketBurst(Br, id, h, stop + wall.Normal * OFF_WALL, false)
			elseif now >= h.die then
				rocketBurst(Br, id, h, stop, false)
			else
				h.pos = stop
			end
		elseif who and at then
			used(h.kind .. " on someone")
			Clones.run(h, Br.hit, h.by, who.who, row.Id)
			homerOut(id, at, true)
		elseif wall or now >= h.die then
			homerOut(id, stop, false)
		else
			h.pos = stop
		end
	end

	for id, o in orbs do
		if o.job ~= job or not o.by.Parent then
			orbs[id] = nil
			table.insert(outOrbEnds, id)
			table.insert(outOrbEnds, orbAt(o))
			table.insert(outOrbEnds, false)
			continue
		end
		local row = o.row
		local a = orbAt(o)
		o.d = math.min((now - o.t0) * row.Speed, o.len)
		local who, at = touched(rivalsOf(o.by), a, orbAt(o), row.Touch)
		if who and at then
			-- (On someone: it bursts by itself, there.)
			orbs[id] = nil
			used("popper orbs burst on someone")
			Clones.run(o, Br.splash, o.by, row.Id, at, row.Radius)
			table.insert(outOrbEnds, id)
			table.insert(outOrbEnds, at)
			table.insert(outOrbEnds, true)
		elseif now >= o.die then
			orbs[id] = nil -- (never burst: it goes out, and the clients time theirs out themselves)
		end
	end

	for id, k in discs do
		if k.job ~= job or not k.by.Parent then
			discs[id] = nil
			Net.Event:FireAllClients(EVENT, "discEnd", id)
			continue
		end
		local row = k.row
		local a = k.from + k.dir * k.d
		k.d = math.min((now - k.t0) * row.Speed, k.len)
		local b = k.from + k.dir * k.d
		for _, r in rivalsOf(k.by) do
			if k.struck[r.who] then
				continue
			end
			local p: Vector3 = r.root.Position
			local rim: number = row.Radius + BODY_SLACK
			-- (Flat, Shared's DISC_FLAT: a plate's shape. Else anyone within its rim, any way round.)
			local cut = if k.up then discCuts(a, b, p, k.up, rim, row.Flat or rim) else segDist(a, b, p) <= rim
			if cut then
				k.struck[r.who] = true
				used("discs on someone")
				Clones.run(k, Br.hit, k.by, r.who, row.Id)
				spark(r.root.Position, "Disc")
			end
		end
		if k.d >= k.len then
			discs[id] = nil -- (the end of its way: the clients' shatters there by the same sum)
		end
	end

	if #lines > 0 then
		for i = #lines, 1, -1 do
			local l = lines[i]
			if l.job ~= job or not l.by.Parent then
				lineOut(i)
			elseif now >= l.untilT then
				table.remove(lines, i) -- (its minute's up: the clients time theirs out themselves)
			end
		end
		for _, l in lines do
			local row = l.row
			local drawn = math.min(l.len, (now - l.t0) * row.LaySpeed)
			local far = l.from + l.dir * drawn
			for _, r in rivalsOf(l.by) do
				if now - (stung[r.who] or 0) < row.Tick then
					continue
				end
				-- (Their own step, not where they stand: someone flying crosses a line in a frame.)
				local p = r.root.Position
				local was = wasAt[r.root] or p
				if (p - was).Magnitude > LEAP then
					was = p
				end
				if segSegDist(l.from, far, was, p) <= row.Touch then
					stung[r.who] = now
					used("trail burns")
					Clones.run(l, Br.hit, l.by, r.who, row.Id)
					spark(p, "Trail")
				end
			end
		end
	end

	for id, k in rings do
		if k.job ~= job or not k.by.Parent then
			rings[id] = nil
			Net.Event:FireAllClients(EVENT, "ringEnd", id)
			continue
		end
		local row = k.row
		local age0, d0 = k.age, k.d
		k.age = now - k.t0
		k.d = math.min(k.age * row.Speed, k.len)
		local c0, c1 = k.from + k.dir * d0, k.from + k.dir * k.d
		-- (Its size at the step's two ends, how near its outline a body's middle is hit, and how far
		-- from its middle anyone need be looked at: a ring's by its age, a triangle's by how far
		-- it has flown.)
		local r0: number, r1: number, reach: number, far: number
		if k.tri then
			r0, r1 = W.triRadius(row, d0), W.triRadius(row, k.d)
			reach = W.triBar(row, r1) * 0.5 + row.Body
			far = r1 + reach + LEAP
		else
			r0, r1 = W.ringRadius(row, age0, id), W.ringRadius(row, k.age, id)
			reach = row.Tube * 0.5 + row.Body
			far = row.Radius + row.Swing + reach + LEAP
		end
		local across = if k.tri then triAcross else ringAcross
		for _, r in rivalsOf(k.by) do
			if k.struck[r.who] then
				continue
			end
			local p = r.root.Position
			if (p - c1).Magnitude > far then
				continue
			end
			-- (Their own step against the ring's: someone flying is where they were, then where
			-- they are; someone put somewhere new this step is only where they are.)
			local was = wasAt[r.root] or p
			if (p - was).Magnitude > LEAP then
				was = p
			end
			if outlineGap(k, was - c0, p - c1, k.dir, r0, r1, across) <= reach then
				k.struck[r.who] = true
				used(if k.tri then "triangles on someone" else "rings on someone")
				Clones.run(k, Br.hit, k.by, r.who, row.Id)
				spark(p, if k.tri then "Tri" else "Ring")
			end
		end
		if k.d >= k.len then
			rings[id] = nil -- (the end of its way: the clients' goes out there by the same sum)
		end
	end

	for id, k in cubes do
		if k.job ~= job or not k.by.Parent or now >= k.die then
			cubes[id] = nil
			table.insert(outCubeEnds, id)
			continue
		end
		if now < k.arrive then
			continue -- (still on its way: no beams yet)
		end
		local row = k.row
		local t0: number = k.spun
		local t1 = if k.spinAt then math.max(0, now - k.spinAt) else 0
		k.spun = t1
		local far: number = row.Reach + row.Touch
		for _, r in rivalsOf(k.by) do
			if now - (zapped[r.who] or 0) < row.Tick then
				continue
			end
			local p = r.root.Position
			if (p - k.at).Magnitude > far + LEAP then
				continue
			end
			local was = wasAt[r.root] or p
			if (p - was).Magnitude > LEAP then
				was = p
			end
			-- (Shared's CUBE_BEAMS_PIERCE, the row's Pierce: a beam burns through a wall as it's drawn
			-- through one. Without it a wall between the cube and them shields them.)
			if
				beamGap(row, id, k.base, t0, t1, was - k.at, p - k.at) <= row.Touch
				and (row.Pierce or not walled(k.at, p))
			then
				zapped[r.who] = now
				used("cube beams on someone")
				Clones.run(k, Br.hit, k.by, r.who, row.Id)
				spark(p, "Cube")
			end
		end
	end

	-- (Where everyone is now, for the next step's sweeps: a line's, a ring's and a cube's beams'.)
	if #lines > 0 or next(rings) or next(cubes) then
		table.clear(wasAt)
		for _, r in Br.rivals(nil) do
			wasAt[r.root] = r.root.Position
		end
	elseif next(wasAt) then
		table.clear(wasAt)
	end

	for i = #fans, 1, -1 do
		local f = fans[i]
		if f.job ~= job or not f.by.Parent then
			table.remove(fans, i)
			continue
		end
		local r1 = math.min((now - f.t0) * f.speed, f.reach)
		Clones.run(f, fanStep, Br, f, rivalsOf(f.by), f.reached, r1)
		f.reached = r1
		if r1 >= f.reach then
			table.remove(fans, i)
		end
	end

	for id, k in fuses do
		if k.job ~= job or not k.by.Parent then
			fuses[id] = nil
			Net.Event:FireAllClients(EVENT, "fuseEnd", id, fuseAt(k, now))
			continue
		end
		local row = k.row
		local at = fuseAt(k, now)
		if now >= k.blowAt then
			Clones.run(k, blow, Br, id, k, at)
			continue
		end
		-- (Before it blows: whoever is inside it is burned, and doesn't set it off.)
		local reach = W.fuseSize(row, now - k.t0, k.fuse) * 0.5 + BODY_SLACK
		for _, r in rivalsOf(k.by) do
			if (r.root.Position - at).Magnitude <= reach and now - (k.burnAt[r.who] or 0) >= row.Tick then
				k.burnAt[r.who] = now
				used(if row.Bombs then "plasma ball burns" else "fuse orb burns")
				Clones.run(k, Br.hit, k.by, r.who, row.Id .. "Touch")
				spark(r.root.Position, if row.Bombs then "Plasma" else "Fuse")
			end
		end
	end

	for id, f in fields do
		if f.job ~= job or not f.by.Parent then
			fieldOut(Br, id, false)
			continue
		end
		local row = f.row
		local t = now - f.t0
		if t >= row.Hang then
			fieldOut(Br, id, true) -- (its minute's up: what's whole goes off, and the clients' with it)
			continue
		end
		local rivals = rivalsOf(f.by)
		-- (The waves: each small bomb at its own moment of each, the ones nearest the middle first.)
		while f.wave <= f.waves do
			local i = f.order[f.cursor]
			if t < W.fieldAt(row, f.wave, f.ripple[i]) then
				break
			end
			if now >= f.ready[i] then
				used("plasma small bombs gone off in a wave")
				fieldBlast(Br, f, i, now, rivals)
			end
			f.cursor += 1
			if f.cursor > #f.order then
				f.cursor = 1
				f.wave += 1
			end
		end
		-- (Whoever is in the field: a small bomb they have come within Trip of goes off.)
		for _, r in rivals do
			local p = r.root.Position
			if (p - f.at).Magnitude > f.reach then
				continue
			end
			for i, at in f.pos do
				if now >= f.ready[i] and (p - at).Magnitude <= row.Trip then
					used("plasma small bombs tripped")
					fieldBlast(Br, f, i, now, rivals)
					table.insert(outPops, id)
					table.insert(outPops, i)
				end
			end
		end
	end

	for who, c in charges do
		if c.job ~= job or not c.by.Parent then
			charges[who] = nil
			if not c.waitUntil then
				Net.Event:FireAllClients(EVENT, "chargeEnd", c.id, false, 0)
			end
		elseif c.waitUntil then
			if now >= c.waitUntil then
				charges[who] = nil
			end
		elseif
			now - c.last > W.chargeSilence(c.row)
			or (
				W.ChargeByButton
				and typeof(who) == "Instance"
				and who:IsA("Player")
				and (
					Game.Items.equipped(who) ~= c.row.Id
					or who:GetAttribute("BrawlBackAt") ~= nil
					or who:GetAttribute("Status") ~= "Alive"
				)
			)
		then
			-- (The button let go, another gun taken out, or down: the charge is lost. Shared's
			-- CHARGE_BY_BUTTON: the button let go is its client's own word, onRequest's `up`, and
			-- what's waited for here is the row's Silence: a client gone quiet.)
			charges[who] = nil
			used("plasma charges lost")
			Net.Event:FireAllClients(EVENT, "chargeEnd", c.id, false, 0)
		end
	end

	flush()
	if stepConn and idle() then
		stepConn:Disconnect()
		stepConn = nil
	end
end

local FIRE: { [string]: (Player, any, Vector3, Vector3, any) -> () } = {
	BrawlSwerve = swerve,
	BrawlRicochet = ricochet,
	BrawlPopper = popper,
	BrawlDisc = disc,
	BrawlTrail = trail,
	BrawlGeyser = geyser,
	BrawlSwarm = swarm,
	BrawlFuse = fuse,
	BrawlRing = ring,
	BrawlCube = cube,
	BrawlTri = ring,
	BrawlRocket = rocket,
	BrawlPlasma = plasma,
}

-- server/Gun.use's hook, the same for all of them: (player, row, from, look, inRound, rounds).
-- `as`: who it's fired as (the debug command's stand-in shooters; the player otherwise).
local function fire(player: Player, row: any, from: Vector3, look: Vector3, _inRound: boolean, _n: number, as: any?)
	local shoot = FIRE[row.Id]
	if not shoot or not brawl() then
		return -- (they're the brawl's: with none on a click does nothing)
	end
	local who = if as == nil then player else as
	-- (A slow gun's own pace: the row's Cooldown is short so that switching to another gun never
	-- waits on this one, and this is the clock that holds it, whoever's hand it's been in since.
	-- Not a clone ring's clone's shot, which goes with its wearer's: server/Gun asks for none
	-- when this says no shot went, false.)
	if row.Pace and Clones.as(player) == player then
		local mine = paced[who]
		if not mine then
			mine = {}
			paced[who] = mine
		end
		local now = os.clock()
		if now < (mine[row.Id] or -100) + row.Pace - PACE_SLACK then
			return false
		end
		mine[row.Id] = now
	end
	shoot(player, row, from, look, who)
	flush()
	return nil
end

-- The second input: "Drive" { career = "Weird", pop = true }. Only a fighter on their feet with
-- the popper (its orbs burst) or the cube gun (its cubes spin) in their hand, and no faster than
-- that gun's gap between two commands.
function Weird.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= W.Request then
		return nil
	end
	if value.up == true then
		-- (Shared's CHARGE_BY_BUTTON: the button came up on a plasma bomb's charge: it's lost, now.)
		local c = charges[player]
		if W.ChargeByButton and c and not c.waitUntil then
			charges[player] = nil
			used("plasma charges lost")
			used("plasma charges let go")
			Net.Event:FireAllClients(EVENT, "chargeEnd", c.id, false, 0)
		end
		return true
	end
	if value.pop ~= true or not Game or not brawl() then
		return true
	end
	local Items = Game.Items
	if player:GetAttribute(ATTR) ~= true or not Items.canAct(player) or player:GetAttribute("Ragdoll") then
		return true
	end
	local held = Items.equipped(player)
	local row = if held == "BrawlPopper" or held == "BrawlCube" then ROW[held] else nil
	if not row or not Game.Data.ownsGear(player, row.Id) then
		return true
	end
	local now = os.clock()
	if now - (popAt[player] or -100) < (row.PopGap or row.OnGap) then
		return true
	end
	popAt[player] = now
	if row.Id == "BrawlPopper" then
		pop(player, player)
	else
		setOff(player, player)
	end
	return true
end

-- In the hand ----------------------------------------------------------------------------------------

local function mark(part: BasePart, name: string, at: CFrame)
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = part.CFrame:ToObjectSpace(at)
	a.Parent = part
end

local function handOf(character: Model): (BasePart?, boolean)
	local h = character:FindFirstChildOfClass("Humanoid")
	local isR6 = h ~= nil and h.RigType == Enum.HumanoidRigType.R6
	local hand = character:FindFirstChild(if isR6 then "Right Arm" else "RightHand")
	return (if hand and hand:IsA("BasePart") then hand else nil), isR6
end

-- `row`'s gun into `character`'s hand while it's theirs: "Held<Id>" as every held prop is, with
-- the marks client/Avatar's two hands and client/Gun's muzzle look for.
local function hold(character: Model, hand: BasePart, isR6: boolean, row: any)
	local owner = Players:GetPlayerFromCharacter(character)
	if not owner or not Game.Data.ownsGear(owner, row.Id) or character:FindFirstChild("Held" .. row.Id) then
		return
	end
	local m, handle, tip = Looks.build(row.Id)
	if not (m and handle and tip) then
		return
	end
	m.Name = "Held" .. row.Id
	m:SetAttribute("Item", row.Id)
	local frame = (if isR6 then CFrame.new(0, -0.95, 0) else CFrame.new(0, -0.2, 0)) * GUN_FRAME
	local pivot = hand.CFrame * frame
	m:PivotTo(pivot)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
		end
	end
	local w = Instance.new("Weld")
	w.Name = "HeldGrip"
	w.Part0 = hand
	w.Part1 = handle
	w.C0 = frame
	w.C1 = handle.CFrame:ToObjectSpace(pivot)
	w.Parent = handle
	mark(handle, "AimGrip", pivot)
	mark(handle, "AimSupport", pivot * CFrame.new(0, tip.Y - 0.26, tip.Z * 0.45))
	mark(handle, "Muzzle", pivot * CFrame.new(tip))
	m.Parent = character
end

-- Theirs or not any more: into the hand, or out of it.
local function carry(p: Player, row: any)
	local c = p.Character
	if not c then
		return
	end
	if Game.Data.ownsGear(p, row.Id) then
		local hand, isR6 = handOf(c)
		if hand then
			local ok, err = pcall(hold, c, hand, isR6, row)
			if not ok then
				warn("[Career/BrawlWeird] the " .. row.Id .. " in hand failed:", err)
			end
		end
	else
		local held = c:FindFirstChild("Held" .. row.Id)
		if held then
			held:Destroy()
		end
	end
end

-- The loan: all of them while the brawl has `p` (its "Brawl" attribute), none the moment it hasn't.
local function lend(p: Player)
	local want = if p:GetAttribute(ATTR) == true then true else nil
	for _, row in ROWS do
		local attr = Config.gearAttr(row.Id)
		if p:GetAttribute(attr) ~= want then
			p:SetAttribute(attr, want)
		end
	end
end

local function watch(p: Player)
	for _, row in ROWS do
		p:GetAttributeChangedSignal(Config.gearAttr(row.Id)):Connect(function()
			carry(p, row)
		end)
	end
	p:GetAttributeChangedSignal(ATTR):Connect(function()
		lend(p)
	end)
	lend(p)
end

-- A still copy of each for the hotbar square's picture (client UI/ItemView), and its muzzle.
local function publish()
	local folder = ReplicatedStorage:FindFirstChild("ItemModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ItemModels"
		folder.Parent = ReplicatedStorage
	end
	for _, row in ROWS do
		local m, _, tip = Looks.build(row.Id)
		if m and tip then
			tips[row.Id] = tip
			if folder:FindFirstChild(row.Id) then
				m:Destroy()
			else
				m.Parent = folder
			end
		end
	end
end

function Weird.start(_out: any?)
	drop()
end

function Weird.clear()
	drop()
end

function Weird.stop()
	drop()
end

function Weird.init(game_: any, _out: any?, _ctx: any?)
	if inited or not W.On then
		return
	end
	inited = true
	Game = game_
	-- (What each takes off a rival: into the brawl's own table, by name, so Career/Brawl's hit and
	-- splash count them as they do every other weapon's.)
	if B.Hit then
		for name, amount in W.Hit do
			if B.Hit[name] == nil then
				B.Hit[name] = amount
			end
		end
	end
	publish()
	for _, row in ROWS do
		if Game.Gun then
			Game.Gun.arsenalFor[row.Arsenal] = fire
		end
		Game.Items.registerProp(row.Id, function(character: Model, hand: BasePart, isR6: boolean)
			hold(character, hand, isR6, row)
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p)
		paced[p] = nil
		popAt[p] = nil
		charges[p] = nil
	end)
end

-- Debug --------------------------------------------------------------------------------------------------
--   night career weird                        the switch, who has them, what's out (rounds, heads,
--                                             rockets, orbs, discs, lines, fans, fuse orbs, rings, cubes,
--                                             plasma charges, balls, fields), what's been fired and landed
--   night career weird numbers                every row's numbers and what each takes off a rival
--   night career weird "fire <id> [at|ground|sky] [times] [gap]"   that gun fired from your head, by this
--                                             part's own hook (no click, no gun in hand): at the nearest
--                                             stand-in (at), at the ground where a mirror would send it on
--                                             to them (ground), or up over them (sky); `times` shots `gap`
--                                             seconds apart (1; the gun's own pace)
--   night career weird pop                    the popper's command, as yours, whatever is in your hand
--   night career weird "blow [aimed]"         every fuse orb of yours set off now (aimed: one shot of each
--                                             goes at the nearest rival outside its blast)
--   night career weird "plasma [at]"          a plasma bomb's giant ball let go now, no charge, from your
--                                             head at the nearest stand-in (down your look with none)
--   night career weird "plasma field [up] [seconds]"   a burst at once `up` studs (100: clear of the
--                                             burst's own blast, inside its field) over the nearest
--                                             stand-in; after `seconds` (20) what the field took off them
--                                             is printed
--   night career weird "cube"                 every cube out: whose, waiting or spinning, how long it has
--                                             left, and what each of its six beams is on right now
--   night career weird "cube place [up]"      a cube of yours put at rest `up` studs (40) over the nearest
--                                             stand-in, no shot fired
--   night career weird "cube far [seconds]"   the two nearest stand-ins hung over your newest cube on the
--                                             line of its beam straight up, one 100 studs along it and one
--                                             12 studs past its end, for `seconds` (12); then both are put
--                                             back and what each lost is printed
--   night career weird "cube on"              the command, as yours, whatever is in your hand
--   night career weird "ring <hole|tube> [narrow|wide]"   one ring sent down on the nearest stand-in from
--                                             the sky, so placed that it passes them at its narrowest or its
--                                             widest (wide) with them dead centre in its hole (hole) or on
--                                             its tube (tube); what it took off them is printed a moment
--                                             after it has passed
--   night career weird "tri <hole|bar> [studs]"   one triangle sent down on the nearest stand-in from the
--                                             sky, so placed that it has flown `studs` (600) as it passes
--                                             them with them dead centre in its hole (hole) or on the middle
--                                             of a bar (bar); its size then and what it took off them are
--                                             printed a moment after it has passed
--   night career weird "storm <id|all> [shooters] [seconds] [on] [sky]"   stand-in shooters round you
--                                             (4, for 6 s) each firing that gun (all: one of each) at its
--                                             own pace at the nearest rival: what four fighters firing at
--                                             once cost. The hits are yours. `on`: they use the second
--                                             input as they go (every cube set spinning; orbs burst now and
--                                             then). `sky`: they fire up and outward into open sky instead,
--                                             so everything fired lives its whole life.
--   night career weird "trial <id> <studs> [speed] [seconds] [lead] [up] [half]"   how much lands on
--                                             someone crossing the sky: the nearest stand-in is flown from
--                                             side to side `studs` in front of you (`up` studs over your
--                                             head), `half` studs (45) either side of dead ahead, at `speed`
--                                             studs/s (110) for `seconds` (8) while that gun fires at its own
--                                             pace from your head, aimed where they are (lead 0) or where
--                                             they'll be when it gets there (lead 1). Then...
--   night career weird result                 ...what it took off them: the total, and a second
--   night career weird clear                  the storm or the trial over, everything out gone

local function count(t: { [any]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function paceOf(row: any): number
	return row.Pace or row.Cooldown
end

local function rowNamed(name: string?): any
	local want = string.lower(name or "")
	for _, row in ROWS do
		local id = string.lower(row.Id)
		if want == id or "brawl" .. want == id or want == string.lower(row.Name) then
			return row
		end
	end
	return nil
end

local function debugNumbers(): { string }
	local out = {}
	for _, row in ROWS do
		local skip = { Id = true, Arsenal = true, HoldAs = true, Name = true, Title = true, Icon = true, Hint = true }
		for _, k in { "Description", "Price", "Only", "Unlimited", "Auto", "Damage", "HeadDamage", "StunHit" } do
			skip[k] = true
		end
		for _, k in { "Noise", "Force", "Lift", "Length", "Kick", "OwnLight" } do
			skip[k] = true
		end
		local listed = {}
		for k, v in row do
			if not skip[k] then
				table.insert(listed, k .. "=" .. tostring(v))
			end
		end
		table.sort(listed)
		table.insert(
			out,
			string.format(
				"%s (%s): one every %.2fs · %s · hint %d chars",
				row.Id,
				row.Title,
				paceOf(row),
				table.concat(listed, " "),
				utf8.len(row.Hint) or #row.Hint
			)
		)
	end
	local hits = {}
	for name in W.Hit do
		table.insert(hits, name .. "=" .. tostring(B.Hit and B.Hit[name]))
	end
	table.sort(hits)
	table.insert(out, "hits: " .. table.concat(hits, " "))
	return out
end

-- The nearest rival to `from` (a stand-in first), as Brawl.rivals lists them.
local function nearestRival(Br: any, player: Player, from: Vector3): any
	local best: any, bestD = nil, math.huge
	for _, r in Br.rivals(player) do
		local d = (r.root.Position - from).Magnitude
		if d > 1 and d < bestD then
			best, bestD = r, d
		end
	end
	return best
end

-- The ground under `p` (the world's own, by this part's ray).
local function groundUnder(p: Vector3): Vector3
	local hit = workspace:Raycast(p + Vector3.new(0, 2, 0), Vector3.new(0, -600, 0), wallParams)
	return if hit then hit.Position else p - Vector3.new(0, 3, 0)
end

local function debugFire(player: Player, head: BasePart, words: { string }): any
	local Br = brawl()
	local row = rowNamed(words[2])
	if not Br or not row then
		return "fire: needs a brawl and a gun's id (fire BrawlDisc)"
	end
	refreshWalls()
	local how = string.lower(words[3] or "at")
	local times = math.clamp(math.floor(tonumber(words[4]) or 1), 1, 200)
	local gap = math.max(tonumber(words[5]) or paceOf(row), 0.03)
	local target = nearestRival(Br, player, head.Position)
	local h = target and target.model:FindFirstChildOfClass("Humanoid")
	local before = if h then h.Health else nil
	local function look(): Vector3
		local from = head.Position
		if not target then
			return head.CFrame.LookVector
		end
		local to: Vector3 = target.root.Position
		if how == "ground" then
			-- (Where a mirror lying on the ground would send it on to them.)
			local g0, g1 = groundUnder(from), groundUnder(to)
			local h0, h1 = math.max(from.Y - g0.Y, 0.5), math.max(to.Y - g1.Y, 0.5)
			to = g0:Lerp(g1, h0 / (h0 + h1))
		elseif how == "sky" then
			to += Vector3.new(0, (to - from).Magnitude * 0.8 + 30, 0)
		end
		return (to - from).Unit
	end
	task.spawn(function()
		for i = 1, times do
			if not head.Parent or not brawl() then
				break
			end
			if paced[player] then
				paced[player][row.Id] = nil -- (the command's own pace, not the gun's)
			end
			local ok, err = pcall(fire, player, row, head.Position, look(), true, 1)
			if not ok then
				warn("[Career/BrawlWeird] fire:", err)
				break
			end
			if i < times then
				task.wait(gap)
			end
		end
	end)
	return {
		Fired = row.Id,
		How = how,
		Times = times,
		Gap = gap,
		At = if not target
			then "nobody: down your look"
			elseif typeof(target.who) == "Instance" and target.who:IsA("Player") then "a player"
			else target.model.Name,
		Away = if target then math.floor((target.root.Position - head.Position).Magnitude + 0.5) else nil,
		Before = before,
		After = if h then h.Health else nil, -- (what struck at once; what flies lands later)
	}
end

-- Every fuse orb of `player`'s set off now. `aimed`: one shot of each goes straight at the nearest
-- rival outside that orb's blast.
local function debugBlow(player: Player, aimed: boolean): any
	local Br = brawl()
	local row = ROW.BrawlFuse
	if not Br or not row then
		return "blow: needs a brawl and the fuse orb"
	end
	refreshWalls()
	local now = os.clock()
	local out = {}
	for id, k in fuses do
		if k.as == player and not k.row.Bombs then
			local at = fuseAt(k, now)
			local toward: Vector3? = nil
			local away = math.huge
			local inside, beyond = 0, 0
			for _, r in Br.rivals(player) do
				local d = (r.root.Position - at).Magnitude
				if d <= row.Radius + BODY_SLACK then
					inside += 1
				else
					beyond += 1
					if aimed and d < away and d < row.ShardReach and not walled(at, r.root.Position) then
						toward, away = r.root.Position, d
					end
				end
			end
			blow(Br, id, k, at, toward)
			table.insert(
				out,
				string.format(
					"orb %d blown with %.1fs left: %d rival(s) inside its blast (%d studs), %d outside%s",
					id,
					k.blowAt - now,
					inside,
					row.Radius,
					beyond,
					if toward then string.format(", one shot sent at the one %d studs off", away) else ""
				)
			)
		end
	end
	flush()
	return if #out > 0 then out else "blow: no fuse orb of yours is out"
end

-- The plasma bomb with no charge: its giant ball let go now, or a field burst at once over the
-- nearest stand-in and what it took off them.
local function debugPlasma(player: Player, head: BasePart, words: { string }): any
	local Br = brawl()
	local row = ROW.BrawlPlasma
	if not Br or not row then
		return "plasma: needs a brawl and the plasma bomb"
	end
	refreshWalls()
	local target: any = nil
	local best = math.huge
	for _, r in Br.rivals(player) do
		local gap = (r.root.Position - head.Position).Magnitude
		if typeof(r.who) == "Instance" and not r.who:IsA("Player") and gap < best then
			target, best = r, gap
		end
	end
	if string.lower(words[2] or "at") ~= "field" then
		local look = if target then (target.root.Position - head.Position).Unit else head.CFrame.LookVector
		local id, at, secs = plasmaOut(Br, player, row, head.Position, look, player)
		flush()
		return {
			Ball = id,
			At = if target then target.model.Name else "nobody: down your look",
			Away = if target then math.floor(best + 0.5) else nil,
			HoversAt = string.format("%d, %d, %d", at.X, at.Y, at.Z),
			HoversFromYou = math.floor((at - head.Position).Magnitude + 0.5),
			BurstsIn = math.floor(secs * 100 + 0.5) / 100,
		}
	end
	local h = target and target.model:FindFirstChildOfClass("Humanoid")
	if not target or not h then
		return "plasma field: needs a stand-in (night career brawl standin)"
	end
	local up = tonumber(words[3]) or 100
	local secs = math.clamp(tonumber(words[4]) or 20, 1, 70)
	local at: Vector3 = target.root.Position + Vector3.new(0, up, 0)
	seq += 1
	local id = seq
	local before: number = h.Health
	local least = before
	local seen = h.HealthChanged:Connect(function(now: number)
		least = math.min(least, now)
	end)
	local tripped, waved, struck =
		tally["plasma small bombs tripped"] or 0,
		tally["plasma small bombs gone off in a wave"] or 0,
		tally["plasma small bombs on someone"] or 0
	plasmaBurst(Br, id, { by = player, as = player, row = row }, at)
	flush()
	local f = fields[id]
	local near = math.huge
	if f then
		for _, p in f.pos do
			near = math.min(near, (p - target.root.Position).Magnitude)
		end
	end
	task.delay(secs, function()
		seen:Disconnect()
		print(
			string.format(
				"[Career/BrawlWeird] plasma field %d, %ds: the stand-in %d studs under its middle (the "
					.. "nearest small bomb %.0f studs from them) health %d → %d at its least · small bombs "
					.. "tripped %d · gone off in waves %d · blasts on someone %d",
				id,
				secs,
				up,
				near,
				before,
				least,
				(tally["plasma small bombs tripped"] or 0) - tripped,
				(tally["plasma small bombs gone off in a wave"] or 0) - waved,
				(tally["plasma small bombs on someone"] or 0) - struck
			)
		)
	end)
	return string.format(
		"plasma field %d: burst %d studs over %s · %d small bombs, the nearest %.0f studs from them · %d waves",
		id,
		up,
		target.model.Name,
		if f then #f.pos else 0,
		near,
		if f then f.waves else 0
	)
end

-- The cubes: listed (what each beam is on), one placed, a stand-in put out of reach, set off.
local function debugCube(player: Player, words: { string }): any
	local Br = brawl()
	local row = ROW.BrawlCube
	if not Br or not row then
		return "cube: needs a brawl and the cube gun"
	end
	local what = string.lower(words[2] or "")
	local c = player.Character
	local me = c and c:FindFirstChild("HumanoidRootPart")
	local here: Vector3 = if me and me:IsA("BasePart") then me.Position else Vector3.zero
	-- (The stand-ins, nearest first.)
	local standIns: { any } = {}
	for _, r in Br.rivals(player) do
		if typeof(r.who) == "Instance" and not r.who:IsA("Player") then
			table.insert(standIns, r)
		end
	end
	table.sort(standIns, function(a, b)
		return (a.root.Position - here).Magnitude < (b.root.Position - here).Magnitude
	end)
	if what == "on" then
		return string.format("cube on: %d cube(s) set off", setOff(player, player))
	elseif what == "many" then
		-- (`cube many <n> [spread]`: n cubes at once, scattered `spread` studs round you, 10 to
		-- 60 studs up: what a frame costs with that many out.)
		local n = math.clamp(math.floor(tonumber(words[3]) or 50), 1, 1000)
		local spread = math.clamp(tonumber(words[4]) or 150, 10, 1000)
		for _ = 1, n do
			local at = here
				+ Vector3.new(rng:NextNumber(-spread, spread), rng:NextNumber(10, 60), rng:NextNumber(-spread, spread))
			cubeOut(player, row, at, anyTurn().LookVector, 0, player)
		end
		flush()
		local out = 0
		for _ in cubes do
			out += 1
		end
		return string.format("cube many: %d fired, %d out", n, out)
	elseif what == "place" then
		local target = standIns[1]
		if not target then
			return "cube place: needs a stand-in (night career brawl standin)"
		end
		local up = tonumber(words[3]) or 40
		local at = target.root.Position + Vector3.new(0, up, 0)
		local way = if me and me:IsA("BasePart") then me.CFrame.LookVector else -Vector3.zAxis
		local id = cubeOut(player, row, at, way, 0, player)
		flush()
		return string.format("cube %d placed %d studs over %s", id, up, target.model.Name)
	elseif what == "far" then
		local newest: any = nil
		local newestId = -1
		for id, k in cubes do
			if k.as == player and id > newestId then
				newest, newestId = k, id
			end
		end
		if not newest or #standIns < 2 then
			return "cube far: needs a cube of yours out and two stand-ins"
		end
		-- (Both on the line of its beam straight up while it waits: one part way along it, one
		-- past its end. They hang there, as the brawl's stand-ins do wherever they're put, and
		-- are put back where they stood afterwards.)
		local secs = math.clamp(tonumber(words[3]) or 12, 1, 60)
		local a, b = standIns[1], standIns[2]
		local ha, hb = a.model:FindFirstChildOfClass("Humanoid"), b.model:FindFirstChildOfClass("Humanoid")
		if not ha or not hb then
			return "cube far: the stand-ins have no health to read"
		end
		local backA, backB = a.model:GetPivot(), b.model:GetPivot()
		local near, past = 100, row.Reach + 12
		a.model:PivotTo(CFrame.new(newest.at + Vector3.new(0, near, 0)))
		b.model:PivotTo(CFrame.new(newest.at + Vector3.new(0, past, 0)))
		-- (The least each has been at: one that falls is stood up again whole.)
		local beforeA, beforeB = ha.Health, hb.Health
		local leastA, leastB = beforeA, beforeB
		local watchA = ha.HealthChanged:Connect(function(now: number)
			leastA = math.min(leastA, now)
		end)
		local watchB = hb.HealthChanged:Connect(function(now: number)
			leastB = math.min(leastB, now)
		end)
		task.delay(secs, function()
			watchA:Disconnect()
			watchB:Disconnect()
			print(
				string.format(
					"[Career/BrawlWeird] cube %d, %ds: the stand-in %d studs up its beam (a beam is %d long) "
						.. "health %d → %d at its least · the one %d studs up the same line, past its end, "
						.. "health %d → %d at its least",
					newestId,
					secs,
					near,
					row.Reach,
					beforeA,
					leastA,
					past,
					beforeB,
					leastB
				)
			)
			if a.model.Parent then
				a.model:PivotTo(backA)
			end
			if b.model.Parent then
				b.model:PivotTo(backB)
			end
		end)
		return string.format(
			"cube far: for %ds, %s %d studs up cube %d's beam and %s %d studs up the same line (a beam is %d long)",
			secs,
			a.model.Name,
			near,
			newestId,
			b.model.Name,
			past,
			row.Reach
		)
	end
	local now = os.clock()
	local out = {}
	local ids = {}
	for id in cubes do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local k = cubes[id]
		local state = if now < k.arrive then "on its way" elseif k.spinAt then "spinning" else "waiting"
		local turn = W.cubeTurn(row, id, k.base, if k.spinAt then math.max(0, now - k.spinAt) else 0)
		local on = {}
		for i, axis in AXES do
			local tip = k.at + turn:VectorToWorldSpace(axis) * row.Reach
			for _, r in Br.rivals(k.by) do
				local gap = segDist(k.at, tip, r.root.Position)
				if gap <= row.Touch then
					local name = if typeof(r.who) == "Instance" and r.who:IsA("Player")
						then "a player"
						else r.model.Name
					table.insert(
						on,
						string.format(
							"beam %d on %s (%.1f studs off its line, %d from the cube%s)",
							i,
							name,
							gap,
							(r.root.Position - k.at).Magnitude,
							if walled(k.at, r.root.Position)
								then (if row.Pierce then ", a wall between: burned through" else ", a wall between")
								else ""
						)
					)
				end
			end
		end
		table.insert(
			out,
			string.format(
				"cube %d (%s): %s, %.1fs left · %s",
				id,
				if k.as == player then "yours" else tostring(k.as),
				state,
				k.die - now,
				if #on > 0 then table.concat(on, "; ") else "no beam on anyone"
			)
		)
	end
	return if #out > 0 then out else "no cubes out"
end

-- One ring sent down on the nearest stand-in so that it passes them at its narrowest or widest,
-- with them dead centre in its hole or on its tube.
local function debugRing(player: Player, words: { string }): any
	local Br = brawl()
	local row = ROW.BrawlRing
	if not Br or not row then
		return "ring: needs a brawl and the ring laser"
	end
	local where = string.lower(words[2] or "hole")
	local wide = string.lower(words[3] or "narrow") == "wide"
	if where ~= "hole" and where ~= "tube" then
		return "ring hole|tube [narrow|wide]"
	end
	local c = player.Character
	local me = c and c:FindFirstChild("HumanoidRootPart")
	local target: any = nil
	local best = math.huge
	for _, r in Br.rivals(player) do
		local gap = if me and me:IsA("BasePart") then (r.root.Position - me.Position).Magnitude else 0
		if typeof(r.who) == "Instance" and not r.who:IsA("Player") and gap < best then
			target, best = r, gap
		end
	end
	local h = target and target.model:FindFirstChildOfClass("Humanoid")
	if not target or not h then
		return "ring: needs a stand-in (night career brawl standin)"
	end
	refreshWalls()
	-- (Its way: down out of the sky, a little off straight down. How far up it starts decides how
	-- old it is as it passes them, and so how wide: the ring's own sum, for the id it'll be given.)
	local id = seq + 1
	local dir = Vector3.new(0.2, -1, 0.1).Unit
	local phase = (id * row.Ripple) % 1
	local want = if wide then 0.25 else 0.75 -- (of a period: the sum's crest and its trough)
	local age = ((want - phase) % 1) * row.Period
	if age * row.Speed < 60 then
		age += row.Period
	end
	local radius = W.ringRadius(row, age, id)
	local p: Vector3 = target.root.Position
	local side = -dir:Cross(Vector3.zAxis).Unit -- (square to its way, and a little up: clear of the ground)
	local through = if where == "tube" then p + side * radius else p
	local start = through - dir * (age * row.Speed)
	local before = h.Health
	local reach: number = row.Tube * 0.5 + row.Body
	ringOut(player, row, start, dir, player)
	flush()
	task.delay(age + 0.3, function()
		print(
			string.format(
				"[Career/BrawlWeird] ring %d (%s, %s): the tube's circle %.1f studs out as it passed, "
					.. "the stand-in %.1f studs from the ring's middle · health %d → %d",
				id,
				where,
				if wide then "widest" else "narrowest",
				radius,
				if where == "tube" then radius else 0,
				before,
				h.Health
			)
		)
	end)
	return {
		Ring = id,
		Case = where .. ", " .. (if wide then "widest" else "narrowest"),
		TubeCircle = math.floor(radius * 10 + 0.5) / 10,
		StandInFromMiddle = if where == "tube" then math.floor(radius * 10 + 0.5) / 10 else 0,
		HitsWithin = string.format("%.1f to %.1f studs from the middle", radius - reach, radius + reach),
		PassesIn = math.floor(age * 100 + 0.5) / 100,
		Before = before,
	}
end

-- One triangle sent down on the nearest stand-in so that it has flown `studs` when it passes
-- them, with them dead centre in its hole or on the middle of one of its bars.
local function debugTri(player: Player, words: { string }): any
	local Br = brawl()
	local row = ROW.BrawlTri
	if not Br or not row then
		return "tri: needs a brawl and the triangle laser"
	end
	local where = string.lower(words[2] or "hole")
	if where ~= "hole" and where ~= "bar" then
		return "tri hole|bar [studs]"
	end
	local flown = math.clamp(tonumber(words[3]) or 600, 20, row.Speed * row.Life - 20)
	local c = player.Character
	local me = c and c:FindFirstChild("HumanoidRootPart")
	local target: any = nil
	local best = math.huge
	for _, r in Br.rivals(player) do
		local gap = if me and me:IsA("BasePart") then (r.root.Position - me.Position).Magnitude else 0
		if typeof(r.who) == "Instance" and not r.who:IsA("Player") and gap < best then
			target, best = r, gap
		end
	end
	local h = target and target.model:FindFirstChildOfClass("Humanoid")
	if not target or not h then
		return "tri: needs a stand-in (night career brawl standin)"
	end
	refreshWalls()
	local id = seq + 1
	local dir = Vector3.new(0.2, -1, 0.1).Unit
	local radius = W.triRadius(row, flown)
	local bar = W.triBar(row, radius)
	local reach: number = bar * 0.5 + row.Body
	-- (The middle of the bar opposite its first corner: half its size from its middle, the other
	-- way, in its own face as it'll be turned.)
	local face = W.faceOn(dir, W.triRoll(row, id))
	local p: Vector3 = target.root.Position
	local through = if where == "bar" then p + face.UpVector * (radius * 0.5) else p
	local start = through - dir * flown
	local before = h.Health
	ringOut(player, row, start, dir, player)
	flush()
	task.delay(flown / row.Speed + 0.3, function()
		print(
			string.format(
				"[Career/BrawlWeird] triangle %d (%s, %d studs flown): its corners %.1f studs out and its "
					.. "bars %.1f from its middle as it passed, the stand-in %.1f studs from its middle "
					.. "· health %d → %d",
				id,
				where,
				flown,
				radius,
				radius * 0.5,
				if where == "bar" then radius * 0.5 else 0,
				before,
				h.Health
			)
		)
	end)
	return {
		Triangle = id,
		Case = where,
		Flown = flown,
		Corners = math.floor(radius * 10 + 0.5) / 10,
		BarsFromMiddle = math.floor(radius * 5 + 0.5) / 10,
		BarThick = math.floor(bar * 10 + 0.5) / 10,
		HitsWithinOfABar = math.floor(reach * 10 + 0.5) / 10,
		PassesIn = math.floor(flown / row.Speed * 100 + 0.5) / 100,
		Before = before,
	}
end

local function debugStorm(player: Player, head: BasePart, words: { string }): string
	local Br = brawl()
	if not Br then
		return "storm: no brawl on"
	end
	local which: { any } = {}
	for _, row in ROWS do
		if words[2] == "all" or rowNamed(words[2]) == row then
			table.insert(which, row)
		end
	end
	if #which == 0 then
		return "storm: which gun? (all, or a row's id)"
	end
	local shooters = math.clamp(math.floor(tonumber(words[3]) or 4), 1, 8)
	local secs = math.clamp(tonumber(words[4]) or 6, 1, 120)
	local setting, sky = false, false
	for i = 5, #words do
		local word = string.lower(words[i])
		setting = setting or word == "on" -- (the second input used as they go)
		sky = sky or word == "sky" -- (fired up into open sky: everything lives its whole life)
	end
	storm += 1
	local mine = storm
	local t0 = os.clock()
	for gi, row in which do
		for k = 1, shooters do
			task.spawn(function()
				local a = (k - 1 + (gi - 1) / #which) / shooters * math.pi * 2
				while storm == mine and os.clock() - t0 < secs and head.Parent and brawl() do
					local from = head.Position + Vector3.new(math.cos(a) * 7, 1.5, math.sin(a) * 7)
					local look = head.CFrame.LookVector
					local best = math.huge
					for _, r in Br.rivals(player) do
						local gap = r.root.Position - from
						if gap.Magnitude < best and gap.Magnitude > 1 then
							best, look = gap.Magnitude, gap.Unit
						end
					end
					if sky then
						-- (Up and out their own side, no two shots the same way.)
						local round = a + rng:NextNumber(-0.7, 0.7)
						look = Vector3.new(math.cos(round), rng:NextNumber(0.35, 1.3), math.sin(round)).Unit
					end
					if row.Id == "BrawlGeyser" then
						look = (look - Vector3.new(0, 0.9, 0)).Unit -- (at the ground between them)
					end
					local as = "storm" .. gi .. "." .. k
					local ok, err = pcall(fire, player, row, from, look, true, 1, as)
					if not ok then
						warn("[Career/BrawlWeird] storm:", err)
						return
					end
					if setting and row.Id == "BrawlCube" then
						setOff(player, as)
					elseif setting and row.Id == "BrawlPopper" and rng:NextNumber() < 0.15 then
						pop(player, as)
					end
					task.wait(paceOf(row))
				end
			end)
		end
	end
	return string.format("storm: %d shooter(s) × %d gun(s) for %ds", shooters, #which, secs)
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.1 then f.Unit else Vector3.zAxis
end

local function debugTrial(player: Player, head: BasePart, words: { string }): string
	local Br = brawl()
	local row = rowNamed(words[2])
	local dist = tonumber(words[3])
	if not Br or not row or not dist then
		return "trial: needs a brawl, a gun's id and how far (trial BrawlSwerve 80)"
	end
	local speed = math.clamp(tonumber(words[4]) or 110, 0, 400)
	local secs = math.clamp(tonumber(words[5]) or 8, 1, 60)
	local lead = math.clamp(tonumber(words[6]) or 0, 0, 1)
	local up = tonumber(words[7]) or 0
	-- (The nearest stand-in: a fighter that isn't a player.)
	local target: any = nil
	local best = math.huge
	for _, r in Br.rivals(player) do
		local gap = (r.root.Position - head.Position).Magnitude
		if typeof(r.who) == "Instance" and not r.who:IsA("Player") and gap < best then
			target, best = r, gap
		end
	end
	local h = target and target.model:FindFirstChildOfClass("Humanoid")
	if not target or not h then
		return "trial: needs a stand-in (night career brawl standin)"
	end
	local look = flat(head.CFrame.LookVector)
	local side = look:Cross(Vector3.yAxis).Unit
	local centre = head.Position + look * dist + Vector3.new(0, up, 0)
	local half = math.clamp(tonumber(words[8]) or 45, 1, 1500) -- studs either side of dead ahead that they fly to
	storm += 1
	local mine = storm
	lastTrial = "running"
	task.spawn(function()
		-- (What lands is counted off their health every frame and given straight back, so they
		-- never fall: Career/Brawl holds a fighter's MaxHealth to its own, so it can't be raised.)
		local took = 0
		h.Health = h.MaxHealth
		local t0 = os.clock()
		local last = t0
		local x, way = -half, 1
		local nextShot = t0
		local shots = 0
		local flies: number = row.Speed or row.LaySpeed or 2000
		local tail = math.min(row.Life or row.Fuse or 0.6, 6) + 0.4 -- (what's out when the firing stops still lands)
		while storm == mine and os.clock() - t0 < secs + tail and target.model.Parent and brawl() do
			local now = os.clock()
			if h.Health < h.MaxHealth then
				took += h.MaxHealth - h.Health
				h.Health = h.MaxHealth
			end
			x += way * speed * (now - last)
			last = now
			if x > half then
				x, way = half, -1
			elseif x < -half then
				x, way = -half, 1
			end
			local pos = centre + side * x
			target.model:PivotTo(CFrame.new(pos))
			while now - t0 < secs and now >= nextShot do
				nextShot += paceOf(row)
				local from = head.Position
				local at = pos + side * (way * speed * ((pos - from).Magnitude / flies) * lead)
				local ok, err = pcall(fire, player, row, from, (at - from).Unit, true, 1, "trial")
				if not ok then
					warn("[Career/BrawlWeird] trial:", err)
					storm += 1
				end
				shots += 1
			end
			RunService.Heartbeat:Wait()
		end
		if h.Health < h.MaxHealth then
			took += h.MaxHealth - h.Health
			h.Health = h.MaxHealth
		end
		lastTrial = {
			Gun = row.Id,
			Studs = dist,
			Speed = speed,
			Lead = lead,
			Seconds = secs,
			Shots = shots,
			Took = math.floor(took + 0.5),
			ASecond = math.floor(took / secs * 10 + 0.5) / 10,
		}
		print(
			string.format(
				"[Career/BrawlWeird] trial %s at %d studs, %d studs/s, lead %.1f: %d off them in %ds (%.1f a second)",
				row.Id,
				dist,
				speed,
				lead,
				lastTrial.Took,
				secs,
				lastTrial.ASecond
			)
		)
	end)
	return string.format("trial: %s at %d studs, %d studs/s, lead %.1f, for %ds", row.Id, dist, speed, lead, secs)
end

function Weird.debug(d: { [string]: any })
	if not RunService:IsStudio() then
		return
	end
	d.weird = function(player: Player, arg: any): any
		if not W.On or not Game then
			return "BRAWL_WEIRD_GUNS is off"
		end
		local words = string.split(tostring(arg or "state"), " ")
		local cmd = string.lower(words[1] or "")
		if cmd == "numbers" then
			return debugNumbers()
		elseif cmd == "clear" or cmd == "stop" then
			drop()
			return "cleared"
		elseif cmd == "result" then
			return lastTrial or "no trial yet"
		elseif cmd == "pop" then
			return string.format("pop: %d orb(s) burst", pop(player, player))
		elseif cmd == "blow" then
			return debugBlow(player, string.lower(words[2] or "") == "aimed")
		elseif cmd == "ring" then
			return debugRing(player, words)
		elseif cmd == "tri" then
			return debugTri(player, words)
		elseif cmd == "cube" then
			return debugCube(player, words)
		elseif cmd == "fire" or cmd == "storm" or cmd == "trial" or cmd == "plasma" then
			local c = player.Character
			local head = c and c:FindFirstChild("Head")
			if not head or not head:IsA("BasePart") then
				return cmd .. ": no body"
			end
			if cmd == "fire" then
				return debugFire(player, head, words)
			elseif cmd == "plasma" then
				return debugPlasma(player, head, words)
			end
			return if cmd == "storm" then debugStorm(player, head, words) else debugTrial(player, head, words)
		elseif cmd ~= "state" and cmd ~= "" then
			return "weird state|numbers|fire <id> [at|ground|sky] [times] [gap]|pop|blow [aimed]|ring <hole|tube> "
				.. "[narrow|wide]|tri <hole|bar> [studs]|cube [place [up]|far [seconds]|on]"
				.. "|plasma [at|field [up] [seconds]]"
				.. "|storm <id|all> [shooters] [seconds] [on] [sky]"
				.. "|trial <id> <studs> [speed] [seconds] [lead] [up] [half]|result|clear"
		end
		local have = {}
		for i, p in Players:GetPlayers() do
			local n, held = 0, 0
			for _, row in ROWS do
				if Game.Data.ownsGear(p, row.Id) then
					n += 1
				end
				if p.Character and p.Character:FindFirstChild("Held" .. row.Id) then
					held += 1
				end
			end
			table.insert(
				have,
				string.format(
					"player %d: %d theirs, %d in hand, fighter %s, holding %s",
					i,
					n,
					held,
					tostring(p:GetAttribute(ATTR)),
					tostring(p:GetAttribute("Equipped"))
				)
			)
		end
		local rounds, heads, rockets, locked = 0, 0, 0, 0
		for _, h in homers do
			if h.kind == "swerve" then
				rounds += 1
			elseif h.kind == "rocket" then
				rockets += 1
				if h.target then
					locked += 1
				end
			else
				heads += 1
			end
		end
		local now = os.clock()
		local stuck = 0
		for _, o in orbs do
			if o.d >= o.len then
				stuck += 1
			end
		end
		local oldestLine: number? = nil
		local fuseLeft: { number } = {}
		if lines[1] then
			oldestLine = math.floor((lines[1].untilT - now) * 10 + 0.5) / 10
		end
		for _, k in fuses do
			if not k.row.Bombs then
				table.insert(fuseLeft, math.floor((k.blowAt - now) * 10 + 0.5) / 10)
			end
		end
		table.sort(fuseLeft)
		local spinning = 0
		for _, k in cubes do
			if k.spinAt then
				spinning += 1
			end
		end
		local triangles = 0
		for _, k in rings do
			if k.tri then
				triangles += 1
			end
		end
		local balls = 0
		for _, k in fuses do
			if k.row.Bombs then
				balls += 1
			end
		end
		local held, waiting = 0, 0
		for _, c in charges do
			if c.waitUntil then
				waiting += 1
			else
				held += 1
			end
		end
		local whole = 0
		for _, f in fields do
			for i in f.pos do
				if now >= f.ready[i] then
					whole += 1
				end
			end
		end
		local fired = {}
		for what, n in tally do
			table.insert(fired, what .. "=" .. n)
		end
		table.sort(fired)
		return {
			On = W.On,
			Brawl = brawl() ~= nil,
			Guns = #ROWS,
			Have = have,
			SwerveRounds = rounds,
			SwarmHeads = heads,
			Rockets = rockets,
			RocketsLocked = locked,
			Orbs = count(orbs),
			OrbsStuck = stuck,
			Discs = count(discs),
			Lines = #lines,
			OldestLineLeft = oldestLine,
			Fans = #fans,
			FuseOrbs = count(fuses) - balls,
			PlasmaCharging = held,
			PlasmaWaiting = waiting,
			PlasmaBalls = balls,
			PlasmaFields = count(fields),
			PlasmaSmallBombsWhole = whole,
			FuseLeft = table.concat(fuseLeft, " "),
			Rings = count(rings) - triangles,
			Triangles = triangles,
			Cubes = count(cubes),
			CubesSpinning = spinning,
			Stepping = stepConn ~= nil,
			Fired = table.concat(fired, " · "),
		}
	end
end

return Weird
