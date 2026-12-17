-- ModuleScript → Server.Nights.Career.Layby
-- The lay-by on a job, by the crew's truck (2026-12-16; Shared.CareerHaul, where the owner's words
-- and the switches are).
--
--   • The drop-off bay (DROP_OFF). At a heist's start a bay is marked out beside the truck: a dark
--     pad Bay.Wide by Bay.Long with yellow lines round it and DROP OFF painted on it, a lit sign
--     on two posts at its head. It's built by code in the truck's own frame (the truck stands the
--     same way in the lay-by of every town): the first of Bay.Spots that is flat, has nothing
--     solid standing in it, is off the road, and is clear of the truck and its ramp, the chop
--     spot's tarp and the spot the crew's car starts on. All of it paint and a sign: nothing of it
--     stops a car (the model's CarIgnore), and the pad and lines stop nothing at all.
--     Every Bay.Tick seconds each trunk there is (Storage.trunks: the crew's car, a stolen car, a
--     police car driven off, the helicopter's hold) is looked at. One whose middle is over the pad
--     and hasn't moved Bay.Still studs for Bay.Rest seconds is parked in the bay; while it's
--     parked there with anything in its trunk, the trunk is emptied into the truck
--     (Storage.unloadTrunk: all of it at once, then stood in the cargo box by Career/TruckLoad),
--     with a car door and a thud, and one line to the crew: how many things and what they're
--     worth. Whoever is or isn't sitting in it. A car only driven through is never still, so it
--     keeps its trunk; an emptied trunk has nothing to unload again; two cars in the bay are each
--     their own. No bay in a town brawl (nothing is hauled there).
--   • The crew's car, back (CAR_COMES_BACK). Career/Wrecks asks Layby.carLost as a Career car
--     goes up, before it throws the trunk out. If it's the crew's own, on a job: the trunk is
--     sealed on what's in it (Storage.sealTrunk) and, Car.Wait seconds on, a new car stands by
--     the truck (ctx.newCar: Session's own way of standing the job's car, so it's the job's car
--     from then on) with the trunk's things moved into its trunk (Storage.moveTrunk), and the
--     crew's told. Where: the spot the job's car starts on, else the next of Car.Spots (offsets
--     from it in the truck's frame) that's flat, has nothing and nobody standing in it, no car
--     within 13 studs, and is off the road, clear of the truck and its ramp, the chop spot's tarp
--     and the drop-off bay. Beside the bay, never in it: parking in the bay is what unloads.
--     And clear of fire: not within Car.Fire studs of where a car went up in the last Car.Burns
--     seconds (its fuel spreads and burns that long, and a car left standing in it goes up:
--     Career/Wrecks), nor with a patch burning Car.Heat studs from its middle. So a car that
--     goes up in the lay-by itself comes back further off, on the grass by it.
--     No ground free anywhere, or no car to be had: the trunk is thrown out round the wreck after
--     all, as it always was, so nothing in it is lost. The wreck is left with no trunk and is the
--     crew's car no more (its name and tag). 7 AM in between: nothing comes back to a town
--     nobody's in (the token), and the sealed trunk is the morning's like any trunk.
--     Any other car going up (stolen, the police's) is Wrecks' as before: false from here.
-- Studio: `night career bay` (where the bay is and why, every trunk and whether it's parked in
-- it) · `bay sites` (every spot it could have taken, with what's wrong with each) · `bay park`
-- (the crew's car set down in the bay, nobody in it) · `bay through [studs/s]` (the crew's car
-- put behind the bay's road end and sent along it at that pace, 30: how long it was over the pad
-- and whether its trunk went) · `bay roll [studs/s]` (the crew's car set down just behind the
-- road end and sent off once at that pace, 14, to roll in and stop by itself: where it stopped
-- and whether its trunk went) · `bay off` (the car back on the spot it started on) ·
-- `night career carback` (the crew's car, its trunk, what the last comeback did) · `carback boom`
-- (the crew's car goes up now, as a 60 studs/s crash) · `carback spots` (every spot a new car
-- could be stood on, with what's wrong with each).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Haul = require(ReplicatedStorage.Shared.CareerHaul)
local Net = require(ReplicatedStorage.Shared.Net)

local Layby = {}

local B = Haul.Bay
local QUIET = Color3.fromRGB(220, 212, 196)
local YELLOW = Color3.fromRGB(214, 172, 44)

type Site = { cf: CFrame, x: number, z: number, bad: number, why: { string } }
type Bay = { cf: CFrame, model: Model, site: Site }

local Game: any = nil
local ctx: any = nil
local gs = Net.gameState()
local bay: Bay? = nil
local resting: { [Model]: { at: Vector3, t: number } } = setmetatable({}, { __mode = "k" }) :: any
local tickConn: RBXScriptConnection? = nil
local lastRun = "" -- (`bay through`: what the last run showed)
local back = { token = 0, times = 0, last = "" } -- (the crew's car coming back: one night's)
-- (where a Career car's gone up lately: its burning fuel spreads round there, Career/Wrecks)
local blasts: { { at: Vector3, t: number } } = {}
local FreeCar: any = nil
local Flame: any = nil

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
		local ok, m = pcall(require, ServerScriptService.Server:FindFirstChild("Flame"))
		Flame = if ok and typeof(m) == "table" then m else false
	end
	return Flame or nil
end

local function sfx(name: string, at: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function truckOf(): Model?
	local t = ctx and typeof(ctx.truck) == "function" and ctx.truck() or nil
	return if t and t.Parent then t else nil
end

local function bodies(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- The floor straight down from `p` (nil over nothing), skipping `skip`.
local function groundAt(p: Vector3, skip: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local hit = workspace:Raycast(p + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), params)
	return hit and hit.Position
end

local function part(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- The drop-off bay -------------------------------------------------------------------------------------

-- The spot (`x`, `z`: its middle in the truck's frame; `hw`, `hl`: half across and half along) as
-- it is now: where a bay, or with `car` the crew's car, would lie there, and everything that's
-- wrong with it (`bad` 0: nothing).
local function survey(out: any, x: number, z: number, hw: number, hl: number, car: boolean?): Site?
	local truck = truckOf()
	if not truck then
		return nil
	end
	local frame = truck:GetPivot()
	local skip: { Instance } = if car then {} else bodies() -- (a car isn't stood on somebody)
	table.insert(skip, truck)
	local why: { string } = {}
	local bad = 0
	local low, high = math.huge, -math.huge
	local onRoad = false
	for _, o in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local g = groundAt(frame * Vector3.new(x + o[1] * hw, 0, z + o[2] * hl), skip)
		if not g then
			return nil -- (no ground under a corner of it: no bay there at all)
		end
		low, high = math.min(low, g.Y), math.max(high, g.Y)
		if out and typeof(out.RoadDist) == "function" then
			local ok, dist = pcall(out.RoadDist, g)
			if ok and typeof(dist) == "number" and dist < (tonumber(out.RoadHalf) or 11) + 1.5 then
				onRoad = true
			end
		end
	end
	if high - low > 0.8 then
		bad += 60
		table.insert(why, string.format("the ground rises %.1f across it", high - low))
	end
	if math.abs(high - frame.Position.Y) > 2 then
		bad += 60
		table.insert(why, string.format("it lies %.1f off the truck's ground", high - frame.Position.Y))
	end
	if onRoad then
		bad += 400
		table.insert(why, "on the road")
	end
	local centre = frame * Vector3.new(x, 0, z)
	local cf = CFrame.lookAt(
		Vector3.new(centre.X, high, centre.Z),
		Vector3.new(centre.X, high, centre.Z) + flat(frame.LookVector)
	)
	-- (the truck, its cab's nose to its ramp's foot, and room to walk round it)
	if x - hw < 6.5 and x + hw > -6.5 and z - hl < 22 and z + hl > -16 then
		bad += 800
		table.insert(why, "over the truck or its ramp")
	end
	-- (anything solid standing in it: a lamp post, a drum, a car)
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = skip
	over.RespectCanCollide = true
	local solid: { [string]: boolean } = {}
	local count = 0
	for _, p in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3.3, 0), Vector3.new(hw * 2, 5.6, hl * 2), over) do
		if p ~= workspace.Terrain then
			local m = p:FindFirstAncestorOfClass("Model")
			local name = if m then m.Name else p.Name
			if not solid[name] then
				solid[name] = true
				count += 1
				table.insert(why, name .. " stands in it")
			end
		end
	end
	bad += count * 40
	-- (the chop spot's tarp: Career/Parked's, laid before this part starts)
	local parked = ctx.root and ctx.root:FindFirstChild("ParkedCars")
	local chop = parked and parked:FindFirstChild("ChopSpot")
	local tarp = chop and chop:FindFirstChild("Tarp")
	if tarp and tarp:IsA("BasePart") then
		local rel = cf:ToObjectSpace(tarp.CFrame)
		local r, l = rel.RightVector, rel.LookVector
		local ex = math.abs(r.X) * tarp.Size.X / 2 + math.abs(l.X) * tarp.Size.Z / 2
		local ez = math.abs(r.Z) * tarp.Size.X / 2 + math.abs(l.Z) * tarp.Size.Z / 2
		if math.abs(rel.Position.X) < hw + ex + 1 and math.abs(rel.Position.Z) < hl + ez + 1 then
			bad += 500
			table.insert(why, "over the chop spot's tarp")
		end
	end
	if car then
		-- (never in the drop-off bay, and no car where a car stands)
		local b = bay
		if b and math.abs(x - b.site.x) < hw + B.Wide / 2 + 1 and math.abs(z - b.site.z) < hl + B.Long / 2 + 1 then
			bad += 500
			table.insert(why, "in the drop-off bay")
		end
		local fc = freeCar()
		for _, other in if fc then fc.all("Career") else {} do -- (Session's group: the cars, wrecks too)
			if flat(other.position() - centre).Magnitude < 13 then
				bad += 200
				table.insert(why, "a car stands there")
				break
			end
		end
		-- (nor where a wreck's fuel burns or is still to spread: a car standing in it goes up too,
		-- Career/Wrecks' heat, and the new one would be gone as soon as it came)
		local C = Haul.Car
		local now = os.clock()
		for _, bl in blasts do
			if now - bl.t < C.Burns and flat(bl.at - centre).Magnitude < C.Fire then
				bad += 300
				table.insert(why, "a wreck's burning fuel reaches it")
				break
			end
		end
		local fl = flame()
		if fl and typeof(fl.heatAt) == "function" then
			local ok, n = pcall(fl.heatAt, Vector3.new(centre.X, high, centre.Z), C.Heat)
			if ok and typeof(n) == "number" and n > 0 then
				bad += 300
				table.insert(why, "fire burns there")
			end
		end
	elseif out and typeof(out.CarSpot) == "CFrame" then
		-- (where the crew's car starts the job, and comes back to)
		local c = cf:PointToObjectSpace(out.CarSpot.Position)
		if math.abs(c.X) < hw + 6 and math.abs(c.Z) < hl + 12 then
			bad += 300
			table.insert(why, "over the car's own spot")
		end
	end
	return { cf = cf, x = x, z = z, bad = bad, why = why }
end

-- Bay.Spots in order: the first with nothing wrong with it, else the least wrong.
local function choose(out: any): (Site?, { Site })
	local all: { Site } = {}
	local best: Site? = nil
	for _, s in B.Spots do
		local site = survey(out, s[1], s[2], B.Wide / 2, B.Long / 2)
		if site then
			table.insert(all, site)
			if not best or site.bad < best.bad then
				best = site
			end
		end
	end
	return best, all
end

local function sign(board: BasePart, face: Enum.NormalId)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0.15 -- (it reads in the dark, as a lit sign does)
	gui.MaxDistance = 220
	gui.Parent = board
	local big = Instance.new("TextLabel")
	big.BackgroundTransparency = 1
	big.Size = UDim2.fromScale(0.94, 0.62)
	big.Position = UDim2.fromScale(0.03, 0.03)
	big.Font = Enum.Font.Oswald
	big.TextScaled = true
	big.Text = "DROP OFF"
	big.TextColor3 = Color3.fromRGB(246, 198, 62)
	big.Parent = gui
	local small = Instance.new("TextLabel")
	small.BackgroundTransparency = 1
	small.Size = UDim2.fromScale(0.94, 0.3)
	small.Position = UDim2.fromScale(0.03, 0.66)
	small.Font = Enum.Font.Oswald
	small.TextScaled = true
	small.Text = "PARK HERE · THE TRUNK UNLOADS INTO THE TRUCK"
	small.TextColor3 = Color3.fromRGB(226, 220, 204)
	small.Parent = gui
end

local function build(site: Site): Bay
	local cf = site.cf
	local hw, hl = B.Wide / 2, B.Long / 2
	local m = Instance.new("Model")
	m.Name = "DropOff"
	m:SetAttribute("CarIgnore", true) -- (FreeCar: a car goes through all of it, the sign's posts too)
	local PAINT = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	local function paint(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material)
		local props: { [string]: any } =
			{ Name = name, Size = size, CFrame = cf * at, Color = color, Material = material }
		for k, v in PAINT do
			props[k] = v
		end
		return part(m, props)
	end
	paint(
		"Pad",
		Vector3.new(B.Wide, 0.08, B.Long),
		CFrame.new(0, 0.04, 0),
		Color3.fromRGB(40, 42, 46),
		Enum.Material.Asphalt
	)
	for _, side in { -1, 1 } do
		paint(
			"Line",
			Vector3.new(0.6, 0.12, B.Long),
			CFrame.new(side * (hw - 0.3), 0.06, 0),
			YELLOW,
			Enum.Material.SmoothPlastic
		)
		paint(
			"Line",
			Vector3.new(B.Wide - 1.2, 0.12, 0.6),
			CFrame.new(0, 0.06, side * (hl - 0.3)),
			YELLOW,
			Enum.Material.SmoothPlastic
		)
	end
	-- (the bar a car stops at, at the head)
	paint(
		"StopBar",
		Vector3.new(B.Wide - 3, 0.12, 1),
		CFrame.new(0, 0.06, -hl + 2.4),
		YELLOW,
		Enum.Material.SmoothPlastic
	)
	-- DROP OFF on the pad, one line across it, to be read from its road end (a Top face's words
	-- run along the part's Z: the part's turned a quarter so that's across the bay).
	local words = paint(
		"Words",
		Vector3.new(4.6, 0.04, B.Wide - 2.4),
		CFrame.new(0, 0.1, 3) * CFrame.Angles(0, -math.pi / 2, 0),
		YELLOW,
		Enum.Material.SmoothPlastic
	)
	words.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0.5
	gui.MaxDistance = 220
	gui.Parent = words
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Oswald
	label.TextScaled = true
	label.Text = "DROP OFF"
	label.TextColor3 = Color3.fromRGB(232, 188, 52)
	label.Parent = gui
	-- The sign at its head: two posts, a board that reads both ways, a lamp over it on the pad.
	local headZ = -hl - 1
	local STEEL = Color3.fromRGB(58, 60, 64)
	for _, side in { -1, 1 } do
		part(m, {
			Name = "Post",
			Size = Vector3.new(0.4, 9.8, 0.4),
			CFrame = cf * CFrame.new(side * (hw - 0.4), 4.9, headZ),
			Color = STEEL,
			Material = Enum.Material.Metal,
		})
	end
	local board = part(m, {
		Name = "Sign",
		Size = Vector3.new(B.Wide - 0.4, 3, 0.3),
		CFrame = cf * CFrame.new(0, 8.3, headZ),
		Color = Color3.fromRGB(26, 28, 32),
		Material = Enum.Material.Metal,
	})
	sign(board, Enum.NormalId.Back)
	sign(board, Enum.NormalId.Front)
	local lampAt = (cf * CFrame.new(0, 9.98, headZ + 0.45)).Position -- (on the board's top edge: its glare off the words)
	local lamp = part(m, {
		Name = "Lamp",
		Size = Vector3.new(5, 0.25, 0.5),
		CFrame = CFrame.lookAt(lampAt, (cf * CFrame.new(0, 0, 1)).Position), -- (its front down at the pad)
		Color = Color3.fromRGB(255, 232, 190),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
	})
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle = 110
	light.Range = 38
	light.Brightness = 1.5
	light.Color = Color3.fromRGB(255, 226, 180)
	light.Shadows = false
	light.Parent = lamp
	local top = ctx.root
	m.Parent = (top and top:FindFirstChild("Heist")) or top or workspace
	local Base = sibling("Base")
	if Base and typeof(Base.bareUnder) == "function" then
		pcall(Base.bareUnder, m, 1) -- (no grass up through the pad)
	end
	return { cf = cf, model = m, site = site }
end

-- Is `p` over the pad?
local function over(b: Bay, p: Vector3): boolean
	local l = b.cf:PointToObjectSpace(p)
	return math.abs(l.X) <= B.Wide / 2 and math.abs(l.Z) <= B.Long / 2 and l.Y > -4 and l.Y < 12
end

-- A trunk's car stood in the bay: all of it into the truck.
local function unload(model: Model): number
	local Storage = sibling("Storage")
	if not Storage or typeof(Storage.unloadTrunk) ~= "function" then
		return 0
	end
	local n, value = Storage.unloadTrunk(model)
	if n <= 0 then
		return 0
	end
	sfx("CareerCarDoor", model:GetPivot().Position, { Volume = 0.5 })
	local truck = truckOf()
	if truck then
		task.delay(0.3, sfx, "CareerThud", (truck:GetPivot() * CFrame.new(0, 5, 9)).Position, {
			Volume = 0.6,
			PlaybackSpeed = 0.85,
		})
	end
	if Game and Game.Nights then
		Game.Nights.notify(
			nil,
			string.format(
				"Dropped off: %d %s out of the trunk and into the truck · %s.",
				n,
				if n == 1 then "thing" else "things",
				Config.money(value)
			),
			QUIET
		)
	end
	return n
end

local function step()
	local b = bay
	if not b or not heist() then
		return
	end
	local Storage = sibling("Storage")
	if not Storage or typeof(Storage.trunks) ~= "function" then
		return
	end
	local now = os.clock()
	for _, t in Storage.trunks() do
		local model: Model = t.model
		local p = model:GetPivot().Position
		if not over(b, p) then
			resting[model] = nil
			continue
		end
		local r = resting[model]
		if not r or (p - r.at).Magnitude > B.Still then
			resting[model] = { at = p, t = now } -- (still moving: it starts to rest from here)
		elseif now - r.t >= B.Rest and t.count > 0 then
			unload(model)
		end
	end
end

-- The crew's car, back ----------------------------------------------------------------------------------

-- Where a new car can stand: the job's own car spot, then Car.Spots off it. Every one looked at,
-- and the first with nothing wrong with it (nil: none).
local function carSpots(out: any): (Site?, { Site })
	local all: { Site } = {}
	local truck = truckOf()
	if not truck or not out or typeof(out.CarSpot) ~= "CFrame" then
		return nil, all
	end
	local home = truck:GetPivot():PointToObjectSpace(out.CarSpot.Position)
	local best: Site? = nil
	for _, o in Haul.Car.Spots do
		local site = survey(out, home.X + o[1], home.Z + o[2], 5.5, 11.5, true)
		if site then
			-- (as the job's car stands: the way its own spot faces)
			site.cf = CFrame.new(site.cf.Position) * out.CarSpot.Rotation
			table.insert(all, site)
			if not best and site.bad == 0 then
				best = site
			end
		end
	end
	return best, all
end

-- `wreck` was the crew's car, `had` things sealed in its trunk: the new one, by the truck.
local function comeBack(wreck: Model, had: number, t0: number)
	local Storage = sibling("Storage")
	if not Storage or not heist() or gs:GetAttribute("CareerBrawl") then
		return
	end
	local function spill(why: string)
		-- (no new car: thrown out round the wreck after all, as it always was. Nothing's lost.)
		back.last = "no new car (" .. why .. "): the trunk spilt round the wreck"
		warn("[Career/Layby] the crew's car didn't come back: " .. why)
		if wreck.Parent then
			pcall(Storage.spillCar, wreck, wreck:GetPivot().Position)
		end
	end
	local site = carSpots(ctx.out)
	if not site then
		return spill("no free ground by the truck")
	end
	local car = ctx.newCar(site.cf)
	if not car or not car.Model then
		return spill("it couldn't be made")
	end
	local moved = if wreck.Parent then Storage.moveTrunk(wreck, car.Model) else nil
	wreck.Name = "CareerCarWreck" -- (the crew's car no more)
	CollectionService:RemoveTag(wreck, "CareerCar")
	wreck:SetAttribute("CareerCar", nil)
	back.times += 1
	back.last = string.format(
		"back %.1f s after the blast at (%.0f, %.0f) in the truck's frame with %d of the %d things that were in its trunk",
		os.clock() - t0,
		site.x,
		site.z,
		moved or 0,
		had
	)
	sfx("CareerCarDoor", car.Model:GetPivot().Position, { Volume = 0.5 })
	if Game and Game.Nights then
		Game.Nights.notify(
			nil,
			if had > 0
				then "Your car is back by the truck with everything in its trunk."
				else "Your car is back by the truck.",
			QUIET
		)
	end
end

-- Career/Wrecks, as a Career car goes up (before it throws the trunk out): is it the crew's own,
-- and is it coming back? True: its trunk is sealed and Layby's from here; Wrecks leaves it be.
function Layby.carLost(car: any, at: Vector3?): boolean
	if not Haul.CAR_COMES_BACK or not ctx or not heist() or gs:GetAttribute("CareerBrawl") then
		return false
	end
	-- (any Career car's: where its fuel burns for the next minute, for where a new car's stood)
	local now = os.clock()
	for i = #blasts, 1, -1 do
		if now - blasts[i].t > Haul.Car.Burns then
			table.remove(blasts, i)
		end
	end
	if typeof(at) == "Vector3" then
		table.insert(blasts, { at = at, t = now })
	end
	local mine = typeof(ctx.car) == "function" and ctx.car() or nil
	local model = typeof(car) == "table" and car.Model or nil
	local Storage = sibling("Storage")
	if
		not mine
		or typeof(model) ~= "Instance"
		or mine.Model ~= model
		or typeof(ctx.newCar) ~= "function"
		or not Storage
		or typeof(Storage.sealTrunk) ~= "function"
		or typeof(Storage.moveTrunk) ~= "function"
	then
		return false
	end
	local had = Storage.sealTrunk(model) or 0
	back.token += 1
	local tok = back.token
	local t0 = os.clock()
	back.last = string.format("gone up with %d in its trunk: a new one in %g s", had, Haul.Car.Wait)
	task.delay(Haul.Car.Wait, function()
		if back.token ~= tok then
			return -- (the job's over: nothing comes back to a town nobody's in)
		end
		local ok, err = pcall(comeBack, model, had, t0)
		if not ok then
			warn("[Career/Layby] the car coming back:", err)
			if model.Parent and heist() then
				pcall(Storage.spillCar, model, model:GetPivot().Position)
			end
		end
	end)
	return true
end

-- Lifecycle ------------------------------------------------------------------------------------------

local function wipe()
	if bay then
		bay.model:Destroy()
		bay = nil
	end
	table.clear(resting)
	table.clear(blasts)
	back.token += 1 -- (no car comes back after this)
	back.times = 0
end

function Layby.init(game_: any, _out: any?, ctx_: any?)
	Game = game_
	ctx = ctx_
	if not tickConn then
		local acc = 0
		tickConn = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc < B.Tick then
				return
			end
			acc = 0
			if bay then
				local ok, err = pcall(step)
				if not ok then
					warn("[Career/Layby] step:", err)
				end
			end
		end)
	end
end

function Layby.start(out: any?)
	wipe()
	if not Haul.DROP_OFF or gs:GetAttribute("CareerBrawl") then
		return
	end
	local ok, err = pcall(function()
		local site = choose(out or (ctx and ctx.out))
		if not site then
			warn("[Career/Layby] no ground for a drop-off bay by the truck")
			return
		end
		if site.bad > 0 then
			warn("[Career/Layby] the drop-off bay's spot isn't clear: " .. table.concat(site.why, ", "))
		end
		bay = build(site)
	end)
	if not ok then
		warn("[Career/Layby] bay:", err)
	end
end

function Layby.clear()
	wipe()
end

function Layby.stop()
	wipe()
end

-- (Others: where the bay lies, its middle on the ground and its long way along -Z; nil with none.)
function Layby.bay(): CFrame?
	return bay and bay.cf
end

-- Studio --------------------------------------------------------------------------------------------

local function describeSite(s: Site): string
	return string.format(
		"(%g, %g) %s",
		s.x,
		s.z,
		if s.bad == 0 then "clear" else string.format("bad %d: %s", s.bad, table.concat(s.why, ", "))
	)
end

function Layby.debug(d: { [string]: any })
	d.carback = function(_player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		if not Haul.CAR_COMES_BACK then
			return "CAR_COMES_BACK is off"
		end
		local out = ctx and ctx.out
		if what == "spots" then
			local _, all = carSpots(out)
			local rows = {}
			for i, s in all do
				rows[i] = describeSite(s)
			end
			return if #rows > 0 then table.concat(rows, " | ") else "no truck, or no car spot in this town"
		end
		local car = ctx and typeof(ctx.car) == "function" and ctx.car() or nil
		if not car or not car.Model or not car.Model.Parent then
			return "no car on this job · " .. back.last
		end
		local m: Model = car.Model
		local line = string.format(
			"%s%s · trunk %s, $%s",
			m.Name,
			if car.isBurnt() then " (burnt)" else "",
			tostring(m:GetAttribute("StoredCount")),
			tostring(m:GetAttribute("StoredValue"))
		)
		if what == "boom" then
			if car.isBurnt() then
				return "it's burnt already · " .. line
			end
			car.explode(60)
			return "boom · it had: " .. line
		end
		local truck = truckOf()
		local at = if truck then truck:GetPivot():PointToObjectSpace(car.position()) else Vector3.zero
		return string.format(
			"%s · at (%.0f, %.0f) in the truck's frame · back %d time(s) tonight · last: %s",
			line,
			at.X,
			at.Z,
			back.times,
			if back.last ~= "" then back.last else "-"
		)
	end
	d.bay = function(_player: Player, arg: any): string
		local what, rest = string.match(string.lower(tostring(arg or "")), "^(%a*)%s*(.*)$")
		local out = ctx and ctx.out
		if not Haul.DROP_OFF then
			return "DROP_OFF is off: no bay"
		end
		if what == "sites" then
			local _, all = choose(out)
			local rows = {}
			for i, s in all do
				rows[i] = describeSite(s)
			end
			return if #rows > 0 then table.concat(rows, " | ") else "no truck, or no ground by it"
		end
		local b = bay
		if not b then
			return "no bay (not on a job, or a town brawl)"
		end
		local car = ctx and typeof(ctx.car) == "function" and ctx.car() or nil
		if what == "park" or what == "off" or what == "through" or what == "roll" then
			if not car or not car.Model or not car.Model.Parent then
				return "no car on this job"
			end
			for _, p in car.occupants() do
				pcall(car.unboard, p)
			end
			if what == "park" then
				car.teleport(b.cf * CFrame.new(0, 3, 1))
				return "the car's set down in the bay"
			elseif what == "off" then
				if out and typeof(out.CarSpot) == "CFrame" then
					car.teleport(out.CarSpot + Vector3.new(0, 3, 0))
				end
				return "the car's back on its spot"
			end
			local before = tonumber(car.Model:GetAttribute("StoredCount")) or 0
			if what == "roll" then
				-- (`roll`: set down just behind the road end and sent off once at `rest` studs/s,
				-- nobody's foot on anything: it rolls in and stops where it stops)
				local pace = tonumber(rest) or 14
				car.teleport(b.cf * CFrame.new(0, 3, B.Long / 2 + 6))
				car.setEngine(true)
				task.wait(1.2)
				car.push(pace)
				local t0 = os.clock()
				local stoodAt: number? = nil
				while os.clock() - t0 < 12 do
					task.wait(0.1)
					if car.speed() < 0.05 then
						stoodAt = stoodAt or os.clock()
						if os.clock() - stoodAt > 2.5 then
							break
						end
					else
						stoodAt = nil
					end
				end
				local at = b.cf:PointToObjectSpace(car.position())
				local after = tonumber(car.Model:GetAttribute("StoredCount")) or 0
				lastRun = string.format(
					"rolled in at %g studs/s: stopped after %.1f s at (%.1f, %.1f) from the bay's middle, %s the pad · trunk %d before, %d after",
					pace,
					(stoodAt or os.clock()) - t0,
					at.X,
					at.Z,
					if over(b, car.position()) then "over" else "off",
					before,
					after
				)
				return lastRun
			end
			-- (`through`: from behind the road end, along the bay, at `rest` studs/s)
			local speed = tonumber(rest) or 30
			local Storage = sibling("Storage")
			car.teleport(b.cf * CFrame.new(0, 3, B.Long / 2 + 16))
			car.setEngine(true)
			task.wait(1.2) -- (settled on its wheels, and at rest outside the bay)
			car.push(speed)
			local t0 = os.clock()
			local inBay, slowest = 0, math.huge
			while os.clock() - t0 < 6 do
				local dt = task.wait(0.05)
				if over(b, car.position()) then
					inBay += dt
					slowest = math.min(slowest, car.speed())
				end
				car.push(speed) -- (held at that pace: nobody's foot is on it)
				if b.cf:PointToObjectSpace(car.position()).Z < -(B.Long / 2 + 10) then
					break
				end
			end
			car.push(0)
			local after = tonumber(car.Model:GetAttribute("StoredCount")) or 0
			lastRun = string.format(
				"through at %g studs/s: over the pad %.2f s, slowest %.1f studs/s there · trunk %d before, %d after%s",
				speed,
				inBay,
				if slowest == math.huge then 0 else slowest,
				before,
				after,
				if Storage and after == before then " (kept)" else " (UNLOADED)"
			)
			return lastRun
		end
		local truck = truckOf()
		local rows = {}
		local Storage = sibling("Storage")
		if Storage and typeof(Storage.trunks) == "function" then
			for _, t in Storage.trunks() do
				local p = t.model:GetPivot().Position
				local r = resting[t.model]
				if t.count > 0 or over(b, p) then
					table.insert(
						rows,
						string.format(
							"%s %d in the trunk%s",
							t.model.Name,
							t.count,
							if over(b, p)
								then string.format(" · over the pad, still %.1f s", if r then os.clock() - r.t else 0)
								else ""
						)
					)
				end
			end
		end
		local at = if truck then truck:GetPivot():PointToObjectSpace(b.cf.Position) else Vector3.zero
		return string.format(
			"bay %g by %g at %s in the truck's frame (world %.0f, %.1f, %.0f): %s · %s%s",
			B.Wide,
			B.Long,
			string.format("(%.1f, %.1f)", at.X, at.Z),
			b.cf.Position.X,
			b.cf.Position.Y,
			b.cf.Position.Z,
			describeSite(b.site),
			if #rows > 0 then table.concat(rows, " | ") else "no trunk with anything in it",
			if lastRun ~= "" then " · last run: " .. lastRun else ""
		)
	end
end

return Layby
