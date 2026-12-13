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
local Rain = require(Client.Rain)
local Motion = require(Client.Motion)
local Clutter = require(Client.Clutter)
local Music = require(Client.Music)
local HUD = require(Client.UI.HUD)
local Lobby = require(Client.UI.Lobby)
local Scares = require(Client.UI.Scares)
local Confirm = require(Client.UI.Confirm) -- the buy confirm (no shop window)
local Hotbar = require(Client.UI.Hotbar)
local Markers = require(Client.UI.Markers)
local Tents = require(Client.UI.Tents)
local NightEnd = require(Client.UI.NightEnd)
local Combo = require(Client.UI.Combo)
local LobbyOmens = require(Client.LobbyOmens)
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
Rain.init()
Motion.init()
Clutter.init()
require(Client.CarGrass).init() -- no grass blades poking up through a car's floor
require(Client.Bump).init() -- you can't walk into an enemy's body (or be walked into one)
require(Client.Needs).init() -- E on something you haven't got the part for says so at once
Music.init({ chasingMe = MonsterFX.chasingMe })
HUD.init(function()
	return Controls.stamina
end, MonsterFX.proximity, Controls.isCrouching, Controls.isSprinting)
Lobby.init()
Tents.init() -- the lobby tent's panel (host settings, START)
NightEnd.init() -- "next night / back to camp" under the results card
Combo.init() -- combination padlocks' dial (server/Combo)
LobbyOmens.init() -- rare unease at the campfire between nights
require(Client.NightReady).init() -- tells the server when a (late-built) night's map has arrived
Scares.init({ HUD = HUD, Controls = Controls, Audio = Audio, MonsterFX = MonsterFX, Avatar = Avatar })
require(Client.Crawl).init({ Audio = Audio, Avatar = Avatar, Controls = Controls, Scares = Scares }) -- vents (server/Survivors.crawl)
require(Client.Monologue).init({ HUD = HUD, Controls = Controls, MonsterFX = MonsterFX, Scares = Scares }) -- your thoughts
local Struggle = require(Client.UI.Struggle) -- caught: mash / timed buttons to tear free
Struggle.init({ HUD = HUD, Scares = Scares })
Confirm.init({
	Audio = Audio,
	blocked = function(): boolean -- (another panel's up, or the camera's taken)
		return Tents.isOpen() or NightEnd.isOpen() or Combo.isOpen() or Struggle.isOpen() or Scares.isCameraLocked()
	end,
})
Avatar.init(Controls.isCrouching, Scares.isCameraLocked)
Gun.init({ Audio = Audio, Avatar = Avatar, HUD = HUD, Scares = Scares, Confirm = Confirm }) -- the guns' shots (server/Gun)
Hotbar.init({ Controls = Controls, Avatar = Avatar, Audio = Audio, HUD = HUD, Confirm = Confirm, Gun = Gun })
Markers.init()
require(Client.Reach).init() -- in a car, only what's in it is in reach (Shared.Seated)
require(Client.Glow).init() -- a faint white glow on what you can use, as you come near it
require(Client.CarHealth).init() -- a health bar over a car that's being hurt (its CarHP)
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
	return Confirm.isOpen()
		or Tents.isOpen()
		or NightEnd.isOpen()
		or Combo.isOpen()
		or Struggle.isOpen()
		or Cutscene.canSkip() -- (the opening's Skip: the arrow to click it with)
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
		HUD.coinsGained(...) -- silent on purpose: no arcade "coin" chime in a horror game
	end
	MonsterFX.onEvent(kind, ...)
	Struggle.onEvent(kind, ...)
	Scares.onEvent(kind, ...)
end)

print("[Client] ready")
