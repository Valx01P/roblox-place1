-- ModuleScript → Server.Nights.Career.BrawlNuke
-- The town brawl's nuke (Shared.BrawlNuke: the switch, the two squares, every number, and what it
-- is, in full). This part is whose it is, the click, the fall's clock, and what happens when the
-- bomb's nose is at the ground. Only listed in Career's PARTS while the switch and the brawl are
-- on.
--
--   • Whose: the player attribute N.Attr is true on a fighter who still has theirs, N.SpentAttr
--     on one who's used it (`spent`, by UserId, for this brawl: a fall, or leaving and coming
--     back, gives none back). Both go with the brawl's own "Brawl" attribute.
--   • The click (Items.registerUse on the square): spent, and a bomb is on its way down over the
--     middle of the town (`falling`: who dropped it, the ground under it, when it left and when
--     it lands, by the server's clock). Everyone is told who dropped it. Nothing is made here:
--     the clients draw it off those two times. One at a time: a click while one is falling does
--     nothing and spends nothing. While it falls the town's buildings are looked over a few a
--     second (Career/Demolish.raze's look), so nothing is indexed at the blast itself.
--   • The ground (`land`): if the match is still on, Career/Brawl.fellAll fells every fighter
--     (each of the others a kill for whoever dropped it, their own fall a death; if those kills
--     win the match the truck goes home N.Encore seconds later, not at once, so the blast is
--     seen), every turret is broken, the clients are told ("boom"), and the town is broken as
--     the shockwave reaches each thing, nearest first (`breakTown`, a few milliseconds a frame at
--     the most):
--       - a building: N.Debris parts of the face that met the wave thrown the way the wave's
--         going (Career/Demolish.blast), then the rest of it hidden down to its floor
--         (Demolish.raze, N.Chunk parts a frame);
--       - a lamp post, mailbox, sign, bin, barrel or crate that isn't part of a building: knocked
--         down as a car at speed knocks it (Career/Ram.knock);
--       - a car, a pump, a helicopter (server/Gun.cars): blown (Gun.carHit);
--       - a tree in town, and a power pole: laid flat, pointing away from the blast (here: the
--         game had no way to fell one), and stood up again when the brawl ends, should the town
--         not be rebuilt;
--       - what else stands (`scrub`: a hedge, a bush, the field's fence and bales, the farm's
--         lean-to, the park's benches, swings and fountain, the wires): hidden (Demolish.hide),
--         a patch of the town at a time.
--     What stays: the ground, the roads and the railway, floors and foundations, rocks, stumps
--     and fallen logs, what's lower than STAND, the mopeds (nothing in the game breaks one), the
--     truck, base camp and everything outside the town's bounds.
--   • The brawl ending (clear, stop, the next start) stops all of it and tells the clients.
--
-- To the clients (Net.Event, kind N.Event; client Career/BrawlNuke draws it):
--   "drop", id, who?, ground, left (server time), lands (server time)
--   "boom", id, ground, when (server time)
--   "clear"
--
-- Studio: `night career nuke [numbers | drop [seconds] | use | give | last | cancel]` (at the foot).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Nuke = require(ReplicatedStorage.Shared.BrawlNuke)

local BrawlNuke = {}

local N: any = Nuke.N
local EVENT: string = N.Event
local PROP_TAG = "CareerBreakProp" -- (Neighborhood/Parts.PROP_TAG: what Career/Ram knocks down)
-- (What's laid flat: a tree that's a model, and the farm's power poles.)
local TREES = {
	Pine = true,
	Spruce = true,
	DeadTree = true,
	Sapling = true,
	Gnarled = true,
	Snag = true,
	PowerPole = true,
}
local GREEN = { Bush = true, Hedge = true } -- (a part of one of these, wherever it grows, goes)
-- (What's left where it is: by its own name or by what it's a part of.)
-- (Boundary: the unseen walls round the town.)
local STAYS = {
	Rock = true,
	Stump = true,
	FallenLog = true,
	Log = true,
	Tie = true,
	RailLine = true,
	Boundary = true,
}
local STAND = 2.5 -- studs over the ground: what stands no higher than this is left
local PATCH = 48 -- studs: what else stands goes a patch this wide at a time
local SAID = Color3.fromRGB(255, 196, 96)
local LOOK_GAP = 0.25 -- seconds between two buildings looked over while it falls
local GROVE = 12 -- studs: a part of the woods belongs to the tree whose foot is this near, at the most
local FOOT = 7 -- studs: two feet nearer than this are one tree

local Game: any = nil
local out: any = nil
local ctx: any = nil
local gs = Net.gameState()
local rng = Random.new()
local inited = false
local job = 0 -- (a brawl's: what's falling or breaking belongs to one)
local seq = 0
local falling: any = nil -- { id, by, name, ground, t0, landAt, job, plan }
local breaking: RBXScriptConnection? = nil
local spent: { [number]: boolean } = {} -- UserId → used theirs this brawl
local laid: { [Model]: CFrame } = {} -- every tree laid flat, as it stood
local stood: { [BasePart]: CFrame } = {} -- ...and every part of a tree of the woods, which is no model
local last: any = nil -- (the debug command's: what the last one did)
local dropped = 0

-- Helpers ----------------------------------------------------------------------------------------------

local function running(): boolean
	return gs:GetAttribute("CareerBrawl") == true and gs:GetAttribute("CareerPhase") == "Heist"
end

-- Career/Brawl while a brawl is on.
local function brawl(): any?
	local Br = Game and Game.Brawl
	return if Br and Br.on() then Br else nil
end

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function set(p: Player, attr: string, value: any)
	if p:GetAttribute(attr) ~= value then
		p:SetAttribute(attr, value)
	end
end

local function tell(...: any)
	Net.Event:FireAllClients(EVENT, ...)
end

-- The town's bounds on the ground (Neighborhood's out.Bounds): base camp is outside them.
local function inTown(p: Vector3): boolean
	local b = out and out.Bounds
	if typeof(b) ~= "table" or typeof(b.min) ~= "Vector3" or typeof(b.max) ~= "Vector3" then
		return true
	end
	return p.X >= b.min.X and p.X <= b.max.X and p.Z >= b.min.Z and p.Z <= b.max.Z
end

-- Where it comes down: the middle of the town, on the ground itself (whatever's built there).
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
local function groundZero(): Vector3
	local g = if out and typeof(out.Ground) == "number" then out.Ground else 2
	local b = out and out.Bounds
	local mid: Vector3
	if typeof(b) == "table" and typeof(b.min) == "Vector3" and typeof(b.max) == "Vector3" then
		mid = (b.min + b.max) / 2
	else
		local root = ctx and ctx.root
		local hood = root and root:FindFirstChild("Neighborhood")
		mid = if hood and hood:IsA("Model") then hood:GetPivot().Position else Vector3.new(0, g, 0)
	end
	groundParams.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(mid.X, g + 400, mid.Z), Vector3.new(0, -800, 0), groundParams)
	return Vector3.new(mid.X, if hit then hit.Position.Y else g, mid.Z)
end

-- Whose it is ------------------------------------------------------------------------------------------

local Look = {}

-- The thing in the hand: a yellow box with a black band at each end, a big red button on a dark
-- collar, and an aerial with a lit tip. (In the prop's own frame: up +Y, out past the fingers -Z.)
function Look.button(piece: (string, Vector3, CFrame, Color3, Enum.Material, Enum.PartType?) -> any)
	local smooth, metal = Enum.Material.SmoothPlastic, Enum.Material.Metal
	local cyl = Enum.PartType.Cylinder
	local up = CFrame.Angles(0, 0, math.rad(90))
	local yellow = Color3.fromRGB(238, 190, 44)
	local black = Color3.fromRGB(28, 28, 30)
	piece("Box", Vector3.new(0.62, 0.3, 0.92), CFrame.new(0, 0, 0), yellow, smooth)
	piece("Band", Vector3.new(0.64, 0.32, 0.14), CFrame.new(0, 0, -0.32), black, smooth)
	piece("Band", Vector3.new(0.64, 0.32, 0.14), CFrame.new(0, 0, 0.32), black, smooth)
	piece("Collar", Vector3.new(0.08, 0.52, 0.52), CFrame.new(0, 0.18, -0.02) * up, black, metal, cyl)
	piece(
		"Button",
		Vector3.new(0.2, 0.4, 0.4),
		CFrame.new(0, 0.3, -0.02) * up,
		Color3.fromRGB(214, 40, 34),
		smooth,
		cyl
	)
	piece(
		"Aerial",
		Vector3.new(0.8, 0.05, 0.05),
		CFrame.new(0.22, 0.54, 0.36) * up,
		Color3.fromRGB(150, 152, 158),
		metal,
		cyl
	)
	piece(
		"Tip",
		Vector3.new(0.12, 0.12, 0.12),
		CFrame.new(0.22, 0.97, 0.36),
		Color3.fromRGB(255, 70, 50),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
end

local function handOf(character: Model): (BasePart?, boolean)
	local h = character:FindFirstChildOfClass("Humanoid")
	local isR6 = h ~= nil and h.RigType == Enum.HumanoidRigType.R6
	local hand = character:FindFirstChild(if isR6 then "Right Arm" else "RightHand")
	return (if hand and hand:IsA("BasePart") then hand else nil), isR6
end

-- The button in a fighter's hand while the square is theirs (client/Avatar shows the held thing
-- only). In the palm, as the turrets' squares are.
local function hold(character: Model, hand: BasePart, isR6: boolean)
	local owner = Players:GetPlayerFromCharacter(character)
	if not owner or owner:GetAttribute(N.Attr) ~= true or character:FindFirstChild("Held" .. N.Item) then
		return
	end
	local frame = (if isR6 then CFrame.new(0, -1.25, -0.35) else CFrame.new(0, -0.45, -0.3))
		* CFrame.Angles(math.rad(-90), 0, 0)
	local _, piece = Game.Items.prop(character, N.Item, hand, frame)
	Look.button(piece)
end

local function dress(p: Player)
	local c = p.Character
	if not c then
		return
	end
	if p:GetAttribute(N.Attr) == true then
		local hand, isR6 = handOf(c)
		if hand then
			local ok, err = pcall(hold, c, hand, isR6)
			if not ok then
				warn("[Career/BrawlNuke] the button in hand failed:", err)
			end
		end
	else
		local held = c:FindFirstChild("Held" .. N.Item)
		if held then
			held:Destroy()
		end
	end
end

-- Theirs while the brawl has `p` and they haven't used it; the used square from then on.
local function lend(p: Player)
	local fighter = p:GetAttribute(N.Fighter) == true
	local used = spent[p.UserId] == true
	set(p, N.Attr, if fighter and not used then true else nil)
	set(p, N.SpentAttr, if fighter and used then true else nil)
end

local function watch(p: Player)
	p:GetAttributeChangedSignal(N.Fighter):Connect(function()
		lend(p)
	end)
	p:GetAttributeChangedSignal(N.Attr):Connect(function()
		dress(p)
	end)
	lend(p)
end

-- A small still bomb for the hotbar square's picture (client UI/ItemView: an item's model lies
-- along -Z, so it's laid nose that way).
local function publish()
	local folder = ReplicatedStorage:FindFirstChild("ItemModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ItemModels"
		folder.Parent = ReplicatedStorage
	end
	if folder:FindFirstChild(N.Item) then
		return
	end
	local m = Instance.new("Model")
	m.Name = N.Item
	local parts, frames = Nuke.build(2, m)
	local lie = CFrame.Angles(math.rad(90), 0, 0)
	for i, p in parts do
		p.CFrame = lie * frames[i]
	end
	m.Parent = folder
end

-- The town, listed -------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- The woods' trees (Neighborhood's Woods.Trees): their parts lie loose in one folder, no model
-- round a tree (its trunk, its foliage, its unseen collider, a sapling's stem and twigs). Sorted
-- back into trees by where they stand: a foot is a collider, or a trunk or stem with no foot
-- within FOOT studs of it, and every part is the tree's whose foot is nearest, within GROVE.
local function grove(folder: Instance): { { base: Vector3, parts: { BasePart } } }
	local trees: { { base: Vector3, parts: { BasePart } } } = {}
	local grid: { [string]: { any } } = {}
	local function nearest(p: Vector3, reach: number): any?
		local cx, cz = math.floor(p.X / GROVE), math.floor(p.Z / GROVE)
		local best, bestD = nil, reach
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, t in grid[(cx + dx) .. ":" .. (cz + dz)] or {} do
					local d = math.sqrt((t.base.X - p.X) ^ 2 + (t.base.Z - p.Z) ^ 2)
					if d < bestD then
						best, bestD = t, d
					end
				end
			end
		end
		return best
	end
	local kids = folder:GetChildren()
	groundParams.FilterDescendantsInstances = { workspace.Terrain }
	for _, name in { "Collider", "Trunk", "Stem" } do
		for _, c in kids do
			if c:IsA("BasePart") and c.Name == name and not nearest(c.Position, FOOT) then
				local p = c.Position
				local hit = workspace:Raycast(p + Vector3.new(0, 60, 0), Vector3.new(0, -200, 0), groundParams)
				local t = { base = if hit then hit.Position else p - Vector3.new(0, c.Size.Y / 2, 0), parts = {} }
				table.insert(trees, t)
				local key = math.floor(p.X / GROVE) .. ":" .. math.floor(p.Z / GROVE)
				grid[key] = grid[key] or {}
				table.insert(grid[key], t)
			end
		end
	end
	for _, c in kids do
		if c:IsA("BasePart") then
			local t = nearest(c.Position, GROVE)
			if t then
				table.insert(t.parts, c)
			end
		end
	end
	return trees
end

-- Everything that stands still and is there to break, each with the second the shockwave reaches
-- it: the buildings, the trees, the street's furniture that's no part of a building, and what
-- else stands (a "scrub": a patch of hedges, fence, sheds and benches). `rest`: called between one
-- place and the next (the whole of it at once is some 25 ms: the fall has the time to spread it).
local function listTown(ground: Vector3, rest: (() -> ())?): { any }
	local jobs: { any } = {}
	local root = ctx and ctx.root
	if not root or not root.Parent then
		return jobs
	end
	local hood = root:FindFirstChild("Neighborhood")
	local houses = hood and hood:FindFirstChild("Houses")
	local marks = root:FindFirstChild("Landmarks")
	local function gap(p: Vector3): number
		return flat(p - ground).Magnitude
	end
	local built: { Instance } = {}
	if houses then
		table.insert(built, houses)
	end
	if marks then
		table.insert(built, marks)
	end
	for _, src in built do
		for _, m in src:GetChildren() do
			if m:IsA("Model") then
				local cf, size = Nuke.boxOf(m)
				local d = math.max(0, gap(cf.Position) - math.min(size.X, size.Z) / 2)
				table.insert(jobs, { kind = "building", at = d / N.Wave, model = m, cf = cf, size = size })
			end
		end
	end
	-- The rest of it, a place at a time: a tree (a model) is laid; in a building's own model only
	-- what's green is looked for (Demolish.raze has the rest); out in the open, all that stands.
	local G = if out and typeof(out.Ground) == "number" then out.Ground else ground.Y
	local patches: { [string]: any } = {}
	local owned: { [Instance]: boolean } = {}
	local function add(d: BasePart)
		local p = d.Position
		local g = gap(p)
		if g > N.Reach or not inTown(p) then
			return
		end
		local key = math.floor(p.X / PATCH) .. ":" .. math.floor(p.Z / PATCH)
		local j = patches[key]
		if not j then
			j = { kind = "scrub", at = g / N.Wave, parts = {} }
			patches[key] = j
			table.insert(jobs, j)
		end
		j.at = math.min(j.at, g / N.Wave)
		table.insert(j.parts, d)
	end
	-- Is `d` (under `src`) something that stands in the open and is nobody else's to break?
	local function stands(d: BasePart, src: Instance): boolean
		local cf, size = d.CFrame, d.Size / 2
		local high = cf.Position.Y
			+ math.abs(cf.RightVector.Y) * size.X
			+ math.abs(cf.UpVector.Y) * size.Y
			+ math.abs(cf.LookVector.Y) * size.Z
		if high < G + STAND or STAYS[d.Name] then
			return false
		end
		local x: Instance? = d.Parent
		while x and x ~= src do
			local no = owned[x]
			if no == nil then
				no = STAYS[x.Name] == true
					or TREES[x.Name] == true
					or (x:IsA("Model") and CollectionService:HasTag(x, PROP_TAG))
				owned[x] = no
			end
			if no then
				return false
			end
			x = x.Parent
		end
		return true
	end
	local function visit(src: Instance?, open: boolean)
		if not src then
			return
		end
		if rest then
			rest()
		end
		for _, d in src:GetDescendants() do
			if d:IsA("Model") then
				if TREES[d.Name] then
					local p = d:GetPivot().Position
					local g = gap(p)
					if g <= N.Reach and inTown(p) then
						table.insert(jobs, { kind = "tree", at = g / N.Wave, model = d })
					end
				end
			elseif d:IsA("BasePart") then
				-- (Out in the open the unseen go too: what a bench is stood on by, what a fountain
				-- sprays from.)
				local parent = d.Parent
				local green = d.Transparency < 0.98
					and (d.Name == "Hedge" or (parent ~= nil and GREEN[parent.Name] == true))
				if green or (open and stands(d, src)) then
					add(d)
				end
			end
		end
	end
	local woods = hood and hood:FindFirstChild("Woods")
	visit(houses, false)
	visit(marks, false)
	visit(hood and hood:FindFirstChild("Park"), true)
	visit(hood and hood:FindFirstChild("Extras"), true)
	visit(woods and woods:FindFirstChild("Floor"), true)
	local stand = woods and woods:FindFirstChild("Trees")
	if stand then
		if rest then
			rest()
		end
		for _, t in grove(stand) do
			local g = gap(t.base)
			if #t.parts > 0 and g <= N.Reach and inTown(t.base) then
				table.insert(jobs, { kind = "grove", at = g / N.Wave, base = t.base, parts = t.parts })
			end
		end
	end
	for _, m in CollectionService:GetTagged(PROP_TAG) do
		if
			m:IsA("Model")
			and m:IsDescendantOf(root)
			and not (houses and m:IsDescendantOf(houses))
			and not (marks and m:IsDescendantOf(marks))
		then
			local part = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
			if part and inTown(part.Position) then
				table.insert(jobs, { kind = "prop", at = gap(part.Position) / N.Wave, model = m, part = part })
			end
		end
	end
	return jobs
end

-- ...and what doesn't stand still: every car, pump and helicopter, where it is now.
local function listCars(jobs: { any }, ground: Vector3)
	local Gun = Game and Game.Gun
	if not Gun or typeof(Gun.cars) ~= "function" then
		return
	end
	for _, m in Gun.cars() do
		local part = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
		if part and inTown(part.Position) then
			local g = flat(part.Position - ground).Magnitude
			table.insert(jobs, { kind = "car", at = g / N.Wave, model = m, part = part })
		end
	end
end

-- What lays a tree standing on `base` flat on the ground, its top away from the blast (a little
-- either way, and not quite level).
local function felling(base: Vector3, ground: Vector3): CFrame
	local away = flat(base - ground)
	away = if away.Magnitude > 1 then away.Unit else Vector3.xAxis
	-- (Round the level line square to `away`, up × away: the top comes down the way `away` points.)
	local over = CFrame.fromAxisAngle(Vector3.new(away.Z, 0, -away.X), math.rad(rng:NextNumber(80, 87)))
	local aside = CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0)
	return CFrame.new(base + Vector3.new(0, 0.7, 0)) * aside * over * CFrame.new(-base)
end

-- A tree that's a model (a yard's, the park's, the farm's)...
local function lay(model: Model, ground: Vector3): boolean
	if laid[model] or not model.Parent then
		return false
	end
	local pivot = model:GetPivot()
	local cf, size = model:GetBoundingBox()
	-- (Its foot: the bottom of its box as the world sees it. A sapling's own "up" lies along its stem.)
	local half = math.abs(cf.RightVector.Y) * size.X / 2
		+ math.abs(cf.UpVector.Y) * size.Y / 2
		+ math.abs(cf.LookVector.Y) * size.Z / 2
	local base = cf.Position - Vector3.new(0, half, 0)
	laid[model] = pivot
	model:PivotTo(felling(base, ground) * pivot)
	return true
end

-- ...and one of the woods', which is its parts.
local function layGrove(base: Vector3, parts: { BasePart }, ground: Vector3): boolean
	local turn = felling(base, ground)
	local list: { BasePart } = {}
	local to: { CFrame } = {}
	for _, p in parts do
		if p.Parent and not stood[p] then
			stood[p] = p.CFrame
			table.insert(list, p)
			table.insert(to, turn * p.CFrame)
		end
	end
	if #list > 0 then
		workspace:BulkMoveTo(list, to, Enum.BulkMoveMode.FireCFrameChanged)
	end
	return #list > 0
end

local function standTrees()
	for model, pivot in laid do
		if model.Parent then
			model:PivotTo(pivot)
		end
	end
	table.clear(laid)
	local list: { BasePart } = {}
	local to: { CFrame } = {}
	for p, cf in stood do
		if p.Parent then
			table.insert(list, p)
			table.insert(to, cf)
		end
	end
	table.clear(stood)
	if #list > 0 then
		workspace:BulkMoveTo(list, to, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- The ground -------------------------------------------------------------------------------------------

-- The town broken as the shockwave reaches each thing: N.Budget seconds of a frame at the most.
-- (`only`: the debug command's, the kinds to break and no others.)
local function breakTown(f: any, rec: any, only: { [string]: boolean }?)
	local jobs: { any } = f.plan or listTown(f.ground)
	listCars(jobs, f.ground)
	if only then
		local kept = {}
		for _, j in jobs do
			if only[j.kind] or (j.kind == "building" and only.raze) then
				table.insert(kept, j)
			end
		end
		jobs = kept
	end
	-- (Nothing later than the wave's own reach, whatever a job's place says: one that never came
	-- due would keep this running, and the last of it, till the brawl's end.)
	local latest = N.Reach / N.Wave
	for _, j in jobs do
		if not (j.at <= latest) then
			j.at = latest
		end
	end
	table.sort(jobs, function(a: any, b: any)
		return a.at < b.at
	end)
	local Demolish = sibling("Demolish")
	local Ram = sibling("Ram")
	local Gun = Game and Game.Gun
	-- (What Career/Ram asks of whatever ran into the thing: where it is. The blast's middle.)
	local from = Instance.new("Model")
	from.WorldPivot = CFrame.new(f.ground)
	local going: { any } = {} -- buildings part hidden
	local i = 1
	local mine = job
	local t0 = os.clock()
	if breaking then
		breaking:Disconnect()
	end
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt: number)
		-- (The server's whole frame while this goes on, whatever it was spent on.)
		rec.Steps += 1
		rec.StepMs += dt * 1000
		rec.SlowStep = math.max(rec.SlowStep, dt * 1000)
		if job ~= mine or not running() then
			conn:Disconnect()
			if breaking == conn then
				breaking = nil
			end
			return
		end
		local began = os.clock()
		local elapsed = began - t0
		local did = "nothing" -- (the last thing this frame did: what a slow frame is put down to)
		while #going > 0 and os.clock() - began < N.Budget do
			local b = going[1]
			did = "building's hiding"
			local ok, n, left = false, 0, 0
			if Demolish and typeof(Demolish.raze) == "function" then
				ok, n, left = pcall(Demolish.raze, b.model, N.Chunk)
			end
			if ok and typeof(n) == "number" then
				rec.Hidden += n
			elseif not ok and Demolish then
				warn("[Career/BrawlNuke] a building's hiding failed:", n)
			end
			if not ok or typeof(left) ~= "number" or left <= 0 then
				table.remove(going, 1)
				rec.Buildings += 1
			end
		end
		local felled = 0
		while i <= #jobs and jobs[i].at <= elapsed and os.clock() - began < N.Budget do
			local j = jobs[i]
			if j.kind == "tree" or j.kind == "grove" then
				-- (A few a frame: the edge of the woods all in one was a frame of 160 ms on the
				-- clients, though it's nothing here. The rest wait for the next.)
				if felled >= N.Trees then
					break
				end
				felled += 1
			end
			i += 1
			if j.kind == "building" then
				if Demolish and typeof(Demolish.blast) == "function" and j.model.Parent then
					-- (From just outside the face that met the wave: what's thrown goes the wave's way.)
					local c: Vector3 = j.cf.Position
					local dir = flat(c - f.ground)
					dir = if dir.Magnitude > 1 then dir.Unit else Vector3.xAxis
					local half = math.min(j.size.X, j.size.Z) / 2
					local pos = c - dir * (half + 6) + Vector3.new(0, j.size.Y * 0.1, 0)
					-- (The debug command's "raze": the hiding alone, nothing thrown.)
					if not only or only.building then
						local ok, n = pcall(Demolish.blast, pos, nil, {
							radius = N.DebrisReach,
							cap = N.Debris,
							force = 2,
							volume = 0.6,
						})
						if ok and typeof(n) == "number" then
							rec.Thrown += n
						elseif not ok then
							warn("[Career/BrawlNuke] a building's blast failed:", n)
						end
					end
					table.insert(going, j)
				end
			elseif j.kind == "prop" then
				if Ram and typeof(Ram.knock) == "function" and j.part.Parent then
					local dir = flat(j.part.Position - f.ground)
					dir = if dir.Magnitude > 1 then dir.Unit else Vector3.xAxis
					local ok, err = pcall(Ram.knock, j.part, from, dir * N.Knock, j.part.Position, 1, nil)
					if ok then
						rec.Props += 1
					else
						warn("[Career/BrawlNuke] a knock failed:", err)
					end
				end
			elseif j.kind == "car" then
				if Gun and typeof(Gun.carHit) == "function" and j.part.Parent then
					local ok, err = pcall(Gun.carHit, j.part, N.CarDamage, nil)
					if ok then
						rec.Cars += 1
					else
						warn("[Career/BrawlNuke] a car's blast failed:", err)
					end
				end
			elseif j.kind == "scrub" then
				if Demolish and typeof(Demolish.hide) == "function" then
					local ok, n = pcall(Demolish.hide, j.parts)
					if ok and typeof(n) == "number" then
						rec.Scrub += n
					elseif not ok then
						warn("[Career/BrawlNuke] a patch's hiding failed:", n)
					end
				end
			elseif j.kind == "tree" or j.kind == "grove" then
				local ok, err
				if j.kind == "tree" then
					ok, err = pcall(lay, j.model, f.ground)
				else
					ok, err = pcall(layGrove, j.base, j.parts, f.ground)
				end
				if not ok then
					warn("[Career/BrawlNuke] a tree's fall failed:", err)
				elseif err == true then
					rec.Trees += 1
				end
			end
			did = j.kind
		end
		local ms = (os.clock() - began) * 1000
		rec.Frames += 1
		rec.Ms += ms
		if ms > rec.WorstMs then
			rec.WorstMs = ms
			rec.WorstWas = did
		end
		if i > #jobs and #going == 0 then
			-- What a broken door leaves on its hinges (Career/Tools' "DoorWreck": a stub, which no
			-- house holds up now) goes too.
			local wrecks = ctx and ctx.root and ctx.root:FindFirstChild("CareerDebris")
			if wrecks and Demolish and typeof(Demolish.hide) == "function" then
				local stubs: { BasePart } = {}
				for _, d in wrecks:GetDescendants() do
					if d:IsA("BasePart") and d.Name == "Stub" and d.Anchored then
						table.insert(stubs, d)
					end
				end
				pcall(Demolish.hide, stubs)
			end
			rec.Took = os.clock() - t0
			from:Destroy()
			conn:Disconnect()
			if breaking == conn then
				breaking = nil
			end
		end
	end)
	breaking = conn
end

local function scoreOf(who: any): (number, number)
	if typeof(who) ~= "Instance" or not who.Parent then
		return 0, 0
	end
	local k, d = who:GetAttribute("BrawlKills"), who:GetAttribute("BrawlDeaths")
	return if typeof(k) == "number" then k else 0, if typeof(d) == "number" then d else 0
end

-- What one did, for the debug command's `last`: filled in as it goes.
local function record(name: string, ground: Vector3, fell: number, late: number): any
	return {
		By = name,
		Ground = ground,
		Fell = fell,
		Late = late,
		Others = {},
		Turrets = 0,
		Buildings = 0,
		Thrown = 0,
		Hidden = 0,
		Props = 0,
		Cars = 0,
		Trees = 0,
		Scrub = 0,
		Steps = 0,
		StepMs = 0,
		SlowStep = 0,
		Frames = 0,
		Ms = 0,
		WorstMs = 0,
		FellMs = 0,
	}
end

-- Its nose is at the ground.
local function land(f: any)
	if falling ~= f then
		return
	end
	falling = nil
	local Br = brawl()
	if f.job ~= job or not running() or not Br or not Br.live() then
		tell("clear") -- (the match ended while it fell: it never lands)
		return
	end
	local by: Player? = if f.by and f.by.Parent then f.by else nil
	local rec = record(f.name, f.ground, f.landAt - f.t0, workspace:GetServerTimeNow() - f.landAt)
	rec.Kills0, rec.Deaths0 = scoreOf(by)
	rec.Goal = gs:GetAttribute("BrawlTarget")
	local t0 = os.clock()
	local fell = Br.fellAll(by, N.Encore)
	for _, who in fell do
		local _, deaths = scoreOf(who.key)
		table.insert(rec.Others, {
			name = who.name,
			own = who.key == by,
			practice = who.practice,
			deaths = deaths,
		})
	end
	rec.Kills1, rec.Deaths1 = scoreOf(by)
	rec.Won = not Br.live()
	-- Every turret, whoever's (nobody's doing: a turret's own owner can't hurt it).
	local things = Br.things
	if things then
		for _, t in things.list(nil) do
			local thing = things.is(t.model) or things.is(t.who)
			if thing then
				local ok, hit = pcall(things.hurt, thing, N.TurretDamage, nil, N.Item)
				if ok and hit then
					rec.Turrets += 1
				end
			end
		end
	end
	rec.FellMs = (os.clock() - t0) * 1000
	last = rec
	tell("boom", f.id, f.ground, workspace:GetServerTimeNow())
	breakTown(f, rec)
end

-- A bomb on its way down, `by`'s (nil: nobody's, the debug command's), `seconds` to the ground.
local function drop(by: Player?, seconds: number?): any
	seq += 1
	dropped += 1
	local now = workspace:GetServerTimeNow()
	local fall = seconds or N.Fall
	local f: any = {
		id = seq,
		by = by,
		name = if by then by.DisplayName else "Nobody",
		ground = groundZero(),
		t0 = now,
		landAt = now + fall,
		job = job,
	}
	falling = f
	tell("drop", f.id, by, f.ground, f.t0, f.landAt)
	Net.Event:FireAllClients("Notify", string.format("%s dropped a nuke. Look up!", f.name), SAID, 6)
	task.delay(fall, land, f)
	-- What's there to break, listed now; and each building looked over while there's time.
	task.spawn(function()
		local plan = listTown(f.ground, task.wait)
		if falling ~= f then
			return
		end
		f.plan = plan
		local Demolish = sibling("Demolish")
		if not Demolish or typeof(Demolish.raze) ~= "function" then
			return
		end
		for _, j in f.plan do
			if falling ~= f then
				return
			elseif j.kind == "building" then
				pcall(Demolish.raze, j.model, 0)
				task.wait(LOOK_GAP)
			end
		end
	end)
	return f
end

-- Items.use's hand-off: `player`'s click with the square in hand.
local function use(player: Player, _look: Vector3)
	local Br = brawl()
	if not running() or not Br or not Br.live() or player:GetAttribute(N.Attr) ~= true then
		return
	end
	if falling then
		Net.Event:FireClient(player, "Notify", "One is already on its way down. Yours is still yours.", SAID)
		return
	end
	spent[player.UserId] = true
	lend(player)
	if typeof(Br.attacked) == "function" then
		Br.attacked(player) -- (the protection they came back with is over: it's an attack)
	end
	-- (The square's gone from their hands: Items.equip puts away what isn't theirs.)
	pcall(Game.Items.equip, player, Game.Items.equipped(player))
	drop(player)
end

-- Nothing falling, nothing breaking, the trees stood up, everybody's back: a brawl's end.
local function reset()
	job += 1
	local was = falling ~= nil or breaking ~= nil
	falling = nil
	if breaking then
		breaking:Disconnect()
		breaking = nil
	end
	standTrees()
	table.clear(spent)
	for _, p in Players:GetPlayers() do
		lend(p)
	end
	if was or dropped > 0 then
		dropped = 0
		tell("clear")
	end
end

-- The part's hooks ---------------------------------------------------------------------------------

function BrawlNuke.start(out_: any?)
	if typeof(out_) == "table" then
		out = out_
	end
	reset()
end

function BrawlNuke.clear()
	reset()
end

function BrawlNuke.stop()
	reset()
end

function BrawlNuke.init(game_: any, out_: any?, ctx_: any?)
	if inited or not Nuke.On then
		return
	end
	inited = true
	Game = game_
	out = out_
	ctx = ctx_
	publish()
	Game.Items.registerUse(N.Item, use)
	Game.Items.registerProp(N.Item, hold)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
end

-- Debug --------------------------------------------------------------------------------------------------
--   night career nuke                  the switch, who has theirs, what's falling
--   night career nuke numbers          every number
--   night career nuke "drop [seconds] [nobody]"  sets one off as yours without spending yours (it
--                                      falls for `seconds`, the row's own if not given), or as
--                                      nobody's: everyone falls and nobody has the kills
--   night career nuke use              as your click with the square in hand: spends yours
--   night career nuke give             gives yours back (the used square becomes NUKE again)
--   night career nuke last             the last one: who fell, what the score did, what was broken
--                                      and what the breaking cost
--   night career nuke cancel           what's falling never lands
--   night career nuke "only <kinds> [seconds]"  the breaking alone, `seconds` from now (3), of the
--                                      kinds named and no others (building, tree, grove, prop,
--                                      car, scrub; commas between; raze: the buildings hidden
--                                      with nothing thrown first; boom: the blast drawn too):
--                                      nobody falls. For measuring what each costs: `last` has it

local function round1(n: number): number
	return math.floor(n * 10 + 0.5) / 10
end

local function debugNumbers(): { string }
	local g = groundZero()
	local t0 = os.clock()
	local jobs = listTown(g)
	local listing = (os.clock() - t0) * 1000
	local count = { building = 0, tree = 0, grove = 0, prop = 0, car = 0, scrub = 0 }
	local far, scrub = 0, 0
	listCars(jobs, g)
	for _, j in jobs do
		count[j.kind] += 1
		far = math.max(far, j.at)
		if j.kind == "scrub" then
			scrub += #j.parts
		end
	end
	return {
		string.format(
			"%s: one a fighter a brawl · a bomb %d studs long and %d across, from %d studs up, %d s to the ground (%.0f studs a second)",
			N.Item,
			N.Long,
			N.Wide,
			N.Height,
			N.Fall,
			N.Height / N.Fall
		),
		string.format(
			"it lands at %.0f, %.1f, %.0f (the middle of the town, on the ground) · the shockwave %d studs a second out to %d",
			g.X,
			g.Y,
			g.Z,
			N.Wave,
			N.Reach
		),
		string.format(
			"there to break now: %d buildings (%d parts of each thrown, the rest hidden %d a frame), %d trees and poles (%d of them the woods'), %d street props, %d cars and pumps, %d parts of hedges, fences and the like in %d patches · the last of them %.1f s after the blast",
			count.building,
			N.Debris,
			N.Chunk,
			count.tree + count.grove,
			count.grove,
			count.prop,
			count.car,
			scrub,
			count.scrub,
			far
		),
		string.format(
			"the fireball %d studs, the cloud %d studs high for %d s · the breaking may take %.0f ms of a frame · listing the town just now took %.1f ms",
			N.Ball,
			N.Cloud,
			N.CloudFor,
			N.Budget * 1000,
			listing
		),
	}
end

local function debugLast(): any
	local r = last
	if not r then
		return "last: none has landed yet"
	end
	local lines = {
		string.format(
			"dropped by %s, %.1f s in the air, landed %.2f s late at %.0f, %.1f, %.0f",
			r.By,
			r.Fell,
			r.Late,
			r.Ground.X,
			r.Ground.Y,
			r.Ground.Z
		),
	}
	local others = 0
	for _, o in r.Others do
		if not o.own then
			others += 1
		end
		table.insert(
			lines,
			string.format(
				"fell: %s%s%s · deaths %d → %d",
				o.name,
				if o.own then " (who dropped it)" else "",
				if o.practice then " (a practice target)" else "",
				o.deaths - 1,
				o.deaths
			)
		)
	end
	if r.Trial then
		table.insert(lines, "the score: untouched (nobody fell)")
	else
		table.insert(
			lines,
			string.format(
				"the score: %s kills %d → %d (%d others fell), deaths %d → %d · the match goes to %s · %s",
				r.By,
				r.Kills0,
				r.Kills1,
				others,
				r.Deaths0,
				r.Deaths1,
				tostring(r.Goal),
				if r.Won then string.format("WON by it: the truck goes home %d s on", N.Encore) else "it goes on"
			)
		)
	end
	table.insert(
		lines,
		string.format(
			"broken: %d turrets · %d buildings (%d parts thrown, %d hidden) · %d street props knocked down · %d cars and pumps blown · %d trees and poles laid flat · %d parts of hedges, fences and the like hidden",
			r.Turrets,
			r.Buildings,
			r.Thrown,
			r.Hidden,
			r.Props,
			r.Cars,
			r.Trees,
			r.Scrub
		)
	)
	table.insert(
		lines,
		string.format(
			"cost on the server: the falls %.2f ms · the breaking %s, %d frames, %.1f ms in all, %.2f ms a frame, the worst %.2f ms (a frame that ended on a %s) · the server's whole frame meanwhile %.1f ms, the slowest %.1f ms",
			r.FellMs,
			if r.Took
				then string.format("%.1f s", r.Took)
				elseif breaking then "still going"
				else "cut short by the brawl's end",
			r.Frames,
			r.Ms,
			if r.Frames > 0 then r.Ms / r.Frames else 0,
			r.WorstMs,
			tostring(r.WorstWas),
			if r.Steps > 0 then r.StepMs / r.Steps else 0,
			r.SlowStep
		)
	)
	return lines
end

function BrawlNuke.debug(d: { [string]: any })
	d.nuke = function(player: Player, arg: any): any
		local words = string.split(if type(arg) == "string" then arg else "", " ")
		local cmd = words[1]
		if cmd == "numbers" then
			return debugNumbers()
		elseif cmd == "last" then
			return debugLast()
		elseif cmd == "cancel" then
			if not falling then
				return "cancel: nothing is falling"
			end
			falling = nil
			tell("clear")
			return "cancelled: it never lands"
		elseif cmd == "only" then
			if not running() or not brawl() then
				return "only: no brawl is on"
			end
			local only: { [string]: boolean } = {}
			for _, kind in string.split(words[2] or "", ",") do
				only[kind] = true
			end
			local rec = record("nobody (a trial: " .. (words[2] or "nothing") .. ")", groundZero(), 0, 0)
			rec.Trial = true
			last = rec
			task.delay(tonumber(words[3]) or 3, function()
				if running() then
					if only.boom then
						dropped += 1
						tell("boom", 0, rec.Ground, workspace:GetServerTimeNow())
					end
					breakTown({ ground = rec.Ground }, rec, only)
				end
			end)
			return "only: the breaking alone, of " .. (words[2] or "nothing")
		elseif cmd == "give" then
			spent[player.UserId] = nil
			lend(player)
			return string.format(
				"give: yours is yours again (the square %s)",
				if player:GetAttribute(N.Attr) == true then "is back" else "isn't: no brawl has you"
			)
		elseif cmd == "use" or cmd == "drop" then
			local Br = brawl()
			if not running() or not Br or not Br.live() then
				return cmd .. ": no brawl is on"
			elseif falling then
				return cmd .. ": one is already falling"
			end
			if cmd == "use" then
				if player:GetAttribute(N.Attr) ~= true then
					return "use: you have none (`give` hands yours back)"
				end
				use(player, Vector3.zAxis)
				return "used: yours is spent and it's on its way down"
			end
			local seconds = tonumber(words[2])
			local nobody = words[2] == "nobody" or words[3] == "nobody"
			local f = drop(if nobody then nil else player, if seconds and seconds >= 0.5 then seconds else nil)
			return string.format(
				"dropped as %s (not spent): %.1f s to the ground at %.0f, %.1f, %.0f · `last` says what it did",
				if nobody then "nobody's" else "yours",
				f.landAt - f.t0,
				f.ground.X,
				f.ground.Y,
				f.ground.Z
			)
		end
		local have = {}
		for _, p in Players:GetPlayers() do
			table.insert(
				have,
				string.format(
					"%s: theirs %s, used %s, the button on them %s, fighter %s",
					p.Name,
					tostring(p:GetAttribute(N.Attr) == true),
					tostring(p:GetAttribute(N.SpentAttr) == true),
					tostring(p.Character ~= nil and p.Character:FindFirstChild("Held" .. N.Item) ~= nil),
					tostring(p:GetAttribute(N.Fighter))
				)
			)
		end
		return {
			On = Nuke.On,
			Brawl = brawl() ~= nil,
			Have = have,
			Falling = if falling
				then string.format(
					"%s's, %.1f s to the ground",
					falling.name,
					round1(falling.landAt - workspace:GetServerTimeNow())
				)
				else "nothing",
			Breaking = breaking ~= nil,
			TreesLaid = (function()
				local n = 0
				for _ in laid do
					n += 1
				end
				return n
			end)(),
			WoodsPartsLaid = (function()
				local n = 0
				for _ in stood do
					n += 1
				end
				return n
			end)(),
		}
	end
end

return BrawlNuke
