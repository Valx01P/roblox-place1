-- ModuleScript → Client.Nights.Career.BagBar
-- The loot bag on the hotbar (2026-12-15; Shared.CareerTruck's PHYSICAL, server Career/TruckLoad).
-- The owner: "so you know how the bottom screen has the q for pages, add a b button next to it
-- that is for switching to your bag, so you can throw stuff from out there".
--
--   • A BAG chip stands beside the hotbar's page chip on a job (UI/Hotbar.setSide: the page
--     chip's twin, B in its key cap, "3/8" under it). B, or a click or a tap on the chip, turns
--     the squares over to the bag: one square a slot, what each thing is worth under its picture
--     (its own model, Career/LootView), the empty slots dim. B again, or the page key, goes back.
--   • (KEYS_SELECT, 2026-12-16: a full square's key only marks it, and X takes the marked thing
--     out; a click or a tap on a square is as below.)
--   • A full square's key (1 to 0), or a click or a tap on it, takes that thing out of the bag
--     and into your hands ("Drive" { career = "BagTake", loot = index, name }), to be thrown
--     (right-click) or set down (the click): into the truck, one at a time. The rest move up a
--     square. Refused (the square blinks red, no words) with something in your hands already,
--     seated, hidden or down. The last thing out, the bar goes back to your items by itself.
--   • B is the flashlight's crank too (client/Controls: held). In a Career round a tap, let go
--     within Load.Tap, is the bag's; held longer it's the crank as ever, that much later.
--     Off a job, and with the switch off, B is the crank's alone.
--   • At base camp too (2026-12-16, Shared.CareerHaul's BASE_BAG, where the owner's words are): a
--     thing bagged there comes out of the bag the same way. With that switch off the squares give
--     nothing out off a job, as it was.
--   • A pad: d-pad right is the chip's press; with the bag up the bumpers step a mark along the
--     full squares and R2 takes the marked one. Touch: tap the chip, tap a square.
-- Inert unless Shared.CareerTruck.PHYSICAL.

local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CareerIcons = require(ReplicatedStorage.Shared.CareerIcons)
local Haul = require(ReplicatedStorage.Shared.CareerHaul)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Truck = require(ReplicatedStorage.Shared.CareerTruck)
local LootView = require(script.Parent.LootView)

local BagBar = {}

-- A square's key marks it; another key takes it out (2026-12-16, the owner: "when we have the b
-- to the bag, and we select an item with the 1-0, then it shouldnt drop them, but if we press
-- uhh, some key, it should drop it, like some generic key"). true: with the bag on the squares a
-- key 1 to 0 marks its square (gold, "X DROP" in its corner; the same key again unmarks it) and
-- nothing leaves the bag. X (DROP_KEY: the key that already drops the gear in your hands, client
-- Career/Inventory) takes the marked thing out into your hands, as the square's key used to, to
-- be set down or thrown; the mark stays on that square for the next thing. A click or a tap on
-- a square still takes it out at once, and a pad is as it was (the bumpers mark, R2 takes).
-- `false`: a square's key takes its thing out at once, as it was.
local KEYS_SELECT = true
local DROP_KEY = Enum.KeyCode.X
local DROP_ACTION = "CareerBagDrop"

local KEY = Enum.KeyCode.B
local PAD = Enum.KeyCode.DPadRight
local ACTION = "CareerBagKey"
local PRIORITY = 2400 -- (over client/Controls' crank, 2000; under the scooter's and the cars' keys)
local VALUE_COLOR = Color3.fromRGB(214, 188, 104) -- (the bag column's)

local player = Players.LocalPlayer
local gs = Net.gameState()
local ctx: any = nil
local raw: any = false -- the Bag attribute the squares were last made from
local squares: { { [string]: any } } = {}
local lastPick = 0
local press = { down = false, id = 0, cranking = false }

-- An amount as players read it: $1,000.
local function money(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-$" else "$") .. out
end

-- The bag's things as squares (made again only when the bag changes).
local function bag(): { { [string]: any } }
	local now = player:GetAttribute("Bag")
	if now ~= raw then
		raw = now
		squares = {}
		local ok, list = pcall(function()
			return if typeof(now) == "string" and now ~= "" then HttpService:JSONDecode(now) else {}
		end)
		for _, e in if ok and typeof(list) == "table" then list else {} do
			table.insert(squares, {
				name = money(tonumber(e.value) or 0),
				color = VALUE_COLOR,
				id = e.id,
				gear = e.gear,
				what = tostring(e.name or ""),
			})
		end
	end
	return squares
end

local function slots(): number
	return math.max(tonumber(player:GetAttribute("BagSize")) or Shared.bagSize(player), #bag())
end

-- The chip shows where the bag does (client Career/Bag): on a job, or while there's something in it.
local function shown(): boolean
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	return gs:GetAttribute("CareerPhase") == "Heist" or #bag() > 0
end

-- Can a thing come out of the bag into your hands just now? (The server checks the same.)
local function handsFree(): boolean
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local carry = script.Parent:FindFirstChild("Carry")
	local ok, holding = pcall(function()
		return carry ~= nil and (require(carry) :: any).isHolding()
	end)
	local phase = gs:GetAttribute("CareerPhase")
	return (phase == "Heist" or (Haul.BASE_BAG and phase == "Base"))
		and h ~= nil
		and h.Health > 0
		and h.SeatPart == nil
		and not (ok and holding)
		and player:GetAttribute("CarryingHeavy") ~= true
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("Ragdoll")
		and not player:GetAttribute("CareerDowned")
		and not player:GetAttribute("InCutscene")
end

local function pick(index: number)
	local sq = bag()[index]
	if not sq then
		return
	end
	if not handsFree() then
		ctx.Hotbar.sideBlink(index)
		return
	end
	lastPick = os.clock()
	if ctx.Audio then
		ctx.Audio.play("Click", { Volume = 0.35, PlaybackSpeed = 1.1 })
	end
	Net.Request:FireServer("Drive", { career = "BagTake", loot = index, name = sq.what })
end

-- Its picture in a square: the thing's own model (gear you picked back up: its hotbar icon).
local function draw(image: ImageLabel, sq: { [string]: any }?)
	local icon = if sq and sq.gear then CareerIcons.kit({ id = sq.gear }) else nil
	image.Image = icon or ""
	LootView.set(image, if sq and not sq.gear then sq.id else nil)
	local view = image:FindFirstChild("LootView")
	if view and view:IsA("GuiObject") then
		view.ZIndex = image.ZIndex
	end
end

-- B: a tap is the bag's, a hold is the crank's (client/Controls.windAction), Load.Tap later.
local function onKey(_, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if not shown() and not press.down then
		return Enum.ContextActionResult.Pass -- (no bag to show: the key's the crank's alone)
	end
	if input.KeyCode == PAD then
		if state == Enum.UserInputState.Begin then
			ctx.Hotbar.side()
		end
		return Enum.ContextActionResult.Sink
	end
	local wind = ctx.Controls and ctx.Controls.windAction
	if state == Enum.UserInputState.Begin then
		press.id += 1
		press.down, press.cranking = true, false
		local id = press.id
		task.delay(Truck.Load.Tap, function()
			if press.down and press.id == id and wind then
				press.cranking = true
				wind(ACTION, Enum.UserInputState.Begin)
			end
		end)
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		if press.cranking and wind then
			wind(ACTION, Enum.UserInputState.End)
		elseif press.down and state == Enum.UserInputState.End then
			ctx.Hotbar.side()
		end
		press.down, press.cranking = false, false
	end
	return Enum.ContextActionResult.Sink
end

function BagBar.init(ctx_: any)
	ctx = ctx_
	local Hotbar = ctx and ctx.Hotbar
	if not Truck.PHYSICAL or not Hotbar or typeof(Hotbar.setSide) ~= "function" then
		return
	end
	Hotbar.setSide({
		key = "B",
		title = "BAG",
		shown = shown,
		count = function(): string
			return string.format("%d/%d", #bag(), slots())
		end,
		squares = function(): ({ { [string]: any } }, number)
			return bag(), slots()
		end,
		draw = draw,
		pick = pick,
		select = KEYS_SELECT,
		markBadge = "X DROP",
	})
	if KEYS_SELECT then
		-- (over client Career/Inventory's X, which drops the gear in your hands: with a square
		-- marked the key is the bag's, and otherwise it goes by to that)
		ContextActionService:BindActionAtPriority(DROP_ACTION, function(_, state: Enum.UserInputState)
			local mark = if state == Enum.UserInputState.Begin then Hotbar.sideMark() else nil
			if not mark then
				return Enum.ContextActionResult.Pass
			end
			pick(mark)
			return Enum.ContextActionResult.Sink
		end, false, PRIORITY, DROP_KEY)
	end
	-- (a pad's Use with the bag up and a square marked: that one, after Carry's own say)
	Hotbar.addIntercept(function(repeated: boolean): boolean
		local mark = Hotbar.sideMark()
		if repeated or not mark then
			return false
		end
		pick(mark)
		return true
	end, 1.5)
	ContextActionService:BindActionAtPriority(ACTION, onKey, false, PRIORITY, KEY, PAD)
	-- The last thing out of the bag: back to the items.
	player:GetAttributeChangedSignal("Bag"):Connect(function()
		if #bag() == 0 and Hotbar.sideOn() and os.clock() - lastPick < 2 then
			Hotbar.side(false)
		end
	end)
	-- (a test's hand on it, the server's debug `career hotbarkey bag`: the chip's press)
	Net.Event.OnClientEvent:Connect(function(kind: string, a: any)
		if kind == "HotbarKey" and a == "bag" then
			Hotbar.side()
		end
	end)
end

return BagBar
