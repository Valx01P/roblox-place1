-- ModuleScript → ReplicatedStorage.Shared.CareerBrawlWeird
-- The town brawl's weird guns: thirteen more weapons that are a fighter's while a brawl is on and
-- nowhere else, beside the five of Shared.CareerBrawlGuns. Requires that module alone, for the one
-- switch the two charge weapons share (CHARGE_BY_BUTTON; Shared.Config requires both).
--
-- 2026-12-17, the owner: "and maybe also some guns in brawl mode that are weird, maybe they have
-- curved shoots that curve towards the enemy, or they can richotchet off the ground, like imagine
-- the super last ricotcheting from the ground and up to the enemy, or a gun where you can shoot
-- multiple high speed energy balls and then you can explode them on command mid air, or you can
-- shoot circular energy discs that deal devasting damage and are huge (but circular), or some gun
-- that you shoot and it leaves a trail mid air that persists for 1 minute and the other player
-- can take damage from it and it might be purple colored, or a energy weapon they can shoot
-- directly at the ground and it reflects upward as a wide spread into a ton of bullets, or a gun
-- that might shoot multiple energy beams in all directions that try and go towards the player,
-- ideally with some trails in the air and these are big and visually spectacular".
-- The same day: "or a gun that it shoots a massive ball of energy in the air and it persists for
-- 5 seconds until it automatically blows up, this would be fun for players using these multiple
-- weapons in fast switching to attack in creative ways", "the explosion form the blowing up would
-- release energy shots in multiple random directions aside from just the blast", "i'd also prefer
-- faster fire rate on all of them, and stupid long range, like whole map range", "when im flying
-- super fast, sometimes my shots come from a position i just left, which looks buggy", "and
-- remember, this is brawl mode only", and the ninth: "another cool gun would be one that shoots
-- giant laser donuts like Os, so in theory a player could fly thru them to dodge it, the benefit
-- of this gun is it's rapid fire and the donuts take up a large area", "like a giant oscilatting
-- donut laser", and the tenth: "another gun that would be cool is one that when shot, shoots like
-- a floating laser bomb, that is like a cube and shoots a laser from every side and you drop as
-- many of them as you want, and then you can activate them or something and they start spinning
-- so the lasers rapidly move everywhere as they go with the cube", and the eleventh: "another cool
-- weapon would be like some energy laser gun that shoots triangles rapidly and as they get further
-- in distance they expand, these do not oscillate, you can in theory also go thru them, given they
-- are big enough, so they have a triangle hole in them, they grow slowly in distance though, since
-- they can cover so much, they are purpleish, and they grow as the distance does", and the twelfth:
-- "another thing that would be cool, is an automatic homing rocket launcher for middair, obviously,
-- it can be dodged though, but if a player isnt moving in middair, that's an easy target in
-- theory", and the thirteenth: "another weapon would be another 5 sec charge and it shoots a giant
-- plasma bomb into the sky that hoves for a second that explodes and releases dozens of smaller
-- plasma bombs and explosions middair, basically covering a huge area of the sky for a minute".

local BrawlGunsShared = require(script.Parent.CareerBrawlGuns) -- (CHARGE_BY_BUTTON, and what it means for a row)

-- The one switch for all thirteen. `false`: the brawl exactly as it was before them: no rows, no
-- hotbar squares, nothing lent, no key listed, the server part not listed (Server.Nights.Career's
-- PARTS) and the client part inert.
local BRAWL_WEIRD_GUNS = true
-- One of them out and the rest kept: its id here (`BrawlDisc = true`). It has no row then, so no
-- square, nothing lent and nothing fired.
local LEAVE_OUT: { [string]: boolean } = {}
-- 2026-12-17, the owner, of the disc launcher: "when you shoot the discs, they should be
-- horizontal facing towards you, like imagine if you threw a plate". A disc flies flat, its
-- rim to either side of its way and its face up, and what it cuts is that shape: anyone within
-- its rim to the side and within the row's Flat studs above or below it. `false`: face on to its
-- way as it was first made, cutting anyone within its rim any way round.
local DISC_FLAT = true
-- 2026-12-18, the owner: "for brawl mode, make it so that gun that takes 15 seconds to recharge
-- for another blast, instead takes just 5". The plasma cluster bomb is the brawl's one weapon
-- with a 15 second wait: after a bomb leaves, the next charge can begin 5 seconds later.
-- `false`: 15 seconds, as it was.
local PLASMA_WAIT_5 = true

