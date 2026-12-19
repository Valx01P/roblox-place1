-- ModuleScript → Server.Nights.Career.Squads
-- What each police tier carries, how the top tiers fight, and how many officers answer a call: for
-- Career/CopTiers (its helper, as Prism and Tesla are: not one of Career/init's parts).
-- 2026-12-15, the owner: "also im not seeing any of the level 3 cops using any flame throwers,
-- napalm, i do see them using miniguns i think and ak47s and throwing like grenades or molotovs,
-- but ideally they should be able to use flame throwers, napalm, like those are the only weapons
-- they should be able to use, and level 4 cops can only use laser rifles, miniguns, prism guns,
-- casters and they can of course also throw grenades and molotovs, one of their tactics tho is
-- throwing a lot of smoke bombs so they can mask their area and attack you from within it, level 5
-- cops dont do that, they go full head on with advanced tactics and they spread out, level 4 cops
-- do that to, but not with the advancedness of level 5 cops, level 5 cops use tesla guns, rocket
-- launchers, laser miniguns, and plasma bomb launchers, they can also throw plasma grenades and
-- these groups have at least two very fast member in each group that uses an electric lance but if
-- they cant reach you with it, they'll switch to a prism or caster, they're fast but use these
-- weaker weapons as a tradeoff, each cop response unit comes with about 8 members, so an armored
-- truck might carry 4, so two armored trucks per response level, of course level 1 would only have
-- like two police cars or so, with two cops in each, but if the upgraded backup havent arrived,
-- then two more regular police cars can come with two units in each".
--
-- Four switches (and SUPER_THROWS, a part of the first), each a field of this table (`career
-- squads` turns one off and on in a running night). With one false, what it covers is exactly as
-- it was on 2026-12-15 before this file: CopTiers' own code, which is all still there.
--
-- Squads.LOADOUTS_V2: what a truck of tier 3 and up carries (tiers 1 and 2 are as they were). Each
--   tier has its list, and one rule. The owner, 2026-12-15, on the first table of these (which had
--   tier 3 carry fire and nothing else): "i didnt say tier 3 is only flame throwers and napalm
--   launchers, i said they can also throw molotovs, and use ak47s and miniguns, yeah the tactic of
--   the tier 5 is they have the two melee guy to attack you up close and they move quickly, when
--   you're stabbed with the lance you get stunned for a bit, but like we want to guarantee at least
--   one officer in tier 3 has a flame thrower, and another a napalm, like all the weapons i listed
--   they could have for every tier, we want at least one officer with it out of the 8, once each
--   has at least one".
--   The rule: every weapon of a tier's list is carried by at least one of a response's eight, and
--   the seats left over are drawn from the list at random. A response has a seed (its first
--   truck's; the second truck's is the next number) and what the eight carry follows from it: the
--   first truck has one of each as far as its seats go, the second has whatever that left out
--   (and whatever the first has lost, if it has been out before) and the rest at random. A truck
--   that comes alone is a first truck: all four of the list at tiers 3 and 4, three of tier 5's
--   four. A truck that goes out again keeps the crew it has. What an officer does follows from
--   what he carries:
--   3  Super SWAT  flamethrower, napalm launcher, automatic rifle, minigun. The first truck's
--                  flamethrowers go round the sides and in from behind (CopTiers' flankers); the
--                  second's come straight up the front (PUSH_AT studs off, PUSH_SPREAD degrees
--                  either side). A flamethrower officer has FLAME_PLATE points more plate and comes
--                  on at FLAME_PACE: he has to get to FLAME_REACH studs to do anything at all. The
--                  launchers stand NAPALM_AT studs back, off to the sides, and see as far as a
--                  launcher's sight (NAPALM_SIGHT). The miniguns pin from the front. The riflemen
--                  go round the sides and throw molotovs (a bottle, and the police's own fire
--                  where it breaks: MOLOTOV; SUPER_THROWS false: they throw nothing). No grenades:
--                  the owner's list for this tier has the bottle only.
--   4  Elite       laser rifle, minigun, prism laser, plasma caster. The miniguns and the prism
--                  lasers pin from the front; the casters and the rifles go round the sides. A
--                  caster's officer throws molotovs; a rifleman throws grenades (the plain one:
--                  plasma grenades are tier 5's). No Tesla gun, no fire weapon, no launcher.
--   5  Prism       Tesla gun, rocket launcher, laser minigun, plasma bomb launcher, three seats a
--                  truck; its fourth is a lancer, who is beside the list. A Tesla gun's officer
--                  throws the plasma grenades. A response's two trucks have two lancers between
--                  them; a truck that comes alone has two itself (five officers). A lancer is the
--                  fastest thing the police have (LANCE_DASH running someone down, LANCE_ORBIT
--                  round them: the rest of his unit goes round at 17). His strike takes Prism's
--                  LANCE_SHARE of someone's health and holds them where they stand for Prism's
--                  LANCE_STUN seconds (Tesla.stun: the Tesla gun's own, and never twice within
--                  Tesla's TESLA_STUN_GAP): that was there before this file and is as it was.
-- Squads.LANCER_SWITCH: a lancer carries a second weapon, the prism laser or the plasma caster
--   (the weaker guns: his trade for the speed). While the one he's after can't be reached with the
--   lance (their feet LANCE_UP studs above or below his: a roof, a ledge, in the air; sat in a
--   car; something solid between them close to; no way found; or LANCE_CHASE seconds running at
--   them without getting there) the lance goes on his back and the gun comes out, and he goes
--   round them on that gun's ring, firing it. Reachable again for LANCE_BACK seconds (and the gun
--   out LANCE_GUN_MIN at the least), it's the lance again. false: a lancer has his lance and
--   nothing else, as before.
-- Squads.SMOKE_SCREEN: tier 4's smoke. A truck's officers lay a can where they stand, a few studs
--   ahead of whichever of them is in the open, every SMOKE_GAP seconds, till every one of them is
--   inside a cloud or SMOKE_MOST clouds are up: they fight from inside it. An officer sees through
--   smoke as he always has (Cops' sees is a line past the cloud, which is nothing solid) and the
--   police's own smoke never spoiled a police round (CopTiers' POLICE_NO_SELF_HARM), so from in
--   there they have you and you don't have them. Tier 5 throws none. false: one can a unit every
--   22 seconds, put between them and you, tier 5 as well: CopTiers' smoke.
-- Squads.PAIRS: a response is two vehicles. Every call that sends a car sends a second one behind
--   it (PAIR_GAP seconds later out of the station, with the first one's own seconds to get there:
--   CopTiers' QUICK): two cruisers of two at tier 1, two trucks of four from tier 2 up.
--     An officer's death still calls backup, but backup is only sent when nobody of the tier the
--     dead have made (or a heavier one) is called, on the road or at a scene with someone alive:
--     so the next two come when the tier climbs, or when the last of this tier's is dead, not one
--     more truck for every officer who falls. Any other call (a 911 somewhere else) is answered as
--     before.
--     Heavy trucks (tier 3 and up) out at once: HEAVY_PAIRS pairs (CopTiers' HEAVY_OUT was two
--     trucks). Tier 5's last stand is CopTiers' LAST_STAND, two trucks: one pair.
--     Cars: Cops' pool is still five, each tier's own reserve two (a pair), a reset's RESET_CARS
--     two (a pair). LIGHT_SPARE cars more a response for tiers 1 and 2, so the second cruiser and
--     the second SWAT truck are there to send when the pool's five are out.
--     The two regular cars more (MORE_CARS): the first time a tier 1 officer dies in a response,
--     while no heavier unit has pulled up, two more cruisers of two come, once.
--   More officers, the same fire. With more officers after one player than one vehicle carries,
--   every round's chance on that player is shared (Squads.crowd: the largest crew among them over
--   how many there are; a pair of full trucks: a half), and whatever isn't a rolled round (a
--   spray, a glob, the Tesla gun, the caster, a rocket, the bomb, the lance, anything thrown)
--   waits that much longer between two (Squads.pace), and longer still when more of them than
--   that carry the same thing: a response's flamethrowers spray, between them, as often as one
--   would, whatever its seats drew (SAME_AS_ONE). What lands a second on someone who stands
--   still is about one vehicle's worth however many are there.
--   false: one vehicle a call, and backup for every death, as before.
--
-- Measured 2026-12-15 (career bench: the officers stood in front of a player held where they
-- stand, rounds counted and not felt, a minute each; "before" one vehicle with every switch here
-- off, "after" a pair with every switch on; hp is fire, blasts and energy, which are felt; a
-- round is 10 to 14 hp):
--   tier 1 at 30 studs   before 0.36 rounds landed a second    after 0.36 (two officers; four)
--   tier 2 at 30         before 0.56                           after 0.56 (four; eight)
--   tier 3 at 30         before 0.46 and 1.4 hp/s (the truck with the flamethrower, which doesn't
--                        reach that far) or 0.45 and 10.4 (the one with the launcher); after 0.41
--                        and 9.0 (two of each of the four)
--   tier 3 at 18         before 0.51 and 4.8 (the flamethrower's truck) or 0.36 and 11.4 (the
--                        launcher's); after 0.44 and 11.7, and 0.44 and 8.1 a second time (two of
--                        each: it turns on where the globs and the bottles come down), 0.30 and
--                        9.8 (four flamethrowers, a launcher, a rifle, two miniguns). With
--                        FLAME_BURN 12 it was 16.5, and 16.1 with FLAME_FLOOR true as well.
--   tier 4 at 30         before 0.35 and 4.6; after 0.31 and 7.6 (two of each of the four)
--   tier 4 at 18         before 0.37 and 8.6 (its flamethrower reaches, and it threw plasma
--                        grenades); after 0.39 and 5.6
--   tier 5 at 30         before 0.15 and 4.9 (a truck with no launcher); after 0.16, and 3.5 hp/s
--                        beside the launchers' own (a bomb, its fire and five rockets: 22.6)
-- Fire on the floor is most of every hp figure at tiers 3 and 4, and it's all to someone who
-- stands in it: a bottle is 8 hp to whoever it breaks beside, and about 100 to someone who then
-- stands in its fire till it's out.
--
--   Squads.rows(GUNS)                   this file's gun rows, into CopTiers' GUNS
--   Squads.bind(kit) · clear() · tick() CopTiers' helpers; a heist's start / end; five times a second
--   Squads.crew(vehicle, tier) -> { member }?   a truck's crew by seat (nil: CopTiers' own)
--   Squads.recruit(officer, tac)        his seat's own state, into his tac
--   Squads.arm(officer, model) -> boolean   a lancer's two weapons on him
--   Squads.lancer(o, p, r, d, t) -> spec    which of a lancer's two is in play (CopTiers.fight)
--   Squads.molotov(o, from, vel, row)   an officer's bottle (CopTiers' throw)
--   Squads.smoke(list, t)               tier 4's cans (CopTiers' elite loop)
--   Squads.pick(pool, strong, own, why, old) -> vehicle?   the next car out (CopTiers.pick)
--   Squads.cap() -> number              heavy trucks out before another's refused (CopTiers.pick)
--   Squads.paired(unit, where, who)     a call's second car (Cops.dispatch)
--   Squads.fallen(officer)              an officer died: the two regular cars more
--   Squads.crowd(player) -> number      the share of a round's chance on them (Cops' fire)
--   Squads.pace(o, p, t)                ...and the wait between two of anything else
--   Squads.spread(o, to) -> Vector3     his place, clear of the other truck's officers
--   Squads.debug(d)                     career squads [loadouts|pairs|smoke|lancers|throws on|off] | more | seed n | sample tier n

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: what Armor leaves of this)
local Dodge = require(script.Parent.Parent.Parent.Dodge) -- (the dodge roll: a bottle's splash misses someone mid-roll)

local Armed = require(script.Parent.Armed)
local Police = require(script.Parent.Police)
local Tesla = require(script.Parent.Tesla)

local Squads = {}

-- The switches (the header) ------------------------------------------------------------------------------

Squads.LOADOUTS_V2 = true
-- Tier 3 throws molotovs ("i said they can also throw molotovs"): its riflemen do, as tier 4's
-- caster officer does. No grenades at tier 3: those are tier 4's. false: tier 3 throws nothing.
Squads.SUPER_THROWS = true
Squads.LANCER_SWITCH = true
Squads.SMOKE_SCREEN = true
Squads.PAIRS = true

-- Tunables ---------------------------------------------------------------------------------------------

-- What each tier's officers may carry. The owner, 2026-12-15, on the first table of these: "i
-- didnt say tier 3 is only flame throwers and napalm launchers, i said they can also throw
-- molotovs, and use ak47s and miniguns ... like all the weapons i listed they could have for
-- every tier, we want at least one officer with it out of the 8, once each has at least one".
-- (GUNS' names: "AK" is the SWAT's automatic rifle, "Scatter" the prism laser, "Caster" the plasma
-- caster, "Rocket" and "Bomb" the two launchers.)
local LIST: { [number]: { string } } = {
	[3] = { "FlamethrowerV2", "NapalmV2", "AK", "Minigun" },
	[4] = { "LaserRifle", "Minigun", "Scatter", "Caster" },
	[5] = { "Tesla", "Rocket", "LaserMinigun", "Bomb" },
}
-- A truck's seats for them: all four, but tier 5's fourth is its lancer ("the two lancers, one
-- per truck", beside the list).
local LISTED: { [number]: number } = { [3] = 4, [4] = 4, [5] = 3 }
local SEEDS = 1000000 -- a response's seed is 1 to this (career squads "seed n": the next one's)
-- Tier 3's fire: the flamethrower's and the launcher's own rows (CopTiers'), but for these.
local FLAME_REACH = 24 -- studs a police flamethrower sprays from (CopTiers' own row: 22; a player's reaches 30)
-- Every response has a flamethrower and a launcher now (and bottles), where a truck had the one
-- or the other, so the stream does less than CopTiers' own. With the row's own 12 hp a second, a
-- mixed eight burned 16 hp a second off someone who stood 18 studs from them; the old truck with
-- the launcher 11, the one with the flamethrower 5 (the header's table).
local FLAME_BURN = 6 -- hp a second to a player in the stream (CopTiers' own row: 12)
-- Does the stream leave the floor burning where it ends, as CopTiers' own does? Every patch it
-- lights inside a launcher's pool keeps that pool going (server/Flame: a patch that lands in a
-- pool's flames feeds it), so with a launcher beside him the pool under someone who stands still
-- never goes out (someone stood in a pool 97% of a minute with this true, 80% with it false).
-- false: the stream burns who it touches and lights no floor.
local FLAME_FLOOR = false
local FLAME_LIFE = 4 -- seconds that floor burns, when it does (CopTiers' own row: 6)
local FLAME_PLATE = 4 -- points of plate more than his tier's 12: he walks in under fire to use it
local FLAME_PACE = 18 -- studs/s after someone (his tier's 16; a walk is 12, a sprint 20)
local PUSH_AT = 17 -- studs off them a flamethrower that comes up the front holds (he weaves 5 either way of it)
local PUSH_SPREAD = 26 -- degrees either side of the front, the two of them
local NAPALM_AT = 34 -- studs off them a launcher stands (CopTiers' LOB_AT: 40, further than he could see)
local NAPALM_SIDE = 42 -- degrees off the front, one each side: the first truck's...
local NAPALM_SIDE_2 = 20 -- ...and the second's, inside them
local NAPALM_SIGHT = 2.5 -- × Cops' sight: a launcher's (the bomb launcher's own; 39 studs in a dark yard)
-- Tier 4: "laser rifles, miniguns, prism guns, casters".
local PIN_SPREAD = 16 -- degrees either side of the front, the first truck's two (CopTiers' PIN_SPREAD)...
local PIN_WIDE = 34 -- ...and the second's, outside them
local CASTER_CLOSE = 20 -- studs off them the caster's officer comes in to
local RIFLE_CLOSE = 24 -- ...and the rifleman (CopTiers' FLANK_CLOSE)
-- "they can of course also throw grenades and molotovs". A bottle: thrown as a grenade is (the same
-- arc, a second in the air), it breaks on what it strikes and leaves the police's own fire there:
-- one patch and `fires` more round it `ring` studs out, burning `life` seconds (Flame's rule for
-- fire that burns players: 10 hp a second to one who stands in it), and `splash` hp at once to a
-- player within `reach` of where it broke. No officer burns in it and no police car cooks in it.
local MOLOTOV = {
	kind = "Molotov",
	gap = 12,
	jitter = 5,
	near = 12,
	far = 42,
	scatter = 3,
	life = 5,
	fires = 4,
	ring = 5.5, -- (Flame feeds a patch within 5 studs of one: further out than that, each is its own)
	splash = 8,
	reach = 4,
}
-- Tier 5: "tesla guns, rocket launchers, laser miniguns, and plasma bomb launchers".
local RING: { [string]: number } = { Tesla = 24, LaserMinigun = 29, Lance = 14, Scatter = 26, Caster = 20 }
local RING_SECOND = 5 -- studs further out, the second truck's Tesla gun and minigun: "they spread out"
local RING_AGAIN = 4 -- ...and a second of the same gun in one truck
-- "at least two very fast member in each group that uses an electric lance".
local LANCE_DASH = 34 -- studs/s running someone down (Prism's LANCE_PACE: 30; a sprint is 20, the nitrogen 36)
local LANCE_ORBIT = 24 -- ...and round them with the gun out (the rest of his unit: 17)
-- "if they cant reach you with it, they'll switch to a prism or caster".
local LANCE_UP = 6 -- studs their feet are above or below his: out of the lance's reach
local LANCE_BLOCK = 14 -- studs: this close with something solid between them
local LANCE_NEAR = 8 -- studs: within this he's got to them (the lance reaches 6.5, and 2 more at the lunge)
local LANCE_CHASE = 4 -- seconds running at them with a strike due and never that near
local LANCE_UNREACH = 0.5 -- seconds out of reach before the gun comes out (a jump is shorter)
local LANCE_BACK = 0.8 -- seconds in reach again before the lance does...
local LANCE_GUN_MIN = 4 -- ...and the least the gun's out
local LANCE_DRAW = 0.7 -- seconds from one to the other before he fires or strikes
local LANCE_IDLE = 1.5 -- seconds after nobody (not in Pursue) before the gun's put away
-- Where the lance hangs while the gun's out: across his back, its head up over the right shoulder.
local LANCE_REST =
	CFrame.fromMatrix(Vector3.new(-0.45, -0.5, 0.95), Vector3.new(0, 0, 1), Vector3.new(-0.643, 0.766, 0))
-- Tier 4's smoke: "throwing a lot of smoke bombs so they can mask their area and attack you from
-- within it".
local SMOKE_GAP = 5 -- seconds between a truck's cans...
local SMOKE_JITTER = 2 -- ...and up to this many more
local SMOKE_MOST = 6 -- clouds of theirs up at once (a cloud is 18 studs across its middle and lasts 25 s)
local SMOKE_FAR = 75 -- studs from the one they're after: no can from further off
local SMOKE_AHEAD = 5 -- studs ahead of him it's put, toward them...
local SMOKE_OFF = 10 -- ...and never nearer them than this
local SMOKE_COVER = 12 -- studs from a can's spot that an officer counts as inside its cloud
local SMOKE_LASTS = 25 -- seconds a cloud lasts (Grenades' SmokeTime)...
local SMOKE_THIN = 7 -- ...the last of which it's too thin to count
-- Pairs: "each cop response unit comes with about 8 members, so an armored truck might carry 4, so
-- two armored trucks per response level".
local PAIR_GAP = 1.5 -- seconds the second car is behind the first
local HEAVY_PAIRS = 2 -- pairs of tier 3 and up out at once (sixteen officers): the rest wait for a truck to fall
local LIGHT_SPARE = 4 -- cars more than Cops' pool a response, for tiers 1 and 2
-- "if the upgraded backup havent arrived, then two more regular police cars can come with two
-- units in each". false: none.
local MORE_CARS = true
local MORE_WAIT = 0.5 -- seconds from the death to their call (the upgraded backup's is 4)
-- More officers, the same fire (the header).
local CROWD_SEEN = 1.5 -- seconds since he last saw them that an officer in Pursue still counts as on them
local CROWD_HOLD = 0.25 -- seconds a player's share is kept before it's counted again
local SPREAD = 8 -- studs an officer keeps from the other truck's (CopTiers' MOBILE_SPACE, within his own: 9)
-- What isn't a rolled round: these wait longer between two (Squads.pace).
local UNROLLED: { [string]: boolean } =
	{ stream = true, lob = true, arc = true, fan = true, rocket = true, bomb = true }
-- A response's seats are drawn at random, so one may have four flamethrowers, or three launchers.
-- However many of the officers after one player carry the same thing, between them they use it as
-- often as one would: each waits as many times longer as there are of them (when that's longer
-- than his share's wait). The same for the lance, and for whoever throws: a truck had one officer
-- who threw, and a response's throwers throw, between them, as often as he did (grenades,
-- bottles, plasma grenades: whatever each has). false: by the share alone.
local SAME_AS_ONE = true

-- State ----------------------------------------------------------------------------------------------

local T: any = nil -- CopTiers' kit (bind)
local rng = Random.new()
local guns: { [string]: any } = {} -- CopTiers' GUNS (rows)
-- What's thrown: the plain police grenade and the plasma one, CopTiers' and Prism's own rows (rows).
local GRENADE: any = nil
local PLASMA: any = nil
local S = {
	night = 0,
	pairing = nil :: any, -- the unit a dispatch under way is the second car of
	extra = false, -- the dispatch under way is the two regular cars more
	more = false, -- ...and they've come this response
	had = false, -- a response is on
	light = 0, -- cars more than the pool still to send, tiers 1 and 2
	seed = nil :: number?, -- the next response's seed, when career squads has set one
	cans = {} :: { { at: Vector3, till: number } }, -- tier 4's clouds: where, and till when
	canAt = setmetatable({}, { __mode = "k" }) :: any, -- unit → when its next can is due
	shares = setmetatable({}, { __mode = "k" }) :: any, -- player → { t, share, n, base }
	lancers = setmetatable({}, { __mode = "k" }) :: any, -- officer → true
}

-- Helpers ----------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function tierOf(v: any): number
	return v.tier or (if v.kind == "SUV" then 2 else 1)
end

-- Is a unit of tier `tier` or heavier called, on the road or at a scene, with someone alive?
-- `scene`: only one that has pulled up.
local function busy(tier: number, scene: boolean?): boolean
	for _, u in T.K.units do
		local v = u.vehicle
		if
			not u.station
			and v
			and (u.state == "Scene" or (not scene and (u.state == "Wait" or u.state == "Drive")))
			and tierOf(v) >= tier
			and T.alive(v) > 0
		then
			return true
		end
	end
	return false
end

-- Rows and seats -----------------------------------------------------------------------------------------

function Squads.rows(GUNS: { [string]: any })
	guns = GUNS
	-- (The flamethrower's and the launcher's own rows, whatever they're tuned to, and what's above.)
	local f = table.clone(GUNS.Flamethrower)
	f.reach, f.burn, f.life, f.patch = FLAME_REACH, FLAME_BURN, FLAME_LIFE, FLAME_FLOOR
	GUNS.FlamethrowerV2 = f
	local n = table.clone(GUNS.Napalm)
	n.sight = NAPALM_SIGHT
	GUNS.NapalmV2 = n
	GRENADE = table.clone(GUNS.Grenadier.nade)
	GRENADE.kind = "Grenade"
	PLASMA = table.clone((GUNS.Caster and GUNS.Caster.nade) or GUNS.Grenadier.nade)
	PLASMA.kind = "Plasma"
end

-- A truck's listed weapons, from its seed: what its response still lacks comes first (`have`: what
-- the other truck's living officers carry; nothing, for a response's first truck), in the seed's
-- own order, and then anything of the list. So a response's first truck (and one that comes
-- alone) has one of each as far as its seats go, and its second has whatever that left out and
-- the rest at random: every listed weapon is in the eight, "once each has at least one".
local function draw(tier: number, seed: number, have: { [string]: boolean }): { string }
	local list = LIST[tier]
	local r = Random.new(seed)
	local need = {}
	for _, g in list do
		if not have[g] then
			table.insert(need, g)
		end
	end
	r:Shuffle(need)
	local out = {}
	for i = 1, LISTED[tier] do
		out[i] = need[i] or list[r:NextInteger(1, #list)]
	end
	return out
end

-- A tier 5 truck's lancer. `h`: 1 the first of a response's two, 2 the second.
local function lancerSeat(h: number): any
	return {
		gun = "Lance",
		role = "lance",
		side = if h == 2 then -1 else 1,
		ring = RING.Lance,
		alt = if h == 2 then "Caster" else "Scatter",
		dash = LANCE_DASH,
		orbit = LANCE_ORBIT,
	}
end

-- A truck's seats for the weapons `list` gives it: each one's part in the unit by what he carries,
-- and where (the second, third, fourth with the same part take the other side, then the other
-- distance). `h`: 1 the first of a response's two, 2 the second.
local function seats(tier: number, h: number, list: { string }): { any }
	local s = if h == 2 then -1 else 1
	local count: { [string]: number } = {}
	local function nth(part: string): number
		count[part] = (count[part] or 0) + 1
		return count[part]
	end
	local function way(k: number): number
		return if k % 2 == 1 then s else -s
	end
	local out = {}
	for _, name in list do
		local g = if name == "Tesla" and not Tesla.ON then "LaserMinigun" else name
		local seat: any
		if g == "FlamethrowerV2" then
			-- (The first truck's first two go round the sides and in from behind, CopTiers' flankers; the
			-- second truck's come straight up the front, its pinning officer at a flamethrower's
			-- distance. A third and fourth in one truck: the other way about.)
			local k = nth("flame")
			if (h == 2) == (k <= 2) then
				seat = { role = "pin", slot = way(k) * PUSH_SPREAD, standoff = PUSH_AT }
			else
				seat = { role = "flank", side = way(nth("flank")) }
			end
			seat.plate, seat.pursue = FLAME_PLATE, FLAME_PACE
		elseif g == "NapalmV2" then
			local k = nth("lob")
			local wide = (h == 2) ~= (k <= 2)
			seat = {
				role = "lob",
				side = way(k),
				slot = way(k) * (if wide then NAPALM_SIDE else NAPALM_SIDE_2),
				standoff = NAPALM_AT,
			}
		elseif g == "Minigun" or g == "Scatter" then
			local k = nth("pin")
			local near = (h == 2) ~= (k <= 2)
			seat = { role = "pin", slot = -way(k) * (if near then PIN_SPREAD else PIN_WIDE) }
		elseif g == "AK" then
			seat = {
				role = "flank",
				side = way(nth("flank")),
				close = RIFLE_CLOSE,
				throws = if Squads.SUPER_THROWS then MOLOTOV else nil,
			}
		elseif g == "Caster" then
			seat = { role = "flank", side = way(nth("flank")), close = CASTER_CLOSE, throws = MOLOTOV }
		elseif g == "LaserRifle" then
			seat = { role = "flank", side = way(nth("flank")), close = RIFLE_CLOSE, throws = GRENADE }
		elseif g == "Rocket" or g == "Bomb" then
			seat = { role = "far", side = way(nth("far")), launcher = if g == "Bomb" then "bomb" else "rocket" }
		else
			-- (The Tesla gun and the laser minigun, round them on their own rings: the second truck's
			-- further out, and a second of the same gun in one truck further out again.)
			local k = nth("orbit")
			seat = {
				role = "orbit",
				side = way(k),
				ring = (RING[g] or 24) + (if h == 2 then RING_SECOND else 0) + (nth(g) - 1) * RING_AGAIN,
				throws = if g == "Tesla" then PLASMA else nil,
			}
		end
		seat.gun = g
		table.insert(out, seat)
	end
	if tier >= 5 then
		table.insert(out, lancerSeat(h)) -- ("the two lancers, one per truck": his is not one of the list's seats)
	end
	return out
end

local function member(tier: number, row: any, looks: { any }, seat: any): any
	local m: any = {
		look = looks[rng:NextInteger(1, #looks)],
		hp = row.hp + (seat.plate or 0),
		dead = false,
		tier = tier,
		kind = row.kind,
		v2 = true,
	}
	for k, v in seat do
		m[k] = v
	end
	return m
end

-- One more lancer for a tier 5 truck that came alone ("at least two ... in each group").
local function second(v: any)
	local row = T.tiers[5]
	local n, all = 0, true
	for _, m in v.crew do
		all = all and m.v2 == true
		if m.gun == "Lance" then
			n += 1
		end
	end
	if not row or not all or n ~= 1 then
		return
	end
	local seat = lancerSeat(if v.half == 2 then 1 else 2) -- (the other truck's: the other gun, the other side)
	table.insert(v.crew, member(5, row, Police.looks(row.kind), seat))
end

-- A truck's crew by seat (CopTiers.crew). nil: not this file's to outfit.
function Squads.crew(v: any, tier: number): { any }?
	local row = T and T.tiers[tier]
	if not Squads.LOADOUTS_V2 or tier < 3 or not row or not LIST[tier] then
		return nil
	end
	-- (The truck this one is the second of, Squads.paired's: what its living officers carry is
	-- what the response has, and its seed is the response's.)
	local mate = S.pairing and S.pairing.vehicle
	if mate == v then
		mate = nil
	end
	-- (Its half of a pair, Squads.pick's; with one vehicle a call, every other truck.)
	local h = v.half or (if mate then 2 elseif Squads.PAIRS then 1 elseif (v.id or 0) % 2 == 0 then 2 else 1)
	local have: { [string]: boolean } = {}
	if mate then
		for _, m in mate.crew do
			if not m.dead and m.gun then
				have[m.gun] = true
			end
		end
		v.seed = (mate.seed or rng:NextInteger(1, SEEDS)) + 1
	else
		v.seed = S.seed or rng:NextInteger(1, SEEDS)
		S.seed = nil
	end
	local looks = Police.looks(row.kind)
	local out = {}
	for _, seat in seats(tier, h, draw(tier, v.seed, have)) do
		table.insert(out, member(tier, row, looks, seat))
	end
	if tier >= 5 and not Squads.PAIRS then
		v.crew = out
		second(v) -- (one truck is the whole group: both lancers are in it)
	end
	return out
end

-- An officer's seat, into his tac (CopTiers.recruit, after its own).
function Squads.recruit(o: any, tac: any)
	local m = o.member
	if not m or not m.v2 then
		return
	end
	tac.v2 = true
	tac.throws = m.throws
	tac.nextNade = if m.throws then T.K.now() + rng:NextNumber(3, 7) else math.huge
	tac.standoff = m.standoff
	tac.pursue = m.pursue
	tac.dash, tac.orbit = m.dash, m.orbit
	if m.alt and guns[m.alt] then
		tac.alt = m.alt
		tac.lanceSpec = o.spec
		tac.gunSpec = T.spec({ tier = m.tier, gun = m.alt }, m.kind)
		tac.ringLance = m.ring or RING.Lance
		tac.ringGun = RING[m.alt] or 24
		tac.onGun = false
		S.lancers[o] = true
	end
end

-- The lancers ---------------------------------------------------------------------------------------------

-- A lancer's two weapons on him (CopTiers.arm): the lance in his hands' place, the gun across his
-- front plate as his second (Career/Armed's: the taser's way). True: he's armed.
function Squads.arm(o: any, model: Model): boolean
	local tac = o.tac
	if not tac or not tac.alt then
		return false
	end
	if not Armed.equip(model, "Lance", { part = "UpperTorso", at = LANCE_REST }) then
		return false
	end
	tac.lanceModel = model:FindFirstChild("Gun")
	if Armed.equip(model, tac.alt, { part = "UpperTorso", at = T.sling }, true) then
		tac.altModel = model:FindFirstChild(tac.alt)
	else
		tac.alt = nil -- (no such gun to be had: his lance alone)
	end
	return true
end

-- The clients flare and aim the model named "Gun" (client Career/Energy): whichever is in his hands.
local function named(tac: any, gun: boolean)
	local lance, alt = tac.lanceModel, tac.altModel
	if not (lance and alt and lance.Parent and alt.Parent) then
		return
	end
	if gun then
		lance.Name = "Lance"
		alt.Name = "Gun"
	else
		alt.Name = tac.alt
		lance.Name = "Gun"
	end
end

local function toGun(o: any, t: number)
	local tac = o.tac
	tac.onGun, tac.gunAt = true, t
	tac.cantAt, tac.canAt, tac.chaseAt = nil, nil, nil
	o.spec = tac.gunSpec
	tac.ringOwn = tac.ringGun
	o.nextShot = math.max(o.nextShot, t + LANCE_DRAW)
	Armed.draw(o.model, LANCE_IDLE)
	named(tac, true)
	T.used("lancers: gun out")
end

local function toLance(o: any, t: number)
	local tac = o.tac
	tac.onGun = false
	tac.cantAt, tac.canAt, tac.chaseAt, tac.idleAt = nil, nil, nil, nil
	o.spec = tac.lanceSpec
	tac.ringOwn = tac.ringLance
	tac.lanceAt = math.max(tac.lanceAt or 0, t + LANCE_DRAW)
	Armed.draw(o.model, 0)
	named(tac, false)
	T.used("lancers: back on the lance")
end

-- Can't the lance get to `p` from where he is?
local function cant(o: any, p: Player, r: BasePart, d: number): boolean
	if T.pinned() then
		return true -- (the bench: he's stood where he is)
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if h and h.SeatPart then
		return true -- (in a car: the lance stops on it)
	end
	local feet = o.root.Position.Y - 3 * (o.spec.scale or 1)
	if math.abs(r.Position.Y - 3 - feet) > LANCE_UP then
		return true -- (a roof, a ledge, the air; or down in something)
	end
	if o.noPath then
		return true
	end
	return d < LANCE_BLOCK and T.wall((o.head or o.root).Position, r.Position) ~= nil
end

-- Which of a lancer's two is in play after `p` this tick (CopTiers.fight): his spec, the lance's or
-- the gun's, changed here when it's time.
function Squads.lancer(o: any, p: Player, r: BasePart, d: number, t: number): any
	local tac = o.tac
	if not tac.alt then
		return o.spec
	end
	if not Squads.LANCER_SWITCH then
		if tac.onGun then
			toLance(o, t)
		end
		return o.spec
	end
	local out = cant(o, p, r, d)
	if tac.onGun then
		Armed.draw(o.model, LANCE_IDLE) -- (it stays out while he's after someone with it)
		if out then
			tac.canAt = nil
		else
			tac.canAt = tac.canAt or t
			if t - tac.canAt >= LANCE_BACK and t - tac.gunAt >= LANCE_GUN_MIN then
				toLance(o, t)
			end
		end
		return o.spec
	end
	-- (Running at them with a strike due, and never there: they're quicker than he is.)
	local chased = false
	if tac.windUntil or d <= LANCE_NEAR or t < (tac.lanceAt or 0) or t - o.lastSeenAt > 0.6 then
		tac.chaseAt = nil
	else
		tac.chaseAt = tac.chaseAt or t
		chased = t - tac.chaseAt > LANCE_CHASE
	end
	if (out or chased) and not tac.windUntil then
		tac.cantAt = tac.cantAt or t
		if chased or t - tac.cantAt >= LANCE_UNREACH then
			toGun(o, t)
		end
	else
		tac.cantAt = nil
	end
	return o.spec
end

-- The bottle ---------------------------------------------------------------------------------------------

-- Where an officer's bottle broke: the whoomph, the police's own fire on the floor there and round
-- it, and a lick of it on a player right beside it.
local function burst(at: Vector3, row: any)
	local K = T.K
	Net.Event:FireAllClients("CareerMolotov", at)
	local F = K.flame()
	if not F or typeof(F.patch) ~= "function" then
		return
	end
	local floor = K.ground(at)
	if math.abs(floor.Y - at.Y) > 8 then
		return -- (nothing under it)
	end
	local opts = { life = row.life, hurt = true, police = true }
	F.patch(floor, nil, opts)
	local a0 = rng:NextNumber(0, math.pi * 2)
	local up = Vector3.new(0, 1.5, 0)
	for i = 1, row.fires do
		local a = a0 + i / row.fires * math.pi * 2
		local spot = K.ground(floor + Vector3.new(math.cos(a), 0, math.sin(a)) * row.ring)
		if math.abs(spot.Y - floor.Y) < 3 and T.wall(floor + up, spot + up) == nil then
			F.patch(spot, nil, opts)
		end
	end
	for _, p in Players:GetPlayers() do
		local r = K.rootOf(p)
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if
			r
			and h
			and h.Health > 0
			and not h.SeatPart
			and not p:GetAttribute("Hidden")
			and not p:GetAttribute("CareerDowned")
			and p:GetAttribute("Status") == "Alive"
			and (r.Position - at).Magnitude <= row.reach
			and not Dodge.refuse(p, "Fire") -- (mid dodge roll, server/Dodge)
		then
			local splash = Perks.taken(p, row.splash) -- (Shared.CareerPerks' Armor: its share off it)
			if splash >= h.Health then
				p:SetAttribute("DeathCause", "Burned")
			end
			h:TakeDamage(splash)
			T.used("molotovs that caught someone")
		end
	end
end

-- An officer's bottle, leaving `from` at `vel` (CopTiers' throw, for a row of kind "Molotov").
function Squads.molotov(_o: any, from: Vector3, vel: Vector3, row: any)
	local G = T.K.sibling("Grenades")
	if not G or typeof(G.toss) ~= "function" then
		return
	end
	T.used("molotovs")
	T.try("a molotov's throw", G.toss, from, vel, {
		kind = "Molotov",
		blast = function(at: Vector3)
			burst(at, row)
		end,
	})
end

-- Tier 4's smoke -------------------------------------------------------------------------------------------

local function covered(pos: Vector3, t: number): boolean
	for _, c in S.cans do
		if t < c.till - SMOKE_THIN and flat(pos - c.at).Magnitude < SMOKE_COVER then
			return true
		end
	end
	return false
end

-- Five times a second (CopTiers' elite loop; `list`: the elite and Prism officers on their feet):
-- each tier 4 truck after someone lays a can by whichever of its officers is in the open.
function Squads.smoke(list: { any }, t: number)
	local K = T.K
	local G = K.sibling("Grenades")
	if not G or typeof(G.toss) ~= "function" then
		return
	end
	for i = #S.cans, 1, -1 do
		if t >= S.cans[i].till then
			table.remove(S.cans, i)
		end
	end
	local done: { [any]: boolean } = {}
	for _, o in list do
		if #S.cans >= SMOKE_MOST then
			return
		end
		local u = o.unit
		if o.tac.tier ~= 4 or done[u] or t < (S.canAt[u] or 0) then
			continue
		end
		local p = o.target
		local r = p and K.wanted[p] and not p:GetAttribute("CareerDowned") and K.rootOf(p)
		if not r or (o.state ~= "Pursue" and o.state ~= "Hunt") then
			continue
		end
		local me = o.root.Position
		local off = flat(r.Position - me)
		local d = off.Magnitude
		if d > SMOKE_FAR or covered(me, t) then
			continue
		end
		done[u] = true
		S.canAt[u] = t + SMOKE_GAP + rng:NextNumber(0, SMOKE_JITTER)
		-- (At his feet, a little toward them: he's in it, and so is the way he's going.)
		local ahead = math.clamp(d - SMOKE_OFF, 0, SMOKE_AHEAD)
		local to = K.ground(me + (if d > 1 then off.Unit * ahead else Vector3.zero))
		local from = T.hand(o)
		table.insert(S.cans, { at = to, till = t + SMOKE_LASTS })
		T.used("smoke cans")
		T.try("a smoke can's throw", G.toss, from, T.arc(from, to, 0.5), { kind = "SmokeBomb" })
	end
end

-- Pairs ----------------------------------------------------------------------------------------------------

-- Heavy trucks out before another's refused (CopTiers.pick's cap, in place of its HEAVY_OUT): a
-- call's first truck needs room for its second.
function Squads.cap(): number
	return if S.pairing then HEAVY_PAIRS * 2 else HEAVY_PAIRS * 2 - 1
end

-- One more car than the pool has, for tiers 1 and 2 (LIGHT_SPARE a response).
local function spare(pool: { any }): any?
	if S.light <= 0 then
		return nil
	end
	S.light -= 1
	return T.spareCar(pool)
end

-- A cruiser of two for the two regular cars more, whatever the tier is by now: one that's home
-- with crew, else a fresh one outfitted here (Cops would make it an SUV: an officer has died).
local function cruiser(pool: { any }): any?
	local fresh = nil
	for _, v in pool do
		if (v.state == "Parked" or v.state == "Away") and v.kind == "Cruiser" and tierOf(v) == 1 and T.alive(v) > 0 then
			return v
		elseif v.state == "Unused" and not v.kind then
			fresh = fresh or v
		end
	end
	local v = fresh or spare(pool)
	if v then
		v.kind, v.tier = "Cruiser", 1
		v.crew = T.crew(v)
	end
	return v
end

-- The next car out (CopTiers.pick, PAIRS on; `old`: CopTiers.pick itself, whose rules still pick
-- the car). What this adds: backup isn't sent while this tier's officers are still out there; a
-- car more than the pool for tiers 1 and 2; which of a pair it is.
function Squads.pick(pool: { any }, strong: boolean, own: (boolean) -> any?, why: string?, old: any): any?
	local mate = S.pairing
	if S.extra then
		if T.resp.quiet then
			return nil
		end
		local c = cruiser(pool)
		if c then
			c.half = if mate then 2 else 1
		end
		return c
	end
	local tier = T.tier()
	if not mate and why == "backup" and busy(tier) then
		return nil -- (the ones this tier sent are still at it: the next two come when it climbs, or they're dead)
	end
	local v = old(pool, strong, own, why, true) -- (CopTiers' own pick: `true`, not back to here)
	if tier < 3 and (not v or (tier == 2 and v.kind == "Cruiser")) then
		-- (The pool's five are out, or all it has left is a patrol car: a car of this tier's own.)
		v = spare(pool) or v
	end
	if v then
		v.half = if mate then 2 else 1
	end
	return v
end

-- A call's car is on its way (Cops.dispatch, as it ends): its second, behind it, to the same place
-- for the same people in the same seconds.
function Squads.paired(u: any, where: any, who: Player?)
	if not Squads.PAIRS or S.pairing or not T or where == nil then
		return
	end
	local K = T.K
	local n = #K.units
	S.pairing = u
	local ok, sent = pcall(K.dispatch, where, "backup", who)
	S.pairing = nil
	if not ok then
		warn("[Squads] a call's second car: " .. tostring(sent))
	end
	local m = if ok and sent and #K.units > n then K.units[#K.units] else nil
	if m and m ~= u then
		m.why, m.mate, u.mate = u.why, u, m
		m.quick = u.quick -- (CopTiers' QUICK: the first one's seconds)
		m.readyAt = u.readyAt + PAIR_GAP
		for p in u.suspects do
			m.suspects[p] = true
		end
		if u.eta then
			m.eta = u.eta + PAIR_GAP
		end
	elseif u.vehicle and tierOf(u.vehicle) >= 5 and Squads.LOADOUTS_V2 and u.state == "Wait" then
		second(u.vehicle) -- (tier 5 and no second truck to send: this one is the whole group)
	end
end

-- An officer died (CopTiers.fallen). The first tier 1 officer of a response to, while nothing
-- heavier has pulled up: the two regular cars more, to where he fell.
function Squads.fallen(o: any)
	if not Squads.PAIRS or not MORE_CARS or S.more or not T then
		return
	end
	if ((o.spec and o.spec.tier) or 1) ~= 1 or busy(2, true) then
		return
	end
	S.more = true
	local K = T.K
	local where = (o.unit and o.unit.house) or o.root.Position
	local night = S.night
	task.delay(MORE_WAIT, function()
		if S.night ~= night or busy(2, true) then
			return
		end
		local who = if o.target and K.wanted[o.target] then o.target else nil
		S.extra = true
		local ok, err = pcall(K.dispatch, where, "backup", who)
		S.extra = false
		if not ok then
			warn("[Squads] the two regular cars more: " .. tostring(err))
		end
	end)
end

-- More officers, the same fire ----------------------------------------------------------------------------

-- The share of a round's chance on `p`: with more officers after them than one vehicle carries,
-- the largest crew among those officers over how many there are (the station's posted officers
-- count as one crew). 1: no more than a vehicle's worth, or PAIRS is off.
function Squads.crowd(p: Player): number
	if not Squads.PAIRS or not T or typeof(p) ~= "Instance" then
		return 1
	end
	local K = T.K
	local t = K.now()
	local c = S.shares[p]
	if c and t - c.t < CROWD_HOLD then
		return c.share
	end
	local n, base, posted = 0, 0, 0
	-- (How many of them have the same thing: by his gun's row; who throws anything; the lancers.)
	local same: { [any]: number } = {}
	for _, o in K.officers do
		if o.state == "Pursue" and o.target == p and t - o.lastSeenAt < CROWD_SEEN and K.canTask(o) then
			n += 1
			local v = o.unit and o.unit.vehicle
			if v then
				base = math.max(base, #v.crew)
			else
				posted += 1
			end
			local tac = o.tac
			local w = o.spec and o.spec.g
			if w then
				same[w] = (same[w] or 0) + 1
			end
			if tac and tac.throws then
				same.thrown = (same.thrown or 0) + 1
			end
			if tac and tac.role == "lance" then
				same.lance = (same.lance or 0) + 1
			end
		end
	end
	base = math.max(base, posted)
	local share = if n > base and base > 0 then base / n else 1
	S.shares[p] = { t = t, share = share, n = n, base = base, same = same }
	return share
end

-- ...and whatever of his isn't a rolled round waits that much longer between two: his trigger (a
-- spray, a glob, the Tesla gun, the caster, a rocket, the bomb), what he throws, the lance. Longer
-- still when more of them than that carry the same thing (SAME_AS_ONE). Every tick of his after
-- `p` (CopTiers.fight): a wait that's just been set is stretched once.
function Squads.pace(o: any, p: Player, t: number)
	if not Squads.PAIRS then
		return
	end
	local tac = o.tac
	local share = Squads.crowd(p)
	local c = S.shares[p]
	-- (How many times longer he waits: his share's, or one for each of them with the same thing.)
	local function times(what: any): number
		local n = if SAME_AS_ONE and c and c.same and what ~= nil then c.same[what] or 1 else 1
		return math.max(1 / share, n)
	end
	local w = o.spec.g
	if w and UNROLLED[w.kind] and o.nextShot ~= tac.paceShot then
		local k = times(w)
		if k > 1 and o.nextShot > t then
			o.nextShot = t + (o.nextShot - t) * k
		end
		tac.paceShot = o.nextShot
	end
	if tac.nextNade ~= tac.paceNade then
		local k = times(if tac.throws then "thrown" else nil)
		if k > 1 and tac.nextNade > t and tac.nextNade < math.huge then
			tac.nextNade = t + (tac.nextNade - t) * k
		end
		tac.paceNade = tac.nextNade
	end
	if tac.lanceAt and tac.lanceAt ~= tac.paceLance then
		local k = times(if tac.role == "lance" then "lance" else nil)
		if k > 1 and tac.lanceAt > t then
			tac.lanceAt = t + (tac.lanceAt - t) * k
		end
		tac.paceLance = tac.lanceAt
	end
end

-- His place `to` after someone, moved off any officer of another truck who's within SPREAD of it
-- (CopTiers keeps him off his own truck's): two trucks' officers don't stand in one another.
function Squads.spread(o: any, to: Vector3): Vector3
	local tac = o.tac
	if not Squads.PAIRS or not tac.role or (tac.role == "lance" and not tac.onGun) then
		return to
	end
	local K = T.K
	for _, x in K.officers do
		if x.unit ~= o.unit and x.target == o.target and x.tac and x.tac.role and K.canTask(x) then
			local off = flat(to - x.root.Position)
			local gap = off.Magnitude
			if gap < SPREAD then
				to += (if gap > 0.1 then off.Unit else Vector3.xAxis) * (SPREAD - gap)
			end
		end
	end
	return to
end

-- A heist ---------------------------------------------------------------------------------------------

function Squads.bind(kit: any)
	T = kit
end

function Squads.clear()
	S.night += 1
	S.pairing, S.extra = nil, false
	S.more, S.had = false, false
	S.light = LIGHT_SPARE
	table.clear(S.cans)
	table.clear(S.canAt)
	table.clear(S.shares)
	table.clear(S.lancers)
end

-- Five times a second (CopTiers' loop): a response over, and its own state starts again; a lancer
-- who's after nobody any more puts his gun away.
function Squads.tick()
	if not T then
		return
	end
	local K = T.K
	local t = K.now()
	if next(T.resp.units) ~= nil then
		S.had = true
	elseif S.had then
		S.had, S.more = false, false
		S.light = math.max(S.light, LIGHT_SPARE)
	end
	for o in S.lancers do
		local tac = o.tac
		if o.state == "Dead" or not o.model.Parent then
			S.lancers[o] = nil
		elseif tac.onGun and o.state ~= "Pursue" then
			tac.idleAt = tac.idleAt or t
			if t - tac.idleAt > LANCE_IDLE then
				toLance(o, t)
			end
		else
			tac.idleAt = nil
		end
	end
end

-- Debug ------------------------------------------------------------------------------------------------
--   night career squads            the switches, every unit out (its tier, which of a pair it is, its
--                                  crew's guns), your share of a police round's chance, the cans up
--   night career squads "loadouts off" | "pairs off" | "smoke off" | "lancers off" | "throws off"
--                                  that switch, off or on, from here (a truck already outfitted keeps
--                                  what it has)
--   night career squads more       the two regular cars more, now, to where you stand
--   night career squads "flame 12 on"   FLAME_BURN and FLAME_FLOOR, from here, for officers already out too
--   night career squads "seed 12"  the next response's seed (the next truck outfitted is its first)
--   night career squads "sample 5 12"   what a tier 5 response with seed 12 carries, and sends nothing
function Squads.debug(d: { [string]: any })
	d.squads = function(player: Player, arg: any): string
		local K = T.K
		local a = string.lower(tostring(arg or ""))
		local what, how = string.match(a, "^(%a+)%s*(%a*)")
		local names = {
			loadouts = "LOADOUTS_V2",
			pairs = "PAIRS",
			smoke = "SMOKE_SCREEN",
			lancers = "LANCER_SWITCH",
			throws = "SUPER_THROWS",
		}
		local n1, n2 = string.match(a, "^%a+%s+(%d+)%s*(%d*)")
		if what and names[what] and (how == "on" or how == "off") then
			(Squads :: any)[names[what]] = how == "on"
		elseif what == "flame" and n1 and guns.FlamethrowerV2 then
			local row = guns.FlamethrowerV2
			row.burn = tonumber(n1) or row.burn
			local floor = string.match(a, "(%a+)%s*$")
			if floor == "on" or floor == "off" then
				row.patch = floor == "on"
			end
			return string.format(
				"the police flamethrower: %d hp a second in its stream, its floor fire %s",
				row.burn,
				if row.patch then "on" else "off"
			)
		elseif what == "seed" and n1 then
			S.seed = math.clamp(tonumber(n1) or 1, 1, SEEDS)
			return "the next response's seed: " .. tostring(S.seed)
		elseif what == "sample" and n1 then
			local tier = tonumber(n1) or 0
			if not LIST[tier] then
				return "tiers 3 to 5"
			end
			local seed = math.clamp(tonumber(n2) or rng:NextInteger(1, SEEDS), 1, SEEDS)
			local first = seats(tier, 1, draw(tier, seed, {}))
			local have = {}
			for _, m in first do
				have[m.gun] = true
			end
			local out = {}
			for _, list in { first, seats(tier, 2, draw(tier, seed + 1, have)) } do
				local names2 = {}
				for _, m in list do
					table.insert(names2, m.gun .. (if m.alt then "/" .. m.alt else ""))
				end
				table.insert(out, "[" .. table.concat(names2, " ") .. "]")
			end
			return string.format("tier %d seed %d: %s", tier, seed, table.concat(out, " "))
		elseif what == "more" then
			local r = K.rootOf(player)
			if not r then
				return "no character"
			end
			S.extra = true
			local ok, sent = pcall(K.dispatch, r.Position, "backup", player)
			S.extra = false
			return if ok and sent then "two regular cars more are on their way" else "none sent: " .. tostring(sent)
		end
		local rows = {}
		for _, u in K.units do
			local v = u.vehicle
			if not u.station and v and u.state ~= "Done" then
				local list = {}
				for _, m in v.crew do
					table.insert(
						list,
						(if m.dead then "-" else "") .. tostring(m.gun) .. (if m.alt then "/" .. m.alt else "")
					)
				end
				table.insert(
					rows,
					string.format(
						"#%d tier %d %s%s %s %d/%d%s [%s]",
						u.id,
						tierOf(v),
						if v.half == 2 then "second" else "first",
						if u.mate then " of #" .. tostring(u.mate.id) else "",
						u.state,
						T.alive(v),
						#v.crew,
						if v.seed then " seed " .. tostring(v.seed) else "",
						table.concat(list, " ")
					)
				)
			end
		end
		local on = 0
		for o in S.lancers do
			if o.tac.onGun then
				on += 1
			end
		end
		local c = S.shares[player]
		Squads.crowd(player)
		c = S.shares[player] or c
		return string.format(
			"LOADOUTS_V2 %s (SUPER_THROWS %s) · PAIRS %s · SMOKE_SCREEN %s · LANCER_SWITCH %s · your share of a police round: %.2f (%d on you, the largest crew %d) · %d cans up · lancers with the gun out: %d · cars more for tiers 1 and 2: %d · the two regular cars more: %s · %s",
			tostring(Squads.LOADOUTS_V2),
			tostring(Squads.SUPER_THROWS),
			tostring(Squads.PAIRS),
			tostring(Squads.SMOKE_SCREEN),
			tostring(Squads.LANCER_SWITCH),
			if c then c.share else 1,
			if c then c.n else 0,
			if c then c.base else 0,
			#S.cans,
			on,
			S.light,
			if S.more then "came" else "not yet",
			if #rows > 0 then table.concat(rows, " · ") else "no unit out"
		)
	end
	local sub = d._career
	if type(sub) == "table" then
		sub.squads = d.squads
	end
end

return Squads
