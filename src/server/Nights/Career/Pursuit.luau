-- ModuleScript → Server.Nights.Career.Pursuit
-- The ground units act on the police helicopter's light, for Career/Helicopter and Career/Cops
-- (their helper: not one of Career/init's parts). 2026-12-18, the owner: "even though i have the
-- police helicopter spotlight on me, i dont think cops are chasing me aggressively enough when
-- its the case, like i'd expect them to at least go in there cars to try and catch me, even if
-- it's off the road".
--
-- Before this, with the helicopter on station (Career/Helicopter's `know`, twice a second): every
-- officer after someone wanted walked to where they are, and a unit got back in its truck only if
-- it was a strong one with no officer within 220 studs of them, and then drove no further than
-- the road goes. Someone in a field was walked to.
-- Now, for whoever its light is on (N holds every number):
--   Back in the car    a unit at its scene whose every officer is more than N.FAR studs from
--                      them and nearer his car than them, none with his own eyes on them, gets
--                      back in its vehicle at a run
--                      (any unit: a cruiser's pair too) when the drive would get an officer to
--                      them N.SOONER seconds sooner than his legs would: always, then, for
--                      someone leaving faster than officers run. While they run for the doors the
--                      place it will drive to is kept at where the light is now, N.LEAD seconds
--                      on the way they're moving ("to cut them off").
--   Off the road       the drive is the road to the point of it that serves best, then a straight
--                      run over open ground toward them, ending N.SHORT studs short (`route`).
--                      The run is looked at before it is driven, every N.STEP studs: the ground
--                      must be there, not water, and rise or fall no more than N.RISE a step;
--                      and a box the car's width and height pushed along it must touch nothing
--                      solid (a house, a fence, a tree, a parked car). It ends at the last step
--                      that passed, so the car never drives into anything: where its way is shut
--                      it stops, and the crew gets out there and runs. A run shorter than
--                      N.MIN_RUN isn't driven: it pulls up on the road as it always did.
--                      Its limits: one straight line from the road (it does not steer round a
--                      house: the road's points near them are each tried and the best taken); it
--                      is planned once, as the car pulls out, and not again until it has stopped;
--                      the car is level on a slope (Cops' drive has no pitch).
--   Back on the road   a car that left the road goes back down its own run in reverse before it
--                      drives anywhere by road (Cops' fleet.back), or straight on to them again
--                      if that line is clear.
--   More of them       one more call's worth of vehicles (Career/Squads: a pair) to where the
--                      light is, once a spell of the light (a spell ends when it has had nobody
--                      for N.SPELL seconds), N.EXTRA_AFTER seconds into it. Career/CopTiers'
--                      own limits still hold: no more heavy trucks out than its cap, and no
--                      third tier 5 unit in a response.
-- Nothing here lets an officer fire: that is still his own eyes (Cops' sees).
-- SPOTLIGHT_PURSUIT = false: none of it. The helicopter's word to the ground is as it was.
--
--   Pursuit.ON                         the switch
--   Pursuit.N                          the numbers
--   Pursuit.bind(kit)                  Cops' helpers and tables (Career/Helicopter's bind)
--   Pursuit.taken(u) -> boolean        this file has that unit running for its car, or driving
--   Pursuit.know(lit, litAt, t, key)   the helicopter's word (its `know`), after its own
--   Pursuit.route(u, pivot, to) -> { road: Vector3?, run: { Vector3 }, direct: boolean }?
--                                      the run off the road for a car at `pivot` (Cops' redeploy)
--   Pursuit.clear()                    a heist's start / end
--   Pursuit.debug(d)                   night career pursuit [on | off | route | time | state]

local Pursuit = {}

-- 2026-12-18: the ground units act on the helicopter's light (the header). false: exactly as
-- before it.
local SPOTLIGHT_PURSUIT = true

local N = {
	FAR = 60, -- studs: every officer of a unit further than this from the one in the light, and it mounts
	SOONER = 1, -- seconds sooner than on foot the drive must get an officer to them
	DOORS = 1.5, -- seconds reckoned for getting in and out
	WINDING = 1.3, -- × the straight line to where it leaves the road: what the road itself is reckoned at
	LOOK = 2, -- seconds between a unit's looks for a drive worth making
	LEAD = 1.5, -- seconds on the way they're moving that the drive aims for
	AGAIN = 6, -- seconds after a unit pulls up before it may mount again
	SPEED = 60, -- studs/s on a chase, road and open ground (Cops' DRIVE_SPEED is 40; an elite officer runs 25)
	ACCEL = 30,
	BACK_SPEED = 20, -- ...backing down its own run to the road
	BACK_ACCEL = 10,
	SHORT = 14, -- studs short of them the run ends (a car's length)
	SPREAD = 11, -- studs to one side or the other of them each unit aims (by its number: no two on one line)
	STEP = 4, -- studs between the looks along a run
	RISE = 1.7, -- studs the ground may rise or fall in a step
	WIDE = 8.5, -- the box pushed along the run: a truck's width...
	TALL = 4.5, -- ...and height...
	LIFT = 3.6, -- ...its middle this far over the ground (its underside 1.35 up: kerbs and tufts pass)
	NOSE = 9, -- studs ahead of the car's middle that must be clear too (its bonnet)
	MIN_RUN = 16, -- studs: a shorter run isn't worth leaving the road for
	REACH = 280, -- studs from them a point of the road is tried from
	TRIES = 6, -- points of the road tried, nearest first
	EXTRA_AFTER = 4, -- seconds into a spell of the light before the extra pair is called
	SPELL = 20, -- seconds the light has nobody before the next sighting is a new spell
	WITHIN = 30, -- studs: "an officer got to them" for the stopwatch (`pursuit time`)
}
Pursuit.N = N
Pursuit.ON = SPOTLIGHT_PURSUIT

local K: any = nil
local spells: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any -- [the craft] = { since, last, sent }
-- (The debug word's: what it did tonight, the last run it planned, and the stopwatch.)
local stats = { mounts = 0, called = 0, runs = 0, noRun = 0, extras = 0, extraRefused = 0 }
local lastRun = "none planned yet"
local watch: { [Player]: { t0: number?, got: number?, far: number } } = setmetatable({}, { __mode = "k" }) :: any

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false
rayParams.RespectCanCollide = true

-- (What the looks along a run pass: people, and the car itself.)
local function passing(car: Instance?)
	local list = table.clone(K.bodies())
	if car then
		table.insert(list, car)
	end
	rayParams.FilterDescendantsInstances = list
end

-- The ground under `at` (from well over it: a roof or a tree's crown is what it finds first, and
-- that reads as a step too high). nil: none, or water.
local function groundAt(at: Vector3): Vector3?
	local hit = workspace:Raycast(Vector3.new(at.X, at.Y + 40, at.Z), Vector3.new(0, -120, 0), rayParams)
	if not hit or hit.Material == Enum.Material.Water then
		return nil
	end
	return hit.Position
end

-- A straight run from `from` toward `to`: its points on the ground, N.STEP apart, as far as the
-- way is open (the header's looks), and whether it got the whole way. `passing` first.
local function clearRun(from: Vector3, to: Vector3): ({ Vector3 }, boolean)
	local pts: { Vector3 } = {}
	local start = groundAt(from)
	local off = flat(to - from)
	if not start or off.Magnitude < N.STEP then
		return pts, false
	end
	table.insert(pts, start)
	local dir = off.Unit
	local n = math.floor(off.Magnitude / N.STEP)
	local up = Vector3.new(0, N.LIFT, 0)
	for i = 1, n do
		local a = pts[#pts]
		local g = groundAt(from + dir * (i * N.STEP) + Vector3.new(0, a.Y - from.Y, 0))
		if not g or math.abs(g.Y - a.Y) > N.RISE then
			return pts, false
		end
		local step = g - a
		local hit = workspace:Blockcast(
			CFrame.lookAt(a + up, g + up),
			Vector3.new(N.WIDE, N.TALL, 0.5),
			step.Unit * (step.Magnitude + N.NOSE),
			rayParams
		)
		if hit then
			return pts, false
		end
		table.insert(pts, g)
	end
	return pts, true
end

local function lengthOf(pts: { Vector3 }): number
	local n = 0
	for i = 2, #pts do
		n += (pts[i] - pts[i - 1]).Magnitude
	end
	return n
end

-- The points of the road worth leaving it at for `to`: its nearest point, then its nodes, nearest
-- first, within N.REACH.
local function roadPoints(to: Vector3): { Vector3 }
	local list: { Vector3 } = {}
	local q = K.roadPoint(to)
	if q then
		table.insert(list, q)
	end
	local road = K.road()
	local nodes = (road and road.nodes) or {}
	local near: { { p: Vector3, d: number } } = {}
	for _, p in nodes do
		local d = flat(p - to).Magnitude
		if d <= N.REACH and (not q or flat(p - q).Magnitude > 12) then
			table.insert(near, { p = p, d = d })
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for i = 1, math.min(#near, N.TRIES - 1) do
		table.insert(list, near[i].p)
	end
	return list
end

-- Is `p` on the road (within its half-width of the middle line)?
local function onRoad(p: Vector3): boolean
	local q = K.roadPoint(p)
	return q ~= nil and flat(q - p).Magnitude <= K.ROAD + 5
end

-- The run off the road for unit `u`'s car, at `pivot`, to get at someone at `to` (the header).
-- `road`: where it leaves the road (nil with `direct`: it is off the road already and the line
-- from where it stands is open); `run`: the points it drives, from there. nil: no run worth
-- driving, the road's as near as it gets.
function Pursuit.route(u: any, pivot: CFrame, to: Vector3): { road: Vector3?, run: { Vector3 }, direct: boolean }?
	if not K then
		return nil
	end
	passing(u and u.car)
	local here = pivot.Position
	local best: any, bestCost = nil, math.huge
	local function try(from: Vector3, direct: boolean)
		local off = flat(to - from)
		local far = off.Magnitude
		if far < N.SHORT + N.MIN_RUN then
			return
		end
		local pts = clearRun(from, from + off.Unit * (far - N.SHORT))
		local run = lengthOf(pts)
		if #pts < 2 or run < N.MIN_RUN then
			return
		end
		local left = flat(to - pts[#pts]).Magnitude
		-- (What's left to walk, and a little for the drive itself: the same end from a nearer
		-- point of the road wins.)
		local cost = left + run * 0.1 + (if direct then 0 else flat(from - here).Magnitude * 0.05)
		if cost < bestCost then
			best, bestCost = { road = if direct then nil else from, run = pts, direct = direct, left = left }, cost
		end
	end
	if not onRoad(here) then
		try(here, true)
		if best and best.left > N.SHORT + N.STEP * 2 then
			best, bestCost = nil, math.huge -- (the line from here is shut: back to the road, and from there)
		end
	end
	if not best then
		for _, q in roadPoints(to) do
			try(q, false)
		end
	end
	-- (No nearer than the road gets it: not worth leaving it.)
	local q = K.roadPoint(to)
	if best and q and best.left > flat(to - q).Magnitude - 8 then
		best = nil
	end
	if best then
		stats.runs += 1
		lastRun = string.format(
			"%s%.0f studs over open ground, ending %.0f studs from them",
			if best.direct then "straight on, " else "",
			lengthOf(best.run),
			best.left
		)
	else
		stats.noRun += 1
		lastRun = "no open run found: the road"
	end
	return best
end

function Pursuit.taken(u: any): boolean
	return Pursuit.ON and u.chase == true
end

-- The stopwatch (`pursuit time`), whatever the switch says: from the light finding `lit` to an
-- officer within N.WITHIN studs of them.
local function clock(lit: Player, litAt: Vector3, t: number)
	local w = watch[lit]
	if not w or w.got then
		return
	end
	local t0 = w.t0 or t -- (the light's first word of them since it was set)
	w.t0 = t0
	local near = math.huge
	for _, o in K.officers do
		if K.canTask(o) then
			near = math.min(near, flat(o.root.Position - litAt).Magnitude)
		end
	end
	w.far = math.min(w.far, near)
	if near <= N.WITHIN then
		w.got = t - t0
	end
end

-- The helicopter's word to the ground, after its own (Career/Helicopter's `know`): `lit` is whoever
-- its light is on, at `litAt`; `key` the craft, for the spell.
function Pursuit.know(lit: Player?, litAt: Vector3?, t: number, key: any)
	if not K or not lit or not litAt then
		return
	end
	clock(lit, litAt, t)
	if not Pursuit.ON then
		return
	end
	local r = K.rootOf(lit)
	local vel = if r then flat(r.AssemblyLinearVelocity) else Vector3.zero
	local ahead = litAt + (if vel.Magnitude > 6 then vel * N.LEAD else Vector3.zero)
	for _, u in K.units do
		local car = u.car
		if u.state ~= "Scene" or u.station or u.block or not car or not car.Parent then
			continue
		end
		local near, seeing, n, strays = math.huge, false, 0, 0
		local carAt = car:GetPivot().Position
		-- (Its own line: a little to one side of them, by its number.)
		local line = flat(litAt - carAt)
		local aim = ahead
		if line.Magnitude > 1 then
			aim += Vector3.new(-line.Z, 0, line.X).Unit * ((u.id % 3 - 1) * N.SPREAD)
		end
		local pace, doors = 12, 0
		for _, o in u.officers do
			if K.canTask(o) then
				n += 1
				near = math.min(near, flat(o.root.Position - litAt).Magnitude)
				pace = math.max(pace, o.spec.hunt or 12)
				doors = math.max(doors, flat(o.root.Position - carAt).Magnitude)
				if o.state == "Pursue" and t - o.lastSeenAt < 1.5 then
					seeing = true
				end
				-- (One who is nearer them than his car runs on: his unit stays on foot.)
				local mine = flat(o.root.Position - litAt).Magnitude
				if flat(o.root.Position - carAt).Magnitude > mine then
					strays += 1
				end
			end
		end
		if u.chase then
			-- (Running for the doors. Someone has eyes on them, or they've come this way: out again.)
			if seeing or near < N.FAR * 0.7 then
				u.chase, u.redeployTo = nil, nil
				for _, o in u.officers do
					if K.canTask(o) and o.state == "Return" then
						o.target = lit
						o.lastSeenPos = litAt
						K.setState(o, "Hunt")
					end
				end
				stats.called += 1
			else
				u.redeployTo = aim
			end
			continue
		end
		if n == 0 or seeing or near <= N.FAR or strays > 0 or t < u.arrivedAt + N.AGAIN or t < (u.chaseLook or 0) then
			continue
		end
		u.chaseLook = t + N.LOOK
		-- (Worth the drive: it gets an officer to them N.SOONER seconds sooner than his legs would.
		-- On foot: how far the nearest is, at their pace less the pace the one in the light is
		-- leaving at. By car: to the doors, the road to where it leaves it, the run, and the walk
		-- that's left.)
		local plan = Pursuit.route(u, car:GetPivot(), aim)
		stats.runs -= if plan then 1 else 0 -- (a look, not a drive: Cops' redeploy plans the one it drives)
		stats.noRun -= if plan then 0 else 1
		local q = K.roadPoint(aim)
		if not plan and not q then
			continue
		end
		local leaves = if plan and plan.road then plan.road elseif plan then carAt else q :: Vector3
		local drive = flat(leaves - carAt).Magnitude * N.WINDING + (if plan then lengthOf(plan.run) else 0)
		local left = if plan then plan.left else flat(aim - leaves).Magnitude
		local away = if vel.Magnitude > 1 then math.max(0, vel:Dot(flat(litAt - carAt).Unit)) else 0
		local afoot = near / math.max(pace - away, 0.5)
		local byCar = doors / pace + N.DOORS + drive / N.SPEED + left / pace
		if byCar > afoot - N.SOONER then
			continue
		end
		u.chase = true
		u.redeployTo = aim
		u.redeploys = 0
		u.hunting = lit
		stats.mounts += 1
		for _, o in u.officers do
			if K.canTask(o) and o.state ~= "Return" then
				K.setState(o, "Return")
			end
		end
	end
	-- One more call's worth of vehicles, once a spell of the light.
	local s = spells[key]
	if not s or t - s.last > N.SPELL then
		s = { since = t, last = t, sent = false }
		spells[key] = s
	end
	s.last = t
	if not s.sent and t - s.since >= N.EXTRA_AFTER then
		s.sent = true
		local ok, sent = pcall(K.dispatch, litAt, "spotlight", lit)
		if ok and sent then
			stats.extras += 1
		else
			stats.extraRefused += 1
		end
	end
end

function Pursuit.bind(kit: any)
	K = kit
end

function Pursuit.clear()
	table.clear(spells)
	table.clear(watch)
	for k in stats do
		(stats :: any)[k] = 0
	end
	lastRun = "none planned yet"
end

-- Studio: `night career pursuit` (the switch, what it has done tonight, each unit) ·
-- `pursuit off` / `on` (the switch, for this session) · `pursuit route` (the run a car on the
-- road nearest you would take to you now, drawn nowhere: its length and where it ends) ·
-- `pursuit time` (sets the stopwatch on you: seconds from the helicopter's next word of you in
-- its light to the first officer within N.WITHIN studs; `pursuit` reads it).
function Pursuit.debug(d: { [string]: any })
	d.pursuit = function(player: Player, arg: any): string
		if not K then
			return "not bound"
		end
		local a = string.lower(tostring(arg or ""))
		local said = ""
		if a == "on" or a == "off" then
			Pursuit.ON = a == "on"
		elseif a == "time" then
			watch[player] = { t0 = nil, got = nil, far = math.huge }
			said = "stopwatch set: it starts as the light next finds you · "
		elseif a == "route" then
			local r = K.rootOf(player)
			local q = r and K.roadPoint(r.Position)
			if r and q then
				local plan = Pursuit.route(nil, CFrame.new(q), r.Position)
				said = string.format(
					"from the road %.0f studs off you: %s · ",
					flat(q - r.Position).Magnitude,
					if plan then lastRun else "no run"
				)
			end
		end
		local lines = {}
		for _, u in K.units do
			if u.station or u.block or (u.state ~= "Scene" and u.state ~= "Drive") then
				continue
			end
			local r = K.rootOf(player)
			local car = u.car
			table.insert(
				lines,
				string.format(
					"#%d %s%s%s%s",
					u.id,
					u.state,
					if u.chase then " (chasing)" else "",
					if u.offRun then string.format(" off the road, a run of %d points", #u.offRun) else "",
					if car
							and car.Parent
							and r
						then string.format(
							", its car %.0f studs off you",
							flat(car:GetPivot().Position - r.Position).Magnitude
						)
						else ""
				)
			)
		end
		local w = watch[player]
		return string.format(
			"%sSPOTLIGHT_PURSUIT %s · mounts %d (called off %d) · runs driven %d, no open run %d · extra pairs sent %d (refused %d) · last run: %s · %s%s",
			said,
			if Pursuit.ON then "on" else "OFF",
			stats.mounts,
			stats.called,
			stats.runs,
			stats.noRun,
			stats.extras,
			stats.extraRefused,
			lastRun,
			if #lines > 0 then table.concat(lines, " | ") else "no unit out",
			if w
				then string.format(
					" · stopwatch: %s (nearest so far %.0f studs)",
					if w.got
						then string.format("an officer within %d studs after %.1f s", N.WITHIN, w.got)
						elseif w.t0 then string.format("running, %.1f s", K.now() - w.t0)
						else "set, the light hasn't found you",
					w.far
				)
				else ""
		)
	end
end

return Pursuit
