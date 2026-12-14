-- The end-of-night choice, just under the results card (UI/Scares). Everyone who was in the
-- night picks (server/Round):
--   * Someone got out: on to the next night (or this one again, when the next isn't open to the
--     party) or back to camp. One choice for all: most votes win, a tie goes to the host, no
--     pick in time = camp.
--   * Nobody got out (GameState EndFailed): TRY AGAIN or BACK TO CAMP, each for themselves.
--     It closes once everyone has picked (or the timer runs out: no pick = camp); whoever
--     picked TRY AGAIN goes again together. "2/3 ready" shows how many are going.
-- Quiet on purpose: plain light type, red only as a thin accent.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Parent.Audio)
local Theme = require(script.Parent.Theme)

local NightEnd = {}

local player = Players.LocalPlayer
local gs = Net.gameState()
local C = Theme.Colors

local PICKED = Color3.fromRGB(40, 30, 30)
local MUTED = "#968c82"
local PLAIN = Enum.Font.Gotham

local gui: ScreenGui
local panel: Frame
local cursor: TextButton
local titleLabel: TextLabel
local timerLabel: TextLabel
local goButton: TextButton
local campButton: TextButton
local goVoters: TextLabel
local campVoters: TextLabel
local note: TextLabel

-- The voters still in the server, and the names of those who picked `choice`.
local function voters(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("EndVoter") then
			table.insert(list, p)
		end
	end
	return list
end

local function namesFor(list: { Player }, choice: string): { string }
	local names = {}
	for _, p in list do
		if p:GetAttribute("EndVote") == choice then
			table.insert(names, p.DisplayName)
		end
	end
	return names
end

local function style(b: TextButton, picked: boolean, enabled: boolean)
	b.BackgroundColor3 = if picked then PICKED else C.PanelLight
	b.AutoButtonColor = enabled
	b.Active = enabled
	b.TextTransparency = if enabled or picked then 0 else 0.45
	local stroke = b:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if picked then C.Accent else C.Stroke
	end
end

local function buttonText(main: string, sub: string): string
	return string.format("%s\n<font size='13' color='%s'>%s</font>", main, MUTED, sub)
end

local function refresh()
	local ends = gs:GetAttribute("EndEnds") or 0
	local show = ends > 0 and player:GetAttribute("EndVoter") == true
	gui.Enabled = show
	panel.Visible = show
	cursor.Visible = show
	if not show then
		return
	end
	local failed = gs:GetAttribute("EndFailed") == true
	local option = gs:GetAttribute("EndOption")
	local night = gs:GetAttribute("EndNight")
	local d = Config.getDifficulty(night)
	local nightName = d.Name or tostring(night)
	local choice = gs:GetAttribute("EndChoice") or ""
	local decided = choice ~= ""
	local mine = player:GetAttribute("EndVote")
	local list = voters()
	local goPick = if failed then "Retry" else "Next"

	if failed then
		goButton.Text = buttonText("Try again", nightName .. " · " .. tostring(gs:GetAttribute("Difficulty") or ""))
	elseif option == "Next" then
		goButton.Text = buttonText("Next night", nightName .. (if d.Title then " · " .. d.Title else ""))
	else
		goButton.Text = buttonText("Play again", nightName .. ", once more")
	end
	campButton.Text = buttonText("Back to the lobby", "the trucks")

	-- Highlight: after a wipe your own pick is what happens to you; otherwise the group's.
	local goLit = if decided and not failed then choice == "Next" else mine == goPick
	local campLit = if decided and not failed then choice == "Lobby" else mine == "Lobby"
	if failed and decided and mine ~= "Retry" then
		campLit = true -- (no pick in time counts as camp)
	end
	style(goButton, goLit, not decided)
	style(campButton, campLit, not decided)

	local goNames = namesFor(list, goPick)
	local campNames = namesFor(list, "Lobby")
	if failed and #list > 1 then
		local ready = string.format("%d/%d ready", #goNames, #list)
		goVoters.Text = if #goNames > 0 then ready .. "  ·  " .. table.concat(goNames, ", ") else ready
	else
		goVoters.Text = table.concat(goNames, ", ")
	end
	campVoters.Text = table.concat(campNames, ", ")

	if decided then
		if failed then
			titleLabel.Text = if mine == "Retry" then "Going again" else "Back to the lobby"
		else
			titleLabel.Text = if choice == "Lobby"
				then "Back to the lobby"
				elseif option == "Next" then "On to " .. nightName
				else "One more try"
		end
		note.Text = ""
		return
	end
	titleLabel.Text = "What now?"
	if #list <= 1 then
		note.Text = "No pick in time: back to the lobby."
	elseif failed then
		note.Text = "Everyone picks for themselves. No pick: back to the lobby."
	else
		local host = Players:GetPlayerByUserId(gs:GetAttribute("EndHost") or 0)
		note.Text = "Most votes wins"
			.. (if host then " · a tie goes to " .. host.DisplayName else "")
			.. " · no pick: back to the lobby."
	end
end

local function vote(choice: string)
	if (gs:GetAttribute("EndChoice") or "") ~= "" then
		return
	end
	Audio.play("Click", { Volume = 0.4, PlaybackSpeed = 1.05 })
	Net.Request:FireServer("EndVote", choice)
end

function NightEnd.isOpen(): boolean
	return panel ~= nil and panel.Visible
end

function NightEnd.init()
	gui = Theme.screen("NightEnd", 21) -- over the results card (Scares, 20)
	gui.Enabled = false
	cursor = Theme.new("TextButton", {
		Name = "Cursor",
		Size = UDim2.fromOffset(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		Modal = true,
		Visible = false,
		Parent = gui,
	})
	panel = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 200), -- the results card is 380 tall, centred
		Size = UDim2.fromOffset(560, 150),
		Visible = false,
		Parent = gui,
	})
	Theme.padding(panel, 12)
	titleLabel = Theme.label({
		Size = UDim2.new(1, -60, 0, 26),
		Font = Theme.Title,
		TextSize = 20,
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "What now?",
		Parent = panel,
	})
	timerLabel = Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(60, 26),
		Font = PLAIN,
		TextSize = 15,
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = panel,
	})
	local function choiceButton(x: number, pick: () -> string): (TextButton, TextLabel)
		local b = Theme.button({
			Position = UDim2.new(x, if x > 0 then 4 else 0, 0, 32),
			Size = UDim2.new(0.5, -4, 0, 54),
			Font = Theme.Title,
			TextSize = 19,
			RichText = true,
			Text = "",
			Parent = panel,
		})
		b.MouseButton1Click:Connect(function()
			if b.Active then
				vote(pick())
			end
		end)
		local names = Theme.label({
			Position = UDim2.new(x, if x > 0 then 4 else 0, 0, 90),
			Size = UDim2.new(0.5, -4, 0, 18),
			Font = PLAIN,
			TextSize = 13,
			TextColor3 = C.Text,
			TextTransparency = 0.15,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = "",
			Parent = panel,
		})
		return b, names
	end
	goButton, goVoters = choiceButton(0, function()
		return if gs:GetAttribute("EndFailed") == true then "Retry" else "Next"
	end)
	campButton, campVoters = choiceButton(0.5, function()
		return "Lobby"
	end)
	note = Theme.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 16),
		Font = PLAIN,
		TextSize = 12,
		TextColor3 = C.Muted,
		Text = "",
		Parent = panel,
	})

	for _, attr in { "EndEnds", "EndChoice", "EndOption", "EndNight", "EndHost", "EndFailed", "Difficulty" } do
		gs:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	local function hook(p: Player)
		p:GetAttributeChangedSignal("EndVote"):Connect(refresh)
		p:GetAttributeChangedSignal("EndVoter"):Connect(refresh)
	end
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
	local shown = -1
	RunService.Heartbeat:Connect(function()
		if not panel.Visible then
			return
		end
		local left = math.max(0, math.ceil((gs:GetAttribute("EndEnds") or 0) - workspace:GetServerTimeNow()))
		if (gs:GetAttribute("EndChoice") or "") ~= "" then
			left = 0
		end
		if left ~= shown then
			shown = left
			timerLabel.Text = if left > 0 then tostring(left) else ""
		end
	end)
	refresh()
end

return NightEnd
