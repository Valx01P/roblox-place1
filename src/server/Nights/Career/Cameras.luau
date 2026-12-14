-- ModuleScript → Server.Nights.Career.Cameras
-- Security cameras (docs/CAREER.md "P"). Each camera head (house.cameras, tagged "CareerCamera"
-- with attr HouseId; its LookVector is the view axis) sweeps SWEEP degrees either side of that
-- axis and sees RANGE studs in a CONE-degree cone, much less if you're crouched in the dark.
--   In view for SEE_TIME seconds: that building's guards are sent to where you were
--   (Guards.alert). The police station has no guards: its camera tells the officers posted there
--   (K's Cops.cameraAlert(house, pos, player), or Police.cameraAlert, else Cops.alert).
--   It minds its own building's business and nobody else (Residents' kit.suspicion, the one
--   witness rule): whoever's in the building or at its walls, on a guarded place's plot, or at a
--   crime. Someone going by on the road or in a car it looks straight past.
--   A red LED on it blinks (client People), solid while it has someone in view. No screen text.
--   It breaks when shot, batted or axed (client People reports the hit; checked here), hit by a
--   thrown thing, or caught in a blast: it droops, sparks, goes dark and sees nothing more. A
--   broken camera brings the guards to look; they turn hostile only on seeing whoever fired a
--   shot there (Guards).
-- The sweep is a clock: angle = SweepAngle · sin(2π (serverTime − SweepT0) / SweepPeriod) about
-- the world's up, the same sums on every client (which turn the head; the server never moves it).
--
--   Cameras.init(Game, out) · Cameras.start(out?) (heist start: all mended) · clear() / stop()
--   Cameras.breakCamera(part, by?) -> boolean · Cameras.isBroken(part) -> boolean
--   Cameras.onRequest(player, { career = "PHit", part, how = "shot" | "melee" }) -> boolean?
--   Cameras.debug(d)   night debug: cameras [break|fix]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Residents = require(script.Parent.Residents)
local kit = Residents.kit

local Cameras = {}

local TAG = "CareerCamera"
local SWEEP = 40 -- degrees either side
local PERIOD = { 7, 10 } -- seconds for a full sweep there and back
local RANGE = 45
local CONE = 50 -- degrees, all the way across
local SEE_TIME = 1
local REALERT = 3 -- (still in view: the guards hear where you are now, this often)
local BREAK_THROWN = 16 -- studs/s
-- Caught (2026-12-14): the camera chirps twice as it sends for the guards, and again each time it
-- tells them where you are now, so you know which one has you. false: silent, as before.
local CATCH_BEEP = true
local BLAST = 12 -- an explosion this close breaks it

type Cam = {
	part: BasePart,
	house: any?,
	base: CFrame,
	t0: number,
	period: number,
	broken: boolean,
	seen: { [Player]: number },
	lastSeen: { [Player]: number },
	alertAt: number,
	touch: RBXScriptConnection?,
}

local Game: any = nil
local started = false
local map: any = nil
local cams: { Cam } = {}
local byPart: { [BasePart]: Cam } = {}
local rng = Random.new()
local cosHalf = math.cos(math.rad(CONE / 2))

