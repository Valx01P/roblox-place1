-- ModuleScript → ReplicatedStorage.Shared.CareerBrawlGuns
-- The town brawl's own guns: five weapons made for a fast fight in the air, in every fighter's
-- hands while a brawl is on and nowhere else. Requires nothing (Shared.Config requires it).
--
-- 2026-12-16, the owner: "also brawl mode is way more fun in mid air, so if you can add some more
-- guns in brawl mode only that shoot everywhere in 3d dimensions or have really high spread or
-- fire right or cool visual effects, some energy, explosive, ballistic, which would make air
-- battles between pvp players more fun".
-- And the same day: "ensure you're adding really fun brawl mode only weapons, infinite ammo of
-- course like the rest, for like fast paced high velocity battles in the air, ground, and such,
-- that's really visually stunning and fun", "and that there is a napalm minigun, the goal of
-- these new weapons is high fire rate, and spread so they are actually feasible in a fast moving
-- air battle and can actually hit their mark sometimes, and look visually spectacular as well".
--
-- The one switch for all five. `false`: the brawl exactly as it was: no rows, no hotbar squares,
-- nothing lent, the server part not listed (Server.Nights.Career's PARTS) and the client part
-- inert.
local BRAWL_AIR_GUNS = true

-- 2026-12-18, the owner: "also i dont like the nova gun, you can get rid of it". `false`: no NOVA:
-- its row is taken out of ROWS below before anything reads them, so it has no hotbar square, is
-- lent to nobody and can't be fired (these guns are never sold or saved: Shared.Config). Its
-- code in server and client Career/BrawlGuns stays, unreached. `true`: back as it was.
local BRAWL_NOVA = false

-- 2026-12-17, the owner: "also the napalm minigun should shoot out blasts the size of the regular
-- napalm gun, it's basically a full auto napalm". Every round of the napalm minigun's is a blast
-- of the napalm launcher's size (NAPALM_BLASTS below, laid over its row): it bursts where it
-- lands as a glob of the launcher's does, catching every rival within the launcher's own burst
-- radius (Config.Guns.NapalmLauncher.GlobRadius: server and client Career/BrawlGuns read it there,
-- so the two stay one size), and the fire it leaves on the ground is as wide as the launcher's
-- patch (Config.Flame.PatchRadius). One blast a tick where there were two small rounds.
-- `false`: the rounds and the patches exactly as they were: two small burning rounds a tick that
-- hurt only the body they land on, a 3 stud patch for 3 seconds, the old numbers and the old
-- look (the row as written below, and Hit.BrawlNapalm 4).
local NAPALM_MG_BLASTS = true

-- 2026-12-17, the owner: "another cool weapon would be the super laser only for brawl mode, that
-- shots just one huge continous laser blast while you hold your click". A sixth gun, the brawl's
-- alone and lent with the other five by the same rules (LASER_ROW below): one thick beam from the
-- gun along the aim for exactly as long as the button is down.
-- `false`: no such gun: no row, no hotbar square, nothing lent, nothing fired or drawn.
local BRAWL_SUPER_LASER = true

-- 2026-12-17, the owner: "also a spiral laser minigun would be useful, like it rotates rapidly and
-- shoots large spiraling laser beams, again all these brawl weapons have basically map level
-- range". A seventh gun, the brawl's alone and lent with the others by the same rules (SPIRAL_ROW
-- below): a minigun of three barrels that spin, and for as long as the button is down three thick
-- beams that leave them and twist round the aim line, the twist turning with the barrels. It's a
-- wide weapon: what the three beams pass through is what's hurt (`spiralNear`), not one line.
-- `false`: no such gun: no row, no hotbar square, nothing lent, nothing fired or drawn.
local BRAWL_SPIRAL_LASER = true

-- 2026-12-17, the owner: "another cool weapon would be like a super gigantic laser, that you have
-- to charge for 5 seconds and it releases a huge massive width / area lasers, and it can also
-- destroy buidlings and whatever". An eighth gun, the brawl's alone and lent with the others by
-- the same rules (GIANT_ROW below): the button held for ChargeUp seconds charges it (five as asked,
-- two since the same day: "the giant should take 2 secs to charge"), where everyone
-- can see and hear it coming, and then it lets go one beam thirty studs across and as long as the
-- town along the aim, for a moment. Every rival inside it is hurt, through walls, and what the
-- town is made of in its path is broken by the game's own ways of breaking it (server
-- Career/BrawlGuns, its header: Career/Demolish for the buildings, Career/Ram for what stands in
-- the street, server/Gun for the cars).
-- `false`: no such gun: no row, no hotbar square, nothing lent, nothing charged, fired or drawn.
local BRAWL_GIANT_LASER = true

