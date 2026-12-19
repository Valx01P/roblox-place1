-- ModuleScript → Server.Nights.Career.LootPlaces
-- What each place holds, by the place (2026-12-15, the owner: "also dont be lazy dude, why does the
-- gas station just have money on the shelves lol, try to make loot realistic, i mean, with a house
-- or mansion that might make some sense, but the gas station? i need an audit to make sure the
-- loot makes sense"). The switch is Shared.Nights.Career's LOOT_REALISTIC (here: Places.ON).
--
-- Off, nothing here is used: Career/Loot fills every spot of a room from one weighted list, as it
-- did (a kind out of its room at a fifth of its weight, out of its kind of place at 3%). But for
-- the field by the lay-by (Places.OWN: the Farm rules below, 2026-12-16): it never held loot
-- before, so it has no old way to go back to, and is stocked from here either way.
--
-- On, Career/Loot asks here what a spot can hold (Places.spots), and a spot knows what it is on:
--   • A shop, the station and the mansion's show rooms are stocked by hand (RULES): each fixture
--     of each room has its own list. Shelves and cases hold the goods the place sells; its money
--     is the till on the counter (always there, in place of the dressing register), the cash box
--     and the envelope on the back office desk, and the safe's takings (SAFES).
--   • Everywhere else (homes, the apartments, the abandoned house, the mansion's lived-in rooms) a
--     kind turns up only in the kind of place it belongs to and only in a room it belongs in (a few
--     pocket things anywhere: a wallet, a phone), and only on a piece it could be on: nothing hard
--     on a sofa or a bed, money in the bedroom and the study and not on the dining table, a
--     television on its stand, the heavy things on the floor by a wall.
--   • What a spot stands on: the builder's mark (LandmarkKit's Kit.mark: "shelf", "cooler",
--     "register"), else the piece of furniture that made it (Furniture.spotOn: "nightstand",
--     "tvstand/big"), else "floor" (a room's bare floor by the wall) or "top".
--   • New kinds (KINDS) join the catalogue: the goods and the money the places lacked. Their looks
--     are Career/LootLooks/Goods. No tobacco, alcohol or lottery tickets (docs/CAREER.md, "No
--     regulated content").
--   • Money: every place is tuned to pay about what it paid (Career/LootAudit measures it:
--     `night career loot "audit"`), so docs/CAREER.md's prices stand.
--
-- Nothing here draws dice: Career/Loot draws, in the order it always did.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Places = {}

Places.ON = Shared.LootRealistic == true

local V = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal

type Stock = { [string]: number } -- a kind's id → its weight
type Rule = { room: string, on: string?, fill: number?, straight: boolean?, stock: Stock }

local function set(list: { string }): { [string]: boolean }
	local s = {}
	for _, id in list do
		s[id] = true
	end
	return s
end

-- New kinds ---------------------------------------------------------------------------------------

-- A plain box of a part (a kind's fallback build: its look is Career/LootLooks/Goods).
local function p(sx: number, sy: number, sz: number, py: number, c: Color3, m: Enum.Material?): any
	return { s = V(sx, sy, sz), p = V(0, py, 0), c = c, m = m or SMOOTH }
end

-- (`weight` and `rooms` are for homes; a shop takes a kind by its RULES. Values are before the
-- place's tier, like the catalogue's.)
local KINDS: { any } = {
	{
		id = "PhoneCharger",
		name = "Phone charger",
		value = 20,
		size = "S",
		weight = 3,
		rooms = { "bed", "living", "office", "kitchen" },
		places = { "Home", "Apartment", "Hood", "Party" },
		parts = { p(0.5, 0.7, 0.12, 0.35, rgb(232, 232, 228)), p(0.2, 0.2, 0.14, 0.4, rgb(40, 42, 48)) },
	},
	{
		id = "ToolSet",
		name = "Socket set",
		value = 45,
		size = "S",
		weight = 3,
		rooms = { "garage", "shed", "basement" },
		places = { "Home", "Rich", "Hood" },
		parts = { p(1.1, 0.28, 0.7, 0.14, rgb(34, 60, 110)), p(0.3, 0.06, 0.1, 0.3, rgb(30, 30, 34)) },
	},
	{
		id = "JumperCables",
		name = "Jumper cables",
		value = 28,
		size = "S",
		weight = 2,
		rooms = { "garage", "shed" },
		places = { "Home", "Rich", "Hood" },
		parts = { p(0.8, 0.3, 0.8, 0.15, rgb(30, 30, 34)), p(0.3, 0.16, 0.12, 0.36, rgb(190, 40, 36)) },
	},
	{
		id = "SportsDrinks",
		name = "Sports drinks",
		value = 12,
		size = "S",
		weight = 3,
		rooms = { "kitchen" },
		places = { "Home", "Party", "Apartment" },
		parts = { p(0.9, 0.7, 0.6, 0.35, rgb(60, 130, 210)), p(0.92, 0.2, 0.62, 0.4, rgb(236, 236, 232)) },
	},
	{
		id = "CashBox",
		name = "Cash box",
		value = 130,
		size = "S",
		weight = 1.5,
		rooms = { "office", "study", "closet" },
		places = { "Home", "Rich", "Mansion" },
		parts = {
			p(0.9, 0.36, 0.64, 0.18, rgb(120, 34, 34), METAL),
			p(0.3, 0.05, 0.08, 0.4, rgb(180, 182, 188), METAL),
		},
	},
	{
		id = "DepositBag",
		name = "Deposit bag",
		value = 140,
		size = "S",
		weight = 0, -- (a shop's safe and its office only)
		rooms = {},
		places = {},
		parts = { p(0.9, 0.22, 0.56, 0.11, rgb(38, 62, 104)), p(0.86, 0.03, 0.04, 0.235, rgb(196, 170, 96), METAL) },
	},
	{
		id = "CashEnvelope",
		name = "Cash envelope",
		value = 55,
		size = "S",
		weight = 3,
		rooms = { "bed", "office", "study" },
		places = { "Home", "Rich", "Apartment", "Party", "Mansion" },
		parts = { p(0.7, 0.06, 0.38, 0.03, rgb(206, 180, 130)), p(0.5, 0.04, 0.24, 0.07, rgb(120, 160, 110)) },
	},
	{
		id = "Sweater",
		name = "Knit sweater",
		value = 45,
		size = "S",
		weight = 3,
		rooms = { "closet", "bed" },
		places = { "Home", "Rich", "Mansion" },
		parts = { p(1.0, 0.3, 0.8, 0.15, rgb(150, 60, 56), Enum.Material.Fabric) },
	},
	{
		id = "RingTray",
		name = "Tray of rings",
		value = 260,
		size = "S",
		weight = 0, -- (the jeweller's cases only)
		rooms = {},
		places = {},
		parts = { p(0.9, 0.12, 0.6, 0.06, rgb(30, 30, 44)), p(0.6, 0.06, 0.1, 0.15, rgb(206, 170, 88), METAL) },
	},
	{
		id = "PoliceRadio",
		name = "Police radio",
		value = 45,
		size = "S",
		weight = 0, -- (the station only: this and the four below)
		rooms = {},
		places = {},
		parts = { p(0.3, 0.7, 0.2, 0.35, rgb(28, 28, 32)), p(0.06, 0.5, 0.06, 0.95, rgb(20, 20, 22)) },
	},
	{
		id = "Handcuffs",
		name = "Handcuffs",
		value = 25,
		size = "S",
		weight = 0,
		rooms = {},
		places = {},
		parts = { p(0.7, 0.06, 0.36, 0.03, rgb(176, 178, 184), METAL) },
	},
	{
		id = "BodyArmor",
		name = "Body armor",
		value = 120,
		size = "M",
		weight = 0,
		rooms = {},
		places = {},
		parts = { p(1.3, 1.5, 0.5, 0.75, rgb(26, 28, 34), Enum.Material.Fabric) },
	},
	{
		id = "RiotHelmet",
		name = "Riot helmet",
		value = 70,
		size = "M",
		weight = 0,
		rooms = {},
		places = {},
		parts = {
			p(1.0, 0.9, 1.1, 0.45, rgb(30, 34, 44)),
			p(0.9, 0.4, 0.1, 0.5, rgb(170, 190, 200), Enum.Material.Glass),
		},
	},
	{
		id = "RiotShield",
		name = "Riot shield",
		value = 220,
		size = "L",
		weight = 0,
		rooms = {},
		places = {},
		parts = { p(2.0, 3.4, 0.2, 1.7, rgb(170, 190, 200), Enum.Material.Glass) },
	},
	-- The research lab's own (Neighborhood/Lab; their looks are Career/LootLooks/Lab): found
	-- nowhere else, by the "Lab" rules only.
	{
		id = "ServerBlade",
		name = "Server blade",
		value = 170,
		size = "M",
		weight = 0,
		rooms = {},
		places = {},
		parts = { p(1.5, 0.22, 2.0, 0.11, rgb(52, 56, 62), METAL), p(1.4, 0.16, 0.04, 0.11, rgb(80, 220, 130)) },
	},
	{
		id = "ResearchDrive",
		name = "Research drive",
		value = 200,
		size = "S",
		weight = 0,
		rooms = {},
		places = {},
		parts = { p(0.6, 0.2, 0.9, 0.1, rgb(190, 194, 198), METAL), p(0.3, 0.03, 0.06, 0.2, rgb(80, 210, 240)) },
	},
	{
		id = "SampleCase",
		name = "Sample case",
		value = 180,
		size = "M",
		weight = 0,
		rooms = {},
		places = {},
		parts = { p(1.3, 0.8, 0.6, 0.4, rgb(196, 200, 204), METAL), p(0.5, 0.1, 0.1, 0.85, rgb(40, 42, 48)) },
	},
	{
		id = "PowerCell",
		name = "Prototype power cell",
		value = 340,
		size = "M",
		weight = 0,
		rooms = {},
		places = {},
		parts = { p(0.7, 1.3, 0.7, 0.65, rgb(60, 64, 70), METAL), p(0.5, 0.7, 0.72, 0.65, rgb(90, 220, 255)) },
	},
	{
		id = "Prototype",
		name = "Experimental device",
		value = 560,
		size = "L",
		weight = 0,
		rooms = {},
		places = {},
		parts = { p(1.6, 0.9, 1.0, 0.45, rgb(206, 210, 214), METAL), p(0.6, 0.3, 0.6, 1.05, rgb(120, 226, 255)) },
	},
}

-- What an old kind is worth instead. The till: with the money in it and nowhere else, it's the
-- day's takings (it was $70 before the tier: $28 at the gas station, less than a phone).
local VALUES: { [string]: number } = {
	Till = 220,
}

-- Where an old kind belongs in a home instead of the catalogue's rooms.
local HOME_ROOMS: { [string]: { string } } = {
	Cash = { "bed", "office", "study" }, -- (was also the kitchen and the den)
	MokaPot = { "kitchen", "dining" }, -- (was also the cellar: it took the wine's row)
	Batteries = { "kitchen", "garage", "office" }, -- (was "counter", "living")
	MotorOil = { "garage", "shed" },
	Teddy = { "kid", "nursery" }, -- (was also any bedroom)
	MirrorBall = { "party", "living", "den" }, -- (was also the dining room)
	Safe = { "office", "study", "closet", "garage", "basement" },
	Extinguisher = { "kitchen", "garage", "basement" },
	Cooler = { "garage", "shed", "basement", "storage" },
	OldBooks = { "study", "office", "living", "den", "attic", "storage" },
	OldRadio = { "kitchen", "living", "garage", "bed", "attic" },
}

-- A room by another name: what its name is read as (the first that's found in it).
local ALIAS: { { string } } = {
	{ "front room", "living kitchen" }, -- (a small house's one room downstairs)
	{ "sitting room", "living den" },
	{ "rec room", "den living" },
	{ "dressing room", "closet" },
	{ "security room", "office" },
	{ "stair room", "attic" }, -- (the abandoned house's: boxes and a sewing table)
	{ "gallery", "hall" },
	{ "landing", "hall" },
	{ "foyer", "hall" },
	{ "lobby", "hall" },
	{ "back bedroom", "bed kid" }, -- (the furnisher's kid's room)
	{ "nursery", "nursery kid" },
	{ "parlor", "parlor living" },
	{ "basement storage", "storage basement garage" },
}

-- Pocket things: left anywhere in a home (the rest only in their rooms).
local POCKET = set({
	"Wallet",
	"Phone",
	"LooseCash",
	"Purse",
	"Sunglasses",
	"Earbuds",
	"BurnerPhone",
	"DebitCard",
	"GoldCard",
	"PlatinumCard",
	"BlackCard",
})
local POCKET_SHARE = 0.15 -- (of its weight, out of its rooms)

-- Soft seats and beds hold only what gets left on one.
local SOFT = set({ "sofa", "armchair", "bed", "pooltable" })
local SOFT_OK = set({
	"Wallet",
	"Phone",
	"Tablet",
	"Headphones",
	"Laptop",
	"Console",
	"Camera",
	"Teddy",
	"Basketball",
	"Handbag",
	"Purse",
	"DesignerJacket",
	"Dress",
	"Sweater",
	"Heels",
	"Sneakers",
	"Sunglasses",
	"Earbuds",
	"BurnerPhone",
	"LooseCash",
	"VRHeadset",
	"OldBooks",
	"Guitar",
	"PhoneCharger",
	"DebitCard",
	"GoldCard",
	"PlatinumCard",
	"BlackCard",
})
-- Money is kept, not left out: on these pieces only (a jar or a tin also on the kitchen counter).
local MONEY = set({ "Cash", "CashStack", "CashEnvelope", "CashBox", "CashTin", "CoinJar", "GoldBar" })
local MONEY_ON = set({ "nightstand", "dresser", "desk", "vanity", "hutch", "bookshelf", "shelfrack", "buffet", "top" })
local JAR = set({ "CashTin", "CoinJar" })
-- Kitchen things stay on the kitchen's own pieces (a small house's front room is both a kitchen
-- and a living room: no toaster on the coffee table), the appliances on its worktops.
local KITCHEN = set({ "Toaster", "Microwave", "MokaPot", "Silverware", "SilverTeaSet", "Extinguisher" })
local KITCHEN_ON = set({ "counter", "diningtable", "hutch", "buffet", "shelfrack", "workbench", "boxes", "top" })
local APPLIANCE = set({ "Toaster", "Microwave" })
-- The heavy things (size L) stand on the floor by a wall; these few sit on a top.
local TOP_L = set({ "Monitor", "DJDeck", "Gramophone", "CashBag" })
local NOT_FLOOR = set({ "Monitor", "DJDeck", "TV" }) -- (the television: on its stand)
-- Smaller things that can stand on the floor by a wall or on a rack's bottom shelf.
local FLOOR_OK = set({
	"Toolbox",
	"Cooler",
	"Speaker",
	"OldBooks",
	"Basketball",
	"Extinguisher",
	"Vase",
	"OldRadio",
	"Drill",
	"ToolSet",
	"JumperCables",
	"MotorOil",
})
local LOW = set({ "shelfrack/big", "workbench/big" }) -- (a rack's bottom shelf: as the floor)
-- In the abandoned house the big things lie where they were left (a portrait on the mantel, a
-- gramophone on a sheeted table): it has no bare floor spots.
local LOOSE_L = set({ "Abandoned" })
-- A piece made for one thing: what stands on it, × the kind's weight (any room).
local MADE_FOR: { [string]: Stock } = {
	["tvstand/big"] = { TV = 2.4, Console = 0.5, Speaker = 0.4, RecordPlayer = 0.4, Projector = 0.4, OldRadio = 0.4 },
	djtable = { DJDeck = 3, Laptop = 0.4, Headphones = 0.6, Speaker = 0.4, MirrorBall = 0.4 },
}

-- A spot's chance of holding something, where no rule says (Career/Loot's FILL is 0.8).
local FILL = 0.8
local FILLS: { [string]: number } = {
	floor = 0.65,
	["shelfrack/big"] = 0.5,
	["workbench/big"] = 0.5,
	["tvstand/big"] = 0.6,
}
-- A furnished room's bare-floor and bottom-shelf spots the builder kept apart (room.big, not in
-- room.loot): in these places they're spots too, so the big things have a floor to stand on.
-- (A television stand is a spot everywhere.)
local FLOORS = set({ "Mansion", "Police", "Casino" })
-- × every unruled spot's chance in a kind of place: what keeps the place paying what it paid
-- (Career/LootAudit). The audit's "tune" sets one for a look without a restart.
Places.TUNE = { Home = 1.08, Party = 1.15, Apartment = 0.94 } :: { [string]: number }

-- THE SWITCH (2026-12-18, the owner: "the houses should have better loot, like is everyone in
-- the town broke?"). What the places people live in hold (RICH.Places: a home, a hood house, an
-- apartment, the party house, a rich house; not a shop, the station, the mansion, the abandoned
-- house or the field), four ways, all in RICH below:
--   Weight   × a kind's weight there: jewellery, money and electronics turn up more often (and
--            the little safe, the loot kind), the cheapest things less.
--   Also     kinds that were never found there now are, at this share of their weight: rings,
--            bracelets, earrings and a gold chain, a stack of cash; and the rare finds, a luxury
--            watch, loose diamonds, a gold bar.
--   Tune     Places.TUNE's numbers instead: fewer bare spots.
--   Worth    × the place's tier (Career/Loot's tierOf: what a piece is worth there, and what a
--            rich house's safe spills): a rich house stays clearly richer than a home.
-- Measured by Career/LootAudit on seeds 101 and 103 (`night career loot audit`): a home's
-- expected take about 1.7 times what it was. No dice are drawn that weren't.
-- `false`: every weight, place, chance and tier as they were on 2026-12-17.
local RICHER_HOMES = true
local RICH = {
	Places = set({ "Home", "Hood", "Apartment", "Party", "Rich" }),
	Weight = {
		-- jewellery
		JewelryBox = 4,
		Pearls = 3,
		Watch = 2.5,
		Smartwatch = 2,
		Ring = 1.5,
		Diamonds = 1.5,
		LuxWatch = 1.5,
		-- money
		Cash = 4,
		CashEnvelope = 4,
		CashBox = 5,
		CashStack = 2,
		GoldBar = 1.5,
		CoinJar = 1.5,
		Safe = 5,
		-- electronics
		Laptop = 2.2,
		Console = 2,
		Tablet = 2,
		Phone = 1.6,
		TV = 1.8,
		GamingPC = 2,
		VRHeadset = 2,
		Drone = 2,
		Monitor = 1.6,
		-- the good furniture
		Painting = 1.3,
		Vase = 1.3,
		Guitar = 1.3,
		Mirror = 1.3,
		-- the cheapest things
		OldRadio = 0.4,
		LooseCash = 0.5,
		Snacks = 0.4,
		SportsDrinks = 0.4,
		Extinguisher = 0.4,
		OldBooks = 0.5,
		Basketball = 0.5,
		MotorOil = 0.5,
		Wallet = 0.7,
		Sneakers = 0.6,
		PhoneCharger = 0.6,
		Teddy = 0.6,
		MokaPot = 0.7,
		Lamp = 0.7,
		Perfume = 0.8,
	} :: { [string]: number },
	Also = {
		Ring = { Home = 0.35, Apartment = 0.35, Party = 0.3, Hood = 0.15 },
		Bracelet = { Home = 0.35, Apartment = 0.35, Party = 0.3, Hood = 0.15 },
		Earrings = { Home = 0.35, Apartment = 0.35, Party = 0.3, Hood = 0.15 },
		GoldChain = { Home = 0.3, Apartment = 0.3, Hood = 0.3 },
		CashStack = { Home = 0.35, Apartment = 0.3, Party = 0.3 },
		LuxWatch = { Home = 0.2, Apartment = 0.15, Party = 0.15 },
		Diamonds = { Home = 0.12, Apartment = 0.1 },
		GoldBar = { Home = 0.12, Apartment = 0.1 },
	} :: { [string]: { [string]: number } },
	-- (Where one of those is kept in a home, where the catalogue's rooms are a mansion's.)
	Rooms = {
		CashStack = { "bed", "office", "study" },
		GoldBar = { "bed", "office", "study", "vault" },
	} :: { [string]: { string } },
	Tune = { Home = 1.2, Party = 1.2, Apartment = 1.05, Hood = 1.1, Rich = 1.1 } :: { [string]: number },
	Worth = { Home = 1.2, Hood = 1.2, Apartment = 1.2, Party = 1.2, Rich = 1.3 } :: { [string]: number },
}
Places.RICHER = Places.ON and RICHER_HOMES
if Places.RICHER then
	Places.TUNE = table.clone(RICH.Tune)
end

-- × a place's tier (Career/Loot's tierOf). 1 with the switch off, and for every other place.
function Places.worth(place: any): number
	return if Places.RICHER and typeof(place) == "string" then RICH.Worth[place] or 1 else 1
end
-- A floor spot few kinds can stand on is mostly bare (× its chance, by how many kinds: a kitchen's
-- two floor spots don't both hold a fire extinguisher).
local FEW = { 0.4, 0.7 }

-- The places' own stock ---------------------------------------------------------------------------

-- What a shop's back-office desk holds: the float, the day's envelope, the owner's own things.
local OFFICE: Stock = { CashBox = 3, CashEnvelope = 3, Laptop = 2, Phone = 2, Tablet = 1 }
local TILL: Stock = { Till = 1 }
-- What's kept up on the lean-to's roof (the Farm rules): a cash box, the best thing in the
-- field. (The box is one of the new kinds above: with the switch off there's none, so a tin.)
local STASH: Stock = if Places.ON then { CashBox = 1 } else { CashTin = 1 }

-- The first rule whose `room` is in the room's name and whose `on` is the spot's (none: any spot)
-- stocks the spot. `fill`: its chance (0.8). `straight`: the thing keeps the spot's facing.
local RULES: { [string]: { Rule } } = {
	GasStation = {
		-- (the gondolas: snacks and car things; the coolers: drinks; the coffee counter)
		{
			room = "aisles",
			on = "shelf",
			stock = { Snacks = 9, Batteries = 5, MotorOil = 5, PhoneCharger = 4, ToolSet = 2, JumperCables = 2 },
		},
		{ room = "aisles", on = "cooler", stock = { EnergyDrinks = 5, SportsDrinks = 5 } },
		{ room = "aisles", stock = { Snacks = 3, EnergyDrinks = 1 } },
		-- (the till; the impulse buys by it; what's kept behind the counter)
		{ room = "counter", on = "register", fill = 1, straight = true, stock = TILL },
		{
			room = "counter",
			on = "behind",
			stock = { BurnerPhone = 5, GiftCards = 4, PhoneCharger = 3, Batteries = 2 },
		},
		{ room = "counter", stock = { GiftCards = 5, PhoneCharger = 3, Batteries = 2, Snacks = 2 } },
		-- (the back room: cases of stock on the racks, the office desk)
		{
			room = "back room",
			on = "desk",
			stock = { CashBox = 3, CashEnvelope = 3, LooseCash = 3, Phone = 2, Wallet = 2 },
		},
		{
			room = "back room",
			stock = {
				Snacks = 6,
				EnergyDrinks = 4,
				SportsDrinks = 4,
				MotorOil = 5,
				Batteries = 3,
				ToolSet = 2,
				JumperCables = 2,
			},
		},
	},
	Boutique = {
		{ room = "shop floor", stock = { Sweater = 6, DesignerJacket = 3 } }, -- (the knitwear tables)
		{ room = "handbag", stock = { Handbag = 6, Purse = 4 } },
		{ room = "shoe", stock = { Heels = 6, Sneakers = 4 } },
		{ room = "fitting", stock = { Dress = 5, DesignerJacket = 4, Sweater = 2 } },
		{ room = "display case", stock = { LuxWatch = 3, Watch = 4, Smartwatch = 3, Sunglasses = 5, Perfume = 5 } },
		{ room = "counter", on = "register", fill = 1, straight = true, stock = TILL },
		{ room = "counter", stock = { Perfume = 4, Sunglasses = 3, Purse = 2 } },
		{ room = "stock room", on = "desk", stock = OFFICE },
		{
			room = "stock room",
			stock = {
				Handbag = 3,
				Purse = 3,
				Heels = 4,
				Sneakers = 4,
				Sweater = 4,
				Dress = 3,
				DesignerJacket = 3,
				Perfume = 3,
				Sunglasses = 3,
			},
		},
	},
	-- (Neighborhood/Bank, 2026-12-18: the tellers' drawers hold a till's worth each; the vault
	-- holds far more: duffels on the cart and the shelves' low deck, banded stacks and bars on
	-- the table and the shelves, and on the ledges what people keep in a safe-deposit box.)
	Bank = {
		{ room = "teller", on = "drawer", fill = 1, stock = { Cash = 5, CashStack = 3, DepositBag = 3 } },
		{ room = "teller", stock = { Cash = 4, CashEnvelope = 3, DepositBag = 2 } },
		{ room = "banking hall", stock = { CashEnvelope = 3, Laptop = 2, Phone = 2, Tablet = 1, Wallet = 2 } },
		{ room = "back office", stock = OFFICE },
		-- (Neighborhood/BankCompound's rooms: the managers' gallery, the security room, the gate's hut)
		{ room = "gallery", stock = OFFICE },
		{ room = "security room", stock = { Phone = 3, Wallet = 3, Laptop = 2, Tablet = 1, CashEnvelope = 2 } },
		{ room = "guard hut", stock = { Phone = 3, Wallet = 3, CashEnvelope = 1 } },
		{ room = "counting", on = "table", fill = 1, stock = { CashStack = 5, DepositBag = 4, Cash = 3 } },
		{ room = "counting", stock = { DepositBag = 5, CashStack = 2, Cash = 3, CashEnvelope = 2 } },
		{ room = "vault", on = "cart", fill = 1, straight = true, stock = { CashBag = 1 } },
		{ room = "vault", on = "duffel", fill = 1, straight = true, stock = { CashBag = 1 } },
		{ room = "vault", on = "table", fill = 1, stock = { CashStack = 6, GoldBar = 3 } },
		{
			room = "vault",
			on = "boxes",
			fill = 0.85,
			stock = {
				JewelryBox = 4,
				Ring = 3,
				Pearls = 2,
				LuxWatch = 2,
				Watch = 2,
				GoldChain = 2,
				Diamonds = 1,
				CashEnvelope = 3,
				GoldBar = 1,
			},
		},
		{ room = "vault", fill = 1, stock = { CashStack = 6, GoldBar = 3, DepositBag = 2 } },
	},
	JewelryStore = {
		{
			room = "display cases",
			stock = {
				Ring = 7,
				Bracelet = 6,
				Earrings = 7,
				Pearls = 3,
				GoldChain = 4,
				Diamonds = 2,
				Watch = 4,
				LuxWatch = 2,
				RingTray = 2,
			},
		},
		{ room = "counter", on = "register", fill = 1, straight = true, stock = TILL },
		{ room = "counter", stock = { JewelryBox = 3, Watch = 2, Bracelet = 2 } },
		-- (the stock room: boxed pieces on the rack and the cabinet, repairs on the bench)
		{
			room = "stock room",
			on = "workbench",
			stock = { Ring = 3, Watch = 3, Earrings = 2, Bracelet = 2, GoldChain = 2 },
		},
		{ room = "stock room", stock = { JewelryBox = 4, Watch = 2, Pearls = 1 } },
		{ room = "back office", stock = OFFICE },
	},
	TechShop = {
		{
			room = "sales floor",
			on = "table",
			stock = {
				Phone = 5,
				BoxedPhone = 5,
				Tablet = 5,
				Laptop = 5,
				Smartwatch = 4,
				Earbuds = 4,
				Headphones = 4,
				Camera = 4,
				Console = 3,
				VRHeadset = 3,
				Drone = 3,
				Speaker = 2,
			},
		},
		{
			room = "sales floor",
			on = "wall",
			stock = {
				Laptop = 4,
				Monitor = 4,
				Projector = 3,
				GraphicsCard = 3,
				Speaker = 3,
				Console = 3,
				Camera = 2,
				GamingPC = 2,
			},
		},
		{ room = "sales floor", on = "tvbench", fill = 0.6, stock = { TV = 6, Monitor = 2 } },
		{
			room = "sales floor",
			on = "case",
			stock = { BoxedPhone = 4, Smartwatch = 4, GraphicsCard = 3, Earbuds = 3, Camera = 3 },
		},
		{ room = "sales floor", on = "register", fill = 1, straight = true, stock = TILL },
		{ room = "sales floor", stock = { PhoneCharger = 4, Earbuds = 2, GiftCards = 2, Batteries = 2 } }, -- (the checkout)
		-- (the stock room: boxed stock on the racks, the big boxes on the bottom shelves and pallets)
		{ room = "stock room", on = "duffel", fill = 0.4, stock = { TV = 4, GamingPC = 4, Monitor = 3 } },
		{ room = "stock room", on = "pallet", fill = 0.4, stock = { TV = 4, GamingPC = 3, Console = 2 } },
		{
			room = "stock room",
			stock = {
				BoxedPhone = 5,
				Laptop = 4,
				Console = 4,
				Tablet = 4,
				GraphicsCard = 3,
				Headphones = 3,
				PhoneCharger = 3,
				Camera = 2,
				Drone = 2,
			},
		},
		{ room = "back office", stock = OFFICE },
	},
	Police = {
		{ room = "lobby", stock = { PoliceRadio = 4, Phone = 3, Headphones = 1, Handcuffs = 1 } }, -- (the front desk)
		{
			room = "chief",
			stock = {
				Laptop = 5,
				Phone = 3,
				Tablet = 2,
				Watch = 2,
				Lamp = 2,
				Globe = 2,
				OldBooks = 3,
				Camera = 2,
				PoliceRadio = 2,
				Wallet = 2,
				Monitor = 2,
			},
		},
		{
			room = "offices",
			stock = {
				Laptop = 5,
				Phone = 4,
				Tablet = 3,
				Monitor = 3,
				PoliceRadio = 4,
				Handcuffs = 2,
				Wallet = 2,
				Headphones = 2,
				Camera = 2,
			},
		},
		-- (the benches by the lockers: what an officer changed out of, and kit)
		{
			room = "locker",
			stock = {
				Wallet = 4,
				Phone = 4,
				Watch = 2,
				Sneakers = 3,
				Handcuffs = 4,
				PoliceRadio = 4,
				Headphones = 2,
				Sunglasses = 3,
				BodyArmor = 3,
				RiotHelmet = 2,
			},
		},
		-- (the ready room: the kit on its rack and by the wall, the break table)
		{ room = "ready", on = "floor", fill = 0.6, straight = true, stock = { RiotShield = 1 } },
		{ room = "ready", on = "duffel", fill = 0.5, stock = { BodyArmor = 3, RiotHelmet = 2, Toolbox = 1 } },
		{ room = "ready", on = "sofa", stock = { Phone = 4, Wallet = 3, Headphones = 2, Tablet = 2, PoliceRadio = 2 } },
		{
			room = "ready",
			on = "shelfrack",
			stock = { BodyArmor = 4, RiotHelmet = 4, PoliceRadio = 3, Handcuffs = 3, Extinguisher = 1 },
		},
		{ room = "ready", on = "boxes", stock = { BodyArmor = 3, RiotHelmet = 3, PoliceRadio = 2, Handcuffs = 2 } },
		{
			room = "ready",
			stock = {
				Phone = 4,
				Wallet = 3,
				PoliceRadio = 4,
				Headphones = 2,
				Tablet = 2,
				Laptop = 2,
				Snacks = 3,
				EnergyDrinks = 3,
				MokaPot = 2,
			},
		},
		-- (the evidence room: what was seized, boxed and bagged; the big bags on the bottom shelves)
		{ room = "evidence", on = "duffel", fill = 1, stock = { CashBag = 2, EvidenceBox = 6 } },
		{
			room = "evidence",
			fill = 1,
			stock = {
				EvidenceBox = 6,
				CashStack = 3,
				GoldChain = 3,
				CashEnvelope = 3,
				BurnerPhone = 2,
				Phone = 2,
				Watch = 1,
				Ring = 1,
			},
		},
	},
	Mansion = {
		-- (the pedestals of the hall, the gallery and the vault: the show pieces)
		{ room = "vault", on = "pedestal", fill = 1, straight = true, stock = { Statue = 3, RareVase = 2 } },
		{ room = "vault", on = "duffel", fill = 1, straight = true, stock = { CashBag = 3, FineArt = 2 } },
		{
			room = "vault",
			fill = 1,
			stock = { Ring = 5, GoldBar = 5, CashStack = 5, LuxWatch = 4, Diamonds = 4, Pearls = 3 },
		},
		{
			room = "hall",
			on = "pedestal",
			straight = true,
			stock = { Statue = 4, RareVase = 3, Vase = 4, Candelabra = 2, AntiqueClock = 2, CrystalBowl = 2 },
		},
		{
			room = "dressing",
			stock = {
				Handbag = 5,
				Heels = 5,
				Dress = 4,
				DesignerJacket = 4,
				Sweater = 3,
				Sunglasses = 3,
				Purse = 3,
				Perfume = 3,
				JewelryBox = 4,
				Ring = 3,
				Bracelet = 3,
				Earrings = 3,
				Pearls = 2,
				LuxWatch = 2,
			},
		},
		-- (the cellar's cabinets: the house's silver and crystal, put away)
		{
			room = "cellar",
			stock = {
				Silverware = 4,
				SilverTeaSet = 4,
				CrystalBowl = 4,
				Candelabra = 3,
				AntiqueClock = 3,
				OldBooks = 2,
				Lamp = 2,
				Toolbox = 2,
				Cooler = 1,
			},
		},
		{
			room = "basement storage",
			on = "duffel",
			fill = 0.5,
			stock = { Painting = 2, Toolbox = 3, Cooler = 2, Speaker = 2 },
		},
		{
			room = "basement storage",
			stock = {
				Toolbox = 4,
				Drill = 4,
				ToolSet = 3,
				JumperCables = 2,
				Projector = 2,
				Speaker = 2,
				Drone = 2,
				OldBooks = 2,
				Lamp = 2,
				Extinguisher = 1,
			},
		},
		{ room = "security", stock = { Laptop = 4, Tablet = 3, Phone = 3, Camera = 3, Headphones = 2 } },
	},
	-- The burger place (2026-12-18, Neighborhood/BurgerPlace): its money is its two registers
	-- (the counter's and the pick-up window's, always there) and the safe's takings; a tip or a
	-- phone left on the counter now and then, and soft drinks and snacks on the kitchen's rack.
	BurgerPlace = {
		{ room = "counter", on = "register", fill = 1, straight = true, stock = TILL },
		{ room = "counter", fill = 0.4, stock = { LooseCash = 4, Phone = 1, Wallet = 1 } },
		{ room = "kitchen", on = "register", fill = 1, straight = true, stock = TILL },
		{ room = "kitchen", stock = { SportsDrinks = 5, EnergyDrinks = 4, Snacks = 3 } },
	},
	-- The car dealership (2026-12-18, Neighborhood/Dealership): no till. What a sales floor has
	-- on its desks, the manager's desk as a shop's back office, the service bay's tools and car
	-- things; its money is the safe's takings.
	Dealership = {
		{ room = "showroom", on = "table", fill = 0.5, stock = { Phone = 2, Wallet = 2, Tablet = 1 } },
		{
			room = "showroom",
			stock = { Laptop = 4, Tablet = 4, Phone = 3, Wallet = 2, CashEnvelope = 2, Headphones = 1 },
		},
		{ room = "office", stock = OFFICE },
		{ room = "service", on = "bench", stock = { Toolbox = 5, Drill = 4, ToolSet = 4, JumperCables = 2 } },
		{
			room = "service",
			stock = { MotorOil = 5, ToolSet = 3, JumperCables = 3, Batteries = 3, Toolbox = 2, Extinguisher = 1 },
		},
	},
	-- The field by the lay-by (2026-12-16, the owner: "it'd be nice if there was some loot there
	-- as well though", "instead of just an empty field"; Neighborhood/Field's FIELD_LOOT makes the
	-- spots and marks what each stands on). What a farm yard has lying about: tools, car things,
	-- a cooler, an old radio; small money where somebody hid it or dropped it. Each spot holds
	-- something nine times in ten, and the roof's cash box always: eleven spots, about ten
	-- pieces, about $850 at Career/Loot's TIER.Farm, a third of it the box (`loot "audit Field"`).
	Farm = {
		-- (the roof: the box kept out of sight; a tool left where the sheet slipped)
		{ room = "roof", on = "stash", fill = 1, straight = true, stock = STASH },
		{ room = "roof", fill = 0.9, stock = { Toolbox = 3, Drill = 3 } },
		-- (the lean-to: on the bales, on the old tyre, on its floor)
		{
			room = "lean-to",
			on = "bale",
			fill = 0.9,
			stock = { Drill = 3, ToolSet = 3, JumperCables = 3, OldRadio = 3, Toolbox = 2, MotorOil = 2, Batteries = 2 },
		},
		{
			room = "lean-to",
			on = "tyre",
			fill = 0.9,
			stock = { MotorOil = 4, JumperCables = 3, ToolSet = 2, Batteries = 1 },
		},
		{
			room = "lean-to",
			fill = 0.9,
			stock = { Toolbox = 4, Cooler = 4, MotorOil = 3, JumperCables = 2, OldRadio = 1, Extinguisher = 1 },
		},
		-- (the yard: on the hay trailer's deck; dropped by the old car's door)
		{
			room = "yard",
			on = "trailer",
			fill = 0.9,
			straight = true,
			stock = { Cooler = 3, Toolbox = 2, OldRadio = 2, JumperCables = 1 },
		},
		{
			room = "yard",
			fill = 0.9,
			stock = { JumperCables = 4, MotorOil = 4, Wallet = 2, LooseCash = 2, Toolbox = 1 },
		},
		-- (out in the field: a radio left on to keep the crows off, somebody's lunch; under the
		-- stones at the lone tree, what was buried there)
		{
			room = "field",
			on = "tree",
			fill = 0.9,
			stock = { CashTin = 5, PocketWatch = 2, CoinJar = 2, Cooler = 1 },
		},
		{
			room = "field",
			fill = 0.9,
			stock = { OldRadio = 4, Cooler = 2, LooseCash = 2, PocketWatch = 1, Wallet = 1 },
		},
	},
	-- The research lab (Neighborhood/Lab): the richest place in town, room by room. Every spot of
	-- it has a rule here; the last is the catch-all.
	Lab = {
		-- (the vault: the experimental devices on the bottom shelves, the rest of the best on the
		-- racks and the steel tables)
		{ room = "vault", on = "shelfrack/big", fill = 1, straight = true, stock = { Prototype = 3, CashBag = 1 } },
		{
			room = "vault",
			on = "table",
			fill = 1,
			stock = { PowerCell = 5, Prototype = 2, ResearchDrive = 3, GoldBar = 2, Diamonds = 1 },
		},
		{
			room = "vault",
			fill = 1,
			stock = { PowerCell = 5, ResearchDrive = 5, SampleCase = 3, GoldBar = 3, CashStack = 3, ServerBlade = 2 },
		},
		-- (Neighborhood/Lab's TALL: the clean laboratory on the top floor, before "laboratory"
		-- below catches it: what's in its glove boxes, and a little on its benches)
		{ room = "clean", on = "glovebox", fill = 0.6, straight = true, stock = { SampleCase = 3, PowerCell = 1 } },
		{
			room = "clean",
			fill = 0.15,
			stock = { Laptop = 5, ResearchDrive = 5, Tablet = 3, SampleCase = 3, PowerCell = 2, Camera = 1 },
		},
		-- (the laboratory: what's on the benches, in the fume cupboards, in the specimen fridge)
		{ room = "laboratory", on = "fridge", fill = 1, straight = true, stock = { SampleCase = 1 } },
		{ room = "laboratory", on = "fume", fill = 0.9, straight = true, stock = { SampleCase = 3, PowerCell = 2 } },
		{
			room = "laboratory",
			fill = 0.9,
			stock = { Laptop = 5, ResearchDrive = 5, Tablet = 3, SampleCase = 3, PowerCell = 2, Camera = 1 },
		},
		-- (the test bay: what's being tested, on the rig; kit on the trolleys and the bench)
		{ room = "test bay", on = "rig", fill = 1, straight = true, stock = { PowerCell = 3, Prototype = 2 } },
		{
			room = "test bay",
			fill = 0.9,
			stock = { Drone = 4, PowerCell = 3, ResearchDrive = 3, Laptop = 3, VRHeadset = 2, Drill = 1 },
		},
		{ room = "sample store", on = "fridge", fill = 1, straight = true, stock = { SampleCase = 1 } },
		{
			room = "sample store",
			fill = 0.85,
			stock = { SampleCase = 5, ResearchDrive = 3, PowerCell = 2, GraphicsCard = 3, Laptop = 2, Toolbox = 1 },
		},
		{
			room = "server",
			on = "table",
			fill = 1,
			stock = { ServerBlade = 6, GraphicsCard = 4, ResearchDrive = 2 },
		},
		{ room = "server", stock = { Laptop = 4, ResearchDrive = 3, Tablet = 2, Phone = 1 } },
		{
			room = "loading",
			fill = 0.75,
			stock = { ServerBlade = 4, GraphicsCard = 4, Drone = 3, GamingPC = 2, Monitor = 2, Toolbox = 2, Drill = 2 },
		},
		{
			room = "director",
			fill = 0.85,
			stock = {
				Laptop = 5,
				ResearchDrive = 4,
				Tablet = 3,
				CashBox = 3,
				CashEnvelope = 2,
				Phone = 2,
				LuxWatch = 1,
			},
		},
		{ room = "booth", stock = { Phone = 3, Tablet = 2, PoliceRadio = 3, Wallet = 2 } },
		-- (Neighborhood/Lab's TALL: the basement's other rooms, the old vault's room upstairs, the
		-- top floor's offices and records. The basement's vault is "vault" above: the best of it
		-- is deepest in. These are thin on purpose: three more floors of rooms, a little more to
		-- take, and most of it behind the vault's door.)
		{ room = "reactor", on = "table", fill = 0.5, stock = { PowerCell = 6, ResearchDrive = 2, Prototype = 1 } },
		{ room = "reactor", fill = 0.3, stock = { PowerCell = 4, Toolbox = 3, Drill = 2, Tablet = 2 } },
		{ room = "cold storage", on = "fridge", fill = 0.35, straight = true, stock = { SampleCase = 1 } },
		{
			room = "cold storage",
			fill = 0.15,
			stock = { SampleCase = 6, PowerCell = 2, ResearchDrive = 2, Toolbox = 1 },
		},
		{ room = "quarantine", on = "cell", fill = 0.5, straight = true, stock = { SampleCase = 3, Prototype = 1 } },
		{ room = "quarantine", fill = 0.2, stock = { SampleCase = 4, Tablet = 3, Laptop = 2, ResearchDrive = 2 } },
		{ room = "specimen store", on = "fridge", fill = 0.3, straight = true, stock = { SampleCase = 1 } },
		{
			room = "specimen store",
			fill = 0.15,
			stock = { SampleCase = 5, ResearchDrive = 2, Laptop = 2, Tablet = 2, Toolbox = 1 },
		},
		{
			room = "records",
			fill = 0.25,
			stock = { ResearchDrive = 6, Laptop = 3, Tablet = 3, ServerBlade = 2, CashEnvelope = 1 },
		},
		{
			room = "chief",
			fill = 0.25,
			stock = { Laptop = 5, ResearchDrive = 4, Tablet = 3, CashEnvelope = 2, Phone = 2, LuxWatch = 1 },
		},
		{
			room = "research office",
			fill = 0.2,
			stock = { Laptop = 5, Tablet = 4, Phone = 4, Monitor = 2, Headphones = 2, ResearchDrive = 2, Wallet = 2 },
		},
		{
			room = "",
			stock = { Laptop = 5, Tablet = 4, Phone = 4, Monitor = 2, Headphones = 2, ResearchDrive = 2, Wallet = 2 },
		},
	},
}
-- The casino (Neighborhood/Casino, 2026-12-18): the tills and the float in the cashier's cage, the
-- day's takings in the count room, and the house's reserve in its three vaults, which is where
-- the money is. Out on the floor only what a guest left on a table.
RULES.Casino = {
	{ room = "cage", on = "register", fill = 1, straight = true, stock = TILL },
	{ room = "cage", fill = 1, stock = { CashStack = 6, DepositBag = 4, CashBox = 3, Cash = 3 } },
	{ room = "count", on = "shelfrack/big", fill = 0.8, straight = true, stock = { CashBag = 1 } },
	{ room = "count", fill = 1, stock = { CashStack = 7, DepositBag = 4, CashBox = 2 } },
	{ room = "vault", on = "shelfrack/big", fill = 1, straight = true, stock = { CashBag = 1 } },
	{ room = "vault", fill = 1, stock = { GoldBar = 5, CashStack = 6, Diamonds = 3, DepositBag = 2 } },
	{ room = "security", stock = { Laptop = 3, Phone = 2, Tablet = 2, Wallet = 2, CashEnvelope = 1 } },
	{
		room = "manager",
		stock = { CashBox = 3, CashEnvelope = 3, Laptop = 2, LuxWatch = 2, Tablet = 1, Phone = 1 },
	},
	{ room = "high-limit", fill = 0.9, stock = { CashStack = 4, LuxWatch = 3, Wallet = 2, Phone = 2 } },
	{
		room = "lounge",
		fill = 0.6,
		stock = { Wallet = 4, Phone = 4, Purse = 3, Handbag = 2, Sunglasses = 2, Tablet = 1 },
	},
	{ room = "gaming floor", fill = 0.7, stock = { Wallet = 4, Purse = 3, Phone = 3, Cash = 3 } },
	{
		room = "service",
		fill = 0.5,
		stock = { ToolSet = 3, Snacks = 3, EnergyDrinks = 3, SportsDrinks = 3, Extinguisher = 1 },
	},
	{ room = "", fill = 0.3, stock = { Wallet = 2, Phone = 2 } },
}
-- The kinds of place stocked from RULES whatever the switch says: every spot of theirs has a rule.
Places.OWN = { Farm = true } :: { [string]: boolean }

-- What a place's safe holds instead of a home's (Career/Tools spills "safe" picks): a shop's
-- takings; the jeweller's best pieces.
local TAKINGS: Stock = { DepositBag = 4, CashStack = 3, Cash = 4 }
local SAFES: { [string]: Stock } = {
	GasStation = TAKINGS,
	TruckStop = TAKINGS,
	Motel = TAKINGS,
	-- (Neighborhood/Hotel: the office's safe, and the suites' and the penthouses' own)
	Hotel = {
		CashStack = 4,
		LuxWatch = 3,
		JewelryBox = 3,
		Ring = 3,
		Pearls = 2,
		Diamonds = 1,
		GoldBar = 0.6,
		DepositBag = 2,
		Cash = 2,
	},
	BurgerPlace = TAKINGS,
	Dealership = TAKINGS, -- (Neighborhood/Dealership: the sales manager's safe)
	Boutique = TAKINGS,
	TechShop = TAKINGS,
	Bank = { CashStack = 6, GoldBar = 2, DepositBag = 3, Cash = 1 }, -- (the manager's safe and the vault's two)
	JewelryStore = {
		Diamonds = 2,
		GoldBar = 0.6,
		LuxWatch = 3,
		Ring = 4,
		Bracelet = 3,
		DepositBag = 5,
		CashStack = 3,
		Cash = 2,
	},
	-- (the lab's: the director's and the vault's. Prototypes' cells, the drives, and money)
	Lab = { PowerCell = 4, ResearchDrive = 4, GoldBar = 2, Diamonds = 1, CashStack = 3, Cash = 2 },
	-- (the casino's: the cage's and the count room's floats, the vaults' reserve, the manager's)
	Casino = { GoldBar = 2, Diamonds = 2, CashStack = 5, DepositBag = 4, LuxWatch = 1 },
}

-- (Neighborhood/TruckStop, 2026-12-18: the big gas station's shop is the small one's, larger.)
RULES.TruckStop = RULES.GasStation
-- (Neighborhood/Motel, 2026-12-18: the office's till and what's on its counter, the back room's
-- desk, and in a room what a traveller has with them: pockets' worth on the nightstand and the
-- dresser, a little more by an open case.)
RULES.Motel = {
	{ room = "office", on = "register", fill = 1, straight = true, stock = TILL },
	{ room = "office", stock = { GiftCards = 2, PhoneCharger = 3, Batteries = 2, Snacks = 3, Sunglasses = 1 } },
	{
		room = "back room",
		on = "desk",
		stock = { CashBox = 3, CashEnvelope = 3, LooseCash = 3, Phone = 2, Wallet = 2 },
	},
	{ room = "back room", stock = { Snacks = 3, Batteries = 2, ToolSet = 2, PhoneCharger = 2, Headphones = 1 } },
	{
		room = "room",
		on = "suitcase",
		fill = 0.7,
		stock = {
			Camera = 2,
			Laptop = 2,
			Tablet = 2,
			Headphones = 3,
			Sunglasses = 3,
			Sneakers = 3,
			Perfume = 2,
			Cash = 2,
		},
	},
	{
		room = "room",
		fill = 0.5,
		stock = {
			Wallet = 5,
			Phone = 4,
			Watch = 3,
			Cash = 3,
			LooseCash = 4,
			Sunglasses = 2,
			Headphones = 2,
			PhoneCharger = 3,
		},
	},
}

-- (Neighborhood/Hotel, 2026-12-18: richer guests, room by room: the rooms, then the suites, then
-- the penthouses; the luggage room's cases; the office; the desk's drawer is a till.)
RULES.Hotel = {
	{ room = "lobby", on = "register", fill = 1, straight = true, stock = TILL },
	{ room = "lobby", stock = { Phone = 3, Wallet = 3, Sunglasses = 2, Tablet = 1, GiftCards = 1 } },
	{ room = "lounge", stock = { Wallet = 4, Phone = 4, Purse = 3, Handbag = 2, Sunglasses = 2, Watch = 2 } },
	{
		room = "luggage",
		stock = {
			Camera = 3,
			Laptop = 3,
			Tablet = 2,
			Handbag = 3,
			DesignerJacket = 2,
			Heels = 2,
			Dress = 2,
			Perfume = 2,
			Headphones = 2,
			Sneakers = 2,
		},
	},
	{ room = "office", stock = OFFICE },
	{ room = "service", stock = { ToolSet = 3, Batteries = 2, Snacks = 2, PhoneCharger = 2 } },
	{
		room = "penthouse",
		stock = {
			LuxWatch = 3,
			Laptop = 3,
			Tablet = 2,
			JewelryBox = 3,
			Pearls = 2,
			Ring = 2,
			GoldChain = 2,
			Handbag = 3,
			Camera = 2,
			CashStack = 2,
			Perfume = 2,
			Smartwatch = 2,
			Wallet = 2,
			Phone = 2,
		},
	},
	{
		room = "suite",
		stock = {
			Watch = 3,
			LuxWatch = 1,
			Laptop = 3,
			Tablet = 3,
			JewelryBox = 2,
			Handbag = 3,
			Camera = 2,
			Perfume = 3,
			Wallet = 4,
			Phone = 4,
			Smartwatch = 2,
			Cash = 3,
			Earrings = 2,
			Bracelet = 2,
		},
	},
	{
		room = "room",
		on = "suitcase",
		stock = {
			Camera = 2,
			Laptop = 3,
			Tablet = 2,
			Handbag = 2,
			Heels = 2,
			DesignerJacket = 2,
			Perfume = 2,
			Headphones = 2,
		},
	},
	{
		room = "room",
		stock = {
			Wallet = 5,
			Phone = 4,
			Watch = 3,
			Laptop = 2,
			Tablet = 2,
			Cash = 3,
			Perfume = 2,
			Sunglasses = 2,
			Smartwatch = 2,
			Headphones = 2,
		},
	},
}

-- Reading it --------------------------------------------------------------------------------------

local catalogue: { any } = {}
local index: { [string]: number } = {}
local placeSet: { [any]: { [string]: boolean } } = {}
local homeRooms: { [string]: { string } } = {}
local spotOn: { [CFrame]: string }? = nil -- (Furniture.spotOn, once it's asked for)

-- Before Career/Loot indexes its catalogue: the new kinds join it, and an old kind takes its
-- new value. (Off: nothing.)
function Places.extend(list: { any })
	if not Places.ON then
		return
	end
	for _, k in list do
		homeRooms[k.id] = HOME_ROOMS[k.id] or k.rooms
		if VALUES[k.id] then
			k.value = VALUES[k.id]
		end
	end
	for _, k in KINDS do
		homeRooms[k.id] = k.rooms
		table.insert(list, k)
	end
end

-- After: the catalogue as indexed (each kind's set of places).
function Places.bind(list: { any }, sets: { [any]: { [string]: boolean } })
	catalogue = list
	placeSet = sets
	for i, k in list do
		index[k.id] = i
	end
end

local stockCache: { [Stock]: { w: { number }, t: number } } = setmetatable({}, { __mode = "k" }) :: any

-- A stock list as Career/Loot's weights (in the catalogue's order) and their sum.
local function stockOdds(stock: Stock): ({ number }, number)
	local c = stockCache[stock]
	if not c then
		local w = table.create(#catalogue, 0)
		local t = 0
		for id, weight in stock do
			local i = index[id]
			if i then
				w[i] = weight
				t += weight
			elseif Places.ON then
				-- (Off, the new kinds above aren't in the catalogue: a Places.OWN place does without.)
				warn("[Career] LootPlaces: no kind " .. id)
			end
		end
		c = { w = w, t = t }
		stockCache[stock] = c
	end
	return c.w, c.t
end

local function ruleOf(place: string, name: string, on: string): Rule?
	for _, r in RULES[place] or {} do
		if (r.on == nil or r.on == on) and string.find(name, r.room, 1, true) then
			return r
		end
	end
	return nil
end

local function alias(name: string): string
	for _, a in ALIAS do
		if string.find(name, a[1], 1, true) then
			return a[2]
		end
	end
	return name
end

-- How much a kind belongs in this kind of place: only where it's at home (Career/Loot's
-- placeWeight without the 3% anywhere else).
local function placeFit(k: any, place: string): number
	local w = 1
	if not (placeSet[k] and placeSet[k][place]) then
		-- (RICHER_HOMES: a few kinds are found where people live too, at a share of their weight.)
		local also = if Places.RICHER and RICH.Places[place] then RICH.Also[k.id] else nil
		if not (also and also[place]) then
			return 0
		end
		w = also[place]
	end
	if Places.RICHER and RICH.Places[place] then
		w *= RICH.Weight[k.id] or 1
	end
	if k.boost and k.boost[place] then
		w *= k.boost[place]
	end
	if place == "Hood" and k.value >= 100 then
		w *= 0.25
	elseif (place == "Rich" or place == "Mansion") and k.value < 25 then
		w *= 0.35
	end
	return w
end

-- A kind's weight on a spot of a home's room (`as`: the room's name, aliased).
local function homeWeight(k: any, as: string, place: string, on: string): number
	if k.onlyPremium or k.weight <= 0 then
		return 0
	end
	local fit = placeFit(k, place)
	if fit <= 0 then
		return 0
	end
	local id = k.id
	local made = MADE_FOR[on]
	if made then
		return k.weight * fit * (made[id] or 0)
	end
	local room = 0
	local rooms = if Places.RICHER and RICH.Places[place] then RICH.Rooms[id] else nil
	for _, tag in rooms or homeRooms[id] or k.rooms do
		if string.find(as, tag, 1, true) then
			room = 1
			break
		end
	end
	if room == 0 then
		if not POCKET[id] then
			return 0
		end
		room = POCKET_SHARE
	end
	if on == "floor" or LOW[on] then
		if k.size == "L" then
			if NOT_FLOOR[id] then
				return 0
			end
		elseif not FLOOR_OK[id] then
			return 0
		end
	else
		if k.size == "L" and not (TOP_L[id] or LOOSE_L[place] or (SOFT[on] and id == "Guitar")) then
			return 0
		end
		if SOFT[on] and not SOFT_OK[id] then
			return 0
		end
		if MONEY[id] and not (MONEY_ON[on] or (JAR[id] and on == "counter")) then
			return 0
		end
		if KITCHEN[id] and not (KITCHEN_ON[on] and not (APPLIANCE[id] and on == "diningtable")) then
			return 0
		end
	end
	return k.weight * fit * room
end

local homeCache: { [string]: { w: { number }, t: number, n: number } } = {}

-- (the weights, their sum, and how many kinds can lie there)
local function homeOdds(name: string, place: string, on: string): ({ number }, number, number)
	local key = place .. "|" .. name .. "|" .. on
	local c = homeCache[key]
	if not c then
		local as = alias(name)
		local w = table.create(#catalogue, 0)
		local t = 0
		local n = 0
		for i, k in catalogue do
			local x = homeWeight(k, as, place, on)
			w[i] = x
			t += x
			if x > 0 then
				n += 1
			end
		end
		c = { w = w, t = t, n = n }
		homeCache[key] = c
	end
	return c.w, c.t, c.n
end

-- What a room's spot `i` (at `cf`) stands on.
local function markOf(room: any, i: number, cf: CFrame): string
	local mark = room.marks and room.marks[i]
	if mark then
		return mark
	end
	local piece = spotOn and spotOn[cf]
	if piece then
		return piece
	end
	if typeof(room.big) == "table" and table.find(room.big, cf) then
		return "floor"
	end
	return "top"
end

-- Career/Loot's weights for a spot of a room by its name in a kind of place, standing on `on`
-- (none: a plain top).
function Places.odds(roomName: string?, place: string?, on: string?): ({ number }, number)
	local name = string.lower(roomName or "")
	local kind = place or "Home"
	local rule = ruleOf(kind, name, on or "top")
	if rule then
		return stockOdds(rule.stock)
	end
	local w, t = homeOdds(name, kind, on or "top")
	return w, t
end

-- A place's safe: its own list, or nil (a home's: Career/Loot's premium pick).
function Places.premiumOdds(slot: string, place: string?): ({ number }?, number?)
	local stock = if slot == "safe" then SAFES[place or "Home"] else nil
	if stock then
		return stockOdds(stock)
	end
	return nil, nil
end

export type Spot = {
	cf: CFrame,
	fill: number,
	weights: { number },
	total: number,
	on: string?,
	straight: boolean?,
}

-- Every spot of a room that can hold loot, in order: where, its chance of holding something, and
-- the weights it's picked from. `premium(slot)`: Career/Loot's premium weights (a vault or an
-- evidence room no rule stocks).
function Places.spots(house: any, room: any, premium: (string, string) -> ({ number }, number)): { Spot }
	if not spotOn then
		local ok, furniture = pcall(require, script.Parent.Neighborhood.Furniture)
		spotOn = if ok
				and typeof(furniture) == "table"
				and typeof(furniture.spotOn) == "table"
			then furniture.spotOn
			else {}
	end
	local place = if typeof(house.kind) == "string" then house.kind else "Home"
	local name = string.lower(tostring(room.name or ""))
	local slot = if string.find(name, "vault", 1, true)
		then "vault"
		elseif string.find(name, "evidence", 1, true) then "evidence"
		else nil
	local tune = Places.TUNE[place] or 1
	local list: { Spot } = {}
	local function add(cf: CFrame, on: string)
		local rule = ruleOf(place, name, on)
		local spot: Spot
		if rule then
			local w, t = stockOdds(rule.stock)
			spot = { cf = cf, fill = rule.fill or FILL, weights = w, total = t, on = on, straight = rule.straight }
		elseif slot then
			local w, t = premium(slot, place)
			spot = { cf = cf, fill = 1, weights = w, total = t, on = on }
		else
			local w, t, n = homeOdds(name, place, on)
			local fill = (FILLS[on] or FILL) * tune
			if on == "floor" or LOW[on] then
				fill *= FEW[n] or 1
			end
			spot = { cf = cf, fill = math.min(1, fill), weights = w, total = t, on = on }
		end
		table.insert(list, spot)
	end
	local loot = if typeof(room.loot) == "table" then room.loot else {}
	for i, cf in loot do
		if typeof(cf) == "CFrame" then
			add(cf, markOf(room, i, cf))
		end
	end
	if typeof(room.big) == "table" and not slot then
		for _, cf in room.big do
			if typeof(cf) == "CFrame" and not table.find(loot, cf) then
				local on = (spotOn and spotOn[cf]) or "floor"
				if on == "tvstand/big" or FLOORS[place] then
					add(cf, on)
				end
			end
		end
	end
	return list
end

return Places
