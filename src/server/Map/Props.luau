-- Dresses the lobby with Creator Store props (free marketplace models that were sanitized and
-- saved to assets/CreatorStore.rbxm → ServerStorage.CreatorStore).
--
-- Every template is an anchored Model whose pivot sits at the centre of its base with the
-- prop's front along -Z (LookVector), already scaled to a realistic size next to an R15
-- character. Small clutter is flagged with a "Clutter" attribute and arrives non-colliding,
-- non-queryable and shadowless, so it can never block a path or a raycast.
--
-- Placement is deterministic (seeded Random) and defensive: each prop is rejected if it would
-- land on a spot the lobby keeps clear (the fire, the spawn pad) or if it would intersect
-- existing collidable geometry. Missing templates are skipped silently, so the map still
-- builds without the asset file.
--
-- Until 2026-12-13 this module also dressed the horror game's school and woods, and made their
-- light clutter kickable (the "LooseProp" tag, Props.loosen / resetLoose / kickLoose, client
-- Clutter). All of that moved with the horror game; nothing in the lobby was ever loose.

local ServerStorage = game:GetService("ServerStorage")

local Props = {}
Props.rejected = {} :: { any } -- placements that failed a rule (handy when tuning in Studio)

local BUDGET = 3800 -- max BaseParts this module may add
local SEED = 9137

type Avoid = { p: Vector3, r: number }

local lib: Instance? = nil
local rng = Random.new(SEED)
local added = 0
local avoid: { Avoid } = {}

