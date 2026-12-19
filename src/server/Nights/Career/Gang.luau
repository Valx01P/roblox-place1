-- ModuleScript → Server.Nights.Career.Gang
-- The Block (2026-12-18, the owner: "an o-block road full of raggady houses full of gangsters
-- that have miniguns, shotguns, aks, and they throw molotovs at you, some are hanging around the
-- street walking around, they run the block, some are in their homes of course, going there
-- will get you attacked on sight! so it's really just for players looking for trouble, the loot
-- maybe slightly better than regular houses though since these guys have been doing a lot of
-- shady business to get money haha, the gangsters will also have bullet proof vests and be tough
-- to fight"; and "since players get weapons so early, we want them to be able to make use of
-- them to get to bigger targets"). The name is made up, as the crew's marks are: no real
-- place's, no real crew's.
--
-- THE SWITCH is GANG_BLOCK below. false: the town exactly as it was: no block is chosen, nothing
-- stands on its street, its homes have their residents, their own loot and their armed owners,
-- the map shows nothing, and nobody of this file's is spawned.
--
--   The block      The town's run-down homes (Layout's "Hood" lots, 2 to 5 a town: Rail Street's
--                  four slots first, when the town has Rail Street, else wherever they fit). The
--                  block is the biggest set of them that stand along one stretch of road (each
--                  within N.Link studs of the next by its point on the road); two sets as big,
--                  the town's seed picks. Its bounds are those lots and the road in front of
--                  them, N.Margin more all round: a box on the map. A town whose run-down homes
--                  all stand apart has a block of one house.
--   Its look       Career/GangLooks, built with the town and taken down with it: a burn barrel
--                  alight on the verge, a couch on the kerb, a tagged board at each end ("THE
--                  BLOCK / TURN BACK": the warning, read before you're in), a line of shoes
--                  across the road, a wreck beside the last house. Nothing on the road.
--   Its houses     No ordinary residents (Residents' picksFor: house.block) and no armed-owner
--                  sign: the gangsters live there. Their loot is the run-down homes' own mix,
--                  worth more (N.Loot.Tier in place of Layout's 0.5: house.tier).
--   The gangsters  server/Bystanders bodies this file moves (group CareerGang), in hoodies and a
--                  plate carrier with the crew's three bars on the back. On the street: a few
--                  round the barrel (one with a minigun, held at the hip the whole time), one or
--                  two walking the verge from one end of the block to the other, a lookout by the
--                  far board, some sat on their stoops. Indoors: one or two a house, who stay in.
--                  Guns by N.Roll: the AK-47 mostly, a shotgun, a minigun for one or two; some
--                  carry bottles (N.Molotov).
--   On sight       Anyone inside the bounds whom one of them sees (N.Sight studs, kit.sightRange's
--                  light, crouch and dark on top; in front of him, or within N.Close any way he
--                  faces; a true line: glass doesn't hide you, a wall does), on foot or in a car.
--                  The tell: he turns, the gun comes up with its action worked, and he shouts
--                  (N.Lines); everyone of the block within N.Shout hears it and looks about. N.Tell
--                  seconds later (a minigun N.Guns.Minigun.Spin more, winding) the first round.
--                  Out of the bounds before that, nothing follows.
--   Shooting       By his gun (N.Guns): the AK in bursts of three, the shotgun a blast, the
--                  minigun a long burst. A round's chance is a guard's (Wounds.hitChance) × the
--                  gun's Chance. What lands is a share of the body's own health, always well
--                  under half (nobody dies of one hit from full health), and the hit that would
--                  take the last of it puts them down and bleeding (Wounds.shot), not dead. A
--                  plate stops one whole. Mid dodge roll it goes by. Sat in a car, the car takes
--                  it (Wounds' rule). Never at someone down or hidden.
--   Bottles        One who carries them, with his target N.Molotov.Near to Far studs off: he
--                  stops, shouts, the gun's away and a lit bottle is up by his ear N.Molotov.Wind
--                  seconds (the tell); then it's thrown at where they stood, about a second in
--                  the air (Career/Grenades' toss: the bottle the police throw), and where it
--                  breaks is the fire the police's bottle leaves (server/Flame's patch that burns
--                  players: one and a ring of N.Molotov.Fires, N.Molotov.Life seconds; a lick of
--                  N.Molotov.Splash hp on whoever is beside it). Put him down mid wind-up and
--                  there's no throw.
--   Giving up      They follow as far as N.Chase past the bounds and no further, and N.Lose
--                  seconds after they last saw you inside that they go back to their spots. One
--                  you've shot knows you N.Grudge seconds wherever you stand, and shoots from
--                  the edge.
--   Hurting them   A round takes its gun's own Damage off his health, HeadDamage to the head
--                  (server/Gun through Bystanders' onShot: N.Health; a pistol's eight to the
--                  body, the minigunner's thirteen), and a bar shows over him. The bat, the axe,
--                  a rock and a car only knock him over (N.Stagger seconds: Bystanders' `tough`);
--                  a blow while he's still on the floor knocks him out (N.KO seconds), and then
--                  he can be tied. Out cold or tied, one round ends him. A grenade close by
--                  kills, as it does anyone. Down, out, tied or dead he does nothing and says
--                  nothing: a throw in his hand is dropped unlit.
--   The police     Nobody of the block ever calls them, and their shots are nobody's noise to
--                  the police (no source). Officers and gangsters ignore each other: neither
--                  shoots the other, and the gang's fire burns no officer. Hurting a gangster is
--                  violence to whoever sees you do it (kit.crime, as hurting a resident is): a
--                  neighbour at a window may still phone, an officer on the scene has seen it.
--                  Unseen, it's nothing to anyone.
--   Their cash     A dead one sometimes leaves a little (N.Cash: Career/Loot's own cash, lying
--                  where he fell till 7 AM).
--   The map        The block's box, tinted, on the minimap and the big map (GameState's
--                  CareerMap `block`, Career/TownMap; client Career/Map).
--
-- Hooks elsewhere (every one says Career/Gang beside it):
--   Career/init's PARTS: "Gang" after "Guards".
--   Residents' picksFor: a house with `block` set has nobody home.
--   Bystanders' spawn opt `tough`: any first blow only knocks them over.
--   TownMap's picture: `block` (out.Block.map); client Career/Map's draw: its tint.
--   Grenades' thrown bottle: its knock test leaves out what gravity did in the frame.
--
--   Gang.init(Game, out, ctx) · rebuild(out) · start(out) · clear() · stop()
--   Gang.block() -> { rect, houses, ... }?      the block of the town that stands
--   Gang.on(pos) -> boolean                     whether a point is inside its bounds
--   Gang.debug(d)                               night career gang [go | calm | angry | hit ... | ...]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)
local Dodge = require(Server.Dodge)
local HpBar = require(Server.HpBar)
local Residents = require(script.Parent.Residents)
local Armed = require(script.Parent.Armed)
local Looks = require(script.Parent.GangLooks)
local Layout = require(script.Parent.Neighborhood.Layout)
local Houses = require(script.Parent.Neighborhood.Houses)
local kit = Residents.kit

local Gang = {}

-- THE SWITCH (the header). false: no block, nobody of the gang's, every home as it was.
local GANG_BLOCK = true

-- The numbers --------------------------------------------------------------------------------------------

local N = {
	-- The block.
	Link = 110, -- studs between two run-down lots' points on the road for them to be one block
	Across = 8, -- studs past the far kerb the bounds reach
	Margin = 6, -- ...and that much more all round
	Chase = 14, -- studs past the bounds they'll follow someone they're after
	-- Who's there. (lots: the block's houses.)
	Group = { 2, 3 }, -- round the barrel: a block of one house, of more
	Walkers = { 1, 2 }, -- on the verge: a block of one or two houses, of more
	Stoop = 0.7, -- a house's chance of someone sat on its steps (the first house always)
	Indoors = { 1, 2 }, -- in each house
	Most = 13, -- gangsters a block at the most
	Roll = { Rifle = 0.65, Shotgun = 0.35 }, -- what a street gangster carries (the miniguns are dealt first)
	RollIndoors = { Rifle = 0.5, Shotgun = 0.5 },
	Miniguns = { 1, 2 }, -- a block of one or two houses, of more
	-- Seeing you.
	Sight = 70, -- studs (kit.sightRange's light, crouch and dark on top)
	FightSight = 95, -- ...whoever he's already after
	Close = 12, -- this near he knows you whichever way he faces
	Fov = -0.2, -- (dot with his facing: a little past side on)
	Shout = 55, -- studs his shout carries to the rest: they look about, all the way round
	Wary = 14, -- seconds they stay that way
	Tell = 2.2, -- seconds from the shout to the first round
	Lose = 4, -- seconds after they last saw you before they go back
	Grudge = 45, -- seconds one who's been hurt knows who did it, wherever they are
	Witness = 50, -- studs within which the others see one of theirs hurt
	-- Their guns. Rate: seconds between a burst's rounds; Burst: rounds; Gap: seconds between
	-- bursts; Chance: × a guard's (Wounds.hitChance: 0.30, more close up, less at a sprint or
	-- through smoke), never past Cap; Share: of the body's own MaxHealth a round that lands takes
	-- (Bands: by how far, { within studs, share }); Range: studs he'll fire across; Keep: how near
	-- he comes and how far he lets them get before he walks; Pitch: the shot's sound; Spin:
	-- seconds more before the first round.
	Guns = {
		Rifle = {
			Rate = 0.14,
			Burst = 3,
			Gap = { 1.2, 1.7 },
			Chance = 0.75,
			Cap = 0.4,
			Share = 0.08,
			Range = 95,
			Keep = { 16, 42 },
			Pitch = 1.12,
		},
		Shotgun = {
			Rate = 0,
			Burst = 1,
			Gap = { 2.0, 2.6 },
			Chance = 1.6,
			Cap = 0.65,
			Bands = { { 8, 0.34 }, { 16, 0.2 }, { math.huge, 0.1 } },
			Range = 60,
			Keep = { 9, 20 },
			Pitch = 0.72,
			Pellets = 4,
		},
		Minigun = {
			Rate = 0.07,
			Burst = 14,
			Gap = { 1.3, 1.8 },
			Chance = 0.45,
			Cap = 0.25,
			Share = 0.035,
			Range = 95,
			Keep = { 0, 48 },
			Pitch = 1.3,
			Spin = 0.7,
		},
	} :: { [string]: any },
	NoiseGap = 0.25, -- seconds between the Noise bus's "Gunshot" from one of them (a minigun's stream)
	FireReach = 110, -- studs a miss flies on
	-- Their health, in the guns' own Damage (Config.Guns: the pistol 2 a round and 4 to the head,
	-- the AK 1 and 2, a minigun's round 0.4 and 0.8): by what he carries.
	Health = { Rifle = 16, Shotgun = 16, Minigun = 26 } :: { [string]: number },
	Other = 2, -- a hit that names no gun (a blast's knock, a bolt with no row)
	Fire = 4, -- a lick of a player's fire (the flamethrower's stream, a burning patch)
	Stagger = 2.6, -- seconds on the floor from a first blow
	KO = 15, -- ...and out cold from a blow while he's down
	ThrownKO = 40, -- studs/s: a rock this fast knocks him over
	-- Bottles.
	Molotov = {
		Share = 0.45, -- of the street's gangsters without a minigun carry them
		Count = 2, -- each
		Near = 14,
		Far = 48,
		Wind = 1.2, -- seconds the lit bottle is up before it leaves his hand
		Gap = { 9, 14 }, -- seconds between one man's throws
		First = { 2.5, 6 }, -- ...and from the fight's start to his first
		Scatter = 3, -- studs off where they stood it comes down, at the most
		Life = 6, -- seconds the fire burns
		Fires = 4, -- patches round the middle one
		Ring = 5.5, -- studs out (server/Flame feeds a patch within 5 of another)
		Splash = 8, -- hp at once to a player within Reach of where it broke
		Reach = 4,
	},
	-- What they leave.
	Cash = { Chance = 0.5, Tier = 1.5 }, -- Career/Loot's Cash (base 40, × Tier, the roll's spread)
	-- Their houses' loot: house.tier (Layout's Hood is 0.5, a Home 1; × LootPlaces' worth for the
	-- kind). Audited 2026-12-18 (`night career loot audit`): at 3.3 the block's two houses were
	-- expected $1,810 and $1,889 where that town's Homes averaged $1,440: about 1.28 times a Home.
	-- (A Hood house has 9-10 loot spots to a Home's 15-16, so each piece is worth more.)
	Loot = { Tier = 3.3 },
	-- Pace.
	Walk = 6,
	Hurry = 13, -- after someone
	Heavy = 6, -- ...with a minigun
	Pause = { 3, 8 }, -- seconds a walker stands at each end
	-- What they shout (text-to-speech from the head: no text over anyone).
	Lines = { "Wrong block!", "You lost? Turn around!", "Get off the block!", "This ain't your street!" },
	ThrowLines = { "Burn!", "Heads up!" },
}

local GROUP = "CareerGang"
local ROAD_HALF = Layout.ROAD_HALF
-- Slung across the plate carrier, muzzle down to the left hip (Cops' SLING on a vest).
local SLING = CFrame.fromMatrix(Vector3.new(0.48, -0.36, -0.95), Vector3.new(0, 0, -1), Vector3.new(0.643, 0.766, 0))

-- Their clothes: hoodies and work jackets in dull, ordinary colours (none a real crew's).
local TOPS = {
	Color3.fromRGB(52, 54, 58),
	Color3.fromRGB(74, 78, 62),
	Color3.fromRGB(96, 82, 66),
	Color3.fromRGB(110, 112, 116),
	Color3.fromRGB(38, 40, 44),
}
local LEGS = { Color3.fromRGB(40, 46, 60), Color3.fromRGB(30, 30, 32), Color3.fromRGB(88, 80, 66) }
local SKINS = {
	Color3.fromRGB(202, 128, 104),
	Color3.fromRGB(176, 110, 82),
	Color3.fromRGB(140, 90, 62),
	Color3.fromRGB(108, 68, 44),
}
local FACES = { 144075659, 7074764 }
local HAIR: { number | false } = { 4637254498, false }
local VEST = Color3.fromRGB(34, 36, 38)
local VEST_TRIM = Color3.fromRGB(58, 60, 62)
local MARK = Color3.fromRGB(214, 168, 52)

local function looks(): { any }
	local out = {}
	for i, skin in SKINS do
		for j, top in TOPS do
			local hair = HAIR[(i + j) % #HAIR + 1]
			table.insert(out, {
				face = FACES[(i + j) % #FACES + 1],
				hair = if hair then hair else nil,
				skin = skin,
				torso = top,
				sleeves = top,
				legs = LEGS[(i + j) % #LEGS + 1],
			})
		end
	end
	return out
end
local LOOKS = looks()

-- State --------------------------------------------------------------------------------------------------

type Rect = { x0: number, x1: number, z0: number, z1: number }

type Block = {
	seed: number,
	lots: { any }, -- Layout's lots, in order along the road
	houses: { any }, -- out.Houses' records, the same order
	rect: Rect, -- world x and z
	map: { number }, -- { cx, cz, sx, sz, 0 }: Career/TownMap's box
	y: number, -- the street's ground
	route: { Vector3 }, -- the verge from one end to the other
	barrel: Vector3,
	folder: Instance?,
	hostile: { [Player]: number }, -- who's hurt one of them, and till when they know it
	calm: boolean, -- (`gang calm`: they see nobody)
	parts: number, -- what its look added to the town
}

type Member = {
	block: Block,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	head: BasePart?,
	walker: any,
	gun: string,
	spec: any, -- N.Guns' row
	hp: number,
	max: number,
	job: string, -- group | walk | lookout | stoop | indoors
	where: string, -- (for `career gang`)
	post: Vector3,
	face: Vector3, -- what he looks at from his post
	house: any?,
	seat: Seat?,
	ri: number,
	step: number, -- (a walker: +1 or -1 along the route)
	state: string, -- Idle | Tell | Fight | Throw | Return | Down | Out | Tied | Dead
	target: Player?,
	seen: Player?,
	seenPos: Vector3?,
	lastSeen: number,
	lastSeenPos: Vector3?,
	tellAt: number,
	fireAt: number,
	burst: number, -- rounds left in the burst
	wary: number, -- till when he sees all the way round
	pauseUntil: number,
	nextTurn: number,
	holdUntil: number,
	noiseAt: number,
	bottles: number,
	molAt: number,
	windUntil: number,
	bottle: Instance?,
	bonkedBy: Player?,
	dying: boolean,
	as: any?, -- (`gang hit`: the gun its rounds are)
	voice: { [string]: any },
	-- (for `career gang`)
	tells: number,
	firstShotAfter: number?,
	shots: number,
	hits: number,
	thrown: number,
	last: string?,
}

local Game: any = nil
local map: any = nil
local ctx: any = nil
local started = false
local block: Block? = nil
local members: { Member } = {}
local byModel: { [Model]: Member } = {}
local token = 0
local rng = Random.new()
local gs = Net.gameState()
local lastBurst: { at: Vector3, t: number, patches: number, flew: number?, air: number? }? = nil

local flat = kit.flat

local function origin(): Vector3
	return Shared.Origin
end

local function inRect(r: Rect, p: Vector3, grow: number): boolean
	return p.X >= r.x0 - grow and p.X <= r.x1 + grow and p.Z >= r.z0 - grow and p.Z <= r.z1 + grow
end

local function clampRect(r: Rect, p: Vector3, grow: number): Vector3
	return Vector3.new(math.clamp(p.X, r.x0 - grow, r.x1 + grow), p.Y, math.clamp(p.Z, r.z0 - grow, r.z1 + grow))
end

-- The ground under a point (the street's level when nothing's there).
local function ground(p: Vector3, y: number): Vector3
	local floor = kit.floorAt(Vector3.new(p.X, y + 5, p.Z), 12)
	return floor or Vector3.new(p.X, y, p.Z)
end

-- The block ------------------------------------------------------------------------------------------------

-- A point by a lot, on the ground: `u` studs along the road from the lot's middle, toward its
-- side away from the drive; `v` studs from the road's middle toward the house (the carriageway's
-- edge is 11; a turning circle's lot counts from the circle's edge the same way).
local function lotPoint(lot: any, u: number, v: number, y: number): Vector3
	local f: Vector2 = lot.f
	local r = Vector2.new(-f.Y, f.X)
	local free = if lot.mirror then 1 else -1
	local base: Vector2 = if lot.court then lot.rp + f * ROAD_HALF else lot.rp
	local q = base - f * v + r * (free * u)
	local o = origin()
	return ground(Vector3.new(o.X + q.X, y, o.Z + q.Y), y)
end

-- The way from a lot's house to the road, in the world.
local function toRoad(lot: any): Vector3
	return Vector3.new(lot.f.X, 0, lot.f.Y)
end

local function widthOf(lot: any): number
	local size = Houses.TEMPLATE_SIZE[lot.template]
	return if size then size.X else 28
end

-- The town's block: its run-down lots that stand along one stretch (the header), or nil.
local function find(out: any): Block?
	local plan = out and out.Plan
	if typeof(plan) ~= "table" or typeof(plan.lots) ~= "table" then
		return nil
	end
	local byId: { [any]: any } = {}
	for _, house in out.Houses or {} do
		byId[house.id] = house
	end
	local lots = {}
	for _, lot in plan.lots do
		if lot.kind == "Hood" and typeof(lot.rp) == "Vector2" and byId[lot.id] then
			table.insert(lots, lot)
		end
	end
	if #lots == 0 then
		return nil
	end
	local taken: { [any]: boolean } = {}
	local sets: { { any } } = {}
	local most = 0
	for _, lot in lots do
		if taken[lot] then
			continue
		end
		local set = { lot }
		taken[lot] = true
		local i = 1
		while i <= #set do
			for _, o in lots do
				if not taken[o] and (o.rp - set[i].rp).Magnitude <= N.Link then
					taken[o] = true
					table.insert(set, o)
				end
			end
			i += 1
		end
		table.insert(sets, set)
		most = math.max(most, #set)
	end
	local big = {}
	for _, set in sets do
		if #set == most then
			table.insert(big, set)
		end
	end
	local seed = if typeof(out.Seed) == "number" then out.Seed else 0
	local chosen = big[Random.new(seed + 4177):NextInteger(1, #big)]
	-- (in order along the road: the first lot's own line)
	local f0: Vector2 = chosen[1].f
	local t = Vector2.new(-f0.Y, f0.X)
	table.sort(chosen, function(a, b)
		return a.rp:Dot(t) < b.rp:Dot(t)
	end)
	local o = origin()
	local y = if typeof(out.Ground) == "number" then out.Ground else 2
	local rect: Rect = { x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
	local function take(x: number, z: number)
		rect.x0, rect.x1 = math.min(rect.x0, x), math.max(rect.x1, x)
		rect.z0, rect.z1 = math.min(rect.z0, z), math.max(rect.z1, z)
	end
	local houses = {}
	for _, lot in chosen do
		local house = byId[lot.id]
		table.insert(houses, house)
		local plot = house.plot
		local half = widthOf(lot) / 2 + 10
		if typeof(plot) == "table" and typeof(plot.cf) == "CFrame" then
			half = plot.size.X / 2
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local c = plot.cf * Vector3.new(sx * plot.size.X / 2, 0, sz * plot.size.Y / 2)
					take(c.X, c.Z)
				end
			end
		end
		local f: Vector2 = lot.f
		local r = Vector2.new(-f.Y, f.X)
		local base: Vector2 = if lot.court then lot.rp + f * ROAD_HALF else lot.rp
		for _, side in { -1, 1 } do
			local q = base + f * (ROAD_HALF + N.Across) + r * (side * half)
			take(o.X + q.X, o.Z + q.Y)
		end
	end
	rect.x0 -= N.Margin
	rect.x1 += N.Margin
	rect.z0 -= N.Margin
	rect.z1 += N.Margin
	local function whole(n: number): number
		return math.floor(n + 0.5)
	end
	local first, last = chosen[1], chosen[#chosen]
	-- (the route's ends lie along the road past the first and the last lot, whichever side each
	-- lot's drive is on: `t` is the sorted line, lotPoint's u is the lot's own free side)
	local function alongU(lot: any, way: number, far: number): number
		local r = Vector2.new(-lot.f.Y, lot.f.X)
		local free = if lot.mirror then 1 else -1
		return (if r:Dot(t) * free >= 0 then way else -way) * far
	end
	local route = { lotPoint(first, alongU(first, -1, widthOf(first) / 2 + 7), 15.4, y) }
	for _, lot in chosen do
		table.insert(route, lotPoint(lot, 2.5, 15.4, y))
	end
	table.insert(route, lotPoint(last, alongU(last, 1, widthOf(last) / 2 + 7), 15.4, y))
	return {
		seed = seed,
		lots = chosen,
		houses = houses,
		rect = rect,
		map = {
			whole((rect.x0 + rect.x1) / 2),
			whole((rect.z0 + rect.z1) / 2),
			whole(rect.x1 - rect.x0),
			whole(rect.z1 - rect.z0),
			0,
		},
		y = y,
		route = route,
		barrel = lotPoint(first, 13, 17, y),
		folder = nil,
		hostile = {},
		calm = false,
		parts = 0,
	}
end

-- The block's houses are the gang's: nobody else home, no armed owner (and no sign of one), and
-- what's in them worth more.
local function claim(b: Block)
	local root = ctx and ctx.root
	local town = root and root:FindFirstChild("Neighborhood")
	for _, house in b.houses do
		house.block = true
		house.tier = N.Loot.Tier
		if house.armed then
			house.armed = nil
			for _, x in if town then town:GetDescendants() else {} do
				if x.Name == "ArmedOwnerSign" and x:IsA("Model") and kit.onPlot(house, x:GetPivot().Position) then
					x:Destroy()
				end
			end
		end
	end
end

-- Its look (Career/GangLooks), under the town's own folder: it goes when the town does.
local function dress(b: Block)
	local root = ctx and ctx.root
	local town = root and root:FindFirstChild("Neighborhood")
	if not town then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Block"
	folder.Parent = town
	b.folder = folder
	local y = b.y
	local lots = b.lots
	local first, last = lots[1], lots[#lots]
	local mid = lots[math.ceil(#lots / 2 + 0.5)] or last
	local function try(what: string, fn: (...any) -> ...any, ...: any)
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[Career/Gang] the block's " .. what .. " failed: " .. tostring(err))
		end
	end
	local dice = Random.new(b.seed + 733)
	-- The barrel, on the first lot's verge.
	try("barrel", Looks.barrel, folder, CFrame.new(b.barrel))
	-- The couch on the kerb, its back to the house: the middle lot's (the only lot's, further along).
	local couchLot = if #lots > 1 then mid else first
	local couchAt = lotPoint(couchLot, if #lots > 1 then 7 else 4.5, 17.4, y)
	try(
		"couch",
		Looks.couch,
		folder,
		CFrame.lookAt(couchAt, couchAt - toRoad(couchLot)) * CFrame.Angles(0, math.rad(dice:NextNumber(-12, 12)), 0),
		dice
	)
	-- A tagged board at each end, read from outside the block.
	local f0: Vector2 = first.f
	local along = Vector3.new(-f0.Y, 0, f0.X)
	local function board(lot: any, way: number)
		local r = Vector2.new(-lot.f.Y, lot.f.X)
		local free = if lot.mirror then 1 else -1
		local t = Vector2.new(along.X, along.Z)
		local u = (if r:Dot(t) * free >= 0 then way else -way) * (widthOf(lot) / 2 + 5)
		local p = lotPoint(lot, u, 16.4, y)
		local out = along * way + toRoad(lot) * 0.35
		try("board", Looks.board, folder, CFrame.lookAt(p, p + out), "THE BLOCK", "TURN BACK")
	end
	board(first, -1)
	board(last, 1)
	-- The shoe line across the road, by the middle lot.
	local a = lotPoint(mid, -(widthOf(mid) / 2 + 9), 14.8, y)
	local across = toRoad(mid) * (if mid.court then 16 else 14.8 * 2)
	try("shoe line", Looks.shoes, folder, a, ground(a + across, y))
	-- The wreck, on the grass beside the last house, nose to the road.
	if #lots > 1 then
		local w = lotPoint(last, widthOf(last) / 2 + 5, 30, y)
		try("wreck", Looks.wreck, folder, CFrame.lookAt(w, w + toRoad(last)))
	end
	local n = 0
	for _, x in folder:GetDescendants() do
		if x:IsA("BasePart") then
			n += 1
		end
	end
	b.parts = n
end

local function setBlock(out: any)
	block = nil
	if map then
		map.Block = nil
	end
	if not GANG_BLOCK or not out then
		return
	end
	local ok, b = pcall(find, out)
	if not ok then
		warn("[Career/Gang] no block: " .. tostring(b))
		return
	end
	if not b then
		return
	end
	block = b
	out.Block = { map = b.map, rect = b.rect, houses = b.houses } -- (Career/TownMap's picture reads `map`)
	claim(b)
	local fine, err = pcall(dress, b)
	if not fine then
		warn("[Career/Gang] the block's look failed: " .. tostring(err))
	end
end

function Gang.block(): any
	return block
end

function Gang.on(pos: Vector3): boolean
	return block ~= nil and inRect(block.rect, pos, 0)
end

-- Dressing up -----------------------------------------------------------------------------------------

local function bit(
	model: Model,
	onto: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part?
	local base = model:FindFirstChild(onto) :: BasePart?
	if not base then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = "Dress"
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.Color = color
	p.Material = material or Enum.Material.Fabric
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = base.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = base
	w.Part1 = p
	w.Parent = p
	p.Parent = base
	return p
end

-- A plate carrier over the hoodie: a front and a back plate, shoulder straps, a cummerbund,
-- three magazine pouches, a drag handle, and the crew's three bars on the back. A knit cap on
-- every other head.
local function vest(m: Model, cap: boolean)
	local ut = m:FindFirstChild("UpperTorso") :: BasePart?
	local lt = m:FindFirstChild("LowerTorso") :: BasePart?
	local head = m:FindFirstChild("Head") :: BasePart?
	if ut then
		local s = ut.Size
		local front, back = -(s.Z / 2 + 0.09), s.Z / 2 + 0.09
		local plastic = Enum.Material.SmoothPlastic
		bit(m, "UpperTorso", Vector3.new(s.X * 0.86, s.Y * 0.86, 0.2), CFrame.new(0, -0.04, front), VEST)
		bit(m, "UpperTorso", Vector3.new(s.X * 0.86, s.Y * 0.9, 0.2), CFrame.new(0, -0.02, back), VEST)
		bit(
			m,
			"UpperTorso",
			Vector3.new(s.X * 0.6, s.Y * 0.5, 0.06),
			CFrame.new(0, 0.12, front - 0.12),
			VEST_TRIM,
			plastic
		)
		for _, side in { -1, 1 } do
			bit(
				m,
				"UpperTorso",
				Vector3.new(0.34, 0.12, s.Z + 0.42),
				CFrame.new(side * (s.X / 2 - 0.36), s.Y / 2 + 0.03, 0),
				VEST_TRIM
			)
			bit(
				m,
				"UpperTorso",
				Vector3.new(0.14, s.Y * 0.5, s.Z + 0.3),
				CFrame.new(side * (s.X / 2 + 0.05), -0.3, 0),
				VEST
			)
		end
		for i = -1, 1 do
			bit(m, "UpperTorso", Vector3.new(0.3, 0.46, 0.18), CFrame.new(i * 0.36, -0.44, front - 0.16), VEST_TRIM)
			bit(
				m,
				"UpperTorso",
				Vector3.new(0.22, 0.1, 0.12),
				CFrame.new(i * 0.36, -0.16, front - 0.18),
				Color3.fromRGB(20, 20, 22),
				plastic
			)
		end
		bit(m, "UpperTorso", Vector3.new(0.5, 0.1, 0.1), CFrame.new(0, s.Y / 2 - 0.1, back + 0.12), VEST_TRIM)
		for i, wide in { 0.7, 0.42, 0.7 } do
			bit(
				m,
				"UpperTorso",
				Vector3.new(wide, 0.09, 0.03),
				CFrame.new(0, 0.34 - i * 0.17, back + 0.11),
				MARK,
				plastic
			)
		end
	end
	if lt then
		local s = lt.Size
		bit(
			m,
			"LowerTorso",
			Vector3.new(s.X + 0.08, 0.2, s.Z + 0.08),
			CFrame.new(0, 0.1, 0),
			Color3.fromRGB(24, 24, 26)
		)
	end
	if head and cap then
		local hs = head.Size
		local d = math.max(hs.X, hs.Z) + 0.1
		local ninety = CFrame.Angles(0, 0, math.rad(90))
		bit(
			m,
			"Head",
			Vector3.new(0.5, d, d),
			CFrame.new(0, hs.Y / 2 - 0.12, 0) * ninety,
			Color3.fromRGB(44, 46, 50),
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
		bit(
			m,
			"Head",
			Vector3.new(0.16, d + 0.06, d + 0.06),
			CFrame.new(0, hs.Y / 2 - 0.34, 0) * ninety,
			Color3.fromRGB(58, 60, 64),
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
		bit(
			m,
			"Head",
			Vector3.new(0.12, d * 0.7, d * 0.7),
			CFrame.new(0, hs.Y / 2 + 0.16, 0) * ninety,
			Color3.fromRGB(44, 46, 50),
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
	end
end

-- Who's fair game -------------------------------------------------------------------------------------

local function humanoidOf(p: Player): Humanoid?
	local c = p.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function fair(p: Player?): boolean
	if not p or not p.Parent then
		return false
	end
	local h = humanoidOf(p)
	return h ~= nil
		and h.Health > 0
		and p:GetAttribute("Status") == "Alive"
		and not p:GetAttribute("Hidden")
		and not p:GetAttribute("InCutscene")
		and not p:GetAttribute("CareerDowned")
end

local function onFeet(m: Member): boolean
	local s = m.state
	return s ~= "Dead" and s ~= "Out" and s ~= "Down" and s ~= "Tied"
end

local function setState(m: Member, s: string)
	m.state = s
	m.model:SetAttribute("GangState", s)
end

-- His gun: up and aimed, or away (slung; the minigun is carried at the hip either way).
local function gunUp(m: Member, on: boolean, at: Vector3?)
	if m.gun == "Minigun" then
		Armed.aim(m.model, true, at)
	else
		Armed.aim(m.model, on, at)
	end
end

-- A bottle in his hand is put out and gone (he's been put down, or he's thrown it).
local function dropBottle(m: Member)
	local b = m.bottle
	m.bottle = nil
	m.windUntil = 0
	if b then
		b:Destroy()
	end
end

-- Shooting ---------------------------------------------------------------------------------------------

local function shareOf(spec: any, dist: number): number
	if spec.Bands then
		for _, band in spec.Bands do
			if dist <= band[1] then
				return band[2]
			end
		end
	end
	return spec.Share or 0.1
end

local function chanceOf(spec: any, from: Vector3, p: Player): number
	local c = 0.3
	local wounds = kit.part("Wounds")
	if wounds and type(wounds.hitChance) == "function" then
		local ok, v = pcall(wounds.hitChance, from, p, "Guard")
		if ok and type(v) == "number" then
			c = v
		end
	end
	return math.min(c * spec.Chance, spec.Cap)
end

-- A round that landed. What became of it: "Dodged" | "Armor" | "Car" | "Hurt <n>" | "Downed" |
-- "Dead" | "None".
local function land(p: Player, from: Vector3, spec: any, dist: number): string
	local h = humanoidOf(p)
	if not h or not fair(p) then
		return "None"
	end
	local wounds = kit.part("Wounds")
	if kit.vehicleOf(p) and wounds and type(wounds.shot) == "function" then
		-- (Sat in a car: the car's to take, by Wounds' own rule; with none left to give, theirs.)
		local ok, res = pcall(wounds.shot, p, from, "Shot on the Block")
		return if ok then tostring(res) else "None"
	end
	if Dodge.refuse(p, "Round") then
		return "Dodged" -- (mid dodge roll, server/Dodge: it went by)
	end
	local root = kit.rootOf(p)
	local plates = p:GetAttribute("CareerArmor")
	if typeof(plates) == "number" and plates > 0 then
		-- (A plate stops it whole, as it does a police round: Career/Wounds.)
		p:SetAttribute("CareerArmor", plates - 1)
		Net.Event:FireAllClients("Sfx", "CareerThud", if root then root.Position else from, {
			Volume = 0.8,
			PlaybackSpeed = 0.55,
			RollOffMaxDistance = 60,
		})
		Net.Event:FireClient(p, "CareerWounds", "plate", from)
		return "Armor"
	end
	local dmg = h.MaxHealth * shareOf(spec, dist)
	if h.Health - dmg > 1 then
		Net.Event:FireClient(p, "Bitten", from, 30)
		h:TakeDamage(dmg)
		return string.format("Hurt %.0f", dmg)
	end
	-- (The last of their health: down as a police round puts them, wounded first if they weren't,
	-- so a friend can still get them up.)
	local cause = "Shot on the Block"
	if wounds and type(wounds.shot) == "function" then
		for _ = 1, 3 do
			local ok, res = pcall(wounds.shot, p, from, cause)
			if not ok then
				break
			end
			if res == "Downed" or res == "Dead" then
				return res
			elseif res ~= "Wounded" and res ~= "Bar" then
				return tostring(res)
			end
		end
		return "Hurt (held)"
	end
	p:SetAttribute("DeathCause", cause)
	Net.Event:FireClient(p, "Bitten", from, 30)
	h.Health = 0
	return "Dead"
end

local fireParams = RaycastParams.new()
fireParams.FilterType = Enum.RaycastFilterType.Exclude
fireParams.IgnoreWater = true

local function muzzleOf(m: Member, at: Vector3): Vector3
	gunUp(m, true, at)
	local eye = (m.head or m.root).Position
	local tip = Armed.muzzle(m.model)
	if tip and kit.clearLine(eye, tip, { m.model }) then
		return tip
	end
	return eye + m.root.CFrame.LookVector * 0.8
end

-- One round of his at `p` (`sure`: it lands, no roll: `gang shoot`). What became of it.
local function fire(m: Member, p: Player, t: number, sure: boolean?): string
	local pr = kit.rootOf(p)
	if not pr or not onFeet(m) or not m.model.Parent then
		return "None"
	end
	local spec = m.spec
	local aim = pr.Position + Vector3.new(0, 0.8, 0)
	local from = muzzleOf(m, aim)
	local dist = (aim - from).Magnitude
	local car = kit.vehicleOf(p)
	local extra: { Instance } = { m.model }
	if car then
		table.insert(extra, car)
	end
	local seen = kit.clearLine(from, aim, extra)
	local hit = seen and (sure == true or rng:NextNumber() < chanceOf(spec, from, p))
	local function wide(k: number): Vector3
		local spread = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.4, 1), rng:NextNumber(-1, 1))
			* (k + dist * 0.06)
		local dir = (aim + spread - from).Unit
		fireParams.FilterDescendantsInstances = kit.blockers({ m.model })
		local ray = workspace:Raycast(from, dir * N.FireReach, fireParams)
		return if ray then ray.Position else from + dir * N.FireReach
	end
	local to = if hit then aim else wide(2)
	local extraFx: { [string]: any } = { Speed = spec.Pitch }
	if spec.Pellets then
		local more = {}
		for _ = 1, spec.Pellets do
			table.insert(more, wide(1.2))
		end
		extraFx.More = more
	end
	Net.Event:FireAllClients("CareerPeople", "shot", from, to, hit, extraFx)
	if Game and Game.Noise and t - m.noiseAt >= N.NoiseGap then
		m.noiseAt = t
		Game.Noise.emit(from, 220, "Gunshot", nil) -- (nobody's: not the crew's noise to the police)
	end
	m.shots += 1
	if m.firstShotAfter == nil and m.tellAt > 0 then
		m.firstShotAfter = t - m.tellAt
	end
	local what = "Missed"
	if hit then
		what = land(p, from, spec, dist)
		if what ~= "Dodged" and what ~= "None" then
			m.hits += 1
		end
	end
	m.last = string.format("%s at %.0f studs: %s", m.gun, dist, what)
	return what
end

-- The burst that's due: its rounds, spaced as the gun fires them, and when the next begins.
local function burstAt(m: Member, p: Player, t: number)
	local spec = m.spec
	local n = spec.Burst
	local mine = m.tellAt
	for i = 1, n do
		local wait = (i - 1) * spec.Rate
		if wait <= 0 then
			fire(m, p, t)
		else
			task.delay(wait, function()
				if m.state == "Fight" and m.tellAt == mine and m.target == p and fair(p) then
					fire(m, p, os.clock())
				end
			end)
		end
	end
	m.fireAt = t + (n - 1) * spec.Rate + rng:NextNumber(spec.Gap[1], spec.Gap[2])
end

-- Bottles -------------------------------------------------------------------------------------------------

-- Where a gangster's bottle broke: the whoomph, fire on the floor there and in a ring round it
-- (the fire the police's bottle leaves: it burns players, no officer, and cooks no car), and a
-- lick of it on a player right beside it.
local function burstFire(at: Vector3)
	Net.Event:FireAllClients("CareerMolotov", at)
	local F = Game and Game.Flame
	local row = N.Molotov
	local b = block
	if not F or typeof(F.patch) ~= "function" or not b then
		return
	end
	-- (Broken in the air, on a branch or a wire: what burns comes down on the ground under it.)
	local floor = kit.floorAt(at, 60)
	if not floor then
		return -- (nothing under it)
	end
	local opts = { life = row.Life, hurt = true, police = true }
	F.patch(floor, nil, opts)
	local patches = 1
	local a0 = rng:NextNumber(0, math.pi * 2)
	local up = Vector3.new(0, 1.5, 0)
	for i = 1, row.Fires do
		local a = a0 + i / row.Fires * math.pi * 2
		local spot = ground(floor + Vector3.new(math.cos(a), 0, math.sin(a)) * row.Ring, floor.Y)
		if math.abs(spot.Y - floor.Y) < 3 and kit.clearLine(floor + up, spot + up) then
			F.patch(spot, nil, opts)
			patches += 1
		end
	end
	lastBurst = { at = floor, t = os.clock(), patches = patches }
	for _, p in Players:GetPlayers() do
		local r = kit.rootOf(p)
		local h = humanoidOf(p)
		if
			r
			and h
			and fair(p)
			and not h.SeatPart
			and (r.Position - at).Magnitude <= row.Reach
			and not Dodge.refuse(p, "Fire") -- (mid dodge roll, server/Dodge)
		then
			if row.Splash >= h.Health then
				p:SetAttribute("DeathCause", "Burned")
			end
			h:TakeDamage(row.Splash)
		end
	end
end

-- The lit bottle, up by his ear: a green bottle, a rag, its flame and its light.
local function litBottle(m: Member): Instance?
	local hand = m.model:FindFirstChild("RightHand") :: BasePart?
	if not hand then
		return nil
	end
	local holder = Instance.new("Model")
	holder.Name = "GangBottle"
	local function piece(
		size: Vector3,
		off: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	): Part
		local p = Instance.new("Part")
		p.Name = "Bottle"
		p.Size = size
		p.Shape = shape or Enum.PartType.Block
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = hand.CFrame * off
		local w = Instance.new("WeldConstraint")
		w.Part0 = hand
		w.Part1 = p
		w.Parent = p
		p.Parent = holder
		return p
	end
	local up = CFrame.Angles(0, 0, math.rad(90))
	local glass = Color3.fromRGB(58, 104, 66)
	piece(
		Vector3.new(0.9, 0.42, 0.42),
		CFrame.new(0, 0.35, -0.1) * up,
		glass,
		Enum.Material.Glass,
		Enum.PartType.Cylinder
	)
	piece(
		Vector3.new(0.4, 0.2, 0.2),
		CFrame.new(0, 0.98, -0.1) * up,
		glass,
		Enum.Material.Glass,
		Enum.PartType.Cylinder
	)
	piece(
		Vector3.new(0.16, 0.34, 0.16),
		CFrame.new(0.04, 1.3, -0.1),
		Color3.fromRGB(206, 196, 170),
		Enum.Material.Fabric
	)
	local flame = piece(
		Vector3.new(0.22, 0.3, 0.22),
		CFrame.new(0.04, 1.52, -0.1),
		Color3.fromRGB(255, 150, 60),
		Enum.Material.Neon
	)
	flame.Name = "LightBox"
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 160, 80)
	light.Range = 14
	light.Brightness = 2.2
	light.Parent = flame
	holder.Parent = m.model
	return holder
end

-- The wind-up: he stops, the gun's away, the bottle's up and lit, and he says so.
local function windUp(m: Member, t: number)
	local row = N.Molotov
	setState(m, "Throw")
	kit.halt(m.walker)
	gunUp(m, false)
	kit.pose(m.model, { phone = true })
	m.bottle = litBottle(m)
	m.windUntil = t + row.Wind
	m.molAt = t + rng:NextNumber(row.Gap[1], row.Gap[2])
	kit.say(m.head or m.root, N.ThrowLines[rng:NextInteger(1, #N.ThrowLines)], m.voice)
	kit.sfx("CareerPin", m.root, { Volume = 0.8, PlaybackSpeed = 1.3, RollOffMinDistance = 8, RollOffMaxDistance = 70 })
end

-- It leaves his hand: up and over, about a second in the air, onto where they're standing now.
local function throw(m: Member, at: Vector3): boolean
	local row = N.Molotov
	dropBottle(m)
	kit.pose(m.model, {})
	local G = kit.part("Grenades")
	if not G or typeof(G.toss) ~= "function" then
		return false
	end
	local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, row.Scatter)
	local from = (m.head or m.root).Position + m.root.CFrame.LookVector * 1.4 + Vector3.new(0, 0.8, 0)
	local to = ground(at + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d), at.Y - 3)
	local off = to - from
	local air = math.clamp(flat(off).Magnitude / 32, 0.75, 1.3)
	local vel = flat(off) / air + Vector3.new(0, (off.Y + 0.5 * workspace.Gravity * air * air) / air, 0)
	local t0 = os.clock()
	local ok, err = pcall(G.toss, from, vel, {
		kind = "Molotov",
		blast = function(where: Vector3)
			local fine, why = pcall(burstFire, where)
			if not fine then
				warn("[Career/Gang] a bottle's fire failed: " .. tostring(why))
			elseif lastBurst then
				lastBurst.flew, lastBurst.air = flat(where - from).Magnitude, os.clock() - t0
			end
		end,
	})
	if not ok then
		warn("[Career/Gang] a bottle's throw failed: " .. tostring(err))
		return false
	end
	m.bottles -= 1
	m.thrown += 1
	m.last = string.format("a bottle thrown %.0f studs, %.2f s in the air", flat(off).Magnitude, air)
	return true
end

-- The states ---------------------------------------------------------------------------------------------

-- Back to where he hangs about.
local function goBack(m: Member)
	dropBottle(m)
	m.target = nil
	gunUp(m, false)
	kit.pose(m.model, {})
	setState(m, "Return")
end

-- The tell: he turns, the gun comes up, he shouts, and the rest of the block look about.
local function tell(m: Member, p: Player, t: number, quick: number?)
	local b = m.block
	if m.seat then
		Bystanders.setPose(m.model, "stand")
	end
	kit.halt(m.walker)
	setState(m, "Tell")
	m.target = p
	m.tellAt = t
	m.fireAt = t + (quick or N.Tell) + (m.spec.Spin or 0)
	m.burst = m.spec.Burst
	m.lastSeen = t
	m.tells += 1
	m.firstShotAfter = nil
	m.molAt = t + rng:NextNumber(N.Molotov.First[1], N.Molotov.First[2])
	local pr = kit.rootOf(p)
	if pr then
		m.lastSeenPos = pr.Position
		kit.face(m.root, pr.Position)
		gunUp(m, true, pr.Position + Vector3.new(0, 0.8, 0))
	end
	kit.say(m.head or m.root, N.Lines[rng:NextInteger(1, #N.Lines)], m.voice)
	-- (Its action worked: a click, and a beat later the clack home; a minigun's motor, a rising whir.)
	kit.sfx("CareerPin", m.root, {
		Volume = 0.9,
		PlaybackSpeed = if m.gun == "Shotgun" then 0.62 elseif m.gun == "Minigun" then 0.5 else 0.8,
		RollOffMinDistance = 8,
		RollOffMaxDistance = 80,
	})
	task.delay(0.42, function()
		if m.state == "Tell" and m.tellAt == t then
			kit.sfx("CareerClank", m.root, {
				Volume = 0.45,
				PlaybackSpeed = if m.gun == "Shotgun" then 1.5 else 1.9,
				RollOffMinDistance = 8,
				RollOffMaxDistance = 80,
			})
		end
	end)
	for _, o in members do
		if o ~= m and o.block == b and (o.root.Position - m.root.Position).Magnitude <= N.Shout then
			o.wary = math.max(o.wary, t + N.Wary)
		end
	end
end

-- Someone's hurt one of them: the block knows who for a while, and whoever of them saw it turns
-- on them now.
local function anger(m: Member, by: Player?, t: number)
	local b = m.block
	if not by or b.calm then
		return
	end
	b.hostile[by] = t + N.Grudge
	local at = m.root.Position
	for _, o in members do
		if o.block ~= b or not onFeet(o) then
			continue
		end
		local eye = (o.head or o.root).Position
		if
			o ~= m
			and ((eye - at).Magnitude > N.Witness or not kit.clearLine(eye, at + Vector3.new(0, 1, 0), { o.model }))
		then
			continue
		end
		o.wary = math.max(o.wary, t + N.Wary)
		if o.state == "Idle" or o.state == "Return" then
			tell(o, by, t, 0.7)
		end
	end
end

-- Whether he can see `p` (their root `pr`) and it's his business: inside the bounds (as far as
-- N.Chase past them for the one he's after), or someone the block has a grudge against.
local function sees(m: Member, p: Player, pr: BasePart, t: number): boolean
	local b = m.block
	local at = pr.Position
	local after = m.target == p and (m.state == "Fight" or m.state == "Tell" or m.state == "Throw")
	local grudge = (b.hostile[p] or 0) > t
	if not grudge and not inRect(b.rect, at, if after then N.Chase else 0) then
		return false
	end
	local eye = (m.head or m.root).Position
	local off = at - eye
	local d = off.Magnitude
	local base = if after or grudge then N.FightSight else N.Sight
	if d > base * 1.5 or d > kit.sightRange(p, at, base) then
		return false
	end
	if d > N.Close and not after and t >= m.wary then
		local look = flat(m.root.CFrame.LookVector)
		local to = flat(off)
		if look.Magnitude > 0.01 and to.Magnitude > 0.01 and look.Unit:Dot(to.Unit) < N.Fov then
			return false
		end
	end
	local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
	local car = kit.vehicleOf(p)
	local extra: { Instance } = { m.model }
	if car then
		table.insert(extra, car)
	end
	return kit.clearLine(eye, if head then head.Position else at, extra)
end

-- Who he can see that's his business: the one he's after first, else the nearest.
local function perceive(m: Member, t: number)
	local best, bestD, bestPos = nil, math.huge, nil
	if not m.block.calm then
		for _, p in kit.survivors() do
			local pr = kit.rootOf(p)
			if not pr or not fair(p) or not sees(m, p, pr, t) then
				continue
			end
			local d = (pr.Position - m.root.Position).Magnitude
			if p == m.target then
				d = -1
			end
			if d < bestD then
				best, bestD, bestPos = p, d, pr.Position
			end
		end
	end
	m.seen, m.seenPos = best, bestPos
end

-- What he does with nobody to shoot at.
local function idle(m: Member, t: number)
	local b = m.block
	if m.job == "walk" then
		if t < m.pauseUntil then
			return
		end
		local goal = b.route[m.ri]
		if not goal or kit.walk(m.walker, goal, N.Walk, t) or m.walker.stuck >= 3 then
			if m.ri + m.step < 1 or m.ri + m.step > #b.route then
				m.step = -m.step
				m.pauseUntil = t + rng:NextNumber(N.Pause[1], N.Pause[2])
			end
			m.ri = math.clamp(m.ri + m.step, 1, #b.route)
		end
		return
	end
	if m.seat then
		return
	end
	if t >= m.nextTurn then
		m.nextTurn = t + rng:NextNumber(3, 7)
		if m.job == "indoors" then
			m.root.CFrame = m.root.CFrame * CFrame.Angles(0, rng:NextNumber(-1.6, 1.6), 0)
		else
			local at = m.face + Vector3.new(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5))
			kit.face(m.root, at)
		end
	end
end

local function down(m: Member, s: string)
	dropBottle(m)
	setState(m, s)
	kit.halt(m.walker)
	kit.pose(m.model, {})
end

local function die(m: Member)
	if m.state == "Dead" then
		return
	end
	dropBottle(m)
	setState(m, "Dead")
	kit.pose(m.model, {})
	byModel[m.model] = nil
	-- (what he had on him, sometimes: Career/Loot's own cash, where he fell)
	local Loot = kit.part("Loot")
	if Loot and typeof(Loot.spawnAt) == "function" and rng:NextNumber() < N.Cash.Chance then
		local mine = token
		task.delay(Config.DropDelay or 0.6, function()
			if mine ~= token or not m.root.Parent then
				return
			end
			local p = ground(
				m.root.Position + Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5)),
				m.block.y
			)
			local ok, err = pcall(
				Loot.spawnAt,
				"Cash",
				CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
				{ heist = true, tier = N.Cash.Tier }
			)
			if not ok then
				warn("[Career/Gang] a gangster's cash failed: " .. tostring(err))
			end
		end)
	end
end

local function tick(m: Member, t: number, look: boolean)
	local st = m.state
	if st == "Dead" then
		return
	end
	if not m.model.Parent or Bystanders.isDead(m.model) then
		die(m)
		return
	end
	if st == "Tied" then
		return
	end
	if Bystanders.isDown(m.model) then
		if Bystanders.isStaggered(m.model) then
			if st ~= "Down" then
				down(m, "Down")
			end
		elseif st ~= "Out" then
			down(m, "Out")
		end
		return
	end
	local b = m.block
	if st == "Out" or st == "Down" then
		-- Up again: after whoever put him down, if they're still about.
		local by = m.bonkedBy
		m.bonkedBy = nil
		m.seat = nil -- (he's not sitting back down tonight)
		if by and fair(by) and not b.calm then
			b.hostile[by] = t + N.Grudge
			tell(m, by, t, 0.8)
		else
			goBack(m)
		end
		st = m.state
	end
	if t < m.holdUntil then
		kit.halt(m.walker) -- (a round in him: it stops him a moment)
		return
	end
	if look then
		perceive(m, t)
	end
	local seen = m.seen
	if st == "Idle" or st == "Return" then
		if seen then
			tell(m, seen, t)
			return
		end
		if st == "Return" then
			local there = kit.walk(m.walker, m.post, N.Walk + 2, t) or m.walker.stuck >= 3
			if m.job == "walk" or there then
				setState(m, "Idle")
				if m.seat and there then
					Bystanders.setPose(m.model, "sit", m.seat)
				elseif there then
					kit.face(m.root, m.face)
				end
			end
		else
			idle(m, t)
		end
		gunUp(m, false)
		return
	end
	local target = m.target
	local tr = target and kit.rootOf(target)
	if not target or not tr or not fair(target) or b.calm then
		if seen and seen ~= target and not b.calm then
			tell(m, seen, t, 0.8) -- (someone else in sight: the gun turns to them)
		else
			goBack(m)
		end
		return
	end
	local can = seen == target
	if can then
		m.lastSeen = t
		m.lastSeenPos = tr.Position
	elseif seen then
		tell(m, seen, t, 0.8)
		return
	end
	if t - m.lastSeen > N.Lose then
		goBack(m)
		return
	end
	local aim = tr.Position + Vector3.new(0, 0.8, 0)
	if st == "Throw" then
		kit.halt(m.walker)
		kit.face(m.root, tr.Position)
		if t >= m.windUntil then
			throw(m, m.lastSeenPos or tr.Position)
			setState(m, "Fight")
			m.fireAt = math.max(m.fireAt, t + 0.8)
			gunUp(m, true, aim)
		end
		return
	end
	if st == "Tell" then
		kit.halt(m.walker)
		if can then
			kit.face(m.root, tr.Position)
			gunUp(m, true, aim)
		end
		if t >= m.fireAt then
			setState(m, "Fight")
		end
		return
	end
	-- Fight.
	local spec = m.spec
	local d = (tr.Position - m.root.Position).Magnitude
	if can then
		kit.face(m.root, tr.Position)
		gunUp(m, true, aim)
	end
	-- (the one indoors holds his room: come in after him; the rest close in until they're well
	-- inside their gun's reach, and no further than the block's edge)
	local far = d > spec.Keep[2] or not can
	if m.job ~= "indoors" and far then
		local goal = clampRect(b.rect, m.lastSeenPos or tr.Position, N.Chase - 2)
		kit.walk(m.walker, goal, if m.gun == "Minigun" then N.Heavy else N.Hurry, t)
	elseif m.job == "indoors" or d < spec.Keep[2] * 0.8 then
		kit.halt(m.walker)
	end
	if not can then
		return
	end
	local row = N.Molotov
	if m.bottles > 0 and t >= m.molAt and d >= row.Near and d <= row.Far and m.job ~= "indoors" then
		windUp(m, t)
		return
	end
	if t >= m.fireAt and d <= spec.Range then
		burstAt(m, target, t)
	end
end

-- Hurting them ---------------------------------------------------------------------------------------------

-- What's in `by`'s hands, in lower case ("" when it can't be read).
local function held(by: Player?): string
	if not by or not Game or not Game.Items or not Game.Items.equipped then
		return ""
	end
	local ok, e = pcall(Game.Items.equipped, by)
	return if ok then tostring(e) else ""
end

-- What a hit takes off him: its gun's own Damage (HeadDamage to the head), or the gun named
-- (`gang hit`, a mounted gun's round: server/Gun's `mounted`).
local function damageOf(m: Member, by: Player?, head: boolean): number
	local F = Game and Game.Flame
	local id = held(by)
	local gun = m.as or (Game and Game.Gun and Game.Gun.mounted) or Config.Guns[id]
	if F and F.searing == true then
		return N.Fire -- (fire that's on him: a burning patch, the stream)
	end
	if typeof(gun) == "table" then
		local dmg = if head then gun.HeadDamage or gun.Damage else gun.Damage
		if typeof(dmg) == "number" and dmg > 0 then
			return dmg
		end
		if gun.Flame or string.find(string.lower(id), "flame", 1, true) then
			return N.Fire
		end
		return gun.BoltDamage or gun.GlobDamage or N.Other
	end
	return N.Other
end

local function hurt(m: Member, by: Player?, from: Vector3, impulse: Vector3?, head: boolean): boolean
	if m.state == "Dead" then
		return true
	end
	local F = Game and Game.Flame
	if not by and F and F.searing == true then
		return true -- (nobody's fire: their own bottles', a wreck's. It doesn't burn them)
	end
	local t = os.clock()
	local dmg = damageOf(m, by, head)
	m.hp -= dmg
	if m.state == "Out" or m.state == "Tied" then
		m.hp = 0 -- (out cold or tied: one round ends him)
	end
	HpBar.set(m.model, math.max(m.hp, 0), m.max) -- (the bar over him: client HealthBars)
	kit.crime(by, "shot someone on the Block", true, m.root.Position) -- (whoever sees them next has seen who did it)
	if m.hp <= 0 then
		local at = m.root.Position
		die(m)
		m.dying = true
		Bystanders.kill(m.model, from, by, impulse)
		m.dying = false
		-- (the others who saw him fall)
		local b = m.block
		if by and not b.calm then
			b.hostile[by] = t + N.Grudge
			for _, o in members do
				local eye = (o.head or o.root).Position
				if
					o.block == b
					and onFeet(o)
					and (eye - at).Magnitude <= N.Witness
					and kit.clearLine(eye, at + Vector3.new(0, 1, 0), { o.model })
				then
					o.wary = math.max(o.wary, t + N.Wary)
					if o.state == "Idle" or o.state == "Return" then
						tell(o, by, t, 0.7)
					end
				end
			end
		end
		return true
	end
	if onFeet(m) then
		m.holdUntil = t + 0.25
		kit.sfx("CareerClank", m.root.Position, {
			Volume = 0.4,
			PlaybackSpeed = 0.8 + rng:NextNumber(0, 0.25),
			RollOffMaxDistance = 80,
		}) -- (the plate rings: he's hit, and still up)
	end
	anger(m, by, t)
	return true
end

-- Spawning --------------------------------------------------------------------------------------------------

type Spot = {
	cf: CFrame,
	job: string,
	where: string,
	gun: string?,
	bottles: number,
	house: any?,
	stoop: boolean?,
	face: Vector3,
}

local function pickGun(dice: Random, roll: { [string]: number }): string
	return if dice:NextNumber() < roll.Rifle then "Rifle" else "Shotgun"
end

-- Who's on the block tonight, and where: by the town's seed, so a seed's block is the same.
local function roster(b: Block): { Spot }
	local dice = Random.new(b.seed * 7 + 31)
	local lots = b.lots
	local y = b.y
	local out: { Spot } = {}
	local first, last = lots[1], lots[#lots]
	local several = #lots > 1
	local function add(at: Vector3, face: Vector3, job: string, where: string, gun: string?, house: any?): Spot
		local look = Vector3.new(face.X, at.Y, face.Z)
		local s: Spot = {
			cf = if (look - at).Magnitude > 0.5 then CFrame.lookAt(at, look) else CFrame.new(at),
			job = job,
			where = where,
			gun = gun,
			bottles = 0,
			house = house,
			face = face,
		}
		table.insert(out, s)
		return s
	end
	-- Round the barrel: the first has the minigun.
	local ring = { { 13 - 3.4, 17.8 }, { 13 + 3.4, 17.8 }, { 13, 20.6 } }
	for i = 1, N.Group[if several then 2 else 1] do
		local p = lotPoint(first, ring[i][1], ring[i][2], y)
		add(p, b.barrel, "group", "by the barrel", if i == 1 then "Minigun" else nil)
	end
	-- Walking the verge, end to end.
	for i = 1, N.Walkers[if #lots > 2 then 2 else 1] do
		local s = add(
			b.route[if i == 1 then 1 else #b.route],
			b.route[if i == 1 then 2 else #b.route - 1],
			"walk",
			"walking the block"
		)
		s.stoop = i == 1 -- (kept for the walker's start: the first from the near end)
	end
	-- A lookout by the far board (a second minigun on a long block).
	if several then
		local p = lotPoint(last, 15, 18.2, y)
		local away = p + Vector3.new(-first.f.Y, 0, first.f.X) * 20
		add(p, away, "lookout", "the far end", if N.Miniguns[if #lots > 2 then 2 else 1] > 1 then "Minigun" else nil)
	end
	-- On the stoops.
	for i, house in b.houses do
		local front = house.front
		if typeof(front) == "CFrame" and (i == 1 or dice:NextNumber() < N.Stoop) then
			local at = front.Position
			local s = add(at, at - front.LookVector * 10, "stoop", "the stoop of " .. tostring(house.id), nil, house)
			s.stoop = true
		end
	end
	-- Indoors: the first of each house, then a second while there's room on the roster.
	local second: { Spot } = {}
	for _, house in b.houses do
		local spots: { CFrame } = {}
		for _, room in house.rooms or {} do
			if (room.floor or 0) == 0 then
				for _, cf in room.people or {} do
					if typeof(cf) == "CFrame" and kit.inHouse(house, cf.Position) then
						table.insert(spots, cf)
					end
				end
			end
		end
		for i = #spots, 2, -1 do
			local j = dice:NextInteger(1, i)
			spots[i], spots[j] = spots[j], spots[i]
		end
		local n = dice:NextInteger(N.Indoors[1], N.Indoors[2])
		for i = 1, math.min(n, #spots) do
			local cf = spots[i]
			local at = kit.roomy(cf.Position, house) or cf.Position
			local s: Spot = {
				cf = CFrame.new(at) * cf.Rotation,
				job = "indoors",
				where = "in " .. tostring(house.id),
				gun = pickGun(dice, N.RollIndoors),
				bottles = 0,
				house = house,
				face = at + cf.LookVector * 6,
			}
			if i == 1 then
				table.insert(out, s)
			else
				table.insert(second, s)
			end
		end
	end
	for _, s in second do
		if #out < N.Most then
			table.insert(out, s)
		end
	end
	while #out > N.Most do
		table.remove(out)
	end
	for _, s in out do
		if not s.gun then
			s.gun = pickGun(dice, N.Roll)
		end
		if s.job ~= "indoors" and s.gun ~= "Minigun" and dice:NextNumber() < N.Molotov.Share then
			s.bottles = N.Molotov.Count
		end
	end
	return out
end

-- A seat on a house's front steps, facing the road (nothing to see: the steps are the seat).
local function stoopSeat(house: any, y: number): Seat?
	local front = house.front
	if typeof(front) ~= "CFrame" then
		return nil
	end
	local at = front.Position + front.LookVector * 3.3
	local top = kit.floorAt(Vector3.new(at.X, y + 6, at.Z), 10)
	if not top then
		return nil
	end
	local seat = Instance.new("Seat")
	seat.Name = "GangStoop"
	seat.Size = Vector3.new(2, 0.4, 2)
	seat.Transparency = 1
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanQuery = false
	seat.CanTouch = false
	seat.Disabled = true -- (nobody else sits on it by walking over it)
	seat.CFrame = CFrame.lookAt(top + Vector3.new(0, 0.25, 0), top + Vector3.new(0, 0.25, 0) - front.LookVector)
	seat.Parent = kit.folder()
	return seat
end

local function spawnOne(b: Block, s: Spot, index: number, mine: number)
	local gun = s.gun or "Rifle"
	local spec = N.Guns[gun]
	local seat: Seat? = nil
	if s.job == "stoop" and s.house then
		seat = stoopSeat(s.house, b.y)
	end
	local me: Member? = nil
	local model = Bystanders.spawn(s.cf, {
		group = GROUP,
		name = "a gangster",
		parent = kit.folder(),
		look = LOOKS[(index * 7 + b.seed) % #LOOKS + 1],
		pose = "stand",
		scripted = true,
		speed = N.Walk,
		downTime = N.KO,
		stagger = N.Stagger,
		tough = true, -- (any first blow only knocks him over: Bystanders)
		mood = "stern",
		lines = {},
		dress = function(m: Model)
			vest(m, index % 2 == 0)
		end,
		onShot = function(by: Player?, from: Vector3, impulse: Vector3?, head: boolean?): boolean
			local m = me
			if not m then
				return true
			end
			return hurt(m, by, from, impulse, head == true)
		end,
		onBonk = function(by: Player?, _count: number, out: boolean)
			local m = me
			if not m or m.state == "Dead" then
				return
			end
			kit.crime(by, "hit someone on the Block", true, m.root.Position)
			if m.state ~= "Tied" then
				m.bonkedBy = by
				down(m, if out then "Out" else "Down")
			end
			anger(m, by, os.clock())
		end,
	})
	if not model then
		if seat then
			seat:Destroy()
		end
		return
	end
	if mine ~= token then
		model:Destroy() -- (cleared while his clothes loaded)
		if seat then
			seat:Destroy()
		end
		return
	end
	local t = os.clock()
	local m: Member = {
		block = b,
		model = model,
		humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = model:FindFirstChild("HumanoidRootPart") :: BasePart,
		head = model:FindFirstChild("Head") :: BasePart?,
		walker = kit.walker(model),
		gun = gun,
		spec = spec,
		hp = N.Health[gun] or 16,
		max = N.Health[gun] or 16,
		job = s.job,
		where = s.where,
		post = s.cf.Position,
		face = s.face,
		house = s.house,
		seat = seat,
		ri = if s.job == "walk" and not s.stoop then #b.route - 1 else 2,
		step = if s.job == "walk" and not s.stoop then -1 else 1,
		state = "Idle",
		target = nil,
		seen = nil,
		seenPos = nil,
		lastSeen = -100,
		lastSeenPos = nil,
		tellAt = 0,
		fireAt = 0,
		burst = spec.Burst,
		wary = 0,
		pauseUntil = t + rng:NextNumber(0, 3),
		nextTurn = t + rng:NextNumber(1, 5),
		holdUntil = 0,
		noiseAt = -10,
		bottles = s.bottles,
		molAt = 0,
		windUntil = 0,
		bottle = nil,
		bonkedBy = nil,
		dying = false,
		as = nil,
		voice = { Voice = "1", Pitch = rng:NextNumber(0.7, 0.86), Speed = rng:NextNumber(1.0, 1.12), Volume = 2 },
		tells = 0,
		firstShotAfter = nil,
		shots = 0,
		hits = 0,
		thrown = 0,
		last = nil,
	}
	Armed.equip(model, gun, { part = "UpperTorso", at = SLING })
	me = m
	byModel[model] = m
	table.insert(members, m)
	model:SetAttribute("Role", "gang")
	model:SetAttribute("Gang", gun)
	model:SetAttribute("GangState", "Idle")
	if seat then
		Bystanders.setPose(model, "sit", seat)
	end
	gunUp(m, false)
	kit.onThrownHit(model, function(speed: number, by: Player?, part: BasePart)
		if not onFeet(m) then
			return
		end
		if by then
			kit.crime(by, "threw something at someone on the Block", true, m.root.Position)
		end
		if speed >= N.ThrownKO then
			m.bonkedBy = by
			Bystanders.bonk(model, part.Position, by, part.AssemblyLinearVelocity * 0.4)
		else
			anger(m, by, os.clock())
		end
	end)
	kit.tieable(model, {
		canTie = function(): boolean
			return m.state == "Out"
		end,
		onTied = function()
			dropBottle(m)
			setState(m, "Tied")
			kit.halt(m.walker)
		end,
		-- (The tie's given, Career/ZipTies: he's up and after whoever tied him.)
		onFreed = function(by: Player?)
			if m.state ~= "Tied" then
				return
			end
			local now = os.clock()
			m.seat = nil
			if by and fair(by) and not b.calm then
				b.hostile[by] = now + N.Grudge
				tell(m, by, now, 0.8)
			else
				goBack(m)
			end
		end,
	})
end

function Gang.clear()
	token += 1
	for _, m in members do
		dropBottle(m)
		if m.seat then
			m.seat:Destroy()
		end
	end
	table.clear(members)
	table.clear(byModel)
	if block then
		table.clear(block.hostile)
		block.calm = false
	end
	Bystanders.clear(GROUP)
	local f = workspace:FindFirstChild("CareerResidents")
	for _, x in if f then f:GetChildren() else {} do
		if x.Name == "GangStoop" then
			x:Destroy()
		end
	end
end

function Gang.stop()
	Gang.clear()
end

-- A heist's start: the block's people (nobody in a town brawl: nobody's home there).
function Gang.start(out: any?)
	if out then
		map = out
	end
	Gang.clear()
	local b = block
	if not GANG_BLOCK or not b or gs:GetAttribute("CareerBrawl") == true then
		return
	end
	local mine = token
	local ok, list = pcall(roster, b)
	if not ok then
		warn("[Career/Gang] nobody on the block: " .. tostring(list))
		return
	end
	for i, s in list do
		task.spawn(spawnOne, b, s, i, mine)
	end
end

-- A new town in the same `out`: the old block went with it.
function Gang.rebuild(out: any?)
	if out then
		map = out
	end
	Gang.clear()
	setBlock(map)
end

-- A life gone (shot down, arrested, taken): nobody holds it against the new face.
function Gang.onPlayerDied(player: Player)
	if block then
		block.hostile[player] = nil
	end
	for _, m in members do
		if m.bonkedBy == player then
			m.bonkedBy = nil
		end
		if m.target == player and onFeet(m) then
			goBack(m)
		end
	end
end
Gang.onPlayerRespawned = Gang.onPlayerDied

-- Debug ------------------------------------------------------------------------------------------------------

local function nearest(player: Player?, pred: ((Member) -> boolean)?): (Member?, number)
	local r = player and (kit.rootOf(player) or (player.Character and player.Character.PrimaryPart))
	local best, bestD = nil, math.huge
	for _, m in members do
		if m.state ~= "Dead" and m.model.Parent and (not pred or pred(m)) then
			local d = if r then (m.root.Position - r.Position).Magnitude else 0
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best, bestD
end

function Gang.describe(): string
	if not GANG_BLOCK then
		return "GANG_BLOCK is off: no block in this build"
	end
	local b = block
	if not b then
		return "this town has no block (no run-down home)"
	end
	local ids = {}
	for _, h in b.houses do
		table.insert(ids, tostring(h.id) .. " (" .. tostring(h.tier) .. ")")
	end
	local rows = {}
	local count: { [string]: number } = {}
	for _, m in members do
		count[m.gun] = (count[m.gun] or 0) + 1
		local p = m.root.Position
		table.insert(
			rows,
			string.format(
				"%s %s (%.0f, %.0f) %s hp %s/%d%s: %s%s%s",
				m.job,
				m.where,
				p.X,
				p.Z,
				m.gun,
				string.format("%.1f", math.max(m.hp, 0)),
				m.max,
				if m.bottles > 0 then string.format(" +%d bottles", m.bottles) else "",
				m.state,
				if m.firstShotAfter
					then string.format(" · first shot %.2f s after the shout", m.firstShotAfter)
					else "",
				if m.shots > 0 or m.thrown > 0
					then string.format(
						" · shots %d, landed %d, thrown %d · last: %s",
						m.shots,
						m.hits,
						m.thrown,
						m.last or ""
					)
					else ""
			)
		)
	end
	return string.format(
		"the Block, seed %d: %d houses [%s] · bounds x %.0f..%.0f, z %.0f..%.0f (%.0f by %.0f) · its look: %d parts · %s"
			.. "%d gangsters (AK %d, shotgun %d, minigun %d)%s",
		b.seed,
		#b.houses,
		table.concat(ids, ", "),
		b.rect.x0,
		b.rect.x1,
		b.rect.z0,
		b.rect.z1,
		b.rect.x1 - b.rect.x0,
		b.rect.z1 - b.rect.z0,
		b.parts,
		if b.calm then "CALM · " else "",
		#members,
		count.Rifle or 0,
		count.Shotgun or 0,
		count.Minigun or 0,
		if #rows > 0 then " · " .. table.concat(rows, " | ") else " (none: no job on, or a brawl)"
	)
end

-- night career gang: the block and everyone on it (where, gun, health, state). Words after it:
--   go [in]        stands you on the road just outside the block's nearer end, looking in (`in`:
--                  20 studs inside it)
--   calm | angry [grudge]   they see nobody and go back to their spots | as they are (grudge: and
--                  they know you wherever you stand, as if you'd shot one)
--   hit <n> <gun> [head]   the nearest gangster takes n rounds of that gun (Pistol, Rifle,
--                  Minigun ...) from where you stand: his health before and after
--   kill <gun> [head]      ...as many as it takes: the count
--   bonk           the nearest takes a bat's blow from you (twice while he's down: out cold)
--   shoot [n] [gun]   n rounds of the nearest gangster's (or the nearest with that gun) that land
--                  on you, no roll: what each did
--   tell           the nearest sees you now: the shout, and the seconds to his first round
--   molotov        the nearest who carries bottles winds up and throws at you now
--   fire           where the last bottle broke and how many patches it lit
--   roster         who the block would have, without spawning anyone (a town at base camp)
function Gang.debug(d: { [string]: any })
	d.gang = function(player: Player?, arg: any): string
		local words = string.split(tostring(arg or ""), " ")
		local word = string.lower(words[1] or "")
		local b = block
		if word == "" then
			return Gang.describe()
		end
		if not GANG_BLOCK or not b then
			return Gang.describe()
		end
		local t = os.clock()
		if word == "roster" then
			local ok, list = pcall(roster, b)
			if not ok then
				return "roster failed: " .. tostring(list)
			end
			local rows = {}
			for _, s in list :: { Spot } do
				local p = s.cf.Position
				table.insert(
					rows,
					string.format(
						"%s %s (%.0f, %.0f) %s%s",
						s.job,
						s.where,
						p.X,
						p.Z,
						tostring(s.gun),
						if s.bottles > 0 then " +bottles" else ""
					)
				)
			end
			return string.format("%d on the block of seed %d: %s", #rows, b.seed, table.concat(rows, " | "))
		end
		if word == "calm" or word == "angry" then
			b.calm = word == "calm"
			table.clear(b.hostile)
			for _, m in members do
				if b.calm and onFeet(m) and m.state ~= "Idle" then
					goBack(m)
				elseif not b.calm and player and onFeet(m) then
					m.wary = t + N.Wary
				end
			end
			-- (`angry grudge`: as if you'd shot one, they know you wherever you stand)
			local grudge = string.lower(words[2] or "") == "grudge"
			if not b.calm and player and grudge then
				b.hostile[player] = t + N.Grudge
			end
			return if b.calm
				then "calm: they see nobody"
				elseif grudge then "angry, with a grudge: the block is after you wherever you stand"
				else "angry: they shoot whoever they see on the block"
		end
		if word == "fire" then
			local l = lastBurst
			return if l
				then string.format(
					"the last bottle flew %.0f studs in %.2f s, broke at (%.0f, %.1f, %.0f) %.1f s ago and lit %d patches (%d s each, %d hp at once within %d studs)",
					l.flew or 0,
					l.air or 0,
					l.at.X,
					l.at.Y,
					l.at.Z,
					t - l.t,
					l.patches,
					N.Molotov.Life,
					N.Molotov.Splash,
					N.Molotov.Reach
				)
				else "no bottle has broken yet"
		end
		if not player or not player.Character then
			return "no character"
		end
		if word == "go" then
			local r = b.rect
			local a, z = b.route[1], b.route[#b.route]
			local pr = kit.rootOf(player)
			local near = if pr and (pr.Position - z).Magnitude < (pr.Position - a).Magnitude then z else a
			local inward = flat(Vector3.new((r.x0 + r.x1) / 2, near.Y, (r.z0 + r.z1) / 2) - near)
			inward = if inward.Magnitude > 1 then inward.Unit else Vector3.zAxis
			-- (on the road's own line, off the verge: the block's first lot's road point)
			local lot = if near == a then b.lots[1] else b.lots[#b.lots]
			local o = origin()
			local onRoad = Vector3.new(o.X + lot.rp.X, b.y, o.Z + lot.rp.Y)
			local along = flat(near - onRoad)
			local dirOut = Vector3.new(-lot.f.Y, 0, lot.f.X)
			if dirOut:Dot(along) < 0 then
				dirOut = -dirOut
			end
			-- (out along the road to the bounds' edge, then 6 studs more, or 20 inside it)
			local edge = 0
			for step = 0, 400, 2 do
				if not inRect(r, onRoad + dirOut * step, 0) then
					edge = step
					break
				end
			end
			local dist = if string.lower(words[2] or "") == "in" then edge - 20 else edge + 6
			local stand = ground(onRoad + dirOut * dist, b.y) + Vector3.new(0, 3, 0)
			player.Character:PivotTo(CFrame.lookAt(stand, stand - dirOut))
			return string.format(
				"at (%.0f, %.0f), %s the block's edge by %s, looking in",
				stand.X,
				stand.Z,
				if dist < edge then "20 studs inside" else "6 studs outside",
				tostring(lot.id)
			)
		end
		local pr = kit.rootOf(player) or player.Character.PrimaryPart
		if not pr then
			return "no character"
		end
		if word == "hit" or word == "kill" then
			local n = if word == "hit" then math.clamp(tonumber(words[2]) or 1, 1, 400) else 400
			local id = if word == "hit" then words[3] else words[2]
			local headWord = string.lower((if word == "hit" then words[4] else words[3]) or "")
			local gun = Config.Guns[id or "Pistol"]
			if not gun then
				return "no such gun: " .. tostring(id) .. " (Pistol, Rifle, Minigun ...)"
			end
			local m, dist = nearest(player)
			if not m then
				return "no gangster alive"
			end
			local was, state = m.hp, m.state
			local rounds = 0
			while m.state ~= "Dead" and rounds < n do
				rounds += 1
				m.as = gun
				Bystanders.shot(m.model, pr.Position, player, nil, headWord == "head")
				m.as = nil
			end
			return string.format(
				"%s %s, %.0f studs, was %s: %d %s round%s to the %s: health %.1f → %.1f of %d · now %s",
				m.gun,
				m.where,
				dist,
				state,
				rounds,
				gun.Id,
				if rounds == 1 then "" else "s",
				if headWord == "head" then "head" else "body",
				was,
				math.max(m.hp, 0),
				m.max,
				m.state
			)
		end
		if word == "bonk" then
			local m, dist = nearest(player)
			if not m then
				return "no gangster alive"
			end
			local was = m.state
			local landed = Bystanders.bonk(m.model, pr.Position, player)
			return string.format(
				"%s %s, %.0f studs, was %s: the blow %s · staggered %s, down %s · now %s",
				m.gun,
				m.where,
				dist,
				was,
				if landed then "landed" else "did nothing",
				tostring(Bystanders.isStaggered(m.model)),
				tostring(Bystanders.isDown(m.model)),
				m.state
			)
		end
		if word == "shoot" then
			local n = math.clamp(tonumber(words[2]) or 1, 1, 30)
			local want = words[3]
			local m, dist = nearest(player, function(o: Member): boolean
				return onFeet(o) and (want == nil or string.lower(o.gun) == string.lower(want))
			end)
			if not m then
				return "no gangster on his feet" .. (if want then " with a " .. want else "")
			end
			local h = humanoidOf(player)
			local out = {}
			for _ = 1, n do
				local before = if h then h.Health else 0
				local what = fire(m, player, t, true)
				table.insert(
					out,
					string.format(
						"%s (health %.0f → %.0f of %.0f)",
						what,
						before,
						if h then h.Health else 0,
						if h then h.MaxHealth else 0
					)
				)
			end
			return string.format("%s %s at %.0f studs: %s", m.gun, m.where, dist, table.concat(out, "; "))
		end
		if word == "tell" then
			local m, dist = nearest(player, onFeet)
			if not m then
				return "no gangster on his feet"
			end
			b.hostile[player] = t + N.Grudge
			tell(m, player, t)
			return string.format(
				"%s %s, %.0f studs, has seen you: first round in %.1f s",
				m.gun,
				m.where,
				dist,
				m.fireAt - t
			)
		end
		if word == "molotov" then
			local m, dist = nearest(player, function(o: Member): boolean
				return onFeet(o) and o.bottles > 0
			end)
			if not m then
				return "nobody on his feet carries a bottle"
			end
			b.hostile[player] = t + N.Grudge
			if m.state == "Idle" or m.state == "Return" then
				tell(m, player, t, 0.1)
			end
			m.target = player
			m.lastSeen = t
			m.lastSeenPos = pr.Position
			kit.face(m.root, pr.Position)
			windUp(m, t)
			if b.calm then
				-- (calm, nobody's fought: the throw itself, for a look at the arc and the fire)
				local at = pr.Position
				task.delay(N.Molotov.Wind, function()
					if onFeet(m) and m.model.Parent then
						kit.face(m.root, at)
						throw(m, at)
						goBack(m)
					end
				end)
			end
			return string.format(
				"%s %s, %.0f studs: the bottle's lit, thrown in %.1f s (%d left after it)",
				m.gun,
				m.where,
				dist,
				N.Molotov.Wind,
				m.bottles - 1
			)
		end
		return "gang [go [in] | calm | angry [grudge] | hit <n> <gun> [head] | kill <gun> [head] | bonk | shoot [n] [gun] | tell | molotov | fire | roster]"
	end
end

-- Init -----------------------------------------------------------------------------------------------------

function Gang.init(game_: any, out: any, ctx_: any)
	Game, map, ctx = game_, out, ctx_
	if not GANG_BLOCK then
		return
	end
	Bystanders.preload(LOOKS)
	setBlock(map)
	if started then
		return
	end
	started = true
	-- The axe and the nitrogen's bat end anyone else outright (Bystanders.kill): on a gangster
	-- who's up, or only knocked over, they're a blow like any other. Out cold or tied, they end him.
	local B: any = Bystanders
	local rawKill = B.kill
	B.kill = function(model: Model, from: Vector3, by: Player?, ...: any): boolean
		local m = byModel[model]
		if m and not m.dying and by and m.state ~= "Tied" and m.state ~= "Out" then
			local id = string.lower(held(by))
			if id == "bat" or string.find(id, "axe", 1, true) then
				if not (Bystanders.isDown(model) and not Bystanders.isStaggered(model)) then
					m.bonkedBy = by
					Bystanders.bonk(model, from, by, ...)
					return false
				end
			end
		end
		return rawKill(model, from, by, ...)
	end
	Players.PlayerRemoving:Connect(function(p)
		if block then
			block.hostile[p] = nil
		end
	end)
	local acc = 0
	local look = false
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 or #members == 0 then
			return
		end
		acc = 0
		look = not look
		local t = os.clock()
		for _, m in members do
			local ok, err = pcall(tick, m, t, look)
			if not ok then
				warn("[Career/Gang]", err)
			end
		end
	end)
end

return Gang
