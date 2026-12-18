-- ModuleScript → Server.Nights.Career.BrawlGarage
-- The town brawl's car, moped and attack helicopter, server side (shared BrawlGarage: the switch,
-- the numbers, the squares; client Career/BrawlGarage presses them and sends the rocket key).
--   • The squares are lent here: every tick a fighter in a brawl has all three (player attributes
--     BrawlGarage_Car / _Moped / _Heli, never saved), and nobody else has any. Brawl's own loan
--     isn't touched.
--   • A square pressed ("Drive" { career = "BrawlGarage", act = "use", id }): that fighter's own
--     of the kind stands on free ground just in front of them. The car is the job's (Cars/
--     FamilyCar, a FreeCar in a group of its own), the moped is Career/Moped's (Moped.stand: the
--     crew's kind, nothing granted), the helicopter is Career/Chopper's armed one (Chopper.stand)
--     with its lettering off and its hull olive drab: nobody's gunship, not the police's.
--     Theirs stands already: it's brought to them with the health it has left, whoever's in it
--     put out beside it first (refused while they sit in it themselves). No room: refused, and
--     the square blinks (player attribute BrawlGarageDenied counts them).
--   • One of each a fighter. One that's gone up is nobody's any more: the square gives a fresh
--     one at once, and the shell lies WreckLife seconds, or till its owner stands the next.
--   • Health: Shared.BrawlGarage's Hp for each. A car or a moped takes a round as a job's car does
--     (server/Gun: the gun's Damage × Vehicles.Wreck.GunMult), a blast beside it G.Blast at the
--     most, a crash by how hard (no crash blows one), and at nothing it goes up. Whoever's aboard
--     is put out first, so nothing of a job's rule for a wreck's riders touches them: the blast
--     is Career/Grenades', which a brawl counts by its own table (Brawl.blast), theirs included.
--   • Driven into a rival at the kind's RamSpeed or more: its Ram off them (Brawl.hurt), once
--     every RamGap seconds a rival. The way it came since the last tick is what's measured.
--   • The helicopter's rockets ("Drive" { career = "BrawlGarage", act = "rocket", aim }): its
--     pilot's, one every RocketGap seconds, the rocket launcher's own (Arsenal.rocketFrom) from a
--     pod toward the aim, held to the pods' arc.
--   • The brawl's end, a session's end, a town rebuilt, their owner gone: all of it is taken away.
--
-- Studio: `night career garage` (what's yours, its health) · `career garage car|moped|heli` (as
-- the square) · `garage "hit <kind> <hp>"` (your weapon on yours, as a round is: server/Gun's
-- carHit) · `garage "sit <kind> [seat]"` · `garage "push <kind> <studs/s>"` (a car or a moped,
-- along its nose) · `garage "rocket [rival]"` (from the pilot's seat: dead ahead, or at the
-- nearest rival). From tools/studio/dbg.py the words after `garage` are one argument.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local G = require(ReplicatedStorage.Shared.BrawlGarage)
local MopedLook = require(script.Parent.MopedLook)

local Garage = {}

local TICK = 0.1
local JUMP = 60 -- studs in a tick: moved by something else (brought, respawned), nothing's measured across it
local BLOCKERS =
	{ "Ragdoll", "Hidden", "CareerDowned", "CareerCuffing", "Grabbed", "InCutscene", "AtComputer", "BrawlBackAt" }
-- Where one may stand, tried in order: { studs further ahead, studs to the right }.
-- The station's helicopter's paint, as it's built (Career/Helicopter's BLACK) and as the map's
-- Albedo pass leaves it a moment later; and a brawl's.
local HULL_WAS = { Color3.fromRGB(22, 24, 30), Color3.fromRGB(46, 50, 62) }
local HULL = Color3.fromRGB(74, 86, 58)
local SPOTS = { { 0, 0 }, { 4, 0 }, { 0, 7 }, { 0, -7 }, { 9, 0 }, { 6, 10 }, { 6, -10 }, { 16, 0 } }

type Mine = {
	kind: string,
	owner: Player,
	model: Model,
	car: any?, -- FreeCar's (the car, the moped); the helicopter is Career/Chopper's own
	stood: number,
	brought: number, -- times it's been brought to its owner
	dead: number?, -- when it went up
	last: Vector3?, -- where it was a tick ago
	rams: { [Instance]: number }, -- when each rival was last run down by it
	hits: number,
}

