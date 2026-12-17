-- ModuleScript → Client.Nights.Career.Crew
-- Where the others are, and the truck, on screen (2026-12-16, the owner: "in brawl mode we should
-- have some indicator where the other players are, same with regular mode, so if a teammate dies
-- we know where to go to pick them up", and "also make it so you can go to the truck and see a
-- marker for that"). Config.PlayerMarks and Config.TruckMark; with both off init does nothing.
--
--   • The others (Config.PlayerMarks): everyone else in your session (Status "Alive" or "Dead":
--     the same people server Nights.participants counts), at base camp, on a job and in a town
--     brawl. In view: a small mark over their head, and how far once they're a way off. Out of
--     view, or in under the HUD round the screen's edges: an arrow at the edge on the side you'd
--     turn to, and how far. Someone on their feet and close by has neither.
--       crew, on their feet     pale blue
--       crew, down              a red cross in a ring that pulses, DOWN and what's left of their
--                               time (CareerDowned, CareerBleedAt: a medkit gets them up, server
--                               Career/Wounds). Never hidden, however close.
--       crew, dead              a grey × where the body lies (Status "Dead" with a heart to spare:
--                               they get up in the truck by themselves)
--       crew, out of hearts     the same ×, and OUT (what they carried lies there)
--       a rival (a town brawl)  red; a grey × while they're down (BrawlBackAt)
--   • The truck (Config.TruckMark): on a job, the same kind of mark in the warm colour of the
--     job's own marker, TRUCK and how far. Not at base camp, not in a brawl, and none while you
--     stand by it. (UI/Markers leaves its faint dot off the truck while this is on.)
--   • Distances are in metres on the speedometer's scale (3 studs to one).
--   • Nothing is asked of the world for any of it: no ray, no search. A mark shows through walls.
--     Each frame reads the others' bodies' places (at most three, and the stand-ins) and projects
--     them (UI/Markers.project, the job marker's own way to the screen's edge).
--   • Hidden outside a career round, while you're dead (you're watching: client/Spectate) and in
--     a cutscene.
-- Client Career/Map reads the same list for its marks: Crew.others(), Crew.truck(), Crew.me().
-- A playtest has one player: in Studio a stand-in is read as a crew member (tag CareerCrewStandIn,
-- server Career/TownMap's `night career map "standin ..."`), and a brawl's own stand-ins (tag
-- BrawlStandIn, server Career/Brawl) as rivals.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Cutscene = require(script.Parent.Parent.Parent.Cutscene)
local Markers = require(script.Parent.Parent.Parent.UI.Markers)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)

local Crew = {}

export type Other = {
	key: Instance, -- the Player, or a stand-in's Model
	name: string,
	at: Vector3, -- the body's middle
	top: Vector3, -- over their head: the mark's place
	rival: boolean,
	state: string, -- "up" | "down" | "dead" | "out"
	bleedAt: number?, -- down: the server time it runs out
}

