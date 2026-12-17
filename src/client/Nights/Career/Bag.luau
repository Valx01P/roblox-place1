-- ModuleScript → Client.Nights.Career.Bag
-- Your loot bag on a heist (server Career/Storage; docs/CAREER.md, part C and "Two inventories"):
-- a narrow column down the right side of the screen, one slot a row, top to bottom. A full slot
-- has what the thing's worth and its picture at the row's end (its own model: Career/LootView;
-- gear, the hotbar's icon: Shared.CareerIcons); an empty one is a dim bar. Over them:
-- BAG 3/8 · $245. Off-white on the game's dark panels; a new thing's slot brightens for a moment.
-- No names in the column (2026-12-13, the owner: "we dont need to know the name, just the value
-- and icon, and then when we click one of them, that can drop it, like we could hover over it"):
-- with the cursor free (Tab, or the I panel open) a slot under the mouse says what it is, beside
-- it, and a click drops it at your feet (the I panel's DROP: "Drive" { career = "Drop", loot =
-- index, name }). On touch the first tap says what it is and the second drops it.
-- Reads the player attributes Bag (JSON) and BagSize (8 + 2 a Bigger bag level: Shared.bagSize);
-- shown on a heist (or while there's still something in it), only in career mode, only while
-- you're up. The kit (what you bought and brought) isn't in it: that's the hotbar's, and takes no
-- loot room. The column fits between the dollars and the speedometer: with more slots (up to 20)
-- or a small screen the rows get shorter, the empty ones first, then the whole column is scaled
-- down. On touch it's the pictures only, at the very edge, clear of the buttons.
-- Bottom-left over the lives, the pouch's things to use, quietly, one to a line (COUNTS_STACKED):
-- "Grenades 2", "Smoke bombs 1", "Zip ties 5" (every consumable, CareerCount_<Id>), the list
-- growing upward. Dropping or picking something up (client Career/Inventory) changes these
-- attributes: it follows.
-- The bag and the items trade places (SWAP_WITH_HOTBAR, 2026-12-15): while the bag has the
-- hotbar's squares (B: client Career/BagBar) this column holds what the squares held.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local CareerIcons = require(ReplicatedStorage.Shared.CareerIcons)
local LootView = require(script.Parent.LootView)
local ItemView = require(script.Parent.Parent.Parent.UI.ItemView)
local Corner = require(script.Parent.Parent.Parent.UI.Corner)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)

local Bag = {}

-- The bag and the items trade places (2026-12-15, the owner: "ensure that you have that b
-- switcher, like the q page turned, so a user can switch their inventory to show the loot on the
-- right of the screen,so they switch spots, that way a user can access the item loot they picked
-- up with 1-0 keys"). B puts the loot on the hotbar's squares, under the keys 1 to 0 (client
-- Career/BagBar); while it's there this column holds what the squares held: the items on the
-- hotbar's page, a name and a picture a row, ITEMS over them. With the cursor free a click on one
-- is its square's press (in your hands, or put away: UI/Hotbar.press); a tap on touch. B again,
-- or Q: the items are back on the squares and the loot back here.
-- false: the column is the loot's always, as it was.
local SWAP_WITH_HOTBAR = true
local KIT_W = 150 -- a row's width with an item's name in it

local COL_W = 104 -- a row's width: what it's worth and its picture (touch: just the picture's)
local HEADER_W = 220 -- (the header keeps its one line: wider than the column, out to the left)
local ROW_MAX = 46 -- a slot's height at most (its picture's side, less a little)
local ROW_MIN = 22 -- a full slot's least before the column itself is scaled down
local EMPTY_MIN = 6 -- an empty slot's least: a thin dim bar
local GAP = 3
local HEADER_H = 20
local EDGE = 18 -- from the screen's right edge (the dollars' margin; touch: TOUCH_EDGE)
local TOUCH_EDGE = 6 -- (right of the touch buttons: the jump button stops 50 short of the edge)
local TOP = 108 -- under the dollars (UI/HUD, top right)
local BOTTOM = 140 -- over the car's and the scooter's speedometer (bottom right)
local CORNER_GAP = 10 -- over the minimap, when that's in the corner under the column (UI/Corner)
local TOUCH_BOTTOM = 104 -- over the jump button
local TIP_GAP = 8 -- between a slot and what it says
local TAP_TIME = 3 -- seconds a touch's first tap stays armed (the second drops it)
local C = Theme.Colors
local VALUE_COLOR = Color3.fromRGB(214, 188, 104)
local MUTED = Color3.fromRGB(170, 160, 146)

