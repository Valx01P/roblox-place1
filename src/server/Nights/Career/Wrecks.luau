-- ModuleScript → Server.Nights.Career.Wrecks
-- Cars going up (docs/CAREER.md, "Wrecks"). Every Career car wears (FreeCar.setDamage "Career":
-- HP), and a crash into something solid at 40 mph or more blows it (FreeCar's explodeSpeed:
-- the HUD's mph over Vehicles.SpeedScale). FreeCar throws whoever was in it clear, flung
-- and badly hurt (dead only if they were hurt already), and rolls the shell on real physics; this
-- part is the rest:
--   • the blast: Grenades.explode × BLAST (people dead close and flat further out, creatures and
--     the teacher hurt, glass blown out, safes close by blown, the police alerted);
--   • burning fuel all round it, spreading out over the first half minute and all of it out
--     about a minute after the crash (Flame patches: they set creatures alight and hurt anyone
--     else who walks in; never the crew);
--   • the shell burning for a minute, then a black husk, there for the rest of the night;
--   • the riders alight as they're thrown (the dead burn on, charred after a few seconds);
--   • whatever was in the trunk thrown out round it (Storage.spillCar, when it's there). Not the
--     crew's own car's on a job (2026-12-16, Shared.CareerHaul's CAR_COMES_BACK): that trunk is
--     kept shut and moved into the new car Career/Layby stands by the truck (Layby.carLost).
-- Players' weapons blow it too (FreeCar.weaponHit: past its hp, or at once on a dead engine; only
-- crashes ever just kill the engine). From here: a grenade's blast (or another car going up)
-- close by (Grenades.onExplode: inside BlastNear it goes up, out to BlastFar it's hurt; a beat after
-- the blast, Wreck.ChainDelay, so cars side by side go up one after another), and fire:
-- Flame patches on it or under it (napalm landing on it, a molotov, a fire
-- bolt, another wreck's burning fuel) burn it down (Wreck.Fire a second), and after HEAT_LIMIT
-- seconds of it it goes up whatever's left (whoever lit the newest fire is who did it).
-- Bullets and the bat call FreeCar.weaponHit from Gun / Items.
-- Out of HP (no blast) the engine's just dead: FreeCar's wreck, nothing here.
-- None of it asks the phase: base camp's parked cars are Career cars too (Career/BaseCars), and
-- go up by day, in the yard, exactly as these do.
-- Old cars (2026-12-13, the lead: "the rusty abandoned cars that you cant ride, you should still be
-- able to blow them up with enough shots"): the Creator Store's OldCar, Neighborhood's about the
-- town and base camp's by the container, tagged OLD_TAG. Scenery, not FreeCars, and they stay
-- that: no seats, no doors, no trunk, nothing for the chop. Each takes what a car takes all the
-- same, OLD_HP of it to a working car's HP: players' weapons through server/Gun's carTarget (the
-- tag makes it a "Car" to a round, the bat, the axe, a bolt, a glob, the stream, a fireball), a
-- blast and fire by the rules above. What it has left is in the attr CarHP (client/CarHealth's
-- bar over it), and out of it, it goes up as a car does, where it stands (it's anchored: never
-- thrown): the blast, the fuel, the shell burning down to a black husk (attr Blown), there for
-- the rest of the night. clear() and reset() (7 AM, a session's end and start, before a town's
-- torn down) swap each husk for the copy taken as it went up and mend the ones only hurt: base
-- camp's is whole when the crew's back, and a town's go with the town. What's kept on one is a
-- few numbers, dropped at clear(), and none of them is looked at while nothing burns.
-- Only a player's attack (2026-12-17, Shared.Vehicles' ONLY_ATTACKS, Vehicles.Wreck.OnlyAttacks;
-- the owner: "it should only take damage if a player purposely hits it"). With it on, of what's
-- above a car, a working one or an old one, takes only:
--   • a blast aimed at it (aimedAt): something a player threw or fired (Grenades' info.weapon:
--     not a car, a pump or a helicopter going up) that went off within Wreck.AimedGap studs of
--     the car's body, or a thrown grenade's that had knocked against the car on its way
--     (info.struck). So no car goes up of the one beside it, and no chain.
--   • fire on it or under it while it's alight by a player's fire weapon on it (FreeCar's
--     Car.lit, an old car's `lit`: the stream, a glob, a fire bolt, a molotov, through server/
--     Gun.carHit's `what`), until the fire there is out. A bottle says so itself where it
--     breaks (Wrecks.fireOn). A wreck's burning fuel, or fire that spread, is nothing to a car.
--   • nothing of a car driven into an old one (Wrecks.hurtOld).
-- What's refused is told to the car (Car.spared, an old car's own log): `career carlog`.
-- And no car's blast kills a player (Vehicles.Wreck.NoKill: Grenades.explode's opts.car).
--
--   Wrecks.oldCar(inst) -> its model?, what it has left (1 whole .. 0 a husk) · Wrecks.hurtOld(inst,
--   amount, by?) -> was one (hp off it that's no player's weapon: a car driven into it)
--   Wrecks.carBy(pos, reach) -> the model of the car (any FreeCar, an old one) whose body is
--   within `reach` of `pos`, the nearest · Wrecks.fireOn(at, by, what): a player's fire burst
--   at `at` (a molotov): on each car it burst on, Wreck.Molotov and it's alight
--   Wrecks.init(Game, out, ctx) · reset() · clear() · Wrecks.debug(d): `career wreck old [boom | hp <n> | info]`,
--   `career carlog [all | rule [attacks|nokill|brawl on|off]]` (a car's health, what it last took
--   and what it was spared: who, what, how much; the three switches, and in Studio their state
--   for this session),
--   `career wreck [sit | boom | hp <n> | hit <n> | fire | ram <studs/s> | info]` (hp: wear, as a
--   crash; hit: your weapon),
--   `career wreck bail [studs/s]` (you jump out of it, pushed to that speed first: it rolls on alone),
--   `career wreck seats` (where its seats are: the first-person view's from the driver's)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local Net = require(ReplicatedStorage.Shared.Net)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)

