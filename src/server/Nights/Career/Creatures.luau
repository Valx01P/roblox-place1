-- ModuleScript → Server.Nights.Career.Creatures
-- The things out in the dark round the neighborhood (docs/CAREER.md, phase 2, part M): the
-- Minions kinds Career fields, where they can stand, and the big one's brain. Career/Monsters (the
-- director) decides when, where and how many; this says what each one is and does. A library: of
-- the part hooks Career/init calls it has only onPlayerDied, onPlayerRespawned and debug (the big
-- one's `night bigfoot`), none of init, start, stop or reset.
--
-- The kinds, most common first (Monsters' table):
--   Creep    cave creeps in groups, plain and pale bodies mixed (the horror game's def, kept: Career/Creeps.def)
--   Grinner  the long-legged grinning thing (Career's own since phase 1): trails you tree to tree,
--            and out here it's quick: faster than you can run (QUICK, 2026-12-13)
--   Hall     the tall thin thing from the school's halls, out here in the dark: a beam pins it,
--            then it slinks off and comes round again (from Night1/Enemies' hallHold)
--   Cultist  robed, in groups of 3–5 on the sidewalks and the dark edges from the heist's start
--            (Creatures.cultists; not the encounters). Passive: they stop and stare. Hit one and
--            the group comes for you with daggers; they cut, then take you (the cell) instead of
--            killing you (phase 2c)
--   Gnome    lawn gnomes at the yards' dark edges that only move while nobody's looking at them
--            (the old Night 4 gnomes)
--   Dog      woods dogs, a pair now and then (a minor kind: Night 4's, copied in phase 1)
--   Bigger, BiggerShade   the bigger one (2026-12-14, BIGGER_ONE in the big one's block): what
--            comes when the first one's killed for good, once a heist, twice its size, health and
--            damage and not passive, and the quick shades it brings in waves of six.
--   Bigfoot  the big one, after the crew has killed a grinner tonight, once a night (a copy of
--            Night1/Bigfoot's brain: its charge, the rear-up in a torch beam, its calls, its
--            second wind and its kill, Career/Bigfoot.KILL). Career's own since 2026-12-13: twice
--            the health, it never backs off, and up from its second wind it's enraged for good
--            (faster than you can run, and it calls twice as many). Passive since then too (the
--            block's PASSIVE): it wanders and lets everyone be until one of the crew hurts it, and
--            all of that is for whoever did, till they're dead, gone or lost
--   BigGrinner, BigShade   what the big one calls out of the trees, about half and half: the
--            king's quick grinners, and shades as quick that never come straight at you (and
--            bring nobody, whoever hurts them)
--   Called   grinners the teacher calls out of the trees (Monsters): tougher and quicker
-- The night's three fixtures, out from the heist's start like the cultists (not the encounters, not
-- in the cap, never culled; 2026-12-13, see "The king, the shades, the walker" below):
--   Brute    the king: the huge thing covered in faces, one a night. Slow; the moment it has
--            someone it calls a pack of quick grinners (Summoned) onto them, up to 8 of its own up
--   Shade    black, a white mask: a few, each alone in a dark spot. The first time one of the crew
--            hurts one, 4 more (ShadeKin) come out of the shadows round it, once
--   Skinwalker  the pale grinning man: walks the park's ring path and the roadside beside it,
--            stops and stares at whoever it sees, and sprints at anyone who comes close
-- Every kind but the cultists heals when it's let be (Minions' regen: 8 s after its last hurt, a
-- tenth of its health a second back up to full; the big one not while it's playing dead).
-- No ghost kids, no rats, no bats. The abandoned house's own (Creatures.stockHouse) are the same
-- bodies in house variants (creatures only, no cultists): dormant at its spots until someone's
-- inside or its boards come off, and they never leave its grounds. With its cell (house.cell),
-- 2–3 on the cellar floor wait for the cell door instead, and the cell gets its key and lock.
-- Every outdoor kind keeps out of the lit houses and the truck's back: one that's in at a door
-- turns round and goes back out, whoever it was after in there it lets be, and nobody inside is
-- seen from out here. Each reads as its Night 1 / Night 4 namesake to the rest of the game
-- (Minions' alias: the car, first-sight thoughts). They all go round parked cars and keep out of
-- fire on the ground (server/Steer: Minions' walking, and this file's own `steer`; the cultists'
-- ring round a car stands beside it), charging through only for someone right there (Minions).
-- None of them comes into the world at the base camp by itself (2026-12-13, "The base camp" below:
-- Creatures.inBase, one check every way of putting one out goes through); only a debug spawn does.
--
--   Creatures.setup(Game, map, hooks)   once at build (defines the kinds). hooks (all optional):
--       onGrinnerDeath(model, killer?), mayCall(): boolean (false: no new ones, 6 AM on),
--       room(): number (how many more the king or a shade may bring out now), inTruck(pos): boolean
--   Creatures.K                     key → Minions kind
--   Creatures.spawnOne(key, feet, toward?, opts?) -> Model?   one, tracked (opts.debug: a debug
--                                                   spawn, the one thing that may stand in the base)
--   Creatures.group(key, at, n, spread?, toward?, opts?) -> { Model }
--   Creatures.bigfoot(who, dist?, debug?) -> Model?      the big one, in the trees near `who`
--   Creatures.called(at, n, lureTo?, debug?) -> { Model }   the teacher's grinners
--   Creatures.inBase(pos) -> boolean                     the base camp (and BASE_MARGIN round it)
--   Creatures.baseBox() · baseTrial(n, anchors) · baseNow() · baseRefused()   (debug: Monsters'
--                                                   basecamp) · Creatures.QUICK (its `pace`)
--   Creatures.king(at?, toward?) -> Model?               tonight's king (one a night; `at`: debug)
--   Creatures.shade(at?) -> Model? · Creatures.shades(n) -> number · Creatures.shadesUp()
--   Creatures.walker(at?) -> Model?                      a skinwalker on its route
--   Creatures.kingCall(who) · kingReport(from?) · shadeReport(from?) · walkerReport(from?) ·
--   fixedReport() · nearestOf(key, from) · parkSpot()    (debug: Monsters' king | shade | walker)
--   Creatures.stockHouse(house) -> number · Creatures.houseTick() · Creatures.wakeHouse(why?)
--   Creatures.houseNoise(pos, radius) · Creatures.openCell() · Creatures.houseReport()
--   Creatures.cultists(n, near?, debug?) -> number · Creatures.cultReport() · Creatures.take(player)
--   Creatures.provokeNearest(player) · Creatures.wounds() (Career/Wounds, if it's there)
--   Creatures.carHit(model, car)    the big one driven into: it rears up and roars
--   Creatures.debug(d)              (Career/init's hook) night bigfoot [down | call | shoot [n] |
--                                   provoke | calm | kill | bigger [dist]]
--                                   night career shun [on | off]   (Keeping clear of the police)
--   Creatures.shunned(player) -> boolean                  the police are after them: nothing out
--                                   here goes for them (MONSTERS_SHUN_POLICE, by `onFoot`)
--                                   night career aloft [on | off]  (Up in the air)
--   Creatures.aloft(player) -> boolean                    flying, high over the ground, a moment
--                                   now: out of reach of everything out here, and let be
--                                   (MONSTERS_IGNORE_FLYERS, FLY_HEIGHT, FLY_DELAY, by `onFoot`)
--   Creatures.bigger(who, dist?, debug?) -> Model?        the bigger one (BIGGER_ONE), out of the
--                                   trees for `who`: what the first one's death brings, once a heist
--   Creatures.letsBe(model, player) -> boolean            the monster mask: this one lets them be
--   Creatures.rouse(model, player) · rouseLike(model, from)   ...and doesn't any more (they hurt
--                                   it; `from`'s grudges are its own too: what a blow brings out)
--   Creatures.maskWhy(model, player) -> boolean, string   (debug: server Career/Mask's `career mask`)
--   Creatures.tracked()  { [Model]: Info } · Creatures.alive(filter?) · Creatures.newNight()
--   Creatures.wildSpot / streetSpot / yardSpot / spotNear, refuge, houseAt, hidden, ground

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Server = script.Parent.Parent.Parent
local Clearance = require(Server.Clearance)
local EnemyRig = require(Server.EnemyRig)
local Steer = require(Server.Steer)

local Creatures = {}

local K = {
	Creep = "CareerCaveCreep",
	Grinner = "CareerGrinner",
	Called = "CareerCalledGrinner",
	Hall = "CareerHallCreep",
	Cultist = "CareerCultist",
	Gnome = "CareerGnome",
	Dog = "CareerDog",
	Bigfoot = "CareerBigfoot",
	BigGrinner = "CareerBigGrinner", -- (what it calls: grinners...
	BigShade = "CareerBigShade", -- ...and shades)
	Bigger = "CareerBiggerBigfoot", -- (the one that comes when the first's killed: BIGGER_ONE)
	BiggerShade = "CareerBiggerShade", -- (its shades)
	Brute = "CareerBrute", -- (the king)
	Summoned = "CareerKingGrinner", -- (what it calls)
	Shade = "CareerShade", -- (an original)
	ShadeKin = "CareerShadeKin", -- (the four that come when one's hurt)
	Skinwalker = "CareerSkinwalker",
	-- The abandoned house's (Creatures.stockHouse).
	HouseCreep = "CareerHouseCreep",
	HouseGrinner = "CareerHouseGrinner",
	HouseHall = "CareerHouseHall",
}
Creatures.K = K

local V3 = Vector3.new
local RAD = math.rad

local GIVE_UP = 15 -- seconds one lets you be once you're in a lit house (or the truck)
local REGEN = true -- (Minions' def.regen: server/Regen's 8 s after the last hurt, then 10% a second)
local TRUCK_SAFE = 12
local CREEP_BOX = V3(2.6, 6.5, 2.6) -- (room to stand, for a spawn)
local BIG_BOX = V3(4, 10, 4)
-- ...and no building's wall this close to where one's put out (its arms' reach and a step: one put
-- out a stud off a wall stood with a hand through it; server/Clearance). A big body's, and the rest.
local CREEP_ROOM = 5.5
local BIG_ROOM = 8

-- State --------------------------------------------------------------------------------------------

local Game: any = nil
local map: any = nil
local hooks: { [string]: any } = {}
local defined = false
local rng = Random.new()

-- (fixed: one of the night's fixtures, the king, an original shade, a walker: not an encounter.
-- by: what brought it out, "King" | "Shade" | "Bigfoot" | "Bigger". debug: put out by a debug command, or
-- brought out by one that was: the base camp, the hour and the ceiling don't hold it. born: where
-- it was put.)
type Info = {
	key: string,
	at: number,
	group: number?,
	house: boolean?,
	called: boolean?,
	fixed: boolean?,
	by: string?,
	debug: boolean?,
	born: Vector3?,
}
local tracked: { [Model]: Info } = {}
local groupN = 0
local groups: { [number]: { Model } } = {}
local spared: { [Player]: number } = {} -- (back on their feet: the walker doesn't run at them till then)

-- Luau gives one function 200 locals, and this file's top level had run out of them (2026-12-13).
-- So each kind's own code sits in a `do` block below, its locals its own, and what the rest of the
-- file needs of a block it's handed through one of these, not through a local each:
--   defs.<Key>()   the kind's Minions def (define)
--   Big.*          the big one's block: forget() (newNight), trial(try, n, anchor, anyWay) (baseTrial),
--                  debug(player, arg, n?) (Creatures.debug), lifeLost(player) (onPlayerDied)
--   Fixed.*        the fixtures' block: forget(), gone(model) (spawnOne), lifeLost(model, t)
--                  (onPlayerDied), trial(try, n, anchor, anyWay)
-- A new kind goes the same way: its own `do` block, its def in `defs`. (tools/check/compile.luau
-- compiles the file as Studio does: selene can't see this limit.)
local defs: { [string]: () -> { [string]: any } } = {}
local Big: { [string]: any } = {}
local Fixed: { [string]: any } = {}

-- Helpers ------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end

local function flatDist(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

local function rand(a: number, b: number): number
	return a + rng:NextNumber() * (b - a)
end

local function sfx(name: string, where: Vector3 | BasePart, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, where, props)
end

-- Heard a long way off (the big one's call, its arrival): that's how you find it.
local FAR = { RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 30, RollOffMaxDistance = 320 }
local function farSfx(name: string, where: Vector3 | BasePart, volume: number, speed: number)
	local p = table.clone(FAR) :: { [string]: any }
	p.Volume = volume
	p.PlaybackSpeed = speed
	sfx(name, where, p)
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

-- Keeping clear of the police (2026-12-14, the owner: "also like i said before, if you're being
-- chases or engaged with cops, monsters shouldn't bother you or attack you, if anything they
-- should be running away or avoiding the commotion going on"). While the police are after someone
-- (the HUD's Wanted: Cops' CareerWantedUntil, its WANTED_TIME seconds on from an officer's last
-- sight of them), nothing out here goes for them, and what's near runs from them:
--   server/Minions' Keeping clear (Creatures.setup hands it `shunned`): every kind's sight, trail,
--   bite and call, and the run, out of 70 studs of them to 95;
--   `onFoot` below, for what this file's own brains pick by themselves: the big one's charge, who
--   it seeks and a torch in its eyes, the king's packs, the walkers' sprint;
--   the big one lets them be (no longer a foe: the chase over, it isn't after them) and ambles off
--   out of the middle of it; the cultists after them go back to their walk; they don't stare;
--   Monsters' `outside`: an encounter comes out near someone else or not at all, and the teacher
--   (server/Monster's `spared`) doesn't see, hear or take them.
-- The one switch for all of it. false: as it was.
local MONSTERS_SHUN_POLICE = true
local shunForced: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- (debug: career shun on)

local function shunned(p: Player): boolean
	if not MONSTERS_SHUN_POLICE then
		return false
	end
	if shunForced[p] then
		return true
	end
	local till = p:GetAttribute("CareerWantedUntil")
	return typeof(till) == "number" and till > workspace:GetServerTimeNow()
end
Creatures.shunned = shunned

-- Up in the air (2026-12-15, the owner: "also if im flying in the air, monsters should lose
-- interest, obviously cops wouldnt because they can shoot in the air though"). Everything out here
-- has to get to you to hurt you, and none of it jumps or climbs. So whoever a pack or the oxygen
-- has in the air (Shared.flying) with FLY_HEIGHT studs or more of nothing under their feet, for
-- FLY_DELAY seconds running, is to all of it what someone in a car is: out of reach, and let be.
--   server/Minions' Up in the air (Creatures.setup hands it `aloft`): no kind sees them, trails
--   them, is set on them or comes to look at their noise up there. What was after them has lost
--   them the way it loses anyone: a kind that goes by sight is after nobody and wanders about its
--   home; a kind that trails (the grinners, the shades) gives up as on someone who got into a car,
--   walks home and lets them be its giveUp seconds;
--   `onFoot` below, for what this file's own brains pick by themselves: the big one's charge, who
--   it seeks (it stops looking; they're its foe SEEK_TIME more, as anyone it loses) and a torch in
--   its eyes, the king's packs, the walkers' sprint;
--   the cultists after them go back to their walk;
--   Monsters' `outside`: an encounter comes out near someone on the ground while there is one, and
--   the teacher (server/Monster's `spared`) doesn't see or take them, and has lost them; and he
--   doesn't come to stand under their motor (server/Monster's `aloft`: their noise up there).
-- Under FLY_HEIGHT again, or the pack off, they're seen and heard as anyone is, from then: nothing
-- is owed them, and nothing knows where they came down. The bigger one, whose arms still get to
-- someone that high beside it, has them till they're over its reach (Minions asks that itself).
-- Lower than FLY_HEIGHT it's all as it was: Minions' Out of reach (three seconds stood under
-- them, then it paces about below and tries again half a minute on) is theirs still.
-- The police, the guards and everyone else with a gun ask none of this: they shoot as they did.
-- A helicopter's pilot and riders were already let be (in a seat). Nothing's said on the screen.
-- The one switch for all of it. false: as it was.
local MONSTERS_IGNORE_FLYERS = true
-- Studs of air under their feet, down to whatever's there (the ground, a roof, a car). Over what
-- gets to them standing right under: the longest bites out here but the bigger one's are the
-- king's, 6 studs from its middle, and the big one's, 5.2 from a middle 5.8 up: someone with
-- about 8 studs of air under them. The teacher's the longest: he takes whoever's middle is under
-- 8 studs over his own (server/Monster), and live he took someone with 10.5 studs of air under
-- them, and not, in 9 seconds stood under them, someone with 11.1 to 11.8. A pack climbs 45
-- studs a second: a quarter of a second up.
local FLY_HEIGHT = 12
-- Seconds up there, without a break, before they're let be: taking off, or a bounce off the
-- ground, shakes nothing off. (The best spring heels' jump, 19 studs, is over FLY_HEIGHT for half
-- a second; and a jump isn't flying.)
local FLY_DELAY = 1.5
-- When each was first seen up there, os.clock (Fly.look, below: every Fly.TICK), and whoever a
-- debug command says is (career aloft on).
local Fly: { [string]: any } = {
	since = setmetatable({}, { __mode = "k" }),
	forced = setmetatable({}, { __mode = "k" }),
}

local function aloft(p: Player): boolean
	if not MONSTERS_IGNORE_FLYERS then
		return false
	end
	local since = Fly.since[p]
	return Fly.forced[p] == true or (since ~= nil and os.clock() - since >= FLY_DELAY)
end
Creatures.aloft = aloft

local function onFoot(p: Player): boolean
	return Game.Survivors.isAlive(p)
		and not p:GetAttribute("Hidden")
		and not p:GetAttribute("CareerCuffing") -- (a cop's arresting them: nothing else goes for them)
		and not riding(p)
		and not shunned(p) -- (the police after them: Keeping clear of the police)
		and not aloft(p) -- (flying, out of reach: Up in the air)
end

-- Who it's after (or trailing), and where they are.
local function targetOf(model: Model): (Player?, BasePart?)
	local tid = model:GetAttribute("TargetId")
	if typeof(tid) ~= "number" or tid == 0 then
		return nil, nil
	end
	local p = Players:GetPlayerByUserId(tid)
	if not p or not Game.Survivors.isAlive(p) then
		return nil, nil
	end
	return p, rootOf(p)
end

-- The monster mask (2026-12-16, Shared's MONSTER_MASK; the owner: "also add another wearable item to
-- the game, a monster mask, when you were this, all monsters are passive to you and wont attack
-- unless you attack first"). With the mask on their face (Shared.maskOn: server Career/Mask's
-- word), everything out here lets someone be until they hurt it:
--   server/Minions' Let be (Creatures.setup hands it `letsBe` and `rouse`): no kind sees them,
--   trails them, bites them, is set on them or comes to look at their noise, and one that was
--   after them when the mask went on lets go of them at its next tick;
--   what this file's own brains pick by themselves asks `letsBe` too: the big one's charge, who
--   it seeks and a torch in its eyes (its `fair`), the king's packs, the walkers' sprint and
--   stare, who wakes the old house; and Monsters' encounters still come out near a wearer, but
--   none of them comes looking for one.
-- Hurt one (a blow of theirs that lands on it, or knocked flat by them: Minions.struck) and that
-- one doesn't let them be again for as long as it's out here, mask on or off at the time: taking
-- the mask off and putting it back on forgives nothing. What that blow brings out is theirs too:
-- a shade's kin, the king's pack, what the big one calls, the rest of a cult's group (`rouse`
-- and `rouseLike`, where each is set on them). Everything else still lets them be. The big one
-- and the bigger one keep their own rule besides (PASSIVE: a foe till it hasn't had them in
-- SEEK_TIME), which was this already.
-- Monsters, to this: every kind in K but the cultists (MASK_CULTISTS, below).
-- Nobody with a gun asks any of this (the police, guards, residents), nor do the spell book's
-- creeps (never after a player). The teacher (server/Monster) is out of the game and isn't asked.
-- Shared's MONSTER_MASK off: `letsBe` is false for everyone, and Minions isn't handed it.
do
	-- The cultists are people in robes, not monsters: they let everyone be already until one of
	-- them's hit, and all they do before that is stop and stare, at a mask as at a face. false:
	-- nothing changes for them. true: they're monsters to the mask (they don't stop to stare at a
	-- wearer, and only the group of one a wearer hits comes for them). The one line to flip.
	local MASK_CULTISTS = false
	local Shared = require(ReplicatedStorage.Shared.Nights.Career)
	-- Who each has been hurt by (weak: gone with the creature).
	local grudges: { [Model]: { [Player]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
	Creatures.masks = Shared.Mask ~= nil -- (Shared's MONSTER_MASK: Creatures.setup hands Minions the hooks)

	-- Does `model` let `p` be by the mask, and why (or why not). (The big ones' own rule, PASSIVE,
	-- is said beside it: Big.passiveTo.)
	function Creatures.maskWhy(model: Model, p: Player): (boolean, string)
		local info = tracked[model]
		local own = if Big.passiveTo then Big.passiveTo(model, p) else nil
		local big = if own == nil
			then ""
			elseif own then " (its own rule lets them be till they hurt it)"
			else " (and by its own rule they're its foe)"
		if not Shared.Mask then
			return false, "MONSTER_MASK is off" .. big
		elseif not info then
			return false, "not one of Creatures'"
		elseif info.key == "Cultist" and not MASK_CULTISTS then
			return false, "a cultist: people, not monsters (MASK_CULTISTS false)"
		elseif not Shared.maskOn(p) then
			return false, "no mask on" .. big
		end
		local hurt = grudges[model]
		if hurt and hurt[p] then
			return false, "they hurt it" .. big
		end
		return true, "the mask's on and they haven't hurt it"
	end

	function Creatures.letsBe(model: Model, p: Player): boolean
		return (Creatures.maskWhy(model, p))
	end

	-- `p` has hurt `model`: it doesn't let them be any more.
	function Creatures.rouse(model: Model, p: Player)
		local hurt = grudges[model]
		if not hurt then
			hurt = {}
			grudges[model] = hurt
		end
		hurt[p] = true
	end

	-- `model` came out for what was done to `from` (its kin, its pack, what it called): whoever
	-- `from` doesn't let be, it doesn't either.
	function Creatures.rouseLike(model: Model, from: Model?)
		for p in (from and grudges[from]) or {} do
			Creatures.rouse(model, p)
		end
	end
end

-- Rays that only stop at the world (not at anyone, any creature, a resident or a cop).
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function ignoreList(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, name in { "Minions", "CareerResidents", "CareerPolice" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	if Game and Game.Monster then
		for _, m in Game.Monster.models() do
			table.insert(list, m)
		end
	end
	return list
end

local function refreshRays()
	rayParams.FilterDescendantsInstances = ignoreList()
end

-- Up in the air (the switch and its numbers are above `onFoot`): who's up there. Every Fly.TICK,
-- whoever's flying is asked how much air is under their feet (one ray each, straight down, that
-- stops at whatever would hold them up: not at anyone, a creature, a resident or a cop), and when
-- they were first seen with FLY_HEIGHT of it is kept till they're seen with less, or not flying.
-- Looked at all the time, not as a creature asks: someone who's been up a minute is out of reach
-- of one that has only just come out. Nobody flying: no rays.
do
	local Shared = require(ReplicatedStorage.Shared.Nights.Career)
	Fly.TICK = 0.1
	local air = RaycastParams.new()
	air.FilterType = Enum.RaycastFilterType.Exclude
	air.RespectCanCollide = true
	air.IgnoreWater = true
	local watching = false
	local warned = 0

	-- The air under `p`'s feet, in studs (`far`: that much or more), or nil with no body to ask.
	-- (Root to the soles as Career/Body has it. `air`'s filter is the caller's to set.)
	local function airUnder(p: Player, far: number): number?
		local c = p.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if not h or h.Health <= 0 or not root or not root:IsA("BasePart") then
			return nil
		end
		local feet = if h.RigType == Enum.HumanoidRigType.R6 then root.Size.Y / 2 + 2 else h.HipHeight + root.Size.Y / 2
		local hit = workspace:Raycast(root.Position, V3(0, -(feet + far), 0), air)
		return if hit then math.max(0, root.Position.Y - hit.Position.Y - feet) else far
	end

	function Fly.look()
		local now = os.clock()
		local listed = false
		for _, p in Players:GetPlayers() do
			local up = false
			if Shared.flying(p) and p:GetAttribute("Status") == "Alive" then
				if not listed then
					listed = true
					air.FilterDescendantsInstances = ignoreList()
				end
				local under = airUnder(p, FLY_HEIGHT)
				up = under ~= nil and under >= FLY_HEIGHT
			end
			if not up then
				Fly.since[p] = nil
			elseif not Fly.since[p] then
				Fly.since[p] = now
			end
		end
	end

	-- (Creatures.setup, once: with the switch off it's never started.)
	function Fly.watch()
		if watching then
			return
		end
		watching = true
		task.spawn(function()
			while true do
				task.wait(Fly.TICK)
				local ok, err = pcall(Fly.look)
				if not ok and os.clock() - warned > 5 then
					warned = os.clock()
					warn("[Career/Creatures] up in the air:", err)
				end
			end
		end)
	end

	-- (debug: career aloft) Each of the crew: flying or not, the air under their feet, how long
	-- they've had FLY_HEIGHT of it, whether that's out of reach, and what's after them now.
	function Fly.report(): string
		air.FilterDescendantsInstances = ignoreList()
		local now = os.clock()
		local rows = {}
		for _, p in survivors() do
			local under = airUnder(p, 600)
			local since = Fly.since[p]
			local after = {}
			for m, info in tracked do
				local st = m:GetAttribute("MinionState")
				if m.Parent and m:GetAttribute("TargetId") == p.UserId and (st == "Chase" or st == "Stalk") then
					table.insert(after, info.key .. " " .. st)
				end
			end
			table.sort(after)
			table.insert(
				rows,
				string.format(
					"%s: %s, %s of air under their feet, %s · after them: %s",
					p.Name,
					if Shared.flying(p) then "flying" else "not flying",
					if under then string.format("%.1f", under) else "no body, none",
					if Fly.forced[p] and MONSTERS_IGNORE_FLYERS
						then "OUT OF REACH (debug)"
						elseif aloft(p) then string.format("OUT OF REACH (up %.1f s)", now - since)
						elseif since then string.format("up %.1f s of %.1f", now - since, FLY_DELAY)
						else "in reach",
					if #after > 0 then table.concat(after, ", ") else "nothing"
				)
			)
		end
		return string.format(
			"MONSTERS_IGNORE_FLYERS %s · FLY_HEIGHT %d · FLY_DELAY %.1f · %s",
			tostring(MONSTERS_IGNORE_FLYERS),
			FLY_HEIGHT,
			FLY_DELAY,
			if #rows > 0 then table.concat(rows, " | ") else "nobody out"
		)
	end
end

local function clearLine(a: Vector3, b: Vector3): boolean
	return workspace:Raycast(a, b - a, rayParams) == nil
end

-- The buildings' walls (server/Clearance; `walls`, at setup): each house's Shell, Windows and Doors
-- folders, and the flat box round them (a house record -> { x0, x1, z0, z1 }).
local WALL_FOLDERS = { "Shell", "Windows", "Doors" }
local wallRoots: { [Instance]: boolean } = {}
local rects: { [any]: { x0: number, x1: number, z0: number, z1: number } } = {}

-- Part of a building (a roof, a porch, a wall)?
local function onBuilding(inst: Instance): boolean
	local at: Instance? = inst
	for _ = 1, 5 do
		if not at then
			break
		end
		if wallRoots[at] then
			return true
		end
		at = at.Parent
	end
	return false
end

-- The ground under `p` (from 60 above), or nil: water, too steep, nothing, or a building (the ray
-- lands on its roof or its porch: one put out there stood on the roof, 2026-12-14).
function Creatures.ground(p: Vector3): Vector3?
	refreshRays()
	local hit = workspace:Raycast(p + V3(0, 60, 0), V3(0, -160, 0), rayParams)
	if not hit or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.7 or onBuilding(hit.Instance) then
		return nil
	end
	return hit.Position
end
local ground = Creatures.ground

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = true

-- Nothing solid where a body of `size` would stand on `feet`.
local function roomFor(feet: Vector3, size: Vector3): boolean
	local list = ignoreList()
	table.insert(list, workspace.Terrain)
	overlap.FilterDescendantsInstances = list
	local box = CFrame.new(feet + V3(0, size.Y / 2 + 0.4, 0))
	if #workspace:GetPartBoundsInBox(box, size, overlap) > 0 then
		return false
	end
	return Clearance.room(feet, if size.X > 3 then BIG_ROOM else CREEP_ROOM, size.Y)
end

-- Houses: inside one (its `inside` boxes), the abandoned one too with `any`.
local function inBox(box: BasePart, p: Vector3): boolean
	local l = box.CFrame:PointToObjectSpace(p)
	local h = box.Size / 2
	return math.abs(l.X) <= h.X and math.abs(l.Z) <= h.Z and l.Y >= -h.Y - 2 and l.Y <= h.Y + 1
end

function Creatures.houseAt(p: Vector3, any: boolean?): any?
	for _, house in (map and map.Houses) or {} do
		if any or house.kind ~= "Abandoned" then
			for _, box in house.inside or {} do
				if typeof(box) == "Instance" and box:IsA("BasePart") and box.Parent and inBox(box, p) then
					return house
				end
			end
		end
	end
	return nil
end
local houseAt = Creatures.houseAt

-- On the abandoned house's grounds: in it (any floor, the cellar too), or within `pad` of its
-- creatures' leash (they chase out to the leash and a little past it).
local function oldHouseGrounds(p: Vector3, pad: number): boolean
	for _, house in (map and map.Houses) or {} do
		if house.kind ~= "Abandoned" then
			continue
		end
		for _, box in house.inside or {} do
			if typeof(box) == "Instance" and box:IsA("BasePart") and box.Parent and inBox(box, p) then
				return true
			end
		end
		local leash = house.leash
		local c = if type(leash) == "table" and typeof(leash.center) == "Vector3" then leash.center else nil
		local r = if type(leash) == "table" then tonumber(leash.radius) else nil
		if c and r and Vector2.new(p.X - c.X, p.Z - c.Z).Magnitude < r + pad then
			return true
		end
	end
	return false
end

-- A life lost, back on their feet (by the truck, or where they fell): nothing out here goes for
-- them for RESPAWN_GRACE seconds, so they can move before anything's on them again. (The arrival
-- spots are past TRUCK_SAFE: a creep waiting there took a fresh life before it could step.)
local RESPAWN_GRACE = 8
function Creatures.onPlayerRespawned(player: Player)
	spared[player] = os.clock() + RESPAWN_GRACE
	for m in tracked do
		if m.Parent then
			pcall(Game.Minions.forget, m, player, RESPAWN_GRACE)
		end
	end
end

-- Somewhere a life lost shouldn't be come back to: the abandoned house or its yard.
function Creatures.inOldHouse(p: Vector3): boolean
	return oldHouseGrounds(p, 6)
end

-- Inside (the truck's back, any house, the abandoned one too) you're out of sight of whatever's
-- outside it: only what's in there with you can see you (Career/init sets Minions.shelter and
-- Monster.shelter to this).
local function shelterOf(p: Vector3): any?
	if hooks.inTruck then
		local ok, yes = pcall(hooks.inTruck, p)
		if ok and yes then
			return "truck"
		end
	end
	return houseAt(p, true)
end

function Creatures.sheltered(playerPos: Vector3, from: Vector3): boolean
	local s = shelterOf(playerPos)
	return s ~= nil and shelterOf(from) ~= s
end

-- Somewhere they never come: inside a lit house, or the truck's back.
function Creatures.refuge(pos: Vector3): boolean
	if houseAt(pos) then
		return true
	end
	if hooks.inTruck then
		local ok, yes = pcall(hooks.inTruck, pos)
		if ok and yes then
			return true
		end
	end
	local truck = map and map.TruckSpot
	return typeof(truck) == "CFrame" and (truck.Position - pos).Magnitude < TRUCK_SAFE
end
local refuge = Creatures.refuge

-- Indoors (2026-12-14) -------------------------------------------------------------------------------
-- The owner: "also for some reason monsters are able to see me from inside a house, that shouldnt
-- work, and even if i was, they should lose insterest when i am".
-- Nobody indoors was seen from outside before this either (Creatures.sheltered, outdoorSight). What
-- still brought one to the wall, to stand at it facing whoever was in there, was the rest: a noise
-- from in there, a lure to where someone was (an encounter that comes looking, the teacher's call),
-- a chase that ended at the door, a hit from inside. With INDOORS:
--   - a noise made indoors quieter than INDOOR_LOUD (footsteps, a sprint, a search, a door, a slap)
--     isn't heard outside that building at all;
--   - anything louder (a shot, a blast, fire), a lure, or a hit from in there brings it to a spot
--     outside: STANDOFF studs and its own reach off the building, on its own side of it, never to
--     the wall. It looks about there for LINGER seconds, then walks back home (Minions' Going to
--     look). A hit from in there still provokes what it provokes (the big one, a shade's kin, the
--     cult): it just can't be answered through the wall;
--   - a chase that ends because whoever it was after got indoors (or into the truck's back) ends
--     the same way: to that spot, LINGER seconds, home. It lets them be GIVE_UP seconds, as before.
-- An open door, an open or broken window, a hole in the wall change none of it: indoors is out of
-- sight from outside, whatever's open (and the outdoor kinds never came into a lit house: the
-- thresholds, below). What's in the same building sees and hears as ever: the abandoned house's
-- own in theirs, a spell book's summons at their summoner's heel.
-- INDOORS = false: as it was until 2026-12-14 (they came to the wall itself, or to the front door).
local INDOORS = true
local LINGER = 6 -- seconds one looks about outside, where it lost someone or came to look
local STANDOFF = 5 -- studs off the building (its porch and eaves too) it stops, and its own reach
local INDOOR_LOUD = 60 -- a noise indoors under this radius isn't heard from outside
local CHASE_NEAR = 60 -- a chase lost indoors: it comes to look only from this close (else it just stops)

-- A spot outside `shelter` (a house's record, or "truck") for one stood at `from` to look at `pos`
-- in there from: where its way there meets the building's box, `keep` studs out; already nearer
-- than that, straight back out the short way.
local function outside(shelter: any, from: Vector3, pos: Vector3, keep: number): Vector3?
	if shelter == "truck" then
		local truck = map and map.TruckSpot
		if typeof(truck) ~= "CFrame" then
			return nil
		end
		local c = truck.Position
		local away = flat(from - c)
		local dir = if away.Magnitude > 0.5 then away.Unit else -flat(truck.LookVector).Unit
		local r = TRUCK_SAFE + keep
		return V3(c.X + dir.X * r, from.Y, c.Z + dir.Z * r)
	end
	local z = rects[shelter]
	if not z then
		return nil
	end
	local x0, x1, z0, z1 = z.x0 - keep, z.x1 + keep, z.z0 - keep, z.z1 + keep
	local x, y = from.X, from.Z
	if x > x0 and x < x1 and y > z0 and y < z1 then
		local a, b, c, d = x - x0, x1 - x, y - z0, z1 - y
		local least = math.min(a, b, c, d)
		if least == a then
			x = x0
		elseif least == b then
			x = x1
		elseif least == c then
			y = z0
		else
			y = z1
		end
	else
		local dx, dy = pos.X - x, pos.Z - y
		local t = 0
		if dx > 0.01 then
			t = math.max(t, (x0 - x) / dx)
		elseif dx < -0.01 then
			t = math.max(t, (x1 - x) / dx)
		end
		if dy > 0.01 then
			t = math.max(t, (z0 - y) / dy)
		elseif dy < -0.01 then
			t = math.max(t, (z1 - y) / dy)
		end
		t = math.clamp(t, 0, 1)
		x, y = x + dx * t, y + dy * t
	end
	return V3(x, from.Y, y)
end

local function keepOff(model: Model): number
	local body = Clearance.body(model)
	return STANDOFF + (if body then body.far else 3)
end

-- Minions.lookFrom and the teacher's (Career/init, Career/Monsters): `model` is about to go and
-- look at `pos` (a noise of `radius`; nil: a lure, a scream, a hit). nil: as asked. false: it
-- doesn't go. Else where it goes instead, and how long it looks about there.
function Creatures.lookFrom(model: Model, pos: Vector3, radius: number?): (any, number?)
	if not INDOORS then
		return nil
	end
	local root = model.PrimaryPart
	local s = shelterOf(pos)
	if not s or not root then
		return nil
	end
	local info = tracked[model]
	if (info and info.house) or shelterOf(root.Position) == s then
		return nil -- (the old house's own, or in there with whoever that was)
	end
	if radius and radius < INDOOR_LOUD then
		return false
	end
	local at = outside(s, root.Position, pos, keepOff(model))
	if not at then
		return nil
	end
	return at, LINGER
end

-- Whoever `model` was chasing is in a refuge now, at `pos`: it comes to look from outside, then
-- goes home (Minions.lookAbout). Only one that was really on them, close by: one trailing them
-- through the trees just stops.
local function lostIndoors(model: Model, root: BasePart, pos: Vector3)
	if flatDist(root.Position, pos) > CHASE_NEAR then
		return
	end
	local at = outside(shelterOf(pos) or "truck", root.Position, pos, keepOff(model))
	if at then
		Game.Minions.lookAbout(model, at, LINGER)
	end
end

-- The base camp (2026-12-13): nothing out here comes into the world there by itself. Not an
-- encounter, not one of the night's fixtures, not what one of them brings out. It's one check, so a
-- new kind has it for free: Creatures.spawnOne puts nothing on a spot in the base's corner of the
-- map (Career/Base's CORNER: the fenced yard and the grass round it) or within BASE_MARGIN of it,
-- and everything that picks a spot or a way to walk (wildSpot, streetSpot, yardSpot, spotNear,
-- group, edgePoint, sidewalk, the walker's waypoints) passes over the same ground, so what would
-- have stood there stands somewhere else instead. The one way round it is a debug spawn (opts.debug:
-- Monsters' spawn, king, shade, walker): the base is where they're tried out, by day. One put out
-- that way is as it would be anywhere, and what it brings out is debug too (Info.debug). It's
-- where they're put, not where they go: one that's after someone follows them as far as its leash.
local BASE_MARGIN = 30 -- (the town keeps as far off the base itself: Layout's overlap(a, BASE, 30))
local baseBox: any = nil -- (false: Career/Base has no corner to read)
local baseRefused = 0 -- spots spawnOne has turned down tonight (the pickers should leave it none)

local function baseCorner(): any?
	if baseBox == nil then
		local mod = script.Parent:FindFirstChild("Base")
		local ok, b = false, nil
		if mod and mod:IsA("ModuleScript") then
			ok, b = pcall(require, mod)
		end
		local box = if ok and type(b) == "table" and type(b.corner) == "function" then b.corner() else nil
		local whole = type(box) == "table"
			and type(box.x0) == "number"
			and type(box.x1) == "number"
			and type(box.z0) == "number"
			and type(box.z1) == "number"
		baseBox = if whole then box else false
		if not whole then
			warn("[Career/Creatures] no Base.corner(): nothing keeps them off the base camp")
		end
	end
	return if baseBox then baseBox else nil
end

-- Past the town's walls (the invisible Boundary round the playable box: the map's Bounds), or
-- within WALL_MARGIN of them. The trees go on beyond the wall and so do the wilds' circles, so a
-- spot picked out there left its creature shut outside, where it could see nobody and reach nobody
-- (2026-12-13, seen live: the king stood 6 studs past the west wall all night, its pack with it).
-- The same rule as the base, and the same check: nothing's put there but by a debug spawn.
local WALL_MARGIN = 8
local function outOfTown(pos: Vector3): boolean
	local b = map and map.Bounds
	if type(b) ~= "table" or typeof(b.min) ~= "Vector3" or typeof(b.max) ~= "Vector3" then
		return false
	end
	return pos.X < b.min.X + WALL_MARGIN
		or pos.X > b.max.X - WALL_MARGIN
		or pos.Z < b.min.Z + WALL_MARGIN
		or pos.Z > b.max.Z - WALL_MARGIN
end

function Creatures.inBase(pos: Vector3): boolean
	if outOfTown(pos) then
		return true
	end
	local b = baseCorner()
	return b ~= nil
		and pos.X > b.x0 - BASE_MARGIN
		and pos.X < b.x1 + BASE_MARGIN
		and pos.Z > b.z0 - BASE_MARGIN
		and pos.Z < b.z1 + BASE_MARGIN
end
local inBase = Creatures.inBase

-- The ground inBase keeps clear (the corner and the margin round it), for a debug listing.
function Creatures.baseBox(): { x0: number, x1: number, z0: number, z1: number }?
	local b = baseCorner()
	if not b then
		return nil
	end
	return {
		x0 = b.x0 - BASE_MARGIN,
		x1 = b.x1 + BASE_MARGIN,
		z0 = b.z0 - BASE_MARGIN,
		z1 = b.z1 + BASE_MARGIN,
	}
end

-- Put out by a debug command (or brought out by one that was).
local function debugOne(m: Model): boolean
	local info = tracked[m]
	return info ~= nil and info.debug == true
end

-- Out of every survivor's sight and nobody within `clearOf`.
function Creatures.hidden(p: Vector3, clearOf: number): boolean
	refreshRays()
	for _, pl in survivors() do
		local r = rootOf(pl)
		if r then
			local d = (r.Position - p).Magnitude
			if d < clearOf then
				return false
			end
			if d < 260 and clearLine(r.Position + V3(0, 1.5, 0), p + V3(0, 3, 0)) then
				return false
			end
		end
	end
	return true
end
local hidden = Creatures.hidden

function Creatures.lampNear(p: Vector3, within: number): boolean
	for _, l in (map and map.StreetLights) or {} do
		if typeof(l) == "Instance" and l:IsA("BasePart") and flatDist(l.Position, p) < within then
			return true
		end
	end
	return false
end
local lampNear = Creatures.lampNear

-- Within [minD, maxD] of `near` (if given) and `clear` of everyone.
local function fits(g: Vector3, near: Vector3?, minD: number, maxD: number): boolean
	if near then
		local d = flatDist(g, near)
		if d < minD or d > maxD then
			return false
		end
	end
	return true
end

-- A spot in the woods / field edges (out.Wilds): out of sight, `clear` of everyone, and if `near`
-- is given, minD..maxD from it (the wilds nearest it first).
function Creatures.wildSpot(near: Vector3?, minD: number?, maxD: number?, clear: number?, box: Vector3?): Vector3?
	local wilds = (map and map.Wilds) or {}
	if #wilds == 0 then
		return nil
	end
	local lo, hi, c = minD or 0, maxD or math.huge, clear or 95
	local order = table.clone(wilds)
	if near then
		table.sort(order, function(a, b)
			return math.abs(flatDist(a.center, near) - (lo + math.min(hi, 400)) / 2) - (a.radius or 40)
				< math.abs(flatDist(b.center, near) - (lo + math.min(hi, 400)) / 2) - (b.radius or 40)
		end)
	end
	for i = 1, 30 do
		local w = if near then order[math.min(#order, 1 + (i - 1) % 3)] else order[rng:NextInteger(1, #order)]
		local a = rng:NextNumber(0, math.pi * 2)
		local r = math.sqrt(rng:NextNumber()) * (w.radius or 40)
		local cen = w.center
		local g = ground(V3(cen.X + math.cos(a) * r, cen.Y, cen.Z + math.sin(a) * r))
		if
			g
			and fits(g, near, lo, hi)
			and not refuge(g)
			and not inBase(g)
			and roomFor(g, box or CREEP_BOX)
			and hidden(g, c)
		then
			return g
		end
	end
	return nil
end

-- A dark stretch of road (a road node away from the street lights): out of sight, as above.
function Creatures.streetSpot(near: Vector3?, minD: number?, maxD: number?, clear: number?): Vector3?
	local nodes = (map and map.Road and map.Road.nodes) or {}
	if #nodes == 0 then
		return nil
	end
	local lo, hi, c = minD or 0, maxD or math.huge, clear or 60
	for _ = 1, 24 do
		local n = nodes[rng:NextInteger(1, #nodes)]
		if typeof(n) == "Vector3" and not lampNear(n, 26) then
			local a = rng:NextNumber(0, math.pi * 2)
			local g = ground(n + V3(math.cos(a), 0, math.sin(a)) * rand(4, 14))
			if
				g
				and fits(g, near, lo, hi)
				and not refuge(g)
				and not inBase(g)
				and roomFor(g, CREEP_BOX)
				and hidden(g, c)
			then
				return g
			end
		end
	end
	return nil
end

-- The dark edge of a yard: off a house's front toward its side or back, not inside, out of sight.
function Creatures.yardSpot(near: Vector3?, minD: number?, maxD: number?, clear: number?): Vector3?
	local houses = (map and map.Houses) or {}
	if #houses == 0 then
		return nil
	end
	local lo, hi, c = minD or 0, maxD or math.huge, clear or 40
	for _ = 1, 24 do
		local h = houses[rng:NextInteger(1, #houses)]
		local front = h.front
		if typeof(front) == "CFrame" and h.kind ~= "Abandoned" then
			-- (front faces the door: its back is the street. Out to one side, along the yard.)
			local side = front.RightVector * (if rng:NextNumber() < 0.5 then -1 else 1)
			local g = ground(front.Position + side * rand(14, 26) - front.LookVector * rand(-4, 10))
			if
				g
				and fits(g, near, lo, hi)
				and not refuge(g)
				and not inBase(g)
				and not lampNear(g, 18)
				and Clearance.room(g, CREEP_ROOM, CREEP_BOX.Y) -- (not up against the house next door)
				and hidden(g, c)
			then
				return g
			end
		end
	end
	return nil
end

-- About `dist` from `origin` along `base` (or a little either side), clear of everyone by `clear`,
-- out of sight if it can be (else any spot that fits). (From Night1/Enemies.woodsSpot.) `anywhere`:
-- in the base camp too (a debug spawn's spot, and what a debug one brings out).
local SPOT_ANGLES = { 0, 25, -25, 50, -50, 80, -80, 115, -115, 150, -150, 180 }
local SPOT_STRETCH = { 1, 0.85, 1.2 }
function Creatures.spotNear(
	origin: Vector3,
	base: Vector3,
	dist: number,
	clear: number,
	box: Vector3?,
	anywhere: boolean?
): Vector3?
	local b = flat(base)
	b = if b.Magnitude > 0.05 then b.Unit else Vector3.zAxis
	local eyes = {}
	for _, p in survivors() do
		local r = rootOf(p)
		if r then
			table.insert(eyes, r.Position + V3(0, 1.5, 0))
		end
	end
	local fallback = nil
	for _, deg in SPOT_ANGLES do
		local dir = CFrame.Angles(0, RAD(deg), 0):VectorToWorldSpace(b)
		for _, k in SPOT_STRETCH do
			local g = ground(origin + dir * dist * k)
			if g and not refuge(g) and (anywhere or not inBase(g)) and roomFor(g, box or CREEP_BOX) then
				local ok, seen = true, false
				refreshRays()
				for _, e in eyes do
					local gap = flatDist(g, e)
					if gap < clear then
						ok = false
						break
					elseif gap < 240 and clearLine(e, g + V3(0, 3.5, 0)) then
						seen = true
					end
				end
				if ok and not seen then
					return g
				elseif ok then
					fallback = fallback or g
				end
			end
		end
	end
	return fallback
end
local spotNear = Creatures.spotNear

-- Where a survivor is looking (their facing, pitched by the replicated LookPitch).
local function lookOf(p: Player, r: BasePart): Vector3
	local h = flat(r.CFrame.LookVector)
	h = if h.Magnitude > 0.01 then h.Unit else Vector3.zAxis
	local pitch = p:GetAttribute("LookPitch")
	if typeof(pitch) == "number" then
		return (h * math.cos(pitch) + V3(0, math.sin(pitch), 0)).Unit
	end
	return h
end

-- The first survivor whose torch beam is on `model` (within `range`, inside the cone, a clear line
-- from their head to `aimUp` above its root). (From Night1/Classmates.beamOn.)
local litParams = RaycastParams.new()
litParams.FilterType = Enum.RaycastFilterType.Exclude
litParams.IgnoreWater = true
local function beamOn(model: Model, range: number, cosCone: number, aimUp: number): (Player?, BasePart?)
	local root = model.PrimaryPart
	if not root then
		return nil, nil
	end
	local aim = root.Position + V3(0, aimUp, 0)
	for _, p in survivors() do
		if p:GetAttribute("FlashlightOn") and not p:GetAttribute("Hidden") then
			local r = rootOf(p)
			local c = p.Character
			local head = c and c:FindFirstChild("Head") :: BasePart?
			if r and head then
				local to = aim - head.Position
				local dist = to.Magnitude
				if dist < range * Config.lightReach(p) and dist > 0.1 and lookOf(p, r):Dot(to.Unit) > cosCone then
					litParams.FilterDescendantsInstances = { c, model, workspace:FindFirstChild("Minions") :: Instance }
					if workspace:Raycast(head.Position, to, litParams) == nil then
						return p, head
					end
				end
			end
		end
	end
	return nil, nil
end

local function setFrozen(model: Model, on: boolean)
	if model:GetAttribute("Frozen") ~= on then
		model:SetAttribute("Frozen", on)
	end
end

-- Minions has just stood a held one still (WalkSpeed 0). Once its tick is done (deferred), walk it
-- toward `goal` instead: round a parked car or off a fire in the way (server/Steer, as Minions'
-- own walking does).
local STEER = { radius = 1.2, fire = true }
local function steer(model: Model, goal: Vector3, speed: number)
	task.defer(function()
		local h = model:FindFirstChildOfClass("Humanoid")
		local root = model.PrimaryPart
		if h and root and model.Parent and h.Health > 0 and model:GetAttribute("MinionState") ~= "Dead" then
			h.WalkSpeed = speed
			h:MoveTo((Steer.around(root.Position, goal, STEER)))
		end
	end)
end

local function face(root: BasePart, at: Vector3)
	local look = V3(at.X, root.Position.Y, at.Z)
	if (look - root.Position).Magnitude > 0.2 then
		root.CFrame = CFrame.lookAt(root.Position, look)
	end
end

local function anyoneWithin(pos: Vector3, r: number): boolean
	for _, p in survivors() do
		local pr = rootOf(p)
		if pr and (pr.Position - pos).Magnitude < r then
			return true
		end
	end
	return false
end

-- The thresholds -----------------------------------------------------------------------------------

-- Every outdoor kind's hold, first: whoever it's after got into a lit house (or the truck), so it
-- lets them be a while; and one that's got in at a door itself turns round and walks back out
-- (Minions paths it to the front, as to a noise). Never stands it still: false.
local function threshold(model: Model): boolean
	local root = model.PrimaryPart
	if not root then
		return false
	end
	local p, pr = targetOf(model)
	if p and pr and refuge(pr.Position) then
		local chasing = model:GetAttribute("MinionState") == "Chase"
		Game.Minions.forget(model, p, GIVE_UP)
		if INDOORS and chasing then
			lostIndoors(model, root, pr.Position)
		end
	end
	local house = houseAt(root.Position)
	if house then
		for _, q in survivors() do
			local qr = rootOf(q)
			if qr and houseAt(qr.Position) == house then
				Game.Minions.forget(model, q, GIVE_UP)
			end
		end
		local out = if typeof(house.front) == "CFrame" then house.front.Position - house.front.LookVector * 8 else nil
		local home = model:GetAttribute("Home")
		Game.Minions.investigate(model, out or (if typeof(home) == "Vector3" then home else root.Position))
	end
	return false
end

-- Nobody in a lit house is seen from out here (Minions' sightRange; it still knows you up close).
local function outdoorSight(player: Player, range: number): number
	local r = rootOf(player)
	if r and refuge(r.Position) then
		return 0
	end
	return range
end

-- A def's hold with the threshold in front of it.
local function guarded(inner: ((Model, number) -> boolean)?): (Model, number) -> boolean
	return function(model: Model, t: number): boolean
		threshold(model)
		return if inner then inner(model, t) else false
	end
end

local repelHinted: { [Player]: boolean } = {}
local function onRepel(_m: Model, player: Player)
	if not repelHinted[player] then
		repelHinted[player] = true
		Net.Event:FireClient(
			player,
			"Notify",
			"It slid back into the dark when your light found it.",
			Color3.fromRGB(214, 206, 186)
		)
	end
end

-- Career/Wounds (the lead's: cut, heal), if it's there.
local woundsMod: any = nil
function Creatures.wounds(): any?
	if woundsMod == nil then
		local mod = script.Parent:FindFirstChild("Wounds")
		local ok, w = false, nil
		if mod and mod:IsA("ModuleScript") then
			ok, w = pcall(require, mod)
		end
		woundsMod = if ok and type(w) == "table" then w else false
	end
	return if woundsMod then woundsMod else nil
end

local function gate(): boolean
	return Net.gameState():GetAttribute("CareerPhase") == "Heist"
end

-- The woods dog's body (from Night4/Dogs, copied in phase 1) ----------------------------------------

-- (The cultists' daggers are welded on with it too.)
local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

do
	local FUR = {
		Color3.fromRGB(74, 62, 50),
		Color3.fromRGB(58, 52, 46),
		Color3.fromRGB(96, 80, 60),
		Color3.fromRGB(44, 40, 38),
	}
	local rngDog = Random.new(77)

	local function piece(
		model: Model,
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat or Enum.Material.Fabric
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end

	local function motor(name: string, p0: BasePart, p1: BasePart, jointWorld: CFrame)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = p0
		m.Part1 = p1
		m.C0 = p0.CFrame:ToObjectSpace(jointWorld)
		m.C1 = p1.CFrame:ToObjectSpace(jointWorld)
		m.Parent = p0
		return m
	end

	-- (From Night4/Dogs.buildDog: client/Nights/Career/People animates it, AnimRig "CareerDog".)
	local function buildDog(cf: CFrame): Model
		local m = Instance.new("Model")
		m.Name = "WoodsDog"
		local fur = FUR[rngDog:NextInteger(1, #FUR)]:Lerp(Color3.new(0, 0, 0), 0.15)
		local dark = fur:Lerp(Color3.new(0, 0, 0), 0.35)
		local HIP = 1.2
		local base = cf * CFrame.new(0, HIP + 0.9, 0)
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Size = V3(1.4, 1.8, 3.2)
		root.CFrame = base
		root.Transparency = 1
		root.CanCollide = true
		root.CanQuery = true
		root.CastShadow = false
		root.Parent = m
		local function W(x: number, y: number, z: number): CFrame
			return base * CFrame.new(x, y, z)
		end
		local body = piece(m, "Body", V3(1.15, 1.15, 2.6), W(0, 0.5, 0), fur)
		motor("Root", root, body, W(0, 0.5, 0))
		weld(body, piece(m, "Chest", V3(1.25, 1.35, 1.1), W(0, 0.45, -0.85), fur))
		weld(body, piece(m, "Haunch", V3(1.2, 1.05, 0.9), W(0, 0.55, 0.95), dark))
		for i = 0, 2 do
			weld(body, piece(m, "Rib", V3(1.18, 0.07, 0.12), W(0, 0.2 + i * 0.16, -0.25 + i * 0.22), dark))
		end
		weld(body, piece(m, "Ruff", V3(1.3, 1.0, 0.6), W(0, 0.85, -1.3), dark))
		local head = piece(m, "Head", V3(0.85, 0.8, 0.9), W(0, 1.25, -1.85), fur)
		motor("Neck", body, head, W(0, 1.0, -1.45))
		weld(head, piece(m, "Muzzle", V3(0.5, 0.42, 0.75), W(0, 1.1, -2.5), fur))
		weld(
			head,
			piece(
				m,
				"Nose",
				V3(0.22, 0.18, 0.12),
				W(0, 1.24, -2.88),
				Color3.fromRGB(20, 18, 18),
				Enum.Material.SmoothPlastic
			)
		)
		for _, s in { -1, 1 } do
			local ear =
				piece(m, "Ear", V3(0.2, 0.42, 0.14), W(s * 0.28, 1.78, -1.75) * CFrame.Angles(0, 0, RAD(s * -14)), dark)
			weld(head, ear)
			local eye = piece(
				m,
				"Eye",
				V3(0.1, 0.1, 0.06),
				W(s * 0.26, 1.38, -2.27),
				Color3.fromRGB(230, 196, 90),
				Enum.Material.Neon
			)
			eye.CastShadow = false
			weld(head, eye)
		end
		local jaw = piece(m, "Jaw", V3(0.44, 0.18, 0.7), W(0, 0.86, -2.45), dark)
		motor("Jaw", head, jaw, W(0, 0.94, -2.1))
		for _, s in { -1, 1 } do
			weld(
				jaw,
				piece(
					m,
					"Fang",
					V3(0.06, 0.16, 0.06),
					W(s * 0.15, 1.0, -2.75),
					Color3.fromRGB(220, 212, 190),
					Enum.Material.SmoothPlastic
				)
			)
		end
		local tail = piece(m, "Tail", V3(0.22, 0.22, 1.3), W(0, 0.75, 1.95) * CFrame.Angles(RAD(35), 0, 0), dark)
		motor("Tail", body, tail, W(0, 0.95, 1.4))
		local legLen = HIP + 0.9 + 0.3 - 0.05
		for _, spec in
			{
				{ "FrontLeft", -0.4, -1.0 },
				{ "FrontRight", 0.4, -1.0 },
				{ "BackLeft", -0.4, 1.0 },
				{ "BackRight", 0.4, 1.0 },
			}
		do
			local pivot = W(spec[2], 0.3, spec[3])
			local leg = piece(m, spec[1] .. "Leg", V3(0.3, legLen, 0.32), pivot * CFrame.new(0, -legLen / 2, 0), fur)
			motor(spec[1] .. "Hip", body, leg, pivot)
			weld(leg, piece(m, "Paw", V3(0.36, 0.18, 0.46), pivot * CFrame.new(0, -legLen + 0.09, -0.08), dark))
		end
		local h = Instance.new("Humanoid")
		h.HipHeight = HIP
		h.MaxHealth = 100
		h.Health = 100
		h.Parent = m
		m.PrimaryPart = root
		m:SetAttribute("AnimRig", "CareerDog")
		return m
	end

	-- A dog runs in bursts (as Night 4's pack): a lope faster than your sprint, then it stops to snarl,
	-- so on open ground a sprint gains on it.
	local dogState: { [Model]: { burstUntil: number?, pauseUntil: number?, was: boolean } } = {}

	local function dogHold(model: Model, t: number): boolean
		local root = model.PrimaryPart
		if not root then
			return false
		end
		local s = dogState[model]
		if not s then
			s = { burstUntil = nil, pauseUntil = nil, was = false }
			dogState[model] = s
			model.Destroying:Connect(function()
				dogState[model] = nil
			end)
		end
		local chasing = model:GetAttribute("MinionState") == "Chase"
		if chasing and not s.was then
			s.pauseUntil = t + 0.6 -- (hackles up, a bark: then it comes)
			s.burstUntil = nil
		end
		s.was = chasing
		local _, tr = targetOf(model)
		if s.pauseUntil then
			if t < s.pauseUntil then
				if tr then
					face(root, tr.Position)
				end
				return true
			end
			s.pauseUntil = nil
		end
		if chasing then
			s.burstUntil = s.burstUntil or (t + rng:NextNumber(2, 3))
			if tr and flatDist(tr.Position, root.Position) < 8 then
				s.burstUntil = math.max(s.burstUntil :: number, t + 0.6)
			elseif t >= (s.burstUntil :: number) then
				s.burstUntil = nil
				s.pauseUntil = t + rng:NextNumber(0.8, 1.1)
				if rng:NextNumber() < 0.5 then
					sfx("CareerGrowl", root, {
						Volume = 0.8,
						PlaybackSpeed = rng:NextNumber(0.78, 0.86),
						RollOffMinDistance = 8,
						RollOffMaxDistance = 90,
					})
				end
				return true
			end
		else
			s.burstUntil = nil
		end
		return false
	end

	function defs.Dog(): { [string]: any }
		return {
			alias = "WoodsDog",
			build = buildDog,
			health = 4,
			speed = 21, -- (in its bursts: a lope faster than you can run, then it stops)
			wander = 4,
			sight = 44,
			sightRange = outdoorSight,
			stealthSight = false, -- (by nose)
			hearing = 0.9,
			reach = 3.6,
			damage = 14,
			biteCooldown = 1.1,
			knock = 0.2,
			knockName = "dog",
			shriek = 150,
			leash = 160,
			voice = 0.82,
			sounds = { Alert = "CareerBark", Bite = "CareerDogBite", Hit = "CareerDogYelp", Die = "CareerDogYelp" },
			stalk = {
				when = gate,
				range = 130,
				far = 50,
				near = 18,
				closeTime = 55,
				speed = 14,
				spot = 24,
				exposed = 5,
				light = 42,
				bold = 2,
				persist = 3,
				shake = 34,
				shakeTime = 1.5,
				giveUp = 35,
				perTarget = 1,
				leash = 520,
				safe = function(pos: Vector3): boolean
					return refuge(pos)
				end,
				onRepel = onRepel,
			},
			warn = {
				range = 95,
				rustle = { "StalkRustle1", "StalkRustle2", "StalkRustle3", "StalkRustle4", "LeafStep" },
				step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
				brush = { "StalkBrush1", "StalkBrush2", "CareerGrowl" },
				crack = { "StalkCrack1", "StalkCrack2", "CareerTwig", "TwigSnap" },
				run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
				crackChance = 0.14,
				pitch = 0.92,
			},
			inspect = {
				"Nobody's dog. Not for a long time.",
				"Its ribs show through the fur. It was hungry.",
			},
			killTitle = "RUN TO GROUND",
			killText = "The dogs out past the houses never stop moving.",
			feedText = "was run down by dogs",
			resultText = "Run down by the dogs",
			rewardName = "wild dog",
			agent = { AgentRadius = 1.2, AgentHeight = 3.5, AgentCanJump = false, WaypointSpacing = 4 },
			hold = guarded(dogHold),
			unreachable = { leave = true },
		}
	end
end

-- The hall creep out here (from Night1/Enemies' hallHold) -------------------------------------------
-- A beam on it pins it where it stands; out of the light it stays stunned a moment, then slinks off
-- into the dark, waits, and comes round again. It hunts by sight: crouched, dark and not running,
-- far off, you're nothing to it. Spotting someone new it stops to watch them first.

local hallHold: (Model, number) -> boolean -- (the house's variant wants it bare: define)
do
	local HALL_LIGHT = Config.FlashlightRange * 0.75
	local HALL_CONE = math.cos(RAD(22))
	local HALL_DAZE = 1.4
	local HALL_SLINK = 15
	local hallStates: { [Model]: { [string]: any } } = {}

	local function hallState(model: Model): { [string]: any }
		local s = hallStates[model]
		if not s then
			s = {}
			hallStates[model] = s
			model.Destroying:Connect(function()
				hallStates[model] = nil
			end)
		end
		return s
	end

	-- Somewhere to slink off to, away from whoever lit it, best of all out of their sight.
	local function slinkPoint(root: BasePart, from: Vector3): Vector3
		local here = root.Position
		local away = flat(here - from)
		away = if away.Magnitude > 0.1 then away.Unit else -flat(root.CFrame.LookVector).Unit
		refreshRays()
		local best, bestScore = nil, -math.huge
		for _, deg in { 0, 35, -35, 70, -70 } do
			local dir = CFrame.Angles(0, RAD(deg), 0):VectorToWorldSpace(away)
			local g = ground(here + dir * rand(18, 26))
			if g and not refuge(g) then
				local score = -math.abs(deg) * 0.1
				if not clearLine(from, g + V3(0, 3, 0)) then
					score += 25
				end
				if score > bestScore then
					best, bestScore = g, score
				end
			end
		end
		return best or (here + away * 20)
	end

	local function unseen(p: Player, dist: number): boolean
		return dist > 18
			and p:GetAttribute("Crouching") == true
			and not p:GetAttribute("FlashlightOn")
			and not p:GetAttribute("Sprinting")
	end

	function hallHold(model: Model, t: number): boolean
		local root = model.PrimaryPart
		if not root then
			return false
		end
		local s = hallState(model)
		local _, head = beamOn(model, HALL_LIGHT, HALL_CONE, 2)
		if head then
			if s.mode ~= "pinned" then
				s.mode = "pinned"
				local away = flat(root.Position - head.Position)
				if away.Magnitude > 0.1 then
					root.AssemblyLinearVelocity = away.Unit * 9 + V3(0, 2, 0)
				end
				if t > (s.hissAt or 0) then
					s.hissAt = t + 3
					sfx("N1CreepHiss", root.Position + V3(0, 5, 0), { Volume = 0.8, PlaybackSpeed = 0.8 })
				end
			end
			s.litAt = t
			s.lightFrom = head.Position
			setFrozen(model, true)
			return true
		end
		if s.mode == "pinned" then
			if t - (s.litAt or 0) < HALL_DAZE then
				return true -- (still stunned)
			end
			setFrozen(model, false)
			s.mode = "slink"
			s.untilT = t + 5
			s.goal = slinkPoint(root, s.lightFrom or root.Position)
		end
		if s.mode == "slink" then
			if t < s.untilT and s.goal and flatDist(s.goal, root.Position) > 3 then
				steer(model, s.goal, HALL_SLINK)
				return true
			end
			s.mode = "lurk"
			s.untilT = t + rand(2.5, 4.5)
			s.noWatchUntil = t + 8
		end
		if s.mode == "lurk" then
			-- (Standing still in the dark. Walk right up to it and it's on you.)
			if t < s.untilT and not anyoneWithin(root.Position, 8) then
				return true
			end
			s.mode = nil
		end
		if s.mode == "watch" then
			local p: Player? = s.watching
			local r = p and Game.Survivors.isAlive(p) and rootOf(p) or nil
			if p and r and t < s.untilT and (r.Position - root.Position).Magnitude >= 11 then
				face(root, r.Position)
				return true
			end
			s.mode = nil
			s.noWatchUntil = t + 8
		end
		local target, tr = targetOf(model)
		local tid = if target then target.UserId else 0
		local fresh = tid ~= (s.lastTid or 0)
		s.lastTid = tid
		if not target or not tr then
			return false
		end
		local d = (tr.Position - root.Position).Magnitude
		if unseen(target, d) then
			s.mode = "lurk"
			s.untilT = t + rand(2.5, 4)
			return true
		end
		if fresh and d > 16 and t >= (s.noWatchUntil or 0) then
			s.mode = "watch"
			s.watching = target
			s.untilT = t + rand(1.8, 3)
			face(root, tr.Position)
			return true
		end
		return false
	end

	function defs.Hall(): { [string]: any }
		return {
			alias = "HallCreep",
			build = EnemyRig.builder("HallCreep"),
			onSpawn = function(m: Model)
				EnemyRig.animate(m, { lookIdle = true })
			end,
			health = 9,
			speed = 17,
			wander = 4,
			sight = 60,
			sightRange = outdoorSight,
			hearing = 0.35,
			reach = 5,
			damage = 34,
			biteCooldown = 1.35,
			knock = 0.55,
			knockback = 0.15,
			stagger = 0.4,
			poise = 1.4,
			finisher = { lift = 2.2, reach = 2.6, time = 2.1 },
			shriek = 0, -- (it doesn't make a sound)
			unreachable = { leave = true },
			drops = { ammo = { 0.7, 3, 5 }, coins = { 0.6, 3, 6 } },
			leash = 200,
			voice = 0.82,
			sounds = { Alert = "N1CreepHiss", Bite = "N1CreepSlash", Hit = "N1CreepHit", Die = "N1CreepDie" },
			warn = {
				range = 70,
				near = 12,
				rustle = { "StalkRustle1", "StalkRustle2", "LeafStep" },
				step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
				brush = { "StalkBrush1", "StalkBrush2" },
				crack = { "StalkCrack1", "TwigSnap" },
				run = { "StalkCrash1", "StalkCrash2" },
				crackChance = 0.1,
				pitch = 0.8,
				volume = 0.7,
			},
			inspect = {
				"Its arms hang past its knees. Even now.",
				"Fingers like blades. It came out of the dark between the houses.",
			},
			killTitle = "OPENED UP",
			killText = "It was out there in the dark all along. You never put a light on it.",
			feedText = "was cut down by something tall in the dark",
			resultText = "Cut down in the dark",
			rewardName = "hall stalker",
			agent = { AgentRadius = 1.3, AgentHeight = 7.5, AgentCanJump = false, WaypointSpacing = 4 },
			hold = guarded(hallHold),
		}
	end
end

-- The gnomes (from Night4/Gnomes) -------------------------------------------------------------------
-- They move only while nobody's looking at them: one inside anyone's view (about the screen, light
-- on or off) with a clear line to it stops dead, mid-step. What you hear is ceramic scraping.

do
	local TAN_H = math.tan(RAD(50))
	local TAN_V = math.tan(RAD(36))
	local VIEW_RANGE = 110

	local function watched(m: Model, root: BasePart): boolean
		local head = m:FindFirstChild("Head")
		local top = if head and head:IsA("BasePart") then head.Position else root.Position + V3(0, 1, 0)
		local mid = root.Position
		local minions = workspace:FindFirstChild("Minions")
		for _, p in survivors() do
			if p:GetAttribute("Hidden") then
				continue
			end
			local c = p.Character
			local eye = c and c:FindFirstChild("Head")
			local r = rootOf(p)
			if not eye or not eye:IsA("BasePart") or not r then
				continue
			end
			local from = eye.Position
			if (top - from).Magnitude > VIEW_RANGE then
				continue
			end
			local f = lookOf(p, r)
			local h = flat(f)
			h = if h.Magnitude > 0.01 then h.Unit else Vector3.zAxis
			local right = h:Cross(Vector3.yAxis).Unit
			local up = right:Cross(f).Unit
			local filter: { Instance } = { c }
			if minions then
				table.insert(filter, minions)
			end
			litParams.FilterDescendantsInstances = filter
			for _, target in { top, mid } do
				local to = target - from
				local z = to:Dot(f)
				if
					z > 0.3
					and math.abs(to:Dot(right)) < z * TAN_H
					and math.abs(to:Dot(up)) < z * TAN_V
					and workspace:Raycast(from, to, litParams) == nil
				then
					return true
				end
			end
		end
		return false
	end

	local function gnomeHold(m: Model, _t: number): boolean
		local root = m.PrimaryPart
		if not root then
			return false
		end
		local ok, seen = pcall(watched, m, root)
		seen = ok and seen == true
		if m:GetAttribute("Frozen") ~= seen then
			m:SetAttribute("Frozen", seen)
			if seen then
				local v = root.AssemblyLinearVelocity -- (dead still, not a skid to a stop)
				root.AssemblyLinearVelocity = V3(0, math.min(v.Y, 0), 0)
			end
		end
		if seen then
			return true
		end
		local tp = targetOf(m)
		return tp ~= nil and riding(tp) -- (nobody in a car: it waits)
	end

	function defs.Gnome(): { [string]: any }
		-- (From backup/removed-2026-12-11 Night4/Gnomes.)
		return {
			alias = "Gnome",
			build = EnemyRig.builder("Gnome"),
			onSpawn = EnemyRig.animate,
			health = 4,
			speed = 17, -- (faster than a walk: turn your back and they close in)
			wander = 3,
			sight = 40,
			sightRange = outdoorSight,
			stealthSight = false,
			hearing = 0.4,
			reach = 3.4,
			damage = 12,
			biteCooldown = 1.0,
			knock = 0.1,
			knockback = 0.5,
			stagger = 0.4,
			poise = 0.9,
			shriek = 0, -- (silent)
			unreachable = { leave = true },
			drops = { coins = { 0.35, 1, 3 }, ammo = { 0.08, 2, 2 } },
			leash = 90,
			voice = 0.86,
			sounds = {
				Alert = "CareerGnomeWobble",
				Bite = "CareerGnomeBite",
				Hit = "CareerGnomeHit",
				Die = "CareerGnomeBreak",
			},
			-- Ceramic scraping on the path behind you while it moves.
			warn = {
				range = 45,
				near = 8,
				rustle = { "CareerGnomeScrape" },
				step = { "CareerGnomeScrape" },
				brush = { "CareerGnomeScrape" },
				crack = { "CareerGnomeWobble" },
				run = { "CareerGnomeScrape" },
				crackChance = 0.15,
				pitch = 1.25,
				volume = 0.5,
			},
			inspect = {
				"It's... painted clay. But it bled.",
				"A painted smile. Real teeth behind it.",
			},
			killTitle = "YOU LOOKED AWAY",
			killText = "They were facing the house when you walked past.",
			feedText = "was dragged down by lawn gnomes",
			resultText = "Looked away",
			rewardName = "gnome",
			agent = { AgentRadius = 0.8, AgentHeight = 2.6, AgentCanJump = false },
			hold = guarded(gnomeHold),
		}
	end
end

-- The big one (a copy of Night1/Bigfoot's brain, out here) ------------------------------------------
-- It turns up in the trees near whoever killed a grinner tonight (or whoever's out), follows them a
-- while, and calls things out of the trees until it's dead. A torch in its eyes makes it rear
-- up and stop; it plants, huffs and charges in a straight line (side-step it, and into a tree it's
-- stunned); its bites knock you flat more often than not; it never goes for anyone in a car or in
-- a lit house. The first time it's killed it only plays dead (Minions' second wind), then gets up
-- at half its health. Its kill: Career/Bigfoot.KILL. Driven into, it throws the car (FreeCar) and
-- rears up roaring (Creatures.carHit).
-- Career's own since 2026-12-13 (the user: "the big foot monster should always run after you, it
-- never runs away, and when it gets knocked down and comes up, its super fast and can spawn twice
-- as many monsters, it also has double hp, and the monsters it spawns are fast grinners and those
-- fast shadow creeps that are unpredictable"). Its numbers are OWN's, below; Night 1's big one
-- (Career/Bigfoot now, and its TUNE, only read here) is as it was.
--   It never backs off. A bullet used to send it running one time in five; now whoever hurts it,
--     seen or not, it comes looking for. Whoever it's after and loses, it goes on looking for
--     (SEEK_TIME). And its home goes with it on a chase, so its leash never turns it round.
--   Twice the health (OWN.health), its second wind's too.
--   Enraged (the model's BigfootEnraged), from the moment its second wind gets it up, for good: on
--     its feet it rears up and roars (phase "Rage"), then it chases faster than anyone runs
--     (OWN.rageSpeed), charges faster (OWN.rageCharge), and calls twice as many at a time with
--     twice as many of its own up (OWN.rageCalls).
--   What it calls, always (cave creeps before): about half grinners and half shades (OWN.mix).
--     BigGrinner: the king's quick grinner. BigShade: one of a shade's four, as quick, that brings
--     nobody whoever hurts it and never comes straight at you (`weave`). Where they come out, how
--     clear of everyone, who they go to look for and the director's say (hooks.mayCall) are as
--     they were for the creeps. Its death calls nothing off: what's out stays out.
-- Passive since 2026-12-13 (the owner: "maybe bigfoot doesnt agro on you, he just wanders, and if
-- you're dumb enough to attack him first then he agros and fights"): PASSIVE, the first line of its
-- block. Everything above is what it does to someone who has hurt it, and to nobody else.
--   Let be, it's after nobody. It wanders round where it stands (`amble`, from its hold, so none
--     of Minions' senses run: it sees nobody, hears nothing and bites nobody, however close they
--     stand), it doesn't come looking for whoever it came out near, and it brings nothing out of
--     the trees. It still roars now and then (nothing answers), and a torch in its eyes or a car
--     driven into it still rears it up: a warning, never a charge.
--   Hurt by one of the crew (Minions.damage with a player: the bat, the axe, a round, fire, a
--     grenade, the blow that puts it down too; never the car, which does it nothing), that one is
--     its foe: it goes for them with all of the above, and it calls. Only its foes: Minions' `prey`
--     keeps it from picking anyone else out, its charge runs past the rest, and its bite isn't for
--     them. Whoever else hurts it then is a foe too.
--   A foe that's dead or gone it lets be at once. One it hasn't had (as the one it's after, or by
--     a fresh hurt) in SEEK_TIME, as long as it goes on looking for anyone it has lost, it lets be
--     too. With none left it's calm again, where it stands (its home from then), till the next
--     blow. It never walks off for good after a kill now (`stays`): it goes back to wandering.
--   Debug: night bigfoot [down | call | shoot [n] | provoke | calm | kill | bigger | near [studs]
--     | crowd [studs]] (Big.debug).
-- Alone till it's provoked (2026-12-15): BIGFOOT_ALONE_TILL_PROVOKED, under BIGGER in its block.
--   Calm again, what it called goes back into the trees; and nothing else comes out beside it.
-- The bigger one (2026-12-14): BIGGER_ONE and BIGGER, under PASSIVE in its block, and "The bigger
-- one" further down. The first one's is the def and the brain it runs on.

-- (Career/Bigfoot and Career/Creeps, this folder's: what was read from Night 1's modules of those
-- names until the horror game was split out, 2026-12-13. The same tables, the same def.)
local N1Bigfoot: any = nil
local N1Creeps: any = nil
do
	local okB, b = pcall(require, script.Parent:FindFirstChild("Bigfoot") :: any)
	N1Bigfoot = if okB then b else nil
	local okC, c = pcall(require, script.Parent:FindFirstChild("Creeps") :: any)
	N1Creeps = if okC then c else nil
end

-- (Three the rest of the file has a use for too: a thought for everyone near, whoever's nearest,
-- where one's eyes are.)
local function thinkNear(pos: Vector3, range: number, text: string)
	for _, p in survivors() do
		local r = rootOf(p)
		if r and (r.Position - pos).Magnitude < range then
			Net.Event:FireClient(p, "Thought", text)
		end
	end
end

-- (`lets`: not someone that one lets be, the monster mask.)
local function nearest(pos: Vector3, range: number, any: boolean?, lets: Model?): (Player?, BasePart?, number)
	local best, bestR, bestD = nil, nil, range
	for _, p in survivors() do
		local r = rootOf(p)
		if r and (any or onFoot(p)) and not (lets and Creatures.letsBe(lets, p)) then
			local d = (r.Position - pos).Magnitude
			if d < bestD then
				best, bestR, bestD = p, r, d
			end
		end
	end
	return best, bestR, bestD
end

local function eyeOf(m: Model, root: BasePart): Vector3
	local head = m:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head.Position
	end
	return root.Position + V3(0, 4, 0)
end

do
	-- The switch (see "Passive", above). true: it lets everyone be until one of them hurts it.
	-- false: as it was until 2026-12-13 (it comes looking for whoever it came out near, goes for
	-- anyone it sees, and calls all night).
	local PASSIVE = true
	-- The bigger one (2026-12-14). The owner: "something else that might be fun if you kill the big
	-- foot in the night, then one twice the size with twice the stats of the original appears, and
	-- it spawns like armies of the shadow creepers or whatever that are super fast, im talking 6+,
	-- so you can unlock him spawned on the map when you kill the first, and there might be some
	-- funny player monologue, like the last one mustve been a baby or something haha".
	-- The switch. true: the first one killed for good in a heist (its second wind spent), a second
	-- roars out of the trees BIGGER.beat seconds on, once a heist: twice the size, twice the health
	-- and the damage, and with it (once it's provoked: BIGGER.passive) shades in waves of
	-- BIGGER.wave, quicker than any out here, till it's dead. false: as
	-- it was until 2026-12-14 (the first one's death is the end of it).
	local BIGGER_ONE = true
	local BIGGER = {
		-- 2026-12-14, later the same day, the owner: "big foot shouldnt be spawning enemies unless
		-- he's provoked, same for murphy". The first one and the teacher already call nothing
		-- till they're hurt (watched: 90 s beside the first, 0 of its own up). This one came for
		-- whoever killed the first and brought its waves at once. Now it roars out of the trees
		-- and wanders, as the first does, and its shades come only when one of the crew has hurt
		-- it. false: it comes for them and calls from the start, as it did that morning.
		passive = true, -- true: it wanders, as the first does, till one of the crew hurts it
		size = 2, -- x the first's body (9.8 studs tall: 19.6), its reach and its charge's width with it
		health = 2, -- x the first's 28: 56 bat hits. It has no second wind: down is dead
		damage = 2, -- x its bite (24: 48) and its charge's blow (30: 60): two of either kill
		speed = 17, -- its chase. Yours: a walk is 12, a run 20. The first's is 13.5 (28 enraged)
		charge = 34, -- its charge (the first's: 30, and 40 enraged)
		reach = 1.7, -- x the first's bite reach (5.2: 8.8), across the ground...
		rise = 8.6, -- ...its root being this far over a standing player's (measured: 11.6 studs up,
		-- theirs 3; the first's is 2.8 over): Minions takes it off the drop down to them (a def's `rise`)
		beat = 6, -- seconds from the first one's death to its roar
		dist = 110, -- how far from whoever killed the first it comes out of the trees (the first: 80)...
		clear = 60, -- ...and how clear of everyone
		seek = 180, -- seconds it goes on looking for one of the crew it can't see (the first: 45)
		wave = 6, -- shades a wave, all at once...
		cap = 12, -- ...and of its own up at once: two waves. (What the first could already have up
		-- enraged, so nothing new for the engine: a dozen walkers a tick, one wall query each.)
		spare = 12, -- seconds it stands where it is after a life's lost beside it (time to get up and go)
		first = 2.5, -- seconds after it's out to its first wave
		gap = { 20, 28 }, -- seconds between waves after that (none till a wave's worth are gone)
		shade = 1.25, -- its shades' pace, x the quickest grinner's (26: 32.5; an original shade's
		-- is 26, your run 20, 24.5 in the best shoes)
		reward = 2, -- x the first's reward and what's on its body (where a kill pays: Career's don't)
		-- What whoever's near thinks as it comes out (one of these, by chance).
		lines = {
			"...The last one must have been a baby.",
			"Oh. So that was the SMALL one.",
			"Great. The little one had a parent.",
			"I'd like to take back killing the baby.",
		},
		dead = "Both of them. Nobody is ever going to believe this.",
	}
	-- Alone till it's provoked (2026-12-15). The owner: "BIG FOOT DOES NOT SPAWN MONSTERS BEFORE
	-- PROVOKED (IE ATTACKED FIRST), SO HE SHOULDNT HAVE A POSY OF GRINNERS AROUND HIM TO JUMP ME".
	-- It called nothing till it was hurt before this too (PASSIVE, and BIGGER.passive). What was
	-- found: what it had called stayed out once it was calm again (its foe dead and up on a new
	-- life, or flown off, or not had in SEEK_TIME), up to its whole cap of them, stood about where
	-- it wanders; and they go for anyone they see. So whoever walked up to it then, with no blow
	-- landed, was jumped by them. And nothing kept the rest of the night (the director's
	-- encounters, the king's packs, the teacher's call) from coming out of the trees beside it.
	-- The switch. true:
	--   the moment it's calm (`settle`: no foe left), every one of its own still up lets go of
	--   whoever it's after and goes back into the trees (Minions.leave: it walks off and it's gone,
	--   as the bigger one's shades at its death). The bigger one's shades the same. The next blow,
	--   it calls afresh, as it did the first time (CALL_FIRST);
	--   nothing else is put out within ALONE_CLEAR studs of one that's calm: a spot that close is
	--   moved straight out from it to that far (Big.clearOf, asked by Creatures.spawnOne and
	--   Creatures.group; none to be had: it isn't put out). Not a debug spawn, the house's, or a
	--   fixture. What's out already may still walk by it: that's not its doing.
	-- What it does once it's hurt is as it was. false: as it was until 2026-12-15 (what it called
	-- stays out all night, and anything comes out anywhere).
	local BIGFOOT_ALONE_TILL_PROVOKED = true
	-- Studs from a calm one nothing else comes out of the trees: a grinner's sight (60), and past
	-- where its own come out when it calls (CALL_DIST).
	local ALONE_CLEAR = 60
	local BIG_TUNE = (N1Bigfoot and N1Bigfoot.TUNE and N1Bigfoot.TUNE.Medium)
		or { health = 14, bite = 24, charge = 30, speed = 30, rear = 2.6, immune = 6, gap = { 6, 9 }, cap = 6 }
	local REAR_ANIM = (N1Bigfoot and N1Bigfoot.REAR_ANIM) or "rbxassetid://507770677"
	local ARRIVE_DIST = 80
	local ARRIVE_CLEAR = 55
	local SEEK_TIME = 45
	local SEEK_EVERY = 4
	local SIGHT_LIT = 46
	local SIGHT_DARK = 26
	local LIT_NEAR = 80
	local CHARGE_MIN = 14
	local CHARGE_MAX = 40
	local CHARGE_TIME = 1.7
	local CHARGE_DIST = 48
	local WINDUP = 1.0
	local TURN_RATE = RAD(110)
	local HIT_RADIUS = 4.6
	local RECOVER = 1.7
	local STUN = 2.8
	local HIT_RECOVER = 1.1
	local DAZZLE_RANGE = Config.FlashlightRange * 0.75
	local DAZZLE_COS = math.cos(RAD(16))
	local CALL_RANGE = 150
	local CALL_GAP = { 25, 40 }
	local CALL_GAP_FIGHT = { 15, 22 }
	local CALL_FIRST = { 9, 15 }
	local CALL_TIME = 1.8
	local CALL_SIZE = { 2, 3 }
	local CALL_PER_PLAYER = 2
	local CALL_CAP_MAX = 12
	local CALL_DIST = 24
	local CALL_CLEAR = 20
	local CALL_LURE = 90
	local KNOCK = 0.6
	local KNOCK_NAME = "something huge"
	local KNOCK_GRACE = 0.9
	local BIG_LEASH = 160
	local RISE_AFTER = 5
	local RISE_HEALTH = 0.5
	local RISE_HEAVE = 1.1
	local SHOVE_TIME = 1.4 -- (driven into: reared up roaring this long)
	-- Career's own (see the top of this section). Studs a second against yours: a walk is 12 and a
	-- run 20 (Config.WalkSpeed / RunSpeed; 24.5 at a run in the best shoes).
	local OWN = {
		health = 2, -- x BIG_TUNE.health (14): 28 bat hits, and its second wind gets it up at 14
		speed = 13.5, -- its chase, until it's enraged (as it always was: you out-run it)
		follow = 60, -- after someone this far from its home, where it stands is its home
		rageSpeed = 28, -- enraged, its chase: nobody out-runs it, get indoors, into a car, or kill it
		rageCharge = 40, -- enraged, its charge (BIG_TUNE.speed, 30, before): twice your run. From as
		-- close as it starts one (CHARGE_MIN) it's on you in 0.35 s: at a run across its line you're
		-- 7 studs off it by then (HIT_RADIUS 4.6), at a walk only from 16 studs or more
		rageCalls = 2, -- enraged: x CALL_SIZE, and x how many of its own may be up
		rageRoar = 1.6, -- on its feet again, it rears up and roars this long before it comes
		mix = 0.5, -- of a call, grinners; the rest are shades (an odd one out: either)
		roar = { 45, 90 }, -- PASSIVE and calm: seconds between its roars (nothing answers them)
	}
	-- How one of its shades comes at you (`weave`). Chances, then seconds (least, most).
	local WEAVE = {
		close = 9, -- nearer than this it just comes (a hold doesn't bite)...
		far = 60, -- ...and further off than this it just runs: it's making up ground
		first = { 0.2, 0.9 }, -- seconds into a chase before the first of them
		gap = { 0.5, 1.4 }, -- seconds of plain running between one and the next
		cut = { 0.55, 0.45, 0.9 }, -- across to one side, WEAVE.angle off the line to you...
		angle = { 40, 65 }, -- (degrees)
		cutSpeed = 1.25, -- ...at this much of its run, so it still closes on you at a run...
		flip = 0.7, -- ...and the chance the next one's to the other side
		step = 12, -- (how far ahead a cut aims: Minions walks it there)
		burst = { 0.3, 0.4, 0.8 }, -- straight in...
		burstSpeed = 1.35, -- ...at this much of its run
		stop = { 0.15, 0.2, 0.4 }, -- stock still, the mask on you (what's left of the chances)
	}

	local THOUGHT_ARRIVE = "That wasn't one of them. Something bigger, out in the trees."
	local THOUGHT_CALL = "It's calling them. Something's answering, out in the trees. Something quick."
	local THOUGHT_DEAD = "It's down. Nothing's answering it now."
	local THOUGHT_RISE = "It's getting up. It's getting UP."
	local THOUGHT_RAGE = "That only made it angry. It's fast now. Too fast to run from."

	local bigDef: { [string]: any } = {}
	local biggerDef: { [string]: any } = {}
	local bigger = { done = false, night = 0 } -- (it's been out this heist; which heist this is)

	type Brain = {
		phase: string, -- "Free" | "Call" | "Windup" | "Charge" | "Recover" | "Rear" | "Rage"
		phaseAt: number,
		until_: number,
		lastT: number,
		home: Vector3,
		dir: Vector3,
		from: Vector3,
		lastPos: Vector3,
		victim: Player?,
		dazzledBy: Player?,
		lastTarget: Player?,
		hit: { [Player]: boolean },
		nextCharge: number,
		immuneUntil: number,
		rearTrack: AnimationTrack?,
		graceUntil: number?,
		seekWho: Player?,
		seekUntil: number,
		nextSeek: number,
		nextCall: number,
		down: boolean,
		enraged: boolean, -- up from its second wind (the model's BigfootEnraged): for good
		bigger: boolean, -- the bigger one (BIGGER's numbers, BIGGER.passive, its shades)
		model: Model, -- (whose brain this is: who it lets be, the monster mask)
		-- PASSIVE: who has hurt it, and when it last had each (os.clock: after them, or hurt by
		-- them); whether it was calm (no foes) at its last think; and its own wander while it is.
		foes: { [Player]: number },
		calm: boolean,
		wanderTo: Vector3?,
		nextWander: number,
	}
	local brains: { [Model]: Brain } = {}
	local called: { Model } = {} -- everything it's brought out tonight
	local calledOnce = false
	local lastWarn = 0

	-- Does it let everyone be till they hurt it? The first: PASSIVE. The bigger one: BIGGER.passive.
	local function passive(b: Brain?): boolean
		return if b and b.bigger then BIGGER.passive else PASSIVE
	end

	-- May it go for `p`? Anyone, unless it's passive: then only one of its foes. Never someone it
	-- lets be (the monster mask: Creatures.letsBe).
	local function fair(b: Brain?, p: Player): boolean
		if b and Creatures.letsBe(b.model, p) then
			return false
		end
		return not passive(b) or (b ~= nil and b.foes[p] ~= nil)
	end

	-- (Debug, Creatures.maskWhy: by its own rule does `m` let `p` be? nil: not one of these.)
	function Big.passiveTo(m: Model, p: Player): boolean?
		local b = brains[m]
		if not b then
			return nil
		end
		return passive(b) and b.foes[p] == nil
	end

	-- The nearest on foot (`any`: or not) within `range` of `pos` that it may go for (PASSIVE: of
	-- its foes; no `b`: of anyone, as when it isn't).
	local function nearestFair(b: Brain?, pos: Vector3, range: number, any: boolean?): (Player?, BasePart?)
		if not passive(b) or not b then
			local p, r = nearest(pos, range, any, if b then b.model else nil)
			return p, r
		end
		local best, bestR, bestD = nil, nil, range
		for p in b.foes do
			local r = (any or onFoot(p)) and rootOf(p)
			if r then
				local d = (r.Position - pos).Magnitude
				if d < bestD then
					best, bestR, bestD = p, r, d
				end
			end
		end
		return best, bestR
	end

	local function turn(root: BasePart, at: Vector3, maxStep: number)
		local look = flat(root.CFrame.LookVector)
		local want = flat(at - root.Position)
		if look.Magnitude < 0.01 or want.Magnitude < 0.5 then
			return
		end
		look, want = look.Unit, want.Unit
		local ang = math.acos(math.clamp(look:Dot(want), -1, 1))
		if ang < 0.01 then
			return
		end
		local s = if look:Cross(want).Y >= 0 then 1 else -1
		local nl = CFrame.Angles(0, math.min(ang, maxStep) * s, 0):VectorToWorldSpace(look)
		root.CFrame = CFrame.lookAt(root.Position, root.Position + nl)
	end

	local function gap(): number
		return rand(BIG_TUNE.gap[1], BIG_TUNE.gap[2])
	end

	local function setPhase(m: Model, b: Brain, phase: string, t: number, dur: number?)
		b.phase = phase
		b.phaseAt = t
		b.until_ = t + (dur or 0)
		m:SetAttribute("BigfootPhase", phase)
	end

	local function litNear(pos: Vector3): boolean
		for _, p in survivors() do
			if p:GetAttribute("FlashlightOn") and not p:GetAttribute("Hidden") then
				local r = rootOf(p)
				if r and (r.Position - pos).Magnitude < LIT_NEAR then
					return true
				end
			end
		end
		return false
	end

	local function dazzler(m: Model, root: BasePart): Player?
		local eye = eyeOf(m, root)
		local facing = flat(root.CFrame.LookVector)
		for _, p in survivors() do
			if p:GetAttribute("FlashlightOn") and onFoot(p) then
				local c = p.Character
				local head = c and c:FindFirstChild("Head")
				local r = rootOf(p)
				if head and head:IsA("BasePart") and r then
					local to = eye - head.Position
					local dist = to.Magnitude
					local toward = flat(head.Position - root.Position)
					if
						dist > 1.5
						and dist < DAZZLE_RANGE * Config.lightReach(p)
						and lookOf(p, r):Dot(to.Unit) > DAZZLE_COS
						and (toward.Magnitude < 1 or facing:Dot(toward.Unit) > 0.2)
						and clearLine(head.Position, eye)
					then
						return p
					end
				end
			end
		end
		return nil
	end

	local function knockDown(p: Player, root: BasePart, force: number, dur: number)
		local r = rootOf(p)
		if not r or not Game.Items then
			return
		end
		local away = flat(r.Position - root.Position)
		away = if away.Magnitude > 0.1 then away.Unit else flat(root.CFrame.LookVector).Unit
		if Game.Items.ragdoll(p, away * force + V3(0, force * 0.42, 0), dur, KNOCK_NAME, "Car") then
			local b = brains[root.Parent :: Model]
			if b then
				b.graceUntil = math.max(b.graceUntil or 0, os.clock() + dur + KNOCK_GRACE)
			end
		end
	end

	local function maul(p: Player, root: BasePart)
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		-- (Mid dodge roll, server/Dodge: its charge ends on nothing.)
		if not h or h.Health <= 0 or (Game.Dodge and Game.Dodge.refuse(p, "Charge")) then
			return
		end
		local b = brains[root.Parent :: Model]
		local def = if b and b.bigger then biggerDef else bigDef
		local dmg = BIG_TUNE.charge * (if b and b.bigger then BIGGER.damage else 1)
		if h.Health - dmg <= 0 and Game.Minions.finisher(root.Parent :: Model, p, true) then
			return
		end
		sfx("N1BigfootMaul", root.Position, { Volume = 1.2, PlaybackSpeed = 0.85 })
		sfx("N1BigfootThud", root.Position, { Volume = 1, PlaybackSpeed = 0.75 })
		Net.Event:FireClient(p, "Bitten", root.Position, dmg)
		if h.Health - dmg <= 0 then
			Net.Event:FireClient(p, "Card", def.killTitle, def.killText, 3)
			Net.Event:FireAllClients("Feed", p.DisplayName .. " " .. def.feedText .. ".")
			p:SetAttribute("DeathCause", def.resultText)
			Game.Minions.leftForDead(root.Parent :: Model, p)
		else
			knockDown(p, root, 52, 1.5)
		end
		h:TakeDamage(dmg)
	end

	-- How many of what it's brought out are still up: all of them, and the shades among them.
	local function calledAlive(): (number, number)
		local n, shades = 0, 0
		for i = #called, 1, -1 do
			local c = called[i]
			if not c.Parent then
				table.remove(called, i)
			elseif c:GetAttribute("MinionState") ~= "Dead" then
				n += 1
				local info = tracked[c]
				if info and info.key == "BigShade" then
					shades += 1
				end
			end
		end
		return n, shades
	end

	-- How many of its own may be up at once (enraged: OWN.rageCalls times as many).
	local function callCap(b: Brain): number
		if b.bigger then
			return BIGGER.cap
		end
		local cap = math.min(CALL_CAP_MAX, BIG_TUNE.cap + (participants() - 1) * CALL_PER_PLAYER)
		return if b.enraged then math.floor(cap * OWN.rageCalls) else cap
	end

	-- How many of its own are up: the first's (and what it called), or the bigger one's shades.
	local function ownUp(b: Brain): number
		if not b.bigger then
			return (calledAlive())
		end
		local n = 0
		for c, info in tracked do
			if info.by == "Bigger" and c.Parent and c:GetAttribute("MinionState") ~= "Dead" then
				n += 1
			end
		end
		return n
	end

	local function mayCall(): boolean
		if not hooks.mayCall then
			return true
		end
		local ok, yes = pcall(hooks.mayCall)
		return ok and yes == true
	end

	-- Its call's answered: `n` out of the trees at `at`, about OWN.mix of them grinners and the rest
	-- shades, with one scream, and they go to look for whoever's nearest (PASSIVE: of its foes).
	local function letOut(at: Vector3, n: number, dbg: boolean?, b: Brain)
		local grinners = math.clamp(math.floor(n * OWN.mix + rng:NextNumber()), 0, n)
		local group: { Model } = {}
		if b.bigger then
			-- (The bigger one's: shades, all of them, and they're its own: by "Bigger".)
			group = Creatures.group("BiggerShade", at, n, 8, nil, { by = "Bigger", debug = dbg })
		else
			for i, key in { "BigGrinner", "BigShade" } do
				local count = if i == 1 then grinners else n - grinners
				if count > 0 then
					for _, c in Creatures.group(key, at, count, 5, nil, { by = "Bigfoot", debug = dbg }) do
						table.insert(group, c)
					end
				end
			end
		end
		if #group == 0 then
			return
		end
		if not b.bigger then
			for _, c in group do
				table.insert(called, c)
			end
		end
		sfx("StalkCrash" .. rng:NextInteger(1, 3), at, {
			Volume = 1.1,
			PlaybackSpeed = 0.8,
			RollOffMode = Enum.RollOffMode.InverseTapered,
			RollOffMinDistance = 12,
			RollOffMaxDistance = 110,
		})
		Game.Minions.scream(group)
		-- (The monster mask: whoever hurt it, what it calls doesn't let be either.)
		for _, c in group do
			Creatures.rouseLike(c, b.model)
		end
		local _, r = nearestFair(b, at, CALL_LURE)
		if r then
			for _, c in group do
				Game.Minions.investigate(c, r.Position)
			end
		end
	end

	-- It stands and roars, as it does to call (phase "Call", CALL_TIME: `think` ends it).
	local function roar(m: Model, b: Brain, t: number, root: BasePart)
		setPhase(m, b, "Call", t, CALL_TIME)
		m:SetAttribute("Frozen", true)
		local tr = b.rearTrack
		if tr then
			tr:Play(0.2, 1, 1.1)
			task.delay(0.5, function()
				if b.phase == "Call" and tr.IsPlaying then
					tr:AdjustSpeed(0)
				end
			end)
		end
		farSfx("N1BigfootRoar", eyeOf(m, root), 1.6, 0.7)
	end

	-- It stands and calls. `force` (debug), or a debug one: whatever the hour and the director's
	-- ceiling (never past its own cap). Returns whether it did, and how many are on their way.
	local function call(m: Model, b: Brain, t: number, root: BasePart, force: boolean?): (boolean, number)
		local dbg = debugOne(m)
		-- (The bigger one's waves aren't the director's to hold: they're what it is.)
		if not (force or dbg or b.bigger) and not mayCall() then
			b.nextCall = t + 10 -- (dawn's coming: nothing new comes out now)
			return false, 0
		end
		local cap = callCap(b)
		local up = ownUp(b)
		if up >= cap or (b.bigger and cap - up < BIGGER.wave) then
			b.nextCall = t + 6 -- (the bigger one: a whole wave or none)
			return false, 0
		end
		-- (PASSIVE: it calls with one of its foes in earshot, not for anyone else. Debug's: anyone.)
		local who, near = nearestFair(if force then nil else b, root.Position, CALL_RANGE, true)
		if not who then
			b.nextCall = t + 4
			return false, 0
		end
		local away = if near then flat(root.Position - near.Position) else flat(-root.CFrame.LookVector)
		local at = spotNear(root.Position, away, CALL_DIST, CALL_CLEAR, nil, dbg)
			or spotNear(root.Position, away, CALL_DIST * 1.5, CALL_CLEAR, nil, dbg)
		if not at then
			b.nextCall = t + 6
			return false, 0
		end
		local n = rng:NextInteger(CALL_SIZE[1], CALL_SIZE[2]) + (if participants() >= 3 then 1 else 0)
		n = math.min(if b.enraged then math.floor(n * OWN.rageCalls) else n, cap - up)
		local fighting = m:GetAttribute("MinionState") == "Chase"
		local g = if fighting then CALL_GAP_FIGHT else CALL_GAP
		if b.bigger then
			n, g = BIGGER.wave, BIGGER.gap
		end
		b.nextCall = t + CALL_TIME + rand(g[1], g[2])
		roar(m, b, t, root)
		if not calledOnce and not b.bigger then
			calledOnce = true
			local pos = root.Position
			task.delay(2.5, function()
				thinkNear(pos, CALL_RANGE + 40, THOUGHT_CALL)
			end)
		end
		task.delay(1, function()
			if m.Parent and m:GetAttribute("MinionState") ~= "Dead" then
				letOut(at, n, dbg, b)
			end
		end)
		return true, n
	end

	local function endCall(m: Model, b: Brain)
		m:SetAttribute("Frozen", false)
		if b.rearTrack and b.rearTrack.IsPlaying then
			b.rearTrack:Stop(0.4)
		end
	end

	-- Up from its second wind, on its feet: it rears up and roars, higher and louder than it has
	-- yet, before it comes (stood as for a call: a torch still rears it, a blow still lands).
	local function rage(m: Model, b: Brain, root: BasePart)
		setPhase(m, b, "Rage", os.clock(), OWN.rageRoar)
		m:SetAttribute("Frozen", true)
		local tr = b.rearTrack
		if tr then
			tr:Play(0.15, 1, 1.3)
			task.delay(0.4, function()
				if b.phase == "Rage" and tr.IsPlaying then
					tr:AdjustSpeed(0)
				end
			end)
		end
		farSfx("N1BigfootRoar", eyeOf(m, root), 2, 0.95)
		sfx("N1BigfootThud", root.Position, { Volume = 1.2, PlaybackSpeed = 0.6 })
		local pos = root.Position
		task.delay(1.2, function()
			thinkNear(pos, 160, THOUGHT_RAGE)
		end)
	end

	local function rear(m: Model, b: Brain, t: number, p: Player?, root: BasePart, dur: number?)
		if b.phase == "Call" or b.phase == "Rage" then
			endCall(m, b)
		end
		setPhase(m, b, "Rear", t, dur or BIG_TUNE.rear)
		b.dazzledBy = p
		b.victim = nil
		m:SetAttribute("Frozen", true)
		local tr = b.rearTrack
		if tr then
			tr:Play(0.2, 1, 0.85)
			task.delay(0.55, function()
				if b.phase == "Rear" and tr.IsPlaying then
					tr:AdjustSpeed(0)
				end
			end)
		end
		sfx("N1BigfootRear", eyeOf(m, root), { Volume = 1.3, PlaybackSpeed = 0.8 })
	end

	local function endRear(m: Model, b: Brain, t: number)
		m:SetAttribute("Frozen", false)
		if b.rearTrack and b.rearTrack.IsPlaying then
			b.rearTrack:Stop(0.45)
		end
		b.immuneUntil = t + BIG_TUNE.immune
	end

	local function windup(m: Model, b: Brain, t: number, p: Player, root: BasePart)
		setPhase(m, b, "Windup", t, WINDUP)
		b.victim = p
		sfx("N1BigfootHuff", root.Position, { Volume = 1.1, PlaybackSpeed = 0.8 })
	end

	local function drive(m: Model, h: Humanoid, speed: number, goal: Vector3)
		task.defer(function()
			if m.Parent and m:GetAttribute("MinionState") ~= "Dead" then
				h.WalkSpeed = speed
				h:MoveTo(goal)
			end
		end)
	end

	local function chargeSpeed(b: Brain): number
		return if b.bigger then BIGGER.charge elseif b.enraged then OWN.rageCharge else BIG_TUNE.speed
	end

	local function charge(m: Model, b: Brain, t: number, root: BasePart, h: Humanoid)
		setPhase(m, b, "Charge", t, CHARGE_TIME)
		local look = flat(root.CFrame.LookVector)
		b.dir = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
		b.from = root.Position
		b.lastPos = root.Position
		b.hit = {}
		sfx("N1BigfootCharge", root.Position, { Volume = 1.3, PlaybackSpeed = 0.75 })
		drive(m, h, chargeSpeed(b), b.from + b.dir * 90)
	end

	local function recover(m: Model, b: Brain, t: number, dur: number, root: BasePart)
		setPhase(m, b, "Recover", t, dur)
		b.nextCharge = t + dur + gap()
		sfx("N1BigfootHuff", root.Position, { Volume = 0.9, PlaybackSpeed = 0.7 })
	end

	local function charging(m: Model, b: Brain, root: BasePart, h: Humanoid, t: number): boolean
		local pos = root.Position
		local moved = flatDist(pos, b.lastPos)
		b.lastPos = pos
		for _, p in survivors() do
			-- (PASSIVE: only one of its foes. It runs past anyone else in its way.)
			if not b.hit[p] and onFoot(p) and fair(b, p) then
				local r = rootOf(p)
				if
					r
					and flatDist(r.Position, pos) < HIT_RADIUS * (if b.bigger then BIGGER.size else 1)
					and math.abs(r.Position.Y - pos.Y) < 7 * (if b.bigger then BIGGER.size else 1)
					and not Clearance.blocked(pos, r.Position) -- (never through a wall)
				then
					b.hit[p] = true
					maul(p, root)
					recover(m, b, t, HIT_RECOVER, root)
					return true
				end
			end
		end
		if t - b.phaseAt > 0.35 and moved < 0.5 then
			sfx("N1TreeCrack", pos + b.dir * 2, { Volume = 0.9, PlaybackSpeed = 1.15 })
			sfx("N1BigfootThud", pos, { Volume = 1.1, PlaybackSpeed = 0.7 })
			recover(m, b, t, STUN, root)
			return true
		end
		-- (Enraged it covers more ground a tick: it looks that much further ahead for a lit house.)
		local speed = chargeSpeed(b)
		if
			flatDist(pos, b.from) >= CHARGE_DIST
			or t >= b.until_
			or (pos - b.home).Magnitude > BIG_LEASH * 1.1
			or refuge(pos + b.dir * 4 * speed / BIG_TUNE.speed) -- (never on into a lit house)
		then
			recover(m, b, t, RECOVER, root)
			return true
		end
		drive(m, h, speed, b.from + b.dir * 90)
		return true
	end

	local function brainOf(m: Model): Brain
		local b = brains[m]
		if not b then
			local t = os.clock()
			b = {
				phase = "Free",
				phaseAt = t,
				until_ = t,
				lastT = t,
				home = m:GetPivot().Position,
				dir = Vector3.zAxis,
				from = Vector3.zero,
				lastPos = Vector3.zero,
				victim = nil,
				dazzledBy = nil,
				lastTarget = nil,
				hit = {},
				nextCharge = t + 2,
				immuneUntil = 0,
				rearTrack = nil,
				graceUntil = nil,
				seekWho = nil,
				seekUntil = 0,
				nextSeek = 0,
				nextCall = t + rand(CALL_FIRST[1], CALL_FIRST[2]),
				down = false,
				enraged = false,
				bigger = false,
				model = m,
				foes = {},
				calm = true,
				wanderTo = nil,
				nextWander = t + rand(1, 3),
			}
			brains[m] = b
		end
		return b
	end

	-- It never turns for home with someone to go for, or to look for: this far from its home, where
	-- it stands is its home. So neither Minions' leash nor its charge's is what ends a chase.
	local function follow(m: Model, b: Brain, root: BasePart)
		if (root.Position - b.home).Magnitude > OWN.follow then
			b.home = root.Position
			Game.Minions.rehome(m, b.home)
		end
	end

	-- PASSIVE: `by` has hurt it (or a debug command says so), and is its foe from now. The first
	-- time, it comes for them at once, roaring (Minions.engage: on its feet, whatever it had heard
	-- or was walking back to), and its next call isn't far off.
	local function provoke(m: Model, b: Brain, by: Player)
		Creatures.rouse(m, by) -- (the monster mask: it doesn't let them be any more, a debug command's too)
		if not passive(b) or not by.Parent or not Game.Survivors.isAlive(by) then
			return
		end
		local t = os.clock()
		local fresh = b.foes[by] == nil
		b.foes[by] = t
		if fresh then
			b.wanderTo = nil
			b.nextCall = math.min(b.nextCall, t + rand(CALL_FIRST[1], CALL_FIRST[2]))
			Game.Minions.engage(m, by)
		end
	end

	-- PASSIVE: it lets `p` be (no longer a foe), and Minions lets go of them too.
	local function letBe(m: Model, b: Brain, p: Player)
		b.foes[p] = nil
		if b.seekWho == p then
			b.seekWho = nil
		end
		if b.victim == p and b.phase == "Windup" then
			b.victim = nil
		end
		Game.Minions.forget(m, p, 0)
	end

	-- PASSIVE, at the top of every think: its foes. The one it's after it still has. One that's dead
	-- or gone, or that it hasn't had in SEEK_TIME, it lets be. It's never after anyone else (whoever
	-- Minions has it on that isn't a foe, it lets go of). With none left it's calm from here: where
	-- it stands is its home, and it wanders (`amble`). True while it's calm.
	local function settle(m: Model, b: Brain, root: BasePart, t: number): boolean
		local after = targetOf(m)
		for p, at in b.foes do
			-- (shunned: the police after them, Keeping clear of the police. Before `after`: it's
			-- no foe of its even while Minions still has it on them.)
			local done = shunned(p) or not p.Parent or not Game.Survivors.isAlive(p)
			if done or (p ~= after and t - at > SEEK_TIME) then
				letBe(m, b, p)
			elseif p == after then
				b.foes[p] = t
			end
		end
		local tid = m:GetAttribute("TargetId")
		local other = if typeof(tid) == "number" and tid ~= 0 then Players:GetPlayerByUserId(tid) else nil
		if other and not b.foes[other] then
			Game.Minions.forget(m, other, 0)
		end
		if b.seekWho and not b.foes[b.seekWho] then
			b.seekWho = nil
		end
		local calm = next(b.foes) == nil
		if calm and not b.calm then
			b.home = root.Position
			Game.Minions.rehome(m, b.home)
			b.lastTarget = nil
			b.wanderTo = nil
			b.nextWander = t + rand(1.5, 3)
			b.nextCall = math.max(b.nextCall, t + rand(OWN.roar[1], OWN.roar[2]))
			Big.sendOff(b, root.Position)
		end
		b.calm = calm
		return calm
	end

	-- Alone till it's provoked (BIGFOOT_ALONE_TILL_PROVOKED), the two halves of it.
	-- It's calm: what it called goes back into the trees, away from it, and is gone (Minions.leave).
	-- Not while another of its kind still has a foe (a debug night's second one): they're that
	-- one's as much. Returns how many went.
	function Big.sendOff(b: Brain, from: Vector3): number
		if not BIGFOOT_ALONE_TILL_PROVOKED then
			return 0
		end
		for _, other in brains do
			if other ~= b and (other.bigger == true) == (b.bigger == true) and next(other.foes) ~= nil then
				return 0
			end
		end
		local by = if b.bigger then "Bigger" else "Bigfoot"
		local n = 0
		for c, info in tracked do
			if info.by == by and c.Parent and c:GetAttribute("MinionState") ~= "Dead" then
				pcall(Game.Minions.leave, c, from)
				n += 1
			end
		end
		Big.sentOff = (Big.sentOff or 0) + n
		return n
	end

	-- The calm one `pos` is within ALONE_CLEAR of (nil: none; the switch off: none).
	local function crowded(pos: Vector3): BasePart?
		if not BIGFOOT_ALONE_TILL_PROVOKED then
			return nil
		end
		for m, b in brains do
			local root = m.PrimaryPart
			if
				root
				and m.Parent
				and passive(b)
				and next(b.foes) == nil
				and m:GetAttribute("MinionState") ~= "Dead"
				and flatDist(root.Position, pos) < ALONE_CLEAR
			then
				return root
			end
		end
		return nil
	end

	-- Where one of `key` bound for `pos` may be put: `pos` itself, unless that's within ALONE_CLEAR
	-- of a calm one: then the ground that far from it, straight out from it through `pos` (a few
	-- bearings either side tried, clear of every calm one, with room to stand, not in a lit house
	-- or the base). nil: none to be had, it isn't put out. Never its own, the one itself, a debug
	-- spawn, the house's or a fixture: those go where they're put.
	function Big.clearOf(key: string, pos: Vector3, opts: any?): Vector3?
		local o = if type(opts) == "table" then opts else nil
		if
			key == "Bigfoot"
			or key == "Bigger"
			or (o and (o.debug == true or o.house or o.fixed or o.by == "Bigfoot" or o.by == "Bigger"))
		then
			return pos
		end
		local root = crowded(pos)
		if not root then
			return pos
		end
		local out = flat(pos - root.Position)
		local bearing = if out.Magnitude > 0.5 then math.atan2(out.Z, out.X) else rng:NextNumber(0, math.pi * 2)
		for _, off in { 0, 20, -20, 45, -45, 80, -80, 120, -120, 180 } do
			local a = bearing + RAD(off)
			local g = ground(root.Position + V3(math.cos(a), 0, math.sin(a)) * (ALONE_CLEAR + 4))
			if g and not crowded(g) and not refuge(g) and not inBase(g) and roomFor(g, CREEP_BOX) then
				Big.moved = (Big.moved or 0) + 1
				return g
			end
		end
		Big.kept = (Big.kept or 0) + 1
		return nil
	end

	-- PASSIVE and calm, with nothing else on (no rear, no roar): it wanders, as Minions wanders one
	-- that's after nobody: a few steps to somewhere near its home, every few seconds. It's walked
	-- from its hold (Minions.walk), so nothing else of Minions' runs meanwhile: it sees nobody, comes
	-- to no noise and bites nobody. Now and then it stands and roars (nothing answers). One that's
	-- in at a lit house's door goes back out. Always true: held.
	local function amble(m: Model, b: Brain, root: BasePart, t: number): boolean
		if t >= b.nextCall then
			b.nextCall = t + CALL_TIME + rand(OWN.roar[1], OWN.roar[2])
			roar(m, b, t, root)
			return true
		end
		-- (Keeping clear of the police: out of the middle of it, at its own pace, and where it's
		-- going is its home.)
		local from = Game.Minions.shunAt(root.Position)
		local house = houseAt(root.Position)
		if house and typeof(house.front) == "CFrame" then
			b.wanderTo = house.front.Position - house.front.LookVector * 8
		elseif from then
			local off = flat(root.Position - from)
			local to = root.Position
				+ (if off.Magnitude > 0.5 then off.Unit else flat(root.CFrame.LookVector).Unit) * 45
			if not refuge(to) then
				b.home = to
				Game.Minions.rehome(m, to)
				b.wanderTo = to
				b.nextWander = t + rand(3, 8)
			end
		elseif t >= b.nextWander then
			b.nextWander = t + rand(3, 8)
			local a = rng:NextNumber(0, math.pi * 2)
			local to = b.home + V3(math.cos(a), 0, math.sin(a)) * rand(4, 18)
			b.wanderTo = if refuge(to) then nil else to
		end
		local to = b.wanderTo
		if to and flatDist(to, root.Position) > 3 then
			Game.Minions.walk(m, to, if from then OWN.speed else nil)
		else
			b.wanderTo = nil
		end
		return true
	end

	local function think(m: Model, t: number): boolean
		local root = m.PrimaryPart
		local h = m:FindFirstChildOfClass("Humanoid")
		if not root or not h then
			return false
		end
		local b = brainOf(m)
		local dt = math.clamp(t - b.lastT, 0, 0.3)
		b.lastT = t
		refreshRays()
		-- (Its def's, set for this one as Minions comes to it: how far it sees, how fast it comes.)
		local def = if b.bigger then biggerDef else bigDef
		def.sight = if litNear(root.Position) then SIGHT_LIT else SIGHT_DARK
		def.speed = if b.bigger then BIGGER.speed elseif b.enraged then OWN.rageSpeed else OWN.speed
		-- (PASSIVE: who it's still after. Calm, what's left below is its warnings: a torch in its
		-- eyes still rears it and it still roars; then it wanders. Held all the while.)
		local calm = passive(b) and settle(m, b, root, t)

		-- A torch in its eyes: it rears up, whatever it was doing.
		if b.phase ~= "Rear" and t >= b.immuneUntil then
			local p = dazzler(m, root)
			if p then
				rear(m, b, t, p, root)
			end
		end

		if b.phase == "Rear" then
			if t < b.until_ then
				return true
			end
			endRear(m, b, t)
			-- (PASSIVE: it only charges the one with the torch if they've hurt it. Else that was a warning.)
			local p = b.dazzledBy
			local r = p and fair(b, p) and onFoot(p) and rootOf(p)
			if p and r and not refuge(r.Position) then
				local d = flatDist(r.Position, root.Position)
				if d >= CHARGE_MIN * 0.6 and d <= CHARGE_MAX + 6 then
					windup(m, b, t, p, root)
					return true
				end
			end
			setPhase(m, b, "Free", t)
		end

		if b.phase == "Call" or b.phase == "Rage" then
			if t < b.until_ then
				local _, r = targetOf(m)
				if r then
					turn(root, r.Position, TURN_RATE * 0.4 * dt)
				end
				return true
			end
			endCall(m, b)
			setPhase(m, b, "Free", t)
		end

		if b.phase == "Windup" then
			local p = b.victim
			local r = p and fair(b, p) and onFoot(p) and rootOf(p)
			if not r then
				setPhase(m, b, "Free", t)
				return calm
			end
			turn(root, r.Position, TURN_RATE * dt)
			if t >= b.until_ then
				charge(m, b, t, root, h)
			end
			return true
		end

		if b.phase == "Charge" then
			return charging(m, b, root, h, t)
		end

		if b.phase == "Recover" then
			if t < b.until_ then
				local _, r = targetOf(m)
				if r and b.until_ - t < 0.7 then
					turn(root, r.Position, TURN_RATE * 0.5 * dt)
				end
				return true
			end
			setPhase(m, b, "Free", t)
		end

		if b.graceUntil and t < b.graceUntil then
			local _, r = targetOf(m)
			if r then
				turn(root, r.Position, TURN_RATE * 0.5 * dt)
			end
			return true
		end

		if calm then
			return amble(m, b, root, t)
		end

		if t >= b.nextCall and call(m, b, t, root) then
			return true
		end

		local p, r = targetOf(m)
		if not p or m:GetAttribute("MinionState") ~= "Chase" then
			b.lastTarget = nil
			-- Following the one it came for, the one it lost or the one who hurt it (as if it heard
			-- them), until it sees someone.
			local who = b.seekWho
			if not who and b.bigger and t >= b.nextSeek then
				-- (The bigger one's never done with the crew: whoever's nearest on foot, out of doors.)
				b.nextSeek = t + SEEK_EVERY
				local bestD = math.huge
				for _, q in survivors() do
					-- (The monster mask: not someone it lets be.)
					local qr = onFoot(q) and not Creatures.letsBe(m, q) and rootOf(q)
					local d = if qr and not refuge(qr.Position) then flatDist(qr.Position, root.Position) else nil
					if d and d < bestD then
						who, bestD = q, d
					end
				end
				b.seekWho, b.seekUntil = who, t + BIGGER.seek
				if who then
					b.nextSeek = 0
				end
			end
			if who and t >= b.seekUntil then
				b.seekWho = nil
			elseif who and t >= b.nextSeek then
				b.nextSeek = t + SEEK_EVERY
				follow(m, b, root)
				local wr = onFoot(who) and rootOf(who)
				if wr and (b.bigger or flatDist(wr.Position, b.home) < BIG_LEASH) and not refuge(wr.Position) then
					Game.Minions.investigate(m, wr.Position)
				else
					b.seekWho = nil -- (hidden, in the car, somewhere safe, or too far: it stops)
				end
			end
			return false
		end
		-- (Out of its sight, they aren't rid of it: it goes on looking for them, SEEK_TIME from now.)
		b.seekWho, b.seekUntil = p, t + (if b.bigger then BIGGER.seek else SEEK_TIME)
		if r and refuge(r.Position) then
			Game.Minions.forget(m, p, GIVE_UP)
			return false
		end
		if riding(p) then
			-- Never anyone in a car: it stands and watches them go.
			if r and (r.Position - root.Position).Magnitude < (def.sight or SIGHT_DARK) * 1.6 + 2 then
				if clearLine(root.Position, r.Position) then
					turn(root, r.Position, TURN_RATE * 0.5 * dt)
				end
				return true
			end
			return false
		end
		follow(m, b, root)
		if b.lastTarget ~= p then
			b.lastTarget = p
			b.nextCharge = math.max(b.nextCharge, t + 1.6)
		end
		if r and t >= b.nextCharge then
			local d = flatDist(r.Position, root.Position)
			if
				d >= CHARGE_MIN
				and d <= CHARGE_MAX
				and (root.Position - b.home).Magnitude < BIG_LEASH
				and clearLine(root.Position, r.Position)
			then
				windup(m, b, t, p, root)
				return true
			end
		end
		return false
	end

	local function bigHold(m: Model, t: number): boolean
		threshold(m)
		local ok, res = pcall(think, m, t)
		if not ok then
			if os.clock() - lastWarn > 5 then
				lastWarn = os.clock()
				warn("[Career/Creatures] bigfoot:", res)
			end
			return false
		end
		return res == true
	end

	-- Hurt, it never backs off (a bullet used to send it running, one time in five): whoever did
	-- it, seen or not, it comes looking for, as it does for the one it came for. (PASSIVE: this is
	-- what sets it on anyone at all. A hurt that's nobody's, or a dead man's fire, sets it on no one.)
	local function bigHurt(m: Model, by: Player?, _opts: { [string]: any }?)
		local b = brains[m]
		if b and by then
			provoke(m, b, by)
			if not fair(b, by) then
				return
			end
			b.seekWho = by
			b.seekUntil = os.clock() + SEEK_TIME
			b.nextSeek = 0
		end
	end

	local function attachBig(m: Model)
		local b = brainOf(m)
		m:SetAttribute("BigfootPhase", b.phase)
		m:SetAttribute("BigfootEnraged", b.enraged)
		m.Destroying:Connect(function()
			brains[m] = nil
		end)
		local h = m:FindFirstChildOfClass("Humanoid")
		local animator = h and h:FindFirstChildOfClass("Animator")
		if animator and REAR_ANIM ~= "" and m:GetAttribute("AnimRig") == "Enemy" then
			local a = Instance.new("Animation")
			a.AnimationId = REAR_ANIM
			local ok, tr = pcall(function()
				return animator:LoadAnimation(a)
			end)
			if ok and tr then
				tr.Priority = Enum.AnimationPriority.Action
				tr.Looped = false
				b.rearTrack = tr
			end
		end
		m:GetAttributeChangedSignal("KillBeat"):Connect(function()
			local tr = b.rearTrack
			local beat = m:GetAttribute("KillBeat")
			if not tr or typeof(beat) ~= "string" then
				return
			end
			if string.find(beat, "^lift") or string.find(beat, "^wind") then
				tr:Play(0.12, 1, 1.5)
				task.delay(0.3, function()
					if tr.IsPlaying and m:GetAttribute("KillBeat") == beat then
						tr:AdjustSpeed(0)
					end
				end)
			elseif tr.IsPlaying then
				tr:Stop(if string.find(beat, "^slam") then 0.05 else 0.3)
			end
		end)
		m:GetAttributeChangedSignal("KillAt"):Connect(function()
			if m:GetAttribute("KillAt") == nil and b.rearTrack and b.rearTrack.IsPlaying and b.phase ~= "Rear" then
				b.rearTrack:Stop(0.3)
			end
		end)
		m:GetAttributeChangedSignal("BiteAt"):Connect(function()
			if m:GetAttribute("MinionState") == "Dead" or rng:NextNumber() > KNOCK then
				return
			end
			local p = targetOf(m)
			local root = m.PrimaryPart
			if not p or not root or not onFoot(p) or not fair(b, p) then
				return
			end
			local r = rootOf(p)
			local ph = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			local reach = (if b.bigger then biggerDef else bigDef).reach or 5
			-- (The bigger one's root is BIGGER.rise over their head: across the ground, as Minions' bite.)
			local off = if r then r.Position - root.Position else Vector3.zero
			if b.bigger and off.Y < 0 then
				off = V3(off.X, math.min(0, off.Y + BIGGER.rise), off.Z)
			end
			if r and ph and ph.Health > 0 and off.Magnitude < reach + 2 then
				knockDown(p, root, 34, 1.1)
			end
		end)
	end

	local function bigFallen(m: Model, killer: Player?)
		local b = brains[m]
		if b then
			-- (PASSIVE: the blow that puts it down never reaches onHurt. Whoever landed it is a foe.)
			if killer then
				provoke(m, b, killer)
			end
			if b.phase == "Call" then
				endCall(m, b)
			end
			m:SetAttribute("Frozen", false)
			if b.rearTrack and b.rearTrack.IsPlaying then
				b.rearTrack:Stop(0.1)
			end
			setPhase(m, b, "Free", os.clock())
			b.down = true
			b.victim = nil
			b.seekWho = nil
			b.graceUntil = nil
		end
		local root = m.PrimaryPart
		if root then
			local pos = root.Position
			task.delay(2.5, function()
				thinkNear(pos, 160, THOUGHT_DEAD)
			end)
		end
	end

	local function bigRising(m: Model)
		local root = m.PrimaryPart
		if not root then
			return
		end
		local t = os.clock()
		local b = brainOf(m)
		b.down = false
		-- Up from this, it's enraged for the rest of its life (OWN's rage*).
		b.enraged = true
		m:SetAttribute("BigfootEnraged", true)
		setPhase(m, b, "Free", t)
		b.immuneUntil = 0
		local up = t + RISE_HEAVE + OWN.rageRoar -- (on its feet, and done roaring)
		b.nextCharge = up + 2
		b.nextCall = up + rand(5, 9)
		-- (PASSIVE: the nearest of those who've hurt it, as Minions gets it up at one of them: `prey`.)
		local who = nearestFair(b, root.Position, 250)
		if who then
			b.seekWho = who
			b.seekUntil = up + SEEK_TIME
			b.nextSeek = t + RISE_HEAVE + 0.5
		end
		sfx("N1BigfootRear", root, { Volume = 1.3, PlaybackSpeed = 0.6 })
		task.delay(RISE_HEAVE * 0.6, function()
			if m.Parent then
				farSfx("N1BigfootRoar", eyeOf(m, root), 1.7, 0.62)
			end
		end)
		local pos = root.Position
		task.delay(0.9, function()
			thinkNear(pos, 130, THOUGHT_RISE)
		end)
		task.delay(RISE_HEAVE, function()
			if brains[m] == b and not b.down and m.Parent and m:GetAttribute("MinionState") ~= "Dead" then
				rage(m, b, root)
			end
		end)
	end

	function defs.Bigfoot(): { [string]: any }
		bigDef = {
			alias = "Bigfoot", -- (the car throws itself off it: FreeCar's BIG kinds)
			carProof = true,
			build = EnemyRig.builder("Bigfoot"),
			onSpawn = function(m: Model)
				attachBig(m)
				local hum = m:FindFirstChildOfClass("Humanoid")
				if hum then
					hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
				end
				EnemyRig.animate(m, { lookIdle = true, rises = true })
			end,
			health = BIG_TUNE.health * OWN.health,
			speed = OWN.speed, -- (OWN.rageSpeed once it's enraged: `think` sets it)
			wander = 4.5,
			sight = SIGHT_DARK,
			ownLight = true,
			sightRange = outdoorSight,
			hearing = 0.9,
			reach = 5.2,
			damage = BIG_TUNE.bite,
			biteCooldown = 1.8,
			knock = 0,
			knockback = 0.1,
			stagger = 0.3,
			poise = 1.8,
			finisher = (N1Bigfoot and N1Bigfoot.KILL) or { reach = 3.6, time = 2.4, lift = 3, throw = 90 },
			shriek = 100,
			answersShriek = function(): boolean
				return false
			end,
			drops = { ammo = { 1, 4, 5 }, coins = { 1, 6, 10 } },
			reward = 3,
			leash = BIG_LEASH,
			-- PASSIVE: it picks out nobody but its foes (Minions' sight, and who it gets up at), its
			-- bite lands on nobody else (true: nothing does), and a kill doesn't send it off for good:
			-- it goes back to wandering. (Not PASSIVE: anyone's fair, and it leaves as it did.)
			prey = function(m: Model, p: Player): boolean
				return fair(brains[m], p)
			end,
			onBite = function(m: Model, p: Player): boolean
				return not fair(brains[m], p)
			end,
			stays = if PASSIVE then true else nil,
			voice = 0.8,
			sounds = { Alert = "N1BigfootRoar", Bite = "N1BigfootMaul", Hit = "N1BigfootHurt", Die = "N1BigfootDie" },
			warn = {
				range = 120,
				near = 18,
				rustle = { "StalkRustle1", "StalkRustle2", "StalkRustle3", "StalkRustle4" },
				step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
				brush = { "StalkBrush1", "StalkBrush2", "StalkBrush3" },
				crack = { "StalkCrack1", "StalkCrack2", "StalkCrack3", "StalkCrack4", "TwigSnap" },
				run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
				crackChance = 0.4,
				pitch = 0.7,
				volume = 1.15,
			},
			inspect = {
				"It's real. Nobody's ever going to believe this.",
				"Its hands are almost human.",
			},
			killTitle = "TOO BIG TO RUN FROM",
			killText = if PASSIVE
				then "It would have let you walk by. You hit it first."
				else "It called them all night. You followed the sound.",
			feedText = "was torn apart by something huge in the trees",
			resultText = "Torn apart behind the houses",
			rewardName = "bigfoot",
			agent = { AgentRadius = 1.8, AgentHeight = 9.5, AgentCanJump = false },
			hold = bigHold,
			onHurt = bigHurt,
			secondWind = {
				after = RISE_AFTER,
				health = RISE_HEALTH,
				heave = RISE_HEAVE,
				onFall = bigFallen,
				onRise = bigRising,
			},
			onDeath = function(m: Model, killer: Player?)
				brains[m] = nil
				local root = m.PrimaryPart
				if root then
					local pos = root.Position
					task.delay(2.5, function()
						thinkNear(pos, 160, THOUGHT_DEAD)
					end)
				end
				-- (Dead for good: the bigger one's on its way. BIGGER_ONE.)
				Big.firstDied(m, killer)
			end,
		}
		return bigDef
	end

	-- The bigger one (BIGGER_ONE, BIGGER: the top of this block) ----------------------------------------
	-- The first one's def with its own numbers, on the same brain (`think`, with Brain.bigger): the
	-- same body at BIGGER.size (EnemyRig scales its reach for the walls with it), no second wind,
	-- not passive (BIGGER.passive), and what it calls is shades only, a wave at a time. Its alias is
	-- the first's, "Bigfoot": a car throws itself off it and a scooter does it nothing, as the first.
	function defs.Bigger(): { [string]: any }
		local first = bigDef
		local spec = EnemyRig.SPECS.Bigfoot
		local k = BIGGER.size
		local def = table.clone(first)
		def.alias = "Bigfoot"
		def.carProof = true
		def.build = EnemyRig.builder("Bigfoot", {
			scale = spec.scale * k,
			root = if spec.root then spec.root * k else nil,
		})
		def.onSpawn = function(m: Model)
			brainOf(m).bigger = true
			first.onSpawn(m)
		end
		def.health = first.health * BIGGER.health
		def.speed = BIGGER.speed
		def.wander = 6
		def.reach = first.reach * BIGGER.reach
		def.rise = BIGGER.rise
		-- (It's after the crew wherever they are: `think` has it follow them. Nothing else it hears
		-- pulls it off them: an engine left running by the road had it standing by the car, 2026-12-14.)
		def.hearing = 0
		def.damage = first.damage * BIGGER.damage
		def.poise = first.poise * 2
		def.secondWind = nil
		def.stays = true -- (there till it's dead or the heist's over, whoever it's killed: Big.lifeLost)
		def.reward = first.reward * BIGGER.reward
		def.drops = {}
		for name, roll in first.drops do
			def.drops[name] = { roll[1], roll[2] * BIGGER.reward, roll[3] * BIGGER.reward }
		end
		def.voice = 0.6
		def.warn = table.clone(first.warn)
		def.warn.range = 170
		def.warn.near = 30
		def.warn.step = { "N1BigfootThud" }
		def.warn.pitch = 0.5
		def.warn.volume = 1.4
		def.agent = { AgentRadius = 1.8 * k, AgentHeight = 9.5 * k, AgentCanJump = false }
		-- (Its kill: the first's holds, as far off the ground and out in front as its arms are.)
		local kill = first.finisher
		if type(kill) == "table" then
			local big = table.clone(kill)
			big.reach = (kill.reach or 3.6) * k
			if type(kill.lift) == "number" then
				big.lift = kill.lift * k
			end
			if type(kill.sequence) == "table" then
				big.sequence = {}
				for i, key in kill.sequence do
					local c = table.clone(key)
					if typeof(c.to) == "CFrame" then
						local at = c.to.Position
						c.to = (c.to - at) + V3(at.X * k, if at.Y > 2 then at.Y * k else at.Y, at.Z * k)
					end
					big.sequence[i] = c
				end
			end
			def.finisher = big
		end
		def.inspect = {
			"Twice the size of the other one. That one really was a baby.",
			"I'm not telling anyone about this. Nobody would believe the first one.",
		}
		def.killTitle = "THE LAST ONE WAS A BABY"
		def.killText = if BIGGER.passive
			then "It would have let you walk by. You hit it first."
			else "You killed the small one. This one came to see who did."
		def.feedText = "was torn apart by the bigger one"
		def.resultText = "Torn apart by the bigger one"
		def.onDeath = function(m: Model, _killer: Player?)
			brains[m] = nil
			local root = m.PrimaryPart
			local pos = if root then root.Position else nil
			-- Its shades go with it: off into the dark, and gone (as the king's pack at its death).
			for c, info in tracked do
				if info.by == "Bigger" and c.Parent and c:GetAttribute("MinionState") ~= "Dead" then
					pcall(Game.Minions.leave, c, pos)
				end
			end
			if pos then
				task.delay(2.5, function()
					thinkNear(pos, 200, BIGGER.dead)
				end)
			end
		end
		biggerDef = def
		return def
	end

	-- One of the bigger one's shades: one of the first's (defs.BigShade: it brings nobody, it never
	-- comes straight), quicker than anything else out here (BIGGER.shade).
	function defs.BiggerShade(): { [string]: any }
		local def = defs.BigShade()
		local q = Creatures.QUICK
		def.speed = math.max(q.called, q.summoned) * BIGGER.shade
		if type(def.stalk.speed) == "number" then
			def.stalk.speed *= BIGGER.shade
		end
		def.stalk.perTarget = BIGGER.cap -- (every one of them, on one of you)
		def.inspect = {
			"It was quicker than the others. It came with the big one.",
			"Nothing under the mask. There never is.",
		}
		def.killText = "There were too many of them, and they were too quick."
		def.feedText = "was taken by the bigger one's shades"
		def.resultText = "Taken by the bigger one's shades"
		return def
	end

	-- The bigger one, out of the trees BIGGER.dist from `who` (away from the town, out of their
	-- sight where it can be): a roar lower and louder than the first's, trees going over, and what
	-- whoever's near makes of it (BIGGER.lines). It comes for `who` and whoever's with them
	-- (BIGGER.passive: it doesn't; it wanders where it's put), and its first wave isn't far behind.
	-- (`dbg`: a debug spawn, in the base camp too.)
	function Creatures.bigger(who: Player, dist: number?, dbg: boolean?): Model?
		local r = rootOf(who)
		if not r then
			return nil
		end
		local centre = V3(4000, 0, 0)
		local houses = (map and map.Houses) or {}
		if #houses > 0 then
			local sum = Vector3.zero
			for _, h in houses do
				sum += if typeof(h.front) == "CFrame" then h.front.Position else Vector3.zero
			end
			centre = sum / #houses
		end
		local away = flat(r.Position - centre)
		local base = dist or BIGGER.dist
		local box = BIG_BOX * BIGGER.size
		for _, k in { 1, 1.3, 0.75, 0.5 } do
			local at = spotNear(r.Position, away, base * k, math.min(BIGGER.clear, base * k * 0.6), box, dbg)
			if at then
				local m = Creatures.spawnOne("Bigger", at, r.Position, { debug = dbg })
				if m then
					local t = os.clock()
					local b = brainOf(m)
					b.bigger = true
					b.home = at
					b.nextCall = t + BIGGER.first
					if not BIGGER.passive then
						b.seekWho = who
						b.seekUntil = t + BIGGER.seek
						b.nextSeek = t + 2.5
					end
					farSfx("N1BigfootRoar", at + V3(0, 14, 0), 2.4, 0.45)
					sfx("N1BigfootThud", at, { Volume = 2, PlaybackSpeed = 0.45, RollOffMaxDistance = 400 })
					for i, wait in { 0.5, 1.1, 1.6 } do
						task.delay(wait, function()
							farSfx("N1TreeCrack", at + V3(0, 4, 0), 1.3, 0.9 - i * 0.12)
						end)
					end
					local line = BIGGER.lines[rng:NextInteger(1, #BIGGER.lines)]
					task.delay(3, function()
						thinkNear(at, 600, line)
					end)
				end
				return m
			end
		end
		return nil
	end

	-- The first one's dead for good (its def's onDeath): BIGGER.beat seconds on the bigger one comes
	-- for whoever killed it (else whoever's nearest where it fell), once a heist. Nowhere to put it:
	-- again in a while, a few times. (A debug one's death brings a debug one: the base camp too.)
	function Big.firstDied(m: Model, killer: Player?)
		if not BIGGER_ONE or bigger.done then
			return
		end
		bigger.done = true
		local night = bigger.night
		local dbg = debugOne(m)
		local root = m.PrimaryPart
		local fell = if root then root.Position else Vector3.zero
		task.spawn(function()
			for _ = 1, 4 do
				task.wait(BIGGER.beat)
				if night ~= bigger.night or not Game then
					return
				end
				local who = if killer and killer.Parent and rootOf(killer) then killer else (nearest(fell, 1e5, true))
				if who and Creatures.bigger(who, nil, dbg) then
					return
				end
			end
		end)
	end

	-- The big one, in the trees about `dist` (ARRIVE_DIST) from `who`, away from the town, out of
	-- their sight where it can be: it roars, a tree cracks far off, and it comes looking for them
	-- (PASSIVE: it doesn't; it wanders where it's put). (`dbg`: a debug spawn, in the base camp too.)
	function Creatures.bigfoot(who: Player, dist: number?, dbg: boolean?): Model?
		local r = rootOf(who)
		if not r then
			return nil
		end
		local centre = V3(4000, 0, 0)
		local houses = (map and map.Houses) or {}
		if #houses > 0 then
			local sum = Vector3.zero
			for _, h in houses do
				sum += if typeof(h.front) == "CFrame" then h.front.Position else Vector3.zero
			end
			centre = sum / #houses
		end
		local away = flat(r.Position - centre)
		local base = dist or ARRIVE_DIST
		for _, k in { 1, 1.4, 0.8 } do
			local at = spotNear(r.Position, away, base * k, math.min(ARRIVE_CLEAR, base * k * 0.7), BIG_BOX, dbg)
			if at then
				local m = Creatures.spawnOne("Bigfoot", at, r.Position, { debug = dbg })
				if m then
					local t = os.clock()
					local b = brainOf(m)
					b.home = at
					-- (PASSIVE: it's there, and that's all. It doesn't come looking for them.)
					if not PASSIVE then
						b.seekWho = who
						b.seekUntil = t + SEEK_TIME
						b.nextSeek = t + 2.5
					end
					farSfx("N1BigfootRoar", at + V3(0, 7, 0), 1.4, 0.65)
					task.delay(0.6, function()
						farSfx("N1TreeCrack", at + V3(0, 4, 0), 1, 0.9)
					end)
					task.delay(3, function()
						thinkNear(at, 220, THOUGHT_ARRIVE)
					end)
				end
				return m
			end
		end
		return nil
	end

	-- Is the big one out there (on its feet, or playing dead)?
	function Creatures.bigfootOut(): boolean
		for m, b in brains do
			if m.Parent and (m:GetAttribute("MinionState") ~= "Dead" or b.down) then
				return true
			end
		end
		return false
	end

	-- Driven into (FreeCar.onBigHit: the car's already thrown): the big one rears up and roars at it.
	function Creatures.carHit(model: Model, car: Model?): boolean
		local b = brains[model]
		local root = model.PrimaryPart
		if not b or b.down or not root or model:GetAttribute("MinionState") == "Dead" then
			return false
		end
		local t = os.clock()
		if car and car.Parent then
			turn(root, car:GetPivot().Position, math.pi)
		end
		rear(model, b, t, nil, root, SHOVE_TIME)
		task.delay(0.25, function()
			if model.Parent then
				farSfx("N1BigfootRoar", eyeOf(model, root), 1.8, 0.6)
			end
		end)
		return true
	end

	-- What it calls -----------------------------------------------------------------------------------

	-- As quick as the quickest grinner out here goes (QUICK, below: the teacher's, the king's).
	local function quickest(): number
		local q = Creatures.QUICK
		return math.max(q.called, q.summoned)
	end

	-- How one of its shades comes at you (the user: "those fast shadow creeps that are
	-- unpredictable"). A shade trails you out of sight and then runs straight in, like anything
	-- else. This one, once it's after someone (Minions' Chase) between WEAVE.close and WEAVE.far of
	-- it, breaks its run every WEAVE.gap seconds with one of three things, picked by chance, for a
	-- random while: a cut across to one side (closing still, at an angle, and more often than not to
	-- the other side from the last), a burst straight in, quicker than it runs, or a dead stop.
	-- Between them it's Minions' own run at you, and inside WEAVE.close it just comes (a hold
	-- doesn't bite). Cheap: no rays of its own. A cut or a burst is Minions.walk from its hold, the
	-- one moveTo its chase would have made that tick, to somewhere else.
	type Weave = { move: string?, until_: number, next: number, side: number, angle: number, pace: number }
	local weaves: { [Model]: Weave } = {}

	local function weave(model: Model, t: number): boolean
		local root = model.PrimaryPart
		local p, pr = targetOf(model)
		if not root or not p or not pr or model:GetAttribute("MinionState") ~= "Chase" or not onFoot(p) then
			weaves[model] = nil
			return false
		end
		local w = weaves[model]
		if not w then
			w = {
				move = nil,
				until_ = 0,
				next = t + rand(WEAVE.first[1], WEAVE.first[2]),
				side = if rng:NextNumber() < 0.5 then 1 else -1,
				angle = 0,
				-- (The bigger one's are that much quicker in their cuts and bursts too.)
				pace = if tracked[model] and tracked[model].key == "BiggerShade" then BIGGER.shade else 1,
			}
			weaves[model] = w
		end
		local to = flat(pr.Position - root.Position)
		local dist = to.Magnitude
		if dist < WEAVE.close or dist > WEAVE.far then
			w.move = nil
			return false
		end
		if w.move and t >= w.until_ then
			w.move = nil
			w.next = t + rand(WEAVE.gap[1], WEAVE.gap[2])
		end
		if not w.move then
			if t < w.next then
				return false
			end
			local roll = rng:NextNumber()
			local move, span = "stop", WEAVE.stop
			if roll < WEAVE.cut[1] then
				move, span = "cut", WEAVE.cut
			elseif roll < WEAVE.cut[1] + WEAVE.burst[1] then
				move, span = "burst", WEAVE.burst
			end
			w.move = move
			w.until_ = t + rand(span[2], span[3])
			if move == "cut" then
				if rng:NextNumber() < WEAVE.flip then
					w.side = -w.side
				end
				w.angle = RAD(rand(WEAVE.angle[1], WEAVE.angle[2])) * w.side
			end
		end
		if w.move == "cut" then
			local goal = root.Position + CFrame.Angles(0, w.angle, 0):VectorToWorldSpace(to.Unit) * WEAVE.step
			if refuge(goal) then
				w.move = nil -- (never a cut in at a lit house's door, or the truck's: it runs on)
				return false
			end
			Game.Minions.walk(model, goal, quickest() * w.pace * WEAVE.cutSpeed)
		elseif w.move == "burst" then
			Game.Minions.walk(model, pr.Position, quickest() * w.pace * WEAVE.burstSpeed)
		else
			task.defer(face, root, pr.Position)
		end
		return true
	end

	-- One of its grinners: the king's (defs.Summoned: quick, frail, and it doesn't hang back), as
	-- quick as any grinner out here goes.
	function defs.BigGrinner(): { [string]: any }
		local def = defs.Summoned()
		def.speed = quickest()
		def.stalk.perTarget = CALL_CAP_MAX * OWN.rageCalls -- (every one it has up, on one of you)
		def.inspect = {
			"It came when the big one roared.",
			"Still grinning. It ran the whole way here.",
		}
		def.killText = "It roared, and they came running."
		def.feedText = "was run down by what the thing in the trees called"
		def.resultText = "Run down by what it called"
		return def
	end

	-- One of its shades: one of a shade's four (defs.ShadeKin: the same thing, a little frailer), as
	-- quick as its grinners. It brings nobody: it isn't an original (Creatures.shade's), and a hit
	-- on it, or its death, calls nothing. It trails as the king's grinners do (defs.Summoned's
	-- stalk: it doesn't hang back, and a beam brings it on instead of driving it off), and it never
	-- comes straight (`weave`).
	function defs.BigShade(): { [string]: any }
		local def = defs.ShadeKin()
		def.onHurt = nil -- (as ShadeKin has them: nobody comes, whoever hurts it)
		def.onDeath = nil
		def.speed = quickest()
		def.drops = { coins = { 0.3, 1, 3 } }
		local pack = defs.Summoned().stalk
		for _, key in { "speed", "far", "near", "closeTime", "patience", "spot", "bold" } do
			def.stalk[key] = pack[key]
		end
		def.stalk.onRepel = nil
		def.stalk.perTarget = CALL_CAP_MAX * OWN.rageCalls
		def.hold = guarded(weave)
		def.inspect = {
			"It never once came straight at me.",
			"The mask's split. There's nothing under it but more of the black.",
		}
		def.killText = "You never saw which way it was coming."
		def.feedText = "was taken by what the thing in the trees called"
		def.resultText = "Taken by what it called"
		return def
	end

	-- Debug -------------------------------------------------------------------------------------------

	-- The big one nearest `from` that's in the world (up, or playing dead), and its brain.
	local function nearestBig(from: Vector3): (Model?, Brain?)
		local best, bestB, bestD = nil, nil, math.huge
		for m, b in brains do
			local root = m.PrimaryPart
			if m.Parent and root and (b.down or m:GetAttribute("MinionState") ~= "Dead") then
				local dist = (root.Position - from).Magnitude
				if dist < bestD then
					best, bestB, bestD = m, b, dist
				end
			end
		end
		return best, bestB
	end

	-- What it's doing, in a line: its state and phase, who it's after (or looking for; PASSIVE: or
	-- that it's passive, after nobody, else its foes and the seconds till it lets each be), how far
	-- off, its health, whether it's enraged (and the speeds that go with that), how many of its own
	-- are up of how many it may have, by kind, and its next call (passive: its next roar).
	local function report(m: Model, b: Brain, from: Vector3): string
		local t = os.clock()
		local root = m.PrimaryPart
		local who = targetOf(m)
		local hp, full = Game.Minions.healthOf(m)
		local up, shades = calledAlive()
		if b.bigger then
			up = ownUp(b)
			shades = up
		end
		local held = not debugOne(m) and not b.bigger and not mayCall()
		local grudges = {}
		for p, at in b.foes do
			table.insert(grudges, string.format("%s %ds", p.Name, math.max(0, math.ceil(at + SEEK_TIME - t))))
		end
		table.sort(grudges)
		local quiet = passive(b) and #grudges == 0
		local mood = if not passive(b)
			then ""
			elseif quiet then "PASSIVE (after nobody): "
			else string.format("PROVOKED (foes: %s): ", table.concat(grudges, ", "))
		return string.format(
			"%s: %s%s, phase %s, %s, %.0f studs off · hp %s/%.0f · enraged %s (chase %.1f, charge %.0f)"
				.. " · %d/%d of its own up (%d grinners, %d shades) · next %s %s%s",
			if b.bigger then "the BIGGER one" else "big one",
			mood,
			if b.down
				then string.format(
					"playing dead (up in %.1fs, enraged from then)",
					math.max(0, b.phaseAt + RISE_AFTER - t)
				)
				elseif not hp then "getting up"
				else tostring(m:GetAttribute("MinionState")),
			b.phase,
			if who then "after " .. who.Name elseif b.seekWho then "looking for " .. b.seekWho.Name else "after nobody",
			if root then (root.Position - from).Magnitude else 0,
			if hp then string.format("%.1f", hp) else "-",
			full or BIG_TUNE.health * OWN.health,
			if b.enraged then "YES" else "no",
			if b.bigger then BIGGER.speed elseif b.enraged then OWN.rageSpeed else OWN.speed,
			chargeSpeed(b),
			up,
			callCap(b),
			up - shades,
			shades,
			if quiet then "roar (nothing answers)" else "call",
			if b.down then "-" elseif t >= b.nextCall then "now" else string.format("in %ds", math.ceil(b.nextCall - t)),
			if held and not quiet then " (held: not the heist, 06:00 on, or the night's full)" else ""
		)
	end

	-- night bigfoot [down | call | shoot [n] | provoke | calm] (Creatures.debug): the big one nearest
	-- you (night career spawn bigfoot puts one out). No argument: what it's doing (`report`: PASSIVE
	-- or PROVOKED and by whom first). down: it's killed where it stands. The first time it only plays
	-- dead, and it's up RISE_AFTER seconds on, enraged; the second is for good. call: it calls now,
	-- whatever its timer, the hour, the director's ceiling and its mood (never past its own cap).
	-- shoot [n]: n pistol rounds into it from where you stand (2 each, as server/Gun's land: 5 by
	-- default), what used to send it running one time in five; then what it's doing half a second
	-- on. PASSIVE, down and shoot are yours: they make you its foe, as a real blow does. provoke:
	-- you're its foe with no blow landed (it comes for you). calm: it lets everyone be, now.
	-- The bigger one (BIGGER_ONE): kill: the one nearest you dies for good, now, its second wind
	-- spent (the first's death brings the bigger one BIGGER.beat seconds on, once a heist; the
	-- bigger one's sends its shades off). bigger [dist]: the bigger one comes out of the trees for
	-- you now, whatever's been out this heist (a debug spawn: the base camp too).
	-- near [studs]: what's up within that far of it (120), its own and the rest, by kind and what
	-- each is doing; BIGFOOT_ALONE_TILL_PROVOKED and what it's done this heist. crowd [studs]: two
	-- creeps for a spot that far from it (20), put out as the night would, and where they came out.

	-- (debug) Everything up within `radius` of `pos`, a big one's spot: its own, and the rest.
	function Big.near(pos: Vector3, radius: number): string
		local lists: { { [string]: number } } = { {}, {} }
		local counts = { 0, 0 }
		for c, info in tracked do
			local cr = c.PrimaryPart
			if
				cr
				and c.Parent
				and info.key ~= "Bigfoot"
				and info.key ~= "Bigger"
				and c:GetAttribute("MinionState") ~= "Dead"
				and flatDist(cr.Position, pos) <= radius
			then
				local i = if info.by == "Bigfoot" or info.by == "Bigger" then 1 else 2
				local label = info.key .. " " .. tostring(c:GetAttribute("MinionState"))
				lists[i][label] = (lists[i][label] or 0) + 1
				counts[i] += 1
			end
		end
		local text = {}
		for i, list in lists do
			local rows = {}
			for label, n in list do
				table.insert(rows, n .. " " .. label)
			end
			table.sort(rows)
			text[i] = if #rows > 0 then " [" .. table.concat(rows, ", ") .. "]" else ""
		end
		return string.format(
			"BIGFOOT_ALONE_TILL_PROVOKED %s (clear %d) · within %d of it: %d of its own%s, %d others%s"
				.. " · this heist: %d of its own sent off, %d spots moved out, %d not put out",
			tostring(BIGFOOT_ALONE_TILL_PROVOKED),
			ALONE_CLEAR,
			radius,
			counts[1],
			text[1],
			counts[2],
			text[2],
			Big.sentOff or 0,
			Big.moved or 0,
			Big.kept or 0
		)
	end

	function Big.debug(player: Player, arg: any, extra: any): string
		local r = rootOf(player)
		if not r then
			return "no body"
		end
		local what, count = string.match(string.lower(tostring(arg or "")), "^(%a*)%s*(%d*)")
		if what == "bigger" then
			local big = Creatures.bigger(player, tonumber(count) or tonumber(extra), true)
			return if big
				then string.format(
					"the bigger one's out of the trees (%s) · first wave in %.1fs",
					if BIGGER_ONE then "BIGGER_ONE on" else "BIGGER_ONE is off: only this command brings it",
					BIGGER.first
				)
				else "nowhere to put it"
		end
		local m, b = nearestBig(r.Position)
		local root = m and m.PrimaryPart
		if not m or not b or not root then
			return "big one: not out (night spawn bigfoot)"
		end
		if what == "near" then
			return Big.near(root.Position, tonumber(count) or 120) .. " · " .. report(m, b, r.Position)
		end
		if what == "crowd" then
			-- (Two creeps bound for a spot that far from it, on your side of it, put out as the
			-- night puts anything out: no debug flag. Where each came out.)
			local far = tonumber(count) or 20
			local dir = flat(r.Position - root.Position)
			dir = if dir.Magnitude > 0.5 then dir.Unit else Vector3.xAxis
			local aim = root.Position + dir * far
			local came = {}
			for _, c in Creatures.group("Creep", ground(aim) or aim, 2, 4, nil, nil) do
				local cr = c.PrimaryPart
				table.insert(came, if cr then string.format("%.0f", flatDist(cr.Position, root.Position)) else "?")
			end
			return string.format(
				"two creeps for a spot %d studs from it: %s · %s",
				far,
				if #came > 0 then "out " .. table.concat(came, " and ") .. " studs from it" else "not put out",
				Big.near(root.Position, 120)
			)
		end
		if what == "kill" then
			if b.down then
				return "it's playing dead (nothing lands): again once it's up · " .. report(m, b, r.Position)
			end
			local was = b.bigger
			local due = not was and BIGGER_ONE and not bigger.done
			Game.Minions.spendWind(m)
			Game.Minions.damage(m, r.Position, 99999, player)
			if brains[m] == b then
				return "it's still up (getting up: nothing lands) · " .. report(m, b, r.Position)
			end
			return if was
				then "the bigger one's dead: its shades go"
				elseif due then string.format("the first one's dead, for good: the bigger one in %ds", BIGGER.beat)
				elseif BIGGER_ONE then "the first one's dead, for good (the bigger one's been out this heist already)"
				else "the first one's dead, for good (BIGGER_ONE is off: nothing comes)"
		end
		-- (Playing dead, or heaving itself up: out of the fight, nothing lands on it.)
		local out = if b.down then "playing dead" elseif Game.Minions.healthOf(m) == nil then "getting up" else nil
		if what == "down" then
			if out then
				return string.format("it's %s already · %s", out, report(m, b, r.Position))
			end
			Game.Minions.damage(m, r.Position, 999, player)
			if brains[m] ~= b then
				return "it's dead, for good (that was its second wind)"
			end
			return "it's down · " .. report(m, b, r.Position)
		elseif what == "call" then
			if out or b.phase ~= "Free" then
				return string.format(
					"it's %s: again in a moment · %s",
					out or ("mid " .. string.lower(b.phase)),
					report(m, b, r.Position)
				)
			end
			local did, n = call(m, b, os.clock(), root, true)
			return string.format(
				"%s · %s",
				if did
					then string.format("it calls: %d more out in 1s", n)
					else "it can't: all of its own are up, nobody's in earshot of it, or there's nowhere to bring them out",
				report(m, b, r.Position)
			)
		elseif what == "shoot" then
			if out then
				return string.format("it's %s (nothing lands) · %s", out, report(m, b, r.Position))
			end
			local fired = 0
			for _ = 1, math.clamp(math.floor(tonumber(count) or tonumber(extra) or 5), 1, 50) do
				fired += 1
				if Game.Minions.damage(m, r.Position, 2, player, { source = "Gun" }) then
					break
				end
			end
			if brains[m] ~= b then
				return string.format("%d rounds: it's dead, for good", fired)
			end
			task.wait(0.5) -- (its stagger's over: what it does about it)
			return string.format("%d rounds into it · %s", fired, report(m, b, r.Position))
		elseif what == "provoke" or what == "calm" then
			if not passive(b) then
				return "it isn't passive: it goes for anyone it sees · " .. report(m, b, r.Position)
			elseif out then
				return string.format("it's %s: again in a moment · %s", out, report(m, b, r.Position))
			end
			if what == "provoke" then
				bigHurt(m, player)
				if not b.foes[player] then
					return "it won't: you're not alive out here · " .. report(m, b, r.Position)
				end
				return "it's after you · " .. report(m, b, r.Position)
			end
			for p in b.foes do
				letBe(m, b, p)
			end
			return "it lets everyone be · " .. report(m, b, r.Position)
		end
		return report(m, b, r.Position)
	end

	-- A life gone (Creatures.onPlayerDied): PASSIVE, whoever that was is no foe of its any more,
	-- whatever killed them and however soon they're up again. (Its next think lets go of them.)
	function Big.lifeLost(player: Player, at: Vector3?)
		local t = os.clock()
		for m, b in brains do
			if passive(b) then
				b.foes[player] = nil
				if b.seekWho == player then
					b.seekWho = nil
				end
			elseif b.bigger then
				-- The bigger one stays all night, whoever it's killed. A life lost beside it: it
				-- stands where it is BIGGER.spare seconds and isn't looking for them, so whoever
				-- that was has time to get up and go (as the king gives them).
				local root = m.PrimaryPart
				if root and at and flatDist(root.Position, at) < 90 then
					if b.seekWho == player then
						b.seekWho = nil
					end
					b.graceUntil = math.max(b.graceUntil or 0, t + BIGGER.spare)
					b.nextSeek = math.max(b.nextSeek, t + BIGGER.spare)
				end
			end
		end
	end

	-- A new night: no brains, nothing called.
	function Big.forget()
		table.clear(brains)
		table.clear(called)
		table.clear(weaves)
		calledOnce = false
		Big.sentOff, Big.moved, Big.kept = 0, 0, 0 -- (alone till it's provoked: what that's done, for `near`)
		bigger.done = false
		bigger.night += 1 -- (one on its way from last heist's kill doesn't come out in this one)
	end

	-- The base camp's trial (Creatures.baseTrial): where it arrives, and where what it calls comes out.
	function Big.trial(try: any, n: number, anchor: (number) -> Vector3, anyWay: () -> Vector3)
		try("the big one's arrival", n, function(i: number): Vector3?
			return spotNear(anchor(i), anyWay(), ARRIVE_DIST, ARRIVE_CLEAR, BIG_BOX)
		end)
		try("the big one's call", n, function(i: number): Vector3?
			return spotNear(anchor(i), anyWay(), CALL_DIST, CALL_CLEAR)
		end)
	end
end

-- The kinds ----------------------------------------------------------------------------------------

local STALK_WARN = {
	range = 105,
	rustle = { "StalkRustle1", "StalkRustle2", "StalkRustle3", "StalkRustle4", "LeafStep" },
	step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
	brush = { "StalkBrush1", "StalkBrush2", "StalkBrush3" },
	crack = { "StalkCrack1", "StalkCrack2", "StalkCrack3", "StalkCrack4", "TwigSnap" },
	run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
	crackChance = 0.18,
	pitch = 0.88,
}

local function grinnerDied(model: Model, killer: Player?)
	if hooks.onGrinnerDeath then
		task.spawn(hooks.onGrinnerDeath, model, killer)
	end
end

-- The grinners out here are quick (the user, 2026-12-13: "forest creep enemies or grinners as we
-- called them, should be quick movers"). Studs a second, against yours: a walk is 12 and a run 20
-- (Config.WalkSpeed / RunSpeed; 24.5 at a run in the best shoes). Every grinner of the night goes
-- by these: the encounters', the teacher's, the king's and the abandoned house's. Night 1's
-- grinner (Night1/Enemies) keeps its own pace.
local QUICK = {
	wander = 10, -- about its home with nobody to go for (it was 5)
	stalk = 19, -- trailing you (x1.4 catching up; it was 13)
	speed = 24, -- coming for you: you can't outrun it, get indoors or into a car (it was 17)
	called = 26, -- the teacher's (it was 18.5)
	summoned = 25, -- the king's
}
Creatures.QUICK = QUICK -- (Monsters' `pace`)

function defs.Grinner(): { [string]: any }
	return {
		alias = "ForestCreep",
		build = EnemyRig.builder("ForestCreep"),
		onSpawn = function(m: Model)
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 5,
		speed = QUICK.speed,
		wander = QUICK.wander,
		sight = 60,
		sightRange = outdoorSight,
		hearing = 0.8,
		reach = 5,
		damage = 26,
		biteCooldown = 1.1,
		knock = 0.25,
		knockback = 0.3,
		stagger = 0.35,
		poise = 1.6,
		finisher = { reach = 2.8, time = 1.8 },
		unreachable = { leave = true },
		shriek = 150,
		drops = { ammo = { 0.5, 2, 4 }, coins = { 0.5, 2, 5 } },
		leash = 220,
		stalk = {
			when = gate,
			range = 140,
			far = 60,
			near = 30,
			closeTime = 70,
			speed = QUICK.stalk,
			spot = 38,
			exposed = 5,
			light = 56,
			bold = 3,
			giveUp = 35,
			persist = 4,
			perTarget = 1,
			leash = 520,
			safe = function(pos: Vector3): boolean
				return refuge(pos)
			end,
			onRepel = onRepel,
		},
		warn = STALK_WARN,
		voice = 0.84,
		sounds = { Alert = "N1GrinShriek", Bite = "N1GrinBite", Hit = "N1GrinHit", Die = "N1GrinDie" },
		inspect = {
			"Even dead, it's still grinning.",
			"Its legs are longer than I am tall.",
			"It came out of the trees behind the houses.",
		},
		killTitle = "RUN DOWN",
		killText = "It was grinning the whole way.",
		feedText = "was run down by something on long legs",
		resultText = "Run down behind the houses",
		rewardName = "grinner",
		agent = { AgentRadius = 1.2, AgentHeight = 6, AgentCanJump = false },
		hold = guarded(nil),
		onDeath = grinnerDied,
	}
end

-- The cave creep's def (Career/Creeps.def, from the horror game's Night 1), else the same numbers here.
function defs.Creep(): { [string]: any }
	local base: { [string]: any }? = nil
	if N1Creeps and type(N1Creeps.def) == "function" then
		local ok, d = pcall(N1Creeps.def, Game)
		base = if ok and type(d) == "table" then d else nil
	end
	if not base then
		local bodies = { "CaveCreep", "CaveCreepPale" }
		local n = 0
		base = {
			build = function(cf: CFrame): Model
				n += 1
				return EnemyRig.build(bodies[n % #bodies + 1], cf)
			end,
			onSpawn = function(m: Model)
				EnemyRig.animate(m, { lookIdle = true })
			end,
			health = 3,
			speed = 8.5,
			wander = 7,
			sight = 16,
			hearing = 0.7,
			reach = 4.2,
			damage = 11,
			biteCooldown = 1.6,
			knock = 0,
			knockback = 0.6,
			stagger = 0.7,
			shriek = 30,
			drops = { coins = { 0.35, 1, 3 } },
			leash = 70,
			voice = 0.8,
			sounds = { Alert = "N1CaveAlert", Bite = "N1CaveBite", Hit = "N1CaveHit", Die = "N1CaveDie" },
			killTitle = "SURROUNDED",
			killText = "You heard them coming. You just didn't count them.",
			feedText = "was pulled down by the pale things in the trees",
			resultText = "Pulled down in the woods",
			rewardName = "cave creep",
			agent = { AgentRadius = 1.3, AgentHeight = 6, AgentCanJump = false },
		}
	end
	local d = base :: { [string]: any }
	d.alias = "CaveCreep"
	d.leash = 120 -- (out here they wander further than in Night 1's trees)
	d.sightRange = outdoorSight
	d.hold = guarded(d.hold)
	return d
end

-- The cultists (docs/CAREER.md, phase 2c) ----------------------------------------------------------
-- Groups of three to five in robes, out from the heist's start, walking the sidewalks slowly (a
-- little off the road) or the dark edges. Passive: someone within about 35 studs and in sight and
-- the whole group stops and turns to stare at the nearest of you, silent, until everyone's past
-- about 45 studs or out of sight about 4 s; then they walk on. Hit one (anything: the bat, the
-- axe, a gun, a grenade, fire, the car) and its whole group comes for whoever did it, fast, with
-- daggers: a cut wounds you (Career/Wounds.cut); cut again (or down) and they take you instead
-- of killing you. No death, no life lost: a fade, "You come to somewhere cold.", and you're in the
-- abandoned house's cell (the bag left where you fell). They give up after about 20 s out of sight
-- or 150 studs from where it started, and never reach anyone in a car: they stand round it.

local CULT_WALK = 5.5
local CULT_STARE = 35
local CULT_RELEASE = 45
local CULT_LOOK_AWAY = 4
local CULT_GIVE_UP_SIGHT = 20
local CULT_GIVE_UP_DIST = 150
local CULT_SEE = 130
local CULT_SIDEWALK = 14 -- (the road's half width, 11, and a step: the sidewalk)
local CULT_SLOTS = {
	V3(0, 0, 0),
	V3(-3, 0, 4),
	V3(3, 0, 4),
	V3(0, 0, 8),
	V3(-3, 0, 11.5),
	V3(3, 0, 11.5),
}
local CULT_CUT_LINE = "You come to somewhere cold."
local CULT_LOOSE_LINE = "You come to. They're gone."

type Cult = {
	id: number,
	members: { Model },
	mode: string, -- "wander" | "stare" | "hostile"
	route: string, -- "street" | "edge"
	from: number?, -- (street: the node it left, the node it's walking to)
	to: number?,
	side: number,
	goal: Vector3?,
	movedAt: number,
	lastPos: Vector3?,
	watchedAt: number,
	stareAt: Player?,
	target: Player?,
	startPos: Vector3?,
	seenAt: number,
	updated: number,
}
local cults: { [number]: Cult } = {}
local cultOf: { [Model]: Cult } = {}
local taking: { [Player]: boolean } = {}
local cellTake: ((Player) -> CFrame?)? = nil -- (the cell, below: a spot in it, re-locked)
-- Taken once and out of the old house since: never again (2026-12-14, the owner: "once cultists
-- kidnap you the first time to the abandoned building, they wont for the rest of the game if you
-- escaped the house, like exited and broke the boards covering the door"). For as long as they're
-- in this server, heist after heist. Got out is: seen off the old house's grounds (oldHouseGrounds)
-- at any slash after the cell; still on them, the cell again. What the second cut is then: a
-- wound like a round's (Career/Wounds.shot: it puts them down), and the group walks off and
-- leaves them bleeding. TAKE_ONCE false: the cell every time, as before.
local TAKE_ONCE = true
-- Taken to the cell, you keep your loot (2026-12-16, the owner: "if you get kidnapped by the
-- cultists, you shouldnt lose your loot"). true: the bag goes to the cell with you, untouched,
-- as going down already leaves it (Shared.Economy's DOWN_KEEPS_BAG). `false`: as it was: the
-- whole bag spills out where they took you (Career/Storage.dropBag) and you wake with none.
local TAKEN_KEEPS_BAG = true
local CULT_KILL = "Cut down by the cultists"
local celled: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- taken to the cell
local freed: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- ...and out of the house since

local function alive(m: Model): boolean
	local h = m:FindFirstChildOfClass("Humanoid")
	return m.Parent ~= nil and h ~= nil and h.Health > 0 and m:GetAttribute("MinionState") ~= "Dead"
end

local function cultLeader(g: Cult): Model?
	for _, m in g.members do
		if alive(m) then
			return m
		end
	end
	return nil
end

local function cultCentre(g: Cult): Vector3?
	local sum, n = Vector3.zero, 0
	for _, m in g.members do
		local r = alive(m) and m.PrimaryPart
		if r then
			sum += r.Position
			n += 1
		end
	end
	return if n > 0 then sum / n else nil
end

-- The road graph: who's linked to whom.
local roadAdj: { [number]: { number } }? = nil
local function adjacency(): { [number]: { number } }
	if roadAdj then
		return roadAdj
	end
	local adj: { [number]: { number } } = {}
	for _, l in (map and map.Road and map.Road.links) or {} do
		local a, b = l[1], l[2]
		if type(a) == "number" and type(b) == "number" then
			adj[a] = adj[a] or {}
			adj[b] = adj[b] or {}
			table.insert(adj[a], b)
			table.insert(adj[b], a)
		end
	end
	roadAdj = adj
	return adj
end

local function node(i: number?): Vector3?
	local nodes = map and map.Road and map.Road.nodes
	local n = nodes and i and nodes[i]
	return if typeof(n) == "Vector3" then n else nil
end

-- The sidewalk beside the road from node a to node b, at b (on the group's side). Nil where the
-- road has gone into the base camp: nobody's put there, and nobody's walk goes that way.
local function sidewalk(a: number, b: number, side: number): Vector3?
	local pa, pb = node(a), node(b)
	if not pa or not pb then
		return nil
	end
	local d = flat(pb - pa)
	local p = pb
	if d.Magnitude >= 0.5 then
		local across = d.Unit:Cross(Vector3.yAxis) * side
		p = pb + across * CULT_SIDEWALK - d.Unit * 6 -- (short of the junction itself)
		p = ground(p) or p
	end
	return if inBase(p) then nil else p
end

-- The dark edge: a point on a wild's rim, toward the houses.
local function edgePoint(near: Vector3?): Vector3?
	local wilds = (map and map.Wilds) or {}
	if #wilds == 0 then
		return nil
	end
	local best, bestD = nil, math.huge
	for _ = 1, 6 do
		local w = wilds[rng:NextInteger(1, #wilds)]
		local a = rng:NextNumber(0, math.pi * 2)
		local g = ground(w.center + V3(math.cos(a), 0, math.sin(a)) * (w.radius or 40) * rand(0.75, 1))
		if g and not refuge(g) and not inBase(g) and not oldHouseGrounds(g, 10) then -- (the cult keeps out of it)
			local d = if near then math.abs(flatDist(g, near) - 70) else 0
			if d < bestD then
				best, bestD = g, d
			end
		end
	end
	return best
end

local function nextGoal(g: Cult, here: Vector3)
	if g.route == "street" and g.to then
		local adj = adjacency()
		local nexts = adj[g.to] or {}
		local choices = {}
		for _, n in nexts do
			if n ~= g.from then
				table.insert(choices, n)
			end
		end
		if #choices == 0 then
			choices = nexts
		end
		if #choices > 0 then
			local n = choices[rng:NextInteger(1, #choices)] -- (a dead end: back up the other side)
			g.from, g.to = g.to, n
			local p = sidewalk(g.from :: number, n, g.side)
			if p then
				g.goal = p
				return
			end
		end
	end
	g.goal = edgePoint(here) or here
end

local function cultFace(m: Model, at: Vector3)
	local r = m.PrimaryPart
	if r then
		face(r, at)
	end
end

local function seenBy(g: Cult, p: Player, within: number): boolean
	local r = rootOf(p)
	if not r or p:GetAttribute("Hidden") then
		return false
	end
	refreshRays()
	for _, m in g.members do
		local mr = alive(m) and m.PrimaryPart
		if mr then
			local d = (r.Position - mr.Position).Magnitude
			if d < within and clearLine(mr.Position + V3(0, 2, 0), r.Position + V3(0, 1.5, 0)) then
				return true
			end
		end
	end
	return false
end

local function nearestTo(g: Cult, within: number): (Player?, number)
	local c = cultCentre(g)
	local best, bestD = nil, within
	if not c then
		return nil, math.huge
	end
	local lead = cultLeader(g)
	for _, p in survivors() do
		local r = rootOf(p)
		if
			r
			and not p:GetAttribute("Hidden")
			and not p:GetAttribute("CareerCuffing")
			and not shunned(p)
			and not (lead and Creatures.letsBe(lead, p)) -- (the monster mask, were they monsters to it: MASK_CULTISTS)
		then
			local d = (r.Position - c).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best, bestD
end

local function calm(g: Cult, forgetFor: number?)
	local p = g.target
	g.mode = "wander"
	g.target = nil
	g.startPos = nil
	g.stareAt = nil
	g.watchedAt = 0
	if p then
		for _, m in g.members do
			if alive(m) then
				Game.Minions.forget(m, p, forgetFor or 30)
			end
		end
	end
	local c = cultCentre(g)
	if c then
		nextGoal(g, c)
	end
end

-- Hit (or one of them killed): the whole group comes for `by`.
local function provoke(model: Model, by: Player?)
	local g = cultOf[model]
	if not g or not by or not by.Parent or taking[by] then
		return
	end
	local t = os.clock()
	local fresh = g.mode ~= "hostile" or g.target ~= by
	g.mode = "hostile"
	g.target = by
	g.seenAt = t
	local r = model.PrimaryPart
	g.startPos = if fresh or not g.startPos then (if r then r.Position else cultCentre(g)) else g.startPos
	for _, m in g.members do
		Creatures.rouse(m, by) -- (the monster mask, were they monsters to it: the whole group's hurt)
	end
	if fresh then
		local first = true
		for _, m in g.members do
			if alive(m) then
				Game.Minions.engage(m, by, not first)
				first = false
			end
		end
	end
end

-- Taken: a fade, and they come to in the abandoned house's cell (else where they fell, the group
-- gone). Never a death.
local function take(p: Player, g: Cult?)
	if taking[p] then
		return
	end
	taking[p] = true
	for _, other in cults do
		if other.target == p then
			calm(other, 60)
		end
	end
	if g and g.target == p then
		calm(g, 60)
	end
	local W = Creatures.wounds()
	local spot = if cellTake then cellTake(p) else nil
	p:SetAttribute("InCutscene", true)
	Net.Event:FireClient(
		p,
		"CareerFade",
		{ t = 0.8, hold = 2.4, sub = if spot then CULT_CUT_LINE else CULT_LOOSE_LINE }
	)
	task.delay(0.85, function()
		local c = p.Character
		local r = rootOf(p)
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if c and r and h and h.Health > 0 then
			local storage = if TAKEN_KEEPS_BAG then nil else script.Parent:FindFirstChild("Storage")
			if storage and storage:IsA("ModuleScript") then
				local ok, S = pcall(require, storage)
				if ok and type(S) == "table" and type(S.dropBag) == "function" then
					pcall(S.dropBag, p, r.CFrame)
				end
			end
			if spot then
				c:PivotTo(spot)
				r.AssemblyLinearVelocity = Vector3.zero
				celled[p] = true
			end
			if W and type(W.heal) == "function" then
				pcall(W.heal, p, 0.6)
			elseif h.Health < h.MaxHealth * 0.6 then
				h.Health = h.MaxHealth * 0.6
			end
		end
	end)
	task.delay(0.85 + 2.4, function()
		if p.Parent then
			p:SetAttribute("InCutscene", nil)
		end
		taking[p] = nil
	end)
end

-- Taken before and out of the old house since (TAKE_ONCE): they don't take this one again.
local function gotOut(p: Player): boolean
	if not TAKE_ONCE then
		return false
	end
	if freed[p] then
		return true
	end
	local r = rootOf(p)
	if celled[p] and r and not oldHouseGrounds(r.Position, 0) then
		freed[p] = true
		return true
	end
	return false
end

-- Their slash (Minions' onBite): only ever at whoever they're after; a cut, or they take you.
local function cultBite(model: Model, p: Player): boolean
	local g = cultOf[model]
	local root = model.PrimaryPart
	if not g or g.mode ~= "hostile" or g.target ~= p or not root or taking[p] then
		return true
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return true
	end
	sfx("N1CreepSlash", root, { Volume = 0.95, PlaybackSpeed = rand(1.05, 1.2), RollOffMaxDistance = 60 })
	local W = Creatures.wounds()
	if W and type(W.cut) == "function" then
		local ok, cut = pcall(W.cut, p, root.Position)
		if ok and cut then
			return true
		end
		if gotOut(p) and type(W.shot) == "function" then
			-- (No cell a second time: the second cut puts them down, and the group leaves them
			-- lying there. They don't finish anyone: bleeding out is Career/Wounds' own clock.)
			if not p:GetAttribute("CareerDowned") then
				pcall(W.shot, p, root.Position, CULT_KILL)
			end
			if p:GetAttribute("CareerDowned") then
				calm(g, 60)
			end
			return true
		end
		take(p, g)
		return true
	end
	-- (Without Career/Wounds: a plain cut while there's blood to spare, then they take you.)
	if h.Health > 30 then
		Net.Event:FireClient(p, "Bitten", root.Position, 22)
		h:TakeDamage(22)
	else
		take(p, g)
	end
	return true
end

-- A group's say, once a tick (whichever of them Minions asks first).
local function cultUpdate(g: Cult, t: number)
	if t - g.updated < 0.15 then
		return
	end
	g.updated = t
	local lead = cultLeader(g)
	local lr = lead and lead.PrimaryPart
	if not lead or not lr then
		return
	end
	if g.mode == "hostile" then
		local p = g.target
		local pr = p and p.Parent and Game.Survivors.isAlive(p) and rootOf(p) or nil
		if not p or not pr or taking[p] or shunned(p) or aloft(p) then
			-- (shunned: the police after them, Keeping clear of the police. aloft: flying, out of
			-- their reach, Up in the air: they don't stand under someone and wait, as round a car.)
			calm(g)
			return
		end
		if seenBy(g, p, CULT_SEE) and not refuge(pr.Position) then
			g.seenAt = t
		end
		if
			t - g.seenAt > CULT_GIVE_UP_SIGHT
			or (g.startPos and flatDist(pr.Position, g.startPos) > CULT_GIVE_UP_DIST)
		then
			calm(g)
		end
		return
	end
	-- Someone close, in sight: they stop and stare (until everyone's gone on, or out of sight).
	local p, d = nearestTo(g, CULT_RELEASE)
	local looked = p ~= nil and seenBy(g, p :: Player, CULT_RELEASE)
	if looked then
		g.watchedAt = t
	end
	if g.mode == "stare" then
		local gone = if p == nil then 0.5 else CULT_LOOK_AWAY
		if t - g.watchedAt > gone then
			g.mode = "wander"
			g.stareAt = nil
		else
			g.stareAt = if looked then p else g.stareAt
		end
	elseif looked and d < CULT_STARE then
		g.mode = "stare"
		g.stareAt = p
		g.watchedAt = t
	end
	if g.mode == "wander" then
		local here = lr.Position
		if not g.goal or flatDist(g.goal, here) < 4 then
			nextGoal(g, here)
			g.movedAt = t
		end
		if g.lastPos and flatDist(g.lastPos, here) > 1 then
			g.movedAt = t
		elseif t - g.movedAt > 4 then
			nextGoal(g, here) -- (stuck on something: somewhere else)
			g.movedAt = t
		end
		g.lastPos = here
	end
end

local function cultHold(model: Model, t: number): boolean
	threshold(model)
	local g = cultOf[model]
	local root = model.PrimaryPart
	if not g or not root then
		return true
	end
	cultUpdate(g, t)
	if g.mode == "hostile" then
		local p = g.target
		local pr = p and rootOf(p)
		if not p or not pr then
			return true
		end
		if riding(p) or refuge(pr.Position) then
			-- (In a car, or a lit house: they stand round it, and wait.)
			local i = table.find(g.members, model) or 1
			local a = (i / math.max(1, #g.members)) * math.pi * 2
			local ring = pr.Position + V3(math.cos(a), 0, math.sin(a)) * (if riding(p) then 8 else 14)
			ring = Steer.outside(ring, STEER) -- (not in the car's side: beside it)
			if refuge(ring) then
				return true
			end
			if flatDist(ring, root.Position) > 2 then
				steer(model, ring, 14)
			else
				task.defer(cultFace, model, pr.Position)
			end
			return true
		end
		local tid = model:GetAttribute("TargetId")
		if tid ~= p.UserId then
			if typeof(tid) == "number" and tid ~= 0 then
				local other = Players:GetPlayerByUserId(tid)
				if other then
					Game.Minions.forget(model, other, 6)
				end
			end
			Game.Minions.engage(model, p, true)
		end
		return false
	end
	-- (Wherever they've walked to is home: Minions' leash never sends them back to where they came
	-- out, mid-chase.)
	Game.Minions.rehome(model, root.Position)
	if g.mode == "stare" then
		local p = g.stareAt
		local pr = p and rootOf(p)
		if pr then
			task.defer(cultFace, model, pr.Position)
		end
		return true
	end
	-- Walking on: the first of them to the goal, the rest behind in a loose file.
	local lead = cultLeader(g)
	local lr = lead and lead.PrimaryPart
	if not lead or not lr or not g.goal then
		return true
	end
	if model == lead then
		steer(model, g.goal :: Vector3, CULT_WALK)
		return true
	end
	local i = table.find(g.members, model) or 2
	local slot = CULT_SLOTS[math.min(i, #CULT_SLOTS)]
	local dir = flat(g.goal :: Vector3 - lr.Position)
	dir = if dir.Magnitude > 0.1 then dir.Unit else flat(lr.CFrame.LookVector).Unit
	local frame = CFrame.lookAt(lr.Position, lr.Position + dir)
	local spot = frame:PointToWorldSpace(slot)
	local behind = flatDist(spot, root.Position)
	if behind > 1.5 then
		steer(model, spot, if behind > 8 then CULT_WALK * 1.6 else CULT_WALK)
	end
	return true
end

-- A dagger in its right hand (CreatorStore.Career.Dagger, else a plain blade).
local function arm(m: Model)
	local hand = m:FindFirstChild("RightHand") or m:FindFirstChild("Right Arm") or m:FindFirstChild("RightLowerArm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local grip = hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.45, -0.15)
	local store = game:GetService("ServerStorage"):FindFirstChild("CreatorStore")
	local career = store and store:FindFirstChild("Career")
	local src = career and career:FindFirstChild("Dagger")
	local blade: Instance
	if src and (src:IsA("Model") or src:IsA("BasePart")) then
		blade = src:Clone()
		local cf, size
		if blade:IsA("Model") then
			cf, size = blade:GetBoundingBox()
		else
			cf, size = (blade :: BasePart).CFrame, (blade :: BasePart).Size
		end
		-- (Its long side forward out of the fist, the near end in the hand.)
		local long = math.max(size.X, size.Y, size.Z)
		local axis = if long == size.X
			then CFrame.Angles(0, math.rad(90), 0)
			elseif long == size.Y then CFrame.Angles(math.rad(-90), 0, 0)
			else CFrame.new()
		local scale = math.clamp(1.6 / math.max(long, 0.1), 0.3, 3)
		if blade:IsA("Model") then
			blade:ScaleTo(scale)
			cf, size = blade:GetBoundingBox()
			long = math.max(size.X, size.Y, size.Z)
		end
		local want = grip * CFrame.new(0, 0, -long * 0.32) * axis:Inverse()
		if blade:IsA("Model") then
			blade:PivotTo(want * cf:ToObjectSpace(blade:GetPivot()))
		else
			(blade :: BasePart).CFrame = want
		end
	else
		local model = Instance.new("Model")
		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = V3(0.22, 0.22, 0.55)
		handle.Color = Color3.fromRGB(46, 34, 26)
		handle.Material = Enum.Material.Wood
		handle.CFrame = grip
		handle.Parent = model
		local b = Instance.new("Part")
		b.Name = "Blade"
		b.Size = V3(0.06, 0.24, 1.15)
		b.Color = Color3.fromRGB(170, 168, 160)
		b.Material = Enum.Material.Metal
		b.Reflectance = 0.1
		b.CFrame = grip * CFrame.new(0, 0, -0.85)
		b.Parent = model
		local guard = Instance.new("Part")
		guard.Name = "Guard"
		guard.Size = V3(0.12, 0.5, 0.08)
		guard.Color = Color3.fromRGB(70, 64, 56)
		guard.Material = Enum.Material.Metal
		guard.CFrame = grip * CFrame.new(0, 0, -0.3)
		guard.Parent = model
		blade = model
	end
	blade.Name = "Dagger"
	local parts = if blade:IsA("BasePart") then { blade } else {}
	for _, d in blade:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ProximityPrompt") then
			d:Destroy()
		end
	end
	for _, p in parts do
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		weld(hand, p)
	end
	blade.Parent = m
end

function defs.Cultist(): { [string]: any }
	-- (The body and voice from backup/removed-2026-12-11 Night3/Cultists; the rest phase 2c's.)
	return {
		alias = "Cultist",
		build = EnemyRig.builder("Cultist"),
		onSpawn = function(m: Model)
			arm(m)
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 7,
		speed = 22, -- (provoked: faster than your sprint)
		wander = 0,
		sight = 40,
		sightRange = outdoorSight,
		hearing = 0.3,
		reach = 4.6,
		damage = 0, -- (their cut is the night's own: onBite)
		biteCooldown = 1.0,
		knock = 0,
		knockback = 0.25,
		stagger = 0.35,
		poise = 1.2,
		shriek = 0,
		unreachable = { leave = true },
		drops = { ammo = { 0.4, 2, 4 }, coins = { 0.7, 2, 5 } },
		reward = 2,
		leash = 600, -- (their own leash: CULT_GIVE_UP_DIST from where it started)
		-- (No voice, no sounds of their own: the call when one sees you, the grunt when it's hit, the
		-- gasp when it dies and the cloth rip of its cut were on all night with this many of them
		-- about, and the lead had heard enough: 2026-12-13. They come in silence. (Their dagger's
		-- slash in cultBite stays: it was taken out that day and put back, the lead's call.)
		inspect = {
			"Black robe, rope belt. Barefoot, out here.",
			"A mark burned into his palm.",
			"Wax under his nails. Candle wax.",
		},
		killTitle = "TAKEN",
		killText = "They walked out of the dark together. They left the same way.",
		feedText = "was taken by people in robes",
		resultText = "Taken in the dark",
		rewardName = "cultist",
		agent = { AgentRadius = 1.2, AgentHeight = 6, AgentCanJump = false },
		hold = cultHold,
		onBite = cultBite,
		onHurt = function(model: Model, by: Player?, _opts: any)
			provoke(model, by)
		end,
		onDeath = function(model: Model, killer: Player?)
			provoke(model, killer)
			cultOf[model] = nil
		end,
	}
end

-- The king, the shades, the walker (2026-12-13) -----------------------------------------------------
-- The three bodies added 2026-12-12 (assets/enemies/<FleshKing | Shade | Skinwalker>), as the user
-- asked for them the day after. None is an encounter: Monsters puts them out once, at the heist's
-- start, like the cultists (Info.fixed: not in the cap, never culled). What the king and a shade
-- bring out is counted like any encounter (Info.by).
--   The king (key Brute): one a night, far off in the dark, moving along the woods' edge now and
--     then. Slow and heavy: you out-walk it. It notices anyone in plain view within KING.sight
--     whatever they do, and the moment it's after someone it stands and calls: KING.callAt seconds
--     on, a pack of its grinners (key Summoned: quick, and they come straight for you) is out of
--     the dark behind it. Again every KING.gap seconds while it's after anyone, never more than
--     KING.cap of its own up at once. Seen, you run: a lit house, the truck or a car is the way
--     out. Kill it and what it called runs off.
--   The shades (key Shade): a few, each alone in a dark spot, trailing whoever comes near. The
--     first time one of the crew hurts an original (or kills it outright), SHADE.kin more (key
--     ShadeKin) come out of the shadows round it and go for whoever did it. Once: a hit on one
--     that's called brings nothing, and nor does a hit on the ones that came.
--   The walker (key Skinwalker): walks the park's ring path, and now and then goes out of a gate
--     and along the roadside beside the park. Anyone in plain view within SKIN.see: it stops,
--     turns to them and stares for as long as they're there. Anyone on foot within SKIN.charge:
--     it sprints at them (SKIN.speed: faster than you run).
-- The king and the walker stay all night whoever they've killed (Minions' `stays`): a life lost
-- beside one, it stands over the body (KING.sated) or goes back to its walk (SKIN.calm) while they
-- get up. An original shade that's had its kill goes, like anything else (Monsters puts another out
-- in time).
-- None of them, and nothing they bring out, is put in the base camp (inBase, above). A debug one
-- (Creatures.king / shade / walker with a spot: Monsters' king here, shade here, walker here) can be,
-- and there it's as it would be anywhere: the king calls whatever the hour, a shade's four come, and
-- the walker, too far from the park to walk it, walks a small round where it was put (SKIN.beat).

do
	local KING = {
		health = 45, -- bat hits (a pistol round is 2): it isn't there to be fought
		speed = 11.5, -- under your walk (12)
		wander = 4,
		sight = 70, -- anyone in plain view this close, whatever they do: it has faces all round it
		group = { 5, 8 }, -- how many a call brings...
		cap = 8, -- ...and how many of its own are up at once, at most
		gap = { 20, 28 }, -- seconds between calls while it's after someone (the first: at once)
		callTime = 2.2, -- it stands and calls this long...
		callAt = 1.1, -- ...and this far in, they're out
		dist = 26, -- they come out about this far from it, on its far side from whoever it's after...
		clear = 16, -- ...this clear of everyone, out of sight where it can be...
		spread = 8, -- ...in a patch this wide
		lure = 160, -- (nobody to send them at: whoever's on foot this close to them)
		packHealth = 4, -- one of its grinners (an encounter's has 5)
		sated = 12, -- a life lost beside it: it stands over the body this long (they're up again at 7)
		roam = { 80, 140 }, -- seconds between its moves along the dark edge, with nobody to go for
		far = 220, -- (the heist's start) nobody this close to where it's put, if the map has the room
	}
	local KING_CALL_LINE = "Every face on it is calling. Something's answering. A lot of somethings."
	local KING_DEAD_LINE = "It's down. Whatever it called is running."

	local SHADE = {
		health = 6, -- an original (bat hits; a pistol round is 2, 4 in the head: one shot doesn't drop it)
		kinHealth = 4, -- one of the four
		kin = 4, -- how many come the first time an original's hurt
		fan = { 60, -60, 140, -140 }, -- where: degrees off straight behind it, as whoever hurt it sees it...
		dist = { 12, 20 }, -- ...this far from it...
		clear = 8, -- ...this clear of everyone, out of sight where they can be
		every = 0.25, -- seconds between one coming out and the next
		range = 75, -- an original picks up the trail of anyone this close to its spot...
		leash = 130, -- ...and follows them this far from it, no further
		lamp = 34, -- its spot: no street lamp this close...
		apart = 90, -- ...no other original...
		truck = 100, -- ...and not the truck
		clearOf = 70, -- (nobody this close, and out of sight, when it's put there)
	}
	local SHADE_LINE = "More of them. They were in the dark the whole time."

	local SKIN = {
		health = 6,
		walk = 7, -- its walk (yours is 12)
		speed = 26, -- its sprint (your run is 20)
		see = 75, -- anyone in plain view this close: it stops and stares
		look = 0.2, -- (seconds between its looks)
		lookAway = 3, -- seconds out of its sight before it walks on
		charge = 26, -- anyone on foot this close, in plain view: it comes
		again = 8, -- (a charge that came to nothing at once: none for this long)
		sight = 55, -- once it's coming (Minions' sight: it keeps you out to x1.6 of this)
		leash = 150, -- how far it follows, from where it started to run
		search = 6, -- lost you: where it last saw you, this long; then back to its walk
		calm = 20, -- a life lost beside it: its walk, and nothing else, this long
		street = 0.35, -- at one of the park's gates: the chance it goes out and walks the roadside
		ring = 52, -- the park's ring path (Neighborhood's RING_R)
		points = 12, -- waypoints round it (the through path's gates: a quarter and three quarters round)
		kerb = 4, -- the roadside: this far out from the park's edge (inside the lamp posts' line)
		corner = 6, -- ...and it turns back this short of the park's corners
		arrive = 3, -- this close to a waypoint is there
		patience = 12, -- seconds past a leg's walking time before it gives that waypoint up
		parkReach = 160, -- (debug) put this far from the park's middle or less, it joins the ring; else...
		beat = 16, -- ...it walks a round this far out from where it was put
	}

	-- How many more the king or a shade may bring out right now (Monsters' hard ceiling; none from
	-- 06:00, like every call).
	local function roomLeft(): number
		if not hooks.room then
			return math.huge
		end
		local ok, n = pcall(hooks.room)
		return if ok and typeof(n) == "number" then n else 0
	end

	-- How many of what `by` ("King" | "Shade") brought out are still up.
	local function broughtBy(by: string): number
		return Creatures.alive(function(info)
			return info.by == by
		end)
	end

	local function distOf(m: Model, from: Vector3?): string
		local r = m.PrimaryPart
		return if r and from then string.format("%.0f studs off", (r.Position - from).Magnitude) else "?"
	end

	-- The king ------------------------------------------------------------------------------------------

	type King = {
		model: Model?,
		out: boolean, -- tonight's has been put out (alive or dead: there's no second)
		nextCall: number,
		callUntil: number?,
		face: Vector3?,
		satedUntil: number,
		nextRoam: number,
		calls: number,
		said: boolean,
	}
	local king: King = {
		model = nil,
		out = false,
		nextCall = 0,
		callUntil = nil,
		face = nil,
		satedUntil = 0,
		nextRoam = 0,
		calls = 0,
		said = false,
	}

	local function kingUp(): Model?
		local m = king.model
		return if m and alive(m) then m else nil
	end

	-- Its call's answered: `n` of its grinners out of the dark at `at`, one scream, and straight for
	-- `who` (else whoever's nearest out on foot).
	local function kingPack(at: Vector3, n: number, who: Player?, dbg: boolean?)
		local wr = if who and who.Parent then rootOf(who) else nil
		local toward = if wr then wr.Position else nil
		local group = Creatures.group("Summoned", at, n, KING.spread, toward, { by = "King", debug = dbg })
		if #group == 0 then
			return
		end
		sfx("StalkCrash" .. rng:NextInteger(1, 3), at, {
			Volume = 1.2,
			PlaybackSpeed = 0.75,
			RollOffMode = Enum.RollOffMode.InverseTapered,
			RollOffMinDistance = 12,
			RollOffMaxDistance = 130,
		})
		Game.Minions.scream(group)
		-- (The monster mask: whoever hurt the king, its pack doesn't let be either; nobody else it
		-- lets be is who they're sent at.)
		for _, c in group do
			Creatures.rouseLike(c, king.model)
		end
		local prey = if who and who.Parent and onFoot(who) then who else (nearest(at, KING.lure, nil, group[1]))
		if prey then
			for _, c in group do
				Game.Minions.engage(c, prey, true)
			end
		end
	end

	-- Where its pack comes out: behind it, as `from` sees it (never in the base camp, but a debug
	-- king's).
	local function packSpot(origin: Vector3, from: Vector3, dbg: boolean?): Vector3?
		local away = flat(origin - from)
		return spotNear(origin, away, KING.dist, KING.clear, nil, dbg)
			or spotNear(origin, away, KING.dist * 1.5, KING.clear, nil, dbg)
	end

	-- It stands and calls them onto `who`. `force` (debug), or a debug king: whatever the hour and the
	-- ceiling. False if nothing can come (its own are all up, no room, nowhere to bring them out).
	local function kingCalls(
		model: Model,
		t: number,
		root: BasePart,
		who: Player,
		wr: BasePart,
		force: boolean?
	): boolean
		local dbg = debugOne(model)
		local mine = KING.cap - broughtBy("King")
		local room = if force or dbg then mine else math.min(mine, roomLeft())
		if room <= 0 then
			king.nextCall = t + 6
			return false
		end
		local at = packSpot(root.Position, wr.Position, dbg)
		if not at then
			king.nextCall = t + 4
			return false
		end
		local n = math.min(room, rng:NextInteger(KING.group[1], KING.group[2]))
		king.nextCall = t + KING.callTime + rand(KING.gap[1], KING.gap[2])
		king.callUntil = t + KING.callTime
		king.face = wr.Position
		king.calls += 1
		model:SetAttribute("KingCalling", true)
		farSfx("N1BigfootRoar", eyeOf(model, root), 1.7, 0.5)
		sfx("N1CaveAlert", root, { Volume = 1.2, PlaybackSpeed = 0.55, RollOffMaxDistance = 220 }) -- (the faces)
		if not king.said then
			king.said = true
			local pos = root.Position
			task.delay(2.6, function()
				thinkNear(pos, 200, KING_CALL_LINE)
			end)
		end
		task.delay(KING.callAt, function()
			if king.model == model and alive(model) then
				kingPack(at, n, who, dbg)
			end
		end)
		return true
	end

	local function kingHold(model: Model, t: number): boolean
		threshold(model)
		local root = model.PrimaryPart
		if king.model ~= model or not root then
			return false
		end
		-- Mid call: stood where it is, turned to whoever it's calling them onto.
		if king.callUntil then
			if t < king.callUntil then
				if king.face then
					task.defer(face, root, king.face)
				end
				return true
			end
			king.callUntil = nil
			model:SetAttribute("KingCalling", nil)
		end
		if t < king.satedUntil then
			return true -- (stood over the body: whoever that was has time to get up and go)
		end
		local p, pr = targetOf(model)
		if p and pr then
			if t >= king.nextCall and not refuge(pr.Position) and kingCalls(model, t, root, p, pr) then
				return true
			end
			return false
		end
		-- Nobody to go for: now and then it moves on along the dark edge, and that's its home now. (A
		-- debug one stays where it was put.)
		if t >= king.nextRoam and not debugOne(model) then
			king.nextRoam = t + rand(KING.roam[1], KING.roam[2])
			local g = edgePoint(root.Position)
			if g and Game.Minions.investigate(model, g) then
				Game.Minions.rehome(model, g)
			end
		end
		return false
	end

	-- Dead: what it called runs (off and gone, as after a kill).
	local function kingDied(model: Model, _killer: Player?)
		local root = model.PrimaryPart
		local pos = if root then root.Position else nil
		king.callUntil = nil
		model:SetAttribute("KingCalling", nil)
		for m, info in tracked do
			if info.by == "King" and alive(m) then
				pcall(Game.Minions.leave, m, pos)
			end
		end
		if pos then
			task.delay(2.5, function()
				thinkNear(pos, 160, KING_DEAD_LINE)
			end)
		end
	end

	function defs.Brute(): { [string]: any }
		return {
			alias = "FleshKing",
			carProof = true, -- (a car's no way through it)
			stays = true, -- (one a night: its kill isn't its cue to go)
			build = EnemyRig.builder("FleshKing"),
			onSpawn = function(m: Model)
				EnemyRig.animate(m, { lookIdle = true })
			end,
			health = KING.health,
			speed = KING.speed,
			wander = KING.wander,
			sight = KING.sight,
			stealthSight = false, -- (crouched, dark, behind it: all one to it)
			sightRange = outdoorSight,
			hearing = 0.9,
			reach = 6,
			damage = 45,
			biteCooldown = 2,
			knock = 0.75,
			knockName = "thing with the faces",
			knockback = 0.05,
			stagger = 0.25,
			poise = 3,
			finisher = { lift = 3, reach = 3.4, time = 2.4 },
			shriek = 160,
			drops = { ammo = { 1, 4, 8 }, coins = { 1, 6, 12 } },
			leash = 160,
			voice = 0.6,
			sounds = { Alert = "N1CaveAlert", Bite = "N1BigfootMaul", Hit = "N1CreepHit", Die = "N1CreepDie" },
			-- Heard a long way off: heavy steps, and the faces.
			warn = {
				range = 120,
				near = 16,
				rustle = { "N1BigfootHuff" },
				step = { "N1BigfootThud" },
				brush = { "StalkBrush1", "StalkBrush2", "StalkBrush3" },
				crack = { "StalkCrack3", "StalkCrack4", "TwigSnap" },
				run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
				crackChance = 0.3,
				pitch = 0.62,
				volume = 1,
			},
			inspect = {
				"Faces. All over it. Some of them still look surprised.",
				"One of the faces on its arm has its mouth open. I don't look closer.",
			},
			killTitle = "CRUSHED",
			killText = "You saw it, and you stayed. It never had to hurry.",
			feedText = "was crushed by something covered in faces",
			resultText = "Crushed in the dark",
			rewardName = "king",
			agent = { AgentRadius = 2, AgentHeight = 9.5, AgentCanJump = false, WaypointSpacing = 4 },
			hold = kingHold,
			onHurt = function(_m: Model, _by: Player?, _opts: any)
				king.satedUntil = 0 -- (hit: it's done standing there)
			end,
			onDeath = kingDied,
		}
	end

	-- What it calls: grinners, a little quicker and frailer than an encounter's, that don't hang back
	-- (Creatures sends each straight at someone; lost, they're back on them in seconds, and a beam
	-- brings them on instead of driving them off).
	function defs.Summoned(): { [string]: any }
		local def = defs.Grinner()
		def.health = KING.packHealth
		def.speed = QUICK.summoned
		def.onDeath = nil -- (not one of the night's own: killing it doesn't bring the big one)
		def.drops = { coins = { 0.3, 1, 3 } } -- (a pack of eight isn't a payday)
		def.stalk.perTarget = KING.cap -- (the whole pack on one of you)
		def.stalk.far = 34
		def.stalk.near = 14
		def.stalk.closeTime = 20
		def.stalk.patience = 1
		def.stalk.spot = 50
		def.stalk.bold = 0
		def.stalk.onRepel = nil
		def.inspect = {
			"It came when the faces called.",
			"Still grinning. They all were.",
		}
		def.killTitle = "RUN DOWN"
		def.killText = "It called, and they came running."
		def.feedText = "was run down by what the faces called"
		def.resultText = "Run down by the king's pack"
		return def
	end

	-- Where tonight's is put: in the trees, nobody within KING.far if the map has the room (else
	-- nearer), off the old house's grounds.
	local function kingSpot(): Vector3?
		for _, clear in { KING.far, KING.far * 0.6, 70 } do
			for _ = 1, 4 do
				local g = Creatures.wildSpot(nil, 0, math.huge, clear, BIG_BOX)
				if g and not oldHouseGrounds(g, 30) then
					return g
				end
			end
		end
		return nil
	end

	-- Tonight's king (one a night: nil once it's been out, alive or dead), far off in the trees. With
	-- `at` (debug): there, facing `toward`; tonight's moved there if it's up, else a new one.
	function Creatures.king(at: Vector3?, toward: Vector3?): Model?
		if not Game then
			return nil
		end
		local t = os.clock()
		local up = kingUp()
		if at and up then
			local look = if toward then V3(toward.X, at.Y, toward.Z) else at + V3(0, 0, -1)
			local root = up.PrimaryPart
			local rise =
				math.clamp(if root then root.Position.Y - (ground(root.Position) or root.Position).Y else 4, 2, 8)
			up:PivotTo(CFrame.lookAt(at + V3(0, rise, 0), look + V3(0, rise, 0)))
			Game.Minions.rehome(up, at)
			local info = tracked[up]
			if info then
				info.debug = true -- (moved by hand: where it stands now isn't the night's doing)
			end
			return up
		end
		if king.out and not at then
			return nil
		end
		local feet = at or kingSpot()
		if not feet then
			return nil
		end
		local m = Creatures.spawnOne("Brute", feet, toward, { fixed = true, debug = at ~= nil })
		if m then
			king.model = m
			king.out = true
			king.nextCall = 0
			king.callUntil = nil
			king.satedUntil = 0
			king.nextRoam = t + rand(KING.roam[1], KING.roam[2])
			king.calls = 0
		end
		return m
	end

	-- It calls now, onto `who` (debug: whatever its timer, the hour and the ceiling; never past
	-- KING.cap of its own).
	function Creatures.kingCall(who: Player): string
		local m = kingUp()
		local root = m and m.PrimaryPart
		local wr = rootOf(who)
		if not m or not root or not wr then
			return "no king up (night king here)"
		end
		local t = os.clock()
		if king.callUntil and t < king.callUntil then
			return "it's calling already"
		end
		king.satedUntil = 0
		if kingCalls(m, t, root, who, wr, true) then
			return string.format(
				"it calls: %d of its own up of %d, more out in %.1fs",
				broughtBy("King"),
				KING.cap,
				KING.callAt
			)
		end
		return if broughtBy("King") >= KING.cap
			then string.format("all %d of its own are up", KING.cap)
			else "nowhere to bring them out"
	end

	function Creatures.kingReport(from: Vector3?): string
		local m = king.model
		if not m or not m.Parent then
			return if king.out then "king: gone" else "king: not out tonight"
		end
		if not alive(m) then
			return string.format("king: dead · %d of its own still up", broughtBy("King"))
		end
		local t = os.clock()
		local hp, full = Game.Minions.healthOf(m)
		return string.format(
			"king: %s%s, %s, hp %.1f/%d · %d/%d of its own up, %d calls · next call %s",
			tostring(m:GetAttribute("MinionState")),
			if king.callUntil then " (calling)" elseif t < king.satedUntil then " (sated)" else "",
			distOf(m, from),
			hp or 0,
			full or KING.health,
			broughtBy("King"),
			KING.cap,
			king.calls,
			if t >= king.nextCall
				then "the moment it's after someone"
				else string.format("in %ds", math.ceil(king.nextCall - t))
		)
	end

	-- The shades ----------------------------------------------------------------------------------------

	type ShadeInfo = { called: boolean }
	local shades: { [Model]: ShadeInfo } = {} -- the originals (the four that come aren't in it)
	local shadeSaid = false

	-- Where the `i`th of an original's four comes out: round `at`, fanned off `away` (straight behind
	-- it, as whoever hurt it sees it). Never in the base camp, but a debug shade's.
	local function kinSpot(at: Vector3, away: Vector3, i: number, dbg: boolean?): Vector3?
		local deg = SHADE.fan[(i - 1) % #SHADE.fan + 1]
		local dir = CFrame.Angles(0, RAD(deg), 0):VectorToWorldSpace(away)
		return spotNear(at, dir, rand(SHADE.dist[1], SHADE.dist[2]), SHADE.clear, nil, dbg)
	end

	-- One of the crew has hurt an original (or killed it): the first time, SHADE.kin more come out of
	-- the shadows round it, one after another, and go for whoever did it.
	local function shadeCall(model: Model, by: Player?)
		local s = shades[model]
		local root = model.PrimaryPart
		if not s or s.called or not root or not by or not by.Parent then
			return
		end
		local dbg = debugOne(model)
		if not dbg and roomLeft() <= 0 then
			return -- (06:00 on, nothing new comes out: not these either)
		end
		s.called = true
		model:SetAttribute("ShadeCalled", true)
		local at = root.Position
		local br = rootOf(by)
		local away = flat(at - (if br then br.Position else at + root.CFrame.LookVector))
		away = if away.Magnitude > 0.5 then away.Unit else Vector3.zAxis
		groupN += 1
		local id = groupN
		local kin: { Model } = {}
		groups[id] = kin
		for i = 1, SHADE.kin do
			local feet = kinSpot(at, away, i, dbg) or ground(at) or at
			task.delay(SHADE.every * i, function()
				if shades[model] ~= s or not by.Parent then
					return -- (the heist's over, or they've gone)
				end
				local r = rootOf(by)
				local opts = { group = id, by = "Shade", debug = dbg }
				local m = Creatures.spawnOne("ShadeKin", feet, if r then r.Position else nil, opts)
				if m then
					table.insert(kin, m)
					Creatures.rouse(m, by) -- (the monster mask: they hurt its kin, it doesn't let them be)
					Game.Minions.engage(m, by, i > 1) -- (the first of them hisses; the rest just come)
				end
			end)
		end
		if not shadeSaid then
			shadeSaid = true
			task.delay(1.6, function()
				thinkNear(at, 90, SHADE_LINE)
			end)
		end
	end

	function defs.Shade(): { [string]: any }
		return {
			alias = "Shade",
			build = EnemyRig.builder("Shade"),
			onSpawn = function(m: Model)
				EnemyRig.animate(m, { lookIdle = true })
			end,
			health = SHADE.health,
			speed = 17.5,
			wander = 4,
			sight = 55,
			sightRange = outdoorSight,
			hearing = 0.5,
			reach = 4.6,
			damage = 24,
			biteCooldown = 1.05,
			knock = 0.2,
			knockback = 0.45,
			stagger = 0.45,
			finisher = { reach = 2.6, time = 1.7 },
			shriek = 0,
			drops = { ammo = { 0.5, 2, 4 }, coins = { 0.6, 2, 5 } },
			leash = 90,
			-- It keeps to its dark spot: whoever comes near it, it trails (out of their sight, closing
			-- in), and a beam held on it drives it back every time.
			stalk = {
				when = gate,
				range = SHADE.range,
				far = 40,
				near = 12,
				closeTime = 45,
				speed = 14,
				spot = 22,
				exposed = 6,
				patience = 4,
				light = 62,
				lightCone = 26,
				bold = 99,
				giveUp = 30,
				persist = 3,
				perTarget = 1,
				leash = SHADE.leash,
				safe = function(pos: Vector3): boolean
					return refuge(pos)
				end,
				onRepel = onRepel,
			},
			warn = {
				range = 60,
				near = 10,
				rustle = {},
				step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
				brush = { "StalkStep1", "StalkStep3" },
				crack = { "StalkCrack1" },
				run = { "StalkBrush1", "StalkBrush2" },
				crackChance = 0.05,
				pitch = 0.95,
				volume = 0.45,
			},
			voice = 0.7,
			sounds = { Alert = "N1CreepHiss", Bite = "N1CreepSlash", Hit = "N1GrinHit", Die = "N1CreepDie" },
			inspect = {
				"The mask's the only part of it the light picks out.",
				"There's no face under the mask. Just more of the black.",
			},
			killTitle = "UNSEEN",
			killText = "There was one of them. Then you hit it.",
			feedText = "was taken by the things in the dark",
			resultText = "Taken in the dark",
			rewardName = "shade",
			agent = { AgentRadius = 1.2, AgentHeight = 7, AgentCanJump = false },
			hold = guarded(nil),
			onHurt = function(model: Model, by: Player?, _opts: any)
				shadeCall(model, by)
			end,
			onDeath = function(model: Model, killer: Player?)
				shadeCall(model, killer)
			end,
		}
	end

	-- One of the four: the same thing, a little frailer, that brings nobody and follows you anywhere.
	function defs.ShadeKin(): { [string]: any }
		local def = defs.Shade()
		def.health = SHADE.kinHealth
		def.onHurt = nil
		def.onDeath = nil
		def.unreachable = { leave = true }
		def.leash = 200
		def.stalk.range = 130
		def.stalk.leash = 480
		def.stalk.perTarget = SHADE.kin + 1 -- (all of them, and the one they came for, on one of you)
		return def
	end

	-- A dark spot for an original: a yard's dark edge, a dark stretch of road or the woods, out of
	-- everyone's sight, away from the lamps, the truck, the old house and the other originals.
	local function darkSpot(): Vector3?
		local truck = map and map.TruckSpot
		for i = 1, 18 do
			local g: Vector3?
			if i % 3 == 1 then
				g = Creatures.yardSpot(nil, 0, math.huge, SHADE.clearOf)
			elseif i % 3 == 2 then
				g = Creatures.streetSpot(nil, 0, math.huge, SHADE.clearOf)
			else
				g = Creatures.wildSpot(nil, 0, math.huge, SHADE.clearOf)
			end
			if
				g
				and not lampNear(g, SHADE.lamp)
				and not oldHouseGrounds(g, 20)
				and not (typeof(truck) == "CFrame" and flatDist(truck.Position, g) < SHADE.truck)
				and roomFor(g, CREEP_BOX)
			then
				local apart = true
				for m in shades do
					local r = alive(m) and m.PrimaryPart
					if r and flatDist(r.Position, g) < SHADE.apart then
						apart = false
						break
					end
				end
				if apart then
					return g
				end
			end
		end
		return nil
	end

	-- An original, alone in a dark spot (`at`: there instead, debug).
	function Creatures.shade(at: Vector3?): Model?
		if not Game then
			return nil
		end
		local feet = at or darkSpot()
		if not feet then
			return nil
		end
		local m = Creatures.spawnOne("Shade", feet, nil, { fixed = true, debug = at ~= nil })
		if m then
			shades[m] = { called = false }
		end
		return m
	end

	-- `n` originals, each in its own dark spot. Returns how many found one.
	function Creatures.shades(n: number): number
		local count = 0
		for _ = 1, n do
			if Creatures.shade() then
				count += 1
			end
		end
		return count
	end

	-- Originals still up.
	function Creatures.shadesUp(): number
		local n = 0
		for m in shades do
			if alive(m) then
				n += 1
			end
		end
		return n
	end

	-- Has this original called its four? nil: it isn't an original.
	function Creatures.shadeCalled(model: Model): boolean?
		local s = shades[model]
		return if s then s.called else nil
	end

	function Creatures.shadeReport(from: Vector3?): string
		local rows = {}
		for m, s in shades do
			if m.Parent then
				table.insert(
					rows,
					string.format(
						"%s %s, %s",
						if alive(m) then tostring(m:GetAttribute("MinionState")) else "dead",
						distOf(m, from),
						if s.called then "has called" else "hasn't called"
					)
				)
			end
		end
		return string.format(
			"shades: %d originals up%s · %d of the ones they called up",
			Creatures.shadesUp(),
			if #rows > 0 then " (" .. table.concat(rows, "; ") .. ")" else "",
			broughtBy("Shade")
		)
	end

	-- The walker ----------------------------------------------------------------------------------------

	type Walker = {
		mode: string, -- "Walk" | "Stare" | "Charge" | "Search" (the model's Walker attribute)
		route: { Vector3 }, -- the waypoints ahead, the next first
		lap: string, -- what it's walking: "ring" | "street" | "edge" | "beat"
		beat: Vector3?, -- (debug, put far from the park) the middle of its own small round
		ring: number, -- (the park) the ring point it's at or making for, and which way round it goes
		dir: number,
		from: number?, -- (no park) the road node it left and the one it's walking to, and its side
		to: number?,
		side: number,
		legAt: number, -- (no next leg sooner than)
		walkT: number, -- its last walking tick; seconds spent on this waypoint, of those it's allowed
		spent: number,
		allow: number,
		nextLook: number,
		stare: Player?,
		seenAt: number,
		nextCharge: number,
		chargeAt: number,
		chaseAt: number, -- Minions last had it after someone at
		lastSeen: Vector3?,
		searchUntil: number,
		calmUntil: number,
	}
	local walkers: { [Model]: Walker } = {}
	local parkPlanned: any = nil -- (false: no park in this town)

	-- The park's walk: waypoints round its ring path, and at each of the through path's two gates
	-- (where it crosses the ring, +z and -z) the way out between the hedges (`out`) and the two ends
	-- of the roadside along that side of the park (`a`, `b`).
	local function parkPlan(): any
		if parkPlanned ~= nil then
			return parkPlanned or nil
		end
		parkPlanned = false
		local park = map and map.Park
		if type(park) ~= "table" or typeof(park.center) ~= "Vector3" or typeof(park.size) ~= "Vector3" then
			return nil
		end
		local c: Vector3 = park.center
		local hw, hd = park.size.X / 2, park.size.Z / 2
		local r = math.min(SKIN.ring, math.min(hw, hd) - 12)
		if r < 16 then
			return nil
		end
		local function at(x: number, z: number): Vector3
			return V3(c.X + x, c.Y + 3, c.Z + z)
		end
		local ring: { Vector3 } = {}
		for i = 1, SKIN.points do
			local a = (i - 1) / SKIN.points * math.pi * 2
			ring[i] = at(math.cos(a) * r, math.sin(a) * r)
		end
		local gates: { [number]: { out: Vector3, a: Vector3, b: Vector3 } } = {}
		for _, s in { 1, -1 } do
			local i = math.round(SKIN.points * (if s == 1 then 0.25 else 0.75)) + 1
			local z = s * (hd + SKIN.kerb)
			gates[i] = { out = at(0, z), a = at(-(hw - SKIN.corner), z), b = at(hw - SKIN.corner, z) }
		end
		parkPlanned = { center = c, ring = ring, gates = gates }
		return parkPlanned
	end

	-- Its next leg, once it's walked the last: on round the ring to the next gate, or (at a gate, now
	-- and then) out to the roadside, along it to one corner of the park, back past the gate to the
	-- other, and in again. No park: the sidewalks as the cultists walk them, else the dark edge.
	local function walkerRoute(w: Walker, here: Vector3)
		local beat = w.beat
		if beat then
			w.lap = "beat"
			w.route = {}
			local a0 = rng:NextNumber(0, math.pi * 2)
			for i = 1, 6 do
				local a = a0 + w.dir * (i - 1) / 6 * math.pi * 2
				local g = ground(beat + V3(math.cos(a), 0, math.sin(a)) * SKIN.beat)
				if g and not refuge(g) and roomFor(g, CREEP_BOX) then
					table.insert(w.route, g + V3(0, 3, 0))
				end
			end
			return
		end
		local plan = parkPlan()
		if plan then
			local way = plan.gates[w.ring]
			if way and w.lap ~= "street" and rng:NextNumber() < SKIN.street then
				w.lap = "street"
				local first, second = way.a, way.b
				if rng:NextNumber() < 0.5 then
					first, second = second, first
				end
				w.route = { way.out, first, way.out, second, way.out, plan.ring[w.ring] }
				return
			end
			w.lap = "ring"
			w.route = {}
			repeat
				w.ring = (w.ring - 1 + w.dir) % #plan.ring + 1
				table.insert(w.route, plan.ring[w.ring])
			until plan.gates[w.ring] or #w.route >= #plan.ring
			return
		end
		local nexts = (w.to and adjacency()[w.to]) or {}
		local choices = {}
		for _, n in nexts do
			if n ~= w.from then
				table.insert(choices, n)
			end
		end
		if #choices == 0 then
			choices = nexts
		end
		if w.to and #choices > 0 then
			local n = choices[rng:NextInteger(1, #choices)] -- (a dead end: back up the other side)
			w.from, w.to = w.to, n
			local p = sidewalk(w.from :: number, n, w.side)
			if p then
				w.lap = "street"
				w.route = { p + V3(0, 3, 0) }
				return
			end
		end
		local e = edgePoint(here)
		w.lap = "edge"
		w.route = if e then { e + V3(0, 3, 0) } else {}
	end

	-- (No waypoint of its walk is in the base camp, whatever the map's park and roads are; a debug
	-- one's can be.)
	local function walkerLeg(w: Walker, here: Vector3, dbg: boolean?)
		walkerRoute(w, here)
		if not dbg then
			for i = #w.route, 1, -1 do
				if inBase(w.route[i]) then
					table.remove(w.route, i)
				end
			end
		end
	end

	local function walkerMode(model: Model, w: Walker, mode: string)
		if w.mode ~= mode then
			w.mode = mode
			model:SetAttribute("Walker", mode)
		end
	end

	-- In its plain view: within SKIN.see, a clear line, not hidden, not in a bush, not indoors.
	local function walkerSees(eye: Vector3, p: Player, pr: BasePart): boolean
		if p:GetAttribute("Hidden") or p:GetAttribute("InBush") or p:GetAttribute("InCutscene") then
			return false
		end
		local at = pr.Position
		if (at - eye).Magnitude > SKIN.see or refuge(at) or Creatures.sheltered(at, eye) then
			return false
		end
		return clearLine(eye, at + V3(0, 1.5, 0))
	end

	local function walkerHold(model: Model, t: number): boolean
		threshold(model)
		local w = walkers[model]
		local root = model.PrimaryPart
		if not w or not root then
			return false
		end
		local here = root.Position
		local eye = here + V3(0, 2, 0)
		local st = model:GetAttribute("MinionState")
		-- Coming for someone (its own charge, or it's been hit): that's Minions' chase.
		if st == "Chase" or st == "Hurt" then
			walkerMode(model, w, "Charge")
			w.chaseAt = t
			w.stare = nil
			local _, pr = targetOf(model)
			if pr then
				refreshRays()
				if clearLine(eye, pr.Position + V3(0, 1.5, 0)) then
					w.lastSeen = pr.Position
				end
			end
			return false
		end
		if w.mode == "Charge" then
			if t - w.chaseAt < 0.6 then
				return false
			end
			if t - w.chargeAt < 1.5 then
				w.nextCharge = t + SKIN.again -- (it came to nothing at once: they're somewhere it can't see)
			end
			-- Lost them: to where it last saw them, as to a noise, and it looks about there a while.
			local last = w.lastSeen
			w.lastSeen = nil
			if last and t >= w.calmUntil and Game.Minions.investigate(model, last) then
				walkerMode(model, w, "Search")
				w.searchUntil = t + SKIN.search
				return false
			end
			walkerMode(model, w, "Walk")
		elseif w.mode == "Search" then
			if t < w.searchUntil and t >= w.calmUntil then
				return false
			end
			walkerMode(model, w, "Walk")
		end
		-- Its walk. Whoever's in plain view: close, it comes; else it stops and stares.
		if t < w.calmUntil then
			w.stare = nil
		elseif t >= w.nextLook then
			w.nextLook = t + SKIN.look
			refreshRays()
			local best: Player?, bestD: number = nil, math.huge
			for _, p in survivors() do
				local pr = rootOf(p)
				-- (The monster mask: someone it lets be it neither runs at nor stops to stare at.)
				if pr and walkerSees(eye, p, pr) and not Creatures.letsBe(model, p) then
					local dist = (pr.Position - here).Magnitude
					if dist < SKIN.charge and t >= w.nextCharge and t >= (spared[p] or 0) and onFoot(p) then
						walkerMode(model, w, "Charge")
						w.chaseAt, w.chargeAt = t, t
						w.lastSeen = pr.Position
						w.stare = nil
						Game.Minions.rehome(model, here) -- (its leash: from where it starts to run)
						Game.Minions.engage(model, p)
						return false
					end
					if dist < bestD then
						best, bestD = p, dist
					end
				end
			end
			if best then
				w.stare, w.seenAt = best, t
			end
		end
		local sp = w.stare
		if sp then
			local pr = if sp.Parent and Game.Survivors.isAlive(sp) then rootOf(sp) else nil
			if pr and t - w.seenAt <= SKIN.lookAway then
				walkerMode(model, w, "Stare")
				task.defer(face, root, pr.Position)
				return true -- (stopped where it was, turned to them)
			end
			w.stare = nil
		end
		walkerMode(model, w, "Walk")
		w.spent += math.clamp(t - w.walkT, 0, 0.3)
		w.walkT = t
		local goal: Vector3? = w.route[1]
		if goal and (flatDist(goal, here) < SKIN.arrive or w.spent > w.allow) then
			table.remove(w.route, 1)
			goal = nil
		end
		if not goal then
			if #w.route == 0 and t >= w.legAt then
				w.legAt = t + 1
				walkerLeg(w, here, debugOne(model))
			end
			goal = w.route[1]
			if not goal then
				return true -- (nowhere to walk just now: it stands)
			end
			w.spent = 0
			w.allow = flatDist(goal, here) / SKIN.walk * 1.5 + SKIN.patience
		end
		-- (Wherever it's walked to is home: Minions' leash is from where it starts to run.)
		Game.Minions.rehome(model, here)
		Game.Minions.walk(model, goal, SKIN.walk)
		return true
	end

	function defs.Skinwalker(): { [string]: any }
		return {
			alias = "Skinwalker",
			stays = true, -- (the park's its own: a kill isn't its cue to go)
			build = EnemyRig.builder("Skinwalker"),
			onSpawn = function(m: Model)
				EnemyRig.animate(m) -- (no looking about: stood still, it's looking at you)
			end,
			health = SKIN.health,
			speed = SKIN.speed,
			wander = SKIN.walk,
			sight = SKIN.sight,
			sightRange = outdoorSight,
			hearing = 0, -- (a noise doesn't take it off its walk)
			reach = 4.8,
			damage = 28,
			biteCooldown = 1,
			knock = 0.3,
			knockback = 0.35,
			stagger = 0.35,
			poise = 1.2,
			finisher = { reach = 2.6, time = 1.9 },
			-- No voice (2026-12-13, the lead: "i think it was the pale man's sound effect, like the
			-- all white creature, i think it says no when you get away maybe?", after asking twice
			-- for "the sound effects the cultists make" to go: "its annoying"). It had three, all a
			-- man's: a yell each time it saw someone (Alert "N1CaveDie", slowed, with a shriek of 120
			-- that other things came to), and a grunt or a gasp every few seconds to anyone within
			-- 95 studs, all night, as its far-off and close-by cues (the cultists' old grunt:
			-- "CareerCultGrunt", and "CareerOxygenInhale"). All three are out: it sees you in
			-- silence, and what's left to hear it by is its steps and a twig. Its strike, the blow
			-- that lands on it and its death keep their sounds.
			shriek = 0,
			drops = { ammo = { 0.6, 2, 5 }, coins = { 0.7, 3, 6 } },
			leash = SKIN.leash,
			warn = {
				range = 95,
				near = 14,
				rustle = {},
				step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
				brush = { "Rattle" },
				crack = { "CareerTwig", "StalkCrack2" },
				run = { "StalkCrash1", "StalkCrash2" },
				crackChance = 0.2,
				pitch = 0.93,
				volume = 0.75,
			},
			voice = 0.72,
			sounds = { Bite = "N1GrinBite", Hit = "N1CaveHit", Die = "N1GrinDie" },
			inspect = {
				"It looks like a man. Almost. The grin goes back too far.",
				"It only stood there and looked. Until I got close.",
			},
			killTitle = "TOO CLOSE",
			killText = "He only stood and watched you. Then you walked up to him.",
			feedText = "walked up to the man in the park",
			resultText = "Got too close to the man in the park",
			rewardName = "pale man",
			agent = { AgentRadius = 1.2, AgentHeight = 7, AgentCanJump = false },
			hold = walkerHold,
		}
	end

	local function newWalker(dir: number): Walker
		return {
			mode = "",
			route = {},
			lap = "",
			beat = nil,
			ring = 1,
			dir = dir,
			from = nil,
			to = nil,
			side = if rng:NextNumber() < 0.5 then 1 else -1,
			legAt = 0,
			walkT = 0,
			spent = 0,
			allow = 0,
			nextLook = 0,
			stare = nil,
			seenAt = 0,
			nextCharge = 0,
			chargeAt = 0,
			chaseAt = 0,
			lastSeen = nil,
			searchUntil = 0,
			calmUntil = 0,
		}
	end

	-- Where a new one starts, its walk from there set in `w`: on the park's ring path at a point that
	-- isn't a gate, out of sight where it can be and away from any other (no park: a sidewalk nobody
	-- can see, else the dark edge). `at` (debug): there instead; near the park it walks to the ring
	-- from there, anywhere else its round is where it stands.
	local function walkerStart(w: Walker, at: Vector3?): Vector3?
		local plan = parkPlan()
		if at and not (plan and flatDist(at, plan.center) <= SKIN.parkReach) then
			w.beat = at
			return at
		end
		if plan then
			local pick, pickScore = nil, -math.huge
			for i, p in plan.ring do
				if not plan.gates[i] then
					local score = rng:NextNumber()
					if at then
						score = -flatDist(p, at)
					else
						if hidden(p, 50) then
							score += 10
						end
						for m in walkers do
							local r = alive(m) and m.PrimaryPart
							if r and flatDist(r.Position, p) < 40 then
								score -= 5
							end
						end
					end
					if score > pickScore then
						pick, pickScore = i, score
					end
				end
			end
			w.ring = pick or 1
			return at or ground(plan.ring[w.ring]) or (plan.ring[w.ring] - V3(0, 3, 0))
		end
		local nodes = (map and map.Road and map.Road.nodes) or {}
		local adj = adjacency()
		for _ = 1, 20 do
			if #nodes < 2 then
				break
			end
			local a = rng:NextInteger(1, #nodes)
			local nexts = adj[a]
			if nexts and #nexts > 0 then
				local b = nexts[rng:NextInteger(1, #nexts)]
				local p = sidewalk(b, a, w.side)
				if p and not refuge(p) and hidden(p, 80) then
					w.from, w.to = b, a
					return p
				end
			end
		end
		return edgePoint(nil)
	end

	-- A walker on its route (`at`: there instead, debug).
	function Creatures.walker(at: Vector3?): Model?
		if not Game then
			return nil
		end
		local count = 0
		for _ in walkers do
			count += 1
		end
		local w = newWalker(if count % 2 == 0 then 1 else -1) -- (two go round opposite ways)
		local feet = walkerStart(w, at)
		if not feet then
			return nil
		end
		local m = Creatures.spawnOne("Skinwalker", feet, nil, { fixed = true, debug = at ~= nil })
		if m then
			walkers[m] = w
			walkerMode(m, w, "Walk")
		end
		return m
	end

	function Creatures.walkerReport(from: Vector3?): string
		local rows = {}
		local t = os.clock()
		for m, w in walkers do
			if m.Parent then
				local goal = w.route[1]
				local r = m.PrimaryPart
				table.insert(
					rows,
					string.format(
						"%s%s, %s, on the %s%s",
						if alive(m) then w.mode else "dead",
						if w.stare then " at " .. w.stare.Name elseif t < w.calmUntil then " (calm)" else "",
						distOf(m, from),
						if w.lap ~= "" then w.lap else "way",
						if goal and r then string.format(", %.0f to its next point", flatDist(goal, r.Position)) else ""
					)
				)
			end
		end
		return string.format(
			"walkers: %s · %s",
			if #rows > 0 then table.concat(rows, "; ") else "none",
			if parkPlan() then "the park's ring and roadside" else "no park: the sidewalks"
		)
	end

	-- Somewhere in the park to watch them from (debug): on the plaza by the fountain, in their view
	-- from all round the ring and out of their charge.
	function Creatures.parkSpot(): Vector3?
		local plan = parkPlan()
		return if plan then plan.center + V3(14, 3, 0) else nil
	end

	-- The nearest `key` that's up to `from` (debug).
	function Creatures.nearestOf(key: string, from: Vector3): Model?
		local best, bestD = nil, math.huge
		for m, info in tracked do
			local r = m.PrimaryPart
			if info.key == key and r and alive(m) then
				local dist = (r.Position - from).Magnitude
				if dist < bestD then
					best, bestD = m, dist
				end
			end
		end
		return best
	end

	-- The three in a line (Monsters.describe).
	function Creatures.fixedReport(): string
		local modes = {}
		for m, w in walkers do
			if alive(m) then
				table.insert(modes, w.mode)
			end
		end
		return string.format(
			"king %s (%d/%d of its own) · shades %d (+%d called) · walkers %s",
			if kingUp() then "up" elseif king.out then "dead" else "not out",
			broughtBy("King"),
			KING.cap,
			Creatures.shadesUp(),
			broughtBy("Shade"),
			if #modes > 0 then table.concat(modes, ", ") else "none"
		)
	end

	-- What the rest of the file needs of the three (Fixed, at the top) ---------------------------------

	-- One of them's gone from the world.
	function Fixed.gone(m: Model)
		shades[m] = nil
		walkers[m] = nil
	end

	-- A life lost beside `m`. True if it's the king or a walker: they don't walk off like the rest,
	-- they're there all night. The king stands where it is a while, a walker takes up its walk again,
	-- and whoever that was has time to get up and go.
	function Fixed.lifeLost(m: Model, t: number): boolean
		local w = walkers[m]
		if m == king.model then
			king.satedUntil = t + KING.sated
			king.nextCall = math.max(king.nextCall, t + KING.sated + 6)
			return true
		elseif w then
			w.calmUntil = t + SKIN.calm
			w.stare = nil
			return true
		end
		return false
	end

	-- A new night: no king yet, no shades, no walkers, and the park's walk planned again.
	function Fixed.forget()
		table.clear(shades)
		table.clear(walkers)
		shadeSaid = false
		parkPlanned = nil
		king.model, king.out, king.said = nil, false, false
		king.nextCall, king.callUntil, king.face = 0, nil, nil
		king.satedUntil, king.nextRoam, king.calls = 0, 0, 0
	end

	-- The base camp's trial (Creatures.baseTrial): the three's own ways of picking a spot.
	function Fixed.trial(try: any, n: number, anchor: (number) -> Vector3, anyWay: () -> Vector3)
		local few = math.max(20, math.floor(n / 5)) -- (these three try many spots a time themselves)
		try("the king's spot", few, kingSpot)
		try("the king's pack", n, function(i: number): Vector3?
			local o = anchor(i)
			return packSpot(o, o + anyWay() * 30, false)
		end)
		try("a shade's dark spot", few, darkSpot)
		try("a shade's four", n, function(i: number): Vector3?
			return kinSpot(anchor(i), anyWay(), i, false)
		end)
		try("a walker's start", few, function(): Vector3?
			return walkerStart(newWalker(1), nil)
		end)
		-- (Its walk: the park's ring and roadside as planned, then legs of it as they're handed out.)
		local plan = parkPlan()
		local points: { Vector3 } = {}
		if plan then
			for i, p in plan.ring do
				table.insert(points, p)
				local way = plan.gates[i]
				if way then
					table.insert(points, way.out)
					table.insert(points, way.a)
					table.insert(points, way.b)
				end
			end
		end
		try("the park walk's points", #points, function(i: number): Vector3?
			return points[i]
		end)
		local legs = newWalker(1)
		try("a walker's leg", n, function(i: number): Vector3?
			if #legs.route == 0 then
				walkerLeg(legs, anchor(i), false)
			end
			return table.remove(legs.route, 1)
		end)
	end
end

-- The abandoned house's stock ------------------------------------------------------------------------
-- Dormant at its spots (idle, out of sight) until someone's inside or a set of its boards comes
-- off; then they hunt it like any of their kind, never past its grounds (house.leash).

type Housed = { house: any, home: Vector3, dormant: boolean, cellar: boolean, center: Vector3, radius: number }
local housed: { [Model]: Housed } = {}
local stocked: any = nil -- (the house tonight)
local boards: { Instance } = {}
local boardOpen: { [Instance]: boolean } = {}

local function wakeOne(model: Model, toward: Vector3?, force: boolean?)
	local h = housed[model]
	if not h or not h.dormant or (h.cellar and not force) then
		return -- (the cellar's wait for the cell door: wakeCellar)
	end
	h.dormant = false
	h.cellar = false
	if toward then
		task.delay(rand(0, 0.8), function()
			if model.Parent then
				Game.Minions.investigate(model, toward)
			end
		end)
	end
end

local function houseHold(inner: ((Model, number) -> boolean)?): (Model, number) -> boolean
	return function(model: Model, t: number): boolean
		local h = housed[model]
		local root = model.PrimaryPart
		if not h or not root then
			return if inner then inner(model, t) else false
		end
		if h.dormant then
			return true -- (stood where it waits, in the dark)
		end
		-- Never past the house's grounds: whoever it was after out there, it lets be a while, and
		-- goes back in.
		local p, pr = targetOf(model)
		if p and pr and flatDist(pr.Position, h.center) > h.radius + 4 then
			Game.Minions.forget(model, p, 8)
			Game.Minions.investigate(model, h.home)
		elseif flatDist(root.Position, h.center) > h.radius then
			if p then
				Game.Minions.forget(model, p, 6)
			end
			Game.Minions.investigate(model, h.home)
		end
		return if inner then inner(model, t) else false
	end
end

local function houseHurt(model: Model, _by: Player?, _opts: any)
	local root = model.PrimaryPart
	wakeOne(model, nil, true)
	if root then
		for other, h in housed do
			local orr = other.PrimaryPart
			if h.dormant and orr and (orr.Position - root.Position).Magnitude < 25 then
				wakeOne(other, root.Position)
			end
		end
	end
end

local function houseVariant(def: { [string]: any }, inner: ((Model, number) -> boolean)?): { [string]: any }
	local d = table.clone(def)
	d.stalk = nil -- (no trailing: it's in there, waiting)
	d.sightRange = nil
	d.leash = 60
	d.hold = houseHold(inner)
	local hurt = def.onHurt
	d.onHurt = function(model: Model, by: Player?, opts: any)
		houseHurt(model, by, opts)
		if hurt then
			hurt(model, by, opts)
		end
	end
	d.onDeath = def.onDeath
	d.killTitle = "THE HOUSE AT THE END"
	d.killText = "Everybody knew to leave that house alone."
	d.feedText = "didn't come out of the old house"
	d.resultText = "Never came out of the old house"
	return d
end

-- Setup ---------------------------------------------------------------------------------------------

local function define()
	local creep = defs.Creep()
	local creepHold = creep.hold
	local grinner = defs.Grinner()
	local calledG = defs.Grinner()
	-- The teacher's (Monsters): tougher and quicker, and they come looking.
	calledG.health = 9
	calledG.speed = QUICK.called
	calledG.sight = 70
	calledG.poise = 1.8
	calledG.stalk = table.clone(grinner.stalk)
	calledG.stalk.closeTime = 40
	calledG.stalk.bold = 1
	calledG.stalk.spot = 46
	calledG.inspect = {
		"It came when he called. They all did.",
		"Still grinning. It knew whose voice that was.",
	}
	calledG.killText = "He called them out of the trees, and they came."
	calledG.rewardName = "grinner"
	local hall = defs.Hall()
	local cult = defs.Cultist()
	local gnome = defs.Gnome()
	local dog = defs.Dog()
	local big, bigGrinner, bigShade = defs.Bigfoot(), defs.BigGrinner(), defs.BigShade()
	local bigger, biggerShade = defs.Bigger(), defs.BiggerShade() -- (after the first's: copies of them)
	local king, summoned = defs.Brute(), defs.Summoned()
	local shade, shadeKin = defs.Shade(), defs.ShadeKin()
	local skinwalker = defs.Skinwalker()
	-- Let be a while, every creature out here heals back up (Minions' regen: server/Regen), the
	-- house's too (its variants are copies). Not the cultists: they're people, and people don't.
	for _, def in
		{
			creep,
			grinner,
			calledG,
			hall,
			gnome,
			dog,
			big,
			bigGrinner,
			bigShade,
			bigger,
			biggerShade,
			king,
			summoned,
			shade,
			shadeKin,
			skinwalker,
		}
	do
		def.regen = REGEN
	end
	local M = Game.Minions
	M.define(K.Creep, creep)
	M.define(K.Grinner, grinner)
	M.define(K.Called, calledG)
	M.define(K.Hall, hall)
	M.define(K.Cultist, cult)
	M.define(K.Gnome, gnome)
	M.define(K.Dog, dog)
	M.define(K.Bigfoot, big)
	M.define(K.BigGrinner, bigGrinner)
	M.define(K.BigShade, bigShade)
	M.define(K.Bigger, bigger)
	M.define(K.BiggerShade, biggerShade)
	M.define(K.Brute, king)
	M.define(K.Summoned, summoned)
	M.define(K.Shade, shade)
	M.define(K.ShadeKin, shadeKin)
	M.define(K.Skinwalker, skinwalker)
	-- (The house: the same bodies, inside. Creep's hold had the threshold in front of Night 1's.)
	local houseCreep = houseVariant(creep, nil)
	houseCreep.hold = houseHold(function(model: Model, t: number): boolean
		return creepHold(model, t)
	end)
	M.define(K.HouseCreep, houseCreep)
	M.define(K.HouseGrinner, houseVariant(grinner, nil))
	M.define(K.HouseHall, houseVariant(hall, hallHold))
end

-- A life gone (caught out here, shot, arrested, anything): whatever was round them thinks that's
-- that. It walks off and is gone, after its next one somewhere else, unless someone else is right
-- there to go for. (The killer's own leave is Minions' leaveAfter, and only with a life to spare;
-- this is the rest of the pack, and a last life too. The old house's and the cult's keep to their
-- own ways. The king and the walkers don't go, they stay all night: the king stands where it is a
-- while, a walker takes up its walk again, and whoever that was has time to get up and go.)
local DONE_RADIUS = 45
local NEXT_PREY = 28
function Creatures.onPlayerDied(player: Player, position: Vector3?)
	Big.lifeLost(player, position) -- (the big one, passive: it's done with them; the bigger one waits)
	local dp = Game and Game.Survivors and Game.Survivors.deathPositions
	local at = position or (dp and dp[player])
	if not at then
		local r = Game and Game.Survivors and Game.Survivors.root(player)
		at = r and r.Position
	end
	if not at then
		return
	end
	local from: Vector3 = at
	task.delay(0.8, function()
		local others: { Vector3 } = {}
		for _, p in Game.Survivors.alivePlayers() do
			local r = p ~= player and Game.Survivors.root(p)
			if r then
				table.insert(others, r.Position)
			end
		end
		local t = os.clock()
		for m in tracked do
			local root = m.PrimaryPart
			local h = m:FindFirstChildOfClass("Humanoid")
			if not m.Parent or not root or not h or h.Health <= 0 or housed[m] or cultOf[m] then
				continue
			end
			if flatDist(root.Position, from) > DONE_RADIUS then
				continue
			end
			local prey = false
			for _, o in others do
				if (o - root.Position).Magnitude < NEXT_PREY then
					prey = true
					break
				end
			end
			if not prey and not Fixed.lifeLost(m, t) then
				pcall(Game.Minions.leave, m, from)
			end
		end
	end)
end

-- The town's walls, for server/Clearance (every way a creature walks keeps its body off them): each
-- building's Shell (walls, roof), Windows and Doors, and the flat box round them. Their parts are
-- read as they stand each time (a window broken, a wall knocked through: Clearance only counts what
-- still collides), so this is once a town.
local function walls()
	local list: { Instance } = {}
	local zones = {}
	table.clear(wallRoots)
	table.clear(rects)
	for _, house in (map and map.Houses) or {} do
		local model = if type(house) == "table" then house.model else nil
		if typeof(model) ~= "Instance" then
			continue
		end
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, name in WALL_FOLDERS do
			local f = model:FindFirstChild(name)
			if not f then
				continue
			end
			table.insert(list, f)
			wallRoots[f] = true
			for _, part in f:GetDescendants() do
				if part:IsA("BasePart") then
					local cf, half = part.CFrame, part.Size / 2
					local rt, up, lk = cf.RightVector, cf.UpVector, cf.LookVector
					local ex = math.abs(rt.X) * half.X + math.abs(up.X) * half.Y + math.abs(lk.X) * half.Z
					local ez = math.abs(rt.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(lk.Z) * half.Z
					x0, x1 = math.min(x0, cf.X - ex), math.max(x1, cf.X + ex)
					z0, z1 = math.min(z0, cf.Z - ez), math.max(z1, cf.Z + ez)
				end
			end
		end
		if x1 > x0 then
			local zone = { x0 = x0, x1 = x1, z0 = z0, z1 = z1 }
			rects[house] = zone
			table.insert(zones, zone)
		end
	end
	Clearance.set(list, zones)
end

function Creatures.setup(game_: any, map_: any, hooks_: { [string]: any }?)
	Game = game_
	map = map_ or map
	hooks = hooks_ or hooks
	if not defined then
		defined = true
		define()
	end
	-- (Keeping clear of the police: the creatures' engine and the teacher's ask this.)
	if MONSTERS_SHUN_POLICE then
		if Game.Minions then
			Game.Minions.spared = shunned
		end
		if Game.Monster then
			Game.Monster.spared = shunned
		end
	end
	-- (Up in the air: the creatures' engine has a hook of its own for it. The teacher's has the
	-- one for whoever he lets be, the police's and this, and one more for their noise up there.)
	if MONSTERS_IGNORE_FLYERS then
		if Game.Minions then
			Game.Minions.aloft = aloft
		end
		if Game.Monster then
			Game.Monster.spared = function(p: Player): boolean
				return shunned(p) or aloft(p)
			end
			Game.Monster.aloft = aloft
		end
		Fly.watch()
	end
	-- (The monster mask: the creatures' engine asks who each lets be, and says who's hurt one.)
	if Creatures.masks and Game.Minions then
		Game.Minions.letsBe = Creatures.letsBe
		Game.Minions.struck = Creatures.rouse
	end
	local ok, err = pcall(walls)
	if not ok then
		warn("[Career/Creatures] walls:", err)
	end
end

-- Spawning ---------------------------------------------------------------------------------------------

-- One `key` standing on `feet`, facing `toward` (else any way), tracked. Everything this file puts
-- out comes through here, so this is where the base camp's rule holds for every kind: nil for a
-- spot in the base, unless it's a debug spawn (opts.debug).
function Creatures.spawnOne(key: string, feet: Vector3, toward: Vector3?, opts: { [string]: any }?): Model?
	local kind = K[key]
	if not kind or not Game then
		return nil
	end
	local dbg = opts ~= nil and opts.debug == true
	if not dbg and inBase(feet) then
		baseRefused += 1
		return nil
	end
	-- (The big one's alone till it's provoked: nothing else comes out beside one that's calm.
	-- Big.clearOf moves the spot out from it; nil: there's nowhere to, and it isn't put out. The
	-- switch off, a debug spawn, its own: `feet` as it came.)
	local clear = Big.clearOf(key, feet, opts)
	if not clear then
		return nil
	end
	feet = clear
	local cf = CFrame.new(feet) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	if toward and flatDist(toward, feet) > 0.5 then
		cf = CFrame.lookAt(feet, V3(toward.X, feet.Y, toward.Z))
	end
	local m = Game.Minions.spawn(kind, cf)
	if m then
		m:SetAttribute("Home", feet)
		tracked[m] = {
			key = key,
			at = os.clock(),
			group = opts and opts.group,
			house = opts and opts.house,
			called = opts and opts.called,
			fixed = opts and opts.fixed,
			by = opts and opts.by,
			debug = if dbg then true else nil,
			born = feet,
		}
		m.Destroying:Connect(function()
			tracked[m] = nil
			housed[m] = nil
			Fixed.gone(m)
		end)
	end
	return m
end

-- `n` of `key` around `at` (each on the ground under it, with room to stand), as one group.
function Creatures.group(key: string, at: Vector3, n: number, spread: number?, toward: Vector3?, opts: any): { Model }
	groupN += 1
	local id = groupN
	local out = {}
	local o = if type(opts) == "table" then table.clone(opts) else {}
	o.group = id
	local box = if key == "Bigfoot" or key == "Brute" then BIG_BOX else CREEP_BOX
	-- (Beside a calm big one: the whole group comes out clear of it, round one spot. Big.clearOf.)
	at = Big.clearOf(key, at, o) or at
	for _ = 1, n do
		local feet: Vector3? = nil
		for _ = 1, 6 do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = (spread or 6) * math.sqrt(rng:NextNumber())
			local g = ground(at + V3(math.cos(a) * r, 0, math.sin(a) * r))
			if g and not refuge(g) and (o.debug or not inBase(g)) and roomFor(g, box) then
				feet = g
				break
			end
		end
		local m = Creatures.spawnOne(key, feet or at, toward, o)
		if m then
			table.insert(out, m)
		end
	end
	groups[id] = out
	return out
end

-- The teacher's call (Monsters): `n` of his grinners out of the trees at `at`, a scream, and they
-- go to look where `lureTo` is. (`dbg`: a debug spawn.)
function Creatures.called(at: Vector3, n: number, lureTo: Vector3?, dbg: boolean?): { Model }
	local group = Creatures.group("Called", at, n, 6, lureTo, { called = true, debug = dbg })
	if #group > 0 then
		sfx("StalkCrash" .. rng:NextInteger(1, 3), at, {
			Volume = 1.1,
			PlaybackSpeed = 0.75,
			RollOffMode = Enum.RollOffMode.InverseTapered,
			RollOffMinDistance = 12,
			RollOffMaxDistance = 120,
		})
		Game.Minions.scream(group)
		if lureTo then
			for _, c in group do
				Game.Minions.investigate(c, lureTo)
			end
		end
	end
	return group
end

-- The abandoned house -------------------------------------------------------------------------------

local HOUSE_MIX = { "HouseCreep", "HouseCreep", "HouseGrinner", "HouseCreep", "HouseHall", "HouseCreep" }
local CELL_CLEAR = 12 -- (none of the cellar's this close to the cell door)
local CELLAR_FLOOR = 6 -- (a spot this close in height to the cell is on the cellar floor)
local CELLAR_REACH = 45
local CELLAR_STOCK = { 2, 3 }

-- The floor under a spot in there (a short ray: a ray from high up would land on its roof).
local function floorUnder(p: Vector3): Vector3
	refreshRays()
	local hit = workspace:Raycast(p + V3(0, 3, 0), V3(0, -12, 0), rayParams)
	return if hit then hit.Position else p
end

-- Is `pos` in the house: its `inside` boxes, or without them its leash's inner part.
local function inHouse(house: any, pos: Vector3, h: Housed?): boolean
	if houseAt(pos, true) == house then
		return true
	end
	local boxes = house.inside
	if type(boxes) == "table" and #boxes > 0 then
		return false
	end
	if h then
		return flatDist(pos, h.center) < h.radius * 0.6 and math.abs(pos.Y - h.home.Y) < 30
	end
	return false
end

-- The cell (house.cell = { inside = { CFrame }, door = Model, key = BasePart }) ---------------------
-- Locked at the heist's start, the key on its hook just outside the bars. "Reach for the key"
-- (hold E 1.5 s, from inside the bars or out), then "Unlock" on the door: it swings open on its
-- hinge (its pivot). Someone taken is put in it, the door shut and the key hung back up. The
-- cellar's creatures wait until it's opened.

type Cell = {
	house: any,
	door: Model,
	key: Instance,
	inside: { CFrame },
	closed: CFrame,
	keyLook: { [BasePart]: { number } }, -- (Transparency, CanQuery) as hung
	collide: { [BasePart]: boolean },
	keyPrompt: ProximityPrompt?,
	doorPrompt: ProximityPrompt?,
	keyOff: boolean,
	open: boolean,
	swing: number,
}
local cell: Cell? = nil

local function partsOf(x: Instance): { BasePart }
	local list: { BasePart } = {}
	if x:IsA("BasePart") then
		table.insert(list, x)
	end
	for _, d in x:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function cellPrompt(parent: Instance, action: string, object: string, hold: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = "CareerCell"
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = 7
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p:SetAttribute("Night", "Career")
	p.Parent = parent
	return p
end

local function hangKey(c: Cell)
	c.keyOff = false
	for part, was in c.keyLook do
		if part.Parent then
			part.Transparency = was[1]
			part.CanQuery = was[2] == 1
		end
	end
	if c.keyPrompt then
		c.keyPrompt.Enabled = true
	end
	if c.doorPrompt then
		c.doorPrompt.Enabled = false
	end
end

local function shutDoor(c: Cell)
	c.swing += 1
	c.open = false
	if c.door.Parent then
		c.door:PivotTo(c.closed)
	end
	for part, was in c.collide do
		if part.Parent then
			part.CanCollide = was
		end
	end
	c.door:SetAttribute("Open", nil)
end

local function cellDoorAt(c: Cell): Vector3
	return c.closed.Position
end

local function wakeCellar(toward: Vector3?)
	for m, h in housed do
		if h.cellar and m.Parent then
			h.cellar = false
			if h.dormant then
				h.dormant = false
				if toward then
					task.delay(rand(0.6, 2), function()
						if m.Parent then
							Game.Minions.investigate(m, toward)
						end
					end)
				end
			end
		end
	end
end

local function openDoor(c: Cell)
	if c.open then
		return
	end
	c.open = true
	c.swing += 1
	local my = c.swing
	if c.doorPrompt then
		c.doorPrompt.Enabled = false
	end
	for part in c.collide do
		if part.Parent then
			part.CanCollide = false
		end
	end
	c.door:SetAttribute("Open", true)
	local at = cellDoorAt(c)
	sfx("Unlock", at, { Volume = 0.8 })
	task.delay(0.35, function()
		sfx("DoorCreak", at, { Volume = 0.9, PlaybackSpeed = 0.75 })
	end)
	task.spawn(function()
		local steps = 16
		for i = 1, steps do
			if c.swing ~= my or not c.door.Parent then
				return
			end
			local a = math.rad(-100) * (1 - (1 - i / steps) ^ 2)
			c.door:PivotTo(c.closed * CFrame.Angles(0, a, 0))
			task.wait(0.05)
		end
	end)
	wakeCellar(at)
end

local function setupCell(house: any): Cell?
	local spec = house.cell
	if type(spec) ~= "table" then
		return nil
	end
	local door, key = spec.door, spec.key
	local inside = spec.inside
	if
		typeof(door) ~= "Instance"
		or not door:IsA("Model")
		or typeof(key) ~= "Instance"
		or type(inside) ~= "table"
		or #inside == 0
	then
		return nil
	end
	local c: Cell = {
		house = house,
		door = door,
		key = key,
		inside = inside,
		closed = (function(): CFrame
			-- (Shut as built: kept on the door, so a heist that ended with it open can't move it.)
			local was = door:GetAttribute("CareerCellClosed")
			if typeof(was) == "CFrame" then
				return was
			end
			local cf = door:GetPivot()
			door:SetAttribute("CareerCellClosed", cf)
			return cf
		end)(),
		keyLook = {},
		collide = {},
		keyPrompt = nil,
		doorPrompt = nil,
		keyOff = false,
		open = false,
		swing = 0,
	}
	for _, p in partsOf(key) do
		c.keyLook[p] = { p.Transparency, if p.CanQuery then 1 else 0 }
	end
	for _, p in partsOf(door) do
		c.collide[p] = p.CanCollide
	end
	for _, old in door:GetDescendants() do
		if old:IsA("ProximityPrompt") and old.Name == "CareerCell" then
			old:Destroy()
		end
	end
	for _, old in key:GetDescendants() do
		if old:IsA("ProximityPrompt") and old.Name == "CareerCell" then
			old:Destroy()
		end
	end
	local keyPart = if key:IsA("BasePart") then key else partsOf(key)[1]
	local doorPart = door.PrimaryPart or partsOf(door)[1]
	if keyPart then
		local kp = cellPrompt(keyPart, "Reach for the key", "Key", 1.5)
		kp.Triggered:Connect(function(by: Player)
			if c.keyOff or not Game.Survivors.isAlive(by) then
				return
			end
			c.keyOff = true
			for part in c.keyLook do
				if part.Parent then
					part.Transparency = 1
					part.CanQuery = false
				end
			end
			kp.Enabled = false
			if c.doorPrompt then
				c.doorPrompt.Enabled = true
			end
			sfx("KeyJingle", keyPart.Position, { Volume = 0.7 })
		end)
		c.keyPrompt = kp
	end
	if doorPart then
		local dp = cellPrompt(doorPart, "Unlock", "Cell door", 0.6)
		dp.Enabled = false
		dp.Triggered:Connect(function(by: Player)
			if not c.keyOff or c.open or not Game.Survivors.isAlive(by) then
				return
			end
			openDoor(c)
		end)
		c.doorPrompt = dp
	end
	shutDoor(c)
	hangKey(c)
	return c
end

-- Someone taken: the cell shut and locked again (the key back on its hook), and a spot in it.
cellTake = function(p: Player): CFrame?
	local c = cell
	if not c or not c.door.Parent then
		return nil
	end
	shutDoor(c)
	hangKey(c)
	-- (Two of you taken share it: whichever spot nobody's standing on.)
	local pick = c.inside[1]
	for _, cf in c.inside do
		local free = true
		for _, q in Players:GetPlayers() do
			local r = q ~= p and rootOf(q)
			if r and flatDist(r.Position, cf.Position) < 2.5 then
				free = false
				break
			end
		end
		if free then
			pick = cf
			break
		end
	end
	return pick * CFrame.new(0, 3, 0)
end

-- In the cell, shut: nothing in the house notices them there.
local function inCell(pos: Vector3): boolean
	local c = cell
	if not c or c.open then
		return false
	end
	for _, cf in c.inside do
		if flatDist(cf.Position, pos) < 6 and math.abs(cf.Position.Y - pos.Y) < 6 then
			return true
		end
	end
	return false
end

-- Stock `house` (kind "Abandoned": monsterSpots, leash) for tonight: about 9–12 of them at its
-- spots, dormant; with a cell (house.cell), 2–3 of them on the cellar floor that wait for its door.
-- Creatures only: no cultists in there. Returns how many.
function Creatures.stockHouse(house: any): number
	stocked = nil
	cell = nil
	table.clear(boards)
	table.clear(boardOpen)
	local spots = house and house.monsterSpots
	if type(spots) ~= "table" or #spots == 0 then
		return 0
	end
	stocked = house
	local okCell, c = pcall(setupCell, house)
	cell = if okCell then c else nil
	if not okCell then
		warn("[Career/Creatures] cell:", c)
	end
	local leash = house.leash
	local center = if type(leash) == "table" and typeof(leash.center) == "Vector3" then leash.center else nil
	local radius = if type(leash) == "table" and tonumber(leash.radius) then tonumber(leash.radius) :: number else 45
	if not center then
		local sum = Vector3.zero
		for _, cf in spots do
			sum += (cf :: CFrame).Position
		end
		center = sum / #spots
	end
	local want = math.clamp(9 + (participants() - 1) + rng:NextInteger(0, 1), 9, 12)
	local list = table.clone(spots)
	for i = #list, 2, -1 do -- (shuffled: which spot gets what changes every night)
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	-- The cellar floor's spots (with a cell): 2–3 used, none by its door; the rest of that floor
	-- left empty (whoever's in the cell mustn't wake the house).
	local cellar, rest = {}, {}
	local door = if cell then cellDoorAt(cell) else nil
	for _, cf in list do
		local p = (cf :: CFrame).Position
		if door and math.abs(p.Y - door.Y) < CELLAR_FLOOR and flatDist(p, door) < CELLAR_REACH then
			if flatDist(p, door) >= CELL_CLEAR then
				table.insert(cellar, cf)
			end
		else
			table.insert(rest, cf)
		end
	end
	local plan: { { cf: CFrame, cellar: boolean } } = {}
	if door then
		for i = 1, math.min(#cellar, rng:NextInteger(CELLAR_STOCK[1], CELLAR_STOCK[2])) do
			table.insert(plan, { cf = cellar[i], cellar = true })
		end
	end
	for _, cf in rest do
		if #plan >= want then
			break
		end
		table.insert(plan, { cf = cf, cellar = false })
	end
	local n = 0
	for i, s in plan do
		local key = HOUSE_MIX[(i - 1) % #HOUSE_MIX + 1]
		local feet = floorUnder(s.cf.Position)
		local m = Creatures.spawnOne(key, feet, feet + s.cf.LookVector * 4, { house = true })
		if m then
			n += 1
			housed[m] = {
				house = house,
				home = feet,
				dormant = true,
				cellar = s.cellar,
				center = center :: Vector3,
				radius = radius,
			}
		end
	end
	for _, b in CollectionService:GetTagged("CareerBoards") do
		if b:GetAttribute("HouseId") == house.id then
			table.insert(boards, b)
		end
	end
	return n
end

local function isOpen(b: Instance): boolean
	if not b.Parent or not CollectionService:HasTag(b, "CareerBoards") then
		return true
	end
	for _, a in { "Pried", "Open", "Opened", "Broken", "Removed" } do
		if b:GetAttribute(a) then
			return true
		end
	end
	if b:IsA("BasePart") then
		return not b.CanCollide
	end
	for _, p in b:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide then
			return false
		end
	end
	return true
end

local function boardAt(b: Instance): Vector3?
	if b:IsA("BasePart") then
		return b.Position
	elseif b:IsA("Model") then
		local ok, cf = pcall(function()
			return b:GetPivot()
		end)
		return if ok then cf.Position else nil
	end
	return nil
end

-- Wake every one still dormant in the house (debug), the cellar's too.
function Creatures.wakeHouse(toward: Vector3?): number
	local n = 0
	for m, h in housed do
		if h.dormant and m.Parent then
			h.cellar = false
			wakeOne(m, toward)
			n += 1
		end
	end
	return n
end

-- Open the cell (debug), as its key and door would.
function Creatures.openCell(): boolean
	local c = cell
	if not c then
		return false
	end
	c.keyOff = true
	openDoor(c)
	return true
end

-- Twice a second (Monsters): someone inside wakes the ones near them; boards coming off wake the
-- ones near the gap.
function Creatures.houseTick()
	local house = stocked
	if not house then
		return
	end
	for _, b in boards do
		if not boardOpen[b] and isOpen(b) then
			boardOpen[b] = true
			local at = boardAt(b)
			if at then
				for m, h in housed do
					local r = m.PrimaryPart
					if h.dormant and r and (r.Position - at).Magnitude < 30 then
						wakeOne(m, at)
					end
				end
			end
		end
	end
	local inside: { BasePart } = {}
	local whose: { [BasePart]: Player } = {}
	local any: Housed? = nil
	for _, h in housed do
		any = h
		break
	end
	for _, p in survivors() do
		local r = rootOf(p)
		if r and inHouse(house, r.Position, any) and not inCell(r.Position) then
			table.insert(inside, r)
			whose[r] = p
		end
	end
	if #inside == 0 then
		return
	end
	refreshRays()
	for m, h in housed do
		local mr = m.PrimaryPart
		if h.dormant and mr then
			for _, r in inside do
				local d = (r.Position - mr.Position).Magnitude
				-- (The monster mask: someone it lets be wakes nothing by being there.)
				if
					(d < 16 or (d < 42 and clearLine(mr.Position + V3(0, 2, 0), r.Position)))
					and not Creatures.letsBe(m, whose[r])
				then
					wakeOne(m, r.Position)
					break
				end
			end
		end
	end
end

-- A loud noise in the house (a gunshot, a blast, an axe): the ones near it wake.
function Creatures.houseNoise(pos: Vector3, radius: number)
	if not stocked then
		return
	end
	for m, h in housed do
		local r = m.PrimaryPart
		if h.dormant and r and (r.Position - pos).Magnitude < math.min(radius * 0.5, 60) then
			wakeOne(m, pos)
		end
	end
end

function Creatures.houseReport(): string
	if not stocked then
		return "no abandoned house tonight"
	end
	local up, dormant, cellarN, dead = 0, 0, 0, 0
	for m, h in housed do
		if m.Parent then
			if m:GetAttribute("MinionState") == "Dead" then
				dead += 1
			else
				up += 1
				if h.dormant then
					dormant += 1
				end
				if h.cellar then
					cellarN += 1
				end
			end
		end
	end
	local open = 0
	for _, b in boards do
		if boardOpen[b] then
			open += 1
		end
	end
	local c = cell
	return string.format(
		"house %s: %d up (%d dormant, %d by the cell), %d dead · boards %d/%d off · cell %s",
		tostring(stocked.id),
		up,
		dormant,
		cellarN,
		dead,
		open,
		#boards,
		if not c then "none" elseif c.open then "open" elseif c.keyOff then "key off its hook" else "locked"
	)
end

-- The cultists' groups ------------------------------------------------------------------------------

-- Where a group starts: on a sidewalk nobody can see, away from the lamps (`street`: with the road
-- nodes it's walking from and to), else the dark edge, never the abandoned house's grounds.
local function cultSpot(street: boolean, side: number): (Vector3?, number?, number?)
	if street then
		local nodes = (map and map.Road and map.Road.nodes) or {}
		local adj = adjacency()
		for _ = 1, 20 do
			if #nodes < 2 then
				break
			end
			local a = rng:NextInteger(1, #nodes)
			local nexts = adj[a]
			if nexts and #nexts > 0 then
				local b = nexts[rng:NextInteger(1, #nexts)]
				local p = sidewalk(b, a, side)
				if p and not refuge(p) and not lampNear(p, 14) and hidden(p, 100) then
					return p, b, a
				end
			end
		end
	end
	for _ = 1, 8 do -- (never in the abandoned house or its yard: that's its creatures')
		local p = Creatures.wildSpot(nil, 0, math.huge, 100)
		if p and not oldHouseGrounds(p, 10) then
			return p, nil, nil
		end
	end
	return nil, nil, nil
end

-- `n` groups of 3–5 (2–3 from the heist's start: Monsters), out of everyone's sight: the first on a
-- sidewalk, the next at the dark edge, and so on. Returns how many came. (`near`, with `dbg`: the
-- first group there instead, a debug spawn.)
function Creatures.cultists(n: number, near: Vector3?, dbg: boolean?): number
	local total = 0
	local nodes = (map and map.Road and map.Road.nodes) or {}
	for gi = 1, n do
		local side = if rng:NextNumber() < 0.5 then 1 else -1
		local at: Vector3? = if gi == 1 then near else nil
		local from, to = nil, nil
		if not at then
			at, from, to = cultSpot(gi % 2 == 1 and #nodes > 1 and near == nil, side)
		end
		local street = at ~= nil and from ~= nil
		if at then
			local opts = { cult = true, debug = dbg }
			local group = Creatures.group("Cultist", at, rng:NextInteger(3, 5), 3.5, nil, opts)
			if #group > 0 then
				local info = tracked[group[1]]
				local id = info and info.group or 0
				local g: Cult = {
					id = id,
					members = group,
					mode = "wander",
					route = if street then "street" else "edge",
					from = from,
					to = to,
					side = side,
					goal = nil,
					movedAt = os.clock(),
					lastPos = nil,
					watchedAt = 0,
					stareAt = nil,
					target = nil,
					startPos = nil,
					seenAt = 0,
					updated = 0,
				}
				nextGoal(g, at)
				cults[id] = g
				for _, m in group do
					cultOf[m] = g
				end
				total += #group
			end
		end
	end
	return total
end

function Creatures.cultReport(): string
	local parts = {}
	for _, g in cults do
		local up = 0
		for _, m in g.members do
			if alive(m) then
				up += 1
			end
		end
		table.insert(
			parts,
			string.format(
				"%d %s%s",
				up,
				g.mode,
				if g.target then " (" .. g.target.Name .. ")" elseif g.route == "street" then " (street)" else ""
			)
		)
	end
	return if #parts > 0 then "cultists: " .. table.concat(parts, ", ") else "cultists: none"
end

-- Taken by them now (debug: the fade, the cell).
function Creatures.take(player: Player)
	take(player, nil)
end

-- Provoke the group nearest `player` at them (debug).
function Creatures.provokeNearest(player: Player): boolean
	local r = rootOf(player)
	if not r then
		return false
	end
	local best, bestD = nil, math.huge
	for _, g in cults do
		local c = cultCentre(g)
		if c and (c - r.Position).Magnitude < bestD then
			best, bestD = g, (c - r.Position).Magnitude
		end
	end
	local lead = best and cultLeader(best)
	if lead then
		provoke(lead, player)
		return true
	end
	return false
end

-- Bookkeeping ----------------------------------------------------------------------------------------

-- Career/init's `debug` hook: this file's own helper, beside Monsters' (spawn, king, shade, walker,
-- pace and the rest are Monsters.debug's).
--   night bigfoot [down | call | shoot [n] | provoke | calm]   the big one nearest you (Big.debug,
--   in its block)
function Creatures.debug(d: { [string]: any })
	d.bigfoot = Big.debug
	-- Keeping clear of the police. No argument: the switch, who nothing goes for now (and why),
	-- how many are running and from how many places. on / off: as if the police were after you
	-- (till off), with no police.
	d.shun = function(player: Player, what: any): string
		local arg = string.lower(tostring(what or ""))
		if arg == "on" or arg == "off" then
			shunForced[player] = if arg == "on" then true else nil
		end
		local who = {}
		for _, p in survivors() do
			if shunned(p) then
				local till = p:GetAttribute("CareerWantedUntil")
				local left = if typeof(till) == "number" then till - workspace:GetServerTimeNow() else 0
				table.insert(
					who,
					string.format(
						"%s (%s)",
						p.Name,
						if shunForced[p] then "debug" else string.format("wanted %ds", math.ceil(left))
					)
				)
			end
		end
		local running, places = 0, 0
		if Game.Minions and Game.Minions.shunning then
			running, places = Game.Minions.shunning()
		end
		return string.format(
			"MONSTERS_SHUN_POLICE %s · let be: %s · %d running from %d place%s",
			tostring(MONSTERS_SHUN_POLICE),
			if #who > 0 then table.concat(who, ", ") else "nobody",
			running,
			places,
			if places == 1 then "" else "s"
		)
	end
	-- Up in the air. No argument: the switch and its numbers, and each of the crew: flying or not,
	-- the air under their feet, how long they've been up, whether that's out of reach, and what's
	-- after them. on / off: as if you were up there (till off), wherever you stand.
	d.aloft = function(player: Player, what: any): string
		local arg = string.lower(tostring(what or ""))
		if arg == "on" or arg == "off" then
			Fly.forced[player] = if arg == "on" then true else nil
		end
		return Fly.report()
	end
end

function Creatures.tracked(): { [Model]: Info }
	return tracked
end

-- How many tracked ones are alive (not dead, and in the world), by `filter(info, model)`.
function Creatures.alive(filter: ((Info, Model) -> boolean)?): number
	local n = 0
	for m, info in tracked do
		if m.Parent and m:GetAttribute("MinionState") ~= "Dead" and (not filter or filter(info, m)) then
			n += 1
		end
	end
	return n
end

-- The base camp's rule, tried (debug: Monsters' basecamp). Every way this file has of picking a
-- spot by itself, `n` times each, with nothing put out: for each, how many spots came back (got)
-- and how many of those were in the base (bad: 0, every one). `anchors`: where one of the crew, or
-- one of them, might be standing (in the base and at its edges): what's put near someone is tried
-- from each in turn. Yields (a row a frame: it's thousands of rays).
type Trial = { name: string, got: number, bad: number }
function Creatures.baseTrial(n: number, anchors: { Vector3 }): { Trial }
	local rows: { Trial } = {}
	local function try(name: string, times: number, pick: (number) -> Vector3?)
		local row: Trial = { name = name, got = 0, bad = 0 }
		for i = 1, times do
			local ok, g = pcall(pick, i)
			if ok and typeof(g) == "Vector3" then
				row.got += 1
				if inBase(g) then
					row.bad += 1
				end
			end
		end
		table.insert(rows, row)
		task.wait()
	end
	local function anchor(i: number): Vector3
		return anchors[(i - 1) % math.max(1, #anchors) + 1] or Vector3.zero
	end
	local function anyWay(): Vector3
		local a = rng:NextNumber(0, math.pi * 2)
		return V3(math.cos(a), 0, math.sin(a))
	end
	try("wild spot", n, function()
		return Creatures.wildSpot(nil, 0, math.huge, 0)
	end)
	try("street spot", n, function()
		return Creatures.streetSpot(nil, 0, math.huge, 0)
	end)
	try("yard spot", n, function()
		return Creatures.yardSpot(nil, 0, math.huge, 0)
	end)
	try("spot near someone", n, function(i)
		return spotNear(anchor(i), anyWay(), rand(12, 90), 0)
	end)
	try("dark edge", n, function()
		return edgePoint(nil)
	end)
	try("sidewalk", n, function()
		local nodes = (map and map.Road and map.Road.nodes) or {}
		local a = if #nodes > 0 then rng:NextInteger(1, #nodes) else 0
		local nexts = adjacency()[a]
		local b = if nexts and #nexts > 0 then nexts[rng:NextInteger(1, #nexts)] else nil
		return if b then sidewalk(b, a, if rng:NextNumber() < 0.5 then 1 else -1) else nil
	end)
	Fixed.trial(try, n, anchor, anyWay)
	try("a cult group's spot", math.max(20, math.floor(n / 5)), function(i)
		return (cultSpot(i % 2 == 1, 1))
	end)
	Big.trial(try, n, anchor, anyWay)
	return rows
end

-- Every one standing in the base camp right now, and how it comes to be there: a debug spawn (or
-- what one brought out), or one that walked in after someone from where it was put. "PUT THERE"
-- is the rule broken: there should never be one.
function Creatures.baseNow(): { string }
	local rows = {}
	for m, info in tracked do
		local r = m.PrimaryPart
		if m.Parent and r and inBase(r.Position) then
			local how: string
			if info.debug then
				how = if info.by then "brought out by a debug " .. string.lower(info.by) else "debug spawn"
			elseif info.born and inBase(info.born) then
				how = "PUT THERE by the night itself"
			else
				how = string.format(
					"walked in (put out %.0f studs from here)",
					if info.born then flatDist(info.born, r.Position) else 0
				)
			end
			table.insert(rows, string.format("%s%s: %s", info.key, if alive(m) then "" else " (dead)", how))
		end
	end
	table.sort(rows)
	return rows
end

-- Spots in the base that spawnOne has turned down tonight (the pickers sent one there: none should).
function Creatures.baseRefused(): number
	return baseRefused
end

-- A new heist (and its end): forget last night's.
function Creatures.newNight()
	table.clear(tracked)
	table.clear(groups)
	Big.forget()
	Fixed.forget()
	table.clear(housed)
	table.clear(repelHinted)
	table.clear(boards)
	table.clear(boardOpen)
	table.clear(cults)
	table.clear(cultOf)
	table.clear(taking)
	stocked = nil
	if cell then
		pcall(shutDoor, cell) -- (shut and locked again for the next heist)
		pcall(hangKey, cell)
	end
	cell = nil
	roadAdj = nil
	table.clear(spared)
	baseRefused = 0
end

return Creatures
