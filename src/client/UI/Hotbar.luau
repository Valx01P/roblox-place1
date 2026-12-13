-- The hotbar along the bottom of the screen: squares with icons, keys 1-9 and 0 to switch.
--   1 Flashlight (equipped at spawn; click toggles it) · 2 Bat (click swings) · then the pistol
--   and the rifle while they're yours (the rounds they share on the label; client/Gun shoots)
--   then whatever you carry (bolt cutters, fuses, night items): a square each, as many as you
--   carry (no empty squares, no limit: past 0 they're picked with a click or the bumpers),
--   then, past a divider, what can be bought: a square for every troll (the ones you have with
--   their charges left), each gun and each perk not yet yours (Config.Perks: the gun light, the
--   super flashlight), the ones to buy dimmed with their price.
--   Picking one of those, or clicking a troll as it runs out, asks to buy it (UI/Confirm: no
--   shop window); once bought it goes in your hands, and an owned gun moves up to its own slot.
--   In a Career round there's nothing to buy here (its store is the base computer): only what
--   you have, the trolls with charges left among it, and no square or key ever asks.
-- The bar shrinks to fit narrow screens. Gamepad: L1/R1 cycle (landing on something to buy
-- asks), R2 uses. Touch: tap a square, then the Use button.
-- Switching away from the flashlight stows it (light off); coming back turns it back on if it
-- was on. The server owns `Equipped`; this predicts it so swaps feel instant.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Theme)

