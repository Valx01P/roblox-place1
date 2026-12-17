-- LocalScript → StarterPlayerScripts.Client.Main
-- Boots every client system and routes server events to them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Net = require(ReplicatedStorage.Shared.Net)

local Client = script.Parent
local Audio = require(Client.Audio)
local Controls = require(Client.Controls)
local Avatar = require(Client.Avatar)
local Cutscene = require(Client.Cutscene)
local MonsterFX = require(Client.MonsterFX)
local Spectate = require(Client.Spectate)
local World = require(Client.World)
local Motion = require(Client.Motion)
local HUD = require(Client.UI.HUD)
local Lobby = require(Client.UI.Lobby)
local Scares = require(Client.UI.Scares)
local Confirm = require(Client.UI.Confirm) -- the buy confirm (no shop window)
local Hotbar = require(Client.UI.Hotbar)
local Markers = require(Client.UI.Markers)
local Tents = require(Client.UI.Tents)
local NightEnd = require(Client.UI.NightEnd)
local Gun = require(Client.Gun)

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	-- Items live on our own hotbar (UI/Hotbar), not the Roblox backpack.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	-- No Roblox leaderboard (coins live on the HUD) and no chat window / "to chat click here" bar.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
end)

pcall(function()
	local TextChatService = game:GetService("TextChatService")
	local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	local bar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	if window then
		window.Enabled = false
	end
	if bar then
		bar.Enabled = false
	end
end)

-- 2026-12-14, the owner: "there's like this to chat display that looks bad on screen". The place
-- was still on Roblox's old chat (TextChatService.ChatVersion = LegacyChatService, what a place
-- built from files starts as), and the old chat is a ScreenGui of its own in PlayerGui, "Chat",
-- with the line 'To chat click here or press "/" key': the two switches above ask it to hide
-- and it comes back by itself (a system message, the "/" key). The project file now sets the
-- place to the current chat with its window and bar off (default.project.json), so that
-- ScreenGui is never made; and for a place file saved before that, it is switched off here and
-- kept off. HIDE_OLD_CHAT = false: left alone, as it was.
local HIDE_OLD_CHAT = true
if HIDE_OLD_CHAT then
	task.spawn(function()
		local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
		local function hide(gui: Instance)
			-- (the old chat's own: nothing of the game's is called Chat)
			if gui.Name == "Chat" and gui:IsA("ScreenGui") and gui:FindFirstChild("Frame") then
				gui.Enabled = false
				gui:GetPropertyChangedSignal("Enabled"):Connect(function()
					if gui.Enabled then
						gui.Enabled = false
					end
				end)
			end
		end
		for _, gui in playerGui:GetChildren() do
			hide(gui)
		end
		playerGui.ChildAdded:Connect(function(gui)
			task.defer(hide, gui) -- (its Frame comes with it; a tick later to be sure)
		end)
	end)
end

Audio.init()
Controls.init()
-- Client-side rendering polish (post-processing, weather, light shaping), if present.
local atmosphereModule = Client:FindFirstChild("Atmosphere")
if atmosphereModule then
	local ok, err = pcall(function()
		(require(atmosphereModule) :: any).init()
	end)
	if not ok then
		warn("[Client] Atmosphere failed:", err)
	end
