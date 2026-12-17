-- ModuleScript → ReplicatedStorage.Shared.BrawlBolt
-- The town brawl's lightning gun: its switch, its row, every number and the shape of a bolt.
-- Requires nothing (Shared.Config requires it).
--
-- 2026-12-17, the owner: "another good weapon would be one that shoots massive bolts of green
-- lighting, very far reaching, and it splits apart widely into other pieces and directions, each
-- the same strength as the original, it's like a more powerful middair tesla". And the same day,
-- of every gun a fighter holds: "i'd also prefer faster fire rate on all of them, and stupid long
-- range, like whole map range".
--
-- The one switch. `false`: the brawl exactly as it was: no row, no hotbar square, nothing lent,
-- the server part not listed (Server.Nights.Career's PARTS) and the client part inert.
local BRAWL_BOLT = true

-- 2026-12-17, the owner, of the brawl's new guns: "also the fire rate of all those new weapons
-- should be much higher", "like the brawl mode weapons i mean". Three times the bolts: one
-- every 0.12 s with the button held, where it was one every 0.35. What a bolt takes off a
-- rival is as it was, so the gun does three times its harm a second. A bolt is seen for less
-- (Life below) and isn't struck a second time along a new path: the next bolt is its flicker,
-- so no more lightning is lit at once than was, and its thunder is heard no more often than it
-- was. `false`: 0.35 again, with the bolt's old life, its second strike and a thunder each.
local BOLT_RATE = true

-- Where it lives (as the brawl's other guns, Shared.CareerBrawlGuns: the same shape, apart):
--   • The row below, as Config.Guns'. Shared.Config adds it to Config.Guns, Config.Items and the
--     end of Config.ItemOrder, and NOT to Config.Gear: never sold, saved, handed to a tester or
--     armed by the economy.
--   • Whose it is: the player attribute "Gear_BrawlBolt", true only while the fighter's "Brawl"
--     attribute is (server Career/BrawlBolt sets and clears it with the brawl's own loan).
--   • What a shot does: server Career/BrawlBolt (server/Gun's arsenalFor hook). The bolt is a
--     tree: `tree` below makes it from a seed, the same on the server and on every client, so
--     what's seen is what's tested. The server cuts each branch at the first solid thing it
--     meets and strikes every rival within Touch studs of any stretch of it, once a shot.
--   • What a shot looks and sounds like: client Career/BrawlBolt, off the one event below.

-- Its colours (the held model, server Career/BrawlBoltLook; the lightning, client).
local COLORS = {
	Core = Color3.fromRGB(110, 255, 120), -- the middle of a bolt: neon, and green enough to stay green
	Near = Color3.fromRGB(44, 232, 78), -- the same within a few dozen studs of you: a burst of them at your feet is a white blaze otherwise
	Glow = Color3.fromRGB(40, 255, 84), -- the green round it, and the gun's lit parts
	Deep = Color3.fromRGB(12, 150, 52), -- where a spark goes out
}

-- The bolt's shape. One trunk down the aim and the branches it throws, each a run of straight
-- stretches between knees.
local TREE = {
	-- Studs the trunk goes. The town's ground is 1,660 studs by 1,260 (Career/Neighborhood's
	-- Layout.PLAY): 2,084 corner to corner. So from anywhere in it, to anywhere in it.
	Reach = 2100,
	-- Studs from a stretch of it to a fighter's middle: struck. Its thickness.
	Touch = 6,
	-- A knee: the first LegFirst studs out, each stretch LegGrow times the last up to LegMost, each
	-- LegLoose of itself longer or shorter. (Short stretches by the gun, where it's seen close.)
	LegFirst = 24,
	LegGrow = 1.45,
	LegMost = 110,
	LegLoose = 0.2,
	-- How far a knee sits off its branch's straight line: that share of its distance along it, at
	-- the most these studs. The trunk's is under Touch: what the crosshair is on is struck,
	-- however far off. A branch isn't aimed, and wanders more.
	Wander = 0.03,
	WanderMost = 4.5,
	BranchWander = 0.07,
	BranchWanderMost = 14,
	-- Where it forks: at its knees. One of the trunk's throws a branch ForkNear times in one out
	-- to ForkNearTo studs and ForkFar times in one beyond; ForkTwo times in one that's two of
	-- them, to opposite sides. One of a branch's knees throws a branch of its own ForkAgain
	-- times in one. A branch of a branch doesn't fork.
	ForkNearTo = 320,
	ForkNear = 0.75,
	ForkFar = 0.35,
	ForkTwo = 0.3,
	ForkAgain = 0.14,
	-- Degrees a branch leaves its parent's line at, any way round it.
	AngleMin = 24,
	AngleMax = 56,
	-- How long one is, as a share of Reach: off the trunk (525 to 945 studs), off a branch (250
	-- to 525).
	BranchMin = 0.25,
	BranchMax = 0.45,
	TwigMin = 0.12,
	TwigMax = 0.25,
	-- Branches a shot at the most (the trunk isn't one). The trunk's are made first.
	Cap = 26,
	-- A branch that would leave pointing well down (its Y under -UpUnder) leaves to the other
	-- side of its parent instead Up times in one, when that's higher: from the ground half of
	-- them would end in the road at your feet.
	Up = 0.6,
	UpUnder = 0.25,
	-- No branch leaves pointing behind the shot: its way and the aim's are within this (a dot
	-- product: about 78 degrees).
	Ahead = 0.2,
}

local ROW = {
	Id = "BrawlBolt",
	Arsenal = "BrawlBolt",
	HoldAs = "Rifle",
	Name = "THUNDER",
	Title = "Thunderbolt",
	Icon = "⚡",
	Description = "One massive bolt of green lightning from here to the far side of town, forking wide "
		.. "as it goes. Every fork strikes as hard as the bolt. Brawl only.",
	Hint = "Hold click: a huge bolt of green lightning that forks wide",
	Price = 0,
	Only = "Career",
	Unlimited = true,
	Auto = true,
	-- Seconds between two bolts, held down: eight a second with BOLT_RATE, nearly three without.
	Cooldown = if BOLT_RATE then 0.12 else 0.35,
	Range = TREE.Reach, -- (client/Gun aims the over-the-shoulder view this far)
	Damage = 1, -- (a row's fields the game's guns all have: nothing of this gun reads them)
	HeadDamage = 1,
	StunHit = 0.2,
	Noise = 300,
	Force = 12,
	Lift = 6,
	Length = 3.2,
	Kick = 1.1,
	OwnLight = true,
}

-- What a bolt takes off a rival's 100 (Shared.Nights.Career's Brawl.Hit: server Career/BrawlBolt
-- adds it there by name). Once a shot, whichever branch touched them and however many did: every
-- branch is the whole bolt, so none is weaker, and none of them adds to another. (The Tesla
-- gun's discharge is 34, its one bolt for a click 17.)
local HIT = 30

local TAU = math.pi * 2

-- A unit vector square to `dir`, `turn` radians round it.
local function across(dir: Vector3, turn: number): Vector3
	local side = dir:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
	local over = side:Cross(dir).Unit
	return side * math.cos(turn) + over * math.sin(turn)
end

-- A branch's knees: from `from` along `dir` for `len` studs.
local function limb(rng: Random, from: Vector3, dir: Vector3, len: number, wander: number, most: number): { Vector3 }
	local points = { from }
	local s, leg = 0, TREE.LegFirst
	while s < len do
		s += leg * rng:NextNumber(1 - TREE.LegLoose, 1 + TREE.LegLoose)
		if len - s < leg * 0.4 then
			s = len -- (no stub of a last stretch)
		end
		leg = math.min(leg * TREE.LegGrow, TREE.LegMost)
		local off = math.min(s * wander, most) * rng:NextNumber(0.3, 1)
		table.insert(points, from + dir * s + across(dir, rng:NextNumber(0, TAU)) * off)
	end
	return points
end

-- The way a branch leaves: off `parent` (its parent's line) by AngleMin to AngleMax degrees,
-- `turn` radians round it, or the same angle to the other side of it: whichever is ahead of the
-- shot (`aim`), and Up times in one whichever doesn't point well down.
local function leave(rng: Random, parent: Vector3, aim: Vector3, turn: number): Vector3
	local angle = math.rad(rng:NextNumber(TREE.AngleMin, TREE.AngleMax))
	local out = across(parent, turn) * math.sin(angle)
	local dir = parent * math.cos(angle) + out
	local other = parent * math.cos(angle) - out
	if dir:Dot(aim) < TREE.Ahead and other:Dot(aim) > dir:Dot(aim) then
		dir, other = other, dir
	end
	local up = rng:NextNumber() < TREE.Up
	if up and dir.Y < -TREE.UpUnder and other.Y > dir.Y and other:Dot(aim) >= TREE.Ahead then
		dir = other
	end
	return dir.Unit
end

export type Branch = {
	gen: number, -- 0 the trunk, 1 a branch off it, 2 a branch off a branch
	parent: number, -- its parent's place in the list (0: the trunk has none)
	knee: number, -- which of its parent's knees it leaves from
	dir: Vector3, -- its straight line
	points: { Vector3 }, -- its knees, the first where it leaves
	-- (`place` and `crop`'s, once it's been through them:)
	reached: number?, -- how many of its knees it got to
	by: Vector3?, -- how far it was moved from where `tree` put it
	burst: boolean?, -- it left from where its parent stopped
}

-- The whole bolt for `seed`, from `from` down `look` (a unit vector): the trunk first, then its
-- branches in the order they leave it, then theirs. Nothing in the way is known here: the
-- server cuts each at the first solid thing it meets (the lengths it sends with the seed).
-- The same list on the server and on every client: nothing but `seed` is random in it.
local function tree(seed: number, from: Vector3, look: Vector3): { Branch }
	local rng = Random.new(seed)
	local trunk: Branch = {
		gen = 0,
		parent = 0,
		knee = 1,
		dir = look,
		points = limb(rng, from, look, TREE.Reach, TREE.Wander, TREE.WanderMost),
	}
	local list: { Branch } = { trunk }
	for k = 2, #trunk.points - 1 do
		local out = (trunk.points[k] - from).Magnitude
		if rng:NextNumber() < (if out <= TREE.ForkNearTo then TREE.ForkNear else TREE.ForkFar) then
			local n = if rng:NextNumber() < TREE.ForkTwo then 2 else 1
			local turn = rng:NextNumber(0, TAU)
			for i = 1, n do
				if #list > TREE.Cap then
					break
				end
				-- (The second of two: to the other side, give or take.)
				local way = leave(rng, look, look, turn + (i - 1) * (math.pi + rng:NextNumber(-0.9, 0.9)))
				local len = TREE.Reach * rng:NextNumber(TREE.BranchMin, TREE.BranchMax)
				table.insert(list, {
					gen = 1,
					parent = 1,
					knee = k,
					dir = way,
					points = limb(rng, trunk.points[k], way, len, TREE.BranchWander, TREE.BranchWanderMost),
				})
			end
		end
	end
	for b = 2, #list do
		local parent = list[b]
		for k = 2, #parent.points - 1 do
			if #list > TREE.Cap then
				break
			end
			if rng:NextNumber() < TREE.ForkAgain then
				local way = leave(rng, parent.dir, look, rng:NextNumber(0, TAU))
				local len = TREE.Reach * rng:NextNumber(TREE.TwigMin, TREE.TwigMax)
				table.insert(list, {
					gen = 2,
					parent = b,
					knee = k,
					dir = way,
					points = limb(rng, parent.points[k], way, len, TREE.BranchWander, TREE.BranchWanderMost),
				})
			end
		end
	end
	return list
end

-- What the server sends of the walls: two bytes a branch, in `tree`'s order. Half studs it went
-- before something stopped it; WHOLE: nothing did; 0: it never left (its parent was stopped short
-- of the knee it leaves from).
local WHOLE = 0xFFFF
local SLOTS = TREE.Cap + 1

-- `points` (a branch's knees) no further than `len` studs along them: the knees it reached and
-- where it stopped, and how many of its knees it got to.
local function cut(points: { Vector3 }, len: number): ({ Vector3 }, number)
	local out = { points[1] }
	local gone = 0
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local d = (b - a).Magnitude
		if gone + d >= len then
			if len - gone > 0.05 then
				table.insert(out, a + (b - a) * ((len - gone) / d))
			end
			return out, i - 1
		end
		gone += d
		table.insert(out, b)
	end
	return out, #points
end

-- The bolt as it truly went is `tree`'s `list` taken a branch at a time, in order (a branch's
-- parent is always before it), `place` then `crop`: the server does it as it tests each against
-- the world, a client with the lengths the server sent, and both end with the same knees.
--
-- `place`: branch `i` where it leaves from. Where its parent stopped, if that was short of the
-- knee it would have left by: a bolt that strikes the ground or a wall bursts there into every
-- branch it had left to throw (BURST_BACK studs back off what it struck, so one that goes on
-- into it is stopped at once and one that goes off it flies). False: it has nowhere to leave
-- from (its parent never left).
local BURST_BACK = 0.6
local function place(list: { Branch }, i: number): boolean
	local br: any = list[i]
	local up: any = list[br.parent]
	if not up then
		return true
	end
	local by: Vector3? = up.by -- (its parent was moved: so is it)
	local n = #up.points
	if n < 2 then
		return false
	end
	if up.reached < br.knee then
		local e, before = up.points[n], up.points[n - 1]
		local back = before - e
		local m = back.Magnitude
		local at = if m > 0.01 then e + back / m * math.min(BURST_BACK, m / 2) else e
		by = at - br.points[1]
		br.burst = true
	end
	if by then
		local moved = table.create(#br.points)
		for k, pt in br.points do
			moved[k] = pt + by
		end
		br.points = moved
		br.by = by
	end
	return true
end

-- `crop`: branch `i` (placed) as far as it got, `half` half-studs along itself (0: it never
-- left; WHOLE: all of it).
local function crop(list: { Branch }, i: number, half: number)
	local br: any = list[i]
	if half == 0 then
		br.points = {}
		br.reached = 0
	elseif half == WHOLE then
		br.reached = #br.points
	else
		br.points, br.reached = cut(br.points, half / 2)
	end
end

-- `list` (`tree`'s) with the server's `cuts` laid over it. Each branch's `points` are its knees
-- as far as it got; one that never left has none.
local function trimmed(list: { Branch }, cuts: buffer): { Branch }
	for i in list do
		local half = if i <= SLOTS and buffer.len(cuts) >= i * 2 then buffer.readu16(cuts, (i - 1) * 2) else 0
		crop(list, i, if place(list, i) then half else 0)
	end
	return list
end

return {
	On = BRAWL_BOLT,
	Row = if BRAWL_BOLT then ROW else nil,
	Rows = if BRAWL_BOLT then { ROW } else {},
	Hit = HIT,
	-- BOLT_RATE's, for client Career/BrawlBolt: whether it's on, the seconds a bolt is seen, and
	-- how far into that it's struck again along a new path (not at all at the fast pace).
	Fast = BOLT_RATE,
	Life = if BOLT_RATE then 0.1 else 0.26,
	Again = if BOLT_RATE then nil else 0.11,
	Tree = TREE,
	Colors = COLORS,
	Event = "BrawlBolt", -- (Net.Event's kind: everything the server tells the clients about it)
	-- Where client/Avatar holds it, from the eyes along the aim (its GUN_HOLD.Rifle): the muzzle a
	-- bolt leaves from is this and the model's own tip.
	Hold = CFrame.new(0.3, -0.55, -0.85),
	Whole = WHOLE,
	Slots = SLOTS,
	tree = tree,
	place = place,
	crop = crop,
	trimmed = trimmed,
}
