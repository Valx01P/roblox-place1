-- ModuleScript → Server.Nights.Career.LootLooks.Safe
-- The small safe you carry (the loot kind "Safe"): the same face as the safes that stand in
-- buildings and open (Career/SafeLook builds both).

local SafeLook = require(script.Parent.Parent.SafeLook)

return {
	builds = {
		Safe = function(): (Model, BasePart)
			return SafeLook.loot()
		end,
	},
}
