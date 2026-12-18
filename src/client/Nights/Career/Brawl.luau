-- ModuleScript → Client.Nights.Career.Brawl
-- The town brawl's scoreboard (Shared.Nights.Career's PVP; server Career/Brawl has the fight and
-- keeps the score). A small panel in the top left corner, under Roblox's own buttons (the right
-- edge has the cash and the bag), for as long as a brawl runs (GameState CareerBrawl, CareerPhase
-- "Heist"), and nothing else: no line when someone falls, no banner.
-- (Where it stands while the list of controls is on the screen is client UI/KeyList's doing: the
-- list first and this panel under it, KEYS_OVER_BOARD there. Nothing here moves it.)
--   • A row a fighter, the best first (most kills, then fewest deaths): the name, kills, deaths.
--     The leader's row carries a gold bar at its edge and a gold name (nobody leads at nil all);
--     your own row is the lighter one.
--   • Under them, yourself: your health as a bar and a number (your own Humanoid's: the brawl
--     keeps its health there), or "DOWN · 4" counting to when you're back (player attr
--     BrawlBackAt), or "PROTECTED" while nothing can touch you (BrawlSafe).
--   • Under that, in a brawl on your own (Shared.Brawl.Practice's OnBoard, 2026-12-17, the owner:
--     "just put the instructions below the town brawl modal with the number of targets"): how
--     many targets are out, when it ends and how to end it (GameState BrawlPractice, the
--     server's count while they're out; BrawlDay for the hour). The board is that much taller.
--   • Under the title, the time of day and the weather this brawl was given (Shared's
--     BRAWL_WEATHER; client Career/BrawlWeather's words): "NIGHT · HURRICANE". The rows start
--     that much lower. No line with the switch off.
-- Read from what the server replicates: each player's BrawlKills / BrawlDeaths (set only on a
-- fighter), GameState's BrawlTarget, and in Studio the stand-in rivals' models (tag BrawlStandIn,
-- the same attributes and BrawlName).
-- Shared.Brawl is nil with PVP off, and init returns at once: no panel, no connection.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)
local BrawlWeather = require(script.Parent.BrawlWeather) -- (Shared's BRAWL_WEATHER: the board's line for the pick)

local Brawl = {}

-- The panel itself. `false`: a brawl plays exactly the same with nothing drawn for it (the score
-- is still kept, and the fade home still names the winner).
local BRAWL_BOARD = true

local B = Shared.Brawl
local C = Theme.Colors
local WIDTH = 264
local ROW = 24
local SKY = if B and B.Weathers then 15 else 0 -- px: the line for the time and the weather, under the title
local HEAD = 34 + SKY
local FOOT = 40
local NOTE_SIZE = 12 -- px, the letters of a brawl on your own's lines under the health
local NOTE_GAP = 10 -- px between the health bar and them
local GOLD = C.Coin
local LOW = Color3.fromRGB(214, 62, 52)
local HALF = Color3.fromRGB(232, 190, 72)
local FULL = Color3.fromRGB(96, 200, 110)

local player = Players.LocalPlayer
local gs = Net.gameState()

type Row = { frame: Frame, mark: Frame, name: TextLabel, kills: TextLabel, deaths: TextLabel }
type Entry = { name: string, kills: number, deaths: number, me: boolean }

local gui: ScreenGui? = nil
local panel: Frame? = nil
local target: TextLabel? = nil
local rows: { Row } = {}
local foot: { bar: Frame, fill: Frame, text: TextLabel, note: TextLabel }? = nil
local shown = ""

