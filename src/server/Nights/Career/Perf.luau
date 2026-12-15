-- ModuleScript → Server.Nights.Career.Perf
-- `night career perf [seconds]` (tools/studio/dbg.py): what the server is spending. For the
-- owner's request of 2026-12-15: "also sometimes, the game is just a bit laggy when we're inside
-- buildings so if there's any clever optimizations we can make, that'd be great, max players in
-- a single game would be 4 of course".
--
-- It only reads. Over `seconds` (default 3, at most 20) it averages the engine's own counters
-- (the heartbeat's and the physics step's milliseconds, moving parts, contacts), then counts what
-- the place holds: parts, loose ones and how many of those are moving, humanoids, lights and how
-- many cast shadows. In a place built by tools/perf/instr.py (a copy of the tree with a timer
-- round every per-frame connection; never the game's own build) it adds `script`: milliseconds a
-- frame by connection, "Module:line".
--
-- Nothing here runs unless the command is given: no connection, no loop, no state.

local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Stats = game:GetService("Stats")

local Perf = {}

local COUNTERS = {
	"HeartbeatTimeMs",
	"PhysicsStepTimeMs",
	"MovingPrimitivesCount",
	"PrimitivesCount",
	"ContactsCount",
	"InstanceCount",
}

local function round(v: number): number
	return math.floor(v * 1000 + 0.5) / 1000
end

local function sample(secs: number): { [string]: any }
	local sum: { [string]: number } = {}
	local worst: { [string]: number } = {}
	local frames = 0
	local t0 = os.clock()
	while os.clock() - t0 < secs do
		RunService.Heartbeat:Wait()
		frames += 1
		for _, k in COUNTERS do
			local ok, v = pcall(function()
				return (Stats :: any)[k]
			end)
			if ok and typeof(v) == "number" then
				sum[k] = (sum[k] or 0) + v
				worst[k] = math.max(worst[k] or 0, v)
			end
		end
	end
	local took = os.clock() - t0
	local out: { [string]: any } =
		{ secs = round(took), frames = frames, fps = round(frames / took), avg = {}, max = {} }
	for k, v in sum do
		out.avg[k] = round(v / frames)
		out.max[k] = round(worst[k])
	end
	return out
end

local function census(): { [string]: number }
	local c = { parts = 0, loose = 0, moving = 0, humanoids = 0, lights = 0, lightsOn = 0, shadowLights = 0 }
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			c.parts += 1
			if not d.Anchored then
				c.loose += 1
				if d.AssemblyLinearVelocity.Magnitude > 0.05 or d.AssemblyAngularVelocity.Magnitude > 0.05 then
					c.moving += 1
				end
			end
		elseif d:IsA("Humanoid") then
			c.humanoids += 1
		elseif d:IsA("Light") then
			c.lights += 1
			if d.Enabled then
				c.lightsOn += 1
				if d.Shadows then
					c.shadowLights += 1
				end
			end
		end
	end
	return c
end

function Perf.debug(d: { [string]: any })
	d.perf = function(_player: Player, arg: any): any
		local out = sample(math.clamp(tonumber(arg) or 3, 0.5, 20))
		out.count = census()
		out.memoryMb = math.floor(Stats:GetTotalMemoryUsageMb() + 0.5)
		-- (tools/perf/instr.py's timers, when this place was built from its copy)
		local timers = ServerStorage:FindFirstChild("__Perf")
		if timers and timers:IsA("StringValue") and timers.Value ~= "" then
			local ok, rep = pcall(HttpService.JSONDecode, HttpService, timers.Value)
			if ok then
				out.script = rep
			end
		end
		return out
	end
end

return Perf
