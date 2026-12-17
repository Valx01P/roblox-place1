-- ModuleScript → Server.Nights.Career.Clones
-- The town brawl's clone ring, server side (shared BrawlClones: the switch, the numbers, the square;
-- client Career/Clones builds the two bodies and moves them). The server has no bodies for them:
-- it keeps who wears the ring, and works out where a wearer's clones stand at the moment a shot of
-- theirs is taken.
--   • The square is lent here: every tick a fighter in a brawl has it (player attribute
--     BrawlCloneRing, never saved) and nobody else does. Brawl's own loan isn't touched.
--   • Its square pressed ("Drive" { career = "BrawlClones", act = "toggle" }): player attribute
--     BrawlClones, true while it's worn. Only a fighter in a brawl that's on can wear it; the
--     brawl over, or no longer a fighter, and it's off. It stays on through a fall (the clones are
--     away while you're down or in a seat: shared BrawlClones' `out`).
--   • A shot (Clones.again, by way of shared BrawlClones' `again`, `gun` and `swing`): wherever
--     the server takes a shot, a throw or a swing of a player's it hands the same here, and each
--     clone that's out does it again from its own place (the
--     wearer's eye, moved by shared BrawlClones' `offset` off the wearer's body as the server has
--     it; a client never says where a clone is). The same code fires it, as the wearer: the hit
--     is the server's, the damage is real and the kill is the wearer's.
--       where from  the clone's place; one standing through a wall fires from this side of it.
--       where to    the thing the wearer's own line struck, when it struck something far enough
--                   off and ahead (shared BrawlClones' Converge and Turn); beside the wearer's
--                   line when it struck nothing. A lob or a throw is turned to it level and
--                   keeps the wearer's rise, so the three arcs come down together.
--       how much    shared BrawlClones' Share of what the wearer's does (Career/Brawl's `hurt`
--                   asks `scaled`; what lands later is taken as the clone's by `bound`, or
--                   `mark` and `run`, which the engines that fly something call as they launch
--                   it and as it lands). Fire left burning on the ground or on a rival
--                   afterwards is the fire's own, at its own rate.
--     What's copied: every gun in the hand (server/Gun.use: the pistol, the rifle, the minigun,
--     the flamethrower, the napalm launcher, the fire staff, the arsenal's lasers, prism, caster
--     and rockets, the brawl's own guns: Career/BrawlGuns' and Career/BrawlWeird's), the charged
--     shots as they leave (the Tesla gun's bolt and discharge, the lance, the plasma bomb, the
--     giant laser's beam, the weird plasma bomb's ball: each hands itself here as it goes),
--     everything thrown (grenade, smoke, bottle, plasma grenade), and a swing (bat, bare hands,
--     axe: Career/Brawl's melee). What isn't: a turret dropped, a vehicle or the helicopter and
--     its guns, the orbital strike (one strike is the sky's, not the hand's), and anything that
--     isn't an attack.
--   • A beam held (Career/BrawlGuns' super laser and spiral laser minigun): a clone's is a beam of
--     its own there, kept on by the wearer's clicks as theirs is, off with theirs (`keys`), and
--     each tick it's from where the clone stands then, turned to the point the wearer's is aimed
--     through (`beam`: shared BrawlClones' `turned`, the rule the clients draw their copy by).
--   • While a clone's shot is being fired the clients are told whose it is (Event "BrawlClone",
--     player, index; then with nothing), so the shots drawn by the shooter (a tracer from their
--     muzzle, a stream from their nozzle) are drawn from the clone's.
--
-- Studio: `night career clones` (who wears it, where their clones stand, the last shots a clone
-- fired with what each was and what it took off whom) · `career clones on` / `off` (as the square
-- does, for you) · `career clones "share 0.5"` (the Share for this session; no number: back to
-- the module's).

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local C = require(ReplicatedStorage.Shared.BrawlClones)

local Clones = {}

local TICK = 0.1
local TOGGLE_GAP = 0.3 -- s between one player's presses
local GROUPS_EVERY = 3 -- s between looks at the collision groups (one registered later meets ours)
local LOG = 14 -- clone shots remembered
local HELD = 0.6 -- s: a held beam's clicks no further apart than this are one line of that log
local SKIP_EVERY = 0.25 -- s between looks at what a beam's clone's place is never cut short by
local REACH = 600 -- studs a wearer's line is followed for what it struck, for a row with no Range
local TURN = math.cos(math.rad(C.Turn)) -- (shared BrawlClones' Turn, as a dot of two looks)
-- The shots that leave later than the click (Career/Arsenal: a charge, the Tesla gun's hold;
-- Career/BrawlGuns' giant laser and Career/BrawlWeird's plasma bomb, five seconds of charge): each
-- hands itself here as it leaves. And the orbital strike, which isn't copied.
local LATER = { Tesla = true, Lance = true, Bomb = true, Orbit = true, BrawlGiant = true, BrawlPlasma = true }

-- (What one clone's shot took off one fighter: `n` blows, `amount` in all, their health before
-- the first and after the last, and whether that put them down.)
type Took = {
	who: Instance?,
	name: string,
	n: number,
	amount: number,
	before: number?,
	after: number?,
	down: boolean?,
	open: boolean,
}
type Shot = {
	n: number,
	t: number,
	by: string,
	i: number,
	weapon: string,
	from: Vector3,
	aim: Vector3?, -- what the wearer's line struck, when the clone's was turned to it
	took: { Took },
}
type Acting = { thread: thread, by: Player, i: number, shot: Shot }

local Game: any = nil
local inited = false
local lastAct: { [Player]: number } = {}
local lastWhat: { [Player]: string } = {}
local denied: { [Player]: number } = {}
local share = C.Share -- (Studio may set another for a session: `career clones "share 0.5"`)
local acting: Acting? = nil
local shots: { Shot } = {}
local fired = 0

-- Helpers ------------------------------------------------------------------------------------------

-- A fighter in a town brawl that's on: the only one the ring is for.
local function fighter(p: Player): boolean
	local B = Game and Game.Brawl
	return C.On and B ~= nil and Shared.Brawl ~= nil and B.on() == true and p:GetAttribute(Shared.Brawl.Attr) == true
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function healthOf(who: Instance?): number?
	local c = if who and who:IsA("Player") then who.Character else who
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return if h then h.Health else nil
end

-- The clone that's firing in this thread, if one is.
local function mine(): Acting?
	local a = acting
	return if a and a.thread == coroutine.running() then a else nil
end

local function wear(p: Player, yes: boolean, why: string)
	if (p:GetAttribute(C.Attr) == true) ~= yes then
		p:SetAttribute(C.Attr, if yes then true else nil)
	end
	lastWhat[p] = (if yes then "on: " else "off: ") .. why
end

-- A press that didn't take: no words, a dull click and the square's blink (the client's).
local function deny(p: Player, why: string)
	lastWhat[p] = "refused: " .. why
	denied[p] = (denied[p] or 0) + 1
	p:SetAttribute(C.Denied, denied[p])
	local root = rootOf(p)
	if root then
		Net.Event:FireClient(p, "Sfx", "Click", root, { Volume = 0.4, PlaybackSpeed = 0.45 })
	end
end

local function toggle(p: Player, want: boolean?): (boolean, string)
	local worn = p:GetAttribute(C.Attr) == true
	local yes = if want == nil then not worn else want
	if not yes then
		wear(p, false, "the square")
		return true, "off"
	elseif not fighter(p) then
		deny(p, "not a fighter in a town brawl")
		return false, "not a fighter in a town brawl"
	end
	wear(p, true, "the square")
	local root = rootOf(p)
	if root and not worn then
		Net.Event:FireAllClients(
			"Sfx",
			"CareerPackChop",
			root,
			{ Volume = 0.4, PlaybackSpeed = 2, RollOffMaxDistance = 70 }
		)
	end
	return true, "on"
end

-- The square: a fighter's while a brawl's on, nobody's the rest of the time. And the ring off
-- whoever isn't one any more.
local function lend()
	for _, p in Players:GetPlayers() do
		local want = fighter(p)
		if (p:GetAttribute(C.Have) == true) ~= want then
			p:SetAttribute(C.Have, if want then true else nil)
		end
		if not want and p:GetAttribute(C.Attr) ~= nil then
			wear(p, false, "no brawl")
		end
	end
end

local function allOff(why: string)
	for _, p in Players:GetPlayers() do
		if p:GetAttribute(C.Attr) ~= nil then
			wear(p, false, why)
		end
	end
end

-- A clone's parts (the clients') are in a group that meets nothing, whatever becomes of their
-- CanCollide: nobody is ever stood on, pushed or stopped by one.
local function groups()
	local ok, err = pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(C.Group) then
			PhysicsService:RegisterCollisionGroup(C.Group)
		end
		for _, g in PhysicsService:GetRegisteredCollisionGroups() do
			if PhysicsService:CollisionGroupsAreCollidable(C.Group, g.name) then
				PhysicsService:CollisionGroupSetCollidable(C.Group, g.name, false)
			end
		end
	end)
	if not ok then
		warn("[Career/Clones] collision group:", err)
	end
end

-- Where a clone fires from and to --------------------------------------------------------------------

local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
wallParams.IgnoreWater = true

-- Every body in the world: nothing a clone's place is cut short by.
local function bodies(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local B = Game and Game.Brawl
	for _, r in if B then B.rivals(nil) else {} do
		table.insert(list, r.model)
	end
	for _, name in { "Minions", "Flames" } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(list, folder)
		end
	end
	return list
end

-- Clone `i`'s place for a shot of `p`'s that starts at `from`: `from` moved as the clone is off
-- the wearer's body, and no further than the first solid thing that way (a clone stood through a
-- wall fires from this side of it: the ring is no way to shoot into a room you can't see into).
local function placeOf(root: BasePart, from: Vector3, i: number, skip: { Instance }): Vector3
	local off = C.offset(root.CFrame, i)
	wallParams.FilterDescendantsInstances = skip
	local r = workspace:Raycast(from, off, wallParams)
	if r then
		return from + off.Unit * math.max((r.Position - from).Magnitude - 1, 0)
	end
	return from + off
end

-- What the wearer's own line from `from` along `look` strikes (server/Gun's cast, breaking
-- nothing: a pane stops this one), if anything within `reach`.
local function struck(p: Player, from: Vector3, look: Vector3, reach: number): Vector3?
	local cast = Game.Gun and Game.Gun.cast
	if typeof(cast) ~= "function" then
		return nil
	end
	local ok, hit = pcall(cast, p, from, look * reach, {
		glass = function(): boolean
			return false
		end,
	})
	return if ok and hit then hit.position else nil
end

-- The shots ----------------------------------------------------------------------------------------

-- What a clone's shot took off whom, once it's known whether it landed.
local function settle(shot: Shot)
	for _, t in shot.took do
		if t.open and t.who and t.who.Parent then
			t.open = false
			t.after = healthOf(t.who)
			t.down = t.who:GetAttribute("BrawlBackAt") ~= nil
		end
	end
end

-- `fn(...)` as clone `a`'s: what it lands is the clone's (its Share, its line in the log).
local function as(a: Acting, fn: (...any) -> ...any, ...: any): ...any
	local was = acting
	acting = { thread = coroutine.running(), by = a.by, i = a.i, shot = a.shot }
	local got = table.pack(pcall(fn, ...))
	acting = was
	settle(a.shot)
	if not got[1] then
		error(got[2], 0)
	end
	return table.unpack(got, 2, got.n)
end

-- The log's line for a shot of `player`'s clone `i` with `weapon` from `at`: a new one. A held
-- button's click (`held`): the line its last click wrote, when that was a moment ago.
local function logged(
	player: Player,
	i: number,
	weapon: string,
	at: Vector3,
	aim: Vector3?,
	held: boolean,
	now: number
): Shot
	for k = if held then #shots else 0, 1, -1 do
		local s = shots[k]
		if s.i == i and s.by == player.Name and s.weapon == weapon and now - s.t < HELD then
			s.t = now
			return s
		end
	end
	fired += 1
	local shot: Shot = { n = fired, t = now, by = player.Name, i = i, weapon = weapon, from = at, aim = aim, took = {} }
	table.insert(shots, shot)
	if #shots > LOG then
		table.remove(shots, 1)
	end
	return shot
end

-- Something of a player's has just been fired, thrown or swung from `from` along `look`: each of
-- their clones that's out does `fire(from, look, i)` from its own place. `what`: the gun's row,
-- or the weapon's name. opts.lob: it's lobbed or thrown (turned level to what the wearer's look
-- struck, its rise kept) · opts.beside: never turned (a swing; a held beam, turned as it burns)
-- · opts.marks: the clients draw it from the shooter (they're told whose clone each is, and with
-- opts.quiet that its gunshot makes no sound) · opts.held: a click of a button held (one line in
-- the log for all of them) · opts.reach: how far the wearer's line is followed.
function Clones.again(
	player: Player,
	what: any,
	from: Vector3,
	look: Vector3,
	fire: (from: Vector3, look: Vector3, i: number) -> (),
	opts: { [string]: any }?
)
	if not inited or not C.On or mine() ~= nil or not fighter(player) or not C.out(player) then
		return
	end
	local root = rootOf(player)
	if not root or look.Magnitude < 0.5 then
		return
	end
	look = look.Unit
	local row = if typeof(what) == "table" then what else nil
	local weapon = if row then tostring(row.Id) else tostring(what)
	local lob = opts ~= nil and opts.lob == true
	local marks = opts ~= nil and opts.marks == true
	local held = opts ~= nil and opts.held == true
	local quiet = if opts and opts.quiet == true then true else nil
	local now = os.clock()
	local aim: Vector3? = nil
	if not (opts and opts.beside) then
		local reach = (opts and tonumber(opts.reach)) or (row and not lob and tonumber(row.Range)) or REACH
		aim = struck(player, from, look, math.clamp(reach, 10, 2000))
	end
	local skip = bodies()
	for i = 1, C.Count do
		local at = placeOf(root, from, i, skip)
		local dir = look
		if aim then
			local to = aim - at
			if to.Magnitude >= C.Converge and to.Unit:Dot(look) >= TURN then
				local level = Vector3.new(to.X, 0, to.Z)
				if not lob then
					dir = to.Unit
				elseif level.Magnitude > 0.5 then
					-- (A lob: turned to it level, its own rise kept: the three arcs come down together.)
					dir = (level.Unit * math.sqrt(math.max(1 - look.Y * look.Y, 0)) + Vector3.new(0, look.Y, 0)).Unit
				end
			end
		end
		local shot = logged(player, i, weapon, at, if dir ~= look then aim else nil, held, now)
		if marks then
			Net.Event:FireAllClients(C.Event, player, i, quiet)
		end
		acting = { thread = coroutine.running(), by = player, i = i, shot = shot }
		local ok, err = pcall(fire, at, dir, i)
		acting = nil
		settle(shot)
		if not ok then
			warn("[Career/Clones] a clone's " .. weapon .. " failed:", err)
		end
	end
	if marks then
		Net.Event:FireAllClients(C.Event)
	end
end

-- The word clone `i` of `player`'s fires as, where a shooter is kept a count of by who they are.
local function word(player: Player, i: number): string
	return "clone " .. tostring(player.UserId) .. " " .. tostring(i)
end

-- Who `player`'s shot in this thread is fired as: a word of the clone's own when one of their
-- clones is firing it (Career/BrawlGuns: what it keeps a count of each shooter's by, and a shot
-- the clients draw from where the server says), else the player.
function Clones.as(player: Player): any
	local a = mine()
	if a and a.by == player then
		return word(player, a.i)
	end
	return player
end

-- The words `player`'s clones' shots are fired as (none for anything that isn't a player).
function Clones.keys(player: any): { any }
	local list = {}
	if typeof(player) == "Instance" and player:IsA("Player") then
		for i = 1, C.Count do
			list[i] = word(player, i)
		end
	end
	return list
end

-- Career/Brawl's `hurt`: `amount` as it lands. A clone's shot (this thread's): its Share of it.
function Clones.scaled(amount: number, victim: any, weapon: string?): number
	local a = mine()
	if not a then
		return amount
	end
	local key = if typeof(victim) == "Instance" then victim elseif typeof(victim) == "table" then victim.key else nil
	local who = if typeof(key) == "Instance" then key else nil
	amount *= share
	local name = if who then tostring(who:GetAttribute("BrawlName") or who.Name) else "?"
	if weapon and weapon ~= a.shot.weapon then
		name ..= " (" .. weapon .. ")"
	end
	for _, t in a.shot.took do
		if t.who == who and t.name == name then
			t.n += 1
			t.amount += amount
			t.open = true
			return amount
		end
	end
	if #a.shot.took < 8 then
		table.insert(
			a.shot.took,
			{ who = who, name = name, n = 1, amount = amount, before = healthOf(who), open = true }
		)
	end
	return amount
end

-- `fn`, to be called later (a shell's landing, a grenade's fuse), as the clone's that's firing
-- now: what it does then is that clone's. `fn` itself when no clone is firing in this thread.
function Clones.bound<T>(fn: T): T
	local a = mine()
	if not a or typeof(fn) ~= "function" then
		return fn
	end
	return (function(...: any): ...any
		return as(a, fn :: any, ...)
	end) :: any
end

-- Something in the air that's kept as a table (a glob, a shell, an orb): `mark` as it's launched,
-- and `run(record, fn, ...)` when it lands is `fn(...)` as the clone's that launched it.
local marked: { [any]: Acting } = setmetatable({}, { __mode = "k" }) :: any

function Clones.mark(record: any)
	local a = mine()
	if a and typeof(record) == "table" then
		marked[record] = a
	end
end

function Clones.run(record: any, fn: (...any) -> ...any, ...: any): ...any
	local a = marked[record]
	if a then
		return as(a, fn, ...)
	end
	local was = mine()
	if not was then
		return fn(...)
	end
	-- (Not a clone's, landed while a clone is firing, as when a new shot sets an old one off: it's
	-- its wearer's own.)
	acting = nil
	local got = table.pack(pcall(fn, ...))
	acting = was
	if not got[1] then
		error(got[2], 0)
	end
	return table.unpack(got, 2, got.n)
end

-- Career/BrawlGuns' held beams, each tick: the line of beam `record`, its shooter's head `head`.
-- A clone's (marked as it came on): from where the clone stands now, turned to `at` (the point
-- its wearer's beam is aimed through) by shared BrawlClones' `turned`; `dir` is the wearer's look
-- at their last click. Anybody else's: as given.
local skipList: { Instance } = {}
local skipAt = 0

function Clones.beam(record: any, head: BasePart, from: Vector3, dir: Vector3, at: any): (Vector3, Vector3)
	local a = marked[record]
	local root = if a then rootOf(a.by) else nil
	if not a or not root then
		return from, dir
	end
	local now = os.clock()
	if now >= skipAt then
		skipAt = now + SKIP_EVERY
		skipList = bodies()
	end
	local place = placeOf(root, head.Position, a.i, skipList)
	return place, C.turned(place, dir, at)
end

-- A swing (Career/Brawl's melee: the bat, bare hands, the axe) from `root` along `look`: each clone
-- swings from its place, at the nearest rival in front of it within `range` with nothing solid
-- between.
function Clones.swing(player: Player, weapon: string, root: BasePart, look: Vector3, range: number)
	local B = Game and Game.Brawl
	if not B then
		return
	end
	Clones.again(player, weapon, root.Position, look, function(from: Vector3, dir: Vector3)
		local best: any, bestD = nil, range
		for _, r in B.rivals(player) do
			local off = r.root.Position - from
			local f = Vector3.new(off.X, 0, off.Z)
			local facing = if f.Magnitude > 0.1 then dir:Dot(f.Unit) else 1
			if off.Magnitude < bestD and facing > 0.35 then
				best, bestD = r, off.Magnitude
			end
		end
		if not best then
			return
		end
		local to = best.root.Position - from
		if to.Magnitude > 0.5 then
			wallParams.FilterDescendantsInstances = bodies()
			if workspace:Raycast(from, to * 0.95, wallParams) then
				return
			end
		end
		Net.Event:FireAllClients(
			"Sfx",
			"Slap",
			best.root.Position,
			{ Volume = 0.6, PlaybackSpeed = if weapon == "Punch" then 1.05 else 0.6, RollOffMaxDistance = 70 }
		)
		B.hit(player, best.who, weapon)
	end, { beside = true })
end

-- server/Gun.use's hand-off: gun `gun` has just been fired from `from` along `look`, and
-- `fire(from, look)` fires it again from somewhere else.
function Clones.gun(player: Player, gun: any, from: Vector3, look: Vector3, fire: (Vector3, Vector3) -> ())
	local arsenal: string? = gun.Arsenal
	if LATER[arsenal or ""] then
		return
	end
	-- (The brawl's own guns, Career/BrawlGuns' and Career/BrawlWeird's: a row's Arsenal is its id.)
	local brawl = arsenal ~= nil and string.sub(arsenal, 1, 5) == "Brawl"
	local beam = gun.Beam == true
	Clones.again(player, gun, from, look, fire, {
		lob = gun.Lob ~= nil and gun.Lob ~= false,
		-- (A held beam: this click keeps the clone's on, beside the wearer's; `beam` turns it.)
		beside = beam,
		held = beam,
		-- (The clients are told whose clone each is: every gun but the arsenal's, which is drawn
		-- from where the server says, and a held beam, which they draw a copy of themselves.)
		marks = (arsenal == nil or brawl) and not beam,
		quiet = brawl and (tonumber(gun.Pace) or tonumber(gun.Cooldown) or 1) < C.Fast,
	})
end

-- Contract -----------------------------------------------------------------------------------------

function Clones.init(game_: any, _out: any?, _context: any?)
	if inited then
		return
	end
	Game = game_
	if not C.On then
		return -- (BRAWL_CLONES is off, or there's no brawl in this build: nothing here)
	end
	inited = true
	C.server = Clones -- (shared BrawlClones' hooks: the places a shot is taken ask it, and it asks here)
	groups()
	Players.PlayerRemoving:Connect(function(p)
		lastAct[p], lastWhat[p], denied[p] = nil, nil, nil
	end)
	local acc, since = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < TICK then
			return
		end
		since += acc
		acc = 0
		local ok, err = pcall(lend)
		if not ok then
			warn("[Career/Clones] lend:", err)
		end
		if since >= GROUPS_EVERY then
			since = 0
			groups()
		end
	end)
end

function Clones.start(_out: any?)
	if inited then
		allOff("a new job")
	end
end

function Clones.clear()
	if inited then
		allOff("the job's over")
	end
end

function Clones.stop()
	if inited then
		allOff("the session's over")
	end
end

function Clones.rebuild(_out: any?)
	if inited then
		allOff("a new town")
	end
end

function Clones.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "BrawlClones" then
		return nil
	end
	if not inited then
		return true
	end
	if value.act == "toggle" then
		local t = os.clock()
		if t - (lastAct[player] or -99) < TOGGLE_GAP then
			return true
		end
		lastAct[player] = t
		toggle(player, nil)
	end
	return true
end

-- Studio -------------------------------------------------------------------------------------------

local function round(v: Vector3): string
	return string.format("(%.0f, %.0f, %.0f)", v.X, v.Y, v.Z)
end

function Clones.debug(d: { [string]: any })
	d.clones = function(player: Player, arg: any): string
		if not C.On then
			return "no clone ring in this build (shared BrawlClones' BRAWL_CLONES is off, or there's no brawl)"
		elseif not inited then
			return "the clone ring's part isn't running"
		end
		local what, rest = string.match(string.lower(tostring(arg or "")), "^(%a*)%s*(.-)%s*$")
		if what == "on" or what == "off" then
			local ok, why = toggle(player, what == "on")
			return if ok then "the ring: " .. why else "can't: " .. why
		elseif what == "share" then
			share = math.clamp(tonumber(rest) or C.Share, 0, 4)
			return string.format("a clone's shot does %.2f of yours (the module's Share: %.2f)", share, C.Share)
		end
		local lines = {
			string.format(
				"the ring: %d clones, %d to a side and %d ahead · a clone's shot does %.2f of yours · brawl on: %s",
				C.Count,
				C.Side,
				C.Ahead,
				share,
				tostring(Game.Brawl ~= nil and Game.Brawl.on() == true)
			),
		}
		for _, p in Players:GetPlayers() do
			local root = rootOf(p)
			local line = string.format(
				"%s: fighter %s · square %s · worn %s · clones out %s · last: %s",
				p.Name,
				tostring(fighter(p)),
				tostring(p:GetAttribute(C.Have)),
				tostring(p:GetAttribute(C.Attr)),
				tostring(C.out(p)),
				lastWhat[p] or "nothing"
			)
			if root and C.worn(p) then
				local at = {}
				for i = 1, C.Count do
					table.insert(at, tostring(i) .. " " .. round(root.Position + C.offset(root.CFrame, i)))
				end
				line ..= string.format(
					"\n  body at %s going %.0f studs/s · clones %s: %s",
					round(root.Position),
					root.AssemblyLinearVelocity.Magnitude,
					-- (Away while the wearer's down or sat in something: no bodies, no shots.)
					if C.out(p) then "at" else "away, their places would be",
					table.concat(at, " · ")
				)
			end
			table.insert(lines, line)
		end
		table.insert(lines, string.format("clone shots fired: %d · the last %d, oldest first:", fired, #shots))
		local now = os.clock()
		for _, s in shots do
			local took = {}
			for _, t in s.took do
				local landed = if t.before and t.after
					then (if t.down
						then string.format(" (%.0f → down)", t.before)
						elseif t.after < t.before then string.format(" (%.0f → %.0f)", t.before, t.after)
						else " (nothing: it didn't land)")
					else ""
				local blows = if t.n > 1 then string.format(" in %d", t.n) else ""
				table.insert(took, string.format("%s −%.0f%s%s", t.name, t.amount, blows, landed))
			end
			table.insert(
				lines,
				string.format(
					"  #%d %.1f s ago · %s's clone %d · %s from %s, %s · %s",
					s.n,
					now - s.t,
					s.by,
					s.i,
					s.weapon,
					round(s.from),
					if s.aim then "at what theirs struck " .. round(s.aim) else "beside theirs",
					if #took > 0 then table.concat(took, ", ") else "hit nobody (yet)"
				)
			)
		end
		return table.concat(lines, "\n")
	end
end

return Clones