local function flatDist(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function addAvoid(p: Vector3?, r: number)
	if p then
		table.insert(avoid, { p = p, r = r })
	end
end

-- World-space AABB of a model's parts (works on unparented clones).
local function aabb(m: Instance): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local cf, s = d.CFrame, d.Size / 2
			local ex = Vector3.new(
				math.abs(cf.XVector.X) * s.X + math.abs(cf.YVector.X) * s.Y + math.abs(cf.ZVector.X) * s.Z,
				math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z,
				math.abs(cf.XVector.Z) * s.X + math.abs(cf.YVector.Z) * s.Y + math.abs(cf.ZVector.Z) * s.Z
			)
			lo = lo:Min(cf.Position - ex)
			hi = hi:Max(cf.Position + ex)
		end
	end
	return lo, hi
end

local function countParts(m: Instance): number
	local n = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = true

local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Include
groundRay.IgnoreWater = true

-- Terrain height under (x, z) (walkable terrain sits near y = 2, which is also the answer when the
-- ray finds nothing: a raycast in the same frame as the lobby's terrain write misses it).
local function groundY(x: number, z: number): number
	groundRay.FilterDescendantsInstances = { workspace.Terrain }
	-- Lowest of a few samples, so props on a slope never hover over the downhill side.
	local y = math.huge
	for _, o in { Vector2.zero, Vector2.new(1.2, 0), Vector2.new(-1.2, 0), Vector2.new(0, 1.2), Vector2.new(0, -1.2) } do
		local hit = workspace:Raycast(Vector3.new(x + o.X, 120, z + o.Y), Vector3.new(0, -240, 0), groundRay)
		if hit then
			y = math.min(y, hit.Position.Y)
		end
	end
	return if y < math.huge then y else 2
end

-- Footprint rule shared by every placement (XZ rectangle lo..hi): off the spots kept clear.
local function footprintOk(lo: Vector3, hi: Vector3): boolean
	local c = (lo + hi) / 2
	local r = math.max(hi.X - lo.X, hi.Z - lo.Z) / 2
	for _, a in avoid do
		if flatDist(c, a.p) < a.r + r * 0.8 then
			return false
		end
	end
	return true
end

export type PlaceOptions = {
	tip: string?, -- "side" | "front" | "back": knocked over onto that face
	scale: number?,
	force: boolean?, -- skip the footprint rules (props resting on furniture)
	overlap: boolean?, -- false: skip the geometry intersection test
}

-- Clones template `name`, pivots it to `cf` (base centre on the floor), and keeps it only if
-- it passes the placement rules. Returns the model or nil.
local function place(name: string, cf: CFrame, parent: Instance, opts: PlaceOptions?): Model?
	local o: PlaceOptions = opts or {}
	local tpl = lib and lib:FindFirstChild(name)
	if not tpl or added >= BUDGET then
		return nil
	end
	local m = tpl:Clone() :: Model
	if o.scale and o.scale ~= 1 then
		m:ScaleTo(m:GetScale() * o.scale)
	end
	if o.tip then
		local rot = if o.tip == "side"
			then CFrame.Angles(0, 0, math.rad(90 * (if rng:NextNumber() < 0.5 then 1 else -1)))
			elseif o.tip == "back" then CFrame.Angles(math.rad(-90), 0, 0)
			else CFrame.Angles(math.rad(90), 0, 0)
		-- Rotate about the base, then drop it back onto the floor centred on the spot.
		m:PivotTo(cf * rot)
		local lo, hi = aabb(m)
		local p = cf.Position
		local shift = Vector3.new(p.X - (lo.X + hi.X) / 2, p.Y - lo.Y, p.Z - (lo.Z + hi.Z) / 2)
		m:PivotTo(CFrame.new(shift) * m:GetPivot())
	else
		m:PivotTo(cf)
	end
	local clutter = m:GetAttribute("Clutter") == true
	local lo, hi = aabb(m)
	if not o.force and not footprintOk(lo, hi) then
		table.insert(Props.rejected, { name, "rules", cf.Position })
		m:Destroy()
		return nil
	end
	if o.overlap ~= false then
		-- Shrunk box lifted off the floor so resting on it (or leaning on a wall) is fine.
		local base = math.max(lo.Y, cf.Position.Y) + 0.3
		local size = Vector3.new(hi.X - lo.X - 0.4, hi.Y - base - 0.1, hi.Z - lo.Z - 0.4)
		if size.X > 0 and size.Y > 0 and size.Z > 0 then
			local center = Vector3.new((lo.X + hi.X) / 2, base + size.Y / 2, (lo.Z + hi.Z) / 2)
			overlap.FilterDescendantsInstances = { workspace.Terrain }
			local hits = workspace:GetPartBoundsInBox(CFrame.new(center), size, overlap)
			if #hits > 0 then
				table.insert(Props.rejected, { name, "overlap:" .. hits[1]:GetFullName(), cf.Position })
				m:Destroy()
				return nil
			end
		end
	end
	m.Parent = parent
	added += countParts(m)
	-- Later props must not stack into this one.
	if not clutter then
		addAvoid(Vector3.new((lo.X + hi.X) / 2, 0, (lo.Z + hi.Z) / 2), 0)
	end
	return m
end

-- A CFrame on the terrain at (x, z), turned `deg`, sunk a little so nothing hovers.
local function onGround(x: number, z: number, deg: number, sink: number?): CFrame
	return CFrame.new(x, groundY(x, z) - (sink or 0.15), z) * CFrame.Angles(0, math.rad(deg), 0)
end

-- A place to sit, from a prompt (E) and never by walking into it; jump (Space) to get up.
-- `cf`: the seat's top, facing the way you'll sit.
local function sitSpot(cf: CFrame, parent: Instance, label: string)
	local seat = Instance.new("Seat")
	seat.Name = "SitSpot"
	seat.Size = Vector3.new(1.6, 0.2, 1.6)
	seat.CFrame = cf * CFrame.new(0, -0.1, 0)
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanTouch = false -- (no sitting by bumping into it)
	seat.CanQuery = false
	seat.CastShadow = false
	seat.Transparency = 1
	seat:SetAttribute("Floating", true)
	seat.Parent = parent
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Sit"
	prompt.ObjectText = label
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.Parent = seat
	prompt.Triggered:Connect(function(player: Player)
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if h and h.Health > 0 and not h.SeatPart and not seat.Occupant and not player:GetAttribute("Ragdoll") then
			seat:Sit(h)
		end
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		prompt.Enabled = seat.Occupant == nil
	end)
end

-- The biggest part of a prop (its main body), and that part's longest axis in world space.
local function mainAxis(m: Model): (BasePart?, Vector3)
	local best, bestV = nil, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > bestV then
				best, bestV = d, v
			end
		end
	end
	if not best then
		return nil, Vector3.xAxis
	end
	local s = best.Size
	local axis = if s.X >= s.Y and s.X >= s.Z
		then best.CFrame.RightVector
		elseif s.Z >= s.Y then best.CFrame.LookVector
		else best.CFrame.UpVector
	return best, axis
end

local function populateLobby(lobby, root: Instance)
	local c = lobby.Center or Vector3.new(0, 0, 1600)
	addAvoid(c, 13) -- fire + log benches
	addAvoid(c + Vector3.new(0, 0, -18), 11) -- spawn pad
	for i = 0, 2 do
		local a = math.rad(-40 + i * 40) + math.pi / 2
		addAvoid(c + Vector3.new(math.cos(a) * 22, 0, -math.sin(a) * 22), 4) -- difficulty posts
	end
	local folder = Instance.new("Folder")
	folder.Name = "CreatorProps"
	local function at(dx: number, dz: number, deg: number): CFrame
		return onGround(c.X + dx, c.Z + dz, deg)
	end
	local function toward(dx: number, dz: number): number
		return math.deg(math.atan2(dx, dz))
	end
	place("PicnicTable", at(19, -3, 90), folder)
	place("Cooler", at(20, -8, 20), folder)
	for _, spot in { { -17, 6 }, { -15, 11 }, { 15, 9 } } do
		local chair = place("CampChair", at(spot[1], spot[2], toward(spot[1], spot[2])), folder)
		if chair then
			-- (on the canvas: a little in from the seat's middle, facing the fire)
			local lo, hi = aabb(chair)
			local mid = (lo + hi) / 2
			local inward = Vector3.new(c.X - mid.X, 0, c.Z - mid.Z).Unit
			local top = Vector3.new(mid.X, lo.Y + (hi.Y - lo.Y) * 0.42, mid.Z) + inward * 0.15
			sitSpot(CFrame.lookAt(top, top + inward), chair, "Camp chair")
		end
	end
	-- One long log bench on the far side of the fire, lying along the ring (not pointing into it),
	-- so whoever sits on it faces the flames and the spawn.
	-- (force: inside the fire ring's keep-clear circle on purpose; the overlap test still runs)
	local bench = place("LogBench", at(0, -10.5, 0), folder, { force = true })
	if bench then
		local body, axis = mainAxis(bench)
		local flatAxis = Vector3.new(axis.X, 0, axis.Z)
		if body and flatAxis.Magnitude > 0.1 then
			local turn = math.atan2(flatAxis.Z, flatAxis.X) -- (from +X, the tangent here)
			local pivot = bench:GetPivot()
			bench:PivotTo(CFrame.new(pivot.Position) * CFrame.Angles(0, turn, 0) * pivot.Rotation)
			local _, axis2 = mainAxis(bench)
			local along = Vector3.new(axis2.X, 0, axis2.Z).Unit
			local topY = body.Position.Y + math.min(body.Size.Y, body.Size.Z) / 2
			for _, k in { -1.15, 1.15 } do
				local p = Vector3.new(body.Position.X, topY, body.Position.Z) + along * k
				sitSpot(CFrame.lookAt(p, p + Vector3.new(0, 0, 1)), bench, "Log")
			end
		end
	end
	-- (No decorative tent: the lobby's walk-in tents are the ones you join.)
	place("LogPile", at(-36, -4, 80), folder)
	place("Crate", at(-34, 6, 10), folder)
	place("WoodBarrel", at(-33.5, 9.5, 0), folder)
	place("Backpack", at(-23, 10, 40), folder)
	place("Backpack", at(21, 9, -60), folder, { tip = "side" })
	-- A pack dumped in the back corner of each party tent, opposite the lantern crate.
	for i, tent in lobby.Tents or {} do
		local spot = tent.Base * CFrame.new(3.3, 0.2, (tent.Depth or 12) / 2 - 1.6)
		place(
			if i % 2 == 1 then "Backpack" else "BackpackB",
			spot * CFrame.Angles(0, math.rad(200 + i * 25), 0),
			folder,
			{
				force = true,
				overlap = false,
				tip = if i == 3 then "side" else nil,
			}
		)
	end
	folder.Parent = root
end

function Props.populate(map)
	lib = ServerStorage:FindFirstChild("CreatorStore")
	if not lib then
		warn("[Props] ServerStorage.CreatorStore missing; skipping Creator Store props")
		return
	end
	rng = Random.new(SEED)
	added = 0
	table.clear(Props.rejected)
	table.clear(avoid)
	local t0 = os.clock()
	if map.Lobby and map.Lobby.Model then
		populateLobby(map.Lobby, map.Lobby.Model)
	end
	table.clear(avoid)
	print(string.format("[Props] placed Creator Store props in %.2fs (%d parts)", os.clock() - t0, added))
end

return Props
