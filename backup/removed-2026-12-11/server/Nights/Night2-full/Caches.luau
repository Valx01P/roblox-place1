-- ModuleScript → Server.Nights.Night2.Caches
-- Rounds lying out in the mine (Night 1 has its camps: Gun.campRounds). Each round
-- Config.CampRounds of the places below, picked at random, get a box of Config.AmmoBox rounds
-- (Gun.ammoBox: E "Take") lying where a miner would have left one: on a crate at the junction,
-- the camp's table or its cold stove, the powder store's crates, the foreman's desk, the
-- geologist's camp, the yard's crates, the pool shore, under the Teeth. At least one is somewhere
-- open from the start; the rest may be behind a door you haven't got through yet. Never in the
-- water, never on top of something you can search or read (a prompt), never where a pickup
-- (battery, ladder section, the crowbar, the wire, coins) or a hiding place is. The rests are found
-- once, after the map's built (Caches.build), by casting down onto each place's crates and tables
-- (or its floor); the boxes go out in Caches.reset and are gone at the next reset or stop.
-- Debug: GigglesDebug "night" "caches" (where each place's rests are, and this round's boxes).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Shared = require(ReplicatedStorage.Shared.Nights.Night2)
local Map = require(script.Parent.Map)
local Props = require(script.Parent.Props)

local Caches = {}

-- Local (x, z) of each place, how far round it to look, and what to look on: the tops of parts
-- with these names, or (floor = true) the rock floor. `gate`: only reachable once that's open.
type Site = {
	name: string,
	x: number,
	z: number,
	r: number,
	parts: { [string]: boolean }?,
	floor: boolean?,
	gate: string?,
	rests: { CFrame }?,
}
local SITES: { Site } = {
	{ name = "the junction crates", x = 67, z = -10.5, r = 5, parts = { Crate = true } },
	{ name = "the camp table", x = -176, z = 86, r = 5, parts = { Table = true } },
	{ name = "the camp stove", x = -178, z = 99, r = 2.5, parts = { Stove = true } },
	{ name = "the geologist's camp", x = 123, z = -60, r = 5, floor = true },
	{ name = "the Black Pool shore", x = 38, z = 84, r = 5, floor = true },
	{ name = "under the Teeth", x = -62, z = 106, r = 8, floor = true },
	{ name = "the powder store crates", x = 76, z = -86, r = 10, parts = { Crate = true }, gate = "Store" },
	{
		name = "the foreman's office",
		x = -26,
		z = -42,
		r = 6,
		parts = { Crate = true, Desk = true },
		gate = "Office",
	},
	{ name = "the yard crates", x = 246, z = 10, r = 5, parts = { Crate = true }, gate = "Shaft" },
}
local GRID = 3 -- (x GRID samples across a top)
local BOX = Vector3.new(1.05, 0.55, 0.75) -- a box of rounds' room (Gun.ammoBox is 0.92 x 0.4 x 0.6)
local PROMPT_CLEAR = 4 -- studs from anything with an E prompt
local SPOT_CLEAR = 3.5 -- ...from where a pickup appears, a coin lies or someone gets back up
local HIDE_CLEAR = 4 -- ...from a hiding place's way in

local O = Shared.Layout.Origin

local Game
local root: Instance
local folder: Folder?
local keep: { { at: Vector3, r: number } } = {}
type Placed = { model: Model, site: string, at: Vector3 }
local placed: { Placed } = {}

local down = RaycastParams.new()
down.FilterType = Enum.RaycastFilterType.Exclude
down.IgnoreWater = false
down.RespectCanCollide = true

local roomQuery = OverlapParams.new()
roomQuery.FilterType = Enum.RaycastFilterType.Exclude
roomQuery.RespectCanCollide = false

