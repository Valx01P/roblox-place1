-- ModuleScript → Server.Nights.Career.Monsters
-- What's out there tonight (docs/CAREER.md, parts D and M): the teacher (the night's one monster,
-- never named) and the things in the dark round the neighborhood (Career/Creatures' kinds).
--   The encounters. Every so often something comes out at the dark edges near one of the crew: a
--   group of cave creeps, a grinner, the tall thing, lawn gnomes in a yard, a pair of dogs (the
--   table below, most common first). How often goes by the night's body
--   count, the people the crew has killed (residents, guests, guards, cops): with nobody dead
--   one every 4–5 minutes, out at the edges; about five dead, every 2 minutes; fifteen or more,
--   every 45–60 s, closer in and along the streets too, and more of them come looking. At most
--   about 16 are up at once (a few more late on and with a bigger crew). From 06:00 nothing new
--   comes out at all; what's out keeps going. Bodies stay all night (7 AM clears them).
--   The big one: after the crew kills a grinner, once a night, it comes out of the trees near
--   whoever did it. It calls quick grinners and shades (Creatures' BigGrinner, BigShade) until
--   it's dead; up from its second wind it's enraged: faster, and twice as many.
--   The teacher: away (parked far under the woods) until a roll brings him out, rare with nobody
--   dead and likelier the more are, never before midnight, never after 06:00, and once a night.
--   He walks the woods' edge and the dark road a few minutes, calling grinners out of the trees
--   (tougher and quicker than the rest), then goes. Out here he can be killed (40 health: guns
--   their damage, the bat 1, the axe 2, fire 0.8 a second, grenades; never the car): he drops
--   with a deep groan and lies there the rest of the heist. Next heist he's back. Let be 8 s, he
--   heals a tenth of his health a second back up to full (server/Regen; not while he's stunned
--   or down), and so do the creatures (Creatures); people never do. He never goes into a lit
--   house: a chase that ends with you inside one ends at its front door, a sound from in there
--   brings him only to the door, and he can't see in.
--   Both are passive since 2026-12-13 (the owner: "maybe bigfoot doesnt agro on you, he just
--   wanders, and if you're dumb enough to attack him first then he agros and fights, same with
--   murphy"). Each comes out as above and is after nobody: it walks about, and that's all. What
--   it does to anyone (the chase, the catch, the charge, the calls) is for whoever has hurt it,
--   till they're dead or gone or it has lost them a while; then it's passive again. The teacher's
--   switch is PASSIVE, below (Monster's profile.passive); the big one's is its block's in Creatures.
--   The cultists: 2–3 groups of 3–5 from the heist's start, on the sidewalks and the dark edges,
--   not part of the encounters (and not in the cap). They only stare, unless you hit one: then
--   the group cuts you, and takes you to the abandoned house's cell instead of killing you.
--   The night's fixtures (2026-12-13; Creatures has what each does), out from the heist's start
--   like the cultists, not encounters, not in the cap, never culled: the king (one a night, far
--   off: it calls packs of quick grinners onto whoever it's after), the shades (FIXED.shades of
--   them, each alone in a dark spot: hurt one and four more come, once; one that's gone is put
--   back in time) and the walkers (FIXED.walkers, on the park's ring path and the roadside by it:
--   they stop and stare, and sprint at whoever comes close). What the king and a shade bring out
--   is counted in the cap like any encounter (the director waits while a pack's up), and nothing
--   of theirs comes out past HARD_CAP or after 06:00.
--   The base camp (2026-12-13): nothing is ever put out there (Creatures.inBase: every spot this
--   and Creatures pick passes over it, and Creatures.spawnOne turns one down). Only a debug spawn
--   stands there: `career spawn <Kind>`, `king here`, `shade here`, `walker here`.
--   The abandoned house (kind "Abandoned", if the map has it): stocked at the heist's start,
--   dormant until someone's inside or its boards come off (Creatures.stockHouse); its cell.
--   A torch held on outdoors in the dark draws them (a "CareerLight" noise where you stand).
--
--   Monsters.init(Game, out, ctx) | Monsters.init(out)   once, at build (defines the kinds)
--   Monsters.profile() -> Monster profile          Night.monster(), every round start
--   Monsters.start(out?)                           heist start
--   Monsters.stop()                                heist over: every creature (and body) gone
--   Monsters.rebuild(out)                          a new town (Career/init, at base): the old
--                                                  one's house, cell and road forgotten, his walk
--                                                  and his waiting spot taken from the new one
--   Monsters.bodyCount() -> number                 people killed this heist
--   Monsters.describe() -> string
--   Monsters.debug(d)   career creatures | spawn <Kind> | kills <n> |
--                       teacher hp|hit|kill|call|provoke|calm|go |
--                       hp [radius] | cultists [provoke] | cell open|take|wake | monsters |
--                       king [here|go|call|kill] | shade [here|go|hit] | walker [here|park|go] |
--                       pace [radius] | basecamp [n]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Server = script.Parent.Parent.Parent
local TeacherRig = require(Server.TeacherRig)
local Creatures = require(script.Parent.Creatures)

local Monsters = {}

Monsters.GRINNER = Creatures.K.Grinner
Monsters.DOG = Creatures.K.Dog

local V3 = Vector3.new

-- Tunables ---------------------------------------------------------------------------------------------

local NIGHT_START = 23 * 60 -- CareerClock: minutes since midnight
local MIDNIGHT = 60 -- (minutes after 23:00)
local DAWN = 420 -- 06:00: nothing new comes out from here on

-- Seconds between encounters by the body count, straight lines between these, ± RATE_JITTER.
local RATE = { { 0, 270 }, { 5, 120 }, { 15, 52 } }
local RATE_JITTER = 0.11
local FIRST = { 70, 130 } -- (the first of the night: the woods aren't empty for four minutes)
local CAP = 14 -- up at once outdoors, + 1 every two hours, + 1 a survivor past the first (≤ 3)
local CAP_MAX = 20
local LINGER = 240 -- seconds: one out this long that's after nobody, far from everyone, goes
local LINGER_CLEAR = 160

-- Most common first. (The big one and the teacher aren't in it: see above.)
local WEIGHTS = {
	{ "Creep", 42 },
	{ "Grinner", 24 },
	{ "Hall", 12 },
	{ "Gnome", 12 },
	-- (no dogs: the user's call, 2026-12-11. Their def stays in Creatures, never spawned.)
	-- (no king, shades or walkers: they're the night's fixtures, below, since 2026-12-13.)
}
local SIZES = {
	Creep = { 2, 3 },
	Grinner = { 1, 1 },
	Hall = { 1, 1 },
	Gnome = { 2, 4 },
	Dog = { 2, 2 },
	Summoned = { 5, 8 }, -- (debug spawn: a pack as the king calls one)
	ShadeKin = { 4, 4 }, -- (debug spawn: the four)
}
local SPREAD = { Creep = 6, Gnome = 9, Dog = 4, Summoned = 8, ShadeKin = 8 }
local CULT_GROUPS = { 2, 3 } -- (from the heist's start; a crew of three or more always gets 3)
local STALKS = { Grinner = true, Dog = true } -- (they find you themselves: Minions' stalk)

-- The night's fixtures, put out once at the heist's start (the king: one, Creatures.king's own rule).
local FIXED = {
	shades = { 3, 4 }, -- originals, each in its own dark spot
	shadeRefill = 300, -- seconds: this often, one that's gone is put back somewhere dark (not from 06:00)
	walkers = { 1, 2 }, -- on the park's walk (a crew of three or more always gets 2)
}
-- What the king and the shades bring out can go past the cap (a pack is 8), never past this.
local HARD_CAP = 28

local BIGFOOT_AFTER = { 20, 40 } -- seconds after the grinner's down
local BIGFOOT_GIVE_UP = 180 -- (nobody out on foot all that while: the next grinner may bring it)

-- The teacher.
-- The switch (2026-12-13; the owner: "... if you're dumb enough to attack him first then he agros
-- and fights, same with murphy"). true: he's after nobody until one of the crew hurts him
-- (Monster's profile.passive): he walks his rounds, makes nobody out, catches nobody, comes to no
-- noise and calls nothing out of the trees. Whoever hurts him he's after as he always was, and
-- then he calls. false: he hunts whoever he finds, as he did until then.
local PASSIVE = true
-- A foe he hasn't seen, heard running or been hurt by in this many seconds he lets be (one that's
-- killed or gone, at once; the time he's stunned or down isn't counted). None left: passive again.
local FORGET = 30
local ROLL_EVERY = 20
local ROLL_BASE = 0.006 -- (a chance each roll: about one night in five with nobody dead)
local ROLL_PER_KILL = 0.004
local ROLL_MAX = 0.07
local ROLL_LAST = 400 -- (05:40: none so late he'd only just be out at six)
local OUT_TIME = { 180, 270 } -- seconds he's out, then he goes
local LEAVE_FORCE = 45 -- (still seen this long after: he goes anyway, if nobody's close)
local KILLABLE = { health = 40, burn = 0.8, regen = true } -- (regen: server/Regen's 8 s, 10% a second)
local CALL_FIRST = { 25, 40 }
local CALL_GAP = { 45, 70 }
local CALL_TIME = 1.8
local CALL_CAP = 3 -- his grinners up at once, + 1 a survivor past the first
local CALL_CAP_MAX = 7
local SHOVE_TIME = 0.9

local LIGHT_GAP = 8 -- a torch on outdoors draws them this often (per survivor)
local LIGHT_NOISE = 85

local THOUGHT_CALL = "He's calling something out of the trees."
local THOUGHT_DOWN = "He isn't getting up. Not this time."

-- State ----------------------------------------------------------------------------------------------

local Game: any = nil
local started = false -- (init's loops: once, whatever calls it again)
local map: any = nil
local active = false
local rng = Random.new()
local lastLight: { [Player]: number } = {}
local Base: any = nil

local kills = 0
local counted: { [Model]: boolean } = {}
local lastAt = 0 -- (the last encounter)
local jitter = 1
local firstAt = 0
local nextTry = 0

local shadesTonight = 0 -- (how many originals this heist keeps up)
local shadeRefillAt = 0

local bigfoot = { done = false, pending = false, who = nil :: Player?, at = 0, giveUpAt = 0 }

local teacher = {
	shown = false, -- (once a night)
	out = false,
	dead = false,
	outUntil = 0,
	leaving = false,
	leaveBy = 0,
	nextRoll = 0,
	nextCall = 0,
	calledOnce = false,
	beatUntil = nil :: number?,
	beatFace = nil :: Vector3?,
	near = nil :: Player?, -- (who he comes out near)
}

local patrol: { Vector3 } = {} -- (handed to Monster once; refilled in place)
local parked = true
local parkAt: Vector3 = V3(4000, -300, 0)
local api: any = nil
local nextWakeTry = 0
local hooked = { car = false }

local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end

local function rand(r: { number }): number
	return r[1] + rng:NextNumber() * (r[2] - r[1])
end

local function gs(): Instance
	return Net.gameState()
end

-- Minutes since 23:00, or nil out of the heist.
local function nightMinutes(): number?
	local g = gs()
	if g:GetAttribute("CareerPhase") ~= "Heist" then
		return nil
	end
	local clock = g:GetAttribute("CareerClock")
	if typeof(clock) ~= "number" then
		return 0
	end
	return (clock - NIGHT_START) % 1440
end

-- Nothing new comes out: it's six (CareerClock 360 on), or not the heist.
local function dawn(): boolean
	local m = nightMinutes()
	return m == nil or m >= DAWN
end

local function survivors(): { Player }
	return if Game and Game.Survivors then Game.Survivors.alivePlayers() else {}
end

local function rootOf(p: Player): BasePart?
	return if Game and Game.Survivors then Game.Survivors.root(p) else nil
end

local function participants(): number
	local ok, list = pcall(function()
		return Game.Nights.participants()
	end)
	return math.max(1, if ok and type(list) == "table" then #list else #survivors())
end

local function riding(p: Player): boolean
	if p:GetAttribute("Riding") then
		return true
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

-- Out on foot in the dark: not hidden, not in a car, not in a lit house or the truck.
local function outside(p: Player): BasePart?
	local r = rootOf(p)
	if
		not r
		or p:GetAttribute("Hidden")
		or p:GetAttribute("CareerCuffing")
		or riding(p)
		or Creatures.refuge(r.Position)
		or Creatures.shunned(p) -- (the police after them: Creatures' Keeping clear of the police)
		or Creatures.aloft(p) -- (flying, out of reach: Creatures' Up in the air)
	then
		return nil
	end
	return r
end

-- (`among`: only one of these, keyed by player. The teacher's foes, while he's PASSIVE.)
local function nearestSurvivor(pos: Vector3, range: number, among: { [Player]: any }?): (Player?, BasePart?)
	local best, bestR, bestD = nil, nil, range
	for _, p in survivors() do
		local r = if among == nil or among[p] ~= nil then outside(p) else nil
		if r then
			local d = (r.Position - pos).Magnitude
			if d < bestD then
				best, bestR, bestD = p, r, d
			end
		end
	end
	return best, bestR
end

local function thinkNear(pos: Vector3, range: number, text: string)
	for _, p in survivors() do
		local r = rootOf(p)
		if r and (r.Position - pos).Magnitude < range then
			Net.Event:FireClient(p, "Thought", text)
		end
	end
end

local function inTruck(pos: Vector3): boolean
	if Base == nil then
		local ok, b = pcall(require, script.Parent:FindFirstChild("Base") :: any)
		Base = if ok and type(b) == "table" then b else false
	end
	return Base ~= false and type(Base.inTruck) == "function" and Base.inTruck(pos) == true
end

-- The body count ---------------------------------------------------------------------------------------
-- People killed this heist (Bystanders.onKilled: residents, guests, guards, cops, by gun, grenade, car
-- or anything). Not creatures, not the teacher.

function Monsters.bodyCount(): number
	return kills
end

local function counts(model: Model)
	if not active or counted[model] or gs():GetAttribute("CareerPhase") ~= "Heist" then
		return
	end
	counted[model] = true
	kills += 1
end

-- (Without Bystanders.onKilled: the bodies in the people's folders, every couple of seconds.)
local function pollBodies()
	for _, name in { "CareerResidents", "CareerPolice" } do
		local f = workspace:FindFirstChild(name)
		if f then
			for _, m in f:GetDescendants() do
				if m:IsA("Model") and m:GetAttribute("BystanderDead") then
					counts(m)
				end
			end
		end
	end
end

-- The encounters ----------------------------------------------------------------------------------------

local function interval(k: number): number
	if k <= RATE[1][1] then
		return RATE[1][2]
	end
	for i = 2, #RATE do
		local a, b = RATE[i - 1], RATE[i]
		if k <= b[1] then
			return a[2] + (b[2] - a[2]) * (k - a[1]) / (b[1] - a[1])
		end
	end
	return RATE[#RATE][2]
end

local function cap(): number
	local m = nightMinutes() or 0
	return math.min(CAP_MAX, CAP + math.floor(m / 120) + math.min(3, participants() - 1))
end

-- (Not the house's, not the cultists, not the fixtures: they're there from the start, apart from all
-- this. What the king and a shade bring out is in it.)
local function outdoorAlive(): number
	return Creatures.alive(function(info)
		return not info.house and not info.fixed and info.key ~= "Cultist"
	end)
end

local function nextEncounter(): number
	if lastAt == 0 then
		return firstAt
	end
	return lastAt + interval(kills) * jitter
end

local function pickKind(): string
	local total = 0
	for _, w in WEIGHTS do
		total += w[2]
	end
	local r = rng:NextNumber() * total
	for _, w in WEIGHTS do
		r -= w[2]
		if r <= 0 then
			return w[1]
		end
	end
	return WEIGHTS[1][1]
end

-- How far out, by the body count: the dark edges at first, closer in later.
local function ranges(k: number): (number, number, number)
	local f = math.clamp(k / 15, 0, 1)
	return 105 - 50 * f, 200 - 80 * f, 85 - 40 * f
end

-- Who it comes out near: one of the crew out on foot (else anyone: it waits in the dark outside).
local function pickWho(): (Player?, BasePart?)
	local outs, any = {}, {}
	for _, p in survivors() do
		local r = rootOf(p)
		if r then
			table.insert(any, p)
			if outside(p) then
				table.insert(outs, p)
			end
		end
	end
	local list = if #outs > 0 then outs else any
	if #list == 0 then
		return nil, nil
	end
	local p = list[rng:NextInteger(1, #list)]
	return p, rootOf(p)
end

local function placeFor(key: string, pos: Vector3, k: number): Vector3?
	local lo, hi, clear = ranges(k)
	local at: Vector3? = nil
	if key == "Gnome" then
		at = Creatures.yardSpot(pos, lo * 0.5, hi, clear * 0.6)
	else
		local street = if k >= 15 then 0.4 elseif k >= 5 then 0.15 else 0
		if rng:NextNumber() < street then
			at = Creatures.streetSpot(pos, lo, hi, clear)
		end
	end
	return at
		or Creatures.wildSpot(pos, lo, hi, clear)
		or Creatures.wildSpot(pos, lo * 0.7, hi * 1.5, clear * 0.8)
		or Creatures.wildSpot(nil, 0, math.huge, clear)
end

-- Something comes out (`key`, else a roll on the table). `force`: the cap and the hour don't matter
-- (debug). Returns how many came.
local function encounter(t: number, key: string?, force: boolean?): number
	if not force and dawn() then
		return 0
	end
	local room = cap() - outdoorAlive()
	if room <= 0 and not force then
		return 0
	end
	local who, r = pickWho()
	if not who or not r then
		return 0
	end
	if not force and Creatures.shunned(who) then
		return 0 -- (nobody else to come out near: nothing comes out at a police chase)
	end
	local k = kills
	local kind = key or pickKind()
	local at = placeFor(kind, r.Position, k)
	if not at then
		return 0
	end
	local size = SIZES[kind] or { 1, 1 }
	local n = rng:NextInteger(size[1], size[2])
	if kind == "Creep" and k >= 10 and rng:NextNumber() < 0.5 then
		n += 1
	end
	if kind == "Grinner" and k >= 15 and rng:NextNumber() < 0.3 then
		n += 1
	end
	if not force then
		n = math.min(n, math.max(1, room))
	end
	local group = Creatures.group(kind, at, n, SPREAD[kind], r.Position)
	if #group == 0 then
		return 0
	end
	lastAt = t
	jitter = 1 + (rng:NextNumber() * 2 - 1) * RATE_JITTER
	-- With more dead, more of them come looking (the stalkers find you on their own).
	local lure = math.clamp(0.15 + k * 0.05, 0.15, 0.9)
	local target = r.Position
	for _, m in group do
		if STALKS[kind] then
			Game.Minions.rehome(m, at:Lerp(target, 0.4))
		elseif not Creatures.letsBe(m, who) and rng:NextNumber() < lure then
			-- (The monster mask, Creatures.letsBe: one that lets them be is out there, and doesn't
			-- come looking for them.)
			Game.Minions.rehome(m, at:Lerp(target, 0.55))
			local off = V3(rng:NextNumber(-8, 8), 0, rng:NextNumber(-8, 8))
			Game.Minions.investigate(m, target + off)
		end
	end
	return #group
end

-- What's been out a long while after nobody, far from everyone and out of sight, goes back into the
-- dark (room for what comes next). Never the big one, the dead, the house's, or a fixture.
local function cull(t: number)
	for m, info in Creatures.tracked() do
		local st = m:GetAttribute("MinionState")
		local tid = m:GetAttribute("TargetId")
		if
			m.Parent
			and not info.house
			and not info.fixed
			and info.key ~= "Bigfoot"
			and info.key ~= "Bigger" -- (the one that comes when the first's killed)
			and info.key ~= "Cultist"
			and t - info.at > LINGER
			and st ~= "Dead"
			and st ~= "Chase"
			and st ~= "Stalk"
			and (typeof(tid) ~= "number" or tid == 0)
		then
			local root = m.PrimaryPart
			if root and Creatures.hidden(root.Position, LINGER_CLEAR) then
				m:Destroy()
			end
		end
	end
end

-- The big one: once a night, a while after the crew kills a grinner, near whoever did it.
local function onGrinnerDeath(_model: Model, killer: Player?)
	if not active or bigfoot.done or bigfoot.pending or not killer or dawn() then
		return
	end
	bigfoot.pending = true
	bigfoot.who = killer
	bigfoot.at = os.clock() + rand(BIGFOOT_AFTER)
	bigfoot.giveUpAt = bigfoot.at + BIGFOOT_GIVE_UP
end

local function bigfootStep(t: number)
	if not bigfoot.pending or t < bigfoot.at then
		return
	end
	if dawn() or t > bigfoot.giveUpAt then
		bigfoot.pending = false
		return
	end
	local who = bigfoot.who
	if not (who and who.Parent and Game.Survivors.isAlive(who) and outside(who)) then
		who = nil
		for _, p in survivors() do
			if outside(p) then
				who = p
				break
			end
		end
	end
	if who and Creatures.bigfoot(who) then
		bigfoot.done = true
		bigfoot.pending = false
	else
		bigfoot.at = t + 5
	end
end

local function direct(t: number)
	if not nightMinutes() then
		return
	end
	bigfootStep(t)
	if t >= nextEncounter() and t >= nextTry then
		if encounter(t) == 0 then
			nextTry = t + 8 -- (nowhere to put it, or no room: try again in a bit)
		end
	end
	-- An original shade that's gone (killed, or off after its kill): another, somewhere dark.
	if t >= shadeRefillAt then
		shadeRefillAt = t + FIXED.shadeRefill
		if not dawn() and Creatures.shadesUp() < shadesTonight then
			Creatures.shade()
		end
	end
end

-- The night's fixtures, out at the heist's start: the king, the shades, the walkers (each on its
-- own: one that can't be put out doesn't stop the rest).
local function fixtures()
	local function put(what: string, f: () -> ())
		local ok, err = pcall(f)
		if not ok then
			warn("[Career/Monsters] " .. what .. ":", err)
		end
	end
	put("king", function()
		Creatures.king()
	end)
	put("shades", function()
		Creatures.shades(shadesTonight)
	end)
	put("walkers", function()
		local n = if participants() >= 3 then FIXED.walkers[2] else rng:NextInteger(FIXED.walkers[1], FIXED.walkers[2])
		for _ = 1, n do
			Creatures.walker()
		end
	end)
end

-- A torch on, outdoors in the dark: something out there notices.
local function lights(t: number)
	if not nightMinutes() then
		return
	end
	for _, p in survivors() do
		if p:GetAttribute("FlashlightOn") and t - (lastLight[p] or -math.huge) > LIGHT_GAP then
			local r = rootOf(p)
			if r and not Creatures.refuge(r.Position) then
				lastLight[p] = t
				Game.Noise.emit(r.Position, LIGHT_NOISE, "CareerLight", p)
			end
		end
	end
end

-- The teacher ------------------------------------------------------------------------------------------

-- The woods' edge (each wild's rim, toward the houses) and the dark stretches of road. None of it
-- in the base camp.
local function fillPatrol()
	table.clear(patrol)
	local centre = V3(4000, 0, 0)
	local houses = (map and map.Houses) or {}
	if #houses > 0 then
		local sum = Vector3.zero
		for _, h in houses do
			sum += if typeof(h.front) == "CFrame" then h.front.Position else Vector3.zero
		end
		centre = sum / #houses
	end
	for _, w in (map and map.Wilds) or {} do
		local c = w.center
		local toward = flat(centre - c)
		local dir = if toward.Magnitude > 1 then toward.Unit else V3(1, 0, 0)
		for _, turn in { -0.6, 0, 0.6 } do
			local d = CFrame.Angles(0, turn, 0):VectorToWorldSpace(dir)
			local g = Creatures.ground(c + d * (w.radius or 40) * 0.8)
			if g and not Creatures.refuge(g) and not Creatures.inBase(g) then
				table.insert(patrol, g + V3(0, 2, 0))
			end
		end
	end
	local nodes = (map and map.Road and map.Road.nodes) or {}
	for i, n in nodes do
		if i % 2 == 0 and typeof(n) == "Vector3" and not Creatures.lampNear(n, 32) then
			local g = Creatures.ground(n)
			if g and not Creatures.refuge(g) and not Creatures.inBase(g) then
				table.insert(patrol, g + V3(0, 2, 0))
			end
		end
	end
	if #patrol == 0 then
		for _, n in nodes do
			if typeof(n) == "Vector3" and not Creatures.inBase(n) then
				table.insert(patrol, n + V3(0, 2, 0))
			end
		end
	end
	if #patrol == 0 then
		table.insert(patrol, centre + V3(0, 4, 0))
	end
end

-- Where he waits while he's away: far under the woods' farthest corner, anchored.
local function pickPark(): Vector3
	local base = if map and typeof(map.TruckSpot) == "CFrame" then map.TruckSpot.Position else V3(4700, 0, 700)
	local best, bestD = V3(3050, 0, -950), -1
	for _, w in (map and map.Wilds) or {} do
		local d = flat(w.center - base).Magnitude
		if d > bestD then
			best, bestD = w.center, d
		end
	end
	local g = Creatures.ground(best) or best
	return g - V3(0, 220, 0)
end

local function teleport(cf: CFrame)
	local model, humanoid, root = api.parts()
	if not model or not root then
		return
	end
	model:PivotTo(cf)
	root.AssemblyLinearVelocity = Vector3.zero
	if humanoid then
		humanoid:MoveTo(cf.Position)
	end
end

local function park()
	local _, humanoid, root = api.parts()
	if not root or api.state() == "Dead" then
		return
	end
	parked = true
	teacher.beatUntil = nil
	api.setState("Away")
	api.setGoal(nil)
	teleport(CFrame.new(parkAt))
	root.Anchored = true
	if humanoid then
		humanoid.WalkSpeed = 0
	end
end

-- Where he comes out: in the trees somewhere near `near`, out of everyone's sight (else anywhere
-- in them; never the base camp: Creatures.wildSpot).
local function wakeSpot(near: Vector3?): Vector3?
	local box = V3(3, 8, 3)
	return (near and Creatures.wildSpot(near, 110, 220, 100, box))
		or (near and Creatures.wildSpot(near, 80, 320, 80, box))
		or Creatures.wildSpot(nil, 0, math.huge, 130, box)
end

-- PASSIVE: who he's after (Monster's foes: each with the seconds it has left), or nil when he
-- isn't passive (anyone will do). `atPeace`: passive, and after nobody.
local function foes(): { [Player]: number }?
	if not PASSIVE then
		return nil
	end
	return if api and api.foes then api.foes() else {}
end

local function atPeace(): boolean
	local f = foes()
	return f ~= nil and next(f) == nil
end

-- For the debug lines: PASSIVE (he's after nobody), or PROVOKED and by whom, each with the seconds
-- he'd take to let them be if he lost them now.
local function mood(): string
	local f = foes()
	if not f then
		return "hunts anyone (PASSIVE is off)"
	end
	local list = {}
	for p, left in f do
		table.insert(list, string.format("%s %ds", p.Name, math.ceil(left)))
	end
	table.sort(list)
	return if #list == 0
		then "PASSIVE (after nobody)"
		else string.format("PROVOKED (foes: %s)", table.concat(list, ", "))
end

-- Out of the trees somewhere near one of the crew (out of their sight), and off toward them
-- (PASSIVE: he doesn't go toward anyone; he starts his rounds from there).
local function wake(): boolean
	local _, _, root = api.parts()
	if not root then
		return false
	end
	local who = teacher.near
	local r = if who and who.Parent then outside(who) else nil
	if not r then
		who, r = pickWho()
	end
	local near = r and r.Position
	local at = wakeSpot(near)
	if not at then
		return false
	end
	local look = if near then near else at + V3(0, 0, -1)
	teleport(CFrame.lookAt(at + V3(0, 3, 0), V3(look.X, at.Y + 3, look.Z)))
	root.Anchored = false
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	parked = false
	api.startPatrol()
	if near and not PASSIVE then
		api.investigate(at:Lerp(near, 0.7))
	end
	return true
end

-- Out he comes (the roll, or debug): once a night.
local function summon(t: number, dur: number?, near: Player?)
	teacher.shown = true
	teacher.out = true
	teacher.leaving = false
	teacher.outUntil = t + (dur or rand(OUT_TIME))
	teacher.nextCall = t + rand(CALL_FIRST)
	teacher.near = near
	nextWakeTry = 0
end

local function teacherRoll(t: number)
	if not Config.Teacher or teacher.shown or teacher.dead or t < teacher.nextRoll then
		return
	end
	local m = nightMinutes()
	if not m or m < MIDNIGHT or m >= ROLL_LAST then
		return
	end
	teacher.nextRoll = t + ROLL_EVERY
	if rng:NextNumber() < math.min(ROLL_MAX, ROLL_BASE + ROLL_PER_KILL * kills) then
		summon(t)
	end
end

local function calledUp(): number
	return Creatures.alive(function(info)
		return info.called == true
	end)
end

local function callCap(): number
	return math.min(CALL_CAP_MAX, CALL_CAP + participants() - 1)
end

local function growl(head: BasePart?, speed: number, volume: number, far: number)
	if head then
		Net.Event:FireAllClients(
			"Sfx",
			"MonsterGrowl",
			head,
			{ PlaybackSpeed = speed, Volume = volume, RollOffMaxDistance = far }
		)
	end
end

-- He stands, throws his head back and calls, low; a moment later grinners come out of the trees
-- behind him, and go to where whoever's nearest was standing (PASSIVE: the nearest of his foes;
-- `tick` doesn't have him call at all while he's after nobody).
local function startCall(a: any, t: number, root: BasePart): boolean
	teacher.nextCall = t + rand(CALL_GAP)
	if teacher.dead or dawn() then
		return false
	end
	local room = math.min(callCap() - calledUp(), cap() - outdoorAlive())
	if room <= 0 then
		return false
	end
	local who, r = nearestSurvivor(root.Position, 170, foes())
	if not who or not r then
		return false
	end
	local away = flat(root.Position - r.Position)
	local at = Creatures.spotNear(root.Position, away, 30, 24) or Creatures.spotNear(root.Position, -away, 34, 24)
	if not at then
		teacher.nextCall = t + 8
		return false
	end
	local n = math.min(room, rng:NextInteger(1, 2) + (if participants() >= 3 then 1 else 0))
	a.setState("Calling")
	teacher.beatUntil = t + CALL_TIME
	teacher.beatFace = r.Position
	local model = a.parts()
	growl(model and model:FindFirstChild("Head") :: BasePart?, 0.5, 1.7, 260)
	task.delay(1, function()
		if teacher.dead or not teacher.out or not active then
			return
		end
		local wr = rootOf(who)
		Creatures.called(at, n, if wr then wr.Position else r.Position)
	end)
	if not teacher.calledOnce then
		teacher.calledOnce = true
		local pos = root.Position
		task.delay(2.6, function()
			thinkNear(pos, 180, THOUGHT_CALL)
		end)
	end
	return true
end

-- His beat's over: he goes to look where whoever's nearest stands (PASSIVE: the nearest of his
-- foes; after nobody, back to his rounds. A car driven into him gets the swing and no more).
local function afterBeat(a: any, root: BasePart)
	local _, r = nearestSurvivor(root.Position, 150, foes())
	if r then
		a.investigate(r.Position)
	else
		a.startPatrol()
	end
end

local function face(root: BasePart, at: Vector3)
	local look = V3(at.X, root.Position.Y, at.Z)
	if (look - root.Position).Magnitude > 0.2 then
		root.CFrame = CFrame.lookAt(root.Position, look)
	end
end

local function tick(a: any, t: number): boolean
	api = a
	local _, humanoid, root = a.parts()
	if not humanoid or not root then
		return false
	end
	local st = a.state()
	if st == "Dead" then
		return true
	end
	if not teacher.out then
		if not parked or st ~= "Away" then
			park()
		end
		humanoid.WalkSpeed = 0
		return true
	end
	if parked then
		if t >= nextWakeTry and not dawn() then -- (no first sight of him after six)
			nextWakeTry = t + 3
			wake()
		end
		if parked then
			humanoid.WalkSpeed = 0
			return true
		end
	end
	-- His beats: the call, the swing at a car that hit him.
	if teacher.beatUntil then
		if (st == "Calling" or st == "Slash") and t < teacher.beatUntil then
			humanoid.WalkSpeed = 0
			humanoid:MoveTo(root.Position)
			if teacher.beatFace then
				face(root, teacher.beatFace)
			end
			return true
		end
		teacher.beatUntil = nil
		if st == "Calling" or st == "Slash" then
			afterBeat(a, root)
			return true
		end
	end
	-- His while is up, or it's six: he goes back into the trees once nobody can see him.
	local minutes = nightMinutes()
	if (t >= teacher.outUntil or minutes == nil or minutes >= DAWN) and st ~= "Chase" and st ~= "Kill" then
		if not teacher.leaving then
			teacher.leaving = true
			teacher.leaveBy = t + LEAVE_FORCE
			local far = Creatures.wildSpot(root.Position, 90, 400, 60)
			if far and st == "Patrol" then
				a.setGoal(far, true)
			end
		end
		local seen = not Creatures.hidden(root.Position, 60)
		local close = nearestSurvivor(root.Position, 45) ~= nil
		if not seen or (t >= teacher.leaveBy and not close) then
			teacher.out = false
			park()
			return true
		end
	end
	-- (PASSIVE and after nobody, he calls nothing out. His timer isn't put off meanwhile: hurt, he
	-- calls as soon as he's looking for whoever did it.)
	if
		not teacher.leaving
		and t >= teacher.nextCall
		and (st == "Patrol" or st == "Search" or st == "Investigate")
		and not atPeace()
		and startCall(a, t, root)
	then
		return true
	end
	-- Never into a lit house: whoever he's after got in, so he goes to its door instead.
	if st == "Chase" then
		local target = a.target()
		local tr = target and rootOf(target)
		local house = tr and Creatures.houseAt(tr.Position)
		if house and typeof(house.front) == "CFrame" then
			-- (Creatures' Indoors: to a spot outside, short of the wall, not to the door itself.)
			local body = a.parts()
			local at = if body and tr then Creatures.lookFrom(body, tr.Position) else nil
			a.investigate(if typeof(at) == "Vector3" then at else house.front.Position)
			return true
		end
	end
	local mine = Creatures.houseAt(root.Position)
	if mine and typeof(mine.front) == "CFrame" then
		a.setGoal(mine.front.Position, true)
	end
	return false
end

local function onHear(pos: Vector3, radius: number, _kind: string): boolean
	if parked or not api then
		return true
	end
	local house = Creatures.houseAt(pos)
	if house then
		-- (A sound from inside: he comes to look from outside, no further. Creatures' Indoors: a
		-- quiet one he doesn't hear through the wall at all, and it's a spot short of the wall, not
		-- the door.)
		local st = api.state()
		local model = api.parts()
		local at = if model then Creatures.lookFrom(model, pos, radius) else nil
		if at == false then
			return true
		end
		if typeof(house.front) == "CFrame" and (st == "Patrol" or st == "Search" or st == "Investigate") then
			api.investigate(if typeof(at) == "Vector3" then at else house.front.Position)
		end
		return true
	end
	return false
end

-- Killed (Monster's killable): he lies where he fell the rest of the heist, out of the monsters'
-- list (his body goes in with the creatures', so nothing reads it as him any more).
local function onTeacherDeath(model: Model, _by: Player?)
	teacher.dead = true
	teacher.out = false
	teacher.leaving = false
	teacher.beatUntil = nil
	local root = model.PrimaryPart
	local pos = if root then root.Position else nil
	task.delay(1.2, function()
		if model.Parent == workspace then
			local folder = workspace:FindFirstChild("Minions")
			if not folder then
				folder = Instance.new("Folder")
				folder.Name = "Minions"
				folder.Parent = workspace
			end
			model.Parent = folder
		end
	end)
	if pos then
		task.delay(4, function()
			thinkNear(pos, 90, THOUGHT_DOWN)
		end)
	end
end

-- Driven into (FreeCar.onBigHit, the car already thrown): the big one rears up roaring, he swings.
local function onBigHit(model: Model, car: Model)
	if Creatures.carHit(model, car) then
		return
	end
	if not api or teacher.dead then
		return
	end
	local m = api.parts()
	local st = api.state()
	if model ~= m or st == "Dead" or st == "Stunned" or st == "Kill" or st == "Inactive" or st == "Away" then
		return
	end
	api.setState("Slash")
	teacher.beatUntil = os.clock() + SHOVE_TIME
	teacher.beatFace = if car and car.Parent then car:GetPivot().Position else nil
	growl(model:FindFirstChild("Head") :: BasePart?, 0.55, 1.5, 200)
end

local function hookCar()
	if hooked.car or not Game then
		return
	end
	local fc = Game.FreeCar
	if type(fc) == "table" and type(fc.onBigHit) == "function" then
		hooked.car = true
		fc.onBigHit(function(model: Model, car: Model)
			local ok, err = pcall(onBigHit, model, car)
			if not ok then
				warn("[Career/Monsters] car hit:", err)
			end
		end)
	end
end

-- Public -------------------------------------------------------------------------------------------------

function Monsters.profile(): { [string]: any }
	if not Config.Teacher then
		-- (He's out of the game: server/Monster builds nothing for a profile with `none`.)
		parked = true
		teacher.dead = false
		teacher.out = false
		teacher.leaving = false
		teacher.beatUntil = nil
		return { id = "Career", none = true }
	end
	fillPatrol()
	parkAt = pickPark()
	parked = true
	nextWakeTry = 0
	-- (A new body: whatever happened to the last one, he's back.)
	teacher.dead = false
	teacher.out = false
	teacher.leaving = false
	teacher.beatUntil = nil
	return {
		id = "Career",
		build = TeacherRig.build,
		onSpawn = function(model: Model)
			-- (Away until he's out: anchored where nobody goes.)
			local root = model.PrimaryPart
			if root then
				root.Anchored = true
			end
			TeacherRig.animate(model)
		end,
		spawn = parkAt + V3(0, 4, 0),
		patrol = patrol,
		chaseByEar = true,
		grabEscape = true,
		pacing = true,
		lines = TeacherRig.lines({
			Patrol = { "Everyone's asleep.", "Lights on. Nobody home.", "Out past your bedtime." },
			Investigate = { "Was that you, by the fence?" },
			Lost = { "I know which house you'll go to." },
		}),
		attributes = TeacherRig.attributes(),
		sightRange = function(player: Player, r: number): number
			local pr = rootOf(player)
			if pr and Creatures.houseAt(pr.Position) then
				return 0 -- (he doesn't look in)
			end
			return r
		end,
		tick = tick,
		onHear = onHear,
		passive = if PASSIVE then { forget = FORGET } else nil,
		killable = KILLABLE,
		onDeath = onTeacherDeath,
		stunStates = { Calling = true, Slash = true },
	}
end

local function stockHouse()
	for _, house in (map and map.Houses) or {} do
		if type(house) == "table" and house.kind == "Abandoned" then
			local ok, n = pcall(Creatures.stockHouse, house)
			if not ok then
				warn("[Career/Monsters] abandoned house:", n)
			end
			return
		end
	end
end

function Monsters.start(out: any?)
	if out then
		map = out
	end
	Creatures.setup(Game, map)
	Creatures.newNight()
	hookCar()
	active = true
	local t = os.clock()
	kills = 0
	table.clear(counted)
	lastAt = 0
	jitter = 1
	firstAt = t + rand(FIRST)
	nextTry = 0
	bigfoot.done, bigfoot.pending, bigfoot.who = false, false, nil
	teacher.shown = false
	teacher.out = false
	teacher.leaving = false
	teacher.calledOnce = false
	teacher.beatUntil = nil
	teacher.near = nil
	teacher.nextRoll = t + ROLL_EVERY
	table.clear(lastLight)
	shadesTonight = rng:NextInteger(FIXED.shades[1], FIXED.shades[2])
	shadeRefillAt = t + FIXED.shadeRefill
	task.delay(1.5, function() -- (after every part's start: the house's boards are up)
		if not active then
			return
		end
		stockHouse()
		local n = if participants() >= 3 then CULT_GROUPS[2] else rng:NextInteger(CULT_GROUPS[1], CULT_GROUPS[2])
		local ok, err = pcall(Creatures.cultists, n)
		if not ok then
			warn("[Career/Monsters] cultists:", err)
		end
		fixtures()
	end)
end

function Monsters.stop()
	active = false
	if Game and Game.Minions then
		Game.Minions.clear() -- (bodies too: nothing from tonight is left for the next heist)
	end
	Creatures.newNight()
	bigfoot.pending = false
	teacher.out = false
	teacher.beatUntil = nil
	if api then
		pcall(park)
	end
end

-- A new town in the same `out` (after every part's clear; the heist's over or not begun). Nothing
-- of the old one stays: Creatures drops its house, the cell, the boards and the road's links (the
-- next start reads the new ones), and the teacher's walk and parking spot come from the new
-- woods and roads, him moved there if he's away (on the 7 AM path Session's respawn follows,
-- through profile, and does the same; one still Inactive goes there when he's activated: tick).
function Monsters.rebuild(out: any?)
	if out then
		map = out
	end
	if not Game then
		return
	end
	if active then
		Monsters.stop() -- (Monsters has no clear: in case a town's rebuilt under a live one)
	end
	Creatures.setup(Game, map)
	Creatures.newNight()
	table.clear(counted)
	table.clear(lastLight)
	fillPatrol()
	parkAt = pickPark()
	if api and parked and api.state() == "Away" then
		pcall(park)
	end
end

function Monsters.describe(): string
	local up: { [string]: number } = {}
	local dead, house = 0, 0
	for m, info in Creatures.tracked() do
		if m.Parent then
			if m:GetAttribute("MinionState") == "Dead" then
				dead += 1
			elseif info.house then
				house += 1
			else
				up[info.key] = (up[info.key] or 0) + 1
			end
		end
	end
	local parts = {}
	-- (Brute: the king. Summoned: its pack. ShadeKin: the four a shade brings.)
	for _, key in
		{
			"Creep",
			"Grinner",
			"Hall",
			"Gnome",
			"Dog",
			"Called",
			"Bigfoot",
			"BigGrinner", -- (what the big one calls: grinners...
			"BigShade", -- ...and shades)
			"Bigger", -- (the bigger one, and its shades)
			"BiggerShade",
			"Cultist",
			"Brute",
			"Summoned",
			"Shade",
			"ShadeKin",
			"Skinwalker",
		}
	do
		if up[key] then
			table.insert(parts, string.format("%s %d", key, up[key]))
		end
	end
	local minutes = nightMinutes()
	local t = os.clock()
	local st = if not Config.Teacher then "not in the game" elseif api then api.state() else "?"
	local hp = Game and Game.Monster and Game.Monster.health and Game.Monster.health()
	return string.format(
		"%s · %s · outdoors %d/%d (%s), %d bodies · %d killed → every %ds, next in %ds%s · big one %s · teacher %s%s%s%s · %s · %s · %s",
		if active then "on" else "off",
		if minutes then string.format("%02d:%02d", (23 + math.floor(minutes / 60)) % 24, minutes % 60) else "--:--",
		outdoorAlive(),
		cap(),
		if #parts > 0 then table.concat(parts, ", ") else "none",
		dead,
		kills,
		math.floor(interval(kills)),
		math.max(0, math.floor(nextEncounter() - t)),
		if dawn() then " (6 AM: none new)" else "",
		if bigfoot.done then "out" elseif bigfoot.pending then "coming" else "not yet",
		st,
		if hp then string.format(" %.1f/%d", hp, KILLABLE.health) else "",
		if teacher.dead then " (dead)" elseif teacher.out then " (out)" elseif teacher.shown then " (been)" else "",
		if teacher.out then string.format(", %s, %d of his up", mood(), calledUp()) else "",
		Creatures.cultReport(),
		Creatures.houseReport(),
		Creatures.fixedReport()
	)
end

local KEYS = {
	creep = "Creep",
	creeps = "Creep",
	cavecreep = "Creep",
	pale = "Creep",
	grinner = "Grinner",
	forestcreep = "Grinner",
	called = "Called",
	hall = "Hall",
	hallcreep = "Hall",
	cultist = "Cultist",
	cultists = "Cultist",
	gnome = "Gnome",
	gnomes = "Gnome",
	bigfoot = "Bigfoot",
	bigger = "Bigger",
	biggerbigfoot = "Bigger",
	shade = "Shade",
	mask = "Shade",
	skinwalker = "Skinwalker",
	walker = "Skinwalker",
	brute = "Brute",
	fleshking = "Brute",
	faces = "Brute",
	king = "Brute",
	monsterking = "Brute",
	summoned = "Summoned",
	kinggrinner = "Summoned",
	pack = "Summoned",
	shadekin = "ShadeKin",
	kin = "ShadeKin",
}

function Monsters.debug(dbg: { [string]: any })
	dbg.monsters = function(): string
		return Monsters.describe()
	end
	dbg.creatures = dbg.monsters
	-- career spawn <Kind>: one (or its usual group) about 30 studs in front of you; the cap and the
	-- hour don't matter, and nor does the base camp: these are debug spawns (Creatures' opts.debug),
	-- the one thing that may stand there, and one put out this way is as it would be anywhere.
	-- "encounter": a roll on the table, placed as the night would (so never in the base).
	dbg.spawn = function(player: Player, arg: any): string
		local raw = string.lower(tostring(arg or ""))
		if raw == "encounter" or raw == "" then
			local n = encounter(os.clock(), nil, true)
			return string.format("encounter: %d out", n)
		end
		if raw == "teacher" then
			return dbg.teacher(player, "call")
		end
		local key = KEYS[raw]
		local r = Game.Survivors.root(player)
		if not key or not r then
			return "career spawn creep|grinner|called|hall|gnome|cultist|bigfoot|bigger|king|pack|shade|shadekin|walker|encounter"
		end
		local look = r.CFrame.LookVector
		local ahead = Creatures.spotNear(r.Position, look, 30, 14, nil, true) or (r.Position + look * 30)
		if key == "Cultist" then
			local n = Creatures.cultists(1, ahead, true)
			return string.format("%d cultists out (passive: hit one to set them off)", n)
		end
		if key == "Bigfoot" then
			local m = Creatures.bigfoot(player, 45, true)
			bigfoot.done = bigfoot.done or m ~= nil
			return if m then "the big one's in the trees" else "nowhere to put it"
		end
		-- (The bigger one, straight out, as `night bigfoot bigger`: Creatures' BIGGER_ONE.)
		if key == "Bigger" then
			local m = Creatures.bigger(player, 60, true)
			return if m then "the bigger one's out of the trees" else "nowhere to put it"
		end
		-- (The fixtures: as `king here`, `shade here`, `walker here`.)
		if key == "Brute" then
			return dbg.king(player, "here")
		elseif key == "Shade" then
			return dbg.shade(player, "here")
		elseif key == "Skinwalker" then
			return dbg.walker(player, "here")
		end
		local size = SIZES[key] or { 1, 2 }
		local group = if key == "Called"
			then Creatures.called(ahead, 2, r.Position, true)
			else Creatures.group(
				key,
				ahead,
				rng:NextInteger(size[1], size[2]),
				SPREAD[key],
				r.Position,
				{ debug = true }
			)
		return string.format("%d %s out", #group, key)
	end
	-- A spot `dist` studs in front of `r` (debug spawns: in the base camp too), and you put down
	-- somewhere (on your feet, looking at `look`).
	local function inFront(r: BasePart, dist: number, clear: number, box: Vector3?): Vector3
		local look = r.CFrame.LookVector
		local at = Creatures.spotNear(r.Position, look, dist, clear, box, true)
		if not at then
			local straight = r.Position + flat(look).Unit * dist
			at = Creatures.ground(straight) or straight
		end
		return at
	end
	local function putPlayer(player: Player, at: Vector3, look: Vector3?)
		local c = player.Character
		if c then
			local feet = Creatures.ground(at) or at
			local pos = feet + V3(0, 3.5, 0)
			c:PivotTo(if look then CFrame.lookAt(pos, V3(look.X, pos.Y, look.Z)) else CFrame.new(pos))
		end
	end
	-- career king [here | go | call | kill]: tonight's king and its pack. here: it's 40 studs in
	-- front of you (tonight's moved, else a new one: a debug spawn, so the base camp, the hour and
	-- the ceiling don't hold it or its packs). go: you're put 60 studs from where the night put it,
	-- in its view. call: it calls a pack onto you now. kill: it's dead (its pack runs).
	dbg.king = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		local r = Game.Survivors.root(player)
		if not r then
			return "no body"
		end
		local m = Creatures.nearestOf("Brute", r.Position)
		local mr = m and m.PrimaryPart
		if what == "here" then
			local put = Creatures.king(inFront(r, 40, 20, V3(4, 10, 4)), r.Position)
			return (if put then "the king's 40 studs in front of you" else "nowhere to put it")
				.. " · "
				.. Creatures.kingReport(r.Position)
		elseif what == "go" then
			if not mr then
				return "no king up · " .. Creatures.kingReport(r.Position)
			end
			local at = Creatures.spotNear(mr.Position, mr.CFrame.LookVector, 60, 0, nil, true)
				or (mr.Position + mr.CFrame.LookVector * 60)
			putPlayer(player, at, mr.Position)
			return "you're 60 studs from it · " .. Creatures.kingReport(at)
		elseif what == "call" then
			return Creatures.kingCall(player)
		elseif what == "kill" then
			if not m then
				return "no king up"
			end
			Game.Minions.damage(m, r.Position, 999, player)
			return Creatures.kingReport(r.Position)
		end
		return Creatures.kingReport(r.Position)
	end
	-- career shade [here | go | hit]: the originals and what they've called. here: an original 25
	-- studs in front of you (a debug spawn). go: you're put 45 studs from the nearest of the night's
	-- own. hit: the nearest original takes 1 from you, as from a bat: the first time its four come
	-- out round it (over a second), after that nothing does.
	dbg.shade = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		local r = Game.Survivors.root(player)
		if not r then
			return "no body"
		end
		local m = Creatures.nearestOf("Shade", r.Position)
		local mr = m and m.PrimaryPart
		if what == "here" then
			local put = Creatures.shade(inFront(r, 25, 10))
			return (if put then "an original, 25 studs in front of you" else "nowhere to put it")
				.. " · "
				.. Creatures.shadeReport(r.Position)
		elseif what == "go" then
			if not mr then
				return "no original up · " .. Creatures.shadeReport(r.Position)
			end
			local at = Creatures.spotNear(mr.Position, mr.CFrame.LookVector, 45, 0, nil, true)
				or (mr.Position + mr.CFrame.LookVector * 45)
			putPlayer(player, at, mr.Position)
			return "you're 45 studs from one · " .. Creatures.shadeReport(at)
		elseif what == "hit" then
			if not m then
				return "no original up (career shade here)"
			end
			local had = Creatures.shadeCalled(m) == true
			local died = Game.Minions.damage(m, r.Position, 1, player)
			return string.format(
				"hit the nearest original (%s): %s · %s",
				if died then "dead" else "still up",
				if had then "it had called already, nothing more comes" else "its four are coming out",
				Creatures.shadeReport(r.Position)
			)
		end
		return Creatures.shadeReport(r.Position)
	end
	-- career walker [here | park | go]: the walkers and what each is doing (Walk | Stare | Charge |
	-- Search). here: one 45 studs in front of you (a debug spawn: by the park it takes the ring, away
	-- from it, at the base say, it walks a small round where it's put). park: one more on the park's
	-- ring, put as the night puts them. go: you're put on the plaza in the middle of the park.
	dbg.walker = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		local r = Game.Survivors.root(player)
		if not r then
			return "no body"
		end
		if what == "here" then
			local put = Creatures.walker(inFront(r, 45, 20))
			return (if put then "a walker, 45 studs in front of you" else "nowhere to put it")
				.. " · "
				.. Creatures.walkerReport(r.Position)
		elseif what == "park" then
			local put = Creatures.walker()
			return (if put then "one more on its walk" else "nowhere to put it")
				.. " · "
				.. Creatures.walkerReport(r.Position)
		elseif what == "go" then
			local at = Creatures.parkSpot()
			if not at then
				return "no park in this town · " .. Creatures.walkerReport(r.Position)
			end
			putPlayer(player, at, nil)
			return "you're on the park's plaza · " .. Creatures.walkerReport(at)
		end
		return Creatures.walkerReport(r.Position)
	end
	-- career pace [radius]: how fast everything within `radius` studs of you (default 120) is going,
	-- nearest first: what it's doing, the speed it's set to and the speed it's making, against yours
	-- (and the grinners' table, Creatures.QUICK).
	dbg.pace = function(player: Player, arg: any): string
		local r = Game.Survivors.root(player)
		if not r then
			return "no body"
		end
		local radius = tonumber(arg) or 120
		local near: { { d: number, line: string } } = {}
		for model, info in Creatures.tracked() do
			local root = model.PrimaryPart
			local h = model:FindFirstChildOfClass("Humanoid")
			local dist = if root and model.Parent then (root.Position - r.Position).Magnitude else math.huge
			if root and h and h.Health > 0 and dist <= radius then
				table.insert(near, {
					d = dist,
					line = string.format(
						"%s %s %.0fst: set %.1f, going %.1f",
						info.key,
						tostring(model:GetAttribute("MinionState")),
						dist,
						h.WalkSpeed,
						flat(root.AssemblyLinearVelocity).Magnitude
					),
				})
			end
		end
		table.sort(near, function(a, b)
			return a.d < b.d
		end)
		local lines = {}
		for i = 1, math.min(#near, 12) do
			table.insert(lines, near[i].line)
		end
		local q = Creatures.QUICK
		return string.format(
			"you: walk %d, run %d, going %.1f · a grinner: about %d, trailing %d, coming %d (the teacher's %d, the king's %d) · %s",
			Config.WalkSpeed,
			Config.RunSpeed,
			flat(r.AssemblyLinearVelocity).Magnitude,
			q.wander,
			q.stalk,
			q.speed,
			q.called,
			q.summoned,
			if #lines > 0 then table.concat(lines, " · ") else string.format("nothing within %d", radius)
		)
	end
	-- career basecamp [n]: the rule that nothing's put out in the base camp, tried. Every way there
	-- is of picking a spot, `n` times each (default 300; a fifth as many for the ones that try many
	-- spots a time themselves) with nothing put out: the director's encounters and the teacher's
	-- own, as if one of the crew stood in the base and at its edges, and Creatures' (its pickers, the
	-- fixtures, what they bring out, the cult, the big one). Then what spawnOne has turned down
	-- tonight, and whatever's standing in the base right now and how it comes to be there (a debug
	-- spawn, walked in after someone, or put there: the rule broken). Takes a second or two.
	dbg.basecamp = function(player: Player, arg: any): string
		local box = Creatures.baseBox()
		if not box then
			return "no base camp to keep them out of (Career/Base.corner)"
		end
		local n = math.clamp(math.floor(tonumber(arg) or 300), 1, 2000)
		-- Where one of the crew might stand: the base's middle, each side half way out, at its edge
		-- and just past it, and where you are.
		local cx, cz = (box.x0 + box.x1) / 2, (box.z0 + box.z1) / 2
		local hw, hd = (box.x1 - box.x0) / 2, (box.z1 - box.z0) / 2
		local anchors = { V3(cx, 4, cz) }
		for _, k in { 0.5, 1, 1.15 } do
			for _, side in { V3(1, 0, 0), V3(-1, 0, 0), V3(0, 0, 1), V3(0, 0, -1) } do
				table.insert(anchors, V3(cx + side.X * hw * k, 4, cz + side.Z * hd * k))
			end
		end
		local r = Game.Survivors.root(player)
		if r then
			table.insert(anchors, r.Position)
		end
		local function anchor(i: number): Vector3
			return anchors[(i - 1) % #anchors + 1]
		end
		local rows: { { name: string, got: number, bad: number } } = {}
		local function try(name: string, times: number, pick: (number) -> Vector3?)
			local row = { name = name, got = 0, bad = 0 }
			for i = 1, times do
				local ok, g = pcall(pick, i)
				if ok and typeof(g) == "Vector3" then
					row.got += 1
					if Creatures.inBase(g) then
						row.bad += 1
					end
				end
			end
			table.insert(rows, row)
			task.wait() -- (a row a frame: it's thousands of rays)
		end
		local BODIES = { 0, 5, 15 } -- (the body count: with more dead they come closer in, the streets too)
		try("an encounter (the director)", n, function(i)
			return placeFor(pickKind(), anchor(i), BODIES[i % #BODIES + 1])
		end)
		try("the teacher's way out", n, function(i)
			return wakeSpot(anchor(i))
		end)
		try("the teacher's walk", #patrol, function(i)
			return patrol[i]
		end)
		try("the teacher's call", n, function(i)
			local a = rng:NextNumber(0, math.pi * 2)
			return Creatures.spotNear(anchor(i), V3(math.cos(a), 0, math.sin(a)), 30, 24)
		end)
		for _, row in Creatures.baseTrial(n, anchors) do
			table.insert(rows, row)
		end
		local lines, bad, got = {}, 0, 0
		for _, row in rows do
			bad += row.bad
			got += row.got
			table.insert(lines, string.format("  %-28s %d in the base of %d spots", row.name, row.bad, row.got))
		end
		local here = Creatures.baseNow()
		local troot: BasePart? = nil
		if api then
			local _, _, root = api.parts()
			troot = root
		end
		if troot and not parked and Creatures.inBase(troot.Position) then
			table.insert(here, "the teacher: walked in (he's put out in the trees: his way out, above)")
		end
		return string.format(
			"base camp: x %d..%d, z %d..%d (its corner and the margin round it); you're %s it\n"
				.. "%s: %d of %d spots picked were in the base (up to %d tries each)\n%s\n"
				.. "turned down at spawnOne tonight: %d\nstanding in the base now: %s",
			box.x0,
			box.x1,
			box.z0,
			box.z1,
			if r and Creatures.inBase(r.Position) then "in" else "out of",
			if bad == 0 then "RULE HOLDS" else "RULE BROKEN",
			bad,
			got,
			n,
			table.concat(lines, "\n"),
			Creatures.baseRefused(),
			if #here > 0 then "\n  " .. table.concat(here, "\n  ") else "nothing"
		)
	end
	dbg.kills = function(_player: Player, arg: any): string
		local n = tonumber(arg)
		if n then
			kills = math.max(0, math.floor(n))
		end
		return string.format("%d killed: an encounter every ~%ds", kills, math.floor(interval(kills)))
	end
	-- career teacher hp | hit | kill | call | provoke | calm | go. No argument (hp): his state, his
	-- mood (PASSIVE, after nobody; or PROVOKED and by whom, each with the seconds he'd take to let
	-- them be), how far off he is, his health, how long he's out. hit: 10 off him, from you: a real
	-- blow, so PASSIVE it sets him on you (watch him heal it back with hp). call: out he comes, near
	-- you (else, already out, he calls now: not while he's after nobody). provoke: he's after you
	-- with no blow landed. calm: he lets everyone be, now. go: you're put 25 studs in front of him,
	-- where he's looking.
	dbg.teacher = function(player: Player, arg: any): string
		if not Config.Teacher then
			return "the teacher is not in the game (Config.Teacher is off)"
		end
		local what = string.lower(tostring(arg or "hp"))
		local model = api and (api.parts())
		local troot = model and model.PrimaryPart
		if what == "kill" or what == "hit" then
			if not model or parked or teacher.dead then
				return "he isn't out (career teacher call)"
			end
			local took, died = Game.Monster.damage(model, if what == "hit" then 10 else 999, player, "Debug")
			if died then
				return "dead"
			end
			return if took
				then string.format("hp %.1f/%d · %s", Game.Monster.health(model) or 0, KILLABLE.health, mood())
				else "didn't take it (stunned? paused?)"
		elseif what == "call" then
			if teacher.dead then
				return "he's dead tonight"
			end
			local t = os.clock()
			if teacher.out and not parked then
				if atPeace() then
					return "he's passive: he calls nothing out till someone hurts him (career teacher provoke)"
				end
				teacher.nextCall = 0
				return "he calls them"
			end
			summon(t, 240, player)
			return "he's coming out, near you"
		elseif what == "provoke" or what == "calm" or what == "go" then
			if not api or not troot or parked or teacher.dead then
				return "he isn't out (career teacher call)"
			end
			if what == "go" then
				local ahead = troot.CFrame.LookVector
				local at = Creatures.spotNear(troot.Position, ahead, 25, 0, nil, true) or (troot.Position + ahead * 25)
				putPlayer(player, at, troot.Position)
				return string.format("you're 25 studs in front of him · teacher %s · %s", api.state(), mood())
			elseif not PASSIVE then
				return "PASSIVE is off: he hunts whoever he finds"
			elseif what == "provoke" then
				local did = api.provoke(player)
				return string.format(
					"%s · teacher %s · %s",
					if did then "he's after you" else "he won't: you're not alive out here",
					api.state(),
					mood()
				)
			end
			api.calm()
			return string.format("he lets everyone be · teacher %s · %s", api.state(), mood())
		end
		local hp = Game.Monster.health and Game.Monster.health(model)
		local pr = Game.Survivors.root(player)
		local off = if pr and troot and not parked then (troot.Position - pr.Position).Magnitude else nil
		return string.format(
			"teacher %s · %s · %s · hp %s/%d · %s",
			if api then api.state() else "?",
			mood(),
			if off then string.format("%.0f studs off", off) else "away",
			if hp then string.format("%.1f", hp) else "-",
			KILLABLE.health,
			if teacher.dead
				then "dead"
				elseif teacher.out then string.format(
					"out %ds more",
					math.max(0, math.floor(teacher.outUntil - os.clock()))
				)
				elseif teacher.shown then "been out tonight"
				else "not out yet"
		)
	end
	-- career hp [radius]: every creature within `radius` studs of you (default 80), nearest first,
	-- with its health left of its full (bat hits): hurt some (GigglesDebug hitminions), then watch
	-- them heal it back 8 s on.
	dbg.hp = function(player: Player, arg: any): string
		local r = Game.Survivors.root(player)
		if not r then
			return "no body"
		end
		local radius = tonumber(arg) or 80
		local near: { { d: number, line: string } } = {}
		for model, info in Creatures.tracked() do
			local root = model.PrimaryPart
			local dist = if root and model.Parent then (root.Position - r.Position).Magnitude else math.huge
			if dist <= radius then
				local hp, full = Game.Minions.healthOf(model)
				table.insert(near, {
					d = dist,
					line = string.format(
						"%s %.0fst %s",
						info.key,
						dist,
						if hp and full then string.format("%.1f/%d", hp, full) else "dead"
					),
				})
			end
		end
		table.sort(near, function(a, b)
			return a.d < b.d
		end)
		local lines = {}
		for i = 1, math.min(#near, 12) do
			table.insert(lines, near[i].line)
		end
		return if #lines > 0 then table.concat(lines, " · ") else string.format("nothing within %d", radius)
	end
	-- career cultists [provoke]: where the groups are and what they're doing; provoke: the nearest
	-- group comes for you.
	dbg.cultists = function(player: Player, arg: any): string
		if string.lower(tostring(arg or "")) == "provoke" then
			return if Creatures.provokeNearest(player) then "they're coming" else "no cultists out"
		end
		return Creatures.cultReport()
	end
	-- career cell open | take | wake: open its door (as the key would), be taken (the fade, the
	-- cell), or wake the whole house.
	dbg.cell = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		if what == "open" then
			return if Creatures.openCell() then "open" else "no cell tonight"
		elseif what == "take" then
			Creatures.take(player)
			return "taken"
		elseif what == "wake" then
			return string.format("%d woke", Creatures.wakeHouse(nil))
		end
		return Creatures.houseReport()
	end
	local sub = dbg._career
	if type(sub) == "table" then
		sub.monsters = dbg.monsters
	end
end

function Monsters.init(a: any, b: any?, _ctx: any?)
	-- (Monsters.init(Game, out[, ctx]) or Monsters.init(out).)
	if b ~= nil then
		Game, map = a, b
	elseif type(a) == "table" and a.Houses ~= nil then
		map = a
	else
		Game = a
	end
	if not Game then
		Game = {
			Survivors = require(Server.Survivors),
			Noise = require(Server.Noise),
			Minions = require(Server.Minions),
			Monster = require(Server.Monster),
		}
	end
	Creatures.setup(Game, map, {
		onGrinnerDeath = onGrinnerDeath,
		mayCall = function(): boolean
			return active and not dawn() and outdoorAlive() < cap()
		end,
		-- (How many more the king or a shade may bring out now: none out of the heist or from 06:00.)
		room = function(): number
			if not active or dawn() then
				return 0
			end
			return math.max(0, HARD_CAP - outdoorAlive())
		end,
		inTruck = inTruck,
	})
	hookCar()
	if started then
		return
	end
	started = true
	local B = Game.Bystanders
	local polled = not (type(B) == "table" and type(B.onKilled) == "function")
	if not polled then
		B.onKilled(function(model: Model, _by: Player?)
			counts(model)
		end)
	end
	if Game.Noise and Game.Noise.listen then
		-- (Something loud in the abandoned house wakes what's near it.)
		Game.Noise.listen(function(pos: Vector3, radius: number, kind: string)
			if active and radius >= 50 and kind ~= "CareerLight" then
				Creatures.houseNoise(pos, radius)
			end
		end)
	end
	local acc, lightAcc, houseAcc, pollAcc = 0, 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		if not active then
			return
		end
		acc += dt
		lightAcc += dt
		houseAcc += dt
		pollAcc += dt
		local t = os.clock()
		if houseAcc >= 0.5 then
			houseAcc = 0
			local ok, err = pcall(Creatures.houseTick)
			if not ok then
				warn("[Career/Monsters] house:", err)
			end
		end
		if acc >= 2 then
			acc = 0
			local ok, err = pcall(function()
				direct(t)
				teacherRoll(t)
				cull(t)
			end)
			if not ok then
				warn("[Career/Monsters]", err)
			end
		end
		if lightAcc >= 1 then
			lightAcc = 0
			pcall(lights, t)
		end
		if polled and pollAcc >= 2 then
			pollAcc = 0
			pcall(pollBodies)
		end
	end)
end

return Monsters
