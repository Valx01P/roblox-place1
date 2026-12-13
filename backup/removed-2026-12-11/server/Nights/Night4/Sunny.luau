-- ModuleScript → Server.Nights.Night4.Sunny
-- The teacher at Camp Sundown (server/TeacherRig): he followed you here, and he keeps the camp's
-- rules now. His brain on this night: profile hooks for the shared Server.Monster plus the states
-- only this night has. (The module keeps the old mascot's name; nothing in the game says it.)
--
-- His ground (profile.territory, CAMP_GROUND): the camp pocket between the ridges, the creek and
-- the lake (Layout.CampBox). He keeps to it on the road and in the camp: a noise or a broken rule
-- from beyond brings him only to the edge to look (from no further than hearOutside; a swimmer on
-- the lake from SWIM_REACH, in Rules), a chase ends once you're `margin` outside, and he never
-- teleports to a node outside it. The roads and the woods are the creatures' (the woods dogs:
-- Night4/Attention + Pack; Bigfoot; the gas station's dogs); the island is where he never swims
-- out to. At the end (phase "Finale") he leaves it to run the truck down.
-- On the road (phase "Road") he's parked out of sight, out of the way, until the camp road
-- (the cut-off). ROAD_HAUNT = true brings back the old Part 1 (standing in the headlights now and
-- then, Lurk, and walking out of the trees at anyone who stays out of the car): off, it was
-- glimpses of him, and the roads are the pack's now.
-- In the camp (phase "Camp") he patrols like the others do, opens doors, and keeps the camp
-- rules (Rules.luau): break one and he knows. Wander off alone and he Stalks you: three short
-- blasts on the whistle, then he follows at a distance and slips away when you look at him,
-- until you're alone enough (or until you leave his ground: then he goes to the edge to look).
-- At the end (phase "Finale") he runs the camp truck down (Pursue), cutting through the woods to
-- wait for it further down the road.
--
-- Custom states (model "State" attribute; TeacherRig walks or runs him by speed and leaves his
-- facing to this code): Lurk, Stalk, Watch, Whistle, Pursue, Reveal, Slash, Hold.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(ReplicatedStorage.Shared.Nights.Night4)
local TeacherRig = require(script.Parent.Parent.Parent.TeacherRig)

local Sunny = {}

local Game
local api: any = nil
local mode: any = nil
local L = Data.Layout
local O = L.Origin

local nodes: { [string]: { Vector3 } } = {}
local patrol: { Vector3 } = {} -- handed to Monster once; mutated in place as the night moves on
local phase = "Road"
local calm = false
local parkedAt = O + Vector3.new(2050, 6, -2050)

local custom: { [string]: any } = {}
local doors: { { state: any, pos: Vector3 } } = {}
local carFn: (() -> any)? = nil
local sightHook: ((Player, number) -> number)? = nil
local lastWatch = 0
local nextApparition = math.huge
local apparitions = 0
local footSince: { [Player]: number } = {}
local lastDoorCheck = 0
local lastRoadCheck = 0
local farSince = 0

-- His ground (see the header). `y`: the camp floor, for a point pulled in from beyond.
local CAMP_GROUND = {
	minX = L.CampBox.min.X,
	maxX = L.CampBox.max.X,
	minZ = L.CampBox.min.Z,
	maxZ = L.CampBox.max.Z,
	margin = 12,
	hearOutside = 50,
	y = O.Y + L.Ground,
}
-- Part 1's old haunting (apparitions in the headlights, walking out at anyone on foot): off.
local ROAD_HAUNT = false
local current: { [string]: any }? = nil -- this round's profile (Monster reads its territory live)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true

local LINES = TeacherRig.lines({
	Patrol = {
		"Lights out, campers.",
		"Rules are rules.",
		"Who's out of their bunk?",
		"Bed check, campers.",
		"You thought you got away from me?",
	},
	Investigate = { "Was that a camper?", "Somebody's up past lights out." },
	Chase = { "NO RUNNING!", "BACK TO YOUR CABIN!", "WHERE'S YOUR BUDDY?" },
	Lost = { "Roll call is at seven.", "I'll find you at bed check." },
	Kill = { "LIGHTS OUT.", "RULES ARE RULES." },
	Called = { "WHO'S ON MY PA?", "SOMEBODY BROKE A RULE." },
})

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- How far outside his ground a point is (0 inside), and the nearest point just inside it.
local function outsideBy(p: Vector3): number
	local tz = CAMP_GROUND
	local dx = math.max(tz.minX - p.X, 0, p.X - tz.maxX)
	local dz = math.max(tz.minZ - p.Z, 0, p.Z - tz.maxZ)
	return math.sqrt(dx * dx + dz * dz)
end

local function intoGround(p: Vector3): Vector3
	if outsideBy(p) == 0 then
		return p
	end
	local tz = CAMP_GROUND
	return Vector3.new(math.clamp(p.X, tz.minX + 6, tz.maxX - 6), tz.y, math.clamp(p.Z, tz.minZ + 6, tz.maxZ - 6))
end

-- Is he keeping to his ground right now (every phase but the finale)?
local function keeping(): boolean
	return current ~= nil and current.territory ~= nil
end

local function participants(): { Player }
	return Game.Survivors.alivePlayers()
end

local function seated(p: Player): boolean
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

local function rootOf(p: Player): BasePart?
	return Game.Survivors.root(p)
end

local function groundUnder(p: Vector3): Vector3
	groundParams.FilterDescendantsInstances =
		{ workspace.Terrain, workspace:FindFirstChild("Map") or workspace.Terrain }
	-- (From just above the node: nodes sit 2 above a floor, and a higher start finds the floor upstairs.)
	local hit = workspace:Raycast(p + Vector3.new(0, 1, 0), Vector3.new(0, -40, 0), groundParams)
	return if hit then hit.Position else p - Vector3.new(0, 2, 0)
end

local function teleport(cf: CFrame)
	local model, humanoid, root = api.parts()
	if not model or not root then
		return
	end
	model:PivotTo(cf)
	root.AssemblyLinearVelocity = Vector3.zero
	if humanoid then
		humanoid:MoveTo(cf.Position)
	end
end

-- Stand at ground point `g` facing `look` (world positions). (His pivot is his feet.)
local function placeAt(g: Vector3, look: Vector3?)
	local at = g
	local l = look or (at + Vector3.new(0, 0, -1))
	local to = Vector3.new(l.X, at.Y, l.Z)
	if (to - at).Magnitude < 0.1 then
		to = at + Vector3.new(0, 0, -1)
	end
	teleport(CFrame.lookAt(at, to))
end

local function stop()
	local _, humanoid, root = api.parts()
	if humanoid and root then
		humanoid.WalkSpeed = 0
		humanoid:MoveTo(root.Position)
	end
end

local function face(pos: Vector3)
	local _, _, root = api.parts()
	if root then
		local p = Vector3.new(pos.X, root.Position.Y, pos.Z)
		if (p - root.Position).Magnitude > 0.5 then
			root.CFrame = CFrame.lookAt(root.Position, p)
		end
	end
end

-- Can any living player see world point `p` (a head-height point)? Optionally only `who`, and
-- with `cone` only if it's in front of them too (dot of their facing with the way to it; 0.3 ≈
-- a 72° half-angle, a little wider than the camera). Line of sight alone is too strict out in
-- open woods: there's always somewhere behind you.
local function seenBy(p: Vector3, range: number, who: Player?, cone: number?): boolean
	local model = api.parts()
	local ignore: { Instance } = { model }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(ignore, pl.Character)
		end
	end
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(ignore, minions)
	end
	rayParams.FilterDescendantsInstances = ignore
	for _, pl in participants() do
		if who and pl ~= who then
			continue
		end
		local c = pl.Character
		local h = c and c:FindFirstChild("Head") :: BasePart?
		if h then
			local off = p - h.Position
			local inFront = true
			if cone then
				local r = rootOf(pl)
				local look = if r then flat(r.CFrame.LookVector) else Vector3.zero
				local fo = flat(off)
				inFront = look.Magnitude < 0.1 or fo.Magnitude < 1 or look.Unit:Dot(fo.Unit) > cone
			end
			if inFront and off.Magnitude < range and workspace:Raycast(h.Position, off, rayParams) == nil then
				return true
			end
		end
	end
	return false
