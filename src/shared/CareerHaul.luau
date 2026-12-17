-- ModuleScript → ReplicatedStorage.Shared.CareerHaul
-- Getting the haul home (2026-12-16): the car's trunk and the drop-off bay by the truck. Each
-- switch here is one thing the owner asked for, on its own; the server's Career/Storage,
-- Career/TruckLoad and Career/Layby read them.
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

return Haul
