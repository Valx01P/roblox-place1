-- ModuleScript → ReplicatedStorage.Shared.CareerHaul
-- Getting the haul home (2026-12-16): the car's trunk and the drop-off bay by the truck, the bag
-- at base camp and the sell crate's way in. Each switch here is one thing the owner asked for, on
-- its own; the server's Career/Storage, Career/TruckLoad, Career/Layby, Career/Loot and
-- Career/Base read them, and the client's Career/BagBar.
--
-- The owner, 2026-12-16: "also make it, so that if you drive the car, then you can just put as
-- much as you want in it, like up to 100 items, and then you can park the car in the drop off
-- zone near the truck and it automatically unloads them all".
--
--   • DROP_OFF = true:
--       - A trunk holds Trunk things (100), every trunk there is: the crew's car, a car stolen
--         off a driveway, a police car driven off, the helicopter's hold. The trunk's own prompts
--         are as they were ("Load bag", "Take out" the last thing in, a thing thrown in is stowed).
--       - On a job a marked bay lies beside the truck in the lay-by (server Career/Layby: yellow
--         lines on a dark pad, DROP OFF painted on it, a lit sign at its head). A car that has
--         come to rest in it with something in its trunk is unloaded into the truck by itself,
--         all of it, whoever is or isn't sitting in it: the things are stood in the truck's cargo
--         box as the objects they are, in a tidy stack along its right wall with the way in left
--         clear (server Career/Stack), so they count on the clock's "Truck $..." line, ride home
--         and sell as anything thrown in does. One line tells the crew what went over and what
--         it's worth. What the stack has no room for is stowed in the truck all the same: counted
--         on the clock's line, and unloaded behind the ramp at base camp to be sold with the rest.
--     false: a trunk holds 20, there is no bay, and a trunk's things only reach the truck taken
--     out one at a time, as it was.

local Haul = {}

Haul.DROP_OFF = true
Haul.Trunk = 100 -- things a trunk holds (it was 20)

-- The bay, in the truck's own frame (x to its right, z toward its back; the truck's pivot is on
-- the ground under it). The first of Spots that is flat, free, off the road and clear of the chop
-- spot's tarp is used.
Haul.Bay = {
	Wide = 14, -- studs across (the widest car is 10.6)
	Long = 28, -- studs along (the longest is 26.6)
	Spots = { { 17, 3 }, { 17, -3 }, { -17, 3 }, { -17, -3 }, { 17, 9 }, { -17, 9 } }, -- { x, z } of its middle
	Rest = 1, -- seconds a car has stood still in it before it's unloaded
	Still = 0.15, -- studs: moved less than this from where it stopped, it's standing still
	Tick = 0.25, -- seconds between looks
}

-- The owner, 2026-12-16: "also in the base camp, you should be able to pick up items in your
-- inventory so you can step in the drop off box and drop them all".
--
--   • BASE_BAG = true:
--       - At base camp E on a thing bags it, as on a job: the same key, the same slots, a big
--         thing still carried in both hands, and with a full bag it's carried. The bag's page on
--         the hotbar (B) and the bag's column work there too: a thing taken out of the bag comes
--         into your hands, or lies in front of you.
--       - The sell crate has a way in: a gate in its west wall under its sign, a plank ramp up to
--         it. Stepping in empties your whole bag into the crate, each thing stood on its floor as
--         the object it is (server Career/Stack: against the far wall first, the way in left
--         clear), for the lever to sell as it sells anything lying in there. One line says how
--         many went in and what they're worth. What the crate has no room for stays in your bag.
--     false: at base camp E carries a thing in your hands, the bag gives nothing out there, and
--     the crate is the closed box things are thrown into, as it was.
Haul.BASE_BAG = true

-- The owner, 2026-12-16: "and whatever items you had in your inventory bag from the heist persist
-- in that bag also, so you can drop them off at base camp, even if you didnt make it to the truck
-- with them, because they were on your character".
--
--   • BAG_ON_YOU = true (it needs Shared.Economy's BAG_RIDES_HOME, and is of use with BASE_BAG):
--     at 7 AM what's in the bag of somebody who's up stays in their bag, wherever in town they
--     were when the truck left. Back at base camp it's still there (the bag's column, the hotbar's
--     bag page), to be walked into the sell crate, or taken out and thrown in by hand. The line at
--     base says how many things came home in the crew's bags and what they're worth. A bag still
--     full when the next job starts stays full: it's theirs till it's sold, dropped, or the
--     session ends.
--     Somebody out of hearts as the truck leaves still loses theirs (Shared.Economy's
--     OUT_AT_SEVEN_LOSES_BAG, the owner's words of 2026-12-15: these don't unsay them), and a
--     town brawl's 7 AM is what it was: what's bagged in a brawl is emptied out when it ends.
--     What was already in a bag when the brawl started (brought from base camp) is left in it.
--     false: as it was since 2026-12-15 (BAG_RIDES_HOME): the bags of whoever's up are emptied at
--     7 AM into the haul, heaped behind the truck's ramp at base with the rest.
Haul.BAG_ON_YOU = true

