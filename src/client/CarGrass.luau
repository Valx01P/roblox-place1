-- ModuleScript → Client.CarGrass
-- No grass in the car: terrain grass blades poke up through a car's floor and doors wherever it
-- sits on grass. Game scripts can't turn the blades off (Terrain.Decoration / GrassLength are
-- plugin-only), so while you're in any car seat (Night 1's family car, every FreeCar) the grass
-- under the car is flattened to bare earth on your screen only (client-side terrain edits don't
-- replicate): the car's footprint, and a little ahead of it when it's moving. What's left
-- behind reads as tyre tracks. A bench or a chair doesn't count.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CarGrass = {}

local GRASSES = { Enum.Material.Grass, Enum.Material.LeafyGrass }
local BARE = Enum.Material.Ground
local EVERY = 0.12 -- seconds between flattenings while you're moving
local MOVED = 1.5 -- studs the car has to have moved (or turned the box) for another
local MARGIN = 2 -- studs round the car's box
local AHEAD = 0.35 -- seconds of travel flattened ahead of it

-- The car a seat belongs to: whichever of its first two Model ancestors has a DriveSeat in it.
-- Never the Workspace: it is a Model too, the second such ancestor of any seat that stands in
-- the open (the helicopter's, a bench's), and it "has a DriveSeat" whenever a car stands
-- anywhere. Taken for the car, its box is the whole map: "Region is too large", every EVERY
-- seconds of a helicopter's flight (found 2026-12-16, in the brawl's helicopter).
local function carOf(seat: BasePart?): Model?
	local m = seat and seat:FindFirstAncestorWhichIsA("Model")
	for _ = 1, 2 do
		if not m or m == workspace then
			return nil
		end
		if m:FindFirstChild("DriveSeat", true) then
			return m
		end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

local function flatten(car: Model, vel: Vector3)
	local cf, size = car:GetBoundingBox()
	-- (The world-axis box round the car's own box.)
	local half = size / 2
	local r = cf.RightVector * half.X
	local u = cf.UpVector * half.Y
	local l = cf.LookVector * half.Z
	local ext = Vector3.new(
		math.abs(r.X) + math.abs(u.X) + math.abs(l.X),
		math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y),
		math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z)
	)
	local lo = cf.Position - ext - Vector3.new(MARGIN, 4, MARGIN)
	local hi = cf.Position + Vector3.new(ext.X + MARGIN, -ext.Y + 3, ext.Z + MARGIN)
	-- ...stretched along where it's going. (Measured from its moves: FreeCar's rigidly aligned
	-- body reports AssemblyLinearVelocity = 0.)
	local v = vel * AHEAD
	lo = lo:Min(lo + Vector3.new(v.X, 0, v.Z))
	hi = hi:Max(hi + Vector3.new(v.X, 0, v.Z))
	local region = Region3.new(lo, hi):ExpandToGrid(4)
	for _, m in GRASSES do
		workspace.Terrain:ReplaceMaterial(region, 4, m, BARE)
	end
end

function CarGrass.init()
	local player = Players.LocalPlayer
	local conn: RBXScriptConnection? = nil
	local function stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end
	local function ride(seat: BasePart?)
		stop()
		local car = carOf(seat)
		if not car or not seat then
			return
		end
		local lastAt: CFrame? = nil
		local lastT = os.clock()
		local nextT = 0
		conn = RunService.Heartbeat:Connect(function()
			local t = os.clock()
			if t < nextT or not car.Parent or not seat.Parent then
				return
			end
			nextT = t + EVERY
			local at = seat.CFrame
			if
				lastAt
				and (at.Position - lastAt.Position).Magnitude < MOVED
				and at.LookVector:Dot(lastAt.LookVector) > 0.995
			then
				return
			end
			local vel = if lastAt then (at.Position - lastAt.Position) / math.max(t - lastT, 1 / 60) else Vector3.zero
			lastAt, lastT = at, t
			flatten(car, vel)
		end)
	end
	local function watch(char: Model)
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		if not hum then
			return
		end
		hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
			ride(hum.SeatPart)
		end)
		hum.Died:Connect(stop)
		ride(hum.SeatPart)
	end
	player.CharacterAdded:Connect(watch)
	player.CharacterRemoving:Connect(stop)
	if player.Character then
		task.spawn(watch, player.Character)
	end
end

return CarGrass
