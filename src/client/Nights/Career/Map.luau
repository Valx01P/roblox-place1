-- ModuleScript → Client.Nights.Career.Map
-- The map on screen (2026-12-16, the owner: "maybe you can add a mini map or map as well by
-- pressing m that also shows where other players are at too and a mini map hud"). Config.MiniMap
-- and Config.BigMap; with both off init does nothing.
--
--   • The picture is the server's (GameState CareerMap, server Career/TownMap: a JSON string
--     written once a town): the roads down their middles, the turning circles, the lay-by, the
--     park, the buildings' outlines, and base camp's yard. It is drawn here once a town, as
--     plain frames (a road's stretch, a building, each one turned frame; a circle for a turning
--     circle), and again only when a new town comes or the big map's size changes. Nothing is
--     asked of the world: no ray, no search of the workspace, ever.
--   • What moves is the marks, read each frame from client Career/Crew (the same list its marks
--     on screen are drawn from): you (an arrow, the way you look), the others (a dot: the crew's
--     pale blue, a rival's red; a red dot in a ring that pulses for one who's down; a grey × for
--     one who's dead or out of hearts) and the truck (a small warm block, turned as it stands).
--     Nothing a job is about finding out: no loot, nobody who lives, guards, patrols or hunts.
--   • The drop boxes (2026-12-16, Shared.CareerHaul's DROP_BOXES): the crew's own, like the
--     truck, so they're marked: a small green diamond where each stands (GameState
--     CareerDropBoxes, server Career/DropBoxes: written when they go up, gone when they do). The
--     big map shows them all, and DROP BOX in its key; the minimap those in its reach and,
--     when none is, the nearest one held at its edge on the side it lies.
--   • The minimap (Config.MiniMap): the screen's bottom right corner on a keyboard-and-mouse
--     screen (Config.MiniMapCorner, 2026-12-17: client UI/Corner has where, and what's beside
--     it); with that off, or on a touch screen, the top left corner, under Roblox's own buttons
--     (in a town brawl under its board, or beside it on a small screen). North is at the top and
--     you're in the middle; RADIUS studs each way (BASE_RADIUS at base camp, whose yard is
--     small). A mark further off than that is held at the map's edge, smaller, on the side it
--     lies. Smaller on a small screen.
--   • The big map (Config.BigMap): M, a pad's View button, or a click or a tap on the minimap
--     (with the minimap off, a MAP chip in its corner on a touch screen) opens the whole town in
--     the middle of the screen, between Roblox's own bar and the hotbar, with its roads' names
--     (base camp's yard while you're in it); the same again, or a click or a tap on it, shuts it. It holds nothing still: you go on walking
--     and looking under it, the pointer stays as it was, and any other panel draws over it.
--   • Shown in a career round while you're in it, alive or down; not in the lobby, an intro or
--     a cutscene.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Defenses = require(ReplicatedStorage.Shared.CareerDefenses)
local Net = require(ReplicatedStorage.Shared.Net)
local Crew = require(script.Parent.Crew)
local Corner = require(script.Parent.Parent.Parent.UI.Corner)
local Cutscene = require(script.Parent.Parent.Parent.Cutscene)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)

local Map = {}

local ATTR = "CareerMap"
local BOXES_ATTR = "CareerDropBoxes" -- (server Career/DropBoxes: JSON, the world [x, z] of each)
local KEY = Enum.KeyCode.M
local PAD = Enum.KeyCode.ButtonSelect -- (a pad's View button: nothing else of the game's is on it)
local ACTION = "CareerBigMap"

