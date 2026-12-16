-- The truck panel: shows while you're in one of the lobby's party pads (server/Tents). Players
-- read TRUCK everywhere; the code's names stay "tent" on purpose (this module, GameState.Tents,
-- the "Tent" attribute, the "TentSet" / "TentStart" / "TentLeave" requests). The host
-- picks the night (locked ones greyed out, with why), the mode (lives each), friends only and
-- the party size, then presses START; everyone else sees the same choices and the countdown.
-- The cursor is free while the panel is up (a Modal button). To leave: jump (SPACE, a gamepad's A,
-- a phone's jump button), walk out, or press LEAVE.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Parent.Audio)
local Avatar = require(script.Parent.Parent.Avatar)
local Theme = require(script.Parent.Theme)

local Tents = {}

local player = Players.LocalPlayer
local gs = Net.gameState()
local C = Theme.Colors

local PICKED = Color3.fromRGB(96, 30, 28)
local IDLE = C.PanelLight
local LOCKED = Color3.fromRGB(22, 20, 22)
local HEART = "#d0504a"
local MUTED = "#9a8f84"

local gui: ScreenGui
local panel: Frame
local titleLabel: TextLabel
local membersLabel: TextLabel
local statusLabel: TextLabel
local nightButtons: { [string]: TextButton } = {}
local modeButtons: { [string]: TextButton } = {}
local sizeButtons: { TextButton } = {}
local friendsButton: TextButton
local startButton: TextButton
local leaveButton: TextButton
local hostNote: TextLabel
local cursor: TextButton
local current: Folder? = nil
local currentConn: RBXScriptConnection? = nil

local function send(action: string, a: any?, b: any?)
	Audio.play("Click", { Volume = 0.35, PlaybackSpeed = 1.1 })
	Net.Request:FireServer(action, a, b)
end

local function tentFolder(): Folder?
	local id = player:GetAttribute("Tent")
	local all = gs:FindFirstChild("Tents")
	local f = typeof(id) == "string" and all and all:FindFirstChild(id)
	return if f and f:IsA("Folder") then f else nil
end

local function split(s: any, sep: string): { string }
	local out = {}
	if typeof(s) ~= "string" then
		return out
	end
	for piece in string.gmatch(s, "[^" .. sep .. "]+") do
		table.insert(out, piece)
	end
	return out
end

local function nameOf(id: string): string
	local p = Players:GetPlayerByUserId(tonumber(id) or 0)
	return if p then p.DisplayName else "?"
end

local function style(b: TextButton, picked: boolean, enabled: boolean, locked: boolean?)
	b.BackgroundColor3 = if locked then LOCKED elseif picked then PICKED else IDLE
	b.TextTransparency = if locked then 0.55 elseif enabled or picked then 0 else 0.3
	b.AutoButtonColor = enabled and not locked
	b.Active = enabled and not locked
	local stroke = b:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if picked then C.Accent else C.Stroke
		stroke.Transparency = if locked then 0.6 else 0
	end
end

local function section(text: string, order: number)
	Theme.label({
		Size = UDim2.new(1, 0, 0, 16),
		Font = Theme.Bold,
		TextSize = 12,
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		LayoutOrder = order,
		Parent = panel,
	})
end

local function row(order: number, height: number): Frame
	local f = Theme.new("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = panel,
	})
	Theme.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = f,
	})
	return f
end

