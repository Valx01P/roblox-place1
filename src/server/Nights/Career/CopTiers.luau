-- ModuleScript → Server.Nights.Career.CopTiers
-- The police's tiers, for Career/Cops (its helper, as Police and Armed are: not one of Career/init's
-- parts). 2026-12-14, the owner: "swat police all have rifles some have automatic rifles, regular
-- cops only have pistols, some might have a rifle, and then super swat police who are jacked and
-- even more armored will have miniguns and some will have flame throwers, napalm, and grenades
-- they throw at you, they dont deal any damage to each other, their weapons dont hurt each other,
-- and they may have actual combat techniques, they also can move slightly faster, flank you, and
-- have advanced techniques ... accuracy however doesnt improve among cops, as we dont want
-- players to get killed too fast".
--
-- The response climbs as the crew keeps beating it (Cops' own rule, carried on: its `killed`):
--   1  Patrol      a cruiser, two officers. Pistols; PATROL_RIFLE of them carry a rifle instead.
--   2  SWAT        once any officer has died tonight (as before: Cops' strong unit, the armored
--                  SUV of four). Every one a rifle; SWAT_AUTO of the four fire theirs in bursts.
--   3  Super SWAT  once SUPER_AFTER SWAT (or heavier) officers have died tonight. An SUV of four,
--                  bigger than anyone (SUPER_SCALE) in full plate (Police's "Super" dress) that
--                  takes a gun's own damage a round, not their life (SUPER_HP), a little faster
--                  (SUPER_PURSUE) and seeing a little further (SUPER_SIGHT). Two carry miniguns;
--                  one a flamethrower or (every other truck) a napalm launcher; one an automatic
--                  rifle and grenades. They fight as a unit (Tactics, below): the miniguns pin
--                  from the front, the other two go round the sides, and none of them stands
--                  still to do it (HEAVY_MOBILE, the elite's four as well). At most HEAVY_OUT such
--                  units are out at once; SUPER_RESERVE more SUVs than Cops' pool come with them.
--                  (The police helicopter first came with them. It comes with the elite now:
--                  Helicopter.TIER.)
--   4  Elite       once ELITE_AFTER Super SWAT (or heavier) officers have died tonight
--                  (ELITE_TIER; and, only if the helicopter still comes at tier 3, a helicopter
--                  has been shot down). With them comes the police helicopter (Career/Helicopter:
--                  its own file, switch and numbers): while it flies the police know where the
--                  wanted are. An SUV of four with the Super
--                  SWAT's weapons, in gunmetal plate lit the nitrogen's pale blue (Police's
--                  "Elite" dress). Fast, as if on the nitrogen (ELITE_PURSUE: quicker than
--                  anyone runs, not than a player who's on it themselves). Two lives:
--                  the first time one is killed he goes down ELITE_DOWN seconds, venting cold and
--                  glowing, and nothing hurts him; then he's up with ELITE_HP2 of plate. More
--                  defences: plate that takes less of a blast and of fire, a sidestep when a
--                  round lands on him, and a grenade that comes to rest near one may be thrown
--                  back (ELITE_THROWBACK; he turns to it, the pin clicks, and it comes back lit
--                  red). A unit throws smoke between itself and the one it's after, to come on
--                  unseen. It works out its places round where they're GOING, and comes in from
--                  further behind. Everything out in the night keeps clear of them: within
--                  ELITE_FEAR studs of one a creature drops whoever it was after and runs
--                  (server/Minions' Keeping clear: Minions.scare, one place an officer, wanted
--                  player or not). Their first unit brings another helicopter with it. One
--                  of the four carries the Tesla gun in place of the second minigun
--                  (Career/Tesla: its own file, switch and numbers; no lower tier has one).
--                  Its rifleman's automatic rifle may be a laser one (Career/Lasers: its own
--                  file, switch and numbers; no other tier has it).
--   5  Prism       once Prism.AFTER elite (or heavier) officers have died tonight (Career/Prism:
--                  its own file, switch and numbers). An SUV of five with the most plate of any
--                  tier and energy weapons whose shots break up and fan out (a prism laser, a
--                  plasma caster), one of them a fast melee officer with an electric lance that
--                  holds you where you stand, the Tesla gun or the napalm, and a minigun. Nobody
--                  in the unit stands to fire: each keeps going round you on a ring of his own.
--                  A unit may have a sixth officer with a rocket launcher, who stands far off
--                  and aims, and another with a plasma bomb launcher, who stands off and charges
--                  it (Career/Launchers: its own file, switches and numbers). Its minigun may be
--                  the laser one (Career/Lasers: its own file, switch and numbers).
-- 2026-12-15 (CopTiers.Squads, Career/Squads: its own file, switches and numbers; the owner's words
-- are at its top). Three things above are its to say now, each behind a switch of its own, and
-- the list above is how each reads with its switch off:
--   what tiers 3 to 5 carry (LOADOUTS_V2): tier 3 flamethrowers and napalm launchers and nothing
--     else; tier 4 a minigun, a prism laser, a plasma caster and a laser rifle, with grenades and
--     molotovs; tier 5 four a truck: the Tesla gun, a laser minigun, a rocket or a plasma bomb
--     launcher, and a lancer who has a second gun for when the lance can't reach (LANCER_SWITCH);
--   tier 4's smoke (SMOKE_SCREEN): laid where they stand, to fight from inside; tier 5 throws none;
--   how many answer a call (PAIRS): two vehicles a response; backup only once this tier's officers
--     are dead or the tier has climbed; two pairs of heavy trucks out at the most (HEAVY_OUT was
--     two trucks); and every round's chance shared when more officers are on someone than one
--     vehicle carries, so twice the officers isn't twice the rounds.
-- Escalation and reset (TIER_RESET). The response is one thing for the whole crew, not a player's
-- own: every unit called out, from the first one called to the last one gone.
--   Up       the tier is what the officers dead since the tiers last started over make it (the
--            list above); every officer killed calls backup, which comes at the tier the dead
--            have made by then. So a tier is beaten by killing its officers, and the next comes
--            while the fight's still on.
--   Evaded   nobody in the crew is on the HUD's Wanted (it ran out, or the one it was on was
--            arrested or shot down): every unit that has had EVADE_LOOK seconds at its scene
--            gives them up at once and goes home, instead of searching on. A unit still on its
--            way still comes and has its EVADE_LOOK seconds to find someone: seen again by any
--            officer before the last has left, the hunt's on again at the tier it was. When no
--            unit is called, on the road or at a scene any more and nobody's on the HUD's Wanted
--            (for RESPONSE_HOLD s) and an officer of the response went home alive, the tiers
--            start over: the dead are counted from nought, so the next call brings tier 1 (a
--            cruiser: the heavier trucks that went home stay home until the dead make their tier
--            again), the helicopter flies off, and the pool gets RESET_CARS cars more and each
--            tier's reserve is made up. Only once an officer has died: a call nobody died on
--            runs as it always did.
--   Beaten   the response ended with every officer of it dead and none coming: the dead stand,
--            and the next call comes at the tier they make.
--   Tier 5 beaten   every officer of this response's tier 5 units is dead and none is on its way
--            (at most LAST_STAND such units come in one response). Then nobody comes: the backup
--            their deaths would have called isn't sent, a car on the road turns for home, the
--            helicopter flies off, and for STAND_QUIET s no call at all is answered. The next
--            call after that (a resident's, a guard's, an alarm, shots an officer hears: any but
--            backup) is answered by tier 5, and so is every call for the rest of the night:
--            nothing starts the tiers over again, whoever gets away.
-- TIER_RESET = false: the tier only ever climbs, as before it.
-- The tier stands (2026-12-15, CopTiers.TIER_KEEPS; the owner: "i changed my mind, if you attacked
-- police, and then they killed you or you got away, the response level you last encountered
-- them, will be the same you encounter them again, so you can only raise it throughout the
-- night"). Evaded is as above (a unit that's had its look goes home) but nothing starts over: the
-- dead stay counted, so the next call is answered at the tier the last one ended at, by a truck of
-- that tier that went home if one did, and it climbs from there. The rest of what a reset did
-- still happens when a response ends with officers home: the helicopter flies off, the pool may
-- grow by RESET_CARS and each tier's reserve is made up, so there is always something of that
-- tier to send. TIER_KEEPS = false: the day before (evaded, the tiers start over at 1).
-- Quick to come (2026-12-15, CopTiers.QUICK; the owner: "if you've already aggroed police once in
-- the night, then the response time of cops coming falls to 15 sec instead of 30, and then if you
-- kill all the cops on you, the next wave of cops shouldnt take more than 15 seconds to get to
-- you, so if you wanted to run, that's your entire time frame to do so", then "all response times
-- of back up cops, should be based on how far you are to the police station, fastest being 15
-- sec, slowest being 5 sec"). Read as: 5 seconds at the station's door, 15 at the far end of
-- town, and in between by the distance (since 2026-12-18 it is 15 everywhere: QUICK.FLAT). Until an officer has been after someone tonight (anyone
-- on the HUD's Wanted, or an officer dead) a call is answered as it always was (Cops' RESPONSE:
-- a wait, then the drive at its own speed, about half a minute). From then on every car called,
-- a 911's or a guard's or backup's, is at the scene NEAR to FAR seconds after the call: a share
-- of that (WAIT) before it moves, and the drive sped up to fit the rest (Cops' legs: RAMP seconds
-- getting up to speed and coming down, never over CAP, never slower than it would have gone).
-- "Far" is the farthest house from the station in this town. QUICK.ON = false: as it always was.
-- What a tier changes is its weapons and how it fights, never its aim: every officer of every
-- tier rolls Wounds' hitChance as a patrolman (HIT: 0.30 a round at someone standing still; SWAT
-- rolled 0.36 before this), a burst's or a volley's rounds each roll a share of that (GUNS'
-- `share`: a minigun's round lands 8 times in a hundred), and once a round has landed on someone
-- no other police round can for HIT_GRACE seconds: a wound, then a moment to move, never two in
-- one burst. An officer's own sight still ends at 28 studs (16 in a dark yard, Cops' SIGHT;
-- × SUPER_SIGHT for tier 3): from further off than that nothing is fired at all.
-- Measured 2026-12-14 (career bench 30: officers stood 30 studs off a player who stands still,
-- their sight forced, rounds counted and not felt): a patrol pair lands 0.43 rounds a second; a
-- SWAT truck's four 0.76 (two rifles 0.22 each, two automatics 0.16 each); a Super SWAT truck's
-- four 0.44 to 0.55 (a minigun 0.20, the grenadier's rifle 0.15) and a grenade every ten seconds
-- or so, 17 hp off whoever is still standing there. Left to place themselves round that player
-- they land 0.39 and burn and blast 4.9 hp a second off him: nobody is meant to stand there.
-- An elite truck's four, the same bench: 0.40 to 0.49 (a minigun 0.15 to 0.2, the grenadier's
-- rifle 0.15 to 0.2): the Super SWAT's guns at the same aim.
-- No friendly fire: nothing of the police's hurts the police (officers, their cars).
--   Rounds never could: an officer's shot is a roll against the one he's shooting at, and the
--   line it's drawn along looks past every officer, car seat and body (Cops' lineClear).
--   A blast of theirs (Grenades.explode's opts.police) leaves officers standing and is no blast
--   to Cops (CopTiers.blast / ownBlast: no fallback kill, no car hurt, nobody sent to look).
--   Fire of theirs (Flame.patch's opts.police; Flame.policeStream / policeLob) burns no officer
--   and cooks no car.
-- POLICE_TIERS = false: none of it. Cops asks nothing of this file and the police are as they
-- were on 2026-12-13 (two patrolmen with pistols, then SUVs of four with rifles at Swat's aim).
--
--   CopTiers.ON                         the switch, for Cops' hooks
--   CopTiers.bind(kit)                  Cops' own helpers and state (Cops.init), by name
--   CopTiers.start() · clear()          a heist's start / end
--   CopTiers.pick(pool, strong, own, why?) -> vehicle?   the next car out (own: Cops' pickVehicle,
--                                       which it is for tiers 1 and 2; why: the call's reason);
--                                       nil: none to send, or enough out, or nobody's answering
--   CopTiers.crew(vehicle) -> { member }   its crew, outfitted for its tier (member.tier / kind /
--                                       gun, and for tier 3 his part in the unit: role, side, slot)
--   CopTiers.spec(member?, kind) -> spec   Cops' Spec for that officer (the station's get theirs here)
--   CopTiers.dress(kind, spec) -> ((Model) -> ())?   his uniform, when it's not Police.dress(kind)
--   CopTiers.arm(model, kind, spec) -> boolean   his gun on him, when it's not Cops' pistol or rifle
--   CopTiers.rest(kind, spec) -> { part, at }?   where a rifle sits put away, when not Cops' own place
--   CopTiers.recruit(officer) -> tac    his tier's own state (officer.tac)
--   CopTiers.sight(o, p, range) -> number   how far he sees `p` (Cops' sees)
--   CopTiers.armor(o, dmg, by, cause) -> number   what a hit takes off a plated officer (Cops' hurt)
--   CopTiers.shrugs(o?) -> boolean      a kill another part dealt him is a knock-down instead (plate)
--   CopTiers.revive(o, by, from, impulse?) -> boolean   his plate's gone: an elite's second life
--                                       (true: he's down a moment and not dead; Cops' hurt)
--   CopTiers.fight(o, p, root, dist, t) -> boolean   his weapon's own way of firing (a burst, a
--                                       volley, the stream, a glob, a grenade): true when it took
--                                       his tick; false: Cops' single shot
--   CopTiers.advance(o, p, root?, goal, t) -> (goal, pace)   where he heads after `p`, and how fast
--                                       (root nil: hunting, to where they were last seen)
--   CopTiers.tally(o, hit, target?) -> boolean   every round an officer fires: counted (the bench),
--                                       and whether it lands (HIT_GRACE; `dry`: counted, never felt)
--   CopTiers.fallen(officer) · lost(vehicle, n)   an officer died / n went up with their car
--   CopTiers.tier() -> number           the tier the next car out is
--   CopTiers.noCuffs(o) -> boolean      his tier never cuffs or arrests (HEAVY_NO_ARREST)
--   CopTiers.blast(pos, opts?)          a blast of the police's own, harmless to them
--   CopTiers.ownBlast(pos) -> boolean   was the blast just heard at `pos` theirs?
--   CopTiers.debug(d)                   career tier [n|0|lock|unlock] | earn <n> | tierstats [reset] |
--                                       dry [on|off] | killcop [gun] |
--                                       bench [studs|off] | ff [control] | squad | track [secs] |
--                                       throwback [n] | fear | nade [plain|plasma] [studs] |
--                                       tesla ... (Career/Tesla) | prism ... (Career/Prism) |
--                                       rocket ... | bomb ... (Career/Launchers) |
--                                       laser ... (Career/Lasers) | taser ... (Career/Taser)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)
local Police = require(script.Parent.Police)
local Armed = require(script.Parent.Armed)
local Helicopter = require(script.Parent.Helicopter)
local Tesla = require(script.Parent.Tesla)
local Prism = require(script.Parent.Prism)
local Lasers = require(script.Parent.Lasers)
local Launchers = require(script.Parent.Launchers)
local Lockdown = require(script.Parent.Lockdown) -- (the town on lockdown once tier 5 is beaten: its own file and switch)
local Badges = require(script.Parent.Badges) -- (the CleanSweep badge: told of the dead by tier, and of tier 5 beaten)

local CopTiers = {}

-- 2026-12-14: the low tiers' tasers (Career/Taser: its own file and numbers; the switch is
-- Shared.Nights.Career's POLICE_TASERS). A field, not a local: this file's top-level chunk has
-- 195 of Luau's 200. Its hooks here: recruit, fight, bind, clear, debug.
CopTiers.Taser = require(script.Parent.Taser)
-- 2026-12-15: what tiers 3 to 5 carry, tier 4's smoke, the lancers' second gun, and two vehicles a
-- response (Career/Squads: its own file, switches and numbers; the owner's words are at its top).
-- A field, as the Taser is. Its hooks here: the guns' rows, pick, crew, arm, recruit, fallen,
-- throw, fight, place, advance, the elite loop, bind, clear, start, debug.
CopTiers.Squads = require(script.Parent.Squads)

-- The switch ------------------------------------------------------------------------------------------

-- 2026-12-14: the police in tiers (the header). false: exactly as they were before it.
local POLICE_TIERS = true

-- Tunables ---------------------------------------------------------------------------------------------

-- 2026-12-14, the owner: "accuracy however doesnt improve among cops, as we dont want players to
-- get killed too fast". Wounds.hitChance's row for every officer of every tier: the patrolman's
-- (0.30 a round, ×1.3 within 15 studs, ×0.6 past 70, ×0.7 at a sprint, ×0.2 through smoke).
local HIT = "Police"
-- ...and seconds after a police round lands on someone before another can (any officer's, any
-- tier's): two rounds of one burst never both land, and four rifles can't take a plate, wound
-- and down someone inside one second.
local HIT_GRACE = 0.5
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
-- 2026-12-14, the owner: "super swat police who are jacked and even more armored will have
-- miniguns and some will have flame throwers, napalm, and grenades they throw at you ... they
-- also can move slightly faster, flank you, and have advanced techniques".
local SUPER_AFTER = 4 -- SWAT (or heavier) officers dead tonight before the Super SWAT roll out: a truck's worth
local SUPER_CREW = 4 -- officers an SUV: two miniguns, a flamethrower or a napalm launcher, a grenadier
-- Points of his plate. A round takes its gun's own Damage off it (Config.Guns: the pistol's 2,
-- the AK's 1, a minigun's pellet 0.4; double to the head), where anyone else out there dies of
-- one: six pistol rounds, twelve of the AK's.
local SUPER_HP = 12
local SUPER_SCALE = 1.18 -- × anyone else's size (Police's "Super" dress scales the whole body, plates and gun)
local SUPER_PURSUE = 16 -- "slightly faster" (SWAT's 14; a sprint is 20)
local SUPER_HUNT = 14
local SUPER_SIGHT = 1.5 -- × Cops' sight (42 studs at the most once they're after you; 23 in a dark yard)
local SUPER_RESERVE = 2 -- SUVs more than Cops' pool of five, for this tier: the night's own heavy trucks
local HEAVY_OUT = 2 -- units of tier 3 and up out at once (eight officers): the rest wait for one to fall
-- What a blast takes off a plated officer: a grenade within Grenades' kill radius, and further out
-- (it kills anyone else there, and knocks them flat further out; he's knocked flat by both).
local NADE_SHORT = 3 -- studs short of them a grenade's thrown to land (it rolls on)
local ARMOR_BLAST = 8
local ARMOR_BLAST_FAR = 3
local ARMOR_BLAST_NEAR = 8 -- studs from the blast that's "close" (Grenades' kill radius is 7)
-- 2026-12-14, the owner: "if you manage all that, the most advanced troops will essentially be
-- super soldiers on like the nitrogen, and they'll have two lives if you kill them, so they're
-- fast and have a helicopter on you, they also throw smoke bombs around you so you can see them
-- when they attack you, they're very dangerous ... the final most advanced cops have access to
-- all the same weapons as the previous ones, their main difference is how advanced they are in
-- their combat techniques and outsmarting the player, they also have more defences, as they know
-- you're going to try and attack them, if you throw a grenade at them they can throw it back,
-- any monsters in the area will run when these cops are near, because of how dangerous they are".
-- (The smoke is read as cover for their attack: "so you can't see them". Lead, 2026-12-14.)
local ELITE_TIER = true -- false: the response stops at the Super SWAT, as it did before the elite
-- (...and a helicopter shot down as well, where the helicopter comes at tier 3: Helicopter.TIER.)
local ELITE_AFTER = 4 -- Super SWAT (or heavier) officers dead tonight before the elite roll out
local ELITE_CREW = 4 -- officers an SUV, armed as the Super SWAT's four
local ELITE_HP = 14 -- points of plate (the Super SWAT's 12)
local ELITE_LIVES = 2 -- "they'll have two lives if you kill them"
local ELITE_HP2 = 10 -- ...the plate he gets up with
local ELITE_DOWN = 4 -- seconds on the ground between the two, venting (the tell); nothing hurts him till he's up
local ELITE_SCALE = 1.12 -- (leaner than the Super SWAT's 1.18: quick, not jacked)
local ELITE_PURSUE = 25 -- "on like the nitrogen": SWAT's 14 × the nitrogen's 1.8 (a sprint is 20; a player on it runs 36)
local ELITE_HUNT = 22
local ELITE_SIGHT = 1.5 -- (as the Super SWAT)
local ELITE_RESERVE = 2 -- SUVs of the tier's own, beyond Cops' pool
local ELITE_HELI = 20 -- seconds from their first unit's call to the next helicopter's (Helicopter.hurry)
-- "they also have more defences": plate that takes ELITE_BLAST of a grenade close by (the Super
-- SWAT's 8) and ELITE_BLAST_FAR further out (their 3), ELITE_FIRE of what fire takes off anyone;
-- and a round that lands on him sends him ELITE_DODGE studs to one side.
local ELITE_BLAST = 5
local ELITE_BLAST_FAR = 2
local ELITE_FIRE = 0.5
local ELITE_DODGE = 7
local ELITE_DODGE_GAP = 3 -- seconds between sidesteps, at the least
-- "if you throw a grenade at them they can throw it back".
local ELITE_THROWBACK = 0.5 -- chance, for a player's grenade that comes within ELITE_CATCH of one on his feet (one roll a grenade)
local ELITE_CATCH = 9 -- studs
local ELITE_CATCH_TIME = 0.45 -- seconds he takes over it (the tell: he turns to it, the pin clicks)
local ELITE_CATCH_FUSE = 0.9 -- seconds of fuse it must have left for him to try
local ELITE_RETURN_FUSE = 1.1 -- ...and the least it has as it leaves his hand
local ELITE_RETURN_SHARE = 0.5 -- of a player's max health at its middle (their own grenade's 0.7; a police one's 0.35)
-- "they also throw smoke bombs around you".
local ELITE_SMOKE_GAP = 22 -- seconds between a unit's cans
local ELITE_SMOKE_AT = 10 -- studs from the one they're after it lands, on the unit's side of them
local ELITE_SMOKE_FAR = 75 -- (thrown from no further off than this)
-- "any monsters in the area will run when these cops are near".
local ELITE_FEAR = 60 -- studs from an elite officer (Minions' own for someone the police are after: 70); it runs out to × 95/70 of it
local ELITE_FEAR_EVERY = 1 -- seconds between askings (one Minions.scare an officer, with where he is now)
local ELITE_FEAR_HOLD = 1.5 -- seconds an asking lasts: this long after his last (he's dead, or gone) it's over
-- Outsmarting: where they're going, not where they are; and in from further behind.
local ELITE_LEAD = 1.2 -- seconds ahead of someone on the move that his place in the unit is worked out for
local ELITE_FLANK_IN = 150 -- degrees round from the front a flanker comes in from (the Super SWAT's FLANK_IN, 115)
local ELITE_FLANK_SIDE = 110 -- ...and how far round he must be to hold (their FLANK_SIDE, 80)
-- 2026-12-14, the owner: "they can throw plasma grenades as well that are like regular grenades,
-- but twice as strong and twice the effective range". The grenadiers of the top tiers (4 and up:
-- nobody lower) throw these in place of the plain one: the same throw, fuse and roll, lit green
-- (Grenades' toss.look), and a blast with both numbers taken from the plain police grenade's own:
-- its share of a player's health (GUNS.Grenadier.nade.share) × PLASMA_DAMAGE, and every radius of
-- Grenades' blast × PLASMA_RADIUS. The police's own blast, as theirs all are: no officer or police
-- car is hurt by it. false: they throw the plain grenade, as before.
local PLASMA = true
local PLASMA_DAMAGE = 2 -- × the plain grenade's share (0.35 of a player's max health at its middle: 0.7)
local PLASMA_RADIUS = 2 -- × its radius (a player's reach of it 12 studs: 24)
-- 2026-12-14, the owner: "also cops level 3 and above dont try and arrest you, they shoot to kill"
-- and, asked what they do with someone who's down: "well they leave you downed, i just meant that
-- they dont arrest you, cops level 1 and 2 should try to arrest and cuff you if they get close
-- enough". Tier NO_ARREST_FROM and up never cuff, arrest or pull anyone out of a car (Cops' Pursue
-- asks noCuffs): whoever's on their feet, or sat in a car, they shoot at, from as close as
-- NO_ARREST_NEAR studs (Cops holds fire inside 5: that close is cuffing distance); someone who's
-- down they leave where they lie, no cuffs and no more rounds, and once nobody they came for is
-- up the unit goes back to its truck and away. Tiers 1 and 2 cuff as ever. false: every tier
-- cuffs whoever it gets close to, as before.
local HEAVY_NO_ARREST = true
local NO_ARREST_FROM = 3 -- the lowest tier that never cuffs
local NO_ARREST_NEAR = 2 -- studs: nearer than this even they don't fire (the muzzle's past them)
-- 2026-12-14, the owner: "and cops at level 3 and above have flame retardant suits so if you hit
-- them with fire attacks maybe it could mention that". Tier SUIT_FROM and up: fire (the
-- flamethrower's stream, a napalm glob, a molotov's or anything else's burning ground, the fire
-- staff's bolt) takes SUIT_SHARE of what it took off their plate before (a lick of flame was a
-- point of it, a bolt two; the elite's ELITE_FIRE gives way to this), and no officer is ever set
-- alight (none was). The first time a player's fire reaches one in a heist that player is told,
-- once, in their own inner voice (the game's thought line, not the notify bar). Tiers 1 and 2
-- burn as they did. false: fire on them as before.
local FLAME_SUITS = true
local SUIT_FROM = 3 -- the lowest tier that wears one
local SUIT_SHARE = 0.25 -- of fire's damage that gets through it
local SUIT_LINE = "Fire barely touches them. Those suits don't burn."
-- 2026-12-14, the owner: "also no cops can hurt each other or push each other over with their
-- attacks, grenade blasts, and so on". Nothing of the police's hurts, burns, holds, knocks down,
-- pushes or blinds an officer, or hurts a police car. Most of it was so already (the header's No
-- friendly fire: their blasts, their fire, the Tesla's bolts, the Prism unit's rays, bolts and
-- lance look for players only, and a police blast pushes nobody but players). What this adds:
--   their own smoke doesn't spoil their aim: Wounds cuts a round's chance to a fifth through a
--   cloud, and a cloud from an officer's can is no longer counted for an officer's round (the
--   crew's cans still blind them);
--   a police car that goes up, whoever blew it, is the police's own blast to the officers
--   standing round it and the police cars beside it, within WRECK_SPARE studs: none killed,
--   none knocked flat, no car hurt (the crew sat in it go with it, as before).
-- A player's own grenades, rounds, fire and cars do to them what they did. false: as before.
local POLICE_NO_SELF_HARM = true
local WRECK_SPARE = 14 -- studs
-- 2026-12-14, the owner: "if they're killed, then there's no more cops that spawn until you cause
-- trouble again and someone calls 911, but then once you do that, only the level 5 cops will be
-- sent after you for the rest of the night, since you're such a threat, but if you were at say
-- level 3, and then you ran away and evaded the cops, then the next time the cops are called it
-- will restart at 1, if you were being attacked by level 5 and somehow evaded them as well and
-- didnt beat them all, then you will also restart at level 1 police response". The header's
-- Escalation and reset. false: the tier only ever climbs with the night's dead, as before.
local TIER_RESET = true
-- 2026-12-15, the owner: "...the response level you last encountered them, will be the same you
-- encounter them again, so you can only raise it throughout the night". The header's "The tier
-- stands". (A field, not a local: this file is near Luau's 200 locals.) false: evaded, the tiers
-- start over, as TIER_RESET had it.
CopTiers.TIER_KEEPS = true
-- 2026-12-15, the owner: "...the response time of cops coming falls to 15 sec instead of 30 ... all
-- response times of back up cops, should be based on how far you are to the police station". The
-- header's "Quick to come". Seconds from the call to the car pulling up: NEAR at the station, FAR
-- at the far end of town. ON = false: Cops' own wait and drive, always.
CopTiers.QUICK = {
	ON = true,
	NEAR = 5,
	FAR = 15,
	-- 2026-12-18, the owner: "make it so police backup doesnt take 5 seconds, they take 15 secs".
	-- Every car called once the police have been after someone tonight (a death's backup, the
	-- two cars more, a call's car and its second) pulls up this many seconds after its call,
	-- wherever in town it is: beside the station it was NEAR's 5. (A death's backup is still
	-- called 4 seconds after the death, as it was: Cops' `died`.) nil: NEAR to FAR by the
	-- distance, as it was.
	FLAT = 15 :: number?,
	WAIT = 0.2, -- the share of it before the car moves
	RAMP = 1.2, -- seconds getting up to its speed, and coming down from it
	CAP = 320, -- studs/s it never passes (Cops' DRIVE_SPEED is 40)
	SPAN = 300, -- the least a town counts as, station to far end
	HOLD = 3, -- seconds at the most it waits for a car turning in the station's lot (Cops' LOT_HOLD is 25)...
	LEAST = 2.5, -- ...made up on the road, which is never asked to take less than this
	-- An attack answered the instant it's made (Career/CopAnswer) calls its car in the same breath
	-- as it makes them wanted, before the tick that notes "they've been after someone" comes
	-- round (respTick, five a second): that car's quick too (the owner, 2026-12-15: "why me
	-- shooting at the police station takes officers 45 seconds to arrive ... that should be an
	-- instant response"). false: that one car keeps Cops' own times, as it did.
	AT_ONCE = true,
}
local EVADE_LOOK = 30 -- seconds a unit must have had at its scene before it gives a crew nobody's seeing up
local RESPONSE_HOLD = 6 -- seconds with no unit called, on the road or at a scene before the response is over (a death's backup is called 4 s on)
local LAST_STAND = 2 -- tier 5 units in one response: every officer of them dead is tier 5 beaten
local STAND_QUIET = 20 -- seconds after that in which no call at all is answered (the calls about the fight just over)
local RESET_CARS = 2 -- cars more for the pool each time the tiers start over (a cruiser to send, when every car's been a truck)
-- A tier's first unit out, said on the game's notify bar ("The police are sending their heavy
-- unit."): off. 2026-12-14, the owner: "i dont want that text popup ... or any in general of that
-- style". Their truck, their plate and their guns say it. true: the line's back.
local TIER_ANNOUNCE = false

-- Tactics (tier 3 and up). The unit's front is the way from the one they're after to where its
-- miniguns stand (`bearing`); every place below is an angle off that, round them.
local PIN_AT = 30 -- studs off them a minigun stands to pin them (as near as he needs to see them, at the least)
local PIN_SPREAD = 16 -- degrees either side of the front, the two of them
local PIN_NEAR = 12 -- (nearer than this he backs out to PIN_AT again: a minigun wants room)
local LOB_AT = 40 -- ...and the napalm launcher, further back,
local LOB_SIDE = 42 -- degrees off the front, on his side
local LOB_NEAR = 18 -- (nearer than this he backs out: a glob can't be dropped that close)
local FLANK_WIDE = 34 -- studs off them a flanker swings out, on his way round...
local FLANK_OUT = 70 -- ...to this many degrees off the front,
local FLANK_ROUND = 55 -- (past this many, he's round: he turns in)
local FLANK_IN = 115 -- then in from this many, behind their shoulder,
local FLANK_SIDE = 80 -- (he stops once he's this far round and in reach: square on their side, at the least)
local FLANK_CLOSE = 24 -- to this far off them (the grenadier; the flamethrower closes to its reach)
local FLANK_GIVE = 8 -- (...and this much nearer than that before he backs out to it again)
local COVER = true -- a pinning officer steps behind what's near between volleys (false: he stands)
local COVER_REACH = 8 -- studs he'll go for it
local COVER_MAX = 2.6 -- seconds out of sight at the most (Cops loses them after 4)
-- Tiers 3 and 4 keep moving (HEAVY_MOBILE). 2026-12-14, the owner: "cops level 3 and above shouldnt
-- just be standing by shooting you, they should be moving around or have combat strategies as
-- they know you're hostile and they want to make it harder for themselves to get attacked by you
-- or get killed as a group and they ideally want to flank you and whatever else". (Tier 5 already
-- goes round on its rings: Career/Prism.) false: the minigun and the napalm stand at their place
-- and fire from it, a flanker stands once he's round, everyone stands for his own volley, nobody
-- minds a grenade or how near the next man is, one who's lost sight of them waits at his place,
-- and out of the truck they stand tripped beside it a moment as every officer does: the tactics
-- as they were. Nobody's aim or rate of fire is any different either way.
local HEAVY_MOBILE = true
local MOBILE_SWAY = 13 -- degrees either side of his lane a pinning officer weaves, round the one they're after
local MOBILE_SWAY_TIME = 7 -- seconds there and back
local MOBILE_DEPTH = 5 -- studs nearer and further than his place, as he does
local MOBILE_PACE = 9 -- studs a second at the most while he weaves or sweeps (a walk: he's firing)
local MOBILE_COVER = 1.8 -- seconds from leaving his weave for cover to leaving the cover (COVER_MAX, for one who stood)
local MOBILE_SWEEP = 28 -- degrees ahead of where he is that a flanker who's round keeps heading...
local MOBILE_SWEEP_TO = 160 -- ...to this many round them (their back), and back to their side
local MOBILE_SEEK = 7 -- studs off where they were last seen that one who's lost sight of them goes round it,
local MOBILE_SEEK_TIME = 3 -- for this many seconds (a flanker; Cops gives them up after 4)
local MOBILE_STUCK = 1.2 -- seconds walking at something with no ground made before he goes round it,
local MOBILE_STEP = 6 -- studs to one side
local MOBILE_SPACE = 9 -- studs two of a unit keep between them ("get killed as a group")
local MOBILE_NADE = 15 -- studs from a player's live grenade he gets to, at a run
local MOBILE_LOW = 0.35 -- of his plate left: he falls back, once...
local MOBILE_BACK = 16 -- ...this many studs further off them than he was,
local MOBILE_REST = 6 -- for this many seconds, still firing, the others still at it

-- The guns. `gun`: the model on him (Career/Armed) and, with `sound`, the crack the clients play
-- (client Career/Cops' SHOT). range / gap / jitter as Cops' own two (a pull of the trigger every
-- gap + 0..jitter s). kind:
--   "round"   one aimed round a pull: Cops' own shot.
--   "burst"   `burst` rounds a pull, `each` seconds apart, each rolling `share` × the patrolman's
--             chance (three at 0.45 land 0.4 of a hit a burst; one aimed round lands 0.3). spin:
--             seconds its motor winds up first, heard (the tell), before the first round.
--   "stream"  the flamethrower: inside `reach` it sprays `spray` seconds, the nozzle swinging
--             after them (never onto them at once), `burn` hp a second to a player in it, the
--             floor left burning `life` s (Flame.policeStream).
--   "lob"     the napalm launcher: between `near` and `far` studs a glob onto where they stand,
--             `scatter` studs off at the most, two seconds in the air (Flame.policeLob): `splash`
--             hp at the burst, a pool of `pool` studs' radius burning `life` s (Flame's own rule
--             for fire that burns players: 10 hp a second to one who stands in it).
-- nade: grenades too, one every gap + 0..jitter s from `near` to `far` studs, thrown to land
-- `scatter` studs off them at the most and go off `fuse` s after leaving the hand: `share` of a
-- player's max health at the middle (a player's own takes 0.7).
local GUNS: { [string]: any } = {
	Pistol = { kind = "round", gun = "Pistol", damage = 12, range = 95, gap = 1.05, jitter = 0.45 },
	Rifle = { kind = "round", gun = "Rifle", damage = 14, range = 130, gap = 1.2, jitter = 0.5 },
	AK = {
		kind = "burst",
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
	Minigun = {
		kind = "burst",
		gun = "Minigun",
		sound = "Minigun",
		damage = 10,
		range = 120,
		gap = 4.4, -- (0.9 winding up, 1.4 firing, about 2 before the next)
		jitter = 1.2,
		burst = 14,
		each = 0.1,
		share = 0.28,
		spin = 0.9,
	},
	Flamethrower = {
		kind = "stream",
		gun = "Flamethrower",
		damage = 0,
		range = 0, -- (no rounds: Cops' own shot never fires)
		reach = 22,
		spray = 1.6,
		gap = 3,
		jitter = 1.5,
		burn = 12,
		life = 6,
	},
	Napalm = {
		kind = "lob",
		gun = "NapalmLauncher",
		damage = 0,
		range = 0,
		near = 16,
		far = 75,
		gap = 8,
		jitter = 4,
		scatter = 4,
		splash = 10,
		pool = 6,
		life = 6,
	},
	Grenadier = {
		kind = "burst",
		gun = "Rifle",
		sound = "AK",
		damage = 14,
		range = 130,
		gap = 1.7,
		jitter = 0.6,
		burst = 3,
		each = 0.11,
		share = 0.45,
		nade = { gap = 9, jitter = 4, near = 14, far = 48, scatter = 3.5, fuse = 2.5, share = 0.35 },
	},
}

GUNS.Tesla = Tesla.GUN -- (Career/Tesla's own row: kind "arc")
for name, row in Prism.GUNS do
	GUNS[name] = row -- (Career/Prism's own: kinds "scatter", "fan", "lance")
end
for name, row in Launchers.GUNS do
	GUNS[name] = row -- (Career/Launchers' own: kind "rocket", kind "bomb")
end
Lasers.rows(GUNS) -- (Career/Lasers' own: the minigun's row and the rifleman's again, fired as light)
CopTiers.Squads.rows(GUNS) -- (Career/Squads' own: tier 3's flamethrower and launcher as it has them)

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
	{
		name = "Super SWAT",
		kind = "Super",
		crew = SUPER_CREW,
		hp = SUPER_HP,
		pursue = SUPER_PURSUE,
		hunt = SUPER_HUNT,
		downTime = 1.6,
		creeps = "Swat",
		armor = true,
		scale = SUPER_SCALE,
		sight = SUPER_SIGHT,
		reserve = SUPER_RESERVE,
	},
	{
		name = "Elite",
		kind = "Elite",
		crew = ELITE_CREW,
		hp = ELITE_HP,
		pursue = ELITE_PURSUE,
		hunt = ELITE_HUNT,
		downTime = 1.2,
		creeps = "Swat",
		armor = true,
		scale = ELITE_SCALE,
		sight = ELITE_SIGHT,
		reserve = ELITE_RESERVE,
		elite = true,
		lives = ELITE_LIVES,
	},
}
TIERS[5] = Prism.ROW -- (Career/Prism's own row)
-- The highest tier the night can reach (the Prism unit comes after the elite: with none, none).
local TOP = if not ELITE_TIER then 3 elseif Prism.ON then 5 else 4
local TIER_OF: { [string]: number } = { Patrol = 1, Station = 1, Tactical = 2, Super = 3, Elite = 4, Prism = 5 }
-- Where a rifle hangs on a patrolman (no vest under it: closer in than Cops' SLING on the tactical one).
local SLING_SHIRT =
	CFrame.fromMatrix(Vector3.new(0.48, -0.36, -0.7), Vector3.new(0, 0, -1), Vector3.new(0.643, 0.766, 0))
-- ...and a heavy weapon across a Super SWAT's front plate (at the body's scale 1: Armed scales it).
local SLING_PLATE =
	CFrame.fromMatrix(Vector3.new(0.5, -0.55, -1.12), Vector3.new(0, 0, -1), Vector3.new(0.643, 0.766, 0))

-- State ----------------------------------------------------------------------------------------------

local K: any = nil -- Cops' kit (bind)
local rng = Random.new()
local kills: { number } = { 0, 0, 0, 0, 0 } -- officers dead tonight, by tier
local forced: number? = nil -- (career tier n: the tier held there)
local reserve: { [number]: number } = {} -- a tier's own trucks still to come
local told: { [number]: boolean } = {} -- (a tier's first unit out: the crew's told once)
local specs: { [string]: any } = {}
local ownBlasts: { { pos: Vector3, t: number, r: number? } } = {}
local landedAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local suitTold: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- (FLAME_SUITS: told once a heist)
-- A unit's own state as one (the front it fights along): unit → { bearing, at }.
local squads: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
-- The bench (career tierstats): every round the police fire, by gun, and what of it landed.
local bench = {
	t0 = os.clock(),
	shots = {} :: { [string]: number },
	hits = {} :: { [string]: number },
	used = {} :: { [string]: number }, -- (the rest: sprays, the ticks of them that caught someone, globs, grenades)
	dry = false,
}
-- The response (TIER_RESET: the header's Escalation and reset).
local resp = {
	units = {} :: { [any]: boolean }, -- every unit of it: called, on the road or at a scene since it began
	idleAt = nil :: number?, -- since when none is any more
	five = {} :: { any }, -- its tier 5 vehicles
	fiveDeadAt = nil :: number?, -- since when nobody of them has been alive
	lock = false, -- tier 5 beaten tonight: tier 5 only from here
	quiet = false, -- ...and nobody sent till someone calls again
	quietAt = 0,
	base = 0, -- helicopters down when the tiers last started over
	spare = 0, -- cars the pool may still grow by (RESET_CARS a reset)
	resets = 0,
	aggro = false, -- an officer's been after someone tonight (QUICK: calls are answered fast from here)
	beaten = 0, -- times tier 5 has been beaten tonight
	dead = 0, -- officers dead tonight in all (Cops' `killed` starts over with the tiers)
	last = "nothing yet",
	lastAt = 0,
}
local eliteConn: RBXScriptConnection? = nil -- (the elite's own loop: start)
local pinned: number? = nil -- (career bench: every officer stands where it put him)
local keepAt = 0 -- (...and when it next says the one they're after is still wanted)
local warnedAt = 0

local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.IgnoreWater = true

CopTiers.ON = POLICE_TIERS

-- A call into another part (Flame, Grenades): its failure is said, once a second at the most, and
-- never thrown into an officer's tick.
local function try(what: string, fn: any, ...: any): any
	local ok, res = pcall(fn, ...)
	if ok then
		return res
	end
	if os.clock() - warnedAt > 1 then
		warnedAt = os.clock()
		warn("[CopTiers] " .. what .. ": " .. tostring(res))
	end
	return nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function used(what: string, n: number?)
	bench.used[what] = (bench.used[what] or 0) + (n or 1)
end

-- `v` (flat) turned `deg` degrees about the up axis.
local function turned(v: Vector3, deg: number): Vector3
	local a = math.rad(deg)
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(v.X * c - v.Z * s, 0, v.X * s + v.Z * c)
end

-- The degrees from flat `a` round to flat `b` (the way `turned` turns: -180..180).
local function degreesTo(a: Vector3, b: Vector3): number
	return math.deg(math.atan2(a.X * b.Z - a.Z * b.X, a.X * b.X + a.Z * b.Z))
end

-- The first solid thing from `a` toward `b` (past every body): where, or nil.
local function wall(a: Vector3, b: Vector3): Vector3?
	wallParams.FilterDescendantsInstances = K.bodies()
	local r = workspace:Raycast(a, b - a, wallParams)
	return if r then r.Position else nil
end

-- The tiers -------------------------------------------------------------------------------------------

-- The tier the next car out is: 1 till an officer's died tonight, then 2 (Cops' `killed`); 3 once
-- SUPER_AFTER of tier 2 and up have; 4 once ELITE_AFTER of tier 3 and up have (the helicopter
-- comes with tier 4, Helicopter.TIER: there's none to shoot down first. Where it comes at tier 3,
-- as it first did, one must have been shot down too; with no helicopters, HELICOPTER false, or
-- none left to send tonight, the officers alone); 5 once Prism.AFTER of tier 4 and up have.
-- TIER_RESET: the dead and the
-- helicopters down are counted since the tiers last started over, and once tier 5 has been beaten
-- it's the top one whatever they are.
local callFloor: number? = nil
local function earned(): number
	if TIER_RESET and resp.lock then
		return TOP
	end
	if Prism.ON and ELITE_TIER and (kills[4] or 0) + (kills[5] or 0) >= Prism.AFTER then
		return 5
	end
	if
		ELITE_TIER
		and (kills[3] or 0) + (kills[4] or 0) >= ELITE_AFTER
		and (not Helicopter.ON or Helicopter.TIER > 3 or Helicopter.downed() - resp.base >= 1 or Helicopter.left() == 0)
	then
		return 4
	end
	if (kills[2] or 0) + (kills[3] or 0) + (kills[4] or 0) >= SUPER_AFTER then
		return 3
	end
	return if K and K.killed() > 0 then 2 else 1
end

function CopTiers.tier(): number
	local wave = Lockdown.tier() -- (LOCKDOWN: the wave it's sending just now)
	if wave then
		return wave
	end
	if forced then
		return forced
	end
	local t = earned()
	return if callFloor and callFloor > t then callFloor else t
end

-- The least tier that answers the call being sent (Cops' WEIGHT: a shop's alarm, the bank's),
-- for as long as Cops.dispatch is picking its vehicles; nil when it's done. A `career tier`
-- hold is over it.
function CopTiers.atLeast(n: number?)
	callFloor = n
end

local function alive(v: any): number
	local n = 0
	for _, m in v.crew do
		if not m.dead then
			n += 1
		end
	end
	return n
end

-- QUICK: how long a car called to `at` has: seconds before it moves, and on the road. `home`: the
-- station (or the road in); `houses`: the town's, for how far its far end is. nil: Cops' own times
-- (nobody's been after anyone yet tonight, or it's off).
function CopTiers.quick(at: Vector3?, home: Vector3?, houses: any): { wait: number, drive: number }?
	local Q = CopTiers.QUICK
	if not Q.ON or not at or not home then
		return nil
	end
	if not resp.aggro then
		-- (AT_ONCE: wanted this instant, or an officer just dead, and respTick hasn't said so yet.)
		local hot = Q.AT_ONCE and K ~= nil and K.killed() > 0
		if Q.AT_ONCE and K ~= nil and not hot then
			for _, p in K.survivors() do
				if K.hot(p) then
					hot = true
					break
				end
			end
		end
		if not hot then
			return nil
		end
	end
	local far = Q.SPAN
	if type(houses) == "table" then
		for _, h in houses do
			local f = type(h) == "table" and h.front
			if typeof(f) == "CFrame" then
				far = math.max(far, flat(f.Position - home).Magnitude)
			end
		end
	end
	local total = Q.FLAT or (Q.NEAR + (Q.FAR - Q.NEAR) * math.clamp(flat(at - home).Magnitude / far, 0, 1))
	return { wait = total * Q.WAIT, drive = total * (1 - Q.WAIT) }
end

-- QUICK: the speed and acceleration that take a car `length` studs in `seconds` (RAMP up, RAMP
-- down), or `speed` and `accel` as they are when that's already quick enough.
function CopTiers.pace(length: number, seconds: number, speed: number, accel: number): (number, number)
	local Q = CopTiers.QUICK
	local ramp = math.min(Q.RAMP, seconds / 3)
	local v = math.min(Q.CAP, length / math.max(0.5, seconds - ramp))
	if v <= speed then
		return speed, accel
	end
	return v, math.max(accel, v / ramp)
end

-- (What last happened to the response, for career police.)
local function note(text: string)
	resp.last, resp.lastAt = text, K.now()
end

-- (One more car for the pool: a tier's own reserve, or what a reset allows.)
local function spareCar(pool: { any }): any
	local v = {
		id = #pool + 1,
		kind = nil,
		state = "Unused",
		crew = {},
		bay = nil,
		model = nil,
		trips = 0,
		searched = false,
		stolen = false,
	}
	table.insert(pool, v)
	return v
end

-- Tiers 1 and 2 with TIER_RESET: Cops' own pick, but never a truck of a heavier tier that went
-- home (once the tiers have started over the pool has those: they wait for their tier to come
-- round again), and a car more when the pool has none left to send (RESET_CARS a reset). Before
-- the first reset there's no such truck and no such car: Cops' pick as it is.
local function lightPick(pool: { any }, tier: number, strong: boolean, own: (boolean) -> any?): any?
	local held: { [any]: string } = {}
	for _, v in pool do
		if (v.state == "Parked" or v.state == "Away") and (v.tier or (if v.kind == "SUV" then 2 else 1)) > tier then
			held[v] = v.state
			v.state = "Held"
		end
	end
	local v = own(strong)
	for h, s in held do
		h.state = s
	end
	if not v and resp.spare > 0 then
		resp.spare -= 1
		v = spareCar(pool)
	end
	return v
end

-- The next car out. Tiers 1 and 2: Cops' own pick. Tier 3 and up: nothing while HEAVY_OUT such
-- units are out; else a truck of that tier that's home with crew left, else a fresh one of the
-- pool's (outfitted for the tier as it rolls out), else one of the tier's own reserve, else
-- whatever Cops would send. TIER_RESET: nothing at all while tier 5's just been beaten and
-- nobody's called again (`why`: the call's reason), and no more than LAST_STAND tier 5 units in
-- one response.
function CopTiers.pick(pool: { any }, strong: boolean, own: (boolean) -> any?, why: string?, paired: boolean?): any?
	-- (Career/Squads' PAIRS: a response is two vehicles. Which calls send one is its to say, and it
	-- comes back here, `paired`, for the car itself. false: all of it as below.)
	-- (LOCKDOWN, Career/Lockdown: on, or over, every car out is its own to send. Nobody else's call.)
	if Lockdown.on() then
		return Lockdown.pick(pool, why)
	end
	if CopTiers.Squads.PAIRS and not paired then
		return CopTiers.Squads.pick(pool, strong, own, why, CopTiers.pick)
	end
	if TIER_RESET and resp.quiet then
		-- (Nobody comes for the fight that's over. The first call that isn't its echo ends the
		-- quiet, and tier 5 answers it: tier()'s lock.)
		if why == "backup" or K.now() - resp.quietAt < STAND_QUIET then
			return nil
		end
		resp.quiet = false
		note("someone called again (" .. tostring(why) .. "): tier 5 answers, as it will every call from here")
	end
	local tier = CopTiers.tier()
	if tier < 3 then
		return if TIER_RESET then lightPick(pool, tier, strong, own) else own(strong)
	end
	local out = 0
	local home, fresh = nil, nil
	for _, v in pool do
		if v.state == "Out" and (v.tier or 1) >= 3 then
			out += 1
		elseif (v.state == "Parked" or v.state == "Away") and (v.tier or 1) >= tier and alive(v) > 0 then
			home = home or v
		elseif v.state == "Unused" then
			fresh = fresh or v
		end
	end
	-- (Career/Squads' PAIRS: two pairs of them, and a call's first truck leaves room for its second.)
	if out >= (if CopTiers.Squads.PAIRS then CopTiers.Squads.cap() else HEAVY_OUT) then
		return nil
	end
	if TIER_RESET and tier >= 5 then
		-- (The last stand: LAST_STAND units of it, not counting one that went home with crew left.)
		local standing = 0
		for _, s in resp.five do
			if not ((s.state == "Parked" or s.state == "Away") and alive(s) > 0) then
				standing += 1
			end
		end
		if standing >= LAST_STAND then
			return nil
		end
	end
	local v = home or fresh
	if not v and (reserve[tier] or 0) > 0 then
		reserve[tier] -= 1
		v = spareCar(pool)
	elseif not v and TIER_RESET and resp.lock and tier >= 5 then
		v = spareCar(pool) -- ("only the level 5 cops will be sent after you for the rest of the night": never none)
	end
	if not v then
		return own(strong)
	end
	if v.state == "Unused" then
		v.tier = tier
	end
	if TIER_RESET and tier >= 5 and not table.find(resp.five, v) then
		table.insert(resp.five, v)
	end
	if not told[tier] then
		told[tier] = true
		if TIER_ANNOUNCE then
			K.notify(
				if tier >= 4
					then "The police are sending their elite unit."
					else "The police are sending their heavy unit."
			)
		end
		if tier >= 4 then
			Helicopter.hurry(ELITE_HELI) -- (the elite come with one over them)
		end
	end
	return v
end

-- (A tier-3 crew by seat: what each carries and his part in the unit. `side`: which way round
-- them he goes, or stands off the front. Every other truck's third man has the napalm.)
local function superSeat(i: number, napalm: boolean): any
	if i == 1 then
		return { gun = "Minigun", role = "pin", slot = -PIN_SPREAD }
	elseif i == 2 then
		return { gun = "Minigun", role = "pin", slot = PIN_SPREAD }
	elseif i == 3 and napalm then
		return { gun = "Napalm", role = "lob", side = 1, slot = LOB_SIDE }
	elseif i == 3 then
		return { gun = "Flamethrower", role = "flank", side = 1 }
	end
	return { gun = "Grenadier", role = "flank", side = -1, close = FLANK_CLOSE }
end

local function gunFor(tier: number, i: number, n: number): string
	if tier == 1 then
		return if rng:NextNumber() < PATROL_RIFLE then "Rifle" else "Pistol"
	end
	-- (SWAT_AUTO of them, the first ones out of the doors: never a whole truck of one kind.)
	return if i <= math.floor(n * SWAT_AUTO + 0.5) then "AK" else "Rifle"
end

-- A vehicle's crew, outfitted for its tier (the cruiser's 1, the SUV's 2, or the tier `pick` gave
-- it): Cops' members, with each one's tier, kind (Police's looks and dress) and gun.
function CopTiers.crew(v: any): { any }
	local tier = v.tier or (if v.kind == "SUV" then 2 else 1)
	v.tier = tier
	local T = TIERS[tier] or TIERS[1]
	-- (Career/Squads' LOADOUTS_V2: tiers 3 to 5 by its own seats. nil: by this file's, below.)
	local seated = CopTiers.Squads.crew(v, tier)
	if seated then
		return seated
	end
	local looks = Police.looks(T.kind)
	local out = {}
	for i = 1, T.crew do
		local m: any = {
			look = looks[rng:NextInteger(1, #looks)],
			hp = T.hp,
			dead = false,
			tier = tier,
			kind = T.kind,
		}
		if tier >= 5 then
			local seat = Prism.seat(i, v.id or 0) -- (the Prism unit's own seats: Career/Prism)
			m.gun, m.role, m.side, m.ring = seat.gun, seat.role, seat.side, seat.ring
			m.gun = Lasers.swap(m.gun, tier) -- (its minigun may be the laser one: Career/Lasers)
		elseif tier >= 3 then
			local seat = superSeat(i, (v.id or 0) % 2 == 0)
			m.gun, m.role, m.side, m.slot, m.close = seat.gun, seat.role, seat.side, seat.slot, seat.close
			if tier >= 4 and i == 2 and Tesla.ON then
				m.gun = "Tesla" -- (the elite's second man: the Tesla gun for his minigun, from the same place)
			end
			m.gun = Lasers.swap(m.gun, tier) -- (the elite's rifle may be the laser one: Career/Lasers)
		else
			m.gun = gunFor(tier, i, T.crew)
		end
		table.insert(out, m)
	end
	if tier >= 5 then
		-- (The officers more a Prism unit may have: Career/Launchers, by chance.)
		for _, seat in Launchers.seats(v.id or 0) do
			table.insert(out, {
				look = looks[rng:NextInteger(1, #looks)],
				hp = T.hp,
				dead = false,
				tier = tier,
				kind = T.kind,
				gun = seat.gun,
				role = seat.role,
				side = seat.side,
				launcher = seat.launcher,
			})
		end
	end
	return out
end

-- Cops' Spec for an officer: his tier's body and pace, his gun's numbers, the patrolman's aim. One
-- Cops made itself (the station's posted officers) is given his gun here.
function CopTiers.spec(member: any?, kind: string): any
	local tier = (member and member.tier) or TIER_OF[kind] or 1
	local gun = member and member.gun
	if not gun then
		gun = gunFor(math.min(tier, 2), 1, 1)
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
			g = G,
			damage = G.damage,
			range = G.range,
			gap = G.gap,
			jitter = G.jitter,
			share = G.share,
			shooter = HIT,
			creeps = T.creeps,
			downTime = T.downTime,
			pursue = T.pursue,
			hunt = T.hunt,
			tier = tier,
			armor = T.armor == true,
			scale = T.scale or 1,
			sight = G.sight or T.sight or 1, -- (a gun with a sight of its own: the rocket launcher's)
			elite = T.elite == true,
			lives = T.lives or 1,
			prism = T.prism == true,
		}
		specs[key] = s
	end
	return s
end

-- His uniform, when it's not Police.dress(kind): the plated tiers', at their size.
function CopTiers.dress(kind: string, spec: any): ((Model) -> ())?
	if spec.armor then
		return Police.dress(kind, spec.scale)
	end
	return nil
end

-- His gun on him, when it's not Cops' pistol in the holster or rifle on the sling: a heavy one,
-- across the front plate. False: Cops arms him.
function CopTiers.arm(model: Model, _kind: string, spec: any): boolean
	if spec.gun == "Pistol" or (spec.gun == "Rifle" and not spec.armor) then
		return false
	end
	-- (Career/Squads' LANCER_SWITCH: a lancer's lance, and the gun he has beside it.)
	local lancer = K.officers[model]
	if lancer and lancer.tac and lancer.tac.alt and CopTiers.Squads.arm(lancer, model) then
		return true
	end
	local worn = Armed.equip(model, spec.gun, { part = "UpperTorso", at = SLING_PLATE })
	if worn and spec.g and spec.g.laser then
		Lasers.tint(model) -- (a laser gun's lit parts: Career/Lasers' colour)
	end
	return worn
end

-- Where a rifle sits put away, when it isn't where Cops puts that gun: a patrolman's, on his shirt.
function CopTiers.rest(kind: string, spec: any): { part: string, at: CFrame }?
	if spec.gun == "Rifle" and kind ~= "Tactical" then
		return { part = "UpperTorso", at = SLING_SHIRT }
	end
	return nil
end

-- An officer's own tier state (officer.tac), as he's spawned.
function CopTiers.recruit(o: any): any
	local m = o.member or {}
	local spec = o.spec
	local nade = spec.g and spec.g.nade
	local tac: any = {
		tier = spec.tier or 1,
		armor = spec.armor == true,
		role = m.role,
		side = m.side or 1,
		slot = m.slot or 0,
		close = m.close or FLANK_CLOSE,
		round = false, -- (a flanker: he's got round them, and turns in)
		nextNade = if nade then K.now() + rng:NextNumber(3, 7) else math.huge,
		elite = spec.elite == true,
		lives = if m.lives ~= nil then m.lives else (spec.lives or 1) - 1, -- (the ones to spare: his crew seat keeps count)
	}
	if spec.prism then
		Prism.recruit(tac, m) -- (his ring, and that nothing he fires stops him: tac.mobile)
	end
	if m.launcher then
		Launchers.recruit(tac, m) -- (the one who stands far off: Career/Launchers)
	end
	if HEAVY_MOBILE and tac.role and (tac.tier == 3 or tac.tier == 4) and not tac.prism and not tac.launcher then
		-- (Tiers 3 and 4 keep moving: nothing he fires stops him but the flamethrower's own spray.)
		tac.mobile, tac.heavy = true, true
		tac.phase = rng:NextNumber() -- (where in his weave he starts: no two of a unit in step)
	end
	if HEAVY_MOBILE and tac.tier >= 3 and o.humanoid then
		-- (Let out beside their truck they trip on it, and stand where they are for two or three
		-- seconds in the humanoid's FallingDown before they can walk: not these. Knocked down is
		-- Bystanders' own fall, as ever.)
		o.humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	end
	CopTiers.Taser.recruit(o, tac) -- (POLICE_TASERS: tiers 1 and 2 carry one beside the gun)
	CopTiers.Squads.recruit(o, tac) -- (LOADOUTS_V2: his seat's own: what he throws, where he stands, a lancer's gun)
	return tac
end

-- A round of his got to `target` (Cops' fire; `result`: Wounds.shot's answer). A laser's bolt adds
-- its own to it: Career/Lasers.
function CopTiers.landed(o: any, target: Player, result: any)
	Lasers.landed(o, target, result)
end

-- An officer died (Cops' died), n went up with their car (Cops' blowUp): the night's count, by tier.
function CopTiers.fallen(o: any)
	local tier = (o.spec and o.spec.tier) or 1
	kills[tier] = (kills[tier] or 0) + 1
	resp.dead += 1
	Badges.officers(tier, 1)
	CopTiers.Squads.fallen(o) -- (PAIRS: a patrolman down, and two more regular cars come while the trucks are on their way)
end

function CopTiers.lost(v: any, n: number)
	local tier = v.tier or 1
	kills[tier] = (kills[tier] or 0) + n
	resp.dead += n
	Badges.officers(tier, n)
end

-- How far he sees `p` (Cops' sees: `range` is its own, lit or dark, chase and all): his tier's
-- eyes on it.
function CopTiers.sight(o: any, _p: Player, range: number): number
	return range * (o.spec.sight or 1)
end

-- The elite's defences -----------------------------------------------------------------------------------

-- A round's landed on him: ELITE_DODGE studs to one side of the line it came down, where there's
-- floor and nothing in the way (advance takes him there before anything else).
local function sidestep(o: any, by: Player, t: number)
	local tac = o.tac
	local r = K.rootOf(by)
	if not r or t < (tac.nextDodge or 0) or pinned or Bystanders.isDown(o.model) then
		return
	end
	tac.nextDodge = t + ELITE_DODGE_GAP + rng:NextNumber(0, 1.5)
	local me = o.root.Position
	local line = flat(me - r.Position)
	if line.Magnitude < 1 then
		return
	end
	local side = turned(line.Unit, if rng:NextNumber() < 0.5 then 90 else -90)
	for _, way in { side, -side } do
		local to = K.ground(me + way * ELITE_DODGE)
		if math.abs(to.Y - (me.Y - 3 * (o.spec.scale or 1))) < 3 and wall(me, to + Vector3.new(0, 3, 0)) == nil then
			tac.dodge, tac.dodgeUntil = to, t + 0.8
			used("sidesteps")
			return
		end
	end
end

-- The tell of his second life: the nitrogen venting off him for `secs` (a hiss, cold mist, a pale
-- light that quickens), where he lies.
local function vent(o: any, secs: number)
	local torso = o.model:FindFirstChild("UpperTorso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local light = Instance.new("PointLight")
	light.Name = "SecondLife"
	light.Color = Color3.fromRGB(150, 215, 255)
	light.Range = 16
	light.Brightness = 1
	light.Shadows = false
	light.Parent = torso
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "SecondLife"
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(Color3.fromRGB(205, 235, 255))
	mist.LightEmission = 0.5
	mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 4.5) })
	mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	mist.Lifetime = NumberRange.new(0.9, 1.5)
	mist.Rate = 26
	mist.Speed = NumberRange.new(2, 5)
	mist.SpreadAngle = Vector2.new(180, 180)
	mist.Rotation = NumberRange.new(0, 360)
	mist.Parent = torso
	Net.Event:FireAllClients(
		"SfxStart",
		"secondlife" .. tostring(math.floor(os.clock() * 1000)),
		"CareerSmokeHiss",
		torso,
		{
			Volume = 0.7,
			PlaybackSpeed = 1.7,
			Looped = true,
			MaxTime = secs,
			RollOffMaxDistance = 90,
		}
	)
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < secs and light.Parent do
			local k = (os.clock() - t0) / secs
			-- (A pulse that quickens and brightens to the moment he's up.)
			light.Brightness = 1 + 5 * k * (0.5 + 0.5 * math.sin((os.clock() - t0) * (6 + 14 * k)))
			task.wait(0.08)
		end
		mist.Enabled = false
		light:Destroy()
		task.delay(2, function()
			mist:Destroy()
		end)
	end)
end

-- His plate's gone (Cops' hurt, before it calls him dead). An elite with a life to spare isn't:
-- he's down ELITE_DOWN seconds (knocked flat; nothing hurts him meanwhile: armor), venting, and
-- up again with ELITE_HP2. True when it took.
function CopTiers.revive(o: any, _by: Player?, from: Vector3, impulse: Vector3?): boolean
	local tac = o.tac
	if not tac or (tac.lives or 0) <= 0 or not o.model.Parent then
		return false
	end
	local t = K.now()
	tac.lives -= 1
	o.hp = ELITE_HP2
	if o.member then
		o.member.hp, o.member.lives = o.hp, tac.lives
	end
	tac.cover, tac.post, tac.dodge = nil, nil, nil
	used("second lives")
	local down = Bystanders.isDown(o.model)
	-- (Down already, say by the blast that did it: he's up when that knock's done; else flat for all of it.)
	tac.reviveUntil = t + (if down then math.min(ELITE_DOWN, 2) else ELITE_DOWN)
	if not down then
		local away = flat(o.root.Position - from)
		local push = impulse
			or ((if away.Magnitude > 0.5 then away.Unit else Vector3.zAxis) * 12 + Vector3.new(0, 6, 0))
		try("a second life's fall", function()
			Bystanders.setDownTime(o.model, ELITE_DOWN)
			Bystanders.bonk(o.model, from, nil, push)
			Bystanders.setDownTime(o.model, o.spec.downTime or 1.2)
		end)
	end
	vent(o, tac.reviveUntil - t)
	return true
end

-- Plate ----------------------------------------------------------------------------------------------

-- What a hit takes off a plated officer (Cops' hurt, which has `dmg` for anyone else: all he has
-- for a round or a blast close by). A round: the Damage of the gun in their hands (HeadDamage to
-- the head). A blast: ARMOR_BLAST within Grenades' kill radius, ARMOR_BLAST_FAR further out, once
-- a blast however many times it reaches him. Anything else (the bat, the axe, a car, fire): as
-- Cops had it.
function CopTiers.armor(o: any, dmg: number, by: Player?, cause: string): number
	local tac = o.tac
	local t = K.now()
	if tac.reviveUntil and t < tac.reviveUntil then
		tac.head = nil
		return 0 -- (an elite down between his two lives: nothing reaches him till he's up)
	end
	local out = dmg
	local b = K.lastBlast()
	local near = b ~= nil and t - b.t < 0.7 and (o.root.Position - b.pos).Magnitude < 20
	local blasted = cause == "Blast" or (near and (cause == "Gun" or cause == "Hit"))
	if dmg > 0 and tac.prism and Prism.field(o, by, blasted) then
		tac.head = nil
		return 0 -- (the Prism unit's field stopped it whole: Career/Prism's PRISM_FIELD)
	end
	if blasted then
		if t - (tac.blastAt or -10) < 0.7 then
			out = 0
		else
			tac.blastAt = t
			local close = b ~= nil and (o.root.Position - b.pos).Magnitude <= ARMOR_BLAST_NEAR
			if tac.elite then
				out = if close then ELITE_BLAST else ELITE_BLAST_FAR
			else
				out = if close then ARMOR_BLAST else ARMOR_BLAST_FAR
			end
		end
	elseif cause == "Gun" then
		out = 1
		local G = K.game()
		local equipped = G and G.Items and G.Items.equipped
		-- (A round from a gun that isn't in their hands, server/Gun's `mounted`: the stolen
		-- helicopter's pods, Career/Chopper. Its own numbers, whatever the pilot holds.)
		local named = tac.as or (G and G.Gun and G.Gun.mounted)
		if named or (by and typeof(equipped) == "function") then
			local ok, id = true, nil
			if not named then
				ok, id = pcall(equipped, by)
			end
			local gun = named or (if ok then Config.Guns[tostring(id)] else nil) -- (tac.as: career killcop's gun)
			if gun then
				out = if tac.head then gun.HeadDamage or gun.Damage else gun.Damage
				if not out or out <= 0 then
					out = gun.BoltDamage or gun.GlobDamage or 1 -- (the fire staff's bolt, a glob)
					tac.fire = true
				end
			end
		end
	end
	-- (FLAME_SUITS. Fire: the flamethrower in their hands, a fire weapon's bolt or glob, or
	-- server/Flame saying it's fire that's on him now, whatever they hold: its own point then.)
	local F = if FLAME_SUITS then K.flame() else nil
	local searing = F ~= nil and F.searing == true
	local fire = FLAME_SUITS and (cause == "Flame" or tac.fire == true or searing)
	tac.fire = nil
	if fire and (tac.tier or 1) >= SUIT_FROM and not blasted then
		if searing and cause ~= "Flame" then
			out = 1
		end
		out *= SUIT_SHARE
		if by and not suitTold[by] then
			suitTold[by] = true
			Net.Event:FireClient(by, "Thought", SUIT_LINE)
		end
	elseif tac.elite then
		if cause == "Flame" then
			out *= ELITE_FIRE
		elseif cause == "Gun" and out > 0 and by then
			sidestep(o, by, t)
		end
	end
	tac.head = nil
	if out < o.hp and out > 0 and t - (tac.clankAt or -10) > 0.25 then
		-- (The plate rings: he's hit, and still coming.)
		tac.clankAt = t
		Net.Event:FireAllClients("Sfx", "CareerClank", o.root.Position, {
			Volume = 0.5,
			PlaybackSpeed = 0.8 + rng:NextNumber(0, 0.25),
			RollOffMaxDistance = 90,
		})
	end
	return out
end

-- A kill some other part dealt him outright (a grenade's, the nitrogen's bat: Bystanders.kill): a
-- plated officer with plate left is knocked flat instead. What it took off him, his plate counted
-- already (armor, through Cops' onShot and onBonk).
function CopTiers.shrugs(o: any?): boolean
	return o ~= nil and o.tac ~= nil and o.tac.armor == true and o.state ~= "Dead" and o.hp > 0
end

-- HEAVY_NO_ARREST: does this officer's tier never cuff (Cops' Pursue and `interested`)?
function CopTiers.noCuffs(o: any): boolean
	return HEAVY_NO_ARREST and o.tac ~= nil and (o.tac.tier or 1) >= NO_ARREST_FROM
end

-- Fighting --------------------------------------------------------------------------------------------

-- Every round an officer fires (Cops' fire): counted, and whether it lands. One that would land
-- inside HIT_GRACE of the last police round to land on them doesn't.
function CopTiers.tally(o: any, hit: boolean, target: Player?): boolean
	local key = (o.spec and (o.spec.weapon or o.spec.gun)) or "Pistol"
	bench.shots[key] = (bench.shots[key] or 0) + 1
	if hit and target then
		local t = os.clock()
		if t - (landedAt[target] or -10) < HIT_GRACE then
			hit = false
		else
			landedAt[target] = t
		end
	end
	if hit then
		bench.hits[key] = (bench.hits[key] or 0) + 1
	end
	return hit and not bench.dry
end

local function fighting(o: any, p: Player): boolean
	return o.state == "Pursue" and o.target == p and o.model.Parent ~= nil and not Bystanders.isDown(o.model)
end

-- A burst or a volley: n rounds, `each` apart, after `lead` seconds (the aim; a motor winding up).
local function volley(o: any, p: Player, r: BasePart, w: any, t: number)
	local n, lead = w.burst, 0.3 + (w.spin or 0)
	o.nextShot = t + w.gap + rng:NextNumber(0, w.jitter)
	if not o.tac.mobile then -- (the Prism unit fires on the move: Career/Prism)
		o.holdUntil = t + lead + (n - 1) * w.each + 0.1
		K.stand(o)
	end
	K.face(o, r.Position)
	if w.spin then
		K.muzzle(o, r.Position) -- (up and aimed while it winds)
		Net.Event:FireAllClients("CareerCops", "spin", o.head or o.root, lead + (n - 1) * w.each)
	end
	task.delay(lead, function()
		for i = 1, n do
			if not fighting(o, p) then
				return
			end
			local now_ = K.rootOf(p)
			if now_ then
				K.face(o, now_.Position)
			end
			o.tac.mute = i > 1 -- (one Noise a volley: Cops' fire)
			K.fire(o, p)
			o.tac.mute = nil
			if i < n then
				task.wait(w.each)
			end
		end
	end)
end

-- The flamethrower: `spray` seconds of the stream, five ticks a second, the nozzle swinging after
-- them a part of the way each tick (it can be outrun round him), out to its reach or the first wall.
local function spray(o: any, p: Player, r: BasePart, w: any, t: number)
	o.nextShot = t + w.spray + w.gap + rng:NextNumber(0, w.jitter)
	o.holdUntil = t + 0.25 + w.spray
	K.stand(o)
	K.face(o, r.Position)
	local F = K.flame()
	if not F or typeof(F.policeStream) ~= "function" then
		return
	end
	local aim = r.Position
	K.muzzle(o, aim)
	used("sprays")
	task.delay(0.25, function()
		for i = 1, math.floor(w.spray / 0.2 + 0.5) do
			if not fighting(o, p) then
				return
			end
			local now_ = K.rootOf(p)
			if now_ then
				aim = aim:Lerp(now_.Position, 0.45)
			end
			K.face(o, aim)
			local from = K.muzzle(o, aim)
			local dir = aim - from
			dir = if dir.Magnitude > 0.5 then dir.Unit else o.root.CFrame.LookVector
			local to = from + dir * w.reach
			to = wall(from, to) or to
			-- (The floor it lands on is lit every other tick: a patch each would be a carpet of them.)
			-- (w.patch false: none at all, Career/Squads' flamethrower.)
			local opts = { burn = w.burn, life = w.life, patch = w.patch ~= false and i % 2 == 1 }
			local caught = try("the stream", F.policeStream, o.model, from, to, 0.2, opts)
			if typeof(caught) == "number" and caught > 0 then
				used("spray ticks that caught someone")
			end
			task.wait(0.2)
		end
	end)
end

-- The napalm launcher: one glob onto where they stand, a few studs off.
local function lob(o: any, _p: Player, r: BasePart, w: any, t: number)
	o.nextShot = t + w.gap + rng:NextNumber(0, w.jitter)
	if not o.tac.mobile then
		o.holdUntil = t + 0.8
		K.stand(o)
	end
	K.face(o, r.Position)
	local F = K.flame()
	if not F or typeof(F.policeLob) ~= "function" then
		return
	end
	local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, w.scatter)
	local to = K.ground(r.Position + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
	local from = K.muzzle(o, to + Vector3.new(0, 12, 0))
	used("globs")
	try("a glob", F.policeLob, o.model, from, to, { splash = w.splash, radius = w.pool, life = w.life })
end

-- A grenade, thrown to come down `scatter` studs off them at the most: up and over, a second in
-- the air, then it rolls. The pin's click and the ball itself are the tell.
local function throw(o: any, r: BasePart, nade: any, t: number)
	o.tac.nextNade = t + nade.gap + rng:NextNumber(0, nade.jitter)
	if not o.tac.mobile then
		o.holdUntil = math.max(o.holdUntil, t + 0.6)
		K.stand(o)
	end
	K.face(o, r.Position)
	local G = K.sibling("Grenades")
	if not G or typeof(G.toss) ~= "function" then
		return
	end
	local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, nade.scatter)
	local from = (o.head or o.root).Position + o.root.CFrame.LookVector * 1.4 + Vector3.new(0, 0.8, 0)
	-- (Short of them by a few studs: it rolls on.)
	local short = flat(from - r.Position)
	short = if short.Magnitude > 6 then short.Unit * NADE_SHORT else Vector3.zero
	local to = K.ground(r.Position + short + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
	-- (About a second in the air, whatever the distance: the world's own gravity.)
	local off = to - from
	local air = math.clamp(flat(off).Magnitude / 32, 0.7, 1.1)
	local vel = flat(off) / air + Vector3.new(0, (off.Y + 0.5 * workspace.Gravity * air * air) / air, 0)
	if nade.kind == "Molotov" then
		CopTiers.Squads.molotov(o, from, vel, nade) -- (Career/Squads: a bottle, and the police's own fire where it breaks)
		return
	end
	used("grenades")
	-- (Career/Squads' LOADOUTS_V2: plasma is the row's own say, tier 5's; tier 4's is the plain one.)
	local plasma = PLASMA and (if o.tac.v2 then nade.kind == "Plasma" else (o.tac.tier or 1) >= 4)
	if plasma then
		used("plasma grenades")
	end
	try("a grenade's throw", G.toss, from, vel, {
		fuse = nade.fuse,
		look = if plasma then "plasma" else nil,
		blast = function(at: Vector3)
			if plasma then
				CopTiers.blast(at, { share = nade.share * PLASMA_DAMAGE, scale = PLASMA_RADIUS, look = "plasma" })
			else
				CopTiers.blast(at, { share = nade.share })
			end
		end,
	})
end

-- His weapon's own way of firing, in Cops' Pursue with `p` in front of him at `d` studs. True
-- when it took his tick; false for a gun fired a round at a time (Cops' own shot, as ever) and
-- whenever there's nothing to fire at.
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
	-- (Career/Squads' PAIRS: with more officers on them than one vehicle carries, whatever isn't a
	-- rolled round waits that much longer between two.)
	CopTiers.Squads.pace(o, p, t)
	-- (POLICE_TASERS: tiers 1 and 2, up close to someone on foot. Out, it's the taser's tick and no
	-- round leaves his gun; nil: it has no say. Career/Taser.)
	local tased = CopTiers.Taser.fight(o, p, r, d, t)
	if tased ~= nil then
		return tased
	end
	-- (Career/Squads' LANCER_SWITCH: a lancer who can't reach them has his gun out, and it's that
	-- gun's tick from here: his spec is whichever of the two is in play.)
	if o.tac.alt then
		spec = CopTiers.Squads.lancer(o, p, r, d, t)
	end
	local w = spec.g
	if not w or w.kind == "round" then
		return false
	end
	if w.kind == "lance" then
		return Prism.lance(o, p, r, d, t) -- (the Prism unit's melee officer: his whole tick, however close)
	end
	if w.kind == "rocket" or w.kind == "bomb" then
		return Launchers.fight(o, p, r, d, t) -- (the one with the launcher: his aim is his whole tick)
	end
	if
		not K.wanted[p]
		or p:GetAttribute("CareerDowned")
		or d <= (if CopTiers.noCuffs(o) then NO_ARREST_NEAR else 5)
		or t - o.lastSeenAt >= 0.4
	then
		return false
	end
	-- (The Prism unit fires on the move: his shot's begun, and his tick goes on to where he's heading.)
	local mobile = o.tac.mobile == true
	-- (Career/Squads' LOADOUTS_V2: what he throws is his seat's, not his gun's.)
	local nade = if o.tac.v2 then o.tac.throws else w.nade
	if nade and t >= o.tac.nextNade and d >= nade.near and d <= nade.far then
		throw(o, r, nade, t)
		return not mobile
	end
	if t < o.nextShot then
		return false
	end
	if w.kind == "burst" then
		if d >= w.range then
			return false
		end
		volley(o, p, r, w, t)
	elseif w.kind == "stream" then
		if d >= w.reach then
			return false
		end
		spray(o, p, r, w, t)
	elseif w.kind == "lob" then
		if d < w.near or d > w.far then
			return false
		end
		lob(o, p, r, w, t)
	elseif w.kind == "arc" then
		if d >= w.reach then
			return false
		end
		Tesla.fire(o, p, r, t)
	elseif w.kind == "scatter" or w.kind == "fan" then
		if not Prism.fire(o, p, r, d, t) then
			return false
		end
	else
		return false
	end
	return not mobile
end

-- Tactics ---------------------------------------------------------------------------------------------
-- 2026-12-14, the owner: "they may have actual combat techniques ... flank you, and have advanced
-- techniques". A Super SWAT unit fights along a front: the line from the one they're after to
-- where its miniguns are. The two miniguns stand off (PIN_AT at the most, PIN_NEAR at the least:
-- nearer, they back out), PIN_SPREAD either side of that line, and pin: a volley, then (COVER)
-- behind whatever's within a few steps till the next. The other two go round, one each side: out
-- on their own sides (FLANK_OUT degrees off the front, as wide as FLANK_WIDE studs), then in from
-- behind the shoulder (FLANK_IN) till they're square on the side at the least (FLANK_SIDE): the
-- flamethrower right up to its reach, the grenadier to FLANK_CLOSE, throwing as he comes. A
-- napalm launcher stands further back off to one side and lobs over the rest. Everyone keeps his
-- own lane, so they come spread out, from three sides; and nobody walks up to cuff someone who's
-- still on their feet: that's for the downed. (Their truck drives to where the wanted are, as
-- every police car does: let out beside them, each goes to his place from there.)
-- HEAVY_MOBILE (tiers 3 and 4): none of that is done standing. A minigun or the napalm weaves
-- about his place (MOBILE_SWAY degrees either side of his lane, MOBILE_DEPTH studs nearer and
-- further, at a walk) and fires on the move; with cover near he still goes behind it between
-- volleys, and comes out wherever his weave has got to, not where he went in. A flanker who's
-- round keeps sweeping behind them, from their side to their back and round again. No two of a
-- unit come within MOBILE_SPACE studs of each other. One with a player's live grenade within
-- MOBILE_NADE studs runs from it. One whose plate is down to MOBILE_LOW of what it was falls
-- back MOBILE_BACK studs for MOBILE_REST seconds, once, still firing. One who's lost sight of
-- them goes in to where they were and round it (MOBILE_SEEK). Out of the truck they walk at
-- once (no two or three seconds tripped beside it, tier 5 neither), and one walking at something
-- he can't get past steps round it (MOBILE_STUCK). The flamethrower alone
-- stands, for the 1.85 s of his spray. Nobody's aim is any better for it: a round's chance is
-- Cops' own, moving or not.

-- The unit's front: the flat way from `anchor` (where the one they're after is) to its miniguns
-- (to all of it, with none), kept while it holds and looked at again every few seconds.
local function frontOf(u: any, anchor: Vector3, t: number): Vector3
	local sq = squads[u]
	if not sq then
		sq = { bearing = nil, at = -100 }
		squads[u] = sq
	end
	if not sq.bearing or t - sq.at > 6 then
		local sum, n, all, m = Vector3.zero, 0, Vector3.zero, 0
		for _, o in u.officers do
			if K.canTask(o) and o.tac then
				all += o.root.Position
				m += 1
				if o.tac.role == "pin" then
					sum += o.root.Position
					n += 1
				end
			end
		end
		local mid = if n > 0 then sum / n elseif m > 0 then all / m else nil
		local off = if mid then flat(mid - anchor) else Vector3.zero
		if off.Magnitude > 4 then
			sq.bearing, sq.at = off.Unit, t
		end
	end
	return sq.bearing or Vector3.zAxis
end

-- Somewhere within COVER_REACH of him that the one at `eye` can't see into, and that he can walk
-- straight to: the nearest of a ring of spots round him (nil: he's in the open).
local function findCover(o: any, eye: Vector3): Vector3?
	local me = o.root.Position
	local best, bestD = nil, math.huge
	for _, radius in { 4, COVER_REACH } do
		for i = 0, 7 do
			local a = i * math.pi / 4
			local spot = K.ground(me + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius))
			local chest = spot + Vector3.new(0, 3.5, 0)
			if math.abs(spot.Y - (me.Y - 3)) < 3 and wall(chest, eye) ~= nil and wall(me, chest) == nil then
				local d = (spot - me).Magnitude
				if d < bestD then
					best, bestD = spot, d
				end
			end
		end
		if best then
			break
		end
	end
	return best
end

-- HEAVY_MOBILE: `to` moved off any other of his unit who's within MOBILE_SPACE of it.
local function apart(o: any, to: Vector3): Vector3
	for _, x in o.unit.officers do
		if x ~= o and K.canTask(x) then
			local off = flat(to - x.root.Position)
			local gap = off.Magnitude
			if gap < MOBILE_SPACE then
				to += (if gap > 0.1 then off.Unit else Vector3.xAxis) * (MOBILE_SPACE - gap)
			end
		end
	end
	return to
end

-- HEAVY_MOBILE: a player's live grenade within MOBILE_NADE studs of `me` (nil: none). `tried`: only
-- one an elite has already had his chance to throw back (the elite's: they wait for that).
local function liveNade(me: Vector3, tried: boolean): Vector3?
	local G = K.sibling("Grenades")
	if not G or typeof(G.thrown) ~= "function" then
		return nil
	end
	for ball in G.thrown() do
		local id = ball:GetAttribute("Thrower")
		if
			ball:GetAttribute("Kind") == "Grenade"
			and id ~= 0
			and id ~= nil
			and (not tried or ball:GetAttribute("Tried"))
			and math.abs(ball.Position.Y - me.Y) < 8
			and flat(ball.Position - me).Magnitude < MOBILE_NADE
		then
			return ball.Position
		end
	end
	return nil
end

-- HEAVY_MOBILE: a pinning officer's place this moment (the minigun, the napalm), `R` studs off
-- them on his lane: either side of it and nearer and further, evenly, there and back.
local function weave(o: any, r: BasePart, goal: Vector3, front: Vector3, R: number, t: number): (Vector3, number)
	local tac = o.tac
	-- (Between volleys, behind whatever's near, as ever; out again to wherever his weave has got to.)
	if COVER and tac.role == "pin" and not tac.cover and o.nextShot - t > 1.4 and t >= (tac.coverAt or 0) then
		tac.coverAt = t + 2
		local head = r.Parent and r.Parent:FindFirstChild("Head")
		local spot = findCover(o, if head and head:IsA("BasePart") then head.Position else r.Position)
		if spot then
			tac.cover, tac.post = spot, nil
			tac.coverUntil = math.min(o.nextShot - 0.9, t + MOBILE_COVER)
			return spot, o.spec.pursue
		end
	end
	local side = math.abs(((t / MOBILE_SWAY_TIME + tac.phase) % 1) * 4 - 2) - 1 -- (-1 to 1 and back)
	local depth = math.abs(((t / (MOBILE_SWAY_TIME * 0.6) + tac.phase) % 1) * 4 - 2) - 1
	local to = goal + turned(front, tac.slot + side * MOBILE_SWAY) * (R + depth * MOBILE_DEPTH)
	return K.ground(apart(o, to)), math.min(o.spec.pursue, MOBILE_PACE)
end

-- HEAVY_MOBILE: a flanker who's round them (`round` degrees, `least` the nearest the front he
-- holds): on round behind them to MOBILE_SWEEP_TO, and back, `close` studs off.
local function sweep(
	o: any,
	goal: Vector3,
	front: Vector3,
	close: number,
	round: number,
	least: number
): (Vector3, number)
	local tac = o.tac
	if round > MOBILE_SWEEP_TO then
		tac.sweep = -1
	elseif not tac.sweep or round < least + 8 then
		tac.sweep = 1
	end
	local at = math.clamp(round + tac.sweep * MOBILE_SWEEP, least, 178)
	local to = goal + turned(front, tac.side * at) * close
	return K.ground(apart(o, to)), math.min(o.spec.pursue, MOBILE_PACE)
end

-- HEAVY_MOBILE: he's after them and they're out of his sight (`off`: from where they were last
-- seen to him, `d` studs): in to that spot and round it, MOBILE_SEEK studs off, not stood at his
-- place till Cops gives them up.
local function seek(o: any, goal: Vector3, off: Vector3, d: number): Vector3
	if d > MOBILE_SEEK + 2 then
		return goal
	end
	local tac = o.tac
	local way = if tac.role == "flank" then tac.side elseif tac.slot < 0 then -1 else 1
	return K.ground(goal + turned(if d > 0.5 then off.Unit else Vector3.zAxis, way * 50) * MOBILE_SEEK)
end

-- Standing where he is, facing them; a pinning officer between volleys goes behind something.
local function hold(o: any, r: BasePart?, t: number): (Vector3, number)
	local tac = o.tac
	local me = o.root.Position
	if COVER and r and tac.role == "pin" and not tac.cover and o.nextShot - t > 1.4 and t >= (tac.coverAt or 0) then
		tac.coverAt = t + 2
		local head = r.Parent and r.Parent:FindFirstChild("Head")
		local spot = findCover(o, if head and head:IsA("BasePart") then head.Position else r.Position)
		if spot then
			tac.cover, tac.post = spot, me
			tac.coverUntil = math.min(o.nextShot - 0.9, t + COVER_MAX)
		end
	end
	if r then
		K.face(o, r.Position)
	end
	return me, 0
end

-- HEAVY_MOBILE: on his way to `to` and walking at something he can't get past (a fence or a car
-- his way looked clear over, the corner of a wall): MOBILE_STUCK seconds with no ground made, and
-- it's MOBILE_STEP studs to one side first, the other side the next time.
local function unstick(o: any, to: Vector3, pace: number, t: number): (Vector3, number)
	local tac = o.tac
	local me = o.root.Position
	if t - (tac.walkedAt or 0) > 0.35 or pace <= 0 or flat(to - me).Magnitude < 3 then
		tac.stuckPos = nil -- (he's where he's going, or his own shot held him: not stuck)
	elseif not tac.stuckPos or flat(me - tac.stuckPos).Magnitude > 1.5 then
		tac.stuckPos, tac.stuckAt = me, t
	elseif t - tac.stuckAt > MOBILE_STUCK then
		tac.stuckPos = nil
		tac.way = -(tac.way or 1)
		local ahead = flat(to - me).Unit
		for _, deg in { 90 * tac.way, -90 * tac.way, 180 } do
			local step = K.ground(me + turned(ahead, deg) * MOBILE_STEP)
			if wall(me, step + Vector3.new(0, 3, 0)) == nil then
				tac.detour, tac.detourUntil = step, t + 1
				used("officers who stepped round something")
				break
			end
		end
	end
	tac.walkedAt = t
	if tac.detour then
		if t < tac.detourUntil and flat(tac.detour - me).Magnitude > 1 then
			return tac.detour, o.spec.pursue
		end
		tac.detour = nil
	end
	return to, pace
end

-- His place this moment and how fast he goes to it (CopTiers.advance, below).
local function place(o: any, p: Player, r: BasePart?, goal: Vector3, t: number): (Vector3, number)
	if pinned then
		return o.root.Position, 0 -- (the bench: nowhere)
	end
	local tac, spec = o.tac, o.spec
	local pace = if r then (tac.pursue or spec.pursue) else spec.hunt -- (tac.pursue: his seat's own pace, Career/Squads)
	local me = o.root.Position
	if tac.dodge then
		-- (An elite's sidestep, sidestep above: there first.)
		if t < tac.dodgeUntil and flat(tac.dodge - me).Magnitude > 1 then
			return tac.dodge, spec.pursue
		end
		tac.dodge = nil
	end
	if not tac.role or not K.wanted[p] or p:GetAttribute("CareerDowned") then
		return goal, pace
	end
	if tac.launcher then
		return Launchers.advance(o, p, r, goal, t) -- (far off, and standing: Career/Launchers)
	end
	if tac.prism then
		return Prism.advance(o, p, r, goal, t) -- (the Prism unit: round them, each on his own ring)
	end
	local heavy = tac.heavy == true
	if heavy then
		-- (A player's live grenade beside him: away from it at a run. One who's about to throw it
		-- back, the elite's, stays for that.)
		local nade = if t >= (tac.busyUntil or 0) then liveNade(me, tac.elite) else nil
		if nade then
			local away = flat(me - nade)
			away = if away.Magnitude > 0.5 then away.Unit else flat(o.root.CFrame.LookVector) * -1
			used("officers who ran from a grenade (ticks)")
			return K.ground(me + away * 10), spec.pursue
		end
		-- (His plate's nearly gone: back, once, the others still at it.)
		if not tac.fellBack and o.hp <= spec.hp * MOBILE_LOW then
			tac.fellBack = true
			tac.backUntil = t + MOBILE_REST
			tac.backTo = math.min(flat(me - goal).Magnitude + MOBILE_BACK, LOB_AT + MOBILE_BACK)
			used("officers who fell back")
		end
	end
	if tac.elite then
		-- (Outsmarting: his place is worked out round where they're going. In sight, ELITE_LEAD
		-- seconds on at the speed they're making; lost, on from where they were last seen the way
		-- they were heading, unless the helicopter's saying where they are.)
		if r then
			tac.vel = flat(r.AssemblyLinearVelocity)
			if tac.vel.Magnitude > 8 then
				goal += tac.vel * ELITE_LEAD
			end
		elseif tac.vel and tac.vel.Magnitude > 8 and not Helicopter.up() then
			goal += tac.vel * math.clamp(t - o.lastSeenAt, 0, 3)
		end
	end
	-- (Behind cover between volleys, then back out to where he fired from.)
	if tac.cover then
		if t < tac.coverUntil and r then
			if flat(tac.cover - me).Magnitude < 1.2 then
				return me, 0
			end
			return tac.cover, pace
		end
		tac.cover = nil
	end
	if tac.post then
		if r and flat(tac.post - me).Magnitude > 1.5 and t - o.lastSeenAt > 0.3 and t < (tac.coverUntil or 0) + 3 then
			return tac.post, pace
		end
		tac.post = nil
	end
	if o.noPath then
		return goal, pace -- (no way found to his place: straight at them, as anyone)
	end
	local front = frontOf(o.unit, goal, t)
	local off = flat(me - goal)
	local d = off.Magnitude
	local seen = r ~= nil and t - o.lastSeenAt < 1
	if heavy and tac.backUntil then
		if t < tac.backUntil and r then
			-- (Fallen back: out the way he already is from them, weaving as he goes.)
			local side = math.abs(((t / MOBILE_SWAY_TIME + tac.phase) % 1) * 4 - 2) - 1
			local out = if d > 1 then off.Unit else front
			return K.ground(apart(o, goal + turned(out, side * MOBILE_SWAY) * tac.backTo)), pace
		end
		tac.backUntil = nil
	end
	if tac.role == "pin" or tac.role == "lob" then
		-- (tac.standoff: his seat's own distance, Career/Squads: a flamethrower's, the launcher's.)
		local R = tac.standoff or (if tac.role == "pin" then PIN_AT else LOB_AT)
		if d > R + 6 or (r and d < (if tac.role == "pin" then PIN_NEAR else LOB_NEAR)) then
			-- (Up his own lane; and back out along it when they're on top of him, or his truck
			-- let him out beside them.)
			return K.ground(goal + turned(front, tac.slot) * R), pace
		elseif seen and heavy and r then
			return weave(o, r, goal, front, R, t) -- (he has them: about his place, never still)
		elseif seen then
			return hold(o, r, t) -- (he has them: no nearer than he needs to be)
		end
		if heavy and r then
			return seek(o, goal, off, d), pace -- (...and round where they were, when he's there)
		end
		return goal, pace -- (close, and they're out of sight: in till he has them)
	end
	-- A flanker: out on his side (as wide as he is, up to FLANK_WIDE), then in from behind their
	-- shoulder to his own reach, and no nearer.
	local side = tac.side
	local round = degreesTo(front, off) * side -- (degrees round them he is, on his own side)
	if not tac.round and d < FLANK_WIDE + 16 and round > FLANK_ROUND then
		tac.round = true
	end
	local w = spec.g
	local close = if w and w.kind == "stream" then w.reach - 5 else tac.close
	if not tac.round then
		return K.ground(goal + turned(front, side * FLANK_OUT) * math.clamp(d, close, FLANK_WIDE)), pace
	end
	-- (The elite come in from further behind, and hold only once they're there.)
	local inFrom = if tac.elite then ELITE_FLANK_IN else FLANK_IN
	local least = if tac.elite then ELITE_FLANK_SIDE else FLANK_SIDE
	if seen and d <= close + 3 and d >= close - FLANK_GIVE and round > least then
		if heavy then
			return sweep(o, goal, front, close, round, least) -- (...and on round behind them, and back)
		end
		return hold(o, r, t) -- (at their side or behind it, in reach)
	elseif d < FLANK_WIDE + 20 and (r or d > close + 3) then
		local to = K.ground(goal + turned(front, side * inFrom) * close)
		if heavy and r and not seen then
			-- (At his place, and they're out of his sight: in to where they were, till he has them.)
			if t >= (tac.seekUntil or 0) and flat(to - me).Magnitude < 3 then
				tac.seekUntil = t + MOBILE_SEEK_TIME
			end
			if t < (tac.seekUntil or 0) then
				return seek(o, goal, off, d), pace
			end
		end
		return to, pace
	end
	return goal, pace
end

-- Where he heads after `p` and how fast. Tiers 1 and 2: Cops' own goal at his tier's pace. Tier 3
-- and up, after someone wanted and on their feet: his place in the unit (Tactics). `r` nil: he's
-- hunting, to where they were last seen (`goal`).
function CopTiers.advance(o: any, p: Player, r: BasePart?, goal: Vector3, t: number): (Vector3, number)
	local to, pace = place(o, p, r, goal, t)
	if r and not pinned then
		to = CopTiers.Squads.spread(o, to) -- (PAIRS: clear of the other truck's officers, as `apart` is of his own's)
	end
	if o.tac.heavy and r and not pinned then
		return unstick(o, to, pace, t) -- (HEAVY_MOBILE: never left walking at a wall)
	end
	return to, pace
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
		elseif (b.pos - pos).Magnitude < (b.r or 1) then
			return true
		end
	end
	return false
end

-- POLICE_NO_SELF_HARM: is an officer's own smoke no hindrance to an officer's aim (Cops' fire)?
function CopTiers.ownSmoke(): boolean
	return POLICE_NO_SELF_HARM
end

-- POLICE_NO_SELF_HARM: a police car's about to go up at `pos` (Cops' blowUp). Its blast, in the
-- next half second and within WRECK_SPARE of there, is the police's own: no officer on foot
-- killed or knocked down by it (Grenades.spareOfficers), and no blast to Cops (ownBlast: no
-- fallback kill, no police car hurt, nobody sent to look).
function CopTiers.wreck(pos: Vector3)
	if not POLICE_NO_SELF_HARM then
		return
	end
	table.insert(ownBlasts, { pos = pos, t = os.clock() - 1.5, r = WRECK_SPARE }) -- (half a second of it: ownBlast forgets at 2)
	local G = K and K.sibling("Grenades")
	if G and typeof(G.spareOfficers) == "function" then
		G.spareOfficers(pos, WRECK_SPARE)
	end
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
	try("a police blast", G.explode, pos, nil, o)
	if o.look == "plasma" then
		-- (A plasma grenade's: the same blast, and its own green burst over it. Client Career/Energy.)
		Net.Event:FireAllClients("CareerEnergy", "plasma", pos, (G.PlayerRadius or 12) * (o.scale or 1))
	end
end

-- The elite's own loop ------------------------------------------------------------------------------------
-- Five times a second while any elite officer is on his feet (nothing otherwise): a grenade to
-- throw back, a can of smoke to put between them and the one they're after, and (once a second)
-- the creatures near them sent running.

-- A throw from `from` that comes down on `to`, `air` seconds on (the world's own gravity).
local function arc(from: Vector3, to: Vector3, air: number): Vector3
	local off = to - from
	return flat(off) / air + Vector3.new(0, (off.Y + 0.5 * workspace.Gravity * air * air) / air, 0)
end

local function hand(o: any): Vector3
	return (o.head or o.root).Position + o.root.CFrame.LookVector * 1.4 + Vector3.new(0, 0.8, 0)
end

-- "if you throw a grenade at them they can throw it back": he turns to it and the pin clicks (the
-- tell, ELITE_CATCH_TIME), then it's in the air again, lit red, at whoever threw it: the police's
-- own blast from here on (no officer's hurt by it), ELITE_RETURN_SHARE to a player.
local function throwBack(o: any, ball: BasePart, G: any, t: number)
	local id = ball:GetAttribute("Thrower")
	local thrower = if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
	o.tac.busyUntil = t + ELITE_CATCH_TIME + 0.6
	o.holdUntil = math.max(o.holdUntil, t + ELITE_CATCH_TIME + 0.3)
	K.stand(o)
	K.face(o, ball.Position)
	Net.Event:FireAllClients(
		"Sfx",
		"CareerPin",
		o.root.Position,
		{ Volume = 0.9, PlaybackSpeed = 0.8, RollOffMaxDistance = 80 }
	)
	task.delay(ELITE_CATCH_TIME, function()
		if not ball.Parent or not K.canTask(o) or Bystanders.isDown(o.model) then
			return -- (it went off, or he was put down first)
		end
		local left = (tonumber(ball:GetAttribute("Blows")) or 0) - os.clock()
		if left < 0.15 or (ball.Position - o.root.Position).Magnitude > ELITE_CATCH + 4 then
			return -- (too late, or it's rolled out of his reach)
		end
		ball:Destroy() -- (its own fuse goes with it: Grenades' loop)
		local r = thrower and K.rootOf(thrower)
		local from = hand(o)
		local to = if r then r.Position - Vector3.new(0, 2, 0) else from + o.root.CFrame.LookVector * 30
		K.face(o, to)
		local air = math.clamp(flat(to - from).Magnitude / 40, 0.5, 0.9)
		used("grenades thrown back")
		local back = try("a grenade thrown back", G.toss, from, arc(from, to, air), {
			fuse = math.max(left, ELITE_RETURN_FUSE),
			blast = function(at: Vector3)
				CopTiers.blast(at, { share = ELITE_RETURN_SHARE })
			end,
		})
		if typeof(back) == "Instance" then
			back:SetAttribute("Returned", true)
			local glow = Instance.new("PointLight")
			glow.Color = Color3.fromRGB(255, 70, 40)
			glow.Range = 9
			glow.Brightness = 3
			glow.Parent = back
		end
	end)
end

-- Every player's grenade in the air or rolling, once each: in an elite's reach with fuse to spare,
-- ELITE_THROWBACK that he throws it back.
local function catch(list: { any }, t: number)
	local G = K.sibling("Grenades")
	if not G or typeof(G.thrown) ~= "function" or typeof(G.toss) ~= "function" then
		return
	end
	for ball in G.thrown() do
		local id = ball:GetAttribute("Thrower")
		if
			ball:GetAttribute("Kind") ~= "Grenade"
			or id == 0
			or id == nil
			or ball:GetAttribute("Tried")
			or (tonumber(ball:GetAttribute("Blows")) or 0) - os.clock() < ELITE_CATCH_FUSE
		then
			continue
		end
		for _, o in list do
			if t >= (o.tac.busyUntil or 0) and (ball.Position - o.root.Position).Magnitude < ELITE_CATCH then
				ball:SetAttribute("Tried", true)
				used("grenades in an elite's reach")
				if rng:NextNumber() < ELITE_THROWBACK then
					throwBack(o, ball, G, t)
				end
				break
			end
		end
	end
end

-- "they also throw smoke bombs around you": a unit after someone on their feet puts a can
-- ELITE_SMOKE_AT studs from them, on its own side of them (its grenadier, or whoever's nearest):
-- the cloud stands between, and they come on through it and round it. One every ELITE_SMOKE_GAP.
local function smoke(list: { any }, t: number)
	local G = K.sibling("Grenades")
	if not G or typeof(G.toss) ~= "function" then
		return
	end
	local done: { [any]: boolean } = {}
	for _, o in list do
		local u = o.unit
		local sq = squads[u]
		if done[u] or not sq or t < (sq.smokeAt or 0) then
			continue
		end
		local p = o.target
		local r = p and K.wanted[p] and not p:GetAttribute("CareerDowned") and K.rootOf(p)
		if not r or (o.state ~= "Pursue" and o.state ~= "Hunt") then
			continue
		end
		-- (Its thrower: the one whose part it is, if he can; else this one.)
		local thrower = o
		for _, other in list do
			if other.unit == u and other.tac.role == "flank" and other.tac.side < 0 and other.target == p then
				thrower = other
			end
		end
		local d = flat(thrower.root.Position - r.Position).Magnitude
		if d < ELITE_SMOKE_AT + 6 or d > ELITE_SMOKE_FAR or t < thrower.holdUntil then
			continue
		end
		done[u] = true
		if typeof(G.inSmoke) == "function" and G.inSmoke(r.Position) then
			sq.smokeAt = t + 4 -- (they're in one still)
			continue
		end
		sq.smokeAt = t + ELITE_SMOKE_GAP + rng:NextNumber(0, 6)
		local front = frontOf(u, r.Position, t)
		local to = K.ground(r.Position + front * ELITE_SMOKE_AT)
		local from = hand(thrower)
		if not thrower.tac.mobile then
			thrower.holdUntil = math.max(thrower.holdUntil, t + 0.5)
			K.stand(thrower)
		end
		K.face(thrower, to)
		used("smoke cans")
		try("a smoke can's throw", G.toss, from, arc(from, to, math.clamp(d / 32, 0.7, 1.2)), { kind = "SmokeBomb" })
	end
end

-- "any monsters in the area will run when these cops are near": the engine's own Keeping clear
-- (server/Minions, 2026-12-14: what someone the police are after has round them by Creatures'
-- MONSTERS_SHUN_POLICE). Every elite officer out of his truck is one more place of the night's
-- that everything keeps clear of, wanted player or not: within ELITE_FEAR of him a creature drops
-- whoever it was after and runs. Asked again every ELITE_FEAR_EVERY with where he is now; ask no
-- more (he's dead, back in the truck, the heist's over) and it lapses ELITE_FEAR_HOLD on. One
-- who's down for his second life still counts: he's still there. Returns how many it asked for.
local function scare(): number
	local G = K.game()
	local M = G and G.Minions
	if not (M and typeof(M.scare) == "function") then
		return 0
	end
	local asked = 0
	for _, o in K.officers do
		if o.tac and o.tac.elite and K.canTask(o) and not o.post then
			M.scare(o.model, o.root.Position, ELITE_FEAR, ELITE_FEAR_HOLD)
			asked += 1
		end
	end
	return asked
end

local function elites(): { any }
	local list = {}
	for _, o in K.officers do
		if o.tac and o.tac.elite and K.canTask(o) and not o.post and not Bystanders.isDown(o.model) then
			table.insert(list, o)
		end
	end
	return list
end

local scareAt = 0
local function eliteTick()
	local t = K.now()
	if t >= scareAt then
		scareAt = t + ELITE_FEAR_EVERY
		scare()
	end
	local list = elites()
	if #list == 0 then
		return
	end
	catch(list, t)
	if not pinned then
		-- (Career/Squads' SMOKE_SCREEN: tier 4 lays its cans where it stands and fights from inside
		-- them, and tier 5 throws none. false: a can a unit between them and you, as below.)
		if CopTiers.Squads.SMOKE_SCREEN then
			CopTiers.Squads.smoke(list, t)
		else
			smoke(list, t)
		end
	end
	Prism.tick(list, t)
end

-- The response (TIER_RESET) ------------------------------------------------------------------------------

-- The tiers start over (the header's Evaded). TIER_KEEPS: they don't, the dead stand and the next
-- call's answered at the tier this response ended at; the rest (a car more for the pool, the
-- reserves made up, the helicopter home, each tier's first truck told of again) as ever.
local function startOver(why: string)
	if not CopTiers.TIER_KEEPS then
		for i in kills do
			kills[i] = 0
		end
		K.setKilled(0) -- (Cops' own count: its next car's a cruiser again)
		forced = nil -- (a career tier hold goes with it)
		resp.base = Helicopter.downed()
		resp.resets += 1
	end
	resp.spare = RESET_CARS
	table.clear(told)
	for i, T in TIERS do
		reserve[i] = math.max(reserve[i] or 0, T.reserve or 0)
	end
	Helicopter.dismiss()
	note(why)
end

-- Is anyone in the crew on the HUD's Wanted?
local function hunted(): boolean
	for _, p in K.survivors() do
		if K.hot(p) then
			return true
		end
	end
	return false
end

-- Five times a second (start's loop): the response's units, whether its tier 5 units are beaten,
-- whether those at a scene should give a lost crew up, and whether it's over.
local function respTick()
	local t = K.now()
	local active = 0
	if not resp.aggro and (K.killed() > 0 or hunted()) then
		resp.aggro = true -- (QUICK: from here a call's car is quick to come)
		note("the police have been after someone tonight: calls are answered in seconds from here")
	end
	for _, u in K.units do
		if not u.station and (u.state == "Wait" or u.state == "Drive" or u.state == "Scene") then
			active += 1
			resp.units[u] = true
		end
	end
	-- Tier 5 beaten: every officer of its units dead, and no other of them coming.
	if #resp.five > 0 then
		local living = 0
		for _, v in resp.five do
			living += alive(v)
		end
		if living > 0 then
			resp.fiveDeadAt = nil
		else
			resp.fiveDeadAt = resp.fiveDeadAt or t
			if #resp.five >= LAST_STAND or t - (resp.fiveDeadAt :: number) >= RESPONSE_HOLD then
				local n = #resp.five
				resp.lock, resp.quiet, resp.quietAt = true, true, t
				resp.beaten += 1
				Badges.fiveBeaten()
				table.clear(resp.five)
				resp.fiveDeadAt = nil
				for _, u in K.units do
					if not u.station and (u.state == "Wait" or u.state == "Drive") then
						K.standDown(u) -- ("there's no more cops that spawn": the ones on the road turn back)
					end
				end
				Helicopter.dismiss()
				note(
					string.format(
						"tier 5 beaten (%d unit%s of it, every officer dead): nobody's sent",
						n,
						if n == 1 then "" else "s"
					)
				)
				Lockdown.begin("tier 5 beaten") -- (LOCKDOWN: the roads, the waves, the air. Career/Lockdown.)
			end
		end
	end
	-- (Something to start over: an officer's died since the last time, or a debug hold above 1.)
	local climbed = K.killed() > 0 or (forced or 1) > 1
	-- Evaded: nobody's on the HUD's Wanted, so a unit that's had its look goes home now.
	if climbed and not resp.lock and not hunted() then
		for _, u in K.units do
			if not u.station and u.state == "Scene" and t - u.arrivedAt >= EVADE_LOOK then
				for _, o in u.officers do
					if o.state ~= "Dead" and o.state ~= "In" and o.state ~= "Return" then
						K.wrapUp(u)
						break
					end
				end
			end
		end
	end
	-- Over: none of it called, on the road or at a scene, nobody on the HUD's Wanted, and no
	-- helicopter over anyone.
	if active > 0 or Helicopter.hunting() or hunted() then
		resp.idleAt = nil
		return
	end
	if next(resp.units) == nil then
		return -- (none on)
	end
	resp.idleAt = resp.idleAt or t
	if t - (resp.idleAt :: number) < RESPONSE_HOLD then
		return
	end
	local home, n = 0, 0
	for u in resp.units do
		n += 1
		if u.vehicle then
			home += alive(u.vehicle)
		end
	end
	table.clear(resp.units)
	table.clear(resp.five)
	resp.idleAt, resp.fiveDeadAt = nil, nil
	if resp.lock then
		note(
			string.format(
				"a response of %d units over, %d officers home: locked to tier 5, nothing starts over",
				n,
				home
			)
		)
	elseif home > 0 and climbed then
		startOver(
			string.format(
				"evaded: the last of %d units left, %d officers home alive: %s",
				n,
				home,
				if CopTiers.TIER_KEEPS
					then "the tier stands at " .. tostring(CopTiers.tier())
					else "the tiers start over"
			)
		)
	elseif home > 0 then
		note(
			string.format(
				"a response of %d units over, %d officers home: nobody had died, nothing to start over",
				n,
				home
			)
		)
	else
		note(string.format("a response of %d units beaten, every officer of it dead: the dead stand", n))
	end
end

-- The tier now and why, the lock, the response and what last happened to it (career police / tier).
local function tierText(): string
	local tier = CopTiers.tier()
	local since = if resp.resets > 0 then " since the tiers started over" else " tonight"
	local why
	if forced then
		why = "held there by career tier"
	elseif TIER_RESET and resp.lock then
		why = "tier 5 was beaten tonight"
	elseif tier >= 5 then
		why = string.format("%d of tier 4 and up dead%s", (kills[4] or 0) + (kills[5] or 0), since)
	elseif tier == 4 then
		why = string.format(
			"%d of tier 3 and up dead%s%s",
			(kills[3] or 0) + (kills[4] or 0),
			since,
			if Helicopter.ON and Helicopter.TIER <= 3 then ", and a helicopter down" else ""
		)
	elseif tier == 3 then
		why = string.format("%d of tier 2 and up dead%s", (kills[2] or 0) + (kills[3] or 0) + (kills[4] or 0), since)
	elseif tier == 2 then
		why = string.format("%d dead%s", K.killed(), since)
	else
		why = "nobody dead" .. since
	end
	local n = 0
	for _ in resp.units do
		n += 1
	end
	local five = ""
	if #resp.five > 0 then
		local living = 0
		for _, v in resp.five do
			living += alive(v)
		end
		five = string.format(", %d of them tier 5 with %d officers left", #resp.five, living)
	end
	return string.format(
		"tier %d (%s): %s · %s · response %s · started over %d times tonight, tier 5 beaten %d times · officers dead tonight %d"
			.. " · last: %s%s",
		tier,
		(TIERS[tier] or TIERS[1]).name,
		why,
		if not TIER_RESET
			then "TIER_RESET off"
			elseif resp.lock and resp.quiet then "LOCKED to tier 5, nobody sent till someone calls again"
			elseif resp.lock then "LOCKED to tier 5"
			else "not locked",
		if n > 0 then string.format("on (%d units in it%s)", n, five) else "off",
		resp.resets,
		resp.beaten,
		resp.dead,
		resp.last,
		if resp.lastAt > 0 then string.format(" (%.0f s ago)", K.now() - resp.lastAt) else ""
	)
end

-- A heist ---------------------------------------------------------------------------------------------

CopTiers.Lockdown = Lockdown

function CopTiers.bind(kit: any)
	K = kit
	kit.tier = CopTiers.tier
	kit.blast = CopTiers.blast
	-- (HEAVY_NO_ARREST: someone down whom the tier that's out leaves where they lie. Nobody's sent
	-- for them and the helicopter doesn't keep them wanted: Career/Helicopter's wantedList.)
	kit.spared = function(p: Player): boolean
		return HEAVY_NO_ARREST and p:GetAttribute("CareerDowned") == true and CopTiers.tier() >= NO_ARREST_FROM
	end
	-- (TIER_RESET: tier 5's been beaten and nobody's called again. No helicopter's sent either.)
	kit.quiet = function(): boolean
		return TIER_RESET and resp.quiet
	end
	-- (`career dry on`: the gunship's bolts are counted, not felt, as the officers' rounds are.)
	kit.dry = function(): boolean
		return bench.dry
	end
	Helicopter.bind(kit) -- (the helicopter that comes with the elite: Career/Helicopter)
	Tesla.bind({ K = kit, wall = wall, used = used, try = try, fighting = fighting }) -- (the elite's Tesla gun)
	local theirs = { -- (the fifth tier: Career/Prism, and Career/Launchers)
		K = kit,
		wall = wall,
		used = used,
		try = try,
		fighting = fighting,
		blast = CopTiers.blast,
		-- (A round's chance on `p` from `from`: the patrolman's, as every officer's.)
		chance = function(from: Vector3, p: Player): number
			local W = kit.sibling("Wounds")
			-- (Career/Squads' PAIRS: shared among them when more than a vehicle's worth are on `p`.)
			return (
				if W and typeof(W.hitChance) == "function" then W.hitChance(from, p, HIT, POLICE_NO_SELF_HARM) else 0.3
			) * CopTiers.Squads.crowd(p)
		end,
		pinned = function(): boolean
			return pinned ~= nil
		end,
		counts = function(): { [string]: number }
			return bench.used
		end,
	}
	Prism.bind(theirs)
	Launchers.bind(theirs)
	Lasers.bind(theirs)
	CopTiers.Taser.bind(theirs)
	-- (Career/Squads works through these as well: this file's own tables and helpers, by name.)
	theirs.tiers, theirs.resp, theirs.sling = TIERS, resp, SLING_PLATE
	theirs.tier, theirs.crew, theirs.spec = CopTiers.tier, CopTiers.crew, CopTiers.spec
	theirs.alive, theirs.spareCar, theirs.hand, theirs.arc = alive, spareCar, hand, arc
	CopTiers.Squads.bind(theirs)
	-- (Career/Lockdown and its jetpack officers: these besides.)
	theirs.armor, theirs.dress = CopTiers.armor, CopTiers.dress
	theirs.launch, theirs.splash = Prism.launch, Prism.splash
	theirs.dismiss, theirs.award = Helicopter.dismiss, Badges.award
	theirs.jetFallen = function()
		Badges.officers(5, 1)
	end
	Lockdown.bind(theirs)
end

function CopTiers.clear()
	Badges.night()
	table.clear(kills)
	for i = 1, #TIERS + 1 do
		kills[i] = 0
	end
	table.clear(reserve)
	for i, T in TIERS do
		reserve[i] = T.reserve or 0
	end
	table.clear(told)
	table.clear(suitTold)
	forced = nil
	pinned = nil
	table.clear(resp.units)
	table.clear(resp.five)
	resp.idleAt, resp.fiveDeadAt = nil, nil
	resp.lock, resp.quiet, resp.quietAt = false, false, 0
	resp.aggro = false
	resp.base, resp.spare, resp.resets, resp.beaten, resp.dead = 0, 0, 0, 0, 0
	resp.last, resp.lastAt = "nothing yet", 0
	table.clear(ownBlasts)
	table.clear(bench.shots)
	table.clear(bench.hits)
	table.clear(bench.used)
	bench.t0, bench.dry = os.clock(), false
	Helicopter.clear()
	Prism.clear()
	Launchers.clear()
	Lasers.clear()
	CopTiers.Taser.clear()
	CopTiers.Squads.clear()
	Lockdown.clear()
	if eliteConn then
		eliteConn:Disconnect()
		eliteConn = nil
	end
end

function CopTiers.start()
	CopTiers.clear()
	Helicopter.start()
	if (ELITE_TIER or TIER_RESET) and K then
		local acc = 0
		eliteConn = RunService.Heartbeat:Connect(function(dt: number)
			acc += dt
			if acc >= 0.2 then
				acc = 0
				if ELITE_TIER then
					try("the elite's loop", eliteTick)
				end
				if TIER_RESET then
					try("the response", respTick)
				end
				try("the squads", CopTiers.Squads.tick) -- (a response over; a lancer's gun put away)
				try("the lockdown", Lockdown.tick) -- (LOCKDOWN: its crews' eyes, its waves, its end)
			end
		end)
	end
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
	for what, n in bench.used do
		table.insert(rows, string.format("%s %d", what, n))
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

-- Every tier-3 officer out, from `player`: his unit, gun, part, plate, state, how far off and how
-- many degrees round them from his unit's front.
local function squadText(player: Player): string
	local r = K.rootOf(player)
	if not r then
		return "no character"
	end
	local rows = {}
	for _, o in officersOut() do
		if o.tac and o.tac.role then
			local off = flat(o.root.Position - r.Position)
			local front = frontOf(o.unit, r.Position, K.now())
			table.insert(
				rows,
				string.format(
					"#%d %s %s%s hp%g%s %s %.0f studs %+.0f° (seen %.1fs ago, fires in %.1fs)",
					o.unit.id,
					o.spec.weapon,
					o.tac.role,
					if o.tac.role == "flank"
						then (if o.tac.round then " (round)" else " (wide)")
						elseif o.tac.cover then " (in cover)"
						else "",
					o.hp,
					if (o.tac.lives or 0) > 0
						then " +1 life"
						elseif o.tac.reviveUntil and K.now() < o.tac.reviveUntil then " (down for his second)"
						else "",
					o.state,
					off.Magnitude,
					degreesTo(front, off),
					math.min(K.now() - o.lastSeenAt, 99),
					math.max(o.nextShot - K.now(), 0)
				)
			)
		end
	end
	return if #rows > 0
		then table.concat(rows, " · ")
		else "no tier-3 officer out (career tier 3, and wait for the truck)"
end

-- Night debug (`career <sub>`), added to Cops' own:
--   tier [n]            the tier now and why, the night's dead by tier, the response; n: the response
--                       held at tier n, and a unit of it sent to hunt you; 0: the hold let go; lock:
--                       as if tier 5 had been beaten and someone had called again (tier 5 only);
--                       unlock: not any more
--   earn <n>            the dead set as tier n needs them (no hold: it climbs, and starts over, as a
--                       night's would), and a unit of it sent to hunt you
--   police              Cops' own line, and after it the tier now and why, whether it's locked to
--                       tier 5, the response and what last happened to it
--   tierstats [reset]   the bench: rounds fired and landed by gun since the last reset
--   dry [on|off]        rounds are rolled and counted but never felt (to stand in front of them);
--                       the gunship's bolts too (Career/Helicopter's count: career heli)
--   bench [studs|off]   every officer out on an arc that far in front of you (30), stood there and
--                       after you with you in sight (their own sight ends at 28 studs, 16 in a dark
--                       yard), dry, the count reset: what they land a second from there. With
--                       nobody out yet: whoever comes stands where he first sees you (no cuffs)
--   ff [control]        no friendly fire: a police blast at every officer's feet and every police
--                       car, police fire under each for 3 s, their own stream across each officer
--                       and a glob onto him, and what it cost them (nothing). control: the same
--                       blast as nobody's, which does hurt them
--   killcop [gun] [head]  the nearest officer on his feet takes that gun's rounds (Config.Guns: Pistol,
--                       Rifle, Minigun; with none named, the one in your hands) as server/Gun lands
--                       them, every one a hit, till he's dead: how many it took, and how long that
--                       is at the gun's own rate (the best a player can do: no misses). With "hurt"
--                       in it (killcop Rifle-hurt): only till his plate's down to MOBILE_LOW of what
--                       it was (HEAVY_MOBILE: he falls back, once)
--   squad               every tier-3 officer out: his gun, his part, his plate, and where he is
--                       from you (studs, and degrees round you from his unit's front)
--   track [secs]        the same, a line a second for that long (12): a unit coming round you
function CopTiers.debug(d: { [string]: any })
	if not POLICE_TIERS then
		return
	end
	Helicopter.debug(d) -- (career heli)
	Tesla.debug(d) -- (career tesla)
	Prism.debug(d) -- (career prism)
	Launchers.debug(d) -- (career rocket, career bomb)
	Lasers.debug(d) -- (career laser)
	CopTiers.Taser.debug(d) -- (career taser)
	CopTiers.Squads.debug(d) -- (career squads)
	Lockdown.debug(d) -- (career lockdown)
	-- (Cops' career police, and after it the tiers' own state.)
	local police = d.police
	if typeof(police) == "function" then
		d.police = function(player: Player, arg: any): string
			return police(player, arg) .. " · " .. tierText()
		end
	end
	-- (Wanted, and a unit of the tier now to where they stand.)
	local function send(player: Player, n: number): string
		local r = K.rootOf(player) or (player.Character and player.Character.PrimaryPart)
		if not r then
			return "no character · "
		end
		K.want(player, r.Position)
		return if K.dispatch(r.Position, "swat")
			then string.format("a tier %d unit's on its way · ", n)
			else "nothing sent (none left, enough out, or nobody's answering) · "
	end
	d.earn = function(player: Player, arg: any): string
		local n = math.clamp(math.floor(tonumber(arg) or 1), 1, TOP)
		forced = nil
		for i in kills do
			kills[i] = 0
		end
		resp.lock, resp.quiet = false, false
		resp.base = Helicopter.downed()
		K.setKilled(if n >= 2 then 1 else 0)
		if n >= 2 then
			kills[1] = 1
		end
		if n >= 3 then
			kills[2] = SUPER_AFTER
		end
		if n >= 4 then
			kills[3] = ELITE_AFTER
			resp.base -= 1 -- (as if one had been shot down since)
		end
		if n >= 5 then
			kills[4] = Prism.AFTER
		end
		return send(player, n) .. tierText()
	end
	d.tier = function(player: Player, arg: any): string
		local a = string.lower(tostring(arg or ""))
		local n = tonumber(arg)
		local sent = ""
		if a == "lock" then
			resp.lock, resp.quiet = true, false
			note("career tier lock")
		elseif a == "unlock" then
			resp.lock, resp.quiet = false, false
			note("career tier unlock")
		elseif n and n < 1 then
			forced = nil
		elseif n then
			n = math.clamp(math.floor(n), 1, TOP)
			forced = n
			K.setKilled(if n >= 2 then math.max(K.killed(), 1) else 0)
			sent = send(player, n)
		end
		local T = TIERS[CopTiers.tier()]
		local dead = {}
		for i, k in kills do
			if i <= TOP then
				table.insert(dead, string.format("tier %d: %d", i, k))
			end
		end
		local out = {}
		for _, o in officersOut() do
			table.insert(out, string.format("%s %s hp%g", o.kind, o.spec.weapon or o.spec.gun, o.hp))
		end
		return string.format(
			"%stier %d (%s)%s · officers dead %d (%s) · out: %s · %s",
			sent,
			CopTiers.tier(),
			T.name,
			if forced then ", held there" else "",
			K.killed(),
			table.concat(dead, ", "),
			if #out > 0 then table.concat(out, ", ") else "nobody",
			tierText()
		)
	end
	d.tierstats = function(_player: Player, arg: any): string
		if string.lower(tostring(arg or "")) == "reset" then
			table.clear(bench.shots)
			table.clear(bench.hits)
			table.clear(bench.used)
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
			local up = Vector3.new(0, 3 * (o.spec.scale or 1), 0)
			o.root.CFrame = CFrame.lookAt(spot + up, Vector3.new(r.Position.X, spot.Y + up.Y, r.Position.Z))
			o.holdUntil, o.nextShot = 0, t + rng:NextNumber(0.3, 1.2)
			o.tac.cover, o.tac.post = nil, nil
			K.pursue(o, player, r.Position, t)
		end
		pinned = dist
		bench.dry = true
		table.clear(bench.shots)
		table.clear(bench.hits)
		table.clear(bench.used)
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
		local stood: { [any]: Vector3 } = {}
		for _, o in list do
			hp += o.hp
			stood[o] = o.root.Position
		end
		for _, c in cars do
			carHp += c.hp()
		end
		local G = K.sibling("Grenades")
		local F = K.flame()
		local function at(pos: Vector3, body: Model?)
			if control then
				pcall(G.explode, pos, nil)
				return
			end
			CopTiers.blast(pos)
			if F then
				pcall(F.patch, pos, nil, { life = 3, hurt = true, police = true })
				if body then
					-- (And their own stream across them, and a glob onto them.)
					pcall(F.policeStream, body, pos + Vector3.new(6, 3, 0), pos + Vector3.new(-6, 3, 0), 0.2, {})
					pcall(F.policeLob, nil, pos + Vector3.new(0, 8, 0), pos, { speed = 20 })
				end
			end
		end
		for _, o in list do
			at(o.root.Position - Vector3.new(0, 2.5, 0), o.model)
		end
		for _, c in cars do
			at(c.at(), nil)
		end
		task.wait(4) -- (the fallback's beat, a fire patch's ticks, a car's cooking, a glob's fall)
		local hpAfter, carAfter, down, dead, moved = 0, 0, 0, 0, 0
		for _, o in list do
			hpAfter += math.max(o.hp, 0)
			if o.model.Parent and stood[o] then
				moved = math.max(moved, (o.root.Position - stood[o]).Magnitude)
			end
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
			"%s: %d officers and %d police cars each took a blast%s · officers' hp %g → %g (%d dead, %d knocked down, the one moved furthest %.1f studs in the 4 s) · cars' hp %g → %g",
			if control then "CONTROL, a blast that's nobody's" else "the police's own",
			#list,
			#cars,
			if control then "" else ", 3 s of fire, a stream and a glob",
			hp,
			hpAfter,
			dead,
			down,
			moved,
			carHp,
			carAfter
		)
	end
	-- psmoke [chance]: one of the police's own smoke cans at your feet (a cloud that's nobody's):
	-- for the bench, to see what their own smoke does to their aim. chance: what it does, said.
	d.psmoke = function(player: Player, arg: any): string
		local r = K.rootOf(player)
		local G = K.sibling("Grenades")
		if not r or not G or typeof(G.toss) ~= "function" then
			return "no character"
		end
		local W = K.sibling("Wounds")
		if string.lower(tostring(arg or "")) == "chance" then
			-- (What a police round's chance on you is from 30 studs in front, the police's own clouds
			-- counted and not: the two differ only while one of their clouds is between.)
			local from = r.Position + r.CFrame.LookVector * 30
			return string.format(
				"a police round's chance on you from 30 studs: %.3f with their own smoke counted, %.3f with it let through (POLICE_NO_SELF_HARM %s)",
				W.hitChance(from, player, HIT, false),
				W.hitChance(from, player, HIT, true),
				tostring(POLICE_NO_SELF_HARM)
			)
		end
		G.toss(r.Position + Vector3.new(0, 1, 0), Vector3.new(0, 2, 0), { kind = "SmokeBomb" })
		return "a police smoke can at your feet"
	end
	d.killcop = function(player: Player, arg: any): string
		local a = tostring(arg or "")
		local head = string.find(string.lower(a), "head", 1, true) ~= nil
		local hurt = string.find(string.lower(a), "hurt", 1, true) ~= nil
		local r = K.rootOf(player)
		if not r then
			return "no character"
		end
		local id = string.match(a, "^(%a+)")
		if not id or string.lower(id) == "head" then
			local G = K.game()
			id = if G and G.Items then G.Items.equipped(player) else "Pistol"
		end
		local gun = Config.Guns[id :: string]
		if not gun then
			return "no such gun: " .. tostring(id) .. " (Pistol, Rifle, Minigun)"
		end
		local best, bestD = nil, math.huge
		for _, o in officersOut() do
			local dist = (o.root.Position - r.Position).Magnitude
			if not Bystanders.isDown(o.model) and dist < bestD then
				best, bestD = o, dist
			end
		end
		if not best then
			return "no officer on his feet"
		end
		local o = best
		local was = o.hp
		local rounds = 0
		local second = false -- (an elite: these rounds put him down for his second life, and stop there)
		while o.state ~= "Dead" and rounds < 600 do
			rounds += 1
			o.tac.as = gun
			Bystanders.shot(o.model, r.Position, player, nil, head)
			o.tac.as = nil
			if o.tac.reviveUntil and K.now() < o.tac.reviveUntil then
				second = true
				break
			end
			if hurt and o.hp <= o.spec.hp * MOBILE_LOW then
				break
			end
		end
		local pulls = math.ceil(rounds / (gun.Pellets or gun.Shot or 1)) -- (the shotgun's Shot: pellets a shell, whole ones here)
		local secs = (gun.SpinUp or 0) + (pulls - 1) * (gun.Cooldown or 0.2)
		return string.format(
			"%s %s (hp %g, %.0f studs off): %d %s of the %s%s%s · %.2f s of fire at its rate (every round a hit)",
			o.kind,
			o.spec.weapon or o.spec.gun,
			was,
			bestD,
			rounds,
			if (gun.Pellets or gun.Shot or 1) > 1 then "pellets" else "rounds",
			gun.Id or tostring(id),
			if head then ", to the head" else "",
			if o.state == "Dead"
				then " killed him"
				elseif second then string.format(
					" put him down for his second life (up in %.1f s)",
					o.tac.reviveUntil - K.now()
				)
				elseif hurt then string.format(" left him with hp %g", o.hp)
				else " and he's still up",
			secs
		)
	end
	d.squad = function(player: Player): string
		return squadText(player)
	end
	-- throwback [n]: n (2) of your own grenades, one after another, landed at the feet of the
	-- nearest elite officer on his feet (his plate and lives put back each time): how many came
	-- within reach, and how many came back. (Stand well off him, and mind the ones that do.)
	-- With no elite out, the nearest Super SWAT officer's feet (HEAVY_MOBILE: they run from it).
	d.throwback = function(player: Player, arg: any): string
		local r = K.rootOf(player)
		local G = K.sibling("Grenades")
		if not r or not G then
			return "no character"
		end
		local n = math.clamp(tonumber(arg) or 2, 1, 10)
		local a0, b0 = bench.used["grenades in an elite's reach"] or 0, bench.used["grenades thrown back"] or 0
		local ran = "officers who ran from a grenade (ticks)"
		local c0 = bench.used[ran] or 0
		local thrown = 0
		for _ = 1, n do
			local best, bestD = nil, math.huge
			local list = elites()
			if #list == 0 then
				for _, o in K.officers do
					if K.canTask(o) and o.tac and o.tac.heavy then
						table.insert(list, o)
					end
				end
			end
			for _, o in list do
				local dist = (o.root.Position - r.Position).Magnitude
				if dist < bestD then
					best, bestD = o, dist
				end
			end
			if not best then
				break
			end
			local o = best
			o.hp, o.tac.lives = o.spec.hp, (o.spec.lives or 1) - 1
			if o.member then
				o.member.hp, o.member.lives = o.hp, o.tac.lives
			end
			local from = r.Position + Vector3.new(0, 2.5, 0) + flat(o.root.Position - r.Position).Unit * 2
			local to = o.root.Position - Vector3.new(0, 2.5 * (o.spec.scale or 1), 0)
			to += flat(from - to).Unit * 3 -- (short of him: it rolls on)
			G.toss(from, arc(from, to, 0.8), { by = player })
			thrown += 1
			task.wait(4.6) -- (its fuse, and one that comes back)
		end
		return string.format(
			"%d of your grenades thrown at a heavy officer: %d came within an elite's reach, %d came back, officers ran from them %d ticks",
			thrown,
			(bench.used["grenades in an elite's reach"] or 0) - a0,
			(bench.used["grenades thrown back"] or 0) - b0,
			(bench.used[ran] or 0) - c0
		)
	end
	-- fear: the elite officers the night is keeping clear of, the creatures out now and how far
	-- each is from the nearest of them, and how many are running from how many places (Minions'
	-- own count: that's every place, a wanted player's too).
	d.fear = function(_player: Player): string
		local list = {}
		for _, o in K.officers do
			if o.tac and o.tac.elite and K.canTask(o) and not o.post then
				table.insert(list, o)
			end
		end
		local G = K.game()
		local M = G and G.Minions
		local running, places = 0, 0
		if M and typeof(M.shunning) == "function" then
			running, places = M.shunning()
		end
		local folder = workspace:FindFirstChild("Minions")
		local rows = {}
		local near = 0
		for _, m in (if folder then folder:GetChildren() else {}) do
			local root = if m:IsA("Model") then m.PrimaryPart else nil
			if root and m:GetAttribute("MinionState") ~= "Dead" then
				local best = math.huge
				for _, o in list do
					best = math.min(best, flat(root.Position - o.root.Position).Magnitude)
				end
				if best < ELITE_FEAR then
					near += 1
				end
				table.insert(rows, string.format("%s %.0f", m.Name, best))
			end
		end
		table.sort(rows, function(x, y)
			return (tonumber(string.match(x, "(%d+)$")) or 0) < (tonumber(string.match(y, "(%d+)$")) or 0)
		end)
		return string.format(
			"%d elite out (Minions.scare %s) · %d creatures out, %d within %d studs of one · %d running from %d place%s · studs (flat) from the nearest elite: %s",
			#list,
			if M and typeof(M.scare) == "function" then "there" else "MISSING",
			#rows,
			near,
			ELITE_FEAR,
			running,
			places,
			if places == 1 then "" else "s",
			if #rows > 0 then table.concat(rows, ", ") else "-"
		)
	end
	d.track = function(player: Player, arg: any): string
		local secs = math.clamp(tonumber(arg) or 12, 1, 40)
		local lines = {}
		for i = 0, secs do
			table.insert(lines, string.format("t+%d: %s", i, squadText(player)))
			if i < secs then
				task.wait(1)
			end
		end
		return table.concat(lines, "\n")
	end
	-- (The ones Cops' own list of copies doesn't name: into `night career <cmd>` from here.)
	-- nade [plain|plasma] [studs]: the police grenade's blast (the plain one, or the top tiers'
	-- plasma one) `studs` (0) in front of you: what it took of your health, and how far it reaches.
	d.nade = function(player: Player, arg: any): string
		local r = K.rootOf(player)
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not r or not h then
			return "no character"
		end
		local a = string.lower(tostring(arg or ""))
		local plasma = string.find(a, "plasma", 1, true) ~= nil
		local dist = math.clamp(tonumber(string.match(a, "(%d+%.?%d*)")) or 0, 0, 80)
		local look = flat(r.CFrame.LookVector)
		local at = K.ground(r.Position + (if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis) * dist)
			+ Vector3.new(0, 1, 0)
		local share = GUNS.Grenadier.nade.share
		local G = K.sibling("Grenades")
		local reach = (G and G.PlayerRadius) or 12
		local before = h.Health
		if plasma then
			CopTiers.blast(at, { share = share * PLASMA_DAMAGE, scale = PLASMA_RADIUS, look = "plasma" })
			reach *= PLASMA_RADIUS
		else
			CopTiers.blast(at, { share = share })
		end
		task.wait(0.15)
		return string.format(
			"a %s police grenade %.0f studs from you (it reaches a player %.0f): took %.1f%% of your health",
			if plasma then "plasma" else "plain",
			(at - r.Position).Magnitude,
			reach,
			(before - h.Health) / h.MaxHealth * 100
		)
	end
	local sub = d._career
	if type(sub) == "table" then
		sub.tesla, sub.nade, sub.prism, sub.psmoke = d.tesla, d.nade, d.prism, d.psmoke
		sub.earn, sub.rocket, sub.bomb, sub.laser = d.earn, d.rocket, d.bomb, d.laser
	end
end

return CopTiers