local Hotbar = {}
-- A night can take the click first (Career: client Carry's click-to-hold and throws, then the spell
-- book, then 100% Oxygen's fireballs): Hotbar.addIntercept(fn, order), lowest order asked first.
-- Called with `repeated` true for full auto's held-down repeats; returns true if it took the click.
-- (One list, not wrappers round wrappers: those swapped places every frame and lost Carry's.)
local intercepts: { { fn: (repeated: boolean) -> boolean, order: number } } = {}
function Hotbar.addIntercept(fn: (repeated: boolean) -> boolean, order: number?)
	table.insert(intercepts, { fn = fn, order = order or 0 })
	table.sort(intercepts, function(a, b)
		return a.order < b.order
	end)
end
local function intercepted(repeated: boolean): boolean
	for _, it in intercepts do
		local ok, took = pcall(it.fn, repeated)
		if not ok then
			warn("[Hotbar] intercept:", took)
		elseif took == true then
			return true
		end
	end
	return false
end
-- Career's heavy carry: both hands on it (player attribute CarryingHeavy, server Career/Handling),
-- the number keys, the bumpers, F (unless the headlamp's on your head: CareerHeadlamp) and any
-- use but the throw do nothing; this is told so it can say "Hands full" quietly (client Carry).
Hotbar.onHandsFull = nil :: (() -> ())?

local player = Players.LocalPlayer
local C = Theme.Colors
local deps: any
local predicted: string? = nil
local predictedAt = 0
local lightMemory = false
local lastUse = 0
local triggerHeld = false -- the mouse button / R2 down: an Auto gun keeps firing
local SLOT = 64
local GAP = 8
local KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Eight,
	Enum.KeyCode.Nine,
	Enum.KeyCode.Zero,
}
local TROLL_STROKE = Color3.fromRGB(110, 50, 110)
local TROLL_TEXT = Color3.fromRGB(255, 160, 210)
local GOLD = Color3.fromRGB(255, 196, 90)

local trollById: { [string]: any } = {}
for _, troll in Config.Shop do
	trollById[troll.Id] = troll
end

type Slot = {
	button: TextButton,
	icon: TextLabel,
	image: ImageLabel,
	key: TextLabel,
	name: TextLabel,
	badge: TextLabel,
	shade: Frame,
	stroke: UIStroke,
	scale: UIScale,
}
local slots: { Slot } = {}
local bar: Frame
local barScale: UIScale
local divider: Frame

-- (A night's own item, like Career's axe, only in a round of that night: Config.itemInReach.)
local function has(item: string): boolean
	local info = Config.Items[item]
	if not info then
		return false
	elseif (info.Only or info.Kit) and not Config.itemInReach(player, item, Net.gameState():GetAttribute("Mode")) then
		return false
	end
	return Config.has(player, item)
end

-- A troll that only works on one night with company (Config.Shop's Night / MinPlayers, e.g. the
-- Bigfoot): its square only shows when it could be used (Config.trollAvailable).
local function trollShown(troll: any): boolean
	if not troll.Night and not troll.MinPlayers then
		return true
	end
	local alive = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Status") == "Alive" then
			alive += 1
		end
	end
	local inRound = player:GetAttribute("Status") == "Alive"
	return Config.trollAvailable(troll, Net.gameState():GetAttribute("Mode"), inRound, alive)
end

-- What each square holds, in order: what you have, then past the divider every troll, owned or
-- not (bar one that can't be used here: trollShown), and each gun and perk you don't own yet.
-- (A Career round: past the divider only the trolls you have charges of; nothing to buy.)
-- Returns the list and how many squares the regular part takes.
local function layout(): ({ string }, number)
	local list: { string } = {}
	for _, item in Config.ItemOrder do
		local info = Config.Items[item]
		if info and not info.Troll and has(item) then
			table.insert(list, item)
		end
	end
	local extra = {}
	local career = CareerShared.inRound(player)
	for _, troll in Config.Shop do
		if trollShown(troll) and (not career or has(troll.Id)) then
			table.insert(extra, troll.Id)
		end
	end
	if career then
		local regular = #list
		for _, id in extra do
			table.insert(list, id)
		end
		return list, regular
	end
	for _, gun in Config.Gear do
		-- (one you own but didn't bring, or dropped, on a Career job: no square at all, not one to buy)
		if
			not Config.has(player, gun.Id) and Config.gearOnSale(player, gun.Id, Net.gameState():GetAttribute("Mode"))
		then
			table.insert(extra, gun.Id)
		end
	end
	for _, perk in Config.Perks do
		if not has(perk.Id) then
			table.insert(extra, perk.Id)
		end
	end
	local regular = #list
	for _, id in extra do
		table.insert(list, id)
	end
	return list, regular
end

-- The cheapest way into a troll you don't own yet, for its dimmed square.
local function fromPrice(troll): number
	local best = math.huge
	for _, pack in troll.Packs or {} do
		best = math.min(best, pack.Price)
	end
	return best
end

-- Seconds until a troll is ready again (the server stamps "TrollReady_<Id>" in server time).
local function cooling(item: string): number
	local readyAt = player:GetAttribute("TrollReady_" .. item)
	if typeof(readyAt) ~= "number" then
		return 0
	end
	return math.max(0, readyAt - workspace:GetServerTimeNow())
end

-- Both hands on something heavy: true (and the quiet hint) if that stops this.
local function handsFull(light: boolean?): boolean
	if player:GetAttribute("CarryingHeavy") ~= true then
		return false
	end
	if light and player:GetAttribute("CareerHeadlamp") == true then
		return false -- (the headlamp's on your head: F still works it)
	end
	if Hotbar.onHandsFull then
		Hotbar.onHandsFull()
	end
	return true
end

function Hotbar.equipped(): string
	local server = player:GetAttribute("Equipped") or "Flashlight"
	if predicted and predicted ~= server and os.clock() - predictedAt < 1 then
		return predicted
	end
	predicted = nil
	return server
end

local function canAct(): boolean
	local s = player:GetAttribute("Status")
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return (s == "Alive" or s == "Lobby")
		and h ~= nil
		and h.Health > 0
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("Ragdoll")
end

function Hotbar.equip(item: string)
	if not canAct() or not has(item) or Hotbar.equipped() == item or player:GetAttribute("CarryingHeavy") == true then
		return
	end
	if Config.lightSource(player, Hotbar.equipped()) then
		lightMemory = deps.Avatar.isLightOn()
	end
	-- (Into a gun with the gun light, the light stays on: server/Items does the same.)
	if deps.Avatar.isLightOn() and not Config.lightSource(player, item) then
		deps.Avatar.setPredictedLight(false)
	end
	predicted = item
	predictedAt = os.clock()
	deps.Avatar.setPredictedEquip(item)
	deps.Audio.play("Click", { Volume = 0.3, PlaybackSpeed = 0.62 })
	Net.Request:FireServer("Equip", item)
	if lightMemory and Config.lightSource(player, item) and (player:GetAttribute("Battery") or 0) > 0 then
		-- A light back in hand: switch it on again once the server has it equipped.
		task.delay(0.05, function()
			if Hotbar.equipped() == item and not deps.Avatar.isLightOn() then
				deps.Controls.toggleFlashlight()
			end
		end)
	end
end

-- F: the flashlight from anywhere. In hand already (or a gun with the gun light): toggle it.
-- Holding something else: switch to it and switch it on (Hotbar.equip relights it once it's
-- back in hand).
function Hotbar.lightKey()
	-- (Career's headlamp lights with no flashlight on you too: left at base, dropped or lost.)
	local lamp = player:GetAttribute("CareerHeadlamp") == true
	if not canAct() or not (has("Flashlight") or lamp) or deps.Controls.inScene() or handsFull(true) then
		return
	end
	if Config.lightSource(player, Hotbar.equipped()) then
		deps.Controls.toggleFlashlight()
		return
	end
	lightMemory = true
	Hotbar.equip("Flashlight")
	if (player:GetAttribute("Battery") or 0) <= 0 then
		deps.Controls.toggleFlashlight() -- tells you it's dead and how to wind it
	end
end

-- Something to buy (a troll with no charges, a gun not yet yours): ask (UI/Confirm), and once
-- the server's sold it, put it in your hands (unless you've switched to something else since).
-- `how`: "pick" (its square) or "use" (clicking with it as it ran out).
local function offer(item: string, how: string)
	if not trollById[item] and not Config.Guns[item] and not Config.PerkById[item] then
		return
	elseif CareerShared.inRound(player) then
		return -- (a Career round: only the base computer sells)
	end
	deps.Confirm.offer(item, how, function()
		if Config.PerkById[item] then
			return -- (nothing to put in your hands: it's on what you've got)
		end
		local before = Hotbar.equipped()
		local t = os.clock()
		while os.clock() - t < 3 do
			if has(item) then
				if Hotbar.equipped() == before then
					Hotbar.equip(item)
				end
				return
			end
			task.wait(0.1)
		end
	end)
end

-- The bumpers step through every square with something in it: what you have goes in your hands,
-- something to buy asks (and the next step carries on from it).
local function cycle(step: number)
	local list = layout()
	if #list == 0 or handsFull() then
		return
	end
	local current = table.find(list, deps.Confirm.showing() or Hotbar.equipped()) or 1
	local item = list[((current - 1 + step) % #list) + 1]
	if has(item) then
		deps.Confirm.close()
		Hotbar.equip(item)
	else
		offer(item, "pick")
	end
end

-- The square at `index` (keys 1-9, 0 / a tap): equip what's in it, or ask to buy it.
local function pick(index: number)
	local item = (layout())[index]
	if not item or handsFull() then
		return
	elseif has(item) then
		deps.Confirm.close()
		Hotbar.equip(item)
	else
		offer(item, "pick")
	end
end

function Hotbar.use(repeated: boolean?)
	if not canAct() or deps.Controls.inScene() then
		return
	end
	if intercepted(repeated == true) then
		return
	end
	if player:GetAttribute("CarryingHeavy") == true then
		return -- (the click's the throw: client Carry took it, or there's nothing to throw yet)
	end
	local item = Hotbar.equipped()
	if item == "Flashlight" then
		deps.Controls.toggleFlashlight()
		return
	end
	local info = Config.Items[item]
	if item == "Bat" or (info and info.Use) then
		-- (Not in the intro, a cutscene or on the results card: the server ignores those clicks, so
		-- don't swing at nothing.)
		if
			player:GetAttribute("Status") == "Alive"
			and (Net.gameState():GetAttribute("Phase") ~= "Playing" or player:GetAttribute("InCutscene"))
		then
			return
		end
		if info and info.Troll and not has(item) then
			offer(item, "use") -- (that was the last one: the server's putting the light back)
			return
		end
		-- The bat, a troll, or a night item with a server-side use (Items.registerUse).
		local cooldown = if item == "Bat" then Config.BatCooldown else (info.Cooldown or 0.5)
		local t = os.clock()
		if t - lastUse < cooldown or cooling(item) > 0 then
			return
		end
		lastUse = t
		if Config.Guns[item] and deps.Gun then
			deps.Gun.fire(item) -- (the shot's own feedback, then the "Use" with the camera's aim)
			return
		end
		if item == "Bat" or info.Swing then
			deps.Avatar.swing()
		end
		local cam = workspace.CurrentCamera
		Net.Request:FireServer("Use", cam and cam.CFrame.LookVector)
	elseif info then
		deps.HUD.notify(info.Icon .. " " .. info.Hint, Color3.fromRGB(255, 210, 140))
	end
end

-- UI --------------------------------------------------------------------------------------

local function makeSlot(index: number): Slot
	local b = Theme.new("TextButton", {
		Name = "Slot" .. index,
		Size = UDim2.fromOffset(SLOT, SLOT),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = index * 2,
		Parent = bar,
	})
	Theme.corner(b, 9)
	local stroke = Theme.stroke(b, C.Stroke, 2)
	local scale = Theme.new("UIScale", { Parent = b })
	-- Cooldown shade: drains downward as a troll recharges.
	local shade = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
		Parent = b,
	})
	Theme.corner(shade, 9)
	local key = Theme.label({
		Position = UDim2.fromOffset(5, 2),
		Size = UDim2.fromOffset(16, 16),
		Font = Theme.Bold,
		TextSize = 13,
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = if index <= 9 then tostring(index) elseif index == 10 then "0" else "",
		ZIndex = 3,
		Parent = b,
	})
	local badge = Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 2),
		Size = UDim2.fromOffset(46, 16),
		Font = Theme.Bold,
		TextSize = 13,
		TextColor3 = TROLL_TEXT,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextWrapped = false, -- (a gun's "$400" on one line)
		Text = "",
		ZIndex = 3,
		Parent = b,
	})
	local icon = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -4),
		Size = UDim2.fromOffset(40, 36),
		TextSize = 30,
		Font = Theme.Bold,
		Text = "",
		ZIndex = 3,
		Parent = b,
	})
	-- The item's picture (Config.IconImages), over the emoji until it has one.
	local image = Theme.new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -5),
		Size = UDim2.fromOffset(42, 42),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Visible = false,
		ZIndex = 3,
		Parent = b,
	})
	local name = Theme.label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -3),
		Size = UDim2.new(1, -4, 0, 13),
		Font = Theme.Bold,
		TextSize = 11,
		TextColor3 = C.Muted,
		Text = "",
		ZIndex = 3,
		Parent = b,
	})
	b.Activated:Connect(function()
		local item = (layout())[index]
		if item and Hotbar.equipped() == item and Theme.isTouch() then
			Hotbar.use() -- tap the held item again to use it on touch screens
		else
			pick(index)
		end
	end)
	return {
		button = b,
		icon = icon,
		image = image,
		key = key,
		name = name,
		badge = badge,
		shade = shade,
		stroke = stroke,
		scale = scale,
	}
