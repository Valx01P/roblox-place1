-- ModuleScript → Server.Nights.Career.Hacker
-- The Hacking perk (docs/CAREER.md, "Hacking"): stolen bank cards run for cash, a card skimmer, and
-- one ATM in town to crack. The numbers are Shared.Nights.Career.Hacking; your level is the
-- "Hacker" upgrade's (Upgrades.level: 1 runs debit cards, 2 gold too, 3 platinum and black).
--   • Cards are loot (Career/Loot: DebitCard, GoldCard, PlatinumCard, BlackCard; size S, a few
--     dollars at the crate as they are). Loot.spawnHeist leaves a few in the homes, the better ones
--     in the richer; start() tops a town up to MIN_CARDS by swapping a small thing in a home for one.
--   • Running one (the ATM's "Run a card", or the Skimmer anywhere): the best card in your bag your
--     level runs, Hacking.RunTime s at it. The card's out of the bag and its payout (± Spread) is
--     cash in its place (loot "Cash", "CashStack" from CASH_STACK up; sold at the crate like any
--     haul); a bag with no room after all drops it at your feet. Without the level: a quiet note.
--   • The ATM (about ATM_W × ATM_H × ATM_D studs, built here from parts: a brushed-steel cabinet on
--     a plinth, the screen under its hood, keypad, card reader with its green light, cash and
--     receipt slots, a lit header, a small lamp over it). Every heist it stands against the outside
--     wall of one of the town's stores (the gas station or the shop), beside the front door where
--     the wall's solid, facing out, on the ground: found by probing the wall (solid, flat, no glass
--     or door, level ground, room to stand at it). "Hack the ATM" (hold HackTime[level] s, once a
--     heist, quiet key beeps: Noise "Hack" radius BEEP_NOISE): it pays AtmCash[level] (± 10%) out
--     of its cash slot in 3 to 5 bundles onto the ground in front, it's empty after ("OUT OF
--     SERVICE": no card runs there any more), and a silent alarm calls the police to it AlarmDelay s
--     later (Cops.dispatch(pos, "alarm")).
--   • Its two prompts are tagged CareerHackPrompt (attribute Act = "Hack" | "Card"; the model's
--     attribute Hacked): client Career/Hacker shows each to whoever it's for, with the hold for
--     their level (none without it: E just says what it takes), and moves the hack to G while both
--     are up. The server checks everything again (the level, the card, the time held).
--   • The Skimmer (gear "Skimmer": bought once with Hacking 1+, saved). A perk (Shared's
--     SKIMMER_PERK, 2026-12-16, the owner: "i dont like having that as an item, instead that
--     should just be like a perk and if you have it unlocked you can crack credit cards"): it's
--     in your pocket, never in your hand. On a job, with a card in your bag that your level runs,
--     stand still for Hacking.SkimStill seconds (not STILL studs from where you stopped) and it
--     starts on the best one by itself: a faint chirp a beat (Noise "Beep" radius SKIM_NOISE),
--     Hacking.RunTime seconds. Moving off (MOVE_OFF), getting hurt, going down, sitting or hiding
--     stops it: the card stays, and it starts again the next time you stand still (HURT_WAIT
--     after a hit). Player attrs CareerSkimUntil / CareerSkimTime (the server time it's done,
--     and its length) drive the client's thin bar. No key and no prompt: nothing else that E
--     does is taken from it.
--     With SKIMMER_PERK off it's the tool it was (in the kit; hotbar CareerSkimmer): a click
--     runs a card where you stand, and putting it away stops it too.
--   Everything is dropped at 7 AM (clear), at a session's end (stop) and when the town's rebuilt.
--   Hacker.init(Game, out, ctx) · start(out) · clear() · stop() · rebuild(out) · onPlayerDied ·
--   onPlayerRespawned · debug(d): `career hacker [0-3]` · `career cards [town]` · `career atm
--   [here | reset | crack]` · `career skim [run | take | state]`

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Hacker = {}

local H = Shared.Hacking
local ITEM = "CareerSkimmer"
local GEAR = "Skimmer"
local PROMPT_TAG = "CareerHackPrompt"
local ATM_TAG = "CareerATM"
local REACH = 6 -- studs: the ATM's prompts
local MIN_CARDS = 2 -- a town has at least this many cards in its homes
local CASH_STACK = 600 -- a withdrawal this big comes as a stack of notes
local BEEP_NOISE = 14 -- studs: the ATM's keys, heard
local SKIM_NOISE = 7 -- the skimmer's chirp
local MOVE_OFF = 2.5 -- studs from where a skim started: it stops
local PERK = Shared.SkimmerPerk == true -- (the skimmer's in your pocket: run by standing still)
local STILL = 0.75 -- studs: stood this near one spot, you're standing still (the perk's start)
local STILL_RETRY = 1.5 -- s before a stand that had nothing to run is looked at again
local HURT_WAIT = 4 -- s after a hit stopped a card before the perk starts one again
local RANK_LINE = 120 -- s between "you'd need to know more", stood about with a card above your level
local TICK = 0.1
local QUIET = Color3.fromRGB(220, 212, 196)

-- The ATM's build (local: x across, y up from the ground, -z its front; the back on the wall).
local ATM_W, ATM_H, ATM_D = 2.2, 5.8, 2.0
local PLINTH_W = 2.5
local PLINTH_TOP = 0.35
local LAMP_TOP = 6.7 -- (the lamp over it: the top of what has to be clear)
local SLOT_Y = 2.55 -- the cash slot's height
local GAP = 0.02 -- off the wall
local PROBE_Y = { 0.8, 2.4, 4.0, 5.5, 6.4 } -- heights up the wall it must be solid at
local PROBE_X = { -1.0, 0, 1.0 } -- ...and across
-- The town's stores (house.kind) an ATM stands outside.
local STORES = { GasStation = true, TechShop = true, JewelryStore = true, Boutique = true, Bank = true }
-- A town short of cards (MIN_CARDS): the kind a house of that kind gets, by weight.
local TOP_UP: { [string]: { [string]: number } } = {
	Hood = { DebitCard = 1 },
	Home = { DebitCard = 0.6, GoldCard = 0.3, PlatinumCard = 0.1 },
	Apartment = { DebitCard = 0.6, GoldCard = 0.4 },
	Party = { DebitCard = 0.5, GoldCard = 0.5 },
	Rich = { GoldCard = 0.4, PlatinumCard = 0.35, BlackCard = 0.25 },
	Mansion = { GoldCard = 0.2, PlatinumCard = 0.4, BlackCard = 0.4 },
}

local STEEL = Color3.fromRGB(158, 162, 166)
local STEEL_DARK = Color3.fromRGB(126, 130, 135)
local TRIM = Color3.fromRGB(58, 60, 66)
local BLACK = Color3.fromRGB(14, 14, 16)
local SCREEN_BG = Color3.fromRGB(16, 34, 64)
local GREEN = Color3.fromRGB(70, 214, 112)
local AMBER = Color3.fromRGB(226, 168, 60)
local RED = Color3.fromRGB(150, 40, 36)

type Atm = {
	model: Model,
	frame: CFrame, -- on the ground, its front's middle line, LookVector out
	screen: BasePart,
	title: TextLabel,
	sub: TextLabel,
	light: BasePart,
	hackPrompt: ProximityPrompt,
	cardPrompt: ProximityPrompt,
	house: any?,
	hacked: boolean,
	paying: number, -- os.clock() till "TAKE YOUR CASH" shows
	token: number,
}
type Hold = { t: number, act: string, token: number, ended: number? }
type Run = {
	card: string,
	ends: number,
	at: Vector3,
	health: number,
	nextBeep: number,
	token: number,
}

local Game: any = nil
local ctx: any = nil
local atm: Atm? = nil
local folder: Folder? = nil
local runs: { [Player]: Run } = {}
-- (the perk: where each stopped and when, and when their stand's looked at next)
local stands: { [Player]: { at: Vector3, since: number, look: number } } = {}
local holds: { [Player]: Hold } = {}
local lastLine: { [Player]: { [string]: number } } = {}
local tickConn: RBXScriptConnection? = nil
local token = 0
local rng = Random.new()
local gs = Net.gameState()

-- Helpers -------------------------------------------------------------------------------------------

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

-- A quiet line at the bottom; `key`: not again within `gap` s.
local function notify(player: Player, text: string, key: string?, gap: number?)
	if key then
		local seen = lastLine[player]
		if not seen then
			seen = {}
			lastLine[player] = seen
		end
		local t = os.clock()
		if t - (seen[key] or -math.huge) < (gap or 4) then
			return
		end
		seen[key] = t
	end
	Net.Event:FireClient(player, "Notify", text, QUIET)
end

local function sfx(name: string, at: Vector3 | Instance, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function noise(at: Vector3, radius: number, kind: string, by: Player?)
	if Game and Game.Noise then
		pcall(Game.Noise.emit, at, radius, kind, by)
	end
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function humanoidOf(player: Player): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function lower(s: string): string
	return string.lower(s)
end

-- Your Hacking level (0-3): the upgrade's (Career/Upgrades), as saved.
local function level(player: Player): number
	local U = sibling("Upgrades")
	local lv = if U and typeof(U.level) == "function" then U.level(player, "Hacker") else Shared.hackerLevel(player)
	return math.clamp(math.floor(tonumber(lv) or 0), 0, #H.HackTime)
end

-- On your feet and free to work at something (`inst`: within reach of it from where you are).
local function able(player: Player, inst: Instance?): boolean
	local c = player.Character
	local h = humanoidOf(player)
	return player:GetAttribute("Status") == "Alive"
		and h ~= nil
		and h.Health > 0
		and h.SeatPart == nil
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("Ragdoll")
		and not player:GetAttribute("CareerDowned")
		and player:GetAttribute("CarryingHeavy") ~= true
		and (inst == nil or Seated.canReach(c, inst))
end

local function bagOf(player: Player): { any }
	local Storage = sibling("Storage")
	return if Storage and typeof(Storage.bagOf) == "function" then Storage.bagOf(player) else {}
end

-- What the rays and boxes skip: everyone, the loot, the ATM itself.
local function skipList(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local root = ctx and ctx.root
	local loot = root and root:FindFirstChild("CareerLoot")
	if loot then
		table.insert(list, loot)
	end
	if folder then
		table.insert(list, folder)
	end
	return list
end

-- The floor under `p` (from `up` over it to `down` under it), solid things only.
local function floorAt(p: Vector3, skip: { Instance }, up: number, down: number): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	return workspace:Raycast(p + Vector3.new(0, up, 0), Vector3.new(0, -(up + down), 0), params)
end

-- Where a thing put down at your feet goes: the floor just in front of you.
local function feetSpot(player: Player): CFrame?
	local r = rootOf(player)
	if not r then
		return nil
	end
	local look = flat(r.CFrame.LookVector)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local hit = floorAt(r.Position + look * 1.6, skipList(), 1, 10)
	local at = if hit then hit.Position else r.Position - Vector3.new(0, 3, 0)
	return CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
end

local function cashEntry(value: number): { [string]: any }
	return { id = if value >= CASH_STACK then "CashStack" else "Cash", name = "Cash", value = value, size = "S" }
end

local function payoutOf(card: any): number
	local v = card.payout * rng:NextNumber(1 - H.Spread, 1 + H.Spread)
	return math.max(10, math.floor(v / 10 + 0.5) * 10)
end

-- Running a card -----------------------------------------------------------------------------------

-- The card went through: out of the bag, its money in its place. `cardId` is the one picked when
-- it started (it has to still be in there). The amount, or nil.
local function withdraw(player: Player, cardId: string): number?
	local Storage = sibling("Storage")
	local card = Shared.CardById[cardId]
	if not Storage or not card or typeof(Storage.removeFromBag) ~= "function" then
		return nil
	end
	local index = nil
	for i, e in Storage.bagOf(player) do
		if e.id == cardId and e.gear == nil then
			index = i
			break
		end
	end
	if not index or not Storage.removeFromBag(player, index) then
		notify(player, "The card's not in your bag any more.")
		return nil
	end
	local amount = payoutOf(card)
	local cash = cashEntry(amount)
	if Storage.addToBag(player, cash) then
		notify(player, string.format("The %s goes through: %s.", lower(card.name), Config.money(amount)))
	else
		-- (no room after all) at your feet
		local at = feetSpot(player)
		local Loot = sibling("Loot")
		if at and Loot then
			pcall(Loot.spawnAt, cash, at, { heist = true })
		end
		notify(
			player,
			string.format(
				"The %s goes through: %s, at your feet. No room in the bag.",
				lower(card.name),
				Config.money(amount)
			)
		)
	end
	local r = rootOf(player)
	if r then
		sfx("CareerBagZip", r.Position, { Volume = 0.4, PlaybackSpeed = 1.08 })
	end
	return amount
end

local function stopRun(player: Player, why: string?)
	if not runs[player] then
		return
	end
	runs[player] = nil
	player:SetAttribute("CareerSkimUntil", nil)
	player:SetAttribute("CareerSkimTime", nil)
	if why then
		notify(player, why)
	end
end

-- The skimmer at work: the best card you can run, where you stand. (Its click; `own`: started by
-- itself, the perk's, so nothing's said about what there isn't to run.)
local function skim(player: Player, own: boolean?): boolean
	if not heist() then
		if gs:GetAttribute("Mode") == "Career" and not own then
			notify(player, "Save it for a job.", "offJob", 2.5) -- (at the base camp: no cards to run)
		end
		return false
	end
	if runs[player] then
		return false
	end
	local lv = level(player)
	if lv <= 0 then
		if not own then
			notify(player, "You'd need to know how to work one of these.", "skimNo", 6)
		end
		return false
	end
	local _, card, any = Shared.bestCard(bagOf(player), lv)
	if not card then
		if any then
			-- (the perk: said once in a while, standing about with a card you can't run yet)
			notify(player, "You'd need to know more about these to run it.", "cardRank", if own then RANK_LINE else 6)
		elseif not own then
			notify(player, "No card in your bag to run.", "noCard", 4)
		end
		return false
	end
	local r, h = rootOf(player), humanoidOf(player)
	if not r or not h or not able(player) then
		return false
	end
	runs[player] = {
		card = card.id,
		ends = os.clock() + H.RunTime,
		at = r.Position,
		health = h.Health,
		nextBeep = os.clock() + 0.3,
		token = token,
	}
	player:SetAttribute("CareerSkimUntil", workspace:GetServerTimeNow() + H.RunTime)
	player:SetAttribute("CareerSkimTime", H.RunTime)
	sfx("CareerKeyBeep", r, { Volume = 0.18, PlaybackSpeed = 1.5, RollOffMinDistance = 2, RollOffMaxDistance = 16 })
	if own then
		-- (the perk starts over each time you stop: its line not every time)
		notify(player, string.format("Running the %s: stand still.", lower(card.name)), "skimRun", 10)
	else
		notify(player, string.format("Running the %s...", lower(card.name)))
	end
	return true
end

local function runStep(t: number)
	for player, r in runs do
		if r.token ~= token or not heist() or not player.Parent then
			stopRun(player)
			continue
		end
		local root, h = rootOf(player), humanoidOf(player)
		if not root or not h or not able(player) then
			stopRun(player)
			continue
		end
		if flat(root.Position - r.at).Magnitude > MOVE_OFF then
			-- (the perk: you walk off whenever you like, and it starts again when you stop; no line)
			stopRun(player, if PERK then nil else "You moved off it. The card's still in your bag.")
			continue
		elseif h.Health < r.health - 0.5 then
			if PERK then
				-- (the perk starts again by itself: not straight away in a fight, and its line not
				-- every time)
				stopRun(player)
				notify(player, "You lose the read. The card's still in your bag.", "skimHurt", 20)
				stands[player] = { at = root.Position, since = t, look = t + HURT_WAIT }
			else
				stopRun(player, "You lose the read. The card's still in your bag.")
			end
			continue
		elseif not PERK and (not Game.Items or Game.Items.equipped(player) ~= ITEM) then
			stopRun(player, "You put the skimmer away.")
			continue
		end
		r.health = math.max(r.health, h.Health) -- (healing's fine; any hit stops it)
		if t >= r.nextBeep then
			r.nextBeep = t + rng:NextNumber(0.45, 0.65)
			sfx("CareerKeyBeep", root, {
				Volume = 0.14,
				PlaybackSpeed = rng:NextNumber(3.1, 3.4),
				RollOffMinDistance = 2,
				RollOffMaxDistance = 18,
			})
			noise(root.Position, SKIM_NOISE, "Beep", player)
		end
		if t >= r.ends then
			local id = r.card
			stopRun(player)
			withdraw(player, id)
		end
	end
end

-- The perk (Shared's SKIMMER_PERK): everyone with the skimmer who's stood still long enough has it
-- start on a card. A stand with nothing to run (or with you not free to) is looked at again
-- STILL_RETRY later; one that started a card is dropped (the run's, above), and the count starts
-- again once that card's done, for the next one.
local function standStep(t: number)
	if not heist() then
		if next(stands) ~= nil then
			table.clear(stands)
		end
		return
	end
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if not root or runs[player] or holds[player] or not Shared.brings(player, GEAR) then
			stands[player] = nil
			continue
		end
		local st = stands[player]
		if not st or flat(root.Position - st.at).Magnitude > STILL then
			stands[player] = { at = root.Position, since = t, look = t + H.SkimStill }
		elseif t >= st.look and not (able(player) and skim(player, true)) then
			st.look = t + STILL_RETRY
		end
	end
end

-- The ATM: its build ----------------------------------------------------------------------------------

local function piece(
	parent: Instance,
	frame: CFrame,
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material,
	props: { [string]: any }?
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	if props and props.Shape then
		p.Shape = props.Shape -- (first: a shape change resizes)
	end
	p.Size = size
	p.CFrame = frame * at
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	for k, v in props or {} do
		if k ~= "Shape" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local SOLID = { CanCollide = true, CanQuery = true, CastShadow = true }

local function label(parent: Instance, y: number, h: number, text: string, color: Color3, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.fromScale(0.5, y)
	l.Size = UDim2.fromScale(0.86, h)
	l.Font = font
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = text
	l.Parent = parent
	return l
end

-- A backlit face: a SurfaceGui on `part`'s front, lit from within (LightInfluence 0).
local function litFace(part: BasePart, bg: Color3, brightness: number, far: number): Frame
	local g = Instance.new("SurfaceGui")
	g.Name = "Face"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 140
	g.LightInfluence = 0
	g.Brightness = brightness
	g.MaxDistance = far
	g.Parent = part
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = bg
	f.BorderSizePixel = 0
	f.Parent = g
	return f
end

local function addPrompt(a: { [string]: any }, part: BasePart, act: string, text: string, hold: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = act .. "Prompt"
	p.ActionText = text
	p.ObjectText = "ATM"
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = hold
	p.MaxActivationDistance = REACH
	p.RequiresLineOfSight = false
	p:SetAttribute("Act", act)
	p.Parent = part
	CollectionService:AddTag(p, PROMPT_TAG)
	a[act] = p
	return p
end

-- The cabinet, its face and its lamp, at `frame` (on the ground, LookVector out). The parts
-- under the front, the prompts and the screen's labels.
local function buildModel(frame: CFrame): (Model, { [string]: any })
	local m = Instance.new("Model")
	m.Name = "ATM"
	local F = frame
	local parts: { [string]: any } = {}
	-- The plinth, a little into the ground (no gap under it on a slight slope).
	piece(
		m,
		F,
		"Plinth",
		Vector3.new(PLINTH_W, PLINTH_TOP + 0.4, ATM_D + 0.15),
		CFrame.new(0, (PLINTH_TOP - 0.4) / 2, -0.075),
		Color3.fromRGB(122, 120, 116),
		Enum.Material.Concrete,
		SOLID
	)
	-- The cabinet: back on the wall, front 0.3 shy of the fascia below.
	local bodyH = 5.4 - PLINTH_TOP
	local cabinet = piece(
		m,
		F,
		"Cabinet",
		Vector3.new(ATM_W, bodyH, 1.7),
		CFrame.new(0, PLINTH_TOP + bodyH / 2, 0.15),
		STEEL,
		Enum.Material.Metal,
		{ CanCollide = true, CanQuery = true, CastShadow = true, Reflectance = 0.06 }
	)
	m.PrimaryPart = cabinet
	for _, sx in { -1, 1 } do
		piece(
			m,
			F,
			"SidePanel",
			Vector3.new(0.04, 4.5, 1.4),
			CFrame.new(sx * (ATM_W / 2 + 0.02), 2.95, 0.2),
			Color3.fromRGB(92, 96, 102),
			Enum.Material.Metal
		)
		piece(
			m,
			F,
			"EdgeTrim",
			Vector3.new(0.1, bodyH, 0.08),
			CFrame.new(sx * (ATM_W / 2 - 0.05), PLINTH_TOP + bodyH / 2, -0.72),
			TRIM,
			Enum.Material.Metal
		)
	end
	-- The fascia (the safe's door) below the keypad: its seam, the lock, the kick plate.
	piece(
		m,
		F,
		"Fascia",
		Vector3.new(ATM_W, 2.55, 0.3),
		CFrame.new(0, PLINTH_TOP + 1.275, -0.85),
		STEEL_DARK,
		Enum.Material.Metal,
		{ CanCollide = true, CanQuery = true, CastShadow = true, Reflectance = 0.05 }
	)
	piece(m, F, "Seam", Vector3.new(ATM_W - 0.3, 0.03, 0.02), CFrame.new(0, 1.5, -1.005), TRIM, Enum.Material.Metal)
	piece(
		m,
		F,
		"LockPlate",
		Vector3.new(0.22, 0.32, 0.03),
		CFrame.new(0.72, 1.85, -1.01),
		Color3.fromRGB(44, 44, 48),
		Enum.Material.Metal
	)
	piece(
		m,
		F,
		"Keyhole",
		Vector3.new(0.05, 0.11, 0.02),
		CFrame.new(0.72, 1.86, -1.025),
		BLACK,
		Enum.Material.SmoothPlastic
	)
	piece(
		m,
		F,
		"KickPlate",
		Vector3.new(ATM_W, 0.24, 0.04),
		CFrame.new(0, PLINTH_TOP + 0.13, -1.015),
		Color3.fromRGB(30, 30, 32),
		Enum.Material.Rubber
	)
	-- The cash slot: a bezel, the dark mouth, its shutter.
	piece(
		m,
		F,
		"CashBezel",
		Vector3.new(1.0, 0.26, 0.07),
		CFrame.new(0, SLOT_Y, -1.03),
		Color3.fromRGB(46, 48, 52),
		Enum.Material.Metal
	)
	local slot = piece(
		m,
		F,
		"CashSlot",
		Vector3.new(0.84, 0.08, 0.02),
		CFrame.new(0, SLOT_Y, -1.07),
		BLACK,
		Enum.Material.SmoothPlastic
	)
	parts.slot = slot
	-- The keypad shelf, sloped toward you: twelve keys and four function keys.
	local shelfCf = CFrame.new(0, 3.02, -0.95) * CFrame.Angles(math.rad(-20), 0, 0)
	piece(
		m,
		F,
		"KeypadShelf",
		Vector3.new(1.9, 0.09, 0.52),
		shelfCf,
		Color3.fromRGB(62, 64, 70),
		Enum.Material.Metal,
		{ CanQuery = true }
	)
	for row = 0, 3 do
		for col = 0, 2 do
			piece(
				m,
				F,
				"Key",
				Vector3.new(0.17, 0.04, 0.09),
				shelfCf * CFrame.new(-0.62 + col * 0.22, 0.06, -0.17 + row * 0.115),
				Color3.fromRGB(196, 198, 202),
				Enum.Material.Metal
			)
		end
	end
	local fn = {
		Color3.fromRGB(150, 54, 48),
		Color3.fromRGB(178, 142, 56),
		Color3.fromRGB(60, 118, 72),
		Color3.fromRGB(150, 152, 156),
	}
	for row = 0, 3 do
		piece(
			m,
			F,
			"FunctionKey",
			Vector3.new(0.27, 0.04, 0.09),
			shelfCf * CFrame.new(0.2, 0.06, -0.17 + row * 0.115),
			fn[row + 1],
			Enum.Material.SmoothPlastic
		)
	end
	-- The screen: a bezel, the glass (its lit face), the privacy hood and its cheeks, a pinhole camera.
	piece(
		m,
		F,
		"Bezel",
		Vector3.new(1.45, 1.22, 0.06),
		CFrame.new(-0.22, 3.96, -0.73),
		Color3.fromRGB(18, 18, 20),
		Enum.Material.SmoothPlastic
	)
	local screen = piece(
		m,
		F,
		"Screen",
		Vector3.new(1.2, 0.95, 0.04),
		CFrame.new(-0.22, 3.97, -0.77),
		SCREEN_BG,
		Enum.Material.SmoothPlastic,
		{ CanQuery = true }
	)
	parts.screen = screen
	piece(
		m,
		F,
		"Hood",
		Vector3.new(1.62, 0.08, 0.48),
		CFrame.new(-0.22, 4.66, -0.94) * CFrame.Angles(math.rad(-8), 0, 0),
		TRIM,
		Enum.Material.Metal,
		{ CastShadow = true }
	)
	for _, sx in { -1, 1 } do
		piece(
			m,
			F,
			"HoodCheek",
			Vector3.new(0.07, 1.25, 0.44),
			CFrame.new(-0.22 + sx * 0.78, 4.02, -0.92),
			TRIM,
			Enum.Material.Metal
		)
	end
	piece(
		m,
		F,
		"Pinhole",
		Vector3.new(0.09, 0.09, 0.09),
		CFrame.new(-0.22, 4.59, -0.75),
		BLACK,
		Enum.Material.Glass,
		{ Shape = Enum.PartType.Ball, Reflectance = 0.3 }
	)
	-- The card reader (and its green light), the receipt slot over it.
	piece(
		m,
		F,
		"CardReader",
		Vector3.new(0.32, 0.4, 0.16),
		CFrame.new(0.84, 3.62, -0.78),
		Color3.fromRGB(40, 42, 46),
		Enum.Material.Metal
	)
	piece(
		m,
		F,
		"CardSlot",
		Vector3.new(0.24, 0.035, 0.02),
		CFrame.new(0.84, 3.68, -0.865),
		BLACK,
		Enum.Material.SmoothPlastic
	)
	parts.light = piece(
		m,
		F,
		"CardLight",
		Vector3.new(0.06, 0.06, 0.02),
		CFrame.new(0.84, 3.52, -0.865),
		GREEN,
		Enum.Material.Neon
	)
	piece(
		m,
		F,
		"ReceiptBezel",
		Vector3.new(0.32, 0.16, 0.1),
		CFrame.new(0.84, 4.25, -0.75),
		Color3.fromRGB(40, 42, 46),
		Enum.Material.Metal
	)
	piece(
		m,
		F,
		"ReceiptSlot",
		Vector3.new(0.24, 0.025, 0.02),
		CFrame.new(0.84, 4.25, -0.805),
		BLACK,
		Enum.Material.SmoothPlastic
	)
	-- The lit header across the top.
	piece(
		m,
		F,
		"Header",
		Vector3.new(ATM_W + 0.1, 0.6, ATM_D - 0.05),
		CFrame.new(0, ATM_H - 0.3, 0.025),
		Color3.fromRGB(34, 38, 46),
		Enum.Material.Metal,
		SOLID
	)
	local sign = piece(
		m,
		F,
		"HeaderSign",
		Vector3.new(ATM_W - 0.1, 0.42, 0.04),
		CFrame.new(0, ATM_H - 0.3, -0.97),
		Color3.fromRGB(24, 52, 88),
		Enum.Material.SmoothPlastic
	)
	piece(
		m,
		F,
		"HeaderGlow",
		Vector3.new(ATM_W - 0.1, 0.04, 0.04),
		CFrame.new(0, ATM_H - 0.62, -0.95),
		Color3.fromRGB(190, 212, 236),
		Enum.Material.Neon,
		{ Transparency = 0.35 }
	)
	-- The lamp over it, on the wall: a housing, its lens, a downlight.
	piece(
		m,
		F,
		"LampHousing",
		Vector3.new(0.9, 0.28, 0.6),
		CFrame.new(0, 6.45, 0.7),
		Color3.fromRGB(40, 42, 46),
		Enum.Material.Metal,
		SOLID
	)
	local lens = piece(
		m,
		F,
		"LampLens",
		Vector3.new(0.72, 0.04, 0.44),
		CFrame.new(0, 6.3, 0.68),
		Color3.fromRGB(255, 236, 204),
		Enum.Material.Neon,
		{ Transparency = 0.15 }
	)
	local lamp = Instance.new("SpotLight")
	lamp.Face = Enum.NormalId.Bottom
	lamp.Angle = 115
	lamp.Range = 14
	lamp.Brightness = 1.5
	lamp.Color = Color3.fromRGB(255, 228, 192)
	lamp.Shadows = false
	lamp.Parent = lens
	local glow = Instance.new("PointLight")
	glow.Range = 6
	glow.Brightness = 0.45
	glow.Color = Color3.fromRGB(120, 160, 224)
	glow.Shadows = false
	glow.Parent = screen
	-- The faces: the screen's words, the header's.
	local face = litFace(screen, SCREEN_BG, 0.85, 70)
	local rule = Instance.new("Frame")
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.fromScale(0.5, 0.6)
	rule.Size = UDim2.new(0.7, 0, 0, 2)
	rule.BackgroundColor3 = Color3.fromRGB(96, 132, 176)
	rule.BorderSizePixel = 0
	rule.Parent = face
	parts.title = label(face, 0.26, 0.28, "INSERT CARD", Color3.fromRGB(226, 234, 242), Enum.Font.GothamBold)
	parts.sub = label(face, 0.66, 0.13, "CASH · 24 HOURS", Color3.fromRGB(150, 178, 210), Enum.Font.Gotham)
	local head = litFace(sign, Color3.fromRGB(24, 52, 88), 1.1, 160)
	label(head, 0.1, 0.8, "ATM", Color3.fromRGB(236, 240, 246), Enum.Font.GothamBlack)
	m:SetAttribute("Hacked", false)
	CollectionService:AddTag(m, ATM_TAG)
	return m, parts
end

-- The ATM: where it goes -------------------------------------------------------------------------------

-- Something an ATM can stand against: solid, not a door (nor glass, unless `glass`).
local function wallish(inst: Instance, doors: { [Instance]: boolean }, glass: boolean): boolean
	if inst == workspace.Terrain or not inst:IsA("BasePart") then
		return false
	end
	if
		not glass
		and (
			inst.Transparency > 0.3
			or inst.Material == Enum.Material.Glass
			or CollectionService:HasTag(inst, "CareerWindow")
		)
	then
		return false
	end
	local x: Instance? = inst
	while x and x ~= workspace do
		if doors[x] then
			return false
		end
		x = x.Parent
	end
	return true
end

-- An ATM with its back to the outside face of a wall near `p` (a point on the wall's line, about
-- ground height), facing `out`: every probe on one flat face (glassless unless `glass`), the ground
-- under it level, nothing where it'd stand or over it, room in front to stand at it. Its frame on
-- the ground (LookVector `out`), and whether it's on terrain; nil if not.
local function tryWall(
	p: Vector3,
	out: Vector3,
	doors: { [Instance]: boolean },
	glass: boolean,
	skip: { Instance }
): (CFrame?, boolean)
	local along = out:Cross(Vector3.yAxis).Unit
	local g = floorAt(p + out * 1.6, skip, 4, 8)
	if not g then
		return nil, false
	end
	local y = g.Position.Y
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	local near, far = math.huge, -math.huge
	for _, hy in PROBE_Y do
		for _, sx in PROBE_X do
			local from = Vector3.new(p.X, y + hy, p.Z) + along * sx + out * 3
			local hit = workspace:Raycast(from, -out * 5.5, params)
			if not hit or hit.Normal:Dot(out) < 0.92 or not wallish(hit.Instance, doors, glass) then
				return nil, false
			end
			near = math.min(near, hit.Distance)
			far = math.max(far, hit.Distance)
		end
	end
	if far - near > 0.3 then
		return nil, false
	end
	local back = Vector3.new(p.X, y, p.Z) + out * (3 - near + GAP)
	local centre = back + out * (ATM_D / 2)
	-- Level ground under the whole plinth.
	local lo, hi, terrain = math.huge, -math.huge, false
	for _, c in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local q = centre + along * (c[1] * (PLINTH_W / 2 - 0.1)) + out * (c[2] * (ATM_D / 2 - 0.1))
		local hit = floorAt(Vector3.new(q.X, y, q.Z), skip, 2.5, 3)
		if not hit then
			return nil, false
		end
		lo, hi = math.min(lo, hit.Position.Y), math.max(hi, hit.Position.Y)
		terrain = terrain or hit.Instance == workspace.Terrain
	end
	if hi - lo > 0.45 then
		return nil, false
	end
	local base = Vector3.new(centre.X, hi, centre.Z)
	local cf = CFrame.lookAt(base, base + out)
	-- (its local -Z is out: the back, +Z, against the wall)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = skip
	local tall = LAMP_TOP - 0.25
	local body = cf * CFrame.new(0, 0.25 + tall / 2, 0.04)
	if #workspace:GetPartBoundsInBox(body, Vector3.new(PLINTH_W + 0.1, tall, ATM_D - 0.2), overlap) > 0 then
		return nil, false
	end
	overlap.RespectCanCollide = true
	local standAt = cf * CFrame.new(0, 0, -(ATM_D / 2 + 1.4))
	if #workspace:GetPartBoundsInBox(standAt * CFrame.new(0, 2.6, 0), Vector3.new(2.6, 4.4, 2.6), overlap) > 0 then
		return nil, false
	end
	local floor = floorAt(standAt.Position, skip, 1.5, 3)
	if not floor or floor.Position.Y < hi - 1.2 then
		return nil, false
	end
	return cf, terrain
end

type Spot = { cf: CFrame, weight: number, terrain: boolean, house: any, where: string }

local function frontDoorOf(house: any): Model?
	for _, d in house.doors or {} do
		if typeof(d) == "Instance" and d:IsA("Model") and d:GetAttribute("Kind") == "Front" then
			return d
		end
	end
	return nil
end

-- How far the building reaches from `origin` along `dir` (its inside boxes' corners).
local function reach(house: any, origin: Vector3, dir: Vector3): number?
	local best: number? = nil
	for _, box in house.inside or {} do
		if typeof(box) == "Instance" and box:IsA("BasePart") then
			local half = box.Size / 2
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local d = (box.CFrame * Vector3.new(sx * half.X, 0, sz * half.Z) - origin):Dot(dir)
					if best == nil or d > best then
						best = d
					end
				end
			end
		end
	end
	return best
end

-- The best spot at one store: beside its front door where the wall's solid (the nearest each
-- side), else further along the front, else down a side wall near the front, else (`glass`) backed
-- onto the storefront beside the door.
local function spotAt(house: any, glass: boolean, skip: { Instance }): Spot?
	local front = house.front
	local door = frontDoorOf(house)
	local leaf = door and (door.PrimaryPart or door:FindFirstChild("Leaf"))
	if typeof(front) ~= "CFrame" or not leaf or not leaf:IsA("BasePart") then
		return nil
	end
	local out = -flat(front.LookVector)
	if out.Magnitude < 0.5 then
		return nil
	end
	out = out.Unit
	if math.abs(flat(leaf.CFrame.LookVector).Unit:Dot(out)) < 0.95 then
		return nil -- (the door's not shut in its frame: no telling where the wall is)
	end
	local along = out:Cross(Vector3.yAxis).Unit
	local doors: { [Instance]: boolean } = {}
	for _, d in house.doors or {} do
		if typeof(d) == "Instance" then
			doors[d] = true
		end
	end
	local origin = leaf.Position - Vector3.new(0, leaf.Size.Y / 2, 0)
	local halfDoor = leaf.Size.X / 2 + 0.1
	-- Along the front, out from the door each way: the nearest good spot a side.
	local best: Spot? = nil
	local sides = if rng:NextNumber() < 0.5 then { 1, -1 } else { -1, 1 }
	for _, side in sides do
		local s = halfDoor + 1.3
		while s < halfDoor + 32 do
			local cf, terrain = tryWall(origin + along * side * s, out, doors, glass, skip)
			if cf then
				local beside = s - halfDoor <= 8
				local w = if glass then 0.2 elseif beside then 1 else 0.6
				if not best or w > best.weight then
					best = {
						cf = cf,
						weight = w,
						terrain = terrain,
						house = house,
						where = if beside then "beside the front door" else "along the front",
					}
				end
				break
			end
			s += 0.4
		end
	end
	if best or glass then
		return best
	end
	-- Down a side wall, near the front corner, facing off that side.
	for _, side in sides do
		local dir = along * side
		local wide = reach(house, origin, dir)
		if wide then
			local t = 1.4
			while t < 18 do
				local cf, terrain = tryWall(origin + dir * (wide + 0.4) - out * t, dir, doors, false, skip)
				if cf then
					return { cf = cf, weight = 0.45, terrain = terrain, house = house, where = "on the side wall" }
				end
				t += 0.5
			end
		end
	end
	return nil
end

-- This heist's spot: one of the town's stores, at random among those with room (the ones with a
-- solid wall beside the door likelier).
local function pickSpot(out: any): Spot?
	local stores = {}
	for _, h in (if out and typeof(out.Houses) == "table" then out.Houses else {}) :: { any } do
		if typeof(h) == "table" and STORES[h.kind] then
			table.insert(stores, h)
		end
	end
	local skip = skipList()
	for _, glass in { false, true } do
		local found: { Spot } = {}
		local total = 0
		for _, h in stores do
			local ok, s = pcall(spotAt, h, glass, skip)
			if ok and s then
				table.insert(found, s)
				total += s.weight
			elseif not ok then
				warn("[Career/Hacker] spot at " .. tostring(h.id) .. ": " .. tostring(s))
			end
		end
		if #found > 0 then
			local r = rng:NextNumber(0, total)
			for _, s in found do
				r -= s.weight
				if r <= 0 then
					return s
				end
			end
			return found[#found]
		end
	end
	return nil
end

-- The ATM: using it ----------------------------------------------------------------------------------

local function busy(a: Atm): boolean
	for _, h in holds do
		if h.token == a.token and not h.ended then
			return true
		end
	end
	return false
end

-- Its screen and its card light, from where it's at.
local function show(a: Atm)
	local title, sub, light = "INSERT CARD", "CASH · 24 HOURS", GREEN
	local t = os.clock()
	if a.paying > t then
		title, sub = "TAKE YOUR CASH", "THANK YOU"
	elseif a.hacked then
		title, sub, light = "OUT OF SERVICE", "SORRY FOR ANY INCONVENIENCE", RED
	elseif busy(a) then
		title, sub = "PLEASE WAIT", "PROCESSING"
		light = if math.floor(t * 4) % 2 == 0 then AMBER else BLACK
	end
	if a.title.Text ~= title then
		a.title.Text = title
	end
	if a.sub.Text ~= sub then
		a.sub.Text = sub
	end
	if a.light.Color ~= light then
		a.light.Color = light
	end
end

-- The keys going while someone holds a prompt: a quiet beep a beat (faster on the hack), heard
-- close by.
local function beeps(player: Player, rec: Hold, a: Atm, gap: number, radius: number)
	task.spawn(function()
		local n = 0
		while holds[player] == rec and not rec.ended and a.screen.Parent and n < 60 do
			n += 1
			sfx("CareerKeyBeep", a.screen, {
				Volume = 0.2,
				PlaybackSpeed = rng:NextNumber(2.6, 3.1),
				RollOffMinDistance = 2,
				RollOffMaxDistance = 22,
			})
			noise(a.screen.Position, radius, "Hack", player)
			task.wait(gap * rng:NextNumber(0.75, 1.25))
		end
	end)
end

local function near(player: Player, a: Atm): boolean
	local r = rootOf(player)
	return r ~= nil and (r.Position - a.screen.Position).Magnitude <= REACH + 4
end

-- A hold that's just finished (or still going): not one let go of a while back.
local function held(rec: Hold?, act: string, need: number): boolean
	local t = os.clock()
	return rec ~= nil
		and rec.act == act
		and rec.token == token
		and t - rec.t >= need * 0.8
		and (rec.ended == nil or t - rec.ended < 0.6)
end

-- `total` in `n` bundles, each a round ten.
local function split(total: number, n: number): { number }
	local weights, sum = {}, 0
	for i = 1, n do
		weights[i] = rng:NextNumber(0.7, 1.3)
		sum += weights[i]
	end
	local list, left = {}, total
	for i = 1, n - 1 do
		local v = math.max(10, math.floor(total * weights[i] / sum / 10 + 0.5) * 10)
		list[i] = v
		left -= v
	end
	list[n] = math.max(10, left)
	return list
end

-- One bundle out of the slot: it pops out and drops on the ground in front (Handling.knock), or
-- is put straight down there.
local function eject(a: Atm, value: number, i: number)
	local Loot = sibling("Loot")
	if not Loot then
		return
	end
	local mouth = a.frame * CFrame.new(rng:NextNumber(-0.25, 0.25), SLOT_Y - 0.12, -(ATM_D / 2 + 0.5))
	local yaw = CFrame.Angles(0, rng:NextNumber(-0.35, 0.35), 0)
	local ok, m = pcall(Loot.spawnAt, cashEntry(value), mouth * yaw, {
		heist = true,
		house = if a.house then a.house.id else nil,
	})
	if not ok or typeof(m) ~= "Instance" then
		return
	end
	local Handling = sibling("Handling")
	local vel = a.frame.LookVector * rng:NextNumber(5, 8)
		+ a.frame.RightVector * rng:NextNumber(-1.5, 1.5)
		+ Vector3.new(0, rng:NextNumber(2, 3.5), 0)
	local flung = false
	if Handling and typeof(Handling.knock) == "function" then
		local okK, r = pcall(Handling.knock, m, vel, nil)
		flung = okK and r == true
	end
	if not flung then
		local spot = a.frame * CFrame.new(rng:NextNumber(-0.8, 0.8), 0, -(ATM_D / 2 + 1.1 + i * 0.35))
		local hit = floorAt(spot.Position, skipList(), 2, 3)
		local at = if hit then hit.Position else spot.Position
		m:PivotTo(CFrame.new(at) * (spot - spot.Position) * yaw)
	end
end

-- Cracked: the payout, bundle by bundle, then empty; the police on their way in a while.
local function crack(a: Atm, player: Player?, lv: number)
	a.hacked = true
	a.model:SetAttribute("Hacked", true)
	local tok = a.token
	local total = math.floor(H.AtmCash[math.clamp(lv, 1, #H.AtmCash)] * rng:NextNumber(0.9, 1.1) / 10 + 0.5) * 10
	local bundles = split(total, rng:NextInteger(3, 5))
	local function live(): boolean
		return atm == a and a.token == tok and token == tok and a.model.Parent ~= nil
	end
	a.paying = os.clock() + 1e6
	task.spawn(function()
		task.wait(0.9)
		for i, v in bundles do
			if not live() then
				return
			end
			sfx("CareerCashFeed", a.screen, {
				Volume = 0.32,
				PlaybackSpeed = rng:NextNumber(1.6, 1.85),
				RollOffMinDistance = 3,
				RollOffMaxDistance = 30,
			})
			task.wait(0.35)
			if not live() then
				return
			end
			eject(a, v, i)
			task.wait(0.45)
		end
		if live() then
			a.paying = os.clock() + 5
		end
	end)
	if player then
		notify(player, string.format("It's paying out: %s.", Config.money(total)))
		task.delay(2.4, function()
			if live() and player.Parent then
				notify(player, "A relay ticks somewhere inside it. Don't hang about.")
			end
		end)
	end
	-- The silent alarm.
	task.delay(H.AlarmDelay, function()
		if not live() or not heist() then
			return
		end
		local Cops = sibling("Cops")
		if Cops and typeof(Cops.dispatch) == "function" then
			pcall(Cops.dispatch, a.frame.Position + a.frame.LookVector * 3, "alarm")
		end
	end)
end

local function onHack(a: Atm, player: Player)
	local rec = holds[player]
	holds[player] = nil
	if atm ~= a or a.token ~= token or not heist() or not able(player, a.screen) or not near(player, a) then
		return
	end
	if a.hacked then
		notify(player, "It's empty. Out of service.", "empty")
		return
	end
	local lv = level(player)
	if lv <= 0 then
		notify(player, "You'd need to know your way round one of these.", "hackNo", 6)
		return
	end
	if not held(rec, "Hack", H.HackTime[lv]) then
		return
	end
	crack(a, player, lv)
end

local function onCard(a: Atm, player: Player)
	local rec = holds[player]
	holds[player] = nil
	if atm ~= a or a.token ~= token or not heist() or not able(player, a.screen) or not near(player, a) then
		return
	end
	if a.hacked then
		notify(player, "It's empty. Out of service.", "empty")
		return
	end
	local lv = level(player)
	local _, card, any = Shared.bestCard(bagOf(player), lv)
	if not any then
		notify(player, "No card in your bag to run.", "noCard")
		return
	elseif not card then
		notify(player, "You'd need to know more about these to run it.", "cardRank", 6)
		return
	elseif not held(rec, "Card", H.RunTime) then
		return
	end
	if withdraw(player, card.id) then
		a.paying = os.clock() + 3.5
		sfx("CareerCashFeed", a.screen, {
			Volume = 0.28,
			PlaybackSpeed = 1.9,
			RollOffMinDistance = 3,
			RollOffMaxDistance = 26,
		})
	end
end

local function wire(a: Atm, prompt: ProximityPrompt, act: string)
	prompt.PromptButtonHoldBegan:Connect(function(player)
		if atm ~= a or not heist() then
			return
		end
		local rec: Hold = { t = os.clock(), act = act, token = a.token }
		holds[player] = rec
		local lv = level(player)
		if lv <= 0 then
			return
		end
		if act == "Hack" and not a.hacked then
			beeps(player, rec, a, 0.38, BEEP_NOISE)
		elseif act == "Card" and not a.hacked and Shared.bestCard(bagOf(player), lv) ~= nil then
			beeps(player, rec, a, 0.6, BEEP_NOISE * 0.6)
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		local rec = holds[player]
		if rec and rec.act == act and not rec.ended then
			rec.ended = os.clock()
		end
	end)
	prompt.Triggered:Connect(function(player)
		if act == "Hack" then
			onHack(a, player)
		else
			onCard(a, player)
		end
	end)
end

local function dropAtm()
	local a = atm
	atm = nil
	if a and a.model.Parent then
		a.model:Destroy()
	end
end

-- An ATM standing at `cf` (on the ground, facing LookVector).
local function placeAtm(cf: CFrame, house: any?, terrain: boolean?): Atm?
	dropAtm()
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "CareerATM"
		f.Parent = (ctx and ctx.root) or workspace
		folder = f
	end
	local model, parts = buildModel(cf)
	local a: Atm = {
		model = model,
		frame = cf,
		screen = parts.screen,
		title = parts.title,
		sub = parts.sub,
		light = parts.light,
		hackPrompt = nil :: any,
		cardPrompt = nil :: any,
		house = house,
		hacked = false,
		paying = 0,
		token = token,
	}
	local prompts: { [string]: any } = {}
	a.hackPrompt = addPrompt(prompts, parts.screen, "Hack", "Hack the ATM", H.HackTime[2] or 8)
	a.cardPrompt = addPrompt(prompts, parts.screen, "Card", "Run a card", H.RunTime)
	if house then
		model:SetAttribute("HouseId", house.id)
	end
	model.Parent = folder
	wire(a, a.hackPrompt, "Hack")
	wire(a, a.cardPrompt, "Card")
	if terrain then
		local Base = sibling("Base")
		if Base and typeof(Base.bareUnder) == "function" then
			pcall(Base.bareUnder, model, 1) -- (no grass up through the plinth)
		end
	end
	atm = a
	return a
end

-- The cards in the town ---------------------------------------------------------------------------------

-- The heist's loot folder (Career/Loot's: root/CareerLoot/Heist).
local function heistLoot(): Instance?
	local top = ctx and ctx.root and ctx.root:FindFirstChild("CareerLoot")
	return top and top:FindFirstChild("Heist")
end

-- This heist's loot models (in the town, not the base camp's).
local function heistModels(): { Model }
	local f = heistLoot()
	local list = {}
	for _, m in CollectionService:GetTagged("CareerLoot") do
		if m:IsA("Model") and (f == nil or m:IsDescendantOf(f)) then
			table.insert(list, m)
		end
	end
	return list
end

-- Every card lying about this heist.
local function townCards(): { Model }
	local list = {}
	for _, m in heistModels() do
		if Shared.CardById[m:GetAttribute("LootId")] and m:GetAttribute("GearId") == nil then
			table.insert(list, m)
		end
	end
	return list
end

local function pickWeighted(t: { [string]: number }): string?
	local total = 0
	for _, w in t do
		total += w
	end
	local r = rng:NextNumber(0, total)
	local last = nil
	for id, w in t do
		last = id
		r -= w
		if r <= 0 then
			return id
		end
	end
	return last
end

-- A town short of cards gets some: a small thing in a home swapped for one (the kind by the home).
local function topUp(out: any): number
	local Loot = sibling("Loot")
	if not Loot or typeof(Loot.spawnAt) ~= "function" then
		return 0
	end
	local want = MIN_CARDS - #townCards()
	if want <= 0 then
		return 0
	end
	local byHouse: { [string]: any } = {}
	local homes = {}
	for _, h in (if out and typeof(out.Houses) == "table" then out.Houses else {}) :: { any } do
		if typeof(h) == "table" and TOP_UP[h.kind or "Home"] and h.id ~= nil then
			byHouse[tostring(h.id)] = h
			table.insert(homes, h)
		end
	end
	-- The small things in those homes, by home.
	-- (ordinary catalogue things only: nobody else's special piece)
	local small: { [string]: { Model } } = {}
	for _, m in heistModels() do
		local hid = m:GetAttribute("House")
		local id = m:GetAttribute("LootId")
		local kind = if typeof(id) == "string" then Loot.kind(id) else nil
		if
			hid ~= nil
			and byHouse[tostring(hid)]
			and kind ~= nil
			and kind.size == "S"
			and (kind.weight or 0) > 0
			and m:GetAttribute("GearId") == nil
			and m:GetAttribute("HeldBy") == nil
			and not Shared.CardById[id]
		then
			local k = tostring(hid)
			small[k] = small[k] or {}
			table.insert(small[k], m)
		end
	end
	for i = #homes, 2, -1 do
		local j = rng:NextInteger(1, i)
		homes[i], homes[j] = homes[j], homes[i]
	end
	local made = 0
	for _, h in homes do
		if made >= want then
			break
		end
		local list = small[tostring(h.id)]
		if list and #list > 0 then
			local old = list[rng:NextInteger(1, #list)]
			local id = pickWeighted(TOP_UP[h.kind or "Home"])
			if id and old.Parent then
				local cf = old:GetPivot()
				old:Destroy()
				local ok = pcall(Loot.spawnAt, id, cf, { heist = true, house = h.id })
				if ok then
					made += 1
				end
			end
		end
	end
	return made
end

-- Lifecycle ------------------------------------------------------------------------------------------

local function wipe()
	token += 1
	for p in runs do
		stopRun(p)
	end
	table.clear(runs)
	table.clear(holds)
	table.clear(stands)
	dropAtm()
	if folder then
		folder:Destroy()
		folder = nil
	end
end

local function step()
	local t = os.clock()
	if next(runs) ~= nil then
		runStep(t)
	end
	if PERK then
		standStep(t)
	end
	local a = atm
	if a and a.model.Parent then
		show(a)
	end
end

function Hacker.init(game_: any, _out: any?, ctx_: any?)
	Game = game_
	ctx = ctx_
	if tickConn then
		return
	end
	local acc = 0
	tickConn = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < TICK then
			return
		end
		acc = 0
		if next(runs) == nil and not atm and not (PERK and heist()) then
			return
		end
		local ok, err = pcall(step)
		if not ok then
			warn("[Career/Hacker] step:", err)
		end
	end)
	-- (Shared's SKIMMER_PERK: nothing's held and nothing's clicked. Off: the tool, and its prop.)
	local items = if PERK then nil else Game.Items
	if items and items.registerUse then
		items.registerUse(ITEM, function(player: Player, _look: Vector3)
			skim(player)
		end)
	end
	if items and items.registerProp and items.prop then
		-- A palm-sized card reader, held up in front of you: the slot on top, a small screen and keys.
		items.registerProp(ITEM, function(character: Model, hand: BasePart, isR6: boolean)
			local grip = if isR6 then CFrame.new(0, -1.0, -0.2) else CFrame.new(0, -0.3, -0.2)
			local _, bit = items.prop(character, ITEM, hand, grip * CFrame.Angles(0, math.rad(90), 0))
			local shell = Color3.fromRGB(34, 35, 38)
			bit("Body", Vector3.new(0.16, 0.72, 0.44), CFrame.new(), shell, Enum.Material.SmoothPlastic)
			bit(
				"Slot",
				Vector3.new(0.05, 0.05, 0.34),
				CFrame.new(0, 0.36, 0),
				Color3.fromRGB(10, 10, 12),
				Enum.Material.SmoothPlastic
			)
			bit(
				"Screen",
				Vector3.new(0.02, 0.2, 0.32),
				CFrame.new(0.085, 0.16, 0),
				Color3.fromRGB(70, 120, 92),
				Enum.Material.Glass
			)
			bit("Led", Vector3.new(0.02, 0.04, 0.04), CFrame.new(0.085, 0.3, 0.15), GREEN, Enum.Material.Neon)
			for row = 0, 2 do
				bit(
					"Keys",
					Vector3.new(0.02, 0.06, 0.28),
					CFrame.new(0.085, -0.06 - row * 0.1, 0),
					Color3.fromRGB(120, 122, 128),
					Enum.Material.SmoothPlastic
				)
			end
			bit(
				"Grip",
				Vector3.new(0.17, 0.16, 0.45),
				CFrame.new(0, -0.3, 0),
				Color3.fromRGB(24, 24, 26),
				Enum.Material.Rubber
			)
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		runs[p] = nil
		holds[p] = nil
		lastLine[p] = nil
	end)
end

function Hacker.start(out: any?)
	wipe()
	local o = out or (ctx and ctx.out)
	local ok, err = pcall(function()
		local n = topUp(o)
		local cards = #townCards()
		local spot = pickSpot(o)
		if spot then
			placeAtm(spot.cf, spot.house, spot.terrain)
			print(
				string.format(
					"[Career/Hacker] the ATM: %s, %s · %d cards in town (%d swapped in)",
					tostring(spot.house and spot.house.name or spot.house and spot.house.id or "?"),
					spot.where,
					cards,
					n
				)
			)
		else
			warn(string.format("[Career/Hacker] no spot for an ATM at any store tonight · %d cards in town", cards))
		end
	end)
	if not ok then
		warn("[Career/Hacker] start:", err)
	end
end

function Hacker.clear()
	wipe()
end

function Hacker.stop()
	wipe()
end

function Hacker.rebuild(_out: any?)
	wipe() -- (the next heist's start finds a spot in the new town)
end

function Hacker.onPlayerDied(player: Player, _pos: any?)
	stopRun(player)
	holds[player] = nil
end

function Hacker.onPlayerRespawned(player: Player)
	stopRun(player)
	holds[player] = nil
end

-- Others: is the town's ATM there, and has it been cracked.
function Hacker.atm(): (Model?, boolean)
	local a = atm
	if a and a.model.Parent then
		return a.model, a.hacked
	end
	return nil, false
end

-- Studio ------------------------------------------------------------------------------------------------

function Hacker.debug(d: { [string]: any })
	-- career hacker [0-3]: the Hacking level (as bought: it's saved with the rest).
	d.hacker = function(player: Player, arg: any): string
		local n = tonumber(arg)
		if n then
			n = math.clamp(math.floor(n), 0, #H.HackTime)
			if Game and Game.Data and typeof(Game.Data.setCareerLevel) == "function" then
				Game.Data.setCareerLevel(player, "Hacker", n)
			else
				player:SetAttribute(Shared.upgradeAttr("Hacker"), if n > 0 then n else nil)
			end
		end
		local lv = level(player)
		return string.format(
			"Hacking %d · runs %s · ATM hold %s s",
			lv,
			if lv >= 3 then "every card" elseif lv == 2 then "debit, gold" elseif lv == 1 then "debit" else "nothing",
			if lv > 0 then tostring(H.HackTime[lv]) else "-"
		)
	end
	-- career cards: one of each in your bag · career cards town: where the town's are.
	d.cards = function(player: Player, arg: any): string
		if string.lower(tostring(arg or "")) == "town" then
			local rows, count = {}, {}
			for _, m in townCards() do
				local id = tostring(m:GetAttribute("LootId"))
				count[id] = (count[id] or 0) + 1
				table.insert(rows, string.format("%s at %s", m.Name, tostring(m:GetAttribute("House") or "?")))
			end
			local sums = {}
			for _, c in H.Cards do
				table.insert(sums, string.format("%s %d", c.id, count[c.id] or 0))
			end
			return string.format("%d cards · %s\n%s", #rows, table.concat(sums, ", "), table.concat(rows, " | "))
		end
		local Loot, Storage = sibling("Loot"), sibling("Storage")
		if not Loot or not Storage then
			return "no Loot / Storage"
		end
		local got = {}
		for _, c in H.Cards do
			local kind = Loot.kind(c.id)
			if kind then
				local e = Loot.entryFor(kind)
				if not Storage.addToBag(player, e) then
					table.insert(got, "(bag full)")
					break
				end
				table.insert(got, string.format("%s %s", e.name, Config.money(e.value)))
			end
		end
		return "in your bag: " .. table.concat(got, ", ")
	end
	-- career atm: where it is · here: one in front of you · reset: full again · crack: paid out now.
	d.atm = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		local r = rootOf(player)
		if what == "here" then
			if not r then
				return "no character"
			end
			local look = flat(r.CFrame.LookVector)
			look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
			local hit = floorAt(r.Position + look * 6, skipList(), 3, 10)
			if not hit then
				return "no ground there"
			end
			local base = hit.Position
			local cf = CFrame.lookAt(base, base - look)
			placeAtm(cf, nil, hit.Instance == workspace.Terrain)
			return "an ATM in front of you, facing you"
		end
		local a = atm
		if not a or not a.model.Parent then
			return "no ATM tonight (career phase Heist starts one; or `career atm here`)"
		end
		if what == "reset" then
			a.hacked = false
			a.paying = 0
			a.model:SetAttribute("Hacked", false)
			return "the ATM's full again"
		elseif what == "crack" then
			if a.hacked then
				return "already cracked (career atm reset)"
			end
			crack(a, player, math.max(1, level(player)))
			return "cracked: paying out, the police in " .. H.AlarmDelay .. " s"
		end
		local p = a.frame.Position
		return string.format(
			"ATM at %s (%.0f, %.0f, %.0f)%s · %s",
			if a.house then tostring(a.house.name or a.house.id) else "your spot",
			p.X,
			p.Y,
			p.Z,
			if r then string.format(", %.0f studs from you", (r.Position - p).Magnitude) else "",
			if a.hacked then "cracked" else "full"
		)
	end
	-- career skim: the skimmer's yours (the perk: in your pocket; the tool: brought and in hand) ·
	-- run: a card now · take: it's gone · state: what it is in this build, whether it's yours,
	-- what it would run, how long you've stood still and what it's doing.
	d.skim = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		if what == "take" then
			stopRun(player)
			player:SetAttribute(Shared.toolAttr(GEAR), nil)
			player:SetAttribute(Shared.kitAttr(GEAR), nil)
			return "skimmer taken"
		elseif what == "run" then
			if not heist() then
				return "not on a heist (career phase Heist first)"
			end
			return if skim(player) then "running a card (" .. H.RunTime .. " s: stand still)" else "nothing to run"
		elseif what == "state" then
			local lv = level(player)
			local _, card, any = Shared.bestCard(bagOf(player), lv)
			local st, r = stands[player], runs[player]
			return string.format(
				"SKIMMER_PERK %s (%s) · owned %s · on you %s · Hacking %d · in the bag: %s · %s",
				tostring(PERK),
				if PERK
					then string.format("in your pocket: starts after %.1f s stood still", H.SkimStill)
					else "the hotbar tool: a click",
				tostring(Shared.owns(player, GEAR)),
				tostring(Shared.brings(player, GEAR)),
				lv,
				if card
					then "a " .. lower(card.name) .. " to run"
					elseif any then "a card above your level"
					else "no card",
				if r
					then string.format("running the %s, %.1f s left", r.card, r.ends - os.clock())
					elseif not heist() then "not on a job"
					elseif st then string.format(
						"stood still %.1f s, looked at again in %.1f s",
						os.clock() - st.since,
						math.max(st.look - os.clock(), 0)
					)
					else "not standing (or nothing of yours to stand for)"
			)
		end
		if Game and Game.CareerGear then
			Game.CareerGear.give(player, GEAR)
		else
			Shared.give(player, GEAR)
		end
		if PERK then
			return "the skimmer's yours: in your pocket (stand still with a card in your bag on a job)"
		end
		player:SetAttribute(Shared.kitAttr(GEAR), true)
		if Game and Game.Items then
			pcall(Game.Items.equip, player, ITEM)
		end
		return "the skimmer's yours (brought): in hand if you're in a round"
	end
end

return Hacker
