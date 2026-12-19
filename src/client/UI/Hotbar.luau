-- The hotbar along the bottom of the screen: squares with icons, keys 1-9 and 0 to switch.
--   1 Flashlight (equipped at spawn; click toggles it) · 2 Bat (click swings) · then the pistol
--   and the rifle while they're yours (the rounds they share on the label; client/Gun shoots)
--   then whatever you carry (bolt cutters, fuses, night items): a square each, as many as you
--   carry (no empty squares, no limit: past ten they're on the next page, below),
--   then, past a divider, what can be bought: a square for every troll (the ones you have with
--   their charges left), each gun and each perk not yet yours (Config.Perks: the gun light, the
--   super flashlight), the ones to buy dimmed with their price.
--   Picking one of those, or clicking a troll as it runs out, asks to buy it (UI/Confirm: no
--   shop window); once bought it goes in your hands, and an owned gun moves up to its own slot.
--   In a Career round there's nothing to buy here (its store is the base computer): only what
--   you have, the trolls with charges left among it, and no square or key ever asks.
-- More than ten squares (2026-12-13): the bar shows a page of ten at a time, the number keys pick
-- from the page shown, and a chip at the bar's end (the key's cap, "PAGE", "1/2") turns it: Q
-- (PAGE_KEY), or a click / tap on the chip. With Config.HotbarPageBack (2026-12-17) that chip
-- reads NEXT and a twin before it, BACK (Z, BACK_KEY), turns it the other way; both go round
-- past the ends. The page follows what's in your hands (the bumpers,
-- the light's key, a buy), so every square is a key or two away. (Not the mouse wheel: that's the camera's
-- zoom, first person out to third.)
-- The bar shrinks to fit narrow screens. Gamepad: L1/R1 cycle (landing on something to buy
-- asks), R2 uses. Touch: tap a square, then the Use button.
-- Switching away from the flashlight stows it (light off); coming back turns it back on if it
-- was on. The server owns `Equipped`; this predicts it so swaps feel instant.
-- Putting it away (2026-12-13, the owner: "if i have a light on 1, and i click 1 again, it should
-- unequip it, so now im bare handed"): the key of the square you're on, or a click / tap on that
-- square, leaves nothing in your hands (Hotbar.putAway: `Equipped` = Config.Hands, no square lit).
-- Any square's key takes that item out as ever. The bumpers have a stop for it between the last
-- square and the first (a pad has no square's key to press twice). F still brings the flashlight
-- out and on from there, as from anything else; under the headlamp it's the headlamp's switch.
-- With nothing in them the click throws a punch (server/Items' `punch`, Config.Punch): tapped and
-- held as any weapon is, below.
-- A weapon in hand (Config.isWeapon: any gun, the bat, the axe, bare hands), 2026-12-13:
--   Tapped, it goes as fast as you tap, down to its Cooldown (Config.useGap); a tap a moment
--   early waits its turn instead of being lost. Held down (the button, R2, the Use button), it
--   keeps going by itself every Config.holdGap. The server checks each one.
--   T switches first person <-> third (as V does, a finger nearer), whatever's in hand. (F did
--   for a few hours with a weapon out, E before that; the owner's calls, the last one "no f to
--   third person, make it t instead, since f before was for flashlight". E is the prompts' alone.)
--   R changes a gun's magazine (client/Gun.reload: a gun with Config.Guns .Mag, the pistol);
--   passed on with anything else in hand (R is Career/Carry's "put down" and the scooter's flip).
-- The light: F or L, always. With a gun that has the gun light in hand it steps that light
-- full → low → off (stepGunLight); with anything else it's the flashlight / the headlamp, on and
-- off, as ever.
-- A square that's a switch (2026-12-14: Config.Items[...].Toggle, Career's flying packs, worn on
-- your back): its key or a click on it presses the switch (Hotbar.addSwitch) and nothing changes
-- hands, so a gun stays out; the bumpers step past it; lit green with its OnName while it's on.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local ItemView = require(script.Parent.ItemView)
local Theme = require(script.Parent.Theme)

local Hotbar = {}
-- A night can take the click first (Career: client Carry's click-to-hold and throws, then the spell
-- book, then 100% Oxygen's fireballs): Hotbar.addIntercept(fn, order), lowest order asked first.
-- Called with `repeated` true for anything but a fresh click (a held-down repeat, E, a tap going
-- late: none of them should pick something up or toggle it); returns true if it took the click.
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
-- A square that's a switch, never in your hands (Config.Items[...].Toggle): Hotbar.addSwitch(item,
-- press, isOn): `press()` on its key or a click on it, `isOn()` lights it. Hotbar.blink(item): its
-- square blinks red for BLINK seconds (a press that was refused: no words on the screen for it).
local switches: { [string]: { press: () -> (), isOn: () -> boolean } } = {}
local blinks: { [string]: number } = {}
local BLINK = 0.45
function Hotbar.addSwitch(item: string, press: () -> (), isOn: () -> boolean)
	switches[item] = { press = press, isOn = isOn }
end
function Hotbar.blink(item: string)
	blinks[item] = os.clock()
end
-- A second set of squares in the bar's place, with a chip of its own beside the page chip's
-- (2026-12-15: Career's loot bag, client Career/BagBar. The owner: "so you know how the bottom
-- screen has the q for pages, add a b button next to it that is for switching to your bag, so
-- you can throw stuff from out there"). Hotbar.setSide(def), def = {
--   key = "B", title = "BAG"     the chip's key cap and its word
--   shown = () -> boolean        is there a chip at all just now
--   count = () -> string         the chip's last line ("3/8")
--   squares = () -> ({ Square }, number)   what the full squares hold, in order, and how many
--                                squares there are (the rest stand empty)
--   draw = (image, Square?)      a square's picture into its ImageLabel (nil: none)
--   pick = (index) -> ()         a full square's key, or a click or a tap on it
--   select = boolean?            true: a full square's key only marks it (gold, Hotbar.sideMark();
--                                the key again unmarks it) and the side takes the marked one out on
--                                a key of its own; a click or a tap on a square still picks it
--   markBadge = string?          with `select`: what the marked square says in its corner ("X DROP")
-- } with Square = { name: string, badge: string?, color: Color3? }.
-- Hotbar.side() is the chip's press (on; a second page of it if it has one; off) and
-- Hotbar.side(true | false) sets it; Hotbar.sideOn() asks. While it's on the squares are the
-- side's and their keys pick from it, the bumpers step a mark along the full ones
-- (Hotbar.sideMark(): its index, for a pad's Use) and PAGE_KEY goes back to the items.
-- Hotbar.sideBlink(index): that square blinks red (a pick refused: no words for it).
-- Hotbar.onSide(fn): fn(on) each time the side takes the bar or gives it back;
-- Hotbar.items(): the items' squares on the page that's up, the page and how many pages;
-- Hotbar.press(item): that item's square pressed
-- (2026-12-15, Career's bag column shows them while the bag has the bar: client Career/Bag).
-- Nothing calls setSide: the bar is as it always was.
local side = {
	def = nil :: any,
	on = false,
	page = 1,
	mark = nil :: number?,
	drawn = false,
	blink = {} :: { [number]: number },
	chip = nil :: any,
	key = nil :: any,
	count = nil :: any,
	stroke = nil :: any,
	told = false, -- what the listeners last heard (Hotbar.onSide)
	listeners = {} :: { (on: boolean) -> () },
}
function Hotbar.setSide(def: any)
	side.def = def
end
function Hotbar.onSide(fn: (on: boolean) -> ())
	table.insert(side.listeners, fn)
end
function Hotbar.sideOn(): boolean
	return side.on
end
function Hotbar.sideMark(): number?
	if not side.on or not side.mark or not side.def then
		return nil
	end
	-- (a thing's gone from the squares since: the mark's on the last full one, or nowhere)
	local n = #(side.def.squares())
	if n == 0 then
		side.mark = nil
	elseif side.mark > n then
		side.mark = n
	end
	return side.mark
end
function Hotbar.sideBlink(index: number)
	side.blink[index] = os.clock()
end
-- Career's heavy carry: both hands on it (player attribute CarryingHeavy, server Career/Handling),
-- the number keys, the bumpers, F (unless the headlamp's on your head: CareerHeadlamp) and any
-- use but the throw do nothing; this is told so it can say "Hands full" quietly (client Carry).
Hotbar.onHandsFull = nil :: (() -> ())?
-- Putting something away may mean going back to something else (Career's scooter, a gun put away
-- while it's ridden: hands back on the bars, not empty, which would fold it under you; client
-- Career/Scooter sets this). Asked by Hotbar.putAway with what's in hand: the item to hold
-- instead, or nil for empty hands as always.
Hotbar.awayTo = nil :: ((item: string) -> string?)?

local player = Players.LocalPlayer
local C = Theme.Colors
local HANDS = Config.Hands -- (`Equipped` with nothing in your hands)
local deps: any
local predicted: string? = nil
local predictedAt = 0
local lightMemory = false
local lastUse = 0
local triggerHeld = false -- the mouse button / R2 / the Use button down: a weapon keeps going
-- (When it last came up: Hotbar.upFor, a charge weapon's grace. Up since before anything.)
local upAt = -math.huge
local function setHeld(down: boolean)
	if triggerHeld and not down then
		upAt = os.clock()
	end
	triggerHeld = down
end
local queuedAt: number? = nil -- a tap that came a moment early: when its turn comes
local VIEW_KEY = Enum.KeyCode.T -- (first person <-> third, whatever's in hand)
local LIGHT_KEY = Enum.KeyCode.F -- (the light's, whatever's in hand)
local LIGHT_KEY_2 = Enum.KeyCode.L -- (the same)
local RELOAD_KEY = Enum.KeyCode.R
local QUEUE_MAX = 0.35 -- a tap this far ahead of its turn, at the most, waits for it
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
-- More squares than number keys: a page of PAGE_SIZE shows at a time (the keys pick from it) and
-- PAGE_KEY turns it. (Q: free on foot. The scooter's spin takes it in the air, at its own higher
-- priority, and spectating rebinds it while you're down; neither has a hotbar to page.)
local PAGE_SIZE = #KEYS
local PAGE_KEY = Enum.KeyCode.Q
-- Config.HotbarPageBack (2026-12-17): a second chip and key, a page back. (Z: free on foot. The
-- scooter's old whip took it in the air, at its own higher priority, as its spin takes Q.)
local PAGE_BACK = Config.HotbarPageBack == true
local BACK_KEY = Enum.KeyCode.Z
local CHIP_W = 52 -- the page chip at the bar's end
-- (With two of them, PAGE_BACK, each is narrower: the bar is 36 px wider for the second, not 60,
-- and still ends short of the speedometer in the corner on a 1,500 px screen.)
local PAGE_W = if Config.HotbarPageBack == true then 40 else CHIP_W
local TROLL_STROKE = Color3.fromRGB(110, 50, 110)
local TROLL_TEXT = Color3.fromRGB(255, 160, 210)
local GOLD = Color3.fromRGB(255, 196, 90)
local SWITCH_ON = Color3.fromRGB(120, 214, 150) -- (a switch square that's on: not the gold of "in your hands")
local SWITCH_NO = Color3.fromRGB(226, 84, 70) -- (...and its blink when a press is refused)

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
local chip: TextButton -- the page chip: PAGE_KEY's cap, "PAGE", "1/2" (shown past one page)
local chipKey: TextLabel
local chipPage: TextLabel
local chipBack: TextButton? = nil -- (PAGE_BACK: the page chip's twin before it, BACK_KEY's cap, "BACK")
local backLabel = BACK_KEY.Name
local page = 1 -- the page of squares shown (1 = the first PAGE_SIZE)
local focusItem: string? = nil -- what the page last followed, and where in the list it was
local focusAt = 0
local pageLabel = PAGE_KEY.Name -- (the key's own letter on this keyboard, once init has asked)

-- (A night's own item, like Career's axe, only in a round of that night: Config.itemInReach.)
local function has(item: string): boolean
	local info = Config.Items[item]
	if not info then
		return false
	elseif Config.lobbyBars(player, item) then
		return false -- (Config.LobbyBare: in the lobby, the flashlight and the bat only)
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
-- (The lobby, Config.LobbyBare: the flashlight and the bat, and no gun or perk, owned or to buy.)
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
		-- (Config.LobbyBare: no square to buy one in the lobby either; the guns': Config.gearOnSale)
		if not has(perk.Id) and not Config.lobbyBare(player) then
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

-- Put what's in your hands away: nothing in them (Config.Hands; server/Items.equip). The light in
-- your hand goes out with it (the headlamp's stays on) and is remembered, as on any switch away.
function Hotbar.putAway()
	local item = Hotbar.equipped()
	if not canAct() or item == HANDS or player:GetAttribute("CarryingHeavy") == true then
		return
	end
	local back = if Hotbar.awayTo then Hotbar.awayTo(item) else nil
	if back and back ~= item and has(back) then
		Hotbar.equip(back)
		return
	end
	if Config.lightSource(player, item) then
		lightMemory = deps.Avatar.isLightOn()
	end
	if deps.Avatar.isLightOn() and not Config.lightSource(player, HANDS) then
		deps.Avatar.setPredictedLight(false)
	end
	predicted = HANDS
	predictedAt = os.clock()
	deps.Avatar.setPredictedEquip(HANDS)
	deps.Audio.play("Click", { Volume = 0.3, PlaybackSpeed = 0.5 })
	Net.Request:FireServer("Equip", HANDS)
end

-- F with a gun that has the gun light in hand: full → low → off → full. Off and on are the
-- light's own switch (Controls.toggleFlashlight: FlashlightOn, the battery, and with it the
-- headlamp's "off till I say", so a light switched off here stays off whatever you hold next).
-- Low is the gun light's alone (Config.GunLightLow; "GunLight" → server/Gun.setLight, predicted
-- here through Avatar): it's kept while the light's off or the gun's away, until F brings the
-- light back up from off, which is always to full.
local function stepGunLight()
	local low = deps.Avatar.isGunLightLow()
	local function set(value: boolean)
		deps.Avatar.setPredictedGunLow(value)
		Net.Request:FireServer("GunLight", if value then "Low" else "Full")
	end
	-- (No words on the screen for any of the three: the beam itself is the answer. The owner,
	-- 2026-12-13: "i dont want that text popup when i turn my gun flash light on or off, or any
	-- in general of that style". A switch you flip yourself never puts up a line.)
	if not deps.Avatar.isLightOn() then
		if low then
			set(false)
		end
		deps.Controls.toggleFlashlight() -- (a dead battery says so, and stays off)
	elseif not low then
		set(true)
		deps.Audio.play("Click", { Volume = 0.5, PlaybackSpeed = 0.98 })
	else
		deps.Controls.toggleFlashlight()
	end
end

-- F: the flashlight from anywhere. In hand already: step it, high → medium → off (toggle it,
-- without Config.LightSteps). A gun with the gun light in hand:
-- step that light (stepGunLight). Under the headlamp, whatever you hold: the same. Holding
-- something else: switch to the flashlight and switch it on (Hotbar.equip relights it once it's
-- back in hand).
function Hotbar.lightKey()
	-- (Career's headlamp lights with no flashlight on you too: left at base, dropped or lost. So
	-- does a gun's own light.)
	local lamp = player:GetAttribute("CareerHeadlamp") == true
	local gunLit = Config.gunLight(player, Hotbar.equipped()) and player:GetAttribute("CarryingHeavy") ~= true
	if not canAct() or not (has("Flashlight") or lamp or gunLit) or deps.Controls.inScene() or handsFull(true) then
		return
	end
	if gunLit then
		stepGunLight()
		return
	end
	if Config.lightSource(player, Hotbar.equipped()) then
		-- (Config.LightSteps, 2026-12-14: the flashlight in hand and the headlamp step as the gun
		-- light does: high → medium → off. Before: on / off.)
		if Config.LightSteps then
			stepGunLight()
		else
			deps.Controls.toggleFlashlight()
		end
		return
	end
	-- (A charge held on the button, Shared.CareerBrawlGuns' CHARGE_BY_BUTTON: the light key is
	-- beside D, and taking the flashlight out would lose the charge. Seen 2026-12-18. The key does
	-- nothing till the button's up.)
	local inHand = Config.Guns[Hotbar.equipped()]
	if triggerHeld and inHand and (inHand.Charge or inHand.ChargeUp) then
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

-- The page the number keys pick from: PAGE_SIZE squares of `list` at a time. It follows what's in
-- your hands (or being asked about) whenever that changes or moves in the list (the bumpers, F, a
-- buy, something before it used up), and otherwise stays where PAGE_KEY left it.
-- Returns how many squares come before the page's first, and how many pages there are.
local function paging(list: { string }): (number, number)
	local pages = math.max(1, math.ceil(#list / PAGE_SIZE))
	local focus = deps.Confirm.showing() or Hotbar.equipped()
	local at = table.find(list, focus) or 0
	if focus ~= focusItem or at ~= focusAt then
		focusItem, focusAt = focus, at
		if at > 0 then
			page = math.ceil(at / PAGE_SIZE)
		end
	end
	page = math.clamp(page, 1, pages)
	return (page - 1) * PAGE_SIZE, pages
end

-- The items' own squares on the page that's up (what the bar shows with the side off), that
-- page and how many there are.
function Hotbar.items(): ({ string }, number, number)
	local list = layout()
	local first, pages = paging(list)
	local out = {}
	for i = first + 1, math.min(#list, first + PAGE_SIZE) do
		table.insert(out, list[i])
	end
	return out, page, pages
end

-- PAGE_KEY, or a click on the page chip: the next page of squares, round to the first again.
-- `step` -1 (BACK_KEY, the BACK chip: PAGE_BACK): the one before, round to the last.
-- False (and nothing done) with one page or no bar.
local function flipPage(step: number?): boolean
	if side.on then
		Hotbar.side(false) -- (back from the side's squares to the items)
		return true
	end
	local _, pages = paging((layout()))
	if not bar.Visible or pages <= 1 then
		return false
	end
	page = (page - 1 + (step or 1)) % pages + 1
	deps.Audio.play("Click", { Volume = 0.25, PlaybackSpeed = 0.8 })
	return true
end

-- The bumpers step through every square with something in it: what you have goes in your hands,
-- something to buy asks (and the next step carries on from it). Between the last square and the
-- first there's one more stop: empty hands (Hotbar.putAway).
local function cycle(step: number)
	if side.on and side.def then
		-- (the side's squares: a mark along the full ones, for a pad's Use to pick)
		local n = #(side.def.squares())
		if n > 0 then
			side.mark = ((side.mark or (if step > 0 then 0 else 1)) + step - 1) % n + 1
			side.page = math.ceil(side.mark / PAGE_SIZE)
		end
		return
	end
	local list = {}
	for _, item in (layout()) do
		local info = Config.Items[item]
		if not (info and info.Toggle) then -- (a switch is nothing to hold: stepped past)
			table.insert(list, item)
		end
	end
	if #list == 0 or handsFull() then
		return
	end
	local current = table.find(list, deps.Confirm.showing() or Hotbar.equipped()) or 0 -- (0: empty hands)
	local at = (current + step) % (#list + 1)
	if at == 0 then
		deps.Confirm.close()
		Hotbar.putAway()
		return
	end
	local item = list[at]
	if has(item) then
		deps.Confirm.close()
		Hotbar.equip(item)
	else
		offer(item, "pick")
	end
end

-- The square at `index` of the page shown (keys 1-9, 0 / a click or a tap on it): equip what's in
-- it, or ask to buy it. The square you're on already: put it away (Hotbar.putAway).
-- (Hotbar.press(item): that item's square pressed, wherever the squares stand just now. Career's
-- bag column, while the bag has the bar: client Career/Bag.)
local function pressItem(item: string?)
	local info = item and Config.Items[item]
	if info and info.Toggle then
		-- (A switch: pressed, with whatever's in your hands still in them, both of them full or not.)
		local sw = switches[item]
		if sw and has(item) and canAct() and not deps.Controls.inScene() then
			sw.press()
		end
		return
	end
	if not item or handsFull() then
		return
	elseif has(item) then
		deps.Confirm.close()
		if Hotbar.equipped() == item then
			Hotbar.putAway()
		else
			Hotbar.equip(item)
		end
	else
		offer(item, "pick")
	end
end
function Hotbar.press(item: string)
	if table.find((layout()), item) then
		pressItem(item)
	end
end

-- `byKey`: the square's own key, not a click or a tap on it (a side with `select` only marks then).
local function pick(index: number, byKey: boolean?)
	if side.on and side.def then
		local at = (side.page - 1) * PAGE_SIZE + index
		if byKey and side.def.select then
			local list = side.def.squares()
			if list[at] then
				side.mark = if side.mark == at then nil else at
				deps.Audio.play("Click", { Volume = 0.2, PlaybackSpeed = 1.2 })
			end
			return
		end
		side.def.pick(at) -- (the side's squares: its own to answer)
		return
	end
	local list = layout()
	pressItem(list[paging(list) + index])
end

-- A use of what's in your hands. `how`:
--   "click"   a fresh press (the mouse, R2, the Use button, a tap on its square): the intercepts
--             get first say, and whatever's in hand answers
--   "queued"  a tap that came a moment early, going now its turn has come
--   "hold"    held down: the weapon's own repeat, Config.holdGap apart
local function attempt(how: string)
	if not canAct() or deps.Controls.inScene() then
		return
	end
	local fresh = how == "click"
	if intercepted(not fresh) then
		return
	end
	if player:GetAttribute("CarryingHeavy") == true then
		return -- (the click's the throw: client Carry took it, or there's nothing to throw yet)
	end
	local item = Hotbar.equipped()
	if item == "Flashlight" then
		if fresh then
			deps.Controls.toggleFlashlight()
		end
		return
	end
	local info = Config.Items[item]
	if not fresh and not Config.isWeapon(item) then
		return -- (only a weapon repeats)
	end
	local bare = item == HANDS -- (empty hands: the click's a punch, server/Items')
	if item == "Bat" or bare or (info and info.Use) then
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
		-- The bat, a punch, a troll, or a night item with a server-side use (Items.registerUse):
		-- tapped, as fast as its Cooldown; held down, a weapon's own slower pace.
		-- (`player`: Shared.CareerPerks' Rate, "Hair trigger": a gun's pace in these hands.)
		local gap = Config.useGap(item, player)
		if how == "hold" then
			gap = Config.holdGap(item, player) or gap
		end
		local t = os.clock()
		local wait = lastUse + gap - t
		if wait > 0 or cooling(item) > 0 then
			-- (A weapon's tap a moment early isn't lost: it goes when its turn comes, the Heartbeat below.)
			if how ~= "hold" and wait > 0 and wait <= QUEUE_MAX and Config.isWeapon(item) then
				queuedAt = lastUse + gap
			end
			return
		end
		lastUse = t
		queuedAt = nil
		if Config.Guns[item] and deps.Gun then
			-- (The shot's own feedback, then the "Use" with the camera's aim. Only a fresh click on an
			-- empty gun offers a box of rounds: E is the buy confirm's "yes".)
			deps.Gun.fire(item, not fresh)
			return
		end
		if item == "Bat" or bare or (info and info.Swing) then
			deps.Avatar.swing() -- (bare-handed, the same counter: Avatar throws a punch on it)
		end
		local cam = workspace.CurrentCamera
		Net.Request:FireServer("Use", cam and cam.CFrame.LookVector)
	elseif info and fresh and not Config.isWeapon(item) then
		-- (Never for a weapon: picking one up or clicking with it puts no words on the screen.)
		-- (2026-12-17: its line stands over the hotbar already, UI/HUD's HINT_OVER_BAR: the click
		-- lights that. With no such line showing, the notice, as it was.)
		if not (typeof(deps.HUD.hintPulse) == "function" and deps.HUD.hintPulse()) then
			deps.HUD.notify(info.Icon .. " " .. info.Hint, Color3.fromRGB(255, 210, 140))
		end
	end
end

-- A click with what's in your hands (`repeated`: a held-down repeat of one).
function Hotbar.use(repeated: boolean?)
	attempt(if repeated then "hold" else "click")
end

-- Is the use button down: the mouse, R2 or the Use button? (For a night's own held fire, like
-- Career/Oxygen's fireballs, to keep going under the touch button too.)
function Hotbar.isHeld(): boolean
	return triggerHeld
end

-- How long the use button has been up, in seconds (0 while it's down). For a weapon that charges
-- on a held button (Shared.CareerBrawlGuns' CHARGE_UP_GRACE): a button that came up for a moment
-- and went down again hasn't let go of anything.
function Hotbar.upFor(): number
	return if triggerHeld then 0 else os.clock() - upAt
end

-- VIEW_KEY: first person <-> third, as V does.
local function switchView()
	if canAct() and not deps.Controls.inScene() then
		deps.Avatar.toggleView() -- (no words on the screen for it: V's has them)
	end
end

-- RELOAD_KEY with a gun that has a magazine in hand: change it (client/Gun.reload). False (the
-- key's somebody else's) with anything else.
local function reloadKey(): boolean
	local item = Hotbar.equipped()
	local gun = Config.Guns[item]
	-- (Config.reloadable: a magazine; not one only Shared.Economy gave a gun that's endless in these hands)
	if not gun or not Config.reloadable(player, gun) or not deps.Gun then
		return false
	end
	if canAct() and not deps.Controls.inScene() and player:GetAttribute("CarryingHeavy") ~= true then
		deps.Gun.reload(item)
	end
	return true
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
	-- (The square you're on, again: put away, as its key does. Until 2026-12-13 a tap on it used
	-- the item on a touch screen; that's the Use button's.)
	b.Activated:Connect(function()
		pick(index)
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

-- The side's chip, and while it's on its squares in the bar (Hotbar.setSide). True if it drew
-- the squares: the items' own are left alone this frame.
local function sideRefresh(): boolean
	local def = side.def
	if not def then
		return false
	end
	if not side.chip then
		-- (the page chip's twin, so the two always look alike)
		local twin = chip:Clone()
		twin.Name = "Side"
		twin.Size = UDim2.fromOffset(CHIP_W, SLOT) -- (its own width, whatever the page chips')
		twin.LayoutOrder = 1001
		twin.Word.Text = def.title
		twin.Activated:Connect(function()
			Hotbar.side()
		end)
		side.chip, side.key, side.count = twin, twin.Key, twin.Count
		side.stroke = twin:FindFirstChildOfClass("UIStroke")
		twin.Parent = bar
	end
	local can = def.shown() == true
	side.chip.Visible = can
	side.on = side.on and can
	if side.on ~= side.told then
		side.told = side.on
		for _, fn in side.listeners do
			task.spawn(fn, side.on)
		end
	end
	local last = UserInputService:GetLastInputType()
	local keys = not Theme.isTouch() and not string.find(last.Name, "Gamepad", 1, true)
	if can then
		side.key.Text = if keys then def.key else "›"
		side.count.Text = def.count()
		side.stroke.Color = if side.on then GOLD else C.Stroke
		side.stroke.Thickness = if side.on then 3 else 2
		side.chip.BackgroundColor3 = if side.on then C.PanelLight else C.Panel
	end
	if not side.on then
		if side.drawn then
			side.drawn = false
			for _, s in slots do
				def.draw(s.image, nil)
			end
		end
		if bar:GetAttribute("Side") ~= nil then
			bar:SetAttribute("Side", nil)
		end
		return false
	end
	side.drawn = true
	local list, total = def.squares()
	side.page = math.clamp(side.page, 1, math.max(1, math.ceil(total / PAGE_SIZE)))
	local first = (side.page - 1) * PAGE_SIZE
	local shown = math.clamp(total - first, 0, PAGE_SIZE)
	while #slots < shown do
		table.insert(slots, makeSlot(#slots + 1))
	end
	divider.Visible = false
	-- (the page chip stays, to go back by: its key, and where the items' pages stand)
	local _, pages = paging((layout()))
	chip.Visible = true
	chipKey.Text = if keys then pageLabel else "›"
	chipPage.Text = string.format("%d/%d", page, pages)
	if chipBack then
		chipBack.Visible = false -- (one way back to the items is enough)
	end
	-- (for a test to read: "<full> of <squares>, page <n>")
	local state = string.format("%d of %d, page %d", #list, total, side.page)
	if bar:GetAttribute("Side") ~= state then
		bar:SetAttribute("Side", state)
	end
	local cam = workspace.CurrentCamera
	local width = shown * (SLOT + GAP) + (PAGE_W + GAP) + (CHIP_W + GAP)
	barScale.Scale = if cam then math.clamp((cam.ViewportSize.X - 24) / width, 0.4, 1) else 1
	for i, s in slots do
		local at = first + i
		local sq = if i <= shown then list[at] else nil
		local blinkAt = side.blink[at]
		local no = blinkAt ~= nil and os.clock() - blinkAt < BLINK
		local marked = sq ~= nil and side.mark == at
		s.button.Visible = i <= shown
		s.shade.Visible = false
		local hint = if marked and def.select then def.markBadge else nil
		s.badge.Text = hint or (sq and sq.badge) or ""
		s.badge.TextColor3 = if hint then GOLD else C.Muted
		ItemView.set(s.image, nil)
		s.image.Image = ""
		s.image.ImageTransparency = 0
		def.draw(s.image, sq)
		s.image.Visible = sq ~= nil
		s.icon.Text = ""
		s.name.Text = if sq then sq.name else ""
		s.name.TextColor3 = (sq and sq.color) or C.Muted
		s.stroke.Color = if no then SWITCH_NO elseif marked then GOLD else C.Stroke
		s.stroke.Thickness = if no or marked then 3 else 2
		s.button.BackgroundColor3 = if marked then C.PanelLight else C.Panel
		s.button.BackgroundTransparency = if sq then 0.15 else 0.55
		s.key.TextColor3 = if marked then GOLD else C.Muted
		s.key.Visible = hint == nil -- (the marked square's corner says its key instead: "X DROP")
		s.scale.Scale = if marked then 1.08 else 1
	end
	return true
end

-- The side's chip pressed (`on` nil): on; on already, its next page if it has one; else off.
-- `on` given: that. Returns whether it's on. (No chip just now: off.)
function Hotbar.side(on: boolean?): boolean
	local def = side.def
	local was = side.on
	if not def or not bar.Visible or def.shown() ~= true then
		side.on = false
	elseif on ~= nil then
		side.on = on
		side.page = if on and not was then 1 else side.page
	elseif not was then
		side.on, side.page = true, 1
	else
		local _, total = def.squares()
		if side.page < math.ceil(total / PAGE_SIZE) then
			side.page += 1
		else
			side.on = false
		end
	end
	side.mark = nil
	if side.on or was then
		deps.Audio.play("Click", { Volume = 0.25, PlaybackSpeed = if side.on then 0.9 else 0.8 })
	end
	return side.on
end

local function refresh()
	local status = player:GetAttribute("Status")
	bar.Visible = (status == "Alive" or status == "Lobby") and not player:GetAttribute("Hidden")
	if not bar.Visible then
		return
	end
	if sideRefresh() then
		return
	end
	local list, regular = layout()
	-- The page shown: squares `first + 1` to `first + shown` of the list, under keys 1 to 0.
	local first, pages = paging(list)
	local shown = math.min(#list - first, PAGE_SIZE)
	while #slots < math.min(#list, PAGE_SIZE) do
		table.insert(slots, makeSlot(#slots + 1))
	end
	-- (the divider only where this page has squares on both sides of it)
	local split = regular - first
	divider.LayoutOrder = split * 2 + 1
	divider.Visible = split > 0 and split < shown
	chip.Visible = pages > 1
	if chip.Visible then
		-- (its key for a keyboard; a touch screen or a pad just has the chip to tap, the bumpers)
		local last = UserInputService:GetLastInputType()
		local keys = not Theme.isTouch() and not string.find(last.Name, "Gamepad", 1, true)
		chipKey.Text = if keys then pageLabel else "›"
		chipPage.Text = string.format("%d/%d", page, pages)
		if chipBack then
			(chipBack :: any).Key.Text = if keys then backLabel else "‹"
		end
	end
	if chipBack then
		chipBack.Visible = chip.Visible
	end
	-- (for a test to read: "<squares> <page>/<pages>", e.g. "23 2/3")
	local paged = string.format("%d %d/%d", #list, page, pages)
	if bar:GetAttribute("Paged") ~= paged then
		bar:SetAttribute("Paged", paged)
	end
	-- Shrink the whole bar to fit the screen (a phone in portrait, a night with a full pocket).
	local cam = workspace.CurrentCamera
	local width = shown * (SLOT + GAP)
		+ (if divider.Visible then 2 + GAP else 0)
		+ (if chip.Visible then PAGE_W + GAP else 0)
		+ (if chipBack and chipBack.Visible then PAGE_W + GAP else 0)
		+ (if side.chip and side.chip.Visible then CHIP_W + GAP else 0)
	barScale.Scale = if cam then math.clamp((cam.ViewportSize.X - 24) / width, 0.4, 1) else 1
	local equipped = Hotbar.equipped()
	local offered = deps.Confirm.showing() -- (the square being asked about, if any)
	for i, s in slots do
		local item = if i <= shown then list[first + i] else nil
		local info = item and Config.Items[item]
		local troll = item and trollById[item]
		local gun = item and Config.Guns[item]
		local perk = item and Config.PerkById[item]
		s.button.Visible = i <= shown
		s.badge.Text = ""
		s.shade.Visible = false
		local owned = item ~= nil and has(item)
		local sw = item and switches[item]
		local lit = sw ~= nil and owned and sw.isOn() -- (a switch square that's on)
		local forSale = (troll ~= nil or gun ~= nil or perk ~= nil) and not owned
		local picture = item and Config.IconImages[item]
		-- (No picture: the item's own model in its place, if there's one to show. UI/ItemView.)
		local viewed = ItemView.set(s.image, if picture then nil else item, if forSale then 0.6 else 0)
		s.image.Visible = picture ~= nil or viewed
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
			elseif Config.Guns[item] and Config.endless(player, Config.Guns[item]) then
				label = info.Name .. " ∞"
			elseif Config.Guns[item] then
				local rounds = player:GetAttribute(Config.Guns[item].AmmoAttr or Config.AmmoAttr)
				local pocket = if typeof(rounds) == "number" then rounds else 0
				local mag = Config.magRounds(player, Config.Guns[item])
				-- (a magazine: what's in it / what's left to fill it from; "--" while it's out)
				if not mag then
					label = string.format("%s %d", info.Name, pocket)
				elseif deps.Gun and deps.Gun.isReloading(item) then
					label = string.format("%s --/%d", info.Name, pocket - mag)
				else
					label = string.format("%s %d/%d", info.Name, mag, pocket - mag)
				end
			elseif item == "Fuse" or count > 1 then
				label = string.format("%s x%d", info.Name, count)
			elseif item == "Flashlight" then
				label = if deps.Avatar.isLightOn() then "LIGHT ON" else "LIGHT"
			elseif lit and info.OnName then
				label = info.OnName
			end
			s.name.Text = label
		else
			s.icon.Text = ""
			s.name.Text = ""
		end
		if picture or viewed then
			s.icon.Text = "" -- (the picture's in its place)
		end
		local on = item ~= nil and item == equipped
		local idle = if troll then TROLL_STROKE else C.Stroke
		local blinkAt = item and blinks[item]
		local no = blinkAt ~= nil and os.clock() - blinkAt < BLINK
		s.stroke.Color = if no
			then SWITCH_NO
			elseif on then GOLD
			elseif lit then SWITCH_ON
			elseif item ~= nil and item == offered then C.Muted
			else idle
		s.stroke.Thickness = if on or lit or no then 3 else 2
		s.button.BackgroundColor3 = if on or lit then C.PanelLight else C.Panel
		s.button.BackgroundTransparency = if owned then 0.15 else 0.55
		s.name.TextColor3 = if on
			then C.Text
			elseif lit then SWITCH_ON
			elseif troll and owned then TROLL_TEXT
			else C.Muted
		s.badge.TextColor3 = if owned then TROLL_TEXT else C.Muted
		s.key.TextColor3 = if on then GOLD elseif lit then SWITCH_ON else C.Muted
		s.key.Visible = true -- (the side's marked square hides its own)
		s.scale.Scale = if on then 1.08 else 1
	end
end

local function bind()
	ContextActionService:BindAction("GigglesSlot", function(_, state, input)
		if state == Enum.UserInputState.Begin then
			local index = table.find(KEYS, input.KeyCode)
			if index then
				pick(index, true)
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, table.unpack(KEYS))
	-- More squares than keys: PAGE_KEY turns the page they pick from (passed on with one page).
	ContextActionService:BindAction("GigglesPage", function(_, state)
		if state == Enum.UserInputState.Begin and flipPage() then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, PAGE_KEY)
	if PAGE_BACK then
		ContextActionService:BindAction("GigglesPageBack", function(_, state)
			if state == Enum.UserInputState.Begin and flipPage(-1) then
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end, false, BACK_KEY)
	end
	ContextActionService:BindAction("GigglesLight", function(_, state, input)
		if state == Enum.UserInputState.Begin then
			if input.KeyCode == VIEW_KEY then
				switchView()
			else
				Hotbar.lightKey()
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, VIEW_KEY, LIGHT_KEY, LIGHT_KEY_2)
	-- (Passed on unless a gun with a magazine's in hand: R is other things' too.)
	ContextActionService:BindAction("GigglesReload", function(_, state)
		if state == Enum.UserInputState.Begin and reloadKey() then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, RELOAD_KEY)
	ContextActionService:BindAction("GigglesCycle", function(_, state, input)
		if state == Enum.UserInputState.Begin then
			cycle(if input.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)
	-- Gamepad trigger + an on-screen button for touch.
	ContextActionService:BindAction("GigglesUse", function(_, state)
		if state == Enum.UserInputState.Begin then
			setHeld(true)
			Hotbar.use()
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			setHeld(false)
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.ButtonR2)
	ContextActionService:SetTitle("GigglesUse", "Use")
	ContextActionService:SetPosition("GigglesUse", UDim2.new(1, -190, 1, -170))
	-- Mouse: clicks on UI never reach here (gameProcessed), nor while the cursor is freed or a
	-- panel's up (a stray click beside the buy confirm mustn't spend a troll).
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or deps.Controls.isCursorFree() or deps.Controls.isMenuOpen() then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			setHeld(true)
			attempt("click")
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			setHeld(false)
		end
	end)
	-- (The window's lost focus: the release never comes, and nothing should go on firing.)
	UserInputService.WindowFocusReleased:Connect(function()
		setHeld(false)
		queuedAt = nil
	end)
	-- Held down, a weapon keeps going by itself at its own pace (Config.holdGap: full auto at the
	-- gun's Cooldown, the pistol, the bat and the axe slower), and a tap that came a moment early
	-- goes as its turn comes. Anything else in hand: the hold's over (switching to a gun with the
	-- button still down doesn't start it firing).
	RunService.Heartbeat:Connect(function()
		if not (triggerHeld or queuedAt) then
			return
		end
		local item = Hotbar.equipped()
		local gap = Config.holdGap(item, player)
		if not gap then
			setHeld(false)
			queuedAt = nil
			return
		elseif deps.Controls.isCursorFree() or deps.Controls.isMenuOpen() then
			queuedAt = nil -- (a panel's up)
			return
		end
		local t = os.clock()
		if queuedAt and t >= queuedAt then
			queuedAt = nil
			attempt("queued")
		end
		if triggerHeld and t - lastUse >= gap then
			attempt("hold")
		end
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
	-- The page chip, last on the bar once there's more than a page of squares: PAGE_KEY in a key
	-- cap, "PAGE", and "1/2". A click or a tap turns the page too.
	chip = Theme.new("TextButton", {
		Name = "Page",
		Size = UDim2.fromOffset(PAGE_W, SLOT),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 1000,
		Visible = false,
		Parent = bar,
	})
	Theme.corner(chip, 9)
	Theme.stroke(chip, C.Stroke, 2)
	chipKey = Theme.label({
		Name = "Key",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 7),
		Size = UDim2.fromOffset(26, 22),
		BackgroundColor3 = C.PanelLight,
		BackgroundTransparency = 0,
		Font = Theme.Bold,
		TextSize = 15,
		TextColor3 = GOLD,
		TextWrapped = false,
		Text = "",
		Parent = chip,
	})
	Theme.corner(chipKey, 5)
	Theme.stroke(chipKey, C.Muted, 1)
	Theme.label({
		Name = "Word",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 32),
		Size = UDim2.new(1, 0, 0, 12),
		Font = Theme.Bold,
		TextSize = 10,
		TextColor3 = C.Muted,
		TextWrapped = false,
		Text = "PAGE",
		Parent = chip,
	})
	chipPage = Theme.label({
		Name = "Count",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.new(1, 0, 0, 16),
		Font = Theme.Bold,
		TextSize = 14,
		TextColor3 = C.Text,
		TextWrapped = false,
		Text = "",
		Parent = chip,
	})
	chip.Activated:Connect(function()
		flipPage()
	end)
	if PAGE_BACK then
		-- (Its twin, one place before it: BACK_KEY's cap, "BACK", an arrow. The page chip is
		-- NEXT beside it and keeps the count.)
		local back = chip:Clone()
		back.Name = "PageBack"
		back.LayoutOrder = 999
		back.Word.Text = "BACK"
		back.Count.Text = "◀"
		back.Activated:Connect(function()
			flipPage(-1)
		end)
		back.Parent = bar
		chipBack = back
		chip.Word.Text = "NEXT"
		local got, back1 = pcall(function()
			return UserInputService:GetStringForKeyCode(BACK_KEY)
		end)
		if got and typeof(back1) == "string" and back1 ~= "" then
			backLabel = string.upper(back1)
		end
	end
	-- (the key's own letter on this keyboard's layout, if the engine knows it)
	local ok, letter = pcall(function()
		return UserInputService:GetStringForKeyCode(PAGE_KEY)
	end)
	if ok and typeof(letter) == "string" and letter ~= "" then
		pageLabel = string.upper(letter)
	end
	bind()
	-- (a test's hand on it, from the server's debug `career hotbarkey`: "page", a square's key
	-- (twice: put away), "away" (put away whatever it is), "use" (one click), "t" (VIEW_KEY), "f" /
	-- "light" (LIGHT_KEY), "r" (RELOAD_KEY), "hold3" (the button down for 3 seconds))
	Net.Event.OnClientEvent:Connect(function(kind: string, a: any)
		if kind ~= "HotbarKey" then
			return
		elseif a == "page" then
			flipPage()
		elseif a == "pageback" then
			flipPage(if PAGE_BACK then -1 else 1)
		elseif a == "away" then
			Hotbar.putAway()
		elseif a == "use" then
			attempt("click")
		elseif a == "t" then
			switchView()
		elseif a == "f" or a == "light" then
			Hotbar.lightKey()
		elseif a == "r" then
			reloadKey()
		elseif type(a) == "string" and string.sub(a, 1, 4) == "hold" then
			setHeld(true)
			attempt("click")
			task.delay(tonumber(string.sub(a, 5)) or 2, function()
				setHeld(false)
			end)
		elseif tonumber(a) then
			local n = math.floor(tonumber(a) :: number)
			pick(if n == 0 then PAGE_SIZE else n, true)
		end
	end)
	player.CharacterAdded:Connect(function()
		predicted = nil
		lightMemory = false
	end)
	RunService.RenderStepped:Connect(refresh)
end

return Hotbar
