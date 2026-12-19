-- ModuleScript → Server.Nights.Career.TownMap
-- The town as the map on screen draws it (2026-12-16, the owner: "maybe you can add a mini map or
-- map as well by pressing m that also shows where other players are at too and a mini map hud";
-- Config.MiniMap and Config.BigMap, client Career/Map). Only listed in Career's PARTS while one of
-- Config's four switches for the marks and the map is on.
--
--   • The picture: GameState attribute CareerMap, a JSON string, written once a town (init, and
--     `rebuild` after every job's new town). World x and z in studs, whole numbers:
--       seed    the town's
--       play    { x0, z0, x1, z1 }: the town's playable box (out.Bounds)
--       roads   { { n = name, w = width, p = { x, z, x, z, ... } }, ... }: Layout's roads, each a
--               line down its middle
--       courts  { { x, z, r }, ... }: the turning circles
--       pads    { { cx, cz, sx, sz, turn }, ... }: paved ground that is no road (the lay-by)
--       park    { cx, cz, sx, sz, turn }
--       boxes   { { cx, cz, sx, sz, turn }, ... }: the buildings' outlines, from above: every
--               house's and landmark's "CareerInside" boxes (out.Houses[i].inside: a storey each,
--               and the garages), less those that lie inside another one (the storey above, the
--               basement below). `turn`: degrees, clockwise seen from above, 0 = sx along world x
--       base    { yard = { x0, z0, x1, z1 }, pads = { ... }, boxes = { ... } }: base camp's fence,
--               its asphalt, and the depot, the container and the sell crate (read off the parts
--               Career/Base built)
--     Nothing a job is about finding out is in it: no loot, nobody who lives, guards, patrols or
--     hunts there, no camera. It is the plan's roads and the buildings' walls.
--   • A stand-in crew member (Studio only; client Career/Crew reads it as it reads a player): a
--     playtest has one player, so `night career map "standin ..."` stands a block figure up that
--     carries the attributes a crew member's marks are read from (Status, Lives, Respawning,
--     CareerDowned, CareerBleedAt). It is in no table of the game's: nothing sees it, shoots it
--     or counts it.
--
-- Studio: `night career map [state | json | standin [<studs> | up | down | dead | out | off]]`
--   state            the picture's counts and its size, the switches, who the marks would be for
--   json             the picture itself
--   standin <studs>  a stand-in that far ahead of you (behind, with a minus; default 30)
--   standin up | down | dead | out   the nearest stand-in's state: on its feet; down and bleeding
--                    (a minute to live); dead with a heart to spare; out of hearts
--   standin off      every stand-in gone

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Layout = require(script.Parent.Neighborhood.Layout)

local TownMap = {}

