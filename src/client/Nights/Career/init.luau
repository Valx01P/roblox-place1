-- ModuleScript → Client.Nights.Career (folder-module)
-- The career mode, client side (docs/CAREER.md). Every child ModuleScript with an init(ctx) is
-- started here with the night ctx (Audio, Areas, Avatar, Controls, HUD, Hotbar, MonsterFX,
-- Scares), each on its own and pcall'd, so a broken part never takes the rest down:
--   Session  the clock, the fades, the job picker, the shop computer (upgrades, gear,
--            weapons), base camp's light (part A)
--   World    the town's areas, grade and sound beds (T)
--   Carry, Bag, Throw   holding and throwing, the bag on screen, the grenade's arc (C)
--   People   residents' phones, sirens, cuffs, security (P; the police's own client parts, K)
-- (Career-only hotbar items, the axe and grenades, are gated in UI/Hotbar: Config.itemInReach.)

local Night = {}

function Night.init(ctx)
	for _, mod in script:GetChildren() do
		if not mod:IsA("ModuleScript") then
			continue
		end
		task.spawn(function()
			local ok, err = pcall(function()
				local m = require(mod) :: any
				if typeof(m) == "table" and typeof(m.init) == "function" then
					m.init(ctx)
				end
			end)
			if not ok then
				warn("[Career] client " .. mod.Name .. " failed:", err)
			end
		end)
	end
end

return Night
