-- ModuleScript → ReplicatedStorage.Shared.BrawlTurrets
-- The town brawl's turrets: the switch, every number, the four hotbar squares, and the few sums the
-- server and the clients must do alike. Pure data: it requires nothing (Config requires it).
--
-- 2026-12-16, the owner: "and maybe make it so they can drop turrets that float in the air where
-- dropped and shoot at the other player until they're destroyed, as many as they want, and they
-- can be laser turrets, machine gun turrets, plasma scattering turrets, fire turrets, whatever".
-- And of every new brawl weapon: "the goal of these new weapons is high fire rate, and spread so
-- they are actually feasible in a fast moving air battle and can actually hit their mark
-- sometimes, and look visually spectacular as well".
--
-- A fighter in a town brawl (and nobody anywhere else) has four more squares on the hotbar, one a
-- kind. With one in hand a click drops a turret of that kind where they are, on the ground or in
-- the air. It hangs there, turns to whichever rival it can see inside its range and fires until
-- something destroys it: every weapon of the brawl hurts it, a rival flown or driven into it
-- breaks it, another turret shoots it. Nothing runs out; past Cap the oldest of yours goes.
-- R with a square in hand takes back every one of yours of its kind (TURRET_RECALL below).
-- A turret's hits are its owner's (server Career/Brawl.hurt, so a kill is theirs).
--   server Career/Turrets   the part: the drop, the one loop that aims and fires all of them,
--                           what hurts one, `night career turrets`
--   client Career/Turrets   everything seen and heard: the body round the server's one ball, the
--                           head that turns, beams, tracers, bolts, the jet, the burst at the end
--   Shared.BrawlTurretLooks what each kind looks like, piece by piece (the live turret, the
--                           hotbar's picture and the one in your hand are the same shapes)
--
-- BRAWL_TURRETS = false: no turrets. No square on any hotbar (Config never takes the items in),
-- the server's part isn't listed (Career's PARTS) so nothing asks Career/Brawl for anything, and
-- the client's part returns at once. Nothing else in the game changes with it either way.
local BRAWL_TURRETS = true

-- TURRET_RECALL (2026-12-17, the owner: "also a player should be able to press something to
-- remove all their turrets for a given kind, like recall them, in case they wanna quickly remove
-- them"). With one of the four squares in hand, R (a pad's left trigger: T.RecallKey, T.RecallPad)
-- takes back every turret of that kind that's yours, at once. The client only asks ("Drive"
-- { career = "Turrets", act = "recall", item }); the server takes them by the same end as any
-- other (server Career/Turrets' `retire`), so from that moment they don't count toward Cap and a
-- new one can be dropped; every client sees each close up and go in its kind's colour. Nobody's
-- kill, no score, no words on the screen; with none of that kind out, nothing at all.
-- false: as it was until then. No key is bound, the server answers no such request, the key list
-- (client UI/KeyList) has no row for it, and a turret only goes when it's destroyed, when its
-- owner drops one too many, or when the brawl ends.
local TURRET_RECALL = true

local function deg(d: number): number
	return math.rad(d)
end

-- Every number. A kind's own are under Kinds; the rest are every turret's.
local T = {
	Attr = "Brawl", -- the player attribute the squares hang on: true while you're a fighter (Shared.Brawl.Attr)
	Tag = "BrawlTurret", -- every turret's model (the clients build on it)
	Folder = "BrawlTurrets", -- where they stand in the workspace
	Event = "BrawlTurret", -- Net.Event's word for a burst and for one going up
	Rival = "BrawlRival", -- the model attribute a round finds it by (server/Gun's `owner`, as the stand-in's)

	Cap = 10, -- turrets a fighter may have out; the next one retires their oldest (four fighters: 40)
	DropGap = 0.5, -- seconds between two drops (the squares' Cooldown)
	Up = 5, -- studs over your middle it appears (overhead on the ground, just above you in the air)
	Low = 1.5, -- ...or, under a roof too low for that, in front of you: studs over your middle
	Room = 2.1, -- studs round its middle that must be free of anything solid
	Apart = 4.2, -- studs between two turrets' middles, at least (the next free place round the spot is taken)
	Arm = 0.7, -- seconds from the drop before it looks for anyone
	Lock = 0.45, -- seconds on a new target before the first shot (a kind may have its own: Lock under Kinds)
	Scan = 0.25, -- seconds between two looks for a target
	Tick = 0.1, -- seconds between two steps of one turret (its turn, its fire)
	Core = 3.6, -- studs across its body: the ball a round has to strike
	Body = 0.5, -- studs over a fighter's root that a turret aims at and a bolt is measured from
	LeadMax = 0.9, -- seconds ahead of a moving target it aims, at the most
	Warp = 400, -- studs/s: faster than this between two looks is a move, not a speed (a rise, a debug)
	Sway = 32, -- degrees either side its head looks with nobody in sight (the clients')
	BurnGap = 0.24, -- seconds between two burns of a rival's ground fire on one turret (as on a fighter)
	Own = 240, -- studs from which your own turrets carry their small white mark (the clients')
	Far = 420, -- studs from the camera past which a turret's fire isn't drawn (the clients')
	Loud = 6, -- turrets heard at once: the nearest firing ones (the clients')
	-- The recall (TURRET_RECALL above): its key, a pad's button, and the seconds between two asks.
	RecallKey = Enum.KeyCode.R,
	RecallPad = Enum.KeyCode.ButtonL2,
	RecallGap = 0.4,
	-- A rival's body into it: going Speed studs/s or more through Reach studs of its middle (Seated:
	-- in or on something ridden) takes Min of its health, up to Max at Full, once every Gap seconds.
	Ram = { Speed = 40, Full = 90, Min = 30, Max = 70, Reach = 4.5, Seated = 9, Gap = 0.6 },

	-- Measured 2026-12-16 (`night career turrets bench`): what one turret takes off a body of 100
	-- crossing its sight on a straight line, 20 / 60 / 120 studs off at its nearest.
	--   Laser   stood still 14 a second anywhere in range · a pass at 60 studs/s 47 / 54 / 39 · at 110: 9 / 30 / 18
	--   Gun     stood still 32 / 15 / 3 a second · a pass at 60 studs/s 66 / 32 / 13 · at 110: 16 / 15 / 3
	--   Plasma  (20 / 60 / 100 off) stood still 27 / 9 / 3 a second · a pass at 60: 48 / 21 / 12 · at 110: 24 / 18 / 0
	--   Fire    (10 / 20 / 40 off) stood still 28 a second · a pass at 60: 36 / 35 / 20 · at 110: 8 / 16 / 9
	--
	-- Kinds. Health: what it takes (the brawl's own shares: Shared.Brawl.Hit and Blast, of a
	-- fighter's 100). Range: studs it sees and fires. Turn: degrees a second its head comes round
	-- (the slower, the easier to outfly up close). Open: degrees off its mark it may still fire.
	-- Muzzle: studs in front of its middle a shot leaves from. Color: its light, beam and tracers.
	Kinds = {
		-- A beam that never misses what it's on, and burns hotter the longer it stays there: from
		-- Burn[1] a second to Burn[2] over Heat seconds. Slow to turn: stay close and fast, or be gone.
		-- (Measured 2026-12-16 at 8 to 26 over 1.6 s and 170 studs: 24 a second on someone standing
		-- anywhere in it, 119 off one pass at a run. Too much ground for one click; brought down.)
		Laser = {
			Item = "BrawlTurretLaser",
			Health = 60,
			Range = 150,
			Turn = 100,
			Open = 180,
			Muzzle = 5.4,
			Burn = { 5, 15 },
			Heat = 2.2,
			Width = 2.4, -- studs its line may pass a body's middle by and still burn
			Color = Color3.fromRGB(255, 50, 70),
			Core = Color3.fromRGB(255, 215, 220),
			Shell = Color3.fromRGB(38, 40, 46),
		},
		-- A stream of tracers, Rate a second, each Spread degrees off its line at the most and Damage
		-- if it passes within Radius of a body. It leads a moving target; the spread does the rest.
		Gun = {
			Item = "BrawlTurretGun",
			Health = 70,
			Range = 135,
			Turn = 220,
			Open = 12,
			Muzzle = 5.1,
			Rate = 11,
			Damage = 3,
			Spread = 3.2,
			Speed = 420, -- studs/s a round flies
			Radius = 2.4,
			Lead = 1, -- the share of the lead it takes
			Color = Color3.fromRGB(255, 214, 64),
			Core = Color3.fromRGB(255, 248, 215),
			Shell = Color3.fromRGB(62, 66, 58),
		},
		-- A burst every Burst seconds: Bolts slow bright bolts fanned Fan degrees either side of its
		-- line (each Jitter off its place, Pitch up or down), Damage each within Radius of a body.
		-- A wall of them across the sky: hard to fly through, easy to walk round.
		Plasma = {
			Item = "BrawlTurretPlasma",
			Health = 70,
			Range = 115,
			Turn = 150,
			Open = 16,
			Muzzle = 3.4,
			Burst = 1.15,
			Bolts = 7, -- (an odd number: the middle one goes where it's aimed)
			Fan = 15,
			Jitter = 1.5,
			Pitch = 2.5,
			Damage = 12,
			Speed = 150,
			Radius = 3,
			Lead = 0.8,
			Color = Color3.fromRGB(90, 255, 140),
			Core = Color3.fromRGB(225, 255, 235),
			Shell = Color3.fromRGB(30, 44, 48),
		},
		-- A jet of flame Range studs long, Cone degrees either side of its line: Burn a second off
		-- everyone of its owner's rivals in it. Short, wide and deadly: it holds a doorway or a gap.
		-- Quick to light (its own Lock) and to come round: someone flying through its short reach is
		-- only in it for half a second, and at the common Lock it never caught them.
		Fire = {
			Item = "BrawlTurretFire",
			Health = 90,
			Range = 50,
			Turn = 240,
			Open = 25,
			Muzzle = 3.2,
			Lock = 0.15,
			Burn = 28,
			Cone = 15,
			Color = Color3.fromRGB(255, 120, 30),
			Core = Color3.fromRGB(255, 232, 170),
			Shell = Color3.fromRGB(70, 44, 34),
		},
	},
	Order = { "Laser", "Gun", "Plasma", "Fire" },
}

-- The squares (Config takes them in as its own: Config.Items, Config.ItemOrder). Attr is the
-- brawl's own attribute, so they're on a fighter for exactly as long as the brawl has them, on
-- nobody else, and nothing of them is saved; Only keeps them to a Career round.
-- (Each square's one line over the hotbar, UI/HUD: what a click does, and with TURRET_RECALL
-- the key that takes them back. One line each: 2026-12-17, "the instruction text should always
-- be one line".)
local RECALL_HINT = if TURRET_RECALL then " · R: take back all of this kind" else ""
local Items: { [string]: any } = {
	BrawlTurretLaser = {
		Icon = "🔴",
		Name = "T-LASER",
		Hint = "Click: drop a laser turret"
			.. (if TURRET_RECALL then RECALL_HINT else " · its beam burns hotter as it holds"),
	},
	BrawlTurretGun = {
		Icon = "🟡",
		Name = "T-GUN",
		Hint = "Click: drop a machine gun turret"
			.. (if TURRET_RECALL then RECALL_HINT else " · a fast stream of tracers"),
	},
	BrawlTurretPlasma = {
		Icon = "🟢",
		Name = "T-PLASMA",
		Hint = "Click: drop a plasma turret"
			.. (if TURRET_RECALL then RECALL_HINT else " · bolts fanned across the sky"),
	},
	BrawlTurretFire = {
		Icon = "🟠",
		Name = "T-FIRE",
		Hint = "Click: drop a fire turret"
			.. (if TURRET_RECALL then RECALL_HINT else " · a jet of flame at whoever comes near"),
	},
}
local ItemOrder: { string } = {}
local KindOf: { [string]: string } = {}
for _, kind in T.Order do
	local spec = (T.Kinds :: any)[kind]
	local info = Items[spec.Item]
	info.Attr = T.Attr
	info.Only = "Career"
	info.Use = true
	info.Cooldown = T.DropGap
	table.insert(ItemOrder, spec.Item)
	KindOf[spec.Item] = kind
end

local Turrets = {}

Turrets.On = BRAWL_TURRETS
Turrets.Recall = BRAWL_TURRETS and TURRET_RECALL
Turrets.T = T
Turrets.Items = if BRAWL_TURRETS then Items else {}
Turrets.ItemOrder = if BRAWL_TURRETS then ItemOrder else {}
Turrets.KindOf = KindOf

-- What a turret's own fire is called where a hit names its weapon (Career/Brawl.hurt's `weapon`).
local PREFIX = "Turret"
function Turrets.weapon(kind: string): string
	return PREFIX .. kind
end
function Turrets.fires(weapon: any): boolean
	return typeof(weapon) == "string" and string.sub(weapon, 1, #PREFIX) == PREFIX
end

-- `a` (a unit vector) turned toward `b` (another) by `most` radians at the most: where it points
-- now, and the angle still between them.
function Turrets.turn(a: Vector3, b: Vector3, most: number): (Vector3, number)
	local angle = math.acos(math.clamp(a:Dot(b), -1, 1))
	if angle <= most or angle < 1e-4 then
		return b, 0
	end
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-5 then
		-- (Straight behind it: round, not over the top.)
		axis = if math.abs(a.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	end
	return CFrame.fromAxisAngle(axis.Unit, most):VectorToWorldSpace(a).Unit, angle - most
end

-- The way from `from` to where a target at `pos` going `vel` will be when a shot of `spec`'s gets
-- there (its Speed and the share of the lead it takes; a beam, no Speed, is aimed straight at it).
function Turrets.lead(spec: any, from: Vector3, pos: Vector3, vel: Vector3): Vector3
	local to = pos - from
	if to.Magnitude < 0.05 then
		return Vector3.new(0, 0, -1)
	end
	local speed = spec.Speed
	if typeof(speed) ~= "number" or vel.Magnitude < 0.5 then
		return to.Unit
	end
	local share = spec.Lead or 1
	local t = math.min(to.Magnitude / speed, T.LeadMax)
	t = math.min((pos + vel * (t * share) - from).Magnitude / speed, T.LeadMax) -- (once more, from where that put it)
	local at = pos + vel * (t * share) - from
	return if at.Magnitude > 0.05 then at.Unit else to.Unit
end

-- A line up to `degrees` off `look`, evenly over the cone (server/Gun's `spread`).
function Turrets.spread(rng: Random, look: Vector3, degrees: number): Vector3
	if degrees <= 0 then
		return look
	end
	local up = if math.abs(look.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt(Vector3.zero, look, up)
	local a = rng:NextNumber(0, math.pi * 2)
	local r = deg(degrees) * math.sqrt(rng:NextNumber())
	return (cf * CFrame.Angles(math.sin(a) * r, math.cos(a) * r, 0)).LookVector
end

-- A burst's bolts (the plasma scatter): spec.Bolts lines fanned evenly spec.Fan degrees either
-- side of `aim`, each spec.Jitter off its place and spec.Pitch up or down, by `seed`: the server
-- and every client get the same lines from the same seed.
function Turrets.fan(spec: any, aim: Vector3, seed: number): { Vector3 }
	local rng = Random.new(seed)
	local up = if math.abs(aim.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt(Vector3.zero, aim, up)
	local n: number = spec.Bolts
	local list = table.create(n)
	for i = 1, n do
		local place = if n > 1 then ((i - 1) / (n - 1) * 2 - 1) * spec.Fan else 0
		local yaw = place + rng:NextNumber(-spec.Jitter, spec.Jitter)
		local pitch = rng:NextNumber(-spec.Pitch, spec.Pitch)
		list[i] = (cf * CFrame.Angles(0, deg(yaw), 0) * CFrame.Angles(deg(pitch), 0, 0)).LookVector
	end
	return list
end

-- How far `p` is from the stretch that starts at `a` and runs `len` studs along `dir` (a unit).
function Turrets.offLine(p: Vector3, a: Vector3, dir: Vector3, len: number): number
	local along = math.clamp((p - a):Dot(dir), 0, len)
	return (p - (a + dir * along)).Magnitude
end

return Turrets