local MINI = 172 -- px, the minimap's panel (on a tall screen; MINI_SMALL below)
local INSET = 4 -- px between the panel's edge and the map in it
local RADIUS = 180 -- studs from you to the minimap's edge
local BASE_RADIUS = 90 -- (at base camp: its yard is 150 studs long)
local MINI_AT = Vector2.new(24, 64) -- (under Roblox's own buttons)
local EDGE = 7 -- px in from a map's edge a far mark is held at
local BIG_MAX, BIG_MIN = 980, 560 -- px, the big map's width at the most; and before it gives way to a brawl's board
local HEAD, FOOT = 34, 26 -- px over and under the big map: its name, what the marks are
local BASE_ROOM = 22 -- studs round base camp's fence in its own view
local TOWN_ROOM = 60 -- studs round the town's roads and buildings in the big map
local BAR, HOTBAR = 6, 96 -- px the big map keeps under Roblox's own bar and over the hotbar

local C = Theme.Colors
local K = Crew.Colors
local GROUND = Color3.fromRGB(21, 24, 22)
local PARK = Color3.fromRGB(32, 44, 34)
local BLOCK = Color3.fromRGB(70, 28, 26) -- (the Block, Career/Gang's street: a dull red under its road and roofs)
local PAVED = Color3.fromRGB(50, 49, 48)
local ROAD = Color3.fromRGB(72, 70, 68)
local BUILDING = Color3.fromRGB(132, 122, 108)
local NAME = Color3.fromRGB(178, 170, 156)
local GOLD = Color3.fromRGB(255, 196, 90) -- (the hotbar's key caps)
local DROP_BOX = Color3.fromRGB(92, 232, 150) -- (the green of a drop box's beacon)
-- (2026-12-18, Shared.CareerDefenses' SCANNER: the police scanner's marks, a police car each.)
local POLICE = Color3.fromRGB(86, 150, 255)
local POLICE_ATTR = "CareerPoliceCars" -- (server Career/Scanner: JSON, [x, z, heading, lights] a car)
local GLYPH = Enum.Font.BuilderSansBold

type View = { x0: number, z0: number, scale: number } -- world x/z → px: (x - x0) * scale
type Pin = { holder: Frame, dot: Frame, ring: Frame, ringStroke: UIStroke, sign: TextLabel }
type Layer = { frame: Frame, me: TextLabel, truck: Frame, pins: { Pin }, boxes: { Frame }, police: { Frame } }

local player = Players.LocalPlayer
local gs = Net.gameState()
local pic: any = nil -- the picture, decoded (nil: none yet)
local picSerial = 0
local townBox: { number }? = nil -- { x0, z0, x1, z1 }: what the big map shows of the town
local dropBoxes: { Vector3 } = {} -- where the town's drop boxes stand (none: {})
local policeCars: { number } = {} -- the scanner's cars, four numbers each (none: {})

-- The picture -----------------------------------------------------------------------------------------

-- The town's own box: its roads, turning circles, lay-by, park and buildings and TOWN_ROOM studs
-- round them, no further than the ground you can walk on (the playable box reaches a long way
-- past the last house: the map would be half empty).
local function boxOfTown(d: any): { number }?
	local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
	local function take(x: any, z: any, rx: number, rz: number)
		if typeof(x) == "number" and typeof(z) == "number" then
			x0, z0 = math.min(x0, x - rx), math.min(z0, z - rz)
			x1, z1 = math.max(x1, x + rx), math.max(z1, z + rz)
		end
	end
	local function slabOf(b: any)
		if typeof(b) == "table" and #b >= 5 then
			local t = math.rad(b[5])
			local c, s = math.abs(math.cos(t)), math.abs(math.sin(t))
			take(b[1], b[2], (c * b[3] + s * b[4]) / 2, (s * b[3] + c * b[4]) / 2)
		end
	end
	for _, r in if typeof(d.roads) == "table" then d.roads else {} do
		local p = if typeof(r) == "table" then r.p else nil
		local wide = (if typeof(r) == "table" then tonumber(r.w) else nil) or 22
		for i = 1, if typeof(p) == "table" then #p // 2 else 0 do
			take(p[2 * i - 1], p[2 * i], wide / 2, wide / 2)
		end
	end
	for _, ct in if typeof(d.courts) == "table" then d.courts else {} do
		if typeof(ct) == "table" and #ct >= 3 then
			take(ct[1], ct[2], ct[3], ct[3])
		end
	end
	for _, list in { d.pads, d.boxes, { d.park } } do
		for _, b in if typeof(list) == "table" then list else {} do
			slabOf(b)
		end
	end
	if x0 > x1 then
		return nil
	end
	x0, z0, x1, z1 = x0 - TOWN_ROOM, z0 - TOWN_ROOM, x1 + TOWN_ROOM, z1 + TOWN_ROOM
	local play = d.play
	if typeof(play) == "table" and #play >= 4 then
		x0, z0 = math.max(x0, play[1]), math.max(z0, play[2])
		x1, z1 = math.min(x1, play[3]), math.min(z1, play[4])
	end
	return { x0, z0, x1, z1 }
end

local function readPicture()
	local raw = gs:GetAttribute(ATTR)
	local ok, data = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	pic = if typeof(raw) == "string" and ok and typeof(data) == "table" then data else nil
	local found, box = pcall(function()
		return if pic then boxOfTown(pic) else nil
	end)
	townBox = if found then box else nil
	picSerial += 1
end

local function readBoxes()
	local raw = gs:GetAttribute(BOXES_ATTR)
	local list: { Vector3 } = {}
	local ok, data = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if typeof(raw) == "string" and ok and typeof(data) == "table" then
		for _, b in data do
			if typeof(b) == "table" and typeof(b[1]) == "number" and typeof(b[2]) == "number" then
				table.insert(list, Vector3.new(b[1], 0, b[2]))
			end
		end
	end
	dropBoxes = list
end

-- Is `at` in base camp's yard (or just outside its fence)?
local function inYard(at: Vector3?): boolean
	local base = if pic then pic.base else nil
	local yard = if typeof(base) == "table" then base.yard else nil
	if typeof(yard) ~= "table" or #yard < 4 or not at then
		return false
	end
	local m = BASE_ROOM
	return at.X > yard[1] - m and at.X < yard[3] + m and at.Z > yard[2] - m and at.Z < yard[4] + m
end

-- One turned rectangle: its middle and size in studs, `turn` degrees clockwise.
local function slab(
	parent: Instance,
	view: View,
	cx: number,
	cz: number,
	sx: number,
	sz: number,
	turn: number,
	color: Color3,
	z: number
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset((cx - view.x0) * view.scale, (cz - view.z0) * view.scale)
	f.Size = UDim2.fromOffset(math.max(1, sx * view.scale), math.max(1, sz * view.scale))
	f.Rotation = turn
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function slabs(parent: Instance, view: View, list: any, color: Color3, z: number)
	if typeof(list) ~= "table" then
		return
	end
	for _, b in list do
		if typeof(b) == "table" and #b >= 5 then
			slab(parent, view, b[1], b[2], b[3], b[4], b[5], color, z)
		end
	end
end

-- A road: a turned frame a stretch. Where two stretches meet at an angle each runs on past the
-- joint by half the road's width × tan(half the angle), so their outer edges meet and the bend
-- has no notch (a square corner: half the width). `named`: its name along its longest stretch,
-- if it fits there.
local function road(parent: Instance, view: View, r: any, named: boolean)
	local p = r.p
	if typeof(p) ~= "table" or #p < 4 then
		return
	end
	local n = #p // 2
	local half = (tonumber(r.w) or 22) / 2
	local closed = n > 2 and p[1] == p[2 * n - 1] and p[2] == p[2 * n]
	local dirs: { any } = {}
	for i = 1, n - 1 do
		local dx, dz = p[2 * i + 1] - p[2 * i - 1], p[2 * i + 2] - p[2 * i]
		local len = math.sqrt(dx * dx + dz * dz)
		dirs[i] = if len > 0.01 then { dx / len, dz / len, len } else false
	end
	local function past(a: any, b: any): number
		if not a or not b then
			return 0
		end
		local cos = math.clamp(a[1] * b[1] + a[2] * b[2], -1, 1)
		if cos < -0.99 then
			return 0
		end
		return half * math.min(1, math.sqrt((1 - cos) / (1 + cos)))
	end
	local longest, longestAt = 0, 0
	for i = 1, n - 1 do
		local d = dirs[i]
		if not d then
			continue
		end
		local before = if i > 1 then dirs[i - 1] elseif closed then dirs[n - 1] else nil
		local after = if i < n - 1 then dirs[i + 1] elseif closed then dirs[1] else nil
		local a, b = past(before, d), past(d, after)
		local mx = (p[2 * i - 1] + p[2 * i + 1]) / 2 + d[1] * (b - a) / 2
		local mz = (p[2 * i] + p[2 * i + 2]) / 2 + d[2] * (b - a) / 2
		-- (a px over, so no hairline shows between two stretches)
		local f = slab(parent, view, mx, mz, d[3] + a + b, half * 2, math.deg(math.atan2(d[2], d[1])), ROAD, 3)
		f.Size = UDim2.fromOffset(f.Size.X.Offset + 1, f.Size.Y.Offset)
		if d[3] > longest then
			longest, longestAt = d[3], i
		end
	end
	local name = r.n
	if named and typeof(name) == "string" and longestAt > 0 then
		local d = dirs[longestAt]
		local size = math.clamp(math.floor(half * 2 * view.scale + 3), 10, 13)
		if longest * view.scale >= #name * size * 0.52 + 6 then
			local i = longestAt
			local turn = math.deg(math.atan2(d[2], d[1]))
			if turn > 90 then
				turn -= 180
			elseif turn <= -90 then
				turn += 180
			end
			Theme.new("TextLabel", {
				Name = "RoadName",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(
					((p[2 * i - 1] + p[2 * i + 1]) / 2 - view.x0) * view.scale,
					((p[2 * i] + p[2 * i + 2]) / 2 - view.z0) * view.scale
				),
				Size = UDim2.fromOffset(longest * view.scale, size + 4),
				Rotation = turn,
				BackgroundTransparency = 1,
				Font = Theme.Title,
				TextSize = size,
				TextColor3 = NAME,
				TextTransparency = 0.1,
				Text = string.upper(name),
				ZIndex = 5,
				Parent = parent,
			})
		end
	end
end

-- The whole picture into `parent`, a frame whose top left corner is the view's (x0, z0).
local function draw(parent: Instance, view: View, named: boolean)
	local d = pic
	if typeof(d) ~= "table" then
		return
	end
	if typeof(d.park) == "table" and #d.park >= 5 then
		slab(parent, view, d.park[1], d.park[2], d.park[3], d.park[4], d.park[5], PARK, 1)
	end
	if typeof(d.block) == "table" and #d.block >= 5 then
		slab(parent, view, d.block[1], d.block[2], d.block[3], d.block[4], d.block[5], BLOCK, 1)
	end
	slabs(parent, view, d.pads, PAVED, 2)
	if typeof(d.roads) == "table" then
		for _, r in d.roads do
			if typeof(r) == "table" then
				road(parent, view, r, named)
			end
		end
	end
	if typeof(d.courts) == "table" then
		for _, ct in d.courts do
			if typeof(ct) == "table" and #ct >= 3 then
				local disc = slab(parent, view, ct[1], ct[2], ct[3] * 2, ct[3] * 2, 0, ROAD, 3)
				Theme.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = disc })
			end
		end
	end
	slabs(parent, view, d.boxes, BUILDING, 4)
	-- (the town's edge: a thin line where the ground you can walk on stops)
	local play = d.play
	if typeof(play) == "table" and #play >= 4 then
		local edge = slab(
			parent,
			view,
			(play[1] + play[3]) / 2,
			(play[2] + play[4]) / 2,
			play[3] - play[1],
			play[4] - play[2],
			0,
			GROUND,
			0
		)
		edge.BackgroundTransparency = 1
		Theme.stroke(edge, C.Stroke, 1, 0.3)
	end
	-- Base camp: its asphalt, the depot, the container and the crate, and the fence round them.
	local base = d.base
	if typeof(base) == "table" then
		slabs(parent, view, base.pads, PAVED, 2)
		slabs(parent, view, base.boxes, BUILDING, 4)
		local y = base.yard
		if typeof(y) == "table" and #y >= 4 then
			local fence =
				slab(parent, view, (y[1] + y[3]) / 2, (y[2] + y[4]) / 2, y[3] - y[1], y[4] - y[2], 0, GROUND, 0)
			fence.BackgroundTransparency = 1
			Theme.stroke(fence, C.Muted, 1, 0.35)
		end
	end
end

-- The marks ------------------------------------------------------------------------------------------

local function newPin(parent: Instance): Pin
	local holder = Theme.new("Frame", {
		Name = "Pin",
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 2,
		Parent = parent,
	})
	local ring = Theme.new("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = holder,
	})
	Theme.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = ring })
	local ringStroke = Theme.new("UIStroke", { Color = K.Down, Thickness = 1.5, Parent = ring })
	local dot = Theme.new("Frame", {
		Name = "Dot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(8, 8),
		BorderSizePixel = 0,
		Parent = holder,
	})
	Theme.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = dot })
	Theme.new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.45, Parent = dot })
	local sign = Theme.new("TextLabel", {
		Name = "Sign",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(20, 20),
		BackgroundTransparency = 1,
		Font = GLYPH,
		TextSize = 18,
		TextColor3 = K.Gone,
		TextStrokeColor3 = Color3.new(0, 0, 0),
		TextStrokeTransparency = 0.5,
		Text = "×",
		Visible = false,
		Parent = holder,
	})
	return { holder = holder, dot = dot, ring = ring, ringStroke = ringStroke, sign = sign }