-- The owner, 2026-12-16: "also make it so the car the player vehicles, when they explode, they
-- just respawn near the truck, and the car doesnt lose all its loot, that way some smart players
-- can just use that as a hack to quickly transport loot LOL".
--
--   • CAR_COMES_BACK = true: when the crew's car goes up on a job (a crash, a blast, fire, shot
--     to bits), its trunk isn't thrown out round the wreck: it's shut on what's in it, and
--     Car.Wait seconds on a new car of the same kind stands by the truck, whole, nobody in it,
--     with every thing that was in the trunk in its trunk (server Career/Layby, Storage.moveTrunk:
--     the entries themselves, moved once). It stands on the spot the car starts every job on,
--     beside the drop-off bay and not in it (parking in the bay is still what unloads it), or on
--     the next of Car.Spots that is flat, free and clear of the road, the truck's ramp, the chop
--     spot's tarp and the bay, and out of reach of a wreck's burning fuel (a car that goes up in
--     the lay-by itself comes back further off, on the grass beside it: left standing in that
--     fire the new one would go up too). The burnt shell stays where it burnt till 7 AM, as
--     wrecks do, with no trunk. One line tells the crew. Whoever was in it takes what the blast
--     does, as before. No ground free anywhere by the truck: the trunk is thrown out round the
--     wreck after all, as it was, so nothing in it is lost.
--     Only the crew's own car: a car stolen off a driveway (or a police car driven off) that goes
--     up is still gone, its trunk spilt round it (a stolen car is itself something to sell at the
--     chop spot, and a burnt one isn't: bringing it back whole would be money from nothing). The
--     crew's moped has no trunk and nothing blows it up; the helicopter is left as it was.
--     A car that sinks or falls out of the world was never lost: FreeCar puts the same car, trunk
--     and all, back on its spot by the truck.
--     false: the crew's car goes up like any other: the trunk spilt round the wreck, no new car.
Haul.CAR_COMES_BACK = true

Haul.Car = {
	Wait = 4, -- seconds from the blast to the new car
	Fire = 24, -- studs from where a car went up that its fuel can set another alight (15 of fuel, 8 of heat)
	Burns = 75, -- seconds that fuel spreads and burns (Career/Wrecks: a minute, and a little)
	Heat = 14, -- studs from a spot's middle that no patch of fire may burn
	-- Where it's stood, { x, z } off the spot it starts the job on (x to the truck's right, z
	-- toward the road), the first that's free: by its own spot first, then further off along
	-- the lay-by and on the grass in front of the truck.
	Spots = {
		{ 0, 0 },
		{ 0, -12 },
		{ 11, 0 },
		{ 11, -12 },
		{ -11, -12 },
		{ 0, 12 },
		{ 11, 12 },
		{ 22, 0 },
		{ 22, -12 },
		{ 22, 12 },
		{ 0, -36 },
		{ 11, -36 },
		{ -11, -38 },
		{ 22, -36 },
		{ -38, -44 },
		{ -27, -46 },
		{ -55, -42 },
		{ 0, -50 },
		{ -38, -58 },
	},
}

-- The owner, 2026-12-16: "also when the night ends, all the loot in the player's brown car
-- doesn't dissappear".
--
--   • TRUNK_COMES_HOME = true: when the truck leaves (7 AM, or sooner with nobody left out there)
--     everything in the trunk of the crew's own car comes home with the crew, wherever in town
--     the car stood, a hundred things or one. The car itself doesn't come to base camp (a new
--     one stands in the lay-by each job), so its trunk's things are unloaded behind the truck's
--     ramp with the rest of the haul, as what the truck brings home that didn't lie in its box
--     always is, and are sold through the crate like anything else. The line at base counts
--     them in the haul and says how many came out of the car's trunk.
--     A trunk can be a hundred things, so what's unloaded behind the ramp is no longer hung
--     in the air in layers of 25 (Base.heapSpots): it's stood on the pad there, each thing on
--     the ground or on another, in rows from the far side of the pad (Heap; server Career/Stack,
--     Storage.heapHome), the walk from the ramp to the sell crate left clear the longest.
--     Not a stolen car's trunk, a police car's or the helicopter's hold: those are emptied out
--     there, as they were. Dropped gear in the trunk is as it was (Storage.settleGear's rules).
--     A town brawl's 7 AM is unchanged.
--     false: what's in the car when the truck leaves is left out there, and what the truck
--     brings home loose is laid out behind the ramp in the layers it was.
Haul.TRUNK_COMES_HOME = true

-- The pad behind the truck's ramp at base camp where what came home loose is stood (about
-- Base's HEAP_AT, the world's axes): its size, and how high things are stood on each other.
Haul.Heap = { Wide = 12, Deep = 12, High = 4.5 }

-- The sell crate's way in, and where a bag's things are stood in it.
Haul.Crate = {
	Gate = 4.2, -- studs across
	GateAt = 0.6, -- studs south of the west wall's middle (clear of the lever's conduit)
	Lane = 4.2, -- studs in from the gate kept clear of what a bag drops
	High = 3.4, -- studs over the crate's floor its things are stood at the most (the walls: 3.9)
	Tick = 0.2, -- seconds between looks at who's stepped in
}

