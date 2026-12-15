-- ModuleScript → Client.Nights.Career.Inventory
-- Your inventory on a heist (server Career/Storage; docs/CAREER.md): I (gamepad: d-pad down, touch:
-- the Bag button) opens a quiet panel with the cursor free, listing both inventories: KIT, what
-- you carry (the flashlight, the bat, the guns, the tools, each with DROP; the pouch with what's
-- in it, kept; it takes no loot room), and LOOT BAG, its slots (the loot: name, worth, DROP; then
-- the empty ones). A dropped thing lands at your feet:
-- loot can be taken again; gear comes home only in the truck (anywhere else at 7 AM, it's gone
-- for good). X drops whatever's in your hands. Neither works from a seat, with your hands full
-- (CarryingHeavy) or while you're down; the panel shuts when the heist does. Requests:
-- "Drive" { career = "Drop", gear = id } / { career = "Drop", loot = index, name = name }.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local CareerIcons = require(ReplicatedStorage.Shared.CareerIcons)
local LootView = require(script.Parent.LootView)
local ItemView = require(script.Parent.Parent.Parent.UI.ItemView)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)

local Inventory = {}

local OPEN_ACTION = "CareerInventory"
local DROP_ACTION = "CareerDropHeld"
local WIDTH = 430
local ROW_H = 34
local MAX_ROWS_H = 360 -- (more than that scrolls)
local C = Theme.Colors
local OFF = Color3.fromRGB(232, 224, 210)
local MUTED = Color3.fromRGB(170, 160, 146)
local VALUE_COLOR = Color3.fromRGB(214, 188, 104)

local player = Players.LocalPlayer
local gs = Net.gameState()
local ctx: any = nil
local gui: ScreenGui
local panel: Frame
local scale: UIScale
local countLabel: TextLabel
local rows: ScrollingFrame
local footLabel: TextLabel
local isOpen = false
local bound = false
local firstButton: GuiObject? = nil
local shownBlock: string? = nil -- (what blocked() said when the list was drawn)
local listHeight = 0

local function decode(attr: string): { { [string]: any } }
	local raw = player:GetAttribute(attr)
	if typeof(raw) ~= "string" or raw == "" then
		return {}
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(list) == "table" then list else {}
end

local function humanoid(): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function onHeist(): boolean
	local h = humanoid()
	return gs:GetAttribute("Mode") == "Career"
		and gs:GetAttribute("CareerPhase") == "Heist"
		and player:GetAttribute("Status") == "Alive"
		and h ~= nil
		and h.Health > 0
end

-- Why nothing can be dropped right now (nil: it can). The server checks the same.
local function blocked(): string?
	local h = humanoid()
	if h and h.SeatPart then
		return "Not from a seat."
	elseif player:GetAttribute("CarryingHeavy") == true then
		return "Not with your hands full."
	elseif player:GetAttribute("Hidden") or player:GetAttribute("Ragdoll") or player:GetAttribute("InCutscene") then
		return "Not now."
	end
	return nil
end

local function click()
	if ctx and ctx.Audio then
		ctx.Audio.play("Click", { Volume = 0.4, PlaybackSpeed = 1.1 })
	end
end

local function send(value: { [string]: any })
	Net.Request:FireServer("Drive", value)
end

local function held(): string
	if ctx and ctx.Hotbar and typeof(ctx.Hotbar.equipped) == "function" then
		return ctx.Hotbar.equipped()
	end
	return player:GetAttribute("Equipped") or "Flashlight"
end

-- The pouch's line: "Grenades 2 · Medkit 1".
local function pouchLine(): string
	local parts = {}
	for _, g in Shared.Gear do
		local n = if g.kind == "consumable" then Shared.count(player, g.id) else 0
		if n > 0 then
			table.insert(parts, string.format("%s %d", g.name, n))
		end
	end
	return table.concat(parts, " · ")
end

-- Building --------------------------------------------------------------------------------------

