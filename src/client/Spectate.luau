-- When you're dead (or safely escaped) you watch your friends try to survive.
-- Q / E or the on-screen arrows switch who you're watching.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Avatar = require(script.Parent.Avatar)
local Cutscene = require(script.Parent.Cutscene)
local Theme = require(script.Parent.UI.Theme)

local Spectate = {}

local player = Players.LocalPlayer
local gs = Net.gameState()
local index = 1
local active = false
local bar: Frame
local nameLabel: TextLabel
local isLocked: () -> boolean = function()
	return false
end

local function targets(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if
			p ~= player
			and p:GetAttribute("Status") == "Alive"
			and p.Character
			and p.Character:FindFirstChildOfClass("Humanoid")
		then
			table.insert(list, p)
		end
	end
	return list
end

local function apply()
	if not active or isLocked() then
		return
	end
	local cam = workspace.CurrentCamera
	local list = targets()
	if #list == 0 then
		nameLabel.Text = "No survivors left..."
		local monster = nil
		for _, c in workspace:GetChildren() do
			if c:IsA("Model") and c:GetAttribute("IsMonster") then
				monster = c
				break
			end
		end
		local head = monster and monster:FindFirstChild("Head")
		if head and cam then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = head
		end
		return
	end
	index = (index - 1) % #list + 1
	local target = list[index]
	nameLabel.Text = "Spectating: " .. target.DisplayName
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = target.Character:FindFirstChildOfClass("Humanoid")
	end
end

local function cycle(dir: number)
	index += dir
	apply()
end

local function refresh()
	local status = player:GetAttribute("Status")
	local phase = gs:GetAttribute("Phase")
	local should = (status == "Dead" or status == "Escaped") and (phase == "Playing" or phase == "Intro")
	if should == active then
		if active then
			apply()
		end
		return
	end
	active = should
	bar.Visible = active
	-- Spectating uses a free orbit camera; playing is first person only.
	Avatar.setFirstPerson(not active)
	if active then
		ContextActionService:BindAction("GigglesSpecPrev", function(_, s)
			if s == Enum.UserInputState.Begin then
				cycle(-1)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.Q, Enum.KeyCode.Left, Enum.KeyCode.DPadLeft)
		ContextActionService:BindAction("GigglesSpecNext", function(_, s)
			if s == Enum.UserInputState.Begin then
				cycle(1)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.E, Enum.KeyCode.Right, Enum.KeyCode.DPadRight)
		task.delay(if status == "Escaped" then 6 else 4.5, apply)
	else
		ContextActionService:UnbindAction("GigglesSpecPrev")
		ContextActionService:UnbindAction("GigglesSpecNext")
		-- Back on your feet mid-night (a life to spare, server/Round): your own eyes again.
		local cam = workspace.CurrentCamera
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if status == "Alive" and cam and h and not isLocked() then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = h
		end
	end
end

function Spectate.init(cameraLocked: () -> boolean)
	isLocked = cameraLocked
	local gui = Theme.screen("Spectate", 4)
	bar = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(420, 50),
		Visible = false,
		Parent = gui,
	})
	local prev = Theme.button({ Size = UDim2.fromOffset(50, 50), Text = "◀", TextSize = 24, Parent = bar })
	local nxt = Theme.button({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(50, 50),
		Text = "▶",
		TextSize = 24,
		Parent = bar,
	})
	nameLabel = Theme.label({
		Position = UDim2.fromOffset(56, 0),
		Size = UDim2.new(1, -112, 1, 0),
		Font = Theme.Bold,
		TextSize = 18,
		Text = "",
		Parent = bar,
	})
	prev.MouseButton1Click:Connect(function()
		cycle(-1)
	end)
	nxt.MouseButton1Click:Connect(function()
		cycle(1)
	end)
	player:GetAttributeChangedSignal("Status"):Connect(refresh)
	gs:GetAttributeChangedSignal("Phase"):Connect(refresh)
	local function hook(p: Player)
		p:GetAttributeChangedSignal("Status"):Connect(function()
			if active then
				task.delay(0.5, apply)
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
	-- The one you're watching quit, or a cutscene ended (anyone who died meanwhile was skipped).
	Players.PlayerRemoving:Connect(function()
		if active then
			task.delay(0.5, apply)
		end
	end)
	Cutscene.ended:Connect(function()
		if active then
			apply()
		end
	end)
	refresh()
end

return Spectate