-- The stack in the truck's cargo box, in the truck's frame: along the right wall, from clear of
-- the workbench's stool (and where a buy with no room on you is put down) to the open back. The
-- rest of the floor (nearly 4 studs across: the bench, the board, the computer, the ramp's middle)
-- is the way in.
Haul.Stack = {
	X0 = 0.9,
	X1 = 4.25,
	Z0 = 0.4,
	Z1 = 10.4,
	High = 5.6, -- studs over the floor at the most
	Batch = 8, -- things stood at a time...
	Pace = 0.06, -- ...every this many seconds (a hundred in under a second, and no one long frame)
}

-- The owner, 2026-12-16: "you can also add a perk that adds indestructible drop boxes spread
-- somewhat evenly across the neighborhood, that lets you unload your loot into them by dropping
-- it in, and they count the loot as stored for the night as if it was in the truck every 15
-- seconds, so loot placed in every 15 seconds dissappears, it will be in the truck when you go
-- back to base camp, these are placed on the side of the road were reasonable, not too near the
-- truck".
--
--   • DROP_BOXES = true:
--       - The store sells a perk, "Drop boxes" (Shared.Nights.Career's UPGRADES, id Boxes.Perk;
--         one level, Boxes.Price). Bought once and kept, like Hotwiring: the level is saved with
--         the rest of the upgrades (server/Data: Career.DropBoxes = 1 in the player's record).
--       - On a job, when anybody in the crew has it, steel drop boxes stand along the town's
--         roads for the whole crew (server Career/DropBoxes; where they go is Career/BoxSites'):
--         on the shoulder beside the carriageway, their mouths to the road, by rule for whatever
--         town the seed made. Up to Boxes.Count of them, Boxes.Apart studs or more from each
--         other and Boxes.FromTruck or more from the truck; never at a junction, in a turning
--         circle, across a driveway's or a front walk's mouth, in front of a storefront or a
--         gate, on a parked car's spot, on a lamp post or a street sign, or by a front door.
--         They go where the buildings are: each is put where the building worst off for a box
--         (or the truck) is best served, till every building has one within Boxes.Near or
--         there are Boxes.Count. Bought in the middle of a job, they're there at once.
--       - Loot goes in three ways: E at a box unloads your whole bag into it ("Unload bag", as a
--         trunk's "Load bag"); a thing in your hands let go at a box is dropped in; a thing
--         thrown at a box, or left lying against one, is in it. Loot only: dropped gear isn't
--         taken. Nothing is taken back out.
--       - Every Boxes.Beat seconds (one clock for every box, a row of lamps on each counting it
--         up) whatever is in the boxes is in the truck: stood in its cargo box as the things
--         they are (server Career/Stack, as the drop-off bay's), so it counts on the clock's
--         "Truck $..." line, rides home and is sold as anything carried to the truck is. What's
--         still in a box as the truck leaves goes with it.
--       - A box can't be broken or moved: it's no building (blasts and demolition are for
--         those), no prop a car knocks over, and a car that drives into one is stopped as by a
--         kerb, with no wear and no fire.
--       - Each is lit and signed to be found in the dark, and marked on the map.
--       - None in a town brawl (nothing is hauled there).
--     false: no boxes in any town, the perk isn't sold (the row stays in the list, so a record
--     that holds its level keeps it), and loot reaches the truck carried, thrown or by the car
--     and the bay, as it did.
Haul.DROP_BOXES = true

Haul.Boxes = {
	Perk = "DropBoxes", -- the upgrade's id (the saved key Career.DropBoxes, the attribute CareerDropBoxes)
	Price = 6000, -- dollars, once (Shared.Economy's UPGRADES holds the same)
	Count = 10, -- boxes in a town at the most
	Apart = 150, -- studs between two boxes at the least
	FromTruck = 180, -- studs from the truck to the nearest box at the least
	Near = 100, -- studs: a building this near a box, or the truck, needs no other
	Beat = 15, -- seconds between takes
	Lamps = 5, -- lamps in the row that counts a beat up (one more lit every Beat / Lamps seconds)
	Wide = 4.2, -- the box: studs along the road...
	Deep = 2.4, -- ...across it...
	High = 4.6, -- ...and up, to its roof
	Out = 12.8, -- studs from the road's centre line to the box's middle (the carriageway ends at 11)
	Step = 8, -- studs along a road between the spots looked at
	Corner = 28, -- studs from a junction's middle that no box stands
	Mouth = 10, -- studs from a driveway's or a front walk's mouth
	Door = 16, -- studs from the spot in front of a building's front door
	Reach = 2, -- studs round a box (and 3 over it) that a thing let go is still dropped in
	Prompt = 8, -- studs "Unload bag" reaches
	Show = 6, -- parcels shown in its mouth at the most
	Say = 9, -- seconds into a job that the crew's told the boxes are out (the title card's gone by 5)
}

return Haul
