-- ModuleScript → Server.Nights.Career.CasinoStand
-- Studio only: the casino (Neighborhood/Casino) stood on open ground in the town that is up, to
-- walk round, photograph and blow up before the town's plan gives it a plot of its own.
--
--   night career casino stand   at base only: finds open ground clear of the roads, the houses
--                               and the truck, levels it, builds the casino there, adds it to the
--                               town's houses and has every part take the town again (as after a
--                               new town: people, loot, guards, cameras, the map). Says where it
--                               is, its parts, its lights and how long it took to build.
--   (A town that has its own, Layout.CASINO, needs no `stand`: `go` goes to that one.)
--   night career casino go [front | floor | stairs | mezz | cage | vault | roof | back]
--   night career casino clear   takes it away (the ground stays levelled).
--
-- Nothing here runs unless the debug hook calls it.

local Casino = require(script.Parent.Neighborhood.Casino)

local Stand = {}

local GO: { [string]: Vector3 } = {
	front = Vector3.new(0, 4, -50),
	floor = Vector3.new(0, 5, -20),
	stairs = Vector3.new(7, 5, 25),
	mezz = Vector3.new(0, 19, -21),
	cage = Vector3.new(50, 5, 8),
	vault = Vector3.new(32.5, 5, 56),
	roof = Vector3.new(0, 32, -22),
	back = Vector3.new(-40, 4, 84),
}

local record: { [string]: any }? = nil

-- A place for a plot `size` across: the nearest to the middle of the map that is clear of every
-- road, every house's plot and the truck.
local function site(out: { [string]: any }, size: Vector2): Vector3?
	local bounds = out.Bounds
	if typeof(bounds) ~= "table" then
		return nil
	end
	local G = if typeof(out.Ground) == "number" then out.Ground else 0
	local lo, hi = bounds.min, bounds.max
	local mid = (lo + hi) / 2
	local reach = size.Magnitude / 2
	local road = out.RoadDist
	local half = (tonumber(out.RoadHalf) or 11) + 8
	local best: Vector3? = nil
	local bestD = math.huge
	local x = lo.X + size.X / 2 + 10
	while x <= hi.X - size.X / 2 - 10 do
		local z = lo.Z + size.Y / 2 + 10
		while z <= hi.Z - size.Y / 2 - 10 do
			local c = Vector3.new(x, G, z)
			local ok = true
			for _, house in out.Houses or {} do
				local plot = house.plot
				local at = if typeof(plot) == "table" and typeof(plot.cf) == "CFrame"
					then plot.cf.Position
					elseif typeof(house.frame) == "CFrame" then house.frame.Position
					else nil
				local r = if typeof(plot) == "table" and typeof(plot.size) == "Vector2"
					then plot.size.Magnitude / 2
					else 40
				if at and ((at - c) * Vector3.new(1, 0, 1)).Magnitude < reach + r + 6 then
					ok = false
					break
				end
			end
			if ok and typeof(out.TruckSpot) == "CFrame" then
				ok = ((out.TruckSpot.Position - c) * Vector3.new(1, 0, 1)).Magnitude > reach + 60
			end
			if ok and typeof(road) == "function" then
				for i = -4, 4 do
					for j = -4, 4 do
						local p = c + Vector3.new(i * size.X / 8, 0, j * size.Y / 8)
						local good, d = pcall(road, p)
						if good and typeof(d) == "number" and d < half then
							ok = false
							break
						end
					end
					if not ok then
						break
					end
				end
			end
			if ok then
				local d = (c - mid).Magnitude
				if d < bestD then
					best, bestD = c, d
				end
			end
			z += 20
		end
		x += 20
	end
	return best
end

