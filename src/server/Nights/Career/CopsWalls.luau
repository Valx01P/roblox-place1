-- ModuleScript → Server.Nights.Career.CopsWalls
-- The police kept out of the walls, for Career/Cops and Career/Armed. 2026-12-15, the owner: "also
-- in the police station, i still see arms and guns going through walls".
--
-- An officer's body collides at its root (2 wide, 1 deep) and its torso; his arms collide with
-- nothing and hang 2 studs from his middle, and a gun held up reaches 3 studs ahead of it (a
-- pistol) to 4 and more (a rifle). A wall indoors is half a stud thick. So one stood or walking
-- beside a wall had an arm in the next room, and one with his gun up at a wall (after someone
-- he'd lost, looking round, at his post) had the gun through it.
--
-- The rule, with the switch on:
--   • wherever an officer stands (looking round, at his post, to fire, at a door) he's governed
--     by server/Clearance, the creatures' own rule (2026-12-14): his body's box (Walls.body: his
--     arms' width, and his gun's length ahead while it's up) comes no nearer a wall than
--     Clearance's PAD, and he's walked off one he's too near (Cops.arm, after each tick of his).
--     Not while he's walking somewhere: governed then he braked at every doorway he came at from
--     one side and at the door he was about to open (measured live), and his path keeps his
--     middle a stud off the walls;
--   • a gun comes up only at someone he has in sight (Cops.arm). After someone he's lost, or
--     looking round, he holds it in: a pistol low against his chest, a long gun muzzle up
--     (Armed's `low` pose);
--   • anyone armed through Career/Armed (the guards too) holds it in the same way whenever a wall
--     is inside the gun's length ahead of him and he can't be backed off it (Walls.fits).
-- Off: Cops.arm and Armed.aim do what they did until 2026-12-15. (Clearance.ON off: nothing here
-- has any walls to go by, and it's the same.)
--
--   Walls.ON                              the switch (COPS_OFF_WALLS below)
--   Walls.SEEN                            seconds since he saw them his gun stays up at them
--   Walls.equip(model, reach)             Armed.equip: his gun reaches this far ahead, held up
--   Walls.body(model) -> Clearance.Body?  his reach (cached)
--   Walls.fits(model, low) -> boolean     his gun, held up, clears the walls where he stands
--   Walls.govern(model, humanoid, root, up) -> string?   Clearance.govern for him
--   Walls.report() -> string              debug: what it's done
--   Walls.debug(arg) -> string            career cops walls [on|off]

local Server = script.Parent.Parent.Parent
local Clearance = require(Server.Clearance)

-- The switch. false: arms and guns as they were until 2026-12-15.
local COPS_OFF_WALLS = true

local Walls = {}
Walls.ON = COPS_OFF_WALLS
Walls.SEEN = 1.5

-- An officer's reach at scale 1 (R15: a torso 2 wide with an arm a stud wide each side; ahead, a
-- gun held in, Armed's `low` pose; his height to the top of his head).
local SIDE, AHEAD, BEHIND, TALL = 2.0, 1.6, 0.9, 5.4
local GUN = 3.2 -- a gun's reach ahead, held up, when Armed never said (a pistol's)
local PAD = 0.35 -- (Clearance's own)
-- A gun that's up comes in when less than IN of its length fits; it goes back up at OUT.
local IN, OUT = 0.85, 0.97

local reaches: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local bodies: { [Model]: any } = setmetatable({}, { __mode = "k" }) :: any
local stats = { pushed = 0, slid = 0, stopped = 0, held = 0 }

function Walls.equip(model: Model, reach: number)
	reaches[model] = math.max(reaches[model] or 0, reach)
	bodies[model] = nil
end

-- His reach, as Clearance.body would make it from Reach* attributes (built here: a Bystanders
-- body has no PrimaryPart for Clearance to find its root by). The numbers 0.3, 1.7 and 0.8 are
-- Clearance's CORE_PAD, STEP and HEAD.
function Walls.body(model: Model): any?
	local b = bodies[model]
	if b then
		return b
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	local h = model:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart")) or not h then
		return nil
	end
	local k = model:GetScale()
	local side, ahead, behind, tall = SIDE * k, AHEAD * k, BEHIND * k, TALL * k
	local core = root.Size.X / 2 + 0.3
	local gun = math.max(ahead, reaches[model] or GUN * k)
	b = {
		root = root,
		side = math.max(side, core),
		ahead = ahead,
		behind = behind,
		lungeSide = math.max(side, core),
		lungeAhead = gun,
		core = core,
		foot = root.Size.Y / 2 + h.HipHeight,
		low = math.min(1.7, tall * 0.4),
		high = math.max(tall - 0.8, tall * 0.6),
		far = math.max(side, ahead, behind) + PAD,
		farLunge = math.max(side, gun, behind) + PAD,
	}
	bodies[model] = b
	return b
end

function Walls.fits(model: Model, low: boolean): boolean
	local body = Walls.body(model)
	if not body or not body.root.Parent then
		return true
	end
	local ok = Clearance.lunge(body.root, body) >= (if low then OUT else IN)
	if not ok and not low then
		stats.held += 1
	end
	return ok
end

function Walls.govern(model: Model, humanoid: Humanoid, root: BasePart, up: boolean): string?
	local body = Walls.body(model)
	if not body then
		return nil
	end
	local how = Clearance.govern(model, humanoid, root, body, if up then 1 else 0)
	if how == "push" then
		stats.pushed += 1
	elseif how == "slide" then
		stats.slid += 1
	elseif how == "stop" then
		stats.stopped += 1
	end
	return how
end

function Walls.report(): string
	return string.format(
		"walls %s (Clearance %s) · steps pushed off a wall %d, slid along one %d, stopped at one %d · guns held in at a wall %d",
		if Walls.ON then "ON" else "off",
		if Clearance.active() then "on" else "OFF",
		stats.pushed,
		stats.slid,
		stats.stopped,
		stats.held
	)
end

-- career cops walls [on|off]: the switch in a running game, and what it's done.
function Walls.debug(arg: any): string
	local word = string.match(string.lower(tostring(arg or "")), "^walls%s+(%a+)")
	if word == "on" or word == "off" then
		Walls.ON = word == "on"
	end
	return Walls.report()
end

return Walls
