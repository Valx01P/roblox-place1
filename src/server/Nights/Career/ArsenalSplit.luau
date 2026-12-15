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
--                    that spot about the bolt's reflection off it (Split.laser)
--   the prism laser  each ray, or the whole beam landing short of its break, breaks the same way
--                    (Split.batch, Split.ray, Split.send: a shot's worth drawn at once)
--   the plasma caster   a bolt's burst throws shards out and a little up: each flies a short way
--                    and bursts small (Split.shards)
--   the plasma bomb launcher   the bomb's blast throws a ring of bomblets that arc out and go off
--                    as smaller green blasts, no fire after them (Split.bomblets)
--   the plasma grenade   its blast throws a few small charges that go off as they land
--                    (Split.charges)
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

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Split = {}

local SPECS: { [string]: any }? = Shared.ArsenalSplits
local PUSH = 0.5 -- of its parent's knock (Force, Lift): a fragment shoves half as hard
local OFF = 0.06 -- studs off the surface a beam leaves from
local SCALED = { "Damage", "HeadDamage", "CarDamage", "StunHit", "SelfShare" } -- (× the spec's Share)

-- Career/Arsenal's own, handed over once (Split.bind): game() the server's parts, named, used,
-- heist, launch, burst, goOff, blast.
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
	if hit.kind == "Player" then
		if who.Character then
			table.insert(skip, who.Character)
		end
	elseif typeof(who) == "Instance" then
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