end

-- A map's marks: a frame over its picture, the same size as the map.
local function newLayer(parent: Instance, big: boolean): Layer
	local frame = Theme.new("Frame", {
		Name = "Marks",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = parent,
	})
	local truck = Theme.new("Frame", {
		Name = "Truck",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = K.Truck,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 1,
		Parent = frame,
	})
	Theme.new("UICorner", { CornerRadius = UDim.new(0, 2), Parent = truck })
	Theme.new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.4, Parent = truck })
	local me = Theme.new("TextLabel", {
		Name = "You",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(24, 24),
		BackgroundTransparency = 1,
		Font = GLYPH,
		TextSize = if big then 20 else 18,
		TextColor3 = K.Me,
		TextStrokeColor3 = Color3.new(0, 0, 0),
		TextStrokeTransparency = 0.35,
		Text = "▲",
		Visible = false,
		ZIndex = 3,
		Parent = frame,
	})
	return { frame = frame, me = me, truck = truck, pins = {}, boxes = {}, police = {} }
end

-- A drop box's mark: a small green diamond.
local function newBoxPin(parent: Instance): Frame
	local f = Theme.new("Frame", {
		Name = "DropBox",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(7, 7),
		Rotation = 45,
		BackgroundColor3 = DROP_BOX,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 1,
		Parent = parent,
	})
	Theme.new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.4, Parent = f })
	return f
