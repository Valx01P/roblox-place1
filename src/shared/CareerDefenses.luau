-- ModuleScript → ReplicatedStorage.Shared.CareerDefenses
-- More ways to hold off the police (2026-12-18, the owner: "there should be more ways to get
-- defenses over the cops"). Three things, each bought with the game's own money at the base
-- computer and each behind its own switch here. Shared.Nights.Career lists them in the store
-- (its GEAR and UPGRADES), Shared.Economy prices them, and these read the switches: the server's
-- Career/Spikes and Career/Taser, the client's Career/Map.
--
--   • SPIKE_STRIP = true: "Spike strips", a consumable (Strip.Pack for one price, Strip.Cap at
--     most). With it in hand a click (a tap on a phone) lays a strip across the ground just ahead
--     of you, square to the way you face: lay it across a road. The next police car that drives
--     over it stops dead with its tyres gone for Strip.Stall seconds, then drives on; its crew
--     gets out there if you attack the car. A strip is spent by the one car it stops, and a
--     player has Strip.Out of them down at most (one more takes up the oldest).
--     false: nothing is sold or laid, and no car is stopped.
--   • SCANNER = true: "Police scanner", a perk, one level, kept. Every police car that is out
--     shows on the minimap and the big map as a blue mark (brighter with its lights on) for the
--     whole crew when anyone in it has the perk. Nothing to press.
--     false: the row is not sold and no car is marked (a level a record holds stays in it).
--   • INSULATED = true: "Insulated vest", a perk, one level, kept. A police Taser's wires that
--     land on its wearer do nothing: no stun. Bullets, batons and cuffs are as they were.
--     Nothing to press.
--     false: the row is not sold and a Taser stuns everyone, as it did.
--
-- None of this touches the brawl's turrets.

local Defenses = {}

Defenses.SPIKE_STRIP = true
Defenses.SCANNER = true
Defenses.INSULATED = true

Defenses.Strip = {
	Gear = "SpikeStrip", -- the store's row (Shared.Nights.Career's GEAR)
	Item = "CareerSpikeStrip", -- the hotbar's square
	Pack = 2,
	Cap = 6,
	Price = 100, -- for a pack (Shared.Economy's GEAR has it on the 2026-12-16 scale: 500)
	Stall = 15, -- seconds a car that's driven over one stands there
	Out = 3, -- strips a player has down at once
	Length = 26, -- studs across
	Ahead = 5, -- studs in front of you it's laid
}

Defenses.Scanner = {
	Perk = "Scanner", -- the store's row (UPGRADES); a player's level is the attribute "CareerScanner"
	Price = 1000, -- (Shared.Economy's UPGRADES: 5000 on the 2026-12-16 scale)
}

Defenses.Insulated = {
	Perk = "Insulated", -- attribute "CareerInsulated"
	Price = 1500, -- (7500 on the 2026-12-16 scale)
}

return Defenses
