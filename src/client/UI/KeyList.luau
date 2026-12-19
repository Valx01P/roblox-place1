-- ModuleScript → Client.UI.KeyList
-- The game's controls, on screen the whole time you play (2026-12-16, the owner: "also ensure all
-- the game controls are shown below the map on the top left, so players know them, so players
-- wont miss the tab to dodge roll, and stuff like that, it shouldn't just be before they start a
-- game with friends in the lobby or whatever, so it shouldnt show where it says night shift
-- either, since it'll just be on the top left of the screen below the mini map").
-- Config.ControlsList; off, init does nothing (UI/Lobby and UI/Scares say the controls as before).
--
--   • One list, KeyList.KEYS below: what the code binds today, a row a key. EVERY NEW KEY GOES IN
--     THAT TABLE (and a key that moves is changed there): it is the only place the controls are
--     written for players.
--   • Where: the screen's top left, straight under the minimap (client Career/Map), under the
--     lobby's status line in the lobby (which has no minimap). With nothing in the corner it sits
--     where the minimap would. If it would reach down into what stands bottom left (the pouch's
--     counts, the hearts), it stands beside the corner's panels instead, level with their top.
--     Placed four times a second from those panels' own places: it is never over them.
--   • In a town brawl (KEYS_OVER_BOARD; 2026-12-17, the owner: "also put the control guide above
--     the town brawl modal"): the list first, and the brawl's board (client Career/Brawl's panel)
--     under it. The board is moved from here, each time the list is placed and whenever the
--     list's own size changes, and put back in its corner whenever the list isn't shown (a
--     cutscene, a phone). If the two don't fit over the foot one under the other, the board
--     keeps its corner and the list stands beside it, as it always did on a short screen.
--   • What: small quiet text in two columns: the key in a warm colour, what it does in grey.
--     Getting about on the left, your hands on the right. Behind it a faint dark shade you see
--     the world through (SHADE): without one the small letters were lost over lit ground (a
--     street lamp on gravel, seen live), with it they read there and at night alike.
--   • The rows follow what you're doing, so the list stays short: on foot, in a car, on the
--     scooter, in the helicopter; a job's own keys only on a job; the pack's with one on your
--     back. On a pad the same rows say the pad's buttons (a row with none is left out). On a
--     phone (touch only) there is no list: its buttons are on the screen already, each with its
--     name.
--   • Shown in the lobby and in a round while you're up; not on a card or in a cutscene, at the
--     store's computer, or while you're dead and watching (client/Spectate says its own keys).
-- The text is set only when what it should say changes (what you're doing, pad or keys, the
-- screen's height): nothing is drawn a frame.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)
local Cutscene = require(script.Parent.Parent.Cutscene)
local Theme = require(script.Parent.Theme)

local KeyList = {}

-- A key's name as the list says it.
local NAMES: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Backquote] = "~ / `", -- (the key left of 1: a ` alone is too small to see)
	[Enum.KeyCode.LeftAlt] = "Alt",
	[Enum.KeyCode.LeftShift] = "Shift",
	[Enum.KeyCode.LeftControl] = "Ctrl",
}
local function cap(key: Enum.KeyCode): string
	return NAMES[key] or key.Name
end

-- (Keys that a switch moves: Config.Dodge's roll and the key that frees the pointer, client
-- Controls and Dodge; the big map's M and the police music's key beside it, client Career/Map
-- and Career/Heat.)
local ROLL = if Config.DodgeOnJump then "Space ×2" else cap(Config.Dodge.Key)
local POINTER = if Config.DodgeRoll and not Config.DodgeOnJump then cap(Config.Dodge.CursorKey) else "Tab"
local MUSIC = if Config.BigMap then "N" else "M"

-- THE LIST. Every control the game has, a row each:
--   { column, when, the keyboard's key, a pad's button ("": none), what it does }
-- column: 1 getting about, 2 your hands. when:
--   "any"      always
--   "foot"     on foot (the lobby and a round)
--   "round"    in a round, however you're moving (not the lobby)
--   "work"     on foot in a round (base camp and a job)
--   "job"      on foot on a job (a town brawl is one)
--   "brawl"    on foot in a town brawl only (the player attribute Brawl)
--   "pack"     on foot with a flying pack on your back
--   "fly"      on a town brawl's broom or carpet (the player attribute BrawlRide)
--   "car" / "scooter" / "heli"   in a car's seat (a moped's too), riding the scooter, in the helicopter
--   "never"    its switch is off
-- A NEW KEY, OR ONE THAT MOVES: ADD OR CHANGE ITS ROW HERE. Nothing else on screen lists them.
KeyList.KEYS = {
	-- On foot: getting about (client Controls, Dodge, FreeLook, UI/Hotbar's T, Avatar's V).
	{ 1, "foot", "WASD", "L stick", "move" },
	{ 1, "foot", "Shift", "LS click", "run" },
	{ 1, "foot", "C", "B", "crouch" },
	{ 1, "foot", "Space", "A", "jump" },
	{
		1,
		if Config.DodgeRoll then "foot" else "never",
		ROLL,
		"A in the air",
		if Config.DodgeSpam then "roll · spam it" else "roll",
	},
	{ 1, "foot", "Hold Alt", "Hold RS", "free look" },
	-- (client/CineView's own row: "1st / 3rd person", and in a town brawl "1st / 3rd / cinematic".)
	require(script.Parent.Parent.CineView).KeyRow,
	{ 1, "pack", "J", "D-pad left", "pack on / off" }, -- (client Career/Packs; flying: Space up, C down, Shift rockets)
	-- In a car, a moped (client Vehicles/FreeCar).
	{ 1, "car", "W / S", "RT / LT", "gas · brake" },
	{ 1, "car", "A / D", "L stick", "steer" },
	{ 1, "car", "Shift", "A", "handbrake" },
	{ 1, "car", "L", "D-pad down", "lights" },
	{ 1, "car", "H", "Y", "horn" },
	{ 1, "car", "E / Space", "X", "get out" },
	-- On the scooter (client Career/Scooter).
	{ 1, "scooter", "W / S", "L stick", "go · brake" },
	{ 1, "scooter", "A / D", "L stick", "steer" },
	{ 1, "scooter", "Space", "A", "jump · again: trick" },
	{ 1, "scooter", "Shift", "LS click", "drift · boost" },
	{ 1, "scooter", "F", "D-pad right", "headlight" },
	{ 1, "scooter", "Click", "RT", "fold it away" },
	-- (Shared.Nights.Career's SCOOTER_GUNS: a gun picked while riding is fired from it; its key
	-- again, or the scooter's, puts the hands back on the bars.)
	{
		1,
		if CareerShared.ScooterGuns then "scooter" else "never",
		"1–0",
		"LB / RB",
		"a gun: shoot · again: bars",
	},
	-- In the helicopter (client Career/Chopper).
	{ 1, "heli", "W / S", "L stick", "nose · tail first" },
	{ 1, "heli", "A / D", "L stick", "turn" },
	{ 1, "heli", "Space", "RT", "up" },
	{ 1, "heli", "C", "LT", "down" },
	{ 1, "heli", "Click", "RT", "fire (an armed one)" },
	{ 1, "heli", "E", "X", "get out" },
	-- (client Career/BrawlGarage: the brawl's own helicopter carries rockets, the pilot's key.)
	{ 1, "heli", "R", "LT", "rocket (a brawl's)" },
	-- On a brawl's broom or carpet (client Career/BrawlRides, by Career/Flight's keys; its hotbar
	-- square gets you on and off too).
	{ 1, "fly", "Space / C", "", "up · down" },
	{ 1, "fly", "Shift", "LS click", "faster" },
	{ 1, "fly", "E", "X", "get off" },
	-- Always (client Career/Map and Heat, Brightness, Controls).
	{ 1, if Config.BigMap then "round" else "never", "M", "View", "map" },
	{ 1, "round", MUSIC, "", "chase music" },
	-- (client Career/Session's END_MENU: the pop-up that ends the night from anywhere on a job.)
	{ 1, "job", "P", "Select", "menu · end the night" },
	{ 1, "any", "K", "", "brightness" },
	{ 1, "any", POINTER, "", "free the mouse" },
	-- Your hands (UI/Hotbar, client Controls and Gun, the prompts; client Career/Carry, Throw,
	-- BagBar and Inventory on a job).
	{ 2, "foot", "Click", "RT", "use what's in hand" },
	{ 2, "foot", "F", "", "flashlight" },
	{ 2, "foot", "Hold B", "Hold X", "wind the light" },
	-- (UI/Hotbar's pages: Q on, and with Config.HotbarPageBack Z back.)
	{
		2,
		"foot",
		if Config.HotbarPageBack then "1–0 · Z / Q" else "1–0 · Q",
		"LB / RB",
		if Config.HotbarPageBack then "items · page back / next" else "items · more",
	},
	{ 2, "foot", "E", "X", "take · use" },
	{ 2, "foot", "G", "Y", "a second prompt" },
	{ 2, "foot", "R", "", "reload" },
	{ 2, "work", "Click", "RT", "pick up · put down" },
	{ 2, "work", "R-click / R", "LT", "throw" },
	-- (Shared.BrawlTurrets' TURRET_RECALL, client Career/Turrets: in a town brawl, with one of the
	-- turret squares in hand, every turret of that kind that's yours is taken back.)
	{
		2,
		if require(ReplicatedStorage.Shared.BrawlTurrets).Recall then "brawl" else "never",
		"R",
		"LT",
		"a turret: take its kind back",
	},
	-- (The brawl's popper and cube gun, Shared.CareerBrawlWeird: their second button, with either
	-- in hand. The row is that module's own table: client Career/BrawlWeird sets its `when` to
	-- "job" while a brawl is on and to "never" when it isn't, so it stands in a brawl and on no
	-- other job.)
	require(ReplicatedStorage.Shared.CareerBrawlWeird).KeyRow,
	-- (server Career/Wounds' DOWN_SELF_MEDKIT, client Career/Wounds: bleeding out with one on you.)
	{ 2, "job", "H", "", "down: use your medkit" },
	{ 2, "job", "B", "D-pad right", "bag" },
	-- (Career/BagBar's KEYS_SELECT: with the bag up a number key marks a square, X takes it out.)
	{ 2, "job", "1–0 then X", "", "bag: mark · take out" },
	{ 2, "job", "I", "D-pad down", "bag list" },
}

local AT = Vector2.new(24, 64) -- (the minimap's own corner, under Roblox's buttons)
local GAP = 8 -- px under the corner's panels
local BESIDE = 12 -- px beside them, when under won't fit
local FOOT = 100 -- px kept free at the screen's foot (the hearts, the charge meter)
local BETWEEN, COLUMNS = 6, 10 -- px between a key and what it does; more than that between the two columns
local KEY_COLOR = Color3.fromRGB(232, 202, 136)
local DOES_COLOR = Color3.fromRGB(206, 199, 188)
local SHADE = 0.5 -- the shade behind the list: how see-through (1: none at all, the letters alone)
-- The corner's panels the list keeps under (or beside): the minimap, the big map's chip on a
-- touch screen, a brawl's board, the lobby's status line.
local BOARD = { "CareerBrawl", "Board" }
local STACK = { { "CareerMap", "Mini" }, { "CareerMap", "MapChip" }, BOARD, { "Lobby", "Lines" } }
-- THE SWITCH (2026-12-17, the owner: "also put the control guide above the town brawl modal").
-- In a town brawl the list stands first in the corner and the brawl's board under it. `false`:
-- the board in the corner and the list under it, as it was.
local KEYS_OVER_BOARD = true

local player = Players.LocalPlayer
local gs = Net.gameState()

-- How you're getting about right now: "foot" | "car" | "scooter" | "heli".
local function riding(): string
	if player:GetAttribute("CareerScooter") then
		return "scooter"
	end
	local body = player.Character
	-- (The helicopter first: it carries the "Vehicle" mark too, Shared.Seated's, and with the
	-- car asked first its seat showed the car's keys.)
	local h = body and body:FindFirstChildOfClass("Humanoid")
	local seat = h and h.SeatPart
	local model = seat and seat:FindFirstAncestorWhichIsA("Model")
	while model do
		if CollectionService:HasTag(model, "CareerChopper") then
			return "heli"
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	if Seated.vehicle(body) then
		return "car"
	end
	return "foot"
end

function KeyList.init()
	if not Config.ControlsList then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Theme.screen("KeyList", 2)
	local holder = Theme.new("Frame", {
		Name = "Keys",
		Position = UDim2.fromOffset(AT.X, AT.Y),
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Color3.fromRGB(10, 9, 10),
		BackgroundTransparency = SHADE,
		BorderSizePixel = 0,
		Visible = false,
		Parent = gui,
	})
	Theme.corner(holder, 8)
	Theme.new("UIPadding", {
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 5),
		Parent = holder,
	})
	-- (Side by side, each as wide as its longest line: keys, what they do, a gap, keys, what
	-- they do.)
	Theme.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, BETWEEN),
		Parent = holder,
	})
	Theme.new("Frame", {
		Name = "Between",
		Size = UDim2.fromOffset(COLUMNS, 1),
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Parent = holder,
	})
	local function column(name: string, order: number, bold: boolean, color: Color3): TextLabel
		return Theme.new("TextLabel", {
			Name = name,
			Size = UDim2.fromOffset(0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			LayoutOrder = order,
			BackgroundTransparency = 1,
			Font = if bold then Enum.Font.GothamMedium else Enum.Font.Gotham,
			TextSize = 11,
			TextColor3 = color,
			TextStrokeColor3 = Color3.new(0, 0, 0),
			TextStrokeTransparency = 0.75,
			TextXAlignment = if bold then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = false,
			LineHeight = 1.18,
			Text = "",
			Parent = holder,
		})
	end
	local keys = { column("Keys1", 1, true, KEY_COLOR), column("Keys2", 4, true, KEY_COLOR) }
	local does = { column("Does1", 2, false, DOES_COLOR), column("Does2", 5, false, DOES_COLOR) }

	-- The rows for what you're doing, as text: said again only when `said` changes.
	local said = ""
	local function say(
		pad: boolean,
		lobby: boolean,
		job: boolean,
		ride: string,
		pack: boolean,
		fly: boolean,
		brawl: boolean,
		size: number
	)
		local now = string.format(
			"%s|%s|%s|%s|%s|%s|%s|%d",
			tostring(pad),
			tostring(lobby),
			tostring(job),
			ride,
			tostring(pack),
			tostring(fly),
			tostring(brawl),
			size
		)
		if now == said then
			return
		end
		said = now
		local left: { { string } } = { {}, {} }
		local right: { { string } } = { {}, {} }
		for _, row in KeyList.KEYS do
			local col, when = row[1], row[2]
			local key = if pad then row[4] else row[3]
			local on = when == "any"
				or (when == "foot" and ride == "foot")
				or (when == "round" and not lobby)
				or (when == "work" and ride == "foot" and not lobby)
				or (when == "job" and ride == "foot" and job)
				or (when == "brawl" and ride == "foot" and brawl)
				or (when == "pack" and ride == "foot" and pack)
				or (when == "fly" and fly)
				or when == ride
			if on and key ~= "" and left[col] then
				table.insert(left[col], key)
				table.insert(right[col], row[5])
			end
		end
		for col = 1, 2 do
			keys[col].TextSize, does[col].TextSize = size, size
			keys[col].Text = table.concat(left[col], "\n")
			does[col].Text = table.concat(right[col], "\n")
		end
	end

	-- One of the corner's panels, if it's showing.
	local function showing(path: { string }): GuiObject?
		local screen = playerGui:FindFirstChild(path[1])
		local panel = screen and screen:FindFirstChild(path[2])
		if
			screen
			and screen:IsA("ScreenGui")
			and screen.Enabled
			and panel
			and panel:IsA("GuiObject")
			and panel.Visible
			and panel.AbsoluteSize.Y > 0
		then
			return panel
		end
		return nil
	end

	-- A brawl's board (KEYS_OVER_BOARD): where it stands by itself, as client Career/Brawl built
	-- it, read the first time it's seen (nothing else moves it); and back there.
	local boardHome: UDim2? = nil
	local boardMoved: GuiObject? = nil
	local function boardBack()
		local board = boardMoved
		boardMoved = nil
		if board and board.Parent and boardHome then
			board.Position = boardHome
		end
	end

	-- Under the corner's panels; beside them if that would reach the foot of the screen.
	local function place(view: Vector2)
		local inset = GuiService:GetGuiInset()
		local board = if KEYS_OVER_BOARD then showing(BOARD) else nil
		if board and not boardHome then
			boardHome = board.Position
		end
		local bottom, right = AT.Y - GAP, AT.X - BESIDE
		for _, path in STACK do
			local panel = showing(path)
			if
				panel
				and panel ~= board
				-- (Not one that stands across the screen: the minimap in the bottom right corner,
				-- Config.MiniMapCorner. The list keeps under what's in its own corner.)
				and panel.AbsolutePosition.X + inset.X < view.X / 2
			then
				bottom = math.max(bottom, panel.AbsolutePosition.Y + panel.AbsoluteSize.Y + inset.Y)
				right = math.max(right, panel.AbsolutePosition.X + panel.AbsoluteSize.X + inset.X)
			end
		end
		-- (The foot: the pouch's counts stand over the hearts and grow upward, client Career/Bag.)
		local foot = view.Y - FOOT
		local bag = playerGui:FindFirstChild("CareerBag")
		local counts = bag and bag:FindFirstChild("Counts")
		if bag and bag:IsA("ScreenGui") and bag.Enabled and counts and counts:IsA("GuiObject") and counts.Visible then
			foot = math.min(foot, counts.AbsolutePosition.Y + inset.Y - GAP)
		end
		local home = boardHome
		if board and home then
			-- The list, then the board under it; or, the two too tall for that, the board in its
			-- corner and the list beside it.
			local under = bottom + GAP + holder.AbsoluteSize.Y + GAP
			if under + board.AbsoluteSize.Y <= foot then
				holder.Position = UDim2.fromOffset(AT.X, bottom + GAP)
				boardMoved = board
				board.Position = UDim2.new(home.X.Scale, home.X.Offset, 0, under)
			else
				boardBack()
				right = math.max(right, home.X.Offset + board.AbsoluteSize.X)
				holder.Position = UDim2.fromOffset(right + BESIDE, AT.Y)
			end
			return
		end
		boardBack() -- (no board, or the switch is off)
		if bottom + GAP + holder.AbsoluteSize.Y <= foot then
			holder.Position = UDim2.fromOffset(AT.X, bottom + GAP)
		else
			holder.Position = UDim2.fromOffset(right + BESIDE, AT.Y)
		end
	end
	-- (The list just grew or shrank, on a broom, off it: the board follows in the same frame.)
	holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local cam = workspace.CurrentCamera
		if cam and holder.Visible and boardMoved then
			place(cam.ViewportSize)
		end
	end)

	local t = 0
	RunService.Heartbeat:Connect(function(dt: number)
		t += dt
		if t < 0.25 then
			return
		end
		t = 0
		local cam = workspace.CurrentCamera
		local status = player:GetAttribute("Status")
		local lobby = status == "Lobby"
		local pad = string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) ~= nil
		local on = cam ~= nil
			and (lobby or (status == "Alive" and gs:GetAttribute("Phase") == "Playing"))
			and (pad or not Theme.isTouch())
			and not Cutscene.active()
			and not player:GetAttribute("AtComputer")
		if not on or not cam then
			holder.Visible = false
			boardBack()
			return
		end
		local view = cam.ViewportSize
		local body = player.Character
		say(
			pad,
			lobby,
			gs:GetAttribute("CareerPhase") == "Heist",
			riding(),
			body ~= nil and body:FindFirstChild("CareerPackWorn") ~= nil,
			player:GetAttribute("BrawlRide") ~= nil,
			player:GetAttribute("Brawl") == true,
			if view.Y >= 900 then 12 else 11
		)
		place(view)
		holder.Visible = true
	end)
end

return KeyList
