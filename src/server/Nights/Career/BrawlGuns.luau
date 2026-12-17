-- ModuleScript → Server.Nights.Career.BrawlGuns
-- The town brawl's own guns (the switch, the rows and every number: Shared.CareerBrawlGuns;
-- 2026-12-16, the owner: "add some more guns in brawl mode only ... which would make air battles
-- between pvp players more fun", and "the goal of these new weapons is high fire rate, and spread
-- so they are actually feasible in a fast moving air battle"). Listed in Career's PARTS only
-- while that switch and the brawl are on, after Career/Brawl.
--
-- Whose they are. A fighter has all five for exactly as long as Career/Brawl has them enrolled:
-- this follows the player's "Brawl" attribute (Brawl's own loan sets it last and clears it first)
-- and sets or clears each "Gear_<Id>" with it. Nothing else ever sets those: the rows aren't in
-- Config.Gear, so no store sells one, no save holds one (server/Data writes Config.Gear's), and
-- a tester isn't handed one. In the hand: a model from Career/BrawlGunLooks, built when the
-- attribute comes and destroyed when it goes; a still copy of each in ReplicatedStorage.ItemModels
-- is the hotbar square's picture.
--
-- What a shot does (server/Gun.use has checked the click, its cooldown and its spin-up, then
-- calls the row's hook, Gun.arsenalFor by its Arsenal word). Nothing happens with no brawl on.
-- Every hit is Career/Brawl's, with the shooter named: Brawl.shot (a round, through Gun.resolve),
-- Brawl.hit (a nova's bolt, a seeker's arc, the napalm's fire) or Brawl.splash (a shell's or an
-- orb's burst), over Brawl.rivals: so none of them can reach its owner, and Brawl's rules (the
-- shield, a dodge, a fallen fighter) hold for all of them. They hurt fighters only: a burst does
-- nothing to a house or a car.
--   the flak cannon     a shell stepped along its line on Heartbeat; it bursts at its nearest
--                       point to a rival within Fuse studs, on what it strikes, or at its time
--   the scatter gun     Pellets rounds a click, each cast and landed as any gun's round
--   the nova            Bolts lines over the whole sphere, each cast once against the walls when
--                       it's fired; the front is stepped out along them, striking a rival once
--   the seeker          an orb stepped as the shell is, turned after a rival; its burst arcs on
--   the napalm minigun  rounds as the scatter gun's; one that lands on a rival sets them alight
--                       (the brawl's own "Fire" every quarter second for Burn seconds), one that
--                       lands on the world may leave a patch of fire there that burns any rival
--                       in it the same way. A patch is three numbers here and nothing in the
--                       place: the clients draw it. Few of them: the row's Patches a fighter.
--                       With Shared's NAPALM_MG_BLASTS (2026-12-17, the owner: "the napalm minigun
--                       should shoot out blasts the size of the regular napalm gun, it's basically
--                       a full auto napalm") every round is a blast of the launcher's size
--                       instead: it goes off where it lands, or beside the first rival it passes
--                       within the row's Fuse of, and takes its share off every rival within the
--                       launcher's burst radius (not through a wall), each of them alight; the
--                       fire it leaves is as wide as the launcher's patch.
--   the super laser     (Shared's BRAWL_SUPER_LASER, 2026-12-17, the owner: "one huge continous
--                       laser blast while you hold your click") one beam a shooter, on for as long
--                       as the held button's clicks keep coming (server/Gun.use has checked each)
--                       and off the moment the client says the button's up. Its line is the
--                       server's own: from where the server has their head, towards the point the
--                       client says the beam is aimed through (a direction and nothing more: no
--                       origin of the client's is used), to the first thing it can't shine through.
--                       On its own clock, the row's Tick: Hit.BrawlLaser off every rival whose body
--                       is within the row's Width of that line, with no wall between. Two player
--                       attributes say it's on and where it's pointed (Shared's LaserOn, LaserAt):
--                       every client draws the beam from those.
--   the spiral laser minigun   (Shared's BRAWL_SPIRAL_LASER, 2026-12-17, the owner: "it rotates
--                       rapidly and shoots large spiraling laser beams") the super laser's beam in
--                       everything but its shape and who's in it: on, aimed and off by the same
--                       code and the same words from its client, after server/Gun's own spin-up.
--                       Its line is the twist's middle; on its Tick, Hit.BrawlSpiral off every
--                       rival within the row's Width of one of its three strands as they are at
--                       that moment by the server's clock and as they've swept round since the last
--                       tick (Shared's spiralNear: the same shape every client draws), with no wall
--                       between the line and them. A third attribute (Shared's LaserGun) says which
--                       of the two guns a beam that's on is.
-- How far they reach (Shared's BRAWL_GUN_REACH, 2026-12-17, the owner: "stupid long range, like
-- whole map range"): the town's playable box from corner to corner, measured here off the map's
-- own Bounds whenever one is built (`measure`), set on the rows by Shared's `reach` and told to
-- the clients on GameState. A far shot is one ray, not hundreds of short ones: a round and the
-- beam always were; a nova's bolts are cast once each as before; a shell is cast once down its
-- whole way when it's fired and stepped by arithmetic after that (the rivals it passes are found
-- by their distance from each step's stretch, as they were); an orb flying straight is cast once
-- down the rest of its way and again only when it has turned (one turning after someone takes
-- its step's own short ray, as it always did).
-- What's in the air or burning is dropped at a job's start and end and whenever the brawl isn't on.
--
-- To the clients (Net.Event, kind Shared.CareerBrawlGuns.Event; client Career/BrawlGuns draws
-- them from fixed pools):
--   "flak", id, shooter?, from, velocity, life        "flakEnd", id, at
--   "scatter", shooter?, muzzle, { ends }, bodies (bit i-1: round i ended on someone)
--   "napalm", shooter?, muzzle, { ends }, bodies      (the same, the napalm minigun's)
--   "nova", shooter?, centre, turn (CFrame), lengths (a buffer: a byte a bolt, half studs; with
--           Shared's BRAWL_GUN_REACH two bytes a bolt, whole studs)
--   "spark", at                                        (a nova bolt struck someone there)
--   "seek", id, shooter?, from, way, life, target?     "seekAim", id, at, way, target?
--   "seekEnd", id, at, { where each arc went }
--   "patch", id, at, seconds (lit, or kept going)     "patchEnd", id (out before its time)
--   "alight", root, seconds                            (a fighter burning)
--   "clear"                                            (everything in the air or burning is gone)
-- (shooter nil: the debug command's stand-in shooters, drawn as somebody else's.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local BG = require(ReplicatedStorage.Shared.CareerBrawlGuns)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the clone ring: a clone's shot is fired as its own)
local Looks = require(script.Parent.BrawlGunLooks)

local BrawlGuns = {}

local ROWS: { any } = BG.Rows
local EVENT: string = BG.Event
local B: any = Shared.Brawl or {}
local ATTR: string = B.Attr or "Brawl"
local GUN_FRAME = CFrame.Angles(-math.pi / 2, 0, 0) -- (server/Gun's: the gun's frame in the hand)
local SEEK_GAP = 0.2 -- seconds between two looks for someone to turn after
local SEEK_EVERY = 44 -- ...and (Shared's BRAWL_GUN_REACH: an orb far faster) the most studs it flies between two
local AIM_AT = 120 -- studs down the aim that a shell or an orb leaves the muzzle towards
local BODY_SLACK = 1.5 -- (Career/Brawl's: a body's middle may be this far past a burst's rim)
local CAST_PASSES = 8
local FIRE = "Fire" -- (Shared.Nights.Career's Brawl.Hit: a quarter second in a rival's fire)
local FIRE_TICK = 0.25 -- seconds between two of them (Career/Brawl takes one every 0.24 at the most)
local FIRE_TOLD = 0.4 -- seconds between two words to the clients about one fighter burning
-- A patch burns whoever's middle is within its reach, flat, and no more than this far under it or
-- over it (server/Flame's own rule for its patches: someone stood on one has their middle 3 up).
local PATCH_UNDER, PATCH_OVER = 2, 6
-- The napalm launcher's own sizes, which a blast of the napalm minigun's takes (Shared's
-- NAPALM_MG_BLASTS): how far its burst reaches, and how wide the fire it leaves is.
local GLOB: any = Config.Guns.NapalmLauncher or {}
local BLAST_RADIUS: number = GLOB.GlobRadius or 5
local FIRE_RADIUS: number = (Config.Flame and Config.Flame.PatchRadius) or 3.5
local BLAST_OFF = 0.6 -- studs off what it landed on that a blast's middle is (server/Flame's, for a glob)
-- The super laser (Shared's BRAWL_SUPER_LASER).
local AIM_OLD = 0.4 -- seconds a client's word of where its beam is pointed holds; then it's down the last click's look
local AIM_GAP = 0.03 -- ...and the least between two of them that are listened to
local AIM_NEAR = 4 -- studs: a point nearer the head than this gives no direction (the look, then)
local BEAM_BACK = 0.6 -- studs short of the beam's end that the look for a wall to a rival starts
local TURRETS = "BrawlTurrets" -- (the folder Career/Turrets stands them in: a beam goes through one, as through a body)

local Game: any = nil
local inited = false
local rng = Random.new()
local job = 0 -- (a job's start and end drop whatever's still in the air)
local seq = 0
local tips: { [string]: Vector3 } = {} -- (a gun's muzzle in its own frame: BrawlGunLooks')
local spheres: { [number]: { Vector3 } } = {}
-- What's in the air, stepped while there's any.
local shells: { [number]: any } = {} -- id → { by, row, pos, vel, die, job }
local orbs: { [number]: any } = {} -- id → { by, as, row, pos, dir, die, target, seekAt, job }
local novas: { [number]: any } = {} -- id → { by, row, centre, dirs, lens, t0, reached, struck, job }
-- The napalm's fire: the patches (oldest first) and who's alight (by Career/Brawl's key for them).
local patches: { any } = {} -- { id, by, as, at, reach, untilT }
local burns: { [any]: any } = {} -- who → { by, root, untilT, nextAt, told }
local patchAt: { [any]: number } = {} -- shooter → when they may next light a new one
local fireAt = 0 -- (when the patches next burn whoever's in them)
-- The super laser's beams: who one's fired as → { by, as, row, from, look, at?, atT, since, last,
-- nextAt, landAt, job, ticks, hits, dealt, len, stop, on, touched }.
local lasers: { [any]: any } = {}
local shone: { Instance } = {} -- (what a beam has shone through lately: its casts skip them at once)
local lastLaser: any = nil -- (the debug command's: the last beam that went off)
local stepConn: RBXScriptConnection? = nil
local storm = 0 -- (the debug command's run: a new one, or `stop`, ends the last)
local lastTrial: any = nil
local lastBlast: any = nil -- (the debug command's: the napalm minigun's last blast)
local tally: { [string]: number } = {}
-- (The debug command's: the farthest each gun's shot has ended from where it left, and the farthest
-- it has caught someone; and `tight`: its `fire` with no spread at all, to try a reach.)
local farthest: { [string]: number } = {}
local tight = false
-- (...and what all this costs the server: the seconds spent in `step` and in each gun's shot.)
local cost: { [string]: number } = {}

-- Helpers ----------------------------------------------------------------------------------------------

local function used(what: string, n: number?)
	tally[what] = (tally[what] or 0) + (n or 1)
end

local function went(id: string, what: string, studs: number)
	local key = id .. " " .. what
	if studs > (farthest[key] or 0) then
		farthest[key] = studs
	end
end

-- Career/Brawl while a brawl is on.
local function brawl(): any?
	local Br = Game and Game.Brawl
	return if Br and Br.on() then Br else nil
end

-- The world alone: not a fighter, a creature or the fire.
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
wallParams.IgnoreWater = true

local function refreshWalls()
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local Br = brawl()
	if Br then
		for _, r in Br.rivals(nil) do
			table.insert(skip, r.model)
		end
	end
	for _, name in { "Minions", "Flames" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	wallParams.FilterDescendantsInstances = skip
end

-- Something solid between `a` and `b` (refreshWalls first).
local function walled(a: Vector3, b: Vector3): boolean
	local d = b - a
	if d.Magnitude < 0.5 then
		return false
	end
	return workspace:Raycast(a, d * 0.95, wallParams) ~= nil
end

-- Where the gun's muzzle is as the clients hold it: the eyes at `from`, down `look`.
local function muzzleOf(row: any, from: Vector3, look: Vector3): Vector3
	local up = if math.abs(look.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local held = CFrame.lookAt(from, from + look, up) * (BG.Holds[row.HoldAs] or BG.Holds.Rifle)
	if row.HoldNudge then
		held *= CFrame.new(row.HoldNudge)
	end
	return held:PointToWorldSpace(tips[row.Id] or Vector3.new(0, 0.2, -2))
end

-- ...where something that flies leaves from (that muzzle; the eyes when there's a wall between
-- the two: the barrel's through it), and its way: at what the aim's on, AIM_AT studs out.
local function leave(row: any, from: Vector3, look: Vector3): (Vector3, Vector3)
	local at = muzzleOf(row, from, look)
	refreshWalls()
	if walled(from, at) then
		return from, look
	end
	return at, (from + look * (row.AimAt or AIM_AT) - at).Unit
end

-- Who an event names as the shooter: the player; nil for the debug command's stand-in shooters.
local function shown(as: any): Player?
	return if typeof(as) == "Instance" then as else nil
end

local step: (dt: number) -> ()

local function arm()
	if not stepConn then
		stepConn = RunService.Heartbeat:Connect(function(dt)
			step(dt)
		end)
	end
end

-- Everything in the air or burning gone, here and on every client.
local function drop()
	job += 1
	storm += 1
	local any = next(shells) ~= nil or next(orbs) ~= nil or next(novas) ~= nil or next(burns) ~= nil or #patches > 0
	for _, b in lasers do
		local p = if typeof(b.as) == "Instance" then b.as else nil
		if p and p.Parent then
			p:SetAttribute(BG.LaserOn, nil)
			p:SetAttribute(BG.LaserAt, nil)
			p:SetAttribute(BG.LaserGun, nil)
		end
	end
	table.clear(lasers)
	table.clear(shone)
	table.clear(shells)
	table.clear(orbs)
	table.clear(novas)
	table.clear(patches)
	table.clear(burns)
	table.clear(patchAt)
	if stepConn then
		stepConn:Disconnect()
		stepConn = nil
	end
	if any then
		Net.Event:FireAllClients(EVENT, "clear")
	end
end

-- The first rival a thing of `by`'s going from `a` to `b` passes within `fuse` studs of: where on
-- its way it's nearest them. One behind where it started isn't its to find (it's going away from
-- them). `last`: this is the end of its way (a wall, its time), so the end counts; before that a
-- rival nearest at the far end is still ahead, and is left for the next step.
local function fused(Br: any, by: Player, a: Vector3, b: Vector3, fuse: number, last: boolean): Vector3?
	local ab = b - a
	local len2 = ab:Dot(ab)
	if len2 < 0.0001 then
		return nil
	end
	local best: Vector3? = nil
	local bestK = math.huge
	for _, r in Br.rivals(by) do
		local k = (r.root.Position - a):Dot(ab) / len2
		if k >= 0 and (k < 1 or last) and k < bestK then
			local at = a + ab * math.min(k, 1)
			if (r.root.Position - at).Magnitude <= fuse then
				best, bestK = at, k
			end
		end
	end
	return best
end

-- Rounds (the scatter gun's, the napalm minigun's): `n` of them, each up to the row's Spread off
-- `look`, cast and landed as any gun's (server/Gun's cast and resolve: on a rival it's
-- Career/Brawl's shot, by the row's id). Returns where each ended and which ended on someone (bit
-- i-1); `landed(hit)` is told of every one that ended on anything.
local function rounds(
	player: Player,
	row: any,
	from: Vector3,
	look: Vector3,
	inRound: boolean,
	n: number,
	landed: ((hit: any) -> ())?
): ({ Vector3 }, number)
	local Gun = Game.Gun
	local ends = table.create(n)
	local bodies = 0
	for i = 1, n do
		local dir = Gun.spread(look, if tight then 0 else row.Spread)
		local hit = Gun.cast(player, from, dir * row.Range)
		Gun.resolve(player, row, hit, dir, from, inRound, true)
		ends[i] = if hit then hit.position else from + dir * row.Range
		went(row.Id, "ended", (ends[i] - from).Magnitude)
		if hit and hit.kind == "Player" then
			went(row.Id, "caught", (ends[i] - from).Magnitude)
		end
		if hit and hit.kind ~= "World" and hit.kind ~= "Car" then
			bodies += bit32.lshift(1, i - 1)
		end
		if hit and landed then
			landed(hit)
		end
	end
	return ends, bodies
end

-- The flak cannon ------------------------------------------------------------------------------------

local function flakEnd(id: number, s: any, at: Vector3, beside: boolean?)
	shells[id] = nil
	used("flak bursts")
	went(s.row.Id, "ended", (at - s.start).Magnitude)
	if beside then
		went(s.row.Id, "caught", (at - s.start).Magnitude)
	end
	Net.Event:FireAllClients(EVENT, "flakEnd", id, at)
	local Br = brawl()
	if Br then
		Br.splash(s.by, s.row.Id, at, s.row.Radius)
	end
end

local function flak(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	local start, way = leave(row, from, look)
	way = Game.Gun.spread(way, if tight then 0 else row.Spread or 0)
	seq += 1
	local shell: any = {
		by = player,
		row = row,
		start = start,
		pos = start,
		vel = way * row.Speed,
		die = os.clock() + row.Life,
		job = job,
	}
	if row.Far then
		-- (Shared's BRAWL_GUN_REACH: one ray down its whole way now, to the first wall: `left`
		-- studs. From here on it's stepped by arithmetic. `leave` has just refreshed the walls.)
		local r = workspace:Raycast(start, way * row.Range, wallParams)
		shell.dir = way
		shell.left = if r then (r.Position - start).Magnitude else row.Range
		used("flak rays")
	end
	shells[seq] = shell
	Clones.mark(shell)
	used("flak shells")
	Net.Event:FireAllClients(EVENT, "flak", seq, shown(as), start, way * row.Speed, row.Life)
	arm()
end

-- The scatter gun ------------------------------------------------------------------------------------

local function scatter(player: Player, row: any, from: Vector3, look: Vector3, inRound: boolean, n: number, as: any)
	local ends, bodies = rounds(player, row, from, look, inRound, n, nil)
	used("scatter rounds", n)
	Net.Event:FireAllClients(EVENT, "scatter", shown(as), muzzleOf(row, from, look), ends, bodies)
end

-- The napalm minigun ---------------------------------------------------------------------------------

-- The fighter `hit` (server/Gun.cast's, on a player) landed on, as Career/Brawl lists `by`'s rivals.
local function rivalOf(Br: any, by: Player, hit: any): any?
	for _, r in Br.rivals(by) do
		if
			r.who == hit.who
			or r.model == hit.who
			or (typeof(hit.part) == "Instance" and hit.part:IsDescendantOf(r.model))
		then
			return r
		end
	end
	return nil
end

-- A round of `by`'s landed on rival `r`: alight for the row's Burn seconds from now.
local function alight(by: Player, row: any, r: any)
	local now = os.clock()
	local b = burns[r.who]
	if not b then
		b = { nextAt = now + FIRE_TICK, told = -10 }
		burns[r.who] = b
	end
	b.by = by
	b.root = r.root
	b.untilT = now + row.Burn
	if now - b.told >= FIRE_TOLD then
		b.told = now
		Net.Event:FireAllClients(EVENT, "alight", r.root, row.Burn)
	end
	arm()
end

-- A round of `by`'s landed on the world at `at`: a patch of fire there, by the row's rules (one
-- new one every PatchGap, none within PatchApart of another of theirs, Patches at once).
local function stick(by: Player, as: any, row: any, at: Vector3, reach: number?)
	local now = os.clock()
	if now < (patchAt[as] or 0) then
		return
	end
	patchAt[as] = now + row.PatchGap
	local mine = 0
	local oldest: any = nil
	for _, p in patches do
		if p.as == as then
			if (p.at - at).Magnitude < row.PatchApart then
				p.untilT = now + row.PatchLife -- (that one's kept going)
				Net.Event:FireAllClients(EVENT, "patch", p.id, p.at, row.PatchLife)
				return
			end
			mine += 1
			oldest = oldest or p
		end
	end
	if oldest and mine >= row.Patches then
		table.remove(patches, table.find(patches, oldest) :: number)
		Net.Event:FireAllClients(EVENT, "patchEnd", oldest.id)
	end
	seq += 1
	table.insert(patches, {
		id = seq,
		by = by,
		as = as,
		at = at,
		reach = reach or row.PatchRadius,
		untilT = now + row.PatchLife,
	})
	used("napalm patches")
	Net.Event:FireAllClients(EVENT, "patch", seq, at, row.PatchLife)
	arm()
end

-- A blast of `by`'s napalm minigun went off at `at` (Shared's NAPALM_MG_BLASTS): the row's share
-- off the fighter it landed on (`direct`: their Brawl.rivals `who`) and off every rival within
-- the launcher's burst radius of it, less towards the rim (the row's BlastRim there), not through
-- a wall; each of them alight. How many it caught.
local function blast(Br: any, by: Player, row: any, at: Vector3, direct: any?): number
	refreshWalls()
	local caught = 0
	local who: { string } = {}
	for _, r in Br.rivals(by) do
		local d = (r.root.Position - at).Magnitude
		local square = direct ~= nil and r.who == direct
		if square or (d <= BLAST_RADIUS + BODY_SLACK and not (d > 2.5 and walled(at, r.root.Position))) then
			local k = if square then 0 else math.clamp(d / BLAST_RADIUS, 0, 1)
			local share = 1 + ((row.BlastRim or 1) - 1) * k
			caught += 1
			used("napalm blasts on someone")
			Br.hit(by, r.who, row.Id, share)
			alight(by, row, r)
			if #who < 6 then
				table.insert(who, string.format("%s %.1f studs off, %.0f%% of a blast", r.model.Name, d, share * 100))
			end
		end
	end
	lastBlast = { at = at, t = os.clock(), caught = caught, who = who, direct = direct ~= nil }
	return caught
end

-- NAPALM_MG_BLASTS: `n` blasts, each up to the row's Spread off `look`, straight to the first
-- thing in the way. Where each went off: on what it struck, or beside the first rival its line
-- passed within the row's Fuse of.
local function napalmBlasts(
	Br: any,
	player: Player,
	row: any,
	from: Vector3,
	look: Vector3,
	inRound: boolean,
	n: number,
	as: any
)
	local Gun = Game.Gun
	local ends = table.create(n)
	for i = 1, n do
		local dir = Gun.spread(look, if tight then 0 else row.Spread)
		local hit = Gun.cast(player, from, dir * row.Range)
		local stop = if hit then hit.position else from + dir * row.Range
		local direct: any = nil
		if hit and hit.kind == "Player" then
			local r = rivalOf(Br, player, hit)
			direct = r and r.who
		end
		local at: Vector3? = nil
		local near = if direct == nil and (row.Fuse or 0) > 0
			then fused(Br, player, from, stop, row.Fuse, true)
			else nil
		if direct ~= nil then
			at = stop
		elseif near then
			at = near -- (in the air, beside them: it never got to what was behind)
		elseif hit then
			-- (What a round does to anything that isn't a fighter is as it was: a car, a turret.)
			Gun.resolve(player, row, hit, dir, from, inRound, true)
			at = stop + hit.normal * BLAST_OFF
			if hit.kind == "World" then
				stick(player, as, row, hit.position, FIRE_RADIUS)
			end
		end
		if at then
			used("napalm blasts")
			if blast(Br, player, row, at, direct) > 0 then
				went(row.Id, "caught", (at - from).Magnitude)
			end
		end
		ends[i] = at or stop
		went(row.Id, "ended", (ends[i] - from).Magnitude)
	end
	used("napalm rounds", n)
	Net.Event:FireAllClients(EVENT, "napalm", shown(as), muzzleOf(row, from, look), ends, 0)
end

local function napalm(player: Player, row: any, from: Vector3, look: Vector3, inRound: boolean, n: number, as: any)
	local Br = brawl()
	if not Br then
		return
	end
	if row.Blast then
		napalmBlasts(Br, player, row, from, look, inRound, n, as)
		return
	end
	local ends, bodies = rounds(player, row, from, look, inRound, n, function(hit: any)
		if hit.kind == "Player" then
			local r = rivalOf(Br, player, hit)
			if r then
				used("napalm rounds on someone")
				alight(player, row, r)
			end
		elseif hit.kind == "World" then
			stick(player, as, row, hit.position)
		end
	end)
	used("napalm rounds", n)
	Net.Event:FireAllClients(EVENT, "napalm", shown(as), muzzleOf(row, from, look), ends, bodies)
end

-- The fire's quarter second: every rival in a patch, and everyone alight.
local function burn(Br: any, now: number)
	for i = #patches, 1, -1 do
		local p = patches[i]
		if now >= p.untilT or not p.by.Parent then
			table.remove(patches, i) -- (the clients time theirs out themselves)
			continue
		end
		for _, r in Br.rivals(p.by) do
			local off = r.root.Position - p.at
			if off.Y > -PATCH_UNDER and off.Y < PATCH_OVER and off.X * off.X + off.Z * off.Z < p.reach * p.reach then
				used("napalm patch burns")
				Br.hit(p.by, r.who, FIRE)
			end
		end
	end
end

-- The nova -------------------------------------------------------------------------------------------

local function nova(player: Player, row: any, from: Vector3, as: any)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	-- (From the middle of you; a stand-in shooter's, from where it stands.)
	local centre = if shown(as) and root and root:IsA("BasePart") then root.Position else from
	local n = row.Bolts
	local lines = spheres[n]
	if not lines then
		lines = BG.sphere(n)
		spheres[n] = lines
	end
	local turn =
		CFrame.Angles(rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, math.pi * 2))
	refreshWalls()
	local dirs = table.create(n)
	local lens = table.create(n)
	local far = row.Far == true -- (Shared's BRAWL_GUN_REACH: too long for a byte of half studs)
	local sent = buffer.create(if far then n * 2 else n)
	for i, line in lines do
		local dir = turn:VectorToWorldSpace(line)
		local r = workspace:Raycast(centre, dir * row.Reach, wallParams)
		local len = if r then (r.Position - centre).Magnitude else row.Reach
		if far then
			local whole = math.clamp(math.floor(len + 0.5), 0, 65535)
			buffer.writeu16(sent, (i - 1) * 2, whole)
			lens[i] = whole
		else
			local half = math.clamp(math.floor(len * 2 + 0.5), 0, 255)
			buffer.writeu8(sent, i - 1, half)
			lens[i] = half / 2
		end
		dirs[i] = dir
		went(row.Id, "ended", lens[i])
	end
	seq += 1
	novas[seq] = {
		by = player,
		row = row,
		centre = centre,
		dirs = dirs,
		lens = lens,
		t0 = os.clock(),
		reached = 0,
		struck = {},
		job = job,
	}
	Clones.mark(novas[seq])
	used("novas")
	Net.Event:FireAllClients(EVENT, "nova", shown(as), centre, turn, sent)
	arm()
end

-- The front of nova `s` out from `r0` to `r1` studs: every rival a bolt passed within Touch of.
local function novaStep(Br: any, s: any, r0: number, r1: number)
	local row = s.row
	for _, r in Br.rivals(s.by) do
		if s.struck[r.who] then
			continue
		end
		local rel = r.root.Position - s.centre
		local d = rel.Magnitude
		if d > r1 + row.Touch or d < r0 - row.Touch then
			continue
		end
		for i, dir in s.dirs do
			local len = s.lens[i]
			if len >= r0 then
				local t = math.clamp(rel:Dot(dir), r0, math.min(r1, len))
				if (rel - dir * t).Magnitude <= row.Touch then
					s.struck[r.who] = true
					used("nova bolts on someone")
					went(row.Id, "caught", d)
					Br.hit(s.by, r.who, row.Id)
					Net.Event:FireAllClients(EVENT, "spark", r.root.Position)
					break
				end
			end
		end
	end
end

-- The seeker -----------------------------------------------------------------------------------------

-- Is `root` someone orb `o` would turn after from where it is: near enough, ahead, not behind a wall.
local function inSight(o: any, root: BasePart): boolean
	local rel = root.Position - o.pos
	local d = rel.Magnitude
	if d > o.row.Seek then
		return false
	elseif d > 1 and rel.Unit:Dot(o.dir) < math.cos(math.rad(o.row.Cone)) then
		return false
	end
	return not walled(o.pos, root.Position)
end

-- Who orb `o` turns after: the one it has while they're still in sight, else the nearest who is.
local function seek(Br: any, o: any)
	refreshWalls()
	local best: BasePart? = nil
	local bestD = math.huge
	for _, r in Br.rivals(o.by) do
		if inSight(o, r.root) then
			if r.root == o.target then
				return
			end
			local d = (r.root.Position - o.pos).Magnitude
			if d < bestD then
				best, bestD = r.root, d
			end
		end
	end
	o.target = best
end

local function seekEnd(id: number, o: any, at: Vector3)
	orbs[id] = nil
	used("seeker bursts")
	local row = o.row
	went(row.Id, "ended", (at - o.start).Magnitude)
	local arcs: { Vector3 } = {}
	local Br = brawl()
	if Br then
		refreshWalls()
		-- (Who the burst reaches, as Brawl.splash will find: they're not arced to as well.)
		local caught: { [any]: boolean } = {}
		local any = false
		for _, r in Br.rivals(o.by) do
			local d = (r.root.Position - at).Magnitude
			if d <= row.Radius + BODY_SLACK and not (d > 2.5 and walled(at, r.root.Position)) then
				caught[r.who] = true
				any = true
			end
		end
		Br.splash(o.by, row.Id, at, row.Radius)
		if any then
			used("seeker bursts on someone")
			went(row.Id, "caught", (at - o.start).Magnitude)
			local near = {}
			for _, r in Br.rivals(o.by) do
				local d = (r.root.Position - at).Magnitude
				if not caught[r.who] and d <= row.ArcReach and not walled(at, r.root.Position) then
					table.insert(near, { r = r, d = d })
				end
			end
			table.sort(near, function(a, b)
				return a.d < b.d
			end)
			for i = 1, math.min(row.Arcs, #near) do
				local r = near[i].r
				table.insert(arcs, r.root.Position)
				used("seeker arcs")
				Br.hit(o.by, r.who, row.Id .. "Arc")
			end
		end
	end
	Net.Event:FireAllClients(EVENT, "seekEnd", id, at, arcs)
end

local function seeker(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	local Br = brawl()
	if not Br then
		return
	end
	local start, way = leave(row, from, look)
	-- (No more than Live of one fighter's in the air: the oldest goes out where it is.)
	local mine: { number } = {}
	for id, o in orbs do
		if o.as == as then
			table.insert(mine, id)
		end
	end
	if #mine >= row.Live then
		table.sort(mine)
		local o = orbs[mine[1]]
		seekEnd(mine[1], o, o.pos)
	end
	seq += 1
	local o = {
		by = player,
		as = as,
		row = row,
		start = start,
		pos = start,
		dir = way,
		die = os.clock() + row.Life,
		target = nil :: BasePart?,
		seekAt = os.clock() + (if row.Far then math.min(SEEK_GAP, SEEK_EVERY / row.Speed) else SEEK_GAP),
		job = job,
	}
	orbs[seq] = o
	Clones.mark(o)
	seek(Br, o)
	used("seeker orbs")
	Net.Event:FireAllClients(EVENT, "seek", seq, shown(as), start, way, row.Life, o.target)
	arm()
end

-- The super laser -------------------------------------------------------------------------------------

-- What a beam never meets: every body (a player's, a stand-in's), a turret, the creatures, the
-- fire, and whatever one has shone through lately.
local beamParams = RaycastParams.new()
beamParams.FilterType = Enum.RaycastFilterType.Exclude
beamParams.RespectCanCollide = true
beamParams.IgnoreWater = true

local function beamSkip(Br: any)
	if #shone > 48 then
		table.clear(shone)
	end
	local skip: { Instance } = table.clone(shone)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, r in Br.rivals(nil) do
		table.insert(skip, r.model)
	end
	for _, name in { "Minions", "Flames", TURRETS } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	beamParams.FilterDescendantsInstances = skip
end

-- The beam `key` is fired as goes off (`why`, for the debug command).
local function laserOff(key: any, why: string)
	local b = lasers[key]
	if not b then
		return
	end
	lasers[key] = nil
	local p = shown(b.as)
	if p and p.Parent then
		p:SetAttribute(BG.LaserOn, nil)
		p:SetAttribute(BG.LaserAt, nil)
		p:SetAttribute(BG.LaserGun, nil)
	end
	lastLaser = {
		Gun = b.row.Id,
		Why = why,
		Seconds = math.floor((os.clock() - b.since) * 100 + 0.5) / 100,
		Ticks = b.ticks,
		Hits = b.hits,
		Dealt = b.dealt,
		Length = math.floor(b.len + 0.5),
	}
end

-- A click of a held button with the laser out (server/Gun.use's, checked): its beam comes on, or
-- stays on, pointed down `look` till its client says where exactly. (The spiral laser minigun's
-- too, Shared's BRAWL_SPIRAL_LASER: `row` says which. One beam a shooter: the other gun's goes off.)
local function laser(player: Player, row: any, from: Vector3, look: Vector3, as: any)
	local now = os.clock()
	local p = shown(as)
	local b = lasers[as]
	if b and b.row ~= row then
		laserOff(as, "the other gun's out")
		b = nil
	end
	if not b then
		b = {
			by = player,
			as = as,
			row = row,
			since = now,
			nextAt = now + row.WindUp,
			landAt = now + row.WindUp,
			atT = -10,
			job = job,
			ticks = 0,
			hits = 0,
			dealt = 0,
			len = 0,
			touched = {},
		}
		lasers[as] = b
		used(if row.Spiral then "spiral beams" else "laser beams")
		if p then
			p:SetAttribute(BG.LaserAt, from + look * row.Range)
			if BG.SpiralLaser then
				p:SetAttribute(BG.LaserGun, row.Id) -- (before LaserOn: what its clients go by)
			end
			p:SetAttribute(BG.LaserOn, workspace:GetServerTimeNow())
		end
	end
	b.last = now
	b.from = from
	b.look = look
	if p and now - b.atT > AIM_OLD then
		p:SetAttribute(BG.LaserAt, from + look * row.Range) -- (no word of its own from the client: down the look)
	end
	arm()
end

-- One tick of beam `b`, its shooter's head at `head`: the line, and everyone in it.
local function laserTick(Br: any, b: any, head: BasePart, now: number)
	local row = b.row
	-- (A player's: from where the server has their head. The debug command's stand-in shooters:
	-- from where they were put.)
	local from: Vector3 = if shown(b.as) then head.Position else b.from
	local dir: Vector3 = b.look
	if b.at and now - b.atT <= AIM_OLD then
		local to = b.at - from
		if to.Magnitude > AIM_NEAR then
			dir = to.Unit
		end
	end
	beamSkip(Br)
	-- (Fired from a moped's saddle, Career/Moped's GunSeat: the moped under them is no wall to it,
	-- as it's none to a round: server/Gun.cast.)
	local rider = head.Parent and head.Parent:FindFirstChildOfClass("Humanoid")
	local seat = rider and rider.SeatPart
	local ride = if seat and seat:GetAttribute("GunSeat") then seat:FindFirstAncestorOfClass("Model") else nil
	if ride then
		beamParams:AddToFilter(ride)
	end
	local stop, hit = BG.beamEnd(from, dir, row.Range, beamParams, row.SeeThrough, shone)
	local len = (stop - from).Magnitude
	b.ticks += 1
	b.len, b.stop, b.on = len, stop, hit and hit.Instance
	went(row.Id, "ended", len)
	table.clear(b.touched)
	local amount = (B.Hit and B.Hit[row.Id]) or 0
	-- (The spiral laser minigun's: how far round its twist is now, by the server's clock, and how
	-- far it has turned since this beam was last looked at.)
	local sp = row.Spiral
	local spin, swept = 0, 0
	if sp then
		spin = BG.spiralSpin(sp, workspace:GetServerTimeNow())
		swept = sp.Spin * math.clamp(now - (b.tickedAt or now), 0, 0.1)
		b.spin = spin
	end
	b.tickedAt = now
	for _, r in Br.rivals(b.by) do
		local off: number?, at: Vector3?
		if sp then
			off, at = BG.spiralNear(sp, from, dir, len, spin, swept, r.root.CFrame)
		else
			off, at = BG.beamNear(from, dir, len, r.root.CFrame)
		end
		if off and at and off <= row.Width then
			-- (Not through a wall: looked for from the line, a little short of where it ended.)
			local back = from + dir * math.min((at - from).Magnitude, math.max(len - BEAM_BACK, 0))
			local gap = r.root.Position - back
			local clear = true
			if gap.Magnitude > 1 then
				local _, wall = BG.beamEnd(back, gap.Unit, gap.Magnitude * 0.95, beamParams, row.SeeThrough, shone)
				clear = wall == nil
			end
			if clear then
				if Br.hit(b.by, r.who, row.Id) then
					b.hits += 1
					b.dealt += amount
					used(if sp then "spiral ticks on someone" else "laser ticks on someone")
					went(row.Id, "caught", (at - from).Magnitude)
				end
				if #b.touched < 6 then
					table.insert(
						b.touched,
						string.format(
							if sp then "%s %.1f studs off a strand's middle" else "%s %.1f studs off its line",
							r.model.Name,
							off
						)
					)
				end
			end
		end
	end
	-- What its end is on that isn't a fighter or the world (a car, a creature): as a round's would,
	-- every Land seconds. (server/Gun's own cast names it; a pane on the way is shone through here
	-- too, not broken.)
	if hit and now >= b.landAt then
		b.landAt = now + row.Land
		local Gun = Game.Gun
		local landed = Gun.cast(b.by, from, dir * (len + 1), {
			glass = function(part: BasePart): boolean
				return part.Transparency >= row.SeeThrough
			end,
		})
		if landed and landed.kind ~= "Player" and landed.kind ~= "World" then
			Gun.resolve(b.by, row, landed, dir, from, b.by:GetAttribute("Status") == "Alive", true)
			used("laser ends on a car or a creature")
		end
	end
end

-- In the air -----------------------------------------------------------------------------------------

function step(dt: number)
	local Br = brawl()
	if not Br then
		drop() -- (the brawl's over: nothing lands)
		return
	end
	local Gun = Game.Gun
	local now = os.clock()
	local air = 0
	for _ in shells do
		air += 1
	end
	for _ in orbs do
		air += 1
	end
	for _ in novas do
		air += 1
	end
	for id, s in shells do
		if s.job ~= job or not s.by.Parent then
			shells[id] = nil
			Net.Event:FireAllClients(EVENT, "flakEnd", id, s.pos)
			continue
		end
		local stop: Vector3
		local last: boolean
		if s.left then
			-- (Shared's BRAWL_GUN_REACH: no ray. Its wall was found when it was fired.)
			local go = math.min(s.row.Speed * dt, s.left)
			s.left -= go
			stop = s.pos + s.dir * go
			last = s.left <= 0.01 or now >= s.die + 0.5
		else
			local delta = s.vel * dt
			local hit = if delta.Magnitude > 0.001 then Gun.cast(s.by, s.pos, delta, { passes = CAST_PASSES }) else nil
			stop = if hit then hit.position else s.pos + delta
			last = hit ~= nil or now >= s.die
		end
		local near = fused(Br, s.by, s.pos, stop, s.row.Fuse, last)
		if near or last then
			Clones.run(s, flakEnd, id, s, near or stop, near ~= nil)
		else
			s.pos = stop
		end
	end
	for id, o in orbs do
		if o.job ~= job or not o.by.Parent then
			orbs[id] = nil
			Net.Event:FireAllClients(EVENT, "seekEnd", id, o.pos, {})
			continue
		end
		if now >= o.seekAt then
			o.seekAt = now + (if o.row.Far then math.min(SEEK_GAP, SEEK_EVERY / o.row.Speed) else SEEK_GAP)
			local was = o.target
			seek(Br, o)
			if o.target ~= was then
				Net.Event:FireAllClients(EVENT, "seekAim", id, o.pos, o.dir, o.target)
			end
		end
		local target: BasePart? = o.target
		local turning = false
		if target and target.Parent then
			local want = target.Position - o.pos
			if want.Magnitude > 0.5 then
				o.dir = BG.turn(o.dir, want.Unit, math.rad(o.row.Turn) * dt)
				turning = true
			end
		end
		local delta = o.dir * o.row.Speed * dt
		local stop: Vector3
		local last: boolean
		if o.row.Far and not turning then
			-- (Shared's BRAWL_GUN_REACH: flying straight. One ray down the rest of its way, to the
			-- first wall, kept till it next turns.)
			local go = delta.Magnitude
			if not o.clear then
				refreshWalls()
				local rest = o.row.Speed * math.max(o.die - now, 0) + go
				local r = workspace:Raycast(o.pos, o.dir * rest, wallParams)
				o.clear = if r then (r.Position - o.pos).Magnitude else math.huge
				used("seeker rays")
			end
			local struck = o.clear <= go
			go = math.min(go, o.clear)
			o.clear -= go
			stop = o.pos + o.dir * go
			last = struck or now >= o.die
		else
			o.clear = nil
			local hit = if delta.Magnitude > 0.001 then Gun.cast(o.by, o.pos, delta, { passes = CAST_PASSES }) else nil
			if o.row.Far then
				used("seeker rays")
			end
			stop = if hit then hit.position else o.pos + delta
			last = hit ~= nil or now >= o.die
		end
		local near = fused(Br, o.by, o.pos, stop, o.row.Fuse, last)
		if near or last then
			Clones.run(o, seekEnd, id, o, near or stop)
		else
			o.pos = stop
		end
	end
	for id, s in novas do
		if s.job ~= job or not s.by.Parent then
			novas[id] = nil
			continue
		end
		local r1 = math.min((now - s.t0) * s.row.Speed, s.row.Reach)
		Clones.run(s, novaStep, Br, s, s.reached, r1)
		s.reached = r1
		if r1 >= s.row.Reach then
			novas[id] = nil
		end
	end
	for who, b in burns do
		if now >= b.untilT or not b.root.Parent or not b.by.Parent then
			burns[who] = nil
		elseif now >= b.nextAt then
			b.nextAt = now + FIRE_TICK
			used("napalm burns")
			Br.hit(b.by, who, FIRE)
		end
	end
	if now >= fireAt then
		fireAt = now + FIRE_TICK
		burn(Br, now)
	end
	for key, b in lasers do
		local c = b.by.Character
		local head = c and c:FindFirstChild("Head")
		if b.job ~= job or not b.by.Parent or not (head and head:IsA("BasePart")) then
			laserOff(key, "its shooter's gone")
		elseif now - b.last > b.row.Linger then
			laserOff(key, "no word from the button")
		elseif now >= b.nextAt then
			-- (Its own clock. A stall isn't made up for: one tick, and on from now.)
			b.nextAt = math.max(b.nextAt + b.row.Tick, now)
			laserTick(Br, b, head, now)
		end
	end
	cost.step = (cost.step or 0) + (os.clock() - now)
	cost.steps = (cost.steps or 0) + 1
	cost.air = math.max(cost.air or 0, air)
	if
		stepConn
		and not next(shells)
		and not next(orbs)
		and not next(novas)
		and not next(burns)
		and not next(lasers)
		and #patches == 0
	then
		stepConn:Disconnect()
		stepConn = nil
	end
end

-- server/Gun.use's hook, the same for all five: (player, row, from, look, inRound, rounds).
-- `as`: who it's fired as (the debug command's stand-in shooters; the player otherwise).
local function fire(player: Player, row: any, from: Vector3, look: Vector3, inRound: boolean, n: number, as: any?)
	if not brawl() then
		return -- (they're the brawl's: with none on a click does nothing)
	end
	local who = if as == nil then Clones.as(player) else as -- (a clone ring's clone: a shooter of its own)
	local t0 = os.clock()
	if row.Id == "BrawlFlak" then
		flak(player, row, from, look, who)
	elseif row.Id == "BrawlScatter" then
		scatter(player, row, from, look, inRound, n, who)
	elseif row.Id == "BrawlNova" then
		nova(player, row, from, who)
	elseif row.Id == "BrawlSeeker" then
		seeker(player, row, from, look, who)
	elseif row.Id == "BrawlNapalm" then
		napalm(player, row, from, look, inRound, n, who)
	elseif row.Beam then
		laser(player, row, from, look, who) -- (the super laser, the spiral laser minigun)
	end
	cost[row.Id] = (cost[row.Id] or 0) + (os.clock() - t0)
	cost[row.Id .. " shots"] = (cost[row.Id .. " shots"] or 0) + 1
end

-- "Drive" { career = "BrawlLaser", ... } from the client holding the super laser's button (or the
-- spiral laser minigun's: the same words), while its beam is on (the held clicks, each checked by
-- server/Gun.use, are what keep it on):
--   at = Vector3   the point its beam is aimed through. A direction for the server's own line
--                  from where it has their head, and nothing more: never where the line starts.
--   off = true     the button's up: the beam is off now.
function BrawlGuns.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "BrawlLaser" then
		return nil
	end
	local b = lasers[player]
	if not b then
		return true
	end
	if value.off == true then
		laserOff(player, "the button's up")
		return true
	end
	local at = value.at
	local now = os.clock()
	local c = player.Character
	local head = c and c:FindFirstChild("Head")
	if
		typeof(at) == "Vector3"
		and at.X == at.X
		and at.Y == at.Y
		and at.Z == at.Z
		and now - b.atT >= AIM_GAP
		and head
		and head:IsA("BasePart")
		and (at - head.Position).Magnitude <= b.row.Range + 60
	then
		b.at = at
		b.atT = now
		player:SetAttribute(BG.LaserAt, at)
	end
	return true
end

-- In the hand ----------------------------------------------------------------------------------------

local function mark(part: BasePart, name: string, at: CFrame)
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = part.CFrame:ToObjectSpace(at)
	a.Parent = part
end

local function handOf(character: Model): (BasePart?, boolean)
	local h = character:FindFirstChildOfClass("Humanoid")
	local isR6 = h ~= nil and h.RigType == Enum.HumanoidRigType.R6
	local hand = character:FindFirstChild(if isR6 then "Right Arm" else "RightHand")
	return (if hand and hand:IsA("BasePart") then hand else nil), isR6
end

-- `row`'s gun into `character`'s hand while it's theirs: "Held<Id>" as every held prop is, with
-- the marks client/Avatar's two hands and client/Gun's muzzle look for.
local function hold(character: Model, hand: BasePart, isR6: boolean, row: any)
	local owner = Players:GetPlayerFromCharacter(character)
	if not owner or not Game.Data.ownsGear(owner, row.Id) or character:FindFirstChild("Held" .. row.Id) then
		return
	end
	local m, handle, tip = Looks.build(row.Id)
	if not (m and handle and tip) then
		return
	end
	m.Name = "Held" .. row.Id
	m:SetAttribute("Item", row.Id)
	local frame = (if isR6 then CFrame.new(0, -0.95, 0) else CFrame.new(0, -0.2, 0)) * GUN_FRAME
	local pivot = hand.CFrame * frame
	m:PivotTo(pivot)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
		end
	end
	local w = Instance.new("Weld")
	w.Name = "HeldGrip"
	w.Part0 = hand
	w.Part1 = handle
	w.C0 = frame
	w.C1 = handle.CFrame:ToObjectSpace(pivot)
	w.Parent = handle
	mark(handle, "AimGrip", pivot)
	mark(handle, "AimSupport", pivot * CFrame.new(0, tip.Y - 0.26, tip.Z * 0.45))
	mark(handle, "Muzzle", pivot * CFrame.new(tip))
	m.Parent = character
end

-- Theirs or not any more: into the hand, or out of it.
local function carry(p: Player, row: any)
	local c = p.Character
	if not c then
		return
	end
	if Game.Data.ownsGear(p, row.Id) then
		local hand, isR6 = handOf(c)
		if hand then
			local ok, err = pcall(hold, c, hand, isR6, row)
			if not ok then
				warn("[Career/BrawlGuns] the " .. row.Id .. " in hand failed:", err)
			end
		end
	else
		local held = c:FindFirstChild("Held" .. row.Id)
		if held then
			held:Destroy()
		end
	end
end

-- The loan: all of them while the brawl has `p` (its "Brawl" attribute), none the moment it hasn't.
local function lend(p: Player)
	local want = if p:GetAttribute(ATTR) == true then true else nil
	for _, row in ROWS do
		local attr = Config.gearAttr(row.Id)
		if p:GetAttribute(attr) ~= want then
			p:SetAttribute(attr, want)
		end
	end
end

local function watch(p: Player)
	for _, row in ROWS do
		p:GetAttributeChangedSignal(Config.gearAttr(row.Id)):Connect(function()
			carry(p, row)
		end)
	end
	p:GetAttributeChangedSignal(ATTR):Connect(function()
		lend(p)
	end)
	lend(p)
end

-- A still copy of each for the hotbar square's picture (client UI/ItemView), and its muzzle.
local function publish()
	local folder = ReplicatedStorage:FindFirstChild("ItemModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ItemModels"
		folder.Parent = ReplicatedStorage
	end
	for _, row in ROWS do
		local m, _, tip = Looks.build(row.Id)
		if m and tip then
			tips[row.Id] = tip
			if folder:FindFirstChild(row.Id) then
				m:Destroy()
			else
				m.Parent = folder
			end
		end
	end
end

-- Shared's BRAWL_GUN_REACH: how far every gun reaches, off the map that stands: its playable box
-- (the Neighborhood's Bounds) from corner to corner, floor to ceiling. Onto the rows here, and
-- to every client (GameState: client Career/BrawlGuns sets its own rows by it).
local mapBox: any = nil -- (the debug command's: what was measured)
local function measure(out: any?)
	if not BG.Far then
		return
	end
	local b = if type(out) == "table" then out.Bounds else nil
	if type(b) ~= "table" or typeof(b.min) ~= "Vector3" or typeof(b.max) ~= "Vector3" then
		return
	end
	local studs = math.ceil((b.max - b.min).Magnitude)
	if BG.reach(studs) then
		mapBox = { min = b.min, max = b.max }
		Net.gameState():SetAttribute(BG.ReachAttr, studs)
	end
end

function BrawlGuns.start(out: any?)
	drop()
	measure(out)
end

-- (A new town built into the same `out`.)
function BrawlGuns.rebuild(out: any?)
	measure(out)
end

function BrawlGuns.clear()
	drop()
end

function BrawlGuns.stop()
	drop()
end

function BrawlGuns.init(game_: any, out: any?, _ctx: any?)
	if inited or not BG.On then
		return
	end
	inited = true
	Game = game_
	measure(out)
	-- (What each takes off a rival: into the brawl's own table, by name, so Career/Brawl's shot,
	-- hit and splash count them as they do every other weapon's.)
	if B.Hit then
		for name, amount in BG.Hit do
			if B.Hit[name] == nil then
				B.Hit[name] = amount
			end
		end
	end
	publish()
	for _, row in ROWS do
		if Game.Gun then
			Game.Gun.arsenalFor[row.Arsenal] = fire
		end
		Game.Items.registerProp(row.Id, function(character: Model, hand: BasePart, isR6: boolean)
			hold(character, hand, isR6, row)
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
end

-- Debug --------------------------------------------------------------------------------------------------
--   night career brawlguns                    the switch, who has them, what's in the air, what's been fired
--   night career brawlguns numbers            every row's numbers and what each takes off a rival
--   night career brawlguns "storm <id|all> [shooters] [seconds]"   stand-in shooters round you (4, for 6 s)
--                                             each firing that gun (all: one of each) at its own pace at
--                                             the nearest rival, or down your look: what four fighters
--                                             firing at once cost. The hits are yours.
--   night career brawlguns "trial <id> <studs> [speed] [seconds] [lead] [up]"   how much lands on someone
--                                             crossing the sky: the nearest stand-in is flown from side to
--                                             side `studs` in front of you (`up` studs over your head) at
--                                             `speed` studs/s (110) for `seconds` (8) while that gun fires
--                                             at its own pace from your head, aimed where they are (lead 0)
--                                             or where they'll be when it gets there (lead 1). Then...
--   night career brawlguns result             ...what it took off them: the total, and a second
--   night career brawlguns stop               the storm or the trial over, everything in the air gone
--   night career brawlguns "fire <id> [seconds] [head|far] [tight]"   that gun held on the nearest stand-in
--                                             (far: the farthest) where it stands, at its own pace from
--                                             your head, for `seconds` (2): how far off it is, the shots,
--                                             its health before and after. tight: with no spread at all
--                                             (to try a reach: a cone thins out with distance)
--   night career brawlguns cost               what they've cost the server since `cost reset`: the time in
--                                             the step that flies and burns everything (a frame's, and the
--                                             most shells, orbs and novas in the air at once) and in each
--                                             gun's shot
--   night career brawlguns "gap [reset]"      where a shooter's own shots are drawn from (client/Gun's
--                                             OWN_SHOT_ORIGIN): here, how far the eye their client fired
--                                             from was from where the server had their head (how far
--                                             behind them the server's start of a shot is) and how fast
--                                             they're going; their client prints to the Output how far
--                                             each gun's drawn start was from its muzzle. reset: from now
--   night career brawlguns reach              how far they reach (Shared's BRAWL_GUN_REACH): the map's box
--                                             as measured, the reach that gave, what the clients were
--                                             told, each gun's reach, speed and time in the air, the rays
--                                             cast for what flies; and how fast each fires and what a hit
--                                             takes (Shared's BRAWL_GUN_RATE)
--   night career brawlguns laser              the super laser (Shared's BRAWL_SUPER_LASER): its numbers, every
--                                             beam that's on (whose, how long, where it starts and ends,
--                                             what its end is on, who is in it, what it has taken), the
--                                             last one that went off and why, and each player's two
--                                             attributes (what every client draws from). The spiral
--                                             laser minigun's beams are among them
--   night career brawlguns spiral             the spiral laser minigun (Shared's BRAWL_SPIRAL_LASER): its
--                                             shape (how far from the aim line a strand is and how long
--                                             a turn of the twist is, at the gun and out to its far end),
--                                             and, worked out with the hit test itself for someone stood
--                                             300 studs out, what share of its ticks catch them and what
--                                             that takes a second, by how far off the aim line they are
--   night career brawlguns blast              the napalm minigun's blasts (Shared's NAPALM_MG_BLASTS): the
--                                             sizes it takes from the launcher, its last blast (where, who
--                                             it caught and how much of it), who's alight, and every fire
--                                             burning: where, how wide, how long it has left

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.1 then f.Unit else Vector3.zAxis
end

local function debugNumbers(): { string }
	local out = {}
	for _, row in ROWS do
		if row.Beam then
			table.insert(
				out,
				string.format(
					"%s (%s): one beam while the button's held · range %d · winds up %.1fs · a tick every %.2fs "
						.. "(%.0f a second) · %.1f studs round its line · through what's %.1f clear or more · off %.2fs "
						.. "after the last click",
					row.Id,
					row.Title,
					row.Range,
					row.WindUp,
					row.Tick,
					1 / row.Tick,
					row.Width,
					row.SeeThrough,
					row.Linger
				)
					.. (
						if row.Spiral
							then string.format(
								" · spins up %.1fs · %d strands %.1f studs thick, %.2f studs off the line at the gun "
									.. "to %.1f, a turn every %d studs at the gun and %.2f more a stud, %.1f turns a second",
								row.SpinUp or 0,
								row.Spiral.Beams,
								row.Spiral.Thick,
								row.Spiral.Start,
								row.Spiral.Radius,
								row.Spiral.Pitch,
								row.Spiral.Loosen,
								row.Spiral.Spin
							)
							else ""
					)
			)
			continue
		end
		local per = math.max(1, row.Pellets or row.Bolts or 1)
		table.insert(
			out,
			string.format(
				"%s (%s): %.1f a second (%d every %.2fs)%s · range %d%s%s%s%s",
				row.Id,
				row.Title,
				per / row.Cooldown,
				per,
				row.Cooldown,
				if row.Spread then string.format(" · %.1f° off the aim", row.Spread) else "",
				row.Range,
				if row.SpinUp then string.format(" · spins up %.1fs", row.SpinUp) else "",
				if row.Bolts
					then string.format(" · every way, %d/s to %d, touch %.1f", row.Speed, row.Reach, row.Touch)
					else "",
				if row.Life
					then string.format(
						" · %d/s for %.1fs, fuse %.1f, burst %d",
						row.Speed,
						row.Life,
						row.Fuse,
						row.Radius
					)
					else "",
				if row.Turn
					then string.format(
						" · turns %d°/s, sees %d° to %d, %d arcs to %d, %d live",
						row.Turn,
						row.Cone,
						row.Seek,
						row.Arcs,
						row.ArcReach,
						row.Live
					)
					elseif row.Burn then string.format(
						" · alight %.1fs · patch %ds, reach %.1f, %d a fighter, one every %.2fs%s",
						row.Burn,
						row.PatchLife,
						if row.Blast then FIRE_RADIUS else row.PatchRadius,
						row.Patches,
						row.PatchGap,
						if row.Blast
							then string.format(
								" · every round a blast %.1f studs round it, fuse %.1f",
								BLAST_RADIUS,
								row.Fuse or 0
							)
							else ""
					)
					else ""
			)
		)
	end
	local hits = {}
	for name in BG.Hit do
		table.insert(hits, name .. "=" .. tostring(B.Hit and B.Hit[name]))
	end
	table.sort(hits)
	table.insert(out, "hits: " .. table.concat(hits, " ") .. " Fire=" .. tostring(B.Hit and B.Hit[FIRE]))
	return out
end

local function debugStorm(player: Player, head: BasePart, words: { string }): string
	local Br = brawl()
	if not Br then
		return "storm: no brawl on"
	end
	local which: { any } = {}
	for _, row in ROWS do
		if words[2] == "all" or string.lower(words[2] or "") == string.lower(row.Id) then
			table.insert(which, row)
		end
	end
	if #which == 0 then
		return "storm: which gun? (all, or a row's id)"
	end
	local shooters = math.clamp(math.floor(tonumber(words[3]) or 4), 1, 8)
	local secs = math.clamp(tonumber(words[4]) or 6, 1, 60)
	storm += 1
	local mine = storm
	local t0 = os.clock()
	for gi, row in which do
		for k = 1, shooters do
			task.spawn(function()
				local a = (k - 1 + (gi - 1) / #which) / shooters * math.pi * 2
				while storm == mine and os.clock() - t0 < secs and head.Parent and brawl() do
					local from = head.Position + Vector3.new(math.cos(a) * 7, 1.5, math.sin(a) * 7)
					local look = head.CFrame.LookVector
					local best = math.huge
					for _, r in Br.rivals(player) do
						local gap = r.root.Position - from
						if gap.Magnitude < best and gap.Magnitude > 1 then
							best, look = gap.Magnitude, gap.Unit
						end
					end
					local n = math.max(1, row.Pellets or 1)
					local ok, err = pcall(fire, player, row, from, look, true, n, "storm" .. gi .. "." .. k)
					if not ok then
						warn("[Career/BrawlGuns] storm:", err)
						return
					end
					task.wait(row.Cooldown)
				end
			end)
		end
	end
	return string.format("storm: %d shooter(s) × %d gun(s) for %ds", shooters, #which, secs)
end

local function debugTrial(player: Player, head: BasePart, words: { string }): string
	local Br = brawl()
	local row = nil
	for _, r in ROWS do
		if string.lower(words[2] or "") == string.lower(r.Id) then
			row = r
		end
	end
	local dist = tonumber(words[3])
	if not Br or not row or not dist then
		return "trial: needs a brawl, a gun's id and how far (trial BrawlFlak 40)"
	end
	local speed = math.clamp(tonumber(words[4]) or 110, 0, 400)
	local secs = math.clamp(tonumber(words[5]) or 8, 1, 60)
	local lead = math.clamp(tonumber(words[6]) or 0, 0, 1)
	local up = tonumber(words[7]) or 0
	-- (The nearest stand-in: a fighter that isn't a player.)
	local target: any = nil
	local best = math.huge
	for _, r in Br.rivals(player) do
		local gap = (r.root.Position - head.Position).Magnitude
		if typeof(r.who) == "Instance" and not r.who:IsA("Player") and gap < best then
			target, best = r, gap
		end
	end
	local h = target and target.model:FindFirstChildOfClass("Humanoid")
	if not target or not h then
		return "trial: needs a stand-in (night career brawl standin)"
	end
	local look = flat(head.CFrame.LookVector)
	local side = look:Cross(Vector3.yAxis).Unit
	local centre = head.Position + look * dist + Vector3.new(0, up, 0)
	local half = 45 -- studs either side of dead ahead that they fly to
	storm += 1
	local mine = storm
	lastTrial = "running"
	task.spawn(function()
		-- (What lands is counted off their health every frame and given straight back, so they
		-- never fall: Career/Brawl holds a fighter's MaxHealth to its own, so it can't be raised.)
		local took = 0
		h.Health = h.MaxHealth
		local t0 = os.clock()
		local last = t0
		local x, way = -half, 1
		local nextShot = t0
		local shots = 0
		local tail = (row.Life or 0.6) + 0.4 -- (what's in the air when the firing stops still lands)
		while storm == mine and os.clock() - t0 < secs + tail and target.model.Parent and brawl() do
			local now = os.clock()
			if h.Health < h.MaxHealth then
				took += h.MaxHealth - h.Health
				h.Health = h.MaxHealth
			end
			x += way * speed * (now - last)
			last = now
			if x > half then
				x, way = half, -1
			elseif x < -half then
				x, way = -half, 1
			end
			local pos = centre + side * x
			target.model:PivotTo(CFrame.new(pos))
			while now - t0 < secs and now >= nextShot do
				nextShot += row.Cooldown
				local from = head.Position
				local flight = if row.Life then (pos - from).Magnitude / row.Speed else 0
				local at = pos + side * (way * speed * flight * lead)
				local ok, err = pcall(fire, player, row, from, (at - from).Unit, true, math.max(1, row.Pellets or 1))
				if not ok then
					warn("[Career/BrawlGuns] trial:", err)
					storm += 1
				end
				shots += 1
			end
			RunService.Heartbeat:Wait()
		end
		if h.Health < h.MaxHealth then
			took += h.MaxHealth - h.Health
			h.Health = h.MaxHealth
		end
		lastTrial = {
			Gun = row.Id,
			Studs = dist,
			Speed = speed,
			Lead = lead,
			Seconds = secs,
			Shots = shots,
			Took = math.floor(took + 0.5),
			ASecond = math.floor(took / secs * 10 + 0.5) / 10,
		}
		print(
			string.format(
				"[Career/BrawlGuns] trial %s at %d studs, %d studs/s, lead %.1f: %d off them in %ds (%.1f a second)",
				row.Id,
				dist,
				speed,
				lead,
				lastTrial.Took,
				secs,
				lastTrial.ASecond
			)
		)
	end)
	return string.format("trial: %s at %d studs, %d studs/s, lead %.1f, for %ds", row.Id, dist, speed, lead, secs)
end

-- The nearest stand-in to `head` (`far`: the farthest): a fighter that isn't a player.
local function debugTarget(Br: any, player: Player, head: BasePart, far: boolean?): any?
	local target: any = nil
	local best = if far then -1 else math.huge
	for _, r in Br.rivals(player) do
		local gap = (r.root.Position - head.Position).Magnitude
		if
			typeof(r.who) == "Instance"
			and not r.who:IsA("Player")
			and ((far and gap > best) or (not far and gap < best))
		then
			target, best = r, gap
		end
	end
	return target
end

local function debugFire(player: Player, head: BasePart, words: { string }): any
	local Br = brawl()
	local row = nil
	for _, r in ROWS do
		if string.lower(words[2] or "") == string.lower(r.Id) then
			row = r
		end
	end
	if not Br or not row then
		return "fire: needs a brawl and a gun's id (fire BrawlNapalm 2)"
	end
	local target = debugTarget(Br, player, head, words[4] == "far")
	local straight = words[5] == "tight"
	local h = target and target.model:FindFirstChildOfClass("Humanoid")
	if not target or not h then
		return "fire: needs a stand-in (night career brawl standin)"
	end
	local at: any = target.model:FindFirstChild(if words[4] == "head" then "Head" else "Chest")
	if not at or not at:IsA("BasePart") then
		at = target.root
	end
	local secs = math.clamp(tonumber(words[3]) or 2, 0.05, 30)
	local before = h.Health
	local away = (at.Position - head.Position).Magnitude
	storm += 1
	local mine = storm
	local t0 = os.clock()
	local nextShot = t0
	local shots = 0
	while storm == mine and os.clock() - t0 < secs and head.Parent and target.model.Parent and brawl() do
		local now = os.clock()
		while now - t0 < secs and now >= nextShot do
			nextShot += row.Cooldown
			local from = head.Position
			tight = straight
			local ok, err =
				pcall(fire, player, row, from, (at.Position - from).Unit, true, math.max(1, row.Pellets or 1))
			tight = false
			if not ok then
				warn("[Career/BrawlGuns] fire:", err)
				storm += 1
			end
			shots += 1
		end
		RunService.Heartbeat:Wait()
	end
	-- (What's in the air when the firing stops still lands. A beam: off with the last click, as
	-- its client's word that the button's up does.)
	if row.Beam then
		laserOff(player, "the debug command's time is up")
	end
	local tail = if row.Life then math.min(row.Life, away / math.max(row.Speed or 1, 1)) + 0.3 else 0.3
	task.wait(tail)
	return {
		Gun = row.Id,
		Away = math.floor(away * 10 + 0.5) / 10,
		Seconds = secs,
		Shots = shots,
		Before = math.floor(before * 10 + 0.5) / 10,
		After = math.floor(h.Health * 10 + 0.5) / 10,
	}
end

local function debugBlast(): any
	local row = BG.Row.BrawlNapalm
	if not row then
		return "no napalm minigun"
	end
	local now = os.clock()
	local fires = {}
	for _, p in patches do
		table.insert(
			fires,
			string.format(
				"%.1f, %.1f, %.1f · %.1f studs wide round it · %.1fs left",
				p.at.X,
				p.at.Y,
				p.at.Z,
				p.reach,
				math.max(0, p.untilT - now)
			)
		)
	end
	local lit = {}
	for _, b in burns do
		table.insert(lit, string.format("%s %.1fs left", b.root.Parent and b.root.Parent.Name or "?", b.untilT - now))
	end
	local last = "none yet"
	if lastBlast then
		last = string.format(
			"%.1fs ago at %.0f, %.0f, %.0f%s · caught %d%s",
			now - lastBlast.t,
			lastBlast.at.X,
			lastBlast.at.Y,
			lastBlast.at.Z,
			if lastBlast.direct then " (on a fighter)" else "",
			lastBlast.caught,
			if #lastBlast.who > 0 then ": " .. table.concat(lastBlast.who, " | ") else ""
		)
	end
	return {
		Blasts = BG.NapalmBlasts,
		ASecond = string.format(
			"%.1f (%d every %.2fs)",
			(row.Pellets or 1) / row.Cooldown,
			row.Pellets or 1,
			row.Cooldown
		),
		BlastRadius = if row.Blast
			then string.format(
				"%.1f (the launcher's GlobRadius; a body's middle may be %.1f past it)",
				BLAST_RADIUS,
				BODY_SLACK
			)
			else "none: a round hurts the body it lands on",
		Share = if row.Blast
			then string.format(
				"%s at its middle to %s at its rim",
				tostring(B.Hit and B.Hit[row.Id]),
				tostring(B.Hit and B.Hit[row.Id] and B.Hit[row.Id] * (row.BlastRim or 1))
			)
			else string.format("%s a round", tostring(B.Hit and B.Hit[row.Id])),
		Fuse = row.Fuse or 0,
		FireRadius = if row.Blast then FIRE_RADIUS else row.PatchRadius,
		FireLife = row.PatchLife,
		FiresAFighter = row.Patches,
		FireEvery = row.PatchGap,
		FireApart = row.PatchApart,
		Last = last,
		Alight = lit,
		Fires = fires,
		Fired = string.format(
			"blasts=%d · on someone=%d · rounds=%d · fires lit=%d · burns=%d · fire burns=%d",
			tally["napalm blasts"] or 0,
			tally["napalm blasts on someone"] or 0,
			tally["napalm rounds"] or 0,
			tally["napalm patches"] or 0,
			tally["napalm burns"] or 0,
			tally["napalm patch burns"] or 0
		),
	}
end

local function debugReach(): any
	local function num(x: any): string
		return if type(x) == "number" then string.format("%.4g", x) else tostring(x)
	end
	local guns = {}
	local rates = {}
	for _, row in ROWS do
		local line: string
		if row.Beam then
			line = string.format("a beam %d studs long, at once", row.Range)
		elseif row.Life then
			line = string.format(
				"flies %d studs: %d studs/s for %.2fs · leaves the muzzle for a point %d studs down the look",
				math.floor(row.Speed * row.Life + 0.5),
				row.Speed,
				row.Life,
				row.AimAt or AIM_AT
			)
		elseif row.Bolts then
			line = string.format(
				"bolts %d studs every way: %d studs/s, %.2fs to the end",
				row.Reach,
				row.Speed,
				row.Reach / row.Speed
			)
		else
			line = string.format(
				"rounds %d studs, at once · drawn at %d studs/s%s",
				row.Range,
				row.RoundSpeed,
				if row.RoundTime then string.format(", and never longer arriving than %.2fs", row.RoundTime) else ""
			)
		end
		table.insert(guns, row.Id .. ": " .. line)
		local hit = B.Hit and B.Hit[row.Id]
		if row.Beam then
			table.insert(
				rates,
				string.format(
					"%s: a bite every %.3fs (%.1f a second) · %s a bite · %.1f a second on someone in it",
					row.Id,
					row.Tick,
					1 / row.Tick,
					num(hit),
					(hit or 0) / row.Tick
				)
			)
		else
			local per = math.max(1, row.Pellets or 1)
			table.insert(
				rates,
				string.format(
					"%s: a shot every %.3fs (%.1f a second%s) · %s a hit%s · %.1f a second if every one lands",
					row.Id,
					row.Cooldown,
					1 / row.Cooldown,
					if per > 1
						then string.format(", %d rounds each: %.0f rounds a second", per, per / row.Cooldown)
						else "",
					num(hit),
					if B.Hit and B.Hit[row.Id .. "Rim"]
						then string.format(" at its middle, %s at its rim", num(B.Hit[row.Id .. "Rim"]))
						else "",
					(hit or 0) * per / row.Cooldown
				)
			)
		end
	end
	local map = "not measured: each gun's own"
	if mapBox then
		local size = mapBox.max - mapBox.min
		map = string.format(
			"%d × %d studs, %d tall: %d from corner to corner on the flat, %d with its height",
			size.X,
			size.Z,
			size.Y,
			math.floor(Vector3.new(size.X, 0, size.Z).Magnitude + 0.5),
			math.ceil(size.Magnitude)
		)
	end
	local far = {}
	for _, row in ROWS do
		table.insert(
			far,
			string.format(
				"%s: a shot ended %s studs off, caught someone %s studs off",
				row.Id,
				num(math.floor((farthest[row.Id .. " ended"] or 0) + 0.5)),
				num(math.floor((farthest[row.Id .. " caught"] or 0) + 0.5))
			)
		)
	end
	return {
		Reach = BG.Far,
		Farthest = far,
		Map = map,
		Studs = BG.reachNow() or "not set",
		Clients = tostring(Net.gameState():GetAttribute(BG.ReachAttr)),
		Guns = guns,
		Rays = string.format(
			"flak: %d shells, %d rays · seeker: %d orbs, %d rays",
			tally["flak shells"] or 0,
			tally["flak rays"] or 0,
			tally["seeker orbs"] or 0,
			tally["seeker rays"] or 0
		),
		Faster = BG.Faster,
		Rates = rates,
	}
end

-- The spiral laser minigun's shape, and what share of its ticks catch someone by how far off the
-- aim line they are: the hit test itself (Shared's spiralNear) run over a whole turn of the twist.
local function debugSpiral(): any
	local row = BG.Row.BrawlSpiral
	local sp = row and row.Spiral
	if not sp then
		return "no spiral laser minigun (Shared's BRAWL_SPIRAL_LASER is off)"
	end
	local shape = {}
	for _, d in { 0, 10, 25, 50, 100, 300, 1000, row.Range } do
		table.insert(
			shape,
			string.format(
				"%d studs out: %.2f studs off the line · a turn every %.0f studs · %.1f turns made",
				d,
				BG.spiralRadius(sp, d),
				sp.Pitch + sp.Loosen * d,
				BG.spiralTurns(sp, d)
			)
		)
	end
	local amount = (B.Hit and B.Hit[row.Id]) or 0
	local swept = sp.Spin * row.Tick
	local catch = {}
	local from, dir, out = Vector3.zero, -Vector3.zAxis, 300
	for _, off in { 0, 2, 4, 6, 7, 8, 8.5, 9 } do
		local hits = 0
		local n = 240
		for i = 0, n - 1 do
			-- (Lying along the aim line, so their head and legs are as far off it as their middle.)
			local root = CFrame.lookAt(Vector3.new(off, 0, -out), Vector3.new(off, 1, -out), Vector3.zAxis)
			local least = BG.spiralNear(sp, from, dir, row.Range, i / n, swept, root)
			if least and least <= row.Width then
				hits += 1
			end
		end
		table.insert(
			catch,
			string.format(
				"%.1f studs off the line: %d%% of its ticks · %.1f a second",
				off,
				math.floor(hits / n * 100 + 0.5),
				hits / n * amount / row.Tick
			)
		)
	end
	return {
		Strands = sp.Beams,
		Thick = sp.Thick,
		Width = string.format("%.1f studs from a strand's middle", row.Width),
		Spin = string.format("%.1f turns a second (%.2f of a turn between two ticks)", sp.Spin, swept),
		SpinUp = row.SpinUp,
		WindUp = row.WindUp,
		Tick = row.Tick,
		ATick = amount,
		Range = row.Range,
		Shape = shape,
		Catches = catch,
	}
end

local function debugLaser(): any
	local row = BG.Row.BrawlLaser or BG.Row.BrawlSpiral
	if not row then
		return "no super laser (Shared's BRAWL_SUPER_LASER is off)"
	end
	local function at(v: Vector3?): string
		return if v then string.format("%.1f, %.1f, %.1f", v.X, v.Y, v.Z) else "?"
	end
	local now = os.clock()
	local on = {}
	for _, b in lasers do
		local c = b.by.Character
		local head = c and c:FindFirstChild("Head")
		table.insert(on, {
			Gun = b.row.Id,
			Spin = if b.spin then string.format("%.2f of a turn round at its last tick", b.spin) else nil,
			Whose = if shown(b.as) then "a player's" else tostring(b.as),
			OnFor = math.floor((now - b.since) * 100 + 0.5) / 100,
			WoundUp = now - b.since >= b.row.WindUp,
			From = at(if head and head:IsA("BasePart") then head.Position else b.from),
			End = at(b.stop),
			Length = math.floor(b.len * 10 + 0.5) / 10,
			EndsOn = if b.on then b.on:GetFullName() else "nothing (its range, or not ticked yet)",
			AimedBy = if b.at and now - b.atT <= AIM_OLD then "its client's point" else "the last click's look",
			In = table.clone(b.touched),
			Ticks = b.ticks,
			Hits = b.hits,
			Dealt = b.dealt,
		})
	end
	local attrs = {}
	for _, p in Players:GetPlayers() do
		table.insert(
			attrs,
			string.format(
				"a player: %s=%s %s=%s %s=%s",
				BG.LaserOn,
				tostring(p:GetAttribute(BG.LaserOn)),
				BG.LaserAt,
				tostring(p:GetAttribute(BG.LaserAt)),
				BG.LaserGun,
				tostring(p:GetAttribute(BG.LaserGun))
			)
		)
	end
	return {
		Gun = row.Id, -- (whose numbers these are; the spiral laser minigun's: `brawlguns spiral`)
		Range = row.Range,
		WindUp = row.WindUp,
		Tick = row.Tick,
		ATick = B.Hit and B.Hit[row.Id],
		ASecond = ((B.Hit and B.Hit[row.Id]) or 0) / row.Tick,
		Width = row.Width,
		SeeThrough = row.SeeThrough,
		Linger = row.Linger,
		On = on,
		Last = lastLaser or "none yet",
		Attributes = attrs,
	}
end

function BrawlGuns.debug(d: { [string]: any })
	if not RunService:IsStudio() then
		return
	end
	d.brawlguns = function(player: Player, arg: any): any
		if not BG.On or not Game then
			return "BRAWL_AIR_GUNS is off"
		end
		local words = string.split(tostring(arg or "state"), " ")
		local cmd = string.lower(words[1] or "")
		if cmd == "numbers" then
			return debugNumbers()
		elseif cmd == "stop" then
			drop()
			return "stopped"
		elseif cmd == "result" then
			return lastTrial or "no trial yet"
		elseif cmd == "blast" then
			return debugBlast()
		elseif cmd == "laser" then
			return debugLaser()
		elseif cmd == "spiral" then
			return debugSpiral()
		elseif cmd == "reach" then
			return debugReach()
		elseif cmd == "gap" then
			-- (Its own client prints its half to the Output: where it drew its own shots from.)
			local reset = words[2] == "reset"
			Net.Event:FireClient(player, EVENT, "gap", reset)
			local speed = 0
			local c = player.Character
			local root = c and c:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				speed = root.AssemblyLinearVelocity.Magnitude
			end
			return {
				Server = if Game.Gun and Game.Gun.originGap then Game.Gun.originGap(reset) else "?",
				GoingNow = string.format("%.0f studs/s", speed),
				Client = "printed to the Output: [Career/BrawlGuns] your own shots ...",
			}
		elseif cmd == "cost" then
			if words[2] == "reset" then
				table.clear(cost)
				return "cost: from now"
			end
			local shots = {}
			for _, row in ROWS do
				local n = cost[row.Id .. " shots"] or 0
				table.insert(
					shots,
					string.format(
						"%s: %d shots, %.1f microseconds each",
						row.Id,
						n,
						if n > 0 then (cost[row.Id] or 0) / n * 1e6 else 0
					)
				)
			end
			local steps = cost.steps or 0
			return {
				Step = string.format(
					"%d frames, %.3f ms each · %d in the air at the most",
					steps,
					if steps > 0 then (cost.step or 0) / steps * 1000 else 0,
					cost.air or 0
				),
				Shots = shots,
			}
		elseif cmd == "storm" or cmd == "trial" or cmd == "fire" then
			local c = player.Character
			local head = c and c:FindFirstChild("Head")
			if not head or not head:IsA("BasePart") then
				return cmd .. ": no body"
			end
			if cmd == "fire" then
				return debugFire(player, head, words)
			end
			return if cmd == "storm" then debugStorm(player, head, words) else debugTrial(player, head, words)
		end
		local have = {}
		for _, p in Players:GetPlayers() do
			local n, held = 0, 0
			for _, row in ROWS do
				if Game.Data.ownsGear(p, row.Id) then
					n += 1
				end
				if p.Character and p.Character:FindFirstChild("Held" .. row.Id) then
					held += 1
				end
			end
			table.insert(
				have,
				string.format("%s: %d theirs, %d in hand, fighter %s", p.Name, n, held, tostring(p:GetAttribute(ATTR)))
			)
		end
		local function count(t: { [any]: any }): number
			local n = 0
			for _ in t do
				n += 1
			end
			return n
		end
		local fired = {}
		for what, n in tally do
			table.insert(fired, what .. "=" .. n)
		end
		table.sort(fired)
		return {
			On = BG.On,
			Brawl = brawl() ~= nil,
			Have = have,
			Shells = count(shells),
			Orbs = count(orbs),
			Novas = count(novas),
			Patches = #patches,
			Alight = count(burns),
			Beams = count(lasers),
			Stepping = stepConn ~= nil,
			Fired = table.concat(fired, " · "),
		}
	end
end

return BrawlGuns
