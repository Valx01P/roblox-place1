-- ModuleScript → Server.Nights.Night3.Caches
-- Rounds lying out on Blackwick Isle (Night 1 has its camps): the Choir's offerings. What they took
-- off the visitors they read out to it is laid out on a cloth at their holy places, with candle
-- stubs: a rucksack, a jacket, boots, a camera (read the rucksack: whose it was). Every heap is
-- there every round; each round a box of rounds (Game.Gun.ammoBox, Config.AmmoBox) lies among the
-- things at OFFERING_ROUNDS (2–3) of them, picked at random. Somebody came armed.
--   the wayside shrine, the bell stones, the crossroads, the village (on the island, fitted
--   clear of the paths, the hides and the blackthorn: Hides.tryFit)
--   the sanctum, beside the idol (in the temple)
-- Debug: GigglesDebug "night" "rounds" (where they are this round) · "rounds deal" (deal again).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(ReplicatedStorage.Shared.Nights.Night3)
local Kit = require(script.Parent.Kit)
local Hides = require(script.Parent.Hides)

local Caches = {}

local TF = Data.Layout.TF
local O = Data.Layout.Origin
local OFFERING_ROUNDS = { 2, 3 } -- boxes a round (of the heaps there are)

local C = {
	Cloth = Color3.fromRGB(58, 20, 22), -- (a robe, spread out)
	Sack = Color3.fromRGB(52, 66, 58),
	SackDark = Color3.fromRGB(36, 46, 40),
	Jacket = Color3.fromRGB(48, 54, 72),
	Boot = Color3.fromRGB(78, 60, 44),
	Camera = Color3.fromRGB(28, 28, 30),
	Strap = Color3.fromRGB(30, 30, 28),
}

-- Whose things they were (read the rucksack). No names: they're the Choir's now.
local TEXTS = {
	"A rucksack, soaked through. A ferry ticket for the last boat of summer, and a phone with no signal.",
	"Someone's things, folded neatly and laid out with candles. A camera: the last picture is the Choir, smiling and waving.",
	'Walking boots and a raincoat. A map of the island with the temple circled twice: "MUST SEE".',
	"A holdall with the zip torn open. Sunglasses, sun cream, a paperback swollen with rain.",
	"A fisherman's oilskin and a tackle box, all the hooks taken out. The boots are still laced.",
}

type Heap = { place: string, box: CFrame, model: Model }

local Game
local heaps: { Heap } = {}
local boxes: { Model } = {}
local folder: Folder? = nil

-- Building -------------------------------------------------------------------------------------------

