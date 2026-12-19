-- ModuleScript → Server.Nights.Career.Neighborhood.Landmarks
-- The landmark buildings on the town's reserved plots (docs/CAREER.md, phases 2, 2b and 2d): the
-- shop (the electronics store, the jewelry store or the boutique, as the seed has it), the
-- apartment block, the estate, the police station, the abandoned house and the gas station.
-- Neighborhood/init (agent T) calls `Landmarks.build(root, out, plots)` once the roads and plots
-- exist. Each building is its own module (on LandmarkKit); each gets the plot T reserved for it:
-- `plots[name] = { cf, size (x across, z deep), curb, exit? }`, cf at the plot's ground centre
-- with its LookVector toward the street, built relative to that plot only.
--   • The shop's plot: `plots.Shop` (its `variant` or `kind` "TechShop" | "JewelryStore" |
--     "Boutique", default the tech shop), else the variant's own key: `plots.Boutique`,
--     `plots.JewelryStore` or `plots.TechShop` (the first there).
--   • Every shop (2026-12-18, Layout.ALL_SHOPS): `plots.Shop2` and `plots.Shop3` carry the other
--     two variants and are built the same way, each by its own module. Without them, one shop.
--   • The bank: `plots.Bank` (Layout.BANK; Neighborhood/Bank).
--   • The gas station: `plots.GasStation` (76 × 54, on a through road).
--   • Every building's record goes on `out.Houses` (the phase-2 house fields).
--   • The station's lot also sets `out.PoliceStation = { house, bays, exit }`.
--   • One failing building only warns: the rest still go up. They yield between buildings.
--   • Re-entrant: no state is kept here or in the building modules between builds; a second
--     build into a fresh root (after Neighborhood.destroy) starts clean.

local Parts = require(script.Parent.Parts)

local Landmarks = {}

-- Plot name → building module (the order they go up in; the shop is picked per build).
local ORDER = {
	{ plot = "Apartments", module = "Apartments" },
	{ plot = "Police", module = "PoliceStation" },
	{ plot = "Mansion", module = "Mansion" },
	{ plot = "Abandoned", module = "Abandoned" },
	{ plot = "GasStation", module = "GasStation" },
	{ plot = "Bank", module = "Bank" },
	{ plot = "Lab", module = "Lab" },
	{ plot = "Prison", module = "Prison" }, -- (Neighborhood/Prison: where an arrest ends up, Career/Jail)
	{ plot = "Burger", module = "BurgerPlace" },
	{ plot = "Casino", module = "Casino" }, -- (Layout.CASINO; Neighborhood/Casino's own switch, Casino.ON)
	{ plot = "Dealership", module = "Dealership" },
	{ plot = "TruckStop", module = "TruckStop" },
	{ plot = "Motel", module = "Motel" },
	{ plot = "Hotel", module = "Hotel" },
	-- (One more roadside building: its row here, e.g. { plot = "Burger", module = "BurgerPlace" },
	-- and its row in Layout's EXTRAS, which reserves `plots.Burger`.)
}
-- The shop slot's variants (each its own module of that name), in the order their keys are tried.
local SHOPS = { "Boutique", "JewelryStore", "TechShop" }

-- The shop: (its plot, its module's name), or nil.
local function shopOf(plots: { [string]: any }): (any, string?)
	local shop = plots.Shop
	if shop then
		local v = shop.variant or shop.kind
		return shop, if typeof(v) == "string" and table.find(SHOPS, v) then v else "TechShop"
	end
	for _, name in SHOPS do
		if plots[name] then
			return plots[name], name
		end
	end
	return nil, nil
end

local function count(inst: Instance): (number, number)
	local parts, lights = 0, 0
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("Light") then
			lights += 1
		end
	end
	return parts, lights
end

function Landmarks.build(root: Instance, out: { [string]: any }, plots: { [string]: any })
	out.Houses = out.Houses or {}
	local folder = Parts.folder("Landmarks", root)
	local built: { string } = {}
	local t0 = os.clock()
	plots = plots or {}
	local order = {}
	local shopPlot, shopModule = shopOf(plots)
	if shopPlot and shopModule then
		table.insert(order, { plot = shopModule, module = shopModule, at = shopPlot })
	end
	-- (The other two shops, Layout.ALL_SHOPS: each plot names its own variant.)
	for _, key in { "Shop2", "Shop3" } do
		local p = plots[key]
		local v = p and (p.variant or p.kind)
		if p and typeof(v) == "string" and table.find(SHOPS, v) and v ~= shopModule then
			table.insert(order, { plot = v, module = v, at = p })
		end
	end
	for _, entry in ORDER do
		table.insert(order, { plot = entry.plot, module = entry.module, at = plots[entry.plot] })
	end
	for _, entry in order do
		local plot = entry.at
		local mod = script.Parent:FindFirstChild(entry.module)
		if plot and mod and mod:IsA("ModuleScript") then
			local ok, res, extra = pcall(function()
				local Building = (require :: any)(mod)
				return Building.build(folder, plot)
			end)
			if ok and typeof(res) == "table" then
				table.insert(out.Houses, res)
				if entry.plot == "Police" and typeof(extra) == "table" then
					out.PoliceStation = { house = res, bays = extra.bays, exit = extra.exit }
				end
				local m = res.model
				local parts, lights = 0, 0
				if typeof(m) == "Instance" then
					parts, lights = count(m)
				end
				table.insert(built, string.format("%s %d/%d", entry.plot, parts, lights))
			else
				warn("[Career] landmark " .. entry.plot .. " failed: " .. tostring(res))
			end
			task.wait()
		end
	end
	local parts, lights = count(folder)
	print(
		string.format(
			"[Career] landmarks: %s (parts/lights) · all %d parts, %d lights, %.2fs",
			if #built > 0 then table.concat(built, ", ") else "none",
			parts,
			lights,
			os.clock() - t0
		)
	)
end

return Landmarks