local Game: any = nil
local ctx: any = nil
local inited = false
local folder: Folder? = nil
local mine: { [Player]: { [string]: Mine } } = {}
local shells: { Mine } = {}
local lastAct: { [Player]: number } = {}
local lastWhat: { [Player]: string } = {}
local denied: { [Player]: number } = {}
local lastRocket: { [Player]: number } = {}
local rocketN: { [Player]: number } = {}
local siblings: { [string]: any } = {}

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true
ray.IgnoreWater = false

-- Helpers ------------------------------------------------------------------------------------------

local function bodyOf(p: Player): (Model?, Humanoid?, BasePart?)
	local c = p.Character
	if not c then
		return nil, nil, nil
	end
	return c, c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function sibling(name: string): any
	local m = siblings[name]
	if m == nil then
		local mod = script.Parent:FindFirstChild(name)
		local ok, got = pcall(function()
			return if mod then require(mod) :: any else false
		end)
		m = if ok and typeof(got) == "table" then got else false
		siblings[name] = m
	end
	return m or nil
end

local function sfx(name: string, at: Vector3 | BasePart, props: { [string]: any })
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function brawlOn(): boolean
	local B = Game and Game.Brawl
	return G.On and B ~= nil and Shared.Brawl ~= nil and B.on() == true
end

-- A fighter in a town brawl that's on: the only one any of this is for.
local function fighter(p: Player): boolean
	return brawlOn() and p:GetAttribute(Shared.Brawl.Attr) == true
end

local function alive(m: Mine): boolean
	if m.dead or not m.model.Parent then
		return false
	elseif m.car then
		return not m.car.isBurnt()
	end
	return m.model:GetAttribute("Wrecked") ~= true
end

-- What it has left, in hp.
local function hpOf(m: Mine): number
	local full = G.Kinds[m.kind].Hp
	if not alive(m) then
		return 0
	elseif m.car then
		return (m.car.hp() or 1) * full
	end
	local share = m.model:GetAttribute("HpBar")
	return (if typeof(share) == "number" then share else 1) * full
end

local function placeOf(m: Mine): Vector3
	return if m.car and alive(m) then m.car.position() else m.model:GetPivot().Position
end

-- Is `p` sat in `m`?
local function aboard(m: Mine, p: Player): boolean
	local _, h = bodyOf(p)
	local seat = h and h.SeatPart
	return seat ~= nil and seat:IsDescendantOf(m.model)
end

-- Taking one away ----------------------------------------------------------------------------------

