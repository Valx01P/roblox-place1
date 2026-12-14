-- ModuleScript → Server.Nights.Career.LootLooks.Household
-- The third batch (Career/LootLooks): the rest of what a plain home has, from the kitchen, the
-- garage and the kids' room. Generated meshes (`meshes`: their templates are in
-- ServerStorage.CreatorStore.Loot), seven of them in place of the Creator Store models those kinds
-- wore (the globe, the teddy, the basketball, the extinguisher, the books, the cooler, the rocking
-- horse), so the whole set is one style. Built here from parts: the coin jar (the generator makes
-- glass a solid white, twice: a jar you can't see into).

local Kit = require(script.Parent.Kit)

local box, ycyl = Kit.box, Kit.ycyl
local V = Vector3.new
local rgb = Color3.fromRGB
local METAL = Enum.Material.Metal
local GLASS = Enum.Material.Glass

local builds: { [string]: () -> (Model, BasePart) } = {}

-- A glass jar of loose change with a slotted lid: the coins show through the glass, faces out
-- round the wall and lying every way on top of the heap.
builds.CoinJar = function()
	local m = Instance.new("Model")
	local glass = rgb(198, 224, 228)
	local clear = { sh = "Cyl", r = V(0, 0, 90), t = 0.62, rf = 0.12 }
	local handle = box(m, 0.56, 0.52, 0.52, 0, 0.28, 0, glass, GLASS, clear)
	box(m, 0.06, 0.42, 0.42, 0, 0.59, 0, glass, GLASS, clear)
	ycyl(m, 0.03, 0.5, 0, 0.015, 0, rgb(168, 198, 204), GLASS, 0.15)
	-- (the lid: a rim, the cap, the slot)
	ycyl(m, 0.025, 0.47, 0, 0.625, 0, rgb(112, 114, 120), METAL)
	ycyl(m, 0.09, 0.45, 0, 0.675, 0, rgb(156, 158, 164), METAL, 0.1)
	box(m, 0.2, 0.01, 0.035, 0, 0.722, 0, rgb(20, 20, 22))
	-- (the heap: its shadowed middle, then the coins you see)
	ycyl(m, 0.3, 0.44, 0, 0.18, 0, rgb(120, 96, 52), METAL)
	local metals = { rgb(214, 176, 82), rgb(198, 200, 206), rgb(178, 106, 64), rgb(226, 190, 96) }
	local rng = Random.new(7) -- (the same jar every time)
	local function coin(x: number, y: number, z: number, r: Vector3)
		local d = rng:NextNumber(0.1, 0.14)
		local c = metals[rng:NextInteger(1, #metals)]
		box(m, 0.02, d, d, x, y, z, c, METAL, { sh = "Cyl", r = r, rf = 0.2 })
	end
	for ring = 0, 1 do
		for i = 0, 8 do
			local a = (i + ring * 0.5) * 40 + rng:NextNumber(-6, 6)
			local rad = math.rad(a)
			coin(
				math.cos(rad) * 0.215,
				0.1 + ring * 0.13 + rng:NextNumber(-0.02, 0.02),
				math.sin(rad) * 0.215,
				V(0, -a, rng:NextNumber(-25, 25))
			)
		end
	end
	for i = 0, 6 do
		local rad = math.rad(i * 51)
		local out = if i == 0 then 0 else 0.13
		coin(
			math.cos(rad) * out,
			0.345 + rng:NextNumber(0, 0.03),
			math.sin(rad) * out,
			V(rng:NextNumber(-28, 28), 0, 90 + rng:NextNumber(-28, 28))
		)
	end
	m.WorldPivot = CFrame.identity
	return m, handle
end

return {
	builds = builds,
	meshes = {
		"Perfume",
		"Drill",
		"Toaster",
		"Toolbox",
		"Speaker",
		"RecordPlayer",
		"Microwave",
		"Vase",
		"Globe",
		"Teddy",
		"Basketball",
		"Extinguisher",
		"OldBooks",
		"Cooler",
		"RockingHorse",
	},
}
