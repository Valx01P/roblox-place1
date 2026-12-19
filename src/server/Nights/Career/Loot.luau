-- ModuleScript → Server.Nights.Career.Loot
-- What there is to steal (docs/CAREER.md, part C): the catalogue, the models, where they go.
--
--   • A loot item is a Model tagged "CareerLoot" + "CareerHoldable", attributes LootId, Value
--     (dollars) and Size ("S" | "M" | "L"), Name = what it is. Its PrimaryPart "Handle" carries the
--     E prompt; the rest is welded to it, massless and non-colliding. At rest it's anchored;
--     Handling unanchors it while someone holds it or it flies.
--   • E "Take" (on a heist) puts it in your bag (Storage). Size L won't go in a bag: E picks it up
--     to carry instead. At the base camp every E is "Carry" (into the sell crate, one by one).
--   • Dropped gear (Storage.dropGear: an entry with `gear`) is a model like these, but its look is
--     Storage.gearModel's, Value 0, attributes GearId / GearKind / OwnerUserId, tag "CareerGear";
--     its E is "Pick up" (Storage.pickUpGear), and entryOf keeps those fields.
--   • Size L is heavy: two hands (Handling's CarryingHeavy), worth about twice a good M. On a job
--     it takes the Heavy lifting upgrade (CareerHeavy) or the nitrogen to lift (Handling.canLift);
--     at base anyone carries it.
--   • Models are small part builds (a TV is a body, glass, a neck and a foot), or the sanitized
--     Creator Store model when ServerStorage.CreatorStore has one (the globe, the teddy...).
--     Those are the old looks. A kind with a new look (Career/LootLooks: a generated mesh or a
--     better build, docs/LOOT-MODELS.md) wears that instead, while Shared.CareerLooks says so:
--     its switch off, or the kind listed there, and it's the old look again.
--   • spawnHeist(out) fills Neighborhood's room spots (a weighted pick by the room's name, so
--     the kitchen has the microwave), and puts the throwable rocks down at out.Rocks. Then the
--     field's (out.Field, Neighborhood/Field's FIELD_LOOT: a place as a house is, kind "Farm").
--   • Phase 2: 60-odd kinds. Each belongs to some kinds of building (`places`: the tech shop's
--     electronics, the mansion's gold, the hood's cheap stuff, the party's speakers; plain
--     household things by default) and turns up elsewhere only rarely. A value is its base ×
--     house.tier (Hood 0.5 ... Mansion 5) with some spread. Rooms named "vault" or "evidence",
--     and safes (Tools), get the premium kinds (`premium` = which of those slots they fill).
--
-- Loot.init(Game, out, ctx) (Career's init hook, once at build) also starts Storage and Handling,
-- and Tools and Grenades too when Career's init didn't (each only once).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Haul = require(ReplicatedStorage.Shared.CareerHaul) -- (2026-12-16: the bag at base camp)
local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Storage = require(script.Parent.Storage)
local Handling = require(script.Parent.Handling)
local LootLooks = require(script.Parent.LootLooks)
local Places = require(script.Parent.LootPlaces)

local Loot = {}

local TAG = "CareerLoot"
local HOLD_TAG = "CareerHoldable"
local ROCK_TAG = "CareerRock"
local FILL = 0.8 -- chance a room's loot spot has something on it
local ANY_ROOM = 0.2 -- weight share of an item in a room it doesn't belong to
local OFF_PLACE = 0.03 -- weight share of an item in a kind of building it doesn't belong to
-- Loot value × this by the building (house.tier wins when the map sets it).
local TIER = {
	Hood = 0.5,
	Home = 1,
	Apartment = 1,
	Party = 1.2,
	Rich = 2,
	TechShop = 2.5,
	GasStation = 0.4, -- (the lead: "probably would have pretty bad loot there")
	Hotel = 2, -- (Neighborhood/Hotel: a rich house's worth, room by room)
	Motel = 1, -- (Neighborhood/Motel: travellers' pockets, room by room, at a Home's tier)
	TruckStop = 0.4, -- (Neighborhood/TruckStop: the gas station's, with two tills and more shelves)
	BurgerPlace = 0.4, -- (Neighborhood/BurgerPlace, 2026-12-18: its registers and a little stock, as the gas station's)
	Dealership = 2.5, -- (Neighborhood/Dealership, 2026-12-18: about a shop's worth, as the tech shop's)
	Boutique = 3,
	JewelryStore = 4,
	Bank = 4, -- (Neighborhood/Bank: its drawers, and far more in its vault)
	Police = 3,
	Abandoned = 4,
	Mansion = 5,
	-- (The field by the lay-by, Neighborhood/Field's FIELD_LOOT: farm things are cheap, so at × 2
	-- its eleven spots come to about what an ordinary home holds.)
	Farm = 2,
}
-- What a plain home has (a kind with no `places` of its own).
local HOUSEHOLD = { "Home", "Hood", "Rich", "Party", "Apartment", "Mansion" }
-- A shop's rooms (the tech shop's electronics go on its floor, its shelves, its stock room).
local SHOP_ROOMS = { "shop", "show", "display", "stock", "store", "storage", "floor", "counter", "sales", "back" }
-- An amount as players read it: $1,000.
local function money(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-$" else "$") .. out
end

local Game: any = nil
local root: Instance? = nil
local rng = Random.new()
local gs = Net.gameState()
local K: any = nil -- shared with Storage and Handling: { Game, root, Loot, Storage, Handling }

-- Catalogue ---------------------------------------------------------------------------------------

type Spec = { s: Vector3, p: Vector3, c: Color3, m: Enum.Material, o: { [string]: any }? }
export type Kind = {
	id: string,
	name: string,
	value: number,
	size: string,
	weight: number,
	rooms: { string },
	store: string?, -- ServerStorage.CreatorStore.<store>, when it's there
	parts: { Spec }, -- the build (or the fallback); the first is the Handle
	places: { string }?, -- the kinds of building it's at home in (nil: HOUSEHOLD)
	premium: { string }?, -- the premium slots it fills: "vault", "evidence", "safe"
	onlyPremium: boolean?, -- never in an ordinary room
	boost: { [string]: number }?, -- × its weight in these kinds of building
	flat: boolean?, -- its value isn't × the building's tier (a card's face value: Career/Hacker)
}

local V = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local WOOD = Enum.Material.Wood
local GLASS = Enum.Material.Glass
local FABRIC = Enum.Material.Fabric

local GOLD = rgb(206, 170, 88)
local BRONZE = rgb(140, 96, 52)
local TARNISH = rgb(168, 166, 156)
local CARDBOARD = Enum.Material.Cardboard
local NEON = Enum.Material.Neon
local BRASS = rgb(184, 150, 84)
local SILVER = rgb(205, 205, 210)
local DARK = rgb(46, 46, 52)
local SCREEN = rgb(30, 34, 44)

-- A box: size, centre (the item's base centre is the origin, front -Z), colour, material, extras
-- (sh = "Cyl" | "Ball", r = degrees, t = transparency, rf = reflectance).
local function b(
	sx: number,
	sy: number,
	sz: number,
	px: number,
	py: number,
	pz: number,
	c: Color3,
	m: Enum.Material?,
	o: { [string]: any }?
): Spec
	return { s = V(sx, sy, sz), p = V(px, py, pz), c = c, m = m or SMOOTH, o = o }
end

-- An upright cylinder (height h, diameter d) centred at (px, py, pz).
local function cyl(
	h: number,
	d: number,
	px: number,
	py: number,
	pz: number,
	c: Color3,
	m: Enum.Material?,
	o: { [string]: any }?
): Spec
	local extra = { sh = "Cyl", r = V(0, 0, 90) }
	for k, v in o or {} do
		extra[k] = v
	end
	return b(h, d, d, px, py, pz, c, m, extra)
end

-- A cylinder lying along Z (a lens, a dial), length l, diameter d.
local function zcyl(
	l: number,
	d: number,
	px: number,
	py: number,
	pz: number,
	c: Color3,
	m: Enum.Material?,
	o: { [string]: any }?
): Spec
	local extra = { sh = "Cyl", r = V(0, 90, 0) }
	for k, v in o or {} do
		extra[k] = v
	end
	return b(l, d, d, px, py, pz, c, m, extra)
end

local function ball(
	d: number,
	px: number,
	py: number,
	pz: number,
	c: Color3,
	m: Enum.Material?,
	o: { [string]: any }?
): Spec
	local extra = { sh = "Ball" }
	for k, v in o or {} do
		extra[k] = v
	end
	return b(d, d, d, px, py, pz, c, m, extra)
end

local PEARL = rgb(236, 230, 214)
local NYLON = rgb(36, 40, 38) -- (the duffel)
local STRAP = rgb(22, 22, 24)
local PORCELAIN = rgb(236, 234, 226) -- (the Ming vase)
local COBALT = rgb(38, 62, 132)
-- A bank card lying face up, a little larger than life (so it reads on a dresser): the tier's
-- colour, the chip, a band across the top, the embossed number and name, a hologram. No name or
-- mark of any real bank or card network. (Career/Hacker: the Hacking perk runs them.)
local function card(face: Color3, band: Color3, digits: Color3, sheen: number): { Spec }
	return {
		b(0.66, 0.05, 0.42, 0, 0.025, 0, face, SMOOTH, { rf = sheen }),
		b(0.66, 0.01, 0.07, 0, 0.055, -0.15, band),
		b(0.11, 0.012, 0.085, -0.2, 0.056, -0.02, rgb(214, 182, 100), METAL, { rf = 0.3 }),
		b(0.11, 0.004, 0.012, -0.2, 0.064, -0.02, rgb(160, 130, 66), METAL),
		b(0.44, 0.01, 0.028, -0.02, 0.055, 0.075, digits),
		b(0.24, 0.01, 0.02, -0.11, 0.055, 0.14, digits),
		b(0.08, 0.01, 0.06, 0.22, 0.055, 0.1, rgb(204, 212, 230), Enum.Material.Foil, { rf = 0.45 }),
	}
end
local CATALOGUE: { Kind } = {
	-- Small: into the bag -------------------------------------------------------------------------
	{
		id = "Cash",
		name = "Cash",
		value = 40,
		size = "S",
		weight = 10,
		rooms = { "bed", "office", "study", "kitchen", "den" },
		parts = {
			b(0.95, 0.26, 0.46, 0, 0.13, 0, rgb(118, 140, 98)),
			b(0.22, 0.28, 0.48, 0, 0.13, 0, rgb(200, 176, 124)),
			b(0.95, 0.22, 0.46, 0.06, 0.37, 0.03, rgb(108, 130, 90), nil, { r = V(0, 9, 0) }),
			b(0.22, 0.24, 0.48, 0.06, 0.37, 0.03, rgb(200, 176, 124), nil, { r = V(0, 9, 0) }),
		},
	},
	{
		id = "Wallet",
		name = "Wallet",
		value = 25,
		size = "S",
		weight = 9,
		rooms = { "bed", "living", "hall", "kitchen", "den" },
		parts = {
			b(0.72, 0.14, 0.5, 0, 0.07, 0, rgb(86, 56, 38), FABRIC),
			b(0.6, 0.03, 0.4, 0.02, 0.155, 0, rgb(70, 46, 32), FABRIC),
			b(0.3, 0.03, 0.22, -0.14, 0.17, 0.1, rgb(200, 182, 120)),
		},
	},
	{
		id = "Phone",
		name = "Phone",
		value = 60,
		size = "S",
		weight = 8,
		rooms = { "bed", "living", "kitchen", "office", "den" },
		parts = {
			b(0.38, 0.05, 0.78, 0, 0.025, 0, DARK),
			b(0.34, 0.01, 0.7, 0, 0.055, 0, SCREEN, GLASS, { rf = 0.25 }),
			b(0.12, 0.012, 0.02, 0, 0.062, -0.33, rgb(80, 80, 86)),
		},
	},
	{
		id = "Watch",
		name = "Gold watch",
		value = 90,
		size = "S",
		weight = 5,
		rooms = { "bed", "bath" },
		parts = {
			b(0.55, 0.18, 0.45, 0, 0.09, 0, rgb(64, 44, 76), FABRIC),
			b(0.12, 0.05, 0.5, 0, 0.2, 0, rgb(96, 64, 42), FABRIC),
			cyl(0.06, 0.34, 0, 0.23, 0, GOLD, METAL),
			cyl(0.02, 0.27, 0, 0.27, 0, rgb(232, 228, 214), GLASS),
		},
	},
	{
		id = "JewelryBox",
		name = "Jewelry box",
		value = 150,
		size = "S",
		weight = 4,
		rooms = { "bed" },
		parts = {
			b(0.9, 0.45, 0.6, 0, 0.225, 0, rgb(98, 60, 40), WOOD),
			b(0.9, 0.06, 0.6, 0, 0.73, 0.4, rgb(106, 66, 46), WOOD, { r = V(110, 0, 0) }),
			b(0.8, 0.04, 0.5, 0, 0.44, 0, rgb(124, 34, 44), FABRIC),
			b(0.5, 0.05, 0.05, 0, 0.47, -0.06, GOLD, METAL),
			ball(0.12, 0.17, 0.5, 0.08, PEARL, SMOOTH, { rf = 0.1 }),
			b(0.12, 0.1, 0.03, 0, 0.36, -0.31, GOLD, METAL),
		},
	},
	{
		id = "Pearls",
		name = "Pearl necklace",
		value = 120,
		size = "S",
		weight = 3,
		rooms = { "bed", "bath" },
		parts = {
			b(0.8, 0.08, 0.6, 0, 0.04, 0, rgb(44, 44, 74), FABRIC),
			ball(0.11, -0.25, 0.13, 0.05, PEARL),
			ball(0.11, -0.24, 0.13, -0.1, PEARL),
			ball(0.11, -0.14, 0.13, -0.18, PEARL),
			ball(0.11, 0, 0.13, -0.21, PEARL),
			ball(0.11, 0.14, 0.13, -0.18, PEARL),
			ball(0.11, 0.24, 0.13, -0.1, PEARL),
			ball(0.11, 0.25, 0.13, 0.05, PEARL),
		},
	},
	{
		id = "Camera",
		name = "Camera",
		value = 70,
		size = "S",
		weight = 5,
		rooms = { "office", "study", "living", "bed" },
		parts = {
			b(0.75, 0.45, 0.32, 0, 0.225, 0, DARK),
			zcyl(0.3, 0.32, 0.08, 0.22, -0.3, rgb(40, 40, 46), METAL),
			zcyl(0.02, 0.24, 0.08, 0.22, -0.455, rgb(60, 80, 110), GLASS, { rf = 0.3 }),
			b(0.3, 0.1, 0.22, -0.15, 0.5, 0, rgb(60, 60, 66)),
			b(0.16, 0.4, 0.36, -0.3, 0.22, -0.01, rgb(74, 64, 58), FABRIC),
		},
	},
	{
		id = "Tablet",
		name = "Tablet",
		value = 80,
		size = "S",
		weight = 6,
		rooms = { "living", "bed", "office", "kid" },
		parts = {
			b(0.75, 0.04, 1.0, 0, 0.02, 0, rgb(180, 182, 188), METAL),
			b(0.68, 0.01, 0.92, 0, 0.045, 0, SCREEN, GLASS, { rf = 0.2 }),
		},
	},
	{
		id = "Headphones",
		name = "Headphones",
		value = 45,
		size = "S",
		weight = 6,
		rooms = { "bed", "office", "kid", "den" },
		parts = {
			b(0.7, 0.1, 0.14, 0, 0.05, 0.26, rgb(44, 44, 50)),
			cyl(0.16, 0.42, -0.25, 0.08, 0, rgb(52, 52, 58)),
			cyl(0.16, 0.42, 0.25, 0.08, 0, rgb(52, 52, 58)),
			cyl(0.04, 0.34, -0.25, 0.18, 0, rgb(70, 64, 60), FABRIC),
			cyl(0.04, 0.34, 0.25, 0.18, 0, rgb(70, 64, 60), FABRIC),
		},
	},
	{
		id = "Perfume",
		name = "Perfume",
		value = 25,
		size = "S",
		weight = 5,
		rooms = { "bath", "bed" },
		parts = {
			b(0.32, 0.42, 0.18, 0, 0.21, 0, rgb(210, 180, 200), GLASS, { t = 0.35 }),
			b(0.26, 0.3, 0.12, 0, 0.17, 0, rgb(220, 150, 180), SMOOTH, { t = 0.2 }),
			cyl(0.14, 0.14, 0, 0.49, 0, GOLD, METAL),
		},
	},
	{
		id = "MokaPot",
		name = "Espresso pot",
		value = 30,
		size = "S",
		weight = 6,
		rooms = { "kitchen", "dining", "cellar", "basement" },
		parts = {
			cyl(0.4, 0.34, 0, 0.2, 0, rgb(178, 180, 184), METAL),
			cyl(0.06, 0.24, 0, 0.43, 0, rgb(150, 152, 156), METAL),
			cyl(0.4, 0.32, 0, 0.66, 0, rgb(178, 180, 184), METAL),
			cyl(0.05, 0.3, 0, 0.885, 0, rgb(160, 162, 166), METAL),
			ball(0.09, 0, 0.94, 0, rgb(24, 24, 26), SMOOTH),
			b(0.06, 0.34, 0.07, 0.22, 0.66, 0, rgb(24, 24, 26), SMOOTH),
			b(0.1, 0.06, 0.07, -0.19, 0.82, 0, rgb(160, 162, 166), METAL),
		},
	},
	{
		id = "CoinJar",
		name = "Coin jar",
		value = 35,
		size = "S",
		weight = 5,
		rooms = { "kitchen", "bed", "office", "kid" },
		parts = {
			cyl(0.7, 0.55, 0, 0.35, 0, rgb(200, 215, 220), GLASS, { t = 0.55 }),
			cyl(0.42, 0.48, 0, 0.22, 0, rgb(176, 150, 90), METAL),
			cyl(0.08, 0.5, 0, 0.74, 0, rgb(150, 150, 156), METAL),
		},
	},
	{
		id = "Drill",
		name = "Power drill",
		value = 65,
		size = "S",
		weight = 5,
		rooms = { "garage", "shed", "basement" },
		parts = {
			b(0.4, 0.22, 0.45, 0, 0.11, 0.05, DARK),
			b(0.2, 0.5, 0.24, 0, 0.47, 0.1, rgb(214, 156, 44)),
			b(0.26, 0.3, 0.7, 0, 0.84, -0.05, rgb(214, 156, 44)),
			zcyl(0.16, 0.14, 0, 0.84, -0.48, SILVER, METAL),
			zcyl(0.3, 0.04, 0, 0.84, -0.7, SILVER, METAL),
		},
	},
	{
		id = "Toaster",
		name = "Toaster",
		value = 20,
		size = "S",
		weight = 5,
		rooms = { "kitchen" },
		parts = {
			b(0.9, 0.6, 0.5, 0, 0.3, 0, rgb(200, 200, 206), METAL, { rf = 0.3 }),
			b(0.6, 0.02, 0.08, 0, 0.605, 0.1, DARK),
			b(0.6, 0.02, 0.08, 0, 0.605, -0.1, DARK),
			b(0.06, 0.12, 0.12, 0.47, 0.4, 0, DARK),
		},
	},
	{
		id = "Globe",
		name = "Desk globe",
		value = 20,
		size = "S",
		weight = 3,
		rooms = { "office", "study", "kid" },
		store = "Globe",
		parts = {
			ball(0.8, 0, 0.95, 0, rgb(70, 110, 150)),
			cyl(0.1, 0.5, 0, 0.05, 0, rgb(110, 76, 46), WOOD),
			cyl(0.5, 0.06, 0, 0.3, 0, BRASS, METAL),
		},
	},
	{
		id = "Teddy",
		name = "Teddy bear",
		value = 8,
		size = "S",
		weight = 4,
		rooms = { "kid", "nursery", "bed" },
		store = "TeddyBear",
		parts = {
			ball(0.7, 0, 0.35, 0, rgb(150, 106, 62), FABRIC),
			ball(0.5, 0, 0.9, 0, rgb(150, 106, 62), FABRIC),
			ball(0.18, -0.18, 1.12, 0, rgb(130, 90, 52), FABRIC),
			ball(0.18, 0.18, 1.12, 0, rgb(130, 90, 52), FABRIC),
		},
	},
	{
		id = "Basketball",
		name = "Basketball",
		value = 12,
		size = "S",
		weight = 3,
		rooms = { "garage", "kid" },
		store = "Basketball",
		parts = { ball(0.8, 0, 0.4, 0, rgb(200, 104, 44)) },
	},
	{
		id = "Extinguisher",
		name = "Fire extinguisher",
		value = 10,
		size = "S",
		weight = 2,
		rooms = { "kitchen", "garage" },
		store = "FireExtinguisher",
		parts = {
			cyl(1.3, 0.45, 0, 0.65, 0, rgb(170, 40, 36), METAL),
			b(0.2, 0.25, 0.2, 0, 1.42, 0, SILVER, METAL),
			b(0.06, 0.6, 0.06, 0.25, 1.0, 0, DARK),
		},
	},

	-- Medium: still a bag slot ------------------------------------------------------------------------
	{
		id = "Silverware",
		name = "Silverware case",
		value = 55,
		size = "M",
		weight = 5,
		rooms = { "kitchen", "dining" },
		parts = {
			b(1.6, 0.3, 0.9, 0, 0.15, 0, rgb(92, 58, 40), WOOD),
			b(1.6, 0.08, 0.9, 0, 0.72, 0.6, rgb(100, 64, 44), WOOD, { r = V(110, 0, 0) }),
			b(1.5, 0.03, 0.8, 0, 0.3, 0, rgb(112, 32, 38), FABRIC),
			b(0.08, 0.04, 0.7, -0.45, 0.33, 0, SILVER, METAL),
			b(0.08, 0.04, 0.7, -0.25, 0.33, 0, SILVER, METAL),
			b(0.08, 0.04, 0.7, 0.25, 0.33, 0, SILVER, METAL),
			b(0.08, 0.04, 0.7, 0.45, 0.33, 0, SILVER, METAL),
		},
	},
	{
		id = "Laptop",
		name = "Laptop",
		value = 120,
		size = "M",
		weight = 6,
		rooms = { "office", "study", "bed", "living", "den" },
		parts = {
			b(1.3, 0.08, 0.9, 0, 0.04, 0, rgb(150, 152, 158), METAL),
			b(1.1, 0.01, 0.45, 0, 0.085, 0.1, rgb(62, 62, 68)),
			b(1.3, 0.9, 0.05, 0, 0.515, 0.43, rgb(150, 152, 158), METAL, { r = V(15, 0, 0) }),
			b(1.2, 0.8, 0.01, 0, 0.515, 0.4, SCREEN, GLASS, { r = V(15, 0, 0), rf = 0.2 }),
		},
	},
	{
		id = "Console",
		name = "Game console",
		value = 110,
		size = "M",
		weight = 5,
		rooms = { "living", "bed", "kid", "den" },
		parts = {
			b(1.2, 0.3, 0.9, 0, 0.15, 0, rgb(42, 42, 48)),
			b(1.2, 0.02, 0.15, 0, 0.31, -0.2, rgb(72, 72, 80)),
			b(0.05, 0.03, 0.05, 0.5, 0.31, -0.42, rgb(120, 170, 255), Enum.Material.Neon),
			b(0.55, 0.12, 0.32, 0.1, 0.36, 0.15, rgb(54, 54, 60), nil, { r = V(0, 20, 0) }),
		},
	},
	{
		id = "Toolbox",
		name = "Toolbox",
		value = 50,
		size = "M",
		weight = 6,
		rooms = { "garage", "shed", "basement" },
		parts = {
			b(1.5, 0.6, 0.7, 0, 0.3, 0, rgb(170, 42, 38), METAL),
			b(1.52, 0.1, 0.72, 0, 0.65, 0, rgb(150, 36, 32), METAL),
			b(0.7, 0.08, 0.08, 0, 0.85, 0, DARK, METAL),
			b(0.06, 0.16, 0.06, -0.32, 0.76, 0, DARK, METAL),
			b(0.06, 0.16, 0.06, 0.32, 0.76, 0, DARK, METAL),
			b(0.12, 0.12, 0.04, -0.45, 0.56, -0.37, SILVER, METAL),
			b(0.12, 0.12, 0.04, 0.45, 0.56, -0.37, SILVER, METAL),
		},
	},
	{
		id = "Speaker",
		name = "Speaker",
		value = 55,
		size = "M",
		weight = 5,
		rooms = { "living", "bed", "den" },
		parts = {
			b(0.8, 1.3, 0.7, 0, 0.65, 0, rgb(56, 46, 40), WOOD),
			b(0.72, 1.2, 0.02, 0, 0.65, -0.36, rgb(42, 42, 44), FABRIC),
			zcyl(0.03, 0.5, 0, 0.45, -0.375, rgb(34, 34, 36)),
			zcyl(0.03, 0.2, 0, 1.0, -0.375, rgb(34, 34, 36)),
		},
	},
	{
		id = "RecordPlayer",
		name = "Record player",
		value = 95,
		size = "M",
		weight = 3,
		rooms = { "living", "dining", "den" },
		parts = {
			b(1.4, 0.35, 1.1, 0, 0.175, 0, rgb(112, 72, 46), WOOD),
			cyl(0.04, 0.9, -0.15, 0.37, 0, rgb(44, 44, 46)),
			cyl(0.02, 0.85, -0.15, 0.4, 0, rgb(34, 34, 36)),
			cyl(0.022, 0.25, -0.15, 0.405, 0, rgb(170, 44, 44)),
			b(0.05, 0.05, 0.7, 0.5, 0.42, 0.05, SILVER, METAL, { r = V(0, 20, 0) }),
			b(1.4, 0.9, 0.03, 0, 0.8, 0.56, rgb(80, 70, 60), GLASS, { t = 0.6 }),
		},
	},
	{
		id = "Microwave",
		name = "Microwave",
		value = 45,
		size = "M",
		weight = 5,
		rooms = { "kitchen" },
		parts = {
			b(1.6, 0.95, 1.1, 0, 0.475, 0, rgb(220, 220, 224)),
			b(1.0, 0.6, 0.02, -0.2, 0.5, -0.56, rgb(34, 34, 38), GLASS, { rf = 0.2 }),
			b(0.36, 0.8, 0.02, 0.55, 0.5, -0.56, rgb(62, 62, 68)),
			b(0.05, 0.6, 0.06, 0.32, 0.5, -0.6, SILVER, METAL),
		},
	},
	{
		id = "Lamp",
		name = "Brass lamp",
		value = 30,
		size = "M",
		weight = 5,
		rooms = { "office", "study", "living", "bed" },
		parts = {
			cyl(0.12, 0.6, 0, 0.06, 0, BRASS, METAL),
			cyl(1.0, 0.08, 0, 0.62, 0, BRASS, METAL),
			cyl(0.5, 0.65, 0, 1.3, 0, rgb(222, 208, 172), FABRIC),
		},
	},
	{
		id = "Vase",
		name = "Antique vase",
		value = 140,
		size = "M",
		weight = 2,
		rooms = { "living", "dining", "hall" },
		parts = {
			ball(0.9, 0, 0.6, 0, rgb(64, 94, 144), SMOOTH, { rf = 0.1 }),
			cyl(0.15, 0.5, 0, 0.075, 0, rgb(64, 94, 144)),
			cyl(0.5, 0.4, 0, 1.15, 0, rgb(64, 94, 144)),
			cyl(0.08, 0.55, 0, 1.42, 0, rgb(64, 94, 144)),
			cyl(0.08, 0.92, 0, 0.6, 0, rgb(204, 172, 92), METAL),
		},
	},
	{
		id = "OldBooks",
		name = "Old books",
		value = 15,
		size = "M",
		weight = 4,
		rooms = { "study", "office", "living", "den" },
		store = "OldBooks",
		parts = {
			b(1.0, 0.25, 0.75, 0, 0.125, 0, rgb(112, 42, 38), FABRIC),
			b(0.95, 0.22, 0.7, 0.05, 0.36, 0, rgb(44, 72, 62), FABRIC, { r = V(0, 8, 0) }),
			b(0.9, 0.2, 0.68, -0.03, 0.57, 0, rgb(124, 102, 62), FABRIC, { r = V(0, -6, 0) }),
		},
	},
	{
		id = "Cooler",
		name = "Cooler",
		value = 18,
		size = "M",
		weight = 2,
		rooms = { "garage", "shed" },
		store = "Cooler",
		parts = {
			b(2.0, 1.1, 1.1, 0, 0.55, 0, rgb(44, 92, 150)),
			b(2.04, 0.18, 1.14, 0, 1.19, 0, rgb(228, 228, 228)),
			b(0.1, 0.12, 0.6, -1.05, 0.85, 0, rgb(228, 228, 228)),
			b(0.1, 0.12, 0.6, 1.05, 0.85, 0, rgb(228, 228, 228)),
		},
	},

	-- Large: too big for a bag. Carry it -----------------------------------------------------------
	{
		id = "TV",
		name = "Flat-screen TV",
		value = 260,
		size = "L",
		weight = 5,
		rooms = { "living", "bed", "den" },
		parts = {
			b(3.2, 1.9, 0.18, 0, 1.25, 0, rgb(38, 38, 42)),
			b(3.05, 1.75, 0.02, 0, 1.25, -0.1, rgb(26, 30, 38), GLASS, { rf = 0.25 }),
			b(0.3, 0.25, 0.12, 0, 0.2, 0.02, rgb(46, 46, 50)),
			b(1.2, 0.06, 0.5, 0, 0.03, 0, rgb(46, 46, 50)),
		},
	},
	{
		id = "Painting",
		name = "Oil painting",
		value = 240,
		size = "L",
		weight = 4,
		rooms = { "living", "hall", "dining", "study" },
		parts = {
			b(2.4, 1.7, 0.05, 0, 1.0, 0, rgb(120, 98, 72)),
			b(2.4, 0.9, 0.01, 0, 1.4, -0.03, rgb(92, 112, 140)),
			b(2.4, 0.8, 0.01, 0, 0.55, -0.03, rgb(108, 118, 70)),
			cyl(0.01, 0.3, 0.6, 1.5, -0.04, rgb(222, 196, 120), nil, { r = V(90, 0, 0) }),
			b(2.7, 0.16, 0.14, 0, 1.925, 0, rgb(172, 132, 62), WOOD),
			b(2.7, 0.16, 0.14, 0, 0.075, 0, rgb(172, 132, 62), WOOD),
			b(0.15, 2.0, 0.14, -1.275, 1.0, 0, rgb(172, 132, 62), WOOD),
			b(0.15, 2.0, 0.14, 1.275, 1.0, 0, rgb(172, 132, 62), WOOD),
		},
	},
	{
		id = "Guitar",
		name = "Acoustic guitar",
		value = 200,
		size = "L",
		weight = 3,
		rooms = { "bed", "living", "den" },
		parts = {
			cyl(0.3, 1.2, 0, 0.15, 0.3, rgb(152, 82, 40), WOOD),
			cyl(0.3, 0.95, 0, 0.15, -0.35, rgb(152, 82, 40), WOOD),
			cyl(0.02, 0.32, 0, 0.31, -0.05, rgb(34, 26, 22)),
			b(0.22, 0.12, 1.6, 0, 0.2, -1.55, rgb(92, 62, 42), WOOD),
			b(0.32, 0.1, 0.4, 0, 0.2, -2.5, rgb(62, 42, 32), WOOD),
			b(0.4, 0.04, 0.08, 0, 0.31, 0.45, rgb(44, 32, 26)),
			b(0.12, 0.01, 2.6, 0, 0.315, -0.9, SILVER, METAL),
		},
	},
	{
		id = "Mirror",
		name = "Gold mirror",
		value = 280,
		size = "L",
		weight = 2,
		rooms = { "hall", "bed", "living" },
		parts = {
			b(1.6, 2.4, 0.05, 0, 1.4, 0, rgb(200, 210, 216), GLASS, { rf = 0.6 }),
			b(1.9, 0.15, 0.12, 0, 2.675, 0, GOLD, METAL),
			b(1.9, 0.15, 0.12, 0, 0.125, 0, GOLD, METAL),
			b(0.15, 2.7, 0.12, -0.875, 1.4, 0, GOLD, METAL),
			b(0.15, 2.7, 0.12, 0.875, 1.4, 0, GOLD, METAL),
			b(0.5, 0.25, 0.12, 0, 2.85, 0, GOLD, METAL),
		},
	},
	{
		id = "RockingHorse",
		name = "Rocking horse",
		value = 150,
		size = "L",
		weight = 2,
		rooms = { "kid", "nursery", "attic" },
		store = "RockingHorse",
		parts = {
			b(1.6, 0.7, 0.6, 0, 1.4, 0, rgb(152, 102, 62), WOOD),
			b(2.8, 0.12, 0.12, 0, 0.06, -0.45, rgb(110, 72, 44), WOOD),
			b(2.8, 0.12, 0.12, 0, 0.06, 0.45, rgb(110, 72, 44), WOOD),
			b(0.15, 0.95, 0.15, -0.6, 0.6, -0.3, rgb(140, 92, 56), WOOD),
			b(0.15, 0.95, 0.15, -0.6, 0.6, 0.3, rgb(140, 92, 56), WOOD),
			b(0.15, 0.95, 0.15, 0.6, 0.6, -0.3, rgb(140, 92, 56), WOOD),
			b(0.15, 0.95, 0.15, 0.6, 0.6, 0.3, rgb(140, 92, 56), WOOD),
			b(0.4, 0.8, 0.4, -0.95, 1.95, 0, rgb(152, 102, 62), WOOD, { r = V(0, 0, -20) }),
		},
	},
	{
		id = "Safe",
		name = "Small safe",
		value = 340,
		size = "L",
		weight = 1,
		rooms = { "office", "bed", "garage", "basement", "study" },
		parts = {
			b(1.6, 1.8, 1.5, 0, 0.9, 0, rgb(58, 62, 66), METAL),
			b(1.4, 1.6, 0.06, 0, 0.9, -0.77, rgb(68, 72, 76), METAL),
			zcyl(0.06, 0.4, 0.25, 1.1, -0.82, rgb(182, 182, 186), METAL),
			b(0.08, 0.4, 0.06, -0.3, 0.9, -0.83, rgb(182, 182, 186), METAL),
			b(0.08, 0.25, 0.08, 0.72, 1.4, -0.78, DARK, METAL),
			b(0.08, 0.25, 0.08, 0.72, 0.4, -0.78, DARK, METAL),
		},
	},

	-- Phase 2: electronics (the tech shop; a few in homes) ---------------------------------------
	{
		id = "GamingPC",
		name = "Gaming PC",
		value = 300,
		size = "L",
		weight = 4,
		rooms = { "bed", "den", "office", "kid" },
		places = { "TechShop", "Home", "Rich", "Apartment", "Mansion" },
		parts = {
			b(0.95, 2.0, 2.0, 0, 1.0, 0, rgb(28, 28, 32), METAL),
			b(0.02, 1.8, 1.8, 0.48, 1.0, 0, rgb(40, 48, 60), GLASS, { t = 0.4, rf = 0.2 }),
			b(0.03, 0.04, 1.7, 0.47, 1.85, 0, rgb(120, 90, 230), NEON),
			zcyl(0.04, 0.55, 0, 1.4, -1.01, rgb(50, 50, 56)),
			zcyl(0.04, 0.55, 0, 0.7, -1.01, rgb(50, 50, 56)),
		},
	},
	{
		id = "Drone",
		name = "Camera drone",
		value = 130,
		size = "M",
		weight = 4,
		rooms = { "garage", "office", "kid", "den" },
		places = { "TechShop", "Home", "Rich", "Mansion" },
		parts = {
			b(0.7, 0.25, 0.7, 0, 0.25, 0, rgb(222, 222, 226)),
			b(1.6, 0.06, 0.08, 0, 0.3, 0, rgb(60, 60, 66), nil, { r = V(0, 45, 0) }),
			b(1.6, 0.06, 0.08, 0, 0.3, 0, rgb(60, 60, 66), nil, { r = V(0, -45, 0) }),
			cyl(0.02, 0.6, 0.56, 0.36, 0.56, rgb(70, 70, 76)),
			cyl(0.02, 0.6, -0.56, 0.36, 0.56, rgb(70, 70, 76)),
			cyl(0.02, 0.6, 0.56, 0.36, -0.56, rgb(70, 70, 76)),
			cyl(0.02, 0.6, -0.56, 0.36, -0.56, rgb(70, 70, 76)),
			ball(0.18, 0, 0.12, -0.3, DARK, GLASS, { rf = 0.3 }),
		},
	},
	{
		id = "Smartwatch",
		name = "Smartwatch",
		value = 90,
		size = "S",
		weight = 5,
		rooms = { "bed", "bath" },
		places = { "TechShop", "Home", "Rich", "Apartment", "Mansion", "Party" },
		parts = {
			b(0.18, 0.05, 0.7, 0, 0.025, 0, DARK, FABRIC),
			b(0.32, 0.1, 0.38, 0, 0.1, 0, rgb(30, 30, 34), METAL),
			b(0.28, 0.01, 0.33, 0, 0.155, 0, SCREEN, GLASS, { rf = 0.25 }),
		},
	},
	{
		id = "VRHeadset",
		name = "VR headset",
		value = 120,
		size = "M",
		weight = 3,
		rooms = { "bed", "den", "kid", "living" },
		places = { "TechShop", "Home", "Rich", "Apartment" },
		parts = {
			b(1.1, 0.55, 0.55, 0, 0.275, 0, rgb(236, 236, 240)),
			b(1.05, 0.5, 0.04, 0, 0.275, -0.29, DARK, GLASS, { rf = 0.2 }),
			b(1.2, 0.12, 0.9, 0, 0.32, 0.5, rgb(50, 50, 56), FABRIC),
		},
	},
	{
		id = "GraphicsCard",
		name = "Graphics card",
		value = 150,
		size = "S",
		weight = 3,
		rooms = { "office", "den" },
		places = { "TechShop" },
		parts = {
			b(1.4, 0.06, 0.55, 0, 0.03, 0, rgb(30, 80, 50)),
			b(1.35, 0.25, 0.5, 0, 0.18, 0, rgb(40, 40, 46), METAL),
			cyl(0.02, 0.38, -0.33, 0.31, 0, DARK),
			cyl(0.02, 0.38, 0.33, 0.31, 0, DARK),
			b(0.05, 0.5, 0.55, 0.72, 0.25, 0, SILVER, METAL),
		},
	},
	{
		id = "Earbuds",
		name = "Wireless earbuds",
		value = 55,
		size = "S",
		weight = 6,
		rooms = { "bed", "office", "living" },
		places = { "TechShop", "Home", "Apartment", "Party", "Rich" },
		parts = {
			b(0.4, 0.22, 0.3, 0, 0.11, 0, rgb(240, 240, 244)),
			b(0.41, 0.01, 0.31, 0, 0.16, 0, rgb(200, 200, 204)),
			b(0.03, 0.03, 0.01, 0, 0.12, -0.155, rgb(120, 255, 140), NEON),
		},
	},
	{
		id = "Monitor",
		name = "Monitor",
		value = 170,
		size = "L",
		weight = 4,
		rooms = { "office", "study", "den", "bed" },
		places = { "TechShop", "Home", "Rich", "Apartment", "Police" },
		parts = {
			b(2.6, 1.5, 0.12, 0, 1.25, 0, rgb(30, 30, 34)),
			b(2.5, 1.4, 0.02, 0, 1.25, -0.07, SCREEN, GLASS, { rf = 0.25 }),
			b(0.2, 0.6, 0.12, 0, 0.35, 0.12, rgb(60, 60, 66), METAL),
			b(0.9, 0.05, 0.6, 0, 0.025, 0.1, rgb(60, 60, 66), METAL),
		},
	},
	{
		id = "Projector",
		name = "Projector",
		value = 95,
		size = "M",
		weight = 3,
		rooms = { "living", "den", "office" },
		places = { "TechShop", "Home", "Rich", "Mansion" },
		parts = {
			b(1.1, 0.4, 0.9, 0, 0.2, 0, rgb(230, 230, 232)),
			zcyl(0.1, 0.3, 0.3, 0.22, -0.46, DARK, GLASS, { rf = 0.3 }),
			b(0.5, 0.01, 0.4, -0.2, 0.405, 0.1, rgb(180, 180, 184)),
		},
	},
	{
		id = "BoxedPhone",
		name = "New phone (boxed)",
		value = 120,
		size = "S",
		weight = 6,
		rooms = {},
		places = { "TechShop" },
		parts = {
			b(0.55, 0.15, 0.95, 0, 0.075, 0, rgb(244, 244, 246), CARDBOARD),
			b(0.35, 0.01, 0.7, 0, 0.155, 0, SCREEN),
		},
	},

	-- The mansion, the rich homes, vaults and safes --------------------------------------------------
	{
		id = "GoldBar",
		name = "Gold bar",
		value = 180,
		size = "S",
		weight = 4,
		rooms = { "vault", "office", "study" },
		places = { "Mansion", "Rich" },
		premium = { "vault", "safe" },
		parts = {
			b(0.9, 0.3, 0.42, 0, 0.15, 0, GOLD, METAL, { rf = 0.35 }),
			b(0.8, 0.02, 0.34, 0, 0.31, 0, rgb(222, 186, 96), METAL, { rf = 0.4 }),
		},
	},
	{
		id = "Diamonds",
		name = "Diamond necklace",
		value = 220,
		size = "S",
		weight = 3,
		rooms = { "bed", "vault" },
		places = { "Mansion", "Rich" },
		premium = { "vault", "safe" },
		parts = {
			b(0.9, 0.12, 0.7, 0, 0.06, 0, rgb(30, 30, 40), FABRIC),
			ball(0.09, -0.28, 0.16, 0.12, rgb(230, 240, 255), GLASS, { rf = 0.5 }),
			ball(0.09, -0.2, 0.16, -0.02, rgb(230, 240, 255), GLASS, { rf = 0.5 }),
			ball(0.09, 0.2, 0.16, -0.02, rgb(230, 240, 255), GLASS, { rf = 0.5 }),
			ball(0.09, 0.28, 0.16, 0.12, rgb(230, 240, 255), GLASS, { rf = 0.5 }),
			ball(0.2, 0, 0.18, -0.14, rgb(220, 235, 255), GLASS, { rf = 0.6 }),
		},
	},
	{
		id = "LuxWatch",
		name = "Luxury watch",
		value = 160,
		size = "S",
		weight = 3,
		rooms = { "bed", "vault", "study" },
		places = { "Mansion", "Rich" },
		premium = { "vault", "safe" },
		parts = {
			b(0.6, 0.3, 0.6, 0, 0.15, 0, rgb(30, 26, 24), WOOD),
			b(0.5, 0.05, 0.5, 0, 0.32, 0, rgb(220, 210, 190), FABRIC),
			cyl(0.06, 0.34, 0, 0.37, 0, SILVER, METAL, { rf = 0.3 }),
			cyl(0.02, 0.28, 0, 0.405, 0, rgb(230, 236, 240), GLASS),
		},
	},
	{
		id = "CashStack",
		name = "Cash stack",
		value = 120,
		size = "S",
		weight = 4,
		rooms = { "vault", "office", "study" },
		places = { "Mansion", "Rich" },
		premium = { "vault", "safe", "evidence" },
		parts = {
			b(0.95, 0.5, 0.46, 0, 0.25, 0, rgb(118, 140, 98)),
			b(0.22, 0.52, 0.48, 0, 0.25, 0, rgb(200, 176, 124)),
			b(0.95, 0.5, 0.46, 0.05, 0.75, 0.02, rgb(108, 130, 90), nil, { r = V(0, 7, 0) }),
			b(0.22, 0.52, 0.48, 0.05, 0.75, 0.02, rgb(200, 176, 124), nil, { r = V(0, 7, 0) }),
		},
	},
	{
		id = "Statue",
		name = "Bronze statue",
		value = 320,
		size = "L",
		weight = 2,
		rooms = { "hall", "living", "study", "vault" },
		places = { "Mansion", "Rich" },
		premium = { "vault" },
		parts = {
			b(0.9, 0.3, 0.9, 0, 0.15, 0, rgb(60, 56, 52), Enum.Material.Marble),
			b(0.45, 1.4, 0.35, 0, 1.0, 0, BRONZE, METAL),
			ball(0.38, 0, 1.9, 0, BRONZE, METAL),
			b(0.14, 0.8, 0.14, 0.3, 1.2, 0, BRONZE, METAL, { r = V(0, 0, -25) }),
			b(0.14, 0.8, 0.14, -0.3, 1.2, 0, BRONZE, METAL, { r = V(0, 0, 25) }),
		},
	},
	{
		id = "FineArt",
		name = "Fine art",
		value = 420,
		size = "L",
		weight = 2,
		rooms = { "hall", "living", "study", "vault", "dining" },
		places = { "Mansion" },
		premium = { "vault" },
		parts = {
			b(2.2, 2.6, 0.05, 0, 1.4, 0, rgb(60, 44, 34)),
			b(2.2, 1.4, 0.01, 0, 1.9, -0.03, rgb(40, 52, 60)),
			b(2.2, 1.2, 0.01, 0, 0.8, -0.03, rgb(92, 60, 40)),
			ball(0.6, 0, 1.6, -0.05, rgb(196, 160, 130), SMOOTH, { t = 0.1 }),
			b(2.6, 0.22, 0.2, 0, 2.8, 0, GOLD, METAL),
			b(2.6, 0.22, 0.2, 0, 0.11, 0, GOLD, METAL),
			b(0.22, 2.9, 0.2, -1.2, 1.45, 0, GOLD, METAL),
			b(0.22, 2.9, 0.2, 1.2, 1.45, 0, GOLD, METAL),
		},
	},
	{
		id = "CrystalBowl",
		name = "Crystal bowl",
		value = 70,
		size = "M",
		weight = 4,
		rooms = { "dining", "living", "study", "kitchen" },
		places = { "Mansion", "Rich" },
		parts = {
			cyl(0.08, 0.5, 0, 0.04, 0, rgb(188, 208, 218), GLASS, { t = 0.4, rf = 0.2 }),
			cyl(0.16, 0.18, 0, 0.16, 0, rgb(188, 208, 218), GLASS, { t = 0.35, rf = 0.2 }),
			cyl(0.4, 1.0, 0, 0.44, 0, rgb(188, 208, 218), GLASS, { t = 0.45, rf = 0.25 }),
			cyl(0.04, 1.04, 0, 0.66, 0, rgb(204, 222, 230), GLASS, { t = 0.3, rf = 0.3 }),
		},
	},
	{
		id = "Candelabra",
		name = "Silver candelabra",
		value = 80,
		size = "M",
		weight = 4,
		rooms = { "dining", "hall", "living" },
		places = { "Mansion", "Rich", "Abandoned" },
		parts = {
			cyl(0.1, 0.5, 0, 0.05, 0, SILVER, METAL),
			cyl(1.0, 0.08, 0, 0.6, 0, SILVER, METAL),
			b(1.0, 0.06, 0.06, 0, 1.1, 0, SILVER, METAL),
			cyl(0.35, 0.09, -0.45, 1.3, 0, rgb(240, 234, 220)),
			cyl(0.35, 0.09, 0.45, 1.3, 0, rgb(240, 234, 220)),
			cyl(0.35, 0.09, 0, 1.35, 0, rgb(240, 234, 220)),
		},
	},
	{
		-- (Heavy: the rich homes' and the mansion's; the small antique vase stays an M.)
		id = "RareVase",
		name = "Ming vase",
		value = 380,
		size = "L",
		weight = 1,
		rooms = { "hall", "living", "dining", "study", "parlor", "vault", "gallery" },
		places = { "Mansion", "Rich" },
		premium = { "vault" },
		parts = {
			cyl(1.2, 0.95, 0, 0.75, 0, PORCELAIN, SMOOTH, { rf = 0.08 }),
			ball(1.5, 0, 1.6, 0, PORCELAIN, SMOOTH, { rf = 0.08 }),
			ball(1.2, 0, 2.25, 0, PORCELAIN, SMOOTH, { rf = 0.08 }),
			cyl(0.35, 0.4, 0, 2.95, 0, PORCELAIN, SMOOTH, { rf = 0.08 }),
			cyl(0.07, 0.52, 0, 3.15, 0, COBALT),
			cyl(0.15, 1.0, 0, 0.075, 0, COBALT),
			cyl(0.09, 1.52, 0, 1.6, 0, COBALT),
			cyl(0.07, 0.98, 0, 1.0, 0, COBALT),
			cyl(0.05, 0.44, 0, 2.86, 0, COBALT),
			zcyl(0.02, 0.35, 0, 1.75, -0.735, COBALT),
			zcyl(0.02, 0.35, 0, 1.75, 0.735, COBALT),
			b(0.02, 0.35, 0.35, -0.735, 1.75, 0, COBALT, nil, { sh = "Cyl" }),
			b(0.02, 0.35, 0.35, 0.735, 1.75, 0, COBALT, nil, { sh = "Cyl" }),
		},
	},

	-- The police station's evidence room --------------------------------------------------------
	{
		-- (Heavy: both hands. The evidence room's, the mansion's vault, a rich home's study or the
		-- basement storage its safe's in.)
		id = "CashBag",
		name = "Duffel of cash",
		value = 450,
		size = "L",
		weight = 2,
		rooms = { "evidence", "vault", "study", "storage" },
		places = { "Police", "Mansion", "Rich" },
		premium = { "evidence", "vault" },
		parts = {
			b(2.6, 0.95, 1.15, 0, 0.475, 0, NYLON, FABRIC),
			b(2.7, 1.1, 1.1, 0, 0.72, 0, NYLON, FABRIC, { sh = "Cyl" }),
			b(0.08, 1.16, 1.16, -1.37, 0.66, 0, STRAP, FABRIC, { sh = "Cyl" }),
			b(0.08, 1.16, 1.16, 1.37, 0.66, 0, STRAP, FABRIC, { sh = "Cyl" }),
			b(1.9, 0.04, 0.34, 0, 1.275, 0, rgb(18, 18, 20)),
			b(0.55, 0.18, 0.28, -0.45, 1.3, 0.02, rgb(118, 140, 98)),
			b(0.2, 0.19, 0.29, -0.45, 1.3, 0.02, rgb(200, 176, 124)),
			b(0.55, 0.18, 0.28, 0.25, 1.31, -0.03, rgb(108, 130, 90), nil, { r = V(0, 12, 0) }),
			b(0.2, 0.19, 0.29, 0.25, 1.31, -0.03, rgb(200, 176, 124), nil, { r = V(0, 12, 0) }),
			b(0.16, 0.9, 0.04, -0.75, 0.6, -0.585, STRAP, FABRIC),
			b(0.16, 0.9, 0.04, 0.75, 0.6, -0.585, STRAP, FABRIC),
			b(0.16, 0.9, 0.04, -0.75, 0.6, 0.585, STRAP, FABRIC),
			b(0.16, 0.9, 0.04, 0.75, 0.6, 0.585, STRAP, FABRIC),
			b(1.6, 0.08, 0.12, 0, 1.42, 0, STRAP, FABRIC),
			b(0.08, 0.18, 0.1, -0.75, 1.33, 0, STRAP, FABRIC),
			b(0.08, 0.18, 0.1, 0.75, 1.33, 0, STRAP, FABRIC),
			b(0.04, 0.32, 0.22, 1.43, 0.5, -0.3, rgb(236, 226, 190)),
		},
	},
	{
		id = "GoldChain",
		name = "Gold chain",
		value = 110,
		size = "S",
		weight = 4,
		rooms = { "evidence", "bed" },
		places = { "Police", "Rich", "Party" },
		premium = { "evidence", "safe" },
		parts = {
			b(0.9, 0.05, 0.7, 0, 0.025, 0, rgb(220, 230, 240), GLASS, { t = 0.6 }),
			ball(0.1, -0.22, 0.08, 0.1, GOLD, METAL, { rf = 0.3 }),
			ball(0.1, -0.12, 0.08, -0.08, GOLD, METAL, { rf = 0.3 }),
			ball(0.1, 0.02, 0.08, -0.15, GOLD, METAL, { rf = 0.3 }),
			ball(0.1, 0.16, 0.08, -0.08, GOLD, METAL, { rf = 0.3 }),
			ball(0.1, 0.24, 0.08, 0.1, GOLD, METAL, { rf = 0.3 }),
			ball(0.1, 0.02, 0.08, 0.2, GOLD, METAL, { rf = 0.3 }),
		},
	},
	{
		id = "EvidenceBox",
		name = "Evidence box",
		value = 90,
		size = "M",
		weight = 5,
		rooms = { "evidence" },
		places = { "Police" },
		premium = { "evidence" },
		onlyPremium = true,
		parts = {
			b(1.4, 0.9, 1.0, 0, 0.45, 0, rgb(170, 136, 92), CARDBOARD),
			b(0.6, 0.35, 0.01, 0, 0.5, -0.505, rgb(236, 232, 220)),
			b(1.41, 0.08, 1.01, 0, 0.75, 0, rgb(170, 40, 36)),
		},
	},

	-- The hood ---------------------------------------------------------------------------------------
	{
		id = "OldRadio",
		name = "Old radio",
		value = 18,
		size = "M",
		weight = 6,
		rooms = { "kitchen", "living", "garage", "bed" },
		places = { "Hood", "Home", "Abandoned" },
		parts = {
			b(1.2, 0.7, 0.45, 0, 0.35, 0, rgb(120, 84, 52), WOOD),
			b(0.6, 0.5, 0.02, -0.22, 0.35, -0.235, rgb(80, 70, 60), FABRIC),
			zcyl(0.04, 0.22, 0.35, 0.45, -0.24, rgb(200, 190, 160)),
			zcyl(0.06, 0.12, 0.35, 0.18, -0.24, DARK),
			b(0.7, 0.06, 0.06, 0, 0.78, 0, DARK),
		},
	},
	{
		id = "Sneakers",
		name = "Sneakers",
		value = 35,
		size = "S",
		weight = 7,
		rooms = { "bed", "hall", "kid" },
		places = { "Hood", "Home", "Apartment", "Party" },
		parts = {
			b(0.38, 0.28, 0.95, -0.22, 0.18, 0, rgb(236, 236, 236), FABRIC),
			b(0.4, 0.08, 0.98, -0.22, 0.04, 0, rgb(200, 60, 50)),
			b(0.38, 0.28, 0.95, 0.22, 0.18, 0.06, rgb(236, 236, 236), FABRIC),
			b(0.4, 0.08, 0.98, 0.22, 0.04, 0.06, rgb(200, 60, 50)),
		},
	},
	{
		id = "BurnerPhone",
		name = "Cheap phone",
		value = 22,
		size = "S",
		weight = 7,
		rooms = { "bed", "kitchen", "living" },
		places = { "Hood", "Apartment" },
		parts = {
			b(0.34, 0.06, 0.68, 0, 0.03, 0, rgb(60, 60, 64)),
			b(0.28, 0.01, 0.3, 0, 0.065, -0.15, SCREEN, GLASS),
			b(0.26, 0.01, 0.26, 0, 0.065, 0.17, rgb(120, 120, 126)),
		},
	},
	{
		id = "LooseCash",
		name = "Loose cash",
		value = 14,
		size = "S",
		weight = 9,
		rooms = { "bed", "kitchen", "living", "den" },
		places = { "Hood", "Apartment", "Home", "Party" },
		parts = {
			b(0.7, 0.04, 0.4, 0, 0.02, 0, rgb(118, 140, 98), nil, { r = V(0, 15, 0) }),
			b(0.65, 0.04, 0.38, 0.1, 0.06, 0.05, rgb(108, 130, 90), nil, { r = V(0, -25, 0) }),
			cyl(0.03, 0.14, -0.25, 0.015, 0.2, rgb(190, 180, 150), METAL),
			cyl(0.03, 0.14, -0.1, 0.015, 0.26, rgb(190, 180, 150), METAL),
		},
	},

	-- The party --------------------------------------------------------------------------------------
	{
		id = "PartySpeaker",
		name = "Party speaker",
		value = 190,
		size = "L",
		weight = 4,
		rooms = { "living", "den", "party", "yard" },
		places = { "Party" },
		parts = {
			b(1.4, 2.4, 1.2, 0, 1.2, 0, rgb(30, 30, 32)),
			b(1.3, 2.2, 0.02, 0, 1.2, -0.61, rgb(44, 44, 46), FABRIC),
			zcyl(0.03, 1.0, 0, 0.8, -0.63, rgb(24, 24, 26)),
			zcyl(0.03, 0.4, 0, 1.85, -0.63, rgb(24, 24, 26)),
			b(0.5, 0.08, 0.08, 0, 2.44, 0, DARK),
		},
	},
	{
		id = "DJDeck",
		name = "DJ deck",
		value = 240,
		size = "L",
		weight = 3,
		rooms = { "living", "den", "party" },
		places = { "Party" },
		parts = {
			b(2.4, 0.3, 1.2, 0, 0.15, 0, rgb(34, 34, 38)),
			cyl(0.04, 0.8, -0.7, 0.32, 0, rgb(60, 60, 66), METAL),
			cyl(0.04, 0.8, 0.7, 0.32, 0, rgb(60, 60, 66), METAL),
			b(0.6, 0.06, 0.9, 0, 0.33, 0, rgb(50, 50, 56)),
			b(0.05, 0.03, 0.3, -0.12, 0.37, 0.1, SILVER, METAL),
			b(0.05, 0.03, 0.3, 0.12, 0.37, 0.1, SILVER, METAL),
			b(0.5, 0.02, 0.04, 0, 0.37, -0.35, rgb(90, 160, 255), NEON),
		},
	},
	{
		id = "MirrorBall",
		name = "Mirror ball",
		value = 40,
		size = "S",
		weight = 5,
		rooms = { "dining", "living", "party" },
		places = { "Party", "Rich", "Mansion" },
		boost = { Party = 3 },
		parts = {
			cyl(0.06, 0.4, 0, 0.03, 0, rgb(30, 30, 34), METAL),
			ball(0.7, 0, 0.42, 0, rgb(210, 212, 218), Enum.Material.Foil, { rf = 0.5 }),
			cyl(0.08, 0.14, 0, 0.8, 0, SILVER, METAL),
		},
	},

	-- The abandoned house: old valuables, left behind ---------------------------------------------
	{
		id = "AntiqueClock",
		name = "Antique clock",
		value = 60,
		size = "M",
		weight = 5,
		rooms = { "parlor", "living", "study", "hall", "dining" },
		places = { "Abandoned", "Mansion" },
		parts = {
			b(0.9, 1.1, 0.45, 0, 0.55, 0, rgb(88, 56, 36), WOOD),
			zcyl(0.04, 0.6, 0, 0.7, -0.24, rgb(228, 220, 196)),
			b(0.03, 0.22, 0.01, 0, 0.78, -0.265, DARK),
			b(0.16, 0.03, 0.01, 0.06, 0.7, -0.265, DARK),
			b(1.0, 0.08, 0.5, 0, 1.14, 0, rgb(70, 44, 28), WOOD),
			b(0.2, 0.25, 0.05, 0, 0.25, -0.23, BRASS, METAL),
		},
	},
	{
		id = "OldJewelryBox",
		name = "Old jewelry box",
		value = 55,
		size = "S",
		weight = 4,
		rooms = { "bed", "attic", "cellar", "parlor" },
		places = { "Abandoned" },
		premium = { "safe" },
		parts = {
			b(0.85, 0.4, 0.55, 0, 0.2, 0, rgb(70, 48, 36), WOOD),
			b(0.87, 0.08, 0.57, 0, 0.44, 0, rgb(60, 40, 30), WOOD),
			b(0.1, 0.12, 0.03, 0, 0.3, -0.29, TARNISH, METAL),
			b(0.7, 0.03, 0.03, 0, 0.42, -0.28, TARNISH, METAL),
		},
	},
	{
		id = "SilverTeaSet",
		name = "Silver tea set",
		value = 70,
		size = "M",
		weight = 4,
		rooms = { "dining", "kitchen", "parlor" },
		places = { "Abandoned", "Mansion", "Rich" },
		parts = {
			b(1.5, 0.05, 0.9, 0, 0.025, 0, TARNISH, METAL),
			ball(0.55, -0.35, 0.33, 0, TARNISH, METAL, { rf = 0.2 }),
			b(0.35, 0.06, 0.08, -0.7, 0.4, 0, TARNISH, METAL, { r = V(0, 0, 30) }),
			ball(0.12, -0.35, 0.65, 0, TARNISH, METAL),
			cyl(0.25, 0.25, 0.25, 0.17, -0.2, TARNISH, METAL),
			cyl(0.25, 0.25, 0.55, 0.17, 0.2, TARNISH, METAL),
		},
	},
	{
		id = "CashTin",
		name = "Cash in a tin",
		value = 45,
		size = "S",
		weight = 4,
		rooms = { "cellar", "kitchen", "attic", "bed" },
		places = { "Abandoned", "Hood" },
		premium = { "safe" },
		parts = {
			cyl(0.4, 0.6, 0, 0.2, 0, rgb(110, 60, 44), METAL),
			cyl(0.06, 0.62, 0, 0.43, 0, rgb(130, 76, 52), METAL),
			cyl(0.02, 0.4, 0, 0.47, 0, rgb(186, 160, 96), METAL),
		},
	},
	{
		id = "OldPortrait",
		name = "Old portrait",
		value = 180,
		size = "L",
		weight = 3,
		rooms = { "hall", "parlor", "study", "attic", "stair" },
		places = { "Abandoned" },
		parts = {
			b(1.8, 2.3, 0.05, 0, 1.25, 0, rgb(46, 40, 34)),
			b(1.8, 2.3, 0.01, 0, 1.25, -0.03, rgb(38, 34, 30)),
			ball(0.55, 0, 1.55, -0.05, rgb(150, 128, 104), SMOOTH),
			b(0.7, 0.8, 0.02, 0, 0.75, -0.04, rgb(30, 28, 26)),
			b(2.1, 0.18, 0.16, 0, 2.48, 0, rgb(120, 92, 48), WOOD),
			b(2.1, 0.18, 0.16, 0, 0.09, 0, rgb(120, 92, 48), WOOD),
			b(0.18, 2.5, 0.16, -0.96, 1.25, 0, rgb(120, 92, 48), WOOD),
			b(0.18, 2.5, 0.16, 0.96, 1.25, 0, rgb(120, 92, 48), WOOD),
		},
	},
	{
		id = "PocketWatch",
		name = "Pocket watch",
		value = 50,
		size = "S",
		weight = 4,
		rooms = { "bed", "study", "attic", "cellar" },
		places = { "Abandoned" },
		premium = { "safe" },
		parts = {
			b(0.6, 0.06, 0.45, 0, 0.03, 0, rgb(60, 30, 34), FABRIC),
			cyl(0.07, 0.36, 0, 0.1, 0, TARNISH, METAL, { rf = 0.2 }),
			cyl(0.02, 0.3, 0, 0.14, 0, rgb(232, 226, 210), GLASS),
			cyl(0.08, 0.06, 0, 0.1, -0.21, TARNISH, METAL),
		},
	},
	{
		id = "Gramophone",
		name = "Gramophone",
		value = 170,
		size = "L",
		weight = 2,
		rooms = { "parlor", "living", "attic" },
		places = { "Abandoned" },
		parts = {
			b(1.1, 0.5, 1.1, 0, 0.25, 0, rgb(80, 50, 32), WOOD),
			cyl(0.03, 0.9, 0, 0.52, 0, rgb(30, 28, 26)),
			cyl(0.7, 0.08, 0.3, 0.85, 0.3, BRASS, METAL),
			zcyl(0.9, 0.9, 0.3, 1.35, -0.2, BRASS, METAL, { r = V(-30, 90, 0) }),
		},
	},
	-- The lead (phase 2d): the shop slot's other two variants and the gas station. --------------
	-- Jewelry store (tier 4): rings, bracelets, earrings (plus Diamonds, GoldChain, Pearls,
	-- LuxWatch, Watch and JewelryBox: SHOP_STOCK below).
	{
		id = "Ring",
		name = "Diamond ring",
		value = 95,
		size = "S",
		weight = 6,
		rooms = { "bed", "vault" },
		places = { "JewelryStore", "Rich", "Mansion" },
		premium = { "safe", "vault" },
		parts = {
			b(0.36, 0.22, 0.36, 0, 0.11, 0, rgb(36, 30, 52), FABRIC),
			cyl(0.05, 0.2, 0, 0.27, 0, GOLD, METAL, { rf = 0.4 }),
			ball(0.09, 0, 0.36, 0, rgb(230, 240, 255), GLASS, { rf = 0.6 }),
		},
	},
	{
		id = "Bracelet",
		name = "Gold bracelet",
		value = 75,
		size = "S",
		weight = 6,
		rooms = { "bed" },
		places = { "JewelryStore", "Rich", "Mansion" },
		parts = {
			b(0.7, 0.1, 0.4, 0, 0.05, 0, rgb(28, 28, 34), FABRIC),
			cyl(0.08, 0.5, 0, 0.16, 0, GOLD, METAL, { rf = 0.35 }),
		},
	},
	{
		id = "Earrings",
		name = "Pearl earrings",
		value = 60,
		size = "S",
		weight = 6,
		rooms = { "bed" },
		places = { "JewelryStore", "Rich", "Mansion" },
		parts = {
			b(0.42, 0.14, 0.34, 0, 0.07, 0, rgb(236, 232, 226), FABRIC),
			ball(0.1, -0.09, 0.19, 0, PEARL, SMOOTH, { rf = 0.3 }),
			ball(0.1, 0.09, 0.19, 0, PEARL, SMOOTH, { rf = 0.3 }),
		},
	},
	-- Boutique (tier 3): designer clothes, bags, shoes and shades (plus watches and perfume).
	{
		id = "Handbag",
		name = "Designer handbag",
		value = 70,
		size = "S",
		weight = 6,
		rooms = { "bed", "closet", "hall" },
		places = { "Boutique", "Rich", "Mansion" },
		parts = {
			b(0.9, 0.62, 0.36, 0, 0.31, 0, rgb(120, 64, 44), Enum.Material.Leather),
			b(0.92, 0.12, 0.38, 0, 0.56, 0, rgb(96, 50, 34), Enum.Material.Leather),
			b(0.16, 0.06, 0.02, 0, 0.5, -0.19, GOLD, METAL),
			b(0.06, 0.34, 0.06, -0.28, 0.82, 0, rgb(96, 50, 34), Enum.Material.Leather),
			b(0.06, 0.34, 0.06, 0.28, 0.82, 0, rgb(96, 50, 34), Enum.Material.Leather),
			b(0.62, 0.06, 0.06, 0, 0.99, 0, rgb(96, 50, 34), Enum.Material.Leather),
		},
	},
	{
		id = "Purse",
		name = "Leather purse",
		value = 40,
		size = "S",
		weight = 7,
		rooms = { "bed", "hall", "living" },
		places = { "Boutique", "Home", "Rich", "Mansion", "Party" },
		parts = {
			b(0.66, 0.38, 0.18, 0, 0.19, 0, rgb(30, 28, 30), Enum.Material.Leather),
			b(0.68, 0.12, 0.2, 0, 0.36, 0, rgb(22, 20, 22), Enum.Material.Leather),
			b(0.1, 0.05, 0.02, 0, 0.32, -0.1, SILVER, METAL),
		},
	},
	{
		id = "DesignerJacket",
		name = "Designer jacket",
		value = 55,
		size = "M",
		weight = 5,
		rooms = { "closet", "bed" },
		places = { "Boutique", "Rich", "Mansion" },
		parts = {
			b(1.5, 0.12, 1.1, 0, 0.06, 0, rgb(34, 36, 44), FABRIC),
			b(0.5, 0.13, 0.5, -0.45, 0.07, -0.05, rgb(28, 30, 38), FABRIC),
			b(0.5, 0.13, 0.5, 0.45, 0.07, -0.05, rgb(28, 30, 38), FABRIC),
			b(0.04, 0.14, 0.9, 0, 0.08, 0, rgb(170, 160, 140), METAL),
		},
	},
	{
		id = "Dress",
		name = "Evening dress",
		value = 50,
		size = "M",
		weight = 5,
		rooms = { "closet", "bed" },
		places = { "Boutique", "Rich", "Mansion" },
		parts = {
			b(1.2, 0.1, 1.5, 0, 0.05, 0, rgb(110, 24, 40), FABRIC),
			b(0.6, 0.11, 0.5, 0, 0.06, -0.5, rgb(96, 20, 34), FABRIC),
		},
	},
	{
		id = "Heels",
		name = "Designer heels",
		value = 40,
		size = "S",
		weight = 6,
		rooms = { "closet", "bed" },
		places = { "Boutique", "Rich", "Mansion" },
		parts = {
			b(0.9, 0.5, 0.6, 0, 0.25, 0, rgb(230, 226, 218), CARDBOARD),
			b(0.88, 0.04, 0.58, 0, 0.52, 0, rgb(20, 20, 22), CARDBOARD),
		},
	},
	{
		id = "Sunglasses",
		name = "Designer sunglasses",
		value = 30,
		size = "S",
		weight = 7,
		rooms = { "bed", "hall", "car" },
		places = { "Boutique", "Rich", "Mansion", "Party" },
		parts = {
			b(0.62, 0.06, 0.2, 0, 0.03, 0, rgb(24, 24, 26)),
			zcyl(0.03, 0.22, -0.15, 0.1, -0.08, rgb(40, 36, 30), GLASS, { t = 0.2 }),
			zcyl(0.03, 0.22, 0.15, 0.1, -0.08, rgb(40, 36, 30), GLASS, { t = 0.2 }),
		},
	},
	-- Gas station (tier 0.4): "probably would have pretty bad loot there". Snacks, batteries,
	-- gift cards, oil and the register's till.
	{
		id = "Snacks",
		name = "Box of snacks",
		value = 12,
		size = "S",
		weight = 9,
		rooms = { "kitchen", "pantry" },
		places = { "GasStation", "Home", "Hood" },
		parts = {
			b(0.8, 0.5, 0.5, 0, 0.25, 0, rgb(200, 150, 60), CARDBOARD),
			b(0.7, 0.05, 0.4, 0, 0.52, 0, rgb(210, 60, 40), SMOOTH),
		},
	},
	{
		id = "EnergyDrinks",
		name = "Energy drinks",
		value = 14,
		size = "S",
		weight = 8,
		rooms = { "kitchen" },
		places = { "GasStation", "Hood", "Party" },
		parts = {
			b(0.62, 0.05, 0.62, 0, 0.025, 0, rgb(60, 60, 64)),
			cyl(0.6, 0.26, -0.15, 0.35, -0.15, rgb(40, 120, 200), METAL),
			cyl(0.6, 0.26, 0.15, 0.35, -0.15, rgb(40, 120, 200), METAL),
			cyl(0.6, 0.26, -0.15, 0.35, 0.15, rgb(40, 120, 200), METAL),
			cyl(0.6, 0.26, 0.15, 0.35, 0.15, rgb(40, 120, 200), METAL),
		},
	},
	{
		id = "Batteries",
		name = "Box of batteries",
		value = 30,
		size = "S",
		weight = 7,
		rooms = { "counter", "living" },
		places = { "GasStation", "Hood" },
		parts = {
			b(0.56, 0.1, 0.4, 0, 0.05, 0, rgb(46, 46, 50), CARDBOARD),
			cyl(0.4, 0.14, -0.12, 0.3, -0.08, rgb(30, 30, 32), METAL),
			cyl(0.4, 0.14, 0.12, 0.3, -0.08, rgb(30, 30, 32), METAL),
			cyl(0.4, 0.14, -0.12, 0.3, 0.08, rgb(30, 30, 32), METAL),
			cyl(0.4, 0.14, 0.12, 0.3, 0.08, rgb(30, 30, 32), METAL),
			b(0.4, 0.08, 0.32, 0, 0.46, 0, rgb(196, 120, 60), METAL),
		},
	},
	{
		id = "GiftCards",
		name = "Gift cards",
		value = 18,
		size = "S",
		weight = 6,
		rooms = { "counter" },
		places = { "GasStation" },
		parts = {
			b(0.6, 0.04, 0.22, 0, 0.02, 0.04, rgb(60, 60, 66), SMOOTH),
			b(0.6, 0.5, 0.06, 0, 0.27, -0.04, rgb(60, 60, 66), SMOOTH),
			b(0.13, 0.2, 0.02, -0.21, 0.36, 0, rgb(200, 60, 60), SMOOTH),
			b(0.13, 0.2, 0.02, -0.07, 0.36, 0, rgb(60, 120, 210), SMOOTH),
			b(0.13, 0.2, 0.02, 0.07, 0.36, 0, rgb(70, 170, 90), SMOOTH),
			b(0.13, 0.2, 0.02, 0.21, 0.36, 0, rgb(230, 190, 60), SMOOTH),
		},
	},
	{
		id = "MotorOil",
		name = "Motor oil",
		value = 12,
		size = "S",
		weight = 6,
		rooms = { "garage", "stock", "back" },
		places = { "GasStation", "Home", "Hood" },
		parts = {
			b(0.5, 0.9, 0.24, 0, 0.45, 0, rgb(30, 30, 34), SMOOTH),
			cyl(0.14, 0.14, 0.12, 0.97, 0, rgb(200, 170, 40)),
		},
	},
	{
		id = "Till",
		name = "Register till",
		value = 70,
		size = "S",
		weight = 3,
		rooms = { "counter" },
		places = { "GasStation" },
		parts = {
			b(0.9, 0.26, 0.7, 0, 0.13, 0, rgb(50, 50, 54), METAL),
			b(0.2, 0.02, 0.5, -0.26, 0.27, 0, rgb(118, 146, 98), FABRIC),
			b(0.2, 0.02, 0.5, 0, 0.27, 0, rgb(118, 146, 98), FABRIC),
			b(0.2, 0.02, 0.5, 0.26, 0.27, 0, rgb(118, 146, 98), FABRIC),
		},
	},

	-- Bank cards (the Hacking perk: Career/Hacker runs them for real money). Little at the crate as
	-- they are (flat: a card's face value is the same in any house), and rare; the better ones turn
	-- up in the richer homes.
	{
		id = "DebitCard",
		name = "Debit card",
		value = 5,
		size = "S",
		weight = 0.9,
		rooms = { "bed", "living", "kitchen", "hall", "den", "office", "study" },
		places = { "Home", "Hood", "Apartment", "Party", "Rich" },
		flat = true,
		parts = card(rgb(44, 88, 146), rgb(118, 160, 208), rgb(226, 230, 236), 0.05),
	},
	{
		id = "GoldCard",
		name = "Gold card",
		value = 10,
		size = "S",
		weight = 0.5,
		rooms = { "bed", "living", "den", "office", "study", "hall" },
		places = { "Home", "Apartment", "Party", "Rich", "Mansion" },
		boost = { Rich = 2.5, Mansion = 2 },
		flat = true,
		parts = card(rgb(196, 158, 78), rgb(234, 208, 140), rgb(250, 240, 214), 0.15),
	},
	{
		id = "PlatinumCard",
		name = "Platinum card",
		value = 15,
		size = "S",
		weight = 0.3,
		rooms = { "bed", "den", "office", "study" },
		places = { "Home", "Rich", "Mansion" },
		boost = { Rich = 3.5, Mansion = 3.5 },
		flat = true,
		parts = card(rgb(178, 182, 190), rgb(120, 126, 138), rgb(240, 242, 246), 0.2),
	},
	{
		id = "BlackCard",
		name = "Black card",
		value = 25,
		size = "S",
		weight = 0.3,
		rooms = { "bed", "office", "study", "den" },
		places = { "Rich", "Mansion" },
		boost = { Mansion = 1.6 },
		flat = true,
		parts = card(rgb(26, 26, 30), rgb(64, 64, 72), rgb(196, 196, 202), 0.12),
	},
}

-- What each shop stocks beyond its own kinds (an existing kind's `places` gains the shop).
local SHOP_STOCK: { [string]: { string } } = {
	JewelryStore = { "Diamonds", "GoldChain", "Pearls", "LuxWatch", "Watch", "JewelryBox" },
	Boutique = { "LuxWatch", "Watch", "Perfume", "Sneakers", "Smartwatch" },
	GasStation = { "Cash", "LooseCash", "BurnerPhone", "Phone" },
}
-- (Every shop kind, for its floor, shelves and stock room: SHOP_ROOMS.)
local SHOPS = { TechShop = true, JewelryStore = true, Boutique = true, GasStation = true }

-- The first kinds (part C's), where they turn up beyond plain homes, and which premium slots
-- they fill (a safe's cash and jewels, the evidence room's cash).
local MORE_PLACES: { [string]: { string } } = {
	Phone = { "TechShop", "Police" },
	Camera = { "TechShop" },
	Tablet = { "TechShop", "Police" },
	Headphones = { "TechShop", "Police" },
	Laptop = { "TechShop", "Police" },
	Console = { "TechShop" },
	TV = { "TechShop" },
	Speaker = { "TechShop" },
	Wallet = { "Police" },
	Cash = { "Police" },
	OldBooks = { "Abandoned" },
	Vase = { "Abandoned" },
	Painting = { "Abandoned" },
	Mirror = { "Abandoned" },
	MokaPot = { "Abandoned" },
	Lamp = { "Abandoned" },
	RecordPlayer = { "Abandoned" },
	RockingHorse = { "Abandoned" },
	Teddy = { "Abandoned" },
	Globe = { "Abandoned" },
	Pearls = { "Abandoned" },
	Silverware = { "Abandoned" },
	Watch = { "Abandoned" },
}
local PREMIUM: { [string]: { string } } = {
	Cash = { "safe", "evidence" },
	Watch = { "safe" },
	JewelryBox = { "safe" },
	Pearls = { "safe", "vault" },
}
local BOOST: { [string]: { [string]: number } } = {
	Wallet = { Party = 3 },
	Speaker = { Party = 2 },
}

-- (Each place's loot suits the place, Career/LootPlaces: with its switch on its new kinds join
-- the list here; off, nothing.)
Places.extend(CATALOGUE)

-- (A moped carried off, Shared's MOPEDS, 2026-12-15, the owner: "it is a heavy object, so you can
-- take it and sell it". Never found in a room: server Career/Moped makes one of a moped stood by a
-- house when it's picked up. Its look is Career/LootLooks' pack "Moped"; the box is what it is
-- without that.)
if Shared.Moped then
	table.insert(CATALOGUE, {
		id = "Moped",
		name = "Moped",
		value = Shared.Moped.Value,
		size = "L",
		weight = 0,
		rooms = {},
		places = {},
		flat = true,
		parts = { b(0.9, 2.0, 4.6, 0, 1.0, 0, rgb(120, 124, 130)) },
	})
end

local byId: { [string]: Kind } = {}
local placeSet: { [Kind]: { [string]: boolean } } = {}
for _, k in CATALOGUE do
	byId[k.id] = k
	if not k.places then
		local list = table.clone(HOUSEHOLD)
		for _, p in MORE_PLACES[k.id] or {} do
			table.insert(list, p)
		end
		k.places = list
	end
	k.premium = k.premium or PREMIUM[k.id]
	k.boost = k.boost or BOOST[k.id]
	local places = table.clone(k.places :: { string })
	for shop, ids in SHOP_STOCK do
		if table.find(ids, k.id) and not table.find(places, shop) then
			table.insert(places, shop)
		end
	end
	k.places = places
	local set = {}
	for _, p in places do
		set[p] = true
	end
	placeSet[k] = set
	local inShop = false
	for shop in SHOPS do
		if set[shop] then
			inShop = true
			break
		end
	end
	if inShop then
		-- (the shop's floor and shelves)
		local rooms = table.clone(k.rooms)
		for _, r in SHOP_ROOMS do
			table.insert(rooms, r)
		end
		k.rooms = rooms
	end
end
Places.bind(CATALOGUE, placeSet)
Loot.CATALOGUE = CATALOGUE
Loot.TIER = TIER
Loot.FILL = FILL

-- Building ----------------------------------------------------------------------------------------

local function strip(m: Instance)
	for _, d in m:GetDescendants() do
		if
			d:IsA("LuaSourceContainer")
			or d:IsA("RemoteEvent")
			or d:IsA("RemoteFunction")
			or d:IsA("UnreliableRemoteEvent")
			or d:IsA("BindableEvent")
			or d:IsA("BindableFunction")
			or d:IsA("ProximityPrompt")
			or d:IsA("ClickDetector")
		then
			d:Destroy()
		end
	end
end

local function template(name: string): Model?
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local t = store and store:FindFirstChild(name)
	return if t and t:IsA("Model") then t else nil
end

-- Weld every part to `handle`: details massless and non-colliding, all anchored (at rest).
local function finish(model: Model, handle: BasePart)
	handle.Name = "Handle"
	-- (a PrimaryPart's pivot replaces WorldPivot: keep it on the base centre)
	local pivot = model:GetPivot()
	model.PrimaryPart = handle
	handle.PivotOffset = handle.CFrame:ToObjectSpace(pivot)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanQuery = true
			d.CanTouch = true
			if d ~= handle then
				d.CanCollide = false
				d.Massless = true
				local w = Instance.new("WeldConstraint")
				w.Part0 = handle
				w.Part1 = d
				w.Parent = d
			end
		end
	end
	handle.CanCollide = true
end

local function fromParts(kind: Kind): (Model, BasePart)
	local model = Instance.new("Model")
	local handle: BasePart? = nil
	for i, spec in kind.parts do
		local o = spec.o or {}
		local p = Instance.new("Part")
		p.Name = if i == 1 then "Handle" else "Part"
		p.Size = spec.s
		if o.sh == "Cyl" then
			p.Shape = Enum.PartType.Cylinder
		elseif o.sh == "Ball" then
			p.Shape = Enum.PartType.Ball
		end
		local r = o.r or Vector3.zero
		p.CFrame = CFrame.new(spec.p) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
		p.Color = spec.c
		p.Material = spec.m
		p.Transparency = o.t or 0
		p.Reflectance = o.rf or 0
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CastShadow = spec.s.Magnitude > 0.6
		p.Parent = model
		if i == 1 then
			handle = p
		end
	end
	model.WorldPivot = CFrame.identity
	return model, handle :: BasePart
end

local function fromStore(kind: Kind): (Model?, BasePart?)
	local tpl = kind.store and template(kind.store)
	if not tpl then
		return nil, nil
	end
	local m = tpl:Clone()
	strip(m)
	local main: BasePart? = nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and (not main or d.Size.Magnitude > main.Size.Magnitude) then
			main = d
		end
	end
	if not main then
		m:Destroy()
		return nil, nil
	end
	-- (the pivot to its base centre, front -Z, like Kit.store)
	local box, size = m:GetBoundingBox()
	local pivot = m:GetPivot()
	local base = CFrame.new(pivot:PointToObjectSpace((box * CFrame.new(0, -size.Y / 2, 0)).Position))
	m.WorldPivot = pivot * base
	return m, main
end

-- Its base × the building's tier, with some spread (over 100: to the nearest 5).
-- One still copy of every kind for the inventory's pictures (client Career/LootView, no uploaded
-- images): ReplicatedStorage.CareerLootModels.<id>, its base centre on the origin, nothing live
-- in it (no prompts, scripts, joints, sounds, lights or collisions). Built once, a few a frame.
local function buildIconModels()
	if ReplicatedStorage:FindFirstChild("CareerLootModels") then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "CareerLootModels"
	for i, kind in CATALOGUE do
		local ok, m = pcall(function(): Model?
			return (LootLooks.build(kind.id)) or (fromStore(kind)) or (fromParts(kind))
		end)
		if ok and m then
			m.Name = kind.id
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.CastShadow = false
				elseif
					d:IsA("JointInstance")
					or d:IsA("Constraint")
					or d:IsA("Sound")
					or d:IsA("Light")
					or d:IsA("ParticleEmitter")
				then
					d:Destroy()
				end
			end
			m:PivotTo(CFrame.identity)
			m.Parent = f
		end
		if i % 12 == 0 then
			task.wait()
		end
	end
	f.Parent = ReplicatedStorage
end

local function rollValue(kind: Kind, tier: number?): number
	local v = kind.value * (if kind.flat then 1 else tier or 1) * rng:NextNumber(0.85, 1.2)
	if v >= 100 then
		return math.floor(v / 5 + 0.5) * 5
	end
	return math.max(1, math.floor(v + 0.5))
end

local function phase(): string?
	return gs:GetAttribute("CareerPhase")
end

local function folder(name: string): Folder
	local top = root and root:FindFirstChild("CareerLoot")
	if not top then
		top = Instance.new("Folder")
		top.Name = "CareerLoot"
		top.Parent = root or workspace
	end
	local f = top:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = top
	end
	return f :: Folder
end

-- Does E put a thing in the bag just now? On a job; and at base camp too (Shared.CareerHaul's
-- BASE_BAG, 2026-12-16, where the owner's words are: to be carried to the sell crate in the bag).
local function bagging(): boolean
	local p = phase()
	return p == "Heist" or (Haul.BASE_BAG and p == "Base")
end

local function label(model: Model): string
	if model:GetAttribute("GearId") ~= nil then
		return model.Name -- (dropped gear: never sold, no price on it)
	end
	return string.format("%s  %s", model.Name, money(model:GetAttribute("Value") or 0))
end

local function notify(player: Player, text: string)
	Net.Event:FireClient(player, "Notify", text, Color3.fromRGB(220, 212, 196))
end

local FULL_BAG_HOLDS = true -- (E on loot with a full bag picks it up to carry: onTake)

local function canUse(player: Player, inst: Instance): boolean
	local s = player:GetAttribute("Status")
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return (s == "Alive" or s == "Lobby")
		and h ~= nil
		and h.Health > 0
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("Ragdoll") -- (knocked flat, or down: Career/Wounds)
		and not player:GetAttribute("CareerDowned")
		and Seated.canReach(c, inst)
end

local function refreshPrompt(prompt: ProximityPrompt, model: Model)
	if model:GetAttribute("GearId") ~= nil then
		prompt.ActionText = "Pick up" -- (dropped gear: Storage.pickUpGear)
		prompt.HoldDuration = 0 -- (a press: grabbing is instant)
		return
	end
	local big = model:GetAttribute("Size") == "L"
	prompt.ActionText = if bagging() and not big then "Take" else "Carry"
	prompt.HoldDuration = 0 -- (a press: grabbing is instant)
end

-- Told of every piece of loot someone takes on a job, into the bag or into their hands
-- (Loot.onTaken; Residents: an open shop minds what's carried out of it unpaid for).
local takenHooks: { (Player, Vector3) -> () } = {}
local function taken(player: Player, at: Vector3)
	if phase() ~= "Heist" then
		return
	end
	for _, fn in takenHooks do
		task.spawn(fn, player, at)
	end
end

local function onTake(player: Player, model: Model)
	if model:GetAttribute("GearId") ~= nil then
		-- Dropped gear (a flashlight, a bat, a gun, a tool): back into an inventory (Storage).
		if model.Parent and canUse(player, model) and not Handling.walled(player, model) then
			Storage.pickUpGear(player, model)
		end
		return
	end
	-- (Not through a wall, a shut door or a whole pane: Shared.walled. The "E" isn't on their
	-- screen there either, client Career/Carry.)
	if not model.Parent or not canUse(player, model) or Handling.walled(player, model) then
		return
	end
	if model:GetAttribute("HeldBy") then
		if model:GetAttribute("HeldBy") ~= player.UserId then
			notify(player, "Someone's got it.")
		end
		return
	end
	if Handling.handsFull(player) then
		-- (both hands on something heavy: Handling's CarryingHeavy)
		Handling.noteHandsFull(player)
		return
	end
	if not bagging() or model:GetAttribute("Size") == "L" then
		-- (too big for a bag, or at the base camp with BASE_BAG off: carry it. Heavy on a job: the
		-- Heavy lifting upgrade or the tonic first, Handling.canLift)
		if phase() == "Heist" then
			if not Handling.canLift(player, model) then
				Handling.noteTooHeavy(player)
				return
			end
			notify(player, "Too big for the bag. Carry it.")
		end
		local lay = model:GetPivot().Position
		if Handling.grab(player, model) then
			taken(player, lay)
		end
		return
	end
	if not Storage.addToBag(player, Loot.entryOf(model)) then
		-- (A full bag: into your hands instead. 2026-12-14, the owner: "if my inventory is full
		-- and i press e on an object, i just grab and hold it until i press e again to throw it or
		-- click and such". FULL_BAG_HOLDS false: only the line, as before.)
		local full = string.format("Your bag's full (%d/%d).", #Storage.bagOf(player), Storage.bagSize(player))
		local lay = model:GetPivot().Position
		if FULL_BAG_HOLDS and Handling.grab(player, model) then
			taken(player, lay)
			notify(player, full .. " Carry it.")
		else
			notify(player, full)
		end
		return
	end
	local at = model:GetPivot().Position
	model:Destroy()
	taken(player, at)
	-- (No zip, 2026-12-13, the owner: "i dont like hearing that zip noise everytime i put money in
	-- my bag". A hand closing on it, quietly, as when it's picked up: Handling's grab.)
	Net.Event:FireAllClients("Sfx", "CareerGrab", at, { Volume = 0.3, PlaybackSpeed = rng:NextNumber(0.95, 1.12) })
end

local function addPrompt(model: Model, handle: BasePart)
	local p = Instance.new("ProximityPrompt")
	p.Name = "TakePrompt"
	p.ObjectText = label(model)
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.MaxActivationDistance = 6
	p.RequiresLineOfSight = false
	p.Parent = handle
	refreshPrompt(p, model)
	p.Triggered:Connect(function(player)
		onTake(player, model)
	end)
end

-- API ---------------------------------------------------------------------------------------------

-- (Dropped gear also has `gear`, `gearKind`, `owner`, `lent`: Storage's Entry.)
export type Entry = {
	id: string,
	name: string,
	value: number,
	size: string,
	gear: string?,
	gearKind: string?,
	owner: number?,
	lent: boolean?,
}

-- fn(player, where it lay): each piece of loot taken on a job, bagged or picked up to carry.
function Loot.onTaken(fn: (Player, Vector3) -> ())
	table.insert(takenHooks, fn)
end

-- `model` (loot lying somewhere) handed to `player` by whoever's it was (Career/Holdup: a
-- cashier with their hands up gives up the register): into the bag; with a full bag, or too
-- big for one, into their hands; with their hands full too, it stays. Returns "bag", "hands"
-- or nil. No reach, wall or shoplifting check: it was given.
function Loot.handOver(player: Player, model: Model): string?
	if not model.Parent or model:GetAttribute("HeldBy") or model:GetAttribute("GearId") ~= nil then
		return nil
	end
	if Handling.handsFull(player) then
		Handling.noteHandsFull(player)
		return nil
	end
	if bagging() and model:GetAttribute("Size") ~= "L" and Storage.addToBag(player, Loot.entryOf(model)) then
		local at = model:GetPivot().Position
		model:Destroy()
		Net.Event:FireAllClients("Sfx", "CareerGrab", at, { Volume = 0.3, PlaybackSpeed = rng:NextNumber(0.95, 1.12) })
		return "bag"
	end
	if phase() == "Heist" and not Handling.canLift(player, model) then
		Handling.noteTooHeavy(player)
		return nil
	end
	return if Handling.grab(player, model) then "hands" else nil
end

function Loot.kind(id: string): Kind?
	return byId[id]
end

-- Which look a kind wears: "mesh" or "build" (its new look, Career/LootLooks), else "store" (a
-- Creator Store model) or "parts" (its build here). `old`: which of the old two it would be.
function Loot.lookOf(id: string, old: boolean?): string
	local kind = byId[id]
	local new = if old then nil else LootLooks.kindOf(id)
	return new or (if kind and kind.store and template(kind.store) then "store" else "parts")
end

-- What a loot model is, as a bag / car / truck entry.
function Loot.entryOf(model: Model): Entry
	local e: Entry = {
		id = tostring(model:GetAttribute("LootId") or "Box"),
		name = model.Name,
		value = tonumber(model:GetAttribute("Value")) or 0,
		size = tostring(model:GetAttribute("Size") or "M"),
	}
	local gear = model:GetAttribute("GearId")
	if typeof(gear) == "string" then
		e.gear = gear
		e.gearKind = model:GetAttribute("GearKind")
		e.owner = tonumber(model:GetAttribute("OwnerUserId"))
		e.lent = if model:GetAttribute("GearLent") == true then true else nil
	end
	return e
end

-- A fresh entry of a kind (its value rolled, × `tier`), without a model.
function Loot.entryFor(kind: Kind, tier: number?): Entry
	return { id = kind.id, name = kind.name, value = rollValue(kind, tier), size = kind.size }
end

-- A building's loot multiplier: house.tier, else by its kind (Hood 0.5 ... Mansion 5), else 1.
function Loot.tierOf(house: any): number
	if typeof(house) ~= "table" then
		return 1
	end
	-- (× Places.worth: Career/LootPlaces' RICHER_HOMES, 1 with it off and for a place nobody lives in)
	return (tonumber(house.tier) or TIER[house.kind or "Home"] or 1) * Places.worth(house.kind)
end

-- A loot model with its base centre on `cf` (front -Z). `item`: a LootId, or an entry
-- { id, value?, name? } (a value given is kept; otherwise one's rolled, × opts.tier). opts.heist:
-- into the heist's folder (cleared at 7 am), else the base camp's; default by CareerPhase.
-- opts.house: a house id. opts.look = "old": its old look, whatever Shared.CareerLooks says (the
-- gallery's before-and-after).
function Loot.spawnAt(
	item: any,
	cf: CFrame,
	opts: { heist: boolean?, house: string?, parent: Instance?, tier: number?, look: string? }?
): Model
	local id = if typeof(item) == "table" then tostring(item.id) else tostring(item)
	-- (dropped gear, Storage's entry: its own look, never a catalogue kind)
	local gear = if typeof(item) == "table" and typeof(item.gear) == "string" then item else nil
	local kind = if gear then nil else byId[id]
	local model: Model, handle: BasePart
	if gear then
		model, handle = Storage.gearModel(gear)
	elseif kind then
		local m: Model?, h: BasePart? = nil, nil
		if not (opts and opts.look == "old") then
			m, h = LootLooks.build(kind.id)
		end
		if not (m and h) then
			m, h = fromStore(kind)
		end
		if m and h then
			model, handle = m, h
		else
			model, handle = fromParts(kind)
		end
	else
		-- (an id we don't know: a taped-up box, so nothing's ever lost)
		model, handle = fromParts({
			id = id,
			name = "Box",
			value = 10,
			size = "M",
			weight = 0,
			rooms = {},
			parts = {
				b(1.4, 1.0, 1.0, 0, 0.5, 0, rgb(170, 136, 92), Enum.Material.Cardboard),
				b(1.42, 0.02, 0.2, 0, 1.0, 0, rgb(190, 176, 140)),
			},
		})
	end
	finish(model, handle)
	model.Name = if typeof(item) == "table" and typeof(item.name) == "string"
		then item.name
		elseif kind then kind.name
		else "Box"
	local value = if typeof(item) == "table" and typeof(item.value) == "number"
		then item.value
		elseif kind then rollValue(kind, opts and opts.tier)
		else 10
	model:SetAttribute("LootId", id)
	model:SetAttribute("Value", value)
	model:SetAttribute(
		"Size",
		if kind then kind.size else (if typeof(item) == "table" and item.size then item.size else "M")
	)
	if opts and opts.house then
		model:SetAttribute("House", opts.house)
	end
	if gear then
		model:SetAttribute("GearId", gear.gear)
		model:SetAttribute("GearKind", gear.gearKind)
		model:SetAttribute("OwnerUserId", tonumber(gear.owner))
		model:SetAttribute("GearLent", if gear.lent == true then true else nil)
		CollectionService:AddTag(model, "CareerGear")
	end
	model:PivotTo(cf)
	addPrompt(model, handle)
	CollectionService:AddTag(model, TAG)
	CollectionService:AddTag(model, HOLD_TAG)
	local heist = if opts and opts.heist ~= nil then opts.heist else phase() == "Heist"
	model.Parent = (opts and opts.parent) or folder(if heist then "Heist" else "Base")
	return model
end

-- A rough fist-sized rock (two or three overlapping chunks), tagged holdable + "CareerRock".
function Loot.spawnRock(cf: CFrame, parent: Instance?): Model
	local model = Instance.new("Model")
	model.Name = "Rock"
	local tone = rng:NextNumber(0.85, 1.1)
	local col = Color3.new(0.42 * tone, 0.4 * tone, 0.37 * tone)
	local s = rng:NextNumber(0.75, 1.05)
	local handle = Instance.new("Part")
	handle.Size = Vector3.new(1.0, 0.75, 0.85) * s
	handle.CFrame = CFrame.new(0, 0.37 * s, 0)
		* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3))
	handle.Color = col
	handle.Material = Enum.Material.Slate
	handle.Parent = model
	for _ = 1, rng:NextInteger(1, 2) do
		local c = Instance.new("Part")
		c.Size = Vector3.new(rng:NextNumber(0.5, 0.8), rng:NextNumber(0.4, 0.6), rng:NextNumber(0.5, 0.75)) * s
		c.CFrame = handle.CFrame
			* CFrame.new(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.05, 0.15), rng:NextNumber(-0.2, 0.2))
			* CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
		c.Color = col:Lerp(Color3.new(0.3, 0.29, 0.27), rng:NextNumber(0, 0.4))
		c.Material = Enum.Material.Slate
		c.Parent = model
	end
	model.WorldPivot = CFrame.identity
	finish(model, handle)
	model:PivotTo(cf)
	CollectionService:AddTag(model, HOLD_TAG)
	CollectionService:AddTag(model, ROCK_TAG)
	model.Parent = parent or folder("Rocks")
	return model
end

-- How much a kind belongs in this kind of building.
local function placeWeight(k: Kind, place: string): number
	local w = if placeSet[k][place] then 1 else OFF_PLACE
	if k.boost and k.boost[place] then
		w *= k.boost[place]
	end
	if place == "Hood" and k.value >= 100 then
		w *= 0.25 -- (not much worth having in the hood)
	elseif (place == "Rich" or place == "Mansion") and k.value < 25 then
		w *= 0.35
	end
	return w
end

local function weighted(weights: { number }, total: number): Kind?
	local r = rng:NextNumber(0, total)
	for i, w in weights do
		r -= w
		if r <= 0 and w > 0 then
			return CATALOGUE[i]
		end
	end
	return nil
end

-- What Loot.pick draws from: each kind's weight (in the catalogue's order) for a room by its name
-- in a kind of building, and their sum. (Loot.odds: Career/LootAudit reads the same numbers.)
function Loot.odds(roomName: string?, houseKind: string?): ({ number }, number)
	if Places.ON then
		return Places.odds(roomName, houseKind) -- (the place's own stock: Career/LootPlaces)
	end
	local name = string.lower(roomName or "")
	local place = houseKind or "Home"
	local total = 0
	local weights = {}
	for i, k in CATALOGUE do
		local w = 0
		if not k.onlyPremium then
			w = k.weight * ANY_ROOM
			for _, tag in k.rooms do
				if string.find(name, tag, 1, true) then
					w = k.weight
					break
				end
			end
			w *= placeWeight(k, place)
		end
		weights[i] = w
		total += w
	end
	return weights, total
end

-- A weighted pick for a room by its name ("kitchen", "master bedroom", "garage"...) in a kind of
-- building (house.kind: "Home" by default).
function Loot.pick(roomName: string?, houseKind: string?): Kind
	local weights, total = Loot.odds(roomName, houseKind)
	return weighted(weights, total) or CATALOGUE[1]
end

-- What Loot.pickPremium draws from, as Loot.odds.
function Loot.premiumOdds(slot: string, houseKind: string?): ({ number }, number)
	if Places.ON then
		-- (a shop's safe holds its takings: Career/LootPlaces; a home's is as it was)
		local w, t = Places.premiumOdds(slot, houseKind)
		if w and t then
			return w, t
		end
	end
	local place = houseKind or "Home"
	local total = 0
	local weights = {}
	for i, k in CATALOGUE do
		local w = 0
		if k.premium and table.find(k.premium, slot) then
			w = k.weight * (if placeSet[k][place] then 1.6 else 1)
		end
		weights[i] = w
		total += w
	end
	return weights, total
end

-- A premium pick: `slot` "vault" | "evidence" | "safe", likelier what suits the building.
function Loot.pickPremium(slot: string, houseKind: string?): Kind
	local weights, total = Loot.premiumOdds(slot, houseKind)
	return weighted(weights, total) or byId.Cash
end

-- One premium thing (a safe's) at `cf`: { heist = true } plus opts.house / opts.tier / opts.kind.
function Loot.spawnPremium(slot: string, cf: CFrame, opts: { house: string?, tier: number?, kind: string? }?): Model
	local kind = Loot.pickPremium(slot, opts and opts.kind)
	return Loot.spawnAt(kind.id, cf, {
		heist = true,
		house = opts and opts.house,
		tier = opts and opts.tier,
	})
end

-- A room's loot spots, in order: each `{ cf, fill, weights, total }` (where; its chance of holding
-- something; the weights it's picked from, in the catalogue's order, and their sum). As it always
-- was: every spot of room.loot off the room's one list, at FILL (a vault's and an evidence room's
-- off the premium list, every spot full). With Career/LootPlaces on: each spot by what it stands
-- on. (Career/LootAudit reads the same list.)
function Loot.spotsOf(house: any, room: any): { any }
	-- (A place LootPlaces stocks whatever its switch says: the field, which has no old way.)
	if Places.ON or Places.OWN[house.kind] then
		return Places.spots(house, room, Loot.premiumOdds)
	end
	local place = if typeof(house.kind) == "string" then house.kind else "Home"
	local rname = string.lower(tostring(room.name or ""))
	-- (the mansion's vault and the station's evidence room: premium, and every spot full)
	local slot = if string.find(rname, "vault", 1, true)
		then "vault"
		elseif string.find(rname, "evidence", 1, true) then "evidence"
		else nil
	local weights, total
	if slot then
		weights, total = Loot.premiumOdds(slot, place)
	else
		weights, total = Loot.odds(room.name, place)
	end
	local list = {}
	for _, cf in room.loot or {} do
		if typeof(cf) == "CFrame" then
			table.insert(list, { cf = cf, fill = if slot then 1 else FILL, weights = weights, total = total })
		end
	end
	return list
end

-- Every place of a town that holds loot, in the order it's laid: its houses (out.Houses), then
-- the field (out.Field: Neighborhood/Field's FIELD_LOOT). (Career/LootAudit counts the same list.)
function Loot.places(out: any): { any }
	local list = {}
	if typeof(out) == "table" then
		for _, house in if typeof(out.Houses) == "table" then out.Houses else {} do
			table.insert(list, house)
		end
		if typeof(out.Field) == "table" then
			table.insert(list, out.Field)
		end
	end
	return list
end

-- Fills one place's loot spots, room by room. Returns how many items went down.
local function fill(house: any): number
	local items = 0
	local tier = Loot.tierOf(house)
	for _, room in house.rooms or {} do
		for _, s in Loot.spotsOf(house, room) do
			-- (the dice as they always fell: the spot's chance, the pick, then the slant)
			if rng:NextNumber() < s.fill then
				local kind = weighted(s.weights, s.total)
				if not kind and not Places.ON then
					kind = CATALOGUE[1]
				end
				if kind then
					-- (small things land at a slant; the big ones keep the spot's facing: off a wall)
					local at = if kind.size == "L" or s.straight
						then s.cf
						else s.cf * CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), 0)
					Loot.spawnAt(kind.id, at, { heist = true, house = house.id, tier = tier })
					items += 1
				end
			end
		end
	end
	return items
end

-- One more place in a town that's laid already (Career/Diner's debug word).
function Loot.fillHouse(house: any): number
	return fill(house)
end

-- Fill every house's room loot spots (Neighborhood's out.Houses) and lay out out.Rocks, then
-- the field's spots (out.Field). Returns how many items and rocks went down.
function Loot.spawnHeist(out: any): (number, number)
	Loot.town = out -- (the debug audit's: Career/LootAudit)
	Loot.clearHeist(true)
	local items, rocks = 0, 0
	for _, house in (out and out.Houses) or {} do
		items += fill(house)
	end
	-- Tools left lying in a house (house.spareTools: the abandoned house's crowbar, so nobody's
	-- boarded in): nobody's, so whoever picks one up has it (Storage.pickUpGear).
	for _, house in (out and out.Houses) or {} do
		for _, t in house.spareTools or {} do
			local gid = t.gear
			local kind = typeof(gid) == "string" and Shared.kitKind(gid)
			if kind and typeof(t.cf) == "CFrame" then
				local ok, err = pcall(Loot.spawnAt, {
					id = "Gear:" .. gid,
					name = Shared.kitName(gid),
					value = 0,
					size = "M",
					gear = gid,
					gearKind = kind,
					owner = 0,
				}, t.cf, { heist = true, house = house.id })
				if not ok then
					warn("[Loot] spare tool:", err)
				end
			end
		end
	end
	for _, cf in (out and out.Rocks) or {} do
		if typeof(cf) == "CFrame" then
			Loot.spawnRock(cf)
			rocks += 1
		end
	end
	-- The field by the lay-by (2026-12-16, Neighborhood/Field's FIELD_LOOT): off the same dice, in
	-- the same way, and last of all, so every draw before it falls as it did without it.
	if out and typeof(out.Field) == "table" then
		items += fill(out.Field)
	end
	return items, rocks
end

-- Morning: the heist's loot and rocks go, windows are glass again, bags and cars are emptied.
-- (The truck is A's: unload Storage.truckItems() first, then Storage.clearTruck().)
function Loot.clearHeist(keepBags: boolean?)
	Handling.releaseAll()
	local top = root and root:FindFirstChild("CareerLoot")
	for _, name in { "Heist", "Rocks" } do
		local f = top and top:FindFirstChild(name)
		if f then
			f:ClearAllChildren()
		end
	end
	Handling.resetWindows()
	if not keepBags then
		Storage.clearBags()
		Storage.clearCars()
	end
end

-- Every loot model at the base camp (the sell crate's candidates).
function Loot.atBase(): { Model }
	local list = {}
	for _, m in folder("Base"):GetChildren() do
		if m:IsA("Model") and CollectionService:HasTag(m, TAG) then
			table.insert(list, m)
		end
	end
	return list
end

-- Career's init hook: (Game, out, ctx) with ctx.root the night's folder. (Also takes (Game, root).)
-- Starts Storage and Handling too: they have no init of their own.
local inited = false
function Loot.init(game_: any, a: any, ctx: any)
	if inited then
		return
	end
	inited = true
	Game = game_
	root = if typeof(a) == "Instance" then a elseif typeof(ctx) == "table" then ctx.root else nil
	K = { Game = Game, root = root, Loot = Loot, Storage = Storage, Handling = Handling }
	Storage.setup(K)
	Handling.setup(K)
	task.spawn(buildIconModels)
	-- "Take" on a heist, "Carry" at the base camp.
	gs:GetAttributeChangedSignal("CareerPhase"):Connect(function()
		for _, m in CollectionService:GetTagged(TAG) do
			local h = m:IsA("Model") and m.PrimaryPart
			local p = h and h:FindFirstChild("TakePrompt")
			if p and p:IsA("ProximityPrompt") then
				refreshPrompt(p, m :: Model)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		Handling.releaseOf(player)
	end)
end

-- Studio helpers (Night.debug): `night loot [id|list|rock]` (in front of you), `night loot "audit ..."`
-- (what each place holds: Career/LootAudit), `night bag [fill|clear|Id,Id,...]`,
-- `night gallery [lit|dark|old] [Id,Id,...] | go | clear` (every kind at once: Career/LootGallery).
function Loot.debug(d: { [string]: any })
	d.gallery = function(player: Player, what: any, arg: any)
		return require(script.Parent.LootGallery).run(Loot, player, what, arg)
	end
	d.loot = function(player: Player, what: any)
		if typeof(what) == "string" and string.sub(what, 1, 5) == "audit" then
			-- `career loot "audit [<id> | kinds <kind>]"`: what each place holds (Career/LootAudit)
			return require(script.Parent.LootAudit).run(Loot, Loot.town, string.sub(what, 6))
		end
		if what == "list" then
			local rows = {}
			for _, k in CATALOGUE do
				table.insert(rows, string.format("%s %s %d %s", k.id, k.size, k.value, k.store or ""))
			end
			return table.concat(rows, " | ")
		end
		local c = player.Character
		local at = c and c:GetPivot()
		if not at then
			return "no character"
		end
		local front = at * CFrame.new(0, -3, -4)
		if what == "rock" then
			Loot.spawnRock(front)
			return "rock"
		end
		local id = if typeof(what) == "string" and byId[what] then what else Loot.pick(nil).id
		local m = Loot.spawnAt(id, front)
		return string.format("%s %d", m.Name, m:GetAttribute("Value"))
	end
	d.bag = function(player: Player, what: any)
		if what == "fill" then
			for _ = 1, 60 do
				local kind = Loot.pick(nil)
				if kind.size ~= "L" and not Storage.addToBag(player, Loot.entryFor(kind)) then
					break
				end
			end
		elseif what == "clear" then
			Storage.clearBag(player)
		elseif typeof(what) == "string" then
			-- `bag Id,Id,...`: those kinds, in order (what fits)
			for id in string.gmatch(what, "[^,%s]+") do
				local kind = byId[id]
				if kind then
					Storage.addToBag(player, Loot.entryFor(kind))
				end
			end
		end
		return player:GetAttribute("Bag")
	end
end

return Loot
