-- ModuleScript → Server.Nights.Career.Storage
-- Where stolen things go (docs/CAREER.md, part C): your bag, the car's trunk, the truck.
--
--   • Two inventories (2026-12-12). The loot bag: 8 slots + 2 a level of the "Bag" upgrade (player
--     attribute CareerBag), one stolen thing a slot (Shared.Nights.Career.bagSize, the one
--     formula). The kit (what you bought and brought: the flashlight, the bat, the guns, the tools,
--     the pouch of consumables; Shared.kitList) is the hotbar's and takes none of it.
--     Mirrored for the HUD as player attributes Bag (JSON { id, name, value }), BagSize (the loot
--     bag's slots) and BagKit (JSON { id, name, kind, count? }: the kit on you).
--   • Inventory (client Career/Inventory, "Drop" requests): on a heist a loot entry or a piece of
--     kit (flashlight, bat, gun, tool; never the pouch) can be dropped in front of you. Loot comes
--     back as its model. Gear goes out of your inventory at once (CareerOut_<Id>: off the kit, out
--     of your hands, the flashlight's light with it) and lies there as a model tagged "CareerGear"
--     (+ CareerLoot / CareerHoldable: carried, thrown and stowed like loot; attributes GearId,
--     GearKind, OwnerUserId; Value 0, never sold). E "Pick up" (or the trunk's "Take out") puts it
--     back in a kit (never short of room): the owner's, or someone else's without one, who then
--     owns it for good (the owner loses it). "Pick up" works on a heist and at the base camp
--     (CareerPhase "Base": Storage.layOut's gear by the truck's workbench). At 7 AM
--     (settleGear) gear in the truck (stowed in it, or lying in its back) or lying anywhere in
--     the base yard (Shared.BaseYard) goes back to its owner (the owner gone: to the first of the
--     crew without one) and everything else dropped is lost for good: a tool's CareerTool_, a
--     gun's Gear_, the flashlight's / bat's CareerLost_ (ordered again at the base computer).
--     (Shared's GEAR_FOREVER, 2026-12-15: no weapon or gear is put down at all, Shared.droppable
--     saying no to everything; and nothing bought is lost or changes hands: a piece that is out
--     at 7 AM is back in its owner's kit, and "Pick up" on somebody else's is refused.)
--     Nothing's lost before then: CareerOut_ is never saved, and the end of a session mid-job
--     (or leaving) forgives it (forgiveGear: the models lying about go). Dropping: not while
--     carrying something heavy (CarryingHeavy), seated, hidden or down; only on a heist.
--     At a heist's start, gear left lying in the truck's back at base rides along in it (start).
--   • Gear (A's attributes CareerTool_<Id> / CareerCount_<Id> / CareerKit_<Id>): Storage.hasGear,
--     gearCount, spendGear, giveGear go through Game.CareerGear when it's there, else the shared
--     helpers, else the attributes themselves (Tools, Grenades and the client read the same).
--   • Car (tagged "CareerCar" or Storage.attachCar; any number): 20 slots. At the trunk: E "Load bag" (your whole bag,
--     as much as fits) and G "Take out" (the last thing in; into your bag, or into your hands if
--     it's big or your bag's full).
--   • Truck (tagged "CareerTruck" or Storage.attachTruck): no limit. At its back: E "Unload bag", G "Unload car" (a car
--     parked within 12 studs).
--   • Dropping a held thing (or throwing it) into the trunk or the truck's back stows it (Handling
--     asks Storage.tryStore).
--   Car and truck mirror Stored (JSON) / StoredValue / StoredCount on their models. Storage only
--   works on a heist (CareerPhase "Heist"): at the base camp the prompts are off. Both hands on
--   something heavy (Handling's CarryingHeavy) none of them work (client Carry hides them); "Take
--   out" of a heavy thing asks Handling.canLift first.
--
--   • 2026-12-15 (Shared.CareerTruck's PHYSICAL; Career/TruckLoad): the truck holds what lies in
--     it. A thing let go in its back is no longer counted in and gone (tryStore passes the truck
--     by), it has no "Unload bag" / "Unload car" prompts, and truckItems is what lies in the box
--     at 7 AM. The car's trunk is as it was. Switch off: everything above, as written.
--
--   • 2026-12-16 (Shared.CareerHaul's DROP_OFF, where the owner's words are): a trunk holds 100
--     (Haul.Trunk), every trunk there is, and Career/Layby's drop-off bay empties one into the
--     truck by itself: Storage.unloadTrunk, all of it at once into what Storage holds for the
--     truck (Storage.stowed), which Career/TruckLoad then stands in the box as the objects they
--     are. Switch off: 20 slots, and nothing calls unloadTrunk.
--
--   • 2026-12-16 (Shared.CareerHaul's BASE_BAG, where the owner's words are): at base camp a
--     thing is bagged as on a job (Career/Loot), comes out of the bag again the same ways (the
--     hotbar's bag page, the bag column's drop), and a step into the sell crate (Base.crateSpace:
--     its gate, its inside) empties the whole bag into it, each thing stood there as the object it
--     is (Storage.bagIntoCrate, Career/Stack) for the lever to sell. What the crate has no room
--     for stays in the bag. Loot models made at base out of a bag are Storage's to clear away at
--     a session's start (madeAtBase). Switch off: none of it.
--
--   • 2026-12-16 (Shared.CareerHaul's BAG_ON_YOU, where the owner's words are): at 7 AM Session
--     asks Storage.bagHome for the bag of each of the crew who's up, where it used to ask
--     takeBag: the bag is marked and left as it is, the morning's sweeps (endHeist, Loot's
--     clearHeist: clearBags) pass it by, and the mark goes when the phase is "Base" again. A
--     session's end or start empties every bag, marked or not.
--
--   • 2026-12-16 (Shared.CareerHaul's CAR_COMES_BACK, where the owner's words are): the crew's
--     car gone up, Career/Layby has its trunk sealed where spillCar would have thrown it out
--     (Storage.sealTrunk: nothing in, nothing out, no prompts, passed by the drop-off bay), and
--     moves it into the new car's trunk when that stands by the truck (Storage.moveTrunk: the
--     same entries, the wreck left with no trunk at all).
--
--   • 2026-12-16 (Shared.CareerHaul's TRUNK_COMES_HOME, where the owner's words are): at 7 AM
--     Session asks Storage.trunkHome before the car goes: the loot in the crew's own car's trunk
--     ("CareerCar": sealed or not), handed over for the haul and out of the trunk. And at base
--     its unload asks Storage.heapHome: what came home loose is stood on the pad behind the ramp
--     (Career/Stack), not hung there in layers.
--
-- A model may carry a BasePart named "CareerTrunk" (car) / "CareerBack" or "LoadZone" (truck: Base's
-- cargo box) as the volume, and the truck a "BackPrompt" part where its prompts sit. Otherwise it's
-- worked out from the model: the car's rear third (front = its root's -Z), the truck's rear 60%
-- (front = its pivot's -Z). Session calls truckItems / endHeist / clearTruck at 7 am.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Economy = require(ReplicatedStorage.Shared.Economy) -- (DOWN_KEEPS_BAG: a fall and the bag)
local Haul = require(ReplicatedStorage.Shared.CareerHaul) -- (2026-12-16: the trunk's 100, the drop-off bay)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local TruckLoad = require(script.Parent.TruckLoad) -- (2026-12-15: the truck's load as the things lying in it)
local Base = require(script.Parent.Base) -- (2026-12-16: the sell crate's inside, Base.crateSpace)
local Stack = require(script.Parent.Stack) -- (2026-12-16: a bag's things stood in the crate)

local Storage = {}

local CAR_SLOTS = if Haul.DROP_OFF then Haul.Trunk else 20 -- (2026-12-16: 100, Shared.CareerHaul)
local CAR_NEAR = 12 -- studs from the truck's back: "Unload car"
local PROMPT_TAG = "CareerBagPrompt" -- client/Nights/Career/Carry adds "(n)" and hides it on an empty bag
-- An amount as players read it: $1,000.
local function money(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-$" else "$") .. out
end
local WHITE = Color3.fromRGB(220, 212, 196)

-- (Dropped gear as an entry: `gear` its id, `gearKind` Shared.kitKind's, `owner` a UserId,
-- `lent` a gun only lent for the night.)
export type Entry = {
	id: string,
	name: string,
	value: number,
	size: string,
	gear: string?,
	gearKind: string?,
	owner: number?,
	lent: boolean?,
}
type Box = {
	kind: string, -- "car" | "truck"
	model: Model,
	items: { Entry },
	cap: number?,
	part: BasePart?, -- the override volume ("CareerTrunk" / "CareerBack" / the truck's "LoadZone")
	spot: BasePart?, -- where the prompts hang, when the model has a part for it (the truck's "BackPrompt")
	lo: Vector3, -- the volume in frame space, when there's no override
	hi: Vector3,
	rear: Vector3, -- the prompt point in frame space
	prompts: { ProximityPrompt },
	anchor: BasePart?, -- (made here, the truck's)
	conns: { RBXScriptConnection },
	sealed: boolean?, -- (Storage.sealTrunk: a burning wreck's trunk, shut on what's in it)
}

local K: any = nil
local gs = Net.gameState()
local bags: { [Player]: { Entry } } = {}
local cars: { [Model]: Box } = {}
local truck: Box? = nil
local fullNote: { [Player]: number } = {}
local nextDrop: { [Player]: number } = {}
local gearNotes: { [Player]: { string } } = {} -- (7 AM's word on dropped gear: after the fade)
local rng = Random.new()

local function heist(): boolean
	return gs:GetAttribute("CareerPhase") == "Heist"
end

local ctxRef: any = nil -- (Career's ctx, from init: where the truck parks at base, ctx.base.home)

local function notify(player: Player, text: string)
	Net.Event:FireClient(player, "Notify", text, WHITE)
end

local function sfx(name: string, at: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function total(list: { Entry }): number
	local n = 0
	for _, e in list do
		n += e.value
	end
	return n
end

local function plain(list: { Entry }): string
	local rows = table.create(#list)
	for i, e in list do
		rows[i] = { id = e.id, name = e.name, value = e.value, gear = e.gear }
	end
	return HttpService:JSONEncode(rows)
end

local function canUse(player: Player): boolean
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return player:GetAttribute("Status") == "Alive"
		and h ~= nil
		and h.Health > 0
		and h.SeatPart == nil -- (not from a seat: what you take out has to go in your hands)
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("Ragdoll") -- (knocked flat, or down: Career/Wounds)
		and not player:GetAttribute("CareerDowned")
end

-- Gear ---------------------------------------------------------------------------------------------
-- A's: Game.CareerGear = { has, count, spend, give } (server), Shared.Nights.Career's pure helpers
-- (has / count / spend / give / kitSlots / kitList), or failing both the attributes.

local function gearApi(name: string): ((...any) -> any)?
	local g = K and K.Game and K.Game.CareerGear
	local f = g and g[name]
	if typeof(f) == "function" then
		return f
	end
	local s = (Shared :: any)[name]
	return if typeof(s) == "function" then s else nil
end

-- How many of gear `id` you have (a consumable's count; a tool or ability: 1 once owned).
function Storage.gearCount(player: Player, id: string): number
	local f = gearApi("count")
	if f then
		local ok, n = pcall(f, player, id)
		if ok and typeof(n) == "number" then
			return n
		end
	end
	local c = player:GetAttribute("CareerCount_" .. id)
	if typeof(c) == "number" then
		return math.max(0, math.floor(c))
	end
	return if player:GetAttribute("CareerTool_" .. id) == true then 1 else 0
end

-- Yours and brought tonight (a tool not left at base; a consumable with any left).
function Storage.hasGear(player: Player, id: string): boolean
	local f = gearApi("has")
	if f then
		local ok, r = pcall(f, player, id)
		if ok and typeof(r) == "boolean" then
			return r
		end
	end
	return player:GetAttribute("CareerKit_" .. id) ~= false and Storage.gearCount(player, id) > 0
end

-- Use up `n` (default 1) of a consumable. False (nothing spent) if you haven't that many.
function Storage.spendGear(player: Player, id: string, n: number?): boolean
	local k = math.max(1, math.floor(n or 1))
	local before = Storage.gearCount(player, id)
	if before < k then
		return false
	end
	local f = gearApi("spend")
	if f then
		local ok, r = pcall(f, player, id, k)
		if ok and (r == true or Storage.gearCount(player, id) < before) then
			return true
		elseif ok and r == false then
			return false
		end
	end
	local left = before - k
	player:SetAttribute("CareerCount_" .. id, if left > 0 then left else nil)
	return true
end

-- Add `n` of a consumable (Studio helpers). Returns the count after.
function Storage.giveGear(player: Player, id: string, n: number?): number
	local f = gearApi("give")
	if f then
		pcall(f, player, id, n)
	else
		player:SetAttribute("CareerCount_" .. id, Storage.gearCount(player, id) + (n or 1))
	end
	return Storage.gearCount(player, id)
end

-- The kit you brought: { { id, name, kind, count? } } (the inventory's KIT list; no bag room).
function Storage.kitList(player: Player): { { [string]: any } }
	local list = Shared.kitList
	if typeof(list) == "function" then
		local ok, r = pcall(list, player)
		if ok and typeof(r) == "table" then
			return r
		end
	end
	return {}
end

function Storage.kitSlots(player: Player): number
	local f = Shared.kitSlots
	if typeof(f) == "function" then
		local ok, n = pcall(f, player)
		if ok and typeof(n) == "number" then
			return math.max(0, math.floor(n))
		end
	end
	return #Storage.kitList(player)
end

-- Bag ----------------------------------------------------------------------------------------------

-- The loot bag's slots: 8 + 2 a Bag level, the kit not counted: Shared.bagSize.
function Storage.bagSize(player: Player): number
	return Shared.bagSize(player)
end

function Storage.bagOf(player: Player): { Entry }
	local b = bags[player]
	if not b then
		b = {}
		bags[player] = b
	end
	return b
end

local function mirrorBag(player: Player)
	local b = Storage.bagOf(player)
	player:SetAttribute("Bag", plain(b))
	player:SetAttribute("BagSize", Storage.bagSize(player))
	player:SetAttribute("BagValue", total(b))
	local kit = {}
	for i, k in Storage.kitList(player) do
		kit[i] = { id = k.id, name = k.name, kind = k.kind, count = k.count }
	end
	player:SetAttribute("BagKit", HttpService:JSONEncode(kit))
end

-- False when it's full (or the thing's too big for a bag).
function Storage.addToBag(player: Player, entry: Entry): boolean
	local b = Storage.bagOf(player)
	if entry.size == "L" or #b >= Storage.bagSize(player) then
		return false
	end
	table.insert(b, entry)
	mirrorBag(player)
	return true
end

-- Take the bag's `index`th entry out (nil if there's none there), the HUD kept right (Career/Hacker:
-- a card run, the card gone and its cash in its place).
function Storage.removeFromBag(player: Player, index: number): Entry?
	local b = Storage.bagOf(player)
	if typeof(index) ~= "number" or not b[index] then
		return nil
	end
	local e = table.remove(b, index)
	mirrorBag(player)
	return e
end

function Storage.clearBag(player: Player)
	bags[player] = {}
	mirrorBag(player)
end

-- (Shared.CareerHaul's BAG_ON_YOU: bags marked at 7 AM to come home on their owners)
local comingHome: { [Player]: boolean } = {}
-- (and what was in each bag as a town brawl started, Storage.start: brought from base camp, so
-- home again when the brawl's over. What's bagged in the brawl is emptied out as it always was.
-- Kept till the phase is "Base" again: 7 AM empties the bags twice, endHeist and Loot.clearHeist.)
local broughtIn: { [Player]: { Entry } } = {}

function Storage.clearBags()
	for _, p in Players:GetPlayers() do
		local kept = broughtIn[p]
		if comingHome[p] then
			continue
		elseif kept then
			local b = {}
			for _, e in Storage.bagOf(p) do
				if table.find(kept, e) then
					table.insert(b, e)
				end
			end
			bags[p] = b
			mirrorBag(p)
		else
			Storage.clearBag(p)
		end
	end
end

-- 7 AM (Session, in place of takeBag): `player`'s bag comes home on them. It's left as it is and
-- passed by till the truck's back at base; what's in it is returned to be counted.
function Storage.bagHome(player: Player): { Entry }
	comingHome[player] = true
	return table.clone(Storage.bagOf(player))
end

-- Dead or cuffed: what was in your bag spills out where you fell (on a heist; otherwise it's
-- just gone). Safe to call twice: the second finds it empty.
-- (Shared.Economy's DOWN_KEEPS_BAG, 2026-12-15: a fall no longer comes here: onPlayerDied and the
-- Died hook below, Career/Cops' arrest. Quitting and going back to the lobby do; the cult's cell
-- did until 2026-12-16, Career/Creatures' TAKEN_KEEPS_BAG.)
function Storage.dropBag(player: Player, cf: CFrame?)
	local b = bags[player]
	if not b or #b == 0 then
		return
	end
	bags[player] = {}
	mirrorBag(player)
	if not cf or not heist() then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	for i, e in b do
		local a = (i / #b) * math.pi * 2
		local r = 1.2 + (i % 3) * 0.6
		local p = cf.Position + Vector3.new(math.cos(a) * r, 2, math.sin(a) * r)
		local hit = workspace:Raycast(p, Vector3.new(0, -12, 0), params)
		local floor = if hit then hit.Position else p - Vector3.new(0, 3, 0)
		K.Loot.spawnAt(e, CFrame.new(floor) * CFrame.Angles(0, a, 0), { heist = true })
	end
end

-- Loot models made at base camp out of a bag (Shared.CareerHaul's BASE_BAG: taken out of it into
-- somebody's hands, dropped, emptied into the sell crate). They're in nobody else's books, so a
-- session's start clears away what's left of them (Storage.reset).
local madeAtBase: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
function Storage.madeAtBase(m: any)
	if typeof(m) == "Instance" and m:IsA("Model") and not heist() then
		madeAtBase[m] = true
	end
end

-- Inventory: dropping, gear in the world ------------------------------------------------------------
-- (See the header. Shared.Nights.Career has the kit's rules: kitList, droppable, brings, the
-- attributes.)

local HID = "CareerHidT" -- a hand torch part hidden for want of a flashlight: its own Transparency

-- Every id that can be dropped (and so lost): the flashlight, the bat, the guns, the tools.
local DROPPABLE: { string } = {}
for _, g in Shared.Gear do
	if g.kind == "basic" or g.kind == "tool" then
		table.insert(DROPPABLE, g.id)
	end
end
for _, g in Shared.Guns do
	table.insert(DROPPABLE, g.id)
end

-- "fire axe", "pistol", "AK-47": a name as it sits in a line.
local function lowerName(gid: string): string
	local n = Shared.kitName(gid)
	if string.upper(n) == n then
		return n
	end
	return string.lower(string.sub(n, 1, 1)) .. string.sub(n, 2)
end

local function saveSoon(player: Player)
	local data = K and K.Game and K.Game.Data
	if data and typeof(data.save) == "function" then
		task.spawn(pcall, data.save, player)
	end
end

local function inCareerRound(player: Player): boolean
	local s = player:GetAttribute("Status")
	return gs:GetAttribute("Mode") == "Career" and s ~= nil and s ~= "Lobby"
end

-- The torch in your left hand shows only while you've a flashlight (or the headlamp): with none,
-- your hands are empty (syncHeld below: Config.Hands). (Server-side, so everyone sees the same.)
local function hideTorch(player: Player, hide: boolean)
	local fl = player.Character and player.Character:FindFirstChild("HeldFlashlight")
	if not fl then
		return
	end
	for _, d in fl:GetDescendants() do
		if d:IsA("BasePart") then
			local was = d:GetAttribute(HID)
			if hide and was == nil then
				d:SetAttribute(HID, d.Transparency)
				d.Transparency = 1
			elseif not hide and typeof(was) == "number" then
				d.Transparency = was
				d:SetAttribute(HID, nil)
			end
		end
	end
end

-- Only what you have stays in your hands: an item out of reach now (dropped, left at base, given
-- up) goes back to the flashlight, and the flashlight itself, or anything with no flashlight to
-- go back to, to empty hands (server Items.equip: Config.Hands). No flashlight (and no headlamp)
-- means no light.
local function syncHeld(player: Player)
	local career = inCareerRound(player)
	local items = K and K.Game and K.Game.Items
	if career and items then
		local held = player:GetAttribute("Equipped") or "Flashlight"
		if typeof(items.has) == "function" and not items.has(player, held) then
			pcall(items.equip, player, "Flashlight")
		end
		if
			(player:GetAttribute("Equipped") or "Flashlight") == "Flashlight"
			and player:GetAttribute("FlashlightOn") == true
			and not Shared.brings(player, "Flashlight")
		then
			player:SetAttribute("FlashlightOn", false)
		end
	end
	hideTorch(player, career and not Shared.brings(player, "Flashlight"))
end
Storage.syncHeld = syncHeld

-- Not while seated, hidden, down or carrying something heavy; only on a heist. (`loot`: a thing
-- out of the bag, which at base camp is put down too: Shared.CareerHaul's BASE_BAG.)
local function canDrop(player: Player, loot: boolean?): (boolean, string?)
	if not heist() and not (loot and Haul.BASE_BAG and gs:GetAttribute("CareerPhase") == "Base") then
		return false, nil
	end
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if h and h.SeatPart then
		return false, "Not from a seat."
	elseif player:GetAttribute("CarryingHeavy") == true then
		return false, "Not with your hands full."
	elseif not canUse(player) or player:GetAttribute("Ragdoll") then
		return false, nil
	end
	return true, nil
end
Storage.canDrop = canDrop

-- On the floor just in front of you (short of a wall), facing about the way you do.
local function dropSpot(player: Player): CFrame?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local from = root.Position
	local wall = workspace:Raycast(from, look * 3, params)
	local dist = if wall then math.max(0.3, (wall.Position - from).Magnitude - 0.9) else 2.2
	local p = from + look * dist
	local hit = workspace:Raycast(p + Vector3.new(0, 1, 0), Vector3.new(0, -12, 0), params)
	local floor = if hit then hit.Position else p - Vector3.new(0, 3, 0)
	local yaw = math.atan2(-look.X, -look.Z) + rng:NextNumber(-0.6, 0.6)
	return CFrame.new(floor) * CFrame.Angles(0, yaw, 0)
end

-- What's in someone's hand as a world model: a clone of the held prop ("Held<Item>", from the
-- owner's character first), laid flat on its longest side. Lights, welds, sounds and scripts
-- out; the biggest part is the handle.
local function strip(d: Instance): boolean
	return d:IsA("JointInstance")
		or d:IsA("WeldConstraint")
		or d:IsA("Constraint")
		or d:IsA("NoCollisionConstraint")
		or d:IsA("Light")
		or d:IsA("Sound")
		or d:IsA("ParticleEmitter")
		or d:IsA("Beam")
		or d:IsA("Trail")
		or d:IsA("Fire")
		or d:IsA("Smoke")
		or d:IsA("Sparkles")
		or d:IsA("LuaSourceContainer")
		or d:IsA("ProximityPrompt")
		or d:IsA("ClickDetector")
		or d:IsA("LayerCollector")
end

local function heldTemplate(item: string, prefer: Player?): Model?
	local name = "Held" .. item
	local list: { Player } = {}
	if prefer then
		table.insert(list, prefer)
	end
	for _, p in Players:GetPlayers() do
		if p ~= prefer then
			table.insert(list, p)
		end
	end
	for _, p in list do
		local m = p.Character and p.Character:FindFirstChild(name)
		if m and m:IsA("Model") then
			return m
		end
	end
	return nil
end

-- Laid flat: its longest side along the pivot's X, its thinnest up, the pivot at its base's middle.
local function layFlat(m: Model, main: BasePart)
	m.PrimaryPart = nil
	m.WorldPivot = main.CFrame
	local cf, size = m:GetBoundingBox()
	local axes = {
		{ v = cf.RightVector, n = size.X },
		{ v = cf.UpVector, n = size.Y },
		{ v = -cf.LookVector, n = size.Z },
	}
	table.sort(axes, function(a, b)
		return a.n > b.n
	end)
	local rest = CFrame.fromMatrix(cf.Position, axes[1].v, axes[3].v)
	m.WorldPivot = rest * CFrame.new(0, -axes[3].n / 2, 0)
end

local function fromHeld(tpl: Model): (Model?, BasePart?)
	local m = tpl:Clone()
	for _, d in m:GetDescendants() do
		if strip(d) then
			d:Destroy()
		end
	end
	for k in m:GetAttributes() do
		m:SetAttribute(k, nil)
	end
	local main: BasePart? = nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local was = d:GetAttribute(HID)
			if typeof(was) == "number" then
				d.Transparency = was
				d:SetAttribute(HID, nil)
			end
			if d.Transparency >= 0.98 then
				d:Destroy() -- (the torch's emitter: nothing to see)
				continue
			end
			if d.Name == "Handle" then
				d.Name = "Grip" -- (Loot names its handle "Handle": only one of those)
			end
			d.Anchored = true
			d.CastShadow = true
			if not main or d.Size.Magnitude > main.Size.Magnitude then
				main = d
			end
		end
	end
	if not main then
		m:Destroy()
		return nil, nil
	end
	layFlat(m, main)
	return m, main
end

-- Plain builds for what's never in a hand (the crowbar, the cutter, the blowtorch) or a prop
-- that isn't there: long along X, lying on y = 0.
local STEEL = Color3.fromRGB(58, 60, 64)
local BLACK = Color3.fromRGB(26, 26, 28)
local function fromParts(gid: string): (Model, BasePart)
	local m = Instance.new("Model")
	local first: BasePart? = nil
	local function piece(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, cyl: boolean?): BasePart
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		if cyl then
			p.Shape = Enum.PartType.Cylinder
		end
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.Parent = m
		first = first or p
		return p
	end
	local V, C = Vector3.new, CFrame.new
	local up = CFrame.Angles(0, 0, math.rad(90)) -- (a cylinder standing on end)
	if gid == "Crowbar" then
		piece(V(2.3, 0.13, 0.13), C(0, 0.07, 0), STEEL, Enum.Material.Metal)
		piece(V(0.46, 0.13, 0.13), C(1.3, 0.2, 0) * CFrame.Angles(0, 0, math.rad(55)), STEEL, Enum.Material.Metal)
		piece(V(0.22, 0.04, 0.2), C(1.46, 0.4, 0) * CFrame.Angles(0, 0, math.rad(100)), STEEL, Enum.Material.Metal)
		piece(V(0.3, 0.05, 0.18), C(-1.25, 0.05, 0) * CFrame.Angles(0, 0, math.rad(-12)), STEEL, Enum.Material.Metal)
	elseif gid == "WindowCutter" then
		piece(V(0.8, 0.17, 0.17), C(0, 0.09, 0), BLACK, Enum.Material.Rubber, true)
		piece(V(0.06, 0.62, 0.62), C(0.62, 0.04, 0) * up, Color3.fromRGB(150, 156, 160), Enum.Material.Plastic, true).Transparency =
			0.25
		piece(V(0.62, 0.05, 0.05), C(-0.68, 0.07, 0), Color3.fromRGB(150, 152, 156), Enum.Material.Metal)
		piece(V(0.03, 0.13, 0.13), C(-1.0, 0.08, 0), Color3.fromRGB(190, 192, 196), Enum.Material.Metal, true)
	elseif gid == "Blowtorch" then
		piece(V(1.1, 0.46, 0.46), C(0, 0.23, 0), Color3.fromRGB(46, 72, 128), Enum.Material.Metal, true)
		piece(V(0.24, 0.22, 0.22), C(0.66, 0.23, 0), Color3.fromRGB(176, 144, 82), Enum.Material.Metal, true)
		piece(V(0.06, 0.2, 0.2), C(0.66, 0.38, 0) * up, BLACK, Enum.Material.Plastic, true)
		piece(
			V(0.62, 0.07, 0.07),
			C(1.06, 0.27, 0) * CFrame.Angles(0, 0, math.rad(12)),
			STEEL,
			Enum.Material.Metal,
			true
		)
		piece(V(0.14, 0.12, 0.12), C(1.4, 0.34, 0), Color3.fromRGB(40, 38, 36), Enum.Material.Metal, true)
	elseif gid == "Flashlight" then
		piece(V(0.85, 0.22, 0.22), C(0, 0.12, 0), BLACK, Enum.Material.Metal, true)
		piece(V(0.24, 0.32, 0.32), C(0.52, 0.16, 0), BLACK, Enum.Material.Metal, true)
		piece(V(0.03, 0.27, 0.27), C(0.65, 0.16, 0), Color3.fromRGB(214, 214, 200), Enum.Material.Glass, true)
	elseif gid == "Bat" then
		piece(V(1.3, 0.38, 0.38), C(0.75, 0.19, 0), Color3.fromRGB(176, 128, 82), Enum.Material.Wood, true)
		piece(V(0.7, 0.26, 0.26), C(-0.2, 0.19, 0), Color3.fromRGB(176, 128, 82), Enum.Material.Wood, true)
		piece(V(1.0, 0.2, 0.2), C(-1.05, 0.19, 0), Color3.fromRGB(32, 30, 30), Enum.Material.Fabric, true)
	elseif gid == "Axe" then
		piece(V(2.8, 0.14, 0.14), C(0, 0.07, 0), Color3.fromRGB(150, 110, 70), Enum.Material.Wood, true)
		piece(V(0.16, 0.12, 0.7), C(1.3, 0.08, 0.15), Color3.fromRGB(140, 36, 30), Enum.Material.Metal)
	elseif Shared.kitKind(gid) == "gun" then
		piece(V(1.0, 0.24, 0.1), C(0, 0.05, 0) * CFrame.Angles(math.rad(90), 0, 0), BLACK, Enum.Material.Metal)
		piece(V(0.3, 0.36, 0.1), C(-0.3, 0.05, 0.25) * CFrame.Angles(math.rad(90), 0, 0), BLACK, Enum.Material.Plastic)
	else
		piece(V(1, 0.4, 0.6), C(0, 0.2, 0), Color3.fromRGB(60, 56, 50), Enum.Material.Fabric)
	end
	m.WorldPivot = CFrame.identity
	return m, first :: BasePart
end

-- Loot.spawnAt's model for a gear entry: the held prop's look, or a plain build. (Loot finishes
-- it like any loot: welded, its prompt, its tags.)
function Storage.gearModel(e: { [string]: any }): (Model, BasePart)
	local gid = tostring(e.gear)
	local item = Shared.itemOf(gid)
	local owner = Players:GetPlayerByUserId(tonumber(e.owner) or 0)
	local tpl = if item then heldTemplate(item, owner) else nil
	if not tpl then
		-- (Never in a hand: a pack worn on the back. Its still copy: Career/Packs' publish.)
		local stills = ReplicatedStorage:FindFirstChild("ItemModels")
		local still = stills and stills:FindFirstChild(gid)
		tpl = if still and still:IsA("Model") then still else nil
	end
	if tpl then
		local m, h = fromHeld(tpl)
		if m and h then
			return m, h
		end
	end
	return fromParts(gid)
end

-- For good: it's not yours any more (a gun's Gear_, a tool's CareerTool_, the flashlight's or the
-- bat's CareerLost_), and it's off the loadout.
local function loseGear(p: Player, gid: string)
	local kind = Shared.kitKind(gid)
	p:SetAttribute(Shared.outAttr(gid), nil)
	if kind == "gun" then
		local data = K and K.Game and K.Game.Data
		if data and typeof(data.giveGear) == "function" then
			data.giveGear(p, gid, false)
		else
			p:SetAttribute("Gear_" .. gid, nil)
		end
		p:SetAttribute(Shared.kitAttr(gid), nil)
	elseif kind == "tool" then
		p:SetAttribute(Shared.toolAttr(gid), nil)
		p:SetAttribute(Shared.kitAttr(gid), nil)
	elseif kind == "flashlight" or kind == "bat" then
		p:SetAttribute(Shared.lostAttr(gid), true)
		p:SetAttribute(Shared.kitAttr(gid), nil)
	end
end

-- Yours now (and brought): a gun through Data (lent if it was only lent), the rest Shared.give.
local function grantGear(p: Player, gid: string, lent: boolean?)
	if Shared.kitKind(gid) == "gun" then
		local data = K and K.Game and K.Game.Data
		if data and typeof(data.giveGear) == "function" then
			if lent and typeof(data.lendGear) == "function" then
				data.lendGear(p, gid)
			else
				data.giveGear(p, gid)
			end
		else
			p:SetAttribute("Gear_" .. gid, true)
		end
	else
		Shared.give(p, gid)
	end
	p:SetAttribute(Shared.kitAttr(gid), true)
	p:SetAttribute(Shared.outAttr(gid), nil)
end

-- A gear entry (off the floor, out of a trunk) into `player`'s kit. False (and why, for the
-- player) when it can't: one of their own already, or not now.
local function takeGear(player: Player, e: Entry): (boolean, string?)
	local gid = e.gear
	if typeof(gid) ~= "string" or not Shared.kitKind(gid) then
		return false, nil
	elseif not (heist() or gs:GetAttribute("CareerPhase") == "Base") or not canUse(player) then
		-- (on a heist, and at the base camp: gear lying there is picked up too)
		return false, nil
	elseif player:GetAttribute("CarryingHeavy") == true then
		return false, "Not with your hands full."
	end
	local mine = tonumber(e.owner) == player.UserId and player:GetAttribute(Shared.outAttr(gid)) == true
	if not mine and Shared.owns(player, gid) then
		-- A found one (nobody's: the abandoned house's crowbar) and yours left at base or dropped:
		-- you've got one in your hands now, as if you'd brought it.
		if (tonumber(e.owner) or 0) == 0 and not Shared.brings(player, gid) then
			player:SetAttribute(Shared.kitAttr(gid), true)
			player:SetAttribute(Shared.outAttr(gid), nil)
			return true, nil
		end
		return false, "You've already got one."
	end
	-- (no room to check: the kit takes none of the loot bag's, and has no cap of its own)
	if mine then
		player:SetAttribute(Shared.outAttr(gid), nil)
		return true, nil
	end
	if Shared.GearForever and (tonumber(e.owner) or 0) ~= 0 then
		-- (GEAR_FOREVER: what somebody bought stays theirs, whoever stands over it. A found one,
		-- nobody's, is still anybody's: above.)
		return false, "That's someone else's."
	end
	-- Someone else's: it's yours now, and theirs no more. (Gone from the game, they keep theirs.)
	local owner = Players:GetPlayerByUserId(tonumber(e.owner) or 0)
	if owner and owner ~= player then
		loseGear(owner, gid)
		notify(owner, string.format("Your %s is someone else's now.", lowerName(gid)))
		saveSoon(owner)
	end
	grantGear(player, gid, e.lent)
	notify(player, string.format("The %s is yours now.", lowerName(gid)))
	saveSoon(player)
	return true, nil
end

-- Loot's E on a gear model (its onTake): back into your inventory, or why not.
function Storage.pickUpGear(player: Player, model: Model)
	local held = model:GetAttribute("HeldBy")
	if held ~= nil then
		if held ~= player.UserId then
			notify(player, "Someone's got it.")
		end
		return
	end
	local ok, why = takeGear(player, K.Loot.entryOf(model))
	if not ok then
		if why then
			notify(player, why)
		end
		return
	end
	local at = model:GetPivot().Position
	model:Destroy()
	sfx("CareerGrab", at, { Volume = 0.4, PlaybackSpeed = rng:NextNumber(0.95, 1.1) })
	syncHeld(player)
end

local function ready(player: Player): boolean
	local t = os.clock()
	if (nextDrop[player] or 0) > t then
		return false
	end
	nextDrop[player] = t + 0.25
	return true
end

-- Drop a piece of kit (the flashlight, the bat, a gun, a tool) in front of you. True if it went.
function Storage.dropGear(player: Player, gid: any): boolean
	if typeof(gid) ~= "string" then
		return false
	end
	local ok, why = canDrop(player)
	if not ok then
		if why then
			notify(player, why)
		end
		return false
	elseif not Shared.droppable(player, gid) or not ready(player) then
		return false
	end
	local at = dropSpot(player)
	if not at then
		return false
	end
	local kind = Shared.kitKind(gid)
	player:SetAttribute(Shared.outAttr(gid), true)
	K.Loot.spawnAt({
		id = "Gear:" .. gid,
		name = Shared.kitName(gid),
		value = 0,
		size = if gid == "Flashlight" then "S" else "M",
		gear = gid,
		gearKind = kind,
		owner = player.UserId,
		lent = if kind == "gun" and player:GetAttribute("Lent_" .. gid) == true then true else nil,
	}, at, { heist = true })
	syncHeld(player)
	sfx("CareerThud", at.Position, { Volume = 0.4, PlaybackSpeed = 1.15 })
	return true
end

-- A piece of kit (`gid`, a tool, a gun, the flashlight or the bat, theirs): laid on the floor as
-- dropped gear, out of the inventory till it's picked up (CareerOut_), at `at` (the truck's
-- workbench: Career's ctx.benchDrop) or else in front of them. One already lying there: this one
-- a hand's width along. False when there's nowhere to put it (it stays in the inventory). (An
-- order with no room on you came here; since the kit stopped taking bag room, 2026-12-12, orders
-- go straight into the kit and nothing calls this.)
function Storage.layOut(player: Player, gid: string, at: CFrame?): boolean
	local kind = Shared.kitKind(gid)
	if not kind or not K or not K.Loot then
		return false
	end
	local spot = at or dropSpot(player)
	if not spot then
		return false
	end
	local near = 0
	for _, m in CollectionService:GetTagged("CareerGear") do
		if m:IsA("Model") and m.Parent and (m:GetPivot().Position - spot.Position).Magnitude < 2.6 then
			near += 1
		end
	end
	if near > 0 then
		local along = { 0, 0.9, -0.9, 1.8, -1.8 }
		spot = spot * CFrame.new(along[near % #along + 1], 0, ((near // #along) % 2) * 0.9)
	end
	spot = spot * CFrame.Angles(0, rng:NextNumber(-0.35, 0.35), 0)
	player:SetAttribute(Shared.outAttr(gid), true)
	local ok = pcall(K.Loot.spawnAt, {
		id = "Gear:" .. gid,
		name = Shared.kitName(gid),
		value = 0,
		size = if gid == "Flashlight" then "S" else "M",
		gear = gid,
		gearKind = kind,
		owner = player.UserId,
	}, spot, { heist = heist() })
	if not ok then
		player:SetAttribute(Shared.outAttr(gid), nil)
		return false
	end
	syncHeld(player)
	sfx("CareerThud", spot.Position, { Volume = 0.35, PlaybackSpeed = 1.15 })
	return true
end

-- Drop the bag's entry `index` (its `name` too, in case the bag's moved on since): its model, in
-- front of you, to be taken again.
function Storage.dropLoot(player: Player, index: any, name: any): boolean
	local ok, why = canDrop(player, true)
	if not ok then
		if why then
			notify(player, why)
		end
		return false
	elseif not ready(player) then
		return false
	end
	local b = Storage.bagOf(player)
	local i = tonumber(index)
	if not i or not b[i] or (typeof(name) == "string" and b[i].name ~= name) then
		i = nil
		for j, e in b do
			if typeof(name) == "string" and e.name == name then
				i = j
				break
			end
		end
	end
	if not i then
		return false
	end
	local at = dropSpot(player)
	if not at then
		return false
	end
	local e = table.remove(b, i) :: Entry
	mirrorBag(player)
	Storage.madeAtBase(K.Loot.spawnAt(e, at, { heist = heist() })) -- (at base camp: its own folder)
	sfx("CareerThud", at.Position, { Volume = 0.45 })
	return true
end

local function note(p: Player, text: string)
	local list = gearNotes[p]
	if not list then
		list = {}
		gearNotes[p] = list
	end
	table.insert(list, text)
end

-- settleGear's lines for each player, handed over once (Session shows them when the fade lifts).
function Storage.takeGearNotes(): { [Player]: { string } }
	local out = gearNotes
	gearNotes = {}
	return out
end

-- Is `pos` somewhere dropped gear is safe at 7 AM: the truck's back (Storage's box) or the base
-- camp's yard (Shared.BaseYard)? Defined with the boxes below.
local safeSpot: (pos: Vector3) -> (boolean, boolean)

-- Dropped gear models lying where they're safe (safeSpot: in the truck's back but never stowed,
-- or anywhere in the base yard, an order left by the bench): taken up as entries, the models
-- gone. The second list says which lay at base.
local function lyingSafe(): ({ Entry }, { [Entry]: boolean })
	local list, atBase = {}, {}
	if not K or not K.Loot then
		return list, atBase
	end
	for _, m in CollectionService:GetTagged("CareerGear") do
		if not m:IsA("Model") or not m.Parent then
			continue
		end
		local safe, yard = safeSpot(m:GetPivot().Position)
		if safe then
			local e = K.Loot.entryOf(m)
			table.insert(list, e)
			atBase[e] = yard
			m:Destroy()
		end
	end
	return list, atBase
end

-- 7 AM (Session, before endHeist): gear dropped into the truck (stowed, or lying in its back) or
-- lying in the base yard goes back to its owner (the owner gone: to the first of the crew without
-- one); everything else dropped tonight (on the ground, in someone's hands, in a car) is lost for
-- good. Returns `items` less the gear: the haul.
function Storage.settleGear(items: { Entry }): { Entry }
	local haul = {}
	local touched: { [Player]: boolean } = {}
	local nights = K and K.Game and K.Game.Nights
	local crew = if nights and typeof(nights.participants) == "function"
		then nights.participants()
		else Players:GetPlayers()
	local lying, atBase = lyingSafe()
	local all = table.clone(items)
	for _, e in lying do
		table.insert(all, e)
	end
	for _, e in all do
		local gid = e.gear
		if typeof(gid) ~= "string" then
			table.insert(haul, e)
			continue
		end
		local owner = Players:GetPlayerByUserId(tonumber(e.owner) or 0)
		local base = atBase[e] == true
		if owner and owner:GetAttribute(Shared.outAttr(gid)) == true then
			owner:SetAttribute(Shared.outAttr(gid), nil)
			note(
				owner,
				if base
					then string.format("Your %s was waiting at base.", lowerName(gid))
					else string.format("Your %s came back in the truck.", lowerName(gid))
			)
		elseif not owner and not (Shared.GearForever and (tonumber(e.owner) or 0) ~= 0) then
			-- (GEAR_FOREVER: only a found one, nobody's, finds a new owner. Somebody's who has
			-- left is still theirs: they kept it when they went.)
			for _, p in crew do
				if not Shared.owns(p, gid) then
					grantGear(p, gid, e.lent)
					touched[p] = true
					note(
						p,
						if base
							then string.format("A %s was left at base. It's yours now.", lowerName(gid))
							else string.format("A %s came back in the truck. It's yours now.", lowerName(gid))
					)
					break
				end
			end
		end
	end
	for _, p in Players:GetPlayers() do
		local gone, back = {}, {}
		for _, gid in DROPPABLE do
			if p:GetAttribute(Shared.outAttr(gid)) == true then
				if Shared.GearForever then
					-- (GEAR_FOREVER: bought is for good. It's in the kit again, wherever it lay.)
					p:SetAttribute(Shared.outAttr(gid), nil)
					table.insert(back, lowerName(gid))
				else
					loseGear(p, gid)
					table.insert(gone, lowerName(gid))
				end
			end
		end
		if #gone > 0 then
			touched[p] = true
			note(p, "Left out there, gone for good: " .. table.concat(gone, ", ") .. ".")
		end
		if #back > 0 then
			note(p, "Left out there, back in your kit: " .. table.concat(back, ", ") .. ".")
		end
	end
	for p in touched do
		saveSoon(p)
	end
	return haul
end

-- No verdict (a session over mid-job, or a new one; after 7 AM's): whatever was dropped is yours
-- again, and the models still lying about go (an order left at base too: no second one).
function Storage.forgiveGear(player: Player?)
	for _, p in if player then { player } else Players:GetPlayers() do
		for _, gid in DROPPABLE do
			if p:GetAttribute(Shared.outAttr(gid)) ~= nil then
				p:SetAttribute(Shared.outAttr(gid), nil)
			end
		end
	end
	for _, m in CollectionService:GetTagged("CareerGear") do
		if m:IsA("Model") and (not player or tonumber(m:GetAttribute("OwnerUserId")) == player.UserId) then
			m:Destroy()
		end
	end
end

-- Client Career/Inventory: { career = "Drop", gear = id } · { career = "Drop", loot = index,
-- name = name } · { career = "Drop", held = true } (whatever's in your hands: the quick-drop key).
function Storage.onRequest(player: Player, value: { [string]: any }): boolean
	if value.career == "BagTake" and TruckLoad.PHYSICAL then
		-- (the hotbar's bag page, a square picked: that thing into your hands. Career/TruckLoad)
		TruckLoad.bagTake(player, value.loot, value.name)
		return true
	end
	if value.career ~= "Drop" then
		return false
	end
	if gs:GetAttribute("CareerBrawl") then
		return true -- (a town brawl, Career/Brawl: the kit's a loan, and none of it is put down)
	end
	if typeof(value.gear) == "string" then
		Storage.dropGear(player, value.gear)
	elseif value.loot ~= nil then
		Storage.dropLoot(player, value.loot, value.name)
	elseif value.held == true then
		local gid = Shared.gearOf(player:GetAttribute("Equipped") or "Flashlight")
		if gid and Shared.droppable(player, gid) then
			Storage.dropGear(player, gid)
		end
	end
	return true
end

-- A session's start: nothing's out from before.
function Storage.reset(_difficulty: any)
	Storage.forgiveGear()
	TruckLoad.reset() -- (nor in the truck: what rode home in it last session)
	table.clear(comingHome) -- (nor in a bag)
	table.clear(broughtIn)
	Storage.clearBags()
	for m in madeAtBase do -- (nor out of a bag at base camp)
		if m.Parent then
			m:Destroy()
		end
	end
	table.clear(madeAtBase)
end

-- (Career's init hook, after Loot's: its ctx, for the truck's home at base.)
function Storage.init(_game: any, _out: any, context: any)
	ctxRef = context
end

-- (Career/TruckLoad's debug: Base.build's output, the crate and all.)
function Storage.base(): any
	return ctxRef and ctxRef.base
end

-- A heist's start (Session's startParts; the truck's already at the job): gear left lying in the
-- truck's back at base (an order by the bench) rides along in it, where it lay.
local ridesAlong: (home: CFrame) -> ()
function Storage.start(_out: any)
	-- (Shared.CareerHaul's BAG_ON_YOU, and BASE_BAG's bag filled at base camp: a town brawl leaves
	-- alone what was in a bag before it.)
	table.clear(broughtIn)
	if (Haul.BAG_ON_YOU or Haul.BASE_BAG) and gs:GetAttribute("CareerBrawl") then
		for _, p in Players:GetPlayers() do
			local b = Storage.bagOf(p)
			if #b > 0 then
				broughtIn[p] = table.clone(b)
			end
		end
	end
	local home = ctxRef and ctxRef.base and ctxRef.base.home
	if typeof(home) == "CFrame" then
		ridesAlong(home)
	end
end

-- Boxes (car, truck) ------------------------------------------------------------------------------

local function frameOf(box: Box): CFrame
	if box.kind == "car" and box.model.PrimaryPart then
		return box.model.PrimaryPart.CFrame
	end
	return box.model:GetPivot()
end

-- The model's visible extents in its own frame.
local function extents(model: Model, frame: CFrame): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local half = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p =
							frame:PointToObjectSpace(d.CFrame * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
						lo = lo:Min(p)
						hi = hi:Max(p)
					end
				end
			end
		end
	end
	if lo.X == math.huge then
		return Vector3.new(-3, 0, -6), Vector3.new(3, 5, 6)
	end
	return lo, hi
end

local function inside(box: Box, pos: Vector3): boolean
	if box.part and box.part.Parent then
		local p = box.part.CFrame:PointToObjectSpace(pos)
		local h = box.part.Size / 2 + Vector3.new(0.5, 0.5, 0.5)
		return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
	end
	local p = frameOf(box):PointToObjectSpace(pos)
	return p.X >= box.lo.X
		and p.X <= box.hi.X
		and p.Y >= box.lo.Y
		and p.Y <= box.hi.Y
		and p.Z >= box.lo.Z
		and p.Z <= box.hi.Z
end

-- (settleGear's: in the truck's back, or in the base yard; the second says the yard)
safeSpot = function(pos: Vector3): (boolean, boolean)
	local y = Shared.BaseYard
	if y and pos.X >= y.x0 and pos.X <= y.x1 and pos.Z >= y.z0 and pos.Z <= y.z1 then
		return true, true
	end
	return truck ~= nil and truck.model.Parent ~= nil and inside(truck, pos), false
end

-- (Storage.start's: the truck was parked at `home` and is at the job now. A gear model nobody
-- holds that lay in its back there is moved with it, the same spot on the floor.)
ridesAlong = function(home: CFrame)
	local box = truck
	if not box or not box.model.Parent then
		return
	end
	local now = box.model:GetPivot()
	for _, m in CollectionService:GetTagged("CareerGear") do
		if m:IsA("Model") and m.Parent and m:GetAttribute("HeldBy") == nil then
			local there = now * home:ToObjectSpace(m:GetPivot())
			if inside(box, there.Position) then
				m:PivotTo(there)
			end
		end
	end
end

local function rearPoint(box: Box): Vector3
	if box.spot and box.spot.Parent then
		return box.spot.Position
	elseif box.part and box.part.Parent then
		return box.part.Position
	end
	return frameOf(box) * box.rear
end

local function mirrorBox(box: Box)
	if box.kind == "truck" and TruckLoad.PHYSICAL then
		TruckLoad.mirror() -- (what lies in it: Stored / StoredValue / StoredCount are TruckLoad's)
		return
	end
	local n, v = #box.items, total(box.items)
	box.model:SetAttribute("Stored", plain(box.items))
	box.model:SetAttribute("StoredValue", v)
	box.model:SetAttribute("StoredCount", n)
	local text = if box.kind == "car"
		then string.format("Car trunk  %d/%d · %s", n, box.cap or CAR_SLOTS, money(v))
		else string.format("Truck  %d · %s", n, money(v))
	for _, p in box.prompts do
		p.ObjectText = text
	end
	if box.kind == "car" and box.prompts[2] then
		box.prompts[2].Enabled = heist() and n > 0 and not box.sealed
	end
end

local function boxPrompt(
	parent: Instance,
	action: string,
	key: Enum.KeyCode,
	pad: Enum.KeyCode,
	hold: number,
	offset: number
): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.KeyboardKeyCode = key
	p.GamepadKeyCode = pad
	p.HoldDuration = hold
	p.MaxActivationDistance = 7
	p.RequiresLineOfSight = false
	p.UIOffset = Vector2.new(0, offset)
	p:SetAttribute("Base", action)
	p.Parent = parent
	return p
end

local function refreshPhase(box: Box)
	local on = heist() and not box.sealed
	for i, p in box.prompts do
		p:SetAttribute("On", on)
		-- (the bag prompts' Enabled is each client's: On + something in your bag. "Unload car" is
		-- the Heartbeat's.)
		if not CollectionService:HasTag(p, PROMPT_TAG) then
			p.Enabled = on and not (box.kind == "truck" and i == 2)
		end
	end
	mirrorBox(box)
end

-- Move what fits from `from` into `box`; returns how many went.
local function moveInto(box: Box, from: { Entry }): number
	local moved = 0
	while #from > 0 and (not box.cap or #box.items < box.cap) do
		table.insert(box.items, table.remove(from, 1) :: Entry)
		moved += 1
	end
	return moved
end

local function nearestCar(to: Vector3, within: number): Box?
	local best, bestD = nil, within
	for _, c in cars do
		if c.model.Parent then
			local d = math.min((frameOf(c).Position - to).Magnitude, (rearPoint(c) - to).Magnitude)
			if d <= bestD then
				best, bestD = c, d
			end
		end
	end
	return best
end

local function attach(model: Model, kind: string): Box
	local frame = if kind == "car" and model.PrimaryPart then model.PrimaryPart.CFrame else model:GetPivot()
	local lo, hi = extents(model, frame)
	local len, h = hi.Z - lo.Z, hi.Y - lo.Y
	local override = if kind == "car"
		then model:FindFirstChild("CareerTrunk", true)
		else model:FindFirstChild("CareerBack", true) or model:FindFirstChild("LoadZone", true)
	local spot = if kind == "truck" then model:FindFirstChild("BackPrompt", true) else nil
	local box: Box = {
		kind = kind,
		model = model,
		items = {},
		cap = if kind == "car" then CAR_SLOTS else nil,
		part = if override and override:IsA("BasePart") then override else nil,
		spot = if spot and spot:IsA("BasePart") then spot else nil,
		lo = if kind == "car"
			then Vector3.new(lo.X - 0.3, lo.Y + h * 0.25, hi.Z - len * 0.33)
			else Vector3.new(lo.X - 0.5, lo.Y - 0.5, hi.Z - len * 0.6),
		hi = if kind == "car"
			then Vector3.new(hi.X + 0.3, hi.Y + 1, hi.Z + 1.5)
			else Vector3.new(hi.X + 0.5, hi.Y + 1, hi.Z + 2),
		rear = Vector3.new(0, lo.Y + h * (if kind == "car" then 0.5 else 0.3), hi.Z + 0.4),
		prompts = {},
		conns = {},
	}
	-- Where the prompts hang: the car's (invisible) root, or a little invisible anchor on the truck.
	local holder: BasePart
	if box.spot then
		holder = box.spot
	elseif box.part then
		holder = box.part
	elseif kind == "car" and model.PrimaryPart then
		holder = model.PrimaryPart
	else
		local main: BasePart? = model.PrimaryPart
		for _, d in model:GetDescendants() do
			if not main and d:IsA("BasePart") then
				main = d
			end
		end
		local a = Instance.new("Part")
		a.Name = "CareerBackAnchor"
		a.Size = Vector3.new(0.4, 0.4, 0.4)
		a.Transparency = 1
		a.CanCollide = false
		a.CanQuery = false
		a.CanTouch = false
		a.Massless = true
		a.CFrame = frame * CFrame.new(box.rear)
		if main and not main.Anchored then
			a.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = main
			w.Part1 = a
			w.Parent = a
		else
			a.Anchored = true
		end
		a.Parent = model
		box.anchor = a
		holder = a
	end
	local att = Instance.new("Attachment")
	att.Name = "CareerStore"
	att.CFrame = if box.spot or box.part
		then CFrame.identity
		else holder.CFrame:ToObjectSpace(CFrame.new(frame * box.rear))
	att.Parent = holder
	if kind == "car" then
		local load = boxPrompt(att, "Load bag", Enum.KeyCode.E, Enum.KeyCode.ButtonX, 0.4, 0)
		CollectionService:AddTag(load, PROMPT_TAG)
		local take = boxPrompt(att, "Take out", Enum.KeyCode.G, Enum.KeyCode.ButtonY, 0, 72)
		box.prompts = { load, take }
		load.Triggered:Connect(function(player)
			Storage.loadBag(player, box)
		end)
		take.Triggered:Connect(function(player)
			Storage.takeOut(player, box)
		end)
	elseif TruckLoad.PHYSICAL then
		-- (2026-12-15: nothing's handed over in one go. No "Unload bag", no "Unload car": each thing
		-- is thrown or set down in the box, the bag's from the hotbar's bag page.)
		box.prompts = {}
	else
		local unload = boxPrompt(att, "Unload bag", Enum.KeyCode.E, Enum.KeyCode.ButtonX, 0.5, 0)
		CollectionService:AddTag(unload, PROMPT_TAG)
		local fromCar = boxPrompt(att, "Unload car", Enum.KeyCode.G, Enum.KeyCode.ButtonY, 0.8, 72)
		fromCar.Enabled = false
		box.prompts = { unload, fromCar }
		unload.Triggered:Connect(function(player)
			Storage.unloadBag(player)
		end)
		fromCar.Triggered:Connect(function(player)
			Storage.unloadCar(player)
		end)
	end
	table.insert(
		box.conns,
		model.Destroying:Connect(function()
			if cars[model] == box then
				cars[model] = nil
			end
			if truck == box then
				truck = nil
			end
		end)
	)
	refreshPhase(box)
	return box
end

-- The heist car (FreeCar.spawn's model; also picked up by its "CareerCar" tag). Idempotent.
function Storage.attachCar(model: Model)
	if cars[model] then
		return
	end
	model:SetAttribute("CareerCar", true)
	cars[model] = attach(model, "car")
end

-- The getaway truck (also picked up by its "CareerTruck" tag). One at a time; idempotent.
function Storage.attachTruck(model: Model)
	if truck and truck.model == model then
		return
	end
	local old = truck and truck.items
	model:SetAttribute("CareerTruck", true)
	truck = attach(model, "truck")
	if old and truck then
		truck.items = old
		mirrorBox(truck)
	end
end

-- (Both hands on something heavy, Handling's CarryingHeavy: no bag, trunk or truck prompts. The
-- thing itself can still be thrown or set down into a trunk or the truck: tryStore.)
local function handsFull(player: Player): boolean
	local H = K and K.Handling
	if H and typeof(H.handsFull) == "function" and H.handsFull(player) then
		H.noteHandsFull(player)
		return true
	end
	return false
end

function Storage.loadBag(player: Player, box: any)
	if not heist() or box.sealed or not canUse(player) or handsFull(player) then
		return
	end
	local b = Storage.bagOf(player)
	if #b == 0 then
		notify(player, "Your bag's empty.")
		return
	end
	local moved = moveInto(box, b)
	mirrorBag(player)
	mirrorBox(box)
	if moved > 0 then
		sfx("CareerThud", rearPoint(box), { Volume = 0.55 })
	end
	if #b > 0 then
		notify(player, string.format("The car's full (%d/%d).", #box.items, box.cap or CAR_SLOTS))
	end
end

function Storage.takeOut(player: Player, box: any)
	if not heist() or box.sealed or not canUse(player) or #box.items == 0 or handsFull(player) then
		return
	end
	local e = box.items[#box.items]
	local b = Storage.bagOf(player)
	if e.size == "L" and K.Handling.canLift and not K.Handling.canLift(player) then
		K.Handling.noteTooHeavy(player) -- (it stays in the trunk)
		return
	end
	if e.gear and takeGear(player, e) then
		-- (dropped gear: back into a kit; one of your own already, it comes out into your hands below)
		table.remove(box.items)
		mirrorBox(box)
		sfx("CareerGrab", rearPoint(box), { Volume = 0.4 })
		syncHeld(player)
		return
	elseif not e.gear and e.size ~= "L" and #b < Storage.bagSize(player) then
		table.remove(box.items)
		Storage.addToBag(player, e)
		mirrorBox(box)
		sfx("CareerBagZip", rearPoint(box), { Volume = 0.45 })
		return
	end
	-- Big, no room in your bag, or gear you can't take: into your hands.
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	table.remove(box.items)
	mirrorBox(box)
	local at = root.CFrame * CFrame.new(0, -root.Size.Y / 2 - 1, -2.5)
	local m = K.Loot.spawnAt(e, at, { heist = true })
	K.Handling.grab(player, m, true)
end

function Storage.unloadBag(player: Player)
	if not heist() or not canUse(player) or not truck or handsFull(player) then
		return
	end
	local b = Storage.bagOf(player)
	if #b == 0 then
		notify(player, "Your bag's empty.")
		return
	end
	moveInto(truck, b)
	mirrorBag(player)
	mirrorBox(truck)
	sfx("CareerThud", rearPoint(truck), { Volume = 0.6, PlaybackSpeed = 0.9 })
end

function Storage.unloadCar(player: Player)
	if not heist() or not canUse(player) or not truck or handsFull(player) then
		return
	end
	local car = nearestCar(rearPoint(truck), CAR_NEAR)
	if not car then
		notify(player, "Bring the car up to the truck.")
		return
	end
	if #car.items == 0 then
		notify(player, "The car's empty.")
		return
	end
	moveInto(truck, car.items)
	mirrorBox(car)
	mirrorBox(truck)
	sfx("CareerThud", rearPoint(truck), { Volume = 0.7, PlaybackSpeed = 0.85 })
end

-- Career/DropBoxes' say on a loot model let go at `pos` that's in neither the truck nor a trunk
-- (Shared.CareerHaul's DROP_BOXES): true, a drop box took it and the model's gone.
local letGo: ((model: Model, pos: Vector3, by: Player?) -> boolean)? = nil

function Storage.onLetGo(fn: (model: Model, pos: Vector3, by: Player?) -> boolean)
	letGo = fn
end

-- Handling: a loot model let go at `pos`. True if it went into a trunk, the truck or a drop box
-- (and is gone).
function Storage.tryStore(model: Instance, pos: Vector3, by: Player?): boolean
	if not heist() or not model:IsA("Model") or not CollectionService:HasTag(model, "CareerLoot") then
		return false
	end
	local list = {}
	if truck then
		table.insert(list, truck)
	end
	for _, c in cars do
		table.insert(list, c)
	end
	for _, box in list do
		if box.model.Parent and not box.sealed and inside(box, pos) then
			if box.kind == "truck" and TruckLoad.PHYSICAL then
				TruckLoad.entering(model) -- (it stays what it is, lying in the box: loaded while it does)
				return false
			end
			if box.cap and #box.items >= box.cap then
				if by and os.clock() - (fullNote[by] or 0) > 4 then
					fullNote[by] = os.clock()
					notify(by, string.format("The car's full (%d/%d).", #box.items, box.cap))
				end
				return false
			end
			table.insert(box.items, K.Loot.entryOf(model))
			model:Destroy()
			mirrorBox(box)
			sfx("CareerThud", pos, { Volume = 0.6 })
			return true
		end
	end
	-- (Shared.CareerHaul's DROP_BOXES: not the truck's and no trunk's, so a drop box's if it's at one)
	if letGo then
		local ok, took = pcall(letGo, model, pos, by)
		if not ok then
			warn("[Career/Storage] a drop box's catch:", took)
		end
		return ok and took == true
	end
	return false
end

-- For A, at 7 am: what's in the truck ({ id, name, value, size }), then clear it.
function Storage.truckItems(): { Entry }
	if truck and TruckLoad.PHYSICAL then
		-- (what lies in its box now: taken up, or with Shared.CareerTruck's RIDES_HOME left lying
		-- there to come home in it, each entry carrying its model as `rode`)
		return TruckLoad.pack(truck.items)
	end
	return if truck then table.clone(truck.items) else {}
end

-- (Career/TruckLoad: is `pos` in the truck's back?)
function Storage.inTruck(pos: Vector3): boolean
	return truck ~= nil and truck.model.Parent ~= nil and inside(truck, pos)
end

-- Is `model` loaded: with Shared.CareerTruck's PHYSICAL, a loot model lying in the truck's box?
-- (Career/Moped asks: a moped carried in stays loot there, and isn't stood up as a moped again.)
function Storage.loaded(model: Instance): boolean
	return TruckLoad.PHYSICAL and TruckLoad.loaded(model)
end

function Storage.clearTruck()
	if truck then
		truck.items = {}
		mirrorBox(truck)
	end
end

function Storage.clearCars()
	for model, c in cars do
		c.items = {}
		if model.Parent then
			mirrorBox(c)
		else
			cars[model] = nil
		end
	end
end

-- A car gone up (Career/Wrecks): the trunk's blown open, everything in it thrown out round the
-- wreck (`at`), and it's no trunk any more (its prompts go; nothing more is stowed in it).
function Storage.spillCar(model: Model, at: Vector3)
	local box = cars[model]
	if not box then
		return
	end
	cars[model] = nil
	local items = box.items
	box.items = {}
	for _, c in box.conns do
		c:Disconnect()
	end
	for _, p in box.prompts do
		p:Destroy()
	end
	box.prompts = {}
	if box.anchor then
		box.anchor:Destroy()
	end
	model:SetAttribute("Stored", nil)
	model:SetAttribute("StoredValue", 0)
	model:SetAttribute("StoredCount", 0)
	if #items == 0 or not heist() then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { model }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	for i, e in items do
		local a = (i / #items) * math.pi * 2 + math.random() * 0.6
		local r = 5 + (i % 4) * 1.8 + math.random() * 1.5
		local p = at + Vector3.new(math.cos(a) * r, 4, math.sin(a) * r)
		local hit = workspace:Raycast(p, Vector3.new(0, -16, 0), params)
		local floor = if hit then hit.Position else p - Vector3.new(0, 5, 0)
		pcall(K.Loot.spawnAt, e, CFrame.new(floor) * CFrame.Angles(0, a, 0), { heist = true })
	end
end

function Storage.truckModel(): Model?
	return truck and truck.model
end

-- 7 AM (Session, before the car goes; Shared.CareerHaul's TRUNK_COMES_HOME): the loot in the
-- trunk of the crew's own car (the one tagged "CareerCar"; a wreck's sealed trunk the new car
-- hasn't come for is that still), handed over for the haul and taken out of the trunk. Dropped
-- gear stays in it, for the morning's own rules. `peek`: only counted, nothing taken.
function Storage.trunkHome(peek: boolean?): { Entry }
	local out: { Entry } = {}
	for model, c in cars do
		if not CollectionService:HasTag(model, "CareerCar") then
			continue
		end
		local stay: { Entry } = {}
		for _, e in c.items do
			table.insert(if e.gear == nil then out else stay, e)
		end
		if not peek then
			c.items = stay
			if model.Parent then
				mirrorBox(c)
			end
		end
	end
	return out
end

-- 7 AM, at base camp (Session's unload; Shared.CareerHaul's TRUNK_COMES_HOME): what the truck
-- brought home that didn't ride lying in its box (a trunk's things, what its stack had no room
-- for, a bag emptied into the haul) is stood on the pad behind its ramp as the things they are:
-- each on the ground or on another, big ones first, in rows (Base.heapSpace, Career/Stack).
-- Returns the model each entry became; an entry with none (no room on the pad) is Session's to
-- lay out as it always did.
function Storage.heapHome(items: { any }): { [any]: Model }
	local made: { [any]: Model } = {}
	if not Haul.TRUNK_COMES_HOME or not K then
		return made
	end
	local loose: { any } = {}
	for _, it in items do
		if typeof(it) == "table" and it.gear == nil and typeof(it.rode) ~= "Instance" then
			table.insert(loose, it)
		end
	end
	if #loose == 0 then
		return made
	end
	local rank = { L = 1, M = 2, S = 3 }
	table.sort(loose, function(a, b)
		local ra, rb = rank[a.size] or 2, rank[b.size] or 2
		if ra ~= rb then
			return ra < rb
		elseif a.id ~= b.id then
			return tostring(a.id) < tostring(b.id)
		end
		return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
	end)
	local space = Base.heapSpace()
	local models, stood = Stack.place(K, loose, {
		frame = space.frame,
		lo = space.lo,
		hi = space.hi,
		face = space.face,
		fromFar = space.fromFar,
		heist = false,
	})
	for i, m in models do
		made[stood[i]] = m
	end
	return made
end

-- The crew's car, back (Shared.CareerHaul's CAR_COMES_BACK; Career/Layby) ----------------------------

-- `model`'s trunk shut on what's in it (a wreck burning): nothing goes in or comes out, its
-- prompts are off, the drop-off bay passes it by. How many things are in it (nil: no trunk).
function Storage.sealTrunk(model: Model): number?
	local box = cars[model]
	if not box then
		return nil
	end
	box.sealed = true
	refreshPhase(box)
	return #box.items
end

-- Everything in `from`'s trunk into `to`'s, the entries themselves, and `from` is left with no
-- trunk at all (as spillCar leaves a wreck). How many went; nil, and nothing touched, if either
-- has no trunk.
function Storage.moveTrunk(from: Model, to: Model): number?
	local a, b = cars[from], cars[to]
	if not a or not b or a == b then
		return nil
	end
	local items = a.items
	a.items = {}
	for _, e in items do
		table.insert(b.items, e)
	end
	mirrorBox(b)
	Storage.spillCar(from, from:GetPivot().Position) -- (nothing left in it to spill: its trunk goes)
	return #items
end

-- The drop-off bay (Shared.CareerHaul's DROP_OFF; Career/Layby) --------------------------------------

-- Every trunk there is, and how many things are in each.
function Storage.trunks(): { { model: Model, count: number } }
	local list = {}
	for model, c in cars do
		if model.Parent and not c.sealed then
			table.insert(list, { model = model, count = #c.items })
		end
	end
	return list
end

-- What Storage holds for the truck with no place in its box: the list itself (Career/TruckLoad
-- takes each entry off it as it stands it in the box). Empty with no truck.
function Storage.stowed(): { Entry }
	return if truck then truck.items else {}
end

-- `model`'s trunk emptied into the truck, all of it at once: how many things went and what
-- they're worth (0, 0: nothing in it, no truck, or not on a job). Nothing's in between: an entry
-- is the trunk's until it's the truck's.
function Storage.unloadTrunk(model: Model): (number, number)
	local box = cars[model]
	local to = truck
	if not box or #box.items == 0 or not to or not to.model.Parent or not heist() then
		return 0, 0
	end
	local items = box.items
	box.items = {}
	for _, e in items do
		table.insert(to.items, e)
	end
	mirrorBox(box)
	mirrorBox(to)
	if TruckLoad.PHYSICAL then
		TruckLoad.stand() -- (stood in the box, a few at a time)
	end
	return #items, total(items)
end

-- The drop boxes' (Shared.CareerHaul's DROP_BOXES; server Career/DropBoxes) ---------------------------

-- "Unload bag" at a drop box: `player`'s whole bag, handed over and emptied. Nil: not now (not on
-- a job, down, in a seat, both hands full, or nothing in it: they're told).
function Storage.bagOut(player: Player): { Entry }?
	if not heist() or not canUse(player) or handsFull(player) then
		return nil
	end
	if #Storage.bagOf(player) == 0 then
		notify(player, "Your bag's empty.")
		return nil
	end
	return Storage.takeBag(player)
end

-- What the drop boxes took, into the truck: held for it as a trunk the bay emptied into it is
-- (counted on the clock's line, home with it), and stood in its cargo box a few at a time
-- (`stand` false: left held, for the truck that's leaving this minute: Session's 7 AM, the phase
-- "Return" by then). False with no truck: nothing went, and the entries are still the caller's.
-- An entry is a box's until it's the truck's, never both.
function Storage.stow(entries: { Entry }, stand: boolean?): boolean
	local to = truck
	if not to or not to.model.Parent then
		return false
	end
	for _, e in entries do
		table.insert(to.items, e)
	end
	mirrorBox(to)
	if TruckLoad.PHYSICAL and stand ~= false and heist() then
		TruckLoad.stand()
	end
	return true
end

-- 7 am (Session): whatever's still in a bag or the car didn't make it. (The truck's separate:
-- truckItems, settleGear, then clearTruck.) Anything dropped still pending (settleGear has had
-- its say at 7 AM; a session ending mid-job never does) is forgiven.
function Storage.endHeist()
	Storage.clearBags()
	Storage.clearCars()
	Storage.forgiveGear()
end

-- Your bag's contents, handed over and emptied (the base camp's "Empty your bag in").
function Storage.takeBag(player: Player): { Entry }
	local b = Storage.bagOf(player)
	Storage.clearBag(player)
	return b
end

-- Base camp's bag (Shared.CareerHaul's BASE_BAG) -----------------------------------------------------

local inCrate: { [Player]: boolean } = {}
local crateFull: { [Player]: number } = {}

-- `player`'s whole bag into the sell crate: each thing stood in it as the object it is (the base
-- camp's loot, for the lever to sell), against the far wall first, the way in left clear. What
-- there's no room for stays in the bag. How many went and what they're worth.
function Storage.bagIntoCrate(player: Player): (number, number)
	local space = if Haul.BASE_BAG then Base.crateSpace() else nil
	local b = Storage.bagOf(player)
	if not space or #b == 0 or gs:GetAttribute("CareerPhase") ~= "Base" then
		return 0, 0
	end
	local models, stood, left = Stack.place(K, table.clone(b), {
		frame = space.frame,
		lo = space.lo,
		hi = space.hi,
		face = space.face,
		heist = false,
	})
	bags[player] = left
	mirrorBag(player)
	for _, m in models do
		madeAtBase[m] = true
	end
	local n, worth = #stood, total(stood)
	if n > 0 then
		sfx("CareerCrateThud", space.frame.Position + Vector3.new(0, 2, 0), { Volume = 0.5 })
		notify(
			player,
			string.format(
				"Dropped %d %s in the sell crate · %s.%s",
				n,
				if n == 1 then "thing" else "things",
				money(worth),
				if #left > 0 then string.format(" No room for the other %d: still in your bag.", #left) else ""
			)
		)
	elseif os.clock() - (crateFull[player] or 0) > 4 then
		crateFull[player] = os.clock()
		notify(player, "The crate's full. Pull the lever, then step in again.")
	end
	return n, worth
end

-- Who's stepped into the crate since the last look: their bag goes in. Once a step: somebody
-- standing in it who bags a thing out of it keeps it till they step out and in again.
local function crateStep()
	local space = if gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Base"
		then Base.crateSpace()
		else nil
	if not space then
		if next(inCrate) then
			table.clear(inCrate)
		end
		return
	end
	for _, p in Players:GetPlayers() do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local within = r ~= nil
			and r:IsA("BasePart")
			and p:GetAttribute("Status") == "Alive"
			and space.inside(r.Position) == true
		if within and not inCrate[p] then
			inCrate[p] = true
			Storage.bagIntoCrate(p)
		elseif not within and inCrate[p] then
			inCrate[p] = nil
		end
	end
end

-- What's still to be sold that isn't the haul lying about (Session's baseGoal): the things in the
-- crew's bags, and what's come out of a bag at base camp and lies there still.
function Storage.toSell(): number
	local n = 0
	for _, p in Players:GetPlayers() do
		if inCareerRound(p) then
			n += #Storage.bagOf(p)
		end
	end
	for m in madeAtBase do
		if m.Parent then
			n += 1
		end
	end
	return n
end

-- (Career's onPlayerDied hook: the bag spills where you went down.)
-- (Shared.Economy's DOWN_KEEPS_BAG, 2026-12-15: it doesn't. A fall leaves the bag on them:
-- server/Round has marked them "Dead" by now. The same hook from somebody going back to the lobby,
-- still "Alive", drops it as ever; somebody quitting has theirs spilt by PlayerRemoving, below.)
function Storage.onPlayerDied(player: Player, position: Vector3?)
	if Economy.DOWN_KEEPS_BAG and player:GetAttribute("Status") == "Dead" then
		return
	end
	Storage.dropBag(player, if typeof(position) == "Vector3" then CFrame.new(position) else nil)
end

-- Loot.init calls this with { Game, root, Loot, Storage, Handling }.
function Storage.setup(k: any)
	K = k
	TruckLoad.setup(k)
	-- The car and the truck, by their tags (Session / Base set them), as well as attach*().
	local function tagged(tag: string, fn: (Model) -> ())
		local function try(inst: Instance)
			if inst:IsA("Model") then
				fn(inst)
			end
		end
		for _, inst in CollectionService:GetTagged(tag) do
			try(inst)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(try)
	end
	tagged("CareerCar", Storage.attachCar)
	tagged("CareerTruck", Storage.attachTruck)
	-- (What the kit's made of: bought, used up, left at base, dropped, lost, the headlamp, the Bag
	-- level: Shared.isKitAttr. BagKit and BagSize follow it, and so does what's in your hands.)
	local function watch(player: Player)
		mirrorBag(player)
		player.AttributeChanged:Connect(function(name)
			if Shared.isKitAttr(name) then
				mirrorBag(player)
				syncHeld(player)
			elseif name == "Equipped" or name == "FlashlightOn" or name == "Status" then
				syncHeld(player)
			end
		end)
		-- (the hand torch is built again with a new body, or the avatar's late load: hidden again)
		local function torchWatch(char: Model)
			char.ChildAdded:Connect(function(child)
				if child.Name == "HeldFlashlight" then
					task.defer(syncHeld, player)
				end
			end)
			task.defer(syncHeld, player)
		end
		player.CharacterAdded:Connect(torchWatch)
		if player.Character then
			task.spawn(torchWatch, player.Character)
		end
		-- Died on a heist: the bag spills where you fell (A / D may also call dropBag; it's a no-op then).
		local function hook(char: Model)
			local h = char:WaitForChild("Humanoid", 10) :: Humanoid?
			if h then
				h.Died:Connect(function()
					local r = char:FindFirstChild("HumanoidRootPart") :: BasePart?
					-- (Shared.Economy's DOWN_KEEPS_BAG: no fall spills it)
					if gs:GetAttribute("Mode") == "Career" and not Economy.DOWN_KEEPS_BAG then
						Storage.dropBag(player, r and r.CFrame)
					end
				end)
			end
		end
		player.CharacterAdded:Connect(hook)
		if player.Character then
			task.spawn(hook, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		task.spawn(watch, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		Storage.dropBag(player, r and r.CFrame)
		bags[player] = nil
		comingHome[player] = nil
		broughtIn[player] = nil
		fullNote[player] = nil
		nextDrop[player] = nil
		gearNotes[player] = nil
		inCrate[player] = nil
		crateFull[player] = nil
	end)
	-- (Shared.CareerHaul's BASE_BAG: who's stepped into the sell crate)
	if Haul.BASE_BAG then
		local since = 0
		RunService.Heartbeat:Connect(function(dt)
			since += dt
			if since < Haul.Crate.Tick then
				return
			end
			since = 0
			local ok, err = pcall(crateStep)
			if not ok then
				warn("[Career/Storage] crate:", err)
			end
		end)
	end
	-- (Out of career mode the torch is always in hand again: Night 1's never changes.)
	gs:GetAttributeChangedSignal("Mode"):Connect(function()
		for _, p in Players:GetPlayers() do
			task.spawn(syncHeld, p)
		end
	end)
	gs:GetAttributeChangedSignal("CareerPhase"):Connect(function()
		-- (BAG_ON_YOU: home, the bags are their owners' again; the session over, they're empty)
		local phase = gs:GetAttribute("CareerPhase")
		if phase ~= "Return" and next(comingHome) then
			table.clear(comingHome)
		end
		if (phase == "Base" or phase == nil) and next(broughtIn) then
			table.clear(broughtIn)
		end
		if phase == nil then
			Storage.clearBags()
		end
		for _, c in cars do
			refreshPhase(c)
		end
		if truck then
			refreshPhase(truck)
		end
	end)
	-- "Unload car" only shows with a loaded car parked at the truck.
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.4 or not truck then
			return
		end
		acc = 0
		local p = truck.prompts[2]
		if p then
			local car = if heist() then nearestCar(rearPoint(truck), CAR_NEAR) else nil
			local on = car ~= nil and #car.items > 0
			if p.Enabled ~= on then
				p.Enabled = on
			end
		end
	end)
end

-- Studio: `night career crate` (what's in the sell crate, your bag, whether you're in it) ·
-- `crate drop` (your bag into it now, as a step in does) ·
-- `night career trunk` (every trunk: how many in it, of how many, worth what) · `trunk <n>`
-- (n things, any kinds, into the crew's car's trunk, or the nearest car's) · `trunk Id,Id,...`
-- (those) · `trunk clear` · `trunk home` (what would come home out of the crew's car's trunk if
-- the truck left now: nothing's taken) ·
-- `night career kit` (your kit, the loot bag, what's out or lost) · `kit lose <id>` (lost for
-- good, to try buying it again) · `kit find <id>` (yours again) · `drop <id>` / `drop loot [n]` /
-- `drop held` (as the inventory does) · `drop settle` (7 AM's verdict on what's dropped, now).
function Storage.debug(d: { [string]: any })
	TruckLoad.debug(d) -- (`career truck ...`)
	d.crate = function(player: Player, arg: any): string
		local b = ctxRef and ctxRef.base
		if not b or typeof(b.crateCF) ~= "CFrame" then
			return "no crate"
		end
		local went = ""
		if tostring(arg or "") == "drop" then
			local n, worth = Storage.bagIntoCrate(player)
			went = string.format("dropped %d (%s) · ", n, money(worth))
		end
		local n, worth, gear = 0, 0, 0
		for _, m in Base.crateContents(b.crateCF, b.crateSize) do
			if m:GetAttribute("GearId") ~= nil then
				gear += 1
			else
				n += 1
				worth += math.max(0, tonumber(m:GetAttribute("Value")) or 0)
			end
		end
		local made = 0
		for m in madeAtBase do
			if m.Parent then
				made += 1
			end
		end
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local space = Base.crateSpace()
		return string.format(
			"%scrate: %d to sell, %s (and %d of the crew's gear) · your bag %d/%d, %s · you're %s it · %d made at base out of bags · %d still to sell off the heap",
			went,
			n,
			money(worth),
			gear,
			#Storage.bagOf(player),
			Storage.bagSize(player),
			money(total(Storage.bagOf(player))),
			if not space then "(BASE_BAG off) outside" elseif r and space.inside(r.Position) then "in" else "outside",
			made,
			Storage.toSell()
		)
	end
	d.trunk = function(player: Player, arg: any): string
		local what = tostring(arg or "")
		-- (the crew's car, else the nearest trunk to you)
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local box: Box? = nil
		local near = math.huge
		for model, c in cars do
			if not model.Parent then
				continue
			end
			local dist = if r then (frameOf(c).Position - r.Position).Magnitude else 0
			if CollectionService:HasTag(model, "CareerCar") then
				dist = -1
			end
			if dist < near then
				box, near = c, dist
			end
		end
		if what == "home" then
			local list = Storage.trunkHome(true)
			return string.format(
				"TRUNK_COMES_HOME %s · if the truck left now: %d %s, %s, out of the crew's car's trunk and into the haul",
				tostring(Haul.TRUNK_COMES_HOME),
				#list,
				if #list == 1 then "thing" else "things",
				money(total(list))
			)
		end
		if what ~= "" and not box then
			return "no trunk"
		end
		if box and what == "clear" then
			box.items = {}
		elseif box and tonumber(what) then
			for _ = 1, tonumber(what) :: number do
				if #box.items >= (box.cap or math.huge) then
					break
				end
				table.insert(box.items, K.Loot.entryFor(K.Loot.pick(nil)))
			end
		elseif box and what ~= "" then
			for id in string.gmatch(what, "[^,%s]+") do
				local kind = K.Loot.kind(id)
				if kind and #box.items < (box.cap or math.huge) then
					table.insert(box.items, K.Loot.entryFor(kind))
				end
			end
		end
		if box then
			mirrorBox(box)
		end
		local rows = {}
		for model, c in cars do
			if model.Parent and (c == box or #c.items > 0) then
				local big = 0
				for _, e in c.items do
					if e.size == "L" then
						big += 1
					end
				end
				table.insert(
					rows,
					string.format(
						"%s%s %d/%d (%d big) %s",
						model.Name,
						if c == box then "*" else "",
						#c.items,
						c.cap or 0,
						big,
						money(total(c.items))
					)
				)
			end
		end
		return if #rows > 0 then table.concat(rows, " | ") else "no trunk with anything in it"
	end
	d.kit = function(player: Player, arg: any): string
		local what, id = string.match(tostring(arg or ""), "^(%a+)%s*(%w*)")
		if what == "lose" and id and Shared.kitKind(id) then
			loseGear(player, id)
			saveSoon(player)
		elseif what == "find" and id and Shared.kitKind(id) then
			grantGear(player, id)
			saveSoon(player)
		end
		local names, out, lost = {}, {}, {}
		for _, k in Shared.kitList(player) do
			table.insert(names, k.id .. (if k.count then " ×" .. k.count else ""))
		end
		for _, gid in DROPPABLE do
			if player:GetAttribute(Shared.outAttr(gid)) == true then
				table.insert(out, gid)
			end
			if not Shared.owns(player, gid) then
				table.insert(lost, gid)
			elseif not Shared.kitOn(player, gid) then
				table.insert(out, gid .. " (at base)")
			end
		end
		return string.format(
			"kit: %s · loot bag %d/%d · out: %s · not yours: %s",
			if #names > 0 then table.concat(names, ", ") else "none",
			#Storage.bagOf(player),
			Shared.bagSize(player),
			if #out > 0 then table.concat(out, ", ") else "none",
			if #lost > 0 then table.concat(lost, ", ") else "none"
		)
	end
	d.drop = function(player: Player, arg: any): string
		local what, n = string.match(tostring(arg or ""), "^(%a+)%s*(%d*)")
		if what == "settle" then
			local left = Storage.settleGear(Storage.truckItems())
			if truck then
				truck.items = left
				mirrorBox(truck)
			end
			for p, lines in Storage.takeGearNotes() do
				notify(p, table.concat(lines, " "))
			end
			return "settled: " .. tostring(d.kit(player))
		elseif what == "loot" then
			local i = tonumber(n) or #Storage.bagOf(player)
			return if Storage.dropLoot(player, i, nil) then "dropped loot " .. i else "no (bag empty, or not now)"
		elseif what == "held" then
			Storage.onRequest(player, { career = "Drop", held = true })
			return tostring(d.kit(player))
		elseif what then
			return if Storage.dropGear(player, what)
				then "dropped " .. what
				else "no (" .. what .. " isn't on you, or not now: heist only)"
		end
		return "drop <id>|loot [n]|held|settle"
	end
end

return Storage
