-- ModuleScript → Server.Nights.Career.ArsenalSplit
-- The arsenal's shots breaking up. 2026-12-14, the owner: "also it'd be cool of the plasma guns
-- when shot split into smaller parts or something crazy, or lasers split into multiple other beams".
--
-- The switch and every number are in Shared.Nights.Career (ARSENAL_SPLIT, ARSENAL_SPLITS). With it
-- off Shared.ArsenalSplits is nil and every function here returns at its first line: each shot is
-- exactly what Career/Arsenal made it. Only the players' arsenal breaks up; the police's own of
-- these weapons (Career/Prism, Lasers, Launchers, Tesla) don't come through here.
--
-- A fragment is its parent's shot again, smaller, and lands through the same code as its parent
-- (Career/Arsenal hands that code over: Split.bind), so whatever a parent's hit obeys its fragment
-- obeys: who it may hurt, an officer's plate, field and suit, glass, cars, the helicopter, the
-- noise, the crime. What makes it smaller is its row: a copy of the parent's with the same Id,
-- .Fragment set and its numbers cut down (fragOf). A row with .Fragment never breaks again: one
-- generation. (The prism's rays are its own first break, Career/Arsenal's; each then breaks here,
-- once.)
--   the laser auto rifle, the laser minigun   where a bolt lands on anything, thinner beams leave
--                    that spot about the bolt's reflection off it (Split.laser). Off since the
--                    day it was built (SPLIT_LASERS; the owner: "those shouldnt split on
--                    impact"): their rows are out of Shared.ArsenalSplits, and Split.laser
--                    returns at its first line
--   the prism laser  each ray, or the whole beam landing short of its break, breaks the same way
--                    (Split.batch, Split.ray, Split.send: a shot's worth drawn at once)
--   the plasma caster   a bolt's burst throws shards out and a little up: each flies a short way
--                    and bursts small (Split.shards)
--   the plasma bomb launcher   the bomb's blast throws a ring of bomblets that arc out and go off
--                    as smaller green blasts, no fire after them (Split.bomblets)
--   the plasma grenade   its blast throws a few small charges that go off as they land
--                    (Split.charges)
--   the Tesla gun    each bolt of a discharge forks into arcs, at the first thing it struck or
--                    where it ended: an arc jumps to the nearest thing the discharge hasn't struck
--                    yet, or flies off and dies out (Split.forks). The owner, the same day: "break
--                    apart into multiple parts like the caster as well"
-- A beam is cast by server/Gun's own cast, which passes through whoever fired it: a laser's
-- fragment never touches its shooter. It doesn't land again on what its bolt just struck either.
-- Nothing breaks off the sky: a bolt that reached nothing has no fragments.
--
-- What's drawn is client Career/ArsenalSplit's, off "CareerArsenal":
--   "rays", froms, tos, hits, hues   beams, one an index: hits 0 nothing, 1 the world or a car, 2
--                    someone; hues 0 the lasers' red, 1 to 6 a prism ray's own colour, 7 its beam's
--   "shot", id, from, vel, gravity, life, look   something flying ("shard" | "bomblet" |
--                    "charge"), ended by Career/Arsenal's own "CareerEnergy" "shotEnd"
--   "burst", at, radius              a shard's burst (Career/Arsenal's `burst` sends it)
-- A bomblet's and a charge's blast are the plasma grenade's own ("CareerEnergy" "plasma").
-- The Tesla gun's arcs are client Career/ArsenalTesla's (lightning is drawn there):
--   "forks", froms, tos, hits, muzzle?, grow?   arcs, one an index: hits 0 died out in the air, 1
--                    ended on the world, 2 struck something. `muzzle` and `grow`: the discharge
--                    is seen growing out of its muzzle, `grow` studs a second (TESLA_GROW)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Split = {}

local SPECS: { [string]: any }? = Shared.ArsenalSplits
local PUSH = 0.5 -- of its parent's knock (Force, Lift): a fragment shoves half as hard
local OFF = 0.06 -- studs off the surface a beam leaves from
local SCALED = { "Damage", "HeadDamage", "CarDamage", "StunHit", "SelfShare" } -- (× the spec's Share)
local WINDOW_TAG = "CareerWindow" -- (lightning goes through a pane and leaves it whole)
local CAR_TAGS = { "CareerPoliceCar", "FreeCar" } -- the cars an arc may jump to
local CAR_HALF = 4 -- studs from a car's middle to its side, about: how near it is, and how far to reach
local TOUCH_SLACK = 1.5 -- studs over the gun's Touch that a struck thing may sit off a bolt's drawn path

-- Career/Arsenal's own, handed over once (Split.bind): game() the server's parts, named, used,
-- heist, launch, burst, goOff, blast, and for the Tesla gun shock (its shockOne), walled, nearOn,
-- targets, bodies.
local K: any = nil
local rng = Random.new()
local frags: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

function Split.bind(k: any)
	K = k
end

-- `row`'s numbers here: nil with the switch off, for a gun that doesn't break up, or a fragment.
local function specOf(row: any): any?
	if not SPECS or not K or row.Fragment then
		return nil
	end
	return SPECS[row.Id]
end

-- The row a fragment of `row`'s lands as: the parent's, smaller.
local function fragOf(row: any, spec: any): any
	local f = frags[row]
	if f then
		return f
	end
	f = table.clone(row)
	f.Fragment = true
	f.Share = spec.Share or 1
	for _, key in SCALED do
		if type(row[key]) == "number" then
			f[key] = row[key] * f.Share
		end
	end
	for _, key in { "Force", "Lift" } do
		if type(row[key]) == "number" then
			f[key] = row[key] * PUSH
		end
	end
	if spec.Burst then
		-- (A shard: a burst that much as wide, heard that much as far.)
		f.Burst = row.Burst * spec.Burst
		f.BurstNoise = (row.BurstNoise or 0) * spec.Burst
	end
	if spec.Radius then
		-- (A bomblet: its own small blast, nothing at its rim, and no fire after it: FireLife 0
		-- is a fire that's out before it's lit.)
		f.BlastRadius = spec.Radius
		f.BlastCentre = spec.Centre
		f.BlastEdge = 0
		f.FireLife = 0
	end
	frags[row] = f
	return f
end

-- Beams ----------------------------------------------------------------------------------------------

local function newBatch(): any
	return { froms = {}, tos = {}, hits = {}, hues = {} }
end

local function send(b: any)
	if #b.froms > 0 then
		Net.Event:FireAllClients("CareerArsenal", "rays", b.froms, b.tos, b.hits, b.hues)
	end
end

-- What landed at `hit` going `dir` breaks into the spec's Beams, added to `b`: each leaves the spot
-- up to Fan degrees off the reflection, Reach studs or to the first thing, a round of the
-- fragment's row.
local function beams(b: any, player: Player, row: any, spec: any, hit: any, dir: Vector3, live: boolean, hue: number)
	local Gun = K.game().Gun
	local f = fragOf(row, spec)
	local n: Vector3 = hit.normal
	if typeof(n) ~= "Vector3" or n.Magnitude < 0.5 then
		n = -dir
	end
	local out = dir - 2 * dir:Dot(n) * n
	out = if out.Magnitude > 0.01 then out.Unit else n
	local start = hit.position + n * OFF
	-- (Not again on what the bolt just struck: an arm of the same body, the same car's far side.)
	local skip: { Instance } = {}
	local who = hit.who
	if hit.kind == "Player" and typeof(who) == "Instance" and who:IsA("Player") then
		if who.Character then
			table.insert(skip, who.Character)
		end
	elseif typeof(who) == "Instance" then
		-- (Also a town brawl's stand-in or turret: "Player" to a round, a model all the same.)
		table.insert(skip, who)
	end
	for _ = 1, spec.Beams do
		local way = Gun.spread(out, spec.Fan)
		local lift = way:Dot(n)
		if lift < 0.1 then
			way = (way + n * (0.12 - lift)).Unit -- (never back into what it came off)
		end
		local fhit = Gun.cast(player, start, way * spec.Reach, { ignore = skip })
		local what = K.named(f, Gun.resolve, player, f, fhit, way, start, live, true)
		local landed = fhit ~= nil and what ~= nil and what ~= "World" and what ~= "Miss"
		K.used(row.Id .. " fragments")
		if landed then
			K.used(row.Id .. " fragments on something")
		end
		table.insert(b.froms, start)
		table.insert(b.tos, if fhit then fhit.position else start + way * spec.Reach)
		table.insert(b.hits, if landed then 2 elseif fhit then 1 else 0)
		table.insert(b.hues, hue)
	end
end

-- A laser gun's bolt, the `i`th of its tick, landed at `hit` (nil: it reached nothing) going `dir`.
function Split.laser(player: Player, row: any, i: number, hit: any, dir: Vector3, live: boolean)
	local spec = specOf(row)
	if not spec or not hit or (spec.PerTick and i > spec.PerTick) then
		return
	end
	local b = newBatch()
	beams(b, player, row, spec, hit, dir, live, 0)
	send(b)
end

-- A shot's worth of beams (the prism laser's rays): Split.batch, Split.ray for each ray that
-- landed, Split.send. nil with the switch off, and the other two do nothing with nil.
function Split.batch(row: any): any?
	return if specOf(row) then newBatch() else nil
end

function Split.ray(b: any?, player: Player, row: any, hit: any, dir: Vector3, live: boolean, hue: number)
	local spec = if b then specOf(row) else nil
	if not b or not spec or not hit then
		return
	end
	beams(b, player, row, spec, hit, dir, live, hue)
end

function Split.send(b: any?)
	if b then
		send(b)
	end
end

-- Things that fly ------------------------------------------------------------------------------------

-- Two unit vectors square to `axis` and to each other.
local function square(axis: Vector3): (Vector3, Vector3)
	local side = axis:Cross(Vector3.yAxis)
	if side.Magnitude < 0.05 then
		side = axis:Cross(Vector3.xAxis)
	end
	side = side.Unit
	return side, axis:Cross(side).Unit
end

-- A caster bolt burst at `at` (`hit`: what it struck, nil for the end of its flight; `dir` the way
-- it was going): Shards shards leave, spread round the way out of what it struck (the way it was
-- going, in the air), Cone degrees off it and a little up, and each bursts as a bolt does at the
-- first thing it meets or ReachMin to ReachMax studs on.
function Split.shards(player: Player, row: any, at: Vector3, hit: any, dir: Vector3, live: boolean)
	local spec = specOf(row)
	if not spec then
		return
	end
	local f = fragOf(row, spec)
	local axis: Vector3 = if hit
			and typeof(hit.normal) == "Vector3"
			and hit.normal.Magnitude > 0.5
		then hit.normal
		else dir
	local side, other = square(axis)
	local turn = rng:NextNumber(0, math.pi * 2)
	for i = 1, spec.Shards do
		local a = turn + i / spec.Shards * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local tilt = math.rad(spec.Cone + rng:NextNumber(-8, 8))
		local way = axis * math.cos(tilt) + (side * math.cos(a) + other * math.sin(a)) * math.sin(tilt)
		way = (way + Vector3.yAxis * spec.Up).Unit
		if hit and way:Dot(axis) < 0.1 then
			way = (way + axis * 0.3).Unit -- (out of what it struck, not along it)
		end
		local reach = rng:NextNumber(spec.ReachMin, spec.ReachMax)
		K.launch(player, f, at + way * 0.4, way * spec.Speed, {
			life = reach / spec.Speed,
			gravity = spec.Fall,
			look = "shard",
			channel = "CareerArsenal",
			onEnd = function(pos: Vector3, fhit: any, heading: Vector3)
				K.burst(player, f, pos, fhit, heading, live and K.heist())
			end,
		})
	end
	K.used("caster shards", spec.Shards)
end

-- `n` things thrown out from `from` in a ring, each to come down `out` (± `spread`) studs away
-- after `airMin` to `airMax` seconds falling at `fall`: `land(pos, hit)` where each ends.
local function ring(
	player: Player,
	row: any,
	from: Vector3,
	n: number,
	spec: any,
	look: string,
	land: (Vector3, any) -> ()
)
	local turn = rng:NextNumber(0, math.pi * 2)
	for i = 1, n do
		local a = turn + i / n * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local out = spec.Out + rng:NextNumber(-spec.OutSpread, spec.OutSpread)
		local air = rng:NextNumber(spec.AirMin, spec.AirMax)
		-- (Up at half its fall's worth of the time in the air: back at the height it left at as
		-- it gets there.)
		local vel = Vector3.new(math.cos(a), 0, math.sin(a)) * (out / air) + Vector3.new(0, 0.5 * spec.Fall * air, 0)
		K.launch(player, row, from, vel, {
			life = air + 1.2,
			gravity = spec.Fall,
			look = look,
			channel = "CareerArsenal",
			onEnd = land,
		})
	end
end

-- The plasma bomb went off at `pos`: Bomblets bomblets arc out to Out studs and each goes off as
-- the bomb does (Career/Arsenal's goOff), smaller.
function Split.bomblets(player: Player, row: any, pos: Vector3, live: boolean)
	local spec = specOf(row)
	if not spec then
		return
	end
	local f = fragOf(row, spec)
	ring(player, f, pos + Vector3.new(0, 1, 0), spec.Bomblets, spec, "bomblet", function(at: Vector3, hit: any)
		K.goOff(player, f, at + Vector3.new(0, 0.6, 0), hit, live and K.heist())
	end)
	K.used("plasma bomblets", spec.Bomblets)
end

-- The plasma grenade went off at `pos`: Charges small charges are thrown out and each goes off as
-- the grenade does (Career/Arsenal's plasmaBlast), Scale the size.
function Split.charges(player: Player, pos: Vector3)
	local spec = if SPECS and K then SPECS.PlasmaGrenade else nil
	if not spec then
		return
	end
	local row = { Id = "PlasmaGrenade", Fragment = true }
	ring(player, row, pos + Vector3.new(0, 1, 0), spec.Charges, spec, "charge", function(at: Vector3)
		if K.heist() then
			K.used("plasma charges gone off")
			K.blast(player, at + Vector3.new(0, 0.4, 0), spec.Scale)
		end
	end)
	K.used("plasma charges", spec.Charges)
end

-- The Tesla gun --------------------------------------------------------------------------------------

local function throughPanes(part: BasePart): boolean
	return CollectionService:HasTag(part, WINDOW_TAG)
end

-- Any way out from a spot: all round, level to well up.
local function anyWay(): Vector3
	local a = rng:NextNumber(0, math.pi * 2)
	local y = rng:NextNumber(-0.15, 0.7)
	local r = math.sqrt(1 - y * y)
	return Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
end

-- A discharge's bolts fork. `bolts`: Career/Arsenal's `tesla`'s, each its corners, the gun's own
-- first (a wild one's side bolts, after them, don't fork); `list` what it could strike (its
-- targets()), `struck` what it has, added to here; `skip` the bodies a cast passes through.
-- Each bolt forks at the first thing it struck that no other bolt forks at, or with none where it
-- ended, into the spec's Arcs: an arc goes to the nearest thing within Reach that the discharge
-- hasn't struck and no wall hides, and strikes it through the gun's own shockOne (a car: its own
-- carHit) on the fragment's row; with nothing left in reach it flies off any way, Reach studs at
-- the most, and strikes only a car that's in its way.
function Split.forks(
	player: Player,
	row: any,
	bolts: { { Vector3 } },
	list: { any },
	struck: { [Instance]: boolean },
	skip: { Instance },
	live: boolean,
	muzzle: Vector3?,
	grow: number?
)
	local spec = specOf(row)
	if not spec or not spec.Arcs then
		return
	end
	local Gun = K.game().Gun
	local f = fragOf(row, spec)
	local opts = { ignore = skip, glass = throughPanes }
	local cars: { any } = {}
	if live then
		for _, tag in CAR_TAGS do
			for _, m in CollectionService:GetTagged(tag) do
				if m:IsA("Model") and m:IsDescendantOf(workspace) then
					table.insert(cars, { model = m, at = m:GetPivot().Position })
				end
			end
		end
	end
	local froms, tos, hits = {}, {}, {}
	local forked: { [Instance]: boolean } = {}
	local landed = 0
	for i = 1, math.min(row.Bolts, #bolts) do
		local points = bolts[i]
		local n = #points
		if n < 2 then
			continue
		end
		-- Where it forks: the first thing along it that the discharge struck, or its end (a little
		-- back along it: off the wall it ended on).
		local origin: Vector3? = nil
		for j = 1, n - 1 do
			local best, bestAlong = nil, math.huge
			for _, t in list do
				if struck[t.model] and not forked[t.model] then
					local d, on = K.nearOn(t.part.Position, points[j], points[j + 1])
					local along = (on - points[j]).Magnitude
					if d <= row.Touch + TOUCH_SLACK and along < bestAlong then
						best, bestAlong = t, along
					end
				end
			end
			if best then
				forked[best.model] = true
				origin = best.part.Position
				break
			end
		end
		if not origin then
			local back = points[n - 1] - points[n]
			origin = points[n]
				+ (if back.Magnitude > 0.05 then back.Unit * math.min(0.6, back.Magnitude) else Vector3.zero)
		end
		local from: Vector3 = origin :: Vector3
		-- What's in reach of there and not struck yet, nearest first.
		local near: { any } = {}
		for _, t in list do
			if not struck[t.model] then
				local d = (t.part.Position - from).Magnitude
				if d <= spec.Reach then
					table.insert(near, { d = d, t = t })
				end
			end
		end
		for _, car in cars do
			if not struck[car.model] and (car.at - from).Magnitude <= spec.Reach + CAR_HALF * 3 then
				local mid = car.model:GetBoundingBox().Position
				local d = (mid - from).Magnitude - CAR_HALF
				if d <= spec.Reach then
					table.insert(near, { d = d, car = car.model, mid = mid })
				end
			end
		end
		table.sort(near, function(a: any, b: any): boolean
			return a.d < b.d
		end)
		local arcs = 0
		for _, c in near do
			if arcs >= spec.Arcs then
				break
			end
			if c.t then
				local t = c.t
				local to: Vector3 = t.part.Position
				if not struck[t.model] and (c.d < 1 or not K.walled(from, to)) then
					struck[t.model] = true
					K.shock(player, f, t, from, if c.d > 0.05 then (to - from).Unit else Vector3.yAxis)
					arcs += 1
					landed += 1
					table.insert(froms, from)
					table.insert(tos, to)
					table.insert(hits, 2)
				end
			elseif not struck[c.car] then
				local way = c.mid - from
				local hit = if way.Magnitude > 0.05
					then Gun.cast(player, from, way.Unit * (spec.Reach + CAR_HALF), opts)
					else nil
				if hit and hit.kind == "Car" and not struck[hit.who] then
					struck[hit.who] = true
					Gun.carHit(hit.part, f.CarDamage, player)
					K.used("tesla arcs: cars struck")
					arcs += 1
					landed += 1
					table.insert(froms, from)
					table.insert(tos, hit.position)
					table.insert(hits, 2)
				end
			end
		end
		-- The rest: off any way, and out.
		for _ = arcs + 1, spec.Arcs do
			local reach = spec.Reach * rng:NextNumber(0.5, 1)
			local way = anyWay()
			local hit = Gun.cast(player, from, way * reach, opts)
			if hit and (hit.position - from).Magnitude < 2 then
				-- (Straight into what the bolt ended on: the other way.)
				way = Vector3.new(-way.X, way.Y, -way.Z)
				hit = Gun.cast(player, from, way * reach, opts)
			end
			local what = if hit then 1 else 0
			if live and hit and hit.kind == "Car" and not struck[hit.who] then
				struck[hit.who] = true
				Gun.carHit(hit.part, f.CarDamage, player)
				K.used("tesla arcs: cars struck")
				landed += 1
				what = 2
			end
			table.insert(froms, from)
			table.insert(tos, if hit then hit.position else from + way * reach)
			table.insert(hits, what)
		end
	end
	K.used("tesla arcs", #froms)
	if landed > 0 then
		K.used("tesla arcs on something", landed)
	end
	if #froms > 0 then
		-- (`muzzle`, `grow`: a discharge seen growing out of its muzzle, TESLA_GROW; each arc is
		-- seen as its front gets there.)
		Net.Event:FireAllClients("CareerArsenal", "forks", froms, tos, hits, muzzle, grow)
	end
end

-- Debug ------------------------------------------------------------------------------------------------
-- night career arsenal "frag <id> [target] [studs]" (Career/Arsenal's debug): one fragment of that
-- weapon's and nothing of its parent's, at `goal` (the target's middle; down `look` from `from` with
-- none): what one of them does, on its own.
function Split.debug(player: Player, row: any, from: Vector3, look: Vector3, goal: Vector3?, live: boolean): string
	if not SPECS or not K then
		return "ARSENAL_SPLIT is off"
	end
	if row.Id == "PlasmaGrenade" then
		local spec = SPECS.PlasmaGrenade
		if not spec then
			return "the plasma grenade doesn't break up"
		end
		K.blast(player, goal or (from + look * 20), spec.Scale)
		return "one plasma charge gone off"
	end
	local spec = specOf(row)
	if not spec then
		return row.Id .. " doesn't break up"
	end
	local f = fragOf(row, spec)
	if spec.Beams then
		local Gun = K.game().Gun
		local fhit = Gun.cast(player, from, look * spec.Reach)
		local what = K.named(f, Gun.resolve, player, f, fhit, look, from, live, true)
		Net.Event:FireAllClients(
			"CareerArsenal",
			"rays",
			{ from },
			{ if fhit then fhit.position else from + look * spec.Reach },
			{ if fhit and what ~= "World" then 2 elseif fhit then 1 else 0 },
			{ 0 }
		)
		return string.format("one %s beam: %s", row.Id, tostring(what))
	elseif spec.Shards then
		K.burst(player, f, goal or (from + look * 12), nil, look, live)
		return "one caster shard burst"
	elseif spec.Bomblets then
		K.goOff(player, f, goal or (from + look * 30), nil, live)
		return "one bomblet gone off"
	elseif spec.Arcs then
		-- (One arc from in front of you to whatever's nearest `goal`: one of the gun's targets
		-- within 4 studs of it, or a car on the way to it.)
		local at = from + look * 2
		local to = goal or (from + look * spec.Reach)
		local best, bestD = nil, 4
		for _, t in if live then K.targets() else {} do
			local d = (t.part.Position - to).Magnitude
			if d < bestD then
				best, bestD = t, d
			end
		end
		local what = "nothing"
		if best then
			to = best.part.Position
			K.shock(player, f, best, at, (to - at).Unit)
			what = best.kind
		else
			local Gun = K.game().Gun
			local hit = Gun.cast(player, at, (to - at).Unit * ((to - at).Magnitude + 6), { ignore = K.bodies() })
			if hit then
				to = hit.position
				what = hit.kind
				if live and hit.kind == "Car" then
					Gun.carHit(hit.part, f.CarDamage, player)
				end
			end
		end
		Net.Event:FireAllClients("CareerArsenal", "forks", { at }, { to }, { if what == "nothing" then 0 else 2 })
		return "one tesla arc: " .. what
	end
	return row.Id .. ": nothing to show"
end

-- career arsenal numbers: what each breaks into.
function Split.describe(): string
	if not SPECS then
		return "ARSENAL_SPLIT off"
	end
	local out = {}
	for id, spec in SPECS do
		local parts = {}
		for key, value in spec do
			table.insert(parts, key .. " " .. string.format("%g", value))
		end
		table.sort(parts)
		table.insert(out, id .. ": " .. table.concat(parts, ", "))
	end
	table.sort(out)
	return "split · " .. table.concat(out, " · ")
end

return Split
