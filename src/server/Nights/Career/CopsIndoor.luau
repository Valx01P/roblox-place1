-- ModuleScript → Server.Nights.Career.CopsIndoor
-- The police indoors, for Career/Cops (its helper, as Career/CopTiers is: not one of Career/init's
-- parts). 2026-12-15, the owner: "also it seems to me the police dont know how to navigate indoor
-- spaces as they'd get stuck or wouldnt enter the buildings im in or would have trouble doing so",
-- and "if you're inside a building, cops should be able to get to you, any kind of building".
--
--   Indoor.ON                         the switch (COPS_INDOORS below)
--   Indoor.bind(kit)                  Cops' own helpers and tables, by name (Cops.init)
--   Indoor.moveTo(o, goal, speed, t)  Cops.moveTo's whole job, the switch on (Getting about)
--   Indoor.level(o, goal)             is that spot on the floor he's on
--   Indoor.sweep(o, around)           a hunt's next spot round where they were lost
--   Indoor.set(on)                    the switch, in a running game
--   Indoor.debug(player, arg)         career cops indoor ... (the test bench: see `bench`)

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)

-- The switch. false: officers walk as they did until 2026-12-15 (Cops' own moveTo, word for word).
local COPS_INDOORS = true

local Indoor = {}
Indoor.ON = COPS_INDOORS

local K: any = nil -- (Cops' kit: Indoor.bind)

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Indoor.bind(kit: any)
	K = kit
end

local function houses(): { any }
	local map = K.map()
	return (map and map.Houses) or {}
end

local function houseOf(id: string): any?
	for _, h in houses() do
		if string.lower(tostring(h.id)) == string.lower(id) then
			return h
		end
	end
	return nil
end

-- A room's own spot: where someone would stand in it.
local function roomSpot(room: any, i: number?): Vector3?
	local list = {}
	for _, cf in room.people or {} do
		table.insert(list, cf.Position)
	end
	for _, cf in room.loot or {} do
		table.insert(list, cf.Position)
	end
	if #list == 0 then
		return nil
	end
	return list[math.clamp(i or 1, 1, #list)]
end

-- Getting about ------------------------------------------------------------------------------------
-- Cops.moveTo hands every walk here when the switch is on (Indoor.moveTo). An officer then:
--   • walks straight only where his whole body can (Bystanders.clearWalk: a sphere his width, not
--     one ray down his middle), on his own floor, with floor under him all the way;
--   • else follows a path, each waypoint ticked off only when he's at it on its own level (under
--     an upstairs spot isn't at it);
--   • is routed through shut doors. Every door leaf in the town carries a PathfindingModifier
--     (PassThrough) while it's shut, labelled CopDoor (it opens) or CopForce (it's locked, or it's
--     boards nailed over a doorway). An officer's path pays DOOR_COST or FORCE_COST to go through
--     one, so an open way round is taken first; one who's only looking round can't go through a
--     CopForce at all. Everyone else's paths price both labels at math.huge (Residents' walker,
--     Steer.costs for the creatures, Monster): a shut door is the wall to them it always was;
--   • at a shut door on his way stops short of it and opens it (the door's own set(true): its
--     creak, its swing) or, locked and he's after someone, tries it and breaks it in
--     (Tools.blowDoor: the axe's last blow, with its sound and splinters), unlocks it (his own
--     station's; a steel one, slower) or has the boards off (Tools.blowBoards). One officer to a
--     door: the rest wait behind him. Vault doors and the cultists' cell are never his to open;
--   • with no way found tries nearer things, a rung at a time (rungGoal), and with none of them
--     says so (o.noPath, as before: Cops' Hunt and Walk go on to another spot) and stands: he
--     never walks at a wall;
--   • watches his own ground (the watchdog in Indoor.moveTo).

-- (AgentRadius: Cops' own was 1.2, and at 1.2, and at 1.1, no path gets into a ranch house's
-- bedroom at all: measured live, 2026-12-15. At 1, his root's own half width, it does.)
local AGENT = {
	AgentRadius = 1,
	AgentHeight = 5.2,
	AgentCanJump = false,
	AgentCanClimb = false,
	WaypointSpacing = 4,
}
-- ...and where that finds no way, the same asked once more for a thinner man: the abandoned house's
-- stair lands between a wall and the stairwell's rail 2.6 studs apart, and at 1, 0.85 and 0.7 no
-- path gets from its front door to any room upstairs; at 0.5 it does (measured live, 2026-12-15).
-- His body's still its own width: the watchdog's step to one side is for the corners he clips.
local NARROW = 0.5
-- (The two labels are also named, at math.huge, in Steer.costs, Residents' walker and Monster.)
local DOOR_LABEL, FORCE_LABEL = "CopDoor", "CopForce"
local DOOR_COST = 20 -- a stud through a shut door's leaf, in studs of open floor (a leaf is 0.3 thick)
local FORCE_COST = 200 -- ...through a locked one, or boards
local PATH_GAP = 0.6 -- seconds between one officer's paths (Cops' own figure)
local PATH_STILL = 2 -- ...when where he's going hasn't moved
local PATHS_A_SECOND = 10 -- every officer's together (a bucket of 4)
local WP_REACH = 1.8
local GATE_STAND = 2.6 -- studs off a door he stops to open it (the leaf swings 4)
local GATE_MAX = 14 -- seconds one door can have him before it's given up as stuck
local OPEN_BEAT, KICK_BEAT, KEY_BEAT, RAM_BEAT, BOARDS_BEAT = 0.35, 0.9, 0.7, 2.5, 1.2
-- The watchdog: seconds with no ground made (a stud) while he's meant to be walking.
local STUCK_REPLAN = 1.5 -- a door in front of him: it's his to open. Else a fresh path, no straight lines
local STUCK_STEP = 3 -- a step to one side (the other side the next time)
local STUCK_SKIP = 4.5 -- on to the waypoint after
local STUCK_JUMP = 7 -- stood two waypoints on, if no player can see either spot (jumped below)
local CAMERA_ROOM = 25 -- studs round a player nobody is ever put by hand (their camera's boom)

local stats = {
	paths = 0, -- ComputeAsync calls
	peak = 0, -- the most in any one second
	failed = 0, -- ...that found no way
	narrow = 0, -- ...that found one only as a thinner man (NARROW)
	gaveUp = 0, -- every rung tried, none found
	opened = 0,
	unlocked = 0,
	kicked = 0,
	rammed = 0,
	boards = 0,
	blocked = 0, -- doors given up as stuck
	replans = 0,
	sidesteps = 0,
	skips = 0,
	teleports = 0,
}
Indoor.stats = stats
local jumped: { string } = {} -- each teleport: who, from, to

local rng = Random.new()

local walkRay = RaycastParams.new()
walkRay.FilterType = Enum.RaycastFilterType.Exclude
walkRay.IgnoreWater = true

local function rays(): RaycastParams
	walkRay.FilterDescendantsInstances = K.bodies()
	return walkRay
end

local function sfx(name: string, at: Vector3, opts: any)
	Net.Event:FireAllClients("Sfx", name, at, opts)
end

-- The floor at `p`'s own level (p: a floor point, or someone's middle).
local function floorAt(p: Vector3): Vector3
	local hit = workspace:Raycast(p + Vector3.new(0, 1.5, 0), Vector3.new(0, -14, 0), rays())
	return if hit then hit.Position else p
end

-- `y` (a floor point's, or a body's middle) is on the floor someone whose root is at `rootY`,
-- `lift` above his feet, stands on.
local function sameLevel(rootY: number, y: number, lift: number): boolean
	local up = y - (rootY - lift)
	return up > -2.5 and up < lift + 2.5
end

local budget = { tokens = 4, at = 0, sec = 0, n = 0 }

local function spend(t: number): boolean
	budget.tokens = math.min(4, budget.tokens + (t - budget.at) * PATHS_A_SECOND)
	budget.at = t
	if budget.tokens < 1 then
		return false
	end
	budget.tokens -= 1
	stats.paths += 1
	local sec = math.floor(t)
	if sec ~= budget.sec then
		budget.sec, budget.n = sec, 0
	end
	budget.n += 1
	stats.peak = math.max(stats.peak, budget.n)
	return true
end

-- The doors (and boarded doorways): one row each.
--   kind "door": state (Search.door's), leaf, grade "wood" | "metal", own (the police station's)
--   kind "boards": cf, size (the model's box)
--   parts, mods: what's solid in it and the modifier on each · shut: in the way just now
--   by, byAt: the officer at it · dead: now() till when it's left alone (it wouldn't open)
local gates: { any } = {}
local gateMap: any = nil
local gateCount, gateBoards = 0, 0
-- A stair's solid handrail: a thin beam sloping down its open side. The abandoned house's ends 2.2
-- studs over its cellar stair's bottom step, and the mesh, which wants 5.2 of headroom, cut that
-- step off the cellar floor: no path into the cellar at any width, and with the beam not solid, one
-- at once (measured live, 2026-12-15). The beam stays solid; the mesh is told to look through it,
-- under the shut door's label, which only the police's paths can cross. (The flats' and the
-- station's handrails are built not solid: nothing to do there.)
local rails = { parts = {} :: { BasePart }, mods = {} }
local gateSync = -1

local METAL = {
	[Enum.Material.Metal] = true,
	[Enum.Material.DiamondPlate] = true,
	[Enum.Material.CorrodedMetal] = true,
}

-- The navigation mesh doesn't look again at a part that's standing still when a modifier's put on
-- it or taken off: a wall given a PassThrough one stayed solid to ComputeAsync for 10 s, and was
-- walked through 0.1 s after its CanCollide was flipped and put back in the same frame (no physics
-- step in between: nothing can slip through it). Measured live on a test wall, 2026-12-15. Before
-- this the abandoned house's boarded doors, and every door shut again after it had been open, stayed
-- walls to every officer's path.
local function poke(part: BasePart)
	local solid = part.CanCollide
	part.CanCollide = not solid
	part.CanCollide = solid
end

local function mark(g: any, name: string?)
	for _, part in g.parts do
		local m = g.mods[part]
		if name and part.Parent then
			if not m or not m.Parent then
				m = Instance.new("PathfindingModifier")
				m.Name = "CopsIndoor"
				m.PassThrough = true
				m.Label = name
				m.Parent = part
				g.mods[part] = m
				poke(part)
			elseif m.Label ~= name then
				m.Label = name
				poke(part)
			end
		elseif m then
			m:Destroy()
			g.mods[part] = nil
			if part.Parent then
				poke(part)
			end
		end
	end
end

local function solidParts(model: Instance, leaf: BasePart?): { BasePart }
	local list: { BasePart } = {}
	if leaf then
		table.insert(list, leaf)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= leaf and d.CanCollide then
			table.insert(list, d)
		end
	end
	return list
end

local function buildGates()
	-- (A gate that's still there keeps its modifiers: boards coming off one doorway mustn't have
	-- every door in town taken off the mesh and put back.)
	local old: { [Instance]: any } = {}
	for _, g in gates do
		old[g.model] = g
	end
	table.clear(gates)
	local map = K.map()
	local list = houses()
	if map ~= gateMap then
		mark(rails, nil)
		table.clear(rails.parts)
		for _, d in workspace:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Handrail" and d.CanCollide then
				table.insert(rails.parts, d)
			end
		end
	end
	gateMap, gateCount = map, #list
	local stationHouse = map and type(map.PoliceStation) == "table" and map.PoliceStation.house
	for _, house in list do
		for i, model in house.doors or {} do
			local state = (house.doorStates or {})[i]
			local leaf = if type(state) == "table" then state.part else nil
			if typeof(model) == "Instance" and typeof(leaf) == "Instance" and leaf:IsA("BasePart") then
				local vault = model:GetAttribute("Kind") == "Vault" or model.Name == "VaultDoor"
				local cell = CollectionService:HasTag(model, "CareerCell")
					or CollectionService:HasTag(leaf, "CareerCell")
				local was = old[model]
				if was and was.kind == "door" and was.leaf == leaf then
					old[model] = nil
					table.insert(gates, was)
				elseif not vault and not cell then
					table.insert(gates, {
						kind = "door",
						model = model,
						state = state,
						leaf = leaf,
						grade = if METAL[leaf.Material] then "metal" else "wood",
						own = house == stationHouse,
						parts = solidParts(model, leaf),
						mods = {},
						pos = leaf.Position,
						shut = false,
						by = nil,
						byAt = 0,
						dead = 0,
					})
				end
			end
		end
	end
	local tagged = CollectionService:GetTagged("CareerBoards")
	gateBoards = #tagged
	for _, model in tagged do
		local was = old[model]
		if was and was.kind == "boards" then
			old[model] = nil
			table.insert(gates, was)
		elseif model:IsA("Model") and model:GetAttribute("Kind") == "Door" then
			local cf, size = model:GetBoundingBox()
			table.insert(gates, {
				kind = "boards",
				model = model,
				cf = cf,
				size = size,
				parts = solidParts(model, nil),
				mods = {},
				pos = cf.Position,
				shut = false,
				by = nil,
				byAt = 0,
				dead = 0,
			})
		end
	end
	for _, g in old do
		mark(g, nil)
	end
end

-- In the way just now. (A door mid-swing still is: the server's leaf stays put till the swing's
-- done, server/Motion.)
local function shut(g: any): boolean
	if g.kind == "boards" then
		return g.model.Parent ~= nil and not g.model:GetAttribute("Open")
	end
	local leaf = g.leaf
	return leaf.Parent ~= nil and leaf.CanCollide and (not g.state.open or g.state.busy == true)
end

local function forced(g: any): boolean
	return g.kind == "boards" or g.state.locked == true
end

local function syncGates(t: number)
	gateSync = t
	if K.map() ~= gateMap or #houses() ~= gateCount or #CollectionService:GetTagged("CareerBoards") ~= gateBoards then
		buildGates()
	end
	for _, g in gates do
		local on = shut(g)
		g.shut = on
		if g.kind == "door" then
			g.pos = g.leaf.Position
		end
		local name = if on and t >= g.dead then (if forced(g) then FORCE_LABEL else DOOR_LABEL) else nil
		if g.kind == "boards" and not on and g.model.Parent then
			-- (Boards that are off lie where they fell, loose and solid, in a heap on the threshold
			-- (Tools' dropBoards), and to the mesh the heap walled the doorway they'd just been
			-- taken off: both officers then went round the house to its other door. Measured live,
			-- 2026-12-15. The mesh looks through the planks; a body steps over them, as a player's does.)
			name = DOOR_LABEL
		end
		mark(g, name)
	end
	mark(rails, DOOR_LABEL)
end

-- A gate's plane: its middle, the way through it, the way along it, how wide and how tall.
local function planeOf(g: any): (Vector3, Vector3, Vector3, number, number)
	local cf: CFrame, size: Vector3 = g.cf, g.size
	if g.kind == "door" then
		cf, size = g.leaf.CFrame, g.leaf.Size
	end
	if size.X < size.Z then
		return cf.Position, cf.RightVector, cf.LookVector, size.Z, size.Y
	end
	return cf.Position, cf.LookVector, cf.RightVector, size.X, size.Y
end

-- Walking from `a` to `b` goes through `g`.
local function crosses(g: any, a: Vector3, b: Vector3): boolean
	local c, n, along, wide, tall = planeOf(g)
	local da, db = (a - c):Dot(n), (b - c):Dot(n)
	local at = b
	if da * db > 0 then
		if math.abs(db) > 0.8 then
			return false -- (both on his side of it)
		end
	else
		local k = if math.abs(da - db) > 1e-4 then da / (da - db) else 0
		at = a + (b - a) * k
	end
	return math.abs((at - c):Dot(along)) <= wide / 2 + 0.5 and math.abs(at.Y - c.Y) <= tall / 2 + 3.5
end

local function gateOn(a: Vector3, b: Vector3, t: number): any?
	for _, g in gates do
		if g.shut and t >= g.dead and (g.pos - a).Magnitude < 9 and crosses(g, a, b) and shut(g) then
			return g
		end
	end
	return nil
end

-- A shut door he's stood facing, right in front of him (the watchdog's: his way looked clear).
local function gateAhead(o: any, t: number): any?
	local me = o.root.Position
	local look = flat(o.root.CFrame.LookVector)
	if look.Magnitude < 0.01 then
		return nil
	end
	look = look.Unit
	for _, g in gates do
		if g.shut and t >= g.dead and (g.pos - me).Magnitude < 6 and shut(g) then
			local c, n, along, wide, tall = planeOf(g)
			local d = (me - c):Dot(n)
			if
				math.abs(d) < 2.4
				and math.abs((me - c):Dot(along)) <= wide / 2 + 0.5
				and math.abs(me.Y - c.Y) <= tall / 2 + 3.5
				and look:Dot(n) * d < -0.3
			then
				return g
			end
		end
	end
	return nil
end

-- After someone, or on a call to this very building, or the station's own at home: what's locked
-- between him and where he's going is his to force.
local function chasing(o: any, goal: Vector3): boolean
	if o.state == "Pursue" or o.state == "Hunt" or o.post then
		return true
	end
	local house = o.unit and o.unit.house
	return o.state == "Walk" and house ~= nil and K.houseAt(goal) == house
end

local function navOf(o: any): any
	local nav = o.nav
	if not nav then
		nav = {
			lift = o.humanoid.HipHeight + o.root.Size.Y / 2,
			status = "new",
			wps = nil, -- the path he's on
			i = 1,
			to = nil, -- where it ends
			asked = nil, -- the goal it was asked for
			chase = false,
			at = -1, -- now() it was asked
			nextAt = 0,
			busy = false,
			seq = 0,
			rung = 0,
			rungGoal = nil,
			noStraight = 0,
			pos0 = o.root.Position, -- the watchdog's
			at0 = 0,
			stage = 0,
			last = -1,
			state = o.state,
			gate = nil,
			gateFrom = 0,
			gateAt = nil,
			tried = false,
			side = nil,
			sideUntil = 0,
			way = 1,
		}
		o.nav = nav
	end
	return nav
end

local function release(o: any, nav: any)
	local g = nav.gate
	if g and g.by == o then
		g.by = nil
	end
	nav.gate, nav.gateAt, nav.tried = nil, nil, false
end

local function take(nav: any, g: any, t: number)
	nav.gate, nav.gateFrom, nav.gateAt, nav.tried = g, t, nil, false
end

-- At a shut door on his way. True while it has him (nothing else that tick).
local function work(o: any, nav: any, t: number): boolean
	local g = nav.gate
	if not shut(g) then
		release(o, nav)
		nav.at = -1 -- (a fresh path, from the doorway)
		return false
	end
	if t - nav.gateFrom > GATE_MAX then
		g.dead = t + 12 -- (it wouldn't open: a wall to every officer for a while)
		stats.blocked += 1
		release(o, nav)
		nav.wps, nav.at = nil, -1
		return false
	end
	o.progressAt = t -- (Cops' own "no ground made" clocks, Hunt's and Walk's: he's at a door, not stuck)
	local c, n = planeOf(g)
	local me = o.root.Position
	local side = if (me - c):Dot(n) >= 0 then 1 else -1
	local spot = c + n * (side * GATE_STAND)
	spot = Vector3.new(spot.X, me.Y, spot.Z)
	local off = flat(spot - me).Magnitude
	local by = g.by
	if by and by ~= o and K.canTask(by) and by.nav and by.nav.gate == g and t - g.byAt < GATE_MAX then
		-- (Another officer's at it: behind him.)
		if off > 5 then
			o.humanoid:MoveTo(spot)
		else
			K.stand(o)
			K.face(o, c)
		end
		return true
	end
	if off > 1.2 and t - nav.gateFrom < 3 then
		o.humanoid:MoveTo(spot)
		return true
	end
	if g.by ~= o or not nav.gateAt then
		g.by, g.byAt = o, t
		nav.gateAt = t
	end
	K.stand(o)
	K.face(o, c)
	local waited = t - nav.gateAt
	if g.kind == "boards" then
		if waited >= BOARDS_BEAT then
			local Tools = K.sibling("Tools")
			if Tools and Tools.blowBoards(g.pos, 1.5, nil) > 0 then
				stats.boards += 1
			else
				nav.gateFrom = t - GATE_MAX - 1 -- (not boards Tools knows: given up, above, next tick)
			end
		end
		return true
	end
	local s = g.state
	if s.busy or s.open then
		return true -- (mid-swing)
	end
	if not s.locked then
		if waited >= OPEN_BEAT then
			s.set(true, me) -- (`me`: Search opens it away from whoever's opening it)
			stats.opened += 1
		end
		return true
	end
	if g.own then
		-- (His own station's: he has the key.)
		if waited >= KEY_BEAT then
			s.unlock()
			sfx("Unlock", g.pos, { Volume = 0.7 })
			s.set(true, me)
			stats.unlocked += 1
		end
		return true
	end
	if not nav.tried then
		nav.tried = true
		sfx("LockRattle", g.pos, { Volume = 0.6 })
	end
	if g.grade == "wood" then
		if waited >= KICK_BEAT then
			local Tools = K.sibling("Tools")
			if not (Tools and Tools.blowDoor(g.leaf, nil, me)) then
				s.unlock()
				s.set(true, me)
			end
			stats.kicked += 1
		end
	elseif waited >= RAM_BEAT then
		s.unlock()
		sfx("CareerClank", g.pos, { Volume = 1, PlaybackSpeed = 0.75, RollOffMaxDistance = 220 })
		s.set(true, me)
		stats.rammed += 1
	end
	return true
end

-- The floor under `p` on its own level, or nil when there's none there (a spot out past the
-- wall upstairs has the yard a storey down under it: not the same place at all).
local function levelFloor(p: Vector3): Vector3?
	local f = floorAt(p)
	return if f ~= p and p.Y - f.Y < 4.5 then f else nil
end

-- The building a spot belongs to: the one it's in, or the one his own offset round it came out of
-- (Cops sends each officer to where they were seen plus `o.spread`, five studs any way: through
-- the wall, as often as not, for someone indoors).
local function houseFor(o: any, goal: Vector3): any?
	return K.houseAt(goal) or K.houseAt(goal - o.spread)
end

-- Floor with room to stand on beside `p`, in plain view of it: up to three spots, the lowest
-- first (someone stood on a bed, a counter, a shelf of loot has the room's real floor beside
-- them, and a table's top there as well).
local function standsNear(p: Vector3): { Vector3 }
	local params = rays()
	local eye = p + Vector3.new(0, 1, 0)
	local list: { Vector3 } = {}
	for _, r in { 2.5, 4.5, 6.5 } do
		for i = 0, 7 do
			local a = i * math.pi / 4
			local q = eye + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			if workspace:Raycast(eye, q - eye, params) == nil then
				local hit = workspace:Raycast(q, Vector3.new(0, -9, 0), params)
				local at = if hit and hit.Normal.Y > 0.7 then Bystanders.easeOff(hit.Position, 1.2, params) else nil
				if at and hit and (at - hit.Position).Magnitude < 1.5 then
					table.insert(list, at)
				end
			end
		end
		if #list >= 3 then
			break
		end
	end
	table.sort(list, function(a, b)
		return a.Y < b.Y
	end)
	while #list > 3 do
		table.remove(list)
	end
	return list
end

-- The goal ladder: what he asks a path to, a rung down each time none's found.
--   0  the spot itself
--   1  the floor under it, eased off the walls (a spot in a wall, hard against one)
--   2  floor beside it with room to stand (standsNear: they're up on the furniture), each in turn
--   3  the spot without his own offset (see houseFor), when that's indoors
--   4  the nearest room's own spot in the building, on that floor
--   5  that building's front door
-- nil: nothing left to try. A rung's pick is kept (nav.pick) while paths to it are found.
local function rungGoal(o: any, nav: any, goal: Vector3): Vector3?
	if nav.rung <= 0 then
		return levelFloor(goal) or goal -- (the floor there, not someone's middle: see `request`)
	end
	if nav.pick then
		return nav.pick
	end
	if nav.rung == 1 then
		local floor = levelFloor(goal)
		if floor then
			return Bystanders.easeOff(floor, 1.6, rays()) or floor
		end
		nav.rung = 2
	end
	if nav.rung == 2 then
		nav.cands = nav.cands or standsNear(goal)
		local pick = table.remove(nav.cands, 1)
		if pick then
			return pick
		end
		nav.rung = 3
	end
	if nav.rung == 3 then
		local plain = goal - o.spread
		local floor = if K.houseAt(plain) then levelFloor(plain) else nil
		if floor and o.spread.Magnitude > 1 then
			return floor
		end
		nav.rung = 4
	end
	local house = houseFor(o, goal)
	if nav.rung == 4 then
		local best, bestD = nil, math.huge
		for _, room in (house and house.rooms) or {} do
			local spot = roomSpot(room)
			if spot and math.abs(spot.Y - goal.Y) < 6 and (spot - goal).Magnitude < bestD then
				best, bestD = spot, (spot - goal).Magnitude
			end
		end
		if best and bestD > 1.5 then
			return floorAt(best)
		end
		nav.rung = 5
	end
	if nav.rung == 5 and house and house.front then
		return house.front.Position
	end
	return nil
end

-- A path asked for (the answer comes a beat later). False: every rung's been tried.
local function request(o: any, nav: any, goal: Vector3, t: number): boolean
	if not nav.rungGoal or (nav.rungGoal - goal).Magnitude > 8 then
		nav.rung, nav.rungGoal, nav.pick, nav.cands = 0, goal, nil, nil
		nav.narrow = false
	end
	local to = rungGoal(o, nav, goal)
	if not to then
		return false
	end
	if nav.rung > 0 then
		nav.pick = to
	end
	if not spend(t) then
		return true -- (the bucket's empty: next tick)
	end
	local chase = chasing(o, goal)
	local narrow = nav.narrow == true
	local key = (if chase then "chase" else "search") .. (if narrow then "Narrow" else "Path")
	local path = nav[key]
	if not path then
		local agent: any = table.clone(AGENT)
		if narrow then
			agent.AgentRadius = NARROW
		end
		agent.Costs = {
			[DOOR_LABEL] = DOOR_COST,
			[FORCE_LABEL] = if chase then FORCE_COST else math.huge,
		}
		path = PathfindingService:CreatePath(agent)
		nav[key] = path
	end
	nav.busy = true
	nav.at = t
	nav.nextAt = t + PATH_GAP
	nav.asked = goal
	nav.seq += 1
	local seq = nav.seq
	-- (From his feet, not his middle: three studs up, upstairs in a colonial house, ComputeAsync
	-- found no path to anywhere at all, and from the floor under the same spot it found them all.
	-- Measured live, 2026-12-15. Cops' own asked from his middle.)
	local from = o.root.Position - Vector3.new(0, nav.lift - 0.2, 0)
	task.spawn(function()
		local ok = pcall(function()
			path:ComputeAsync(from, to)
		end)
		nav.busy = false
		if seq ~= nav.seq or o.nav ~= nav or not o.model.Parent then
			return
		end
		if ok and path.Status == Enum.PathStatus.Success then
			local wps = path:GetWaypoints()
			nav.wps, nav.i = wps, math.min(2, #wps)
			nav.to = to
			nav.chase = chase
			nav.status = if nav.rung > 0 then string.format("path (rung %d)", nav.rung) else "path"
			if narrow then
				nav.status ..= " thin"
				stats.narrow += 1
			end
			o.noPath = false
		else
			stats.failed += 1
			if not narrow then
				nav.narrow = true -- (the same spot again, thinner)
			else
				nav.narrow = false
				nav.pick = nil
				if not (nav.rung == 2 and nav.cands and #nav.cands > 0) then
					nav.rung += 1 -- (rung 2 has another spot to try first)
				end
			end
			nav.wps = nil
			nav.status = "none"
			nav.at = -1
			nav.nextAt = math.min(nav.nextAt, K.now() + 0.2) -- (the next rung, sooner)
		end
	end)
	return true
end

-- Straight there, body and all: on his floor, nothing his shoulders or knees would brush, floor
-- under every step (a stairwell's hole, a cellar's hatch).
local function straight(o: any, nav: any, goal: Vector3, t: number): boolean
	if t < nav.noStraight then
		return false
	end
	local me = o.root.Position
	if not sameLevel(me.Y, goal.Y, nav.lift) then
		return false
	end
	-- (A shapecast's limit is 1024 studs: an officer sent 1150 studs across town errored here every
	-- tick, "Attempt to shapecast with distance 1149", and stood. Seen in the console, 2026-12-15.)
	if (goal - me).Magnitude > 1000 then
		return false
	end
	if nav.sAt and t - nav.sAt < 0.3 and (nav.sGoal - goal).Magnitude < 2 and flat(nav.sFrom - me).Magnitude < 2 then
		return nav.sOk
	end
	local params = rays()
	local ok = Bystanders.clearWalk(me, goal, params, nav.lift)
	if ok then
		local off = flat(goal - me)
		local n = math.min(math.floor(off.Magnitude / 4), 8)
		for k = 1, n do
			local at = me + off * (k / (n + 1))
			if workspace:Raycast(at, Vector3.new(0, -(nav.lift + 2.5), 0), params) == nil then
				ok = false
				break
			end
		end
	end
	nav.sAt, nav.sGoal, nav.sFrom, nav.sOk = t, goal, me, ok
	return ok
end

-- No player could see `pos`: none within CAMERA_ROOM of it, none with a line to it (through
-- glass is a line).
local function unseen(pos: Vector3): boolean
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local head = c and c:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			if (head.Position - pos).Magnitude < CAMERA_ROOM or K.lineClear(head.Position, pos) then
				return false
			end
		end
	end
	return true
end

-- The last resort: stood two waypoints on along his own path, and only where nobody can see him
-- go or come. True if he was.
local function jump(o: any, nav: any): boolean
	local wps = nav.wps
	local wp = wps and (wps[nav.i + 1] or wps[nav.i])
	if not wp then
		return false
	end
	local from = o.root.Position
	local to = wp.Position + Vector3.new(0, nav.lift, 0)
	local head = Vector3.new(0, 1.5, 0)
	if not (unseen(from + head) and unseen(to + head)) then
		return false
	end
	o.root.CFrame = CFrame.new(to) * o.root.CFrame.Rotation
	o.root.AssemblyLinearVelocity = Vector3.zero
	nav.i = math.min(nav.i + 2, #wps)
	stats.teleports += 1
	table.insert(
		jumped,
		string.format(
			"%s %s (%.0f, %.0f, %.0f) to (%.0f, %.0f, %.0f)",
			tostring(o.kind),
			tostring(o.state),
			from.X,
			from.Y,
			from.Z,
			to.X,
			to.Y,
			to.Z
		)
	)
	if #jumped > 20 then
		table.remove(jumped, 1)
	end
	return true
end

local function sidestep(o: any, nav: any, t: number)
	local look = flat(o.root.CFrame.LookVector)
	if look.Magnitude < 0.01 then
		return
	end
	look = look.Unit
	local right = Vector3.new(-look.Z, 0, look.X)
	nav.way = -nav.way
	local me = o.root.Position
	for _, s in { nav.way, -nav.way } do
		local dir = right * (s * 2.6) - look * 0.8
		if workspace:Raycast(me, dir, rays()) == nil then
			nav.side, nav.sideUntil = me + dir, t + 0.9
			stats.sidesteps += 1
			return
		end
	end
end

-- His place in the unit (Career/CopTiers' ring, a flank, cover) is outside the building they
-- were last seen in, and he's had no sight of them for a while: in, to where they were.
local function resolve(o: any, nav: any, goal: Vector3, t: number): Vector3
	local spot = o.lastSeenPos
	if not spot or not o.target or (o.state ~= "Hunt" and not (o.state == "Pursue" and t - o.lastSeenAt > 3)) then
		return goal
	end
	if (goal - spot).Magnitude < 1 then
		return goal
	end
	if not nav.resAt or t - nav.resAt > 0.5 or (nav.resSpot - spot).Magnitude > 1 then
		nav.resAt, nav.resSpot = t, spot
		nav.resHouse = K.houseAt(spot)
	end
	local house = nav.resHouse
	if not house or (K.houseAt(goal) == house and math.abs(goal.Y - spot.Y) < 6) then
		return goal
	end
	return spot
end

-- Cops.moveTo, the switch on. Ten times a second for each officer who's walking somewhere.
function Indoor.moveTo(o: any, given: Vector3, speed: number, t: number)
	local nav = navOf(o)
	local h = o.humanoid
	if t - gateSync > 0.5 then
		syncGates(t)
	end
	local me = o.root.Position
	if t - nav.last > 0.5 or nav.state ~= o.state then
		-- (Stood a while, or onto something else: a fresh start.)
		nav.state = o.state
		nav.pos0, nav.at0, nav.stage = me, t, 0
		nav.wps, nav.at, nav.rung, nav.rungGoal, nav.side = nil, -1, 0, nil, nil
		nav.pick, nav.cands = nil, nil
		nav.status = "new"
		release(o, nav)
	end
	nav.last = t
	local goal = resolve(o, nav, given, t)
	if goal ~= given and speed <= 0 then
		speed = o.spec.hunt or 12
	end
	h.WalkSpeed = speed
	if nav.gate then
		if work(o, nav, t) then
			nav.pos0, nav.at0, nav.stage = o.root.Position, t, 0
			nav.status = "door"
			return
		end
		nav.status = "new"
	end
	if nav.side then
		if t < nav.sideUntil and flat(nav.side - me).Magnitude > 0.8 then
			h:MoveTo(nav.side)
			return
		end
		nav.side = nil
	end
	-- The watchdog.
	local toGoal = flat(goal - me).Magnitude
	local level = sameLevel(me.Y, goal.Y, nav.lift)
	if (me - nav.pos0).Magnitude > 1 then
		nav.pos0, nav.at0, nav.stage = me, t, 0
	end
	if speed <= 0 or (toGoal < 2.5 and level) or nav.status == "there" or nav.status == "none" then
		nav.at0 = t -- (not meant to be walking)
	end
	local still = t - nav.at0
	if still > STUCK_REPLAN and nav.stage < 1 then
		nav.stage = 1
		local g = gateAhead(o, t)
		if g and (not forced(g) or chasing(o, goal)) then
			take(nav, g, t)
			work(o, nav, t)
			nav.status = "door"
			return
		end
		nav.noStraight = t + 4
		nav.at, nav.nextAt = -1, 0
		stats.replans += 1
	elseif still > STUCK_STEP and nav.stage < 2 then
		nav.stage = 2
		sidestep(o, nav, t)
	elseif still > STUCK_SKIP and nav.stage < 3 then
		nav.stage = 3
		if nav.wps and nav.wps[nav.i + 1] then
			nav.i += 1
			nav.at, nav.nextAt = t, t + 1.5
			stats.skips += 1
		end
	elseif still > STUCK_JUMP and nav.stage < 4 then
		if jump(o, nav) then
			nav.stage = 4
			nav.pos0, nav.at0 = o.root.Position, t
			nav.at, nav.nextAt = t, t + 1
			return
		end
		nav.at0 = t - STUCK_SKIP - 0.1 -- (someone could see: the same again in a while)
	end
	if straight(o, nav, goal, t) then
		nav.wps, nav.at, nav.rung, nav.rungGoal, nav.pick, nav.cands = nil, -1, 0, nil, nil, nil
		nav.status = "straight"
		o.noPath = false
		h:MoveTo(goal)
		return
	end
	-- A path: a new one when there's none, when where he's going has moved, and every so often.
	local stale = nav.wps == nil or nav.asked == nil or (nav.asked - goal).Magnitude > 2.5 or t - nav.at > PATH_STILL
	if stale and not nav.busy and t >= nav.nextAt then
		if not request(o, nav, goal, t) then
			-- (Nothing left to try: Cops' Hunt and Walk go on to another spot; a pursuit tries again.)
			stats.gaveUp += 1
			o.noPath = true
			nav.wps, nav.status = nil, "none"
			nav.rung, nav.rungGoal, nav.pick, nav.cands = 0, nil, nil, nil
			nav.at, nav.nextAt = t, t + 2.5
		end
	end
	local wps = nav.wps
	if not wps then
		K.stand(o) -- (waiting on a path, or none to be had: not at the wall)
		return
	end
	local feet = me.Y - nav.lift
	local wp = wps[nav.i]
	while wp and flat(wp.Position - me).Magnitude < WP_REACH and math.abs(wp.Position.Y - feet) < 3 do
		nav.i += 1
		wp = wps[nav.i]
	end
	if not wp then
		-- (The path's end: the last step to the spot itself, if that's what it led to.)
		if nav.status ~= "there" then
			nav.status, nav.thereAt = "there", t
		end
		if nav.to and (nav.to - goal).Magnitude < 3 and toGoal > 0.5 and level then
			h:MoveTo(goal)
		else
			K.stand(o)
			if t - nav.thereAt > 1 and (toGoal > 4 or not level) then
				o.noPath = true -- (as near as he gets: Cops' Hunt and Walk go on to another spot)
			end
		end
		return
	end
	local up = Vector3.new(0, nav.lift, 0)
	local g = gateOn(me, wp.Position + up, t)
	if not g then
		local after = wps[nav.i + 1]
		if after and flat(wp.Position - me).Magnitude < 3 then
			g = gateOn(wp.Position + up, after.Position + up, t)
		end
	end
	if g then
		if not forced(g) or nav.chase then
			take(nav, g, t)
			work(o, nav, t)
			nav.status = "door"
			return
		end
		-- (Locked since his path was found, and he's only looking round: another way.)
		nav.wps, nav.at = nil, -1
		K.stand(o)
		return
	end
	h:MoveTo(wp.Position)
end

-- `goal` is on the floor he's on (Cops' Hunt and Walk: under an upstairs spot isn't at it).
function Indoor.level(o: any, goal: Vector3): boolean
	return sameLevel(o.root.Position.Y, goal.Y, navOf(o).lift)
end

-- The next spot of a hunt's sweep round `around`, where they were lost. In a building: its rooms,
-- the nearest first, each looked in by one officer of the unit; then round the outside, and the
-- rooms again. Outside: a spot 8 to 18 studs off, on the floor at that level (Cops' own took the
-- first thing under the sky: a roof, the floor upstairs).
function Indoor.sweep(o: any, around: Vector3): Vector3
	local u = o.unit
	local house = houseFor(o, around)
	if house then
		u.swept = u.swept or {}
		local seen = u.swept[house]
		if not seen then
			seen = {}
			u.swept[house] = seen
		end
		local best, bestD, bestI = nil, math.huge, 0
		for i, room in house.rooms or {} do
			local s = roomSpot(room)
			if s and not seen[i] and not string.find(string.lower(tostring(room.name)), "vault", 1, true) then
				local d = (s - around).Magnitude
				if d < bestD then
					best, bestD, bestI = s, d, i
				end
			end
		end
		if best then
			seen[bestI] = true
			return floorAt(best)
		end
		u.swept[house] = nil
	end
	local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(8, 18)
	local q = around + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
	return levelFloor(q) or K.ground(q + Vector3.new(0, 2, 0))
end

-- The switch, in a running game (career cops indoor on|off).
function Indoor.set(on: boolean)
	Indoor.ON = on
	for _, o in K.officers do
		o.nav = nil
		o.waypoints = {}
		o.noPath = false
	end
	if not on then
		for _, g in gates do
			mark(g, nil)
		end
		mark(rails, nil)
	end
	gateSync = -1
end

-- The test bench ------------------------------------------------------------------------------------
-- career cops indoor              every officer out: state, target, how far, a path or not, seconds
--                                 since he last made ground, what's in front of him
-- career cops indoor on|off       the switch, in a running game
-- career cops indoor houses       every building: id, kind, rooms, doors (locked)
-- career cops indoor rooms <id>   its rooms (number, name, floor) and doors (kind, locked, open)
-- career cops indoor go <id> <room number> [spot]   you, stood in that room
-- career cops indoor doors <id> shut|open|front     its doors all shut (locks as built), all open,
--                                 or only the outside door nearest you opened
-- career cops indoor stage [wanted|cuff] [here]   every officer out (not the station's) stood at
--                                 the curb of the building you're in, told you were last seen where
--                                 you stand. here: from where each stands, the station's too
-- career cops indoor run <label> [secs]   a record from now: where each officer is twice a second,
--                                 when he first has you in sight, when he's in arm's reach with a
--                                 clear line, where he stopped. Ends at the first arm's reach, or
--                                 after secs (60); the officers are then stood still
-- career cops indoor result       the last record's summary · log: its lines, one a second
-- career cops indoor free         stood-still officers move again
-- career cops indoor stats        paths asked for (and the most in one second), doors opened and
--                                 broken, the watchdog's doings, every teleport · stats0: all to 0
local bench: any = { run = nil, last = nil, frozen = false, n = 0 }

local function doorRows(house: any): { any }
	local rows = {}
	for i, model in house.doors or {} do
		local state = (house.doorStates or {})[i]
		if typeof(model) == "Instance" and typeof(state) == "table" then
			local leaf = state.part
			table.insert(rows, {
				model = model,
				state = state,
				leaf = leaf,
				kind = tostring(model:GetAttribute("Kind") or model.Name),
			})
		end
	end
	return rows
end

local function front(o: any): string
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = K.bodies()
	local look = flat(o.root.CFrame.LookVector)
	if look.Magnitude < 0.01 then
		return "-"
	end
	local hit = workspace:Raycast(o.root.Position, look.Unit * 5, params)
	if not hit then
		return "clear"
	end
	local inst = hit.Instance
	local parent = inst.Parent
	return string.format(
		"%s/%s %.1f",
		if parent then parent.Name else "?",
		inst.Name,
		(hit.Position - o.root.Position).Magnitude
	)
end

local function headOf(p: Player): Vector3?
	local c = p.Character
	local head = c and c:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head.Position
	end
	local r = K.rootOf(p)
	return if r then r.Position else nil
end

-- One officer against `p`, now: how far (across the floor, and up), a clear line, in arm's reach.
local function measure(o: any, p: Player): (number, number, boolean, boolean)
	local r = K.rootOf(p)
	local head = headOf(p)
	if not r or not head then
		return math.huge, 0, false, false
	end
	local off = r.Position - o.root.Position
	local d, dy = flat(off).Magnitude, off.Y
	local eye = (o.head or o.root).Position
	local clear = K.lineClear(eye, head)
	return d, dy, clear, clear and d <= 3.8 and math.abs(dy) < 4
end

local function pathText(o: any): string
	if Indoor.ON and o.nav then
		return string.format("%s%s", o.nav.status or "-", if o.nav.stage > 0 then " stuck" .. o.nav.stage else "")
	end
	return if o.noPath
		then "none"
		elseif #o.waypoints > 0 then string.format("ok %d/%d", o.wp, #o.waypoints)
		else "straight"
end

local function officersOut(posts: boolean): { any }
	local list = {}
	for _, o in K.officers do
		if K.canTask(o) and (posts or not o.post) then
			table.insert(list, o)
		end
	end
	table.sort(list, function(a, b)
		return (a.benchId or 0) < (b.benchId or 0)
	end)
	return list
end

local function tag(o: any): number
	if not o.benchId then
		bench.n += 1
		o.benchId = bench.n
	end
	return o.benchId
end

local function report(player: Player): string
	local rows = {}
	local t = K.now()
	for _, o in officersOut(true) do
		local d, dy, clear, arm = measure(o, player)
		table.insert(
			rows,
			string.format(
				"#%d %s%s %s → %s · %.0f studs%s · line %s%s · path %s · no ground made %.1fs · ahead %s",
				tag(o),
				o.kind,
				if o.post then " (post)" else "",
				o.state,
				if o.target then o.target.Name else "nobody",
				d,
				if math.abs(dy) > 2 then string.format(" (%+.0f up)", dy) else "",
				if clear then "clear" else "blocked",
				if arm then ", IN REACH" else "",
				pathText(o),
				t - o.progressAt,
				front(o)
			)
		)
	end
	return string.format(
		"indoor %s · %d officers%s",
		if Indoor.ON then "ON" else "off",
		#rows,
		if #rows > 0 then " · " .. table.concat(rows, " | ") else ""
	)
end

local function freeze(on: boolean)
	bench.frozen = on
	local t = K.now()
	for _, o in officersOut(true) do
		if on then
			K.dropCuff(o)
			K.stand(o)
			o.holdUntil = t + 1e6
		else
			o.holdUntil = 0
		end
	end
end

local function summary(run: any): string
	local rows = {}
	local seen, arm = math.huge, math.huge
	for _, row in run.rows do
		seen = math.min(seen, row.seenAt or math.huge)
		arm = math.min(arm, row.armAt or math.huge)
	end
	local ids = {}
	for id in run.rows do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local row = run.rows[id]
		table.insert(
			rows,
			string.format(
				"#%d %s: seen %s, reach %s, nearest %.0f, walked %.0f, stuck %.0fs%s, end %s %.0f off%s ahead %s",
				id,
				row.kind,
				if row.seenAt then string.format("%.1fs", row.seenAt) else "never",
				if row.armAt then string.format("%.1fs", row.armAt) else "never",
				row.nearest,
				row.walked,
				row.stuckMax,
				if row.stuckAt
					then string.format(
						" at (%.0f, %.0f, %.0f) %s ahead %s",
						row.stuckAt.X,
						row.stuckAt.Y,
						row.stuckAt.Z,
						row.stuckState,
						row.stuckFront
					)
					else "",
				row.state,
				row.d,
				if math.abs(row.dy) > 2 then string.format(" (%+.0f up)", row.dy) else "",
				row.front
			)
		)
	end
	return string.format(
		"%s · indoor %s · %s · %.0fs%s · first sight %s · first reach %s · paths %d · teleports %d | %s",
		run.label,
		if run.on then "ON" else "off",
		run.where,
		(run.endT or K.now()) - run.t0,
		if run.done then "" else " (running)",
		if seen < math.huge then string.format("%.1fs", seen) else "never",
		if arm < math.huge then string.format("%.1fs", arm) else "never",
		stats.paths - run.paths0,
		stats.teleports - run.tp0,
		table.concat(rows, " | ")
	)
end

local function sample(run: any, player: Player)
	local t = K.now()
	local rel = t - run.t0
	local line = {}
	if bench.wanted and K.wanted[player] then
		K.spotted(player) -- (still wanted for the whole record; where they are isn't told)
	end
	for _, o in officersOut(bench.here == true) do
		local id = tag(o)
		local row = run.rows[id]
		local pos = o.root.Position
		if not row then
			row = {
				kind = o.kind,
				nearest = math.huge,
				walked = 0,
				at = pos,
				still = pos,
				stillAt = t,
				stuckMax = 0,
			}
			run.rows[id] = row
		end
		local d, dy, clear, arm = measure(o, player)
		row.walked += flat(pos - row.at).Magnitude
		row.at = pos
		row.nearest = math.min(row.nearest, d)
		row.state, row.d, row.dy, row.front = o.state, d, dy, front(o)
		if not row.seenAt and t - o.lastSeenAt < 0.6 and o.target == player then
			row.seenAt = rel
		end
		if not row.armAt and arm then
			row.armAt = rel
		end
		-- (Stood where he is while he means to be going somewhere.)
		local going = o.state == "Pursue" or o.state == "Hunt" or o.state == "Walk" or o.state == "Return"
		if not going or arm or (pos - row.still).Magnitude > 1.5 then
			row.still, row.stillAt = pos, t
		elseif t - row.stillAt > row.stuckMax and t - row.stillAt >= 2 then
			row.stuckMax = t - row.stillAt
			row.stuckAt, row.stuckState, row.stuckFront = pos, o.state, row.front
		end
		table.insert(
			line,
			string.format(
				"#%d %s (%.0f,%.0f,%.0f) %.0f%s %s %s%s",
				id,
				o.state,
				pos.X,
				pos.Y,
				pos.Z,
				d,
				if math.abs(dy) > 2 then string.format("(%+.0f)", dy) else "",
				if clear then "line" else "wall",
				pathText(o),
				-- (where his path was asked to: the rung's spot)
				if o.nav and o.nav.to
					then string.format(" to (%.0f,%.0f,%.0f)", o.nav.to.X, o.nav.to.Y, o.nav.to.Z)
					else ""
			)
		)
		if arm then
			run.reached = true
		end
	end
	if rel >= run.nextLine then
		run.nextLine += 1
		table.insert(run.lines, string.format("%.0fs %s", rel, table.concat(line, " | ")))
	end
end

local function startRun(player: Player, label: string, secs: number): string
	local r = K.rootOf(player)
	if not r then
		return "no character"
	end
	local house = K.houseAt(r.Position)
	local run = {
		label = label,
		t0 = K.now(),
		rows = {},
		lines = {},
		nextLine = 0,
		on = Indoor.ON,
		done = false,
		reached = false,
		paths0 = stats.paths,
		tp0 = stats.teleports,
		where = string.format(
			"%s at (%.0f, %.0f, %.0f)",
			if house then tostring(house.id) .. " " .. tostring(house.kind) else "outdoors",
			r.Position.X,
			r.Position.Y,
			r.Position.Z
		),
	}
	bench.run, bench.last = run, run
	task.spawn(function()
		while bench.run == run and K.now() - run.t0 < secs and not run.reached do
			local ok, err = pcall(sample, run, player)
			if not ok then
				warn("[CopsIndoor] bench:", err)
				break
			end
			task.wait(0.5)
		end
		run.done = true
		run.endT = K.now()
		if bench.run == run then
			bench.run = nil
			freeze(true)
		end
	end)
	return "recording " .. label
end

-- Every officer out, stood along the curb of the building `player` is in and sent to where they
-- stand, as a unit told "last seen there" is (Cops' Hunt: the spot, and his own offset round it).
local function stage(player: Player, arg: string, here: boolean): string
	local r = K.rootOf(player)
	if not r then
		return "no character"
	end
	local house = K.houseAt(r.Position)
	if not house then
		return "you're in no building"
	end
	local list = officersOut(here)
	if #list == 0 then
		return "no officer out (career tier 1, and wait for the car)"
	end
	local t = K.now()
	local at = r.Position
	if arg == "wanted" then
		K.wanted[player] = true
	else
		K.wanted[player] = nil
	end
	bench.wanted, bench.here = arg == "wanted", here
	K.known[player] = { pos = at, t = t }
	K.spotted(player)
	local curb: CFrame = house.curb or house.front
	local frontAt = (house.front and house.front.Position) or at
	-- (Off the curb toward the building: the curb itself is where their car stands.)
	local toward = flat(frontAt - curb.Position)
	toward = if toward.Magnitude > 9 then toward.Unit * 8 else Vector3.zero
	local base = K.ground(curb.Position + toward + Vector3.new(0, 3, 0))
	local along = flat(curb.LookVector)
	along = if along.Magnitude > 0.1 then along.Unit else Vector3.xAxis
	bench.frozen = false
	for i, o in list do
		local u = o.unit
		u.arrivedAt, u.searchUntil = t, t + 900
		u.hunting, u.target = player, at
		u.suspects[player] = true
		K.dropCuff(o)
		if not here then
			-- (A spot with room to stand: the first ones tried here were on their own car's hood.)
			local slot = i - (#list + 1) / 2
			local spot = base + along * (slot * 3.5)
			local cands, low = {}, math.huge
			for _, k in { 0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6 } do
				local q = base + along * ((slot + k * #list) * 3.5)
				q = K.ground(Vector3.new(q.X, base.Y + 6, q.Z))
				table.insert(cands, q)
				low = math.min(low, q.Y)
			end
			for _, q in cands do
				local clear = q.Y - low < 1.2 -- (the street, not a roof)
				if clear then
					local box = CFrame.new(q + Vector3.new(0, 3.4, 0))
					for _, part in workspace:GetPartBoundsInBox(box, Vector3.new(3, 4.6, 3)) do
						local body = part:FindFirstAncestorOfClass("Model")
						if part.CanCollide and not (body and body:FindFirstChildOfClass("Humanoid")) then
							clear = false
							break
						end
					end
				end
				if clear then
					spot = q
					break
				end
			end
			local up = o.humanoid.HipHeight + o.root.Size.Y / 2
			o.model:PivotTo(CFrame.lookAt(spot + Vector3.new(0, up, 0), Vector3.new(frontAt.X, spot.Y + up, frontAt.Z)))
			o.root.AssemblyLinearVelocity = Vector3.zero
		end
		o.holdUntil, o.nextShot = 0, t + 1
		o.target = player
		o.lastSeenPos = at + o.spread
		o.lastSeenAt = t - 2
		o.sweep = nil
		o.nav = nil
		K.setState(o, "Hunt")
	end
	return string.format(
		"%d officers at %s's curb, %.0f studs from you, sent to where you stand (%s)",
		#list,
		tostring(house.id),
		flat(base - at).Magnitude,
		if arg == "wanted" then "wanted" else "not wanted: to be cuffed"
	)
end

function Indoor.debug(player: Player, arg: any): string
	local words = {}
	for w in string.gmatch(tostring(arg or ""), "%S+") do
		table.insert(words, w)
	end
	local sub = string.lower(words[2] or "")
	if sub == "" then
		return report(player)
	elseif sub == "on" or sub == "off" then
		Indoor.set(sub == "on")
		return "indoor navigation " .. (if Indoor.ON then "ON" else "off")
	elseif sub == "stats" then
		local shutN, forceN = 0, 0
		for _, g in gates do
			if g.shut then
				shutN += 1
				if forced(g) then
					forceN += 1
				end
			end
		end
		return string.format(
			"paths %d (most in a second %d, no way %d, thin %d, gave up %d) · doors %d (%d shut, %d of them locked or boarded) · opened %d, unlocked %d, kicked in %d, rammed %d, boards off %d, given up %d · replans %d, sidesteps %d, skips %d · teleports %d%s",
			stats.paths,
			stats.peak,
			stats.failed,
			stats.narrow,
			stats.gaveUp,
			#gates,
			shutN,
			forceN,
			stats.opened,
			stats.unlocked,
			stats.kicked,
			stats.rammed,
			stats.boards,
			stats.blocked,
			stats.replans,
			stats.sidesteps,
			stats.skips,
			stats.teleports,
			if #jumped > 0 then ": " .. table.concat(jumped, "; ") else ""
		)
	elseif sub == "stats0" then
		for k in stats do
			stats[k] = 0
		end
		table.clear(jumped)
		return "counters at 0"
	elseif sub == "houses" then
		local rows = {}
		for _, h in houses() do
			local locked = 0
			for _, d in doorRows(h) do
				if d.state.locked then
					locked += 1
				end
			end
			local f = h.front and h.front.Position
			table.insert(
				rows,
				string.format(
					"%s %s%s rooms %d doors %d (%d locked) at (%.0f, %.0f)",
					tostring(h.id),
					tostring(h.kind),
					if h.name then " '" .. tostring(h.name) .. "'" else "",
					#(h.rooms or {}),
					#(h.doors or {}),
					locked,
					if f then f.X else 0,
					if f then f.Z else 0
				)
			)
		end
		return table.concat(rows, " | ")
	elseif sub == "rooms" then
		local h = houseOf(words[3] or "")
		if not h then
			return "no such building"
		end
		local rows = {}
		for i, room in h.rooms or {} do
			local s = roomSpot(room)
			table.insert(
				rows,
				string.format(
					"%d %s floor %d%s",
					i,
					tostring(room.name),
					room.floor or 0,
					if s then string.format(" (%.0f, %.0f, %.0f)", s.X, s.Y, s.Z) else " (no spot)"
				)
			)
		end
		for i, d in doorRows(h) do
			local p = d.leaf.Position
			table.insert(
				rows,
				string.format(
					"door %d %s%s%s (%.0f, %.0f, %.0f)",
					i,
					d.kind,
					if d.state.locked then " LOCKED" else "",
					if d.state.open then " open" else " shut",
					p.X,
					p.Y,
					p.Z
				)
			)
		end
		return table.concat(rows, " | ")
	elseif sub == "go" then
		local h = houseOf(words[3] or "")
		local room = h and (h.rooms or {})[tonumber(words[4]) or 1]
		local s = room and roomSpot(room, tonumber(words[5]))
		local c = player.Character
		if not h or not room or not s or not c then
			return "no such room (career cops 'indoor rooms <id>')"
		end
		-- (On the floor beside the room's spot: the spot itself is a bed, a counter, a shelf.)
		local floor = standsNear(s)[1] or K.ground(s + Vector3.new(0, -3, 0))
		if math.abs(floor.Y - s.Y) > 6 then
			floor = s
		end
		c:PivotTo(CFrame.new(floor + Vector3.new(0, 3.2, 0)))
		local r = K.rootOf(player)
		if r then
			r.AssemblyLinearVelocity = Vector3.zero
		end
		return string.format("in %s's %s (floor %d)", tostring(h.id), tostring(room.name), room.floor or 0)
	elseif sub == "doors" then
		local h = houseOf(words[3] or "")
		if not h then
			return "no such building"
		end
		local how = string.lower(words[4] or "shut")
		local r = K.rootOf(player)
		local n = 0
		if how == "front" then
			local best, bestD = nil, math.huge
			for _, d in doorRows(h) do
				local dd = if r then (d.leaf.Position - r.Position).Magnitude else 0
				if d.kind ~= "Inner" and dd < bestD then
					best, bestD = d, dd
				end
			end
			if best then
				best.state.unlock()
				best.state.set(true)
				n = 1
			end
		else
			for _, d in doorRows(h) do
				if how == "open" then
					d.state.unlock()
				end
				d.state.set(how == "open")
				n += 1
			end
		end
		return string.format("%s: %d doors %s", tostring(h.id), n, how)
	elseif sub == "stage" then
		return stage(player, string.lower(words[3] or ""), string.lower(words[4] or "") == "here")
	elseif sub == "run" then
		return startRun(player, words[3] or "run", tonumber(words[4]) or 60)
	elseif sub == "result" then
		return if bench.last then summary(bench.last) else "no record yet"
	elseif sub == "log" then
		return if bench.last then table.concat(bench.last.lines, "\n") else "no record yet"
	elseif sub == "free" then
		freeze(false)
		return "officers move again"
	elseif sub == "freeze" then
		freeze(true)
		return "officers stood still"
	end
	return "career cops indoor [on|off|houses|rooms <id>|go <id> <n>|doors <id> shut|open|front|stage [wanted]|run <label> [secs]|result|log|free]"
end

return Indoor
