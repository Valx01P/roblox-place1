-- ModuleScript → ReplicatedStorage.Shared.BrawlRides
-- The town brawl's two rides, a flying broom and a flying carpet: their switch, their numbers and
-- their hotbar squares (server Nights/Career/BrawlRides builds one under you and keeps it; client
-- Nights/Career/BrawlRides flies it, poses you on it and runs its sparks). A town brawl only: the
-- squares are a fighter's while a brawl is on, lent by the server part each tick and gone the
-- moment the brawl is over. Nothing here is gear, nothing is bought, nothing is saved.
--   • Its square (a switch: UI/Hotbar.addSwitch, as a pack's): on it at once, wherever you stand
--     or fall; the square again, or E (a pad's X), and you're off it, in the air too.
--   • Flown as a pack is (client Career/Flight): forward goes where you look, Space up, C down,
--     Sprint held goes faster. Both hands stay free: every weapon fires from it with its own aim.
--   • The broom: fast and twitchy, leans hard into it, and flown into a rival at RamSpeed or more
--     it's a blow (the brawl's own for a pack: Shared.Brawl.Hit.Pack). The carpet: slower, slow to
--     wind up, all but level whatever you do: something to stand on and shoot from.
--   • Neither can be shot or broken: nothing of one is in a shot's way (its rider is the target,
--     and has the brawl's health). Out of health you're off it and down, by the brawl's own rules
--     for a fall, and it's yours again the moment you're up.

local Career = require(script.Parent.Nights.Career)
local Config = require(script.Parent.Config)

-- 2026-12-16, the owner: "you can also make it so they can ride a broomstick or flying carpet and
-- fight from that in the air, another flying craft, but only for brawl mode, just fun" (and of
-- the brawl: "brawl mode is way more fun in mid air"). false: no broom and no carpet; a brawl's
-- hotbar and its fighters as they were (nothing else reads this).
local BRAWL_RIDES = true

local R = {
	On = BRAWL_RIDES and Career.Brawl ~= nil,
	Attr = "BrawlRide", -- player attribute: the id of the ride you're on (the server's)
	Boost = "BrawlRideBoost", -- ...true while its rider holds Sprint (everyone's sparks)
	Denied = "BrawlRideDenied", -- ...a count of the presses refused (the square's blink)
	Worn = "BrawlRideWorn", -- the model in your character (attribute Ride: its id)
	Order = { "Broom", "Carpet" },
	Rides = {
		Broom = {
			id = "Broom",
			item = "BrawlBroom", -- its hotbar square
			have = "BrawlRide_Broom", -- player attribute: the square's yours (a fighter, a brawl on)
			Speed = 150, -- studs/s flat out, along your look
			Rise = 75, -- studs/s straight up or down
			Ramp = 0.3, -- seconds to full speed
			Lean = 26, -- degrees the body tips into it, third person (the broom tips with you)...
			LeanFP = 10, -- ...and first
			Boost = 210, -- studs/s with Sprint held...
			BoostRamp = 0.25, -- ...seconds to get there...
			BoostLean = 40, -- ...and the lean at it
			RamSpeed = 70, -- studs/s: into a rival this fast or faster, it's a blow...
			RamReach = 5, -- ...within this many studs of the way you came...
			RamGap = 1, -- ...and no more than one a rival in this many seconds
		},
		Carpet = {
			id = "Carpet",
			item = "BrawlCarpet",
			have = "BrawlRide_Carpet",
			Speed = 105,
			Rise = 55,
			Ramp = 0.55,
			Lean = 7,
			LeanFP = 3,
			Boost = 140,
			BoostRamp = 0.45,
			BoostLean = 11,
		},
	},
	Ceiling = Career.Oxygen.Ceiling, -- studs over the ground under you (the oxygen's and the packs')
}

-- The ride `player` is on (its id), or nil.
function R.on(player: Instance): string?
	local id = player:GetAttribute(R.Attr)
	return if typeof(id) == "string" and R.Rides[id] then id else nil
end

-- The squares: a switch each, after the packs' (or the scooter's, or last).
if R.On then
	local items = {
		Broom = {
			Icon = "🧹",
			Name = "BROOM",
			OnName = "ON BROOM",
			Hint = "Its square: on and off · fly where you look · Space up · C down · Sprint: faster · E: off",
		},
		Carpet = {
			Icon = "🟥",
			Name = "CARPET",
			OnName = "ON CARPET",
			Hint = "Its square: on and off · fly where you look · Space up · C down · Sprint: faster · E: off",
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
	for i, id in R.Order do
		local ride = R.Rides[id]
		local item = items[id]
		item.Attr = ride.have
		item.Only = "Career"
		item.Toggle = true
		Config.Items[ride.item] = item
		if not table.find(Config.ItemOrder, ride.item) then
			table.insert(Config.ItemOrder, at + i, ride.item)
		end
	end
end

return R
