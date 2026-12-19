-- ModuleScript → Server.Nights.Career.DealerLot
-- The dealership's cars (docs/CAREER.md; Neighborhood/Dealership builds the place). The owner,
-- 2026-12-18: "another cool place to have on the map would be like a car dealership with some
-- lots full of cars, like real life, this would be fun for players wanting to blow up lots of
-- cars".
--   • At a job's start a car is stood on every bay the building lists (`house.carBays`: the
--     lot's rows, the showroom's turntables, the service bay's lift): one of the town's own
--     parked cars (Career/Parked.stand, a Career FreeCar), so nothing here is a second copy of
--     what a car does. Locked, keys gone; a pick or the glass; the alarm; hot-wired; the chop
--     spot; a round, the bat, a blast, fire and a car driven hard into it take its health and
--     it goes up as any car does (Career/Wrecks, server/Gun, FreeCar). They go with Parked's
--     at 7 AM and are stood again at the next job.
--   • What stands where: the kinds in turn off the town's seed, never two alike side by side;
--     the long ones (the pickups) only in the side row, whose bays are deep enough. Each is
--     painted one of PAINTS (the parts of its template that carry its paint: PAINT), and some
--     wear a price board on the roof (welded on, off when the car goes up).
--   • The chain (DealerLot.CHAIN): a lot car that goes up takes the lot cars beside it with
--     it, a beat later each (Vehicles.Wreck.ChainDelay), as whoever set off the first one's
--     doing: a row goes up from the car that was hit to both its ends. Only this lot's cars,
--     and only the ones whose bodies are within CHAIN_GAP of it (side by side in a row, not
--     the row behind, not across the way in), so the crew's own car parked on the lot, a car
--     on the street and the police's take nothing from it (Shared.Vehicles' ONLY_ATTACKS: "it
--     should only take damage if a player purposely hits it"). false: each car is on its own,
--     as every other car in town.
--
-- DealerLot.ON = false: no car is stood (the building and its empty lot).
--
--   DealerLot.init(Game, out, ctx) · start(out) · clear() · stop() · rebuild(out)
--   Debug: `night career dealer [cars | count | go <where> | boom [row] | last | paint]`

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Dealership = require(script.Parent.Neighborhood.Dealership)

local DealerLot = {}

-- THE SWITCHES (2026-12-18). ON false: the lot stands empty. CHAIN false: no car sets off the
-- one beside it.
DealerLot.ON = true
DealerLot.CHAIN = true

