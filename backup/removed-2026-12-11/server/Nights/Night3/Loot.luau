-- ModuleScript → Server.Nights.Night3.Loot
-- Searching Blackwick Isle (Game.Search). Every map piece records what can be rummaged through in
-- out.Containers (sarcophagi, urns, chests, crates, shrouds, robes, the keeper's coffins) and what
-- can be read in out.Notes; this module builds the basement's and the temple's extras (the iron
-- reliquary cage, the rockfalls, chests, urns, notes), registers it all, and every round deals the
-- loot out at random, so nothing is ever in the same place twice. Each KEY goes into something at
-- one named place of its area, and the paper names that place and one other (Loot.keyPlace: "the
-- robing room or the cistern"), so a search is a search, not a sweep of the whole island:
--
--   Basement  the RELIQUARY KEY (the iron cage in the ossuary keeps a SIGIL STONE), one more sigil
--             stone, batteries, coins, notes, and a husk curled up in something. A rockfall blocks
--             the west OR the east passage out of the chamber: a different way round every round.
--   Temple    the VESTRY KEY (the vestry keeps the one hammer you can count on, and salt),
--             batteries, coins, notes, a husk.
--   Island    the TOMB KEY (the keeper's tomb in the cliff graveyard: the boat's SPARK PLUG lies in
--             one of his coffins), the LOCKER KEY (the fisherman's locker on the dock: fuel),
--             FuelHidden FUEL CANS, salt, batteries, coins, notes, husks. Plenty stays empty: the
--             landmarks have more to search than there is to find (Hides adds a crate, chest or
--             jar at each).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(ReplicatedStorage.Shared.Nights.Night3)
local Kit = require(script.Parent.Kit)

local Loot = {}

local GROUP = "Night3"
local BF, TF = Data.Layout.BF, Data.Layout.TF
local C = Kit.C
local W = Kit.W
local M = Enum.Material
local rng = Random.new(4242)

local Game
local data: { [string]: any }
local api: { [string]: any }
local folder: Folder
local lists: { [string]: { any } } = { Basement = {}, Temple = {}, Vestry = {}, Island = {}, Tomb = {}, Locker = {} }
local relicPrompt: ProximityPrompt? = nil
local relicModel: Model? = nil
local lockerContainer = nil
local lockerOpen = false
local blocked = "West"

local PALE = Color3.fromRGB(226, 222, 206)

-- Lines found in the dark ---------------------------------------------------------------------------

local NOTES = {
	Basement = {
		'A hymn sheet: "Keep the candles lit. It cannot walk in the light."',
		"A child's tooth in red cloth. Someone's charm.",
		'Shaky writing: "The husks were Choir once. Don\'t let them hold you."',
		"A list of supplies: candles, salt, rope. Rope. Rope. Rope.",
		'Scratched into the lid: "BROTHER ELIAS HID THE CAGE KEY FROM THEM. NOW THEY HAVE HIM."',
		'Under a cot: "The masked ones pray down here. Never run near them. Never light their faces."',
	},
	Temple = {
		'A sermon, half burnt: "We called it to make the island ours. Now we are its."',
		"Forty-one tally marks inside the lid. Forty-one offerings.",
		"A folded robe, stitched inside: BROTHER ALDOUS. Still warm.",
		'A torn hymnal page: "When the last candle gutters, the door is the only prayer. Pry it open."',
		'A vigil roster: "Masks on for the hymn. It passes over a face it cannot see." Most names crossed out.',
	},
	Island = {
		'A letter, never sent: "If the bells stop ringing, don\'t come looking for me."',
		"Candle stubs, and a muddy footprint far too long to be a man's.",
		"A child's drawing: a tall, faceless black shape behind every house.",
		"A tide table. Tonight is circled: LAST BOAT.",
		"A fisherman's tally: \"Boat's shipping water. Bail her before you start her.\"",
		'A ledger: "Boat fuel seized by the Choir. Cans kept in the huts, the tower and the wreck."',
	},
}

local function names(): string
	local list = {}
	for _, p in Game.Nights.participants() do
		table.insert(list, string.upper(p.DisplayName))
	end
	if #list == 0 then
		return "(the page is torn)"
	end
	return table.concat(list, ", ")
end

-- Building ---------------------------------------------------------------------------------------------

local function searchable(part: BasePart, spec: { [string]: any })
	return Kit.searchable(data, part, spec)
end

-- A heap of slabs and a broken vault rib filling a passage (x0..x1 across z 94..102).
local function rockfall(x: number, side: number): Model
	local m = Instance.new("Model")
	m.Name = "Rockfall"
	local stone = C.CryptStone
	Kit.part(
		m,
		Vector3.new(6, 13, 8),
		Kit.CF(x, BF + 6.5, 98),
		Color3.new(),
		M.SmoothPlastic,
		{ Transparency = 1, CastShadow = false, CanQuery = false, Name = "RockfallBlock" }
	)
	local layers = {
		{ y = 0, n = 4, s = 3.4 },
		{ y = 1.6, n = 3, s = 3 },
		{ y = 3.1, n = 2, s = 2.6 },
		{ y = 4.5, n = 1, s = 2.4 },
	}
	for _, l in layers do
		for k = 1, l.n do
			local z = 94 + 8 * (k - 0.5) / l.n + rng:NextNumber(-0.6, 0.6)
			local sz = Vector3.new(
				l.s * rng:NextNumber(1.1, 1.6),
				l.s * rng:NextNumber(0.6, 0.9),
				l.s * rng:NextNumber(0.9, 1.2)
			)
			Kit.part(
				m,
				sz,
				Kit.CF(x + rng:NextNumber(-1.2, 1.2), BF + l.y + sz.Y * 0.4, z)
					* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber() * 6, rng:NextNumber(-0.3, 0.3)),
				stone:Lerp(C.CryptDark, rng:NextNumber()),
				M.Slate
			)
		end
	end
	-- The rib that came down with it, one end on the floor, one on the heap.
	Kit.part(
		m,
		Vector3.new(1.4, 1.2, 12),
		Kit.CF(x + side * 3, BF + 3.6, 98) * CFrame.Angles(math.rad(34), side * 0.25, 0),
		C.CryptStone,
		M.Slate
	)
	for _ = 1, 6 do
		Kit.part(
			m,
			Vector3.one * rng:NextNumber(0.6, 1.3),
			Kit.CF(x + side * rng:NextNumber(3.5, 7), BF + 0.3, rng:NextNumber(94.8, 101.2))
				* CFrame.Angles(rng:NextNumber(), rng:NextNumber() * 6, rng:NextNumber()),
			stone,
			M.Slate,
			{ CanCollide = false }
		)
	end
	Kit.deco(
		m,
		Vector3.new(8, 0.05, 7.4),
		Kit.CF(x + side * 4, BF + 0.03, 98),
		Color3.fromRGB(70, 66, 60),
		M.Slate,
		{ Transparency = 0.3 }
	)
	m.Parent = folder
	return m
end

-- The reliquary: an iron cage on a plinth in the ossuary's corner, padlocked, a sigil stone on a
-- cushion inside and two candles keeping it company.
local function reliquary()
	local m = Instance.new("Model")
	m.Name = "Reliquary"
	m.Parent = folder
	local x0, x1, z0, z1 = 117.7, 122.3, 114.7, 120.3
	local top = BF + 6.6
	Kit.block(m, 117.3, BF, 114.3, 122.7, BF + 1, 120.7, C.CryptDark, M.Slate)
	local function bar(x: number, z: number, d: number?)
		Kit.part(m, Vector3.new(d or 0.18, top - BF - 1, d or 0.18), Kit.CF(x, (BF + 1 + top) / 2, z), C.Iron, M.Metal)
	end
	for _, c in { { x0, z0 }, { x1, z0 }, { x0, z1 }, { x1, z1 } } do
		bar(c[1], c[2], 0.36)
	end
	for x = x0 + 0.8, x1 - 0.5, 0.9 do
		bar(x, z0)
		bar(x, z1)
	end
	for z = z0 + 0.8, z1 - 0.5, 0.9 do
		bar(x1, z)
	end
	for _, z in { 115.5, 119.5 } do
		bar(x0, z)
	end
	Kit.block(m, x0 - 0.2, top, z0 - 0.2, x1 + 0.2, top + 0.3, z1 + 0.2, C.Iron, M.Metal)
	-- The door (front, facing the room), hinged at its south edge.
	local door = Instance.new("Model")
	door.Name = "CageDoor"
	local stile =
		Kit.part(door, Vector3.new(0.3, top - BF - 1.1, 0.3), Kit.CF(x0, (BF + 1 + top) / 2, 116.25), C.Iron, M.Metal)
	for _, z in { 116.9, 117.6, 118.3 } do
		Kit.part(door, Vector3.new(0.18, top - BF - 1.2, 0.18), Kit.CF(x0, (BF + 1 + top) / 2, z), C.Iron, M.Metal)
	end
	for _, y in { BF + 1.3, top - 0.3 } do
		Kit.part(door, Vector3.new(0.22, 0.22, 2.5), Kit.CF(x0, y, 117.5), C.Iron, M.Metal)
	end
	Kit.part(door, Vector3.new(0.3, 0.5, 0.42), Kit.CF(x0 - 0.2, BF + 3.6, 118.6), C.Rust, M.CorrodedMetal, {
		CanCollide = false,
	})
	door.PrimaryPart = stile
	door.Parent = m
	-- Inside: the cushion, a skull, candles.
	Kit.deco(m, Vector3.new(1.8, 0.3, 1.8), Kit.CF(120.3, BF + 1.15, 117.5), Color3.fromRGB(80, 16, 22), M.Fabric)
	Kit.skull(m, Kit.CF(121.6, BF + 1.45, 119.4) * CFrame.Angles(0, math.rad(-120), 0), 0.9)
	local flame = Kit.candle(m, Kit.CF(121.5, BF + 1, 115.5), 1.2, true)
	Kit.candle(m, Kit.CF(119, BF + 1, 119.6), 0.7, false)
	if flame then
		Kit.flameLight(flame, nil, 9, 0.8, false, 0.2)
	end
	data.Reliquary = {
		Door = door,
		Hinge = CFrame.new(W(x0, BF + 3.8, 115.95)),
		Item = Kit.CF(120.3, BF + 1.3, 117.5) * CFrame.Angles(0, 0.4, 0),
	}
end

local function basement()
	reliquary()
	data.Rockfalls = { West = rockfall(-61, 1), East = rockfall(61, -1) }
	for _, p in { { 95.5, 80.6 }, { 121.2, 90 }, { 98, 119.5 } } do
		local pot, lid, open = Kit.urn(folder, Kit.CF(p[1], BF, p[2]), 1)
		searchable(pot, { label = "Bone urn", lid = lid, lidOpen = open, area = "Basement", place = "Ossuary" })
		Kit.bones(folder, Kit.CF(p[1] + 1.2, BF, p[2] - 0.8), rng, 2)
	end
	for _, c in { Kit.CF(45, BF, 8.7) * CFrame.Angles(0, math.pi, 0), Kit.CF(63, BF, 26.3) } do
		local chest, lid, open = Kit.chest(folder, c, 2.8, 1.4, 1.8, C.WoodDark)
		searchable(chest, { label = "Footlocker", lid = lid, lidOpen = open, area = "Basement", place = "Robing" })
	end
	for _, p in { { -22, 9 }, { 22, 27 } } do
		local heap = Kit.robeHeap(folder, Kit.CF(p[1], BF, p[2]) * CFrame.Angles(0, rng:NextNumber() * 6, 0), rng)
		local part = heap:FindFirstChildWhichIsA("BasePart") :: BasePart
		searchable(part, { label = "Robes", time = 1, noise = 6, area = "Basement", place = "Hall" })
	end
	local hall, hl, ho = Kit.chest(folder, Kit.CF(-14, BF, 1.6) * CFrame.Angles(0, math.pi, 0), 3.2, 1.7, 1.9)
	searchable(hall, { label = "Bread chest", lid = hl, lidOpen = ho, area = "Basement", place = "Hall" })
	local cis, cl, co = Kit.chest(folder, Kit.CF(-75, BF, 13) * CFrame.Angles(0, -math.pi / 2, 0), 3, 1.6, 1.9)
	searchable(cis, { label = "Sodden chest", lid = cl, lidOpen = co, area = "Basement", place = "Cistern" })
	-- More to search: a grave urn in the west crypt, an ash jar by the cistern's east door.
	for _, e in { { -92.6, 79.5, "Grave urn", "Crypt" }, { -33, 31, "Ash jar", "Cistern" } } do
		local pot, lid, open = Kit.urn(folder, Kit.CF(e[1], BF, e[2]), 0.95)
		searchable(pot, { label = e[3], lid = lid, lidOpen = open, area = "Basement", place = e[4] })
	end
	for _, p in { { -106, 40, 0.05 }, { 106, 64, -0.08 } } do
		local s = Kit.shroud(folder, Kit.CF(p[1], BF, p[2]) * CFrame.Angles(0, p[3], 0), rng)
		searchable(s, { label = "Shroud", time = 1.8, noise = 8, area = "Basement", place = "Corridor" })
	end
	-- The Choir's robe chests in the robing room, opposite the footlockers.
	for _, c in { Kit.CF(72, BF, 8.7) * CFrame.Angles(0, math.pi, 0), Kit.CF(45, BF, 26.3) } do
		local chest, lid, open = Kit.chest(folder, c, 3, 1.5, 1.8, C.Robe:Lerp(C.WoodDark, 0.55))
		searchable(chest, { label = "Robe chest", lid = lid, lidOpen = open, area = "Basement", place = "Robing" })
	end
	-- A stone trough heaped with loose bones in front of the ossuary's skull wall (you dig).
	local trough = Kit.part(
		folder,
		Vector3.new(3.6, 1.1, 1.7),
		Kit.CF(108, BF + 0.55, 119.4),
		C.CryptStone:Lerp(C.CryptDark, 0.4),
		M.Limestone,
		{ Name = "Trough" }
	)
	Kit.bones(folder, Kit.CF(107.2, BF + 1.1, 119.4), rng, 3)
	Kit.bones(folder, Kit.CF(109, BF + 1.1, 119.2), rng, 2)
	Kit.skull(folder, Kit.CF(108.3, BF + 1.5, 119.5) * CFrame.Angles(0, math.pi + 0.4, 0.2), 0.95)
	searchable(
		trough,
		{ label = "Bone trough", time = 1.8, noise = 12, sound = "N3Bones", area = "Basement", place = "Ossuary" }
	)
	-- Someone's satchel, sodden, in the water slopped over the cistern's lip.
	local satchel = Kit.part(
		folder,
		Vector3.new(1.4, 0.6, 1),
		Kit.CF(-56, BF + 0.3, 31.6) * CFrame.Angles(0, 0.5, math.rad(-6)),
		Color3.fromRGB(58, 42, 30),
		M.Fabric,
		{ Name = "Satchel" }
	)
	Kit.deco(folder, Vector3.new(0.12, 0.08, 2.2), satchel.CFrame * CFrame.new(0.3, -0.26, 0.4), C.Rope, M.Fabric)
	searchable(satchel, { label = "Drowned satchel", time = 1.1, noise = 6, area = "Basement", place = "Cistern" })
	-- Flour sacks slumped against the refectory's west wall (its face is at x -28).
	local sack = Kit.part(
		folder,
		Vector3.new(1.5, 1.9, 1.1),
		Kit.CF(-26.6, BF + 0.95, 20) * CFrame.Angles(0, 0.2, math.rad(-8)),
		Color3.fromRGB(150, 138, 112),
		M.Fabric,
		{ Name = "Sack" }
	)
	Kit.part(
		folder,
		Vector3.new(1.4, 1.7, 1.05),
		Kit.CF(-26.7, BF + 0.85, 21.6) * CFrame.Angles(0, -0.3, math.rad(-10)),
		Color3.fromRGB(132, 120, 96),
		M.Fabric
	)
	Kit.deco(
		folder,
		Vector3.new(1.9, 0.9, 1.1),
		Kit.CF(-24.8, BF + 0.45, 20.6) * CFrame.Angles(0, 1.2, 0),
		Color3.fromRGB(140, 128, 104),
		M.Fabric,
		{ CastShadow = true }
	)
	searchable(sack, { label = "Flour sacks", time = 1.3, noise = 6, area = "Basement", place = "Hall" })
	-- The Book of Offerings on the altar, and a diary on a bed.
	local book = Kit.book(folder, Kit.CF(-5.3, BF + 4.1, 116.3) * CFrame.Angles(0, 0.15, 0))
	Kit.readable(data, book, "Book of Offerings", function()
		return "THE BOOK OF OFFERINGS. Newest page: " .. names() .. '. Below: "Let it be enough this time."'
	end)
	local diary = Kit.paper(folder, Kit.CF(54, BF + 1.8, 30) * CFrame.Angles(0, 0.4, 0))
	Kit.readable(
		data,
		diary,
		"Diary",
		'A diary: "Tonight we call it up. We\'ll never be hungry again. I am so hungry."'
	)
end

local function temple()
	-- The scriptorium desk's drawer, sticking out of its front.
	local desk = data.TempleDesk :: BasePart
	local drawer = Kit.part(
		folder,
		Vector3.new(1.6, 0.7, 2.6),
		CFrame.new(desk.Position + Vector3.new(-desk.Size.X / 2 + 0.7, desk.Size.Y / 2 - 0.7, 0)),
		C.Wood,
		M.Wood,
		{ CanCollide = false, Name = "Drawer" }
	)
	searchable(drawer, {
		label = "Desk drawer",
		time = 1.1,
		lid = drawer,
		lidOpen = drawer.CFrame * CFrame.new(-1.3, 0, 0),
		area = "Temple",
		place = "Scriptorium",
	})
	local sermon =
		Kit.paper(folder, CFrame.new(desk.Position + Vector3.new(1.6, desk.Size.Y / 2, -1)) * CFrame.Angles(0, 0.3, 0))
	Kit.readable(
		data,
		sermon,
		"Sermon",
		'On the desk: "It cannot be bargained with. It does not keep the light. It eats it."'
	)
	local bc, bl, bo = Kit.chest(folder, Kit.CF(56, TF, 94.4) * CFrame.Angles(0, math.pi / 2, 0), 3, 1.6, 1.9)
	searchable(bc, { label = "Book chest", lid = bl, lidOpen = bo, area = "Temple", place = "Scriptorium" })
	-- An offering bowl on a stand before the idol.
	Kit.part(folder, Vector3.new(1.1, 1.6, 1.1), Kit.CF(0, TF + 2.4 + 0.8, 134.6), C.TempleDark, M.Basalt)
	local bowl = Kit.part(
		folder,
		Vector3.new(0.7, 2.8, 2.8),
		Kit.CF(0, TF + 2.4 + 1.95, 134.6) * CFrame.Angles(0, 0, math.rad(90)),
		C.Iron,
		M.CorrodedMetal,
		{ Shape = Enum.PartType.Cylinder, Name = "OfferingBowl" }
	)
	Kit.deco(folder, Vector3.new(0.1, 2.3, 2.3), bowl.CFrame * CFrame.new(0.32, 0, 0), C.WaxRed, M.SmoothPlastic).Shape =
		Enum.PartType.Cylinder
	searchable(bowl, { label = "Offering bowl", time = 1.2, noise = 6, area = "Temple", place = "Sanctum" })
	-- A collection box on a post in the narthex.
	Kit.part(folder, Vector3.new(0.9, 2.6, 0.9), Kit.CF(-31, TF + 1.3, 47), C.WoodDark, M.Wood)
	local box, xl, xo = Kit.chest(folder, Kit.CF(-31, TF + 2.6, 47) * CFrame.Angles(0, -math.pi / 2, 0), 1.6, 0.9, 1.2)
	searchable(box, { label = "Alms box", time = 1, lid = xl, lidOpen = xo, area = "Temple", place = "Narthex" })
	for _, p in { { -27, 70 }, { 27, 108 } } do
		local heap = Kit.robeHeap(folder, Kit.CF(p[1], TF, p[2]) * CFrame.Angles(0, rng:NextNumber() * 6, 0), rng)
		local part = heap:FindFirstChildWhichIsA("BasePart") :: BasePart
		searchable(part, { label = "Robes", time = 1, noise = 6, area = "Temple", place = "Hall" })
	end
	local coffer, cl, co =
		Kit.chest(folder, Kit.CF(-33.6, TF, 116) * CFrame.Angles(0, -math.pi / 2, 0), 3.2, 1.8, 2, C.TempleDark)
	coffer.Material = M.Limestone
	cl.Material = M.Limestone
	searchable(
		coffer,
		{ label = "Stone coffer", time = 1.8, noise = 14, lid = cl, lidOpen = co, area = "Temple", place = "Hall" }
	)
	local sc, sl, so = Kit.chest(folder, Kit.CF(25.5, TF, 187.6), 3, 1.6, 1.9, C.WoodDark)
	searchable(sc, { label = "Chest", lid = sl, lidOpen = so, area = "Temple", place = "Sanctum" })
	-- More to search all through the temple.
	local hy, hl, ho = Kit.chest(folder, Kit.CF(22, TF, 41.6) * CFrame.Angles(0, math.pi, 0), 2.8, 1.4, 1.8, C.WoodDark)
	searchable(hy, { label = "Hymnal chest", lid = hl, lidOpen = ho, area = "Temple", place = "Narthex" })
	local kn, kl, ko = Kit.chest(folder, Kit.CF(30.5, TF, 84) * CFrame.Angles(0, math.pi / 2, 0), 3, 1.2, 1.6)
	searchable(kn, { label = "Kneeler box", lid = kl, lidOpen = ko, area = "Temple", place = "Hall" })
	for _, e in { { -30.5, 86, "Ash urn", "Hall" }, { 24, 131, "Reliquary urn", "Sanctum" } } do
		local pot, lid, open = Kit.urn(folder, Kit.CF(e[1], TF, e[2]), 1.1, Color3.fromRGB(70, 64, 58))
		searchable(pot, { label = e[3], lid = lid, lidOpen = open, area = "Temple", place = e[4] })
	end
	-- A heap of rotten books at the dead end of the scriptorium's shelf aisle.
	local pile = Kit.part(
		folder,
		Vector3.new(1.9, 1.1, 1.6),
		Kit.CF(55.6, TF + 0.55, 88) * CFrame.Angles(0, 0.2, 0),
		Color3.fromRGB(62, 40, 30),
		M.Fabric,
		{ Name = "Books" }
	)
	for k = 1, 3 do
		Kit.deco(
			folder,
			Vector3.new(1.3, 0.3, 1),
			pile.CFrame
				* CFrame.new(rng:NextNumber(-0.3, 0.3), 0.55 + k * 0.28 - 0.14, rng:NextNumber(-0.2, 0.2))
				* CFrame.Angles(0, rng:NextNumber() * 2, rng:NextNumber(-0.1, 0.1)),
			Color3.fromRGB(70, 40, 30):Lerp(Color3.fromRGB(40, 50, 40), rng:NextNumber()),
			M.Fabric
		)
	end
	searchable(pile, { label = "Rotten books", time = 1.3, noise = 6, area = "Temple", place = "Scriptorium" })
	local sanctumRobes = Kit.robeHeap(folder, Kit.CF(-22, TF, 186) * CFrame.Angles(0, 0.7, 0), rng)
	searchable(
		sanctumRobes:FindFirstChildWhichIsA("BasePart") :: BasePart,
		{ label = "Robes", time = 1, noise = 6, area = "Temple", place = "Sanctum" }
	)
	-- A robe chest across the narthex from the hymnal chest.
	local rc, rl, ro = Kit.chest(
		folder,
		Kit.CF(-22, TF, 41.6) * CFrame.Angles(0, math.pi, 0),
		2.8,
		1.4,
		1.8,
		C.Robe:Lerp(C.WoodDark, 0.6)
	)
	searchable(rc, { label = "Robe chest", lid = rl, lidOpen = ro, area = "Temple", place = "Narthex" })
	-- A small iron-bound casket on a plinth at the back of the sanctum: the Choir's relics.
	Kit.part(folder, Vector3.new(2.2, 1.6, 1.6), Kit.CF(10, TF + 0.8, 187.6), C.TempleDark, M.Basalt)
	local rq, rql, rqo = Kit.chest(folder, Kit.CF(10, TF + 1.6, 187.6), 1.6, 0.8, 1.1, C.WoodDark)
	for _, x in { -0.55, 0.55 } do
		Kit.candle(folder, Kit.CF(10 + x * 1.6, TF + 1.6, 188.6), 0.5, false)
	end
	searchable(rq, {
		label = "Reliquary casket",
		time = 1.4,
		noise = 8,
		lid = rql,
		lidOpen = rqo,
		area = "Temple",
		place = "Sanctum",
	})
	-- An offering dish on a low stand by the sanctum steps, coins and teeth in the wax.
	Kit.part(folder, Vector3.new(0.9, 1.4, 0.9), Kit.CF(-20, TF + 0.7, 130), C.TempleDark, M.Basalt)
	local dish = Kit.part(
		folder,
		Vector3.new(0.45, 2, 2),
		Kit.CF(-20, TF + 1.62, 130) * CFrame.Angles(0, 0, math.rad(90)),
		C.Iron,
		M.CorrodedMetal,
		{ Shape = Enum.PartType.Cylinder, Name = "OfferingDish" }
	)
	Kit.deco(folder, Vector3.new(0.08, 1.6, 1.6), dish.CFrame * CFrame.new(0.21, 0, 0), C.WaxRed, M.SmoothPlastic).Shape =
		Enum.PartType.Cylinder
	searchable(dish, { label = "Offering dish", time = 1.1, noise = 6, area = "Temple", place = "Sanctum" })
	local vc, vl, vo = Kit.chest(folder, Kit.CF(-41, TF, 92.5) * CFrame.Angles(0, math.pi / 2, 0), 3, 1.6, 1.9)
	searchable(vc, { label = "Vestment chest", lid = vl, lidOpen = vo, area = "Vestry", place = "Vestry" })
	-- It sits close to the vestry wall: make the prompt need a clear view, or it could be looted
	-- from outside without the vestry key.
	for _, d in vc:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			d.RequiresLineOfSight = true
		end
	end
end

function Loot.build(root: Instance, out: { [string]: any })
	data = out
	folder = Instance.new("Folder")
	folder.Name = "Searchables"
	folder.Parent = root
	basement()
	temple()
	data.Rockfalls.East.Parent = nil
end

-- Registration --------------------------------------------------------------------------------------------

local function sfx(name: string, pos: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, pos, props)
end

local function container(spec: { [string]: any })
	local c = Game.Search.container(spec.part, {
		group = GROUP,
		label = spec.label,
		time = spec.time or 1.5,
		noise = spec.noise or 12,
		lid = spec.lid,
		lidOpen = spec.lidOpen,
		sound = spec.sound,
	})
	c.place = spec.place
	table.insert(lists[spec.area], c)
	-- Things sitting on a lid (the effigy on a sarcophagus) move with it.
	if spec.extras and spec.lid and spec.lidOpen then
		local lidHome = spec.lid.CFrame
		local homes = {}
		for i, p in spec.extras do
			homes[i] = p.CFrame
		end
		local function put(open: boolean)
			for i, p in spec.extras do
				if open then
					local goal = spec.lidOpen * lidHome:ToObjectSpace(homes[i])
					TweenService:Create(p, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { CFrame = goal }):Play()
				else
					p.CFrame = homes[i]
				end
			end
		end
		spec.part:GetAttributeChangedSignal("Searched"):Connect(function()
			put(spec.part:GetAttribute("Searched") == true)
		end)
	end
	return c
end

local function locks()
	local Search = Game.Search
	local cage = data.Reliquary
	Search.door(cage.Door, cage.Hinge, {
		group = GROUP,
		key = "Key_Reliquary",
		label = "Reliquary cage",
		angle = -100,
		oneWay = true,
		noise = 18,
		lockedText = "Padlocked. A stone glows on the cushion inside.",
		onUnlock = function()
			if relicPrompt then
				relicPrompt.Enabled = true
			end
		end,
	})
	local vestry = data.VestryDoor
	Search.door(vestry.Model, vestry.Hinge, {
		group = GROUP,
		key = "Key_Vestry",
		label = "Vestry door",
		angle = -100, -- swings into the vestry, away from whoever opens it
		time = 1.4,
		oneWay = true,
		lockedText = "Locked. VESTRY is cut into the lintel.",
	})
	local gate = data.TombGate
	Search.door(gate.Model, gate.Hinge, {
		group = GROUP,
		key = "Key_Tomb",
		label = "Tomb gate",
		angle = 100,
		time = 1.6,
		oneWay = true,
		noise = 30,
		lockedText = "Locked. Cut over the gate: MARROW, KEEPER OF THE LIGHT.",
		onUnlock = function(p)
			if api.event then
				api.event("Tomb", p)
			end
		end,
	})
	local locker = data.Locker
	Search.lock(locker.Padlock, {
		group = GROUP,
		key = "Key_Locker",
		label = "Fisherman's locker",
		lockedText = "Padlocked.",
		onUnlock = function()
			lockerOpen = true
			if lockerContainer then
				lockerContainer.prompt.Enabled = true
			end
			TweenService:Create(locker.Padlock, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = locker.PadDrop,
			}):Play()
		end,
		onReset = function()
			lockerOpen = false
			if lockerContainer then
				lockerContainer.prompt.Enabled = false
			end
			locker.Padlock.CFrame = locker.PadHome
		end,
	})
end

local function notes()
	for _, n in data.Notes do
		local prompt = Kit.prompt(n.part, "Read", n.title, 0.3, 7)
		prompt.Triggered:Connect(function(p)
			if not Game.Survivors.isAlive(p) then
				return
			end
			local text = if typeof(n.text) == "function" then n.text() else n.text
			api.notify(p, text, PALE)
			sfx("Pickup", n.part.Position, { Volume = 0.3, PlaybackSpeed = 1.35 })
			if api.onRead then
				api.onRead(n.key or n.title, p)
			end
		end)
	end
end

-- `api`: { spawnItem(item, cf, n?) -> (Model, ProximityPrompt), onFound(item, player),
--          notify(player, text, color?), event(name, player), onRead(key or title, player)? }
function Loot.init(game_, out: { [string]: any }, api_: { [string]: any })
	Game = game_
	data = out
	api = api_
	for _, spec in out.Containers do
		container(spec)
	end
	lockerContainer = lists.Locker[1]
	if lockerContainer then
		lockerContainer.prompt.Enabled = false
	end
	locks()
	notes()
end

-- Dealing -----------------------------------------------------------------------------------------------------

local function item(id: string, text: string, n: number?)
	return {
		item = id,
		n = n,
		text = text,
		fn = function(p)
			if api.onFound then
				api.onFound(id, p)
			end
		end,
	}
end

local function notesFor(area: string)
	local out = {}
	for _, line in NOTES[area] do
		table.insert(out, { text = line })
	end
	return out
end

local function join(...)
	local out = {}
	for _, list in { ... } do
		for _, e in list do
			table.insert(out, e)
		end
	end
	return out
end

-- The must-finds (the four keys) go first, each into a container at one named place of its area,
-- picked at random; a second place of the same area is named with it, so the hint on the paper
-- ("the robing room or the cistern") narrows the search without giving it away.
local PLACE_NAMES = {
	Basement = {
		Hall = "the refectory",
		Robing = "the robing room",
		Ossuary = "the ossuary",
		Cistern = "the cistern",
		Crypt = "the west crypt",
		Niches = "the catacombs",
		Corridor = "the corridors",
	},
	Temple = {
		Sanctum = "the sanctum",
		Narthex = "the narthex",
		Hall = "the main hall",
		Scriptorium = "the scriptorium",
	},
	Island = {
		Shack = "the fisherman's shack",
		Village = "the village",
		Wreck = "the wreck",
		Tower = "the watchtower",
		Bell = "the bell stones",
		Shrine = "the shrine",
		Graveyard = "the graveyard",
	},
}
local keyPlaces: { [string]: string } = {}

local function placeName(area: string, place: string?): string?
	if not place then
		return nil
	end
	if string.sub(place, 1, 4) == "the " then
		return place
	end
	local named = PLACE_NAMES[area]
	return named and named[place] or nil
end

-- `entry` (a key) into a free container at a named place in `area`; remembers the hint.
local function placeKey(id: string, area: string, entry: { [string]: any }, roll: Random)
	local byPlace: { [string]: { any } } = {}
	local order: { string } = {}
	for _, c in lists[area] do
		local name = placeName(area, c.place)
		if name and not c.contents and not c.searched then
			if not byPlace[name] then
				byPlace[name] = {}
				table.insert(order, name)
			end
			table.insert(byPlace[name], c)
		end
	end
	if #order == 0 then
		keyPlaces[id] = nil
		Game.Search.fillAmong(lists[area], { entry }, roll) -- (anywhere, then)
		return
	end
	table.sort(order) -- (the same round seed, the same places)
	local at = order[roll:NextInteger(1, #order)]
	local list = byPlace[at]
	list[roll:NextInteger(1, #list)].contents = entry
	local other: string? = nil
	if #order > 1 then
		repeat
			other = order[roll:NextInteger(1, #order)]
		until other ~= at
	end
	if other then
		keyPlaces[id] = if roll:NextNumber() < 0.5 then at .. " or " .. other else other .. " or " .. at
	else
		keyPlaces[id] = at
	end
end

-- Where a key was put this round, as the paper says it ("the robing room or the cistern"), or nil.
function Loot.keyPlace(id: string): string?
	return keyPlaces[id]
end

-- New round: everything closed and locked again, the loot dealt out afresh, one passage caved in.
-- `difficulty`: FuelHidden (fuel cans dealt into the island's containers). `opts.vestryKey = false`:
-- the vestry key isn't hidden in the temple this round (the sexton has it on his belt: Cultists).
function Loot.reset(roll: Random, difficulty: { [string]: any }?, opts: { [string]: any }?)
	Game.Search.reset(GROUP)
	lockerOpen = false
	Loot.setBlocked(if roll:NextNumber() < 0.5 then "West" else "East")
	-- The sigil in the cage (its prompt wakes when the cage is opened).
	local relic, prompt = api.spawnItem("SigilStone", data.Reliquary.Item)
	relicModel = relic
	relicPrompt = prompt
	if prompt then
		prompt.Enabled = false
	end
	local fill = Game.Search.fillAmong
	table.clear(keyPlaces)
	placeKey(
		"Key_Reliquary",
		"Basement",
		item("Key_Reliquary", "Found 🗝️ RELIQUARY KEY, tied to a finger bone."),
		roll
	)
	fill(
		lists.Basement,
		join({
			item("SigilStone", "Found a SIGIL STONE. It's warm."),
			{ battery = 40 },
			{ battery = 40 },
			{ coins = 4 },
			{ coins = 3 },
			{ item = "Snack", text = Game.Nights.snackLine(roll) },
			{ minion = "Husk", text = "Something was folded up inside. It UNFOLDS." },
			item("SaltPouch", "Found a SALT POUCH. Someone was saving it.", 2),
		}, notesFor("Basement")),
		roll
	)
	fill(lists.Vestry, { item("SaltPouch", "Found a SALT POUCH under the vestments.", 3) }, roll)
	if not (opts and opts.vestryKey == false) then
		placeKey(
			"Key_Vestry",
			"Temple",
			item("Key_Vestry", "Found 🗝️ VESTRY KEY. Someone hid it from the others."),
			roll
		)
	end
	fill(
		lists.Temple,
		join({
			{ battery = 40 },
			{ coins = 4 },
			{ minion = "Husk", text = "Something was curled up in there. It UNCURLS." },
			item("Tinderbox", "Found a TINDERBOX. It still sparks."),
			{ battery = 40 },
		}, notesFor("Temple")),
		roll
	)
	local fuel = {}
	local FOUND = {
		"Found a FUEL CAN. It sloshes: nearly full.",
		"Found a FUEL CAN. Someone hid it from the others.",
		"Found a FUEL CAN, wrapped in a robe.",
		"Found a FUEL CAN. Half full, but it'll do.",
	}
	for i = 1, (difficulty and difficulty.FuelHidden) or 2 do
		table.insert(fuel, item("FuelCan", FOUND[(i - 1) % #FOUND + 1]))
	end
	placeKey("Key_Tomb", "Island", item("Key_Tomb", "Found 🗝️ TOMB KEY. The tag on it reads: MARROW."), roll)
	placeKey("Key_Locker", "Island", item("Key_Locker", "Found 🗝️ LOCKER KEY, on a cork float."), roll)
	fill(
		lists.Island,
		join(fuel, {
			item("SaltPouch", "Found a SALT POUCH in an oilskin bag.", 2),
			{ battery = 40 },
			{ battery = 40 },
			{ coins = 4 },
			{ coins = 4 },
			{ item = "Snack", text = Game.Nights.snackLine(roll) },
			{ item = "Snack", text = Game.Nights.snackLine(roll) },
			{ minion = "Husk", text = "Something was folded up inside. It UNFOLDS." },
			{ minion = "Husk", text = "It was waiting in there. It hums." },
		}, notesFor("Island")),
		roll
	)
	fill(lists.Tomb, {
		item("SparkPlug", "Under the keeper's folded hands: the boat's SPARK PLUG."),
		{ text = "The keeper's wife. Her nails are worn to the quick." },
		{ battery = 50 },
	}, roll)
	fill(lists.Locker, { item("FuelCan", 'A full FUEL CAN. A note: "for when they let us leave".') }, roll)
	-- Last, into whatever's still empty in the basement, the temple or on the island: a box or two
	-- of rounds for the guns (server/Gun, its own dice).
	if Game.Gun then
		Game.Gun.scatter(join(lists.Basement, lists.Temple, lists.Island))
	end
end

-- Debug -------------------------------------------------------------------------------------------------------

function Loot.where(): { string }
	local out = { "rockfall: " .. blocked }
	for area, list in lists do
		for _, c in list do
			local l = c.contents
			local what = if not l
				then (if c.searched then "(searched)" else "-")
				elseif l.item then l.item
				elseif l.minion then "minion"
				elseif l.battery then "battery"
				elseif l.coins then "coins"
				elseif l.ammo then "ammo"
				else "note"
			if what ~= "-" and what ~= "note" then
				table.insert(out, string.format("%s/%s %s: %s", area, c.place or "?", c.label, what))
			end
		end
	end
	return out
end

-- Where a container holding `id` is (debug teleports).
function Loot.find(id: string): BasePart?
	for _, list in lists do
		for _, c in list do
			if c.contents and (c.contents.item == id or (id == "minion" and c.contents.minion)) then
				return c.part
			end
		end
	end
	return nil
end

-- Is the reliquary cage's sigil stone still inside it? (HUD markers: point at the cage.)
function Loot.relicCaged(): boolean
	return relicModel ~= nil and relicModel.Parent ~= nil
end

function Loot.lockerUnlocked(): boolean
	return lockerOpen
end

function Loot.counts(): { [string]: number }
	local out = {}
	for area, list in lists do
		out[area] = #list
	end
	return out
end

function Loot.blockedPassage(): string
	return blocked
end

-- Which catacomb passage the rockfall closes this round ("West" or "East").
function Loot.setBlocked(side: string)
	blocked = side
	for s, m in data.Rockfalls do
		m.Parent = if s == side then folder else nil
	end
end

return Loot