-- Where they live (as the first five's do):
--   • Rows below, as Config.Guns' rows. Shared.Config adds each to Config.Guns, Config.Items and
--     the end of Config.ItemOrder, and NOT to Config.Gear: never sold, saved or handed to a tester.
--   • Whose they are: the player attribute "Gear_<Id>", true only while the fighter's "Brawl"
--     attribute is (server Career/BrawlWeird sets and clears it).
--   • What a shot does: server Career/BrawlWeird (server/Gun's arsenalFor hooks, by each row's
--     Arsenal word). Every hit is Career/Brawl's with the shooter named, over Brawl.rivals: none
--     of them can reach its owner. The server decides every hit by its own maths on lines and
--     points; nothing in the air is a part.
--   • What a shot looks and sounds like: client Career/BrawlWeird, off the one event below.
--   • In the hand: server Career/BrawlWeirdLooks.
-- Each is Unlimited (no rounds, no reload) and fires for as long as the button's held (Auto).
-- Switching is free: every row's Cooldown is short (server/Gun holds one clock for whatever is in
-- hand, so a long one would hold the next gun's first shot back), and a slow weapon keeps its own
-- pace in its row's Pace instead, a clock of its own that the other guns never wait on. What is in
-- the air belongs to the fighter, not to the gun in their hand: it flies, hangs, counts down and
-- hits whatever they switch to.
-- Reach (the owner, 2026-12-17: "stupid long range, like whole map range", "again all these brawl
-- weapons have basically map level range"): the town is 2,000 studs a side (Shared.Nights.
-- Career's TOWN), 2,830 from corner to corner, and whatever flies flies ACROSS studs unless
-- something solid stops it; with the button held, the caps (each row's Live) let every one fired
-- live out that whole flight. What hangs in the air instead (a fuse orb, a cube) is sent on to
-- beside the first rival its aim passes near, however far off they are.
-- Damage is sized for a fighter of 100 health (Shared.Nights.Career's Brawl.Health as the first
-- five were sized), whatever a brawl's health is multiplied by.

-- Their colours, one each. (The first five's are red, green, violet, cyan and orange. Sixteen
-- weapons don't fit sixteen hues: the trail's purple is the owner's word and sits by the nova's
-- violet, the rings' scarlet by the flak's red and the cubes' green by the scatter gun's; a line,
-- a ring and a cube's beams aren't taken for any of those. The triangles are "purpleish", the
-- owner's word again: a lighter, pinker purple than the trail's, and no line is a triangle. The
-- rockets burn amber, by the first five's orange, and are the only thing here that leaves smoke.
-- Plasma is two colours at once, a hot pink heart in an indigo shell, and nothing else is.)
local COLORS = {
	Swerve = Color3.fromRGB(255, 214, 50), -- gold: rounds that bend
	SwerveCore = Color3.fromRGB(255, 247, 200),
	Ricochet = Color3.fromRGB(255, 60, 140), -- rose: the laser that banks
	RicochetCore = Color3.fromRGB(255, 222, 236),
	Popper = Color3.fromRGB(165, 255, 20), -- lime: the orbs burst on command
	PopperCore = Color3.fromRGB(242, 255, 205),
	Disc = Color3.fromRGB(0, 232, 160), -- teal: the discs
	DiscCore = Color3.fromRGB(215, 255, 244),
	-- (Purple with little red in it: a beam is drawn lighter and redder than its colour against a
	-- day sky, and 176, 48, 255 came out pink there. Seen by day, 2026-12-17.)
	Trail = Color3.fromRGB(100, 22, 240), -- purple, the owner's word: the lines that hang
	TrailCore = Color3.fromRGB(200, 170, 255),
	Geyser = Color3.fromRGB(255, 60, 215), -- magenta: the fan off the ground
	GeyserCore = Color3.fromRGB(255, 222, 250),
	Swarm = Color3.fromRGB(60, 110, 255), -- sapphire: the beams that hunt
	SwarmCore = Color3.fromRGB(216, 228, 255),
	Fuse = Color3.fromRGB(226, 236, 255), -- white: the orb on a fuse, cool at first...
	FuseHot = Color3.fromRGB(255, 255, 255), -- ...white-hot at its end
	FuseDeep = Color3.fromRGB(150, 168, 222),
	Cube = Color3.fromRGB(50, 255, 70), -- laser green: the cubes and their beams
	CubeCore = Color3.fromRGB(214, 255, 208),
	CubeBeam = Color3.fromRGB(125, 255, 125), -- (a beam's middle: light, and still green)
	Ring = Color3.fromRGB(255, 48, 48), -- scarlet: the rings
	RingCore = Color3.fromRGB(255, 176, 150),
	Tri = Color3.fromRGB(118, 40, 255), -- amethyst, "purpleish": the triangles
	TriCore = Color3.fromRGB(196, 160, 255),
	Rocket = Color3.fromRGB(255, 150, 40), -- amber: a rocket's flame...
	RocketCore = Color3.fromRGB(255, 240, 205),
	RocketSmoke = Color3.fromRGB(226, 228, 234), -- ...and the smoke it leaves
	Plasma = Color3.fromRGB(110, 70, 255), -- electric indigo: plasma's shell...
	PlasmaCore = Color3.fromRGB(255, 110, 210), -- ...round a hot pink heart...
	PlasmaHot = Color3.fromRGB(255, 228, 246), -- ...white-hot at its middle
}

local ACROSS = 2900 -- studs: the town from corner to corner, and some

local ROWS: { any } = {
	-- CURVING. Rounds, each up to Spread degrees off the aim, that turn after the nearest rival
	-- within Cone degrees of their way and Seek studs, Turn degrees a second at the most. One ends
	-- on the first rival it passes within Touch studs of (Hit.BrawlSwerve), on whatever it strikes
	-- or after Life seconds. At most Live of one fighter's in the air (the oldest goes out).
	{
		Id = "BrawlSwerve",
		Arsenal = "BrawlSwerve",
		HoldAs = "Rifle",
		Name = "SWERVE",
		Title = "Swerve gun",
		Icon = "🌙",
		Description = "A stream of gold rounds that bend in the air toward whoever is nearest "
			.. "their way. Brawl only.",
		Hint = "Hold click: rounds that bend toward a rival",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.09,
		Spread = 3.5,
		Range = ACROSS,
		Speed = 600, -- studs/s
		Life = 4.85, -- seconds: 2,910 studs
		Turn = 220, -- degrees a second
		Cone = 70, -- degrees either side of its way that it looks for someone
		Seek = 900, -- studs
		Touch = 4, -- studs from its path to a rival's middle
		Live = 54,
		Damage = 1, -- (a row's fields the game's guns all have: nothing of these reads them)
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 3.0,
		Kick = 0.35,
		OwnLight = true,
	},
	-- THE LASER THAT BANKS. A beam, up to Spread degrees off the aim, that strikes at once: along
	-- its line to the first thing solid, then off that surface, up to Bounces times, ACROSS studs
	-- in all. Each bounce leaves as a mirror would send it, leant up to Bend degrees toward the
	-- nearest rival in sight of that spot within BounceSeek studs: off the ground and up to them.
	-- Every rival within Touch studs of any leg takes Hit.BrawlRicochet, once a shot.
	{
		Id = "BrawlRicochet",
		Arsenal = "BrawlRicochet",
		HoldAs = "Rifle",
		Name = "RICOCHET",
		Title = "Ricochet laser",
		Icon = "📐",
		Description = "A thick rose laser that banks off the ground and the walls, each bounce "
			.. "leaning toward a rival. Brawl only.",
		Hint = "Hold click: a laser that banks off surfaces toward a rival",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.14,
		Spread = 1.2,
		Range = ACROSS,
		Bounces = 3,
		Bend = 40, -- degrees
		BounceSeek = 500, -- studs
		Touch = 3, -- studs from a leg's line to a rival's middle
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 3.2,
		Kick = 0.3,
		OwnLight = true,
	},
	-- BURST ON COMMAND. Orbs, each up to Spread degrees off the aim, Speed studs/s straight on for
	-- Life seconds; one that meets something solid stays on it. One bursts by itself on the first
	-- rival it passes within Touch studs of: Hit.BrawlPopper at its middle to Hit.BrawlPopperRim
	-- at Radius studs, not through a wall. The second input (Pop below) bursts every one of the
	-- fighter's that is still out, at once, while the gun is in hand: each rival takes the nearest
	-- orb's burst and PopExtra more for every other orb of that command within reach of them,
	-- PopMost in all. One never burst goes out at the end of its Life and hurts nobody. At most
	-- Live of one fighter's out (the oldest goes out).
	{
		Id = "BrawlPopper",
		Arsenal = "BrawlPopper",
		HoldAs = "Rifle",
		Name = "POPPER",
		Title = "Popper",
		Icon = "🟢",
		Description = "A stream of fast lime orbs that wait for your word: the second button "
			.. "bursts every one of them where it is. Brawl only.",
		Hint = "Hold click: energy orbs · R-click or R: burst them all",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.11,
		Spread = 2.5,
		Range = ACROSS,
		Speed = 600, -- studs/s
		Life = 4.85, -- seconds: 2,910 studs
		Touch = 3.5,
		Radius = 16, -- a burst's
		PopExtra = 5,
		PopMost = 45,
		PopGap = 0.2, -- seconds between two commands
		Live = 44,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.7,
		Kick = 0.45,
		OwnLight = true,
	},
	-- DISCS. A disc Radius studs to its rim, flat as a plate thrown (DISC_FLAT above; face on to
	-- its way without it), Speed studs/s straight on to the first thing solid its middle meets or
	-- Life seconds. It goes through fighters: every rival it passes over takes Hit.BrawlDisc, once
	-- a disc: flat, a body's middle within its rim to the side and Flat studs above or below. One
	-- every Pace seconds; at most Live of one fighter's in the air (the oldest goes out).
	{
		Id = "BrawlDisc",
		Arsenal = "BrawlDisc",
		HoldAs = "Rifle",
		Name = "DISCS",
		Title = "Disc launcher",
		Icon = "⭕",
		Description = "Huge teal discs of light, sixteen studs across, that cut through every "
			.. "rival in their way. Brawl only.",
		Hint = "Hold click: a huge disc that cuts through everyone",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.15,
		Pace = 0.5,
		Range = ACROSS,
		Speed = 300, -- studs/s: faster than a broom at a sprint
		Life = 9.7, -- seconds: 2,910 studs
		Radius = 8,
		Flat = 4.5, -- studs over or under a flat disc that a body's middle is still cut (DISC_FLAT)
		Live = 20,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.6,
		Kick = 1.0,
		OwnLight = true,
	},
	-- THE TRAIL. A bolt that draws a line from the muzzle to the first thing solid (Reach studs
	-- at the most) at LaySpeed studs/s, and the line stays: Hang seconds in the air. A rival
	-- within Touch studs of what's been drawn takes Hit.BrawlTrail, once every Tick seconds
	-- however many lines they're in. One every Pace seconds; at most Live lines of one fighter's
	-- and Total of everyone's (at either, the oldest goes out to make room).
	{
		Id = "BrawlTrail",
		Arsenal = "BrawlTrail",
		HoldAs = "Rifle",
		Name = "TRAIL",
		Title = "Trail gun",
		Icon = "🟣",
		Description = "Draws purple lines across the sky that hang there a minute and burn any "
			.. "rival who touches one. Brawl only.",
		Hint = "Hold click: purple lines that hang a minute and burn",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.15,
		Pace = 0.3,
		Range = ACROSS,
		Reach = ACROSS,
		LaySpeed = 1800, -- studs/s
		Hang = 60, -- seconds, the owner's
		Touch = 3.5,
		Tick = 0.25,
		Live = 12,
		Total = 48,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.8,
		Kick = 0.4,
		OwnLight = true,
	},
	-- OFF THE GROUND. A bolt along the aim to the first thing solid; a rival it passes within
	-- BoltTouch studs of on the way takes Hit.BrawlGeyserBolt and it ends there. Where it strikes
	-- the ground (or a wall, or a roof), Bullets rounds leave that surface in a fan: Cone degrees
	-- either side of the way a mirror would send the bolt, leant toward straight out of the
	-- surface by Lean. Each flies Speed studs/s to the first thing solid or Reach studs; a rival
	-- one passes within Touch studs of takes Hit.BrawlGeyser, Most of one fan's at the most. One
	-- every Pace seconds.
	{
		Id = "BrawlGeyser",
		Arsenal = "BrawlGeyser",
		HoldAs = "Rifle",
		Name = "GEYSER",
		Title = "Geyser",
		Icon = "⛲",
		Description = "Fire it at the ground: the bolt comes back up as a wide fan of forty "
			.. "magenta rounds. Brawl only.",
		Hint = "Hold click at the ground: a fan of bolts bursts upward",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.15,
		Pace = 0.3,
		Range = ACROSS,
		BoltTouch = 3,
		Bullets = 40,
		Cone = 38, -- degrees
		Lean = 0.5,
		Speed = 1800, -- studs/s
		Reach = ACROSS, -- studs, from where the bolt landed
		Touch = 3.5,
		Most = 5,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.5,
		Kick = 0.8,
		OwnLight = true,
	},
	-- BEAMS THAT HUNT. Beams heads leave the muzzle every way at once (spread evenly over the whole
	-- sphere, turned a new way each time; one that would start into the ground starts off it
	-- instead), fly straight Out seconds, then turn after a rival, Turn degrees a second at the
	-- most: whoever is nearest the aim when it's fired, else whoever is nearest the head. One ends
	-- on the first rival it passes within Touch studs of (Hit.BrawlSwarm), on whatever it strikes
	-- or after Life seconds. One volley every Pace seconds; at most Live heads of one fighter's in
	-- the air (the oldest go out).
	{
		Id = "BrawlSwarm",
		Arsenal = "BrawlSwarm",
		HoldAs = "Rifle",
		Name = "SWARM",
		Title = "Swarm beams",
		Icon = "🎇",
		Description = "Eight sapphire beams thrown out every way at once that swing round and "
			.. "hunt a rival down, their trails left in the sky. Brawl only.",
		Hint = "Hold click: eight beams fly out, then hunt a rival",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.15,
		Pace = 0.6,
		Range = ACROSS,
		Beams = 8,
		Speed = 500, -- studs/s
		Life = 5.8, -- seconds: 2,900 studs
		Out = 0.18, -- seconds
		Turn = 220, -- degrees a second
		Touch = 3.5,
		Live = 80,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.6,
		Kick = 0.7,
		OwnLight = true,
	},
	-- THE ORB ON A FUSE. One massive orb: it flies down the aim, slowing all the way (`fuseOut`
	-- below), and hangs: Out studs out with nobody about, on to beside the first rival its line
	-- passes within Near studs of however far off they are, and short of the first thing solid.
	-- Fuse seconds after it was fired it blows up by itself: Hit.BrawlFuse at its middle to
	-- Hit.BrawlFuseRim at Radius studs, not through a wall, and Shards shots thrown out of it every
	-- way at random, each ShardSpeed studs/s to the first thing solid or ShardReach studs; a rival
	-- one passes within ShardTouch studs of takes Hit.BrawlFuseShard, ShardMost of one orb's at the
	-- most. Before that, a rival inside the orb is burned (Hit.BrawlFuseTouch every Tick seconds)
	-- and doesn't set it off. It swells from Size to SizeEnd studs across as the fuse runs down. One
	-- every Pace seconds; at most Live of one fighter's out (a new one sets the oldest off).
	{
		Id = "BrawlFuse",
		Arsenal = "BrawlFuse",
		HoldAs = "Rifle",
		Name = "FUSE",
		Title = "Fuse orb",
		Icon = "⏳",
		Description = "A massive white orb that hangs where it stops, swells for five seconds, "
			.. "then blows and throws shots every way. Brawl only.",
		Hint = "Hold click: a big orb that blows in 5 s and throws shots",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.15,
		Pace = 1.2,
		Range = ACROSS,
		Out = 300, -- studs: where it hangs with nobody near its line
		Near = 80, -- studs: a rival this near its line and it flies on to beside them
		Fly = 900, -- studs/s on its way there, taken end to end...
		Quick = 0.5, -- ...and never less than this long getting there
		Fuse = 5, -- seconds, the owner's
		Size = 14, -- studs across, fired...
		SizeEnd = 22, -- ...and as it blows
		Tick = 0.25,
		Radius = 36, -- the blast's
		Shards = 36,
		ShardSpeed = 1450, -- studs/s
		ShardReach = ACROSS, -- studs
		ShardTouch = 5,
		ShardMost = 2,
		Live = 4,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.4,
		Kick = 1.2,
		OwnLight = true,
	},
	-- RINGS. A giant ring (a donut: a tube round a hole), face on to its way, Speed studs/s straight
	-- on to the first thing solid its middle meets or Life seconds, each up to Spread degrees off
	-- the aim. It oscillates: the circle its tube runs round swells and shrinks about Radius by
	-- Swing studs, once every Period seconds (`ringRadius` below, the one sum the server tests and
	-- every client draws), each ring Ripple of a period on from the one before it, so a stream of
	-- them ripples. The tube is Tube studs thick and it alone hurts: a rival whose middle comes
	-- within Tube / 2 + Body studs of that circle takes Hit.BrawlRing, once a ring. The hole is
	-- safe (11 studs from its middle at its narrowest, 21 at its widest, for a body's middle), and
	-- so is everywhere outside it. It goes on through fighters. At most Live of one fighter's in
	-- the air (the oldest goes out): every one fired flat out for its whole Life.
	{
		Id = "BrawlRing",
		Arsenal = "BrawlRing",
		HoldAs = "Rifle",
		Name = "RINGS",
		Title = "Ring laser",
		Icon = "🍩",
		Description = "A rapid stream of giant scarlet laser rings that swell and shrink as they "
			.. "fly. The tube burns; the hole in the middle is safe. Brawl only.",
		Hint = "Hold click: giant pulsing rings · the hole is safe",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.12,
		Spread = 3,
		Range = ACROSS,
		Speed = 520, -- studs/s
		Life = 5.6, -- seconds: 2,910 studs
		Radius = 20, -- studs from its middle to the tube's middle, about which it swings...
		Swing = 5, -- ...this far either way: 15 at its narrowest, 25 at its widest
		Period = 1.0, -- seconds a swing
		Ripple = 0.21, -- of a period, from one ring to the next
		Tube = 5, -- studs thick
		Body = 1.5, -- studs: a body's middle may be this far outside the tube
		Live = 48,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.5,
		Kick = 0.4,
		OwnLight = true,
	},
	-- LASER CUBES. A cube that flies Speed studs/s down the aim and comes to rest floating: beside
	-- the first rival its line passes within Near studs of however far off they are, else Short
	-- studs short of the first thing solid on that line however far off it is, or Out studs out in
	-- open sky. At rest it shines a beam Reach studs long out of each of its six faces (level, the
	-- front one on down the aim; they are drawn through walls, and burn through them too:
	-- CUBE_BEAMS_PIERCE below; without it a wall between a cube and a rival shields them). A rival
	-- whose middle a beam comes within Touch studs of takes Hit.BrawlCube,
	-- once every Tick seconds however many beams and cubes are on them: still beams and spinning
	-- ones alike. The second input (Pop below, the popper's) sets off every cube of the fighter's
	-- that is waiting, while the gun is in hand: it spins (`cubeTurn` below, the one sum the server
	-- tests and every client draws: Spin degrees a second about an axis that itself turns over,
	-- Tumble degrees a second, after Ramp seconds getting up to speed), so its beams sweep the air
	-- all round it, for Spins seconds, then it goes out. One never set off goes out Placed seconds
	-- after it came to rest. Another press does nothing to those already spinning. Nothing destroys
	-- one. One every Pace seconds; at most Live of one fighter's out (the oldest goes out).
	{
		Id = "BrawlCube",
		Arsenal = "BrawlCube",
		HoldAs = "Rifle",
		Name = "CUBES",
		Title = "Laser cubes",
		Icon = "🧊",
		Description = "Floating green cubes that shine a laser out of every face. Put out as many "
			.. "as you like, then set them spinning and their beams sweep the sky. Brawl only.",
		Hint = "Hold click: laser cubes · R-click or R: spin them all",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.15,
		Pace = 0.35,
		Range = ACROSS,
		Speed = 900, -- studs/s on its way out
		Out = 150, -- studs: where it stops with nothing in its way and nobody near its line
		Near = 120, -- studs: a rival this near its line and it flies on to beside them
		Short = 6, -- studs short of what the aim is on
		Size = 4.5, -- studs a side
		Reach = 180, -- studs: a beam's length
		Touch = 3, -- studs from a beam's line to a rival's middle
		Tick = 0.2,
		Placed = 45, -- seconds it waits to be set off
		Spin = 450, -- degrees a second
		Tumble = 60, -- degrees a second
		Ramp = 0.6, -- seconds
		Spins = 12, -- seconds
		OnGap = 0.2, -- seconds between two commands
		Live = 12,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.3,
		Kick = 0.6,
		OwnLight = true,
	},
	-- TRIANGLES. The rings' cousin: a flat triangle (three bars round a three-cornered hole), face
	-- on to its way, Speed studs/s straight on to the first thing solid its middle meets or Life
	-- seconds, each up to Spread degrees off the aim. It does not pulse: its size is how far it has
	-- flown and nothing else (`triRadius` below, the one sum the server tests and every client
	-- draws): its corners Start studs from its middle at the muzzle and Grow studs further out for
	-- every stud it flies, up to Most (it gets there at the end of its reach). Each is turned Twist
	-- degrees on from the one before it and keeps that turn (`triRoll`), so a stream of them winds.
	-- The bars alone hurt (`triBar`: Bar studs thick, and BarGrow of the triangle's size thicker):
	-- a rival whose middle comes within half that and Body studs of a bar's line takes Hit.BrawlTri,
	-- once a triangle. The hole is safe and so is everywhere outside it: tight for the first 300
	-- studs or so (a wide bullet), 7 studs of safe middle at 600 studs, 13 at 1,000 and 27 at 2,000,
	-- for a body's middle. It goes on through fighters. At most Live of one fighter's in the air
	-- (the oldest goes out): every one fired flat out for its whole Life.
	{
		Id = "BrawlTri",
		Arsenal = "BrawlTri",
		HoldAs = "Rifle",
		Name = "TRIANGLES",
		Title = "Triangle laser",
		Icon = "🔺",
		Description = "A rapid stream of purple laser triangles that grow the further they fly. The "
			.. "bars burn; the hole in the middle is safe. Brawl only.",
		Hint = "Hold click: triangles that grow as they fly · hole is safe",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.1,
		Spread = 2.5,
		Range = ACROSS,
		Speed = 560, -- studs/s
		Life = 5.2, -- seconds: 2,910 studs
		Shape = "Triangle", -- (what server and client Career/BrawlWeird's ring code makes of this row)
		Start = 3, -- studs from its middle to a corner as it leaves the muzzle...
		Grow = 0.03, -- ...and this many more for every stud flown (14 studs a second)...
		Most = 90, -- ...up to this: a triangle 156 studs a side
		Twist = 20, -- degrees, from one triangle to the next
		Bar = 3, -- studs thick...
		BarGrow = 0.05, -- ...and this much of its size thicker (7.5 at its biggest)
		Body = 1.5, -- studs: a body's middle may be this far outside a bar
		Live = 52,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.5,
		Kick = 0.35,
		OwnLight = true,
	},
	-- THE HOMING LAUNCHER. Rockets, one every Pace seconds for as long as the button's held, Speed
	-- studs/s on Life seconds of fuel. As one leaves it locks on the rival fighter (not a turret)
	-- nearest its aim, within Cone degrees of it and in sight: one in the air (nothing solid within
	-- Air studs under them) before one on the ground. It keeps that one: it never picks another,
	-- and with nobody locked, or its fighter down, it flies straight. It steers at where they are
	-- (no lead), Turn degrees a second at the most and Steer degrees in all (`steer` below, the
	-- server's and every client's): a fighter flying across it at speed uses its steering up, and
	-- it flies on by and bursts when its fuel is spent; one hovering is hit. It bursts on the first
	-- rival it passes within Touch studs of (anyone's, a turret too), on whatever solid it strikes
	-- (the ground counts) and at the end of its fuel: Hit.BrawlRocket at the middle of the blast to
	-- Hit.BrawlRocketRim at Radius studs, not through a wall; a rival it burst on is at the middle.
	-- At most Live of one fighter's in the air (the oldest bursts where it is): every one fired
	-- flat out for its whole Life.
	-- By the sum (a rocket at 420 studs/s that can turn 50 degrees in all, 120 a second): flown
	-- straight across its line, 135 studs/s or more gets clear at every range (a broom's 150 does,
	-- a carpet's 105 doesn't without its sprint); flown away from it, nothing a fighter rides does.
	-- Hovering, a fighter within 15 degrees of the aim is hit at any range, and out to the cone's
	-- 30 degrees from 170 studs off and further (nearer than that it can't come round in time).
	{
		Id = "BrawlRocket",
		Arsenal = "BrawlRocket",
		HoldAs = "Rifle",
		Name = "HOMING",
		Title = "Homing launcher",
		Icon = "🚀",
		Description = "Rockets, one after another, that home on a rival in the air. Hover and they "
			.. "find you; fly across them at speed and they can't turn enough. Brawl only.",
		Hint = "Hold click: homing rockets · fly fast across them to dodge",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.15,
		Pace = 0.3,
		Range = ACROSS,
		Speed = 420, -- studs/s
		Life = 7, -- seconds of fuel: 2,940 studs
		Turn = 120, -- degrees a second...
		Steer = 50, -- ...and degrees in all: what it has to turn with, from the muzzle to its end
		Cone = 30, -- degrees either side of the aim that it locks within
		Air = 12, -- studs of nothing under a fighter: they're flying
		Touch = 8, -- studs from its path to a rival's middle: it bursts
		Radius = 14, -- the blast's
		Live = 24,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.6,
		Kick = 0.9,
		OwnLight = true,
	},
	-- THE PLASMA CLUSTER BOMB. The fuse orb's bigger relative, and charged: hold the button Charge
	-- seconds (the plasma gathers at the muzzle for everyone to see and hear, and the firer's own
	-- screen counts it down; move as you like; let go for Lose seconds, switch guns or fall and the
	-- charge is lost; Shared.CareerBrawlGuns' CHARGE_BY_BUTTON: the button let go is said by its
	-- client and the charge is lost at once, and clicks that stop coming with no such word lose it
	-- only after Silence seconds) and a giant ball of plasma leaves down the aim by itself. It flies as the
	-- fuse orb does (`fuseOut`) to where it hovers: Out studs out, on to beside the first rival its
	-- aim passes within Near studs of however far off they are, short of anything solid in its
	-- way, and never lower than Clear studs over the ground under it (it climbs to that: into the
	-- sky). There it hovers Hover seconds, swelling from Size to SizeEnd studs across (a rival
	-- inside it is burned, Hit.BrawlPlasmaTouch every Tick seconds), and bursts: Hit.BrawlPlasma at
	-- its middle to Hit.BrawlPlasmaRim at Radius studs, not through a wall.
	-- The burst throws Bombs small plasma bombs out over Throw seconds, every way, to hang
	-- scattered through a ball of sky Spread studs in radius (none into the ground or a wall: one
	-- thrown at something solid goes up instead, and stops short of what's still in its way). That
	-- field stands Hang seconds. A small bomb goes off when a rival comes within Trip studs of it,
	-- and all of them go off in a wave every Wave seconds (the first Arm seconds after the burst;
	-- `fieldAt` below, the one sum the server tests and every client draws), rippling out from the
	-- middle over Ripple seconds; one that has gone off forms again Reform seconds later, until the
	-- field's time is up, when every one still whole goes off together. A small bomb's blast:
	-- Hit.BrawlPlasmaBomb at its middle to Hit.BrawlPlasmaBombRim at BombRadius studs, not through
	-- a wall. None of it touches the one who fired it. After a bomb leaves, the next charge can
	-- begin Wait seconds later, whatever is in hand meanwhile. At most Fields of one fighter's
	-- fields at once (a new burst ends the oldest: its bombs all go off).
	{
		Id = "BrawlPlasma",
		Arsenal = "BrawlPlasma",
		HoldAs = "Rifle",
		Name = "CLUSTER",
		Title = "Plasma cluster bomb",
		Icon = "🎆",
		Description = "Hold the trigger two seconds: a giant ball of plasma flies into the sky, hovers "
			.. "a second and bursts into dozens of small ones that mine that sky for a minute. Brawl only.",
		Hint = "Hold 2 s: a plasma bomb that mines the sky for a minute",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.15,
		Range = ACROSS,
		Charge = 2, -- seconds the button's held, the owner's (5 until 2026-12-17: "2 secs for both to charge")
		-- (Lose was `Hold` until 2026-12-18. Shared.Config's holdGap reads a row's Hold as the pace of
		-- a held button's clicks, so this gun's came half a second apart, the very gap that lost the
		-- charge: three charges of four were lost with the button never let go.)
		Lose = 0.5, -- seconds without the button and the charge is lost
		Silence = 1.5, -- CHARGE_BY_BUTTON: seconds with no click at all before a charge nobody let go of is lost
		Wait = if PLASMA_WAIT_5 then 5 else 15, -- seconds after one leaves before the next charge can begin
		Out = 420, -- studs: where it hovers with nobody near its aim
		Near = 150, -- studs: a rival this near its aim and it flies on to beside them
		Fly = 700, -- studs/s on its way there, taken end to end...
		Quick = 0.6, -- ...and never less than this long getting there
		Clear = 90, -- studs over the ground, at the least, that it hovers
		Hover = 1, -- seconds, the owner's
		Size = 26, -- studs across as it leaves...
		SizeEnd = 36, -- ...and as it bursts
		Tick = 0.25,
		Radius = 60, -- the burst's
		Bombs = 64, -- small ones a burst throws: "dozens"
		BombSize = 7, -- studs across
		Spread = 130, -- studs: the field's radius
		Throw = 0.9, -- seconds they take to fly out to their places
		Arm = 2, -- seconds after the burst before the first wave, and before one can be tripped
		Wave = 4, -- seconds from one wave to the next: fifteen in the minute
		Ripple = 1.5, -- seconds a wave takes from the field's middle to its edge
		Reform = 1.5, -- seconds before one that went off is whole again
		Trip = 20, -- studs: a rival this near a small bomb sets it off
		BombRadius = 36, -- a small bomb's blast
		Hang = 60, -- seconds the field stands: the owner's minute
		Fields = 3, -- of one fighter's at once
		Live = 2, -- of one fighter's giant balls in the air (a third sets the oldest off)
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.5,
		Kick = 1.6,
		OwnLight = true,
	},
}

-- What a hit takes off a rival (Shared.Nights.Career's Brawl.Hit: server Career/BrawlWeird adds
-- these to it by name). Sized for a fighter of 100.
local HIT: { [string]: number } = {
	BrawlSwerve = 5, -- a round (eleven a second)
	BrawlRicochet = 8, -- a shot's beam, once a rival (seven a second)
	BrawlPopper = 22, -- an orb's burst at its middle...
	BrawlPopperRim = 8, -- ...and at its rim
	BrawlDisc = 65, -- a disc, once a rival: devastating, and two a second
	BrawlTrail = 7, -- a quarter second in a line (28 a second for staying in one)
	BrawlGeyser = 7, -- a round of the fan (five of one fan's at the most: 35)
	BrawlGeyserBolt = 14, -- the bolt itself, on someone in its way
	-- (6 till 2026-12-18, the owner: "the swarm gun is pretty op, so if we can just reduce the
	-- damage it does by like half".)
	BrawlSwarm = 3, -- a beam (eight a volley: 24 if every one arrives)
	BrawlFuse = 60, -- the orb's blast at its middle...
	BrawlFuseRim = 20, -- ...and at its rim
	BrawlFuseShard = 12, -- one of the shots it throws (two of one orb's at the most)
	BrawlFuseTouch = 8, -- a quarter second inside the orb before it blows
	BrawlRing = 10, -- a ring's tube, once a rival (eight rings a second; the hole takes nothing)
	BrawlCube = 6, -- a fifth of a second in a cube's beam (30 a second at the most, however many)
	BrawlTri = 7, -- a triangle's bars, once a rival (ten triangles a second; the hole takes nothing)
	BrawlRocket = 30, -- a rocket's blast at its middle (the one it burst on; three and a bit a second)...
	BrawlRocketRim = 10, -- ...and at its rim
	BrawlPlasma = 70, -- the giant ball's burst at its middle...
	BrawlPlasmaRim = 20, -- ...and at its rim
	BrawlPlasmaTouch = 8, -- a quarter second inside the giant ball before it bursts
	BrawlPlasmaBomb = 22, -- one of the small bombs' blasts at its middle...
	BrawlPlasmaBombRim = 8, -- ...and at its rim (14 for one tripped from as far off as it can be)
}

-- BRAWL_ROUND_SPEED: the rounds fly slowly enough to be watched. The owner, 2026-12-17: "maybe
-- bullets are a little bit too fast, because i wanna see them in the distance a bit as i shoot
-- them, but they leave so fast LOL, especially the new ones we added". What's laid over each row
-- (off: every speed as it was). Each still crosses the town (Life is its ACROSS studs at its new
-- speed; `fit` below gives it the room in the air that takes), and each stays well over a flier's
-- 212 studs/s. What a hit takes is untouched.
--   SWERVE     600 → 450 studs/s (its Turn as it was: a tighter circle, 117 studs round for 156)
--   POPPER     600 → 450
--   TRAIL      its line is laid at 1,800 → 900
--   GEYSER     its fan's rounds 1,800 → 900
--   SWARM      500 → 450
--   FUSE       the orb on its way out 900 → 450, its shots 1,450 → 700
--   CUBES      on its way out 900 → 450
--   TRIANGLES  560 → 450
--   CLUSTER    the giant ball on its way out 700 → 450
-- DISCS (300) and HOMING (420) were slow enough and are as they were; RICOCHET's beam is light.
-- RINGS (520) are as they were too: a ring is a hoop ten studs across that grows, easy to follow
-- at that speed, and each is four curved beams reshaped every frame, so the fewer in the air the
-- better.
local BRAWL_ROUND_SPEED = true
local SLOW: { [string]: any } = {
	BrawlSwerve = { Speed = 450, Life = 6.47 },
	BrawlPopper = { Speed = 450, Life = 6.47 },
	BrawlTrail = { LaySpeed = 900 },
	BrawlGeyser = { Speed = 900 },
	BrawlSwarm = { Speed = 450, Life = 6.45 },
	BrawlFuse = { Fly = 450, ShardSpeed = 700 },
	BrawlCube = { Speed = 450 },
	BrawlTri = { Speed = 450, Life = 6.47 },
	BrawlPlasma = { Fly = 450 },
}

-- How many of a fighter's rounds may be in the air at once (Live): as many as are fired in the
-- time one flies, so that at full rate none goes out before it has flown its whole way. The rows
-- above are written that way for the speeds and rates they name; a switch that slows a round or
-- quickens a gun calls this for the row it changed. Never fewer than the row had.
local function fit(row: any)
	local gap: number = row.Pace or row.Cooldown
	if row.Live and row.Life and gap then
		row.Live = math.max(row.Live, math.ceil(row.Life / gap) * (row.Beams or 1))
	end
end

if BRAWL_ROUND_SPEED then
	for _, row in ROWS do
		local over = SLOW[row.Id]
		if over then
			for k, v in over do
				row[k] = v
			end
			fit(row)
		end
	end
end

-- BRAWL_WEIRD_RATE: they fire faster. The owner, 2026-12-17: "also the fire rate of all those new
-- weapons should be much higher". What's laid over each row (off: every rate as it was). What a
-- hit takes is as it was, so a gun does that much more a second (the lead's choice on the owner's
-- behalf: these were sized against 100 health and a brawl fighter has 300). Live grows with the
-- rate (`fit`), so a round still flies its whole way at full rate.
--   SWERVE     a round every 0.09 → 0.05 s (11 → 20 a second)
--   RICOCHET   0.14 → 0.07 s (7 → 14)
--   POPPER     0.11 → 0.06 s (9 → 17)
--   DISCS      0.5 → 0.15 s (2 → 6.7)
--   GEYSER     0.3 → 0.15 s (3.3 → 6.7 fans)
--   SWARM      0.6 → 0.3 s (1.7 → 3.3 volleys of eight)
--   FUSE       1.2 → 0.6 s (0.8 → 1.7 orbs), and Live 4 → 9: each still has its five seconds
--   TRIANGLES  0.1 → 0.07 s (10 → 14)
--   HOMING     0.3 → 0.15 s (3.3 → 6.7 rockets)
--   RINGS      0.12 → 0.08 s (8 → 12.5)
-- Left as they were, and why: TRAIL (twelve lines that hang a minute: a faster gun only reaches
-- twelve sooner), CUBES (0.35 s is 172 in a minute, which is what BRAWL_CUBES_MINUTE's ceiling
-- holds for one fighter), CLUSTER (one ball a charge, and a wait after).
-- A paced gun fires on the click's own clock (Cooldown 0.15 s), so a Pace is a whole number of
-- those.
local BRAWL_WEIRD_RATE = true
local QUICK: { [string]: any } = {
	BrawlSwerve = { Cooldown = 0.05 },
	BrawlRicochet = { Cooldown = 0.07 },
	BrawlPopper = { Cooldown = 0.06 },
	BrawlDisc = { Pace = 0.15 },
	BrawlGeyser = { Pace = 0.15 },
	BrawlSwarm = { Pace = 0.3 },
	BrawlFuse = { Pace = 0.6, Live = 9 },
	BrawlRing = { Cooldown = 0.08 },
	BrawlTri = { Cooldown = 0.07 },
	BrawlRocket = { Pace = 0.15 },
}
if BRAWL_WEIRD_RATE then
	for _, row in ROWS do
		local over = QUICK[row.Id]
		if over then
			for k, v in over do
				row[k] = v
			end
			fit(row)
		end
	end
end

-- BRAWL_CUBES_MINUTE: as many cubes as you like, each for a minute. The owner, 2026-12-17: "also
-- we should be able to put as many cubes as we want, they should wear off in a minute tho", and
-- "like per each fired". Off: twelve a fighter (Live), 45 seconds waiting (Placed), 12 spinning
-- (Spins), as it was. On:
--   Minute    seconds a cube lasts from the moment it was fired, at rest or spinning. One that's
--             set off spins for what's left of its own minute.
--   Most      a ceiling, not a rule of the game: this many of one fighter's out at once (their
--             clone ring's clones' count as theirs), and MostAll in the whole brawl. Past either
--             the oldest goes out, as it did at twelve. One fighter holding the button for the
--             whole minute fires 172, so without the ring theirs never reach Most: every one
--             has its minute. What the ceilings are for is the frame: a cube at rest is cheap
--             and one spinning is not (on the test Mac 300 at rest added 4 ms to a 19 ms frame,
--             300 all spinning 16 ms, 500 all spinning 26 ms; the server under 1 ms at any of them).
local BRAWL_CUBES_MINUTE = true
local CUBES: { [string]: any } = {
	BrawlCube = {
		Minute = 60,
		Most = 180,
		MostAll = 300,
		Description = "Floating green cubes that shine a laser out of every face. Put out as many "
			.. "as you like: each lasts a minute. Set them spinning and their beams sweep the sky. "
			.. "Brawl only.",
	},
}
if BRAWL_CUBES_MINUTE then
	for _, row in ROWS do
		for k, v in CUBES[row.Id] or {} do
			row[k] = v
		end
	end
end

-- CUBE_BEAMS_PIERCE: a cube's beam burns whoever it is drawn across, a wall between or not. The
-- owner, 2026-12-18: "also for the cube gun, my friend said when he was going thru the lasers it
-- made, he wasn't getting hurt". The beams were always drawn through walls (Reach studs out of
-- every face, through whatever stands there), and a wall anywhere between the cube and a rival
-- shielded them: in a town most of a beam's length lies past the first house, so most of what was
-- seen burned nobody. On: the row's Pierce, and server Career/BrawlWeird asks for no wall. Off:
-- shielded by a wall, as it was.
local CUBE_BEAMS_PIERCE = true
if CUBE_BEAMS_PIERCE then
	for _, row in ROWS do
		if row.Id == "BrawlCube" then
			row.Pierce = true
		end
	end
end

local on = BRAWL_WEIRD_GUNS
local rows: { any } = {}
local byId: { [string]: any } = {}
if on then
	for _, row in ROWS do
		if not LEAVE_OUT[row.Id] then
			table.insert(rows, row)
			byId[row.Id] = row
		end
	end
end

-- `n` lines spread evenly over the whole sphere (a Fibonacci lattice), before they're turned.
local function sphere(n: number): { Vector3 }
	local list = table.create(n)
	local golden = math.pi * (3 - math.sqrt(5))
	for i = 0, n - 1 do
		local y = 1 - (i + 0.5) * 2 / n
		local r = math.sqrt(math.max(0, 1 - y * y))
		local a = golden * i
		list[i + 1] = Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
	end
	return list
end

-- `n` lines spread evenly over a cone `half` degrees either side of -Z (a frame's look), before
-- they're turned: the geyser's fan, the same on the server and every client.
local function cone(n: number, half: number): { Vector3 }
	local list = table.create(n)
	local golden = math.pi * (3 - math.sqrt(5))
	local low = math.cos(math.rad(half))
	for i = 0, n - 1 do
		local z = 1 - (i + 0.5) / n * (1 - low)
		local r = math.sqrt(math.max(0, 1 - z * z))
		local a = golden * i
		list[i + 1] = Vector3.new(math.cos(a) * r, math.sin(a) * r, -z)
	end
	return list
end

-- The geyser's fan off a surface: `lines` (cone's) turned by `turn`, and any of them that would
-- start into the surface (`normal`: straight out of it) sent off it instead, as a mirror would.
local function fanWays(lines: { Vector3 }, turn: CFrame, normal: Vector3): { Vector3 }
	local list = table.create(#lines)
	for i, line in lines do
		local dir = turn:VectorToWorldSpace(line)
		local out = dir:Dot(normal)
		if out < 0.04 then
			dir = (dir + normal * (math.abs(out) + 0.04 - out)).Unit
		end
		list[i] = dir
	end
	return list
end

-- `dir` turned towards `want` (both unit) by `most` radians at the most: the steering of
-- everything here that turns, the server's and every client's.
local function turn(dir: Vector3, want: Vector3, most: number): Vector3
	local angle = math.acos(math.clamp(dir:Dot(want), -1, 1))
	if angle <= most then
		return want
	end
	local axis = dir:Cross(want)
	if axis.Magnitude < 1e-4 then
		-- (dead behind it: round any way)
		axis = dir:Cross(if math.abs(dir.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis)
	end
	return CFrame.fromAxisAngle(axis.Unit, most):VectorToWorldSpace(dir).Unit
end

-- `turn` for what has only so much turning in it (a rocket): `dir` turned towards `want` by `most`
-- radians at the most and no more than `left`, and what's left of that afterwards.
local function steer(dir: Vector3, want: Vector3, most: number, left: number): (Vector3, number)
	local by = math.min(math.acos(math.clamp(dir:Dot(want), -1, 1)), most, left)
	if by <= 1e-5 then
		return dir, left
	end
	return turn(dir, want, by), left - by
end

-- How long the fuse orb (or the plasma bomb's giant ball) of `row` takes to get to where it hangs
-- `len` studs out...
local function fuseTime(row: any, len: number): number
	return math.max(row.Quick, len / row.Fly)
end

-- ...and how far it has gone `t` seconds after it was fired: fast at first and slowing evenly to
-- a stop there. What the server tests and every client draws.
local function fuseOut(row: any, t: number, len: number): number
	local k = math.clamp(t / fuseTime(row, len), 0, 1)
	return len * (2 * k - k * k)
end

-- ...and how many studs across it is then, `fuse` seconds being all it has (the fuse orb: its
-- row's Fuse; the giant ball: its flight and its hover).
local function fuseSize(row: any, t: number, fuse: number): number
	local k = math.clamp(t / fuse, 0, 1)
	return row.Size + (row.SizeEnd - row.Size) * k * k
end

-- A plasma field's waves: how many there are in its time...
local function fieldWaves(row: any): number
	return math.floor((row.Hang - row.Arm - row.Ripple) / row.Wave) + 1
end

-- ...and how long after the burst a small bomb goes off in wave `wave` (1, 2, ...), `ripple` being
-- how far out from the field's middle it hangs (0 at the middle, 1 at Spread studs). What the
-- server tests and every client draws.
local function fieldAt(row: any, wave: number, ripple: number): number
	return row.Arm + (wave - 1) * row.Wave + ripple * row.Ripple
end

-- How far the tube of ring `id` (the server's number for it) of `row` is from the ring's middle
-- `age` seconds after it was fired: what the server tests and every client draws.
local function ringRadius(row: any, age: number, id: number): number
	return row.Radius + row.Swing * math.sin(math.pi * 2 * (age / row.Period + (id * row.Ripple) % 1))
end

-- How far the corners of a triangle of `row` are from its middle when it has flown `dist` studs:
-- what the server tests and every client draws. How far it has flown and nothing else.
local function triRadius(row: any, dist: number): number
	return math.min(row.Start + row.Grow * dist, row.Most)
end

-- ...how thick its bars are at that size...
local function triBar(row: any, radius: number): number
	return row.Bar + row.BarGrow * radius
end

-- ...and how triangle `id` (the server's number for it) is turned about its way, in radians.
local function triRoll(row: any, id: number): number
	return math.rad((id * row.Twist) % 120)
end

-- A triangle's corners in its own frame, a stud out from its middle (the first one up).
local TRI_CORNERS = {
	Vector3.new(0, 1, 0),
	Vector3.new(-math.sqrt(3) / 2, -0.5, 0),
	Vector3.new(math.sqrt(3) / 2, -0.5, 0),
}

-- The frame a flat shot flies in: its face square to `way` (its -Z), its +Y as near up as that
-- allows, turned `roll` radians about its way.
local function faceOn(way: Vector3, roll: number): CFrame
	local up = if math.abs(way.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAt(Vector3.zero, way, up) * CFrame.Angles(0, 0, roll)
end

-- How a cube sits when it comes to rest: level, its front face down the heading of `way` (the
-- aim it was fired along).
local function cubeBase(way: Vector3): CFrame
	local flat = Vector3.new(way.X, 0, way.Z)
	return if flat.Magnitude > 0.05 then CFrame.lookAt(Vector3.zero, flat.Unit) else CFrame.identity
end

-- ...and how cube `id` (the server's number for it) of `row` is turned `t` seconds after it was
-- set off (0 or less: not yet), from `base`: what the server tests and every client draws. It
-- spins about its own up, getting up to speed over Ramp seconds, while that axis turns over about
-- a level line through the cube (which one: by its id).
local function cubeTurn(row: any, id: number, base: CFrame, t: number): CFrame
	if t <= 0 then
		return base
	end
	local ramp: number = row.Ramp
	local spun = math.rad(row.Spin) * (if t < ramp then t * t / (2 * ramp) else t - ramp / 2)
	local a = (id * 0.618034) % 1 * math.pi * 2
	local over = CFrame.fromAxisAngle(Vector3.new(math.cos(a), 0, math.sin(a)), math.rad(row.Tumble) * t)
	return base * over * CFrame.Angles(0, spun, 0)
end

-- Which way is up for a disc flying down `way` (DISC_FLAT): the face of a plate thrown that way,
-- as near straight up as its way allows. What the server tests by and every client draws by.
local function discUp(way: Vector3): Vector3
	local up = if math.abs(way.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAt(Vector3.zero, way, up).UpVector
end

local popper = byId.BrawlPopper ~= nil
local cubes = byId.BrawlCube ~= nil

return {
	On = on,
	Rows = rows, -- (none with the switch off; less whatever LEAVE_OUT names)
	Row = byId,
	Hit = if on then HIT else {},
	Colors = COLORS,
	Event = "BrawlWeird", -- (Net.Event's kind: everything the server tells the clients about these)
	DiscFlat = DISC_FLAT, -- (the disc launcher's discs fly flat, as a plate thrown)
	discUp = discUp,
	-- The second input, the one "set them off" button of the set: "Drive" { career = Request, pop =
	-- true } from the client (server Career/BrawlWeird's onRequest), on these keys while the popper
	-- (its orbs burst) or the cube gun (its cubes spin) is in hand. Free there: a brawl has no
	-- reloads (UI/Hotbar's R passes with nothing to change), and client Career/Carry's throw on the
	-- same three is bound over this only while something is carried.
	Request = "Weird",
	-- (Shared.CareerBrawlGuns' CHARGE_BY_BUTTON: the plasma bomb's charge is held by the button. Its
	-- client's word that the button came up is "Drive" { career = Request, up = true }.)
	ChargeByButton = BrawlGunsShared.ChargeByButton,
	ChargeGrace = BrawlGunsShared.ChargeGrace, -- (its CHARGE_UP_GRACE)
	chargeSilence = BrawlGunsShared.chargeSilence,
	Pop = {
		Keys = { Enum.KeyCode.R, Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2 },
	},
	-- Its row for the list of controls (UI/KeyList's KEYS holds this very table). "never": not
	-- listed. Client Career/BrawlWeird sets its `when` to "job" while a brawl is on and back to
	-- "never" when it isn't, so the line stands in a brawl and on no other job. Left alone it is
	-- "job" (listed on any job) with either gun in the build, "never" with neither.
	KeyRow = {
		2,
		if popper or cubes then "job" else "never",
		"R-click / R",
		"LT",
		if popper and cubes
			then "set off orbs · cubes"
			elseif cubes then "spin your cubes (CUBES)"
			else "burst your orbs (POPPER)",
	},
	SetOff = popper or cubes, -- (is there anything the second input sets off)
	Slow = BRAWL_ROUND_SPEED, -- (rounds slow enough to watch, so more of them in the air)
	Quick = BRAWL_WEIRD_RATE, -- (they fire faster, so more again)
	-- Where client/Avatar holds a gun, from the eyes along the aim (its GUN_HOLD, by the row's
	-- HoldAs; Shared.CareerBrawlGuns keeps the same two): the muzzle a shot leaves from is this and
	-- the model's own tip.
	Holds = {
		Rifle = CFrame.new(0.3, -0.55, -0.85),
		Minigun = CFrame.new(0.34, -0.8, -0.6),
	},
	sphere = sphere,
	cone = cone,
	fanWays = fanWays,
	turn = turn,
	steer = steer,
	fuseTime = fuseTime,
	fuseOut = fuseOut,
	fuseSize = fuseSize,
	fieldWaves = fieldWaves,
	fieldAt = fieldAt,
	ringRadius = ringRadius,
	triRadius = triRadius,
	triBar = triBar,
	triRoll = triRoll,
	TriCorners = TRI_CORNERS,
	faceOn = faceOn,
	cubeBase = cubeBase,
	cubeTurn = cubeTurn,
}