local ATTR = "CareerMap"
local STAND_IN_TAG = "CareerCrewStandIn" -- (client Career/Crew's)
local INSIDE_SLACK = 0.75 -- studs a box may reach past another and still count as inside it
local BLEED = 60 -- seconds a stand-in that's down has

type Box = { cx: number, cz: number, sx: number, sz: number, turn: number }

local gs = Net.gameState()
local out: any = nil
local ctx: any = nil
local last: { [string]: any }? = nil
local lastBytes = 0

local function whole(n: number): number
	return math.floor(n + 0.5)
end

-- A part seen from above: its middle, its size along its own x and z, and how far it's turned.
local function boxOf(p: BasePart): Box
	local cf = p.CFrame
	local right = cf.RightVector
	return {
		cx = cf.Position.X,
		cz = cf.Position.Z,
		sx = p.Size.X,
		sz = p.Size.Z,
		turn = math.deg(math.atan2(right.Z, right.X)),
	}
end

-- Does `a` lie inside `b` (every corner of it, give or take INSIDE_SLACK)?
local function within(a: Box, b: Box): boolean
	local ta, tb = math.rad(a.turn), math.rad(b.turn)
	local ax, az = Vector2.new(math.cos(ta), math.sin(ta)), Vector2.new(-math.sin(ta), math.cos(ta))
	local bx, bz = Vector2.new(math.cos(tb), math.sin(tb)), Vector2.new(-math.sin(tb), math.cos(tb))
	local from = Vector2.new(a.cx - b.cx, a.cz - b.cz)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local corner = from + ax * (sx * a.sx / 2) + az * (sz * a.sz / 2)
			if
				math.abs(corner:Dot(bx)) > b.sx / 2 + INSIDE_SLACK
				or math.abs(corner:Dot(bz)) > b.sz / 2 + INSIDE_SLACK
			then
				return false
			end
		end
	end
	return true
end

local function packed(b: Box): { number }
	return { whole(b.cx), whole(b.cz), whole(b.sx), whole(b.sz), math.floor(b.turn * 10 + 0.5) / 10 }
end

-- The buildings' outlines: each house's inside boxes, the biggest first, less what lies in one
-- already kept.
local function buildings(): { { number } }
	local list: { { number } } = {}
	for _, house in (if out and typeof(out.Houses) == "table" then out.Houses else {}) :: { any } do
		local boxes: { Box } = {}
		for _, p in
			(if typeof(house) == "table" and typeof(house.inside) == "table" then house.inside else {}) :: { any }
		do
			if typeof(p) == "Instance" and p:IsA("BasePart") and p.Parent then
				table.insert(boxes, boxOf(p))
			end
		end
		table.sort(boxes, function(a, b)
			return a.sx * a.sz > b.sx * b.sz
		end)
		local kept: { Box } = {}
		for _, b in boxes do
			local inside = false
			for _, k in kept do
				if within(b, k) then
					inside = true
					break
				end
			end
			if not inside then
				table.insert(kept, b)
				table.insert(list, packed(b))
			end
		end
	end
	return list
end

-- A plan's rectangle (Layout's Box: local x/z, its two axes, half sizes) in the world.
local function planBox(b: any): { number }
	local o = Shared.Origin
	return {
		whole(o.X + b.c.X),
		whole(o.Z + b.c.Y),
		whole(b.hw * 2),
		whole(b.hd * 2),
		math.floor(math.deg(math.atan2(b.r.Y, b.r.X)) * 10 + 0.5) / 10,
	}
end

local function rectBox(x0: number, z0: number, x1: number, z1: number): { number }
	return { whole((x0 + x1) / 2), whole((z0 + z1) / 2), whole(x1 - x0), whole(z1 - z0), 0 }
end

-- Base camp, off the parts Career/Base built: the fence (Shared.BaseYard), the lot's asphalt, and
-- what stands on it.
local function baseCamp(): { [string]: any }
	local y = Shared.BaseYard
	local base: { [string]: any } = { yard = { y.x0, y.z0, y.x1, y.z1 }, pads = {}, boxes = {} }
	local root = ctx and ctx.root
	local camp = root and root:FindFirstChild("BaseCamp")
	if not camp then
		return base
	end
	local function at(path: { string }): Instance?
		local x: Instance? = camp
		for _, name in path do
			x = x and x:FindFirstChild(name)
		end
		return x
	end
	local pad = at({ "Lot", "Pad" })
	if pad and pad:IsA("BasePart") then
		table.insert(base.pads, packed(boxOf(pad)))
	end
	for _, path in { { "Depot", "Office" }, { "Depot", "Warehouse" }, { "Container", "Body" } } do
		local p = at(path)
		if p and p:IsA("BasePart") then
			table.insert(base.boxes, packed(boxOf(p)))
		end
	end
	local crate = ctx.base and ctx.base.crateCF
	local size = ctx.base and ctx.base.crateSize
	if typeof(crate) == "CFrame" and typeof(size) == "Vector3" then
		local right = crate.RightVector
		table.insert(base.boxes, {
			whole(crate.Position.X),
			whole(crate.Position.Z),
			whole(size.X),
			whole(size.Z),
			math.floor(math.deg(math.atan2(right.Z, right.X)) * 10 + 0.5) / 10,
		})
	end
	return base
end

