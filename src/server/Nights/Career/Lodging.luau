-- ModuleScript → Server.Nights.Career.Lodging
-- The Studio words of the three roadside buildings of 2026-12-18 (the owner: "another apartment
-- somewhere, and this is like a rich person hotal, three floors, and maybe another place which is
-- like a motel, two floors ... another gas station somewhere on the map, a bigger one"):
-- Neighborhood/Hotel, Neighborhood/Motel, Neighborhood/TruckStop. Nothing here plays: the
-- buildings are whole in their own modules, their people are Career/Residents', their loot
-- Career/LootPlaces', their pumps Career/Pumps'. A module that isn't there has no word.
--
--   night career hotel|motel|truckstop            what's there: where, its rooms, its people
--   night career <word> "go <where>"              stand at one of its `views` (no name: the list)
--   night career <word> count                     its parts and lights
--   night career <word> "stand [here]"            one built on bare ground near you, its front at
--                                                 you (here: 60 studs ahead whatever's there);
--                                                 on a job it gets its loot and its people
--   night career <word> clear                     the one `stand` built, gone again

local CollectionService = game:GetService("CollectionService")

local Lodging = {}

local WORDS = { hotel = "Hotel", motel = "Motel", truckstop = "TruckStop" }

local Game: any = nil
local ctx: any = nil
local stood: { [string]: any } = {} -- by word: the one `stand` built (its house record)
local stoodIn: { [string]: number } = {}

local function part(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			return res
		end
	end
	return nil
end

local function building(name: string): any?
	local hood = script.Parent:FindFirstChild("Neighborhood")
	local mod = hood and hood:FindFirstChild(name)
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			return res
		end
	end
	return nil
end

function Lodging.init(game_: any, _out: any?, ctx_: any?)
	Game = game_
	ctx = ctx_
end

-- (A new town: what was stood up for a test went with the old one.)
function Lodging.rebuild()
	stood = {}
end

local function countParts(m: Instance): (number, number)
	local n, lights = 0, 0
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") then
			n += 1
		elseif x:IsA("Light") then
			lights += 1
		end
	end
	return n, lights
end

local function theOne(word: string, kind: string): any?
	local mine = stood[word]
	if mine and mine.model and mine.model.Parent then
		return mine
	end
	stood[word] = nil
	local out = ctx and ctx.out
	for _, h in (out and out.Houses) or {} do
		if h.kind == kind and h.model and h.model.Parent then
			return h
		end
	end
	return nil
end

-- Is the box `size` (across, deep) about `cf` bare ground at `g`? (a grid of rays down)
local function bare(cf: CFrame, size: Vector2, g: number, skip: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = skip
	over.MaxParts = 60
	local box = Vector3.new(size.X + 8, 30, size.Y + 8)
	for _, x in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 17.5, 0), box, over) do
		if x.CanCollide and x.Transparency < 1 and not x:IsA("Terrain") then
			return false
		end
	end
	for ix = -4, 4 do
		for iz = -3, 3 do
			local p = cf * Vector3.new(ix / 4 * (size.X / 2 + 4), 80, iz / 3 * (size.Y / 2 + 4))
			local hit = workspace:Raycast(p, Vector3.new(0, -160, 0), params)
			if not hit or hit.Material == Enum.Material.Water or math.abs(hit.Position.Y - g) > 1.6 then
				return false
			end
		end
	end
	return true
end

local function standUp(player: Player, word: string, B: any, force: boolean): string
	local root = Game.Survivors.root(player)
	local out = ctx and ctx.out
	local world = ctx and ctx.root
	if not root or not out or not world then
		return "no body, or no town"
	end
	local marks = world:FindFirstChild("Landmarks")
	if not marks then
		return "no Landmarks folder in this town"
	end
	local g = if typeof(out.Ground) == "number" then out.Ground else root.Position.Y - 3
	local here = Vector3.new(root.Position.X, g, root.Position.Z)
	local size: Vector2 = B.SIZE
	local skip: { Instance } = { player.Character :: Model }
	local found: CFrame? = nil
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local a0 = math.atan2(look.Z, look.X)
	for _, far in if force then { 60 } else { 80, 110, 150, 200, 260, 330, 400 } do
		for i = 0, if force then 0 else 11 do
			local a = a0 + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * math.pi / 6
			local c = here + Vector3.new(math.cos(a), 0, math.sin(a)) * far
			local cf = CFrame.lookAt(c, here) -- (its front, the street side, at the tester)
			if force or bare(cf, size, g, skip) then
				found = cf
				break
			end
		end
		if found then
			break
		end
	end
	if not found then
		return string.format(
			'no bare ground for a %d × %d plot within 400 studs: `%s "stand here"` builds it 60 studs in front of you whatever\'s there',
			size.X,
			size.Y,
			word
		)
	end
	local t0 = os.clock()
	local house = B.build(marks, { cf = found, size = size })
	if not house then
		return "its build gave nothing"
	end
	stoodIn[word] = os.clock() - t0
	stood[word] = house
	table.insert(out.Houses, house)
	local items, people = 0, "no people (not on a job)"
	if ctx.phase and ctx.phase() == "Heist" then
		local Loot = part("Loot")
		local Residents = part("Residents")
		if Loot and Loot.fillHouse then
			items = Loot.fillHouse(house)
		end
		if Residents and Residents.addHouse then
			Residents.addHouse(house)
			people = "its people sent for"
		end
	end
	local Demolish = part("Demolish")
	if Demolish and Demolish.start then
		Demolish.start(out) -- (its list of what a blast can break, made again with this in it)
	end
	local n, lights = countParts(house.model)
	return string.format(
		"stood %.0f studs off at (%.0f, %.0f) in %.0f ms: %d parts, %d lights · %d things of loot · %s",
		(found.Position - here).Magnitude,
		found.Position.X,
		found.Position.Z,
		stoodIn[word] * 1000,
		n,
		lights,
		items,
		people
	)
end

local function clear(word: string, house: any): string
	if house ~= stood[word] then
		return "that one's the town's own, not `stand`'s"
	end
	local Residents = part("Residents")
	if Residents and Residents.dropHouse then
		Residents.dropHouse(house)
	end
	for _, m in CollectionService:GetTagged("CareerLoot") do
		if m:GetAttribute("House") == house.id and not m:GetAttribute("HeldBy") then
			m:Destroy()
		end
	end
	local out = ctx.out
	local i = table.find(out.Houses, house)
	if i then
		table.remove(out.Houses, i)
	end
	house.model:Destroy()
	stood[word] = nil
	local Demolish = part("Demolish")
	if Demolish and Demolish.start then
		Demolish.start(out)
	end
	return "cleared"
end

-- What's there: where it is, its rooms and spots, its people by name, its tills and pumps.
local function status(house: any): string
	local m: Model = house.model
	local at = m:GetPivot().Position
	local rooms, spots, beds = 0, 0, 0
	for _, r in house.rooms or {} do
		rooms += 1
		spots += #(r.loot or {})
		beds += #(r.people or {})
	end
	local people: { [string]: number } = {}
	local Residents = part("Residents")
	if Residents and Residents.peopleOf then
		for _, r in Residents.peopleOf(house) do
			local name = string.format("%s (%s, unit %s)", r.model.Name, tostring(r.state), tostring(r.unit))
			people[name] = (people[name] or 0) + 1
		end
	end
	local who = {}
	for name, n in people do
		table.insert(who, string.format("%d × %s", n, name))
	end
	table.sort(who)
	local loot, tills = 0, 0
	for _, x in CollectionService:GetTagged("CareerLoot") do
		if x:GetAttribute("House") == house.id then
			loot += 1
			if x:GetAttribute("LootId") == "Till" then
				tills += 1
			end
		end
	end
	local pumps = 0
	for _, x in CollectionService:GetTagged("CareerPump") do
		if x:IsDescendantOf(m) then
			pumps += 1
		end
	end
	local n, lights = countParts(m)
	return string.format(
		"%s (%s, tier %s) at (%.0f, %.0f): %d parts, %d lights · %d rooms, %d loot spots, %d places to be · loot out %d (tills %d) · pumps %d · guard loops %d · cameras %d · people: %s",
		tostring(house.name),
		tostring(house.kind),
		tostring(house.tier),
		at.X,
		at.Z,
		n,
		lights,
		rooms,
		spots,
		beds,
		loot,
		tills,
		pumps,
		#(house.guardRoutes or {}),
		#(house.cameras or {}),
		if #who > 0 then table.concat(who, ", ") else "nobody"
	)
end

function Lodging.debug(d: { [string]: any })
	for word, name in WORDS do
		local B = building(name)
		if not B then
			continue
		end
		d[word] = function(player: Player, arg: any): string
			if B.ON == false then
				return name .. ".ON is off"
			end
			local what, more = string.match(string.lower(tostring(arg or "")), "^(%S*)%s*(%S*)")
			if what == "stand" then
				if theOne(word, B.KIND) then
					return string.format('there\'s one already (`%s "go front"`, `%s clear`)', word, word)
				end
				return standUp(player, word, B, more == "here")
			end
			local house = theOne(word, B.KIND)
			if not house then
				return string.format("none in this town (`%s stand`)", word)
			end
			if what == "clear" then
				return clear(word, house)
			elseif what == "go" then
				local cf = house.views and house.views[more]
				local root = Game.Survivors.root(player)
				if not cf or not root then
					local names = {}
					for k in house.views or {} do
						table.insert(names, k)
					end
					table.sort(names)
					return "go where? " .. table.concat(names, " | ")
				end
				root.AssemblyLinearVelocity = Vector3.zero
				root.CFrame = cf
				return "at " .. more
			elseif what == "count" then
				local n, lights = countParts(house.model)
				local line = string.format("%s: %d parts, %d lights", tostring(house.name), n, lights)
				if stoodIn[word] and house == stood[word] then
					line ..= string.format(" (built in %.0f ms)", stoodIn[word] * 1000)
				end
				return line
			end
			return status(house)
		end
	end
end

return Lodging
