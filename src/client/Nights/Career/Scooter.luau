-- ModuleScript → Client.Nights.Career.Scooter
-- The electric scooter, client side (server Career/Scooter builds it and decides what hurts;
-- docs/CAREER.md).
--   • Your own ride, while player attr CareerScooter is set and the model CareerScooterRide is in
--     your character: the humanoid driven at the scooter's own pace (up to TOP studs/s, 50 mph, on
--     any hard ground: a road, a pavement, concrete, a gravel shoulder, a floor; a little less
--     on grass, earth, sand, mud once the wheels have been on it SOFT_HOLD; a short ramp up,
--     momentum, S brakes), A / D or the stick steers (the view turns with it; a stick FULL_STICK
--     of the way forward is flat out, so steering with it costs no pace) and with W held it also
--     eases round to where you look (not while free look's on, Left Alt held: client/FreeLook).
--     Rolling freely, the body's kept at the pace on the speedo (PUSH_FROM): what it reads is
--     what you're doing.
--     Space jumps higher than on foot. Space again in the air (the pad's A, a phone's jump
--     button) is the trick, and the only one (TRICKS_SIMPLE, 2026-12-14): it spins it round. Off
--     something high (the ground under you FLIP_DROP or more below where the wheels last stood:
--     a roof, the truck's box, a car, a ledge) the first press flips it backward instead, once
--     in each time off the ground, and the next spins it (airTrick). Space again mid-trick (one
--     still going round, or only just come round) goes straight into the other one, the spin into
--     the backflip and the backflip into the spin, from wherever the first has got to: it keeps
--     coming round under the new one (CHAIN, 2026-12-15). (With TRICKS_SIMPLE off, as
--     it was: Space in the air spins it, Q / Y spins it too, Z / X whips the deck round under
--     your feet, R / B flips it backward.) A trick holds you up while it goes round
--     (a kick up of POP as it starts, then hardly sinking: FLOAT seconds of that in each time off
--     the ground; with TRICK_SPAM each trick has that of its own, so trick after trick never
--     comes down), so one started anywhere in a jump is round before the wheels touch. Land
--     mid-trick anyway and it whips the rest of the way round: you ride on. Land far too hard
--     (LAND_HARD) and you're thrown ("bail").
--     Shift held, rolling at DRIFT_MIN or more: a drift. The bar turns it DRIFT_TURN as fast and
--     it comes round to where you look DRIFT_CHASE as fast, the tail hanging out (the body's
--     turned past the heading: `slip`), for a little of the pace: sharp turns. Shift held is
--     also the boost (BOOST): BOOST_TOP, 60 mph, is the most it does then.
--     Come down on a fence's top rail, a railing or the top of a wall, going more or less its
--     way at GRIND_MIN or more, and you ride it like a rail: drawn onto its line, the heading
--     the rail's (the bar and the look let go), sparks under the deck, till it ends or you jump
--     off (railUnder, railLine).
--     Mid-trick in the air (a spin, a whip or a flip going, or just come round: WALL_TRICK_AFTER)
--     and something solid and tall in reach (a wall, a fence, a car; at WALL_MIN or more): you
--     bounce off it instead of hitting it, by yourself. From the side the heading's thrown back
--     off it like a ball off a cushion, up and out with a spin; head on it's a flip back the way
--     you came. A wall close alongside counts (wallFace, wallKick). That spin or flip is a trick
--     too, so across an alley it goes wall to wall. (Until 2026-12-14 it took a press of Space
--     timed just before the wall: WALL_ON_PRESS.)
--     The road ahead is watched: a wall, a creature, a car head on at CRASH studs/s or more, a
--     whole window at GLASS, a person at HIT: the server's told ("crash" / "hit") and you're
--     thrown. A sudden dead stop against something the look-ahead missed counts as a crash too.
--     F / L / d-pad right: the headlight's next step, high → medium → off (while you ride, F is
--     the scooter's even if you wear the headlamp: the owner asked for F, 2026-12-13). The speed
--     (MPH) and the light, bottom right; a quiet hint line. While player attr CareerScooterDebug
--     is set (the server's `career scooter speed`), the server's told the pace every REPORT_EVERY.
--   • Everyone's, on every client: the motor's whine and the wheels by speed and ground, a clack
--     on landing, the wheels turning, the bar steering, the lean into a turn, the tricks (player
--     attr CareerScooterTrick, from the rider's word: the spin, the tailwhip, the flip), the rider
--     posed on it (hands on the grips, the left foot forward, knees soft; tucked in the air); and
--     with it folded in hand, the arm hangs with its weight.
-- The tricks and the lean turn the body's Root joint and the scooter's Motor6D ScooterMount
-- together (the physics root itself stays upright); in first person your view turns with you.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)
local FreeLook = require(script.Parent.Parent.Parent.FreeLook)

local Scooter = {}

local ITEM = "CareerScooter"
local RIDE = "CareerScooterRide"
local RIDING = "CareerScooter"
local TRICK = "CareerScooterTrick"
local LIGHT_OFF = "CareerScooterLightOff"
local LIGHT_LOW = "CareerScooterLightLow" -- (medium: the server's, Career/Scooter)

-- Riding (studs, seconds) ---------------------------------------------------------------------
local TOP = 67 -- flat out on good ground: 50 mph on the HUD's scale (the car's 62; server Career/Scooter's TOP)
-- The boost (2026-12-16, the owner: "also if you press shift while riding the scooter, you should
-- be able to reach 60mph, its like the run for the scooter"). true: with Shift held (the stick's
-- click on a pad) the most it does is BOOST_TOP instead of TOP, and it picks up a little harder
-- on the way; let go and it eases back to TOP. Shift is the drift's key too (DRIFT_*, the owner's
-- before it: "press shift while moving and it will drift in your direction"), and still is: held
-- in a turn it drifts, as it did, from the higher pace. Nothing is spent on it (no stamina). The
-- server takes a rider's word up to its TOP x 1.2, 80.4 studs/s (server Career/Scooter's
-- `claimed`): BOOST_TOP has to stay under that.
-- The switch is Shared.Nights.Career's SCOOTER_BOOST (the hotbar's words go with it). `false`:
-- TOP is the most whatever's held, and Shift only drifts, as it was.
local BOOST = Shared.ScooterBoost == true
local BOOST_TOP = 80 -- studs/s with Shift held: 60 mph on the HUD's scale
local ACCEL = 34 -- studs/s² from a standstill, tapering off toward the top...
local ACCEL_MIN = 10 -- ...to this (0 to 50 mph in about two and a half seconds, and soon back at it after a dip)
local COAST = 4 -- studs/s² slowing with nothing on the throttle, plus...
local DRAG = 0.025 -- ...this × the speed
local BRAKE = 70 -- studs/s² on the brake
local TURN_SLOW, TURN_FAST = 4.6, 1.5 -- rad/s the bar turns it, walking pace / flat out
local PIVOT_TURN = 3 -- rad/s turning it round at a standstill
local CHASE = 3 -- /s the heading eases round to the look (W held)...
local CHASE_MAX = math.rad(100) -- ...unless you're looking back
local AIR_TURN = 0.5 -- × the steering in the air
local AIR_DRAG = 0.5 -- studs/s² lost in the air
local JUMP = 7.4 -- studs (4.5 on foot; the tonic's own on top)
local CRASH = 45 -- studs/s head on into something solid: thrown (server's CRASH)
local HIT = 22 -- ...into a person
local CREATURE = 30 -- ...into a creature
local GLASS = 28 -- ...into a whole window: through it
local GLASS_SILL = 2.6 -- studs over the bottom of the glass the body's middle is put (its feet clear the sill)
local GLASS_LIFT = 5.5 -- ...if that's no more than this far up (a ground-floor window from the ground)
local GLASS_CARRY = 0.7 -- of the pace kept going in, till the server's throw comes
local LAND_HARD = 80 -- studs/s falling: too hard to ride it out
-- A trick holds you up while it goes round (the owner, 2026-12-13: "so ... we can actually do our
-- trick in mid air, as i keep falling and breaking my face". A jump is 0.55 s of air and a spin
-- 0.52 s: started later than a tenth of a second after take-off it could not be landed).
local FLOAT = 1 -- s of being held up in each time off the ground (a flip, or a spin and a whip)...
local SINK = 2 -- ...sinking no faster than this, studs/s, while a trick's going round...
local POP = 10 -- ...from a kick up of this, studs/s, as it starts (a quarter of a stud)
-- Trick after trick keeps you up (2026-12-16, the owner: "also make it so if a player perpetually
-- spams the scooter tricks in midair they can stay in air indefinitely, just because its funny").
-- true: every trick started in the air, the first or one taking over from another (CHAIN), has
-- FLOAT of its own and a kick up of its own (SPAM_POP for one that takes over), so Space pressed
-- over and over never comes down: it climbs a little and then bobs there. The climb stops
-- SPAM_RISE over where the first trick of this time off the ground began (no kick above that,
-- only the holding up), so it's staying up, not flying off: math.huge there and it climbs for
-- as long as it's pressed (seen: 1.5 studs a second). Stop pressing and it falls as it always
-- did.
-- `false`: FLOAT is one budget for each time off the ground and only the first trick kicks up, as
-- it was (a chain stays up no longer than tricks one after the other did).
local TRICK_SPAM = true
local SPAM_POP = 16 -- studs/s up as a trick takes over from another (two thirds of a stud)
local SPAM_RISE = 6 -- studs: the most trick after trick lifts you over where the first one began
-- The kick off a wall (2026-12-13, the owner: "when we're next to a wall in our scooter and we're
-- in middair we can bounce off of it or do some like cool thing, like if we approach it from the
-- side instead of head on and with some speed", then: "if we're about to make contact with an
-- object and we press space before we get smacked then it transitions into a parkour trick or a
-- wall ride and bouce").
-- The drift (2026-12-13, the owner: "you do press shift while moving and it will drift in your
-- direction, so you can make sharp turns").
local DRIFT_MIN = 12 -- studs/s: slower than this Shift does nothing
local DRIFT_TURN = 2.4 -- × the bar's turn rate while it's held...
local DRIFT_RATE = 5.5 -- ...up to this, rad/s
local DRIFT_CHASE = 3 -- × how fast the heading comes round to where you look (W held)
local DRIFT_SCRUB = 12 -- studs/s² it costs, turning as hard as it will
local DRIFT_SLIP = 0.16 -- s × the turn rate: how far round the tail hangs, rad...
local DRIFT_SLIP_MAX = math.rad(32) -- ...at the most
-- The grind (2026-12-13, the owner: "by default if you jump on a fence on your scooter, you ride
-- it like a rail").
local GRIND_MIN = 8 -- studs/s: slower than this a rail's just something you landed on
local GRIND_CATCH = 1.6 -- studs to either side it's caught from, coming down onto it
local GRIND_DROP = 2.5 -- studs under the wheels it's looked for
local GRIND_WIDE = 1.3 -- studs across at the most (wider is a floor)...
local GRIND_LONG = 5 -- ...studs along at the least...
local GRIND_UP = 1.2 -- ...and standing this far proud of the ground either side of it
local GRIND_ALONG = 0.35 -- (a cosine) how far the heading and the rail must agree: across it you hop over
local GRIND_PULL = 14 -- /s the body's drawn onto its line
-- What sets the kick off. The owner, 2026-12-14: "how the bounce off walls should work is just,
-- if we're doing a trick in mid air, then it will automatically bounce you off the wall". So a
-- trick going in the air is the trigger, and the timed press of Space (the day before's rule) is
-- off. To have it as it was: WALL_ON_TRICK = false, WALL_ON_PRESS = true. Both true: either.
local WALL_ON_TRICK = true
local WALL_ON_PRESS = false
local WALL_TRICK_AFTER = 0.25 -- s after a trick's come round that the air still counts as mid-trick
local WALL_MIN = 14 -- studs/s: slower than this there's no kick
local WALL_EARLY = 0.5 -- s a press of Space is kept, waiting for the wall to come into reach (WALL_ON_PRESS)
local WALL_REACH = 2.2 -- studs ahead it's kicked from, plus two frames' travel (probe's crash is 1.4)
local WALL_SIDE = 2.8 -- studs to a wall alongside
local WALL_HEAD_ON = 0.8 -- (a cosine) straighter at it than this: the flip back off it
local WALL_OUT = 0.45 -- how hard it kicks out from the wall, against the pace along it
local WALL_KEEP = 0.95 -- of the pace kept off a wall taken from the side...
local WALL_KEEP_FLIP = 0.6 -- ...and head on
local WALL_POP = 38 -- studs/s up off it (a jump is 54)...
local WALL_POP_FLIP = 48 -- ...and head on: room for the flip
local WALL_GAP = 0.3 -- s between two kicks (across an alley, wall to wall)
local WALL_BOX = Vector3.new(1.4, 1.8, 0.4) -- what's felt for, from WALL_UP above the middle of the body:
local WALL_UP = 0.5 -- chest high and up, so a kerb, a step or a low rail is never a wall
local WALL_TALL = 2.5 -- studs high at the least, and...
local WALL_WIDE = 2 -- ...this wide: a fence's rail or a post is no wall (the rail's for riding: the grind)
-- The tricks made simple (2026-12-14, the owner: "for the skate board tricks, there shouldn't be
-- all these other commands, its just you press space while you're already up and you do that one
-- trick, no back flips maybe you could make it so you automatically do a backflip if you're
-- jumping from a platform above a certain distance off the ground, because then it would make
-- sense, so it automatically would if you jump and press space, and then after would be the
-- default trick if you press space again"). Space in the air is the only trick input: the spin;
-- off something high, the backflip first (once in each time off the ground), then the spin. No
-- Q / Z / R, no Y / X / B on a pad, no touch buttons (a phone's jump button is its Space). The
-- switch is shared Nights/Career's SCOOTER_TRICKS_SIMPLE (the shop's and the hotbar's words turn
-- with it); false: the keys and the rule as they were.
local TRICKS_SIMPLE = Shared.ScooterTricksSimple == true
-- "High" is the drop, not the height of the jump: how far the ground under you now is below the
-- ground the wheels last stood on. On the flat that's 0 however high the jump goes (7.5 studs;
-- 19 on the nitrogen), so a jump on level ground never flips. Measured 2026-12-14, over the
-- ground: a kerb 0.65, a ramp 1.0, a stoop 1.3, a porch or a deck 1.4; the truck's box 3.6, a
-- car's roof 5.6, the truck's cab 9, a porch roof 10.4, the truck's roof 12.3.
local FLIP_DROP = 3 -- studs: off the truck's box and anything higher, not off a porch or a kerb
local FLIP_STOOD = 2.6 -- studs under the wheels the ground they stand on is looked for (a humanoid's own floor: 2.5)
-- The tricks chained (2026-12-15, the owner: "when i press space while jumped on my scooter, that
-- should count as doing a trick, and any jump i hit while doing that should cause the transition
-- to the other trick"). Two things, on shared Nights/Career's SCOOTER_TRICK_CHAIN (false: as it
-- was, a press mid-trick does nothing and a press in a jump's first moments is lost).
-- Space pressed mid-trick (one going round, or come round within WALL_TRICK_AFTER: the same
-- "mid-trick" a wall goes by) starts the other one there and then, a spin into the backflip and
-- the backflip into a spin. The first keeps coming round under the new one and their turns add
-- up (bodyTurn), so nothing snaps back upright and nothing jumps; everyone else sees the same
-- (readTrick). The new one gets no kick up of its own (POP) and no time of its own held up:
-- FLOAT is one budget for each time off the ground, as it was, so a chain stays up no longer
-- than tricks one after the other did. Land mid-chain and every trick in it whips the rest of
-- the way round. Without the air for a backflip (FLIP_AIR) it's another spin, the same way round.
-- And a press that can't be answered the instant it comes is kept, not lost: in the first
-- moments off the ground (into a jump the humanoid's floor still reads as ground for 0.05 s,
-- then the 0.04 s after take-off: a quick double tap of Space did nothing), or sooner than `gap`
-- after the last trick started.
local CHAIN = {
	on = TRICKS_SIMPLE and Shared.ScooterTrickChain == true,
	gap = 0.3, -- s from one trick's start to the next one's in a chain, at the least (the server passes one on every 0.2 s)
	keep = 0.3, -- s a press is kept for, waiting for that or for the wheels to be seen off the ground
}
local JUMP_TAP = 0.2 -- s since a phone's jump button last asked: a new press of it
local MOUNT_GRACE = 0.3 -- s after getting on before a dead stop counts as a crash
local LAND_GRACE = 0.15 -- ...and after a landing
local CLEAR_WAIT = 2 -- s to wait for the server after a throw before driving again
local PRIORITY = 3500 -- (above Controls and the hotbar; under the cars' 3600)
local FULL_STICK = 0.6 -- of a stick's travel forward (or back) is all of the throttle (or the brake)
local HARD = 0.7 -- Vehicles.Surfaces' speed from which ground is hard: all of TOP on it
local SOFT_HOLD = 0.35 -- s on soft ground before it costs any pace (not a worn road's patches, a kerb's strip of lawn)
local PUSH_FROM = 0.3 -- rolling at this much of the pace asked, or more, the body's topped up to it...
local PUSH_MIN = 6 -- ...and at this, studs/s, at the least (not from a standstill, not against a wall)...
local PUSH_GAP = 1 -- ...less this, studs/s
-- (PUSH_FROM was 0.8, and with the pace asked held to STALL over the body's own that was never
-- met under 32 studs/s: a body stuck at a walk for any reason stayed there, 15 mph for good.)
local STALL = 8 -- studs/s the pace asked may run ahead of what the body's really doing
local DEBUG = "CareerScooterDebug" -- player attr (server `career scooter speed`): report the pace
local REPORT_EVERY = 0.5
-- Guns on it (2026-12-16, the owner: "also add it so you can shoot guns on a scooter"). The
-- switch is shared Nights/Career's SCOOTER_GUNS (the server's keeper lets a gun in hand ride on:
-- server Career/Scooter's `armed`); false: none of this, a gun picked while riding folds it.
-- With a gun of yours out while you ride:
--   • the arms leave the grips and hold it (client/Avatar.rideGun: the same two-handed hold as
--     on foot, from the chest as it sits on the scooter), the legs and the hips ride as they did;
--   • it points where you look. In third person as far round as `yaw` either side of the
--     heading, `twist` of that in the waist and the rest in the arms (looking further back, the
--     shot still goes to the crosshair: client/Gun). In first person all the way round: only
--     your arms show there, so the chest turns the whole way with the view. Through a spin or a
--     flip it goes round with you;
--   • `free`: the heading no longer eases round to where you look with W held (CHASE), so you
--     can ride one way and shoot another, as from a moped's saddle; A / D steer and the view
--     still turns with the bar. false: it eases round to the look as with the bars in hand;
--   • the scooter's square stays lit on the hotbar (a switch square's green); the gun's square
--     pressed again, or the scooter's, puts your hands back on the bars (Hotbar.awayTo), and a
--     click then folds it as always. A click with the gun out is the gun's.
-- Everyone else sees the gun along your heading, tipped by your look (LookPitch): which way you
-- look round isn't sent.
local GUN = {
	on = Shared.ScooterGuns == true,
	free = true,
	yaw = math.rad(115),
	twist = 0.6,
	ease = 14, -- /s the gun comes round to the look, third person
}

-- Looks -----------------------------------------------------------------------------------------
local LEAN_MAX = math.rad(16)
local WHEELBASE = 2.11 -- studs, axle to axle (server's FRONT_Z..REAR_Z)
local WHEEL_R = 0.24
local STEER_MAX = 0.55 -- rad the bar turns
local TUCK = 0.25 -- studs the scooter's pulled up under you in the air
local WHIP_LIFT = 0.95 -- studs the feet come up off it while the deck goes round
local TRICK_TIME = { Spin = 0.52, Whip = 0.42, Flip = 0.8 }
local FLIP_AIR = 0.55 -- s of air to start a flip: what's left of the fall, plus what's left of FLOAT
local FLIP_PIVOT = Vector3.new(0, -0.6, 0) -- (root space: about the hips)
local RAY_EVERY = 0.15 -- s between each rider's ground checks
local EARSHOT = 160 -- studs: further than this, no sounds, no posing
local LEG_REACH = 0.93 -- × the leg's length, hip to ankle, standing on it
local BLOCKERS =
	{ "Hidden", "Ragdoll", "CareerDowned", "CareerCuffing", "Grabbed", "Crawling", "InCutscene", "AtComputer" }
local SOFT = { Gravel = true, Grass = true, Mud = true, Water = true }

local player = Players.LocalPlayer
local deps: any = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false
local probeParams = RaycastParams.new()
probeParams.FilterType = Enum.RaycastFilterType.Exclude
probeParams.IgnoreWater = true
probeParams.RespectCanCollide = false

-- Little helpers --------------------------------------------------------------------------------

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function ease(u: number): number
	return (1 - math.cos(math.pi * math.clamp(u, 0, 1))) / 2
end

local function yawOf(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

local function headingOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else nil
end

local function standHeight(h: Humanoid, root: BasePart): number
	if h.RigType == Enum.HumanoidRigType.R6 then
		return root.Size.Y / 2 + 2
	end
	return h.HipHeight + root.Size.Y / 2
end

local function surfaceOf(mat: Enum.Material): any
	return Vehicles.Surfaces[mat.Name] or Vehicles.Surfaces.Default
end

-- × the top speed on this ground: all of it on anything hard (HARD: asphalt, pavement, concrete,
-- the gravel shoulder, a floor: it read 49 on a sidewalk and 48 on the shoulder once, never the
-- 50 it's sold as); soft ground costs it a little (grass about 42 mph). (It cost the wheels more
-- than a car once, m ^ 1.5: 28 mph on the lawns, most of the town off the street.)
local function surfaceMult(mat: Enum.Material): number
	local m = (surfaceOf(mat).speed :: number) or 1
	return if m >= HARD then 1 else 0.6 + 0.4 * math.min(m, 1)
end

local function send(value: { [string]: any })
	value.career = "Scooter"
	Net.Request:FireServer("Drive", value)
end

local controls: any = nil
local function moveVector(): Vector3
	if controls == nil then
		controls = false
		local ok, module = pcall(function()
			local pm = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)
			return pm and (require(pm :: ModuleScript) :: any):GetControls()
		end)
		if ok and module then
			controls = module
		end
	end
	if controls then
		local ok, v = pcall(function()
			return controls:GetMoveVector()
		end)
		if ok and typeof(v) == "Vector3" then
			return v
		end
	end
	return Vector3.zero
end

local function loopSound(id: string?, parent: Instance): Sound?
	if not id or id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Looped = true
	s.Volume = 0
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = 70
	s.Parent = parent
	s:Play()
	return s
end

-- Joints (either kind) ------------------------------------------------------------------------------

local function frames(j: any): (CFrame?, CFrame?)
	if j:IsA("Motor6D") then
		return j.C0, j.C1
	end
	local a0, a1 = j.Attachment0, j.Attachment1
	if a0 and a1 then
		return a0.CFrame, a1.CFrame
	end
	return nil, nil
end

-- The smallest turn taking unit direction `u` onto unit direction `w`.
local function turn(u: Vector3, w: Vector3): CFrame
	local axis = u:Cross(w)
	local s = axis.Magnitude
	if s < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis / s, math.atan2(s, u:Dot(w)))
end

-- The turn about unit `axis` that brings `from` onto `to`, both seen square to the axis.
local function twist(axis: Vector3, from: Vector3, to: Vector3): CFrame
	local f = from - axis * from:Dot(axis)
	local t = to - axis * to:Dot(axis)
	if f.Magnitude < 1e-4 or t.Magnitude < 1e-4 then
		return CFrame.identity
	end
	f, t = f.Unit, t.Unit
	return CFrame.fromAxisAngle(axis, math.atan2(f:Cross(t):Dot(axis), f:Dot(t)))
end

type Writes = { [any]: CFrame }

-- A two-bone limb (shoulder-elbow-wrist, hip-knee-ankle) from `parent` (the frame of the part the
-- first joint hangs off, in the root's space) to `target`: a CFrame puts the end part exactly
-- there, a Vector3 puts its pivot's far side on that point (the end joint straight). The middle
-- joint bends toward `pole`; `fold` +1 folds it like an elbow (forward), -1 like a knee (back).
-- Adapted from client Avatar's two-bone reach.
local function limb(
	out: Writes,
	j1: any,
	j2: any,
	j3: any,
	parent: CFrame,
	target: CFrame | Vector3,
	pole: Vector3,
	fold: number
): boolean
	local s0, s1 = frames(j1)
	local e0, e1 = frames(j2)
	local w0, w1 = frames(j3)
	if not (s0 and s1 and e0 and e1 and w0 and w1) then
		return false
	end
	local base = parent * s0
	local S = base.Position
	local upper = e0.Position - s1.Position
	local fore = w0.Position - e1.Position
	local a, b = upper.Magnitude, fore.Magnitude
	if a < 0.05 or b < 0.05 then
		return false
	end
	local wrist: Vector3
	if typeof(target) == "CFrame" then
		wrist = (target * w1).Position
	else
		local away = target - S
		wrist = target - (if away.Magnitude > 1e-3 then away.Unit else Vector3.zero) * w1.Position.Magnitude
	end
	local to = wrist - S
	local d = math.clamp(to.Magnitude, math.abs(a - b) + 0.02, a + b - 0.002)
	local dir = if to.Magnitude > 1e-3 then to.Unit else -parent.UpVector
	local cosA = math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1)
	local out_ = pole - dir * pole:Dot(dir)
	out_ = if out_.Magnitude > 1e-3 then out_.Unit else -parent.UpVector
	local E = S + dir * (a * cosA) + out_ * (a * math.sqrt(1 - cosA * cosA))
	local W = S + dir * d
	local along = base:VectorToObjectSpace(E - S).Unit
	local tS = turn(s1:VectorToObjectSpace(upper).Unit, along)
	local hinge = along:Cross(base:VectorToObjectSpace(W - E)) * fold
	if hinge.Magnitude > 1e-3 then
		local x = tS:VectorToWorldSpace(s1:VectorToObjectSpace(Vector3.xAxis))
		tS = twist(along, x, hinge.Unit) * tS
	end
	local mid = base * tS * s1:Inverse() * e0
	local tE = turn(e1:VectorToObjectSpace(fore).Unit, mid:VectorToObjectSpace(W - E).Unit)
	local tW = CFrame.identity
	if typeof(target) == "CFrame" then
		local endBase = mid * tE * e1:Inverse() * w0
		tW = endBase:ToObjectSpace(target * w1).Rotation
	end
	out[j1] = tS
	out[j2] = tE
	out[j3] = tW
	return true
end

-- A rigid limb (R6) swung so its -Y runs from its pivot toward `target`.
local function point(out: Writes, j: any, parent: CFrame, target: Vector3)
	local f0, f1 = frames(j)
	if not (f0 and f1) then
		return
	end
	local base = parent * f0
	local want = base:VectorToObjectSpace(target - base.Position)
	if want.Magnitude < 1e-3 then
		return
	end
	out[j] = turn(f1:VectorToObjectSpace(-Vector3.yAxis).Unit, want.Unit)
end

type Joints = { [string]: any }
type Cache = { joints: Joints, dirty: boolean, conns: { RBXScriptConnection } }
local jointCache: { [Model]: Cache } = {}

local function jointsOf(char: Model): Joints
	local c = jointCache[char]
	if not c then
		local made: Cache = { joints = {}, dirty = true, conns = {} }
		local function mark(d: Instance)
			if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
				made.dirty = true
			end
		end
		table.insert(made.conns, char.DescendantAdded:Connect(mark))
		table.insert(made.conns, char.DescendantRemoving:Connect(mark))
		jointCache[char] = made
		c = made
	end
	local cache = c :: Cache
	if cache.dirty then
		cache.dirty = false
		table.clear(cache.joints)
		local ride = char:FindFirstChild(RIDE)
		for _, d in char:GetDescendants() do
			if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and not (ride and d:IsDescendantOf(ride)) then
				cache.joints[d.Name] = d
			end
		end
	end
	return cache.joints
end

local function dropCache(char: Model)
	local c = jointCache[char]
	if c then
		for _, conn in c.conns do
			conn:Disconnect()
		end
		jointCache[char] = nil
	end
end

-- Views: every rider (and carrier), every client --------------------------------------------------

-- (`prev`: the trick this one took over from, still coming round under it: CHAIN.)
type Trick = { kind: string, dir: number, t0: number, time: number, n: number?, landing: number?, prev: Trick? }

type View = {
	p: Player,
	char: Model,
	model: Model,
	hum: Humanoid,
	root: BasePart,
	base: BasePart,
	mount: Motor6D,
	steerM: Motor6D?,
	whipM: Motor6D?,
	frontSpin: Motor6D?,
	rearSpin: Motor6D?,
	handL: Attachment?,
	handR: Attachment?,
	footF: Attachment?,
	footB: Attachment?,
	stand: number,
	spin: number,
	steer: number,
	lean: number,
	tuck: number,
	yaw: number?,
	yawRate: number,
	speed: number,
	lastPos: Vector3?,
	air: boolean,
	airSince: number,
	fallMax: number,
	landPulse: number,
	rayAt: number,
	sound: string,
	trick: Trick?,
	trickSeen: string?,
	whine: Sound?,
	road: Sound?,
	gravel: Sound?,
	running: Sound?,
	runningVol: number?,
	writes: Writes,
	touched: { [any]: boolean },
	-- (GUN: a gun's out. Its yaw off the heading, how much of that is the waist's, and the chest
	-- in the root's space as posed this frame, for Avatar.rideGun.)
	armed: boolean,
	gunYaw: number,
	gunTwist: number,
	gunPitch: number?,
	gunFirst: boolean,
	gunTurn: CFrame,
	chest: CFrame?,
}

local views: { [Player]: View } = {}
local carriers: { [Player]: { char: Model, writes: Writes, touched: { [any]: boolean } } } = {}

-- The local rider's state (the views read its trick and turn for your own scooter).
local me = {
	active = false,
	char = nil :: Model?,
	hum = nil :: Humanoid?,
	root = nil :: BasePart?,
	yaw = 0,
	speed = 0,
	steer = 0,
	yawRate = 0,
	camTurn = 0,
	since = 0,
	airborne = false,
	takeoffAt = 0,
	landedAt = 0,
	fallMax = 0,
	floatLeft = 0, -- (s of FLOAT left this time off the ground)
	groundY = 0, -- (the top of the ground the wheels last stood on: FLIP_DROP)
	flipped = false, -- (the backflip's been done this time off the ground: TRICKS_SIMPLE)
	slow = 0,
	trick = nil :: Trick?,
	sent = nil :: number?,
	camSaved = nil :: CFrame?,
	softAt = nil :: number?, -- (os.clock() the wheels came onto soft ground)
	toldAt = 0, -- (the last speed report: DEBUG)
	wallWant = -99, -- (os.clock() of the last press of Space: a kick off a wall is wanted, WALL_EARLY)
	wallAt = -99, -- (the last kick)
	trickEnd = -99, -- (os.clock() the last trick came round in the air: WALL_TRICK_AFTER)
	lastKind = nil :: string?, -- (...and which it was, this time off the ground: CHAIN)
	want = nil :: number?, -- (os.clock() of a press of Space no trick has answered yet: CHAIN.keep)
	wallTrick = nil :: { kind: string, dir: number, at: number }?, -- (its spin or flip, owed once in the air)
	camOwed = 0, -- (rad the view still has to come round after a kick)
	slip = 0, -- (rad the body's turned past the heading: a drift's tail)
	grinding = false, -- (the wheels are on a rail)
	sparks = nil :: ParticleEmitter?, -- (under the deck while they are)
	asOthers = false, -- (a test: your own scooter posed as everyone else's is, its tricks from the attr: "ScooterPress")
	spamTop = math.huge, -- (TRICK_SPAM: the height the kicks stop at, this time off the ground; huge: not set yet)
	testGas = false, -- (a test: the throttle held, "ScooterPress" `gas`)
	testShift = false, -- (a test: Shift held, "ScooterPress" `shift`)
}

local function trickU(tr: Trick, t: number): number
	if tr.landing then
		-- (Landed mid-trick: the rest of the way round in a blink.)
		return math.clamp(tr.landing + (t - tr.t0) / 0.06, 0, 1)
	end
	return (t - tr.t0) / tr.time
end

-- How far round a trick is with the ones it took over from counted in (CHAIN: `prev`): the least
-- of them, so it's round when they all are. (Nothing under it: trickU.)
local function chainU(tr: Trick, t: number): number
	local u = trickU(tr, t)
	local under = tr.prev
	while under do
		u = math.min(u, trickU(under, t))
		under = under.prev
	end
	return u
end

-- A chain's tail let go, before another trick goes on top of `tr`: everything under the deepest
-- trick still going round (those have come round: no turn left in them).
local function trim(tr: Trick, t: number)
	local last = tr
	local under = tr.prev
	while under do
		if trickU(under, t) < 1 then
			last = under
		end
		under = under.prev
	end
	last.prev = nil
end

-- The turn the whole rider and scooter take (the root's space): the lean, then the trick.
local function bodyTurn(v: View, t: number): CFrame
	local ground = Vector3.new(0, -v.stand, 0)
	local q = CFrame.new(ground) * CFrame.Angles(0, 0, v.lean) * CFrame.new(-ground)
	local tr = v.trick
	if tr and tr.prev then
		-- (CHAIN: one trick taken over from another. Every spin's turn added up and every flip's:
		-- spun about its own upright, then flipped about the hips. A new trick starts at no turn
		-- and a finished one is a whole turn, so nothing jumps as one starts or ends.)
		local spin, flip = 0, 0
		local link: Trick? = tr
		while link do
			local e = ease(trickU(link, t))
			if link.kind == "Spin" then
				spin += link.dir * 2 * math.pi * e
			elseif link.kind == "Flip" then
				flip += 2 * math.pi * e
			end
			link = link.prev
		end
		q = CFrame.new(FLIP_PIVOT) * CFrame.Angles(flip, 0, 0) * CFrame.new(-FLIP_PIVOT) * CFrame.Angles(0, spin, 0) * q
	elseif tr then
		local e = ease(trickU(tr, t))
		if tr.kind == "Spin" then
			q = CFrame.Angles(0, tr.dir * 2 * math.pi * e, 0) * q
		elseif tr.kind == "Flip" then
			q = CFrame.new(FLIP_PIVOT) * CFrame.Angles(2 * math.pi * e, 0, 0) * CFrame.new(-FLIP_PIVOT) * q
		end
	end
	return q
end

local function bind(model: Model, p: Player, char: Model): View?
	local base = model:FindFirstChild("Base") :: BasePart?
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	local mount = base and base:FindFirstChild("ScooterMount")
	if not (base and root and hum and mount and mount:IsA("Motor6D")) then
		return nil
	end
	local barRoot = model:FindFirstChild("BarRoot")
	local deckRoot = model:FindFirstChild("DeckRoot")
	local function m(holder: Instance?, name: string): Motor6D?
		local found = holder and holder:FindFirstChild(name)
		return if found and found:IsA("Motor6D") then found else nil
	end
	local function a(holder: Instance?, name: string): Attachment?
		local found = holder and holder:FindFirstChild(name)
		return if found and found:IsA("Attachment") then found else nil
	end
	local frontHub = model:FindFirstChild("FrontHub")
	local rearHub = model:FindFirstChild("RearHub")
	local v: View = {
		p = p,
		char = char,
		model = model,
		hum = hum,
		root = root,
		base = base,
		mount = mount,
		steerM = m(barRoot, "ScooterSteer"),
		whipM = m(deckRoot, "ScooterWhip"),
		frontSpin = m(frontHub, "ScooterFrontSpin"),
		rearSpin = m(rearHub, "ScooterRearSpin"),
		handL = a(barRoot, "HandL"),
		handR = a(barRoot, "HandR"),
		footF = a(deckRoot, "FootF"),
		footB = a(deckRoot, "FootB"),
		stand = -mount.C0.Position.Y,
		spin = 0,
		steer = 0,
		lean = 0,
		tuck = 0,
		yaw = nil,
		yawRate = 0,
		speed = 0,
		lastPos = nil,
		air = false,
		airSince = 0,
		fallMax = 0,
		landPulse = 0,
		rayAt = 0,
		sound = "Road",
		armed = false,
		gunYaw = 0,
		gunTwist = 0,
		gunPitch = nil,
		gunFirst = false,
		gunTurn = CFrame.identity,
		chest = nil,
		trick = nil,
		trickSeen = p:GetAttribute(TRICK),
		whine = loopSound(Sounds.LightHum, base),
		road = loopSound(Vehicles.Sounds.Road, base),
		gravel = loopSound(Vehicles.Sounds.Gravel, base),
		running = nil,
		runningVol = nil,
		writes = {},
		touched = {},
	}
	-- (The footsteps' loop, silent while the wheels are doing the work.)
	local running = root:FindFirstChild("Running")
	if running and running:IsA("Sound") then
		v.running = running
		v.runningVol = running.Volume
	end
	return v
end

local function unpose(touched: { [any]: boolean })
	for j in touched do
		if j.Parent then
			j.Transform = CFrame.identity
		end
	end
	table.clear(touched)
end

local function drop(p: Player)
	local v = views[p]
	if not v then
		return
	end
	views[p] = nil
	for _, s in { v.whine, v.road, v.gravel } do
		if s then
			s:Destroy()
		end
	end
	local running = v.running
	if running and running.Parent and v.runningVol then
		running.Volume = v.runningVol
	end
	unpose(v.touched)
end

local function write(writes: Writes, touched: { [any]: boolean })
	for j, cf in writes do
		if j.Parent then
			j.Transform = cf
			touched[j] = true
		end
	end
end

-- The rider on it, R15: the hips raised onto the deck (knees soft) and turned a little to the
-- back foot's side, the shoulders squared back to the bar, both hands on the grips, the left
-- foot forward and the right one behind it, turned out; everything in the root's space, before
-- the lean and the trick (which turn the Root joint and the mount together).
local function poseR15(v: View, J: Joints, q: CFrame, out: Writes, feetUp: number): boolean
	local rootJ, waist = J.Root, J.Waist
	local lh, lk, la = J.LeftHip, J.LeftKnee, J.LeftAnkle
	local rh, rk, ra = J.RightHip, J.RightKnee, J.RightAnkle
	local ls, le, lw = J.LeftShoulder, J.LeftElbow, J.LeftWrist
	local rs, re, rw = J.RightShoulder, J.RightElbow, J.RightWrist
	if not (rootJ and waist and lh and lk and la and rh and rk and ra) then
		return false
	end
	local r0, r1 = frames(rootJ)
	local w0, w1 = frames(waist)
	local lh0, lh1 = frames(lh)
	local rh0, rh1 = frames(rh)
	local lk0, lk1 = frames(lk)
	local rk0, rk1 = frames(rk)
	local la0, la1 = frames(la)
	local ra0, ra1 = frames(ra)
	if
		not (
			r0
			and r1
			and w0
			and w1
			and la1
			and ra1
			and lh0
			and lh1
			and rh0
			and rh1
			and lk0
			and lk1
			and rk0
			and rk1
			and la0
			and ra0
		)
	then
		return false
	end
	local footF, footB, whipM = v.footF, v.footB, v.whipM
	if not (footF and footB and whipM) then
		return false
	end
	local char = v.char
	local lFoot = char:FindFirstChild("LeftFoot") :: BasePart?
	local rFoot = char:FindFirstChild("RightFoot") :: BasePart?
	local lHalf = if lFoot then lFoot.Size.Y / 2 else 0.15
	local rHalf = if rFoot then rFoot.Size.Y / 2 else 0.15
	local mountC0 = v.mount.C0
	local deckGround = mountC0 * whipM.C0
	local deck = CFrame.new(0, TUCK * v.tuck, 0) * deckGround
	-- The hips: as high as both legs allow at LEG_REACH, standing on the deck as it sits on the
	-- ground (then bent more for a tuck, a whip, a landing).
	local hips = CFrame.Angles(-0.1 - 0.12 * v.tuck, -0.18, 0)
	local lt0 = hips * r0 * r1:Inverse()
	local function liftFor(hip0: CFrame, ankle: Vector3, legLen: number): number
		local H = (lt0 * hip0).Position
		local dh = Vector3.new(ankle.X - H.X, 0, ankle.Z - H.Z).Magnitude
		local reach = legLen * LEG_REACH
		return ankle.Y + math.sqrt(math.max(reach * reach - dh * dh, 0.01)) - H.Y
	end
	local legL = (lh1.Position - lk0.Position).Magnitude + (lk1.Position - la0.Position).Magnitude
	local legR = (rh1.Position - rk0.Position).Magnitude + (rk1.Position - ra0.Position).Magnitude
	local groundL = deckGround * footF.CFrame * CFrame.new(0, lHalf, 0)
	local groundR = deckGround * footB.CFrame * CFrame.new(0, rHalf, 0)
	local lift = math.min(liftFor(lh0, (groundL * la1).Position, legL), liftFor(rh0, (groundR * ra1).Position, legR))
	lift = math.clamp(lift - 0.35 * v.landPulse, -0.9, 0.6)
	local lt = CFrame.new(0, lift, 0) * lt0
	out[rootJ] = r0:Inverse() * q * lt * r1
	-- (GUN: with a gun out the waist turns toward where it points, gunTwist.)
	local waistT = CFrame.Angles(-0.1, 0.16 + (if v.armed then v.gunTwist else 0), 0)
	out[waist] = waistT
	local ut = lt * w0 * waistT * w1:Inverse()
	v.chest = q * ut
	-- The legs: feet on the deck (lifted off it for a whip), knees forward.
	local up = CFrame.new(0, feetUp, 0)
	local targetL = up * deck * footF.CFrame * CFrame.new(0, lHalf, 0)
	local targetR = up * deck * footB.CFrame * CFrame.new(0, rHalf, 0)
	limb(out, lh, lk, la, lt, targetL, Vector3.new(-0.15, 0, -1), -1)
	limb(out, rh, rk, ra, lt, targetR, Vector3.new(0.45, 0, -0.9), -1)
	-- The arms: hands on the grips, elbows out and down. (GUN: not with a gun out. They're on
	-- that: Avatar.rideGun, from viewStep and rewrite.)
	local handL, handR, steerM = v.handL, v.handR, v.steerM
	if handL and handR and steerM and ls and le and lw and rs and re and rw and not v.armed then
		local bar = CFrame.new(0, TUCK * v.tuck, 0) * mountC0 * steerM.C0 * CFrame.Angles(0, v.steer, 0)
		limb(out, ls, le, lw, ut, (bar * handL.CFrame).Position, Vector3.new(-0.6, -0.8, 0.3), 1)
		limb(out, rs, re, rw, ut, (bar * handR.CFrame).Position, Vector3.new(0.6, -0.8, 0.3), 1)
	end
	return true
end

-- R6: the torso raised so the rigid legs stand on the deck, the arms swung to the grips, the
-- legs to the feet's marks.
local function poseR6(v: View, J: Joints, q: CFrame, out: Writes): boolean
	local rj = J.RootJoint
	if not rj then
		return false
	end
	local f0, f1 = frames(rj)
	local footF, footB, whipM, steerM = v.footF, v.footB, v.whipM, v.steerM
	if not (f0 and f1 and footF and footB and whipM and steerM) then
		return false
	end
	local mountC0 = v.mount.C0
	local lifted = CFrame.new(0, TUCK * v.tuck, 0)
	local deck = lifted * mountC0 * whipM.C0
	local fF = (deck * footF.CFrame).Position
	local fB = (deck * footB.CFrame).Position
	local dz = math.max(math.abs(fF.Z), math.abs(fB.Z))
	local lift = math.clamp((-v.stand + 0.33) + math.sqrt(math.max(4 - dz * dz, 0.01)) + 1, -0.2, 0.6)
	lift -= 0.25 * v.landPulse
	local torso = CFrame.new(0, lift, 0) * CFrame.Angles(-0.08, 0, 0) * f0 * f1:Inverse()
	out[rj] = f0:Inverse() * q * torso * f1
	local bar = lifted * mountC0 * steerM.C0 * CFrame.Angles(0, v.steer, 0)
	local ls, rs, lh, rh = J["Left Shoulder"], J["Right Shoulder"], J["Left Hip"], J["Right Hip"]
	if ls and v.handL then
		point(out, ls, torso, (bar * v.handL.CFrame).Position)
	end
	if rs and v.handR and not v.armed then -- (GUN: the right arm's the gun's, client/Avatar's own pose)
		point(out, rs, torso, (bar * v.handR.CFrame).Position)
	end
	if lh then
		point(out, lh, torso, fF)
	end
	if rh then
		point(out, rh, torso, fB)
	end
	return true
end

-- GUN: the gun `p` has out, if it's one (yours: as the hotbar has it, a moment ahead of the server).
local function gunHeld(p: Player): string?
	if not GUN.on then
		return nil
	end
	local item: any
	if p == player and deps.Hotbar and deps.Hotbar.equipped then
		item = deps.Hotbar.equipped()
	else
		item = p:GetAttribute("Equipped")
	end
	return if typeof(item) == "string" and Config.Guns[item] ~= nil then item else nil
end

-- GUN: where a rider's gun points this frame, before the pose (the waist takes its share).
-- Yours from the view: the camera as it was before a trick turned it (me.camSaved); everyone
-- else's along their heading. `q`: the body's turn (the lean, a trick).
local function aimGun(v: View, mine: boolean, q: CFrame, dt: number)
	v.armed = gunHeld(v.p) ~= nil
	if not v.armed then
		v.gunYaw, v.gunTwist, v.chest = 0, 0, nil
		return
	end
	local cam = workspace.CurrentCamera
	if not mine or not cam then
		v.gunYaw, v.gunTwist, v.gunPitch, v.gunFirst, v.gunTurn = 0, 0, nil, false, q
		return
	end
	local clean = me.camSaved or cam.CFrame
	local look = v.root.CFrame:VectorToObjectSpace(clean.LookVector)
	local yaw = math.atan2(-look.X, -look.Z)
	local first = me.camSaved ~= nil
		or (deps.Avatar ~= nil and deps.Avatar.isFirstPerson ~= nil and deps.Avatar.isFirstPerson() == true)
	v.gunPitch = math.asin(math.clamp(look.Y, -1, 1))
	v.gunFirst = first
	if first then
		-- (Your own eyes: the gun's dead ahead of them, the chest square to it. The view's turned
		-- by a trick only while one's going: cameraTrick.)
		v.gunYaw = yaw
		v.gunTwist = yaw
		v.gunTurn = if me.camSaved then q else CFrame.identity
	else
		local want = math.clamp(yaw, -GUN.yaw, GUN.yaw)
		v.gunYaw += (want - v.gunYaw) * math.min(1, dt * GUN.ease)
		v.gunTwist = v.gunYaw * GUN.twist
		v.gunTurn = q
	end
end

-- GUN: the arms onto it (after the scooter's own joints are written: Stepped, and Heartbeat again).
local function holdGun(v: View)
	local chest = v.chest
	local A = deps.Avatar
	if v.armed and chest and A and A.rideGun then
		A.rideGun(v.p, chest, v.gunTurn, v.gunYaw, v.gunPitch, v.gunFirst)
	end
end

-- Ground under a rider (every RAY_EVERY): in the air or not, and what the wheels are on.
local function groundCheck(v: View, t: number)
	if t < v.rayAt then
		return
	end
	v.rayAt = t + RAY_EVERY
	rayParams.FilterDescendantsInstances = { v.char }
	local hit = workspace:Raycast(v.root.Position, Vector3.new(0, -(v.stand + 0.9), 0), rayParams)
	local air = hit == nil
	if hit then
		v.sound = (surfaceOf(hit.Material).sound :: string) or "Road"
	end
	if v.air and not air then
		v.landPulse = 1
		if v.fallMax > 30 then
			deps.Audio.playAt("CareerClank", v.base, {
				Volume = math.clamp(v.fallMax / 140, 0.12, 0.45),
				PlaybackSpeed = 1.35,
				RollOffMaxDistance = 60,
			})
		end
		v.fallMax = 0
	end
	v.air = air
end

local function updateSounds(v: View, k: number, dist: number)
	local far = dist > EARSHOT
	local whine, road, gravel = v.whine, v.road, v.gravel
	if whine then
		whine.Volume = if far then 0 else 0.05 + 0.2 * k
		whine.PlaybackSpeed = 1.6 + 1.2 * k
	end
	local rolling = if v.air or far then 0 else math.clamp(k * 1.6, 0, 1)
	local soft = SOFT[v.sound] == true
	if road then
		road.Volume = if soft then 0 else 0.22 * rolling
		road.PlaybackSpeed = 1.15 + 0.45 * k
	end
	if gravel then
		gravel.Volume = if soft then 0.3 * rolling else 0
		gravel.PlaybackSpeed = 1.1 + 0.35 * k
	end
	local running = v.running
	if running and running.Parent and running.Volume ~= 0 then
		v.runningVol = running.Volume
		running.Volume = 0
	end
end

-- A trick someone else started (their attr): play it from when it reached us.
local function readTrick(v: View, t: number)
	local raw = v.p:GetAttribute(TRICK)
	if raw == v.trickSeen then
		return
	end
	v.trickSeen = raw
	if typeof(raw) ~= "string" then
		return
	end
	local kind, dir = string.match(raw, "^(%a+):(%-?%d+):")
	local time = kind and TRICK_TIME[kind]
	if not time then
		return
	end
	local tr: Trick = { kind = kind :: string, dir = if tonumber(dir) == -1 then -1 else 1, t0 = t, time = time }
	local was = v.trick
	if CHAIN.on and was and chainU(was, t) < 1 then
		-- (Its last one's still going round here: this one's taken over from it, as on the
		-- rider's own screen.)
		trim(was, t)
		tr.prev = was
	end
	v.trick = tr
	deps.Audio.playAt("Swing", v.base, { Volume = 0.2, PlaybackSpeed = 0.85, RollOffMaxDistance = 40 })
end

local function viewStep(v: View, dt: number, t: number, camPos: Vector3)
	local root = v.root
	local mine = v.p == player and me.active and not me.asOthers
	local pos = root.Position
	local look = root.CFrame.LookVector
	local yaw = yawOf(look)
	-- Speed and turn: yours from the controller, anyone else's measured.
	if mine then
		v.speed = me.speed
		v.yawRate = me.yawRate
		v.air = me.airborne
		if me.hum then
			v.sound = (surfaceOf(me.hum.FloorMaterial).sound :: string) or "Road"
		end
	else
		local moved = if v.lastPos and dt > 0 then (pos - v.lastPos) / dt else Vector3.zero
		local fwd = Vector3.new(moved.X, 0, moved.Z):Dot(look)
		v.speed += (fwd - v.speed) * math.min(1, dt * 8)
		local rate = if v.yaw and dt > 0 then wrap(yaw - v.yaw) / dt else 0
		v.yawRate += (rate - v.yawRate) * math.min(1, dt * 8)
		if v.air then
			v.fallMax = math.max(v.fallMax, -moved.Y)
		end
		groundCheck(v, t)
		readTrick(v, t)
	end
	if mine then
		v.trick = me.trick -- (yours: the ground and the landings from the humanoid, below)
	end
	v.lastPos = pos
	v.yaw = yaw
	local dist = (pos - camPos).Magnitude
	local k = math.clamp(math.abs(v.speed) / TOP, 0, 1)
	updateSounds(v, k, dist)
	v.landPulse = math.max(0, v.landPulse - dt / 0.3)
	v.tuck += ((if v.air then 1 else 0) - v.tuck) * math.min(1, dt * 9)
	-- The wheels, the bar, the lean.
	v.spin = (v.spin + v.speed * dt / WHEEL_R) % (2 * math.pi)
	local tr = v.trick
	if tr and chainU(tr, t) >= 1 then
		v.trick = nil
		tr = nil
		-- (CHAIN: left to drive, a frame on, which notes when it came round and which it was;
		-- cleared here in the instant between the two, neither was.)
		if mine and not CHAIN.on then
			me.trick = nil
		end
	end
	local wantSteer = 0
	if not v.air and not (tr and tr.kind == "Spin") then
		local sp = math.abs(v.speed)
		wantSteer = if sp > 1 then math.atan(WHEELBASE * v.yawRate / sp) else math.clamp(v.yawRate * 0.15, -0.4, 0.4)
	end
	v.steer += (math.clamp(wantSteer, -STEER_MAX, STEER_MAX) - v.steer) * math.min(1, dt * 10)
	local wantLean = if v.air then 0 else math.atan(v.speed * v.yawRate / workspace.Gravity) * 0.7
	v.lean += (math.clamp(wantLean, -LEAN_MAX, LEAN_MAX) - v.lean) * math.min(1, dt * 6)
	if dist > EARSHOT then
		table.clear(v.writes)
		unpose(v.touched)
		v.armed = false
		return
	end
	local writes = v.writes
	table.clear(writes)
	local q = bodyTurn(v, t)
	local mountC0 = v.mount.C0
	writes[v.mount] = mountC0:Inverse() * q * CFrame.new(0, TUCK * v.tuck, 0) * mountC0
	if v.steerM then
		writes[v.steerM] = CFrame.Angles(0, v.steer, 0)
	end
	local feetUp = 0
	if v.whipM then
		local whip = 0
		if tr and tr.kind == "Whip" then
			local u = trickU(tr, t)
			whip = tr.dir * 2 * math.pi * ease(u)
			feetUp = math.sin(math.pi * math.clamp(u, 0, 1)) * WHIP_LIFT
		end
		writes[v.whipM] = CFrame.Angles(0, whip, 0)
	end
	if v.frontSpin then
		writes[v.frontSpin] = CFrame.Angles(-v.spin, 0, 0)
	end
	if v.rearSpin then
		writes[v.rearSpin] = CFrame.Angles(-v.spin, 0, 0)
	end
	local J = jointsOf(v.char)
	aimGun(v, mine, q, dt)
	if v.hum.RigType == Enum.HumanoidRigType.R6 then
		poseR6(v, J, q, writes)
	else
		poseR15(v, J, q, writes, feetUp)
	end
	write(writes, v.touched)
	holdGun(v)
end

-- With it folded in hand (not riding): the arm hangs straight with the weight, a little out.
local function carryStep(p: Player, char: Model)
	local c = carriers[p]
	if not c or c.char ~= char then
		if c then
			unpose(c.touched)
		end
		c = { char = char, writes = {}, touched = {} }
		carriers[p] = c
	end
	local carrier = c :: { char: Model, writes: Writes, touched: { [any]: boolean } }
	table.clear(carrier.writes)
	local J = jointsOf(char)
	local shoulder, elbow = J.RightShoulder, J.RightElbow
	if shoulder and elbow then
		carrier.writes[shoulder] = CFrame.Angles(0.05, 0, 0.12)
		carrier.writes[elbow] = CFrame.Angles(0.12, 0, 0)
		local wrist = J.RightWrist
		if wrist then
			carrier.writes[wrist] = CFrame.identity
		end
	elseif J["Right Shoulder"] then
		carrier.writes[J["Right Shoulder"]] = CFrame.identity
	end
	write(carrier.writes, carrier.touched)
end

local function dropCarrier(p: Player)
	local c = carriers[p]
	if c then
		unpose(c.touched)
		carriers[p] = nil
	end
end

-- Your ride ---------------------------------------------------------------------------------------

local hud: { [string]: any } = {}
local bound = false

local function canRide(h: Humanoid, root: BasePart): boolean
	if h.Health <= 0 or h.SeatPart or h.Sit or root.Anchored then
		return false
	end
	if player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	for _, a in BLOCKERS do
		if player:GetAttribute(a) then
			return false
		end
	end
	local st = h:GetState()
	return st ~= Enum.HumanoidStateType.Physics
		and st ~= Enum.HumanoidStateType.Dead
		and st ~= Enum.HumanoidStateType.Seated
		and st ~= Enum.HumanoidStateType.PlatformStanding
end

local SHIFT_HINT = if BOOST then "Shift faster, in a turn a drift" else "Shift drift"
local function hintText(): string
	local pad = UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled
	local touch = Theme.isTouch()
	-- (GUN: with a gun out the click's the gun's, and its square pressed again is the bars. The
	-- rest is as it was and isn't said again: the panel has three lines.)
	if me.active and gunHeld(player) ~= nil then
		return (if pad then "RT shoots" elseif touch then "Use shoots" else "Click shoots")
			.. " · the gun's square again: hands back on the bars · jumps, tricks and the light as ever"
	end
	if TRICKS_SIMPLE then
		local trick = if CHAIN.on
			then "again in the air: spin or backflip, again mid-trick: the other"
			else "again in the air: spin, off a height a backflip first"
		if pad then
			return "A jump, " .. trick .. " · d-pad right light · RT fold it"
		elseif touch then
			return "Jump, " .. trick .. " · Use folds it"
		end
		return "Space jump, " .. trick .. " · " .. SHIFT_HINT .. " · F light · click to fold it"
	end
	if pad then
		return "A jump, again in the air: spin, at a wall: kick off it · Y spin, X whip, B flip · d-pad right light · RT fold it"
	elseif touch then
		return "Jump, then a trick button in the air · Use folds it"
	end
	return "Space jump, again in the air: spin, at a wall: kick off it · Q spin, Z whip, R flip · "
		.. SHIFT_HINT
		.. " · F light · click to fold it"
end

local function buildHud()
	local gui = Theme.screen("CareerScooterHUD", 6)
	local touch = Theme.isTouch()
	local panel = Theme.panel({
		Name = "Speedo",
		AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(1, 1),
		Position = if touch then UDim2.new(1, -16, 0, 70) else UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(if touch then 236 else 300, 88),
		Visible = false,
		Parent = gui,
	})
	hud.panel = panel
	hud.speed = Theme.label({
		Name = "Speed",
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.fromOffset(110, 48),
		Font = Theme.Bold,
		TextSize = 44,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "0",
		Parent = panel,
	})
	Theme.label({
		Name = "Unit",
		Position = UDim2.fromOffset(130, 24),
		Size = UDim2.fromOffset(60, 24),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Colors.Muted,
		Text = Vehicles.SpeedUnit,
		Parent = panel,
	})
	hud.light = Theme.label({
		Name = "Light",
		Position = UDim2.fromOffset(170, 24),
		Size = UDim2.new(1, -184, 0, 24),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.Colors.Muted,
		Text = "",
		Parent = panel,
	})
	hud.hint = Theme.label({
		Name = "Hint",
		Position = UDim2.fromOffset(14, 58),
		Size = UDim2.new(1, -28, 0, 24),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Colors.Muted,
		Text = "",
		Parent = panel,
	})
end

local function updateHud()
	local panel = hud.panel
	if not panel then
		return
	end
	panel.Visible = me.active
	if not me.active then
		return
	end
	hud.speed.Text = tostring(math.floor(math.abs(me.speed) * Vehicles.SpeedScale + 0.5))
	hud.light.Text = if player:GetAttribute(LIGHT_OFF) == true
		then "Light off"
		elseif player:GetAttribute(LIGHT_LOW) == true then "Light medium"
		else "Light high"
	local hint = hintText()
	if hud.hint.Text ~= hint then
		hud.hint.Text = hint
	end
end

-- Seconds until the wheels are down again (from the ground under you and how you're moving).
local function airLeft(root: BasePart, stand: number): number
	rayParams.FilterDescendantsInstances = { player.Character :: any }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -250, 0), rayParams)
	if not hit then
		return math.huge
	end
	local h = math.max(0, root.Position.Y - stand - hit.Position.Y)
	local vy = root.AssemblyLinearVelocity.Y
	local g = workspace.Gravity
	return (vy + math.sqrt(vy * vy + 2 * g * h)) / g
end

local function tryTrick(kind: string, way: number?): boolean
	local root, h = me.root, me.hum
	local t = os.clock()
	local going = me.trick
	if not me.active or me.sent or not root or not h then
		return false
	end
	-- (One's going round: no other. CHAIN: this one takes over from it, CHAIN.gap after it started.)
	if going and not (CHAIN.on and not going.landing and t - going.t0 >= CHAIN.gap) then
		return false
	end
	if not me.airborne or t - me.takeoffAt < 0.04 then
		return false
	end
	if kind == "Flip" and airLeft(root, standHeight(h, root)) + me.floatLeft < FLIP_AIR then
		return false -- (not enough air for it: nothing happens)
	end
	local dir = way or (if me.steer < -0.2 then -1 else 1)
	if going then
		-- (CHAIN: what's still going round carries on under it. A spin over a spin goes its way.)
		trim(going, t)
		local under: Trick? = going
		while under and kind == "Spin" and not way do
			if under.kind == "Spin" and trickU(under, t) < 1 then
				dir = under.dir
				break
			end
			under = under.prev
		end
	end
	me.trick = { kind = kind, dir = dir, t0 = t, time = TRICK_TIME[kind], prev = going }
	if kind == "Flip" then
		me.flipped = true -- (this time off the ground's one: airTrick)
	end
	-- The kick up as it starts: on the way down, the fall stops here (drive holds you up from
	-- now). Not once FLOAT's spent, and not out of a drop that's already too hard to ride out.
	-- (Nor taking over from a trick, CHAIN: that one's holding you up already.)
	local v = root.AssemblyLinearVelocity
	if TRICK_SPAM then
		-- (Every trick its own time held up, and one taking over its own kick: never down.)
		me.floatLeft = FLOAT
		if me.spamTop == math.huge then
			me.spamTop = root.Position.Y + SPAM_RISE
		end
		local pop = if not going then POP elseif root.Position.Y < me.spamTop then SPAM_POP else 0
		if me.fallMax <= LAND_HARD and v.Y < pop then
			root.AssemblyLinearVelocity = Vector3.new(v.X, pop, v.Z)
		end
	elseif not going and me.floatLeft > 0 and me.fallMax <= LAND_HARD and v.Y < POP then
		root.AssemblyLinearVelocity = Vector3.new(v.X, POP, v.Z)
	end
	send({ act = "trick", kind = kind, dir = dir })
	deps.Audio.playAt("Swing", root, { Volume = 0.22, PlaybackSpeed = 0.85, RollOffMaxDistance = 40 })
	return true
end

-- The top of whatever's solid straight under you, within `reach` of the body's middle.
local function solidUnder(root: BasePart, reach: number): number?
	rayParams.FilterDescendantsInstances = { player.Character :: any }
	rayParams.RespectCanCollide = true
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), rayParams)
	rayParams.RespectCanCollide = false
	return if hit then hit.Position.Y else nil
end

-- Which trick a press in the air is (TRICKS_SIMPLE): the backflip, once in each time off the
-- ground, while the ground under you is FLIP_DROP or more below the ground the wheels last
-- stood on (nothing under you at all counts); else the spin.
local function airTrick(root: BasePart): string
	if me.flipped then
		return "Spin"
	end
	local below = solidUnder(root, 250)
	return if not below or me.groundY - below >= FLIP_DROP then "Flip" else "Spin"
end

-- Space in the air (the pad's A, a phone's jump button): the trick. True if one started.
-- CHAIN: mid-trick (one going round, or come round within WALL_TRICK_AFTER) it's the other one
-- than that. And off the ground with no trick able to start this instant (the first moments of
-- a jump, or sooner than CHAIN.gap after the last one started), the press is kept: drive asks
-- again (`again`) each frame until one starts, you're down, or CHAIN.keep is up. True as well
-- for a press kept in the air (the key's sunk); kept in a jump's first moments, when the client
-- hasn't seen the wheels leave the ground yet, it's passed on as it always was.
local function airPress(again: boolean?): boolean
	local root, hum = me.root, me.hum
	local kind = "Spin"
	local going = me.trick
	local was = if going then going.kind elseif os.clock() - me.trickEnd <= WALL_TRICK_AFTER then me.lastKind else nil
	if CHAIN.on and me.active and me.airborne and was then
		kind = if was == "Flip" then "Spin" else "Flip"
	elseif TRICKS_SIMPLE and me.active and root and me.airborne and not going then
		kind = airTrick(root)
	end
	-- (Off a height but without the air left for a flip: the spin.)
	if tryTrick(kind) or (kind == "Flip" and tryTrick("Spin")) then
		me.want = nil
		return true
	end
	if CHAIN.on and not again and me.active and hum then
		local st = hum:GetState()
		if me.airborne or st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping then
			me.want = os.clock()
			return me.airborne
		end
	end
	return false
end

-- (Defined with the look-ahead, below: the solid upright face a kick would go off.)
local wallFace: (root: BasePart, heading: Vector3, reach: number) -> (Vector3?, number)

local function sink(): Enum.ContextActionResult
	return Enum.ContextActionResult.Sink
end

local TRICK_KEYS = {
	ScooterSpin = { "Spin", "Spin", { Enum.KeyCode.Q, Enum.KeyCode.ButtonY }, UDim2.new(1, -110, 1, -310) },
	ScooterWhip = { "Whip", "Whip", { Enum.KeyCode.Z, Enum.KeyCode.ButtonX }, UDim2.new(1, -190, 1, -310) },
	ScooterFlip = { "Flip", "Flip", { Enum.KeyCode.R, Enum.KeyCode.ButtonB }, UDim2.new(1, -270, 1, -310) },
}
local HOLD_KEYS = {
	Enum.KeyCode.C,
	Enum.KeyCode.LeftControl,
	Enum.KeyCode.B,
	Enum.KeyCode.LeftShift,
	Enum.KeyCode.RightShift,
	Enum.KeyCode.ButtonL3,
}

local function bindControls()
	if bound then
		return
	end
	bound = true
	-- (TRICKS_SIMPLE: no trick keys at all. Q, Z, R and the pad's Y go on to whatever else has them.)
	for action, spec in if TRICKS_SIMPLE then {} else TRICK_KEYS do
		ContextActionService:BindActionAtPriority(action, function(_, state, input)
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			if tryTrick(spec[1]) then
				return sink()
			end
			-- (On the ground the keys are free; the pad's X / B would wind the light and crouch.)
			local key = input.KeyCode
			if key == Enum.KeyCode.ButtonX or key == Enum.KeyCode.ButtonB then
				return sink()
			end
			return Enum.ContextActionResult.Pass
		end, true, PRIORITY, table.unpack(spec[3]))
		ContextActionService:SetTitle(action, spec[2])
		ContextActionService:SetPosition(action, spec[4])
	end
	-- The jump's own key again, in the air: the spin (2026-12-13, the owner's call: "press space
	-- in mid air, then you do a trick, like how we do now with q"). On the ground, or with a trick
	-- already going, the key's passed on: it's the jump's.
	-- With WALL_ON_PRESS, at something solid and tall, on the ground or off it: the kick off it
	-- instead (drive's wallKick). The press is kept WALL_EARLY, so a moment early still counts;
	-- with the wall already in reach the key's sunk here (the kick is its own jump). Without it
	-- the spin this starts is what bounces you off a wall (WALL_ON_TRICK).
	-- With TRICKS_SIMPLE this is the only trick key, and off a height its first press is the
	-- backflip (airPress, airTrick).
	ContextActionService:BindActionAtPriority("ScooterAirTrick", function(_, state)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local root = me.root
		if WALL_ON_PRESS and me.active and root then
			me.wallWant = os.clock()
			if me.speed >= WALL_MIN and wallFace(root, headingOf(me.yaw), WALL_REACH + me.speed * 0.05) then
				return sink()
			end
		end
		if airPress() then
			return sink()
		end
		return Enum.ContextActionResult.Pass
	end, false, PRIORITY, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	ContextActionService:BindActionAtPriority("ScooterLight", function(_, state)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		send({ act = "light" })
		return sink()
	end, true, PRIORITY, Enum.KeyCode.L, Enum.KeyCode.F, Enum.KeyCode.DPadRight)
	ContextActionService:SetTitle("ScooterLight", "Light")
	ContextActionService:SetPosition("ScooterLight", UDim2.new(1, -350, 1, -310))
	-- No crouching, running or winding on it (they'd fight the ride, or put it away). (The pad's
	-- X / B wind and crouch: the trick keys sank them; with TRICKS_SIMPLE they're sunk here.)
	local holds = table.clone(HOLD_KEYS)
	if TRICKS_SIMPLE then
		table.insert(holds, Enum.KeyCode.ButtonX)
		table.insert(holds, Enum.KeyCode.ButtonB)
	end
	ContextActionService:BindActionAtPriority("ScooterHold", function()
		return sink()
	end, false, PRIORITY, table.unpack(holds))
end

local function unbindControls()
	if not bound then
		return
	end
	bound = false
	for action in if TRICKS_SIMPLE then {} else TRICK_KEYS do
		ContextActionService:UnbindAction(action)
	end
	ContextActionService:UnbindAction("ScooterAirTrick")
	ContextActionService:UnbindAction("ScooterLight")
	ContextActionService:UnbindAction("ScooterHold")
end

local function restoreCamera()
	local cam = workspace.CurrentCamera
	if me.camSaved and cam then
		cam.CFrame = me.camSaved
	end
	me.camSaved = nil
end

local function startRide(c: Model, h: Humanoid, root: BasePart)
	me.active = true
	me.char, me.hum, me.root = c, h, root
	me.yaw = yawOf(root.CFrame.LookVector)
	local v = root.AssemblyLinearVelocity
	me.speed = math.clamp(Vector3.new(v.X, 0, v.Z):Dot(headingOf(me.yaw)), 0, TOP)
	me.steer, me.yawRate, me.camTurn, me.slow = 0, 0, 0, 0
	me.wallWant, me.wallAt, me.wallTrick, me.camOwed, me.trickEnd = -99, -99, nil, 0, -99
	me.slip, me.grinding = 0, false
	me.softAt = nil
	me.since = os.clock()
	me.airborne = h.FloorMaterial == Enum.Material.Air
	me.takeoffAt, me.landedAt, me.fallMax = os.clock(), os.clock(), 0
	me.floatLeft = FLOAT
	me.spamTop = math.huge
	me.groundY = solidUnder(root, 250) or (root.Position.Y - standHeight(h, root))
	me.flipped = false
	me.trick = nil
	me.lastKind, me.want = nil, nil
	h.AutoRotate = false
	h:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	if deps.Controls and deps.Controls.isCrouching() then
		deps.Controls.setCrouch(false)
	end
	bindControls()
	updateHud()
end

local function stopRide()
	if not me.active then
		return
	end
	me.active = false
	me.trick = nil
	me.grinding = false
	me.testGas, me.testShift = false, false
	if me.sparks then
		me.sparks.Enabled = false
	end
	unbindControls()
	restoreCamera()
	local h = me.hum
	if h and h.Parent then
		h.AutoRotate = true
		h:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
	end
	local cam = workspace.CurrentCamera
	if cam then
		cam.FieldOfView = 70
	end
	me.char, me.hum, me.root = nil, nil, nil
	updateHud()
end

-- Thrown: tell the server (it throws you, or at least takes it off you) and let go of the ride.
local function thrown(act: string, extra: { [string]: any })
	extra.act = act
	extra.speed = me.speed
	extra.dir = headingOf(me.yaw)
	send(extra)
	me.sent = os.clock()
	stopRide()
end

-- What's in front: a person, a creature, a window, a wall (a whole step at speed counts).
local function classify(part: BasePart): (string, Model?)
	local node: Instance? = part
	while node and node ~= workspace do
		if node:IsA("Model") then
			if node:GetAttribute("Bystander") ~= nil then
				return if node:GetAttribute("BystanderDead") then "none" else "person", node
			end
			local other = Players:GetPlayerFromCharacter(node)
			if other then
				local hum = node:FindFirstChildOfClass("Humanoid")
				return if other ~= player and hum and hum.Health > 0 then "person" else "none", node
			end
			if node:GetAttribute("Minion") ~= nil then
				return if node:GetAttribute("MinionState") == "Dead" then "none" else "creature", node
			end
			local hum = node:FindFirstChildOfClass("Humanoid")
			if hum then
				return if hum.Health > 0 then "creature" else "none", node
			end
		end
		node = node.Parent
	end
	return "thing", nil
end

local function isPane(part: BasePart): boolean
	return CollectionService:HasTag(part, "CareerWindow") or CollectionService:HasTag(part, "CarSmash")
end

-- A whole window just above what the look-ahead met: a house's ground-floor glass starts some
-- 4.5 studs off the ground outside, over a wall the wheels reach first. (2026-12-13, the owner:
-- "i was trying to ride my scooter fast and break into a house window, but i couldnt, ideally you
-- could".) Felt for at three heights over the body, as far as the wall and a little past it.
local function paneAbove(root: BasePart, heading: Vector3, dist: number): BasePart?
	probeParams.FilterDescendantsInstances = { player.Character :: any }
	for _, up in { 1.5, 2.6, 3.7 } do
		local hit = workspace:Raycast(root.Position + Vector3.new(0, up, 0), heading * (dist + 1.4), probeParams)
		local part = hit and hit.Instance
		if part and part:IsA("BasePart") and part.CanCollide and isPane(part) then
			return part
		end
	end
	return nil
end

-- Through a window: up to the sill, the glass out of the way and still moving, here and now. The
-- server breaks the pane and throws you, but it sees you a moment late and a few studs back: left
-- to it, the lift put you back there and the throw fell short, under the sill (seen in a playtest,
-- 2026-12-13). The pane's let go of on this client only until the server's word comes; if it
-- never does (it wouldn't have it), it's solid again.
local function throughGlass(root: BasePart, pane: BasePart, heading: Vector3, speed: number)
	local need = pane.Position.Y - pane.Size.Y / 2 + GLASS_SILL - root.Position.Y
	if need > 0 and need <= GLASS_LIFT then
		root.CFrame += Vector3.new(0, need, 0)
	end
	root.AssemblyLinearVelocity = heading * math.max(GLASS, speed * GLASS_CARRY) + Vector3.new(0, 6, 0)
	if pane.CanCollide then
		pane.CanCollide = false
		task.delay(1.5, function()
			if pane.Parent and not pane:GetAttribute("Broken") then
				pane.CanCollide = true
			end
		end)
	end
end

local function probe(root: BasePart, heading: Vector3, dt: number): boolean
	local speed = me.speed
	if speed < HIT then
		return false
	end
	local ignore: { Instance } = { player.Character :: any }
	local at = root.Position + heading * 0.2 + Vector3.new(0, 0.2, 0)
	local box = CFrame.lookAt(at, at + heading)
	local reach = heading * (speed * dt * 2 + 1.4)
	for _ = 1, 4 do
		probeParams.FilterDescendantsInstances = ignore
		local res = workspace:Blockcast(box, Vector3.new(1.6, 2.6, 0.4), reach, probeParams)
		if not res then
			return false
		end
		local part = res.Instance :: BasePart
		local kind, who = classify(part)
		local headOn = -res.Normal:Dot(heading)
		if kind == "person" then
			thrown("hit", { who = who }) -- (at HIT or more: below that, never looked)
			return true
		elseif kind == "creature" then
			if speed >= CREATURE then
				thrown("crash", { part = part, what = "creature" })
				return true
			end
			return false
		elseif kind == "none" or not part.CanCollide then
			table.insert(ignore, if who then who else part)
		elseif isPane(part) then
			if speed >= GLASS and headOn > 0.4 then
				thrown("crash", { part = part })
				throughGlass(root, part, heading, speed)
				return true
			end
			return false
		else
			-- (The wall under a window, at the glass's pace: it's the window you hit. Up to the
			-- sill and in through it: throughGlass.)
			if speed >= GLASS and headOn > 0.4 and res.Normal.Y < 0.45 then
				local pane = paneAbove(root, heading, res.Distance)
				if pane then
					thrown("crash", { part = pane })
					throughGlass(root, pane, heading, speed)
					return true
				end
			end
			if res.Normal.Y < 0.45 and headOn > 0.55 and speed * headOn >= CRASH then
				thrown("crash", { part = part })
				return true
			end
			return false
		end
	end
	return false
end

-- The solid upright face a kick would go off (WALL_BOX: chest high and up): ahead along the
-- heading within `reach`, else close alongside. Its flat normal, and how straight at it you are
-- (1: head on; 0: along it, or it's beside you). Not a person, a creature or a window: those are
-- probe's.
function wallFace(root: BasePart, heading: Vector3, reach: number): (Vector3?, number)
	local ignore: { Instance } = { player.Character :: any }
	local at = root.Position + Vector3.new(0, WALL_UP, 0)
	local function cast(dir: Vector3, dist: number): Vector3?
		local box = CFrame.lookAt(at, at + dir)
		for _ = 1, 4 do
			probeParams.FilterDescendantsInstances = ignore
			local res = workspace:Blockcast(box, WALL_BOX, dir * dist, probeParams)
			if not res then
				return nil
			end
			local part = res.Instance :: BasePart
			local kind, who = classify(part)
			if kind == "none" or not part.CanCollide then
				table.insert(ignore, if who then who else part)
			elseif kind ~= "thing" or isPane(part) or math.abs(res.Normal.Y) > 0.35 then
				return nil
			else
				-- (Big enough to be a wall: its most upright side WALL_TALL, the longer of the
				-- other two WALL_WIDE. The ground's own rock faces always are.)
				if not part:IsA("Terrain") then
					local cf, size = part.CFrame, part.Size
					local tall, wide = size.Y, math.max(size.X, size.Z)
					if
						math.abs(cf.RightVector.Y) > math.abs(cf.UpVector.Y)
						and math.abs(cf.RightVector.Y) >= math.abs(cf.LookVector.Y)
					then
						tall, wide = size.X, math.max(size.Y, size.Z)
					elseif math.abs(cf.LookVector.Y) > math.abs(cf.UpVector.Y) then
						tall, wide = size.Z, math.max(size.X, size.Y)
					end
					if tall < WALL_TALL or wide < WALL_WIDE then
						return nil
					end
				end
				return flat(res.Normal)
			end
		end
		return nil
	end
	local n = cast(heading, reach)
	if n then
		return n, math.max(0, -n:Dot(heading))
	end
	local right = Vector3.new(-heading.Z, 0, heading.X)
	for _, side in { right, -right } do
		n = cast(side, WALL_SIDE)
		if n then
			return n, math.max(0, -n:Dot(heading))
		end
	end
	return nil, 0
end

-- Mid-trick in the air (WALL_ON_TRICK), or Space pressed within WALL_EARLY (WALL_ON_PRESS), and
-- there's a wall in reach: the kick off it. The heading
-- is thrown back off the wall and out from it, most of the pace kept, up WALL_POP with a spin the
-- way it turned; straighter at it than WALL_HEAD_ON it's the flip back off it instead, slower and
-- higher. The air time starts again (the float, the fall), so the next wall is another. Tried
-- before probe: a kick in time is no crash. Returns the new heading.
local function wallKick(hum: Humanoid, root: BasePart, heading: Vector3, dt: number): Vector3?
	local t = os.clock()
	local speed = me.speed
	if speed < WALL_MIN or t - me.wallAt < WALL_GAP then
		return nil
	end
	local tr = me.trick
	local tricking = WALL_ON_TRICK
		and me.airborne
		and ((tr ~= nil and not tr.landing) or t - me.trickEnd <= WALL_TRICK_AFTER)
	local pressed = WALL_ON_PRESS and t - me.wallWant <= WALL_EARLY
	if not tricking and not pressed then
		return nil
	end
	local n, headOn = wallFace(root, heading, speed * dt * 2 + WALL_REACH)
	if not n then
		return nil
	end
	local flip = headOn > WALL_HEAD_ON
	local into = -heading:Dot(n)
	local off = if into > 0 then heading + n * (2 * into) else heading
	local out = flat(off + n * WALL_OUT) or n
	local turned = wrap(yawOf(out) - me.yaw)
	me.wallWant, me.wallAt = -99, t
	me.yaw = wrap(me.yaw + turned)
	me.camOwed += turned
	me.steer, me.slow = 0, 0
	me.speed = if flip then math.max(WALL_MIN, speed * WALL_KEEP_FLIP) else speed * WALL_KEEP
	me.floatLeft, me.fallMax = FLOAT, 0
	me.spamTop = math.huge
	if hum.FloorMaterial ~= Enum.Material.Air then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
	local v = root.AssemblyLinearVelocity
	local up = if flip then WALL_POP_FLIP else WALL_POP
	root.AssemblyLinearVelocity = out * me.speed + Vector3.new(0, math.max(v.Y, up), 0)
	me.wallTrick = { kind = if flip then "Flip" else "Spin", dir = if turned >= 0 then 1 else -1, at = t }
	deps.Audio.playAt("CareerClank", root, { Volume = 0.3, PlaybackSpeed = 1.6, RollOffMaxDistance = 60 })
	return out
end

-- A rail: `part` is one if it's narrow, long and near enough level. Where its top's line passes
-- nearest `pos`, and its direction on the flat, turned to agree with `heading`. Nothing if it's
-- too wide or short, too steep, across the heading, or `pos` is past its end.
local function railLine(part: BasePart, pos: Vector3, heading: Vector3): (Vector3?, Vector3?, number)
	local cf, size = part.CFrame, part.Size
	local up, upSize = cf.UpVector, size.Y
	local along, alongSize = cf.LookVector, size.Z
	local across, acrossSize = cf.RightVector, size.X
	-- (The most upright axis is its height; of the other two the longer runs along it.)
	if math.abs(along.Y) > math.abs(up.Y) then
		up, upSize, along, alongSize = along, alongSize, up, upSize
	end
	if math.abs(across.Y) > math.abs(up.Y) then
		up, upSize, across, acrossSize = across, acrossSize, up, upSize
	end
	if acrossSize > alongSize then
		along, alongSize, across, acrossSize = across, acrossSize, along, alongSize
	end
	if math.abs(up.Y) < 0.75 or acrossSize > GRIND_WIDE or alongSize < GRIND_LONG then
		return nil, nil, 0
	end
	local dir = flat(along)
	if not dir then
		return nil, nil, 0
	end
	local agree = dir:Dot(heading)
	if math.abs(agree) < GRIND_ALONG then
		return nil, nil, 0
	end
	local top = cf.Position + up * (upSize / 2 * (if up.Y >= 0 then 1 else -1))
	local t = (pos - top):Dot(along)
	if math.abs(t) > alongSize / 2 then
		return nil, nil, 0
	end
	return top + along * t, if agree < 0 then -dir else dir, acrossSize
end

-- The rail under the wheels, or within GRIND_CATCH to either side on the way down: the point on
-- its top's line beside you, and its direction your way. It has to be the thing you're on or
-- coming down onto (not one beside you on the ground) and to stand proud of the ground on both
-- sides (a fence, a railing, a wall's top: not a kerb or a plank on the floor).
local function railUnder(root: BasePart, stand: number, heading: Vector3): (Vector3?, Vector3?)
	local ignore: { Instance } = { player.Character :: any }
	local feet = root.Position.Y - stand
	local from = CFrame.new(root.Position)
	local box = Vector3.new(GRIND_CATCH * 2, 0.2, GRIND_CATCH * 2)
	local down = Vector3.new(0, -(stand + GRIND_DROP), 0)
	for _ = 1, 5 do
		probeParams.FilterDescendantsInstances = ignore
		local res = workspace:Blockcast(from, box, down, probeParams)
		if not res then
			return nil, nil
		end
		local part = res.Instance :: BasePart
		if part.CanCollide and classify(part) == "thing" then
			local at, dir, wide = railLine(part, root.Position, heading)
			if at and dir then
				if at.Y > feet + 0.75 then
					return nil, nil -- (beside you, not under you)
				end
				local side = Vector3.new(-dir.Z, 0, dir.X) * (wide / 2 + 1)
				rayParams.FilterDescendantsInstances = ignore
				rayParams.RespectCanCollide = true
				for _, off in { side, -side } do
					if
						workspace:Raycast(
							at + off + Vector3.new(0, 0.3, 0),
							Vector3.new(0, -(GRIND_UP + 0.3), 0),
							rayParams
						)
					then
						rayParams.RespectCanCollide = false
						return nil, nil -- (the ground's right there: not a rail)
					end
				end
				rayParams.RespectCanCollide = false
				return at, dir
			end
			-- (Something wide and level: the floor. Nothing under it is yours.)
			local s = part.Size
			if res.Normal.Y > 0.7 and (part:IsA("Terrain") or math.min(s.X, s.Z) > GRIND_WIDE) then
				return nil, nil
			end
		end
		table.insert(ignore, part)
	end
	return nil, nil
end

-- Sparks under the deck while it grinds (this client's own: nobody else's screen has them).
local function sparks(root: BasePart, stand: number, on: boolean)
	local e = me.sparks
	if on and (not e or not e.Parent) then
		local at = Instance.new("Attachment")
		at.Name = "GrindSparks"
		at.Position = Vector3.new(0, -stand + 0.1, 0.4)
		at.Parent = root
		local made = Instance.new("ParticleEmitter")
		made.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		made.Color = ColorSequence.new(Color3.fromRGB(255, 214, 140), Color3.fromRGB(255, 120, 40))
		made.LightEmission = 1
		made.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) })
		made.Lifetime = NumberRange.new(0.15, 0.35)
		made.Speed = NumberRange.new(6, 14)
		made.SpreadAngle = Vector2.new(35, 35)
		made.EmissionDirection = Enum.NormalId.Back
		made.Acceleration = Vector3.new(0, -50, 0)
		made.Rate = 70
		made.Enabled = false
		made.Parent = at
		me.sparks = made
		e = made
	end
	if e then
		e.Enabled = on
	end
end

-- Shift (the stick's click on a pad) held: the drift's asked for. (The keys are sunk while you
-- ride, ScooterHold: read here.)
local function driftHeld(): boolean
	return me.testShift
		or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
		or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
		or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL3)
end

-- Stepped: before physics. Your ride's controls.
local function drive(dt: number)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local model = c and c:FindFirstChild(RIDE)
	local want = player:GetAttribute(RIDING) == true and model ~= nil and h ~= nil and root ~= nil
	if me.sent then
		if not want or os.clock() - me.sent > CLEAR_WAIT then
			me.sent = nil
		else
			want = false
		end
	end
	if want and (me.char ~= c or me.root ~= root) then
		stopRide()
	end
	if not want or not h or not root or not canRide(h, root) then
		stopRide()
		return
	end
	local hum = h :: Humanoid
	local body = root :: BasePart
	if not me.active then
		startRide(c :: Model, hum, body)
	end
	local st = hum:GetState()
	if st == Enum.HumanoidStateType.Swimming then
		send({ act = "off" })
		me.sent = os.clock()
		stopRide()
		return
	elseif
		(st == Enum.HumanoidStateType.FallingDown or st == Enum.HumanoidStateType.Ragdoll)
		and not player:GetAttribute("Ragdoll")
	then
		thrown("bail", { fall = me.fallMax })
		return
	end
	if deps.Controls and deps.Controls.isCrouching() then
		deps.Controls.setCrouch(false)
	end
	local tr = me.trick
	if tr and chainU(tr, os.clock()) >= 1 then
		me.trick = nil -- (round: another can start)
		if me.airborne and not tr.landing then
			me.trickEnd = os.clock()
			me.lastKind = if CHAIN.on then tr.kind else nil
		end
	end
	-- (CHAIN: a press of Space that's been kept, airPress. Asked again while you're off the ground.)
	local wanted = me.want
	if wanted then
		local off = me.airborne or st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping
		if not off or os.clock() - wanted > CHAIN.keep then
			me.want = nil
		else
			airPress(true)
		end
	end
	-- Throttle, brake, bar. (Keys read 1; a stick's forward travel reads all of it from FULL_STICK:
	-- pushed up and to one side to steer, it was 0.7 of the throttle and 35 mph.)
	local mv = moveVector()
	if me.testGas then
		mv = Vector3.new(mv.X, 0, -1)
	end
	local throttle = math.clamp(-mv.Z / FULL_STICK, -1, 1)
	local steerIn = math.clamp(-mv.X, -1, 1)
	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	-- The grind: on a rail, or coming down onto one. The heading's the rail's, the bar and the
	-- look are let go, and (below) the body's drawn onto its line.
	local railAt: Vector3? = nil
	if me.speed >= GRIND_MIN and (grounded or body.AssemblyLinearVelocity.Y < 4) then
		local at, dir = railUnder(body, standHeight(hum, body), headingOf(me.yaw))
		if at and dir then
			railAt = at
			local turned = wrap(yawOf(dir) - me.yaw)
			me.yaw = wrap(me.yaw + turned)
			me.camOwed += turned
			me.steer = 0
			steerIn = 0
		end
	end
	local grinding = railAt ~= nil and grounded
	if grinding ~= me.grinding then
		me.grinding = grinding
		sparks(body, standHeight(hum, body), grinding)
		if grinding then
			deps.Audio.playAt("CareerClank", body, { Volume = 0.3, PlaybackSpeed = 1.9, RollOffMaxDistance = 60 })
		end
	end
	-- A trick going round holds you up: no sinking faster than SINK until it's round, FLOAT
	-- seconds of that in each time off the ground. Rising is left alone (a trick at take-off is no
	-- higher a jump), and so is a drop that's already too hard to ride out.
	if me.trick and not grounded and me.floatLeft > 0 and me.fallMax <= LAND_HARD then
		local v = body.AssemblyLinearVelocity
		local least = -SINK + workspace.Gravity * dt -- (gravity takes that much back in the step to come)
		if v.Y < least then
			body.AssemblyLinearVelocity = Vector3.new(v.X, least, v.Z)
			me.floatLeft -= dt
		end
	end
	local speed = me.speed
	-- (BOOST: Shift held, the most it does is BOOST_TOP.)
	local most = if BOOST and driftHeld() then BOOST_TOP else TOP
	local k = math.clamp(speed / most, 0, 1)
	local surf = 1
	if grounded then
		-- (Soft ground costs pace only once the wheels have been on it SOFT_HOLD.)
		surf = surfaceMult(hum.FloorMaterial)
		if surf >= 1 then
			me.softAt = nil
		else
			local since = me.softAt or os.clock()
			me.softAt = since
			if os.clock() - since < SOFT_HOLD then
				surf = 1
			end
		end
		if throttle > 0.1 then
			local target = most * surf * throttle
			if speed < target then
				speed = math.min(target, speed + (ACCEL * (1 - k * k) + ACCEL_MIN) * throttle * dt)
			else
				speed = math.max(target, speed - (COAST + DRAG * speed) * 2 * dt)
			end
		elseif throttle < -0.1 then
			speed = math.max(0, speed + BRAKE * throttle * dt)
		else
			local top = most * surf
			local slow = (COAST + DRAG * speed) * (if speed > top then 2 else 1)
			speed = math.max(0, speed - slow * dt)
		end
	else
		speed = math.max(0, speed - AIR_DRAG * dt)
	end
	-- The drift: Shift held on the ground at some pace. It turns far faster (below), for a little
	-- of the pace by how hard it's turning.
	local drifting = grounded and speed >= DRIFT_MIN and driftHeld()
	if drifting then
		local hard = math.clamp(math.abs(me.yawRate) / 3, 0, 1)
		speed = math.max(DRIFT_MIN, speed - DRIFT_SCRUB * hard * dt)
	end
	me.speed = speed
	k = math.clamp(speed / TOP, 0, 1)
	local rate = if speed < 3 then PIVOT_TURN else TURN_SLOW + (TURN_FAST - TURN_SLOW) * k
	if not grounded then
		rate *= AIR_TURN
	elseif drifting then
		rate = math.max(rate, math.min(rate * DRIFT_TURN, DRIFT_RATE))
	end
	me.steer += (steerIn * rate - me.steer) * math.min(1, dt * 10)
	local turnBy = me.steer * dt
	local chase = 0
	local cam = workspace.CurrentCamera
	local look = cam and flat(cam.CFrame.LookVector)
	-- (GUN.free: nor with a gun out. The view's the gun's then, and A / D steer.)
	local aiming = GUN.free and gunHeld(player) ~= nil
	if look and throttle > 0.1 and grounded and not railAt and not FreeLook.active() and not aiming then -- (free look: hold the heading)
		local diff = wrap(yawOf(look) - (me.yaw + turnBy))
		if math.abs(diff) < CHASE_MAX then
			local room = math.max(0, rate - math.abs(me.steer))
			chase = math.clamp(diff * CHASE * (if drifting then DRIFT_CHASE else 1), -room, room) * dt
		end
	end
	me.yaw = wrap(me.yaw + turnBy + chase)
	me.camTurn += turnBy
	-- (After a kick off a wall the view comes round to the new heading over a few frames.)
	local owed = me.camOwed
	if owed ~= 0 then
		local step = if math.abs(owed) < 0.01 then owed else owed * math.min(1, dt * 9)
		me.camOwed = owed - step
		me.camTurn += step
	end
	me.yawRate = if dt > 0 then (turnBy + chase) / dt else 0
	local heading = headingOf(me.yaw)
	-- Mid-trick at a wall: the kick off it (it turns the heading), then its spin or flip once
	-- the wheels are off the ground.
	heading = wallKick(hum, body, heading, dt) or heading
	local owedTrick = me.wallTrick
	if owedTrick then
		if os.clock() - owedTrick.at > 0.4 or me.trick or tryTrick(owedTrick.kind, owedTrick.dir) then
			me.wallTrick = nil -- (done, too late, or another trick's already going)
		end
	end
	-- What's ahead (it may end the ride here).
	if probe(body, heading, dt) then
		return
	end
	-- The body: facing the heading (in a drift, turned past it: the tail hangs out), the humanoid
	-- at the scooter's pace.
	local wantSlip = if drifting then math.clamp(me.yawRate * DRIFT_SLIP, -DRIFT_SLIP_MAX, DRIFT_SLIP_MAX) else 0
	me.slip += (wantSlip - me.slip) * math.min(1, dt * 8)
	local pos = body.Position
	if railAt then
		local pull = math.min(1, dt * GRIND_PULL)
		pos = Vector3.new(pos.X + (railAt.X - pos.X) * pull, pos.Y, pos.Z + (railAt.Z - pos.Z) * pull)
	end
	body.CFrame = CFrame.new(pos) * CFrame.Angles(0, me.yaw + me.slip, 0)
	body.AssemblyAngularVelocity = Vector3.zero
	hum.WalkSpeed = speed
	hum:Move(if speed > 0.05 then heading else Vector3.zero, false)
	hum.JumpHeight = if Shared.tonicActive(player) then Shared.Tonic.Jump else JUMP
	-- Rolling freely but short of the pace asked (a humanoid's own legs at a WalkSpeed this high,
	-- a rise in the road): topped up to it, the way it's already going. Not from a standstill and
	-- not against something: under PUSH_FROM of the pace it's the humanoid's alone, and a dead
	-- stop is still a crash (afterPhysics).
	local v = body.AssemblyLinearVelocity
	local real = Vector3.new(v.X, 0, v.Z).Magnitude
	if grounded and throttle > 0.1 and real >= math.max(PUSH_MIN, speed * PUSH_FROM) and real < speed - PUSH_GAP then
		local up = (speed - PUSH_GAP) / real
		body.AssemblyLinearVelocity = Vector3.new(v.X * up, v.Y, v.Z * up)
	end
	-- (Asked for by the server's `career scooter speed`: what the speedo says and what's under it.)
	if player:GetAttribute(DEBUG) == true and os.clock() - me.toldAt >= REPORT_EVERY then
		me.toldAt = os.clock()
		send({
			act = "report",
			speed = speed,
			real = real,
			mph = math.floor(speed * Vehicles.SpeedScale + 0.5),
			floor = hum.FloorMaterial.Name,
			surf = surf,
			throttle = throttle,
		})
	end
end

-- Heartbeat: after physics. What actually happened: the take-offs, the landings, a dead stop.
local function afterPhysics()
	if not me.active then
		return
	end
	local h, root = me.hum, me.root
	if not h or not root or not h.Parent or not root.Parent then
		return
	end
	local t = os.clock()
	local v = root.AssemblyLinearVelocity
	local grounded = h.FloorMaterial ~= Enum.Material.Air
	-- Where the wheels stand, for airTrick: the ground's own top, not the feet's height (a
	-- humanoid has a floor from 2.5 studs over it: the first frames of a jump, the last of a
	-- fall). With nothing right under the middle of you (on an edge: a car's roof, a ledge), no
	-- higher than the feet are.
	if TRICKS_SIMPLE and grounded then
		local stand = standHeight(h, root)
		me.groundY = solidUnder(root, stand + FLIP_STOOD) or math.min(me.groundY, root.Position.Y - stand)
	end
	if not grounded then
		if not me.airborne then
			me.airborne = true
			me.takeoffAt = t
			me.fallMax = 0
			me.floatLeft = FLOAT
			me.spamTop = math.huge
			me.flipped = false
			me.lastKind = nil
		end
		me.fallMax = math.max(me.fallMax, -v.Y)
	elseif me.airborne then
		me.airborne = false
		me.landedAt = t
		local tr = me.trick
		-- (Far too hard a drop to ride out. Mid-trick is no fall since 2026-12-13: it whips the
		-- rest of the way round, below, and you ride on.)
		if me.fallMax > LAND_HARD then
			thrown("bail", { fall = me.fallMax })
			return
		end
		-- (CHAIN: and every trick still coming round under it.)
		while tr do
			if not tr.landing then
				tr.landing = trickU(tr, t)
				tr.t0 = t
			end
			tr = tr.prev
		end
		if me.fallMax > 30 then
			deps.Audio.playAt("CareerClank", root, {
				Volume = math.clamp(me.fallMax / 140, 0.12, 0.45),
				PlaybackSpeed = 1.35,
				RollOffMaxDistance = 60,
			})
		end
		local view = views[player]
		if view then
			view.landPulse = 1
		end
	end
	-- Against something the look-ahead missed: the body stops dead under you.
	local heading = headingOf(me.yaw)
	local fwd = Vector3.new(v.X, 0, v.Z):Dot(heading)
	if grounded and t - me.since > MOUNT_GRACE and t - me.landedAt > LAND_GRACE then
		if me.speed >= CRASH and fwd < me.speed * 0.45 then
			me.slow += 1
			if me.slow >= 2 then
				thrown("crash", {})
				return
			end
		else
			me.slow = 0
		end
	end
	if t - me.since > MOUNT_GRACE then
		-- (Pushing against something: no phantom pace. By how fast the body's going, whichever way:
		-- through a bend it runs wide of the heading, and by the heading alone that read as slowing.)
		me.speed = math.min(me.speed, Vector3.new(v.X, 0, v.Z).Magnitude + STALL)
	end
end

-- The view: it turns with the bar (look around on top of that), a little wider with speed; in
-- first person it goes round with you through a spin or a flip (for the frame only: the camera's
-- own turn is put back before the camera moves next).
local function cameraBefore()
	restoreCamera()
end

local function cameraFollow()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if not me.active then
		me.camTurn = 0
		return
	end
	if me.camTurn ~= 0 then
		local c = cam.CFrame
		cam.CFrame = CFrame.new(c.Position) * CFrame.Angles(0, me.camTurn, 0) * c.Rotation
		me.camTurn = 0
	end
	-- (BOOST: a touch wider still past TOP, 83 at BOOST_TOP.)
	local k = math.clamp(me.speed / TOP, 0, if BOOST then BOOST_TOP / TOP else 1)
	cam.FieldOfView = 70 + 10 * k ^ 1.5
end

local function cameraTrick()
	local cam = workspace.CurrentCamera
	local view = views[player]
	local root = me.root
	if not cam or not me.active or not view or not root or not view.trick then
		return
	end
	if not (deps.Avatar and deps.Avatar.isFirstPerson and deps.Avatar.isFirstPerson()) then
		return
	end
	if view.trick.kind == "Whip" then
		return
	end
	local q = bodyTurn(view, os.clock())
	me.camSaved = cam.CFrame
	local rcf = root.CFrame
	cam.CFrame = rcf * q * rcf:ToObjectSpace(cam.CFrame)
end

-- Contract -----------------------------------------------------------------------------------------

local function inCareer(): boolean
	return Net.gameState():GetAttribute("Mode") == "Career"
end

local function stepViews(dt: number)
	local t = os.clock()
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local model = char and char:FindFirstChild(RIDE)
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local alive = hum ~= nil and hum.Health > 0
		local v = views[p]
		if v and (v.model ~= model or v.char ~= char or not alive or not v.model.Parent) then
			drop(p)
			v = nil
		end
		if model and alive and p:GetAttribute(RIDING) == true then
			dropCarrier(p)
			if not v then
				v = bind(model :: Model, p, char :: Model)
				views[p] = v
			end
			if v then
				local ok, err = pcall(viewStep, v, dt, t, camPos)
				if not ok then
					warn("[Career/Scooter] view:", err)
					drop(p)
				end
			end
		else
			if v then
				drop(p)
			end
			local inHand = alive
				and char ~= nil
				and p:GetAttribute("Equipped") == ITEM
				and char:FindFirstChild("Held" .. ITEM) ~= nil
			if inHand then
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and (root.Position - camPos).Magnitude < EARSHOT then
					carryStep(p, char :: Model)
				else
					dropCarrier(p)
				end
			else
				dropCarrier(p)
			end
		end
	end
end

local function rewrite()
	for _, v in views do
		write(v.writes, v.touched)
		holdGun(v)
	end
	for _, c in carriers do
		write(c.writes, c.touched)
	end
end

function Scooter.init(ctx: any)
	deps = ctx or {}
	buildHud()
	-- (GUN: the scooter's square lit while it's ridden with a gun out, and that gun put away is
	-- the bars back in hand, not empty hands, which would fold it under you.)
	local hotbar = deps.Hotbar
	if GUN.on and hotbar and typeof(hotbar.addSwitch) == "function" then
		hotbar.addSwitch(ITEM, function() end, function(): boolean
			return me.active and gunHeld(player) ~= nil
		end)
		hotbar.awayTo = function(item: string): string?
			return if me.active and Config.Guns[item] ~= nil then ITEM else nil
		end
	end
	RunService.Stepped:Connect(function(_, dt)
		if not inCareer() and not me.active and next(views) == nil and next(carriers) == nil then
			return
		end
		local ok, err = pcall(drive, dt)
		if not ok then
			warn("[Career/Scooter] ride:", err)
			stopRide()
		end
		local okViews, errViews = pcall(stepViews, dt)
		if not okViews then
			warn("[Career/Scooter] views:", errViews)
		end
	end)
	RunService.Heartbeat:Connect(function()
		if not me.active and next(views) == nil and next(carriers) == nil then
			return
		end
		local ok, err = pcall(afterPhysics)
		if not ok then
			warn("[Career/Scooter] landing:", err)
		end
		-- (Again after physics, over whatever else posed these joints this frame.)
		rewrite()
		updateHud()
	end)
	-- The pace and the heading are the ride's at every point of the frame, not only before physics:
	-- client/Controls writes WalkSpeed each rendered frame (its `pace` hook hands it ours) and the
	-- player module's controls call Move with the keys, camera-relative, at Input priority. Ours
	-- goes in right after that, and again on Stepped (drive).
	if deps.Controls then
		deps.Controls.pace = function(): number?
			return if me.active then me.speed else nil
		end
	end
	RunService:BindToRenderStep("CareerScooterMove", Enum.RenderPriority.Input.Value + 1, function()
		local hum = me.hum
		if me.active and hum and hum.Parent then
			hum.WalkSpeed = me.speed
			hum:Move(if me.speed > 0.05 then headingOf(me.yaw) else Vector3.zero, false)
		end
	end)
	-- A phone's jump button is its Space (TRICKS_SIMPLE took the trick buttons away): a new press
	-- of it in the air is the trick. Every frame it's held asks to jump again, so a press is an
	-- ask that comes JUMP_TAP or more after the last. (Space and the pad's A: ScooterAirTrick.)
	if TRICKS_SIMPLE then
		local lastAsk = 0
		UserInputService.JumpRequest:Connect(function()
			local t = os.clock()
			local fresh = t - lastAsk >= JUMP_TAP
			lastAsk = t
			if fresh and me.active and Theme.isTouch() then
				airPress()
			end
		end)
	end
	-- (A test's hand on it, from the server's debug `career scooter press <words>`, the words in
	-- turn: "jump" the humanoid's own jump (Space on the ground), "air" a wait for the wheels to
	-- leave the ground (by the humanoid's floor or its state, whichever's first: 3 s at the
	-- most), a number a wait of that many seconds, "space" a press of Space in the air
	-- (airPress), "others" your own scooter posed as everyone else's is from here on, its tricks
	-- read from the attr as they reach this client (again: as your own). What each press started
	-- is left in this client's own player attr CareerScooterPressed: "<n>:<kind>", "<n>:kept"
	-- (CHAIN: no trick yet, the press is kept) or "<n>:no". "gas" holds the throttle and "shift"
	-- holds Shift from there on, "unshift" lets Shift go, "let" both (and so does the end of the
	-- words); "spam<N>" presses Space every tenth of a second for N seconds, as a thumb mashing
	-- it would.)
	Net.Event.OnClientEvent:Connect(function(kind: string, words: any)
		if kind ~= "ScooterPress" or typeof(words) ~= "string" then
			return
		end
		task.spawn(function()
			local n = 0
			for word in string.gmatch(words, "%S+") do
				local hum = me.hum
				if not me.active or not hum then
					break
				end
				local wait = tonumber(word)
				if word == "jump" then
					-- (Held a few frames, as a key is; each after the player module's own word on it.)
					for _ = 1, 6 do
						RunService.Stepped:Wait()
						if
							hum:GetState() == Enum.HumanoidStateType.Jumping
							or hum.FloorMaterial == Enum.Material.Air
						then
							break
						end
						hum.Jump = true
					end
				elseif word == "air" or wait then
					local till = os.clock() + (wait or 3)
					repeat
						RunService.Heartbeat:Wait()
						local st = hum:GetState()
						local off = hum.FloorMaterial == Enum.Material.Air
							or st == Enum.HumanoidStateType.Freefall
							or st == Enum.HumanoidStateType.Jumping
					until os.clock() >= till or (not wait and off)
				elseif word == "others" then
					me.asOthers = not me.asOthers
				elseif word == "gas" then
					me.testGas = true
				elseif word == "shift" then
					me.testShift = true
				elseif word == "unshift" then
					me.testShift = false
				elseif word == "let" then
					me.testGas, me.testShift = false, false
				elseif string.match(word, "^spam%d+$") then
					local till = os.clock() + (tonumber(string.sub(word, 5)) or 0)
					while os.clock() < till and me.active do
						airPress()
						task.wait(0.1)
					end
				elseif word == "space" then
					n += 1
					local was = me.trick
					airPress()
					local now = me.trick
					player:SetAttribute(
						"CareerScooterPressed",
						n .. ":" .. (if now and now ~= was then now.kind elseif me.want then "kept" else "no")
					)
				end
			end
			me.testGas, me.testShift = false, false
		end)
	end)
	RunService:BindToRenderStep("CareerScooterCamUndo", Enum.RenderPriority.Camera.Value - 1, cameraBefore)
	RunService:BindToRenderStep("CareerScooterCam", Enum.RenderPriority.Camera.Value + 1, cameraFollow)
	RunService:BindToRenderStep("CareerScooterCamTrick", Enum.RenderPriority.Camera.Value + 11, cameraTrick)
	Players.PlayerRemoving:Connect(function(p)
		drop(p)
		dropCarrier(p)
	end)
	player.CharacterRemoving:Connect(function(char)
		if me.char == char then
			stopRide()
		end
	end)
	local function watch(p: Player)
		p.CharacterRemoving:Connect(function(char)
			drop(p)
			dropCarrier(p)
			dropCache(char)
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
end

return Scooter
