-- ModuleScript → Server.Nights.Career.Intercept
-- A police car on the road stops for someone who killed an officer a moment ago, for Career/Cops
-- (its helper, as Police and CopTiers are: not one of Career/init's parts). 2026-12-15, the owner:
-- "it'd make sense if you killed a cop, and they see you while they're driving their car and its
-- recent, then they can stop there car and get out to intercept you".
--
-- Before this a police car under way had no eyes: its crew are bodies only from the moment it
-- pulls up (Cops' arrive) till they're back in it, so it drove its whole road to where it was
-- sent (a call's house, the spot the wanted were last seen at as it pulled out, or home) past
-- anyone at all, the one who'd just killed an officer too.
-- Now, each tick of a car that's driving (Cops' unitTick: on its way to a call or to fresher
-- news, "Drive", or on its way home, "Leave"):
--   Who     a survivor Cops credited with an officer's death in the last RECENT seconds (its own
--           record: `died`'s "killed an officer" and the crew that went up with their car,
--           blowUp), still wanted, on their feet and not hidden. The killer only: a crewmate stood
--           beside them stops no car (once the crew is out he's theirs by Cops' rules, as at any
--           scene). A life lost wipes it with the rest of the slate (Cops' forget).
--   Seen    from the car (EYE studs over its middle): within SIGHT studs, flat, × what Cops' own
--           sightRange makes of them (1.25 with their light on, 0.65 out in a dark yard, 0.45
--           crouched: 80 under a lamp, 52 in the dark, 23 crouched in the dark), ahead of it or
--           level with it (FOV), nothing solid between (Cops' lineClear: glass and the cars people
--           sit in are no cover, a wall, a fence or a parked car is). Not someone going by faster
--           than OUTRUN (in a car, on the scooter, flying, on the nitrogen): nobody to get out
--           for, and the car drives on as it did.
--   Stop    its leg ends where it can best get out at them: STAND_OFF studs short of the point of
--           its own way that's nearest them, and no sooner than it can stop from the speed it has,
--           braking at BRAKE (twice a police car's usual: about 29 studs and 1.4 s from full
--           speed, not 57 and 2.9). Past them if that's on top of them (CLEAR studs between its
--           body and where they stand) or, which no road is, inside a house. Always a point of
--           the way it was driving: on the road, in its lane. What was left of its way is dropped.
--           One on its way home puts its lights and siren on again.
--   Out     that's Cops' own arrival, at that spot instead: the crew gets out and heads for where
--           they were seen (a hunt for them: Cops' u.target / u.hunting, as a strong unit's at
--           the spot it was sent to; where they were seen last while it braked, if it still saw
--           them). What they do from there is theirs as ever, by tier: nothing here touches it.
-- Not a car that isn't really moving (under MOVING: held behind another, pulling out, parking),
-- one backing up, one in the station's lot or still within its mouth (Cops' fleet.taken: the lot's
-- one car at a time), one that was called off (slate.standDown), or one sent home by the clock
-- (SCENE_MAX: the scene's limit stays a limit). Not for someone who's down.
-- No words, no cue of its own: the car brakes, its doors go, they come.
-- POLICE_INTERCEPT = false: Cops asks nothing of this file and every car drives as it did.
--
-- 2026-12-15, COPS_ANSWER_ATTACKS (Career/CopAnswer; the owner: "if im shooting a cop car that's
-- being driven cops should instantly stop and come out"): a car that's hit stops the same way
-- (Intercept.struck, asked by a hit instead of a sighting). Whoever hit it needn't have killed
-- anyone or be in sight, and none of the exceptions above holds it (the lot, a car called off or
-- sent home by the clock, one that's barely moving): it stops as soon as it can brake, not short
-- of them, though still not on top of them or in a house; one that's backing up stops once it's
-- going forward again. That switch is CopAnswer's, and with it on Cops binds this file and ticks
-- `watch` whatever POLICE_INTERCEPT says (which then only keeps the sighting off).
--
--   Intercept.ON                       the switch, for Cops' hooks
--   Intercept.bind(kit)                Cops' own helpers and state (Cops.init), by name
--   Intercept.killed(player)           Cops credited them with an officer's death, now
--   Intercept.forget(player)           their slate's wiped (a life lost)
--   Intercept.off(unit)                that unit was called off: it goes home whoever it passes
--   Intercept.struck(unit, player)     its car was hit by them (Career/CopAnswer): it stops, they get out
--   Intercept.watch(unit, t) -> boolean   a driving unit's tick, before its drive. True: it was on
--                                      its way home and is on a call again ("Drive")
--   Intercept.clear()                  a heist's start / end
--   Intercept.debug(d)                 career intercept [on | off | kill [s] | forget | log]

local Players = game:GetService("Players")

local Police = require(script.Parent.Police)

local Intercept = {}

-- The switch ------------------------------------------------------------------------------------------

-- 2026-12-15: a police car stops for someone who killed an officer lately (the header). false:
-- exactly as before it.
local POLICE_INTERCEPT = true

-- Tunables ---------------------------------------------------------------------------------------------

local N = {
	RECENT = 75, -- seconds after an officer's death that whoever did it stops a car
	SIGHT = 80, -- studs (flat) the crew of a car sees them from, × Cops' sightRange over its SIGHT
	FOV = -0.2, -- dot with the way the car's going: ahead of it, level with it, a little behind its doors
	EYE = 4.5, -- studs over the car's pivot (the ground under its middle) they look from
	OUTRUN = 30, -- studs/s: someone going by faster than this is nobody to get out for (a sprint is 20)
	MOVING = 12, -- studs/s the car must be doing (full speed is 40): one that's held or pulling out isn't driving past
	BRAKE = 28, -- studs/s² it brakes at for them (Cops' DRIVE_ACCEL is 14)
	STAND_OFF = 18, -- studs short of the point of its way nearest them that it stops (its middle; it's 18 long)
	CLEAR = 4, -- studs between its body and where they stand, at the least, where it stops
	STEP = 2, -- studs between the spots tried...
	REACH = 30, -- ...and how far past the first that it looks for a clear one
	AHEAD = 160, -- studs of its way ahead that are looked along for the point nearest them
	LOG = 12, -- stops remembered (career intercept log)
	STRUCK = 8, -- seconds a hit on a car still stops it (one backing up, or about to set off with its crew back in)
	CRAWL = 2, -- studs/s under which a car that's hit just ends its leg where it is
}

Intercept.ON = POLICE_INTERCEPT

-- State ----------------------------------------------------------------------------------------------

local K: any = nil -- Cops' kit (bind)
local live = true -- (career intercept off: nobody's seen from a car, for a count with and without in one session)
local recent: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any -- os.clock() of their last officer killed
local calledOff: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- [unit] (slate.standDown)
-- [unit] = the stop it's braking to: who for, and its arrivedAt as it began (another by now: it's pulled up since)
local stopping: { [any]: { p: Player, arrived: number } } = setmetatable({}, { __mode = "k" }) :: any
-- [unit] = who hit its car, and os.clock() when (Intercept.struck: COPS_ANSWER_ATTACKS)
local struck: { [any]: { p: Player, t: number } } = setmetatable({}, { __mode = "k" }) :: any
local tally = { stops = 0, home = 0, hit = 0 } -- (home: of those, cars on their way home; hit: stopped by a hit)
local log: { any } = {}

-- Helpers ----------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- How fast a leg's car is going `tau` seconds into it (Cops' `along`, its slope).
local function speedAt(length: number, tau: number, v: number, a: number): number
	local ta = math.min(v / a, math.sqrt(length / a))
	local tc = math.max(0, length - a * ta * ta) / v
	if tau <= 0 then
		return 0
	elseif tau <= ta then
		return a * tau
	elseif tau <= ta + tc then
		return a * ta
	end
	return math.max(0, a * (ta - (tau - ta - tc)))
end

-- In the station's lot, or still within its mouth (Cops' fleet.taken: the lot's its own till then).
local function inLot(u: any): boolean
	if u.lot == "in" then
		return true
	elseif u.lot == "out" and u.root then
		local v = u.vehicle
		local bay, e = v and v.bay, v and K.exitOf(v)
		if bay and e then
			local at = u.root.CFrame.Position
			return flat(at - e.Position).Magnitude < K.fleet.LOT_NEAR
				or flat(at - bay.Position).Magnitude < flat(e.Position - bay.Position).Magnitude
		end
	end
	return false
end

-- Whether the crew of a car at `pose` sees `p`: where they stand and how far off (flat), or nil
-- and what's in the way of it (debug).
local function sees(pose: CFrame, p: Player): (Vector3?, number, string?)
	local r = K.rootOf(p)
	if not r or not p.Parent or not K.isAlive(p) or p:GetAttribute("Status") ~= "Alive" then
		return nil, 0, "not on their feet"
	elseif not K.wanted[p] then
		return nil, 0, "not wanted"
	elseif p:GetAttribute("Hidden") or p:GetAttribute("InCutscene") then
		return nil, 0, "hidden"
	elseif p:GetAttribute("CareerDowned") then
		return nil, 0, "down"
	end
	local at = r.Position
	local off = flat(at - pose.Position)
	local d = off.Magnitude
	local range = N.SIGHT * K.sightRange(p, at) / K.SIGHT
	if d > range then
		return nil, d, string.format("%.0f studs off, past the %.0f they'd be seen from", d, range)
	end
	local look = flat(pose.LookVector)
	if d > 0.5 and look.Magnitude > 0.01 and off.Unit:Dot(look.Unit) < N.FOV then
		return nil, d, "behind the car"
	end
	if flat(r.AssemblyLinearVelocity).Magnitude > N.OUTRUN then
		return nil, d, "going by too fast"
	end
	local head = p.Character and p.Character:FindFirstChild("Head")
	local aim = if head and head:IsA("BasePart") then head.Position else at
	if not K.lineClear(pose.Position + Vector3.new(0, N.EYE, 0), aim) then
		return nil, d, "something solid between"
	end
	return at, d, nil
end

-- Whether the car could stand `at` studs along its leg: not on top of `who` (CLEAR between its
-- body and them), not in a house.
local function clearAt(u: any, at: number, who: Vector3): boolean
	local size = K.fleet.size(u.car)
	local p, f = K.fleet.at(size, K.poseAt(u.route, u.cum, at, u.length, false))
	local rel = flat(who) - p
	local on, side = rel:Dot(f), rel:Dot(Vector3.new(-f.Z, 0, f.X))
	if math.abs(on) <= size.hl + N.CLEAR and math.abs(side) <= size.hw + N.CLEAR then
		return false
	end
	local y = Vector3.new(0, who.Y, 0)
	return K.houseAt(p + y) == nil and K.houseAt(p + f * size.hl + y) == nil and K.houseAt(p - f * size.hl + y) == nil
end

-- The car's leg ends for `p`, seen at `at`: `s` studs along it now, doing `v`, at server time `st`.
-- `hit`: they hit it (Intercept.struck): as soon as it can stop, wherever they are.
local function stop(u: any, p: Player, at: Vector3, far: number, s: number, v: number, st: number, hit: boolean?)
	local car: Model = u.car
	local pts: { Vector3 }, cum: { number }, length: number = u.route, u.cum, u.length
	local brake = math.max(N.BRAKE, u.accel)
	local roll = v * v / (2 * brake) -- (studs it takes to stop from here)
	-- The point of its way nearest them, and STAND_OFF short of it; no sooner than it can stop.
	local near, nearD = s, math.huge
	local d = s
	while d <= math.min(length, s + N.AHEAD) do
		local gap = flat(K.pointAt(pts, cum, d) - at).Magnitude
		if gap < nearD then
			near, nearD = d, gap
		end
		d += N.STEP
	end
	local first = math.min(length, if hit then s + roll else math.max(s + roll, near - N.STAND_OFF))
	local where = first
	d = first
	while d <= math.min(length, first + N.REACH) do
		if clearAt(u, d, at) then
			where = d
			break
		end
		d += N.STEP
	end
	-- (Hit while it's barely moving, held or just setting off: its leg ends where it stands, now.)
	local crawl = hit == true and v < N.CRAWL
	if crawl then
		where = math.clamp(s, math.min(0.6, length), length)
	end
	-- The leg from here: as fast as it's going now to `where` less its braking, then down to a stop
	-- there (Cops' `along` and the client's, with this speed and brake: its clock set so that it's
	-- `s` along and at speed now).
	local head = {}
	for i, q in pts do
		if cum[i] < where - 0.05 then
			table.insert(head, q)
		end
	end
	table.insert(head, K.pointAt(pts, cum, where))
	local c2 = { 0 }
	for i = 2, #head do
		c2[i] = c2[i - 1] + (head[i] - head[i - 1]).Magnitude
	end
	local was = u.state
	u.route, u.cum, u.length = head, c2, c2[#c2]
	if crawl then
		u.t0 = st - 60 -- (its clock far enough back that it's at the end of what's left: there now)
		car:SetAttribute("RouteT0", u.t0)
	else
		u.speed, u.accel = v, brake
		u.t0 = st - (v / brake + math.max(0, s - roll) / v)
		car:SetAttribute("RouteSpeed", v)
		car:SetAttribute("RouteAccel", brake)
		car:SetAttribute("RouteT0", u.t0)
	end
	K.fleet.publish(car, head)
	table.clear(u.legs) -- (the rest of its way: it isn't going there)
	u.park, u.cross = nil, nil
	u.held, u.tried, u.lot = nil, nil, nil
	if was == "Leave" then
		-- (On its way home, lights and siren off, Cops' leave: on a call again from here.)
		u.state = "Drive"
		car:SetAttribute("Lights", true)
		Police.siren(car, true)
		tally.home += 1
	end
	-- (Its crew's to hunt, from where it pulls up: Cops' arrive and spawnOfficer.)
	u.target, u.hunting, u.center = at, p, at
	if u.eta then
		u.eta = K.etaOf(u) -- (a call's car: the HUD's countdown is to where it stops now)
	end
	K.fleet.stamp = -1 -- (where it'll stand is another spot now)
	stopping[u] = { p = p, arrived = u.arrivedAt, hit = hit == true }
	tally.stops += 1
	if hit then
		tally.hit += 1
	end
	local t = K.now()
	table.insert(log, {
		t = t,
		u = u,
		arrived = u.arrivedAt,
		text = string.format(
			"#%d %s%s %s %s %.0f studs off, %s, doing %.0f: %.0f studs on to its stop (%.1f s), %.0f from where they stood",
			u.id,
			(u.vehicle and u.vehicle.kind) or "car",
			if was == "Leave" then " (going home)" else "",
			if hit then "was hit by" else "saw",
			p.Name,
			far,
			if hit then "no kill needed" else string.format("%.0f s after the kill", t - (recent[p] or t)),
			v,
			where - s,
			if v >= N.CRAWL then (where - s - roll) / v + v / brake else 0,
			flat(K.pointAt(pts, cum, where) - at).Magnitude
		),
	})
	while #log > N.LOG do
		table.remove(log, 1)
	end
end

-- Hooks -------------------------------------------------------------------------------------------------

function Intercept.bind(kit: any)
	K = kit
end

function Intercept.killed(p: Player?)
	if Intercept.ON and typeof(p) == "Instance" and p:IsA("Player") then
		recent[p] = os.clock()
	end
end

function Intercept.forget(p: Player)
	recent[p] = nil
end

function Intercept.off(u: any)
	if Intercept.ON then
		calledOff[u] = true
	end
end

function Intercept.struck(u: any, p: Player)
	if K then
		struck[u] = { p = p, t = os.clock() }
	end
end

function Intercept.watch(u: any, t: number): boolean
	if not K then
		return false
	end
	local hit = struck[u]
	local looking = Intercept.ON and live and next(recent) ~= nil
	if not hit and not looking then
		return false
	end
	local car, pts, cum = u.car, u.route, u.cum
	if not car or not u.root or not pts or not cum or #pts < 2 or u.reverse then
		return false
	end
	local st = K.serverNow()
	local tau = st - u.t0
	local s = K.along(u.length, tau, u.speed, u.accel)
	local pose = K.poseAt(pts, cum, s, u.length, false)
	local own = stopping[u]
	if own and own.arrived == u.arrivedAt and u.state == "Drive" then
		-- (Braking for them already: where they are now is where its crew will head, while it sees
		-- them; or, hit by them, wherever they are: its crew knows where that came from.)
		local at: Vector3? = nil
		if own.hit then
			local r = K.rootOf(own.p)
			at = if r and K.isAlive(own.p) then r.Position else nil
		else
			at = (sees(pose, own.p))
		end
		if at then
			u.target, u.center = at, at
		end
		return false
	end
	stopping[u] = nil
	local v = speedAt(u.length, tau, u.speed, u.accel)
	if hit then
		-- (COPS_ANSWER_ATTACKS: its car was hit. It stops, whoever they are and wherever it is.)
		struck[u] = nil
		local r = K.rootOf(hit.p)
		if os.clock() - hit.t <= N.STRUCK and r and hit.p.Parent and K.isAlive(hit.p) then
			local home = u.state == "Leave"
			stop(u, hit.p, r.Position, flat(r.Position - pose.Position).Magnitude, s, v, st, true)
			return home
		end
	end
	if not looking or (u.state == "Leave" and (calledOff[u] or t > u.arrivedAt + K.SCENE_MAX)) then
		return false
	end
	if v < N.MOVING or inLot(u) then
		return false
	end
	local who: Player?, at: Vector3?, far = nil, nil, math.huge
	for p, when in recent do
		if t - when > N.RECENT then
			recent[p] = nil
		else
			local seen, d = sees(pose, p)
			if seen and d < far then
				who, at, far = p, seen, d
			end
		end
	end
	if not who or not at then
		return false
	end
	local home = u.state == "Leave"
	stop(u, who, at, far, s, v, st)
	return home
end

function Intercept.clear()
	table.clear(recent)
	table.clear(calledOff)
	table.clear(stopping)
	table.clear(struck)
	table.clear(log)
	tally.stops, tally.home, tally.hit = 0, 0, 0
	live = true
end

-- Debug ------------------------------------------------------------------------------------------------

-- Every car on the road, and what its crew makes of `player` now.
local function roadText(player: Player): string
	local rows = {}
	for _, u in K.units do
		local car, pts, cum = u.car, u.route, u.cum
		if (u.state == "Drive" or u.state == "Leave") and car and pts and cum and #pts >= 2 then
			local tau = K.serverNow() - u.t0
			local s = K.along(u.length, tau, u.speed, u.accel)
			local at, d, why = sees(K.poseAt(pts, cum, s, u.length, u.reverse), player)
			local v = speedAt(u.length, tau, u.speed, u.accel)
			local held = if stopping[u] and stopping[u].arrived == u.arrivedAt
				then "stopping"
				elseif u.reverse then "backing up"
				elseif inLot(u) then "in the lot"
				elseif v < N.MOVING then "not moving"
				elseif u.state == "Leave" and calledOff[u] then "called off"
				elseif u.state == "Leave" and K.now() > u.arrivedAt + K.SCENE_MAX then "sent home by the clock"
				else nil
			table.insert(
				rows,
				string.format(
					"#%d %s %s %.0f studs/s, %.0f of %.0f studs: %s%s",
					u.id,
					(u.vehicle and u.vehicle.kind) or "car",
					u.state,
					v,
					s,
					u.length,
					if at
						then string.format("sees you %.0f studs off", d)
						else "doesn't see you (" .. tostring(why) .. ")",
					if held then ", no stop: " .. held else ""
				)
			)
		end
	end
	return if #rows > 0 then table.concat(rows, " | ") else "no car on the road"
end

local function logText(): string
	local rows = {}
	for _, e in log do
		local u = e.u
		table.insert(
			rows,
			string.format(
				"%.0f s ago: %s%s",
				K.now() - e.t,
				e.text,
				if u.arrivedAt ~= e.arrived
					then string.format(" · pulled up %.1f s after it saw them", u.arrivedAt - e.t)
					else " · not pulled up yet"
			)
		)
	end
	return if #rows > 0 then table.concat(rows, "\n") else "no stops yet"
end

-- Night debug (`career intercept <sub>`):
--   (nothing)     the switch, the numbers, your own record, every car on the road and whether its
--                 crew sees you now (and why not), the stops so far
--   on | off      off: no car's crew sees anyone (they drive as before), for a count with and
--                 without in one session; the switch itself is POLICE_INTERCEPT
--   kill [s]      as if Cops had credited you with an officer's death s seconds ago (0), and
--                 wanted, as that makes you
--   forget        no officer's death on your record (wanted or not stays as it is)
--   log           every stop: what the car saw, where it stopped, how long till it had pulled up
function Intercept.debug(d: { [string]: any })
	d.intercept = function(player: Player, arg: any): string
		if not Intercept.ON then
			return "POLICE_INTERCEPT is off: police cars drive as they did (but for one that's hit: career answer)"
		elseif not K then
			return "not bound (Cops.init hasn't run)"
		end
		local a = string.lower(tostring(arg or ""))
		local n = tonumber(string.match(a, "%-?%d+%.?%d*"))
		if a == "on" or a == "off" then
			live = a == "on"
		elseif string.sub(a, 1, 4) == "kill" then
			recent[player] = os.clock() - math.max(0, n or 0)
			K.wanted[player] = true
		elseif a == "forget" then
			recent[player] = nil
		elseif a == "log" then
			return logText()
		end
		local mine = recent[player]
		local others = 0
		for p in recent do
			if p ~= player and Players:GetPlayerByUserId(p.UserId) then
				others += 1
			end
		end
		return string.format(
			"intercept %s · a car's crew sees %d studs (× the light), stops for a kill up to %d s old, brakes at %d"
				.. " · you: %s, %s%s · %s · stops tonight %d (%d by cars going home, %d for a hit on the car)",
			if live then "on" else "held off (career intercept on)",
			N.SIGHT,
			N.RECENT,
			N.BRAKE,
			if mine
				then string.format(
					"killed an officer %.0f s ago%s",
					os.clock() - mine,
					if os.clock() - mine > N.RECENT then " (too long ago)" else ""
				)
				else "no officer's death on your record",
			if K.wanted[player] then "wanted" else "not wanted",
			if others > 0 then string.format(" (%d others have one)", others) else "",
			roadText(player),
			tally.stops,
			tally.home,
			tally.hit
		)
	end
end

return Intercept