-- The marks' colours (the map's too).
Crew.Colors = {
	Me = Theme.Colors.Text,
	Crew = Color3.fromRGB(150, 202, 240),
	Rival = Color3.fromRGB(226, 98, 84),
	Down = Color3.fromRGB(232, 92, 76),
	Gone = Color3.fromRGB(168, 160, 150),
	Truck = Color3.fromRGB(232, 214, 184), -- (UI/Markers' own)
}
Crew.STUDS_PER_METRE = 3 -- (the speedometer's scale: 67 studs/s reads 50 mph)

local K = Crew.Colors
local CREW_STAND_IN = "CareerCrewStandIn"
local BRAWL_STAND_IN = "BrawlStandIn"
local HEAD_ROOM = 2.3 -- studs over a head
local TRUCK_ROOM = 15 -- studs over the truck's wheels: clear of its roof
local NEAR_HIDE, NEAR_FULL = 16, 28 -- studs: someone on their feet and in view has no mark this close, a whole one from here
local TRUCK_HIDE, TRUCK_FULL = 30, 48 -- (the truck's the same, further out: it's big)
local FAR_WORDS = 45 -- studs: in view, how far is said from here out
local GLYPH = Enum.Font.BuilderSansBold -- (draws the shapes larger than the title face)
local SIGN, ARROW, CROSS = 17, 20, 22 -- px: a mark in view, an arrow at the screen's edge, a cross or a ×
local PULSE = 1.2 -- seconds a down mark's ring takes to open

local player = Players.LocalPlayer
local gs = Net.gameState()

-- Who's where ----------------------------------------------------------------------------------------

function Crew.inSession(): boolean
	if gs:GetAttribute("Mode") ~= "Career" or gs:GetAttribute("Phase") ~= "Playing" then
		return false
	end
	local status = player:GetAttribute("Status")
	return status == "Alive" or status == "Dead"
end

function Crew.onJob(): boolean
	return gs:GetAttribute("CareerPhase") == "Heist"
end

function Crew.inBrawl(): boolean
	return gs:GetAttribute("CareerBrawl") == true and gs:GetAttribute("CareerPhase") == "Heist"
end

local function partOf(model: Instance, names: { string }): BasePart?
	for _, name in names do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			return p
		end
	end
	return nil
end

local MIDDLE = { "HumanoidRootPart", "UpperTorso", "Torso", "Chest", "Head" }
local HEAD = { "Head", "UpperTorso", "Torso", "HumanoidRootPart" }

-- The stand-ins that are in the world just now (kept as they come and go: no search a frame).
local function tracked(tag: string): { Instance }
	local list: { Instance } = CollectionService:GetTagged(tag)
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(x)
		if not table.find(list, x) then
			table.insert(list, x)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(x)
		local i = table.find(list, x)
		if i then
			table.remove(list, i)
		end
	end)
	return list
end
local crewStandIns = if RunService:IsStudio() then tracked(CREW_STAND_IN) else {}
local brawlStandIns = tracked(BRAWL_STAND_IN)

-- What `who` (a Player, a stand-in's Model) is to you now, with the body `body`.
local function entry(who: Instance, body: Instance, name: string, brawl: boolean): Other?
	local middle = partOf(body, MIDDLE)
	if not middle or not middle:IsDescendantOf(workspace) then
		return nil
	end
	local head = partOf(body, HEAD) or middle
	local state = "up"
	local bleedAt: number? = nil
	if brawl then
		if typeof(who:GetAttribute("BrawlBackAt")) == "number" then
			state = "dead"
		end
	elseif who:GetAttribute("Status") == "Dead" then
		local lives = tonumber(who:GetAttribute("Lives")) or 0
		state = if who:GetAttribute("Respawning") == true or lives > 0 then "dead" else "out"
	elseif who:GetAttribute("CareerDowned") == true then
		state = "down"
		local t = who:GetAttribute("CareerBleedAt")
		bleedAt = if typeof(t) == "number" then t else nil
	end
	return {
		key = who,
		name = name,
		at = middle.Position,
		top = head.Position + Vector3.new(0, HEAD_ROOM, 0),
		rival = brawl,
		state = state,
		bleedAt = bleedAt,
	}
end

local cached: { Other } = {}
local cachedAt = -1

-- Everyone else in your session, as they are this frame (the marks and the map both ask: built
-- once a frame).
function Crew.others(): { Other }
	local now = os.clock()
	if now - cachedAt < 0.004 then
		return cached
	end
	cachedAt = now
	local list: { Other } = {}
	cached = list
	if not Crew.inSession() then
		return list
	end
	local brawl = Crew.inBrawl()
	for _, p in Players:GetPlayers() do
		local status = p:GetAttribute("Status")
		local body = p.Character
		if p ~= player and body and (status == "Alive" or status == "Dead") then
			local o = entry(p, body, p.DisplayName, brawl)
			if o then
				table.insert(list, o)
			end
		end
	end
	for _, m in if brawl then brawlStandIns else crewStandIns do
		if m:IsDescendantOf(workspace) then
			local name = m:GetAttribute(if brawl then "BrawlName" else "CrewName")
			local o = entry(m, m, if typeof(name) == "string" then name else "Stand-in", brawl)
			if o then
				table.insert(list, o)
			end
		end
	end
	return list
end

local truckModel: Model? = nil
local truckAt: CFrame? = nil
local truckT = -1

-- Where the crew's truck stands (its pivot: on the ground under it, looking the cab's way). Read
-- four times a second: it only moves between base camp and a job.
function Crew.truck(): CFrame?
	local now = os.clock()
	if now - truckT > 0.25 then
		truckT = now
		local m = truckModel
		if not m or not m:IsDescendantOf(workspace) then
			local found = CollectionService:GetTagged("CareerTruck")[1]
			m = if found and found:IsA("Model") then found else nil
			truckModel = m
		end
		truckAt = if m then m:GetPivot() else nil
	end
	return truckAt
end

-- You: where your body is, and the way you look (degrees clockwise from north, which is -Z).
function Crew.me(): (Vector3?, number)
	local body = player.Character
	local middle = body and partOf(body, MIDDLE)
	local cam = workspace.CurrentCamera
	local at = if middle then middle.Position elseif cam then cam.Focus.Position else nil
	local look = if cam then cam.CFrame.LookVector else Vector3.new(0, 0, -1)
	if math.abs(look.Y) > 0.97 and middle then
		look = middle.CFrame.LookVector -- (looking straight down or up: the body's way)
	end
	return at, math.deg(math.atan2(look.X, -look.Z))
end

-- "84 m": studs as the marks say them.
function Crew.metres(studs: number): string
	return string.format("%d m", math.max(1, math.floor(studs / Crew.STUDS_PER_METRE + 0.5)))
end

-- The marks ------------------------------------------------------------------------------------------

type Mark = {
	holder: Frame,
	ring: Frame,
	ringStroke: UIStroke,
	icon: TextLabel,
	arrow: TextLabel,
	label: TextLabel,
}

local function clock(secs: number): string
	local s = math.max(0, math.ceil(secs))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

function Crew.init()
	if not (Config.PlayerMarks or Config.TruckMark) then
		return
	end
	local gui = Theme.screen("CareerCrew", 2)
	local playerGui = player:WaitForChild("PlayerGui")
	local marks: { Mark } = {}

	local function glyph(parent: Instance, name: string, size: number): TextLabel
		return Theme.new("TextLabel", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(28, 28),
			BackgroundTransparency = 1,
			Font = GLYPH,
			TextSize = size,
			TextStrokeColor3 = Color3.new(0, 0, 0),
			TextStrokeTransparency = 0.5,
			Text = "",
			Parent = parent,
		})
	end

	local function mark(i: number): Mark
		local m = marks[i]
		if m then
			return m
		end
		local holder = Theme.new("Frame", {
			Name = "Mark" .. i,
			Size = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
			Visible = false,
			Parent = gui,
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
		local label = Theme.new("TextLabel", {
			Name = "Words",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(160, 18),
			BackgroundTransparency = 1,
			Font = Theme.Title,
			TextSize = 15,
			TextColor3 = Theme.Colors.Text,
			TextStrokeColor3 = Color3.new(0, 0, 0),
			TextStrokeTransparency = 0.5,
			Text = "",
			Parent = holder,
		})
		m = {
			holder = holder,
			ring = ring,
			ringStroke = ringStroke,
			icon = glyph(holder, "Icon", SIGN),
			arrow = glyph(holder, "Arrow", ARROW),
			label = label,
		}
		marks[i] = m
		return m
	end

	-- The HUD's top left corner (the minimap, a brawl's board): a pinned mark stays out of it.
	-- Its right and lower edges in the screen's own px; looked up twice a second.
	local cornerX, cornerY, cornerT = 0, 0, -1
	local function corner(): (number, number)
		local now = os.clock()
		if now - cornerT > 0.5 then
			cornerT = now
			cornerX, cornerY = 0, 0
			local inset = GuiService:GetGuiInset()
			for _, path in { { "CareerMap", "Mini" }, { "CareerBrawl", "Board" } } do
				local screen = playerGui:FindFirstChild(path[1])
				local panel = screen and screen:FindFirstChild(path[2])
				if
					screen
					and screen:IsA("ScreenGui")
					and screen.Enabled
					and panel
					and panel:IsA("GuiObject")
					and panel.Visible
				then
					cornerX = math.max(cornerX, panel.AbsolutePosition.X + panel.AbsoluteSize.X + inset.X)
					cornerY = math.max(cornerY, panel.AbsolutePosition.Y + panel.AbsoluteSize.Y + inset.Y)
				end
			end
		end
		return cornerX, cornerY
	end

	-- One mark, this frame. `sign`: what it is while in view ("▼" on their feet, a cross, a ×);
	-- `words`: said before how far ("" for nothing); `hideAt`, `fullAt`: studs between which the
	-- mark fades out as you come up to it (nil: it never does); `pulse`: the ring.
	local function draw(
		m: Mark,
		cam: Camera,
		at: Vector3,
		dist: number,
		color: Color3,
		sign: string,
		words: string,
		hideAt: number?,
		fullAt: number?,
		pulse: boolean
	)
		local view = cam.ViewportSize
		local touch = Theme.isTouch()
		-- (Clear of the clock and the dollars, the bag's column, the hotbar and the hearts.)
		local left = math.min(if touch then 56 else 44, view.X * 0.2)
		local right = math.min(if touch then 76 else 150, view.X * 0.2)
		local top = math.min(108, view.Y * 0.22)
		local bottom = math.min(if touch then 96 else 118, view.Y * 0.25)
		local pos, own, dir = Markers.project(cam, at, left, top, right, bottom, true)
		local fade = 0
		if hideAt and fullAt then
			fade = 1 - math.clamp((dist - hideAt) / (fullAt - hideAt), 0, 1)
			if fade >= 1 then
				m.holder.Visible = false
				return
			end
		end
		if not own then
			local cx, cy = corner()
			if pos.X < cx + 18 and pos.Y < cy + 18 then
				-- (along the edge it's on, to just past the corner's panels)
				if cy + 18 - pos.Y < cx + 18 - pos.X then
					pos = Vector2.new(pos.X, cy + 18)
				else
					pos = Vector2.new(cx + 18, pos.Y)
				end
			end
		end
		local far = Crew.metres(dist)
		local text = if not own
				or dist >= FAR_WORDS
				or pulse
			then (if words ~= "" then words .. " · " .. far else far)
			else words
		local plain = sign == "▼"
		m.holder.Position = UDim2.fromOffset(pos.X, pos.Y)
		m.icon.Text = sign
		m.icon.TextColor3 = color
		m.icon.TextSize = if plain then SIGN else CROSS
		m.icon.TextTransparency = fade
		m.icon.TextStrokeTransparency = 0.5 + 0.5 * fade
		m.icon.Visible = own or not plain
		m.icon.Position = UDim2.fromOffset(0, 0)
		m.arrow.Visible = not own
		if not own then
			local out = if plain then 0 else 17
			m.arrow.Text = "▲"
			m.arrow.TextColor3 = color
			m.arrow.TextTransparency = fade
			m.arrow.TextStrokeTransparency = 0.5 + 0.5 * fade
			m.arrow.Rotation = math.deg(math.atan2(dir.X, -dir.Y))
			m.arrow.Position = UDim2.fromOffset(dir.X * out, dir.Y * out)
		end
		m.label.Text = text
		m.label.Visible = text ~= ""
		m.label.TextTransparency = fade
		m.label.TextStrokeTransparency = 0.5 + 0.5 * fade
		if own then
			m.label.Position = UDim2.fromOffset(0, if plain then -17 else -23)
		else
			-- (in from the edge, clear of the arrow whichever way it points)
			local width = math.max(24, m.label.TextBounds.X)
			local back = if plain then 14 else 18
			m.label.Position = UDim2.fromOffset(-dir.X * (back + width / 2), -dir.Y * (back + 8))
		end
		m.ring.Visible = pulse
		if pulse then
			local k = (os.clock() % PULSE) / PULSE
			local size = 20 + 16 * k
			m.ring.Size = UDim2.fromOffset(size, size)
			m.ringStroke.Transparency = 0.1 + 0.9 * k
		end
		m.holder.Visible = true
	end

	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		local n = 0
		if cam and Crew.inSession() and player:GetAttribute("Status") == "Alive" and not Cutscene.active() then
			local me = Crew.me()
			local from = me or cam.CFrame.Position
			if Config.PlayerMarks then
				local now = workspace:GetServerTimeNow()
				for _, o in Crew.others() do
					n += 1
					local dist = (o.at - from).Magnitude
					local m = mark(n)
					if o.state == "down" then
						local words = if o.bleedAt then "DOWN " .. clock(o.bleedAt - now) else "DOWN"
						draw(m, cam, o.top, dist, K.Down, "✚", words, nil, nil, true)
					elseif o.state == "dead" or o.state == "out" then
						draw(m, cam, o.top, dist, K.Gone, "×", if o.state == "out" then "OUT" else "", nil, nil, false)
					else
						draw(
							m,
							cam,
							o.top,
							dist,
							if o.rival then K.Rival else K.Crew,
							"▼",
							"",
							NEAR_HIDE,
							NEAR_FULL,
							false
						)
					end
				end
			end
			if Config.TruckMark and Crew.onJob() and not Crew.inBrawl() then
				local cf = Crew.truck()
				if cf then
					n += 1
					local at = cf.Position + Vector3.new(0, TRUCK_ROOM, 0)
					local dist = (cf.Position - from).Magnitude
					draw(mark(n), cam, at, dist, K.Truck, "▼", "TRUCK", TRUCK_HIDE, TRUCK_FULL, false)
				end
			end
		end
		for i = n + 1, #marks do
			marks[i].holder.Visible = false
		end
	end)
end

return Crew
