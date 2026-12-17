-- ModuleScript → Server.Nights.Career.BrawlBurger
-- The town brawl's cheeseburger gun (Shared.BrawlBurger: the owner's words, the switch, the row
-- and the numbers). A part of Career: init / start / clear / stop / debug. Not in the parts list
-- at all with the switch off.
--
-- Whose it is: nobody's. Never sold, saved or armed; while a brawl has you (your "Brawl"
-- attribute) your "Gear_BrawlBurger" attribute is true, and that is the whole loan: the hotbar
-- shows its square, server/Gun lets you fire it (Data.ownsGear reads the attribute), and its
-- model goes in your hand through Items.registerProp. Endless ammunition: its row is Unlimited.
--
-- What a pull does (server/Gun.use has checked the click and its cooldown, then calls the hook,
-- Gun.arsenalFor.BrawlBurger, with the row's Pellets). Nothing happens with no brawl on.
--   1. Each burger is a straight line from the eyes, up to the row's Spread degrees off the aim,
--      flown at the row's Speed. No part is made for it: it's { where from, which way, how far,
--      when }.
--   2. The world, once, as it leaves: one ray down the whole line finds the first solid thing in
--      its way (a wall, the ground, a car; not a fighter, a turret, the shooter's own ride,
--      anything that doesn't collide or is all but invisible) and so how far it will get. The
--      clients are told with the pull, and end it there themselves: nothing more is sent for a
--      burger that meets the world.
--   3. The fighters, as it flies: STEP times a second every burger in the air is moved on, and
--      the first rival (Career/Brawl.rivals: the fighters on their feet and the turrets that
--      aren't the shooter's) whose middle its line passed within Touch studs of on that stretch
--      takes Shared's Hit (Brawl.hit, the shooter named) and ends it: a burger lands on one
--      fighter and is gone. Brawl's own rules hold (the shield, a dodge, a fallen fighter: the
--      burger is spent on them all the same). It hurts fighters and turrets only: a house or a
--      car stops it and takes nothing but the mark.
-- Nothing runs while no burger is in the air.
--
-- To the clients (Net.Event, kind Shared.BrawlBurger.Event; client Career/BrawlBurger draws it):
--   "fire", shooter?, first id, from, muzzle, { { d = way, s = how far, n = the face it ends on?,
--           p = the part? } }                      (a pull: ids count up from the first)
--   "ate", { id }, { how far along its line }      (these landed on somebody: gone, there)
--   "clear"                                        (the brawl's over: whatever's in the air goes)
-- (shooter nil: the debug command's stand-in shooters, drawn as somebody else's.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Burger = require(ReplicatedStorage.Shared.BrawlBurger)
local Look = require(script.Parent.BrawlBurgerLook)

local BrawlBurger = {}

local ROW: any = Burger.Row
local EVENT: string = Burger.Event
local B: any = Shared.Brawl or {}
local ATTR: string = B.Attr or "Brawl"
local GUN_FRAME = CFrame.Angles(-math.pi / 2, 0, 0) -- (server/Gun's: the gun's frame in the hand)
local PASSES = 4 -- things a burger may go through that aren't in its way (unseen walls)
local SEEN = 0.9 -- (server/Gun.cast's: a part this clear or clearer isn't a wall to a shot)
local STEP = 1 / 20 -- seconds between two looks at who the burgers in the air have reached
local MOST = 2400 -- burgers in the air at once, everybody's: past that the oldest are let go

local Game: any = nil
local inited = false
local tip = Vector3.new(0, 0.17, -2.32) -- (the muzzle in the gun's own frame: BrawlBurgerLook's)
local seq = 0
local air: { any } = {} -- the burgers in the air: { id, by, from, dir, dist, t0, gone }
local stepConn: RBXScriptConnection? = nil
local since = 0
local storm = 0 -- (the debug command's run: a new one, or `stop`, ends the last)
local watching: { any }? = nil -- (the debug command's volley: what became of each)
local tally = { Pulls = 0, Fired = 0, Landed = 0, Spent = 0, Most = 0, Steps = 0, Ms = 0, Worst = 0, FireMs = 0 }

-- Helpers ----------------------------------------------------------------------------------------------

-- Career/Brawl while a brawl is on.
local function brawl(): any?
	local Br = Game and Game.Brawl
	return if Br and Br.on() then Br else nil
end

-- The world alone: not a fighter, a turret, a creature or the fire.
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
wallParams.IgnoreWater = true

local function refreshWalls(Br: any, by: Player)
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, r in Br.rivals(nil) do
		table.insert(skip, r.model)
	end
	local things = Br.things
	for _, x in if things then things.own(by) else {} do
		table.insert(skip, x)
	end
	-- (Fired from a moped's saddle, Career/Moped's GunSeat: the moped under them is no wall to it.)
	local h = by.Character and by.Character:FindFirstChildOfClass("Humanoid")
	local seat = h and h.SeatPart
	local ride = if seat and seat:GetAttribute("GunSeat") then seat:FindFirstAncestorOfClass("Model") else nil
	if ride then
		table.insert(skip, ride)
	end
	for _, name in { "Minions", "Flames" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	wallParams.FilterDescendantsInstances = skip
end

-- The first solid thing between `a` and `b` (refreshWalls first): where, what, and its face.
local function wall(a: Vector3, b: Vector3): (Vector3?, BasePart?, Vector3?)
	local from = a
	for _ = 1, PASSES do
		local d = b - from
		if d.Magnitude < 0.05 then
			return nil, nil, nil
		end
		local r = workspace:Raycast(from, d, wallParams)
		if not r then
			return nil, nil, nil
		end
		local part = r.Instance
		if part:IsA("BasePart") and part.Transparency < SEEN then
			return r.Position, part, r.Normal
		end
		from = r.Position + d.Unit * 0.05 -- (an unseen wall: through it, and on)
	end
	return nil, nil, nil
end

-- Where the gun's muzzle is as the clients hold it: the eyes at `from`, down `look`.
local function muzzleOf(from: Vector3, look: Vector3): Vector3
	local up = if math.abs(look.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	return (CFrame.lookAt(from, from + look, up) * Burger.Hold):PointToWorldSpace(tip)
end

-- Who an event names as the shooter: the player; nil for the debug command's stand-in shooters.
local function shown(as: any): Player?
	return if typeof(as) == "Instance" then as else nil
end

-- The burgers in the air ---------------------------------------------------------------------------

-- Every burger in the air moved on to now: who each reached on the way, and which are done.
local function step()
	local Br = brawl()
	if not Br then
		return
	end
	local t = os.clock()
	local rivalsOf: { [Player]: { any } } = {}
	local ateIds: { number } = {}
	local ateAt: { number } = {}
	local touch: number = Burger.Touch
	local i = 1
	while i <= #air do
		local b = air[i]
		local s1 = math.min((t - b.t0) * ROW.Speed, b.dist)
		local rivals = rivalsOf[b.by]
		if not rivals then
			rivals = Br.rivals(b.by)
			rivalsOf[b.by] = rivals
		end
		-- (The nearest along its line of those it passed on this stretch.)
		local best: any, bestK = nil, math.huge
		for _, r in rivals do
			local to: Vector3 = r.root.Position - b.from
			local k = to:Dot(b.dir)
			if k > b.gone and k <= s1 and k < bestK and (to - b.dir * k).Magnitude <= touch then
				best, bestK = r, k
			end
		end
		local over = false
		if best then
			local h = best.model:FindFirstChildOfClass("Humanoid")
			local before = if h then h.Health else nil
			local ok, landed = pcall(Br.hit, b.by, best.who, ROW.Id)
			if not ok then
				warn("[Career/BrawlBurger] a burger's landing failed:", landed)
			end
			tally.Landed += 1
			table.insert(ateIds, b.id)
			table.insert(ateAt, bestK)
			if b.note then
				b.note.on = best.model.Name
				b.note.after = bestK
				b.note.landed = ok and landed == true
				b.note.before = before
				b.note.now = if h then h.Health else nil
			end
			over = true
		elseif s1 >= b.dist then
			tally.Spent += 1
			if b.note then
				b.note.done = true
			end
			over = true
		end
		if over then
			air[i] = air[#air]
			air[#air] = nil
		else
			b.gone = s1
			i += 1
		end
	end
	if #ateIds > 0 then
		Net.Event:FireAllClients(EVENT, "ate", ateIds, ateAt)
	end
	local ms = (os.clock() - t) * 1000
	tally.Steps += 1
	tally.Ms += ms
	tally.Worst = math.max(tally.Worst, ms)
end

local function arm()
	if stepConn then
		return
	end
	since = 0
	stepConn = RunService.Heartbeat:Connect(function(dt: number)
		since += dt
		if since < STEP then
			return
		end
		since = 0
		step()
		if #air == 0 or not brawl() then
			table.clear(air)
			if stepConn then
				stepConn:Disconnect()
				stepConn = nil
			end
		end
	end)
end

-- server/Gun.use's hook: (player, row, from, look, inRound, rounds). `as`: who it's fired as
-- (the debug command's stand-in shooters; the player otherwise). `notes`: the debug command's
-- (a table per burger, filled in as each ends).
local function fire(
	player: Player,
	_row: any,
	from: Vector3,
	look: Vector3,
	_inRound: boolean?,
	n: number?,
	as: any?,
	notes: { any }?
)
	local Br = brawl()
	if not Br then
		return -- (it's the brawl's: with none on a click does nothing)
	end
	local t = os.clock()
	local count = math.clamp(n or ROW.Pellets, 1, 12)
	refreshWalls(Br, player)
	local first = seq + 1
	local sent = table.create(count)
	for i = 1, count do
		local dir: Vector3 = Game.Gun.spread(look, ROW.Spread)
		local at, part, normal = wall(from, from + dir * ROW.Range)
		local dist = if at then (at - from).Magnitude else ROW.Range
		seq += 1
		local b: any = { id = seq, by = player, from = from, dir = dir, dist = dist, t0 = t, gone = 0 }
		if notes then
			b.note = { way = dir, dist = dist, stopped = if part then part.Name else nil }
			notes[i] = b.note
		end
		if #air >= MOST then
			table.remove(air, 1) -- (the oldest: let go, as far as anybody's hurt by it)
		end
		table.insert(air, b)
		sent[i] = { d = dir, s = dist, n = normal, p = part }
	end
	local who = if as == nil then player else as
	Net.Event:FireAllClients(EVENT, "fire", shown(who), first, from, muzzleOf(from, look), sent)
	arm()
	tally.Pulls += 1
	tally.Fired += count
	tally.Most = math.max(tally.Most, #air)
	tally.FireMs += (os.clock() - t) * 1000
end

-- Whatever's in the air goes, here and on every client: a job's start and end, the brawl's end.
local function drop()
	storm += 1
	local any = #air > 0
	table.clear(air)
	if stepConn then
		stepConn:Disconnect()
		stepConn = nil
	end
	if any then
		Net.Event:FireAllClients(EVENT, "clear")
	end
end

-- In the hand ----------------------------------------------------------------------------------------
-- (Career/BrawlGuns' own way with its five, said again for this one.)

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

-- The gun into `character`'s hand while it's theirs: "HeldBrawlBurger" as every held prop is,
-- with the marks client/Avatar's two hands and client/Gun's muzzle look for.
local function hold(character: Model, hand: BasePart, isR6: boolean)
	local owner = Players:GetPlayerFromCharacter(character)
	if not owner or not Game.Data.ownsGear(owner, ROW.Id) or character:FindFirstChild("Held" .. ROW.Id) then
		return
	end
	local m, handle, at = Look.build()
	m.Name = "Held" .. ROW.Id
	m:SetAttribute("Item", ROW.Id)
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
	mark(handle, "AimSupport", pivot * CFrame.new(0, at.Y - 0.26, at.Z * 0.45))
	mark(handle, "Muzzle", pivot * CFrame.new(at))
	m.Parent = character
end

-- Theirs or not any more: into the hand, or out of it.
local function carry(p: Player)
	local c = p.Character
	if not c then
		return
	end
	if Game.Data.ownsGear(p, ROW.Id) then
		local hand, isR6 = handOf(c)
		if hand then
			local ok, err = pcall(hold, c, hand, isR6)
			if not ok then
				warn("[Career/BrawlBurger] the gun in hand failed:", err)
			end
		end
	else
		local held = c:FindFirstChild("Held" .. ROW.Id)
		if held then
			held:Destroy()
		end
	end
end

-- The loan: theirs while the brawl has `p` (its "Brawl" attribute), not the moment it hasn't.
local function lend(p: Player)
	local want = if p:GetAttribute(ATTR) == true then true else nil
	local attr = Config.gearAttr(ROW.Id)
	if p:GetAttribute(attr) ~= want then
		p:SetAttribute(attr, want)
	end
end

local function watch(p: Player)
	p:GetAttributeChangedSignal(Config.gearAttr(ROW.Id)):Connect(function()
		carry(p)
	end)
	p:GetAttributeChangedSignal(ATTR):Connect(function()
		lend(p)
	end)
	lend(p)
end

-- A still copy for the hotbar square's picture (client UI/ItemView), its muzzle, and the burger
-- the clients throw copies of.
local function publish()
	local folder = ReplicatedStorage:FindFirstChild("ItemModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ItemModels"
		folder.Parent = ReplicatedStorage
	end
	local m, _, at = Look.build()
	tip = at
	if folder:FindFirstChild(ROW.Id) then
		m:Destroy()
	else
		m.Parent = folder
	end
	if not ReplicatedStorage:FindFirstChild(Burger.Model) then
		Look.burger().Parent = ReplicatedStorage
	end
end

function BrawlBurger.start(_out: any?)
	drop()
end

function BrawlBurger.clear()
	drop()
end

function BrawlBurger.stop()
	drop()
end

function BrawlBurger.init(game_: any, _out: any?, _ctx: any?)
	if inited or not Burger.On then
		return
	end
	inited = true
	Game = game_
	-- (What it takes off a rival: into the brawl's own table, by name, so Career/Brawl.hit counts
	-- it as it does every other weapon's.)
	if B.Hit and B.Hit[ROW.Id] == nil then
		B.Hit[ROW.Id] = Burger.Hit
	end
	publish()
	if Game.Gun then
		Game.Gun.arsenalFor[ROW.Arsenal] = fire
	end
	Game.Items.registerProp(ROW.Id, hold)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
end

-- Debug --------------------------------------------------------------------------------------------------
--   night career burger                     the switch, who has it, what's been thrown and what it cost
--   night career burger numbers             every number of the row
--   night career burger "fire [n] [yaw] [pitch]"   one pull of `n` burgers (the row's Pellets) from
--                                           your head at the nearest rival (`yaw` degrees to their
--                                           side and `pitch` over them: 0 0). They take time to
--                                           get there: `last` says what became of each
--   night career burger last                the last `fire`'s burgers: how far each went, what it
--                                           ended on, who it landed on and what that took
--   night career burger "storm [shooters] [seconds]"   stand-in shooters round you (4, for 6 s), each
--                                           pulling at the gun's own pace at the nearest rival,
--                                           or down your look. The hits are yours.
--   night career burger stop                the storm over

local function round1(n: number): number
	return math.floor(n * 10 + 0.5) / 10
end

local function swung(look: Vector3, yaw: number, pitch: number): Vector3
	local out = CFrame.Angles(0, math.rad(yaw), 0):VectorToWorldSpace(look)
	local f = Vector3.new(out.X, 0, out.Z)
	if pitch ~= 0 and f.Magnitude > 0.01 then
		local up = math.atan2(out.Y, f.Magnitude) + math.rad(pitch)
		out = f.Unit * math.cos(up) + Vector3.new(0, math.sin(up), 0)
	end
	return out.Unit
end

local function nearest(Br: any, player: Player, at: Vector3): any?
	local best, bestD = nil, math.huge
	for _, r in Br.rivals(player) do
		local gap = (r.root.Position - at).Magnitude
		if gap < bestD and gap > 1 then
			best, bestD = r, gap
		end
	end
	return best
end

local function debugNumbers(): { string }
	return {
		string.format(
			"%s (%s): %d burgers every %.2fs (%.0f a second on paper) · %d off a rival's %d each",
			ROW.Id,
			ROW.Title,
			ROW.Pellets,
			ROW.Cooldown,
			ROW.Pellets / ROW.Cooldown,
			Burger.Hit,
			B.Health or 0
		),
		string.format(
			"up to %.1f° off the aim · %d studs a second, flat, for %d studs (%.1f s) · lands within %.1f studs of a middle",
			ROW.Spread,
			ROW.Speed,
			ROW.Range,
			ROW.Range / ROW.Speed,
			Burger.Touch
		),
		string.format(
			"looked at %d times a second · %d in the air at the most · the burger: %s",
			math.floor(1 / STEP + 0.5),
			MOST,
			if ReplicatedStorage:FindFirstChild(Burger.Model)
					and ReplicatedStorage[Burger.Model]:IsA("MeshPart")
				then "the store's mesh"
				else "the lump (no template in the store)"
		),
	}
end

local function debugLast(): any
	local notes = watching
	if not notes then
		return "last: nothing fired with `fire` yet"
	end
	local out = {}
	for i, k in notes do
		local what: string
		if k.on then
			what = string.format(
				"landed on %s after %.0f studs (%.2f s) for %d: %s → %s%s",
				k.on,
				k.after,
				k.after / ROW.Speed,
				Burger.Hit,
				if k.before then tostring(round1(k.before)) else "?",
				if k.now then tostring(round1(k.now)) else "?",
				if k.landed then "" else " (it didn't land: protected, down or mid-roll)"
			)
		elseif k.done then
			what = string.format(
				"went %.0f studs (%.2f s) and ended %s",
				k.dist,
				k.dist / ROW.Speed,
				if k.stopped then "on " .. k.stopped else "at its reach"
			)
		else
			what = string.format("still in the air (%.0f studs to go to %s)", k.dist, k.stopped or "its reach")
		end
		table.insert(out, string.format("burger %d: %s", i, what))
	end
	return out
end

local function debugFire(player: Player, head: BasePart, words: { string }): any
	local Br = brawl()
	if not Br then
		return "fire: no brawl on"
	end
	local from = head.Position
	local target = nearest(Br, player, from)
	local look = head.CFrame.LookVector
	if target then
		look = (target.root.Position - from).Unit
	end
	look = swung(look, tonumber(words[3]) or 0, tonumber(words[4]) or 0)
	local notes: { any } = {}
	local n = tonumber(words[2]) or ROW.Pellets
	fire(player, ROW, from, look, true, n, nil, notes)
	watching = notes
	return string.format(
		"fire: %d burger(s) from %.0f, %.0f, %.0f%s · `night career burger last` once they've landed",
		#notes,
		from.X,
		from.Y,
		from.Z,
		if target
			then string.format(" at %s, %.0f studs off", target.model.Name, (target.root.Position - from).Magnitude)
			else " down your look"
	)
end

local function debugStorm(player: Player, head: BasePart, words: { string }): string
	local Br = brawl()
	if not Br then
		return "storm: no brawl on"
	end
	local shooters = math.clamp(math.floor(tonumber(words[2]) or 4), 1, 8)
	local secs = math.clamp(tonumber(words[3]) or 6, 1, 30)
	storm += 1
	local mine = storm
	for k = 1, shooters do
		task.spawn(function()
			local t0 = os.clock()
			local a = (k / shooters) * math.pi * 2
			while storm == mine and os.clock() - t0 < secs and head.Parent and brawl() do
				local from = head.Position + Vector3.new(math.cos(a) * 8, 1, math.sin(a) * 8)
				local target = nearest(Br, player, from)
				local look = if target then (target.root.Position - from).Unit else head.CFrame.LookVector
				-- (Every other shooter throws at the sky: the long way, the most in the air.)
				if k % 2 == 0 then
					look = swung(look, 0, 25)
				end
				local ok, err = pcall(fire, player, ROW, from, look, true, ROW.Pellets, "storm" .. k)
				if not ok then
					warn("[Career/BrawlBurger] storm:", err)
				end
				task.wait(ROW.Cooldown)
			end
		end)
	end
	return string.format(
		"storm: %d shooter(s) for %ds, %d burgers every %.2fs each",
		shooters,
		secs,
		ROW.Pellets,
		ROW.Cooldown
	)
end

function BrawlBurger.debug(d: { [string]: any })
	d.burger = function(player: Player, arg: any): any
		local words = string.split(if type(arg) == "string" then arg else "", " ")
		local cmd = words[1]
		if cmd == "numbers" then
			return debugNumbers()
		elseif cmd == "last" then
			return debugLast()
		elseif cmd == "stop" then
			storm += 1
			return "storm over"
		elseif cmd == "fire" or cmd == "storm" then
			local c = player.Character
			local head = c and c:FindFirstChild("Head")
			if not head or not head:IsA("BasePart") then
				return cmd .. ": no body"
			end
			return if cmd == "fire" then debugFire(player, head, words) else debugStorm(player, head, words)
		end
		local have = {}
		for _, p in Players:GetPlayers() do
			table.insert(
				have,
				string.format(
					"%s: theirs %s, its model on them %s, fighter %s",
					p.Name,
					tostring(Game.Data.ownsGear(p, ROW.Id)),
					tostring(p.Character ~= nil and p.Character:FindFirstChild("Held" .. ROW.Id) ~= nil),
					tostring(p:GetAttribute(ATTR))
				)
			)
		end
		return {
			On = Burger.On,
			Brawl = brawl() ~= nil,
			Hit = Burger.Hit,
			Have = have,
			InTheAir = #air,
			MostInTheAir = tally.Most,
			Pulls = tally.Pulls,
			Fired = tally.Fired,
			Landed = tally.Landed,
			Spent = tally.Spent,
			MsAPull = if tally.Pulls > 0 then math.floor(tally.FireMs / tally.Pulls * 1000 + 0.5) / 1000 else 0,
			MsAStep = if tally.Steps > 0 then math.floor(tally.Ms / tally.Steps * 1000 + 0.5) / 1000 else 0,
			MsWorstStep = math.floor(tally.Worst * 100 + 0.5) / 100,
		}
	end
end

return BrawlBurger
