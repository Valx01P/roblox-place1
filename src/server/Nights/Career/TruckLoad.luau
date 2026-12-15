-- ModuleScript → Server.Nights.Career.TruckLoad
-- The truck's load as the things lying in it (2026-12-15; Shared.CareerTruck's PHYSICAL, where
-- the owner's words are). Career/Storage owns the truck and hands over here when the switch is
-- on; with it off nothing in this file runs.
--
--   • Loaded = lying in the box. A loot model (tag "CareerLoot", not dropped gear) nobody holds,
--     with its handle inside the truck's cargo box (Storage.inTruck: the truck's "LoadZone"), is
--     in the truck. Nothing is counted in and destroyed any more (Storage.tryStore passes the
--     truck by): the thing lies there, anchored once it's still as every dropped thing is
--     (Career/Handling), so a big pile costs no physics. The truck model's Stored / StoredValue /
--     StoredCount (the clock's "Truck $..." line) follow what lies there, looked at every
--     Load.Scan seconds: a thing taken out, bagged or knocked out stops counting by itself.
--   • Coming in (TruckLoad.entering, from Handling's every frame through Storage.tryStore, while
--     a thing let go is inside the box): no faster than Load.EnterMax, and the first thing it
--     strikes in there (the floor, a wall, the pile) takes most of its pace, so it doesn't bounce
--     back out of the open back. Never faster than Load.BoxMax in there: no pile bursts.
--   • A thing taken from under others: what stood on it is let go to come down (Handling.knock,
--     no push) and is anchored again where it lands. Nothing is left hanging.
--   • 7 AM (Storage.truckItems): every loot model lying in the box is the haul (TruckLoad.haul),
--     taken up as an entry with the value it carries, so the sale is of exactly what lay there.
--   • The bag's page (client Career/BagBar → "Drive" { career = "BagTake", loot = index, name }):
--     that thing out of your bag and into your hands, as its model, to be thrown or set down.
--     Refused with your hands full, seated, hidden or down, and off a job.
--   • The ride (Shared.CareerTruck's RIDES_HOME, where the owner's words are): at 7 AM what lies
--     in the box isn't taken up and heaped at base (TruckLoad.haul, the switch off) but stays the
--     objects it is (TruckLoad.pack: anchored, out of the heist's folder into the base camp's so
--     the morning's sweep leaves them, each entry carrying its model as `rode` for Session's
--     unload to keep and not lay out again). Whenever the truck is moved (Base.moveTruck →
--     Base.truckMoved, set here) every loot model lying in its box goes with it as one, the same
--     place and the same way up in the truck's frame: home at 7 AM, and out to the next job with
--     whatever wasn't sold. Then each is set down, lowest first: one under the floor's top is
--     lifted onto it, one with more than Ride.Gap of air under it is lowered onto what's below.
--     All of it anchored throughout: nothing's thrown about. Base.truckSpawns' spots are passed
--     through Base.standClear (set here): nobody's stood where a thing lies.
-- Studio: `night career truck` (what lies in the box, each with its place in the truck's frame
-- and the gap under it) · `truck load <Id,Id,...|n>` (those put down in the box one by one, let
-- fall) · `truck out [n]` (the nth knocked out of the back) · `truck take [n]` (the bag's nth
-- into your hands, as the bag page asks) · `truck put <Id> x y z [yaw] [tilt]` (one stood exactly
-- there in the truck's frame, y studs over the floor, anchored: in the air if you like) ·
-- `truck drop <Id> x z [h]` (one let fall from h over the floor there) · `truck snap` (remember
-- where each lies) · `truck diff` (each against that: how far it's moved in the truck's frame,
-- how far it's turned, the gap under it) · `truck tocrate [all]` (all of it into the sell crate;
-- `all`: everything lying at base camp) ·
-- `truck stand` (where the crew would be stood, in the truck's frame).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Truck = require(ReplicatedStorage.Shared.CareerTruck)
local Base = require(script.Parent.Base)

local TruckLoad = {}

TruckLoad.PHYSICAL = Truck.PHYSICAL

local LOOT_TAG = "CareerLoot"
local L = Truck.Load
local R = Truck.Ride

type Box = { c: Vector3, h: Vector3 } -- a box's middle and its half extents along the world's axes
type Flight = { t: number, vel: Vector3, struck: boolean }

local K: any = nil -- (Loot.init's: { Game, root, Loot, Storage, Handling })
local gs = Net.gameState()
local pile: { [Model]: Box } = {} -- what lay in the box at the last look
local flights: { [Model]: Flight } = setmetatable({}, { __mode = "k" }) :: any
local rode: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- what's come home in the box
local lastTake: { [Player]: number } = {}
local mirrored = ""

local function career(): boolean
	return gs:GetAttribute("Mode") == "Career"
end

local function heist(): boolean
	return gs:GetAttribute("CareerPhase") == "Heist"
end

-- A box (`cf`, `size`) as one along the world's axes.
local function boxAt(cf: CFrame, size: Vector3): Box
	local half = size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	return {
		c = cf.Position,
		h = Vector3.new(
			math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z,
			math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z,
			math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
		),
	}
end

-- The handle's box along the world's axes.
local function boxOf(h: BasePart): Box
	return boxAt(h.CFrame, h.Size)
end

-- All of `m`'s: what the pile is told apart by. A thing stands on another by its whole looks (a
-- TV's foot reaches a third of a stud under its handle), so a handle's box would leave a thing
-- on a taken-out one out of reach, and hanging.
local function wholeOf(m: Model): Box
	return boxAt(m:GetBoundingBox())
end

-- Is `m` part of the load: loot (never dropped gear: that's Storage.settleGear's), in nobody's
-- hands, its handle in the box?
local function counts(m: Instance): boolean
	if not m:IsA("Model") or m:GetAttribute("HeldBy") ~= nil or m:GetAttribute("GearId") ~= nil then
		return false
	end
	local h = m.PrimaryPart
	return h ~= nil and m:IsDescendantOf(workspace) and K.Storage.inTruck(h.Position)
end

-- (Storage.loaded: is this one of the load?)
function TruckLoad.loaded(m: Instance): boolean
	return K ~= nil and CollectionService:HasTag(m, LOOT_TAG) and counts(m)
end

-- Every loot model lying in the truck's box now.
function TruckLoad.lying(): { Model }
	local list = {}
	local truck: Model? = K and K.Storage.truckModel()
	if not truck or not truck.Parent then
		return list
	end
	local at = truck:GetPivot().Position
	for _, m in CollectionService:GetTagged(LOOT_TAG) do
		local h = m:IsA("Model") and m.PrimaryPart
		if h and (h.Position - at).Magnitude < 40 and counts(m) then
			table.insert(list, m)
		end
	end
	return list
end

-- The truck's Stored / StoredValue / StoredCount: what lies in it (the clock's "Truck $..." line).
local function mirror(list: { Model })
	local truck: Model? = K.Storage.truckModel()
	if not truck then
		return
	end
	local value = 0
	for _, m in list do
		value += math.max(0, tonumber(m:GetAttribute("Value")) or 0)
	end
	local key = string.format("%s %d %d", truck:GetFullName(), #list, value)
	if key == mirrored then
		return
	end
	mirrored = key
	local rows = table.create(#list)
	for i, m in list do
		rows[i] = { id = m:GetAttribute("LootId"), name = m.Name, value = m:GetAttribute("Value") }
	end
	truck:SetAttribute("Stored", HttpService:JSONEncode(rows))
	truck:SetAttribute("StoredValue", value)
	truck:SetAttribute("StoredCount", #list)
end

-- (Storage's mirrorBox, for the truck: a phase change, a new truck.)
function TruckLoad.mirror()
	mirrored = ""
	mirror(if heist() then TruckLoad.lying() else {})
end

-- Things went from where `holes` were: whatever of `list` stood on one comes down (and what
-- stood on that), let go where it is with no push, to be anchored again where it lands.
local function comeDown(holes: { Box }, list: { Model })
	local woken: { [Model]: boolean } = {}
	local i = 1
	while i <= #holes do
		local hole = holes[i]
		i += 1
		for _, m in list do
			local h = m.PrimaryPart
			if woken[m] or not h or not h.Anchored then
				continue
			end
			local b = wholeOf(m)
			local d = b.c - hole.c
			local reach = b.h + hole.h + Vector3.new(L.Over, L.Over, L.Over)
			if d.Y > 0 and math.abs(d.X) < reach.X and d.Y < reach.Y and math.abs(d.Z) < reach.Z then
				woken[m] = true
				table.insert(holes, b)
				if K.Handling.knock(m, Vector3.new(0, -1, 0), nil) then
					h.AssemblyAngularVelocity = Vector3.zero -- (it settles; it isn't thrown)
				end
			end
		end
	end
end

local function look()
	local list = TruckLoad.lying()
	local now: { [Model]: Box } = {}
	for _, m in list do
		now[m] = wholeOf(m)
	end
	local holes: { Box } = {}
	for m, b in pile do
		if not now[m] then
			table.insert(holes, b)
		end
	end
	pile = now
	if #holes > 0 then
		comeDown(holes, list)
	end
	if heist() then
		mirror(list)
	end
end

-- Handling's every frame (through Storage.tryStore): `model`, let go and not yet at rest, is
-- inside the truck's box. It stays what it is; only its pace is taken down.
function TruckLoad.entering(model: Model)
	local h = model.PrimaryPart
	if not h or h.Anchored then
		return
	end
	local now = os.clock()
	local vel = h.AssemblyLinearVelocity
	local f = flights[model]
	if not f or now - f.t > 0.3 then
		-- (just in)
		f = { t = now, vel = vel, struck = false }
		flights[model] = f
		if vel.Magnitude > L.EnterMax then
			vel = vel.Unit * L.EnterMax
			h.AssemblyLinearVelocity = vel
		end
	elseif not f.struck then
		-- (against the way it was going, so never a throw's own start from inside the box)
		local change = vel - f.vel + Vector3.new(0, workspace.Gravity * (now - f.t), 0)
		if change.Magnitude > L.Hit and change:Dot(f.vel) < 0 then
			f.struck = true
			vel = Vector3.new(vel.X * L.Keep, if vel.Y > 0 then vel.Y * L.Hop else vel.Y, vel.Z * L.Keep)
			h.AssemblyLinearVelocity = vel
			h.AssemblyAngularVelocity *= L.Roll
		end
	end
	if vel.Magnitude > L.BoxMax then
		vel = vel.Unit * L.BoxMax
		h.AssemblyLinearVelocity = vel
	end
	f.t, f.vel = now, vel
end

-- 7 AM (Storage.truckItems): what lies in the box, as the haul's entries ({ id, name, value,
-- size }: Loot.entryOf, the value each model carries), after `kept` (anything Storage still
-- holds for the truck). The models go: the haul is laid out at base from the entries, as ever.
function TruckLoad.haul(kept: { any }): { any }
	local items = table.clone(kept)
	for _, m in TruckLoad.lying() do
		table.insert(items, K.Loot.entryOf(m))
		m:Destroy()
	end
	pile = {}
	return items
end

-- The ride (RIDES_HOME) ---------------------------------------------------------------------------

-- Held where it is: every part anchored, nothing left of its pace.
local function still(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
			d.Anchored = true
		end
	end
end

-- Everyone's bodies: no look under a thing stops at one.
local function bodies(): { Instance }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- The air under `m`: how far it would come down before it met anything that collides (the floor,
-- another thing). Its handle's own shape, and its whole box as well: on some kinds the looks reach
-- lower than the handle (a TV's foot), and the game sets a thing down by its whole box (Handling's
-- unsink), so a handle a third of a stud up is a thing standing on its foot. The lesser of the two.
-- Looked for from Ride.Lift higher, so what it rests on is met and not started inside of. Nil:
-- nothing within Ride.Reach. `skip`: what the look passes.
local function gapUnder(m: Model, skip: { Instance }): number?
	local h = m.PrimaryPart :: BasePart
	local list = table.clone(skip)
	table.insert(list, m)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = list
	params.RespectCanCollide = true
	local cf = m:GetPivot()
	local down = Vector3.new(0, -(R.Lift + R.Reach), 0)
	m:PivotTo(cf + Vector3.new(0, R.Lift, 0))
	local ok, hit = pcall(function()
		return workspace:Shapecast(h, down, params)
	end)
	if not ok then
		hit = workspace:Blockcast(h.CFrame, h.Size, down, params) -- (a shape it can't cast: its box)
	end
	local box, size = m:GetBoundingBox()
	local whole = workspace:Blockcast(box, size, down, params)
	m:PivotTo(cf)
	local gap: number? = if hit then hit.Distance - R.Lift else nil
	if whole and (not gap or whole.Distance - R.Lift < gap) then
		gap = whole.Distance - R.Lift
	end
	return gap
end

-- The truck's floor: the part, and its top's height.
local function floorOf(): (BasePart?, number?)
	local truck: Model? = K.Storage.truckModel()
	local floor = truck and truck:FindFirstChild("Floor")
	if floor and floor:IsA("BasePart") then
		return floor, floor.Position.Y + floor.Size.Y / 2
	end
	return nil, nil
end

-- The height `m`'s pivot is at with its handle's own shape standing on the truck's floor, the way
-- up it is now (nil: it isn't over the floor at all). Found from above the floor, by coming down.
local function onFloor(m: Model, floor: BasePart, top: number): number?
	local h = m.PrimaryPart :: BasePart
	local b = boxOf(h)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { floor }
	local cf = m:GetPivot()
	local lift = math.max(0, top - (b.c.Y - b.h.Y)) + 1 -- (all of it a stud clear of the floor)
	local down = Vector3.new(0, -(lift + 2 * b.h.Y + 2), 0)
	m:PivotTo(cf + Vector3.new(0, lift, 0))
	local ok, hit = pcall(function()
		return workspace:Shapecast(h, down, params)
	end)
	if not ok then
		hit = workspace:Blockcast(h.CFrame, h.Size, down, params)
	end
	m:PivotTo(cf)
	return if hit then cf.Position.Y + lift - hit.Distance else nil
end

-- `list` (anchored, in the box) set down, lowest first: a thing sunk into the floor is lifted
-- onto it, a thing with air under it is lowered onto what's below (never into the floor). How
-- far each was moved is left on it as "SetDown" (studs, down positive), for a test to read.
local function settle(list: { Model })
	if #list == 0 then
		return
	end
	local floor, top = floorOf()
	local skip = bodies()
	local low: { [Model]: number } = {}
	for _, m in list do
		local b = boxOf(m.PrimaryPart :: BasePart)
		low[m] = b.c.Y - b.h.Y
	end
	table.sort(list, function(a, b)
		return low[a] < low[b]
	end)
	for _, m in list do
		local moved = 0
		local y = m:GetPivot().Position.Y
		local stand = if floor and top then onFloor(m, floor, top) else nil
		if stand and y < stand - R.Sunk then
			m:PivotTo(m:GetPivot() + Vector3.new(0, stand - y, 0))
			moved = y - stand -- (up)
			y = stand
		end
		local gap = gapUnder(m, skip)
		if gap and gap > R.Gap then
			local down = if stand then math.min(gap, math.max(0, y - stand)) else gap
			if down > 0 then
				m:PivotTo(m:GetPivot() + Vector3.new(0, -down, 0))
				moved += down
			end
		end
		m:SetAttribute("SetDown", if math.abs(moved) > 0.005 then math.floor(moved * 100 + 0.5) / 100 else nil)
	end
end

-- The base camp's loot folder (the heist's is swept at 7 AM and before each job).
local function baseFolder(): Instance?
	local top = K.root and K.root:FindFirstChild("CareerLoot")
	if not top then
		return nil
	end
	local f = top:FindFirstChild("Base")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Base"
		f.Parent = top
	end
	return f
end

-- 7 AM (Storage.truckItems): what lies in the box, as the haul's entries, after `kept`. With
-- RIDES_HOME the models stay (anchored where they lie, out of the heist's folder): each entry
-- carries its own as `rode`, for Session's unload to keep and not lay out again, and Base's
-- moveTruck brings them home in the box (truckMoved below). A town brawl, or the switch off:
-- taken up and gone, as TruckLoad.haul.
function TruckLoad.pack(kept: { any }): { any }
	if not Truck.RIDES_HOME or gs:GetAttribute("CareerBrawl") then
		return TruckLoad.haul(kept)
	end
	local items = table.clone(kept)
	local base = baseFolder()
	for _, m in TruckLoad.lying() do
		still(m)
		flights[m] = nil
		local e = K.Loot.entryOf(m)
		e.rode = m
		table.insert(items, e)
		rode[m] = true
		if base and m.Parent ~= base then
			m.Parent = base
		end
	end
	return items
end

-- Base.moveTruck's last word (Base.truckMoved): the truck stood at `from` and stands at `to`
-- now. Every loot model that lay in its box there (nobody's hands on it, not dropped gear: that
-- rides by Storage.start) is moved with it as one and set down again.
local function truckMoved(from: CFrame, to: CFrame)
	local truck: Model? = K and K.Storage.truckModel()
	local zone = truck and truck:FindFirstChild("LoadZone", true)
	if from == to or not (zone and zone:IsA("BasePart")) then
		return
	end
	local was = from * to:ToObjectSpace(zone.CFrame) -- (where the box was)
	local half = zone.Size / 2 + Vector3.new(0.5, 0.5, 0.5) -- (Storage's own margin round it)
	local moved: { Model } = {}
	for _, m in CollectionService:GetTagged(LOOT_TAG) do
		local h = m:IsA("Model") and m.PrimaryPart
		if
			h
			and m:IsDescendantOf(workspace)
			and m:GetAttribute("HeldBy") == nil
			and m:GetAttribute("GearId") == nil
		then
			local p = was:PointToObjectSpace(h.Position)
			if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z then
				still(m)
				m:PivotTo(to * from:ToObjectSpace(m:GetPivot()))
				table.insert(moved, m)
			end
		end
	end
	settle(moved)
	-- (the pile as it lies now: nothing's gone from it, so nothing's woken at the next look)
	pile = {}
	for _, m in moved do
		pile[m] = wholeOf(m)
	end
end

-- Base.truckSpawns' last word (Base.standClear): its spots in the box, the truck at `at`. One
-- with a thing lying in it is given up for the next clear spot in the box, else one on the
-- ground behind the ramp. Nobody's stood inside the load.
local function standClear(list: { CFrame }, at: CFrame): { CFrame }
	local lying = if K then TruckLoad.lying() else {}
	if #lying == 0 or #list == 0 then
		return list
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = lying
	params.RespectCanCollide = true
	-- (a body's box less its legs' Ride.Step: a small thing underfoot is stood on, not stood in)
	local room = Vector3.new(R.Stand.X, R.Stand.Y - R.Step, R.Stand.Z)
	local function clear(cf: CFrame): boolean
		local middle = CFrame.new(cf.Position + Vector3.new(0, R.Step / 2, 0)) * at.Rotation
		return #workspace:GetPartBoundsInBox(middle, room, params) == 0
	end
	local face = list[1].Rotation
	local height = at:PointToObjectSpace(list[1].Position).Y -- (a body's middle over the truck's pivot)
	local spare: { CFrame } = {}
	for _, z in { 8, 6, 4, 2, 0 } do
		for _, x in { 0, -2, 2 } do
			table.insert(spare, CFrame.new(at * Vector3.new(x, height, z)) * face)
		end
	end
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Exclude
	ground.FilterDescendantsInstances = bodies()
	ground.RespectCanCollide = true
	local _, top = floorOf()
	local stand = if top then list[1].Position.Y - top else 3.1 -- (a body's middle over what it stands on)
	for _, x in { 0, -3, 3, -6, 6 } do
		local over = at * Vector3.new(x, height + 3, 22.5)
		local hit = workspace:Raycast(over, Vector3.new(0, -24, 0), ground)
		if hit then
			table.insert(spare, CFrame.new(over.X, hit.Position.Y + stand + 0.2, over.Z) * face)
		end
	end
	local out = table.create(#list)
	local taken: { [number]: boolean } = {}
	for i, cf in list do
		out[i] = cf
		if clear(cf) then
			continue
		end
		for j, other in spare do
			local free = not taken[j] and clear(other)
			for _, mine in list do
				free = free and (other.Position - mine.Position).Magnitude > 0.5 -- (not one of its own)
			end
			if free then
				taken[j] = true
				out[i] = other
				break
			end
		end
	end
	return out
end

-- A session's start (Storage.reset): nothing's in the truck from the last one.
function TruckLoad.reset()
	for m in rode do
		if m.Parent then
			m:Destroy()
		end
	end
	table.clear(rode)
	pile = {}
end

-- The bag page's pick: `player`'s bag entry `index` (its `name` too, in case the bag's moved on)
-- out of the bag and into their hands. True if it went.
function TruckLoad.bagTake(player: Player, index: any, name: any): boolean
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local H = K.Handling
	if
		not heist()
		or not hum
		or not (root and root:IsA("BasePart"))
		or player:GetAttribute("Status") ~= "Alive"
		or hum.Health <= 0
		or hum.SeatPart ~= nil
		or player:GetAttribute("Hidden")
		or player:GetAttribute("Ragdoll")
		or player:GetAttribute("CareerDowned")
		or H.handsFull(player)
		or H.heldBy(player) ~= nil
		or os.clock() - (lastTake[player] or 0) < L.TakeGap
	then
		return false
	end
	local bag = K.Storage.bagOf(player)
	local i = tonumber(index)
	if not i or not bag[i] or (typeof(name) == "string" and bag[i].name ~= name) then
		i = nil
		for j, e in bag do
			if typeof(name) == "string" and e.name == name then
				i = j
				break
			end
		end
	end
	if not i then
		return false
	end
	lastTake[player] = os.clock()
	local e = K.Storage.removeFromBag(player, i)
	if not e then
		return false
	end
	-- (in front of you at the waist: the hold lifts it to where it's carried)
	local m = K.Loot.spawnAt(e, root.CFrame * CFrame.new(0, -0.6, -2.8), { heist = true })
	H.grab(player, m, true) -- (failing that it lies at your feet, to be picked up)
	return true
end

-- Storage.setup hands this the same table Loot.init gave it.
function TruckLoad.setup(k: any)
	K = k
	if not TruckLoad.PHYSICAL then
		return
	end
	if Truck.RIDES_HOME then
		Base.truckMoved = truckMoved
		Base.standClear = standClear
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < L.Scan then
			return
		end
		acc = 0
		if career() then
			look()
		elseif next(pile) then
			pile = {}
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastTake[p] = nil
	end)
end

function TruckLoad.debug(d: { [string]: any })
	-- (there with the switch off too: `truck load` then lets things fall into the old truck, which
	-- counts them in, and `truck tocrate all` takes the heap at base to the crate: the same load
	-- sold both ways)
	local snap: { [Model]: CFrame } = {} -- (`truck snap`: each thing's place in the truck's frame)
	d.truck = function(player: Player, arg: any): string
		local what, rest = string.match(tostring(arg or ""), "^(%a*)%s*(.*)$")
		local truck: Model? = K.Storage.truckModel()
		if not truck then
			return "no truck"
		end
		local frame = truck:GetPivot()
		local _, top = floorOf()
		local floor = (top or frame.Position.Y) - frame.Position.Y -- (the floor's top over the pivot)
		local words = string.split(rest, " ")
		local num = {}
		for i = 2, #words do
			num[i - 1] = tonumber(words[i])
		end
		if what == "put" or what == "drop" then
			-- `put Id x y z [yaw] [tilt]` (y over the floor) · `drop Id x z [h]` (from h over the floor)
			local id = words[1]
			if id == "" or not num[1] or not num[2] then
				return "truck " .. what .. ": needs an id and where"
			end
			local n = #TruckLoad.lying()
			local at = if what == "put"
				then frame * CFrame.new(num[1], floor + num[2], num[3] or 0) * CFrame.Angles(
					0,
					math.rad(num[4] or 0),
					0
				) * CFrame.Angles(math.rad(num[5] or 0), 0, 0)
				else frame * CFrame.new(num[1], floor + (num[3] or 3), num[2])
			local m = K.Loot.spawnAt({ id = id, value = 100 + 10 * n }, at, { heist = heist() })
			if what == "drop" then
				K.Handling.knock(m, Vector3.new(0, -2, 0), player);
				(m.PrimaryPart :: BasePart).AssemblyAngularVelocity = Vector3.zero
			end
			return string.format("%s %s (%s, $%d)", what, m.Name, tostring(m:GetAttribute("Size")), 100 + 10 * n)
		elseif what == "snap" then
			snap = {}
			local n = 0
			for _, m in TruckLoad.lying() do
				snap[m] = frame:ToObjectSpace(m:GetPivot())
				n += 1
			end
			return string.format("remembered %d", n)
		elseif what == "diff" then
			local rows = {}
			local skip = bodies()
			local worst, float = 0, 0
			for m, was in snap do
				if not m.Parent then
					table.insert(rows, m.Name .. " GONE")
					continue
				end
				local now = frame:ToObjectSpace(m:GetPivot())
				local moved = now.Position - was.Position
				local _, turn = (was:Inverse() * now):ToAxisAngle()
				local gap = gapUnder(m, skip) or 99
				local flat = Vector3.new(moved.X, 0, moved.Z).Magnitude
				worst = math.max(worst, moved.Magnitude)
				float = math.max(float, gap)
				table.insert(
					rows,
					string.format(
						"%s at (%.2f, %.2f, %.2f) moved %.3f (flat %.3f, y %+.3f) turned %.2f deg gap %.3f%s%s%s",
						m.Name,
						now.Position.X,
						now.Position.Y - floor,
						now.Position.Z,
						moved.Magnitude,
						flat,
						moved.Y,
						math.deg(turn),
						gap,
						if (m.PrimaryPart :: BasePart).Anchored then "" else " LOOSE",
						if counts(m) then "" else " OUT OF THE BOX",
						if m.Parent then " in " .. m.Parent.Name else ""
					)
				)
			end
			return string.format(
				"%d remembered, %d lying now · most moved %.3f · biggest gap %.3f · %s",
				#rows,
				#TruckLoad.lying(),
				worst,
				float,
				table.concat(rows, " | ")
			)
		elseif what == "tocrate" then
			local base = K.Storage.base and K.Storage.base()
			if not base or typeof(base.crateCF) ~= "CFrame" then
				return "no crate"
			end
			local size: Vector3 = base.crateSize
			local n = 0
			-- (`tocrate all`: everything at base camp, the heap too)
			for i, m in if rest == "all" then K.Loot.atBase() else TruckLoad.lying() do
				local k = i - 1
				still(m)
				m:PivotTo(
					base.crateCF
						* CFrame.new(
							(k % 3 - 1) * size.X / 4,
							-size.Y / 2 + 0.3 + (k // 9) * 1.6,
							(k // 3 % 3 - 1) * size.Z / 4
						)
				)
				n += 1
			end
			return string.format("%d into the crate", n)
		elseif what == "stand" then
			local rows = {}
			for i, cf in Base.truckSpawns() do
				local p = frame:PointToObjectSpace(cf.Position)
				rows[i] = string.format("(%.1f, %.1f, %.1f)", p.X, p.Y, p.Z)
			end
			return "stood at " .. table.concat(rows, " ")
		end
		if what == "load" then
			local ids = {}
			local n = tonumber(rest)
			if n then
				for _ = 1, n do
					table.insert(ids, K.Loot.pick(nil).id)
				end
			else
				for id in string.gmatch(rest, "[^,%s]+") do
					table.insert(ids, id)
				end
			end
			local rng = Random.new(#ids)
			for i, id in ids do
				-- (a known value each, so the same load sells for the same on any run)
				local at = frame * CFrame.new(rng:NextNumber(-2.6, 2.6), 6.5, rng:NextNumber(-3, 8))
				local m = K.Loot.spawnAt({ id = id, value = 10 * i + 5 }, at, { heist = heist() })
				K.Handling.knock(m, Vector3.new(0, -4, 0), player)
				task.wait(0.35)
			end
			return string.format("let %d fall into the box", #ids)
		elseif what == "out" then
			local m = TruckLoad.lying()[tonumber(rest) or 1]
			if not m then
				return "nothing lies in the box"
			end
			m:PivotTo(frame * CFrame.new(0, 7, 13.5))
			K.Handling.knock(m, frame:VectorToWorldSpace(Vector3.new(0, 4, 16)), player)
			return "knocked out: " .. m.Name
		elseif what == "take" then
			local i = tonumber(rest) or 1
			local e = K.Storage.bagOf(player)[i]
			return string.format("bag take %d: %s", i, tostring(TruckLoad.bagTake(player, i, e and e.name)))
		end
		local rows = {}
		local value = 0
		local skip = bodies()
		for _, m in TruckLoad.lying() do
			local p = frame:PointToObjectSpace(m:GetPivot().Position)
			local down = m:GetAttribute("SetDown")
			value += tonumber(m:GetAttribute("Value")) or 0
			table.insert(
				rows,
				string.format(
					"%s $%d (%.2f, %.2f, %.2f) gap %.2f%s%s",
					m.Name,
					m:GetAttribute("Value") or 0,
					p.X,
					p.Y - floor, -- (over the floor's top)
					p.Z,
					gapUnder(m, skip) or 99,
					if (m.PrimaryPart :: BasePart).Anchored then "" else " loose",
					if down then string.format(" set down %.2f", down) else ""
				)
			)
		end
		return string.format(
			"%d in the box, $%d · truck says %s, $%s · %s",
			#rows,
			value,
			tostring(truck:GetAttribute("StoredCount")),
			tostring(truck:GetAttribute("StoredValue")),
			table.concat(rows, " | ")
		)
	end
end

return TruckLoad