-- At the row's start, the thing's picture: `icon` an image (the kit's: Shared.CareerIcons),
-- `lootId` a loot kind, its own model (Career/LootView), or `kitId` a piece of kit with no image,
-- its own model (UI/ItemView).
local function row(
	order: number,
	name: string,
	detail: string?,
	detailColor: Color3?,
	onDrop: (() -> ())?,
	icon: string?,
	lootId: string?,
	kitId: string?
)
	if icon or not ItemView.has(kitId) then
		kitId = nil
	end
	listHeight += ROW_H + 4
	local f = Theme.new("Frame", {
		Size = UDim2.new(1, -6, 0, ROW_H),
		BackgroundColor3 = C.PanelLight,
		BackgroundTransparency = if onDrop then 0.35 else 0.75,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = rows,
	})
	Theme.corner(f, 4)
	local indent = 10
	if icon or lootId or kitId then
		local pic = Theme.new("ImageLabel", {
			Name = "Icon",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 4, 0.5, 0),
			Size = UDim2.fromOffset(ROW_H - 6, ROW_H - 6),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Crop,
			Image = icon or "",
			Parent = f,
		})
		Theme.corner(pic, 3)
		if lootId then
			LootView.set(pic, lootId)
		elseif kitId then
			ItemView.set(pic, kitId)
		end
		indent = ROW_H + 4
	end
	Theme.label({
		Position = UDim2.fromOffset(indent, 0),
		Size = UDim2.new(0.5, -indent, 1, 0),
		Font = Theme.Title,
		TextSize = 17,
		TextColor3 = if onDrop or detail then OFF else MUTED,
		TextTransparency = if onDrop or detail then 0 else 0.35,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextWrapped = false,
		Text = name,
		Parent = f,
	})
	if detail then
		-- (a worth in the title face; a note, the pouch's line, in the reading one: the typewriter
		-- at 12 was hard to make out. With no DROP at the row's end the line runs to it.)
		Theme.label({
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.new(0.5, if onDrop then -100 else -10, 1, 0),
			Font = if detailColor then Theme.Title else Theme.Read,
			TextSize = if detailColor then 16 else 13,
			TextColor3 = detailColor or MUTED,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextWrapped = false,
			Text = detail,
			Parent = f,
		})
	end
	if onDrop then
		local why = blocked()
		local b = Theme.button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, 0),
			Size = UDim2.fromOffset(82, 24),
			Font = Theme.Title,
			TextSize = 15,
			Text = "DROP",
			BackgroundColor3 = C.Panel,
			AutoButtonColor = why == nil,
			Active = why == nil,
			TextTransparency = if why then 0.55 else 0,
			Parent = f,
		})
		b.MouseButton1Click:Connect(function()
			if b.Active and not blocked() then
				click()
				onDrop()
			end
		end)
		firstButton = firstButton or b
	end
end

local function section(order: number, text: string)
	listHeight += 20 + 4
	Theme.label({
		Size = UDim2.new(1, -6, 0, 20),
		Font = Theme.Title,
		TextSize = 14,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Text = text,
		LayoutOrder = order,
		Parent = rows,
	})
end

local function rebuild()
	for _, child in rows:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	firstButton = nil
	listHeight = 0
	shownBlock = blocked()
	local kit = decode("BagKit")
	local loot = decode("Bag")
	local size = math.max(tonumber(player:GetAttribute("BagSize")) or Shared.bagSize(player), #loot)
	local hand = Shared.gearOf(held())
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	section(nextOrder(), "KIT")
	if #kit == 0 then
		row(nextOrder(), "Nothing", nil)
	end
	for _, k in kit do
		local id = tostring(k.id)
		local name = tostring(k.name or id)
		if k.kind == "pouch" then
			row(nextOrder(), name, pouchLine(), nil, nil, CareerIcons.kit(k), nil, id)
		else
			-- (Shared's GEAR_FOREVER: nothing bought is put down, so the row has no DROP.)
			local drop = if Shared.GearForever
				then nil
				else function()
					send({ career = "Drop", gear = id })
				end
			row(nextOrder(), name, if hand == id then "In your hands" else "", nil, drop, CareerIcons.kit(k), nil, id)
		end
	end
	section(nextOrder(), "LOOT BAG")
	local worth = 0
	for i, e in loot do
		local v = tonumber(e.value) or 0
		worth += v
		local name = tostring(e.name or "?")
		row(
			nextOrder(),
			name,
			Config.money(v),
			VALUE_COLOR,
			function()
				send({ career = "Drop", loot = i, name = name })
			end,
			if e.gear then CareerIcons.kit({ id = e.gear }) else nil,
			if e.gear then nil else tostring(e.id),
			if e.gear then tostring(e.gear) else nil
		)
	end
	for _ = #loot + 1, size do
		row(nextOrder(), "Empty", nil)
	end
	countLabel.Text = string.format('BAG  %d/%d     <font color="#D6BC68">%s</font>', #loot, size, Config.money(worth))
	footLabel.Text = shownBlock or "Dropped gear only comes home in the truck."
	-- (as tall as it needs, up to a point: then it scrolls)
	rows.Size = UDim2.new(1, 0, 0, math.min(listHeight + 2, MAX_ROWS_H))
end

local function build()
	gui = Theme.screen("CareerInventory", 20)
	panel = Theme.panel({
		Name = "Inventory",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = gui,
	})
	scale = Theme.new("UIScale", { Parent = panel })
	Theme.padding(panel, 18)
	Theme.new("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = panel,
	})
	local top = Theme.new("Frame", {
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = panel,
	})
	Theme.label({
		Size = UDim2.fromScale(0.5, 1),
		Font = Theme.Title,
		TextSize = 28,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "INVENTORY",
		Parent = top,
	})
	countLabel = Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.5, 1),
		Font = Theme.Title,
		TextSize = 18,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = top,
	})
	-- (a thin red line under the title: the only red there is)
	Theme.new("Frame", {
		Size = UDim2.fromOffset(46, 2),
		BackgroundColor3 = C.Accent,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		LayoutOrder = 2,
		Parent = panel,
	})
	rows = Theme.new("ScrollingFrame", {
		Name = "Rows",
		Size = UDim2.new(1, 0, 0, 120),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = MUTED,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		LayoutOrder = 3,
		Parent = panel,
	})
	Theme.new("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 4),
		Parent = rows,
	})
	local bottom = Theme.new("Frame", {
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Parent = panel,
	})
	footLabel = Theme.label({
		Size = UDim2.new(1, -110, 1, 0),
		Font = Theme.Read,
		TextSize = 13,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = bottom,
	})
	Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 110, 1, 0),
		Font = Theme.Title,
		TextSize = 14,
		TextColor3 = MUTED,
		TextTransparency = 0.3,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "I  ·  CLOSE",
		Parent = bottom,
	})