-- Level the plot, and take away what stood on it (a tree, a rock, a bush: anything of the
-- town's under 60 studs across that isn't a building).
local function level(root: Instance, at: Vector3, size: Vector2)
	local T = workspace.Terrain
	local w, d = size.X + 8, size.Y + 8
	T:FillBlock(CFrame.new(at + Vector3.new(0, 40, 0)), Vector3.new(w, 80, d), Enum.Material.Air)
	T:FillBlock(CFrame.new(at - Vector3.new(0, 12, 0)), Vector3.new(w, 24, d), Enum.Material.Grass)
	local landmarks = root:FindFirstChild("Landmarks")
	local gone: { [Instance]: boolean } = {}
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and not (landmarks and p:IsDescendantOf(landmarks)) then
			local l = p.Position - at
			-- (a tree's parts lie loose in the town's folders: every part of one, by a margin)
			if math.abs(l.X) < size.X / 2 + 14 and math.abs(l.Z) < size.Y / 2 + 14 and l.Y > -6 and l.Y < 120 then
				local top: Instance = p
				while top.Parent and top.Parent:IsA("Model") do
					top = top.Parent
				end
				local across = if top:IsA("Model")
					then (select(2, top:GetBoundingBox()) :: Vector3).Magnitude
					else (top :: BasePart).Size.Magnitude
				if across < 60 then
					gone[top] = true
				end
			end
		end
	end
	local n = 0
	for inst in gone do
		inst:Destroy()
		n += 1
	end
	return n
end

local function counts(m: Instance): (number, number)
	local parts, lights = 0, 0
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") then
			parts += 1
		elseif x:IsA("Light") then
			lights += 1
		end
	end
	return parts, lights
end

-- env: { root, out, phase = () -> string, refresh = () -> () (every part takes the town again) }.
function Stand.run(player: Player, what: any, arg: any, env: { [string]: any }): any
	local w = string.lower(tostring(what or "stand"))
	if arg == nil then
		local first, rest = string.match(w, "^(%S+)%s+(.+)$")
		if first then
			w, arg = first, rest
		end
	end
	local root, out = env.root, env.out
	if w == "clear" then
		local rec = record
		if not rec then
			return "no casino stood"
		end
		record = nil
		local i = table.find(out.Houses or {}, rec)
		if i then
			table.remove(out.Houses, i)
		end
		if typeof(rec.model) == "Instance" then
			rec.model:Destroy()
		end
		env.refresh()
		return "cleared"
	elseif w == "go" then
		local rec = record
		for _, house in out.Houses or {} do
			if not rec and house.kind == "Casino" then
				rec = house -- (the town's own: Layout.CASINO)
			end
		end
		local c = player.Character
		if not rec or not c then
			return "no casino stood (night career casino stand)"
		end
		local where = string.lower(tostring(arg or "front"))
		local at = GO[where]
		if not at then
			return "go where? front, floor, stairs, mezz, cage, vault, roof, back"
		end
		c:PivotTo(rec.frame * CFrame.new(at) * CFrame.Angles(0, if where == "front" then math.pi else 0, 0))
		return "at the casino's " .. where
	elseif w ~= "stand" then
		return "casino stand | go [where] | clear"
	end
	if not Casino.ON then
		return "Casino.ON is off"
	elseif record then
		return "already stood (night career casino clear)"
	elseif
		(function()
			for _, house in out.Houses or {} do
				if house.kind == "Casino" then
					return true
				end
			end
			return false
		end)()
	then
		return "this town has its casino (night career casino go)"
	elseif not root or not root.Parent then
		return "the map isn't built"
	elseif tostring(env.phase()) ~= "Base" then
		return "only at base (night career phase base)"
	end
	local at = site(out, Casino.SIZE)
	if not at then
		return "no open ground for it in this town (try another: night career town <seed>)"
	end
	local removed = level(root, at, Casino.SIZE)
	local folder = root:FindFirstChild("Landmarks")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Landmarks"
		folder.Parent = root
	end
	local t0 = os.clock()
	local ok, rec = pcall(Casino.build, folder, { cf = CFrame.new(at), size = Casino.SIZE })
	local secs = os.clock() - t0
	if not ok or typeof(rec) ~= "table" then
		return "the build failed: " .. tostring(rec)
	end
	record = rec
	out.Houses = out.Houses or {}
	table.insert(out.Houses, rec)
	env.refresh()
	local parts, lights = counts(rec.model)
	local text = string.format(
		"casino at (%d, %d, %d): %d parts, %d lights, built in %.2fs; %d things cleared off its ground",
		at.X,
		at.Y,
		at.Z,
		parts,
		lights,
		secs,
		removed
	)
	print("[Career] " .. text)
	local c = player.Character
	if c then
		c:PivotTo(rec.frame * CFrame.new(GO.front) * CFrame.Angles(0, math.pi, 0))
	end
	return text
end

return Stand
