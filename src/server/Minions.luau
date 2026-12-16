-- ModuleScript → ServerScriptService.Server.Minions
-- Small enemies the survivors CAN fight: a few bat hits kill one. They skitter at you,
-- bite (real damage; health regenerates slowly), and often shriek when they spot you, which
-- the main monster hears. The main monster itself shrugs bats off (see Items.swingBat).
--
-- A night defines its kinds once and spawns them during a round:
--   Game.Minions.define("Crawler", {
--     build = function(cf): Model,   -- PrimaryPart = a small colliding root; a Humanoid inside
--     health = 2,          -- bat hits to kill (a pistol round is 2, 3 in the head)
--     speed = 15, wander = 5,        -- chase / idle walk speeds
--     sight = 36,          -- notices visible survivors this close (see Picking you out: a torch
--                          -- carries farther, dark-and-crouched or behind it much less)
--     stealthSight = true, -- false: `sight` whatever you do (noses, ears, echoes: dogs, bats)
--     ownLight = nil,      -- true: `sight` already counts your light (it sets it itself), so a
--                          -- torch adds nothing on top; crouching and coming from behind still do
--     sightRange = nil,    -- function(player, range): number, the night's own say on that range
--     hearing = 0.5,       -- reacts to noises within (radius * hearing)
--     reach = 3.2, damage = 12, biteCooldown = 1.1,
--     rise = nil,          -- a body so tall its root is this far above a standing player's: that
--                          -- much of the height between them isn't counted in how far off whoever
--                          -- it's after is (its reach, where it stops short of them), and its
--                          -- path starts down at its feet
--     knock = 0,           -- 0..1 chance a bite knocks you down for a second
--     stagger = 0.55,      -- seconds a hit stops it in its tracks
--     poise = nil,         -- seconds after a stagger in which further hits DON'T stop it (nil = every
--                          -- hit staggers: small things you can beat down; big ones bite through)
--     shriek = 60,         -- noise radius when it first spots you (0 = silent hunter)
--     answersShriek = nil, -- true (or function(model, at): boolean): goes to look when another kind
--                          -- shrieks within `answerRange` studs (140): see Answering a shriek
--     drops = nil,         -- { ammo = { chance, min, max }, coins = { chance, min, max } }: what its
--                          -- killer takes off it at once (see Inspecting the dead)
--     inspect = nil,       -- { lines }: what you make of its body (else Minions' own per kind)
--     leash = 90,          -- gives up and goes home beyond this distance from its spawn
--     sounds = { Alert = "...", Bite = "...", Hit = "...", Die = "..." },   -- Sounds names
--     voice = 0.85,        -- plays those sounds slower and lower (monsters sound deep; nil = as is)
--     killTitle = "...", killText = "...", feedText = "was torn apart by crawlers",
--     agent = { AgentRadius = 1, AgentHeight = 3 },
--     onDeath = function(model, killer?) end,
--     onSpawn = function(model) end,        -- optional: after it's in the world (e.g. EnemyRig.animate)
--     hold = function(model, t): boolean,   -- optional: true = stands frozen this tick (no move, no bite)
--     knockback = 1,       -- how far a bat hit throws it (big things: 0.1–0.3)
--     rewardName = "rat", reward = 1,   -- the coin line for a kill ("Killed a rat"; default: the kind)
--     knockName = "dog",   -- a knock-down reads "Knocked down by the dog." (default: rewardName)
--     finisher = { chance = 0.85, time = 2, lift = 0, reach = 3, throw = 0 },   -- big ones: see below
--                          -- (+ sequence = { keys }, cam = "eyes": a scripted hold, see Finisher sequences)
--     stalk = { ... },     -- optional: it trails you out of sight before it strikes (see Stalking)
--     warn = { ... },      -- optional: rustles / steps / cracks you hear before it's close (see Cues)
--     onSpot = function(model, player, why): (boolean | string)?, -- optional: see A night's own moves
--     onHurt = function(model, by: Player?, opts?),  -- optional: after a hit it lived through (opts:
--                          -- what did it: server/Gun passes { source = "Gun" }; a bat, nil)
--     secondWind = nil,    -- { after = 5, health = 0.5, ... }: the first death only plays dead (see
--                          -- Second wind, by die)
--     unreachable = nil,   -- false: never gives up on someone it can't get to; a table overrides
--                          -- UNREACH's fields (see Out of reach)
--     alias = nil,         -- what its model's Minion attribute says instead of the kind: a night's
--                          -- own copy of another's kind reads as that one to everything outside
--                          -- (the car, client thoughts). Career's "CareerBigfoot" says "Bigfoot".
--     carProof = nil,      -- true: a car's hit (Minions.damage { source = "Car" }) does nothing
--     onBite = nil,        -- function(model, player): boolean. A bite that lands (past the gap and
--                          -- the seated / hidden checks): true = the night's own (Career's cultists
--                          -- cut, or take you), no damage here
--     regen = nil,         -- true (or { after, rate }): let be `after` seconds (8) since its last
--                          -- hurt, it heals `rate` of `health` a second (0.1) back up to full
--                          -- (server/Regen; Career's creatures). Never while it's dead or playing
--                          -- dead; a second wind's rise starts the wait over
--     stays = nil,         -- true: it never walks off for good. Minions.leave does nothing to it
--                          -- (its own kill left for dead, Out of reach's `leave`, a night's own
--                          -- call): Career's king and its walker in the park, there all night
--     prey = nil,          -- function(model, player): boolean. false: it never picks this one out by
--                          -- itself: not by sight (a kind that doesn't stalk), and not as who it
--                          -- gets up at (Second wind). A hit still sets it on whoever did it, and so
--                          -- does Minions.engage. Career's big one: only whoever has hurt it
--   })
--   Game.Minions.spawn("Crawler", cframe) -> Model
--   Game.Minions.clear()   -- Round also clears them at every round start/end
--
-- Models carry attributes for client animation: Minion = kind, MinionState
-- ("Idle"|"Stalk"|"Chase"|"Hurt"|"Dead"), TargetId, BiteAt (os.clock() of its last lunge). Night client
-- modules animate their own primitive kinds; bodies from server/EnemyRig animate themselves.
-- Finishers: a def with `finisher` (a table, or true for the defaults) turns its killing blow into a
-- short kill animation (Minions.finisher): it seizes the victim (held `reach` studs in front,
-- `lift` studs off their feet), the victim's camera is pulled onto its face (client/EnemyFX), it
-- strikes twice, and after `time` seconds they die (thrown `throw` studs/s). Any hit on it
-- meanwhile (a friend's bat or gun, or the victim's own: they can still swing and shoot, and
-- server/Gun shoots from their kill cam) breaks it off: the victim drops free with the health they
-- had and a moment's grace, and it reels. The victim is "Grabbed" throughout, so nothing else
-- (the teacher, a hiding spot) can take them. Nights can start one from their own attacks.
-- A bite that knocks you flat gives you KNOCK_UP seconds on your feet before the one that did it
-- bites again: down, you can't fight back.
-- Dying: Motor6D rigs go limp; skinned R15 bodies (AnimationConstraint joints with a
-- BallSocketConstraint beside each) ragdoll; a RigidDeath model only lets go of its "Root".
--
-- Cover: nobody Hidden, InCutscene or seated is seen. A survivor crouched in cover (the InBush
-- attribute Survivors sets for "HideBush" models, or crouched inside anything tagged
-- "Concealment": a BasePart's box, a Model's bounding box, or its `Radius` attribute) is only seen
-- from BUSH_REVEAL studs.
--
-- Stalking (def.stalk = { ... }, every field optional; `stalk = true` takes the defaults):
--   when = function(model): boolean,  -- trails only while this says so (nil = always)
--   range = 150,      -- picks up the trail of anyone this close (no sight needed: it tracks you;
--                     -- crouched with your light off, 60% of that)
--   far = 58, near = 20, -- it keeps this far off: `far` at first, closing in to `near`...
--   closeTime = 75,   -- ...over this many seconds (twice as fast while you stand still; slower
--                     -- crouched in the dark, faster with your light on)
--   speed = 15,       -- trailing speed (x1.4 to catch up)
--   spot = 26,        -- anyone in its sight this close: it goes for them (x0.65 crouched + dark)
--   exposed = 5,      -- seconds you can stand still in the open near it before it comes (x0.6 lit)
--   patience = 3,     -- seconds at `near` before it comes anyway
--   light = 46, lightCone = 24, lightTime = 0.35,  -- a torch beam held on it this close (past
--                     -- `spot`) drives it back into the trees, and it starts over from `far`...
--   bold = 3,         -- ...this many times; after that a beam makes it charge whoever holds it
--   persist = 4,      -- seconds it keeps after you blind (to where it last saw you) once a
--                     -- chase loses sight of you, before going back to trailing
--   shake = 40, shakeTime = 1.5, -- ...unless you got this far ahead: out of its sight this long
--                     -- (x1.7 with your light on) and it gives up on you (giveUp) and goes home.
--                     -- Running away works, given a gap
--   giveUp = 30,      -- seconds it leaves you be after you hide, take cover, sit in a seat or
--                     -- reach a safe place (a hide whose door bolts: after it's tried the door)
--   safe = function(pos, player?): boolean,  -- a night's safe places (lit, indoors...)
--   onRepel = function(model, player),  -- a beam just drove it off (e.g. a hint, once)
--   perTarget = 1,    -- at most this many trail (or chase) any one survivor at a time
--   leash = 2.5 x leash, -- how far from home it will follow
-- While trailing it keeps to spots out of your line of sight (trees, rocks), behind you where it
-- can. MinionState is "Stalk" and TargetId the one it's after.
--
-- Cues (def.warn = { ... }): positional one-shots from its own body, so you hear it before it's
-- close enough to spot you, more often the closer it gets:
--   range = 100,      -- heard (and played) only while someone is this close
--   rustle = { names }, step = { names }, brush = { names }, crack = { names }, run = { names },
--   crack = chance as `crackChance` (0.16), volume = 1, pitch = 1, near = 14 (full volume within)
-- Far: a rustle now and then; nearer: soft steps; close: brush pushed aside, a branch cracking;
-- chasing: crashing through the brush. Standing still it only shifts in the leaves.
--
-- Answering a shriek (def.answersShriek): the big ones come when something small screams (Night 1:
-- a kid's shriek brings the grinners in the woods and the hall creep in the school). It goes to
-- look, as it does at any noise it hears, when a shriek goes up within `answerRange` (default
-- ANSWER_RANGE) and `answersShriek` (a function) says yes to the spot. Only the ANSWER_MAX nearest
-- go, none already after someone, and never for its own shriek (the same body, or one within
-- ANSWER_SELF studs) or for another answering kind's: one grinner's scream doesn't chain through
-- every grinner in the woods.
--
-- Locked doors: whoever it's chasing (or trailing, and it saw them go in) bolts themselves into a
-- hide with a door that locks (a Hides spot with a `Lock`: the porta-potty, the shed) within
-- DOOR.notice studs: instead of giving up at once it comes to the door (Lock.stand), tries it,
-- bangs on it, claws at it and goes still to listen (DOOR_BEATS; small bodies scratch and thump),
-- the door rattling and the box shaking (Lock.knock), then after DOOR.time seconds it gives up on
-- them as at any hide. It never gets in. Come out while it's there and it has you; a hit draws it
-- off, and so does anyone else walking into its sight close by. MinionState stays "Chase" (the
-- one in there as TargetId) throughout. A night's safe places stay safe (no door in them is tried).
-- `door = false` in a def: it gives up at once; `door = { ... }` overrides DOOR's fields (and
-- `beats`, a list of "rattle" | "bang" | "thump" | "scratch" | "listen").
--
-- Drops (def.drops = { ammo = { chance, min, max }, coins = { chance, min, max } }, each rolled on
-- its own when it dies): killed by a survivor, it pays its killer at once: rounds
-- (Gun.foundAmmo), coins (Round.reward, "Off the body"). Nothing is left lying on the floor. Its
-- body gets an "Inspect" prompt (E): whoever looks it over thinks something about it (a "Thought"
-- on their screen: `inspect` lines). Bodies stay all round; gone at the next round start or end.
--
-- Summoned (Minions.summon: Career's spell book, server Career/SpellBook): a minion on a survivor's
-- side. It never goes for a player. It keeps at its summoner's heel (see the Summoned section) and
-- goes for the people the night lists (opts.preys), whoever its summoner sends it at first
-- (Minions.command). Any survivor's blow sends it back at once (Minions.damage → Minions.dismiss: no
-- body, no grudge); anything else's (the police, guards) hurts it as any minion, and that death
-- leaves a body. Every other path here (noises, shrieks, stalking, doors, engage, investigate,
-- leave, forget) passes a summoned one by, so nothing changes for the rest.
--   Game.Minions.summon(kind, cf, owner, opts) -> Model?   opts: see the Summoned section
--   Game.Minions.command(model, prey) · commandAll(owner, prey) -> number
--   Game.Minions.dismiss(model, by?) -> boolean · dismissAll(owner?) -> number
--   Game.Minions.summoned(owner?) -> { [Model]: BasePart } · summonerOf(model) -> Player?
--   Game.Minions.threats() -> { [Model]: BasePart }   the wild ones after someone now, or fighting
--       a summoned one back: what a night may list in opts.preys for its summoned ones to fight.
--       A summoned one's bite on one is Minions.damage(wild, from, n, nil, { attacker = its model }),
--       and the wild one turns on it (Fighting back, by Minions.damage). 2026-12-14.
--
-- Getting round things (moveTo, every way it walks: chases, noises, trails, heel): each leg, a
-- straight run or a path's next waypoint, goes round a parked car in the way and keeps out of fire
-- on the ground (server/Steer: the car's corner on the shorter side; the heading nearest the way
-- it's going that keeps out of the flames). Its path's agent pays Steer's fire cost too. Somewhere
-- it's sent to inside a car or a fire, it goes beside it instead; a waypoint in one it skips.
-- Chasing, fire is no wall for good: going round it got it no nearer whoever it's after for
-- FIRE.patience seconds and they're within FIRE.near (a ring of fire round them, a wall with no
-- end), it charges through for FIRE.brave; and whoever's standing in a fire, in it goes after them.
-- Walking and getting nowhere (STALL: pressed up against something it didn't see coming), it
-- paths for a while instead of running straight, then steps aside (the clearer side) and goes
-- round the other way, again each time it's still stuck. Never while it's at whoever it's after
-- or right under someone up out of its reach (Out of reach has that).
--   Game.Minions.steerReport() -> { string }   how each one's getting about (Studio: GigglesDebug steer)
--
-- Walls (server/Clearance, 2026-12-14): only a body's root and torso collide, so one that walked up
-- to a wall stood with its arms and legs through it. Once a tick, after everything that walks them
-- has had its say (a def's hold, a night's own deferred walks), every live one is governed: it stops
-- short of a wall by its own reach, slides along one, and steps off one it's too near. No bite
-- lands through a wall, and it doesn't stand "at" someone the other side of one. A wander picks
-- somewhere with no wall in the way.
--
-- No piling up (CROWD, 2026-12-14; see the block by Minions.spawn): live ones don't collide with
-- each other (their own collision group), one standing in another at whoever it's after steps
-- out of it and waits its turn, and one up on its target steps back off them.
--   Game.Minions.crowd(on?) -> string   the switch, live (Studio: GigglesDebug crowd [on|off])
--
-- Going to look (a noise, Minions.investigate, a shriek, a hit from somewhere it can't see into):
-- the night's Minions.lookFrom(model, pos, radius?) may move the spot (Career: a spot outside,
-- short of the wall, for somewhere indoors), say how long it looks about once there, or say it
-- doesn't go at all (false: a quiet noise the other side of a wall). Looking about, it shuffles
-- round the spot for those seconds, then walks back home.
--   Game.Minions.lookAbout(model, at, seconds) -> boolean   it goes to `at`, looks about, goes home
--
-- Keeping clear (2026-12-14; the block by Minions.spared, and shunStep): a night can say someone
-- is in the middle of something nothing out here wants any part of (Career: the police after
-- them). Nothing goes for them, whatever was after them lets go, and everything near runs.
--   Game.Minions.spared = function(player): boolean       the night's say, asked as it's needed
--   Game.Minions.scare(key, pos?, radius?, seconds?)      a place of the night's own they run from
--   Game.Minions.shunAt(pos) -> Vector3?                  the middle of what `pos` is too near to
--   Game.Minions.shunning() -> number, number             how many are running; how many places
--
-- Up in the air (2026-12-15; the block by Minions.aloft): a night can say someone is up where
-- nothing that walks can get to them (Career: flying, high over the ground). To every kind
-- they're what someone in a seat is: not seen, not trailed, not set on. Nothing runs from them.
--   Game.Minions.aloft = function(player): boolean        the night's say, asked as it's needed
--
-- Let be (2026-12-16; the block by Minions.letsBe): a night can say one of them lets someone be
-- (Career: the monster mask, on someone who hasn't hurt it). That one doesn't see them, trail
-- them, bite them or come to look at their noise, and isn't set on them. Nothing runs from them.
--   Game.Minions.letsBe = function(model, player): boolean   the night's say, asked as it's needed
--   Game.Minions.struck = function(model, player)            told as a survivor's blow lands on one

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)

local Clearance = require(script.Parent.Clearance)
local HpBar = require(script.Parent.HpBar)
local Regen = require(script.Parent.Regen)
local Steer = require(script.Parent.Steer)
local Dodge = require(script.Parent.Dodge) -- (the dodge roll: no bite or kill lands on someone mid-roll)

local Minions = {}
-- A night's shelter (Career: the truck's back, a house): fn(playerPos, fromPos) -> true when the
-- player is somewhere it can't see into from where it is (sees() says no).
Minions.shelter = nil :: ((Vector3, Vector3) -> boolean)?
-- A night's say on somewhere one is about to go and look (see Going to look): fn(model, pos,
-- radius?) -> at, seconds. `radius`: a noise's (nil: a lure, a scream, a hit). at: a Vector3 (it
-- goes there instead), false (it doesn't go), nil (as asked). seconds: how long it looks about there.
Minions.lookFrom = nil :: ((Model, Vector3, number?) -> (any, number?))?
-- Keeping clear (2026-12-14, the owner: "if you're being chases or engaged with cops, monsters
-- shouldn't bother you or attack you, if anything they should be running away or avoiding the
-- commotion going on"). A night's say on who nothing goes for: fn(player) -> true while they're
-- in the middle of something like that (Career: the police after them, Creatures.shunned). Then:
--   nothing picks them out: not by sight, not on their trail, not as who it gets up at (Second
--   wind), not by a night's Minions.engage; whatever was after them lets go of them
--   (Minions.forget, SHUN.forget seconds: a moment's grace once it's over); a bite already on
--   its way does nothing, and no finisher starts on them;
--   everything within SHUN.radius of them (flat) runs from them at its own `speed`, till it's
--   SHUN.clear from them, and where it got to is its home from then (it doesn't wander back
--   in). Whoever else it was after it drops as it goes. A noise from in there, a lure to in
--   there: nothing comes to look.
-- Not the summoned (they're their owner's). Not one a def's `hold` has this tick (frozen, dormant,
-- a night's own brain: that asks Minions.shunAt itself), nor one leaving, stunned or mid-finisher.
-- nil (no night says): none of this, as it was.
Minions.spared = nil :: ((Player) -> boolean)?
local SHUN = {
	radius = 70, -- nearer than this to the middle of it, it runs
	clear = 95, -- ...till it's this far off
	run = 40, -- (it makes for a spot this far on, straight away from it)
	forget = 8, -- seconds it lets them be from when it let go (so: after the last time they were spared)
	scare = 1.5, -- a Minions.scare lasts this long unless it's asked again
}
-- The middles of it this tick: every spared survivor, and the night's own (Minions.scare).
local shunSpots: { { at: Vector3, radius: number } } = {}
local scares: { [any]: { at: Vector3, radius: number, untilT: number } } = {}
-- Up in the air (2026-12-15, the owner: "also if im flying in the air, monsters should lose
-- interest, obviously cops wouldnt because they can shoot in the air though"). A night's say on
-- who's up where nothing that walks can get to them: fn(player) -> true while they are (Career:
-- flying, high over the ground: Creatures.aloft). They're what someone in a seat is, to every kind:
--   not seen (`sees`): nothing picks them out, and one that was after them has lost them, as it
--   loses anyone who gets out of its sight (it's after nobody, and wanders about its home);
--   out of a stalker's reach (`sheltered`): it doesn't pick up their trail, and one trailing or
--   chasing them gives up on them as on someone who sat down in a car (giveUp: off home, and it
--   lets them be its `giveUp` seconds, unless they walk right up to it);
--   not set on by a night's own Minions.engage;
--   and a noise they make up there (a motor, a torch, a shot) is nothing to go and look at.
-- One whose bite still gets to them up there (their root no more than its `reach` over its own:
-- Career's bigger one, 19.6 studs of it) has them all the same. Down again they're
-- seen and heard as anyone is, from then: nothing is owed them. Nothing runs from them (that's
-- Keeping clear). nil (no night says): none of this, as it was.
Minions.aloft = nil :: ((Player) -> boolean)?
local ALOFT_NOISE = 12 -- studs from them a noise of theirs is still theirs, up there (a muzzle, a hand)
-- Let be (2026-12-16, the owner: "a monster mask, when you were this, all monsters are passive to
-- you and wont attack unless you attack first"). A night's say on who one of them lets be:
-- fn(model, player) -> true while that one does (Career: the mask is on their face and they
-- haven't hurt it, Creatures.letsBe). To that one they aren't there:
--   not seen (`sees`): it doesn't pick them out, stop to watch them or keep a chase on them, and
--   whoever it was after or trailing that it lets be now, it lets go of at its next tick;
--   not who it gets up at (Second wind), not trailed (`pickTrail`), and their torch on it is
--   nothing to it (`beamOn`: it isn't driven off, and it doesn't make it bold);
--   a bite already on its way does nothing, and no finisher starts on them;
--   not set on by a night's own Minions.engage (so a night that sets one on them says first that
--   it doesn't let them be any more);
--   and a noise of theirs is nothing for it to come and look at.
-- It walks where it was going: nothing runs from them (that's Keeping clear) and nothing stands
-- in their way. Minions.struck(model, player) is told as a survivor's blow lands on one, or one
-- is knocked flat by them (the night's to remember: Career stops that one letting them be), before
-- anything the blow sets off. Not the summoned (they're their owner's). nil (no night says):
-- none of this, as it was.
Minions.letsBe = nil :: ((Model, Player) -> boolean)?
Minions.struck = nil :: ((Model, Player) -> ())?

type Def = { [string]: any }
type Stalk = {
	target: Player?, -- who it's trailing (or chasing, between bursts of sight)
	progress: number, -- 0 = hanging back at `far`, 1 = at `near`
	exposure: number, -- 0..1: someone standing still in the open
	lit: number, -- seconds a beam has been on it
	bold: number, -- times a beam has driven it off
	goal: Vector3?,
	nextGoal: number,
	fullAt: number?, -- reached `near` at
	retreatUntil: number,
	calmUntil: number, -- after a beam: lies low (no closing in) until then
	lostAt: number?, -- a chase lost sight of them at
	lastSeen: Vector3?,
	cooldown: { [Player]: number }, -- gave up on them until
	lastT: number,
}
type Door = {
	player: Player, -- the one in there
	spot: { [string]: any }, -- the Hides spot they're in
	lock: { [string]: any }, -- its Lock: stand, face, pitch, knock(how, strength)
	cfg: { [string]: any }, -- DOOR, with the def's overrides
	stand: Vector3, -- where this one stands (beside another already there)
	beats: { string },
	strength: number, -- 0..1: how hard its blows land
	small: boolean,
	reachBy: number,
	at: number?, -- got to the door at
	untilT: number,
	beat: number,
	nextBeat: number,
}
type Minion = {
	kind: string,
	def: Def,
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	home: Vector3,
	health: number,
	hurtAt: number, -- (os.clock) its last hurt: def.regen waits from here
	healT: number, -- its last regen tick
	state: string,
	target: Player?,
	lastBite: number,
	hurtUntil: number,
	poiseUntil: number,
	nextWander: number,
	nextPath: number,
	nextCue: number,
	alertAt: number,
	path: Path,
	waypoints: { PathWaypoint },
	wp: number,
	heard: Vector3?,
	heardAt: number, -- (os.clock) when it set off to look
	heardFor: Vector3?, -- (the `heard` the next two are about)
	heardNear: number, -- the nearest it's got to it, and when it last got nearer
	heardNearAt: number,
	linger: number?, -- seconds it looks about once it's at `heard` (Going to look)
	lookAbout: { at: Vector3, untilT: number, nextT: number }?, -- looking about there, till then
	body: Clearance.Body?, -- its reach (server/Clearance), once it's been asked for
	lungeFit: number, -- how much of its lunge fit at its last bite (0..1), swinging till lungeUntil
	lungeUntil: number,
	alerted: { [Player]: boolean },
	returning: boolean, -- strayed past its leash: walking home, ignoring everyone
	finisher: { player: Player, untilT: number, tween: Tween? }?, -- mid kill animation (Minions.finisher)
	stalk: Stalk?,
	door: Door?, -- at (or on its way to) a locked door (see Locked doors)
	doorAfter: number?, -- no other door till then
	-- It thinks it killed someone (Minions.leave), or it's given up on someone out of its reach:
	-- gone once nobody within `sight` (default 40) can see it.
	leaving: { from: Vector3, goal: Vector3, untilT: number, sight: number? }?,
	walkTo: Vector3?, -- its hold asked for a walk this tick (Minions.walk), at walkSpeed
	walkSpeed: number,
	ignore: { [Player]: number }, -- lets them be till then (Minions.forget; see Out of reach)
	shun: boolean?, -- running from the middle of something (Keeping clear), out to SHUN.clear
	roam: Roam?, -- pacing about below someone it couldn't get to, before it goes (Out of reach)
	stuck: number, -- seconds it's got no nearer whoever it's after while they're out of its reach
	stuckT: number,
	stuckBest: number?, -- the closest it's got to them meanwhile
	stuckFor: Player?,
	noPath: boolean, -- its last path came back empty (no way there)
	ally: Ally?, -- summoned: on its summoner's side (see Summoned)
	feud: Feud?, -- a wild one a summoned one has bitten: it's fighting that one back (Fighting back)
	-- Getting round things (see the header): its path agent's radius, its feet below its root;
	-- the way round it last went (1 | -1) and what round (a car, "fire"), kept to only till
	-- sideUntil (a sidestep's other way); fire it's going round in a chase: the nearest it's got
	-- meanwhile, when, when it last met fire, and charging through it till braveUntil.
	radius: number,
	footOff: number,
	side: number?,
	sideKey: any,
	sideUntil: number,
	fireBest: number?,
	fireT: number,
	fireSeen: number,
	braveUntil: number,
	steerOpts: { [string]: any },
	steer: string, -- how its last step went (debug): straight | path | car | fire | boxed | sidestep |
	-- "wall stop" | "wall slide" | "wall push" (server/Clearance had the last word) | "crowd step" |
	-- "crowd wait" | "crowd off them" (CROWD: out of another one, giving them room, off its target)
	-- Stuck (STALL): seconds it's been walking and getting nowhere, from where and when it was last
	-- checked, its last moveTo; a sidestep under way, how many this time, the next no sooner than;
	-- paths (no straight runs) till pathUntil.
	stall: number,
	stallAt: Vector3,
	stallT: number,
	moveT: number,
	unstick: { at: Vector3, untilT: number }?,
	unsticks: number,
	nextUnstick: number,
	pathUntil: number,
	-- No piling up (CROWD): which it is of all that were ever spawned (of two standing in each
	-- other, the later one moves); it stepped out of one, and doesn't close in again till then.
	serial: number,
	crowdUntil: number,
}
type Roam = { player: Player, at: Vector3, untilT: number, nextAt: number, cfg: { [string]: any } }
type Feud = { foe: any, untilT: number } -- (foe: the summoned Minion it's on, till then)

type Ally = {
	owner: Player,
	opts: { [string]: any }, -- preys, bite, onDismiss?, onJump? (see Summoned)
	prey: Model?, -- who it's going for
	sent: Model?, -- who its summoner sent it at (Minions.command): first, while they last
	nextScan: number,
	moved: number, -- last got nearer whoever (or wherever) it's going for, at
	best: number?, -- ...the nearest it's got meanwhile
	nextJump: number,
	back: Vector3, -- behind its summoner: the way they were last going, reversed
	skip: { [Model]: number }, -- couldn't get to them: lets them be till then
	groanAt: number,
}

local Game
local defs: { [string]: Def } = {}
local live: { Minion } = {}
local byModel: { [Model]: Minion } = {}
-- However many are on you, a survivor is bitten at most once per BITE_GAP seconds, so a group
-- is dangerous (you can't fight them all) without shredding you before you can react.
local BITE_GAP = 0.9
-- A bite that knocks you flat: you're down KNOCK_TIME, then get KNOCK_UP on your feet (to swing or
-- shoot) before the one that floored you bites again.
local KNOCK_TIME = 1
local KNOCK_UP = 0.5
local lastBitten: { [Player]: number } = {}
local pausedUntil = 0 -- cutscenes (Minions.pauseFor)
local finishing: { [Player]: Minion } = {} -- victim -> the minion killing them
local fightHinted: { [Player]: boolean } = {} -- told (once a round) they can fight their way free
local agents: { [string]: { [string]: any } } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

-- Crouched in a bush (or anything tagged CONCEAL_TAG), you're only seen this close.
local BUSH_REVEAL = Config.Monster.BushRevealDistance or 9
local CONCEAL_TAG = "Concealment"
local STILL_SPEED = 1.5

local STALK_DEFAULTS = {
	range = 150,
	far = 58,
	near = 20,
	closeTime = 75,
	speed = 15,
	spot = 26,
	exposed = 5,
	patience = 3,
	light = 46,
	lightCone = 24,
	lightTime = 0.35,
	bold = 3,
	persist = 4,
	shake = 40,
	shakeTime = 1.5,
	giveUp = 30,
	perTarget = 1,
}
-- Who got away (shook a chase off), and when: their running feet don't call anything else for a
-- few seconds (the noise listener), so fleeing isn't a beacon.
local ESCAPE_GRACE = 8
local escapedAt: { [Player]: number } = {}
local CUE_VOLUME = { rustle = 0.85, step = 0.9, brush = 1, crack = 1.3, run = 1.2 }

-- Answering a shriek: how far one carries to an answering kind (its `answerRange` overrides), how
-- many of them go to each, and how close counts as its own.
local ANSWER_RANGE = 140
local ANSWER_MAX = 2
local ANSWER_SELF = 6
-- The last shriek a minion let out (the Noise listener tells who screamed from it).
local lastShriek: { at: Vector3, model: Model, def: Def, t: number }? = nil

-- A counter Minions.clear bumps, so last round's kills can't pay out or be inspected in this one.
local dropGen = 0
local rollDrop: (spec: any) -> number? -- (defined with Inspecting the dead)

local function d(def: Def, key: string, default: any): any
	local v = def[key]
	return if v == nil then default else v
end

-- How far `to` is from its root. (A def's `rise`: a giant's root is far over anyone's head, so
-- that much of the drop down to them isn't counted: it's how far off they are across the ground.)
local function offTo(m: any, to: Vector3): number
	local off = to - m.root.Position
	local rise = d(m.def, "rise", 0)
	if rise > 0 and off.Y < 0 then
		off = Vector3.new(off.X, math.min(0, off.Y + rise), off.Z)
	end
	return off.Magnitude
end

-- ...and the other way up: how far a creature `o` is from `m`'s root, for one that's after it (a
-- summoned one, Fighting back). `o` a giant, its `rise` of the climb up to its root isn't counted
-- either: they're at its legs.
local function offUp(m: any, o: any): number
	local off = o.root.Position - m.root.Position
	local rise = d(o.def, "rise", 0)
	if rise > 0 and off.Y > 0 then
		off = Vector3.new(off.X, math.max(0, off.Y - rise), off.Z)
	end
	return off.Magnitude
end

local function stalkOf(def: Def): { [string]: any }?
	local s = def.stalk
	if s == true then
		return {}
	end
	return if type(s) == "table" then s else nil
end

local function sc(cfg: { [string]: any }, key: string): any
	local v = cfg[key]
	return if v == nil then (STALK_DEFAULTS :: any)[key] else v
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = flat(v)
	return if f.Magnitude > 0.05 then f.Unit else fallback
end

-- Keeping clear: does the night say nothing goes for `p` (Minions.spared)? A hook that errors: no.
local function spared(p: Player?): boolean
	local f = Minions.spared
	if not f or not p then
		return false
	end
	local ok, yes = pcall(f, p)
	return ok and yes == true
end

-- Up in the air: does the night say `p` is up out of reach (Minions.aloft)? A hook that errors:
-- no. With `m`: not of one whose bite still gets to them up there.
local function aloft(p: Player?, m: any?): boolean
	local f = Minions.aloft
	if not f or not p then
		return false
	end
	local ok, yes = pcall(f, p)
	if not ok or yes ~= true then
		return false
	end
	local r = if m then Game.Survivors.root(p) else nil
	return not (m and r and r.Position.Y - m.root.Position.Y <= d(m.def, "reach", 3.2))
end

-- Let be: does the night say `m` lets `p` be (Minions.letsBe)? A hook that errors: no.
local function letsBe(m: any, p: Player?): boolean
	local f = Minions.letsBe
	if not f or not p or not m then
		return false
	end
	local ok, yes = pcall(f, m.model, p)
	return ok and yes == true
end

-- The middle of what `pos` is too near to (the nearest, flat), or nil. `grow`: each one's radius
-- times this (one already running keeps on out to SHUN.clear).
local function shunAt(pos: Vector3, grow: number?): Vector3?
	local best, bestD = nil, math.huge
	for _, spot in shunSpots do
		local dist = flat(spot.at - pos).Magnitude
		if dist < spot.radius * (grow or 1) and dist < bestD then
			best, bestD = spot.at, dist
		end
	end
	return best
end

function Minions.shunAt(pos: Vector3): Vector3?
	return shunAt(pos)
end

-- A place of the night's own everything keeps clear of, as of someone spared: `radius` (default
-- SHUN.radius) round `pos`, for `seconds` (default SHUN.scare; ask again to keep it up, with where
-- it is now). `key`: whose it is (one each). No `pos`: gone.
function Minions.scare(key: any, pos: Vector3?, radius: number?, seconds: number?)
	if key == nil then
		return
	end
	scares[key] = if pos
		then { at = pos, radius = radius or SHUN.radius, untilT = os.clock() + (seconds or SHUN.scare) }
		else nil
end

-- Every tick: where it's all going on.
local function shunSync(t: number)
	table.clear(shunSpots)
	if Minions.spared then
		for _, p in Game.Survivors.alivePlayers() do
			local r = spared(p) and Game.Survivors.root(p)
			if r then
				table.insert(shunSpots, { at = r.Position, radius = SHUN.radius })
			end
		end
	end
	for key, place in scares do
		if t >= place.untilT then
			scares[key] = nil
		else
			table.insert(shunSpots, place)
		end
	end
end

local function flatSpeed(part: BasePart): number
	return flat(part.AssemblyLinearVelocity).Magnitude
end

local leaveAfter: (m: Minion, player: Player) -> () -- (defined with Left for dead)

local function sfx(def: Def, which: string, where: Vector3, props: { [string]: any }?)
	local name = def.sounds and def.sounds[which]
	if name then
		if def.voice and not (props and props.PlaybackSpeed) then
			local p = if props then table.clone(props) else {}
			p.PlaybackSpeed = def.voice * (0.96 + math.random() * 0.08) -- (never twice the same)
			props = p
		end
		Net.Event:FireAllClients("Sfx", name, where, props)
	end
end

-- Screams: a minion's Alert rides its own body (a keyed sound: client/UI/Scares "SfxStart"), so
-- it stops the moment the thing dies instead of shrieking on over the body. A group let out with
-- one scream (Minions.scream) shares its key: any of them falling silences it.
local screams: { [Model]: string } = {}
local screamedAt: { [Model]: number } = {}
local screamSerial = 0
local SCREAM_MAX = 8 -- (seconds: the longest clip runs about this long)

local function hush(model: Model)
	local key = screams[model]
	if not key then
		return
	end
	for other, k in screams do
		if k == key then
			screams[other] = nil
		end
	end
	Net.Event:FireAllClients("SfxStop", key)
end

local function scream(models: { Model }, def: Def, props: { [string]: any }?)
	local name = def.sounds and def.sounds.Alert
	local first = models[1]
	local root = first and first.PrimaryPart
	if not name or not root then
		return
	end
	for _, mdl in models do
		hush(mdl)
	end
	screamSerial += 1
	local key = "scream" .. screamSerial
	local now = os.clock()
	for _, mdl in models do
		screams[mdl] = key
		screamedAt[mdl] = now
	end
	local p = if props then table.clone(props) else {}
	if def.voice and not p.PlaybackSpeed then
		p.PlaybackSpeed = def.voice * (0.96 + math.random() * 0.08)
	end
	p.MaxTime = SCREAM_MAX
	Net.Event:FireAllClients("SfxStart", key, name, root, p)
end

-- Let `models` (one, or a group that came out together) scream, on the first one's body: a night's
-- own "something was IN there!" (Night 1's kids). Their own alert when they go for someone
-- doesn't scream again over it.
function Minions.scream(models: Model | { Model }, props: { [string]: any }?)
	local list = if typeof(models) == "Instance" then { models } else models
	local m = list[1] and byModel[list[1]]
	if m then
		scream(list, m.def, props)
	end
end

local function setState(m: Minion, s: string, after: Player?)
	if m.state ~= s then
		m.state = s
		m.model:SetAttribute("MinionState", s)
	end
	local who = after or m.target
	m.model:SetAttribute("TargetId", if who then who.UserId else 0)
end

-- Its body lunges (BiteAt: EnemyRig's attack, a night's own client animation), as much of it as
-- fits where it stands (BiteFit, server/Clearance.lunge: 1 out in the open). It's governed at that
-- reach while the swing lasts.
local LUNGE_TIME = 3.6 -- (EnemyRig's attack: 5.97 s, played at 1.7)
local function lunge(m: Minion, t: number)
	local body = m.body or Clearance.body(m.model)
	m.body = body
	local fit = if body then Clearance.lunge(m.root, body) else 1
	fit = if fit < Clearance.LUNGE_MIN then 0 else math.floor(fit * 20 + 0.5) / 20
	m.lungeFit = fit
	m.lungeUntil = t + LUNGE_TIME
	if m.model:GetAttribute("BiteFit") ~= fit then
		m.model:SetAttribute("BiteFit", fit)
	end
	m.model:SetAttribute("BiteAt", t)
end

-- Going to look (see the header): it sets off for `pos`, or for where the night says to look at
-- that from. False: the night says it doesn't go (it didn't hear that).
local function goLook(m: Minion, pos: Vector3, radius: number?): boolean
	if shunAt(pos) then
		return false -- (Keeping clear: that's in the middle of it)
	end
	local at, linger = pos, nil :: number?
	if Minions.lookFrom then
		local ok, to, secs = pcall(Minions.lookFrom, m.model, pos, radius)
		if not ok then
			warn("[Minions] lookFrom error:", to)
		elseif to == false then
			return false
		elseif typeof(to) == "Vector3" then
			at = to
			linger = if typeof(secs) == "number" then secs else nil
		end
	end
	m.heard = at
	m.heardAt = os.clock()
	m.linger = linger
	m.lookAbout = nil
	return true
end

function Minions.define(kind: string, def: Def)
	defs[kind] = def
	local agent = { AgentRadius = 1, AgentHeight = 3, AgentCanJump = false, WaypointSpacing = 4 }
	for k, v in def.agent or {} do
		agent[k] = v
	end
	agent.Costs = Steer.costs(agent.Costs) -- (through fire on the ground only with no way round)
	agents[kind] = agent
end

-- Every enemy appears ONCE per round: a nest or an event spawns it, and once it's dead it stays
-- dead (no respawns, no endless waves). `spawnOnce` makes event triggers safe to re-fire.
local spawnedIds: { [string]: boolean } = {}

function Minions.spawnOnce(id: string, kind: string, cf: CFrame): Model?
	if spawnedIds[id] then
		return nil
	end
	spawnedIds[id] = true
	return Minions.spawn(kind, cf)
end

-- No piling up (2026-12-14) -----------------------------------------------------------------------
-- Seen in the playtests: a pack at someone climbed itself. One stood at them, the next walked into
-- its back, was shoved up it, found it underfoot and stood on it, and so on: creatures on each
-- other's heads and on the player's, up a house's wall and onto its roof (feet in the roof slab,
-- heads in a ceiling). Four things, all of them off with CROWD.on = false (as it was until
-- 2026-12-14; live in Studio: GigglesDebug `crowd on|off`):
--   - Live ones don't collide with each other: every part of one is in the collision group
--     CROWD.group, which doesn't collide with itself and meets every other group exactly as Default
--     does (squared with whatever groups there are every CROWD.sync seconds: Items' "Ragdoll", the
--     car's riders). Nothing underfoot to stand on, nothing to be shoved up by. Players, cars, walls,
--     rounds and bodies meet them as ever. (Limp, a body's in "Ragdoll" as before: goLimp.)
--   - At whoever it's after (a chase within CROWD.near of its reach, so held off them by a wall
--     too; a summoned one's hold, a wild one's fighting one back), one that's standing in older
--     ones (nearer than CROWD.gap of their two radii) steps out of them, CROWD.step studs at
--     CROWD.speed, and stays out CROWD.wait seconds before it closes in again; one that was
--     straight behind steps back and to a side, so it comes in beside them next. Without it they'd
--     all end up in the one spot. The first there keep their places; the rest stand round and
--     behind, trying again. Not through a wall.
--     A step never takes it in on its target (nearer than it holds off them: along past them
--     instead, or it stays put).
--   - Closing in with a clear run (within CROWD.brake of its reach), a chase makes for a spot
--     CROWD.short of its reach short of them, not for their middle: it stops there by itself
--     instead of a stride later, in their legs.
--   - One that finds itself up on whoever it's after (its feet CROWD.head over theirs, as near
--     across as its own radius + CROWD.over: off a ledge, or shoved there) steps CROWD.off studs
--     back off them.
local CROWD = {
	on = true, -- the switch
	group = "Minion", -- their collision group
	sync = 5, -- seconds between squaring it with Default
	gap = 0.65, -- of two's radii together: nearer than that, one's standing in the other
	step = 2.5, -- studs a step out of them...
	speed = 9, -- ...at this walk speed at most
	wait = 1.5, -- seconds it then gives them before closing in again
	near = 2, -- studs past its reach of its target: from there in, it minds who it's standing in
	brake = 6, -- studs past its reach: from there in, it makes for its standing spot...
	short = 0.55, -- ...this share of its reach short of them (it holds at 0.7)
	head = 1.5, -- studs its feet are over its target's: it's up on them...
	over = 1, -- ...if it's this near across, past its own radius
	off = 6, -- studs back it steps off them
}
local serials = 0
local crowdAt = -math.huge

-- CROWD.group, registered and squared with Default. False: it couldn't be (they stay in Default).
local function crowdSync(): boolean
	crowdAt = os.clock()
	return (
		pcall(function()
			if not PhysicsService:IsCollisionGroupRegistered(CROWD.group) then
				PhysicsService:RegisterCollisionGroup(CROWD.group)
			end
			for _, g in PhysicsService:GetRegisteredCollisionGroups() do
				local with = if g.name == CROWD.group
					then false
					else PhysicsService:CollisionGroupsAreCollidable("Default", g.name)
				if PhysicsService:CollisionGroupsAreCollidable(CROWD.group, g.name) ~= with then
					PhysicsService:CollisionGroupSetCollidable(CROWD.group, g.name, with)
				end
			end
		end)
	)
end

local function crowdParts(model: Model, group: string)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = group
		end
	end
end

-- A new one joins (and whatever's put on it later, while it's on its feet).
local function crowdJoin(model: Model)
	serials += 1
	if CROWD.on and crowdSync() then
		crowdParts(model, CROWD.group)
	end
	model.DescendantAdded:Connect(function(p)
		if CROWD.on and p:IsA("BasePart") and byModel[model] then
			p.CollisionGroup = CROWD.group
		end
	end)
end

-- The switch, live: every one on its feet changes over. No argument: which it is.
function Minions.crowd(on: boolean?): string
	if on ~= nil and on ~= CROWD.on then
		CROWD.on = on
		local group = if on and crowdSync() then CROWD.group else "Default"
		for _, m in live do
			crowdParts(m.model, group)
		end
	end
	return "creatures don't pile up: " .. (if CROWD.on then "on" else "off")
end

-- At `at` (whoever it's after: `whom`, if that's a creature; it holds `hold` studs off them) and
-- standing in older ones: where to step to, out of them; and whether it's to stay where it is
-- rather than close in (it just stepped out of someone, or has within CROWD.wait: it gives them
-- room before it tries again).
local function crowdStep(m: Minion, at: Vector3, t: number, hold: number, whom: Minion?): (Vector3?, boolean)
	if not CROWD.on then
		return nil, false
	end
	local here = m.root.Position
	local push = Vector3.zero
	local any = false
	for _, o in live do
		if o.serial < m.serial and o ~= whom then
			local off = here - o.root.Position
			if math.abs(off.Y) < 6 then
				local across = Vector3.new(off.X, 0, off.Z)
				local depth = (m.radius + o.radius) * CROWD.gap - across.Magnitude
				if depth > 0 then
					any = true
					if across.Magnitude > 0.05 then
						push += across.Unit * depth
					end
				end
			end
		end
	end
	if not any then
		return nil, t < m.crowdUntil
	end
	m.crowdUntil = t + CROWD.wait
	-- (Straight back from its target, it's behind one, between two or dead on one: off to a side as
	-- well, its own side by its number, so its next try comes in beside them.)
	local out = Vector3.new(here.X - at.X, 0, here.Z - at.Z)
	local back = if out.Magnitude > 0.5 then out.Unit else -flatUnit(m.root.CFrame.LookVector, Vector3.zAxis)
	local way = if push.Magnitude > 0.05 then push.Unit else back
	if way:Dot(back) > 0.8 then
		way = (back + Vector3.new(-back.Z, 0, back.X) * (if m.serial % 2 == 0 then 1 else -1)).Unit
	end
	local to = here + way * CROWD.step
	-- (Never in on its target: nearer than `hold`, the step's along past them, or it stays put.)
	local toOff = Vector3.new(to.X - at.X, 0, to.Z - at.Z).Magnitude
	if toOff < hold and toOff < out.Magnitude then
		local along = way - back * way:Dot(back)
		if along.Magnitude < 0.3 then
			return nil, true
		end
		to = here + along.Unit * CROWD.step
	end
	if Clearance.blocked(here, to) then
		return nil, true
	end
	m.humanoid.WalkSpeed = math.min(m.humanoid.WalkSpeed, CROWD.speed)
	return to, true
end

-- Standing on `r` (whoever it's after: their legs, their shoulders, their head)? Where to step
-- off to: back from them.
local function crowdOn(m: Minion, r: BasePart): Vector3?
	local here = m.root.Position
	local at = r.Position
	local out = Vector3.new(here.X - at.X, 0, here.Z - at.Z)
	-- (Their feet: a survivor's root is 3 studs over them. Not a giant, a def with `rise`: it
	-- stands over them, not on them, and at a run its own feet are a stud or two off this sum.)
	if
		d(m.def, "rise", 0) > 0
		or here.Y - m.footOff < at.Y - 3 + CROWD.head
		or out.Magnitude > m.radius + CROWD.over
	then
		return nil
	end
	local back = if out.Magnitude > 0.3 then out.Unit else -flatUnit(m.root.CFrame.LookVector, Vector3.zAxis)
	return here + back * CROWD.off
end

function Minions.spawn(kind: string, cf: CFrame): Model?
	local def = defs[kind]
	if not def then
		warn("[Minions] unknown kind", kind)
		return nil
	end
	local model = def.build(cf)
	local root = model.PrimaryPart
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		warn("[Minions] build must give a PrimaryPart and a Humanoid:", kind)
		model:Destroy()
		return nil
	end
	model:SetAttribute("Minion", def.alias or kind)
	model:SetAttribute("MinionState", "Idle")
	humanoid.WalkSpeed = d(def, "wander", 5)
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	model.Parent = workspace:FindFirstChild("Minions")
		or (function()
			local f = Instance.new("Folder")
			f.Name = "Minions"
			f.Parent = workspace
			return f
		end)()
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	if def.onSpawn then
		task.spawn(def.onSpawn, model)
	end
	local t = os.clock()
	local m: Minion = {
		kind = kind,
		def = def,
		model = model,
		root = root,
		humanoid = humanoid,
		home = cf.Position,
		health = d(def, "health", 2),
		hurtAt = 0,
		healT = t,
		state = "Idle",
		target = nil,
		lastBite = 0,
		hurtUntil = 0,
		poiseUntil = 0,
		nextWander = 0,
		nextPath = 0,
		nextCue = t + 1 + math.random() * 3,
		alertAt = 0,
		-- Each minion owns its Path: computes on a shared one would hand out each other's routes.
		path = PathfindingService:CreatePath(agents[kind]),
		waypoints = {},
		wp = 0,
		heard = nil,
		heardAt = 0,
		heardNear = math.huge,
		heardNearAt = 0,
		linger = nil,
		lookAbout = nil,
		body = nil,
		lungeFit = 0,
		lungeUntil = 0,
		alerted = {},
		returning = false,
		stalk = if stalkOf(def)
			then {
				target = nil,
				progress = 0,
				exposure = 0,
				lit = 0,
				bold = 0,
				goal = nil,
				nextGoal = 0,
				fullAt = nil,
				retreatUntil = 0,
				calmUntil = 0,
				lostAt = nil,
				lastSeen = nil,
				cooldown = {},
				lastT = t,
			}
			else nil,
		walkTo = nil,
		walkSpeed = 0,
		ignore = {},
		roam = nil,
		stuck = 0,
		stuckT = t,
		stuckBest = nil,
		stuckFor = nil,
		noPath = false,
		radius = agents[kind].AgentRadius or 1,
		footOff = root.Size.Y / 2 + humanoid.HipHeight + (if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else 0),
		side = nil,
		sideKey = nil,
		sideUntil = 0,
		fireBest = nil,
		fireT = t,
		fireSeen = 0,
		braveUntil = 0,
		steerOpts = {},
		steer = "-",
		stall = 0,
		stallAt = root.Position,
		stallT = t,
		moveT = 0,
		unstick = nil,
		unsticks = 0,
		nextUnstick = 0,
		pathUntil = 0,
		serial = serials,
		crowdUntil = 0,
	}
	table.insert(live, m)
	byModel[model] = m
	crowdJoin(model)
	return model
end

local endFinisher: (Minion, boolean) -> () -- (below, with the finishers)

local function remove(m: Minion)
	hush(m.model)
	screamedAt[m.model] = nil
	byModel[m.model] = nil
	local i = table.find(live, m)
	if i then
		table.remove(live, i)
	end
end

function Minions.clear()
	for _, m in table.clone(live) do
		endFinisher(m, false)
	end
	table.clear(scares) -- (Keeping clear: the night's own places)
	table.clear(shunSpots)
	table.clear(finishing)
	table.clear(fightHinted)
	table.clear(spawnedIds)
	table.clear(lastBitten)
	pausedUntil = 0 -- (round start/end: the last night's cutscene pause doesn't carry over)
	for _, m in table.clone(live) do
		remove(m)
		m.model:Destroy()
	end
	local folder = workspace:FindFirstChild("Minions")
	if folder then
		folder:ClearAllChildren()
	end
	dropGen += 1 -- (what the dead had on them goes with their bodies)
	lastShriek = nil
	table.clear(escapedAt)
end

function Minions.count(kind: string?): number
	local n = 0
	for _, m in live do
		if not kind or m.kind == kind then
			n += 1
		end
	end
	return n
end

-- Is anything coming for `player` right now?
function Minions.isChased(player: Player): boolean
	for _, m in live do
		if m.target == player then
			return true
		end
	end
	return false
end

-- Finishers ---------------------------------------------------------------------------------

-- Ends m's finisher. `broken`: a hit knocked it off them (they live); else they're released dead.
function endFinisher(m: Minion, broken: boolean)
	local f = m.finisher
	if not f then
		return
	end
	m.finisher = nil
	if f.tween then
		f.tween:Cancel() -- (a scripted hold still moving them: they drop from where they are)
	end
	m.model:SetAttribute("KillAt", nil)
	m.model:SetAttribute("KillSeq", nil)
	local player = f.player
	if finishing[player] ~= m then
		return
	end
	finishing[player] = nil
	player:SetAttribute("Grabbed", nil)
	player:SetAttribute("Finisher", nil)
	Net.Event:FireClient(player, "Finisher", nil)
	local r = Game.Survivors.root(player)
	if r then
		r.Anchored = false
	end
	if broken and r then
		local t = os.clock()
		r.AssemblyLinearVelocity = flatUnit(r.Position - m.root.Position, -m.root.CFrame.LookVector) * 30
			+ Vector3.new(0, 12, 0)
		lastBitten[player] = t + 2.5 -- a moment to get away before anything bites again
		m.hurtUntil = math.max(m.hurtUntil, t + 1.4)
		Net.Event:FireClient(player, "Notify", "It let go. RUN.", Color3.fromRGB(255, 200, 120))
	end
end

-- Anyone in a seat (a car, a cart) is out of reach: enemies don't see, bite, knock or drag them
-- out. They lose interest and go back to wandering until the player gets out.
-- Left for dead ---------------------------------------------------------------------------------
-- A kill that wasn't the end (they had a life to spare: Round comes back to them where they fell):
-- it thinks it's done, and goes. It walks off away from the body, and once nobody's close enough
-- to watch it go (or it's been walking a good while), it's gone for good.
function Minions.leave(model: Model, from: Vector3?)
	local m = byModel[model]
	if not m or m.leaving or m.ally or m.def.stays then
		return -- (`stays`: it's there all night, whoever it's killed)
	end
	m.target = nil
	m.door = nil
	m.returning = false
	if m.stalk then
		m.stalk.target = nil
	end
	local here = m.root.Position
	local origin = from or here
	local away = flatUnit(here - origin, m.root.CFrame.LookVector)
	m.leaving = { from = origin, goal = here + away * 90, untilT = os.clock() + 14 }
	setState(m, "Idle")
end

-- (After the death's been handled: only if they're coming back.)
function leaveAfter(m: Minion, player: Player)
	local r = Game.Survivors.root(player)
	local at = if r then r.Position else m.root.Position
	task.delay(0.6, function()
		if byModel[m.model] == m and Game.Round and Game.Round.isRespawning(player) then
			Minions.leave(m.model, at)
		end
	end)
end

-- A night's own killing blow (Night 4's bigfoot charge): mark it as an attack (Round: with a life
-- to spare they come to where they fell) and, if they're coming back, it leaves.
function Minions.leftForDead(model: Model, player: Player)
	player:SetAttribute("Attacked", true)
	local m = byModel[model]
	if m then
		leaveAfter(m, player)
	end
end

-- Anyone alive close enough to see it (clear line) within `radius`.
local function inView(m: Minion, radius: number): boolean
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		local offset = if r then r.Position - m.root.Position else nil
		if offset and offset.Magnitude < radius and workspace:Raycast(m.root.Position, offset, rayParams) == nil then
			return true
		end
	end
	return false
end

local function seated(player: Player): boolean
	if player:GetAttribute("Riding") then
		return true
	end
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

-- Finisher sequences (def.finisher.sequence = { keys }): a scripted hold instead of the two
-- blows (Night 1's bigfoot: up overhead, slammed down, a roar in the face, hurled). Each key, at
-- `t` seconds from the grab (in order):
--   to = CFrame      where their root goes, in the hold's frame: origin on the ground under its
--                    root, -Z toward where they stood (CFrame.new(0, 3, -4): in front of it, about
--                    standing height); CFrame.Angles(0, math.pi, 0) turns them to face it
--   ease = 0.3, style = "Quad", dir = "Out"   how they get there (a Tween; Enum names)
--   sound = name | { name, props }   as it starts, at its head (a def sound key: "Alert", "Bite",
--                    "Hit", "Die"; or any Sounds name)
--   shake = n, rumble = s   their kill cam jolts n hard, held s seconds ("FinisherShake")
--   flash = true     their screen flashes red as on a bite (no damage)
--   impact = { sound, shake, rumble, flash }   the same, the moment they land (t + ease)
--   beat = "name"    sets the model's KillBeat ("name#n@t0") for its own animations (EnemyRig
--                    strikes on "slam" / "strike" beats; a night's own rig can do the rest)
-- `cam` (passed on to client/EnemyFX): "eyes" sees it from their own head instead of a close-up
-- of its face. The kill comes at `time` as ever: thrown `throw` studs/s (`throwLift` of that up,
-- default 0.45). A hit on it still breaks it off at any point (the hold's tween is cancelled).
local function finisherCue(m: Minion, cue: any, where: Vector3)
	local name, props = cue, nil
	if type(cue) == "table" then
		name, props = cue[1], cue[2]
	end
	if type(name) ~= "string" then
		return
	end
	if m.def.sounds and m.def.sounds[name] then
		sfx(m.def, name, where, props)
	else
		Net.Event:FireAllClients("Sfx", name, where, props)
	end
end

local function finisherHit(m: Minion, player: Player, at: { [string]: any }, where: Vector3)
	if at.sound then
		finisherCue(m, at.sound, where)
	end
	if at.shake then
		Net.Event:FireClient(player, "FinisherShake", at.shake, at.rumble or 0)
	end
	if at.flash then
		Net.Event:FireClient(player, "Bitten", where, 0)
	end
end

-- Plays a finisher's scripted hold from `t0`; false once it's been broken off (or they're gone).
local function playSequence(m: Minion, player: Player, keys: { any }, base: CFrame, vr: BasePart, t0: number): boolean
	local beats = 0
	for _, key in keys do
		local wait = t0 + (key.t or 0) - os.clock()
		if wait > 0 then
			task.wait(wait)
		end
		local f = m.finisher
		if f == nil or finishing[player] ~= m or not vr.Parent then
			return false
		end
		if key.beat then
			beats += 1
			m.model:SetAttribute("KillBeat", string.format("%s#%d@%.2f", key.beat, beats, t0)) -- (fresh each time)
		end
		local head = m.model:FindFirstChild("Head")
		finisherHit(m, player, key, if head and head:IsA("BasePart") then head.Position else m.root.Position)
		if key.to then
			local ease = key.ease or 0.3
			local info = TweenInfo.new(
				ease,
				(Enum.EasingStyle :: any)[key.style or "Quad"],
				(Enum.EasingDirection :: any)[key.dir or "Out"]
			)
			if f.tween then
				f.tween:Cancel()
			end
			local tween = TweenService:Create(vr, info, { CFrame = base * key.to })
			f.tween = tween
			tween:Play()
			local impact = key.impact
			if impact then
				task.delay(ease, function()
					if m.finisher == f and finishing[player] == m then
						finisherHit(m, player, impact, vr.Position)
					end
				end)
			end
		end
	end
	return true
end

-- Starts m's kill animation on `player` (their next blow would kill). False if it can't (no
-- finisher, the dice, they're already held, they're in a seat, no body): the caller kills them
-- the normal way.
function Minions.finisher(model: Model, player: Player, force: boolean?): boolean
	local m = byModel[model]
	if not m or m.finisher or m.humanoid.Health <= 0 then
		return false
	end
	local cfg = m.def.finisher
	if not cfg then
		return false
	end
	cfg = if type(cfg) == "table" then cfg else {}
	if not force and math.random() > (cfg.chance or 0.85) then
		return false
	end
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local vr = Game.Survivors.root(player)
	if
		not h
		or not vr
		or h.Health <= 0
		or spared(player) -- (Keeping clear)
		or letsBe(m, player) -- (Let be)
		or finishing[player]
		or player:GetAttribute("Grabbed")
		or player:GetAttribute("Hidden")
		or player:GetAttribute("CareerCuffing") -- (a cop's arresting them: the creatures lose interest)
		or seated(player)
		or Dodge.refuse(player, "Grab") -- (mid dodge roll, server/Dodge: it closes on nothing)
	then
		return false
	end
	local t = os.clock()
	local dur = cfg.time or 2
	finishing[player] = m
	local fin: { player: Player, untilT: number, tween: Tween? } = { player = player, untilT = t + dur }
	m.finisher = fin
	player:SetAttribute("Grabbed", true)
	player:SetAttribute("Finisher", m.kind)
	m.humanoid.WalkSpeed = 0
	m.humanoid:MoveTo(m.root.Position)
	-- Face each other, the victim held at arm's length (off their feet for the big ones).
	local here = m.root.Position
	local dir = flatUnit(vr.Position - here, m.root.CFrame.LookVector)
	m.root.CFrame = CFrame.lookAt(here, here + dir)
	local reach = cfg.reach or math.max(2.4, d(m.def, "reach", 3.2) * 0.7)
	local at = here + dir * reach
	local y = vr.Position.Y + (cfg.lift or 0)
	local held = CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(here.X, y, here.Z))
	vr.Anchored = true
	local seq = cfg.sequence
	-- (A scripted hold's frame: on the ground under its root, -Z toward where they stood.)
	local stand = h.HipHeight + vr.Size.Y / 2
	local floor = vr.Position.Y - stand
	local base = CFrame.lookAt(Vector3.new(here.X, floor, here.Z), Vector3.new(here.X + dir.X, floor, here.Z + dir.Z))
	if seq then
		m.model:SetAttribute("KillSeq", true) -- (EnemyRig: its KillBeat cues, not the two blows)
	else
		local grab = TweenService:Create(
			vr,
			TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = held }
		)
		fin.tween = grab
		grab:Play()
	end
	-- (Its blows are EnemyRig's attack too: as much of the swing as fits here. server/Clearance.)
	local body = m.body or Clearance.body(m.model)
	m.body = body
	local fit = if body then Clearance.lunge(m.root, body) else 1
	m.model:SetAttribute("BiteFit", if fit < Clearance.LUNGE_MIN then 0 else fit)
	m.model:SetAttribute("KillDur", dur)
	m.model:SetAttribute("KillAt", t)
	scream({ m.model }, m.def)
	local head = m.model:FindFirstChild("Head") :: BasePart? or m.root
	Net.Event:FireClient(player, "Finisher", head, dur, cfg.cam)
	if not fightHinted[player] then
		-- (Once a round: you're not helpless. Your own swing or shot breaks it off.)
		fightHinted[player] = true
		Net.Event:FireClient(player, "Notify", "Hit it. Make it let go.", Color3.fromRGB(232, 224, 210))
	end
	task.spawn(function()
		if seq then
			-- Its own scripted hold (see Finisher sequences), unless someone breaks it off first.
			if not playSequence(m, player, seq, base, vr, t) then
				return
			end
		else
			-- Two blows, then it's over (unless someone breaks it off first).
			for _, at_ in { 0.5, 0.82 } do
				task.wait(dur * at_ - (os.clock() - t))
				if m.finisher == nil or finishing[player] ~= m then
					return
				end
				sfx(m.def, "Bite", m.root.Position)
				Net.Event:FireClient(player, "Bitten", m.root.Position, 0)
				vr.CFrame = held * CFrame.new(0, 0, 0.35) * CFrame.Angles(math.rad(math.random(-14, 14)), 0, 0)
			end
		end
		task.wait(math.max(0, t + dur - os.clock()))
		if m.finisher == nil or finishing[player] ~= m then
			return
		end
		local def = m.def
		Net.Event:FireClient(
			player,
			"Card",
			d(def, "killTitle", "YOU WERE OVERWHELMED"),
			d(def, "killText", "They were small. There were many."),
			3
		)
		Net.Event:FireAllClients("Feed", player.DisplayName .. " " .. d(def, "feedText", "was overwhelmed") .. ".")
		player:SetAttribute("DeathCause", d(def, "resultText", "Overwhelmed"))
		player:SetAttribute("Attacked", true) -- (Round: with a life to spare, you come to where you fell)
		leaveAfter(m, player)
		endFinisher(m, false)
		local throw = cfg.throw or 0
		if throw > 0 then
			vr.AssemblyLinearVelocity = dir * throw + Vector3.new(0, throw * (cfg.throwLift or 0.45), 0)
		end
		if h.Health > 0 then
			h:TakeDamage(h.Health + 1)
		end
	end)
	return true
end

-- Inspecting the dead ------------------------------------------------------------------------
-- A survivor's kill pays them what it had on it straight away (its `drops`, rolled as it dies:
-- rounds through Gun.foundAmmo, coins through Round.reward). Its body is left to look over:
-- "Inspect" (E). Whoever does thinks what they make of it (a thought on their own screen: the
-- def's `inspect` lines, else INSPECT[kind], else a plain one). Looked over once, that's that.
local INSPECT: { [string]: { string } } = {
	Classmate = {
		"It weighs nothing. Like there's no one inside the clothes.",
		"Cold as the ground. It's been dead a long time.",
		"A name tag on the collar, the name scratched out. Class 2B.",
	},
	SchoolRat = { "A rat. Bigger than any rat should be.", "Its teeth are too long for its mouth." },
	HallCreep = {
		"Its arms reach past its knees. Made for halls like these.",
		"No eyes. Just skin where they should be.",
	},
	ForestCreep = {
		"Even dead, it's still grinning.",
		"Its legs are longer than I am tall.",
		"The grin goes all the way back to its ears.",
	},
	CaveBat = { "Wings thin as paper. My light shows through them.", "No eyes. It found me by sound." },
	Blindling = { "Pale as a grub. It's never seen daylight.", "No eyes at all. It hunted by sound." },
	LostMiner = {
		"His lamp's still lit. How long has he been down here?",
		"The name on his helmet's been scratched off.",
	},
	WanderingMiner = {
		"His boots are worn through. He's been walking for years.",
		"Dust in his mouth, all the way down.",
	},
	Husk = { "Dry as paper inside. Something wore it like a coat.", "Hollow. It was hollow the whole time." },
	Cultist = { "Under the hood, his eyes are sewn shut.", "A mark burned into his palm. The same as the doors." },
	ChoirSeeker = { "He was humming right up to the end.", "His lips are stitched. The humming came from his chest." },
	TempleRat = { "Its fur's singed in the shape of a mark.", "A rat, fat on whatever they leave down here." },
	WoodsDog = { "No collar. Ribs like a washboard.", "Black to the gums. That's not a dog's mouth." },
	CampDog = { "A camp tag on its collar. Somebody's dog, once.", "It was starving. It still came for me." },
	Rat = { "A rat, fat on whatever's in the bins.", "It's still twitching. I don't look again." },
	Gnome = { "It's... painted clay. But it bled.", "A painted smile. Real teeth behind it." },
	Bigfoot = { "It's real. Nobody's ever going to believe this.", "Its hands are almost human." },
}
local INSPECT_DEFAULT = { "It's not getting up again.", "Whatever it was, it's done." }

local function inspectable(m: Minion, killer: Player, noLoot: boolean?)
	local drops = if noLoot then nil else m.def.drops
	local rounds = if type(drops) == "table" then rollDrop(drops.ammo) else nil
	local coins = if type(drops) == "table" then rollDrop(drops.coins) else nil
	local gen = dropGen
	local root = m.root
	-- The loot: the killer's, a beat after it drops (so it reads after the kill, not over it).
	task.delay(0.5, function()
		if gen ~= dropGen or not killer.Parent then
			return
		end
		if rounds and Game.Gun and Game.Gun.foundAmmo then
			Game.Gun.foundAmmo(killer, rounds, nil, root.Position)
		end
		if coins then
			Game.Round.reward(killer, coins, "Off the body")
		end
		if (rounds or coins) and RunService:IsStudio() then
			print(string.format("[Minions] the %s had %d rounds, %d coins", m.kind, rounds or 0, coins or 0))
		end
	end)
	local spot = Instance.new("Attachment")
	spot.Name = "InspectAt"
	spot.Parent = root
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Inspect"
	prompt.ActionText = "Inspect"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0.6
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	local done = false
	prompt.Triggered:Connect(function(player)
		if
			done
			or gen ~= dropGen
			or not Game.Survivors.isAlive(player)
			or player:GetAttribute("Hidden")
			or not Seated.canReach(player.Character, root)
		then
			return
		end
		done = true
		spot:Destroy()
		local lines = m.def.inspect or INSPECT[m.kind] or INSPECT_DEFAULT
		Net.Event:FireClient(player, "Thought", lines[math.random(1, #lines)])
	end)
end

-- { chance, min, max } (or { chance = , min = , max = }): how many it drops this time, or nil.
function rollDrop(spec: any): number?
	if type(spec) ~= "table" then
		return nil
	end
	local chance = tonumber(spec.chance or spec[1]) or 0
	if math.random() >= chance then
		return nil
	end
	local lo = math.max(1, math.floor(tonumber(spec.min or spec[2]) or 1))
	local hi = math.max(lo, math.floor(tonumber(spec.max or spec[3]) or lo))
	return math.random(lo, hi)
end

-- The dead, for the rest of the round (a bat still knocks them about: Minions.smackBody).
local bodies: { [Model]: { settle: number } } = setmetatable({}, { __mode = "k" }) :: any

-- Freeze a body where it lies (it stops blocking anyone, and nothing has to simulate it).
local function settleBody(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
end

-- Go limp: drop the joints so it crumples. (A rigid creature, a bat or a rat in pieces, only lets
-- go of its Root and drops whole; a skinned body falls on its sockets.) Its pieces go in Items'
-- "Ragdoll" group: solid against the world, not each other (or they'd shove apart at the joints).
local function goLimp(m: Minion)
	local rigid = m.model:GetAttribute("RigidDeath") == true
	local sockets = m.model:FindFirstChildWhichIsA("BallSocketConstraint", true) ~= nil
	local group = if PhysicsService:IsCollisionGroupRegistered("Ragdoll") then "Ragdoll" else nil
	for _, j in m.model:GetDescendants() do
		if j:IsA("Motor6D") then
			if not rigid or j.Name == "Root" then
				j.Enabled = false
			end
		elseif j:IsA("AnimationConstraint") then
			if sockets then
				j.Enabled = false
			end
		elseif j:IsA("BasePart") then
			j.CanCollide = true -- every piece rests on the floor while it settles
			if group then
				j.CollisionGroup = group
			end
		end
	end
	m.humanoid:ChangeState(Enum.HumanoidStateType.Physics)
end

-- Second wind (def.secondWind = { after = 5, health = 0.5, heave = 1, onFall, onRise }): the
-- first time it's killed it only plays dead. It goes down exactly as it would for good (the Die
-- sound, limp, MinionState "Dead", a body you can bat about), but nothing's paid out and it's out
-- of the fight: no AI, and hits do nothing. `after` seconds on it heaves itself back up onto its
-- feet (`heave` seconds, facing the nearest of you) at `health` of its full health, and goes for
-- the nearest of you. The next death is for good (drops, reward, body). The night's own:
-- onFall(model, killer) as it goes down, onRise(model) as it starts to get up.
local windUsed: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- May it pick `p` out by itself (def.prey; no such hook: anyone)? A hook that errors says yes.
local function isPrey(m: Minion, p: Player): boolean
	if spared(p) or letsBe(m, p) then
		return false -- (Keeping clear; Let be)
	end
	local prey = m.def.prey
	if not prey then
		return true
	end
	local ok, yes = pcall(prey, m.model, p)
	return not ok or yes ~= false
end

local function rise(m: Minion, cfg: { [string]: any }, joints: { any }, parts: { [BasePart]: { any } })
	local model = m.model
	local body = bodies[model]
	if body then
		body.settle += 1 -- (a bat's settle still pending on it: not now)
		bodies[model] = nil
	end
	for part, was in parts do
		if part.Parent then
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = was[1], was[2], was[3], was[4]
			part.CollisionGroup = was[5]
		end
	end
	-- Up onto its feet where it lies, facing the nearest of you.
	local root = m.root
	local here = root.Position
	local hit = workspace:Raycast(here + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), rayParams)
	local floorY = if hit then hit.Position.Y else here.Y
	local at = Vector3.new(here.X, floorY + m.humanoid.HipHeight + root.Size.Y / 2, here.Z)
	local face = flatUnit(root.CFrame.LookVector, Vector3.zAxis)
	local nearest, nearD = nil, math.huge
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r and (r.Position - here).Magnitude < nearD and isPrey(m, p) then
			nearest, nearD = p, (r.Position - here).Magnitude
			face = flatUnit(r.Position - here, face)
		end
	end
	local heave = cfg.heave or 1
	root.Anchored = true
	for _, j in joints do
		if j.Parent then
			j.Enabled = true
		end
	end
	setState(m, "Idle")
	TweenService:Create(root, TweenInfo.new(heave, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.lookAt(at, at + face),
	}):Play()
	if cfg.onRise then
		task.spawn(cfg.onRise, model)
	end
	task.delay(heave, function()
		if not model.Parent then
			return
		end
		local was = parts[root]
		root.Anchored = if was then was[1] else false
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
		m.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		m.health = math.max(1, math.ceil(d(m.def, "health", 2) * (cfg.health or 0.5)))
		HpBar.mend(model, m.health, d(m.def, "health", 2))
		m.hurtAt = os.clock() -- (up hurt: def.regen's wait starts over)
		m.hurtUntil, m.poiseUntil = 0, 0
		m.target, m.heard, m.roam, m.door = nil, nil, nil, nil
		m.returning = false
		table.clear(m.alerted)
		table.insert(live, m)
		byModel[model] = m
		if nearest and Game.Survivors.isAlive(nearest) then
			Minions.engage(model, nearest, true) -- (straight back at you: the night roars for it)
		end
	end)
end

local function playDead(m: Minion, killer: Player?, cfg: { [string]: any })
	windUsed[m.model] = true
	endFinisher(m, true)
	remove(m)
	-- (How it was, to put back when it gets up.)
	local joints: { any } = {}
	local parts: { [BasePart]: { any } } = {}
	for _, j in m.model:GetDescendants() do
		if (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) and j.Enabled then
			table.insert(joints, j)
		elseif j:IsA("BasePart") then
			parts[j] = { j.Anchored, j.CanCollide, j.CanQuery, j.CanTouch, j.CollisionGroup }
		end
	end
	-- (cfg.down: knocked flat, not killed: Minions.floor. "Down" to everyone who reads the state,
	-- so nothing counts it dead, and its hit sound, not its death's.)
	setState(m, if cfg.down then "Down" else "Dead")
	sfx(m.def, if cfg.down then "Hit" else "Die", m.root.Position)
	m.humanoid.WalkSpeed = 0
	goLimp(m)
	if cfg.onFall then
		task.spawn(cfg.onFall, m.model, killer)
	end
	-- A body like any other meanwhile (settles, a bat knocks it about).
	local body = { settle = 1 }
	bodies[m.model] = body
	task.delay(3, function()
		if m.model.Parent and bodies[m.model] == body and body.settle == 1 then
			settleBody(m.model)
		end
	end)
	task.delay(cfg.after or 5, function()
		if m.model.Parent then
			rise(m, cfg, joints, parts)
		end
	end)
end

local function die(m: Minion, killer: Player?)
	local wind = m.def.secondWind
	if wind and not windUsed[m.model] then
		playDead(m, killer, if type(wind) == "table" then wind else {}) -- (it isn't, yet: Second wind)
		return
	end
	endFinisher(m, true)
	remove(m)
	setState(m, "Dead")
	sfx(m.def, "Die", m.root.Position)
	m.humanoid.WalkSpeed = 0
	goLimp(m)
	if m.def.onDeath then
		task.spawn(m.def.onDeath, m.model, killer)
	end
	if killer and Game and Game.Round then
		-- (Career: no reward and no word for a kill, nothing off the body either: the money there is
		-- the heist's, and the notices would pile up. The body's still there to look over.)
		local career = Game.Round.isCareer ~= nil and Game.Round.isCareer()
		if not career then
			Game.Round.reward(
				killer,
				d(m.def, "reward", 1),
				"Killed a " .. d(m.def, "rewardName", string.lower(m.kind))
			)
		end
		inspectable(m, killer, career)
	end
	-- Dead stays dead: the body stays where it fell for the rest of the round. Once it has
	-- settled it's frozen in place and stops blocking anyone.
	local body = { settle = 1 }
	bodies[m.model] = body
	task.delay(3, function()
		if m.model.Parent and body.settle == 1 then
			settleBody(m.model)
		end
	end)
end

-- Knocked flat (2026-12-14, Career's scooter: the owner, "they should get hit and rag doll a
-- bit"). It goes limp where it stands and is thrown `speed` studs/s away from `from`; out of the
-- fight meanwhile as a second wind's body is (no AI, hits do nothing, a bat knocks it about),
-- and `seconds` later it heaves itself up as hurt as it was and goes for whoever's nearest. Not
-- its death and not its second wind (that's still to come): MinionState reads "Down" meanwhile.
-- false: no such creature alive, a summoned ally, or one a car can't move (def.carProof).
function Minions.floor(model: Model, from: Vector3, by: Player?, seconds: number?, speed: number?): boolean
	local m = byModel[model]
	if not m or m.ally or m.def.carProof or m.state == "Dead" or m.state == "Down" then
		return false
	end
	if by and Minions.struck then
		pcall(Minions.struck, model, by) -- (Let be: knocked flat by them, it doesn't any more)
	end
	local used = windUsed[model]
	local full = math.max(d(m.def, "health", 2), 1e-3)
	local away = flatUnit(m.root.Position - from, Vector3.zAxis)
	playDead(m, by, {
		after = seconds or 2.5,
		heave = 0.6,
		health = math.clamp(m.health / full, 0.01, 1),
		down = true,
	})
	windUsed[model] = used
	local v = away * (speed or 30) + Vector3.new(0, 14, 0)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not part.Anchored then
			part.AssemblyLinearVelocity = v
		end
	end
	return true
end

-- The nearest body in front of `from` within `range` (by its nearest piece), and how far.
function Minions.bodyInFront(from: BasePart, look: Vector3, range: number): (Model?, number)
	local best, bestD = nil, range
	for model in bodies do
		if not model.Parent then
			continue
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < 1 then
				local offset = part.Position - from.Position
				local dist = offset.Magnitude
				local f = flat(offset)
				local facing = if f.Magnitude > 1.5 then look:Dot(f.Unit) else 1
				if dist < bestD and facing > 0.3 and math.abs(offset.Y) < 6 then
					best, bestD = model, dist
				end
			end
		end
	end
	return best, bestD
end

-- A bat on a body (for the fun of it): it comes loose, takes the blow where it was hit, thuds,
-- and settles again a few seconds later. A little noise, like any bonk.
function Minions.smackBody(model: Model, from: Vector3, by: Player?): boolean
	local body = bodies[model]
	if not body or not model.Parent then
		return false
	end
	body.settle += 1
	local my = body.settle
	local hitPart: BasePart? = nil
	local hitD = math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = true
			local dd = (part.Position - from).Magnitude
			if part.Transparency < 1 and dd < hitD then
				hitPart, hitD = part, dd
			end
		end
	end
	if not hitPart then
		return false
	end
	-- (The server throws it: a nearby client owning its physics would drop the blow. And not in
	-- the frame it comes unanchored: a velocity set then is lost.)
	local parts: { BasePart } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	local away = flatUnit(hitPart.Position - from, Vector3.zAxis)
	local struck = hitPart
	task.spawn(function()
		RunService.Heartbeat:Wait()
		if body.settle ~= my then
			return
		end
		for _, part in parts do
			pcall(part.SetNetworkOwner, part, nil)
			-- The whole body rocks with it; the bit you hit takes the blow.
			local k = if part == struck then 1 else 0.4
			part.AssemblyLinearVelocity = away * 26 * k + Vector3.new(0, 12 * k, 0)
		end
		struck.AssemblyAngularVelocity = Vector3.new(away.Z, 0, -away.X) * 8
	end)
	Net.Event:FireAllClients(
		"Sfx",
		"PropBump",
		hitPart.Position,
		{ Volume = 0.6, PlaybackSpeed = 0.78 + math.random() * 0.12, RollOffMaxDistance = 50 }
	)
	if by and Game and Game.Noise then
		Game.Noise.emit(hitPart.Position, 10, "Bonk", by)
	end
	task.delay(3, function()
		if model.Parent and body.settle == my then
			settleBody(model)
		end
	end)
	return true
end

-- Things that aren't minions but take a minion's blows (Minions.addTarget): Career's killable
-- teacher. A bat (anything going by inFront / damage) hits them like a minion; `onHit` does the rest.
local targets: { [Model]: (amount: number, by: Player?, opts: { [string]: any }?, from: Vector3) -> boolean } = {}

-- `model` takes minion blows from now on (Minions.inFront finds it, Minions.damage hands it on to
-- onHit(amount, by, opts, from), which returns whether that killed it). Until removeTarget.
function Minions.addTarget(
	model: Model,
	onHit: (amount: number, by: Player?, opts: { [string]: any }?, from: Vector3) -> boolean
)
	targets[model] = onHit
end

function Minions.removeTarget(model: Model)
	targets[model] = nil
end

-- A bat (or anything else) hits it. Returns true if it died. `opts` says what did it (server/Gun:
-- { source = "Gun", gun = id }; a bat passes nothing; a punch { source = "Punch", flinch = share }),
-- for the def's `onHurt`.
-- A summoned one shot at (opts.attacker: an officer's or a guard's model, Cops / Guards): it goes for
-- whoever did it, and so do its summoner's others close by with nobody to go for. (Whoever their
-- summoner sent them at still comes first: allyStep.)
local ANSWER_PACK = 40
-- Fighting back (2026-12-14: Career's spell book, "they should defend me from and fight other
-- monsters"). A summoned one that bites a wild one (opts.attacker = its model) has a fight on its
-- hands: the wild one turns on it, ahead of whoever it was after, runs it down and bites it with
-- its own bite (a hit for every FEUD.per of its damage: a cave creep's 11 is one, the big one's
-- 24 two), for FEUD.time seconds after the last bite it took from one of them. The one it's on is
-- the first to bite it, or a nearer one that bites it later. It lets that one go past its own
-- leash, FEUD.far from it, or indoors where the night says it can't follow (Minions.shelter).
-- It comes after its `hold` in the tick: a night's own states (a charge, a call, a gnome being
-- watched) go first. Nothing starts one but a summoned one's bite, so with none about (or the
-- night's own switch off) nothing here ever runs.
local FEUD = { time = 6, far = 45, per = 12 }
local function allyAnswer(m: Minion, attacker: Model)
	local a = m.ally
	if not a or not attacker.Parent then
		return
	end
	local t = os.clock()
	local here = m.root.Position
	for _, o in live do
		local oa = o.ally
		if not oa or oa.owner ~= a.owner then
			continue
		end
		if o == m or (not oa.prey and (o.root.Position - here).Magnitude <= ANSWER_PACK) then
			oa.skip[attacker] = nil
			oa.prey = attacker
			oa.moved, oa.best = t, nil
		end
	end
end

function Minions.damage(model: Model, from: Vector3, amount: number?, by: Player?, opts: { [string]: any }?): boolean
	local m = byModel[model]
	if not m then
		local onHit = targets[model]
		if onHit and model.Parent then
			local ok, died = pcall(onHit, amount or 1, by, opts, from)
			return ok and died == true
		end
		return false
	end
	if m.ally and by then
		-- (Summoned: any survivor's blow sends it back where it came from. No body, no grudge.)
		Minions.dismiss(model, by)
		return true
	end
	if m.ally and opts and typeof(opts.attacker) == "Instance" and opts.attacker:IsA("Model") then
		allyAnswer(m, opts.attacker :: Model)
	end
	local def = m.def
	if def.carProof and opts and opts.source == "Car" then
		return false -- (it throws the car instead: server/Vehicles/FreeCar)
	end
	if by and not m.ally and Minions.struck then
		-- (Let be: the night's told first, so whatever this blow sets off finds it already knows.)
		pcall(Minions.struck, model, by)
	end
	local t = os.clock()
	-- (A summoned one's bite: the wild one fights it back. See Fighting back.)
	local biter = if not m.ally and opts and typeof(opts.attacker) == "Instance" then byModel[opts.attacker] else nil
	if biter and biter.ally then
		local f = m.feud
		local here = m.root.Position
		if
			not f
			or byModel[f.foe.model] ~= f.foe
			or (biter.root.Position - here).Magnitude < (f.foe.root.Position - here).Magnitude - 2
		then
			m.feud = { foe = biter, untilT = t + FEUD.time }
		else
			f.untilT = t + FEUD.time
		end
	end
	m.health -= amount or 1
	if m.health > 0 and m.health < 1e-6 then
		m.health = 0 -- (five punches of 0.2 are a blow of 1: no crumb of a float left standing)
	end
	HpBar.set(m.model, m.health, d(def, "health", 2)) -- (the bar over it: client HealthBars)
	m.hurtAt = t -- (def.regen waits again from now)
	endFinisher(m, true) -- (a hit breaks a kill animation off its victim: a friend's, or their own)
	m.door = nil -- (and draws it off a door it's at)
	-- Big things only reel from the first blow in a while (`poise`): spam the bat and the rest
	-- land without stopping it. (No poise: every hit staggers.)
	local poise = def.poise
	-- (opts.burn: fire's steady damage, server/Flame: no knock, no stagger, no thud each tick.
	-- opts.rapid: one of a burst's knocks, server/Gun: the small knock along the ground, or one
	-- every few frames would keep it in the air.
	-- opts.flinch, a share 0..1: a punch, server/Items. It only flinches: that share of the knock,
	-- along the ground, and of the stagger.)
	local burn = opts ~= nil and opts.burn == true
	local rapid = opts ~= nil and opts.rapid == true
	local flinch = if opts ~= nil and typeof(opts.flinch) == "number" then math.clamp(opts.flinch, 0, 1) else nil
	local staggers = not burn and (poise == nil or t >= m.poiseUntil)
	if not burn then
		local away = flatUnit(m.root.Position - from, Vector3.zAxis)
		local kb = d(def, "knockback", 1) * (flinch or (if staggers and not rapid then 1 else 0.3))
		local lift = if rapid or flinch then math.min(m.root.AssemblyLinearVelocity.Y, 0) else 18 * kb
		m.root.AssemblyLinearVelocity = away * 38 * kb + Vector3.new(0, lift, 0)
		sfx(def, "Hit", m.root.Position)
	end
	if m.health <= 0 then
		die(m, by)
		return true
	end
	if staggers then
		local stagger = d(def, "stagger", 0.55) * (flinch or 1)
		m.hurtUntil = math.max(m.hurtUntil, t + stagger)
		m.poiseUntil = t + stagger + (poise or 0)
		setState(m, "Hurt")
	end
	-- Hit from somewhere it can't see into (a night's shelter: through a house's window, say): it
	-- doesn't know who. It isn't on them; it goes to look where that came from (Going to look).
	local br = by and Game.Survivors.root(by)
	local unseen = false
	if br and not m.ally and Minions.shelter then
		local ok, inside = pcall(Minions.shelter, br.Position, m.root.Position)
		unseen = ok and inside == true
	end
	m.roam = nil -- (no more pacing about: whoever hit it has its attention)
	if not unseen then
		m.target = by or m.target
		if by then
			m.ignore[by] = nil
		end
		local s = m.stalk
		if s and by then
			-- Hit it and it's yours: no more creeping about.
			s.target = by
			s.lostAt = nil
			s.cooldown[by] = nil
			s.lastSeen = if br then br.Position else from
		end
	end
	-- The night's say last (Night 1's grinner may bolt from a bullet instead).
	if def.onHurt then
		local ok, err = pcall(def.onHurt, model, by, opts)
		if not ok then
			warn("[Minions] onHurt error:", err)
		end
	end
	if unseen and br and m.humanoid.Health > 0 and not m.leaving then
		-- (Whatever its onHurt set it on, Minions.engage say: not through a wall.)
		if m.target == by then
			m.target = nil
		end
		local s = m.stalk
		if s and s.target == by then
			s.target = nil
		end
		if not m.target and not (s and s.target) then
			m.returning = false
			goLook(m, br.Position)
		end
	end
	return false
end

-- The closest minion in front of `from` within `range` (bat hit detection).
function Minions.inFront(from: BasePart, look: Vector3, range: number): (Model?, number)
	local best, bestD = nil, range
	for _, m in live do
		local offset = m.root.Position - from.Position
		local dist = offset.Magnitude
		local f = flat(offset)
		-- Right at your feet the direction is noise: count it as in front.
		local facing = if f.Magnitude > 2 then look:Dot(f.Unit) else 1
		-- Small things sit low: allow a generous vertical band.
		if dist < bestD and facing > 0.3 and math.abs(offset.Y) < 6 then
			best, bestD = m.model, dist
		end
	end
	for model in targets do -- (and anything else that takes the same blows: Minions.addTarget)
		local root = model.Parent and model.PrimaryPart
		if root then
			local offset = root.Position - from.Position
			-- (A body that size: measured to its near side, not its middle.)
			local dist = math.max(0, offset.Magnitude - 2.5)
			local f = flat(offset)
			local facing = if f.Magnitude > 2 then look:Dot(f.Unit) else 1
			if dist < bestD and facing > 0.3 and math.abs(offset.Y) < 6 then
				best, bestD = model, dist
			end
		end
	end
	return best, bestD
end

-- Cover ----------------------------------------------------------------------------------------

-- Anything tagged CONCEAL_TAG: (instance, model bounding box cached on first use).
local covers: { [Instance]: { cf: CFrame, half: Vector3 } } = {}
-- (Worked out once a tick per survivor: every sight check asks.)
local coverNow: { [Player]: boolean } = {}
local tagged: { Instance }? = nil

local function insideCover(inst: Instance, pos: Vector3): boolean
	local cf, half
	if inst:IsA("BasePart") then
		cf, half = inst.CFrame, inst.Size / 2
	elseif inst:IsA("Model") then
		local box = covers[inst]
		if not box or box.half.Magnitude < 0.1 then
			local bcf, size = inst:GetBoundingBox()
			box = { cf = bcf, half = size / 2 }
			covers[inst] = box
		end
		cf, half = box.cf, box.half
	else
		return false
	end
	local radius = inst:GetAttribute("Radius")
	if typeof(radius) == "number" then
		return flat(pos - cf.Position).Magnitude <= radius and math.abs(pos.Y - cf.Position.Y) <= half.Y + 4
	end
	local p = cf:PointToObjectSpace(pos)
	return math.abs(p.X) <= half.X + 0.5 and math.abs(p.Z) <= half.Z + 0.5 and math.abs(p.Y) <= half.Y + 3.5
end

-- Crouched in a bush or anything else that hides you (seen only from BUSH_REVEAL).
local function inCover(player: Player): boolean
	local known = coverNow[player]
	if known ~= nil then
		return known
	end
	local hit = false
	if player:GetAttribute("InBush") == true then
		hit = true
	elseif player:GetAttribute("Crouching") == true then
		local r = Game.Survivors.root(player)
		if r then
			local pos = r.Position
			if not tagged then
				tagged = CollectionService:GetTagged(CONCEAL_TAG)
			end
			for _, inst in tagged :: { Instance } do
				if inst:IsDescendantOf(workspace) and insideCover(inst, pos) then
					hit = true
					break
				end
			end
		end
	end
	coverNow[player] = hit
	return hit
end

-- Crouched with the light off (or in cover): a shape in the dark, hard to make out.
local function lowProfile(player: Player): boolean
	return (player:GetAttribute("Crouching") == true and not player:GetAttribute("FlashlightOn")) or inCover(player)
end

-- Senses + movement --------------------------------------------------------------------------

local function sees(m: Minion, player: Player, range: number): boolean
	local r = Game.Survivors.root(player)
	if
		not r
		or player:GetAttribute("Hidden")
		or player:GetAttribute("InCutscene")
		or player:GetAttribute("CareerCuffing") -- (Career: being arrested, nothing else goes for them)
		or seated(player)
		or spared(player) -- (Keeping clear: the night says nothing goes for them)
		or aloft(player, m) -- (Up in the air: out of its reach, as in a seat)
		or letsBe(m, player) -- (Let be: the night says this one lets them be)
	then
		return false
	end
	local offset = r.Position - m.root.Position
	local dist = offset.Magnitude
	if dist > range or (dist > BUSH_REVEAL and inCover(player)) then
		return false
	end
	if Minions.shelter then
		local ok, inside = pcall(Minions.shelter, r.Position, m.root.Position)
		if ok and inside then
			return false -- (in there and it isn't: out of its sight)
		end
	end
	return workspace:Raycast(m.root.Position, offset, rayParams) == nil
end

-- It's let `p` be for now (Minions.forget, or they were out of its reach), so it doesn't go for
-- them: unless they've come down and walked right up to it, on its own level (then it has them).
local IGNORE_CLOSE = 12
local IGNORE_LEVEL = 4
local function ignores(m: Minion, p: Player, t: number): boolean
	local untilT = m.ignore[p]
	if not untilT then
		return false
	end
	local r = Game.Survivors.root(p)
	local off = if r then r.Position - m.root.Position else nil
	if t >= untilT or (off and math.abs(off.Y) < IGNORE_LEVEL and flat(off).Magnitude < IGNORE_CLOSE) then
		m.ignore[p] = nil
		return false
	end
	return true
end

-- Picking you out ---------------------------------------------------------------------------------
-- Before it's after anyone, how far it notices someone from: `sight`, farther for a lit torch
-- (TORCH_SIGHT), much less crouched in the dark or in cover (DARK_SIGHT); and less again from
-- behind it (outside BEHIND_COS of where it faces) unless the torch is on. Never under
-- BUSH_REVEAL: walk right up to it and it knows. Once it's after you, `sight` x 1.6 keeps you.
local TORCH_SIGHT = 1.2
local DARK_SIGHT = 0.6
local BEHIND_SIGHT = 0.55
local BEHIND_COS = -0.25 -- (about 105 degrees either side of its nose is "in front")

local function acquireRange(m: Minion, player: Player, r: BasePart, sight: number): number
	local def = m.def
	if def.stealthSight == false then
		return sight
	end
	local range = sight
	local lit = player:GetAttribute("FlashlightOn") == true
	if lit then
		range *= if def.ownLight then 1 else TORCH_SIGHT
	elseif lowProfile(player) then
		range *= DARK_SIGHT
	end
	local nose = flat(m.root.CFrame.LookVector)
	local to = flat(r.Position - m.root.Position)
	if not lit and nose.Magnitude > 0.01 and to.Magnitude > 0.01 and nose.Unit:Dot(to.Unit) < BEHIND_COS then
		range *= BEHIND_SIGHT
	end
	if def.sightRange then
		local ok, v = pcall(def.sightRange, player, range)
		if ok and typeof(v) == "number" then
			range = v
		end
	end
	return math.max(range, BUSH_REVEAL)
end

-- Getting round things (server/Steer) and getting unstuck (see the header) -----------------------

-- Walking and getting nowhere: under `slow` of its walk speed (checked `every` seconds) it's
-- stalling. `repath` seconds of it and it paths for `pathFor` (no straight runs); `sidestep` and
-- it steps aside for `stepFor`, and goes round the other way for `flipFor`; still stuck, another,
-- the other way, `again` seconds on. (`high` / `flat`: someone this much higher, this close
-- across, is up out of its reach: Out of reach's, not a wall.)
local STALL = {
	every = 0.5,
	slow = 0.3,
	repath = 0.8,
	pathFor = 4,
	sidestep = 1.8,
	stepFor = 1.1,
	flipFor = 3,
	again = 1.4,
	high = 4.5,
	flat = 18,
}
-- Chasing someone past fire: going round it got it no `progress` nearer them in `patience`
-- seconds, and they're within `near`: it charges through for `brave` seconds.
local FIRE = { patience = 3.5, near = 22, progress = 1.5, brave = 2.5 }

local function steerOpts(m: Minion, t: number, goal: Vector3?): { [string]: any }
	local o = m.steerOpts
	o.radius = m.radius
	o.foot = m.root.Position.Y - m.footOff
	o.fire = t >= m.braveUntil
	o.goal = goal
	o.side = m.side
	o.key = m.sideKey
	o.force = t < m.sideUntil
	return o
end

-- Each moveTo: walking toward `leg` (on the way to `goal`), is it getting anywhere?
local function stalled(m: Minion, here: Vector3, leg: Vector3, goal: Vector3, t: number)
	local gap = t - m.moveT
	m.moveT = t
	if gap > 0.35 then
		-- (It wasn't walking through here a moment ago: held, biting, paused. Start over.)
		m.stall, m.stallAt, m.stallT = 0, here, t
		return
	end
	local span = t - m.stallT
	if span < STALL.every then
		return
	end
	local moved = flat(here - m.stallAt).Magnitude
	m.stallAt, m.stallT = here, t
	local off = goal - here
	local across = flat(off).Magnitude
	local speed = m.humanoid.WalkSpeed
	if
		speed < 2
		or across < d(m.def, "reach", 3.2) + 2 -- (at whoever it's after: a bite, not a wall)
		or flat(leg - here).Magnitude < 1.2
		or (off.Y > STALL.high and across < STALL.flat) -- (under someone up high: Out of reach's)
		or moved > speed * STALL.slow * span
	then
		m.stall = math.max(0, m.stall - span)
		if m.stall <= 0 then
			m.unsticks = 0
		end
		return
	end
	m.stall += span
	if m.stall >= STALL.repath and t >= m.pathUntil then
		m.pathUntil = t + STALL.pathFor
		m.nextPath = 0 -- (a path now, from here)
	end
	if m.stall >= STALL.sidestep and t >= m.nextUnstick then
		-- Aside, the other way from how it was going round (so each way in turn), and it keeps to
		-- that side round whatever it was going round a while.
		local at, s = Steer.sidestep(here, leg, -(m.side or 1), rayParams)
		m.unstick = { at = Steer.outside(at, m.steerOpts), untilT = t + STALL.stepFor }
		m.unsticks += 1
		m.nextUnstick = t + STALL.stepFor + STALL.again
		m.side, m.sideUntil = s, t + STALL.flipFor
	end
end

-- Chasing past fire (how: Steer's): charging through once going round gets it nowhere.
local function firePatience(m: Minion, how: string?, here: Vector3, goal: Vector3, t: number)
	if how ~= "fire" then
		if m.fireBest and t - m.fireSeen > 1.5 then
			m.fireBest = nil
		end
		return
	end
	local dist = (goal - here).Magnitude
	if not m.fireBest or dist < (m.fireBest :: number) - FIRE.progress then
		m.fireBest, m.fireT = dist, t
	elseif t - m.fireT > FIRE.patience and dist < FIRE.near then
		m.braveUntil = t + FIRE.brave
		m.fireBest = nil
	end
end

-- Walk toward `goal` (a straight run when the way's clear, else its path), round parked cars and
-- off fire (see the header). `chase`: goal is whoever it's after (a car they're up on, a fire
-- they're in, it goes straight at them; its patience with fire counts). Returns where it's really
-- making for: a goal in a car or a fire moves beside it.
local function moveTo(m: Minion, goal: Vector3, t: number, chase: boolean?): Vector3
	local here = m.root.Position
	local o = steerOpts(m, t, if chase then goal else nil)
	if not chase then
		goal = Steer.outside(goal, o)
	end
	local u = m.unstick
	if u and t < u.untilT and flat(u.at - here).Magnitude > 1 then
		m.steer = "sidestep"
		m.humanoid:MoveTo(u.at)
		stalled(m, here, u.at, goal, t)
		return goal
	end
	m.unstick = nil
	local to = goal
	-- (Characters are excluded from the ray, so a clear ray means a clear run.)
	if t >= m.pathUntil and workspace:Raycast(here, goal - here, rayParams) == nil then
		m.waypoints = {}
		m.noPath = false
		m.steer = "straight"
	else
		if t >= m.nextPath then
			m.nextPath = t + 1.2
			local path = m.path
			local from = here - Vector3.new(0, d(m.def, "rise", 0), 0)
			task.spawn(function()
				local ok = pcall(function()
					path:ComputeAsync(from, goal)
				end)
				if ok and path.Status == Enum.PathStatus.Success then
					m.waypoints = path:GetWaypoints()
					m.wp = math.min(2, #m.waypoints)
					m.noPath = false
				else
					m.noPath = true -- (no way there: see Out of reach)
				end
			end)
		end
		m.steer = "path"
		-- (Reached, or in a parked car or a fire the path didn't know of: the next.)
		local wp = m.waypoints[m.wp]
		while
			wp
			and (flat(wp.Position - here).Magnitude < 2 or (m.wp < #m.waypoints and Steer.blocked(wp.Position, o)))
		do
			m.wp += 1
			wp = m.waypoints[m.wp]
		end
		if wp then
			to = wp.Position
		end
	end
	local leg, how, side, key = Steer.around(here, to, o)
	if how then
		m.steer = how
	end
	if key ~= nil and side then
		m.side, m.sideKey = side, key
	end
	if how == "fire" then
		m.fireSeen = t
	elseif m.sideKey == "fire" and t - m.fireSeen > 2 then
		m.sideKey = nil -- (clear of it: the next fire, whichever way round's shorter)
	end
	if chase then
		firePatience(m, how, here, goal, t)
	end
	m.humanoid:MoveTo(leg)
	stalled(m, here, leg, goal, t)
	return goal
end

local function face(m: Minion, at: Vector3)
	local look = Vector3.new(at.X, m.root.Position.Y, at.Z)
	if (look - m.root.Position).Magnitude > 0.2 then
		m.root.CFrame = CFrame.lookAt(m.root.Position, look)
	end
end

-- No piling up (CROWD): at `at` and in another one, it steps out of them, or stands and waits its
-- turn. True: that's its move this tick.
local function crowdHold(m: Minion, at: Vector3, t: number, hold: number, whom: Minion?): boolean
	local aside, wait = crowdStep(m, at, t, hold, whom)
	if aside then
		m.humanoid:MoveTo(aside)
		m.steer = "crowd step"
	elseif wait then
		m.humanoid:MoveTo(m.root.Position)
		face(m, at)
		m.steer = "crowd wait"
	end
	return aside ~= nil or wait
end

local function bite(m: Minion, player: Player, t: number)
	m.lastBite = t
	lunge(m, t)
	if t - (lastBitten[player] or 0) < BITE_GAP then
		return
	end
	local def = m.def
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if
		not h
		or h.Health <= 0
		or seated(player)
		or player:GetAttribute("Hidden")
		or player:GetAttribute("InCutscene")
		or player:GetAttribute("CareerCuffing")
		or spared(player) -- (Keeping clear)
		or letsBe(m, player) -- (Let be)
		or Dodge.refuse(player, "Bite") -- (mid dodge roll, server/Dodge: it snaps at air)
	then
		return
	end
	lastBitten[player] = t
	if def.onBite then
		local ok, handled = pcall(def.onBite, m.model, player)
		if not ok then
			warn("[Minions] onBite error:", handled)
		elseif handled then
			return
		end
	end
	local dmg = d(def, "damage", 12)
	if h.Health - dmg <= 0 and def.finisher and Minions.finisher(m.model, player) then
		return -- (a kill animation instead of the killing blow)
	end
	sfx(def, "Bite", m.root.Position)
	Net.Event:FireClient(player, "Bitten", m.root.Position, dmg)
	if h.Health - dmg <= 0 then
		-- Their own death card, then let the normal death flow run (Survivors → Round).
		Net.Event:FireClient(
			player,
			"Card",
			d(def, "killTitle", "YOU WERE OVERWHELMED"),
			d(def, "killText", "They were small. There were many."),
			3
		)
		Net.Event:FireAllClients("Feed", player.DisplayName .. " " .. d(def, "feedText", "was overwhelmed") .. ".")
		player:SetAttribute("DeathCause", d(def, "resultText", "Overwhelmed"))
		player:SetAttribute("Attacked", true) -- (Round: with a life to spare, you come to where you fell)
		leaveAfter(m, player)
	elseif math.random() < d(def, "knock", 0) and Game.Items then
		local away = flatUnit(c:GetPivot().Position - m.root.Position, Vector3.zAxis)
		-- (The victim reads "Knocked down by the <knockName>."; default: its rewardName, else none.)
		local name = d(def, "knockName", d(def, "rewardName", ""))
		if Game.Items.ragdoll(player, away * 30 + Vector3.new(0, 14, 0), KNOCK_TIME, name, "Bite") then
			-- (Down, you can't swing or shoot: it gives you a beat on your feet before it bites again.)
			m.lastBite = math.max(m.lastBite, t + KNOCK_TIME + KNOCK_UP - d(def, "biteCooldown", 1.1))
		end
	end
	h:TakeDamage(dmg)
end

function Minions.pauseFor(seconds: number)
	pausedUntil = math.max(pausedUntil, os.clock() + seconds)
end

-- Cues ---------------------------------------------------------------------------------------

-- One of its `warn` sounds, from its own body (so it moves with it).
local function cue(m: Minion, kind: string)
	local w = m.def.warn
	if not w then
		return
	end
	local list = w[kind] or w.rustle
	if type(list) ~= "table" or #list == 0 then
		return
	end
	local range = w.range or 100
	Net.Event:FireAllClients("Sfx", list[math.random(1, #list)], m.root, {
		Volume = (CUE_VOLUME[kind] or 0.9) * (w.volume or 1),
		PlaybackSpeed = (w.pitch or 1) * (0.92 + math.random() * 0.14),
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = w.near or 14,
		RollOffMaxDistance = range + 15,
	})
end

-- Now and then, while anyone's in earshot: more often (and less subtle) the closer they are.
local function cues(m: Minion, t: number)
	local w = m.def.warn
	if not w or t < m.nextCue then
		return
	end
	local here = m.root.Position
	local near = math.huge
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r then
			near = math.min(near, (r.Position - here).Magnitude)
		end
	end
	local range = w.range or 100
	if near > range then
		m.nextCue = t + 1
		return
	end
	local moving = flatSpeed(m.root) > STILL_SPEED
	local kind, gap
	if m.state == "Chase" and moving then
		kind, gap = "run", 0.75 + math.random() * 0.45
	elseif not moving then
		kind, gap = "rustle", 4 + math.random() * 5 -- (shifting its weight in the leaves)
	elseif near < range * 0.35 then
		kind = if math.random() < 0.55 then "step" else "brush"
		gap = 1.3 + math.random() * 1.3
	elseif near < range * 0.65 then
		kind = if math.random() < 0.5 then "step" else "rustle"
		gap = 2.4 + math.random() * 2.2
	else
		kind, gap = "rustle", 4.5 + math.random() * 4
	end
	if moving and kind ~= "run" and near < range * 0.55 and math.random() < (w.crackChance or 0.16) then
		kind = "crack"
		gap += 1.2
	end
	cue(m, kind)
	m.nextCue = t + gap
end

-- Stalking -----------------------------------------------------------------------------------

local function safeAt(cfg: { [string]: any }, pos: Vector3, player: Player?): boolean
	local fn = cfg.safe
	if not fn then
		return false
	end
	local ok, res = pcall(fn, pos, player)
	return ok and res == true
end

-- Out of its reach for now: hidden, in a seat, up in the air, or somewhere the night calls safe.
local function sheltered(cfg: { [string]: any }, p: Player, at: Vector3): boolean
	return p:GetAttribute("Hidden") == true
		or p:GetAttribute("CareerCuffing") == true -- (a cop's arresting them)
		or seated(p)
		or aloft(p) -- (Up in the air. No stalker is tall enough to be asked about its own reach.)
		or safeAt(cfg, at, p)
end

local function trailing(cfg: { [string]: any }, m: Minion): boolean
	local fn = cfg.when
	if not fn then
		return true
	end
	local ok, on = pcall(fn, m.model)
	return ok and on == true
end

-- How many others are already trailing (or chasing) `p`.
local function trailers(p: Player, except: Minion): number
	local n = 0
	for _, o in live do
		if o ~= except and o.stalk and (o.stalk.target == p or o.target == p) then
			n += 1
		end
	end
	return n
end

local function spotRange(cfg: { [string]: any }, p: Player): number
	local r = sc(cfg, "spot")
	if lowProfile(p) then
		r *= 0.65
	elseif p:GetAttribute("FlashlightOn") then
		r *= 1.2
	end
	return r
end

local function lookOf(player: Player, root: BasePart): Vector3
	local h = flatUnit(root.CFrame.LookVector, Vector3.zAxis)
	local pitch = player:GetAttribute("LookPitch")
	if typeof(pitch) == "number" then
		return (h * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)).Unit
	end
	return h
end

-- Someone's torch on it (within `range`, inside the cone, a clear line): (player, their head).
local function beamOn(m: Minion, range: number, cosCone: number): (Player?, Vector3?)
	local aim = m.root.Position + Vector3.new(0, 1.5, 0)
	for _, p in Game.Survivors.alivePlayers() do
		-- (Let be: the torch of someone it lets be is nothing to it.)
		if p:GetAttribute("FlashlightOn") and not p:GetAttribute("Hidden") and not letsBe(m, p) then
			local r = Game.Survivors.root(p)
			local c = p.Character
			local head = c and c:FindFirstChild("Head") :: BasePart?
			if r and head then
				local to = aim - head.Position
				local dist = to.Magnitude
				if
					dist < range
					and dist > 0.1
					and lookOf(p, r):Dot(to.Unit) > cosCone
					and workspace:Raycast(head.Position, to, rayParams) == nil
				then
					return p, head.Position
				end
			end
		end
	end
	return nil, nil
end

-- A spot `band` studs from `r` (the one it's after), best of all one their eye can't see (a tree in
-- between), behind them rather than in front, and not far from where it is. `prefer` adds a
-- direction it would rather go (away from a light).
local COVER_ANGLES = { 0, 35, -35, 75, -75 }
local function coverPoint(
	m: Minion,
	cfg: { [string]: any },
	p: Player,
	r: BasePart,
	band: number,
	prefer: Vector3?
): Vector3?
	local here = m.root.Position
	local at = r.Position
	local c = p.Character
	local head = c and c:FindFirstChild("Head") :: BasePart?
	local eye = if head then head.Position else at + Vector3.new(0, 1.5, 0)
	local look = flatUnit(r.CFrame.LookVector, Vector3.zAxis)
	local bases = { flatUnit(here - at, -look), -look }
	if prefer then
		table.insert(bases, 1, prefer)
	end
	local best, bestScore = nil, -math.huge
	for i, base in bases do
		for _, deg in COVER_ANGLES do
			local dir = CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(base)
			local q = at + dir * band
			local g = workspace:Raycast(Vector3.new(q.X, at.Y + 10, q.Z), Vector3.new(0, -34, 0), rayParams)
			local y = if g and g.Position.Y < at.Y + 8 then g.Position.Y + 3 else at.Y
			local spot = Vector3.new(q.X, y, q.Z)
			if not safeAt(cfg, spot, nil) then
				local hidden = workspace:Raycast(eye, spot - eye, rayParams) ~= nil
				local score = (if hidden then 60 else 0)
					- look:Dot(dir) * 20
					- (spot - here).Magnitude * 0.3
					+ (if prefer and i == 1 then 25 else 0)
				if score > bestScore then
					best, bestScore = spot, score
				end
			end
		end
	end
	return best
end

local function resetStalk(s: Stalk)
	s.progress = 0
	s.exposure = 0
	s.lit = 0
	s.goal = nil
	s.nextGoal = 0
	s.fullAt = nil
	s.lostAt = nil
end

-- It leaves `p` be for a while (they hid, sat down, reached safety) and heads back home.
local function giveUp(m: Minion, cfg: { [string]: any }, p: Player, t: number)
	local s = m.stalk :: Stalk
	s.cooldown[p] = t + sc(cfg, "giveUp")
	if s.target == p then
		s.target = nil
	end
	resetStalk(s)
	if m.target == p then
		m.target = nil
	end
	m.heard = m.home
end

-- Driven off by a light: off into the trees, away from it; then it starts over from `far`.
local function retreat(m: Minion, cfg: { [string]: any }, by: Player, from: Vector3, t: number)
	local s = m.stalk :: Stalk
	local away = flatUnit(m.root.Position - from, -m.root.CFrame.LookVector)
	local p = s.target
	local r = p and Game.Survivors.root(p)
	resetStalk(s)
	s.goal = (if p and r then coverPoint(m, cfg, p, r, sc(cfg, "far") + 14, away) else nil)
		or (m.root.Position + away * 30)
	s.retreatUntil = t + 3.2
	s.calmUntil = t + 6 + math.random() * 4
	s.nextGoal = s.retreatUntil
	cue(m, "run")
	if cfg.onRepel then
		task.spawn(cfg.onRepel, m.model, by)
	end
end

-- A survivor to trail: the nearest in range it isn't sulking over, and nobody else has.
local function pickTrail(m: Minion, cfg: { [string]: any }, s: Stalk, t: number): Player?
	local best, bestD = nil, math.huge
	local range = sc(cfg, "range")
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r and t >= (s.cooldown[p] or 0) and not p:GetAttribute("InCutscene") and not inCover(p) then
			local reach = if lowProfile(p) then range * 0.6 else range
			local dist = (r.Position - m.root.Position).Magnitude
			if
				dist < reach
				and dist < bestD
				and not sheltered(cfg, p, r.Position)
				and trailers(p, m) < sc(cfg, "perTarget")
				and not ignores(m, p, t)
				and not spared(p) -- (Keeping clear)
				and not letsBe(m, p) -- (Let be)
			then
				best, bestD = p, dist
			end
		end
	end
	return best
end

-- The stalking brain, for a minion with no one to chase. Returns (player to go for now, handled,
-- why): handled = it moved (or held still) this tick as a stalker; false = let the idle wander
-- run. `why` (with a player, for the def's onSpot): "spot" (walked up to it in plain view),
-- "exposed" (stood still in the open), "patience" (it's done waiting), "bold" (one beam too many).
local function stalkStep(m: Minion, cfg: { [string]: any }, t: number): (Player?, boolean, string?)
	local s = m.stalk :: Stalk
	local dt = math.clamp(t - s.lastT, 0, 0.5)
	s.lastT = t
	local here = m.root.Position
	local sight = d(m.def, "sight", 36)
	-- Anyone walking right up to it in plain view: it goes for them, trailing or not.
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r and sees(m, p, spotRange(cfg, p)) and not sheltered(cfg, p, r.Position) and not ignores(m, p, t) then
			return p, true, "spot"
		end
	end
	-- Driven off by a light: still slinking away.
	if t < s.retreatUntil and s.goal then
		setState(m, "Stalk", s.target)
		m.humanoid.WalkSpeed = sc(cfg, "speed") * 1.6
		moveTo(m, s.goal, t)
		return nil, true
	end
	local active = trailing(cfg, m)
	-- Still on them? (Lost in cover, out of range, safe, or the night says it's not time.)
	local p = s.target
	if p then
		local r = Game.Survivors.root(p)
		if
			not active
			or not r
			or not Game.Survivors.isAlive(p)
			or (r.Position - here).Magnitude > sc(cfg, "range") * 1.35 -- (lost the trail: no grudge)
		then
			s.target = nil
			resetStalk(s)
		elseif sheltered(cfg, p, r.Position) or (inCover(p) and not sees(m, p, sight)) then
			giveUp(m, cfg, p, t)
		end
		p = s.target
	end
	if not p and active and t >= s.calmUntil then
		p = pickTrail(m, cfg, s, t)
		if p then
			s.target = p
			resetStalk(s)
			cue(m, "crack") -- (somewhere behind you, a twig snaps)
		end
	end
	if not p then
		-- Nobody to trail: about its home. But stand still in the open where it can see you
		-- long enough, and it comes.
		local watched: Player? = nil
		for _, q in Game.Survivors.alivePlayers() do
			local qr = Game.Survivors.root(q)
			if
				qr
				and flatSpeed(qr) < STILL_SPEED
				and not lowProfile(q)
				and sees(m, q, sight)
				and not sheltered(cfg, q, qr.Position)
				and not ignores(m, q, t)
			then
				watched = q
				break
			end
		end
		if not watched then
			s.exposure = math.max(0, s.exposure - dt * 0.25)
			return nil, false
		end
		local wr = Game.Survivors.root(watched) :: BasePart
		s.exposure += dt / (sc(cfg, "exposed") * (if watched:GetAttribute("FlashlightOn") then 0.6 else 1))
		if s.exposure >= 1 then
			return watched, true, "exposed"
		end
		-- It stops and stares.
		setState(m, "Stalk", watched)
		m.humanoid:MoveTo(here)
		face(m, wr.Position)
		return nil, true
	end

	local r = Game.Survivors.root(p) :: BasePart
	local dist = (r.Position - here).Magnitude
	local still = flatSpeed(r) < STILL_SPEED
	local low = lowProfile(p)
	local lightOn = p:GetAttribute("FlashlightOn") == true
	-- Caught in someone's beam (out past where it would just go for them): back into the trees.
	local lightRange = sc(cfg, "light")
	if lightRange > 0 then
		local by, from = beamOn(m, lightRange, math.cos(math.rad(sc(cfg, "lightCone"))))
		s.lit = if by then s.lit + dt else 0
		if by and from and s.lit >= sc(cfg, "lightTime") then
			s.lit = 0
			if s.bold >= sc(cfg, "bold") then
				return by, true, "bold" -- (it's had enough of your light)
			end
			s.bold += 1
			retreat(m, cfg, by, from, t)
			return nil, true
		end
	end
	-- Stopped out in the open (searching, reading, waiting): it's had all the time it needs.
	if still and not low and dist < sc(cfg, "far") + 8 then
		s.exposure += dt / (sc(cfg, "exposed") * (if lightOn then 0.6 else 1))
	else
		s.exposure = math.max(0, s.exposure - dt * 0.25)
	end
	if s.exposure >= 1 then
		return p, true, "exposed"
	end
	-- Closing in.
	if t >= s.calmUntil then
		local rate = 1 / sc(cfg, "closeTime")
		if still and not (low and not lightOn) then
			rate *= 2 -- (frozen crouched in the dark isn't standing out in the open)
		end
		if low then
			rate *= 0.6
		elseif lightOn then
			rate *= 1.25
		end
		s.progress = math.min(1, s.progress + dt * rate)
	end
	if s.progress >= 1 then
		s.fullAt = s.fullAt or t
		if t - (s.fullAt :: number) >= sc(cfg, "patience") then
			return p, true, "patience"
		end
	else
		s.fullAt = nil
	end
	-- Where to be: that far off, out of their sight.
	local far, near = sc(cfg, "far"), sc(cfg, "near")
	local band = far - (far - near) * s.progress
	local goal = s.goal
	if not goal or t >= s.nextGoal or (goal - r.Position).Magnitude < band * 0.6 then
		s.nextGoal = t + 1 + math.random() * 0.6
		local spot = coverPoint(m, cfg, p, r, band, nil)
		-- (Cover behind a parked car, or by a fire: beside it, so it can get there and keep still.)
		s.goal = if spot then Steer.outside(spot, steerOpts(m, t)) else goal
		goal = s.goal
	end
	setState(m, "Stalk", p)
	local speed = sc(cfg, "speed")
	if dist > band + 18 then
		speed *= 1.4 -- (catching up)
	end
	m.humanoid.WalkSpeed = speed
	if goal and flat(goal - here).Magnitude > 2.5 then
		moveTo(m, goal, t)
	else
		-- There: still as a tree, watching.
		m.humanoid:MoveTo(here)
		face(m, r.Position)
	end
	return nil, true
end

-- Locked doors -------------------------------------------------------------------------------

local DOOR = {
	notice = 40, -- goes to the door if it's this close when they bolt themselves in
	reach = 12, -- ...and gets there in this many seconds (else it gives up)
	time = { 8, 15 }, -- seconds at the door before it gives up
	settle = { 0.6, 1.1 }, -- there: a moment before it first tries the door
	crowd = 2, -- at most this many at one door
	distract = 18, -- anyone else in its sight this close draws it off
	after = 25, -- no other door for this long after it's given one up
	small = 3.2, -- a body shorter than this scratches and thumps instead of banging
}
-- What it does at the door, in order, round and round ("listen": stock still, silent).
local DOOR_BEATS = {
	big = { "rattle", "bang", "bang", "bang", "listen", "scratch", "scratch", "rattle", "bang", "bang", "listen" },
	small = { "scratch", "scratch", "thump", "listen", "scratch", "thump", "scratch", "listen" },
}
local DOOR_GAP = { rattle = 1.25, bang = 0.62, thump = 0.8, scratch = 1.05, listen = 2.4 } -- (seconds after)
-- On the door: { sound, volume, speed } (times the lock's own pitch: a plastic box is higher than
-- a shed; a small body higher still).
local DOOR_SOUNDS: { [string]: { { any } } } = {
	rattle = { { "LockRattle", 0.75, 0.86 } },
	bang = { { "N1DoorBang", 0.62, 0.7 }, { "PropBump", 0.7, 0.82 } },
	thump = { { "PropBump", 0.55, 1.12 } },
	scratch = { { "N1RatSkitter", 0.6, 0.82 } },
}

local function between(r: { number }): number
	return r[1] + math.random() * (r[2] - r[1])
end

local function doorCfg(def: Def): { [string]: any }?
	local o = def.door
	if o == false then
		return nil
	elseif type(o) ~= "table" then
		return DOOR
	end
	local c = table.clone(DOOR) :: { [string]: any }
	for k, v in o do
		c[k] = v
	end
	return c
end

-- The one it's after has just bolted themselves in, close by: it heads for the door (true).
-- `force` (Minions.toDoor): however far off, seen or not.
local function lockedAway(m: Minion, t: number, force: boolean?): boolean
	local s = m.stalk
	local p = m.target or (s and s.target)
	if not p or p:GetAttribute("Hidden") ~= true or (not force and t < (m.doorAfter or 0)) then
		return false
	end
	local spot = Game.Survivors.lockerOf(p)
	local lock = spot and spot.Lock
	local cfg = lock and doorCfg(m.def)
	if not cfg then
		return false
	end
	local eye = m.root.Position + Vector3.new(0, 1.5, 0)
	if not force then
		if (lock.stand - eye).Magnitude > cfg.notice then
			return false
		end
		-- Only trailing them (not on them): it goes only if it saw them go in.
		if m.target ~= p and workspace:Raycast(eye, lock.stand - eye, rayParams) then
			return false
		end
		local stalkCfg = stalkOf(m.def)
		if stalkCfg and safeAt(stalkCfg, lock.stand, p) then
			return false -- (a night's safe places stay safe)
		end
	end
	local n = 0
	for _, o in live do
		if o.door and o.door.lock == lock then
			n += 1
		end
	end
	if n >= cfg.crowd then
		return false
	end
	local side = flat(lock.face - lock.stand):Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	local small = m.model:GetExtentsSize().Y < cfg.small
	m.door = {
		player = p,
		spot = spot,
		lock = lock,
		cfg = cfg,
		stand = lock.stand + side * (if n == 0 then 0 else 2.2),
		beats = cfg.beats or (if small then DOOR_BEATS.small else DOOR_BEATS.big),
		strength = if small then 0.3 else math.clamp(m.model:GetExtentsSize().Y / 7, 0.45, 1),
		small = small,
		reachBy = t + (if force then 60 else cfg.reach),
		at = nil,
		untilT = math.huge,
		beat = math.random(1, 2),
		nextBeat = 0,
	}
	m.target = p
	if s then
		s.target = p
		s.lostAt = nil
	end
	return true
end

-- Off the door. "out": they came out while it was there (it has them); else it gives up on them
-- as at any hide.
local function endDoor(m: Minion, t: number, how: string)
	local dr = m.door
	if not dr then
		return
	end
	m.door = nil
	local p = dr.player
	local s = m.stalk
	if how == "out" then
		m.target = p
		if s then
			s.target = p
			s.lostAt = nil
			s.cooldown[p] = nil
			local r = Game.Survivors.root(p)
			s.lastSeen = if r then r.Position else nil
		end
		return
	end
	m.doorAfter = t + dr.cfg.after
	local cfg = stalkOf(m.def)
	if cfg and s then
		giveUp(m, cfg, p, t)
	else
		if m.target == p then
			m.target = nil
		end
		m.heard = m.home
	end
end

-- A try at the door: the lock moves it, the blow sounds on it, the body lunges.
local function knock(m: Minion, dr: Door, how: string, t: number)
	local sounds = DOOR_SOUNDS[how]
	if not sounds then
		return -- ("listen")
	end
	local lock = dr.lock
	pcall(lock.knock, how, if how == "bang" then dr.strength else dr.strength * 0.6)
	local pitch = (lock.pitch or 1) * (if dr.small then 1.25 else 1)
	for _, snd in sounds do
		Net.Event:FireAllClients("Sfx", snd[1], lock.face, {
			Volume = snd[2] * (0.55 + 0.45 * dr.strength),
			PlaybackSpeed = snd[3] * pitch * (0.93 + math.random() * 0.14),
			RollOffMaxDistance = 110,
		})
	end
	if how == "bang" or how == "thump" then
		lunge(m, t) -- (its body lunges at the door: EnemyRig's attack)
	end
end

-- The door, this tick: true while it's on its way there or at it.
local function doorStep(m: Minion, t: number): boolean
	local dr = m.door
	if not dr then
		return false
	end
	local p = dr.player
	if not p.Parent or not Game.Survivors.isAlive(p) or Game.Survivors.lockerOf(p) ~= dr.spot then
		local out = p.Parent ~= nil
			and Game.Survivors.isAlive(p)
			and p:GetAttribute("Hidden") ~= true
			and not p:GetAttribute("InCutscene")
			and not p:GetAttribute("Grabbed")
		endDoor(m, t, if out then "out" else "lost")
		return false
	end
	local stalkCfg = stalkOf(m.def)
	if stalkCfg and safeAt(stalkCfg, dr.lock.stand, p) then
		endDoor(m, t, "lost")
		return false
	end
	local here = m.root.Position
	-- Someone else walks up in plain sight: it goes for them.
	for _, q in Game.Survivors.alivePlayers() do
		local qr = Game.Survivors.root(q)
		if q ~= p and qr and sees(m, q, dr.cfg.distract) then
			endDoor(m, t, "lost")
			m.target = q
			local s = m.stalk
			if s then
				s.target = q
				s.lostAt = nil
				s.cooldown[q] = nil
				s.lastSeen = qr.Position
			end
			return false
		end
	end
	setState(m, "Chase", p)
	if not dr.at then
		if t > dr.reachBy then
			endDoor(m, t, "lost") -- (couldn't get to it)
			return false
		end
		if flat(dr.stand - here).Magnitude > math.max(2, d(m.def, "reach", 3.2) * 0.5) then
			m.humanoid.WalkSpeed = d(m.def, "speed", 15) * 0.75
			moveTo(m, dr.stand, t)
			return true
		end
		dr.at = t
		dr.untilT = t + between(dr.cfg.time)
		dr.nextBeat = t + between(dr.cfg.settle)
	end
	if t >= dr.untilT then
		endDoor(m, t, "gave up")
		return false
	end
	m.humanoid:MoveTo(here)
	face(m, dr.lock.face)
	if t >= dr.nextBeat then
		local how = dr.beats[(dr.beat - 1) % #dr.beats + 1]
		dr.beat += 1
		knock(m, dr, how, t)
		dr.nextBeat = t + (DOOR_GAP[how] or 1) * (0.8 + math.random() * 0.45)
	end
	return true
end

-- Debug: sends `model` to the door `player` is bolted behind (true if it's going).
function Minions.toDoor(model: Model, player: Player): boolean
	local m = byModel[model]
	if not m or m.ally or m.humanoid.Health <= 0 then
		return false
	end
	m.door = nil
	m.returning = false
	m.target = player
	return lockedAway(m, os.clock(), true)
end

-- A night's own moves ---------------------------------------------------------------------------
-- A def's `onSpot(model, player, why)` runs when it has just spotted someone it isn't after (a
-- fresh encounter: not a hit, not the same chase picked up again within a few seconds) and is
-- about to come for them, alert and all. `why`: "sight" (a kind that doesn't stalk), else
-- stalkStep's "spot" | "exposed" | "patience" | "bold". Return nil and it comes as usual. Return
-- "trail" and it stays on them its own way (MinionState "Stalk", TargetId them), or false and it
-- lets them be (Idle): either way the def's `hold` moves it from then on, and ends the move with
-- Minions.engage (it goes for them now) or by letting go (Minions has it again). Night 1's grinner
-- charges, flanks or bolts this way.

-- It goes for `player` now, from wherever it is: a night's own strike. `quiet`: no alert as it
-- comes (no scream, no shriek); else it screams as on any fresh chase.
function Minions.engage(model: Model, player: Player, quiet: boolean?)
	local m = byModel[model]
	if not m or m.ally or m.humanoid.Health <= 0 or m.leaving or m.finisher then
		return
	end
	if spared(player) then
		return -- (Keeping clear: nothing's set on them, the night's own call or not)
	end
	if aloft(player, m) then
		return -- (Up in the air: it can't get to them, so it isn't sent)
	end
	if letsBe(m, player) then
		return -- (Let be: it isn't set on someone it lets be)
	end
	local t = os.clock()
	m.target = player
	m.returning = false
	m.roam = nil
	m.heard = nil
	m.ignore[player] = nil
	local s = m.stalk
	if s then
		s.target = player
		s.lostAt = nil
		s.exposure = 0
		s.fullAt = nil
		s.cooldown[player] = nil
		local r = Game.Survivors.root(player)
		s.lastSeen = if r then r.Position else nil
	end
	if quiet then
		m.alerted[player] = true
		m.alertAt = t
	else
		m.alerted[player] = nil
	end
end

-- It goes to look at `pos` now, as at a noise it heard (a night's own lure: Night 1's big one
-- following whoever it came for, and the creeps it calls going to look for you). Not while it's
-- after or trailing someone, heading home, leaving or holding someone. False if it won't go.
function Minions.investigate(model: Model, pos: Vector3): boolean
	local m = byModel[model]
	if not m or m.ally or m.humanoid.Health <= 0 or m.leaving or m.finisher or m.target or m.returning then
		return false
	end
	if m.stalk and m.stalk.target then
		return false
	end
	return goLook(m, pos)
end

-- It goes to `at` now (as Minions.investigate, but there and nowhere else: no say from lookFrom),
-- looks about there for `seconds`, then walks back home. A night's own "it lost them here".
function Minions.lookAbout(model: Model, at: Vector3, seconds: number): boolean
	local m = byModel[model]
	if not m or m.ally or m.humanoid.Health <= 0 or m.leaving or m.finisher or m.target or m.returning then
		return false
	end
	if m.stalk and m.stalk.target then
		return false
	end
	m.heard = at
	m.heardAt = os.clock()
	m.linger = seconds
	m.lookAbout = nil
	return true
end

-- From inside a def's `hold` (which then returns true): this tick it walks toward `goal` at
-- `speed` (default its `wander`) instead of standing still, the way Minions walks anything: a
-- straight run or its path, round parked cars and fire, unsticking itself. A night's own route
-- (Career's walker in the park). Ask again every tick it should keep walking; no bite, no
-- targeting meanwhile, as in any hold.
function Minions.walk(model: Model, goal: Vector3, speed: number?)
	local m = byModel[model]
	if m then
		m.walkTo = goal
		m.walkSpeed = speed or d(m.def, "wander", 5)
	end
end

-- Its home (where it wanders, and its leash is measured from) is now `pos`: a night's own way of
-- letting one roam further (Night 1's big one, sent after someone by the troll).
function Minions.rehome(model: Model, pos: Vector3)
	local m = byModel[model]
	if m then
		m.home = pos
	end
end

-- It lets `player` be for `seconds` (default: its stalk's giveUp, else 30): off them, and it won't
-- go for them again till then, unless they walk right up to it on its own level (or hit it).
function Minions.forget(model: Model, player: Player, seconds: number?)
	local m = byModel[model]
	if not m or m.ally then
		return
	end
	local t = os.clock()
	local cfg = stalkOf(m.def)
	local secs = seconds or (if cfg then sc(cfg, "giveUp") else 30)
	m.ignore[player] = t + secs
	if m.target == player then
		m.target = nil
	end
	if m.door and m.door.player == player then
		m.door = nil
	end
	if m.roam and m.roam.player == player then
		m.roam = nil
	end
	local s = m.stalk
	if s then
		s.cooldown[player] = t + secs
		if s.target == player then
			s.target = nil
			resetStalk(s)
		end
	end
	if not m.target then
		setState(m, if s and s.target then "Stalk" else "Idle", s and s.target)
	end
end

-- Keeping clear (the block by Minions.spared) -----------------------------------------------------
-- Whoever it's after (or trailing) that the night says is spared, it lets go of. In the middle of
-- it, it runs: true while it does (that's its tick). Out past SHUN.clear it's done, and where it
-- stands is its home.
local function shunStep(m: Minion, t: number): boolean
	local s = m.stalk
	if m.target and spared(m.target) then
		Minions.forget(m.model, m.target, SHUN.forget)
	end
	if s and s.target and spared(s.target) then
		Minions.forget(m.model, s.target, SHUN.forget)
	end
	local here = m.root.Position
	local from = shunAt(here, if m.shun then SHUN.clear / SHUN.radius else 1)
	if not from then
		if m.shun then
			m.shun = nil
			m.home = here
			m.returning = false
			m.nextWander = t + 2 + math.random() * 3
		end
		return false
	end
	if not m.shun then
		m.shun = true
		m.door = nil
		m.roam = nil
		m.feud = nil
		m.heard = nil
		m.lookAbout = nil
		m.returning = false
	end
	m.target = nil
	if s and s.target then
		s.target = nil
		resetStalk(s)
	end
	setState(m, "Idle")
	m.humanoid.WalkSpeed = d(m.def, "speed", 15)
	moveTo(m, here + flatUnit(here - from, m.root.CFrame.LookVector) * SHUN.run, t)
	return true
end

-- How many are running from something now, and how many places there are to run from.
function Minions.shunning(): (number, number)
	local n = 0
	for _, m in live do
		if m.shun then
			n += 1
		end
	end
	return n, #shunSpots
end

-- Out of reach ----------------------------------------------------------------------------------
-- Whoever it's chasing is up somewhere it can't get to (a bus roof, a ledge, a crate it can't
-- climb), or there's no way there at all: once it has stood under them going nowhere (or, with no
-- path to them, got no nearer) for UNREACH.time seconds (time a night's `hold` keeps it still
-- doesn't count, and a moment's jostle only fades it), it loses interest. It paces about below
-- them a few seconds (`roam`), stopping now and then to look up at them, then goes: home if
-- that's `home` studs from them, else `away` studs off (with `leave`: it walks off and is gone,
-- as Minions.leave). It lets them be for `ignore` seconds more (Minions.forget), unless they come
-- down and walk right up to it, or hit it. Every kind does this while Minions moves it;
-- `unreachable = false` in a def opts out, a table overrides UNREACH's fields.
local UNREACH = {
	time = 3, -- (under a stalker's `persist`: a roof's edge hides them once it's right under them)
	high = 4.5, -- (they're this much higher than it...
	flat = 18, -- ...this close across, so it's under them...
	slow = 3, -- ...and it's barely moving: pressed up against whatever they're on)
	progress = 1.5, -- this much nearer counts as getting somewhere
	roam = { 4, 7 },
	ignore = 30,
	home = 50,
	away = 50,
	leave = false,
}
local unreachCfg: { [Def]: any } = {}
local LEAVE_SIGHT = 80 -- (walking off for good: gone once nobody this close can see it)

local function unreachOf(def: Def): { [string]: any }?
	local c = unreachCfg[def]
	if c == nil then
		local o = def.unreachable
		if o == false then
			c = false
		elseif type(o) == "table" then
			c = table.clone(UNREACH)
			for k, v in o do
				c[k] = v
			end
		else
			c = UNREACH
		end
		unreachCfg[def] = c
	end
	return if c then c else nil
end

local function startRoam(m: Minion, cfg: { [string]: any }, p: Player, t: number)
	local roamFor = between(cfg.roam)
	Minions.forget(m.model, p, roamFor + cfg.ignore)
	m.roam = { player = p, at = m.root.Position, untilT = t + roamFor, nextAt = 0, cfg = cfg }
	m.stuck = 0
	m.stuckBest = nil
	m.stuckFor = nil
end

-- Each chase tick Minions moves it: true once it has given up on `p` (it paces about now).
local function outOfReach(
	m: Minion,
	cfg: { [string]: any },
	p: Player,
	r: BasePart,
	dist: number,
	reach: number,
	t: number
): boolean
	if m.stuckFor ~= p then
		m.stuckFor = p
		m.stuck = 0
		m.stuckBest = nil
	end
	local dt = math.clamp(t - m.stuckT, 0, 0.3)
	m.stuckT = t
	if dist <= reach then
		m.stuck = 0
		m.stuckBest = nil
		return false
	end
	local off = r.Position - m.root.Position
	if off.Y > cfg.high and flat(off).Magnitude < cfg.flat and flatSpeed(m.root) < cfg.slow then
		m.stuck += dt -- (right under them, up against whatever they're on: going nowhere)
	elseif m.noPath and flatSpeed(r) < cfg.slow * 2 then
		-- No way to them, and they're staying put (not running off: that's a chase), it counts
		-- only while it gets no nearer (it may be wading straight across to them).
		if not m.stuckBest or dist < m.stuckBest - cfg.progress then
			m.stuckBest = dist
		else
			m.stuck += dt
		end
	else
		m.stuck = math.max(0, m.stuck - dt) -- (a jostle isn't a way up: it fades, not resets)
	end
	if m.stuck < cfg.time then
		return false
	end
	startRoam(m, cfg, p, t)
	return true
end

-- Pacing about below them (true: that's its tick), then off it goes.
local function roamStep(m: Minion, t: number): boolean
	local roam = m.roam :: Roam
	local p = roam.player
	local r = if p.Parent and Game.Survivors.isAlive(p) then Game.Survivors.root(p) else nil
	-- They came down and walked up to it, or someone else did: it's done pacing.
	if r and not ignores(m, p, t) then
		m.roam = nil
		return false
	end
	for _, q in Game.Survivors.alivePlayers() do
		if q ~= p and not ignores(m, q, t) and sees(m, q, IGNORE_CLOSE + 4) then
			m.roam = nil
			return false
		end
	end
	if t < roam.untilT then
		setState(m, "Idle")
		if t >= roam.nextAt then
			roam.nextAt = t + 1.2 + math.random() * 1.6
			if r and math.random() < 0.4 then
				m.humanoid:MoveTo(m.root.Position) -- (it stops, and looks up at them)
				face(m, r.Position)
			else
				local a = math.random() * math.pi * 2
				local rad = 3 + math.random() * 7
				m.humanoid.WalkSpeed = d(m.def, "wander", 5) * 1.3
				m.humanoid:MoveTo(
					Steer.outside(roam.at + Vector3.new(math.cos(a) * rad, 0, math.sin(a) * rad), steerOpts(m, t))
				)
			end
		end
		return true
	end
	m.roam = nil
	local cfg = roam.cfg
	local from = if r then r.Position else m.root.Position
	if (m.home - from).Magnitude >= cfg.home then
		m.heard = m.home
	elseif cfg.leave and not m.def.stays then
		Minions.leave(m.model, from)
		if m.leaving then
			m.leaving.sight = LEAVE_SIGHT -- (they're up high, maybe with a torch: it goes farther first)
		end
	else
		local away = flatUnit(m.root.Position - from, -flatUnit(m.root.CFrame.LookVector, Vector3.zAxis))
		local hit = workspace:Raycast(m.root.Position, away * cfg.away, rayParams)
		m.heard = if hit then hit.Position - away * 2 else m.root.Position + away * cfg.away
	end
	return true
end

-- Pacing about below someone it couldn't get to (a night's `hold` can let it be meanwhile).
function Minions.roaming(model: Model): boolean
	local m = byModel[model]
	return m ~= nil and m.roam ~= nil
end

-- Its second wind's spent, without a death: its next one is for good. (Debug: a kill at once.)
function Minions.spendWind(model: Model)
	windUsed[model] = true
end

-- Its health left (bat hits) and its full health, or nil when it isn't in the fight (dead, or
-- playing dead).
function Minions.healthOf(model: Model): (number?, number?)
	local m = byModel[model]
	if not m then
		return nil, nil
	end
	return m.health, d(m.def, "health", 2)
end

-- What it's doing, for debug listings ("Stalk 0.42 → Name").
function Minions.describe(model: Model): string?
	local m = byModel[model]
	if not m then
		return nil
	end
	local a = m.ally
	if a then
		local prey = a.sent or a.prey
		return string.format(
			"%s · %s's%s",
			m.state,
			a.owner.Name,
			if prey then string.format(" → %s%s", prey.Name, if a.sent == prey then " (sent)" else "") else ""
		)
	end
	local s = m.stalk
	local door = (if m.door then " (door)" else "") .. (if m.roam then " (pacing: out of reach)" else "")
	if not s then
		return m.state .. door
	end
	local who = m.target or s.target
	return string.format(
		"%s%s p%.2f x%.2f bold%d%s%s",
		m.state,
		if who then " → " .. who.Name else "",
		s.progress,
		s.exposure,
		s.bold,
		if s.lostAt then " (blind)" else "",
		door
	)
end

-- How each one's getting about (Studio: GigglesDebug steer), nearest `from` first: its kind, state,
-- distance, how its last step went (straight | path | car | fire | boxed | sidestep | wall stop |
-- wall slide | wall push: server/Clearance; "brave": charging through fire), seconds it's been
-- getting nowhere and the sidesteps that took, and how far its root is from a building's wall.
function Minions.steerReport(from: Vector3?): { string }
	local t = os.clock()
	local rows: { { d: number, s: string } } = {}
	for _, m in live do
		local dd = if from then (m.root.Position - from).Magnitude else 0
		local gap = Clearance.gap(m.model) -- (a building's wall within 8 studs of its reach: how far)
		-- (Where it's off to with nobody to chase: what it heard, home, or looking about.)
		local going = if m.heard
			then string.format(
				", to look %.0fst off%s%s",
				flat(m.heard - m.root.Position).Magnitude,
				if m.heard == m.home then " (home)" else "",
				if m.linger then " (then looks about)" else ""
			)
			elseif m.lookAbout then ", looking about"
			else ""
		table.insert(rows, {
			d = dd,
			s = string.format(
				"%s %s %.0fst: %s%s, stuck %.1fs (%d sidesteps)%s%s%s%s%s",
				m.kind,
				m.state,
				dd,
				m.steer,
				if t < m.braveUntil then " (brave)" else "",
				m.stall,
				m.unsticks,
				if m.side then string.format(", side %d", m.side) else "",
				if gap then string.format(", wall %.1f", gap) else "",
				going,
				if m.returning then ", going home" else "",
				if m.noPath then ", no path" else ""
			),
		})
	end
	table.sort(rows, function(a, b)
		return a.d < b.d
	end)
	local out = {}
	for _, r in rows do
		table.insert(out, r.s)
	end
	return out
end

-- Summoned --------------------------------------------------------------------------------------
-- Minions.summon(kind, cf, owner, opts) spawns one on `owner`'s side. It never goes for a player.
--   At heel: a loose fan behind its summoner (the way they're going), walking, trotting or running
--   to keep up (ALLY.run is past a sprint); left ALLY.jump studs behind, or stuck getting no nearer
--   for ALLY.stuck seconds, it's at their side again (opts.onJump(model, from, to): the night's
--   puff of ash). Not while they're in a seat: it runs after the car, and turns up when they stop.
--   Going for people: opts.preys() is everyone it may go for right now ({ [Model]: BasePart }, the
--   living and standing: the night's say). Whoever its summoner sent it at (Minions.command) first,
--   up to ALLY.sent studs from them; else the nearest it can see within ALLY.sight of itself while
--   they're within ALLY.reach of its summoner. Its bite is opts.bite(model, prey, owner). Once
--   they're out of preys() (down, dead, tied: the night's call), it's back at heel. One it can't
--   get any nearer for ALLY.stuck seconds it lets be for ALLY.skip.
--   Hits: a survivor's dismisses it (Minions.damage; opts.onDismiss(model, by) first, then it's
--   gone); anyone else's hurt it and stagger it as any minion's, never turning it on a player
--   (one with opts.attacker, an officer's round or a wild one's bite, it goes for: allyAnswer).
local ALLY = {
	sight = 40,
	reach = 70,
	sent = 220,
	walk = 9,
	trot = 15,
	run = 21, -- (a sprint is 20)
	jump = 85,
	stuckFar = 25, -- (stuck only counts this far from its summoner)
	stuck = 5,
	skip = 12,
	scan = 0.4,
	jumpGap = 3,
	groanGap = 8,
}
-- Each one's spot at heel by its place among its summoner's (two to a pair: either side of
-- straight behind them): { degrees off straight behind, studs back }.
local HEEL = { { 20, 5 }, { 42, 5.5 }, { 66, 6.5 }, { 90, 7.5 }, { 30, 9.5 }, { 55, 10.5 } }

local allySlots: { [Minion]: number } = {}
local slotsAt = -1

-- Its place among its summoner's (worked out once a tick for all of them).
local function slotOf(m: Minion, t: number): number
	if slotsAt ~= t then
		slotsAt = t
		table.clear(allySlots)
		local n: { [Player]: number } = {}
		for _, o in live do
			local a = o.ally
			if a then
				local k = n[a.owner] or 0
				allySlots[o] = k
				n[a.owner] = k + 1
			end
		end
	end
	return allySlots[m] or 0
end

local function heel(a: Ally, slot: number, or_: BasePart): Vector3
	local v = flat(or_.AssemblyLinearVelocity)
	if v.Magnitude > 2 then
		a.back = -v.Unit
	end
	local h = HEEL[math.floor(slot / 2) % #HEEL + 1]
	local turn = math.rad(h[1]) * (if slot % 2 == 0 then 1 else -1)
	return or_.Position + CFrame.Angles(0, turn, 0):VectorToWorldSpace(a.back) * h[2]
end

-- Who the night says it may go for now.
local function preysOf(a: Ally): { [Model]: BasePart }
	local fn = a.opts.preys
	if type(fn) ~= "function" then
		return {}
	end
	local ok, list = pcall(fn)
	return if ok and type(list) == "table" then list else {}
end

-- The nearest of them it can see (and that's near enough its summoner).
local function allyPick(m: Minion, a: Ally, preys: { [Model]: BasePart }, near: Vector3, t: number): (Model?, BasePart?)
	local here = m.root.Position
	local best, bestRoot, bestD = nil, nil, ALLY.sight
	for model, r in preys do
		if (a.skip[model] or 0) > t or not model.Parent then
			continue
		end
		local dist = (r.Position - here).Magnitude
		if dist < bestD and (r.Position - near).Magnitude <= ALLY.reach then
			local hit = workspace:Raycast(here, r.Position - here, rayParams)
			if not hit or hit.Instance:IsDescendantOf(model) then
				best, bestRoot, bestD = model, r, dist
			end
		end
	end
	return best, bestRoot
end

-- Back at its summoner's side (on the ground behind them). False if there's no floor there.
local function allyJump(m: Minion, a: Ally, or_: BasePart, spot: Vector3, t: number): boolean
	if t < a.nextJump then
		return false
	end
	a.nextJump = t + ALLY.jumpGap
	-- (Its own spot at heel, but never through a wall: short of whatever's there.)
	local off = flat(spot - or_.Position)
	local dir = if off.Magnitude > 0.5 then off.Unit else a.back
	local len = math.max(off.Magnitude, 4)
	local side = workspace:Raycast(or_.Position, dir * len, rayParams)
	local back = if side then math.max(0, side.Distance - 2) else len
	local down = Vector3.new(0, -24, 0)
	local hit = workspace:Raycast(or_.Position + dir * back + Vector3.new(0, 2, 0), down, rayParams)
	if not hit or hit.Material == Enum.Material.Water then
		return false
	end
	local from = m.root.Position
	-- (Its root stands as high over the new ground as it does over the old.)
	local under = workspace:Raycast(from, Vector3.new(0, -12, 0), rayParams)
	local lift = if under
		then math.clamp(from.Y - under.Position.Y, 0.5, 8)
		else m.humanoid.HipHeight + m.root.Size.Y / 2
	local at = hit.Position + Vector3.new(0, lift, 0)
	local goal = CFrame.lookAt(at, at + flatUnit(-a.back, Vector3.zAxis))
	m.model:PivotTo(goal * m.root.CFrame:ToObjectSpace(m.model:GetPivot()))
	m.root.AssemblyLinearVelocity = Vector3.zero
	m.waypoints = {}
	m.noPath = false
	a.moved, a.best = t, nil
	local fn = a.opts.onJump
	if type(fn) == "function" then
		task.spawn(pcall, fn, m.model, from, at)
	end
	return true
end

local function allyStep(m: Minion, t: number)
	local a = m.ally :: Ally
	local def = m.def
	local owner = a.owner
	local here = m.root.Position
	local or_ = if owner.Parent and Game.Survivors.isAlive(owner) then Game.Survivors.root(owner) else nil
	if not or_ then
		-- (Its summoner's gone or dead: the night sends it back. Meanwhile it stands.)
		setState(m, "Idle")
		m.humanoid:MoveTo(here)
		return
	end
	local preys = preysOf(a)
	-- Who it's after: whoever it was sent at, else whoever it was on, else the nearest it sees.
	local prey: Model? = nil
	local pr: BasePart? = nil
	local sent = a.sent
	if sent and sent.Parent and preys[sent] and (preys[sent].Position - or_.Position).Magnitude <= ALLY.sent then
		prey, pr = sent, preys[sent]
	else
		a.sent = nil
		local was = a.prey
		if
			was
			and was.Parent
			and preys[was]
			and (a.skip[was] or 0) <= t
			and (preys[was].Position - or_.Position).Magnitude <= ALLY.reach
		then
			prey, pr = was, preys[was]
		elseif t >= a.nextScan then
			a.nextScan = t + ALLY.scan
			prey, pr = allyPick(m, a, preys, or_.Position, t)
		end
	end
	if prey ~= a.prey then
		a.prey = prey
		a.moved, a.best = t, nil
		if prey and t - a.groanAt > ALLY.groanGap and math.random() < 0.4 then
			a.groanAt = t
			sfx(def, "Alert", here, { Volume = 0.45, RollOffMaxDistance = 70 }) -- (low: its voice)
		end
	end
	if prey and pr then
		setState(m, "Chase")
		m.humanoid.WalkSpeed = d(def, "speed", 15)
		-- (A creature, and a giant at that: to its legs, not up to its root. offUp.)
		local pm = byModel[prey]
		local dist = if pm then offUp(m, pm) else (pr.Position - here).Magnitude
		local low = if pm then Vector3.new(0, d(pm.def, "rise", 0), 0) else Vector3.zero
		-- (Never through a wall: it goes on round. server/Clearance.)
		if dist < d(def, "reach", 3.2) and not Clearance.blocked(here, pr.Position - low) then
			a.moved, a.best = t, nil
			if not crowdHold(m, pr.Position, t, 2, pm) then -- (standing in another one: CROWD)
				m.humanoid:MoveTo(here)
				face(m, pr.Position)
			end
			if t - m.lastBite > d(def, "biteCooldown", 1.1) then
				m.lastBite = t
				lunge(m, t)
				sfx(def, "Bite", here)
				local fn = a.opts.bite
				if type(fn) == "function" then
					local ok, err = pcall(fn, m.model, prey, owner)
					if not ok then
						warn("[Minions] summoned bite error:", err)
					end
				end
			end
			return
		end
		if not a.best or dist < a.best - 1.5 then
			a.best, a.moved = dist, t
		elseif t - a.moved > ALLY.stuck then
			-- (No nearer in a while: it lets them be, and comes back.)
			a.skip[prey] = t + ALLY.skip
			if a.sent == prey then
				a.sent = nil
			end
			a.prey = nil
			a.moved, a.best = t, nil
			return
		end
		-- (Just short of them: the clear-run ray in moveTo would otherwise stop on their body.)
		moveTo(m, pr.Position - low + flatUnit(here - pr.Position, Vector3.zAxis) * 2, t, true)
		return
	end
	-- At heel.
	setState(m, "Idle")
	local goal = heel(a, slotOf(m, t), or_)
	local ownerD = flat(or_.Position - here).Magnitude
	if ownerD > ALLY.stuckFar then
		if not a.best or ownerD < a.best - 1.5 then
			a.best, a.moved = ownerD, t
		end
	else
		a.best, a.moved = nil, t
	end
	if
		not seated(owner)
		and (ownerD > ALLY.jump or (ownerD > ALLY.stuckFar and t - a.moved > ALLY.stuck))
		and allyJump(m, a, or_, goal, t)
	then
		return
	end
	if flat(goal - here).Magnitude < 2 then
		m.humanoid:MoveTo(here)
		return
	end
	m.humanoid.WalkSpeed = if ownerD > 24 then ALLY.run elseif ownerD > 12 then ALLY.trot else ALLY.walk
	moveTo(m, goal, t)
end

-- One `kind` at `cf`, on `owner`'s side (see above). opts = { preys = fn(): { [Model]: BasePart },
-- bite = fn(model, prey, owner), onDismiss = fn(model, by?)?, onJump = fn(model, from, to)? }.
function Minions.summon(kind: string, cf: CFrame, owner: Player, opts: { [string]: any }?): Model?
	local model = Minions.spawn(kind, cf)
	local m = model and byModel[model]
	if not model or not m then
		return nil
	end
	local t = os.clock()
	local or_ = Game.Survivors.root(owner)
	m.stalk = nil
	m.ally = {
		owner = owner,
		opts = opts or {},
		prey = nil,
		sent = nil,
		nextScan = 0,
		moved = t,
		best = nil,
		nextJump = 0,
		back = -flatUnit(if or_ then or_.CFrame.LookVector else cf.LookVector, Vector3.zAxis),
		skip = {},
		groanAt = 0,
	}
	model:SetAttribute("Summoned", owner.UserId)
	return model
end

-- Sends it at `prey` (one of the night's preys): first, until they're down or out of reach.
function Minions.command(model: Model, prey: Model): boolean
	local m = byModel[model]
	local a = m and m.ally
	if not a then
		return false
	end
	a.sent = prey
	a.skip[prey] = nil
	a.moved, a.best = os.clock(), nil
	return true
end

-- Every one of `owner`'s at `prey`. Returns how many went.
function Minions.commandAll(owner: Player, prey: Model): number
	local n = 0
	for _, m in live do
		if m.ally and m.ally.owner == owner and Minions.command(m.model, prey) then
			n += 1
		end
	end
	return n
end

-- Gone, as if it was never there: no body (`by`: who sent it back, if anyone).
function Minions.dismiss(model: Model, by: Player?): boolean
	local m = byModel[model]
	local a = m and m.ally
	if not m or not a then
		return false
	end
	remove(m)
	local fn = a.opts.onDismiss
	if type(fn) == "function" then
		local ok, err = pcall(fn, model, by)
		if not ok then
			warn("[Minions] onDismiss error:", err)
		end
	end
	model:Destroy()
	return true
end

-- Every summoned one (`owner`'s, or everyone's). Returns how many went.
function Minions.dismissAll(owner: Player?): number
	local n = 0
	for _, m in table.clone(live) do
		if m.ally and (owner == nil or m.ally.owner == owner) and Minions.dismiss(m.model) then
			n += 1
		end
	end
	return n
end

-- The summoned ones on their feet (`owner`'s, or everyone's): model → root.
function Minions.summoned(owner: Player?): { [Model]: BasePart }
	local out = {}
	for _, m in live do
		local a = m.ally
		if a and (owner == nil or a.owner == owner) and m.model.Parent and m.humanoid.Health > 0 then
			out[m.model] = m.root
		end
	end
	return out
end

-- The wild ones that are a threat right now: after someone (chasing them, or a stalker trailing
-- them), or fighting a summoned one back. model → root. Not one that's leaving, playing dead or
-- knocked flat, and never one that's after nobody: a calm one is let be. (Career's spell book:
-- what its summoned ones go for, besides people.)
function Minions.threats(): { [Model]: BasePart }
	local out = {}
	for _, m in live do
		if m.ally or m.leaving or not m.model.Parent or m.humanoid.Health <= 0 then
			continue
		end
		local s = m.stalk
		local after = m.target or (s and s.target)
		if m.feud or (after and after.Parent and Game.Survivors.isAlive(after)) then
			out[m.model] = m.root
		end
	end
	return out
end

function Minions.summonerOf(model: Model): Player?
	local m = byModel[model]
	return if m and m.ally then m.ally.owner else nil
end

-- The tick ------------------------------------------------------------------------------------

local LOOK_GIVE_UP = 25 -- seconds on its way to look about somewhere: it looks about where it's got to
local LOOK_HOME = 24 -- done looking about this far from home, it walks back (nearer: it wanders back)
-- On its way to something heard (or back home) and no nearer for this long (it's the other side of
-- a wall it has no way round, upstairs, fenced off): it lets it go, where it used to run at the wall
-- until something else took its mind off it.
local LOOK_STALL = 8

-- Walls (see the header; server/Clearance): once a tick, after every walk asked of them this tick.
local governing = false
local function governAll()
	governing = false
	local t = os.clock()
	for _, m in live do
		if m.model.Parent and m.humanoid.Health > 0 and not m.finisher then
			local body = m.body or Clearance.body(m.model)
			m.body = body
			if body then
				-- (Mid-swing: at its lunge's reach, what of it fit.)
				local share = if t < m.lungeUntil then m.lungeFit else 0
				local how = Clearance.govern(m.model, m.humanoid, m.root, body, share)
				if how then
					m.steer = "wall " .. how
				end
			end
		end
	end
end

-- Fighting a summoned one back (see Fighting back, by Minions.damage): true while it is.
local function feudStep(m: Minion, t: number): boolean
	local f = m.feud :: Feud
	local o = f.foe
	local def = m.def
	local here = m.root.Position
	local cfg = stalkOf(def)
	local homeLeash = d(def, "leash", 90)
	local leash = if cfg then (cfg.leash or homeLeash * 2.5) else homeLeash
	local over = t > f.untilT
		or byModel[o.model] ~= o
		or not o.ally
		or o.humanoid.Health <= 0
		or (o.root.Position - here).Magnitude > FEUD.far
		or (here - m.home).Magnitude > leash
	if not over and Minions.shelter then
		local ok, inside = pcall(Minions.shelter, o.root.Position, here)
		over = ok and inside == true
	end
	if over then
		m.feud = nil
		return false
	end
	local at = o.root.Position
	setState(m, "Chase")
	m.humanoid.WalkSpeed = d(def, "speed", 15)
	if offTo(m, at) < d(def, "reach", 3.2) and not Clearance.blocked(here, at) then
		if not crowdHold(m, at, t, 2, o) then -- (standing in another one: CROWD)
			m.humanoid:MoveTo(here)
			face(m, at)
		end
		if t - m.lastBite > d(def, "biteCooldown", 1.1) then
			m.lastBite = t
			lunge(m, t)
			sfx(def, "Bite", here)
			local hits = math.max(1, math.floor(d(def, "damage", 12) / FEUD.per + 0.5))
			Minions.damage(o.model, here, hits, nil, { attacker = m.model, source = "Bite" })
		end
		return true
	end
	-- (Just short of it: the clear-run ray in moveTo would otherwise stop on its body.)
	moveTo(m, at + flatUnit(here - at, Vector3.zAxis) * 2, t, true)
	return true
end

local function step(m: Minion, t: number)
	if not m.model.Parent or m.humanoid.Health <= 0 then
		remove(m)
		return
	end
	local def = m.def
	-- Let be a while, it heals (def.regen: server/Regen).
	if def.regen then
		local was = m.health
		m.health = Regen.step(def.regen, was, d(def, "health", 2), m.hurtAt, t, math.min(t - m.healT, 0.3))
		if m.health ~= was then
			HpBar.mend(m.model, m.health, d(def, "health", 2))
		end
	end
	m.healT = t
	if m.finisher then
		local f = m.finisher
		m.humanoid.WalkSpeed = 0
		m.humanoid:MoveTo(m.root.Position)
		if not f.player.Parent or not Game.Survivors.isAlive(f.player) or t > f.untilT + 1.5 then
			endFinisher(m, false)
		end
		return
	end
	if t < m.hurtUntil or t < pausedUntil then
		m.humanoid.WalkSpeed = 0
		return
	end
	if m.ally then
		allyStep(m, t)
		return
	end
	-- Leaving (it thinks it killed someone): off it walks, and once nobody's near to see, it's gone.
	local leaving = m.leaving
	if leaving then
		local far = (m.root.Position - leaving.from).Magnitude > 45 or t > leaving.untilT
		if (far and not inView(m, leaving.sight or 40)) or t > leaving.untilT + 20 then
			remove(m)
			m.model:Destroy()
			return
		end
		m.humanoid.WalkSpeed = d(def, "speed", 15) * 0.55
		moveTo(m, leaving.goal, t)
		return
	end
	-- Let be: whoever it's after or trailing that the night says it lets be now, it lets go of
	-- (before the def's hold, which reads who it's after).
	if Minions.letsBe then
		if m.target and letsBe(m, m.target) then
			Minions.forget(m.model, m.target, 0)
		end
		local trail = m.stalk and m.stalk.target
		if trail and letsBe(m, trail) then
			Minions.forget(m.model, trail, 0)
		end
	end
	-- A night can hold a minion still (e.g. frozen in a flashlight beam): no moving, no biting. Or
	-- walk it somewhere itself meanwhile (Minions.walk, asked from inside the hold): its own route.
	m.walkTo = nil
	if def.hold and def.hold(m.model, t) then
		local to = m.walkTo
		if to then
			cues(m, t) -- (walking, it's heard as ever)
			m.humanoid.WalkSpeed = m.walkSpeed
			moveTo(m, to, t)
		else
			m.humanoid.WalkSpeed = 0
			m.humanoid:MoveTo(m.root.Position)
		end
		return
	end
	cues(m, t)
	-- Keeping clear: off whoever the night says to let be, and out of the middle of it.
	if (#shunSpots > 0 or m.shun) and shunStep(m, t) then
		return
	end
	-- A summoned one's been at it: it fights that one back first (Fighting back).
	if m.feud and feudStep(m, t) then
		return
	end
	-- Whoever it was after is up out of its reach: it paces about below them, then goes.
	if m.roam and roamStep(m, t) then
		return
	end
	-- Whoever it's after bolted themselves in nearby: it tries the door first (see Locked doors).
	if (m.door or (not m.returning and lockedAway(m, t))) and doorStep(m, t) then
		return
	end
	local cfg = stalkOf(def)
	local s = m.stalk
	-- Pick (or keep) a target. Past its leash it walks home first: re-targeting on the next tick
	-- would leave it standing at the edge, not biting, while someone bats it to death.
	local sight = d(def, "sight", 36)
	local homeLeash = d(def, "leash", 90)
	local leash = if cfg then (cfg.leash or homeLeash * 2.5) else homeLeash
	if m.returning and (m.root.Position - m.home).Magnitude < homeLeash * 0.7 then
		m.returning = false
	end
	if cfg and s and s.target and not m.target and (m.root.Position - m.home).Magnitude > leash then
		-- Trailed them as far as it goes: home.
		giveUp(m, cfg, s.target, t)
		m.returning = true
	end
	local target = if m.returning then nil else m.target
	local blind: Vector3? = nil
	if target and cfg and s then
		-- A stalker's chase: hide, sit, reach safety and it leaves you be; break its line of sight
		-- and it keeps on to where it last saw you for a few seconds, then goes back to trailing.
		local r = Game.Survivors.root(target)
		if not Game.Survivors.isAlive(target) or not r then
			target = nil
			s.target = nil
		elseif sheltered(cfg, target, r.Position) or target:GetAttribute("InCutscene") then
			giveUp(m, cfg, target, t)
			target = nil
		elseif sees(m, target, sight * 1.6) then
			s.lostAt = nil
			s.lastSeen = r.Position
		else
			s.lostAt = s.lostAt or t
			local lost = t - (s.lostAt :: number)
			local gap = (r.Position - m.root.Position).Magnitude
			local shakeTime = sc(cfg, "shakeTime") * (if target:GetAttribute("FlashlightOn") then 1.7 else 1)
			if gap >= sc(cfg, "shake") and (lost >= shakeTime or lost > sc(cfg, "persist")) then
				-- Got far enough ahead and out of sight: you lost it. Home, and it leaves you be.
				escapedAt[target] = t
				giveUp(m, cfg, target, t)
				m.returning = true
				target = nil
			elseif lost > sc(cfg, "persist") or not s.lastSeen then
				-- Lost them: back to creeping, from fairly close.
				s.target = target
				resetStalk(s)
				s.progress = 0.45
				m.target = nil
				target = nil
			else
				blind = s.lastSeen
			end
		end
	elseif target and (not Game.Survivors.isAlive(target) or not sees(m, target, sight * 1.6)) then
		-- Out of its sight with a gap: that's a getaway too (the Sprint guard in the noise listener).
		local tr = Game.Survivors.isAlive(target) and Game.Survivors.root(target)
		if tr and (tr.Position - m.root.Position).Magnitude >= 30 then
			escapedAt[target] = t
		end
		target = nil
	end
	if not target and not m.returning then
		local why: string? = nil
		if cfg and s then
			local commit, handled, reason = stalkStep(m, cfg, t)
			if commit then
				target = commit
				why = reason
				s.target = commit
				s.lostAt = nil
				s.exposure = 0
				s.fullAt = nil
				local cr = Game.Survivors.root(commit)
				s.lastSeen = if cr then cr.Position else nil
				if t - m.alertAt > 6 then
					m.alerted[commit] = nil -- (it screams every time it comes for you)
				end
			elseif handled then
				m.target = nil
				return
			end
		else
			local best, bestD = nil, math.huge
			for _, p in Game.Survivors.alivePlayers() do
				local r = Game.Survivors.root(p)
				if r and not ignores(m, p, t) and isPrey(m, p) and sees(m, p, acquireRange(m, p, r, sight)) then
					local dist = (r.Position - m.root.Position).Magnitude
					if dist < bestD then
						best, bestD = p, dist
					end
				end
			end
			target = best
			why = "sight"
		end
		-- Just spotted them: the night may have it do something else than come straight in (see
		-- A night's own moves). "trail": still on them, its own way; false: it lets them be.
		if target and def.onSpot and not m.alerted[target] then
			local ok, res = pcall(def.onSpot, m.model, target, why)
			if not ok then
				warn("[Minions] onSpot error:", res)
			elseif res == false or res == "trail" then
				local trail = res == "trail"
				m.target = nil
				if s then
					s.exposure = 0
					s.fullAt = nil
					s.target = if trail then target else nil
					if not trail then
						resetStalk(s)
					end
				end
				setState(m, if trail then "Stalk" else "Idle", if trail then target else nil)
				return
			end
		end
	end
	if target and not m.alerted[target] then
		m.alerted[target] = true
		m.alertAt = t
		-- (Not again over a scream it came out with a moment ago.)
		if t - (screamedAt[m.model] or -math.huge) > 4 then
			scream({ m.model }, def)
		end
		local shriek = d(def, "shriek", 60)
		if shriek > 0 then
			-- (Noted first: the listener below tells from it who screamed.)
			lastShriek = { at = m.root.Position, model = m.model, def = def, t = t }
			Game.Noise.emit(m.root.Position, shriek, "Shriek", nil)
		end
	end
	m.target = target

	if target then
		local r = Game.Survivors.root(target)
		if not r then
			return
		end
		if (m.root.Position - m.home).Magnitude > leash then
			if cfg and s then
				giveUp(m, cfg, target, t)
			end
			m.target = nil
			m.returning = true
			m.heard = m.home
			setState(m, "Idle")
			return
		end
		setState(m, "Chase")
		m.humanoid.WalkSpeed = d(def, "speed", 15)
		local dist = offTo(m, r.Position)
		local reach = d(def, "reach", 3.2)
		-- (Before going on blind: right under someone on a roof, the roof's edge hides them.)
		local unreach = unreachOf(def)
		if unreach and outOfReach(m, unreach, target, r, dist, reach, t) then
			return -- (up where it can't get to them: it paces about below now; see Out of reach)
		end
		if blind then
			moveTo(m, blind, t) -- (where it last saw you)
			return
		end
		m.lookAbout = nil
		-- (Within reach, but a wall between them: no bite through it, and it isn't "at" them: it goes
		-- on round, by its path. server/Clearance.)
		local walled = dist < reach and Clearance.blocked(m.root.Position, r.Position)
		if dist < reach and not walled and t - m.lastBite > d(def, "biteCooldown", 1.1) then
			bite(m, target, t)
		end
		-- (Up on them, off a ledge or shoved there: back off them it steps. Not while they're down:
		-- their middle's on the ground then. CROWD.)
		local down = if CROWD.on and not target:GetAttribute("Ragdoll") then crowdOn(m, r) else nil
		if down then
			m.humanoid:MoveTo(down)
			m.steer = "crowd off them"
			return
		end
		-- (At them, or as near as a wall lets it get, and standing in another one: out of them it
		-- steps, and waits its turn. CROWD.)
		if dist < reach + CROWD.near and crowdHold(m, r.Position, t, reach * 0.7) then
			return
		elseif dist < reach * 0.7 and not walled then
			-- Close enough: face them and hold, instead of shoving into their legs.
			m.humanoid:MoveTo(m.root.Position)
			face(m, r.Position)
		else
			-- (CROWD: with a clear run in, it makes for where it'll stand, short of them, not for
			-- their middle: at a run it was a stride into their legs before it knew to stop, and
			-- shoved them along or stepped up onto them.)
			local to = r.Position
			if CROWD.on and not walled and dist < reach + CROWD.brake then
				local here = m.root.Position
				local out = Vector3.new(here.X - to.X, 0, here.Z - to.Z)
				if out.Magnitude > 0.5 and workspace:Raycast(here, to - here, rayParams) == nil then
					to += out.Unit * (reach * CROWD.short)
				end
			end
			moveTo(m, to, t, true)
		end
		return
	end

	setState(m, "Idle")
	if m.heard then
		m.humanoid.WalkSpeed = d(def, "speed", 15) * 0.6
		local at = moveTo(m, m.heard, t) -- (beside it, if that's in a parked car or a fire)
		-- (There, or it's been LOOK_GIVE_UP seconds getting to somewhere it was sent to look about.)
		local linger = m.linger
		local off = offTo(m, at)
		if m.heardFor ~= m.heard then
			m.heardFor, m.heardNear, m.heardNearAt = m.heard, off, t
		elseif off < m.heardNear - 1 then
			m.heardNear, m.heardNearAt = off, t
		end
		local noNearer = t - m.heardNearAt > LOOK_STALL
		if off < 4 or (linger and t - m.heardAt > LOOK_GIVE_UP) or noNearer then
			m.heard = nil
			m.heardFor = nil
			if noNearer then
				m.returning = false -- (no way home either: it's as it was before it went)
			end
			m.linger = nil
			m.nextWander = t + (linger or 2)
			if linger then
				m.lookAbout = { at = m.root.Position, untilT = t + linger, nextT = t + 0.4 + math.random() * 0.6 }
			end
		end
		return
	end
	-- Looking about where it came to look (see Going to look): a few steps this way and that, then
	-- back to where it was.
	local la = m.lookAbout
	if la then
		if t >= la.untilT then
			m.lookAbout = nil
			if (m.root.Position - m.home).Magnitude > LOOK_HOME then
				m.heard = m.home
				m.heardAt = t
			end
		elseif t >= la.nextT then
			la.nextT = t + 1.1 + math.random() * 1.3
			m.humanoid.WalkSpeed = d(def, "wander", 5)
			local a = math.random() * math.pi * 2
			local rad = 1.5 + math.random() * 2
			m.humanoid:MoveTo(
				Steer.outside(la.at + Vector3.new(math.cos(a) * rad, 0, math.sin(a) * rad), steerOpts(m, t))
			)
		end
		return
	end
	if t >= m.nextWander then
		m.nextWander = t + 3 + math.random() * 5
		m.humanoid.WalkSpeed = d(def, "wander", 5)
		-- (Somewhere with no wall in the way, if a few tries find one: it doesn't walk at a house.)
		local here = m.root.Position
		local to = here
		for _ = 1, 3 do
			local a = math.random() * math.pi * 2
			local rad = 4 + math.random() * 14
			to = m.home + Vector3.new(math.cos(a) * rad, 0, math.sin(a) * rad)
			if not Clearance.blocked(here, Vector3.new(to.X, here.Y, to.Z)) then
				break
			end
		end
		m.humanoid:MoveTo(Steer.outside(to, steerOpts(m, t)))
	end
end

-- Something screamed at `at`: the nearest answering kinds in range go to look (see the header).
local function answerShriek(at: Vector3)
	local from = lastShriek
	if from and (os.clock() - from.t > 1 or (from.at - at).Magnitude > 0.5) then
		from = nil -- (not a minion's: a roost bursting, a night's own)
	end
	if from and from.def.answersShriek then
		return -- (one answerer's scream doesn't bring the rest: no chain through the woods)
	end
	local own = from and from.model
	local near: { { m: Minion, dist: number } } = {}
	for _, m in live do
		local answers = m.def.answersShriek
		if
			answers
			and not m.ally
			and m.model ~= own
			and not m.target
			and not m.returning
			and not (m.stalk and m.stalk.target)
			and m.humanoid.Health > 0
		then
			local dist = (at - m.root.Position).Magnitude
			if dist > ANSWER_SELF and dist < d(m.def, "answerRange", ANSWER_RANGE) then
				local yes = true
				if type(answers) == "function" then
					local ok, res = pcall(answers, m.model, at)
					yes = ok and res == true
				end
				if yes then
					table.insert(near, { m = m, dist = dist })
				end
			end
		end
	end
	table.sort(near, function(a, b)
		return a.dist < b.dist
	end)
	for i = 1, math.min(ANSWER_MAX, #near) do
		goLook(near[i].m, at)
	end
end

function Minions.init(game_)
	Game = game_
	CollectionService:GetInstanceRemovedSignal(CONCEAL_TAG):Connect(function(inst)
		covers[inst] = nil
	end)
	Game.Noise.listen(function(position: Vector3, radius: number, kind: string, source: Player?)
		-- Running from something (or just away from one) isn't a call to everything else.
		if
			kind == "Sprint"
			and source
			and (Minions.isChased(source) or os.clock() - (escapedAt[source] or -99) < ESCAPE_GRACE)
		then
			return
		end
		if kind == "Shriek" then
			-- (The teacher hears it in Monster; here only the kinds that answer one.)
			answerShriek(position)
			return
		elseif kind == "Phone" then
			return
		end
		if shunAt(position) then
			return -- (Keeping clear: nothing comes to look at what's going on in there)
		end
		if source and aloft(source) then
			-- (Up in the air: their motor, their torch, a shot from up there. Nothing goes to stand
			-- under it. What they set off on the ground, a blast say, is heard as ever.)
			local sr = Game.Survivors.root(source)
			if sr and (position - sr.Position).Magnitude < ALOFT_NOISE then
				return
			end
		end
		for _, m in live do
			if
				not m.ally
				and not m.target
				and not m.returning
				and not (m.stalk and m.stalk.target)
				and (position - m.root.Position).Magnitude < radius * d(m.def, "hearing", 0.5)
				and not letsBe(m, source) -- (Let be: their noise is nothing for it to come and look at)
			then
				goLook(m, position, radius)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			local t = os.clock()
			local filter = { workspace:FindFirstChild("Minions") :: Instance }
			for _, p in Players:GetPlayers() do
				if p.Character then
					table.insert(filter, p.Character)
				end
			end
			for _, monster in Game.Monster.models() do
				table.insert(filter, monster)
			end
			rayParams.FilterDescendantsInstances = filter
			table.clear(coverNow)
			tagged = nil
			if CROWD.on and t - crowdAt > CROWD.sync then
				crowdSync() -- (a group registered since: theirs meets it as Default does)
			end
			shunSync(t)
			for _, m in table.clone(live) do
				-- (Killed or knocked flat earlier this tick, by another one's bite (Fighting back): it's
				-- a body now, out of `live`. Not stepped, or it would be walked and read "Chase" again.)
				if byModel[m.model] ~= m then
					continue
				end
				local ok, err = pcall(step, m, t)
				if not ok then
					warn("[Minions] step error:", err)
					remove(m)
				end
			end
			-- (Deferred: behind the walks a def's hold deferred this tick, Career's `steer` say.)
			if Clearance.active() and not governing then
				governing = true
				task.defer(governAll)
			end
		end
	end)
end

return Minions