end

-- Open / close ------------------------------------------------------------------------------------

local function close()
	if not isOpen then
		return
	end
	isOpen = false
	panel.Visible = false
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(panel) then
		GuiService.SelectedObject = nil
	end
	if ctx and ctx.Controls then
		ctx.Controls.setCursorFree(false)
	end
end

local function open()
	if isOpen or not onHeist() then
		return
	end
	isOpen = true
	local cam = workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		scale.Scale = math.clamp(math.min((vp.X - 32) / WIDTH, (vp.Y - 32) / (MAX_ROWS_H + 150)), 0.55, 1)
	end
	rebuild()
	panel.Visible = true
	if ctx and ctx.Controls then
		ctx.Controls.setCursorFree(true)
	end
	local last = UserInputService:GetLastInputType()
	if firstButton and string.find(last.Name, "Gamepad", 1, true) then
		GuiService.SelectedObject = firstButton
	end
end

local function onOpenKey(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if isOpen then
		close()
		return Enum.ContextActionResult.Sink
	end
	local h = humanoid()
	if not onHeist() or (h and h.SeatPart) then
		return Enum.ContextActionResult.Pass -- (the d-pad's the car's lights while you drive)
	end
	open()
	return Enum.ContextActionResult.Sink
end

-- X: whatever's in your hands, if it's gear that can go (not the pouch's things).
local function onDropKey(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin or not onHeist() then
		return Enum.ContextActionResult.Pass
	end
	local gid = Shared.gearOf(held())
	if not gid or not Shared.droppable(player, gid) then
		return Enum.ContextActionResult.Pass
	end
	local why = blocked()
	if why then
		if ctx and ctx.HUD then
			ctx.HUD.notify(why, MUTED)
		end
		return Enum.ContextActionResult.Sink
	end
	send({ career = "Drop", gear = gid })
	return Enum.ContextActionResult.Sink
end

-- Bound only on a heist: no stray Bag button (or I and X) anywhere else.
local function updateBinding()
	local want = onHeist()
	if want and not bound then
		bound = true
		ContextActionService:BindAction(OPEN_ACTION, onOpenKey, true, Enum.KeyCode.I, Enum.KeyCode.DPadDown)
		ContextActionService:SetTitle(OPEN_ACTION, "Bag")
		ContextActionService:SetPosition(OPEN_ACTION, UDim2.new(1, -370, 1, -170))
		ContextActionService:BindAction(DROP_ACTION, onDropKey, false, Enum.KeyCode.X)
	elseif not want and bound then
		bound = false
		ContextActionService:UnbindAction(OPEN_ACTION)
		ContextActionService:UnbindAction(DROP_ACTION)
	end
	if not want then
		close()
	end
end

function Inventory.isOpen(): boolean
	return isOpen
end

function Inventory.init(c: any)
	ctx = c
	build()
	local function changed()
		if isOpen then
			rebuild()
		end
	end
	for _, attr in { "Bag", "BagSize", "BagKit", "CarryingHeavy", "Equipped", "Hidden", "Ragdoll" } do
		player:GetAttributeChangedSignal(attr):Connect(changed)
	end
	player.AttributeChanged:Connect(function(attr: string)
		if Shared.isKitAttr(attr) then
			changed()
		end
	end)
	player:GetAttributeChangedSignal("Status"):Connect(updateBinding)
	for _, attr in { "Mode", "Phase", "CareerPhase" } do
		gs:GetAttributeChangedSignal(attr):Connect(updateBinding)
	end
	UserInputService.InputBegan:Connect(function(input)
		if isOpen and (input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Escape) then
			close()
		end
	end)
	GuiService.MenuOpened:Connect(close)
	player.CharacterAdded:Connect(function()
		close()
		task.defer(updateBinding)
	end)
	task.spawn(function()
		-- (down, out of the heist, or into a seat: shut; a seat's note shows on the footer meanwhile)
		while true do
			task.wait(0.25)
			updateBinding()
			if isOpen then
				if not onHeist() then
					close()
				elseif blocked() ~= shownBlock then
					rebuild()
				end
			end
		end
	end)
	updateBinding()
end

return Inventory
