-- Lobby text: no menus, just a few quiet grey lines in the top left corner, a narrow column
-- (about the width of the in-round battery meter and its hint). The top line says what to do
-- next (get into a truck; its panel, UI/Tents, takes over once you're in one); the rest are the
-- controls. (Players read "truck"; the code's names for the party pads are still "tent": the
-- "Tent" attribute read below, UI/Tents, server/Tents.)
-- With Config.ControlsList on (2026-12-16) the controls aren't said here: UI/KeyList's list,
-- the same one a round has, stands under the top line (it finds this module's frame, "Lines").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Theme)
local Brightness = require(script.Parent.Parent.Brightness)

local Lobby = {}

local player = Players.LocalPlayer
local gs = Net.gameState()

local CONTROLS = table.concat({
	"Click / F / L  light · B  wind",
	"Shift  run · C  crouch",
	"E  use, hide · 1–0  items · Q  more",
	"V / T  first / third person · R  reload",
	"Hold Alt  free look", -- (client/FreeLook)
}, "\n")

-- The controls, and last the brightness setting (client/Brightness: K, works in a night too),
-- with its level once it's been turned up.
local function controlsText(): string
	local level = Brightness.level()
	return CONTROLS
		.. "\nK  brightness"
		.. (if level > 0 then string.format(" (%d/%d)", level, Brightness.max()) else "")
end

local holder: Frame
local statusLabel: TextLabel

local function line(order: number, size: number, color: Color3, transparency: number): TextLabel
	return Theme.new("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = size,
		TextColor3 = color,
		TextTransparency = transparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		LineHeight = 1.25,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order,
		Text = "",
		Parent = holder,
	})
end

local function refresh()
	local inLobby = player:GetAttribute("Status") == "Lobby"
	holder.Visible = inLobby
	if not inLobby then
		return
	end
	local waiting = gs:GetAttribute("PartyWaiting")
	if typeof(waiting) == "string" and waiting ~= "" then
		statusLabel.Text = waiting .. "\nStarts when everyone's here."
	elseif player:GetAttribute("Tent") then
		statusLabel.Text = "In a truck. The host starts the night."
	elseif gs:GetAttribute("Phase") ~= "Lobby" and gs:GetAttribute("Teleports") ~= true then
		statusLabel.Text = "A night's under way. Yours can start after."
	else
		statusLabel.Text =
			string.format("Walk into a truck to start a night (up to %d).", Config.partySize(Config.DefaultNight))
	end
end

function Lobby.init()
	local gui = Theme.screen("Lobby", 3)
	holder = Theme.new("Frame", {
		Name = "Lines", -- (UI/KeyList puts its list under this)
		Position = UDim2.fromOffset(24, 64), -- (under Roblox's own buttons)
		Size = UDim2.fromOffset(170, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = holder })
	statusLabel = line(1, 14, Color3.fromRGB(196, 186, 170), 0.1)
	if not Config.ControlsList then
		local controls = line(2, 12, Color3.fromRGB(150, 144, 136), 0.25)
		controls.Text = controlsText()
		Brightness.onChanged(function()
			controls.Text = controlsText()
		end)
	end

	for _, attr in { "Status", "Tent" } do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	for _, attr in { "Phase", "PartyWaiting", "Teleports" } do
		gs:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	refresh()
end

return Lobby
