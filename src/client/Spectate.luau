-- Down (caught, shot, arrested), you stay with your own body: the camera holds where you fell till
-- you're back on your feet. Watching a friend is your call: Q / E or the on-screen arrows step
-- through the survivors and back to your body (it never moves off it by itself).
-- With a life to spare, getting back up is your call too: Space / the button asks the server
-- (the "GetUp" request, server/Round) from RespawnFrom on. Left alone you lie there and watch
-- (the server sets a RespawnAt only if Config.RespawnDelay says so: it doesn't, 2026-12-13).
-- Safely escaped, there's no body of yours out there: you watch your friends, as before.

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
local index = 0 -- (0: your own body; 1..n: a survivor. Escaped: 1..n only)
local active = false
local bar: Frame
local nameLabel: TextLabel
local prevButton: TextButton
local nextButton: TextButton
local upButton: TextButton
local GET_UP = "GigglesGetUp"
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

-- Your own body: the camera on it (the body you fell in is still your character till you're up).
-- If it's gone, the camera's left where it is.
local function watchBody(others: number)
	nameLabel.Text = if others > 0 then "Your body   ·   Q / E: watch a friend" else "Your body"
	local cam = workspace.CurrentCamera
	local c = player.Character
	local subject: Instance? = c and c:FindFirstChildOfClass("Humanoid")
	if subject and (subject :: Humanoid).RootPart == nil then
		subject = c and (c:FindFirstChild("UpperTorso") or c:FindFirstChild("Torso") or c:FindFirstChild("Head"))
	end
	if cam and subject and subject:IsDescendantOf(workspace) then
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = subject
	end
end

local function apply()
	if not active or isLocked() then
		return
	end
	local cam = workspace.CurrentCamera
	local list = targets()
	local down = player:GetAttribute("Status") == "Dead"
	prevButton.Visible = #list > 0
	nextButton.Visible = #list > 0
	if down then
		-- (Whoever you were watching is gone: back to your body, not on to the next one.)
		if index < 0 or index > #list then
			index = 0
		end
		if index == 0 then
			watchBody(#list)
			return
		end
	end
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
	if not down then
		index = (index - 1) % #list + 1
	end
	local target = list[index]
	nameLabel.Text = "Spectating: " .. target.DisplayName
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = target.Character:FindFirstChildOfClass("Humanoid")
	end
end

local function cycle(dir: number)
	if player:GetAttribute("Status") == "Dead" then
		index = (index + dir) % (#targets() + 1) -- (your body's one of the stops)
	else
		index += dir
	end
	apply()
end

-- Down with a life to spare: may they ask to get up yet?
local function canGetUp(): boolean
	local from = player:GetAttribute("RespawnFrom")
	return active
		and player:GetAttribute("Status") == "Dead"
		and player:GetAttribute("Respawning") == true
		and typeof(from) == "number"
		and workspace:GetServerTimeNow() >= from
end

local function getUp()
	if canGetUp() then
		Net.Request:FireServer("GetUp")
	end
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
		index = if status == "Dead" then 0 else 1
		-- Space / A: get back up (only while that's theirs to ask; else the key's left alone).
		ContextActionService:BindAction(GET_UP, function(_, s)
			if not canGetUp() then
				return Enum.ContextActionResult.Pass
			end
			if s == Enum.UserInputState.Begin then
				getUp()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
		task.spawn(function()
			while active do
				upButton.Visible = canGetUp()
				task.wait(0.15)
			end
			upButton.Visible = false
		end)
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
		if status == "Dead" then
			apply() -- (your body, at once; and again below, once whatever held the camera lets go)
		end
		task.delay(if status == "Escaped" then 6 else 4.5, apply)
	else
		ContextActionService:UnbindAction("GigglesSpecPrev")
		ContextActionService:UnbindAction("GigglesSpecNext")
		ContextActionService:UnbindAction(GET_UP)
		upButton.Visible = false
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
	upButton = Theme.button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -120),
		Size = UDim2.fromOffset(260, 44),
		Text = "GET BACK UP",
		TextSize = 18,
		Visible = false,
		Parent = gui,
	})
	upButton.MouseButton1Click:Connect(getUp)
	local prev = Theme.button({ Size = UDim2.fromOffset(50, 50), Text = "◀", TextSize = 24, Parent = bar })
	prevButton = prev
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
	nextButton = nxt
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