type Slot = {
	frame: TextButton,
	stroke: UIStroke,
	icon: ImageLabel,
	value: TextLabel,
}

local player = Players.LocalPlayer
local gs = Net.gameState()
local gui: ScreenGui
local root: Frame
local scale: UIScale
local header: TextLabel
local slots: { Slot } = {}
local counts: TextLabel
-- The pouch's counts stand one over another (2026-12-14, the owner: "on the bottom left of the
-- screen, it says grenades smoke bombs, and whatever other quantity you have, change thatso
-- they're stacked vertically not horizontally"). The label keeps its foot where the line was and
-- grows upward, COUNT_LINE px a row. false: one line across, "Grenades 2  ·  Smoke bombs 1", as
-- it was.
local COUNTS_STACKED = true
local COUNT_LINE = 15
local lastCount = 0
local ctx: any = nil
local tip: Frame
local tipName: TextLabel
local tipNote: TextLabel
local over: number? = nil -- the slot under the mouse (or a touch's first tap)
local overNote: string? = nil -- (why it can't be dropped, said in place of "Click to drop")
local armedAt = 0

-- An amount as players read it: $1,000.
local function money(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-$" else "$") .. out
end

local function decode(): { { [string]: any } }
	local raw = player:GetAttribute("Bag")
	if typeof(raw) ~= "string" or raw == "" then
		return {}
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(list) == "table" then list else {}
end

-- The hotbar's items, while the bag has its squares and this column has theirs (nil: the column
-- is the loot's).
local function kitRows(): { string }?
	local hb = ctx and ctx.Hotbar
	if SWAP_WITH_HOTBAR and hb and typeof(hb.items) == "function" and hb.sideOn() then
		return (hb.items())
	end
	return nil
end

-- What row `i` holds just now: its name, and what a click on it does (nil: nothing in it).
local function entry(i: number): (string?, string?)
	local touch = Theme.isTouch()
	local kit = kitRows()
	if kit then
		local item = kit[i]
		if not item then
			return nil, nil
		end
		local info = Config.Items[item]
		return (if info then info.Name else item), (if touch then "Tap to hold" else "Click to hold")
	end
	local e = decode()[i]
	if not e then
		return nil, nil
	end
	return tostring(e.name or "?"), (if touch then "Tap again to drop" else "Click to drop")
end

-- Why nothing can be dropped right now (nil: it can). (Career/Inventory's; the server checks the
-- same.)
local function blocked(): string?
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if h and h.SeatPart then
		return "Not from a seat."
	elseif player:GetAttribute("CarryingHeavy") == true then
		return "Not with your hands full."
	elseif player:GetAttribute("Hidden") or player:GetAttribute("Ragdoll") or player:GetAttribute("InCutscene") then
		return "Not now."
	end
	return nil
end

-- What the slot under the mouse is, beside it (hidden with nothing there).
local function showTip()
	local i = over
	local s = if i then slots[i] else nil
	local name, does = nil, nil
	if i then
		name, does = entry(i)
	end
	if not i or not s or not name or not root.Visible then
		tip.Visible = false
		return
	end
	tipName.Text = name
	tipNote.Text = overNote or does or ""
	local at, size = s.frame.AbsolutePosition, s.frame.AbsoluteSize
	tip.Position = UDim2.fromOffset(at.X - TIP_GAP, at.Y + size.Y / 2)
	tip.Visible = true
end

local function point(i: number?)
	local was = over
	over, overNote = i, nil
	if was and was ~= i and slots[was] then
		slots[was].stroke.Transparency = 0.45
	end
	if i and slots[i] then
		slots[i].stroke.Transparency = 0.1
	end
	showTip()
end

-- A click (a tap) on slot `i`: what's in it is dropped at your feet. (The items' rows, while
-- they're here: that item's square pressed.)
local function press(i: number)
	local kit = kitRows()
	if kit then
		if kit[i] then
			ctx.Hotbar.press(kit[i])
		end
		return
	end
	local e = decode()[i]
	if not e then
		return
	end
	local touch = Theme.isTouch()
	if touch and (over ~= i or os.clock() - armedAt > TAP_TIME) then
		-- (no mouse to say what it is first: this tap does, the next one drops it)
		point(i)
		armedAt = os.clock()
		task.delay(TAP_TIME, function()
			if over == i and os.clock() - armedAt >= TAP_TIME then
				point(nil)
			end
		end)
		return
	end
	local why = blocked()
	if why then
		over, overNote = i, why
		showTip()
		return
	end
	if ctx and ctx.Audio then
		ctx.Audio.play("Click", { Volume = 0.4, PlaybackSpeed = 1.1 })
	end
	Net.Request:FireServer("Drive", { career = "Drop", loot = i, name = tostring(e.name or "") })
	if touch then
		point(nil)
	end
end

local function makeSlot(i: number): Slot
	local f = Theme.new("TextButton", {
		Name = "Slot" .. i,
		Size = UDim2.fromOffset(COL_W, ROW_MAX),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = false, -- (an empty one lets the click by: refresh)
		Text = "",
		LayoutOrder = 10 + i,
		Parent = root,
	})
	Theme.corner(f, 4)
	local stroke = Theme.stroke(f, C.Stroke, 1, 0.45)
	-- The picture at the row's end, by the screen's edge; what it's worth to its left.
	local icon = Theme.new("ImageLabel", {
		Name = "Icon",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -2, 0.5, 0),
		Size = UDim2.fromOffset(ROW_MAX - 4, ROW_MAX - 4),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Crop,
		Image = "",
		Parent = f,
	})
	Theme.corner(icon, 3)
	local value = Theme.new("TextLabel", {
		Name = "Value",
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.new(1, -(ROW_MAX + 8), 1, 0),
		BackgroundTransparency = 1,
		Font = Theme.Title,
		TextSize = 14,
		TextColor3 = VALUE_COLOR,
		TextTransparency = 0.05,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = f,
	})
	f.MouseEnter:Connect(function()
		if not Theme.isTouch() and entry(i) then
			point(i)
		end
	end)
	f.MouseLeave:Connect(function()
		if over == i and not Theme.isTouch() then
			point(nil)
		end
	end)
	f.Activated:Connect(function()
		press(i)
	end)
	return { frame = f, stroke = stroke, icon = icon, value = value }
end

local function shown(n: number): boolean
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	return gs:GetAttribute("CareerPhase") == "Heist" or n > 0
end

-- `size` slots, `filled` of them full, in `band` pixels of height: a full slot's height, an empty
-- one's, and the column's scale.
local function fit(size: number, filled: number, band: number): (number, number, number)
	local room = band - HEADER_H - GAP
	local gaps = GAP * math.max(0, size - 1)
	local each = math.floor((room - gaps) / math.max(1, size))
	if each >= ROW_MIN then
		local h = math.min(each, ROW_MAX)
		return h, h, 1
	end
	-- (not room for every slot at its least: the full ones keep it, the empty ones thin out, and
	-- if that's still too tall the whole column comes down to fit)
	local empties = size - filled
	local thin = if empties > 0 then math.floor((room - gaps - filled * ROW_MIN) / empties) else ROW_MIN
	thin = math.clamp(thin, EMPTY_MIN, ROW_MIN)
	local need = HEADER_H + GAP + filled * ROW_MIN + empties * thin + gaps
	return ROW_MIN, thin, math.clamp(band / need, 0.5, 1)
end

-- The column in the screen's right-hand band (under the dollars, over the speedometer or the
-- touch buttons), centred in it. A full slot's height and an empty one's.
local function place(size: number, filled: number, touch: boolean): (number, number)
	local screen = gui.AbsoluteSize
	if screen.Y <= 0 then
		local cam = workspace.CurrentCamera
		screen = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	end
	-- (The minimap in the corner under it, Config.MiniMapCorner, and whatever it's stacked with:
	-- the column ends over that. UI/Corner's `top` is 0 with the minimap elsewhere.)
	local bottom = if touch then TOUCH_BOTTOM else math.max(BOTTOM, Corner.top() + CORNER_GAP)
	-- (a phone's short screen: at least the middle 45% of it, over the buttons' tops if need be)
	local band = math.max(screen.Y - TOP - bottom, math.floor(screen.Y * 0.45))
	local full, thin, s = fit(size, filled, band)
	scale.Scale = s
	root.Position = UDim2.new(1, -(if touch then TOUCH_EDGE else EDGE), 0, math.min(TOP, screen.Y * 0.2) + band / 2)
	return full, thin
end

local function refresh()
	local list = decode()
	local size = math.max(tonumber(player:GetAttribute("BagSize")) or Shared.bagSize(player), #list)
	root.Visible = shown(#list)
	if not root.Visible then
		counts.Visible = false
		lastCount = #list
		point(nil)
		return
	end
	-- (the items in the loot's place: a row an item, none empty)
	local kit: { string }?, kitPage: number, kitPages: number = nil, 1, 1
	if kitRows() then
		kit, kitPage, kitPages = ctx.Hotbar.items()
	end
	local rows = if kit then #kit else size
	while #slots < rows do
		table.insert(slots, makeSlot(#slots + 1))
	end
	local touch = Theme.isTouch()
	local full, thin = place(rows, if kit then #kit else #list, touch)
	local big = full >= 32
	local value = 0
	for i, s in slots do
		local e = if kit then nil else list[i]
		local item = if kit then kit[i] else nil
		local has = e ~= nil or item ~= nil
		s.frame.Visible = i <= rows
		s.frame.Size = UDim2.fromOffset(if touch then full elseif kit then KIT_W else COL_W, if has then full else thin)
		s.frame.Active = has
		s.icon.Size = UDim2.fromOffset(full - 4, full - 4)
		s.value.Size = UDim2.new(1, -(full + 8), 1, 0)
		s.value.Visible = has and not touch -- (touch: the picture alone; a tap says the rest)
		s.value.TextSize = if kit then (if big then 13 else 11) elseif big then 15 else 12
		s.value.TextColor3 = if kit then C.Text else VALUE_COLOR
		if item then
			local info = Config.Items[item]
			local picture = Config.IconImages[item]
			s.value.Text = if info then info.Name else item
			-- (as its square shows it: its picture, or with none its own model, UI/ItemView)
			s.icon.Image = picture or ""
			LootView.set(s.icon, nil)
			ItemView.set(s.icon, if picture then nil else item)
			s.icon.Visible = true
			s.frame.BackgroundTransparency = 0.3
		elseif e then
			local v = tonumber(e.value) or 0
			value += v
			s.value.Text = money(v)
			-- (gear you picked back up: its hotbar icon; loot: its own model)
			-- (gear with no image: its own model too, UI/ItemView)
			local kitIcon = if e.gear then CareerIcons.kit({ id = e.gear }) else nil
			s.icon.Image = kitIcon or ""
			LootView.set(s.icon, if e.gear then nil else e.id)
			ItemView.set(s.icon, if e.gear and not kitIcon then tostring(e.gear) else nil)
			s.icon.Visible = true
			s.frame.BackgroundTransparency = 0.3
		else
			s.value.Text = ""
			s.icon.Image = ""
			LootView.set(s.icon, nil)
			ItemView.set(s.icon, nil)
			s.icon.Visible = false
			s.frame.BackgroundTransparency = 0.72
		end
	end
	if kit then
		header.Text = if kitPages > 1
			then string.format("ITEMS  %d/%d", kitPage, kitPages)
			else string.format("ITEMS  %d", #kit)
	else
		header.Text = string.format('BAG  %d/%d     <font color="#D6BC68">%s</font>', #list, size, money(value))
	end
	-- What's in the pouch to use (the kit's, not the bag's: shown here as it always was).
	local parts = {}
	for _, g in Shared.Gear do
		local n = if g.kind == "consumable" then Shared.count(player, g.id) else 0
		if n > 0 then
			table.insert(parts, string.format("%s %d", g.name, n))
		end
	end
	counts.Text = table.concat(parts, if COUNTS_STACKED then "\n" else "  ·  ")
	if COUNTS_STACKED then
		counts.Size = UDim2.fromOffset(420, COUNT_LINE * math.max(1, #parts))
	end
	counts.Visible = #parts > 0
	-- The newest one brightens for a moment.
	if not kit and #list > lastCount and slots[#list] then
		local s = slots[#list]
		s.stroke.Color = C.Text
		s.stroke.Transparency = 0
		Theme.tween(s.stroke, 0.9, { Transparency = if over == #list then 0.1 else 0.45, Color = C.Stroke })
	end
	lastCount = #list
	-- (what was under the mouse may be another thing now, or nothing)
	if over and not entry(over) then
		point(nil)
	else
		showTip()
	end
end

function Bag.init(ctx_: any)
	ctx = ctx_
	gui = Theme.screen("CareerBag", 3)
	root = Theme.new("Frame", {
		Name = "Bag",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -EDGE, 0.5, 0),
		Size = UDim2.fromOffset(COL_W, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	scale = Theme.new("UIScale", { Parent = root })
	Theme.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Padding = UDim.new(0, GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = root,
	})
	header = Theme.new("TextLabel", {
		Name = "Header",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(HEADER_W, HEADER_H),
		BackgroundTransparency = 1,
		Font = Theme.Title,
		TextSize = 15,
		TextColor3 = C.Text,
		TextTransparency = 0.15,
		TextXAlignment = Enum.TextXAlignment.Right,
		RichText = true,
		Text = "",
		Parent = root,
	})
	counts = Theme.new("TextLabel", {
		Name = "Counts",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -92), -- (over the lives and the charge meter)
		Size = UDim2.fromOffset(420, 14),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = C.Text,
		TextTransparency = 0.3,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = if COUNTS_STACKED then Enum.TextYAlignment.Bottom else Enum.TextYAlignment.Center,
		LineHeight = if COUNTS_STACKED then 1.1 else 1, -- (a row is COUNT_LINE px: a little air between them)
		Text = "",
		Visible = false,
		Parent = gui,
	})
	-- What the slot under the mouse is: its name, and what a click does, to the column's left.
	tip = Theme.new("Frame", {
		Name = "Tip",
		AnchorPoint = Vector2.new(1, 0.5),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 5,
		Parent = gui,
	})
	Theme.corner(tip, 4)
	Theme.stroke(tip, C.Stroke, 1, 0.3)
	Theme.new("UIPadding", {
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 5),
		Parent = tip,
	})
	Theme.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Padding = UDim.new(0, 1),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = tip,
	})
	tipName = Theme.new("TextLabel", {
		Name = "ItemName",
		LayoutOrder = 1,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = C.Text,
		Text = "",
		ZIndex = 5,
		Parent = tip,
	})
	tipNote = Theme.new("TextLabel", {
		Name = "Note",
		LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = MUTED,
		Text = "",
		ZIndex = 5,
		Parent = tip,
	})
	for _, attr in { "Bag", "BagSize", "Status" } do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	-- (the bag takes the hotbar's squares, or gives them back: the two trade places; and while the
	-- items are here, what's in your hands turns their page)
	if SWAP_WITH_HOTBAR and ctx and ctx.Hotbar and typeof(ctx.Hotbar.onSide) == "function" then
		ctx.Hotbar.onSide(function()
			point(nil)
			refresh()
		end)
		player:GetAttributeChangedSignal("Equipped"):Connect(function()
			if kitRows() then
				refresh()
			end
		end)
	end
	player.AttributeChanged:Connect(function(attr: string)
		if Shared.isKitAttr(attr) then
			refresh()
		end
	end)
	for _, attr in { "Mode", "CareerPhase" } do
		gs:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	-- (a window resized, a phone turned: the column fits again)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	-- (...and when what's in the corner under it grows or goes: the minimap showing, a gauge
	-- coming up under it. Looked at twice a second; nothing's drawn unless it changed.)
	task.spawn(function()
		local last = Corner.top()
		while true do
			task.wait(0.5)
			local top = Corner.top()
			if top ~= last then
				last = top
				refresh()
			end
		end
	end)
	-- (the loot models arrive a moment after the night starts: draw them then)
	ReplicatedStorage.ChildAdded:Connect(function(c)
		if c.Name == "CareerLootModels" then
			refresh()
		end
	end)
	refresh()
end

return Bag
