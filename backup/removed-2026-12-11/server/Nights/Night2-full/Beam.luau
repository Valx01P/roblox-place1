-- ModuleScript → Server.Nights.Night2.Beam
-- Who down here is carrying a light, and whose flashlight is pointed at what. Shared by the
-- lost miners (Miners.luau: drawn to a light, flinch from a beam in the face) and the bats
-- (Bats.luau: a beam shone up at a roost wakes it). The teacher has his own (Lurker.luau).

local Beam = {}

local Game
local look: { [Player]: { dir: Vector3, t: number } } = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
pcall(function()
	rayParams.RespectCanCollide = true
end)

-- `lookTable`: Objectives.look (each survivor's camera direction, from the client).
function Beam.init(game_, lookTable: { [Player]: { dir: Vector3, t: number } })
	Game = game_
	look = lookTable
end

-- Alive, out in the open and not watching a cutscene.
function Beam.exposed(p: Player): boolean
	return Game.Survivors.isAlive(p) and not p:GetAttribute("Hidden") and not p:GetAttribute("InCutscene")
end

-- A lit candle in hand.
function Beam.candle(p: Player): boolean
	return p:GetAttribute("CandleLit") == true and Game.Items.equipped(p) == "Candle"
end

-- A flashlight in hand and switched on.
function Beam.torch(p: Player): boolean
	return p:GetAttribute("FlashlightOn") == true and Game.Items.equipped(p) == "Flashlight"
end

function Beam.lit(p: Player): boolean
	return Beam.candle(p) or Beam.torch(p)
end

-- Where a player is looking: the camera look their client reports, else body yaw + pitch.
function Beam.lookOf(p: Player): Vector3?
	local rep = look[p]
	if rep and os.clock() - rep.t < 0.8 then
		return rep.dir
	end
	local r = Game.Survivors.root(p)
	if not r then
		return nil
	end
	local pitch = p:GetAttribute("LookPitch") or 0
	local f = r.CFrame.LookVector
	f = Vector3.new(f.X, 0, f.Z)
	if f.Magnitude < 1e-3 then
		return nil
	end
	f = f.Unit
	return f * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)
end

function Beam.eye(p: Player): Vector3?
	local c = p.Character
	local h = c and c:FindFirstChild("Head")
	if h and h:IsA("BasePart") then
		return h.Position
	end
	local r = Game.Survivors.root(p)
	return r and r.Position + Vector3.new(0, 1.5, 0)
end

-- Is p looking at one of `points` (within `cos` of their view, closer than `range`) with nothing
-- solid in between? `ignore`: models the ray passes through (the target itself).
function Beam.aimedAt(p: Player, points: { Vector3 }, range: number, cos: number, ignore: { Instance }?): boolean
	local eye = Beam.eye(p)
	local dir = Beam.lookOf(p)
	if not eye or not dir then
		return false
	end
	for _, tp in points do
		local off = tp - eye
		local d = off.Magnitude
		if d > 0.1 and d < range and dir:Dot(off / d) > cos then
			local filter: { Instance } = {}
			if p.Character then
				table.insert(filter, p.Character)
			end
			local minions = workspace:FindFirstChild("Minions")
			if minions then
				table.insert(filter, minions)
			end
			for _, inst in ignore or {} do
				table.insert(filter, inst)
			end
			rayParams.FilterDescendantsInstances = filter
			if not workspace:Raycast(eye, off, rayParams) then
				return true
			end
		end
	end
	return false
end

return Beam