end

-- The police scanner (Shared.CareerDefenses' SCANNER): the cars the server lists while somebody
-- in the crew has the perk (server Career/Scanner).
local function readPolice()
	local list: { number } = {}
	local raw = if Defenses.SCANNER then gs:GetAttribute(POLICE_ATTR) else nil
	if typeof(raw) == "string" then
		local ok, d = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and typeof(d) == "table" then
			for _, v in d do
				if typeof(v) == "number" then
					table.insert(list, v)
				end
			end
		end
	end
	policeCars = list
end

-- A police car's mark: a small blue bar, turned the way the car points.
local function newPolicePin(parent: Instance): Frame
	local f = Theme.new("Frame", {
		Name = "Police",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(10, 6),
		BackgroundColor3 = POLICE,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
		Parent = parent,
	})
	Theme.new("UICorner", { CornerRadius = UDim.new(0, 2), Parent = f })
	Theme.new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.3, Parent = f })
	return f
end

-- (x, y) held inside a w × h map, EDGE px in: its own place, or the edge on the side it lies.
local function held(x: number, y: number, w: number, h: number): (number, number, boolean)
	local cx, cy = w / 2, h / 2
	local dx, dy = x - cx, y - cy
	local hx, hy = cx - EDGE, cy - EDGE
	if math.abs(dx) <= hx and math.abs(dy) <= hy then
		return x, y, false
	end
	local k = math.min(hx / math.max(math.abs(dx), 1e-3), hy / math.max(math.abs(dy), 1e-3))
	return cx + dx * k, cy + dy * k, true
end

