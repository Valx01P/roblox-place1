-- ModuleScript → Server.Nights.Career.LootLooks.Moped
-- The loot kind "Moped" (Career/Loot; Shared's MOPEDS, 2026-12-15, the owner: "it is a heavy
-- object, so you can take it and sell it"): a moped as a thing to carry, the same parts as the
-- one that's ridden (Career/MopedLook.loot). Career/Moped paints it the colour of the one it was.
-- With the switch off there's no such kind, and this pack has nothing in it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage.Shared.Nights.Career)

if not Shared.Moped then
	return { builds = {} }
end

local MopedLook = require(script.Parent.Parent.MopedLook)

return {
	builds = {
		Moped = function(): (Model, BasePart)
			-- (the colour of the one it was: Career/Moped says, just before it asks for it)
			local paint = MopedLook.nextPaint
			MopedLook.nextPaint = nil
			return MopedLook.loot(paint)
		end,
	},
}
