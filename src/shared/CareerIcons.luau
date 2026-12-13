-- ModuleScript → ReplicatedStorage.Shared.CareerIcons
-- Pictures for Career's inventory (client Career/Bag, Career/Inventory): the kit's (the hotbar's:
-- Config.IconImages). Loot shows its own model instead (client Career/LootView): no uploaded loot
-- photos (2026-12-12, docs/CAREER.md "No regulated content").
--   CareerIcons.kit(entry) -> string?      a BagKit entry { id, kind } (or { id = gear id })

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local CareerIcons = {}

function CareerIcons.kit(entry: { [string]: any }): string?
	local id = tostring(entry.id or "")
	local icons = Config.IconImages
	local g = Shared.GearById and Shared.GearById[id]
	return icons[id] or icons["Career" .. id] or (g and g.hotbar and icons[g.hotbar]) or nil
end

return CareerIcons