-- The marks of a map `w` × `h` px whose picture's corner sits at (ox, oy) in it.
local function mark(layer: Layer, view: View, ox: number, oy: number, w: number, h: number, big: boolean)
	local function at(p: Vector3): (number, number, boolean)
		return held((p.X - view.x0) * view.scale + ox, (p.Z - view.z0) * view.scale + oy, w, h)
	end
	-- You.
	local mine, heading = Crew.me()
	if mine then
		local x, y = at(mine)
		layer.me.Position = UDim2.fromOffset(x, y)
		layer.me.Rotation = heading
	end
	layer.me.Visible = mine ~= nil
	-- The truck.
	local cf = Crew.truck()
	if cf then
		local x, y, far = at(cf.Position)
		local look = cf.LookVector
		local long = math.max(if big then 9 else 8, 22 * view.scale)
		layer.truck.Position = UDim2.fromOffset(x, y)
		layer.truck.Size = if far then UDim2.fromOffset(6, 6) else UDim2.fromOffset(long, math.max(5, long * 0.5))
		layer.truck.Rotation = if far then 0 else math.deg(math.atan2(look.Z, look.X))
		-- (close in, the truck is its own outline and you may stand in it: see-through)
		layer.truck.BackgroundTransparency = if far then 0.25 elseif long > 16 then 0.6 else 0
	end
	layer.truck.Visible = cf ~= nil
	-- The drop boxes: each in its place; on the minimap one out of reach isn't shown, but for
	-- the nearest when none is in reach (held at the edge, smaller: the way to it).
	local nearest, nearestD = 0, math.huge
	local anyIn = false
	local shownBox = 0
	for i, p in dropBoxes do
		local x, y, far = at(p)
		if mine then
			local d = (Vector3.new(mine.X, 0, mine.Z) - p).Magnitude
			if d < nearestD then
				nearest, nearestD = i, d
			end
		end
		if not far then
			anyIn = true
			shownBox += 1
			local pin = layer.boxes[shownBox]
			if not pin then
				pin = newBoxPin(layer.frame)
				layer.boxes[shownBox] = pin
			end
			pin.Position = UDim2.fromOffset(x, y)
			pin.Size = if big then UDim2.fromOffset(8, 8) else UDim2.fromOffset(7, 7)
			pin.BackgroundTransparency = 0
			pin.Visible = true
		end
	end
	if not anyIn and nearest > 0 then
		local x, y = at(dropBoxes[nearest])
		shownBox += 1
		local pin = layer.boxes[shownBox]
		if not pin then
			pin = newBoxPin(layer.frame)
			layer.boxes[shownBox] = pin
		end
		pin.Position = UDim2.fromOffset(x, y)
		pin.Size = UDim2.fromOffset(5, 5)
		pin.BackgroundTransparency = 0.2
		pin.Visible = true
	end
	for i = shownBox + 1, #layer.boxes do
		layer.boxes[i].Visible = false
	end
	-- The police cars, with the scanner: each where it is; one off the map is held at its edge,
	-- smaller. Lights on (on a call): bright, and it blinks. Off (parked or going home): dim.
	local shownCar = 0
	local blink = os.clock() % 0.6 < 0.3
	for i = 1, #policeCars - 3, 4 do
		local x, y, far = at(Vector3.new(policeCars[i], 0, policeCars[i + 1]))
		local lit = policeCars[i + 3] == 1
		shownCar += 1
		local pin = layer.police[shownCar]
		if not pin then
			pin = newPolicePin(layer.frame)
			layer.police[shownCar] = pin
		end
		pin.Position = UDim2.fromOffset(x, y)
		pin.Size = if far
			then UDim2.fromOffset(6, 6)
			elseif big then UDim2.fromOffset(12, 7)
			else UDim2.fromOffset(10, 6)
		pin.Rotation = if far then 0 else policeCars[i + 2]
		pin.BackgroundColor3 = if lit and blink then Color3.new(1, 1, 1) else POLICE
		pin.BackgroundTransparency = if lit then 0 else 0.45
		pin.Visible = true
	end
	for i = shownCar + 1, #layer.police do
		layer.police[i].Visible = false
	end
	-- The others.
	local n = 0
	local pulse = (os.clock() % 1.2) / 1.2
	for _, o in Crew.others() do
		n += 1
		local pin = layer.pins[n]
		if not pin then
			pin = newPin(layer.frame)
			layer.pins[n] = pin
		end
		local x, y, far = at(o.at)
		local gone = o.state == "dead" or o.state == "out"
		local down = o.state == "down"
		local size = if far then 5 elseif down then 9 else 8
		pin.holder.Position = UDim2.fromOffset(x, y)
		pin.dot.Visible = not gone
		pin.dot.Size = UDim2.fromOffset(size, size)
		pin.dot.BackgroundColor3 = if down then K.Down elseif o.rival then K.Rival else K.Crew
		pin.dot.BackgroundTransparency = if far then 0.2 else 0
		pin.sign.Visible = gone
		pin.sign.TextSize = if far then 13 else 18
		pin.ring.Visible = down
		if down then
			local d = 10 + 14 * pulse
			pin.ring.Size = UDim2.fromOffset(d, d)
			pin.ringStroke.Transparency = 0.1 + 0.9 * pulse
		end
		pin.holder.Visible = true
	end
	for i = n + 1, #layer.pins do
		layer.pins[i].holder.Visible = false
	end
end

-- Init -----------------------------------------------------------------------------------------------

