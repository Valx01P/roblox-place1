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

local Carry = {}

Carry.CLICK_DROPS = true
Carry.LOB = true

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
	local up = math.clamp(math.atan2(look.Y, flat.Magnitude) + math.rad(L.Loft), math.rad(L.Low), math.rad(L.High))
	local ahead = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zero
	local dir = ahead * math.cos(up) + Vector3.yAxis * math.sin(up)
	return dir * (L.Speed[kind] or L.Speed.Prop) + own * L.Own
end

return Carry
