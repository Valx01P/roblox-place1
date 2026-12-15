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
-- Studio: `night career truck` (what lies in the box, each with its place in the truck's frame
-- and the gap under it) · `truck load <Id,Id,...|n>` (those put down in the box one by one, let
-- fall) · `truck out [n]` (the nth knocked out of the back) · `truck take [n]` (the bag's nth
-- into your hands, as the bag page asks).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Truck = require(ReplicatedStorage.Shared.CareerTruck)

local TruckLoad = {}

TruckLoad.PHYSICAL = Truck.PHYSICAL

local LOOT_TAG = "CareerLoot"
local L = Truck.Load

type Box = { c: Vector3, h: Vector3 } -- a handle's middle and its half extents along the world's axes
type Flight = { t: number, vel: Vector3, struck: boolean }

local K: any = nil -- (Loot.init's: { Game, root, Loot, Storage, Handling })
local gs = Net.gameState()
local pile: { [Model]: Box } = {} -- what lay in the box at the last look
local flights: { [Model]: Flight } = setmetatable({}, { __mode = "k" }) :: any
local lastTake: { [Player]: number } = {}
local mirrored = ""

local function career(): boolean
	return gs:GetAttribute("Mode") == "Career"
end

local function heist(): boolean
	return gs:GetAttribute("CareerPhase") == "Heist"
end

-- The handle's box along the world's axes.
local function boxOf(h: BasePart): Box
	local cf, half = h.CFrame, h.Size / 2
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

-- Is `m` part of the load: loot (never dropped gear: that's Storage.settleGear's), in nobody's
-- hands, its handle in the box?
local function counts(m: Instance): boolean
	if not m:IsA("Model") or m:GetAttribute("HeldBy") ~= nil or m:GetAttribute("GearId") ~= nil then
		return false
	end
	local h = m.PrimaryPart
	return h ~= nil and m:IsDescendantOf(workspace) and K.Storage.inTruck(h.Position)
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
			local b = boxOf(h)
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
		now[m] = boxOf(m.PrimaryPart :: BasePart)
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
	if not TruckLoad.PHYSICAL then
		return
	end
	-- The gap under `m`'s handle: how far it would fall before it met anything (0: it's resting).
	local function gapUnder(m: Model): number
		local h = m.PrimaryPart :: BasePart
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { m }
		params.RespectCanCollide = true
		local r = workspace:Blockcast(h.CFrame + Vector3.new(0, 0.25, 0), h.Size * 0.9, Vector3.new(0, -12, 0), params)
		return if r then r.Distance - 0.25 else 99
	end
	d.truck = function(player: Player, arg: any): string
		local what, rest = string.match(tostring(arg or ""), "^(%a*)%s*(.*)$")
		local truck: Model? = K.Storage.truckModel()
		if not truck then
			return "no truck"
		end
		local frame = truck:GetPivot()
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
		for _, m in TruckLoad.lying() do
			local p = frame:PointToObjectSpace((m.PrimaryPart :: BasePart).Position)
			value += tonumber(m:GetAttribute("Value")) or 0
			table.insert(
				rows,
				string.format(
					"%s $%d (%.2f, %.2f, %.2f) gap %.2f%s",
					m.Name,
					m:GetAttribute("Value") or 0,
					p.X,
					p.Y,
					p.Z,
					gapUnder(m),
					if (m.PrimaryPart :: BasePart).Anchored then "" else " loose"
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
