-- ModuleScript → ServerScriptService.Server.Motion
-- Smooth motion for anchored map pieces: doors, lids, gates, hatches.
--
-- Tweening an anchored part on the server replicates its CFrame at network rate with no
-- smoothing, so clients see it stutter, and a multi-part model (a door with its window, knob
-- and kick plate) can tear apart for a frame. Instead every client plays the motion itself
-- (client/Motion) while the server's copy stays put, then the server snaps to the final pose
-- when the motion ends, so late joiners, server collision and pathing all agree afterwards.
--
--   local h = Motion.hinge(model, hingeCFrame [, axis])  -- angle 0 = the model's pose now
--   h.to(math.rad(95), 0.9 [, style, dir])               -- swing (cancels any swing underway)
--   h.set(0)                                             -- snap (round resets)
--   Motion.move(part, goalCFrame, 0.5 [, style, dir])    -- glide a pivot
--   Motion.snap(part, cf)                                -- cancel + set

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)

local Motion = {}

-- Doors that shove nobody (the owner, 2026-12-15: "and yeah, maybe you can make indoor rooms a big
-- bigger so im not always pushed by inside doors when i open them"). Every client swings a hinged
-- piece itself, by PivotTo each frame: an anchored slab moving through whoever stands in its arc,
-- and the engine throws their body clear of it. The server's own snap at the swing's end did the
-- same to anybody the leaf came to rest on (a resident, an officer). With DOORS_NO_SHOVE a hinged
-- piece (a door's leaf, a safe's door) collides with nothing from the moment it starts to move,
-- and is solid again once it's at rest with nobody in it: someone standing where it stops walks
-- out of it first. Only CanCollide goes: it can be seen, shot and hit throughout, and at rest it
-- blocks what it always did. Search.door reads the switch too (Motion.NO_SHOVE): its doors open
-- away from whoever opens them. false: every hinge exactly as it was.
local DOORS_NO_SHOVE = true
Motion.NO_SHOVE = DOORS_NO_SHOVE -- (read here and in Search each swing: `career shove off` tries a door the old way)
local SHOVE = {
	settle = 0.08, -- s at rest before it's solid again (a client's own swing ends a ping after ours)
	poll = 0.15, -- s between looks while somebody stands in it
	wide = 1, -- a body "in it", at first: within the leaf's box, this much wider...
	off = 2.4, -- ...and this much thicker (1.2 off each face: half a body and a ping's walk)
	grace = 1, -- s at rest that so wide a look lasts. After it only a body truly in the leaf keeps it a ghost: someone hiding behind a door they shut doesn't, it's a wall to whoever's after them
	skin = 0.1, -- "truly in it": in a box this much thinner than the leaf (leaning on it isn't)
}
-- The parts of a hinged piece that are ghosts for now: [part] = its CanQuery when it went.
local ghosts: { [Instance]: { [BasePart]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

type Track = {
	from: CFrame,
	to: CFrame,
	t0: number,
	time: number,
	style: Enum.EasingStyle,
	dir: Enum.EasingDirection,
}

local seqs: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local moving: { [Instance]: Track } = setmetatable({}, { __mode = "k" }) :: any

local function bump(target: Instance): number
	local n = (seqs[target] or 0) + 1
	seqs[target] = n
	return n
end

local function eased(t0: number, time: number, style: Enum.EasingStyle, dir: Enum.EasingDirection): number
	if time <= 0 then
		return 1
	end
	local alpha = math.clamp((os.clock() - t0) / time, 0, 1)
	return TweenService:GetValue(alpha, style, dir)
end

-- Where `target` is right now as the players see it (mid-glide or at rest).
local function poseNow(target: PVInstance): CFrame
	local m = moving[target]
	if m then
		local k = eased(m.t0, m.time, m.style, m.dir)
		if k < 1 then
			return m.from:Lerp(m.to, k)
		end
	end
	return target:GetPivot()
end

-- Nothing of `target` collides from now (DOORS_NO_SHOVE: a hinged piece starting to move).
local function ghost(target: Instance)
	local off = ghosts[target]
	if not off then
		off = {}
		ghosts[target] = off
	end
	local function one(p: Instance)
		if p:IsA("BasePart") and p.CanCollide then
			off[p] = p.CanQuery
			p.CanCollide = false
		end
	end
	one(target)
	for _, d in target:GetDescendants() do
		one(d)
	end
end

-- Solid again. A part hidden meanwhile is left alone (Career/Tools takes a broken door's CanQuery
-- off with its CanCollide, and puts back what it found): it stays on the list for `all`, a reset.
local function solid(target: Instance, all: boolean?)
	local off = ghosts[target]
	if not off then
		return
	end
	for p, queried in off do
		if not p.Parent then
			off[p] = nil
		elseif all or p.CanQuery == queried then
			p.CanCollide = true
			off[p] = nil
		end
	end
	if next(off) == nil then
		ghosts[target] = nil
	end
end

-- Is a living body (a player's, a resident's, an officer's, a creature's) standing in `target`
-- where it is now? (`near`: or right by it, SHOVE.off.)
local function bodyIn(target: Instance, near: boolean): boolean
	local off = ghosts[target]
	if not off then
		return false
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { target }
	for p in off do
		if p.Parent then
			local s = p.Size
			local thick = if near then SHOVE.off else -math.min(SHOVE.skin, math.min(s.X, s.Z) / 2)
			local wide = if near then SHOVE.wide else 0
			local grow = if s.X < s.Z then Vector3.new(thick, 0, wide) else Vector3.new(wide, 0, thick)
			for _, q in workspace:GetPartBoundsInBox(p.CFrame, s + grow, params) do
				local m = q:FindFirstAncestorOfClass("Model")
				while m do
					local h = m:FindFirstChildOfClass("Humanoid")
					if h then
						if h.Health > 0 then
							return true
						end
						break
					end
					m = m:FindFirstAncestorOfClass("Model")
				end
			end
		end
	end
	return false
end

-- At rest (the swing numbered `my` has ended): solid once nobody's in it.
local function settle(target: Instance, my: number)
	task.delay(SHOVE.settle, function()
		local t0 = os.clock()
		while seqs[target] == my and target.Parent do
			if not bodyIn(target, os.clock() - t0 < SHOVE.grace) then
				solid(target)
				return
			end
			task.wait(SHOVE.poll)
		end
	end)
end

-- Cancel any motion and put `target` at `cf` everywhere.
function Motion.snap(target: PVInstance, cf: CFrame)
	bump(target)
	moving[target] = nil
	Net.Event:FireAllClients("Motion", target, "snap", cf)
	target:PivotTo(cf)
end

-- Glide `target`'s pivot to `goal` (straight line, rotation slerped).
function Motion.move(
	target: PVInstance,
	goal: CFrame,
	time: number,
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	if time <= 0 then
		Motion.snap(target, goal)
		return
	end
	local s = style or Enum.EasingStyle.Quad
	local d = dir or Enum.EasingDirection.Out
	local from = poseNow(target)
	local my = bump(target)
	moving[target] = { from = from, to = goal, t0 = os.clock(), time = time, style = s, dir = d }
	Net.Event:FireAllClients("Motion", target, "move", from, goal, time, s.Name, d.Name)
	task.delay(time, function()
		if seqs[target] == my and target.Parent then
			moving[target] = nil
			target:PivotTo(goal)
		end
	end)
end

export type Hinge = {
	to: (angle: number, time: number, style: Enum.EasingStyle?, dir: Enum.EasingDirection?) -> (),
	set: (angle: number) -> (),
	angle: () -> number,
	rest: () -> (), -- (DOORS_NO_SHOVE) solid again now, whoever's in it: the end of a reset
}

-- A hinged piece: rotates about `hinge` (a world CFrame) around `axis` in hinge space
-- (default +Y). Angle 0 is wherever `target` sits when this is called.
function Motion.hinge(target: PVInstance, hinge: CFrame, axis: Vector3?): Hinge
	local ax = axis or Vector3.yAxis
	local rel = hinge:ToObjectSpace(target:GetPivot())
	local track = { from = 0, to = 0, t0 = 0, time = 0, style = Enum.EasingStyle.Quad, dir = Enum.EasingDirection.Out }
	local function poseAt(a: number): CFrame
		return hinge * CFrame.fromAxisAngle(ax, a) * rel
	end
	local function angleNow(): number
		local k = eased(track.t0, track.time, track.style, track.dir)
		return track.from + (track.to - track.from) * k
	end
	local h = {} :: Hinge
	function h.to(angle: number, time: number, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
		if time <= 0 then
			h.set(angle)
			return
		end
		local from = angleNow()
		track.from, track.to, track.t0, track.time = from, angle, os.clock(), time
		track.style = style or Enum.EasingStyle.Quad
		track.dir = dir or Enum.EasingDirection.Out
		moving[target] = nil
		local my = bump(target)
		if Motion.NO_SHOVE then
			ghost(target) -- (before the event: the clients' leaf is a ghost by the time it moves)
		end
		Net.Event:FireAllClients(
			"Motion",
			target,
			"hinge",
			hinge,
			rel,
			ax,
			from,
			angle,
			time,
			track.style.Name,
			track.dir.Name
		)
		task.delay(time, function()
			if seqs[target] == my and target.Parent then
				target:PivotTo(poseAt(angle))
				if ghosts[target] then
					settle(target, my)
				end
			end
		end)
	end
	function h.set(angle: number)
		track.from, track.to, track.time = angle, angle, 0
		Motion.snap(target, poseAt(angle))
		solid(target) -- (a snap is a reset: no waiting for anyone)
	end
	function h.rest()
		solid(target, true)
	end
	function h.angle(): number
		return angleNow()
	end
	return h
end

return Motion
