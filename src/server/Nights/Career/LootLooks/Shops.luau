-- ModuleScript → Server.Nights.Career.LootLooks.Shops
-- The fifth batch (Career/LootLooks): what the shops sell. The tech shop's drone, headset and
-- graphics card; the boutique's handbag, jacket, heels and sunglasses; the gas station's
-- drinks, batteries, oil and cash register. All generated meshes (their templates are in
-- ServerStorage.CreatorStore.Loot). The shops' flat things (the boxed phone, the gift cards, the
-- evening dress) are parts: LootLooks/Flat.
--
-- The projector wears its generated mesh since 2026-12-18 (the owner: "make a better projector
-- model, it looks lazy right now"); till then it kept its old build of three parts. Take
-- "Projector" off this list for the old one.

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
		"Projector",
	},
}
