-- ModuleScript → Server.Nights.Career.Tesla
-- The Tesla gun, for Career/CopTiers (its helper, as Helicopter is: not one of Career/init's parts).
-- 2026-12-14, the owner: "maybe we can add an electric weapon, like some tesla gun that shoots
-- lighting, and only the most advanced cops have access to this as well, and it randomly makes
-- electrical bolts in multiple directions, making it wildely unpredictable, and hard to dodge,
-- and long reaching, and it can stun you as well as do damage".
--
-- One officer of an elite truck carries it in place of the unit's second minigun (CopTiers'
-- seats: the top tiers only, nobody lower ever has one). A shot:
--   the coil charges for TESLA_CHARGE seconds: it whines and its core flares (the tell, and the
--   time to get something solid between you and it);
--   then TESLA_BOLTS bolts leave the prongs at once, each its own way: anywhere within TESLA_CONE
--   degrees either side of his aim, turning again (TESLA_KINK) at two knees on its way out to
--   TESLA_REACH studs. No two shots are alike, and where he aimed says little about where they go.
--   Every bolt ends at the first wall, floor or roof it meets: nothing goes through one.
--   A bolt that passes within TESLA_TOUCH studs of a player, with nothing solid between, has
--   touched them: TESLA_SHARE of their max health and TESLA_STUN seconds held where they stand
--   (the players' own Snared: no steps, no jump; a seat's wheel still turns). Once a shot,
--   however many of its bolts touch them, and no stun starts within TESLA_STUN_GAP of the last
--   one's end (two carriers can't hold someone still for good).
-- A bolt is not a round: it isn't aimed, so there's no roll to improve. What it costs is small
-- and the stun is short ("we dont want players to get killed too fast"): measured numbers are in
-- docs/CAREER.md.
-- No friendly fire: a bolt only ever looks for players. It passes every officer, police car and
-- creature as if they weren't there, hurts none and stuns none.
-- The stun is shown, not said (the owner: "i dont want that text popup ... or any in general of
-- that style"): the screen flashes blue-white and hums, and sparks crawl over the body, which
-- everyone sees (client Career/Energy, which also draws the bolts).
-- TESLA = false: no officer carries one (the elite's second man has his minigun, as before), and
-- nothing here runs.
--
--   Tesla.ON                          the switch
--   Tesla.GUN                         its row for CopTiers' GUNS (kind "arc")
--   Tesla.bind(kit)                   CopTiers' helpers (K: Cops' kit; wall, used, try, fighting)
--   Tesla.fire(o, p, r, t)            an officer's shot at `p` (CopTiers.fight)
--   Tesla.stun(p, seconds) -> boolean   held where they stand, with the cue; false: too soon
--   Tesla.touched(p) -> boolean       a bolt's touch on them, as fire would deal it (debug)
--   Tesla.debug(d)                    career tesla [n]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: what Armor leaves of this)
local Dodge = require(script.Parent.Parent.Parent.Dodge) -- (the dodge roll: a bolt's touch or a stun does nothing to someone mid-roll)

local Tesla = {}

-- Tunables ---------------------------------------------------------------------------------------------

local TESLA = true -- false: nobody carries one
local TESLA_GAP = 5 -- seconds between an officer's shots...
local TESLA_JITTER = 2 -- ...and up to this many more
local TESLA_CHARGE = 0.8 -- seconds the coil whines and flares before it goes (the tell)
local TESLA_RANGE = 70 -- studs from them he'll fire from, with them in his own sight (a bolt runs further)
local TESLA_BOLTS = 5 -- bolts a shot
local TESLA_CONE = 40 -- degrees either side of his aim a bolt may leave at
local TESLA_PITCH = 5 -- degrees up or down of it (they run along the ground, not into it or the sky)
local TESLA_KINK = 22 -- degrees a bolt turns at each of its two knees
local TESLA_REACH = 100 -- studs a bolt runs, or to the first wall
local TESLA_TOUCH = 3 -- studs from a bolt's line that it has touched someone
local TESLA_SHARE = 0.06 -- of a player's max health a shot that touches them takes (6 of 100)
local TESLA_STUN = 0.8 -- seconds they're held where they stand
local TESLA_STUN_GAP = 3 -- seconds from one stun's end before the next can start

Tesla.ON = TESLA
Tesla.GUN = {
	kind = "arc",
	gun = "Tesla",
	damage = 0,
	range = 0, -- (no rounds: Cops' own shot never fires)
	reach = TESLA_RANGE,
	gap = TESLA_GAP,
	jitter = TESLA_JITTER,
}

-- State ----------------------------------------------------------------------------------------------

local T: any = nil -- CopTiers' kit (bind)
local rng = Random.new()
local stunUntil: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Helpers ----------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- `dir` turned `yaw` degrees about the up axis and `pitch` degrees up.
local function swung(dir: Vector3, yaw: number, pitch: number): Vector3
	local f = flat(dir)
	f = if f.Magnitude > 0.01 then f.Unit else Vector3.zAxis
	local a = math.rad(yaw)
	local c, s = math.cos(a), math.sin(a)
	local out = Vector3.new(f.X * c - f.Z * s, 0, f.X * s + f.Z * c)
	local up = math.clamp(math.deg(math.asin(math.clamp(dir.Unit.Y, -1, 1))) + pitch, -12, 12)
	return (out * math.cos(math.rad(up)) + Vector3.new(0, math.sin(math.rad(up)), 0)).Unit
end

-- How near `p` is to the stretch from `a` to `b`, and the spot on it that's nearest.
local function nearOn(p: Vector3, a: Vector3, b: Vector3): (number, Vector3)
	local ab = b - a
	local len2 = ab:Dot(ab)
	local k = if len2 > 0.0001 then math.clamp((p - a):Dot(ab) / len2, 0, 1) else 0
	local at = a + ab * k
	return (p - at).Magnitude, at
end

-- The stun -----------------------------------------------------------------------------------------------

-- Held where they stand for `seconds`: the players' own Snared (client Controls: no steps, no
-- jump), the cue to them and the sparks on their body to everyone. False: one's on them, or ended
-- less than TESLA_STUN_GAP ago.
function Tesla.stun(p: Player, seconds: number): boolean
	if Dodge.refuse(p, "Stun") then
		return false -- (mid dodge roll, server/Dodge)
	end
	local t = os.clock()
	local last = stunUntil[p]
	if last and t < last + TESLA_STUN_GAP then
		return false
	end
	local untilT = t + seconds
	stunUntil[p] = untilT
	p:SetAttribute("Snared", true)
	Net.Event:FireClient(p, "CareerEnergy", "stun", seconds)
	if p.Character then
		Net.Event:FireAllClients("CareerEnergy", "shock", p.Character, seconds)
	end
	task.delay(seconds, function()
		if stunUntil[p] == untilT and p.Parent then
			p:SetAttribute("Snared", nil)
		end
	end)
	return true
end

-- A bolt's touch on `p`: the hurt (as fire deals its own: the body's health, the cause on them
-- first) and the stun. False: nobody there to touch.
function Tesla.touched(p: Player): boolean
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 or Dodge.refuse(p, "Tesla") then
		return false -- (nobody, or mid dodge roll: server/Dodge)
	end
	T.used("tesla touches")
	p:SetAttribute("DeathCause", "Shot by the police")
	h:TakeDamage(Perks.takenOfMax(p, h.MaxHealth * TESLA_SHARE)) -- (Shared.CareerPerks: Armor's share off it)
	if Tesla.stun(p, TESLA_STUN) then
		T.used("tesla stuns")
	end
	return true
end

-- A shot ---------------------------------------------------------------------------------------------------

-- One bolt from `from`, leaving along `dir`: its corners (from, two knees, its end), stopped short
-- at the first wall.
local function bolt(from: Vector3, dir: Vector3): { Vector3 }
	local points = { from }
	local at, left = from, TESLA_REACH
	for knee = 1, 3 do
		local len = if knee < 3 then left * rng:NextNumber(0.22, 0.42) else left
		local to = at + dir * len
		local hit = T.wall(at, to)
		if hit then
			table.insert(points, hit)
			break
		end
		table.insert(points, to)
		at, left = to, left - len
		dir = swung(dir, rng:NextNumber(-TESLA_KINK, TESLA_KINK), rng:NextNumber(-3, 3))
	end
	return points
end

-- The bolts of one shot from `from` at `aim`, and what they touched: each player once.
local function discharge(from: Vector3, aim: Vector3): ({ { Vector3 } }, number)
	local K = T.K
	local dir = aim - from
	dir = if dir.Magnitude > 0.5 then dir.Unit else Vector3.zAxis
	local bolts = {}
	for i = 1, TESLA_BOLTS do
		bolts[i] =
			bolt(from, swung(dir, rng:NextNumber(-TESLA_CONE, TESLA_CONE), rng:NextNumber(-TESLA_PITCH, TESLA_PITCH)))
	end
	T.used("tesla shots")
	T.used("tesla bolts", #bolts)
	local touched = 0
	for _, p in Players:GetPlayers() do
		local r = K.rootOf(p)
		if not r or p:GetAttribute("CareerDowned") or p:GetAttribute("Hidden") then
			continue
		end
		local hit = false
		for _, points in bolts do
			for i = 1, #points - 1 do
				local d, at = nearOn(r.Position, points[i], points[i + 1])
				-- (Nothing solid between the bolt and them: a wall they're behind, the car they're in.)
				if d < TESLA_TOUCH and (d < 0.5 or T.wall(at, r.Position) == nil) then
					hit = true
					break
				end
			end
			if hit then
				break
			end
		end
		if hit and Tesla.touched(p) then
			touched += 1
		end
	end
	return bolts, touched
end

-- An officer's shot at `p` (CopTiers.fight, his gun's own way of firing): the charge, then the
-- bolts, from where his muzzle is by then, round an aim that's half way from where they stood
-- when he began to where they are now.
function Tesla.fire(o: any, p: Player, r: BasePart, t: number)
	local K = T.K
	local w = Tesla.GUN
	o.nextShot = t + TESLA_CHARGE + w.gap + rng:NextNumber(0, w.jitter)
	if not (o.tac and o.tac.mobile) then -- (the Prism unit fires on the move: Career/Prism)
		o.holdUntil = t + TESLA_CHARGE + 0.4
		K.stand(o)
	end
	K.face(o, r.Position)
	local aim = r.Position
	K.muzzle(o, aim)
	Net.Event:FireAllClients("CareerEnergy", "charge", o.model, TESLA_CHARGE)
	task.delay(TESLA_CHARGE, function()
		if not T.fighting(o, p) then
			return
		end
		local now_ = K.rootOf(p)
		if now_ then
			aim = aim:Lerp(now_.Position, 0.5)
		end
		K.face(o, aim)
		local from = K.muzzle(o, aim)
		local bolts = discharge(from, aim)
		Net.Event:FireAllClients("CareerEnergy", "arc", from, bolts)
	end)
end

function Tesla.bind(kit: any)
	T = kit
end

-- Debug ------------------------------------------------------------------------------------------------
--   night career tesla [n]   the nearest officer with a Tesla gun fires n shots (1) at you now, one
--                            every charge and a half, wherever he is and whatever he sees: how many
--                            touched you and what it took. "stun": the stun alone, on you.
--                            "show": one shot whose bolts stay drawn 4 s (to be looked at).
function Tesla.debug(d: { [string]: any })
	d.tesla = function(player: Player, arg: any): string
		if not TESLA then
			return "TESLA is off"
		end
		local K = T.K
		local r = K.rootOf(player)
		if not r then
			return "no character"
		end
		if string.lower(tostring(arg or "")) == "stun" then
			return if Tesla.stun(player, TESLA_STUN)
				then string.format("stunned %.1f s", TESLA_STUN)
				else "too soon after the last"
		end
		local best, bestD = nil, math.huge
		for _, o in K.officers do
			if o.spec and o.spec.weapon == "Tesla" and K.canTask(o) then
				local dist = (o.root.Position - r.Position).Magnitude
				if dist < bestD then
					best, bestD = o, dist
				end
			end
		end
		if not best then
			return "no officer with a Tesla gun out (career tier 4, and wait for the truck)"
		end
		if string.lower(tostring(arg or "")) == "show" then
			K.face(best, r.Position)
			local from = K.muzzle(best, r.Position)
			local bolts, touched = discharge(from, r.Position)
			Net.Event:FireAllClients("CareerEnergy", "arc", from, bolts, 4)
			return string.format("one shot from %.0f studs, left standing 4 s: %d touched", bestD, touched)
		end
		local n = math.clamp(math.floor(tonumber(arg) or 1), 1, 40)
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local hp0 = if h then h.Health else 0
		local touches, ends, lost = 0, 0, 0
		for i = 1, n do
			local now_ = K.rootOf(player)
			if not now_ or not K.canTask(best) then
				break
			end
			K.face(best, now_.Position)
			Net.Event:FireAllClients("CareerEnergy", "charge", best.model, TESLA_CHARGE)
			task.wait(TESLA_CHARGE)
			now_ = K.rootOf(player)
			if not now_ then
				break
			end
			local before = if h then h.Health else 0
			local from = K.muzzle(best, now_.Position)
			local bolts, touched = discharge(from, now_.Position)
			Net.Event:FireAllClients("CareerEnergy", "arc", from, bolts)
			touches += touched
			lost += math.max(0, before - (if h then h.Health else 0))
			for _, points in bolts do
				local ran = 0
				for j = 1, #points - 1 do
					ran += (points[j + 1] - points[j]).Magnitude
				end
				if ran < TESLA_REACH - 0.5 then
					ends += 1 -- (stopped short: it met something)
				end
			end
			if i < n then
				task.wait(TESLA_CHARGE * 0.5)
			end
		end
		return string.format(
			"%d shots of %d bolts from %.0f studs: %d touched you (%.0f%%), %.0f hp of %.0f in all, %d of the %d bolts ended on something solid",
			n,
			TESLA_BOLTS,
			bestD,
			touches,
			touches / n * 100,
			lost,
			hp0,
			ends,
			n * TESLA_BOLTS
		)
	end
end

return Tesla
