-- ModuleScript → Client.Nights.Career.Mask
-- The monster mask, client side (shared Nights/Career's MONSTER_MASK; server Career/Mask wears it
-- on your face and switches it; docs/CAREER.md).
--   • The switch: its hotbar square (a switch square: UI/Hotbar.addSwitch, as a pack's) asks the
--     server ("Drive" { career = "Mask", act = "toggle" }). Nothing changes hands: what you hold
--     stays held. A press the server won't take blinks the square red (no words).
--   • Your own view: the mask on your own head (the model CareerMaskWorn in your character) is
--     hidden whenever your head is, so in first person you look out through it and see none of
--     it. Client Avatar shows every part of your body but your head and your hats there; this
--     sets the mask's parts to what the head has, each frame, after it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Mask = {}

local M: any = Shared.Mask -- (nil: MONSTER_MASK is off)
local player = Players.LocalPlayer
local gs = Net.gameState()
local ctx: any = nil
local inited = false
local pressed = false -- (the square's been pressed: a refusal after that is this client's to blink)

-- Your own mask's parts, as last counted: counted again when it's another model, or more of this
-- one has arrived.
local seen: Model? = nil
local seenConn: RBXScriptConnection? = nil
local stale = true
local parts: { BasePart } = {}

-- Is the switch yours to press right now (in a Career round, up and about)? As a pack's.
local function canPress(): boolean
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return false
	end
	local C = ctx and ctx.Controls
	if C and ((C.inScene and C.inScene()) or (C.isMenuOpen and C.isMenuOpen())) then
		return false
	end
	return not player:GetAttribute("AtComputer")
end

local function press()
	pressed = true
	local A = ctx and ctx.Audio
	if A and typeof(A.play) == "function" then
		pcall(A.play, "Click", { Volume = 0.3, PlaybackSpeed = 0.7 })
	end
	Net.Request:FireServer("Drive", { career = "Mask", act = "toggle" })
end

-- Out of your own eyes: the mask shows as much as your head does.
local function ownView()
	local c = player.Character
	local model = c and c:FindFirstChild(M.Worn)
	local head = c and c:FindFirstChild("Head")
	if not model or not model:IsA("Model") or not head or not head:IsA("BasePart") then
		return
	end
	if seen ~= model then
		seen = model
		stale = true
		if seenConn then
			seenConn:Disconnect()
		end
		seenConn = model.ChildAdded:Connect(function()
			stale = true
		end)
	end
	if stale then
		stale = false
		table.clear(parts)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
	end
	local hide = head.LocalTransparencyModifier
	for _, p in parts do
		if p.LocalTransparencyModifier ~= hide then
			p.LocalTransparencyModifier = hide
		end
	end
end

function Mask.init(c: any)
	if inited then
		return
	end
	inited = true
	ctx = c or {}
	if not M then
		return -- (MONSTER_MASK is off: nothing here)
	end
	local hotbar = ctx.Hotbar
	if hotbar and typeof(hotbar.addSwitch) == "function" then
		hotbar.addSwitch(M.item, function()
			if canPress() then
				press()
			end
		end, function(): boolean
			return Shared.maskOn(player)
		end)
	end
	player:GetAttributeChangedSignal(M.Denied):Connect(function()
		if pressed and hotbar and typeof(hotbar.blink) == "function" then
			hotbar.blink(M.item)
		end
	end)
	-- (After client Avatar's own step, Camera + 10: it has just set your head and shown the rest.)
	RunService:BindToRenderStep("CareerMaskView", Enum.RenderPriority.Camera.Value + 12, function()
		local ok, err = pcall(ownView)
		if not ok then
			warn("[Career/Mask] view:", err)
		end
	end)
end

return Mask
