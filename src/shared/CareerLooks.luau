-- ModuleScript → ReplicatedStorage.Shared.CareerLooks
-- The one switch for the new looks of what's stolen (docs/LOOT-MODELS.md): the loot models (server
-- Career/LootLooks: generated meshes and better builds), the safes (server Career/SafeLook) and the
-- glint on loot in the dark (client Career/Glint). Server and client both read it here.
--
--   • NEW_LOOT_MODELS = false: everything is as it was before. Every kind of loot is its old
--     build in Career/Loot (or its old Creator Store model), every safe is the old steel box, and
--     nothing glints. None of the new code builds anything; the templates in
--     ServerStorage.CreatorStore.Loot just go unused.
--   • OLD: with the switch on, what's listed here keeps its old look all the same, so one model
--     can be turned down without losing the rest. A loot kind's id ("Phone", "Painting": the ids
--     in Career/Loot's catalogue, and on the gallery's plates), or one of:
--       "TownSafe"   the safes that stand in buildings and open (not the small safe you carry:
--                    that one is the loot kind "Safe")
--       "Glint"      the glint on loot

local Looks = {}

Looks.NEW_LOOT_MODELS = true

Looks.OLD = {
	-- Phone = true,
} :: { [string]: boolean }

-- Whether `id` (a loot kind, "TownSafe" or "Glint") wears its new look.
function Looks.on(id: string): boolean
	return Looks.NEW_LOOT_MODELS and Looks.OLD[id] ~= true
end

return Looks
