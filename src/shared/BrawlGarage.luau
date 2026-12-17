-- ModuleScript → ReplicatedStorage.Shared.BrawlGarage
-- The town brawl's three vehicles, each from a hotbar square of its own: the generic brown car
-- (the crew's job car, Cars/FamilyCar), a moped and an attack helicopter. Their switch, their
-- numbers and their squares (server Nights/Career/BrawlGarage stands them and keeps them; client
-- Nights/Career/BrawlGarage presses the squares and fires the helicopter's rockets). A town brawl
-- only: the squares are a fighter's while a brawl is on, lent by the server part each tick and
-- gone the moment it's over. Nothing here is gear, nothing is bought, nothing is saved.
--   • Its square (a switch square, UI/Hotbar.addSwitch: never in your hands): yours stands on
--     free ground just in front of you, ready to get into (E at a door, as any of them). Where
--     there's no room for it (a helicopter wants its rotor's reach clear) the square blinks red.
--   • One of each kind a fighter, never two. The square again while yours stands: it comes to
--     you, with the health it has left (whoever's in it is put out; not while you're in it
--     yourself). Destroyed, the square gives a fresh one at once, as often as you like.
--   • Each has more health than the one on a job (Hp and Regular below), and a blast beside it
--     takes Blast of it at the most, where a job's goes up outright. A car and a moped wear
--     in a crash as a job's car does but no crash blows one; out of health it goes up, and the
--     blast is the brawl's own (Shared.Brawl.Blast.Grenade: whoever stands by it, its riders too).
--   • Driven into a rival at RamSpeed or more: Ram off them, by the brawl's rules.
--   • The helicopter is the game's armed one (Shared.Chopper: two seats, the pilot's click fires
--     its pods where the view points, heat for ammunition), and here it has rockets too: the
--     rocket launcher's own, one every RocketGap seconds on R (a pad's left trigger).

local Career = require(script.Parent.Nights.Career)
local Config = require(script.Parent.Config)
require(script.Parent.BrawlRides) -- (its squares first, whoever asks for which: one order everywhere)

-- 2026-12-16, the owner: "players in brawl mode should also be able to spawn the generic brown
-- car (max one existing at a time per player, but infinitely respawns if destroyed), a moped, and
-- attack helicopter, it will be an inventory item that they can click and use, these will have
-- more hp than the regular versions". false: no such squares and no such vehicles; a brawl's
-- hotbar and its town as they were (nothing else reads this).
local BRAWL_GARAGE = true

local G = {
	On = BRAWL_GARAGE and Career.Brawl ~= nil,
	Mark = "BrawlGarage", -- a vehicle's model attribute: its kind (one of Order)
	Owner = "BrawlGarageOwner", -- ...and whose it is (a UserId)
	Denied = "BrawlGarageDenied", -- player attribute: a count of the presses refused (the square's blink)
	Group = "BrawlGarage", -- the car's FreeCar group (not the job's: Career/Wrecks leaves it alone)
	Order = { "Car", "Moped", "Heli" },
	Kinds = {
		Car = {
			id = "Car",
			item = "BrawlCar", -- its hotbar square
			have = "BrawlGarage_Car", -- player attribute: the square's yours (a fighter, a brawl on)
			out = "BrawlGarageOut_Car", -- ...and yours stands somewhere (the square's lit)
			Hp = 300, -- its health...
			Regular = 100, -- ...and the job car's (Career/Wrecks' HP), for the comparison
			Ahead = 7, -- studs in front of you its middle stands (side on, the driver's door your way)
			Room = Vector3.new(8, 5, 16), -- the box that must be empty round it (its own frame), from 0.8 over the ground
			Level = 2.5, -- studs the ground may differ across that box
			Ram = 40, -- off a rival driven into...
			RamSpeed = 30, -- ...at this many studs/s or more (22 mph)...
			RamReach = 6, -- ...within this many studs of the way it came
		},
		Moped = {
			id = "Moped",
			item = "BrawlMoped",
			have = "BrawlGarage_Moped",
			out = "BrawlGarageOut_Moped",
			Hp = 200,
			Regular = 0, -- (a job's moped has no health at all: nothing destroys one)
			Ahead = 6,
			Room = Vector3.new(3.2, 3, 6.6),
			Level = 1.2,
			Ram = 20, -- (the scooter's share)
			RamSpeed = 25,
			RamReach = 4,
		},
		Heli = {
			id = "Heli",
			item = "BrawlHeli",
			have = "BrawlGarage_Heli",
			out = "BrawlGarageOut_Heli",
			Hp = 300,
			Regular = 100, -- (Shared.Chopper.Hp)
			Ahead = 10, -- (side on, its pilot's door your way)
		},
	},
	Blast = 120, -- the most a blast right beside one takes (a job's car or helicopter: all of it)
	BlastScale = 2.2, -- × a grenade's blast as a car goes up (a job's)...
	MopedBlast = 1.2, -- ...and a moped
	WreckLife = 20, -- seconds a burnt shell lies there (sooner if its owner stands a new one)
	Gap = 0.5, -- seconds between one player's presses
	RamGap = 1.5, -- seconds before the same rival is run down again
	RocketGap = 1.2, -- seconds between the helicopter's rockets
	RocketOut = 3, -- studs ahead of its pod a rocket starts (clear of the hull)
}

-- The squares: a switch each, after the brawl's rides (or the packs', or the scooter's, or last).
if G.On then
	local items = {
		Car = {
			Icon = "🚗",
			Name = "CAR",
			OnName = "CAR · OUT",
			Hint = "Its square: a car in front of you · again: it comes to you · E at a door: in",
		},
		Moped = {
			Icon = "🛵",
			Name = "MOPED",
			OnName = "MOPED · OUT",
			Hint = "Its square: a moped in front of you · again: it comes to you · E: ride",
		},
		Heli = {
			Icon = "🚁",
			Name = "HELI",
			OnName = "HELI · OUT",
			Hint = "Its square: an attack helicopter beside you · again: it comes to you · click: guns · R: rocket",
		},
	}
	local at = 0
	for i, id in Config.ItemOrder do
		local info = Config.Items[id]
		if id == "CareerScooter" or (info and info.Toggle and info.Only == "Career") then
			at = i
		end
	end
	if at == 0 then
		at = #Config.ItemOrder
	end
	for i, id in G.Order do
		local kind = G.Kinds[id]
		local item = items[id]
		item.Attr = kind.have
		item.Only = "Career"
		item.Toggle = true
		Config.Items[kind.item] = item
		if not table.find(Config.ItemOrder, kind.item) then
			table.insert(Config.ItemOrder, at + i, kind.item)
		end
	end
end

return G
