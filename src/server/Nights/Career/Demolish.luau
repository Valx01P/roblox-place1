-- ModuleScript → Server.Nights.Career.Demolish
-- A house torn apart (docs/CAREER.md, "As built (oxygen, demolition)"). Career/Oxygen's fireball
-- calls Demolish.blast(pos, by) where it lands: whatever the town's buildings are made of within
-- RADIUS of it comes loose (nearest first, PER_BLAST parts at most), is unanchored, charred a
-- little and flung out from the blast with a spin, and comes down as debris that collides with the
-- world. Repeated hits keep chewing at what's left until the house is a shell.
--   • What a building is: every child of the town's Neighborhood.Houses (House_* and the vacant
--     lots) and of the night root's Landmarks (Landmark_*), the abandoned house with the rest
--     since 2026-12-13 (the lead: "the fireballs should be able to destroy the house as well";
--     its cell's door and what else is tagged there still never move, and its boards come off the
--     way they do for a crowbar: Tools.blowBoards). Each is indexed once, at its first blast, into
--     pieces: a furniture model up to UNIT_MAX across goes as one rigid piece (welded to its
--     biggest part); everything else (walls, slabs, roof, trim, fences) part by part. A rigid
--     piece counts as RIGID_COST parts at the most toward a blast's and a cave-in's budgets and
--     the cap on what's in the air (2026-12-18: a stocked shelf is 150 parts and one body).
--   • What never moves: terrain (it's no part), the roads, lamps, park and woods (not buildings),
--     base camp and the truck (not in town), anything flat at the ground (foundations, ground
--     floors, porches, lots), anything below it (basements), anything longer than HUGE, invisible
--     helpers (the "CareerInside" boxes, hidden leaves), trees and bushes, safes, boards, the
--     cultists' cell, cars (FreeCar), and the things other parts own by a tag. A part longer than
--     BIG only comes loose from close in (a roof plane, an upper floor: hit square).
--   • Through others' code: a wooden door in range comes off its hinges (Tools.blowDoor: the axe's
--     way, put back by Search.reset); a pane breaks (Handling.breakWindow) and, its frame gone, its
--     slivers and "Climb through" go with it; a camera (Cameras.breakCamera) or a party speaker
--     (Party.breakSpeaker) is broken first, then flies; loot and rocks are knocked flying as if
--     thrown (Handling.knock: they settle, and can still be picked up and bagged), and any standing
--     on a piece that went falls with it, however far off. Any prompt on a
--     piece that comes loose is switched off: nothing usable rides a flying wall.
--   • Debris: server-owned physics, no touches. A piece at rest (REST_AFTER s in, slower than
--     REST_SPEED) or SETTLE s old is anchored where it lies; past LOOSE_MAX parts in the air at
--     once the oldest go: anchored if they've about come down (NEAR_REST), else hidden (nothing
--     stopped in mid-air). Fallen out of the world: hidden. Hidden is till the morning.
--   • A bite (opts.bite; 2026-12-13: the fire staff's bolt, Career/Arms, and the axe's blow on
--     plain building, Career/Tools): the same, small (the caller's radius and cap), and no blast.
--     The loot round it stays where it is (only what stood on a piece that went falls with it),
--     the splintering's heard BITE_CRACK apart at the most, and nothing rumbles down. opts.force:
--     how hard the pieces are flung, a share of a fireball's (1). opts.volume: how loud the
--     splintering is, a share of what it would be (Career/Ram: a car through a fence, half).
--   • A wall to pieces (WALLS_SHATTER, 2026-12-14): a standing wall panel a blast or a bite takes
--     isn't flung whole: it's hidden and its chunks are thrown through to the far side, come down
--     and lie there as rubble that's no longer solid (see the switch). SHATTER.walls a blast.
--   • A cave-in (2026-12-13, the lead: "houses aren't being destroyed to the degree they could
--     be": a roof stood on air where its walls had gone, an upper floor over nothing). After
--     anything comes loose, the building's looked over every CAVE.every for what still stands with
--     nothing under it: a piece off the ground that no standing, anchored part reaching lower than
--     it touches any more is dropped (not flung), and what stood on that goes the pass after, so
--     it comes down from the hole outwards: CAVE.parts a pass at most, CAVE.passes passes after
--     the last hit. Panes and wooden doors left in mid-air break and drop with it.
--   • Morning: clear() (7 AM, a session's end) puts every piece back as it was, so a town that
--     isn't rebuilt is whole again; the town's rebuild (Session, after every heist) builds a new
--     one anyway, and rebuild(out) forgets the old one's index. A blast after the job's over does
--     nothing.
--   Demolish.blast(pos, by?, { radius?, cap?, force?, bite?, boards?, volume? }) -> parts loosened
--   (boards: a bite that takes boards off too, the fire bolt's; punch: { cf, half, lo, hi,
--   speed, square? }, a car's own shape cut out of what's there, PUNCH below) · Demolish.stats() ·
--   Demolish.fallen(part) -> boolean (a piece come off, flying or settled) ·
--   Demolish.floor(part) -> boolean (a foundation, a slab, a porch) ·
--   Demolish.raze(model, most?) -> parts hidden, pieces left (Career/BrawlNuke, 2026-12-17: a
--   whole building hidden where it stands, nothing thrown; put back as anything hidden is) ·
--   Demolish.hide(parts) -> parts hidden (the same for loose parts that are no building's)
--   • 2026-12-14, the owner: "also the grenades should explode houses and stuff like furniture".
--     Career/Grenades calls blast() for what a player throws or fires (the hand grenade, and
--     Career/Arsenal's plasma grenade, rocket and plasma bomb): its GRENADES_DEMOLISH and WRECK.
--   Debug: `career demolish` (a blast at the wall in front of you) · `career debris [clear]`.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Handling = require(script.Parent.Handling)

local Demolish = {}

-- Tunables ---------------------------------------------------------------------------------------------

local RADIUS = (Shared.Oxygen and Shared.Oxygen.DemolishRadius) or 13
local PER_BLAST = 80 -- parts one blast loosens at most (nearest first; 60 till 2026-12-13)
local DOORS_PER_BLAST = 3
local PANES_LOUD = 2 -- panes a blast breaks with their own crash (the rest go quietly)
local LOOT_PER_BLAST = 16
local BITE_CRACK = 0.3 -- seconds: bites (opts.bite, five a second off one staff) are heard this far apart at the least
local LOOSE_MAX = 500 -- parts in the air at once; past it the oldest go (trim)
local NEAR_REST = 4 -- studs/s: ...one this slow (REST_AFTER in) anchored where it lies, a faster one hidden
local SETTLE = 15 -- seconds: anything still loose is anchored where it is
local REST_AFTER = 1.2 -- seconds in before a piece at rest counts as come down
local REST_SPEED = 0.8 -- studs/s
local UNIT_MAX = 18 -- studs across: a model this size or less goes as one piece
-- A fitted piece's share of a budget (2026-12-18). A furniture model goes as ONE rigid body
-- however many parts it's built of, and since the indoor passes of 2026-12-17 and 18 it's built
-- of many (a stocked gondola 157, a bank of coolers 170, a front desk 54). Counted part by part,
-- one gondola was a blast's whole PER_BLAST and the walls round it stood: seen in Studio in the
-- gas station, one blast beside a gondola, "164 parts loose ... pieces moved 5". So a rigid
-- piece counts as RIGID_COST parts at the most toward PER_BLAST, CAVE.parts and LOOSE_MAX, about
-- what the boxes it replaced came to (what flies and what a blast returns are still every part
-- of it). 0: every part counts, as before. `career debris "cost <n>"` tries another for a
-- Studio session.
local RIGID_COST = 16
local HUGE = 60 -- studs: a part longer than this never moves
-- A long wall breaks where a car goes through it (2026-12-18, the owner: "i remember a stone
-- fence, like cobblestone fence, that when rammed with the car, it didnt seem to break apart,
-- though we could go thru it"). Seen in Studio, the crew's car at 45 studs/s: a rich lot's brick
-- wall along its side and its back (91 and 86 studs), the mansion's estate wall (78 and 156) and
-- the mansion's back wall (138) were longer than HUGE, so no piece of any building, and nothing
-- ever broke them: a car's punch found nothing to cut, Career/Ram let the car through as it
-- lets it through whatever a hit leaves, and the wall stood whole behind it with its coping.
-- (The same lot's 23 and 40 stud walls by the gate broke as they should.) With this on, one
-- plain block longer than HUGE that stands off the ground (a wall, its coping, a rail along it)
-- is a piece all the same, marked `long`: a car's punch cuts the car's own gap out of it, as it
-- cuts any wall band (LONG.thin through at the most), and what's left either side stands on. A
-- blast, a bite and the cave-in leave one be, as they always have, and so does a punch that
-- can't cut it; a stub a cut leaves that's still longer than HUGE is `long` too, and a shorter
-- one is a piece like any other (a blast can take it) that a car cuts again the same way. The
-- coping goes with the wall under it and stands on either side of the gap. false: a part
-- longer than HUGE is no piece, as it was (a car goes through it and it stays whole).
local LONG_WALLS_CUT = true
local LONG = { thin = 2.5 } -- studs through at the most (the estate wall's coping is 2)
local BIG = 24 -- studs: one longer than this only from close in...
local BIG_REACH = 0.7 -- ...within this share of the radius (0.45 till 2026-12-13: roofs outlived their houses)
-- The cave-in (header): seconds between passes, passes after the last hit, parts dropped a pass at
-- the most, how near counts as touching (studs), how hard they're pushed (a share of a fireball's).
local CAVE = { every = 0.35, passes = 14, parts = 70, reach = 0.6, force = 0.12 }
local TINY = 0.05 -- studs³: a detail this small just goes (hidden), as does a thin non-colliding one
local THIN = 0.25 -- studs
local GROUND_SLACK = 1.8 -- studs over the ground: a flat thing this low is the ground (a floor, a porch)
local FLAT = 3 -- studs: ...as flat as this
local FLAT_AREA = 30 -- studs²: ...and this wide
local FLOOR_WIDE = 3 -- studs: a floor a car's up on (Demolish.floor) is this wide the narrow way at the least
local FLOOR_TOP = 2.4 -- studs over the ground: ...and a foundation's top is no higher than this
local LOW = { least = 0.8, most = 80 } -- studs high at the least, studs² at the most: lowThing
-- Shared.Vehicles' CLEAN_BREAK (a car's clean break: PUNCH below). Here it's also how "this wide"
-- is measured, `fixed`: see footprint.
local CLEAN = Vehicles.Wreck.Knock.CleanBreak == true
local CHAR = Color3.fromRGB(30, 26, 22)
local DARK = Color3.fromRGB(38, 36, 34) -- a dead lamp's lens (as Career/Ram's)
-- A lamp that comes off a building goes dark (2026-12-14, the owner: "i just see blinding lights
-- after i rammed thru a house and went in, just blinding circles of light"): lightsOut below, and
-- a lit panel's chunks (shatter). false: one that falls stays lit and neon where it lies, as it
-- did.
local LAMPS_OUT = true
local TICK = 0.25
-- 2026-12-14, the lead: "when im in a house and i have an axe, or a flame wand or pure oxygen, i
-- expect when im inside, i can break walls betweens rooms to move quickly". A wall between two
-- rooms came loose whole, went two studs and was anchored again where it stopped, upright and
-- solid: no way through. With WALLS_SHATTER a standing wall panel (one plain block, thin, upright)
-- that a blast or a bite takes goes to pieces instead: the wall itself is hidden (till the
-- morning, like anything hidden) and chunks of it are thrown into the room behind, come down and
-- are left lying as rubble, anchored and no longer solid: you walk over and through it.
-- And after a bite (the axe, the staff, a car), whatever panel the cave-in then drops (the ceiling
-- that stood on that wall) goes to pieces the same way, let fall: it came down whole across the
-- way just cut. After a fireball's blast the cave-in is as it was: whole slabs, solid.
-- false: a wall goes as one slab, as it did.
local WALLS_SHATTER = true
local SHATTER = {
	thin = 1.6, -- studs: a panel is this thin at the most...
	least = 3.5, -- ...and this long and this high at the least
	cell = 2.6, -- studs: a chunk's side, about
	most = 6, -- chunks along a side at the most
	walls = 3, -- panels one blast shatters at the most, nearest first (the rest go whole)
	speed = 12, -- studs/s: how fast the chunks are thrown at the least...
	more = 16, -- ...and this much faster at a fireball's force (1)
	rest = 1.5, -- seconds in before a chunk at rest is laid (anchored where it lies, not solid)...
	life = 7, -- ...and any chunk at all is by now
	cap = 260, -- chunks left lying about; past it the oldest go
}
-- A car's punch (opts.punch: Career/Ram, with Shared.Vehicles' CLEAN_BREAK). 2026-12-14, the
-- owner: "when i try to drive my car into a house, sometimes it doesnt break in as cleanly as i
-- expect and some pieces remain, im guessing the foundation, but still, i want a nicer breaking
-- experience". Seen in Studio: a house's wall is long bands, one over another (28 studs by 2.6, an
-- outer and an inner skin). A bite took the nearest of them whole: a 28 stud board toppled out
-- onto the lawn, and the inner band of the same height was left standing knee high across the
-- gap, with the car gone through it. A punch is the car's own shape instead: a box as wide as the
-- car and a little more, from under it to over its roof, from PUNCH.back behind where it met the
-- wall to PUNCH.deep on (and on by as much as a wall met aslant runs on across the car's width,
-- PUNCH.slant at the most). A wall band in it is cut: the stretch in the box goes to pieces, thrown
-- the car's way at its speed, and what's left of the band either side stands on as two shorter
-- ones (stubs: new parts, the band itself hidden; gone in the morning), their ends ragged. (And
-- over the hole, where the band's a panel a storey high or more: a garage's wall. A post that
-- tall, a storefront's mullion, a porch's, is cut the same way.)
-- Whatever else is in the box, a sill, a frame, trim, a pane, a chair, goes with it, flung the
-- car's way and out to its side; and with CLEAN_BREAK on that takes in three things nothing
-- moved before: a store's model (verdict), a wall's low band on a building that stands off the
-- grid (fixed, footprint) and, for a punch alone, a long low table (lowThing). What the punch
-- leaves hanging comes down by the cave-in's rules, as after any bite, but a short bit of wall
-- among it goes to pieces too (it lay whole in the hole), and a jamb or a post (it stood in it).
local PUNCH = {
	back = 1.5, -- studs the box reaches back from where the car met the wall...
	deep = 3.5, -- ...and on into the building
	slant = 12, -- studs deeper at the most, for a wall met aslant (opts.punch.square: 1, square on)
	graze = 0.3, -- studs: something this little into the box is left be
	stub = 1.2, -- studs: what a cut leaves of a band at the least (less: that end goes too)
	post = 6, -- studs: something upright this tall is cut as a band is, however short along the wall
	lintel = 1.5, -- studs of a tall panel over the hole's top, at the least, for that to be left
	small = 1.5, -- studs: a bit of wall this long and high, a stick this long, that the cave-in drops after it goes to pieces too
	ghost = 0.07, -- seconds a chunk is through whatever it's next to (the band behind it, a stub's end)
	inward = 0.15, -- how much a chunk's thrown in towards the car's line (of 1: straight on)
	aside = 0.5, -- ...and a whole piece (a chair, a bed) out to the side it's on, clear of the car
	ragged = 0.7, -- studs: a cut's edge is this far out at the most, at random
	carry = 1.15, -- of the car's speed the pieces are thrown at, about: ahead of its nose...
	least = 24, -- ...and this fast at the least (studs/s): clear of the sill, into the room
}
-- (Its dust: puff. `lit`: how much of the scene's light it takes. At 1, as the town's other dust
-- is, a burst this short wasn't seen at all at night, in a dark room.)
local PUFF = { gap = 0.3, time = 0.15, rate = 110, life = 3, lit = 0.5, color = Color3.fromRGB(128, 118, 104) }
local PUNCH_STUFF = PhysicalProperties.new(1, 0.9, 0, 1, 100) -- (a punch's chunks: no bounce in them)
local PUNCH_GROUP = "CareerPunchRubble" -- (...and nothing to each other: they don't jam in the hole)
local NO_CHAR = {
	[Enum.Material.Glass] = true,
	[Enum.Material.Neon] = true,
	[Enum.Material.ForceField] = true,
}
-- Tags other parts own (never touched here), but the ones handled below.
-- (CareerBreakProp: a yard's mailbox and bin, a landmark's lamp post. A blast flings them as it
-- always has; Career/Ram only has the ones still standing where they were built.)
local OK_TAGS = { CareerLoose = true, CareerTorchable = true, CareerBreakProp = true }
local STORE_TAG = "Assistant:" -- (how a store model's own tag begins: verdict)
local SKIP_NAMES = {
	Foundation = true,
	Pine = true,
	Spruce = true,
	DeadTree = true,
	Gnarled = true,
	Snag = true,
	Sapling = true,
	Stump = true,
	FallenLog = true,
	Trunk = true,
	Branch = true,
	Limb = true,
	Needles = true,
	Splinter = true,
	Log = true,
	Brush = true,
	Bush = true,
	Leaves = true,
	Hedge = true,
	Inside = true,
	CareerSlivers = true,
}

-- State ------------------------------------------------------------------------------------------------

type Saved = {
	cf: CFrame,
	anchored: boolean,
	collide: boolean,
	touch: boolean,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	query: boolean,
}
type Unit = {
	parts: { BasePart },
	main: BasePart,
	cf: CFrame, -- its box when indexed (world)
	size: Vector3,
	kind: string, -- "piece" | "door" | "pane" | "camera" | "speaker"
	big: boolean,
	low: boolean?, -- (lowThing: a car's punch only)
	long: boolean?, -- (LONG_WALLS_CUT: longer than HUGE, a car's punch only, and only cut)
	wall: boolean?, -- (LONG_WALLS_CUT: a long wall or what a cut left of one: a band up to LONG.thin through)
	state: string, -- "whole" | "loose" | "settled" | "gone"
	saved: { [BasePart]: Saved }?,
	welds: { Instance }?,
	prompts: { [ProximityPrompt]: boolean }?,
	lights: { [Light]: boolean }?, -- (every Light it carried, and whether it was on: lightsOut)
	t0: number,
	count: number, -- parts in the air while loose
}
-- (lo, hi: the box round what last came loose in it, where the cave-in looks next.)
-- (smash: what last came loose in it was a bite's, so what the cave-in drops there goes to pieces.)
type Building = {
	model: Instance,
	cf: CFrame,
	size: Vector3,
	units: { Unit }?,
	lo: Vector3?,
	hi: Vector3?,
	smash: boolean?,
	punched: boolean?, -- (the last thing to open it was a car's punch: the cave-in crumbles)
}

local ctx: any = nil
local out: any = nil
local gs = Net.gameState()
local rng = Random.new()
local inited = false
local buildings: { Building } = {}
local listed = false
local loose: { Unit } = {} -- in the air, oldest first
local touched: { Unit } = {} -- every piece moved this job (put back in the morning)
local looseParts = 0
local unitOf: { [BasePart]: Unit } = {} -- (every indexed part's piece: what still stands, for the cave-in)
local caving: { [Building]: number } = {} -- (passes left)
local blasts = 0
local crackAt = 0 -- (when a blast was last heard: BITE_CRACK)
local puffAt = 0 -- (when a punch last raised its dust: puff)
-- (WALLS_SHATTER: a wall's chunks still coming down, with when they were thrown; and the ones laid.)
local chunks: { { p: BasePart, t0: number } } = {}
local stubs: { { p: BasePart, u: any, b: any } } = {} -- (what a punch's cuts left standing: PUNCH)
local rubble: { BasePart } = {}
local acc = 0

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function sfx(name: string, at: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function groundY(): number
	local g = out and out.Ground
	return if typeof(g) == "number" then g else 2
end

-- How far `pos` is from the box (`cf`, `size`): 0 inside it.
local function boxDist(cf: CFrame, size: Vector3, pos: Vector3): number
	local p = cf:PointToObjectSpace(pos)
	local h = size / 2
	local q = Vector3.new(
		math.max(math.abs(p.X) - h.X, 0),
		math.max(math.abs(p.Y) - h.Y, 0),
		math.max(math.abs(p.Z) - h.Z, 0)
	)
	return q.Magnitude
end

-- A part's world-axis half extents.
local function halfOf(cf: CFrame, size: Vector3): Vector3
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local h = size / 2
	return Vector3.new(
		math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
		math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
		math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
	)
end

-- The buildings ----------------------------------------------------------------------------------------

local function refreshList()
	if listed then
		return
	end
	listed = true
	table.clear(buildings)
	table.clear(unitOf)
	table.clear(caving)
	local root = ctx and ctx.root
	if not root or not root.Parent then
		return
	end
	local sources: { Instance } = {}
	local hood = root:FindFirstChild("Neighborhood")
	local houses = hood and hood:FindFirstChild("Houses")
	if houses then
		table.insert(sources, houses)
	end
	local marks = root:FindFirstChild("Landmarks")
	if marks then
		table.insert(sources, marks)
	end
	for _, src in sources do
		for _, m in src:GetChildren() do
			if m:IsA("Model") then
				local cf, size = m:GetBoundingBox()
				table.insert(buildings, { model = m, cf = cf, size = size, units = nil })
			end
		end
	end
end

-- What an instance (an ancestor of a part, inside a building) says about the part: "block" (never
-- moves), "door", "pane", or nil (nothing). Cached per instance for the index pass.
local function verdict(x: Instance, cache: { [Instance]: string | false }): string?
	local v = cache[x]
	if v ~= nil then
		return if v then v else nil
	end
	local res: string? = nil
	if SKIP_NAMES[x.Name] then
		res = "block"
	elseif CollectionService:HasTag(x, "CareerWindow") then
		res = "pane"
	elseif CollectionService:HasTag(x, "CareerCamera") then
		res = "camera"
	elseif CollectionService:HasTag(x, "CareerSpeaker") then
		res = "speaker"
	else
		for _, tag in CollectionService:GetTags(x) do
			-- (The store's models carry a tag of the tool that put them in, "Assistant:" and a
			-- number: it says nothing. 2026-12-14: by it a bed, a sofa and a fridge never moved, for
			-- a blast or a car, and a car's hole had the bed stood in it. With CLEAN it's no tag.)
			if not OK_TAGS[tag] and not (CLEAN and string.sub(tag, 1, #STORE_TAG) == STORE_TAG) then
				res = "block" -- (a safe, boards, the cell, a holdable, an inside box, a car...)
				break
			end
		end
	end
	if not res and x:IsA("Model") then
		local pp = x.PrimaryPart
		if x:GetAttribute("Kind") ~= nil and pp and pp:FindFirstChildWhichIsA("ProximityPrompt", true) then
			res = "door" -- (Search.door's model: Kind Front | Back | Inner | Evidence | Vault)
		end
	end
	cache[x] = res or false
	return res
end

-- A Model of `top` small enough to go as one piece (the innermost model over the part), if any.
local function pieceModelOf(part: BasePart, top: Instance, sizes: { [Instance]: number }): Model?
	local x = part.Parent
	while x and x ~= top do
		if x:IsA("Model") then
			local across = sizes[x]
			if not across then
				local _, size = x:GetBoundingBox()
				across = math.max(size.X, size.Y, size.Z)
				sizes[x] = across
			end
			return if across <= UNIT_MAX then x else nil
		end
		x = x.Parent
	end
	return nil
end

-- The box round `parts` (world axes) and the biggest of them.
local function boxOfParts(parts: { BasePart }): (CFrame, Vector3, BasePart)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	local main = parts[1]
	local best = -1
	for _, p in parts do
		local h = halfOf(p.CFrame, p.Size)
		lo = lo:Min(p.Position - h)
		hi = hi:Max(p.Position + h)
		local vol = p.Size.X * p.Size.Y * p.Size.Z
		if vol > best then
			best, main = vol, p
		end
	end
	return CFrame.new((lo + hi) / 2), hi - lo, main
end

-- The ground a box covers, its own: the two sides of it that lie flat, multiplied, and the lesser
-- of them. 2026-12-14, found looking at what a car's hole leaves standing: the ground was measured
-- by the box's world-axis extents, and the tech shop and the police station stand 7 degrees off
-- the grid, so a wall's lowest band there (34 studs by 0.4 through, 2.6 high) covered 140 studs²
-- of "ground", was never a piece, and nothing ever broke it: a car, a fireball and the axe all
-- left it standing knee high across the hole. (With CLEAN: Shared.Vehicles' CLEAN_BREAK. Off,
-- measured as it was.)
local function footprint(cf: CFrame, size: Vector3): (number, number)
	local axes = { cf.RightVector, cf.UpVector, cf.LookVector }
	local s = { size.X, size.Y, size.Z }
	local up = 1
	for i = 2, 3 do
		if math.abs(axes[i].Y) > math.abs(axes[up].Y) then
			up = i
		end
	end
	local a, b = s[up % 3 + 1], s[(up + 1) % 3 + 1]
	return a * b, math.min(a, b)
end

-- The ground's own (flat and low), or under it.
local function grounded(cf: CFrame, size: Vector3, G: number): boolean
	local h = halfOf(cf, size)
	local bottom, top = cf.Position.Y - h.Y, cf.Position.Y + h.Y
	if top < G + 0.3 then
		return true -- (a basement's)
	end
	local area = if CLEAN then (footprint(cf, size)) else (h.X * 2) * (h.Z * 2)
	return bottom < G + GROUND_SLACK and h.Y * 2 < FLAT and area > FLAT_AREA -- (a foundation, a ground floor, a porch, a lot)
end

-- Stays put: the ground's own (flat and low), under it, huge, or nothing to see.
local function fixed(cf: CFrame, size: Vector3, G: number): boolean
	return grounded(cf, size, G) or math.max(size.X, size.Y, size.Z) > HUGE
end

-- One of the things `fixed` keeps for its length alone that a car's punch can cut (the switch at
-- the top of this file, LONG_WALLS_CUT): one plain block, off the ground.
local function longThing(cf: CFrame, size: Vector3, G: number, parts: { BasePart }): boolean
	local w = parts[1]
	return LONG_WALLS_CUT
		and CLEAN
		and #parts == 1
		and w:IsA("Part")
		and w.Shape == Enum.PartType.Block
		and not grounded(cf, size, G)
end

-- One of the things `fixed` calls the ground that's no ground: low, wide furniture standing on a
-- floor, a model of `parts` parts (the mansion's dining table is 12 studs by 4 and 2.7 high; a
-- single flat part that size is a landing or a raised walk, and stays the ground). 2026-12-14:
-- nothing ever moved one, and a car that had cut its hole in the wall was through it as through
-- a ghost. With CLEAN it's a piece all the same, marked `low`: only a car's punch takes it
-- (PUNCH), so a blast, a bite and the cave-in leave it as they always have.
local function lowThing(cf: CFrame, size: Vector3, G: number, parts: number): boolean
	if not CLEAN or parts < 2 or math.max(size.X, size.Y, size.Z) > HUGE then
		return false
	end
	local h = halfOf(cf, size)
	if cf.Position.Y + h.Y < G + 0.3 then
		return false
	end
	return h.Y * 2 >= LOW.least and (footprint(cf, size)) <= LOW.most
end

local function index(b: Building)
	if b.units then
		return
	end
	local units: { Unit } = {}
	local cache: { [Instance]: string | false } = {}
	local sizes: { [Instance]: number } = {}
	local groups: { [Instance]: { parts: { BasePart }, kind: string } } = {}
	local order: { Instance } = {}
	local G = groundY()
	local top = b.model
	for _, d in top:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		-- Walk up to the building: the first ancestor with something to say decides.
		local kind = "piece"
		local key: Instance = d
		local x: Instance? = d
		local blocked = false
		while x and x ~= top do
			local v = verdict(x, cache)
			if v == "block" then
				blocked = true
				break
			elseif v == "door" then
				kind, key = "door", x
				break
			elseif v == "pane" then
				if x ~= d then
					blocked = true -- (its slivers: they go with it, below)
				else
					kind = "pane"
				end
				break
			elseif v == "camera" or v == "speaker" then
				kind = v
				-- (the piece is its model, if small, else the part)
				key = pieceModelOf(d, top, sizes) or d
				break
			end
			x = x.Parent
		end
		if blocked or (kind == "piece" and d.Transparency >= 0.98) then
			continue
		end
		if kind == "piece" then
			key = pieceModelOf(d, top, sizes) or d
		end
		local g = groups[key]
		if not g then
			g = { parts = {}, kind = kind }
			groups[key] = g
			table.insert(order, key)
		elseif kind ~= "piece" and g.kind == "piece" then
			g.kind = kind -- (a camera's head in its model: the model's a camera)
		end
		table.insert(g.parts, d)
	end
	for _, key in order do
		local g = groups[key]
		local parts = g.parts
		local cf, size, main
		if #parts == 1 then
			main = parts[1]
			cf, size = main.CFrame, main.Size
		else
			cf, size, main = boxOfParts(parts)
		end
		if key:IsA("Model") and (key :: Model).PrimaryPart and table.find(parts, (key :: Model).PrimaryPart) then
			main = (key :: Model).PrimaryPart :: BasePart
		end
		local low, long = false, false
		if g.kind == "piece" and fixed(cf, size, G) then
			if lowThing(cf, size, G, #parts) then
				low = true -- (a long low table: a car's punch takes it, and nothing else does)
			elseif longThing(cf, size, G, parts) then
				low, long = true, true -- (a long wall: a car's punch cuts it, and nothing else moves it)
			else
				continue
			end
		end
		local u: Unit = {
			parts = parts,
			main = main,
			cf = cf,
			size = size,
			kind = g.kind,
			big = math.max(size.X, size.Y, size.Z) > BIG,
			low = if low then true else nil,
			long = if long then true else nil,
			wall = if long then true else nil,
			state = "whole",
			t0 = 0,
			count = 0,
		}
		table.insert(units, u)
		for _, p in parts do
			unitOf[p] = u
		end
	end
	b.units = units
end

-- Pieces -------------------------------------------------------------------------------------------------

local function save(p: BasePart): Saved
	return {
		cf = p.CFrame,
		anchored = p.Anchored,
		collide = p.CanCollide,
		touch = p.CanTouch,
		color = p.Color,
		material = p.Material,
		transparency = p.Transparency,
		query = p.CanQuery,
	}
end

-- A lamp that comes off the house goes dark (2026-12-14, the owner: "i just see blinding lights
-- after i rammed thru a house and went in, just blinding circles of light ... maybe because the
-- light source fell on the ceiling or something"). It did: a room's ceiling light (Houses'
-- "Fixture", a neon disc with a PointLight) and the porch lamp came loose with what they hung
-- from, fell, and were left lying in the rubble as they were built, lit: a glowing disc at knee
-- height with its light beside your eyes (seen in Studio: the Fixture at y 13.3 before a car went
-- through, 4.4 after, still Neon, its PointLight still on). So every Light on a part that comes
-- off (loose, hidden or in pieces) is switched off and a Neon part is dull dark glass, both saved
-- on `u` (after save(p): the morning puts them back as they were). One hidden lit the room from
-- nowhere.
local function lightsOut(u: Unit, p: BasePart)
	if not LAMPS_OUT then
		return
	end
	for _, d in p:GetDescendants() do
		if d:IsA("Light") then
			u.lights = u.lights or {}
			local list = u.lights :: { [Light]: boolean }
			if list[d] == nil then
				list[d] = d.Enabled
			end
			d.Enabled = false
		end
	end
	if p.Material == Enum.Material.Neon then
		p.Material = Enum.Material.Glass
		p.Color = DARK
	end
end

-- Every prompt on the piece off (saved for the morning).
local function promptsOff(u: Unit, under: { Instance })
	for _, inst in under do
		for _, d in inst:GetDescendants() do
			if d:IsA("ProximityPrompt") then
				u.prompts = u.prompts or {}
				local list = u.prompts :: { [ProximityPrompt]: boolean }
				if list[d] == nil then
					list[d] = d.Enabled
				end
				d.Enabled = false
			end
		end
	end
end

-- A detail that just goes when its wall does (a knob, a thin strip of trim, a curtain).
local function vaporous(p: BasePart): boolean
	local s = p.Size
	return s.X * s.Y * s.Z < TINY or (not p.CanCollide and math.min(s.X, s.Y, s.Z) < THIN)
end

local function hideParts(u: Unit, parts: { BasePart })
	u.saved = u.saved or {}
	local saved = u.saved :: { [BasePart]: Saved }
	for _, p in parts do
		if p.Parent then
			if not saved[p] then
				saved[p] = save(p)
			end
			lightsOut(u, p)
			p.Transparency = 1
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false -- (hidden in mid-air: no ray or aim stops on it)
		end
	end
end

local function settle(u: Unit)
	if u.state ~= "loose" then
		return
	end
	for _, p in u.parts do
		if p.Parent then
			p.AssemblyLinearVelocity = Vector3.zero
			p.Anchored = true
		end
	end
	u.state = "settled"
	looseParts = math.max(0, looseParts - u.count)
	u.count = 0
	local i = table.find(loose, u)
	if i then
		table.remove(loose, i)
	end
end

-- Come down: REST_AFTER s in, and slower than `speed` (studs/s), turning slower than `spin`.
local function resting(u: Unit, now: number, speed: number, spin: number): boolean
	local m = u.main
	return now - u.t0 > REST_AFTER
		and m.AssemblyLinearVelocity.Magnitude < speed
		and m.AssemblyAngularVelocity.Magnitude < spin
end

-- Walls to pieces (WALLS_SHATTER) ---------------------------------------------------------------------------

local function rubbleFolder(): Instance
	local root = ctx and ctx.root
	local parent: Instance = if typeof(root) == "Instance" and root.Parent then root else workspace
	local f = parent:FindFirstChild("CareerRubble")
	if not f then
		f = Instance.new("Folder")
		f.Name = "CareerRubble"
		f.Parent = parent
	end
	return f
end

-- A punch's chunks' collision group (PUNCH_GROUP), made the first time it's wanted: solid to the
-- world, not to one another. nil: it couldn't be made, and they're as any chunk.
local punchGroup: string? | false = nil
local function groupOfPunch(): string?
	if punchGroup == nil then
		local ok = pcall(function()
			if not PhysicsService:IsCollisionGroupRegistered(PUNCH_GROUP) then
				PhysicsService:RegisterCollisionGroup(PUNCH_GROUP)
			end
			PhysicsService:CollisionGroupSetCollidable(PUNCH_GROUP, PUNCH_GROUP, false)
		end)
		punchGroup = if ok then PUNCH_GROUP else false
	end
	return punchGroup or nil
end

-- Every chunk gone (the morning, a new town).
local function clearRubble()
	for _, c in chunks do
		c.p:Destroy()
	end
	for _, p in rubble do
		p:Destroy()
	end
	table.clear(chunks)
	table.clear(rubble)
end

-- A chunk come down: anchored where it lies and no longer solid (nothing a fallen wall leaves
-- stands in the way). Past SHATTER.cap of them the oldest go.
local function lay(p: BasePart)
	p.AssemblyLinearVelocity = Vector3.zero
	p.AssemblyAngularVelocity = Vector3.zero
	p.Anchored = true
	p.CanCollide = false
	table.insert(rubble, p)
	while #rubble > SHATTER.cap do
		local old = table.remove(rubble, 1)
		if old then
			old:Destroy()
		end
	end
end

-- The axis (1, 2 or 3: X, Y, Z) a standing wall panel is thin along, or nil for anything else: one
-- plain block, SHATTER.thin through at the most, SHATTER.least long and high (or `least`), on its
-- edge (`lying`: or lying flat, a floor or a ceiling: the cave-in's). `stick`: or long or high
-- alone, a post, a jamb, a strip of trim (the cave-in after a car's punch).
local function panelAxis(u: Unit, alive: { BasePart }, lying: boolean?, least: number?, stick: boolean?): number?
	local w = u.main
	if u.kind ~= "piece" or #alive ~= 1 or not w:IsA("Part") or w.Shape ~= Enum.PartType.Block then
		return nil
	end
	local s = { w.Size.X, w.Size.Y, w.Size.Z }
	local thin = 1
	for i = 2, 3 do
		if s[i] < s[thin] then
			thin = i
		end
	end
	local a, b = thin % 3 + 1, (thin + 1) % 3 + 1
	local min = least or SHATTER.least
	if s[thin] > SHATTER.thin or (if stick then math.max(s[a], s[b]) < min else s[a] < min or s[b] < min) then
		return nil
	end
	local cf = w.CFrame
	local axis = if thin == 1 then cf.RightVector elseif thin == 2 then cf.UpVector else cf.LookVector
	return if lying or math.abs(axis.Y) < 0.35 then thin else nil
end

-- `w`'s stuff in the box `cf`, `size` (all of it, or a stretch of it), thin along `thin`, to
-- chunks: thrown `through` at `speed` or so, spreading from `pos`; `drop`: let fall where they
-- are instead (the cave-in's). `punch` (a car's, PUNCH): thrown in towards the car's line instead
-- of spreading from it, through whatever's next to them for PUNCH.ghost s, and dead when they
-- land. Returns the chunks.
local function crumble(
	w: BasePart,
	cf: CFrame,
	size: Vector3,
	thin: number,
	pos: Vector3,
	through: Vector3,
	speed: number,
	drop: boolean?,
	punch: boolean?
): number
	local s = { size.X, size.Y, size.Z }
	local a, b = thin % 3 + 1, (thin + 1) % 3 + 1
	local na = math.clamp(math.round(s[a] / SHATTER.cell), 1, SHATTER.most)
	local nb = math.clamp(math.round(s[b] / SHATTER.cell), 1, SHATTER.most)
	-- (A lit panel's chunks: dark glass, as lightsOut leaves the lamp that falls whole.)
	local neon = LAMPS_OUT and w.Material == Enum.Material.Neon
	local color = if neon then DARK elseif NO_CHAR[w.Material] then w.Color else w.Color:Lerp(CHAR, 0.3)
	local folder = rubbleFolder()
	local now = os.clock()
	local made = 0
	for i = 1, na do
		for j = 1, nb do
			local off, dim = { 0, 0, 0 }, { 0, 0, 0 }
			dim[thin] = s[thin]
			dim[a] = s[a] / na * 0.96
			dim[b] = s[b] / nb * 0.96
			off[a] = -s[a] / 2 + (i - 0.5) * s[a] / na
			off[b] = -s[b] / 2 + (j - 0.5) * s[b] / nb
			local c = Instance.new("Part")
			c.Name = "Rubble"
			c.Size = Vector3.new(dim[1], dim[2], dim[3])
			c.CFrame = cf * CFrame.new(off[1], off[2], off[3])
			c.Material = if neon then Enum.Material.Glass else w.Material
			c.MaterialVariant = w.MaterialVariant
			c.Color = color
			c.Transparency = w.Transparency
			c.Reflectance = w.Reflectance
			c.TopSurface = Enum.SurfaceType.Smooth
			c.BottomSurface = Enum.SurfaceType.Smooth
			c.CanTouch = false
			c.CanQuery = false -- (no aim, bullet or reach stops on rubble)
			c.Parent = folder
			pcall(function()
				c:SetNetworkOwner(nil)
			end)
			local out_ = c.Position - pos
			out_ = Vector3.new(out_.X, 0, out_.Z)
			local spread = if out_.Magnitude > 0.1 then out_.Unit * 0.3 else Vector3.zero
			if punch then
				-- (Seen in Studio: a chunk at the hole's edge caught on the ragged end of the band
				-- behind its own and stood there, the ones thrown hard came back off the wardrobe
				-- and out onto the lawn, and thrown all at once they jammed and came down in a heap
				-- on the sill.)
				local side = out_ - through * out_:Dot(through)
				spread = if side.Magnitude > 0.1 then -side.Unit * PUNCH.inward else Vector3.zero
				c.CanCollide = false
				c.CustomPhysicalProperties = PUNCH_STUFF
				local group = groupOfPunch()
				if group then
					c.CollisionGroup = group
				end
				task.delay(PUNCH.ghost, function()
					if c.Parent and not c.Anchored then
						c.CanCollide = true
					end
				end)
			end
			if drop then
				c.AssemblyLinearVelocity =
					Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-4, -1), rng:NextNumber(-3, 3))
			else
				local dir = (through + spread + Vector3.new(0, rng:NextNumber(0.1, 0.4), 0)).Unit
				c.AssemblyLinearVelocity = dir * speed * rng:NextNumber(0.75, 1.25)
			end
			c.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
				* 6
			table.insert(chunks, { p = c, t0 = now })
			made += 1
		end
	end
	return made
end

-- The wall `u` (a panel, thin along `thin`) to pieces: hidden, and its chunks thrown through to
-- the far side of it from `pos` (from `by`, struck edge on), `force` as hard as a fireball throws
-- them; `drop`: let fall where they are instead (the cave-in's). Returns the chunks.
local function shatter(u: Unit, thin: number, pos: Vector3, by: Player?, force: number, drop: boolean?): number
	local w = u.main
	local cf = w.CFrame
	local axis = if thin == 1 then cf.RightVector elseif thin == 2 then cf.UpVector else cf.LookVector
	-- (which way is through: off the side the blow came from)
	local side = (cf.Position - pos):Dot(axis)
	if math.abs(side) < 0.05 then
		local root = by and by.Character and by.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			side = (cf.Position - root.Position):Dot(axis)
		end
	end
	local through = if side < 0 then -axis else axis
	through = Vector3.new(through.X, 0, through.Z)
	through = if through.Magnitude > 0.1 then through.Unit else axis
	local made = crumble(w, cf, w.Size, thin, pos, through, SHATTER.speed + SHATTER.more * force, drop)
	hideParts(u, { w })
	u.state = "gone"
	return made
end

-- The punch (PUNCH) ------------------------------------------------------------------------------------

-- A punch's box: `cf` where the car's middle line met the wall, looking the car's way; `half` its
-- width, `lo`..`hi` its height (from cf), `deep` how far on it reaches, `speed` the car's.
type Hole = { cf: CFrame, half: number, lo: number, hi: number, deep: number, speed: number }

-- Is the box `cf`, `size` in the hole (by more than a graze)? (`over`: or this far over its top.)
local function inHole(cf: CFrame, size: Vector3, h: Hole, over: number?): boolean
	local rel = h.cf:ToObjectSpace(cf)
	local r, u, l = rel.RightVector, rel.UpVector, rel.LookVector
	local ex = (math.abs(r.X) * size.X + math.abs(u.X) * size.Y + math.abs(l.X) * size.Z) / 2
	local ey = (math.abs(r.Y) * size.X + math.abs(u.Y) * size.Y + math.abs(l.Y) * size.Z) / 2
	local ez = (math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z) / 2
	local p = rel.Position
	local g = PUNCH.graze
	return p.X - ex < h.half - g
		and p.X + ex > -h.half + g
		and p.Y - ey < h.hi + (over or 0) - g
		and p.Y + ey > h.lo + g
		and p.Z - ez < PUNCH.back - g -- (hole space: the car's way is -Z)
		and p.Z + ez > -h.deep + g
end

-- A band of wall: one plain block standing upright, thin one way across and long the other. The
-- axes it's thin and long along (1, 2 or 3: X, Y, Z), or nil for anything else.
local function bandAxes(u: Unit): (number?, number?)
	local w = u.main
	if u.kind ~= "piece" or #u.parts ~= 1 or not w:IsA("Part") or w.Shape ~= Enum.PartType.Block then
		return nil, nil
	end
	local cf = w.CFrame
	local axes = { cf.RightVector, cf.UpVector, cf.LookVector }
	local s = { w.Size.X, w.Size.Y, w.Size.Z }
	local up = 1
	for i = 2, 3 do
		if math.abs(axes[i].Y) > math.abs(axes[up].Y) then
			up = i
		end
	end
	if math.abs(axes[up].Y) < 0.95 then
		return nil, nil -- (leaning: a roof's slope, something fallen)
	end
	local thin, long = up % 3 + 1, (up + 1) % 3 + 1
	if s[thin] > s[long] then
		thin, long = long, thin
	end
	if s[thin] > (if u.wall then LONG.thin else SHATTER.thin) then
		return nil, nil
	end
	-- (Short along the wall: a bit of wall, thrown whole. But a tall one, PUNCH.post or more, is
	-- a post: a storefront's mullion, a porch's, the strip of wall by a door. Thrown whole, the
	-- mullion's 10 studs jammed upright in the hole, between the floor and the header.)
	if s[long] < 2 * PUNCH.stub and s[up] < PUNCH.post then
		return nil, nil
	end
	return thin, long
end

-- The band `u` (of `b`; thin and long along those axes) cut where the hole crosses it: that
-- stretch to pieces, thrown the car's way, and a stub left standing either side of it (a new
-- part and its own piece of the building, till the morning); over it too, where the band's a
-- tall panel that goes on PUNCH.lintel or more over the hole's top. True if it was cut.
local function cut(u: Unit, b: Building, h: Hole, thin: number, long: number): boolean
	local w = u.main
	local cf = w.CFrame
	local up = 6 - thin - long
	local axes = { cf.RightVector, cf.UpVector, cf.LookVector }
	local dims = { w.Size.X, w.Size.Y, w.Size.Z }
	local L, len = axes[long], dims[long]
	local U, tall = if axes[up].Y >= 0 then axes[up] else -axes[up], dims[up]
	-- (The stretch of it in the box: the box's four corners, seen from above, along the band.)
	local t0, t1 = math.huge, -math.huge
	for _, x in { -h.half, h.half } do
		for _, z in { -h.deep, PUNCH.back } do
			local t = (h.cf:PointToWorldSpace(Vector3.new(x, 0, z)) - cf.Position):Dot(L)
			t0, t1 = math.min(t0, t), math.max(t1, t)
		end
	end
	t0 = math.max(t0 - rng:NextNumber(0, PUNCH.ragged), -len / 2)
	t1 = math.min(t1 + rng:NextNumber(0, PUNCH.ragged), len / 2)
	-- (A graze: not cut. Of a post, half its width or more is no graze: a door's jamb, 0.49 wide,
	-- failed a flat half stud here, and was thrown whole: 7.6 studs of it, to stand in the hole.)
	if t1 - t0 < math.min(0.5, len / 2) then
		return false
	end
	if t0 + len / 2 < PUNCH.stub then
		t0 = -len / 2
	end
	if len / 2 - t1 < PUNCH.stub then
		t1 = len / 2
	end
	-- (How high the cut goes: the band's top, or the hole's where there's a lintel's worth over it.)
	local v1 = tall / 2
	local top = h.cf.Position.Y + h.hi - cf.Position.Y
	if tall / 2 - top >= PUNCH.lintel then
		v1 = top + rng:NextNumber(0, PUNCH.ragged)
	end
	table.insert(touched, u)
	promptsOff(u, { w })
	-- (The band's stuff from a0 to a1 along it and c0 to c1 up it: where, and how big.)
	local function box(a0: number, a1: number, c0: number, c1: number): (CFrame, Vector3)
		local s = table.clone(dims)
		s[long] = a1 - a0
		s[up] = c1 - c0
		return cf + L * ((a0 + a1) / 2) + U * ((c0 + c1) / 2), Vector3.new(s[1], s[2], s[3])
	end
	-- (`high`: how tall it must be, `least` if not said.)
	local function leave(a0: number, a1: number, c0: number, c1: number, least: number, high: number?)
		if a1 - a0 < least or c1 - c0 < (high or least) then
			return
		end
		local stub = w:Clone()
		for _, ch in stub:GetChildren() do
			if not (ch:IsA("Texture") or ch:IsA("Decal") or ch:IsA("SurfaceAppearance")) then
				ch:Destroy() -- (a light, a prompt, a sound: the band's own, and it's gone)
			end
		end
		local at, size = box(a0, a1, c0, c1)
		stub.Size = size
		stub.CFrame = at
		stub.Anchored = true
		stub.Parent = w.Parent
		-- (LONG_WALLS_CUT: what's left of a long wall that's still longer than HUGE is as it was:
		-- a car's punch only. Shorter, it's a piece like any other, and a band to cut still.)
		local far = u.long == true and math.max(size.X, size.Y, size.Z) > HUGE
		local su: Unit = {
			parts = { stub },
			main = stub,
			cf = at,
			size = size,
			kind = "piece",
			big = math.max(size.X, size.Y, size.Z) > BIG,
			low = if far then true else nil,
			long = if far then true else nil,
			wall = u.wall,
			state = "whole",
			t0 = 0,
			count = 0,
		}
		if b.units then
			table.insert(b.units, su)
		end
		unitOf[stub] = su
		table.insert(stubs, { p = stub, u = su, b = b })
	end
	-- (LONG_WALLS_CUT: a long wall's coping, 0.3 high, stands on either side of the gap as the
	-- wall under it does. Any other band lower than PUNCH.stub leaves nothing, as it always has.)
	local high = if u.wall then 0 else nil
	leave(-len / 2, t0, -tall / 2, tall / 2, PUNCH.stub, high)
	leave(t1, len / 2, -tall / 2, tall / 2, PUNCH.stub, high)
	leave(t0, t1, v1, tall / 2, 0.3)
	local at, size = box(t0, t1, -tall / 2, v1)
	local speed = math.max(PUNCH.least, h.speed * PUNCH.carry)
	-- (Which way: the car's, and the wall's own way in. Met aslant, the car's way alone is along
	-- the wall, and the pieces came down along its foot, half of them outside.)
	local look = h.cf.LookVector
	local inward = if axes[thin]:Dot(look) >= 0 then axes[thin] else -axes[thin]
	inward = Vector3.new(inward.X, 0, inward.Z)
	local through = look + inward
	through = if through.Magnitude > 0.1 then through.Unit else look
	crumble(w, at, size, thin, h.cf.Position, through, speed, false, true)
	hideParts(u, { w })
	u.state = "gone"
	return true
end

-- A punch's dust: a burst blown the car's way from across the hole (PUFF.gap apart at the most).
-- The server's own emitters, switched on for PUFF.time: everyone sees them (a burst by Emit is
-- only seen where it's called).
local function puff(h: Hole)
	local now = os.clock()
	if now - puffAt < PUFF.gap then
		return
	end
	puffAt = now
	for _, x in { -h.half * 0.55, 0, h.half * 0.55 } do
		local att = Instance.new("Attachment")
		att.Name = "CareerPunchDust"
		att.Parent = workspace.Terrain
		att.WorldCFrame = h.cf * CFrame.new(x, (h.lo + h.hi) / 2 - 1, 0)
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(PUFF.color)
		e.Size = NumberSequence.new(2, 5.5)
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.5, 0.6),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = NumberRange.new(0.8, 1.7)
		e.Speed = NumberRange.new(math.max(8, h.speed * 0.3), math.max(14, h.speed * 0.6))
		e.SpreadAngle = Vector2.new(50, 35)
		e.EmissionDirection = Enum.NormalId.Front -- (the hole's box looks the car's way)
		e.Drag = 2.5
		e.Acceleration = Vector3.new(0, 1.5, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-40, 40)
		e.LightInfluence = PUFF.lit
		e.Rate = PUFF.rate
		e.Parent = att
		task.delay(PUFF.time, function()
			e.Enabled = false
		end)
		task.delay(PUFF.life, function()
			att:Destroy()
		end)
	end
end

-- Every stub gone, and out of its building's pieces (the morning; `gone`: its town went with it).
local function clearStubs(gone: boolean?)
	for _, s in stubs do
		unitOf[s.p] = nil
		if not gone then
			local units = s.b.units
			local i = units and table.find(units, s.u)
			if i then
				table.remove(units, i)
			end
			s.p:Destroy()
		end
	end
	table.clear(stubs)
end

-- What `n` parts of one piece count as toward a budget (RIGID_COST).
local function costOf(n: number): number
	return if RIGID_COST > 0 then math.min(n, RIGID_COST) else n
end

-- Off it goes: from `pos` (the blast), `d` studs off, within `radius`, flung `force` as hard as a
-- fireball flings it. Returns the parts in the air. `smash` (WALLS_SHATTER): "throw", a standing
-- wall panel goes to pieces, thrown through; "drop", any panel does, let fall (the cave-in after a
-- bite); "crumble", the same and a short piece of wall too (the cave-in after a car's punch: a
-- bit of wall dropped whole stood on in the hole). Any counts as the one part it was. `fling`: how
-- it goes instead (a car's punch: the car's way, PUNCH).
local function loosen(
	u: Unit,
	pos: Vector3,
	radius: number,
	d: number,
	by: Player?,
	force: number,
	smash: string?,
	fling: Vector3?
): number
	local alive: { BasePart } = {}
	for _, p in u.parts do
		if p.Parent then
			table.insert(alive, p)
		end
	end
	local main = u.main
	if #alive == 0 or not main.Parent then
		u.state = "gone"
		return 0
	end
	if u.kind == "camera" then
		local Cameras = sibling("Cameras")
		if Cameras and typeof(Cameras.breakCamera) == "function" then
			for _, p in alive do
				if CollectionService:HasTag(p, "CareerCamera") then
					pcall(Cameras.breakCamera, p, by)
				end
			end
		end
	elseif u.kind == "speaker" then
		local Party = sibling("Party")
		if Party and typeof(Party.breakSpeaker) == "function" then
			for _, p in alive do
				if CollectionService:HasTag(p, "CareerSpeaker") then
					pcall(Party.breakSpeaker, p, by)
				end
			end
		end
	end
	table.insert(touched, u)
	promptsOff(u, alive)
	if #alive == 1 and vaporous(main) then
		hideParts(u, alive)
		u.state = "gone"
		return 0
	end
	if smash and WALLS_SHATTER then
		-- ("crumble": the cave-in after a car's punch. A short piece of wall too, PUNCH.small, and
		-- a stick that long: a window's jamb, 5 studs of it, came down on its end and stood in the
		-- hole.)
		local drop = smash ~= "throw"
		local crumbles = smash == "crumble"
		local thin = panelAxis(u, alive, drop, if crumbles then PUNCH.small else nil, crumbles)
		if thin then
			shatter(u, thin, pos, by, force, drop)
			return 1
		end
	end
	u.saved = u.saved or {}
	local saved = u.saved :: { [BasePart]: Saved }
	local welds: { Instance } = {}
	for _, p in alive do
		if not saved[p] then
			saved[p] = save(p)
		end
		lightsOut(u, p)
		p.Anchored = false
		p.CanTouch = false
		if p == main then
			p.CanCollide = true
		else
			local w = Instance.new("WeldConstraint")
			w.Name = "DemolishWeld"
			w.Part0 = main
			w.Part1 = p
			w.Parent = p
			table.insert(welds, w)
		end
		if not NO_CHAR[p.Material] and p.Transparency < 0.9 then
			p.Color = p.Color:Lerp(CHAR, rng:NextNumber(0.25, 0.5))
		end
	end
	u.welds = welds
	pcall(function()
		main:SetNetworkOwner(nil)
	end)
	-- Out from the blast and up, the small ones fastest; the close ones hardest.
	local c = u.cf.Position
	local away = c - pos
	local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.yAxis
	dir = (dir + Vector3.new(0, 0.45, 0)).Unit
	local vol = 0
	for _, p in alive do
		vol += p.Size.X * p.Size.Y * p.Size.Z
	end
	local k = 1 - math.clamp(d / math.max(radius, 1), 0, 1)
	local sizeK = math.clamp(2.4 / math.max(vol, 0.01) ^ (1 / 3), 0.22, 1.25)
	local speed = (14 + 52 * k) * sizeK * rng:NextNumber(0.8, 1.2) * force
	local spin = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
	main.AssemblyLinearVelocity = fling or dir * speed
	main.AssemblyAngularVelocity = spin * rng:NextNumber(2, 9) * sizeK * force
	u.state = "loose"
	u.t0 = os.clock()
	u.count = costOf(#alive)
	looseParts += u.count
	table.insert(loose, u)
	return #alive
end

-- A pane in range: broken (outward), and its slivers and climb prompt gone with its frame.
local function pane(u: Unit, by: Player?, pos: Vector3, loud: number): boolean
	local p = u.main
	if not p.Parent then
		u.state = "gone"
		return false
	end
	local broke = false
	if not Handling.isBroken(p) then
		local outward = p.Position - pos
		outward = if outward.Magnitude > 0.1 then outward.Unit else Vector3.yAxis
		local ok = pcall(Handling.breakWindow, p, by, outward * 40, { quiet = loud >= PANES_LOUD })
		broke = ok and Handling.isBroken(p)
	end
	if not Handling.isBroken(p) then
		return false -- (boarded, or not one of Handling's: it stays)
	end
	table.insert(touched, u)
	u.state = "gone"
	local slivers = p:FindFirstChild("CareerSlivers")
	if slivers then
		local bits = {}
		for _, s in slivers:GetDescendants() do
			if s:IsA("BasePart") then
				table.insert(bits, s)
			end
		end
		hideParts(u, bits)
	end
	promptsOff(u, { p })
	return broke
end

-- A wooden door in range off its hinges (Tools'); steel holds.
local function door(u: Unit, by: Player?, pos: Vector3): boolean
	local Tools = sibling("Tools")
	if not Tools or typeof(Tools.blowDoor) ~= "function" or not u.main.Parent then
		u.state = "gone"
		return false
	end
	local ok, went = pcall(Tools.blowDoor, u.main, by, pos)
	u.state = "gone" -- (gone or steel: either way nothing more of it here; Search.reset has it)
	return ok and went == true
end

-- Loot and rocks in range, knocked flying, nearest first (not out of a shut safe); and any further
-- off (or past LOOT_PER_BLAST) whose floor went from under it (`went`: the parts this blast tore
-- loose), let fall with it: nothing left hanging where a floor was. Not a `blast` (a bite): none
-- knocked flying, only those let fall.
local function knockLoot(pos: Vector3, radius: number, by: Player?, went: { [Instance]: boolean }, blast: boolean)
	if not blast and next(went) == nil then
		return -- (a bite that took nothing: nothing falls)
	end
	local Tools = sibling("Tools")
	local safes: { { cf: CFrame, size: Vector3 } } = {}
	if Tools and typeof(Tools.safesNear) == "function" then
		local ok, list = pcall(Tools.safesNear, pos, radius + 6)
		if ok and typeof(list) == "table" then
			for _, m in list do
				local cf, size = m:GetBoundingBox()
				table.insert(safes, { cf = cf, size = size })
			end
		end
	end
	-- (a piece that went is HUGE long at most: loot on it is no further off than that)
	local reach = if next(went) ~= nil then radius + HUGE else radius
	local near: { { obj: Instance, at: Vector3, d: number } } = {}
	for _, obj in CollectionService:GetTagged("CareerHoldable") do
		if obj:GetAttribute("HeldBy") ~= nil or not obj:IsDescendantOf(workspace) then
			continue
		end
		local at = if obj:IsA("Model") then obj:GetPivot().Position elseif obj:IsA("BasePart") then obj.Position else nil
		if not at then
			continue
		end
		local d = (at - pos).Magnitude
		if d <= reach then
			table.insert(near, { obj = obj, at = at, d = d })
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local n = 0
	for _, c in near do
		local inSafe = false
		for _, s in safes do
			if boxDist(s.cf, s.size, c.at) < 0.1 then
				inSafe = true
				break
			end
		end
		if inSafe then
			continue
		end
		local blasted = blast and c.d <= radius and n < LOOT_PER_BLAST
		if not blasted then
			-- (what it stands on: one of the parts that went?)
			table.insert(skip, c.obj)
			params.FilterDescendantsInstances = skip
			table.remove(skip)
			local hit = workspace:Raycast(c.at + Vector3.new(0, 0.5, 0), Vector3.new(0, -7, 0), params)
			if not hit or not went[hit.Instance] then
				continue
			end
		end
		local away = c.at - pos
		local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.yAxis
		local k = math.max(0, 1 - c.d / radius)
		local speed = if blasted then 16 + 34 * k else 5 -- (not blasted: only jolted off as it goes)
		local vel = (dir + Vector3.new(0, 0.6, 0)).Unit * speed * rng:NextNumber(0.8, 1.2)
		local ok, knocked = pcall(Handling.knock, c.obj, vel, by)
		if ok and knocked and blasted then
			n += 1
		end
	end
end

-- Over LOOSE_MAX in the air: the oldest go. One that's about come down is anchored where it lies;
-- one still flying is hidden (till the morning), never a wall stopped in mid-air.
local function trim()
	local now = os.clock()
	while looseParts > LOOSE_MAX and #loose > 0 do
		local u = loose[1]
		local flying = not u.main.Parent or not resting(u, now, NEAR_REST, 3)
		settle(u)
		if flying then
			hideParts(u, u.parts)
		end
	end
end

-- The cave-in ----------------------------------------------------------------------------------------------

-- Nothing under it: off the ground, and no standing part that reaches lower than it is touching it
-- (a wall under a floor, a floor under a wall, the wall beside and below a lintel). What holds: an
-- anchored part of a piece still whole, or one that's no piece at all and solid (a foundation, a
-- ground floor, a safe). Two roof planes don't hold each other up: neither reaches lower.
local function hanging(u: Unit, G: number): boolean
	local bottom = u.cf.Position.Y - halfOf(u.cf, u.size).Y
	if bottom <= G + GROUND_SLACK + 1 then
		return false -- (on the ground)
	end
	local pad = Vector3.new(CAVE.reach, CAVE.reach, CAVE.reach) * 2
	for _, p in workspace:GetPartBoundsInBox(u.cf, u.size + pad) do
		if p.Anchored then
			local o = unitOf[p]
			if o ~= u and (if o then o.state == "whole" else p.CanCollide) then
				if p.Position.Y - halfOf(p.CFrame, p.Size).Y < bottom - 0.4 then
					return false
				end
			end
		end
	end
	return true
end

-- `b`'s box to look in grown to take in (lo, hi).
local function disturbed(b: Building, lo: Vector3, hi: Vector3)
	b.lo = if b.lo then b.lo:Min(lo) else lo
	b.hi = if b.hi then b.hi:Max(hi) else hi
end

-- One look over a building: what hangs comes down. How many pieces went. Only round what last came
-- loose (b.lo, b.hi: a big landmark is over a thousand pieces, and most of them are nowhere near).
local function cavePass(b: Building, by: Player?): number
	local units = b.units
	local lo, hi = b.lo, b.hi
	if not units or not lo or not hi or not b.model.Parent then
		return 0
	end
	b.lo, b.hi = nil, nil
	local G = groundY()
	local fall: { Unit } = {}
	local parts = 0
	local more = false
	for _, u in units do
		if u.state == "whole" and u.main.Parent and not u.long then
			local c, h = u.cf.Position, halfOf(u.cf, u.size)
			if
				c.X + h.X >= lo.X
				and c.X - h.X <= hi.X
				and c.Y + h.Y >= lo.Y
				and c.Y - h.Y <= hi.Y
				and c.Z + h.Z >= lo.Z
				and c.Z - h.Z <= hi.Z
				and hanging(u, G)
			then
				if parts >= CAVE.parts then
					more = true -- (the pass after: looked at again)
					break
				end
				table.insert(fall, u)
				parts += costOf(#u.parts)
			end
		end
	end
	if #fall == 0 then
		return 0
	end
	if more then
		disturbed(b, lo, hi)
	end
	-- (Next: round what's just gone, and well above it: what stood on it.)
	for _, u in fall do
		local c, h = u.cf.Position, halfOf(u.cf, u.size)
		disturbed(b, c - h - Vector3.new(3, 3, 3), c + h + Vector3.new(3, 30, 3))
	end
	local went: { [Instance]: boolean } = {}
	local sum, loud = Vector3.zero, 0
	for _, u in fall do
		local c = u.cf.Position
		sum += c
		if u.kind == "pane" then
			pane(u, by, c + Vector3.new(0, 4, 0), PANES_LOUD) -- (quietly)
			if u.state == "whole" then
				u.state = "gone" -- (boarded: it stays as it is, and isn't asked again)
			end
		elseif u.kind == "door" then
			door(u, by, c)
		else
			-- (Dropped: pushed down from just over it, a little off its middle so it turns.)
			local over = c + Vector3.new(rng:NextNumber(-1.5, 1.5), 8, rng:NextNumber(-1.5, 1.5))
			local smash = if b.punched then "crumble" elseif b.smash then "drop" else nil
			loud += loosen(u, over, 16, 8, by, CAVE.force, smash)
			for _, p in u.parts do
				went[p] = true
			end
		end
	end
	local mid = sum / #fall
	knockLoot(mid, 0, by, went, false) -- (what stood on it falls with it)
	trim()
	if loud > 6 then
		sfx("CareerBlastDebris", mid, {
			Volume = math.clamp(0.4 + loud / 80, 0.4, 1),
			PlaybackSpeed = rng:NextNumber(0.8, 0.95),
			RollOffMinDistance = 14,
			RollOffMaxDistance = 260,
		})
	end
	return #fall
end

-- Something's come loose in `b` within `radius` of `pos`: it's looked over there for what hangs,
-- pass after pass, till nothing does or CAVE.passes are done (hit again meanwhile: counted from
-- there).
local function cave(b: Building, by: Player?, pos: Vector3, radius: number, bite: boolean, punched: boolean?)
	b.smash = bite -- (a way cut through: what comes down behind it mustn't block it. See WALLS_SHATTER)
	b.punched = punched == true -- (a car's: PUNCH)
	local r = Vector3.new(radius + 6, radius + 6, radius + 6)
	disturbed(b, pos - r, pos + r + Vector3.new(0, 30, 0))
	local running = caving[b] ~= nil
	caving[b] = CAVE.passes
	if running then
		return
	end
	task.spawn(function()
		while (caving[b] or 0) > 0 and heist() and b.model.Parent do
			task.wait(CAVE.every)
			local left = caving[b]
			if not left then
				break -- (the morning, or a new town)
			end
			caving[b] = left - 1
			local ok, n = pcall(cavePass, b, by)
			if not ok then
				warn("[Career/Demolish] a cave-in failed:", n)
				break
			elseif n == 0 then
				break
			end
		end
		caving[b] = nil
		b.lo, b.hi = nil, nil
	end)
end

-- The blast -----------------------------------------------------------------------------------------------

-- A blast at `pos` (a fireball's, a pump's), or a bite (a bolt's, the axe's): the town's buildings
-- torn loose round it. opts.radius (RADIUS), opts.cap (PER_BLAST parts), opts.force (1: how hard
-- they're flung), opts.bite (true: a bite, not a blast; see the header). Returns how many parts
-- went flying.
function Demolish.blast(pos: Vector3, by: Player?, opts: { [string]: any }?): number
	if not inited or not heist() or typeof(pos) ~= "Vector3" then
		return 0
	end
	local radius = if opts and typeof(opts.radius) == "number" then opts.radius else RADIUS
	local cap = if opts and typeof(opts.cap) == "number" then opts.cap else PER_BLAST
	local force = if opts and typeof(opts.force) == "number" then math.clamp(opts.force, 0, 2) else 1
	local bite = opts ~= nil and opts.bite == true
	local volume = if opts and typeof(opts.volume) == "number" then math.clamp(opts.volume, 0, 1) else 1
	-- (opts.punch: a car's, PUNCH. What's in its box goes, however big: a long band is cut.)
	local hole: Hole? = nil
	local punch = opts and opts.punch
	if typeof(punch) == "table" and typeof(punch.cf) == "CFrame" then
		local half = tonumber(punch.half) or 5
		-- (Met aslant, the wall runs on across the car's width: that much deeper.)
		local sq = math.clamp(tonumber(punch.square) or 1, 0.3, 1)
		hole = {
			cf = punch.cf,
			half = half,
			lo = tonumber(punch.lo) or -3,
			hi = tonumber(punch.hi) or 5,
			deep = PUNCH.deep + math.min(2 * half * math.sqrt(1 - sq * sq) / sq, PUNCH.slant),
			speed = tonumber(punch.speed) or 0,
		}
	end
	refreshList()
	local cands: { { u: Unit, d: number, b: Building } } = {}
	local hit: { Building } = {}
	for _, b in buildings do
		if b.model.Parent and boxDist(b.cf, b.size, pos) <= radius then
			table.insert(hit, b)
			index(b)
			for _, u in b.units :: { Unit } do
				if u.state == "whole" then
					local d = boxDist(u.cf, u.size, pos)
					if hole then
						-- (LONG_WALLS_CUT: a long wall's coping lies just over the hole's top, and the
						-- wall under it is cut right up to it, PUNCH.lintel: it goes with the wall.)
						if inHole(u.cf, u.size, hole, if u.wall then PUNCH.lintel + PUNCH.graze else nil) then
							table.insert(cands, { u = u, d = d, b = b })
						end
					elseif u.low then
						continue -- (the ground, to anything but a car's punch: lowThing)
					elseif d <= (if u.big then radius * BIG_REACH else radius) then
						table.insert(cands, { u = u, d = d, b = b })
					end
				end
			end
		end
	end
	table.sort(cands, function(a, b)
		return a.d < b.d
	end)
	-- (Boards nailed over an opening in range, the abandoned house's: off, with the wall they're
	-- on going or burning. Not at an axe's bite: the axe has its own way with boards.)
	if not bite or (opts and opts.boards == true) then
		local Tools = sibling("Tools")
		if Tools and typeof(Tools.blowBoards) == "function" then
			pcall(Tools.blowBoards, pos, radius, by)
		end
	end
	local n, doors, loud, smashed = 0, 0, 0, 0
	local spent = 0 -- (of `cap`: a rigid piece RIGID_COST at the most, whatever it's built of)
	local went: { [Instance]: boolean } = {} -- (every part torn loose: what loot stood on)
	for _, c in cands do
		local u = c.u
		if u.kind == "door" then
			if doors < DOORS_PER_BLAST and door(u, by, pos) then
				doors += 1
			end
		elseif u.kind == "pane" then
			if pane(u, by, pos, loud) then
				loud += 1
			end
		elseif spent < cap then
			local k
			local thin, long = nil, nil
			if hole then
				thin, long = bandAxes(u)
			end
			if hole and thin and long and cut(u, c.b, hole, thin, long) then
				k = 1 -- (a band cut: the one part it was)
			elseif u.long then
				k = 0 -- (LONG_WALLS_CUT: cut or left be, never thrown whole)
			else
				local smash = if not hole and smashed < SHATTER.walls then "throw" else nil
				-- (A punch's: the car's way and out to the side it's on, at about the car's speed.)
				local fling = nil
				if hole then
					local rel = hole.cf:PointToObjectSpace(u.cf.Position)
					local side = if math.abs(rel.X) > 0.5
						then math.sign(rel.X)
						else (if rng:NextNumber() < 0.5 then -1 else 1)
					local dir = hole.cf.LookVector + hole.cf.RightVector * side * PUNCH.aside + Vector3.new(0, 0.35, 0)
					fling = dir.Unit * math.max(PUNCH.least, hole.speed * PUNCH.carry) * rng:NextNumber(0.7, 1)
				end
				k = loosen(u, pos, radius, c.d, by, force, smash, fling)
			end
			if u.state == "gone" and k == 1 then
				smashed += 1 -- (a wall gone to pieces)
			end
			if k > 0 then
				n += k
				spent += costOf(k)
				for _, p in u.parts do
					went[p] = true
				end
			end
		end
	end
	knockLoot(pos, radius + 3, by, went, not bite) -- (a little past it, and whatever stood on what went)
	trim()
	if hole and n > 0 then
		puff(hole)
	end
	if n > 0 or doors > 0 then
		for _, b in hit do
			cave(b, by, pos, radius, bite, hole ~= nil) -- (and what that leaves hanging)
		end
	end
	if n > 0 or doors > 0 then
		blasts += 1
		-- (the house coming apart: wood splintering, and what comes down. A bite's is spaced out, and
		-- nothing comes down with it.)
		local now = os.clock()
		if not bite or now - crackAt >= BITE_CRACK then
			crackAt = now
			sfx("CareerDoorBreak", pos, {
				Volume = math.clamp(0.6 + n / 60, 0.6, 1.3) * volume,
				PlaybackSpeed = rng:NextNumber(0.78, 0.92),
				RollOffMinDistance = 14,
				RollOffMaxDistance = 320,
			})
		end
		if n > 12 and not bite then
			sfx("CareerBlastDebris", pos, {
				Volume = 0.9,
				PlaybackSpeed = rng:NextNumber(0.9, 1.05),
				RollOffMinDistance = 14,
				RollOffMaxDistance = 260,
			})
		end
	end
	return n
end

-- Hidden whole (Demolish.raze and Demolish.hide, below) ---------------------------------------------------

-- What shows on a part whatever its Transparency is (a hidden bed's textures were left hanging
-- where it had stood, and a station's sign in the air): off too, and back on in the morning.
local faces: { [Instance]: any } = {}
-- (Every part hidden as no piece's, hideLoose below: a second call leaves it be. Hidden twice, the
-- morning would put it back hidden.)
local hid: { [BasePart]: boolean } = {}
local function facesOff(parts: { BasePart })
	for _, p in parts do
		for _, d in p:GetDescendants() do
			if faces[d] ~= nil then
				continue
			elseif d:IsA("Decal") then -- (a Texture is one)
				faces[d] = d.Transparency
				d.Transparency = 1
			elseif
				d:IsA("LayerCollector")
				or d:IsA("ParticleEmitter")
				or d:IsA("Beam")
				or d:IsA("Trail")
				or d:IsA("Fire")
				or d:IsA("Smoke")
			then
				faces[d] = (d :: any).Enabled;
				(d :: any).Enabled = false
			end
		end
	end
end

local function facesOn()
	table.clear(hid)
	for d, was in faces do
		if d.Parent then
			if d:IsA("Decal") then
				d.Transparency = was
			else
				(d :: any).Enabled = was
			end
		end
	end
	table.clear(faces)
end

-- `parts` hidden where they are, as one piece that nothing else here knows of.
local function hideLoose(parts: { BasePart }, cf: CFrame, size: Vector3, under: { Instance }?): number
	if #parts == 0 and not under then
		return 0
	end
	for _, p in parts do
		hid[p] = true
	end
	local u: Unit = {
		parts = parts,
		main = parts[1],
		cf = cf,
		size = size,
		kind = "piece",
		big = false,
		state = "gone",
		t0 = 0,
		count = 0,
	}
	table.insert(touched, u)
	promptsOff(u, under or parts)
	hideParts(u, parts)
	facesOff(parts)
	return #parts
end

local function rest(b: Building): number
	local G = groundY()
	local top = b.model
	local grown: { [Instance]: boolean } = {}
	local list: { BasePart } = {}
	for _, d in top:GetDescendants() do
		-- (Seen or not: an unseen wall, a stair's guard, a lamp's unseen holder would be left
		-- in the air, solid or lit.)
		if not d:IsA("BasePart") or unitOf[d] or hid[d] then
			continue
		elseif
			d.Transparency >= 1
			and not (d.CanCollide or d.CanQuery or d.CanTouch)
			and d:FindFirstChildWhichIsA("Instance") == nil
		then
			continue -- (nothing of it to hide: a sliver of a pane broken since, hidden as it was made)
		end
		local cf, size = d.CFrame, d.Size
		local h = halfOf(cf, size)
		local bottom, high = cf.Position.Y - h.Y, cf.Position.Y + h.Y
		if high < G + 0.3 or (bottom < G + GROUND_SLACK and h.Y * 2 < FLAT and (h.X * 2) * (h.Z * 2) > FLAT_AREA) then
			continue -- (a basement's; a floor, a porch, a lot)
		end
		-- (A foundation, a tree, a hedge: by its own name or anything's over it, as index() reads them.)
		local keep = false
		local x: Instance? = d
		while x and x ~= top do
			local known = grown[x]
			if known == nil then
				known = SKIP_NAMES[x.Name] == true and x.Name ~= "Inside" and x.Name ~= "CareerSlivers"
				grown[x] = known
			end
			if known then
				keep = true
				break
			end
			x = x.Parent
		end
		if not keep then
			table.insert(list, d)
		end
	end
	-- (Every prompt in it off: there's no door left to open.)
	return hideLoose(list, b.cf, b.size, { top })
end

-- Parts that are no building's (a hedge, a field's fence, a shed out of town), hidden the same
-- way and put back with everything else. Returns how many.
function Demolish.hide(parts: { BasePart }): number
	if not inited or not heist() or typeof(parts) ~= "table" then
		return 0
	end
	local list: { BasePart } = {}
	for _, p in parts do
		if typeof(p) == "Instance" and p:IsA("BasePart") and p.Parent and not unitOf[p] and not hid[p] then
			table.insert(list, p)
		end
	end
	if #list == 0 then
		return 0
	end
	return hideLoose(list, list[1].CFrame, list[1].Size)
end

-- Career/BrawlNuke (Shared.BrawlNuke, 2026-12-17, the owner: "destroys everything in the map,
-- just obliterated"): a whole building gone, with nothing thrown. Every piece of `model` (a child
-- of Houses or Landmarks) that still stands is hidden where it is, as a piece that left the world
-- is (till the morning's clear(), or the town's rebuild), its lamps out and its prompts off: what
-- a blast could take, the low furniture only a car's punch takes, and, once those are gone, what
-- nothing here ever moves and would be left standing or hanging in the air with no house round it
-- (`rest`: a wall longer than HUGE, a safe, a window's boards, a cell). What stays is the ground's
-- own (a basement, a floor, a porch, a lot, a foundation), what grows (a yard's trees are the
-- caller's to fell), and what's already in the air or lying about: the caller throws what it
-- wants seen with blast() first. `most`: parts hidden a call at the most (call again while the
-- second number isn't 0); 0: only look it over, so the first look isn't paid for at the moment it
-- goes. Returns the parts hidden, and the pieces still standing after.
function Demolish.raze(model: Instance, most: number?): (number, number)
	if not inited or not heist() or typeof(model) ~= "Instance" or not model.Parent then
		return 0, 0
	end
	refreshList()
	for _, b in buildings do
		if b.model ~= model then
			continue
		end
		index(b)
		local cap = most or math.huge
		local n, left = 0, 0
		for _, u in b.units :: { Unit } do
			if u.state ~= "whole" then
				continue
			elseif n >= cap then
				left += 1
				continue
			end
			local alive: { BasePart } = {}
			for _, p in u.parts do
				if p.Parent then
					table.insert(alive, p)
				end
			end
			if #alive > 0 then
				if u.kind == "pane" then
					-- (What hangs on a pane and is no piece of its own, its bars and its slivers: gone
					-- with it, as they are when it's broken.)
					for _, d in u.main:GetDescendants() do
						if d:IsA("BasePart") then
							table.insert(alive, d)
							hid[d] = true -- (no piece of its own: `rest` leaves it be, as hidden once)
						end
					end
				end
				table.insert(touched, u)
				promptsOff(u, alive)
				hideParts(u, alive)
				facesOff(alive)
				n += #alive
			end
			u.state = "gone"
		end
		if left == 0 and cap > 0 then
			caving[b] = nil -- (nothing left standing to come down)
			n += rest(b)
		end
		return n, left
	end
	return 0, 0
end

-- The debris coming down ---------------------------------------------------------------------------------

local function step(dt: number)
	acc += dt
	if acc < TICK or (#loose == 0 and #chunks == 0) then
		return
	end
	acc = 0
	local now = os.clock()
	local floor = groundY() - 80
	for i = #chunks, 1, -1 do
		local c = chunks[i]
		local p, age = c.p, now - c.t0
		if not p.Parent or p.Position.Y < floor then
			p:Destroy()
			table.remove(chunks, i)
		elseif
			age > SHATTER.life
			or (
				age > SHATTER.rest
				and p.AssemblyLinearVelocity.Magnitude < REST_SPEED
				and p.AssemblyAngularVelocity.Magnitude < 1
			)
		then
			table.remove(chunks, i)
			lay(p)
		end
	end
	for i = #loose, 1, -1 do
		local u = loose[i]
		local m = u.main
		if not m.Parent then
			table.remove(loose, i)
			looseParts = math.max(0, looseParts - u.count)
			u.count = 0
			u.state = "gone"
			continue
		end
		if m.Position.Y < floor then
			-- (out of the world: gone till the morning)
			settle(u)
			hideParts(u, u.parts)
		elseif now - u.t0 > SETTLE or resting(u, now, REST_SPEED, 1) then
			settle(u)
		end
	end
end

-- Every piece back where it was, whole (the morning), and nothing left in the air.
local function restore()
	for _, u in touched do
		if u.welds then
			for _, w in u.welds do
				w:Destroy()
			end
			u.welds = nil
		end
		for p, s in u.saved or {} do
			if p.Parent then
				p.Anchored = true
				p.CFrame = s.cf
				p.Anchored = s.anchored
				p.CanCollide = s.collide
				p.CanTouch = s.touch
				p.Color = s.color
				p.Material = s.material
				p.Transparency = s.transparency
				p.CanQuery = s.query
			end
		end
		u.saved = nil
		for light, on in u.lights or {} do
			if light.Parent then
				light.Enabled = on
			end
		end
		u.lights = nil
		for prompt, on in u.prompts or {} do
			if prompt.Parent then
				prompt.Enabled = on
			end
		end
		u.prompts = nil
		u.state = "whole"
		u.count = 0
	end
	table.clear(touched)
	table.clear(loose)
	looseParts = 0
	facesOn()
	clearRubble()
	clearStubs()
end

-- Hooks ---------------------------------------------------------------------------------------------------

function Demolish.init(_game: any, out_: any?, ctx_: any?)
	if inited then
		return
	end
	inited = true
	out = out_
	ctx = ctx_
	RunService.Heartbeat:Connect(step)
end

-- A job's start: the town as built (the index is the town's: a fresh one each heist).
function Demolish.start(_out: any?)
	restore()
	listed = false
	blasts = 0
end

-- 7 AM and a session's end (twice is fine): every piece put back.
function Demolish.clear()
	table.clear(caving)
	restore()
	blasts = 0
end

function Demolish.stop()
	Demolish.clear()
end

-- A new town: the old one's index is gone with it.
function Demolish.rebuild(_out: any?)
	table.clear(touched)
	table.clear(loose)
	looseParts = 0
	table.clear(faces)
	table.clear(hid)
	clearRubble()
	clearStubs(true)
	table.clear(buildings)
	table.clear(unitOf)
	table.clear(caving)
	listed = false
end

-- Is `part` a floor: anchored, flat, wide and low (a ground floor's slab, a porch, a garage's
-- floor: what `fixed` leaves be), FLOOR_WIDE the narrow way at the least (not a long low bench);
-- or a foundation, whatever it is under the ground (a house with a basement stands on walls 9
-- studs deep), its top FLOOR_TOP over the ground at the most? (Career/Ram, with Shared.Vehicles'
-- CLEAN_BREAK: a car's never through one, it's up on it.)
function Demolish.floor(part: BasePart): boolean
	if not part.Anchored then
		return false
	end
	local G = groundY()
	local h = halfOf(part.CFrame, part.Size)
	if part.Name == "Foundation" then
		return part.Position.Y + h.Y < G + FLOOR_TOP
	end
	local area, narrow = footprint(part.CFrame, part.Size)
	return part.Position.Y - h.Y < G + GROUND_SLACK and h.Y * 2 < FLAT and area > FLAT_AREA and narrow >= FLOOR_WIDE
end

-- Is `part` a piece that's come off a building: in the air, or lying where it settled? (Career/Ram:
-- no wall to a car at any speed, and no ledge under its wheel.)
function Demolish.fallen(part: BasePart): boolean
	local u = unitOf[part]
	return u ~= nil and (u.state == "loose" or u.state == "settled")
end

-- How it stands: (in the air now, come down, pieces moved this job, buildings indexed).
function Demolish.stats(): (number, number, number, number)
	local settled, indexed = 0, 0
	for _, u in touched do
		if u.state == "settled" then
			settled += 1
		end
	end
	for _, b in buildings do
		if b.units then
			indexed += 1
		end
	end
	return looseParts, settled, #touched, indexed
end

-- Studio helpers ------------------------------------------------------------------------------------------

function Demolish.debug(d: { [string]: any })
	-- `career demolish`: a blast at the first wall in front of you (within 250 studs; yours).
	d.demolish = function(player: Player): string
		local c = player.Character
		local head = c and c:FindFirstChild("Head") :: BasePart?
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not head or not root then
			return "no character"
		end
		if not heist() then
			return "only on a job (career phase Heist)"
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local skip: { Instance } = {}
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(skip, p.Character)
			end
		end
		params.FilterDescendantsInstances = skip
		params.RespectCanCollide = true
		local look = root.CFrame.LookVector
		local hit = workspace:Raycast(head.Position, look * 250, params)
		if not hit then
			return "no wall in front of you (250 studs)"
		end
		local at = hit.Position + hit.Normal * 0.6
		Net.Event:FireAllClients("CareerBlast", at, RADIUS)
		local n = Demolish.blast(at, player)
		local inAir, settled, moved, indexed = Demolish.stats()
		return string.format(
			"%d parts loose at %s (%.0f studs off) · in the air %d as counted, come down %d, pieces moved %d, buildings indexed %d",
			n,
			hit.Instance:GetFullName():sub(-48),
			(hit.Position - head.Position).Magnitude,
			inAir,
			settled,
			moved,
			indexed
		)
	end
	-- `career debris`: how it stands · `career debris clear`: every piece put back now.
	d.debris = function(_player: Player, what: any): string
		local word = string.lower(tostring(what or ""))
		if word == "clear" then
			restore()
			return "every piece put back"
		end
		-- (`career debris "cost <n>"`: RIGID_COST for this Studio session; 0 is part by part.)
		local cost = tonumber(string.match(word, "^cost%s+(%d+)$"))
		if cost then
			if not RunService:IsStudio() then
				return "Studio only"
			end
			RIGID_COST = cost
			return string.format("a rigid piece counts as %d parts at the most (0: every part)", RIGID_COST)
		end
		local inAir, settled, moved, indexed = Demolish.stats()
		return string.format(
			"debris: %d parts in the air as counted (cap %d, a rigid piece %d at the most), %d pieces come down, %d moved this job, %d blasts · %d of %d buildings indexed · wall chunks: %d coming down, %d lying",
			inAir,
			LOOSE_MAX,
			RIGID_COST,
			settled,
			moved,
			blasts,
			indexed,
			#buildings,
			#chunks,
			#rubble
		)
	end
end

return Demolish
