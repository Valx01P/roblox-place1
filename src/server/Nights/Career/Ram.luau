-- ModuleScript → Server.Nights.Career.Ram
-- What a car does to what it's driven into (docs/CAREER.md; 2026-12-13, the lead: "hitting light
-- poles or mail boxes with a car should break them and remove the light source", "when i drive a
-- car into any building, it should break it the part of the building it smashed in", "if i ram a
-- car into the gas pumps of a gas station of course it should explode"). FreeCar asks, of every
-- solid part its body meets at 6 mph or more (FreeCar.onKnock; any FreeCar: the job's, a stolen
-- one, a police car driven off, one rolling on with nobody at the wheel), and this answers, by the
-- first of these that fits. Numbers: Shared.Vehicles.Wreck.Knock. Whose doing: the driver, or
-- whoever jumped out of it (FreeCar's driverOf).
--   • Street furniture: a street lamp, a park lamp, a landmark's lamp post ("Lamp"), a yard's
--     mailbox ("Mailbox"), a street sign, a crossing sign, a For Sale board ("Sign"), a trash can
--     ("Bin"). The town's builders put each in one Model tagged "CareerBreakProp", attr Prop its
--     kind (Neighborhood/Parts.breakable). Standing as built, on a job, met at Knock.Speed or
--     more: it's knocked down. The whole prop is welded into one piece, let go and thrown ahead
--     of the car and to the side it was on, toppling the way the car's going: debris on real
--     physics (the server's), anchored where it lies once it's come to rest (REST_AFTER s in,
--     under REST_SPEED) or after SETTLE s; at most LOOSE_MAX props in the air at once (the oldest
--     is settled early: anchored if it's about down, else hidden), and one fallen out of the
--     world is hidden. Every car drives through what's down (FreeCar.through). The car pays
--     Knock[kind]: a share of its speed and a little wear, a lamp post much the most; it's never
--     a crash into something solid, so it can't blow the car.
--     A lamp's light goes with it for the night: every Light in it off, its neon lens dark glass,
--     its head off the town's list of lit spots (out.StreetLights) and marked Dead (client
--     Career/World: no flicker, no buzz; nothing else ever switches a street lamp).
--     Whole again: a new town's built after every heist; one that's kept gets every prop put back
--     as it stood at 7 AM and at the next job's start (after Demolish, which may have moved the
--     debris since).
--   • A fuel pump (Career/Pumps, tag "CareerPump"): met at Knock.Pump or more it goes up there
--     and then (Pumps.blow: the shot-out pump's blast, the forecourt after it), and the car,
--     which it doesn't give way to, takes the blast as any car takes one (Career/Wrecks).
--   • A car that's no FreeCar and has hp of its own: a police car that's still the police's (tag
--     "CareerPoliceCar": server/Gun's carHit, what a weapon's reaches it by) and a rusty old one
--     (Career/Wrecks.hurtOld). Hit at Car.CrashSpeed or more against it, it takes a crash's wear
--     for how hard, Knock.RamMin at the least, once in COP_GAP s a car; out of hp it goes up by
--     its own rules, and the car that hit it takes that blast as any. It's a wall to that car,
--     as ever. (Car against car, both FreeCars, is FreeCar's own: resolvePairs.)
--   • A building (what Career/Demolish calls one: the town's houses and landmarks, their fences,
--     porches and garages with them): met at Knock.Wall or more against the face, the part it
--     met breaks: Demolish.blast, a bite (no blast), centred Knock.Back behind where the body met
--     it at the body's middle height so the pieces go in ahead of the car, the car's half width +
--     Knock.Reach round, Knock.Parts pieces at the most, flung Knock.Force as hard as a fireball
--     flings them, all three growing with the speed up to Knock.WallFast. If the part the car met
--     came loose the car goes on through it with Knock.WallSlow of its speed gone and a crash's
--     wear for how hard it went in, and it's no crash into something solid. If it stayed (a
--     foundation, a safe, a steel door, boards: what Demolish never moves), it's a wall, and the
--     crash rules stand, going up at speed included. One hit is one bite's worth of pieces:
--     what's still in the body's way gets up to Knock.Bites bites out of the same count, at no
--     more cost; then nothing for Knock.Again s from the first (a car grinding on into a house
--     chews it a bite at a time). A building's piece that's loose already (in the air, coming
--     down) is no wall to a car at all.
--   Debug: `night prop` (how many of each kind, whole and down, and the nearest) · `night prop
--   break` (the nearest one standing goes down, thrown the way you face; on a job) · `night ram`
--   (the last wall a car broke: how fast, how many pieces, how fast it came out) · `night ram hp
--   [percent]` (the nearest car you're not in: that much hp left, 5 if not said) · `night ram
--   pump` (the nearest whole pump, as if a car had hit it; on a job).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Net)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)

local Ram = {}

local K = Vehicles.Wreck.Knock
local TAG = "CareerBreakProp" -- (Neighborhood/Parts.PROP_TAG)
local LAMP_TAG = "CareerStreetLight" -- a street lamp's head (out.StreetLights; client Career/World)
local PUMP_TAG = "CareerPump" -- (Career/Pumps)
local COP_TAG = "CareerPoliceCar" -- (Career/Police.TAG)
local LOOSE_MAX = 12 -- props in the air at once
local NEAR_REST = 4 -- studs/s: past LOOSE_MAX, one this slow is anchored where it is, a faster one hidden
local SETTLE = 8 -- seconds: whatever's still loose is anchored where it is
local REST_AFTER = 1.2 -- seconds in before one at rest counts as down
local REST_SPEED = 0.8 -- studs/s (and that many radians a second)
local TICK = 0.25
local MAX_FLING = 70 -- studs/s, at the most
local COP_GAP = 0.5 -- s between two hits on police cars by one car
local DARK = Color3.fromRGB(38, 36, 34) -- a dead lamp's lens
-- How each kind's thrown: `carry` of the car's speed along its way, `up` studs/s (and upPer more
-- a stud/s of the car's), toppling at `spin` rad/s. (A lamp post is heavy: it goes over ahead of
-- the bonnet. A bin's kicked down the road.)
local FLING = {
	Lamp = { carry = 0.9, up = 5, upPer = 0.05, spin = 2.2 },
	Mailbox = { carry = 1.1, up = 11, upPer = 0.12, spin = 6 },
	Sign = { carry = 1.0, up = 9, upPer = 0.1, spin = 5 },
	Bin = { carry = 1.25, up = 13, upPer = 0.15, spin = 7 },
}
-- How it sounds, where it stood: { sound, volume, speed } each (sounds the game has).
local CRUNCH: { [string]: { { any } } } = {
	Lamp = { { "CareerSafeBlown", 0.9, 0.85 }, { "CareerGlass2", 0.5, 1.15 } },
	Mailbox = { { "CareerDoorBreak", 0.7, 1.3 }, { "CareerClank", 0.6, 0.8 } },
	Sign = { { "CareerClank", 0.9, 0.7 } },
	Bin = { { "Locker", 0.6, 1.25 } },
}

type Saved = {
	cf: CFrame,
	anchored: boolean,
	collide: boolean,
	touch: boolean,
	query: boolean,
	color: Color3,
	material: Enum.Material,
	transparency: number,
}
type Prop = {
	model: Model,
	kind: string,
	main: BasePart, -- its biggest solid part: what the rest is welded to
	home: CFrame, -- where that stood, as built
	state: string, -- "whole" | "loose" | "down" | "gone" (hidden)
	t0: number,
	saved: { [BasePart]: Saved }?,
	lights: { [Light]: boolean }?,
	welds: { Instance }?,
	heads: { BasePart }?, -- its lamp heads, off `lit` while it's down
	lit: { BasePart }?, -- (out.StreetLights as it was then: the list they go back on)
}
-- One hit on a building, a car: when its first bite was, how hard (0 at Knock.Wall .. 1 at
-- WallFast), the pieces left of it, the bites taken, and whether the car's paid for it.
type Hit = { t: number, k: number, left: number, bites: number, paid: boolean }

local Game: any = nil
local out: any = nil
local ctx: any = nil
local FreeCar: any = nil
local inited = false
local gs = Net.gameState()
local rng = Random.new()
local props: { [Model]: Prop } = {}
local propOf: { [BasePart]: Prop } = {}
local loose: { Prop } = {} -- in the air, oldest first
local passed: { BasePart } = {} -- a building's parts cars were let through (till it's put back)
local hits: { [Model]: Hit } = setmetatable({}, { __mode = "k" }) :: any
local carAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- (hitCar: when it last hit one)
local lit: { [Model]: boolean } = {} -- pumps about to go (this frame)
local plain: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- (onKnock: just a wall)
local town: { houses: Instance?, marks: Instance? } = {}
local last: { [string]: any }? = nil -- (the last wall broken: `night ram`)
local acc = 0

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function groundY(): number
	local g = out and out.Ground
	return if typeof(g) == "number" then g else 2
end

local function lerp(range: { number }, k: number): number
	return range[1] + (range[2] - range[1]) * k
end

-- A crash's wear for going in at `into` (FreeCar's crashDamage).
local function crashWear(into: number): number
	local W = Vehicles.Wreck
	return math.max(0, into - W.CrashFree) * W.CrashMult
end

-- The Model tagged `tag` that `part` is in, if any.
local function tagged(part: Instance, tag: string): Model?
	local x = part.Parent
	while x and x ~= workspace do
		if x:IsA("Model") and CollectionService:HasTag(x, tag) then
			return x
		end
		x = x.Parent
	end
	return nil
end

-- Street furniture ---------------------------------------------------------------------------------

-- What's known of `model` (a tagged prop): taken as it stands, so only of one that stands as built
-- (start() takes them all, after everything's been put back).
local function know(model: Model): Prop?
	local known = props[model]
	if known then
		return known
	end
	local parts: { BasePart } = {}
	local main: BasePart? = nil
	local best = -1
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if not d.Anchored then
				return nil -- (torn loose already: Demolish's)
			end
			table.insert(parts, d)
			local vol = d.Size.X * d.Size.Y * d.Size.Z * (if d.CanCollide then 1 else 0.001)
			if vol > best then
				main, best = d, vol
			end
		elseif d.Name == "DemolishWeld" then
			return nil
		end
	end
	if not main then
		return nil
	end
	local kind = model:GetAttribute("Prop")
	local p: Prop = {
		model = model,
		kind = if typeof(kind) == "string" and K[kind] then kind else "Sign",
		main = main,
		home = main.CFrame,
		state = "whole",
		t0 = 0,
	}
	props[model] = p
	for _, part in parts do
		propOf[part] = p
	end
	return p
end

-- Standing where it was built (not one a blast has moved, or put down somewhere else).
local function standing(p: Prop): boolean
	local m = p.main
	return p.state == "whole"
		and m.Parent ~= nil
		and m.Anchored
		and (m.Position - p.home.Position).Magnitude < 0.1
		and m.CFrame.UpVector:Dot(p.home.UpVector) > 0.999
end

local function forget()
	table.clear(props)
	table.clear(propOf)
	table.clear(loose)
	table.clear(passed)
	table.clear(lit)
	table.clear(plain)
	last = nil
end

-- Every prop out there, as it stands.
local function scan()
	table.clear(props)
	table.clear(propOf)
	for _, m in CollectionService:GetTagged(TAG) do
		if m:IsA("Model") and m:IsDescendantOf(workspace) then
			know(m)
		end
	end
end

-- Down for good where it is (`hide`: gone from sight too, one still flying or out of the world).
local function settle(p: Prop, hide: boolean)
	local i = table.find(loose, p)
	if i then
		table.remove(loose, i)
	end
	p.state = if hide then "gone" else "down"
	for part in p.saved or {} do
		if part.Parent then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
			part.Anchored = true
			if hide then
				part.Transparency = 1
				part.CanCollide = false
				part.CanQuery = false
			end
		end
	end
end

local function resting(p: Prop, now: number, speed: number): boolean
	local m = p.main
	return now - p.t0 > REST_AFTER
		and m.AssemblyLinearVelocity.Magnitude < speed
		and m.AssemblyAngularVelocity.Magnitude < speed
end

-- `p` goes down: hit `at` by something going `vel` (flat), which was at `from`. Its light's out, it's
-- one loose piece, and it's thrown.
local function knockDown(p: Prop, vel: Vector3, at: Vector3, from: Vector3)
	local model = p.model
	local main = p.main
	local saved: { [BasePart]: Saved } = {}
	local lights: { [Light]: boolean } = {}
	local heads: { BasePart } = {}
	local welds: { Instance } = {}
	p.state = "loose"
	p.t0 = os.clock()
	model:SetAttribute("Broken", true)
	-- (The heads first: the client stops stuttering a lamp at its Dead, before its lens goes dark.)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and CollectionService:HasTag(d, LAMP_TAG) then
			d:SetAttribute("Dead", true)
			table.insert(heads, d)
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Light") then
			lights[d] = d.Enabled
			d.Enabled = false
		elseif d:IsA("BasePart") then
			saved[d] = {
				cf = d.CFrame,
				anchored = d.Anchored,
				collide = d.CanCollide,
				touch = d.CanTouch,
				query = d.CanQuery,
				color = d.Color,
				material = d.Material,
				transparency = d.Transparency,
			}
			if d.Material == Enum.Material.Neon then
				d.Material = Enum.Material.Glass
				d.Color = DARK
			end
			d.CanTouch = false
			if d ~= main then
				local w = Instance.new("WeldConstraint")
				w.Name = "RamWeld"
				w.Part0 = main
				w.Part1 = d
				w.Parent = d
				table.insert(welds, w)
			end
		end
	end
	p.saved, p.lights, p.welds = saved, lights, welds
	-- No lit spot here any more (Creatures reads the list as it is).
	local list = out and out.StreetLights
	if #heads > 0 and typeof(list) == "table" then
		for _, h in heads do
			local i = table.find(list, h)
			if i then
				table.remove(list, i)
			end
		end
		p.heads, p.lit = heads, list
	end
	for part in saved do
		part.Anchored = false
	end
	main.CanCollide = true
	pcall(function()
		main:SetNetworkOwner(nil)
	end)
	if FreeCar and typeof(FreeCar.through) == "function" then
		pcall(FreeCar.through, model, true)
	end
	-- Ahead of what hit it and off to the side it stood on, up, and over the way that's going.
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local speed = flat.Magnitude
	local dir = if speed > 0.1 then flat.Unit else Vector3.zAxis
	local right = dir:Cross(Vector3.yAxis)
	local side = math.clamp((p.home.Position - from):Dot(right) / 3, -1, 1)
	local f = FLING[p.kind] or FLING.Sign
	local k = rng:NextNumber(0.85, 1.15)
	local v = dir * math.min(speed * f.carry * k, MAX_FLING) + right * (side * math.min(speed, 40) * 0.3)
	main.AssemblyLinearVelocity = v + Vector3.new(0, f.up + math.min(speed, 60) * f.upPer, 0)
	-- (About up × dir: its top goes the car's way. And a little about itself.)
	main.AssemblyAngularVelocity = right * -(f.spin * k) + Vector3.new(0, rng:NextNumber(-1, 1) * f.spin * 0.4, 0)
	for _, s in CRUNCH[p.kind] or CRUNCH.Sign do
		Net.Event:FireAllClients("Sfx", s[1], at, {
			Volume = s[2] * math.clamp(0.6 + speed / 60, 0.6, 1.2),
			PlaybackSpeed = s[3] * rng:NextNumber(0.94, 1.06),
			RollOffMinDistance = 12,
			RollOffMaxDistance = 220,
		})
	end
	table.insert(loose, p)
	local now = os.clock()
	while #loose > LOOSE_MAX do
		local old = loose[1]
		settle(old, not old.main.Parent or not resting(old, now, NEAR_REST))
	end
end

local function step(dt: number)
	acc += dt
	if acc < TICK or #loose == 0 then
		return
	end
	acc = 0
	local now = os.clock()
	local floor = groundY() - 80
	for i = #loose, 1, -1 do
		local p = loose[i]
		local m = p.main
		if not m.Parent then
			table.remove(loose, i)
			p.state = "gone"
		elseif m.Position.Y < floor then
			settle(p, true) -- (out of the world)
		elseif now - p.t0 > SETTLE or resting(p, now, REST_SPEED) then
			settle(p, false)
		end
	end
end

-- Every prop back as it stood and lit (a town that's kept), and cars meet what they were let
-- through again.
local function restore()
	for _, p in props do
		local saved = p.saved
		if not saved then
			continue
		end
		for _, w in p.welds or {} do
			w:Destroy()
		end
		for part, s in saved do
			if part.Parent then
				part.Anchored = true
				part.AssemblyLinearVelocity = Vector3.zero
				part.AssemblyAngularVelocity = Vector3.zero
				part.CFrame = s.cf
				part.Anchored = s.anchored
				part.CanCollide = s.collide
				part.CanTouch = s.touch
				part.CanQuery = s.query
				part.Color = s.color
				part.Material = s.material
				part.Transparency = s.transparency
			end
		end
		for l, on in p.lights or {} do
			if l.Parent then
				l.Enabled = on
			end
		end
		local list = p.lit
		for _, h in p.heads or {} do
			if h.Parent then
				h:SetAttribute("Dead", nil)
				if list and not table.find(list, h) then
					table.insert(list, h)
				end
			end
		end
		p.saved, p.lights, p.welds, p.heads, p.lit = nil, nil, nil, nil, nil
		p.state = "whole"
		if p.model.Parent then
			p.model:SetAttribute("Broken", nil)
			if FreeCar and typeof(FreeCar.through) == "function" then
				pcall(FreeCar.through, p.model, false)
			end
		end
	end
	table.clear(loose)
	for _, part in passed do
		if part.Parent and FreeCar and typeof(FreeCar.through) == "function" then
			pcall(FreeCar.through, part, false)
		end
	end
	table.clear(passed)
	table.clear(lit)
	table.clear(plain)
	last = nil
end

-- Pumps and police cars ------------------------------------------------------------------------------

-- `pump` goes up, `by`'s doing (a car into it): next thing this frame, not in the middle of the
-- car's own step (its blast is the car's to take too).
local function blowPump(pump: Model, by: Player?)
	if lit[pump] or pump:GetAttribute("Blown") == true then
		return
	end
	lit[pump] = true
	task.defer(function()
		lit[pump] = nil
		local Pumps = sibling("Pumps")
		if Pumps and typeof(Pumps.blow) == "function" and pump.Parent then
			local ok, err = pcall(Pumps.blow, pump, by)
			if not ok then
				warn("[Career/Ram] a pump's blast failed:", err)
			end
		end
	end)
end

-- A car that's no FreeCar hit by `car` going `into` against it: a crash's wear, for its own hp to
-- take, `give`'s to hand it (next thing this frame: what goes up isn't the middle of the car's
-- step). Not under a crash's speed, and once in COP_GAP a car.
local function hitCar(car: Model, into: number, give: (amount: number) -> ())
	local now = os.clock()
	if into < Vehicles.Car.CrashSpeed or now - (carAt[car] or 0) < COP_GAP then
		return
	end
	carAt[car] = now
	task.defer(give, math.max(crashWear(into), K.RamMin))
end

-- (server/Gun: what a weapon's reaches a police car by, Cops' carTarget.)
local function gun(): any
	local Gun = Game and Game.Gun
	if not Gun then
		local ok, g = pcall(require, ServerScriptService.Server.Gun)
		Gun = if ok and typeof(g) == "table" then g else nil
	end
	return Gun
end

-- Buildings ------------------------------------------------------------------------------------------

-- One of the town's buildings' (Demolish's: Neighborhood.Houses and Landmarks)?
local function inBuilding(part: BasePart): boolean
	local houses, marks = town.houses, town.marks
	if not (houses and houses.Parent) or not (marks and marks.Parent) then
		local root = ctx and ctx.root
		local hood = root and root:FindFirstChild("Neighborhood")
		houses = hood and hood:FindFirstChild("Houses")
		marks = root and root:FindFirstChild("Landmarks")
		town.houses, town.marks = houses, marks
	end
	return (houses ~= nil and part:IsDescendantOf(houses)) or (marks ~= nil and part:IsDescendantOf(marks))
end

-- `car` into a building's `part`, met `at`, `into` against its face: Demolish's bite, where the
-- body met it, and the car's through. "Like going through butter and i can go in one way and out
-- the other" (the lead, 2026-12-13): going K.Wall or more, nothing of a building stops a car. What
-- the bite took is debris; what it left standing in the car's way (the bite's had its share, or
-- it's something Demolish leaves be: a floor's edge, a settled heap) is passed through all the
-- same, and solid again once the car's clear of it (solidLater). It costs K.WallSlow of the speed
-- and K.WallWear hp a hit, once. What FreeCar's told (onKnock's): nil, it stays a wall (too slow).
local function solidLater(part: BasePart, car: Model)
	local function check(tries: number)
		if not part.Parent or not part.Anchored or not part.CanCollide then
			return -- (it went after all: debris, and FreeCar's own business)
		end
		local near = car.Parent ~= nil
			and (car:GetPivot().Position - part.Position).Magnitude < K.GhostClear + part.Size.Magnitude / 2
		if near and tries < 30 then
			task.delay(K.Ghost, check, tries + 1)
			return
		end
		if FreeCar and typeof(FreeCar.through) == "function" then
			pcall(FreeCar.through, part, false)
		end
	end
	task.delay(K.Ghost, check, 1)
end

local function ramWall(
	part: BasePart,
	car: Model,
	vel: Vector3,
	at: Vector3,
	into: number,
	by: Player?
): (number?, number?, number?, boolean?)
	local Demolish = sibling("Demolish")
	if not Demolish or typeof(Demolish.blast) ~= "function" then
		return nil
	end
	if into < K.WallInto then
		-- A face that looks up (FreeCar gives those 0: the floor it's landing on) or one it's only
		-- sliding along: as ever. Let through, a ground floor would be no ground to its wheels.
		return nil
	end
	local now = os.clock()
	local speed = vel.Magnitude
	local h = hits[car]
	if not h or now - h.t >= K.Again then
		if speed < K.Wall then
			return nil -- (at a crawl a wall's a wall: parking against one, nosing up to a door)
		end
		-- A new hit: so many pieces, so far round and flung so hard, by how fast it's going.
		local k = math.clamp((speed - K.Wall) / (K.WallFast - K.Wall), 0, 1)
		h = { t = now, k = k, left = math.floor(lerp(K.Parts, k) + 0.5), bites = 0, paid = false }
		hits[car] = h
		last = { car = car.Name, speed = speed, into = into, parts = 0, bites = 0, paid = false }
	end
	local l = last
	if h.bites < K.Bites and h.left > 0 then
		-- (The body's box: how wide it is, and its middle's height, where the bite's centred.)
		local box, size = car:GetBoundingBox()
		local dir = if speed > 0.1 then vel.Unit else Vector3.zAxis
		local pos = Vector3.new(at.X, box.Position.Y, at.Z) - dir * K.Back
		h.bites += 1
		local ok, n = pcall(Demolish.blast, pos, by, {
			bite = true,
			radius = size.X / 2 + lerp(K.Reach, h.k),
			cap = h.left,
			force = lerp(K.Force, h.k),
		})
		if not ok then
			warn("[Career/Ram] a bite failed:", n)
			n = 0
		end
		n = if typeof(n) == "number" then n else 0
		h.left -= n
		if l then
			l.parts += n
			l.bites = h.bites
		end
	end
	-- (The part it met: loose, hidden, off its hinges or broken glass now, or still there. Through
	-- it either way; one still there is a wall again when the car's gone.)
	table.insert(passed, part)
	if part.Parent and part.Anchored and part.CanCollide then
		solidLater(part, car)
	end
	if h.paid then
		return 0, 0, nil
	end
	h.paid = true
	if l then
		l.paid, l.after, l.hp = true, speed * (1 - K.WallSlow), K.WallWear
	end
	-- (Heard and felt as the crash it is when it went in hard; a knock when it only clipped it.
	-- true: a wall. A runaway going fast enough to blow still does: FreeCar's knock.)
	return K.WallSlow, K.WallWear, if into >= K.WallFelt then into else nil, true
end

-- FreeCar's question (onKnock): `part`, solid, in the way of `car` going `vel` (flat), met `at`,
-- `into` against its face; `by`'s doing.
local function onKnock(
	part: BasePart,
	car: Model,
	vel: Vector3,
	at: Vector3,
	into: number,
	by: Player?
): (number?, number?, number?, boolean?)
	if plain[part] then
		return nil
	end
	local speed = vel.Magnitude
	local p = propOf[part]
	local ours = p ~= nil
	if not p then
		local model = tagged(part, TAG)
		ours = model ~= nil
		p = if model then know(model) else nil
	end
	if p then
		if p.state ~= "whole" then
			return 0, 0, nil -- (down already: driven through)
		elseif standing(p) then
			if speed < K.Speed or not heist() then
				return nil
			end
			knockDown(p, vel, at, car:GetPivot().Position)
			local cost = K[p.kind]
			return cost.slow, cost.hp + speed * cost.perSpeed, if p.kind == "Lamp" then speed * 0.6 else nil
		end
		-- (One a blast has thrown about: a building's loose piece, or what's left of one, below.)
	end
	-- (Glass is FreeCar's own, as it's always been: a pane it's going to break it breaks before
	-- its body gets there, onSmash, and one it doesn't is a wall.)
	if part:GetAttribute("CarSmash") or CollectionService:HasTag(part, "CareerWindow") then
		return nil
	end
	local pump = tagged(part, PUMP_TAG)
	if pump then
		if speed >= K.Pump and heist() then
			blowPump(pump, by)
		end
		return nil
	end
	if tagged(part, COP_TAG) then
		local Gun = gun()
		if Gun and typeof(Gun.carHit) == "function" then
			hitCar(car, into, function(amount: number)
				Gun.carHit(part, amount, by)
			end)
		end
		return nil
	end
	local Wrecks = sibling("Wrecks")
	if Wrecks and typeof(Wrecks.oldCar) == "function" and typeof(Wrecks.hurtOld) == "function" then
		if (Wrecks.oldCar(part)) ~= nil then
			hitCar(car, into, function(amount: number)
				Wrecks.hurtOld(part, amount, by)
			end)
			return nil
		end
	end
	if not inBuilding(part) then
		if not ours then
			plain[part] = true -- (a rock, a tree, a kerb: nothing of anybody's, and not asked again)
		end
		return nil
	elseif not heist() then
		return nil
	end
	if not part.Anchored then
		table.insert(passed, part)
		return 0, 0, nil -- (a piece in the air, or coming down: no wall)
	end
	return ramWall(part, car, vel, at, into, by)
end

-- Hooks ----------------------------------------------------------------------------------------------

function Ram.init(game_: any, out_: any?, ctx_: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	out = out_
	ctx = ctx_
	RunService.Heartbeat:Connect(step)
	local ok, fc = pcall(require, ServerScriptService.Server.Vehicles.FreeCar)
	if not ok or typeof(fc) ~= "table" or typeof(fc.onKnock) ~= "function" then
		warn("[Career/Ram] no FreeCar.onKnock: cars break nothing")
		return
	end
	FreeCar = fc
	FreeCar.onKnock(onKnock)
end

-- A job's start: the town as built, and every prop in it taken as it stands.
function Ram.start(_out: any?)
	restore()
	scan()
end

-- 7 AM and a session's end (twice is fine), and before the town's torn down for the next.
function Ram.clear()
	restore()
end

-- A new town: the old one's props went with it.
function Ram.rebuild(_out: any?)
	forget()
	town.houses, town.marks = nil, nil
end

-- Studio helpers -------------------------------------------------------------------------------------

function Ram.debug(d: { [string]: any })
	local function rootOf(player: Player): BasePart?
		local c = player.Character
		return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	-- `night prop`: every kind's count, standing and down, and the nearest · `night prop break`:
	-- the nearest one standing goes down as if a car doing 30 studs/s had come from behind you.
	d.prop = function(player: Player, arg: any): string
		local r = rootOf(player)
		if not r then
			return "no character"
		end
		local doBreak = string.lower(tostring(arg or "")) == "break"
		local kinds: { [string]: { whole: number, down: number } } = {}
		local near: Prop?, nearD = nil, math.huge
		local total = 0
		for _, m in CollectionService:GetTagged(TAG) do
			if not m:IsA("Model") or not m:IsDescendantOf(workspace) then
				continue
			end
			total += 1
			local kind = tostring(m:GetAttribute("Prop") or "?")
			local c = kinds[kind]
			if not c then
				c = { whole = 0, down = 0 }
				kinds[kind] = c
			end
			local p = know(m)
			local isWhole = p ~= nil and standing(p)
			if isWhole then
				c.whole += 1
			else
				c.down += 1
			end
			if p and (isWhole or not doBreak) then
				local dist = (p.main.Position - r.Position).Magnitude
				if dist < nearD then
					near, nearD = p, dist
				end
			end
		end
		if total == 0 then
			return "no props (no town built?)"
		end
		local did = ""
		if doBreak then
			if not heist() then
				return "only on a job (career phase Heist)"
			elseif not near then
				return "none standing"
			end
			local look = r.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			flat = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
			knockDown(near, flat * 30, near.main.Position, r.Position)
			did = "down · "
		end
		local names = {}
		for kind in kinds do
			table.insert(names, kind)
		end
		table.sort(names)
		local rows = {}
		for _, kind in names do
			local c = kinds[kind]
			table.insert(rows, string.format("%s %d standing, %d down", kind, c.whole, c.down))
		end
		return string.format(
			"%s%d props: %s · %d in the air (%d at most)%s",
			did,
			total,
			table.concat(rows, " · "),
			#loose,
			LOOSE_MAX,
			if near then string.format(" · nearest: a %s, %.0f studs off, %s", near.kind, nearD, near.state) else ""
		)
	end
	-- `night ram`: the last wall a car broke · `night ram hp [percent]`: the nearest car you're not
	-- in, with that much of its hp left (5) · `night ram pump`: the nearest whole pump, hit.
	d.ram = function(player: Player, arg: any): string
		local what, n = string.match(string.lower(tostring(arg or "")), "^(%S*)%s*(%S*)")
		local r = rootOf(player)
		if what == "hp" then
			if not r or not FreeCar then
				return "no character / FreeCar"
			end
			local mine = FreeCar.carOf(player)
			local best: any, bestD = nil, 200
			for _, car in FreeCar.all() do
				local dist = (car.position() - r.Position).Magnitude
				if car ~= mine and not car.isBurnt() and car.hp() ~= nil and dist < bestD then
					best, bestD = car, dist
				end
			end
			if not best then
				return "no other car with hp within 200 studs"
			end
			local pct = math.clamp(tonumber(n) or 5, 1, 100)
			best.setHp(pct / 100)
			return string.format(
				"%s, %.0f studs off: hp %.0f%% · run into at %.1f studs/s (%.0f mph) closing or more, it goes up at %.0f hp or less left",
				best.Model.Name,
				bestD,
				(best.hp() or 0) * 100,
				Vehicles.Car.CrashSpeed,
				Vehicles.Car.CrashSpeed * Vehicles.SpeedScale,
				K.RamMin
			)
		elseif what == "pump" then
			if not r then
				return "no character"
			elseif not heist() then
				return "only on a job (career phase Heist)"
			end
			local best: Model?, bestD = nil, math.huge
			for _, m in CollectionService:GetTagged(PUMP_TAG) do
				if m:IsA("Model") and m:IsDescendantOf(workspace) and m:GetAttribute("Blown") ~= true then
					local dist = (m:GetPivot().Position - r.Position).Magnitude
					if dist < bestD then
						best, bestD = m, dist
					end
				end
			end
			if not best then
				return "no whole pump (no gas station in this town?)"
			end
			blowPump(best, player)
			return string.format(
				"the pump %.0f studs off, hit: it goes up (a car does it at %.1f studs/s, %.0f mph, or more)",
				bestD,
				K.Pump,
				K.Pump * Vehicles.SpeedScale
			)
		end
		local l = last
		if not l then
			return string.format(
				"no wall broken yet this job · a car breaks one going %.0f studs/s (%.0f mph) or more into it",
				K.Wall,
				K.Wall * Vehicles.SpeedScale
			)
		end
		return string.format(
			"%s: %.0f studs/s (%.0f mph), %.0f into the wall · %d pieces in %d bites · %s · %d parts driven through this job",
			l.car,
			l.speed,
			l.speed * Vehicles.SpeedScale,
			l.into,
			l.parts,
			l.bites,
			if l.paid
				then string.format("through it at %.0f studs/s, %.1f hp of wear", l.after, l.hp)
				else "what it met held: a wall, the crash rules",
			#passed
		)
	end
end

return Ram
