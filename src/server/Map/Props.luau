-- Dresses the procedurally built map with Creator Store props (free marketplace models that
-- were sanitized and saved to assets/CreatorStore.rbxm → ServerStorage.CreatorStore).
--
-- Every template is an anchored Model whose pivot sits at the centre of its base with the
-- prop's front along -Z (LookVector), already scaled to a realistic size next to an R15
-- character. Small clutter is flagged with a "Clutter" attribute and arrives non-colliding,
-- non-queryable and shadowless, so it can never block a path or a raycast.
--
-- Placement is deterministic (seeded Random) and defensive: each prop is rejected if it would
-- land in a doorway, on the corridor's walking line, on a locker, fuse/coin spawn, patrol
-- point, the monster spawn, an objective prompt or a player spawn, or if it would intersect
-- existing collidable geometry. Missing templates are skipped silently, so the map still
-- builds without the asset file.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Props = {}
Props.rejected = {} :: { any } -- placements that failed a rule (handy when tuning in Studio)

local FLOOR = 0.6 -- School floor top (School.luau)
local BUDGET = 3800 -- max BaseParts this module may add
local SEED = 9137

-- Door openings: { x, z, alongX, width } mirrored from School.luau's WALLS plus the
-- entrance-hall mouth, the front doors and the chained side exits.
local DOORS = {
	{ -100, 8, true, 6 },
	{ -60, 8, true, 6 },
	{ -20, 8, true, 8 },
	{ 20, 8, true, 8 },
	{ 60, 8, true, 6 },
	{ 100, 8, true, 6 },
	{ -100, -8, true, 6 },
	{ -64, -8, true, 6 },
	{ -28, -8, true, 6 },
	{ 28, -8, true, 6 },
	{ 72, -8, true, 8 },
	{ 104, -8, true, 8 },
	{ 0, -8, true, 16 }, -- entrance hall opens onto the corridor
	{ -8, -50, false, 6 },
	{ 8, -24, false, 6 },
	{ -40, 45, false, 6 },
	{ 40, 45, false, 6 },
	{ 80, 30, false, 6 },
	{ 48, -30, false, 6 },
	{ 30, -46, true, 6 },
	{ 0, -72, true, 10 }, -- front doors
	{ -120, 0, false, 8 },
	{ 120, 0, false, 8 },
}
local DOOR_CLEAR = 5 -- studs kept free in front of and behind every opening

-- Woods trails (Woods.luau TRAILS) so roadside props stay off the mud strips.
local ROAD_Z = -175
local TRAILS = {
	{ Vector3.new(-200, 0, -330), Vector3.new(-185, 0, -250) },
	{ Vector3.new(-185, 0, -250), Vector3.new(-170, 0, ROAD_Z - 10) },
	{ Vector3.new(200, 0, ROAD_Z - 10), Vector3.new(225, 0, -290) },
	{ Vector3.new(-190, 0, ROAD_Z + 8), Vector3.new(-310, 0, -70) },
	{ Vector3.new(190, 0, ROAD_Z + 8), Vector3.new(300, 0, 70) },
	{ Vector3.new(-185, 0, 40), Vector3.new(-270, 0, 220) },
	{ Vector3.new(-185, 0, 40), Vector3.new(-185, 0, ROAD_Z + 8) },
	{ Vector3.new(-60, 0, 135), Vector3.new(-60, 0, 280) },
	{ Vector3.new(-185, 0, 135), Vector3.new(-60, 0, 135) },
	{ Vector3.new(-185, 0, 40), Vector3.new(-185, 0, 135) },
}

type Avoid = { p: Vector3, r: number }

