-- ModuleScript → ServerScriptService.Server.Audit
-- Studio-only build checks (GigglesDebug "floating"). Finds things hanging in mid-air: groups of
-- touching parts that reach neither Terrain (incl. water) nor anything else that does.
--
--   Audit.floating(root, maxReport?) -> { { name, position, parts } }, checkedCount
--
-- Parts or models with the attribute Floating = true are meant to float (fog cards, light
-- holders, a hanging corpse's rope anchor...) and are skipped, as are fully transparent parts.

local Audit = {}

local MARGIN = 0.2 -- studs of slack around each part: gaps bigger than this read as "floating"

local function intended(part: BasePart): boolean
	local node: Instance? = part
	while node and node ~= workspace do
		if node:GetAttribute("Floating") then
			return true
		end
		node = node.Parent
	end
	return false
end

local function touchesTerrain(part: BasePart, params: RaycastParams): boolean
	-- Straight down from the top face to just under the bottom face: hits a terrain surface the
	-- part rests on or is sunk into.
	-- Use the world-space vertical extent (a trunk is a cylinder lying along its local X), and
	-- start the probe a few studs higher: a ray that begins inside terrain never hits it, so a
	-- part sunk just under the surface would otherwise read as floating.
	local cf = part.CFrame
	local s = part.Size / 2
	local half = math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z
	local up = Vector3.yAxis
	local lift = 6
	for _, off in { Vector3.zero, Vector3.new(part.Size.X * 0.4, 0, 0), Vector3.new(0, 0, part.Size.Z * 0.4) } do
		local at = cf:PointToWorldSpace(off)
		local origin = Vector3.new(at.X, cf.Position.Y + half + lift, at.Z)
		local hit = workspace:Raycast(origin, -up * (half * 2 + lift + 0.6), params)
		if hit then
			return true
		end
	end
	-- Fully buried (the ray started inside terrain): the 4-stud voxel around the centre is solid.
	local p = part.Position
	local lo = Vector3.new(math.floor(p.X / 4) * 4, math.floor(p.Y / 4) * 4, math.floor(p.Z / 4) * 4)
	local ok, mats, occ = pcall(function()
		return workspace.Terrain:ReadVoxels(Region3.new(lo, lo + Vector3.new(4, 4, 4)), 4)
	end)
	if ok and mats and occ then
		local m = mats[1][1][1]
		if m ~= Enum.Material.Air and (m == Enum.Material.Water or occ[1][1][1] >= 0.95) then
			return true
		end
	end
	return false
end

function Audit.floating(root: Instance, maxReport: number?)
	local parts: { BasePart } = {}
	local index: { [BasePart]: number } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.98 and not intended(d) then
			table.insert(parts, d)
			index[d] = #parts
		end
	end
	-- Union-find over "touching" (bounding boxes within MARGIN).
	local parent = table.create(#parts, 0)
	for i = 1, #parts do
		parent[i] = i
	end
	local function find(i: number): number
		while parent[i] ~= i do
			parent[i] = parent[parent[i]]
			i = parent[i]
		end
		return i
	end
	local grounded: { [number]: boolean } = {}
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	local terrainOnly = RaycastParams.new()
	terrainOnly.FilterType = Enum.RaycastFilterType.Include
	terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
	terrainOnly.IgnoreWater = false
	-- Spatial queries skip CanQuery = false parts, and decoration is usually non-queryable, so
	-- make the audited parts queryable while we look (restored below).
	local unqueryable: { BasePart } = {}
	for _, part in parts do
		if not part.CanQuery then
			part.CanQuery = true
			table.insert(unqueryable, part)
		end
	end

	for i, part in parts do
		overlap.FilterDescendantsInstances = { part }
		local near = workspace:GetPartBoundsInBox(part.CFrame, part.Size + Vector3.one * (MARGIN * 2), overlap)
		for _, other in near do
			local j = index[other]
			if j then
				local a, b = find(i), find(j)
				if a ~= b then
					parent[a] = b
				end
			elseif other:IsA("BasePart") and other.Transparency < 0.98 then
				-- Touches something outside this root (another map's ground, a baseplate...).
				grounded[i] = true
			end
		end
		if not grounded[i] and touchesTerrain(part, terrainOnly) then
			grounded[i] = true
		end
		if i % 400 == 0 then
			task.wait()
		end
	end
	for _, part in unqueryable do
		if part.Parent then
			part.CanQuery = false
		end
	end
	local groupGrounded: { [number]: boolean } = {}
	local groups: { [number]: { BasePart } } = {}
	for i, part in parts do
		local g = find(i)
		groups[g] = groups[g] or {}
		table.insert(groups[g], part)
		if grounded[i] then
			groupGrounded[g] = true
		end
	end
	local report = {}
	for g, list in groups do
		if not groupGrounded[g] then
			local first = list[1]
			local model = first:FindFirstAncestorOfClass("Model")
			table.insert(report, {
				name = (if model and model:IsDescendantOf(root) then model else first):GetFullName(),
				position = first.Position,
				parts = #list,
			})
		end
	end
	table.sort(report, function(a, b)
		return a.parts > b.parts
	end)
	local limit = maxReport or 60
	while #report > limit do
		table.remove(report)
	end
	return report, #parts
end

return Audit
