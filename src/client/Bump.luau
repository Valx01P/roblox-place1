-- Personal space: you can't walk into an enemy, or be walked into one.
-- The things that bite (server/Minions, bodies from server/EnemyRig) walk on a box much narrower
-- than they are, so they fit doorways; up close you ended up inside their mesh, your view full of
-- the inside of it and nothing to aim at. Your own client simulates your character, so it keeps
-- you just outside any live one's body: nudged out sideways along the floor (never into a
-- wall), and your own push toward it dropped. They still stop and bite from where they stood.
-- Not while something has you (its finisher holds you where it wants you), in a seat, limp,
-- hidden or crawling, and not for the dead (their bodies stay, and you can step over them).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Bump = {}

local player = Players.LocalPlayer
local GAP = 1 -- clear of its box by this much, at the least (your own half-width, near enough)
local SCALE = 0.7 -- and of its box's width × this (its arms and shoulders stick out past it)
local MIN_R, MAX_R = 1.6, 3.6
local SCAN = 0.25 -- seconds between looks for who's near (the nudge itself runs every frame)

local radiusOf: { [Model]: number } = {}
local near: { Model } = {}
local nextScan = 0
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.IgnoreWater = true

local function radius(m: Model, root: BasePart): number
	local r = radiusOf[m]
	if not r then
		r = math.clamp(math.max(root.Size.X, root.Size.Z) * SCALE + GAP, MIN_R, MAX_R)
		radiusOf[m] = r
		m.Destroying:Once(function()
			radiusOf[m] = nil
		end)
	end
	return r
end

local function alive(m: Model): boolean
	return m.Parent ~= nil and m.PrimaryPart ~= nil and m:GetAttribute("MinionState") ~= "Dead"
end

local function free(c: Model, h: Humanoid): boolean
	return h.Health > 0
		and h.SeatPart == nil
		and not player:GetAttribute("Grabbed")
		and not player:GetAttribute("Finisher")
		and player:GetAttribute("Ragdoll") ~= true
		and not player:GetAttribute("Hidden")
		and player:GetAttribute("Crawling") == nil
		and c.Parent ~= nil
end

local function step()
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not c or not h or not root or not free(c, h) then
		return
	end
	local t = os.clock()
	if t >= nextScan then
		nextScan = t + SCAN
		table.clear(near)
		local folder = workspace:FindFirstChild("Minions")
		for _, m in if folder then folder:GetChildren() else {} do
			if m:IsA("Model") and alive(m) then
				local mr = m.PrimaryPart :: BasePart
				if (mr.Position - root.Position).Magnitude < MAX_R + 8 then
					table.insert(near, m)
				end
			end
		end
	end
	for _, m in near do
		local mr = m.PrimaryPart
		if not mr or not alive(m) then
			continue
		end
		local off = root.Position - mr.Position
		-- (Only beside it: not when you're up on something above it, or it's down a slope below.)
		if math.abs(off.Y) > mr.Size.Y / 2 + 3 then
			continue
		end
		local flatOff = Vector3.new(off.X, 0, off.Z)
		local want = radius(m, mr)
		local d = flatOff.Magnitude
		if d >= want then
			continue
		end
		local dir = if d > 0.05
			then flatOff / d
			else -Vector3.new(mr.CFrame.LookVector.X, 0, mr.CFrame.LookVector.Z).Unit
		local push = want - d
		wallParams.FilterDescendantsInstances = { c, m }
		if workspace:Raycast(root.Position, dir * (push + 1), wallParams) then
			continue -- (backed against a wall: the wall wins)
		end
		root.CFrame += dir * push
		local v = root.AssemblyLinearVelocity
		local into = v:Dot(dir)
		if into < 0 then
			root.AssemblyLinearVelocity = v - dir * into
		end
	end
end

function Bump.init()
	RunService.Heartbeat:Connect(step)
end

return Bump
