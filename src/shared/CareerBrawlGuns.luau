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
}
local FAR_ON = BRAWL_AIR_GUNS and BRAWL_GUN_REACH
if FAR_ON then
	for _, row in ROWS do
		for k, v in FAR[row.Id] or {} do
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

return {
	On = BRAWL_AIR_GUNS,
	SuperLaser = BRAWL_AIR_GUNS and BRAWL_SUPER_LASER, -- (the sixth gun is there)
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
