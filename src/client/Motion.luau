-- ModuleScript → StarterPlayerScripts.Client.Motion
-- Plays the server's door / lid / gate motions locally every frame (see server/Motion): smooth
-- at any frame rate, and a multi-part door moves as one piece. The server snaps the final pose
-- when each motion ends, which lands exactly where this already put it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)

local Motion = {}

type Anim = {
	kind: string,
	t0: number,
	time: number,
	style: Enum.EasingStyle,
	dir: Enum.EasingDirection,
	from: any,
	to: any,
	hinge: CFrame?,
	rel: CFrame?,
	axis: Vector3?,
}

local anims: { [PVInstance]: Anim } = {}

local function enum(list: any, name: any, fallback: any): any
	local ok, v = pcall(function()
		return list[name]
	end)
	return if ok and v then v else fallback
end

local function pose(a: Anim, k: number): CFrame
	if a.kind == "hinge" then
		local angle = a.from + (a.to - a.from) * k
		return (a.hinge :: CFrame) * CFrame.fromAxisAngle(a.axis :: Vector3, angle) * (a.rel :: CFrame)
	end
	return (a.from :: CFrame):Lerp(a.to :: CFrame, k)
end

local function onMotion(target: Instance, kind: string, ...)
	if not target or not target:IsA("PVInstance") then
		return
	end
	local pv = target :: PVInstance
	if kind == "snap" then
		anims[pv] = nil
		local cf = ...
		if typeof(cf) == "CFrame" then
			pv:PivotTo(cf)
		end
		return
	end
	local a: Anim
	if kind == "hinge" then
		local hinge, rel, axis, from, to, time, style, dir = ...
		a = {
			kind = kind,
			hinge = hinge,
			rel = rel,
			axis = axis,
			from = from,
			to = to,
			time = math.max(time, 1e-3),
			style = enum(Enum.EasingStyle, style, Enum.EasingStyle.Quad),
			dir = enum(Enum.EasingDirection, dir, Enum.EasingDirection.Out),
			t0 = os.clock(),
		}
	elseif kind == "move" then
		local from, to, time, style, dir = ...
		a = {
			kind = kind,
			from = from,
			to = to,
			time = math.max(time, 1e-3),
			style = enum(Enum.EasingStyle, style, Enum.EasingStyle.Quad),
			dir = enum(Enum.EasingDirection, dir, Enum.EasingDirection.Out),
			t0 = os.clock(),
		}
	else
		return
	end
	anims[pv] = a
	pv:PivotTo(pose(a, 0))
end

function Motion.init()
	Net.Event.OnClientEvent:Connect(function(kind: string, ...)
		if kind == "Motion" then
			onMotion(...)
		end
	end)
	RunService.RenderStepped:Connect(function()
		if next(anims) == nil then
			return
		end
		local now = os.clock()
		for target, a in anims do
			if not target.Parent then
				anims[target] = nil
				continue
			end
			local alpha = math.clamp((now - a.t0) / a.time, 0, 1)
			target:PivotTo(pose(a, TweenService:GetValue(alpha, a.style, a.dir)))
			if alpha >= 1 then
				anims[target] = nil
			end
		end
	end)
end

return Motion
