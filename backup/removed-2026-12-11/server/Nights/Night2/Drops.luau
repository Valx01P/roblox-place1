-- ModuleScript → Server.Nights.Night2.Drops
-- SUPERSEDED (2026-12-10): nothing calls this any more. Minions lays every kind's drops on the
-- nearest dry floor toward the killer itself (Minions dryNear), so this night no longer swaps
-- `def.drops` off for a death in the water (which could cost a second same-frame death its
-- drops). Kept for reference; safe to delete.
-- What a dead creature leaves (its def's `drops`, which Minions lays on the floor by the body)
-- never lands where no one can get at it. Minions' floor test finds nothing over water, so a
-- lost miner put down knee-deep in the Black Pool (where two of them stand every round) would
-- drop nothing at all. This night's kinds call Drops.guard first thing in their onDeath: on dry
-- floor it does nothing (Minions drops as usual); in the water (or over a drop) it takes the roll
-- over for this one death and leaves the box and the coins on the nearest dry floor toward
-- whoever killed it, the shore they can see from where they stand.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Drops = {}

local FOLDER = "MinionDrops" -- (Minions' own: Minions.clear empties it every round)
local REACH = 34 -- looks this far round the body for dry floor
local COIN_COLORS = {
	Color3.fromRGB(168, 138, 84),
	Color3.fromRGB(146, 146, 140),
	Color3.fromRGB(150, 98, 66),
}

local Game

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
params.RespectCanCollide = true

local function folder(): Instance
	local f = workspace:FindFirstChild(FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER
		f.Parent = workspace
	end
	return f :: Instance
end

local function refresh()
	local list: { Instance } = { folder() }
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(list, minions)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	if Game and Game.Monster then
		for _, m in Game.Monster.models() do
			table.insert(list, m)
		end
	end
	params.FilterDescendantsInstances = list
end

-- The floor under `p`: (point, up, true if it's water), or nil over a drop.
local function under(p: Vector3): (Vector3?, Vector3?, boolean)
	local hit = workspace:Raycast(p + Vector3.new(0, 1.5, 0), Vector3.new(0, -14, 0), params)
	if not hit then
		return nil, nil, false
	end
	return hit.Position, (if hit.Normal.Y > 0.6 then hit.Normal else Vector3.yAxis), hit.Material == Enum.Material.Water
end

local function dry(p: Vector3): (Vector3?, Vector3?)
	local g, n, wet = under(p)
	if not g or wet or not n or n.Y < 0.75 then
		return nil, nil
	end
	return g, n
end

local function clear(a: Vector3, b: Vector3): boolean
	return workspace:Raycast(a, b - a, params) == nil
end

-- The nearest dry floor to `from` that you can walk to from where it fell (no rock in between):
-- along the line to `toward` first, then rings round the body.
local function shore(from: Vector3, toward: Vector3?): (Vector3?, Vector3?)
	local eye = from + Vector3.new(0, 2, 0)
	if toward then
		local d = Vector3.new(toward.X - from.X, 0, toward.Z - from.Z)
		local len = math.min(d.Magnitude, REACH)
		if len > 1 then
			local u = d.Unit
			for s = 2, len, 1.5 do
				local g, n = dry(from + u * s)
				if g and n and clear(eye, g + Vector3.new(0, 1.2, 0)) then
					return g, n
				end
			end
		end
	end
	for r = 3, REACH, 2.5 do
		local best, bestN, bestScore = nil, nil, math.huge
		for k = 0, 15 do
			local a = k / 16 * math.pi * 2
			local p = from + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local g, n = dry(p)
			if g and n and clear(eye, g + Vector3.new(0, 1.2, 0)) then
				-- (toward the killer, if there's a choice)
				local score = if toward then (g - toward).Magnitude else 0
				if score < bestScore then
					best, bestN, bestScore = g, n, score
				end
			end
		end
		if best then
			return best, bestN
		end
	end
	return nil, nil
end

-- { chance, min, max } (or keyed): how many it drops this time, or nil. (As Minions rolls it.)
local function roll(spec: any): number?
	if type(spec) ~= "table" then
		return nil
	end
	local chance = tonumber(spec.chance or spec[1]) or 0
	if math.random() >= chance then
		return nil
	end
	local lo = math.max(1, math.floor(tonumber(spec.min or spec[2]) or 1))
	local hi = math.max(lo, math.floor(tonumber(spec.max or spec[3]) or lo))
	return math.random(lo, hi)
end

local function upright(at: Vector3, up: Vector3, yaw: number): CFrame
	local look = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	local f = look - up * look:Dot(up)
	f = if f.Magnitude > 0.01 then f.Unit else Vector3.zAxis
	return CFrame.fromMatrix(at, up:Cross(-f), up, -f)
end

-- A few coins on the floor at `g` (walk over them), as Minions leaves them.
local function coinsAt(g: Vector3, amount: number, mine: number)
	local pile = Instance.new("Model")
	pile.Name = "Coins"
	pile:SetAttribute("Coins", amount)
	for i = 1, math.clamp(amount, 2, 5) do
		local a = math.random() * math.pi * 2
		local r = if i == 1 then 0 else 0.25 + math.random() * 0.5
		local at, normal = dry(g + Vector3.new(math.cos(a) * r, 0.3, math.sin(a) * r))
		at, normal = at or g, normal or Vector3.yAxis
		local n = normal :: Vector3
		local side = n:Cross(Vector3.xAxis)
		side = if side.Magnitude > 0.1 then side.Unit else n:Cross(Vector3.zAxis).Unit
		local coin = Instance.new("Part")
		coin.Name = "LooseCoin"
		coin.Shape = Enum.PartType.Cylinder
		coin.Size = Vector3.new(0.06, 0.46, 0.46)
		coin.CFrame = CFrame.fromMatrix((at :: Vector3) + n * (0.03 + i * 0.008), n, side)
		coin.Color = COIN_COLORS[math.random(1, #COIN_COLORS)]
		coin.Material = Enum.Material.Metal
		coin.Anchored = true
		coin.CanCollide = false
		coin.CanQuery = false
		coin.CanTouch = false
		coin.CastShadow = false
		coin.Parent = pile
	end
	local pad = Instance.new("Part")
	pad.Name = "Pickup"
	pad.Size = Vector3.new(3.4, 3, 3.4)
	pad.CFrame = CFrame.new(g + Vector3.new(0, 1.3, 0))
	pad.Transparency = 1
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = false
	pad.CanTouch = true
	pad.CastShadow = false
	pad.Parent = pile
	local taken = false
	pad.Touched:Connect(function(hit: BasePart)
		if taken or Game.Round.token() ~= mine then
			return
		end
		local body = hit:FindFirstAncestorOfClass("Model")
		local player = body and Players:GetPlayerFromCharacter(body)
		if not player or player:GetAttribute("Status") ~= "Alive" or not Game.Survivors.isAlive(player) then
			return
		end
		taken = true
		pile:Destroy()
		Net.Event:FireAllClients("Sfx", "KeyJingle", g, { Volume = 0.3, PlaybackSpeed = 1.4 })
		Game.Round.reward(player, amount, "Loose change")
	end)
	pile.Parent = folder()
end

function Drops.init(game_)
	Game = game_
end

-- From a kind's onDeath, before anything else (Minions reads def.drops right after onDeath
-- returns). Dry floor: nothing to do. In the water or over a drop: this one death's drops are
-- ours, laid on the shore.
function Drops.guard(def: { [string]: any }, model: Model, killer: Player?)
	local spec = def.drops
	local root = model.PrimaryPart
	if not Game or type(spec) ~= "table" or not root or not killer then
		return
	end
	refresh()
	local here = root.Position
	local g, _, wet = under(here)
	if g and not wet then
		return -- (Minions has it)
	end
	-- Ours this time: Minions finds no drops on the def for this one death.
	def.drops = nil
	task.defer(function()
		def.drops = spec
	end)
	local rounds, coins = roll(spec.ammo), roll(spec.coins)
	if not rounds and not coins then
		return
	end
	local kr = Game.Survivors.root(killer)
	local killerAt = kr and kr.Position
	local mine = Game.Round.token()
	task.delay(Config.DropDelay or 0.6, function()
		if Game.Round.token() ~= mine then
			return
		end
		refresh()
		local at = if root.Parent then root.Position else here
		local spot, up = shore(at, killerAt)
		if not spot or not up then
			return -- (nowhere dry within reach: lost to the water)
		end
		local toward = if killerAt
			then Vector3.new(killerAt.X - spot.X, 0, killerAt.Z - spot.Z)
			else Vector3.new(1, 0, 0)
		local u = if toward.Magnitude > 0.1 then toward.Unit else Vector3.xAxis
		local side = Vector3.new(-u.Z, 0, u.X)
		local left = {}
		if rounds and Game.Gun and Game.Gun.ammoBox then
			local bg, bn = dry(spot + side * 0.7)
			Game.Gun.ammoBox(upright(bg or spot, bn or up, math.random() * math.pi * 2), rounds, folder())
			table.insert(left, rounds .. " rounds")
		end
		if coins then
			local cg = dry(spot - side * 0.8)
			coinsAt(cg or spot, coins, mine)
			table.insert(left, coins .. " coins")
		end
		if RunService:IsStudio() then
			print(
				string.format(
					"[Night2] %s died in the water: %s left on the shore at %s",
					tostring(model:GetAttribute("Minion") or model.Name),
					table.concat(left, " + "),
					tostring(spot)
				)
			)
		end
	end)
end

return Drops
