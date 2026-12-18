-- ModuleScript → ReplicatedStorage.Shared.CareerCarry
-- How a carried thing leaves your hands (2026-12-15): which button does what, and how hard the
-- throw is. Server Career/Handling (the throw itself) and client Career/Carry (the buttons, the
-- hint under the aim dot) both read it here.
--
-- The owner, 2026-12-15: "also when you pick up objects by click, pressing click again wont throw
-- them now, you should have to right click to throw, and the regular left click will just drop it,
-- so vice verse of what it's doing now , also the throw is too aggressive, it should be less
-- rangeed, like you're throwing a fat rock".
--
--   • CLICK_DROPS = true: the two sets of buttons change places. What picked it up puts it down
--     at your feet (the click, R2, the touch Use button, and E), and the other set throws it
--     (right-click, R, L2, the touch button that now reads "Throw").
--     false: as it was till 2026-12-15. The click / R2 / Use / E throw; right-click / R / L2 /
--     the "Put down" button set it down.
--   • LOB = true: the throw is a short, heavy lob (Lob below): slower, tipped up into a low arc,
--     hardly any spin, and it stays where it comes down instead of bouncing and rolling on.
--     false: as it was. Handling's THROW speeds along your look, a touch of lift, a hard spin.
--   Grenades, molotovs and the other thrown weapons are Career/Grenades' and Arms': not these.
--
-- The owner, 2026-12-16: "also make the throwing mechanic smoother, like it feels a little delayed
-- or not smooth, and ideally we can see the trajectory it's going to throw".
--
--   • SMOOTH = true: the thrower's own machine throws it. On the press it lets go there and then
--     (the hold off, its collisions on, the throw's velocity set) and it goes on flying on that
--     machine, which had its physics while it was held, until it lies still. No wait for the
--     server and no hand-over in the air, so it leaves the hand on the frame of the press and
--     flies in one path. The speeds are the same ones (Carry.velocity), for everyone. The server
--     still decides: it refuses what it refused, checks the start and the thrower's own velocity
--     against what it saw (Carry.Fly) and takes the thing back if it leaves the path that throw
--     allows, breaks the windows, makes the thud and its noise, counts what lies in the truck and
--     anchors it once it's still.
--     false: as it was till 2026-12-16. The press only asks; the server lets go of it, takes its
--     physics over and throws it a frame later, and the thrower sees that after the round trip.
--   • ARC = true: while something is in your hands a faint arc runs from it to where it would
--     first come down if you threw it now, with a ring there if ARC_RING is on (the grenade's
--     arc and ring, client Career/Throw, fainter). The same velocity and gravity as the throw, so it goes where the
--     line showed. Only you see it, and it's there the whole time so the throw stays one press.
--     What you hold is in the way of its own arc (it's held in the middle of the screen, and it
--     comes down just under where you look), so on your own screen it's part see-through while
--     you hold it (Arc.See; 0 there: solid, and the arc only shows round a small thing's edges).
--     false: no arc and nothing see-through, as it was till 2026-12-16.

local Carry = {}

-- The owner, 2026-12-18: "also the item throwing indicator, like the trail, it cant really reach
-- high, so if i wanted to throw a rock into a second story window i cant, update, also you dont
-- need the circle target at the end of it, the line itself is fine for when you have an item and
-- want to throw it".
--   • HIGH_THROW = true: aimed up, the lob is heaved up harder (High below): the more you look
--     up, the more of its pace upward, so a rock's line tops out about 21 studs over your hands
--     (the eaves of a two-storey house) where it topped out under 6. Only its upward pace grows,
--     so it comes down about 27 studs off at the most (15 before) and a throw aimed level or
--     down is the lob exactly as it was. The line, the thrower's machine and the server all take
--     it from Carry.velocity, so it goes where the line shows.
--     false: the lob as it was till 2026-12-18.
--   • ARC_RING = false: the line for what's in your hands ends without the ring. (A grenade's
--     own aim keeps its ring: client Career/Throw.)
--     true: the ring where it would first come down, as it was till 2026-12-18.
Carry.CLICK_DROPS = true
Carry.LOB = true
Carry.SMOOTH = true
Carry.ARC = true
Carry.HIGH_THROW = true
Carry.ARC_RING = false

-- The throw as it was till 2026-12-15 (LOB off): along your look with a touch of lift.
Carry.Flat = {
	Speed = { Rock = 80, S = 58, M = 44, L = 28, Prop = 40 }, -- studs a second, by what it is
	Lift = 0.12, -- added to your look's Y before it's made a unit again
	Own = 0.5, -- of your own velocity goes with it
}

Carry.Lob = {
	-- Studs a second it leaves your hands at, by what it is (Handling's kinds: a rock, loot by
	-- its Size, a loose prop). Before: Rock 80, S 58, M 44, L 28, Prop 40, nearly flat.
	Speed = { Rock = 54, S = 46, M = 40, L = 27, Prop = 38 },
	Loft = 20, -- degrees over where you look: the arc
	Low = -60, -- the steepest it's thrown down and up, degrees from level
	High = 62,
	Own = 0.5, -- of your own velocity goes with it (as before)
	Spin = 0.2, -- of the old tumble (6 rad/s about each axis at most; heavy things a fifth of that again)
	-- Coming down: the first thing it strikes (the ground, a wall, a truck's floor) takes most of
	-- its pace, so it thuds and stays within a stride of there.
	Hit = 9, -- studs/s its velocity changes by in one frame, gravity aside: it struck something
	Keep = 0.22, -- of its speed along the ground it keeps then
	Hop = 0.15, -- of its bounce upward
	Roll = 0.25, -- of its spin
}

-- HIGH_THROW: how much harder a lob goes up when it's aimed up.
Carry.High = {
	From = 5, -- degrees your look is over level where it starts to count
	Full = 35, -- and where it counts in full (a second-storey window from the yard)
	-- × its upward pace at Full, by what it is. A rock and small loot reach a second storey's
	-- windows; a heavy thing is still a heavy thing.
	Up = { Rock = 1.9, S = 1.9, M = 1.6, L = 1.3, Prop = 1.6 },
}

-- CLICK_DROPS: a thing put down (let go where it's held, not thrown) never moves faster than
-- this till it lies still. Let go on a slope it slid back under its holder's feet and was shot
-- out from under them: measured on the truck's ramp, 2026-12-15, 125 studs/s and 70 studs off.
Carry.Set = {
	Flat = 8, -- studs/s along the ground, at the most
	Up = 6, -- studs/s upward, at the most (falling is its own business)
}

-- The velocity a `kind` of thing leaves the hands with, thrown along `look` (a unit vector) by
-- someone moving at `own`.
function Carry.lob(kind: string, look: Vector3, own: Vector3): Vector3
	local L = Carry.Lob
	local flat = Vector3.new(look.X, 0, look.Z)
	local pitch = math.atan2(look.Y, flat.Magnitude)
	local up = math.clamp(pitch + math.rad(L.Loft), math.rad(L.Low), math.rad(L.High))
	local ahead = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zero
	local rise = math.sin(up)
	if Carry.HIGH_THROW and rise > 0 then
		local H = Carry.High
		local k = math.clamp((math.deg(pitch) - H.From) / (H.Full - H.From), 0, 1)
		rise *= 1 + ((H.Up[kind] or H.Up.Prop) - 1) * k
	end
	local dir = ahead * math.cos(up) + Vector3.yAxis * rise
	return dir * (L.Speed[kind] or L.Speed.Prop) + own * L.Own
end

-- The same for whichever throw is on (LOB, or the one before it): what the server throws it at,
-- what the thrower's own machine throws it at (SMOOTH) and what the arc is drawn from (ARC).
function Carry.velocity(kind: string, look: Vector3, own: Vector3): Vector3
	if Carry.LOB then
		return Carry.lob(kind, look, own)
	end
	local F = Carry.Flat
	return (look + Vector3.new(0, F.Lift, 0)).Unit * (F.Speed[kind] or F.Speed.Prop) + own * F.Own
end

-- How it tumbles as it leaves (radians a second about each axis; `r` picks it).
function Carry.spin(kind: string, r: Random): Vector3
	local spin = Vector3.new(r:NextNumber(-6, 6), r:NextNumber(-6, 6), r:NextNumber(-6, 6))
	if Carry.LOB then
		spin *= Carry.Lob.Spin
	end
	return if kind == "L" then spin * 0.2 else spin
end

-- Has a lobbed thing just struck something: its velocity (`last` a frame ago, `vel` now, `dt`
-- seconds on) changed by more in that frame than falling changes it, and against the way it was
-- going (so never the throw's own start)?
function Carry.struck(last: Vector3, vel: Vector3, dt: number): boolean
	local change = vel - last + Vector3.new(0, workspace.Gravity * dt, 0)
	return change.Magnitude > Carry.Lob.Hit and change:Dot(last) < 0
end

-- What a lob keeps of `vel` once it has struck something: it comes down and stays.
function Carry.land(vel: Vector3): Vector3
	local L = Carry.Lob
	return Vector3.new(vel.X * L.Keep, if vel.Y > 0 then vel.Y * L.Hop else vel.Y, vel.Z * L.Keep)
end

-- A thing in the air, on whichever machine has its physics (server Career/Handling's step, and
-- with SMOOTH the thrower's client Career/Carry): the same numbers on both.
Carry.Air = {
	Break = 20, -- studs/s: going this fast through a whole pane it breaks it
	Through = 0.75, -- of its velocity it keeps going through the glass
	Ahead = 30, -- its speed over this is how many studs ahead a pane is looked for (3 at the most)
	Wait = 0.1, -- seconds after the throw before a strike counts
	Drop = 14, -- studs/s its speed falls by in a frame: it struck something (the lob has its own, Lob.Hit)
	Hits = 3, -- thuds a throw makes, at the most
}

-- SMOOTH: what the server lets the thrower's own machine do, and for how long.
Carry.Fly = {
	Held = 0.15, -- seconds in your hands before your machine may throw it (its physics is yours by then)
	Reach = 9, -- studs from your head its start may be (what the server always allowed a throw's start)
	OwnMax = 160, -- studs/s: nobody moves faster; a thrower who says so isn't believed
	-- Your own velocity at the press, as your machine gives it. The server sees you a moment
	-- late, so it needn't be one it has seen, only one you could have had:
	OwnSlack = 14, -- studs/s between it and one the server saw (along the ground; and over what it saw up and down)
	OwnRun = 24, -- studs/s along the ground anyone may be going unseen (Config.RunSpeed and a little)
	OwnFall = 80, -- studs/s faster downward than the server saw (0.4 s of falling)
	Jump = 4.5, -- studs everyone jumps (client Controls); the spring heels' and the nitrogen's count over it
	Back = 24, -- frames of your velocity the server keeps to look for it in
	Lead = 0.3, -- seconds the thing may be ahead of the server's clock (lag)
	Room = 5, -- studs it may be off the path its throw allows
	Past = 10, -- studs on from where that throw would first strike something that it may come to lie (and aside)
	PastFlat = 4, -- × that for the throw as it was before the lob (LOB off): it bounces on
	Max = 5, -- seconds at the most on the thrower's machine; then the server's, wherever it is
	Glass = 1.2, -- seconds a pane it went through on your screen stays open there, unbroken by the server
	Strike = 0.6, -- of its throw's pace it's taken to touch someone at (what the server's own throw read there)
	Panes = 160, -- studs round the throw that whole panes are looked for in
}

-- ARC: how the line is traced. Its look is the grenade's (client Career/Throw), fainter.
Carry.Arc = {
	Step = 1 / 30, -- seconds between two points of it
	Time = 2.5, -- seconds of flight it's traced for, at the most
	Faint = 0.1, -- added to the grenade arc's transparency
	See = 0.5, -- how see-through what you hold is on your own screen, so the arc shows through it (0: solid)
}

-- Where a throw goes: the thing's box (`size`, turned as `rot`) leaves `from` at `vel` under the
-- world's gravity. Its middle's path, a point each Arc.Step, up to the first thing it would touch
-- or Arc.Time (the points into `into`, if given). `params`: what's looked past (the thing, its
-- thrower). `through(part, speed)`: what it keeps of its pace going through `part` (a whole pane
-- it's fast enough to break: Air.Through), nil: that stops it. What it goes through is added to
-- `params`' filter: set that afresh before the next path.
-- Returns its middle as it touches (or where the path ends), what it touched there (nil:
-- nothing), and how high its middle got. The arc is drawn from this (client Career/Carry) and
-- the server takes how far a throw may carry from it (Career/Handling).
function Carry.path(
	from: Vector3,
	rot: CFrame,
	size: Vector3,
	vel: Vector3,
	params: RaycastParams,
	through: (BasePart, number) -> number?,
	into: { Vector3 }?
): (Vector3, RaycastResult?, number)
	local R = Carry.Arc
	local g = Vector3.new(0, -workspace.Gravity, 0)
	local pos, top = from, from.Y
	if into then
		table.insert(into, pos)
	end
	local t, passed = 0, 0
	while t < R.Time do
		local nextVel = vel + g * R.Step
		local d = (vel + nextVel) * 0.5 * R.Step
		-- (its own box along the step, and its middle's line: a box that starts in something
		-- misses that thing)
		local box = workspace:Blockcast(CFrame.new(pos) * rot, size, d, params)
		local ray = workspace:Raycast(pos, d, params)
		local hit = if box and ray then (if ray.Distance < box.Distance then ray else box) else box or ray
		if hit then
			local part = hit.Instance
			local keep = if passed < 40 and part:IsA("BasePart") then through(part, vel.Magnitude) else nil
			if keep then
				passed += 1
				params:AddToFilter(part)
				vel *= keep
				continue
			end
			local mid = if hit == ray then hit.Position else pos + d.Unit * hit.Distance
			if into then
				table.insert(into, mid)
			end
			return mid, hit, math.max(top, mid.Y)
		end
		pos += d
		vel = nextVel
		top = math.max(top, pos.Y)
		if into then
			table.insert(into, pos)
		end
		t += R.Step
	end
	return pos, nil, top
end

return Carry