end
require(Client.Brightness).init() -- the player's brightness setting (K), on top of Atmosphere's grade
MonsterFX.init()
require(Client.EnemyFX).init() -- the bats' wings and the rats' tails (server/EnemyRig)
World.init()
require(Client.Footsteps).init() -- quiet when crouched, loud when sprinting
Motion.init()
require(Client.CarGrass).init() -- no grass blades poking up through a car's floor
require(Client.Bump).init() -- you can't walk into an enemy's body (or be walked into one)
require(Client.Needs).init() -- E on something you haven't got the part for says so at once
HUD.init(function()
	return Controls.stamina
end, MonsterFX.proximity, Controls.isCrouching, Controls.isSprinting)
Lobby.init()
require(Client.UI.KeyList).init() -- the controls, top left under the minimap, in the lobby and in a round (Config.ControlsList)
Tents.init() -- the lobby truck's panel (host settings, START); "tents" in the code
NightEnd.init() -- "next night / back to camp" under the results card
require(Client.NightReady).init() -- tells the server when a (late-built) night's map has arrived
Scares.init({ HUD = HUD, Controls = Controls, Audio = Audio, MonsterFX = MonsterFX, Avatar = Avatar })
require(Client.Monologue).init({ HUD = HUD, Controls = Controls, MonsterFX = MonsterFX, Scares = Scares }) -- your thoughts
local Struggle = require(Client.UI.Struggle) -- caught: mash / timed buttons to tear free
Struggle.init({ HUD = HUD, Scares = Scares })
Confirm.init({
	Audio = Audio,
	blocked = function(): boolean -- (another panel's up, or the camera's taken)
		return Tents.isOpen() or NightEnd.isOpen() or Struggle.isOpen() or Scares.isCameraLocked()
	end,
})
Avatar.init(Controls.isCrouching, Scares.isCameraLocked)
Gun.init({ Audio = Audio, Avatar = Avatar, HUD = HUD, Scares = Scares, Confirm = Confirm }) -- the guns' shots (server/Gun)
Hotbar.init({ Controls = Controls, Avatar = Avatar, Audio = Audio, HUD = HUD, Confirm = Confirm, Gun = Gun })
Markers.init()
require(Client.Reach).init() -- in a car, only what's in it is in reach (Shared.Seated)
require(Client.Glow).init() -- a faint white glow on what you can use, as you come near it
require(Client.CarHealth).init() -- a health bar over a car that's being hurt (its CarHP)
require(Client.HealthBars).init() -- ...and over an officer, a guard, a creature, the helicopter (HP_BARS)
require(Client.WakeTimers).init() -- a countdown over whoever's knocked out cold (KO_TIMERS)
Spectate.init(Scares.isCameraLocked)
require(Client.FreeLook).init({ Controls = Controls, Scares = Scares }) -- hold Left Alt: go one way, look / aim another
pcall(function() -- free-roam cars (Server.Vehicles.FreeCar)
	(require(Client.Vehicles.FreeCar) :: any).init({ Audio = Audio, Controls = Controls, HUD = HUD, Scares = Scares })
end)

-- Per-night client code (Client.Nights.<NightId>: map FX, monster animation, sound beds).
-- Each exports init(ctx); a broken night never takes the rest of the client down.
local nightsFolder = Client:FindFirstChild("Nights")
if nightsFolder then
	local ctx = {
		Audio = Audio,
		Areas = require(Client.Areas),
		Avatar = Avatar,
		Controls = Controls,
		HUD = HUD,
		Hotbar = Hotbar,
		MonsterFX = MonsterFX,
		Scares = Scares,
	}
	for _, mod in nightsFolder:GetChildren() do
		if mod:IsA("ModuleScript") then
			task.spawn(function()
				local ok, err = pcall(function()
					(require(mod) :: any).init(ctx)
				end)
				if not ok then
					warn("[Client] night module failed:", mod.Name, err)
				end
			end)
		end
	end
end

Controls.notify = HUD.notify
Controls.equipped = Hotbar.equipped
Controls.isMenuOpen = function(): boolean
	return Confirm.isOpen() or Tents.isOpen() or NightEnd.isOpen() or Struggle.isOpen() or Cutscene.canSkip() -- (the opening's Skip: the arrow to click it with)
end
Cutscene.returned:Connect(function()
	Avatar.lookAtGround()
end)
Controls.onNeedLight = function()
	Hotbar.equip("Flashlight")
end
MonsterFX.onSubtitle = HUD.subtitle

Net.Event.OnClientEvent:Connect(function(kind: string, ...)
	if kind == "Notify" then
		HUD.notify(...)
	elseif kind == "Feed" then
		HUD.feed(...)
	elseif kind == "Thought" then
		HUD.thought(...) -- (your own: what you made of a body you looked over, say)
	elseif kind == "Stamina" then
		Controls.stamina = 1 -- (a candy bar: your wind back, all at once)
	elseif kind == "Coins" then
		HUD.coinsGained(...) -- silent on purpose: no arcade "coin" chime
	end
	MonsterFX.onEvent(kind, ...)
	Struggle.onEvent(kind, ...)
	Scares.onEvent(kind, ...)
end)

-- Config.SaveNotice: a session that isn't being saved says so, once (server Data.load writes the
-- attribute SaveState: "saved", or "not saved: <why>"). A saved session says nothing.
if require(ReplicatedStorage.Shared.Config).SaveNotice then
	local player = game:GetService("Players").LocalPlayer
	local said = false
	local function saveNotice()
		local state = player:GetAttribute("SaveState")
		if said or typeof(state) ~= "string" or string.sub(state, 1, 9) ~= "not saved" then
			return
		end
		said = true
		task.delay(4, function()
			HUD.notify("Progress is " .. state .. ".", Color3.fromRGB(255, 190, 90), 12)
		end)
	end
	player:GetAttributeChangedSignal("SaveState"):Connect(saveNotice)
	saveNotice()
end

print("[Client] ready")
