-- ModuleScript → Client.Nights.Career.Hacker
-- The ATM's prompts and the skimmer's bar (server: Nights/Career/Hacker; docs/CAREER.md, "Hacking"):
--   Each CareerHackPrompt (attribute Act "Hack" | "Card", on the town's ATM; the model's Hacked) is
--   set up here for you alone: "Run a card" only with a card in your bag; both gone once the ATM's
--   been cracked, and while you couldn't use it (down, hiding, carrying something heavy). The hold
--   is your level's (Shared.Hacking: HackTime[level] for the hack, RunTime for a card) and none at
--   all without it, so a press just gets the server's note of what it takes. With both up, the
--   hack's on G (ButtonY) and the card's on E (ButtonX). The card prompt names the card it'd run.
--   The skimmer at work (CareerSkimUntil / CareerSkimTime, server time): "Running the card" over a
--   thin bar, in the quiet style of Wounds' "Patching up".

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local HackerFx = {}

local player = Players.LocalPlayer
local H = Shared.Hacking
local TAG = "CareerHackPrompt"
local OFF_WHITE = Color3.fromRGB(232, 224, 210)
local EVERY = 0.25 -- s between the prompts' look-overs (and on any change that matters)

local prompts: { [ProximityPrompt]: boolean } = {}
local dirty = true
local gui: ScreenGui? = nil
local line: TextLabel? = nil
local track: Frame? = nil
local bar: Frame? = nil

local function bag(): { any }
	local raw = player:GetAttribute("Bag")
	if typeof(raw) ~= "string" or raw == "" then
		return {}
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(list) == "table" then list else {}
end

local function onHeist(): boolean
	local gs = Net.gameState()
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function free(): boolean
	return player:GetAttribute("Status") == "Alive"
		and player:GetAttribute("CareerDowned") ~= true
		and player:GetAttribute("CarryingHeavy") ~= true
		and not player:GetAttribute("Hidden")
end

local function set(p: ProximityPrompt, key: string, value: any)
	if (p :: any)[key] ~= value then
		(p :: any)[key] = value
	end
end

local function refresh()
	local open = onHeist() and free()
	local lv = Shared.hackerLevel(player)
	local _, card, anyCard = Shared.bestCard(bag(), lv)
	-- What each shows, then the keys (by the ATM: both up puts the hack on G).
	local shown: { [ProximityPrompt]: boolean } = {}
	for p in prompts do
		if not p.Parent then
			prompts[p] = nil
			continue
		end
		local model = p:FindFirstAncestorOfClass("Model")
		local hacked = model ~= nil and model:GetAttribute("Hacked") == true
		local act = p:GetAttribute("Act")
		local on = open and not hacked and (act == "Hack" or anyCard)
		shown[p] = on
		set(p, "Enabled", on)
		if act == "Hack" then
			set(p, "HoldDuration", if lv > 0 then H.HackTime[math.min(lv, #H.HackTime)] else 0)
		else
			set(p, "HoldDuration", if card then H.RunTime else 0)
			set(p, "ObjectText", if card then "ATM · " .. card.name else "ATM")
		end
	end
	for p, on in shown do
		if p:GetAttribute("Act") == "Hack" then
			local other = p.Parent and p.Parent:FindFirstChild("CardPrompt")
			local both = on and other ~= nil and shown[other :: ProximityPrompt] == true
			set(p, "KeyboardKeyCode", if both then Enum.KeyCode.G else Enum.KeyCode.E)
			set(p, "GamepadKeyCode", if both then Enum.KeyCode.ButtonY else Enum.KeyCode.ButtonX)
		end
	end
end

local function track_(p: Instance)
	if p:IsA("ProximityPrompt") then
		prompts[p] = true
		-- (off till looked over: no flash of a prompt that isn't yours)
		p.Enabled = false
		dirty = true
	end
end

local function ensureGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local g = Instance.new("ScreenGui")
	g.Name = "CareerHacker"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 34
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 1)
	l.Position = UDim2.new(0.5, 0, 1, -132)
	l.Size = UDim2.fromOffset(400, 28)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.Oswald
	l.TextSize = 22
	l.TextColor3 = OFF_WHITE
	l.TextTransparency = 1
	l.Text = "Running the card"
	l.Parent = g
	line = l
	local t = Instance.new("Frame")
	t.AnchorPoint = Vector2.new(0.5, 1)
	t.Position = UDim2.new(0.5, 0, 1, -122)
	t.Size = UDim2.fromOffset(180, 2)
	t.BackgroundColor3 = OFF_WHITE
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.Parent = g
	track = t
	local b = Instance.new("Frame")
	b.Size = UDim2.fromScale(0, 1)
	b.BackgroundColor3 = OFF_WHITE
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Parent = t
	bar = b
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	return g
end

local function barStep()
	local untilAt = player:GetAttribute("CareerSkimUntil")
	local now = workspace:GetServerTimeNow()
	local running = typeof(untilAt) == "number" and untilAt > now and player:GetAttribute("Status") == "Alive"
	if not running and not gui then
		return
	end
	ensureGui()
	local l, t, b = line :: TextLabel, track :: Frame, bar :: Frame
	if running then
		local length = player:GetAttribute("CareerSkimTime")
		length = if typeof(length) == "number" and length > 0 then length else H.RunTime
		l.TextTransparency = 0.15
		t.BackgroundTransparency = 0.75
		b.BackgroundTransparency = 0.15
		b.Size = UDim2.fromScale(1 - math.clamp((untilAt - now) / length, 0, 1), 1)
	elseif l.TextTransparency < 1 then
		l.TextTransparency = 1
		t.BackgroundTransparency = 1
		b.BackgroundTransparency = 1
	end
end

function HackerFx.init(_ctx)
	for _, p in CollectionService:GetTagged(TAG) do
		track_(p)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(track_)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(p)
		prompts[p :: ProximityPrompt] = nil
	end)
	local function mark()
		dirty = true
	end
	for _, attr in { "Bag", "Status", "CarryingHeavy", "CareerDowned", "Hidden", Shared.upgradeAttr("Hacker") } do
		player:GetAttributeChangedSignal(attr):Connect(mark)
	end
	local gs = Net.gameState()
	gs:GetAttributeChangedSignal("CareerPhase"):Connect(mark)
	gs:GetAttributeChangedSignal("Mode"):Connect(mark)
	local last = 0
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		if next(prompts) ~= nil and (dirty or t - last >= EVERY) then
			dirty = false
			last = t
			local ok, err = pcall(refresh)
			if not ok then
				warn("[Career Hacker]", err)
			end
		end
		local ok, err = pcall(barStep)
		if not ok then
			warn("[Career Hacker] bar:", err)
		end
	end)
end

return HackerFx