local Wrecks = {}

local WR = Vehicles.Wreck
local GROUP = "Career" -- (Session's FreeCar group)
local HP = 100
local EXPLODE_MPH = 40
local BLAST = 2.2 -- × a grenade's radii
local FIRE_TIME = 60 -- the burning fuel, and the shell
local BODY_FIRE = 25
local BODY_CHAR = 6
local RIDER_FIRE = 4 -- (a rider who lived: alight that long as they're thrown)
local HEAT_REACH = 8 -- studs from the car's middle: fire this close is on it / under it
local HEAT_LIMIT = 10 -- seconds in the fire (more patches, faster), then it goes up
local HEAT_COOL = 0.5 -- of a second lost per second out of it
local TICK = 0.5
local OLD_TAG = "CareerOldCar" -- (Neighborhood's oldCar, Base's cars: the rusty ones nobody drives)
local OLD_HP = 60 -- (a working car's is HP: 8 of the pistol's rounds, 15 of the AK's, 5 blows of the bat)
-- (Vehicles.Wreck.OnlyAttacks: the log's words for what a car was spared.)
local NOT_AIMED = "a blast that wasn't aimed at it"
local GROUND_FIRE = "fire on the ground under it"

local ctx: any = nil
local hooked = false
local FreeCar: any = nil
local Flame: any = nil

local function sibling(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if m and m:IsA("ModuleScript") then
		local ok, r = pcall(require, m)
		if ok and type(r) == "table" then
			return r
		end
	end
	return nil
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

-- The ground under (x, z) near height y (nil over nothing).
local function groundAt(x: number, y: number, z: number, skip: { Instance }): Vector3?
	rayParams.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(Vector3.new(x, y + 8, z), Vector3.new(0, -24, 0), rayParams)
	return hit and hit.Position
end

local function skipList(car: Model): { Instance }
	local list: { Instance } = { car }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, name in { "Minions", "Flames" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	return list
end

-- Burning fuel round `at`: a ring close in at once, then further out over the next half minute,
-- every patch out about FIRE_TIME after the crash.
local function spreadFire(at: Vector3, car: Model, by: Player?)
	if not Flame or typeof(Flame.patch) ~= "function" then
		return
	end
	local waves = {
		{ t = 0, n = 6, r0 = 0, r1 = 6 },
		{ t = 4, n = 6, r0 = 6, r1 = 11 },
		{ t = 12, n = 5, r0 = 10, r1 = 15 },
	}
	for _, w in waves do
		task.delay(w.t, function()
			if not car.Parent then
				return
			end
			local skip = skipList(car)
			for i = 1, w.n do
				local a = (i / w.n) * math.pi * 2 + math.random() * 0.8
				local r = w.r0 + math.random() * (w.r1 - w.r0)
				local spot = groundAt(at.X + math.cos(a) * r, at.Y, at.Z + math.sin(a) * r, skip)
				if spot then
					local life = math.max(8, FIRE_TIME - w.t + math.random() * 6 - 3)
					pcall(Flame.patch, spot, by, { life = life })
				end
			end
		end)
	end
end

-- Who set the fire a car went up in (the blast is theirs, as the driver's is in a crash).
local lighter: { [Model]: Player } = setmetatable({}, { __mode = "k" }) :: any

local function onExplode(car: any, at: Vector3, _speed: number, riders: { Player }, driver: Player?, attacker: Player?)
	if car.group ~= GROUP then
		return
	end
	local model: Model = car.Model
	local by = attacker or driver or lighter[model]
	local Grenades = sibling("Grenades")
	if Grenades and typeof(Grenades.explode) == "function" then
		-- (the car threw them already; `car`: no player dies of it, Vehicles.Wreck.NoKill)
		pcall(Grenades.explode, at, by, { scale = BLAST, spare = riders, car = true })
	end
	spreadFire(at, model, by)
	if Flame and typeof(Flame.burn) == "function" then
		local hull = model:FindFirstChild("WreckHull")
		pcall(Flame.burn, model, FIRE_TIME, {
			parts = if hull then { hull } else nil,
			count = 1,
			rate = 80,
			size = 5.5,
			range = 44,
			smoke = true,
			charAfter = 2.5,
		})
		for _, p in riders do
			task.delay(0.15, function()
				local c = p.Character
				local h = c and c:FindFirstChildOfClass("Humanoid")
				if not c or not c.Parent or not h then
					return
				end
				if h.Health <= 0 then
					pcall(Flame.burn, c, BODY_FIRE, { count = 6, rate = 14, size = 2, charAfter = BODY_CHAR })
				else
					-- (Alive: alight a moment as they're thrown, never hurt by it.)
					pcall(Flame.burn, c, RIDER_FIRE, { count = 4, rate = 10, size = 1.6 })
				end
			end)
		end
	end
	-- (2026-12-16, Shared.CareerHaul's CAR_COMES_BACK: the crew's own car keeps its trunk shut on
	-- what's in it, and Career/Layby stands a new one by the truck with all of it. True: it has.)
	local Layby = sibling("Layby")
	local kept = false
	if Layby and typeof(Layby.carLost) == "function" then
		local ok, res = pcall(Layby.carLost, car, at)
		kept = ok and res == true
	end
	local Storage = sibling("Storage")
	if not kept and Storage and typeof(Storage.spillCar) == "function" then
		pcall(Storage.spillCar, model, at)
	end
	Net.Event:FireAllClients("Sfx", "CareerCarDoor", at, { Volume = 1, PlaybackSpeed = 0.5 }) -- (the doors blown off)
end

-- Old cars -------------------------------------------------------------------------------------------

-- What each has left, how long it's been in the fire, where its middle is (it never moves). `soak`:
-- put back in fuel that's still burning, which is nothing to it until it's out.
-- `box`, `size`: its body (aimedAt's gap); `lit`: whose fire weapon left it alight (OnlyAttacks);
-- `log`: what it last took and was spared, as a FreeCar's (noteOld).
type Old = {
	hp: number,
	heat: number,
	at: Vector3,
	soak: boolean?,
	box: CFrame,
	size: Vector3,
	lit: any,
	log: { any },
}
local olds: { [Model]: Old } = {}
local spares: { [Model]: Model } = {} -- a husk's copy, as it was (restoreOld)
local oldHooked = false
local oldHot = false -- one of them's in the fire, or cooling off

-- The old car `inst` is, or is part of, if it's out there.
local function oldOf(inst: Instance?): Model?
	local node = inst
	while node do
		if node:IsA("Model") and CollectionService:HasTag(node, OLD_TAG) then
			return if node:IsDescendantOf(workspace) then node else nil
		end
		node = node.Parent
	end
	return nil
end

-- Every one out there (a handful a town, and base camp's).
local function oldCars(): { Model }
	local list: { Model } = {}
	for _, m in CollectionService:GetTagged(OLD_TAG) do
		if m:IsA("Model") and m:IsDescendantOf(workspace) then
			table.insert(list, m)
		end
	end
	return list
end

local function isHusk(model: Model): boolean
	return model:GetAttribute("Blown") == true
end

local function oldRec(model: Model): Old
	local o = olds[model]
	if not o then
		local box, size = model:GetBoundingBox()
		o = { hp = OLD_HP, heat = 0, at = box.Position, box = box, size = size, lit = nil, log = {} }
		olds[model] = o
	end
	return o
end

-- How far `pos` is from a box's body (0: in it).
local function gapOf(box: CFrame, size: Vector3, pos: Vector3): number
	local l = box:PointToObjectSpace(pos)
	local half = size / 2
	local near = Vector3.new(
		math.clamp(l.X, -half.X, half.X),
		math.clamp(l.Y, -half.Y, half.Y),
		math.clamp(l.Z, -half.Z, half.Z)
	)
	return (l - near).Magnitude
end

-- Vehicles.Wreck.OnlyAttacks: is a blast aimed at the car `model`, `gap` studs from its body?
-- Something a player threw or fired (Grenades' info.weapon) that went off within Wreck.AimedGap of
-- it, or that knocked against it on its way (info.struck).
local function aimedAt(info: { [string]: any }?, model: Model, gap: number): boolean
	return info ~= nil and info.weapon == true and (gap <= WR.AimedGap or info.struck == model)
end

-- What an old car took, or was spared (FreeCar's note, for one that's no FreeCar): the last 12,
-- the same thing again within 5 s counted on its line.
local function noteOld(o: Old, took: boolean, what: string, amount: number, by: Player?)
	local now = os.clock()
	local last = o.log[#o.log]
	if last and last.took == took and last.what == what and last.by == by and now - last.t < 5 then
		last.t, last.left = now, o.hp
		last.amount += amount
		last.times += 1
		return
	end
	table.insert(o.log, { t = now, took = took, what = what, amount = amount, by = by, left = o.hp, times = 1 })
	if #o.log > 12 then
		table.remove(o.log, 1)
	end
end

-- It goes up where it stands, `by`'s doing: a car's blast, its fuel, the shell burning down to a
-- black husk (onExplode's, less what FreeCar does to its own: it's anchored, and isn't thrown).
local function blowOld(model: Model, by: Player?)
	if isHusk(model) or not model.Parent then
		return
	end
	local o = oldRec(model)
	o.hp, o.heat = 0, 0
	model:SetAttribute("CarHP", nil) -- (whole, for the copy)
	-- (As it was, for restoreOld.)
	local okC, copy = pcall(model.Clone, model)
	if okC and typeof(copy) == "Instance" then
		spares[model] = copy
	end
	model:SetAttribute("Blown", true)
	model:SetAttribute("CarHP", 0) -- (the bar empties, then goes: client/CarHealth)
	-- (Its own body is no wall to its blast: Grenades' rays skip what doesn't collide. Pumps'.)
	local solid: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then
			d.CanCollide = false
			table.insert(solid, d)
		end
	end
	local Grenades = sibling("Grenades")
	if Grenades and typeof(Grenades.explode) == "function" then
		pcall(Grenades.explode, o.at, by, { scale = BLAST, car = true }) -- (`car`: Vehicles.Wreck.NoKill)
	end
	for _, d in solid do
		d.CanCollide = true
	end
	spreadFire(o.at, model, by)
	if Flame and typeof(Flame.burn) == "function" then
		pcall(Flame.burn, model, FIRE_TIME, {
			count = 2,
			rate = 60,
			size = 5,
			range = 44,
			smoke = true,
			charAfter = 2.5,
		})
	end
	Net.Event:FireAllClients("Sfx", "CareerCarDoor", o.at, { Volume = 1, PlaybackSpeed = 0.5 })
end

-- `amount` hp off an old car, `by`'s doing (server/Gun's carTarget: a round, the bat, the axe, a
-- bolt, a glob, the stream, a fireball; a blast and fire below): out of hp, it goes up.
-- `what`: which weapon (Gun.carHit's; one of Wreck.Lights leaves it alight: oldHeat).
local function hurtOld(model: Model, amount: number, by: Player?, what: string?)
	if isHusk(model) or not model.Parent or amount <= 0 then
		return
	end
	local o = oldRec(model)
	local word = if typeof(what) == "string" and what ~= "" then what else "a weapon"
	if WR.Lights[word] then
		o.lit = by or true
	end
	if o.hp - amount <= 0 then
		local had = o.hp
		blowOld(model, by)
		noteOld(o, true, word .. " (it went up)", math.min(amount, had), by)
		return
	end
	o.hp -= amount
	noteOld(o, true, word, amount, by)
	model:SetAttribute("CarHP", math.max(0.01, math.floor(o.hp / OLD_HP * 100 + 0.5) / 100))
end

-- A blast at `pos` (a grenade, a car going up, another of these): what it does to a car.
local function oldBlast(pos: Vector3, by: Player?, info: { [string]: any }?)
	for _, m in oldCars() do
		if isHusk(m) then
			continue
		end
		local o = oldRec(m)
		local d = (o.at - pos).Magnitude
		local amount = if d <= WR.BlastNear
			then math.huge
			elseif d <= WR.BlastFar then WR.BlastHp * (1 - (d - WR.BlastNear) / (WR.BlastFar - WR.BlastNear))
			else 0
		-- (Vehicles.Wreck.OnlyAttacks: only a blast aimed at it. The header.)
		if amount > 0 and WR.OnlyAttacks and not aimedAt(info, m, gapOf(o.box, o.size, pos)) then
			noteOld(o, false, NOT_AIMED, math.min(amount, o.hp), by)
			continue
		end
		-- (A beat after the blast, as init's has a FreeCar: a chain, one after another. hurtOld
		-- won't have a husk twice.)
		if amount > 0 then
			local wait = WR.ChainDelay
			task.delay(wait[1] + math.random() * (wait[2] - wait[1]), hurtOld, m, amount, by, "a blast")
		end
	end
end

-- Every TICK: the ones in the fire, as init's loop has a FreeCar. Nothing burning anywhere and none
-- of them still hot: nothing's looked at.
local function oldHeat()
	if not Flame or typeof(Flame.heatAt) ~= "function" or typeof(Flame.count) ~= "function" then
		return
	end
	if (Flame.count()) <= 0 and not oldHot then
		return
	end
	oldHot = false
	for _, m in oldCars() do
		if isHusk(m) then
			continue
		end
		local o = oldRec(m)
		local okH, n, by = pcall(Flame.heatAt, o.at, HEAT_REACH)
		if okH and n > 0 then
			oldHot = true -- (looked at again once it's all out: its heat cools, its soak's over)
			if o.soak then
				continue
			end
			-- (Vehicles.Wreck.OnlyAttacks: only while a player's fire weapon has it alight.)
			if WR.OnlyAttacks and not o.lit then
				noteOld(o, false, GROUND_FIRE, WR.Fire * TICK, by)
				continue
			end
			o.heat += TICK * math.min(3, n)
			if WR.OnlyAttacks and typeof(o.lit) == "Instance" then
				lighter[m] = o.lit -- (whoever set it alight, not whoever's fire is newest near it)
			elseif by then
				lighter[m] = by
			end
			if o.heat >= HEAT_LIMIT then
				noteOld(o, true, "fire on it (it went up)", o.hp, lighter[m])
				blowOld(m, lighter[m])
			else
				hurtOld(m, WR.Fire * TICK, lighter[m], "fire on it")
			end
		else
			o.soak = nil
			o.lit = nil -- (the fire on it is out)
			if o.heat > 0 then
				o.heat = math.max(0, o.heat - HEAT_COOL * TICK)
				oldHot = oldHot or o.heat > 0
			end
		end
	end
end

-- Every husk whole again, and the ones only hurt mended: each husk swapped for the copy taken as
-- it went up (its town gone meanwhile: the copy goes too).
local function restoreOld()
	oldHot = false
	for model, o in olds do
		local stands = model.Parent ~= nil and not isHusk(model)
		if stands then
			model:SetAttribute("CarHP", nil)
		end
		if stands and o.soak then
			-- (Put back a moment ago, by the call before this one, and its fuel's still burning.)
			o.hp, o.heat = OLD_HP, 0
			oldHot = true
		else
			olds[model] = nil
		end
	end
	for model, copy in spares do
		if not model.Parent then
			copy:Destroy()
			continue
		end
		copy.Parent = model.Parent
		model:Destroy()
		-- (Back in its own fuel, if that's still burning: it'd cook in it, with nobody near.)
		if Flame and typeof(Flame.heatAt) == "function" then
			local okH, n = pcall(Flame.heatAt, oldRec(copy).at, HEAT_REACH)
			if okH and typeof(n) == "number" and n > 0 then
				oldRec(copy).soak = true
				oldHot = true -- (oldHeat looks once more when it's out, and the soak's over)
			end
		end
	end
	table.clear(spares)
end

-- Players' weapons (the tag makes one a "Car" to server/Gun), blasts, fire. Its own of each: none
-- of it needs FreeCar.
local function initOld()
	if oldHooked then
		return
	end
	oldHooked = true
	if not Flame then
		local okF, fl = pcall(require, ServerScriptService.Server.Flame)
		Flame = if okF then fl else nil
	end
	local okG, gun = pcall(require, ServerScriptService.Server.Gun)
	if okG and typeof(gun) == "table" and typeof(gun.carTarget) == "function" then
		gun.carTarget(OLD_TAG, hurtOld)
	else
		warn("[Wrecks] no Gun.carTarget: the old cars can't be shot")
	end
	local Grenades = sibling("Grenades")
	if Grenades and typeof(Grenades.onExplode) == "function" then
		Grenades.onExplode(oldBlast)
	end
	task.spawn(function()
		while true do
			task.wait(TICK)
			local ok, err = pcall(oldHeat)
			if not ok then
				warn("[Wrecks] the old cars' heat:", err)
			end
		end
	end)
end

-- The old car `inst` is (or is part of), if any, and how much it has left: 1 whole, 0 a husk.
function Wrecks.oldCar(inst: Instance?): (Model?, number?)
	local m = oldOf(inst)
	if not m then
		return nil, nil
	end
	local o = olds[m]
	return m, if isHusk(m) then 0 elseif o then o.hp / OLD_HP else 1
end

-- `amount` hp (of OLD_HP) off the old car `inst` is (or is part of), `by`'s doing: out of hp, it
-- goes up. For what's no player's weapon (those come by Gun.carHit): a car driven into it. True if
-- it was one of them, husk or not.
function Wrecks.hurtOld(inst: Instance?, amount: number, by: Player?): boolean
	local m = oldOf(inst)
	if not m then
		return false
	end
	-- (Vehicles.Wreck.OnlyAttacks: a car driven into it is no attack on it. Nothing off it.)
	if WR.OnlyAttacks then
		if not isHusk(m) and amount > 0 then
			noteOld(oldRec(m), false, "a car driven into it", amount, by)
		end
		return true
	end
	hurtOld(m, amount, by, "a car driven into it")
	return true
end

-- The car whose body is within `reach` studs of `pos`, the nearest: its model. Any FreeCar that
-- wears (a job's, base camp's, a town brawl's) or an old one, not a wreck or a husk. (Career/
-- Grenades: the car a thrown grenade knocked against.)
function Wrecks.carBy(pos: Vector3, reach: number): Model?
	local best: Model?, bestD = nil, reach
	if FreeCar then
		for _, car in FreeCar.all() do
			if car.hp() ~= nil and not car.isBurnt() and (car.position() - pos).Magnitude < reach + 30 then
				local d = car.gapTo(pos)
				if d <= bestD then
					best, bestD = car.Model, d
				end
			end
		end
	end
	for _, m in oldCars() do
		if not isHusk(m) then
			local o = oldRec(m)
			local d = gapOf(o.box, o.size, pos)
			if d <= bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

-- A player's fire burst at `at` (`what`: one of Vehicles.Wreck.Lights; Career/Arms' molotov, which
-- strikes nothing as a round does). With Vehicles.Wreck.OnlyAttacks: each car of this night's, a
-- working one or an old one, whose body is within Wreck.AimedGap of it takes Wreck.Molotov as a
-- weapon's hit and is alight, so the fire it leaves there burns the car. Off: nothing (fire on
-- the ground burns any car as it is). Returns how many it was on.
function Wrecks.fireOn(at: Vector3, by: Player?, what: string): number
	if not WR.OnlyAttacks then
		return 0
	end
	local n = 0
	if FreeCar then
		for _, car in FreeCar.all(GROUP) do
			if not car.isBurnt() and (car.position() - at).Magnitude < 40 and car.gapTo(at) <= WR.AimedGap then
				n += 1
				car.damage(WR.Molotov, true, by, what)
			end
		end
	end
	for _, m in oldCars() do
		if not isHusk(m) then
			local o = oldRec(m)
			if gapOf(o.box, o.size, at) <= WR.AimedGap then
				n += 1
				hurtOld(m, WR.Molotov, by, what)
			end
		end
	end
	return n
end

-- A session's start.
function Wrecks.reset(_difficulty: any?)
	restoreOld()
end

-- 7 AM and a session's end (twice is fine), and before a town's torn down for the next: no copy
-- outlives its town.
function Wrecks.clear()
	restoreOld()
end

function Wrecks.init(_game: any, _out: any?, ctx_: any?)
	ctx = ctx_
	initOld()
	if hooked then
		return
	end
	local ok, fc = pcall(require, ServerScriptService.Server.Vehicles.FreeCar)
	if not ok then
		warn("[Wrecks] no FreeCar:", fc)
		return
	end
	FreeCar = fc
	local okF, fl = pcall(require, ServerScriptService.Server.Flame)
	Flame = if okF then fl else nil
	hooked = true
	FreeCar.setDamage(GROUP, { hp = HP, explodeSpeed = EXPLODE_MPH / Vehicles.SpeedScale })
	FreeCar.onExplode(onExplode)
	-- Blasts: a grenade, or another car going up (its blast is a Grenades.explode too).
	local Grenades = sibling("Grenades")
	if Grenades and typeof(Grenades.onExplode) == "function" then
		Grenades.onExplode(function(pos: Vector3, by: Player?, info: { [string]: any }?)
			for _, car in FreeCar.all(GROUP) do
				if car.isBurnt() then
					continue
				end
				local d = (car.position() + Vector3.new(0, 2, 0) - pos).Magnitude
				local amount = if d <= WR.BlastNear
					then math.huge
					elseif d <= WR.BlastFar then WR.BlastHp * (1 - (d - WR.BlastNear) / (WR.BlastFar - WR.BlastNear))
					else 0
				-- (Vehicles.Wreck.OnlyAttacks: only a blast aimed at it. The header.)
				if amount > 0 and WR.OnlyAttacks and not aimedAt(info, car.Model, car.gapTo(pos)) then
					car.spared(NOT_AIMED, math.min(amount, (car.hp() or 0) * HP), by)
					continue
				end
				-- A beat after the blast, each car its own (Wreck.ChainDelay): a row of them goes up
				-- one after another, a chain to see and hear, and never a whole car park inside one
				-- frame's call. (One that's gone up meanwhile isn't asked twice: FreeCar's burnt.)
				if amount > 0 then
					local wait = WR.ChainDelay
					task.delay(wait[1] + math.random() * (wait[2] - wait[1]), function()
						if car.Model.Parent and not car.isBurnt() then
							car.damage(amount, true, by, "a blast")
						end
					end)
				end
			end
		end)
	end
	-- Cars in the fire.
	local heat: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
	task.spawn(function()
		while true do
			task.wait(TICK)
			if not Flame or typeof(Flame.heatAt) ~= "function" then
				continue
			end
			for _, car in FreeCar.all(GROUP) do
				local m = car.Model
				if car.isBurnt() or not m.Parent then
					heat[m] = nil
					continue
				end
				local okH, n, by = pcall(Flame.heatAt, car.position(), HEAT_REACH)
				if okH and n > 0 then
					-- (Vehicles.Wreck.OnlyAttacks: only while a player's fire weapon has it alight.
					-- A wreck's fuel under it, a fire that spread to it: nothing. The header.)
					local lit = car.lit()
					if WR.OnlyAttacks and not lit then
						car.spared(GROUND_FIRE, WR.Fire * TICK, by)
						continue
					end
					heat[m] = (heat[m] or 0) + TICK * math.min(3, n)
					if WR.OnlyAttacks and typeof(lit) == "Instance" then
						lighter[m] = lit -- (whoever set it alight, not whoever's fire is newest near it)
					elseif by then
						lighter[m] = by
					end
					car.damage(WR.Fire * TICK, true, lighter[m], "fire on it")
					if heat[m] >= HEAT_LIMIT and not car.isBurnt() then
						heat[m] = nil
						car.damage(math.huge, true, lighter[m], "fire on it")
					end
				else
					if okH and car.lit() then
						car.douse() -- (the fire on it is out)
					end
					if heat[m] then
						heat[m] = math.max(0, heat[m] - HEAT_COOL * TICK)
					end
				end
			end
		end
	end)
end

-- The car `player` sits in, else the nearest car within 40 studs, else the job's car.
local function carFor(player: Player): any
	local c = FreeCar and FreeCar.carOf(player)
	if c then
		return c
	end
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if r and FreeCar then
		local best, bestD = nil, 40
		for _, car in FreeCar.all() do
			local d = (car.position() - r.Position).Magnitude
			if d < bestD then
				best, bestD = car, d
			end
		end
		if best then
			return best
		end
	end
	return ctx and typeof(ctx.car) == "function" and ctx.car() or nil
end

-- Test cars (`career cars <Name|all> [lights]`): Creator Store templates parked in a row in front
-- of you, Career's (they wear and blow), lights on if asked. `career cars clear` takes them away.
local testCars: { any } = {}
local function spawnTestCars(player: Player, arg: string): string
	local store = game:GetService("ServerStorage"):FindFirstChild("CreatorStore")
	local lib = store and store:FindFirstChild("Cars")
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not lib or not r or not FreeCar then
		return "no CreatorStore.Cars / character"
	end
	local name, extra = string.match(arg, "^(%S*)%s*(%S*)")
	if name == "clear" then
		for _, c in testCars do
			pcall(c.destroy)
		end
		table.clear(testCars)
		return "cleared"
	end
	local list = {}
	for _, t in lib:GetChildren() do
		if t:IsA("Model") and (name == "all" or name == "" or string.lower(t.Name) == string.lower(name)) then
			table.insert(list, t)
		end
	end
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	local look = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z).Unit
	local right = look:Cross(Vector3.yAxis)
	local names = {}
	for i, t in list do
		local at = r.Position + look * 18 + right * ((i - (#list + 1) / 2) * 12)
		local ok, car = pcall(FreeCar.spawn, t, CFrame.lookAt(at, at - right), {
			group = GROUP,
			engineOn = false,
			lights = extra == "lights",
			respawnPoints = { CFrame.new(at) },
		})
		if ok and car then
			table.insert(testCars, car)
			table.insert(names, t.Name)
		else
			table.insert(names, t.Name .. "(failed: " .. tostring(car) .. ")")
		end
	end
	return "spawned " .. table.concat(names, ", ")
end

-- `career wreck old [boom | hp <n> | info]`: the nearest old car (to hurt: the nearest that's no
-- husk yet). boom: it goes up as if your weapon had done it · hp: that much off it (25) · info, or
-- nothing: how far, what it has left, how many are out there.
local function oldDebug(player: Player, line: string): string
	local what, n = string.match(string.lower(line), "^%s*(%S*)%s*(%S*)")
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then
		return "no character"
	end
	local acts = what == "boom" or what == "hp"
	local all = oldCars()
	local near: Model?, nearD = nil, math.huge
	for _, m in all do
		local dist = (oldRec(m).at - r.Position).Magnitude
		if dist < nearD and not (acts and isHusk(m)) then
			near, nearD = m, dist
		end
	end
	if not near then
		return if acts then "no old car left to hurt" else "no old cars out there"
	end
	if what == "boom" then
		hurtOld(near, math.huge, player)
	elseif what == "hp" then
		hurtOld(near, tonumber(n) or 25, player)
	end
	local husks = 0
	for _, m in all do
		if isHusk(m) then
			husks += 1
		end
	end
	return string.format(
		"%snearest old car %.0f studs off: %s · %d out there, %d of them husks",
		if acts then what .. " · " else "",
		nearD,
		if isHusk(near) then "a husk" else string.format("%.0f of %d hp", oldRec(near).hp, OLD_HP),
		#all,
		husks
	)
end

-- One line of a car's log (FreeCar's note, noteOld), `full` its hp whole: "took 24.0 hp ·
-- Pistol ×3 · by <who> · 2.1 s ago · 40 of 100 hp left", "spared 54.6 hp · a crash · <who> at the
-- wheel · 0.4 s ago".
local function logLine(e: any, full: number): string
	local name = if typeof(e.by) == "Instance" then e.by.Name else nil
	local who = if e.drove then (name or "nobody") .. " at the wheel" elseif name then "by " .. name else "nobody's"
	return string.format(
		"  %s %.1f hp · %s%s · %s · %.1f s ago%s",
		if e.took then "took" else "spared",
		e.amount,
		e.what,
		if e.times > 1 then " ×" .. e.times else "",
		who,
		os.clock() - e.t,
		if e.took and typeof(e.left) == "number" then string.format(" · %.0f of %.0f hp left", e.left, full) else ""
	)
end

-- A car's account, `rows` of its log at the most (newest first), added to `out`.
local function account(out: { string }, head: string, log: { any }, full: number, rows: number)
	table.insert(out, head)
	if #log == 0 then
		table.insert(out, "  nothing has touched it")
	end
	for i = #log, math.max(1, #log - rows + 1), -1 do
		table.insert(out, logLine(log[i], full))
	end
end

-- `career carlog`: the car you're sat in, else the nearest that wears within 80 studs, and the
-- nearest old car within 80: what each has left, and what it last took or was spared (who, what,
-- how much). `career carlog all`: every car that's taken or been spared anything, its last two
-- lines. `career carlog rule`: Shared.Vehicles' three switches as the server has them;
-- `rule attacks|nokill|brawl on|off`: one of them for this session, in Studio only (the file's
-- own value is what a server starts with).
local function carLog(player: Player, arg: string): string
	local words = string.split(string.lower(arg), " ")
	local out: { string } = {}
	local function rule(): string
		return string.format(
			"switches · OnlyAttacks %s · NoKill %s · NoKillBrawl %s · AimedGap %s studs",
			tostring(WR.OnlyAttacks),
			tostring(WR.NoKill),
			tostring(WR.NoKillBrawl),
			tostring(WR.AimedGap)
		)
	end
	if words[1] == "rule" then
		local key = ({ attacks = "OnlyAttacks", nokill = "NoKill", brawl = "NoKillBrawl" })[words[2] or ""]
		if key and (words[3] == "on" or words[3] == "off") then
			if not RunService:IsStudio() then
				return "carlog rule: Studio only"
			end
			(WR :: any)[key] = words[3] == "on"
		end
		return rule()
	end
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = if r then r.Position else Vector3.zero
	local function head(car: any, d: number): string
		local full = car.hpMax() or 0
		local lit = car.lit()
		return string.format(
			"%s (group %s) %.0f studs off · %.0f of %.0f hp%s%s%s",
			car.Model.Name,
			tostring(car.group),
			d,
			(car.hp() or 0) * full,
			full,
			if car.isBurnt() then " · a wreck" elseif car.isWrecked() then " · engine dead" else "",
			if lit and not car.isBurnt() then " · alight" else "",
			if typeof(lit) == "Instance" and not car.isBurnt() then " by " .. lit.Name else ""
		)
	end
	local function oldHead(m: Model, o: Old, d: number): string
		return string.format(
			"%s (an old car) %.0f studs off · %.0f of %d hp%s%s",
			m.Name,
			d,
			if isHusk(m) then 0 else o.hp,
			OLD_HP,
			if isHusk(m) then " · a husk" else "",
			if o.lit then " · alight" else ""
		)
	end
	if words[1] == "all" then
		for _, car in if FreeCar then FreeCar.all() else {} do
			local log = car.log()
			if car.hpMax() and #log > 0 then
				account(out, head(car, (car.position() - from).Magnitude), log, car.hpMax(), 2)
			end
		end
		for m, o in olds do
			if #o.log > 0 then
				account(out, oldHead(m, o, (o.at - from).Magnitude), o.log, OLD_HP, 2)
			end
		end
		if #out == 0 then
			table.insert(out, "no car has taken or been spared anything")
		end
		table.insert(out, rule())
		return table.concat(out, "\n")
	end
	local mine = FreeCar and FreeCar.carOf(player)
	local best, bestD = mine, if mine then 0 else 80
	if not mine and FreeCar then
		for _, car in FreeCar.all() do
			local d = (car.position() - from).Magnitude
			if car.hpMax() and d < bestD then
				best, bestD = car, d
			end
		end
	end
	if best then
		account(out, head(best, bestD), best.log(), best.hpMax() or 0, 8)
	else
		table.insert(out, "no car that wears within 80 studs")
	end
	local old: Model?, oldD = nil, 80
	for _, m in oldCars() do
		local d = (oldRec(m).at - from).Magnitude
		if d < oldD then
			old, oldD = m, d
		end
	end
	if old then
		account(out, oldHead(old, oldRec(old), oldD), oldRec(old).log, OLD_HP, 8)
	end
	table.insert(out, rule())
	return table.concat(out, "\n")
end

function Wrecks.debug(d: { [string]: any })
	d.cars = function(player: Player, arg: any)
		return spawnTestCars(player, tostring(arg or "all"))
	end
	d.carlog = function(player: Player, arg: any, extra: any)
		return carLog(player, tostring(arg or "") .. " " .. tostring(extra or ""))
	end
	d.wreck = function(player: Player, arg: any, extra: any)
		local what, n = string.match(tostring(arg or ""), "^(%S*)%s*(%S*)")
		if what == "old" then
			local rest = string.match(tostring(arg or ""), "^%S+%s*(.*)$") or ""
			return oldDebug(player, rest .. " " .. tostring(extra or ""))
		end
		local car = carFor(player)
		if not car then
			return "no car"
		end
		if what == "sit" then
			car.setLocked(false)
			return if car.board(player, 1) then "in the driver's seat" else "couldn't board"
		elseif what == "boom" then
			car.explode(60)
			return "boom"
		elseif what == "hp" then
			car.damage(tonumber(n) or 25, false, nil, "the debug's wear") -- (wear, as a crash: OnlyAttacks refuses it)
		elseif what == "hit" then
			car.damage(tonumber(n) or 25, true, player, "the debug's hit") -- (your weapon)
		end
		if what == "ram" then
			car.push(tonumber(n) or 58)
			return string.format(
				"pushed to %s studs/s (%.0f mph)",
				tostring(tonumber(n) or 58),
				(tonumber(n) or 58) * Vehicles.SpeedScale
			)
		end
		if what == "bail" then
			-- (You at the wheel, the engine running, sent along its nose at n studs/s if a number's
			-- given, and out you jump as E would have it: the car rolls on by itself.)
			car.setLocked(false)
			if FreeCar.carOf(player) ~= car and not car.board(player, 1) then
				return "couldn't board"
			end
			car.setEngine(true)
			if tonumber(n) then
				car.push(tonumber(n))
			end
			local speed = car.speed()
			car.bail(player)
			return string.format(
				"out at %.0f studs/s (%.0f mph) · it blows at %.1f studs/s (%d mph) or more into something solid",
				speed,
				speed * Vehicles.SpeedScale,
				EXPLODE_MPH / Vehicles.SpeedScale,
				EXPLODE_MPH
			)
		end
		if what == "seats" then
			return car.seats() -- (where each seat is in the car, against its body and its windows)
		end
		if what == "fire" then
			if Flame and typeof(Flame.patch) == "function" then
				local p = car.position()
				Flame.patch(p + Vector3.new(2, 0.2, 0), player)
				Flame.patch(p + Vector3.new(-2, 0.2, 0), player)
			end
			return "two patches under it"
		end
		local hp = car.hp()
		return string.format(
			"hp %s · wrecked %s · burnt %s · explodes at %.1f studs/s (%d mph)",
			if hp then string.format("%.0f%%", hp * 100) else "-",
			tostring(car.isWrecked()),
			tostring(car.isBurnt()),
			EXPLODE_MPH / Vehicles.SpeedScale,
			EXPLODE_MPH
		)
	end
end

return Wrecks
