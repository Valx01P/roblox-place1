-- ModuleScript → ServerScriptService.Server.Gun
-- The guns (Config.Guns: a pistol and a rifle): each bought once (the buy confirm, client
-- UI/Confirm, from its hotbar square) and yours for good, both fed from one pocket of rounds found
-- in the nights' containers (Search's `{ ammo = n }` loot, dealt by Gun.scatter), dropped by
-- creatures you kill (Minions' `drops`, in a Gun.ammoBox), or bought when the pistol clicks empty.
--   Clicking with one out: client/Gun sends the camera's look and origin through "Use"
--   (Items.use → Gun.use). Everything is checked here: owned, a round left, the cooldown, able
--   to act. Then one round is spent and the shot is cast from the head along the look.
--   A minion takes Damage (HeadDamage on its Head) through Minions.damage (with { source = "Gun" },
--   so a kind can take a bullet differently: a grinner may bolt). Seized by one (Minions'
--   finisher) you can still shoot, from the kill cam, and a hit breaks it off. A friend (same place
--   as you, as with the bat) is knocked flat from afar, no harm done. A bystander goes down as if
--   bonked (unless its night says otherwise: Bystanders' onShot). The teacher can't be hurt or
--   killed, but a hit makes him flinch and come for you, and hits close together (each gun's
--   StunHit; two pistol rounds within a few seconds) stun him: he reels back, dazed, long enough
--   to get away, then goes to look where the shots came from.
--   He can't be stunned again for a while after (Config.Monster.Stun, Monster's shot). Keep
--   putting rounds in him (six pistol hits in half a minute, Config.Monster.Down) and he goes
--   DOWN: he falls and lies there for 30 s, then gets up and goes looking. Shoot him
--   while he has a friend in his grip and they tear free. The shooter hears about it in one
--   quiet line ("He's reeling. Run.").
--   Every shot in a night is heard a long way off (Noise): that's the price.
-- One "GunFx" event tells every client what happened; client/Gun draws and plays it (a round
-- that struck the world carries the part it struck: a bullet hole there, on each client).
-- How fast: each click is held to Config.serverGap (the gun's Cooldown less a little slack);
-- client UI/Hotbar repeats it while the button is held (Config.holdGap). The gun light's
-- low setting is Gun.setLight ("GunLight").
-- The fire guns (Config.Guns .Flame; two items since 2026-12-13) go through the same checks, then
-- server/Flame takes it instead of a bullet: the napalm launcher (.Lob) lobs a glob (Flame.lob: it
-- flies it and resolves where it bursts), the flamethrower sprays a tick of its stream (Flame.fire).
-- The minigun (.SpinUp, Career only): held down it winds up first, SpinUp seconds with no rounds
-- ("GunSpin" lets everyone else hear it), then each tick fires .Pellets rounds, each up to .Spread
-- degrees off the look, from its own belt (.AmmoAttr, at most .Belt: Gun.fillBelts fills it, and
-- Career/Arms does at every job's start). One "GunBurst" a tick carries where every round went.
-- Heard every .NoiseGap seconds while it fires, not every tick. Same hits as the pistol's.
-- The fire staff (.Bolt, Career only): the same checks, then Gun.bolt (Career/Arms) flies its bolt.
-- Cars (a "FreeCar" model's Hull) take rounds too: FreeCar.weaponHit, the gun's Damage ×
-- Vehicles.Wreck.GunMult (FreeCar blows one past its hp; a dead engine at the first hit).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the brawl's clone ring: a wearer's clones fire too)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Flame = require(script.Parent.Flame)
local Harm = require(script.Parent.Harm) -- (whose round lands on a player: friendly fire)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: rounds carried, reload, pace, Multishot)

local Gun = {}

local Game
local BRASS = Color3.fromRGB(230, 200, 140)
local WARN = Color3.fromRGB(255, 160, 160)
local QUIET = Color3.fromRGB(232, 224, 210) -- (the HUD's own off-white: what a shot did to him)
-- The client holds clicks to the gun's Cooldown; network jitter can bunch two of them up a little
-- (Config.serverGap: the Cooldown less Config.UseSlack, the same for the bat and the axe in Items).
local nextShot: { [Player]: number } = {}
local nextBuy: { [Player]: number } = {}
local nextNoise: { [Player]: number } = {} -- (a burst gun: heard every NoiseGap, not every tick)
local placed: { any } = {} -- this round's boxes of rounds (debug: Gun.where)
-- (Studio only, for Gun.rates: when each player's last uses were let through, and of what.)
local STUDIO = RunService:IsStudio()
local USES_KEPT = 10 -- seconds
local uses: { [Player]: { { t: number, id: string } } } = {}

local function notify(player: Player, text: string, color: Color3?)
	Net.Event:FireClient(player, "Notify", text, color or BRASS)
end

-- The server let a use of `id` through (a gun's click here; a swing, from "Swings": Gun.init).
local function noteUse(player: Player, id: string)
	if not STUDIO then
		return
	end
	local list = uses[player]
	if not list then
		list = {}
		uses[player] = list
	end
	local t = os.clock()
	while list[1] and t - list[1].t > USES_KEPT do
		table.remove(list, 1)
	end
	table.insert(list, { t = t, id = id })
end

-- FreeCar (server/Vehicles/FreeCar), looked up the first time a round hits a car.
local freeCarMod: any = nil
local function freeCar(): any
	if freeCarMod == nil then
		local ok, fc = pcall(function()
			return require(script.Parent.Vehicles.FreeCar) :: any
		end)
		freeCarMod = if ok and typeof(fc) == "table" then fc else false
	end
	return if freeCarMod then freeCarMod else nil
end

-- Rounds ------------------------------------------------------------------------------------------
-- The pistol feeds from the pocket (Data.ammo); a belt-fed gun (Config.Guns .AmmoAttr: the
-- minigun) from its own belt, a player attribute of at most .Belt rounds. Not saved: full again
-- at every Career job's start (Career/Arms), when it's bought, and the first time it's wanted.
-- Shared.Economy's AMMO (2026-12-14): every gun but the pistol counts its own rounds that way (a
-- row without an AmmoAttr is given "Rounds_<Id>"), none of them is filled at a job's start
-- (Gun.restock), a box bought at the store goes in through Gun.addRounds, and server/Data saves
-- what's left (the record's Career.Rounds). Still full when it's bought and the first time it's
-- wanted: a gun owned since before the rounds were counted starts full.

-- Every belt-fed gun of `player`'s (just `id`, if given) full again.
-- (A row's Loaded: what it's bought with when that isn't all it carries, Career's orbital strike
-- and its beacons. That many at the least, and never more for nothing.)
function Gun.fillBelts(player: Player, id: string?)
	for _, gun in Config.Gear do
		if gun.AmmoAttr and (id == nil or gun.Id == id) and Game.Data.ownsGear(player, gun.Id) then
			-- (Shared.CareerPerks' Ammo: all it carries in these hands.)
			local full = if gun.Belt then Perks.rounds(player, gun.Belt) else gun.Rounds or 0
			if typeof(gun.Loaded) == "number" then
				local have = player:GetAttribute(gun.AmmoAttr)
				full = math.max(gun.Loaded, if typeof(have) == "number" then have else 0)
			end
			player:SetAttribute(gun.AmmoAttr, full)
		end
	end
end

local function roundsOf(player: Player, gun): number
	if not gun.AmmoAttr then
		return Game.Data.ammo(player)
	end
	local v = player:GetAttribute(gun.AmmoAttr)
	if v == nil and Game.Data.ownsGear(player, gun.Id) then
		Gun.fillBelts(player, gun.Id) -- (never handed one yet: a full belt)
		v = player:GetAttribute(gun.AmmoAttr)
	end
	return if typeof(v) == "number" then v else 0
end

local function setRounds(player: Player, gun, n: number)
	if gun.AmmoAttr then
		-- (At most its Belt, and Shared.CareerPerks' Ammo over that: "Deep pockets".)
		player:SetAttribute(gun.AmmoAttr, math.clamp(math.floor(n), 0, Perks.rounds(player, gun.Belt or math.huge)))
	else
		Game.Data.setAmmo(player, n)
	end
end

-- (Career/Upgrades: a box bought at the store.) `n` more rounds for gun `id`, as many as it
-- carries at the most; returns how many went in.
function Gun.addRounds(player: Player, id: string, n: number): number
	local gun = Config.Guns[id]
	if not gun then
		return 0
	end
	local before = roundsOf(player, gun)
	setRounds(player, gun, before + n)
	return roundsOf(player, gun) - before
end

-- The truck's reserve (Shared.Economy's BULK_ROUNDS, 2026-12-15; Config.bulkRounds) ----------------
-- What's bought at the store goes to a count for each gun kept with the truck (the player
-- attribute Config.reserveAttr, nil when there's none; server/Data saves it as the record's
-- Career.Reserve). The gun carries what it always did (its Cap: what the hotbar counts), and is
-- filled from the reserve by itself wherever the truck is (Gun.topUp):
--   the lobby (the depot, the trucks beside you) and base camp: all the while. A round fired
--     there is made up from the reserve at once, an order's rounds go straight on into the gun,
--     and a record's are in it as soon as it's read
--   a job's start (Gun.restock, Career/Arms), before the magazine nobody starts without
--   the truck's computer out on a job: on sitting down at it, and when an order lands there
-- Never out in town away from the computer, and never in a town brawl (the kit there is lent and
-- put back as it was: server Career/Brawl, Data.hold). Gun.init watches for each of them.

-- Is `player` where the truck's reserve reaches them? `riding`: they are by what's going on (a
-- job's start, 7 AM: everyone's in the truck), wherever the phase says they stand.
local function withTruck(player: Player, riding: boolean?): boolean
	if player:GetAttribute("Brawl") == true or Game.Data.held(player) then
		return false
	elseif riding or not CareerShared.inRound(player) then
		return true -- (the lobby)
	end
	return Net.gameState():GetAttribute("CareerPhase") == "Base" or CareerShared.atStore(player)
end

-- Each gun of `player`'s (just `id`, if given) filled from the truck's reserve, as far as it
-- reaches, if the truck's where they are (`riding`: withTruck's). Returns how many rounds moved.
-- (One fill at a time for a player: what it changes is what Gun.init's watch listens for, and a
-- fill begun from inside another would count the same rounds twice.)
local topping: { [Player]: boolean } = {}
local function fromTruck(player: Player, id: string?): number
	local moved = 0
	for _, gun in Config.Gear do
		if (id == nil or gun.Id == id) and typeof(gun.Cap) == "number" and Game.Data.ownsGear(player, gun.Id) then
			local stock = Config.reserve(player, gun)
			local have = roundsOf(player, gun)
			local n = math.min(stock, (Config.carries(player, gun) or gun.Cap) - have)
			if n > 0 then
				setRounds(player, gun, have + n)
				n = roundsOf(player, gun) - have -- (what went in)
				player:SetAttribute(Config.reserveAttr(gun), if stock - n > 0 then stock - n else nil)
				moved += n
			end
		end
	end
	return moved
end

function Gun.topUp(player: Player, id: string?, riding: boolean?): number
	if topping[player] or not Config.bulkRounds() or not withTruck(player, riding) then
		return 0
	end
	topping[player] = true
	local ok, moved = pcall(fromTruck, player, id)
	topping[player] = nil
	if not ok then
		warn("[Gun] the truck's reserve:", moved)
		return 0
	end
	return moved
end

-- An order's rounds (Career/Upgrades.buyAmmo, Gun.buyAmmo): `n` more of gun `id`'s into the
-- truck's reserve, and the gun filled from it if the truck's here.
function Gun.stock(player: Player, id: string, n: number)
	local gun = Config.Guns[id]
	if not gun or n <= 0 then
		return
	end
	local stock = math.min(Config.reserve(player, gun) + math.floor(n), Config.reserveMax(gun))
	player:SetAttribute(Config.reserveAttr(gun), if stock > 0 then stock else nil)
	Gun.topUp(player, gun.Id)
end

-- A Career job's start (Career/Arms; a session's start and 7 AM too). As it always was, and still
-- with Shared.Economy's AMMO off or its JOB_REFILL on: every belt and cell full. With rounds
-- bought: nothing is filled, but each gun of theirs with less than Economy.FreeMags magazines left
-- has that much, loaded, so nobody starts a job holding a gun that only clicks. (Config.bulkRounds:
-- the truck's reserve fills each gun first, Gun.topUp.)
function Gun.restock(player: Player)
	local E = Config.Economy
	if not E.AMMO or E.JOB_REFILL then
		Gun.fillBelts(player)
		return
	end
	Gun.topUp(player, nil, true)
	for _, gun in Config.Gear do
		if typeof(gun.Mag) == "number" and Game.Data.ownsGear(player, gun.Id) then
			local mag = Config.magSize(player, gun)
			local least = math.min(Config.carries(player, gun) or mag, mag * E.FreeMags)
			if roundsOf(player, gun) < least then
				setRounds(player, gun, least)
				player:SetAttribute(Config.magAttr(gun), nil) -- (in the gun, not beside it)
			end
		end
	end
end

-- Studio (`night career econ rounds`): what gun `id` has left in `player`'s hands, the magazine's
-- included, and what's in the magazine (nil: no magazine, or it never runs out in these hands).
function Gun.rounds(player: Player, id: string): (number, number?)
	local gun = Config.Guns[id]
	if not gun then
		return 0, nil
	end
	return roundsOf(player, gun), Config.magRounds(player, gun)
end

-- Magazines ---------------------------------------------------------------------------------------
-- A gun with .Mag (the pistol) fires from its magazine: Config.magRounds, the player attr
-- Config.magAttr. Not saved: the pocket's count includes what's loaded, so a new session's gun
-- comes full. Empty, it only clicks until it's changed: Gun.reload ("Reload": R, or the click on an
-- empty one, client/Gun), .Reload seconds in which it fires nothing; put away before that's up, it
-- stays as it was. A gun that never runs out in these hands (Config.endless: a tester's pistol)
-- has nothing to change, and R is only the motion and its sound.
local reloads: { [Player]: number } = {} -- player → this change's number, while it's going on
local reloadSeq = 0

local function setMag(player: Player, gun, n: number)
	player:SetAttribute(Config.magAttr(gun), math.clamp(math.floor(n), 0, Config.magSize(player, gun)))
end

function Gun.reload(player: Player)
	local Items = Game.Items
	local id = Items.equipped(player)
	local gun = Config.Guns[id]
	if
		not gun
		or not Config.reloadable(player, gun) -- (a magazine; not one only Shared.Economy gave an endless gun)
		or reloads[player]
		or not Items.canAct(player)
		or not Game.Data.ownsGear(player, id)
		or player:GetAttribute("Brawl") == true -- (Career's town brawl: no gun reloads there)
	then
		return
	end
	local c = player.Character
	local head = c and c:FindFirstChild("Head") :: BasePart?
	local mag = Config.magRounds(player, gun)
	if not head or (mag and mag >= math.min(Config.magSize(player, gun), roundsOf(player, gun))) then
		return -- (full already, or nothing left to put in it)
	end
	reloadSeq += 1
	local mine = reloadSeq
	reloads[player] = mine
	Net.Event:FireAllClients("GunFx", player, id, head.Position, nil, "Reload")
	-- (Put away half done: it's as it was.)
	local swapped: RBXScriptConnection? = nil
	swapped = player:GetAttributeChangedSignal("Equipped"):Connect(function()
		if reloads[player] == mine then
			reloads[player] = nil
		end
		if swapped then
			swapped:Disconnect()
		end
	end)
	-- (Shared.CareerPerks' Reload, "Quick hands": the change is that much shorter; client/Gun's too.)
	task.delay(Perks.reload(player, gun.Reload or 1.4), function()
		if swapped then
			swapped:Disconnect()
		end
		if reloads[player] ~= mine then
			return
		end
		reloads[player] = nil
		if player.Parent and Items.equipped(player) == id and Config.magRounds(player, gun) then
			setMag(player, gun, math.min(Config.magSize(player, gun), roundsOf(player, gun)))
		end
	end)
end

-- The held guns --------------------------------------------------------------------------------
-- ServerStorage.CreatorStore.Gear.<Id> when it's there (a Model with PrimaryPart "Handle" at the
-- grip, the rest welded to it, barrel along -Z, up +Y, a transparent "Muzzle" part at the barrel's
-- tip), scaled so its longest side is the gun's Length. Else a part-built one in the same frame.
-- Gun space → hand space: the barrel runs out past the fingers (the hand's -Y) with the sights
-- toward the back of the hand (-Z), so it points wherever the arm points.
local GUN_FRAME = CFrame.Angles(-math.pi / 2, 0, 0)

local function grip(isR6: boolean): CFrame
	return (if isR6 then CFrame.new(0, -0.95, 0) else CFrame.new(0, -0.2, 0)) * GUN_FRAME
end

-- client/Avatar's two-handed hold reads two attachments: "AimGrip", the gun's own frame at the
-- grip (where the right hand goes), and "AimSupport", where the left hand goes: under the rifle's
-- handguard (about half way to the muzzle, below the bore), cupping the pistol's grip.
local function mark(part: BasePart, name: string, at: CFrame)
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = part.CFrame:ToObjectSpace(at)
	a.Parent = part
end

local function marks(part: BasePart, pivot: CFrame, gun, muzzle: Vector3)
	local tip = pivot:PointToObjectSpace(muzzle)
	local support = if gun.Id == "FireStaff"
		then Vector3.new(0, -0.03, tip.Z * 0.34) -- (further up the shaft)
		elseif gun.Pump then Vector3.new(0, tip.Y - 0.24, tip.Z * 0.54) -- (the shotgun: under its pump)
		elseif gun.Id == "Rifle" or gun.Flame or gun.Id == "Minigun" then Vector3.new(
			0,
			tip.Y - 0.28,
			tip.Z * 0.48
		)
		else Vector3.new(-0.2, -0.2, 0.15)
	mark(part, "AimGrip", pivot)
	mark(part, "AimSupport", pivot * CFrame.new(support))
end

-- Nothing in a store model may run or talk.
local function strip(m: Instance)
	for _, d in m:GetDescendants() do
		if
			d:IsA("LuaSourceContainer")
			or d:IsA("RemoteEvent")
			or d:IsA("RemoteFunction")
			or d:IsA("UnreliableRemoteEvent")
			or d:IsA("BindableEvent")
			or d:IsA("BindableFunction")
			or d:IsA("Sound")
			or d:IsA("LayerCollector")
		then
			d:Destroy()
		end
	end
end

local function template(id: string): Model?
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local gear = store and store:FindFirstChild("Gear")
	local tpl = gear and gear:FindFirstChild(id)
	return if tpl and tpl:IsA("Model") then tpl else nil
end

local function muzzleOf(m: Model): Vector3?
	local muzzle = m:FindFirstChild("Muzzle", true)
	if muzzle and muzzle:IsA("BasePart") then
		return muzzle.Position
	elseif muzzle and muzzle:IsA("Attachment") then
		return muzzle.WorldPosition
	end
	return nil
end

local function fromTemplate(character: Model, hand: BasePart, isR6: boolean, gun): boolean
	local tpl = template(gun.Id)
	if not tpl then
		return false
	end
	local m = tpl:Clone()
	strip(m)
	local handle = m.PrimaryPart or m:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		m:Destroy()
		return false
	end
	local _, size = m:GetBoundingBox()
	local long = math.max(size.X, size.Y, size.Z)
	if long > 0.1 then
		pcall(function()
			m:ScaleTo(m:GetScale() * gun.Length / long)
		end)
	end
	m.Name = "Held" .. gun.Id
	m:SetAttribute("Item", gun.Id)
	local frame = grip(isR6)
	local pivot = hand.CFrame * frame
	m:PivotTo(pivot)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
		elseif d:IsA("Model") then
			d:SetAttribute("Item", gun.Id) -- (client/Avatar goes by each part's nearest model)
		end
	end
	-- The hand holds the grip; the template's own welds keep the rest on it.
	local w = Instance.new("Weld")
	w.Name = "HeldGrip"
	w.Part0 = hand
	w.Part1 = handle
	w.C0 = frame
	w.C1 = handle.CFrame:ToObjectSpace(m:GetPivot())
	w.Parent = handle
	local tip = muzzleOf(m)
	if not tip then
		-- (None marked: the front of the bounding box, at the bore's height.)
		local box, extent = m:GetBoundingBox()
		tip = (box * CFrame.new(0, extent.Y / 4, -extent.Z / 2)).Position
		local a = Instance.new("Attachment")
		a.Name = "Muzzle"
		a.Position = handle.CFrame:PointToObjectSpace(tip)
		a.Parent = handle
	end
	marks(handle, pivot, gun, tip)
	m.Parent = character
	return true
end

local BLACK = Color3.fromRGB(30, 30, 33)
local STEEL = Color3.fromRGB(52, 54, 58)
local DARK = Color3.fromRGB(40, 41, 45)
local METAL = Enum.Material.Metal
local POLYMER = Enum.Material.SmoothPlastic
local ALONG = CFrame.Angles(0, math.rad(90), 0) -- a cylinder's axis (local X) down the barrel

-- A plain black 9mm, slide and all, about a stud long.
local function primitivePistol(character: Model, hand: BasePart, isR6: boolean, gun)
	local frame = grip(isR6)
	local _, part = Game.Items.prop(character, gun.Id, hand, frame)
	local handle = part(
		"Grip",
		Vector3.new(0.13, 0.46, 0.2),
		CFrame.new(0, -0.06, 0.07) * CFrame.Angles(math.rad(-14), 0, 0),
		BLACK,
		POLYMER
	)
	part("Frame", Vector3.new(0.12, 0.1, 0.62), CFrame.new(0, 0.21, -0.22), BLACK, POLYMER)
	part("Slide", Vector3.new(0.135, 0.15, 0.86), CFrame.new(0, 0.33, -0.3), STEEL, METAL)
	part("Bore", Vector3.new(0.06, 0.07, 0.07), CFrame.new(0, 0.34, -0.75) * ALONG, DARK, METAL, Enum.PartType.Cylinder)
	part("Guard", Vector3.new(0.035, 0.03, 0.22), CFrame.new(0, 0.07, -0.16), BLACK, POLYMER)
	part("GuardFront", Vector3.new(0.035, 0.12, 0.03), CFrame.new(0, 0.12, -0.27), BLACK, POLYMER)
	part("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.13, -0.1), DARK, METAL)
	part("RearSight", Vector3.new(0.1, 0.05, 0.05), CFrame.new(0, 0.425, 0.09), DARK, METAL)
	part("FrontSight", Vector3.new(0.03, 0.05, 0.04), CFrame.new(0, 0.425, -0.68), DARK, METAL)
	local muzzle = part("Muzzle", Vector3.new(0.06, 0.06, 0.06), CFrame.new(0, 0.34, -0.79), DARK, METAL)
	muzzle.Transparency = 1
	marks(handle, hand.CFrame * frame, gun, muzzle.Position)
end

-- A plain semi-auto rifle: stock, receiver, curved magazine, handguard and barrel, about 3.2 long.
local function primitiveRifle(character: Model, hand: BasePart, isR6: boolean, gun)
	local frame = grip(isR6)
	local _, part = Game.Items.prop(character, gun.Id, hand, frame)
	local handle = part(
		"Grip",
		Vector3.new(0.13, 0.44, 0.2),
		CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
		BLACK,
		POLYMER
	)
	part("Receiver", Vector3.new(0.17, 0.28, 0.9), CFrame.new(0, 0.2, -0.23), STEEL, METAL)
	part("Rail", Vector3.new(0.1, 0.05, 0.8), CFrame.new(0, 0.365, -0.25), DARK, METAL)
	part("Handguard", Vector3.new(0.19, 0.2, 0.77), CFrame.new(0, 0.2, -1.065), BLACK, POLYMER)
	part(
		"Barrel",
		Vector3.new(0.72, 0.075, 0.075),
		CFrame.new(0, 0.22, -1.81) * ALONG,
		DARK,
		METAL,
		Enum.PartType.Cylinder
	)
	part("FrontSight", Vector3.new(0.04, 0.17, 0.05), CFrame.new(0, 0.36, -1.5), DARK, METAL)
	part("RearSight", Vector3.new(0.07, 0.08, 0.1), CFrame.new(0, 0.43, 0.1), DARK, METAL)
	part(
		"Magazine",
		Vector3.new(0.11, 0.48, 0.2),
		CFrame.new(0, -0.14, -0.42) * CFrame.Angles(math.rad(14), 0, 0),
		DARK,
		METAL
	)
	part("Guard", Vector3.new(0.035, 0.03, 0.2), CFrame.new(0, 0.02, -0.14), BLACK, POLYMER)
	part("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.08, -0.1), DARK, METAL)
	part("Stock", Vector3.new(0.13, 0.3, 0.78), CFrame.new(0, 0.14, 0.61), BLACK, POLYMER)
	part("ButtPad", Vector3.new(0.14, 0.38, 0.06), CFrame.new(0, 0.12, 1.03), DARK, Enum.Material.Rubber)
	local muzzle = part("Muzzle", Vector3.new(0.06, 0.06, 0.06), CFrame.new(0, 0.22, -2.19), DARK, METAL)
	muzzle.Transparency = 1
	marks(handle, hand.CFrame * frame, gun, muzzle.Position)
end

-- A pump shotgun, about 3.3 long (Career's SHOTGUN_FOR_SALE: the homeowners' own, Career/Armed's
-- "Shotgun", part for part, and a little more for a thing seen from behind its sights): a walnut
-- stock with a comb and a rubber pad, a steel receiver with its ejection port, loading gate and
-- bolt, a long barrel over the magazine tube, a walnut pump with its grooves on two action bars,
-- a barrel band, sling swivels and a bead. The pump and its bars are named "Pump...": client/Gun
-- slides those back and home after a shot.
local WALNUT = Color3.fromRGB(96, 62, 38)
local WALNUT_DARK = Color3.fromRGB(70, 44, 27)
local BEAD = Color3.fromRGB(206, 210, 222)
local function primitiveShotgun(character: Model, hand: BasePart, isR6: boolean, gun)
	local frame = grip(isR6)
	local _, part = Game.Items.prop(character, gun.Id, hand, frame)
	local cyl = Enum.PartType.Cylinder
	local wood = Enum.Material.Wood
	local handle = part(
		"Grip",
		Vector3.new(0.13, 0.3, 0.34),
		CFrame.new(0, -0.02, 0.1) * CFrame.Angles(math.rad(-24), 0, 0),
		WALNUT,
		wood
	)
	part(
		"GripCap",
		Vector3.new(0.132, 0.05, 0.2),
		CFrame.new(0, -0.17, 0.2) * CFrame.Angles(math.rad(-24), 0, 0),
		DARK,
		METAL
	)
	part("Receiver", Vector3.new(0.16, 0.26, 0.74), CFrame.new(0, 0.2, -0.3), STEEL, METAL)
	part("ReceiverTop", Vector3.new(0.1, 0.03, 0.7), CFrame.new(0, 0.34, -0.3), DARK, METAL)
	part("Port", Vector3.new(0.165, 0.09, 0.3), CFrame.new(0.004, 0.24, -0.3), DARK, METAL)
	part("Bolt", Vector3.new(0.02, 0.07, 0.16), CFrame.new(0.082, 0.24, -0.24), BEAD, METAL)
	part("LoadingGate", Vector3.new(0.11, 0.02, 0.34), CFrame.new(0, 0.065, -0.42), DARK, METAL)
	part("Safety", Vector3.new(0.17, 0.035, 0.035), CFrame.new(0, 0.12, -0.02), DARK, METAL)
	part(
		"Stock",
		Vector3.new(0.13, 0.3, 0.72),
		CFrame.new(0, 0.04, 0.6) * CFrame.Angles(math.rad(-7), 0, 0),
		WALNUT,
		wood
	)
	part(
		"Comb",
		Vector3.new(0.1, 0.06, 0.5),
		CFrame.new(0, 0.2, 0.56) * CFrame.Angles(math.rad(-7), 0, 0),
		WALNUT_DARK,
		wood
	)
	part("ButtPlate", Vector3.new(0.135, 0.38, 0.03), CFrame.new(0, 0.0, 0.94), DARK, METAL)
	part("ButtPad", Vector3.new(0.14, 0.4, 0.07), CFrame.new(0, 0.0, 0.98), BLACK, Enum.Material.Rubber)
	part("Barrel", Vector3.new(1.62, 0.085, 0.085), CFrame.new(0, 0.27, -1.48) * ALONG, DARK, METAL, cyl)
	part("Rib", Vector3.new(0.03, 0.018, 1.56), CFrame.new(0, 0.318, -1.46), STEEL, METAL)
	part("Bore", Vector3.new(0.02, 0.06, 0.06), CFrame.new(0, 0.27, -2.285) * ALONG, BLACK, METAL, cyl)
	part("Magazine", Vector3.new(1.3, 0.09, 0.09), CFrame.new(0, 0.16, -1.32) * ALONG, STEEL, METAL, cyl)
	part("MagazineCap", Vector3.new(0.06, 0.11, 0.11), CFrame.new(0, 0.16, -2.0) * ALONG, DARK, METAL, cyl)
	part("Pump", Vector3.new(0.19, 0.17, 0.62), CFrame.new(0, 0.15, -1.2), WALNUT, wood)
	for i = 0, 4 do -- (the pump's grooves)
		part("PumpGroove", Vector3.new(0.195, 0.1, 0.03), CFrame.new(0, 0.15, -0.96 - i * 0.12), WALNUT_DARK, wood)
	end
	for _, x in { -0.07, 0.07 } do -- (the action bars, from the pump back into the receiver)
		part("PumpBar", Vector3.new(0.015, 0.03, 0.5), CFrame.new(x, 0.16, -0.72), DARK, METAL)
	end
	part("BarrelBand", Vector3.new(0.11, 0.24, 0.05), CFrame.new(0, 0.215, -1.95), STEEL, METAL)
	part("SwivelFront", Vector3.new(0.03, 0.06, 0.05), CFrame.new(0, 0.09, -1.95), DARK, METAL)
	part("SwivelBack", Vector3.new(0.03, 0.06, 0.05), CFrame.new(0, -0.14, 0.72), DARK, METAL)
	part("Bead", Vector3.new(0.03, 0.05, 0.03), CFrame.new(0, 0.335, -2.24), BEAD, METAL)
	part("Guard", Vector3.new(0.035, 0.03, 0.24), CFrame.new(0, 0.03, -0.16), DARK, METAL)
	part("GuardFront", Vector3.new(0.035, 0.08, 0.03), CFrame.new(0, 0.06, -0.28), DARK, METAL)
	part("Trigger", Vector3.new(0.03, 0.09, 0.035), CFrame.new(0, 0.07, -0.12), DARK, METAL)
	local muzzle = part("Muzzle", Vector3.new(0.06, 0.06, 0.06), CFrame.new(0, 0.27, -2.29), DARK, METAL)
	muzzle.Transparency = 1
	marks(handle, hand.CFrame * frame, gun, muzzle.Position)
end

-- A flamethrower, about 3.4 long: a pistol grip and a shoulder brace, a scuffed red fuel tank
-- slung under the body with a hose up into it, a front handle, a long shielded tube and a brass
-- nozzle with its pilot flame (addPilot).
local TANK_RED = Color3.fromRGB(128, 34, 26)
local NOZZLE_BRASS = Color3.fromRGB(170, 132, 70)
local function primitiveFlamethrower(character: Model, hand: BasePart, isR6: boolean, gun)
	local frame = grip(isR6)
	local _, part = Game.Items.prop(character, gun.Id, hand, frame)
	local cyl = Enum.PartType.Cylinder
	local handle = part(
		"Grip",
		Vector3.new(0.13, 0.44, 0.2),
		CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
		BLACK,
		POLYMER
	)
	part("Body", Vector3.new(0.22, 0.3, 1.1), CFrame.new(0, 0.2, -0.32), STEEL, METAL)
	part("Brace", Vector3.new(0.12, 0.26, 0.62), CFrame.new(0, 0.14, 0.5), BLACK, POLYMER)
	part("BracePad", Vector3.new(0.14, 0.34, 0.06), CFrame.new(0, 0.12, 0.82), DARK, Enum.Material.Rubber)
	part("Guard", Vector3.new(0.035, 0.03, 0.2), CFrame.new(0, 0.02, -0.14), BLACK, POLYMER)
	part("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.08, -0.1), DARK, METAL)
	part("Tank", Vector3.new(1.05, 0.42, 0.42), CFrame.new(0, -0.24, -0.62) * ALONG, TANK_RED, METAL, cyl)
	part("TankCapFront", Vector3.new(0.05, 0.36, 0.36), CFrame.new(0, -0.24, -1.16) * ALONG, DARK, METAL, cyl)
	part("TankCapBack", Vector3.new(0.05, 0.36, 0.36), CFrame.new(0, -0.24, -0.08) * ALONG, DARK, METAL, cyl)
	part(
		"TankStrap",
		Vector3.new(0.08, 0.46, 0.46),
		CFrame.new(0, -0.24, -0.62) * ALONG,
		BLACK,
		Enum.Material.Fabric,
		cyl
	)
	part("Valve", Vector3.new(0.1, 0.12, 0.1), CFrame.new(0, -0.24, -0.02), NOZZLE_BRASS, METAL)
	-- The hose: out of the tank's back, up and into the body.
	part(
		"Hose",
		Vector3.new(0.42, 0.07, 0.07),
		CFrame.new(0, -0.02, 0.06) * CFrame.Angles(math.rad(90), 0, 0) * ALONG,
		BLACK,
		Enum.Material.Rubber,
		cyl
	)
	part("FrontHandle", Vector3.new(0.12, 0.36, 0.16), CFrame.new(0, -0.08, -1.42), BLACK, POLYMER)
	part("Tube", Vector3.new(1.7, 0.13, 0.13), CFrame.new(0, 0.22, -1.7) * ALONG, DARK, METAL, cyl)
	part(
		"Shield",
		Vector3.new(0.95, 0.24, 0.24),
		CFrame.new(0, 0.22, -1.42) * ALONG,
		STEEL,
		Enum.Material.DiamondPlate,
		cyl
	)
	part("Nozzle", Vector3.new(0.16, 0.2, 0.2), CFrame.new(0, 0.22, -2.6) * ALONG, NOZZLE_BRASS, METAL, cyl)
	local muzzle = part("Muzzle", Vector3.new(0.06, 0.06, 0.06), CFrame.new(0, 0.22, -2.72), DARK, METAL)
	muzzle.Transparency = 1
	marks(handle, hand.CFrame * frame, gun, muzzle.Position)
end

-- A napalm launcher, about 3.1 long (2026-12-13: its own item, so its own look): a pistol grip and
-- a stock, a short receiver, one fat olive tube with a steel ring round its mouth, a red drum of
-- napalm under it with a hazard band, a front grip and a leaf sight. Its pilot flame hangs under
-- the bore (addPilot, gun.PilotDrop).
local LAUNCHER_OLIVE = Color3.fromRGB(62, 70, 48)
local HAZARD = Color3.fromRGB(196, 160, 40)
local function primitiveNapalmLauncher(character: Model, hand: BasePart, isR6: boolean, gun)
	local frame = grip(isR6)
	local _, part = Game.Items.prop(character, gun.Id, hand, frame)
	local cyl = Enum.PartType.Cylinder
	local handle = part(
		"Grip",
		Vector3.new(0.13, 0.44, 0.2),
		CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
		BLACK,
		POLYMER
	)
	part("Receiver", Vector3.new(0.26, 0.32, 0.72), CFrame.new(0, 0.22, -0.18), STEEL, METAL)
	part("Stock", Vector3.new(0.13, 0.28, 0.62), CFrame.new(0, 0.14, 0.48), BLACK, POLYMER)
	part("ButtPad", Vector3.new(0.15, 0.36, 0.06), CFrame.new(0, 0.12, 0.82), DARK, Enum.Material.Rubber)
	part("Guard", Vector3.new(0.035, 0.03, 0.2), CFrame.new(0, 0.02, -0.14), BLACK, POLYMER)
	part("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.08, -0.1), DARK, METAL)
	part("Tube", Vector3.new(1.7, 0.42, 0.42), CFrame.new(0, 0.24, -1.36) * ALONG, LAUNCHER_OLIVE, METAL, cyl)
	part("TubeBand", Vector3.new(0.08, 0.46, 0.46), CFrame.new(0, 0.24, -1.3) * ALONG, DARK, METAL, cyl)
	part("MouthRing", Vector3.new(0.1, 0.5, 0.5), CFrame.new(0, 0.24, -2.2) * ALONG, STEEL, METAL, cyl)
	part("Bore", Vector3.new(0.04, 0.34, 0.34), CFrame.new(0, 0.24, -2.24) * ALONG, BLACK, METAL, cyl)
	part("Drum", Vector3.new(0.5, 0.56, 0.56), CFrame.new(0, -0.08, -0.66) * ALONG, TANK_RED, METAL, cyl)
	part("DrumBand", Vector3.new(0.1, 0.58, 0.58), CFrame.new(0, -0.08, -0.66) * ALONG, HAZARD, METAL, cyl)
	part("DrumCap", Vector3.new(0.05, 0.4, 0.4), CFrame.new(0, -0.08, -0.38) * ALONG, DARK, METAL, cyl)
	part("FrontGrip", Vector3.new(0.12, 0.34, 0.15), CFrame.new(0, -0.14, -1.5), BLACK, POLYMER)
	part("FrontGripMount", Vector3.new(0.14, 0.08, 0.2), CFrame.new(0, 0.04, -1.5), DARK, METAL)
	part("LeafSight", Vector3.new(0.04, 0.2, 0.04), CFrame.new(0, 0.54, -0.9), DARK, METAL)
	part("RearSight", Vector3.new(0.08, 0.07, 0.08), CFrame.new(0, 0.42, 0.08), DARK, METAL)
	local muzzle = part("Muzzle", Vector3.new(0.06, 0.06, 0.06), CFrame.new(0, 0.24, -2.28), DARK, METAL)
	muzzle.Transparency = 1
	marks(handle, hand.CFrame * frame, gun, muzzle.Position)
end

-- A minigun, about 3.4 long: a pistol grip and a spade handle at the back, a blocky receiver with
-- the motor on its right, six barrels round a spindle held by three clamps, a front grip under
-- them, a carry handle on top, and the ammo can on the left with its feed chute.
local OLIVE_CAN = Color3.fromRGB(70, 74, 52)
local function primitiveMinigun(character: Model, hand: BasePart, isR6: boolean, gun)
	local frame = grip(isR6)
	local _, part = Game.Items.prop(character, gun.Id, hand, frame)
	local cyl = Enum.PartType.Cylinder
	local handle = part(
		"Grip",
		Vector3.new(0.13, 0.44, 0.2),
		CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
		BLACK,
		POLYMER
	)
	part("Spade", Vector3.new(0.14, 0.34, 0.42), CFrame.new(0, 0.14, 0.42), BLACK, POLYMER)
	part("SpadePad", Vector3.new(0.16, 0.4, 0.06), CFrame.new(0, 0.14, 0.65), DARK, Enum.Material.Rubber)
	part("Guard", Vector3.new(0.035, 0.03, 0.2), CFrame.new(0, 0.02, -0.14), BLACK, POLYMER)
	part("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.08, -0.1), DARK, METAL)
	part("Receiver", Vector3.new(0.36, 0.38, 0.9), CFrame.new(0, 0.24, -0.3), STEEL, METAL)
	part("Motor", Vector3.new(0.46, 0.24, 0.24), CFrame.new(0.27, 0.2, -0.2) * ALONG, DARK, METAL, cyl)
	part("MotorCap", Vector3.new(0.05, 0.27, 0.27), CFrame.new(0.27, 0.2, 0.04) * ALONG, STEEL, METAL, cyl)
	part("Spindle", Vector3.new(1.95, 0.09, 0.09), CFrame.new(0, 0.24, -1.72) * ALONG, DARK, METAL, cyl)
	for i = 0, 5 do
		local a = i * math.pi / 3
		part(
			"Barrel",
			Vector3.new(1.95, 0.07, 0.07),
			CFrame.new(math.cos(a) * 0.115, 0.24 + math.sin(a) * 0.115, -1.72) * ALONG,
			DARK,
			METAL,
			cyl
		)
	end
	for _, z in { -0.8, -1.55, -2.58 } do
		part("Clamp", Vector3.new(0.07, 0.36, 0.36), CFrame.new(0, 0.24, z) * ALONG, STEEL, METAL, cyl)
	end
	part("CarryHandle", Vector3.new(0.06, 0.06, 0.5), CFrame.new(0, 0.56, -0.42), BLACK, METAL)
	part("CarryPostBack", Vector3.new(0.06, 0.14, 0.06), CFrame.new(0, 0.47, -0.2), BLACK, METAL)
	part("CarryPostFront", Vector3.new(0.06, 0.14, 0.06), CFrame.new(0, 0.47, -0.64), BLACK, METAL)
	part("FrontGrip", Vector3.new(0.12, 0.32, 0.15), CFrame.new(0, -0.08, -1.3), BLACK, POLYMER)
	part("FrontGripMount", Vector3.new(0.14, 0.08, 0.2), CFrame.new(0, 0.08, -1.3), DARK, METAL)
	part("AmmoCan", Vector3.new(0.3, 0.42, 0.56), CFrame.new(-0.35, 0.02, -0.28), OLIVE_CAN, METAL)
	part("AmmoLid", Vector3.new(0.32, 0.04, 0.58), CFrame.new(-0.35, 0.25, -0.28), DARK, METAL)
	part(
		"Chute",
		Vector3.new(0.08, 0.12, 0.44),
		CFrame.new(-0.2, 0.3, -0.34) * CFrame.Angles(0, 0, math.rad(-35)),
		BLACK,
		Enum.Material.Fabric
	)
	local muzzle = part("Muzzle", Vector3.new(0.06, 0.06, 0.06), CFrame.new(0, 0.24, -2.72), DARK, METAL)
	muzzle.Transparency = 1
	marks(handle, hand.CFrame * frame, gun, muzzle.Position)
end

-- A fire staff, about 4.3 long: old dark wood, iron bands, a leather wrap where the hand goes, and
-- at its head an iron socket with four claws round a coal (addEmber lights it).
local STAFF_WOOD = Color3.fromRGB(46, 34, 26)
local STAFF_IRON = Color3.fromRGB(44, 42, 40)
local STAFF_WRAP = Color3.fromRGB(64, 46, 32)
local COAL = Color3.fromRGB(38, 24, 18)
local function primitiveFireStaff(character: Model, hand: BasePart, isR6: boolean, gun)
	local frame = grip(isR6)
	local _, part = Game.Items.prop(character, gun.Id, hand, frame)
	local cyl = Enum.PartType.Cylinder
	local wood = Enum.Material.Wood
	local handle =
		part("Wrap", Vector3.new(0.5, 0.19, 0.19), CFrame.new(0, 0, 0) * ALONG, STAFF_WRAP, Enum.Material.Fabric, cyl)
	part("Shaft", Vector3.new(3.8, 0.15, 0.15), CFrame.new(0, 0, -1.0) * ALONG, STAFF_WOOD, wood, cyl)
	part("Butt", Vector3.new(0.12, 0.18, 0.18), CFrame.new(0, 0, 0.92) * ALONG, STAFF_IRON, METAL, cyl)
	for _, z in { 0.55, -0.95, -2.45 } do
		part("Band", Vector3.new(0.07, 0.19, 0.19), CFrame.new(0, 0, z) * ALONG, STAFF_IRON, METAL, cyl)
	end
	-- (a knot or two in the wood)
	part("Knot", Vector3.new(0.12, 0.12, 0.12), CFrame.new(0.06, 0.03, -1.7), STAFF_WOOD, wood, Enum.PartType.Ball)
	part("Knot", Vector3.new(0.1, 0.1, 0.1), CFrame.new(-0.05, -0.04, -0.3), STAFF_WOOD, wood, Enum.PartType.Ball)
	part("Socket", Vector3.new(0.24, 0.24, 0.24), CFrame.new(0, 0, -2.98) * ALONG, STAFF_IRON, METAL, cyl)
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local out = Vector3.new(math.cos(a), math.sin(a), 0)
		part(
			"Claw",
			Vector3.new(0.05, 0.05, 0.5),
			CFrame.new(out * 0.13 + Vector3.new(0, 0, -3.25))
				* CFrame.Angles(math.sin(a) * math.rad(14), -math.cos(a) * math.rad(14), 0), -- (tips out)
			STAFF_IRON,
			METAL
		)
	end
	part("Coal", Vector3.new(0.24, 0.24, 0.24), CFrame.new(0, 0, -3.28), COAL, Enum.Material.Slate, Enum.PartType.Ball)
	local muzzle = part("Muzzle", Vector3.new(0.06, 0.06, 0.06), CFrame.new(0, 0, -3.36), DARK, METAL)
	muzzle.Transparency = 1
	marks(handle, hand.CFrame * frame, gun, muzzle.Position)
end

-- The pilot flame: a small blue-hearted flame under the nozzle, always lit while it's held (it's
-- what lights you up between globs; client/Flame flickers its glow). gun.PilotDrop: how far under
-- the bore it hangs (0.12; the napalm launcher's fat tube more).
local function addPilot(character: Model, gun)
	local m = character:FindFirstChild("Held" .. gun.Id)
	local aim = m and m:FindFirstChild("AimGrip", true)
	local handle = aim and aim.Parent
	if not m or not aim or not aim:IsA("Attachment") or not handle or not handle:IsA("BasePart") then
		return
	end
	local pivot = aim.WorldCFrame
	local muzzle = muzzleOf(m)
	local tip = if muzzle then pivot:PointToObjectSpace(muzzle) else Vector3.new(0, 0.22, -gun.Length * 0.8)
	local p = Instance.new("Part")
	p.Name = "Pilot"
	p.Size = Vector3.new(0.08, 0.08, 0.08)
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(120, 170, 255)
	p.CFrame = pivot * CFrame.new(tip + Vector3.new(0, -(gun.PilotDrop or 0.12), 0.06))
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	local w = Instance.new("Weld")
	w.Name = "PilotMount"
	w.Part0 = handle
	w.Part1 = p
	w.C0 = handle.CFrame:ToObjectSpace(p.CFrame)
	w.Parent = p
	local e = Instance.new("ParticleEmitter")
	e.Name = "PilotFlame"
	e.Texture = "rbxasset://textures/particles/fire_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(140, 180, 255), Color3.fromRGB(255, 160, 70))
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new(0.16, 0.04)
	e.Lifetime = NumberRange.new(0.15, 0.3)
	e.Speed = NumberRange.new(0.6, 1.2)
	e.EmissionDirection = Enum.NormalId.Top
	e.SpreadAngle = Vector2.new(10, 10)
	e.Rate = 30
	e.Parent = p
	local l = Instance.new("PointLight")
	l.Name = "PilotLight"
	l.Color = Color3.fromRGB(255, 160, 90)
	l.Range = 9
	l.Brightness = 0.8
	l.Shadows = false
	l:SetAttribute("Base", 0.8)
	l:SetAttribute("Manual", true) -- (client/Avatar's prop lights leave it be)
	CollectionService:AddTag(l, "FlameLight")
	l.Parent = p
	p.Parent = m
end

-- The fire staff's coal: a glowing ember at its head, smouldering while it's held (client/Flame
-- flickers its glow). On a Creator Store model too: at its Muzzle.
local function addEmber(character: Model, gun)
	local m = character:FindFirstChild("Held" .. gun.Id)
	local aim = m and m:FindFirstChild("AimGrip", true)
	local handle = aim and aim.Parent
	if not m or not aim or not aim:IsA("Attachment") or not handle or not handle:IsA("BasePart") then
		return
	end
	local pivot = aim.WorldCFrame
	local muzzle = muzzleOf(m)
	local tip = if muzzle then pivot:PointToObjectSpace(muzzle) else Vector3.new(0, 0, -gun.Length * 0.78)
	local p = Instance.new("Part")
	p.Name = "Ember"
	p.Size = Vector3.new(0.17, 0.17, 0.17)
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 112, 36)
	p.CFrame = pivot * CFrame.new(tip + Vector3.new(0, 0, 0.1))
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	local w = Instance.new("Weld")
	w.Name = "EmberMount"
	w.Part0 = handle
	w.Part1 = p
	w.C0 = handle.CFrame:ToObjectSpace(p.CFrame)
	w.Parent = p
	local e = Instance.new("ParticleEmitter")
	e.Name = "EmberFlame"
	e.Texture = "rbxasset://textures/particles/fire_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 196, 110), Color3.fromRGB(200, 60, 20))
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new(0.22, 0.05)
	e.Transparency = NumberSequence.new(0.2, 1)
	e.Lifetime = NumberRange.new(0.25, 0.45)
	e.Speed = NumberRange.new(0.4, 1)
	e.Acceleration = Vector3.new(0, 2.5, 0)
	e.SpreadAngle = Vector2.new(25, 25)
	e.Rate = 22
	e.Parent = p
	local l = Instance.new("PointLight")
	l.Name = "EmberLight"
	l.Color = Color3.fromRGB(255, 130, 60)
	l.Range = 8
	l.Brightness = 0.7
	l.Shadows = false
	l:SetAttribute("Base", 0.7)
	l:SetAttribute("Manual", true) -- (client/Avatar's prop lights leave it be)
	CollectionService:AddTag(l, "FlameLight")
	l.Parent = p
	p.Parent = m
end

-- The gun light (Config.Perks "GunLight"): a short black lamp clamped under the barrel, lens
-- forward, on every held gun. Built on all of them and shown only while its owner has the perk.
-- Its lights ("GunLightEmitter": Beam + Spill, Manual so client/Avatar's prop lights leave them
-- be) start off; every client switches them from the owner's FlashlightOn, as with the flashlight.
-- (Your own view light is client/Avatar's local rig, whatever's in your hands.)
local LAMP = Color3.fromRGB(26, 26, 28)
local function addLamp(character: Model, gun)
	local m = character:FindFirstChild("Held" .. gun.Id)
	local aim = m and m:FindFirstChild("AimGrip", true)
	local handle = aim and aim.Parent
	if not m or not aim or not aim:IsA("Attachment") or not handle or not handle:IsA("BasePart") then
		return
	end
	local pivot = aim.WorldCFrame -- the gun's own frame: barrel down -Z, up +Y
	local muzzle = muzzleOf(m)
	local tip = if muzzle then pivot:PointToObjectSpace(muzzle) else Vector3.new(0, 0.3, -gun.Length * 0.75)
	local rifle = gun.Id == "Rifle" or gun.Id == "Minigun" or gun.Id == "Shotgun"
	local long, wide = if rifle then 0.36 else 0.26, if rifle then 0.13 else 0.1
	local at = Vector3.new(0, tip.Y - (if rifle then 0.17 else 0.15), if rifle then tip.Z * 0.66 else tip.Z + 0.2)
	if gun.Pump then
		-- (The shotgun: clamped under its magazine tube, ahead of the pump and clear of its slide.)
		at = Vector3.new(0, tip.Y - 0.235, tip.Z * 0.742)
	end
	local parts: { BasePart } = {}
	local function piece(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, cyl: boolean)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		if cyl then
			p.Shape = Enum.PartType.Cylinder
		end
		p.Color = color
		p.Material = material
		p.CFrame = pivot * cf
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		local w = Instance.new("Weld")
		w.Name = "GunLightMount"
		w.Part0 = handle
		w.Part1 = p
		w.C0 = handle.CFrame:ToObjectSpace(p.CFrame)
		w.Parent = p
		p.Parent = m
		table.insert(parts, p)
		return p
	end
	piece("GunLightBody", Vector3.new(long, wide, wide), CFrame.new(at) * ALONG, LAMP, METAL, true)
	piece(
		"GunLightClamp",
		Vector3.new(wide * 0.7, 0.1, long * 0.5),
		CFrame.new(at + Vector3.new(0, wide * 0.5 + 0.03, 0.02)),
		DARK,
		METAL,
		false
	)
	piece(
		"GunLightBezel",
		Vector3.new(0.05, wide * 1.18, wide * 1.18),
		CFrame.new(at + Vector3.new(0, 0, -long / 2)) * ALONG,
		STEEL,
		METAL,
		true
	)
	local lens = piece(
		"GunLens",
		Vector3.new(0.02, wide * 0.95, wide * 0.95),
		CFrame.new(at + Vector3.new(0, 0, -long / 2 - 0.03)) * ALONG,
		Color3.fromRGB(255, 214, 160),
		Enum.Material.Glass,
		true
	)
	local emitter = piece(
		"GunLightEmitter",
		Vector3.new(0.05, 0.05, 0.05),
		CFrame.new(at + Vector3.new(0, 0, -long / 2 - 0.08)),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		false
	)
	emitter.Transparency = 1
	local beam = Instance.new("SpotLight")
	beam.Name = "Beam"
	beam.Face = Enum.NormalId.Front
	beam.Range = Config.FlashlightRange
	beam.Angle = 55
	beam.Brightness = Config.FlashlightBrightness
	beam.Color = Color3.fromRGB(255, 206, 150)
	beam.Shadows = true
	beam.Enabled = false
	beam:SetAttribute("Manual", true)
	beam.Parent = emitter
	local spill = Instance.new("SpotLight")
	spill.Name = "Spill"
	spill.Face = Enum.NormalId.Front
	spill.Range = 10
	spill.Angle = 120
	spill.Brightness = 0.9
	spill.Color = Color3.fromRGB(255, 202, 146)
	spill.Shadows = false
	spill.Enabled = false
	spill:SetAttribute("Manual", true)
	spill.Parent = emitter
	-- Shown while its owner has the gun light (they may buy it with this gun in hand).
	local player = Players:GetPlayerFromCharacter(character)
	local function show()
		local owned = player ~= nil and Config.ownsPerk(player, "GunLight")
		for _, p in parts do
			if p ~= emitter then
				p.Transparency = if owned then 0 else 1
			end
		end
		lens.Transparency = if owned then 0.15 else 1
	end
	show()
	if player then
		local conn: RBXScriptConnection
		conn = player:GetAttributeChangedSignal(Config.gearAttr("GunLight")):Connect(function()
			if m:IsDescendantOf(game) then
				show()
			else
				conn:Disconnect() -- (an old character, gone)
			end
		end)
		m.Destroying:Connect(function()
			conn:Disconnect()
		end)
	end
end

local PRIMITIVES = {
	Rifle = primitiveRifle,
	Shotgun = primitiveShotgun,
	Flamethrower = primitiveFlamethrower,
	NapalmLauncher = primitiveNapalmLauncher,
	Minigun = primitiveMinigun,
	FireStaff = primitiveFireStaff,
}

local function builder(gun)
	local primitive = PRIMITIVES[gun.Id] or primitivePistol
	return function(character: Model, hand: BasePart, isR6: boolean)
		local ok, built = pcall(fromTemplate, character, hand, isR6, gun)
		if not ok then
			warn("[Gun] the " .. gun.Id .. " template failed, building one:", built)
			local half = character:FindFirstChild("Held" .. gun.Id)
			if half then
				half:Destroy()
			end
		end
		if not (ok and built) then
			primitive(character, hand, isR6, gun)
		end
		if gun.Flame then
			local pilotOk, err = pcall(addPilot, character, gun)
			if not pilotOk then
				warn("[Gun] the " .. gun.Id .. "'s pilot flame failed:", err)
			end
		end
		if gun.Bolt then
			local emberOk, err = pcall(addEmber, character, gun)
			if not emberOk then
				warn("[Gun] the " .. gun.Id .. "'s ember failed:", err)
			end
		end
		if not gun.OwnLight then
			local lampOk, err = pcall(addLamp, character, gun)
			if not lampOk then
				warn("[Gun] the " .. gun.Id .. "'s gun light failed:", err)
			end
		end
	end
end

-- 2026-12-14 (Career/Armed: the police's heavy weapons are the players' own, on an officer): gun
-- `id` as it sits in a player's hand, in nobody's. The store's model when there's one, else the
-- part-built one above (the fire guns' pilot flame lit), its grip frame at the origin (barrel -Z,
-- top +Y) and the model's pivot there, every part welded to the first. Returns the model, that
-- first part and the muzzle in the grip frame; nil when there's no such gun or it won't build.
function Gun.replica(id: string): (Model?, BasePart?, Vector3?)
	local gun = Config.Guns[id]
	if not gun or not Game or not Game.Items then
		return nil, nil, nil
	end
	local rig = Instance.new("Model")
	local hand = Instance.new("Part")
	hand.Name = "RightHand"
	hand.Anchored = true
	hand.Size = Vector3.new(1, 1, 1)
	hand.CFrame = grip(false):Inverse() -- (so the gun's own frame is the world's)
	hand.Parent = rig
	local ok, built = pcall(fromTemplate, rig, hand, false, gun)
	if not (ok and built) then
		local half = rig:FindFirstChild("Held" .. id)
		if half then
			half:Destroy()
		end
		local okP, err = pcall(PRIMITIVES[id] or primitivePistol, rig, hand, false, gun)
		if not okP then
			warn("[Gun] a replica of the " .. id .. " failed:", err)
			rig:Destroy()
			return nil, nil, nil
		end
	end
	if gun.Flame then
		pcall(addPilot, rig, gun)
	end
	local m = rig:FindFirstChild("Held" .. id)
	local first = m and (m:FindFirstChild("Handle") or m:FindFirstChild("Grip") or m:FindFirstChildWhichIsA("BasePart"))
	if not m or not m:IsA("Model") or not first or not first:IsA("BasePart") then
		rig:Destroy()
		return nil, nil, nil
	end
	local handle: BasePart = if m.PrimaryPart then m.PrimaryPart else first
	local tip = muzzleOf(m) or Vector3.new(0, 0.22, -gun.Length * 0.8)
	-- Off the hand, onto its own first part.
	for _, d in m:GetDescendants() do
		if d:IsA("Weld") and d.Part0 == hand then
			local part = d.Part1
			if part == handle or not part then
				d:Destroy()
			else
				d.Part0 = handle
				d.C0 = handle.CFrame:ToObjectSpace(part.CFrame)
				d.C1 = CFrame.identity
			end
		elseif d:IsA("Attachment") and (d.Name == "AimGrip" or d.Name == "AimSupport") then
			d:Destroy() -- (client/Avatar's marks for a player's hold: nobody's holding this one that way)
		end
	end
	m.PrimaryPart = handle
	handle.PivotOffset = handle.CFrame:Inverse()
	m.Name = "Replica" .. id
	m:SetAttribute("Item", nil)
	m.Parent = nil
	rig:Destroy()
	return m, handle, tip
end

-- The shot ------------------------------------------------------------------------------------

local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
castParams.IgnoreWater = true
-- (Limbs don't collide but must still take the bullet. Anything you'd walk straight through,
-- such as leaves, cobwebs and trigger volumes, is skipped in `cast` instead.)
castParams.RespectCanCollide = false

-- Glass a night lets rounds through (Career/Handling's panes: a hole each, cracks, then it
-- breaks): glassHit(part, at, normal, shooter, dir) returns true when `part` was such a pane, and
-- the round goes on through it.
Gun.glassHit = nil :: ((BasePart, Vector3, Vector3, Player, Vector3) -> boolean)?

-- The fire staff's bolt (Config.Guns .Bolt), set by Career/Arms: (player, gun, from, look,
-- inRound) once Gun.use has checked the click.
Gun.bolt = nil :: ((Player, any, Vector3, Vector3, boolean) -> ())?

-- A night's own gun (Config.Guns .Arsenal: Career's ARSENAL), set by Career/Arsenal: (player, gun,
-- from, look, inRound, rounds) once Gun.use has checked the click, wound it up (.SpinUp) and taken
-- `rounds` of them from its cell and magazine. What the shot does is all the hook's.
Gun.arsenal = nil :: ((Player, any, Vector3, Vector3, boolean, number) -> ())?
-- ...and a row's own hook in its place, by its Arsenal word (Career/Orbit's "Orbit": the same
-- arguments), whichever of the two modules is set up first and with or without the other. (One
-- that returns false took nothing of the click: no shot went.)
Gun.arsenalFor = {} :: { [string]: (Player, any, Vector3, Vector3, boolean, number) -> () }

-- Where a player's round came down, in a round: (player, at, from) for every hit `resolve` is
-- given, whatever it struck (Career/Cops, COPS_ANSWER_ATTACKS: a round that comes down on the
-- police station is answered by its officers). Nil: nobody asks.
Gun.landed = nil :: ((Player, Vector3, Vector3) -> ())?

-- Cars that aren't FreeCars but take a beating all the same (Career/Cops' police cars): a tag, and
-- what a weapon's `amount` does to the model under it (Gun.carTarget). Gun.carHit reaches them.
-- (fn's fourth: which weapon, Gun.carHit's `what`. Career/Wrecks' old cars read it.)
local carTargets: { [string]: (Model, number, Player?, string?) -> () } = {}
function Gun.carTarget(tag: string, fn: (Model, number, Player?, string?) -> ())
	carTargets[tag] = fn
end

local function targetTag(model: Instance): string?
	for tag in carTargets do
		if CollectionService:HasTag(model, tag) then
			return tag
		end
	end
	return nil
end

-- The car `part` belongs to (an ancestor model tagged "FreeCar": its Hull is the one part a ray
-- can find; or a Gun.carTarget's), if any.
local function carOf(part: Instance): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		if CollectionService:HasTag(model, "FreeCar") or targetTag(model) then
			return model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end
Gun.carAt = carOf -- (Items' bat: a police car's as well as a FreeCar)

-- Every model in the world a weapon hurts as a car: the FreeCars and the Gun.carTarget's (Career/
-- Orbit: what a strike's blast reaches; Gun.carHit on any part of one does the rest).
function Gun.cars(): { Model }
	local list: { Model } = {}
	local tags = { "FreeCar" }
	for tag in carTargets do
		table.insert(tags, tag)
	end
	for _, tag in tags do
		for _, m in CollectionService:GetTagged(tag) do
			if m:IsA("Model") and m:IsDescendantOf(workspace) and not table.find(list, m) then
				table.insert(list, m)
			end
		end
	end
	return list
end

-- Whose a part is: "Minion" (its model), "Monster" (its model), "Player" (the Player),
-- "Bystander" (its model), or nil for the world.
local function owner(part: BasePart, npcs: { [Model]: BasePart }): (string?, any)
	local minions = workspace:FindFirstChild("Minions")
	if minions and part:IsDescendantOf(minions) then
		local node: Instance = part
		while node.Parent and node.Parent ~= minions do
			node = node.Parent
		end
		return (if node:GetAttribute("Minion") then "Minion" else nil), node
	end
	for _, m in Game.Monster.models() do
		if part:IsDescendantOf(m) then
			return "Monster", m
		end
	end
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		local p = Players:GetPlayerFromCharacter(model)
		if p then
			return "Player", p
		elseif npcs[model] then
			return "Bystander", model
		elseif model:GetAttribute("BrawlRival") then
			return "Player", model -- (Career/Brawl's stand-in rival, Studio: a player to every weapon)
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil, nil
end

type Hit = { kind: string, part: BasePart, position: Vector3, normal: Vector3, who: any }
-- opts.ignore: more to pass straight through (the fire staff's bolt: every player). opts.glass:
-- in place of Gun.glassHit (same arguments; true = through the pane, and on). opts.passes: how
-- many things it may go through on its way (12; fire thrown across the town asks for more).
type CastOpts = {
	ignore: { Instance }?,
	glass: ((BasePart, Vector3, Vector3, Player, Vector3) -> boolean)?,
	passes: number?,
}

-- The round's path from `from` along `reach`: what it hit first ("Minion", "Monster", "Player",
-- "Bystander", "Car" with `who` the car's model, or "World"), nil for nothing.
local function cast(shooter: Player, from: Vector3, reach: Vector3, opts: CastOpts?): Hit?
	local ignore: { Instance } = { shooter.Character :: Model }
	-- (Fired from a moped's saddle, Career/Moped's GunSeat: the moped under them is no wall to it.)
	local sh = shooter.Character and shooter.Character:FindFirstChildOfClass("Humanoid")
	local seat = sh and sh.SeatPart
	local ride = if seat and seat:GetAttribute("GunSeat") then seat:FindFirstAncestorOfClass("Model") else nil
	if ride then
		table.insert(ignore, ride)
	end
	-- (A town brawl, Career/Brawl: what flies past the crew on a job stops on a rival there.)
	local solid = Game.Brawl and Game.Brawl.solid
	for _, x in (opts and opts.ignore) or {} do
		if not (solid and solid(x, shooter)) then
			table.insert(ignore, x)
		end
	end
	-- (...and the shooter's own turrets there, Career/Turrets, are no wall to their rounds.)
	local things = Game.Brawl and Game.Brawl.things
	for _, x in if things then things.own(shooter) else {} do
		table.insert(ignore, x)
	end
	local npcs = if Game.Bystanders then Game.Bystanders.shootable() else {} -- (down ones too)
	for _ = 1, (opts and opts.passes) or 12 do
		castParams.FilterDescendantsInstances = ignore
		local r = workspace:Raycast(from, reach, castParams)
		if not r then
			return nil
		end
		local part = r.Instance
		local kind, who = owner(part, npcs)
		if kind == "Minion" and who:GetAttribute("MinionState") == "Dead" then
			table.insert(ignore, who) -- (a body still settling: past it)
			continue
		end
		if kind then
			return { kind = kind, part = part, position = r.Position, normal = r.Normal, who = who }
		end
		-- (A car: its Hull is invisible, and doesn't collide while it's driven.)
		local car = carOf(part)
		if car then
			return { kind = "Car", part = part, position = r.Position, normal = r.Normal, who = car }
		end
		local glass = if opts and opts.glass then opts.glass else Gun.glassHit
		if glass and part.CanCollide then
			local ok, through = pcall(glass, part, r.Position, r.Normal, shooter, reach.Unit)
			if ok and through then
				table.insert(ignore, part) -- (a hole in it, and on)
				continue
			end
		end
		if part.CanCollide and part.Transparency < 0.9 then
			return { kind = "World", part = part, position = r.Position, normal = r.Normal, who = nil }
		end
		table.insert(ignore, part)
	end
	return nil
end

Gun.cast = cast -- (Career/Arms: the fire staff's bolt takes the same path)

-- A car took `amount` of a player's weapons (a round, a fire bolt, a bat): FreeCar.weaponHit on
-- the part that was hit. FreeCar blows it once that passes its hp (a dead engine at the first hit).
-- Not a FreeCar's: a Gun.carTarget's, if it's one of theirs.
-- `what` (2026-12-17, Shared.Vehicles' ONLY_ATTACKS): which weapon, for the car's own account of
-- what hit it (`night career carlog`) and, when it's one of Vehicles.Wreck.Lights (the stream, a
-- glob, a fire bolt, a molotov), for the fire it leaves on the car to count as that player's on
-- it. Not given: what `by` has in hand as it lands (right for anything that strikes at once).
function Gun.carHit(part: Instance, amount: number, by: Player?, what: string?)
	if amount <= 0 then
		return
	end
	if what == nil and by and Game and Game.Items and typeof(Game.Items.equipped) == "function" then
		local ok, held = pcall(Game.Items.equipped, by)
		what = if ok and typeof(held) == "string" then held else nil
	end
	local fc = freeCar()
	if fc and typeof(fc.weaponHit) == "function" then
		local ok, res = pcall(fc.weaponHit, part, amount, by, what)
		if not ok then
			warn("[Gun] a car hit failed:", res)
		elseif res then
			return
		end
	end
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		local tag = targetTag(model)
		if tag then
			local ok, err = pcall(carTargets[tag], model, amount, by, what)
			if not ok then
				warn("[Gun] a car hit failed:", err)
			end
			return
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
end

-- What a hit on the teacher did (Monster's shot), told to the shooter in one quiet line. The
-- rest ("Reeling" / "Down": he's reeling or on the ground already, "None") go unsaid.
local MONSTER_LINES = {
	Downed = "He's down. He won't stay down. Go.",
	Stunned = "He's reeling. Run.",
	Freed = "He let go. Run.",
	Flinch = "He flinched.",
	Shrug = "He shrugs it off.",
	Held = "He won't let go.",
}
local lastLine: { [Player]: { text: string, t: number } } = {}
local thudAt: { [Player]: number } = {}
local BURST_THUD = 0.12

local function monsterLine(shooter: Player, outcome: string)
	local text = MONSTER_LINES[outcome]
	if not text then
		return
	end
	-- (A burst is one line, not nine: a repeat waits 3 s, anything else 0.8 s, except the news
	-- that he's down or let go.)
	local t = os.clock()
	local last = lastLine[shooter]
	local urgent = outcome == "Downed" or outcome == "Stunned" or outcome == "Freed"
	if last and not urgent and (t - last.t < 0.8 or (last.text == text and t - last.t < 3)) then
		return
	end
	lastLine[shooter] = { text = text, t = t }
	notify(shooter, text, QUIET)
end

-- The teacher (any of the night's monsters) took a round: he can't be hurt, but it tells
-- (Monster's shot: a flinch, a stun, a friend torn free). Returns what it did.
local function hitMonster(
	shooter: Player,
	model: Model,
	part: BasePart?,
	at: Vector3,
	gun,
	from: Vector3,
	opts: any?,
	burst: boolean?
): string
	-- (A burst's rounds thud at most every BURST_THUD, not each.)
	local t = os.clock()
	if not burst or t - (thudAt[shooter] or -1) >= BURST_THUD then
		thudAt[shooter] = t
		Net.Event:FireAllClients("Sfx", "Slap", at, { PlaybackSpeed = 0.32, Volume = 0.9 })
	end
	local outcome = "None"
	for _, inst in Game.Monster.all() do
		if inst.model() == model then
			outcome = inst.shot(shooter, gun, part, from, opts)
			break
		end
	end
	monsterLine(shooter, outcome)
	return outcome
end

local function knock(gun, look: Vector3): Vector3
	local push = Vector3.new(look.X, 0, look.Z)
	push = if push.Magnitude > 0.1 then push.Unit else Vector3.zero
	return push * gun.Force + Vector3.new(0, gun.Lift, 0)
end

-- A friend in the same place as you (lobby with lobby, survivors with survivors): flat on their
-- back from across the room, and not a scratch. True if they went down. (Not out of something's
-- grip: that's the struggle's business, server/Struggle. Not with friendly fire off, server/
-- Harm: the round stops on them and does nothing, a "Body" to the clients.)
local function hitFriend(shooter: Player, victim: Player, gun, look: Vector3): boolean
	if
		not Game.Items.canAct(victim)
		or victim:GetAttribute("Status") ~= shooter:GetAttribute("Status")
		or victim:GetAttribute("Grabbed")
		or Harm.spares(shooter, victim)
	then
		return false
	end
	return Game.Items.ragdoll(victim, knock(gun, look), Config.BatRagdollTime, shooter.DisplayName, "Gun")
end

-- What one round did to whatever it hit: ("Miss" | "World" | "Minion" | "Friend" | "Body" |
-- "Monster" | "Bystander", the friend's name). A car reads "World" to the clients.
-- `burst`: one of a burst gun's rounds (the minigun): a creature is knocked back at most every
-- BURST_KNOCK by them, and only nudged along the ground (the rest of its rounds just hurt), and the
-- thud on the teacher is shared.
local knockAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local BURST_KNOCK = 0.15

-- A round in the head: the head itself, or a hat or hair on it (an officer's cap took every one
-- of them as a body shot).
local function headshot(model: Model, part: BasePart, at: Vector3): boolean
	if part.Name == "Head" then
		return true
	end
	local head = model:FindFirstChild("Head") :: BasePart?
	if not head or not head:IsA("BasePart") then
		return false
	end
	if part:FindFirstAncestorOfClass("Accessory") ~= nil and (at - head.Position).Magnitude < head.Size.Magnitude then
		return true
	end
	-- (Something wrapped round the head, a hood, or a robe split over the whole body as the
	-- cultist's LeftUpperLeg is: a hit at the head's height and no wider than it counts.)
	local l = head.CFrame:PointToObjectSpace(at)
	local reach = math.max(head.Size.X, head.Size.Z) * 0.75 + 0.2
	return l.Y >= -head.Size.Y * 0.5 and l.Y <= head.Size.Y * 0.5 + 1 and Vector2.new(l.X, l.Z).Magnitude <= reach
end

local function resolve(
	player: Player,
	gun,
	hit: Hit?,
	look: Vector3,
	from: Vector3,
	inRound: boolean,
	burst: boolean
): (string, string?)
	if not hit then
		return "Miss", nil
	end
	local landed = Gun.landed
	if landed and inRound then
		task.spawn(landed, player, hit.position, from) -- (its own thread: nothing of the hook's holds the round up)
	end
	local what = hit.kind
	if hit.kind == "Minion" then
		if inRound and Game.Minions then
			local damage = if headshot(hit.who, hit.part, hit.position) then gun.HeadDamage else gun.Damage
			-- (Said it was a bullet: a kind's onHurt can take it differently from a bat.)
			local opts: { [string]: any } = { source = "Gun", gun = gun.Id }
			if burst then
				local t = os.clock()
				if t - (knockAt[hit.who] or -1) < BURST_KNOCK then
					opts.burn = true -- (Minions: the damage with no knock, stagger or thud of its own)
				else
					knockAt[hit.who] = t
					opts.rapid = true -- (Minions: a small knock, no lift: a full one each time juggles it)
				end
			end
			Game.Minions.damage(hit.who, from, damage, player, opts)
		end
	elseif hit.kind == "Player" then
		if Game.Brawl and Game.Brawl.on() then
			return Game.Brawl.shot(player, hit, gun, headshot), nil -- (a town brawl: the round hurts)
		end
		if hitFriend(player, hit.who, gun, look) then
			return "Friend", hit.who.DisplayName
		end
		return "Body", nil -- (hiding, down already, or somewhere else entirely)
	elseif hit.kind == "Monster" then
		hitMonster(player, hit.who, hit.part, hit.position, gun, from, nil, burst)
	elseif hit.kind == "Bystander" then
		-- (Knocked flat, unless the night says otherwise: Bystanders' onShot.)
		-- (A headshot tells its onShot: Career's people take more of it.)
		Game.Bystanders.shot(hit.who, from, player, knock(gun, look), headshot(hit.who, hit.part, hit.position))
	elseif hit.kind == "Car" then
		if inRound then
			local mult = if Vehicles.Wreck and Vehicles.Wreck.GunMult then Vehicles.Wreck.GunMult else 4
			Gun.carHit(hit.part, gun.Damage * mult, player)
		end
		what = "World"
	end
	return what, nil
end

-- (Career/Chopper: a round from its pods lands as one from a gun in their hands. Gun.mounted is
-- that gun while it lands, for what asks which gun it was: Career/CopTiers' plate.)
Gun.resolve = resolve

-- A round's line: up to `degrees` off `look`, evenly over the cone.
local spreadRng = Random.new()
local function spread(look: Vector3, degrees: number): Vector3
	if degrees <= 0 then
		return look
	end
	local up = if math.abs(look.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt(Vector3.zero, look, up)
	local a = spreadRng:NextNumber(0, math.pi * 2)
	local r = math.rad(degrees) * math.sqrt(spreadRng:NextNumber())
	return (cf * CFrame.Angles(math.sin(a) * r, math.cos(a) * r, 0)).LookVector
end

-- (Career/Arsenal: its guns' rays and bolts land as rounds do, Gun.resolve above with Gun.mounted
-- the row, and scatter as the minigun's.)
Gun.spread = spread

-- The shotgun's pellets (Config.Guns .Shot, Career's SHOTGUN_FOR_SALE): `gun`'s row as one of
-- them lands `d` studs out. Whole to its Falloff.Near, falling evenly to Falloff.Least of its
-- Damage, HeadDamage and StunHit at Falloff.Far, in tenths (one row a step, made once).
local faded: { [any]: { [number]: any } } = {}
local function fade(gun: any, d: number): any
	local f = gun.Falloff
	if typeof(f) ~= "table" then
		return gun
	end
	local k = math.clamp((d - f.Near) / math.max(f.Far - f.Near, 1), 0, 1)
	local share = math.floor((1 - (1 - f.Least) * k) * 10 + 0.5) / 10
	if share >= 1 then
		return gun
	end
	local rows = faded[gun]
	if not rows then
		rows = {}
		faded[gun] = rows
	end
	local row = rows[share]
	if not row then
		row = table.clone(gun)
		row.Damage = gun.Damage * share
		row.HeadDamage = gun.HeadDamage * share
		row.StunHit = gun.StunHit * share
		rows[share] = row
	end
	return row
end
-- (Studio, `night career shotgun`: the last shell's account, a line a pellet.)
Gun.lastShell = nil :: { [string]: any }?

-- Multishot (Shared.CareerPerks' Multi, 2026-12-18: "you shoot two bullets at once they make a
-- spread though, so not same direction, but close ... maybe to even 10 shots per shot, and it
-- still costs only 1 bullet"). A pull that would fire `base` lines fires `want` = base × the
-- perk's projectiles. What that costs is held down here: a pull casts PullRays lines at the most
-- and a player SecondRays a second (a bank that fills at that rate, half a second of it at the
-- most), never fewer than `base`; when fewer than `want` go, each line carries the damage of the
-- ones that didn't (`fold`: the row with its Damage, HeadDamage and StunHit × want / lines, named
-- for whoever asks which gun it was, as the shotgun's faded pellets are), so a pull can do what
-- it would have. The lines drawn are cut before the damage is: Tracers a second (multiTracers).
local MULTI = Perks.Rows.Multi
local rayBank: { [Player]: { at: number, left: number } } = setmetatable({}, { __mode = "k" }) :: any
local function multiRays(player: Player, base: number, want: number, t: number): number
	if want <= base then
		return want
	end
	local bank = rayBank[player]
	if not bank then
		bank = { at = t, left = MULTI.SecondRays * 0.5 }
		rayBank[player] = bank
	end
	bank.left = math.min(MULTI.SecondRays * 0.5, bank.left + (t - bank.at) * MULTI.SecondRays)
	bank.at = t
	local rays = math.max(base, math.min(want, MULTI.PullRays, math.floor(bank.left)))
	bank.left = math.max(0, bank.left - rays)
	return rays
end

local folded: { [any]: { [number]: any } } = setmetatable({}, { __mode = "k" }) :: any
local function fold(gun: any, k: number): any
	local key = math.floor(k * 100 + 0.5)
	if key <= 100 then
		return gun
	end
	local rows = folded[gun]
	if not rows then
		rows = {}
		folded[gun] = rows
	end
	local row = rows[key]
	if not row then
		row = table.clone(gun)
		row.Damage = (gun.Damage or 0) * k
		row.HeadDamage = (gun.HeadDamage or 0) * k
		if typeof(gun.StunHit) == "number" then
			row.StunHit = gun.StunHit * k
		end
		rows[key] = row
	end
	return row
end

-- How many of a multiplied pull's lines are sent to be drawn: Tracers a second at the gun's own
-- pace in these hands, three at the least and twelve at the most.
local function multiTracers(player: Player, gun: any): number
	local gap = Config.holdGap(gun.Id, player) or Config.useGap(gun.Id, player)
	return math.clamp(math.floor(MULTI.Tracers * gap), 3, 12)
end
-- (Studio, `night career perks`: what multishot has cast and sent since `perks reset`.)
Gun.multiStats = { pulls = 0, want = 0, rays = 0, drawn = 0, since = os.clock() }

-- (Career/Arsenal: a charge called off gives `n` rounds back to the gun's cell and magazine.)
function Gun.refund(player: Player, gun, n: number)
	if Config.endless(player, gun) then
		return
	end
	local mag = Config.magRounds(player, gun)
	setRounds(player, gun, roundsOf(player, gun) + n)
	if mag then
		setMag(player, gun, mag + n)
	end
end

-- (Career/Arsenal: the Tesla gun's held discharge takes `n` more rounds of its cell and magazine.
-- False, and none taken, when there aren't that many in it.)
function Gun.spend(player: Player, gun, n: number): boolean
	if Config.endless(player, gun) or n <= 0 then
		return true
	end
	local mag = Config.magRounds(player, gun)
	local have = roundsOf(player, gun)
	if have < n or (mag and mag < n) then
		return false
	end
	setRounds(player, gun, have - n)
	if mag then
		setMag(player, gun, mag - n)
	end
	return true
end

-- The minigun's wind-up (Config.Guns .SpinUp). Each "Use" while it's held keeps it turning; a gap
-- of SPIN_GAP and it has to wind up again. True once it's up to speed; till then everyone else
-- hears it turn ("GunSpin", every quarter second).
type Spin = { id: string, since: number, last: number, told: number }
local spins: { [Player]: Spin } = {}
local SPIN_GAP = 0.3
local SPIN_SLACK = 0.15 -- (the client's clock leads by a ping: it may shoot a touch early)

local function spunUp(player: Player, gun, t: number): boolean
	local s = spins[player]
	if not s or s.id ~= gun.Id or t - s.last > SPIN_GAP then
		s = { id = gun.Id, since = t, last = t, told = -1 }
		spins[player] = s
	end
	s.last = t
	if t - s.since >= gun.SpinUp - SPIN_SLACK then
		return true
	end
	if t - s.told >= 0.25 then
		s.told = t
		Net.Event:FireAllClients("GunSpin", player, gun.Id)
	end
	return false
end

-- The rounds one use of `gun` takes from its magazine and its reserve: `n` (a burst gun's tick), or
-- as many as are left. Nil, and nothing taken, when it can't fire: it's empty (a dry click, for
-- everyone to hear), its magazine is out of it, or the magazine's empty and is now being changed.
local function take(player: Player, gun, from: Vector3, n: number): number?
	local have = roundsOf(player, gun)
	if have <= 0 then
		Net.Event:FireAllClients("GunFx", player, gun.Id, from, nil, "Dry")
		return nil
	end
	local mag = Config.magRounds(player, gun)
	if mag then
		if reloads[player] then
			return nil -- (the magazine's out of it)
		elseif mag <= 0 then
			Net.Event:FireAllClients("GunFx", player, gun.Id, from, nil, "Dry")
			Gun.reload(player) -- (the click on an empty one changes it)
			return nil
		end
		n = math.min(n, mag)
		setMag(player, gun, mag - n)
	end
	n = math.min(n, have)
	setRounds(player, gun, have - n)
	return n
end

-- (The clone ring, Shared.BrawlClones, 2026-12-17: the shot itself, below Gun.use, which checks
-- the click and then has a wearer's clones fire the same again. false: the click was good and
-- nothing went, a gun still winding up or one with a pace of its own: nothing for a clone either.)
local shoot: (Player, any, Vector3, Vector3, boolean, number, any) -> boolean?

-- Studio's check (the debug `career brawlguns gap`): over the clicks since `reset`, how far the
-- eye a client said it fired from was from where the server had that player's head at the time:
-- how far behind the shooter the server's own start of a shot is.
local originGap = { n = 0, last = 0, most = 0, sum = 0 }
function Gun.originGap(reset: boolean?): string
	local line = string.format(
		"%d clicks · the client's eye from the server's head: %.1f studs on average, %.1f at the most, %.1f the last",
		originGap.n,
		originGap.sum / math.max(originGap.n, 1),
		originGap.most,
		originGap.last
	)
	if reset then
		originGap.n, originGap.last, originGap.most, originGap.sum = 0, 0, 0, 0
	end
	return line
end

-- From Items.use while gun `id` is equipped.
function Gun.use(player: Player, id: string, lookValue: any, originValue: any)
	local gun = Config.Guns[id]
	local Items = Game.Items
	if
		not gun
		or not Items.canAct(player)
		or player:GetAttribute("Ragdoll")
		or player:GetAttribute("InCutscene")
		-- (In his grip it's the struggle or nothing: server/Struggle. Seized by a creature, Minions'
		-- finisher, you can still shoot your way free.)
		or (player:GetAttribute("Grabbed") and not player:GetAttribute("Finisher"))
	then
		return
	end
	if Items.equipped(player) ~= id or not Game.Data.ownsGear(player, id) then
		return
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- (A moped's saddle is the one seat a gun's fired from: Career/Moped marks its seats GunSeat.
	-- 2026-12-15, the owner: "you can shoot from it, like do drive bys while riding it".)
	if not head or not humanoid or (humanoid.SeatPart and not humanoid.SeatPart:GetAttribute("GunSeat")) then
		return -- (not from a seat: a car, the lobby's logs)
	end
	local t = os.clock()
	if (nextShot[player] or 0) > t then
		return
	end
	-- (One gun in hand at a time, so one clock; a fast gun's slack is held to a share of its own.)
	-- (`player`: Shared.CareerPerks' Rate, "Hair trigger": a quicker gun in these hands is held to
	-- its own quicker gap, so the shots the perk bought aren't turned away here.)
	nextShot[player] = t + Config.serverGap(id, player)
	noteUse(player, id)
	if Game.Brawl then
		Game.Brawl.attacked(player) -- (a town brawl: firing ends the protection you came back with)
	end
	-- Only trust a sane unit vector.
	local look = head.CFrame.LookVector
	if typeof(lookValue) == "Vector3" and lookValue.Magnitude > 0.5 and lookValue.Magnitude < 1.5 then
		look = lookValue.Unit
	end
	-- The camera's ray runs through the head in first and third person alike: start where it
	-- passes the head, so the shot lands right on the crosshair.
	local from = head.Position
	if STUDIO and typeof(originValue) == "Vector3" then
		-- (Studio's check, Gun.originGap: how far the eye the client fired from is from where
		-- this side has their head. Nothing is decided by it.)
		local gap = (originValue - from).Magnitude
		originGap.n += 1
		originGap.last = gap
		originGap.most = math.max(originGap.most, gap)
		originGap.sum += gap
	end
	if typeof(originValue) == "Vector3" and (originValue - from).Magnitude < 24 then
		local onRay = originValue + look * math.max(0, (from - originValue):Dot(look))
		if (onRay - from).Magnitude < 1.5 then
			from = onRay
		elseif player:GetAttribute("Finisher") and (originValue - from).Magnitude < 12 then
			-- Seized: the kill cam is on its face (client/EnemyFX), off your head's line. The shot
			-- goes from the camera, point-blank into what you're looking at.
			from = originValue
		end
	end
	local inRound = player:GetAttribute("Status") == "Alive"
	-- (Shared.Economy's AMMO: the fire guns and the staff use rounds too, a glob, a tick of the
	-- stream or a bolt each. They never did: Unlimited rows, so always endless here.)
	if (gun.Flame or gun.Bolt) and not Config.endless(player, gun) and not take(player, gun, from, 1) then
		return
	end
	if shoot(player, gun, from, look, inRound, t, originValue) == false then
		return
	end
	Clones.gun(player, gun, from, look, function(f: Vector3, l: Vector3)
		shoot(player, gun, f, l, inRound, t, nil)
	end)
end

-- The shot: `gun` fired from `from` along `look`, the click checked (Gun.use; and again for each
-- clone of a clone ring's wearer, from the clone's place).
shoot = function(player: Player, gun: any, from: Vector3, look: Vector3, inRound: boolean, t: number, originValue: any)
	local id = gun.Id
	if gun.Flame then
		if gun.Lob then
			Flame.lob(player, gun, from, look, inRound, originValue) -- (the napalm: one glob)
		else
			Flame.fire(player, gun, from, look, inRound) -- (the flamethrower: a tick of its stream)
		end
		return
	end
	if gun.Bolt then
		local fly = Gun.bolt
		if fly then
			local ok, err = pcall(fly, player, gun, from, look, inRound)
			if not ok then
				warn("[Gun] the " .. id .. "'s bolt failed:", err)
			end
		end
		return
	end
	if gun.SpinUp and not spunUp(player, gun, t) then
		return false -- (still winding up: no rounds yet)
	end
	local n = math.max(1, gun.Pellets or 1)
	if not Config.endless(player, gun) then -- (its own Unlimited, or a tester's pistol)
		local took = take(player, gun, from, n)
		if not took then
			return
		end
		n = took
	end
	-- (Shared.CareerPerks' Multi: projectiles for each round taken. 1 with none of the perk, for
	-- every gun that doesn't fire rounds or pellets, and in a town brawl.)
	local multi = Perks.shots(player, gun)
	if gun.Arsenal then
		local fire = Gun.arsenalFor[gun.Arsenal] or Gun.arsenal
		if fire then
			local ok, err = pcall(fire, player, gun, from, look, inRound, n)
			if not ok then
				warn("[Gun] the " .. id .. "'s shot failed:", err)
			elseif err == false then
				return false -- (its hook took nothing: a pace of its own, Career/BrawlWeird's)
			end
		end
		return
	end
	local burstGun = if gun.Pellets or gun.SpinUp or gun.Shot then true else false
	if burstGun or multi > 1 then
		-- A burst gun: every round of the tick on its own line, one event for all of them.
		-- (The shotgun, .Shot: one shell was taken, and it's that many pellets. Each lands as a
		-- round of its row as it is that far out, `fade`, named for whoever asks which gun it
		-- was: an officer's plate, Career/CopTiers, would read the whole row in their hands.)
		-- (Multishot, above: `want` lines for the rounds taken, `rays` of them cast, each worth
		-- `worth` of a line. A gun that fires one round a pull, the pistol and the AK-47, comes
		-- here with the perk: its first line is the aim itself and goes out as the "GunFx" it
		-- always was, the rest fan round it and go as a "GunBurst" marked 2: lines only.)
		local base = if gun.Shot then gun.Shot else n
		local want = base * multi
		local rays = multiRays(player, base, want, t)
		local worth = want / rays
		local fanned = multi > 1
		local hits = {}
		local shell: { any }? = if gun.Shot and STUDIO then {} else nil
		-- (Whoever a pellet of this shell has struck: one it kills is no longer a person to the
		-- pellets behind it, and they'd each leave a bullet hole on the body as on a wall.)
		local struck: { [Instance]: boolean } = {}
		for i = 1, rays do
			local straight = not burstGun and i == 1
			local dir = if straight then look else spread(look, if burstGun then gun.Spread or 0 else MULTI.Spread)
			local hit = cast(player, from, dir * gun.Range)
			local row = if gun.Shot and hit then fade(gun, (hit.position - from).Magnitude) else gun
			row = fold(row, worth)
			local what: string, victimName: string? = "Miss", nil
			local onBody = false
			if gun.Shot and hit and hit.kind == "World" then
				for model in struck do
					if hit.part:IsDescendantOf(model) then
						onBody = true
						break
					end
				end
			end
			if onBody then
				what = "Body"
			elseif gun.Shot then
				if hit and (hit.kind == "Bystander" or hit.kind == "Minion") and typeof(hit.who) == "Instance" then
					struck[hit.who] = true
				end
				local was = Gun.mounted
				Gun.mounted = row
				local ok, a, b = pcall(resolve, player, row, hit, dir, from, inRound, true)
				Gun.mounted = was
				if ok then
					what, victimName = a, b
				else
					warn("[Gun] a pellet of the " .. id .. " failed:", a)
				end
			elseif row ~= gun then
				-- (A folded line: named, as a pellet is, so its damage is the row's and not the
				-- gun's in their hands.)
				local was = Gun.mounted
				Gun.mounted = row
				local ok, a, b = pcall(resolve, player, row, hit, dir, from, inRound, burstGun or i > 1)
				Gun.mounted = was
				if ok then
					what, victimName = a, b
				else
					warn("[Gun] a round of the " .. id .. " failed:", a)
				end
			else
				what, victimName = resolve(player, gun, hit, dir, from, inRound, burstGun or i > 1)
			end
			if straight then
				-- (The pull's own round, as it always went out: client/Gun and Career/People read it.)
				local to = if hit then hit.position else from + dir * gun.Range
				Net.Event:FireAllClients(
					"GunFx",
					player,
					id,
					from,
					to,
					what,
					hit and hit.normal,
					victimName,
					if hit and what == "World" then hit.part else nil
				)
				continue
			end
			if shell then
				table.insert(shell, {
					what = what,
					studs = if hit then (hit.position - from).Magnitude else nil,
					damage = row.Damage,
					head = row.HeadDamage,
					after = onBody, -- (on a body an earlier pellet of the shell put down: nothing)
				})
			end
			table.insert(hits, {
				to = if hit then hit.position else from + dir * gun.Range,
				what = what,
				normal = hit and hit.normal,
				victim = victimName,
				part = if hit and what == "World" then hit.part else nil, -- (client/Gun: a hole in it)
			})
		end
		if shell then
			Gun.lastShell = { by = player.Name, at = os.clock(), pellets = shell }
		end
		if fanned then
			-- (The lines drawn are cut first: the damage above is whole whatever is sent.)
			local keep = multiTracers(player, gun)
			for i = #hits, keep + 1, -1 do
				hits[i] = nil
			end
			local stats = Gun.multiStats
			stats.pulls += 1
			stats.want += want
			stats.rays += rays
			stats.drawn += #hits + (if burstGun then 0 else 1)
		end
		-- (The fifth word, client/Gun: 1 a multiplied burst, a line for every hit sent; 2 the fan
		-- round a single round that has gone out as its own "GunFx": lines only.)
		Net.Event:FireAllClients(
			"GunBurst",
			player,
			id,
			from,
			hits,
			if not fanned then nil elseif burstGun then 1 else 2
		)
		if inRound and (not burstGun or t >= (nextNoise[player] or 0)) then
			nextNoise[player] = t + (gun.NoiseGap or 0)
			Game.Noise.emit(from, gun.Noise, "Gunshot", player)
		end
		return
	end
	local hit = cast(player, from, look * gun.Range)
	local to = if hit then hit.position else from + look * gun.Range
	local what, victimName = resolve(player, gun, hit, look, from, inRound, false)
	-- (The part a "World" round struck goes with it: client/Gun leaves a hole in it.)
	local struck = if hit and what == "World" then hit.part else nil
	Net.Event:FireAllClients("GunFx", player, id, from, to, what, hit and hit.normal, victimName, struck)
	if inRound then
		Game.Noise.emit(from, gun.Noise, "Gunshot", player) -- the teacher, the minions, night hooks
	end
end

-- Buying, finding rounds ------------------------------------------------------------------------

-- Which hotbar slot gun `id` sits in (the flashlight and the bat, then each gun owned).
local function slotOf(player: Player, id: string): number
	local slot = 2
	for _, gun in Config.Gear do
		if Game.Data.ownsGear(player, gun.Id) then
			slot += 1
		end
		if gun.Id == id then
			break
		end
	end
	return slot
end

-- In a Career round nothing's bought but at the base computer: a buy here is the store's
-- (Career/Upgrades' Game.CareerShop.order, which takes it only on the computer). True if it was.
local function careerOrder(player: Player, kind: string, id: any, count: any?): boolean
	if not CareerShared.inRound(player) then
		return false
	end
	local shop = Game.CareerShop
	if shop and typeof(shop.order) == "function" then
		shop.order(player, kind, id, count) -- (`count`: rounds in bulk, how many boxes)
	end
	return true
end

-- A gun from the buy confirm ("BuyGear"): once, for good, with its own Rounds into the pocket.
function Gun.buy(player: Player, id: any)
	if careerOrder(player, "Gun", id) then
		return
	end
	local gun = typeof(id) == "string" and Config.Guns[id]
	if not gun then
		return
	end
	local t = os.clock()
	if (nextBuy[player] or 0) > t then
		return
	end
	nextBuy[player] = t + 1
	if Game.Data.ownsGear(player, gun.Id) then
		notify(player, "It's already yours.", WARN)
		return
	end
	-- (Config.LobbyBare: nothing's sold in the lobby.)
	if Config.lobbyBare(player) then
		notify(player, "The store is at base camp.", WARN)
		return
	end
	-- (A night's own gun, Career's minigun and fire staff: on sale only on that night.)
	if not Config.gearOnSale(player, gun.Id, Net.gameState():GetAttribute("Mode")) then
		notify(player, "That's only sold for the night shift.", WARN)
		return
	end
	if not Game.Data.spend(player, gun.Price) then
		-- (Not said when it came by the Robux offer: server/Trolls.short keeps the price.)
		if not Game.Trolls.short(player, gun.Price) then
			notify(player, "Not enough cash.", WARN)
		end
		return
	end
	Game.Data.giveGear(player, gun.Id)
	if gun.Unlimited then
		notify(player, string.format("Bought the %s.", gun.Name))
	elseif gun.AmmoAttr then
		Gun.fillBelts(player, gun.Id)
		notify(
			player,
			-- (Shared.Economy's AMMO: it comes full, and that's all it comes with)
			string.format(
				if Config.Economy.AMMO
					then "Bought the %s (%d rounds)."
					else "Bought the %s. A full belt every job (%d rounds).",
				gun.Name,
				gun.Belt or 0
			)
		)
	else
		Game.Data.addAmmo(player, gun.Rounds)
		notify(player, string.format("Bought the %s (%d rounds).", gun.Name, Game.Data.ammo(player)))
	end
	-- (The most a player spends at once: on the record now, not at the next autosave.)
	task.spawn(pcall, Game.Data.save, player)
end

-- A perk from the buy confirm ("BuyPerk": Config.Perks): once, for good.
function Gun.buyPerk(player: Player, id: any)
	if careerOrder(player, "Perk", id) then
		return
	end
	local perk = typeof(id) == "string" and Config.PerkById[id]
	if not perk then
		return
	end
	local t = os.clock()
	if (nextBuy[player] or 0) > t then
		return
	end
	nextBuy[player] = t + 1
	if Game.Data.ownsGear(player, perk.Id) then
		notify(player, "It's already yours.", WARN)
		return
	end
	-- (Config.LobbyBare: nothing's sold in the lobby.)
	if Config.lobbyBare(player) then
		notify(player, "The store is at base camp.", WARN)
		return
	end
	if not Game.Data.spend(player, perk.Price) then
		-- (Not said when it came by the Robux offer: server/Trolls.short keeps the price.)
		if not Game.Trolls.short(player, perk.Price) then
			notify(player, "Not enough cash.", WARN)
		end
		return
	end
	Game.Data.giveGear(player, perk.Id)
	notify(
		player,
		if perk.Id == "GunLight"
			then "Bought the gun light. F with a gun in your hands: full, low, off."
			else string.format("Bought the %s.", perk.Title)
	)
	task.spawn(pcall, Game.Data.save, player)
end

-- The gun light's setting ("GunLight", from UI/Hotbar's F with a gun that has the gun light in
-- hand, as it steps full → low → off): "Low" turns it down (player attribute GunLightLow:
-- client/Avatar dims the lamp for everyone, Config.lightReach drops the super bulb's reach),
-- anything else back up to full. On and off stay the light's own switch (FlashlightOn: Survivors'
-- "Flashlight", which is also the headlamp's "off till I say").
function Gun.setLight(player: Player, mode: any)
	-- (Config.LightSteps, 2026-12-14: the flashlight and the headlamp step too, so anyone may)
	if Config.LightSteps or Config.ownsPerk(player, "GunLight") then
		player:SetAttribute("GunLightLow", if mode == "Low" then true else nil)
	end
end

-- Studio (`night gunlight [full|low|off]`): the gun light fitted if it wasn't, and set as F would
-- set it; with no argument, just what it's at. Returns the state in a line.
function Gun.debugLight(player: Player, mode: any): string
	local want = if typeof(mode) == "string" then string.lower(mode) else nil
	local held = Game.Items.equipped(player)
	if want == "full" or want == "low" or want == "off" then
		if not Config.ownsPerk(player, "GunLight") then
			Game.Data.giveGear(player, "GunLight")
		end
		if want == "off" then
			player:SetAttribute("FlashlightOn", false)
		else
			Gun.setLight(player, if want == "low" then "Low" else "Full")
			if Config.lightSource(player, held) and (player:GetAttribute("Battery") or 0) > 0 then
				player:SetAttribute("FlashlightOn", true)
			end
		end
		if player:GetAttribute("CareerHeadlamp") == true then
			-- (as Survivors' "Flashlight": off, the headlamp stays off till it's switched on again)
			player:SetAttribute("CareerHeadlampOff", if want == "off" then true else nil)
		end
	end
	local on = player:GetAttribute("FlashlightOn") == true
	local low = player:GetAttribute("GunLightLow") == true
	return string.format(
		"gun light %s · holding %s (%s) · FlashlightOn %s · GunLightLow %s · reach x%s · headlamp off %s",
		if not on then "off" elseif low then "low" else "full",
		held,
		if Config.gunLight(player, held) then "its gun light" else "no gun light on it",
		tostring(on),
		tostring(low),
		tostring(Config.lightReach(player)),
		tostring(player:GetAttribute("CareerHeadlampOff") == true)
	)
end

-- Studio (`night rates [seconds]`): every weapon's pace (tap: the least seconds between two uses;
-- hold: between uses while it's held down; server: what the server holds it to), and `player`'s
-- uses the server let through in the last `seconds` (5; USES_KEPT at the most): how many of each,
-- how many a second over the time they span, and the shortest gap between two of them.
function Gun.rates(player: Player, seconds: number?): { [string]: any }
	local window = math.clamp(seconds or 5, 1, USES_KEPT)
	local weapons: { [string]: string } = {}
	local function add(id: string)
		if weapons[id] == nil and Config.isWeapon(id) then
			weapons[id] = string.format(
				"tap %.2f · hold %.2f · server %.2f",
				Config.useGap(id, player),
				Config.holdGap(id, player) or 0,
				Config.serverGap(id, player)
			)
		end
	end
	add("Bat")
	add(Config.Hands) -- (a punch: Config.Punch)
	for id in Config.Guns do
		add(id)
	end
	for id in Config.Items do
		add(id)
	end
	local t = os.clock()
	local accepted: { [string]: number } = {}
	local count, first, last, minGap = 0, t, t, math.huge
	for _, u in uses[player] or {} do
		if t - u.t <= window then
			accepted[u.id] = (accepted[u.id] or 0) + 1
			if count == 0 then
				first = u.t
			else
				minGap = math.min(minGap, u.t - last)
			end
			last = u.t
			count += 1
		end
	end
	local function round(x: number): number
		return math.floor(x * 1000 + 0.5) / 1000
	end
	return {
		Seconds = window,
		Holding = Game.Items.equipped(player),
		Weapons = weapons,
		Accepted = accepted,
		Count = count,
		PerSecond = if count > 1 and last > first then round((count - 1) / (last - first)) else 0,
		MinGap = if count > 1 then round(minGap) else 0,
	}
end

-- A box of rounds, offered when the pistol clicks empty ("BuyAmmo"): Config.AmmoPack, up to the
-- pocket's Config.MaxAmmo.
-- Config.bulkRounds: `mult` boxes of them (one of Shared.Economy's Bulk steps; nothing: one), the
-- free ones on top, for the truck's reserve: Config.bulkOffer's count and price, as the store's.
function Gun.buyAmmo(player: Player, mult: any?)
	if careerOrder(player, "Ammo", nil, mult) then
		return
	end
	local pack = Config.AmmoPack
	local t = os.clock()
	if (nextBuy[player] or 0) > t then
		return
	end
	nextBuy[player] = t + 0.5
	if Config.bulkRounds() then
		local gun = Config.Guns.Pistol
		local n, free, price = Config.bulkOffer(player, gun, mult)
		if not n or not free or not price then
			return -- (no such amount, or the truck hasn't the room: the card doesn't offer it)
		end
		if not Game.Data.spend(player, price) then
			-- (Not said when it came by the Robux offer: server/Trolls.short keeps the price.)
			if not Game.Trolls.short(player, price) then
				notify(player, "Not enough cash.", WARN)
			end
			return
		end
		Gun.stock(player, gun.Id, n + free)
		notify(
			player,
			if free > 0
				then string.format("Bought %d rounds, and %d free.", n, free)
				else string.format("Bought %d rounds.", n)
		)
		task.spawn(pcall, Game.Data.save, player)
		return
	end
	if Game.Data.ammo(player) + pack.Count > Config.MaxAmmo then
		notify(player, string.format("Pockets full (%d max).", Config.MaxAmmo), WARN)
		return
	end
	if not Game.Data.spend(player, pack.Price) then
		-- (Not said when it came by the Robux offer: server/Trolls.short keeps the price.)
		if not Game.Trolls.short(player, pack.Price) then
			notify(player, "Not enough cash.", WARN)
		end
		return
	end
	Game.Data.addAmmo(player, pack.Count)
	notify(player, string.format("Bought %d rounds.", pack.Count))
	task.spawn(pcall, Game.Data.save, player)
end

-- A gun found out there (a night's own find): yours until the night ends (Data.lendGear), with
-- `rounds` in it. Own one already? Then it's just the rounds. `found` opens the line.
function Gun.lend(player: Player, id: string, rounds: number, found: string)
	local gun = Config.Guns[id]
	if not gun then
		return
	end
	local owned = Game.Data.ownsGear(player, gun.Id)
	local added = Game.Data.addAmmo(player, rounds)
	if owned then
		notify(player, string.format("%s rounds for your %s (+%d).", found, gun.Name, added))
		return
	end
	Game.Data.lendGear(player, gun.Id)
	notify(
		player,
		string.format(
			"%s a %s (%d rounds). Yours tonight: slot %d.",
			found,
			gun.Name,
			Game.Data.ammo(player),
			slotOf(player, gun.Id)
		)
	)
end

-- Debug: gun `id` (nil = every one) for free. `rounds` sets the pocket (a belt-fed gun named by
-- `id`: its belt); nil adds that gun's own load (a belt-fed one: a full belt).
function Gun.grant(player: Player, id: string?, rounds: number?)
	local named = if id then Config.Guns[id] else nil
	for _, gun in Config.Gear do
		if not id or gun.Id == id then
			Game.Data.giveGear(player, gun.Id)
			if gun.AmmoAttr then
				setRounds(player, gun, if rounds and named then rounds else (gun.Belt or gun.Rounds or 0))
			elseif not rounds then
				Game.Data.addAmmo(player, gun.Rounds)
			end
		end
	end
	if rounds and not (named and named.AmmoAttr) then
		Game.Data.setAmmo(player, rounds)
	end
end

-- Debug (GigglesDebug "monster shoot"): one round from `id` (default the pistol) into the night's
-- main monster, from wherever `player` stands, as if it had hit him (`onHead`: in the head). It
-- costs no rounds and needs no line of sight, but is heard like a real shot, and it may hit him
-- while he has `player` in his grip (a friend's shot, for a solo test). Returns what it did.
function Gun.debugHit(player: Player, id: string?, onHead: boolean?): string
	local gun = Config.Guns[id or "Pistol"] or Config.Guns.Pistol
	local model = Game.Monster.model()
	local character = player.Character
	local from = character and character:GetPivot().Position
	if not model or not from then
		return "no monster (or no character)"
	end
	local part = (if onHead then model:FindFirstChild("Head") else nil) or model.PrimaryPart
	local at = if part and part:IsA("BasePart") then part.Position else model:GetPivot().Position
	local outcome = hitMonster(player, model, part :: BasePart?, at, gun, from, { debug = true })
	if player:GetAttribute("Status") == "Alive" then
		Game.Noise.emit(from, gun.Noise, "Gunshot", player)
	end
	return outcome
end

-- Debug: lose gun `id` (nil = both, and the rounds with them), to try buying it again.
function Gun.take(player: Player, id: string?)
	for _, gun in Config.Gear do
		if not id or gun.Id == id then
			Game.Data.giveGear(player, gun.Id, false)
			if gun.AmmoAttr then
				player:SetAttribute(gun.AmmoAttr, nil)
			end
		end
	end
	if not id then
		Game.Data.setAmmo(player, 0)
	end
end

-- Search's `{ ammo = n }`: the rounds are kept even without a gun, for when you buy one.
function Gun.foundAmmo(player: Player, n: number, text: string?, at: Vector3?)
	local armed = false
	for _, gun in Config.Gear do
		-- (A belt-fed gun has its own: pistol rounds are no use to it.)
		armed = armed or (Game.Data.ownsGear(player, gun.Id) and not gun.Unlimited and not gun.AmmoAttr)
	end
	local added = Game.Data.addAmmo(player, n)
	local line = text
	if not line then
		line = if not armed
			then "A box of rounds. Useless without a gun."
			elseif added > 0 then string.format("Found a box of rounds (+%d)", added)
			else string.format("Rounds, but your pockets are full (%d).", Config.MaxAmmo)
	end
	notify(player, line)
	if at then
		Net.Event:FireAllClients("Sfx", "AmmoBox", at, { Volume = 0.6 })
	end
end

-- A box of rounds lying out ---------------------------------------------------------------------
-- A small carton of pistol rounds, lid open and the brass showing, standing with its base centre
-- on `cf` (+Y up off whatever it rests on). E "Take" pockets its `rounds` (Gun.foundAmmo); with
-- full pockets it stays put for someone else. For what a night leaves lying out, or a dead
-- creature drops. Never collides, never blocks a ray.
local CARTON = Color3.fromRGB(118, 104, 76)
local CARTON_BAND = Color3.fromRGB(140, 52, 42)
local CASING = Color3.fromRGB(198, 162, 86)

function Gun.ammoBox(cf: CFrame, rounds: number, parent: Instance, onTaken: ((Player) -> ())?): Model
	local m = Instance.new("Model")
	m.Name = "BoxOfRounds"
	m:SetAttribute("Rounds", rounds)
	local function piece(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = at
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local body = piece("Box", Vector3.new(0.92, 0.4, 0.6), cf * CFrame.new(0, 0.2, 0), CARTON, Enum.Material.Cardboard)
	piece("Band", Vector3.new(0.94, 0.13, 0.62), cf * CFrame.new(0, 0.2, 0), CARTON_BAND, Enum.Material.SmoothPlastic)
	-- The lid, hinged along the back edge and folded open behind it.
	piece(
		"Lid",
		Vector3.new(0.92, 0.03, 0.6),
		cf * CFrame.new(0, 0.4, 0.3) * CFrame.Angles(math.rad(115), 0, 0) * CFrame.new(0, 0.015, -0.3),
		CARTON,
		Enum.Material.Cardboard
	)
	for _, x in { -0.27, 0, 0.27 } do
		for _, z in { -0.12, 0.1 } do
			local round = piece(
				"Round",
				Vector3.new(0.2, 0.1, 0.1),
				cf * CFrame.new(x, 0.42, z) * CFrame.Angles(0, 0, math.rad(90)),
				CASING,
				Enum.Material.Metal
			)
			round.Shape = Enum.PartType.Cylinder
			round.CastShadow = false
		end
	end
	m.PrimaryPart = body
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Take"
	prompt.ObjectText = "Box of rounds"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	local taken = false
	prompt.Triggered:Connect(function(player: Player)
		if taken or not m.Parent or player:GetAttribute("Status") ~= "Alive" or not Game.Survivors.isAlive(player) then
			return
		end
		if Game.Data.ammo(player) >= Config.MaxAmmo then
			notify(player, string.format("Your pockets are full (%d rounds).", Config.MaxAmmo), WARN)
			return
		end
		taken = true
		local at = body.Position
		m:Destroy()
		Gun.foundAmmo(player, rounds, nil, at)
		if onTaken then
			task.spawn(onTaken, player)
		end
	end)
	m.Parent = parent
	return m
end

-- Deal this round's boxes of rounds among `list` (Search containers; only the empty ones take
-- one). Call it after the night has dealt the rest of its loot, so nothing it placed moves: one
-- or two boxes, and one more with 3+ players. Its own dice, so a night's seeded Random never
-- shifts. Returns how many went in.
function Gun.scatter(list: { any }): number
	local roll = Random.new()
	local n = roll:NextInteger(1, 2) + (if #Game.Nights.participants() >= 3 then 1 else 0)
	local entries = {}
	for _ = 1, n do
		table.insert(entries, { ammo = Config.AmmoBox })
	end
	Game.Search.fillAmong(list, entries, roll)
	table.clear(placed)
	for _, c in list do
		if c.contents and c.contents.ammo then
			table.insert(placed, c)
		end
	end
	if RunService:IsStudio() then
		local where = {}
		for _, c in placed do
			table.insert(where, string.format("%s at %s", c.label, tostring(c.part.Position)))
		end
		print(string.format("[Gun] %d box(es) of rounds: %s", #placed, table.concat(where, "; ")))
	end
	return #placed
end

-- This round's boxes (debug `gun where`): { label, position, taken }, the containers'.
-- A night's own boxes of rounds (its Caches) for `gun where`: `list()` returns
-- { label, position, taken } entries, listed while that night is the round's.
local nightWhere: { [string]: () -> { any } } = {}
function Gun.addWhere(night: string, list: () -> { any })
	nightWhere[night] = list
end

function Gun.where(): { any }
	local out = {}
	for _, c in placed do
		table.insert(out, { label = c.label, position = c.part.Position, taken = c.searched })
	end
	local list = Game and Game.Round and nightWhere[Game.Round.mode]
	if list then
		local ok, more = pcall(list)
		for _, e in if ok and typeof(more) == "table" then more else {} do
			table.insert(out, e)
		end
	end
	return out
end

-- The inventory's picture of a gun that has no uploaded image (Config.IconImages): the gun's own
-- Creator Store model, a still copy in ReplicatedStorage.ItemModels.<Id> (the gun's frame: barrel
-- along -Z, up +Y, its grip on the origin) for client UI/ItemView to show. (As Career's loot: the
-- thing itself, no uploaded photo.) A part-built gun has no copy: its emoji stays.
local function publishModels()
	local folder = ReplicatedStorage:FindFirstChild("ItemModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ItemModels"
		folder.Parent = ReplicatedStorage
	end
	for _, gun in Config.Gear do
		local tpl = template(gun.Id)
		-- (The shotgun, .Pump: no store model and no picture, so the one built of parts above is
		-- its picture at the computer and on the hotbar, where its name alone would stand.)
		if not (tpl or gun.Pump) or Config.IconImages[gun.Id] or folder:FindFirstChild(gun.Id) then
			continue
		end
		local m = if tpl then tpl:Clone() else (Gun.replica(gun.Id))
		if not m then
			continue
		end
		strip(m)
		m.Name = gun.Id
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		m:PivotTo(CFrame.new())
		m.Parent = folder
	end
end

function Gun.init(game_)
	Game = game_
	Flame.init(Game)
	Game.Flame = Flame -- (debug: Flame.count / clear / debugLob)
	for _, gun in Config.Gear do
		if not gun.Arsenal then -- (a night's own gun builds its own: Career/Arsenal)
			Game.Items.registerProp(gun.Id, builder(gun))
		end
	end
	publishModels()
	-- A belt-fed gun (the minigun) comes with a full belt the moment it's yours (bought, loaded
	-- with the save, given), so the hotbar never reads 0 before the first job; taken away, so is
	-- its belt.
	local function watchBelts(p: Player)
		for _, gun in Config.Gear do
			if not gun.AmmoAttr then
				continue
			end
			local function sync()
				if Game.Data.ownsGear(p, gun.Id) then
					if p:GetAttribute(gun.AmmoAttr) == nil then
						Gun.fillBelts(p, gun.Id)
					end
				elseif p:GetAttribute(gun.AmmoAttr) ~= nil then
					p:SetAttribute(gun.AmmoAttr, nil)
				end
			end
			p:GetAttributeChangedSignal(Config.gearAttr(gun.Id)):Connect(sync)
			sync()
		end
	end
	Players.PlayerAdded:Connect(watchBelts)
	for _, p in Players:GetPlayers() do
		watchBelts(p)
	end
	-- The truck's reserve (Config.bulkRounds; Gun.topUp, at this file's head): a gun is filled from
	-- it whenever something that could let it changes: the reserve itself (an order, a record read),
	-- what the gun carries (a round fired beside the truck), the gun being theirs (bought again,
	-- its rounds waiting), sitting down at the truck's computer, where they are (back in the
	-- lobby) and the phase (the truck back at base). Gun.topUp does nothing where it shouldn't.
	if Config.bulkRounds() then
		local function watchReserve(p: Player)
			for _, gun in Config.Gear do
				if typeof(gun.Cap) == "number" then
					local function fill()
						Gun.topUp(p, gun.Id)
					end
					p:GetAttributeChangedSignal(Config.reserveAttr(gun)):Connect(fill)
					p:GetAttributeChangedSignal(gun.AmmoAttr or Config.AmmoAttr):Connect(fill)
					p:GetAttributeChangedSignal(Config.gearAttr(gun.Id)):Connect(fill)
				end
			end
			local function fillAll()
				Gun.topUp(p)
			end
			p:GetAttributeChangedSignal("AtComputer"):Connect(fillAll)
			-- (Shared.CareerPerks' Ammo bought: every gun carries more from this moment.)
			p:GetAttributeChangedSignal("Career" .. Perks.Rows.Ammo.Perk):Connect(fillAll)
			p:GetAttributeChangedSignal("Status"):Connect(fillAll)
			fillAll()
		end
		Players.PlayerAdded:Connect(watchReserve)
		for _, p in Players:GetPlayers() do
			watchReserve(p)
		end
		Net.gameState():GetAttributeChangedSignal("CareerPhase"):Connect(function()
			for _, p in Players:GetPlayers() do
				Gun.topUp(p)
			end
		end)
	end
	-- (Studio, for Gun.rates: the bat's and the axe's swings count too. "Swings" ticks up at each
	-- one the server lets through: Items, Career/Tools.)
	if STUDIO then
		local function watchSwings(p: Player)
			p:GetAttributeChangedSignal("Swings"):Connect(function()
				noteUse(p, Game.Items.equipped(p))
			end)
		end
		Players.PlayerAdded:Connect(watchSwings)
		for _, p in Players:GetPlayers() do
			watchSwings(p)
		end
	end
	Players.PlayerRemoving:Connect(function(p)
		uses[p] = nil
		nextShot[p] = nil
		nextBuy[p] = nil
		lastLine[p] = nil
		nextNoise[p] = nil
		thudAt[p] = nil
		spins[p] = nil
		reloads[p] = nil
		topping[p] = nil
	end)
end

return Gun
