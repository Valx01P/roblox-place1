-- ModuleScript → ServerScriptService.Server.Vehicles.FreeCar.Rig
-- A Creator Store car model → a drivable assembly:
--   • everything that runs code or talks to the network is stripped (scripts, remotes,
--     bindables, click detectors, prompts), and so are old joints, constraints, body movers,
--     sounds and lights (the car's own are rebuilt here)
--   • one assembly: every part welded to the Root (an invisible PrimaryPart / "Root", else a new
--     one at the bottom middle of the body); the tyres on Motor6Ds ("FreeCarWheel") that the
--     clients spin, steer and spring locally
--   • seats: a VehicleSeat becomes a plain Seat (a VehicleSeat would take the player's controls
--     and camera); the driver first (DriveSeat / the front-left one), then front passenger, back
--     left, back right. A template without seats gets four.
--   • a door spot (invisible part with an E prompt) outside each seat
--   • headlights (layered SpotLights from just ahead of the lenses), tail / brake / reversing
--     lamps, a faint glow on the gauges; each lens lit (Neon) only while one of its lamps is.
--     Kits stack several lens parts on one lamp (tail + brake + indicator): they're merged.
--   • rigid AlignPosition + AlignOrientation on the Root (enabled while it moves: the server drives
--     it and owns its physics, so every client sees it glide, like Night 1's wagon). The position's
--     is a stiff spring instead while Shared.Vehicles.Car.Follow says so (a rigid one can't carry
--     the body past about 72 studs/s: build's note)
-- Rig.analyze reads a model without changing it (the Lune harness runs it on the real template).

local Rig = {}

local STRIP = {
	"LuaSourceContainer",
	"RemoteEvent",
	"RemoteFunction",
	"UnreliableRemoteEvent",
	"BindableEvent",
	"BindableFunction",
	"ClickDetector",
	"ProximityPrompt",
	"JointInstance",
	"Constraint",
	"WeldConstraint",
	"NoCollisionConstraint",
	"BodyMover",
	"Sound",
	"Light",
	"Attachment",
	"Humanoid",
	"ParticleEmitter",
	"Fire",
	"Smoke",
	"Sparkles",
}

local function strippable(d: Instance): boolean
	for _, c in STRIP do
		if d:IsA(c) then
			return true
		end
	end
	return false
end

-- Analysis -------------------------------------------------------------------------------------

export type Lens = { part: BasePart, kinds: { [string]: boolean }, at: Vector3, inside: boolean }

export type Analysis = {
	root: BasePart?,
	rootCF: CFrame,
	seats: { { part: BasePart, at: Vector3, driver: boolean } },
	wheels: { { name: string, hub: BasePart, parts: { BasePart }, center: Vector3, radius: number } },
	lenses: { Lens },
	extra: { BasePart }, -- duplicate lens parts (merged into a lens above; destroyed on build)
	colliders: { BasePart },
	min: Vector3,
	max: Vector3,
	groundY: number, -- the wheels' contact plane (root space y)
	panel: BasePart?,
}

local function lowerName(p: Instance): string
	return string.lower(p.Name)
end

local function inGroup(p: Instance, name: string, top: Instance): boolean
	local node = p.Parent
	while node and node ~= top do
		if string.lower(node.Name) == name then
			return true
		end
		node = node.Parent
	end
	return false
end

-- What a lens part lights for (by its name, then by the group it's in).
local function lensKind(p: BasePart, top: Instance): string?
	local n = lowerName(p)
	if string.find(n, "^turn") or string.find(n, "indicator") or string.find(n, "blinker") then
		return "turn"
	elseif string.find(n, "^rev") then
		return "reverse"
	elseif string.find(n, "^brake") then
		return "brake"
	elseif string.find(n, "^headl") then
		return "head"
	elseif string.find(n, "^tail") then
		if inGroup(p, "brakes", top) or inGroup(p, "brake", top) then
			return "brake"
		elseif inGroup(p, "left", top) or inGroup(p, "right", top) then
			return "turn" -- (a kit's indicator groups reuse the tail lens)
		end
		return "tail"
	end
	return nil
end

local function extents(list: { BasePart }, frame: CFrame, skip: BasePart?, visibleOnly: boolean): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, p in list do
		if p ~= skip and (not visibleOnly or p.Transparency < 1) then
			local half = p.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local c = frame:PointToObjectSpace(
							p.CFrame:PointToWorldSpace(Vector3.new(sx * half.X, sy * half.Y, sz * half.Z))
						)
						lo = lo:Min(c)
						hi = hi:Max(c)
					end
				end
			end
		end
	end
	return lo, hi
end

function Rig.analyze(model: Model): Analysis
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	-- The Root: reuse an invisible PrimaryPart / "Root"; otherwise one at the bottom middle of the
	-- body, turned like the old PrimaryPart (or the model's pivot).
	local cand = model.PrimaryPart or model:FindFirstChild("Root")
	local root: BasePart? = nil
	local frame: CFrame
	if cand and cand:IsA("BasePart") then
		frame = cand.CFrame
		if cand.Transparency >= 0.95 and cand.Size.Magnitude < 6 then
			root = cand
		end
	else
		frame = model:GetPivot()
	end
	local colliders: { BasePart } = {}
	for _, p in parts do
		if p ~= root and p.CanCollide and not p:IsA("Seat") and not p:IsA("VehicleSeat") then
			table.insert(colliders, p)
		end
	end
	local useColliders = #colliders > 0
	local lo, hi = extents(if useColliders then colliders else parts, frame, root, not useColliders)
	if lo.X > hi.X then
		lo, hi = Vector3.new(-3.5, 0.8, -10), Vector3.new(3.5, 5.5, 10)
	end
	local rootCF = frame
	if not root then
		local shift = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
		rootCF = frame * CFrame.new(shift)
		lo -= shift
		hi -= shift
	end
	local function lp(v: Vector3): Vector3
		return rootCF:PointToObjectSpace(v)
	end

	-- Seats: the driver's first, then front to back, left to right.
	local seats = {}
	for _, p in parts do
		if p:IsA("Seat") or p:IsA("VehicleSeat") then
			table.insert(
				seats,
				{ part = p, at = lp(p.CFrame.Position), driver = p:IsA("VehicleSeat") or p.Name == "DriveSeat" }
			)
		end
	end
	table.sort(seats, function(a, b)
		if math.abs(a.at.Z - b.at.Z) > 0.8 then
			return a.at.Z < b.at.Z
		end
		return a.at.X < b.at.X
	end)
	for i, s in seats do
		if s.driver and i ~= 1 then
			table.remove(seats, i)
			table.insert(seats, 1, s)
			break
		end
	end
	for i, s in seats do
		s.driver = i == 1
	end

	-- Wheels: a "Wheels" container (one child per wheel), else parts named wheel / tire / tyre / rim.
	local wheels = {}
	local function addWheel(name: string, group: { BasePart })
		if #group == 0 then
			return
		end
		local hub: BasePart? = nil
		for _, p in group do
			local n = lowerName(p)
			if (string.find(n, "tire") or string.find(n, "tyre")) and p.Transparency < 1 then
				hub = p
				break
			end
		end
		if not hub then
			local best = -1
			for _, p in group do
				local v = p.Size.X * p.Size.Y * p.Size.Z
				if p.Transparency < 1 and v > best then
					hub, best = p, v
				end
			end
		end
		local h = hub or group[1]
		local s = h.Size
		-- (A tyre lies on its side: its two equal dimensions are the diameter.)
		local d = if math.abs(s.Y - s.Z) < 0.05
			then s.Y
			elseif math.abs(s.X - s.Y) < 0.05 then s.X
			else math.max(s.Y, s.Z)
		table.insert(wheels, { name = name, hub = h, parts = group, center = lp(h.CFrame.Position), radius = d / 2 })
	end
	local container = model:FindFirstChild("Wheels")
	if container then
		for _, w in container:GetChildren() do
			local group = {}
			if w:IsA("BasePart") then
				table.insert(group, w)
			end
			for _, d in w:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(group, d)
				end
			end
			addWheel(w.Name, group)
		end
	else
		local quads: { [string]: { BasePart } } = {}
		for _, p in parts do
			local n = lowerName(p)
			if
				string.find(n, "wheel")
				or string.find(n, "tire")
				or string.find(n, "tyre")
				or string.find(n, "^rim")
			then
				local at = lp(p.CFrame.Position)
				local key = (if at.Z < 0 then "F" else "R") .. (if at.X < 0 then "L" else "R")
				quads[key] = quads[key] or {}
				table.insert(quads[key], p)
			end
		end
		for _, key in { "FL", "FR", "RL", "RR" } do
			if quads[key] then
				addWheel(key, quads[key])
			end
		end
	end
	if #wheels < 3 then
		table.clear(wheels)
	end
	local groundY = lo.Y
	if #wheels > 0 then
		local sum = 0
		for _, w in wheels do
			sum += w.center.Y - w.radius
		end
		groundY = sum / #wheels
	end

	-- Lamp lenses, merged by spot (stray Neon counts too: front end = head, back end = tail).
	local seatSet = {}
	for _, s in seats do
		seatSet[s.part] = true
	end
	local lenses: { Lens } = {}
	local extra: { BasePart } = {}
	for _, p in parts do
		if seatSet[p] then
			continue
		end
		local kind = lensKind(p, model)
		if not kind and p.Material == Enum.Material.Neon then
			local z = lp(p.CFrame.Position).Z
			kind = if z < lo.Z * 0.75 then "head" elseif z > hi.Z * 0.75 then "tail" else nil
		end
		if not kind then
			continue
		end
		local at = lp(p.CFrame.Position)
		local merged = false
		for _, l in lenses do
			if (l.at - at).Magnitude < 0.12 and (l.part.Size - p.Size).Magnitude < 0.08 then
				l.kinds[kind] = true
				table.insert(extra, p)
				merged = true
				break
			end
		end
		if not merged then
			table.insert(lenses, { part = p, kinds = { [kind] = true }, at = at, inside = false })
		end
	end
	-- A lens sitting inside a bigger one (a reversing strip in the tail lamp) only shows while lit.
	for _, a in lenses do
		for _, b in lenses do
			if a ~= b then
				local rel = b.part.CFrame:PointToObjectSpace(a.part.CFrame.Position)
				local half = b.part.Size / 2 + Vector3.new(0.06, 0.06, 0.06)
				local va = a.part.Size.X * a.part.Size.Y * a.part.Size.Z
				local vb = b.part.Size.X * b.part.Size.Y * b.part.Size.Z
				if
					va < vb
					and math.abs(rel.X) <= half.X
					and math.abs(rel.Y) <= half.Y
					and math.abs(rel.Z) <= half.Z
				then
					a.inside = true
				end
			end
		end
	end

	-- The gauges: a thin panel in front of the driver.
	local panel = nil
	local drv = seats[1]
	if drv then
		for _, p in parts do
			local at = lp(p.CFrame.Position)
			local s = p.Size
			if
				p ~= root
				and math.abs(at.X - drv.at.X) < 0.7
				and at.Z < drv.at.Z - 1.4
				and at.Z > drv.at.Z - 3.8
				and at.Y > drv.at.Y + 0.9
				and at.Y < drv.at.Y + 2.3
				and math.min(s.X, s.Y, s.Z) < 0.2
				and math.max(s.X, s.Y, s.Z) < 2.5
			then
				panel = p
				break
			end
		end
	end

	return {
		root = root,
		rootCF = rootCF,
		seats = seats,
		wheels = wheels,
		lenses = lenses,
		extra = extra,
		colliders = colliders,
		min = lo,
		max = hi,
		groundY = groundY,
		panel = panel,
	}
end

-- Build --------------------------------------------------------------------------------------------

local function invisible(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Anchored = false
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

-- Seats ----------------------------------------------------------------------------------------
-- Whoever sits in one sees from their head (client Avatar: SEATED_EYE under it), so where the
-- driver's seat is is where first person looks out from. Studs, root space (the nose is -Z).
local SEAT_HEAD = 2.7 -- a seated head over its seat (the eye: 2.2)
local SEAT_BEHIND = 0.1 -- of the body's length: a driver's seat further behind its middle isn't one
local SEAT_NEAR = 2.6 -- made-up front seats sit this far behind where the cabin's glass starts...
local SEAT_FAR = 4.5 -- ...to this (the kits' own: 3.4 to 5.7 behind theirs)
-- Made-up seats the glass alone can't place: by the model's PoliceKind (else its name), how far
-- behind the front of the cabin's glass the front seats go.
local SEAT_SETBACK: { [string]: number } = {
	-- Career's armored truck (the store's SwatSUV, no seats in it): an upright windscreen and a
	-- short cab right behind it (its door mirrors are half a stud behind the glass's front edge),
	-- the box for the squad behind that.
	SUV = 2.8,
	SwatSUV = 2.8,
}

-- The cabin's windows (root space): the band of height they span, and how far forward and back
-- they reach. A window is long along the car and a band of its height: not a lamp's lens, a light
-- bar's cover or a see-through shell. nil: no glass to go by.
local function windows(
	model: Model,
	rcf: CFrame,
	height: number
): { lo: number, hi: number, front: number, back: number }?
	local lo, hi, front, back = math.huge, -math.huge, math.huge, -math.huge
	for _, d in model:GetDescendants() do
		if
			d:IsA("BasePart")
			and d.Material ~= Enum.Material.Neon
			and (d.Material == Enum.Material.Glass or (d.Transparency >= 0.2 and d.Transparency < 0.95))
		then
			local c = rcf:ToObjectSpace(d.CFrame)
			local s = d.Size
			local ey = math.abs(c.XVector.Y) * s.X + math.abs(c.YVector.Y) * s.Y + math.abs(c.ZVector.Y) * s.Z
			local ez = math.abs(c.XVector.Z) * s.X + math.abs(c.YVector.Z) * s.Y + math.abs(c.ZVector.Z) * s.Z
			if ez >= 2 and ey >= 0.6 and ey <= height * 0.5 then
				lo = math.min(lo, c.Y - ey / 2)
				hi = math.max(hi, c.Y + ey / 2)
				front = math.min(front, c.Z - ez / 2)
				back = math.max(back, c.Z + ez / 2)
			end
		end
	end
	return if lo < hi then { lo = lo, hi = hi, front = front, back = back } else nil
end

export type Built = { [string]: any }

-- Clone `template`, strip it, and rig it with its contact plane at `at` (the ground under the
-- body's middle, facing the car's front, -Z). `data` = Shared.Vehicles. With `adopt` there's no
-- clone: `template` itself is stripped and rigged, in the world as it stands (FreeCar's opts.adopt).
function Rig.build(template: Model, at: CFrame, data: any, adopt: boolean?): Built
	local model = if adopt then template else template:Clone()
	-- Code, network and old physics out first.
	for _, d in model:GetDescendants() do
		if d.Parent and strippable(d) then
			d:Destroy()
		end
	end
	local info = Rig.analyze(model)
	for _, p in info.extra do
		p:Destroy()
	end
	local rootPart: BasePart
	if info.root then
		rootPart = info.root
	else
		local r = Instance.new("Part")
		r.Name = "FreeCarRoot"
		r.Size = Vector3.one
		r.CFrame = info.rootCF
		r.Parent = model
		rootPart = r
	end
	rootPart.Transparency = 1
	model.PrimaryPart = rootPart
	-- Root = contact plane * Lift (the root sits -groundY above the plane the wheels stand on).
	local g = info.groundY
	local lift = CFrame.new(0, -g, 0)
	model:PivotTo(at * lift * info.rootCF:ToObjectSpace(model:GetPivot()))
	local rcf = rootPart.CFrame

	-- Seats: plain Seats (no VehicleSeat), never sat on by touch.
	local seats: { Seat } = {}
	local seatAt: { Vector3 } = {} -- root space
	local len = info.max.Z - info.min.Z
	local midZ = (info.max.Z + info.min.Z) / 2
	-- Its own seats are used only if the driver's is where a driver sits: inside the body, and not
	-- behind its middle (a prop's stray seat, a kit's on a body it wasn't made for: the view from
	-- it is out of the boot, or the road beside the car). Otherwise they all go, and it gets four
	-- made up as a car with none does.
	local dropped = 0
	local own = info.seats[1]
	if own then
		local a = own.at
		local inside = a.X > info.min.X
			and a.X < info.max.X
			and a.Z > info.min.Z
			and a.Z < info.max.Z
			and a.Y > info.min.Y - 1
			and a.Y < info.max.Y
		if not inside or a.Z > midZ + len * SEAT_BEHIND then
			dropped = #info.seats
			for _, s in info.seats do
				if s.part ~= rootPart then
					s.part:Destroy()
				end
			end
			table.clear(info.seats)
			info.panel = nil -- (the gauges were looked for in front of that seat)
		end
	end
	for _, s in info.seats do
		local seat: Seat
		local old = s.part
		if old:IsA("VehicleSeat") then
			local new = Instance.new("Seat")
			new.Name = old.Name
			new.Size = old.Size
			new.CFrame = old.CFrame
			new.Parent = old.Parent
			old:Destroy()
			seat = new
		else
			seat = old :: Seat
		end
		table.insert(seats, seat)
		table.insert(seatAt, s.at)
	end
	local cabin = windows(model, rcf, info.max.Y - info.min.Y)
	local made = #seats == 0
	if made then
		-- (A prop car with no seats: four, a front and a back bench. The height from its side
		-- windows: a seated head is SEAT_HEAD over the seat, and it goes at the windows' middle (a
		-- third of the way up the box put the police cruiser's driver's head in its roof, the light
		-- bar on top counting). No windows: a third of the way up, the head kept a stud under the
		-- top either way.)
		local hx = (info.max.X - info.min.X) / 2
		local height = info.max.Y - info.min.Y
		local y = if cabin
			then (cabin.lo + cabin.hi) / 2 + (cabin.hi - cabin.lo) * 0.1 - SEAT_HEAD
			else info.min.Y + height * 0.3
		y = math.max(math.min(y, info.max.Y - 1 - SEAT_HEAD), info.min.Y + 0.2)
		-- Front to back: a hair ahead of the body's middle is a saloon's front seat (bonnet, cabin,
		-- boot). A cabin that isn't in the middle is found by its glass (a van's or a truck's cab up
		-- at the front, the load behind it): the front seats go SEAT_NEAR..SEAT_FAR behind where the
		-- windscreen starts, whatever the middle says. (They were always at the middle: the armored
		-- truck's driver sat in the back of it, looking at the cab from behind.) The back bench
		-- keeps its distance behind them.
		local z = midZ - 0.02 * len
		-- (Glass from the nose on, or only by the tail, is no windscreen: the middle, then.)
		local screen = if cabin then (cabin.front - info.min.Z) / len else 0
		if cabin and screen > 0.1 and screen < 0.6 then
			local kind = model:GetAttribute("PoliceKind")
			local set = (if typeof(kind) == "string" then SEAT_SETBACK[kind] else nil) or SEAT_SETBACK[model.Name]
			z = cabin.front + (set or math.clamp(z - cabin.front, SEAT_NEAR, SEAT_FAR))
		end
		for i, p in { { -1, 0 }, { 1, 0 }, { -1, 0.22 }, { 1, 0.22 } } do
			local pos = Vector3.new(p[1] * hx * 0.42, y, z + p[2] * len)
			local seat = Instance.new("Seat")
			seat.Name = if i == 1 then "DriveSeat" else "Passenger" .. (i - 1)
			seat.Size = Vector3.new(1.2, 0.06, 1.2)
			seat.CFrame = rcf * CFrame.new(pos)
			seat.Parent = model
			table.insert(seats, seat)
			table.insert(seatAt, pos)
		end
	end
	for i, seat in seats do
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CanTouch = false
		seat.CanQuery = false
		seat.Disabled = false
		seat:SetAttribute("FreeCarSeat", i) -- (1 = the driver's)
	end
	-- The armored truck's body is a shell with no cab modelled in it, and from a seat inside it
	-- the shell is drawn across the windscreen (the lead: "my camera is put like in the back
	-- instead of in the front seat looking out the window"). Its opaque parts whose box holds a
	-- rider's eye are marked HideFromInside: the client hides those from whoever sits in it, in
	-- first person only (client FreeCar.shellStep). The template was to carry the mark; it
	-- doesn't (2026-12-13: not one part in the place has it), so it's worked out here.
	local shellKind = model:GetAttribute("PoliceKind")
	if made and (SEAT_SETBACK[model.Name] or (typeof(shellKind) == "string" and SEAT_SETBACK[shellKind])) then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.5 then
				local half = d.Size / 2
				for _, pos in seatAt do
					local l = d.CFrame:PointToObjectSpace(rcf:PointToWorldSpace(pos + Vector3.new(0, 2.2, 0)))
					if math.abs(l.X) <= half.X and math.abs(l.Y) <= half.Y and math.abs(l.Z) <= half.Z then
						d:SetAttribute("HideFromInside", true)
						break
					end
				end
			end
		end
	end

	-- Wheels on motors (axles along the root's X); their other parts welded to the tyre.
	local wheelParts: { [BasePart]: boolean } = {}
	local wheels = {}
	for _, w in info.wheels do
		local hub = w.hub
		local c = w.center
		local hubCF = rcf * CFrame.new(c)
		local m = Instance.new("Motor6D")
		m.Name = "FreeCarWheel"
		m.Part0 = rootPart
		m.Part1 = hub
		m.C0 = CFrame.new(c)
		m.C1 = hub.CFrame:ToObjectSpace(hubCF)
		m:SetAttribute("Front", c.Z < 0)
		m:SetAttribute("Left", c.X < 0)
		m:SetAttribute("Radius", w.radius)
		m.Parent = hub
		wheelParts[hub] = true
		for _, p in w.parts do
			if p ~= hub and p.Parent then
				wheelParts[p] = true
				if p.Transparency < 1 then
					weld(hub, p)
				else
					weld(rootPart, p) -- (an invisible placeholder doesn't need to spin)
				end
			end
		end
		table.insert(wheels, { motor = m, front = c.Z < 0, left = c.X < 0, radius = w.radius })
	end

	-- One assembly: everything else welded to the Root. Only the colliders query / collide.
	local colliders = {}
	local isCollider = {}
	for _, c in info.colliders do
		isCollider[c] = true
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d ~= rootPart and not wheelParts[d] then
				weld(rootPart, d)
			end
			d.Anchored = d == rootPart
			d.Massless = d ~= rootPart
			d.CanTouch = false
			if isCollider[d] then
				table.insert(colliders, d)
			else
				d.CanCollide = false
				d.CanQuery = false
			end
		end
	end
	rootPart.CanCollide = false
	rootPart.CanQuery = false
	-- A model with nothing in it that collides (a mesh body and no more: the store's SWAT SUV)
	-- would be solid to nobody, parked: walked through, and no round's or blade's to find. It gets
	-- a hull: its body's box, off the ground by what the wheels stand it up.
	if #colliders == 0 then
		local size = info.max - info.min
		local clear = math.min(1, size.Y * 0.2)
		local hull = invisible(
			"FreeCarHull",
			Vector3.new(size.X, size.Y - clear, size.Z),
			rcf * CFrame.new((info.min + info.max) / 2 + Vector3.new(0, clear / 2, 0)),
			model
		)
		hull.CanCollide = true
		hull.CanQuery = true
		weld(rootPart, hull)
		table.insert(colliders, hull)
	end

	-- Door spots: just outside each seat, with the E prompt.
	local hx = math.max(-info.min.X, info.max.X)
	local doors: { BasePart } = {}
	local prompts: { ProximityPrompt } = {}
	for i, s in seatAt do
		local side = if s.X < 0 then -1 else 1
		local spot = invisible(
			"FreeCarDoor",
			Vector3.new(0.4, 0.4, 0.4),
			rcf * CFrame.new(side * (hx + 0.4), s.Y + 1.1, s.Z),
			model
		)
		weld(rootPart, spot)
		spot:SetAttribute("Seat", i)
		local p = Instance.new("ProximityPrompt")
		p.Name = "FreeCarDoor"
		p.ActionText = if i == 1 then "Drive" else "Get in"
		p.ObjectText = if i == 1 then "Driver's door" elseif s.Z < seatAt[1].Z + 1 then "Passenger door" else "Back door"
		p.KeyboardKeyCode = Enum.KeyCode.E
		p.GamepadKeyCode = Enum.KeyCode.ButtonX
		p.HoldDuration = 0 -- (a press: in at once)
		p.MaxActivationDistance = 5.5
		p.RequiresLineOfSight = false
		p.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
		p:SetAttribute("Seat", i)
		p.Parent = spot
		table.insert(doors, spot)
		table.insert(prompts, p)
	end

	-- Lamps ---------------------------------------------------------------------------------------
	-- One emitter per side for a kind (its lenses' middle on that side), or a made-up corner.
	local function sides(kind: string, fallback: (side: number) -> Vector3): { Vector3 }
		local out = {}
		for _, side in { -1, 1 } do
			local sum, n = Vector3.zero, 0
			for _, l in info.lenses do
				if l.kinds[kind] and l.part.Parent and (l.at.X < 0) == (side < 0) then
					sum += l.at
					n += 1
				end
			end
			table.insert(out, if n > 0 then sum / n else fallback(side))
		end
		return out
	end
	local heads = {}
	local headY = info.min.Y + (info.max.Y - info.min.Y) * 0.4
	local headAt = sides("head", function(side)
		return Vector3.new(side * (hx - 0.9), headY, info.min.Z + 0.1)
	end)
	local function headBeam(a: Vector3): BasePart
		local beam = invisible(
			"HeadBeam",
			Vector3.new(0.3, 0.3, 0.3),
			-- (1.2 ahead of the lens, clear of the bumper: the shadowed long throw starts outside the body)
			rcf * CFrame.new(a + Vector3.new(0, 0, -1.2)) * CFrame.Angles(math.rad(-4), 0, 0),
			model
		)
		weld(rootPart, beam)
		return beam
	end
	local function headLight(beam: BasePart, layer: { any })
		local l = Instance.new("SpotLight")
		l.Name = layer[1]
		l.Face = Enum.NormalId.Front
		l.Angle = layer[2]
		l.Range = layer[3]
		l.Brightness = layer[4]
		l.Shadows = layer[5]
		l.Color = data.HeadColor
		l.Enabled = false
		l.Parent = beam
		table.insert(heads, l)
	end
	-- A layer a side, but for the ones marked `one` (layer[6]): a single light at the middle of the
	-- nose (Vehicles.HeadLayers: the fewer lights that move, the less the engine has to relight).
	local middle: BasePart? = nil
	for _, a in headAt do
		local beam = headBeam(a)
		for _, layer in data.HeadLayers do
			if not layer[6] then
				headLight(beam, layer)
			end
		end
	end
	for _, layer in data.HeadLayers do
		if layer[6] then
			middle = middle or headBeam((headAt[1] + headAt[2]) / 2)
			headLight(middle :: BasePart, layer)
		end
	end
	local tails, brakes, reverses = {}, {}, {}
	local tailY = info.min.Y + (info.max.Y - info.min.Y) * 0.4
	local tailAt = sides("tail", function(side)
		return Vector3.new(side * (hx - 0.6), tailY, info.max.Z - 0.1)
	end)
	for _, a in tailAt do
		local e =
			invisible("TailLamp", Vector3.new(0.3, 0.3, 0.3), rcf * CFrame.new(a + Vector3.new(0, 0, 0.45)), model)
		weld(rootPart, e)
		local tail = Instance.new("PointLight")
		tail.Name = "Tail"
		tail.Color = Color3.fromRGB(255, 40, 24)
		tail.Range = 7
		tail.Brightness = 0.6
		tail.Shadows = false
		tail.Enabled = false
		tail.Parent = e
		table.insert(tails, tail)
		local brake = Instance.new("PointLight")
		brake.Name = "Brake"
		brake.Color = Color3.fromRGB(255, 30, 18)
		brake.Range = 11
		brake.Brightness = 1.7
		brake.Shadows = false
		brake.Enabled = false
		brake.Parent = e
		table.insert(brakes, brake)
		local rev = Instance.new("SpotLight")
		rev.Name = "Reverse"
		rev.Face = Enum.NormalId.Back
		rev.Angle = 100
		rev.Range = 16
		rev.Brightness = 0.9
		rev.Shadows = false
		rev.Color = Color3.fromRGB(255, 244, 228)
		rev.Enabled = false
		rev.Parent = e
		table.insert(reverses, rev)
	end
	local lenses = {}
	for _, l in info.lenses do
		if l.part.Parent then
			table.insert(lenses, { part = l.part, kinds = l.kinds, inside = l.inside, color = l.part.Color })
		end
	end

	-- The gauges' faint glow: Neon over the panel and a soft SurfaceLight toward the driver (nothing
	-- that would light up the windscreen in front of them). Only on a car with a panel of its own:
	-- a guessed spot floated over the hood of anything shaped otherwise (the police cruiser, the
	-- armored SUV, the town's parked cars: an orange card in the windscreen).
	local dash: BasePart? = nil
	local dashLight: SurfaceLight? = nil
	local drv = seatAt[1]
	if drv and info.panel and info.panel.Parent then
		local eye = rcf:PointToWorldSpace(drv + Vector3.new(0, 2.2, 0))
		local pc = info.panel.CFrame.Position
		local toDriver = (eye - pc).Unit
		local panelCF = CFrame.lookAt(pc + toDriver * 0.035, eye)
		local s = info.panel.Size
		local size = Vector3.new(math.max(s.X, s.Z) * 0.92, s.Y * 0.8, 0.02)
		local glow = invisible("DashGlow", size, panelCF, model)
		glow.Material = Enum.Material.Glass
		glow.Color = Color3.fromRGB(120, 84, 40)
		weld(rootPart, glow)
		local sl = Instance.new("SurfaceLight")
		sl.Face = Enum.NormalId.Front -- (lookAt: Front faces the driver)
		sl.Angle = 70
		sl.Range = 3
		sl.Brightness = 0.35
		sl.Color = Color3.fromRGB(255, 176, 96)
		sl.Shadows = false
		sl.Enabled = false
		sl.Parent = glow
		dash, dashLight = glow, sl
	end

	-- What drives it while it moves (off while parked: then the Root is anchored).
	local att = Instance.new("Attachment")
	att.Name = "FreeCarDrive"
	att.Parent = rootPart
	local align = Instance.new("AlignPosition")
	align.Name = "FreeCarPosition"
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = att
	-- (data.Car.Follow, Shared.Vehicles' CAR_QUICK: not rigid, a spring this responsive. A rigid
	-- AlignPosition carries the body no faster than about 72 studs/s: seen in Studio 2026-12-14,
	-- the sim at 86 and the body at 72, falling behind it and coasting on after it had stopped.
	-- A car that topped 62 never met that; one that tops 90 would. This one keeps up, a stud
	-- behind at 90, and the body has a real velocity. nil: rigid, as it was.)
	local follow = data.Car.Follow
	align.RigidityEnabled = follow == nil
	if follow then
		align.Responsiveness = follow
	end
	align.MaxForce = math.huge
	align.MaxVelocity = math.huge
	align.Position = rcf.Position
	align.Enabled = false
	align.Parent = rootPart
	local orient = Instance.new("AlignOrientation")
	orient.Name = "FreeCarOrientation"
	orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orient.Attachment0 = att
	orient.RigidityEnabled = true
	orient.MaxTorque = math.huge
	orient.MaxAngularVelocity = math.huge
	orient.CFrame = rcf
	orient.Enabled = false
	orient.Parent = rootPart

	-- The sim's view: wheel contact points and the body, relative to the contact plane.
	local simWheels = {}
	local radius
	if #info.wheels > 0 then
		local sum = 0
		for _, w in info.wheels do
			table.insert(simWheels, Vector3.new(w.center.X, 0, w.center.Z))
			sum += w.radius
		end
		radius = sum / #info.wheels
	else
		local wx = hx - 0.6
		local hz = (info.max.Z - info.min.Z) / 2
		local mz = (info.max.Z + info.min.Z) / 2
		for _, p in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			table.insert(simWheels, Vector3.new(p[1] * wx, 0, mz + p[2] * hz * 0.62))
		end
		radius = 0.8
	end
	local seatSim = {}
	for _, s in seatAt do
		table.insert(seatSim, s - Vector3.new(0, g, 0))
	end

	return {
		Model = model,
		Root = rootPart,
		Seats = seats,
		SeatAt = seatSim, -- relative to the contact plane (the sim's pivot)
		-- (for FreeCar's debug: were the seats made up, how many of its own were dropped, and the
		-- windows they went by, heights over the contact plane)
		SeatsMade = made,
		SeatsDropped = dropped,
		Cabin = if cabin then { lo = cabin.lo - g, hi = cabin.hi - g, front = cabin.front, back = cabin.back } else nil,
		Doors = doors,
		Prompts = prompts,
		Wheels = wheels,
		Colliders = colliders,
		Heads = heads,
		Tails = tails,
		Brakes = brakes,
		Reverses = reverses,
		Lenses = lenses,
		Dash = dash,
		DashLight = dashLight,
		Align = align,
		Orient = orient,
		Lift = lift, -- Root = sim pose * Lift
		SimWheels = simWheels,
		Radius = radius,
		BoxMin = info.min - Vector3.new(0, g, 0),
		BoxMax = info.max - Vector3.new(0, g, 0),
		state = {},
	}
end

-- Lamps on / off (only what changed). lights = headlights + tails; dash = the gauges' glow.
function Rig.lamps(b: Built, lights: boolean, braking: boolean, reversing: boolean, dash: boolean)
	local st = b.state
	if st.lights ~= lights then
		st.lights = lights
		for _, l in b.Heads do
			l.Enabled = lights
		end
		for _, l in b.Tails do
			l.Enabled = lights
		end
	end
	if st.braking ~= braking then
		st.braking = braking
		for _, l in b.Brakes do
			l.Enabled = braking
		end
	end
	if st.reversing ~= reversing then
		st.reversing = reversing
		for _, l in b.Reverses do
			l.Enabled = reversing
		end
	end
	if st.dash ~= dash then
		st.dash = dash
		if b.DashLight then
			b.DashLight.Enabled = dash
		end
		if b.Dash then
			b.Dash.Material = if dash then Enum.Material.Neon else Enum.Material.Glass
			b.Dash.Transparency = if dash then 0.55 else 1
		end
	end
	for _, l in b.Lenses do
		local k = l.kinds
		local lit = if (k.head and lights)
				or (k.brake and braking)
				or (k.reverse and reversing)
			then "full"
			elseif k.tail and lights then "dim"
			else "off"
		if l.lit ~= lit then
			l.lit = lit
			local p = l.part
			if lit == "off" then
				p.Material = Enum.Material.Glass
				p.Color = l.color
				p.Transparency = if l.inside then 1 else 0
			else
				p.Material = Enum.Material.Neon
				p.Color = if lit == "full" then l.color else l.color:Lerp(Color3.new(0, 0, 0), 0.55)
				p.Transparency = 0
			end
		end
	end
end

return Rig