-- The picture of the town that stands now.
local function picture(): { [string]: any }
	local o = Shared.Origin
	local plan = out and out.Plan
	local pic: { [string]: any } = {
		seed = out and out.Seed,
		roads = {},
		courts = {},
		pads = {},
		boxes = buildings(),
		base = baseCamp(),
	}
	local bounds = out and out.Bounds
	if typeof(bounds) == "table" and typeof(bounds.min) == "Vector3" and typeof(bounds.max) == "Vector3" then
		pic.play = { whole(bounds.min.X), whole(bounds.min.Z), whole(bounds.max.X), whole(bounds.max.Z) }
	end
	if typeof(plan) ~= "table" then
		return pic
	end
	for _, road in plan.roads or {} do
		local points = {}
		for _, p in road.points do
			table.insert(points, whole(o.X + p.X))
			table.insert(points, whole(o.Z + p.Y))
		end
		table.insert(pic.roads, { n = road.name, w = Layout.ROAD_HALF * 2, p = points })
		local court = road.court
		if court then
			table.insert(pic.courts, { whole(o.X + court.c.X), whole(o.Z + court.c.Y), whole(court.r) })
		end
	end
	local lay = Layout.LAYBY
	table.insert(pic.pads, rectBox(o.X + lay.x0, o.Z + lay.z0, o.X + lay.x1, o.Z + lay.z1))
	if typeof(plan.park) == "table" and typeof(plan.park.box) == "table" then
		pic.park = planBox(plan.park.box)
	end
	-- (the Block, Career/Gang's: { x, z, width, depth, turn } like the park's, tinted as a warning)
	if typeof(out.Block) == "table" and typeof(out.Block.map) == "table" then
		pic.block = out.Block.map
	end
	return pic
end

local function wanted(): boolean
	return Config.MiniMap or Config.BigMap
end

local function publish()
	if not wanted() or not out then
		return
	end
	local ok, json = pcall(function()
		local pic = picture()
		last = pic
		return HttpService:JSONEncode(pic)
	end)
	if ok then
		lastBytes = #json
		gs:SetAttribute(ATTR, json)
	else
		warn("[Career] the map's picture failed: " .. tostring(json))
	end
end

function TownMap.init(_game: any, out_: any, ctx_: any)
	out, ctx = out_, ctx_
	publish()
end

