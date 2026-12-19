-- ModuleScript → Server.Nights.Career.Ram
-- What a car does to what it's driven into (docs/CAREER.md; 2026-12-13, the lead: "hitting light
-- poles or mail boxes with a car should break them and remove the light source", "when i drive a
-- car into any building, it should break it the part of the building it smashed in", "if i ram a
-- car into the gas pumps of a gas station of course it should explode"). FreeCar asks, of every
-- solid part its body meets at 6 mph or more (FreeCar.onKnock; any FreeCar: the job's, a stolen
-- one, a police car driven off, one rolling on with nobody at the wheel), and this answers, by the
-- first of these that fits. Numbers: Shared.Vehicles.Wreck.Knock. Whose doing: the driver, or
-- whoever jumped out of it (FreeCar's driverOf).
--   • Street furniture: a street lamp, a park lamp, a landmark's lamp post ("Lamp"), a yard's
--     mailbox ("Mailbox"), a street sign, a crossing sign, a For Sale board ("Sign"), a trash can
--     ("Bin"), a park bench ("Bench", 2026-12-18, the owner: "the car should break benches as
--     well"; Shared.Vehicles' BENCHES_BREAK). The town's builders put each in one Model tagged "CareerBreakProp", attr Prop its
--     kind (Neighborhood/Parts.breakable). Standing as built, on a job, met at Knock.Speed or
--     more: it's knocked down. The whole prop is welded into one piece, let go and thrown ahead
--     of the car and to the side it was on, toppling the way the car's going: debris on real
--     physics (the server's), anchored where it lies once it's come to rest (REST_AFTER s in,
--     under REST_SPEED) or after SETTLE s; at most LOOSE_MAX props in the air at once (the oldest
--     is settled early: anchored if it's about down, else hidden), and one fallen out of the
--     world is hidden. Every car drives through what's down (FreeCar.through). The car pays
--     Knock[kind]: a share of its speed, a lamp post much the most, and no wear (2026-12-14, the
--     owner: "it should do no damage to the car"; with Shared.Vehicles' SOFT_WEAR on, a little
--     wear too, as it was); it's never a crash into something solid, so it can't blow the car.
--     A lamp's light goes with it for the night: every Light in it off, its neon lens dark glass,
--     its head off the town's list of lit spots (out.StreetLights) and marked Dead (client
--     Career/World: no flicker, no buzz; nothing else ever switches a street lamp).
--     Whole again: a new town's built after every heist; one that's kept gets every prop put back
--     as it stood at 7 AM and at the next job's start (after Demolish, which may have moved the
--     debris since).
--   • A bin is the one that's loose (2026-12-13, the lead: "having garbage cans be movable would
--     also be nice, like if you walk into them they move"). Every "Bin" in the town is taken as
--     built (adopt: at init, and each new town): one piece (its biggest solid part is all of it
--     that collides, the rest welded on and massless), BIN_PLASTIC light, and asleep: anchored,
--     as it always was, so it costs nothing and can't drift, sink or be nudged. A body walking
--     into it (its root's Touched: a player's, a resident's, an officer's, a creature's with a
--     Humanoid) lets it go: unanchored, real physics, and it's shoved along, rocked or tipped
--     over. Its physics are the pusher's client's (theirs till BIN_HOLD s after their last touch,
--     then the next player's to touch it; the server's when nobody's: a resident's shove, a
--     throw), so it moves under their feet at once and everybody sees it. BIN_REST s lain still
--     with no player within BIN_KEEP studs (leaning on it, it must still give), or SETTLE s after
--     its last touch, it's asleep again where it lies; fallen out of the world, back where it was
--     built. Once it's been moved, paths go through it (a PathfindingModifier: nobody's walled in
--     by one, they walk into it and it gives). It's never down: a car that meets one (wherever
--     it's been shoved to, on its feet or not) throws it as it always did, at the same cost and
--     with the same sound, and cars are through it till it's lain still; then it's a loose bin
--     again. A blast's (Demolish's: no touches) is debris till the morning, as ever. Back where
--     they were built, asleep, at 7 AM and at the next job's start.
--   • Drums, barrels and crates are loose the same way (LOOSE_CLUTTER, 2026-12-14, the owner:
--     "ideally the barrels or crate near the truck as well as trash cans can be moved over, like
--     so if i hit them with my car it wont do any damage to my car either"). The drum, the barrel
--     and the crate by the truck's tarp on a job (Career/Parked), the lay-by's drum
--     (Neighborhood's extras) and the drums and crates in base camp's yard (Base's clutter) are a
--     "Barrel" or a "Crate" to Parts.breakable, and all a bin is: asleep as built, let go by a
--     body walking into them and shoved along, thrown by a car on a job at Knock.Speed or more
--     (Knock.Barrel / Knock.Crate: a share of its speed and, as a bin, no wear), cars through them
--     till they've lain still, and home again at 7 AM and the next job's start. Their own weight
--     (LOOSE_KIND), throw (FLING) and sound (CRUNCH). What's loose and stood on one that's let go
--     (base camp's crate on two others) is let go with it. Not the bat's or the axe's to throw
--     (BLOWN is as it was). They were scenery: anchored, and to a car a wall that cost it a
--     crash's wear (and at 40 mph the car).
--     And with LOOSE_CLUTTER nothing that's loose, a bin either, is ever a wall to a car on a job
--     (they "can be moved over"). Under Knock.Speed it's shoved: let go, heard as a body's bump
--     is, cars through it, at no cost (FreeCar asks that slowly only with Vehicles' BACK_OUT on;
--     off, a slow car is stopped by one, unhurt, as a bin always stopped it). And ploughed: while
--     one a car threw or shoved is in that car's body (it lands a stud or two on and the car
--     runs it down; the car's body, carried by rigid aligns, pushed nothing, and under
--     Shared.Vehicles' CAR_QUICK spring it's not to be counted on), it's carried along and out by
--     the side it's nearer (PLOUGH), and it's not a wall again till it's out.
--   • A blow (2026-12-13, the lead: "it'd also be funny if we could smash mail boxes with like our
--     bat or smash trash cans with our bat too"): the bat (server Items.batProp: the nearest one
--     in front within its reach, nothing solid between, once nobody and no glass took the swing)
--     or the axe (Career/Tools: the one its ray meets) on a mailbox or a bin, standing, on a job.
--     It's thrown the way they swung as by a car going BLOW studs/s, with a car's crunch, and
--     heard BLOW_NOISE studs off (Noise "Bonk", theirs). A mailbox is down for the night, as one
--     a car took; a bin's a loose bin still, to hit again. Lamps and signs don't give to a blow.
--   • A fuel pump (Career/Pumps, tag "CareerPump"): met at Knock.Pump or more it goes up there
--     and then (Pumps.blow: the shot-out pump's blast, the forecourt after it), and the car,
--     which it doesn't give way to, takes the blast as any car takes one (Career/Wrecks).
--   • A car that's no FreeCar and has hp of its own: a police car that's still the police's (tag
--     "CareerPoliceCar": server/Gun's carHit, what a weapon's reaches it by) and a rusty old one
--     (Career/Wrecks.hurtOld). Hit at Car.CrashSpeed or more against it, it takes a crash's wear
--     for how hard, Knock.RamMin at the least, once in COP_GAP s a car; out of hp it goes up by
--     its own rules, and the car that hit it takes that blast as any. It's a wall to that car,
--     as ever. (Car against car, both FreeCars, is FreeCar's own: resolvePairs.)
--     Since 2026-12-18 (Shared.Vehicles' RAM_HURTS_CARS, Knock.RamHurts; the owner: "if it
--     crashes hard into another car it does that other car damage, and that other car can
--     explode, any of the other cars in the game"): only a car with a player at its wheel (or
--     one they jumped out of), and only going Knock.RamHard or more against it; the wear is
--     that player's attack on it, handed over as a weapon's is (server/Gun.carHit: a police
--     car's carHurt, an old car's hurtOld, which Shared.Vehicles' ONLY_ATTACKS had refusing a
--     car driven into it). Slower, or with nobody's hand in it, nothing. Off: as above.
--   • A building (what Career/Demolish calls one: the town's houses and landmarks, their fences,
--     porches and garages with them): met at Knock.Wall or more against the face, the part it
--     met breaks: Demolish.blast, a bite (no blast), centred Knock.Back behind where the body met
--     it at the body's middle height so the pieces go in ahead of the car, the car's half width +
--     Knock.Reach round, Knock.Parts pieces at the most, flung Knock.Force as hard as a fireball
--     flings them, all three growing with the speed up to Knock.WallFast. If the part the car met
--     came loose the car goes on through it with Knock.WallSlow of its speed gone and a crash's
--     wear for how hard it went in, and it's no crash into something solid. If it stayed (a
--     foundation, a safe, a steel door, boards: what Demolish never moves), it's a wall, and the
--     crash rules stand, going up at speed included. One hit is one bite's worth of pieces:
--     what's still in the body's way gets up to Knock.Bites bites out of the same count, at no
--     more cost; then nothing for Knock.Again s from the first (a car grinding on into a house
--     chews it a bite at a time). A building's piece that's loose already (in the air, coming
--     down) is no wall to a car at all.
--   • What takes no wear off the car (isSoft; 2026-12-14, the owner: "fences included", "and
--     whatever other small objects you can run thru"; Shared.Vehicles' SOFT_WEAR on: as it was,
--     all of it below costs what a wall costs). The street furniture above; a fence (isFence: a
--     yard's rails, chain link and boards, the old house's split rails and gate, the field's, base
--     camp's and the lobby's chain link); a hedge, anywhere; and the little things that stand in
--     a yard or a landmark's grounds (isLittle: one part under LITTLE studs the longest way, or
--     no thicker than THIN, a tree's trunk never: a sofa, a mattress, bin bags, a planter, an ice
--     chest, a gate pier, a price sign and its legs). In a building's lot on a job the fence, the
--     hedge and the little things break and are driven through as before, with the speed a hit
--     costs and none of its wear: a hit's wear is paid at the first thing it meets that's none of
--     them, the house's wall behind the fence. Any of them that's a wall to a car (the field's
--     fence, the park's hedge and the chain link always; the rest off a job, or met too slowly to
--     give) stops it as a wall does, bounce and bang, but takes nothing off it and can't blow it
--     (FreeCar.onSoft). Glass, a pump, a car and a rich lot's brick wall are never soft. What
--     happens to the thing hit is as it was.
--   • A hedge (2026-12-15, the owner: "for some reason we cant run the car thru a bush fence LOL,
--     fix that"; Career/Hedges, its THROUGH): anywhere, on a job or off, at any speed, it's no
--     wall to a car. The car's shape is cut out of it and stays cut till the town's put back;
--     it costs a tenth of the car's speed and no wear, and it's asked before anything below.
--     Off: a hedge is what the rules above made it (the park's a wall always, a yard's and a
--     landmark's passed through on a job and left standing).
--   • And it's heard at half (2026-12-14, the owner: "the car crash shound effect should be like
--     cut by half when we hit like a pole or sign or mailbox or something light, obv if we go into
--     a building than that's different"; Shared.Vehicles' QUIET_LIGHT_CRASH, read as
--     Wreck.LightCrash, a share of the volume; off, the share is 1). A car into any of the same
--     list (isSoft): the thing's own crunch as it goes down (CRUNCH), a fence's or a little
--     thing's splintering (Demolish's bite, opts.volume), and the car's own crash or knock
--     (FreeCar: onKnock's fifth answer, and what it's stopped by, onSoft). The bat's and the axe's
--     blow on a mailbox or a bin, a building's wall and everything else: as loud as ever.
--   • Backing out (2026-12-14, the owner: "if i crash into a building, ideally i want it so i can
--     back up, i dont see why i would be stuck sometimes"; Shared.Vehicles' BACK_OUT, read as
--     Knock.BackOut). Seen in Studio, 24 runs into 12 houses: 2 of the 19 that got in couldn't
--     reverse out (with these rules: 0 of 24), and the debris cost some a crash's wear (a wall's
--     chunk 21 hp, a door's plank 25) where a wall costs 1. Three things did it, and each has its
--     rule here. FreeCar asks at any speed now (a standstill's first push too), and of a wheel as
--     of the body.
--       1. What the hit brought down. A wall's chunks and a door's planks (Demolish's
--          CareerRubble, Tools' CareerDebris: isDebris) and a building's piece that's come off,
--          in the air or lying where it settled (Demolish.fallen), are no wall to a car at any
--          speed and no ground to its wheels: driven through, for nothing. (Under 6 mph they were
--          walls; a wall's chunks, which are nobody's building, at any speed, and a crash.)
--       2. A ledge. Something of a building's under a wheel that's too tall for it to climb (a
--          porch, a floor's edge, a casing, a fallen roof) stopped the car as a wall does, a
--          crash and its wear, at 40 mph the car. It's asked like anything the body meets (`into`
--          the car's whole speed): debris gives by 1, what stands gives as a wall does, by the
--          speed, and then the wheel's on what's under it.
--       3. Inside. A car's in a building from the moment any of it gives to it till it's
--          Knock.BackClear studs from where it last went through some (FreeCar's `inside`). There
--          a wall gives at a crawl too, and sideways on (no Knock.Wall, no Knock.WallInto): the
--          bite at its smallest, the part passed and solid again as ever, at no cost and unheard
--          but for the splintering; and a standing prop, the bin it threw on the way in, is
--          knocked at any speed. FreeCar breaks glass at a crawl there as well. A floor under it
--          is still a floor. Off a job, and outside, a crawl's a crawl: a wall's a wall.
--   • A clean break (2026-12-14, the owner: "when i try to drive my car into a house, sometimes
--     it doesnt break in as cleanly as i expect and some pieces remain, im guessing the
--     foundation, but still, i want a nicer breaking experience, like by breaking i mean smashing
--     into a home with my car"; Shared.Vehicles' CLEAN_BREAK, read as Knock.CleanBreak; off, all
--     of this is as the bullets above have it). Seen in Studio, 22 rams with it off (a poor, a
--     middle and a rich house, the mansion, a shop, a garage; 14 to 45 mph; square on, aslant, at
--     a corner, a window, a door), one of them clean: in 12 the bed or the fridge behind the
--     wall, a band of the wall or a shop's display case was left standing in the car's outline
--     (and a mullion upright in the shop front's gap), and in 6 the gap wasn't open to the
--     car's height; at the poor and the middle house, 13 of 13, the car was through the floor,
--     down at lawn height, and at the house with a basement it fell in, 3 of 3, and blew up
--     there once; a television in its way was a wall, 2 crashes; and one in at 45 mph went up
--     on a window on its way out. (And 5 stopped dead on whoever was in the room: Shared.Vehicles'
--     RUN_DOWN.) With both on, the same 22: all clean. What a hit does now:
--       1. The hole is the car's shape (Demolish's punch, opts.punch): a box on the car's own
--          line from where its body met the wall, Knock.HoleSide wider than the car each side,
--          from Knock.HoleUnder under it to Knock.HoleTop over its roof, and deeper the more
--          aslant the wall's met. A wall band in it is cut, however long: that stretch goes to
--          pieces thrown in the car's way at its speed, and the band stands on either side (and
--          over the hole, where it's a storey high: a garage's wall, a mullion, a porch's post).
--          Whatever else is in the box goes with it: sill, casing, pane, a bed, a fridge, the
--          store's models and a long low table too, which nothing moved before. Knock.HoleParts
--          parts and Knock.HoleBites punches a hit, not Knock.Parts and Knock.Bites: the hole's
--          the same at 15 mph as at 45.
--       2. A floor is never gone through (isFloor, FreeCar.onFloor: Demolish.floor, a
--          foundation, a ground floor's slab, a porch, a garage's floor). The car's body rides
--          over its edge and a wheel climbs it, Knock.FloorLift more than it climbs anything
--          else, and from as far down again as the wheel is under the town's ground (the ground
--          dips to a basement house's wall); and going up it is no hard landing, nor is going
--          up anything else in a building the car's broken into (FreeCar's `inside`: a fallen
--          jamb along the slab's edge cost 16 hp backing out over it). It used to be
--          passed, like anything Demolish leaves: the car went in through the foundation and
--          stood in the room sunk to its sills, or, at a house with a basement, fell into it.
--       3. A house's window in the way goes with the wall round it (onKnock: it was a wall, and
--          a crash, where the body met the pane before the wall, its sill being over the bonnet
--          and under FreeCar's look ahead). And met at 40 mph or more it doesn't blow a car
--          with someone at the wheel, as a wall doesn't (FreeCar's smashAhead): the look ahead
--          meets a pane from the floor inside, so a car that had gone through a house went up
--          on the window it came to on its way out. A storefront's pane is FreeCar's still, the
--          blast at 40 mph with it; but once it's broken the shop front's punched as a wall is
--          (shopFront): the mullions either side and the next panes, which the car was through
--          as through ghosts.
--       4. Loot in the way is knocked on ahead of the car (Handling.knock, Knock.LootCarry of
--          its speed), for nothing; it was a wall, and a crash. Under Knock.Speed, outside a
--          building the car's broken into, it's a wall still.
--     What's as it was: at a crawl a wall's a wall (Knock.Wall, Knock.WallInto); what Demolish
--     never moves is never moved (a foundation, a safe, a steel door, boards, a tree), and is
--     passed as before if it isn't a floor; a roof and an upper floor come down only by the
--     cave-in's rules, as after any bite; the speed and the wear a hit costs; a storefront's
--     glass, and any glass to a runaway.
--   Ram.blowable(part) -> boolean · Ram.blow(part, by, from, look) -> boolean   (the axe's)
--   Debug: `night prop` (how many of each kind, whole and down, the bins let go, and the nearest)
--   · `night prop break` (the nearest one standing goes down, thrown the way you face; on a job;
--   a bin's thrown, and a bin still) · `night ram` (the last wall a car broke: how fast, how many
--   pieces, how fast it came out) · `night ram hp [percent]` (the nearest car you're not in: that
--   much hp left, 5 if not said) · `night ram pump` (the nearest whole pump, as if a car had hit
--   it; on a job) · `night ramcar <car|cop|old|bench> [studs/s]` (the crew's car, you at the wheel,
--   sent into the nearest of those: what it had and has, what the car has) · `night prop "break
--   Bench"` (the nearest standing one of a kind) · `night drive "<throttle> <steer> <seconds> [x z heading]
--   [straight]"` (the crew's car driven by the test for some seconds: how fast it got, on what, how
--   tight it turned) · `night ramat "<x> <z> <tx> <tz> [studs/s]"` (the crew's car set down at one
--   place and sent at another: how fast it went in, where it stopped, what the hit broke).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Net)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)

local Ram = {}

local K = Vehicles.Wreck.Knock
local TAG = "CareerBreakProp" -- (Neighborhood/Parts.PROP_TAG)
local LAMP_TAG = "CareerStreetLight" -- a street lamp's head (out.StreetLights; client Career/World)
local PUMP_TAG = "CareerPump" -- (Career/Pumps)
local COP_TAG = "CareerPoliceCar" -- (Career/Police.TAG)
local LOOSE_MAX = 12 -- props in the air at once
local NEAR_REST = 4 -- studs/s: past LOOSE_MAX, one this slow is anchored where it is, a faster one hidden
local SETTLE = 8 -- seconds: whatever's still loose is anchored where it is
local REST_AFTER = 1.2 -- seconds in before one at rest counts as down
local REST_SPEED = 0.8 -- studs/s (and that many radians a second)
local TICK = 0.25
local MAX_FLING = 70 -- studs/s, at the most
local COP_GAP = 0.5 -- s between two hits on police cars by one car
local DARK = Color3.fromRGB(38, 36, 34) -- a dead lamp's lens
-- How each kind's thrown: `carry` of the car's speed along its way, `up` studs/s (and upPer more
-- a stud/s of the car's), toppling at `spin` rad/s. (A lamp post is heavy: it goes over ahead of
-- the bonnet. A bin's kicked down the road.)
local FLING = {
	Lamp = { carry = 0.9, up = 5, upPer = 0.05, spin = 2.2 },
	Mailbox = { carry = 1.1, up = 11, upPer = 0.12, spin = 6 },
	Sign = { carry = 1.0, up = 9, upPer = 0.1, spin = 5 },
	Bin = { carry = 1.25, up = 13, upPer = 0.15, spin = 7 },
	Barrel = { carry = 1.1, up = 9, upPer = 0.1, spin = 6 }, -- (a drum: it's bowled over and rolls)
	Crate = { carry = 0.95, up = 7, upPer = 0.08, spin = 4 }, -- (heavier: shunted on, tumbling)
	Bench = { carry = 1.0, up = 14, upPer = 0.12, spin = 5.5 }, -- (long and low: lifted enough to go over)
}
-- How it sounds, where it stood: { sound, volume, speed } each (sounds the game has).
local CRUNCH: { [string]: { { any } } } = {
	Lamp = { { "CareerSafeBlown", 0.9, 0.85 }, { "CareerGlass2", 0.5, 1.15 } },
	Mailbox = { { "CareerDoorBreak", 0.7, 1.3 }, { "CareerClank", 0.6, 0.8 } },
	Sign = { { "CareerClank", 0.9, 0.7 } },
	Bin = { { "Locker", 0.6, 1.25 } },
	Barrel = { { "Locker", 0.7, 0.8 }, { "CareerClank", 0.5, 0.6 } },
	Crate = { { "PropBump", 0.9, 0.75 }, { "CareerDoorBreak", 0.35, 1.5 } },
	Bench = { { "CareerDoorBreak", 0.6, 1.1 }, { "PropBump", 0.7, 0.7 } },
}
-- A bin's plastic: density, friction, elasticity (and their weights). An empty wheelie bin: a
-- yard's weighs about 3, a fifth of whoever walks into it (the template's own plastic made it
-- 18, more than they do), so a shove moves it and it moves nobody; grippy enough to rock and go
-- over rather than skate, and to stop when it's let be; next to no bounce.
local BIN_PLASTIC = PhysicalProperties.new(0.12, 0.5, 0.15, 1, 1)
-- 2026-12-14, the owner: "ideally the barrels or crate near the truck as well as trash cans can be
-- moved over, like so if i hit them with my car it wont do any damage to my car either". The
-- drums, the barrel and the crates the builders call a "Barrel" or a "Crate" (the header) are loose
-- as a bin is: walked into they move, a car throws them aside and takes nothing for it.
-- false: they're nothing of this part's, whatever the builders call them: anchored scenery, and to
-- a car a wall like any other (a crash's wear, and at 40 mph it goes up), as they were.
local LOOSE_CLUTTER = true
-- What's loose as a bin is, and what each is made of: density, friction, elasticity (as
-- BIN_PLASTIC). An empty steel drum weighs about what a bin does (3); an empty crate about twice
-- that, still less than half of whoever leans on it.
local LOOSE_KIND: { [string]: PhysicalProperties } = {
	Bin = BIN_PLASTIC,
	Barrel = PhysicalProperties.new(0.3, 0.5, 0.2, 1, 1),
	Crate = PhysicalProperties.new(0.22, 0.6, 0.1, 1, 1),
}
local CLUTTER = { Barrel = true, Crate = true } -- (LOOSE_CLUTTER's kinds)
local PLOUGH = 12 -- studs/s out to the side, at the least, for what's loose and in a car's body (LOOSE_CLUTTER)
local PLOUGH_PER = 0.6 -- ...and this much of the car's own speed, if that's more
local PLOUGH_TRY = 0.9 -- seconds in there before it's tried the other way (something's beside the car)
local PLOUGH_ROLL = 2 -- studs/s: a car slower than this is stopped (out by its nose or tail will do)
local SHOVE_UP = 5 -- studs/s up as it's shoved: off the ground, so its grip doesn't hold it there
local BIN_REST = 0.5 -- seconds lain still before it's asleep (anchored where it lies)
local BIN_KEEP = 8 -- studs: not asleep with a player this near
local BIN_HOLD = 0.5 -- seconds its physics stay its pusher's after their last touch (two at it: no tug of war)
local BIN_WALK = 2 -- studs/s: a body going this fast (or meaning to walk) is on its way, not standing by
-- Walked into, asleep: { sound, volume, speed }, and not within that many seconds of its last touch.
local BIN_BUMP: { any } = { "PropBump", 0.4, 1.3, 2 }
-- A blow on a mailbox or a bin (the bat's, the axe's): thrown as by a car going BLOW studs/s the
-- way they swung, heard BLOW_NOISE studs off (the bat on a friend is 55, the axe into a door 90).
local BLOW = 36
local BLOW_NOISE = 60
local BLOWN = { Mailbox = true, Bin = true }
-- A fence's parts, by the names the builders give them and what they're put in (Neighborhood's
-- fence, chainlink and privacyFence in a house's Yard; its field's rails; Abandoned's FencePosts
-- and gate in its Grounds). Base camp's and the lobby's chain link is one Model, "Fence".
local FENCE_PART = { Post = true, Rail = true, Mesh = true, Boards = true }
local FENCE_IN = { Yard = true, Field = true }
local OLD_FENCE = { FencePost = true, Gate = true } -- (the old house's, in its Grounds)
local OLD_RAIL = 0.31 -- (its split rails have no name: a wooden beam no thicker than this, either way)
local LOT = { Yard = true, Grounds = true } -- what stands outside a building, on its lot
local LITTLE = 8 -- studs, the longest way: a part of a lot's smaller than this is a little thing
local THIN = 1 -- studs across, both ways: or one no thicker than this, however long (a sign's leg)
local HEDGE = "Hedge" -- (a rich yard's, the park's, a landmark's: Neighborhood, LandmarkKit.hedge)
local HARD = { Collider = true, Wall = true } -- never little: a tree's trunk, a brick wall's short run
-- Where what a hit brings down is put (Demolish's wall chunks, Tools' door wrecks and flung doors).
local DEBRIS = { CareerRubble = true, CareerDebris = true }

type Saved = {
	cf: CFrame,
	anchored: boolean,
	collide: boolean,
	touch: boolean,
	query: boolean,
	color: Color3,
	material: Enum.Material,
	transparency: number,
}
type Prop = {
	model: Model,
	kind: string,
	main: BasePart, -- its biggest solid part: what the rest is welded to
	home: CFrame, -- where that stood, as built
	state: string, -- "whole" | "loose" | "down" | "gone" (hidden)
	t0: number,
	saved: { [BasePart]: Saved }?,
	lights: { [Light]: boolean }?,
	welds: { Instance }?,
	heads: { BasePart }?, -- its lamp heads, off `lit` while it's down
	lit: { BasePart }?, -- (out.StreetLights as it was then: the list they go back on)
}
-- A bin (header): never down, so none of a Prop's states. Loose: let go, in `rolling` till it's
-- asleep again.
type Bin = {
	model: Model,
	root: BasePart, -- all of it that collides, and what's touched; the rest is welded to it
	parts: { BasePart },
	home: CFrame, -- where the root stood, as built
	loose: boolean,
	t0: number, -- when it was last touched or thrown
	still: number?, -- since when it's lain still
	owner: Player?, -- whose client has its physics (nil: the server)
	ownedAt: number, -- when they last touched it (the server: when it threw it)
	thru: boolean, -- cars are through it (thrown: till it's lain still)
	pass: Instance?, -- its PathfindingModifier (from the first time it's let go till it's home)
	stood: boolean, -- it's been let go once (`home` is where it stood then: a prop set down late)
	by: Model?, -- the car that last threw or shoved it (till it's asleep: plough)
	inAt: number?, -- since when it's been in that car's body
}
-- One hit on a building, a car: when its first bite was, how hard (0 at Knock.Wall .. 1 at
-- WallFast), the pieces left of it, the bites taken, and whether the car's paid for it: its speed
-- (`paid`, at the first thing met) and its wear (`wear`: at the first thing met that costs any).
type Hit = { t: number, k: number, left: number, bites: number, paid: boolean, wear: boolean }

local Game: any = nil
local out: any = nil
local ctx: any = nil
local FreeCar: any = nil
local inited = false
local gs = Net.gameState()
local rng = Random.new()
local props: { [Model]: Prop } = {}
local propOf: { [BasePart]: Prop } = {}
local loose: { Prop } = {} -- in the air, oldest first
local bins: { [Model]: Bin } = {}
local rolling: { Bin } = {} -- let go, not yet asleep again
local passed: { BasePart } = {} -- a building's parts cars were let through (till it's put back)
local hits: { [Model]: Hit } = setmetatable({}, { __mode = "k" }) :: any
local carAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- (hitCar: when it last hit one)
local lit: { [Model]: boolean } = {} -- pumps about to go (this frame)
local plain: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- (onKnock: just a wall)
local town: { houses: Instance?, marks: Instance? } = {}
local last: { [string]: any }? = nil -- (the last wall broken: `night ram`)
local acc = 0

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function groundY(): number
	local g = out and out.Ground
	return if typeof(g) == "number" then g else 2
end

local function lerp(range: { number }, k: number): number
	return range[1] + (range[2] - range[1]) * k
end

-- A crash's wear for going in at `into` (FreeCar's crashDamage).
local function crashWear(into: number): number
	local W = Vehicles.Wreck
	return math.max(0, into - W.CrashFree) * W.CrashMult
end

-- A fence's part (FENCE_PART and the rest, above).
local function isFence(part: BasePart): boolean
	local holder = part.Parent
	if not holder then
		return false
	end
	local name, into = part.Name, holder.Name
	if into == "Fence" or (FENCE_PART[name] and FENCE_IN[into]) then
		return true
	elseif into ~= "Grounds" or holder:FindFirstChild("FencePost") == nil then
		return false
	end
	return OLD_FENCE[name] == true
		or (
			name == "Part"
			and part.Material == Enum.Material.Wood
			and part.Size.X <= OLD_RAIL
			and part.Size.Y <= OLD_RAIL
		)
end

-- A little thing on a building's lot: a part under LITTLE studs the longest way, or no thicker
-- than THIN however long (a sign's leg, a flagpole), in its Yard or its Grounds (in a Model there
-- or not: a sofa, a mattress, bin bags, a planter). Never a tree's trunk (Nature's "Collider"),
-- however small the tree, nor a piece of a brick wall (HARD).
local function isLittle(part: BasePart): boolean
	local s = part.Size
	local long, short = math.max(s.X, s.Y, s.Z), math.min(s.X, s.Y, s.Z)
	if HARD[part.Name] or (long >= LITTLE and s.X + s.Y + s.Z - long - short > THIN) then
		return false
	end
	local x = part.Parent
	for _ = 1, 4 do
		if not x or x == workspace then
			return false
		elseif LOT[x.Name] then
			return true
		end
		x = x.Parent
	end
	return false
end

-- One of the pieces a hit brought down (DEBRIS: in one of those folders)?
local function isDebris(part: Instance): boolean
	local x = part.Parent
	for _ = 1, 3 do
		if not x or x == workspace then
			return false
		elseif DEBRIS[x.Name] then
			return true
		end
		x = x.Parent
	end
	return false
end

-- The Model tagged `tag` that `part` is in, if any.
local function tagged(part: Instance, tag: string): Model?
	local x = part.Parent
	while x and x ~= workspace do
		if x:IsA("Model") and CollectionService:HasTag(x, tag) then
			return x
		end
		x = x.Parent
	end
	return nil
end

-- The prop `part` is of (the Model the builders tagged), if it's one of this part's. A drum or a
-- crate with LOOSE_CLUTTER off is not: scenery.
local function isProp(model: Model): boolean
	return LOOSE_CLUTTER or not CLUTTER[model:GetAttribute("Prop")]
end

local function propModel(part: Instance): Model?
	local model = tagged(part, TAG)
	return if model and isProp(model) then model else nil
end

-- Street furniture ---------------------------------------------------------------------------------

local adoptOne: (m: Model) -> Bin? -- (Bins, below)

-- What's known of `model` (a tagged prop): taken as it stands, so only of one that stands as built
-- (start() takes them all, after everything's been put back).
local function know(model: Model): Prop?
	local known = props[model]
	if known then
		return known
	end
	local parts: { BasePart } = {}
	local main: BasePart? = nil
	local best = -1
	local bin = bins[model] or adoptOne(model) -- (let go, it's a bin still, wherever it's got to)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if not d.Anchored and not bin then
				return nil -- (torn loose already: Demolish's)
			end
			table.insert(parts, d)
			local vol = d.Size.X * d.Size.Y * d.Size.Z * (if d.CanCollide then 1 else 0.001)
			if vol > best then
				main, best = d, vol
			end
		elseif d.Name == "DemolishWeld" then
			return nil
		end
	end
	if bin then
		main = bin.root
	end
	if not main then
		return nil
	end
	local kind = model:GetAttribute("Prop")
	local p: Prop = {
		model = model,
		kind = if typeof(kind) == "string" and K[kind] then kind else "Sign",
		main = main,
		home = main.CFrame,
		state = "whole",
		t0 = 0,
	}
	props[model] = p
	for _, part in parts do
		propOf[part] = p
	end
	return p
end

-- Standing where it was built (not one a blast has moved, or put down somewhere else). A bin:
-- wherever it's been shoved to, on its feet or not, asleep or not (no touches: a blast's debris).
local function standing(p: Prop): boolean
	local m = p.main
	if bins[p.model] then
		return m.Parent ~= nil and m.CanTouch
	end
	return p.state == "whole"
		and m.Parent ~= nil
		and m.Anchored
		and (m.Position - p.home.Position).Magnitude < 0.1
		and m.CFrame.UpVector:Dot(p.home.UpVector) > 0.999
end

-- Is `part` one of the things that take nothing off a car (the header; FreeCar.onSoft's, and
-- ramWall's)? Street furniture, a fence, a hedge, a little thing on a lot. Never glass, a pump or
-- a car, whatever their size. (Asked only with Vehicles.Wreck.SoftWear off.)
local function isSoft(part: BasePart): boolean
	if propOf[part] or propModel(part) then
		return true
	elseif
		part:GetAttribute("CarSmash")
		or CollectionService:HasTag(part, "CareerWindow")
		or tagged(part, PUMP_TAG)
		or tagged(part, COP_TAG)
	then
		return false
	end
	local Wrecks = sibling("Wrecks")
	if Wrecks and typeof(Wrecks.oldCar) == "function" and (Wrecks.oldCar(part)) ~= nil then
		return false
	end
	return isFence(part) or isLittle(part) or part.Name == HEDGE
end

-- Bins -----------------------------------------------------------------------------------------------

-- The body `part` is of (a Model with a Humanoid: a player's, a resident's, a creature's), if it's
-- on its way somewhere: walking, or thrown. (Not one standing by: its sway would wake a bin it
-- stands against over and over.)
local function walker(part: Instance): Model?
	local m = part:FindFirstAncestorWhichIsA("Model")
	while m do
		local h = m:FindFirstChildOfClass("Humanoid")
		if h then
			local r = h.RootPart
			local going = h.MoveDirection.Magnitude > 0.1
				or (r ~= nil and r.AssemblyLinearVelocity.Magnitude > BIN_WALK)
			return if going then m else nil
		end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

-- A player within `reach` of `pos`?
local function playerNear(pos: Vector3, reach: number): boolean
	for _, player in Players:GetPlayers() do
		local c = player.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") and (r.Position - pos).Magnitude < reach then
			return true
		end
	end
	return false
end

-- Cars through `b` (it's been thrown), or meeting it again (it's lain still).
local function carsThrough(b: Bin, on: boolean)
	if b.thru ~= on then
		b.thru = on
		if FreeCar and typeof(FreeCar.through) == "function" then
			pcall(FreeCar.through, b.model, on)
		end
	end
end

-- `b`'s physics are `who`'s client's from now (nil: the server's). Only of one let go.
local function own(b: Bin, who: Player?)
	b.owner, b.ownedAt = who, os.clock()
	pcall(function()
		b.root:SetNetworkOwner(who)
	end)
end

-- `b` let go where it is: real physics till it's asleep again (step). And no wall to anybody's
-- path from here on, wherever it ends up.
local function letGo(b: Bin)
	b.t0 = os.clock()
	if b.loose then
		return
	end
	b.loose = true
	b.still = nil
	if not b.stood then
		b.stood = true
		b.home = b.root.CFrame -- (as it stands: a prop set down after it was taken, Parked's by the tarp)
	end
	table.insert(rolling, b)
	for _, part in b.parts do
		part.Anchored = false
	end
	-- (Whatever's loose, asleep and stood on it comes down with it: base camp's crate on two others.)
	for _, o in bins do
		if not o.loose and o.root.Parent then
			local d = o.root.Position - b.root.Position
			local reach = (o.root.Size.Magnitude + b.root.Size.Magnitude) / 2
			if d.Y > 0.5 and d.Magnitude < reach then
				letGo(o)
				own(o, nil)
			end
		end
	end
	if not b.pass then
		local pass = Instance.new("PathfindingModifier")
		pass.Name = "BinPass"
		pass.PassThrough = true
		pass.Parent = b.root
		b.pass = pass
	end
end

-- Asleep where it lies: anchored (nothing to simulate, nothing nudges it) till the next touch, the
-- server's again, and a wall to cars.
local function rest(b: Bin)
	local i = table.find(rolling, b)
	if i then
		table.remove(rolling, i)
	end
	b.loose, b.still, b.owner, b.by, b.inAt = false, nil, nil, nil, nil
	carsThrough(b, false)
	for _, part in b.parts do
		if part.Parent then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
			part.Anchored = true
		end
	end
end

-- Asleep where it was built (a job's start, 7 AM; one that's fallen out of the world).
local function sendHome(b: Bin)
	rest(b)
	local root = b.root
	if root.Parent and root.CFrame ~= b.home then
		-- (Where each part goes, then there: whichever way a weld between two anchored parts takes it.)
		local move = b.home * root.CFrame:Inverse()
		local to: { CFrame } = {}
		for i, part in b.parts do
			to[i] = move * part.CFrame
		end
		for i, part in b.parts do
			part.CFrame = to[i]
		end
	end
	if b.pass then
		b.pass:Destroy()
		b.pass = nil
	end
end

-- Something's touched `b`: a body walking into it lets it go, a player's to push.
local function touched(b: Bin, hit: BasePart)
	local body = walker(hit)
	if not body then
		return
	end
	local now = os.clock()
	local who = Players:GetPlayerFromCharacter(body)
	local woken = not b.loose
	local bump = woken and now - b.t0 > BIN_BUMP[4]
	letGo(b)
	if bump then
		Net.Event:FireAllClients("Sfx", BIN_BUMP[1], b.root.Position, {
			Volume = BIN_BUMP[2],
			PlaybackSpeed = BIN_BUMP[3] * rng:NextNumber(0.94, 1.06),
			RollOffMaxDistance = 60,
		})
	end
	if who then
		if b.owner == who then
			b.ownedAt = now
		elseif woken or now - b.ownedAt > BIN_HOLD then
			own(b, who)
		end
	elseif woken then
		own(b, nil)
	end
end

-- `car`'s body, flat: where it is and how big (its box is measured once: it doesn't change).
local carBox: { [Model]: { size: Vector3, off: CFrame } } = setmetatable({}, { __mode = "k" }) :: any
local carWas: { [Model]: { pos: Vector3, t: number, vel: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any

local function boxOf(car: Model): (CFrame, Vector3)
	local box = carBox[car]
	local pivot = car:GetPivot()
	if not box then
		local cf, size = car:GetBoundingBox()
		box = { size = size, off = pivot:ToObjectSpace(cf) }
		carBox[car] = box
	end
	return pivot * box.off, box.size
end

-- Is `b` in `car`'s body (seen from above)? And where, in the body's own space, with how far it
-- has to go to be out by a side (`dx`) and by the nose or the tail (`dz`).
local function inCar(b: Bin, car: Model): (boolean, Vector3, number, number)
	local cf, size = boxOf(car)
	local rel = cf:PointToObjectSpace(b.root.Position)
	local r = math.min(b.root.Size.X, b.root.Size.Z) / 2
	local dx = size.X / 2 + r - math.abs(rel.X)
	local dz = size.Z / 2 + r - math.abs(rel.Z)
	return dx > 0.1 and dz > 0.1 and rel.Y < size.Y / 2 + b.root.Size.Y / 2, rel, dx, dz
end

-- `b`, in the way of `car` at a crawl (going `vel`, flat): let go, the server's, and cars through
-- it; it goes the car's way, and plough has it out of the car's body. Heard as a body's bump is.
local function shove(b: Bin, vel: Vector3, car: Model)
	local now = os.clock()
	local bump = not b.loose and now - b.t0 > BIN_BUMP[4]
	letGo(b)
	own(b, nil)
	carsThrough(b, true)
	b.by = car
	b.root.AssemblyLinearVelocity = Vector3.new(vel.X, SHOVE_UP, vel.Z)
	if bump then
		Net.Event:FireAllClients("Sfx", BIN_BUMP[1], b.root.Position, {
			Volume = BIN_BUMP[2],
			PlaybackSpeed = BIN_BUMP[3] * rng:NextNumber(0.94, 1.06),
			RollOffMaxDistance = 60,
		})
	end
end

-- What's loose and in the body of the car that threw or shoved it (LOOSE_CLUTTER, the header):
-- carried along with the car and out by its nearer side, every frame it's in there.
local function plough()
	if not LOOSE_CLUTTER then
		return
	end
	local now = os.clock()
	for _, b in rolling do
		local car = b.by
		if not car then
			continue
		elseif not car.Parent or not b.root.Parent or not b.root.CanTouch then
			b.by = nil
			continue
		end
		-- (How fast the car's going: from where it was last frame.)
		local pos = car:GetPivot().Position
		local was = carWas[car]
		if not was then
			was = { pos = pos, t = now, vel = Vector3.zero }
			carWas[car] = was
		elseif now > was.t then
			local dt = now - was.t
			-- (A jump: it was put somewhere, not driven there.)
			was.vel = if dt < 0.5 and (pos - was.pos).Magnitude < 12 then (pos - was.pos) / dt else Vector3.zero
			was.pos, was.t = pos, now
		end
		local inside, rel, dx, dz = inCar(b, car)
		if inside then
			local cf = boxOf(car)
			local flat = Vector3.new(was.vel.X, 0, was.vel.Z)
			local dir: Vector3
			if flat.Magnitude < PLOUGH_ROLL and dz < dx then
				-- (A car that's stopped, and it's at its nose or its tail: out that way.)
				dir = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z) * (if rel.Z <= 0 then 1 else -1)
			else
				-- (Out of a rolling car's way: aside. Something beside the car on that side, a wall,
				-- the truck: the other way, turn about.)
				local side = if rel.X >= 0 then 1 else -1
				local since = b.inAt or now
				b.inAt = since
				if math.floor((now - since) / PLOUGH_TRY) % 2 == 1 then
					side = -side
				end
				dir = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z) * side
			end
			if b.owner then
				own(b, nil)
			end
			b.still = nil
			b.root.AssemblyLinearVelocity = flat
				+ dir * math.max(PLOUGH, flat.Magnitude * PLOUGH_PER)
				+ Vector3.new(0, b.root.AssemblyLinearVelocity.Y, 0)
		else
			b.inAt = nil
		end
	end
end

-- A bin, taken as built: one loose piece of light plastic, asleep where it stands. And all that's
-- loose as a bin is (LOOSE_KIND: a drum, a crate), of its own stuff. Nil for anything else.
function adoptOne(m: Model): Bin?
	local known = bins[m]
	if known then
		return known
	end
	local stuff = LOOSE_KIND[m:GetAttribute("Prop")]
	if not stuff or not isProp(m) or not m:IsDescendantOf(workspace) then
		return nil
	end
	-- (Its biggest solid part, as know()'s `main`.)
	local parts: { BasePart } = {}
	local root: BasePart? = nil
	local best = -1
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			local vol = d.Size.X * d.Size.Y * d.Size.Z * (if d.CanCollide then 1 else 0.001)
			if vol > best then
				root, best = d, vol
			end
		end
	end
	if not root then
		return nil
	end
	for _, part in parts do
		if part ~= root then
			part.CanCollide = false
			part.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Name = "BinWeld"
			w.Part0 = root
			w.Part1 = part
			w.Parent = part
		end
	end
	root.Massless = false
	root.CustomPhysicalProperties = stuff
	root.CanTouch = true
	local b: Bin = {
		model = m,
		root = root,
		parts = parts,
		home = root.CFrame,
		loose = false,
		t0 = 0,
		ownedAt = 0,
		thru = false,
		stood = false,
	}
	bins[m] = b
	root.Touched:Connect(function(hit: BasePart)
		touched(b, hit)
	end)
	return b
end

-- Every bin out there, taken as built (a new town's: the old one's went with it; and what's
-- loose besides, the header).
local function adopt()
	for _, m in CollectionService:GetTagged(TAG) do
		if m:IsA("Model") then
			adoptOne(m)
		end
	end
end

local function forget()
	table.clear(props)
	table.clear(propOf)
	table.clear(loose)
	local Hedges = sibling("Hedges")
	if Hedges and typeof(Hedges.forget) == "function" then
		Hedges.forget() -- (the hedges cars cut: gone with the town)
	end
	-- (The old town's bins went with it. What's loose and still out there, base camp's drums and
	-- crates, is kept, asleep where it was built: taken once.)
	for m, b in bins do
		if m:IsDescendantOf(workspace) then
			sendHome(b)
		else
			bins[m] = nil
		end
	end
	table.clear(rolling)
	table.clear(passed)
	table.clear(lit)
	table.clear(plain)
	last = nil
end

-- Every prop out there, as it stands.
local function scan()
	table.clear(props)
	table.clear(propOf)
	for _, m in CollectionService:GetTagged(TAG) do
		if m:IsA("Model") and m:IsDescendantOf(workspace) and isProp(m) then
			know(m)
		end
	end
end

-- Down for good where it is (`hide`: gone from sight too, one still flying or out of the world).
local function settle(p: Prop, hide: boolean)
	local i = table.find(loose, p)
	if i then
		table.remove(loose, i)
	end
	p.state = if hide then "gone" else "down"
	for part in p.saved or {} do
		if part.Parent then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
			part.Anchored = true
			if hide then
				part.Transparency = 1
				part.CanCollide = false
				part.CanQuery = false
			end
		end
	end
end

local function resting(p: Prop, now: number, speed: number): boolean
	local m = p.main
	return now - p.t0 > REST_AFTER
		and m.AssemblyLinearVelocity.Magnitude < speed
		and m.AssemblyAngularVelocity.Magnitude < speed
end

-- `p`, let go, thrown by something going `vel` (flat) that was at `from`: ahead of it and off to
-- the side it's on, up, and over the way that's going. Heard `at`, at `vol` of its crunch (1: a
-- blow's; a car's: Wreck.LightCrash, the header).
local function throw(p: Prop, vel: Vector3, at: Vector3, from: Vector3, vol: number)
	local main = p.main
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local speed = flat.Magnitude
	local dir = if speed > 0.1 then flat.Unit else Vector3.zAxis
	local right = dir:Cross(Vector3.yAxis)
	local side = math.clamp((main.Position - from):Dot(right) / 3, -1, 1)
	local f = FLING[p.kind] or FLING.Sign
	local k = rng:NextNumber(0.85, 1.15)
	local v = dir * math.min(speed * f.carry * k, MAX_FLING) + right * (side * math.min(speed, 40) * 0.3)
	main.AssemblyLinearVelocity = v + Vector3.new(0, f.up + math.min(speed, 60) * f.upPer, 0)
	-- (About up × dir: its top goes the car's way. And a little about itself.)
	main.AssemblyAngularVelocity = right * -(f.spin * k) + Vector3.new(0, rng:NextNumber(-1, 1) * f.spin * 0.4, 0)
	for _, s in CRUNCH[p.kind] or CRUNCH.Sign do
		Net.Event:FireAllClients("Sfx", s[1], at, {
			Volume = s[2] * math.clamp(0.6 + speed / 60, 0.6, 1.2) * vol,
			PlaybackSpeed = s[3] * rng:NextNumber(0.94, 1.06),
			RollOffMinDistance = 12,
			RollOffMaxDistance = 220,
		})
	end
end

-- `p` goes down: hit `at` by something going `vel` (flat), which was at `from`. Its light's out, it's
-- one loose piece, and it's thrown. `vol`: how loud, of its crunch (throw; nil: all of it).
local function knockDown(p: Prop, vel: Vector3, at: Vector3, from: Vector3, vol: number?)
	local model = p.model
	local main = p.main
	local bin = bins[model]
	if bin then
		-- (A bin's never down: let go if it wasn't, the server's to throw, and a loose bin still
		-- where it lands. Cars are through it till it's lain still.)
		letGo(bin)
		own(bin, nil)
		carsThrough(bin, true)
		throw(p, vel, at, from, vol or 1)
		return
	end
	local saved: { [BasePart]: Saved } = {}
	local lights: { [Light]: boolean } = {}
	local heads: { BasePart } = {}
	local welds: { Instance } = {}
	p.state = "loose"
	p.t0 = os.clock()
	model:SetAttribute("Broken", true)
	-- (The heads first: the client stops stuttering a lamp at its Dead, before its lens goes dark.)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and CollectionService:HasTag(d, LAMP_TAG) then
			d:SetAttribute("Dead", true)
			table.insert(heads, d)
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Light") then
			lights[d] = d.Enabled
			d.Enabled = false
		elseif d:IsA("BasePart") then
			saved[d] = {
				cf = d.CFrame,
				anchored = d.Anchored,
				collide = d.CanCollide,
				touch = d.CanTouch,
				query = d.CanQuery,
				color = d.Color,
				material = d.Material,
				transparency = d.Transparency,
			}
			if d.Material == Enum.Material.Neon then
				d.Material = Enum.Material.Glass
				d.Color = DARK
			end
			d.CanTouch = false
			if d ~= main then
				local w = Instance.new("WeldConstraint")
				w.Name = "RamWeld"
				w.Part0 = main
				w.Part1 = d
				w.Parent = d
				table.insert(welds, w)
			end
		end
	end
	p.saved, p.lights, p.welds = saved, lights, welds
	-- No lit spot here any more (Creatures reads the list as it is).
	local list = out and out.StreetLights
	if #heads > 0 and typeof(list) == "table" then
		for _, h in heads do
			local i = table.find(list, h)
			if i then
				table.remove(list, i)
			end
		end
		p.heads, p.lit = heads, list
	end
	for part in saved do
		part.Anchored = false
	end
	main.CanCollide = true
	pcall(function()
		main:SetNetworkOwner(nil)
	end)
	if FreeCar and typeof(FreeCar.through) == "function" then
		pcall(FreeCar.through, model, true)
	end
	throw(p, vel, at, from, vol or 1)
	table.insert(loose, p)
	local now = os.clock()
	while #loose > LOOSE_MAX do
		local old = loose[1]
		settle(old, not old.main.Parent or not resting(old, now, NEAR_REST))
	end
end

local function step(dt: number)
	plough()
	acc += dt
	if acc < TICK or (#loose == 0 and #rolling == 0) then
		return
	end
	acc = 0
	local now = os.clock()
	local floor = groundY() - 80
	for i = #loose, 1, -1 do
		local p = loose[i]
		local m = p.main
		if not m.Parent then
			table.remove(loose, i)
			p.state = "gone"
		elseif m.Position.Y < floor then
			settle(p, true) -- (out of the world)
		elseif now - p.t0 > SETTLE or resting(p, now, REST_SPEED) then
			settle(p, false)
		end
	end
	-- The bins let go: asleep again once they've lain still (or been let be SETTLE s) with no
	-- player by.
	for i = #rolling, 1, -1 do
		local b = rolling[i]
		local m = b.root
		if not m.Parent or not m.CanTouch then
			-- (Gone with its town, or a blast's debris now: Demolish's till the morning.)
			table.remove(rolling, i)
			b.loose = false
		elseif m.Position.Y < floor then
			sendHome(b) -- (out of the world)
		elseif
			now - b.t0 <= SETTLE
			and (m.AssemblyLinearVelocity.Magnitude >= REST_SPEED or m.AssemblyAngularVelocity.Magnitude >= REST_SPEED)
		then
			b.still = nil
		else
			local since = b.still or now
			b.still = since
			if b.by and LOOSE_CLUTTER and b.by.Parent and (inCar(b, b.by)) then
				b.still = nil -- (in the body of the car that threw it: plough's, and no wall yet)
			elseif now - since >= BIN_REST then
				carsThrough(b, false)
				if not playerNear(m.Position, BIN_KEEP) then
					rest(b)
				end
			end
		end
	end
end

-- Every prop back as it stood and lit (a town that's kept), every bin where it was built, and
-- cars meet what they were let through again.
local function restore()
	for _, p in props do
		local saved = p.saved
		if not saved then
			continue
		end
		for _, w in p.welds or {} do
			w:Destroy()
		end
		for part, s in saved do
			if part.Parent then
				part.Anchored = true
				part.AssemblyLinearVelocity = Vector3.zero
				part.AssemblyAngularVelocity = Vector3.zero
				part.CFrame = s.cf
				part.Anchored = s.anchored
				part.CanCollide = s.collide
				part.CanTouch = s.touch
				part.CanQuery = s.query
				part.Color = s.color
				part.Material = s.material
				part.Transparency = s.transparency
			end
		end
		for l, on in p.lights or {} do
			if l.Parent then
				l.Enabled = on
			end
		end
		local list = p.lit
		for _, h in p.heads or {} do
			if h.Parent then
				h:SetAttribute("Dead", nil)
				if list and not table.find(list, h) then
					table.insert(list, h)
				end
			end
		end
		p.saved, p.lights, p.welds, p.heads, p.lit = nil, nil, nil, nil, nil
		p.state = "whole"
		if p.model.Parent then
			p.model:SetAttribute("Broken", nil)
			if FreeCar and typeof(FreeCar.through) == "function" then
				pcall(FreeCar.through, p.model, false)
			end
		end
	end
	table.clear(loose)
	for _, b in bins do
		if b.model.Parent then
			sendHome(b)
		end
	end
	table.clear(rolling)
	for _, part in passed do
		if part.Parent and FreeCar and typeof(FreeCar.through) == "function" then
			pcall(FreeCar.through, part, false)
		end
	end
	table.clear(passed)
	table.clear(lit)
	table.clear(plain)
	last = nil
	-- (And every hedge a car cut is whole again: Career/Hedges.)
	local Hedges = sibling("Hedges")
	if Hedges and typeof(Hedges.restore) == "function" then
		local ok, err = pcall(Hedges.restore, FreeCar)
		if not ok then
			warn("[Career/Ram] the hedges weren't put back:", err)
		end
	end
end

-- Pumps and police cars ------------------------------------------------------------------------------

-- `pump` goes up, `by`'s doing (a car into it): next thing this frame, not in the middle of the
-- car's own step (its blast is the car's to take too).
local function blowPump(pump: Model, by: Player?)
	if lit[pump] or pump:GetAttribute("Blown") == true then
		return
	end
	lit[pump] = true
	task.defer(function()
		lit[pump] = nil
		local Pumps = sibling("Pumps")
		if Pumps and typeof(Pumps.blow) == "function" and pump.Parent then
			local ok, err = pcall(Pumps.blow, pump, by)
			if not ok then
				warn("[Career/Ram] a pump's blast failed:", err)
			end
		end
	end)
end

-- A car that's no FreeCar hit by `car` going `into` against it: a crash's wear, for its own hp to
-- take, `give`'s to hand it (next thing this frame: what goes up isn't the middle of the car's
-- step). Not under a crash's speed, and once in COP_GAP a car. With Knock.RamHurts (the header):
-- only `by`'s doing, and not under Knock.RamHard.
local RAM_WORD = "a car driven into it" -- (the hit car's own account: `night career carlog`)
local RAM_GAP = 1.5 -- s (Knock.RamHurts: one ram is one hit, however long the car's pressed against it)
local function hitCar(car: Model, into: number, by: Player?, give: (amount: number) -> ())
	local now = os.clock()
	local least = if K.RamHurts then K.RamHard else Vehicles.Car.CrashSpeed
	local gap = if K.RamHurts then RAM_GAP else COP_GAP
	if into < least or (K.RamHurts and not by) or now - (carAt[car] or 0) < gap then
		return
	end
	carAt[car] = now
	task.defer(give, math.max(crashWear(into), K.RamMin))
end

-- (server/Gun: what a weapon's reaches a police car by, Cops' carTarget.)
local function gun(): any
	local Gun = Game and Game.Gun
	if not Gun then
		local ok, g = pcall(require, ServerScriptService.Server.Gun)
		Gun = if ok and typeof(g) == "table" then g else nil
	end
	return Gun
end

-- Buildings ------------------------------------------------------------------------------------------

-- Loot a car's knocked on (K.CleanBreak): when, so the rest of its parts met the same moment don't
-- knock it again; and how fast it goes at the least.
local lootAt: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local LOOT_AGAIN = 0.5
local LOOT_LEAST = 14

-- One of the town's buildings' (Demolish's: Neighborhood.Houses and Landmarks)?
local function inBuilding(part: BasePart): boolean
	local houses, marks = town.houses, town.marks
	if not (houses and houses.Parent) or not (marks and marks.Parent) then
		local root = ctx and ctx.root
		local hood = root and root:FindFirstChild("Neighborhood")
		houses = hood and hood:FindFirstChild("Houses")
		marks = root and root:FindFirstChild("Landmarks")
		town.houses, town.marks = houses, marks
	end
	return (houses ~= nil and part:IsDescendantOf(houses)) or (marks ~= nil and part:IsDescendantOf(marks))
end

-- FreeCar's other question (onFloor): is `part` a building's floor, on a job? (The header's clean
-- break: a car's never through one. What a floor is: Demolish.floor, asked once a part.) And for
-- a wheel at `wheelY`, how much more it may climb to it: as far as the wheel's under the town's
-- ground (the ground dips to a basement's wall, and the floor's that much taller from down there).
local floors: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function isFloor(part: BasePart, wheelY: number?): (boolean, number)
	if not K.CleanBreak or not heist() then
		return false, 0
	end
	local known = floors[part]
	if known == nil then
		local Demolish = sibling("Demolish")
		known = inBuilding(part)
			and Demolish ~= nil
			and typeof(Demolish.floor) == "function"
			and Demolish.floor(part) == true
		floors[part] = known
	end
	return known, if known and wheelY then math.max(0, groundY() - wheelY) else 0
end

-- `car` into a building's `part`, met `at`, `into` against its face: Demolish's bite, where the
-- body met it, and the car's through. "Like going through butter and i can go in one way and out
-- the other" (the lead, 2026-12-13): going K.Wall or more, nothing of a building stops a car. What
-- the bite took is debris; what it left standing in the car's way (the bite's had its share, or
-- it's something Demolish leaves be: a floor's edge, a settled heap) is passed through all the
-- same, and solid again once the car's clear of it (solidLater). It costs K.WallSlow of the speed
-- and K.WallWear hp a hit, once: the speed at the first thing met, the wear at the first that
-- isn't a fence or a little thing on the lot (isSoft), so a hit that's all fence costs none. What
-- FreeCar's told (onKnock's): nil, it stays a wall (too slow).
local function solidLater(part: BasePart, car: Model)
	local function check(tries: number)
		if not part.Parent or not part.Anchored or not part.CanCollide then
			return -- (it went after all: debris, and FreeCar's own business)
		end
		local near = car.Parent ~= nil
			and (car:GetPivot().Position - part.Position).Magnitude < K.GhostClear + part.Size.Magnitude / 2
		if near and tries < 30 then
			task.delay(K.Ghost, check, tries + 1)
			return
		end
		if FreeCar and typeof(FreeCar.through) == "function" then
			pcall(FreeCar.through, part, false)
		end
	end
	task.delay(K.Ghost, check, 1)
end

local function ramWall(
	part: BasePart,
	car: Model,
	vel: Vector3,
	at: Vector3,
	into: number,
	by: Player?,
	inside: boolean?
): (number?, number?, number?, boolean?, boolean?)
	local Demolish = sibling("Demolish")
	if not Demolish or typeof(Demolish.blast) ~= "function" then
		return nil
	end
	-- (`inside`, the header's Backing out: in a building it broke into, whatever of it is in the
	-- car's way gives however slowly and however squarely it's met. `crawl`: it gave that way, and
	-- costs nothing.)
	local crawl = false
	if into < K.WallInto then
		-- A face that looks up (FreeCar gives those 0: the floor it's landing on) or one it's only
		-- sliding along: as ever. Let through, a ground floor would be no ground to its wheels.
		if not inside then
			return nil
		end
		crawl = true
	end
	local now = os.clock()
	local speed = vel.Magnitude
	local h = hits[car]
	if not h or now - h.t >= K.Again then
		if speed < K.Wall then
			if not inside then
				return nil -- (at a crawl a wall's a wall: parking against one, nosing up to a door)
			end
			crawl = true
		end
		-- A new hit: so many pieces, so far round and flung so hard, by how fast it's going.
		local k = math.clamp((speed - K.Wall) / (K.WallFast - K.Wall), 0, 1)
		-- (A clean break's hole is the car's shape at any speed: K.HoleParts, not by how fast.)
		local left = if K.CleanBreak then K.HoleParts else math.floor(lerp(K.Parts, k) + 0.5)
		h = { t = now, k = k, left = left, bites = 0, paid = false, wear = false }
		hits[car] = h
		last = { car = car.Name, speed = speed, into = into, parts = 0, bites = 0, paid = false, hp = 0 }
	end
	local l = last
	-- (Something light, a fence, a hedge, a little thing on the lot: heard at Wreck.LightCrash of
	-- what a wall is, its splintering and the car's crash both.)
	local light = isSoft(part)
	-- (A clean break's punches are the car's shape, each a few studs on from the last: more of
	-- them a hit, or the fifth thing in its way in a kitchen, the fridge, stood on in the hole.)
	if h.bites < (if K.CleanBreak then K.HoleBites else K.Bites) and h.left > 0 then
		-- (The body's box: how wide it is, and its middle's height, where the bite's centred.)
		local box, size = car:GetBoundingBox()
		local dir = if speed > 0.1 then vel.Unit else Vector3.zAxis
		local pos = Vector3.new(at.X, box.Position.Y, at.Z) - dir * K.Back
		h.bites += 1
		-- (A clean break, the header's: the hole's the car's own shape, on its own line, from where
		-- it met the wall. `square`: how squarely, 1 head on.)
		local punch = nil
		if K.CleanBreak then
			local mid = box.Position + dir * (at - box.Position):Dot(dir)
			punch = {
				cf = CFrame.lookAt(mid, mid + dir),
				half = size.X / 2 + K.HoleSide,
				lo = -size.Y / 2 - K.HoleUnder,
				hi = size.Y / 2 + K.HoleTop,
				speed = speed,
				square = if crawl or speed < 1 then 1 else into / speed,
			}
		end
		local ok, n = pcall(Demolish.blast, pos, by, {
			bite = true,
			radius = size.X / 2 + lerp(K.Reach, h.k),
			cap = h.left,
			force = lerp(K.Force, h.k),
			volume = if light then Vehicles.Wreck.LightCrash else nil,
			punch = punch,
		})
		if not ok then
			warn("[Career/Ram] a bite failed:", n)
			n = 0
		end
		n = if typeof(n) == "number" then n else 0
		h.left -= n
		if l then
			l.parts += n
			l.bites = h.bites
		end
	end
	-- (The part it met: loose, hidden, off its hinges or broken glass now, or still there. Through
	-- it either way; one still there is a wall again when the car's gone.)
	table.insert(passed, part)
	if part.Parent and part.Anchored and part.CanCollide then
		solidLater(part, car)
	end
	if crawl then
		return 0, 0, nil, true
	end
	-- (The hit's wear: once, and not for a fence or a little thing on the lot.)
	local wear = 0
	if not h.wear and (Vehicles.Wreck.SoftWear or not light) then
		h.wear = true
		wear = K.WallWear
		if l then
			l.hp = wear
		end
	end
	if h.paid then
		return 0, wear, nil, if K.BackOut then true else nil -- (a wall still: FreeCar's `inside`)
	end
	h.paid = true
	if l then
		l.paid, l.after = true, speed * (1 - K.WallSlow)
	end
	-- (Heard and felt as the crash it is when it went in hard; a knock when it only clipped it.
	-- true: a wall. A runaway going fast enough to blow still does: FreeCar's knock.)
	return K.WallSlow, wear, if into >= K.WallFelt then into else nil, true, light
end

-- FreeCar's question (onKnock): `part`, solid, in the way of `car` going `vel` (flat), met `at`,
-- `into` against its face; `by`'s doing. `inside`: in a building it broke into.
local function onKnock(
	part: BasePart,
	car: Model,
	vel: Vector3,
	at: Vector3,
	into: number,
	by: Player?,
	inside: boolean?
): (number?, number?, number?, boolean?, boolean?)
	-- (A hedge, anywhere, on a job or off, at any speed: the car's shape is cut out of it, for a
	-- share of its speed and no wear, heard as something light. Career/Hedges, its THROUGH; off,
	-- a hedge is whatever the rest of this makes it.)
	if part.Name == HEDGE then
		local Hedges = sibling("Hedges")
		if Hedges and Hedges.THROUGH and typeof(Hedges.cut) == "function" then
			local ok, slow = pcall(Hedges.cut, part, car, vel, at)
			if not ok then
				warn("[Career/Ram] a hedge's cut failed:", slow)
			elseif typeof(slow) == "number" then
				return slow, if Vehicles.Wreck.SoftWear and slow > 0 then K.WallWear else 0, nil, nil, true
			end
		end
	end
	if plain[part] then
		return nil
	elseif K.BackOut and isDebris(part) then
		return 0, 0, nil -- (what a hit brought down: no wall at any speed, the header's Backing out)
	end
	local speed = vel.Magnitude
	local p = propOf[part]
	local ours = p ~= nil
	if not p then
		local model = propModel(part)
		ours = model ~= nil
		p = if model then know(model) else nil
	end
	if p then
		if p.state ~= "whole" then
			return 0, 0, nil -- (down already: driven through)
		elseif standing(p) then
			if not heist() then
				return nil
			end
			local bin = bins[p.model]
			if speed < K.Speed then
				-- (At a crawl it's a wall. Not what's loose, LOOSE_CLUTTER: shoved. Nor, `inside`, the
				-- bin it threw on the way in, lain still behind it: Backing out.)
				if bin and (LOOSE_CLUTTER or inside) then
					shove(bin, vel, car)
					return 0, 0, nil
				elseif not inside then
					return nil
				end
			end
			knockDown(p, vel, at, car:GetPivot().Position, Vehicles.Wreck.LightCrash)
			if bin then
				bin.by = car
			end
			local cost = K[p.kind]
			-- (Its share of the speed, and no wear; Vehicles.Wreck.SoftWear on: the wear too. Light:
			-- the car's crash, a lamp post's, or its knock is heard at Wreck.LightCrash.)
			local wear = if Vehicles.Wreck.SoftWear then cost.hp + speed * cost.perSpeed else 0
			return cost.slow, wear, if p.kind == "Lamp" then speed * 0.6 else nil, nil, true
		end
		-- (One a blast has thrown about: a building's loose piece, or what's left of one, below.)
	end
	-- (Glass is FreeCar's own, as it's always been: a pane it's going to break it breaks before
	-- its body gets there, onSmash, and one it doesn't is a wall. But a house's window, the header's
	-- clean break: its sill is over the bonnet, FreeCar's look ahead goes under it, and the body
	-- met the pane, a wall and a crash, where it didn't meet the wall round it first. It goes with
	-- that wall, below: the punch breaks the panes in it.)
	if part:GetAttribute("CarSmash") or CollectionService:HasTag(part, "CareerWindow") then
		local inWall = K.CleanBreak
			and heist()
			and not part:GetAttribute("CarSmash")
			and part.Anchored
			and inBuilding(part)
		if not inWall then
			return nil
		end
	end
	local pump = tagged(part, PUMP_TAG)
	if pump then
		if speed >= K.Pump and heist() then
			blowPump(pump, by)
		end
		return nil
	end
	if tagged(part, COP_TAG) then
		local Gun = gun()
		if Gun and typeof(Gun.carHit) == "function" then
			hitCar(car, into, by, function(amount: number)
				Gun.carHit(part, amount, by, if K.RamHurts then RAM_WORD else nil)
			end)
		end
		return nil
	end
	local Wrecks = sibling("Wrecks")
	if Wrecks and typeof(Wrecks.oldCar) == "function" and typeof(Wrecks.hurtOld) == "function" then
		if (Wrecks.oldCar(part)) ~= nil then
			hitCar(car, into, by, function(amount: number)
				-- (Knock.RamHurts: a player's attack on it, a weapon's way in: Wrecks.hurtOld is the
				-- wear's, which Shared.Vehicles' ONLY_ATTACKS refuses.)
				local Gun = if K.RamHurts then gun() else nil
				if Gun and typeof(Gun.carHit) == "function" then
					Gun.carHit(part, amount, by, RAM_WORD)
				else
					Wrecks.hurtOld(part, amount, by)
				end
			end)
			return nil
		end
	end
	if K.CleanBreak and heist() then
		-- (Loot in the way, the header's clean break: knocked on ahead of the car, for nothing. At
		-- a crawl it's a wall, as a bin was: not in a building the car broke into.)
		local Handling = sibling("Handling")
		local loot = if Handling and typeof(Handling.holdableOf) == "function" then Handling.holdableOf(part) else nil
		if loot and loot:GetAttribute("HeldBy") == nil then
			if speed < K.Speed and not inside then
				return nil
			end
			local now = os.clock()
			if now - (lootAt[loot] or 0) > LOOT_AGAIN then
				lootAt[loot] = now
				local dir = if speed > 0.1 then vel.Unit else car:GetPivot().LookVector
				local go = (dir + Vector3.new(0, 0.3, 0)).Unit * math.max(speed * K.LootCarry, LOOT_LEAST)
				pcall(Handling.knock, loot, go, by)
			end
			return 0, 0, nil
		end
	end
	if not inBuilding(part) then
		if not ours then
			plain[part] = true -- (a rock, a tree, a kerb: nothing of anybody's, and not asked again)
		end
		return nil
	elseif not heist() then
		return nil
	end
	if not part.Anchored then
		table.insert(passed, part)
		return 0, 0, nil -- (a piece in the air, or coming down: no wall)
	end
	if K.BackOut then
		-- (...nor one lying where it settled: Backing out.)
		local Demolish = sibling("Demolish")
		if Demolish and typeof(Demolish.fallen) == "function" and Demolish.fallen(part) then
			table.insert(passed, part)
			return 0, 0, nil
		end
	end
	return ramWall(part, car, vel, at, into, by, inside)
end

-- A storefront's pane a car's gone through (FreeCar.onSmash: Handling breaks the pane), the
-- header's clean break. The car's wider than a pane: seen in Studio, it was through the mullions
-- either side and the edges of the next panes, all of them left standing whole in its path. So
-- the pane's a punch too: what of the shop front is in the car's shape goes with it, the
-- mullions and the sill bar thrown in, the panes beside it broken. Once a pane in FRONT_AGAIN s,
-- and at no more cost than the glass was.
local fronts: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any
local FRONT_AGAIN = 1

local function shopFront(part: BasePart, car: Model, speed: number, by: Player?)
	if not K.CleanBreak or not heist() or not part:GetAttribute("CarSmash") or not inBuilding(part) then
		return
	end
	local now = os.clock()
	if now - (fronts[part] or -math.huge) < FRONT_AGAIN then
		return
	end
	fronts[part] = now
	local Demolish = sibling("Demolish")
	if not Demolish or typeof(Demolish.blast) ~= "function" then
		return
	end
	local box, size = car:GetBoundingBox()
	-- (The car's way: its own velocity, FreeCar's. Its body reads none under the rigid aligns.)
	local dir = Vector3.new(box.LookVector.X, 0, box.LookVector.Z)
	local api = if FreeCar and typeof(FreeCar.carAt) == "function" then FreeCar.carAt(car) else nil
	if api and typeof(api.velocity) == "function" then
		local ok, v = pcall(api.velocity)
		if ok and typeof(v) == "Vector3" and Vector3.new(v.X, 0, v.Z).Magnitude > 1 then
			dir = Vector3.new(v.X, 0, v.Z)
		end
	end
	if dir.Magnitude < 0.1 then
		return
	end
	dir = dir.Unit
	-- (Where its middle line meets the pane: the pane's own plane, through its thin side.)
	local cf = part.CFrame
	local n = if part.Size.X <= part.Size.Z then cf.RightVector else cf.LookVector
	local facing = dir:Dot(n)
	local along = if math.abs(facing) > 0.2
		then (part.Position - box.Position):Dot(n) / facing
		else (part.Position - box.Position):Dot(dir)
	local mid = box.Position + dir * along
	local k = math.clamp((speed - K.Wall) / (K.WallFast - K.Wall), 0, 1)
	local ok, err = pcall(Demolish.blast, mid - dir * K.Back, by, {
		bite = true,
		radius = size.X / 2 + lerp(K.Reach, k),
		cap = K.HoleParts,
		force = lerp(K.Force, k),
		punch = {
			cf = CFrame.lookAt(mid, mid + dir),
			half = size.X / 2 + K.HoleSide,
			lo = -size.Y / 2 - K.HoleUnder,
			hi = size.Y / 2 + K.HoleTop,
			speed = speed,
			square = math.abs(facing),
		},
	})
	if not ok then
		warn("[Career/Ram] a shop front's punch failed:", err)
	end
end

-- Blows ----------------------------------------------------------------------------------------------

-- The mailbox or the bin `part` is of, if a blow would take it: standing, on a job.
local function blowProp(part: Instance): Prop?
	if not heist() or not part:IsA("BasePart") then
		return nil
	end
	local p = propOf[part]
	if not p then
		local model = propModel(part)
		p = if model then know(model) else nil
	end
	return if p and BLOWN[p.kind] and standing(p) then p else nil
end

-- The blow lands on `p`, swung from `from` the way `look` goes: thrown that way, and heard. `by`'s
-- doing.
local function blow(p: Prop, by: Player?, from: Vector3, look: Vector3)
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	local at = p.main.Position
	knockDown(p, flat * BLOW, at, from)
	if Game and Game.Noise then
		Game.Noise.emit(at, BLOW_NOISE, "Bonk", by)
	end
end

-- The bat's (server Items.batProp): the nearest mailbox or bin in front of `eye` (`look`, flat),
-- within `reach` on the flat, with nothing solid before it. True if one took the blow.
local function batProp(player: Player, eye: Vector3, look: Vector3, reach: number): boolean
	local items = Game and Game.Items
	if not heist() or not items or typeof(items.clearReach) ~= "function" then
		return false
	end
	local best: Prop?, bestD = nil, reach
	for _, p in props do
		if BLOWN[p.kind] and standing(p) then
			local off = p.main.Position - eye
			local flat = Vector3.new(off.X, 0, off.Z)
			local d = flat.Magnitude
			if d < bestD and math.abs(off.Y) < 5 and (d < 0.1 or look:Dot(flat.Unit) > 0.35) then
				best, bestD = p, d
			end
		end
	end
	if not best or not items.clearReach(player, eye, best.model, best.main.Position) then
		return false
	end
	blow(best, player, eye, look)
	return true
end

-- The axe's (Career/Tools, of what its ray met): a mailbox or a bin's, standing, on a job?
function Ram.blowable(part: Instance): boolean
	return blowProp(part) ~= nil
end

-- ...and the blow on it, swung from `from` the way `look` goes. True if it took it.
function Ram.blow(part: Instance, by: Player?, from: Vector3, look: Vector3): boolean
	local p = blowProp(part)
	if not p then
		return false
	end
	blow(p, by, from, look)
	return true
end

-- A flyer's body asked as a car's is (Career/Packs: a pack flown into `part` at speed). The same
-- question and the same answers as FreeCar's (onKnock above), `body` in the car's place.
function Ram.knock(part: BasePart, body: Model, vel: Vector3, at: Vector3, into: number, by: Player?)
	return onKnock(part, body, vel, at, into, by, false)
end

-- Hooks ----------------------------------------------------------------------------------------------

function Ram.init(game_: any, out_: any?, ctx_: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	out = out_
	ctx = ctx_
	RunService.Heartbeat:Connect(step)
	adopt()
	-- (What's loose and built later than the town, the drum and the crate by the truck's tarp at a
	-- job's start: taken once it's standing out there.)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(m: Instance)
		task.defer(function()
			if m:IsA("Model") and m:IsDescendantOf(workspace) then
				adoptOne(m)
			end
		end)
	end)
	-- The bat at a mailbox or a bin (server Items: once nobody and no glass has taken the swing).
	local items = Game and Game.Items
	if items then
		items.batProp = batProp
	end
	local ok, fc = pcall(require, ServerScriptService.Server.Vehicles.FreeCar)
	if not ok or typeof(fc) ~= "table" or typeof(fc.onKnock) ~= "function" then
		warn("[Career/Ram] no FreeCar.onKnock: cars break nothing")
		return
	end
	FreeCar = fc
	FreeCar.onKnock(onKnock)
	-- (What's soft and still a wall to a car, a fence, a lamp post off a job: nothing off the car
	-- for running into it.)
	if typeof(fc.onSoft) == "function" then
		fc.onSoft(isSoft)
	end
	-- (And what's a building's floor: a car's up on it, never through it. And a storefront's pane
	-- it's gone through: the shop front round it goes too. The header's clean break.)
	if K.CleanBreak then
		if typeof(fc.onFloor) == "function" then
			fc.onFloor(isFloor)
		end
		if typeof(fc.onSmash) == "function" then
			fc.onSmash(shopFront)
		end
	end
end

-- A job's start: the town as built, and every prop in it taken as it stands.
function Ram.start(_out: any?)
	restore()
	adopt() -- (what's loose and has come since: nothing's taken twice)
	scan()
end

-- 7 AM and a session's end (twice is fine), and before the town's torn down for the next.
function Ram.clear()
	restore()
end

-- A new town: the old one's props went with it, and its bins are taken as built.
function Ram.rebuild(_out: any?)
	forget()
	town.houses, town.marks = nil, nil
	adopt()
end

-- Studio helpers -------------------------------------------------------------------------------------

function Ram.debug(d: { [string]: any })
	local function rootOf(player: Player): BasePart?
		local c = player.Character
		return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	-- `night prop`: every kind's count, standing and down, the bins let go, and the nearest ·
	-- `night prop break`: the nearest one standing goes down as if a car doing 30 studs/s had come
	-- from behind you (a bin's thrown, and a bin still).
	d.prop = function(player: Player, arg: any): string
		local r = rootOf(player)
		if not r then
			return "no character"
		end
		-- (`night prop "break Bench"`: the nearest standing one of that kind.)
		local word, only = string.match(tostring(arg or ""), "^(%S*)%s*(%S*)")
		local doBreak = string.lower(word or "") == "break"
		only = if doBreak and only ~= "" then string.lower(only :: string) else nil
		local kinds: { [string]: { whole: number, down: number } } = {}
		local near: Prop?, nearD = nil, math.huge
		local total = 0
		for _, m in CollectionService:GetTagged(TAG) do
			if not m:IsA("Model") or not m:IsDescendantOf(workspace) or not isProp(m) then
				continue
			end
			total += 1
			local kind = tostring(m:GetAttribute("Prop") or "?")
			local c = kinds[kind]
			if not c then
				c = { whole = 0, down = 0 }
				kinds[kind] = c
			end
			local p = know(m)
			local isWhole = p ~= nil and standing(p)
			if isWhole then
				c.whole += 1
			else
				c.down += 1
			end
			if p and (isWhole or not doBreak) and (only == nil or string.lower(kind) == only) then
				local dist = (p.main.Position - r.Position).Magnitude
				if dist < nearD then
					near, nearD = p, dist
				end
			end
		end
		if total == 0 then
			return "no props (no town built?)"
		end
		local did = ""
		if doBreak then
			if not heist() then
				return "only on a job (career phase Heist)"
			elseif not near then
				return "none standing"
			end
			local look = r.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			flat = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
			knockDown(near, flat * 30, near.main.Position, r.Position)
			did = if bins[near.model] then "thrown · " else "down · "
		end
		local names = {}
		for kind in kinds do
			table.insert(names, kind)
		end
		table.sort(names)
		local rows = {}
		for _, kind in names do
			local c = kinds[kind]
			table.insert(rows, string.format("%s %d standing, %d down", kind, c.whole, c.down))
		end
		return string.format(
			"%s%d props: %s · %d in the air (%d at most) · %d bins let go%s",
			did,
			total,
			table.concat(rows, " · "),
			#loose,
			LOOSE_MAX,
			#rolling,
			if near then string.format(" · nearest: a %s, %.0f studs off, %s", near.kind, nearD, near.state) else ""
		)
	end
	-- `night ramcar <car|cop|old|bench> [studs/s]`: the crew's car, you at its wheel, set down 40
	-- studs from the nearest parked or stolen car (`car`), police car (`cop`), rusty old car
	-- (`old`) or standing bench (`bench`) on a line with nothing between, and sent into it at
	-- that pace (45 studs/s if not said), let go 12 studs short so it's one hit. Says what the
	-- thing had before and after, and what the crew's car has (Knock.RamHurts, Knock.Bench).
	d.ramcar = function(player: Player, arg: any): string
		local what, n = string.match(string.lower(tostring(arg or "")), "^(%S*)%s*(%S*)")
		local speed = tonumber(n) or 45
		local r = rootOf(player)
		local car = ctx and typeof(ctx.car) == "function" and ctx.car() or nil
		if not r or not FreeCar or not car or not car.Model or not car.Model.Parent then
			return "no character, or no car on this job"
		elseif not heist() then
			return "only on a job (career phase Heist)"
		end
		local Wrecks = sibling("Wrecks")
		-- The thing: its model, where it is, and what it has left (a line of words).
		local model: Model?, at: Vector3?, left: (() -> string)? = nil, nil, nil
		local bestD = math.huge
		local function take(m: Model, pos: Vector3, say: () -> string)
			local dist = (pos - r.Position).Magnitude
			if dist < bestD then
				model, at, left, bestD = m, pos, say, dist
			end
		end
		if what == "car" then
			for _, other in FreeCar.all() do
				if other ~= car and other.hpMax() and not other.isBurnt() then
					take(other.Model, other.position(), function(): string
						return string.format(
							"%.0f of %.0f hp%s",
							(other.hp() or 0) * (other.hpMax() or 0),
							other.hpMax() or 0,
							if other.isBurnt() then " (it went up)" else ""
						)
					end)
				end
			end
		elseif what == "cop" then
			-- (one standing unused at the station, if any: one on a call drives off meanwhile)
			local parked = false
			for _, m in CollectionService:GetTagged(COP_TAG) do
				parked = parked or (m:IsDescendantOf(workspace) and m:GetAttribute("Unit") == nil)
			end
			for _, m in CollectionService:GetTagged(COP_TAG) do
				if m:IsA("Model") and m:IsDescendantOf(workspace) and (not parked or m:GetAttribute("Unit") == nil) then
					take(m, m:GetPivot().Position, function(): string
						if not m.Parent or not CollectionService:HasTag(m, COP_TAG) then
							return "gone (it went up, or it's no police car now)"
						end
						return "CarHP " .. tostring(m:GetAttribute("CarHP") or "whole")
					end)
				end
			end
		elseif what == "old" then
			for _, m in CollectionService:GetTagged("CareerOldCar") do
				if m:IsA("Model") and m:IsDescendantOf(workspace) and Wrecks then
					local _, frac = Wrecks.oldCar(m)
					if frac and frac > 0 then
						take(m, m:GetPivot().Position, function(): string
							local _, now = Wrecks.oldCar(m)
							return string.format("%.0f%% left", (now or 0) * 100)
						end)
					end
				end
			end
		elseif what == "bench" then
			for _, m in CollectionService:GetTagged(TAG) do
				if m:IsA("Model") and m:IsDescendantOf(workspace) and m:GetAttribute("Prop") == "Bench" then
					local p = know(m)
					if p and standing(p) then
						take(m, p.main.Position, function(): string
							return p.state
						end)
					end
				end
			end
		else
			return "ramcar <car|cop|old|bench> [studs/s]"
		end
		if not model or not at or not left then
			return "no such thing standing in this town"
		end
		-- A line to it with nothing between: the first of eight ways round it.
		local y = groundY() + 3
		local to = Vector3.new(at.X, y, at.Z)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { car.Model, model, player.Character :: Model }
		local from: Vector3? = nil
		for i = 0, 7 do
			local a = i * math.pi / 4
			local start = to + Vector3.new(math.cos(a), 0, math.sin(a)) * 40
			-- (ground to drive on under the start and half way: not off the map's edge, not water)
			local clear = true
			for _, along in { 0, 0.5 } do
				local over = start:Lerp(to, along) + Vector3.new(0, 30, 0)
				local hit = workspace:Raycast(over, Vector3.new(0, -60, 0), params)
				if not hit or hit.Material == Enum.Material.Water or math.abs(hit.Position.Y - (y - 3)) > 2 then
					clear = false
				end
			end
			for _, side in { -3.5, 0, 3.5 } do
				if not clear then
					break
				end
				local off = Vector3.new(-math.sin(a), 0, math.cos(a)) * side
				if workspace:Raycast(start + off, to - start, params) then
					clear = false
					break
				end
			end
			if clear then
				from = start
				break
			end
		end
		if not from then
			return "no clear line to it from 40 studs off, any of eight ways"
		end
		for _, p in car.occupants() do
			pcall(car.unboard, p)
		end
		car.teleport(CFrame.lookAt(from, to))
		car.setLocked(false)
		car.setEngine(true)
		task.wait(1.2) -- (settled on its wheels)
		local sat = car.board(player, 1)
		task.wait(0.3)
		local before, mine0 = left(), (car.hp() or 0) * (car.hpMax() or 0)
		local t0 = os.clock()
		local fastest = 0
		while os.clock() - t0 < 2 do
			local gap = (car.position() - to) * Vector3.new(1, 0, 1)
			if gap.Magnitude < 12 then
				break
			end
			car.push(speed)
			task.wait(0.03)
			fastest = math.max(fastest, car.speed())
		end
		task.wait(1.5)
		return string.format(
			"%s %.0f studs off, the crew's car (%s) into it at %.0f studs/s (%.0f mph; hard is %.0f, %.0f mph): it had %s, has %s · the crew's car %.0f → %.0f hp · RamHurts %s",
			model.Name,
			bestD,
			if sat then "you at the wheel" else "nobody at the wheel",
			fastest,
			fastest * Vehicles.SpeedScale,
			K.RamHard,
			K.RamHard * Vehicles.SpeedScale,
			before,
			left(),
			mine0,
			(car.hp() or 0) * (car.hpMax() or 0),
			tostring(K.RamHurts)
		)
	end
	-- `night drive "<throttle> <steer> <seconds> [x z heading] [straight]"`: the crew's car, you at
	-- its wheel, with the pedal (-1 to 1) and the wheel (-1 left to 1 right) held that long, from
	-- where it stands or set down at x, z facing `heading` degrees (0 is -Z, 90 is -X); `straight`:
	-- the wheel's turned only after that many seconds. Says the fastest it went, how fast it was
	-- going at the end, what it was on, and how tight it was turning: when the wheel first reached
	-- full lock and at a few speeds passed at full lock (the sim's own: its speed over its yaw
	-- rate, and what it was on), and over the last second (measured: the way gone over the angle
	-- turned).
	d.drive = function(player: Player, arg: any): string
		local w: { number } = {}
		for word in string.gmatch(tostring(arg or ""), "%S+") do
			table.insert(w, tonumber(word) or 0)
		end
		local car = ctx and typeof(ctx.car) == "function" and ctx.car() or nil
		if not rootOf(player) or not FreeCar or not car or not car.Model or not car.Model.Parent then
			return "no character, or no car on this job"
		elseif #w < 3 or typeof(car.hold) ~= "function" then
			return "drive <throttle> <steer> <seconds> [x z heading]"
		end
		local throttle, steer, seconds = w[1], w[2], math.clamp(w[3], 0.2, 30)
		if w[4] and w[5] then
			local a = math.rad(w[6] or 0)
			local from = Vector3.new(w[4], groundY() + 3, w[5])
			for _, p in car.occupants() do
				pcall(car.unboard, p)
			end
			car.teleport(CFrame.lookAt(from, from + Vector3.new(-math.sin(a), 0, -math.cos(a))))
			task.wait(1.2) -- (settled on its wheels)
		end
		car.setLocked(false)
		car.setEngine(true)
		local sat = car.driver() == player or car.board(player, 1)
		task.wait(0.3)
		local straight = math.clamp(w[7] or 0, 0, seconds)
		car.hold(throttle, if straight > 0 then 0 else steer, seconds)
		local marks = { 0, 8, 20, 45, 70 } -- (0: the wheel's first moment at full lock)
		local radii: { [number]: string } = {}
		local on: { [string]: number } = {}
		local fastest, prev = 0, car.simState()
		local trail: { { t: number, p: Vector3, yaw: number } } = {}
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			task.wait()
			if straight > 0 and os.clock() - t0 >= straight then
				straight = 0
				car.hold(throttle, steer, seconds - (os.clock() - t0))
			end
			local st = car.simState()
			fastest = math.max(fastest, math.abs(st.vF))
			on[st.surface] = (on[st.surface] or 0) + 1
			for _, m in marks do
				if
					not radii[m]
					and math.abs(st.steer) > 0.99
					and (m == 0 or (math.abs(prev.vF) - m) * (math.abs(st.vF) - m) <= 0)
					and math.abs(st.yawRate) > 1e-3
				then
					radii[m] = string.format(
						"%.1f studs at %.1f studs/s (lock %.1f°, on %s)",
						math.abs(st.vF / st.yawRate),
						math.abs(st.vF),
						math.deg(math.abs(st.steerAngle)),
						tostring(st.surface)
					)
				end
			end
			prev = st
			table.insert(trail, { t = os.clock() - t0, p = car.position(), yaw = st.yaw })
		end
		-- (The last second: how far it went over how far it turned.)
		local way, turned = 0, 0
		for i = #trail, 2, -1 do
			if trail[#trail].t - trail[i - 1].t > 1 then
				break
			end
			way += ((trail[i].p - trail[i - 1].p) * Vector3.new(1, 0, 1)).Magnitude
			turned += math.abs(trail[i].yaw - trail[i - 1].yaw)
		end
		local grounds: { string } = {}
		for name, n in on do
			table.insert(grounds, string.format("%s %.0f%%", name, n / math.max(1, #trail) * 100))
		end
		table.sort(grounds)
		local turns: { string } = {}
		for _, m in marks do
			if radii[m] then
				table.insert(turns, radii[m])
			end
		end
		local at = car.position()
		return string.format(
			"%s · pedal %.1f wheel %.1f for %.1f s: fastest %.1f studs/s, at the end %.1f (%.0f mph) on %s (top × %.2f, grip %.1f, drag %.1f) · over %s · turning: %s · the last second: %.1f studs round %.1f°%s · now at %.0f, %.0f",
			if sat then "you at the wheel" else "nobody at the wheel",
			throttle,
			steer,
			seconds,
			fastest,
			prev.vF,
			math.abs(prev.vF) * Vehicles.SpeedScale,
			tostring(prev.surface),
			prev.speedMult,
			prev.grip,
			prev.drag,
			table.concat(grounds, ", "),
			if #turns > 0 then table.concat(turns, "; ") else "none",
			way,
			math.deg(turned),
			if turned > 0.05 then string.format(", a radius of %.1f", way / turned) else "",
			at.X,
			at.Z
		)
	end
	-- `night ramat "<x> <z> <tx> <tz> [studs/s]"`: the crew's car, you at its wheel, set down at x, z
	-- facing tx, tz and sent at it at that pace (45 if not said), let go 12 studs short. Says how
	-- fast it went in, where it ended up (how far past the mark, on its line), how fast it was
	-- going a moment after, and what the hit broke (`night ram`'s line).
	d.ramat = function(player: Player, arg: any): string
		local w: { number } = {}
		for word in string.gmatch(tostring(arg or ""), "%S+") do
			table.insert(w, tonumber(word) or 0)
		end
		local car = ctx and typeof(ctx.car) == "function" and ctx.car() or nil
		if not rootOf(player) or not FreeCar or not car or not car.Model or not car.Model.Parent then
			return "no character, or no car on this job"
		elseif not heist() then
			return "only on a job (career phase Heist)"
		elseif #w < 4 then
			return "ramat <x> <z> <tx> <tz> [studs/s]"
		end
		local speed = if w[5] and w[5] > 0 then w[5] else 45
		local y = groundY() + 3
		local from, to = Vector3.new(w[1], y, w[2]), Vector3.new(w[3], y, w[4])
		local dir = (to - from).Unit
		for _, p in car.occupants() do
			pcall(car.unboard, p)
		end
		last = nil
		car.teleport(CFrame.lookAt(from, to))
		car.setLocked(false)
		car.setEngine(true)
		task.wait(1.2) -- (settled on its wheels)
		local sat = car.board(player, 1)
		task.wait(0.3)
		local t0 = os.clock()
		local fastest = 0
		while os.clock() - t0 < 4 do
			local gap = (car.position() - to) * Vector3.new(1, 0, 1)
			if gap.Magnitude < 12 then
				break
			end
			car.push(speed)
			task.wait(0.03)
			fastest = math.max(fastest, car.speed())
		end
		task.wait(0.5)
		local soon = car.speed()
		task.wait(1.5)
		local past = (car.position() - to):Dot(dir)
		local l = last
		return string.format(
			"the crew's car (%s) sent at %.0f, %.0f at %.0f studs/s (%.0f mph): half a second on it was doing %.0f, and it stands %.1f studs %s the mark · %s",
			if sat then "you at the wheel" else "nobody at the wheel",
			to.X,
			to.Z,
			fastest,
			fastest * Vehicles.SpeedScale,
			soon,
			math.abs(past),
			if past >= 0 then "past" else "short of",
			if l
				then string.format(
					"the hit: %d pieces in %d bites, into the face at %.0f, paid %s",
					l.parts,
					l.bites,
					l.into,
					tostring(l.paid)
				)
				else "nothing of a building gave"
		)
	end
	-- `night ram`: the last wall a car broke · `night ram hp [percent]`: the nearest car you're not
	-- in, with that much of its hp left (5) · `night ram pump`: the nearest whole pump, hit ·
	-- `night ram hedge`: the hedges cars have cut (Career/Hedges).
	d.ram = function(player: Player, arg: any): string
		local what, n = string.match(string.lower(tostring(arg or "")), "^(%S*)%s*(%S*)")
		local r = rootOf(player)
		if what == "hp" then
			if not r or not FreeCar then
				return "no character / FreeCar"
			end
			local mine = FreeCar.carOf(player)
			local best: any, bestD = nil, 200
			for _, car in FreeCar.all() do
				local dist = (car.position() - r.Position).Magnitude
				if car ~= mine and not car.isBurnt() and car.hp() ~= nil and dist < bestD then
					best, bestD = car, dist
				end
			end
			if not best then
				return "no other car with hp within 200 studs"
			end
			local pct = math.clamp(tonumber(n) or 5, 1, 100)
			best.setHp(pct / 100)
			return string.format(
				"%s, %.0f studs off: hp %.0f%% · run into at %.1f studs/s (%.0f mph) closing or more, it goes up at %.0f hp or less left",
				best.Model.Name,
				bestD,
				(best.hp() or 0) * 100,
				Vehicles.Car.CrashSpeed,
				Vehicles.Car.CrashSpeed * Vehicles.SpeedScale,
				K.RamMin
			)
		elseif what == "hedge" then
			local Hedges = sibling("Hedges")
			return if Hedges and typeof(Hedges.stats) == "function" then Hedges.stats() else "no Career/Hedges"
		elseif what == "pump" then
			if not r then
				return "no character"
			elseif not heist() then
				return "only on a job (career phase Heist)"
			end
			local best: Model?, bestD = nil, math.huge
			for _, m in CollectionService:GetTagged(PUMP_TAG) do
				if m:IsA("Model") and m:IsDescendantOf(workspace) and m:GetAttribute("Blown") ~= true then
					local dist = (m:GetPivot().Position - r.Position).Magnitude
					if dist < bestD then
						best, bestD = m, dist
					end
				end
			end
			if not best then
				return "no whole pump (no gas station in this town?)"
			end
			blowPump(best, player)
			return string.format(
				"the pump %.0f studs off, hit: it goes up (a car does it at %.1f studs/s, %.0f mph, or more)",
				bestD,
				K.Pump,
				K.Pump * Vehicles.SpeedScale
			)
		end
		local l = last
		if not l then
			return string.format(
				"no wall broken yet this job · a car breaks one going %.0f studs/s (%.0f mph) or more into it",
				K.Wall,
				K.Wall * Vehicles.SpeedScale
			)
		end
		return string.format(
			"%s: %.0f studs/s (%.0f mph), %.0f into the wall · %d pieces in %d bites · %s · %d parts driven through this job",
			l.car,
			l.speed,
			l.speed * Vehicles.SpeedScale,
			l.into,
			l.parts,
			l.bites,
			if l.paid
				then string.format("through it at %.0f studs/s, %.1f hp of wear", l.after, l.hp)
				else "what it met held: a wall, the crash rules",
			#passed
		)
	end
end

return Ram