local function takeAway(m: Mine)
	if m.kind == "Heli" then
		local C = sibling("Chopper")
		if C and typeof(C.unstand) == "function" then
			pcall(C.unstand, m.model)
		end
	elseif m.kind == "Moped" then
		local M = sibling("Moped")
		if M and typeof(M.unstand) == "function" then
			pcall(M.unstand, m.model)
		end
	end
	if m.car then
		pcall(m.car.destroy) -- (twice is fine: FreeCar's `alive`)
	end
	if m.model.Parent then
		m.model:Destroy()
	end
end

local function lit(p: Player, kind: string, yes: boolean)
	if p.Parent then
		p:SetAttribute(G.Kinds[kind].out, if yes then true else nil)
	end
end

-- It went up (or was taken from under us): nobody's from here, a shell till it's cleared.
local function retire(m: Mine)
	if m.dead then
		return
	end
	m.dead = os.clock()
	local own = mine[m.owner]
	if own and own[m.kind] == m then
		own[m.kind] = nil
		lit(m.owner, m.kind, false)
	end
	if m.model.Parent then
		table.insert(shells, m)
	end
end

local function clearShells(owner: Player?, kind: string?)
	for i = #shells, 1, -1 do
		local s = shells[i]
		if (owner == nil or s.owner == owner) and (kind == nil or s.kind == kind) then
			table.remove(shells, i)
			takeAway(s)
		end
	end
end

local function drop(p: Player)
	local own = mine[p]
	mine[p] = nil
	for kind, m in own or {} do
		m.dead = m.dead or os.clock()
		lit(p, kind, false)
		takeAway(m)
	end
	clearShells(p, nil)
end

local function clearAll()
	for p in table.clone(mine) do
		drop(p)
	end
	clearShells(nil, nil)
	if folder then
		folder:Destroy()
		folder = nil
	end
	for _, p in Players:GetPlayers() do
		for _, id in G.Order do
			local k = G.Kinds[id]
			p:SetAttribute(k.have, nil)
			p:SetAttribute(k.out, nil)
		end
	end
end

-- Going up -----------------------------------------------------------------------------------------

-- A car or a moped went up at `at`: the blast (a brawl's to count: Grenades hands it to
-- Brawl.blast), a beat on, and the shell alight.
local function wentUp(m: Mine, at: Vector3, by: Player?, scale: number)
	retire(m)
	task.delay(0.06, function()
		if not brawlOn() then
			return
		end
		local Grenades = sibling("Grenades")
		if Grenades and typeof(Grenades.explode) == "function" then
			-- (`car`: a car going up. Shared.Vehicles' Wreck.NoKillBrawl says whether it can fell a
			-- fighter; off, it's the brawl's own blast, as it was.)
			local ok, err = pcall(Grenades.explode, at, by, { scale = scale, car = true })
			if not ok then
				warn("[Career/BrawlGarage] the blast failed:", err)
			end
		end
		sfx("CareerCarDoor", at, { Volume = 1, PlaybackSpeed = 0.5 })
		local Flame = Game and Game.Flame
		if Flame and typeof(Flame.burn) == "function" and m.model.Parent then
			local hull = m.model:FindFirstChild("WreckHull")
			pcall(Flame.burn, m.model, G.WreckLife, {
				parts = if hull then { hull } else nil,
				count = 1,
				rate = 60,
				size = if m.kind == "Car" then 5.5 else 3,
				range = 36,
				smoke = true,
				charAfter = 2.5,
			})
		end
	end)
end

-- Out of it, everyone, beside it: before it goes up (FreeCar would throw them by a job's rule).
local function putOut(car: any)
	for _, p in car.occupants() do
		pcall(car.eject, p)
	end
end

-- FreeCar's options for one with health: a brawl's car, a brawl's moped. `get`: its record, once
-- there is one.
local function wearing(kind: string, get: () -> Mine?): { [string]: any }
	local K = G.Kinds[kind]
	return {
		hp = K.Hp,
		explodeSpeed = 0, -- (no crash blows it: it wears, and at nothing it goes up)
		onWeaponHit = function(car: any, amount: number, _by: Player?)
			if car.isWrecked() or (car.hp() or 1) * K.Hp - amount <= 0.001 then
				putOut(car)
			end
		end,
		onWreck = function(car: any)
			-- (Worn out by crashes: a job's car coasts to a stop, dead. A brawl's goes up.)
			local driver = car.driver()
			task.defer(function()
				if not car.isBurnt() then
					putOut(car)
					pcall(car.damage, math.huge, true, driver)
				end
			end)
		end,
		onExplode = function(_car: any, at: Vector3, _speed: number, _thrown: any, driver: Player?, by: Player?)
			local m = get()
			if m then
				wentUp(m, at, by or driver, if kind == "Car" then G.BlastScale else G.MopedBlast)
			end
		end,
	}
end

-- A blast near a car or a moped of ours (the helicopter hears its own: Chopper's, capped the same).
-- 2026-12-17, Shared.Vehicles' ONLY_ATTACKS ("it should only take damage if a player purposely
-- hits it"): only a blast aimed at it, something a fighter threw or fired (Grenades' info.weapon:
-- not another car or a pump going up) that went off within Wreck.AimedGap studs of its body, or
-- a thrown grenade's that had knocked against it (info.struck). Off: any blast in reach, as it was.
local function onBlast(pos: Vector3, by: Player?, info: { [string]: any }?)
	local WR = Vehicles.Wreck
	for _, own in mine do
		for _, m in own do
			if not m.car or not alive(m) then
				continue
			end
			local d = (m.car.position() + Vector3.new(0, 2, 0) - pos).Magnitude
			local amount = if d <= WR.BlastNear
				then G.Blast
				elseif d <= WR.BlastFar then math.min(
					G.Blast,
					WR.BlastHp * (1 - (d - WR.BlastNear) / (WR.BlastFar - WR.BlastNear))
				)
				else 0
			if amount > 0 and WR.OnlyAttacks then
				local aimed = info ~= nil
					and info.weapon == true
					and (m.car.gapTo(pos) <= WR.AimedGap or info.struck == m.model)
				if not aimed then
					pcall(m.car.spared, "a blast that wasn't aimed at it", amount, by)
					continue
				end
			end
			if amount > 0 then
				task.delay(0.25, function()
					if alive(m) then
						pcall(m.car.damage, amount, true, by, "a blast")
					end
				end)
			end
		end
	end
end

-- Where it stands ----------------------------------------------------------------------------------

local function skipList(but: Model?): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, name in { "Flames" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	if but then
		table.insert(list, but)
	end
	return list
end

-- The ground under `p`, from head height there (nil: none, or water).
local function groundAt(p: Vector3): RaycastResult?
	local hit = workspace:Raycast(p + Vector3.new(0, 2.5, 0), Vector3.new(0, -700, 0), ray)
	if not hit or hit.Material == Enum.Material.Water then
		return nil
	end
	return hit
end

-- Room for a car or a moped at `cf` (on the ground): level enough under its corners, and nothing
-- solid in its box.
local function roomAt(cf: CFrame, K: any, skip: { Instance }): boolean
	local room: Vector3 = K.Room
	for _, o in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
		local corner = cf:PointToWorldSpace(Vector3.new(o.X * room.X * 0.4, 3, o.Z * room.Z * 0.4))
		local hit = workspace:Raycast(corner, Vector3.new(0, -3 - K.Level - 0.5, 0), ray)
		if not hit or hit.Material == Enum.Material.Water or math.abs(hit.Position.Y - cf.Position.Y) > K.Level then
			return false
		end
	end
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = skip
	for _, part in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 0.8 + room.Y / 2, 0), room, over) do
		if part ~= workspace.Terrain and part.CanCollide then
			return false
		end
	end
	return true
end

-- The places in front of `root` one of `kind` might stand, nearest first: on the ground, turned
-- as that kind stands (a car side on with its driver's door your way, a helicopter side on with
-- its pilot's, a moped nose away).
local function spots(root: BasePart, kind: string, skip: { Instance }): { CFrame }
	local K = G.Kinds[kind]
	local look = flat(root.CFrame.LookVector)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local right = look:Cross(Vector3.yAxis)
	local nose = if kind == "Car" then -right elseif kind == "Heli" then right else look
	local list = {}
	ray.FilterDescendantsInstances = skip
	for _, o in SPOTS do
		local p = root.Position + look * (K.Ahead + o[1]) + right * o[2]
		local hit = groundAt(p)
		if hit and hit.Normal.Y > 0.8 then
			table.insert(list, CFrame.lookAt(hit.Position, hit.Position + nose))
		end
	end
	return list
end

-- Standing one -------------------------------------------------------------------------------------

local function home(): Instance
	local f = folder
	if not f or not f.Parent then
		f = Instance.new("Folder")
		f.Name = "BrawlGarage"
		f.Parent = (ctx and ctx.root) or workspace
		folder = f
	end
	return f :: Folder
end

local function record(p: Player, kind: string, model: Model, car: any?): Mine
	model:SetAttribute(G.Mark, kind)
	model:SetAttribute(G.Owner, p.UserId)
	local m: Mine = {
		kind = kind,
		owner = p,
		model = model,
		car = car,
		stood = os.clock(),
		brought = 0,
		dead = nil,
		last = nil,
		rams = {},
		hits = 0,
	}
	mine[p] = mine[p] or {}
	mine[p][kind] = m
	lit(p, kind, true)
	return m
end

local function standCar(p: Player, cf: CFrame): Mine?
	local FreeCar = Game and Game.FreeCar
	local lib = ServerStorage:FindFirstChild("CreatorStore")
	local cars = lib and lib:FindFirstChild("Cars")
	local tpl = cars and cars:FindFirstChild("FamilyCar")
	if not FreeCar or not tpl or not tpl:IsA("Model") then
		return nil
	end
	local m: Mine? = nil
	local opts = wearing("Car", function()
		return m
	end)
	opts.group = G.Group
	opts.parent = home()
	opts.offroadMult = 0.6
	opts.engineOn = true
	opts.respawnPoints = { cf }
	opts.noiseScale = 1
	local ok, car = pcall(FreeCar.spawn, tpl, cf, opts)
	if not ok or not car then
		warn("[Career/BrawlGarage] FreeCar.spawn failed:", car)
		return nil
	end
	car.Model.Name = "BrawlCar"
	m = record(p, "Car", car.Model, car)
	return m
end

local function standMoped(p: Player, cf: CFrame): Mine?
	local Moped = sibling("Moped")
	if not Moped or typeof(Moped.stand) ~= "function" then
		return nil
	end
	local m: Mine? = nil
	local opts = wearing("Moped", function()
		return m
	end)
	local ok, car = pcall(Moped.stand, cf, (math.abs(p.UserId) % #MopedLook.PAINTS) + 1, opts)
	if not ok or not car then
		if not ok then
			warn("[Career/BrawlGarage] Moped.stand failed:", car)
		end
		return nil
	end
	m = record(p, "Moped", car.Model, car)
	return m
end

-- (`left`: the hp one brought has. Chopper.stand looks for the room itself: nil where there's none.)
local function standHeli(p: Player, cf: CFrame, left: number?): Mine?
	local Chopper = sibling("Chopper")
	if not Chopper or typeof(Chopper.stand) ~= "function" then
		return nil
	end
	local ok, model = pcall(Chopper.stand, cf, { hp = G.Kinds.Heli.Hp, left = left, blast = G.Blast })
	if not ok or not model then
		if not ok then
			warn("[Career/BrawlGarage] Chopper.stand failed:", model)
		end
		return nil
	end
	-- (Not the police's: its lettering off and its hull olive drab, a gunship of nobody's.)
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceGui") then
			d.Enabled = false
		elseif d:IsA("BasePart") and d.Material == Enum.Material.SmoothPlastic then
			local c = d.Color
			for _, was in HULL_WAS do
				if math.abs(c.R - was.R) + math.abs(c.G - was.G) + math.abs(c.B - was.B) < 0.03 then
					d.Color = HULL
					break
				end
			end
		end
	end
	return record(p, "Heli", model, nil)
end

-- The square -------------------------------------------------------------------------------------------

local function deny(p: Player, why: string): (boolean, string)
	lastWhat[p] = "refused: " .. why
	denied[p] = (denied[p] or 0) + 1
	p:SetAttribute(G.Denied, denied[p])
	local _, _, root = bodyOf(p)
	if root then
		Net.Event:FireClient(p, "Sfx", "Click", root, { Volume = 0.4, PlaybackSpeed = 0.45 })
	end
	return false, why
end

local function use(p: Player, kind: string): (boolean, string)
	local K = G.Kinds[kind]
	local _, h, root = bodyOf(p)
	if not K or not fighter(p) then
		return deny(p, "not a fighter in a town brawl")
	elseif not h or not root or h.Health <= 0 or p:GetAttribute("Status") ~= "Alive" then
		return deny(p, "not on your feet")
	end
	for _, a in BLOCKERS do
		if p:GetAttribute(a) then
			return deny(p, a)
		end
	end
	local old = mine[p] and mine[p][kind]
	if old and not alive(old) then
		retire(old)
		old = nil
	end
	if old and aboard(old, p) then
		return deny(p, "you're in it")
	elseif h.SeatPart or p:GetAttribute("Riding") then
		return deny(p, "seated")
	end
	if not old then
		clearShells(p, kind) -- (the one that went up, if it's still lying there: the new one's in its place)
	end
	local skip = skipList(if old then old.model else nil)
	local list = spots(root, kind, skip)
	local done: string? = nil
	if kind == "Heli" then
		-- (A new one first, with what the old has left; then the old one's taken.)
		local left = if old then math.max(1, hpOf(old)) else nil
		for _, cf in list do
			local m = standHeli(p, cf, left)
			if m then
				if old then
					m.brought = old.brought + 1
					m.stood = old.stood
					old.dead = os.clock()
					takeAway(old)
				end
				done = if old then "brought" else "stood"
				break
			end
		end
	else
		for _, cf in list do
			ray.FilterDescendantsInstances = skip
			if not roomAt(cf, K, skip) then
				continue
			end
			if old then
				putOut(old.car)
				old.car.teleport(cf)
				old.brought += 1
				old.last = nil
				done = "brought"
			else
				local m = if kind == "Car" then standCar(p, cf) else standMoped(p, cf)
				done = if m then "stood" else nil
			end
			break
		end
	end
	if not done then
		return deny(p, "no room for it here")
	end
	local m = mine[p][kind]
	sfx("CareerKeyBeep", m.model:GetPivot().Position, { Volume = 0.6, PlaybackSpeed = 1.2, RollOffMaxDistance = 90 })
	lastWhat[p] = string.format("%s: %s (%.0f of %d hp)", kind, done, hpOf(m), K.Hp)
	return true, lastWhat[p]
end

-- The helicopter's rockets ------------------------------------------------------------------------

local function rocket(p: Player, aim: any): (boolean, string)
	local t = os.clock()
	local _, h = bodyOf(p)
	local seat = h and h.SeatPart
	local model = seat and seat.Parent
	local guns = Shared.Chopper and Shared.Chopper.Guns
	if not fighter(p) or p:GetAttribute("ChopperSeat") ~= 1 or not seat or not model then
		return false, "not at the stick of one"
	elseif model:GetAttribute(G.Mark) ~= "Heli" or model:GetAttribute("Wrecked") then
		return false, "not a brawl's helicopter"
	elseif t - (lastRocket[p] or -99) < G.RocketGap then
		return false, "too soon"
	end
	local nose = seat.CFrame.LookVector
	local pods: { Attachment } = {}
	for _, name in { "GunPodL", "GunPodR" } do
		local pod = model:FindFirstChild(name)
		local muzzle = pod and pod:FindFirstChild("Muzzle")
		if muzzle and muzzle:IsA("Attachment") then
			table.insert(pods, muzzle)
		end
	end
	local n = (rocketN[p] or 0) + 1
	rocketN[p] = n
	local from = if #pods > 0
		then pods[(n % #pods) + 1].WorldPosition
		else seat.Position + nose * 8 - Vector3.new(0, 2, 0)
	local dir = nose
	if typeof(aim) == "Vector3" and aim.Magnitude == aim.Magnitude and aim.Magnitude < 1e6 then
		local off = aim - from
		if off.Magnitude > 1 then
			dir = off.Unit
		end
	end
	if guns and typeof(guns.bear) == "function" then
		dir = guns.bear(dir, nose)
	end
	local Arsenal = sibling("Arsenal")
	if not Arsenal or typeof(Arsenal.rocketFrom) ~= "function" then
		return false, "no rockets in this build (the arsenal's off)"
	end
	local ok, went = pcall(Arsenal.rocketFrom, p, from + dir * G.RocketOut, dir)
	if not ok or not went then
		return false, "it didn't leave: " .. tostring(went)
	end
	lastRocket[p] = t
	return true, "away"
end

-- The keeper ---------------------------------------------------------------------------------------

-- A car or a moped driven into a rival: whoever stood within its reach of the way it came.
local function ram(m: Mine, K: any, driver: Player, from: Vector3, to: Vector3, t: number)
	local way = to - from
	local long = way.Magnitude
	if long > JUMP then
		return
	end
	for _, rival in Game.Brawl.rivals(driver) do
		if t - (m.rams[rival.who] or -99) < G.RamGap or rival.root:IsDescendantOf(m.model) then
			continue
		end
		local who = rival.who
		if who:IsA("Player") and aboard(m, who) then
			continue
		end
		local off = rival.root.Position - from
		local k = if long > 0.01 then math.clamp(off:Dot(way) / (long * long), 0, 1) else 0
		local gap = off - way * k
		if flat(gap).Magnitude <= K.RamReach and math.abs(gap.Y) <= 6 then
			m.rams[who] = t
			if Game.Brawl.hurt(who, K.Ram, driver, "Brawl" .. m.kind) then
				m.hits += 1
				sfx("CareerThud", rival.root.Position, { Volume = 0.8, PlaybackSpeed = 0.9, RollOffMaxDistance = 90 })
			end
		end
	end
end

local function keep(m: Mine, t: number)
	if not alive(m) then
		retire(m)
		return
	end
	local K = G.Kinds[m.kind]
	if m.car and K.Ram then
		local at = m.car.position()
		local driver = m.car.driver()
		if m.last and driver and fighter(driver) and m.car.speed() >= K.RamSpeed then
			ram(m, K, driver, m.last, at, t)
		end
		m.last = at
	end
end

local function tick()
	local t = os.clock()
	if not brawlOn() then
		if next(mine) or #shells > 0 then
			clearAll() -- (the brawl's over, however it ended)
		end
	else
		for _, own in table.clone(mine) do
			for _, m in table.clone(own) do
				local ok, err = pcall(keep, m, t)
				if not ok then
					warn("[Career/BrawlGarage] keeper:", err)
				end
			end
		end
		for i = #shells, 1, -1 do
			local s = shells[i]
			if not s.model.Parent or t - (s.dead or t) >= G.WreckLife then
				table.remove(shells, i)
				takeAway(s)
			end
		end
	end
	-- The squares: a fighter's while a brawl's on, nobody's the rest of the time.
	for _, p in Players:GetPlayers() do
		local want = fighter(p)
		for _, id in G.Order do
			local have = G.Kinds[id].have
			if (p:GetAttribute(have) == true) ~= want then
				p:SetAttribute(have, if want then true else nil)
			end
		end
		if not want and mine[p] then
			drop(p) -- (no fighter any more: theirs goes with them)
		end
	end
end

-- The pictures (the hotbar's squares: client UI/ItemView shows ReplicatedStorage.ItemModels.<id>).
local function heliPicture(): Model
	local m = Instance.new("Model")
	local hull = HULL
	local dark = Color3.fromRGB(34, 36, 40)
	local function piece(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = cf
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = m
		return part
	end
	m.PrimaryPart = piece("Cabin", Vector3.new(3, 2.6, 4.4), CFrame.new(), hull)
	piece(
		"Nose",
		Vector3.new(2.6, 1.7, 1.4),
		CFrame.new(0, -0.15, -2.7),
		Color3.fromRGB(126, 176, 204),
		Enum.Material.Glass
	)
	piece("Boom", Vector3.new(0.7, 0.7, 5.4), CFrame.new(0, 0.5, 4.8), hull)
	piece("Fin", Vector3.new(0.25, 1.9, 1), CFrame.new(0, 1.3, 7.1), hull)
	piece("Mast", Vector3.new(0.4, 0.7, 0.4), CFrame.new(0, 1.65, 0), dark)
	for _, turn in { 25, 115 } do
		piece("Blade", Vector3.new(11, 0.12, 0.6), CFrame.new(0, 2.05, 0) * CFrame.Angles(0, math.rad(turn), 0), dark)
	end
	for _, side in { -1, 1 } do
		piece("Skid", Vector3.new(0.25, 0.25, 4.8), CFrame.new(side * 1.5, -1.9, -0.2), dark)
		piece("Strut", Vector3.new(0.2, 0.7, 0.2), CFrame.new(side * 1.5, -1.5, -1.2), dark)
		piece("Strut", Vector3.new(0.2, 0.7, 0.2), CFrame.new(side * 1.5, -1.5, 1), dark)
		piece("Pod", Vector3.new(0.6, 0.6, 2), CFrame.new(side * 1.95, -0.6, -0.6), dark)
	end
	return m
end

local function publish()
	local pics = ReplicatedStorage:FindFirstChild("ItemModels")
	if not pics then
		pics = Instance.new("Folder")
		pics.Name = "ItemModels"
		pics.Parent = ReplicatedStorage
	end
	local build = {
		Car = function(): Model?
			local lib = ServerStorage:FindFirstChild("CreatorStore")
			local cars = lib and lib:FindFirstChild("Cars")
			local tpl = cars and cars:FindFirstChild("FamilyCar")
			return if tpl and tpl:IsA("Model") then tpl:Clone() else nil
		end,
		Moped = function(): Model?
			return MopedLook.build(1)
		end,
		Heli = heliPicture,
	}
	for _, id in G.Order do
		local name = G.Kinds[id].item
		if pics:FindFirstChild(name) then
			continue
		end
		local ok, model = pcall(build[id])
		if not ok or not model then
			warn("[Career/BrawlGarage] no picture of", id, model)
			continue
		end
		model.Name = name
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			elseif d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Light") or d:IsA("ParticleEmitter") then
				d:Destroy()
			end
		end
		model.Parent = pics
	end
end

-- Contract -----------------------------------------------------------------------------------------

function Garage.init(game_: any, _out: any?, context: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	ctx = context
	if not G.On then
		return -- (BRAWL_GARAGE is off, or there's no brawl in this build: nothing here)
	end
	local okP, errP = pcall(publish)
	if not okP then
		warn("[Career/BrawlGarage] pictures:", errP)
	end
	local Grenades = sibling("Grenades")
	if Grenades and typeof(Grenades.onExplode) == "function" then
		Grenades.onExplode(onBlast)
	end
	Players.PlayerRemoving:Connect(function(p)
		drop(p)
		lastAct[p], lastWhat[p], denied[p], lastRocket[p], rocketN[p] = nil, nil, nil, nil, nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < TICK then
			return
		end
		acc = 0
		local ok, err = pcall(tick)
		if not ok then
			warn("[Career/BrawlGarage] tick:", err)
		end
	end)
end

function Garage.start(_out: any?)
	clearAll()
end

function Garage.clear()
	clearAll()
end

function Garage.stop()
	clearAll()
end

function Garage.rebuild(_out: any?)
	clearAll()
end

function Garage.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "BrawlGarage" then
		return nil
	end
	if not G.On or not inited then
		return true
	end
	if value.act == "use" then
		local t = os.clock()
		if t - (lastAct[player] or -99) < G.Gap then
			return true
		end
		lastAct[player] = t
		if typeof(value.id) == "string" and G.Kinds[value.id] then
			use(player, value.id)
		end
	elseif value.act == "rocket" then
		rocket(player, value.aim)
	end
	return true
end

function Garage.onPlayerLeft(player: Player)
	drop(player)
end

-- Studio -------------------------------------------------------------------------------------------

function Garage.debug(d: { [string]: any })
	d.garage = function(player: Player, arg: any): string
		if not G.On then
			return "no garage in this build (shared BrawlGarage's BRAWL_GARAGE is off, or there's no brawl)"
		end
		local words = string.split(string.lower(tostring(arg or "")), " ")
		local what = words[1]
		local function kindOf(word: string?): string?
			for _, id in G.Order do
				if string.lower(id) == word then
					return id
				end
			end
			return nil
		end
		local asKind = kindOf(what)
		if asKind then
			local ok, why = use(player, asKind)
			return if ok then why else "can't: " .. why
		elseif what == "hit" or what == "sit" or what == "push" then
			local kind = kindOf(words[2])
			local m = kind and mine[player] and mine[player][kind]
			if not m or not alive(m) then
				return "you have no such thing standing"
			end
			if what == "push" then
				if not m.car then
					return "only a car or a moped is pushed"
				end
				m.car.push(tonumber(words[3]) or 50)
				return "pushed along its nose"
			end
			if what == "hit" then
				local part = m.model.PrimaryPart or m.model:FindFirstChildWhichIsA("BasePart", true)
				local amount = tonumber(words[3]) or 50
				if not part or not Game.Gun or typeof(Game.Gun.carHit) ~= "function" then
					return "nothing to hit it with"
				end
				Game.Gun.carHit(part, amount, player)
				return string.format(
					"%s took %s: %.0f of %d hp left",
					m.kind,
					tostring(amount),
					hpOf(m),
					G.Kinds[m.kind].Hp
				)
			end
			local seat = math.floor(tonumber(words[3]) or 1)
			if m.car then
				return if m.car.board(player, seat) then "in seat " .. seat else "couldn't sit you there"
			end
			local C = sibling("Chopper")
			return if C and C.seat(m.model, player, seat) then "in seat " .. seat else "couldn't sit you there"
		elseif what == "rocket" then
			local aim: Vector3? = nil
			if words[2] == "rival" then
				local _, _, root = bodyOf(player)
				local best = math.huge
				for _, r in Game.Brawl.rivals(player) do
					local dist = if root then (r.root.Position - root.Position).Magnitude else 0
					if dist < best then
						best, aim = dist, r.root.Position
					end
				end
			end
			local ok, why = rocket(player, aim)
			return if ok then "rocket " .. why else "no rocket: " .. why
		end
		local have = {}
		for _, id in G.Order do
			table.insert(have, id .. "=" .. tostring(player:GetAttribute(G.Kinds[id].have)))
		end
		local lines = {
			string.format(
				"fighter: %s · squares: %s · last: %s · shells lying: %d",
				tostring(fighter(player)),
				table.concat(have, " "),
				lastWhat[player] or "nothing",
				#shells
			),
		}
		for _, id in G.Order do
			local K = G.Kinds[id]
			local m = mine[player] and mine[player][id]
			if m and alive(m) then
				local _, _, root = bodyOf(player)
				local riders = {}
				for _, p in Players:GetPlayers() do
					if aboard(m, p) then
						table.insert(riders, p.Name)
					end
				end
				table.insert(
					lines,
					string.format(
						"%s: %.0f of %d hp (a job's: %s) · %.0f studs off · brought %d times · aboard: %s · run down: %d",
						id,
						hpOf(m),
						K.Hp,
						if K.Regular > 0 then tostring(K.Regular) else "none, it can't be destroyed",
						if root then (placeOf(m) - root.Position).Magnitude else 0,
						m.brought,
						if #riders > 0 then table.concat(riders, ", ") else "nobody",
						m.hits
					)
				)
			else
				table.insert(lines, id .. ": none standing")
			end
		end
		return table.concat(lines, "\n")
	end
end

return Garage