local function heap(parent: Instance, out: { [string]: any }, floor: CFrame, place: string, text: string): Heap
	local m = Instance.new("Model")
	m.Name = "Offering"
	m:SetAttribute("Place", place)
	-- A robe spread out on the ground, and the things laid on it.
	Kit.deco(m, Vector3.new(3.4, 0.06, 2.6), floor * CFrame.new(0, 0.03, 0), C.Cloth, Enum.Material.Fabric)
	local sack = Kit.part(
		m,
		Vector3.new(1.25, 1.5, 0.75),
		floor * CFrame.new(-0.7, 0.8, 0.5) * CFrame.Angles(math.rad(-8), math.rad(14), 0),
		C.Sack,
		Enum.Material.Fabric,
		{ CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	)
	sack.Name = "Rucksack"
	Kit.deco(
		m,
		Vector3.new(1.05, 0.5, 0.25),
		sack.CFrame * CFrame.new(0, -0.25, -0.48),
		C.SackDark,
		Enum.Material.Fabric
	)
	Kit.deco(m, Vector3.new(1.3, 0.35, 0.8), sack.CFrame * CFrame.new(0, 0.85, 0.02), C.SackDark, Enum.Material.Fabric)
	for _, x in { -0.35, 0.35 } do
		Kit.deco(m, Vector3.new(0.12, 1.3, 0.08), sack.CFrame * CFrame.new(x, 0, 0.42), C.Strap, Enum.Material.Fabric)
	end
	-- A jacket, folded; a camera on it.
	local jacket = Kit.deco(
		m,
		Vector3.new(1.5, 0.22, 1.1),
		floor * CFrame.new(0.75, 0.17, 0.45) * CFrame.Angles(0, math.rad(-10), 0),
		C.Jacket,
		Enum.Material.Fabric
	)
	Kit.deco(
		m,
		Vector3.new(0.55, 0.36, 0.3),
		jacket.CFrame * CFrame.new(0.2, 0.29, 0),
		C.Camera,
		Enum.Material.SmoothPlastic
	)
	Kit.deco(m, Vector3.new(0.2, 0.2, 0.2), jacket.CFrame * CFrame.new(0.2, 0.29, -0.22), C.Camera, Enum.Material.Glass)
	-- Boots, side by side.
	for i, x in { 1.05, 1.42 } do
		Kit.deco(
			m,
			Vector3.new(0.36, 0.42, 0.95),
			floor * CFrame.new(x, 0.24, -0.6) * CFrame.Angles(0, math.rad(6 * i), 0),
			C.Boot,
			Enum.Material.Leather
		)
	end
	-- Candle stubs, long out.
	for _, at in { Vector3.new(-1.45, 0.06, -0.95), Vector3.new(-1.3, 0.06, -1.15), Vector3.new(0.2, 0.06, 1.15) } do
		Kit.candle(m, floor * CFrame.new(at), 0.3 + math.random() * 0.35, false)
	end
	m.PrimaryPart = sack
	m.Parent = parent
	Kit.readable(out, sack, "Belongings", text)
	-- The box goes in front, on the cloth (base centre).
	return {
		place = place,
		box = floor * CFrame.new(-0.35, 0.06, -0.75) * CFrame.Angles(0, math.rad(-18), 0),
		model = m,
	}
end

local function nearThorns(p: Vector3, thorns: { Vector3 }): boolean
	for _, t in thorns do
		if Vector3.new(t.X - p.X, 0, t.Z - p.Z).Magnitude < 10 then
			return true
		end
	end
	return false
end

-- The island's heaps: fitted near each landmark (clear ground, off the path, a way to it).
local function islandFloors(thorns: { Vector3 }): { { floor: CFrame, place: string } }
	local env = Hides.env()
	if not env then
		return {}
	end
	local S, IC = env.SPOT, env.IC
	local function toward(from: Vector2, to: Vector2, d: number): Vector2
		return from + (to - from).Unit * d
	end
	local wants = {
		{ place = "the wayside shrine", at = S.Shrine + Vector2.new(4, 10), r = 7, face = S.Shrine },
		{ place = "the bell stones", at = toward(S.Bell, IC, 14), r = 8, face = S.Bell },
		{ place = "the crossroads", at = S.Cross + Vector2.new(11, 10), r = 7, face = S.Cross },
		{ place = "the village", at = toward(S.Village, IC, 9), r = 9, face = S.Village },
	}
	local out = {}
	for i, w in wants do
		for k = 0, 3 do
			local floor = Hides.tryFit(
				{ kind = "chest", area = "Offering", at = w.at, r = w.r + k * 3, face = w.face },
				7300 + i * 31 + k * 7
			)
			if floor and not nearThorns(floor.Position, thorns) then
				-- (Hides' floor looks along the way out, toward the landmark: the box lies on that side.)
				table.insert(out, { floor = floor, place = w.place })
				table.insert(env.keep, { p = floor.Position, r = 5 })
				break
			end
		end
	end
	return out
end

-- The sanctum: on the dais beside the idol (whichever side is clear).
local function templeFloor(): CFrame?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {}
	local overlap = OverlapParams.new()
	overlap.RespectCanCollide = true
	for _, at in { Kit.W(10, TF + 6, 143), Kit.W(-10, TF + 6, 143), Kit.W(10, TF + 6, 137.5) } do
		local hit = workspace:Raycast(at, Vector3.new(0, -8, 0), params)
		if hit then
			local g = hit.Position
			local parts = workspace:GetPartBoundsInBox(
				CFrame.new(g + Vector3.new(0, 1.3, 0)),
				Vector3.new(3.4, 2.2, 2.6),
				overlap
			)
			if #parts == 0 then
				local face = Kit.W(0, g.Y - O.Y, 121) -- (its front toward the hall)
				return CFrame.lookAt(g, Vector3.new(face.X, g.Y, face.Z))
			end
		end
	end
	return nil
end

-- Dealing -------------------------------------------------------------------------------------------

local function clearBoxes()
	for _, b in boxes do
		b:Destroy()
	end
	table.clear(boxes)
end

local function deal(): number
	clearBoxes()
	if not Game or not Game.Gun or not folder or #heaps == 0 then
		return 0
	end
	local roll = Random.new()
	local want = math.min(#heaps, roll:NextInteger(OFFERING_ROUNDS[1], OFFERING_ROUNDS[2]))
	local order = {}
	for i = 1, #heaps do
		table.insert(order, roll:NextInteger(1, #order + 1), i)
	end
	for n = 1, want do
		local h = heaps[order[n]]
		local box: Model
		box = Game.Gun.ammoBox(h.box, Config.AmmoBox or 6, folder, function()
			local i = table.find(boxes, box)
			if i then
				table.remove(boxes, i)
			end
		end)
		box:SetAttribute("Place", h.place)
		table.insert(boxes, box)
	end
	return want
end

-- API ----------------------------------------------------------------------------------------------

-- Once, from Night.build: after Island, Temple and Hazards (it fits round their things), before
-- Objectives.init (Loot wires the Read prompts on out.Notes).
-- This round's offering boxes still lying out, as Gun.where lists its own.
function Caches.where(): { any }
	local list = {}
	for _, b in boxes do
		if b.Parent then
			local at = b:GetPivot().Position
			table.insert(
				list,
				{ label = "Offering: " .. tostring(b:GetAttribute("Place")), position = at, taken = false }
			)
		end
	end
	return list
end

function Caches.build(game_, root: Instance, out: { [string]: any })
	Game = game_
	if Game.Gun and Game.Gun.addWhere then
		Game.Gun.addWhere("Night3", Caches.where)
	end
	local f = Instance.new("Folder")
	f.Name = "Offerings"
	f.Parent = root
	local rounds = Instance.new("Folder")
	rounds.Name = "OfferingRounds"
	rounds.Parent = f
	folder = rounds
	local thorns = {}
	for _, d in root:GetDescendants() do
		if d:IsA("Model") and d.Name == "Blackthorn" then
			table.insert(thorns, d:GetPivot().Position)
		end
	end
	local texts = table.clone(TEXTS)
	local function nextText(): string
		return table.remove(texts, 1) or TEXTS[1]
	end
	for _, spot in islandFloors(thorns) do
		table.insert(heaps, heap(f, out, spot.floor, spot.place, nextText()))
	end
	local sanctum = templeFloor()
	if sanctum then
		table.insert(heaps, heap(f, out, sanctum, "the sanctum", nextText()))
	else
		warn("[Night3] offerings: no room in the sanctum")
	end
	print(string.format("[Night3] %d offerings", #heaps))
end

-- New round: the boxes dealt out again.
function Caches.reset()
	deal()
end

function Caches.stop()
	clearBoxes()
end

-- Debug: where they lie this round ("deal": deal them again first).
function Caches.debug(_player: Player, arg: any): string
	if tostring(arg or "") == "deal" then
		deal()
	end
	local places = {}
	for _, b in boxes do
		if b.Parent then
			table.insert(places, tostring(b:GetAttribute("Place")))
		end
	end
	local all = {}
	for _, h in heaps do
		table.insert(all, h.place)
	end
	return string.format(
		"%d box(es) of rounds: %s · heaps at %s",
		#places,
		if #places > 0 then table.concat(places, ", ") else "none (all taken?)",
		table.concat(all, ", ")
	)
end

return Caches
