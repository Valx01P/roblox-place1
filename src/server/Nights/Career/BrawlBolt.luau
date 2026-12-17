-- ModuleScript → Server.Nights.Career.BrawlBolt
-- The town brawl's lightning gun (the switch, the row, every number and the bolt's shape:
-- Shared.BrawlBolt; 2026-12-17, the owner: "another good weapon would be one that shoots massive
-- bolts of green lighting, very far reaching, and it splits apart widely into other pieces and
-- directions, each the same strength as the original, it's like a more powerful middair tesla").
-- Listed in Career's PARTS only while that switch and the brawl are on, after Career/Brawl.
--
-- Whose it is. As the brawl's other guns (Career/BrawlGuns: the same shape, apart): a fighter has
-- it for exactly as long as Career/Brawl has them enrolled. This follows the player's "Brawl"
-- attribute and sets or clears "Gear_BrawlBolt" with it. Nothing else ever sets that: the row
-- isn't in Config.Gear, so no store sells it, no save holds it and a tester isn't handed it. In
-- the hand: a model from Career/BrawlBoltLook, built when the attribute comes and destroyed when
-- it goes; a still copy in ReplicatedStorage.ItemModels is the hotbar square's picture.
--
-- What a shot does (server/Gun.use has checked the click and its cooldown, then calls the hook,
-- Gun.arsenalFor.BrawlBolt). Nothing happens with no brawl on. All of it at once, in the click's
-- own frame: nothing is stepped afterwards, and nothing runs while nobody fires.
--   1. The bolt's shape: Shared's `tree`, from a seed drawn here. The trunk starts at the eyes and
--      runs down the aim, so it's on the crosshair; every client makes the same tree from the
--      same seed.
--   2. The walls. Each branch, parents first, is cast one straight stretch at a time against the
--      world (as the Tesla gun's bolt is, Career/Arsenal's `tesla`): it stops at the first solid
--      thing it meets: a wall, a roof, the ground, a car. A branch whose parent stopped short of
--      the knee it leaves from leaves from where that stopped instead (Shared's `place`): a bolt
--      that strikes something bursts there into every branch it still had to throw, and the
--      ones headed on into what it struck go nowhere. What isn't in its way: fighters and
--      turrets (it goes through them and on, striking each), the shooter's own ride, anything
--      that doesn't collide, anything all but invisible (the town's unseen edges).
--   3. Who it strikes. Every rival (Career/Brawl.rivals: the fighters on their feet and the
--      turrets that aren't the shooter's) whose middle is within Touch studs of any stretch of
--      any branch, as far as that branch got: Brawl.hit with the shooter named, Shared's Hit off
--      them. Once a shot, however many branches touched them: every branch is the whole bolt,
--      and none adds to another (the Tesla gun's rule: more of it is more sky covered, not a
--      harder hit). The lightning jumps the last few studs: nothing is asked about a wall between
--      the stretch and the fighter, so a corner 6 studs from where it ran is no cover. Brawl's
--      own rules hold (the shield, a dodge, a fallen fighter), and it can't reach its owner.
--      It hurts fighters and turrets only: a house or a car stops it and takes nothing.
--
-- To the clients (Net.Event, kind Shared.BrawlBolt.Event; client Career/BrawlBolt draws it):
--   "bolt", shooter?, seed, from, look, muzzle, cuts (a buffer: two bytes a branch), { where each
--           struck fighter stood }
--   "clear"                                       (the brawl's over: whatever's still lit goes)
-- (shooter nil: the debug command's stand-in shooters, drawn as somebody else's.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Bolt = require(ReplicatedStorage.Shared.BrawlBolt)
local Look = require(script.Parent.BrawlBoltLook)

local BrawlBolt = {}

local ROW: any = Bolt.Row
local T = Bolt.Tree
local EVENT: string = Bolt.Event
local B: any = Shared.Brawl or {}
local ATTR: string = B.Attr or "Brawl"
local GUN_FRAME = CFrame.Angles(-math.pi / 2, 0, 0) -- (server/Gun's: the gun's frame in the hand)
local PASSES = 4 -- things a stretch may go through that aren't in its way (unseen walls)
local SEEN = 0.9 -- (server/Gun.cast's: a part this clear or clearer isn't a wall to a shot)

local Game: any = nil
local inited = false
local rng = Random.new()
local tip = Vector3.new(0, 0.22, -2.5) -- (the muzzle in the gun's own frame: BrawlBoltLook's)
local storm = 0 -- (the debug command's run: a new one, or `stop`, ends the last)
local lit = false -- (a bolt's gone out since the last "clear")
local last: any = nil -- (the last shot's report: `night career thunder last`)
local tally = { Shots = 0, Branches = 0, Stretches = 0, Struck = 0, Ms = 0, Worst = 0 }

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

-- The first solid thing between `a` and `b` (refreshWalls first): where, and what.
local function wall(a: Vector3, b: Vector3): (Vector3?, BasePart?)
	local from = a
	for _ = 1, PASSES do
		local d = b - from
		if d.Magnitude < 0.05 then
			return nil, nil
		end
		local r = workspace:Raycast(from, d, wallParams)
		if not r then
			return nil, nil
		end
		local part = r.Instance
		if part:IsA("BasePart") and part.Transparency < SEEN then
			return r.Position, part
		end
		from = r.Position + d.Unit * 0.05 -- (an unseen wall: through it, and on)
	end
	return nil, nil
end

-- How near `p` is to the stretch from `a` to `b`, and the spot on it that's nearest
-- (Career/Arsenal's, the Tesla gun's test).
local function nearOn(p: Vector3, a: Vector3, b: Vector3): (number, Vector3)
	local ab = b - a
	local len2 = ab:Dot(ab)
	local k = if len2 > 0.0001 then math.clamp((p - a):Dot(ab) / len2, 0, 1) else 0
	local at = a + ab * k
	return (p - at).Magnitude, at
end

-- Where the gun's muzzle is as the clients hold it: the eyes at `from`, down `look`.
local function muzzleOf(from: Vector3, look: Vector3): Vector3
	local up = if math.abs(look.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	return (CFrame.lookAt(from, from + look, up) * Bolt.Hold):PointToWorldSpace(tip)
end

-- Who an event names as the shooter: the player; nil for the debug command's stand-in shooters.
local function shown(as: any): Player?
	return if typeof(as) == "Instance" then as else nil
end

local function length(points: { Vector3 }): number
	local len = 0
	for i = 2, #points do
		len += (points[i] - points[i - 1]).Magnitude
	end
	return len
end

-- The bolt --------------------------------------------------------------------------------------------

-- The bolt for `seed` from `from` down `look`, as far as the world lets it go (refreshWalls
-- first). Returns Shared's tree with every branch's `points` cut to where it got (none: it never
-- left), what to send the clients of that, and for each branch what it would have been and what
-- stopped it.
local function grown(seed: number, from: Vector3, look: Vector3): ({ any }, buffer, { any })
	local list = Bolt.tree(seed, from, look)
	local cuts = buffer.create(Bolt.Slots * 2)
	local told: { any } = {}
	for i, br: any in list do
		local info: any = {
			whole = length(br.points),
			went = 0,
			off = if br.parent > 0 then math.deg(math.acos(math.clamp(br.dir:Dot(list[br.parent].dir), -1, 1))) else 0,
		}
		told[i] = info
		local half = 0
		if Bolt.place(list, i) then
			local pts: { Vector3 } = br.points
			local gone = 0
			half = Bolt.Whole
			for k = 2, #pts do
				local a, b = pts[k - 1], pts[k]
				tally.Stretches += 1
				local at, part = wall(a, b)
				if at then
					gone += (at - a).Magnitude
					-- (Rounded down, so nobody's copy of it pokes through what stopped it; one
					-- that got nowhere at all never left.)
					half = math.min(math.floor(gone * 2), Bolt.Whole - 1)
					if half < 2 then
						half = 0
					end
					info.ended = "stopped by " .. (if part then part.Name else "something")
					break
				end
				gone += (b - a).Magnitude
			end
			info.went = if half == 0 then 0 else gone
		end
		info.burst = br.burst == true
		if half == 0 then
			info.ended = if info.ended then "never left: " .. info.ended else "never left"
		elseif half == Bolt.Whole then
			info.ended = "to its reach"
		end
		Bolt.crop(list, i, half)
		buffer.writeu16(cuts, (i - 1) * 2, half)
	end
	return list, cuts, told
end

-- Which stretch of `list` (grown) is nearest `p`, if any is within Touch: how near, where on it,
-- which branch.
local function touched(list: { any }, p: Vector3): (number?, Vector3?, number?)
	local best: number = T.Touch
	local bestAt: Vector3? = nil
	local bestI: number? = nil
	for i, br in list do
		local pts: { Vector3 } = br.points
		local n = #pts
		if n < 2 then
			continue
		end
		-- (Is it anywhere near this branch at all: its ends' straight line, and the most its
		-- knees can sit off that.)
		local slack = 2 * (if br.gen == 0 then T.WanderMost else T.BranchWanderMost)
		if nearOn(p, pts[1], pts[n]) > T.Touch + slack then
			continue
		end
		for k = 2, n do
			local d, at = nearOn(p, pts[k - 1], pts[k])
			if d <= best then
				best, bestAt, bestI = d, at, i
			end
		end
	end
	if bestAt then
		return best, bestAt, bestI
	end
	return nil, nil, nil
end

-- server/Gun.use's hook: (player, row, from, look, inRound, rounds). `as`: who it's fired as
-- (the debug command's stand-in shooters; the player otherwise). `seed`: the debug command's.
-- Returns the shot's report (`night career thunder fire` prints it).
local function fire(
	player: Player,
	_row: any,
	from: Vector3,
	look: Vector3,
	_inRound: boolean?,
	_n: number?,
	as: any?,
	seed: number?
): any
	local Br = brawl()
	if not Br then
		return nil -- (it's the brawl's: with none on a click does nothing)
	end
	local t0 = os.clock()
	local s = seed or rng:NextInteger(1, 2 ^ 31 - 1)
	refreshWalls(Br, player)
	local list, cuts, told = grown(s, from, look)
	local struck: { any } = {}
	local stood: { Vector3 } = {}
	for _, r in Br.rivals(player) do
		local d, at, i = touched(list, r.root.Position)
		if d and at and i then
			local h = r.model:FindFirstChildOfClass("Humanoid")
			local before = if h then h.Health else nil
			local landed = Br.hit(player, r.who, ROW.Id)
			table.insert(struck, {
				name = r.model.Name,
				at = r.root.Position,
				branch = i,
				gen = list[i].gen,
				near = d,
				out = (at - from).Magnitude,
				landed = landed,
				before = before,
				after = if h then h.Health else nil,
			})
			table.insert(stood, r.root.Position)
		end
	end
	local who = if as == nil then player else as
	Net.Event:FireAllClients(EVENT, "bolt", shown(who), s, from, look, muzzleOf(from, look), cuts, stood)
	lit = true
	local ms = (os.clock() - t0) * 1000
	tally.Shots += 1
	tally.Branches += #list - 1
	tally.Struck += #struck
	tally.Ms += ms
	tally.Worst = math.max(tally.Worst, ms)
	last = { seed = s, from = from, look = look, list = list, told = told, struck = struck, ms = ms }
	return last
end

-- Whatever's still lit on the clients goes: a job's start and end, the brawl's end.
local function drop()
	storm += 1
	if lit then
		lit = false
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

-- The gun into `character`'s hand while it's theirs: "HeldBrawlBolt" as every held prop is, with
-- the marks client/Avatar's two hands and client/Gun's muzzle look for.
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
				warn("[Career/BrawlBolt] the gun in hand failed:", err)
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

-- A still copy for the hotbar square's picture (client UI/ItemView), and its muzzle.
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
end

function BrawlBolt.start(_out: any?)
	drop()
end

function BrawlBolt.clear()
	drop()
end

function BrawlBolt.stop()
	drop()
end

function BrawlBolt.init(game_: any, _out: any?, _ctx: any?)
	if inited or not Bolt.On then
		return
	end
	inited = true
	Game = game_
	-- (What it takes off a rival: into the brawl's own table, by name, so Career/Brawl.hit counts
	-- it as it does every other weapon's.)
	if B.Hit and B.Hit[ROW.Id] == nil then
		B.Hit[ROW.Id] = Bolt.Hit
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
--   night career thunder                       the switch, who has it, what's been fired and what it cost
--   night career thunder numbers               every number of the row and of the bolt's shape
--   night career thunder "fire [yaw] [pitch] [seed]"   one bolt from your head at the nearest rival
--                                           (`yaw` degrees to their side and `pitch` over them: 0 0),
--                                           then the tree: every branch, how far it went and what
--                                           stopped it, and who was struck, by which branch, for what
--   night career thunder "fire branch [yaw]"   the same, aimed `yaw` degrees beside them (10) with a seed
--                                           whose trunk misses them and one of whose branches doesn't:
--                                           a strike through a branch
--   night career thunder last                  the last shot's tree again (a held click's, say)
--   night career thunder "storm [shooters] [seconds]"   stand-in shooters round you (4, for 6 s), each
--                                           firing at the gun's own pace at the nearest rival, or
--                                           down your look: what four fighters firing at once cost.
--                                           The hits are yours.
--   night career thunder stop                  the storm over

local function round1(n: number): number
	return math.floor(n * 10 + 0.5) / 10
end

local function spot(v: Vector3): string
	return string.format("%.0f, %.0f, %.0f", v.X, v.Y, v.Z)
end

-- `look` turned `yaw` degrees about the up axis and tipped `pitch` degrees up.
local function swung(look: Vector3, yaw: number, pitch: number): Vector3
	local out = CFrame.Angles(0, math.rad(yaw), 0):VectorToWorldSpace(look)
	local f = Vector3.new(out.X, 0, out.Z)
	if pitch ~= 0 and f.Magnitude > 0.01 then
		local up = math.atan2(out.Y, f.Magnitude) + math.rad(pitch)
		out = f.Unit * math.cos(up) + Vector3.new(0, math.sin(up), 0)
	end
	return out.Unit
end

-- A shot's report, in lines.
local function lines(shot: any): { string }
	local out: { string } = {}
	local list, told = shot.list, shot.told
	local offTrunk, offBranch, left = 0, 0, 0
	for i, br in list do
		if br.gen == 1 then
			offTrunk += 1
		elseif br.gen == 2 then
			offBranch += 1
		end
		if i > 1 and #br.points >= 2 then
			left += 1
		end
	end
	table.insert(
		out,
		string.format(
			"bolt seed %d from %s down %.2f, %.2f, %.2f: %d branches (%d off the trunk, %d off those; "
				.. "%d at the most), %d of them left · %.2f ms",
			shot.seed,
			spot(shot.from),
			shot.look.X,
			shot.look.Y,
			shot.look.Z,
			#list - 1,
			offTrunk,
			offBranch,
			T.Cap,
			left,
			shot.ms
		)
	)
	for i, br in list do
		local info = told[i]
		local what = "the trunk"
		if br.gen > 0 then
			local parent = list[br.parent]
			-- (How far out on its parent it leaves: that knee's distance along the parent's line.)
			local at = if info.burst
				then "from where that stopped"
				elseif parent.points[1] and br.points[1] then string.format(
					"%.0f studs out on it",
					(br.points[1] - parent.points[1]).Magnitude
				)
				else "which never left"
			what = string.format(
				"branch %d (off %s, %s, %.0f° off its line)",
				i,
				if br.parent == 1 then "the trunk" else "branch " .. br.parent,
				at,
				info.off
			)
		end
		table.insert(out, string.format("%s: %.0f of %.0f studs, %s", what, info.went, info.whole, info.ended))
	end
	if #shot.struck == 0 then
		table.insert(out, "struck nobody")
	end
	for _, k in shot.struck do
		table.insert(
			out,
			string.format(
				"struck %s at %s for %d by %s, %.1f studs from it, %.0f studs from the gun: %s → %s%s",
				k.name,
				spot(k.at),
				Bolt.Hit,
				if k.branch == 1 then "the trunk" else string.format("branch %d (generation %d)", k.branch, k.gen),
				k.near,
				k.out,
				if k.before then tostring(round1(k.before)) else "?",
				if k.after then tostring(round1(k.after)) else "?",
				if k.landed then "" else " (it didn't land: protected, down or mid-roll)"
			)
		)
	end
	return out
end

-- The nearest rival to `at`: Career/Brawl's row for them.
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
	if words[2] == "branch" then
		-- (A branch can't leave the trunk before its first knee, so a rival nearer than that is
		-- only ever the trunk's: the nearest it can be done to, then.)
		local rivals = Br.rivals(player)
		table.sort(rivals, function(a: any, b: any): boolean
			return (a.root.Position - from).Magnitude < (b.root.Position - from).Magnitude
		end)
		refreshWalls(Br, player)
		local cast = tally.Stretches -- (the search's own casts aren't a shot's)
		for _, r in rivals do
			local to = r.root.Position - from
			if to.Magnitude <= T.LegFirst then
				continue
			end
			local aim = swung(to.Unit, tonumber(words[3]) or 10, 0)
			for seed = 1, 400 do
				local list = grown(seed, from, aim)
				local _, _, i = touched(list, r.root.Position)
				if i and i > 1 then
					tally.Stretches = cast
					return lines(fire(player, ROW, from, aim, true, 1, nil, seed))
				end
			end
		end
		tally.Stretches = cast
		return "fire branch: no seed of 400 put a branch on anyone from here (try another yaw)"
	end
	look = swung(look, tonumber(words[2]) or 0, tonumber(words[3]) or 0)
	local shot = fire(player, ROW, from, look, true, 1, nil, tonumber(words[4]))
	return if shot then lines(shot) else "fire: nothing fired"
end

local function debugStorm(player: Player, head: BasePart, words: { string }): string
	local Br = brawl()
	if not Br then
		return "storm: no brawl on"
	end
	local shooters = math.clamp(math.floor(tonumber(words[2]) or 4), 1, 8)
	local secs = math.clamp(tonumber(words[3]) or 6, 1, 60)
	storm += 1
	local mine = storm
	local t0 = os.clock()
	for k = 1, shooters do
		task.spawn(function()
			local a = (k - 1) / shooters * math.pi * 2
			task.wait((k - 1) / shooters * ROW.Cooldown) -- (not all in one frame: four fighters aren't)
			while storm == mine and os.clock() - t0 < secs and head.Parent and brawl() do
				local from = head.Position + Vector3.new(math.cos(a) * 7, 1.5, math.sin(a) * 7)
				local look = head.CFrame.LookVector
				local target = nearest(Br, player, from)
				if target then
					look = (target.root.Position - from).Unit
				end
				local ok, err = pcall(fire, player, ROW, from, look, true, 1, "storm" .. k)
				if not ok then
					warn("[Career/BrawlBolt] storm:", err)
					return
				end
				task.wait(ROW.Cooldown)
			end
		end)
	end
	return string.format("storm: %d shooter(s) for %ds, a bolt every %.2fs each", shooters, secs, ROW.Cooldown)
end

function BrawlBolt.debug(d: { [string]: any })
	if not RunService:IsStudio() then
		return
	end
	-- (`thunder`, the name on its square: `night career bolt` is the fire staff's, Career/Arms'.)
	d.thunder = function(player: Player, arg: any): any
		if not Bolt.On or not Game then
			return "BRAWL_BOLT is off"
		end
		local words = string.split(tostring(arg or "state"), " ")
		local cmd = string.lower(words[1] or "")
		if cmd == "numbers" then
			return {
				string.format(
					"%s (%s): a bolt every %.2fs (%.1f a second) · %d off a rival's %d, once a shot",
					ROW.Id,
					ROW.Title,
					ROW.Cooldown,
					1 / ROW.Cooldown,
					(B.Hit and B.Hit[ROW.Id]) or Bolt.Hit,
					B.Health or 100
				),
				string.format(
					"the trunk %d studs, struck within %.1f of any stretch · knees %d studs out, × %.2f each to %d",
					T.Reach,
					T.Touch,
					T.LegFirst,
					T.LegGrow,
					T.LegMost
				),
				string.format(
					"forks at its knees: %.0f%% out to %d studs, %.0f%% beyond, %.0f%% of those two at once; "
						.. "a branch's knee %.0f%%",
					T.ForkNear * 100,
					T.ForkNearTo,
					T.ForkFar * 100,
					T.ForkTwo * 100,
					T.ForkAgain * 100
				),
				string.format(
					"a branch leaves %d° to %d° off its parent · off the trunk %.0f to %.0f studs, off a branch "
						.. "%.0f to %.0f · %d branches a shot at the most",
					T.AngleMin,
					T.AngleMax,
					T.Reach * T.BranchMin,
					T.Reach * T.BranchMax,
					T.Reach * T.TwigMin,
					T.Reach * T.TwigMax,
					T.Cap
				),
			}
		elseif cmd == "stop" then
			storm += 1
			return "stopped"
		elseif cmd == "last" then
			return if last then lines(last) else "no bolt yet"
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
		local shots = math.max(tally.Shots, 1)
		return {
			On = Bolt.On,
			Brawl = brawl() ~= nil,
			Have = have,
			Hit = B.Hit and B.Hit[ROW.Id],
			Shots = tally.Shots,
			BranchesAShot = round1(tally.Branches / shots),
			StretchesAShot = round1(tally.Stretches / shots),
			Struck = tally.Struck,
			MsAShot = math.floor(tally.Ms / shots * 100 + 0.5) / 100,
			MsWorst = math.floor(tally.Worst * 100 + 0.5) / 100,
		}
	end
end

return BrawlBolt
