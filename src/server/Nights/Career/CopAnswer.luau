-- ModuleScript → Server.Nights.Career.CopAnswer
-- An attack on the police is answered there and then, for Career/Cops (its helper, as Police,
-- CopTiers, Intercept and CopMonsters are: not one of Career/init's parts). 2026-12-15, the owner:
-- "also if you shoot any police car that will cause the police to engage you, if you throw any
-- explosive devices like a grenade in the police station, that will aggro them, and if im shooting
-- a cop car that's being driven cops should instantly stop and come out, like why would the police
-- response by 30 seconds if im attack them right now"; and, the same day: "like i dont get, why me
-- shooting at the police station takes officers 45 seconds to arrive, it's stupid, that should be
-- an instant response".
--
-- Before this:
--   A police car hit (Cops' carHurt: a round, a bolt, a glob, fire, a blast, the bat, a ram) lost
--   hp and that was all: nobody was wanted for it, its crew out on foot walked on, and a car that
--   was driving drove on to where it was sent.
--   An explosive that went off at the station raised its alarm (Cops' alarm): the posted officers
--   walked to where it went off, no further than their grounds' edge, and a car was called 6 s
--   later. Whoever threw it was theirs only if seen on the grounds, and not wanted for it.
--   A round fired at the station from outside its grounds got nothing from its own eight officers
--   (Cops' heard: a posted officer lets be a noise outside his grounds from someone who isn't
--   wanted); a car was sent "shots" after the usual wait, and drove there. Nothing in Cops knew
--   where a round came down at all, only where it was fired.
--   An officer hit was after whoever did it at once, with the rest of his unit sent to the spot,
--   but the station's posted ones only as far as their grounds' edge (alarm), and no other unit's.
-- Now, for whoever Cops' own slate says did it (slate.culprit: on their feet, not arrested since):
--   Wanted   at once, and on the HUD, as for an officer hurt.
--   Rallied  every officer on his feet who's the crew of the car that was hit, or posted at the
--            station when it's the station (or a car, an officer or the ground at it) that was
--            hit, or within HEAR studs of what was hit. One with a clear line to them inside FLASH
--            studs saw the shot: he's after them now (Cops' pursue), and fires back by his own
--            rules, his gun's range, pace and chance as ever; AIM seconds on, with no sight of
--            them since, he closes in as the rest do. The rest head for where the shot came from
--            (Hunt, as a radio call sends them), the posted ones past their grounds (Cops' rule
--            for the wanted). Not one with somebody else in his sights or his cuffs.
--   A police car   any of them, parked, standing at a scene or driving, by anything that hurts it.
--            At the station its alarm goes up too. One that's driving (to a call, to fresher
--            news, home) stops there and then and its crew gets out after them: Career/Intercept's
--            stop, asked for by a hit instead of a sighting (Intercept.struck: no kill needed, no
--            line of sight, and it stops as soon as it can brake, not short of them). They're
--            rallied as they get out, as the officers on foot are (OUT, DOORS).
--   The station   an explosion or fire on its grounds or in it (the Noise bus: every grenade,
--            rocket, plasma bomb, molotov and glob says where it went off), whether or not it
--            hurt anyone; and a round that comes down on it, its grounds, or anything on them,
--            from wherever it was fired (server/Gun's Gun.landed: every round that goes through
--            Gun.resolve, the arsenal's and the lasers' too). The alarm as ever, and the posted
--            officers rallied as above. For a round (or a hit on a car there) the car that's
--            called comes to where it was fired from, as a "shots" call's did, not to the
--            station's door as the alarm's own does.
--   An officer hit   the others within HEAR of him, any unit's, and the posted ones if he's one.
--   The posted officers come out   (BREAK_OUT) They stand in rooms behind shut doors, and no
--            officer opens a door: before this not one of the eight had a way out of the
--            building (measured live: no path from any of them to the street), wanted or not.
--            Rallied against someone who isn't inside the station, they throw its doors open
--            (the front, the back, the staff door and the rooms': unlocked, and left open; not
--            the evidence room's, a cell's or the roof's), wait DOOR seconds for them, and go.
--            Their grounds don't hold them while they're out (the leash is lifted till they turn
--            for home: a shot heard outside it would otherwise call them back to its edge, Cops'
--            heard). Six of the eight get out that way (measured): the corridor's officer and
--            the chief's office's find no path past the staff door's leaf once it stands open
--            across the corridor, and stay in.
-- Nothing here changes what an officer does once he's after someone (his tier's rules, the cuffs
-- or the gun, his chance to hit), nor a tester's wanted settings. No words, no cue of its own.
-- COPS_ANSWER_ATTACKS = false: none of Cops' hooks calls this file and all of it is as it was
-- (the kit's bound either way, for this file's debug: career answer shoot fires a test round).
--
--   CopAnswer.ON                        the switch, for Cops' hooks
--   CopAnswer.bind(kit)                 Cops' own helpers and state (Cops.init), by name
--   CopAnswer.car(v, who, at)           a police car was hurt by `who` (Cops' carHurt)
--   CopAnswer.officer(o, who, from)     an officer was hurt by `who`, who's at `from` (Cops' hurt)
--   CopAnswer.blast(pos, who)           an explosion or fire of `who`'s at `pos` (the Noise bus)
--   CopAnswer.landed(player, pos, from) a round of `player`'s came down at `pos` (Gun.landed)
--   CopAnswer.clear()                   a heist's start / end
--   CopAnswer.debug(d)                  career answer [on | off | reset | log | where |
--                                       shoot station | car | cop [n]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Intercept = require(script.Parent.Intercept)

local CopAnswer = {}

-- The switch ------------------------------------------------------------------------------------------

-- 2026-12-15: an attack on the police is answered at once (the header). false: exactly as before it.
local COPS_ANSWER_ATTACKS = true

-- Tunables ---------------------------------------------------------------------------------------------

local N = {
	FLASH = 130, -- studs: an officer with a clear line to whoever fired, this near, saw the shot (a rifle's range)
	AGAIN = 0.25, -- seconds before the same kind of hit by the same hand rallies them again (a minigun's rounds)
	AIM = 1, -- seconds an officer who saw the shot stays on it (his round back takes 0.3) before he closes in, if he hasn't seen them since
	OUT = 8, -- seconds a car that stopped for a hit is watched for its crew getting out (they're rallied as they do)
	DOORS = 0.3, -- seconds after the first of them is out, for the rest (their bodies load a few frames apart)
	BREAK_OUT = true, -- the station's officers open its doors to come out (false: they keep to what they can walk to, as before)
	DOOR = 1.2, -- seconds a posted officer waits for a door that's just been thrown open (its swing is 0.9 s, then the way's there)
	KEEP_SHUT = { ["Evidence room"] = true, ["Cell door"] = true, ["Roof door"] = true } :: { [string]: boolean }, -- (by the door's own label)
	LOG = 12, -- answers remembered (career answer log)
}

CopAnswer.ON = COPS_ANSWER_ATTACKS

-- State ----------------------------------------------------------------------------------------------

local K: any = nil -- Cops' kit (bind)
local live = true -- (career answer off: nothing is answered, for a count with and without in one session)
local last: { [Player]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any -- [who][kind] = now() it last rallied
local tally = { car = 0, station = 0, blast = 0, officer = 0, saw = 0, sent = 0, stopped = 0 }
local night = 0 -- (a heist's own, clear: a wait from the last one does nothing)
-- [officer] = his leash, lifted while he's out after someone who attacked the station (BREAK_OUT)
local out: { [any]: any } = {}
local minding = -1 -- (the night whose watcher gives them back: one at a time)
local waiting: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- [unit]: its crew's watched for (stopped by a hit)
local log: { { t: number, text: string } } = {}

-- Helpers ----------------------------------------------------------------------------------------------

local function note(text: string)
	table.insert(log, { t = K.now(), text = text })
	while #log > N.LOG do
		table.remove(log, 1)
	end
end

-- Whether `who`'s `kind` of hit is one to answer now (not the same burst's next round).
local function due(who: Player, kind: string, t: number): boolean
	local mine = last[who]
	if not mine then
		mine = {}
		last[who] = mine
	end
	if t - (mine[kind] or -math.huge) < N.AGAIN then
		return false
	end
	mine[kind] = t
	return true
end

-- Wanted, there and then, and where they are known.
local function mark(who: Player, why: string, from: Vector3, t: number)
	K.crime(who, why)
	K.wanted[who] = true
	K.spotted(who)
	K.intel(who, from, t)
end

-- The station's doors, thrown open for its officers to come out (the header's BREAK_OUT). Returns
-- how many swung.
local function breakOut(): number
	-- (2026-12-15, COPS_INDOORS on: every officer opens the doors on his own way himself, the
	-- station's locked ones with his key (Career/CopsIndoor); the ones he went through stay open
	-- behind him, the rest stay as they were. One way through a door, not two: nothing is thrown
	-- open here then. Seen live: seven posted officers outside within 9 s of a round at the station.)
	if require(script.Parent.CopsIndoor).ON then
		return 0
	end
	local st = K.station()
	local house = st and st.house
	if not N.BREAK_OUT or type(house) ~= "table" or type(house.doors) ~= "table" then
		return 0
	end
	local states = if type(house.doorStates) == "table" then house.doorStates else {}
	local n = 0
	for i, door in house.doors do
		local s = states[i]
		if
			typeof(door) == "Instance"
			and door.Parent
			and door:GetAttribute("Kind") ~= "Evidence"
			and type(s) == "table"
			and type(s.set) == "function"
			and not s.open
		then
			local prompt, leaf = s.prompt, s.part
			local label = if typeof(prompt) == "Instance" and prompt:IsA("ProximityPrompt")
				then prompt.ObjectText
				else ""
			-- (A leaf that's been smashed in is hidden, Career/Tools: nothing to open.)
			if not N.KEEP_SHUT[label] and typeof(leaf) == "Instance" and leaf:IsA("BasePart") and leaf.CanCollide then
				if s.locked and type(s.unlock) == "function" then
					s.unlock()
				end
				s.set(true)
				n += 1
			end
		end
	end
	return n
end

-- A posted officer's grounds don't hold him while he's out after them: given back when he turns
-- for home (one thread minds them all, while any are out).
local function lift(o: any)
	if not N.BREAK_OUT or not o.post or not o.leash or out[o] then
		return
	end
	out[o] = o.leash
	o.leash = nil
	if minding == night then
		return
	end
	local mine = night
	minding = mine
	task.spawn(function()
		while mine == night and next(out) ~= nil do
			task.wait(1)
			if mine ~= night then
				return
			end
			for x, leash in out do
				if x.state == "Post" or x.state == "Return" or x.state == "Dead" or not x.model.Parent then
					x.leash = leash
					out[x] = nil
				end
			end
		end
		if minding == mine then
			minding = -1
		end
	end)
end

-- One officer on `who`, who's at `from`: after them if he saw the shot, else to where it came from.
-- `doors`: the station's doors have just been thrown open (a posted officer waits for them).
local function send(o: any, who: Player, from: Vector3, aim: Vector3, t: number, doors: boolean?)
	if o.cuff then
		return
	end
	local busy = o.state == "Pursue" and o.target ~= nil and t - o.lastSeenAt < 1
	if busy and o.target ~= who then
		return -- (somebody else in his sights)
	end
	lift(o)
	local eye = (o.head or o.root).Position
	if (aim - eye).Magnitude <= N.FLASH and K.lineClear(eye, aim) then
		K.pursue(o, who, from, t)
		tally.saw += 1
		-- (Farther off than he'd see them from, he'd stand there till he gave them up for lost, LOSE:
		-- with no sight of them since, AIM seconds on, he closes on where it came from as the rest do.)
		local mine = night
		task.delay(N.AIM, function()
			if
				mine == night
				and K.canTask(o)
				and not o.cuff
				and o.state == "Pursue"
				and o.target == who
				and o.lastSeenAt == t
			then
				o.lastSeenPos = from + o.spread
				o.lastSeenAt = K.now() - K.LOSE * 0.5
				K.setState(o, "Hunt")
			end
		end)
	elseif not busy then
		o.target = who
		o.lastSeenPos = from + o.spread
		o.lastSeenAt = t - K.LOSE * 0.5
		o.sweep = nil
		if o.state ~= "Hunt" then
			K.setState(o, "Hunt")
		end
		if doors and o.post then
			o.holdUntil = math.max(o.holdUntil, t + N.DOOR)
		end
		tally.sent += 1
	end
end

-- Every officer on his feet that `pick` says, on `who`. Returns how many. With the station's
-- posted among them and `who` not inside the station, its doors go first (breakOut).
local function rally(who: Player, t: number, pick: (any) -> boolean): number
	local r = K.rootOf(who)
	if not r then
		return 0
	end
	local head = who.Character and who.Character:FindFirstChild("Head")
	local aim = if head and head:IsA("BasePart") then head.Position else r.Position
	local list = {}
	local posted = false
	for _, o in K.officers do
		if K.canTask(o) and pick(o) then
			table.insert(list, o)
			posted = posted or o.post ~= nil
		end
	end
	local st = K.station()
	local doors = posted and st ~= nil and K.houseAt(r.Position) ~= st.house and breakOut() > 0
	for _, o in list do
		send(o, who, r.Position, aim, t, doors)
	end
	return #list
end

-- The station's alarm for a round at it (or at a car of its own): as Cops' alarm, but the car it
-- calls comes to where `who` is, `from`, as a "shots" call's did, not to the station's door.
local function alarmFor(who: Player, at: Vector3, from: Vector3)
	local st = K.station()
	if st then
		st.called = true -- (the alarm's own car, once a heist, would pull up at the station)
	end
	K.alarm(at, who)
	K.dispatch(from, "shots", who)
end

local function off(): boolean
	return not live or not K or K.brawl() == true
end

-- Hooks -------------------------------------------------------------------------------------------------

function CopAnswer.bind(kit: any)
	K = kit
end

function CopAnswer.car(v: any, who: Player, at: Vector3)
	if off() then
		return
	end
	local t = K.now()
	local r = K.rootOf(who)
	if not r or not due(who, "car", t) then
		return
	end
	mark(who, "attacked a police car", r.Position, t)
	local u = K.unitOf(v)
	local home = K.nearStation(at)
	if home then
		alarmFor(who, at, r.Position)
	end
	local n = rally(who, t, function(o: any): boolean
		return o.unit == u or (home and o.post ~= nil) or (o.root.Position - at).Magnitude <= K.HEAR
	end)
	local stops = false
	if u and (u.state == "Drive" or u.state == "Leave" or u.state == "Scene") then
		-- (Driving: it stops and they get out. At a scene with some of them back in it: it doesn't drive off.)
		stops = u.state ~= "Scene"
		Intercept.struck(u, who)
		if stops and not waiting[u] then
			tally.stopped += 1
			-- Its crew, as they get out: on whoever hit their car, as the officers on foot are.
			waiting[u] = true
			local mine = night
			task.spawn(function()
				local t0 = K.now()
				while K.now() - t0 < N.OUT and mine == night and not off() do
					task.wait(0.1)
					if u.state == "Scene" and #u.officers > 0 then
						task.wait(N.DOORS)
						if mine == night and not off() then
							rally(who, K.now(), function(o: any): boolean
								return o.unit == u
							end)
						end
						break
					end
				end
				waiting[u] = nil
			end)
		end
	end
	tally.car += 1
	note(
		string.format(
			"%s hit %s (%s): %d officers rallied%s%s",
			who.Name,
			if u then string.format("#%d's car", u.id) else "a parked police car",
			if u then u.state else "nobody's",
			n,
			if home then ", the station's alarm" else "",
			if stops then ", it stops" else ""
		)
	)
end

function CopAnswer.officer(o: any, who: Player, _from: Vector3)
	if off() then
		return
	end
	local t = K.now()
	if not due(who, "officer", t) then
		return
	end
	local at = o.root.Position
	local posted = o.post ~= nil
	local n = rally(who, t, function(x: any): boolean
		return x ~= o and ((posted and x.post ~= nil) or (x.root.Position - at).Magnitude <= K.HEAR)
	end)
	tally.officer += 1
	note(
		string.format("%s hit an officer%s: %d others rallied", who.Name, if posted then " of the station's" else "", n)
	)
end

function CopAnswer.blast(pos: Vector3, who: Player)
	if off() or not K.nearStation(pos) then
		return
	end
	local t = K.now()
	local r = K.rootOf(who)
	if not r or not due(who, "blast", t) then
		return
	end
	mark(who, "set off an explosive at the police station", r.Position, t)
	K.alarm(pos, who)
	local n = rally(who, t, function(o: any): boolean
		return o.post ~= nil or (o.root.Position - pos).Magnitude <= K.HEAR
	end)
	tally.blast += 1
	note(
		string.format(
			"%s's blast or fire at the station, %.0f studs from them: %d officers rallied",
			who.Name,
			(r.Position - pos).Magnitude,
			n
		)
	)
end

function CopAnswer.landed(player: Player, pos: Vector3, from: Vector3)
	if off() or not K.nearStation(pos) then
		return
	end
	-- (Whoever's to answer for it, Cops' slate.answer, as for a hit on an officer or a car.)
	K.answer(player, from, function(who: Player)
		local r = K.rootOf(who)
		local t = K.now()
		if off() or not r or not due(who, "station", t) then
			return
		end
		mark(who, "fired on the police station", r.Position, t)
		alarmFor(who, pos, r.Position)
		local n = rally(who, t, function(o: any): boolean
			return o.post ~= nil or (o.root.Position - pos).Magnitude <= K.HEAR
		end)
		tally.station += 1
		note(
			string.format(
				"%s's round came down at the station, fired %.0f studs off: %d officers rallied",
				who.Name,
				(from - pos).Magnitude,
				n
			)
		)
	end)
end

function CopAnswer.clear()
	night += 1
	for o, leash in out do
		o.leash = leash
	end
	table.clear(out)
	table.clear(last)
	table.clear(waiting)
	table.clear(log)
	for k in tally do
		tally[k] = 0
	end
	live = true
end

-- Debug ------------------------------------------------------------------------------------------------

-- One of the player's own pistol rounds at `aim`, as server/Gun fires it (its cast, its resolve,
-- its noise): what it hit.
local function shootAt(player: Player, aim: Vector3): string
	local game_ = K.game()
	local gun = Config.Guns.Pistol
	local G = game_ and game_.Gun
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not G or not gun or not head or not head:IsA("BasePart") then
		return "no gun, or no head to fire it from"
	end
	local from = head.Position
	local dir = (aim - from).Unit
	local hit = G.cast(player, from, dir * gun.Range)
	local what = G.resolve(player, gun, hit, dir, from, true, false)
	if game_.Noise then
		game_.Noise.emit(from, gun.Noise, "Gunshot", player)
	end
	if not hit then
		return "hit nothing"
	end
	return string.format(
		"%s (%s) %.0f studs off, %s",
		tostring(what),
		hit.part:GetFullName(),
		(hit.position - from).Magnitude,
		if K.nearStation(hit.position) then "at the station" else "not at the station"
	)
end

local function logText(): string
	local rows = {}
	for _, e in log do
		table.insert(rows, string.format("%.1f s ago: %s", K.now() - e.t, e.text))
	end
	return if #rows > 0 then table.concat(rows, "\n") else "nothing answered yet"
end

-- Night debug (`career answer <sub>`):
--   (nothing)     the switch, and the counts: cars hit, rounds and blasts at the station, officers
--                 hit; officers who saw the shot and went after them, officers sent to where it
--                 came from, cars that stopped for it
--   on | off      off: nothing is answered (as before), for a count with and without in one
--                 session; the switch itself is COPS_ANSWER_ATTACKS
--   reset · log   the counts start again · the last answers, what each rallied
--   shoot station | car | cop [n]   n (1) of your own pistol's rounds, as server/Gun fires them
--                 (cast, resolve, noise: no ammo, no flash), at the station's building, the nearest
--                 police car or the nearest officer; with the switch off or held off too
--   where         the station's grounds (their middle and reach) and how far you are from them
function CopAnswer.debug(d: { [string]: any })
	d.answer = function(player: Player, arg: any): string
		if not K then
			return "not bound (Cops.init hasn't run)"
		end
		local a = string.lower(tostring(arg or ""))
		local testing = string.sub(a, 1, 5) == "shoot" or a == "where"
		if not CopAnswer.ON and not testing then
			return "COPS_ANSWER_ATTACKS is off: an attack on the police is answered as it was"
		elseif a == "where" then
			local st = K.station()
			local r = K.rootOf(player)
			if not st or not st.leash or not r then
				return "no station tonight, or no body"
			end
			local c = st.leash.center
			return string.format(
				"station %.1f %.1f %.1f reach %.1f you %.1f",
				c.X,
				c.Y,
				c.Z,
				st.leash.radius,
				((r.Position - c) * Vector3.new(1, 0, 1)).Magnitude
			)
		elseif a == "on" or a == "off" then
			live = a == "on"
		elseif a == "reset" then
			for k in tally do
				tally[k] = 0
			end
			table.clear(log)
		elseif a == "log" then
			return logText()
		elseif string.sub(a, 1, 5) == "shoot" then
			local what, count = string.match(a, "^shoot%s+(%a+)%s*(%d*)")
			local n = math.clamp(tonumber(count) or 1, 1, 30)
			local aim: Vector3? = nil
			local r = K.rootOf(player)
			if not r then
				return "no body"
			end
			if what == "station" then
				local st = K.station()
				local model = st and st.house and st.house.model
				if typeof(model) == "Instance" and model:IsA("Model") then
					-- (its middle, at their own height: the wall on their side is what the round meets)
					local c = model:GetBoundingBox().Position
					aim = Vector3.new(c.X, r.Position.Y + 2, c.Z)
				end
			elseif what == "car" then
				local best = math.huge
				for _, v in K.pool do
					local car = v.model
					if car and car.Parent and not v.stolen then
						local dist = (car:GetPivot().Position - r.Position).Magnitude
						if dist < best then
							best, aim = dist, car:GetPivot().Position + Vector3.new(0, 2.5, 0)
						end
					end
				end
			elseif what == "cop" then
				local best = math.huge
				for _, o in K.officers do
					if K.canTask(o) then
						local dist = (o.root.Position - r.Position).Magnitude
						if dist < best then
							best, aim = dist, o.root.Position
						end
					end
				end
			end
			if not aim then
				return "career answer shoot station | car | cop [n]: nothing of that to shoot at"
			end
			local rows = {}
			for i = 1, n do
				table.insert(rows, shootAt(player, aim))
				if i < n then
					task.wait(0.15)
				end
			end
			return table.concat(rows, " | ")
		end
		return string.format(
			"answer %s · cars hit %d (%d stopped for it) · rounds at the station %d · blasts or fire at it %d · officers hit %d"
				.. " · officers who saw the shot %d, sent to where it came from %d",
			if live then "on" else "held off (career answer on)",
			tally.car,
			tally.stopped,
			tally.station,
			tally.blast,
			tally.officer,
			tally.saw,
			tally.sent
		)
	end
end

return CopAnswer
