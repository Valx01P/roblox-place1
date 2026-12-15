-- python3 tools/studio/studio.py lua Client tools/perf/client.luau     (STUDIO_ID: your own window)
-- What the renderer is doing where the camera stands, as JSON. It only reads.
--   avg / min / max   the engine's counters over SECS seconds: draw calls and triangles (the scene's
--                     and the shadow maps'), the frame, heartbeat, physics and render times
--   near              what stands within R studs of the camera: parts (and those that cast a
--                     shadow, see-through ones, meshes), lights (on, casting shadows, reaching the
--                     camera), decals, SurfaceGuis, BillboardGuis, emitters, sounds, humanoids,
--                     loose parts and how many are moving; the whole place's lights and parts
--   mem               memory by the engine's categories (MB, those over 1)
--   script            in a place built by tools/perf/instr.py: milliseconds a frame by connection
-- This Mac's frame times move with whatever else is running: compare the counts.
-- The shadow maps' counts read high for about 20 seconds after many parts change what they
-- cast (measured 2026-12-15, CastShadow set on 2,400 parts across town: 900 draw calls for
-- 20 s, then 515), and they rise while the camera travels. For a steady figure stand still
-- half a minute first; compare two states in one playtest, not across playtests (who is awake
-- and what drives past differ each time).
local SECS, R = 3, 80
-- A caller may write two Vector3s here (where the camera stands, what it looks at): the camera is
-- held there for the measurement, the player's body staying wherever it is. nil: the camera as it is.
local AT: Vector3?, LOOK: Vector3? = nil, nil
local SETTLE = 1.5 -- seconds the camera is there before anything is counted
local Stats = game:GetService("Stats")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local cam = workspace.CurrentCamera
local keys = {
	"SceneDrawcallCount",
	"SceneTriangleCount",
	"ShadowsDrawcallCount",
	"ShadowsTriangleCount",
	"UI2DDrawcallCount",
	"UI3DDrawcallCount",
	"FrameTime",
	"HeartbeatTime",
	"PhysicsStepTime",
	"RenderCPUFrameTime",
	"RenderGPUFrameTime",
	"HeartbeatTimeMs",
	"PhysicsStepTimeMs",
	"MovingPrimitivesCount",
	"PrimitivesCount",
	"ContactsCount",
	"InstanceCount",
}
-- The engine's own averages (Stats.FrameRateManager): the render thread's milliseconds a frame
-- (Prepare + Perform: what drawing costs, whatever the window's frame cap), batches, indices.
local FRM = {
	"PrepareAverage",
	"PerformAverage",
	"RenderThreadAverage",
	"RenderAverage",
	"AveragePresent",
	"Batches",
	"Indices",
	"MaterialChanges",
	"AverageFPS",
	"AverageQualityLevel",
}
local frm = Stats:FindFirstChild("FrameRateManager")
local function frmValue(name: string): number?
	local item = frm and frm:FindFirstChild(name)
	if item then
		local ok, v = pcall(function()
			return (item :: any):GetValue()
		end)
		if ok and typeof(v) == "number" then
			return v
		end
	end
	return nil
end
local camType = cam.CameraType
local function hold()
	if AT and LOOK then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(AT, LOOK)
	end
end
if AT and LOOK then
	local s0 = os.clock()
	while os.clock() - s0 < SETTLE do
		hold()
		RunService.RenderStepped:Wait()
	end
end
local sum, lo, hi, n = {}, {}, {}, 0
local t0 = os.clock()
local dts = {}
while os.clock() - t0 < SECS do
	hold()
	local dt = RunService.RenderStepped:Wait()
	for _, k in FRM do
		local v = frmValue(k)
		if v then
			sum[k] = (sum[k] or 0) + v
			lo[k] = math.min(lo[k] or math.huge, v)
			hi[k] = math.max(hi[k] or -math.huge, v)
		end
	end
	table.insert(dts, dt)
	n += 1
	for _, k in keys do
		local ok, v = pcall(function()
			return (Stats :: any)[k]
		end)
		if ok and typeof(v) == "number" then
			sum[k] = (sum[k] or 0) + v
			lo[k] = math.min(lo[k] or math.huge, v)
			hi[k] = math.max(hi[k] or -math.huge, v)
		end
	end
end
local out = { frames = n, secs = os.clock() - t0, avg = {}, min = {}, max = {} }
for k, v in sum do
	out.avg[k] = math.floor(v / n * 1000 + 0.5) / 1000
	out.min[k] = math.floor(lo[k] * 1000 + 0.5) / 1000
	out.max[k] = math.floor(hi[k] * 1000 + 0.5) / 1000
end
table.sort(dts)
out.dtMedianMs = math.floor(dts[math.max(1, math.floor(#dts / 2))] * 10000 + 0.5) / 10
out.dtWorstMs = math.floor(dts[#dts] * 10000 + 0.5) / 10
-- what's near
local p = cam.CFrame.Position
if AT and LOOK then
	cam.CameraType = camType
end
local c = {
	parts = 0,
	partsShadow = 0,
	transparent = 0,
	mesh = 0,
	unions = 0,
	decals = 0,
	surfaceGuis = 0,
	billboards = 0,
	emitters = 0,
	emittersOn = 0,
	sounds = 0,
	soundsPlaying = 0,
	beams = 0,
	unanchored = 0,
	moving = 0,
	lights = 0,
	lightsOn = 0,
	lightsShadow = 0,
	lightsReach = 0,
	lightsReachShadow = 0,
	humanoids = 0,
	lightsAll = 0,
	lightsAllOn = 0,
	lightsAllShadow = 0,
	partsAll = 0,
	glass = 0,
	neon = 0,
}
local mats = {}
for _, d in workspace:GetDescendants() do
	if d:IsA("BasePart") then
		c.partsAll += 1
		if d ~= workspace.Terrain and (d.Position - p).Magnitude <= R then
			c.parts += 1
			if d.CastShadow and d.Transparency < 1 then
				c.partsShadow += 1
			end
			if d.Transparency > 0.02 and d.Transparency < 1 then
				c.transparent += 1
			end
			if d.Material == Enum.Material.Glass then
				c.glass += 1
			elseif d.Material == Enum.Material.Neon then
				c.neon += 1
			end
			mats[d.Material.Name] = true
			if d:IsA("MeshPart") then
				c.mesh += 1
			elseif d:IsA("UnionOperation") then
				c.unions += 1
			end
			if not d.Anchored then
				c.unanchored += 1
				if d.AssemblyLinearVelocity.Magnitude > 0.05 or d.AssemblyAngularVelocity.Magnitude > 0.05 then
					c.moving += 1
				end
			end
		end
	elseif d:IsA("Light") then
		c.lightsAll += 1
		if d.Enabled then
			c.lightsAllOn += 1
			if d.Shadows then
				c.lightsAllShadow += 1
			end
		end
		local holder = d.Parent
		local at = if holder and holder:IsA("BasePart")
			then holder.Position
			elseif holder and holder:IsA("Attachment") then holder.WorldPosition
			else nil
		if at then
			local dist = (at - p).Magnitude
			if dist <= R then
				c.lights += 1
				if d.Enabled and d.Brightness > 0 then
					c.lightsOn += 1
					if d.Shadows then
						c.lightsShadow += 1
					end
				end
			end
			if d.Enabled and d.Brightness > 0 and dist <= d.Range then
				c.lightsReach += 1
				if d.Shadows then
					c.lightsReachShadow += 1
				end
			end
		end
	elseif d:IsA("Decal") then -- (Texture is a Decal)
		local h = d.Parent
		if h and h:IsA("BasePart") and (h.Position - p).Magnitude <= R then
			c.decals += 1
		end
	elseif d:IsA("SurfaceGui") then
		local h = d.Adornee or d.Parent
		if h and h:IsA("BasePart") and (h.Position - p).Magnitude <= R then
			c.surfaceGuis += 1
		end
	elseif d:IsA("BillboardGui") then
		local h = d.Adornee or d.Parent
		local at = if h and h:IsA("BasePart")
			then h.Position
			elseif h and h:IsA("Attachment") then h.WorldPosition
			else nil
		if at and (at - p).Magnitude <= R then
			c.billboards += 1
		end
	elseif d:IsA("ParticleEmitter") then
		local h = d.Parent
		local at = if h and h:IsA("BasePart")
			then h.Position
			elseif h and h:IsA("Attachment") then h.WorldPosition
			else nil
		if at and (at - p).Magnitude <= R then
			c.emitters += 1
			if d.Enabled then
				c.emittersOn += 1
			end
		end
	elseif d:IsA("Beam") then
		c.beams += 1
	elseif d:IsA("Sound") then
		local h = d.Parent
		local at = if h and h:IsA("BasePart")
			then h.Position
			elseif h and h:IsA("Attachment") then h.WorldPosition
			else nil
		if at and (at - p).Magnitude <= R then
			c.sounds += 1
			if d.IsPlaying then
				c.soundsPlaying += 1
			end
		end
	elseif d:IsA("Humanoid") then
		local root = d.Parent and d.Parent:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - p).Magnitude <= R then
			c.humanoids += 1
		end
	end
end
local nm = 0
for _ in mats do
	nm += 1
end
c.materials = nm
out.near = c
-- PlayerGui: screen guis on, and the 2D instances under them
local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
if pg then
	local on, objs = 0, 0
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			on += 1
			objs += #g:GetDescendants()
		end
	end
	out.gui = { screenGuis = on, objects = objs }
end
local mem = {}
for _, tag in Enum.DeveloperMemoryTag:GetEnumItems() do
	local ok, v = pcall(function()
		return Stats:GetMemoryUsageMbForTag(tag)
	end)
	if ok and v > 1 then
		mem[tag.Name] = math.floor(v + 0.5)
	end
end
out.mem = mem
out.memTotal = math.floor(Stats:GetTotalMemoryUsageMb() + 0.5)
pcall(function()
	out.quality = settings().Rendering.QualityLevel.Name
end)
pcall(function()
	out.saved = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Name
end)
local timers = Players.LocalPlayer:FindFirstChild("__Perf")
if timers and timers:IsA("StringValue") and timers.Value ~= "" then
	out.script = HttpService:JSONDecode(timers.Value)
end
out.cam = string.format("%.1f %.1f %.1f", p.X, p.Y, p.Z)
return HttpService:JSONEncode(out)
