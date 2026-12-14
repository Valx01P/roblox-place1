-- ModuleScript → ServerScriptService.Server.Clearance
-- Walkers keep their bodies out of walls (server/Minions, server/Monster). 2026-12-14, the owner:
-- "also i can see monsters and their arms clipping through houses while they see me, not good".
--
-- Why they did. An enemy's body collides at its root and its torso only (server/EnemyRig gives it a
-- root narrower than its shoulders, and its Humanoid adds the torso); its arms, legs and head
-- collide with nothing. Walking, they reach 2 to 6 studs from the root's middle (measured live: a
-- cave creep 1.9 to a side and 2.8 ahead, a hall creep 2.1 and 3.75, the big one 6 and 5.2), and
-- in its attack the arms are thrown out half as far again and more (a cave creep 4.5 to a side, a
-- hall creep 6.4). A house's wall is 0.8 thick. So one that walked up to a wall, at a noise or a
-- lure from indoors, on a wander, toward someone it had no way to, or that bit someone stood by
-- one, had its root on the siding and its hands a stud and more into the room.
--
-- The rule. Every walker has a body: how far it reaches to each side, ahead and behind
-- (Clearance.body, from the model's Reach* attributes: EnemyRig's and TeacherRig's own measures).
-- Once a step, after whatever walks it has had its say, Clearance.govern looks at the walls round
-- it (one box query, and only within reach of a building: Clearance.set's zones) and corrects the
-- Humanoid's walk:
--   a wall across its way (what its root would walk into, straight on or at a slant): its body's
--     box, turned as it's turned, comes no nearer the wall's than PAD. It loses the part of its
--     walk that goes into the wall and keeps the rest (it slides along), and backs off what it's
--     over by. At a run it brakes early (LOOK seconds of its speed).
--   a wall alongside, or a wall's end beside its way (a doorway's jamb), nearer than its reach to
--     that side: it's pushed off to that distance, and walks on. One each side (a doorway, a
--     passage) and it keeps to the middle and goes through: nothing that could get somewhere
--     before is stopped getting there.
--   pushed, it walks off; over by more than half a stud (shoved there by the rest of a pack, stood
--     on one of them, knocked there), its body is moved off as well.
-- "Its way" is as wide as what collides (its root): what's narrower than its shoulders it still
-- walks through, as it always could, shoulders brushing the frame. Everything else stops short.
-- A post (a porch's, narrower than MIN_SPAN both ways) isn't a wall: it walks past those as
-- before. No casts per limb and none per frame: one overlap query a walker a step (ten a second),
-- none at all out in the open.
--
-- The lunge. A bite's animation throws the arms out further than any walk does, and a body kept
-- that far off every wall all the time couldn't get at anyone stood in a room's corner. So a body
-- has two reaches, its walk's and its lunge's (Lunge* attributes), and a bite asks first how much
-- of the lunge fits where it stands (Clearance.lunge, 0..1: against each wall near, the share at
-- which the body's box, grown from the walk's toward the lunge's, would touch it). The animation
-- plays at that weight (EnemyRig; under LUNGE_MIN it doesn't play at all, and the bite still
-- lands), and while it plays the body is governed at that reach, so it doesn't walk the arms into
-- the wall mid-swing.
--
--   Clearance.ON                          the switch (false: as it was until 2026-12-14). Studio:
--                                         GigglesDebug walls [on|off] flips it in a running game
--   Clearance.set(walls, zones)           a night's walls: instances whose solid descendants are
--                                         walls, and flat boxes { x0, x1, z0, z1 } round them
--   Clearance.clear()                     none (the night's over)
--   Clearance.active() -> boolean
--   Clearance.body(model) -> Body?        its reach (cached; nil without a root and a Humanoid)
--   Clearance.govern(model, humanoid, root, body, lunge?) -> string?   "stop" | "slide" | "push" |
--                                         nil. `lunge`: the share of its lunge it's swinging at
--   Clearance.lunge(root, body) -> number   0..1: how much of its lunge fits where it stands
--   Clearance.blocked(a, b) -> boolean    a wall between two points (one ray, the walls only): no
--                                         bite, no grab and no reaching pose through one
--   Clearance.room(feet, radius, tall) -> boolean   no wall within `radius` of someone stood there
--   Clearance.gap(model) -> number?       debug: studs from its root to the nearest wall counted

local Clearance = {}

Clearance.ON = true
Clearance.LUNGE_MIN = 0.3 -- less of a lunge than this fits: it isn't played at all

local PAD = 0.35 -- studs of air past its reach
local LOOK = 0.2 -- seconds of its own speed it brakes ahead of...
local LEAD_MAX = 6 -- ...up to this many studs
local HOLD = 0.5 -- (stood at a wall: no step toward it inside this much more)
local STEP = 1.7 -- nothing that tops out this low above its feet is a wall (a step, a porch, a slab)
local HEAD = 0.8 -- its top this much: it passes under a lintel
local CORE_PAD = 0.3 -- "straight ahead": its root's half width and this
local MIN_SPAN = 1 -- narrower than this both ways across the floor: a post, not a wall
local MAX_PARTS = 48
local BACK_OFF = 1 -- a push's walk goes this far past where it clears (the next step takes it back)
local PUSH_SPEED = 7 -- stood still (held, staring), it still steps clear at this
-- Over by more than NUDGE, walking off isn't doing it (shoved there by the rest of a pack, stood on
-- one of them, knocked there): its body is moved off as well, NUDGE_MAX studs a step at most.
local NUDGE = 0.5
local NUDGE_MAX = 1

export type Body = {
	side: number,
	ahead: number,
	behind: number,
	lungeSide: number, -- (a bite's: never under its walk's)
	lungeAhead: number,
	core: number,
	foot: number, -- its root's middle above its feet
	low: number, -- a wall counts between these heights above its feet
	high: number,
	far: number, -- its longest reach, and the air past it
	farLunge: number, -- ...lunging
}
type Zone = { x0: number, x1: number, z0: number, z1: number }

local zones: { Zone } = {}
local wallCount = 0
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.RespectCanCollide = true
overlap.MaxParts = MAX_PARTS
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include
ray.RespectCanCollide = true
ray.IgnoreWater = true
local bodies: { [Model]: Body } = setmetatable({}, { __mode = "k" }) :: any

local SIGNS = {
	Vector3.new(-1, -1, -1),
	Vector3.new(-1, -1, 1),
	Vector3.new(-1, 1, -1),
	Vector3.new(-1, 1, 1),
	Vector3.new(1, -1, -1),
	Vector3.new(1, -1, 1),
	Vector3.new(1, 1, -1),
	Vector3.new(1, 1, 1),
}

function Clearance.set(walls: { Instance }, list: { Zone })
	overlap.FilterDescendantsInstances = walls
	ray.FilterDescendantsInstances = walls
	wallCount = #walls
	zones = list
end

function Clearance.clear()
	Clearance.set({}, {})
end

function Clearance.active(): boolean
	return Clearance.ON and wallCount > 0
end

local function inZone(x: number, z: number, pad: number): boolean
	for _, zn in zones do
		if x > zn.x0 - pad and x < zn.x1 + pad and z > zn.z0 - pad and z < zn.z1 + pad then
			return true
		end
	end
	return false
end

-- A body nobody measured (a stand-in, a night's own primitive): as it stands. A rigged one stands
-- with its arms straight out until it's animated, so its span is all that says anything.
local function measure(model: Model, root: BasePart, foot: number): (number, number, number, number)
	local span, fwd, back, top = 0, 0, 0, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root and part.Transparency < 1 then
			local half = part.Size / 2
			for _, k in SIGNS do
				local l = root.CFrame:PointToObjectSpace(part.CFrame * (half * k))
				span = math.max(span, math.abs(l.X))
				fwd = math.max(fwd, -l.Z)
				back = math.max(back, l.Z)
				top = math.max(top, l.Y + foot)
			end
		end
	end
	if model:GetAttribute("AnimRig") == "Enemy" then
		return span * 0.75, math.max(fwd, span * 0.8), math.max(back, span * 0.5), top
	end
	return span, fwd, back, top
end

function Clearance.body(model: Model): Body?
	local b = bodies[model]
	if b then
		return b
	end
	local root = model.PrimaryPart
	local h = model:FindFirstChildOfClass("Humanoid")
	if not root or not h then
		return nil
	end
	local foot = root.Size.Y / 2 + h.HipHeight + (if h.RigType == Enum.HumanoidRigType.R6 then 2 else 0)
	local side = model:GetAttribute("ReachSide")
	local ahead = model:GetAttribute("ReachAhead")
	local behind = model:GetAttribute("ReachBehind")
	local tall = model:GetAttribute("ReachTall")
	if type(side) ~= "number" or type(ahead) ~= "number" or type(behind) ~= "number" or type(tall) ~= "number" then
		side, ahead, behind, tall = measure(model, root, foot)
	end
	local s, a, k, t = side :: number, ahead :: number, behind :: number, math.max(tall :: number, 1)
	local core = root.Size.X / 2 + CORE_PAD
	s, a, k = math.max(s, core), math.max(a, root.Size.Z / 2), math.max(k, root.Size.Z / 2)
	local ls, la = model:GetAttribute("LungeSide"), model:GetAttribute("LungeAhead")
	local lungeSide = math.max(s, if type(ls) == "number" then ls else 0)
	local lungeAhead = math.max(a, if type(la) == "number" then la else 0)
	b = {
		side = s,
		ahead = a,
		behind = k,
		lungeSide = lungeSide,
		lungeAhead = lungeAhead,
		core = core,
		foot = foot,
		low = math.min(STEP, t * 0.4),
		high = math.max(t - HEAD, t * 0.6),
		far = math.max(s, a, k) + PAD,
		farLunge = math.max(lungeSide, lungeAhead, k) + PAD,
	}
	bodies[model] = b
	return b
end

local function flag(model: Model, on: boolean)
	if (model:GetAttribute("NearWall") == true) ~= on then
		model:SetAttribute("NearWall", if on then true else nil)
	end
end

-- The walls round `pos` between heights lo and hi, each as its nearest point across the floor, in
-- the walker's own frame (ahead, to its right): fn(ahead, right).
local found: { BasePart } = {}
local function around(pos: Vector3, reach: number, lo: number, hi: number): { BasePart }
	table.clear(found)
	local parts = workspace:GetPartBoundsInBox(
		CFrame.new(pos.X, (lo + hi) / 2, pos.Z),
		Vector3.new(reach * 2, math.max(hi - lo, 0.5), reach * 2),
		overlap
	)
	for _, part in parts do
		local cf = part.CFrame
		local half = part.Size / 2
		local rt, up, lk = cf.RightVector, cf.UpVector, cf.LookVector
		local ext = math.abs(rt.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(lk.Y) * half.Z
		local y = cf.Y
		if y + ext >= lo and y - ext <= hi then
			local spanX = math.abs(rt.X) * half.X + math.abs(up.X) * half.Y + math.abs(lk.X) * half.Z
			local spanZ = math.abs(rt.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(lk.Z) * half.Z
			if spanX * 2 >= MIN_SPAN or spanZ * 2 >= MIN_SPAN then
				table.insert(found, part)
			end
		end
	end
	return found
end

-- The nearest point of `part` to `pos`, across the floor, as an offset from it (nil: `pos` is in
-- its box, under an eave's wedge say: no telling which way is out).
local function nearest(part: BasePart, pos: Vector3): (number?, number?)
	local cf = part.CFrame
	local half = part.Size / 2
	local l = cf:PointToObjectSpace(pos)
	local q = cf:PointToWorldSpace(
		Vector3.new(
			math.clamp(l.X, -half.X, half.X),
			math.clamp(l.Y, -half.Y, half.Y),
			math.clamp(l.Z, -half.Z, half.Z)
		)
	)
	local ox, oz = q.X - pos.X, q.Z - pos.Z
	if ox * ox + oz * oz < 0.01 then
		return nil, nil
	end
	return ox, oz
end

-- A wall's footprint across the floor: its middle, one of its two flat axes, and its half lengths
-- along that and across it. (Stood on end or lying down as well; one that leans, a roof's wedge, by
-- its bounding box.)
local function footprint(part: BasePart): (number, number, number, number, number, number)
	local cf = part.CFrame
	local half = part.Size / 2
	local rt, up, lk = cf.RightVector, cf.UpVector, cf.LookVector
	local ax, az, ha, hb
	if math.abs(up.Y) > 0.98 then
		ax, az, ha, hb = rt.X, rt.Z, half.X, half.Z
	elseif math.abs(rt.Y) > 0.98 then
		ax, az, ha, hb = up.X, up.Z, half.Y, half.Z
	elseif math.abs(lk.Y) > 0.98 then
		ax, az, ha, hb = rt.X, rt.Z, half.X, half.Y
	else
		return cf.X,
			cf.Z,
			1,
			0,
			math.abs(rt.X) * half.X + math.abs(up.X) * half.Y + math.abs(lk.X) * half.Z,
			math.abs(rt.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(lk.Z) * half.Z
	end
	local l = math.sqrt(ax * ax + az * az)
	return cf.X, cf.Z, ax / l, az / l, ha, hb
end

-- The part of an edge (f, r) -> (f, r) between f0 and f1 ahead: the least and the most of its r
-- (nil: none of it is).
local function span(fa: number, ra: number, fb: number, rb: number, f0: number, f1: number): (number?, number?)
	if (fa < f0 and fb < f0) or (fa > f1 and fb > f1) then
		return nil, nil
	end
	local df = fb - fa
	if math.abs(df) < 1e-4 then
		return math.min(ra, rb), math.max(ra, rb)
	end
	local t0 = math.clamp((f0 - fa) / df, 0, 1)
	local t1 = math.clamp((f1 - fa) / df, 0, 1)
	local r0, r1 = ra + (rb - ra) * t0, ra + (rb - ra) * t1
	return math.min(r0, r1), math.max(r0, r1)
end

function Clearance.govern(model: Model, humanoid: Humanoid, root: BasePart, body: Body, lunge: number?): string?
	if not Clearance.ON or wallCount == 0 then
		return nil
	end
	local pos = root.Position
	local px, pz = pos.X, pos.Z
	local vel = root.AssemblyLinearVelocity
	local vx, vz = vel.X, vel.Z
	local lead = math.min(math.sqrt(vx * vx + vz * vz) * LOOK, LEAD_MAX)
	local share = if lunge then math.clamp(lunge, 0, 1) else 0
	local side = body.side + (body.lungeSide - body.side) * share
	local ahead = body.ahead + (body.lungeAhead - body.ahead) * share
	local behind = body.behind
	-- (It looks as far as its lunge goes whatever it's doing: NearWall, below, is what keeps a
	-- stood one from throwing its arms out to look about beside a wall.)
	local reach = body.farLunge + lead + HOLD
	if not inZone(px, pz, reach) then
		flag(model, false)
		return nil
	end
	local feet = pos.Y - body.foot
	local walls = around(pos, reach, feet + body.low, feet + body.high)
	if #walls == 0 then
		flag(model, false)
		return nil
	end
	flag(model, true)
	-- Its own frame: ahead (f) and to its right (r).
	local look = root.CFrame.LookVector
	local lx, lz = look.X, look.Z
	local ll = math.sqrt(lx * lx + lz * lz)
	if ll < 0.05 then
		return nil
	end
	lx, lz = lx / ll, lz / ll
	local rx, rz = -lz, lx
	local vf, vr = vx * lx + vz * lz, vx * rx + vz * rz
	local leadF = math.max(math.clamp(vf * LOOK, 0, LEAD_MAX), HOLD)
	local leadB = math.max(math.clamp(-vf * LOOK, 0, LEAD_MAX), HOLD)
	local leadR = math.max(math.clamp(vr * LOOK, 0, LEAD_MAX), HOLD)
	local leadL = math.max(math.clamp(-vr * LOOK, 0, LEAD_MAX), HOLD)
	local far = math.max(lead, HOLD)
	local core = body.core
	-- (Its box's middle and half length, ahead; the strip its root walks, as far as it looks.)
	local mid, len = (ahead - behind) / 2, (ahead + behind) / 2
	local f0, f1 = -behind - PAD - leadB, ahead + PAD + leadF
	local midC, lenC = (f0 + f1) / 2, (f1 - f0) / 2
	-- Where it was going, in its own frame.
	local goal = humanoid.WalkToPoint
	local wx, wz = goal.X - px, goal.Z - pz
	local wl = math.sqrt(wx * wx + wz * wz)
	local df, dr = 0, 0
	if wl > 0.4 then
		df, dr = (wx * lx + wz * lz) / wl, (wx * rx + wz * rz) / wl
	end
	local cut = false
	local goF, goB, goR, goL = 0, 0, 0, 0 -- (studs it's to move that way, to be clear)
	for _, part in walls do
		local cx, cz, ax, az, ha, hb = footprint(part)
		local ox, oz = cx - px, cz - pz
		-- The wall in its frame: its middle (cF, cR), its axis a = (aF, aR) and b = (-aR, aF).
		local cF, cR = ox * lx + oz * lz, ox * rx + oz * rz
		local aF, aR = ax * lx + az * lz, ax * rx + az * rz
		local ca, cb = cF * aF + cR * aR, cR * aF - cF * aR
		-- (Stood in its footprint, under an eave's wedge say: no telling which way is out.)
		if math.abs(ca) <= ha and math.abs(cb) <= hb then
			continue
		end
		local absF, absR = math.abs(aF), math.abs(aR)
		local ef, er = absF * ha + absR * hb, absR * ha + absF * hb
		-- How far its box is from the wall's, and which way the wall is (n): the widest gap over
		-- the two boxes' four axes.
		local g, nF, nR = cF - ef - ahead, 1, 0
		local v = -behind - (cF + ef)
		if v > g then
			g, nF, nR = v, -1, 0
		end
		v = cR - er - side
		if v > g then
			g, nF, nR = v, 0, 1
		end
		v = -side - (cR + er)
		if v > g then
			g, nF, nR = v, 0, -1
		end
		local ma, ra = mid * aF, len * absF + side * absR
		v = ca - ha - (ma + ra)
		if v > g then
			g, nF, nR = v, aF, aR
		end
		v = ma - ra - (ca + ha)
		if v > g then
			g, nF, nR = v, -aF, -aR
		end
		local mb, rb = -mid * aR, len * absR + side * absF
		v = cb - hb - (mb + rb)
		if v > g then
			g, nF, nR = v, -aR, aF
		end
		v = mb - rb - (cb + hb)
		if v > g then
			g, nF, nR = v, aR, -aF
		end
		g -= PAD
		if g >= far then
			continue
		end
		-- Does it cross where its root is walking (the strip as wide as what collides)?
		local crosses = cF - ef < f1 and cF + ef > f0 and cR - er < core and cR + er > -core
		if crosses then
			crosses = math.abs(ca - midC * aF) < ha + lenC * absF + core * absR
				and math.abs(cb + midC * aR) < hb + lenC * absR + core * absF
		end
		if crosses then
			-- In its way: no nearer that way, and off it by what it's over.
			local vn = vf * nF + vr * nR
			if g < math.max(math.clamp(vn * LOOK, 0, LEAD_MAX), HOLD) then
				local dot = df * nF + dr * nR
				if dot > 0 then
					df -= dot * nF
					dr -= dot * nR
					cut = true
				end
			end
			if g < 0 then
				local uF, uR = nF * g, nR * g
				if uF > 0 then
					goF = math.max(goF, uF)
				else
					goB = math.max(goB, -uF)
				end
				if uR > 0 then
					goR = math.max(goR, uR)
				else
					goL = math.max(goL, -uR)
				end
			end
		else
			-- Beside it (a wall alongside, a doorway's jamb, a wall's end): what of it is level
			-- with the body, and how near that comes to its side.
			local sF, sR = aF * ha, aR * ha
			local tF, tR = -aR * hb, aF * hb
			local f1c, r1c = cF + sF + tF, cR + sR + tR
			local f2c, r2c = cF + sF - tF, cR + sR - tR
			local f3c, r3c = cF - sF - tF, cR - sR - tR
			local f4c, r4c = cF - sF + tF, cR - sR + tR
			local lo, hi = math.huge, -math.huge
			local l1, h1 = span(f1c, r1c, f2c, r2c, f0, f1)
			if l1 and h1 then
				lo, hi = math.min(lo, l1), math.max(hi, h1)
			end
			l1, h1 = span(f2c, r2c, f3c, r3c, f0, f1)
			if l1 and h1 then
				lo, hi = math.min(lo, l1), math.max(hi, h1)
			end
			l1, h1 = span(f3c, r3c, f4c, r4c, f0, f1)
			if l1 and h1 then
				lo, hi = math.min(lo, l1), math.max(hi, h1)
			end
			l1, h1 = span(f4c, r4c, f1c, r1c, f0, f1)
			if l1 and h1 then
				lo, hi = math.min(lo, l1), math.max(hi, h1)
			end
			if lo > 0 and lo < math.huge then
				local gap = lo - side - PAD
				if gap < leadR and dr > 0 then
					dr, cut = 0, true
				end
				goL = math.max(goL, -gap)
			elseif hi < 0 then
				local gap = -hi - side - PAD
				if gap < leadL and dr < 0 then
					dr, cut = 0, true
				end
				goR = math.max(goR, -gap)
			end
		end
	end
	-- Off what it's too near: all the way from one wall, to the middle between two.
	local mf = if goF > 0 and goB > 0 then (goF - goB) / 2 else goF - goB
	local mr = if goR > 0 and goL > 0 then (goR - goL) / 2 else goR - goL
	local pushing = math.abs(mf) > 0.05 or math.abs(mr) > 0.05
	if not cut and not pushing then
		return nil
	end
	local step = if wl > 0.4 then math.min(wl, 5) else 0
	local tx = px + (lx * df + rx * dr) * step
	local tz = pz + (lz * df + rz * dr) * step
	if pushing then
		local ml = math.sqrt(mf * mf + mr * mr)
		local k = (ml + BACK_OFF) / ml
		tx += (lx * mf + rx * mr) * k
		tz += (lz * mf + rz * mr) * k
		if humanoid.WalkSpeed < PUSH_SPEED then
			humanoid.WalkSpeed = PUSH_SPEED
		end
		if ml > NUDGE then
			local by = math.min(ml - NUDGE / 2, NUDGE_MAX) / ml
			model:PivotTo(model:GetPivot() + Vector3.new((lx * mf + rx * mr) * by, 0, (lz * mf + rz * mr) * by))
		end
	end
	humanoid:MoveTo(Vector3.new(tx, goal.Y, tz))
	if pushing then
		return "push"
	end
	return if math.abs(df) < 0.15 and math.abs(dr) < 0.15 then "stop" else "slide"
end

-- How much of its lunge fits where it stands, 0..1. Each wall near counts as a straight one
-- through its nearest point, square to the way there: the body's box, `share` of the way from its
-- walk's reach to its lunge's, may come up to PAD of it.
function Clearance.lunge(root: BasePart, body: Body): number
	if not Clearance.ON or wallCount == 0 then
		return 1
	end
	local pos = root.Position
	local reach = body.farLunge + HOLD
	if not inZone(pos.X, pos.Z, reach) then
		return 1
	end
	local look = root.CFrame.LookVector
	local lx, lz = look.X, look.Z
	local ll = math.sqrt(lx * lx + lz * lz)
	if ll < 0.05 then
		return 1
	end
	lx, lz = lx / ll, lz / ll
	local rx, rz = -lz, lx
	local feet = pos.Y - body.foot
	local fit = 1
	for _, part in around(pos, reach, feet + body.low, feet + body.high) do
		local ox, oz = nearest(part, pos)
		if ox and oz then
			local d = math.sqrt(ox * ox + oz * oz)
			local nf, nr = (ox * lx + oz * lz) / d, math.abs(ox * rx + oz * rz) / d
			local base = nr * body.side + (if nf > 0 then nf * body.ahead else -nf * body.behind)
			local grow = nr * (body.lungeSide - body.side) + (if nf > 0 then nf * (body.lungeAhead - body.ahead) else 0)
			local room = d - PAD - base
			if grow > 0.01 then
				fit = math.min(fit, math.clamp(room / grow, 0, 1))
			end
		else
			fit = 0
		end
	end
	return fit
end

function Clearance.blocked(a: Vector3, b: Vector3): boolean
	if not Clearance.ON or wallCount == 0 then
		return false
	end
	return workspace:Raycast(a, b - a, ray) ~= nil
end

function Clearance.room(feet: Vector3, radius: number, tall: number): boolean
	if not Clearance.ON or wallCount == 0 or not inZone(feet.X, feet.Z, radius) then
		return true
	end
	local lo, hi = feet.Y + math.min(STEP, tall * 0.4), feet.Y + math.max(tall - HEAD, tall * 0.6)
	local pos = Vector3.new(feet.X, (lo + hi) / 2, feet.Z)
	for _, part in around(pos, radius, lo, hi) do
		local ox, oz = nearest(part, pos)
		if not ox or not oz or ox * ox + oz * oz < radius * radius then
			return false
		end
	end
	return true
end

function Clearance.gap(model: Model): number?
	local body = Clearance.body(model)
	local root = model.PrimaryPart
	if not body or not root or wallCount == 0 then
		return nil
	end
	local pos = root.Position
	local feet = pos.Y - body.foot
	local best: number? = nil
	for _, part in around(pos, body.far + 8, feet + body.low, feet + body.high) do
		local ox, oz = nearest(part, pos)
		if ox and oz then
			local d = math.sqrt(ox * ox + oz * oz)
			best = if best then math.min(best, d) else d
		end
	end
	return best
end

return Clearance
