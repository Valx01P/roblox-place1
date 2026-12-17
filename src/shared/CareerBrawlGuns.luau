-- ModuleScript → ReplicatedStorage.Shared.CareerBrawlGuns
-- The town brawl's own guns: four weapons made for a fight in the air, in every fighter's hands
-- while a brawl is on and nowhere else. Requires nothing (Shared.Config requires it).
--
-- 2026-12-16, the owner: "also brawl mode is way more fun in mid air, so if you can add some more
-- guns in brawl mode only that shoot everywhere in 3d dimensions or have really high spread or
-- fire right or cool visual effects, some energy, explosive, ballistic, which would make air
-- battles between pvp players more fun".
--
-- The one switch for all four. `false`: the brawl exactly as it was: no rows, no hotbar squares,
-- nothing lent, the server part not listed (Server.Nights.Career's PARTS) and the client part
-- inert.
local BRAWL_AIR_GUNS = true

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
-- Each is Unlimited (no rounds, no magazine, no reload) and held as the rifle is.

-- Their colours (the held models, server Career/BrawlGunLooks; the effects, client).
local COLORS = {
	Flak = Color3.fromRGB(255, 150, 50), -- a shell's motor and its burst
	Tracer = Color3.fromRGB(255, 226, 150), -- the scatter gun's rounds...
	TracerHot = Color3.fromRGB(255, 120, 60), -- ...one in four of them
	Nova = Color3.fromRGB(236, 222, 255), -- a nova bolt's core...
	NovaGlow = Color3.fromRGB(150, 80, 255), -- ...and everything round it
	Seeker = Color3.fromRGB(255, 196, 70), -- an orb, its wake and its arcs
	SeekerCore = Color3.fromRGB(255, 244, 210),
}

local ROWS: { any } = {
	-- EXPLOSIVE. A shell that flies straight and bursts in the air: beside the first rival it
	-- passes within Fuse studs of, on whatever it strikes, or at the end of its flight. The burst
	-- takes Hit.BrawlFlak at its middle down to Hit.BrawlFlakRim at Radius studs, not through a wall.
	{
		Id = "BrawlFlak",
		Arsenal = "BrawlFlak",
		HoldAs = "Rifle",
		Name = "FLAK",
		Title = "Flak cannon",
		Icon = "💥",
		Description = "Shells that burst in the air beside whoever they pass. Brawl only.",
		Hint = "Click: a shell that bursts beside whoever it passes · hold to keep firing",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.4,
		Range = 300,
		Speed = 320, -- studs/s
		Life = 0.9, -- seconds in the air: about 290 studs
		Fuse = 9, -- studs from a rival's middle that set it off
		Radius = 13, -- the burst's
		Damage = 1, -- (a row's fields the game's guns all have: nothing of these reads them)
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 12,
		Lift = 6,
		Length = 3.3,
		Kick = 1.6,
		OwnLight = true,
	},
	-- BALLISTIC. Full auto: every Cooldown, Pellets rounds each up to Spread degrees off the aim,
	-- Range studs or to the first thing in the way. A round takes Hit.BrawlScatter (the brawl's
	-- Head × that in the head).
	{
		Id = "BrawlScatter",
		Arsenal = "BrawlScatter",
		HoldAs = "Rifle",
		Name = "SCATTER",
		Title = "Scatter gun",
		Icon = "🎆",
		Description = "Seven barrels and no aim to speak of: it fills the sky. Brawl only.",
		Hint = "Hold click: a wide cone of rounds, ten bursts a second",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.1,
		Pellets = 8,
		Spread = 11,
		Range = 200,
		TracerSpeed = 700, -- studs/s: how fast a round is drawn crossing the sky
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
		Description = "A ring of bolts thrown every way at once: up, down and behind you. Brawl only.",
		Hint = "Click: bolts in every direction at once · hold to keep firing",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.7,
		Range = 90,
		Bolts = 48,
		Speed = 180, -- studs/s
		Reach = 90, -- studs
		Touch = 4.5, -- studs from a bolt's line to a rival's middle
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.5,
		Kick = 1.1,
		OwnLight = true,
	},
	-- ENERGY, seeking. A slow orb that turns after the nearest rival ahead of it (within Cone
	-- degrees of its way and Seek studs, not behind a wall), Turn degrees a second at the most. It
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
		Description = "Slow orbs that turn after whoever is flying. One that lands arcs on to the "
			.. "rivals near it. Brawl only.",
		Hint = "Click: an orb that turns after the nearest rival ahead · hold to keep firing",
		Price = 0,
		Only = "Career",
		Unlimited = true,
		Auto = true,
		Cooldown = 0.5,
		Range = 200,
		Speed = 130, -- studs/s
		Life = 3, -- seconds
		Turn = 110, -- degrees a second
		Cone = 80, -- degrees either side of its way that it looks for someone
		Seek = 160, -- studs
		Fuse = 4.5,
		Radius = 8,
		Arcs = 2,
		ArcReach = 40,
		Live = 7,
		Damage = 1,
		HeadDamage = 1,
		StunHit = 0.2,
		Noise = 300,
		Force = 10,
		Lift = 5,
		Length = 2.9,
		Kick = 0.9,
		OwnLight = true,
	},
}

-- What a hit takes off a rival's 100 (Shared.Nights.Career's Brawl.Hit: server Career/BrawlGuns
-- adds these to it by name, so Career/Brawl's own shot, hit and splash count them).
local HIT: { [string]: number } = {
	BrawlFlak = 40, -- a shell's burst at its middle...
	BrawlFlakRim = 12, -- ...and at its rim
	BrawlScatter = 5, -- a round (eight a burst, ten bursts a second)
	BrawlNova = 30, -- a bolt, once a nova
	BrawlSeeker = 30, -- an orb's burst at its middle...
	BrawlSeekerRim = 12, -- ...and at its rim
	BrawlSeekerArc = 14, -- the arc on to another rival
}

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

return {
	On = BRAWL_AIR_GUNS,
	Rows = if BRAWL_AIR_GUNS then ROWS else {},
	Row = byId, -- (by id; empty with the switch off)
	Hit = if BRAWL_AIR_GUNS then HIT else {},
	Colors = COLORS,
	Event = "BrawlGuns", -- (Net.Event's kind: everything the server tells the clients about these)
	-- Where client/Avatar holds a gun held as the rifle, from the eyes along the aim (its
	-- GUN_HOLD.Rifle): the muzzle a shot leaves from is this and the model's own tip.
	Hold = CFrame.new(0.3, -0.55, -0.85),
	sphere = sphere,
	turn = turn,
}
