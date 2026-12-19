-- ModuleScript → Server.Nights.Career.LabSite
-- Studio only: the research lab (Neighborhood/Lab) stood on open ground in the town that's
-- there, to look at, walk through and blow up before the town's plan has a plot for it. Nothing
-- here runs unless the debug hook calls it (Career/init's `lab`).
--
--   night career lab stand   find the open ground farthest from the roads and the other
--                            buildings, turn the lab's front to the nearest road, build it
--                            into the night's Landmarks folder (Career/Demolish's), add it to
--                            the map's Houses, and stand the tester at its gate. Says where,
--                            how many parts and lights, and how long the build took.
--                            Stand it at base camp, then `night career phase heist`: the heist
--                            starts with it in the town (its loot, guards and cameras, the
--                            map's footprint). Stood during a heist, its guards and cameras
--                            start at once but it holds no loot until the next start.
--   night career lab go [gate | lobby | stairs | lab | bay | vault | server | roof]
--                            stand the tester there (gate). With Lab.TALL the vault is the
--                            basement's, and there are more: basement | reactor | cold |
--                            quarantine | store | top | clean | chief | records | office |
--                            roofdoor | skylight | pad | ladder | head
--   night career lab clear   take it away: the model, its entry in Houses, and what stood on
--                            its ground put back (with Lab.TALL the basement's hole is filled
--                            with earth again, roughly: a new town's ground is whole)
--   night career lab         what's stood
--
-- A new town (after every heist) takes the Landmarks folder, and the lab with it: stand it again.

local Lab = require(script.Parent.Neighborhood.Lab)

local Site = {}

local stood: { house: any, cf: CFrame, moved: { { part: Instance, parent: Instance? } } }? = nil

-- (local to the lab's plot frame: where `go` stands the tester)
local PLACES: { [string]: Vector3 } = {
	gate = Vector3.new(0, 3.5, -42),
	lobby = Vector3.new(0, 4.5, -3),
	stairs = Vector3.new(-7, 4.5, 15),
	lab = Vector3.new(-14, 17.5, 8),
	bay = Vector3.new(16, 17.5, 6),
	vault = Vector3.new(-21, 17.5, 22),
	server = Vector3.new(-21, 4.5, 21),
	roof = Vector3.new(6, 31, 14),
}
-- (Lab.TALL: the three-storey lab over its basement. The roof is 39.8 up, the basement 12 down.)
local TALL_PLACES: { [string]: Vector3 } = {
	gate = PLACES.gate,
	lobby = PLACES.lobby,
	stairs = PLACES.stairs,
	lab = PLACES.lab,
	bay = PLACES.bay,
	server = PLACES.server,
	store = Vector3.new(-21, 17.5, 22),
	basement = Vector3.new(-7, -8.5, 15),
	vault = Vector3.new(-18, -8.5, 8),
	reactor = Vector3.new(3, -8.5, 7),
	cold = Vector3.new(-21, -8.5, 22),
	quarantine = Vector3.new(20, -8.5, 23),
	top = Vector3.new(-7, 30.5, 15),
	clean = Vector3.new(-14, 30.5, 9.5),
	chief = Vector3.new(21, 30.5, 8),
	records = Vector3.new(-21, 30.5, 21.5),
	office = Vector3.new(20, 30.5, 21.5),
	head = Vector3.new(-1, 43.3, 19.4),
	roofdoor = Vector3.new(-1, 43.3, 13),
	roof = Vector3.new(3, 43.3, -3),
	skylight = Vector3.new(-14, 44.2, 4),
	pad = Vector3.new(18, 43.3, 8),
	ladder = Vector3.new(-26, 3.5, 42),
}

local function alive(): boolean
	return stood ~= nil and stood.house.model ~= nil and stood.house.model.Parent ~= nil
end

local function count(model: Instance): (number, number)
	local parts, lights = 0, 0
	for _, x in model:GetDescendants() do
		if x:IsA("BasePart") then
			parts += 1
		elseif x:IsA("Light") then
			lights += 1
		end
	end
	return parts, lights
end

-- The open ground: over the play area on a 40-stud grid, the spot farthest from every road and
-- every building's leash (at least the plot's own reach from both), whose ground lies level.
local function ground(out: any): (CFrame?, string?)
	local b = out.Bounds
	if typeof(b) ~= "table" or typeof(out.RoadDist) ~= "function" or typeof(out.Ground) ~= "number" then
		return nil, "no town to stand it in"
	end
	local G = out.Ground
	local reach = math.sqrt((Lab.SIZE.X / 2) ^ 2 + (Lab.SIZE.Y / 2) ^ 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local function level(p: Vector3): boolean
		for _, o in
			{
				Vector3.zero,
				Vector3.new(55, 0, 45),
				Vector3.new(-55, 0, 45),
				Vector3.new(55, 0, -45),
				Vector3.new(-55, 0, -45),
			}
		do
			local hit = workspace:Raycast(p + o + Vector3.new(0, 80, 0), Vector3.new(0, -200, 0), params)
			if hit and math.abs(hit.Position.Y - G) > 1.2 then
				return false
			end
		end
		return true
	end
	local best: Vector3? = nil
	local bestScore = -math.huge
	for x = b.min.X + reach + 20, b.max.X - reach - 20, 40 do
		for z = b.min.Z + reach + 20, b.max.Z - reach - 20, 40 do
			local p = Vector3.new(x, G, z)
			local road = out.RoadDist(p)
			local clear = road - reach - 8
			for _, h in out.Houses or {} do
				local l = h.leash
				if typeof(l) == "table" and typeof(l.center) == "Vector3" then
					local dx, dz = l.center.X - x, l.center.Z - z
					clear = math.min(clear, math.sqrt(dx * dx + dz * dz) - (tonumber(l.radius) or 40) - reach)
				end
			end
			-- (clear of everything first; then the nearer a road the better: somewhere to drive to)
			local score = if clear >= 0 then 1000 - road else clear
			if score > bestScore and level(p) then
				best, bestScore = p, score
			end
		end
	end
	if not best then
		return nil, "no level ground found"
	end
	-- (its front to the nearest road: the way the road's distance falls fastest)
	local dir, least = Vector3.new(0, 0, -1), math.huge
	for _, v in { Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0) } do
		local dist = out.RoadDist(best + v * 60)
		if dist < least then
			dir, least = v, dist
		end
	end
	return CFrame.lookAt(best, best + dir), if bestScore < 0 then "the ground is tight: it overlaps something" else nil
end

-- What stands on the plot that isn't ground (the woods' trees, brush, a rock): out of the way,
-- and kept to put back.
local function clearPlot(root: Instance, cf: CFrame): { { part: Instance, parent: Instance? } }
	local moved = {}
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { root }
	params.MaxParts = 5000
	local size = Vector3.new(Lab.SIZE.X + 4, 120, Lab.SIZE.Y + 4)
	local seen: { [Instance]: boolean } = {}
	for _, p in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 58, 0), size, params) do
		if p.Size.X > 150 or p.Size.Z > 150 then
			continue -- (the ground's own slabs)
		end
		-- (a tree is a Model of its parts, or loose parts in a folder: take the Model whole)
		local top: Instance = p
		local m = p:FindFirstAncestorWhichIsA("Model")
		if m and m ~= root and m:IsDescendantOf(root) and m:GetExtentsSize().Magnitude < 90 then
			top = m
		end
		if not seen[top] then
			seen[top] = true
			table.insert(moved, { part = top, parent = top.Parent })
		end
	end
	for _, rec in moved do
		rec.part.Parent = nil
	end
	return moved
end

local function place(player: Player, where: string): string
	if not alive() or not stood then
		return "no lab stood: night career lab stand"
	end
	local places = if Lab.TALL then TALL_PLACES else PLACES
	local at = places[where] or places.gate
	local c = player.Character
	if not c then
		return "no character"
	end
	c:PivotTo(stood.cf * CFrame.new(at) * CFrame.Angles(0, math.pi, 0))
	return string.format("at the lab's %s", if places[where] then where else "gate")
end

local function clear(out: any): string
	if not stood then
		return "no lab stood"
	end
	local rec = stood
	stood = nil
	local i = table.find(out.Houses or {}, rec.house)
	if i then
		table.remove(out.Houses, i)
	end
	if rec.house.model and rec.house.model.Parent then
		rec.house.model:Destroy()
	end
	if Lab.TALL then
		-- (the basement's hole, Kit.pit's: 4.4 wider than the 64.8 x 44.8 building each way, under
		-- the building's middle 14 back from the frame's. Earth again in the town's own layers,
		-- Neighborhood/init's: nothing over the ground, earth under it, grass on top. A filled
		-- block's surface lies 2 over its top, so the layers end 2 under the frame.)
		pcall(function()
			local T = workspace.Terrain
			local at = rec.cf * CFrame.new(0, 0, 14)
			local w, d = 73.6, 53.6
			T:FillBlock(at * CFrame.new(0, 6, 0), Vector3.new(w, 16, d), Enum.Material.Air)
			T:FillBlock(at * CFrame.new(0, -13, 0), Vector3.new(w, 14, d), Enum.Material.Ground)
			T:FillBlock(at * CFrame.new(0, -4, 0), Vector3.new(w, 4, d), Enum.Material.Grass)
		end)
	end
	local back = 0
	for _, mv in rec.moved do
		if mv.parent and mv.parent.Parent then
			mv.part.Parent = mv.parent
			back += 1
		else
			mv.part:Destroy()
		end
	end
	return string.format("lab cleared (%d things put back on its ground)", back)
end

-- env: { root, out, mods, phase } (Career/init's).
function Site.run(player: Player, arg: any, env: { [string]: any }): any
	local words = string.split(string.lower(tostring(arg or "")), " ")
	local sub = words[1]
	local out, root = env.out, env.root
	if sub == "clear" then
		return clear(out)
	elseif sub == "go" then
		return place(player, words[2] or "gate")
	elseif sub ~= "stand" then
		if not alive() or not stood then
			return "no lab stood (night career lab stand | go <where> | clear)"
		end
		local parts, lights = count(stood.house.model)
		local p = stood.cf.Position
		return string.format("lab at (%d, %d, %d): %d parts, %d lights", p.X, p.Y, p.Z, parts, lights)
	end
	if not Lab.ON then
		return "Lab.ON is false: no lab"
	end
	if typeof(root) ~= "Instance" then
		return "no night running"
	end
	if stood then
		clear(out)
	end
	local cf, note = ground(out)
	if not cf then
		return note
	end
	local folder = root:FindFirstChild("Landmarks")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Landmarks"
		folder.Parent = root
	end
	local moved = clearPlot(root, cf)
	local t0 = os.clock()
	local ok, house = pcall(Lab.build, folder, { cf = cf, size = Lab.SIZE })
	local took = os.clock() - t0
	if not ok or typeof(house) ~= "table" then
		for _, mv in moved do
			mv.part.Parent = mv.parent
		end
		local half = folder:FindFirstChild("Landmark_Lab")
		if half then
			half:Destroy()
		end
		return "the lab failed to build: " .. tostring(house)
	end
	out.Houses = out.Houses or {}
	table.insert(out.Houses, house)
	-- (the building's own frame: its plot's, moved back as Lab.build does. `go` is in it.)
	stood = { house = house, cf = cf * CFrame.new(0, 0, Lab.SIZE.Y / 2 - 50), moved = moved }
	local live = {}
	local mods = env.mods or {}
	for _, name in { "Demolish", "TownMap" } do
		local m = mods[name]
		if m and typeof(m.rebuild) == "function" then
			local okR = pcall(m.rebuild, out)
			table.insert(live, name .. (if okR then "" else " (failed)"))
		end
	end
	if env.phase == "Heist" then
		for _, name in { "Guards", "Cameras" } do
			local m = mods[name]
			if m and typeof(m.start) == "function" then
				local okS = pcall(m.start, out)
				table.insert(live, name .. (if okS then "" else " (failed)"))
			end
		end
	end
	local parts, lights = count(house.model)
	local p = cf.Position
	place(player, "gate")
	return string.format(
		"lab stood at (%d, %d, %d): %d parts, %d lights, built in %.0f ms; %d things moved off its ground; told: %s%s%s",
		p.X,
		p.Y,
		p.Z,
		parts,
		lights,
		took * 1000,
		#moved,
		table.concat(live, ", "),
		if env.phase == "Heist"
			then "; no loot in it until the next heist starts"
			else "; now: night career phase heist",
		if note then "; " .. note else ""
	)
end

return Site
