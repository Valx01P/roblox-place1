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
			end
		end)
	end
	function h.set(angle: number)
		track.from, track.to, track.time = angle, angle, 0
		Motion.snap(target, poseAt(angle))
	end
	function h.angle(): number
		return angleNow()
	end
	return h
end

return Motion
