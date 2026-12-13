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
--   • whatever was in the trunk thrown out round it (Storage.spillCar, when it's there).
-- Players' weapons blow it too (FreeCar.weaponHit: past its hp, or at once on a dead engine; only
-- crashes ever just kill the engine). From here: a grenade's blast (or another car going up)
-- close by (Grenades.onExplode: inside BlastNear it goes up, out to BlastFar it's hurt), and fire:
-- Flame patches on it or under it (napalm landing on it, a molotov, a fire
-- bolt, another wreck's burning fuel) burn it down (Wreck.Fire a second), and after HEAT_LIMIT
-- seconds of it it goes up whatever's left (whoever lit the newest fire is who did it).
-- Bullets and the bat call FreeCar.weaponHit from Gun / Items.
-- Out of HP (no blast) the engine's just dead: FreeCar's wreck, nothing here.
--
--   Wrecks.init(Game, out, ctx) · Wrecks.debug(d): `career wreck [sit | boom | hp <n> | fire | ram <studs/s> | info]`

local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
		pcall(Grenades.explode, at, by, { scale = BLAST, spare = riders }) -- (the car threw them already)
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
	local Storage = sibling("Storage")
	if Storage and typeof(Storage.spillCar) == "function" then
		pcall(Storage.spillCar, model, at)
	end
	Net.Event:FireAllClients("Sfx", "CareerCarDoor", at, { Volume = 1, PlaybackSpeed = 0.5 }) -- (the doors blown off)
end

function Wrecks.init(_game: any, _out: any?, ctx_: any?)
	ctx = ctx_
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
		Grenades.onExplode(function(pos: Vector3, by: Player?)
			for _, car in FreeCar.all(GROUP) do
				if car.isBurnt() then
					continue
				end
				local d = (car.position() + Vector3.new(0, 2, 0) - pos).Magnitude
				if d <= WR.BlastNear then
					car.damage(math.huge, true, by)
				elseif d <= WR.BlastFar then
					car.damage(WR.BlastHp * (1 - (d - WR.BlastNear) / (WR.BlastFar - WR.BlastNear)), true, by)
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
					heat[m] = (heat[m] or 0) + TICK * math.min(3, n)
					if by then
						lighter[m] = by
					end
					car.damage(WR.Fire * TICK, true, lighter[m])
					if heat[m] >= HEAT_LIMIT and not car.isBurnt() then
						heat[m] = nil
						car.damage(math.huge, true, lighter[m])
					end
				elseif heat[m] then
					heat[m] = math.max(0, heat[m] - HEAT_COOL * TICK)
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

function Wrecks.debug(d: { [string]: any })
	d.cars = function(player: Player, arg: any)
		return spawnTestCars(player, tostring(arg or "all"))
	end
	d.wreck = function(player: Player, arg: any)
		local what, n = string.match(tostring(arg or ""), "^(%S*)%s*(%S*)")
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
			car.damage(tonumber(n) or 25)
		end
		if what == "ram" then
			car.push(tonumber(n) or 58)
			return string.format(
				"pushed to %s studs/s (%.0f mph)",
				tostring(tonumber(n) or 58),
				(tonumber(n) or 58) * Vehicles.SpeedScale
			)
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