-- A new town stands (init.luau's rebuildTown): its picture.
function TownMap.rebuild(out_: any)
	out = out_
	publish()
end

-- The stand-in ---------------------------------------------------------------------------------------

local function standIns(): { Model }
	local list = {}
	for _, m in CollectionService:GetTagged(STAND_IN_TAG) do
		if m:IsA("Model") and m:IsDescendantOf(workspace) then
			table.insert(list, m)
		end
	end
	return list
end

local function buildStandIn(cf: CFrame, name: string): Model
	local m = Instance.new("Model")
	m.Name = "CrewStandIn"
	local function piece(pname: string, size: Vector3, off: Vector3, color: Color3, seen: boolean): Part
		local p = Instance.new("Part")
		p.Name = pname
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Transparency = if seen then 0 else 1
		p.CFrame = cf * CFrame.new(off)
		p.Parent = m
		return p
	end
	local shirt, skin, legs = Color3.fromRGB(66, 112, 168), Color3.fromRGB(196, 170, 140), Color3.fromRGB(52, 56, 64)
	local root = piece("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero, shirt, false)
	piece("Chest", Vector3.new(2, 2, 1), Vector3.zero, shirt, true)
	piece("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0), skin, true)
	piece("Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), shirt, true)
	piece("Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), shirt, true)
	piece("Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0), legs, true)
	piece("Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0), legs, true)
	m.PrimaryPart = root
	m:SetAttribute("CrewName", name)
	m:SetAttribute("Status", "Alive")
	m:SetAttribute("Lives", 3)
	m:SetAttribute("Stood", cf)
	CollectionService:AddTag(m, STAND_IN_TAG)
	m.Parent = workspace
	return m
end

-- The stand-in's state, as a player's attributes would have it; it lies down for all but `up`.
local function setState(m: Model, state: string)
	local stood = m:GetAttribute("Stood")
	local cf = if typeof(stood) == "CFrame" then stood else m:GetPivot()
	m:SetAttribute("Status", if state == "dead" or state == "out" then "Dead" else "Alive")
	m:SetAttribute("Lives", if state == "out" then 0 elseif state == "dead" then 2 else 3)
	m:SetAttribute("Respawning", if state == "dead" then true else nil)
	m:SetAttribute("CareerDowned", if state == "down" then true else nil)
	m:SetAttribute("CareerBleedAt", if state == "down" then workspace:GetServerTimeNow() + BLEED else nil)
	m:PivotTo(if state == "up" then cf else cf * CFrame.new(0, -2.4, 0) * CFrame.Angles(math.rad(90), 0, 0))
end

local function describe(m: Model, from: Vector3?): string
	local at = m:GetPivot().Position
	return string.format(
		"%s · %s%s%s · lives %s · at (%.0f, %.0f, %.0f)%s",
		tostring(m:GetAttribute("CrewName")),
		tostring(m:GetAttribute("Status")),
		if m:GetAttribute("CareerDowned") then " · down" else "",
		if m:GetAttribute("Respawning") then " · getting up" else "",
		tostring(m:GetAttribute("Lives")),
		at.X,
		at.Y,
		at.Z,
		if from then string.format(" · %.0f studs away", (at - from).Magnitude) else ""
	)
end

function TownMap.debug(d: { [string]: any })
	d.map = function(player: Player, arg: any): any
		local words = string.split(tostring(arg or "state"), " ")
		local cmd, a = string.lower(words[1] or ""), words[2]
		local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local from = if myRoot then myRoot.Position else nil
		if cmd == "json" then
			return gs:GetAttribute(ATTR) or "no picture (Config.MiniMap and Config.BigMap are off, or no town)"
		elseif cmd == "standin" then
			if not RunService:IsStudio() then
				return "standin: Studio only"
			end
			local function nearest(): Model?
				local best, bestD = nil, math.huge
				for _, m in standIns() do
					local gap = if from then (m:GetPivot().Position - from).Magnitude else 0
					if gap < bestD then
						best, bestD = m, gap
					end
				end
				return best
			end
			local sub = string.lower(tostring(a or "30"))
			if sub == "off" then
				local n = 0
				for _, m in standIns() do
					m:Destroy()
					n += 1
				end
				return string.format("standin: %d gone", n)
			elseif sub == "up" or sub == "down" or sub == "dead" or sub == "out" then
				local m = nearest()
				if not m then
					return "standin: none (make one first: standin <studs>)"
				end
				setState(m, sub)
				return describe(m, from)
			end
			if not myRoot then
				return "standin: you have no body"
			end
			local look = myRoot.CFrame.LookVector * Vector3.new(1, 0, 1)
			look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
			local p = myRoot.Position + look * (tonumber(sub) or 30)
			local m = buildStandIn(CFrame.lookAt(p, p - look), "Stand-in " .. (#standIns() + 1))
			return describe(m, from)
		end
		-- state
		local who = {}
		for _, p in Players:GetPlayers() do
			table.insert(
				who,
				string.format(
					"%s%s · %s%s · lives %s",
					p.DisplayName,
					if p == player then " (you)" else "",
					tostring(p:GetAttribute("Status")),
					if p:GetAttribute("CareerDowned") then " · down" else "",
					tostring(p:GetAttribute("Lives"))
				)
			)
		end
		for _, m in standIns() do
			table.insert(who, describe(m, from))
		end
		local pic = last
		return {
			Switches = string.format(
				"PlayerMarks %s · TruckMark %s · MiniMap %s · BigMap %s",
				tostring(Config.PlayerMarks),
				tostring(Config.TruckMark),
				tostring(Config.MiniMap),
				tostring(Config.BigMap)
			),
			Seed = pic and pic.seed,
			Roads = pic and #pic.roads,
			Courts = pic and #pic.courts,
			Boxes = pic and #pic.boxes,
			BaseBoxes = pic and #pic.base.boxes,
			Park = pic ~= nil and pic.park ~= nil,
			Bytes = lastBytes,
			Brawl = gs:GetAttribute("CareerBrawl") == true,
			Phase = gs:GetAttribute("CareerPhase"),
			Who = who,
		}
	end
end

return TownMap