end

local function refresh()
	local status = player:GetAttribute("Status")
	bar.Visible = (status == "Alive" or status == "Lobby") and not player:GetAttribute("Hidden")
	if not bar.Visible then
		return
	end
	local list, regular = layout()
	while #slots < #list do
		table.insert(slots, makeSlot(#slots + 1))
	end
	divider.LayoutOrder = regular * 2 + 1
	divider.Visible = #list > regular
	-- Shrink the whole bar to fit the screen (a phone in portrait, a night with a full pocket).
	local cam = workspace.CurrentCamera
	local width = #list * (SLOT + GAP) + (if divider.Visible then 2 + GAP else 0)
	barScale.Scale = if cam then math.clamp((cam.ViewportSize.X - 24) / width, 0.4, 1) else 1
	local equipped = Hotbar.equipped()
	local offered = deps.Confirm.showing() -- (the square being asked about, if any)
	for i, s in slots do
		local item = list[i] or nil
		local info = item and Config.Items[item]
		local troll = item and trollById[item]
		local gun = item and Config.Guns[item]
		local perk = item and Config.PerkById[item]
		s.button.Visible = i <= #list
		s.badge.Text = ""
		s.shade.Visible = false
		local owned = item ~= nil and has(item)
		local forSale = (troll ~= nil or gun ~= nil or perk ~= nil) and not owned
		local picture = item and Config.IconImages[item]
		s.image.Visible = picture ~= nil
		s.image.Image = picture or ""
		s.image.ImageTransparency = if forSale then 0.6 else 0
		if info and forSale then
			-- Not yours yet: a dim square with the price, so there's always a place for it.
			s.icon.Text = info.Icon
			s.icon.TextTransparency = 0.6
			s.badge.Text = Config.money(if troll then fromPrice(troll) elseif gun then gun.Price else perk.Price)
			s.name.Text = info.Name
		elseif info then
			s.icon.Text = info.Icon
			s.icon.TextTransparency = 0
			local label = info.Name
			local count = Config.itemCount(player, item)
			if troll then
				s.badge.Text = "×" .. count
				local left = cooling(item)
				if left > 0 then
					s.shade.Visible = true
					s.shade.Size = UDim2.fromScale(1, math.clamp(left / troll.Cooldown, 0, 1))
				end
			elseif Config.Guns[item] and Config.Guns[item].Unlimited then
				label = info.Name .. " ∞"
			elseif Config.Guns[item] then
				local rounds = player:GetAttribute(Config.Guns[item].AmmoAttr or Config.AmmoAttr)
				label = string.format("%s %d", info.Name, if typeof(rounds) == "number" then rounds else 0)
			elseif item == "Fuse" or count > 1 then
				label = string.format("%s x%d", info.Name, count)
			elseif item == "Flashlight" then
				label = if deps.Avatar.isLightOn() then "LIGHT ON" else "LIGHT"
			end
			s.name.Text = label
		else
			s.icon.Text = ""
			s.name.Text = ""
		end
		if picture then
			s.icon.Text = "" -- (the picture's in its place)
		end
		local on = item ~= nil and item == equipped
		local idle = if troll then TROLL_STROKE else C.Stroke
		s.stroke.Color = if on then GOLD elseif item ~= nil and item == offered then C.Muted else idle
		s.stroke.Thickness = if on then 3 else 2
		s.button.BackgroundColor3 = if on then C.PanelLight else C.Panel
		s.button.BackgroundTransparency = if owned then 0.15 else 0.55
		s.name.TextColor3 = if on then C.Text elseif troll and owned then TROLL_TEXT else C.Muted
		s.badge.TextColor3 = if owned then TROLL_TEXT else C.Muted
		s.key.TextColor3 = if on then GOLD else C.Muted
		s.scale.Scale = if on then 1.08 else 1
	end
end

local function bind()
	ContextActionService:BindAction("GigglesSlot", function(_, state, input)
		if state == Enum.UserInputState.Begin then
			local index = table.find(KEYS, input.KeyCode)
			if index then
				pick(index)
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, table.unpack(KEYS))
	ContextActionService:BindAction("GigglesLight", function(_, state)
		if state == Enum.UserInputState.Begin then
			Hotbar.lightKey()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.F)
	ContextActionService:BindAction("GigglesCycle", function(_, state, input)
		if state == Enum.UserInputState.Begin then
			cycle(if input.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)
	-- Gamepad trigger + an on-screen button for touch.
	ContextActionService:BindAction("GigglesUse", function(_, state)
		if state == Enum.UserInputState.Begin then
			triggerHeld = true
			Hotbar.use()
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			triggerHeld = false
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.ButtonR2)
	ContextActionService:SetTitle("GigglesUse", "Use")
	ContextActionService:SetPosition("GigglesUse", UDim2.new(1, -190, 1, -170))
	-- Mouse: clicks on UI never reach here (gameProcessed), nor while the cursor is freed or a
	-- panel's up (a stray click beside the buy confirm mustn't spend a troll).
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if deps.Controls.isCursorFree() or deps.Controls.isMenuOpen() then
			return
		end
		triggerHeld = true
		Hotbar.use()
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			triggerHeld = false
		end
	end)
	-- Full auto (Config.Guns .Auto): held down, it keeps going at the gun's own cooldown.
	RunService.Heartbeat:Connect(function()
		if not triggerHeld then
			return
		end
		local gun = Config.Guns[Hotbar.equipped()]
		if not gun or not gun.Auto or deps.Controls.isCursorFree() or deps.Controls.isMenuOpen() then
			triggerHeld = triggerHeld and gun ~= nil and gun.Auto == true
			return
		end
		Hotbar.use(true)
	end)
end

function Hotbar.init(dependencies)
	deps = dependencies
	local gui = Theme.screen("Hotbar", 4)
	bar = Theme.new("Frame", {
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(0, SLOT),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = bar,
	})
	barScale = Theme.new("UIScale", { Parent = bar })
	-- Between your items and what can be bought (the trolls, guns not yet yours).
	divider = Theme.new("Frame", {
		Name = "TrollDivider",
		Size = UDim2.fromOffset(2, SLOT - 18),
		BackgroundColor3 = TROLL_STROKE,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Visible = false,
		Parent = bar,
	})
	bind()
	player.CharacterAdded:Connect(function()
		predicted = nil
		lightMemory = false
	end)
	RunService.RenderStepped:Connect(refresh)
end

return Hotbar