local MAX = 40 -- cars at the most, however many bays a wide plot has
local PER_FRAME = 3 -- cars stood a frame (a FreeCar is rigged as it's stood)
local CHAIN_GAP = 9 -- studs between two bodies: the car beside it, not the row behind
local DROP_LOT = 2.5 -- a car is set down from this far over the paving (Parked's)
local DROP_IN = 1 -- ...and over a floor (its garage's)
local TOPPERS = 0.45 -- of the lot's cars wear a price board
-- The kinds, and the long ones (26.6 studs: only where a bay is that deep).
local KINDS = { "Sedan", "SUV", "Minivan", "MuscleCar" }
local LONG = { "PickupBlue", "PickupBronze" }
local INDOORS = { "MuscleCar", "Sedan", "Minivan" } -- (the showroom's and the lift's: the narrow ones)
-- The colour each template's paint is (its body panels are the parts of exactly that colour).
local PAINT: { [string]: Color3 } = {
	Sedan = Color3.fromRGB(181, 173, 156),
	SUV = Color3.fromRGB(60, 60, 60),
	PickupBronze = Color3.fromRGB(138, 108, 82),
	PickupBlue = Color3.fromRGB(9, 137, 207),
	MuscleCar = Color3.fromRGB(13, 105, 172),
}
local PAINTS = {
	Color3.fromRGB(168, 30, 34), -- red
	Color3.fromRGB(232, 232, 228), -- white
	Color3.fromRGB(24, 24, 28), -- black
	Color3.fromRGB(150, 154, 160), -- silver
	Color3.fromRGB(26, 62, 132), -- blue
	Color3.fromRGB(30, 84, 60), -- green
	Color3.fromRGB(214, 120, 30), -- orange
	Color3.fromRGB(222, 190, 50), -- yellow
	Color3.fromRGB(96, 26, 40), -- maroon
	Color3.fromRGB(70, 110, 130), -- steel blue
}

type Stood = { model: Model, car: any, bay: any, kind: string, topper: Model? }

local Game: any = nil
local ctx: any = nil
local hooked = false
local stood: { Stood } = {}
local byModel: { [Model]: Stood } = {}
local token = 0
local standMs = 0
-- The last chain (`dealer boom`, or any car of the lot going up): when it began, each car that
-- went up and when, the server's longest and mean frame while it ran.
local chainLog = { t0 = 0, n = 0, last = 0, worst = 0, sum = 0, frames = 0, on = false }

local function part(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			return res
		end
	end
	return nil
end

local function theHouse(out: any): any?
	for _, h in (out and out.Houses) or {} do
		if h.kind == Dealership.KIND then
			return h
		end
	end
	return nil
end

-- The template's paint to `color`: every part of exactly the template's body colour that has
-- no texture of its own.
local function paint(model: Model, kind: string, color: Color3)
	local from = PAINT[kind]
	if not from then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.5 and d.Material ~= Enum.Material.Neon then
			local c = d.Color
			local near = math.abs(c.R - from.R) + math.abs(c.G - from.G) + math.abs(c.B - from.B) < 0.02
			if near and not (d:IsA("MeshPart") and d.TextureID ~= "") then
				d.Color = color
			end
		end
	end
end

-- A price board on the roof: a magnet foot, a two-sided board with its lines (no letters).
-- Welded to the car's root, in a Model of its own; it collides with nothing.
local function topper(model: Model, color: Color3): Model?
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local box, size = model:GetBoundingBox()
	local cf = box * CFrame.new(0, size.Y / 2 - 0.05, 1.2)
	local m = Instance.new("Model")
	m.Name = "PriceBoard"
	local function bit(sz: Vector3, at: CFrame, c: Color3, name: string): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = sz
		p.CFrame = at
		p.Color = c
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Massless = true
		p.Anchored = false
		p.Parent = m
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
		return p
	end
	m.PrimaryPart = bit(Vector3.new(2.6, 0.12, 0.9), cf * CFrame.new(0, 0.06, 0), Color3.fromRGB(30, 32, 36), "Foot")
	for _, s in { -1, 1 } do
		local face = cf * CFrame.new(0, 0.62, s * 0.2) * CFrame.Angles(math.rad(s * 14), 0, 0)
		bit(Vector3.new(2.4, 1.1, 0.06), face, color, "Board")
		bit(Vector3.new(1.8, 0.3, 0.02), face * CFrame.new(0, 0.2, s * 0.04), Color3.fromRGB(24, 24, 28), "Figure")
		bit(Vector3.new(1.2, 0.14, 0.02), face * CFrame.new(0, -0.22, s * 0.04), Color3.fromRGB(24, 24, 28), "Line")
	end
	m.Parent = model
	return m
end

local function forget()
	token += 1
	table.clear(stood)
	table.clear(byModel)
end

-- The cars, a few a frame.
local function standAll(house: any, seed: number)
	local Parked = part("Parked")
	if not Parked or typeof(Parked.stand) ~= "function" then
		warn("[Career/DealerLot] no Parked.stand: the lot stays empty")
		return
	end
	local mine = token
	local rng = Random.new(seed)
	local t0 = os.clock()
	local lastKind: { [string]: string } = {}
	local n = 0
	for _, bay in house.carBays do
		if mine ~= token or #stood >= MAX then
			break
		end
		local pool = if bay.long then LONG elseif bay.where == "lot" then KINDS else INDOORS
		-- (the side row: a pickup two bays in three, any other kind the rest)
		if bay.long and rng:NextNumber() < 0.34 then
			pool = KINDS
		end
		local kind = pool[rng:NextInteger(1, #pool)]
		for _ = 1, 4 do
			if kind ~= lastKind[bay.row] then
				break
			end
			kind = pool[rng:NextInteger(1, #pool)]
		end
		lastKind[bay.row] = kind
		local color = PAINTS[rng:NextInteger(1, #PAINTS)]
		local wear = rng:NextNumber() < TOPPERS and bay.where == "lot"
		local drop = if bay.where == "lot" then DROP_LOT else DROP_IN
		local ok, model, car = pcall(Parked.stand, kind, bay.cf * CFrame.new(0, drop, 0), house, true)
		if ok and model and car then
			model:SetAttribute("DealerLot", bay.row .. bay.n)
			paint(model, kind, color)
			local s: Stood = { model = model, car = car, bay = bay, kind = kind, topper = nil }
			if wear then
				s.topper = topper(model, if rng:NextNumber() < 0.5 then PAINTS[8] else PAINTS[2])
			end
			table.insert(stood, s)
			byModel[model] = s
		elseif not ok then
			warn("[Career/DealerLot] a car:", model)
		end
		n += 1
		if n % PER_FRAME == 0 then
			task.wait()
		end
	end
	standMs = (os.clock() - t0) * 1000
end

-- A lot car went up: its price board goes, and the lot cars beside it are next.
local function onExplode(
	car: any,
	_at: Vector3,
	_speed: number,
	_riders: { Player },
	driver: Player?,
	attacker: Player?
)
	local s = byModel[car.Model]
	if not s then
		return
	end
	if s.topper then
		s.topper:Destroy()
		s.topper = nil
	end
	local now = os.clock()
	if not chainLog.on or now - chainLog.last > 3 then
		chainLog.t0, chainLog.n, chainLog.worst, chainLog.sum, chainLog.frames = now, 0, 0, 0, 0
		chainLog.on = true
	end
	chainLog.n += 1
	chainLog.last = now
	if not DealerLot.CHAIN then
		return
	end
	local by = attacker or driver
	local at = car.position() + Vector3.new(0, 2, 0)
	local wait = Vehicles.Wreck.ChainDelay
	for _, o in stood do
		if o ~= s and o.model.Parent and not o.car.isBurnt() and o.car.gapTo(at) <= CHAIN_GAP then
			task.delay(wait[1] + math.random() * (wait[2] - wait[1]), function()
				if o.model.Parent and not o.car.isBurnt() then
					o.car.damage(math.huge, true, by, "the car beside it going up")
				end
			end)
		end
	end
end

function DealerLot.init(game_: any, _out: any?, ctx_: any?)
	Game = game_
	ctx = ctx_
	if hooked then
		return
	end
	hooked = true
	local ok, FreeCar = pcall(require, ServerScriptService.Server.Vehicles.FreeCar)
	if ok and typeof(FreeCar) == "table" and typeof(FreeCar.onExplode) == "function" then
		FreeCar.onExplode(onExplode)
	end
	-- (the server's frames while a chain runs, for `dealer last`: nothing while none does)
	RunService.Heartbeat:Connect(function(dt: number)
		if not chainLog.on then
			return
		end
		if os.clock() - chainLog.last > 3 then
			chainLog.on = false
			return
		end
		chainLog.frames += 1
		chainLog.sum += dt
		chainLog.worst = math.max(chainLog.worst, dt)
	end)
end

function DealerLot.start(out: any?)
	forget()
	local o = out or (ctx and ctx.out)
	local house = theHouse(o)
	if not DealerLot.ON or not Dealership.ON or not house or typeof(house.carBays) ~= "table" then
		return
	end
	local seed = (if o and typeof(o.Seed) == "number" then o.Seed else 1) + 5521
	task.spawn(function()
		local ok, err = pcall(standAll, house, seed)
		if not ok then
			warn("[Career/DealerLot] cars:", err)
		end
	end)
end

-- (Parked's clear takes the cars themselves: they're its own.)
function DealerLot.clear()
	forget()
end

function DealerLot.stop()
	forget()
end

function DealerLot.rebuild()
	forget()
end

-- Studio --------------------------------------------------------------------------------------------

local function countParts(m: Instance): (number, number)
	local n, lights = 0, 0
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") then
			n += 1
		elseif x:IsA("Light") then
			lights += 1
		end
	end
	return n, lights
end

local function tally(): (number, number)
	local whole, burnt = 0, 0
	for _, s in stood do
		if s.model.Parent and not s.car.isBurnt() then
			whole += 1
		else
			burnt += 1
		end
	end
	return whole, burnt
end

function DealerLot.debug(d: { [string]: any })
	-- `night career dealer`: the place, its bays, its cars whole and gone.
	-- `night career dealer cars`: each car: its bay, its kind, what it has left.
	-- `night career dealer count`: the building's parts and lights, the cars' parts.
	-- `night career dealer go <where>`: stand there (the building's views).
	-- `night career dealer boom [row]`: the first car of that row (A, B, S, T, L; A) goes up, as
	--   if your weapon had done it.
	-- `night career dealer last`: the last chain: how many went up, over how long, the server's
	--   frames meanwhile.
	-- `night career dealer paint`: the colours on the cars' templates (for PAINT).
	d.dealer = function(player: Player, arg: any): string
		if not Dealership.ON then
			return "Dealership.ON is off"
		end
		local what, more = string.match(tostring(arg or ""), "^(%S*)%s*(%S*)")
		what = string.lower(what or "")
		local house = theHouse(ctx and ctx.out)
		if what == "paint" then
			local lib = game:GetService("ServerStorage"):FindFirstChild("CreatorStore")
			lib = lib and lib:FindFirstChild("Cars")
			local rows = {}
			for _, tpl in (if lib then lib:GetChildren() else {}) do
				local seen: { [string]: number } = {}
				for _, x in tpl:GetDescendants() do
					if x:IsA("BasePart") and x.Transparency < 0.5 then
						local tex = x:IsA("MeshPart") and x.TextureID ~= ""
						local key = string.format(
							"%d,%d,%d%s",
							x.Color.R * 255 + 0.5,
							x.Color.G * 255 + 0.5,
							x.Color.B * 255 + 0.5,
							if tex then "T" else ""
						)
						seen[key] = (seen[key] or 0) + x.Size.X * x.Size.Y * x.Size.Z
					end
				end
				local list = {}
				for k, v in seen do
					table.insert(list, { k, v })
				end
				table.sort(list, function(a, b)
					return a[2] > b[2]
				end)
				local top = {}
				for i = 1, math.min(4, #list) do
					table.insert(top, string.format("%s (%.0f)", list[i][1], list[i][2]))
				end
				table.insert(rows, tpl.Name .. ": " .. table.concat(top, " "))
			end
			return table.concat(rows, " | ")
		end
		if not house then
			return "no dealership in this town"
		end
		if what == "go" then
			local cf = house.views and house.views[string.lower(more or "")]
			local root = Game.Survivors.root(player)
			if not cf or not root then
				local names = {}
				for k in house.views or {} do
					table.insert(names, k)
				end
				table.sort(names)
				return "go where? " .. table.concat(names, " | ")
			end
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = cf
			return "at " .. more
		elseif what == "cars" then
			local rows = {}
			for _, s in stood do
				local hp = s.car.hp()
				table.insert(
					rows,
					string.format(
						"%s%d %s %s",
						s.bay.row,
						s.bay.n,
						s.kind,
						if not s.model.Parent or s.car.isBurnt()
							then "gone"
							elseif hp then string.format("%.0f%%", hp * 100)
							else "-"
					)
				)
			end
			return if #rows > 0 then table.concat(rows, " · ") else "no cars stood (a job's start stands them)"
		elseif what == "count" then
			local n, lights = countParts(house.model)
			local cars = 0
			for _, s in stood do
				if s.model.Parent then
					cars += (countParts(s.model))
				end
			end
			return string.format(
				"the dealership: %d parts, %d lights · %d cars: %d parts (stood in %.0f ms)",
				n,
				lights,
				#stood,
				cars,
				standMs
			)
		elseif what == "boom" then
			local row = string.upper(if more and more ~= "" then more else "A")
			for _, s in stood do
				if s.bay.row == row and s.model.Parent and not s.car.isBurnt() then
					s.car.damage(math.huge, true, player, "the debug's (dealer boom)")
					return string.format("%s%d (%s) set off · `dealer last` in a few seconds", row, s.bay.n, s.kind)
				end
			end
			return "no whole car in row " .. row
		elseif what == "last" then
			if chainLog.n == 0 then
				return "no lot car has gone up"
			end
			return string.format(
				"the last chain: %d cars in %.2f s · the server's frames meanwhile: mean %.1f ms, worst %.1f ms (%d frames)%s",
				chainLog.n,
				chainLog.last - chainLog.t0,
				if chainLog.frames > 0 then chainLog.sum / chainLog.frames * 1000 else 0,
				chainLog.worst * 1000,
				chainLog.frames,
				if chainLog.on then " · still counting" else ""
			)
		end
		local whole, burnt = tally()
		return string.format(
			"the dealership at %s: %d bays · cars %d whole, %d gone · chain %s",
			tostring(house.frame.Position),
			#house.carBays,
			whole,
			burnt,
			tostring(DealerLot.CHAIN)
		)
	end
end

return DealerLot