local function headOf(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function ownModel(part: BasePart): { Instance }
	local list: { Instance } = { part }
	local parent = part.Parent
	if parent and parent:IsA("Model") and parent:GetExtentsSize().Magnitude < 9 then
		table.insert(list, parent)
	end
	return list
end

-- Where it looks now.
local function viewDir(c: Cam): Vector3
	local t = workspace:GetServerTimeNow() - c.t0
	local a = math.rad(SWEEP) * math.sin(2 * math.pi * t / c.period)
	return CFrame.fromAxisAngle(Vector3.yAxis, a):VectorToWorldSpace(c.base.LookVector)
end

local function rangeFor(p: Player, at: Vector3): number
	local r = RANGE
	local lightOn = p:GetAttribute("FlashlightOn") == true
	if p:GetAttribute("Crouching") and not lightOn then
		r *= if kit.lit(at) then 0.75 else 0.45
	elseif lightOn then
		r *= 1.15
	end
	return r
end

local function sees(c: Cam, p: Player): Vector3?
	local pr = kit.rootOf(p)
	if not pr or p:GetAttribute("Hidden") or p:GetAttribute("InCutscene") or p:GetAttribute("Status") ~= "Alive" then
		return nil
	end
	local eye = c.base.Position
	local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
	local aim = if head then head.Position else pr.Position
	local off = aim - eye
	local d = off.Magnitude
	if d < 0.5 or d > rangeFor(p, pr.Position) then
		return nil
	end
	if off.Unit:Dot(viewDir(c)) < cosHalf then
		return nil
	end
	-- (Its own building's business only: the header. The station's has no plot to guard, only
	-- the building.)
	local house = c.house
	if house and kit.suspicion(p, pr.Position, house, house.kind ~= "Police") ~= "alarm" then
		return nil
	end
	-- (The station's lobby is the public's, 2026-12-14: a visitor there is none of its camera's
	-- business either. K's Cops.visiting, false wherever the station has no public floor:
	-- Neighborhood/PoliceStation's STATION_LOBBY_SAFE.)
	if house and house.kind == "Police" then
		local cops = kit.part("Cops")
		if cops and type(cops.visiting) == "function" and cops.visiting(p, pr.Position) == true then
			return nil
		end
	end
	-- (C, phase 2d: a smoke bomb's cloud in the way, or round either end, blinds it)
	local smoke = kit.part("Grenades")
	if smoke and type(smoke.smokeBetween) == "function" then
		local ok, blind = pcall(smoke.smokeBetween, eye, aim)
		if ok and blind then
			return nil
		end
	end
	local extra = ownModel(c.part)
	local car = kit.vehicleOf(p)
	if car then
		table.insert(extra, car)
	end
	return if kit.clearLine(eye, aim, extra) then pr.Position else nil
end

-- Somebody's seen: the building's guards, or the station's officers.
local function alert(c: Cam, p: Player, pos: Vector3)
	if CATCH_BEEP then
		for i = 0, 1 do
			task.delay(i * 0.18, function()
				if c.part.Parent and not c.broken then
					kit.sfx("CareerKeyBeep", c.part, {
						Volume = 1,
						PlaybackSpeed = 1.5,
						RollOffMinDistance = 10,
						RollOffMaxDistance = 80,
					})
				end
			end)
		end
	end
	local house = c.house
	if not house then
		return
	end
	local guards = kit.part("Guards")
	local sent = 0
	if guards and type(guards.alert) == "function" then
		local ok, n = pcall(guards.alert, house, pos, p, "camera")
		sent = if ok and type(n) == "number" then n else 0
	end
	if sent > 0 or house.kind ~= "Police" then
		return
	end
	local cops = kit.part("Cops")
	local police = kit.part("Police")
	local fn = (cops and cops.cameraAlert) or (police and police.cameraAlert)
	if type(fn) == "function" then
		pcall(fn, house, pos, p)
	elseif cops and type(cops.alert) == "function" then
		pcall(cops.alert, pos, p)
	end
end

local function setSpotting(c: Cam, on: boolean)
	if c.part:GetAttribute("Spotting") ~= on then
		c.part:SetAttribute("Spotting", on)
	end
end

function Cameras.breakCamera(part: Instance, by: Player?): boolean
	local head = headOf(part)
	local c = head and byPart[head]
	if not c or c.broken then
		return false
	end
	c.broken = true
	setSpotting(c, false)
	c.part:SetAttribute("Broken", true)
	table.clear(c.seen)
	local pos = c.part.Position
	kit.sfx(
		"CareerSpark",
		c.part,
		{ Volume = 0.8, PlaybackSpeed = 1.1, RollOffMinDistance = 4, RollOffMaxDistance = 60 }
	)
	kit.sfx("CareerGlass" .. rng:NextInteger(1, 3), c.part, {
		Volume = 0.45,
		PlaybackSpeed = 1.7,
		RollOffMinDistance = 3,
		RollOffMaxDistance = 45,
	})
	if Game and Game.Noise then
		Game.Noise.emit(pos, 24, "Glass", by)
	end
	if c.house then
		local guards = kit.part("Guards")
		if guards and type(guards.alert) == "function" then
			pcall(guards.alert, c.house, pos, nil, "broken")
		end
	end
	return true
end

function Cameras.isBroken(part: Instance): boolean
	local head = headOf(part)
	local c = head and byPart[head]
	return c ~= nil and c.broken
end

-- A client's shot or swing hit a camera (client People: server/Gun only tells clients where its
-- bullets land). Checked: a shot just fired with a line to it, or a bat / axe within reach.
function Cameras.onRequest(player: Player, value: any): boolean?
	if type(value) ~= "table" or value.career ~= "PHit" then
		return nil
	end
	local part = value.part
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or not CollectionService:HasTag(part, TAG) then
		return nil -- (not a camera: Party's, maybe)
	end
	local how = if value.how == "melee" then "melee" else "shot"
	if kit.validHit(player, part, how) then
		Cameras.breakCamera(part, player)
	end
	return true
end

-- Heist start / end -----------------------------------------------------------------------------------

local function houseFor(part: BasePart): any?
	local id = part:GetAttribute("HouseId")
	if id ~= nil then
		local h = kit.houseById(id)
		if h then
			return h
		end
	end
	for _, house in (map and map.Houses) or {} do
		for _, cam in (if type(house.cameras) == "table" then house.cameras else {}) :: { any } do
			if typeof(cam) == "Instance" and headOf(cam) == part then
				return house
			end
		end
	end
	return Residents.houseAt(part.Position)
end

local function addCam(inst: Instance)
	local part = headOf(inst)
	if not part or byPart[part] then
		return
	end
	local c: Cam = {
		part = part,
		house = houseFor(part),
		base = part.CFrame,
		t0 = workspace:GetServerTimeNow() - rng:NextNumber(0, 10),
		period = rng:NextNumber(PERIOD[1], PERIOD[2]),
		broken = false,
		seen = {},
		lastSeen = {},
		alertAt = -100,
		touch = nil,
	}
	byPart[part] = c
	table.insert(cams, c)
	part:SetAttribute("SweepBase", c.base)
	part:SetAttribute("SweepT0", c.t0)
	part:SetAttribute("SweepPeriod", c.period)
	part:SetAttribute("SweepAngle", SWEEP)
	part:SetAttribute("Broken", false)
	part:SetAttribute("Spotting", false)
	if not CollectionService:HasTag(part, TAG) then
		CollectionService:AddTag(part, TAG) -- (the client finds it by the tag)
	end
	part.CanTouch = true
	c.touch = part.Touched:Connect(function(hit)
		if c.broken then
			return
		end
		local speed, by = kit.thrown(hit)
		if speed and speed >= BREAK_THROWN then
			Cameras.breakCamera(part, by)
		end
	end)
end

function Cameras.start(out: any?)
	if out then
		map = out
	end
	Cameras.clear()
	for _, house in (map and map.Houses) or {} do
		for _, cam in (if type(house.cameras) == "table" then house.cameras else {}) :: { any } do
			if typeof(cam) == "Instance" then
				addCam(cam)
			end
		end
	end
	for _, inst in CollectionService:GetTagged(TAG) do
		if inst:IsDescendantOf(workspace) then
			addCam(inst)
		end
	end
end

function Cameras.clear()
	for _, c in cams do
		if c.touch then
			c.touch:Disconnect()
		end
		if c.part.Parent then
			c.part:SetAttribute("Broken", false) -- (mended for next time)
			c.part:SetAttribute("Spotting", false)
		end
	end
	table.clear(cams)
	table.clear(byPart)
end

function Cameras.stop()
	Cameras.clear()
end

function Cameras.describe(): string
	if #cams == 0 then
		return "no cameras"
	end
	local broken, watching = 0, 0
	local byHouse: { [string]: number } = {}
	for _, c in cams do
		if c.broken then
			broken += 1
		elseif c.part:GetAttribute("Spotting") then
			watching += 1
		end
		local id = if c.house then tostring(c.house.id) else "?"
		byHouse[id] = (byHouse[id] or 0) + 1
	end
	local parts = {}
	for id, n in byHouse do
		table.insert(parts, id .. "×" .. n)
	end
	table.sort(parts)
	return string.format(
		"%d cameras (%s) · %d broken · %d seeing someone",
		#cams,
		table.concat(parts, ", "),
		broken,
		watching
	)
end

-- Night debug: `career cameras` lists them; `break` breaks the one nearest you; `fix` mends all.
function Cameras.debug(d: { [string]: any })
	d.cameras = function(player: Player?, arg: any): string
		local a = string.lower(tostring(arg or ""))
		if a == "fix" then
			Cameras.start()
			return "mended: " .. Cameras.describe()
		end
		if a == "break" and player then
			local r = kit.rootOf(player) or (player.Character and player.Character.PrimaryPart)
			local best, bestD = nil, math.huge
			for _, c in cams do
				local dd = if r then (c.part.Position - r.Position).Magnitude else 0
				if not c.broken and dd < bestD then
					best, bestD = c, dd
				end
			end
			if not best then
				return "no working camera"
			end
			Cameras.breakCamera(best.part, player)
			return string.format("broke the camera %.0f studs away", bestD)
		end
		return Cameras.describe()
	end
end

function Cameras.init(a: any, b: any?)
	if b ~= nil then
		Game, map = a, b
	elseif type(a) == "table" and a.Houses ~= nil then
		map = a
	else
		Game = a
	end
	if started then
		return
	end
	started = true
	if Game and Game.Noise then
		Game.Noise.listen(function(pos: Vector3, _radius: number, kind: string, source: Player?)
			if kind ~= "Explosion" then
				return
			end
			for _, c in cams do
				if not c.broken and (c.part.Position - pos).Magnitude <= BLAST then
					Cameras.breakCamera(c.part, source)
				end
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		for _, c in cams do
			c.seen[p] = nil
			c.lastSeen[p] = nil
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.15 or #cams == 0 then
			return
		end
		local step = acc
		acc = 0
		local t = os.clock()
		local people = kit.survivors()
		for _, c in cams do
			if c.broken or not c.part.Parent then
				continue
			end
			local ok, err = pcall(function()
				local any = false
				for _, p in people do
					local pr = kit.rootOf(p)
					if not pr or (pr.Position - c.base.Position).Magnitude > RANGE * 1.2 then
						c.seen[p] = nil
						continue
					end
					local at = sees(c, p)
					if at then
						any = true
						c.seen[p] = (c.seen[p] or 0) + step
						c.lastSeen[p] = t
						if c.seen[p] >= SEE_TIME and t - c.alertAt >= REALERT then
							c.alertAt = t
							alert(c, p, at)
						end
					elseif t - (c.lastSeen[p] or -10) > 0.6 then
						c.seen[p] = nil
					end
				end
				setSpotting(c, any)
			end)
			if not ok then
				warn("[Cameras]", err)
			end
		end
	end)
end

return Cameras
