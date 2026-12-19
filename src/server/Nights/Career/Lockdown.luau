-- ModuleScript → Server.Nights.Career.Lockdown
-- The town on lockdown, for Career/CopTiers (its helper: not one of Career/init's parts).
-- 2026-12-18, the owner: "if you kill all the level 5 tiers of cops, then the town goes on
-- lockdown and there's cars at every road, maybe there's even some like jetpack cops with the
-- level 5 gear ... like maybe 2 or 3 of them, not a whole fleet ... once you kill the level 5
-- tier cops, then other cops will randomly start showing up in waves, like just randomly, any of
-- the 5 levels to try and approach you as you move along the map ... the roads will have cops by
-- them of random levels looking for you, if you kill them all, then no more cops for the night,
-- they're in stationary spots, they dont go seeking you, but they have great vision and if they
-- see you they will close in".
--
-- When    tier 5 is beaten (CopTiers' respTick, the moment Badges.fiveBeaten is told), for the
--         rest of the night. The crew are told.
-- Roads   N.BLOCKS police cars, one beside the road at each of that many places spread over the
--         whole of the road's graph (never within N.FROM_TRUCK studs of the truck or the lay-by,
--         nor N.FROM_PLAYER of where someone stands, nor N.APART of another), its lights going,
--         with a crew of N.CREW officers of one tier, 1 to 5 by chance, stood by it.
--           They stay where they are. They see anyone on their feet within N.SIGHT studs whom
--           they have a true line to, crouched or in the dark as well (not hidden, not down);
--           whoever they see is wanted.
--           On sight the crew closes in: on foot, or back in the car and after them (off the
--           road too, Career/Pursuit's way) when they are more than N.DRIVE_FAR studs off. The
--           crews posted within N.EARSHOT studs of that one come as well.
--           A crew that has lost them goes back to its car and its place.
-- Waves   N.WAVES of them, N.WAVE_GAP seconds apart: N.WAVE_CARS vehicles of one tier, 1 to 5 by
--         chance, sent the ordinary way (Cops.dispatch) to where someone is heading. One that
--         went home with crew left is sent again in a later wave's place.
-- Air     N.JETS jetpack officers, N.JET_DELAY seconds in: Career/Jetpacks.
-- Its end the roster is finite: every roadblock crew, every wave and the jetpack officers. All of
--         it dead: the crew are told, Badges' "Lockdown" is theirs, and nobody is sent for the
--         rest of the night whoever calls. (The station's own officers keep their posts.)
-- While it's on, and after: no call is answered (CopTiers.pick asks here first) and no
-- helicopter comes (CopTiers' quiet, which nothing ends).
-- Never more than N.MAX_ALIVE of its officers alive at once: a wave waits for room.
--
--   Lockdown.ON                    false: tier 5 beaten is what it was (nobody's sent till
--                                  someone calls again, then tier 5 answers every call)
--   Lockdown.N                     the numbers
--   Lockdown.bind(kit)             CopTiers' kit
--   Lockdown.on() -> boolean       on, or over: calls are its to answer
--   Lockdown.begin(why?)           tier 5 is beaten
--   Lockdown.pick(pool, why) -> vehicle?   the next car out, for CopTiers.pick
--   Lockdown.tier() -> number?     the tier of the wave being sent just now
--   Lockdown.tick()                five times a second (CopTiers' loop)
--   Lockdown.hurt(model, ...)      a blow on a jetpack officer (Cops.hurt)
--   Lockdown.clear() · Lockdown.debug(d)   night career lockdown [start | state | end | wave | jet]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Jetpacks = require(script.Parent.Jetpacks)

-- false: tier 5 beaten is what it was before 2026-12-18: nobody's sent until someone calls
-- again, and then tier 5 answers every call for the rest of the night.
local LOCKDOWN = true

local Lockdown = {}
Lockdown.ON = LOCKDOWN
Lockdown.Jetpacks = Jetpacks

local N = {
	BLOCKS = { 10, 14 }, -- roadblocks: between these, by the town's seed
	CREW = { 2, 3 }, -- officers at each
	STEP = 40, -- studs between the places along a stretch of road that one may stand
	FROM_TRUCK = 120, -- studs from the truck and the lay-by none stands within
	FROM_PLAYER = 100, -- ...nor from where someone is as it starts
	APART = 110, -- ...nor from another (less when the town's roads are too few for it)
	SHOULDER = 15, -- studs from the road's middle its car stands (the road is 11 each side)
	ANGLE = 30, -- degrees its nose is turned in to the road
	EDGE = 13, -- ...or, where the shoulder has no room, along the road's edge this far from its middle
	SHIFT = 10, -- studs either way along the road it may stand to find the room
	RISE = 2, -- studs the shoulder may be over or under the road
	WIDE = 9, -- the room its car needs: across...
	LONG = 20, -- ...along...
	TALL = 5, -- ...and up, from a stud and a half over the ground
	SPARE = 8, -- places more than it needs, for the ones with no room
	EACH = 0.35, -- seconds between one roadblock standing up and the next
	SIGHT = 110, -- studs a posted officer sees someone
	EYES = 0.4, -- seconds between their looks
	EARSHOT = 150, -- studs from a crew that has seen someone the other crews come from
	DRIVE_FAR = 90, -- studs off they get back in the car for
	SETTLE = 15, -- seconds after their last sight before a crew by its car is posted again
	WAVES = 4,
	WAVE_GAP = { 60, 120 }, -- seconds between them
	WAVE_CARS = 2, -- vehicles in one
	WAVE_LEAD = 3, -- seconds ahead of someone moving it is sent to
	RETRY = 10, -- seconds before a wave that couldn't go is tried again
	JETS = { 2, 3 },
	JET_DELAY = 20, -- seconds in
	MAX_ALIVE = 44, -- its officers alive at once, at the most
	WAVE_ROOM = 8, -- the room under that a wave needs
}
Lockdown.N = N

local START_LINE = "The town is on lockdown: police at every road, and more on the way."
local END_LINE = "That was the last of them. No more police tonight."

local T: any = nil -- CopTiers' kit
local L = {
	state = "off", -- "off" | "on" | "over"
	why = "",
	at = 0,
	night = 0,
	blocks = {} :: { any }, -- the roadblocks' units
	spots = {} :: { any }, -- where they stand (debug)
	placing = false,
	want = 0,
	waves = 0,
	resent = 0,
	cars = {} :: { any }, -- the waves' vehicles
	nextWave = 0,
	sending = nil :: number?, -- the tier of the wave Cops.dispatch is picking for
	left = 0,
	jetsDue = nil :: number?,
	jets = 0,
	nextLook = 0,
	sights = 0,
	joined = 0,
	mounted = 0,
	reposted = 0,
	last = "nothing yet",
}
local rng = Random.new()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function spotOf(v: any): Vector3?
	if typeof(v) == "CFrame" then
		return v.Position
	elseif typeof(v) == "Vector3" then
		return v
	end
	return nil
end

-- A roadblock that still stands: its unit out there, its car its own.
local function standing(u: any): boolean
	local v = u.vehicle
	return v ~= nil and v.state ~= "Lost" and not v.stolen and (u.state == "Scene" or u.state == "Drive")
end

-- What's left of the roster: officers alive at the roads, in the waves (out or home), in the air.
local function living(): (number, number, number)
	local road, wave = 0, 0
	for _, u in L.blocks do
		if standing(u) then
			road += T.alive(u.vehicle)
		end
	end
	for _, v in L.cars do
		if v.state ~= "Lost" and not v.stolen then
			wave += T.alive(v)
		end
	end
	return road, wave, Jetpacks.alive()
end

local function players(): { Player }
	local list = {}
	local K = T.K
	for _, p in K.survivors() do
		if K.rootOf(p) and K.isAlive(p) then
			table.insert(list, p)
		end
	end
	return list
end

-- The roadblocks -------------------------------------------------------------------------------------

-- Where they stand: the road's places (Cops' stretches) in the seed's order, each kept if it's
-- far enough from the truck, the lay-by, everyone, and those kept before it.
local function choose(): { any }
	local K = T.K
	local map = K.map()
	local seed = if map and typeof(map.Seed) == "number" then map.Seed else 1
	local r = Random.new(seed + 7701)
	local all = K.stretches(N.STEP)
	for i = #all, 2, -1 do
		local j = r:NextInteger(1, i)
		all[i], all[j] = all[j], all[i]
	end
	local keep: { Vector3 } = {}
	for _, key in { "TruckSpot", "CarSpot" } do
		local at = map and spotOf(map[key])
		if at then
			table.insert(keep, at)
		end
	end
	local folk: { Vector3 } = {}
	for _, p in players() do
		table.insert(folk, (K.rootOf(p) :: BasePart).Position)
	end
	local want = r:NextInteger(N.BLOCKS[1], N.BLOCKS[2])
	L.want = want
	want += N.SPARE -- (some places have no room beside the road: these in their stead)
	local chosen: { any } = {}
	for _, apart in { N.APART, N.APART * 0.7, N.APART * 0.45, N.APART * 0.3 } do
		for _, s in all do
			if #chosen >= want then
				break
			end
			local ok = not s.taken
			for _, at in keep do
				ok = ok and flat(at - s.q).Magnitude >= N.FROM_TRUCK
			end
			for _, at in folk do
				ok = ok and flat(at - s.q).Magnitude >= N.FROM_PLAYER
			end
			for _, c in chosen do
				ok = ok and flat(c.q - s.q).Magnitude >= apart
			end
			if ok then
				s.taken = true
				s.tier = r:NextInteger(1, 5)
				s.crew = r:NextInteger(N.CREW[1], N.CREW[2])
				table.insert(chosen, s)
			end
		end
		if #chosen >= want then
			break
		end
	end
	return chosen
end

local function place()
	local K = T.K
	local night = L.night
	L.placing = true
	L.spots = choose()
	local made, none = 0, 0
	for _, s in L.spots do
		if L.night ~= night or L.state ~= "on" then
			return
		end
		if made >= L.want then
			s.spare = true
			continue
		end
		local ok, u = pcall(K.block, s.q, s.e, s.tier, s.crew, N)
		if ok and u then
			table.insert(L.blocks, u)
			s.unit = u
			s.crew = #u.vehicle.crew
			made += 1
		else
			none += 1
			if not ok then
				warn("[Lockdown] a roadblock: " .. tostring(u))
			end
		end
		task.wait(N.EACH)
	end
	L.placing = false
	L.last = string.format("%d roadblocks stood up (%d places had no room beside the road)", made, none)
end

-- A crew goes for `p` at `pos`: on foot, or back in the car when they're far off.
local function engage(u: any, p: Player, pos: Vector3, t: number)
	local K = T.K
	local b = u.block
	b.posted = false
	b.engagedAt = t
	u.arrivedAt = t
	u.searchUntil = t + 40
	u.hunting = p
	local car = u.car
	local far = car ~= nil and flat(car:GetPivot().Position - pos).Magnitude > N.DRIVE_FAR
	if far then
		L.mounted += 1
		u.chase = true
		u.redeployTo = pos
		u.redeploys = 0
	end
	for _, o in u.officers do
		if K.canTask(o) then
			if far then
				if o.state ~= "Pursue" and o.state ~= "Return" then
					K.setState(o, "Return")
				end
			elseif o.state ~= "Pursue" then
				o.target = p
				o.lastSeenPos = pos + o.spread
				if o.state ~= "Hunt" then
					K.setState(o, "Hunt")
				end
			end
		end
	end
end

-- Their eyes: every N.EYES seconds. A posted crew that sees someone goes for them and the crews
-- in earshot come; one already after them is kept on them for as long as any of it has the line.
local function look(t: number)
	local K = T.K
	for _, p in players() do
		local r = K.rootOf(p) :: BasePart
		if
			p:GetAttribute("Hidden")
			or p:GetAttribute("InCutscene")
			or p:GetAttribute("CareerDowned")
			or p:GetAttribute("Status") ~= "Alive"
			or K.grace(p)
		then
			continue
		end
		local head = p.Character and p.Character:FindFirstChild("Head")
		local aim = if head and head:IsA("BasePart") then head.Position else r.Position
		local pos = r.Position
		for _, u in L.blocks do
			if u.state ~= "Scene" or not standing(u) then
				continue
			end
			local seen = false
			for _, o in u.officers do
				if
					K.canTask(o)
					and (o.root.Position - pos).Magnitude <= N.SIGHT
					and K.lineClear((o.head or o.root).Position, aim)
				then
					seen = true
					break
				end
			end
			if not seen then
				continue
			end
			K.want(p, pos)
			if u.block.posted then
				L.sights += 1
				L.last = string.format("roadblock #%d saw %s", u.id, p.Name)
				engage(u, p, pos, t)
				local from = if u.car then u.car:GetPivot().Position else pos
				for _, other in L.blocks do
					if
						other ~= u
						and other.state == "Scene"
						and other.block.posted
						and standing(other)
						and other.car
						and flat(other.car:GetPivot().Position - from).Magnitude <= N.EARSHOT
					then
						L.joined += 1
						engage(other, p, pos, t)
					end
				end
			else
				u.block.engagedAt = t
				u.searchUntil = math.max(u.searchUntil, t + 30)
				for _, o in u.officers do
					if K.canTask(o) and o.state ~= "Pursue" and o.state ~= "Return" then
						o.target = p
						o.lastSeenPos = pos + o.spread
						if o.state ~= "Hunt" then
							K.setState(o, "Hunt")
						end
					end
				end
			end
		end
	end
	-- (A crew by its car again with nobody to go for: posted, as it was.)
	for _, u in L.blocks do
		local b = u.block
		if
			u.state == "Scene"
			and not b.posted
			and not b.going
			and not u.redeployTo
			and u.car
			and t - (b.engagedAt or 0) >= N.SETTLE
			and flat(u.car:GetPivot().Position - b.at.Position).Magnitude < 8
		then
			local busy, gone = false, false
			for _, o in u.officers do
				if o.state == "Pursue" or o.state == "Hunt" then
					busy = true
				elseif o.state == "In" then
					gone = true
				end
			end
			if not busy then
				L.reposted += 1
				if gone then
					K.repost(u) -- (one's in the car already: all of them out again, at their places)
				else
					b.posted = true
					u.hunting = nil
					u.searchUntil = math.huge
					for _, o in u.officers do
						if K.canTask(o) then
							o.target = nil
							o.lastSeenPos = nil
							K.setState(o, "Walk")
						end
					end
				end
			end
		end
	end
end

-- The waves ------------------------------------------------------------------------------------------

-- A wave's vehicle that's home with crew left.
local function homeCar(): any?
	for _, v in L.cars do
		if (v.state == "Parked" or v.state == "Away") and not v.stolen and T.alive(v) > 0 then
			return v
		end
	end
	return nil
end

local function waveOut(): boolean
	for _, v in L.cars do
		if v.state == "Out" and T.alive(v) > 0 then
			return true
		end
	end
	return false
end

-- The next car out (CopTiers.pick, before any rule of its own). Nothing, unless it's a wave of
-- this file's being sent: then one of its own that's home with crew, else a new one of the
-- wave's tier.
function Lockdown.pick(pool: { any }, _why: string?): any?
	local tier = L.sending
	if L.state ~= "on" or not tier or L.left <= 0 then
		return nil
	end
	local v = homeCar()
	if v then
		L.resent += 1
	else
		v = T.spareCar(pool)
		v.tier = tier
		-- (Its own kind, not Cops' guess from whether an officer has died tonight.)
		v.kind = if tier <= 1 then "Cruiser" else "SUV"
		v.crew = T.crew(v)
		table.insert(L.cars, v)
	end
	v.half = if L.left == N.WAVE_CARS then 1 else 2
	L.left -= 1
	return v
end

function Lockdown.tier(): number?
	return if L.state == "on" then L.sending else nil
end

-- A wave, to where someone is heading. Its tier: by chance, or the one a survivor at home has.
local function wave(forced: number?): string
	local K = T.K
	local list = players()
	if #list == 0 then
		return "nobody to send it to"
	end
	local p = list[rng:NextInteger(1, #list)]
	local r = K.rootOf(p) :: BasePart
	local to = r.Position + flat(r.AssemblyLinearVelocity) * N.WAVE_LEAD
	local home = homeCar()
	local tier = forced or (if home then home.tier or 1 else rng:NextInteger(1, 5))
	local n = #K.units
	L.sending, L.left = tier, N.WAVE_CARS
	local ok, sent = pcall(K.dispatch, K.roadPoint(to) or to, "lockdown", p)
	L.sending, L.left = nil, 0
	if not ok then
		warn("[Lockdown] a wave: " .. tostring(sent))
		return "it failed: " .. tostring(sent)
	end
	local cars = #K.units - n
	if not sent or cars <= 0 then
		return "nothing went"
	end
	if not home then
		L.waves += 1
	end
	L.last = string.format(
		"wave %d of %d: %d vehicle%s of tier %d sent after %s%s",
		L.waves,
		N.WAVES,
		cars,
		if cars == 1 then "" else "s",
		tier,
		p.Name,
		if home then " (the ones that went home, again)" else ""
	)
	return L.last
end

-- Its start and its end --------------------------------------------------------------------------------

function Lockdown.on(): boolean
	return L.state ~= "off"
end

function Lockdown.begin(why: string?)
	if not Lockdown.ON or not T or L.state ~= "off" then
		return
	end
	local K = T.K
	local t = K.now()
	L.state, L.why, L.at = "on", why or "tier 5 beaten", t
	L.nextWave = t + rng:NextNumber(N.WAVE_GAP[1], N.WAVE_GAP[2])
	L.jetsDue = t + N.JET_DELAY
	L.last = "started"
	T.dismiss() -- (no helicopter from here)
	K.notify(START_LINE)
	task.spawn(function()
		local ok, err = pcall(place)
		L.placing = false
		if not ok then
			warn("[Lockdown] the roadblocks: " .. tostring(err))
		end
	end)
end

local function over()
	L.state = "over"
	L.last = "over: the whole roster dead"
	T.K.notify(END_LINE)
	local G = T.K.game()
	for _, p in Players:GetPlayers() do
		if G and G.Survivors and G.Survivors.inMatch(p) then
			T.award(p, "Lockdown")
		end
	end
end

local function jets(n: number): number
	local list = players()
	if #list == 0 then
		return 0
	end
	local r = T.K.rootOf(list[rng:NextInteger(1, #list)]) :: BasePart
	local sent = Jetpacks.send(n, r.Position)
	L.jets += sent
	return sent
end

function Lockdown.tick()
	if not T or L.state ~= "on" then
		return
	end
	local K = T.K
	local t = K.now()
	if t >= L.nextLook then
		L.nextLook = t + N.EYES
		look(t)
	end
	local road, inWaves, air = living()
	if L.jetsDue and t >= L.jetsDue then
		if jets(rng:NextInteger(N.JETS[1], N.JETS[2])) > 0 then
			L.jetsDue = nil
		else
			L.jetsDue = t + N.RETRY
		end
	end
	if t >= L.nextWave and not waveOut() and (L.waves < N.WAVES or homeCar() ~= nil) then
		if road + inWaves + air + N.WAVE_ROOM > N.MAX_ALIVE and not homeCar() then
			L.nextWave = t + N.RETRY -- (no room for it yet)
		else
			local said = wave(nil)
			L.nextWave = t + (if said == L.last then rng:NextNumber(N.WAVE_GAP[1], N.WAVE_GAP[2]) else N.RETRY)
		end
	end
	if not L.placing and not L.jetsDue and L.waves >= N.WAVES and road + inWaves + air == 0 and t - L.at > 5 then
		over()
	end
end

function Lockdown.hurt(model: Model, damage: number, by: Player?, from: Vector3?, cause: string?): boolean
	return Jetpacks.hurt(model, damage, by, from, cause)
end

function Lockdown.bind(kit: any)
	T = kit
	Jetpacks.bind(kit)
end

function Lockdown.clear()
	L.night += 1
	L.state, L.why, L.at = "off", "", 0
	table.clear(L.blocks)
	table.clear(L.spots)
	table.clear(L.cars)
	L.placing = false
	L.waves, L.resent, L.nextWave = 0, 0, 0
	L.sending, L.left = nil, 0
	L.jetsDue, L.jets = nil, 0
	L.nextLook, L.sights, L.joined, L.mounted, L.reposted = 0, 0, 0, 0, 0
	L.last = "nothing yet"
	Jetpacks.clear()
end

-- Debug ------------------------------------------------------------------------------------------------

local function text(player: Player?): string
	if not T then
		return "not bound"
	end
	local K = T.K
	local t = K.now()
	local road, inWaves, air = living()
	local r = player and K.rootOf(player)
	local rows = {}
	for i, s in L.spots do
		local u = s.unit
		if s.spare then
			continue
		end
		local what = "no room"
		if u then
			local alive = if standing(u) then T.alive(u.vehicle) else 0
			what = string.format(
				"%s%s %d/%d",
				if alive == 0
					then "beaten"
					elseif u.state == "Drive" then "driving"
					elseif u.block.posted then "posted"
					else "after someone",
				if r and u.car
					then string.format(" %.0f off you", flat(u.car:GetPivot().Position - r.Position).Magnitude)
					else "",
				alive,
				s.crew
			)
		end
		table.insert(rows, string.format("%d (%.0f, %.0f) t%d %s", i, s.q.X, s.q.Z, s.tier, what))
	end
	return string.format(
		"LOCKDOWN %s · %s%s · roadblocks %d of %d wanted%s, %d officers alive · waves %d of %d (%d resent, %d alive%s) · jetpack officers %d sent, %d alive%s · sights %d, crews that joined %d, got in the car %d, posted again %d · last: %s · %s · air: %s",
		if Lockdown.ON then "on" else "off",
		L.state,
		if L.state ~= "off" then string.format(" (%s, %.0f s ago)", L.why, t - L.at) else "",
		#L.blocks,
		L.want,
		if L.placing then " (still standing up)" else "",
		road,
		L.waves,
		N.WAVES,
		L.resent,
		inWaves,
		if L.state == "on" then string.format(", the next in %.0f s", math.max(0, L.nextWave - t)) else "",
		L.jets,
		air,
		if L.jetsDue then string.format(" (due in %.0f s)", math.max(0, L.jetsDue - t)) else "",
		L.sights,
		L.joined,
		L.mounted,
		L.reposted,
		L.last,
		table.concat(rows, " | "),
		Jetpacks.text(player)
	)
end

function Lockdown.debug(d: { [string]: any })
	-- night career lockdown [start | state | end | wave [tier] | jet [n] | jethit i n | jetkill i [gun] | on | off]
	d.lockdown = function(player: Player, arg: any): string
		if not T then
			return "not bound"
		end
		local K = T.K
		local a = string.lower(tostring(arg or ""))
		local word, rest = string.match(a, "^(%a+)%s*(.*)$")
		local said = ""
		if word == "on" or word == "off" then
			Lockdown.ON = word == "on"
		elseif word == "start" then
			if L.state ~= "off" then
				said = "it's " .. L.state .. " already · "
			else
				Lockdown.begin("debug")
				said = if L.state == "on" then "started · " else "LOCKDOWN is off · "
			end
		elseif word == "wave" then
			if L.state ~= "on" then
				return "no lockdown on"
			end
			said = wave(tonumber(rest)) .. " · "
			L.nextWave = K.now() + rng:NextNumber(N.WAVE_GAP[1], N.WAVE_GAP[2])
		elseif word == "jet" then
			if L.state ~= "on" then
				return "no lockdown on"
			end
			local n = jets(math.clamp(math.floor(tonumber(rest) or 1), 1, 3))
			L.jetsDue = nil
			said = string.format("%d sent · ", n)
		elseif word == "jetkill" then
			local i, id = string.match(rest, "^(%d+)%s*(%a*)")
			local gun = nil
			if id and id ~= "" then
				for key, row in Config.Guns do
					if string.lower(key) == id then
						gun = row
					end
				end
				if not gun then
					return "no such gun: " .. id
				end
			end
			return Jetpacks.rounds(tonumber(i) or 1, player, gun)
		elseif word == "jethit" then
			local i, n = string.match(rest, "^(%d+)%s+(%d+)")
			return Jetpacks.hit(tonumber(i) or 1, tonumber(n) or 1, player)
		elseif word == "end" then
			-- (Everything of the roster dead where it stands: what's left to do is its end.)
			if L.state ~= "on" then
				return "no lockdown on"
			end
			local n = 0
			for _, list in { L.blocks, K.units } do
				for _, u in list do
					local v = u.vehicle
					if v and (v.block or table.find(L.cars, v)) then
						for _, o in u.officers do
							if K.canTask(o) then
								K.slay(o)
								n += 1
							end
						end
						for _, m in v.crew do
							if not m.dead then
								m.dead = true
							end
						end
					end
				end
			end
			for _, v in L.cars do
				for _, m in v.crew do
					m.dead = true
				end
			end
			for i, j in Jetpacks.list() do
				if j.state ~= "Dead" then
					Jetpacks.hit(i, 1e6, nil)
					n += 1
				end
			end
			L.waves = N.WAVES
			L.jetsDue = nil
			said = string.format("%d officers killed, the waves counted as sent · ", n)
		end
		return said .. text(player)
	end
end

return Lockdown