local lib: Instance? = nil
local rng = Random.new(SEED)
local added = 0
local avoid: { Avoid } = {}
-- Boxes of the solid props placed so far (they're not in the workspace yet, so the overlap test
-- can't see them): a loose prop that would start inside one is skipped, or physics would fling it.
local solids: { { lo: Vector3, hi: Vector3 } } = {}
local inSchool = false

-- Light school clutter you can kick about: unanchored, colliding, shadowed, and tagged so the
-- client can punt it (client/Clutter) and each round puts it back (Props.resetLoose).
-- Everything else stays anchored and walk-through. { density, friction, elasticity }
Props.LOOSE_TAG = "LooseProp"
local LOOSE: { [string]: { number } } = {
	Basketball = { 0.3, 0.5, 0.8 },
	Backpack = { 0.45, 0.9, 0.05 },
	BackpackB = { 0.45, 0.9, 0.05 },
	TeddyBear = { 0.3, 0.9, 0.05 },
	WasteBasket = { 0.5, 0.6, 0.15 },
	MilkCarton = { 0.4, 0.6, 0.1 },
	ToiletPaper = { 0.25, 0.6, 0.2 },
	Books = { 0.7, 0.8, 0.05 },
	-- Things you walk into in the dark and send flying: a light school chair, a music stand, the
	-- wet-floor sign, a folding camp chair. (Light on purpose: a shove tips them right over.)
	SchoolChair = { 0.3, 0.7, 0.1 },
	MusicStand = { 0.35, 0.5, 0.1 },
	WetFloorSign = { 0.3, 0.6, 0.1 },
	CampChair = { 0.25, 0.7, 0.1 },
}
-- How far a hard kick (running into it) carries, in studs, for the monster and the things in the
-- woods (Noise "Prop"); a walking bump carries about 60% of it, and a crouched nudge nothing. The
-- plain thud (Main's "Kick": 16 / 9) covers everything else. Metal and wood clatter; a teddy doesn't.
-- `speed` / `volume`: the clatter the other players hear (the kicker's own client plays it already).
local CLATTER: { [string]: { radius: number, speed: number, volume: number } } = {
	SchoolChair = { radius = 30, speed = 0.95, volume = 0.55 },
	MusicStand = { radius = 30, speed = 1.25, volume = 0.5 },
	WetFloorSign = { radius = 24, speed = 1.1, volume = 0.45 },
	WasteBasket = { radius = 24, speed = 1.3, volume = 0.45 },
	CampChair = { radius = 22, speed = 1.05, volume = 0.45 },
	Basketball = { radius = 16, speed = 1.5, volume = 0.3 },
	Books = { radius = 14, speed = 1.4, volume = 0.3 },
}
-- (Server.Noise: the same bus Game.Noise is, so the monster and the minions hear it.)
local Noise = require(script.Parent.Parent.Noise)
local Net = require(ReplicatedStorage.Shared.Net)

local function flatDist(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function distToSegment(p: Vector3, a: Vector3, b: Vector3): number
	local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local ap = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
	local t = math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1)
	return (ap - ab * t).Magnitude
end

local function addAvoid(p: Vector3?, r: number)
	if p then
		table.insert(avoid, { p = p, r = r })
	end
end

local function rand(a: number, b: number): number
	return a + rng:NextNumber() * (b - a)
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

-- Terrain height under (x, z) for the woods and the lobby (walkable terrain sits near y = 2).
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

-- Highest of the same samples, a hair up: a loose prop set down there drops onto the slope and
-- settles, instead of starting half inside it and being shot out by the physics.
local function groundTop(x: number, z: number): number
	groundRay.FilterDescendantsInstances = { workspace.Terrain }
	local y = -math.huge
	for _, o in { Vector2.zero, Vector2.new(0.8, 0), Vector2.new(-0.8, 0), Vector2.new(0, 0.8), Vector2.new(0, -0.8) } do
		local hit = workspace:Raycast(Vector3.new(x + o.X, 120, z + o.Y), Vector3.new(0, -240, 0), groundRay)
		if hit then
			y = math.max(y, hit.Position.Y)
		end
	end
	return if y > -math.huge then y + 0.05 else 2
end

-- Footprint rules shared by every placement (XZ rectangle lo..hi).
local function footprintOk(lo: Vector3, hi: Vector3, clutter: boolean): boolean
	local c = (lo + hi) / 2
	local r = math.max(hi.X - lo.X, hi.Z - lo.Z) / 2
	if inSchool then
		for _, d in DOORS do
			local x, z, alongX, w = d[1], d[2], d[3], d[4]
			local half = w / 2 + 1
			if alongX then
				if hi.X > x - half and lo.X < x + half and hi.Z > z - DOOR_CLEAR and lo.Z < z + DOOR_CLEAR then
					return false
				end
			elseif hi.Z > z - half and lo.Z < z + half and hi.X > x - DOOR_CLEAR and lo.X < x + DOOR_CLEAR then
				return false
			end
		end
		-- The corridor's walking line stays clear of anything solid.
		if not clutter and c.Z > -8 and c.Z < 8 and hi.Z > -1.5 and lo.Z < 1.5 then
			return false
		end
	end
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
	loose: boolean?, -- out of the school too: kickable (a LOOSE kind, footprint and overlap rules kept)
}

local function loosen(m: Model, spec: { number })
	local parts: { BasePart } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		return
	end
	table.sort(parts, function(a, b)
		return a.Size.Magnitude > b.Size.Magnitude
	end)
	local root = parts[1]
	local physical = PhysicalProperties.new(spec[1], spec[2], spec[3], 1, 1)
	for i, part in parts do
		if i > 1 then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
		end
		part.CanCollide = true
		part.CanTouch = false
		part.CastShadow = true
		part.CustomPhysicalProperties = physical
		part.Anchored = false
	end
	m.PrimaryPart = root
	m:SetAttribute("Home", m:GetPivot())
	m:SetAttribute("Clutter", nil)
	-- (Night 1 only makes searchable the kinds its own lists name: a loose backpack is both, a
	-- chair, a stand, a sign or a waste basket only ever gets kicked.)
	m:SetAttribute("Knockable", true)
	local clatter = CLATTER[m.Name]
	if clatter then
		-- (client/Clutter: the kicker's own clatter, lower and louder than a book's.)
		m:SetAttribute("KickPitch", clatter.speed)
		m:SetAttribute("KickVolume", clatter.volume)
	end
	CollectionService:AddTag(m, Props.LOOSE_TAG)
end

-- Make a placed Creator Store prop kickable (Map/Camps' camp chairs), if it's a LOOSE kind.
-- It should be parented and resting on (or a hair above) whatever it stands on.
function Props.loosen(m: Model): boolean
	local spec = LOOSE[m.Name]
	if not spec then
		return false
	end
	loosen(m, spec)
	return true
end

-- Every loose prop back where the map put it (round start), at rest. The first call adopts
-- the pose each prop has settled into since the server started (a tipped book sinks a little
-- onto its side), so props don't visibly drop into place every round.
function Props.resetLoose()
	for _, m in CollectionService:GetTagged(Props.LOOSE_TAG) do
		if m:IsA("Model") and not m:GetAttribute("Settled") then
			m:SetAttribute("Settled", true)
			local root = m.PrimaryPart
			if root and root.Position.Y > -20 then
				m:SetAttribute("Home", m:GetPivot())
			end
		end
		local home = m:GetAttribute("Home")
		if m:IsA("Model") and typeof(home) == "CFrame" then
			m:PivotTo(home)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.AssemblyLinearVelocity = Vector3.zero
					d.AssemblyAngularVelocity = Vector3.zero
				end
			end
		end
	end
end

-- A client kicked loose prop `m` (client/Clutter) by velocity change `dv`. The kicker applies
-- it locally when it owns the part's physics; while the server still owns it (a prop nobody
-- has touched yet sleeps server-side) the impulse has to be applied here. Returns where the
-- prop is if the kick was valid (for the noise), else nil.
local lastKick: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
function Props.kickLoose(player: Player, m: any, dv: any): Vector3?
	if typeof(m) ~= "Instance" or typeof(dv) ~= "Vector3" or dv ~= dv then
		return nil
	end
	if not m:IsA("Model") or not CollectionService:HasTag(m, Props.LOOSE_TAG) then
		return nil
	end
	local now = os.clock()
	if (lastKick[player] or 0) > now - 0.12 then
		return nil
	end
	lastKick[player] = now
	local root = m.PrimaryPart
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hrp or not hum or hum.Health <= 0 or (root.Position - hrp.Position).Magnitude > 6 then
		return nil
	end
	if dv.Magnitude > 30 then
		dv = dv.Unit * 30
	end
	if root:GetNetworkOwner() == nil then
		root:ApplyImpulse(dv * root.AssemblyMass)
	end
	-- A chair or a stand going over clatters (a crouched nudge, under 8, doesn't): the others hear
	-- it where it fell, and so does whatever's listening, farther than the plain thud carries.
	local clatter = CLATTER[m.Name]
	local speed = dv.Magnitude
	if clatter and speed > 8 and player:GetAttribute("Status") == "Alive" then
		local hard = speed > 14
		Noise.emit(root.Position, clatter.radius * (if hard then 1 else 0.6), "Prop", player)
		local props = {
			Volume = clatter.volume * (if hard then 1 else 0.7),
			PlaybackSpeed = clatter.speed * (0.94 + math.random() * 0.12),
			RollOffMaxDistance = 70,
		}
		for _, other in Players:GetPlayers() do
			if other ~= player then
				Net.Event:FireClient(other, "Sfx", "PropBump", root.Position, props)
			end
		end
	end
	return root.Position
end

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
	if not o.force and not footprintOk(lo, hi, clutter) then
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
	local loose = LOOSE[name]
	local willLoosen = loose ~= nil and (inSchool or o.loose == true) and not o.force and o.overlap ~= false
	if willLoosen then
		-- (A hair of slack: resting against a desk's side is fine, starting inside it isn't.)
		local a, b = lo + Vector3.new(0.15, 0.15, 0.15), hi - Vector3.new(0.15, 0.15, 0.15)
		for _, s in solids do
			if a.X < s.hi.X and b.X > s.lo.X and a.Y < s.hi.Y and b.Y > s.lo.Y and a.Z < s.hi.Z and b.Z > s.lo.Z then
				table.insert(Props.rejected, { name, "inside a placed prop", cf.Position })
				m:Destroy()
				return nil
			end
		end
	end
	m.Parent = parent
	added += countParts(m)
	if willLoosen and loose then
		loosen(m, loose)
	end
	if willLoosen or not clutter then
		table.insert(solids, { lo = lo, hi = hi })
	end
	-- Later props must not stack into this one.
	if not clutter then
		addAvoid(Vector3.new((lo.X + hi.X) / 2, 0, (lo.Z + hi.Z) / 2), 0)
	end
	return m
end

-- A few attempts at random spots inside a rectangle until one passes the rules.
local function scatter(
	name: string,
	parent: Instance,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	count: number,
	opts: PlaceOptions?,
	tipChance: number?,
	y: number?
): number
	local placed = 0
	local tries = 0
	while placed < count and tries < count * 8 do
		tries += 1
		local x, z = rand(x0, x1), rand(z0, z1)
		local o: PlaceOptions = table.clone(opts or {})
		if tipChance and rng:NextNumber() < tipChance then
			o.tip = if rng:NextNumber() < 0.6 then "side" else "back"
		end
		local cf = CFrame.new(x, y or FLOOR, z) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0)
		if place(name, cf, parent, o) then
			placed += 1
		end
	end
	return placed
end

-- Facing helper: a floor CFrame at (x, z) whose front looks toward (tx, tz).
local function facing(x: number, z: number, tx: number, tz: number, y: number?): CFrame
	local p = Vector3.new(x, y or FLOOR, z)
	return CFrame.lookAt(p, Vector3.new(tx, p.Y, tz))
end

local function yawed(x: number, z: number, deg: number, y: number?): CFrame
	return CFrame.new(x, y or FLOOR, z) * CFrame.Angles(0, math.rad(deg), 0)
end

-- Stacks template `name` on top of `below` (only if `below` was placed), turned `deg` more.
local function stackOn(below: Model?, name: string, deg: number, parent: Instance): Model?
	if not below then
		return nil
	end
	local lo, hi = aabb(below)
	local c = (lo + hi) / 2
	local _, yaw = below:GetPivot():ToEulerAnglesYXZ()
	local cf = CFrame.new(c.X, hi.Y - 0.02, c.Z) * CFrame.Angles(0, yaw + math.rad(deg), 0)
	return place(name, cf, parent, { force = true, overlap = false })
end

-- School ----------------------------------------------------------------------------------

local CLASSROOMS = {
	{ id = "Class1A", minX = -120, maxX = -80, nursery = true },
	{ id = "Class2B", minX = -80, maxX = -40 },
	{ id = "Class3C", minX = 80, maxX = 120 },
}

-- The blocky procedural student desks become real ones: same spot and yaw (students face the
-- chalkboard), and the toppled ones stay toppled. Desk height matches, so fuse spawns on desks
-- still rest on a desktop.
local DESK_TOPPLE = CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.new(0, -1.5, 0)

local desks: { CFrame } = {}
local fuses: { Vector3 } = {}

local function swapDesks(parent: Instance, roomFolder: Instance?)
	if not roomFolder or not (lib and lib:FindFirstChild("StudentDesk")) then
		return
	end
	for _, desk in roomFolder:GetChildren() do
		if not (desk:IsA("Model") and desk.Name == "Desk") then
			continue
		end
		local top: BasePart? = nil
		for _, p in desk:GetChildren() do
			if p:IsA("BasePart") and (p.Size - Vector3.new(3, 0.25, 2)).Magnitude < 0.01 then
				top = p
				break
			end
		end
		if not top then
			continue
		end
		local base = top.CFrame * CFrame.new(0, -2.6, 0)
		local toppled = math.abs(top.CFrame.UpVector.Y) < 0.5
		local origin = if toppled then base * DESK_TOPPLE:Inverse() else base
		local before = countParts(desk)
		desk:Destroy()
		added -= before
		local cf = origin * CFrame.Angles(0, math.pi, 0)
		place("StudentDesk", cf, parent, {
			scale = 1.055, -- desktop at the old desk's height (fuse spawns rest on it)
			force = true,
			overlap = false,
			tip = if toppled then "side" else nil,
		})
		if not toppled then
			table.insert(desks, cf)
		end
	end
end

-- Homework left behind: books on a few desktops (never one holding a fuse spawn) and bags
-- dropped beside the desks.
local function deskClutter(parent: Instance)
	for _, cf in desks do
		local p = cf.Position
		local fuse = false
		for _, f in fuses do
			if flatDist(f, p) < 2.2 then
				fuse = true
			end
		end
		local roll = rng:NextNumber()
		if not fuse and roll < 0.25 then
			place(
				if rng:NextNumber() < 0.5 then "Books" else "BookPile",
				cf * CFrame.new(rand(-0.5, 0.5), 2.75, rand(-0.2, 0.4)) * CFrame.Angles(0, rand(-0.6, 0.6), 0),
				parent,
				{ force = true, overlap = false }
			)
		elseif roll > 0.8 then
			place(
				if rng:NextNumber() < 0.6 then "Backpack" else "BackpackB",
				cf
					* CFrame.new((if rng:NextNumber() < 0.5 then -1 else 1) * 1.9, 0, rand(-0.5, 0.5))
					* CFrame.Angles(0, rand(0, 6.28), 0),
				parent,
				{ tip = if rng:NextNumber() < 0.5 then "side" else nil }
			)
		end
	end
end

local function classroom(parent: Instance, room)
	local cx, minX, maxX = (room.minX + room.maxX) / 2, room.minX, room.maxX
	local minZ, maxZ = 8, 72
	-- Back wall (by the corridor door): a stack of chairs, boxes and a TV cart in the corners.
	place("ChairStack", facing(minX + 2.6, minZ + 2.6, cx, 40), parent)
	place("TVCart", facing(maxX - 3, minZ + 3, cx, 40), parent)
	place("CardboardBox", yawed(maxX - 2.2, minZ + 7.5, rand(-20, 20)), parent)
	place("OpenBox", yawed(maxX - 2.4, minZ + 10.5, rand(0, 360)), parent)
	-- A real bookcase on the window-less side wall, books spilled in front of it.
	-- (z = 33.4 sits between two window bays on the outer walls.)
	local side = if room.id == "Class3C" then maxX - 2.1 else minX + 2.1
	place("Bookcase", facing(side, 33.4, cx, 33.4), parent)
	scatter("Books", parent, side - 3, side + 3, 29, 38, 1, nil, 0.5)
	scatter("OldBooks", parent, side - 3, side + 3, 29, 38, 1, nil, 0.5)
	-- Teacher's corner: waste basket, globe on the shelf, a chair pushed back from the desk.
	place(
		"WasteBasket",
		yawed(cx + 1, maxZ - 8.5, rand(0, 360)),
		parent,
		{ tip = if rng:NextNumber() < 0.5 then "side" else nil }
	)
	place("Globe", yawed(maxX - 1.6, maxZ - 13, rand(-40, 40), FLOOR + 6), parent, { force = true, overlap = false })
	place("SchoolChair", facing(cx + 11, maxZ - 6, cx, 40), parent)
	-- Student chairs left where they fell, backpacks dropped between the rows.
	for _ = 1, 4 do
		local x, z = cx + rand(-17, 17), rand(minZ + 12, maxZ - 16)
		place(
			"SchoolChair",
			yawed(x, z, rand(0, 360)),
			parent,
			{ tip = if rng:NextNumber() < 0.6 then "side" else "back" }
		)
	end
	scatter("Backpack", parent, cx - 16, cx + 16, minZ + 12, maxZ - 18, 2, nil, 0.4)
	scatter("BackpackB", parent, cx - 16, cx + 16, minZ + 12, maxZ - 18, 1, nil, 0.4)
	if room.nursery then
		-- The kindergarten room: an old crib, a rocking horse, toys and a lonely teddy.
		place("Crib", facing(maxX - 3, maxZ - 22, minX, maxZ - 22), parent)
		place("RockingHorse", yawed(minX + 6, maxZ - 3.5, 30), parent)
		scatter("ToyBlocks", parent, maxX - 10, maxX - 3, minZ + 15, minZ + 22, 2)
		place("TeddyBear", facing(maxX - 3, maxZ - 22, minX, maxZ - 22, FLOOR + 1.6), parent, {
			force = true,
			overlap = false,
		})
	else
		scatter("TeddyBear", parent, cx - 14, cx + 14, minZ + 14, maxZ - 20, 1, nil, 0.7)
	end
	place("FireExtinguisher", yawed(minX + 1, minZ + 1.2, 45), parent)
end

local function gym(parent: Instance)
	place("BallRack", facing(-36.5, 28, 0, 28), parent)
	scatter("Basketball", parent, -34, 34, 12, 58, 5)
	place("ChairStack", facing(37, 60, 0, 40), parent)
	place("ChairStack", facing(-37, 60, 0, 40), parent)
	place("CardboardBox", yawed(35, 18.5, 10), parent)
	place("OpenBox", yawed(30.5, 10.6, -30), parent)
	scatter("Backpack", parent, -30, 30, 14, 56, 2, nil, 0.5)
	scatter("TeddyBear", parent, -12, 12, 28, 48, 1, nil, 1)
	place("WasteBasket", yawed(-36, 56, 0), parent)
	place("FireExtinguisher", yawed(-39, 10, 90), parent)
	-- The party broke up in a hurry: chairs dragged off and knocked over, bags left behind.
	for _ = 1, 6 do
		place(
			"SchoolChair",
			yawed(rand(-30, 30), rand(16, 56), rand(0, 360)),
			parent,
			{ tip = if rng:NextNumber() < 0.6 then "side" else "back" }
		)
	end
	scatter("Basketball", parent, -34, 34, 12, 58, 4)
	scatter("BackpackB", parent, -26, 26, 20, 54, 2, nil, 0.5)
	place("CardboardBox", yawed(-34, 58.6, 10), parent)
	place("OpenBox", yawed(-30.5, 58.8, -20), parent)
	place("MopBucket", yawed(36, 34, -60), parent)
end

local function library(parent: Instance)
	-- Books stacked on the reading tables and the librarian's desk, more spilled on the carpet.
	place("BookPile", yawed(46.5, 44, rand(0, 360), FLOOR + 2.7), parent, { force = true, overlap = false })
	place("OldBooks", yawed(65, 44.5, rand(0, 360), FLOOR + 2.7), parent, { force = true, overlap = false })
	place("Globe", yawed(51.5, 13, rand(0, 360), FLOOR + 3.4), parent, { force = true, overlap = false })
	for _, z in { 27, 44, 60.5 } do
		scatter("Books", parent, 43, 77, z - 2.5, z + 2.5, 2, nil, 0.6)
		scatter("BookPile", parent, 43, 77, z - 2.5, z + 2.5, 1, nil, 0.6)
		scatter("OldBooks", parent, 43, 77, z - 2.5, z + 2.5, 1, nil, 0.6)
	end
	place("CardboardBox", yawed(77.6, 19.8, 15), parent)
	place("OpenBox", yawed(77.3, 17.4, -20), parent)
	place("WasteBasket", yawed(42.5, 16, 0), parent)
	place("SchoolChair", yawed(56, 47.5, 160), parent, { tip = "side" })
	place("SchoolChair", yawed(72, 41, 20), parent)
	place("Backpack", yawed(58, 40, 80), parent, { tip = "side" })
end

local function cafeteria(parent: Instance)
	-- Lunch left on the tables: trays and milk cartons.
	for _, x in { 66, 84, 102 } do
		for _, z in { -28, -52 } do
			for _ = 1, 2 do
				place(
					"LunchTray",
					yawed(x + rand(-1.2, 1.2), z + rand(-6, 6), rand(-25, 25), FLOOR + 2.78),
					parent,
					{ force = true, overlap = false }
				)
			end
			place(
				"MilkCarton",
				yawed(x + rand(-1.5, 1.5), z + rand(-6.5, 6.5), rand(0, 360), FLOOR + 2.78),
				parent,
				{ force = true, overlap = false, tip = if rng:NextNumber() < 0.4 then "side" else nil }
			)
		end
	end
	scatter("MilkCarton", parent, 56, 116, -62, -16, 4, nil, 0.8)
	scatter("LunchTray", parent, 56, 116, -62, -16, 3, nil, 0)
	place("TrashCan", yawed(60, -11, 0), parent)
	place("TrashCan", yawed(88, -10.6, 30), parent)
	place("TrashCan", yawed(57, -64, 0), parent, { tip = "side" })
	place("ChairStack", facing(51, -68, 70, -40), parent)
	place("MopBucket", yawed(112, -62, -40), parent)
	place("WetFloorSign", yawed(108, -58, 20), parent)
	stackOn(place("CardboardBox", yawed(116.8, -66, 0), parent), "CardboardBox", 15, parent)
	place("OpenBox", yawed(114, -68.5, 30), parent)
	for _ = 1, 3 do
		place(
			"SchoolChair",
			yawed(rand(56, 114), rand(-62, -16), rand(0, 360)),
			parent,
			{ tip = if rng:NextNumber() < 0.6 then "side" else "back" }
		)
	end
	place("FireExtinguisher", yawed(49, -50, 90), parent)
end

local function restroom(parent: Instance)
	-- Toilet paper unrolled in the stalls, a dispenser on the wall, a mop left behind.
	for k = 0, 3 do
		local x = -79 + k * 5.5 + 2.75
		if rng:NextNumber() < 0.75 then
			place("ToiletPaper", yawed(x + rand(-1, 1), -66 + rand(-1, 1), rand(0, 360)), parent, { tip = "side" })
		end
	end
	place("PaperTowelDispenser", facing(-48.7, -50, -60, -50, FLOOR + 5.2), parent, { force = true, overlap = false })
	place("TrashCan", yawed(-51.5, -54, 0), parent)
	place("MopBucket", yawed(-53, -16, 30), parent)
	place("WetFloorSign", yawed(-60, -46, 200), parent)
	scatter("ToiletPaper", parent, -76, -52, -58, -16, 2, nil, 1)
end

local function music(parent: Instance)
	-- Music stands in front of the chair arcs, a few knocked flat.
	for i = -2, 2 do
		local a = math.rad(i * 22)
		local x, z = -28 + math.sin(a) * 9, -60 + math.cos(a) * 9
		place("MusicStand", facing(x, z, -28 + math.sin(a) * 20, -60 + math.cos(a) * 20), parent, {
			tip = if rng:NextNumber() < 0.3 then "side" else nil,
		})
	end
	place("ChairStack", facing(-12, -14, -28, -40), parent)
	place("CardboardBox", yawed(-45.5, -66, 10), parent)
	place("OpenBox", yawed(-45, -69, -30), parent)
	place("WasteBasket", yawed(-12, -32, 0), parent)
	place("OldBooks", yawed(-38, -64, 20, FLOOR + 4.4), parent, { force = true, overlap = false })
end

local function office(parent: Instance)
	place("OfficeChair", facing(36, -20.6, 36, -30), parent)
	place("FilingCabinet", facing(9.8, -38, 20, -38), parent)
	place("FilingCabinet", facing(11.2, -42, 20, -42), parent, { tip = "side" })
	stackOn(place("CardboardBox", yawed(12, -44, 5), parent), "CardboardBox", -15, parent)
	place("OpenBox", yawed(15, -43.5, 40), parent)
	place("WasteBasket", yawed(21, -43, 0), parent)
	place("WasteBasket", yawed(34, -66, 0), parent, { tip = "side" })
	-- Principal's office.
	place("OfficeChair", facing(40, -66, 28, -62), parent, { tip = "back" })
	place("Bookcase", facing(10.1, -60, 28, -60), parent)
	place("Globe", yawed(46.4, -60, rand(0, 360), FLOOR + 8), parent, { force = true, overlap = false })
	scatter("Books", parent, 11, 20, -66, -54, 2, nil, 0.6)
end

local function generator(parent: Instance)
	place("RustyDrum", yawed(-85, -54, 0), parent)
	place("RustyDrum", yawed(-85.5, -57.5, 30), parent)
	place("RustyDrum", yawed(-89, -55, 0), parent, { tip = "side" })
	place("Crate", yawed(-116.5, -13, 8), parent)
	place("Crate", yawed(-116.3, -13.2, -12, FLOOR + 3), parent, { force = true, overlap = false })
	place("Crate", yawed(-116.5, -16.6, 25), parent)
	place("CardboardBox", yawed(-84, -14, 10), parent)
	place("OpenBox", yawed(-84.5, -17.5, -20), parent)
	place("MopBucket", yawed(-84, -38, 0), parent)
	place("FireExtinguisher", yawed(-81, -30, -90), parent)
end

local function corridor(parent: Instance)
	-- The janitor never finished mopping: cart and bucket by the existing wet floor sign.
	place("JanitorCart", facing(-50, 3.3, -40, 3.3), parent)
	place("MopBucket", yawed(-46.6, 3, 20), parent)
	scatter("WetFloorSign", parent, 58, 68, -4, -2.5, 1)
	-- The corridor ends past the last lockers: bins, fountains and extinguishers.
	place("TrashCan", yawed(-117.6, 6.4, 0), parent)
	place("TrashCan", yawed(117.6, -6.4, 0), parent)
	place("WaterFountain", facing(-117.8, -6, 0, -6), parent)
	place("WaterFountain", facing(117.8, 6, 0, 6), parent)
	-- Dropped backpacks and books along the lockers.
	for _ = 1, 4 do
		local side = if rng:NextNumber() < 0.5 then 1 else -1
		place(
			if rng:NextNumber() < 0.5 then "Backpack" else "BackpackB",
			yawed(rand(-110, 110), side * rand(3.2, 4.2), rand(0, 360)),
			parent,
			{ tip = if rng:NextNumber() < 0.5 then "side" else nil }
		)
	end
	scatter("Books", parent, -110, 110, -4, 4, 2, nil, 0.8)
	scatter("BookPile", parent, -110, 110, -4, 4, 1, nil, 0.8)
end

local function entrance(parent: Instance)
	place("TrashCan", yawed(-5, -31, 0), parent, { tip = "side" })
	place("FireExtinguisher", yawed(-7, -40, 90), parent)
	scatter("Backpack", parent, -6, 6, -60, -20, 1, nil, 1)
end

-- More to walk into in the dark (all LOOSE kinds, so `place` makes them kickable): chairs still
-- standing, a waste basket by each classroom door, bins along the corridor walls. Every one passes
-- the same rules as the rest (clear of doorways, the corridor's walking line, hiding places' exits,
-- fuse and coin spawns, patrol points) and stands on the floor. None of them is a container.
local function knockables(parent: Instance)
	for _, room in CLASSROOMS do
		local cx = (room.minX + room.maxX) / 2 -- (the corridor door's in the middle of the wall)
		place("WasteBasket", yawed(cx + 5.6, 9.7, rand(0, 360)), parent)
		scatter("SchoolChair", parent, cx - 15, cx + 15, 22, 54, 2)
	end
	-- The gym: a few chairs still standing in the party's circle.
	for i = 1, 4 do
		local a = math.rad(25 + i * 70)
		local x, z = math.cos(a) * 10, 36 + math.sin(a) * 10
		place("SchoolChair", facing(x, z, 0, 36), parent)
	end
	scatter("SchoolChair", parent, 46, 76, 20, 64, 2) -- library
	scatter("SchoolChair", parent, 58, 112, -60, -18, 4) -- cafeteria
	scatter("WasteBasket", parent, 52, 56, -60, -20, 1)
	scatter("WasteBasket", parent, 112, 116, -60, -20, 1)
	-- Corridor: bins in front of the lockers on both sides, off the walking line.
	scatter("WasteBasket", parent, -110, 110, 3.4, 4.3, 2)
	scatter("WasteBasket", parent, -110, 110, -4.3, -3.4, 2)
	scatter("WasteBasket", parent, 4.5, 6.3, -60, -24, 1) -- entrance hall
	scatter("WetFloorSign", parent, -40, -20, 3.2, 4.2, 1) -- (a second one, by the gym doors)
end

local function populateSchool(school, root: Instance)
	inSchool = true
	for _, info in school.Lockers or {} do
		addAvoid(info.Inside and info.Inside.Position, 2.4)
		addAvoid(info.Exit and info.Exit.Position, 2.4)
	end
	for _, s in school.FuseSpawns or {} do
		addAvoid(s.CFrame.Position, 2)
		table.insert(fuses, s.CFrame.Position)
	end
	for _, p in school.CoinSpawns or {} do
		addAvoid(p, 2)
	end
	for _, p in school.PatrolPoints or {} do
		addAvoid(p, 3)
	end
	addAvoid(school.MonsterSpawn, 6)
	if school.Generator then
		addAvoid(school.Generator.Position, 10)
		local cord = school.Generator.Prompt and school.Generator.Prompt.Parent
		if cord and cord:IsA("BasePart") then
			addAvoid(cord.Position, 6)
		end
	end
	addAvoid(school.FuseBox and school.FuseBox.Position, 7)
	addAvoid(school.Phone and school.Phone.Position, 5)
	addAvoid(school.FrontDoor, 8)

	local folder = Instance.new("Folder")
	folder.Name = "CreatorProps"
	corridor(folder)
	local built = school.Model:FindFirstChild("Props")
	for _, room in CLASSROOMS do
		swapDesks(folder, built and built:FindFirstChild(room.id))
		classroom(folder, room)
	end
	deskClutter(folder)
	gym(folder)
	library(folder)
	cafeteria(folder)
	restroom(folder)
	music(folder)
	office(folder)
	generator(folder)
	entrance(folder)
	knockables(folder) -- (last, so every prop before it lands where it always has)
	folder.Parent = root
	inSchool = false
end

-- Woods -----------------------------------------------------------------------------------

local function onGround(x: number, z: number, deg: number, sink: number?): CFrame
	return CFrame.new(x, groundY(x, z) - (sink or 0.15), z) * CFrame.Angles(0, math.rad(deg), 0)
end

-- `local` offsets relative to a landmark base CFrame (yaw only), dropped onto the terrain.
local function near(base: CFrame, lx: number, lz: number, deg: number, sink: number?): CFrame
	local p = base * Vector3.new(lx, 0, lz)
	local yaw = select(2, base:ToEulerAnglesYXZ())
	return CFrame.new(p.X, groundY(p.X, p.Z) - (sink or 0.15), p.Z) * CFrame.Angles(0, yaw + math.rad(deg), 0)
end

-- The same spot for something loose (kickable): on the highest ground under it, never sunk in.
local function nearTop(base: CFrame, lx: number, lz: number, deg: number): CFrame
	local p = base * Vector3.new(lx, 0, lz)
	local yaw = select(2, base:ToEulerAnglesYXZ())
	return CFrame.new(p.X, groundTop(p.X, p.Z), p.Z) * CFrame.Angles(0, yaw + math.rad(deg), 0)
end

-- Yaw (degrees) that turns a prop at (x, z) to face (tx, tz).
local function faceTo(x: number, z: number, tx: number, tz: number): number
	return math.deg(math.atan2(-(tx - x), -(tz - z)))
end

local function populateWoods(woods, root: Instance)
	local trails = woods.Trails or TRAILS
	for _, s in woods.Spawns or {} do
		addAvoid(s.Position, 3.5)
	end
	-- Landmark furniture and the gameplay anchors stay clear of props.
	for _, c in woods.Containers or {} do
		addAvoid(c.part.Position, 3)
	end
	for _, n in woods.Notes or {} do
		addAvoid(n.part.Position, 2.5)
	end
	if woods.JanitorShed then
		addAvoid(woods.JanitorShed.Center, 12)
	end
	if woods.NoticeBoard then
		addAvoid(woods.NoticeBoard.Position, 5)
	end
	if woods.Hatch then
		addAvoid(woods.Hatch.part.Position, 6)
	end
	for _, b in woods.BoltSpawns or {} do
		addAvoid(b.CFrame.Position, 4)
	end
	addAvoid(woods.Gate and woods.Gate.Position, 14)
	for _, p in woods.OutsidePatrol or {} do
		addAvoid(p, 3)
	end
	-- Hiding places (a thicket's leaves don't collide, so the overlap test can't see them) and the
	-- ground you step out onto.
	for _, z in woods.HideZones or {} do
		addAvoid(z.p, z.r)
		addAvoid(z.exit, 2.5)
	end

	local folder = Instance.new("Folder")
	folder.Name = "CreatorProps"

	-- (The Creator Store "TURN BACK" WoodSign is no longer placed anywhere: cheesy, off-vibe.)
	-- Crash site: what spilled out of the car.
	local crash = CFrame.new(-194, 0, -320) * CFrame.Angles(0, math.rad(-20), 0)
	place("Cooler", near(crash, 5.5, 3, 70), folder, { tip = "side" })
	place("Backpack", near(crash, -5, 5, 30), folder, { tip = "side" })

	-- Shed: crates, drums, firewood and a dead car out back.
	local shed = CFrame.new(230, 0, -300) * CFrame.Angles(0, math.rad(15), 0)
	local crate = place("Crate", near(shed, -10.5, 2, 0), folder)
	if crate then
		place("Crate", crate:GetPivot() * CFrame.new(0.2, 3, -0.1) * CFrame.Angles(0, 0.3, 0), folder, {
			force = true,
			overlap = false,
		})
	end
	place("Crate", near(shed, -10, -3.5, 25), folder)
	place("RustyDrum", near(shed, 9.5, -2, 0), folder)
	place("RustyBarrel", near(shed, 11.8, 2.5, 0), folder, { tip = "side" })
	place("LogPile", near(shed, 2, 10, 0), folder)
	place("OldCar", near(shed, 22, 4, 100), folder)

	-- Campsite: a proper tent, folding chairs round the dead fire, a cooler and firewood.
	local camp = CFrame.new(-330, 0, -60)
	place("Tent", near(camp, -11, 9, 200), folder)
	place("CollapsedTent", near(camp, 11, 10, 160), folder)
	-- (Loose: walk into one in the dark and it goes over with a clatter.)
	place("CampChair", nearTop(camp, -7, 1.5, faceTo(-7, 1.5, 0, 0)), folder, { loose = true })
	place("CampChair", nearTop(camp, 2, -9.5, faceTo(2, -9.5, 0, 0)), folder, { tip = "back", loose = true })
	place("Cooler", near(camp, 8.5, -7, 20), folder)
	place("LogPile", near(camp, -12, -7, 10), folder)
	place("WoodBarrel", near(camp, -14, 1, 0), folder)

	-- Bus: wreckage and junk around the stranded school bus.
	local bus = CFrame.new(320, 0, 80) * CFrame.Angles(0, math.rad(35), 0)
	place("WreckedCar", near(bus, 15, 10, 15), folder)
	place("RustyDrum", near(bus, 8, -12, 0), folder)
	place("RustyDrum", near(bus, 9.5, -9.5, 0), folder, { tip = "side" })
	place("Crate", near(bus, 8, 20, 30), folder)
	-- (On the far side from the bus door and its lost property box: a prompt of its own.)
	place("Backpack", near(bus, 7, 3, 0), folder, { tip = "side" })

	-- Well: a broken fence ring and a water barrel.
	local well = CFrame.new(-280, 0, 230)
	place("WoodBarrel", near(well, 5.5, -4, 0), folder)
	place("BrokenFence", near(well, 12, -10, 0), folder)
	place("Fence", near(well, -10, -9, -45), folder)
	place("Fence", near(well, 10, 9, 135), folder)
	place("Crate", near(well, -7.5, -5, 20), folder)

	-- Graveyard: older headstones outside the railing, a fallen fence by the gap.
	local grave = CFrame.new(-60, 0, 290)
	for i = 0, 5 do
		local x = -26 + i * 3.6 + rand(-0.6, 0.6)
		place(
			if i % 2 == 0 then "Gravestone" else "GravestoneRIP",
			near(grave, x, 19 + rand(-1, 1), rand(-10, 10), 0.4),
			folder
		)
	end
	for i = 0, 3 do
		place(
			if i % 2 == 0 then "GravestoneRIP" else "Gravestone",
			near(grave, 26 + rand(-1, 1), -8 + i * 5, -90 + rand(-12, 12), 0.4),
			folder
		)
	end
	place("BrokenFence", near(grave, -12, -19, 0), folder)

	-- Along the trails: signs, fence remnants, crates and drums a few studs off the mud.
	local junk = { "BrokenFence", "Crate", "RustyDrum", "RustyBarrel", "LogPile", "Fence", "WoodBarrel" }
	for _, t in trails do
		local a, b = t[1], t[2]
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local normal = Vector3.new(-dir.Z, 0, dir.X)
		local n = math.max(1, math.floor(len / 60))
		for k = 1, n do
			local along = a + dir * (len * (k - 0.5) / n + rand(-8, 8))
			local p = along + normal * (if rng:NextNumber() < 0.5 then 1 else -1) * rand(8, 11)
			local yaw = math.deg(math.atan2(-dir.X, -dir.Z)) + rand(-30, 30)
			local name = junk[rng:NextInteger(1, #junk)]
			local ok = true
			for _, tt in trails do
				if distToSegment(p, tt[1], tt[2]) < 6.5 then
					ok = false
				end
			end
			if ok and math.abs(p.Z - ROAD_Z) > 20 then
				place(name, onGround(p.X, p.Z, yaw), folder, {
					tip = if (name == "RustyDrum" or name == "RustyBarrel") and rng:NextNumber() < 0.4
						then "side"
						else nil,
				})
			end
		end
	end
	-- The newer landmarks (positions from Woods.Landmarks).
	local lm = woods.Landmarks or {}
	if lm.Shrine then
		-- Toys heaped round the shrine tree, left by somebody who still visits.
		local sh = lm.Shrine
		for i, name in { "TeddyBear", "ToyBlocks", "RockingHorse", "TeddyBear", "ToyBlocks", "TeddyBear" } do
			local a = math.rad(-120 + i * 34)
			place(
				name,
				near(sh, math.cos(a) * 6.2, math.sin(a) * 6.2, faceTo(math.cos(a), math.sin(a), 0, 0)),
				folder,
				{
					tip = if i == 4 then "side" else nil,
				}
			)
		end
	end
	if lm.Playground then
		local pg = lm.Playground
		place("TeddyBear", near(pg, -11, 9.5, 160), folder, { tip = "side" })
		-- (Away from the sandbox and the lost & found, so neither's prompt fights it.)
		place("Backpack", near(pg, -19, 3, 40), folder, { tip = "side" })
		place("Crate", near(pg, 20, 10, 15), folder)
		place("BrokenFence", near(pg, -24, -4, 80), folder)
		place("Fence", near(pg, -22, 12, 100), folder)
	end
	if lm.Cabin then
		local cb = lm.Cabin
		place("LogPile", near(cb, -4, 12, 0), folder)
		place("RustyBarrel", near(cb, 12, -6, 0), folder, { tip = "side" })
		place("Crate", near(cb, 12.5, 4, 20), folder)
	end
	if lm.Tower then
		local tw = lm.Tower
		place("Crate", near(tw, -8.5, 2, 10), folder)
		place("RustyDrum", near(tw, 8.5, -3, 0), folder)
	end
	if lm.Blind then
		local bl = lm.Blind
		place("Cooler", near(bl, 4, -1, 60), folder)
		place("LogPile", near(bl, -6, 4, 30), folder)
	end
	-- A dead car on the shoulder of the road, well clear of where the rescue arrives.
	place("WreckedCar", onGround(-292, ROAD_Z + 24, 75), folder)
	-- The yard (Map/Woods yardProps): a bin between the two benches by the front path, there to
	-- be sent rolling by somebody in a hurry.
	place("WasteBasket", CFrame.new(38, groundTop(38, -100.8), -100.8), folder, { loose = true })

	folder.Parent = root
end

-- Lobby -----------------------------------------------------------------------------------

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
	table.clear(desks)
	table.clear(fuses)
	table.clear(avoid)
	table.clear(solids)
	local t0 = os.clock()
	if map.School and map.School.Model then
		populateSchool(map.School, map.School.Model)
	end
	table.clear(avoid)
	table.clear(solids)
	if map.Woods and map.Woods.Model then
		populateWoods(map.Woods, map.Woods.Model)
	end
	table.clear(avoid)
	table.clear(solids)
	if map.Lobby and map.Lobby.Model then
		populateLobby(map.Lobby, map.Lobby.Model)
	end
	table.clear(avoid)
	table.clear(solids)
	local loose = #CollectionService:GetTagged(Props.LOOSE_TAG)
	print(
		string.format(
			"[Props] placed Creator Store props in %.2fs (%d parts, %d you can knock over)",
			os.clock() - t0,
			added,
			loose
		)
	)
end

return Props
