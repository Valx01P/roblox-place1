-- ModuleScript → Server.Nights.Career.BaseCars
-- The vehicles at base camp going up (docs/CAREER.md; 2026-12-13, the lead: "it'd be funny if you
-- can blow up the vehicles on base").
--   • The three parked cars. Base builds them as scenery (Base.parkedCars); this stands a live car
--     in each one's place: a Career FreeCar, the same kind of thing as the town's parked cars
--     (Career/Parked), so that nothing here is a second copy of what a car does. What hurts a car
--     in town hurts these, by day as by night (none of it asks the phase): a player's rounds, the
--     bat and the axe, the fire staff's bolts, napalm, the flamethrower (server/Gun's carHit →
--     FreeCar.weaponHit), a blast close by and fire on it or under it (Career/Wrecks). What's
--     thrown, and the oxygen's fireball, are for a job only (their own rule, left as it is).
--     Since 2026-12-17 (Shared.Vehicles' ONLY_ATTACKS; the owner: "it should only take damage
--     if a player purposely hits it") the blast and the fire count only when they were a
--     player's weapon on that car: a car takes nothing from another going up beside it, from a
--     burning shell that comes down against it or from fuel burning under it, so each is whole
--     until a player hits it. And its blast kills nobody (BLAST_NEVER_KILLS). `night career
--     carlog` says what the nearest took and was spared.
--     Its health shows over it as it drops (client/CarHealth: the FreeCar tag), and it ends as a
--     town car does: thrown and rolled on real physics, the blast (Grenades.explode × 2.2: the
--     crew caught in it thrown and hurt as in town), burning fuel round it, the shell burning,
--     then a black husk where it came down.
--     (With ONLY_ATTACKS on, the blast still throws and hurts the crew caught in it, and never
--     takes the last of anyone's health.)
--     Nobody gets in: locked, no keys in it, and once it's down on its tyres it's switched off
--     (FreeCar's setEnabled: no door prompts at all), as the scenery was. A car driven round a
--     yard nobody can leave is a way to get stuck, and the truck leaves with whoever's sat in one.
--   • Whole again: Session's FreeCar.stopAll("Career") takes every Career car, these too, at a
--     session's start, at 7 AM and at its end; this part's reset() / clear() come right after each
--     and stand new ones. So a wreck lies there until the crew's next back from a job. (A spot
--     still on fire gets its car when it's burnt out; a car that can't be made, no FreeCar or no
--     template, leaves the scenery where it was.)
--   • Nothing the base needs is in a blast's way. A blast (Grenades.explode: no Explosion
--     instance, no joints broken) touches people, creatures, glass and safes and nothing else;
--     the thrown shell meets only anchored things; Career/Demolish, all that tears parts loose,
--     works on a job only. Where the crew wakes (the truck's box, 35 studs from the nearest bay)
--     is out of a car's reach of a player (26); someone at the crate's near side is not.
--   • The truck can't be hurt. At base it only makes a show of it: what would have blown a car (a
--     blast within Wreck.BlastNear of its body, the lesser share of one out to BlastFar, or
--     HEAT_LIMIT seconds of fire on it or under it, as Career/Wrecks counts a car's) and it bangs,
--     its box rattles, flames lick its nose for FLARE seconds and it smokes for SMOKE; then it's
--     as it was. Any blast in the yard rattles it. All of it is sounds, and emitters on an
--     Attachment and on the grille (Flame.burn): no part of the truck is moved, unanchored,
--     recoloured or switched off, and no fire is left on the ground. Rounds, the bat and the axe
--     don't count: they'd reach it only as a Gun.carTarget, and a car target is what the axe's
--     swing lands on before a creature further off (Career/Tools), in the one place the crew
--     fights from.
--   • The old wreck by the container isn't this part's: it's one of Career/Wrecks' old cars (the
--     town's rusty ones), shot up and blown as they are, and whole again at the same hooks.
--   BaseCars.init(Game, out, ctx) · reset() · start() · clear() · debug(d): `night basecar`
--   (each car, and the truck's meter) · `boom` (the nearest whole one, as if your weapon had done
--   it) · `hit [hp]` (that much of a weapon into it: the bar) · `reset` (every fire out, all three
--   new) · `truck` (its show, now).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Base = require(script.Parent.Base)

local BaseCars = {}

local GROUP = "Career" -- (Session's FreeCar group: Wrecks' wear, blasts and fire)
local WR = Vehicles.Wreck
local DROP = 2.5 -- studs over its spot a car's put down from (Parked's: the sim sets it on its tyres)
local SETTLE = 5 -- seconds it's given to come to rest before it's switched off anyway
local SPOT_REACH = 10 -- studs round a spot: fire this near would be on a car stood there (Wrecks' 8, and some)
local FUEL_WAIT = 90 -- seconds a burning spot's waited on (Wrecks' fuel burns 60) before one's stood anyway
-- The truck's show.
local CAR_HP = 100 -- (Career/Wrecks': what Wreck.BlastHp is a share of)
local HEAT_LIMIT = 10 -- seconds in the fire (more patches, faster) that blow a car (Wrecks')
local HEAT_COOL = 0.5 -- of a second lost per second out of it (Wrecks')
local HEAT_REACH = 7 -- studs round each of HEAT_SPOTS: fire under it or against its side
local HEAT_SPOTS = { -10, -3, 4, 11 } -- along it (its own Z, Base's frame): where fire's looked for
local TICK = 0.5
local BODY_LO, BODY_HI = Vector3.new(-4.8, 0, -13.8), Vector3.new(4.8, 12.4, 11.3) -- (its own frame)
local NOSE = Vector3.new(0, 4.7, -13.3) -- over the grille (its own frame)
local RATTLE_REACH = 60 -- studs from its body: a blast this near shakes the box (any bay's car does)
local RATTLE_GAP = 1.5 -- seconds between two rattles
local FLARE = 6 -- seconds of flames at its nose
local SMOKE = 25 -- seconds it smokes, and takes nothing more
-- (The roll-up door's own recording, Session's DOOR_SFX: the roll, faster and cut short.)
local RATTLE_SFX = {
	Volume = 0.6,
	PlaybackSpeed = 1.5,
	PlaybackRegionsEnabled = true,
	PlaybackRegion = NumberRange.new(1.7, 3.8),
	FadeAfter = 1.1,
	RollOffMaxDistance = 140,
}

type Spot = { kind: string, cf: CFrame, model: Model? } -- (Base.parkedCars')
type Entry = { spot: Spot, car: any?, token: number }

local Game: any = nil
local inited = false
local gs = Net.gameState()
local entries: { Entry } = {}
local folder: Folder? = nil
local FreeCar: any = nil
local Flame: any = nil
-- The truck: how far along it is to its show (0..1, a car's hp and heat in one), till when the
-- show runs, its smoke, the last rattle.
local truck = { wear = 0, busyUntil = 0, rattleAt = 0, smoke = nil :: Attachment?, token = 0 }

local function atBase(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Base"
end

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function freeCar(): any
	if FreeCar == nil then
		local mod = ServerScriptService.Server:FindFirstChild("Vehicles")
		mod = mod and mod:FindFirstChild("FreeCar")
		local ok, m = pcall(require, mod)
		FreeCar = if ok and typeof(m) == "table" then m else false
	end
	return FreeCar or nil
end

local function flame(): any
	if Flame == nil then
		Flame = Game and Game.Flame
		if not Flame then
			local ok, f = pcall(require, ServerScriptService.Server.Flame)
			Flame = if ok and typeof(f) == "table" then f else false
		end
	end
	return Flame or nil
end

local function sfx(name: string, at: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

-- The cars --------------------------------------------------------------------------------------------

local function carFolder(): Instance
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "BaseCars"
	f.Parent = Base.root() or workspace
	folder = f
	return f
end

-- Is `e`'s car out there and as good as new?
local function whole(e: Entry): boolean
	local car = e.car
	if not car or not car.Model.Parent or car.isBurnt() or car.isWrecked() then
		return false
	end
	local hp = car.hp()
	return hp == nil or hp >= 1
end

-- Scenery to the hand, as it was: no door to try. Only once it's parked (the Root's anchored): a
-- car switched off is never stepped again, so one switched off in the air would hang there.
local function switchOff(e: Entry, car: any)
	local tok = e.token
	task.spawn(function()
		local root = car.Model.PrimaryPart
		local t0 = os.clock()
		while e.token == tok and car.Model.Parent and root and not root.Anchored and os.clock() - t0 < SETTLE do
			task.wait(0.25)
		end
		if e.token == tok and car.Model.Parent and not car.isBurnt() then
			pcall(car.setEnabled, false)
		end
	end)
end

-- A live car on `e`'s spot. False if none could be made: the scenery's left (or put back).
local function stand(e: Entry): boolean
	local F = freeCar()
	local lib = ServerStorage:FindFirstChild("CreatorStore")
	local cars = lib and lib:FindFirstChild("Cars")
	local tpl = cars and cars:FindFirstChild(e.spot.kind)
	if not F or not tpl or not tpl:IsA("Model") then
		return false
	end
	-- (The scenery out of the way first: the sim would set the new one down on its roof.)
	local old = e.spot.model
	local oldParent = old and old.Parent
	if old then
		old.Parent = nil
	end
	local at = e.spot.cf + Vector3.new(0, DROP, 0)
	-- (Its hp is the group's, Wrecks' FreeCar.setDamage: with no Wrecks it has none, and it's scenery
	-- that happens to be a FreeCar.)
	local ok, car = pcall(F.spawn, tpl, at, {
		group = GROUP,
		parent = carFolder(),
		engineOn = false,
		lights = false,
		locked = true,
		respawnPoints = { at },
		noiseScale = 1,
		canStart = function(): (boolean, string?)
			return false, "No keys in it."
		end,
		onLocked = function(): (boolean | string)?
			return "Locked, and it isn't yours."
		end,
	})
	if not ok or not car then
		warn("[Career/BaseCars] FreeCar.spawn failed:", car)
		if old then
			old.Parent = oldParent
		end
		return false
	end
	if old then
		old:Destroy()
		e.spot.model = nil
	end
	e.car = car
	car.Model.Name = "BaseCar_" .. e.spot.kind
	car.Model:SetAttribute("BaseCar", true)
	switchOff(e, car)
	return true
end

-- Is there fire on `e`'s spot? (The last one's fuel burns a minute where it went up, Career/Wrecks:
-- a car stood in it would cook and go up too, with nobody having touched it.)
local function alight(e: Entry): boolean
	local F = flame()
	if not F or typeof(F.heatAt) ~= "function" then
		return false
	end
	local ok, n = pcall(F.heatAt, e.spot.cf.Position, SPOT_REACH)
	return ok and typeof(n) == "number" and n > 0
end

-- Every car that isn't whole (all of them, `force`) taken away and a new one stood in its place:
-- now, or as soon as its spot's burnt out (a session ended and begun again inside that minute).
local function restore(force: boolean?)
	for _, e in entries do
		if force or not whole(e) then
			e.token += 1 -- (the old one's switchOff, or its wait below, is nobody's)
			local tok = e.token
			local car = e.car
			e.car = nil
			if car then
				pcall(car.destroy) -- (its fire goes with it: Flame's blaze ends with the model)
			end
			if not alight(e) then
				stand(e)
				continue
			end
			task.spawn(function()
				local t0 = os.clock()
				while e.token == tok and alight(e) and os.clock() - t0 < FUEL_WAIT do
					task.wait(1)
				end
				if e.token == tok and not e.car then
					stand(e)
				end
			end)
		end
	end
end

-- The truck -------------------------------------------------------------------------------------------

-- How far `pos` is from the truck's body (0 inside it).
local function gapTo(model: Model, pos: Vector3): number
	local l = model:GetPivot():PointToObjectSpace(pos)
	local near = Vector3.new(
		math.clamp(l.X, BODY_LO.X, BODY_HI.X),
		math.clamp(l.Y, BODY_LO.Y, BODY_HI.Y),
		math.clamp(l.Z, BODY_LO.Z, BODY_HI.Z)
	)
	return (l - near).Magnitude
end

-- Fire on the truck or under it right now: the most patches round any one of HEAT_SPOTS (their
-- rings overlap: summed, a patch would count twice).
local function heatOn(model: Model): number
	local F = flame()
	if not F or typeof(F.heatAt) ~= "function" then
		return 0
	end
	local at = model:GetPivot()
	local most = 0
	for _, z in HEAT_SPOTS do
		local ok, n = pcall(F.heatAt, at * Vector3.new(0, 1, z), HEAT_REACH)
		if ok and typeof(n) == "number" and n > most then
			most = n
		end
	end
	return most
end

local function rattle(now: boolean?)
	local model = Base.truck()
	local t = os.clock()
	if not model or (not now and t - truck.rattleAt < RATTLE_GAP) then
		return
	end
	truck.rattleAt = t
	sfx("CareerRollDoor", model:GetPivot() * Vector3.new(0, 7, 3), RATTLE_SFX)
end

-- The smoke stops (what's in the air drifts off first).
local function clearSmoke()
	local a = truck.smoke
	truck.smoke = nil
	if not a then
		return
	end
	for _, e in a:GetChildren() do
		if e:IsA("ParticleEmitter") then
			e.Enabled = false
		end
	end
	task.delay(4, function()
		a:Destroy()
	end)
end

-- (FreeCar's own plume off a dead car's bonnet: hoodSmoke, thick.)
local function smokeOn(a: Attachment)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Smoke"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(45, 43, 41))
	e.LightInfluence = 0.6
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Size = NumberSequence.new(1.6, 5)
	e.Lifetime = NumberRange.new(2.2, 3.6)
	e.Speed = NumberRange.new(2, 4)
	e.SpreadAngle = Vector2.new(18, 18)
	e.Acceleration = Vector3.new(0, 3, 0)
	e.Drag = 0.8
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-30, 30)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 14
	e.Parent = a
end

-- The show: a bang, the box rattling, flames at its nose, smoke for a while. Nothing of the truck
-- is touched: sounds, and emitters that take themselves away. False with no truck.
local function show(): boolean
	local model = Base.truck()
	if not model or not model.Parent then
		return false
	end
	truck.wear = 0
	truck.busyUntil = os.clock() + SMOKE
	truck.token += 1
	local tok = truck.token
	local nose = model:GetPivot() * NOSE
	sfx("CareerSafeBlown", nose, { Volume = 0.8, PlaybackSpeed = 0.8, RollOffMaxDistance = 160 })
	rattle(true)
	-- (Flame.burn: flames and a glow on the grille that die down by themselves. No patch on the
	-- ground: nothing catches from it, and it's no heat of its own for the next show.)
	local F = flame()
	local grille = model:FindFirstChild("Grille")
	if F and typeof(F.burn) == "function" and grille and grille:IsA("BasePart") then
		pcall(F.burn, model, FLARE, { parts = { grille }, count = 1, rate = 30, size = 3, range = 26 })
	end
	clearSmoke()
	local fascia = model:FindFirstChild("Fascia") or model.PrimaryPart
	if fascia and fascia:IsA("BasePart") then
		local a = Instance.new("Attachment")
		a.Name = "ShowSmoke"
		a.Parent = fascia
		a.WorldPosition = nose
		smokeOn(a)
		truck.smoke = a
		task.delay(SMOKE, function()
			if truck.token == tok then
				clearSmoke()
			end
		end)
	end
	return true
end

-- As it was, at once (the truck's off on a job, or back from one).
local function quiet()
	truck.token += 1
	truck.wear = 0
	truck.busyUntil = 0
	clearSmoke()
end

-- A blast at `pos` (a car going up, a grenade): at base the truck feels it.
local function onBlast(pos: Vector3, _by: Player?)
	local model = Base.truck()
	if not model or not atBase() then
		return
	end
	local gap = gapTo(model, pos)
	if gap > RATTLE_REACH then
		return
	end
	if os.clock() >= truck.busyUntil then
		-- (What it does to a car, Career/Wrecks: up at once close in, a share of its hp further out.)
		if gap <= WR.BlastNear then
			truck.wear = 1
		elseif gap <= WR.BlastFar then
			truck.wear += (WR.BlastHp / CAR_HP) * (1 - (gap - WR.BlastNear) / (WR.BlastFar - WR.BlastNear))
		end
		if truck.wear >= 1 then
			show()
			return
		end
	end
	rattle()
end

-- Every TICK at base: the truck in the fire.
local function heatStep()
	local model = Base.truck()
	if not model or not atBase() or os.clock() < truck.busyUntil then
		return
	end
	local n = heatOn(model)
	if n > 0 then
		truck.wear += TICK * math.min(3, n) / HEAT_LIMIT
		if truck.wear >= 1 then
			show()
		end
	elseif truck.wear > 0 then
		truck.wear = math.max(0, truck.wear - HEAT_COOL * TICK / HEAT_LIMIT)
	end
end

-- Lifecycle -------------------------------------------------------------------------------------------

-- After Wrecks (its FreeCar.setDamage gives the group its hp) and Grenades: PARTS' order.
function BaseCars.init(game_: any, _out: any?, _ctx: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	for _, spot in Base.parkedCars() do
		table.insert(entries, { spot = spot, car = nil, token = 0 })
	end
	restore()
	local Grenades = sibling("Grenades")
	if Grenades and typeof(Grenades.onExplode) == "function" then
		Grenades.onExplode(onBlast)
	end
	task.spawn(function()
		while true do
			task.wait(TICK)
			local ok, err = pcall(heatStep)
			if not ok then
				warn("[Career/BaseCars] the truck's heat:", err)
			end
		end
	end)
end

-- A session's start (Session.reset's FreeCar.stopAll has just taken them).
function BaseCars.reset(_difficulty: any?)
	quiet()
	restore()
end

-- A job's start: the truck's off, and takes no smoke with it.
function BaseCars.start(_out: any?)
	quiet()
end

-- 7 AM, behind the fade home (Session's dropCar has just taken them), a session's end, and before
-- a town's rebuilt (twice is fine: the whole ones are left).
function BaseCars.clear()
	quiet()
	restore()
end

-- Studio helpers --------------------------------------------------------------------------------------

local function stateOf(e: Entry): string
	local car = e.car
	if not car or not car.Model.Parent then
		return if e.spot.model then "scenery" elseif alight(e) then "to come (its spot's on fire)" else "gone"
	elseif car.isBurnt() then
		return "a wreck"
	end
	local hp = car.hp()
	if not hp then
		return "live, no hp (no Career/Wrecks)"
	end
	return if hp >= 1 then "whole" else string.format("hurt, %d%%", math.floor(hp * 100 + 0.5))
end

function BaseCars.debug(d: { [string]: any })
	-- `night basecar`: each of the three (how far off; whole, hurt, a wreck, or still scenery) and
	-- how far the truck is to its show · `boom`: the nearest one that isn't a wreck goes up as if
	-- your weapon had done it · `hit [hp]` (25): that much of a weapon into it, for the bar · `reset`:
	-- every fire out (or the new ones cook in the old ones' fuel), all three new, and the old
	-- wreck by the container whole (Career/Wrecks' clear: every old car's) · `truck`: its show
	-- now, wherever it is.
	d.basecar = function(player: Player, arg: any, extra: any): string
		local what, n = string.match(string.lower(tostring(arg or "")), "^(%S*)%s*(%S*)")
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local function off(e: Entry): number
			return if r then (e.spot.cf.Position - r.Position).Magnitude else 0
		end
		if what == "reset" then
			local F = flame()
			if F and typeof(F.clear) == "function" then
				pcall(F.clear)
			end
			quiet()
			restore(true)
			local W = sibling("Wrecks")
			if W and typeof(W.clear) == "function" then
				pcall(W.clear)
			end
		elseif what == "truck" then
			return if show() then "the truck's show" else "no truck"
		elseif what == "boom" or what == "hit" then
			local near: Entry?, nearD = nil, math.huge
			for _, e in entries do
				local car = e.car
				if car and car.Model.Parent and not car.isBurnt() and off(e) < nearD then
					near, nearD = e, off(e)
				end
			end
			if not near then
				return "no live car to hit (all wrecks, or scenery: `night basecar reset`)"
			end
			local amount = if what == "boom" then math.huge else tonumber(n) or tonumber(extra) or 25
			near.car.damage(amount, true, player)
			return string.format("%s · %s %.0f studs off: %s", what, near.spot.kind, nearD, stateOf(near))
		end
		local rows = {}
		for _, e in entries do
			table.insert(rows, string.format("%s %.0f studs off: %s", e.spot.kind, off(e), stateOf(e)))
		end
		return string.format(
			"%s · truck %d%% of the way to its show%s",
			if #rows > 0 then table.concat(rows, " | ") else "no parked cars",
			math.floor(truck.wear * 100 + 0.5),
			if os.clock() < truck.busyUntil then " (smoking)" else ""
		)
	end
end

return BaseCars
