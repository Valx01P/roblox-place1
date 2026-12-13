-- ModuleScript → Server.Nights.Career.Creatures
-- The things out in the dark round the neighborhood (docs/CAREER.md, phase 2, part M): the
-- Minions kinds Career fields, where they can stand, and the big one's brain. Career/Monsters (the
-- director) decides when, where and how many; this says what each one is and does. A library: it
-- has none of the part hooks (init, start, stop, reset, debug...), so Career/init finds nothing to
-- call in it.
--
-- The kinds, most common first (Monsters' table):
--   Creep    cave creeps in groups, plain and pale bodies mixed (Night 1's own def: Night1/Creeps.def)
--   Grinner  the long-legged grinning thing (Career's own since phase 1): trails you tree to tree
--   Hall     the tall thin thing from the school's halls, out here in the dark: a beam pins it,
--            then it slinks off and comes round again (from Night1/Enemies' hallHold)
--   Cultist  robed, in groups of 3–5 on the sidewalks and the dark edges from the heist's start
--            (Creatures.cultists; not the encounters). Passive: they stop and stare. Hit one and
--            the group comes for you with daggers; they cut, then take you (the cell) instead of
--            killing you (phase 2c)
--   Gnome    lawn gnomes at the yards' dark edges that only move while nobody's looking at them
--            (the old Night 4 gnomes)
--   Dog      woods dogs, a pair now and then (a minor kind: Night 4's, copied in phase 1)
--   Bigfoot  the big one, after the crew has killed a grinner tonight, once a night (a copy of
--            Night1/Bigfoot's brain: its charge, the rear-up in a torch beam, the creep calls, its
--            second wind and its kill, Night1/Bigfoot.KILL)
--   Called   grinners the teacher calls out of the trees (Monsters): tougher and quicker
--   Shade, Skinwalker, Brute  (2026-12-12, see bruteDef): a silent masked stalker a beam
--            drives back, a pale one that trails you with a person's sounds and charges a beam,
--            and a slow, loud, very tough thing covered in faces that knocks you flat
-- Every kind but the cultists heals when it's let be (Minions' regen: 8 s after its last hurt, a
-- tenth of its health a second back up to full; the big one not while it's playing dead).
-- No ghost kids, no rats, no bats. The abandoned house's own (Creatures.stockHouse) are the same
-- bodies in house variants (creatures only, no cultists): dormant at its spots until someone's
-- inside or its boards come off, and they never leave its grounds. With its cell (house.cell),
-- 2–3 on the cellar floor wait for the cell door instead, and the cell gets its key and lock.
-- Every outdoor kind keeps out of the lit houses and the truck's back: one that's in at a door
-- turns round and goes back out, whoever it was after in there it lets be, and nobody inside is
-- seen from out here. Each reads as its Night 1 / Night 4 namesake to the rest of the game
-- (Minions' alias: the car, first-sight thoughts). They all go round parked cars and keep out of
-- fire on the ground (server/Steer: Minions' walking, and this file's own `steer`; the cultists'
-- ring round a car stands beside it), charging through only for someone right there (Minions).
--
--   Creatures.setup(Game, map, hooks)   once at build (defines the kinds). hooks (all optional):
--       onGrinnerDeath(model, killer?), mayCall(): boolean (false: no new ones, 6 AM on),
--       inTruck(pos): boolean
--   Creatures.K                     key → Minions kind
--   Creatures.spawnOne(key, feet, toward?) -> Model?      one, tracked
--   Creatures.group(key, at, n, spread?, toward?) -> { Model }
--   Creatures.bigfoot(who, dist?) -> Model?              the big one, in the trees near `who`
--   Creatures.called(at, n, lureTo?) -> { Model }        the teacher's grinners
--   Creatures.stockHouse(house) -> number · Creatures.houseTick() · Creatures.wakeHouse(why?)
--   Creatures.houseNoise(pos, radius) · Creatures.openCell() · Creatures.houseReport()
--   Creatures.cultists(n, near?) -> number · Creatures.cultReport() · Creatures.take(player)
--   Creatures.provokeNearest(player) · Creatures.wounds() (Career/Wounds, if it's there)
--   Creatures.carHit(model, car)    the big one driven into: it rears up and roars
--   Creatures.tracked()  { [Model]: Info } · Creatures.alive(filter?) · Creatures.newNight()
--   Creatures.wildSpot / streetSpot / yardSpot / spotNear, refuge, houseAt, hidden, ground

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Server = script.Parent.Parent.Parent
local EnemyRig = require(Server.EnemyRig)
local Steer = require(Server.Steer)
local Night1 = Server.Nights:FindFirstChild("Night1")

local Creatures = {}

local K = {
	Creep = "CareerCaveCreep",
	Grinner = "CareerGrinner",
	Called = "CareerCalledGrinner",
	Hall = "CareerHallCreep",
	Cultist = "CareerCultist",
	Gnome = "CareerGnome",
	Dog = "CareerDog",
	Bigfoot = "CareerBigfoot",
	Brute = "CareerBrute",
	Shade = "CareerShade",
	Skinwalker = "CareerSkinwalker",
	-- The abandoned house's (Creatures.stockHouse).
	HouseCreep = "CareerHouseCreep",
	HouseGrinner = "CareerHouseGrinner",
	HouseHall = "CareerHouseHall",
}
Creatures.K = K

local V3 = Vector3.new
local RAD = math.rad

local GIVE_UP = 15 -- seconds one lets you be once you're in a lit house (or the truck)
local REGEN = true -- (Minions' def.regen: server/Regen's 8 s after the last hurt, then 10% a second)
local TRUCK_SAFE = 12
local CREEP_BOX = V3(2.6, 6.5, 2.6) -- (room to stand, for a spawn)
local BIG_BOX = V3(4, 10, 4)

-- State --------------------------------------------------------------------------------------------

local Game: any = nil
local map: any = nil
local hooks: { [string]: any } = {}
local defined = false
local rng = Random.new()

type Info = { key: string, at: number, group: number?, house: boolean?, called: boolean? }
local tracked: { [Model]: Info } = {}
local groupN = 0
local groups: { [number]: { Model } } = {}

-- Helpers ------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end

local function flatDist(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

local function rand(a: number, b: number): number
	return a + rng:NextNumber() * (b - a)
end

local function sfx(name: string, where: Vector3 | BasePart, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, where, props)
end

-- Heard a long way off (the big one's call, its arrival): that's how you find it.
local FAR = { RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 30, RollOffMaxDistance = 320 }
local function farSfx(name: string, where: Vector3 | BasePart, volume: number, speed: number)
	local p = table.clone(FAR) :: { [string]: any }
	p.Volume = volume
	p.PlaybackSpeed = speed
	sfx(name, where, p)
end

local function survivors(): { Player }
	return if Game and Game.Survivors then Game.Survivors.alivePlayers() else {}
end

local function rootOf(p: Player): BasePart?
	return if Game and Game.Survivors then Game.Survivors.root(p) else nil
end

local function participants(): number
	local ok, list = pcall(function()
		return Game.Nights.participants()
	end)
	return math.max(1, if ok and type(list) == "table" then #list else #survivors())
end

local function riding(p: Player): boolean
	if p:GetAttribute("Riding") then
		return true
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

local function onFoot(p: Player): boolean
	return Game.Survivors.isAlive(p)
		and not p:GetAttribute("Hidden")
		and not p:GetAttribute("CareerCuffing") -- (a cop's arresting them: nothing else goes for them)
		and not riding(p)
end

-- Who it's after (or trailing), and where they are.
local function targetOf(model: Model): (Player?, BasePart?)
	local tid = model:GetAttribute("TargetId")
	if typeof(tid) ~= "number" or tid == 0 then
		return nil, nil
	end
	local p = Players:GetPlayerByUserId(tid)
	if not p or not Game.Survivors.isAlive(p) then
		return nil, nil
	end
	return p, rootOf(p)
end

-- Rays that only stop at the world (not at anyone, any creature, a resident or a cop).
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function ignoreList(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, name in { "Minions", "CareerResidents", "CareerPolice" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	if Game and Game.Monster then
		for _, m in Game.Monster.models() do
			table.insert(list, m)
		end
	end
	return list
end

local function refreshRays()
	rayParams.FilterDescendantsInstances = ignoreList()
end

local function clearLine(a: Vector3, b: Vector3): boolean
	return workspace:Raycast(a, b - a, rayParams) == nil
end

-- The ground under `p` (from 60 above), or nil: water, too steep, nothing.
function Creatures.ground(p: Vector3): Vector3?
	refreshRays()
	local hit = workspace:Raycast(p + V3(0, 60, 0), V3(0, -160, 0), rayParams)
	if not hit or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.7 then
		return nil
	end
	return hit.Position
end
local ground = Creatures.ground

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = true

-- Nothing solid where a body of `size` would stand on `feet`.
local function roomFor(feet: Vector3, size: Vector3): boolean
	local list = ignoreList()
	table.insert(list, workspace.Terrain)
	overlap.FilterDescendantsInstances = list
	local box = CFrame.new(feet + V3(0, size.Y / 2 + 0.4, 0))
	return #workspace:GetPartBoundsInBox(box, size, overlap) == 0
end

-- Houses: inside one (its `inside` boxes), the abandoned one too with `any`.
local function inBox(box: BasePart, p: Vector3): boolean
	local l = box.CFrame:PointToObjectSpace(p)
	local h = box.Size / 2
	return math.abs(l.X) <= h.X and math.abs(l.Z) <= h.Z and l.Y >= -h.Y - 2 and l.Y <= h.Y + 1
end

function Creatures.houseAt(p: Vector3, any: boolean?): any?
	for _, house in (map and map.Houses) or {} do
		if any or house.kind ~= "Abandoned" then
			for _, box in house.inside or {} do
				if typeof(box) == "Instance" and box:IsA("BasePart") and box.Parent and inBox(box, p) then
					return house
				end
			end
		end
	end
	return nil
end
local houseAt = Creatures.houseAt

-- On the abandoned house's grounds: in it (any floor, the cellar too), or within `pad` of its
-- creatures' leash (they chase out to the leash and a little past it).
local function oldHouseGrounds(p: Vector3, pad: number): boolean
	for _, house in (map and map.Houses) or {} do
		if house.kind ~= "Abandoned" then
			continue
		end
		for _, box in house.inside or {} do
			if typeof(box) == "Instance" and box:IsA("BasePart") and box.Parent and inBox(box, p) then
				return true
			end
		end
		local leash = house.leash
		local c = if type(leash) == "table" and typeof(leash.center) == "Vector3" then leash.center else nil
		local r = if type(leash) == "table" then tonumber(leash.radius) else nil
		if c and r and Vector2.new(p.X - c.X, p.Z - c.Z).Magnitude < r + pad then
			return true
		end
	end
	return false
end

-- A life lost, back on their feet (by the truck, or where they fell): nothing out here goes for
-- them for RESPAWN_GRACE seconds, so they can move before anything's on them again. (The arrival
-- spots are past TRUCK_SAFE: a creep waiting there took a fresh life before it could step.)
local RESPAWN_GRACE = 8
function Creatures.onPlayerRespawned(player: Player)
	for m in tracked do
		if m.Parent then
			pcall(Game.Minions.forget, m, player, RESPAWN_GRACE)
		end
	end
end

-- Somewhere a life lost shouldn't be come back to: the abandoned house or its yard.
function Creatures.inOldHouse(p: Vector3): boolean
	return oldHouseGrounds(p, 6)
end

-- Inside (the truck's back, any house, the abandoned one too) you're out of sight of whatever's
-- outside it: only what's in there with you can see you (Career/init sets Minions.shelter and
-- Monster.shelter to this).
local function shelterOf(p: Vector3): any?
	if hooks.inTruck then
		local ok, yes = pcall(hooks.inTruck, p)
		if ok and yes then
			return "truck"
		end
	end
	return houseAt(p, true)
end

function Creatures.sheltered(playerPos: Vector3, from: Vector3): boolean
	local s = shelterOf(playerPos)
	return s ~= nil and shelterOf(from) ~= s
end

-- Somewhere they never come: inside a lit house, or the truck's back.
function Creatures.refuge(pos: Vector3): boolean
	if houseAt(pos) then
		return true
	end
	if hooks.inTruck then
		local ok, yes = pcall(hooks.inTruck, pos)
		if ok and yes then
			return true
		end
	end
	local truck = map and map.TruckSpot
	return typeof(truck) == "CFrame" and (truck.Position - pos).Magnitude < TRUCK_SAFE
end
local refuge = Creatures.refuge

-- Out of every survivor's sight and nobody within `clearOf`.
function Creatures.hidden(p: Vector3, clearOf: number): boolean
	refreshRays()
	for _, pl in survivors() do
		local r = rootOf(pl)
		if r then
			local d = (r.Position - p).Magnitude
			if d < clearOf then
				return false
			end
			if d < 260 and clearLine(r.Position + V3(0, 1.5, 0), p + V3(0, 3, 0)) then
				return false
			end
		end
	end
	return true
end
local hidden = Creatures.hidden

function Creatures.lampNear(p: Vector3, within: number): boolean
	for _, l in (map and map.StreetLights) or {} do
		if typeof(l) == "Instance" and l:IsA("BasePart") and flatDist(l.Position, p) < within then
			return true
		end
	end
	return false
end
local lampNear = Creatures.lampNear

-- Within [minD, maxD] of `near` (if given) and `clear` of everyone.
local function fits(g: Vector3, near: Vector3?, minD: number, maxD: number): boolean
	if near then
		local d = flatDist(g, near)
		if d < minD or d > maxD then
			return false
		end
	end
	return true
end

-- A spot in the woods / field edges (out.Wilds): out of sight, `clear` of everyone, and if `near`
-- is given, minD..maxD from it (the wilds nearest it first).
function Creatures.wildSpot(near: Vector3?, minD: number?, maxD: number?, clear: number?, box: Vector3?): Vector3?
	local wilds = (map and map.Wilds) or {}
	if #wilds == 0 then
		return nil
	end
	local lo, hi, c = minD or 0, maxD or math.huge, clear or 95
	local order = table.clone(wilds)
	if near then
		table.sort(order, function(a, b)
			return math.abs(flatDist(a.center, near) - (lo + math.min(hi, 400)) / 2) - (a.radius or 40)
				< math.abs(flatDist(b.center, near) - (lo + math.min(hi, 400)) / 2) - (b.radius or 40)
		end)
	end
	for i = 1, 30 do
		local w = if near then order[math.min(#order, 1 + (i - 1) % 3)] else order[rng:NextInteger(1, #order)]
		local a = rng:NextNumber(0, math.pi * 2)
		local r = math.sqrt(rng:NextNumber()) * (w.radius or 40)
		local cen = w.center
		local g = ground(V3(cen.X + math.cos(a) * r, cen.Y, cen.Z + math.sin(a) * r))
		if g and fits(g, near, lo, hi) and not refuge(g) and roomFor(g, box or CREEP_BOX) and hidden(g, c) then
			return g
		end
	end
	return nil
end

-- A dark stretch of road (a road node away from the street lights): out of sight, as above.
function Creatures.streetSpot(near: Vector3?, minD: number?, maxD: number?, clear: number?): Vector3?
	local nodes = (map and map.Road and map.Road.nodes) or {}
	if #nodes == 0 then
		return nil
	end
	local lo, hi, c = minD or 0, maxD or math.huge, clear or 60
	for _ = 1, 24 do
		local n = nodes[rng:NextInteger(1, #nodes)]
		if typeof(n) == "Vector3" and not lampNear(n, 26) then
			local a = rng:NextNumber(0, math.pi * 2)
			local g = ground(n + V3(math.cos(a), 0, math.sin(a)) * rand(4, 14))
			if g and fits(g, near, lo, hi) and not refuge(g) and roomFor(g, CREEP_BOX) and hidden(g, c) then
				return g
			end
		end
	end
	return nil
end

-- The dark edge of a yard: off a house's front toward its side or back, not inside, out of sight.
function Creatures.yardSpot(near: Vector3?, minD: number?, maxD: number?, clear: number?): Vector3?
	local houses = (map and map.Houses) or {}
	if #houses == 0 then
		return nil
	end
	local lo, hi, c = minD or 0, maxD or math.huge, clear or 40
	for _ = 1, 24 do
		local h = houses[rng:NextInteger(1, #houses)]
		local front = h.front
		if typeof(front) == "CFrame" and h.kind ~= "Abandoned" then
			-- (front faces the door: its back is the street. Out to one side, along the yard.)
			local side = front.RightVector * (if rng:NextNumber() < 0.5 then -1 else 1)
			local g = ground(front.Position + side * rand(14, 26) - front.LookVector * rand(-4, 10))
			if g and fits(g, near, lo, hi) and not refuge(g) and not lampNear(g, 18) and hidden(g, c) then
				return g
			end
		end
	end
	return nil
end

-- About `dist` from `origin` along `base` (or a little either side), clear of everyone by `clear`,
-- out of sight if it can be (else any spot that fits). (From Night1/Enemies.woodsSpot.)
local SPOT_ANGLES = { 0, 25, -25, 50, -50, 80, -80, 115, -115, 150, -150, 180 }
local SPOT_STRETCH = { 1, 0.85, 1.2 }
function Creatures.spotNear(origin: Vector3, base: Vector3, dist: number, clear: number, box: Vector3?): Vector3?
	local b = flat(base)
	b = if b.Magnitude > 0.05 then b.Unit else Vector3.zAxis
	local eyes = {}
	for _, p in survivors() do
		local r = rootOf(p)
		if r then
			table.insert(eyes, r.Position + V3(0, 1.5, 0))
		end
	end
	local fallback = nil
	for _, deg in SPOT_ANGLES do
		local dir = CFrame.Angles(0, RAD(deg), 0):VectorToWorldSpace(b)
		for _, k in SPOT_STRETCH do
			local g = ground(origin + dir * dist * k)
			if g and not refuge(g) and roomFor(g, box or CREEP_BOX) then
				local ok, seen = true, false
				refreshRays()
				for _, e in eyes do
					local gap = flatDist(g, e)
					if gap < clear then
						ok = false
						break
					elseif gap < 240 and clearLine(e, g + V3(0, 3.5, 0)) then
						seen = true
					end
				end
				if ok and not seen then
					return g
				elseif ok then
					fallback = fallback or g
				end
			end
		end
	end
	return fallback
end
local spotNear = Creatures.spotNear

-- Where a survivor is looking (their facing, pitched by the replicated LookPitch).
local function lookOf(p: Player, r: BasePart): Vector3
	local h = flat(r.CFrame.LookVector)
	h = if h.Magnitude > 0.01 then h.Unit else Vector3.zAxis
	local pitch = p:GetAttribute("LookPitch")
	if typeof(pitch) == "number" then
		return (h * math.cos(pitch) + V3(0, math.sin(pitch), 0)).Unit
	end
	return h
end

-- The first survivor whose torch beam is on `model` (within `range`, inside the cone, a clear line
-- from their head to `aimUp` above its root). (From Night1/Classmates.beamOn.)
local litParams = RaycastParams.new()
litParams.FilterType = Enum.RaycastFilterType.Exclude
litParams.IgnoreWater = true
local function beamOn(model: Model, range: number, cosCone: number, aimUp: number): (Player?, BasePart?)
	local root = model.PrimaryPart
	if not root then
		return nil, nil
	end
	local aim = root.Position + V3(0, aimUp, 0)
	for _, p in survivors() do
		if p:GetAttribute("FlashlightOn") and not p:GetAttribute("Hidden") then
			local r = rootOf(p)
			local c = p.Character
			local head = c and c:FindFirstChild("Head") :: BasePart?
			if r and head then
				local to = aim - head.Position
				local dist = to.Magnitude
				if dist < range * Config.lightReach(p) and dist > 0.1 and lookOf(p, r):Dot(to.Unit) > cosCone then
					litParams.FilterDescendantsInstances = { c, model, workspace:FindFirstChild("Minions") :: Instance }
					if workspace:Raycast(head.Position, to, litParams) == nil then
						return p, head
					end
				end
			end
		end
	end
	return nil, nil
end

local function setFrozen(model: Model, on: boolean)
	if model:GetAttribute("Frozen") ~= on then
		model:SetAttribute("Frozen", on)
	end
end

-- Minions has just stood a held one still (WalkSpeed 0). Once its tick is done (deferred), walk it
-- toward `goal` instead: round a parked car or off a fire in the way (server/Steer, as Minions'
-- own walking does).
local STEER = { radius = 1.2, fire = true }
local function steer(model: Model, goal: Vector3, speed: number)
	task.defer(function()
		local h = model:FindFirstChildOfClass("Humanoid")
		local root = model.PrimaryPart
		if h and root and model.Parent and h.Health > 0 and model:GetAttribute("MinionState") ~= "Dead" then
			h.WalkSpeed = speed
			h:MoveTo((Steer.around(root.Position, goal, STEER)))
		end
	end)
end

local function face(root: BasePart, at: Vector3)
	local look = V3(at.X, root.Position.Y, at.Z)
	if (look - root.Position).Magnitude > 0.2 then
		root.CFrame = CFrame.lookAt(root.Position, look)
	end
end

local function anyoneWithin(pos: Vector3, r: number): boolean
	for _, p in survivors() do
		local pr = rootOf(p)
		if pr and (pr.Position - pos).Magnitude < r then
			return true
		end
	end
	return false
end

-- The thresholds -----------------------------------------------------------------------------------

-- Every outdoor kind's hold, first: whoever it's after got into a lit house (or the truck), so it
-- lets them be a while; and one that's got in at a door itself turns round and walks back out
-- (Minions paths it to the front, as to a noise). Never stands it still: false.
local function threshold(model: Model): boolean
	local root = model.PrimaryPart
	if not root then
		return false
	end
	local p, pr = targetOf(model)
	if p and pr and refuge(pr.Position) then
		Game.Minions.forget(model, p, GIVE_UP)
	end
	local house = houseAt(root.Position)
	if house then
		for _, q in survivors() do
			local qr = rootOf(q)
			if qr and houseAt(qr.Position) == house then
				Game.Minions.forget(model, q, GIVE_UP)
			end
		end
		local out = if typeof(house.front) == "CFrame" then house.front.Position - house.front.LookVector * 8 else nil
		local home = model:GetAttribute("Home")
		Game.Minions.investigate(model, out or (if typeof(home) == "Vector3" then home else root.Position))
	end
	return false
end

-- Nobody in a lit house is seen from out here (Minions' sightRange; it still knows you up close).
local function outdoorSight(player: Player, range: number): number
	local r = rootOf(player)
	if r and refuge(r.Position) then
		return 0
	end
	return range
end

-- A def's hold with the threshold in front of it.
local function guarded(inner: ((Model, number) -> boolean)?): (Model, number) -> boolean
	return function(model: Model, t: number): boolean
		threshold(model)
		return if inner then inner(model, t) else false
	end
end

local repelHinted: { [Player]: boolean } = {}
local function onRepel(_m: Model, player: Player)
	if not repelHinted[player] then
		repelHinted[player] = true
		Net.Event:FireClient(
			player,
			"Notify",
			"It slid back into the dark when your light found it.",
			Color3.fromRGB(214, 206, 186)
		)
	end
end

-- Career/Wounds (the lead's: cut, heal), if it's there.
local woundsMod: any = nil
function Creatures.wounds(): any?
	if woundsMod == nil then
		local mod = script.Parent:FindFirstChild("Wounds")
		local ok, w = false, nil
		if mod and mod:IsA("ModuleScript") then
			ok, w = pcall(require, mod)
		end
		woundsMod = if ok and type(w) == "table" then w else false
	end
	return if woundsMod then woundsMod else nil
end

local function gate(): boolean
	return Net.gameState():GetAttribute("CareerPhase") == "Heist"
end

-- The woods dog's body (from Night4/Dogs, copied in phase 1) ----------------------------------------

local FUR = {
	Color3.fromRGB(74, 62, 50),
	Color3.fromRGB(58, 52, 46),
	Color3.fromRGB(96, 80, 60),
	Color3.fromRGB(44, 40, 38),
}
local rngDog = Random.new(77)

local function piece(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.Fabric
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

local function motor(name: string, p0: BasePart, p1: BasePart, jointWorld: CFrame)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = p0.CFrame:ToObjectSpace(jointWorld)
	m.C1 = p1.CFrame:ToObjectSpace(jointWorld)
	m.Parent = p0
	return m
end

-- (From Night4/Dogs.buildDog: client/Nights/Career/People animates it, AnimRig "CareerDog".)
local function buildDog(cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "WoodsDog"
	local fur = FUR[rngDog:NextInteger(1, #FUR)]:Lerp(Color3.new(0, 0, 0), 0.15)
	local dark = fur:Lerp(Color3.new(0, 0, 0), 0.35)
	local HIP = 1.2
	local base = cf * CFrame.new(0, HIP + 0.9, 0)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = V3(1.4, 1.8, 3.2)
	root.CFrame = base
	root.Transparency = 1
	root.CanCollide = true
	root.CanQuery = true
	root.CastShadow = false
	root.Parent = m
	local function W(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local body = piece(m, "Body", V3(1.15, 1.15, 2.6), W(0, 0.5, 0), fur)
	motor("Root", root, body, W(0, 0.5, 0))
	weld(body, piece(m, "Chest", V3(1.25, 1.35, 1.1), W(0, 0.45, -0.85), fur))
	weld(body, piece(m, "Haunch", V3(1.2, 1.05, 0.9), W(0, 0.55, 0.95), dark))
	for i = 0, 2 do
		weld(body, piece(m, "Rib", V3(1.18, 0.07, 0.12), W(0, 0.2 + i * 0.16, -0.25 + i * 0.22), dark))
	end
	weld(body, piece(m, "Ruff", V3(1.3, 1.0, 0.6), W(0, 0.85, -1.3), dark))
	local head = piece(m, "Head", V3(0.85, 0.8, 0.9), W(0, 1.25, -1.85), fur)
	motor("Neck", body, head, W(0, 1.0, -1.45))
	weld(head, piece(m, "Muzzle", V3(0.5, 0.42, 0.75), W(0, 1.1, -2.5), fur))
	weld(
		head,
		piece(
			m,
			"Nose",
			V3(0.22, 0.18, 0.12),
			W(0, 1.24, -2.88),
			Color3.fromRGB(20, 18, 18),
			Enum.Material.SmoothPlastic
		)
	)
	for _, s in { -1, 1 } do
		local ear =
			piece(m, "Ear", V3(0.2, 0.42, 0.14), W(s * 0.28, 1.78, -1.75) * CFrame.Angles(0, 0, RAD(s * -14)), dark)
		weld(head, ear)
		local eye = piece(
			m,
			"Eye",
			V3(0.1, 0.1, 0.06),
			W(s * 0.26, 1.38, -2.27),
			Color3.fromRGB(230, 196, 90),
			Enum.Material.Neon
		)
		eye.CastShadow = false
		weld(head, eye)
	end
	local jaw = piece(m, "Jaw", V3(0.44, 0.18, 0.7), W(0, 0.86, -2.45), dark)
	motor("Jaw", head, jaw, W(0, 0.94, -2.1))
	for _, s in { -1, 1 } do
		weld(
			jaw,
			piece(
				m,
				"Fang",
				V3(0.06, 0.16, 0.06),
				W(s * 0.15, 1.0, -2.75),
				Color3.fromRGB(220, 212, 190),
				Enum.Material.SmoothPlastic
			)
		)
	end
	local tail = piece(m, "Tail", V3(0.22, 0.22, 1.3), W(0, 0.75, 1.95) * CFrame.Angles(RAD(35), 0, 0), dark)
	motor("Tail", body, tail, W(0, 0.95, 1.4))
	local legLen = HIP + 0.9 + 0.3 - 0.05
	for _, spec in
		{
			{ "FrontLeft", -0.4, -1.0 },
			{ "FrontRight", 0.4, -1.0 },
			{ "BackLeft", -0.4, 1.0 },
			{ "BackRight", 0.4, 1.0 },
		}
	do
		local pivot = W(spec[2], 0.3, spec[3])
		local leg = piece(m, spec[1] .. "Leg", V3(0.3, legLen, 0.32), pivot * CFrame.new(0, -legLen / 2, 0), fur)
		motor(spec[1] .. "Hip", body, leg, pivot)
		weld(leg, piece(m, "Paw", V3(0.36, 0.18, 0.46), pivot * CFrame.new(0, -legLen + 0.09, -0.08), dark))
	end
	local h = Instance.new("Humanoid")
	h.HipHeight = HIP
	h.MaxHealth = 100
	h.Health = 100
	h.Parent = m
	m.PrimaryPart = root
	m:SetAttribute("AnimRig", "CareerDog")
	return m
end

-- A dog runs in bursts (as Night 4's pack): a lope faster than your sprint, then it stops to snarl,
-- so on open ground a sprint gains on it.
local dogState: { [Model]: { burstUntil: number?, pauseUntil: number?, was: boolean } } = {}

local function dogHold(model: Model, t: number): boolean
	local root = model.PrimaryPart
	if not root then
		return false
	end
	local s = dogState[model]
	if not s then
		s = { burstUntil = nil, pauseUntil = nil, was = false }
		dogState[model] = s
		model.Destroying:Connect(function()
			dogState[model] = nil
		end)
	end
	local chasing = model:GetAttribute("MinionState") == "Chase"
	if chasing and not s.was then
		s.pauseUntil = t + 0.6 -- (hackles up, a bark: then it comes)
		s.burstUntil = nil
	end
	s.was = chasing
	local _, tr = targetOf(model)
	if s.pauseUntil then
		if t < s.pauseUntil then
			if tr then
				face(root, tr.Position)
			end
			return true
		end
		s.pauseUntil = nil
	end
	if chasing then
		s.burstUntil = s.burstUntil or (t + rng:NextNumber(2, 3))
		if tr and flatDist(tr.Position, root.Position) < 8 then
			s.burstUntil = math.max(s.burstUntil :: number, t + 0.6)
		elseif t >= (s.burstUntil :: number) then
			s.burstUntil = nil
			s.pauseUntil = t + rng:NextNumber(0.8, 1.1)
			if rng:NextNumber() < 0.5 then
				sfx("CareerGrowl", root, {
					Volume = 0.8,
					PlaybackSpeed = rng:NextNumber(0.78, 0.86),
					RollOffMinDistance = 8,
					RollOffMaxDistance = 90,
				})
			end
			return true
		end
	else
		s.burstUntil = nil
	end
	return false
end

-- The hall creep out here (from Night1/Enemies' hallHold) -------------------------------------------
-- A beam on it pins it where it stands; out of the light it stays stunned a moment, then slinks off
-- into the dark, waits, and comes round again. It hunts by sight: crouched, dark and not running,
-- far off, you're nothing to it. Spotting someone new it stops to watch them first.

local HALL_LIGHT = Config.FlashlightRange * 0.75
local HALL_CONE = math.cos(RAD(22))
local HALL_DAZE = 1.4
local HALL_SLINK = 15
local hallStates: { [Model]: { [string]: any } } = {}

local function hallState(model: Model): { [string]: any }
	local s = hallStates[model]
	if not s then
		s = {}
		hallStates[model] = s
		model.Destroying:Connect(function()
			hallStates[model] = nil
		end)
	end
	return s
end

-- Somewhere to slink off to, away from whoever lit it, best of all out of their sight.
local function slinkPoint(root: BasePart, from: Vector3): Vector3
	local here = root.Position
	local away = flat(here - from)
	away = if away.Magnitude > 0.1 then away.Unit else -flat(root.CFrame.LookVector).Unit
	refreshRays()
	local best, bestScore = nil, -math.huge
	for _, deg in { 0, 35, -35, 70, -70 } do
		local dir = CFrame.Angles(0, RAD(deg), 0):VectorToWorldSpace(away)
		local g = ground(here + dir * rand(18, 26))
		if g and not refuge(g) then
			local score = -math.abs(deg) * 0.1
			if not clearLine(from, g + V3(0, 3, 0)) then
				score += 25
			end
			if score > bestScore then
				best, bestScore = g, score
			end
		end
	end
	return best or (here + away * 20)
end

local function unseen(p: Player, dist: number): boolean
	return dist > 18
		and p:GetAttribute("Crouching") == true
		and not p:GetAttribute("FlashlightOn")
		and not p:GetAttribute("Sprinting")
end

local function hallHold(model: Model, t: number): boolean
	local root = model.PrimaryPart
	if not root then
		return false
	end
	local s = hallState(model)
	local _, head = beamOn(model, HALL_LIGHT, HALL_CONE, 2)
	if head then
		if s.mode ~= "pinned" then
			s.mode = "pinned"
			local away = flat(root.Position - head.Position)
			if away.Magnitude > 0.1 then
				root.AssemblyLinearVelocity = away.Unit * 9 + V3(0, 2, 0)
			end
			if t > (s.hissAt or 0) then
				s.hissAt = t + 3
				sfx("N1CreepHiss", root.Position + V3(0, 5, 0), { Volume = 0.8, PlaybackSpeed = 0.8 })
			end
		end
		s.litAt = t
		s.lightFrom = head.Position
		setFrozen(model, true)
		return true
	end
	if s.mode == "pinned" then
		if t - (s.litAt or 0) < HALL_DAZE then
			return true -- (still stunned)
		end
		setFrozen(model, false)
		s.mode = "slink"
		s.untilT = t + 5
		s.goal = slinkPoint(root, s.lightFrom or root.Position)
	end
	if s.mode == "slink" then
		if t < s.untilT and s.goal and flatDist(s.goal, root.Position) > 3 then
			steer(model, s.goal, HALL_SLINK)
			return true
		end
		s.mode = "lurk"
		s.untilT = t + rand(2.5, 4.5)
		s.noWatchUntil = t + 8
	end
	if s.mode == "lurk" then
		-- (Standing still in the dark. Walk right up to it and it's on you.)
		if t < s.untilT and not anyoneWithin(root.Position, 8) then
			return true
		end
		s.mode = nil
	end
	if s.mode == "watch" then
		local p: Player? = s.watching
		local r = p and Game.Survivors.isAlive(p) and rootOf(p) or nil
		if p and r and t < s.untilT and (r.Position - root.Position).Magnitude >= 11 then
			face(root, r.Position)
			return true
		end
		s.mode = nil
		s.noWatchUntil = t + 8
	end
	local target, tr = targetOf(model)
	local tid = if target then target.UserId else 0
	local fresh = tid ~= (s.lastTid or 0)
	s.lastTid = tid
	if not target or not tr then
		return false
	end
	local d = (tr.Position - root.Position).Magnitude
	if unseen(target, d) then
		s.mode = "lurk"
		s.untilT = t + rand(2.5, 4)
		return true
	end
	if fresh and d > 16 and t >= (s.noWatchUntil or 0) then
		s.mode = "watch"
		s.watching = target
		s.untilT = t + rand(1.8, 3)
		face(root, tr.Position)
		return true
	end
	return false
end

-- The gnomes (from Night4/Gnomes) -------------------------------------------------------------------
-- They move only while nobody's looking at them: one inside anyone's view (about the screen, light
-- on or off) with a clear line to it stops dead, mid-step. What you hear is ceramic scraping.

local TAN_H = math.tan(RAD(50))
local TAN_V = math.tan(RAD(36))
local VIEW_RANGE = 110

local function watched(m: Model, root: BasePart): boolean
	local head = m:FindFirstChild("Head")
	local top = if head and head:IsA("BasePart") then head.Position else root.Position + V3(0, 1, 0)
	local mid = root.Position
	local minions = workspace:FindFirstChild("Minions")
	for _, p in survivors() do
		if p:GetAttribute("Hidden") then
			continue
		end
		local c = p.Character
		local eye = c and c:FindFirstChild("Head")
		local r = rootOf(p)
		if not eye or not eye:IsA("BasePart") or not r then
			continue
		end
		local from = eye.Position
		if (top - from).Magnitude > VIEW_RANGE then
			continue
		end
		local f = lookOf(p, r)
		local h = flat(f)
		h = if h.Magnitude > 0.01 then h.Unit else Vector3.zAxis
		local right = h:Cross(Vector3.yAxis).Unit
		local up = right:Cross(f).Unit
		local filter: { Instance } = { c }
		if minions then
			table.insert(filter, minions)
		end
		litParams.FilterDescendantsInstances = filter
		for _, target in { top, mid } do
			local to = target - from
			local z = to:Dot(f)
			if
				z > 0.3
				and math.abs(to:Dot(right)) < z * TAN_H
				and math.abs(to:Dot(up)) < z * TAN_V
				and workspace:Raycast(from, to, litParams) == nil
			then
				return true
			end
		end
	end
	return false
end

local function gnomeHold(m: Model, _t: number): boolean
	local root = m.PrimaryPart
	if not root then
		return false
	end
	local ok, seen = pcall(watched, m, root)
	seen = ok and seen == true
	if m:GetAttribute("Frozen") ~= seen then
		m:SetAttribute("Frozen", seen)
		if seen then
			local v = root.AssemblyLinearVelocity -- (dead still, not a skid to a stop)
			root.AssemblyLinearVelocity = V3(0, math.min(v.Y, 0), 0)
		end
	end
	if seen then
		return true
	end
	local tp = targetOf(m)
	return tp ~= nil and riding(tp) -- (nobody in a car: it waits)
end

-- The big one (a copy of Night1/Bigfoot's brain, out here) ------------------------------------------
-- It turns up in the trees near whoever killed a grinner tonight (or whoever's out), follows them a
-- while, and calls cave creeps out of the trees until it's dead. A torch in its eyes makes it rear
-- up and stop; it plants, huffs and charges in a straight line (side-step it, and into a tree it's
-- stunned); its bites knock you flat more often than not; it never goes for anyone in a car or in
-- a lit house. The first time it's killed it only plays dead (Minions' second wind), then gets up
-- at half its health. Its kill: Night1/Bigfoot.KILL. Driven into, it throws the car (FreeCar) and
-- rears up roaring (Creatures.carHit).

local N1Bigfoot: any = nil
local N1Creeps: any = nil
if Night1 then
	local okB, b = pcall(require, Night1:FindFirstChild("Bigfoot") :: any)
	N1Bigfoot = if okB then b else nil
	local okC, c = pcall(require, Night1:FindFirstChild("Creeps") :: any)
	N1Creeps = if okC then c else nil
end

local BIG_TUNE = (N1Bigfoot and N1Bigfoot.TUNE and N1Bigfoot.TUNE.Medium)
	or { health = 14, bite = 24, charge = 30, speed = 30, rear = 2.6, immune = 6, gap = { 6, 9 }, cap = 6 }
local REAR_ANIM = (N1Bigfoot and N1Bigfoot.REAR_ANIM) or "rbxassetid://507770677"
local ARRIVE_DIST = 80
local ARRIVE_CLEAR = 55
local SEEK_TIME = 45
local SEEK_EVERY = 4
local SIGHT_LIT = 46
local SIGHT_DARK = 26
local LIT_NEAR = 80
local CHARGE_MIN = 14
local CHARGE_MAX = 40
local CHARGE_TIME = 1.7
local CHARGE_DIST = 48
local WINDUP = 1.0
local TURN_RATE = RAD(110)
local HIT_RADIUS = 4.6
local RECOVER = 1.7
local STUN = 2.8
local HIT_RECOVER = 1.1
local DAZZLE_RANGE = Config.FlashlightRange * 0.75
local DAZZLE_COS = math.cos(RAD(16))
local CALL_RANGE = 150
local CALL_GAP = { 25, 40 }
local CALL_GAP_FIGHT = { 15, 22 }
local CALL_FIRST = { 9, 15 }
local CALL_TIME = 1.8
local CALL_SIZE = { 2, 3 }
local CALL_PER_PLAYER = 2
local CALL_CAP_MAX = 12
local CALL_DIST = 24
local CALL_CLEAR = 20
local CALL_LURE = 90
local KNOCK = 0.6
local KNOCK_NAME = "something huge"
local KNOCK_GRACE = 0.9
local SHOT_RETREAT = 0.2
local RETREAT_TIME = 7
local RETREAT_FORGET = 18
local BIG_LEASH = 160
local RISE_AFTER = 5
local RISE_HEALTH = 0.5
local RISE_HEAVE = 1.1
local SHOVE_TIME = 1.4 -- (driven into: reared up roaring this long)

local THOUGHT_ARRIVE = "That wasn't one of them. Something bigger, out in the trees."
local THOUGHT_CALL = "It's calling them. More of those pale things, coming out of the trees."
local THOUGHT_DEAD = "It's down. Nothing's answering it now."
local THOUGHT_RISE = "It's getting up. It's getting UP."

local bigDef: { [string]: any } = {}

type Brain = {
	phase: string, -- "Free" | "Call" | "Windup" | "Charge" | "Recover" | "Rear" | "Retreat"
	phaseAt: number,
	until_: number,
	lastT: number,
	home: Vector3,
	dir: Vector3,
	from: Vector3,
	lastPos: Vector3,
	victim: Player?,
	dazzledBy: Player?,
	lastTarget: Player?,
	hit: { [Player]: boolean },
	nextCharge: number,
	immuneUntil: number,
	rearTrack: AnimationTrack?,
	graceUntil: number?,
	seekWho: Player?,
	seekUntil: number,
	nextSeek: number,
	nextCall: number,
	down: boolean,
}
local brains: { [Model]: Brain } = {}
local called: { Model } = {} -- every creep it's brought tonight
local calledOnce = false
local lastWarn = 0

local function thinkNear(pos: Vector3, range: number, text: string)
	for _, p in survivors() do
		local r = rootOf(p)
		if r and (r.Position - pos).Magnitude < range then
			Net.Event:FireClient(p, "Thought", text)
		end
	end
end

local function nearest(pos: Vector3, range: number, any: boolean?): (Player?, BasePart?, number)
	local best, bestR, bestD = nil, nil, range
	for _, p in survivors() do
		local r = rootOf(p)
		if r and (any or onFoot(p)) then
			local d = (r.Position - pos).Magnitude
			if d < bestD then
				best, bestR, bestD = p, r, d
			end
		end
	end
	return best, bestR, bestD
end

local function eyeOf(m: Model, root: BasePart): Vector3
	local head = m:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head.Position
	end
	return root.Position + V3(0, 4, 0)
end

local function turn(root: BasePart, at: Vector3, maxStep: number)
	local look = flat(root.CFrame.LookVector)
	local want = flat(at - root.Position)
	if look.Magnitude < 0.01 or want.Magnitude < 0.5 then
		return
	end
	look, want = look.Unit, want.Unit
	local ang = math.acos(math.clamp(look:Dot(want), -1, 1))
	if ang < 0.01 then
		return
	end
	local s = if look:Cross(want).Y >= 0 then 1 else -1
	local nl = CFrame.Angles(0, math.min(ang, maxStep) * s, 0):VectorToWorldSpace(look)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + nl)
end

local function gap(): number
	return rand(BIG_TUNE.gap[1], BIG_TUNE.gap[2])
end

local function setPhase(m: Model, b: Brain, phase: string, t: number, dur: number?)
	b.phase = phase
	b.phaseAt = t
	b.until_ = t + (dur or 0)
	m:SetAttribute("BigfootPhase", phase)
end

local function litNear(pos: Vector3): boolean
	for _, p in survivors() do
		if p:GetAttribute("FlashlightOn") and not p:GetAttribute("Hidden") then
			local r = rootOf(p)
			if r and (r.Position - pos).Magnitude < LIT_NEAR then
				return true
			end
		end
	end
	return false
end

local function dazzler(m: Model, root: BasePart): Player?
	local eye = eyeOf(m, root)
	local facing = flat(root.CFrame.LookVector)
	for _, p in survivors() do
		if p:GetAttribute("FlashlightOn") and onFoot(p) then
			local c = p.Character
			local head = c and c:FindFirstChild("Head")
			local r = rootOf(p)
			if head and head:IsA("BasePart") and r then
				local to = eye - head.Position
				local dist = to.Magnitude
				local toward = flat(head.Position - root.Position)
				if
					dist > 1.5
					and dist < DAZZLE_RANGE * Config.lightReach(p)
					and lookOf(p, r):Dot(to.Unit) > DAZZLE_COS
					and (toward.Magnitude < 1 or facing:Dot(toward.Unit) > 0.2)
					and clearLine(head.Position, eye)
				then
					return p
				end
			end
		end
	end
	return nil
end

local function knockDown(p: Player, root: BasePart, force: number, dur: number)
	local r = rootOf(p)
	if not r or not Game.Items then
		return
	end
	local away = flat(r.Position - root.Position)
	away = if away.Magnitude > 0.1 then away.Unit else flat(root.CFrame.LookVector).Unit
	if Game.Items.ragdoll(p, away * force + V3(0, force * 0.42, 0), dur, KNOCK_NAME, "Car") then
		local b = brains[root.Parent :: Model]
		if b then
			b.graceUntil = math.max(b.graceUntil or 0, os.clock() + dur + KNOCK_GRACE)
		end
	end
end

local function maul(p: Player, root: BasePart)
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return
	end
	local dmg = BIG_TUNE.charge
	if h.Health - dmg <= 0 and Game.Minions.finisher(root.Parent :: Model, p, true) then
		return
	end
	sfx("N1BigfootMaul", root.Position, { Volume = 1.2, PlaybackSpeed = 0.85 })
	sfx("N1BigfootThud", root.Position, { Volume = 1, PlaybackSpeed = 0.75 })
	Net.Event:FireClient(p, "Bitten", root.Position, dmg)
	if h.Health - dmg <= 0 then
		Net.Event:FireClient(p, "Card", bigDef.killTitle, bigDef.killText, 3)
		Net.Event:FireAllClients("Feed", p.DisplayName .. " " .. bigDef.feedText .. ".")
		p:SetAttribute("DeathCause", bigDef.resultText)
		Game.Minions.leftForDead(root.Parent :: Model, p)
	else
		knockDown(p, root, 52, 1.5)
	end
	h:TakeDamage(dmg)
end

local function calledAlive(): number
	local n = 0
	for i = #called, 1, -1 do
		local c = called[i]
		if not c.Parent then
			table.remove(called, i)
		elseif c:GetAttribute("MinionState") ~= "Dead" then
			n += 1
		end
	end
	return n
end

local function callCap(): number
	return math.min(CALL_CAP_MAX, BIG_TUNE.cap + (participants() - 1) * CALL_PER_PLAYER)
end

local function mayCall(): boolean
	if not hooks.mayCall then
		return true
	end
	local ok, yes = pcall(hooks.mayCall)
	return ok and yes == true
end

local function letOut(at: Vector3, n: number)
	local group = Creatures.group("Creep", at, n, 5)
	if #group == 0 then
		return
	end
	for _, c in group do
		table.insert(called, c)
	end
	sfx("StalkCrash" .. rng:NextInteger(1, 3), at, {
		Volume = 1.1,
		PlaybackSpeed = 0.8,
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = 12,
		RollOffMaxDistance = 110,
	})
	Game.Minions.scream(group)
	local _, r = nearest(at, CALL_LURE)
	if r then
		for _, c in group do
			Game.Minions.investigate(c, r.Position)
		end
	end
end

local function call(m: Model, b: Brain, t: number, root: BasePart): boolean
	if not mayCall() then
		b.nextCall = t + 10 -- (dawn's coming: nothing new comes out now)
		return false
	end
	local cap = callCap()
	local up = calledAlive()
	if up >= cap then
		b.nextCall = t + 6
		return false
	end
	local who, near = nearest(root.Position, CALL_RANGE, true)
	if not who then
		b.nextCall = t + 4
		return false
	end
	local away = if near then flat(root.Position - near.Position) else flat(-root.CFrame.LookVector)
	local at = spotNear(root.Position, away, CALL_DIST, CALL_CLEAR)
		or spotNear(root.Position, away, CALL_DIST * 1.5, CALL_CLEAR)
	if not at then
		b.nextCall = t + 6
		return false
	end
	local n = rng:NextInteger(CALL_SIZE[1], CALL_SIZE[2]) + (if participants() >= 3 then 1 else 0)
	n = math.min(n, cap - up)
	local fighting = m:GetAttribute("MinionState") == "Chase"
	local g = if fighting then CALL_GAP_FIGHT else CALL_GAP
	b.nextCall = t + CALL_TIME + rand(g[1], g[2])
	setPhase(m, b, "Call", t, CALL_TIME)
	m:SetAttribute("Frozen", true)
	local tr = b.rearTrack
	if tr then
		tr:Play(0.2, 1, 1.1)
		task.delay(0.5, function()
			if b.phase == "Call" and tr.IsPlaying then
				tr:AdjustSpeed(0)
			end
		end)
	end
	farSfx("N1BigfootRoar", eyeOf(m, root), 1.6, 0.7)
	if not calledOnce then
		calledOnce = true
		local pos = root.Position
		task.delay(2.5, function()
			thinkNear(pos, CALL_RANGE + 40, THOUGHT_CALL)
		end)
	end
	task.delay(1, function()
		if m.Parent and m:GetAttribute("MinionState") ~= "Dead" then
			letOut(at, n)
		end
	end)
	return true
end

local function endCall(m: Model, b: Brain)
	m:SetAttribute("Frozen", false)
	if b.rearTrack and b.rearTrack.IsPlaying then
		b.rearTrack:Stop(0.4)
	end
end

local function rear(m: Model, b: Brain, t: number, p: Player?, root: BasePart, dur: number?)
	if b.phase == "Call" then
		endCall(m, b)
	end
	setPhase(m, b, "Rear", t, dur or BIG_TUNE.rear)
	b.dazzledBy = p
	b.victim = nil
	m:SetAttribute("Frozen", true)
	local tr = b.rearTrack
	if tr then
		tr:Play(0.2, 1, 0.85)
		task.delay(0.55, function()
			if b.phase == "Rear" and tr.IsPlaying then
				tr:AdjustSpeed(0)
			end
		end)
	end
	sfx("N1BigfootRear", eyeOf(m, root), { Volume = 1.3, PlaybackSpeed = 0.8 })
end

local function endRear(m: Model, b: Brain, t: number)
	m:SetAttribute("Frozen", false)
	if b.rearTrack and b.rearTrack.IsPlaying then
		b.rearTrack:Stop(0.45)
	end
	b.immuneUntil = t + BIG_TUNE.immune
end

local function windup(m: Model, b: Brain, t: number, p: Player, root: BasePart)
	setPhase(m, b, "Windup", t, WINDUP)
	b.victim = p
	sfx("N1BigfootHuff", root.Position, { Volume = 1.1, PlaybackSpeed = 0.8 })
end

local function drive(m: Model, h: Humanoid, speed: number, goal: Vector3)
	task.defer(function()
		if m.Parent and m:GetAttribute("MinionState") ~= "Dead" then
			h.WalkSpeed = speed
			h:MoveTo(goal)
		end
	end)
end

local function charge(m: Model, b: Brain, t: number, root: BasePart, h: Humanoid)
	setPhase(m, b, "Charge", t, CHARGE_TIME)
	local look = flat(root.CFrame.LookVector)
	b.dir = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	b.from = root.Position
	b.lastPos = root.Position
	b.hit = {}
	sfx("N1BigfootCharge", root.Position, { Volume = 1.3, PlaybackSpeed = 0.75 })
	drive(m, h, BIG_TUNE.speed, b.from + b.dir * 90)
end

local function recover(m: Model, b: Brain, t: number, dur: number, root: BasePart)
	setPhase(m, b, "Recover", t, dur)
	b.nextCharge = t + dur + gap()
	sfx("N1BigfootHuff", root.Position, { Volume = 0.9, PlaybackSpeed = 0.7 })
end

local function retreat(m: Model, b: Brain, t: number, root: BasePart, forgetFor: number)
	local tp = targetOf(m)
	for _, p in survivors() do
		local r = rootOf(p)
		if p == tp or p == b.victim or (r and (r.Position - root.Position).Magnitude < 40) then
			Game.Minions.forget(m, p, forgetFor)
		end
	end
	b.victim = nil
	b.seekWho = nil
	setPhase(m, b, "Retreat", t, RETREAT_TIME)
	sfx("N1BigfootHuff", root.Position, { Volume = 1.2, PlaybackSpeed = 0.65 })
end

local function charging(m: Model, b: Brain, root: BasePart, h: Humanoid, t: number): boolean
	local pos = root.Position
	local moved = flatDist(pos, b.lastPos)
	b.lastPos = pos
	for _, p in survivors() do
		if not b.hit[p] and onFoot(p) then
			local r = rootOf(p)
			if r and flatDist(r.Position, pos) < HIT_RADIUS and math.abs(r.Position.Y - pos.Y) < 7 then
				b.hit[p] = true
				maul(p, root)
				recover(m, b, t, HIT_RECOVER, root)
				return true
			end
		end
	end
	if t - b.phaseAt > 0.35 and moved < 0.5 then
		sfx("N1TreeCrack", pos + b.dir * 2, { Volume = 0.9, PlaybackSpeed = 1.15 })
		sfx("N1BigfootThud", pos, { Volume = 1.1, PlaybackSpeed = 0.7 })
		recover(m, b, t, STUN, root)
		return true
	end
	if
		flatDist(pos, b.from) >= CHARGE_DIST
		or t >= b.until_
		or (pos - b.home).Magnitude > BIG_LEASH * 1.1
		or refuge(pos + b.dir * 4) -- (never on into a lit house)
	then
		recover(m, b, t, RECOVER, root)
		return true
	end
	drive(m, h, BIG_TUNE.speed, b.from + b.dir * 90)
	return true
end

local function brainOf(m: Model): Brain
	local b = brains[m]
	if not b then
		local t = os.clock()
		b = {
			phase = "Free",
			phaseAt = t,
			until_ = t,
			lastT = t,
			home = m:GetPivot().Position,
			dir = Vector3.zAxis,
			from = Vector3.zero,
			lastPos = Vector3.zero,
			victim = nil,
			dazzledBy = nil,
			lastTarget = nil,
			hit = {},
			nextCharge = t + 2,
			immuneUntil = 0,
			rearTrack = nil,
			graceUntil = nil,
			seekWho = nil,
			seekUntil = 0,
			nextSeek = 0,
			nextCall = t + rand(CALL_FIRST[1], CALL_FIRST[2]),
			down = false,
		}
		brains[m] = b
	end
	return b
end

local function think(m: Model, t: number): boolean
	local root = m.PrimaryPart
	local h = m:FindFirstChildOfClass("Humanoid")
	if not root or not h then
		return false
	end
	local b = brainOf(m)
	local dt = math.clamp(t - b.lastT, 0, 0.3)
	b.lastT = t
	refreshRays()
	bigDef.sight = if litNear(root.Position) then SIGHT_LIT else SIGHT_DARK

	-- A torch in its eyes: it rears up, whatever it was doing.
	if b.phase ~= "Rear" and b.phase ~= "Retreat" and t >= b.immuneUntil then
		local p = dazzler(m, root)
		if p then
			rear(m, b, t, p, root)
		end
	end

	if b.phase == "Rear" then
		if t < b.until_ then
			return true
		end
		endRear(m, b, t)
		local p = b.dazzledBy
		local r = p and onFoot(p) and rootOf(p)
		if p and r and not refuge(r.Position) then
			local d = flatDist(r.Position, root.Position)
			if d >= CHARGE_MIN * 0.6 and d <= CHARGE_MAX + 6 then
				windup(m, b, t, p, root)
				return true
			end
		end
		setPhase(m, b, "Free", t)
	end

	if b.phase == "Call" then
		if t < b.until_ then
			local _, r = targetOf(m)
			if r then
				turn(root, r.Position, TURN_RATE * 0.4 * dt)
			end
			return true
		end
		endCall(m, b)
		setPhase(m, b, "Free", t)
	end

	if b.phase == "Windup" then
		local p = b.victim
		local r = p and onFoot(p) and rootOf(p)
		if not r then
			setPhase(m, b, "Free", t)
			return false
		end
		turn(root, r.Position, TURN_RATE * dt)
		if t >= b.until_ then
			charge(m, b, t, root, h)
		end
		return true
	end

	if b.phase == "Charge" then
		return charging(m, b, root, h, t)
	end

	if b.phase == "Recover" then
		if t < b.until_ then
			local _, r = targetOf(m)
			if r and b.until_ - t < 0.7 then
				turn(root, r.Position, TURN_RATE * 0.5 * dt)
			end
			return true
		end
		setPhase(m, b, "Free", t)
	end

	if b.phase == "Retreat" then
		if t >= b.until_ or flatDist(root.Position, b.home) < 6 then
			setPhase(m, b, "Free", t)
			return false
		end
		drive(m, h, (bigDef.speed or 13.5) * 1.1, b.home)
		return true
	end

	if b.graceUntil and t < b.graceUntil then
		local _, r = targetOf(m)
		if r then
			turn(root, r.Position, TURN_RATE * 0.5 * dt)
		end
		return true
	end

	if t >= b.nextCall and call(m, b, t, root) then
		return true
	end

	local p, r = targetOf(m)
	if not p or m:GetAttribute("MinionState") ~= "Chase" then
		b.lastTarget = nil
		-- Following the one it came for (as if it heard them), until it sees someone.
		local who = b.seekWho
		if who and t >= b.seekUntil then
			b.seekWho = nil
		elseif who and t >= b.nextSeek then
			b.nextSeek = t + SEEK_EVERY
			local wr = onFoot(who) and rootOf(who)
			if wr and flatDist(wr.Position, b.home) < BIG_LEASH and not refuge(wr.Position) then
				Game.Minions.investigate(m, wr.Position)
			else
				b.seekWho = nil -- (hidden, in the car, somewhere safe, or too far: it stops)
			end
		end
		return false
	end
	b.seekWho = nil
	if r and refuge(r.Position) then
		Game.Minions.forget(m, p, GIVE_UP)
		return false
	end
	if riding(p) then
		-- Never anyone in a car: it stands and watches them go.
		if r and (r.Position - root.Position).Magnitude < (bigDef.sight or SIGHT_DARK) * 1.6 + 2 then
			if clearLine(root.Position, r.Position) then
				turn(root, r.Position, TURN_RATE * 0.5 * dt)
			end
			return true
		end
		return false
	end
	if b.lastTarget ~= p then
		b.lastTarget = p
		b.nextCharge = math.max(b.nextCharge, t + 1.6)
	end
	if r and t >= b.nextCharge then
		local d = flatDist(r.Position, root.Position)
		if
			d >= CHARGE_MIN
			and d <= CHARGE_MAX
			and (root.Position - b.home).Magnitude < BIG_LEASH
			and clearLine(root.Position, r.Position)
		then
			windup(m, b, t, p, root)
			return true
		end
	end
	return false
end

local function bigHold(m: Model, t: number): boolean
	threshold(m)
	local ok, res = pcall(think, m, t)
	if not ok then
		if os.clock() - lastWarn > 5 then
			lastWarn = os.clock()
			warn("[Career/Creatures] bigfoot:", res)
		end
		return false
	end
	return res == true
end

local function bigHurt(m: Model, _by: Player?, opts: { [string]: any }?)
	if not (opts and opts.source == "Gun") or rng:NextNumber() >= SHOT_RETREAT then
		return
	end
	local b = brains[m]
	local root = m.PrimaryPart
	if not b or not root or (b.phase ~= "Free" and b.phase ~= "Recover" and b.phase ~= "Windup") then
		return
	end
	retreat(m, b, os.clock(), root, RETREAT_FORGET)
end

local function attachBig(m: Model)
	local b = brainOf(m)
	m:SetAttribute("BigfootPhase", b.phase)
	m.Destroying:Connect(function()
		brains[m] = nil
	end)
	local h = m:FindFirstChildOfClass("Humanoid")
	local animator = h and h:FindFirstChildOfClass("Animator")
	if animator and REAR_ANIM ~= "" and m:GetAttribute("AnimRig") == "Enemy" then
		local a = Instance.new("Animation")
		a.AnimationId = REAR_ANIM
		local ok, tr = pcall(function()
			return animator:LoadAnimation(a)
		end)
		if ok and tr then
			tr.Priority = Enum.AnimationPriority.Action
			tr.Looped = false
			b.rearTrack = tr
		end
	end
	m:GetAttributeChangedSignal("KillBeat"):Connect(function()
		local tr = b.rearTrack
		local beat = m:GetAttribute("KillBeat")
		if not tr or typeof(beat) ~= "string" then
			return
		end
		if string.find(beat, "^lift") or string.find(beat, "^wind") then
			tr:Play(0.12, 1, 1.5)
			task.delay(0.3, function()
				if tr.IsPlaying and m:GetAttribute("KillBeat") == beat then
					tr:AdjustSpeed(0)
				end
			end)
		elseif tr.IsPlaying then
			tr:Stop(if string.find(beat, "^slam") then 0.05 else 0.3)
		end
	end)
	m:GetAttributeChangedSignal("KillAt"):Connect(function()
		if m:GetAttribute("KillAt") == nil and b.rearTrack and b.rearTrack.IsPlaying and b.phase ~= "Rear" then
			b.rearTrack:Stop(0.3)
		end
	end)
	m:GetAttributeChangedSignal("BiteAt"):Connect(function()
		if m:GetAttribute("MinionState") == "Dead" or rng:NextNumber() > KNOCK then
			return
		end
		local p = targetOf(m)
		local root = m.PrimaryPart
		if not p or not root or not onFoot(p) then
			return
		end
		local r = rootOf(p)
		local ph = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if r and ph and ph.Health > 0 and (r.Position - root.Position).Magnitude < (bigDef.reach or 5) + 2 then
			knockDown(p, root, 34, 1.1)
		end
	end)
end

local function bigFallen(m: Model)
	local b = brains[m]
	if b then
		if b.phase == "Call" then
			endCall(m, b)
		end
		m:SetAttribute("Frozen", false)
		if b.rearTrack and b.rearTrack.IsPlaying then
			b.rearTrack:Stop(0.1)
		end
		setPhase(m, b, "Free", os.clock())
		b.down = true
		b.victim = nil
		b.seekWho = nil
		b.graceUntil = nil
	end
	local root = m.PrimaryPart
	if root then
		local pos = root.Position
		task.delay(2.5, function()
			thinkNear(pos, 160, THOUGHT_DEAD)
		end)
	end
end

local function bigRising(m: Model)
	local root = m.PrimaryPart
	if not root then
		return
	end
	local t = os.clock()
	local b = brainOf(m)
	b.down = false
	setPhase(m, b, "Free", t)
	b.immuneUntil = 0
	b.nextCharge = t + RISE_HEAVE + 2
	b.nextCall = t + RISE_HEAVE + rand(5, 9)
	local who = nearest(root.Position, 250)
	if who then
		b.seekWho = who
		b.seekUntil = t + SEEK_TIME
		b.nextSeek = t + RISE_HEAVE + 0.5
	end
	sfx("N1BigfootRear", root, { Volume = 1.3, PlaybackSpeed = 0.6 })
	task.delay(RISE_HEAVE * 0.6, function()
		if m.Parent then
			farSfx("N1BigfootRoar", eyeOf(m, root), 1.7, 0.62)
		end
	end)
	local pos = root.Position
	task.delay(0.9, function()
		thinkNear(pos, 130, THOUGHT_RISE)
	end)
end

-- The kinds ----------------------------------------------------------------------------------------

local STALK_WARN = {
	range = 105,
	rustle = { "StalkRustle1", "StalkRustle2", "StalkRustle3", "StalkRustle4", "LeafStep" },
	step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
	brush = { "StalkBrush1", "StalkBrush2", "StalkBrush3" },
	crack = { "StalkCrack1", "StalkCrack2", "StalkCrack3", "StalkCrack4", "TwigSnap" },
	run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
	crackChance = 0.18,
	pitch = 0.88,
}

local function grinnerDied(model: Model, killer: Player?)
	if hooks.onGrinnerDeath then
		task.spawn(hooks.onGrinnerDeath, model, killer)
	end
end

local function grinnerDef(): { [string]: any }
	return {
		alias = "ForestCreep",
		build = EnemyRig.builder("ForestCreep"),
		onSpawn = function(m: Model)
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 5,
		speed = 17, -- (a little under your sprint: keep running and you get away)
		wander = 5,
		sight = 60,
		sightRange = outdoorSight,
		hearing = 0.8,
		reach = 5,
		damage = 26,
		biteCooldown = 1.1,
		knock = 0.25,
		knockback = 0.3,
		stagger = 0.35,
		poise = 1.6,
		finisher = { reach = 2.8, time = 1.8 },
		unreachable = { leave = true },
		shriek = 150,
		drops = { ammo = { 0.5, 2, 4 }, coins = { 0.5, 2, 5 } },
		leash = 220,
		stalk = {
			when = gate,
			range = 140,
			far = 60,
			near = 30,
			closeTime = 70,
			speed = 13,
			spot = 38,
			exposed = 5,
			light = 56,
			bold = 3,
			giveUp = 35,
			persist = 4,
			perTarget = 1,
			leash = 520,
			safe = function(pos: Vector3): boolean
				return refuge(pos)
			end,
			onRepel = onRepel,
		},
		warn = STALK_WARN,
		voice = 0.84,
		sounds = { Alert = "N1GrinShriek", Bite = "N1GrinBite", Hit = "N1GrinHit", Die = "N1GrinDie" },
		inspect = {
			"Even dead, it's still grinning.",
			"Its legs are longer than I am tall.",
			"It came out of the trees behind the houses.",
		},
		killTitle = "RUN DOWN",
		killText = "It was grinning the whole way.",
		feedText = "was run down by something on long legs",
		resultText = "Run down behind the houses",
		rewardName = "grinner",
		agent = { AgentRadius = 1.2, AgentHeight = 6, AgentCanJump = false },
		hold = guarded(nil),
		onDeath = grinnerDied,
	}
end

-- Night 1's creep def (Night1/Creeps.def), else the same numbers here.
local function creepDef(): { [string]: any }
	local base: { [string]: any }? = nil
	if N1Creeps and type(N1Creeps.def) == "function" then
		local ok, d = pcall(N1Creeps.def, Game)
		base = if ok and type(d) == "table" then d else nil
	end
	if not base then
		local bodies = { "CaveCreep", "CaveCreepPale" }
		local n = 0
		base = {
			build = function(cf: CFrame): Model
				n += 1
				return EnemyRig.build(bodies[n % #bodies + 1], cf)
			end,
			onSpawn = function(m: Model)
				EnemyRig.animate(m, { lookIdle = true })
			end,
			health = 3,
			speed = 8.5,
			wander = 7,
			sight = 16,
			hearing = 0.7,
			reach = 4.2,
			damage = 11,
			biteCooldown = 1.6,
			knock = 0,
			knockback = 0.6,
			stagger = 0.7,
			shriek = 30,
			drops = { coins = { 0.35, 1, 3 } },
			leash = 70,
			voice = 0.8,
			sounds = { Alert = "N1CaveAlert", Bite = "N1CaveBite", Hit = "N1CaveHit", Die = "N1CaveDie" },
			killTitle = "SURROUNDED",
			killText = "You heard them coming. You just didn't count them.",
			feedText = "was pulled down by the pale things in the trees",
			resultText = "Pulled down in the woods",
			rewardName = "cave creep",
			agent = { AgentRadius = 1.3, AgentHeight = 6, AgentCanJump = false },
		}
	end
	local d = base :: { [string]: any }
	d.alias = "CaveCreep"
	d.leash = 120 -- (out here they wander further than in Night 1's trees)
	d.sightRange = outdoorSight
	d.hold = guarded(d.hold)
	return d
end

local function hallDef(): { [string]: any }
	return {
		alias = "HallCreep",
		build = EnemyRig.builder("HallCreep"),
		onSpawn = function(m: Model)
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 9,
		speed = 17,
		wander = 4,
		sight = 60,
		sightRange = outdoorSight,
		hearing = 0.35,
		reach = 5,
		damage = 34,
		biteCooldown = 1.35,
		knock = 0.55,
		knockback = 0.15,
		stagger = 0.4,
		poise = 1.4,
		finisher = { lift = 2.2, reach = 2.6, time = 2.1 },
		shriek = 0, -- (it doesn't make a sound)
		unreachable = { leave = true },
		drops = { ammo = { 0.7, 3, 5 }, coins = { 0.6, 3, 6 } },
		leash = 200,
		voice = 0.82,
		sounds = { Alert = "N1CreepHiss", Bite = "N1CreepSlash", Hit = "N1CreepHit", Die = "N1CreepDie" },
		warn = {
			range = 70,
			near = 12,
			rustle = { "StalkRustle1", "StalkRustle2", "LeafStep" },
			step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
			brush = { "StalkBrush1", "StalkBrush2" },
			crack = { "StalkCrack1", "TwigSnap" },
			run = { "StalkCrash1", "StalkCrash2" },
			crackChance = 0.1,
			pitch = 0.8,
			volume = 0.7,
		},
		inspect = {
			"Its arms hang past its knees. Even now.",
			"Fingers like blades. It came out of the dark between the houses.",
		},
		killTitle = "OPENED UP",
		killText = "It was out there in the dark all along. You never put a light on it.",
		feedText = "was cut down by something tall in the dark",
		resultText = "Cut down in the dark",
		rewardName = "hall stalker",
		agent = { AgentRadius = 1.3, AgentHeight = 7.5, AgentCanJump = false, WaypointSpacing = 4 },
		hold = guarded(hallHold),
	}
end

-- The three added 2026-12-12 (bodies: assets/enemies/<FleshKing|Shade|Skinwalker>), one way each
-- to come at you that the others don't:
--   Brute       the big thing covered in faces: slow (you out-walk it), heard a long way off
--               (heavy steps, the faces moaning), very hard to put down, and one blow knocks you flat
--   Shade       the black thing with the white mask: silent, all but invisible in the dark, it trails
--               you and gets very close; a beam held on it drives it back every time
--   Skinwalker  the pale grinning man: it trails you making a person's sounds (a cough, someone
--               panting, a door handle), and a beam held on it makes it charge at once
local function bruteDef(): { [string]: any }
	return {
		alias = "FleshKing",
		build = EnemyRig.builder("FleshKing"),
		onSpawn = function(m: Model)
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 26,
		speed = 11.5,
		wander = 3.5,
		sight = 48,
		sightRange = outdoorSight,
		hearing = 0.9,
		reach = 6,
		damage = 45,
		biteCooldown = 2,
		knock = 0.75,
		knockback = 0.05,
		stagger = 0.25,
		poise = 3,
		finisher = { lift = 3, reach = 3.4, time = 2.4 },
		shriek = 160,
		unreachable = { leave = true },
		drops = { ammo = { 1, 4, 8 }, coins = { 1, 6, 12 } },
		leash = 160,
		voice = 0.6,
		sounds = { Alert = "N1CaveAlert", Bite = "N1BigfootMaul", Hit = "N1CreepHit", Die = "N1CreepDie" },
		warn = {
			range = 120,
			near = 16,
			rustle = { "N1BigfootHuff" },
			step = { "N1BigfootThud" },
			brush = { "StalkBrush1", "StalkBrush2", "StalkBrush3" },
			crack = { "StalkCrack3", "StalkCrack4", "TwigSnap" },
			run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
			crackChance = 0.3,
			pitch = 0.62,
			volume = 1,
		},
		inspect = {
			"Faces. All over it. Some of them still look surprised.",
			"One of the faces on its arm has its mouth open. I don't look closer.",
		},
		killTitle = "CRUSHED",
		killText = "You heard it coming the whole way. It never had to hurry.",
		feedText = "was crushed by something covered in faces",
		resultText = "Crushed in the dark",
		rewardName = "flesh brute",
		agent = { AgentRadius = 2, AgentHeight = 9.5, AgentCanJump = false, WaypointSpacing = 4 },
		hold = guarded(nil),
	}
end

local function shadeDef(): { [string]: any }
	return {
		alias = "Shade",
		build = EnemyRig.builder("Shade"),
		onSpawn = function(m: Model)
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 4,
		speed = 17.5,
		wander = 4,
		sight = 55,
		sightRange = outdoorSight,
		hearing = 0.5,
		reach = 4.6,
		damage = 24,
		biteCooldown = 1.05,
		knock = 0.2,
		knockback = 0.45,
		stagger = 0.45,
		finisher = { reach = 2.6, time = 1.7 },
		shriek = 0,
		unreachable = { leave = true },
		drops = { ammo = { 0.5, 2, 4 }, coins = { 0.6, 2, 5 } },
		leash = 200,
		stalk = {
			when = gate,
			range = 130,
			far = 45,
			near = 12,
			closeTime = 60,
			speed = 14,
			spot = 22,
			exposed = 6,
			patience = 4,
			light = 62,
			lightCone = 26,
			bold = 99, -- (a beam drives it back every time)
			giveUp = 30,
			persist = 3,
			perTarget = 1,
			leash = 480,
			safe = function(pos: Vector3): boolean
				return refuge(pos)
			end,
			onRepel = onRepel,
		},
		warn = {
			range = 60,
			near = 10,
			rustle = {},
			step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
			brush = { "StalkStep1", "StalkStep3" },
			crack = { "StalkCrack1" },
			run = { "StalkBrush1", "StalkBrush2" },
			crackChance = 0.05,
			pitch = 0.95,
			volume = 0.45,
		},
		voice = 0.7,
		sounds = { Alert = "N1CreepHiss", Bite = "N1CreepSlash", Hit = "N1GrinHit", Die = "N1CreepDie" },
		inspect = {
			"The mask's the only part of it the light picks out.",
			"There's no face under the mask. Just more of the black.",
		},
		killTitle = "UNSEEN",
		killText = "It was right behind you. It always was.",
		feedText = "was taken by something they never saw",
		resultText = "Taken in the dark",
		rewardName = "shade",
		agent = { AgentRadius = 1.2, AgentHeight = 7, AgentCanJump = false },
		hold = guarded(nil),
	}
end

local function skinwalkerDef(): { [string]: any }
	return {
		alias = "Skinwalker",
		build = EnemyRig.builder("Skinwalker"),
		onSpawn = function(m: Model)
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 6,
		speed = 19,
		wander = 5,
		sight = 60,
		sightRange = outdoorSight,
		hearing = 1,
		reach = 4.8,
		damage = 28,
		biteCooldown = 1,
		knock = 0.3,
		knockback = 0.35,
		stagger = 0.35,
		poise = 1.2,
		finisher = { reach = 2.6, time = 1.9 },
		shriek = 120,
		unreachable = { leave = true },
		drops = { ammo = { 0.6, 2, 5 }, coins = { 0.7, 3, 6 } },
		leash = 220,
		stalk = {
			when = gate,
			range = 150,
			far = 55,
			near = 22,
			closeTime = 65,
			speed = 15,
			spot = 30,
			exposed = 4,
			light = 58,
			bold = 0, -- (a beam held on it: it comes, now)
			giveUp = 30,
			persist = 5,
			perTarget = 1,
			leash = 520,
			safe = function(pos: Vector3): boolean
				return refuge(pos)
			end,
		},
		-- Not leaves: a person's sounds, from wherever it is.
		warn = {
			range = 95,
			near = 14,
			rustle = { "CareerCultGrunt", "CareerOxygenInhale" },
			step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
			brush = { "Rattle", "CareerCultGrunt" },
			crack = { "CareerTwig", "StalkCrack2" },
			run = { "StalkCrash1", "StalkCrash2" },
			crackChance = 0.2,
			pitch = 0.93,
			volume = 0.75,
		},
		voice = 0.72,
		sounds = { Alert = "N1CaveDie", Bite = "N1GrinBite", Hit = "N1CaveHit", Die = "N1GrinDie" },
		inspect = {
			"It looks like a man. Almost. The grin goes back too far.",
			"That breathing I kept hearing. It was this.",
		},
		killTitle = "FOLLOWED",
		killText = "Someone was breathing behind you all night. It wasn't your crew.",
		feedText = "was run down by something that sounded like a person",
		resultText = "Followed in the dark",
		rewardName = "pale man",
		agent = { AgentRadius = 1.2, AgentHeight = 7, AgentCanJump = false },
		hold = guarded(nil),
	}
end

-- The cultists (docs/CAREER.md, phase 2c) ----------------------------------------------------------
-- Groups of three to five in robes, out from the heist's start, walking the sidewalks slowly (a
-- little off the road) or the dark edges. Passive: someone within about 35 studs and in sight and
-- the whole group stops and turns to stare at the nearest of you, silent, until everyone's past
-- about 45 studs or out of sight about 4 s; then they walk on. Hit one (anything: the bat, the
-- axe, a gun, a grenade, fire, the car) and its whole group comes for whoever did it, fast, with
-- daggers: a cut wounds you (Career/Wounds.cut); cut again (or down) and they take you instead
-- of killing you. No death, no life lost: a fade, "You come to somewhere cold.", and you're in the
-- abandoned house's cell (the bag left where you fell). They give up after about 20 s out of sight
-- or 150 studs from where it started, and never reach anyone in a car: they stand round it.

local CULT_WALK = 5.5
local CULT_STARE = 35
local CULT_RELEASE = 45
local CULT_LOOK_AWAY = 4
local CULT_GIVE_UP_SIGHT = 20
local CULT_GIVE_UP_DIST = 150
local CULT_SEE = 130
local CULT_SIDEWALK = 14 -- (the road's half width, 11, and a step: the sidewalk)
local CULT_SLOTS = {
	V3(0, 0, 0),
	V3(-3, 0, 4),
	V3(3, 0, 4),
	V3(0, 0, 8),
	V3(-3, 0, 11.5),
	V3(3, 0, 11.5),
}
local CULT_CUT_LINE = "You come to somewhere cold."
local CULT_LOOSE_LINE = "You come to. They're gone."

type Cult = {
	id: number,
	members: { Model },
	mode: string, -- "wander" | "stare" | "hostile"
	route: string, -- "street" | "edge"
	from: number?, -- (street: the node it left, the node it's walking to)
	to: number?,
	side: number,
	goal: Vector3?,
	movedAt: number,
	lastPos: Vector3?,
	watchedAt: number,
	stareAt: Player?,
	target: Player?,
	startPos: Vector3?,
	seenAt: number,
	updated: number,
}
local cults: { [number]: Cult } = {}
local cultOf: { [Model]: Cult } = {}
local taking: { [Player]: boolean } = {}
local cellTake: ((Player) -> CFrame?)? = nil -- (the cell, below: a spot in it, re-locked)

local function alive(m: Model): boolean
	local h = m:FindFirstChildOfClass("Humanoid")
	return m.Parent ~= nil and h ~= nil and h.Health > 0 and m:GetAttribute("MinionState") ~= "Dead"
end

local function cultLeader(g: Cult): Model?
	for _, m in g.members do
		if alive(m) then
			return m
		end
	end
	return nil
end

local function cultCentre(g: Cult): Vector3?
	local sum, n = Vector3.zero, 0
	for _, m in g.members do
		local r = alive(m) and m.PrimaryPart
		if r then
			sum += r.Position
			n += 1
		end
	end
	return if n > 0 then sum / n else nil
end

-- The road graph: who's linked to whom.
local roadAdj: { [number]: { number } }? = nil
local function adjacency(): { [number]: { number } }
	if roadAdj then
		return roadAdj
	end
	local adj: { [number]: { number } } = {}
	for _, l in (map and map.Road and map.Road.links) or {} do
		local a, b = l[1], l[2]
		if type(a) == "number" and type(b) == "number" then
			adj[a] = adj[a] or {}
			adj[b] = adj[b] or {}
			table.insert(adj[a], b)
			table.insert(adj[b], a)
		end
	end
	roadAdj = adj
	return adj
end

local function node(i: number?): Vector3?
	local nodes = map and map.Road and map.Road.nodes
	local n = nodes and i and nodes[i]
	return if typeof(n) == "Vector3" then n else nil
end

-- The sidewalk beside the road from node a to node b, at b (on the group's side).
local function sidewalk(a: number, b: number, side: number): Vector3?
	local pa, pb = node(a), node(b)
	if not pa or not pb then
		return nil
	end
	local d = flat(pb - pa)
	if d.Magnitude < 0.5 then
		return pb
	end
	local across = d.Unit:Cross(Vector3.yAxis) * side
	local p = pb + across * CULT_SIDEWALK - d.Unit * 6 -- (short of the junction itself)
	return ground(p) or p
end

-- The dark edge: a point on a wild's rim, toward the houses.
local function edgePoint(near: Vector3?): Vector3?
	local wilds = (map and map.Wilds) or {}
	if #wilds == 0 then
		return nil
	end
	local best, bestD = nil, math.huge
	for _ = 1, 6 do
		local w = wilds[rng:NextInteger(1, #wilds)]
		local a = rng:NextNumber(0, math.pi * 2)
		local g = ground(w.center + V3(math.cos(a), 0, math.sin(a)) * (w.radius or 40) * rand(0.75, 1))
		if g and not refuge(g) and not oldHouseGrounds(g, 10) then -- (the cult keeps out of it)
			local d = if near then math.abs(flatDist(g, near) - 70) else 0
			if d < bestD then
				best, bestD = g, d
			end
		end
	end
	return best
end

local function nextGoal(g: Cult, here: Vector3)
	if g.route == "street" and g.to then
		local adj = adjacency()
		local nexts = adj[g.to] or {}
		local choices = {}
		for _, n in nexts do
			if n ~= g.from then
				table.insert(choices, n)
			end
		end
		if #choices == 0 then
			choices = nexts
		end
		if #choices > 0 then
			local n = choices[rng:NextInteger(1, #choices)] -- (a dead end: back up the other side)
			g.from, g.to = g.to, n
			g.goal = sidewalk(g.from :: number, n, g.side)
			return
		end
	end
	g.goal = edgePoint(here) or here
end

local function cultFace(m: Model, at: Vector3)
	local r = m.PrimaryPart
	if r then
		face(r, at)
	end
end

local function seenBy(g: Cult, p: Player, within: number): boolean
	local r = rootOf(p)
	if not r or p:GetAttribute("Hidden") then
		return false
	end
	refreshRays()
	for _, m in g.members do
		local mr = alive(m) and m.PrimaryPart
		if mr then
			local d = (r.Position - mr.Position).Magnitude
			if d < within and clearLine(mr.Position + V3(0, 2, 0), r.Position + V3(0, 1.5, 0)) then
				return true
			end
		end
	end
	return false
end

local function nearestTo(g: Cult, within: number): (Player?, number)
	local c = cultCentre(g)
	local best, bestD = nil, within
	if not c then
		return nil, math.huge
	end
	for _, p in survivors() do
		local r = rootOf(p)
		if r and not p:GetAttribute("Hidden") and not p:GetAttribute("CareerCuffing") then
			local d = (r.Position - c).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best, bestD
end

local function calm(g: Cult, forgetFor: number?)
	local p = g.target
	g.mode = "wander"
	g.target = nil
	g.startPos = nil
	g.stareAt = nil
	g.watchedAt = 0
	if p then
		for _, m in g.members do
			if alive(m) then
				Game.Minions.forget(m, p, forgetFor or 30)
			end
		end
	end
	local c = cultCentre(g)
	if c then
		nextGoal(g, c)
	end
end

-- Hit (or one of them killed): the whole group comes for `by`.
local function provoke(model: Model, by: Player?)
	local g = cultOf[model]
	if not g or not by or not by.Parent or taking[by] then
		return
	end
	local t = os.clock()
	local fresh = g.mode ~= "hostile" or g.target ~= by
	g.mode = "hostile"
	g.target = by
	g.seenAt = t
	local r = model.PrimaryPart
	g.startPos = if fresh or not g.startPos then (if r then r.Position else cultCentre(g)) else g.startPos
	if fresh then
		local first = true
		for _, m in g.members do
			if alive(m) then
				Game.Minions.engage(m, by, not first)
				first = false
			end
		end
	end
end

-- Taken: a fade, and they come to in the abandoned house's cell (else where they fell, the group
-- gone). Never a death.
local function take(p: Player, g: Cult?)
	if taking[p] then
		return
	end
	taking[p] = true
	for _, other in cults do
		if other.target == p then
			calm(other, 60)
		end
	end
	if g and g.target == p then
		calm(g, 60)
	end
	local W = Creatures.wounds()
	local spot = if cellTake then cellTake(p) else nil
	p:SetAttribute("InCutscene", true)
	Net.Event:FireClient(
		p,
		"CareerFade",
		{ t = 0.8, hold = 2.4, sub = if spot then CULT_CUT_LINE else CULT_LOOSE_LINE }
	)
	task.delay(0.85, function()
		local c = p.Character
		local r = rootOf(p)
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if c and r and h and h.Health > 0 then
			local storage = script.Parent:FindFirstChild("Storage")
			if storage and storage:IsA("ModuleScript") then
				local ok, S = pcall(require, storage)
				if ok and type(S) == "table" and type(S.dropBag) == "function" then
					pcall(S.dropBag, p, r.CFrame)
				end
			end
			if spot then
				c:PivotTo(spot)
				r.AssemblyLinearVelocity = Vector3.zero
			end
			if W and type(W.heal) == "function" then
				pcall(W.heal, p, 0.6)
			elseif h.Health < h.MaxHealth * 0.6 then
				h.Health = h.MaxHealth * 0.6
			end
		end
	end)
	task.delay(0.85 + 2.4, function()
		if p.Parent then
			p:SetAttribute("InCutscene", nil)
		end
		taking[p] = nil
	end)
end

-- Their slash (Minions' onBite): only ever at whoever they're after; a cut, or they take you.
local function cultBite(model: Model, p: Player): boolean
	local g = cultOf[model]
	local root = model.PrimaryPart
	if not g or g.mode ~= "hostile" or g.target ~= p or not root or taking[p] then
		return true
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return true
	end
	sfx("N1CreepSlash", root, { Volume = 0.95, PlaybackSpeed = rand(1.05, 1.2), RollOffMaxDistance = 60 })
	local W = Creatures.wounds()
	if W and type(W.cut) == "function" then
		local ok, cut = pcall(W.cut, p, root.Position)
		if ok and cut then
			return true
		end
		take(p, g)
		return true
	end
	-- (Without Career/Wounds: a plain cut while there's blood to spare, then they take you.)
	if h.Health > 30 then
		Net.Event:FireClient(p, "Bitten", root.Position, 22)
		h:TakeDamage(22)
	else
		take(p, g)
	end
	return true
end

-- A group's say, once a tick (whichever of them Minions asks first).
local function cultUpdate(g: Cult, t: number)
	if t - g.updated < 0.15 then
		return
	end
	g.updated = t
	local lead = cultLeader(g)
	local lr = lead and lead.PrimaryPart
	if not lead or not lr then
		return
	end
	if g.mode == "hostile" then
		local p = g.target
		local pr = p and p.Parent and Game.Survivors.isAlive(p) and rootOf(p) or nil
		if not p or not pr or taking[p] then
			calm(g)
			return
		end
		if seenBy(g, p, CULT_SEE) and not refuge(pr.Position) then
			g.seenAt = t
		end
		if
			t - g.seenAt > CULT_GIVE_UP_SIGHT
			or (g.startPos and flatDist(pr.Position, g.startPos) > CULT_GIVE_UP_DIST)
		then
			calm(g)
		end
		return
	end
	-- Someone close, in sight: they stop and stare (until everyone's gone on, or out of sight).
	local p, d = nearestTo(g, CULT_RELEASE)
	local looked = p ~= nil and seenBy(g, p :: Player, CULT_RELEASE)
	if looked then
		g.watchedAt = t
	end
	if g.mode == "stare" then
		local gone = if p == nil then 0.5 else CULT_LOOK_AWAY
		if t - g.watchedAt > gone then
			g.mode = "wander"
			g.stareAt = nil
		else
			g.stareAt = if looked then p else g.stareAt
		end
	elseif looked and d < CULT_STARE then
		g.mode = "stare"
		g.stareAt = p
		g.watchedAt = t
	end
	if g.mode == "wander" then
		local here = lr.Position
		if not g.goal or flatDist(g.goal, here) < 4 then
			nextGoal(g, here)
			g.movedAt = t
		end
		if g.lastPos and flatDist(g.lastPos, here) > 1 then
			g.movedAt = t
		elseif t - g.movedAt > 4 then
			nextGoal(g, here) -- (stuck on something: somewhere else)
			g.movedAt = t
		end
		g.lastPos = here
	end
end

local function cultHold(model: Model, t: number): boolean
	threshold(model)
	local g = cultOf[model]
	local root = model.PrimaryPart
	if not g or not root then
		return true
	end
	cultUpdate(g, t)
	if g.mode == "hostile" then
		local p = g.target
		local pr = p and rootOf(p)
		if not p or not pr then
			return true
		end
		if riding(p) or refuge(pr.Position) then
			-- (In a car, or a lit house: they stand round it, and wait.)
			local i = table.find(g.members, model) or 1
			local a = (i / math.max(1, #g.members)) * math.pi * 2
			local ring = pr.Position + V3(math.cos(a), 0, math.sin(a)) * (if riding(p) then 8 else 14)
			ring = Steer.outside(ring, STEER) -- (not in the car's side: beside it)
			if refuge(ring) then
				return true
			end
			if flatDist(ring, root.Position) > 2 then
				steer(model, ring, 14)
			else
				task.defer(cultFace, model, pr.Position)
			end
			return true
		end
		local tid = model:GetAttribute("TargetId")
		if tid ~= p.UserId then
			if typeof(tid) == "number" and tid ~= 0 then
				local other = Players:GetPlayerByUserId(tid)
				if other then
					Game.Minions.forget(model, other, 6)
				end
			end
			Game.Minions.engage(model, p, true)
		end
		return false
	end
	-- (Wherever they've walked to is home: Minions' leash never sends them back to where they came
	-- out, mid-chase.)
	Game.Minions.rehome(model, root.Position)
	if g.mode == "stare" then
		local p = g.stareAt
		local pr = p and rootOf(p)
		if pr then
			task.defer(cultFace, model, pr.Position)
		end
		return true
	end
	-- Walking on: the first of them to the goal, the rest behind in a loose file.
	local lead = cultLeader(g)
	local lr = lead and lead.PrimaryPart
	if not lead or not lr or not g.goal then
		return true
	end
	if model == lead then
		steer(model, g.goal :: Vector3, CULT_WALK)
		return true
	end
	local i = table.find(g.members, model) or 2
	local slot = CULT_SLOTS[math.min(i, #CULT_SLOTS)]
	local dir = flat(g.goal :: Vector3 - lr.Position)
	dir = if dir.Magnitude > 0.1 then dir.Unit else flat(lr.CFrame.LookVector).Unit
	local frame = CFrame.lookAt(lr.Position, lr.Position + dir)
	local spot = frame:PointToWorldSpace(slot)
	local behind = flatDist(spot, root.Position)
	if behind > 1.5 then
		steer(model, spot, if behind > 8 then CULT_WALK * 1.6 else CULT_WALK)
	end
	return true
end

-- A dagger in its right hand (CreatorStore.Career.Dagger, else a plain blade).
local function arm(m: Model)
	local hand = m:FindFirstChild("RightHand") or m:FindFirstChild("Right Arm") or m:FindFirstChild("RightLowerArm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local grip = hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.45, -0.15)
	local store = game:GetService("ServerStorage"):FindFirstChild("CreatorStore")
	local career = store and store:FindFirstChild("Career")
	local src = career and career:FindFirstChild("Dagger")
	local blade: Instance
	if src and (src:IsA("Model") or src:IsA("BasePart")) then
		blade = src:Clone()
		local cf, size
		if blade:IsA("Model") then
			cf, size = blade:GetBoundingBox()
		else
			cf, size = (blade :: BasePart).CFrame, (blade :: BasePart).Size
		end
		-- (Its long side forward out of the fist, the near end in the hand.)
		local long = math.max(size.X, size.Y, size.Z)
		local axis = if long == size.X
			then CFrame.Angles(0, math.rad(90), 0)
			elseif long == size.Y then CFrame.Angles(math.rad(-90), 0, 0)
			else CFrame.new()
		local scale = math.clamp(1.6 / math.max(long, 0.1), 0.3, 3)
		if blade:IsA("Model") then
			blade:ScaleTo(scale)
			cf, size = blade:GetBoundingBox()
			long = math.max(size.X, size.Y, size.Z)
		end
		local want = grip * CFrame.new(0, 0, -long * 0.32) * axis:Inverse()
		if blade:IsA("Model") then
			blade:PivotTo(want * cf:ToObjectSpace(blade:GetPivot()))
		else
			(blade :: BasePart).CFrame = want
		end
	else
		local model = Instance.new("Model")
		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = V3(0.22, 0.22, 0.55)
		handle.Color = Color3.fromRGB(46, 34, 26)
		handle.Material = Enum.Material.Wood
		handle.CFrame = grip
		handle.Parent = model
		local b = Instance.new("Part")
		b.Name = "Blade"
		b.Size = V3(0.06, 0.24, 1.15)
		b.Color = Color3.fromRGB(170, 168, 160)
		b.Material = Enum.Material.Metal
		b.Reflectance = 0.1
		b.CFrame = grip * CFrame.new(0, 0, -0.85)
		b.Parent = model
		local guard = Instance.new("Part")
		guard.Name = "Guard"
		guard.Size = V3(0.12, 0.5, 0.08)
		guard.Color = Color3.fromRGB(70, 64, 56)
		guard.Material = Enum.Material.Metal
		guard.CFrame = grip * CFrame.new(0, 0, -0.3)
		guard.Parent = model
		blade = model
	end
	blade.Name = "Dagger"
	local parts = if blade:IsA("BasePart") then { blade } else {}
	for _, d in blade:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ProximityPrompt") then
			d:Destroy()
		end
	end
	for _, p in parts do
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		weld(hand, p)
	end
	blade.Parent = m
end

local function cultistDef(): { [string]: any }
	-- (The body and voice from backup/removed-2026-12-11 Night3/Cultists; the rest phase 2c's.)
	return {
		alias = "Cultist",
		build = EnemyRig.builder("Cultist"),
		onSpawn = function(m: Model)
			arm(m)
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 7,
		speed = 22, -- (provoked: faster than your sprint)
		wander = 0,
		sight = 40,
		sightRange = outdoorSight,
		hearing = 0.3,
		reach = 4.6,
		damage = 0, -- (their cut is the night's own: onBite)
		biteCooldown = 1.0,
		knock = 0,
		knockback = 0.25,
		stagger = 0.35,
		poise = 1.2,
		shriek = 0,
		unreachable = { leave = true },
		drops = { ammo = { 0.4, 2, 4 }, coins = { 0.7, 2, 5 } },
		reward = 2,
		leash = 600, -- (their own leash: CULT_GIVE_UP_DIST from where it started)
		voice = 0.74, -- (low: Minions plays its sounds slower and deeper)
		sounds = { Alert = "CareerCultCall", Bite = "CareerCultClaw", Hit = "CareerCultGrunt", Die = "CareerCultDie" },
		inspect = {
			"Black robe, rope belt. Barefoot, out here.",
			"A mark burned into his palm.",
			"Wax under his nails. Candle wax.",
		},
		killTitle = "TAKEN",
		killText = "They walked out of the dark together. They left the same way.",
		feedText = "was taken by people in robes",
		resultText = "Taken in the dark",
		rewardName = "cultist",
		agent = { AgentRadius = 1.2, AgentHeight = 6, AgentCanJump = false },
		hold = cultHold,
		onBite = cultBite,
		onHurt = function(model: Model, by: Player?, _opts: any)
			provoke(model, by)
		end,
		onDeath = function(model: Model, killer: Player?)
			provoke(model, killer)
			cultOf[model] = nil
		end,
	}
end

local function gnomeDef(): { [string]: any }
	-- (From backup/removed-2026-12-11 Night4/Gnomes.)
	return {
		alias = "Gnome",
		build = EnemyRig.builder("Gnome"),
		onSpawn = EnemyRig.animate,
		health = 4,
		speed = 17, -- (faster than a walk: turn your back and they close in)
		wander = 3,
		sight = 40,
		sightRange = outdoorSight,
		stealthSight = false,
		hearing = 0.4,
		reach = 3.4,
		damage = 12,
		biteCooldown = 1.0,
		knock = 0.1,
		knockback = 0.5,
		stagger = 0.4,
		poise = 0.9,
		shriek = 0, -- (silent)
		unreachable = { leave = true },
		drops = { coins = { 0.35, 1, 3 }, ammo = { 0.08, 2, 2 } },
		leash = 90,
		voice = 0.86,
		sounds = {
			Alert = "CareerGnomeWobble",
			Bite = "CareerGnomeBite",
			Hit = "CareerGnomeHit",
			Die = "CareerGnomeBreak",
		},
		-- Ceramic scraping on the path behind you while it moves.
		warn = {
			range = 45,
			near = 8,
			rustle = { "CareerGnomeScrape" },
			step = { "CareerGnomeScrape" },
			brush = { "CareerGnomeScrape" },
			crack = { "CareerGnomeWobble" },
			run = { "CareerGnomeScrape" },
			crackChance = 0.15,
			pitch = 1.25,
			volume = 0.5,
		},
		inspect = {
			"It's... painted clay. But it bled.",
			"A painted smile. Real teeth behind it.",
		},
		killTitle = "YOU LOOKED AWAY",
		killText = "They were facing the house when you walked past.",
		feedText = "was dragged down by lawn gnomes",
		resultText = "Looked away",
		rewardName = "gnome",
		agent = { AgentRadius = 0.8, AgentHeight = 2.6, AgentCanJump = false },
		hold = guarded(gnomeHold),
	}
end

local function dogDef(): { [string]: any }
	return {
		alias = "WoodsDog",
		build = buildDog,
		health = 4,
		speed = 21, -- (in its bursts: a lope faster than you can run, then it stops)
		wander = 4,
		sight = 44,
		sightRange = outdoorSight,
		stealthSight = false, -- (by nose)
		hearing = 0.9,
		reach = 3.6,
		damage = 14,
		biteCooldown = 1.1,
		knock = 0.2,
		knockName = "dog",
		shriek = 150,
		leash = 160,
		voice = 0.82,
		sounds = { Alert = "CareerBark", Bite = "CareerDogBite", Hit = "CareerDogYelp", Die = "CareerDogYelp" },
		stalk = {
			when = gate,
			range = 130,
			far = 50,
			near = 18,
			closeTime = 55,
			speed = 14,
			spot = 24,
			exposed = 5,
			light = 42,
			bold = 2,
			persist = 3,
			shake = 34,
			shakeTime = 1.5,
			giveUp = 35,
			perTarget = 1,
			leash = 520,
			safe = function(pos: Vector3): boolean
				return refuge(pos)
			end,
			onRepel = onRepel,
		},
		warn = {
			range = 95,
			rustle = { "StalkRustle1", "StalkRustle2", "StalkRustle3", "StalkRustle4", "LeafStep" },
			step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
			brush = { "StalkBrush1", "StalkBrush2", "CareerGrowl" },
			crack = { "StalkCrack1", "StalkCrack2", "CareerTwig", "TwigSnap" },
			run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
			crackChance = 0.14,
			pitch = 0.92,
		},
		inspect = {
			"Nobody's dog. Not for a long time.",
			"Its ribs show through the fur. It was hungry.",
		},
		killTitle = "RUN TO GROUND",
		killText = "The dogs out past the houses never stop moving.",
		feedText = "was run down by dogs",
		resultText = "Run down by the dogs",
		rewardName = "wild dog",
		agent = { AgentRadius = 1.2, AgentHeight = 3.5, AgentCanJump = false, WaypointSpacing = 4 },
		hold = guarded(dogHold),
		unreachable = { leave = true },
	}
end

local function bigfootDef(): { [string]: any }
	return {
		alias = "Bigfoot", -- (the car throws itself off it: FreeCar's BIG kinds)
		carProof = true,
		build = EnemyRig.builder("Bigfoot"),
		onSpawn = function(m: Model)
			attachBig(m)
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
			end
			EnemyRig.animate(m, { lookIdle = true, rises = true })
		end,
		health = BIG_TUNE.health,
		speed = 13.5,
		wander = 4.5,
		sight = SIGHT_DARK,
		ownLight = true,
		sightRange = outdoorSight,
		hearing = 0.9,
		reach = 5.2,
		damage = BIG_TUNE.bite,
		biteCooldown = 1.8,
		knock = 0,
		knockback = 0.1,
		stagger = 0.3,
		poise = 1.8,
		finisher = (N1Bigfoot and N1Bigfoot.KILL) or { reach = 3.6, time = 2.4, lift = 3, throw = 90 },
		shriek = 100,
		answersShriek = function(): boolean
			return false
		end,
		drops = { ammo = { 1, 4, 5 }, coins = { 1, 6, 10 } },
		reward = 3,
		leash = BIG_LEASH,
		voice = 0.8,
		sounds = { Alert = "N1BigfootRoar", Bite = "N1BigfootMaul", Hit = "N1BigfootHurt", Die = "N1BigfootDie" },
		warn = {
			range = 120,
			near = 18,
			rustle = { "StalkRustle1", "StalkRustle2", "StalkRustle3", "StalkRustle4" },
			step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
			brush = { "StalkBrush1", "StalkBrush2", "StalkBrush3" },
			crack = { "StalkCrack1", "StalkCrack2", "StalkCrack3", "StalkCrack4", "TwigSnap" },
			run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
			crackChance = 0.4,
			pitch = 0.7,
			volume = 1.15,
		},
		inspect = {
			"It's real. Nobody's ever going to believe this.",
			"Its hands are almost human.",
		},
		killTitle = "TOO BIG TO RUN FROM",
		killText = "It called them all night. You followed the sound.",
		feedText = "was torn apart by something huge in the trees",
		resultText = "Torn apart behind the houses",
		rewardName = "bigfoot",
		agent = { AgentRadius = 1.8, AgentHeight = 9.5, AgentCanJump = false },
		hold = bigHold,
		onHurt = bigHurt,
		secondWind = {
			after = RISE_AFTER,
			health = RISE_HEALTH,
			heave = RISE_HEAVE,
			onFall = bigFallen,
			onRise = bigRising,
		},
		onDeath = function(m: Model)
			brains[m] = nil
			local root = m.PrimaryPart
			if root then
				local pos = root.Position
				task.delay(2.5, function()
					thinkNear(pos, 160, THOUGHT_DEAD)
				end)
			end
		end,
	}
end

-- The abandoned house's stock ------------------------------------------------------------------------
-- Dormant at its spots (idle, out of sight) until someone's inside or a set of its boards comes
-- off; then they hunt it like any of their kind, never past its grounds (house.leash).

type Housed = { house: any, home: Vector3, dormant: boolean, cellar: boolean, center: Vector3, radius: number }
local housed: { [Model]: Housed } = {}
local stocked: any = nil -- (the house tonight)
local boards: { Instance } = {}
local boardOpen: { [Instance]: boolean } = {}

local function wakeOne(model: Model, toward: Vector3?, force: boolean?)
	local h = housed[model]
	if not h or not h.dormant or (h.cellar and not force) then
		return -- (the cellar's wait for the cell door: wakeCellar)
	end
	h.dormant = false
	h.cellar = false
	if toward then
		task.delay(rand(0, 0.8), function()
			if model.Parent then
				Game.Minions.investigate(model, toward)
			end
		end)
	end
end

local function houseHold(inner: ((Model, number) -> boolean)?): (Model, number) -> boolean
	return function(model: Model, t: number): boolean
		local h = housed[model]
		local root = model.PrimaryPart
		if not h or not root then
			return if inner then inner(model, t) else false
		end
		if h.dormant then
			return true -- (stood where it waits, in the dark)
		end
		-- Never past the house's grounds: whoever it was after out there, it lets be a while, and
		-- goes back in.
		local p, pr = targetOf(model)
		if p and pr and flatDist(pr.Position, h.center) > h.radius + 4 then
			Game.Minions.forget(model, p, 8)
			Game.Minions.investigate(model, h.home)
		elseif flatDist(root.Position, h.center) > h.radius then
			if p then
				Game.Minions.forget(model, p, 6)
			end
			Game.Minions.investigate(model, h.home)
		end
		return if inner then inner(model, t) else false
	end
end

local function houseHurt(model: Model, _by: Player?, _opts: any)
	local root = model.PrimaryPart
	wakeOne(model, nil, true)
	if root then
		for other, h in housed do
			local orr = other.PrimaryPart
			if h.dormant and orr and (orr.Position - root.Position).Magnitude < 25 then
				wakeOne(other, root.Position)
			end
		end
	end
end

local function houseVariant(def: { [string]: any }, inner: ((Model, number) -> boolean)?): { [string]: any }
	local d = table.clone(def)
	d.stalk = nil -- (no trailing: it's in there, waiting)
	d.sightRange = nil
	d.leash = 60
	d.hold = houseHold(inner)
	local hurt = def.onHurt
	d.onHurt = function(model: Model, by: Player?, opts: any)
		houseHurt(model, by, opts)
		if hurt then
			hurt(model, by, opts)
		end
	end
	d.onDeath = def.onDeath
	d.killTitle = "THE HOUSE AT THE END"
	d.killText = "Everybody knew to leave that house alone."
	d.feedText = "didn't come out of the old house"
	d.resultText = "Never came out of the old house"
	return d
end

-- Setup ---------------------------------------------------------------------------------------------

local function define()
	local creep = creepDef()
	local creepHold = creep.hold
	local grinner = grinnerDef()
	local calledG = grinnerDef()
	-- The teacher's (Monsters): tougher and quicker, and they come looking.
	calledG.health = 9
	calledG.speed = 18.5
	calledG.sight = 70
	calledG.poise = 1.8
	calledG.stalk = table.clone(grinner.stalk)
	calledG.stalk.closeTime = 40
	calledG.stalk.bold = 1
	calledG.stalk.spot = 46
	calledG.inspect = {
		"It came when he called. They all did.",
		"Still grinning. It knew whose voice that was.",
	}
	calledG.killText = "He called them out of the trees, and they came."
	calledG.rewardName = "grinner"
	local hall = hallDef()
	local cult = cultistDef()
	local gnome = gnomeDef()
	local dog = dogDef()
	local brute, shade, skinwalker = bruteDef(), shadeDef(), skinwalkerDef()
	bigDef = bigfootDef()
	-- Let be a while, every creature out here heals back up (Minions' regen: server/Regen), the
	-- house's too (its variants are copies). Not the cultists: they're people, and people don't.
	for _, def in { creep, grinner, calledG, hall, gnome, dog, bigDef, brute, shade, skinwalker } do
		def.regen = REGEN
	end
	local M = Game.Minions
	M.define(K.Creep, creep)
	M.define(K.Grinner, grinner)
	M.define(K.Called, calledG)
	M.define(K.Hall, hall)
	M.define(K.Cultist, cult)
	M.define(K.Gnome, gnome)
	M.define(K.Dog, dog)
	M.define(K.Bigfoot, bigDef)
	M.define(K.Brute, brute)
	M.define(K.Shade, shade)
	M.define(K.Skinwalker, skinwalker)
	-- (The house: the same bodies, inside. Creep's hold had the threshold in front of Night 1's.)
	local houseCreep = houseVariant(creep, nil)
	houseCreep.hold = houseHold(function(model: Model, t: number): boolean
		return creepHold(model, t)
	end)
	M.define(K.HouseCreep, houseCreep)
	M.define(K.HouseGrinner, houseVariant(grinner, nil))
	M.define(K.HouseHall, houseVariant(hall, hallHold))
end

-- A life gone (caught out here, shot, arrested, anything): whatever was round them thinks that's
-- that. It walks off and is gone, after its next one somewhere else, unless someone else is right
-- there to go for. (The killer's own leave is Minions' leaveAfter, and only with a life to spare;
-- this is the rest of the pack, and a last life too. The old house's and the cult's keep to their
-- own ways.)
local DONE_RADIUS = 45
local NEXT_PREY = 28
function Creatures.onPlayerDied(player: Player, position: Vector3?)
	local dp = Game and Game.Survivors and Game.Survivors.deathPositions
	local at = position or (dp and dp[player])
	if not at then
		local r = Game and Game.Survivors and Game.Survivors.root(player)
		at = r and r.Position
	end
	if not at then
		return
	end
	local from: Vector3 = at
	task.delay(0.8, function()
		local others: { Vector3 } = {}
		for _, p in Game.Survivors.alivePlayers() do
			local r = p ~= player and Game.Survivors.root(p)
			if r then
				table.insert(others, r.Position)
			end
		end
		for m in tracked do
			local root = m.PrimaryPart
			local h = m:FindFirstChildOfClass("Humanoid")
			if not m.Parent or not root or not h or h.Health <= 0 or housed[m] or cultOf[m] then
				continue
			end
			if flatDist(root.Position, from) > DONE_RADIUS then
				continue
			end
			local prey = false
			for _, o in others do
				if (o - root.Position).Magnitude < NEXT_PREY then
					prey = true
					break
				end
			end
			if not prey then
				pcall(Game.Minions.leave, m, from)
			end
		end
	end)
end

function Creatures.setup(game_: any, map_: any, hooks_: { [string]: any }?)
	Game = game_
	map = map_ or map
	hooks = hooks_ or hooks
	if not defined then
		defined = true
		define()
	end
end

-- Spawning ---------------------------------------------------------------------------------------------

-- One `key` standing on `feet`, facing `toward` (else any way), tracked.
function Creatures.spawnOne(key: string, feet: Vector3, toward: Vector3?, opts: { [string]: any }?): Model?
	local kind = K[key]
	if not kind or not Game then
		return nil
	end
	local cf = CFrame.new(feet) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	if toward and flatDist(toward, feet) > 0.5 then
		cf = CFrame.lookAt(feet, V3(toward.X, feet.Y, toward.Z))
	end
	local m = Game.Minions.spawn(kind, cf)
	if m then
		m:SetAttribute("Home", feet)
		tracked[m] = {
			key = key,
			at = os.clock(),
			group = opts and opts.group,
			house = opts and opts.house,
			called = opts and opts.called,
		}
		m.Destroying:Connect(function()
			tracked[m] = nil
			housed[m] = nil
		end)
	end
	return m
end

-- `n` of `key` around `at` (each on the ground under it, with room to stand), as one group.
function Creatures.group(key: string, at: Vector3, n: number, spread: number?, toward: Vector3?, opts: any): { Model }
	groupN += 1
	local id = groupN
	local out = {}
	local o = if type(opts) == "table" then table.clone(opts) else {}
	o.group = id
	local box = if key == "Bigfoot" or key == "Brute" then BIG_BOX else CREEP_BOX
	for _ = 1, n do
		local feet: Vector3? = nil
		for _ = 1, 6 do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = (spread or 6) * math.sqrt(rng:NextNumber())
			local g = ground(at + V3(math.cos(a) * r, 0, math.sin(a) * r))
			if g and not refuge(g) and roomFor(g, box) then
				feet = g
				break
			end
		end
		local m = Creatures.spawnOne(key, feet or at, toward, o)
		if m then
			table.insert(out, m)
		end
	end
	groups[id] = out
	return out
end

-- The big one, in the trees about `dist` (ARRIVE_DIST) from `who`, away from the town, out of
-- their sight where it can be: it roars, a tree cracks far off, and it comes looking for them.
function Creatures.bigfoot(who: Player, dist: number?): Model?
	local r = rootOf(who)
	if not r then
		return nil
	end
	local centre = V3(4000, 0, 0)
	local houses = (map and map.Houses) or {}
	if #houses > 0 then
		local sum = Vector3.zero
		for _, h in houses do
			sum += if typeof(h.front) == "CFrame" then h.front.Position else Vector3.zero
		end
		centre = sum / #houses
	end
	local away = flat(r.Position - centre)
	local base = dist or ARRIVE_DIST
	for _, k in { 1, 1.4, 0.8 } do
		local at = spotNear(r.Position, away, base * k, math.min(ARRIVE_CLEAR, base * k * 0.7), BIG_BOX)
		if at then
			local m = Creatures.spawnOne("Bigfoot", at, r.Position)
			if m then
				local t = os.clock()
				local b = brainOf(m)
				b.home = at
				b.seekWho = who
				b.seekUntil = t + SEEK_TIME
				b.nextSeek = t + 2.5
				farSfx("N1BigfootRoar", at + V3(0, 7, 0), 1.4, 0.65)
				task.delay(0.6, function()
					farSfx("N1TreeCrack", at + V3(0, 4, 0), 1, 0.9)
				end)
				task.delay(3, function()
					thinkNear(at, 220, THOUGHT_ARRIVE)
				end)
			end
			return m
		end
	end
	return nil
end

-- Is the big one out there (on its feet, or playing dead)?
function Creatures.bigfootOut(): boolean
	for m, b in brains do
		if m.Parent and (m:GetAttribute("MinionState") ~= "Dead" or b.down) then
			return true
		end
	end
	return false
end

-- The teacher's call (Monsters): `n` of his grinners out of the trees at `at`, a scream, and they
-- go to look where `lureTo` is.
function Creatures.called(at: Vector3, n: number, lureTo: Vector3?): { Model }
	local group = Creatures.group("Called", at, n, 6, lureTo, { called = true })
	if #group > 0 then
		sfx("StalkCrash" .. rng:NextInteger(1, 3), at, {
			Volume = 1.1,
			PlaybackSpeed = 0.75,
			RollOffMode = Enum.RollOffMode.InverseTapered,
			RollOffMinDistance = 12,
			RollOffMaxDistance = 120,
		})
		Game.Minions.scream(group)
		if lureTo then
			for _, c in group do
				Game.Minions.investigate(c, lureTo)
			end
		end
	end
	return group
end

-- Driven into (FreeCar.onBigHit: the car's already thrown): the big one rears up and roars at it.
function Creatures.carHit(model: Model, car: Model?): boolean
	local b = brains[model]
	local root = model.PrimaryPart
	if not b or b.down or not root or model:GetAttribute("MinionState") == "Dead" then
		return false
	end
	local t = os.clock()
	if car and car.Parent then
		turn(root, car:GetPivot().Position, math.pi)
	end
	rear(model, b, t, nil, root, SHOVE_TIME)
	task.delay(0.25, function()
		if model.Parent then
			farSfx("N1BigfootRoar", eyeOf(model, root), 1.8, 0.6)
		end
	end)
	return true
end

-- The abandoned house -------------------------------------------------------------------------------

local HOUSE_MIX = { "HouseCreep", "HouseCreep", "HouseGrinner", "HouseCreep", "HouseHall", "HouseCreep" }
local CELL_CLEAR = 12 -- (none of the cellar's this close to the cell door)
local CELLAR_FLOOR = 6 -- (a spot this close in height to the cell is on the cellar floor)
local CELLAR_REACH = 45
local CELLAR_STOCK = { 2, 3 }

-- The floor under a spot in there (a short ray: a ray from high up would land on its roof).
local function floorUnder(p: Vector3): Vector3
	refreshRays()
	local hit = workspace:Raycast(p + V3(0, 3, 0), V3(0, -12, 0), rayParams)
	return if hit then hit.Position else p
end

-- Is `pos` in the house: its `inside` boxes, or without them its leash's inner part.
local function inHouse(house: any, pos: Vector3, h: Housed?): boolean
	if houseAt(pos, true) == house then
		return true
	end
	local boxes = house.inside
	if type(boxes) == "table" and #boxes > 0 then
		return false
	end
	if h then
		return flatDist(pos, h.center) < h.radius * 0.6 and math.abs(pos.Y - h.home.Y) < 30
	end
	return false
end

-- The cell (house.cell = { inside = { CFrame }, door = Model, key = BasePart }) ---------------------
-- Locked at the heist's start, the key on its hook just outside the bars. "Reach for the key"
-- (hold E 1.5 s, from inside the bars or out), then "Unlock" on the door: it swings open on its
-- hinge (its pivot). Someone taken is put in it, the door shut and the key hung back up. The
-- cellar's creatures wait until it's opened.

type Cell = {
	house: any,
	door: Model,
	key: Instance,
	inside: { CFrame },
	closed: CFrame,
	keyLook: { [BasePart]: { number } }, -- (Transparency, CanQuery) as hung
	collide: { [BasePart]: boolean },
	keyPrompt: ProximityPrompt?,
	doorPrompt: ProximityPrompt?,
	keyOff: boolean,
	open: boolean,
	swing: number,
}
local cell: Cell? = nil

local function partsOf(x: Instance): { BasePart }
	local list: { BasePart } = {}
	if x:IsA("BasePart") then
		table.insert(list, x)
	end
	for _, d in x:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function cellPrompt(parent: Instance, action: string, object: string, hold: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = "CareerCell"
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = 7
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p:SetAttribute("Night", "Career")
	p.Parent = parent
	return p
end

local function hangKey(c: Cell)
	c.keyOff = false
	for part, was in c.keyLook do
		if part.Parent then
			part.Transparency = was[1]
			part.CanQuery = was[2] == 1
		end
	end
	if c.keyPrompt then
		c.keyPrompt.Enabled = true
	end
	if c.doorPrompt then
		c.doorPrompt.Enabled = false
	end
end

local function shutDoor(c: Cell)
	c.swing += 1
	c.open = false
	if c.door.Parent then
		c.door:PivotTo(c.closed)
	end
	for part, was in c.collide do
		if part.Parent then
			part.CanCollide = was
		end
	end
	c.door:SetAttribute("Open", nil)
end

local function cellDoorAt(c: Cell): Vector3
	return c.closed.Position
end

local function wakeCellar(toward: Vector3?)
	for m, h in housed do
		if h.cellar and m.Parent then
			h.cellar = false
			if h.dormant then
				h.dormant = false
				if toward then
					task.delay(rand(0.6, 2), function()
						if m.Parent then
							Game.Minions.investigate(m, toward)
						end
					end)
				end
			end
		end
	end
end

local function openDoor(c: Cell)
	if c.open then
		return
	end
	c.open = true
	c.swing += 1
	local my = c.swing
	if c.doorPrompt then
		c.doorPrompt.Enabled = false
	end
	for part in c.collide do
		if part.Parent then
			part.CanCollide = false
		end
	end
	c.door:SetAttribute("Open", true)
	local at = cellDoorAt(c)
	sfx("Unlock", at, { Volume = 0.8 })
	task.delay(0.35, function()
		sfx("DoorCreak", at, { Volume = 0.9, PlaybackSpeed = 0.75 })
	end)
	task.spawn(function()
		local steps = 16
		for i = 1, steps do
			if c.swing ~= my or not c.door.Parent then
				return
			end
			local a = math.rad(-100) * (1 - (1 - i / steps) ^ 2)
			c.door:PivotTo(c.closed * CFrame.Angles(0, a, 0))
			task.wait(0.05)
		end
	end)
	wakeCellar(at)
end

local function setupCell(house: any): Cell?
	local spec = house.cell
	if type(spec) ~= "table" then
		return nil
	end
	local door, key = spec.door, spec.key
	local inside = spec.inside
	if
		typeof(door) ~= "Instance"
		or not door:IsA("Model")
		or typeof(key) ~= "Instance"
		or type(inside) ~= "table"
		or #inside == 0
	then
		return nil
	end
	local c: Cell = {
		house = house,
		door = door,
		key = key,
		inside = inside,
		closed = (function(): CFrame
			-- (Shut as built: kept on the door, so a heist that ended with it open can't move it.)
			local was = door:GetAttribute("CareerCellClosed")
			if typeof(was) == "CFrame" then
				return was
			end
			local cf = door:GetPivot()
			door:SetAttribute("CareerCellClosed", cf)
			return cf
		end)(),
		keyLook = {},
		collide = {},
		keyPrompt = nil,
		doorPrompt = nil,
		keyOff = false,
		open = false,
		swing = 0,
	}
	for _, p in partsOf(key) do
		c.keyLook[p] = { p.Transparency, if p.CanQuery then 1 else 0 }
	end
	for _, p in partsOf(door) do
		c.collide[p] = p.CanCollide
	end
	for _, old in door:GetDescendants() do
		if old:IsA("ProximityPrompt") and old.Name == "CareerCell" then
			old:Destroy()
		end
	end
	for _, old in key:GetDescendants() do
		if old:IsA("ProximityPrompt") and old.Name == "CareerCell" then
			old:Destroy()
		end
	end
	local keyPart = if key:IsA("BasePart") then key else partsOf(key)[1]
	local doorPart = door.PrimaryPart or partsOf(door)[1]
	if keyPart then
		local kp = cellPrompt(keyPart, "Reach for the key", "Key", 1.5)
		kp.Triggered:Connect(function(by: Player)
			if c.keyOff or not Game.Survivors.isAlive(by) then
				return
			end
			c.keyOff = true
			for part in c.keyLook do
				if part.Parent then
					part.Transparency = 1
					part.CanQuery = false
				end
			end
			kp.Enabled = false
			if c.doorPrompt then
				c.doorPrompt.Enabled = true
			end
			sfx("KeyJingle", keyPart.Position, { Volume = 0.7 })
		end)
		c.keyPrompt = kp
	end
	if doorPart then
		local dp = cellPrompt(doorPart, "Unlock", "Cell door", 0.6)
		dp.Enabled = false
		dp.Triggered:Connect(function(by: Player)
			if not c.keyOff or c.open or not Game.Survivors.isAlive(by) then
				return
			end
			openDoor(c)
		end)
		c.doorPrompt = dp
	end
	shutDoor(c)
	hangKey(c)
	return c
end

-- Someone taken: the cell shut and locked again (the key back on its hook), and a spot in it.
cellTake = function(p: Player): CFrame?
	local c = cell
	if not c or not c.door.Parent then
		return nil
	end
	shutDoor(c)
	hangKey(c)
	-- (Two of you taken share it: whichever spot nobody's standing on.)
	local pick = c.inside[1]
	for _, cf in c.inside do
		local free = true
		for _, q in Players:GetPlayers() do
			local r = q ~= p and rootOf(q)
			if r and flatDist(r.Position, cf.Position) < 2.5 then
				free = false
				break
			end
		end
		if free then
			pick = cf
			break
		end
	end
	return pick * CFrame.new(0, 3, 0)
end

-- In the cell, shut: nothing in the house notices them there.
local function inCell(pos: Vector3): boolean
	local c = cell
	if not c or c.open then
		return false
	end
	for _, cf in c.inside do
		if flatDist(cf.Position, pos) < 6 and math.abs(cf.Position.Y - pos.Y) < 6 then
			return true
		end
	end
	return false
end

-- Stock `house` (kind "Abandoned": monsterSpots, leash) for tonight: about 9–12 of them at its
-- spots, dormant; with a cell (house.cell), 2–3 of them on the cellar floor that wait for its door.
-- Creatures only: no cultists in there. Returns how many.
function Creatures.stockHouse(house: any): number
	stocked = nil
	cell = nil
	table.clear(boards)
	table.clear(boardOpen)
	local spots = house and house.monsterSpots
	if type(spots) ~= "table" or #spots == 0 then
		return 0
	end
	stocked = house
	local okCell, c = pcall(setupCell, house)
	cell = if okCell then c else nil
	if not okCell then
		warn("[Career/Creatures] cell:", c)
	end
	local leash = house.leash
	local center = if type(leash) == "table" and typeof(leash.center) == "Vector3" then leash.center else nil
	local radius = if type(leash) == "table" and tonumber(leash.radius) then tonumber(leash.radius) :: number else 45
	if not center then
		local sum = Vector3.zero
		for _, cf in spots do
			sum += (cf :: CFrame).Position
		end
		center = sum / #spots
	end
	local want = math.clamp(9 + (participants() - 1) + rng:NextInteger(0, 1), 9, 12)
	local list = table.clone(spots)
	for i = #list, 2, -1 do -- (shuffled: which spot gets what changes every night)
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	-- The cellar floor's spots (with a cell): 2–3 used, none by its door; the rest of that floor
	-- left empty (whoever's in the cell mustn't wake the house).
	local cellar, rest = {}, {}
	local door = if cell then cellDoorAt(cell) else nil
	for _, cf in list do
		local p = (cf :: CFrame).Position
		if door and math.abs(p.Y - door.Y) < CELLAR_FLOOR and flatDist(p, door) < CELLAR_REACH then
			if flatDist(p, door) >= CELL_CLEAR then
				table.insert(cellar, cf)
			end
		else
			table.insert(rest, cf)
		end
	end
	local plan: { { cf: CFrame, cellar: boolean } } = {}
	if door then
		for i = 1, math.min(#cellar, rng:NextInteger(CELLAR_STOCK[1], CELLAR_STOCK[2])) do
			table.insert(plan, { cf = cellar[i], cellar = true })
		end
	end
	for _, cf in rest do
		if #plan >= want then
			break
		end
		table.insert(plan, { cf = cf, cellar = false })
	end
	local n = 0
	for i, s in plan do
		local key = HOUSE_MIX[(i - 1) % #HOUSE_MIX + 1]
		local feet = floorUnder(s.cf.Position)
		local m = Creatures.spawnOne(key, feet, feet + s.cf.LookVector * 4, { house = true })
		if m then
			n += 1
			housed[m] = {
				house = house,
				home = feet,
				dormant = true,
				cellar = s.cellar,
				center = center :: Vector3,
				radius = radius,
			}
		end
	end
	for _, b in CollectionService:GetTagged("CareerBoards") do
		if b:GetAttribute("HouseId") == house.id then
			table.insert(boards, b)
		end
	end
	return n
end

local function isOpen(b: Instance): boolean
	if not b.Parent or not CollectionService:HasTag(b, "CareerBoards") then
		return true
	end
	for _, a in { "Pried", "Open", "Opened", "Broken", "Removed" } do
		if b:GetAttribute(a) then
			return true
		end
	end
	if b:IsA("BasePart") then
		return not b.CanCollide
	end
	for _, p in b:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide then
			return false
		end
	end
	return true
end

local function boardAt(b: Instance): Vector3?
	if b:IsA("BasePart") then
		return b.Position
	elseif b:IsA("Model") then
		local ok, cf = pcall(function()
			return b:GetPivot()
		end)
		return if ok then cf.Position else nil
	end
	return nil
end

-- Wake every one still dormant in the house (debug), the cellar's too.
function Creatures.wakeHouse(toward: Vector3?): number
	local n = 0
	for m, h in housed do
		if h.dormant and m.Parent then
			h.cellar = false
			wakeOne(m, toward)
			n += 1
		end
	end
	return n
end

-- Open the cell (debug), as its key and door would.
function Creatures.openCell(): boolean
	local c = cell
	if not c then
		return false
	end
	c.keyOff = true
	openDoor(c)
	return true
end

-- Twice a second (Monsters): someone inside wakes the ones near them; boards coming off wake the
-- ones near the gap.
function Creatures.houseTick()
	local house = stocked
	if not house then
		return
	end
	for _, b in boards do
		if not boardOpen[b] and isOpen(b) then
			boardOpen[b] = true
			local at = boardAt(b)
			if at then
				for m, h in housed do
					local r = m.PrimaryPart
					if h.dormant and r and (r.Position - at).Magnitude < 30 then
						wakeOne(m, at)
					end
				end
			end
		end
	end
	local inside: { BasePart } = {}
	local any: Housed? = nil
	for _, h in housed do
		any = h
		break
	end
	for _, p in survivors() do
		local r = rootOf(p)
		if r and inHouse(house, r.Position, any) and not inCell(r.Position) then
			table.insert(inside, r)
		end
	end
	if #inside == 0 then
		return
	end
	refreshRays()
	for m, h in housed do
		local mr = m.PrimaryPart
		if h.dormant and mr then
			for _, r in inside do
				local d = (r.Position - mr.Position).Magnitude
				if d < 16 or (d < 42 and clearLine(mr.Position + V3(0, 2, 0), r.Position)) then
					wakeOne(m, r.Position)
					break
				end
			end
		end
	end
end

-- A loud noise in the house (a gunshot, a blast, an axe): the ones near it wake.
function Creatures.houseNoise(pos: Vector3, radius: number)
	if not stocked then
		return
	end
	for m, h in housed do
		local r = m.PrimaryPart
		if h.dormant and r and (r.Position - pos).Magnitude < math.min(radius * 0.5, 60) then
			wakeOne(m, pos)
		end
	end
end

function Creatures.houseReport(): string
	if not stocked then
		return "no abandoned house tonight"
	end
	local up, dormant, cellarN, dead = 0, 0, 0, 0
	for m, h in housed do
		if m.Parent then
			if m:GetAttribute("MinionState") == "Dead" then
				dead += 1
			else
				up += 1
				if h.dormant then
					dormant += 1
				end
				if h.cellar then
					cellarN += 1
				end
			end
		end
	end
	local open = 0
	for _, b in boards do
		if boardOpen[b] then
			open += 1
		end
	end
	local c = cell
	return string.format(
		"house %s: %d up (%d dormant, %d by the cell), %d dead · boards %d/%d off · cell %s",
		tostring(stocked.id),
		up,
		dormant,
		cellarN,
		dead,
		open,
		#boards,
		if not c then "none" elseif c.open then "open" elseif c.keyOff then "key off its hook" else "locked"
	)
end

-- The cultists' groups ------------------------------------------------------------------------------

-- `n` groups of 3–5 (2–3 from the heist's start: Monsters), out of everyone's sight: the first on a
-- sidewalk, the next at the dark edge, and so on. Returns how many came.
function Creatures.cultists(n: number, near: Vector3?): number
	local total = 0
	local nodes = (map and map.Road and map.Road.nodes) or {}
	local adj = adjacency()
	for gi = 1, n do
		local street = gi % 2 == 1 and #nodes > 1 and near == nil
		local at: Vector3? = if gi == 1 then near else nil
		local from, to, side = nil, nil, if rng:NextNumber() < 0.5 then 1 else -1
		if street then
			for _ = 1, 20 do
				local a = rng:NextInteger(1, #nodes)
				local nexts = adj[a]
				if nexts and #nexts > 0 then
					local b = nexts[rng:NextInteger(1, #nexts)]
					local p = sidewalk(b, a, side)
					if p and not refuge(p) and not lampNear(p, 14) and hidden(p, 100) then
						at, from, to = p, b, a
						break
					end
				end
			end
		end
		if not at then
			street = false
			for _ = 1, 8 do -- (never in the abandoned house or its yard: that's its creatures')
				local p = Creatures.wildSpot(nil, 0, math.huge, 100)
				if p and not oldHouseGrounds(p, 10) then
					at = p
					break
				end
			end
		end
		if at and not from then
			street = false
		end
		if at then
			local group = Creatures.group("Cultist", at, rng:NextInteger(3, 5), 3.5, nil, { cult = true })
			if #group > 0 then
				local info = tracked[group[1]]
				local id = info and info.group or 0
				local g: Cult = {
					id = id,
					members = group,
					mode = "wander",
					route = if street then "street" else "edge",
					from = from,
					to = to,
					side = side,
					goal = nil,
					movedAt = os.clock(),
					lastPos = nil,
					watchedAt = 0,
					stareAt = nil,
					target = nil,
					startPos = nil,
					seenAt = 0,
					updated = 0,
				}
				nextGoal(g, at)
				cults[id] = g
				for _, m in group do
					cultOf[m] = g
				end
				total += #group
			end
		end
	end
	return total
end

function Creatures.cultReport(): string
	local parts = {}
	for _, g in cults do
		local up = 0
		for _, m in g.members do
			if alive(m) then
				up += 1
			end
		end
		table.insert(
			parts,
			string.format(
				"%d %s%s",
				up,
				g.mode,
				if g.target then " (" .. g.target.Name .. ")" elseif g.route == "street" then " (street)" else ""
			)
		)
	end
	return if #parts > 0 then "cultists: " .. table.concat(parts, ", ") else "cultists: none"
end

-- Taken by them now (debug: the fade, the cell).
function Creatures.take(player: Player)
	take(player, nil)
end

-- Provoke the group nearest `player` at them (debug).
function Creatures.provokeNearest(player: Player): boolean
	local r = rootOf(player)
	if not r then
		return false
	end
	local best, bestD = nil, math.huge
	for _, g in cults do
		local c = cultCentre(g)
		if c and (c - r.Position).Magnitude < bestD then
			best, bestD = g, (c - r.Position).Magnitude
		end
	end
	local lead = best and cultLeader(best)
	if lead then
		provoke(lead, player)
		return true
	end
	return false
end

-- Bookkeeping ----------------------------------------------------------------------------------------

function Creatures.tracked(): { [Model]: Info }
	return tracked
end

-- How many tracked ones are alive (not dead, and in the world), by `filter(info, model)`.
function Creatures.alive(filter: ((Info, Model) -> boolean)?): number
	local n = 0
	for m, info in tracked do
		if m.Parent and m:GetAttribute("MinionState") ~= "Dead" and (not filter or filter(info, m)) then
			n += 1
		end
	end
	return n
end

-- A new heist (and its end): forget last night's.
function Creatures.newNight()
	table.clear(tracked)
	table.clear(groups)
	table.clear(brains)
	table.clear(called)
	table.clear(housed)
	table.clear(repelHinted)
	table.clear(boards)
	table.clear(boardOpen)
	table.clear(cults)
	table.clear(cultOf)
	table.clear(taking)
	stocked = nil
	if cell then
		pcall(shutDoor, cell) -- (shut and locked again for the next heist)
		pcall(hangKey, cell)
	end
	cell = nil
	roadAdj = nil
	calledOnce = false
end

return Creatures