-- In a career round, in it (alive or down), with a picture to show and no cutscene over it.
local function shown(): boolean
	return pic ~= nil and Crew.inSession() and not Cutscene.active()
end

local function keyName(key: Enum.KeyCode): string
	local ok, letter = pcall(function()
		return UserInputService:GetStringForKeyCode(key)
	end)
	return if ok and typeof(letter) == "string" and letter ~= "" then string.upper(letter) else key.Name
end

function Map.init()
	if not (Config.MiniMap or Config.BigMap) then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	gs:GetAttributeChangedSignal(ATTR):Connect(readPicture)
	readPicture()
	gs:GetAttributeChangedSignal(BOXES_ATTR):Connect(readBoxes)
	readBoxes()
	gs:GetAttributeChangedSignal(POLICE_ATTR):Connect(readPolice)
	readPolice()

	local toggle: () -> () = function() end

	-- The minimap -------------------------------------------------------------------------------
	local miniGui = Theme.screen("CareerMap", 3)
	local mini: TextButton? = nil
	local miniScale: UIScale? = nil
	local miniWorld: Frame? = nil
	local miniLayer: Layer? = nil
	local miniDrawn, miniRadius = -1, RADIUS
	local miniView: View = { x0 = 0, z0 = 0, scale = (MINI / 2 - INSET) / RADIUS }
	local miniSide = MINI - INSET * 2
	if Config.MiniMap then
		local panel = Theme.new("TextButton", {
			Name = "Mini",
			Position = UDim2.fromOffset(MINI_AT.X, MINI_AT.Y),
			Size = UDim2.fromOffset(MINI, MINI),
			BackgroundColor3 = C.Panel,
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Selectable = false,
			Text = "",
			Visible = false,
			Parent = miniGui,
		})
		Theme.corner(panel, 10)
		Theme.stroke(panel)
		miniScale = Theme.new("UIScale", { Parent = panel })
		local clip = Theme.new("Frame", {
			Name = "Map",
			Position = UDim2.fromOffset(INSET, INSET),
			Size = UDim2.fromOffset(miniSide, miniSide),
			BackgroundColor3 = GROUND,
			BackgroundTransparency = 0.1,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			Parent = panel,
		})
		miniWorld = Theme.new("Frame", {
			Name = "Town",
			Size = UDim2.fromOffset(1, 1),
			BackgroundTransparency = 1,
			Parent = clip,
		})
		miniLayer = newLayer(clip, false)
		Theme.label({
			Name = "North",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, INSET + 1),
			Size = UDim2.fromOffset(14, 12),
			Font = Theme.Bold,
			TextSize = 10,
			TextColor3 = C.Muted,
			TextStrokeTransparency = 0.6,
			Text = "N",
			ZIndex = 7,
			Parent = panel,
		})
		if Config.BigMap and not Theme.isTouch() then
			-- (the big map's key, as the hotbar's chips say theirs)
			local cap = Theme.label({
				Name = "Key",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -(INSET + 3), 1, -(INSET + 3)),
				Size = UDim2.fromOffset(18, 16),
				BackgroundColor3 = C.PanelLight,
				BackgroundTransparency = 0.1,
				Font = Theme.Bold,
				TextSize = 11,
				TextColor3 = GOLD,
				TextWrapped = false,
				Text = keyName(KEY),
				ZIndex = 7,
				Parent = panel,
			})
			Theme.corner(cap, 4)
			Theme.stroke(cap, C.Muted, 1)
		end
		panel.Activated:Connect(function()
			toggle()
		end)
		mini = panel
	end

	-- The big map -------------------------------------------------------------------------------
	local bigGui: ScreenGui? = nil
	local bigPanel: TextButton? = nil
	local bigBody: Frame? = nil
	local bigTown: Frame? = nil
	local bigLayer: Layer? = nil
	local bigLegend: TextLabel? = nil
	local bigView: View = { x0 = 0, z0 = 0, scale = 1 }
	local bigW, bigH = 0, 0
	local bigKey = ""
	local open = false
	local chip: TextButton? = nil
	if Config.BigMap then
		local screen = Theme.screen("CareerMapBig", 8)
		screen.Enabled = false
		bigGui = screen
		local panel = Theme.new("TextButton", {
			Name = "Big",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundColor3 = C.Panel,
			BackgroundTransparency = 0.08,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Selectable = false,
			Text = "",
			Parent = screen,
		})
		Theme.corner(panel, 10)
		Theme.stroke(panel)
		Theme.label({
			Name = "Title",
			Position = UDim2.fromOffset(14, 5),
			Size = UDim2.fromOffset(200, 26),
			Font = Theme.Title,
			TextSize = 21,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "MAP",
			Parent = panel,
		})
		Theme.label({
			Name = "Close",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 9),
			Size = UDim2.fromOffset(200, 18),
			Font = Theme.Bold,
			TextSize = 11,
			TextColor3 = C.Muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = if Theme.isTouch() then "TAP TO CLOSE" else keyName(KEY) .. "  ·  CLOSE",
			Parent = panel,
		})
		local body = Theme.new("Frame", {
			Name = "Map",
			Position = UDim2.fromOffset(INSET * 2, HEAD),
			BackgroundColor3 = GROUND,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			Parent = panel,
		})
		Theme.label({
			Name = "North",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 3),
			Size = UDim2.fromOffset(16, 14),
			Font = Theme.Bold,
			TextSize = 11,
			TextColor3 = C.Muted,
			Text = "N",
			ZIndex = 7,
			Parent = body,
		})
		bigLegend = Theme.label({
			Name = "Legend",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 14, 1, -5),
			Size = UDim2.new(1, -28, 0, 16),
			Font = Theme.Bold,
			TextSize = 11,
			TextColor3 = C.Muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = false,
			Text = "",
			Parent = panel,
		})
		bigLayer = newLayer(body, true)
		bigPanel, bigBody = panel, body
		panel.Activated:Connect(function()
			toggle()
		end)
		if not Config.MiniMap and Theme.isTouch() then
			-- (No minimap to tap, and no key: the big map's own chip, in the minimap's corner.)
			local c = Theme.new("TextButton", {
				Name = "MapChip",
				Position = UDim2.fromOffset(MINI_AT.X, MINI_AT.Y),
				Size = UDim2.fromOffset(56, 30),
				BackgroundColor3 = C.Panel,
				BackgroundTransparency = 0.2,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Selectable = false,
				Font = Theme.Bold,
				TextSize = 12,
				TextColor3 = C.Text,
				Text = "MAP",
				Visible = false,
				Parent = miniGui,
			})
			Theme.corner(c, 8)
			Theme.stroke(c, C.Stroke, 2)
			c.Activated:Connect(function()
				toggle()
			end)
			chip = c
		end
	end

	-- A town brawl's board while it's up (client Career/Brawl's, in the same corner): the minimap
	-- sits under it and the big map beside it. Looked up four times a second.
	local boardNow: GuiObject? = nil
	local boardT = -1
	local function brawlBoard(): GuiObject?
		local now = os.clock()
		if now - boardT > 0.25 then
			boardT = now
			local screen = playerGui:FindFirstChild("CareerBrawl")
			local board = screen and screen:FindFirstChild("Board")
			boardNow = if screen
					and screen:IsA("ScreenGui")
					and screen.Enabled
					and board
					and board:IsA("GuiObject")
					and board.Visible
				then board
				else nil
		end
		return boardNow
	end

	-- What the big map shows: base camp's yard while you stand in it, else the town.
	local function bigRect(): (string, number, number, number, number)
		local d = pic
		if inYard((Crew.me())) then
			local yard, m = d.base.yard, BASE_ROOM
			return "base", yard[1] - m, yard[2] - m, yard[3] + m, yard[4] + m
		end
		local box = townBox
		if box then
			return "town", box[1], box[2], box[3], box[4]
		end
		local play = d and d.play
		if typeof(play) == "table" and #play >= 4 then
			return "town", play[1], play[2], play[3], play[4]
		end
		return "town", 3280, -720, 4940, 540 -- (Layout's PLAY box: a picture that came without one)
	end

	-- The big map's size and picture, for the view and the screen as they are now: drawn again
	-- only when one of them, or the town, has changed.
	local function fitBig()
		local panel, body, layer = bigPanel, bigBody, bigLayer
		local cam = workspace.CurrentCamera
		if not panel or not body or not layer or not cam then
			return
		end
		local kind, x0, z0, x1, z1 = bigRect()
		local vp = cam.ViewportSize
		local touch = Theme.isTouch()
		-- (Between Roblox's own bar and the hotbar; a touch screen has no hotbar keys to keep clear.)
		local top = GuiService:GetGuiInset().Y + BAR
		local bottom = if touch then 12 else HOTBAR
		local side = if touch then 12 else 55
		local board = if touch then nil else brawlBoard()
		if board then
			side = math.max(side, board.Position.X.Offset + board.AbsoluteSize.X + 12)
		end
		local roomW = math.min(BIG_MAX, math.max(vp.X - side * 2, math.min(BIG_MIN, vp.X - 24)))
		local roomH = vp.Y - top - bottom - HEAD - FOOT
		local scale = math.max(0.05, math.min(roomW / (x1 - x0), roomH / (z1 - z0)))
		local w, h = math.floor((x1 - x0) * scale), math.floor((z1 - z0) * scale)
		local key = string.format("%d|%s|%d|%d|%.0f|%.0f|%.0f|%.0f", picSerial, kind, w, h, x0, z0, vp.X, vp.Y)
		if key == bigKey then
			return
		end
		bigKey = key
		bigView = { x0 = x0, z0 = z0, scale = scale }
		bigW, bigH = w, h
		panel.Position = UDim2.fromOffset(math.floor(vp.X / 2), math.floor(top + (vp.Y - top - bottom) / 2))
		panel.Size = UDim2.fromOffset(w + INSET * 4, h + HEAD + FOOT)
		body.Size = UDim2.fromOffset(w, h)
		if bigTown then
			bigTown:Destroy()
		end
		local town = Theme.new("Frame", {
			Name = "Town",
			Size = UDim2.fromOffset(1, 1),
			BackgroundTransparency = 1,
			Parent = body,
		})
		bigTown = town
		draw(town, bigView, true)
	end

	local function legend()
		local label = bigLegend
		if not label then
			return
		end
		local function swatch(color: Color3, sign: string, word: string): string
			return string.format('<font color="#%s">%s</font>  %s', color:ToHex(), sign, word)
		end
		local parts = { swatch(K.Me, "▲", "YOU") }
		if Crew.inBrawl() then
			table.insert(parts, swatch(K.Rival, "●", "RIVALS"))
			table.insert(parts, swatch(K.Gone, "×", "DOWN"))
		else
			table.insert(parts, swatch(K.Crew, "●", "CREW"))
			table.insert(parts, swatch(K.Down, "●", "DOWN"))
			table.insert(parts, swatch(K.Gone, "×", "DEAD"))
		end
		table.insert(parts, swatch(K.Truck, "■", "TRUCK"))
		if #dropBoxes > 0 then
			table.insert(parts, swatch(DROP_BOX, "◆", "DROP BOX"))
		end
		if #policeCars > 0 then
			table.insert(parts, swatch(POLICE, "▬", "POLICE"))
		end
		label.Text = table.concat(parts, "      ")
	end
	gs:GetAttributeChangedSignal(BOXES_ATTR):Connect(function()
		readBoxes() -- (whichever of the two listeners runs first)
		legend()
	end)

	local function setOpen(want: boolean)
		local screen = bigGui
		if not screen or want == open then
			return
		end
		open = want
		if want then
			fitBig()
			legend()
		end
		screen.Enabled = want
	end

	toggle = function()
		if not Config.BigMap then
			return
		end
		if open then
			setOpen(false)
		elseif shown() and not player:GetAttribute("AtComputer") then
			setOpen(true)
		end
	end

	if Config.BigMap then
		ContextActionService:BindAction(ACTION, function(_, state)
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			if not open and not (shown() and not player:GetAttribute("AtComputer")) then
				return Enum.ContextActionResult.Pass -- (not in a round: the key's whoever else wants it)
			end
			toggle()
			return Enum.ContextActionResult.Sink
		end, false, KEY, PAD)
		-- (The fade out to a job and the fade home, the store's computer: it shuts.)
		gs:GetAttributeChangedSignal("CareerPhase"):Connect(function()
			setOpen(false)
		end)
		player:GetAttributeChangedSignal("AtComputer"):Connect(function()
			if player:GetAttribute("AtComputer") then
				setOpen(false)
			end
		end)
	end

	-- The minimap's place and size: the bottom right corner (Config.MiniMapCorner: UI/Corner
	-- says where), or the top left one, under a brawl's board (beside it on a short screen).
	local function placeMini()
		local panel, scale = mini, miniScale
		local cam = workspace.CurrentCamera
		if not panel or not scale or not cam then
			return
		end
		local vh = cam.ViewportSize.Y
		local k = if vh < 560 then 0.72 elseif vh < 760 then 0.86 else 1
		scale.Scale = k
		if Corner.on() then
			panel.AnchorPoint = Vector2.new(1, 1)
			panel.Position = Corner.mini()
			return
		end
		panel.AnchorPoint = Vector2.zero
		local x, y = MINI_AT.X, MINI_AT.Y
		local board = brawlBoard()
		if board then
			local under = board.Position.Y.Offset + board.AbsoluteSize.Y + 8
			if under + MINI * k > vh * 0.64 then
				x = board.Position.X.Offset + board.AbsoluteSize.X + 8
			else
				y = under
			end
		end
		panel.Position = UDim2.fromOffset(x, y)
	end

	local placedAt = -1
	local lastX, lastY = math.huge, math.huge
	RunService.RenderStepped:Connect(function()
		local on = shown()
		local panel, world, layer = mini, miniWorld, miniLayer
		if panel and world and layer then
			panel.Visible = on
			if on then
				local now = os.clock()
				if now - placedAt > 0.25 then
					placedAt = now
					placeMini()
				end
				local at = Crew.me()
				local radius = if inYard(at) then BASE_RADIUS else RADIUS
				if miniDrawn ~= picSerial or miniRadius ~= radius then
					-- (a new town, or base camp ↔ a town: its picture, once)
					miniDrawn, miniRadius = picSerial, radius
					world:ClearAllChildren()
					local play = pic.play
					miniView.x0 = if typeof(play) == "table" then play[1] else 3280
					miniView.z0 = if typeof(play) == "table" then play[2] else -720
					miniView.scale = (MINI / 2 - INSET) / radius
					draw(world, miniView, false)
					lastX, lastY = math.huge, math.huge
				end
				if at then
					local half = miniSide / 2
					local ox = math.floor(half - (at.X - miniView.x0) * miniView.scale + 0.5)
					local oy = math.floor(half - (at.Z - miniView.z0) * miniView.scale + 0.5)
					if ox ~= lastX or oy ~= lastY then
						lastX, lastY = ox, oy
						world.Position = UDim2.fromOffset(ox, oy)
					end
					mark(layer, miniView, ox, oy, miniSide, miniSide, false)
				end
			end
		end
		if chip then
			chip.Visible = on
		end
		if open then
			if not on or player:GetAttribute("AtComputer") then
				setOpen(false)
			elseif bigLayer then
				fitBig()
				mark(bigLayer, bigView, 0, 0, bigW, bigH, true)
			end
		end
	end)
end

return Map
