-- ModuleScript → Server.Nights.Night3.Demon
-- The teacher on the island (server/TeacherRig): what the Choir called up, and he answered. His
-- behaviour here, layered over the shared Monster AI through profile hooks. ("It" below.)
--
--   Dormant   it starts standing in the summoning pit while you struggle with your bonds
--   Rising    it rises, looks at you, and steps into the dark (vanishes somewhere else)
--   Stare     the first time it sees you it stops dead and stares for a heartbeat. Then it comes.
--   Repelled  it cannot enter a lit candle circle or a salt ring. It waits at the edge...
--   Snuff     ...and after a few seconds it leans in and breathes the candles out.
--   Blink     while nobody is looking at it, it steps through the dark to somewhere behind you.
--   Darkness  every circle that goes out makes it faster (DarkPatrolBonus / DarkChaseBonus).
--   By ear    mid-chase it follows your footsteps out of sight (profile.chaseByEar): crouch, stand
--             still or get into a hide (unseen) and it loses you.
--   Drawn     a loud job finished anywhere (Objectives: Demon.drawTo) brings it to look, stepping
--             through the dark first if it's far off.
--   Its ground while the Choir has the island (Objectives: from the doors coming open to the first
--             pull of the boat's cord) it keeps to the temple and its forecourt (Demon.GROUND, the
--             shared AI's profile.territory): the island is the Choir's search and the husks'. It
--             doesn't step through the dark, come to a hide or answer a draw beyond it. The cord's
--             first pull lets it out (Demon.setGround(false)): from there to the boat, it is
--             everywhere again.
--   Listening stay hidden too long and it comes to stand at your hiding place (HideSenseTime). It
--             can't see in: it only catches you if you step out while it's there.
-- It speaks in the teacher's low voice (TeacherRig.attributes), with the island's own lines too.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(ReplicatedStorage.Shared.Nights.Night3)
local TeacherRig = require(script.Parent.Parent.Parent.TeacherRig)
local Wards = require(script.Parent.Wards)

-- His root above his feet (the model's pivot is his feet).
local ROOT_UP = TeacherRig.ROOT_UP

local Demon = {}

local L = Data.Layout
local Game
local api: any = nil
local mode: any = nil
local base = { patrol = 8.5, chase = 17.5 }
local patrol: { Vector3 } = {}
-- The island, once the doors are open (the shared AI's outsidePatrol, read live).
local outside: { Vector3 } = {}
local nodes: { [string]: { Vector3 } } = { Basement = {}, Temple = {}, Island = {} }
local zones: { string } = { "Basement" }

-- The temple and its forecourt (world XZ; profile.territory while it's set). The back stops at the
-- temple's wall: the cliff graveyard is the island's.
local O = L.Origin
Demon.GROUND = {
	minX = O.X - 66,
	maxX = O.X + 66,
	minZ = O.Z + 10,
	maxZ = O.Z + 196,
	margin = 10,
	hearOutside = 40,
	y = L.TF + 1,
}
local current: any = nil -- this round's profile (the shared AI reads its territory live)
local onGround: any = nil -- its ground while it has one (Demon.GROUND), else nil

-- How far outside its ground `p` is (0 inside, or while it has none).
local function offGround(p: Vector3): number
	local g = onGround
	if not g then
		return 0
	end
	local dx = math.max(g.minX - p.X, 0, p.X - g.maxX)
	local dz = math.max(g.minZ - p.Z, 0, p.Z - g.maxZ)
	return math.sqrt(dx * dx + dz * dz)
end

-- Where it may step through the dark to near `pos`: on its ground, every node there (the forecourt
-- is "Island" but its); else the zone's.
local function nodesFor(pos: Vector3): { Vector3 }
	if not onGround then
		return nodes[Demon.zoneOf(pos)] or {}
	end
	local list = {}
	for _, z in { "Temple", "Island" } do
		for _, n in nodes[z] or {} do
			if offGround(n) == 0 then
				table.insert(list, n)
			end
		end
	end
	return list
end

local custom = {
	until_ = 0,
	ward = nil :: any,
	since = 0,
	victim = nil :: Player?,
	snuffed = false,
	orbit = 0,
}
local near = { ward = nil :: any, since = 0, lastSnuff = 0 }
local lastStare = 0
local nextBlink = 0
local nextWhisper = 0
local lastSay = 0
local lastStateSeen = "Inactive"

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local LINES = TeacherRig.lines({
	Patrol = {
		"You were promised to me.",
		"There is no morning on this island.",
		"The candles are going out.",
	},
	Investigate = { "Little offering... is that you?" },
	Chase = { "COME BACK TO THE ALTAR." },
	Whisper = {
		"You were promised to me.",
		"The candles are going out.",
		"They gave me your name.",
		"Come back to the altar.",
		"Every flame dies.",
		"I can hear your heart.",
		"There is no morning on this island.",
	},
	Spotted = {
		"There you are.",
		"Little offering.",
		"Mine.",
		"I see you.",
	},
	Repelled = {
		"Put out the light.",
		"It cannot burn forever.",
		"Step out of the circle.",
	},
	Lost = {
		"The dark is patient.",
		"Hide. The candles won't last.",
		"I will wait.",
	},
	Kill = {
		"Promised.",
		"The offering is accepted.",
		"At last.",
	},
	Called = {
		"You will not leave my island.",
		"There is no shore for you.",
	},
})

-- Zones ------------------------------------------------------------------------------------------

local function inBox(p: Vector3, b): boolean
	return p.X >= b.min.X and p.X <= b.max.X and p.Y >= b.min.Y and p.Y <= b.max.Y and p.Z >= b.min.Z and p.Z <= b.max.Z
end

function Demon.zoneOf(p: Vector3): string
	if inBox(p, L.Chamber) or inBox(p, L.Stair) or inBox(p, L.Crypt) then
		return "Basement"
	elseif inBox(p, L.Temple) then
		return "Temple"
	end
	return "Island"
end

function Demon.setNodes(list: { [string]: { Vector3 } })
	nodes = list
end

-- Which parts of the map it patrols (the shared AI reads `patrol` and `outsidePatrol` live). The
-- island goes in outsidePatrol (Difficulty.MonsterRoamsOutside) unless that's switched off.
function Demon.setZones(list: { string })
	zones = list
	table.clear(patrol)
	table.clear(outside)
	for _, z in list do
		local into = if z == "Island" and not (mode and mode.MonsterRoamsOutside == false) then outside else patrol
		for _, p in nodes[z] or {} do
			table.insert(into, p)
		end
	end
	if #patrol == 0 then
		for _, p in nodes.Basement do
			table.insert(patrol, p)
		end
	end
end

-- Helpers -----------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function headOf(p: Player): BasePart?
	local c = p.Character
	return c and (c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")) :: BasePart?
end

local function say(category: string, chance: number?)
	if not api or (chance and math.random() > chance) then
		return
	end
	local t = os.clock()
	if t - lastSay < 6 then
		return
	end
	lastSay = t
	api.say(category)
end

-- Can any living player see `point` (in their view, nothing in the way)?
local function seenBy(point: Vector3, cone: number, range: number, ignore: { Instance }): boolean
	for _, p in Game.Survivors.alivePlayers() do
		local h = headOf(p)
		local r = Game.Survivors.root(p)
		if h and r and not p:GetAttribute("Hidden") then
			local offset = point - h.Position
			local d = offset.Magnitude
			if d < range then
				local look = flat(r.CFrame.LookVector)
				local dir = flat(offset)
				local inView = d < 6
					or (
						dir.Magnitude > 0.1
						and look.Magnitude > 0.1
						and look.Unit:Dot(dir.Unit) > math.cos(math.rad(cone))
					)
				if inView then
					local list = table.clone(ignore)
					table.insert(list, p.Character :: Model)
					rayParams.FilterDescendantsInstances = list
					if workspace:Raycast(h.Position, offset, rayParams) == nil then
						return true
					end
				end
			end
		end
	end
	return false
end

local function face(root: BasePart, pos: Vector3)
	local f = Vector3.new(pos.X, root.Position.Y, pos.Z)
	if (f - root.Position).Magnitude > 0.2 then
		root.CFrame = CFrame.lookAt(root.Position, f)
	end
end

local function stop(humanoid: Humanoid, root: BasePart)
	humanoid.WalkSpeed = 0
	humanoid:MoveTo(root.Position)
end

-- Kill anyone unprotected within reach (used while the shared AI's step is skipped).
local function reach(root: BasePart): boolean
	for _, p in Game.Survivors.alivePlayers() do
		if not p:GetAttribute("Hidden") then
			local r = Game.Survivors.root(p)
			if
				r
				and (r.Position - root.Position).Magnitude < Config.Monster.KillDistance
				and not Wards.protects(r.Position)
			then
				api.kill(p)
				return true
			end
		end
	end
	return false
end

-- Stepping through the dark ----------------------------------------------------------------

local function teleport(model: Model, ground: Vector3, lookAt: Vector3?)
	local root = model.PrimaryPart
	local from = if root then root.Position else model:GetPivot().Position + Vector3.new(0, ROOT_UP, 0)
	-- (His pivot is his feet.)
	local cf = if lookAt then CFrame.lookAt(ground, Vector3.new(lookAt.X, ground.Y, lookAt.Z)) else CFrame.new(ground)
	model:PivotTo(cf)
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
	Net.Event:FireAllClients("Night3", "Blink", from, ground + Vector3.new(0, ROOT_UP, 0))
end

-- Nodes are stored at ground + 2.
local function groundOf(node: Vector3): Vector3
	return node - Vector3.new(0, 2, 0)
end

local function farthestNode(list: { Vector3 }): Vector3?
	local best, bestD = nil, -1
	for _, n in list do
		local closest = math.huge
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if r then
				closest = math.min(closest, (r.Position - n).Magnitude)
			end
		end
		if closest > bestD then
			best, bestD = n, closest
		end
	end
	return best
end

-- Blink to a dark spot 26-50 studs from `player`, out of everyone's sight, preferably behind.
local function blinkNear(player: Player, force: boolean?): boolean
	local model = api.parts()
	local r = Game.Survivors.root(player)
	if not model or not r then
		return false
	end
	if offGround(r.Position) > 0 then
		return false
	end
	local look = flat(r.CFrame.LookVector)
	local best, bestScore = nil, math.huge
	for _, n in nodesFor(r.Position) do
		local d = (n - r.Position).Magnitude
		if d > 24 and d < 52 and math.abs(n.Y - r.Position.Y) < 14 and not Wards.at(groundOf(n), 6) then
			local dir = flat(n - r.Position)
			local front = if dir.Magnitude > 0.1 and look.Magnitude > 0.1 then look.Unit:Dot(dir.Unit) else 0
			local score = math.abs(d - 34) + front * 18 + math.random() * 6
			if score < bestScore and (force or not seenBy(n + Vector3.new(0, 4, 0), 65, 140, { model })) then
				best, bestScore = n, score
			end
		end
	end
	if not best then
		return false
	end
	teleport(model, groundOf(best), r.Position)
	nextBlink = os.clock() + 8
	api.investigate(r.Position + Vector3.new(math.random(-8, 8), 0, math.random(-8, 8)))
	return true
end

-- Step through the dark to a node 40-85 studs from `pos` (out of everyone's sight), if it's more
-- than `far` away: how a sound on the far side of the island still brings it.
local function closeIn(pos: Vector3, far: number): boolean
	local model, _, root = api.parts()
	if not model or not root or (root.Position - pos).Magnitude < far then
		return false
	end
	local best, bestScore = nil, math.huge
	for _, n in nodesFor(pos) do
		local d = (n - pos).Magnitude
		if d > 40 and d < 85 and not Wards.at(groundOf(n), 6) then
			local score = math.abs(d - 60) + math.random() * 12
			if score < bestScore and not seenBy(n + Vector3.new(0, 4, 0), 65, 140, { model }) then
				best, bestScore = n, score
			end
		end
	end
	if not best then
		return false
	end
	teleport(model, groundOf(best), pos)
	nextBlink = os.clock() + 10
	return true
end

-- Hiding too long ------------------------------------------------------------------------------
-- Someone who stays in a hiding place past HideSenseTime: it comes and stands at the way out,
-- listening. It never pulls you out (it didn't see you go in); leaving while it's there is
-- what gets you caught.

local hiddenSince: { [Player]: number } = {}
local nextSense = 0
local lastSense = -math.huge

local function senseHiders(a: any, t: number, act: boolean): boolean
	if t < nextSense then
		return false
	end
	nextSense = t + 1
	local wait = (mode and mode.HideSenseTime) or 40
	local pick, spot = nil, nil
	for _, p in Game.Survivors.alivePlayers() do
		local s = if p:GetAttribute("Hidden") then Game.Survivors.lockerOf(p) else nil
		if s and offGround(s.Exit.Position) > 0 then
			s = nil -- (out on the island: not its to listen at)
		end
		if s then
			hiddenSince[p] = hiddenSince[p] or t
			if t - hiddenSince[p] > wait and not pick then
				pick, spot = p, s
			end
		else
			hiddenSince[p] = nil
		end
	end
	if not act or not pick or not spot or t - lastSense < 20 then
		return false
	end
	lastSense = t
	hiddenSince[pick] = t -- (and again, if they're still in there next time)
	local exit = spot.Exit.Position
	closeIn(exit, 90)
	a.investigate(exit)
	say("Whisper", 0.8)
	return true
end

local function blinkCooldown(): number
	local dark = 1 - Wards.litFraction()
	return 30 - 14 * dark + math.random() * 8
end

local function tryBlink(t: number)
	local model, _, root, head = api.parts()
	if not model or not root or not head then
		return
	end
	-- Something is looking right at it: it holds still.
	if
		seenBy(head.Position, 55, 170, { model })
		or seenBy(root.Position + Vector3.new(0, 1.5, 0), 55, 170, { model })
	then
		nextBlink = t + 4
		return
	end
	local alive = Game.Survivors.alivePlayers()
	local candidates = {}
	for _, p in alive do
		local r = Game.Survivors.root(p)
		if r and not p:GetAttribute("Hidden") and not Wards.protects(r.Position) and offGround(r.Position) == 0 then
			if (r.Position - root.Position).Magnitude > 55 then
				table.insert(candidates, p)
			end
		end
	end
	if #candidates == 0 then
		nextBlink = t + 5
		return
	end
	if blinkNear(candidates[math.random(1, #candidates)]) then
		nextBlink = t + blinkCooldown()
	else
		nextBlink = t + 6
	end
end

-- Custom states ----------------------------------------------------------------------------------

local function startRepelled(w: any, victim: Player?, t: number)
	custom.ward = w
	custom.since = t
	custom.victim = victim or api.target()
	custom.orbit = math.random() * math.pi * 2
	api.setState("Repelled")
	say("Repelled", 0.45)
	local cb = Demon.onRepelled
	if cb and custom.victim then
		task.spawn(cb, custom.victim, w)
	end
end

local function startSnuff(w: any, t: number)
	custom.ward = w
	custom.until_ = t + 1.7
	custom.snuffed = false
	api.setState("Snuff")
	local _, _, _, head = api.parts()
	Net.Event:FireAllClients("Night3", "Snuffing", w.anchor, head)
end

local function resumeAfter(w: any?)
	local victim = custom.victim
	if victim and Game.Survivors.isAlive(victim) and not victim:GetAttribute("Hidden") and api.canSee(victim) then
		api.startChase(victim)
	elseif w then
		api.investigate(w.pos)
	else
		api.startPatrol()
	end
end

-- Profile hooks ------------------------------------------------------------------------------------

local calm = false

local function tick(a: any, t: number): boolean
	api = a
	local model, humanoid, root = a.parts()
	if not model or not humanoid or not root then
		return false
	end
	if calm then
		stop(humanoid, root)
		return true
	end
	local st = a.state()
	if st ~= lastStateSeen then
		lastStateSeen = st
	end

	if st == "Rising" then
		stop(humanoid, root)
		if t > custom.until_ then
			local spot = farthestNode(nodes.Basement)
			if spot then
				teleport(model, groundOf(spot))
			end
			nextBlink = t + 25
			nextWhisper = t + 20
			a.startPatrol()
		end
		return true
	elseif st == "Stare" then
		stop(humanoid, root)
		local v = custom.victim
		local vr = v and Game.Survivors.root(v)
		if vr then
			face(root, vr.Position)
		end
		if reach(root) then
			return true
		end
		if t > custom.until_ then
			if v and vr and Game.Survivors.isAlive(v) and not v:GetAttribute("Hidden") and a.canSee(v) then
				a.startChase(v)
			elseif vr then
				-- It lost you while it stared. It comes to where you were.
				a.investigate(vr.Position)
			else
				a.startPatrol()
			end
		end
		return true
	elseif st == "Snuff" then
		stop(humanoid, root)
		local w = custom.ward
		if w then
			face(root, w.pos)
		end
		if reach(root) then
			return true
		end
		if not custom.snuffed and t > custom.until_ - 0.6 then
			custom.snuffed = true
			if w and w.lit then
				Wards.extinguish(w, "Unlit")
			end
		end
		if t > custom.until_ then
			resumeAfter(w)
		end
		return true
	elseif st == "Repelled" then
		local w = custom.ward
		if not w or not w.lit then
			resumeAfter(w)
			return true
		end
		if reach(root) then
			return true
		end
		-- Someone stepped out where it can see them: go.
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if r and not p:GetAttribute("Hidden") and not Wards.protects(r.Position) and a.canSee(p) then
				if (r.Position - root.Position).Magnitude < 30 then
					a.startChase(p)
					return true
				end
			end
		end
		local anyone = false
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if r and Wards.flatDist(r.Position, w.pos) < w.radius + 0.5 and math.abs(r.Position.Y - w.pos.Y) < 10 then
				anyone = true
			end
		end
		local held = t - custom.since
		if w.permanent then
			stop(humanoid, root)
			local v = custom.victim
			local vr = v and Game.Survivors.root(v)
			face(root, if vr then vr.Position else w.pos)
			if anyone and held > 6.5 then
				startSnuff(w, t)
			elseif not anyone and held > 2.5 then
				if math.random() < 0.5 then
					startSnuff(w, t)
				else
					a.startPatrol()
				end
			end
		else
			-- Salt: it can't snuff it. It circles, slowly, until the salt scatters.
			custom.orbit += 0.045
			local edge = w.pos
				+ Vector3.new(math.cos(custom.orbit), 0, math.sin(custom.orbit)) * (w.radius + 2.6)
				+ Vector3.new(0, 2, 0)
			humanoid.WalkSpeed = 5
			humanoid:MoveTo(edge)
			if held > 14 or not anyone then
				a.startPatrol()
			end
		end
		return true
	end

	-- Ward barrier: at the edge of a lit circle?
	local w = Wards.at(root.Position - Vector3.new(0, ROOT_UP, 0), 2.6)
	if w and st ~= "Kill" then
		local inside: Player? = nil
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if r and Wards.flatDist(r.Position, w.pos) < w.radius + 0.3 and math.abs(r.Position.Y - w.pos.Y) < 10 then
				if inside == nil or p == a.target() then
					inside = p
				end
			end
		end
		if inside then
			startRepelled(w, inside, t)
			stop(humanoid, root)
			return true
		end
		-- Nobody in it: it's only in the way. Now and then it breathes one out on its way past,
		-- and it always does if it keeps pressing against the same circle.
		if near.ward ~= w then
			near.ward = w
			near.since = t
			if w.permanent and t - near.lastSnuff > 40 and math.random() < 0.22 then
				near.lastSnuff = t
				startSnuff(w, t)
				return true
			end
		elseif w.permanent and t - near.since > 3.5 then
			near.lastSnuff = t
			startSnuff(w, t)
			return true
		end
	else
		near.ward = nil
	end
	-- Anyone it could grab who is standing in the light: hold off.
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r and (r.Position - root.Position).Magnitude < Config.Monster.KillDistance + 2 then
			local pw = Wards.at(r.Position, -0.2)
			if pw then
				startRepelled(pw, p, t)
				stop(humanoid, root)
				return true
			end
		end
	end

	-- First sight: once it has nearly made you out (the shared awareness meter: distance,
	-- your light, crouching, moving), it stops and stares before it comes. The shared AI does
	-- the rest (fills the meter, gives chase when it's full).
	if st == "Patrol" or st == "Investigate" or st == "Search" then
		local seen, seenD = nil, math.huge
		local anySeen = false
		for _, p in Game.Survivors.alivePlayers() do
			if a.canSee(p) then
				anySeen = true
				if a.awareness(p) >= 0.8 then
					local r = Game.Survivors.root(p)
					local d = if r then (r.Position - root.Position).Magnitude else math.huge
					if d < seenD then
						seen, seenD = p, d
					end
				end
			end
		end
		if seen and t - lastStare > 14 and seenD > 14 then
			lastStare = t
			custom.victim = seen
			custom.until_ = t + 1.25
			a.setState("Stare")
			stop(humanoid, root)
			say("Spotted", 0.6)
			return true
		elseif not anySeen and t > nextBlink then
			tryBlink(t)
		end
	end

	-- Someone's been hiding a long while: it comes to listen at the door.
	if senseHiders(a, t, st == "Patrol" or st == "Search" or st == "Investigate") then
		return false
	end

	-- It whispers, rarely, when someone is near enough to hear.
	if t > nextWhisper and (st == "Patrol" or st == "Search" or st == "Investigate") then
		nextWhisper = t + 22 + math.random() * 26
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if r and (r.Position - root.Position).Magnitude < 75 then
				say("Whisper")
				break
			end
		end
	end
	return false
end

local CUSTOM = { Rising = true, Stare = true, Snuff = true, Repelled = true }

local function onHear(_pos: Vector3, _radius: number, kind: string): boolean
	-- The Choir calling to each other (Cultists): it comes for their shrieks, not this.
	if kind == "Choir" or kind == "ChoirStep" then
		return true
	end
	if not api or calm then
		return calm
	end
	if CUSTOM[api.state()] then
		return true
	end
	-- Its own snuffing isn't something to investigate.
	return kind == "Snuff"
end

-- Darkness feeds it.
local function applyDarkness()
	if not mode then
		return
	end
	local dark = 1 - Wards.litFraction()
	mode.MonsterPatrolSpeed = base.patrol + dark * (mode.DarkPatrolBonus or 3)
	mode.MonsterChaseSpeed = base.chase + dark * (mode.DarkChaseBonus or 3.5)
end

-- Public -------------------------------------------------------------------------------------------

function Demon.profile(spawn: Vector3)
	current = {
		id = "Night3",
		build = TeacherRig.build,
		spawn = spawn + Vector3.new(0, 4, 0),
		patrol = patrol,
		outsidePatrol = outside,
		-- Mid-chase it keeps after you by ear once you're out of sight: a run carries, a walk a
		-- little; crouching, standing still or an unseen hide loses it (shared Monster).
		chaseByEar = true,
		grabEscape = true,
		-- After a run-in he gives the ones involved a breather, then the pressure builds again
		-- (Monster pacing, Config.Monster.Pacing), as on Night 1.
		pacing = true,
		watchStates = { Stare = true }, -- (its stare counts as seeing you duck into a hide)
		lines = LINES,
		agent = {
			AgentRadius = 1.4,
			AgentHeight = 7.5,
			AgentCanJump = false,
			AgentCanClimb = false,
			WaypointSpacing = 5,
			Costs = { N3Ward = 25, Water = math.huge },
		},
		attributes = TeacherRig.attributes({
			CaughtTitle = "YOU WERE CLAIMED",
			CaughtText = "The offering is complete. The candles go out.",
		}),
		namelessKillText = "was dragged back to the altar",
		tick = tick,
		onHear = onHear,
		onSpawn = function(model: Model)
			rayParams.FilterDescendantsInstances = { model }
			TeacherRig.animate(model)
		end,
		territory = onGround,
	}
	return current
end

-- Keep it to the temple and its forecourt (true) or let it out onto the whole island (false).
function Demon.setGround(on: boolean)
	onGround = if on then Demon.GROUND else nil
	if current then
		current.territory = onGround
	end
end

-- Its ground right now (nil: everywhere).
function Demon.ground(): { [string]: number }?
	return onGround
end

-- How far outside its ground `p` is (0 inside, or while it has none).
function Demon.offGround(p: Vector3): number
	return offGround(p)
end

-- Round start: it waits in the pit.
function Demon.reset(difficulty)
	mode = difficulty
	if difficulty.N3BasePatrol == nil then
		difficulty.N3BasePatrol = difficulty.MonsterPatrolSpeed
		difficulty.N3BaseChase = difficulty.MonsterChaseSpeed
	end
	base.patrol = difficulty.N3BasePatrol
	base.chase = difficulty.N3BaseChase
	applyDarkness()
	lastStare = 0
	nextBlink = math.huge
	nextWhisper = math.huge
	near.ward = nil
	near.since = 0
	near.lastSnuff = 0
	lastSay = 0
	custom.ward = nil
	custom.victim = nil
	table.clear(hiddenSince)
	nextSense = 0
	lastSense = -math.huge
	Demon.setGround(false)
	Demon.setZones({ "Basement" })
end

function Demon.stop()
	if mode then
		mode.MonsterPatrolSpeed = base.patrol
		mode.MonsterChaseSpeed = base.chase
	end
	nextBlink = math.huge
	Demon.setGround(false)
end

-- It wakes: unfolds in the pit, then steps into the dark.
function Demon.awaken()
	local m = Game.Monster
	if m.state() ~= "Inactive" then
		return
	end
	api = m
	local model = m.model()
	if not model then
		return
	end
	custom.until_ = os.clock() + 5.5
	m.setState("Rising")
	Net.Event:FireAllClients("Night3", "Rise", model)
	task.delay(1.2, function()
		if m.state() == "Rising" then
			m.say("Whisper")
		end
	end)
end

-- Something loud (a job finished, a lock forced, the motor): it comes to look, stepping through
-- the dark first if it's far off. Not mid-chase or mid-hunt, not while it's busy at a circle.
function Demon.drawTo(pos: Vector3): boolean
	local m = Game.Monster
	if m.profile() == nil or m.profile().id ~= "Night3" then
		return false
	end
	api = m
	local st = m.state()
	if calm or st == "Inactive" or st == "Rising" or st == "Kill" or st == "Chase" or st == "Hunt" or CUSTOM[st] then
		return false
	end
	-- (Beyond its ground: not its to answer. The shared AI still hears what's close to the edge.)
	if onGround and offGround(pos) > (onGround.margin or 10) then
		return false
	end
	closeIn(pos, 110)
	m.investigate(pos)
	say("Called", 0.5)
	return true
end

-- Debug: how long each hidden player has been in (seconds).
function Demon.hiders(): { string }
	local out = {}
	local t = os.clock()
	for p, since in hiddenSince do
		table.insert(out, string.format("%s %.0fs", p.Name, t - since))
	end
	return out
end

function Demon.blinkNear(player: Player): boolean
	api = Game.Monster
	return blinkNear(player, true)
end

-- Studio testing: park it far away and keep it still (or let it go again).
function Demon.setCalm(on: boolean)
	calm = on
	local model = api and api.parts()
	if on and model then
		teleport(model, groundOf(nodes.Island[#nodes.Island] or nodes.Basement[1]))
	end
end

function Demon.zones(): { string }
	return zones
end

-- Called (spawned) when it first stops at a lit circle's edge with someone in it: (victim, ward).
Demon.onRepelled = nil :: ((Player, any) -> ())?

function Demon.init(game_)
	Game = game_
	Wards.onChanged(applyDarkness)
	-- Hard barrier: never let the body slide into a lit circle between AI ticks.
	RunService.Heartbeat:Connect(function()
		local m = Game.Monster
		if m.profile() == nil or m.profile().id ~= "Night3" then
			return
		end
		local model, humanoid, root = m.parts()
		if not model or not root or not humanoid then
			return
		end
		local st = m.state()
		if st == "Inactive" or st == "Rising" or st == "Kill" then
			return
		end
		local feet = root.Position - Vector3.new(0, ROOT_UP, 0)
		local w, d = Wards.at(feet, 1.6)
		if w then
			local dir = flat(feet - w.pos)
			dir = if dir.Magnitude > 0.05 then dir.Unit else flat(root.CFrame.LookVector).Unit
			local out = w.pos + dir * (w.radius + 1.7)
			local p = Vector3.new(out.X, root.Position.Y, out.Z)
			root.CFrame = CFrame.new(p) * (root.CFrame - root.Position)
			root.AssemblyLinearVelocity = Vector3.zero
			if d < w.radius then
				humanoid:MoveTo(p)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		if custom.victim == p then
			custom.victim = nil
		end
		hiddenSince[p] = nil
	end)
end

return Demon