local function refresh()
	local f = tentFolder()
	local inLobby = player:GetAttribute("Status") == "Lobby"
	panel.Visible = f ~= nil and inLobby
	gui.Enabled = panel.Visible
	cursor.Visible = panel.Visible
	if not f or not inLobby then
		return
	end
	local members = split(f:GetAttribute("Members"), ",")
	local hostId = f:GetAttribute("Host") or 0
	local isHost = hostId == player.UserId
	local countdown = f:GetAttribute("Countdown") or 0
	local launching = f:GetAttribute("Launching") == true
	local maxPlayers = f:GetAttribute("MaxPlayers") or Config.MaxPartySize
	local canEdit = isHost and countdown <= 0 and not launching
	local hostName = nameOf(tostring(hostId))

	titleLabel.Text = string.upper(f:GetAttribute("Name") or f.Name)
	local names = {}
	for _, id in members do
		table.insert(names, (if tonumber(id) == hostId then "👑 " else "") .. nameOf(id))
	end
	membersLabel.Text =
		string.format("%s   <font color='%s'>%d/%d</font>", table.concat(names, " · "), MUTED, #members, maxPlayers)

	local open = split(f:GetAttribute("Unlocked"), ",")
	local why = {}
	for _, entry in split(f:GetAttribute("Locks"), ";") do
		local id, reason = string.match(entry, "^([^=]+)=(.*)$")
		if id then
			why[id] = reason
		end
	end
	local night = f:GetAttribute("Night")
	for id, b in nightButtons do
		local d = Config.getDifficulty(id)
		local isOpen = table.find(open, id) ~= nil
		b.Text = if isOpen
			then string.format(
				"<b>%s</b>   <font color='%s'>%s</font>",
				string.upper(d.Name or id),
				MUTED,
				d.Title or ""
			)
			else string.format(
				"🔒 <b>%s</b>   <font color='%s'>%s</font>",
				string.upper(d.Name or id),
				MUTED,
				why[id] or "Locked"
			)
		style(b, id == night, canEdit, not isOpen)
	end
	local mode = f:GetAttribute("Mode")
	for id, b in modeButtons do
		style(b, id == mode, canEdit)
	end
	local cap = Config.partySize(f:GetAttribute("Night"))
	for n, b in sizeButtons do
		b.Visible = n <= cap
		style(b, n == maxPlayers, canEdit and n >= #members and n <= cap)
	end
	local friendsOnly = f:GetAttribute("FriendsOnly") == true
	friendsButton.Text = "FRIENDS ONLY: " .. (if friendsOnly then "ON" else "OFF")
	style(friendsButton, friendsOnly, canEdit)

	-- One night per server when nights run locally (Studio, or a party server's own campfire).
	local busyHere = gs:GetAttribute("Teleports") ~= true and gs:GetAttribute("Phase") ~= "Lobby"
	if launching then
		startButton.Text = "LEAVING..."
		statusLabel.Text = "Here we go..."
	elseif countdown > 0 then
		startButton.Text = if isHost then string.format("CANCEL  (%d)", countdown) else "LEAVING IN " .. countdown
		statusLabel.Text = string.format("Leaving in %d...", countdown)
	elseif busyHere then
		startButton.Text = "A NIGHT IS RUNNING HERE"
		statusLabel.Text = "Wait for it to finish."
	elseif isHost then
		startButton.Text = "START"
		statusLabel.Text = if #members < maxPlayers
			then "Friends can still join. Press START when ready."
			else "Everyone's in. Press START."
	else
		startButton.Text = "WAITING FOR " .. string.upper(hostName)
		statusLabel.Text = hostName .. " starts the night."
	end
	local canStart = isHost and not launching and (countdown > 0 or not busyHere)
	startButton.BackgroundColor3 = if canStart then Color3.fromRGB(150, 34, 30) else IDLE
	startButton.AutoButtonColor = canStart
	startButton.Active = canStart
	startButton.TextTransparency = if canStart or countdown > 0 then 0 else 0.3
	leaveButton.Visible = not launching
	local out = if UserInputService.KeyboardEnabled then "SPACE to leave." else "Jump to leave."
	hostNote.Text = if isHost then "You're the host. " .. out else "Only " .. hostName .. " can change these. " .. out
end

local function watch()
	local f = tentFolder()
	if f == current then
		return
	end
	if currentConn then
		currentConn:Disconnect()
		currentConn = nil
	end
	if f and not current then
		-- Ducking in through the flap, into first person: the camera can't hold a pulled-back view
		-- inside the canvas (it's not solid to it), so it would end up outside, looking at the tent.
		Audio.play("Pickup", { Volume = 0.6, PlaybackSpeed = 0.75 })
		if not Avatar.isFirstPerson() then
			Avatar.setFirstPerson(true)
		end
	end
	current = f
	if f then
		currentConn = f.AttributeChanged:Connect(refresh)
	end
	refresh()
end

function Tents.isOpen(): boolean
	return panel ~= nil and panel.Visible
end

function Tents.init()
	gui = Theme.screen("Tents", 6)
	gui.Enabled = false
	panel = Theme.panel({
		-- (Bottom-right: centred, its top ran over the coins and the troll shop button.)
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(360, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = gui,
	})
	Theme.padding(panel, 14)
	Theme.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = panel })
	-- Frees the mouse from the first-person lock while the panel is up (the gui is disabled
	-- otherwise, which hides it).
	cursor = Theme.new("TextButton", {
		Name = "Cursor",
		Size = UDim2.fromOffset(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		Modal = true,
		Visible = false,
		Parent = gui,
	})

	titleLabel = Theme.label({
		Size = UDim2.new(1, 0, 0, 34),
		Font = Theme.Title,
		TextSize = 28,
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		LayoutOrder = 1,
		Parent = panel,
	})
	membersLabel = Theme.label({
		Size = UDim2.new(1, 0, 0, 20),
		Font = Theme.Bold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
		LayoutOrder = 2,
		Parent = panel,
	})
	statusLabel = Theme.label({
		Size = UDim2.new(1, 0, 0, 20),
		TextSize = 15,
		TextColor3 = Color3.fromRGB(255, 214, 160),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		LayoutOrder = 3,
		Parent = panel,
	})

	section("NIGHT", 10)
	for i, id in Config.Nights do
		local b = Theme.button({
			Size = UDim2.new(1, 0, 0, 36),
			Font = Theme.Bold,
			TextSize = 15,
			RichText = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = id,
			LayoutOrder = 10 + i,
			Parent = panel,
		})
		Theme.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 8), Parent = b })
		b.MouseButton1Click:Connect(function()
			if b.Active then
				send("TentSet", "Night", id)
			end
		end)
		nightButtons[id] = b
	end

	-- (Shared.Economy's HEARTS_FROM_ONE: hearts are bought at the truck's computer and every job
	-- starts with one, so a mode gives none and its button draws none.)
	-- (Shared.Economy's LIVES_MODE_CAP, 2026-12-15, the owner: "max lives will only ever be three,
	-- and that's on easy mode, medium 2, hard 1". The mode is the most hearts anyone has on the
	-- job, so each button draws its hearts again, and the heading says what they are: the most,
	-- since a regular player starts with one and buys up to them.)
	local capped = Config.Economy.LIVES_MODE_CAP == true
	local bought = Config.Economy.HEARTS_FROM_ONE == true and not capped
	section(
		if bought
			then "MODE"
			elseif capped and Config.Economy.HEARTS_FROM_ONE == true then "MODE  ·  max hearts"
			else "MODE  ·  lives each",
		20
	)
	local modes = row(21, 46)
	for i, id in Config.ModeOrder do
		local lives = Config.getMode(id).Lives or 1
		local b = Theme.button({
			Size = UDim2.new(1 / #Config.ModeOrder, -4, 1, 0),
			Font = Theme.Bold,
			TextSize = 15,
			RichText = true,
			Text = if bought
				then string.upper(id)
				else string.format(
					"%s\n<font color='%s'>%s</font>",
					string.upper(id),
					HEART,
					string.rep("♥", lives)
				),
			LayoutOrder = i,
			Parent = modes,
		})
		b.MouseButton1Click:Connect(function()
			if b.Active then
				send("TentSet", "Mode", id)
			end
		end)
		modeButtons[id] = b
	end

	section("PARTY", 30)
	local party = row(31, 32)
	friendsButton = Theme.button({
		Size = UDim2.new(0, 122, 1, 0), -- (narrow enough for five party sizes beside it)
		TextSize = 12,
		Text = "FRIENDS ONLY: OFF",
		LayoutOrder = 1,
		Parent = party,
	})
	friendsButton.MouseButton1Click:Connect(function()
		local f = tentFolder()
		if friendsButton.Active and f then
			send("TentSet", "FriendsOnly", not f:GetAttribute("FriendsOnly"))
		end
	end)
	Theme.label({
		Size = UDim2.new(0, 30, 1, 0),
		Font = Theme.Bold,
		TextSize = 12,
		TextColor3 = C.Muted,
		Text = "MAX",
		LayoutOrder = 2,
		Parent = party,
	})
	for n = 1, Config.MaxPartySize do
		local b = Theme.button({
			Size = UDim2.new(0, 28, 1, 0),
			TextSize = 15,
			Text = tostring(n),
			LayoutOrder = 2 + n,
			Parent = party,
		})
		b.MouseButton1Click:Connect(function()
			if b.Active then
				send("TentSet", "MaxPlayers", n)
			end
		end)
		sizeButtons[n] = b
	end

	startButton = Theme.button({
		Size = UDim2.new(1, 0, 0, 46),
		Font = Theme.Title,
		TextSize = 28,
		Text = "START",
		LayoutOrder = 40,
		Parent = panel,
	})
	startButton.MouseButton1Click:Connect(function()
		if startButton.Active then
			send("TentStart")
		end
	end)
	leaveButton = Theme.button({
		Size = UDim2.new(1, 0, 0, 30),
		TextSize = 14,
		TextColor3 = C.Muted,
		Text = "LEAVE THE TRUCK",
		LayoutOrder = 41,
		Parent = panel,
	})
	leaveButton.MouseButton1Click:Connect(function()
		send("TentLeave")
	end)
	-- Jumping gets you out (SPACE, a gamepad's A, a phone's jump button: every one asks to jump).
	local lastJump = 0
	UserInputService.JumpRequest:Connect(function()
		local f = current
		if not f or f:GetAttribute("Launching") == true or os.clock() - lastJump < 1 then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		end
		lastJump = os.clock()
		send("TentLeave")
	end)
	hostNote = Theme.label({
		Size = UDim2.new(1, 0, 0, 16),
		TextSize = 12,
		TextColor3 = C.Muted,
		Text = "",
		LayoutOrder = 50,
		Parent = panel,
	})

	player:GetAttributeChangedSignal("Tent"):Connect(watch)
	player:GetAttributeChangedSignal("Status"):Connect(refresh)
	gs:GetAttributeChangedSignal("Phase"):Connect(refresh)
	Players.PlayerAdded:Connect(refresh)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
	task.spawn(function()
		gs:WaitForChild("Tents", 30)
		watch()
	end)
end

return Tents