end

-- Is `p` looking roughly at Sunny?
local function lookingAtMe(p: Player, within: number): boolean
	local _, _, root = api.parts()
	local r = rootOf(p)
	if not root or not r then
		return false
	end
	local off = flat(root.Position - r.Position)
	if off.Magnitude > within or off.Magnitude < 0.5 then
		return false
	end
	local look = flat(r.CFrame.LookVector)
	if look.Magnitude < 0.1 then
		return false
	end
	return look.Unit:Dot(off.Unit) > 0.8 and seenBy(root.Position + Vector3.new(0, 4, 0), within + 5, p)
end

local function allNodes(): { Vector3 }
	local list = {}
	for _, zone in nodes do
		for _, n in zone do
			table.insert(list, n)
		end
	end
	return list
end

-- A node `minD`..`maxD` from `around` that nobody can see (nil if none).
local function hiddenNode(around: Vector3, minD: number, maxD: number, zones: { string }?): Vector3?
	local pool = {}
	if zones then
		for _, z in zones do
			for _, n in nodes[z] or {} do
				table.insert(pool, n)
			end
		end
	else
		pool = allNodes()
	end
	local cands = {}
	local own = keeping()
	for _, n in pool do
		local d = flat(n - around).Magnitude
		if d >= minD and d <= maxD and not (own and outsideBy(n) > 0) then
			table.insert(cands, n)
		end
	end
	for _ = 1, math.min(#cands, 14) do
		local i = math.random(1, #cands)
		local n = cands[i]
		table.remove(cands, i)
		if not seenBy(n + Vector3.new(0, 4, 0), 260, nil, 0.3) then
			return n
		end
	end
	return nil
end

local function setPatrolTo(points: { Vector3 })
	if #points == 0 then
		return
	end
	table.clear(patrol)
	for _, p in points do
		table.insert(patrol, p)
	end
end

local function nodesNear(pos: Vector3, r: number): { Vector3 }
	local list = {}
	for _, n in allNodes() do
		if flat(n - pos).Magnitude < r then
			table.insert(list, n)
		end
	end
	return list
end

local CAMP_ZONES = {
	"Camp",
	"Lodge",
	"Director",
	"Mess",
	"Cabins",
	"Boathouse",
	"Barn",
	"Infirmary",
	"Chapel",
	"Garage",
}

local function campNodes(): { Vector3 }
	local list = {}
	for _, z in CAMP_ZONES do
		for _, n in nodes[z] or {} do
			table.insert(list, n)
		end
	end
	return list
end

local function whistle(blasts: number)
	local _, _, _, head = api.parts()
	if head then
		Net.Event:FireAllClients("Night4", "Whistle", head, blasts)
	end
end

-- Park out of the way (Part 1, between appearances).
local function park()
	custom.parked = true
	custom.apparition = false
	api.setState("Lurk")
	placeAt(groundUnder(parkedAt))
	stop()
end

local function isParked(): boolean
	return api.state() == "Lurk" and custom.parked == true
end

local function hold(st: string, seconds: number, after: (() -> ())?)
	custom.until_ = os.clock() + seconds
	custom.after = after
	api.setState(st)
	stop()
end

-- Catch anyone in reach (custom states skip the shared AI's own check).
local function reach(): boolean
	local _, _, root = api.parts()
	if not root then
		return false
	end
	for _, p in participants() do
		if not p:GetAttribute("Hidden") and not p:GetAttribute("InCutscene") then
			local r = rootOf(p)
			if r and (r.Position - root.Position).Magnitude < Config.Monster.KillDistance then
				api.kill(p)
				return true
			end
		end
	end
	return false
end

-- Custom states -------------------------------------------------------------------------------------

local function startStalk(victim: Player)
	custom.victim = victim
	custom.since = os.clock()
	custom.looked = 0
	custom.slip = nil
	custom.parked = false
	api.setState("Stalk")
	whistle(3)
end

local function lurkTick(t: number): boolean
	local _, humanoid, root = api.parts()
	if not root or not humanoid then
		return true
	end
	humanoid.WalkSpeed = 0
	if custom.parked then
		return true
	end
	if reach() then
		return true
	end
	-- Someone on foot walks up to him: he comes for them.
	for _, p in participants() do
		local r = rootOf(p)
		if r and not seated(p) and (r.Position - root.Position).Magnitude < 34 and api.canSee(p) then
			api.startChase(p)
			return true
		end
	end
	if custom.apparition then
		-- Stood in the headlights: once the car's gone by (or he's been there long enough), gone.
		local closest = math.huge
		for _, p in participants() do
			local r = rootOf(p)
			if r then
				closest = math.min(closest, (r.Position - root.Position).Magnitude)
			end
		end
		custom.minD = math.min(custom.minD or math.huge, closest)
		local passed = custom.minD < 70 and closest > custom.minD + 25
		local unseen = passed and not seenBy(root.Position + Vector3.new(0, 4, 0), 400, nil, 0.3)
		if unseen or (passed and closest > 160) or t > (custom.until_ or 0) then
			park()
		end
		if custom.target then
			face(custom.target)
		end
	end
	return true
end

local function stalkTick(t: number, dt: number): boolean
	local _, humanoid, root = api.parts()
	local victim = custom.victim
	if not root or not humanoid or not victim then
		api.startPatrol()
		return true
	end
	if not Game.Survivors.isAlive(victim) or victim:GetAttribute("Hidden") or not victim.Parent then
		custom.victim = nil
		api.investigate(root.Position)
		return true
	end
	if reach() then
		return true
	end
	local vr = rootOf(victim)
	if not vr then
		api.startPatrol()
		return true
	end
	if keeping() and outsideBy(vr.Position) > CAMP_GROUND.margin then
		-- Off his ground: he goes to the edge to look, and no further.
		custom.victim = nil
		api.investigate(vr.Position)
		return true
	end
	local d = flat(vr.Position - root.Position).Magnitude
	-- Somebody else found him: the stalk is over.
	for _, p in participants() do
		local r = rootOf(p)
		if p ~= victim and r and (r.Position - root.Position).Magnitude < 26 and api.canSee(p) then
			api.startChase(p)
			return true
		end
	end
	if custom.slip then
		-- Slipping away from the light: walk briskly to cover, then pick the trail up again.
		humanoid.WalkSpeed = 14
		humanoid:MoveTo(custom.slip)
		if
			flat(custom.slip - root.Position).Magnitude < 5
			or not seenBy(root.Position + Vector3.new(0, 4, 0), 300, victim, 0.3)
		then
			custom.unseen = (custom.unseen or 0) + dt
			if custom.unseen > 1.5 or flat(custom.slip - root.Position).Magnitude < 5 then
				custom.slip = nil
				custom.unseen = 0
			end
		end
		return true
	end
	if lookingAtMe(victim, 120) then
		custom.looked = (custom.looked or 0) + dt
		stop()
		face(vr.Position)
		if custom.looked > 0.7 then
			custom.looked = 0
			local away = root.Position + flat(root.Position - vr.Position).Unit * 40
			-- Back off to a node further from them, behind cover if there's one.
			local mine = flat(root.Position - vr.Position).Magnitude
			local pick: Vector3? = nil
			for _, n in nodesNear(root.Position, 80) do
				if flat(n - vr.Position).Magnitude > mine + 15 then
					if not seenBy(n + Vector3.new(0, 4, 0), 300, victim) then
						pick = n
						break
					end
					pick = pick or n
				end
			end
			custom.slip = pick or away
		end
		return true
	end
	custom.looked = math.max(0, (custom.looked or 0) - dt)
	-- Alone enough, close enough, long enough: he comes.
	local alone = true
	for _, p in participants() do
		local r = rootOf(p)
		if p ~= victim and r and (r.Position - vr.Position).Magnitude < (mode.BuddyRadius or 45) then
			alone = false
		end
	end
	if (alone and d < 24) or t - custom.since > 38 then
		if alone then
			hold("Whistle", 1.1, function()
				if Game.Survivors.isAlive(victim) and not victim:GetAttribute("Hidden") then
					api.startChase(victim)
				else
					api.startPatrol()
				end
			end)
			whistle(3)
		else
			api.startPatrol()
		end
		return true
	end
	-- Follow at a distance, from behind.
	local back = flat(vr.CFrame.LookVector)
	back = if back.Magnitude > 0.1 then -back.Unit else Vector3.new(0, 0, 1)
	local want = vr.Position + back * 36
	humanoid.WalkSpeed = if d > 60 then 15 else math.clamp(flat(vr.AssemblyLinearVelocity).Magnitude + 1, 6, 13)
	if t - (custom.lastPath or 0) > 1.2 then
		custom.lastPath = t
		api.setGoal(want, true)
	end
	api.followPath()
	return true
end

local function holdTick(t: number): boolean
	stop()
	if custom.victim then
		local r = rootOf(custom.victim)
		if r then
			face(r.Position)
		end
	end
	if reach() then
		return true
	end
	if custom.until_ and t > custom.until_ then
		custom.until_ = nil
		local after = custom.after
		custom.after = nil
		if after then
			after()
		else
			api.startPatrol()
		end
	end
	return true
end

-- Finale: run the truck down, or cut through the trees to meet it further on.
local function pursueTick(t: number): boolean
	local _, humanoid, root = api.parts()
	if not root or not humanoid then
		return true
	end
	local car = carFn and carFn()
	local pos: Vector3? = nil
	local speed = 0
	local occupants: { Player } = {}
	if car then
		local ok, p = pcall(car.position)
		if ok then
			pos = p
		end
		local ok2, s = pcall(car.speed)
		speed = if ok2 and typeof(s) == "number" then s else 0
		local ok3, o = pcall(car.occupants)
		occupants = if ok3 and typeof(o) == "table" then o else {}
	end
	if not pos or #occupants == 0 then
		-- Nobody in the truck: back to plain hunting.
		local best, bestD = nil, math.huge
		for _, p in participants() do
			local r = rootOf(p)
			if r then
				local dd = (r.Position - root.Position).Magnitude
				if dd < bestD then
					best, bestD = p, dd
				end
			end
		end
		if best then
			api.startChase(best)
		else
			api.startPatrol()
		end
		return true
	end
	if reach() then
		return true
	end
	local d = flat(pos - root.Position).Magnitude
	if d < 7.5 and speed < 9 and t > (custom.grabAt or 0) then
		custom.grabAt = t + 6
		local victim = occupants[math.random(1, #occupants)]
		if victim and Game.Survivors.isAlive(victim) then
			api.kill(victim)
			return true
		end
	end
	humanoid.WalkSpeed = mode.MonsterChaseSpeed + 4
	if d < 150 then
		farSince = 0
		humanoid:MoveTo(pos)
	else
		farSince = if farSince == 0 then t else farSince
		api.setGoal(pos)
		api.followPath()
		if t - farSince > 4 and t > (custom.ambushAt or 0) then
			-- Into the trees and out again ahead of the headlights.
			custom.ambushAt = t + (if mode.Mode == "Hard" then 10 elseif mode.Mode == "Easy" then 20 else 14)
			farSince = 0
			local carObj = car
			local vel = Vector3.zero
			local okm, m = pcall(function()
				return carObj.Model
			end)
			local okv, cv = pcall(function()
				return carObj.velocity()
			end)
			if okv and typeof(cv) == "Vector3" then
				vel = flat(cv)
			elseif okm and m and m.PrimaryPart then
				vel = flat(m.PrimaryPart.AssemblyLinearVelocity)
			end
			local dir = if vel.Magnitude > 2 then vel.Unit else Vector3.new(0, 0, 1)
			local best, bestScore = nil, -math.huge
			for _, n in nodes.Road or {} do
				local off = flat(n - pos)
				local dist = off.Magnitude
				if dist > 110 and dist < 230 then
					local score = off.Unit:Dot(dir) - math.abs(dist - 160) / 400
					if score > bestScore then
						best, bestScore = n, score
					end
				end
			end
			if best and bestScore > 0.6 then
				placeAt(groundUnder(best), pos)
			end
		end
	end
	return true
end

-- A seated player's velocity, from how far they went since the last road check (about a second):
-- the car body rides rigid aligns, so AssemblyLinearVelocity reads zero.
local lastSeatPos: { [Player]: { pos: Vector3, t: number } } = setmetatable({}, { __mode = "k" }) :: any
local function seatVelocity(p: Player, r: BasePart, t: number): Vector3
	local last = lastSeatPos[p]
	lastSeatPos[p] = { pos = r.Position, t = t }
	if not last or t - last.t > 3 or t - last.t < 0.2 then
		return Vector3.zero
	end
	local v = flat(r.Position - last.pos) / (t - last.t)
	return if v.Magnitude > 250 then Vector3.zero else v
end

-- Part 1: where is he? (Only with ROAD_HAUNT: otherwise parked until the camp road.)
local function roadTick(t: number)
	if not ROAD_HAUNT or t - lastRoadCheck < 1 then
		return
	end
	lastRoadCheck = t
	local _, _, root = api.parts()
	if not root then
		return
	end
	local foot: { Player } = {}
	local carPos: Vector3? = nil
	local carVel = Vector3.zero
	for _, p in participants() do
		local r = rootOf(p)
		if r then
			if seated(p) then
				footSince[p] = nil
				carPos = r.Position
				carVel = seatVelocity(p, r, t)
			elseif not p:GetAttribute("InCutscene") then
				footSince[p] = footSince[p] or t
				table.insert(foot, p)
			end
		end
	end
	local st = api.state()
	local waitOnFoot = if mode.Mode == "Hard" then 12 elseif mode.Mode == "Easy" then 28 else 18
	if #foot > 0 then
		-- The longest-out player draws him.
		local anchor, since = foot[1], footSince[foot[1]] or t
		for _, p in foot do
			if (footSince[p] or t) < since then
				anchor, since = p, footSince[p] or t
			end
		end
		local ar = rootOf(anchor)
		if not ar then
			return
		end
		local far = (ar.Position - root.Position).Magnitude > 380
		if (isParked() or (far and st ~= "Chase")) and t - since > waitOnFoot then
			local n = hiddenNode(ar.Position, 80, 170)
			if n then
				custom.parked = false
				custom.apparition = false
				placeAt(groundUnder(n), ar.Position)
				setPatrolTo(nodesNear(ar.Position, 260))
				api.startPatrol()
				Net.Event:FireAllClients("Sfx", "N4WhistleLong", n, { Volume = 1.2, RollOffMaxDistance = 700 })
			end
		end
		return
	end
	-- Everyone's in the car.
	if not isParked() and st ~= "Lurk" and carPos then
		if (carPos - root.Position).Magnitude > 160 and carVel.Magnitude > 15 then
			custom.leaveAt = custom.leaveAt or (t + 5)
			if t > custom.leaveAt then
				custom.leaveAt = nil
				park()
			end
		else
			custom.leaveAt = nil
		end
		return
	end
	-- Parked: now and then, in the headlights ahead.
	if isParked() and carPos and carVel.Magnitude > 25 and t > nextApparition then
		local maxN = if mode.Mode == "Hard" then 5 elseif mode.Mode == "Easy" then 2 else 3
		if apparitions >= maxN then
			nextApparition = math.huge
			return
		end
		local dir = carVel.Unit
		local best, bestScore = nil, -math.huge
		for _, n in nodes.Road or {} do
			local off = flat(n - carPos)
			local dist = off.Magnitude
			if dist > 170 and dist < 320 then
				local score = off.Unit:Dot(dir)
				if score > bestScore then
					best, bestScore = n, score
				end
			end
		end
		if best and bestScore > 0.93 then
			apparitions += 1
			nextApparition = t + math.random(80, 140)
			custom.parked = false
			custom.apparition = true
			custom.minD = math.huge
			custom.until_ = t + 30
			custom.target = carPos
			placeAt(groundUnder(best), carPos)
			api.setState("Lurk")
		else
			nextApparition = t + 6
		end
	end
end

-- Doors in his way: he opens them (and leaves them open).
local function openDoors(t: number)
	if t - lastDoorCheck < 0.3 then
		return
	end
	lastDoorCheck = t
	local _, _, root = api.parts()
	if not root then
		return
	end
	for _, d in doors do
		local s = d.state
		if not s.open and not s.locked and not s.busy and (d.pos - root.Position).Magnitude < 8 then
			pcall(s.set, true)
		end
	end
end

-- Profile hooks ---------------------------------------------------------------------------------------

local lastTick = 0
local CUSTOM =
	{ Lurk = true, Stalk = true, Watch = true, Whistle = true, Pursue = true, Reveal = true, Slash = true, Hold = true }

local function tick(a: any, t: number): boolean
	api = a
	local dt = math.clamp(t - lastTick, 0, 0.3)
	lastTick = t
	local model, humanoid, root = a.parts()
	if not model or not humanoid or not root then
		return false
	end
	if calm then
		stop()
		return true
	end
	openDoors(t)
	local st = a.state()
	if st == "Lurk" then
		if phase == "Road" then
			roadTick(t)
		end
		return lurkTick(t)
	elseif st == "Stalk" then
		return stalkTick(t, dt)
	elseif st == "Watch" or st == "Whistle" or st == "Hold" or st == "Reveal" or st == "Slash" then
		return holdTick(t)
	elseif st == "Pursue" then
		return pursueTick(t)
	end
	if phase == "Road" then
		roadTick(t)
		if a.state() == "Lurk" then
			return true
		end
	elseif phase == "Finale" and (st == "Patrol" or st == "Search" or st == "Investigate") then
		local car = carFn and carFn()
		local ok, occ = false, nil
		if car then
			ok, occ = pcall(car.occupants)
		end
		if ok and typeof(occ) == "table" and #occ > 0 then
			a.setState("Pursue")
			return true
		end
	end
	-- First proper sight of somebody far off: he stops and stares a moment before he comes.
	if st == "Patrol" or st == "Investigate" or st == "Search" then
		for _, p in participants() do
			if a.canSee(p) and a.awareness(p) >= 0.85 then
				local r = rootOf(p)
				local d = if r then (r.Position - root.Position).Magnitude else 0
				if d > 18 and t - lastWatch > 16 then
					lastWatch = t
					custom.victim = p
					hold("Watch", 1.3, function()
						local v = custom.victim
						if v and Game.Survivors.isAlive(v) and not v:GetAttribute("Hidden") then
							whistle(3)
							api.startChase(v)
						else
							api.startPatrol()
						end
					end)
					a.setAwareness(p, 1)
					return true
				end
			end
		end
	end
	return false
end

local function onHear(pos: Vector3, _radius: number, kind: string): boolean
	if not api or calm then
		return true
	end
	local st = api.state()
	if isParked() then
		-- Dogs barking and broken rules carry: he comes to see.
		if kind == "Shriek" or kind == "Rule" then
			Sunny.drawTo(pos)
		end
		return true
	end
	if CUSTOM[st] then
		return true
	end
	return false
end

local function sightRange(player: Player, r: number): number
	if sightHook then
		r = sightHook(player, r)
	end
	return r
end

-- Public -------------------------------------------------------------------------------------------------

function Sunny.profile(): { [string]: any }
	setPatrolTo(if ROAD_HAUNT then (nodes.Road or { parkedAt }) else campNodes())
	if #patrol == 0 then
		table.insert(patrol, parkedAt)
	end
	local prof = {
		id = "Night4",
		build = TeacherRig.build,
		spawn = parkedAt + Vector3.new(0, 4, 0),
		patrol = patrol,
		outsidePatrol = nil,
		chaseByEar = true,
		grabEscape = true,
		-- After a run-in he gives the ones involved a breather, then the pressure builds again
		-- (Monster pacing, Config.Monster.Pacing), as on Night 1.
		pacing = true,
		watchStates = { Watch = true, Stalk = true, Lurk = true },
		lines = LINES,
		agent = {
			AgentRadius = 1.3,
			AgentHeight = 7.5,
			AgentCanJump = false,
			AgentCanClimb = false,
			WaypointSpacing = 5,
			Costs = { Water = 40 },
		},
		attributes = TeacherRig.attributes({
			CaughtTitle = "LIGHTS OUT",
			CaughtText = "Three short whistle blasts. Rules are rules.",
		}),
		namelessKillText = "was put to bed",
		resultText = "Lights out",
		sightRange = sightRange,
		tick = tick,
		onHear = onHear,
		onSpawn = function(model: Model)
			rayParams.FilterDescendantsInstances = { model }
			TeacherRig.animate(model)
		end,
		-- He keeps to the camp (until the finale: Sunny.setPhase).
		territory = CAMP_GROUND,
	}
	current = prof
	return prof
end

-- Is `pos` on his ground (within `slack` studs of it)? The camp pocket, whatever the phase.
function Sunny.owns(pos: Vector3, slack: number?): boolean
	return outsideBy(pos) <= (slack or 0)
end

function Sunny.setNodes(n: { [string]: { Vector3 } })
	nodes = n
end

function Sunny.registerDoor(state: any, pos: Vector3)
	table.insert(doors, { state = state, pos = pos })
end

function Sunny.setCar(fn: (() -> any)?)
	carFn = fn
end

function Sunny.setSightHook(fn: ((Player, number) -> number)?)
	sightHook = fn
end

function Sunny.setPhase(p: string)
	phase = p
	if current then
		-- (Monster reads it live: off his ground only for the finale's pursuit.)
		current.territory = if p == "Finale" then nil else CAMP_GROUND
	end
	if not api then
		return
	end
	if p == "Camp" then
		setPatrolTo(campNodes())
	elseif p == "Finale" then
		local list = campNodes()
		for _, n in nodes.Road_CampRoad or {} do
			table.insert(list, n)
		end
		for _, n in nodes.Road_County or {} do
			table.insert(list, n)
		end
		setPatrolTo(list)
	end
end

function Sunny.phase(): string
	return phase
end

-- Round start.
function Sunny.reset(difficulty)
	mode = difficulty
	api = Game.Monster
	phase = "Road"
	if current then
		current.territory = CAMP_GROUND
	end
	calm = false
	table.clear(custom)
	table.clear(footSince)
	lastWatch = 0
	apparitions = 0
	nextApparition = math.huge
	farSince = 0
end

-- He's out there now (Part 1: parked until he has a reason).
function Sunny.wake(firstApparitionIn: number?)
	api = Game.Monster
	if api.state() == "Inactive" then
		api.activate()
	end
	park()
	nextApparition = os.clock() + (firstApparitionIn or 50)
end

function Sunny.park()
	api = Game.Monster
	park()
end

-- Put him somewhere for a cutscene / event, in state `st` (default "Hold").
function Sunny.place(cf: CFrame, st: string?)
	api = Game.Monster
	if api.state() == "Inactive" then
		api.activate()
	end
	custom.parked = false
	custom.apparition = false
	teleport(cf)
	api.setState(st or "Hold")
	custom.until_ = nil
	custom.after = nil
	stop()
end

function Sunny.release()
	api = Game.Monster
	custom.until_ = os.clock()
	custom.after = function()
		api.startPatrol()
	end
	if api.state() ~= "Hold" and api.state() ~= "Reveal" and api.state() ~= "Slash" then
		api.startPatrol()
	end
end

function Sunny.whistle(n: number?)
	api = Game.Monster
	whistle(n or 3)
end

-- Something loud or a rule broken at `pos`: he comes to look, cutting through the woods first
-- if he's far off. Beyond his ground only from `outside` studs out (default hearOutside),
-- and then only to the edge.
function Sunny.drawTo(pos: Vector3, outside: number?): boolean
	api = Game.Monster
	if calm or not api.profile() or api.profile().id ~= "Night4" then
		return false
	end
	if keeping() and outsideBy(pos) > (outside or CAMP_GROUND.hearOutside) then
		return false
	end
	local st = api.state()
	if
		st == "Inactive"
		or st == "Kill"
		or st == "Chase"
		or st == "Hunt"
		or st == "Pursue"
		or st == "Reveal"
		or st == "Slash"
		or st == "Hold"
	then
		return false
	end
	local _, _, root = api.parts()
	local at = if keeping() then intoGround(pos) else pos
	if root and (root.Position - at).Magnitude > 160 then
		local n = hiddenNode(at, 70, 140)
		if n then
			placeAt(groundUnder(n), at)
		end
	end
	custom.parked = false
	custom.apparition = false
	api.investigate(pos)
	if math.random() < 0.6 then
		api.say("Called")
	end
	return true
end

function Sunny.stalk(player: Player): boolean
	api = Game.Monster
	if calm then
		return false
	end
	local st = api.state()
	if
		st == "Inactive"
		or st == "Kill"
		or st == "Chase"
		or st == "Hunt"
		or st == "Stalk"
		or CUSTOM[st] and st ~= "Lurk"
	then
		return false
	end
	local r = rootOf(player)
	local _, _, root = api.parts()
	if not r or not root then
		return false
	end
	if keeping() and outsideBy(r.Position) > CAMP_GROUND.margin then
		return false -- (off his ground)
	end
	if (root.Position - r.Position).Magnitude > 120 then
		local n = hiddenNode(r.Position, 50, 100)
		if n then
			placeAt(groundUnder(n), r.Position)
		end
	end
	startStalk(player)
	return true
end

-- The PA's been pulled: straight to the office, furious.
function Sunny.huntTo(pos: Vector3)
	api = Game.Monster
	local _, _, root = api.parts()
	if root and (root.Position - pos).Magnitude > 200 then
		local n = hiddenNode(pos, 90, 160)
		if n then
			placeAt(groundUnder(n), pos)
		end
	end
	custom.parked = false
	api.hunt(pos, "Called")
end

function Sunny.startPursuit()
	api = Game.Monster
	custom.parked = false
	api.setEnraged(true)
	api.setState("Pursue")
end

function Sunny.setCalm(on: boolean)
	calm = on
	api = Game.Monster
	if on and api.parts() then
		park()
	end
end

function Sunny.describe(): string
	api = Game.Monster
	local _, _, root = api.parts()
	local where = if root then string.format("(%.0f, %.0f)", root.Position.X - O.X, root.Position.Z - O.Z) else "?"
	return string.format(
		"%s · phase %s · %s%s · %s · apparitions %d%s",
		api.state(),
		phase,
		where,
		if custom.parked then " parked" else "",
		if keeping() then "keeps to the camp" else "off his ground (finale)",
		apparitions,
		if ROAD_HAUNT then "" else " (road haunt off)"
	)
end

function Sunny.stop()
	nextApparition = math.huge
	carFn = nil
	table.clear(custom)
end

function Sunny.init(game_)
	Game = game_
	api = Game.Monster
	Players.PlayerRemoving:Connect(function(p)
		footSince[p] = nil
		if custom.victim == p then
			custom.victim = nil
		end
	end)
end

return Sunny
