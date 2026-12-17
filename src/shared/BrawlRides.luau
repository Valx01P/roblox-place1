-- ModuleScript → ReplicatedStorage.Shared.BrawlRides
-- The town brawl's two rides, a flying broom and a flying carpet: their switch, their numbers and
-- their hotbar squares (server Nights/Career/BrawlRides builds one under you and keeps it; client
-- Nights/Career/BrawlRides flies it, poses you on it and runs its sparks). A town brawl only: the
-- squares are a fighter's while a brawl is on, lent by the server part each tick and gone the
-- moment the brawl is over. Nothing here is gear, nothing is bought, nothing is saved.
--   • Its square (a switch: UI/Hotbar.addSwitch, as a pack's): on it at once, wherever you stand
--     or fall; the square again, or E (a pad's X), and you're off it, in the air too.
--   • Flown as a pack is (client Career/Flight): forward goes where you look, Space up, C down,
--     Sprint held goes faster (RIDE_RUN: a run you feel). Both hands stay free: every weapon
--     fires from it with its own aim.
--   • Into things as a pack goes (RIDE_RAM): at its Ram or more a ride is through a pane, a fence,
--     a lamp post, a building's wall, pitched roof or door, and a tree, a rock, a safe, steel or
--     a slab stops it, by the packs' own path.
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
-- 2026-12-17, the owner: "also the carpet and broomstick should have a shift run mode for the air
-- to go faster". Shift held on one did go faster before that day (measured: the broom 150 to 210
-- studs/s, the carpet 105 to 140), with nothing to say so but a few more sparks behind you. So
-- it's a run you feel: the share a jetpack's rockets add to its speed (110 to 180: so the broom
-- 245, the carpet 170), the view widens as it gets there and the air past you rushes (Run below),
-- a whoosh at the press, and Shift already held as you get on counts. false: Shift on a ride as
-- it was (210 / 140; the view, the wind and the press as they were).
local RIDE_RUN = true
-- 2026-12-17, the owner: "they both should also break thru houses and whatever else like the
-- jetpack and rotor pack do". Flown at its Ram studs/s or more, a ride goes through what a pack
-- goes through and is stopped by what stops a pack, by the packs' own path and at the packs' own
-- costs (server Career/Packs' header, "Into things", and its Packs.crash; client Career/Packs'
-- look ahead; Shared.Nights.Career's PackCrash). false: a ride breaks nothing: whatever you fly
-- into stops you, as it did.
local RIDE_RAM = true
-- 2026-12-17, the owner: "well ideally when you press shift there's like some effect for the
-- broom or carpet, like how the jetpack actually has its rockets turn on and such". A run showed
-- on the ride itself only as more of the same sparks. So with Sprint held a ride lights (server
-- Career/BrawlRides builds the pieces off, client Career/BrawlRides lights them, for everyone,
-- by BrawlRideBoost): the broom's straw glows hot and a long flame streams out of its tail, with
-- smoke left behind it; the carpet's gold lights up and stardust pours off its back edge between
-- two long ribbons; a burst of sparks and a thump at the press, and a hotter light on both.
-- false: a run's sparks as they were. (A part of the run: nothing of it with RIDE_RUN off.)
local RIDE_BLAZE = true

local R = {
	On = BRAWL_RIDES and Career.Brawl ~= nil,
	Attr = "BrawlRide", -- player attribute: the id of the ride you're on (the server's)
	Boost = "BrawlRideBoost", -- ...true while its rider holds Sprint (everyone's sparks)
	-- A run lights the ride (RIDE_BLAZE): what the server names the pieces it builds off, for the
	-- client to light. false: none built, none lit.
	Blaze = RIDE_RUN and RIDE_BLAZE,
	BlazeFlame = "Blaze", -- a ParticleEmitter that's on while its rider holds Sprint...
	BlazeWake = "BlazeWake", -- ...a Trail that is...
	BlazeHot = "Hot", -- ...and a part's attribute (true): it glows (Neon, the ride's hot colour)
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
			Boost = if RIDE_RUN then 245 else 210, -- studs/s with Sprint held...
			BoostRamp = 0.25, -- ...seconds to get there...
			BoostLean = 40, -- ...and the lean at it
			RamSpeed = 70, -- studs/s: into a rival this fast or faster, it's a blow...
			RamReach = 5, -- ...within this many studs of the way you came...
			RamGap = 1, -- ...and no more than one a rival in this many seconds
			-- Going this fast or faster, what you fly into gives (RIDE_RAM). The share of flat out a
			-- pack's Ram is of its Speed: under what's left of flat out with the view tipped down
			-- (130), so simply flying into a wall goes through it; a wall's fifth off leaves enough
			-- for the next (120); and drifting up to one, or setting off beside it, breaks nothing.
			Ram = if RIDE_RAM then 115 else nil,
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
			Boost = if RIDE_RUN then 170 else 140,
			BoostRamp = 0.45,
			BoostLean = 11,
			Ram = if RIDE_RAM then 80 else nil, -- (as the broom's: view tipped down 91, a wall later 84)
		},
	},
	-- How a run feels to its rider (RIDE_RUN; nil: none of it).
	Run = if RIDE_RUN
		then {
			Fov = 14, -- degrees the view widens by at Boost (a run on your feet: 10)...
			FovRate = 6, -- ...and how fast it gets there and back (1/s)
			Wind = 0.16, -- the air past you, this much louder at Boost (flat out it's 0.32)...
			WindPitch = 0.18, -- ...and higher
			Whoosh = 0.22, -- the whoosh at the press (Sounds.Swing), this loud...
			WhooshPitch = 0.55, -- ...and pitched down
		}
		else nil,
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
			Hint = "Its square: on, off · Space up · C down · Shift: faster · E: off",
		},
		Carpet = {
			Icon = "🟥",
			Name = "CARPET",
			OnName = "ON CARPET",
			Hint = "Its square: on, off · Space up · C down · Shift: faster · E: off",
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
