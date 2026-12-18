-- ModuleScript → Server.Nights.Career.Neighborhood.ShopLooks
-- The new looks of the shops' fixtures (2026-12-18): what stands on a sales floor in the gas
-- station, the electronics store, the jeweller's and the boutique. The owner: "just go through a
-- complete pass of the entire game and all the indoor parts and make any furniture, objects ...
-- more detailed like i said, whether it's objects we can't grab, or grabbable ones, or furniture,
-- etc, and tables, just to make everything feel more quality".
--
-- THE SWITCH is Shared.CareerLooks' NEW_HOUSE_PROPS, as Neighborhood/PropLooks': with it off
-- nothing here builds anything. Each fixture has a kind of its own for Looks.OLD_PROPS (in
-- quotes at each function): listed there, that fixture alone is the build it was.
--
-- A fixture here is a finer build from parts (PropLooks' tools), not a mesh: shop furniture is
-- made to a length, and the goods on it are drawn in the shop's own colours. A shop's file calls
-- one where it used to lay its boxes down, and builds what it always built when the answer is
-- false. The rules are PropLooks':
--   • the footprint and the heights of the old build, and what collided still collides in the
--     same places (a counter, a shelf, a pane), nothing more: the goods and the trim are details;
--   • the loot spots stay the shop file's, where they were. Nothing here stands on one;
--   • NO DRAWS from the building's dice: the shop file draws what the old build drew (a row's
--     colour) and hands it over; what varies a fixture beyond that is Parts.own(cf);
--   • one Model a fixture, its PrimaryPart its body, nothing invisible in it and no tag on it
--     (Career/Demolish takes it as one rigid piece when it's 18 studs or less across);
--   • goods are plain: no lettering, no marks, nothing regulated. A display stand is empty (the
--     jewellery in a case is the loot's to be).
-- Every function: `cf` is the fixture's base centre (on the floor, or on the top it stands on),
-- its front -Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.CareerLooks)
local Parts = require(script.Parent.Parts)
local PropLooks = require(script.Parent.PropLooks)

local M = Parts.M
local C = Parts.C
local T = PropLooks.tools
local at, dark, pale = T.at, T.dark, T.pale
local solid, trim, rod = T.solid, T.trim, T.rod

local ShopLooks = {}

local SMOOTH = M.SmoothPlastic
local STEEL = Color3.fromRGB(150, 152, 154)
local ALU = Color3.fromRGB(58, 60, 64)
local WHITE = Color3.fromRGB(236, 236, 232)
local INK = Color3.fromRGB(30, 32, 36)

local function piece(name: string, p: Instance): Model
	local m = Parts.model(name, p)
	m:SetAttribute("PropLook", "build")
	return m
end

-- Goods ------------------------------------------------------------------------------------------------------

-- A product's colour round its row's: a little off in hue, paler or deeper; one in three is
-- another product altogether, a step round the wheel.
local function shade(c: Color3, r: Random): Color3
	local h, s, v = c:ToHSV()
	if r:NextNumber() < 0.34 then
		h += ({ -0.14, 0.1, 0.42, 0.56 })[r:NextInteger(1, 4)]
		s = math.max(s * 0.85, 0.35)
		v = math.max(v, 0.55)
	end
	return Color3.fromHSV(
		(h + r:NextNumber(-0.045, 0.045)) % 1,
		math.clamp(s * r:NextNumber(0.7, 1.1), 0, 1),
		math.clamp(v * r:NextNumber(0.72, 1.18), 0.1, 1)
	)
end

-- A row of goods `len` long along the fixture's x, standing on `cf` (the shelf under the row's
-- middle), faces to -Z: products two to four facings wide, each a little different in size and
-- colour, a facing sold out here and there. `kind`: "bags" (pillow bags leaning back, crimped
-- along the top), "boxes" (cartons with a band), "cans", "bottles", "jugs" (with a cap) or
-- "cartons" (gable-topped). All details: nothing in a row collides.
local function goods(m: Model, cf: CFrame, len: number, kind: string, base: Color3, r: Random)
	local x = -len / 2
	while x < len / 2 - 0.25 do
		local col = shade(base, r)
		local light = pale(col, 0.55)
		local w, h
		if kind == "bags" then
			w, h = r:NextNumber(0.42, 0.56), r:NextNumber(0.58, 0.8)
		elseif kind == "boxes" then
			w, h = r:NextNumber(0.34, 0.5), r:NextNumber(0.42, 0.72)
		elseif kind == "cans" then
			w, h = r:NextNumber(0.3, 0.36), r:NextNumber(0.4, 0.5)
		elseif kind == "bottles" then
			w, h = r:NextNumber(0.36, 0.42), r:NextNumber(0.85, 1.05)
		elseif kind == "jugs" then
			w, h = r:NextNumber(0.6, 0.75), r:NextNumber(0.8, 0.98)
		else
			w, h = r:NextNumber(0.36, 0.42), r:NextNumber(0.7, 0.86)
		end
		for _ = 1, r:NextInteger(2, 4) do
			if x + w > len / 2 then
				break
			end
			if r:NextNumber() > 0.06 then
				local c = at(cf, x + w / 2, 0, r:NextNumber(-0.03, 0.03))
				if kind == "bags" then
					local lean = c * CFrame.Angles(math.rad(r:NextNumber(4, 9)), 0, 0)
					trim(m, lean, 0, h / 2, 0, w - 0.06, h - 0.1, 0.17, col, SMOOTH, "Bag")
					trim(m, lean, 0, h / 2, 0, w - 0.04, h, 0.04, col, SMOOTH, "Crimp")
					trim(m, lean, 0, h * 0.56, -0.088, (w - 0.06) * 0.62, h * 0.3, 0.01, light, SMOOTH, "Patch")
				elseif kind == "boxes" then
					trim(m, c, 0, h / 2, 0, w - 0.04, h, 0.3, col, SMOOTH, "Box")
					trim(m, c, 0, h * 0.64, 0, w - 0.035, h * 0.24, 0.305, light, SMOOTH, "Band")
				elseif kind == "cans" then
					rod(m, at(c, 0, h / 2, 0), w - 0.04, h, "y", col, SMOOTH, "Can")
					rod(m, at(c, 0, h + 0.012, 0), (w - 0.04) * 0.9, 0.025, "y", STEEL, M.Metal, "Lid")
				elseif kind == "bottles" then
					rod(m, at(c, 0, h * 0.35, 0), w - 0.05, h * 0.7, "y", col, SMOOTH, "Bottle")
					rod(m, at(c, 0, h * 0.85, 0), (w - 0.05) * 0.45, h * 0.3, "y", light, SMOOTH, "Neck")
				elseif kind == "jugs" then
					trim(m, c, 0, h / 2, 0, w - 0.05, h, 0.42, col, SMOOTH, "Jug")
					rod(m, at(c, -(w - 0.05) * 0.22, h + 0.05, 0), 0.2, 0.1, "y", light, SMOOTH, "Cap")
				else
					trim(m, c, 0, h / 2, 0, w - 0.04, h, 0.32, col, SMOOTH, "Carton")
					trim(m, c, 0, h + 0.05, 0, w - 0.04, 0.1, 0.05, light, SMOOTH, "Gable")
				end
			end
			x += w
		end
		x += 0.04
	end
end

-- (Neighborhood/LandmarkLooks stocks a vending machine with the same goods)
ShopLooks.goods = goods

-- The gas station ---------------------------------------------------------------------------------------------

