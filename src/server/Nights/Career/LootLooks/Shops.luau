-- ModuleScript → Server.Nights.Career.LootLooks.Shops
-- The fifth batch (Career/LootLooks): what the shops sell. The tech shop's drone, headset and
-- graphics card; the boutique's handbag, jacket, heels and sunglasses; the gas station's
-- drinks, batteries, oil and cash register. All generated meshes (their templates are in
-- ServerStorage.CreatorStore.Loot). The shops' flat things (the boxed phone, the gift cards, the
-- evening dress) are parts: LootLooks/Flat.
--
-- The projector is not listed: the owner asked for it to stay exactly as it was, so it keeps
-- its old build of parts. A generated one is in the store as `Projector`: add "Projector" to
-- this list to wear it.

return {
	meshes = {
		"Drone",
		"VRHeadset",
		"GraphicsCard",
		"Handbag",
		"DesignerJacket",
		"Heels",
		"Sunglasses",
		"EnergyDrinks",
		"Batteries",
		"MotorOil",
		"Till",
	},
}
