-- ModuleScript → ReplicatedStorage.Shared.BrawlBurger
-- The town brawl's cheeseburger gun: its switch, its row and every number.
-- Requires nothing (Shared.Config requires it).
--
-- 2026-12-17, the owner: "a cheeseburger gun would also be funny, it rapidly shoots a bunch of
-- cheeseburgers that do major damage, like it shoots so many dude". And then: "find a good model
-- of a cheeseburger for it or make one, when the burgers hit something they dissappear and leave
-- an impact, like a bullet i guess". Of every gun a fighter holds, the same day: "stupid long
-- range, like whole map range".
--
-- The one switch. `false`: the brawl exactly as it was: no row, no hotbar square, nothing lent,
-- the server part not listed (Server.Nights.Career's PARTS) and the client part inert.
local BRAWL_BURGER = true

-- Where it lives (as the brawl's other guns, Shared.CareerBrawlGuns: the same shape, apart):
--   • The row below, as Config.Guns'. Shared.Config adds it to Config.Guns, Config.Items and the
--     end of Config.ItemOrder, and NOT to Config.Gear: never sold, saved, handed to a tester or
--     armed by the economy.
--   • Whose it is: the player attribute "Gear_BrawlBurger", true only while the fighter's
--     "Brawl" attribute is (server Career/BrawlBurger sets and clears it with the brawl's loan).
--   • What a shot does: server Career/BrawlBurger (server/Gun's arsenalFor hook). No burger is
--     ever a part on the server: each is a straight line, a speed and the time it left.
--   • What it looks and sounds like: client Career/BrawlBurger, off the one event below. The
--     burger is ServerStorage.CreatorStore.Loot.Cheeseburger (one generated mesh, 1,200
--     triangles: docs/LOOT-MODELS.md, its prompt in assets/loot/prompts.json), copied to
--     ReplicatedStorage for the clients; with no such template, a plain bun-coloured lump.

local ROW = {
	Id = "BrawlBurger",
	Arsenal = "BrawlBurger",
	HoldAs = "Rifle",
	Name = "BURGERS",
	Title = "Cheeseburger gun",
	Icon = "🍔",
	Description = "A grill with a barrel. It throws cheeseburgers faster than anyone could eat them, "
		.. "clear across town, and each one lands like a brick. Brawl only.",
	Hint = "Hold click: so many cheeseburgers, clear across town",
	Price = 0,
	Only = "Career",
	Unlimited = true,
	Auto = true,
	-- Every Cooldown, Pellets burgers: the quickest trigger of the brawl's guns (the napalm
	-- minigun's is 0.07), and four to a pull. A held click is a pull every few frames (client
	-- UI/Hotbar asks once a frame), so what's seen is some 55 a second, not the 67 on paper.
	Cooldown = 0.06,
	Pellets = 4,
	Spread = 4.5, -- degrees off the aim, at the most: a cloud 16 studs across at 100 studs
	Range = 2100, -- studs: the town is 1,660 by 1,260, 2,084 from corner to corner
	-- Studs a second, flat: no arc, so what's on the crosshair is where they go. Slow for a
	-- gun's round, on purpose: a burger has to be seen to be one, and at this pace a held click
	-- keeps a couple of hundred in the air over a long street.
	Speed = 170,
	Damage = 1, -- (a row's fields the game's guns all have: nothing of this gun reads them)
	HeadDamage = 1,
	StunHit = 0.1,
	Noise = 300,
	Force = 6,
	Lift = 3,
	Length = 3,
	Kick = 0.35,
}

-- What a burger takes off the fighter it lands on, of a brawl's health (Shared.Nights.Career's
-- BRAWL.Health, sized as if a fighter had the old 100: a pistol round's, and there are so many).
local HIT = 20

return {
	On = BRAWL_BURGER,
	Row = if BRAWL_BURGER then ROW else nil,
	Rows = if BRAWL_BURGER then { ROW } else {},
	Hit = HIT,
	-- How near a fighter's middle a burger's line has to pass to land on them (studs: the burger's
	-- own half-width and a body's).
	Touch = 2.8,
	-- How big it's drawn, × the template's own 1.38 studs across: it has to read across a street.
	Scale = 1.5,
	Event = "BrawlBurger", -- (Net.Event's kind: everything the server tells the clients about it)
	-- Where client/Avatar holds it, from the eyes along the aim (its GUN_HOLD.Rifle).
	Hold = CFrame.new(0.3, -0.55, -0.85),
	-- The burger for the clients: ReplicatedStorage's child of this name (a MeshPart).
	Model = "BrawlBurgerMesh",
	-- ...and the template it's copied from: ServerStorage.CreatorStore.Loot's child.
	Template = "Cheeseburger",
	-- Its colours, for what a burger leaves where it lands and for the lump that stands in for it.
	Colors = {
		Bun = Color3.fromRGB(214, 160, 92),
		Cheese = Color3.fromRGB(250, 196, 48),
		Patty = Color3.fromRGB(104, 60, 36),
		Lettuce = Color3.fromRGB(110, 190, 70),
	},
}
