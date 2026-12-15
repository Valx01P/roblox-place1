-- ModuleScript → ReplicatedStorage.Shared.CareerTruck
-- What's in the crew's truck is what lies in it (2026-12-15). Server Career/TruckLoad and
-- Career/Storage (the load itself), client Career/BagBar and UI/Hotbar (the bag on the hotbar)
-- all read the switch here.
--
-- The owner, 2026-12-15: "also when you throw objects into a truck, they aren't there
-- symbolically, you should have to throw each of them into the truck one by one and they'll be
-- physical objects in there, so you know how the bottom screen has the q for pages, add a b
-- button next to it that is for switching to your bag, so you can throw stuff from out there".
--
--   • PHYSICAL = true:
--       - A thing thrown or set down in the truck's cargo box stays there as the object it is,
--         for everyone to see, and it's loaded for as long as it lies in the box: taken out or
--         knocked out again, it isn't. What lies in the box at 7 AM is the haul.
--       - Nothing is handed over in one go: the truck's "Unload bag" and "Unload car" prompts
--         are gone. What's in your bag comes out one thing at a time, into your hands, from the
--         hotbar's bag page (the BAG chip beside the page chip, or B), to be thrown in.
--     false: as it was till 2026-12-15. A thing let go in the box is counted and gone, the two
--     prompts unload a whole bag or trunk, B is only the flashlight's crank and there's no chip.

--
-- The owner, 2026-12-15: "also when i come back to base camp from a heist, all the loot should
-- be in my truck, in the same way that i placed it, and ensure it isnt floating in the truck
-- when i return".
--
--   • RIDES_HOME = true (it needs PHYSICAL): what lies in the box at 7 AM is still lying there
--     when the truck's back at base camp, each thing where it lay in the truck and the same way
--     up, the same objects. Wherever the truck is moved to (home, out to the next job with what
--     wasn't sold), what lies in its box goes with it as one. Set down again there: a thing with
--     air under it (it was still falling, or what it stood on didn't come) is lowered onto the
--     floor or the thing below, and everything's anchored. Nobody's stood where a thing lies.
--     false (with PHYSICAL): what lay in the box is taken up at 7 AM and heaped behind the ramp
--     at base, as the haul always was.

local Truck = {}

Truck.PHYSICAL = true
Truck.RIDES_HOME = true

Truck.Load = {
	Scan = 0.25, -- seconds between looks at what lies in the box (the count, what's been taken out)
	-- A thing flying into the box (so it stays in: the back's open, the walls and the pile bounce).
	EnterMax = 36, -- studs/s it comes in at, at the most
	BoxMax = 48, -- ...and that anything in there ever moves at
	Hit = 9, -- studs/s its velocity changes by in a frame, falling aside: it struck something
	Keep = 0.3, -- of its speed along the floor it keeps then
	Hop = 0.15, -- of its bounce upward
	Roll = 0.3, -- of its spin
	Over = 0.25, -- studs round a thing taken out: what stood on it comes down
	-- The bag's page.
	TakeGap = 0.25, -- seconds between two things taken out of a bag
	Tap = 0.22, -- seconds: B let go sooner is the bag's key, held longer the crank's (client)
}

-- RIDES_HOME: the load set down again where the truck stops.
Truck.Ride = {
	Lift = 0.3, -- studs a thing is raised for the look under it (what it rests on is clear of it then)
	Reach = 14, -- studs down that look goes
	Gap = 0.08, -- studs of air under a thing before it's lowered (less: it's resting)
	Sunk = 0.25, -- studs its lowest point is under the floor's top before it's lifted back onto it
	Stand = Vector3.new(2.6, 5.6, 2.6), -- the room a body takes: a spot to stand with loot in it is given up
	Step = 1.6, -- studs of that from the floor up that don't count (a small thing is stood on)
}

return Truck
