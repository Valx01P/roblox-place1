-- ModuleScript → Server.Nights.Career.Cops
-- The police (docs/CAREER.md, parts D and K; the look of cars and uniforms is Career/Police).
--
-- The pool: POOL police vehicles a night. Each one that rolls out counts, and a car that drives off
-- and comes back is the same one, with the same crew (less whoever died). A dispatch takes one
-- that's home (back at the station, or off the map) before a fresh one, and fails when every
-- vehicle is out or its crew is dead: kill all of the crews and no more police come tonight.
--   Units start from out.PoliceStation.bays when the station exists (parked there, nose out, from
--   the heist's start; they back in when they come home), else on the road in (out.PoliceIn).
--   A cruiser carries two patrol officers (HP 4, pistols). Once any officer has died tonight,
--   every later dispatch is a strong unit while the pool has one to give: an armored SUV with four
--   tactical officers (HP 10, rifles, a surer aim) who drive to where the wanted were last seen
--   (`known`), hunt round it, and drive on to fresher news (up to REDEPLOYS times).
-- A call (Residents' 911, a guard's radio): after a response delay the car drives the road graph
-- (out.Road) with its siren going, parks at the house's curb and the crew gets out. They walk to
-- the front door, then round the yard, look in at the windows and, when there's a way in, through a
-- room or two, for about SEARCH_TIME seconds. Then they walk back, get in and drive home.
--   GameState CareerPoliceETA: the server time the soonest car on its way to a call pulls up (client
--   Career/Heat counts it down); CareerPoliceHere: when one just did. The siren (Police.siren, a
--   Sound on the car) goes from the moment it pulls out to SIREN_SCENE s after it pulls up.
--   A car at a scene (never one in the station's bays): "Search the car" at its trunk, once a night
--   (2-4 of CAR_LOOT: into your bag, or by the trunk), and its doors aren't locked, the keys in it:
--   "Drive" turns it into a Career FreeCar (no hotwiring; its trunk, what's still in it) with you at
--   the wheel, unless one of its crew is on his feet right by it (they radio it in). That very car,
--   not a copy put down in its place (FreeCar's adopt), as hurt as it was.
-- The station (out.PoliceStation): officers at its house's `posts` from the heist's start, outside
-- the pool. The station's alarm turns them hostile: someone seen inside, the evidence door unlocked
-- or opened, glass, an axe, a torch, a shot or a blast on the grounds, or a camera (Cops.alarm /
-- Cops.alert). Then they call one of the station's cars out too. They keep to the house's leash
-- unless they're after someone wanted.
--   Its lobby is the public's (the house's `lobby`, Neighborhood/PoliceStation's
--   STATION_LOBBY_SAFE): someone this side of the front desk who's at no crime, and on whom the
--   alarm hasn't gone up, is a visitor, left be by every officer and camera; taking something
--   there is the alarm (slate.visiting, slate.lifted).
--   Seeing you: line of sight within SIGHT (about four body lengths), in front of them (or right
--   beside them), a little farther with your light (or your headlights) on, much less crouched in
--   the dark; in a car as well. They come after you on foot at PURSUE (a sprint is 20), keep you in
--   sight to CHASE_SIGHT at most once they're after you, and lose you LOSE seconds after losing
--   sight (then they look where they last saw you). Someone only going by on the road or in a
--   car, at no crime, named by no call and hunted by no car, they let pass (slate.passing:
--   Residents' kit.passing, the witness rule everyone in town goes by).
--   Wanted, the HUD's: each sighting keeps you wanted WANTED_TIME s (player attrs CareerWantedUntil,
--   the server time it runs out, and CareerSpottedAt on a fresh sighting: client Career/Heat). Till
--   then they sweep round where they lost you; when it runs out they've lost you (back to the
--   search, or home). Not the same as `wanted` below: who they shoot at.
--   Handcuffs: within CUFF_REACH an officer starts cuffing you (CUFF_TIME seconds while you stay
--   close; never in a car). Get more than CUFF_BREAK away and it's broken off. Cuffed, you're
--   caught: Round's lives, as with any death, and your bag drops (Storage.dropBag).
--   On your feet you can fight them: the cuffs take CUFF_FIGHT seconds instead, and mashing Space
--   enough in that time tears you free (the struggle, by syncCuffing: the numbers are there).
--   A life lost (the cuffs, a round, anything) is a clean slate: not wanted, off the HUD, no
--   last-known spot; every officer after them lets go and forgets where he last saw them; a car
--   at a scene only for them packs up, and one still on its way for them alone is called off
--   (letGo, forget, slate.standDown). Back at the truck they're unseen for RESPAWN_GRACE and left
--   be till they're at it again (`cleared`, crime). What they left behind is no fresh crime: an
--   old fire of theirs that burns an officer or cooks a police car, a car going up across town
--   and a call still on the line name nobody and tell nobody where they are (slate.culprit,
--   slate.fired, slate.named).
--   Wanted: whoever hurts an officer (a gun, the flamethrower, the bat, the axe, a car, a grenade)
--   or sets off a blast within earshot of one, for the rest of the heist. They shoot only at the
--   wanted (hitscan; Career/Wounds says whether a round lands and what it does: a plate, a wound,
--   down), in a car too: the round goes through the car into the body. Not at the downed: those
--   they walk up to and cuff.
--   Their guns are on them (Career/Armed): the patrol's pistol in the holster at his hip, the
--   tactical's rifle slung across his vest. Up in both hands and aimed while he's after someone
--   wanted (Pursue, Hunt and the looks round between) and when he shoots (a creep too); away
--   again otherwise. A round starts at the muzzle (from his face when that's through a wall).
--   A shot or a blast within HEAR studs of an officer is a call to that spot: officers on foot go
--   to look; if none can (the station's keep to their grounds), a car is sent there.
--   2026-12-14, POLICE_TIERS (Career/CopTiers, this file's helper): who's in a car, what each
--   carries and how it fires is that file's, by tier, through the hooks marked Cops.Tiers here;
--   every officer of every tier aims as the patrolman does, and nothing of the police's hurts the
--   police. Its third tier (the Super SWAT) is plated: a round takes its gun's damage off him, not
--   his life, and his unit fights as one (pin and flank). Off, the paragraphs above are the whole
--   of it.
--   2026-12-15, POLICE_INTERCEPT (Career/Intercept, this file's helper): a car that's driving, to
--   a call or home, stops where it is for someone who killed an officer a moment ago, when its crew
--   sees them from it, and they get out there (the hooks marked Cops.Intercept here). Off, a car
--   under way sees nobody, as before.
--   2026-12-15, COPS_ATTACK_MONSTERS (Career/CopMonsters, this file's helper): an officer on his
--   feet shoots at any creature he sees, as he did only at the spell book's summoned creeps (the
--   hooks marked Cops.VsMonsters here). Off, the police and the creatures ignore each other, as before.
--   2026-12-15, COPS_ANSWER_ATTACKS (Career/CopAnswer, this file's helper): a hit on a police car,
--   an explosive or a fire at the station, a round that comes down on the station and an officer
--   hit are answered there and then: whoever did it is wanted, the officers about are on them, and
--   a car that's driving stops and its crew gets out (the hooks marked Cops.Answer here). Off, a
--   car that's hit only loses hp and the station's officers keep to their grounds, as before.
-- Officers are server/Bystanders bodies (scripted: this file moves them). Gun and Flame reach them
-- through Bystanders' onShot; the bat, the axe and cars through its onBonk (which one is told by
-- the attacker's equipped item, or the seat they're in). The bat only staggers them (HURT.Bat a
-- blow); Items' tonic bat, which kills people outright, is only a heavier blow on them (tonicBlow).
-- Bodies stay where they fell all night.
-- The cars are a scripted drive: the server keeps the root on the route at 10 Hz and the client
-- (client/Nights/Career/Cops) moves it smoothly between, from the same route and clock.
--   They keep clear of each other and of every other car (`fleet`, 2026-12-13: "police cars stuck
--   in each other", three SUVs parked on one spot): right of the road's middle on their way; a spot
--   of its own for each at a call (the curb, else a car's length and a gap along the road, else
--   across it; never the spot a car stands on or is bound for, a stolen one's and a wreck's too);
--   round a car that stands in their lane, or a stop short of it; a wait for one that's moving
--   across their line; and home one at a time through the station's lot (a U-turn, then straight
--   back into the bay, the others waiting on the road). One that can't get on gives up where it
--   is rather than push through.
--   A survivor on foot in a moving car's way is knocked aside (fleet.bump: thrown, limp a moment,
--   BUMP_HURT off them) and the car keeps its line; it stops only for a resident, an officer or
--   someone being cuffed (blocked).
-- They wear like any car (Vehicles.Wreck's numbers; CAR_HP a cruiser, ARMOR_MULT × SWAT_TOUGH ×
-- that the SUV):
-- rounds, globs, bolts and the bat through Gun.carTarget, a blast through its Explosion noise, fire
-- through Flame.heatAt. Past it one goes up, whoever's in it with it, and stays a Career FreeCar
-- wreck (FreeCar's explode: its fire and blast, Career/Wrecks). What's left of it, 0..1, is the
-- model's CarHP (carHurt, on every blow: the bar over it, client CarHealth).
--
--   Cops.init(Game, out) | Cops.init(out)    once, at build (out: Neighborhood.build's)
--   Cops.start(out?)                         a heist starts: the pool, the bays, the station's posts
--                                            (the road graph and the lamps re-read from `out` too)
--   Cops.rebuild(out)                        a new town in the same `out` (docs/CAREER.md, phase 2d):
--                                            nothing of the old one kept, the graph and lamps re-read
--   Cops.dispatch(house | "H1" | Vector3, why?) -> boolean   a call; why: "911" (default), "guard",
--                                            "backup", "alarm", "shots", "swat", "debug". False when the
--                                            pool has nothing left to send
--   Cops.alert(pos, player?)                 something loud there: officers within HEAR go to look
--                                            (a call if none can); on the station's grounds, its alarm
--   Cops.alarm(house, pos, player?)          a camera or a guard saw someone at pos in that house:
--                                            the station's alarm, or officers on that scene go to look
--                                            (also Cops.cameraAlert, the name P's Cameras call)
--   Cops.hurt(model, damage, by?, from?, cause?) -> boolean   another part's blow on an officer
--   Cops.isOfficer(model) · Cops.isWanted(player) · Cops.lastKnown(player) -> Vector3?
--   Cops.visiting(player, pos) -> boolean    a visitor in the station's lobby, left be
--   Cops.active() -> number (units out) · Cops.pool() -> { row } (a vehicle each)
--   Cops.clear()                             heist over: every unit, car and body gone
--   Cops.onPlayerDied(player) · Cops.onPlayerRespawned(player)   (cuffs off; Wounds' when ownWounds)
--   Cops.onRequest(player, { career = "Cuffs" }) -> boolean?   a press against the cuffs (the struggle)
--   Cops.debug(d)                            career call | cops | pool | wanted | swat | aim | copcar | police |
--                                            arrest [hot] | cuff [n | win | reset | state] | burn | cleared |
--                                            backup (and Wounds' wound | down | armor when init.luau
--                                            doesn't load it; and Career/CopTiers' tier | tierstats |
--                                            dry | bench | ff; and Career/Intercept's intercept,
--                                            Career/CopMonsters' copmonsters, Career/CopAnswer's
--                                            answer)

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)

local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)
local HpBar = require(Server.HpBar)
local Police = require(script.Parent.Police)
local Armed = require(script.Parent.Armed)

-- Career/Wounds: what a round does to a survivor (armor, wounded, downed). init.luau loads it as a
-- part ahead of this one; when it doesn't, this file runs its hooks (ownWounds).
local Wounds: any = nil
do
	local mod = script.Parent:FindFirstChild("Wounds")
	if mod and mod:IsA("ModuleScript") then
		local ok, m = pcall(require, mod)
		if ok and typeof(m) == "table" then
			Wounds = m
		else
			warn("[Cops] Wounds failed to load: " .. tostring(m))
		end
	end
end
local ownWounds = false -- (true: init.luau didn't run Wounds' hooks, so this file does)

local Cops = {}

-- 2026-12-14: the police in tiers (Career/CopTiers; the owner: "swat police all have rifles some
-- have automatic rifles, regular cops only have pistols, some might have a rifle ... their
-- weapons dont hurt each other ... accuracy however doesnt improve among cops"). Its switch,
-- POLICE_TIERS, and every tier's numbers are at that file's top. A field here, not a local: this
-- file's top-level chunk has one register left (the note at `slate`). Every hook below asks
-- Cops.Tiers.ON first: with it false none of them runs and the police are as they were.
Cops.Tiers = require(script.Parent.CopTiers)
-- 2026-12-15: the police indoors (Career/CopsIndoor; the owner: "if you're inside a building, cops
-- should be able to get to you, any kind of building"). Its switch, COPS_INDOORS, is at that
-- file's top; every hook below asks Cops.Indoor.ON first. A field, as Cops.Tiers is.
Cops.Indoor = require(script.Parent.CopsIndoor)
-- 2026-12-15: the police out of the walls (Career/CopsWalls; the owner: "in the police station, i
-- still see arms and guns going through walls"). Its switch, COPS_OFF_WALLS, is at that file's top.
Cops.Walls = require(script.Parent.CopsWalls)

-- 2026-12-15: a police car on the road stops for someone who killed an officer a moment ago
-- (Career/Intercept; the owner: "it'd make sense if you killed a cop, and they see you while
-- they're driving their car and its recent, then they can stop there car and get out to intercept
-- you"). Its switch, POLICE_INTERCEPT, and its numbers are at that file's top. A field, as Tiers
-- is. Its hooks here: died and blowUp (who killed an officer), forget, slate.standDown, unitTick
-- (a car that's driving), init, clear, debug. With the switch false none of them does anything.
Cops.Intercept = require(script.Parent.Intercept)

-- 2026-12-18: spike strips (Career/Spikes; the owner: "there should be more ways to get defenses
-- over the cops"). Its switch is Shared.CareerDefenses' SPIKE_STRIP. Its hooks here: unitTick (a
-- car that's driving is held while it stands on one) and init (the helpers it works through).
Cops.Spikes = require(script.Parent.Spikes)

-- 2026-12-15: the police shoot at the creatures they see (Career/CopMonsters; the owner: "also i
-- changed my mind , if any cops see a monster they should attack it"). Its switch,
-- COPS_ATTACK_MONSTERS, and its numbers are at that file's top. A field, as Tiers is. Its hooks
-- here: officerTick (after the summoned creeps' rule), fireAtCreep (the round, with its damage),
-- init, clear, debug. With the switch false none of them does anything.
Cops.VsMonsters = require(script.Parent.CopMonsters)

-- 2026-12-15: an attack on the police is answered at once (Career/CopAnswer; the owner: "like why
-- would the police response by 30 seconds if im attack them right now"). Its switch,
-- COPS_ANSWER_ATTACKS, and its numbers are at that file's top. A field, as Tiers is. Its hooks
-- here: carHurt (a police car hit), hurt (an officer hit), the Noise listener (a blast or a fire
-- at the station), server/Gun's Gun.landed (a round that comes down at the station), unitTick (a
-- car that's driving stops when it's hit: Career/Intercept's struck), init, clear, debug. With the
-- switch false none of them does anything.
Cops.Answer = require(script.Parent.CopAnswer)

-- 2026-12-18: the ground units act on the helicopter's light (Career/Pursuit; the owner: "i'd
-- expect them to at least go in there cars to try and catch me, even if it's off the road"). Its
-- switch, SPOTLIGHT_PURSUIT, and its numbers are at that file's top. A field, as Tiers is. Its
-- hooks here: redeploy (the run off the road), fleet.back (back down that run to the road, for
-- redeploy and homeLegs), officerTick's Return (at a run for the doors), Cops.Weight.one (its
-- extra pair is a call of its own), init, clear, debug. With the switch false none of them does
-- anything (a unit's `chase` and `offRun` are never set).
Cops.Pursuit = require(script.Parent.Pursuit)

-- Tunables ---------------------------------------------------------------------------------------------

local POOL = 5 -- police vehicles a night
local RESPONSE = { 16, 26 } -- seconds from the call to the car on the road in (no station)
local RESPONSE_STATION = { 9, 15 } -- ...to the car pulling out of its bay
local DRIVE_SPEED = 40 -- studs/s on the road (about 25 mph)
local DRIVE_ACCEL = 14
local PARK_SPEED = 6 -- backing into a bay
local PARK_ACCEL = 5
local SEARCH_TIME = 45 -- on the scene before they give up (more on a gunshot)
local HUNT_TIME = 80 -- a strong unit round where the wanted were last seen
local SCENE_MAX = 150 -- then they head back, unless they're on someone's heels...
local SCENE_HARD = 360 -- ...and never longer than this, whatever's going on
local REDEPLOY = 220 -- a strong unit gets back in and drives to news farther off than this
local REDEPLOYS = 3
local INTEL_AGE = 120 -- seconds a last-known position is worth driving to
local SIGHT = 24 -- (about four body lengths lying down: nobody's spotted from down the street)
local CHASE_SIGHT = 28 -- the farthest they keep you in sight once they're after you or searching
local LIT_SIGHT = 1.25 -- × with your light (or your headlights) on
local FOV = 0.1 -- (dot with their facing: about 84 degrees either side)
local CLOSE = 7 -- this close they notice you whichever way they face
local WANTED_TIME = 30 -- seconds a sighting keeps you wanted (the HUD's countdown: they hunt till then)
local SPOT_GAP = 6 -- out of their sight this long, the next sighting is a fresh "spotted"
local LOSE = 4
local WALK = 8
local HUNT = 12
local PURSUE = 14 -- (a sprint is 20: full stamina gets you clear)
local CUFF_REACH = 3
local CUFF_HOLD = 3.8 -- the cuffing goes on while you're this close...
local CUFF_BREAK = 5 -- ...and breaks off past this
local CUFF_TIME = 1.2
local HEAR = 120 -- a shot or a blast this close to an officer: a call to that spot
local LIGHT_NEAR = 30 -- studs from a street light that count as lit
local SWAP_UNSEEN = 150 -- a bay's cruiser turns into the SUV only with nobody this close
-- Officer HP off a hit, by what did it (a run-over: RUNOVER_PER studs/s a point; 15 kills a patrolman).
-- Not a round's, though (2026-12-13): a bullet is the end of any officer, tactical ones too, the
-- way it is of a resident or a guard. Only their cars (CAR_HP) and the creatures take more than one.
-- The bat only staggers them: half a point a blow, six to put a patrolman down; on the tonic
-- TONIC_BAT a blow (three), never his life in one swing (tonicBlow). Bare hands: every third punch
-- is the bat's blow (onBonk: "punch"), eighteen to put a patrolman down, the nitrogen or not.
local HURT: { [string]: number } = { Gun = 1, Flame = 1, Bat = 0.5, Axe = 2, Blast = 3, Car = 1, Hit = 1 }
local TONIC_BAT = 1
local RUNOVER_PER = 5
local BLAST_KILL = 7 -- (a grenade's blast that didn't reach them itself: killed within this...)
local BLAST_HURT = 14 -- ...knocked down and hurt within this
local SIREN_SCENE = 20 -- seconds the siren keeps going once the car's pulled up
local SEARCH_HOLD = 3 -- "Search the car" at a responding car's trunk
local STEAL_NEAR = 6 -- none of its crew on his feet this close to the driver's door: "Drive"
local CAR_LOOT_TIER = 1.5 -- (what's in a cruiser: worth a bit more than a home's)
local CAR_LOOT = { -- (Loot's own kinds, named for a police car)
	{ id = "Laptop", name = "Patrol laptop", w = 3 },
	{ id = "EvidenceBox", name = "Evidence box", w = 3 },
	{ id = "Cash", name = "Seized cash", w = 3 },
	{ id = "Camera", name = "Body camera", w = 2 },
	{ id = "BurnerPhone", name = "Seized phone", w = 2 },
	{ id = "Extinguisher", name = "Fire extinguisher", w = 1 },
}
local GROUP = "CareerCops"
local CAR_GROUP = "Career" -- (Session's FreeCar group: a stolen cruiser wears and blows up as any)
local QUIET = Color3.fromRGB(226, 220, 208)
-- Where the gun sits put away (its grip frame: barrel -Z, top +Y; Career/Armed): the pistol barrel
-- down in Police's holster at the right hip (LowerTorso), the grip out the back of it; the rifle
-- across the tactical vest's front (UpperTorso), muzzle up by the left shoulder, stock at the right
-- hip, its left side to the vest.
local HOLSTER = CFrame.new(1.0, 0.3, 0.42) * CFrame.Angles(-math.pi / 2, 0, 0)
local SLING = CFrame.fromMatrix(Vector3.new(0.48, -0.36, -0.92), Vector3.new(0, 0, -1), Vector3.new(0.643, 0.766, 0))
local AIM_AFTER_CREEP = 2 -- seconds the gun stays up after a creep's out of sight

type Spec = {
	hp: number,
	gun: string,
	damage: number,
	range: number,
	gap: number,
	jitter: number,
	shooter: string, -- Wounds.hitChance's: "Police" | "Swat"
	downTime: number,
	-- (Career/CopTiers' specs only, POLICE_TIERS: nil on the two below, which fire as they did.)
	sound: string?, -- the crack the clients play, when not `gun`'s
	share: number?, -- × Wounds.hitChance, a round (a burst's rounds each roll a share of it)
	pursue: number?, -- his pace after someone (PURSUE)...
	hunt: number?, -- ...and to where they were last seen (HUNT)
	creeps: string?, -- CREEP_HIT's row, when not `shooter`'s
}
local SPECS: { [string]: Spec } = {
	Patrol = {
		hp = 3, -- (a couple of rounds, not many)
		gun = "Pistol",
		damage = 12,
		range = 95,
		gap = 1.05,
		jitter = 0.45,
		shooter = "Police",
		downTime = 1.4, -- (a blow staggers him: down a moment, then he's up and after you)
	},
	Tactical = {
		hp = 10,
		gun = "Rifle",
		damage = 14,
		range = 130,
		gap = 1.2,
		jitter = 0.5,
		shooter = "Swat",
		downTime = 1.8,
	},
}
SPECS.Station = SPECS.Patrol
local CREW: { [string]: { kind: string, n: number } } = {
	Cruiser = { kind = "Patrol", n = 2 },
	SUV = { kind = "Tactical", n = 4 },
}

-- State ----------------------------------------------------------------------------------------------

type Leash = { center: Vector3, radius: number }
-- One of a vehicle's crew, all night. (tier, kind, gun: Career/CopTiers' outfit, POLICE_TIERS.)
type Member = { look: any, hp: number, dead: boolean, tier: number?, kind: string?, gun: string? }

type Vehicle = {
	id: number,
	kind: string?, -- "Cruiser" | "SUV", once it has rolled out
	state: string, -- Unused | Parked | Away | Out | Lost
	crew: { Member },
	bay: CFrame?,
	model: Model?,
	trips: number,
	searched: boolean, -- (its trunk's been gone through tonight)
	stolen: boolean, -- (driven off by a survivor: never rolls out again)
	hp: number?, -- (what it's taken: carHurt; nil = not a scratch)
	tier: number?, -- (Career/CopTiers: the tier its crew was outfitted for)
}

type Leg = { pts: { Vector3 }, reverse: boolean, speed: number, accel: number, lot: boolean? } -- (lot: fleet.taken)

type Officer = {
	unit: any,
	kind: string, -- Patrol | Tactical | Station
	member: Member?,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	head: BasePart?,
	door: CFrame, -- where he goes back to: the car's door
	post: CFrame?, -- (the station's: his post, and the grounds he keeps to)
	leash: Leash?,
	spread: Vector3, -- (his own offset round a spot they all head for)
	hp: number,
	state: string, -- Walk | Look | Pursue | Hunt | Return | In | Post | Dead
	points: { Vector3 },
	pi: number,
	goal: Vector3?,
	path: Path,
	waypoints: { PathWaypoint },
	wp: number,
	nextPath: number,
	noPath: boolean,
	lookUntil: number,
	nextTurn: number,
	target: Player?,
	lastSeenAt: number,
	lastSeenPos: Vector3?,
	sweep: Vector3?, -- (where he lost his wanted target: he looks round it till the wanted runs out)
	cuff: { player: Player, t: number, started: boolean, time: number }?, -- (time: seconds these take to close)
	nextShot: number,
	holdUntil: number,
	progressAt: number,
	progressPos: Vector3,
	bonkedBy: Player?,
	lastHurt: number,
	nextRadio: number,
	creepAt: number, -- (he last had a creep in his sights: the gun stays up a moment)
	spec: Spec, -- (his kind's of SPECS; POLICE_TIERS: his tier's and his gun's, Career/CopTiers)
	tac: any?, -- (Career/CopTiers' own state for him; nil with POLICE_TIERS off)
}

type Unit = {
	id: number,
	vehicle: Vehicle?,
	station: boolean, -- (the station's posted officers: not a car)
	strong: boolean,
	house: any?,
	spot: Vector3?, -- (a call to a spot, not a house)
	why: string,
	target: Vector3?, -- a hunt: where the wanted were last seen
	hunting: Player?,
	suspects: { [Player]: boolean }, -- who its call named (slate.named): with them all arrested, it's called off
	center: Vector3?,
	state: string, -- Wait | Drive | Scene | Leave | Abandoned | Done | Station
	readyAt: number,
	car: Model?,
	root: BasePart?,
	legs: { Leg },
	route: { Vector3 }?,
	cum: { number }?,
	length: number,
	reverse: boolean,
	speed: number,
	accel: number,
	t0: number,
	lastSync: number,
	arrivedAt: number,
	searchUntil: number,
	redeployTo: Vector3?,
	redeploys: number,
	officers: { Officer },
	eta: number?, -- (a call's: the server time it pulls up, till it does)
	sirenUntil: number?,
	prompts: { [string]: Instance }, -- (its car's at the scene: "search", "drive")
	park: CFrame?, -- (where its car's bound to pull up: kept for it, fleet.spot)
	cross: CFrame?, -- (...and the stretch short of that where it crosses the road to it, if it does)
	held: number?, -- (now() its car was first stood at a leg's start for a car in its way; nil: under way)
	tried: number?, -- (now() it last looked for a way round one)
	lot: string?, -- ("in": it has the station's lot, turning round to back into its bay; "out": it pulled out of its bay. fleet.taken)
	quick: { wait: number, drive: number }?, -- (Career/CopTiers' QUICK: seconds before its car moves, and on the road)
	calledAt: number?, -- (now() its call was made: Cops.dispatch)
	took: number?, -- (seconds from its call to its car pulling up, once it has: `career cops` says)
}

type Station = {
	house: any,
	bays: { CFrame },
	exit: CFrame?,
	leash: Leash,
	unit: Unit,
	alarmed: boolean,
	called: boolean,
	evidence: { { door: Instance, state: any, locked: boolean, open: boolean, tripped: boolean } },
	lobby: { cf: CFrame, size: Vector3 }?, -- (its public floor, when the house says: slate.visiting)
}

local Game: any = nil
local gs = Net.gameState()
local started = false -- (init's loops: once, whatever calls it again)
local map: any = nil
local units: { Unit } = {}
local pool: { Vehicle } = {}
local station: Station? = nil
local officers: { [Model]: Officer } = {} -- every officer tonight, the dead too
local wanted: { [Player]: boolean } = {}
local known: { [Player]: { pos: Vector3, t: number } } = {} -- where the wanted were last seen or heard
local killed = 0 -- officers dead tonight (on a call or at the station)
local token = 0 -- (a heist's own: delayed calls from the last one don't count)
local nextId = 0
local lamps: { Vector3 } = {}
local folder: Folder? = nil
local rng = Random.new()
local lastBlast: { pos: Vector3, by: Player?, t: number }? = nil
local heat: { [Player]: number } = {} -- the HUD's wanted: serverNow() when it runs out
local seenAt: { [Player]: number } = {} -- (serverNow() a cop last saw them)
-- Served their time (arrested, or any life lost): the police leave them be, seen or not, till
-- they're at it again (crime below): caught in a house or with something heavy in their hands,
-- named by a resident's call, a guard's radio or a camera while they're there, a shot or a blast
-- of theirs in an officer's earshot, an officer or a police car hurt by their own hand, a police
-- car taken. Not by what they left behind before the arrest (the slate, below).
local cleared: { [Player]: boolean } = {}
local etaShown: number? = nil -- (GameState CareerPoliceETA as last set)
local stolenCars: { any } = {} -- (FreeCar apis: police cars driven off tonight)

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatUnit(v: Vector3): Vector3
	local f = flat(v)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.new(0, 0, -1)
end

local function now(): number
	return os.clock()
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function peopleFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "CareerPolice"
	f.Parent = workspace
	folder = f
	return f
end

local function survivors(): { Player }
	return if Game and Game.Survivors then Game.Survivors.alivePlayers() else {}
end

local function rootOf(p: Player): BasePart?
	return if Game and Game.Survivors then Game.Survivors.root(p) else nil
end

local function isAlive(p: Player): boolean
	return Game ~= nil and Game.Survivors ~= nil and Game.Survivors.isAlive(p)
end

local function seated(p: Player): boolean
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

-- Up, on foot and free to use their hands (a car's trunk, its door).
local function onFoot(p: Player): boolean
	return p:GetAttribute("Status") == "Alive"
		and not seated(p)
		and not p:GetAttribute("Hidden")
		and not p:GetAttribute("Ragdoll")
		and not p:GetAttribute("CareerDowned")
end

-- Another Career part (Storage, Loot), required when it's wanted (no load-time loop).
local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not (mod and mod:IsA("ModuleScript")) then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and type(m) == "table" then m else nil
end

local function freeCar(): any?
	if Game and Game.FreeCar then
		return Game.FreeCar
	end
	local v = Server:FindFirstChild("Vehicles")
	local mod = v and v:FindFirstChild("FreeCar")
	if not (mod and mod:IsA("ModuleScript")) then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and type(m) == "table" then m else nil
end

-- "Someone called the police." once per CALLED_GAP s (a fireball spree calls them house after house).
local CALLED_GAP = 15

-- What a call sends, by what was robbed (the owner 2026-12-18: "police response will be much
-- heavier for a store robbery than a regular house, and the heaviest for a bank heist"). A row
-- is the least a call to such a place sends: `tier` the lowest police tier that answers it
-- (Career/CopTiers: 1 patrol cars of two with pistols, 2 SWAT SUVs of four with rifles, 3 the
-- Super SWAT trucks), `pairs` how many pairs of vehicles (Career/Squads: every call is a pair).
-- The tier the crew has earned by killing officers still answers when it's higher, and the
-- floor is this call's alone: a house robbed after a bank gets a house's cars.
--   Home: no row, a call as it always was (two patrol cars till an officer has died).
--   Shop (the tech shop, the jeweller's, the boutique): two SWAT SUVs.
--   Bank: four Super SWAT trucks, in two pairs GAP seconds apart.
-- Every other place (the gas station, the mansion, the apartments...) is a Home.
-- Cops.Weight.ON false: every call a Home's, as before.
Cops.Weight = {
	ON = true,
	ROWS = {
		Shop = { tier = 2, pairs = 1 },
		Bank = { tier = 3, pairs = 2 },
	} :: { [string]: { tier: number, pairs: number } },
	OF = {
		TechShop = "Shop",
		JewelryStore = "Shop",
		Boutique = "Shop",
		Bank = "Bank",
		Lab = "Bank",
		Casino = "Bank",
		Dealership = "Shop",
	}, -- (the lab and the casino: the bank's)
	GAP = 5,
	now = nil :: { tier: number, pairs: number, more: boolean? }?, -- (the call being sent)
}
local calledAt = -math.huge

local function notifyAll(text: string)
	for _, p in survivors() do
		Net.Event:FireClient(p, "Notify", text, QUIET)
	end
end

local function canTask(o: Officer): boolean
	return o.state ~= "Dead" and o.state ~= "In" and o.model.Parent ~= nil
end

local function anyoneNear(pos: Vector3, r: number): boolean
	for _, p in survivors() do
		local root = rootOf(p)
		if root and (root.Position - pos).Magnitude < r then
			return true
		end
	end
	return false
end

-- The neighborhood ----------------------------------------------------------------------------------

local function inBox(box: BasePart, p: Vector3): boolean
	local l = box.CFrame:PointToObjectSpace(p)
	local h = box.Size / 2
	return math.abs(l.X) <= h.X and math.abs(l.Z) <= h.Z and l.Y >= -h.Y - 2 and l.Y <= h.Y + 1
end

local function houseAt(p: Vector3): any?
	for _, house in (map and map.Houses) or {} do
		for _, box in house.inside or {} do
			if box.Parent and inBox(box, p) then
				return house
			end
		end
	end
	return nil
end
Cops.houseAt = houseAt

local function houseById(id: string): any?
	for _, house in (map and map.Houses) or {} do
		if house.id == id then
			return house
		end
	end
	return nil
end

local function nearestHouse(p: Vector3, max: number): any?
	local best, bestD = nil, max
	for _, house in (map and map.Houses) or {} do
		local f = house.front and house.front.Position
		if f and (f - p).Magnitude < bestD then
			best, bestD = house, (f - p).Magnitude
		end
	end
	return best
end

local function nearLamp(p: Vector3): boolean
	for _, l in lamps do
		local dx, dz = l.X - p.X, l.Z - p.Z
		if dx * dx + dz * dz < LIGHT_NEAR * LIGHT_NEAR then
			return true
		end
	end
	return false
end

local function inLeash(l: Leash?, p: Vector3): boolean
	return l == nil or flat(p - l.center).Magnitude <= l.radius
end

local function clampLeash(l: Leash?, p: Vector3): Vector3
	if not l then
		return p
	end
	local off = flat(p - l.center)
	if off.Magnitude <= l.radius then
		return p
	end
	local q = l.center + off.Unit * math.max(l.radius - 2, 0)
	return Vector3.new(q.X, p.Y, q.Z)
end

-- What rays look past ---------------------------------------------------------------------------------

-- People, bodies and creatures (cached a beat: every officer's tick asks).
local bodiesCache: { Instance } = {}
local bodiesAt = -1
local function bodies(): { Instance }
	local t = os.clock()
	if t - bodiesAt < 0.05 then
		return bodiesCache
	end
	local list: { Instance } = { peopleFolder() }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, name in { "Minions", "CareerResidents" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for m in Bystanders.shootable() do
		table.insert(list, m)
	end
	bodiesCache, bodiesAt = list, t
	return list
end

-- ...and window glass and the cars people sit in (a car is no cover from a sightline or a round).
local seeCache: { Instance } = {}
local seeAt = -1
local function seeThrough(): { Instance }
	local t = os.clock()
	if t - seeAt < 0.05 then
		return seeCache
	end
	local list = table.clone(bodies())
	for _, p in Players:GetPlayers() do
		local car = Seated.vehicle(p.Character)
		if car then
			table.insert(list, car)
		end
	end
	for _, w in CollectionService:GetTagged("CareerWindow") do
		table.insert(list, w)
	end
	seeCache, seeAt = list, t
	return list
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true

local function ground(p: Vector3): Vector3
	groundParams.FilterDescendantsInstances = bodies()
	local hit = workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), groundParams)
	return if hit then hit.Position else p
end

local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.IgnoreWater = true

local function lineClear(a: Vector3, b: Vector3): boolean
	sightParams.FilterDescendantsInstances = seeThrough()
	local r = workspace:Raycast(a, b - a, sightParams)
	return r == nil or (r.Instance.Transparency > 0.6 and not r.Instance.CanCollide)
end

-- The road: a path along out.Road between two points -------------------------------------------------

local graph: { { number } } = {}

local function buildGraph()
	table.clear(graph)
	local road = map and map.Road
	local nodes = road and road.nodes or {}
	for i = 1, #nodes do
		graph[i] = {}
	end
	local links = road and road.links or {}
	local function link(a: number, b: number)
		if graph[a] and graph[b] and a ~= b then
			if not table.find(graph[a], b) then
				table.insert(graph[a], b)
			end
			if not table.find(graph[b], a) then
				table.insert(graph[b], a)
			end
		end
	end
	-- (`links`: { a, b } edges (Neighborhood's), or else a neighbour list per node.)
	local pairs_ = true
	for _, e in links do
		if #e ~= 2 then
			pairs_ = false
			break
		end
	end
	if pairs_ or #links ~= #nodes then
		for _, e in links do
			for k = 1, #e - 1 do
				link(e[k], e[k + 1])
			end
		end
	else
		for i, ns in links do
			for _, j in ns do
				link(i, j)
			end
		end
	end
end

local function nearestNode(p: Vector3, ahead: Vector3?): number?
	local nodes = map and map.Road and map.Road.nodes or {}
	local best, bestD = nil, math.huge
	for i, n in nodes do
		local off = flat(n - p)
		local d = off.Magnitude
		-- (Leaving a curb: a node the car's already facing, if there's one near.)
		if ahead and d > 1 and off.Unit:Dot(ahead) < 0 then
			d += 60
		end
		if d < bestD then
			best, bestD = i, d
		end
	end
	return best
end

local function roadPath(a: number, b: number): { number }
	local nodes = map.Road.nodes
	local dist: { [number]: number } = { [a] = 0 }
	local prev: { [number]: number } = {}
	local open: { [number]: boolean } = { [a] = true }
	while true do
		local u, ud = nil, math.huge
		for n in open do
			if dist[n] < ud then
				u, ud = n, dist[n]
			end
		end
		if not u or u == b then
			break
		end
		open[u] = nil
		for _, v in graph[u] or {} do
			local nd = ud + (nodes[u] - nodes[v]).Magnitude
			if nd < (dist[v] or math.huge) then
				dist[v] = nd
				prev[v] = u
				open[v] = true
			end
		end
	end
	if dist[b] == nil then
		return { a, b } -- (not joined up: straight across)
	end
	local out = { b }
	local n = b
	while prev[n] do
		n = prev[n]
		table.insert(out, 1, n)
	end
	return out
end

-- Corners rounded off (twice), ends kept.
local function chaikin(pts: { Vector3 }): { Vector3 }
	local cur = pts
	for _ = 1, 2 do
		if #cur < 3 then
			return cur
		end
		local nxt = { cur[1] }
		for i = 1, #cur - 1 do
			local a, b = cur[i], cur[i + 1]
			table.insert(nxt, a:Lerp(b, 0.25))
			table.insert(nxt, a:Lerp(b, 0.75))
		end
		table.insert(nxt, cur[#cur])
		cur = nxt
	end
	return cur
end

-- The cars keep clear of each other, and of every other car (a FreeCar, a wreck, a yard's old car):
--   On the road they keep right (fleet.lane: LANE off the road's middle, so two that meet pass).
--   Pulling up, each has a spot of its own (fleet.spot): the curb if nothing stands there and no
--   car's bound for it, else a car's length and a gap on along the road, or across it.
--   On its way, a car standing in its path is gone round where the road's wide enough
--   (fleet.round: a whole row of them, parked along a curb), else it brakes to a stop short of it
--   and waits (fleet.watch, fleet.cut); for one that's moving it waits. Stood there too long it
--   gives up where it is: a call's car pulls up there (at once behind one that's parked for good,
--   near where it's going: its place in the line), one going home is put in its bay (finish).
--   Home, the station's lot is one car's at a time (fleet.taken): the rest wait on the road.
local fleet: any = {
	LANE = 5.5, -- studs right of the road's middle (Neighborhood: two 11-stud lanes)
	ROAD = 11, -- half the road's width
	TURN = 10, -- a corner starts and ends this far from its node, each end in its lane
	APPROACH = 14, -- the last stretch to where it pulls up runs along the road, at most this long
	STEP = 25, -- from one car's spot to the next along a curb (a car's length and a gap)
	CORNER = 14, -- nobody parks this close to a junction
	SCAN = 72, -- studs ahead it looks for a standing car (from full speed it brakes in 57)
	NEAR = 12, -- ...and for one that's moving
	SAMPLE = 3, -- studs between the looks
	STOP_GAP = 6, -- studs short of it that it stops
	LEAD = 16, -- studs of road it takes to pull out round a car, and to pull back in
	RUN = 10, -- ...the least, from a standstill right behind it
	CLEAR = 1, -- studs between the two as it passes
	RETRY = 1, -- seconds between looks for a way round
	GIVE_UP = 10, -- seconds stood behind a car before it gives up (near where it's going, or going home)
	GIVE_UP_PARKED = 1.5, -- ...behind one that's parked for good, within twice NEAR_ENOUGH: its place in the line
	GIVE_UP_FAR = 25, -- ...on its way to a call and still far off
	NEAR_ENOUGH = 70, -- studs of road left that count as near
	SPAWN_WAIT = 12, -- seconds a car waits to come in on the road while another's still at its end
	U_SPEED = 14, -- the U-turn in the station's lot, before it backs into its bay
	U_ACCEL = 8,
	LOT_STOP = 45, -- studs of road short of the lot's mouth that a car going home stops (and waits its turn: clear of the way out)
	LOT_WAIT = 150, -- seconds it'll wait there, or in the line behind, before it gives up
	LOT_HOLD = 25, -- seconds a car called out of its bay waits for one that's backing into the lot
	LOT_NEAR = 50, -- studs from the lot's mouth within which a car that's pulled out still has the lot
	BUMP_SPEED = 8, -- studs/s: a car going this fast knocks a survivor in its way flat (slower: moved aside)
	BUMP_AHEAD = 0.22, -- seconds of its way ahead of its nose that count as in its way (a tick, and the wire)
	BUMP_SIDE = 22, -- the throw: this to the side they're nearer, BUMP_UP up, BUMP_ON of the car's speed on
	BUMP_UP = 20,
	BUMP_ON = 0.6,
	BUMP_DOWN = 1.4, -- seconds limp (a FreeCar's knock)
	BUMP_HURT = 5, -- health it costs (never the last of it)
	BUMP_AGAIN = 2.5, -- seconds before the same one's knocked again: once a pass
	-- The spots tried for a call, in order: { cars' lengths along the road (less than 0: short of
	-- the place, on the way it comes), 1 that side of the road | -1 across it }. A line along the
	-- curb first, which leaves the other lane open. (None one length on past the place: with a car
	-- at the place there's no pulling in that close beyond it.)
	SPOTS = {
		{ 0, 1 },
		{ -1, 1 },
		{ -2, 1 },
		{ -3, 1 },
		{ 0, -1 },
		{ -1, -1 },
		{ 2, 1 },
		{ -2, -1 },
		{ 2, -1 },
		{ -3, -1 },
		{ 3, 1 },
	},
	sizes = setmetatable({}, { __mode = "k" }), -- [Model] = its footprint's size (fleet.size)
	list = {}, -- every car's footprint, as last taken (fleet.feet)
	stamp = -1,
	knocked = setmetatable({}, { __mode = "k" }), -- [Player] = no knock from a car before this (fleet.bump)
	shoved = setmetatable({}, { __mode = "k" }), -- [Player] = nor a move aside
}

-- Keep right: every point of a route between its ends LANE to the right of the way it's going; a
-- corner as the two lanes that meet at it (TURN before its node, TURN after). With `into` (the way
-- the road runs at the far end): the last stretch along the road, not slewed across it from the
-- last node.
function fleet.lane(pts: { Vector3 }, into: Vector3?): { Vector3 }
	local n = #pts
	local out = { pts[1] }
	for i = 2, n - 1 do
		local p = pts[i]
		local d1, d2 = flat(p - pts[i - 1]), flat(pts[i + 1] - p)
		local l1, l2 = d1.Magnitude, d2.Magnitude
		if l1 < 0.5 or l2 < 0.5 then
			table.insert(out, p)
			continue
		end
		d1, d2 = d1.Unit, d2.Unit
		-- (A route's end isn't on the road's middle but in a lane or at a curb: the way to it from
		-- the node next to it is off the road's line a little, and no bend in the road.)
		if d1:Dot(d2) > 0.76 and n > 3 then
			if i == 2 then
				d1 = d2
			elseif i == n - 1 then
				d2 = d1
			end
		end
		local r1, r2 = Vector3.new(-d1.Z, 0, d1.X), Vector3.new(-d2.Z, 0, d2.X)
		if d1:Dot(d2) > 0.9 then
			table.insert(out, p + (r1 + r2).Unit * fleet.LANE)
		else
			local a = math.min(fleet.TURN, l1 * 0.45, l2 * 0.45)
			table.insert(out, p + r1 * fleet.LANE - d1 * a)
			table.insert(out, p + r2 * fleet.LANE + d2 * a)
		end
	end
	local to = pts[n]
	if into and n >= 2 then
		local way = if flat(to - pts[n - 1]):Dot(into) >= 0 then into else -into
		while #out > 1 and flat(to - out[#out]).Magnitude < fleet.APPROACH + 6 do
			table.remove(out)
		end
		local run = flat(to - out[#out]):Dot(way)
		if run > 8 then
			table.insert(out, to - way * math.clamp(run * 0.4, 5, fleet.APPROACH))
		end
	end
	table.insert(out, to)
	return out
end

-- From `from` to `to` by the road, keeping right (corners not yet rounded). `into`: fleet.lane's.
local function roadRoute(from: Vector3, to: Vector3, ahead: Vector3?, into: Vector3?): { Vector3 }
	local pts = { from }
	local nodes = map and map.Road and map.Road.nodes or {}
	if #nodes > 0 then
		local a, b = nearestNode(from, ahead), nearestNode(to)
		if a and b then
			for _, i in roadPath(a, b) do
				local n = nodes[i]
				if flat(n - from).Magnitude > 10 and flat(n - to).Magnitude > 10 then
					table.insert(pts, n)
				end
			end
		end
	end
	-- (Not on past where it's going, to the node beyond it, and back: `to` on the stretch of road
	-- before the last node drops that node.)
	local k = #pts
	if k >= 2 then
		local seg = flat(pts[k] - pts[k - 1])
		local rel = flat(to - pts[k - 1])
		local on = if seg.Magnitude > 0.5 then rel:Dot(seg.Unit) else -1
		if on > 0 and on < seg.Magnitude and (rel - seg.Unit * on).Magnitude <= fleet.ROAD then
			table.remove(pts)
		end
	end
	table.insert(pts, to)
	return fleet.lane(pts, into)
end

local function smooth(pts: { Vector3 }): { Vector3 }
	local out = table.create(#pts)
	for i, p in pts do
		out[i] = ground(p)
	end
	return chaikin(out)
end

local function forwardLeg(pts: { Vector3 }): Leg
	return { pts = smooth(pts), reverse = false, speed = DRIVE_SPEED, accel = DRIVE_ACCEL }
end

-- The road's nearest point to `pos`, a little to its side (where a car pulls up for a spot call).
local function roadPoint(pos: Vector3): Vector3?
	local nodes = map and map.Road and map.Road.nodes
	if not nodes or #nodes == 0 then
		return nil
	end
	local best, bestD = nil, math.huge
	for a, ns in graph do
		for _, b in ns do
			if b > a then
				local A, B = nodes[a], nodes[b]
				local ab = flat(B - A)
				local k = if ab.Magnitude > 0.01 then math.clamp(flat(pos - A):Dot(ab) / ab:Dot(ab), 0, 1) else 0
				local q = A:Lerp(B, k)
				local d = flat(q - pos).Magnitude
				if d < bestD then
					best, bestD = q, d
				end
			end
		end
	end
	if not best then
		local i = nearestNode(pos)
		best = if i then nodes[i] else nil
	end
	if not best then
		return nil
	end
	local off = flat(pos - best)
	if off.Magnitude > 1 then
		best += off.Unit * math.min(4, off.Magnitude)
	end
	return best
end

-- The drive's distance along its route at time t (speed up, cruise, brake to a stop). The client
-- (Career/Cops) does the same sums from the same attributes.
local function along(length: number, t: number, v: number, a: number): number
	local ta = v / a
	local da = 0.5 * a * ta * ta
	if 2 * da > length then
		ta = math.sqrt(length / a)
		local peak = a * ta
		if t <= ta then
			return 0.5 * a * math.max(t, 0) ^ 2
		end
		local t2 = math.min(t - ta, ta)
		return math.min(length, length / 2 + peak * t2 - 0.5 * a * t2 * t2)
	end
	local tc = (length - 2 * da) / v
	if t <= ta then
		return 0.5 * a * math.max(t, 0) ^ 2
	elseif t <= ta + tc then
		return da + v * (t - ta)
	end
	local t3 = math.min(t - ta - tc, ta)
	return math.min(length, da + v * tc + v * t3 - 0.5 * a * t3 * t3)
end

-- Seconds `along` takes to cover `length` (speed up, cruise, brake).
local function legTime(length: number, v: number, a: number): number
	local ta = v / a
	if v * ta > length then -- (never up to speed)
		return 2 * math.sqrt(length / a)
	end
	return 2 * ta + (length - v * ta) / v
end

local function cumulative(pts: { Vector3 }): ({ number }, number)
	local cum = { 0 }
	for i = 2, #pts do
		cum[i] = cum[i - 1] + (pts[i] - pts[i - 1]).Magnitude
	end
	return cum, cum[#cum] or 0
end

-- The server time a driving unit gets to the end of its legs (the one it's on, then the rest).
local function etaOf(u: Unit): number
	local secs = legTime(u.length, u.speed, u.accel)
	for _, leg in u.legs do
		local _, length = cumulative(leg.pts)
		secs += legTime(length, leg.speed, leg.accel)
	end
	return u.t0 + secs
end

local function pointAt(pts: { Vector3 }, cum: { number }, s: number): Vector3
	if s <= 0 then
		return pts[1]
	end
	for i = 2, #pts do
		if cum[i] >= s then
			local seg = cum[i] - cum[i - 1]
			local k = if seg > 0 then (s - cum[i - 1]) / seg else 0
			return pts[i - 1]:Lerp(pts[i], k)
		end
	end
	return pts[#pts]
end

-- (Backing up, the nose points the other way from the way it goes.)
local function poseAt(pts: { Vector3 }, cum: { number }, s: number, length: number, reverse: boolean): CFrame
	local p = pointAt(pts, cum, s)
	local a = pointAt(pts, cum, math.max(0, s - 2))
	local b = pointAt(pts, cum, math.min(length, s + 4))
	local d = flat(b - a)
	if d.Magnitude < 0.05 then
		d = flat(pts[#pts] - pts[math.max(1, #pts - 1)])
	end
	if d.Magnitude < 0.05 then
		d = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(p, p + (if reverse then -d.Unit else d.Unit))
end

-- Clear of every other car (`fleet`, above) -----------------------------------------------------------

-- A car's footprint: its box laid flat, the long side fore and aft, and where that sits from the
-- model's pivot (measured once: a car's parts don't move in it).
function fleet.size(m: Model): any
	local s = fleet.sizes[m]
	if not s then
		local box, size = m:GetBoundingBox()
		local rel = m:GetPivot():ToObjectSpace(box)
		local hw, hl = size.X / 2, size.Z / 2
		if hw > hl then -- (saved sideways)
			rel *= CFrame.Angles(0, math.pi / 2, 0)
			hw, hl = hl, hw
		end
		s = { rel = rel, hw = math.clamp(hw, 0.5, 4.5), hl = math.clamp(hl, 0.5, 11) }
		fleet.sizes[m] = s
	end
	return s
end

-- A car of that size with its pivot at `cf`: its middle and the way it points, flat.
function fleet.at(s: any, cf: CFrame): (Vector3, Vector3)
	local b = cf * s.rel
	return flat(b.Position), flatUnit(b.LookVector)
end

-- Whether two footprints overlap: one with its middle at `p`, pointing `f`, half `hw` wide and
-- `hl` long, and `o` (by the two boxes' own axes).
function fleet.hit(p: Vector3, f: Vector3, hw: number, hl: number, o: any): boolean
	local dx, dz = o.p.X - p.X, o.p.Z - p.Z
	local reach = hw + hl + o.hw + o.hl
	if dx * dx + dz * dz > reach * reach then
		return false
	end
	local g = o.f
	local c = math.abs(f.X * g.X + f.Z * g.Z)
	local s = math.abs(f.X * g.Z - f.Z * g.X)
	return math.abs(dx * f.X + dz * f.Z) <= hl + o.hl * c + o.hw * s
		and math.abs(dz * f.X - dx * f.Z) <= hw + o.hl * s + o.hw * c
		and math.abs(dx * g.X + dz * g.Z) <= o.hl + hl * c + hw * s
		and math.abs(dz * g.X - dx * g.Z) <= o.hw + hl * s + hw * c
end

-- Every car out there now, as footprints { m, p, f, hw, hl, still, u, bay, ghost, kept } (taken
-- afresh each tick): the pool's, every FreeCar (a stolen one, the job's, the residents', a wreck)
-- and the yards' old cars. `still`: not moving just now. `bay`: a police car in its own bay (the
-- lot's lines keep clear of the bays: it's in nobody's way). A police car on the road is there
-- again as `ghost`s: where the leg it's on ends (it'll stand there; not while it's held behind a
-- car; `left`: the road it has to there), and, `kept`, the spot it's bound for (nobody else's to
-- take) and the stretch it crosses the road in to get to it (`cross`, with its `left`: fleet.free).
function fleet.feet(): { any }
	local t = now()
	if t - fleet.stamp < 0.05 then
		return fleet.list
	end
	local list, seen = {}, {}
	local function add(m: Model, cf: CFrame): any
		local s = fleet.size(m)
		local p, f = fleet.at(s, cf)
		local o = { m = m, p = p, f = f, hw = s.hw, hl = s.hl, still = true }
		table.insert(list, o)
		return o
	end
	for _, v in pool do
		local m = v.model
		if m and m.Parent and not v.stolen then
			seen[m] = true
			local u: Unit? = nil
			for _, x in units do
				if x.vehicle == v and x.state ~= "Done" then
					u = x
				end
			end
			local bay = v.bay
			local o = add(m, m:GetPivot())
			o.u = u
			if u and (u.state == "Drive" or u.state == "Leave") and u.route and u.cum then
				o.still = u.held ~= nil -- (stood behind a car; else it's moving, or about to)
				local e = poseAt(u.route, u.cum, u.length, u.length, u.reverse)
				if not u.held and flat(e.Position - m:GetPivot().Position).Magnitude > 6 then
					local g = add(m, e)
					g.u, g.ghost = u, true
					g.bay = bay ~= nil and flat(g.p - bay.Position).Magnitude < 2
					g.left = u.length - along(u.length, serverNow() - u.t0, u.speed, u.accel) -- (road to there)
				end
				if u.park and u.state == "Drive" then
					local k = add(m, u.park)
					k.u, k.ghost, k.kept = u, true, true
					if u.cross then
						k = add(m, u.cross)
						k.u, k.ghost, k.kept, k.cross = u, true, true, true
						k.left = fleet.left(u, along(u.length, serverNow() - u.t0, u.speed, u.accel)) - 19
					end
				end
			end
			o.bay = bay ~= nil and o.still and flat(o.p - bay.Position).Magnitude < 2
		end
	end
	for _, tag in { "FreeCar", "SteerAround" } do
		for _, m in CollectionService:GetTagged(tag) do
			if not seen[m] and m:IsA("Model") and m:IsDescendantOf(workspace) then
				seen[m] = true
				local o = add(m, m:GetPivot())
				local root = m.PrimaryPart
				o.still = not (root and not root.Anchored and root.AssemblyLinearVelocity.Magnitude > 2)
			end
		end
	end
	fleet.list, fleet.stamp = list, t
	return list
end

-- Whether `car` could stand with its pivot at `cf` and `gap` studs to spare fore and aft (a third
-- of that to its sides): no car there, and none bound there. `later`: for when it gets there, so
-- one that's only driving through now doesn't count (where it'll stand does). `lead`: the road it
-- has to there, so the stretch another car crosses the road in doesn't count either once that
-- car's nearer it than this one is (it'll be over before this one comes).
function fleet.free(car: Model, cf: CFrame, gap: number, later: boolean?, lead: number?): boolean
	local s = fleet.size(car)
	local p, f = fleet.at(s, cf)
	for _, o in fleet.feet() do
		if
			o.m ~= car
			and (o.still or not later)
			and not (o.cross and lead and o.left <= lead + 10)
			and fleet.hit(p, f, s.hw + gap * 0.3, s.hl + gap, o)
		then
			return false
		end
	end
	return true
end

-- The stretch of road nearest `pos`: its two nodes, and the point on it.
function fleet.edge(pos: Vector3): (number?, number?, Vector3?)
	local nodes = map and map.Road and map.Road.nodes
	local ba, bb, bq, bd = nil, nil, nil, math.huge
	for a, ns in if nodes then graph else {} do
		for _, b in ns do
			if b > a then
				local A, B = nodes[a], nodes[b]
				local ab = flat(B - A)
				local k = if ab.Magnitude > 0.01 then math.clamp(flat(pos - A):Dot(ab) / ab:Dot(ab), 0, 1) else 0
				local q = A:Lerp(B, k)
				local d = flat(q - pos).Magnitude
				if d < bd then
					ba, bb, bq, bd = a, b, q, d
				end
			end
		end
	end
	return ba, bb, bq
end

-- `dist` studs along the road from `q` (on the stretch from node a to node b; less than 0: back
-- toward a), round its bends: the point there, and the way the road runs at it (in a to b's
-- sense). Nothing through a junction or past the road's end, nor within CORNER of a junction.
function fleet.walk(a: number, b: number, q: Vector3, dist: number): (Vector3?, Vector3?)
	local nodes = map.Road.nodes
	local sign = 1
	if dist < 0 then
		a, b, dist, sign = b, a, -dist, -1
	end
	local p = q
	for _ = 1, 8 do
		local A, B = nodes[a], nodes[b]
		local left = flat(B - p).Magnitude
		if dist <= left then
			local d = flatUnit(B - A)
			local at = p + d * dist
			if
				(#graph[a] > 2 and flat(at - A).Magnitude < fleet.CORNER)
				or (#graph[b] > 2 and left - dist < fleet.CORNER)
			then
				return nil, nil
			end
			return at, d * sign
		end
		local ns = graph[b]
		if #ns ~= 2 then
			return nil, nil
		end
		dist -= left
		a, b, p = b, if ns[1] == a then ns[2] else ns[1], B
	end
	return nil, nil
end

-- Where a unit's car really pulls up, for `base` (a house's curb, with `facing` the way its lane
-- runs; or the road by a spot): there, if no car stands there and none's bound for it. Else a
-- car's length and a gap away along the road (behind first: reached without passing the one
-- that's there; then ahead), across the road, then farther along. On the road, facing the way its
-- lane runs. (Nothing free: there all the same, and it stops short of whatever's in the way.)
-- `from`: where it sets out from ("behind" is on the way it comes along the road). Second: the
-- stretch where it crosses the road to a spot on the far side (u.cross: nobody's spot either).
function fleet.spot(car: Model, base: Vector3, facing: Vector3?, from: Vector3?): (CFrame, CFrame?)
	local a, b, q = fleet.edge(base)
	if not a or not b or not q then
		return CFrame.lookAt(base, base + (facing or Vector3.new(0, 0, -1))), nil
	end
	local nodes = map.Road.nodes
	local e = flatUnit(nodes[b] - nodes[a])
	local side = if flat(base - q):Dot(Vector3.new(-e.Z, 0, e.X)) >= 0 then 1 else -1
	local toward = side -- (in a to b's sense: the way its lane runs, unless it comes the other way)
	local road: number? = nil -- (the road it has to `base`)
	if from then
		local r = roadRoute(from, base)
		toward = if flat(r[#r] - r[#r - 1]):Dot(e) >= 0 then 1 else -1
		road = select(2, cumulative(r))
	end
	local first: CFrame? = nil
	for _, c in fleet.SPOTS do
		local at: Vector3?, way: Vector3? = q, e
		if c[1] ~= 0 then
			at, way = fleet.walk(a, b, q, c[1] * fleet.STEP * toward)
		end
		if at and way then
			local flow = way * (side * c[2])
			local pos = at + Vector3.new(-flow.Z, 0, flow.X) * fleet.LANE
			if facing and c[1] == 0 and c[2] == 1 then
				pos, flow = base, facing -- (a house's curb: as the map has it)
			end
			pos = ground(pos)
			local cf = CFrame.lookAt(pos, pos + flow)
			first = first or cf
			-- (Across the road from the lane it comes in: the stretch it crosses over in, short of
			-- the spot, has to be clear too, and is kept clear for it.)
			local over = if flow:Dot(way * toward) < 0 then cf + flow * 19 else nil
			local lead = if road then road + c[1] * fleet.STEP else nil
			if fleet.free(car, cf, 2.5, true, lead) and (not over or fleet.free(car, over, 1.5, true, lead)) then
				return cf, over
			end
		end
	end
	return first :: CFrame, nil
end

-- How far it'd roll on if it braked now, `tau` seconds into its leg: as far again as it's come
-- while it's still speeding up; no saying once it's braking for the leg's end.
function fleet.brake(u: Unit, tau: number): number
	local v, a = u.speed, u.accel
	local ta = math.min(v / a, math.sqrt(u.length / a))
	if tau <= ta then
		return 0.5 * a * tau * tau
	end
	local da = 0.5 * a * ta * ta
	if tau <= ta + math.max(0, u.length - 2 * da) / v then
		return da
	end
	return math.huge
end

-- The road it has left: the leg it's on from `s` studs along it, and those after.
function fleet.left(u: Unit, s: number): number
	local n = u.length - s
	for _, leg in u.legs do
		local _, length = cumulative(leg.pts)
		n += length
	end
	return n
end

-- A leg's route, for the client (as startLeg's).
function fleet.publish(car: Model, pts: { Vector3 })
	local flatPts = table.create(#pts * 3)
	for _, p in pts do
		table.insert(flatPts, math.floor(p.X * 100 + 0.5) / 100)
		table.insert(flatPts, math.floor(p.Y * 100 + 0.5) / 100)
		table.insert(flatPts, math.floor(p.Z * 100 + 0.5) / 100)
	end
	car:SetAttribute("Route", HttpService:JSONEncode(flatPts))
end

-- The leg it's on ends `at` studs along it instead: it brakes to a stop there as at any leg's end
-- (the caller's seen there's room to: fleet.brake), or with `at` where it is it stops dead. The
-- rest of the way is a leg of its own, next.
function fleet.cut(u: Unit, s: number, at: number, t: number)
	local car, pts, cum = u.car :: Model, u.route :: { Vector3 }, u.cum :: { number }
	local stop = pointAt(pts, cum, at)
	local head, tail = {}, { stop }
	for i, p in pts do
		if cum[i] < at - 0.05 then
			table.insert(head, p)
		elseif cum[i] > at + 0.05 then
			table.insert(tail, p)
		end
	end
	table.insert(head, stop)
	if #tail > 1 then
		table.insert(u.legs, 1, { pts = tail, reverse = u.reverse, speed = u.speed, accel = u.accel })
	end
	local c2, length = cumulative(head)
	u.route, u.cum, u.length = head, c2, length
	if at <= s then
		u.t0 = t - legTime(length, u.speed, u.accel) -- (the leg's over, here)
		car:SetAttribute("RouteT0", u.t0)
	end
	fleet.publish(car, head)
	if u.eta then
		u.eta = etaOf(u)
	end
end

-- Stopped for a car in its way. At a leg's start it's held there ("hold"; "stop" once that's been
-- too long: it gives up where it is). Under way it stops dead, and the rest of the leg waits at
-- its start (nothing). `line`: behind a car that's waiting for the station's lot, as it is: no
-- giving up short of LOT_WAIT. `parked`: behind a car that isn't going anywhere (a unit's at its
-- scene, a FreeCar, a wreck): near where it's going, that's where it pulls up, at once.
function fleet.halt(u: Unit, s: number, t: number, dt: number, line: boolean?, parked: boolean?): string?
	if s >= 0.5 then
		fleet.cut(u, s, s, t)
		return nil
	end
	local car = u.car :: Model
	u.t0 = t
	car:SetAttribute("RouteT0", t)
	if u.eta then
		u.eta += dt -- (held up: it pulls up later)
	end
	local n = now()
	u.held = u.held or n
	local long = n - (u.held :: number)
	if line then
		return if long > fleet.LOT_WAIT then "stop" else "hold" -- (in the line for the station's lot)
	end
	local near = u.state == "Drive" and fleet.left(u, s) < fleet.NEAR_ENOUGH * (if parked then 2 else 1)
	if
		long > (if parked and near then fleet.GIVE_UP_PARKED else fleet.GIVE_UP)
		and (u.state ~= "Drive" or long > fleet.GIVE_UP_FAR or near)
	then
		return "stop"
	end
	return "hold"
end

-- Whether a car half `hw` wide is on the road with its middle at `p` (or on the station's lot).
function fleet.onRoad(p: Vector3, hw: number): boolean
	local _, _, q = fleet.edge(p)
	if q and flat(q - p).Magnitude <= fleet.ROAD + 1.5 - hw then
		return true
	end
	local st = station
	for _, bay in if st then st.bays else {} do
		if flat(bay.Position - p).Magnitude < 70 then
			return true
		end
	end
	return false
end

-- A way round `o`, a car standing in the leg's path from `hitAt` studs along it: out to one side
-- of it (the nearer first, if that's on the road and nothing else stands there), past it, and back
-- onto the line. True with the leg's route from here laid round it; false and it's as it was (no
-- room, or the leg ends right by it).
function fleet.round(u: Unit, s: number, hitAt: number, o: any): boolean
	local car, pts, cum, length = u.car :: Model, u.route :: { Vector3 }, u.cum :: { number }, u.length
	local size = fleet.size(car)
	-- Past it, and past the next one standing on its line before it could be back on it, and the
	-- next (a row parked along a curb): `row`, and where the line's clear again.
	local row, past = { o }, hitAt
	for _, cur in row do
		repeat
			past += fleet.SAMPLE
			local pp, pf = fleet.at(size, poseAt(pts, cum, math.min(past, length), length, false))
		until past >= length or past > hitAt + 200 or not fleet.hit(pp, pf, size.hw + 0.4, size.hl + 0.8, cur)
		local d, more = past, #row < 8
		while more and d <= math.min(past + fleet.LEAD + 8, length) do
			local pp, pf = fleet.at(size, poseAt(pts, cum, d, length, false))
			for _, other in fleet.feet() do
				if
					other.m ~= car
					and other.still
					and not other.kept
					and not other.bay
					and not table.find(row, other)
					and fleet.hit(pp, pf, size.hw + 0.4, size.hl + 0.8, other)
				then
					table.insert(row, other)
					past, more = d, false
					break
				end
			end
			d += fleet.SAMPLE
		end
	end
	-- Off the line at `out`, all the way over by `full`, there till `hold`, on the line again at
	-- `back` (the leg's end, if that's where it's going: at least RUN of road to pull in over).
	local out = math.max(s + 0.5, hitAt - fleet.SAMPLE - fleet.LEAD)
	local full = math.max(hitAt - fleet.SAMPLE, out + fleet.RUN)
	local hold = math.max(past, full + 4)
	local back = math.min(hold + fleet.LEAD, length)
	if back - hold < fleet.RUN then
		return false
	end
	-- How far to either side of the line the cars reach, where they're passed.
	local mid = poseAt(pts, cum, (hitAt + past) / 2, length, false)
	local lo, hi = math.huge, -math.huge
	for _, cur in row do
		local right = Vector3.new(-cur.f.Z, 0, cur.f.X)
		for _, k in { Vector3.new(1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(-1, 0, -1) } do
			local corner = cur.p + cur.f * (cur.hl * k.Z) + right * (cur.hw * k.X)
			local x = mid:PointToObjectSpace(Vector3.new(corner.X, mid.Position.Y, corner.Z)).X
			lo, hi = math.min(lo, x), math.max(hi, x)
		end
	end
	local reach = size.hw + fleet.CLEAR
	for _, x in if reach - lo <= hi + reach then { lo - reach, hi + reach } else { hi + reach, lo - reach } do
		if math.abs(x) > 15 then
			continue
		end
		local raw = { pointAt(pts, cum, out) }
		if full - out > 5 then
			table.insert(raw, pointAt(pts, cum, out + 2))
		end
		local ok = true
		local d = full
		while ok do
			local at = poseAt(pts, cum, d, length, false) * Vector3.new(x, 0, 0)
			ok = fleet.onRoad(at, size.hw)
			table.insert(raw, ground(at))
			if d >= hold then
				break
			end
			d = math.min(d + 6, hold)
		end
		table.insert(raw, pointAt(pts, cum, back - 2))
		table.insert(raw, pointAt(pts, cum, back))
		-- Nothing standing along it (the ones it's going round least of all)? Nor, over its first
		-- stretch, a car that's moving there now: one passing alongside, one coming the other way.
		local way = chaikin(raw)
		local wcum, wlen = cumulative(way)
		local w = 0
		while ok and w <= wlen do
			local wp, wf = fleet.at(size, poseAt(way, wcum, w, wlen, false))
			for _, other in fleet.feet() do
				local pad = if other.still then 0.3 elseif w < 45 and not other.ghost then 4 else nil
				if other.m ~= car and pad and fleet.hit(wp, wf, size.hw + 0.3, size.hl + pad, other) then
					ok = false
					break
				end
			end
			w += 2.5
		end
		if ok then
			-- (What's behind it stays as it was: where it is on the leg doesn't change.)
			local route = {}
			for i, p in pts do
				if cum[i] < out - 0.05 then
					table.insert(route, p)
				end
			end
			for _, p in way do
				table.insert(route, p)
			end
			for i, p in pts do
				if cum[i] > back + 0.05 then
					table.insert(route, p)
				end
			end
			local c2, len2 = cumulative(route)
			u.route, u.cum, u.length = route, c2, len2
			fleet.publish(car, route)
			if u.eta then
				u.eta = etaOf(u)
			end
			return true
		end
	end
	return false
end

-- (Debug: career copcar.) How clear `m` stands of every other car: 0 inside one, else the least of
-- 1, 2, 4, 8 studs more each way at which it'd touch one (9: none of them), and that car's name.
function fleet.gap(m: Model): (number, string?)
	local s = fleet.size(m)
	local p, f = fleet.at(s, m:GetPivot())
	local gap: number, by: string? = 9, nil
	for _, o in fleet.feet() do
		if o.m ~= m and not o.ghost then
			for _, pad in { 0, 1, 2, 4, 8 } do
				if pad < gap and fleet.hit(p, f, s.hw + pad, s.hl + pad, o) then
					gap, by = pad, o.m.Name
					break
				end
			end
		end
	end
	return gap, by
end

-- A car in the way of `u`'s, `s` studs along its leg. Nothing: the way's clear, or it's been seen
-- to (the leg laid round it, or cut short of it). "hold": it stands at its leg's start for now.
-- "stop": it's stood there too long, and gives up where it is (fleet.halt).
--   A standing car, or where one's rolling to a stop, within SCAN of road: round it (fleet.round),
--   else a stop STOP_GAP short of it, braking as at any leg's end where there's the room, dead
--   where there isn't. A moving one within NEAR: it waits. One it's in already (a car put down on
--   it, a wreck thrown at it): on out of it, not stuck in it; of two police cars under way, the
--   later one out waits for the earlier to pull clear.
function fleet.watch(u: Unit, s: number, t: number, dt: number): string?
	local car, pts, cum, length = u.car :: Model, u.route :: { Vector3 }, u.cum :: { number }, u.length
	if #pts < 2 then
		return nil
	end
	local size = fleet.size(car)
	local p0, f0 = fleet.at(size, poseAt(pts, cum, s, length, u.reverse))
	local reach = (fleet.SCAN + 30) ^ 2
	local near: { any }? = nil
	for _, o in fleet.feet() do
		local dx, dz = o.p.X - p0.X, o.p.Z - p0.Z
		if o.m ~= car and not o.bay and not o.kept and dx * dx + dz * dz < reach then
			if o.ghost or not fleet.hit(p0, f0, size.hw, size.hl, o) then
				near = near or {}
				table.insert(near :: { any }, o)
			elseif o.u and not o.still and o.u.id < u.id then
				return fleet.halt(u, s, t, dt)
			end
		end
	end
	if not near then
		u.held = nil
		return nil
	end
	local last = math.min(length, s + fleet.SCAN)
	local hit, hitAt = nil, 0
	local i, d = 2, fleet.SAMPLE
	while not hit do
		local sd = math.min(s + d, last)
		while i < #pts and cum[i] < sd do
			i += 1
		end
		local a, b = pts[i - 1], pts[i]
		local seg = cum[i] - cum[i - 1]
		local pos = if seg > 0 then a:Lerp(b, math.clamp((sd - cum[i - 1]) / seg, 0, 1)) else b
		local dir = flat(b - a)
		local look = if dir.Magnitude < 0.05 then f0 elseif u.reverse then -dir.Unit else dir.Unit
		local p, f = fleet.at(size, CFrame.lookAt(pos, pos + look))
		for _, o in near do
			-- (Where a car's about to stand: not if this one's by there well before it is.)
			if
				(o.still or d <= fleet.NEAR)
				and not (o.left and d + 10 < o.left)
				and fleet.hit(p, f, size.hw + 0.4, size.hl + 0.8, o)
			then
				hit, hitAt = o, sd
				break
			end
		end
		if sd >= last then
			break
		end
		d += fleet.SAMPLE
	end
	if not hit then
		-- Two police cars under way whose lines meet (out of two bays for the one exit, at a
		-- crossing): where each will be over the next moments; the later one out gives way.
		for _, o in near do
			local ou = o.u
			if ou and not o.still and not o.ghost and ou.id < u.id and ou.route and ou.cum then
				for k = 1, 4 do
					local mine =
						poseAt(pts, cum, along(length, t + k * 0.15 - u.t0, u.speed, u.accel), length, u.reverse)
					local its = poseAt(
						ou.route,
						ou.cum,
						along(ou.length, t + k * 0.15 - ou.t0, ou.speed, ou.accel),
						ou.length,
						ou.reverse
					)
					local p, f = fleet.at(size, mine)
					local ip, jf = fleet.at(fleet.size(o.m), its)
					if fleet.hit(p, f, size.hw + 0.4, size.hl + 0.8, { p = ip, f = jf, hw = o.hw, hl = o.hl }) then
						return fleet.halt(u, s, t, dt)
					end
				end
			end
		end
		u.held = nil
		return nil
	end
	-- (Bound for the station's lot, behind another that is: in line behind it, not round it, and
	-- no giving up while the line's moving.)
	local line = u.state == "Leave"
		and hit.u ~= nil
		and hit.u.state == "Leave"
		and #u.legs > 0
		and u.legs[#u.legs].lot == true
	if not hit.still then
		return fleet.halt(u, s, t, dt, line)
	end
	local brake = fleet.brake(u, t - u.t0)
	local n = now()
	if not line and not u.reverse and brake < math.huge and n - (u.tried or 0) >= fleet.RETRY then
		u.tried = n
		if fleet.round(u, s, hitAt, hit) then
			u.held = nil
			return nil
		end
	end
	local stop = hitAt - fleet.SAMPLE - fleet.STOP_GAP
	if stop >= s + brake + 0.5 then
		fleet.cut(u, s, stop, t)
		u.held = nil
		return nil
	end
	local its = hit.u
	return fleet.halt(
		u,
		s,
		t,
		dt,
		line,
		not hit.ghost and (its == nil or (its.state ~= "Drive" and its.state ~= "Leave"))
	)
end

-- SPOTLIGHT_PURSUIT (Career/Pursuit): a car that left the road for someone in the helicopter's
-- light stands at the end of a run it drove over open ground (u.offRun: its points, from the road
-- out). Before it drives anywhere by road it backs down that run to where it left the road: the
-- leg for that, and the point of the road it ends at. nil: it's on the road (or not on its run:
-- as before this, it sets out from where it stands).
function fleet.back(u: Unit, pivot: CFrame): (Leg?, Vector3?)
	local run = (u :: any).offRun :: { Vector3 }?
	if not run or #run < 2 then
		return nil, nil
	end
	local p = pivot.Position
	local best, bestD = 1, math.huge
	for i, q in run do
		local d = flat(q - p).Magnitude
		if d < bestD then
			best, bestD = i, d
		end
	end
	if best <= 1 or bestD > 14 or flat(run[1] - p).Magnitude < 8 then
		(u :: any).offRun = nil
		return nil, nil
	end
	local pts = { p }
	for i = best - 1, 1, -1 do
		table.insert(pts, run[i])
	end
	local N = Cops.Pursuit.N
	return { pts = pts, reverse = true, speed = N.BACK_SPEED, accel = N.BACK_ACCEL }, run[1]
end

-- The cars -----------------------------------------------------------------------------------------

-- A bay's parking spot: on the ground, nose toward the lot's exit.
local function parkCF(bay: CFrame): CFrame
	local p = ground(bay.Position)
	return CFrame.lookAt(p, p + flatUnit(bay.LookVector))
end

local function startLeg(u: Unit, leg: Leg)
	local car = u.car :: Model
	local cum, length = cumulative(leg.pts)
	u.route, u.cum, u.length = leg.pts, cum, length
	u.reverse, u.speed, u.accel = leg.reverse, leg.speed, leg.accel
	u.t0 = serverNow()
	u.lastSync = 0
	local flatPts = table.create(#leg.pts * 3)
	for _, p in leg.pts do
		table.insert(flatPts, math.floor(p.X * 100 + 0.5) / 100)
		table.insert(flatPts, math.floor(p.Y * 100 + 0.5) / 100)
		table.insert(flatPts, math.floor(p.Z * 100 + 0.5) / 100)
	end
	car:SetAttribute("RouteSpeed", leg.speed)
	car:SetAttribute("RouteAccel", leg.accel)
	car:SetAttribute("RouteReverse", if leg.reverse then true else nil)
	car:SetAttribute("RouteT0", u.t0)
	car:SetAttribute("Route", HttpService:JSONEncode(flatPts))
	if u.root and #leg.pts > 0 then
		u.root.CFrame = poseAt(leg.pts, cum, 0, length, leg.reverse)
	end
end

local function startDrive(u: Unit, legs: { Leg })
	local car = u.car :: Model
	Police.setCollide(car, false)
	Police.headlights(car, true)
	u.legs = legs
	u.held, u.tried, u.lot = nil, nil, nil
	local first = table.remove(legs, 1)
	if first then
		startLeg(u, first)
	end
end

local function stopDrive(u: Unit)
	local car = u.car
	if not car then
		return
	end
	car:SetAttribute("Route", nil)
	car:SetAttribute("RouteReverse", nil)
	if u.route and u.cum and u.root and #u.route > 0 then
		u.root.CFrame = poseAt(u.route, u.cum, u.length, u.length, u.reverse)
	end
	u.route = nil
	table.clear(u.legs)
end

-- A survivor on foot in the way of a car that's moving. It used to wait for them (drive's hold),
-- and shuddered there: the client, a tick ahead of each nudge to its clock, snapped back ten times
-- a second, and the anchored body shoved them about. Now it keeps its line and its speed and they're
-- knocked out of its way: thrown to the side they're nearer, limp for a moment (Items.ragdoll, as a
-- FreeCar's run-down), BUMP_HURT of their health gone and never the last of it; once a pass
-- (BUMP_AGAIN). Too slow for that (under BUMP_SPEED: pulling out, parking), or they can't go down
-- (down already, only just up): moved aside, out from under it, so nobody's ever in the car or
-- under it. A car that's standing does neither. Not riders (a FreeCar's fleet.watch's), nor the
-- hidden, the dead, or one being cuffed (blocked: it waits for those).
function fleet.bump(u: Unit, pose: CFrame, v: number)
	local car = u.car
	if v < 0.5 or not car then
		return
	end
	local size = fleet.size(car)
	local p, f = fleet.at(size, pose)
	local dir = if u.reverse then -f else f
	local right = Vector3.new(-dir.Z, 0, dir.X)
	local hw, hl = size.hw + 1, size.hl + 1
	local t = now()
	for _, plr in Players:GetPlayers() do
		local c = plr.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if
			not c
			or not r
			or not h
			or h.Health <= 0
			or h.SeatPart
			or plr:GetAttribute("Status") ~= "Alive"
			or plr:GetAttribute("Hidden")
			or plr:GetAttribute("InCutscene")
			or plr:GetAttribute("CareerCuffing")
		then
			continue
		end
		local rel = flat(r.Position) - p
		local on, side, y = rel:Dot(dir), rel:Dot(right), r.Position.Y - pose.Position.Y
		if math.abs(side) >= hw or on <= -hl or on >= hl + v * fleet.BUMP_AHEAD or y < -1 or y > 10 then
			continue
		end
		local out = if side >= 0 then 1 else -1
		local thrown = false
		local items = Game and Game.Items
		if
			v >= fleet.BUMP_SPEED
			and (fleet.knocked[plr] or 0) <= t
			and items
			and typeof(items.ragdoll) == "function"
		then
			local impulse = dir * (v * fleet.BUMP_ON)
				+ right * (out * fleet.BUMP_SIDE)
				+ Vector3.new(0, fleet.BUMP_UP, 0)
			local ok, did = pcall(items.ragdoll, plr, impulse, fleet.BUMP_DOWN, "a police car", "Car")
			thrown = ok and did == true
			if thrown then
				fleet.knocked[plr] = t + fleet.BUMP_AGAIN
				local amount = math.floor(math.min(fleet.BUMP_HURT, h.Health - 1))
				if amount >= 1 then
					h:TakeDamage(amount)
				end
				Net.Event:FireAllClients("Sfx", "CareerThud", r.Position, { Volume = 0.6, RollOffMaxDistance = 70 })
			end
		end
		-- (Under it, or all but: out to its side, there and then. Thrown from just ahead of it, the
		-- throw's enough; if it isn't, this is, a tick on.)
		if on < hl and (thrown or (fleet.shoved[plr] or 0) <= t) then
			fleet.shoved[plr] = t + 0.12
			c:PivotTo(CFrame.new(r.Position + right * (out * (hw + 0.7) - side)) * r.CFrame.Rotation)
		end
	end
end

-- Someone on the road just ahead that it won't run down (a resident, an officer, a survivor being
-- cuffed): it waits for them. (A survivor on foot: fleet.bump.)
local function blocked(pose: CFrame): boolean
	local function check(r: BasePart?): boolean
		if not r then
			return false
		end
		local l = pose:PointToObjectSpace(r.Position)
		return l.Z < 0 and l.Z > -20 and math.abs(l.X) < 4.8 and math.abs(l.Y) < 8
	end
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if p:GetAttribute("CareerCuffing") and check(r) then
			return true
		end
	end
	for _, r in Bystanders.roots() do
		if check(r) then
			return true
		end
	end
	return false
end

-- Driving: the root on the route at 10 Hz (the client smooths it). True once the last leg's done.
local function drive(u: Unit, dt: number): boolean
	local car, pts, cum = u.car, u.route, u.cum
	if not car or not pts or not cum or not u.root or #pts == 0 then
		return true
	end
	local t = serverNow()
	local s = along(u.length, t - u.t0, u.speed, u.accel)
	local pose = poseAt(pts, cum, s, u.length, u.reverse)
	if s < u.length - 0.5 then
		-- Someone it won't run down just ahead (blocked): it stops dead and is held at the start of
		-- what's left (fleet.halt; its clock nudged back each tick, as this was, had the client
		-- shudder on the spot). A car in its way (fleet.watch): round it, a stop short of it, or
		-- held at the leg's start. Held too long, and where it stands is the end of its drive.
		local held: string? = nil
		if not u.reverse and blocked(pose) then
			held = fleet.halt(u, s, t, dt)
		else
			held = fleet.watch(u, s, t, dt)
		end
		if held == "stop" then
			car:SetAttribute("Route", nil)
			car:SetAttribute("RouteReverse", nil)
			u.route, u.held = nil, nil
			table.clear(u.legs)
			return true
		elseif held then
			return false
		end
	end
	-- (Under way this tick: a survivor on foot in its way is knocked out of it, at the speed it has.)
	fleet.bump(u, pose, (along(u.length, t - u.t0 + 0.1, u.speed, u.accel) - s) * 10)
	if t - u.lastSync >= 0.1 then
		u.lastSync = t
		u.root.CFrame = pose
	end
	if s < u.length - 0.05 then
		return false
	end
	local nextLeg = u.legs[1]
	if nextLeg then
		-- (The station's lot, one at a time: it stands at the lot's mouth till the lot's its own.)
		if nextLeg.lot and u.lot ~= "in" then
			if fleet.taken(u) then
				u.held = u.held or now()
				if now() - u.held > fleet.LOT_WAIT then
					car:SetAttribute("Route", nil)
					car:SetAttribute("RouteReverse", nil)
					u.route, u.held = nil, nil
					table.clear(u.legs)
					return true
				end
				return false
			end
			u.lot, u.held = "in", nil
		end
		table.remove(u.legs, 1)
		u.root.CFrame = pose
		startLeg(u, nextLeg)
		return false
	end
	return true
end

-- The lot's way out for a bay's car: the station's exit, else straight on from the bay.
local function exitOf(v: Vehicle): CFrame?
	local st = station
	if not st or not v.bay then
		return nil
	end
	if st.exit then
		return st.exit
	end
	local cf = parkCF(v.bay)
	return cf + cf.LookVector * 16
end

-- The station's lot is one car's at a time to turn round in (homeLegs: the U-turn and the way back
-- into its bay cross the lines of the bays beside its own), and not while one's pulling out of
-- its bay through it: whether another has it now. A car that comes home meanwhile waits on the
-- road, LOT_STOP short of the lot's mouth, the next behind it (drive, fleet.watch). `out`: for a
-- car about to pull out of its bay, which waits there for one turning round (unitTick), not for
-- the others pulling out.
function fleet.taken(u: Unit, out: boolean?): boolean
	for _, x in units do
		if x == u or not x.lot or not x.route then
			continue
		elseif x.lot == "in" and x.state == "Leave" then
			return true
		elseif not out and x.lot == "out" and x.state == "Drive" and x.root and x.vehicle then
			local bay, e = x.vehicle.bay, exitOf(x.vehicle)
			if bay and e then
				local at = x.root.CFrame.Position
				local toMouth = flat(at - e.Position).Magnitude
				if
					toMouth < fleet.LOT_NEAR
					or flat(at - bay.Position).Magnitude < flat(e.Position - bay.Position).Magnitude
				then
					return true
				end
			end
		end
	end
	return false
end

-- Out on a call: from the bay (nose out) through the lot's exit, or in on the road in (on its
-- right: the one going out keeps to its own side). `into`: the way the road runs where it pulls up.
local function outLegs(v: Vehicle, park: Vector3, into: Vector3?): { Leg }
	local exit = exitOf(v)
	if exit and v.bay then
		local cf = parkCF(v.bay)
		local pts = { cf.Position, cf.Position + cf.LookVector * 7 }
		for _, p in roadRoute(exit.Position, park, flatUnit(exit.LookVector), into) do
			table.insert(pts, p)
		end
		return { forwardLeg(pts) }
	end
	local start = map and map.PoliceIn
	if typeof(start) ~= "CFrame" then
		return {}
	end
	local look = flatUnit(start.LookVector)
	local from = start.Position + Vector3.new(-look.Z, 0, look.X) * fleet.LANE
	return { forwardLeg(roadRoute(from, park, look, into)) }
end

-- Home: to the lot's mouth (where it waits its turn: fleet.taken), in and down beside the bays, a
-- U-turn in the open lot (its body never nearer the bays than D - R - 7: clear of the noses of the
-- cars in them), then straight back into its own bay, nose out again; or off on the road out.
local function homeLegs(u: Unit): { Leg }
	local car = u.car :: Model
	local pivot = car:GetPivot()
	-- (SPOTLIGHT_PURSUIT: off the road at the end of a run, it backs down that to the road first.)
	local back, onRoad = fleet.back(u, pivot)
	if back and onRoad then
		local legs = fleet.homeFrom(u, CFrame.new(onRoad) * pivot.Rotation)
		table.insert(legs, 1, back)
		return legs
	end
	return fleet.homeFrom(u, pivot)
end

-- (homeLegs' own, from `pivot`: where the car is, or the point of the road it backs down to.)
function fleet.homeFrom(u: Unit, pivot: CFrame): { Leg }
	local v = u.vehicle
	local exitCF = if v then exitOf(v) else nil
	if v and v.bay and exitCF then
		local cf = parkCF(v.bay)
		local L, S, p = cf.LookVector, cf.RightVector, cf.Position
		local side = if (exitCF.Position - p):Dot(S) >= 0 then 1 else -1
		local R, D = 10, 30 -- the turn's radius, and how far out from the bay it ends (on the bay's line)
		local c = p + L * D + S * (side * R)
		-- (By the road to LOT_STOP short of the lot's mouth and no farther: fleet.taken. The rest of
		-- the road is the way in's.)
		local road = roadRoute(pivot.Position, exitCF.Position, flatUnit(pivot.LookVector))
		local cum, length = cumulative(road)
		local stop = math.max(0, length - fleet.LOT_STOP)
		local pts, way = {}, { pointAt(road, cum, stop) }
		for i, q in road do
			if cum[i] < stop - 1 then
				table.insert(pts, q)
			elseif cum[i] > stop + 1 then
				table.insert(way, q)
			end
		end
		table.insert(pts, way[1])
		if #pts < 2 then -- (at the lot's mouth as it is: a leg all the same, for its end's wait)
			pts = { pivot.Position, pivot.Position + flatUnit(pivot.LookVector) * 0.5 }
			way[1] = pts[2]
		end
		local from = p + L * (D + 6) + S * (side * 2 * R)
		local turn = { from }
		for a = 0, 180, 30 do
			table.insert(turn, c + S * (side * R * math.cos(math.rad(a))) - L * (R * math.sin(math.rad(a))))
		end
		table.insert(turn, p + L * (D + 5))
		table.insert(way, from + L * 10)
		table.insert(way, from)
		local inLeg = forwardLeg(way)
		inLeg.lot = true
		return {
			forwardLeg(pts),
			inLeg,
			{ pts = smooth(turn), reverse = false, speed = fleet.U_SPEED, accel = fleet.U_ACCEL, lot = true },
			{
				pts = smooth({ p + L * (D + 5), p + L * 14, p }),
				reverse = true,
				speed = PARK_SPEED,
				accel = PARK_ACCEL,
				lot = true,
			},
		}
	end
	local out = map and map.PoliceIn
	local to = pivot.Position + pivot.LookVector * 400
	if typeof(out) == "CFrame" then
		local look = flatUnit(out.LookVector)
		to = out.Position - Vector3.new(-look.Z, 0, look.X) * fleet.LANE -- (out on its own side of the road)
	end
	return { forwardLeg(roadRoute(pivot.Position, to, flatUnit(pivot.LookVector))) }
end

local function unseen(pos: Vector3): boolean
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and (r.Position - pos).Magnitude < SWAP_UNSEEN then
			return false
		end
	end
	return true
end

-- The vehicle's car in its kind's body (a bay's cruiser becomes the SUV once one's needed).
local function swapModel(v: Vehicle)
	local old = v.model
	local cf = if old then old:GetPivot() elseif v.bay then parkCF(v.bay) else CFrame.new()
	local m = Police.vehicle(v.kind or "Cruiser")
	m:SetAttribute("PoliceVehicle", v.id)
	m:SetAttribute("CarHP", nil) -- (whole: client CarHealth has no bar over it till carHurt says)
	m:PivotTo(cf)
	Police.setCollide(m, true)
	m.Parent = if old and old.Parent then old.Parent else peopleFolder()
	if old then
		old:Destroy()
	end
	v.model = m
	v.hp = nil -- (another car: its own hp)
end

local function crewAlive(v: Vehicle): number
	local n = 0
	for _, m in v.crew do
		if not m.dead then
			n += 1
		end
	end
	return n
end

local function makeCrew(kind: string): { Member }
	local c = CREW[kind] or CREW.Cruiser
	local looks = Police.looks(c.kind)
	local spec = SPECS[c.kind]
	local out = {}
	for _ = 1, c.n do
		table.insert(out, { look = looks[rng:NextInteger(1, #looks)], hp = spec.hp, dead = false })
	end
	return out
end

-- The pool's next car out: the same car again if one's home (a strong unit's SUV first once an
-- officer's died), else a fresh one, else (strong) a cruiser that's home.
local function pickVehicle(strong: boolean): Vehicle?
	local reuse, fresh, fallback = nil, nil, nil
	for _, v in pool do
		if v.state == "Parked" or v.state == "Away" then
			if crewAlive(v) > 0 then
				if strong and v.kind == "SUV" then
					return v
				elseif strong then
					fallback = fallback or v
				else
					reuse = reuse or v
				end
			end
		elseif v.state == "Unused" then
			fresh = fresh or v
		end
	end
	if strong then
		return fresh or fallback
	end
	return reuse or fresh
end

local function ensurePool()
	if #pool > 0 then
		return
	end
	for i = 1, POOL do
		table.insert(pool, {
			id = i,
			kind = nil,
			state = "Unused",
			crew = {},
			bay = nil,
			model = nil,
			trips = 0,
			searched = false,
			stolen = false,
		})
	end
end

-- Radio chatter: a quiet burst of the dispatch radio from his shoulder (sound only).
local function chatter(part: BasePart?)
	if part then
		Net.Event:FireAllClients("CareerCops", "radio", part)
	end
end

-- Officers ---------------------------------------------------------------------------------------------

local function setState(o: Officer, s: string)
	o.state = s
	o.model:SetAttribute("CopState", s)
	o.waypoints = {}
	o.noPath = false
	o.progressAt = now()
	o.progressPos = o.root.Position
end

local function face(o: Officer, at: Vector3)
	local p = o.root.Position
	local to = Vector3.new(at.X, p.Y, at.Z)
	if (to - p).Magnitude > 0.3 then
		o.root.CFrame = CFrame.lookAt(p, to)
	end
end

local function stand(o: Officer)
	o.humanoid:Move(Vector3.zero)
	o.humanoid:MoveTo(o.root.Position)
end

local walkParams = RaycastParams.new()
walkParams.FilterType = Enum.RaycastFilterType.Exclude
walkParams.IgnoreWater = true

local function moveTo(o: Officer, goal: Vector3, speed: number, t: number)
	if Cops.Indoor.ON then
		-- (COPS_INDOORS: through doors, up stairs, round what's in his way. Career/CopsIndoor.)
		Cops.Indoor.moveTo(o, goal, speed, t)
		return
	end
	o.humanoid.WalkSpeed = speed
	local from = o.root.Position
	walkParams.FilterDescendantsInstances = bodies()
	if workspace:Raycast(from, goal - from, walkParams) == nil then
		o.waypoints = {}
		o.noPath = false
		o.humanoid:MoveTo(goal)
		return
	end
	if t >= o.nextPath or (o.goal and (o.goal - goal).Magnitude > 6) then
		o.nextPath = t + 0.6
		o.goal = goal
		local path = o.path
		task.spawn(function()
			local ok = pcall(function()
				path:ComputeAsync(from, goal)
			end)
			if ok and path.Status == Enum.PathStatus.Success then
				o.waypoints = path:GetWaypoints()
				o.wp = math.min(2, #o.waypoints)
				o.noPath = false
			else
				o.noPath = true
			end
		end)
	end
	local wp = o.waypoints[o.wp]
	if wp and flat(wp.Position - o.root.Position).Magnitude < 2 then
		o.wp += 1
		wp = o.waypoints[o.wp]
	end
	o.humanoid:MoveTo(if wp then wp.Position else goal)
end

-- (24 under a lamp or indoors, 30 with your light on, 16 in a dark yard, 11 crouched, 7 crouched in
-- the dark: never from down the street.)
local function sightRange(p: Player, at: Vector3): number
	local r = SIGHT
	local lit = p:GetAttribute("FlashlightOn") == true
		or p:GetAttribute("CarLights") == true
		or p:GetAttribute("CareerSpotlit") == true -- (POLICE_TIERS: in the helicopter's light. Career/Helicopter.)
	if lit then
		r *= LIT_SIGHT
	elseif p:GetAttribute("Crouching") then
		r *= 0.45
	end
	-- (A room with its light off: half as far, in place of the dark yard's share. Career/RoomLights,
	-- a field of Cops and not a local: this chunk is at Luau's limit of 200.)
	local RL = Cops.RoomLights
	if RL == nil then
		RL = sibling("RoomLights") or false
		Cops.RoomLights = RL
	end
	if not lit and RL and RL.darkFor(p, at) then
		r *= RL.DARK_ROOM_SIGHT
	elseif not lit and not houseAt(at) and not nearLamp(at) then
		r *= 0.65 -- (out in a dark yard)
	end
	return r
end
Cops.sightRange = sightRange -- (for `career lights sight`: how far an officer sees someone, as he'd work it out)

-- A life lost, back on their feet: unseen by the police for RESPAWN_GRACE (no cuffing them again
-- by the truck before they can move; twice live, two lives went that way).
local RESPAWN_GRACE = 20
-- The clean slate (an arrest, any life lost: `cleared` above), and what's theirs to answer for
-- after it. One table, not a local each: this file's top-level chunk sits at Luau's limit of 200
-- locals (tools/check/compile.luau), so new state and helpers go in here.
--   grace  now() till when the police don't see them (RESPAWN_GRACE from the death, and again
--          from the respawn); a fresh crime ends it
--   loud   now() they last fired something (a Gunshot, Flame or Explosion noise of their own)
--   at     now() their slate was last wiped · why: what last put the police on them again (debug)
local HANDS = 16 -- studs from them a hit starts, to be from their own hands (a muzzle, a swing, a bumper)
local LOUD_FRESH = 3 -- seconds after their last shot a hit somewhere else is still that shot's...
local LOUD_REACH = 200 -- ...within this of them (a bolt, a glob, a grenade: nothing of theirs flies farther)
local LOUD_LAG = 0.2 -- (a weapon's noise can come a beat after its hit: server/Gun, Career/Arms)
local OWN_NOISE = 90 -- studs from them a shot or a blast can be their own doing just now (a throw)
local REPORT_NEAR = 80 -- studs from a call's house or spot they must be for it to name them again
local slate: any = { grace = {}, loud = {}, at = {}, why = {} }

local function sees(o: Officer, p: Player): (boolean, Vector3?)
	local r = rootOf(p)
	if not r or p:GetAttribute("Hidden") or p:GetAttribute("InCutscene") or p:GetAttribute("Status") ~= "Alive" then
		return false, nil
	end
	if (slate.grace[p] or 0) > now() then
		return false, nil
	end
	local eye = (o.head or o.root).Position
	local off = r.Position - eye
	local d = off.Magnitude
	local range = sightRange(p, r.Position)
	if o.state == "Pursue" or o.state == "Hunt" then
		range = math.min(range, CHASE_SIGHT)
	end
	if o.tac then
		range = Cops.Tiers.sight(o, p, range) -- (POLICE_TIERS: his tier's eyes. Career/CopTiers.)
	end
	if d > range then
		return false, nil
	end
	if d > CLOSE then
		local look = flat(o.root.CFrame.LookVector)
		local to = flat(off)
		if look.Magnitude > 0.01 and to.Magnitude > 0.01 and look.Unit:Dot(to.Unit) < FOV then
			return false, nil
		end
	end
	-- (In a car: through the car, at the body in the seat.)
	local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
	local aim = if head then head.Position else r.Position
	if not lineClear(eye, aim) then
		return false, nil
	end
	return true, r.Position
end

-- Whether he'd go after `p` seen at `at`: anyone, on a call; the station's, only the wanted,
-- someone inside the station, or (its alarm up) anyone on its grounds.
-- At it again: the police are after them as before.
local function crime(p: Player?, why: string?)
	if typeof(p) == "Instance" and p:IsA("Player") then
		if cleared[p] then
			local what = why or tostring(debug.info(2, "n"))
			slate.why[p] = what -- (career police says it)
			if RunService:IsStudio() then
				print("[Cops] at it again (" .. what .. "): the police are after them again")
			end
		end
		cleared[p] = nil
		slate.grace[p] = nil -- (the grace is for walking away)
	end
end

-- Whose a hit on the police (an officer, a police car) is to answer for, if anyone's. Never
-- someone arrested or dead since: what they left burning is no fresh crime. And once they've
-- served their time (`cleared`), only what came from their own hands (HANDS) or from a shot of
-- theirs just now (LOUD_FRESH, LOUD_REACH): an old fire of theirs an officer walks into, or a car
-- it cooks, isn't theirs to answer for twice, and tells the police nothing of where they are
-- now. The second result: who it may yet prove to be (the shot's noise a beat behind its hit).
function slate.culprit(by: Player?, from: Vector3?): (Player?, Player?)
	if typeof(by) ~= "Instance" or not by:IsA("Player") or not by.Parent or not isAlive(by) then
		return nil, nil
	end
	if not cleared[by] then
		return by, nil
	end
	local r = rootOf(by)
	local d = if r and from then (r.Position - from).Magnitude else math.huge
	if d <= HANDS or (d <= LOUD_REACH and now() - (slate.loud[by] or -math.huge) <= LOUD_FRESH) then
		return by, nil
	end
	return nil, by
end

-- `fn(who)` when a hit is theirs to answer for (slate.culprit): now, or LOUD_LAG on if the noise
-- of the shot that did it has come by then.
function slate.answer(by: Player?, from: Vector3?, fn: (Player) -> ())
	local who, maybe = slate.culprit(by, from)
	if who then
		fn(who)
	elseif maybe then
		local t0, night = now(), token
		task.delay(LOUD_LAG, function()
			if token == night and isAlive(maybe) and (slate.loud[maybe] or -math.huge) >= t0 - 0.05 then
				fn(maybe)
			end
		end)
	end
end

-- A shot, a flame or a blast of `source`'s at `pos` (the Noise bus, Cops.alert): theirs if they're
-- on their feet and, once they've served their time, near enough to have just made it (OWN_NOISE:
-- a car their old fire cooked going up across town is not). Noted (slate.loud) when it is.
function slate.fired(pos: Vector3, source: Player?): Player?
	if typeof(source) ~= "Instance" or not source:IsA("Player") or not source.Parent or not isAlive(source) then
		return nil
	end
	if cleared[source] then
		local r = rootOf(source)
		if not r or (r.Position - pos).Magnitude > OWN_NOISE then
			return nil
		end
	end
	slate.loud[source] = now()
	return source
end

-- Whether a report that names `who` at `at` (a resident's call, a guard's radio, a camera) is
-- theirs to answer for: on their feet and, once they've served their time, past the grace and
-- really there (within REPORT_NEAR of it, or in that `house`). A call still on the line from
-- before the arrest names nobody.
function slate.named(who: Player?, at: Vector3?, house: any?): boolean
	if typeof(who) ~= "Instance" or not who:IsA("Player") or not who.Parent or not isAlive(who) then
		return false
	end
	if not cleared[who] then
		return true
	end
	local r = rootOf(who)
	if not r or (slate.grace[who] or 0) > now() then
		return false
	end
	return (at ~= nil and flat(r.Position - at).Magnitude <= REPORT_NEAR)
		or (house ~= nil and houseAt(r.Position) == house)
end

-- The police have `who` already (arrested or dead, or just let go at the truck): a call about
-- them is old news.
function slate.gone(who: Player?): boolean
	return typeof(who) == "Instance"
		and who:IsA("Player")
		and (not who.Parent or not isAlive(who) or (slate.grace[who] or 0) > now())
end

-- Another survivor on their feet within `r` of `pos` (not `but`).
function slate.others(pos: Vector3?, but: Player?, r: number): boolean
	if not pos then
		return false
	end
	for _, p in survivors() do
		local root = if p ~= but then rootOf(p) else nil
		if root and flat(root.Position - pos).Magnitude <= r then
			return true
		end
	end
	return false
end

-- Going by: on the road or in a car out of doors, and at no crime (Residents' kit.passing: the
-- one witness rule, the same for everyone in town). False when Residents can't say.
function slate.passing(p: Player, at: Vector3): boolean
	local residents = sibling("Residents")
	local fn = residents and type(residents.kit) == "table" and residents.kit.passing
	if type(fn) ~= "function" then
		return false
	end
	local ok, yes = pcall(fn, p, at)
	return ok and yes == true
end

-- The station's lobby is the public's (2026-12-14, the owner: "also you should be able to go into
-- the police station without being attacked, only if you pass the lobby door and go deeper in do
-- they attack you, or if you get hostile"). Till then anyone an officer saw inside the station was
-- his, and the station's alarm with it. Now someone on its public floor (the house's `lobby`,
-- Neighborhood/PoliceStation's STATION_LOBBY_SAFE: the hall this side of the front desk, and the
-- doorstep before its glass) who's done nothing is a visitor: no officer minds them, the posted
-- ones or a crew out on a call, and no camera of the station's reports them (Cops.alarm, and
-- Cameras asks Cops.visiting). Past the desk's line (its gate, the staff door behind it) they're
-- inside the station as before. Who's no visitor, wherever they stand:
--   whoever the station's alarm went up on (slate.barred, till the police have had them: an arrest
--   or a life lost wipes it with the rest, `forget`): seen past the desk, a shot, a blast, glass,
--   an axe or a torch of theirs on the grounds (Cops.alert, the Noise bus), the evidence door
--   (watchStation), an officer hurt, a camera's report, and something taken in the lobby
--   (slate.lifted);
--   and whoever's at a crime as anyone in town would see it (Residents' kit.criminal, the
--   witnesses' one rule): they fired, broke something, cut or pried a lock or hit someone in the
--   last moments, they've something heavy in their arms, they're wanted (an officer hurt), or the
--   police are after them already (the HUD's wanted). A gun or a tool merely in their hand isn't
--   one (the lead, 2026-12-13: everyone goes armed at night).
-- The alarm being up is no bar by itself: it's whoever raised it they're after, and a crewmate
-- stood quietly in the lobby (or the same one back after their arrest) is a visitor still.
-- No `lobby` on the house: nobody's ever a visitor, and all of it is as it was.
slate.barred = {} -- [Player] = true: the station's alarm went up on them (alarm), no visitor now
function slate.inLobby(at: Vector3): boolean
	local st = station
	local l = st and st.lobby
	if not l then
		return false
	end
	local rel = l.cf:PointToObjectSpace(at)
	local h = l.size / 2
	return math.abs(rel.X) <= h.X and math.abs(rel.Z) <= h.Z and rel.Y >= -h.Y - 2 and rel.Y <= h.Y + 1
end

function slate.visiting(p: Player, at: Vector3): boolean
	if wanted[p] or slate.barred[p] or not slate.inLobby(at) then
		return false
	end
	local residents = sibling("Residents")
	local fn = residents and type(residents.kit) == "table" and residents.kit.criminal
	if type(fn) == "function" then
		local ok, why = pcall(fn, p)
		return ok and why == nil
	end
	-- (Residents can't say: what Cops knows of it itself.)
	return p:GetAttribute("CarryingHeavy") ~= true and (heat[p] or 0) <= serverNow()
end

-- Seen at it: in a house (not one's own: there are none) or carrying something heavy.
local function caughtAtIt(p: Player, at: Vector3): boolean
	return houseAt(at) ~= nil or p:GetAttribute("CarryingHeavy") == true
end

local function interested(o: Officer, p: Player, at: Vector3): boolean
	-- (POLICE_TIERS, HEAVY_NO_ARREST: someone who's down is nothing to tier 3 and up. They don't
	-- cuff, and nobody shoots the downed. Career/CopTiers.)
	if o.tac and p:GetAttribute("CareerDowned") and Cops.Tiers.noCuffs(o) then
		return false
	end
	-- (Someone going by on the road or in a car, at no crime, whom no call named and no car's out
	-- hunting: he lets them pass, whatever he's out for. The lead, 2026-12-13: "if you're on the
	-- road you shouldnt get the cops called on your if you're driving or walking or scootering
	-- by". Once he's after them they're wanted on the HUD, which is no longer going by.)
	-- (And a visitor in the station's lobby the same: slate.visiting.)
	local u = o.unit
	if not wanted[p] and not u.suspects[p] and u.hunting ~= p and (slate.passing(p, at) or slate.visiting(p, at)) then
		return false
	end
	if cleared[p] and not wanted[p] then
		if not caughtAtIt(p, at) then
			return false -- (they've done their time: nothing on them now)
		end
		crime(p, "caught at it: seen in a house, or carrying something heavy")
	end
	if not o.post or wanted[p] then
		return true
	end
	local st = station
	if not st then
		return false
	end
	if st.alarmed then
		return inLeash(st.leash, at)
	end
	return houseAt(at) == st.house
end

local function pursue(o: Officer, p: Player, at: Vector3, t: number)
	if o.state ~= "Pursue" then
		setState(o, "Pursue")
	end
	o.target = p
	o.lastSeenAt = t
	o.lastSeenPos = at
	o.sweep = nil
end

-- A cop has eyes on them: wanted for WANTED_TIME from now (CareerWantedUntil, kept to the half
-- second), and CareerSpottedAt when it's a fresh sighting (client Career/Heat: "Spotted by the
-- police.").
local function spotted(p: Player)
	local t = serverNow()
	local fresh = (heat[p] or 0) <= t or t - (seenAt[p] or -math.huge) > SPOT_GAP
	seenAt[p] = t
	heat[p] = t + WANTED_TIME
	if fresh then
		p:SetAttribute("CareerSpottedAt", t)
	end
	local was = p:GetAttribute("CareerWantedUntil")
	if typeof(was) ~= "number" or heat[p] - was >= 0.5 then
		p:SetAttribute("CareerWantedUntil", heat[p])
	end
end

-- Off the HUD's wanted (a life lost, the heist over): no "Lost them.", just gone.
local function clearHeat(p: Player)
	heat[p] = nil
	seenAt[p] = nil
	p:SetAttribute("CareerWantedUntil", nil)
	p:SetAttribute("CareerSpottedAt", nil)
end

-- The wanted seen or heard at `pos`: the strong units on the scene go there, on foot if they're
-- near enough, else they get back in and drive to it.
local function intel(p: Player, pos: Vector3, t: number)
	if not wanted[p] then
		return
	end
	known[p] = { pos = pos, t = t }
	for _, u in units do
		if not u.strong or u.state ~= "Scene" then
			continue
		end
		local near, chasing = false, false
		for _, o in u.officers do
			if canTask(o) then
				if o.state == "Pursue" then
					chasing = true
				end
				if flat(o.root.Position - pos).Magnitude < REDEPLOY then
					near = true
				end
			end
		end
		if near or chasing then
			for _, o in u.officers do
				if canTask(o) and o.state ~= "Pursue" and flat(o.root.Position - pos).Magnitude < REDEPLOY then
					o.target = p
					o.lastSeenPos = pos + o.spread
					if o.state ~= "Hunt" then
						setState(o, "Hunt")
					end
				end
			end
			u.searchUntil = math.max(u.searchUntil, t + 40)
		elseif u.redeploys < REDEPLOYS and not u.redeployTo then
			u.redeployTo = pos
			for _, o in u.officers do
				if canTask(o) and o.state ~= "Return" then
					setState(o, "Return")
				end
			end
		elseif u.redeployTo then
			u.redeployTo = pos
		end
	end
end

-- Radioed in: the rest of his unit comes to where he saw someone.
local function radio(o: Officer, p: Player, at: Vector3, t: number)
	for _, other in o.unit.officers do
		if other == o or not canTask(other) or other.state == "Pursue" then
			continue
		end
		if other.leash and not wanted[p] and not inLeash(other.leash, at) then
			continue
		end
		other.target = p
		other.lastSeenPos = at + other.spread
		other.lastSeenAt = t - LOSE * 0.5
		if other.state ~= "Hunt" then
			setState(other, "Hunt")
		end
	end
	if t >= o.nextRadio then
		o.nextRadio = t + 6
		chatter(o.head or o.root)
	end
	intel(p, at, t)
end

-- Player attr CareerCuffing while any officer has the cuffs on them: the monsters lose interest
-- (Career/Monsters, Creatures, Monster: "if a cop is arresting you, a monster can't attack you").
-- With nobody's cuffs on them their struggle (below) is over too. True while somebody's are.
local function syncCuffing(p: Player): boolean
	local on = false
	for _, o in officers do
		if o.cuff and o.cuff.player == p then
			on = true
			break
		end
	end
	if p.Parent then
		p:SetAttribute("CareerCuffing", if on then true else nil)
	end
	if not on then
		slate.tussle[p] = nil
	end
	return on
end

-- (Their screen is told once nobody has them: with another officer's cuffs still on, those and
-- the struggle go on.)
local function dropCuff(o: Officer)
	local cuff = o.cuff
	o.cuff = nil
	if cuff and not syncCuffing(cuff.player) and cuff.player.Parent then
		Net.Event:FireClient(cuff.player, "CareerCops", "cuff", nil)
	end
end

-- The struggle (2026-12-13, the owner's call: "when getting handcuffed, you should be able to spam
-- space to get away"). On someone on their feet the cuffs take CUFF_FIGHT seconds to close, not
-- CUFF_TIME, and that's the time there is to mash Space (A on a gamepad, the button on touch:
-- client Career/Cops) CUFF_MASH times. Do it and you've torn free: the cuffs are off, every officer
-- on his feet within CUFF_CROWD of you stands off balance for CUFF_SHOVE, and none gets the cuffs
-- on you again for CUFF_GRACE. Don't, and the arrest is the one it always was. Pulling away
-- (CUFF_BREAK) still breaks it off too.
--   It gets harder: CUFF_MASH_MORE presses more for each time you've torn free already this job,
--   and CUFF_MASH_CROWD more for each other officer on his feet within CUFF_CROWD of you as it
--   starts (CUFF_CROWD_MAX of them at most). With one officer that's 8, 10, 12, 14...: about 4, 5,
--   6, 7 presses a second once you've seen it and begun, and few hands keep up past the fourth.
--   Shot down (CareerDowned), or in something else's grip, there's nothing to fight with: the
--   cuffs close in CUFF_TIME, as they did.
--   The server counts ({ career = "Cuffs" }, one a press: Cops.onRequest), and no faster than
--   hands go: CUFF_PRESS_BURST presses, and CUFF_PRESS_RATE more a second since the grab. So a
--   macro is free no sooner than (presses - CUFF_PRESS_BURST) / CUFF_PRESS_RATE seconds in (half a
--   second the first time, a second the fourth), and past about thirty presses not at all: 32 is
--   what that lets through in CUFF_FIGHT. The count has no ceiling, so nobody tears free for ever.
-- In `slate` (see there: no locals left in this file), all three cleared with it at a heist's end:
--   tussle  their struggle while it's on: { need, presses, t0 (now() it started) }
--   breaks  how many times they've torn free this job
--   loose   now() till when no officer gets the cuffs on them (just torn free)
local CUFF_FIGHT = 2.5 -- seconds the cuffs take on someone who can fight them (CUFF_TIME: someone who can't)
local CUFF_MASH = 8 -- presses to tear free, the first time
local CUFF_MASH_MORE = 2 -- more for each time they've torn free already this job
local CUFF_MASH_CROWD = 2 -- more for each other officer close by...
local CUFF_CROWD = 8 -- ...within this many studs, on his feet (and those are thrown off their stride with him)
local CUFF_CROWD_MAX = 2 -- ...counting this many of them at most
local CUFF_PRESS_RATE = 12 -- presses a second the server counts (the fastest hands manage about that)...
local CUFF_PRESS_BURST = 2 -- ...and this many over, for presses the wire delivers bunched
local CUFF_SHOVE = 1.5 -- seconds an officer they tore free of stands there before he's after them again
local CUFF_GRACE = 2.5 -- seconds before any officer can start cuffing them again
slate.tussle, slate.breaks, slate.loose = {}, {}, {}

function slate.canFight(p: Player): boolean
	-- (POLICE_TASERS: tased, they're limp, with nothing to fight the cuffs with. Career/Taser.)
	return not p:GetAttribute("CareerDowned") and not p:GetAttribute("Grabbed") and not Cops.Tiers.Taser.limp(p)
end

-- Their struggle, while they've still something to fight with (shot down part-way, it's over: the
-- cuffs go on closing as they were).
function slate.fighting(p: Player): any
	local fight = slate.tussle[p]
	if fight and not slate.canFight(p) then
		slate.tussle[p] = nil
		return nil
	end
	return fight
end

-- An officer gets hold of them: his cuffs, and their struggle if they can fight and haven't one
-- going (a second officer's cuffs are the same struggle: one bar, whoever's closing them).
function slate.grab(o: Officer, p: Player, t: number): any
	local fight = slate.tussle[p]
	if not fight and slate.canFight(p) then
		local r = rootOf(p)
		local crowd = 0
		for _, other in officers do
			if
				other ~= o
				and r
				and canTask(other)
				and not Bystanders.isDown(other.model)
				and (other.root.Position - r.Position).Magnitude <= CUFF_CROWD
			then
				crowd += 1
			end
		end
		local need = CUFF_MASH
			+ CUFF_MASH_MORE * (slate.breaks[p] or 0)
			+ CUFF_MASH_CROWD * math.min(crowd, CUFF_CROWD_MAX)
		fight = { need = need, presses = 0, t0 = t }
		slate.tussle[p] = fight
	end
	local cuff = { player = p, t = 0, started = false, time = if fight then CUFF_FIGHT else CUFF_TIME }
	o.cuff = cuff
	p:SetAttribute("CareerCuffing", true)
	return cuff
end

-- The bar's full: every officer's cuffs are off them, and those officers and any other on his feet
-- within CUFF_CROWD stand where they are for CUFF_SHOVE (holdUntil: no chasing, no shooting, no
-- cuffs). Nobody's hurt and nobody's wanted for it.
function slate.breakFree(p: Player)
	local t = now()
	local r = rootOf(p)
	slate.tussle[p] = nil
	slate.breaks[p] = (slate.breaks[p] or 0) + 1
	slate.loose[p] = t + CUFF_GRACE
	for _, o in officers do
		local had = o.cuff ~= nil and o.cuff.player == p
		if had then
			o.cuff = nil
		end
		local near = r ~= nil and (o.root.Position - r.Position).Magnitude <= CUFF_CROWD
		if (had or near) and canTask(o) and not Bystanders.isDown(o.model) then
			o.holdUntil = math.max(o.holdUntil, t + CUFF_SHOVE)
			stand(o)
		end
	end
	syncCuffing(p)
	if p.Parent then
		Net.Event:FireClient(p, "CareerCops", "cuff", nil)
		Net.Event:FireClient(p, "Notify", "You tore free. Run.", QUIET)
		Net.Event:FireAllClients("Feed", p.DisplayName .. " broke free of the cuffs.")
	end
	if r then
		Net.Event:FireAllClients("Sfx", "PropBump", r.Position, { Volume = 0.6, PlaybackSpeed = 0.8 })
	end
end

-- Out of a car that stands still (2026-12-14, the owner: "also when im in the car, if im at 0mph,
-- police should be able to grab and pull me out of the car, they only cant if its in movement").
-- Till then a seat was safe from the cuffs for good: he walked up, stood at the door and waited
-- (and shot, if you were wanted). Now, once the car you sit in has stood still for PULL_AFTER
-- (under PULL_STILL studs/s: the speedo's 0; a hard brake or a nudge on a wall is over sooner), the
-- officer who's after you, sees you and has reached the car (within PULL_REACH of you, or PULL_AT
-- of its body: a bumper's as good as a door) with nothing else between has you out: out of the
-- seat (FreeCar's eject) and on your feet by the car on his side (slate.pullSpot), his cuffs on
-- you from that moment, the struggle and all (slate.grab). The car stays as it was, the engine as
-- you left it. One that's moving is as safe as it ever was, at any speed from PULL_STILL up, and
-- so is a seat that's no FreeCar's (a stool). A passenger the same as the driver: whoever he's
-- after.
--   With his cuffs already on you, a seat doesn't shake him off till the car's really rolling
--   (PULL_HELD): get back in and he has you out again at once, the cuffs still closing. (Else the
--   door you were pulled from, an arm's length off, undid every pull.)
-- Guards never cuff anyone, in a car or out (Career/Guards: they shoot, at the seated too, and
-- radio it in), so the rule is the police's alone.
-- `false`: never out of a car, as it was (slate.pull says no, and nothing else reads these).
local PULL_FROM_STILL_CAR = true
local PULL_STILL = 1 -- studs/s (0.76 mph): under this the car's standing still
local PULL_AFTER = 1 -- seconds it has to have stood still (the Heartbeat keeps count: slate.stood)
local PULL_REACH = 7 -- studs from them: where he stops for someone in a car, the door in reach
local PULL_AT = 2.5 -- ...or this near the car's body (its bounding box), whichever end of it he came to
local PULL_NEAR = 16 -- (studs from them he has to be for any of it to be looked at)
local PULL_HELD = 9 -- studs/s: his cuffs on them already, under this a seat's no way out (FreeCar's Standing)
local PULL_STAND = 2.4 -- studs from him they're stood (inside CUFF_REACH)
local PULL_HOLD = 0.5 -- seconds their body is the server's once they're out (see slate.pull)
slate.still = {} -- [Player] = { car, t0 }: the FreeCar they sit in and now() it came to rest

-- How long the car they sit in has stood still (0: it's moving, or they're in no FreeCar), and the
-- car. Asked every tick for everyone (the Heartbeat), so the count is the car's, whoever's looking.
function slate.stood(p: Player, t: number): (number, any)
	local F = if seated(p) then freeCar() else nil
	local car = if F and typeof(F.carOf) == "function" then F.carOf(p) else nil
	if not car or car.speed() >= PULL_STILL then
		slate.still[p] = nil
		return 0, car
	end
	local rec = slate.still[p]
	if not rec or rec.car ~= car then
		rec = { car = car, t0 = t }
		slate.still[p] = rec
	end
	return t - rec.t0, car
end

-- Where someone he pulls out of `car` is stood: PULL_STAND from him, toward the car first (by the
-- door) and then round him either way, on ground level with his own, clear of the car's body, of
-- anything solid and of other cars, and with nothing between him and it. Nil: no room by him.
function slate.pullSpot(o: Officer, car: any): CFrame?
	local model = car.Model
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		return nil
	end
	local F = freeCar()
	local from = o.root.Position
	local box, size = model:GetBoundingBox()
	local to = flat(box.Position - from)
	local base = if to.Magnitude > 0.1 then math.atan2(to.Z, to.X) else 0
	-- (People are no wall: the car's own body is the box below. The police's cars count.)
	local skip: { Instance } = { model }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(skip, pl.Character)
		end
	end
	for m in officers do
		table.insert(skip, m)
	end
	local room = OverlapParams.new()
	room.FilterType = Enum.RaycastFilterType.Exclude
	room.FilterDescendantsInstances = skip
	walkParams.FilterDescendantsInstances = skip
	for _, turn in { 0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, math.pi } do
		local a = base + turn
		local at = from + Vector3.new(math.cos(a), 0, math.sin(a)) * PULL_STAND
		local g = ground(at)
		local rel = box:PointToObjectSpace(Vector3.new(g.X, box.Position.Y, g.Z))
		if
			math.abs(g.Y - (from.Y - 3)) > 2.5 -- (a ledge, a roof, the car's own)
			or (math.abs(rel.X) < size.X / 2 + 0.8 and math.abs(rel.Z) < size.Z / 2 + 0.8)
		then
			continue
		end
		local chest = g + Vector3.new(0, 3.1, 0)
		if workspace:Raycast(from, chest - from, walkParams) then
			continue -- (a wall, a fence, a window between him and it)
		end
		local solid = false
		for _, part in
			workspace:GetPartBoundsInBox(CFrame.new(g + Vector3.new(0, 3.3, 0)), Vector3.new(2.2, 4.4, 2.2), room)
		do
			-- (A car whose engine's running has no solid part to it, FreeCar moves it by hand: its
			-- body's no place to stand all the same.)
			if part.CanCollide or (F and typeof(F.carAt) == "function" and F.carAt(part) ~= nil) then
				solid = true
				break
			end
		end
		if not solid then
			return CFrame.lookAt(chest, Vector3.new(from.X, chest.Y, from.Z))
		end
	end
	return nil
end

-- He has them out: true once they're out of the seat. `d`: how far he is from them (flat). `held`:
-- his cuffs are on them already (no waiting, and up to PULL_HELD). Out by him where there's room
-- (slate.pullSpot), else by their own door as anyone gets out (FreeCar's own spot: he's after them
-- on foot from there).
function slate.pull(o: Officer, p: Player, t: number, d: number, held: boolean): boolean
	if
		not PULL_FROM_STILL_CAR
		or d >= PULL_NEAR
		or p:GetAttribute("Grabbed")
		or (not held and t < (slate.loose[p] or 0))
	then
		return false
	end
	local still, car = slate.stood(p, t)
	if
		not car
		or (if held then car.speed() >= PULL_HELD else still < PULL_AFTER)
		or (typeof(car.isSinking) == "function" and car.isSinking())
	then
		return false
	end
	-- (He has to have reached it, and the door has to be his to open: nothing solid between him
	-- and them but the car itself.)
	local r = rootOf(p)
	local model = car.Model
	if not r or typeof(model) ~= "Instance" or not model:IsA("Model") then
		return false
	end
	if d >= PULL_REACH then
		local box, size = model:GetBoundingBox()
		local rel = box:PointToObjectSpace(o.root.Position)
		local dx = math.max(math.abs(rel.X) - size.X / 2, 0)
		local dz = math.max(math.abs(rel.Z) - size.Z / 2, 0)
		if dx * dx + dz * dz > PULL_AT * PULL_AT then
			return false
		end
	end
	local skip = table.clone(bodies())
	table.insert(skip, model)
	walkParams.FilterDescendantsInstances = skip
	if workspace:Raycast(o.root.Position, r.Position - o.root.Position, walkParams) then
		return false
	end
	local spot = slate.pullSpot(o, car)
	if not pcall(car.eject, p, spot) or car.seatOf(p) ~= nil then
		return false
	end
	slate.still[p] = nil
	-- (FreeCar hands the body back to its player in the frame it moves it, and a client that hasn't
	-- heard of the move yet has it back in the seat a moment later: seen live with a car whose
	-- engine's running, 2026-12-14, an ordinary E out of one too. So for PULL_HOLD the body's the
	-- server's, stood where it was put; then it's theirs again, put back there if it strayed.)
	local c = p.Character
	if c and not r.Anchored then
		local at = c:GetPivot()
		local night = token
		pcall(r.SetNetworkOwner, r, nil)
		task.delay(PULL_HOLD, function()
			if token ~= night or p.Character ~= c or not r.Parent or r.Anchored or seated(p) then
				return -- (arrested, gone, or in a seat again since)
			end
			if (r.Position - at.Position).Magnitude > 3 and isAlive(p) then
				c:PivotTo(at)
				r.AssemblyLinearVelocity = Vector3.zero
			end
			pcall(r.SetNetworkOwner, r, p)
		end)
	end
	if not held and p.Parent then
		Net.Event:FireClient(p, "Notify", "Pulled out of the car.", QUIET)
	end
	return true
end

-- { career = "Cuffs" }: one press against the cuffs (client Career/Cops, while its bar is up).
-- Counted while they're struggling and no faster than CUFF_PRESS_RATE allows; the press that
-- fills the bar tears them free there and then.
function Cops.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "Cuffs" then
		return nil
	end
	local fight = slate.fighting(player)
	if fight and fight.presses + 1 <= CUFF_PRESS_BURST + (now() - fight.t0) * CUFF_PRESS_RATE then
		fight.presses += 1
		if fight.presses >= fight.need then
			slate.breakFree(player)
		end
	end
	return true
end

-- Anyone else this unit's still after (a live suspect, or cuffs on somebody else)?
local function busyWithOther(u: Unit, player: Player): boolean
	for _, o in u.officers do
		if o.state == "Dead" then
			continue
		end
		if o.cuff and o.cuff.player ~= player then
			return true
		end
		local p = o.target
		if p and p ~= player and p.Parent and isAlive(p) then
			return true
		end
	end
	return false
end

-- The one they were after is done for (arrested, shot down, caught by something, back at the
-- truck): nobody else to chase, so it's back to the car and away, no hanging round the scene.
local function wrapUp(u: Unit)
	if (u :: any).block and (u :: any).block.posted then
		return -- (LOCKDOWN: a posted roadblock has nobody to give up)
	end
	u.redeployTo = nil
	u.hunting = nil
	u.searchUntil = 0
	for _, o in u.officers do
		if o.state ~= "Dead" and o.state ~= "In" and o.state ~= "Return" then
			dropCuff(o)
			o.target = nil
			setState(o, "Return")
		end
	end
end

-- The HUD's wanted ran out: nobody's after them any more. A last look round, then back to the
-- search (or home, or the post); no driving to where they were last seen either.
local function lostThem(p: Player)
	local t = now()
	for _, o in officers do
		if o.target == p and o.state ~= "Dead" and o.state ~= "In" then
			o.target = nil
			o.sweep = nil
			if o.state == "Pursue" or o.state == "Hunt" then
				dropCuff(o)
				o.lastSeenPos = nil
				setState(o, "Look")
				o.lookUntil = t + 2
			end
		end
	end
	known[p] = nil
	for _, u in units do
		if u.hunting == p then
			u.hunting = nil
			u.redeployTo = nil
		end
	end
end

-- (Every tick: whose wanted has run out. CareerWantedUntil stays, in the past: the client's "Lost them.")
local function coolOff()
	local t = serverNow()
	for p, untilT in heat do
		if untilT <= t then
			heat[p] = nil
			if p.Parent then
				lostThem(p)
			end
		end
	end
end

-- The station's alarm: every posted officer to `pos` (within the grounds), and a car called out.
local function alarm(pos: Vector3, who: Player?)
	local st = station
	if not st then
		return
	end
	local by = if who and isAlive(who) then who else nil -- (nobody arrested or dead since)
	if by then
		slate.barred[by] = true -- (no visitor in its lobby from here: slate.visiting)
	end
	local first = not st.alarmed
	st.alarmed = true
	for _, o in st.unit.officers do
		if canTask(o) and o.state ~= "Pursue" then
			o.target = by
			o.lastSeenPos = clampLeash(st.leash, pos + o.spread * 0.5)
			if o.state ~= "Hunt" then
				setState(o, "Hunt")
			end
		end
	end
	if first then
		local o = st.unit.officers[1]
		if o and canTask(o) then
			chatter(o.head or o.root)
		end
		if not st.called then
			st.called = true
			local night = token
			task.delay(6, function()
				if token == night and station == st then
					-- (For whoever set it off: caught or dead by then and nobody else about, no car;
					-- caught while it's on its way, it's called off: letGo.)
					Cops.dispatch(st.house, "alarm", by)
				end
			end)
		end
	end
end

-- Something taken in the station's lobby (2026-12-14, the owner: "also for the police station, if
-- i steal inside the lobby they should get aggro"): Loot's onTaken, for whatever lay on the
-- public floor inside (or was reached from it) and went into a bag or into someone's arms. The
-- station's alarm, there and then, on whoever took it: every posted officer turns to the spot,
-- whoever sees them is after them, they're no visitor any more (slate.barred) and a car's called
-- out (alarm). Past the desk a theft's as it was (being there is already theirs to answer for).
function slate.lifted(p: Player, at: Vector3)
	local st = station
	local r = rootOf(p)
	if not st or not st.lobby or not r or not isAlive(p) or typeof(at) ~= "Vector3" then
		return
	end
	if houseAt(at) ~= st.house or not (slate.inLobby(at) or slate.inLobby(r.Position)) then
		return
	end
	crime(p, "took something in the station's lobby")
	alarm(at, p)
end

-- Down for good: the body stays, the crew's one short, and the next car out is the strong kind.
local function died(o: Officer, by: Player?, from: Vector3?, impulse: Vector3?)
	if o.state == "Dead" then
		return
	end
	dropCuff(o)
	setState(o, "Dead")
	o.hp = 0
	if o.member then
		o.member.dead = true
		o.member.hp = 0
	end
	if o.model.Parent and not Bystanders.isDead(o.model) then
		Bystanders.kill(o.model, from or o.root.Position, by, impulse)
	end
	killed += 1
	if Cops.Tiers.ON then
		Cops.Tiers.fallen(o) -- (the night's dead, by tier)
	end
	local where = o.root.Position
	-- (Whoever's to answer for it, slate.culprit: not someone arrested since, for a fire they left.)
	slate.answer(by, from or where, function(who: Player)
		wanted[who] = true
		crime(who, "killed an officer")
		Cops.Intercept.killed(who) -- (POLICE_INTERCEPT: a car that sees them soon stops for them)
		Net.Event:FireAllClients("Feed", who.DisplayName .. " killed a police officer.")
	end)
	-- (An officer down: backup's on its way, for whoever did it. Whoever it proved to be, too: the
	-- shot's noise a beat behind its hit, slate.answer above. A call that names them is called off
	-- when they're caught, letGo; one that names nobody would come on for a dead man.)
	local night = token
	local house = o.unit.house
	local suspect, maybe = slate.culprit(by, from or where)
	task.delay(4, function()
		if token == night then
			Cops.dispatch(house or where, "backup", suspect or (if maybe and wanted[maybe] then maybe else nil))
		end
	end)
end

-- A hit: HP off, whoever did it is wanted, and his unit comes after them.
local function hurt(o: Officer, dmg: number, by: Player?, from: Vector3, impulse: Vector3?, cause: string)
	if o.state == "Dead" or not o.model.Parent then
		return
	end
	local t = now()
	o.lastHurt = t
	-- (POLICE_TIERS: a plated officer's plate takes a round for what its gun does, and a blast for
	-- so much, not all he has; and a hit doesn't stop him. Career/CopTiers.)
	local plated = o.tac ~= nil and o.tac.armor == true
	if plated then
		dmg = Cops.Tiers.armor(o, dmg, by, cause)
	end
	o.hp -= dmg
	if o.member then
		o.member.hp = math.max(0, o.hp)
	end
	HpBar.set(o.model, o.hp, o.spec.hp) -- (the bar over him: client HealthBars)
	local u = o.unit
	u.searchUntil = math.max(u.searchUntil, t + 30)
	-- (Whoever's to answer for it, slate.culprit: an old fire of someone arrested since hurts him
	-- all the same, but puts nobody on the wanted list and tells him nothing of where they are.)
	slate.answer(by, from, function(who: Player)
		wanted[who] = true
		crime(who, "hurt an officer")
		spotted(who) -- (he knows who did it)
		if o.state == "Dead" or not o.model.Parent then
			return -- (the word came a beat late: died has the rest)
		end
		local tb = now()
		local r = rootOf(who)
		local at = if r then r.Position else from
		if o.state ~= "In" then
			pursue(o, who, at, tb)
		end
		radio(o, who, at, tb)
		if o.post then
			alarm(at, who)
		end
		if Cops.Answer.ON then
			Cops.Answer.officer(o, who, at) -- (COPS_ANSWER_ATTACKS: the others about, whoever's unit they are)
		end
	end)
	if o.hp <= 0 then
		-- (POLICE_TIERS: an elite officer's second life: down a moment, not dead. Career/CopTiers.)
		if plated and Cops.Tiers.revive(o, by, from, impulse) then
			return
		end
		died(o, by, from, impulse)
	elseif (cause == "Gun" or cause == "Flame") and not plated then
		o.holdUntil = t + 0.35 -- (the hit stops him a moment)
		Net.Event:FireAllClients("Sfx", "PropBump", o.root.Position, { Volume = 0.5, PlaybackSpeed = 0.7 })
	end
end

-- What hit him, by the attacker's hands (or seat): the bat, the axe, a grenade's pack, the
-- flamethrower, or a car.
local function causeOf(by: Player?, fallback: string): string
	if not by then
		return if fallback == "Bat" then "Hit" else fallback -- (a knock from nobody's hands)
	end
	if seated(by) then
		return "Car"
	end
	local id, read = "", false
	if Game and Game.Items and Game.Items.equipped then
		local ok, e = pcall(Game.Items.equipped, by)
		id, read = if ok then string.lower(tostring(e)) else "", ok
	end
	if string.find(id, "axe", 1, true) then
		return "Axe"
	elseif string.find(id, "grenade", 1, true) then
		return "Blast"
	elseif string.find(id, "flame", 1, true) then
		return "Flame"
	end
	local b = lastBlast
	if fallback == "Bat" and b and now() - b.t < 0.6 then
		return "Blast" -- (knocked flat by a blast just now)
	end
	if fallback == "Bat" and read and id ~= "bat" then
		return "Hit" -- (no bat in their hands: something thrown, a shove)
	end
	return fallback
end

local function runOver(by: Player): number
	local speed = 15
	local car = Game and Game.FreeCar and Game.FreeCar.carOf(by)
	if car then
		local ok, s = pcall(car.speed)
		if ok and typeof(s) == "number" then
			speed = s
		end
	end
	return math.max(1, math.floor(speed / RUNOVER_PER))
end

-- The nitrogen on (Shared.Nights.Career's CareerTonicUntil).
local function tonicOn(p: Player): boolean
	local untilT = p:GetAttribute("CareerTonicUntil")
	return typeof(untilT) == "number" and untilT > serverNow()
end

-- Items' tonic bat on an officer: it puts people down for good with Bystanders.kill, from the
-- swinger's own spot. Cops.init has that kill taken as a blow (a bonk: TONIC_BAT off in onBonk).
local function tonicBlow(model: Model, from: any, by: any): boolean
	local o = officers[model]
	if not o or o.state == "Dead" or typeof(by) ~= "Instance" or not by:IsA("Player") or seated(by) then
		return false
	end
	local r = rootOf(by)
	if not r or typeof(from) ~= "Vector3" or (r.Position - from).Magnitude > 3 then
		return false -- (a round, a blast, a car: from somewhere else)
	end
	local equipped = Game and Game.Items and Game.Items.equipped
	if typeof(equipped) ~= "function" then
		return false
	end
	local ok, e = pcall(equipped, by)
	return ok and e == "Bat"
end

-- (Only without Career/Wounds: plain damage.)
local function survivorHit(player: Player, from: Vector3, damage: number)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 or player:GetAttribute("Hidden") or player:GetAttribute("InCutscene") then
		return
	end
	if Game and Game.Dodge and Game.Dodge.refuse(player, "Round") then
		return -- (mid dodge roll, server/Dodge)
	end
	if h.Health <= damage then
		Net.Event:FireClient(player, "Card", "SHOT", "The police opened fire.", 3)
		Net.Event:FireAllClients("Feed", player.DisplayName .. " was shot by the police.")
		player:SetAttribute("DeathCause", "Shot by the police")
	end
	Net.Event:FireClient(player, "Bitten", from, damage)
	h:TakeDamage(damage) -- (seated too: the body in the car takes it)
end

-- His gun up and aimed at `at` (Career/Armed), and where the round starts: its muzzle, or in
-- front of his face when the muzzle's through a wall from his eyes (he's up against one).
local function muzzle(o: Officer, at: Vector3): Vector3
	Armed.aim(o.model, true, at)
	local eye = (o.head or o.root).Position
	local tip = Armed.muzzle(o.model)
	if tip and lineClear(eye, tip) then
		return tip
	end
	return eye + o.root.CFrame.LookVector * 0.8
end

local function fire(o: Officer, target: Player)
	local r = rootOf(target)
	if not r or o.state == "Dead" or not o.model.Parent or target:GetAttribute("CareerDowned") then
		return
	end
	local spec = o.spec
	local torso = target.Character and target.Character:FindFirstChild("UpperTorso") :: BasePart?
	local aim = if torso then torso.Position else r.Position + Vector3.new(0, 1, 0)
	local from = muzzle(o, aim)
	local dist = (aim - from).Magnitude
	-- (Wounds' chance: about 0.3 a round, more up close, less far off or at a sprint; none off for
	-- a car. The sightline is ours: the car itself doesn't stop it.)
	-- (spec.share: a burst's rounds each roll a share of it, Career/CopTiers.)
	-- (POLICE_NO_SELF_HARM: the police's own smoke doesn't spoil their aim. Career/CopTiers.)
	local ownSmoke = Cops.Tiers.ON and Cops.Tiers.ownSmoke()
	local p = (if Wounds then Wounds.hitChance(from, target, spec.shooter, ownSmoke) else 0.3) * (spec.share or 1)
	if Cops.Tiers.ON then
		-- (Career/Squads' PAIRS, 2026-12-15: a response is two vehicles, and with more officers on
		-- someone than one vehicle carries each round's chance is shared among them: about one
		-- vehicle's worth lands, however many are firing.)
		p *= Cops.Tiers.Squads.crowd(target)
	end
	local hit = lineClear(from, aim) and rng:NextNumber() < p
	local to = aim
	if not hit then
		-- (A miss goes past: somewhere near them, into whatever's behind.)
		local spread = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.4, 1), rng:NextNumber(-1, 1))
			* (2 + dist * 0.06)
		local dir = (aim + spread - from).Unit
		sightParams.FilterDescendantsInstances = bodies()
		local ray = workspace:Raycast(from, dir * spec.range * 1.3, sightParams)
		to = if ray then ray.Position else from + dir * spec.range * 1.3
	end
	Net.Event:FireAllClients("CareerCops", "shot", from, to, hit, spec.sound or spec.gun)
	-- (POLICE_TIERS: a volley is one noise, its first round's, not fourteen.)
	if Game and Game.Noise and not (o.tac and o.tac.mute) then
		Game.Noise.emit(from, 220, "Gunshot", nil)
	end
	if Cops.Tiers.ON then
		-- (Counted for career tierstats; no second round inside HIT_GRACE; career dry: not felt.)
		hit = Cops.Tiers.tally(o, hit, target)
	end
	if hit then
		local ok, err = false, "no Wounds"
		if Wounds then
			ok, err = pcall(Wounds.shot, target, from, "Shot by the police")
			if not ok then
				warn("[Cops] Wounds.shot: " .. tostring(err))
			elseif Cops.Tiers.ON then
				-- (POLICE_TIERS: a laser gun's bolt adds its own to the round it is. Career/Lasers.)
				Cops.Tiers.landed(o, target, err)
			end
		end
		if not ok then
			survivorHit(target, from, spec.damage)
		end
	end
end

-- Arrested: cuffed, put in the back of the car and gone (a life, as any catch).
local function arrest(o: Officer, player: Player)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = rootOf(player)
	if not c or not h or h.Health <= 0 or not r then
		return
	end
	-- (Career/Jail, 2026-12-18, the owner: "if your character gets arrested, they dont lost their
	-- life just yet, they end up in the prison". With a prison in town Jail.take puts them in a
	-- cell and that's the arrest done. Its switch is Shared.Prison.ARREST_TO_PRISON: false, no
	-- prison or no Jail part, take says no and everything below is as it always was.)
	local jail = script.Parent:FindFirstChild("Jail")
	if jail and jail:IsA("ModuleScript") then
		local ok, J = pcall(require, jail)
		if ok and type(J) == "table" and type(J.take) == "function" then
			local fine, took = pcall(J.take, player)
			if fine and took == true then
				return
			end
		end
	end
	local lives = player:GetAttribute("Lives") or 1
	Net.Event:FireClient(player, "CareerCops", "arrest")
	Net.Event:FireClient(
		player,
		"Card",
		"ARRESTED",
		if lives > 1
			then "They let you go at the station. Somebody's waiting at the truck."
			else "The cuffs click shut. The night goes on without you.",
		3
	)
	Net.Event:FireAllClients("Feed", player.DisplayName .. " was arrested.")
	Net.Event:FireAllClients("Sfx", "CareerCuff", r.Position, { Volume = 0.9, PlaybackSpeed = 1.1 })
	player:SetAttribute("DeathCause", "Arrested")
	-- (The bag: C's Storage drops it where they were taken, if it's there. Shared.Economy's
	-- DOWN_KEEPS_BAG, 2026-12-15: an arrest is a fall like any other, and the bag stays on them.)
	local storage = script.Parent:FindFirstChild("Storage")
	local keeps = require(ReplicatedStorage.Shared.Economy).DOWN_KEEPS_BAG
	if storage and storage:IsA("ModuleScript") and not keeps then
		local ok, S = pcall(require, storage)
		if ok and type(S) == "table" and type(S.dropBag) == "function" then
			pcall(S.dropBag, player, r.CFrame)
		end
	end
	if Game and Game.Survivors and Game.Survivors.deathPositions then
		Game.Survivors.deathPositions[player] = r.Position
	end
	-- Into the back of the car, out of sight.
	local car = o.unit.car
	if car and car.Parent and (car:GetPivot().Position - r.Position).Magnitude < 90 then
		c:PivotTo(car:GetPivot() * CFrame.new(0, 3, 3))
	end
	r.Anchored = true
	for _, d in c:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.Transparency = 1
		end
	end
	h.Health = 0
	-- (2026-12-14, seen once: someone wounded isn't at full health, so the character's own
	-- regeneration is ticking, once a second; a tick in the frame after this lifted the 0 back to 1
	-- before the death was seen, and they were left in the back of the car: unseen, held fast,
	-- alive, the unit still after them and the job not moving on. Held at 0 till it's taken.)
	task.spawn(function()
		for _ = 1, 30 do
			task.wait()
			if not h.Parent or player.Character ~= c or player:GetAttribute("Status") ~= "Alive" then
				return
			end
			h.Health = 0
		end
	end)
end

-- Where they look round a house: the front, the yard all round it, in at the windows, and in a
-- room or two if there's a way in (the pathfinder decides as they go).
local function searchPoints(house: any): { Vector3 }
	local pts: { Vector3 } = {}
	local front = house.front and house.front.Position
	local model: Model? = house.model
	if model and model.Parent then
		local box, size = model:GetBoundingBox()
		local hx, hz = size.X / 2 + 7, size.Z / 2 + 7
		for _, off in
			{
				Vector3.new(hx, 0, 0),
				Vector3.new(-hx, 0, 0),
				Vector3.new(0, 0, hz),
				Vector3.new(0, 0, -hz),
				Vector3.new(hx, 0, hz),
				Vector3.new(-hx, 0, -hz),
				Vector3.new(hx, 0, -hz),
				Vector3.new(-hx, 0, hz),
			}
		do
			local w = box:PointToWorldSpace(off)
			table.insert(pts, ground(Vector3.new(w.X, box.Position.Y + size.Y / 2, w.Z)))
		end
		local windows = table.clone(house.windows or {})
		for i = #windows, 2, -1 do
			local j = rng:NextInteger(1, i)
			windows[i], windows[j] = windows[j], windows[i]
		end
		for i = 1, math.min(3, #windows) do
			local w = windows[i]
			if w and w.Parent then
				local out = flat(w.Position - box.Position)
				out = if out.Magnitude > 0.1 then out.Unit else Vector3.new(0, 0, -1)
				table.insert(pts, ground(w.Position + out * 3.5))
			end
		end
	end
	for i = #pts, 2, -1 do
		local j = rng:NextInteger(1, i)
		pts[i], pts[j] = pts[j], pts[i]
	end
	for _, room in house.rooms or {} do
		local spot = (room.people and room.people[1]) or (room.loot and room.loot[1])
		if spot and #pts < 14 then
			table.insert(pts, rng:NextInteger(1, #pts + 1), spot.Position)
		end
	end
	if front then
		table.insert(pts, 1, front)
	end
	return pts
end

-- Round a spot (a hunt, a call to gunshots): two rings, and the house there if there is one.
local function searchAround(pos: Vector3): { Vector3 }
	local pts: { Vector3 } = { pos }
	for i = 1, 8 do
		local a = (i / 8) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = if i % 2 == 0 then 30 else 15
		table.insert(pts, ground(pos + Vector3.new(math.cos(a) * r, 2, math.sin(a) * r)))
	end
	local house = houseAt(pos) or nearestHouse(pos, 45)
	if house then
		for _, p in searchPoints(house) do
			if #pts < 18 then
				table.insert(pts, rng:NextInteger(2, #pts + 1), p)
			end
		end
	end
	return pts
end

local function spawnOfficer(u: Unit, member: Member?, kind: string, cf: CFrame, points: { Vector3 }, post: CFrame?)
	local at = ground(cf.Position)
	local ahead = cf.Position + cf.LookVector
	-- (POLICE_TIERS: his tier's body and pace and his own gun's numbers, Career/CopTiers.)
	local spec: Spec = if Cops.Tiers.ON then Cops.Tiers.spec(member, kind) else SPECS[kind] or SPECS.Patrol
	local o: Officer? = nil
	-- A round in him (server/Gun, the flamethrower: Bystanders' onShot).
	local function onShot(by: Player?, from: Vector3, impulse: Vector3?, head: boolean?): boolean
		local me = o
		if me and me.state ~= "Dead" then
			local cause = causeOf(by, "Gun")
			if cause == "Car" then
				cause = "Gun"
			end
			if me.tac then
				me.tac.head = head == true -- (POLICE_TIERS: a plated officer's helmet takes HeadDamage)
			end
			-- (C's axe reaches him here, one call a point of its damage: a point each. A round, or
			-- a bolt: all he has, wherever it lands.)
			local dmg = if cause == "Gun" then math.max(me.hp, 1) elseif cause == "Axe" then 1 else HURT[cause] or 1
			hurt(me, dmg, by, from, impulse, cause)
		end
		return true
	end
	-- The bat, the axe or a car (he's down already): HP off, and he's after whoever did it.
	-- Bare hands (`how` "punch": Bystanders.punch): the punch that knocks him down is the bat's
	-- blow, HURT.Bat; the ones before it (`out` false) only make him flinch, nothing off, and he's
	-- after whoever threw them all the same.
	local function onBonk(by: Player?, _count: number?, out: boolean?, how: string?)
		local me = o
		if not me or me.state == "Dead" then
			return
		end
		local cause = if how == "punch" then "Punch" else causeOf(by, "Bat")
		local dmg = if cause == "Car" and by
			then runOver(by)
			elseif cause == "Bat" and by and tonicOn(by) then TONIC_BAT
			elseif cause == "Punch" then (if out == false then 0 else HURT.Bat)
			else HURT[cause] or 1
		me.bonkedBy = (slate.culprit(by, me.root.Position)) -- (not an old blast's of someone arrested since)
		hurt(me, dmg, by, me.root.Position, nil, cause)
	end
	local looks = Police.looks(kind)
	local model = Bystanders.spawn(CFrame.lookAt(at, Vector3.new(ahead.X, at.Y, ahead.Z)), {
		group = GROUP,
		name = "an officer",
		parent = peopleFolder(),
		look = if member then member.look else looks[rng:NextInteger(1, #looks)],
		pose = "stand",
		scripted = true,
		speed = WALK,
		-- (POLICE_TIERS: a plated tier's own dress, at its size. Career/CopTiers.)
		dress = (Cops.Tiers.ON and Cops.Tiers.dress(kind, spec)) or Police.dress(kind),
		lines = {},
		downTime = spec.downTime,
		onShot = onShot,
		onBonk = onBonk,
	})
	if not model then
		return
	end
	if u.state ~= "Scene" and u.state ~= "Station" then
		model:Destroy() -- (the unit left, or the heist ended, while the body loaded)
		return
	end
	local h = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local t = now()
	local me: Officer = {
		unit = u,
		kind = kind,
		member = member,
		model = model,
		humanoid = h,
		root = root,
		head = model:FindFirstChild("Head") :: BasePart?,
		door = cf,
		post = post,
		leash = if post and station then station.leash else nil,
		spread = Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5)),
		hp = if member then member.hp else spec.hp,
		state = if post then "Post" else "Walk",
		points = points,
		pi = 1,
		goal = nil,
		path = PathfindingService:CreatePath({
			AgentRadius = 1.2,
			AgentHeight = 5.2,
			AgentCanJump = false,
			AgentCanClimb = false,
			WaypointSpacing = 4,
		}),
		waypoints = {},
		wp = 1,
		nextPath = 0,
		noPath = false,
		lookUntil = 0,
		nextTurn = 0,
		target = nil,
		lastSeenAt = -100,
		lastSeenPos = nil,
		sweep = nil,
		cuff = nil,
		nextShot = 0,
		holdUntil = 0,
		progressAt = t,
		progressPos = root.Position,
		bonkedBy = nil,
		lastHurt = -100,
		nextRadio = t + rng:NextNumber(8, 30),
		creepAt = -100,
		spec = spec,
		tac = nil,
	}
	if Cops.Tiers.ON then
		me.tac = Cops.Tiers.recruit(me)
	end
	o = me
	officers[model] = me
	model:SetAttribute("CopState", me.state)
	model:SetAttribute("Officer", true)
	model:SetAttribute("OfficerKind", kind)
	-- His gun, put away (Career/Armed). Police's tactical dress has a metal bar standing in for the
	-- slung rifle: the real one takes its place.
	if Cops.Tiers.ON and Cops.Tiers.arm(model, kind, spec) then
		-- (POLICE_TIERS: a heavy weapon, across his front plate. Career/CopTiers put it on him.)
		me.tac.armed = true
	elseif spec.gun == "Rifle" then
		local chest = model:FindFirstChild("UpperTorso")
		if chest then
			for _, d in chest:GetChildren() do
				if d:IsA("BasePart") and d.Name == "Dress" and d.Size.Z > 2.5 and d.Material == Enum.Material.Metal then
					d:Destroy()
				end
			end
		end
		-- (POLICE_TIERS: a patrolman's rifle hangs on his shirt, not out where a vest would hold it.)
		local rest = if Cops.Tiers.ON then Cops.Tiers.rest(kind, spec) else nil
		Armed.equip(model, "Rifle", rest or { part = "UpperTorso", at = SLING })
	else
		Armed.equip(model, "Pistol", { part = "LowerTorso", at = HOLSTER })
	end
	table.insert(u.officers, me)
	-- A strong unit's hunt: straight to where the wanted were last seen, spread out.
	if u.target and not post then
		me.target = u.hunting
		me.lastSeenPos = u.target + me.spread
		setState(me, "Hunt")
	end
end

-- A car at the scene: its trunk, and the keys in it ---------------------------------------------------

local function dropCarPrompts(u: Unit)
	for _, a in u.prompts do
		a:Destroy()
	end
	table.clear(u.prompts)
end

-- The car's back end (z) and half its width, in its root's frame (forward -Z).
local function carEnds(car: Model): (number, number)
	local root = car.PrimaryPart :: BasePart
	local box, size = car:GetBoundingBox()
	local c = root.CFrame:PointToObjectSpace(box.Position)
	return c.Z + size.Z / 2, math.abs(c.X) + size.X / 2
end

-- An E prompt on the car's root at `at` (root space), one of each `key`.
local function carPrompt(
	u: Unit,
	key: string,
	at: CFrame,
	action: string,
	object: string,
	hold: number,
	fn: (Player) -> ()
)
	local car = u.car
	local root = car and car.PrimaryPart
	if not car or not root or u.prompts[key] then
		return
	end
	local a = Instance.new("Attachment")
	a.Name = "CopCar_" .. key
	a.CFrame = at
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = hold
	p.MaxActivationDistance = 7
	p.RequiresLineOfSight = false
	p.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	p.Parent = a
	a.Parent = root
	p.Triggered:Connect(function(player: Player)
		local ok, err = pcall(fn, player)
		if not ok then
			warn("[Cops] car " .. key .. ": " .. tostring(err))
		end
	end)
	u.prompts[key] = a
end

-- 2-4 of CAR_LOOT (no two the same), as Loot entries (Loot's kinds, CAR_LOOT_TIER, the car's names).
local function carLoot(): { any }
	local Loot = sibling("Loot")
	if not Loot or typeof(Loot.kind) ~= "function" or typeof(Loot.entryFor) ~= "function" then
		return {}
	end
	local left = table.clone(CAR_LOOT)
	local out = {}
	for _ = 1, rng:NextInteger(2, 4) do
		local total = 0
		for _, c in left do
			total += c.w
		end
		local roll = rng:NextNumber(0, total)
		for i, c in left do
			roll -= c.w
			if roll <= 0 or i == #left then
				local kind = Loot.kind(c.id)
				if kind then
					local e = Loot.entryFor(kind, CAR_LOOT_TIER)
					e.name = c.name
					table.insert(out, e)
				end
				table.remove(left, i)
				break
			end
		end
	end
	return out
end

local function listed(names: { string }): string
	local low = table.create(#names)
	for i, n in names do
		low[i] = string.lower(string.sub(n, 1, 1)) .. string.sub(n, 2)
	end
	return table.concat(low, ", ")
end

-- "Search the car": what's in it into your bag as far as it goes, the rest down by the trunk.
local function searchCar(u: Unit, player: Player)
	local car, v = u.car, u.vehicle
	local root = car and car.PrimaryPart
	local r = rootOf(player)
	if not car or not root or not v or v.searched or not r or not onFoot(player) then
		return
	end
	if gs:GetAttribute("CareerPhase") ~= "Heist" or (r.Position - root.Position).Magnitude > 20 then
		return
	end
	v.searched = true
	local a = u.prompts.search
	u.prompts.search = nil
	if a then
		a:Destroy()
	end
	local trunk = root.CFrame * CFrame.new(0, 0, carEnds(car) + 1.6)
	Net.Event:FireAllClients("Sfx", "CareerCarDoor", trunk.Position, { Volume = 0.6, PlaybackSpeed = 0.9 })
	local Storage, Loot = sibling("Storage"), sibling("Loot")
	local took, left = {}, {}
	for i, e in carLoot() do
		if Storage and Storage.addToBag(player, e) then
			table.insert(took, e.name)
		elseif Loot then
			local at = ground((trunk * CFrame.new((i - 2.5) * 1.3, 0, 0.6)).Position)
			pcall(Loot.spawnAt, e, CFrame.new(at) * trunk.Rotation, { heist = true })
			table.insert(left, e.name)
		end
	end
	if #took > 0 then
		Net.Event:FireAllClients("Sfx", "CareerBagZip", trunk.Position, { Volume = 0.45 })
	end
	local all = table.clone(took)
	table.move(left, 1, #left, #all + 1, all)
	local text = if #all == 0 then "Nothing in it worth taking." else "In the trunk: " .. listed(all) .. "."
	if #left > 0 then
		text ..= if #took > 0
			then " No room for the rest: it's by the trunk."
			else " No room in your bag: it's by the trunk."
	end
	Net.Event:FireClient(player, "Notify", text, QUIET)
end

-- A spot in a car's trunk as Storage sees it (the rear third of what you can see of it, root frame).
local function trunkPoint(model: Model): Vector3?
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local frame = root.CFrame
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local half = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p =
							frame:PointToObjectSpace(d.CFrame * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
						lo = lo:Min(p)
						hi = hi:Max(p)
					end
				end
			end
		end
	end
	if lo.X == math.huge then
		return nil
	end
	return frame * Vector3.new(0, (lo.Y + hi.Y) / 2, hi.Z - 0.8)
end

-- Not searched before it was driven off: what's in it goes into the new car's trunk (Storage's).
local function stowLoot(m: Model)
	local Storage, Loot = sibling("Storage"), sibling("Loot")
	local at = trunkPoint(m)
	if not Storage or not Loot or not at or typeof(Storage.tryStore) ~= "function" then
		return
	end
	for i, e in carLoot() do
		local ok, item = pcall(Loot.spawnAt, e, CFrame.new(at), { heist = true })
		if ok and typeof(item) == "Instance" and item:IsA("Model") and not Storage.tryStore(item, at, nil) then
			local side = m:GetPivot() * Vector3.new(-6, 0, i * 1.4 - 3)
			item:PivotTo(CFrame.new(ground(side))) -- (no trunk: by the car)
		end
	end
end

local addCarPrompts: (u: Unit) -> ()
local fullHp: (v: Vehicle) -> number

-- "Drive": the doors aren't locked and the keys are in it. The car becomes a Career FreeCar where it
-- stands (no hotwiring; a trunk, with what's still in it) and you're at the wheel. Not with one of
-- its crew on his feet right by it; any of them still standing radio it in.
-- The car itself, never a copy of it (FreeCar's adopt: the one model, rigged where it is, nothing
-- put down in its place), with the hp it had (its own full hp, less what it's taken: the armored
-- SUV stays armored), and none of the police's from there: not its unit's, not the pool's
-- (`stolen`).
local function steal(u: Unit, player: Player)
	local car, v = u.car, u.vehicle
	local root = car and car.PrimaryPart
	local r = rootOf(player)
	if not car or not root or not car.Parent or not v or v.stolen or not r or not onFoot(player) then
		return
	end
	crime(player, "at a police car's door")
	if gs:GetAttribute("CareerPhase") ~= "Heist" or (u.state ~= "Scene" and u.state ~= "Abandoned") then
		return
	end
	local door = u.prompts.drive
	local doorPos = if door and door:IsA("Attachment") then door.WorldPosition else root.Position
	if (r.Position - doorPos).Magnitude > 12 then
		return
	end
	for _, o in u.officers do
		if canTask(o) and not Bystanders.isDown(o.model) and (o.root.Position - doorPos).Magnitude < STEAL_NEAR then
			Net.Event:FireClient(player, "Notify", "Not with an officer right there.", QUIET)
			return
		end
	end
	local F = freeCar()
	if not F or typeof(F.spawn) ~= "function" then
		return
	end
	local pivot = root.CFrame -- (on the ground under its middle)
	local full = fullHp(v)
	dropCarPrompts(u)
	CollectionService:RemoveTag(car, Police.TAG) -- (no scripted car now: client Career/Cops lets go of it)
	local ok, fc = pcall(F.spawn, car, pivot, {
		group = CAR_GROUP,
		adopt = true, -- (this car, where it stands: no copy of it)
		hp = full, -- (its own; what it's taken comes off below)
		offroadMult = 0.6,
		engineOn = true, -- (the keys are in it)
		lights = true,
		locked = false,
		respawnPoints = { pivot },
		noiseScale = 1,
	})
	if not ok or not fc then
		-- (Stripped for the rig part way: no scripted car any more, and no FreeCar. Gone, as one
		-- driven off: nothing half-made left standing, and the police don't count on it again.)
		warn("[Cops] the police car wouldn't take as a FreeCar: " .. tostring(fc))
		u.car, u.root, u.sirenUntil = nil, nil, nil
		v.model, v.stolen = nil, true
		car:Destroy()
		return
	end
	local m = fc.Model -- (the car itself)
	m.Name = "StolenPoliceCar"
	for _, k in { "PoliceVehicle", "Unit", "Siren", "Route", "RouteT0", "RouteSpeed", "RouteAccel", "RouteReverse" } do
		m:SetAttribute(k, nil)
	end
	if v.hp and v.hp < full then
		-- (As hurt as it was: carHurt's, and FreeCar's plume in place of carSmoke's. With
		-- Shared.Vehicles' ONLY_ATTACKS wear is refused, a crash's kind, which fc.damage is: what
		-- it has left is set outright.)
		if Vehicles.Wreck.OnlyAttacks and typeof(fc.setHp) == "function" then
			fc.setHp(v.hp / full)
		else
			fc.damage(full - v.hp)
		end
	end
	table.insert(stolenCars, fc)
	u.car, u.root, u.sirenUntil = nil, nil, nil
	v.model, v.stolen = nil, true
	local Storage = sibling("Storage")
	if Storage and typeof(Storage.attachCar) == "function" then
		pcall(Storage.attachCar, m)
	end
	if not v.searched then
		v.searched = true
		stowLoot(m)
	end
	if fc.board(player, 1) then
		Net.Event:FireClient(player, "Notify", "The keys are in it.", QUIET)
	end
	for _, o in u.officers do
		if canTask(o) then
			local night, where = token, pivot.Position
			task.delay(4, function()
				if token == night then
					Cops.dispatch(where, "backup", player)
				end
			end)
			break
		end
	end
end

-- Wear: a police car takes a beating as any car does (Vehicles.Wreck's numbers, a FreeCar's: a
-- round is the gun's Damage × GunMult, a bat swing Bat, fire Fire a second, a blast BlastHp × how
-- close out to BlastFar and all of it inside BlastNear). CAR_HP a cruiser, ARMOR_MULT × SWAT_TOUGH
-- times that the armored SUV. A thin plume from the bonnet under SmokeBelow. Past its hp it goes
-- up, in its bay, on the road or at a scene: whoever's in it dies with it (the crew of a car on its
-- way, or those back in it), and it turns into a Career FreeCar that FreeCar blows on the spot (its
-- fire, its blast, the wreck that stays: the blast's Grenades.explode, cars and people round it
-- too).
-- A crew that wasn't in it lives to come again, in another car on the road in (no bay to park in
-- now): only killing the crews ends the police for the night, as ever, not burning the cars.
local WR = Vehicles.Wreck
local CAR_HP = 100
local ARMOR_MULT = 2.5
-- The SWAT car, twice as tough again (2026-12-14, the owner: "also the swat police cars should
-- need to take double the hits they currently do to die"): its hp × this, so every kind of wear
-- (rounds, bolts, globs, the bat, a ram, fire, a blast) takes twice as much to finish it. 1: as it
-- was (250). A cruiser's the same either way, in their hands or driven off; an SUV that's driven
-- off keeps what it had (steal: "the armored SUV stays armored"), so that one's twice as tough too.
local SWAT_TOUGH = 2
local FIRE_REACH = 8 -- studs from the car's middle: fire this close is on it or under it
local blowUp: (v: Vehicle, by: Player?) -> ()

fullHp = function(v: Vehicle): number
	return CAR_HP * (if v.kind == "SUV" then ARMOR_MULT * SWAT_TOUGH else 1)
end

local function vehicleOf(model: Instance): Vehicle?
	for _, v in pool do
		local m = v.model
		if m and m.Parent and not v.stolen and (model == m or model:IsDescendantOf(m)) then
			return v
		end
	end
	return nil
end

local function unitOf(v: Vehicle): Unit?
	for _, u in units do
		if u.vehicle == v and u.state ~= "Done" then
			return u
		end
	end
	return nil
end

-- Smoke from the bonnet once it's badly hurt (as a FreeCar's: thin, grey).
local function carSmoke(car: Model)
	local root = car.PrimaryPart
	if not root or root:FindFirstChild("WreckSmokeAt") then
		return
	end
	local rearZ = carEnds(car)
	local at = Instance.new("Attachment")
	at.Name = "WreckSmokeAt"
	at.Position = Vector3.new(0, 2.4, -rearZ + 1.8)
	at.Parent = root
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Smoke"
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.LightInfluence = 0.6
	pe.Lifetime = NumberRange.new(2.2, 3.6)
	pe.Speed = NumberRange.new(2, 4)
	pe.SpreadAngle = Vector2.new(18, 18)
	pe.Acceleration = Vector3.new(0, 3, 0)
	pe.Drag = 0.8
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-30, 30)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Color = ColorSequence.new(Color3.fromRGB(150, 148, 144))
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Size = NumberSequence.new(0.9, 3)
	pe.Rate = 5
	pe.Parent = at
end

local function carHurt(v: Vehicle, amount: number, by: Player?)
	local car = v.model
	if v.stolen or not car or not car.Parent or amount <= 0 then
		return
	end
	-- (A police car: they're not leaving that be. Whoever's to answer for it, as for a hit on an
	-- officer, slate.culprit: a car cooked by the old fire of someone arrested since is nobody's.)
	local at = car:GetPivot().Position
	local who = (slate.culprit(by, at))
	slate.answer(by, at, function(w: Player)
		crime(w, "hit a police car")
		if Cops.Answer.ON then
			Cops.Answer.car(v, w, at) -- (COPS_ANSWER_ATTACKS: wanted for it, the officers about on them, a driving car stops)
		end
	end)
	local full = fullHp(v)
	v.hp = (v.hp or full) - amount
	-- (Client CarHealth's bar over it: what's left, 0..1 by hundredths, rounded down so the first
	-- scratch on an SUV's 500 shows; 0 only as it goes up. A model that's stolen or blown is a
	-- FreeCar from there, and the attribute FreeCar's own.)
	car:SetAttribute("CarHP", if v.hp > 0 then math.clamp(math.floor(v.hp * 100 / full) / 100, 0.01, 1) else 0)
	if v.hp <= 0 then
		blowUp(v, who)
	elseif v.hp < full * WR.SmokeBelow then
		carSmoke(car)
	end
end

blowUp = function(v: Vehicle, by: Player?)
	local car = v.model
	local root = car and car.PrimaryPart
	if v.stolen or not car or not root then
		return
	end
	local pivot = root.CFrame
	local u = unitOf(v)
	-- Who goes up with it: the crew of a car that's on its way (or about to pull out), else those
	-- back in it (a scene's, and on the way home). A bay's car with no unit: nobody in it.
	local dead = 0
	if u then
		if u.state == "Wait" or u.state == "Drive" then
			for _, m in v.crew do
				if not m.dead then
					m.dead, m.hp = true, 0
					dead += 1
				end
			end
		end
		for _, o in u.officers do
			if o.state == "In" then
				dropCuff(o)
				setState(o, "Dead")
				o.hp = 0
				if o.member then
					o.member.dead, o.member.hp = true, 0
				end
				dead += 1
			end
		end
		car:SetAttribute("Route", nil)
		car:SetAttribute("RouteReverse", nil)
		u.route = nil
		table.clear(u.legs)
		dropCarPrompts(u)
		u.car, u.root, u.sirenUntil, u.eta = nil, nil, nil, nil
		if u.state ~= "Scene" then
			u.state = "Done" -- (nobody left of it: a scene's on foot carry on without their car)
		end
	end
	Police.siren(car, false)
	v.model, v.hp, v.bay = nil, nil, nil -- (a fresh car next time, in on the road: swapModel)
	if not u or u.state == "Done" then
		-- (homeState's, with no bay: a scene's carry on, and their unit's finish says, later.)
		v.state = if crewAlive(v) == 0 and v.kind then "Lost" elseif not v.kind then "Unused" else "Away"
	end
	if dead > 0 then
		killed += dead
		if Cops.Tiers.ON then
			Cops.Tiers.lost(v, dead)
		end
		if by then
			wanted[by] = true
			Cops.Intercept.killed(by) -- (POLICE_INTERCEPT, as died's)
			Net.Event:FireAllClients(
				"Feed",
				by.DisplayName
					.. (if dead == 1 then " killed a police officer." else " killed " .. dead .. " police officers.")
			)
		end
		local night = token
		task.delay(4, function()
			if token == night then
				Cops.dispatch(pivot.Position, "backup", by)
			end
		end)
	end
	-- The shell: a Career FreeCar, blown where it stands (FreeCar's explode and Career/Wrecks).
	CollectionService:RemoveTag(car, Police.TAG)
	local F = freeCar()
	local ok, fc = false, nil
	if F and typeof(F.spawn) == "function" then
		ok, fc = pcall(F.spawn, car, pivot + Vector3.new(0, 1, 0), {
			group = CAR_GROUP,
			engineOn = false,
			lights = false,
			locked = true,
			respawnPoints = { pivot },
		})
	end
	car:Destroy()
	if ok and fc then
		local m = fc.Model
		m.Name = "BurntPoliceCar"
		for _, k in { "PoliceVehicle", "Unit", "Siren", "Route", "RouteT0", "RouteSpeed", "RouteAccel", "RouteReverse" } do
			m:SetAttribute(k, nil)
		end
		table.insert(stolenCars, fc) -- (gone at the heist's end with the stolen ones)
		if Cops.Tiers.ON then
			-- (POLICE_NO_SELF_HARM: its blast is the police's own to the officers and the police
			-- cars round it. Career/CopTiers.)
			Cops.Tiers.wreck(pivot.Position)
		end
		fc.damage(math.huge, true, by)
	else
		warn("[Cops] the police car wouldn't go up as a FreeCar: " .. tostring(fc))
		local G = sibling("Grenades")
		if G and typeof(G.explode) == "function" then
			pcall(G.explode, pivot.Position, by)
		end
	end
end

-- A blast at `pos` (any Explosion noise: a grenade, a car going up): every police car round it.
local function carBlast(pos: Vector3, by: Player?)
	for _, v in pool do
		local car = v.model
		if car and car.Parent and not v.stolen then
			local d = (car:GetPivot().Position + Vector3.new(0, 2, 0) - pos).Magnitude
			if d <= WR.BlastNear then
				carHurt(v, CAR_HP, by) -- (a cruiser's gone; the SUV takes it)
			elseif d <= WR.BlastFar then
				carHurt(v, WR.BlastHp * (1 - (d - WR.BlastNear) / (WR.BlastFar - WR.BlastNear)), by)
			end
		end
	end
end

-- Fire on it or under it (server/Flame's patches), every `dt`.
local flameMod: any = nil
local function carFire(dt: number)
	if flameMod == nil then
		local ok, f = pcall(require, Server.Flame)
		flameMod = if ok and typeof(f) == "table" then f else false
	end
	if not flameMod or typeof(flameMod.heatAt) ~= "function" then
		return
	end
	for _, v in pool do
		local car = v.model
		if car and car.Parent and not v.stolen then
			local ok, n, by = pcall(flameMod.heatAt, car:GetPivot().Position, FIRE_REACH)
			if ok and n > 0 then
				carHurt(v, WR.Fire * dt * math.min(3, n), by)
			end
		end
	end
end

addCarPrompts = function(u: Unit)
	local car, v = u.car, u.vehicle
	if not car or not car.PrimaryPart or not v or v.stolen then
		return
	end
	local rearZ, halfW = carEnds(car)
	local object = if v.kind == "SUV" then "Police SUV" else "Police car"
	if not v.searched then
		carPrompt(u, "search", CFrame.new(0, 2.6, rearZ + 0.4), "Search the car", object, SEARCH_HOLD, function(p)
			searchCar(u, p)
		end)
	end
	local door = Police.doors(v.kind or "Cruiser")[1]
	carPrompt(u, "drive", CFrame.new(-(halfW + 0.3), 2.6, door.Position.Z), "Drive", "Driver's door", 0, function(p)
		steal(u, p)
	end)
end

local function arrive(u: Unit)
	local car = u.car :: Model
	local v = u.vehicle :: Vehicle
	if (u :: any).block and (u :: any).block.going then
		slate.posted(u, nil) -- (LOCKDOWN: a roadblock's car, back at its place)
		return
	end
	stopDrive(u)
	Police.setCollide(car, true)
	u.state = "Scene"
	u.arrivedAt = now()
	if u.calledAt and not u.took then
		u.took = now() - u.calledAt -- (a call's car, the first time it pulls up: `career cops`)
	end
	u.searchUntil = now() + (if u.target then HUNT_TIME else SEARCH_TIME)
	u.sirenUntil = now() + SIREN_SCENE -- (it keeps going a while once they've pulled up)
	if u.eta then
		u.eta = nil
		gs:SetAttribute("CareerPoliceHere", serverNow()) -- (client Career/Heat: "Police are here.")
	end
	addCarPrompts(u)
	u.officers = {} -- (the fallen of an earlier stop lie where they fell)
	Net.Event:FireAllClients("Sfx", "CareerCarDoor", car:GetPivot().Position, { Volume = 0.8 })
	task.delay(0.5, function()
		Net.Event:FireAllClients(
			"Sfx",
			"CareerCarDoor",
			car:GetPivot().Position,
			{ Volume = 0.8, PlaybackSpeed = 0.95 }
		)
	end)
	local pivot = car:GetPivot()
	local pts = if u.target
		then searchAround(u.target)
		elseif u.house then searchPoints(u.house)
		else searchAround(u.center or pivot.Position)
	local crew = {}
	for _, m in v.crew do
		if not m.dead then
			table.insert(crew, m)
		end
	end
	if #crew == 0 then
		return
	end
	-- (Each his share of the spots; they all start at the first.)
	local lists: { { Vector3 } } = {}
	for i = 1, #crew do
		lists[i] = {}
	end
	for i, p in pts do
		table.insert(lists[(i - 1) % #crew + 1], p)
	end
	if pts[1] then
		for i = 2, #crew do
			table.insert(lists[i], 1, pts[1])
		end
	end
	local kind = (CREW[v.kind or "Cruiser"] or CREW.Cruiser).kind
	local doors = Police.doors(v.kind or "Cruiser")
	for i, m in crew do
		-- (m.kind: his own, when Career/CopTiers outfitted the crew.)
		task.spawn(spawnOfficer, u, m, m.kind or kind, pivot * doors[(i - 1) % #doors + 1], lists[i], nil)
	end
	chatter(car.PrimaryPart)
end

local function finish(u: Unit)
	stopDrive(u)
	u.state = "Done"
	local v, car = u.vehicle, u.car
	u.car = nil
	u.sirenUntil = nil
	dropCarPrompts(u)
	if not v then
		return
	end
	if car then
		car:SetAttribute("Lights", false)
		Police.siren(car, false)
		car:SetAttribute("Unit", nil)
		Police.headlights(car, false)
	end
	if station and v.bay and car and car.Parent and not fleet.free(car, parkCF(v.bay), 0) then
		v.bay = nil -- (another car's standing in its bay: off the map with it, and in on the road next time)
	end
	if station and v.bay and car and car.Parent and car.PrimaryPart then
		car.PrimaryPart.CFrame = parkCF(v.bay)
		Police.setCollide(car, true)
		v.state = "Parked"
	else
		if car then
			car.Parent = nil -- (kept: the same car comes in again next time)
		end
		v.state = "Away"
	end
	if crewAlive(v) == 0 or v.stolen then
		v.state = "Lost"
	end
end

local function leave(u: Unit)
	if (u :: any).block and slate.blockHome(u) then
		return -- (LOCKDOWN: a roadblock's crew goes back to its place, not home)
	end
	u.state = "Leave"
	local car = u.car
	if not car or not car.Parent then
		finish(u)
		return
	end
	for _, o in u.officers do
		if o.state ~= "Dead" and o.model.Parent then
			o.model:Destroy()
		end
	end
	car:SetAttribute("Lights", false)
	Police.siren(car, false)
	u.sirenUntil = nil
	dropCarPrompts(u)
	Net.Event:FireAllClients("Sfx", "CareerCarDoor", car:GetPivot().Position, { Volume = 0.8 })
	startDrive(u, homeLegs(u))
end

-- A strong unit, everyone back in: on to the fresher news.
local function redeploy(u: Unit)
	local pos = u.redeployTo :: Vector3
	u.redeployTo = nil
	u.redeploys += 1
	local k = u.hunting and known[u.hunting]
	if k and now() - k.t < 10 then
		pos = k.pos
	end
	u.target, u.center = pos, pos
	local car = u.car :: Model
	dropCarPrompts(u)
	Net.Event:FireAllClients("Sfx", "CareerCarDoor", car:GetPivot().Position, { Volume = 0.8 })
	local pivot = car:GetPivot()
	-- (SPOTLIGHT_PURSUIT, Career/Pursuit: after someone in the helicopter's light it may leave the
	-- road for them, and a car that already has backs down its run to the road first.)
	local any: any = u
	local chase = any.chase == true and Cops.Pursuit.ON
	any.chase = nil
	local plan = if chase then Cops.Pursuit.route(u, pivot, pos) else nil
	local legs: { Leg } = {}
	local from, ahead: Vector3?, old = pivot.Position, flatUnit(pivot.LookVector), any.offRun
	if not (plan and plan.direct) then
		local back, onRoad = fleet.back(u, pivot)
		if back and onRoad then
			table.insert(legs, back)
			from, ahead = onRoad, nil
		end
	end
	local P = Cops.Pursuit.N
	if plan and plan.direct then
		-- (Off the road already and the line to them is open: straight on. Its way back to the
		-- road is the run it came by, then this one.)
		local run = if old then table.clone(old) else {}
		for _, q in plan.run do
			table.insert(run, q)
		end
		any.offRun = run
		table.insert(legs, { pts = plan.run, reverse = false, speed = P.SPEED, accel = P.ACCEL })
	elseif plan and plan.road then
		-- (The road to where it leaves it, then the run: one leg, the corner between them rounded.)
		local pts = {}
		for _, q in roadRoute(from, plan.road, ahead) do
			table.insert(pts, ground(q))
		end
		for i = 2, #plan.run do
			table.insert(pts, plan.run[i])
		end
		any.offRun = plan.run
		table.insert(legs, { pts = chaikin(pts), reverse = false, speed = P.SPEED, accel = P.ACCEL })
	else
		local at, cross = fleet.spot(car, roadPoint(pos) or pos, nil, from) -- (a spot no other car's on, or bound for)
		u.park, u.cross = at, cross
		local leg = forwardLeg(roadRoute(from, at.Position, ahead, at.LookVector))
		if chase then
			leg.speed, leg.accel = P.SPEED, P.ACCEL
		end
		table.insert(legs, leg)
	end
	if plan then
		local run = plan.run
		local last = run[#run]
		u.park, u.cross = CFrame.lookAt(last, last + flatUnit(last - run[#run - 1])), nil
	end
	startDrive(u, legs)
	Police.siren(car, true) -- (on to the news, as fast as it goes)
	u.state = "Drive"
	fleet.stamp = -1 -- (its spot's taken from now)
end

-- LOCKDOWN (Career/Lockdown: its switch, its numbers `B`, who goes where and when) ----------------------
-- A roadblock is a unit like any other, at its scene from the first: a car of the pool's that
-- never came from the station, beside the road, and its crew stood by it. `u.block`: `at` where
-- its car stands, `posted` while its crew keeps its place (a search with no end), `going` while
-- the car drives back there. These are on `slate`: this chunk is at Luau's limit of 200 locals.

-- Every place a roadblock may stand: each stretch of road's points `step` studs apart, a
-- corner's length clear of its ends. `q` on the road's middle, `e` along it.
function slate.stretches(step: number): { any }
	local out = {}
	local nodes = map and map.Road and map.Road.nodes
	if not nodes then
		return out
	end
	local clear = fleet.CORNER + 6
	for a, ns in graph do
		for _, b in ns do
			local A, B = nodes[a], nodes[b]
			local ab = if b > a and A and B then flat(B - A) else Vector3.zero
			local len = ab.Magnitude
			if len >= clear * 2 + 8 then
				local n = math.max(1, math.floor((len - clear * 2) / step))
				for i = 1, n do
					local k = (clear + (len - clear * 2) * (i - 0.5) / n) / len
					table.insert(out, { q = A:Lerp(B, k), e = ab.Unit })
				end
			end
		end
	end
	return out
end

-- Where a crew of `n` stands by its car at `cf`: off its ends, on the road's side of it when it's
-- on the shoulder, on the curb's when it's in a lane. `inward`: toward the road's middle, if known.
function slate.posts(cf: CFrame, n: number, inward: Vector3?): ({ Vector3 }, Vector3)
	local at = cf.Position
	local q = roadPoint(at)
	local off = if q then flat(q - at) else Vector3.zero
	local inn = inward or (if off.Magnitude > 1 then off.Unit else -flatUnit(cf.RightVector))
	local onRoad = inward == nil and off.Magnitude < 5
	local e = flatUnit(cf.LookVector)
	local side = if onRoad then -inn * 6.5 else inn * 3
	local rows = if onRoad
		then { e * 13 + side, -e * 13 + side, e * 17 + side, -e * 17 + side }
		else { e * 13 + side, -e * 13 + side, e * 13 - side, -e * 13 - side }
	local pts = {}
	for i = 1, n do
		table.insert(pts, ground(at + rows[(i - 1) % #rows + 1]))
	end
	return pts, if onRoad then -inn else inn
end

-- A roadblock's crew out of its car and at its places (as it stands up, and when its car is back).
function slate.posted(u: any, inward: Vector3?)
	local car, v, b = u.car :: Model, u.vehicle, u.block
	stopDrive(u)
	Police.setCollide(car, true)
	Police.siren(car, false)
	car:SetAttribute("Lights", true)
	u.state = "Scene"
	u.arrivedAt = now()
	u.searchUntil = math.huge
	u.sirenUntil = nil
	u.target, u.hunting, u.redeployTo, u.chase = nil, nil, nil, nil
	b.going, b.posted, b.at = false, true, car:GetPivot()
	u.officers = {}
	local pivot = car:GetPivot()
	local kind = (CREW[v.kind or "Cruiser"] or CREW.Cruiser).kind
	local doors = Police.doors(v.kind or "Cruiser")
	local crew = {}
	for _, m in v.crew do
		if not m.dead then
			table.insert(crew, m)
		end
	end
	local posts, facing = slate.posts(pivot, #crew, inward)
	for i, m in crew do
		local post, door = posts[i], pivot * doors[(i - 1) % #doors + 1]
		task.spawn(function()
			spawnOfficer(u, m, m.kind or kind, CFrame.lookAt(post, post + facing), { post }, nil)
			for _, o in u.officers do
				if o.member == m then
					o.door = door -- (back to the car is back to its door, not to where he stood)
				end
			end
		end)
	end
end

-- A roadblock: a car of `tier` beside the road at `q` (`e` along it) with `n` officers. Nil when
-- neither shoulder has the room (a house, a tree, a drop, water).
function slate.block(q: Vector3, e: Vector3, tier: number, n: number, B: any): any
	ensurePool()
	local side = Vector3.new(-e.Z, 0, e.X)
	local road = ground(q)
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = bodies()
	over.RespectCanCollide = true
	local wet = RaycastParams.new()
	wet.FilterType = Enum.RaycastFilterType.Exclude
	wet.FilterDescendantsInstances = bodies()
	local first = if rng:NextNumber() < 0.5 then 1 else -1
	local cf: CFrame?, inward: Vector3? = nil, nil
	-- (Where it is, then a little either way along the road; each side of it; nose in on the
	-- shoulder, then close along the road's edge where that has no room.)
	for _, shift in { 0, B.SHIFT, -B.SHIFT } do
		for _, s in { first, -first } do
			for _, row in { { B.SHOULDER, math.rad(B.ANGLE) }, { B.EDGE, 0 } } do
				local pos = ground(q + e * shift + side * (s * row[1]))
				local hit = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), wet)
				local c = CFrame.lookAt(pos, pos + e * math.cos(row[2]) - side * (s * math.sin(row[2])))
				if
					math.abs(pos.Y - road.Y) <= B.RISE
					and not (hit and hit.Material == Enum.Material.Water)
					and #workspace:GetPartBoundsInBox(
							c * CFrame.new(0, 1.5 + B.TALL / 2, 0),
							Vector3.new(B.WIDE, B.TALL, B.LONG),
							over
						)
						== 0
				then
					cf, inward = c, -side * s
					break
				end
			end
			if cf then
				break
			end
		end
		if cf then
			break
		end
	end
	if not cf then
		return nil
	end
	local v: any = {
		id = #pool + 1,
		kind = if tier <= 1 then "Cruiser" else "SUV",
		state = "Out",
		crew = {},
		bay = nil,
		model = nil,
		trips = 1,
		searched = false,
		stolen = false,
		tier = tier,
		block = true,
	}
	v.crew = if Cops.Tiers.ON then Cops.Tiers.crew(v) else makeCrew(v.kind)
	while #v.crew > n do
		table.remove(v.crew)
	end
	table.insert(pool, v)
	swapModel(v)
	local car = v.model :: Model
	nextId += 1
	local t = now()
	local u: any = {
		id = nextId,
		vehicle = v,
		station = false,
		strong = false, -- (not `intel`'s to move: Career/Lockdown says when it goes, and where)
		house = nil,
		spot = q,
		why = "lockdown",
		target = nil,
		hunting = nil,
		suspects = {},
		center = q,
		state = "Scene",
		readyAt = t,
		quick = nil,
		calledAt = t,
		took = 0,
		car = car,
		root = car.PrimaryPart,
		legs = {},
		route = nil,
		cum = nil,
		length = 0,
		reverse = false,
		speed = DRIVE_SPEED,
		accel = DRIVE_ACCEL,
		t0 = 0,
		lastSync = 0,
		arrivedAt = t,
		searchUntil = math.huge,
		redeployTo = nil,
		redeploys = 0,
		officers = {},
		eta = nil,
		sirenUntil = nil,
		prompts = {},
		park = cf,
		block = { at = cf, going = false, posted = false },
	}
	if u.root then
		u.root.CFrame = cf
	else
		car:PivotTo(cf)
	end
	car:SetAttribute("Unit", u.id)
	Police.headlights(car, true)
	table.insert(units, u)
	slate.posted(u, inward)
	return u
end

-- Its crew is all back in: the car is at its place (out they get again), or it drives back there
-- by the road (down its run to the road first, if it left it) and they get out when it's in.
-- False: no car, or nobody left: Cops' own leaving.
function slate.blockHome(u: any): boolean
	local b, car, v = u.block, u.car, u.vehicle
	if not b or not car or not car.Parent or not v or crewAlive(v) == 0 or v.stolen then
		return false
	end
	for _, o in u.officers do
		if o.state ~= "Dead" and o.model.Parent then
			o.model:Destroy()
		end
	end
	dropCarPrompts(u)
	u.redeployTo, u.hunting, u.target, u.chase = nil, nil, nil, nil
	local pivot = car:GetPivot()
	if flat(pivot.Position - b.at.Position).Magnitude < 8 then
		slate.posted(u, nil)
		return true
	end
	local legs: { Leg } = {}
	local from, ahead: Vector3? = pivot.Position, flatUnit(pivot.LookVector)
	local back, onRoad = fleet.back(u, pivot)
	if back and onRoad then
		table.insert(legs, back)
		from, ahead = onRoad, nil
	end
	local at, cross = fleet.spot(car, roadPoint(b.at.Position) or b.at.Position, nil, from)
	u.park, u.cross = at, cross
	table.insert(legs, forwardLeg(roadRoute(from, at.Position, ahead, at.LookVector)))
	b.going, b.posted = true, false
	u.officers = {}
	startDrive(u, legs)
	u.state = "Drive"
	fleet.stamp = -1 -- (its spot's taken from now)
	return true
end

local function abandon(u: Unit)
	u.state = "Abandoned" -- (lights still going, where they left it, until the heist's over)
	if u.vehicle then
		u.vehicle.state = "Lost"
	end
	u.sirenUntil = nil
	if u.car then
		Police.siren(u.car, false)
	end
end

-- Whoever set off a blast just now near `pos` (a grenade killed him: Bystanders.kill, no hook).
local function blaster(pos: Vector3): Player?
	local b = lastBlast
	if b and now() - b.t < 1.5 and (b.pos - pos).Magnitude < 24 then
		return b.by
	end
	return nil
end

-- Summoned creeps (server Career/SpellBook: Minions.summoned) --------------------------------------
-- An officer who sees one of the spell book's creeps (in front of him within CREEP_SIGHT, or any
-- way he faces within CREEP_NEAR) stands and shoots at it: ahead of everything but a suspect he's
-- right on or cuffing, unless it's close. A round that lands is CREEP_DAMAGE off it from nobody
-- (Minions.damage: as any creep's wound; killed, it leaves a body). Never a cause to want anyone.
local CREEP_SIGHT = 60
local CREEP_NEAR = 12
local CREEP_DAMAGE = 1 -- (three rounds, as a bat's three blows)
local CREEP_HIT: { [string]: number } = { Police = 0.5, Swat = 0.65 }
local creepWatch: { [any]: { model: Model?, scan: number } } = setmetatable({}, { __mode = "k" }) :: any

local function creepInSight(o: Officer): Model?
	local minions = Game and Game.Minions
	if not minions or typeof(minions.summoned) ~= "function" then
		return nil
	end
	local eye = (o.head or o.root).Position
	local look = flatUnit(o.root.CFrame.LookVector)
	local best, bestD = nil, CREEP_SIGHT
	for model, r in minions.summoned() do
		local off = r.Position - o.root.Position
		local d = off.Magnitude
		if d >= bestD then
			continue
		end
		local f = flat(off)
		if d > CREEP_NEAR and f.Magnitude > 0.5 and look:Dot(f.Unit) < FOV then
			continue
		end
		if lineClear(eye, r.Position) then
			best, bestD = model, d
		end
	end
	return best
end

-- (COPS_ATTACK_MONSTERS, Career/CopMonsters: the same round at any creature. `damage`: what it
-- takes off it, when not CREEP_DAMAGE; `reach`: how far a miss flies, for a gun with no range of
-- its own. Returns whether it landed and whether that killed it.)
local function fireAtCreep(o: Officer, model: Model, damage: number?, reach: number?): (boolean, boolean)
	local r = model.PrimaryPart
	if not r or o.state == "Dead" or not o.model.Parent or not model.Parent then
		return false, false
	end
	local spec = o.spec
	local far = (reach or spec.range) * 1.3
	local aim = r.Position + Vector3.new(0, 0.5, 0)
	local from = muzzle(o, aim)
	local hit = lineClear(from, aim) and rng:NextNumber() < (CREEP_HIT[spec.creeps or spec.shooter] or 0.5)
	local to = aim
	if not hit then
		local dist = (aim - from).Magnitude
		local spread = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.6, 0.6), rng:NextNumber(-1, 1))
			* (1.5 + dist * 0.05)
		local dir = (aim + spread - from).Unit
		sightParams.FilterDescendantsInstances = bodies()
		local ray = workspace:Raycast(from, dir * far, sightParams)
		to = if ray then ray.Position else from + dir * far
	end
	Net.Event:FireAllClients("CareerCops", "shot", from, to, hit, spec.sound or spec.gun)
	if Game and Game.Noise then
		Game.Noise.emit(from, 220, "Gunshot", nil)
	end
	local killedIt = false
	if hit then
		local ok, dead = pcall(
			Game.Minions.damage,
			model,
			from,
			damage or CREEP_DAMAGE,
			nil,
			{ source = "Police", attacker = o.model }
		)
		killedIt = ok and dead == true
	end
	return hit, killedIt
end

-- True if he spent this tick on a creep.
local function creepFight(o: Officer, t: number): boolean
	local w = creepWatch[o]
	if not w then
		w = { model = nil, scan = 0 }
		creepWatch[o] = w
	end
	if t >= w.scan then
		w.scan = t + 0.3
		w.model = creepInSight(o)
	end
	local model = w.model
	local r = model and model.Parent and model.PrimaryPart
	if not model or not r then
		return false
	end
	local d = (r.Position - o.root.Position).Magnitude
	if d > CREEP_NEAR and (o.cuff or (o.state == "Pursue" and o.target and t - o.lastSeenAt < 0.5)) then
		return false
	end
	dropCuff(o)
	stand(o)
	face(o, r.Position)
	o.creepAt = t
	if t >= o.nextShot then
		local spec = o.spec
		o.nextShot = t + spec.gap + rng:NextNumber(0, spec.jitter)
		o.holdUntil = t + 0.4
		task.delay(0.3, function()
			local now_ = model.PrimaryPart
			if o.state ~= "Dead" and o.model.Parent and not Bystanders.isDown(o.model) and now_ then
				face(o, now_.Position)
				fireAtCreep(o, model)
			end
		end)
	end
	return true
end

-- An officer's tick -----------------------------------------------------------------------------------

local function officerTick(o: Officer, t: number, dt: number)
	local u = o.unit
	if o.state == "Dead" or o.state == "In" then
		return
	end
	if not o.model.Parent then
		setState(o, "Dead")
		return
	end
	if Bystanders.isDead(o.model) then
		died(o, blaster(o.root.Position), o.root.Position, nil) -- (killed by something else's say)
		return
	end
	if Bystanders.isDown(o.model) then
		dropCuff(o)
		return
	end
	-- On his feet again: after whoever knocked him down.
	local bonked = o.bonkedBy
	if bonked then
		o.bonkedBy = nil
		local r = rootOf(bonked)
		if r and isAlive(bonked) then
			pursue(o, bonked, r.Position, t)
		end
	end
	-- Anyone in sight?
	if o.post or o.state ~= "Return" or t < u.arrivedAt + SCENE_MAX then
		local best, bestD, bestAt = nil, math.huge, nil
		for _, p in survivors() do
			local ok, at = sees(o, p)
			if ok and at and interested(o, p, at) then
				local d = (at - o.root.Position).Magnitude
				if p == o.target then
					d *= 0.6
				end
				if wanted[p] then
					d *= 0.8
				end
				if d < bestD then
					best, bestD, bestAt = p, d, at
				end
			end
		end
		if best and bestAt then
			local was = o.state
			pursue(o, best, bestAt, t)
			spotted(best)
			local stn = station
			if o.post and stn and not stn.alarmed then
				alarm(bestAt, best) -- (someone inside the station)
			end
			if was ~= "Pursue" then
				radio(o, best, bestAt, t)
				u.searchUntil = math.max(u.searchUntil, t + 20)
			else
				intel(best, bestAt, t)
			end
		end
	end
	if t < o.holdUntil then
		stand(o)
		return
	end
	if creepFight(o, t) then
		return -- (the spell book's creeps: see Summoned creeps)
	end
	if Cops.VsMonsters.ON and Cops.VsMonsters.fight(o, t) then
		return -- (COPS_ATTACK_MONSTERS: a creature in his sights. Career/CopMonsters.)
	end
	local st = o.state
	if (st == "Walk" or st == "Look" or st == "Post") and t >= o.nextRadio then
		o.nextRadio = t + rng:NextNumber(30, 70)
		chatter(o.head or o.root)
	end
	if st == "Pursue" then
		local p = o.target
		local r = p and rootOf(p)
		if not p or not r or not isAlive(p) then
			o.target = nil
			dropCuff(o)
			setState(o, if o.post then "Return" else "Walk")
			return
		end
		if t - o.lastSeenAt > LOSE then
			dropCuff(o)
			setState(o, "Hunt")
			return
		end
		if o.leash and not wanted[p] and not inLeash(o.leash, r.Position) then
			-- (The station's: not past the grounds for a trespasser.)
			dropCuff(o)
			o.target = nil
			setState(o, "Look")
			o.lookUntil = t + 2.5
			return
		end
		local goal = if t - o.lastSeenAt < 0.5 then r.Position else (o.lastSeenPos or r.Position)
		local off = r.Position - o.root.Position
		local d = flat(off).Magnitude
		local spec = o.spec
		-- (POLICE_TIERS: a gun that fires its own way, a burst, takes his tick here. Career/CopTiers.)
		if o.tac and Cops.Tiers.fight(o, p, r, d, t) then
			return
		end
		-- Shooting (only at the wanted; at the body in a car too; not at the downed: they're cuffed).
		if
			wanted[p]
			and not p:GetAttribute("CareerDowned")
			and d > 5
			and d < spec.range
			and t >= o.nextShot
			and t - o.lastSeenAt < 0.4
		then
			o.nextShot = t + spec.gap + rng:NextNumber(0, spec.jitter)
			o.holdUntil = t + 0.4
			stand(o)
			face(o, r.Position)
			task.delay(0.3, function()
				if o.state == "Pursue" and o.target == p and o.model.Parent and not Bystanders.isDown(o.model) then
					local now_ = rootOf(p)
					if now_ then
						face(o, now_.Position)
					end
					fire(o, p)
				end
			end)
			return
		end
		-- (POLICE_TIERS, HEAVY_NO_ARREST: tier 3 and up never cuff, arrest or pull anyone out of a
		-- car. Whoever's up they shoot at, from their own places (a car that stands still too: at the
		-- body in the seat); someone down they leave where they lie, and with nobody else to go
		-- after it's back to the truck and away. Career/CopTiers.)
		if o.tac and Cops.Tiers.noCuffs(o) then
			dropCuff(o)
			if p:GetAttribute("CareerDowned") then
				o.target = nil
				setState(o, if o.post then "Return" else "Walk")
				if not u.station and not busyWithOther(u, p) then
					wrapUp(u)
				end
				return
			end
			local to, pace = Cops.Tiers.advance(o, p, r, goal, t)
			moveTo(o, to, pace, t)
			return
		end
		-- The cuffs (never through a car door, but a car that stands still is no shelter:
		-- PULL_FROM_STILL_CAR; not on someone who's just torn free: slate.loose).
		local inCar = seated(p)
		local cuff = o.cuff
		if cuff and cuff.player ~= p then
			dropCuff(o)
			cuff = nil
		end
		if inCar and math.abs(off.Y) < 4 and t - o.lastSeenAt < 0.5 and slate.pull(o, p, t, d, cuff ~= nil) then
			inCar = false -- (out, and where slate.pull stood them)
			off = r.Position - o.root.Position
			d = flat(off).Magnitude
			face(o, r.Position)
		end
		if
			not cuff
			and d < CUFF_REACH
			and math.abs(off.Y) < 4
			and not inCar
			and not p:GetAttribute("Grabbed")
			and t >= (slate.loose[p] or 0)
			-- (Mid dodge roll, server/Dodge: he gets hold of nothing. Game.Dodge: this file has no
			-- local to spare for a require.)
			and not (Game and Game.Dodge and Game.Dodge.refuse(p, "Cuffs", true))
		then
			cuff = slate.grab(o, p, t)
		end
		if cuff then
			if d > CUFF_BREAK or inCar then
				dropCuff(o)
			else
				if d <= CUFF_HOLD then
					cuff.t += dt
				end
				if not cuff.started then
					cuff.started = true
					Net.Event:FireAllClients("Sfx", "CareerCuff", r.Position, { Volume = 0.6, PlaybackSpeed = 1.25 })
				end
				-- (How far the cuffs have closed and, while they're struggling, the bar: the presses it
				-- takes, the ones counted, and how close together two can be and both count.)
				local fight = slate.fighting(p)
				Net.Event:FireClient(
					p,
					"CareerCops",
					"cuff",
					math.clamp(cuff.t / cuff.time, 0, 1),
					fight and fight.need,
					fight and fight.presses,
					fight and 1 / CUFF_PRESS_RATE
				)
				if cuff.t >= cuff.time then
					o.cuff = nil
					syncCuffing(p)
					arrest(o, p)
					o.target = nil
					setState(o, if o.post then "Return" else "Walk")
					-- (Nobody else they're after: that's the job, back to the car and away.)
					if not u.station and not busyWithOther(u, p) then
						wrapUp(u)
					end
					return
				end
			end
		end
		if inCar and d < 7 then
			stand(o)
			face(o, r.Position)
			return
		end
		if o.tac then
			-- (POLICE_TIERS: his tier's pace, and its way of coming at them. Career/CopTiers.)
			local to, pace = Cops.Tiers.advance(o, p, r, goal, t)
			moveTo(o, to, pace, t)
			return
		end
		moveTo(o, goal, PURSUE, t)
		return
	end
	if st == "Hunt" then
		local goal = o.lastSeenPos
		if not goal then
			setState(o, if o.post then "Return" else "Walk")
			return
		end
		if o.leash and not (o.target and wanted[o.target]) then
			goal = clampLeash(o.leash, goal)
		end
		if (o.root.Position - o.progressPos).Magnitude > 2 then
			o.progressPos, o.progressAt = o.root.Position, t
		end
		-- (COPS_INDOORS: under an upstairs spot isn't at it; the sweep goes room by room.)
		local there = flat(goal - o.root.Position).Magnitude < 4 and (not Cops.Indoor.ON or Cops.Indoor.level(o, goal))
		if there or o.noPath or t - o.progressAt > 5 then
			local p = o.target
			if p and heat[p] then
				-- (Still wanted: a look round, then on to another spot near where they were lost,
				-- till the wanted runs out: lostThem.)
				local around = o.sweep or goal
				local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(8, 18)
				o.sweep = around
				o.lastSeenPos = (Cops.Indoor.ON and Cops.Indoor.sweep(o, around))
					or ground(around + Vector3.new(math.cos(a) * r, 2, math.sin(a) * r))
				setState(o, "Look")
				o.lookUntil = t + rng:NextNumber(1.5, 2.5)
				return
			end
			-- Where they lost you: a long look round, then back to the search.
			o.lastSeenPos = nil
			o.target = nil
			o.sweep = nil
			setState(o, "Look")
			o.lookUntil = t + 3.5
			return
		end
		if o.tac and o.target then
			-- (POLICE_TIERS: a unit that fights as one comes on where they were lost in its own lanes.)
			local to, pace = Cops.Tiers.advance(o, o.target, nil, goal, t)
			moveTo(o, to, pace, t)
			return
		end
		moveTo(o, goal, o.spec.hunt or HUNT, t)
		return
	end
	if st == "Look" then
		stand(o)
		if t >= o.nextTurn then
			o.nextTurn = t + rng:NextNumber(0.9, 1.6)
			local a = rng:NextNumber(0, math.pi * 2)
			face(o, o.root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * 5)
		end
		if t >= o.lookUntil then
			if o.target and o.lastSeenPos and heat[o.target] then
				setState(o, "Hunt") -- (the sweep goes on)
			else
				setState(o, if o.post or t >= u.searchUntil then "Return" else "Walk")
			end
		end
		return
	end
	if st == "Walk" then
		if o.post or t >= u.searchUntil then
			setState(o, "Return")
			return
		end
		local goal = o.points[o.pi]
		if not goal then
			o.pi = 1
			goal = o.points[1]
			if not goal then
				setState(o, "Look")
				o.lookUntil = t + 2
				return
			end
		end
		-- (Stuck, or nowhere to go: the next spot.)
		if (o.root.Position - o.progressPos).Magnitude > 2 then
			o.progressPos, o.progressAt = o.root.Position, t
		end
		local at = flat(goal - o.root.Position).Magnitude < 3 and (not Cops.Indoor.ON or Cops.Indoor.level(o, goal))
		if at or o.noPath or t - o.progressAt > 3.5 then
			o.pi = o.pi % math.max(#o.points, 1) + 1
			o.progressAt = t
			o.noPath = false
			setState(o, "Look")
			o.lookUntil = t + rng:NextNumber(1.6, 3)
			return
		end
		moveTo(o, goal, WALK, t)
		return
	end
	if st == "Return" then
		local home = (o.post or o.door).Position
		if (o.root.Position - o.progressPos).Magnitude > 2 then
			o.progressPos, o.progressAt = o.root.Position, t
		end
		local dist = flat(home - o.root.Position).Magnitude
		if o.post then
			if dist < 2.5 or t - o.progressAt > 8 then
				setState(o, "Post")
				return
			end
			moveTo(o, home, WALK, t)
			return
		end
		-- (Far off, with nobody about: picked up on the way.)
		if dist < 4 or t - o.progressAt > 8 or (dist > 110 and not anyoneNear(o.root.Position, 80)) then
			setState(o, "In")
			Net.Event:FireAllClients("Sfx", "CareerCarDoor", o.root.Position, { Volume = 0.7 })
			o.model:Destroy()
			return
		end
		-- (SPOTLIGHT_PURSUIT: for the doors at a run, after someone in the helicopter's light.)
		moveTo(o, home, if u.chase then o.spec.pursue or PURSUE elseif dist > 60 then HUNT else WALK, t)
		return
	end
	if st == "Post" then
		local post = o.post :: CFrame
		if (o.root.Position - o.progressPos).Magnitude > 2 then
			o.progressPos, o.progressAt = o.root.Position, t
		end
		if flat(post.Position - o.root.Position).Magnitude > 4 and t - o.progressAt < 6 then
			moveTo(o, post.Position, WALK, t)
			return
		end
		stand(o)
		if t >= o.nextTurn then
			o.nextTurn = t + rng:NextNumber(3, 7)
			local look = (post.Rotation * CFrame.Angles(0, rng:NextNumber(-0.7, 0.7), 0)).LookVector
			face(o, o.root.Position + look * 5)
		end
	end
end

-- His gun up while he's after someone wanted (not one who's down: him he cuffs) or a creep's just
-- been in his sights, else put away (Career/Armed: nothing while he's down). After each tick of his.
local debugAim = false -- (night career aim: every officer on his feet holds it up)
local function arm(o: Officer, t: number)
	if o.state == "Dead" or o.state == "In" or not o.model.Parent then
		return
	end
	local p = o.target
	local up = debugAim
		or t - o.creepAt < AIM_AFTER_CREEP
		or (
			p ~= nil
			and wanted[p] == true
			and not p:GetAttribute("CareerDowned")
			and (o.state == "Pursue" or o.state == "Hunt" or o.state == "Look")
		)
	if Cops.Walls.ON then
		-- (COPS_OFF_WALLS: up only at someone he has in sight, held in for one he's lost and at a
		-- door he's opening; where he stands, his body, and his gun's length while it's up, off
		-- every wall.)
		local nav = (o :: any).nav
		local seen = debugAim
			or t - o.creepAt < AIM_AFTER_CREEP
			or (o.state == "Pursue" and t - o.lastSeenAt < Cops.Walls.SEEN and not (nav and nav.gate))
		Armed.aim(o.model, up, nil, not seen)
		-- (Stood, not walking: on his way somewhere he's left to his path. Governed at a walk he
		-- braked at every doorway he came at from one side, and at the door he was about to open.)
		if flat(o.humanoid.WalkToPoint - o.root.Position).Magnitude < 1.5 then
			Cops.Walls.govern(o.model, o.humanoid, o.root, up and seen)
		end
		return
	end
	Armed.aim(o.model, up)
end

-- The units ------------------------------------------------------------------------------------------

-- Where a unit's car pulls up, and the middle of the scene: a strong unit to where the wanted were
-- last seen (when it's fresh enough), a spot call to the road by it, else the house's curb (and
-- the way its lane runs). Its car's own spot there is fleet.spot's, as it pulls out: no two on one.
local function destination(u: Unit): (Vector3?, Vector3?, Vector3?)
	if u.strong then
		local best, bestT = nil, -math.huge
		for p, k in known do
			if wanted[p] and p.Parent and isAlive(p) and now() - k.t < INTEL_AGE and k.t > bestT then
				best, bestT = p, k.t
			end
		end
		if best then
			local pos = known[best].pos
			u.target, u.hunting = pos, best
			return roadPoint(pos) or pos, pos
		end
	end
	local spot = u.spot
	if spot then
		return roadPoint(spot) or spot, spot
	end
	local house = u.house
	local curb = house and (house.curb or house.front)
	if typeof(curb) ~= "CFrame" then
		return nil, nil
	end
	local front = house.front
	return curb.Position,
		if typeof(front) == "CFrame" then front.Position else curb.Position,
		if house.curb then flatUnit(curb.LookVector) else nil
end

-- A call's car, just dispatched: the server time it'd pull up (the response, then the drive by the
-- road it'll take; set again to the real drive when it pulls out).
local function estimate(u: Unit): number?
	local v = u.vehicle
	if not v then
		return nil
	end
	local target, hunting = u.target, u.hunting
	local park = destination(u)
	u.target, u.hunting = target, hunting -- (the hunt's picked for real when it pulls out)
	if not park then
		return nil
	end
	local secs = 0
	for _, leg in outLegs(v, park) do
		local _, length = cumulative(leg.pts)
		secs += legTime(length, leg.speed, leg.accel)
	end
	if u.quick then
		secs = math.min(secs, u.quick.drive) -- (CopTiers' QUICK: its car's sped to be there by then)
	end
	return serverNow() + math.max(0, u.readyAt - now()) + secs
end

-- GameState CareerPoliceETA: the soonest of the calls' cars still on the way (nil: none).
local function publishEta()
	local best: number? = nil
	for _, u in units do
		if u.eta and (u.state == "Wait" or u.state == "Drive") and (best == nil or u.eta < best) then
			best = u.eta
		end
	end
	if best == nil then
		if etaShown ~= nil then
			etaShown = nil
			gs:SetAttribute("CareerPoliceETA", nil)
		end
	elseif etaShown == nil or math.abs(best - etaShown) > 0.4 then
		etaShown = best
		gs:SetAttribute("CareerPoliceETA", best)
	end
end

local function homeState(v: Vehicle): string
	if crewAlive(v) == 0 and v.kind then
		return "Lost"
	elseif not v.kind then
		return "Unused"
	end
	return if station and v.bay and v.model and v.model.Parent then "Parked" else "Away"
end

local function unitTick(u: Unit, t: number, dt: number)
	if u.state == "Station" then
		for _, o in u.officers do
			officerTick(o, t, dt)
			arm(o, t)
		end
		return
	end
	if u.state == "Wait" then
		local v = u.vehicle :: Vehicle
		local want = v.kind or "Cruiser"
		local m = v.model
		-- (A bay's cruiser turns into the SUV while nobody's looking; at the latest, as it pulls out.)
		if m and m:GetAttribute("PoliceKind") ~= want and (t >= u.readyAt or unseen(m:GetPivot().Position)) then
			swapModel(v)
		end
		if t < u.readyAt then
			return
		end
		local park, center, facing = destination(u)
		if not park then
			warn("[Cops] nowhere to send a car")
			u.state = "Done"
			v.state = homeState(v)
			return
		end
		if not v.model then
			swapModel(v)
		end
		local car = v.model :: Model
		-- Its own spot there (fleet.spot: no car on it, none bound for it), kept for it from here.
		local exit, inRoad = exitOf(v), map and map.PoliceIn
		local from = if exit and v.bay then exit.Position elseif typeof(inRoad) == "CFrame" then inRoad.Position else nil
		-- (CopTiers' QUICK: a car that's due in seconds waits HOLD at the most for one in the lot or at
		-- the road's end, here and below, and makes the time up on the road.)
		if
			station
			and v.bay
			and t < u.readyAt + (if u.quick then Cops.Tiers.QUICK.HOLD else fleet.LOT_HOLD)
			and fleet.taken(u, true)
		then
			if u.eta then
				u.eta += dt -- (one's turning round in the lot to back into its bay: out once it's in)
			end
			return
		end
		local at, cross = fleet.spot(car, park, facing, from)
		local legs = outLegs(v, at.Position, at.LookVector)
		local first = legs[1]
		if
			first
			and #first.pts > 1
			and not (station and v.bay)
			and t < u.readyAt + (if u.quick then Cops.Tiers.QUICK.HOLD else fleet.SPAWN_WAIT)
			and not fleet.free(car, CFrame.lookAt(first.pts[1], first.pts[2]), 1)
		then
			car.Parent = nil -- (in on the road, and another car's still at its end: in behind it)
			if u.eta then
				u.eta += dt
			end
			return
		end
		if car.Parent == nil then
			car.Parent = peopleFolder()
		end
		u.car, u.root, u.center, u.park, u.cross = car, car.PrimaryPart, center, at, cross
		if #legs == 0 then
			warn("[Cops] no PoliceIn and no station: can't send a car")
			u.car = nil
			u.state = "Done"
			v.state = homeState(v)
			return
		end
		car:SetAttribute("Lights", true)
		Police.siren(car, true)
		car:SetAttribute("Unit", u.id)
		if u.quick then
			-- (CopTiers' QUICK: the whole way in what's left of its seconds, never slower than it'd go.)
			local way = 0
			for _, leg in legs do
				local _, length = cumulative(leg.pts)
				way += length
			end
			for _, leg in legs do
				leg.speed, leg.accel = Cops.Tiers.pace(
					way,
					math.max(Cops.Tiers.QUICK.LEAST, u.quick.drive - (t - u.readyAt)),
					leg.speed,
					leg.accel
				)
			end
		end
		startDrive(u, legs)
		if station and v.bay then
			u.lot = "out" -- (through the lot: nobody turns round in it till it's out, fleet.taken)
		end
		if u.eta then
			u.eta = etaOf(u) -- (the real drive, now it's begun)
		end
		v.trips += 1
		u.state = "Drive"
		fleet.stamp = -1 -- (its spot's taken from now: the next one out this tick sees it)
		return
	end
	if u.state == "Drive" then
		-- (POLICE_INTERCEPT: its crew sees someone who killed an officer a moment ago: its leg ends
		-- where it can stop for them, and that's where they get out. Career/Intercept.)
		-- (COPS_ANSWER_ATTACKS: or its car's been hit, Career/CopAnswer: it stops for that too.)
		if Cops.Intercept.ON or Cops.Answer.ON then
			Cops.Intercept.watch(u, t)
		end
		if Cops.Spikes.watch(u) then
			return -- (SPIKE_STRIP: over a strip, on its rims: it drives on when Spikes says)
		end
		if drive(u, dt) then
			arrive(u)
		end
		return
	end
	if u.state == "Scene" then
		if u.sirenUntil and t >= u.sirenUntil then
			u.sirenUntil = nil
			if u.car then
				Police.siren(u.car, false)
			end
		end
		if (u :: any).block and (u :: any).block.posted then
			u.arrivedAt = math.max(u.arrivedAt, t - 20) -- (LOCKDOWN: posted for the night, never "long enough")
		end
		local alive, out = 0, 0
		for _, o in u.officers do
			officerTick(o, t, dt)
			arm(o, t)
			if o.state ~= "Dead" then
				alive += 1
				if o.state ~= "In" then
					out += 1
				end
			end
		end
		if t > u.arrivedAt + SCENE_MAX then
			local hard = t > u.arrivedAt + SCENE_HARD
			for _, o in u.officers do
				if o.state ~= "Dead" and o.state ~= "In" and o.state ~= "Return" and (hard or o.state ~= "Pursue") then
					dropCuff(o)
					setState(o, "Return")
				end
			end
			u.redeployTo = nil
		end
		-- (Everyone out, then...)
		if t > u.arrivedAt + 3 and #u.officers > 0 then
			if alive == 0 then
				abandon(u)
			elseif out == 0 then
				if u.redeployTo and u.redeploys < REDEPLOYS and u.car then
					redeploy(u)
				else
					leave(u)
				end
			end
		elseif t > u.arrivedAt + 25 and #u.officers == 0 then
			leave(u) -- (their bodies never loaded)
		end
		return
	end
	if u.state == "Leave" then
		-- (POLICE_INTERCEPT: on its way home too; then it's on a call again, "Drive", from this tick.)
		if (Cops.Intercept.ON or Cops.Answer.ON) and Cops.Intercept.watch(u, t) then
			return
		end
		if drive(u, dt) then
			finish(u)
		end
	end
end

local function activeUnits(): number
	local n = 0
	for _, u in units do
		if not u.station and u.state ~= "Done" and u.state ~= "Abandoned" then
			n += 1
		end
	end
	return n
end

-- Something heard: a shot or a blast within HEAR of officers on foot (they go to look; the
-- station's keep to their grounds), and a call to the spot when nobody went.
local function heard(pos: Vector3, source: Player?, _kind: string)
	local t = now()
	local any, went = false, false
	for _, o in officers do
		if not canTask(o) or (o.root.Position - pos).Magnitude > HEAR then
			continue
		end
		any = true
		o.unit.searchUntil = math.max(o.unit.searchUntil, t + 30)
		if o.state == "Pursue" then
			went = true
			continue
		end
		if o.leash and not inLeash(o.leash, pos) and not (source and wanted[source]) then
			continue
		end
		went = true
		o.target = source
		o.lastSeenPos = clampLeash(o.leash, pos + o.spread * 0.5)
		if o.state ~= "Hunt" then
			setState(o, "Hunt")
		end
	end
	if not any then
		return -- (out of every officer's earshot: nobody heard it, and it's held against nobody)
	end
	crime(source, "firing in earshot of the police")
	if source then
		-- (A blast near them is a call to the spot, not a fight: they fire back only once one of
		-- them is hit, and blastFallback/hurt say who was.)
		intel(source, pos, t)
	end
	if not went then
		Cops.dispatch(pos, "shots", source)
	end
end

-- A grenade's blast that didn't touch the officers itself (Grenades may not know them): killed
-- close in, knocked down and hurt farther out.
local function blastFallback(pos: Vector3, by: Player?)
	local t = now()
	for model, o in officers do
		if not canTask(o) then
			continue
		end
		local d = (o.root.Position - pos).Magnitude
		if d > BLAST_HURT then
			continue
		end
		if Bystanders.isDead(model) then
			died(o, by, pos, nil)
		elseif t - o.lastHurt > 0.6 then
			if d <= BLAST_KILL then
				hurt(o, o.hp, by, pos, nil, "Blast")
			else
				local away = flat(o.root.Position - pos)
				away = if away.Magnitude > 0.1 then away.Unit else Vector3.zero
				if not Bystanders.bonk(model, pos, by, away * 34 + Vector3.new(0, 26, 0)) then
					hurt(o, HURT.Blast, by, pos, nil, "Blast") -- (down already: the bonk didn't land)
				end
			end
		end
	end
end

local STATION_NOISE = { Glass = true, Axe = true, Torch = true, Explosion = true, Gunshot = true }

local function nearStation(pos: Vector3): boolean
	local st = station
	return st ~= nil and (inLeash(st.leash, pos) or houseAt(pos) == st.house)
end

-- The evidence room's door: unlocked, opened, broken or gone since the heist began.
local function watchStation()
	local st = station
	if not st then
		return
	end
	for _, e in st.evidence do
		if e.tripped then
			continue
		end
		local s = e.state
		local locked = if type(s) == "table" then s.locked == true else e.locked
		local open = if type(s) == "table" then s.open == true else e.open
		local broken = (type(s) == "table" and s.broken == true) or e.door.Parent == nil
		if broken or (e.locked and not locked) or (not e.open and open) then
			e.tripped = true
			local at = if e.door:IsA("BasePart")
				then e.door.Position
				elseif e.door:IsA("Model") then e.door:GetPivot().Position
				else st.leash.center
			local who, whoD = nil, 18
			for _, p in survivors() do
				local r = rootOf(p)
				if r and (r.Position - at).Magnitude < whoD then
					who, whoD = p, (r.Position - at).Magnitude
				end
			end
			alarm(at, who)
		end
	end
end

-- The station, if the map has one: its grounds, bays and posts.
local function stationOf(): Station?
	local ps = map and map.PoliceStation
	if type(ps) ~= "table" or type(ps.house) ~= "table" then
		return nil
	end
	local house = ps.house
	local leash: Leash? = nil
	local l = house.leash
	if type(l) == "table" and typeof(l.center) == "Vector3" and type(l.radius) == "number" then
		leash = { center = l.center, radius = l.radius }
	else
		local model = house.model
		if typeof(model) == "Instance" and model:IsA("Model") then
			local box, size = model:GetBoundingBox()
			leash = { center = box.Position, radius = math.max(size.X, size.Z) / 2 + 20 }
		elseif typeof(house.front) == "CFrame" then
			leash = { center = house.front.Position, radius = 60 }
		end
	end
	if not leash then
		return nil
	end
	local bays = {}
	for _, b in (if type(ps.bays) == "table" then ps.bays else {}) :: { any } do
		if typeof(b) == "CFrame" then
			table.insert(bays, b)
		end
	end
	local unit: Unit = {
		id = 0,
		vehicle = nil,
		station = true,
		strong = false,
		house = house,
		spot = nil,
		why = "station",
		target = nil,
		hunting = nil,
		suspects = {},
		center = leash.center,
		state = "Station",
		readyAt = 0,
		car = nil,
		root = nil,
		legs = {},
		route = nil,
		cum = nil,
		length = 0,
		reverse = false,
		speed = DRIVE_SPEED,
		accel = DRIVE_ACCEL,
		t0 = 0,
		lastSync = 0,
		arrivedAt = now(),
		searchUntil = math.huge,
		redeployTo = nil,
		redeploys = 0,
		officers = {},
		eta = nil,
		sirenUntil = nil,
		prompts = {},
	}
	local evidence = {}
	for i, door in house.doors or {} do
		if typeof(door) == "Instance" and door:GetAttribute("Kind") == "Evidence" then
			local s = (house.doorStates or {})[i]
			table.insert(evidence, {
				door = door,
				state = s,
				locked = type(s) == "table" and s.locked == true,
				open = type(s) == "table" and s.open == true,
				tripped = false,
			})
		end
	end
	local lb = house.lobby
	return {
		house = house,
		bays = bays,
		exit = if typeof(ps.exit) == "CFrame" then ps.exit else nil,
		leash = leash,
		unit = unit,
		alarmed = false,
		called = false,
		evidence = evidence,
		lobby = if type(lb) == "table"
				and typeof(lb.cf) == "CFrame"
				and typeof(lb.size) == "Vector3"
			then { cf = lb.cf, size = lb.size }
			else nil,
	}
end

-- Public -------------------------------------------------------------------------------------------------

function Cops.Weight.one(house: any, why: string?, who: Player?): boolean
	if gs:GetAttribute("CareerTownBuilding") then
		return false -- (a new town going up: its roads aren't all there yet)
	end
	if gs:GetAttribute("CareerBrawl") then
		return false -- (a town brawl, Career/Brawl: nobody's coming)
	end
	local reason = why or "911"
	local spot: Vector3? = nil
	if typeof(house) == "Vector3" then
		spot, house = house, nil
	elseif type(house) == "string" then
		house = houseById(house)
	end
	if house ~= nil and type(house) ~= "table" then
		return false
	end
	if house == nil and spot == nil then
		return false
	end
	-- Who the caller saw (a resident's intruder, a guard's target, whoever fired): theirs to answer
	-- for when slate.named says so. A call about someone the police have had since (arrested or
	-- dead, or just let go at the truck) is old news, and no car comes for it unless somebody
	-- else is there.
	local front = house and house.front
	local at = spot or (if typeof(front) == "CFrame" then front.Position else nil)
	local theirs = slate.named(who, at, house)
	if theirs then
		crime(who, "named by a call (" .. reason .. ")")
	elseif slate.gone(who) and not slate.others(at, who, REPORT_NEAR) then
		return false
	end
	local t = now()
	-- (A unit's already coming or there: it stays longer. Not a heavy call's later pairs, Cops.Weight.)
	-- (Nor SPOTLIGHT_PURSUIT's extra pair, Career/Pursuit: more of them, to where units already are.)
	if
		reason ~= "backup"
		and reason ~= "swat"
		and reason ~= "spotlight"
		and reason ~= "lockdown" -- (nor a lockdown's wave, Career/Lockdown: sent to them wherever they are)
		and not (Cops.Weight.now and Cops.Weight.now.more)
	then
		for _, u in units do
			if not u.station and (u.state == "Wait" or u.state == "Drive" or u.state == "Scene") then
				local same = (house ~= nil and u.house == house)
					or (spot ~= nil and u.center ~= nil and flat(u.center - spot).Magnitude < HEAR)
				if same then
					u.searchUntil = math.max(u.searchUntil, t + 30)
					if theirs and who then
						u.suspects[who] = true
					end
					return true
				end
			end
		end
	end
	ensurePool()
	local strong = killed > 0 or (Cops.Weight.now ~= nil and Cops.Weight.now.tier >= 2) -- (Cops.Weight: a shop's call and up)
	-- (POLICE_TIERS: a heavy tier's own trucks, and only so many of them out at once. Career/CopTiers.)
	local v = if Cops.Tiers.ON then Cops.Tiers.pick(pool, strong, pickVehicle, reason) else pickVehicle(strong)
	if not v then
		return false -- (every car's out, or its crew is dead)
	end
	if not v.kind then
		v.kind = if strong then "SUV" else "Cruiser"
		-- (POLICE_TIERS: outfitted for its tier, each with his own gun. Career/CopTiers.)
		v.crew = if Cops.Tiers.ON then Cops.Tiers.crew(v) else makeCrew(v.kind :: string)
	end
	v.state = "Out"
	nextId += 1
	local fromBay = station ~= nil and v.bay ~= nil
	local r = if fromBay then RESPONSE_STATION else RESPONSE
	-- (Career/CopTiers' QUICK, the owner 2026-12-15: once the police have been after someone tonight a
	-- call's car is there in 15 seconds (5 to 15 by the distance till 2026-12-18: QUICK.FLAT). nil: as ever.)
	local quick = if Cops.Tiers.ON
			and reason ~= "debug"
			and reason ~= "swat"
		then Cops.Tiers.quick(
			at,
			if station
				then station.leash.center
				elseif map and typeof(map.PoliceIn) == "CFrame" then map.PoliceIn.Position
				else nil,
			map and map.Houses
		)
		else nil
	local u: Unit = {
		id = nextId,
		vehicle = v,
		station = false,
		strong = v.kind == "SUV",
		house = house,
		spot = spot,
		why = reason,
		target = nil,
		hunting = nil,
		suspects = if theirs and who then { [who] = true } else {},
		center = at,
		state = "Wait",
		readyAt = t + (if reason == "debug" or reason == "swat"
			then 2
			elseif quick then quick.wait
			else rng:NextNumber(r[1], r[2])),
		quick = quick,
		calledAt = t,
		car = nil,
		root = nil,
		legs = {},
		route = nil,
		cum = nil,
		length = 0,
		reverse = false,
		speed = DRIVE_SPEED,
		accel = DRIVE_ACCEL,
		t0 = 0,
		lastSync = 0,
		arrivedAt = 0,
		searchUntil = t + 1e6,
		redeployTo = nil,
		redeploys = 0,
		officers = {},
		eta = nil,
		sirenUntil = nil,
		prompts = {},
	}
	table.insert(units, u)
	u.eta = estimate(u) -- (client Career/Heat: "Police on the way · 0:42")
	publishEta()
	if
		(reason == "911" or reason == "guard" or reason == "debug")
		and (reason == "debug" or t - calledAt >= CALLED_GAP)
	then
		calledAt = t
		notifyAll("Someone called the police.")
	end
	if Cops.Tiers.ON then
		-- (Career/Squads' PAIRS, the owner 2026-12-15: "each cop response unit comes with about 8
		-- members ... so two armored trucks per response level": this call's second car, behind it.)
		Cops.Tiers.Squads.paired(u, house or spot, who)
	end
	return true
end

-- The row of Cops.Weight for a call to `house` (nil: a Home's, or one that isn't a call of its own).
function Cops.Weight.of(house: any, why: string?): { tier: number, pairs: number }?
	if not Cops.Weight.ON or not Cops.Tiers.ON or why == "backup" or why == "swat" then
		return nil
	end
	if type(house) == "string" then
		house = houseById(house)
	end
	local kind = if type(house) == "table" then Cops.Weight.OF[house.kind] else nil
	return if kind then Cops.Weight.ROWS[kind] else nil
end

-- A call. A Home's goes straight out; a Shop's or a Bank's goes out with its tier held as the
-- least that answers (CopTiers.atLeast, for these picks only) and, for a row of more pairs than
-- one, the rest behind the first when the first is new (a call to where units already are sends
-- nothing more, as ever).
function Cops.dispatch(house: any, why: string?, who: Player?): boolean
	local w = if Cops.Weight.now then nil else Cops.Weight.of(house, why)
	if not w then
		return Cops.Weight.one(house, why, who)
	end
	local n = #units
	Cops.Weight.now = { tier = w.tier, pairs = w.pairs }
	Cops.Tiers.atLeast(w.tier)
	local ok, sent = pcall(Cops.Weight.one, house, why, who)
	if ok and sent and #units > n then
		for i = 2, w.pairs do
			local from = #units
			Cops.Weight.now.more = true
			local fine, err = pcall(Cops.Weight.one, house, why, who)
			if not fine then
				warn("[Cops] a heavy call's next pair: " .. tostring(err))
			end
			for j = from + 1, #units do
				local u = units[j]
				u.readyAt += Cops.Weight.GAP * (i - 1)
				if u.eta then
					u.eta += Cops.Weight.GAP * (i - 1)
				end
			end
		end
		publishEta()
	end
	Cops.Weight.now = nil
	Cops.Tiers.atLeast(nil)
	if not ok then
		error(sent, 0)
	end
	return sent
end

-- A gunshot (or anything that loud) near officers: they come to look, and stay longer. On the
-- station's grounds (a camera, a guard...), the station's alarm.
function Cops.alert(pos: Vector3, player: Player?)
	if typeof(pos) ~= "Vector3" or gs:GetAttribute("CareerBrawl") then -- (a town brawl: nobody hears)
		return
	end
	-- (Theirs only if they could have made it just now, slate.fired: Grenades calls this for every
	-- blast, a car their old fire cooked included. Held against them once an officer hears it.)
	local who = slate.fired(pos, player)
	if nearStation(pos) then
		alarm(pos, who)
	end
	heard(pos, who, "Alert")
end

-- A camera or a guard saw someone at `pos` in `house` (P's Cameras / Guards).
function Cops.alarm(house: any, pos: Vector3, who: Player?)
	if type(house) == "string" then
		house = houseById(house)
	end
	if typeof(pos) ~= "Vector3" or gs:GetAttribute("CareerBrawl") then -- (a town brawl: nobody's watching)
		return
	end
	-- (Who they saw: theirs to answer for when slate.named says so; old news, and nothing to go and
	-- look at, if the police have had them since.)
	if slate.gone(who) then
		return
	end
	-- (A visitor in the station's lobby is nobody's to report: slate.visiting.)
	if typeof(who) == "Instance" and who:IsA("Player") and slate.visiting(who, pos) then
		return
	end
	local player = if slate.named(who, pos, house) then who else nil
	crime(player, "seen by a camera or a guard")
	local st = station
	if st and (house == st.house or (type(house) == "table" and house.kind == "Police")) then
		alarm(pos, player)
		return
	end
	for _, u in units do
		if u.state == "Scene" and u.house == house then
			for _, o in u.officers do
				if canTask(o) and o.state ~= "Pursue" then
					o.target = player
					o.lastSeenPos = pos + o.spread * 0.5
					if o.state ~= "Hunt" then
						setState(o, "Hunt")
					end
				end
			end
		end
	end
end

Cops.cameraAlert = Cops.alarm -- (P's Cameras look for this name)

-- Another part's blow on an officer (Tools' axe, Grenades, a guard...). True if `model` is one.
function Cops.hurt(model: Model, damage: number, by: Player?, from: Vector3?, cause: string?): boolean
	local o = officers[model]
	if not o then
		-- (LOCKDOWN's jetpack officers aren't this file's: Career/Lockdown says if it's one.)
		return Cops.Tiers.ON and Cops.Tiers.Lockdown.hurt(model, damage, by, from, cause)
	end
	hurt(o, damage, by, from or o.root.Position, nil, cause or "Hit")
	return true
end

-- Whether `player` at `pos` is a visitor in the station's public lobby, left be (slate.visiting;
-- P's Cameras ask, so the lobby's camera doesn't chirp at one).
function Cops.visiting(player: Player, pos: Vector3): boolean
	return typeof(player) == "Instance"
		and player:IsA("Player")
		and typeof(pos) == "Vector3"
		and slate.visiting(player, pos)
end

function Cops.isOfficer(model: Instance): boolean
	return typeof(model) == "Instance" and model:IsA("Model") and officers[model] ~= nil
end

function Cops.isWanted(player: Player): boolean
	return wanted[player] == true
end

function Cops.lastKnown(player: Player): Vector3?
	local k = known[player]
	return if k then k.pos else nil
end

function Cops.active(): number
	return activeUnits()
end

function Cops.pool(): { { [string]: any } }
	local rows = {}
	for _, v in pool do
		table.insert(rows, {
			id = v.id,
			kind = v.kind or "-",
			state = v.state,
			crew = #v.crew,
			alive = crewAlive(v),
			trips = v.trips,
			bay = v.bay ~= nil,
		})
	end
	return rows
end

-- The street lights' spots (out.StreetLights), for who's in the dark.
local function readLamps()
	table.clear(lamps)
	for _, l in (map and map.StreetLights) or {} do
		if typeof(l) == "Instance" and l:IsA("BasePart") then
			table.insert(lamps, l.Position)
		end
	end
end

function Cops.clear()
	token += 1
	for _, o in officers do
		dropCuff(o)
	end
	for _, u in units do
		u.state = "Done"
	end
	table.clear(units)
	for _, v in pool do
		if v.model then
			v.model:Destroy()
			v.model = nil
		end
	end
	table.clear(pool)
	station = nil
	table.clear(officers)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("CareerCuffing", nil)
		clearHeat(p)
	end
	table.clear(wanted)
	table.clear(cleared) -- (a new night: nobody's done time yet)
	for _, list in slate do
		if type(list) == "table" then
			table.clear(list)
		end
	end
	table.clear(known)
	table.clear(heat)
	table.clear(seenAt)
	for _, fc in stolenCars do
		pcall(fc.destroy) -- (Session's FreeCar.stopAll has them at 7 am too)
	end
	table.clear(stolenCars)
	etaShown = nil
	gs:SetAttribute("CareerPoliceETA", nil)
	gs:SetAttribute("CareerPoliceHere", nil)
	killed = 0
	lastBlast = nil
	if Cops.Tiers.ON then
		Cops.Tiers.clear()
	end
	Cops.Intercept.clear()
	Cops.Pursuit.clear()
	Cops.VsMonsters.clear()
	Cops.Answer.clear()
	Bystanders.clear(GROUP)
	if folder then
		folder:Destroy()
		folder = nil
	end
	if ownWounds then
		local ok, err = pcall(Wounds.clear)
		if not ok then
			warn("[Cops] Wounds.clear: " .. tostring(err))
		end
	end
end

-- A new town in the same `out` (docs/CAREER.md, phase 2d: after every part's clear(), the old town
-- gone): no unit, car, post or body of the old one's left, and the road graph and the lamps are
-- the new town's. (The station, its bays and its evidence doors are read again at start.)
function Cops.rebuild(out: any?)
	if type(out) == "table" then
		map = out
	end
	Cops.clear()
	readLamps()
	buildGraph()
	bodiesCache, bodiesAt = {}, -1
	seeCache, seeAt = {}, -1
end

-- A heist starts: tonight's pool (parked in the station's bays, nose out) and the posted officers.
function Cops.start(out: any?)
	Cops.clear()
	if ownWounds then
		local ok, err = pcall(Wounds.start, out) -- (tonight's plates)
		if not ok then
			warn("[Cops] Wounds.start: " .. tostring(err))
		end
	end
	if type(out) == "table" and out ~= map then
		map = out
		buildGraph()
	end
	station = stationOf()
	ensurePool()
	if Cops.Tiers.ON then
		Cops.Tiers.start()
	end
	local st = station
	if st then
		for i, v in pool do
			v.bay = st.bays[i]
			if v.bay then
				swapModel(v)
			end
		end
		table.insert(units, st.unit)
		local looks = Police.looks("Patrol")
		for _, post in st.house.posts or {} do
			if typeof(post) == "CFrame" then
				task.spawn(function()
					spawnOfficer(
						st.unit,
						{ look = looks[rng:NextInteger(1, #looks)], hp = SPECS.Station.hp, dead = false },
						"Station",
						post,
						{},
						post
					)
				end)
			end
		end
	end
end

-- Called off: the one its call was about is in cuffs (or dead) and nobody else is there. A car
-- that hasn't pulled out stays home; one on the road turns for home, lights and siren off.
function slate.standDown(u: Unit)
	if (u :: any).block then
		return -- (LOCKDOWN: a roadblock's car isn't called off: it looks, and goes back to its place)
	end
	u.eta = nil
	u.hunting, u.target, u.redeployTo = nil, nil, nil
	if u.state == "Wait" then
		u.state = "Done"
		if u.vehicle then
			u.vehicle.state = homeState(u.vehicle)
		end
		return
	end
	local car = u.car
	if u.state ~= "Drive" or not car or not car.Parent then
		return
	end
	u.state = "Leave"
	Cops.Intercept.off(u) -- (POLICE_INTERCEPT: called off, it goes home whoever it passes)
	car:SetAttribute("Lights", false)
	Police.siren(car, false)
	u.sirenUntil = nil
	startDrive(u, homeLegs(u)) -- (from where it is on the road: the same drive home as from a scene)
end

-- A survivor died (a catch, a round, anything) or came back: nobody's still cuffing them, nobody's
-- going to where they were last seen, a car that was only after them packs up and goes, and one
-- still on its way for them alone is called off (slate.standDown).
local function letGo(player: Player)
	local involved: { [Unit]: boolean } = {}
	for _, o in officers do
		local was = o.target == player or (o.cuff ~= nil and o.cuff.player == player)
		if o.cuff and o.cuff.player == player then
			dropCuff(o)
		end
		if o.target == player then
			-- (In any state: a hunt or a sweep for them is over too, and where they were last seen is
			-- nothing to go on now.)
			o.target = nil
			o.sweep = nil
			o.lastSeenPos = nil
			if o.state == "Pursue" or o.state == "Hunt" then
				setState(o, if o.post then "Return" else "Walk")
			end
		end
		if was and o.state ~= "Dead" then
			involved[o.unit] = true
		end
	end
	for _, u in units do
		if u.suspects[player] then
			u.suspects[player] = nil
			involved[u] = true
		end
		if u.hunting == player then
			u.hunting = nil
			u.target = nil -- (pulling up, it's a look round, not a hunt)
			u.redeployTo = nil
			involved[u] = true
		end
	end
	local othersWanted = false
	for p in wanted do
		if p ~= player and p.Parent and isAlive(p) then
			othersWanted = true
		end
	end
	for u in involved do
		if u.station or next(u.suspects) ~= nil or busyWithOther(u, player) then
			continue -- (somebody else it's there for)
		end
		if u.state == "Scene" then
			wrapUp(u)
		elseif
			(u.state == "Wait" or u.state == "Drive")
			and not othersWanted
			and not slate.others(u.center, player, REPORT_NEAR)
		then
			slate.standDown(u)
		end
	end
end

-- A life gone (shot down, arrested): the heat's off them. Back on their feet they're a new face
-- to the police until they do something again (no shooting them down at the truck, and no
-- cuffing them on sight: `cleared`), and unseen for RESPAWN_GRACE from now (slate.grace).
local function forget(player: Player)
	wanted[player] = nil
	known[player] = nil
	cleared[player] = true
	clearHeat(player)
	slate.grace[player] = now() + RESPAWN_GRACE
	slate.at[player] = now()
	slate.loud[player], slate.why[player] = nil, nil -- (what they fired before doesn't count now)
	slate.barred[player] = nil -- (and the station's lobby is theirs to walk into again)
	Cops.Intercept.forget(player) -- (POLICE_INTERCEPT: nor does a car stop for the officer they killed)
	for _, o in officers do
		if o.bonkedBy == player then
			o.bonkedBy = nil -- (he gets up to his rounds, not after the new face)
		end
	end
end

function Cops.onPlayerDied(player: Player)
	letGo(player)
	forget(player)
	if ownWounds then
		pcall(Wounds.onPlayerDied, player)
	end
end

function Cops.onPlayerRespawned(player: Player)
	letGo(player)
	forget(player) -- (the grace starts again from here: on their feet at the truck)
	if ownWounds then
		pcall(Wounds.onPlayerRespawned, player)
	end
end

local function poolText(): string
	local parts = {}
	for _, v in pool do
		table.insert(
			parts,
			string.format(
				"V%d %s %s %d/%d%s",
				v.id,
				v.kind or "-",
				v.state,
				crewAlive(v),
				#v.crew,
				if v.bay then " (bay)" else ""
			)
		)
	end
	return string.format(
		"%s · officers killed tonight %d · strong units %s · station %s",
		if #parts > 0 then table.concat(parts, " · ") else "no pool yet",
		killed,
		if killed > 0 then "on" else "off",
		if station then (if station.alarmed then "alarmed" else "quiet") else "none"
	)
end

local function wantedText(): string
	local w = {}
	for p in wanted do
		local k = known[p]
		table.insert(w, if k then string.format("%s (seen %.0fs ago)", p.Name, now() - k.t) else p.Name)
	end
	local h = {}
	for p, untilT in heat do
		table.insert(h, string.format("%s %.0fs", p.Name, untilT - serverNow()))
	end
	return (if #w > 0 then "wanted: " .. table.concat(w, ", ") else "nobody wanted")
		.. (if #h > 0 then " · after: " .. table.concat(h, ", ") else "")
end

function Cops.describe(): string
	local lines = {}
	for _, u in units do
		local os_ = {}
		for _, o in u.officers do
			table.insert(
				os_,
				string.format("%s hp%g%s", o.state, o.hp, if o.target then " → " .. o.target.Name else "")
			)
		end
		local what = if u.station
			then "station"
			else string.format(
				"#%d V%d %s %s%s",
				u.id,
				if u.vehicle then u.vehicle.id else 0,
				if u.vehicle then u.vehicle.kind or "-" else "-",
				if u.house then tostring(u.house.id) else "spot",
				if u.target then " (hunt)" else ""
			)
		-- (A call's car: why it was called, and how long it had been called when it pulled up.)
		local timing = if u.station or not u.calledAt
			then ""
			elseif u.took then string.format(" (%s, there %.1f s after its call)", tostring(u.why), u.took)
			else string.format(" (%s, called %.1f s ago)", tostring(u.why), now() - u.calledAt)
		table.insert(lines, string.format("%s %s%s [%s]", what, u.state, timing, table.concat(os_, ", ")))
	end
	return (if #lines > 0 then table.concat(lines, " · ") else "no units") .. " · " .. wantedText()
end

-- Night debug (`career <sub>`): call [H1] (the nearest house without one) sends a car now-ish;
-- cops lists the units; pool the night's vehicles; wanted [off] makes you wanted (or not);
-- swat sends a strong unit to hunt you; aim [off] has every officer hold his gun up (or not);
-- police says what they have on you; arrest [hot] cuffs you now and says it before and after;
-- cuff [n|win|reset|state] has the nearest officer start cuffing you (the struggle, to mash out of);
-- burn has an old fire of yours hurt the nearest officer; cleared [on|off] sets the slate.
function Cops.debug(d: { [string]: any })
	d.call = function(player: Player, id: any): string
		local house = if id then houseById(tostring(id)) else nil
		if not house then
			local r = rootOf(player) or (player.Character and player.Character.PrimaryPart)
			if r then
				house = nearestHouse(r.Position, math.huge)
			end
		end
		if not house then
			return "no house"
		end
		return if Cops.dispatch(house, "debug")
			then "called the police to " .. tostring(house.id)
			else "nothing left to send · " .. poolText()
	end
	-- career weight: what a call sends by the place's kind (Cops.Weight), and what's out now.
	d.weight = function(): string
		local rows = {}
		for _, k in { "Shop", "Bank" } do
			local w = Cops.Weight.ROWS[k]
			table.insert(rows, string.format("%s tier %d and up, %d vehicles", k, w.tier, w.pairs * 2))
		end
		local out: { [string]: number } = {}
		for _, u in units do
			if not u.station then
				local h = if u.house then tostring(u.house.id) else "a spot"
				local key = string.format("%s: tier %d %s", h, u.vehicle.tier or 1, tostring(u.vehicle.kind))
				out[key] = (out[key] or 0) + 1
			end
		end
		local list = {}
		for key, c in out do
			table.insert(list, string.format("%s ×%d", key, c))
		end
		table.sort(list)
		return string.format(
			"weight %s · Home as ever (two patrol cars) · %s · out now: %s",
			if Cops.Weight.ON then "on" else "off",
			table.concat(rows, " · "),
			if #list > 0 then table.concat(list, ", ") else "nothing"
		)
	end
	d.cops = function(player: Player, arg: any): string
		-- (career cops indoor ...: Career/CopsIndoor's test bench.)
		if string.sub(string.lower(tostring(arg or "")), 1, 6) == "indoor" then
			return Cops.Indoor.debug(player, arg)
		end
		-- (career cops walls [on|off]: Career/CopsWalls.)
		if string.sub(string.lower(tostring(arg or "")), 1, 5) == "walls" then
			return Cops.Walls.debug(arg)
		end
		return Cops.describe()
	end
	-- career cleared [on|off]: served their time (arrested: left be till a crime), and whether
	-- where they stand counts as caught at it.
	d.cleared = function(player: Player, arg: any): string
		local a = string.lower(tostring(arg or ""))
		if a == "on" then
			cleared[player] = true
		elseif a == "off" then
			cleared[player] = nil
		end
		local r = rootOf(player)
		return string.format(
			"cleared %s · in a house %s · carrying %s",
			tostring(cleared[player] == true),
			tostring(r ~= nil and houseAt(r.Position) ~= nil),
			tostring(player:GetAttribute("CarryingHeavy") == true)
		)
	end
	-- career police: what the police have on you. The slate (cleared, how long ago it was wiped,
	-- the grace left, what last put them on you again), wanted and the HUD's, where they think you
	-- are, every officer after you (and how far the spot he's going to is from you) and every unit
	-- hunting you or called out for you.
	d.police = function(player: Player): string
		local t = now()
		local r = rootOf(player)
		local k = known[player]
		local after = {}
		for _, o in officers do
			local his = o.target == player or (o.cuff ~= nil and o.cuff.player == player)
			if his and o.state ~= "Dead" and o.state ~= "In" then
				local spot = o.lastSeenPos
				table.insert(
					after,
					string.format(
						"%s %.0fst off%s",
						o.state,
						if r then (o.root.Position - r.Position).Magnitude else -1,
						if spot and r
							then string.format(", going %.0fst from you", (spot - r.Position).Magnitude)
							else ""
					)
				)
			end
		end
		local mine, out, coming = {}, 0, 0
		for _, u in units do
			if u.station or u.state == "Done" or u.state == "Abandoned" then
				continue
			end
			out += 1
			if u.state == "Wait" or u.state == "Drive" then
				coming += 1
			end
			if u.hunting == player or u.suspects[player] then
				table.insert(
					mine,
					string.format("#%d %s%s", u.id, u.state, if u.hunting == player then " hunting" else " called")
				)
			end
		end
		local wiped = slate.at[player]
		local heatLeft = (heat[player] or 0) - serverNow()
		-- (The station: its alarm, and what you are to it where you stand: slate.visiting.)
		local stn = station
		local where = if not stn
			then "none"
			else (if stn.alarmed then "alarm up" else "quiet") .. (if not stn.lobby
				then ""
				elseif r and slate.visiting(player, r.Position) then ", you're a visitor in its lobby"
				elseif r and slate.inLobby(r.Position) then ", you're in its lobby and no visitor"
					.. (if slate.barred[player] then " (its alarm went up on you)" else "")
				elseif r and houseAt(r.Position) == stn.house then ", you're inside, past the lobby"
				else ", you're not in it")
		return string.format(
			"%s · cleared %s%s · grace %.0fs · wanted %s · HUD wanted %s · last known %s · put on you by: %s"
				.. " · fired %s · officers after you %d%s · units for you %d%s · units out %d (%d on the way)"
				.. " · station %s",
			if isAlive(player) then "alive" else "not alive",
			tostring(cleared[player] == true),
			if wiped then string.format(" (slate wiped %.0fs ago)", t - wiped) else "",
			math.max(0, (slate.grace[player] or 0) - t),
			tostring(wanted[player] == true),
			if heatLeft > 0 then string.format("%.0fs", heatLeft) else "no",
			if k and r
				then string.format("%.0fst from you, %.0fs old", (k.pos - r.Position).Magnitude, t - k.t)
				elseif k then "yes"
				else "none",
			slate.why[player] or "nothing",
			if slate.loud[player] then string.format("%.0fs ago", t - slate.loud[player]) else "never",
			#after,
			if #after > 0 then " [" .. table.concat(after, "; ") .. "]" else "",
			#mine,
			if #mine > 0 then " [" .. table.concat(mine, ", ") .. "]" else "",
			out,
			coming,
			where
		)
	end
	-- career arrest [hot]: the cuffs, now, by the nearest officer on his feet (or nobody's, with none
	-- out), and what the police had on you before and half a second after (career police). "hot":
	-- first everything on you (wanted, the HUD's, a last-known spot, every officer out after you,
	-- every car out hunting you), so there's a slate to wipe. Run career police again at the truck.
	d.arrest = function(player: Player, arg: any): string
		local r = rootOf(player)
		if not r or not isAlive(player) then
			return "not on your feet"
		end
		local t = now()
		local best: Officer?, bestD = nil, math.huge
		for _, o in officers do
			if canTask(o) then
				local dd = (o.root.Position - r.Position).Magnitude
				if dd < bestD then
					best, bestD = o, dd
				end
			end
		end
		if string.lower(tostring(arg or "")) == "hot" then
			cleared[player] = nil
			wanted[player] = true
			spotted(player)
			known[player] = { pos = r.Position, t = t }
			for _, o in officers do
				if canTask(o) and not o.post then
					pursue(o, player, r.Position, t)
				end
			end
			for _, u in units do
				if not u.station then
					u.hunting, u.target = player, r.Position
					u.suspects[player] = true
				end
			end
		end
		local before = d.police(player)
		arrest(best or ({ unit = {} } :: any), player)
		task.wait(0.5)
		return string.format(
			"arrested by %s · BEFORE: %s · AFTER: %s",
			if best then string.format("an officer %.0fst off", bestD) else "nobody (no officer out)",
			before,
			d.police(player)
		)
	end
	-- career cuff [n | win | reset | state]: the nearest officer on his feet is stood in front of you
	-- with the cuffs going on, now, whatever he had on you (none out: career call, and wait for the
	-- car). Mash Space to tear free, or don't and be arrested. n: first as if you'd torn free n times
	-- already this job (a longer bar: 3 is the fourth time). win: the bar filled as if you'd mashed
	-- it (the escape, from here). reset: no escapes behind you and no grace. state: the struggle,
	-- the escapes so far, what the next bar would take.
	d.cuff = function(player: Player, arg: any): string
		local a = string.lower(tostring(arg or ""))
		local function state(): string
			local fight = slate.tussle[player]
			local by = 0
			for _, o in officers do
				if o.cuff and o.cuff.player == player then
					by += 1
				end
			end
			local breaks = slate.breaks[player] or 0
			return string.format(
				"cuffs on: %s (%d officer%s, CareerCuffing %s) · %s · torn free %d time%s this job"
					.. " · the next bar: %d presses in %gs, one officer · no cuffs for another %.1fs",
				if by > 0 then "yes" else "no",
				by,
				if by == 1 then "" else "s",
				tostring(player:GetAttribute("CareerCuffing") == true),
				if fight
					then string.format("bar %d/%d, %.1fs in", fight.presses, fight.need, now() - fight.t0)
					else "no struggle",
				breaks,
				if breaks == 1 then "" else "s",
				CUFF_MASH + CUFF_MASH_MORE * breaks,
				CUFF_FIGHT,
				math.max(0, (slate.loose[player] or 0) - now())
			)
		end
		if a == "state" then
			return state()
		elseif a == "reset" then
			slate.breaks[player], slate.loose[player] = nil, nil
			return state()
		elseif a == "win" then
			local fight = slate.fighting(player)
			if not fight then
				return "no struggle to win (career cuff first) · " .. state()
			end
			fight.presses = fight.need
			slate.breakFree(player)
			return "torn free · " .. state()
		end
		local r = rootOf(player)
		if not r or not isAlive(player) then
			return "not on your feet"
		elseif seated(player) then
			return "not in a car: get out first"
		end
		if tonumber(a) then
			slate.breaks[player] = math.max(0, math.floor(tonumber(a) :: number))
		end
		-- (One of the station's keeps to its grounds: only for someone on them, or wanted.)
		local best: Officer?, bestD = nil, math.huge
		for _, o in officers do
			if
				canTask(o)
				and not Bystanders.isDown(o.model)
				and (not o.leash or wanted[player] or inLeash(o.leash, r.Position))
			then
				local dd = (o.root.Position - r.Position).Magnitude
				if dd < bestD then
					best, bestD = o, dd
				end
			end
		end
		if not best then
			return "no officer on his feet to do it (career call, then again once the car's there) · " .. state()
		end
		local t = now()
		local spot = r.Position + flatUnit(r.CFrame.LookVector) * 2.2
		dropCuff(best)
		best.root.CFrame = CFrame.lookAt(spot, Vector3.new(r.Position.X, spot.Y, r.Position.Z))
		best.holdUntil = 0
		slate.loose[player] = nil
		pursue(best, player, r.Position, t)
		slate.grab(best, player, t)
		return string.format("an officer (he was %.0fst off) has the cuffs on you · %s", bestD, state())
	end
	-- career burn: the nearest officer on his feet takes a point of fire as from a patch of yours
	-- under him (an old fire's hit: from his spot, not from your hands), and whether that was held
	-- against you. Cleared and more than HANDS from him it shouldn't be; not cleared, or right by
	-- him, it is.
	d.burn = function(player: Player): string
		local r = rootOf(player)
		local best: Officer?, bestD = nil, math.huge
		for _, o in officers do
			if canTask(o) and r then
				local dd = (o.root.Position - r.Position).Magnitude
				if dd < bestD then
					best, bestD = o, dd
				end
			end
		end
		if not best then
			return "no officer out (career call)"
		end
		local was = cleared[player] == true
		hurt(best, 1, player, best.root.Position, nil, "Flame")
		task.wait(LOUD_LAG + 0.1)
		return string.format(
			"an officer %.0fst off burnt (hp %g) · you were %s · held against you: %s · %s",
			bestD,
			best.hp,
			if was then "cleared" else "not cleared",
			tostring(wanted[player] == true),
			d.police(player)
		)
	end
	d.pool = function(): string
		ensurePool()
		return poolText()
	end
	d.wanted = function(player: Player, arg: any): string
		local a = string.lower(tostring(arg or ""))
		if a == "off" or a == "clear" or a == "no" or a == "0" then
			wanted[player] = nil
			known[player] = nil
			clearHeat(player)
		elseif a ~= "list" then
			wanted[player] = true
			spotted(player) -- (the HUD's countdown and the chase cue: client Career/Heat)
			local r = rootOf(player)
			if r then
				known[player] = { pos = r.Position, t = now() }
			end
		end
		return wantedText()
	end
	d.swat = function(player: Player): string
		local r = rootOf(player) or (player.Character and player.Character.PrimaryPart)
		if not r then
			return "no character"
		end
		killed = math.max(killed, 1)
		wanted[player] = true
		known[player] = { pos = r.Position, t = now() }
		return if Cops.dispatch(r.Position, "swat")
			then "a strong unit's on its way · " .. poolText()
			else "nothing left to send · " .. poolText()
	end
	-- backup [H1]: one more car to that house (the nearest) in a couple of seconds, whatever's
	-- there or coming already: each pulls up on a spot of its own (copcar says how clear).
	-- `career call911 [house]`: as a resident's call, with the real response (its wait and drive, or
	-- CopTiers' QUICK once the police have been after someone tonight): which, and when it's due.
	d.call911 = function(player: Player, id: any): string
		local house = if id then houseById(tostring(id)) else nil
		if not house then
			local r = rootOf(player) or (player.Character and player.Character.PrimaryPart)
			house = if r then nearestHouse(r.Position, math.huge) else nil
		end
		if not house then
			return "no house"
		end
		local before = #units
		if not Cops.dispatch(house, "911") then
			return "nothing left to send · " .. poolText()
		end
		local u = units[#units]
		if #units == before or not u then
			return "a car's already on it for " .. tostring(house.id)
		end
		return string.format(
			"called the police to %s · %s · moves in %.1f s · due in %.1f s",
			tostring(house.id),
			if u.quick
				then string.format("quick (%.1f s wait + %.1f s drive)", u.quick.wait, u.quick.drive)
				else "the usual response",
			u.readyAt - now(),
			if u.eta then u.eta - serverNow() else -1
		)
	end
	d.backup = function(player: Player, id: any): string
		local house = if id then houseById(tostring(id)) else nil
		if not house then
			local r = rootOf(player) or (player.Character and player.Character.PrimaryPart)
			house = if r then nearestHouse(r.Position, math.huge) else nil
		end
		if not house then
			return "no house"
		end
		return if Cops.dispatch(house, "swat") -- (not folded into a call that's there, out in 2 s)
			then "one more car to " .. tostring(house.id) .. " · " .. poolText()
			else "nothing left to send · " .. poolText()
	end
	-- copcar [hit n | boom]: every police car's hp, its CarHP (the bar over it: client CarHealth),
	-- how far it is (nearest first), whether it's held behind a car ("held 4s") or has the
	-- station's lot ("lot in" | "lot out"), and how clear it stands of every other car ("IN x":
	-- inside it); hit: n (25) off the nearest, as your weapon would; boom: the nearest goes up.
	d.copcar = function(player: Player, arg: any): string
		local r = rootOf(player) or (player.Character and player.Character.PrimaryPart)
		if not r then
			return "no character"
		end
		local what, n = string.match(tostring(arg or ""), "^(%a*)%s*(%S*)")
		local list = {}
		for _, v in pool do
			local car = v.model
			if car and car.Parent and not v.stolen then
				table.insert(list, { v = v, d = (car:GetPivot().Position - r.Position).Magnitude })
			end
		end
		table.sort(list, function(a, b)
			return a.d < b.d
		end)
		local near = list[1]
		local nearCar = near and near.v.model
		if (what == "hit" or what == "boom") and not near then
			return "no police car out"
		end
		if what == "hit" then
			carHurt(near.v, tonumber(n) or 25, player)
		elseif what == "boom" then
			carHurt(near.v, math.huge, player)
		end
		local rows = {}
		local inside = 0
		fleet.stamp = -1 -- (as they stand now)
		for _, e in list do
			if e.v.model and not e.v.stolen then
				local u = unitOf(e.v)
				local gap, by = fleet.gap(e.v.model)
				inside += if gap == 0 then 1 else 0
				table.insert(
					rows,
					string.format(
						"%s %.0fst %.0f/%.0f bar %s %s%s %s",
						e.v.kind or "Cruiser",
						e.d,
						e.v.hp or fullHp(e.v),
						fullHp(e.v),
						tostring(e.v.model:GetAttribute("CarHP") or "-"),
						if u then u.state else e.v.state,
						(if u and u.held then string.format(" held %.0fs", now() - u.held) else "")
							.. (if u and u.lot then " lot " .. u.lot else ""),
						if gap == 0
							then "IN " .. tostring(by)
							elseif gap > 8 then "clear"
							else string.format("gap <%d (%s)", gap, tostring(by))
					)
				)
			end
		end
		return (if what ~= "" and near and near.v.model ~= nearCar then "it went up · " else "")
			.. (if inside > 0 then inside .. " INSIDE ANOTHER CAR · " else "")
			.. (if #rows > 0 then table.concat(rows, " | ") else "no police cars")
	end
	-- Every officer on his feet holds his gun up (a look at it, nobody shot), or not ("off").
	d.aim = function(_player: Player, arg: any): string
		local a = string.lower(tostring(arg or ""))
		debugAim = not (a == "off" or a == "no" or a == "0")
		local n = 0
		for _, o in officers do
			if o.state ~= "Dead" and o.state ~= "In" and o.model.Parent then
				arm(o, now())
				n += 1
			end
		end
		return string.format("officers' guns %s (%d out)", if debugAim then "up" else "as they'd have them", n)
	end
	-- (Wounds' own: wound | down [test] | armor <n>, unless init.luau loaded it as a part first.)
	if Wounds and d.wound == nil and type(Wounds.debug) == "function" then
		pcall(Wounds.debug, d)
	end
	-- (Career/CopTiers' own: tier [n] | tierstats [reset] | dry [on|off] | bench [studs|off] | ff [control] |
	-- killcop [gun] [head] | squad | track [secs] | heli [call|here|hit n|shoot gun|down|off] |
	-- throwback [n] | fear.)
	Cops.Tiers.debug(d)
	Cops.Pursuit.debug(d) -- (Career/Pursuit's own: pursuit [on | off | route | time | state])
	Cops.Intercept.debug(d) -- (Career/Intercept's own: intercept [on | off | kill [s] | forget | log])
	Cops.VsMonsters.debug(d) -- (Career/CopMonsters' own: copmonsters [on | off | reset])
	Cops.Answer.debug(d) -- (Career/CopAnswer's own: answer [on | off | reset | log | where | shoot station|car|cop [n]])
	local sub = d._career
	if type(sub) == "table" then
		sub.call, sub.cops, sub.pool, sub.wanted, sub.swat = d.call, d.cops, d.pool, d.wanted, d.swat
		sub.aim, sub.copcar, sub.backup = d.aim, d.copcar, d.backup
		sub.police, sub.arrest, sub.burn, sub.cleared = d.police, d.arrest, d.burn, d.cleared
		sub.cuff = d.cuff
		sub.wound, sub.down, sub.armor = d.wound, d.down, d.armor
		sub.tier, sub.tierstats, sub.dry, sub.bench, sub.ff = d.tier, d.tierstats, d.dry, d.bench, d.ff
		sub.squad, sub.track, sub.killcop, sub.heli = d.squad, d.track, d.killcop, d.heli
		sub.throwback, sub.fear = d.throwback, d.fear
	end
end

function Cops.init(a: any, b: any?)
	-- (Cops.init(Game, out) or Cops.init(out): Game otherwise comes from the server's own modules.)
	if b ~= nil then
		Game, map = a, b
	elseif type(a) == "table" and a.Houses ~= nil then
		map = a
	else
		Game = a
	end
	local given = Game ~= nil
	if not Game then
		Game = {
			Survivors = require(Server.Survivors),
			Noise = require(Server.Noise),
		}
	end
	if Wounds and Game.CareerWounds ~= Wounds then
		-- (init.luau didn't load Wounds ahead of this part: run its hooks from here. Without the
		-- real Game it finds the server's modules itself.)
		ownWounds = true
		local ok, err = pcall(Wounds.init, if given then Game else nil, map)
		if not ok then
			warn("[Cops] Wounds.init: " .. tostring(err))
		end
	end
	readLamps()
	buildGraph()
	Bystanders.preload(Police.looks("Patrol"))
	Bystanders.preload(Police.looks("Tactical"))
	if Cops.Tiers.ON then
		Bystanders.preload(Police.looks("Super"))
	end
	if started then
		return
	end
	started = true
	if Cops.Tiers.ON then
		-- Career/CopTiers works through these: this file's own helpers and tables, by name.
		Cops.Tiers.bind({
			officers = officers,
			units = units,
			pool = pool,
			wanted = wanted,
			known = known,
			now = now,
			rootOf = rootOf,
			isAlive = isAlive,
			survivors = survivors,
			canTask = canTask,
			lineClear = lineClear,
			ground = ground,
			face = face,
			stand = stand,
			moveTo = moveTo,
			pursue = pursue,
			fire = fire,
			muzzle = muzzle,
			bodies = bodies,
			notify = notifyAll,
			spotted = spotted,
			-- (Being hunted now: the HUD's wanted time hasn't run out.)
			hot = function(p: Player): boolean
				return heat[p] ~= nil
			end,
			roadPoint = roadPoint,
			-- (Career/Pursuit: the road's graph, and half its width.)
			road = function(): any
				return map and map.Road
			end,
			ROAD = fleet.ROAD,
			-- (Career/Lockdown: the roadblocks, below; the map; someone just back on their feet,
			-- whom nobody sees yet; an officer killed outright, for its debug word.)
			block = slate.block,
			stretches = slate.stretches,
			repost = function(u: any)
				for _, o in u.officers do
					if o.state ~= "Dead" and o.model.Parent then
						o.model:Destroy()
					end
				end
				slate.posted(u, nil)
			end,
			map = function(): any
				return map
			end,
			grace = function(p: Player): boolean
				return (slate.grace[p] or 0) > now()
			end,
			slay = function(o: any)
				if o.state ~= "Dead" then
					died(o, nil, o.root.Position, nil)
				end
			end,
			setState = setState,
			sibling = sibling,
			dispatch = Cops.dispatch,
			-- (TIER_RESET: a unit at a scene gives the crew up and goes home; one on the road turns back.)
			wrapUp = wrapUp,
			standDown = slate.standDown,
			lastBlast = function(): any
				return lastBlast
			end,
			game = function(): any
				return Game
			end,
			killed = function(): number
				return killed
			end,
			setKilled = function(n: number)
				killed = n
			end,
			-- (As career wanted does: wanted, on the HUD, and a last-known spot to drive to.)
			want = function(p: Player, at: Vector3)
				cleared[p] = nil
				wanted[p] = true
				spotted(p)
				known[p] = { pos = at, t = now() }
			end,
			flame = function(): any
				carFire(0) -- (looks server/Flame up)
				return if flameMod then flameMod else nil
			end,
			-- (Every police car out, for career ff: where it is and what it has left.)
			cars = function(): { any }
				local list = {}
				for _, v in pool do
					local car = v.model
					if car and car.Parent and not v.stolen then
						table.insert(list, {
							at = function(): Vector3
								return car:GetPivot().Position
							end,
							hp = function(): number
								return if v.model == car then v.hp or fullHp(v) else 0
							end,
						})
					end
				end
				return list
			end,
		})
	end
	if Cops.Spikes.ON then
		-- Career/Spikes works through these: this file's own helpers, by name.
		Cops.Spikes.bind({ serverNow = serverNow, along = along, poseAt = poseAt, cut = fleet.cut })
	end
	if Cops.Intercept.ON or Cops.Answer.ON then
		-- Career/Intercept works through these: this file's own helpers and tables, by name.
		-- (COPS_ANSWER_ATTACKS stops a car that's hit through it too: Intercept.struck.)
		Cops.Intercept.bind({
			units = units,
			wanted = wanted,
			now = now,
			serverNow = serverNow,
			rootOf = rootOf,
			isAlive = isAlive,
			lineClear = lineClear,
			houseAt = houseAt,
			sightRange = sightRange,
			SIGHT = SIGHT,
			SCENE_MAX = SCENE_MAX,
			along = along,
			pointAt = pointAt,
			poseAt = poseAt,
			etaOf = etaOf,
			exitOf = exitOf,
			fleet = fleet,
		})
	end
	if Cops.VsMonsters.ON then
		-- Career/CopMonsters works through these: this file's own helpers, by name.
		Cops.VsMonsters.bind({
			now = now,
			rootOf = rootOf,
			lineClear = lineClear,
			face = face,
			stand = stand,
			dropCuff = dropCuff,
			shoot = fireAtCreep,
			isDown = Bystanders.isDown,
			FOV = FOV,
			game = function(): any
				return Game
			end,
		})
	end
	-- Career/CopAnswer works through these: this file's own helpers and tables, by name. (Bound
	-- with its switch off too: its debug fires a test round either way. Its hooks are what the
	-- switch holds.)
	Cops.Answer.bind({
		officers = officers,
		pool = pool,
		wanted = wanted,
		now = now,
		rootOf = rootOf,
		canTask = canTask,
		lineClear = lineClear,
		pursue = pursue,
		setState = setState,
		spotted = spotted,
		crime = crime,
		intel = intel,
		alarm = alarm,
		nearStation = nearStation,
		houseAt = houseAt,
		unitOf = unitOf,
		answer = slate.answer,
		dispatch = Cops.dispatch,
		HEAR = HEAR,
		LOSE = LOSE,
		station = function(): any
			return station
		end,
		brawl = function(): boolean
			return gs:GetAttribute("CareerBrawl") == true
		end,
		game = function(): any
			return Game
		end,
	})
	-- Career/CopsIndoor works through these: this file's own helpers and tables, by name.
	Cops.Indoor.bind({
		officers = officers,
		units = units,
		wanted = wanted,
		known = known,
		now = now,
		rootOf = rootOf,
		isAlive = isAlive,
		survivors = survivors,
		canTask = canTask,
		lineClear = lineClear,
		ground = ground,
		face = face,
		stand = stand,
		bodies = bodies,
		setState = setState,
		sibling = sibling,
		houseAt = houseAt,
		dropCuff = dropCuff,
		spotted = spotted,
		map = function(): any
			return map
		end,
	})
	-- A police car under a player's weapon (server/Gun: rounds, a fire bolt, a glob, the bat).
	local GunMod = Game.Gun
	if not GunMod then
		local okG, g = pcall(require, Server.Gun)
		GunMod = if okG and typeof(g) == "table" then g else nil
	end
	if GunMod and Cops.Answer.ON then
		-- (COPS_ANSWER_ATTACKS: where each of a player's rounds comes down, for one that's the
		-- station's. Career/CopAnswer.)
		GunMod.landed = function(player: Player, pos: Vector3, from: Vector3)
			local ok, err = pcall(Cops.Answer.landed, player, pos, from)
			if not ok then
				warn("[Cops] a round at the station:", err)
			end
		end
	end
	if GunMod and typeof(GunMod.carTarget) == "function" then
		GunMod.carTarget(Police.TAG, function(model: Model, amount: number, by: Player?)
			local v = vehicleOf(model)
			if v then
				carHurt(v, amount, by)
			end
		end)
	end
	-- Items' tonic bat kills people with Bystanders.kill; an officer takes it as a blow instead
	-- (tonicBlow: knocked flat, TONIC_BAT off). Every other kill goes through as it was.
	local B: any = Bystanders
	local rawKill = B.kill
	B.kill = function(model: Model, from: Vector3, by: Player?, ...: any): boolean
		if tonicBlow(model, from, by) then
			return Bystanders.bonk(model, from, by, ...)
		end
		-- (POLICE_TIERS: a plated officer with plate left is knocked flat by what kills anyone else
		-- outright, a grenade close by. What it took off him is counted already, Career/CopTiers'
		-- armor through onShot and onBonk; down already, the blow's a point all the same.)
		local o = if Cops.Tiers.ON then officers[model] else nil
		if o and Cops.Tiers.shrugs(o) then
			if not Bystanders.bonk(model, from, by, ...) and o.state ~= "Dead" and now() - o.lastHurt > 0.6 then
				hurt(o, 1, by, from, nil, "Hit")
			end
			return false
		end
		return rawKill(model, from, by, ...)
	end
	-- (P's Bystanders.onKilled, when it's there: a death another part dealt, with who did it.)
	local onKilled = (Bystanders :: any).onKilled
	if type(onKilled) == "function" then
		onKilled(function(model: Model, by: Player?)
			local o = officers[model]
			if o and o.state ~= "Dead" then
				died(o, by or blaster(o.root.Position), o.root.Position, nil)
			end
		end)
	end
	-- (Loot's onTaken, when it has one: what's lifted in the station's lobby, slate.lifted.)
	local loot = sibling("Loot")
	if loot and type(loot.onTaken) == "function" then
		loot.onTaken(function(p: Player, at: Vector3)
			local ok, err = pcall(slate.lifted, p, at)
			if not ok then
				warn("[Cops] lobby:", err)
			end
		end)
	end
	if Game.Noise then
		Game.Noise.listen(function(pos: Vector3, radius: number, kind: string, source: Player?)
			local ok, err = pcall(function()
				-- (Whose it is, slate.fired: nobody's who was arrested since, and not a blast
				-- across town from someone who's served their time: a car their old fire cooked.)
				local who = source
				if kind == "Gunshot" then
					who = slate.fired(pos, source)
					if who and radius > 40 then
						heard(pos, who, kind)
					end
				elseif kind == "Flame" then
					who = slate.fired(pos, source) -- (noted only: fire isn't heard down the street)
				elseif kind == "Explosion" then
					if Cops.Tiers.ON and Cops.Tiers.ownBlast(pos) then
						return -- (the police's own grenade: no blast of theirs hurts them or sends them to look)
					end
					who = slate.fired(pos, source)
					lastBlast = { pos = pos, by = who, t = now() }
					heard(pos, who, kind)
					task.delay(0.25, blastFallback, pos, who)
					task.defer(carBlast, pos, who) -- (the police cars round it)
				end
				if source and STATION_NOISE[kind] and nearStation(pos) then
					alarm(pos, who)
				end
				-- (COPS_ANSWER_ATTACKS: an explosive or a fire of theirs at the station, whoever it
				-- did or didn't hurt: they're wanted and its officers are on them. Career/CopAnswer.)
				if Cops.Answer.ON and who and (kind == "Explosion" or kind == "Flame") then
					Cops.Answer.blast(pos, who)
				end
			end)
			if not ok then
				warn("[Cops] noise:", err)
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		wanted[p] = nil
		cleared[p] = nil
		known[p] = nil
		slate.grace[p], slate.loud[p], slate.at[p], slate.why[p] = nil, nil, nil, nil
		slate.barred[p] = nil
		heat[p] = nil
		seenAt[p] = nil
	end)
	local acc, watchAcc, fireAcc = 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		local step = acc
		acc = 0
		local okHeat, errHeat = pcall(coolOff) -- (with no unit out too: a wanted runs out all the same)
		if not okHeat then
			warn("[Cops] heat:", errHeat)
		end
		if PULL_FROM_STILL_CAR then
			local tick = now()
			for _, p in survivors() do
				pcall(slate.stood, p, tick) -- (how long each one's car has stood still)
			end
		end
		fireAcc += step
		if fireAcc >= 0.5 then
			local okFire, errFire = pcall(carFire, fireAcc) -- (the bays' cars burn too)
			fireAcc = 0
			if not okFire then
				warn("[Cops] fire:", errFire)
			end
		end
		if #units == 0 then
			publishEta()
			return
		end
		local t = now()
		watchAcc += step
		if watchAcc >= 0.5 then
			watchAcc = 0
			local ok, err = pcall(watchStation)
			if not ok then
				warn("[Cops] station:", err)
			end
		end
		for i = #units, 1, -1 do
			local u = units[i]
			local ok, err = pcall(unitTick, u, t, step)
			if not ok then
				warn("[Cops]", err)
			end
			if u.state == "Done" then
				table.remove(units, i)
			end
		end
		publishEta()
	end)
end

return Cops