local function L(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

local function flatDist(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local function upright(at: Vector3, up: Vector3, yaw: number): CFrame
	local look = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	local f = look - up * look:Dot(up)
	f = if f.Magnitude > 0.01 then f.Unit else Vector3.zAxis
	return CFrame.fromMatrix(at, up:Cross(-f), up, -f)
end

local function posOf(v: any): Vector3?
	if typeof(v) == "Vector3" then
		return v
	elseif typeof(v) == "CFrame" then
		return v.Position
	elseif typeof(v) == "Instance" then
		if v:IsA("BasePart") then
			return v.Position
		elseif v:IsA("Attachment") then
			return v.WorldPosition
		elseif v:IsA("Model") then
			return v:GetPivot().Position
		end
	end
	return nil
end

local function addKeep(v: any, r: number)
	local p = posOf(v)
	if p then
		table.insert(keep, { at = p, r = r })
	end
end

-- Far enough from every prompt, pickup spot, coin, respawn and hiding place.
local function apart(p: Vector3): boolean
	for _, k in keep do
		if (k.at - p).Magnitude < k.r then
			return false
		end
	end
	return true
end

-- Room for the box at `cf` (nothing at all in the way, a plate or a note included), with its
-- four corners on the same surface (`on`: that part, or the rock floor).
local function roomAt(cf: CFrame, on: Instance): boolean
	local box = cf * CFrame.new(0, BOX.Y / 2 + 0.06, 0)
	if #workspace:GetPartBoundsInBox(box, BOX, roomQuery) > 0 then
		return false
	end
	local y = cf.Position.Y
	for _, c in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
		local corner = cf:PointToWorldSpace(Vector3.new(c.X * BOX.X / 2, 0, c.Z * BOX.Z / 2))
		local hit = workspace:Raycast(corner + Vector3.new(0, 1, 0), Vector3.new(0, -1.6, 0), down)
		if not hit or hit.Instance ~= on or math.abs(hit.Position.Y - y) > 0.25 then
			return false
		end
	end
	-- (Head room: not jammed under a beam or a shelf.)
	local up = workspace:Raycast(cf.Position + Vector3.new(0, 0.1, 0), Vector3.new(0, 2.5, 0), down)
	return up == nil
end

local function tryRest(out: { CFrame }, hit: RaycastResult?, on: Instance, yaw: number)
	if not hit or hit.Instance ~= on or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.9 then
		return
	end
	local at = hit.Position
	if Map.inWater(at + Vector3.new(0, 1, 0)) or not apart(at) then
		return
	end
	local cf = upright(at, hit.Normal, yaw)
	if roomAt(cf, on) then
		table.insert(out, cf)
	end
end

local function findRests(site: Site): { CFrame }
	local out: { CFrame } = {}
	local center = L(site.x, 0, site.z)
	if site.floor then
		local ground = Props.floor(L(site.x, 8, site.z), 6)
		local y = if ground then ground.Y else center.Y
		for ring = 0, 3 do
			local rad = site.r * ring / 3
			local n = if ring == 0 then 1 else 6 * ring
			for k = 0, n - 1 do
				local a = k / n * math.pi * 2 + ring * 0.4
				local p = Vector3.new(center.X + math.cos(a) * rad, y + 6, center.Z + math.sin(a) * rad)
				local hit = workspace:Raycast(p, Vector3.new(0, -12, 0), down)
				if hit and hit.Instance == workspace.Terrain then
					tryRest(out, hit, workspace.Terrain, a + 0.9)
				end
			end
		end
		return out
	end
	for _, part in root:GetDescendants() do
		if
			part:IsA("BasePart")
			and site.parts
			and site.parts[part.Name]
			and flatDist(part.Position, center) <= site.r
		then
			local cf, size = part.CFrame, part.Size
			-- (its world footprint, whichever way it's turned)
			local ex = math.abs(cf.RightVector.X) * size.X / 2
				+ math.abs(cf.UpVector.X) * size.Y / 2
				+ math.abs(cf.LookVector.X) * size.Z / 2
			local ez = math.abs(cf.RightVector.Z) * size.X / 2
				+ math.abs(cf.UpVector.Z) * size.Y / 2
				+ math.abs(cf.LookVector.Z) * size.Z / 2
			local ey = math.abs(cf.RightVector.Y) * size.X / 2
				+ math.abs(cf.UpVector.Y) * size.Y / 2
				+ math.abs(cf.LookVector.Y) * size.Z / 2
			local _, yaw, _ = cf:ToEulerAnglesYXZ()
			for i = 0, GRID - 1 do
				for j = 0, GRID - 1 do
					local fx = if GRID > 1 then (i / (GRID - 1)) * 2 - 1 else 0
					local fz = if GRID > 1 then (j / (GRID - 1)) * 2 - 1 else 0
					local p = Vector3.new(
						part.Position.X + fx * math.max(0, ex - 0.6),
						part.Position.Y + ey + 1,
						part.Position.Z + fz * math.max(0, ez - 0.6)
					)
					local hit = workspace:Raycast(p, Vector3.new(0, -2, 0), down)
					tryRest(out, hit, part, yaw + (i - j) * 0.35)
				end
			end
		end
	end
	return out
end

-- Once, after Objectives.init (so every prompt is in place). `data`: Map.Data.
function Caches.build(game_, data: any, nightRoot: Instance)
	Game = game_
	root = nightRoot
	if Game.Gun and Game.Gun.addWhere then
		Game.Gun.addWhere("Night2", Caches.where)
	end
	table.clear(keep)
	for _, d in root:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Parent then
			addKeep(d.Parent, PROMPT_CLEAR)
		end
	end
	for _, list in { data.BatterySpots or {}, data.CoinSpots or {} } do
		for _, v in list do
			addKeep(v, SPOT_CLEAR)
		end
	end
	for _, s in data.LadderSpots or {} do
		addKeep(s.cf, SPOT_CLEAR)
	end
	for _, v in { data.StoreBattery, data.CrowbarSpot, data.WireSpot } do
		addKeep(v, SPOT_CLEAR)
	end
	for _, r in data.Respawns or {} do
		addKeep(r.cf, 5)
	end
	for _, h in data.Lockers or {} do
		addKeep(h.Exit, HIDE_CLEAR)
		addKeep(h.Inside, HIDE_CLEAR)
	end
	for _, c in CollectionService:GetTagged("Coin") do
		addKeep(c, SPOT_CLEAR)
	end
	local filter: { Instance } = {}
	for _, name in { "Round", "Writing" } do
		local f = root:FindFirstChild(name, true)
		if f then
			table.insert(filter, f)
		end
	end
	down.FilterDescendantsInstances = filter
	roomQuery.FilterDescendantsInstances = { workspace.Terrain }
	local found = {}
	for _, site in SITES do
		site.rests = findRests(site)
		table.insert(found, string.format("%s %d", site.name, #(site.rests :: { CFrame })))
	end
	if RunService:IsStudio() then
		print("[Night2] rests for rounds lying out: " .. table.concat(found, ", "))
	end
end

local function clear()
	for _, b in placed do
		b.model:Destroy()
	end
	table.clear(placed)
	if folder then
		folder:Destroy()
		folder = nil
	end
end

-- Each round (Objectives.reset, after Gun.scatter): this round's boxes. Its own dice.
function Caches.reset()
	clear()
	if not Game or not Game.Gun or not Game.Gun.ammoBox then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "Caches"
	f.Parent = root
	folder = f
	local roll = Random.new()
	local cfg = Config.CampRounds or { Min = 2, Max = 3 }
	local open, gated = {}, {}
	for _, site in SITES do
		if site.rests and #site.rests > 0 then
			table.insert(if site.gate then gated else open, site)
		end
	end
	local function shuffle(list: { Site })
		for i = #list, 2, -1 do
			local j = roll:NextInteger(1, i)
			list[i], list[j] = list[j], list[i]
		end
	end
	shuffle(open)
	shuffle(gated)
	-- One somewhere open from the start, then any of the rest.
	local order: { Site } = {}
	if #open > 0 then
		table.insert(order, table.remove(open, 1) :: Site)
	end
	local rest = {}
	for _, s in open do
		table.insert(rest, s)
	end
	for _, s in gated do
		table.insert(rest, s)
	end
	shuffle(rest)
	for _, s in rest do
		table.insert(order, s)
	end
	local want = math.min(#order, roll:NextInteger(cfg.Min, cfg.Max))
	for i = 1, want do
		local site = order[i]
		local rests = site.rests :: { CFrame }
		local cf = rests[roll:NextInteger(1, #rests)] * CFrame.Angles(0, (roll:NextNumber() - 0.5) * 0.4, 0)
		local model = Game.Gun.ammoBox(cf, Config.AmmoBox, f)
		table.insert(placed, { model = model, site = site.name, at = cf.Position })
	end
	if RunService:IsStudio() then
		local where = {}
		for _, b in placed do
			table.insert(where, b.site)
		end
		print(string.format("[Night2] rounds lying out (%d): %s", #placed, table.concat(where, "; ")))
	end
end

function Caches.stop()
	clear()
end

-- GigglesDebug "night" "caches": each place's rests, and this round's boxes (taken or not).
function Caches.debug(): { [string]: any }
	local sites = {}
	for _, s in SITES do
		table.insert(
			sites,
			string.format(
				"%s: %d rests%s",
				s.name,
				if s.rests then #s.rests else 0,
				if s.gate then " (" .. s.gate .. ")" else ""
			)
		)
	end
	local boxes = {}
	for _, b in placed do
		table.insert(
			boxes,
			string.format(
				"%s at (%d, %d)%s",
				b.site,
				math.floor(b.at.X - O.X),
				math.floor(b.at.Z - O.Z),
				if b.model.Parent then "" else " (taken)"
			)
		)
	end
	return { sites = sites, boxes = boxes }
end

-- This round's boxes, as Gun.where lists its own (label, position, taken).
function Caches.where(): { any }
	local out = {}
	for _, b in placed do
		table.insert(out, { label = "Lying out: " .. b.site, position = b.at, taken = b.model.Parent == nil })
	end
	return out
end

return Caches