local function build()
	local screen = Theme.screen("CareerBrawl", 6)
	gui = screen
	local p = Theme.panel({
		Name = "Board",
		Position = UDim2.fromOffset(24, 64), -- (under Roblox's own buttons)
		Size = UDim2.fromOffset(WIDTH, HEAD + ROW + FOOT),
		Parent = screen,
	})
	panel = p
	Theme.label({
		Name = "Title",
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.fromOffset(120, 22),
		Font = Theme.Title,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "TOWN BRAWL",
		Parent = p,
	})
	target = Theme.label({
		Name = "Target",
		Position = UDim2.fromOffset(112, 10),
		Size = UDim2.fromOffset(76, 18),
		Font = Theme.Bold,
		TextSize = 11,
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = p,
	})
	-- (Shared's BRAWL_WEATHER: what this brawl was given, under the title.)
	if SKY > 0 then
		Theme.label({
			Name = "Sky",
			Position = UDim2.fromOffset(12, 27),
			Size = UDim2.new(1, -24, 0, 14),
			Font = Theme.Bold,
			TextSize = 11,
			TextColor3 = C.Muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "",
			Parent = p,
		})
	end
	-- (The two columns' heads, over the rows' own: kills, deaths.)
	for name, x in { K = -78, D = -44 } do
		Theme.label({
			Name = name,
			Position = UDim2.new(1, x, 0, 10),
			Size = UDim2.fromOffset(30, 18),
			Font = Theme.Bold,
			TextSize = 11,
			TextColor3 = C.Muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = name,
			Parent = p,
		})
	end
	local bar = Theme.new("Frame", {
		Name = "Health",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -12),
		Size = UDim2.new(1, -24, 0, 6),
		BackgroundColor3 = Color3.fromRGB(58, 52, 50),
		BorderSizePixel = 0,
		Parent = p,
	})
	Theme.corner(bar, 3)
	local fill = Theme.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = FULL,
		BorderSizePixel = 0,
		Parent = bar,
	})
	Theme.corner(fill, 3)
	local text = Theme.label({
		Name = "You",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -21),
		Size = UDim2.new(1, -24, 0, 14),
		Font = Theme.Bold,
		TextSize = 11,
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = p,
	})
	-- (A brawl on your own: the header. Empty and hidden otherwise.)
	local note = Theme.label({
		Name = "Note",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -10),
		Size = UDim2.new(1, -24, 0, 0),
		Font = Theme.Body,
		TextSize = NOTE_SIZE,
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		RichText = false,
		Text = "",
		Visible = false,
		Parent = p,
	})
	foot = { bar = bar, fill = fill, text = text, note = note }
end

local function rowAt(i: number): Row
	local r = rows[i]
	if r then
		return r
	end
	local frame = Theme.new("Frame", {
		Name = "Row" .. i,
		Position = UDim2.fromOffset(8, HEAD + (i - 1) * ROW),
		Size = UDim2.new(1, -16, 0, ROW - 2),
		BackgroundColor3 = C.PanelLight,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = panel,
	})
	Theme.corner(frame, 4)
	local mark = Theme.new("Frame", {
		Name = "Lead",
		Position = UDim2.fromOffset(0, 3),
		Size = UDim2.new(0, 3, 1, -6),
		BackgroundColor3 = GOLD,
		BorderSizePixel = 0,
		Visible = false,
		Parent = frame,
	})
	local function cell(name: string, x: number, w: number, align: Enum.TextXAlignment): TextLabel
		return Theme.label({
			Name = name,
			Position = if x >= 0 then UDim2.fromOffset(x, 0) else UDim2.new(1, x, 0, 0),
			Size = if w > 0 then UDim2.new(0, w, 1, 0) else UDim2.new(1, w, 1, 0),
			Font = Theme.Bold,
			TextSize = 13,
			TextXAlignment = align,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextWrapped = false,
			RichText = false,
			Parent = frame,
		})
	end
	r = {
		frame = frame,
		mark = mark,
		name = cell("Name", 10, -86, Enum.TextXAlignment.Left),
		kills = cell("Kills", -70, 30, Enum.TextXAlignment.Right),
		deaths = cell("Deaths", -36, 30, Enum.TextXAlignment.Right),
	}
	rows[i] = r
	return r
end

local function entries(): { Entry }
	local list: { Entry } = {}
	for _, p in Players:GetPlayers() do
		local k = p:GetAttribute("BrawlKills")
		if typeof(k) == "number" then
			table.insert(list, {
				name = p.DisplayName,
				kills = k,
				deaths = tonumber(p:GetAttribute("BrawlDeaths")) or 0,
				me = p == player,
			})
		end
	end
	for _, m in CollectionService:GetTagged("BrawlStandIn") do
		local k = m:GetAttribute("BrawlKills")
		if typeof(k) == "number" and m:IsDescendantOf(workspace) then
			table.insert(list, {
				name = tostring(m:GetAttribute("BrawlName") or "Stand-in"),
				kills = k,
				deaths = tonumber(m:GetAttribute("BrawlDeaths")) or 0,
				me = false,
			})
		end
	end
	table.sort(list, function(a, b)
		if a.kills ~= b.kills then
			return a.kills > b.kills
		elseif a.deaths ~= b.deaths then
			return a.deaths < b.deaths
		end
		return a.name < b.name
	end)
	return list
end