-- 2026-12-17, the owner: "also the mega laser that takes two secs to charge, should fire for five
-- secs continously as the mega laser once you charge it, unless you click again to stop it". The
-- giant laser's charge is as it was; the beam it lets go then stays on for the row's Sustain
-- seconds with no button held, and it's the gun's: it follows its fighter's aim, as every held
-- laser here does. A rival takes the row's Burn for each second they're inside it, and what the
-- town is made of is wrecked where the beam is as it moves. A fresh press of the button ends it
-- at once (one made after the button has been up: the button still down from the charge
-- doesn't), as do taking out another weapon, going down and the brawl ending. (GIANT_ROW's own
-- header below, and server Career/BrawlGuns'.)
-- `false`: the gun as it was: one beam on a fixed line for the row's Lasts (a second), and
-- Hit.BrawlGiant once off whoever's in it.
local GIANT_SUSTAINED = true

-- 2026-12-18, the owner: "the 2 second chargable big caster ... we cant charge it up easily, ensure
-- we can charge it while moving, as we just need to hold the click, same for the other hold and
-- click charge weapon". A charge was kept by the held button's clicks reaching the server no more
-- than the row's Lose apart (0.4 s here, half a second the plasma bomb's): one hitch that long of
-- a frame or of the network and all of it was gone, however still the finger. `true`: the button
-- holds the charge. Its client says the moment the button comes up ("Drive" { career =
-- "BrawlGiant", up = true }; the plasma bomb's { career = "Weird", up = true }) and the charge is
-- lost then, as it always was; with no such word it stands through a silence of the row's
-- Silence seconds (a client that's gone quiet, and nothing else). The one switch for both charge
-- weapons: Shared.CareerBrawlWeird takes it from here. `false`: as it was, lost Lose seconds
-- after the last click.
local CHARGE_BY_BUTTON = true
-- 2026-12-18, the owner, with CHARGE_BY_BUTTON in: "the cluster plasma bomb is still buggy when
-- loading, like i'll be loading it middair for an attack and then it will stop". Seen in a test
-- window that day: every flight key left a charge alone, and a button that came up for a tenth of
-- a second lost it (a finger's flutter on a trackpad is that), as did the light key beside D
-- (UI/Hotbar's lightKey now waits for the button). The grace: the client says the button is up
-- only once it has stayed up this many seconds; down again sooner and the charge goes on as if
-- it had never come up (UI/Hotbar.upFor; client Career/BrawlGuns and BrawlWeird ask it). For
-- both charge weapons. 0: said the moment it comes up, as it was.
local CHARGE_UP_GRACE = 0.35

-- 2026-12-17, the owner: "i feel like all the weapons we made for the brawl mode should also have
-- much longer range", and then: "stupid long range, like whole map range". Every one of them
-- reaches right across the town: its reach is the playable box's own diagonal, corner to corner
-- and floor to ceiling, measured off the map that stands (server Career/BrawlGuns reads the
-- Neighborhood's Bounds and calls `setReach` below; it tells the clients on GameState, ReachAttr, and
-- client Career/BrawlGuns calls it too), not a number written here. What would end a shot short
-- of that keeps up (FAR below, laid over the rows): what flies, flies fast enough to cross the
-- town in a second or two and stays in the air for as long as that takes; a round is drawn
-- arriving no later than it did at its old full range.
-- `false`: every reach, speed and time in the air exactly as it was (the rows as written below),
-- and the server and the clients step and draw them as they did.
local BRAWL_GUN_REACH = true

-- 2026-12-17, the owner: "i'd also prefer faster fire rate on all of them". Each fires two thirds
-- again as fast: the gap between two shots (its Cooldown; the super laser's Tick, its beam's bite)
-- is FASTER of what it was. So that what a gun takes off someone in a second is what it was, each
-- hit's share (Hit below) is FASTER of what it was too; the fire the napalm leaves is the brawl's
-- own and isn't touched.
-- `false`: every Cooldown, the laser's Tick and every share exactly as written below.
local BRAWL_GUN_RATE = true
local FASTER = 0.6

-- Where they live:
--   • Rows below, as Config.Guns' (the fields server/Gun.use, client/Gun.fire, client/Avatar and
--     UI/Hotbar read). Shared.Config adds each to Config.Guns, Config.Items and the end of
--     Config.ItemOrder, and NOT to Config.Gear: so none is sold (the store, a buy square), saved
--     (server/Data's Gear record), handed to a tester (Data.testUnlock) or armed by the economy.
--   • Whose they are: the player attribute "Gear_<Id>", true only while the fighter's "Brawl"
--     attribute is (server Career/BrawlGuns sets and clears it with the brawl's own loan).
--   • What a shot does: server Career/BrawlGuns (server/Gun's arsenalFor hooks, by each row's
--     Arsenal word). Every hit goes through Career/Brawl with the shooter named, and none of
--     them can reach its owner.
--   • What a shot looks and sounds like: client Career/BrawlGuns, off the one event below.
-- Each is Unlimited (no rounds, no magazine, no reload), fires for as long as the button's held
-- (Auto), and is made to land on someone crossing the sky at speed: by its rate and its spread,
-- by a burst's reach, or by turning after them.

-- Their colours, one each (the held models, server Career/BrawlGunLooks; the effects, client).
local COLORS = {
	Flak = Color3.fromRGB(255, 70, 55), -- red: a shell's motor and its burst
	FlakCore = Color3.fromRGB(255, 226, 200),
	Tracer = Color3.fromRGB(120, 255, 100), -- green: the scatter gun's rounds...
	TracerHot = Color3.fromRGB(232, 255, 214), -- ...one in four of them white-hot
	Nova = Color3.fromRGB(236, 222, 255), -- violet: a nova bolt's core...
	NovaGlow = Color3.fromRGB(150, 80, 255), -- ...and everything round it
	Seeker = Color3.fromRGB(70, 215, 255), -- cyan: an orb, its wake and its arcs
	SeekerCore = Color3.fromRGB(224, 250, 255),
	Napalm = Color3.fromRGB(255, 140, 40), -- orange fire: the napalm minigun's rounds...
	NapalmCore = Color3.fromRGB(255, 220, 120), -- ...their middles...
	NapalmDeep = Color3.fromRGB(205, 52, 20), -- ...and where the flames go out
	Laser = Color3.fromRGB(255, 50, 200), -- magenta: the super laser's beam...
	LaserCore = Color3.fromRGB(255, 240, 252), -- ...and its white-hot middle
	Spiral = Color3.fromRGB(255, 205, 40), -- gold: the spiral laser minigun's three beams...
	SpiralCore = Color3.fromRGB(255, 250, 222), -- ...and their white-hot middles
	Giant = Color3.fromRGB(60, 120, 255), -- blue: the giant laser's charge and its beam...
	GiantCore = Color3.fromRGB(226, 240, 255), -- ...and its white-hot middle
}

local ROWS: { any } = {
	-- EXPLOSIVE. Shells, each up to Spread degrees off the aim, that fly straight and burst in
	-- the air: beside the first rival one passes within Fuse studs of, on whatever it strikes, or
	-- at the end of its flight. The burst takes Hit.BrawlFlak at its middle down to
	-- Hit.BrawlFlakRim at Radius studs, not through a wall.
	{
		Id = "BrawlFlak",
		Arsenal = "BrawlFlak",
		HoldAs = "Rifle",
		Name = "FLAK",
		Title = "Flak cannon",
		Icon = "💥",
		Description = "A stream of shells that burst in the air beside whoever they pass. Brawl only.",
		Hint = "Hold click: shells that burst beside whoever they pass, five a second",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.2,
		Spread = 3.5,
		Range = 300,
		Speed = 420, -- studs/s
		Life = 0.7, -- seconds in the air: about 290 studs
		Fuse = 10, -- studs from a rival's middle that set it off
		Radius = 14, -- the burst's
		Damage = 1, -- (a row's fields the game's guns all have: nothing of these reads them)
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 12,
		Lift = 6,
		Length = 3.3,
		Kick = 0.9,
		OwnLight = true,
	},
	-- BALLISTIC. Every Cooldown, Pellets rounds each up to Spread degrees off the aim, Range studs
	-- or to the first thing in the way. A round takes Hit.BrawlScatter (the brawl's Head × that in
	-- the head).
	{
		Id = "BrawlScatter",
		Arsenal = "BrawlScatter",
		HoldAs = "Rifle",
		Name = "SCATTER",
		Title = "Scatter gun",
		Icon = "🎆",
		Description = "Seven barrels and no aim to speak of: it fills the sky with green. Brawl only.",
		Hint = "Hold click: a wide cone of rounds, eighty a second",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.1,
		Pellets = 8,
		Spread = 8,
		Range = 200,
		RoundSpeed = 700, -- studs/s: how fast a round is drawn crossing the sky
		Damage = 0.15, -- (a creature's health, and × 4 a car's: about the minigun's a second)
		HeadDamage = 0.3,
		StunHit = 0.1,
		Noise = 400,
		Force = 10,
		Lift = 5,
		Length = 3.1,
		Kick = 0.4,
		OwnLight = true,
	},
	-- ENERGY, every way at once. Bolts leave from where you are along Bolts lines spread evenly
	-- over the whole sphere (turned a new way each time), Speed studs/s out to Reach studs or the
	-- first wall. A rival a bolt passes within Touch studs of takes Hit.BrawlNova, once a nova.
	{
		Id = "BrawlNova",
		Arsenal = "BrawlNova",
		HoldAs = "Rifle",
		Name = "NOVA",
		Title = "Nova",
		Icon = "✨",
		Description = "Rings of bolts thrown every way at once: up, down and behind you. Brawl only.",
		Hint = "Hold click: bolts in every direction at once, sixty a burst",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.35,
		Range = 90,
		Bolts = 60,
		Speed = 200, -- studs/s
		Reach = 90, -- studs
		Touch = 6, -- studs from a bolt's line to a rival's middle
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.5,
		Kick = 0.7,
		OwnLight = true,
	},
	-- ENERGY, seeking. Orbs that turn after the nearest rival ahead of them (within Cone degrees
	-- of their way and Seek studs, not behind a wall), Turn degrees a second at the most. One
	-- bursts within Fuse studs of a rival, on whatever it strikes, or after Life seconds: Hit.
	-- BrawlSeeker at its middle to Hit.BrawlSeekerRim at Radius studs. A burst that caught someone
	-- arcs on to up to Arcs more rivals within ArcReach studs: Hit.BrawlSeekerArc each. At most
	-- Live orbs of one fighter's in the air (the oldest goes out).
	{
		Id = "BrawlSeeker",
		Arsenal = "BrawlSeeker",
		HoldAs = "Rifle",
		Name = "SEEKER",
		Title = "Seeker",
		Icon = "🌟",
		Description = "Orbs that turn after whoever is flying. One that lands arcs on to the rivals "
			.. "near it. Brawl only.",
		Hint = "Hold click: orbs that turn after the nearest rival ahead, three a second",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.3,
		Range = 200,
		Speed = 220, -- studs/s: faster than anyone flies
		Life = 2.2, -- seconds
		Turn = 240, -- degrees a second
		Cone = 85, -- degrees either side of its way that it looks for someone
		Seek = 170, -- studs
		Fuse = 6,
		Radius = 8,
		Arcs = 2,
		ArcReach = 40,
		Live = 9,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.9,
		Kick = 0.6,
		OwnLight = true,
	},
	-- FIRE. The napalm minigun: six barrels that turn. After SpinUp seconds held, every Cooldown
	-- it throws Pellets burning rounds, each up to Spread degrees off the aim, Range studs or to
	-- the first thing in the way. A round takes Hit.BrawlNapalm and leaves what it lands on
	-- burning: a rival is alight Burn seconds (the brawl's own fire, Hit.Fire a quarter second,
	-- the shooter's doing); the ground or a wall keeps a small patch of fire PatchLife seconds,
	-- which burns any rival within PatchRadius of it the same way. Never its owner. The patches
	-- are few: one new one every PatchGap seconds a fighter at the most, none within PatchApart
	-- studs of another of theirs (that one's kept going instead), Patches of one fighter's at once
	-- (the oldest goes out).
	{
		Id = "BrawlNapalm",
		Arsenal = "BrawlNapalm",
		HoldAs = "Minigun",
		Name = "NAPALM MG",
		Title = "Napalm minigun",
		Icon = "🔥",
		Description = "Six barrels pouring out burning rounds. What they land on keeps burning a "
			.. "few seconds, and so does whoever touches it. Brawl only.",
		Hint = "Hold click: spin up, then a wide stream of fire that sticks where it lands",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		SpinUp = 0.3,
		Cooldown = 0.07,
		Pellets = 2,
		Spread = 6.5,
		Range = 170,
		RoundSpeed = 420, -- studs/s: how fast a round is drawn crossing the sky
		Burn = 1.5, -- seconds a rival a round landed on stays alight
		PatchLife = 3,
		PatchRadius = 3,
		PatchGap = 0.2,
		PatchApart = 3,
		Patches = 8,
		Damage = 0.2,
		HeadDamage = 0.4,
		StunHit = 0.1,
		Noise = 400,
		Force = 10,
		Lift = 5,
		Length = 3.3,
		Kick = 0.3,
		OwnLight = true,
	},
}

-- BRAWL_NOVA off: no such row.
if not BRAWL_NOVA then
	for i, row in ROWS do
		if row.Id == "BrawlNova" then
			table.remove(ROWS, i)
			break
		end
	end
end

-- What a hit takes off a rival's 100 (Shared.Nights.Career's Brawl.Hit: server Career/BrawlGuns
-- adds these to it by name, so Career/Brawl's own shot, hit and splash count them). The napalm's
-- fire is the brawl's own "Fire" (5 a quarter second), as every other fire there.
-- (As written, at each gun's rate as written. With BRAWL_GUN_RATE each is FASTER of this, below.)
local HIT: { [string]: number } = {
	BrawlFlak = 24, -- a shell's burst at its middle (five a second)...
	BrawlFlakRim = 8, -- ...and at its rim
	BrawlScatter = 5, -- a round (eight a burst, ten bursts a second)
	BrawlNova = 18, -- a bolt, once a nova (nearly three novas a second)
	BrawlSeeker = 22, -- an orb's burst at its middle (three a second)...
	BrawlSeekerRim = 9, -- ...and at its rim
	BrawlSeekerArc = 10, -- the arc on to another rival
	BrawlNapalm = 4, -- a round (two a tick, fourteen ticks a second), and then the fire
}

-- BRAWL_SUPER_LASER. ENERGY, one beam. For as long as the button is held: after WindUp seconds
-- (it swells from a thread to its full size) one beam from the gun along the aim to the first
-- thing it can't shine through, Range studs at the most. It goes through fighters, so everyone it
-- crosses is in it, and through what can be seen through (anything SeeThrough clear or more: a
-- pane, a wire fence), not through a wall. Every Tick seconds the server takes Hit.BrawlLaser off
-- each rival whose body (its middle, its head or its legs) is within Width studs of the beam's
-- line, with no wall between the line and them; every Land seconds what its end is on takes
-- Damage as a round's would (a car, a creature). Never its owner. It's off the moment the button
-- is let go (the client says so), or Linger seconds after the last word that it's still down.
-- Cooldown is only how often a held button says that; AimEvery, how often it says where the beam
-- is pointed.
local LASER_ROW = {
	Id = "BrawlLaser",
	Arsenal = "BrawlLaser",
	-- (At the hip, low on the right: held to the eye its beam would leave down your line of sight
	-- and hide whoever it's on.)
	HoldAs = "Minigun",
	HoldNudge = Vector3.new(0.12, -0.1, 0),
	Name = "S-LASER",
	Title = "Super laser",
	Icon = "🔆",
	Description = "One huge beam for as long as you hold the button, through everyone it crosses. Brawl only.",
	Hint = "Hold click: one huge laser beam for as long as you hold", -- (one line: 60 characters at the most)
	Price = 0,
	Only = "Career",
	Unlimited = true,
	Auto = true,
	Beam = true,
	Cooldown = 0.1,
	Range = 400,
	WindUp = 0.3,
	Tick = 0.05,
	Width = 2,
	SeeThrough = 0.3,
	Land = 0.25,
	Linger = 0.35,
	AimEvery = 0.066,
	Damage = 3,
	HeadDamage = 3,
	StunHit = 0.2,
	Noise = 300,
	Force = 10,
	Lift = 5,
	Length = 2.7,
	Kick = 0.1,
	OwnLight = true,
}
if BRAWL_AIR_GUNS and BRAWL_SUPER_LASER then
	table.insert(ROWS, LASER_ROW)
	HIT.BrawlLaser = 2 -- a twentieth of a second in the beam: 40 a second held on someone
end

-- BRAWL_SPIRAL_LASER. ENERGY, three beams in a twist. A minigun: after SpinUp seconds held (its
-- barrels winding up, as the napalm minigun's) and for as long as the button stays down, three
-- beams leave its three barrels and wind round the aim line as they go out, to the first thing
-- the aim line can't shine through (Range studs at the most). Everything about being on, aimed
-- and off is the super laser's (the same code on the server and on every client: a Beam row).
-- Its shape, `Spiral`:
--   Beams    how many strands, evenly round the line
--   Start    studs from the line at the muzzle (the ring its barrels sit on)...
--   Radius   ...opening out to this many, most of the way there within Open studs (so it's a few
--            studs round the aim a short way from the gun and stays that wide across the town)
--   Pitch    studs to a full turn of the twist at the muzzle, and Loosen more for every stud out
--            (15 at the gun, 45 at 100 studs, 165 at 500: a dozen turns to the far end of the
--            town, each as easy to see from where it is)
--   Spin     turns a second the whole twist goes round with the barrels (by the server's clock,
--            `spiralSpin`: so the twist that's drawn is the twist that hurts)
--   Thick    studs across a strand is drawn at its full size
-- Who it hurts: every Tick the server takes Hit.BrawlSpiral off each rival whose body (its
-- middle, its head or its legs) is within Width studs of the middle of any of the three strands
-- as they are and as they've swept round since the last Tick, with no wall between the aim line
-- and them. Width is more than Radius, so someone dead on the aim line is always in it; the
-- further off the line, the less of each turn a strand is on them (nothing past Radius + Width).
local SPIRAL_ROW = {
	Id = "BrawlSpiral",
	Arsenal = "BrawlSpiral",
	HoldAs = "Minigun", -- (at the hip, as the laser minigun and the super laser are)
	HoldNudge = Vector3.new(0.12, -0.1, 0),
	Name = "SPIRAL",
	Title = "Spiral laser minigun",
	Icon = "🌀",
	Description = "Three barrels that spin and three huge laser beams that twist round your aim for as "
		.. "long as you hold the button, right across town. Brawl only.",
	Hint = "Hold click: spin up, then huge spiralling laser beams", -- (one line: 60 characters at the most)
	Price = 0,
	Only = "Career",
	Unlimited = true,
	Auto = true,
	Beam = true,
	SpinUp = 0.3,
	Cooldown = 0.1,
	Range = 400,
	WindUp = 0.15,
	Tick = 0.05,
	Width = 4.5,
	Spiral = { Beams = 3, Start = 0.16, Radius = 4, Open = 25, Pitch = 15, Loosen = 0.3, Spin = 3, Thick = 3 },
	SeeThrough = 0.3,
	Land = 0.25,
	Linger = 0.35,
	AimEvery = 0.066,
	Damage = 3,
	HeadDamage = 3,
	StunHit = 0.2,
	Noise = 300,
	Force = 10,
	Lift = 5,
	Length = 2.8,
	Kick = 0.12,
	OwnLight = true,
}
if BRAWL_AIR_GUNS and BRAWL_SPIRAL_LASER then
	table.insert(ROWS, SPIRAL_ROW)
	HIT.BrawlSpiral = 1.5 -- a twentieth of a second in a strand: 30 a second on someone dead on the aim line
end

-- NAPALM_MG_BLASTS: what's laid over the napalm minigun's row and its share of a rival's health.
-- After SpinUp, every Cooldown it throws Pellets blasts, each up to Spread degrees off the aim,
-- straight and at once to the first thing in the way (Range studs at the most): not lobbed as
-- the launcher's glob is, so it still lands on someone crossing the sky. A blast goes off where
-- it lands, or beside the first rival its line passes within Fuse studs of (so a near miss in the
-- air still catches them). It takes Hit.BrawlNapalm off the fighter it landed on and off anyone
-- at its middle, down to BlastRim of that at the launcher's burst radius, not through a wall;
-- whoever it catches is alight Burn seconds. Landed on the world it leaves fire there, as wide as
-- the launcher's patch, that burns any rival in it (the brawl's Fire, a quarter second) for
-- PatchLife seconds. Never its owner.
-- What's capped, for the server's and every client's sake (a full auto stream of the launcher's
-- fires would be hundreds of them): one new fire every PatchGap seconds a fighter, none within
-- PatchApart studs of another of theirs (that one's kept going instead: the launcher's own rule,
-- Config.Flame.PatchMerge), Patches of one fighter's at once (the oldest goes out), and each
-- burns PatchLife seconds where the launcher's burns a minute. A fire is three numbers on the
-- server and nothing in the place; the clients draw it from a fixed pool.
local NAPALM_BLASTS = {
	Description = "Six barrels pouring out napalm: every round bursts as big as the launcher's. "
		.. "What it lands on burns, and so does whoever is near. Brawl only.",
	Hint = "Hold click: spin up, then full auto napalm blasts", -- (one line: 60 characters at the most)
	Blast = true,
	Pellets = 1,
	BlastRim = 0.4, -- × a blast's share, at its rim
	Fuse = 4, -- studs from a rival's middle that set one off as it passes
	PatchLife = 8,
	PatchGap = 0.25,
	PatchApart = 5,
	Patches = 10,
}
-- A blast at its middle, down to BlastRim of it at the rim: one a tick, fourteen ticks a second, and
-- then the fire. (The launcher's one glob takes 25, three or four times a second.)
local NAPALM_BLAST_HIT = 5

if BRAWL_AIR_GUNS and NAPALM_MG_BLASTS then
	for _, row in ROWS do
		if row.Id == "BrawlNapalm" then
			for k, v in NAPALM_BLASTS do
				row[k] = v
			end
		end
	end
	HIT.BrawlNapalm = NAPALM_BLAST_HIT
end

-- BRAWL_GUN_RATE: every gap and every share, FASTER of itself. (The laser's Cooldown is only how
-- often a held button says it's still down: its Tick is what bites.)
if BRAWL_AIR_GUNS and BRAWL_GUN_RATE then
	for _, row in ROWS do
		if row.Beam then
			row.Tick *= FASTER
		else
			row.Cooldown *= FASTER
		end
	end
	for name, amount in HIT do
		HIT[name] = amount * FASTER
	end
end

-- BRAWL_GIANT_LASER. ENERGY, one enormous beam after a long charge. (Here, after BRAWL_GUN_RATE's
-- overlay: nothing of this is a rate to be made faster. The charge's seconds are the owner's:
-- five at first, then "the giant should take 2 secs to charge, as well as the other gun".)
-- The charge: the button held (its clicks, Cooldown apart, each checked by server/Gun.use) for
-- ChargeUp seconds by the server's clock. Moving and flying go on as ever. Lose seconds with no
-- click (the button let go, another weapon taken out, the fighter down) and the charge is lost,
-- all of it. (CHARGE_BY_BUTTON, the top: the button let go is said by its client and the charge is
-- lost at once; clicks that stop coming with no such word lose it only after Silence seconds.)
-- Every client draws the charge from one player attribute (GiantCharge below: the
-- server's time it began), and the fighter charging has a bar under their crosshair.
-- The beam: at ChargeUp it goes off by itself, down the aim of that moment. A fixed line from the
-- eyes for Range studs, or to the ground if it's pointed at it: nothing else stops it. Start studs
-- round the line at the gun, opening to Width studs round it Flare studs out and that wide from
-- there on (`giantRadius`). It lasts Lasts seconds (drawn swelling over Swell and dying away over
-- Fade after that). Each rival whose body is inside it at any time while it lasts, wall or no
-- wall, takes Hit.BrawlGiant once: all of it on the line, down to Rim of it at the beam's edge
-- (looked for every Looks seconds). Never its owner. Then Rest seconds before the next charge
-- can begin.
-- What it wrecks, `Wreck` (server Career/BrawlGuns' header says by which of the game's own ways):
--   Step, Radius, Cap, Force, Volume   the buildings: a blast of Career/Demolish's every Step studs
--            of the line that has any of a building within the beam (Least parts of one at the
--            least), Radius studs round, Cap parts at the most, flung Force as hard as a fireball
--            flings them, heard at Volume of its own level after the first two
--   Front    studs a second the wrecking runs out along the beam from the gun...
--   AFrame, Ms, Air, Most, For   ...held to this many blasts a frame, this many milliseconds of
--            them a frame, none that could put more than Air pieces in the air, Most pieces a beam
--            and For seconds after it went off (what's left of its path then stands)
--   Knock    studs a second: what stands in the street is knocked down as by a car going that fast
--            (PropSlack: studs past the beam's edge that one's middle may be)
--   Car      what a car, a police car, a pump or the helicopter in it takes (CarSlack: as PropSlack)
-- GIANT_SUSTAINED (the switch at the top). The charge is as above. The beam it lets go is on for
-- Sustain seconds with no button held, and it's the gun's: its line is from the eyes down the aim
-- its fighter's client says it has (AimEvery seconds apart: a direction and no more), found again
-- every frame, to the ground or Range studs. Every Looks seconds each rival inside it takes that
-- tick's share of Burn: Burn a second on its line, down to Rim of that at its edge, wall or no
-- wall, never its owner (Burn 200: a fighter of 300 held on its line is down in a second and a
-- half). It ends at Sustain, at a fresh press of the button (the client's word of one made after
-- the button has been up: the button still down from the charge isn't one), when another weapon
-- is taken out, when its fighter goes down, and with the brawl. Then Rest seconds, however it
-- ended. What it wrecks is looked for where the beam is, again and again as it moves (`Wreck`):
--   Sweep    seconds between two looks at the town along the beam
--   Again    seconds before a stretch the beam is still on is blasted again, and a car in it hit
--            again (a stretch a blast found nothing left in isn't blasted again by that beam)
--   Hedges   seconds between two looks at the hedges it crosses
--   AFrame, Ms   as above, each frame the beam is on: the blasts a frame, and their milliseconds
--   HeldAir  no blast that could put more than this many pieces in the air (in place of Air: a
--            beam that's on for five seconds keeps that many flying the whole time, and what a
--            frame costs goes by how many are)
--   Awake    while the server has more than this many parts moving (the engine's own count: what's
--            thrown, and what HeldAir's count leaves out, a blast's panes in shards, a hedge's
--            bits, what stood in the street, whoever else's wrecking), no blast and no hedge cut,
--            till some of it lies still. (What stands in the street still goes down: server
--            Career/Ram lets a dozen of those fly at once and no more.)
--   Slow     seconds: ...and nothing new is wrecked at all, what stands in the street included,
--            while the server's frames run longer than this (their average over about a third
--            of a second). What's loose costs what the machine under it makes it cost: this is
--            the one budget that's measured as it goes.
--   Most     pieces one firing loosens at the most: with HeldAir, the ceiling on what one firing
--            can wreck (Front and For aren't used: the wrecking goes where the beam is, while it's on)
local GIANT_ROW = {
	Id = "BrawlGiant",
	Arsenal = "BrawlGiant",
	HoldAs = "Minigun", -- (at the hip, as the other lasers are)
	HoldNudge = Vector3.new(0.12, -0.1, 0),
	Name = "GIANT",
	Title = "Giant laser",
	Icon = "🔷",
	Description = "Hold the button two seconds to charge it, then one beam thirty studs across and as "
		.. "long as the town: it goes through walls and wrecks what it passes through. Brawl only.",
	Hint = "Hold click 2 seconds: one giant beam that wrecks buildings", -- (one line: 60 characters at the most)
	Price = 0,
	Only = "Career",
	Unlimited = true,
	Auto = true,
	Cooldown = 0.1,
	Range = 400,
	ChargeUp = 2, -- seconds the button's held (5 until 2026-12-17: the owner's "2 secs for both to charge")
	Lose = 0.4,
	Silence = 1.5, -- CHARGE_BY_BUTTON: seconds with no click at all before a charge nobody let go of is lost
	Rest = 2,
	Width = 15,
	Start = 2,
	Flare = 40,
	Lasts = 1,
	Swell = 0.12,
	Fade = 0.4,
	Looks = 0.1,
	Rim = 0.5,
	Sustain = 5, -- GIANT_SUSTAINED: seconds the beam stays on once it's charged...
	Burn = 200, -- ...what a rival on its line takes for each second inside it (in ticks, Looks apart)...
	AimEvery = 0.066, -- ...and how often its fighter's client says where it's pointed
	Wreck = {
		Step = 18,
		Radius = 18,
		Cap = 60,
		Force = 1.3,
		Volume = 0.5,
		Least = 3,
		Front = 2400,
		AFrame = 2,
		Ms = 4,
		Air = 420,
		Most = 1500,
		For = 6,
		Knock = 90,
		PropSlack = 2,
		Car = 150,
		CarSlack = 4,
		Sweep = 0.15, -- (GIANT_SUSTAINED's six)
		Again = 1,
		Hedges = 0.5,
		HeldAir = 200,
		Awake = 350,
		Slow = 0.028,
	},
	Damage = 3,
	HeadDamage = 3,
	StunHit = 0.2,
	Noise = 300,
	Force = 10,
	Lift = 5,
	Length = 2.9,
	Kick = 3,
	OwnLight = true,
}
if GIANT_SUSTAINED then
	-- (What its store card and the line over the hotbar say, with the beam held on.)
	GIANT_ROW.Description = "Hold the button two seconds to charge it. Then a beam thirty studs across and as "
		.. "long as the town stays on for five seconds and follows your aim: it goes through walls and "
		.. "wrecks what it passes over. Click again to stop it early. Brawl only."
	GIANT_ROW.Hint = "Hold click 2s: a 5-second giant beam · click again: stop" -- (one line: 60 characters at the most)
end
if BRAWL_AIR_GUNS and BRAWL_GIANT_LASER then
	table.insert(ROWS, GIANT_ROW)
	-- On the beam's line: what five seconds of the super laser held on someone takes, at once.
	HIT.BrawlGiant = 200
end

-- How far round its line the giant laser's beam is, `d` studs out from where it starts.
local function giantRadius(row: any, d: number): number
	return row.Start + (row.Width - row.Start) * math.clamp(d / row.Flare, 0, 1)
end

-- BRAWL_GUN_REACH: what's laid over each row. `Far` marks it (the server's and the clients' own
-- ways of stepping and drawing a far shot go by it). How far each reaches isn't here: `setReach`
-- below sets it from the map. Until that's known each flies as far as it did (Life: its old
-- distance at its new speed).
--   the flak cannon     Speed 420 → 1400 studs/s
--   the nova            Speed 200 → 2000 studs/s
--   the seeker          Speed 220 → 900 studs/s, and Turn with it (240 → 980 degrees a second: the
--                       same circle it can turn in, 52 studs round)
--   the scatter gun, the napalm minigun   RoundTime: the most seconds a round is drawn taking to
--                       arrive (what it took to its old full range); a farther one is drawn faster
local FAR: { [string]: any } = {
	BrawlFlak = { Far = true, Speed = 1400, Life = 420 * 0.7 / 1400 },
	BrawlScatter = { Far = true, RoundTime = 200 / 700 },
	BrawlNova = { Far = true, Speed = 2000 },
	BrawlSeeker = { Far = true, Speed = 900, Turn = 980, Life = 220 * 2.2 / 900 },
	BrawlNapalm = { Far = true, RoundTime = 170 / 420 },
	BrawlLaser = { Far = true },
	BrawlSpiral = { Far = true },
	BrawlGiant = { Far = true },
}
local FAR_ON = BRAWL_AIR_GUNS and BRAWL_GUN_REACH
if FAR_ON then
	for _, row in ROWS do
		for k, v in FAR[row.Id] or {} do
			row[k] = v
		end
	end
end

-- BRAWL_ROUND_SPEED: the rounds fly slowly enough to be watched. The owner, 2026-12-17: "maybe
-- bullets are a little bit too fast, because i wanna see them in the distance a bit as i shoot
-- them, but they leave so fast LOL, especially the new ones we added". Laid over BRAWL_GUN_REACH's
-- rows (it needs that switch: without it the rows already fly at 420, 200 and 220). Off: every
-- speed as it was.
--   the flak cannon     Speed 1,400 → 500 studs/s
--   the nova            Speed 2,000 → 600 studs/s
--   the seeker          Speed 900 → 500 studs/s, and Turn with it (980 → 545 degrees a second: the
--                       same 52-stud circle), so it still comes round on what it could
--   the scatter gun     drawn at 700 → 450 studs/s, and RoundTime 0.29 → 0.6 s (a round across the
--                       town is drawn arriving that long after it was fired)
--   the napalm minigun  drawn at 420 as it was; RoundTime 0.4 → 0.7 s
-- The last two land at once, as they did (server/Gun's cast): only their drawing is slower. A
-- shell or an orb is in the air longer for the same reach (Life, from `setReach`), and Live grows
-- with it (`live` below), so none goes out early at full rate. Every one stays well over a
-- flier's 212 studs/s. What a hit takes and how often a gun fires are untouched.
local BRAWL_ROUND_SPEED = true
local SLOW: { [string]: any } = {
	BrawlFlak = { Speed = 500, Life = 420 * 0.7 / 500 },
	BrawlScatter = { RoundSpeed = 450, RoundTime = 0.6 },
	BrawlNova = { Speed = 600 },
	BrawlSeeker = { Speed = 500, Turn = 545, Life = 220 * 2.2 / 500 },
	BrawlNapalm = { RoundTime = 0.7 },
}
local SLOW_ON = FAR_ON and BRAWL_ROUND_SPEED
if SLOW_ON then
	for _, row in ROWS do
		for k, v in SLOW[row.Id] or {} do
			row[k] = v
		end
	end
end

-- No more of a fighter's orbs go out early than did: as many may be in the air at once (Live) as
-- are fired in the time one flies, whatever the two switches have made of those.
local function live(row: any)
	if row.Live and row.Life then
		row.Live0 = row.Live0 or row.Live
		row.Live = math.max(row.Live0, math.ceil(row.Life / row.Cooldown))
	end
end
if BRAWL_AIR_GUNS and (BRAWL_GUN_REACH or BRAWL_GUN_RATE) then
	for _, row in ROWS do
		live(row)
	end
end

-- BRAWL_GUN_REACH: every gun reaches `studs` (the town's playable box, corner to corner). Called
-- with the map's own measure by the server and by every client: a round's Range, the laser's, how
-- far a nova's bolts go (Reach), how long a shell or an orb stays in the air (Life: as long as it
-- takes at its Speed), and how far down the aim one of those is pointed from the muzzle (AimAt:
-- half way, so it's never farther off the crosshair's line than the muzzle is from the eye).
-- False (and nothing changed) with the switch off or for a measure that isn't one.
local reachNow: number? = nil
local function setReach(studs: any): boolean
	if not FAR_ON or type(studs) ~= "number" or not (studs >= 100 and studs <= 20000) then
		return false
	end
	reachNow = studs
	for _, row in ROWS do
		row.Range = studs
		if row.Reach then
			row.Reach = studs
		end
		if row.Life then
			row.Life = studs / row.Speed
			row.AimAt = studs / 2
			live(row)
		end
	end
	return true
end

local byId: { [string]: any } = {}
if BRAWL_AIR_GUNS then
	for _, row in ROWS do
		byId[row.Id] = row
	end
end

-- The `n` lines a nova's bolts leave along, before they're turned: spread evenly over the unit
-- sphere (a Fibonacci lattice). The server and every client make the same ones.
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

-- `dir` turned towards `want` (both unit) by `most` radians at the most: a seeker's steering, the
-- server's and every client's.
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

-- The super laser's line from `from` down `dir` (a unit) for `reach` studs: where it stops, and
-- what on (nil: nothing in its way). `params` says what it never meets (bodies) and is added to
-- as it goes: it shines on through anything `see` clear or more, which `met` (if given) is told of.
-- The server's and every client's, so the beam that's drawn ends where the one that hurts does.
local function beamEnd(
	from: Vector3,
	dir: Vector3,
	reach: number,
	params: RaycastParams,
	see: number,
	met: { Instance }?
): (Vector3, RaycastResult?)
	local last: RaycastResult? = nil
	for _ = 1, 8 do
		local r = workspace:Raycast(from, dir * reach, params)
		if not r then
			return from + dir * reach, nil
		end
		last = r
		local part = r.Instance
		if part:IsA("BasePart") and part.Transparency >= see then
			params:AddToFilter(part)
			if met then
				table.insert(met, part)
			end
		else
			return r.Position, r
		end
	end
	return if last then last.Position else from + dir * reach, last
end

-- How far a body is from that line (`from` down `dir` for `len` studs): the least of its middle,
-- its head and its legs (`root`: its middle, and which way is up for it), and where on the line
-- that is. Nil for one behind where the line starts.
local BODY = { 0, 1.6, -2 } -- studs up from a body's middle: there, its head, its legs
local function beamNear(from: Vector3, dir: Vector3, len: number, root: CFrame): (number?, Vector3?)
	local best: number? = nil
	local at: Vector3? = nil
	for _, up in BODY do
		local rel = root.Position + root.UpVector * up - from
		local along = rel:Dot(dir)
		if along > -1 then
			local on = from + dir * math.clamp(along, 0, len)
			local off = (rel + from - on).Magnitude
			if not best or off < best then
				best, at = off, on
			end
		end
	end
	return best, at
end

-- BRAWL_SPIRAL_LASER: the shape of the spiral laser minigun's three beams (`sp`: its row's Spiral),
-- the server's and every client's, so the twist that's drawn is the twist that hurts. All in the
-- beam's own frame: `aimFrame(dir)` at where it starts, X to its right, Y up, -Z down the aim.
local TAU = 2 * math.pi

local function aimFrame(dir: Vector3): CFrame
	return CFrame.lookAt(Vector3.zero, dir, if math.abs(dir.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
end

-- How far from the aim line a strand is, `d` studs out.
local function spiralRadius(sp: any, d: number): number
	return sp.Radius - (sp.Radius - sp.Start) * math.exp(-d / sp.Open)
end

-- How many turns the twist has made by `d` studs out (a turn takes Pitch + Loosen × d studs
-- there), and how far out it has made `u` turns.
local function spiralTurns(sp: any, d: number): number
	return math.log(1 + d * sp.Loosen / sp.Pitch) / sp.Loosen
end

local function spiralAlong(sp: any, u: number): number
	return sp.Pitch / sp.Loosen * (math.exp(sp.Loosen * u) - 1)
end

-- How far round the whole twist has gone (in turns, 0 to 1) at the server's time `now`
-- (workspace:GetServerTimeNow(), the same on the server and on every client).
local function spiralSpin(sp: any, now: number): number
	return (now * sp.Spin) % 1
end

-- Strand `i` (from 0) `u` turns down the twist, not yet spun: where it is, which way and how fast
-- it's going there (a turn), and how far out that is. Strand 0 leaves from straight over the line.
-- (Spun: all of it turned `spin` turns clockwise about the aim, seen from behind.)
local function spiralNode(sp: any, i: number, u: number): (Vector3, Vector3, number)
	local d = spiralAlong(sp, u)
	local r = spiralRadius(sp, d)
	local a = TAU * (i / sp.Beams + u + 0.25)
	local dd = sp.Pitch + sp.Loosen * d
	local dr = (sp.Radius - sp.Start) / sp.Open * math.exp(-d / sp.Open) * dd
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(r * c, r * s, -d), Vector3.new(dr * c - r * TAU * s, dr * s + r * TAU * c, -dd), d
end

-- How far a body is from the middle of the nearest of the three strands (the twist starting at
-- `from`, down `dir` for `len` studs, `spin` turns round; and wherever a strand has been in the
-- last `swept` turns counts, so nothing slips between two looks): the least of its middle, its
-- head and its legs, and the point on the aim line beside it. Nil for one behind where it starts.
-- (A strand is looked for round the line from the body and up or down the twist from there, where
-- it comes round to them: five places between the two, the nearest of them.)
local function spiralNear(
	sp: any,
	from: Vector3,
	dir: Vector3,
	len: number,
	spin: number,
	swept: number,
	root: CFrame
): (number?, Vector3?)
	local frame = aimFrame(dir)
	local right, up = frame.RightVector, frame.UpVector
	local between = 1 / sp.Beams
	local best: number? = nil
	local at: Vector3? = nil
	for _, h in BODY do
		local rel = root.Position + root.UpVector * h - from
		local along = rel:Dot(dir)
		if along > -1 then
			local a = math.clamp(along, 0, len)
			local over = along - a
			local x, y = rel:Dot(right), rel:Dot(up)
			local rho = math.sqrt(x * x + y * y)
			local r = spiralRadius(sp, a)
			-- (Turns round the line from the strand behind them to them; the strands come round
			-- clockwise, so what one swept lately is ahead of it.)
			local ahead = (math.atan2(y, x) / TAU - (0.25 + spiralTurns(sp, a) - spin)) % between
			local gap = if ahead <= swept then 0 else math.min(ahead - swept, between - ahead)
			local pitch = sp.Pitch + sp.Loosen * a
			local least = math.huge
			for k = 0, 4 do
				local slide = k / 4 * gap * pitch
				local f = slide * slide + rho * rho + r * r - 2 * rho * r * math.cos((1 - k / 4) * gap * TAU)
				least = math.min(least, f)
			end
			local off = math.sqrt(math.max(least, 0) + over * over)
			if not best or off < best then
				best, at = off, from + dir * a
			end
		end
	end
	return best, at
end

return {
	On = BRAWL_AIR_GUNS,
	SuperLaser = BRAWL_AIR_GUNS and BRAWL_SUPER_LASER, -- (the sixth gun is there)
	SpiralLaser = BRAWL_AIR_GUNS and BRAWL_SPIRAL_LASER, -- (...and the seventh)
	-- (Which gun a beam that's on is, on its player with LaserOn: a row's id. Only with the
	-- spiral laser minigun there; without it every beam is the super laser's.)
	LaserGun = "BrawlLaserGun",
	-- BRAWL_GIANT_LASER: the eighth gun is there; the attribute on a player while they charge it
	-- (the server's time the charge began: every client draws the charge by it); its beam's shape.
	GiantLaser = BRAWL_AIR_GUNS and BRAWL_GIANT_LASER,
	GiantCharge = "BrawlGiantCharge",
	giantRadius = giantRadius,
	-- GIANT_SUSTAINED: its beam is held on and follows the aim; the attribute on a player while
	-- theirs is on (where the server has its far end: every client but its own turns it to that).
	GiantSustained = BRAWL_AIR_GUNS and BRAWL_GIANT_LASER and GIANT_SUSTAINED,
	GiantAt = "BrawlGiantAt",
	-- CHARGE_BY_BUTTON: a charge is held by the button, not by how evenly its clicks come in; how
	-- long a charging row's charge stands with no click (its Silence with the switch, its Lose
	-- without: the plasma bomb's row, Shared.CareerBrawlWeird's, asks the same).
	ChargeByButton = CHARGE_BY_BUTTON,
	ChargeGrace = if CHARGE_BY_BUTTON then CHARGE_UP_GRACE else 0, -- (CHARGE_UP_GRACE: seconds up before it counts)
	chargeSilence = function(row: any): number
		return if CHARGE_BY_BUTTON then (row.Silence or row.Lose) else row.Lose
	end,
	aimFrame = aimFrame,
	spiralRadius = spiralRadius,
	spiralTurns = spiralTurns,
	spiralAlong = spiralAlong,
	spiralSpin = spiralSpin,
	spiralNode = spiralNode,
	spiralNear = spiralNear,
	-- The super laser, on a player while their beam is on (the server sets them, every client
	-- draws by them): the server's time it came on, and the point its line is aimed through.
	LaserOn = "BrawlLaserOn",
	LaserAt = "BrawlLaserAt",
	beamEnd = beamEnd,
	beamNear = beamNear,
	NapalmBlasts = BRAWL_AIR_GUNS and NAPALM_MG_BLASTS, -- (the napalm minigun's rounds are blasts)
	-- BRAWL_GUN_REACH: on; `reach(studs)` sets every gun's from the map's measure; what it was
	-- last given (nil: not yet); and the GameState attribute the server tells the clients it on.
	Far = FAR_ON,
	Slow = SLOW_ON, -- (BRAWL_ROUND_SPEED: rounds slow enough to watch, so more of them in the air)
	reach = setReach,
	reachNow = function(): number?
		return reachNow
	end,
	ReachAttr = "BrawlGunReach",
	Faster = if BRAWL_AIR_GUNS and BRAWL_GUN_RATE then FASTER else 1, -- (BRAWL_GUN_RATE: × every gap and share)
	Rows = if BRAWL_AIR_GUNS then ROWS else {},
	Row = byId, -- (by id; empty with the switch off)
	Hit = if BRAWL_AIR_GUNS then HIT else {},
	Colors = COLORS,
	Event = "BrawlGuns", -- (Net.Event's kind: everything the server tells the clients about these)
	Spin = "BrawlSpin", -- (the Motor6D the napalm minigun's barrels turn on: the client's Transform)
	-- Where client/Avatar holds a gun, from the eyes along the aim (its GUN_HOLD, by the row's
	-- HoldAs): the muzzle a shot leaves from is this and the model's own tip.
	Holds = {
		Rifle = CFrame.new(0.3, -0.55, -0.85),
		Minigun = CFrame.new(0.34, -0.8, -0.6),
	},
	sphere = sphere,
	turn = turn,
}