-- "gondola": a double-sided run of shop shelving `len` long (along x), 1.6 across: a kick plinth
-- with a base deck, a back panel between slotted uprights under a cap, three shelves on bracket
-- arms with a ticket strip along each edge, and goods on the deck, the low shelf and the top
-- one (the middle shelf is the loot's). `colors`: the six the old slabs drew, the -Z side's
-- three first, each from the deck up. `cab`: the shelving's own colour.
function ShopLooks.gondola(parent: Instance, cf: CFrame, len: number, colors: { Color3 }, cab: Color3): boolean
	if not Looks.prop("gondola") then
		return false
	end
	local m = piece("Gondola", parent)
	local frame = dark(cab, 0.45)
	m.PrimaryPart = solid(m, cf, 0, 0.25, 0, len, 0.5, 1.6, cab, M.Metal, "Gondola")
	solid(m, cf, 0, 2.75, 0, len - 0.1, 4.5, 0.12, pale(cab, 0.3), M.Metal, "Back")
	local posts = { -(len / 2 - 0.07), len / 2 - 0.07 }
	if len > 4 then
		table.insert(posts, 0)
	end
	for _, x in posts do
		trim(m, cf, x, 2.8, 0, 0.14, 4.6, 0.24, frame, M.Metal, "Upright")
	end
	trim(m, cf, 0, 5.05, 0, len, 0.1, 0.3, frame, M.Metal, "Cap")
	for _, s in { -1, 1 } do
		trim(m, cf, 0, 0.09, s * 0.805, len - 0.1, 0.18, 0.02, frame, M.Metal, "Kick")
		trim(m, cf, 0, 0.5, s * 0.79, len - 0.04, 0.1, 0.035, WHITE, SMOOTH, "Ticket")
	end
	for _, y in { 1.8, 3.1, 4.4 } do
		solid(m, cf, 0, y - 0.04, 0, len - 0.04, 0.08, 1.56, STEEL, M.Metal, "Shelf")
		for _, s in { -1, 1 } do
			trim(m, cf, 0, y - 0.07, s * 0.795, len - 0.04, 0.14, 0.03, WHITE, SMOOTH, "Ticket")
			for _, x in posts do
				trim(m, cf, x, y - 0.15, s * 0.42, 0.05, 0.14, 0.68, frame, M.Metal, "Arm")
			end
		end
	end
	local r = Parts.own(cf)
	local kinds = { { "jugs", "boxes", "bags" }, { "cartons", "cans", "bags" } }
	for si, s in { -1, 1 } do
		for i, y in { 0.5, 1.8, 4.4 } do
			local row = if s < 0 then at(cf, 0, y, -0.47) else at(cf, 0, y, 0.47) * CFrame.Angles(0, math.pi, 0)
			goods(m, row, len - 0.5, kinds[si][i], colors[(si - 1) * 3 + i] or cab, r)
		end
	end
	return true
end

-- "cooler": a bank of drinks coolers `w` wide, 1.8 deep and 7.4 tall, its doors to -Z: the
-- cabinet (a plinth with a louvred kick, a head with a fascia in `accent`, the end walls, a pale
-- liner), glass doors three studs wide in dark frames with a bar handle each, three shelves
-- with a ticket strip, the light under the head, and drinks on the floor of it, the low shelf
-- and the top one (the middle shelf is the loot's): jugs, bottles, cartons, more stock dark
-- behind each row. `colors`: the three the old slabs drew, from the bottom up.
function ShopLooks.cooler(
	parent: Instance,
	cf: CFrame,
	w: number,
	colors: { Color3 },
	body: Color3,
	accent: Color3,
	glow: Color3
): boolean
	if not Looks.prop("cooler") then
		return false
	end
	local m = piece("Cooler", parent)
	local D = 1.8
	local fz = -D / 2
	m.PrimaryPart = solid(m, cf, 0, 0.3, 0, w, 0.6, D, body, M.Metal, "Cooler")
	solid(m, cf, 0, 7.1, 0, w, 0.6, D, body, M.Metal, "Cooler")
	for _, x in { -(w / 2 - 0.1), w / 2 - 0.1 } do
		solid(m, cf, x, 3.7, 0, 0.2, 6.2, D, body, M.Metal, "Cooler")
	end
	trim(m, cf, 0, 3.7, D / 2 - 0.03, w - 0.4, 6.2, 0.04, pale(body, 0.4), SMOOTH, "Liner")
	trim(m, cf, 0, 0.3, fz - 0.01, w - 0.6, 0.36, 0.02, ALU, M.Metal, "Grille")
	for _, y in { 0.2, 0.3, 0.4 } do
		trim(m, cf, 0, y, fz - 0.025, w - 0.7, 0.035, 0.02, dark(body, 0.2), M.Metal, "Louvre")
	end
	trim(m, cf, 0, 7.1, fz - 0.015, w - 0.2, 0.34, 0.03, accent, SMOOTH, "Fascia")
	for _, y in { 2.2, 3.8, 5.4 } do
		solid(m, cf, 0, y - 0.04, 0.05, w - 0.4, 0.08, D - 0.1, STEEL, M.Metal, "Shelf")
		trim(m, cf, 0, y - 0.05, fz + 0.13, w - 0.4, 0.12, 0.03, WHITE, SMOOTH, "Ticket")
	end
	local glass = solid(m, cf, 0, 3.7, fz + 0.05, w - 0.4, 6.2, 0.1, C.Glass, M.Glass, "CoolerDoors")
	glass.Transparency = 0.55
	glass.CanQuery = false
	glass.CanTouch = false
	glass.CastShadow = false
	local doors = math.max(1, math.floor(w / 3 + 0.5))
	local dw = (w - 0.4) / doors
	for i = 0, doors do
		trim(m, cf, -(w - 0.4) / 2 + i * dw, 3.7, fz + 0.03, 0.14, 6.2, 0.16, ALU, M.Metal, "Stile")
	end
	for _, y in { 0.67, 6.73 } do
		trim(m, cf, 0, y, fz + 0.03, w - 0.4, 0.14, 0.16, ALU, M.Metal, "Rail")
	end
	for i = 1, doors do
		local x = -(w - 0.4) / 2 + (i - 1) * dw + (if i % 2 == 1 then dw - 0.3 else 0.3)
		rod(m, at(cf, x, 3.7, fz - 0.13), 0.08, 1.5, "y", STEEL, M.Metal, "Handle")
		for _, y in { 3.1, 4.3 } do
			rod(m, at(cf, x, y, fz - 0.08), 0.05, 0.12, "z", STEEL, M.Metal, "Standoff")
		end
	end
	trim(m, cf, 0, 6.74, fz + 0.2, w - 0.4, 0.12, 0.2, glow, M.Neon, "Light")
	local r = Parts.own(cf)
	for i, y in { 0.6, 2.2, 5.4 } do
		local col = colors[i] or body
		goods(m, at(cf, 0, y, -0.42), w - 0.8, ({ "jugs", "bottles", "cartons" })[i], col, r)
		trim(m, cf, 0, y + 0.26, 0.3, w - 0.8, 0.52, 0.7, dark(col, 0.45), SMOOTH, "Stock")
	end
	return true
end

-- "shopcounter": a service counter `w` wide, `d` deep and `h` tall with its top, the customers'
-- side -Z: a recessed kick, a body with a raised panel a bay on the front and one on each end,
-- and the top a slab with a rounded nose along the front. Opts: color, material (the body's),
-- top, topMaterial, kick, inlay (a strip of that metal above the kick), wall (it stands against
-- one at +Z: no nose there and nothing on its back). Without `wall` the staff side has a drawer
-- over a cupboard door a bay, with their pulls.
function ShopLooks.counter(parent: Instance, cf: CFrame, w: number, d: number, h: number, o: { [string]: any }): boolean
	if not Looks.prop("shopcounter") then
		return false
	end
	local m = piece("Counter", parent)
	local col: Color3 = o.color
	local mat: Enum.Material = o.material or M.Wood
	local top: Color3 = o.top
	local topMat: Enum.Material = o.topMaterial or M.Marble
	local hb = h - 0.2
	local mid, tall = (0.32 + hb) / 2, hb - 0.32
	solid(m, cf, 0, 0.16, 0, w - 0.14, 0.32, d - 0.2, o.kick or dark(col, 0.55), SMOOTH, "Kick")
	m.PrimaryPart = solid(m, cf, 0, mid, 0, w, tall, d, col, mat, "Counter")
	solid(m, cf, 0, h - 0.1, 0, w + 0.1, 0.2, d + 0.1, top, topMat, "CounterTop")
	rod(m, at(cf, 0, h - 0.1, -(d / 2 + 0.05)), 0.2, w + 0.1, "x", top, topMat, "Nose")
	if o.inlay then
		trim(m, cf, 0, 0.37, 0, w + 0.03, 0.07, d + 0.03, o.inlay, M.Metal, "Inlay")
	end
	local raised = if o.panel then o.panel else pale(col, 0.08)
	local n = math.max(1, math.floor(w / 2.3 + 0.5))
	local pw = (w - 0.3) / n
	for i = 1, n do
		local x = -(w - 0.3) / 2 + (i - 0.5) * pw
		trim(m, cf, x, mid + 0.02, -d / 2 - 0.012, pw - 0.24, tall - 0.5, 0.03, raised, mat, "Panel")
		if not o.wall then
			trim(m, cf, x, hb - 0.42, d / 2 + 0.012, pw - 0.2, 0.52, 0.03, raised, mat, "Drawer")
			rod(m, at(cf, x, hb - 0.42, d / 2 + 0.06), 0.06, 0.5, "x", STEEL, M.Metal, "Pull")
			trim(m, cf, x, (0.42 + hb - 0.78) / 2, d / 2 + 0.012, pw - 0.2, hb - 0.78 - 0.42, 0.03, raised, mat, "Door")
			rod(m, at(cf, x + pw / 2 - 0.3, hb - 1.0, d / 2 + 0.05), 0.09, 0.06, "z", STEEL, M.Metal, "Knob")
		end
	end
	for _, s in { -1, 1 } do
		if d > 0.9 then
			trim(m, cf, s * (w / 2 + 0.012), mid + 0.02, 0, 0.03, tall - 0.5, d - 0.44, raised, mat, "Panel")
		end
	end
	return true
end

-- "coffee": the coffee corner on a counter's top, where the black block and the white one
-- stood: a twin brewer (a steel tower with a head over two warmers, a glass pot on each, a
-- control strip with its buttons) and, 1.6 along +x, two sleeves of paper cups, a stack of
-- lids, a napkin box and a cup of stirrers. Nothing in it collides, as nothing did.
function ShopLooks.coffee(parent: Instance, cf: CFrame): boolean
	if not Looks.prop("coffee") then
		return false
	end
	local m = piece("CoffeeMachine", parent)
	local steel = Color3.fromRGB(176, 178, 182)
	m.PrimaryPart = trim(m, cf, 0, 0.9, 0.36, 1.4, 1.8, 0.48, steel, M.Metal, "Body")
	trim(m, cf, 0, 0.07, -0.1, 1.4, 0.14, 1.0, INK, SMOOTH, "Base")
	trim(m, cf, 0, 1.56, -0.12, 1.4, 0.48, 0.96, steel, M.Metal, "Head")
	trim(m, cf, 0, 1.83, 0.14, 0.9, 0.06, 0.6, INK, SMOOTH, "Lid")
	trim(m, cf, 0, 1.56, -0.605, 1.3, 0.3, 0.02, INK, SMOOTH, "Panel")
	for i, x in { -0.48, -0.34, -0.2 } do
		local c = if i == 1 then Color3.fromRGB(196, 64, 52) else Color3.fromRGB(214, 216, 220)
		rod(m, at(cf, x, 1.56, -0.62), 0.09, 0.03, "z", c, SMOOTH, "Button")
	end
	trim(m, cf, 0.32, 1.56, -0.62, 0.42, 0.16, 0.02, Color3.fromRGB(70, 96, 120), SMOOTH, "Dial")
	for _, x in { -0.36, 0.36 } do
		rod(m, at(cf, x, 0.16, -0.2), 0.56, 0.05, "y", Color3.fromRGB(70, 72, 76), M.Metal, "Warmer")
		rod(m, at(cf, x, 0.42, -0.2), 0.5, 0.46, "y", Color3.fromRGB(58, 36, 24), M.Glass, "Pot")
		rod(m, at(cf, x, 0.7, -0.2), 0.38, 0.1, "y", INK, SMOOTH, "Collar")
		trim(m, cf, x + 0.31, 0.46, -0.2, 0.07, 0.3, 0.1, INK, SMOOTH, "Handle")
		rod(m, at(cf, x, 1.27, -0.2), 0.2, 0.1, "y", INK, SMOOTH, "Spout")
	end
	local cups = at(cf, 1.6, 0, 0)
	for _, z in { -0.2, 0.16 } do
		rod(m, at(cups, -0.16, 0.42, z), 0.27, 0.84, "y", WHITE, SMOOTH, "Cups")
		for _, y in { 0.3, 0.52, 0.74 } do
			rod(m, at(cups, -0.16, y, z), 0.285, 0.02, "y", Color3.fromRGB(196, 198, 196), SMOOTH, "Rim")
		end
	end
	rod(m, at(cups, 0.22, 0.15, -0.2), 0.31, 0.3, "y", Color3.fromRGB(60, 62, 66), SMOOTH, "Lids")
	trim(m, cups, 0.22, 0.2, 0.2, 0.36, 0.4, 0.3, steel, M.Metal, "Napkins")
	trim(m, cups, 0.22, 0.41, 0.2, 0.26, 0.02, 0.08, WHITE, SMOOTH, "Napkin")
	rod(m, at(cups, -0.16, 0.16, 0.5), 0.2, 0.32, "y", INK, SMOOTH, "Stirrers")
	for _, a in { -8, 3, 11 } do
		local c = at(cups, -0.16, 0.42, 0.5) * CFrame.Angles(math.rad(a), 0, math.rad(a * 0.7))
		trim(m, c, 0, 0, 0, 0.025, 0.5, 0.025, Color3.fromRGB(186, 150, 104), M.Wood, "Stirrer")
	end
	return true
end

-- "backrack": the stock rack behind a counter, `w` wide and `d` deep, its wall at +Z: a base
-- cabinet (a kick, cupboard doors with knobs, a worktop the loot's as it was), two uprights and
-- a backboard, three shelves with a ticket strip under a top with a cornice, and cartons and
-- cans on the upper two (the low one is the loot's). `colors`: the two the old slabs drew, the
-- lower shelf's first.
function ShopLooks.backRack(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	colors: { Color3 },
	cab: Color3,
	back: Color3
): boolean
	if not Looks.prop("backrack") then
		return false
	end
	local m = piece("BackRack", parent)
	solid(m, cf, 0, 0.16, 0.05, w - 0.1, 0.32, d - 0.1, dark(cab, 0.5), SMOOTH, "Kick")
	m.PrimaryPart = solid(m, cf, 0, 1.63, 0, w, 2.62, d, cab, M.Wood, "BackCabinet")
	solid(m, cf, 0, 2.97, -0.02, w + 0.04, 0.06, d + 0.04, pale(cab, 0.2), M.Wood, "Worktop")
	local n = math.max(2, math.floor(w / 1.5 + 0.5))
	local pw = (w - 0.2) / n
	for i = 1, n do
		local x = -(w - 0.2) / 2 + (i - 0.5) * pw
		trim(m, cf, x, 1.63, -d / 2 - 0.012, pw - 0.14, 2.3, 0.03, pale(cab, 0.08), M.Wood, "Door")
		local kx = x + (if i % 2 == 1 then 1 else -1) * (pw / 2 - 0.22)
		rod(m, at(cf, kx, 2.3, -d / 2 - 0.05), 0.1, 0.07, "z", STEEL, M.Metal, "Knob")
	end
	trim(m, cf, 0, 5.5, d / 2 - 0.04, w, 5.0, 0.08, back, SMOOTH, "Backboard")
	for _, x in { -w / 2, w / 2 } do
		solid(m, cf, x, 5.5, 0, 0.12, 5.0, d, cab, M.Wood, "Upright")
	end
	solid(m, cf, 0, 8.15, 0, w + 0.12, 0.3, d, cab, M.Wood, "RackTop")
	trim(m, cf, 0, 8.33, -0.03, w + 0.24, 0.07, d + 0.06, dark(cab, 0.2), M.Wood, "Cornice")
	local r = Parts.own(cf)
	for i, y in { 4.4, 5.8, 7.2 } do
		solid(m, cf, 0, y - 0.04, 0.1, w, 0.08, d - 0.2, cab, M.Wood, "Shelf")
		trim(m, cf, 0, y - 0.05, -d / 2 + 0.215, w - 0.12, 0.12, 0.03, WHITE, SMOOTH, "Ticket")
		if i > 1 then
			local col = colors[i - 1] or cab
			goods(m, at(cf, 0, y, -0.12), w - 0.5, if i == 2 then "boxes" else "cans", col, r)
			trim(m, cf, 0, y + 0.2, 0.3, w - 0.5, 0.4, 0.4, dark(col, 0.4), SMOOTH, "Stock")
		end
	end
	return true
end

-- "cardstand": a spinner of gift cards on a counter's top (where the glass box stood): a round
-- foot, a post, three tiers of four pockets with a blank card in each, a cap. `colors`: what the
-- cards are drawn from (by the stand's own dice). Nothing in it collides.
function ShopLooks.cardStand(parent: Instance, cf: CFrame, colors: { Color3 }): boolean
	if not Looks.prop("cardstand") then
		return false
	end
	local m = piece("CardStand", parent)
	m.PrimaryPart = rod(m, at(cf, 0, 0.03, 0), 0.66, 0.06, "y", ALU, M.Metal, "Foot")
	rod(m, at(cf, 0, 0.62, 0), 0.07, 1.14, "y", STEEL, M.Metal, "Post")
	rod(m, at(cf, 0, 1.2, 0), 0.16, 0.05, "y", ALU, M.Metal, "Cap")
	local r = Parts.own(cf)
	for tier = 0, 2 do
		for k = 0, 3 do
			local face = at(cf, 0, 0.16 + tier * 0.34, 0) * CFrame.Angles(0, k * math.pi / 2 + tier * 0.4, 0)
			local card = face * CFrame.new(0, 0.15, -0.25) * CFrame.Angles(math.rad(14), 0, 0)
			local col = colors[r:NextInteger(1, #colors)]
			trim(m, card, 0, 0, 0, 0.28, 0.3, 0.03, col, SMOOTH, "Card")
			trim(m, card, 0, -0.1, -0.02, 0.32, 0.1, 0.02, STEEL, M.Metal, "Pocket")
			trim(m, face, 0, 0.04, -0.12, 0.03, 0.03, 0.24, STEEL, M.Metal, "Arm")
		end
	end
	return true
end

-- The electronics store ------------------------------------------------------------------------------------------

-- "displaytable": a display table `w` × `d`, its top `h` up: a slim top with rounded long edges
-- floating on a shadow gap over a plinth of cupboard fronts (seams and finger pulls), the lit
-- strip round its foot as it was; along the middle of the top a cable strip with four alarm
-- pucks, and a card holder at each end. The four spots (the corners' quarters) are clear.
function ShopLooks.displayTable(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	top: Color3,
	base: Color3,
	glow: Color3
): boolean
	if not Looks.prop("displaytable") then
		return false
	end
	local m = piece("DisplayTable", parent)
	local hb = h - 0.25
	solid(m, cf, 0, h - 0.09, 0, w, 0.18, d, top, SMOOTH, "DisplayTable")
	for _, z in { -d / 2, d / 2 } do
		rod(m, at(cf, 0, h - 0.09, z), 0.18, w, "x", top, SMOOTH, "Edge")
	end
	trim(m, cf, 0, h - 0.215, 0, w - 0.6, 0.07, d - 0.6, INK, SMOOTH, "Gap")
	m.PrimaryPart = solid(m, cf, 0, hb / 2, 0, w - 1, hb, d - 1, base, SMOOTH, "DisplayTable")
	trim(m, cf, 0, 0.125, 0, w - 0.9, 0.15, d - 0.9, glow, M.Neon, "Light")
	local seam = dark(base, 0.45)
	local bays = math.max(2, math.floor((w - 1) / 1.75 + 0.5))
	for _, s in { -1, 1 } do
		local z = s * ((d - 1) / 2 + 0.006)
		for i = 1, bays - 1 do
			local x = -(w - 1) / 2 + (w - 1) * i / bays
			trim(m, cf, x, hb / 2 + 0.12, z, 0.035, hb - 0.3, 0.012, seam, SMOOTH, "Seam")
		end
		trim(m, cf, 0, hb - 0.2, z, w - 1.1, 0.05, 0.012, seam, SMOOTH, "Pull")
	end
	trim(m, cf, 0, h + 0.02, 0, w - 2.4, 0.04, 0.16, INK, SMOOTH, "CableStrip")
	for _, x in { -(w - 2) / 4, (w - 2) / 4 } do
		for _, z in { -0.16, 0.16 } do
			rod(m, at(cf, x, h + 0.035, z), 0.16, 0.07, "y", Color3.fromRGB(206, 208, 212), SMOOTH, "Puck")
		end
	end
	for _, s in { -1, 1 } do
		local holder = at(cf, s * (w / 2 - 0.42), h, 0) * CFrame.Angles(0, s * math.pi / 2, 0)
		trim(m, holder, 0, 0.02, 0, 0.46, 0.04, 0.2, Color3.fromRGB(206, 208, 212), SMOOTH, "Holder")
		local card = holder * CFrame.new(0, 0.2, 0) * CFrame.Angles(math.rad(12), 0, 0)
		trim(m, card, 0, 0, 0, 0.42, 0.34, 0.02, WHITE, SMOOTH, "Card")
		trim(m, card, 0, 0.11, -0.012, 0.42, 0.1, 0.01, glow:Lerp(INK, 0.55), SMOOTH, "CardBand")
	end
	return true
end

-- "tvbench": the long bench the televisions stand on, `w` × `d` and `h` tall, its wall at +Z: a
-- kick, a body of drawer fronts (one a television's place, each with a finger groove), a top
-- with a rounded nose, and behind it a slat wall up to `wallH` under an aluminium cap. `col`:
-- the bench; `back`: the wall panel. (Over 18 studs long: a blast takes it part by part.)
function ShopLooks.tvBench(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	wallH: number,
	bays: number,
	col: Color3,
	back: Color3
): boolean
	if not Looks.prop("tvbench") then
		return false
	end
	local m = piece("TVBench", parent)
	solid(m, cf, 0, 0.13, 0, w - 0.2, 0.26, d - 0.2, INK, SMOOTH, "Kick")
	m.PrimaryPart = solid(m, cf, 0, (0.26 + h - 0.12) / 2, 0, w, h - 0.12 - 0.26, d, col, SMOOTH, "TVBench")
	solid(m, cf, 0, h - 0.06, 0, w, 0.12, d, pale(col, 0.12), SMOOTH, "Top")
	rod(m, at(cf, 0, h - 0.06, -d / 2), 0.12, w, "x", pale(col, 0.12), SMOOTH, "Nose")
	local bw = w / bays
	local fh = h - 0.12 - 0.26
	for i = 1, bays do
		local x = -w / 2 + (i - 0.5) * bw
		trim(m, cf, x, 0.26 + fh / 2, -d / 2 - 0.012, bw - 0.14, fh - 0.12, 0.03, pale(col, 0.06), SMOOTH, "Front")
		trim(m, cf, x, 0.26 + fh - 0.2, -d / 2 - 0.03, bw - 0.5, 0.05, 0.012, INK, SMOOTH, "Groove")
		trim(m, cf, x, 0.26 + fh / 2 - 0.02, -d / 2 - 0.03, bw - 0.14, 0.03, 0.012, INK, SMOOTH, "Seam")
	end
	trim(m, cf, 0, (h + wallH) / 2, d / 2 - 0.05, w, wallH - h, 0.1, back, SMOOTH, "SlatWall")
	local y = h + 0.5
	while y < wallH - 0.3 do
		trim(m, cf, 0, y, d / 2 - 0.105, w, 0.05, 0.012, pale(back, 0.14), SMOOTH, "Slat")
		y += 0.62
	end
	trim(m, cf, 0, wallH + 0.05, d / 2 - 0.08, w, 0.1, 0.18, STEEL, M.Metal, "Cap")
	return true
end

-- "pallet": a pallet of boxed stock, 4 × 4: three stringers, the boards across them top and
-- bottom, and on its back half five taped cartons in three layers (they collide, as the two
-- blocks did); the near half (+x) is clear for the loot, as it was.
function ShopLooks.pallet(parent: Instance, cf: CFrame): boolean
	if not Looks.prop("pallet") then
		return false
	end
	local m = piece("Pallet", parent)
	local wood = C.PaleWood
	for i, z in { -1.8, 0, 1.8 } do
		local s = solid(m, cf, 0, 0.25, z, 4, 0.3, 0.34, dark(wood, 0.12), M.Wood, "Stringer")
		if i == 2 then
			m.PrimaryPart = s
		end
	end
	for i = 0, 6 do
		solid(m, cf, -1.77 + i * 0.59, 0.45, 0, 0.46, 0.1, 4, wood, M.WoodPlanks, "Board").CastShadow = false
	end
	for _, x in { -1.75, 0, 1.75 } do
		trim(m, cf, x, 0.05, 0, 0.5, 0.1, 4, dark(wood, 0.06), M.WoodPlanks, "Board")
	end
	local r = Parts.own(cf)
	local tape = Color3.fromRGB(214, 198, 160)
	local function carton(x: number, y: number, z: number, sx: number, sy: number, sz: number)
		local c = at(cf, x, y, z) * CFrame.Angles(0, r:NextNumber(-0.05, 0.05), 0)
		local col = Parts.jitter(r, C.Cardboard, 0.1)
		Parts.part(m, Vector3.new(sx, sy, sz), c * CFrame.new(0, sy / 2, 0), col, M.Cardboard, { Name = "Carton" })
		trim(m, c, 0, sy + 0.004, 0, 0.2, 0.01, sz + 0.01, tape, SMOOTH, "Tape")
		for _, s in { -1, 1 } do
			trim(m, c, 0, sy - 0.2, s * (sz / 2 + 0.004), 0.2, 0.4, 0.01, tape, SMOOTH, "Tape")
		end
	end
	carton(-0.86, 0.5, -0.96, 2.0, 1.05, 1.84)
	carton(-0.86, 0.5, 0.96, 2.0, 1.05, 1.84)
	carton(-0.9, 1.55, -0.9, 1.9, 1.05, 1.8)
	carton(-0.82, 1.55, 0.98, 1.84, 1.05, 1.76)
	carton(-0.85, 2.6, -0.1, 1.5, 1.2, 2.6)
	return true
end

-- "cctv": the desk the cameras' monitors stand on, `w` wide and 2.2 deep, its wall at +Z: a top
-- with a rounded nose on two end panels, a modesty panel, a drawer pedestal under its right; on
-- it a keyboard, a mouse, a recorder with its lamps, and a monitor at each of `xs` (along the
-- desk): a foot, a neck, a shell, and the screen where it was and as it was (a part named
-- "Screen": Career/RoomLights leaves it lit).
function ShopLooks.cctv(parent: Instance, cf: CFrame, w: number, xs: { number }, wood: Color3): boolean
	if not Looks.prop("cctv") then
		return false
	end
	local m = piece("MonitorDesk", parent)
	m.PrimaryPart = solid(m, cf, 0, 2.63, 0, w, 0.14, 2.2, wood, M.Wood, "MonitorDesk")
	rod(m, at(cf, 0, 2.63, -1.1), 0.14, w, "x", wood, M.Wood, "Nose")
	for _, s in { -1, 1 } do
		solid(m, cf, s * (w / 2 - 0.4), 1.28, 0.1, 0.4, 2.56, 2.0, dark(wood, 0.1), M.Wood, "MonitorDesk")
	end
	trim(m, cf, 0, 1.7, 0.95, w - 0.8, 1.5, 0.08, dark(wood, 0.16), M.Wood, "Modesty")
	local px = w / 2 - 1.15
	trim(m, cf, px, 1.4, 0.05, 1.0, 2.3, 1.8, dark(wood, 0.06), M.Wood, "Pedestal")
	for i = 0, 2 do
		trim(m, cf, px, 0.62 + i * 0.74, -0.86, 0.9, 0.64, 0.03, pale(wood, 0.06), M.Wood, "Drawer")
		rod(m, at(cf, px, 0.62 + i * 0.74, -0.9), 0.06, 0.4, "x", STEEL, M.Metal, "Pull")
	end
	local mx = math.clamp(xs[1] or 0, -w / 2 + 0.9, w / 2 - 0.9)
	trim(m, cf, mx, 2.73, -0.45, 1.1, 0.05, 0.36, INK, SMOOTH, "Keyboard")
	trim(m, cf, mx, 2.76, -0.45, 1.0, 0.02, 0.28, Color3.fromRGB(64, 66, 70), SMOOTH, "Keys")
	trim(m, cf, mx + 0.85, 2.73, -0.45, 0.16, 0.06, 0.24, INK, SMOOTH, "Mouse")
	local rx = -w / 2 + 0.75
	trim(m, cf, rx, 2.8, 0.15, 1.0, 0.2, 0.7, INK, SMOOTH, "Recorder")
	for i, c in { Color3.fromRGB(90, 220, 120), Color3.fromRGB(230, 80, 60) } do
		trim(m, cf, rx - 0.5 + i * 0.12, 2.8, -0.205, 0.05, 0.05, 0.01, c, M.Neon, "Led")
	end
	for _, x in xs do
		trim(m, cf, x, 2.72, 0.66, 0.6, 0.04, 0.36, INK, SMOOTH, "Foot")
		trim(m, cf, x, 3.0, 0.74, 0.12, 0.56, 0.06, INK, SMOOTH, "Neck")
		trim(m, cf, x, 3.75, 0.7, 1.3, 1.1, 0.1, INK, SMOOTH, "Monitor")
		trim(m, cf, x, 3.75, 0.64, 1.1, 0.9, 0.02, Color3.fromRGB(70, 96, 120), M.Neon, "Screen")
	end
	return true
end

-- The jeweller's and the boutique -------------------------------------------------------------------------------

-- "displaycase": a lit glass display case `w` × `d` (along x and z, as the building's), its
-- deck `deck` up and its glass to `top` (the lid over it is the shop file's: a pane that
-- breaks). A cabinet on a recessed plinth with an inlaid strip, a raised panel a bay on every
-- side that shows, the cloth deck, the four panes (`wall`, "x0" | "x1" | "z1": cloth there
-- instead, the side that stands against a wall), a post up each corner and a frame round the
-- top in `metal`, the light strip where it was, and on the deck, clear of the loot's spots
-- (`nx` × `nz`, Kit.grid's), empty display forms: a T-bar, a ring tray, a neck form.
function ShopLooks.displayCase(parent: Instance, cf: CFrame, w: number, d: number, o: { [string]: any }): boolean
	if not Looks.prop("displaycase") then
		return false
	end
	local m = piece("DisplayCase", parent)
	local cab: Color3, metal: Color3, cloth: Color3 = o.cabinet, o.metal, o.cloth
	local deck: number, top: number, lid: number = o.deck, o.top, o.lid
	local wall: string? = o.wall
	local gt = 0.12
	solid(m, cf, 0, 0.14, 0, w - 0.16, 0.28, d - 0.16, dark(cab, 0.5), SMOOTH, "Kick")
	m.PrimaryPart = solid(m, cf, 0, (0.28 + deck) / 2, 0, w, deck - 0.28, d, cab, M.Wood, "DisplayCase")
	trim(m, cf, 0, 0.345, 0, w + 0.03, 0.07, d + 0.03, metal, M.Metal, "Inlay")
	local raised = pale(cab, 0.09)
	local ph = deck - 0.28 - 0.5
	local py = (0.28 + deck) / 2 + 0.03
	local function face(axis: string, s: number, len: number, across: number)
		local n = math.max(1, math.floor(len / 2.2 + 0.5))
		local pw = (len - 0.24) / n
		for i = 1, n do
			local u = -(len - 0.24) / 2 + (i - 0.5) * pw
			if axis == "z" then
				trim(m, cf, u, py, s * (across / 2 + 0.012), pw - 0.2, ph, 0.03, raised, M.Wood, "Panel")
			else
				trim(m, cf, s * (across / 2 + 0.012), py, u, 0.03, ph, pw - 0.2, raised, M.Wood, "Panel")
			end
		end
	end
	face("z", -1, w, d)
	if wall ~= "z1" then
		face("z", 1, w, d)
	end
	if wall ~= "x0" then
		face("x", -1, d, w)
	end
	if wall ~= "x1" then
		face("x", 1, d, w)
	end
	trim(m, cf, 0, deck + 0.02, 0, w - 0.24, 0.04, d - 0.24, cloth, M.Fabric, "Deck")
	local gy, gh = (deck + top) / 2, top - deck
	local function pane(x: number, z: number, sx: number, sz: number, backing: boolean)
		if backing then
			solid(m, cf, x, gy, z, sx, gh, sz, cloth, M.Fabric, "CaseBack")
		else
			local g = solid(m, cf, x, gy, z, sx, gh, sz, C.Glass, M.Glass, "CaseGlass")
			g.Transparency = 0.72
			g.CastShadow = false
		end
	end
	pane(0, -d / 2 + gt / 2, w, gt, false)
	pane(0, d / 2 - gt / 2, w, gt, wall == "z1")
	pane(-w / 2 + gt / 2, 0, gt, d - 2 * gt, wall == "x0")
	pane(w / 2 - gt / 2, 0, gt, d - 2 * gt, wall == "x1")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			trim(m, cf, sx * (w / 2 - 0.03), gy, sz * (d / 2 - 0.03), 0.07, gh, 0.07, metal, M.Metal, "Post")
		end
	end
	local fy, fh = (top - 0.05 + lid + 0.03) / 2, lid + 0.03 - (top - 0.05)
	for _, s in { -1, 1 } do
		trim(m, cf, 0, fy, s * d / 2, w + 0.06, fh, 0.07, metal, M.Metal, "Frame")
		trim(m, cf, s * w / 2, fy, 0, 0.07, fh, d - 0.07, metal, M.Metal, "Frame")
	end
	trim(m, cf, 0, top - 0.09, -d / 2 + gt + 0.06, w - 0.4, 0.1, 0.12, o.glow, M.Neon, "Light")
	-- (the forms stand between the spots and at the ends, along the case's longer side)
	local nx: number, nz: number = o.nx or 1, o.nz or 1
	local alongX = w >= d
	local len = if alongX then w - 1.2 else d - 0.9
	local n = if alongX then nx else nz
	local places = { -(if alongX then w else d) / 2 + 0.42, (if alongX then w else d) / 2 - 0.42 }
	for i = 1, n - 1 do
		table.insert(places, -len / 2 + len * i / n)
	end
	local r = Parts.own(cf)
	local form = pale(cloth, 0.3)
	local y0 = deck + 0.04
	for _, u in places do
		local c = if alongX then at(cf, u, y0, 0) else at(cf, 0, y0, u) * CFrame.Angles(0, math.pi / 2, 0)
		local kind = r:NextInteger(1, 3)
		if kind == 1 then
			rod(m, at(c, 0, 0.02, 0), 0.26, 0.04, "y", form, M.Fabric, "FormFoot")
			rod(m, at(c, 0, 0.22, 0), 0.05, 0.4, "y", metal, M.Metal, "FormPost")
			rod(m, at(c, 0, 0.42, 0), 0.08, 0.46, "z", form, M.Fabric, "FormBar")
		elseif kind == 2 then
			trim(m, c, 0, 0.04, 0, 0.34, 0.08, 0.5, form, M.Fabric, "FormTray")
			for _, z in { -0.14, 0, 0.14 } do
				trim(m, c, 0, 0.085, z, 0.26, 0.012, 0.03, dark(cloth, 0.5), M.Fabric, "FormSlot")
			end
		else
			local bust = c * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(-14))
			trim(m, c, 0, 0.025, 0, 0.3, 0.05, 0.36, form, M.Fabric, "FormFoot")
			trim(m, bust, 0, 0.26, 0, 0.09, 0.5, 0.32, form, M.Fabric, "FormNeck")
		end
	end
	return true
end

-- "mirror": a mirror `w` × `h` on a wall, its glass facing -Z on `cf` (the glass's middle): the
-- glass it was, in a frame of `frame`. Nothing in it collides.
function ShopLooks.mirror(parent: Instance, cf: CFrame, w: number, h: number, frame: Color3): boolean
	if not Looks.prop("mirror") then
		return false
	end
	local m = piece("Mirror", parent)
	local glass = trim(m, cf, 0, 0, 0, w, h, 0.05, Color3.fromRGB(184, 192, 196), M.Glass, "Glass")
	glass.Reflectance = 0.3
	m.PrimaryPart = glass
	for _, s in { -1, 1 } do
		trim(m, cf, s * (w / 2 + 0.05), 0, -0.02, 0.14, h + 0.24, 0.1, frame, M.Metal, "Frame")
		trim(m, cf, 0, s * (h / 2 + 0.05), -0.02, w - 0.04, 0.14, 0.1, frame, M.Metal, "Frame")
	end
	return true
end

-- "curtain": the folds of a fitting room's curtain, over the flat cloth the shop file hangs
-- (which still hides you): a row of rolls `w` wide and `h` tall on `cf` (the cloth's middle),
-- every other one a shade deeper. Nothing in it collides, and nothing in it blocks sight.
function ShopLooks.curtain(parent: Instance, cf: CFrame, w: number, h: number, color: Color3): boolean
	if not Looks.prop("curtain") then
		return false
	end
	local m = piece("Curtain", parent)
	local n = math.max(2, math.floor(w / 0.3 + 0.5))
	for i = 1, n do
		local x = -w / 2 + w * (i - 0.5) / n
		local c = if i % 2 == 0 then dark(color, 0.14) else color
		local fold = rod(m, at(cf, x, 0, if i % 2 == 0 then 0.03 else -0.03), 0.3, h, "y", c, M.Fabric, "Fold")
		if i == 1 then
			m.PrimaryPart = fold
		end
	end
	return true
end

-- A garment on its hanger, under the rail at `g` (the rail's centre line; the garment's width
-- along g's x): a hook, sloping shoulders with a collar between them, the body (it collides, as
-- the slab did: you push past clothes) and a sleeve down each side, long on a coat and short on
-- a top. `bagged`: a pale garment bag with its zip.
local CLOTH = M.Leather -- (a soft matt weave that keeps its colour; Fabric is a coarse dark knit)
local function garment(m: Model, g: CFrame, h: number, col: Color3, bagged: boolean?)
	rod(m, at(g, 0, -0.05, 0), 0.035, 0.22, "y", STEEL, M.Metal, "Hook")
	for _, s in { -1, 1 } do
		local sh = T.ramp(m, at(g, s * 0.34, -0.26, 0), 0.68, 0.2, 0.14, -s, col, CLOTH, "Shoulder")
		if bagged then
			sh.Transparency = 0.25
		end
	end
	local wide = if bagged then 1.36 else 1.02
	local body = Parts.part(m, Vector3.new(wide, h - 0.36, 0.14), at(g, 0, -0.36 - (h - 0.36) / 2, 0), col, CLOTH, {
		Name = if bagged then "GarmentBag" else "Garment",
		CastShadow = false,
	})
	if bagged then
		body.Transparency = 0.25
		trim(m, g, 0, -0.36 - (h - 0.36) / 2, -0.075, 0.03, h - 0.5, 0.01, Color3.fromRGB(120, 122, 128), SMOOTH, "Zip")
		return
	end
	trim(m, g, 0, -0.2, -0.01, 0.34, 0.12, 0.17, dark(col, 0.22), CLOTH, "Collar")
	local long = if h >= 3 then h * 0.56 else 0.62
	for _, s in { -1, 1 } do
		local sleeve = at(g, s * 0.585, -0.34, 0) * CFrame.Angles(0, 0, s * math.rad(4))
		trim(m, sleeve, 0, -long / 2, 0, 0.19, long, 0.13, dark(col, 0.1), CLOTH, "Sleeve")
	end
end

-- "clothesrail": a clothes rail `len` long (along x), its tube `railH` up: two posts on flat
-- feet with a cap each, the tube (posts and tube collide, as they did), and a garment at each
-- of `items` ({ x, h, color }: where along the rail, how long, and its colour, as the old slabs
-- were drawn). `bagged`: stock in garment bags.
function ShopLooks.clothesRail(
	parent: Instance,
	cf: CFrame,
	len: number,
	railH: number,
	items: { { x: number, h: number, color: Color3 } },
	bagged: boolean?
): boolean
	if not Looks.prop("clothesrail") then
		return false
	end
	local m = piece("ClothesRail", parent)
	for i, s in { -len / 2, len / 2 } do
		local post = T.post(m, at(cf, s, railH / 2, 0), 0.16, railH, C.Steel, M.Metal, "RailPost")
		if i == 1 then
			m.PrimaryPart = post
		end
		trim(m, cf, s, 0.06, 0, 0.22, 0.12, 1.7, C.Steel, M.Metal, "Foot")
		for _, z in { -0.8, 0.8 } do
			rod(m, at(cf, s, 0.07, z), 0.2, 0.26, "x", INK, SMOOTH, "Glide")
		end
		rod(m, at(cf, s, railH + 0.03, 0), 0.24, 0.06, "y", C.Steel, M.Metal, "Cap")
	end
	local tube = rod(m, at(cf, 0, railH - 0.07, 0), 0.14, len + 0.1, "x", C.Steel, M.Metal, "Rail")
	tube.CanCollide = true
	tube.CanQuery = true
	local r = Parts.own(cf)
	for _, it in items do
		local g = at(cf, it.x, railH - 0.07, 0) * CFrame.Angles(0, math.pi / 2 + r:NextNumber(-0.07, 0.07), 0)
		garment(m, g, it.h, it.color, bagged)
	end
	return true
end

-- "knittable": a table of folded knitwear `w` × `d`, its top 2.6 up: a cabinet base on a
-- recessed kick with an inlaid strip and a raised panel a bay, a top with rounded long edges,
-- and at each end a stack of four folded jumpers (a rolled fold to the front, a neckband on the
-- top one). `colors`: the four the old slabs drew, the -x stack's two first. `o`: base, top,
-- metal.
function ShopLooks.knitTable(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	colors: { Color3 },
	o: { [string]: any }
): boolean
	if not Looks.prop("knittable") then
		return false
	end
	local m = piece("KnitTable", parent)
	local base: Color3, top: Color3 = o.base, o.top
	local bw, bd = w - 0.7, d - 0.7
	solid(m, cf, 0, 0.15, 0, bw - 0.16, 0.3, bd - 0.16, dark(base, 0.5), SMOOTH, "Kick")
	m.PrimaryPart = solid(m, cf, 0, 1.35, 0, bw, 2.1, bd, base, M.Wood, "TableBase")
	trim(m, cf, 0, 0.36, 0, bw + 0.03, 0.07, bd + 0.03, o.metal, M.Metal, "Inlay")
	local raised = pale(base, 0.09)
	local n = math.max(1, math.floor(bw / 2.2 + 0.5))
	local pw = (bw - 0.24) / n
	for _, s in { -1, 1 } do
		for i = 1, n do
			local x = -(bw - 0.24) / 2 + (i - 0.5) * pw
			trim(m, cf, x, 1.4, s * (bd / 2 + 0.012), pw - 0.2, 1.6, 0.03, raised, M.Wood, "Panel")
		end
		trim(m, cf, s * (bw / 2 + 0.012), 1.4, 0, 0.03, 1.6, bd - 0.44, raised, M.Wood, "Panel")
	end
	solid(m, cf, 0, 2.5, 0, w, 0.2, d, top, M.Wood, "Table")
	for _, z in { -d / 2, d / 2 } do
		rod(m, at(cf, 0, 2.5, z), 0.2, w, "x", top, M.Wood, "Nose")
	end
	local r = Parts.own(cf)
	for si, s in { -1, 1 } do
		local a, b = colors[si * 2 - 1] or top, colors[si * 2] or top
		for j = 0, 3 do
			local col = if j == 0 then a elseif j == 1 then b elseif j == 2 then a:Lerp(b, 0.5) else pale(b, 0.2)
			local c = at(cf, s * (w / 2 - 0.65) + r:NextNumber(-0.04, 0.04), 2.6 + j * 0.2, r:NextNumber(-0.03, 0.03))
			trim(m, c, 0, 0.1, 0.05, 0.98, 0.2, 0.7, col, M.Fabric, "Knit")
			rod(m, at(c, 0, 0.1, -0.3), 0.2, 0.98, "x", col, M.Fabric, "Fold")
			if j == 3 then
				trim(m, c, 0, 0.203, -0.18, 0.34, 0.01, 0.14, dark(col, 0.25), M.Fabric, "Neck")
			end
		end
	end
	return true
end

-- A handbag on a shelf (base centre `c`, its front -Z): a body under a flap with a clasp, piping
-- round its foot, and a strap handle.
local function handbag(m: Model, c: CFrame, col: Color3, metal: Color3)
	trim(m, c, 0, 0.31, 0, 1.0, 0.62, 0.4, col, M.Leather, "Bag")
	trim(m, c, 0, 0.025, 0, 1.03, 0.05, 0.43, dark(col, 0.3), M.Leather, "Piping")
	trim(m, c, 0, 0.52, -0.01, 1.02, 0.24, 0.42, dark(col, 0.16), M.Leather, "Flap")
	trim(m, c, 0, 0.4, -0.225, 0.14, 0.1, 0.03, metal, M.Metal, "Clasp")
	for _, s in { -1, 1 } do
		rod(m, at(c, s * 0.27, 0.8, 0), 0.05, 0.36, "y", dark(col, 0.1), M.Leather, "Strap")
	end
	rod(m, at(c, 0, 0.98, 0), 0.05, 0.59, "x", dark(col, 0.1), M.Leather, "Strap")
end

-- "bagwall": the wall of handbags, `len` long and `d` deep, its wall at +Z: a plinth on a kick
-- with a raised panel a bay, a cloth back, three shelves with a deep edge and the light under
-- each, a divider every three studs, and a handbag in each cubby of the plinth and of the top
-- shelf (the two between are the loot's). `colors`: the bags' as the old ones were drawn, a
-- cubby's low one then its top one. `o`: base, wood, cloth, metal, glow.
function ShopLooks.bagWall(
	parent: Instance,
	cf: CFrame,
	len: number,
	d: number,
	colors: { Color3 },
	o: { [string]: any }
): boolean
	if not Looks.prop("bagwall") then
		return false
	end
	local m = piece("BagWall", parent)
	local wood: Color3 = o.wood
	local L = len + 0.16
	solid(m, cf, 0, 0.13, 0.06, L - 0.1, 0.26, d - 0.12, dark(o.base, 0.5), SMOOTH, "Kick")
	m.PrimaryPart = solid(m, cf, 0, 0.63, 0, L, 0.74, d, o.base, M.Wood, "BagPlinth")
	trim(m, cf, 0, 4.0, d / 2 - 0.04, len, 6.0, 0.08, o.cloth, M.Fabric, "Back")
	local bays = math.max(1, math.floor(len / 3 + 0.5))
	for i = 0, bays do
		solid(m, cf, -len / 2 + i * len / bays, 3.94, 0, 0.16, 5.88, d, wood, M.Wood, "Divider")
	end
	for i = 1, bays do
		local x = -len / 2 + (i - 0.5) * len / bays
		trim(m, cf, x, 0.65, -d / 2 - 0.012, len / bays - 0.4, 0.46, 0.03, pale(o.base, 0.09), M.Wood, "Panel")
	end
	for _, y in { 3.0, 5.0, 7.0 } do
		solid(m, cf, 0, y - 0.06, 0, L, 0.12, d, wood, M.Wood, "Shelf")
		trim(m, cf, 0, y - 0.09, -d / 2 - 0.02, L + 0.04, 0.2, 0.06, dark(wood, 0.12), M.Wood, "Edge")
		trim(m, cf, 0, y - 0.14, -d / 2 + 0.21, len, 0.04, 0.18, o.glow, M.Neon, "Light")
	end
	local r = Parts.own(cf)
	for i = 1, bays do
		local x = -len / 2 + (i - 0.5) * len / bays
		for k, y in { 1.0, 7.0 } do
			local col = colors[(i - 1) * 2 + k] or o.cloth
			handbag(m, at(cf, x, y, 0) * CFrame.Angles(0, r:NextNumber(-0.2, 0.2), 0), col, o.metal)
		end
	end
	return true
end

-- A pair of shoes on a shelf (`c` between them, toes to -Z): a sole, the quarter and the vamp.
local function shoes(m: Model, c: CFrame, col: Color3)
	for _, s in { -1, 1 } do
		local f = at(c, s * 0.21, 0, 0) * CFrame.Angles(0, s * -0.1, 0)
		trim(m, f, 0, 0.03, 0, 0.3, 0.06, 0.92, dark(col, 0.55), SMOOTH, "Sole")
		trim(m, f, 0, 0.2, 0.22, 0.28, 0.28, 0.44, col, M.Leather, "Quarter")
		rod(m, at(f, 0, 0.13, -0.2), 0.27, 0.46, "z", col, M.Leather, "Vamp")
	end
end

-- "shoewall": the shoe wall, `len` long and `d` deep, its wall at +Z: a plinth on a kick, a
-- cloth back, three uprights, four shelves with an edge, and pairs of shoes along the plinth
-- and the upper two shelves (the lower two are the loot's). `colors`: the six the old pairs
-- drew. `o`: base, wood, cloth.
function ShopLooks.shoeWall(
	parent: Instance,
	cf: CFrame,
	len: number,
	d: number,
	colors: { Color3 },
	o: { [string]: any }
): boolean
	if not Looks.prop("shoewall") then
		return false
	end
	local m = piece("ShoeWall", parent)
	local wood: Color3 = o.wood
	local L = len + 0.16
	solid(m, cf, 0, 0.12, 0.06, L - 0.1, 0.24, d - 0.12, dark(o.base, 0.5), SMOOTH, "Kick")
	m.PrimaryPart = solid(m, cf, 0, 0.52, 0, L, 0.56, d, o.base, M.Wood, "ShoePlinth")
	trim(m, cf, 0, 4.2, d / 2 - 0.04, len, 6.8, 0.08, o.cloth, M.Fabric, "Back")
	for _, x in { -len / 2, 0, len / 2 } do
		solid(m, cf, x, 4.2, 0, 0.16, 6.8, d, wood, M.Wood, "Upright")
	end
	trim(m, cf, 0, 7.66, -0.03, L + 0.1, 0.12, d + 0.06, dark(wood, 0.12), M.Wood, "Cap")
	for _, y in { 2.2, 3.6, 5.0, 6.4 } do
		solid(m, cf, 0, y - 0.05, 0, L, 0.1, d, wood, M.Wood, "Shelf")
		trim(m, cf, 0, y - 0.07, -d / 2 - 0.02, L + 0.04, 0.16, 0.05, dark(wood, 0.12), M.Wood, "Edge")
	end
	local r = Parts.own(cf)
	local k = 0
	for _, y in { 0.8, 5.0, 6.4 } do
		for _, u in { -0.75, -0.25, 0.25, 0.75 } do
			k += 1
			local col = dark(colors[(k - 1) % math.max(1, #colors) + 1] or wood, r:NextNumber(0, 0.3))
			shoes(
				m,
				at(cf, u * len / 2 + r:NextNumber(-0.15, 0.15), y, 0) * CFrame.Angles(0, r:NextNumber(-0.25, 0.25), 0),
				col
			)
		end
	end
	return true
end

-- What stood plain round the shops (2026-12-18, the last of them) ------------------------------------------

-- A cylinder from `a` to `b` (points in the fixture's frame): a hose, a rod that leans. A detail.
local function pipe(
	m: Model,
	cf: CFrame,
	a: Vector3,
	b: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	local pa, pb = cf * a, cf * b
	-- (a Cylinder's axis is its X: lookAt's -Z turned onto it; a run straight up needs another "up")
	local up = if math.abs((pb - pa).Unit.Y) > 0.99 then cf.XVector else Vector3.yAxis
	local c = CFrame.lookAt((pa + pb) / 2, pb, up) * CFrame.Angles(0, math.rad(90), 0)
	local p = Parts.deco(m, Vector3.new((pb - pa).Magnitude, d, d), c, color, material, { Name = name })
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- "icechest": the ice merchandiser out front of the gas station, `w` by `d` and `h` high: the
-- cabinet (the old box, which collides), a kick, two insulated doors with a panel, a bar handle
-- and hinges each, a hasp between them, a blank header with a thermometer, louvres up each side
-- and a lid. Nothing is written on it.
function ShopLooks.iceChest(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	color: Color3,
	accent: Color3
): boolean
	if not Looks.prop("icechest") then
		return false
	end
	local m = piece("IceChest", parent)
	local f = -d / 2
	m.PrimaryPart = solid(m, cf, 0, h / 2, 0, w, h, d, color, SMOOTH, "IceChest")
	trim(m, cf, 0, 0.15, f - 0.01, w - 0.1, 0.3, 0.02, ALU, SMOOTH, "Kick")
	trim(m, cf, 0, h - 0.3, f - 0.02, w - 0.2, 0.44, 0.04, accent, SMOOTH, "Header")
	trim(m, cf, 0, h + 0.025, 0, w + 0.06, 0.05, d + 0.06, dark(color, 0.12), SMOOTH, "Lid")
	local dw = (w - 0.5) / 2
	local y0, y1 = 0.42, h - 0.62
	local mid = (y0 + y1) / 2
	for _, s in { -1, 1 } do
		local x = s * (dw / 2 + 0.06)
		trim(m, cf, x, mid, f - 0.03, dw, y1 - y0, 0.06, dark(color, 0.06), SMOOTH, "Door")
		trim(m, cf, x, mid, f - 0.065, dw - 0.34, y1 - y0 - 0.34, 0.02, accent, SMOOTH, "DoorPanel")
		rod(m, at(cf, s * 0.24, mid, f - 0.15), 0.07, 0.9, "y", STEEL, M.Metal, "Handle")
		for _, y in { -0.38, 0.38 } do
			trim(m, cf, s * 0.24, mid + y, f - 0.1, 0.06, 0.06, 0.1, STEEL, M.Metal, "Handle")
		end
		for _, y in { y0 + 0.3, y1 - 0.3 } do
			trim(m, cf, s * (dw + 0.09), y, f - 0.05, 0.08, 0.26, 0.08, STEEL, M.Metal, "Hinge")
		end
		-- (the compressor's louvres, up the side)
		for i = 0, 3 do
			trim(m, cf, s * (w / 2 + 0.008), h - 0.5 - i * 0.13, 0.25, 0.016, 0.06, d * 0.42, ALU, SMOOTH, "Louvre")
		end
	end
	trim(m, cf, 0, mid + 0.75, f - 0.07, 0.2, 0.14, 0.03, STEEL, M.Metal, "Hasp")
	rod(m, at(cf, w / 2 - 0.5, h - 0.3, f - 0.045), 0.3, 0.03, "z", INK, SMOOTH, "Dial")
	rod(m, at(cf, w / 2 - 0.5, h - 0.3, f - 0.052), 0.24, 0.03, "z", WHITE, SMOOTH, "DialFace")
	return true
end

-- "cylindercage": the locked cage of gas bottles beside it, `w` by `d` and `h` high. Its volume
-- is the old part (which collides), drawn fainter: the mesh. Round it a steel frame, bars up
-- and across the front and both ends, a sheet roof, a tray, a hasp and a padlock on the front's
-- two leaves; in it three plain bottles (a foot ring, the shell, its shoulder, a collar).
-- Nothing is written on any of it.
function ShopLooks.cylinderCage(parent: Instance, cf: CFrame, w: number, d: number, h: number, color: Color3): boolean
	if not Looks.prop("cylindercage") then
		return false
	end
	local m = piece("CylinderCage", parent)
	local frame = dark(color, 0.55)
	local body = solid(m, cf, 0, h / 2, 0, w, h, d, color, M.Metal, "Cage")
	body.Transparency = 0.8
	body.CastShadow = false
	m.PrimaryPart = body
	local hx, hz = w / 2 - 0.06, d / 2 - 0.06
	local B = 0.12
	for _, x in { -hx, hx } do
		for _, z in { -hz, hz } do
			trim(m, cf, x, h / 2, z, B, h, B, frame, M.Metal, "Post")
		end
		for _, y in { B / 2, h / 2, h - B / 2 } do
			trim(m, cf, x, y, 0, B, B, d - 2 * B, frame, M.Metal, "Rail")
		end
		for _, z in { -d / 4, 0, d / 4 } do
			rod(m, at(cf, x, h / 2, z), 0.04, h - 2 * B, "y", frame, M.Metal, "Bar")
		end
		for _, k in { 1 / 6, 2 / 6, 4 / 6, 5 / 6 } do
			rod(m, at(cf, x, h * k, 0), 0.04, d - 2 * B, "z", frame, M.Metal, "Bar")
		end
	end
	for _, z in { -hz, hz } do
		for _, y in { B / 2, h - B / 2 } do
			trim(m, cf, 0, y, z, w - 2 * B, B, B, frame, M.Metal, "Rail")
		end
	end
	trim(m, cf, 0, h / 2, -hz, w - 2 * B, B, B, frame, M.Metal, "Rail")
	trim(m, cf, 0, h / 2, -hz - 0.01, B, h - 2 * B, B, frame, M.Metal, "Stile")
	for _, x in { -w / 3, -w / 6, w / 6, w / 3 } do
		rod(m, at(cf, x, h / 2, -hz), 0.04, h - 2 * B, "y", frame, M.Metal, "Bar")
	end
	for _, k in { 1 / 6, 2 / 6, 4 / 6, 5 / 6 } do
		rod(m, at(cf, 0, h * k, -hz), 0.04, w - 2 * B, "x", frame, M.Metal, "Bar")
	end
	trim(m, cf, 0, h + 0.02, 0, w + 0.1, 0.04, d + 0.1, frame, M.Metal, "Roof")
	trim(m, cf, 0, 0.16, 0, w - 2 * B, 0.08, d - 2 * B, dark(color, 0.3), M.Metal, "Tray")
	trim(m, cf, 0, h * 0.56, -hz - 0.08, 0.34, 0.12, 0.04, STEEL, M.Metal, "Hasp")
	trim(m, cf, 0.05, h * 0.56 - 0.16, -hz - 0.1, 0.16, 0.16, 0.06, Color3.fromRGB(176, 150, 90), M.Metal, "Padlock")
	for _, y in { h * 0.25, h * 0.8 } do
		trim(m, cf, -hx - 0.02, y, -hz - 0.02, 0.1, 0.24, 0.1, STEEL, M.Metal, "Hinge")
	end
	local shell = Color3.fromRGB(214, 214, 208)
	for i, x in { -w * 0.29, 0, w * 0.29 } do
		local c = at(cf, x, 0.2, if i == 2 then 0.26 else -0.2)
		local dia, tall = 0.8, 1.2
		rod(m, at(c, 0, 0.07, 0), dia * 0.86, 0.14, "y", dark(shell, 0.45), M.Metal, "BottleFoot")
		rod(m, at(c, 0, 0.14 + tall / 2, 0), dia, tall, "y", shell, M.Metal, "Bottle")
		Parts.deco(m, Vector3.new(dia, dia, dia), at(c, 0, 0.14 + tall, 0), shell, M.Metal, {
			Name = "BottleShoulder",
			Shape = Enum.PartType.Ball,
		})
		rod(m, at(c, 0, 0.14 + tall + 0.46, 0), dia * 0.5, 0.26, "y", dark(shell, 0.3), M.Metal, "BottleCollar")
	end
	return true
end

-- "airmachine": the tyre air tower at the forecourt's edge, `w` across by `d` and `h` high, its
-- face -Z: the cabinet (the old box, which collides) on a bolted plate under a cap, a pale face
-- with a gauge (bezel, dial, needle), two buttons and a blank plate, the hose coiled on its hook
-- with its end and chuck hanging, louvres low on both sides.
function ShopLooks.airMachine(parent: Instance, cf: CFrame, w: number, d: number, h: number, color: Color3): boolean
	if not Looks.prop("airmachine") then
		return false
	end
	local m = piece("AirMachine", parent)
	local f = -d / 2
	local deep = dark(color, 0.35)
	local rubber = Color3.fromRGB(34, 34, 38)
	m.PrimaryPart = solid(m, cf, 0, h / 2, 0, w, h, d, color, M.Metal, "AirMachine")
	trim(m, cf, 0, 0.03, 0, w + 0.24, 0.06, d + 0.24, deep, M.Metal, "BasePlate")
	for _, x in { -(w / 2 + 0.06), w / 2 + 0.06 } do
		for _, z in { -(d / 2 + 0.06), d / 2 + 0.06 } do
			rod(m, at(cf, x, 0.09, z), 0.1, 0.08, "y", STEEL, M.Metal, "Bolt")
		end
		for i = 0, 2 do
			trim(
				m,
				cf,
				x + (if x < 0 then 0.052 else -0.052),
				0.7 + i * 0.14,
				0,
				0.016,
				0.06,
				d * 0.6,
				deep,
				M.Metal,
				"Louvre"
			)
		end
	end
	trim(m, cf, 0, h + 0.04, 0, w + 0.08, 0.08, d + 0.08, deep, M.Metal, "Cap")
	trim(m, cf, 0, h - 1.05, f - 0.012, w - 0.16, 1.6, 0.024, pale(color, 0.7), SMOOTH, "Face")
	rod(m, at(cf, 0, h - 0.7, f - 0.04), 0.56, 0.06, "z", STEEL, M.Metal, "GaugeBezel")
	rod(m, at(cf, 0, h - 0.7, f - 0.06), 0.46, 0.03, "z", WHITE, SMOOTH, "GaugeDial")
	Parts.deco(
		m,
		Vector3.new(0.03, 0.2, 0.012),
		at(cf, 0, h - 0.7, f - 0.08) * CFrame.Angles(0, 0, math.rad(-40)) * CFrame.new(0, 0.07, 0),
		Color3.fromRGB(190, 52, 44),
		SMOOTH,
		{ Name = "GaugeNeedle" }
	)
	rod(m, at(cf, -0.17, h - 1.25, f - 0.04), 0.14, 0.05, "z", Color3.fromRGB(70, 150, 96), SMOOTH, "Button")
	rod(m, at(cf, 0.17, h - 1.25, f - 0.04), 0.14, 0.05, "z", Color3.fromRGB(190, 52, 44), SMOOTH, "Button")
	trim(m, cf, 0, h - 1.62, f - 0.03, w - 0.4, 0.3, 0.012, WHITE, SMOOTH, "Plate")
	-- the hose: its coil on a hook, the end and its chuck hanging
	local cy = h * 0.36
	rod(m, at(cf, 0, cy, f - 0.07), math.min(0.9, w - 0.1), 0.12, "z", rubber, M.Rubber, "HoseCoil")
	rod(m, at(cf, 0, cy, f - 0.075), 0.46, 0.12, "z", color, M.Metal, "HoseEye")
	trim(m, cf, 0, cy + 0.44, f - 0.08, 0.2, 0.06, 0.16, STEEL, M.Metal, "HoseHook")
	rod(m, at(cf, 0.36, cy - 0.7, f - 0.07), 0.09, 0.7, "y", rubber, M.Rubber, "Hose")
	rod(m, at(cf, 0.36, cy - 1.14, f - 0.07), 0.12, 0.2, "y", STEEL, M.Metal, "Chuck")
	return true
end

-- A category's sign: what it sells as a plain shape in two tones (1 a phone, 2 a laptop, 3 a
-- screen on its foot), no letters. `c` its middle on the board's face, the face -Z.
local function pictogram(m: Model, c: CFrame, kind: number, light: Color3, deep: Color3)
	local z, z2 = -0.006, -0.014
	if kind == 1 then
		trim(m, c, 0, 0, z, 0.5, 0.9, 0.012, light, SMOOTH, "Sign")
		trim(m, c, 0, 0.04, z2, 0.4, 0.64, 0.012, deep, SMOOTH, "Sign")
		rod(m, at(c, 0, -0.37, z2), 0.08, 0.012, "z", deep, SMOOTH, "Sign")
	elseif kind == 2 then
		trim(m, c, 0, 0.1, z, 0.96, 0.62, 0.012, light, SMOOTH, "Sign")
		trim(m, c, 0, 0.1, z2, 0.84, 0.5, 0.012, deep, SMOOTH, "Sign")
		trim(m, c, 0, -0.28, z, 1.26, 0.1, 0.012, light, SMOOTH, "Sign")
	else
		trim(m, c, 0, 0.1, z, 1.2, 0.7, 0.012, light, SMOOTH, "Sign")
		trim(m, c, 0, 0.1, z2, 1.08, 0.58, 0.012, deep, SMOOTH, "Sign")
		trim(m, c, 0, -0.31, z, 0.12, 0.14, 0.012, light, SMOOTH, "Sign")
		trim(m, c, 0, -0.4, z, 0.5, 0.06, 0.012, light, SMOOTH, "Sign")
	end
end

-- "categoryboard": a board hung over a table, `w` by `h`, `drop` under the ceiling: `cf` is its
-- middle, its faces -Z and +Z. A coloured panel in an aluminium frame on two wires (a plate on
-- the ceiling, a clamp on the frame), a pale band along its foot and the category's sign
-- (`kind`, as `pictogram`) on both faces. All of it a detail, as the old board was.
function ShopLooks.categoryBoard(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	drop: number,
	color: Color3,
	kind: number
): boolean
	if not Looks.prop("categoryboard") then
		return false
	end
	local m = piece("CategoryBoard", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, 0, w, h, 0.12, color, SMOOTH, "Board")
	for _, y in { -h / 2, h / 2 } do
		trim(m, cf, 0, y, 0, w + 0.12, 0.08, 0.2, ALU, M.Metal, "Frame")
	end
	for _, x in { -w / 2, w / 2 } do
		trim(m, cf, x, 0, 0, 0.08, h + 0.04, 0.2, ALU, M.Metal, "Frame")
		local wx = if x < 0 then x + 0.6 else x - 0.6
		rod(m, at(cf, wx, h / 2 + drop / 2, 0), 0.04, drop, "y", STEEL, M.Metal, "Wire")
		trim(m, cf, wx, h / 2 + drop - 0.03, 0, 0.3, 0.06, 0.3, ALU, M.Metal, "CeilingPlate")
		trim(m, cf, wx, h / 2 + 0.1, 0, 0.12, 0.16, 0.24, ALU, M.Metal, "Clamp")
	end
	for _, turn in { 0, math.pi } do
		local face = cf * CFrame.Angles(0, turn, 0)
		trim(m, face, 0, -(h / 2 - 0.2), -0.066, w - 0.3, 0.1, 0.012, pale(color, 0.6), SMOOTH, "Band")
		pictogram(m, at(face, 0, 0.1, -0.06), kind, pale(color, 0.85), dark(color, 0.4))
	end
	return true
end

-- "plinth": a display plinth, `h` high: round (`o.dia`) or a long one (`o.w` by `o.d`, its
-- front -Z). The body is the old plinth (which collides); on it a dark kick round its foot, a
-- brass band under its top edge, a felt inlay on the top (what stands on it stands where it
-- did), and on a long one a rounded nose along the front. Opts: color, metal, felt.
function ShopLooks.plinth(parent: Instance, cf: CFrame, h: number, o: { [string]: any }): boolean
	if not Looks.prop("plinth") then
		return false
	end
	local m = piece("Plinth", parent)
	local wood: Color3 = o.color
	local kick = dark(wood, 0.6)
	if o.dia then
		local dia: number = o.dia
		local body = rod(m, at(cf, 0, h / 2, 0), dia, h, "y", wood, M.Wood, "Plinth")
		body.CanCollide = true
		body.CanQuery = true
		body.CanTouch = true
		body.CastShadow = true
		m.PrimaryPart = body
		rod(m, at(cf, 0, 0.05, 0), dia + 0.02, 0.1, "y", kick, SMOOTH, "Kick")
		rod(m, at(cf, 0, h - 0.09, 0), dia + 0.03, 0.05, "y", o.metal, M.Metal, "Band")
		rod(m, at(cf, 0, h + 0.006, 0), dia - 0.5, 0.012, "y", o.felt, M.Fabric, "Felt")
	else
		local w: number, d: number = o.w, o.d
		m.PrimaryPart = solid(m, cf, 0, h / 2, 0, w, h, d, wood, M.Wood, "Plinth")
		trim(m, cf, 0, 0.05, -(d / 2 + 0.005), w, 0.1, 0.01, kick, SMOOTH, "Kick")
		trim(m, cf, 0, h - 0.11, -(d / 2 + 0.008), w, 0.05, 0.016, o.metal, M.Metal, "Band")
		rod(m, at(cf, 0, h - 0.04, -(d / 2 - 0.01)), 0.1, w, "x", dark(wood, 0.1), M.Wood, "Nose")
		trim(m, cf, 0, h + 0.006, 0, w - 0.5, 0.012, d - 0.5, o.felt, M.Fabric, "Felt")
	end
	return true
end

-- "steamer": a garment steamer, on the foot and under the pole the old one had (both collide,
-- where they did): the foot `foot` square and `fh` high on four casters, a water tank and its
-- cap on it, a dial and a lamp on its face (-Z), the pole in a sleeve with a collar, a hanger
-- bar across its top, the hose up from the foot to the head hung under the bar.
function ShopLooks.steamer(parent: Instance, cf: CFrame, foot: number, fh: number, pole: number, color: Color3): boolean
	if not Looks.prop("steamer") then
		return false
	end
	local m = piece("Steamer", parent)
	local grey = Color3.fromRGB(74, 76, 82)
	local top = fh + pole
	m.PrimaryPart = solid(m, cf, 0, fh / 2, 0, foot, fh, foot, pale(color, 0.45), SMOOTH, "Steamer")
	local p = rod(m, at(cf, 0, fh + pole / 2, 0), 0.12, pole, "y", color, M.Metal, "Pole")
	p.CanCollide = true
	p.CanQuery = true
	p.CanTouch = true
	p.CastShadow = true
	rod(m, at(cf, 0, fh + pole * 0.2, 0), 0.18, pole * 0.4, "y", grey, M.Metal, "Sleeve")
	rod(m, at(cf, 0, fh + pole * 0.4, 0), 0.24, 0.1, "y", INK, SMOOTH, "Collar")
	rod(m, at(cf, 0, top - 0.05, 0), 0.06, 0.9, "x", color, M.Metal, "HangerBar")
	for _, s in { -1, 1 } do
		for _, z in { -1, 1 } do
			rod(m, at(cf, s * (foot / 2 + 0.03), 0.08, z * (foot / 2 - 0.14)), 0.16, 0.07, "x", INK, SMOOTH, "Caster")
		end
	end
	local tank = trim(
		m,
		cf,
		0,
		fh + 0.2,
		foot * 0.16,
		foot * 0.6,
		0.4,
		foot * 0.4,
		Color3.fromRGB(170, 204, 224),
		M.Glass,
		"Tank"
	)
	tank.Transparency = 0.35
	rod(m, at(cf, 0, fh + 0.43, foot * 0.16), 0.16, 0.06, "y", grey, SMOOTH, "TankCap")
	rod(m, at(cf, -foot * 0.2, fh * 0.55, -(foot / 2 + 0.02)), 0.2, 0.05, "z", grey, SMOOTH, "Dial")
	rod(
		m,
		at(cf, foot * 0.22, fh * 0.55, -(foot / 2 + 0.015)),
		0.07,
		0.03,
		"z",
		Color3.fromRGB(226, 150, 60),
		SMOOTH,
		"Lamp"
	)
	-- the hose, and the head it ends in, hung under the bar
	local pts = {
		Vector3.new(foot * 0.25, fh, -foot * 0.2),
		Vector3.new(foot * 0.62, fh + pole * 0.3, -foot * 0.26),
		Vector3.new(foot * 0.6, fh + pole * 0.66, -foot * 0.2),
		Vector3.new(0.3, top - 0.72, -0.12),
	}
	for i = 1, #pts - 1 do
		pipe(m, cf, pts[i], pts[i + 1], 0.1, grey, M.Rubber, "Hose")
		if i > 1 then
			-- (a ball where it bends: two cylinders meet in a notch)
			Parts.deco(m, Vector3.new(0.1, 0.1, 0.1), CFrame.new(cf * pts[i]), grey, M.Rubber, {
				Name = "HoseJoint",
				Shape = Enum.PartType.Ball,
			})
		end
	end
	rod(m, at(cf, 0.3, top - 0.5, -0.12), 0.1, 0.44, "y", pale(color, 0.5), SMOOTH, "Head")
	trim(m, cf, 0.3, top - 0.22, -0.14, 0.34, 0.16, 0.12, pale(color, 0.5), SMOOTH, "Head")
	return true
end

-- "tissue": what a counter keeps for wrapping, on the patch the old block filled (`cf` its
-- middle on the top, 1.2 square, its front -Z): a pile of tissue sheets in two tones, three
-- folded carrier bags with a band and cord handles, a spool of ribbon. All of it a detail.
function ShopLooks.tissue(parent: Instance, cf: CFrame, paper: Color3, ribbon: Color3): boolean
	if not Looks.prop("tissue") then
		return false
	end
	local m = piece("TissueBox", parent)
	local r = Parts.own(cf)
	local blush = Color3.fromRGB(226, 204, 198)
	for i = 0, 4 do
		local c = at(cf, -0.3, 0.0175 + i * 0.035, -0.08) * CFrame.Angles(0, r:NextNumber(-0.07, 0.07), 0)
		local sheet = trim(m, c, 0, 0, 0, 0.52, 0.035, 0.8, if i % 2 == 0 then paper else blush, SMOOTH, "Tissue")
		if i == 0 then
			m.PrimaryPart = sheet
		end
	end
	local bag = Color3.fromRGB(46, 44, 46)
	for i = 0, 2 do
		local c = at(cf, 0.3 + i * 0.015, 0.025 + i * 0.05, -0.1 + i * 0.02)
			* CFrame.Angles(0, r:NextNumber(-0.05, 0.05), 0)
		trim(m, c, 0, 0, 0, 0.5, 0.05, 0.84, bag, SMOOTH, "CarrierBag")
		if i == 2 then
			trim(m, c, 0, 0.028, 0.1, 0.5, 0.006, 0.14, ribbon, SMOOTH, "BagBand")
			for _, x in { -0.1, 0.1 } do
				rod(m, at(c, x, 0.04, -0.3), 0.03, 0.22, "z", ribbon, SMOOTH, "BagCord")
			end
		end
	end
	rod(m, at(cf, 0, 0.13, 0.44), 0.26, 0.22, "y", ribbon, SMOOTH, "Ribbon")
	for _, y in { 0.01, 0.25 } do
		rod(m, at(cf, 0, y, 0.44), 0.34, 0.02, "y", paper, SMOOTH, "Spool")
	end
	return true
end

return ShopLooks