local function draw()
	local p, f = panel, foot
	if not p or not f then
		return
	end
	local list = entries()
	-- The rows, only when something in them changed.
	-- (On your own: what the board's last lines say. Nothing with anyone else in it.)
	local out = gs:GetAttribute("BrawlPractice")
	local words = ""
	if B and B.Practice and B.Practice.OnBoard == true and typeof(out) == "number" and out > 0 then
		words = string.format(
			"On your own: %d %s to shoot at. It runs till %s, or end it from the menu (P).",
			out,
			if out == 1 then "target" else "targets",
			if gs:GetAttribute("BrawlDay") == true then "7 PM" else "7 AM"
		)
	end
	local sky = BrawlWeather.words() -- (nil with BRAWL_WEATHER off)
	local key = tostring(gs:GetAttribute("BrawlTarget")) .. "|" .. words .. "|" .. tostring(sky)
	for _, e in list do
		key ..= string.format("|%s:%d:%d", e.name, e.kills, e.deaths)
	end
	if key ~= shown then
		shown = key
		local goal = tonumber(gs:GetAttribute("BrawlTarget")) or (B and B.Kills) or 0
		if target then
			target.Text = string.format("FIRST TO %d", goal)
		end
		local line = p:FindFirstChild("Sky")
		if line and line:IsA("TextLabel") then
			line.Text = sky or ""
		end
		local top = list[1]
		local led = top ~= nil and top.kills > 0 and not (list[2] and list[2].kills == top.kills)
		for i, e in list do
			local r = rowAt(i)
			local lead = led and i == 1
			r.frame.Visible = true
			r.frame.BackgroundTransparency = if e.me then 0.35 else 1
			r.mark.Visible = lead
			r.name.Text = e.name
			r.name.TextColor3 = if lead then GOLD else C.Text
			r.kills.Text = tostring(e.kills)
			r.kills.TextColor3 = if lead then GOLD else C.Text
			r.deaths.Text = tostring(e.deaths)
			r.deaths.TextColor3 = C.Muted
		end
		for i = #list + 1, #rows do
			rows[i].frame.Visible = false
		end
		-- (The lines of a brawl on your own, under the health: the board grows by their height.)
		local extra = 0
		if words ~= "" then
			local tall =
				math.ceil(TextService:GetTextSize(words, NOTE_SIZE, Theme.Body, Vector2.new(WIDTH - 24, 400)).Y)
			extra = tall + NOTE_GAP
			f.note.Size = UDim2.new(1, -24, 0, tall)
		end
		f.note.Text = words
		f.note.Visible = words ~= ""
		f.bar.Position = UDim2.new(0, 12, 1, -12 - extra)
		f.text.Position = UDim2.new(0, 12, 1, -21 - extra)
		p.Size = UDim2.fromOffset(WIDTH, HEAD + math.max(1, #list) * ROW + FOOT + extra)
	end
	-- Yourself.
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local backAt = player:GetAttribute("BrawlBackAt")
	if typeof(backAt) == "number" then
		local left = math.max(0, math.ceil(backAt - workspace:GetServerTimeNow()))
		f.text.Text = string.format("DOWN  ·  %d", left)
		f.text.TextColor3 = LOW
		f.fill.Size = UDim2.fromScale(0, 1)
	elseif h and h.MaxHealth > 0 then
		local k = math.clamp(h.Health / h.MaxHealth, 0, 1)
		local safe = player:GetAttribute("BrawlSafe") == true
		f.text.Text = if safe
			then string.format("HEALTH  %d  ·  PROTECTED", math.floor(h.Health + 0.5))
			else string.format("HEALTH  %d", math.floor(h.Health + 0.5))
		f.text.TextColor3 = if safe then C.Text else C.Muted
		f.fill.Size = UDim2.fromScale(k, 1)
		f.fill.BackgroundColor3 = if k >= 0.5 then HALF:Lerp(FULL, (k - 0.5) * 2) else LOW:Lerp(HALF, k * 2)
	end
end

function Brawl.init(_ctx: any)
	if not B or not BRAWL_BOARD then
		return
	end
	local acc = 0
	local step: RBXScriptConnection? = nil
	local function update()
		local running = gs:GetAttribute("CareerBrawl") == true and gs:GetAttribute("CareerPhase") == "Heist"
		if running and not gui then
			build()
		end
		if gui then
			gui.Enabled = running
		end
		if running and not step then
			shown = ""
			draw()
			step = RunService.Heartbeat:Connect(function(dt)
				acc += dt
				if acc >= 0.15 then
					acc = 0
					draw()
				end
			end)
		elseif not running and step then
			step:Disconnect()
			step = nil
		end
	end
	gs:GetAttributeChangedSignal("CareerBrawl"):Connect(update)
	gs:GetAttributeChangedSignal("CareerPhase"):Connect(update)
	update()
end

return Brawl
