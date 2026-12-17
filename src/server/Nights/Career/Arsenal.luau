-- ModuleScript → Server.Nights.Career.Arsenal
-- The arsenal: a player's own of every weapon the police's upper tiers carry. 2026-12-14, the owner:
-- "also all the new cop weapons we just added, the player should be able to unlock and use them
-- also, so lowkey, we might ahve a page 3 haha".
--
-- The switch and every number are in Shared.Nights.Career (ARSENAL, ARSENAL_GUNS, ARSENAL_GRENADE):
-- with it off this part isn't listed (Career/init) and nothing here runs. Eight are guns, rows as
-- Config.Guns' own, so the store, the save, a tester's kit, the "Bring tonight" boxes, the hotbar
-- and the two-handed hold are the game's (server/Gun, Data, Career/Upgrades, UI/Hotbar, client/
-- Avatar). server/Gun checks the click as for any gun (owned, in hand, on your feet, off its
-- cooldown; the wind-up, the cell and the magazine counted) and hands the shot here (Gun.arsenal):
--   Tesla    a charge, then bolts fanned round the aim: whatever one passes near is struck
--   Prism    a beam that breaks into rays, each a round
--   Caster   slow green bolts that burst
--   Lance    a flare, then a strike at the nearest thing in front of you
--   Rocket   a rocket: a blast where it lands
--   Bomb     a charge stood still, then a lobbed bomb: a huge blast, green fire after it
--   Laser    red bolts, as rounds (the laser auto rifle, and the laser minigun, whose bolts burn)
-- and the ninth, the plasma grenade, is thrown as the grenade is (Career/Grenades.toss).
-- What each looks like is the police's own: the gun in hand is Career/Armed's model of it, and
-- every shot is drawn by the clients' own code for the police's (the "CareerEnergy" and
-- "CareerCops" events, sent from here with the muzzle a player's hold puts it at).
-- What each does goes through the paths that were there: a round is server/Gun's (Gun.resolve:
-- creatures, the teacher, people by their night's onShot, so an officer's plate, field and suit
-- count as for any gun, a crewmate knocked flat, a car); a blast is Career/Grenades.explode
-- (everything a grenade reaches, its thrower too); fire is server/Flame's; a blow that floors is
-- Bystanders.bonk, a creature's stagger its own (Minions.damage); an officer's health is Career/
-- Cops.hurt. Off a job (base camp) a shot is its look and nothing more.
--
--   Arsenal.init(Game)            the hook, the held guns, their pictures
--   Arsenal.onRequest(p, value)   "Drive" { career = "Arsenal", look, origin }: where they're
--                                 looking as a charge ends; { career = "Grenade", kind =
--                                 "PlasmaGrenade", start, look }: the plasma grenade's throw
--   Arsenal.start / clear / stop  a job's start and end: nothing of the last one still flies
--   Arsenal.debug(d)              career arsenal [give | cells | numbers | near | fires | fire <id>
--                                 [officer | person | creature | car | copcar | heli] [studs]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Dodge = require(script.Parent.Parent.Parent.Dodge) -- (the dodge roll: the caster's burst misses someone mid-roll)
local Harm = require(script.Parent.Parent.Parent.Harm) -- (whose burst lands on a player: friendly fire)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the clone ring: a wearer's clones fire too)
local Armed = require(script.Parent.Armed)
local Handling = require(script.Parent.Handling)
local Storage = require(script.Parent.Storage)
local Split = require(script.Parent.ArsenalSplit) -- (ARSENAL_SPLIT: the shots breaking up)

local Arsenal = {}

local A: any = Shared.Arsenal -- (nil with ARSENAL off: nothing below is reached)
local GUNS: { any } = if A then A.Guns else {}
local NADE: any = if A then A.Grenade else nil
local G = Shared.Grenades or {}

local WINDOW_TAG = "CareerWindow"
local THROW_GAP = 0.8 -- seconds between two throws (the grenade's own)
local START_SLACK = 4 -- studs from your head a throw may start (more as you go faster: the grenade's)
local CAST_PASSES = 24 -- things a bolt may fly through in one step
-- Where client/Avatar holds each kind of gun, from the eyes along the aim (its GUN_HOLD): the
-- muzzle a shot's drawn from is this and the model's own tip.
local HOLD: { [string]: CFrame } = {
	Rifle = CFrame.new(0.3, -0.55, -0.85),
	Minigun = CFrame.new(0.34, -0.8, -0.6),
	NapalmLauncher = CFrame.new(0.5, -1.15, -0.95),
	FireStaff = CFrame.new(0.36, -0.62, -0.7),
}
local GUN_FRAME = CFrame.Angles(-math.pi / 2, 0, 0) -- (server/Gun's: the gun's frame in the hand)
local PLASMA = Color3.fromRGB(110, 255, 150)
local DARK = Color3.fromRGB(40, 41, 45)
local PLASMA_FIRE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(170, 255, 190)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(50, 255, 115)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 150, 70)),
})
local PLASMA_LIGHT = Color3.fromRGB(60, 255, 120)
local STILL_GREEN = Color3.fromRGB(35, 215, 85)
-- The bomb's fire: pools of the game's own (Flame.spill's radius), the middle then two rings.
local FIRE_POOLS = {
	{ at = 0, out = 0, n = 1, radius = 10 }, -- (at: of the way from FireWait to FireSpread)
	{ at = 0.4, out = 0.42, n = 5, radius = 8 }, -- (out: of FireReach, less the pool's own radius at the rim)
	{ at = 1, out = 0.8, n = 7, radius = 8 },
}

local Game: any = nil
local inited = false
local rng = Random.new()
local gs = Net.gameState()
local job = 0 -- (a job's start and end drop whatever's still in the air, charging or spreading)
local rows: { [string]: any } = {}
local tips: { [string]: Vector3 } = {} -- (a gun's muzzle in its grip frame: Armed.model's)
for _, row in GUNS do
	rows[row.Id] = row
end
-- What's in the air: id → { by, row, pos, vel, gravity, die, onEnd, job }. Stepped while there's any.
local shots: { [number]: any } = {}
local shotSeq = 0 -- (counted down: Career/Prism's own, on the same event, count up from 1)
local stepConn: RBXScriptConnection? = nil
-- Who's charging: { row, token, look, origin, at, live }.
local charges: { [Player]: any } = {}
local chargeSeq = 0
local lastThrow: { [Player]: number } = {}
local tally: { [string]: number } = {} -- (career arsenal: what's been fired and what it struck)

-- Helpers ----------------------------------------------------------------------------------------------

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function used(what: string, n: number?)
	tally[what] = (tally[what] or 0) + (n or 1)
end

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- `dir` turned `yaw` degrees about the up axis and tipped `pitch` degrees up (Career/Prism's).
local function swung(dir: Vector3, yaw: number, pitch: number): Vector3
	local out = CFrame.Angles(0, math.rad(yaw), 0):VectorToWorldSpace(dir)
	if pitch ~= 0 then
		local f = flat(out)
		local len = f.Magnitude
		if len > 0.01 then
			local up = math.atan2(out.Y, len) + math.rad(pitch)
			out = f.Unit * math.cos(up) + Vector3.new(0, math.sin(up), 0)
		end
	end
	return out.Unit
end

-- How near `p` is to the stretch from `a` to `b`, and the spot on it that's nearest.
local function nearOn(p: Vector3, a: Vector3, b: Vector3): (number, Vector3)
	local ab = b - a
	local len2 = ab:Dot(ab)
	local k = if len2 > 0.0001 then math.clamp((p - a):Dot(ab) / len2, 0, 1) else 0
	local at = a + ab * k
	return (p - at).Magnitude, at
end

local function characters(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- The world alone: not players, creatures, people or the fire.
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
wallParams.IgnoreWater = true

-- Everything that isn't the world: the players, the creatures, the teacher, the people, the fire.
local function bodies(): { Instance }
	local skip = characters()
	for _, name in { "Minions", "Flames" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	local B = Game and Game.Bystanders
	if B then
		for model in B.shootable() do
			table.insert(skip, model)
		end
	end
	local M = Game and Game.Monster
	if M and typeof(M.models) == "function" then
		for _, m in M.models() do
			table.insert(skip, m)
		end
	end
	return skip
end

local function refreshWalls()
	wallParams.FilterDescendantsInstances = bodies()
end

-- Something solid between `a` and `b` (refreshWalls first).
local function walled(a: Vector3, b: Vector3): Vector3?
	local d = b - a
	if d.Magnitude < 0.05 then
		return nil
	end
	local r = workspace:Raycast(a, d, wallParams)
	return if r then r.Position else nil
end

local function noise(at: Vector3, radius: number?, by: Player)
	if Game and Game.Noise and radius and radius > 0 then
		Game.Noise.emit(at, radius, "Gunshot", by)
	end
end

-- Where the gun's muzzle is as the clients hold it: the eyes at `from`, down `look`.
local function muzzleOf(row: any, from: Vector3, look: Vector3): Vector3
	local up = if math.abs(look.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local eye = CFrame.lookAt(from, from + look, up)
	local tip = tips[row.Id] or Vector3.new(0, 0.2, -2)
	local held = eye * (HOLD[row.HoldAs] or HOLD.Rifle)
	if row.HoldNudge then
		held *= CFrame.new(row.HoldNudge)
	end
	return held:PointToWorldSpace(tip)
end

-- ...and where something that flies leaves from: that muzzle, or the eyes when there's a wall
-- between the two (the barrel's through it).
local function leaveFrom(row: any, from: Vector3, look: Vector3): Vector3
	local at = muzzleOf(row, from, look)
	refreshWalls()
	return if walled(from, at) then from else at
end

-- A pane in a bolt's way: it breaks, and the bolt goes on (the fire staff's rule).
local function paneBreaker(by: Player, push: Vector3)
	return function(part: BasePart): boolean
		if CollectionService:HasTag(part, WINDOW_TAG) and not Handling.isBroken(part) then
			Handling.breakWindow(part, by, push)
			return true
		end
		return false
	end
end

-- `fn` run as a hit of `row`'s gun: named to whoever asks which gun it was (Gun.mounted, as the
-- helicopter's pods name theirs: an officer's plate, Career/CopTiers' armor, reads the gun in
-- their hands otherwise, and a bolt in the air can land after it's been put away).
local function named(row: any, fn: (...any) -> ...any, ...: any): (any, any)
	local Gun = Game.Gun
	local was = Gun.mounted
	Gun.mounted = row
	local ok, a, b = pcall(fn, ...)
	Gun.mounted = was
	if not ok then
		warn("[Career/Arsenal] the " .. tostring(row.Id) .. "'s hit failed:", a)
		return nil, nil
	end
	return a, b
end

-- A hit of server/Gun's on `model`, as a round that struck its middle would give.
local function hitOn(kind: string, model: Model, part: BasePart, dir: Vector3): any
	return { kind = kind, who = model, part = part, position = part.Position, normal = -dir }
end

-- Every creature and the teacher alive now, and every person not dead: { kind, model, part }.
-- (`by`: in a town brawl, Career/Brawl, whoever's firing: their rivals are targets too, "Player".)
local function targets(by: Player?): { any }
	local list = {}
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		if m:IsA("Model") and m:GetAttribute("Minion") and m:GetAttribute("MinionState") ~= "Dead" then
			local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				table.insert(list, { kind = "Minion", model = m, part = r })
			end
		end
	end
	local M = Game and Game.Monster
	if M and typeof(M.models) == "function" then
		for _, m in M.models() do
			local r = m:FindFirstChild("UpperTorso") or m.PrimaryPart
			if r and r:IsA("BasePart") then
				table.insert(list, { kind = "Monster", model = m, part = r })
			end
		end
	end
	local B = Game and Game.Bystanders
	if B then
		for model, root in B.shootable() do
			if not B.isDead(model) then
				table.insert(list, { kind = "Bystander", model = model, part = root })
			end
		end
	end
	local Br = Game and Game.Brawl
	for _, r in if Br and by then Br.rivals(by) else {} do
		table.insert(list, { kind = "Player", model = r.model, part = r.root })
	end
	return list
end

-- The held guns ------------------------------------------------------------------------------------------

-- The laser guns' red (Career/Lasers names it for the police's: the same here; amber with none named).
local function redden(m: Instance)
	local color = workspace:GetAttribute("PoliceLaserColor")
	if typeof(color) ~= "Color3" then
		return
	end
	for _, d in m:GetDescendants() do
		if (d:IsA("BasePart") and d.Material == Enum.Material.Neon) or d:IsA("PointLight") then
			(d :: any).Color = color
		end
	end
end

-- A part's middle and its size along the gun's own axes (`pivot`: the grip frame).
local function boxOf(pivot: CFrame, d: BasePart): (Vector3, Vector3)
	local c = pivot:ToObjectSpace(d.CFrame)
	local x, y, z = c.XVector * d.Size.X, c.YVector * d.Size.Y, c.ZVector * d.Size.Z
	return c.Position,
		Vector3.new(
			math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
			math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
			math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
		)
end

-- The casing dressed for whoever holds it (A.Dress; the owner: "ensure it looks good and not too
-- blocky or simplistic"). An officer's gun is seen across a street; yours is under your eye, from
-- behind, where its receiver and stock are two plain boxes. So, on the same model and from its own
-- parts' sizes: their tops rounded over, a ribbed rail along the receiver (or its top edges
-- rounded, where it has a rail or fins already), and three small lights in the gun's own colour.
local function dress(m: Model, handle: BasePart)
	local pivot = m:GetPivot()
	local core = m:FindFirstChild("Core", true)
	local glow = if core and core:IsA("BasePart") then core.Color else nil
	local topped = m:FindFirstChild("Fin", true) ~= nil or m:FindFirstChild("Rail", true) ~= nil
	local finned = m:FindFirstChild("Fin", true) ~= nil
	local finTop = -math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Fin" then
			local c, e = boxOf(pivot, d)
			finTop = math.max(finTop, c.Y + e.Y / 2)
		end
	end
	local function add(
		name: string,
		shape: Enum.PartType,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size
		p.Color = color
		p.Material = material
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = handle.Anchored
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = pivot * at
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		p.Parent = m
	end
	local along = CFrame.Angles(0, math.pi / 2, 0) -- (a cylinder's length down the barrel)
	local block, cyl = Enum.PartType.Block, Enum.PartType.Cylinder
	for _, d in m:GetDescendants() do
		local casing = d.Name == "Receiver" or d.Name == "Body"
		if not (d:IsA("Part") and d.Shape == block and (casing or d.Name == "Stock" or d.Name == "Cell")) then
			continue
		end
		local c, e = boxOf(pivot, d)
		if d.Name == "Cell" and c.Z < 0.2 then
			continue -- (a cell under the gun: not in your eye)
		end
		local w, h, len = e.X, e.Y, e.Z
		local top = c.Y + h / 2
		local crown = top
		if casing and topped then
			-- (Something sits on it already: its two top edges rounded instead.)
			local r = math.min(h * 0.3, w * 0.4)
			for _, side in { -1, 1 } do
				local at = CFrame.new(c.X + side * (w / 2 - r * 0.42), top - r * 0.42, c.Z) * along
				add("Shoulder", cyl, Vector3.new(len, r, r), at, d.Color, d.Material)
			end
		else
			add("Hump", cyl, Vector3.new(len, w, w), CFrame.new(c.X, top, c.Z) * along, d.Color, d.Material)
			crown = top + w / 2
		end
		if d.Name == "Receiver" and not topped then
			local run = len * 0.74
			local mid = c.Z - len * 0.07
			add(
				"Rail",
				block,
				Vector3.new(w * 0.42, 0.03, run),
				CFrame.new(c.X, crown - 0.004, mid),
				DARK,
				Enum.Material.Metal
			)
			local n = math.max(3, math.floor(run / 0.13))
			for i = 1, n do
				local z = mid - run / 2 + (i - 0.5) * run / n
				add(
					"Rib",
					block,
					Vector3.new(w * 0.58, 0.018, 0.035),
					CFrame.new(c.X, crown + 0.014, z),
					DARK,
					Enum.Material.Metal
				)
			end
		end
		if casing and glow and finned then
			-- (Fins: a bar of the gun's own light between each two, just under their tops, so from
			-- over it the block of fins is a lit grille and not a flight of black steps.)
			for i = 1, 3 do
				add(
					"Pip",
					block,
					Vector3.new(w * 0.6, 0.035, len * 0.06),
					CFrame.new(c.X, finTop - 0.04, c.Z + len * 0.2 * (i - 2)),
					glow,
					Enum.Material.Neon
				)
			end
		elseif casing and glow then
			for i = 1, 3 do
				-- (At the back of the casing's top.)
				local z = c.Z + len / 2 - 0.035 - (i - 1) * 0.045
				add(
					"Pip",
					block,
					Vector3.new(w * 0.3, 0.014, 0.03),
					CFrame.new(c.X, crown + 0.003, z),
					glow,
					Enum.Material.Neon
				)
			end
		end
	end
end

-- Armed's model of `row`'s gun, at a player's size: (model, grip, muzzle in the grip frame).
local function modelOf(row: any): (Model?, BasePart?, Vector3?)
	local ok, m, handle, tip = pcall(Armed.model, row.Built, row.Length)
	if not ok or not m or not handle or not tip then
		return nil, nil, nil
	end
	if A.Dress then
		local done, err = pcall(dress, m, handle)
		if not done then
			warn("[Career/Arsenal] the " .. row.Id .. "'s casing:", err)
		end
	end
	if row.Arsenal == "Laser" then
		redden(m)
	end
	return m, handle, tip
end

local function mark(part: BasePart, name: string, at: CFrame)
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = part.CFrame:ToObjectSpace(at)
	a.Parent = part
end

-- `row`'s gun into `character`'s hand, if it's theirs (one nobody owns isn't carried about unseen).
-- "Held<Id>" as every held prop is, and inside it the gun as an officer's is: a model "Gun" with
-- its "Core" (what client Career/Energy flares: the held model is handed to it in his place).
local function hold(character: Model, hand: BasePart, isR6: boolean, row: any)
	local owner = Players:GetPlayerFromCharacter(character)
	if not owner or not Game.Data.ownsGear(owner, row.Id) or character:FindFirstChild("Held" .. row.Id) then
		return
	end
	local m, handle, tip = modelOf(row)
	if not (m and handle and tip) then
		return
	end
	local held = Instance.new("Model")
	held.Name = "Held" .. row.Id
	held:SetAttribute("Item", row.Id)
	m.Name = "Gun"
	m:SetAttribute("Item", row.Id) -- (client/Avatar goes by each part's nearest model)
	local frame = (if isR6 then CFrame.new(0, -0.95, 0) else CFrame.new(0, -0.2, 0)) * GUN_FRAME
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
		end
	end
	local w = Instance.new("Weld")
	w.Name = "HeldGrip"
	w.Part0 = hand
	w.Part1 = handle
	w.C0 = frame
	w.C1 = handle.CFrame:ToObjectSpace(pivot)
	w.Parent = handle
	-- (client/Avatar's two hands: the grip, and under the barrel a little short of half way along.)
	mark(handle, "AimGrip", pivot)
	local reach = if row.HoldAs == "FireStaff" then 0.34 else 0.45
	mark(handle, "AimSupport", pivot * CFrame.new(0, tip.Y - 0.26, tip.Z * reach))
	mark(handle, "Muzzle", pivot * CFrame.new(tip))
	m.Parent = held
	held.Parent = character
end

local function handOf(character: Model): (BasePart?, boolean)
	local h = character:FindFirstChildOfClass("Humanoid")
	local isR6 = h ~= nil and h.RigType == Enum.HumanoidRigType.R6
	local hand = character:FindFirstChild(if isR6 then "Right Arm" else "RightHand")
	return (if hand and hand:IsA("BasePart") then hand else nil), isR6
end

-- One that becomes theirs later (bought, loaded with the save, given): into their hand then.
local function watch(p: Player)
	for _, row in GUNS do
		p:GetAttributeChangedSignal(Config.gearAttr(row.Id)):Connect(function()
			local c = p.Character
			if c and Game.Data.ownsGear(p, row.Id) then
				local hand, isR6 = handOf(c)
				if hand then
					local ok, err = pcall(hold, c, hand, isR6, row)
					if not ok then
						warn("[Career/Arsenal] the " .. row.Id .. " in hand failed:", err)
					end
				end
			end
		end)
	end
end

-- The plasma grenade in the hand: the grenade's shape, lit green.
local function holdGrenade(character: Model, hand: BasePart, isR6: boolean)
	local grip = if isR6 then CFrame.new(0, -1.0, -0.1) else CFrame.new(0, -0.35, -0.1)
	local _, piece = Game.Items.prop(character, NADE.item, hand, grip)
	local body =
		piece("Body", Vector3.new(0.62, 0.62, 0.62), CFrame.new(), PLASMA, Enum.Material.Neon, Enum.PartType.Ball)
	local glow = Instance.new("PointLight")
	glow.Color = PLASMA
	glow.Brightness = 1.6
	glow.Range = 9
	glow.Shadows = false
	glow.Parent = body
	local dark = Color3.fromRGB(44, 48, 46)
	for _, turn in { CFrame.Angles(0, 0, math.rad(90)), CFrame.Angles(0, math.rad(90), 0) } do
		piece("Band", Vector3.new(0.1, 0.66, 0.66), turn, dark, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	piece(
		"Cap",
		Vector3.new(0.16, 0.24, 0.24),
		CFrame.new(0, 0.36, 0) * CFrame.Angles(0, 0, math.rad(90)),
		dark,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
end

-- A still copy of each for the pictures (the hotbar's square, the store, the inventory; one dropped
-- on a job: Career/Storage): client UI/ItemView shows ReplicatedStorage.ItemModels.<id>.
local function publish()
	local folder = ReplicatedStorage:FindFirstChild("ItemModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ItemModels"
		folder.Parent = ReplicatedStorage
	end
	local function still(m: Model, name: string)
		m.Name = name
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		m.Parent = folder
	end
	for _, row in GUNS do
		local m, _, tip = modelOf(row)
		if m and tip then
			tips[row.Id] = tip
			if not folder:FindFirstChild(row.Id) then
				m:PivotTo(CFrame.new())
				still(m, row.Id)
			else
				m:Destroy()
			end
		end
	end
	for _, name in if NADE then { NADE.id, NADE.item } else {} do
		if not folder:FindFirstChild(name) then
			local m = Instance.new("Model")
			local ball = Instance.new("Part")
			ball.Name = "Body"
			ball.Shape = Enum.PartType.Ball
			ball.Size = Vector3.new(0.62, 0.62, 0.62)
			-- (A deeper green than the one in the hand: a picture has no glow, and the lit colour
			-- came out blue-white in the store's and the hotbar's.)
			ball.Color = STILL_GREEN
			ball.Material = Enum.Material.Neon
			ball.Parent = m
			for _, turn in { CFrame.Angles(0, 0, math.rad(90)), CFrame.Angles(0, math.rad(90), 0) } do
				local band = Instance.new("Part")
				band.Name = "Band"
				band.Shape = Enum.PartType.Cylinder
				band.Size = Vector3.new(0.1, 0.66, 0.66)
				band.Color = Color3.fromRGB(44, 48, 46)
				band.Material = Enum.Material.Metal
				band.CFrame = turn
				band.Parent = m
			end
			m.PrimaryPart = ball
			still(m, name)
		end
	end
end

-- In the air -----------------------------------------------------------------------------------------------
-- A bolt, a rocket, the bomb: a point stepped along its path every frame while there is one, along
-- server/Gun's cast (through every player and whatever you'd walk through; a pane breaks as it
-- gets there), ended by the first creature, person, car or solid thing, or its time. The clients
-- draw it from the same start, speed and fall (Career/Energy's "shot"), and are told where it ended.

local function finish(id: number, s: any, pos: Vector3, hit: any)
	shots[id] = nil
	Net.Event:FireAllClients("CareerEnergy", "shotEnd", id, pos)
	local dir = if s.vel.Magnitude > 0.1 then s.vel.Unit else Vector3.yAxis * -1
	local ok, err = pcall(s.onEnd, pos, hit, dir)
	if not ok then
		warn("[Career/Arsenal] the " .. s.row.Id .. "'s landing failed:", err)
	end
end

local function step(dt: number)
	local Gun = Game.Gun
	local now = os.clock()
	local any = false
	local skip = characters()
	for id, s in shots do
		if s.job ~= job or not s.by.Parent then
			shots[id] = nil
			Net.Event:FireAllClients("CareerEnergy", "shotEnd", id, s.pos)
			continue
		end
		any = true
		local from = s.pos
		local delta = s.vel * dt - Vector3.new(0, 0.5 * s.gravity * dt * dt, 0)
		s.vel -= Vector3.new(0, s.gravity * dt, 0)
		local hit = nil
		if delta.Magnitude > 0.001 then
			hit = Gun.cast(s.by, from, delta, {
				ignore = skip,
				passes = CAST_PASSES,
				glass = paneBreaker(s.by, delta.Unit * 60),
			})
		end
		if hit then
			finish(id, s, hit.position, hit)
		elseif now >= s.die then
			finish(id, s, from + delta, nil)
		else
			s.pos = from + delta
		end
	end
	if not any and stepConn then
		stepConn:Disconnect()
		stepConn = nil
	end
end

-- opts: { life, gravity?, look ("plasma" | "rocket" | "bomb"), onEnd(pos, hit?, dir) }
-- (opts.channel: the event it's drawn off, when it isn't Career/Energy's: Career/ArsenalSplit's.)
local function launch(by: Player, row: any, from: Vector3, vel: Vector3, opts: { [string]: any })
	shotSeq -= 1
	shots[shotSeq] = {
		by = by,
		row = row,
		pos = from,
		vel = vel,
		gravity = opts.gravity or 0,
		die = os.clock() + opts.life,
		onEnd = Clones.bound(opts.onEnd), -- (a clone ring's clone fired it: it lands as the clone's)
		job = job,
	}
	local channel = opts.channel or "CareerEnergy"
	Net.Event:FireAllClients(channel, "shot", shotSeq, from, vel, opts.gravity or 0, opts.life, opts.look)
	if not stepConn then
		stepConn = RunService.Heartbeat:Connect(step)
	end
end

-- The lasers ---------------------------------------------------------------------------------------------

-- A bolt of the laser minigun's has set what it struck alight (the row's Burn).
local function sear(player: Player, row: any, hit: any, from: Vector3)
	if hit.kind == "Minion" or hit.kind == "Monster" then
		-- (The game's own burning: server/Flame's, as a fire bolt leaves a creature.)
		local F = Game.Flame
		if F and typeof(F.igniteNear) == "function" then
			F.igniteNear(hit.position, 0.5, player, { hit = hit.who })
			used("laser burns: creatures")
		end
	elseif hit.kind == "Bystander" then
		local B = Game.Bystanders
		if B and not B.isDead(hit.who) then
			-- (An officer still standing: a point of fire, which his suit takes as it takes any.)
			local Cops = Game.Cops or sibling("Cops")
			if Cops and typeof(Cops.hurt) == "function" then
				Cops.hurt(hit.who, 1, player, from, "Flame")
			end
		end
		Net.Event:FireAllClients("CareerEnergy", "alight", hit.who, row.BurnTime or 1.5)
		used("laser burns: people")
	end
end

-- The laser rifle's bolt, or a tick of the laser minigun's: `n` rounds, each on its own line.
local function lasers(player: Player, row: any, from: Vector3, look: Vector3, live: boolean, n: number)
	local Gun = Game.Gun
	local start = muzzleOf(row, from, look)
	for i = 1, n do
		local dir = if row.Spread then Gun.spread(look, row.Spread) else look
		local hit = Gun.cast(player, from, dir * row.Range)
		local to = if hit then hit.position else from + dir * row.Range
		local what = named(row, Gun.resolve, player, row, hit, dir, from, live, row.Pellets ~= nil)
		used(row.Id .. " bolts")
		if hit and what ~= "World" then
			used(row.Id .. " bolts on something")
		end
		if i == 1 then
			-- (The police's own bolt and its sound: client Career/Cops. The minigun's other barrel
			-- is drawn with the first, as theirs is.)
			-- (The last word, `true`: a player's. client/Trails' GUN_TRAILS leaves a line behind
			-- a player's bolt and not an officer's, and nothing else here says whose it is.)
			Net.Event:FireAllClients("CareerCops", "shot", start, to, hit ~= nil, row.Built, true)
		end
		if live and hit and row.Burn and rng:NextNumber() < row.Burn then
			sear(player, row, hit, from)
		end
		Split.laser(player, row, i, hit, dir, live)
	end
	if live then
		noise(from, row.Noise, player)
	end
end

-- The prism laser ----------------------------------------------------------------------------------------

local function prism(player: Player, row: any, from: Vector3, look: Vector3, live: boolean)
	local Gun = Game.Gun
	local start = muzzleOf(row, from, look)
	used("prism shots")
	local stopped = Gun.cast(player, from, look * row.Split)
	if stopped then
		-- (Something before the break: the whole beam lands on it.)
		for _ = 1, row.Whole do
			named(row, Gun.resolve, player, row, stopped, look, from, live, true)
		end
		used("prism beams whole")
		Net.Event:FireAllClients("CareerEnergy", "prism", start, stopped.position, {}, {}, nil, true) -- (true: a player's)
		local broken = Split.batch(row)
		Split.ray(broken, player, row, stopped, look, live, 7)
		Split.send(broken)
	else
		local split = from + look * row.Split
		local ends, landed = {}, {}
		local broken = Split.batch(row)
		for i = 1, row.Rays do
			local yaw = (i - (row.Rays + 1) / 2) / row.Rays * 2 * row.RayFan + rng:NextNumber(-1.5, 1.5)
			local dir = swung(look, yaw, rng:NextNumber(-row.RayPitch, row.RayPitch))
			local hit = Gun.cast(player, split, dir * row.RayReach)
			ends[i] = if hit then hit.position else split + dir * row.RayReach
			local what = named(row, Gun.resolve, player, row, hit, dir, split, live, true)
			landed[i] = hit ~= nil and what ~= "World"
			if landed[i] then
				used("prism rays landed")
			end
			Split.ray(broken, player, row, hit, dir, live, i)
		end
		used("prism rays", row.Rays)
		Net.Event:FireAllClients("CareerEnergy", "prism", start, split, ends, landed, nil, true) -- (true: a player's)
		Split.send(broken)
	end
	if live then
		noise(from, row.Noise, player)
	end
end

-- The plasma caster --------------------------------------------------------------------------------------

-- A bolt's burst at `pos` (`hit`: what it struck, nil for the end of its flight).
local function burst(player: Player, row: any, pos: Vector3, hit: any, dir: Vector3, live: boolean)
	local at = pos - dir * 0.5 -- (off what it struck)
	local radius = row.Burst
	-- (A shard's, row.Fragment: drawn smaller, by client Career/ArsenalSplit.)
	Net.Event:FireAllClients(if row.Fragment then "CareerArsenal" else "CareerEnergy", "burst", at, radius, "plasma")
	Split.shards(player, row, at, hit, dir, live)
	if not live then
		return
	end
	local Gun = Game.Gun
	used("caster bursts")
	if hit and hit.kind == "Car" then
		Gun.carHit(hit.part, row.CarDamage, player)
		used("caster bursts on a car")
	end
	refreshWalls()
	for _, t in targets() do
		local struck = hit ~= nil and hit.who == t.model
		local d = if struck then 0 else (t.part.Position - at).Magnitude
		if d > radius or (not struck and d > 1.5 and walled(at, t.part.Position)) then
			continue
		end
		local away = flat(t.part.Position - at)
		away = if away.Magnitude > 0.1 then away.Unit else flat(dir).Unit
		if t.kind == "Bystander" then
			-- (People: hit as by a round, their night's own say: the fire staff's rule.)
			named(row, Game.Bystanders.shot, t.model, at, player, away * row.Force + Vector3.new(0, row.Lift, 0))
			used("caster bursts on a person")
		else
			-- (A creature, the teacher: Damage at its middle, 1 at its rim.)
			local own = table.clone(row)
			own.Damage = math.max(1, math.floor(row.Damage * (1 - d / radius) + 0.5))
			own.HeadDamage = own.Damage
			named(own, Gun.resolve, player, own, hitOn(t.kind, t.model, t.part, away), away, at, true, false)
			used("caster bursts on a creature")
		end
	end
	-- (You and yours: a little, at its middle. In a town brawl, Career/Brawl, the burst is a
	-- weapon on a rival instead, and nothing on you. With friendly fire off, server/Harm, it's
	-- you alone: nothing on yours.)
	local fight = Game.Brawl ~= nil
		and Game.Brawl.splash(player, row.Id, at, radius, if row.Fragment then row.Share else nil)
	for _, p in if fight then {} else Players:GetPlayers() do
		local c = p.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local r = c and c:FindFirstChild("HumanoidRootPart")
		if
			h
			and r
			and r:IsA("BasePart")
			and h.Health > 0
			and not h.SeatPart
			and p:GetAttribute("Status") == "Alive"
			and not p:GetAttribute("Hidden")
			and not Harm.spares(player, p)
		then
			local d = (r.Position - at).Magnitude
			-- (Not someone mid dodge roll, server/Dodge.)
			if d < radius and not (d > 1.5 and walled(at, r.Position)) and not Dodge.refuse(p, "Blast") then
				local amount = math.floor(row.SelfShare * h.MaxHealth * (1 - 0.6 * d / radius) + 0.5)
				if amount >= h.Health then
					p:SetAttribute("DeathCause", "Caught in a blast")
				end
				h:TakeDamage(amount)
				used("caster bursts on a player")
			end
		end
	end
	local n = 0
	for _, pane in Handling.panesNear(at, radius) do
		local out = pane.Position - at
		n += 1
		Handling.breakWindow(pane, player, (if out.Magnitude > 0.1 then out.Unit else dir) * 30, { quiet = n > 2 })
	end
	noise(at, row.BurstNoise, player)
end

local function caster(player: Player, row: any, from: Vector3, look: Vector3, live: boolean)
	local start = leaveFrom(row, from, look)
	local c = player.Character
	local held = c and c:FindFirstChild("Held" .. row.Id)
	if held then
		Net.Event:FireAllClients("CareerEnergy", "flare", held, 0.2, "plasma")
	end
	Net.Event:FireAllClients("Sfx", "Swing", start, { Volume = 0.7, PlaybackSpeed = 0.8, RollOffMaxDistance = 140 })
	used("caster volleys")
	for i = 1, row.Bolts do
		local dir = swung(look, (i - (row.Bolts + 1) / 2) * row.BoltFan + rng:NextNumber(-1, 1), 0)
		launch(player, row, start, dir * row.BoltSpeed, {
			life = row.BoltLife,
			look = "plasma",
			onEnd = function(pos: Vector3, hit: any, way: Vector3)
				burst(player, row, pos, hit, way, live and heist())
			end,
		})
	end
	if live then
		noise(from, row.Noise, player)
	end
end

-- The rocket launcher ------------------------------------------------------------------------------------

local function rocket(player: Player, row: any, from: Vector3, look: Vector3, live: boolean)
	local start = leaveFrom(row, from, look)
	used("rockets")
	launch(player, row, start, look * row.BoltSpeed, {
		life = row.BoltLife,
		look = "rocket",
		onEnd = function(pos: Vector3, hit: any, way: Vector3)
			local at = pos - way -- (a stud back along its path: off the wall or the ground it struck)
			if not (live and heist()) then
				Net.Event:FireAllClients("CareerEnergy", "burst", at, 6, "plasma")
				return
			end
			if hit and hit.kind == "Car" then
				Game.Gun.carHit(hit.part, row.CarDamage, player)
				used("rockets on a car")
			end
			local Grenades = sibling("Grenades")
			if Grenades then
				Grenades.explode(at, player, { scale = row.BlastScale, demolish = true, brawl = row.Id })
			end
		end,
	})
	if live then
		noise(from, row.Noise, player)
	end
end

-- The Tesla gun ------------------------------------------------------------------------------------------

-- One of them struck by the lightning: `t` (targets'), `from` where it came from.
local function shockOne(player: Player, row: any, t: any, from: Vector3, dir: Vector3)
	Net.Event:FireAllClients("CareerEnergy", "shock", t.model, 0.6)
	if t.kind == "Bystander" then
		-- (Off their feet a moment: a blow, as the bat's is. An officer's onBonk takes its point.)
		Game.Bystanders.bonk(t.model, from, player)
		used("tesla: people struck")
	else
		named(row, Game.Gun.resolve, player, row, hitOn(t.kind, t.model, t.part, dir), dir, from, true, false)
		used("tesla: creatures struck")
	end
end

-- (TESLA_WILD) One more stretch of a discharge: from `a` along `way`, `reach` studs or to the first
-- solid thing. What it passes within Touch of is struck as a bolt's own stretch strikes it: the
-- rule in `tesla`'s loop, below, said again (keep the two alike). Returns where it ended.
local function stretch(
	player: Player,
	row: any,
	list: { any },
	struck: { [Instance]: boolean },
	skip: { Instance },
	from: Vector3,
	a: Vector3,
	way: Vector3,
	reach: number,
	live: boolean
): Vector3
	local Gun = Game.Gun
	local hit = Gun.cast(player, a, way * reach, {
		ignore = skip,
		glass = function(part: BasePart): boolean
			return CollectionService:HasTag(part, WINDOW_TAG)
		end,
	})
	local stop = if hit then hit.position else a + way * reach
	if live then
		for _, t in list do
			if not struck[t.model] then
				local d, on = nearOn(t.part.Position, a, stop)
				if d <= row.Touch and (d < 1 or not walled(on, t.part.Position)) then
					struck[t.model] = true
					shockOne(player, row, t, from, way)
				end
			end
		end
		if hit and hit.kind == "Car" and not struck[hit.who] then
			struck[hit.who] = true
			Gun.carHit(hit.part, row.CarDamage, player)
			used("tesla: cars struck")
		end
	end
	return stop
end

-- (TESLA_WILD) The side bolts a wild discharge throws: each knee of each of `bolts`, one time in
-- row.Branch, a stretch BranchMin to BranchMax studs long turned BranchYawMin to BranchYawMax
-- degrees off the bolt to one side. Returns their corners ({ { knee, end }, ... }), to be drawn.
local function branches(
	player: Player,
	row: any,
	list: { any },
	struck: { [Instance]: boolean },
	skip: { Instance },
	bolts: { { Vector3 } },
	from: Vector3,
	live: boolean
): { { Vector3 } }
	local sides = {}
	for _, points in bolts do
		for j = 2, #points - 1 do
			local on = points[j + 1] - points[j]
			if on.Magnitude > 0.5 and rng:NextNumber() < row.Branch then
				local turn = rng:NextNumber(row.BranchYawMin, row.BranchYawMax)
				local way = swung(
					on.Unit,
					if rng:NextNumber() < 0.5 then -turn else turn,
					rng:NextNumber(-row.BranchPitch, row.BranchPitch)
				)
				local reach = rng:NextNumber(row.BranchMin, row.BranchMax)
				table.insert(
					sides,
					{ points[j], stretch(player, row, list, struck, skip, from, points[j], way, reach, live) }
				)
			end
		end
	end
	used("tesla side bolts", #sides)
	return sides
end

local function tesla(player: Player, row: any, from: Vector3, look: Vector3, live: boolean)
	local Gun = Game.Gun
	local start = muzzleOf(row, from, look)
	refreshWalls()
	local list = if live then targets(player) else {}
	local struck: { [Instance]: boolean } = {}
	local skip = bodies()
	local bolts = {}
	used(if row.Quick then "tesla bolts" else "tesla discharges") -- (Quick: a click's one bolt, TESLA_TAP)
	-- (TESLA_WILD: a wild row's fan is looser and its bolts have more and sharper knees.)
	local loose, legs, knee, tip = row.FanLoose or 5, row.Legs or 3, row.Knee or 22, row.KneePitch or 4
	for i = 1, row.Bolts do
		local yaw = (i - (row.Bolts + 1) / 2) / row.Bolts * 2 * row.Fan + rng:NextNumber(-loose, loose)
		local dir = swung(look, yaw, rng:NextNumber(-row.FanPitch, row.FanPitch))
		-- (Its path: three stretches, kinked at two knees, to its reach or the first solid thing.)
		local points = { start }
		local at = from
		for leg = 1, legs do
			local way = if leg == 1 then dir else swung(dir, rng:NextNumber(-knee, knee), rng:NextNumber(-tip, tip))
			local to = at + way * (row.Range / legs)
			-- (Cars and the world stop it; the creatures and the people it passes are found below.)
			local hit = Gun.cast(player, at, to - at, {
				ignore = skip,
				glass = function(part: BasePart): boolean
					return CollectionService:HasTag(part, WINDOW_TAG)
				end,
			})
			local stop = if hit then hit.position else to
			if live then
				for _, t in list do
					if not struck[t.model] then
						local d, on = nearOn(t.part.Position, at, stop)
						if d <= row.Touch and (d < 1 or not walled(on, t.part.Position)) then
							struck[t.model] = true
							shockOne(player, row, t, from, way)
						end
					end
				end
				if hit and hit.kind == "Car" and not struck[hit.who] then
					struck[hit.who] = true
					Gun.carHit(hit.part, row.CarDamage, player)
					used("tesla: cars struck")
				end
			end
			table.insert(points, stop)
			at = stop
			if hit then
				break
			end
		end
		table.insert(bolts, points)
	end
	-- (TESLA_WILD: its side bolts, and all of it drawn by client Career/ArsenalTesla, not Energy.)
	local sides = if row.Wild then branches(player, row, list, struck, skip, bolts, from, live) else nil
	-- (TESLA_GROW: a wild row's whole discharge is seen growing out of the muzzle, row.Grow studs a
	-- second; its arcs with it. A click's bolt, Quick, has none: whole at once.)
	local grow = if sides and type(row.Grow) == "number" then row.Grow else nil
	Net.Event:FireAllClients(
		if sides then "CareerArsenal" else "CareerEnergy",
		"arc",
		start,
		bolts,
		sides,
		row.Crack,
		grow
	)
	-- (ARSENAL_SPLIT: each bolt forks into arcs.)
	Split.forks(player, row, bolts, list, struck, skip, live, if grow then start else nil, grow)
	if live then
		noise(from, row.Noise, player)
	end
end

-- The electric lance -------------------------------------------------------------------------------------

local function lance(player: Player, row: any, from: Vector3, look: Vector3, live: boolean)
	local Gun = Game.Gun
	local start = muzzleOf(row, from, look)
	used("lance strikes")
	if not live then
		Net.Event:FireAllClients("CareerEnergy", "zap", start, start + look * 4, false)
		return
	end
	refreshWalls()
	-- The nearest thing in front of you: a creature, the teacher, a person; or a car in the aim's line.
	local best, bestD = nil, row.Range
	for _, t in targets(player) do
		local off = t.part.Position - from
		local d = off.Magnitude
		if d < bestD and (d < 2 or look:Dot(off.Unit) >= row.StrikeCone) and not walled(from, t.part.Position) then
			best, bestD = t, d
		end
	end
	local car = Gun.cast(player, from, look * row.Range, { ignore = bodies() })
	if car and car.kind == "Car" and (car.position - from).Magnitude < bestD then
		Gun.carHit(car.part, row.CarDamage, player)
		used("lance strikes on a car")
		Net.Event:FireAllClients("CareerEnergy", "zap", start, car.position, true)
	elseif best then
		local to = best.part.Position
		local away = flat(to - from)
		away = if away.Magnitude > 0.1 then away.Unit else flat(look).Unit
		if best.kind == "Bystander" then
			local B = Game.Bystanders
			local Cops = Game.Cops or sibling("Cops")
			local push = away * row.Force + Vector3.new(0, row.Lift, 0)
			if Cops and typeof(Cops.isOfficer) == "function" and Cops.isOfficer(best.model) then
				-- (An officer: Damage in all, the last point of it the blow that floors him.)
				Cops.hurt(best.model, row.Damage - 1, player, from, "Hit")
			end
			B.bonk(best.model, from, player, push)
			used("lance strikes on a person")
		else
			named(row, Gun.resolve, player, row, hitOn(best.kind, best.model, best.part, away), away, from, true, false)
			used("lance strikes on a creature")
		end
		Net.Event:FireAllClients("CareerEnergy", "shock", best.model, 0.8)
		Net.Event:FireAllClients("CareerEnergy", "zap", start, to, true)
	else
		Net.Event:FireAllClients("CareerEnergy", "zap", start, start + look * 4, false)
	end
	noise(from, row.Noise, player)
end

-- The plasma bomb launcher -------------------------------------------------------------------------------

-- The floor under `at`: nil over nothing within 20 studs (refreshWalls first).
local function floorUnder(at: Vector3): Vector3?
	local r = workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -22, 0), wallParams)
	return if r and r.Material ~= Enum.Material.Water then r.Position else nil
end

-- The pool of fire just lit (server/Flame's newest patch): green.
local function greenOver()
	local flames = workspace:FindFirstChild("Flames")
	local list = if flames then flames:GetChildren() else {}
	local patch = list[#list]
	if not patch or patch:GetAttribute("Plasma") then
		return
	end
	patch:SetAttribute("Plasma", true)
	for _, d in patch:GetDescendants() do
		if d:IsA("ParticleEmitter") and (d.Name == "Flames" or d.Name == "Tongues") then
			d.Color = PLASMA_FIRE
		elseif d:IsA("ParticleEmitter") and d.Name == "Embers" then
			d.Color = ColorSequence.new(Color3.fromRGB(215, 255, 230))
		elseif d:IsA("PointLight") then
			d.Color = PLASMA_LIGHT
		end
	end
end

-- The green fire a bomb leaves at `pos`: the game's own fire (server/Flame: creatures and people
-- burn in it, a car cooks, never a player), in pools lit one ring after another.
local function greenFire(player: Player, row: any, pos: Vector3)
	local F = Game.Flame
	if not F or typeof(F.spill) ~= "function" then
		return
	end
	refreshWalls()
	local centre = floorUnder(pos)
	if not centre then
		return -- (it went off over nothing: no ground to burn)
	end
	local mine = job
	local born = os.clock()
	local fade = (Config.Flame and Config.Flame.PatchFade) or 4
	local turn = rng:NextNumber(0, math.pi * 2)
	for _, ring in FIRE_POOLS do
		task.delay(row.FireWait + (row.FireSpread - row.FireWait) * ring.at, function()
			local left = row.FireLife - (os.clock() - born) - fade
			if mine ~= job or left < 2 then
				return
			end
			refreshWalls()
			for i = 1, ring.n do
				local at: Vector3? = centre
				if ring.out > 0 then
					local a = turn + i / ring.n * math.pi * 2 + ring.at
					local way = Vector3.new(math.cos(a), 0, math.sin(a))
					local eye = centre + Vector3.new(0, 2.5, 0)
					-- (The police's own rule for theirs, Career/Launchers: level ground near the
					-- middle's own height, with a clear line to it from over the middle: never
					-- through a wall, and up or down a slope with the ground.)
					local floor = workspace:Raycast(
						centre + way * (row.FireReach * ring.out) + Vector3.new(0, 5, 0),
						Vector3.new(0, -9, 0),
						wallParams
					)
					at = nil
					if not floor or floor.Normal.Y < 0.7 or math.abs(floor.Position.Y - centre.Y) > 3.5 then
						used("plasma fire: no ground there")
					elseif walled(eye, floor.Position + Vector3.new(0, 2.5, 0)) then
						used("plasma fire: no clear line")
					else
						at = floor.Position
					end
				end
				if at and F.spill(at, player, { radius = ring.radius, life = left }) then
					greenOver()
					used("plasma fire: pools lit")
				elseif at then
					used("plasma fire: fed a fire already there")
				end
			end
		end)
	end
end

local function goOff(player: Player, row: any, pos: Vector3, hit: any, live: boolean)
	-- (A bomblet's, row.Fragment: the plasma grenade's burst, not the bomb's.)
	Net.Event:FireAllClients("CareerEnergy", if row.Fragment then "plasma" else "bomb", pos, row.BlastRadius)
	Split.bomblets(player, row, pos, live)
	if not live then
		return
	end
	used("plasma bombs gone off")
	if hit and hit.kind == "Car" then
		Game.Gun.carHit(hit.part, row.CarDamage, player)
	end
	local Grenades = sibling("Grenades")
	if Grenades then
		Grenades.explode(pos, player, {
			scale = row.BlastRadius / (Grenades.PlayerRadius or 12),
			share = row.BlastCentre,
			edge = row.BlastEdge,
			demolish = true,
			brawl = if row.Fragment then "Bomblet" else row.Id, -- (a bomblet's own, smaller: Shared.Brawl.Blast)
		})
	end
	local ok, err = pcall(greenFire, player, row, pos)
	if not ok then
		warn("[Career/Arsenal] the plasma fire failed:", err)
	end
end

local function bomb(player: Player, row: any, from: Vector3, look: Vector3, live: boolean)
	local Gun = Game.Gun
	local start = leaveFrom(row, from, look)
	-- Its mark: what you're looking at, or the ground under the end of its reach.
	local seen = Gun.cast(player, from, look * row.Range, { ignore = characters() })
	local goal = if seen then seen.position else from + look * row.Range
	if not seen then
		refreshWalls()
		local down = workspace:Raycast(goal, Vector3.new(0, -200, 0), wallParams)
		goal = if down then down.Position else goal
	end
	local off = goal - start
	local air = math.clamp(flat(off).Magnitude / row.BombPace, row.BombAirMin, row.BombAirMax)
	local vel = flat(off) / air + Vector3.new(0, (off.Y + 0.5 * row.BombFall * air * air) / air, 0)
	used("plasma bombs")
	launch(player, row, start, vel, {
		gravity = row.BombFall,
		life = air + 1.5,
		look = "bomb",
		onEnd = function(pos: Vector3, hit: any)
			goOff(player, row, pos + Vector3.new(0, 0.6, 0), hit, live and heist())
		end,
	})
	if live then
		noise(from, row.Noise, player)
	end
end

-- The charge ---------------------------------------------------------------------------------------------
-- The Tesla gun, the lance and the bomb launcher: the click starts it (the gun's core flaring for
-- everyone: the tell), and the shot leaves when it's done, down where they're looking by then (the
-- client says, "Drive" { career = "Arsenal" }; the click's own aim when it doesn't).

local SHOTS: { [string]: (Player, any, Vector3, Vector3, boolean) -> () } = {
	Tesla = tesla,
	Lance = lance,
	Bomb = bomb,
}

local function able(player: Player, row: any): (BasePart?, BasePart?)
	local Items = Game.Items
	local c = player.Character
	local head = c and c:FindFirstChild("Head")
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if
		not (head and head:IsA("BasePart") and root and root:IsA("BasePart") and h)
		or h.Health <= 0
		or h.SeatPart
		or Items.equipped(player) ~= row.Id
		or not Items.canAct(player)
		or player:GetAttribute("Ragdoll")
	then
		return nil, nil
	end
	return head, root
end

-- Where a shot starts: the head, or where the camera's line passes it (server/Gun.use's rule).
local function eyes(head: BasePart, look: Vector3, origin: any): Vector3
	local from = head.Position
	if typeof(origin) == "Vector3" and (origin - from).Magnitude < 24 then
		local onRay = origin + look * math.max(0, (from - origin):Dot(look))
		if (onRay - from).Magnitude < 1.5 then
			from = onRay
		end
	end
	return from
end

-- Called off: the round goes back in the cell, the glow goes out.
local function callOff(player: Player, ch: any)
	if charges[player] == ch then
		charges[player] = nil
	end
	used(ch.row.Id .. " charges called off")
	pcall(Game.Gun.refund, player, ch.row, 1)
	Net.Event:FireAllClients("CareerArsenal", "chargeEnd", player, ch.row.Id)
end

local function release(player: Player, ch: any)
	if charges[player] ~= ch then
		return
	end
	local row = ch.row
	local head, root = able(player, row)
	if
		not head
		or not root
		or ch.job ~= job
		or (row.ChargeLeash and (root.Position - ch.at).Magnitude > row.ChargeLeash)
	then
		callOff(player, ch)
		return
	end
	charges[player] = nil
	local ok, err = pcall(SHOTS[row.Arsenal], player, row, eyes(head, ch.look, ch.origin), ch.look, ch.live and heist())
	if not ok then
		warn("[Career/Arsenal] the " .. row.Id .. "'s shot failed:", err)
	end
	Clones.again(player, row, eyes(head, ch.look, ch.origin), ch.look, function(f: Vector3, l: Vector3)
		SHOTS[row.Arsenal](player, row, f, l, ch.live and heist())
	end, { lob = row.Arsenal == "Bomb" })
end

local function charge(player: Player, row: any, look: Vector3, live: boolean)
	local _, root = able(player, row)
	if not root then
		pcall(Game.Gun.refund, player, row, 1)
		return
	end
	chargeSeq += 1
	local ch = { row = row, token = chargeSeq, look = look, origin = nil, at = root.Position, live = live, job = job }
	charges[player] = ch
	used(row.Id .. " charges")
	local c = player.Character
	local held = c and c:FindFirstChild("Held" .. row.Id)
	if row.Arsenal == "Bomb" then
		-- (The green round them: client Career/Arsenal has Career/Energy draw it on their gun.)
		Net.Event:FireAllClients("CareerArsenal", "charge", player, row.Id, row.Charge)
	elseif held and row.Arsenal == "Tesla" then
		Net.Event:FireAllClients("CareerEnergy", "charge", held, row.Charge)
	elseif held then
		Net.Event:FireAllClients("CareerEnergy", "flare", held, row.Charge, "lance")
	end
	-- (Put away, knocked down or walked off before it's done: called off there and then.)
	task.spawn(function()
		local till = os.clock() + row.Charge
		while charges[player] == ch and os.clock() < till do
			local _, r = able(player, row)
			if not r or (row.ChargeLeash and (r.Position - ch.at).Magnitude > row.ChargeLeash) then
				callOff(player, ch)
				return
			end
			task.wait(math.min(0.1, math.max(till - os.clock(), 0.01)))
		end
		release(player, ch)
	end)
end

-- The Tesla gun's two ways (Shared's TESLA_TAP: the row's Tap and ChargeUp) ---------------------------
-- A click throws one bolt at once (`tap`: the row with its Tap laid over it, through `tesla`) and
-- is noted in `holds`. The client says when the button's stayed down ("Drive" { career =
-- "Arsenal", hold = true }: the coil's blue builds for everyone, "CareerArsenal" "hold") and when
-- it comes up: full ({ burst = true, look, origin }: the whole discharge, `discharge`, BurstCost more
-- of the cell) or not ({ release = true }: nothing more). The server holds a discharge to
-- ChargeUp seconds after the click that began it, less HOLD_SLACK for the wire.

local HOLD_SLACK = 0.15
local holds: { [Player]: any } = {}
local taps: { [any]: any } = {}

local function holdOver(player: Player, h: any)
	if holds[player] == h then
		holds[player] = nil
	end
	if h.glow then
		Net.Event:FireAllClients("CareerArsenal", "holdEnd", player, h.row.Id)
	end
end

local function tap(player: Player, row: any, from: Vector3, look: Vector3, inRound: boolean)
	local quick = taps[row]
	if not quick then
		quick = setmetatable(table.clone(row.Tap), { __index = row })
		taps[row] = quick
	end
	local was = holds[player]
	if was then
		holdOver(player, was)
	end
	holds[player] = { row = row, t0 = os.clock(), live = inRound, job = job, glow = false }
	tesla(player, quick, from, look, inRound and heist())
	Clones.again(player, quick, from, look, function(f: Vector3, l: Vector3)
		tesla(player, quick, f, l, inRound and heist())
	end)
end

-- The button's stayed down after a click: the coil charges where everyone can see it.
local function holding(player: Player)
	local h = holds[player]
	if not h or h.glow or h.job ~= job or not able(player, h.row) then
		return
	end
	h.glow = true
	local left = math.max(h.row.ChargeUp - (os.clock() - h.t0), 0.1)
	Net.Event:FireAllClients("CareerArsenal", "hold", player, h.row.Id, left)
end

-- The button's come up with the coil full: the whole discharge, down where they're looking.
local function discharge(player: Player, look: any, origin: any)
	local h = holds[player]
	if not h then
		return
	end
	holdOver(player, h)
	local row = h.row
	local head = able(player, row)
	if
		not head
		or h.job ~= job
		or os.clock() - h.t0 < row.ChargeUp - HOLD_SLACK
		or typeof(look) ~= "Vector3"
		or look.Magnitude < 0.5
		or look.Magnitude > 1.5
	then
		return
	end
	if not Game.Gun.spend(player, row, row.BurstCost or 0) then
		Net.Event:FireAllClients("GunFx", player, row.Id, head.Position, nil, "Dry") -- (not enough left in the cell)
		return
	end
	used("tesla discharges held for")
	local ok, err = pcall(tesla, player, row, eyes(head, look.Unit, origin), look.Unit, h.live and heist())
	if not ok then
		warn("[Career/Arsenal] the Tesla gun's discharge failed:", err)
	end
	Clones.again(player, row, eyes(head, look.Unit, origin), look.Unit, function(f: Vector3, l: Vector3)
		tesla(player, row, f, l, h.live and heist())
	end)
end

-- The hook -----------------------------------------------------------------------------------------------

-- Gun.arsenal: server/Gun has checked the click and counted the rounds.
local function fire(player: Player, row: any, from: Vector3, look: Vector3, inRound: boolean, n: number)
	local live = inRound and heist()
	local kind = row.Arsenal
	if kind == "Tesla" and row.Tap then
		tap(player, row, from, look, inRound) -- (TESLA_TAP: the click's own bolt; the discharge is the hold's)
	elseif SHOTS[kind] then
		charge(player, row, look, inRound)
	elseif kind == "Laser" then
		lasers(player, row, from, look, live, n)
	elseif kind == "Prism" then
		prism(player, row, from, look, live)
	elseif kind == "Caster" then
		caster(player, row, from, look, inRound)
	elseif kind == "Rocket" then
		rocket(player, row, from, look, inRound)
	end
end

-- The plasma grenade ---------------------------------------------------------------------------------------

-- A plasma grenade's blast at `at`, `scale` times the grenade's (its cluster's charges go off by
-- the same: Career/ArsenalSplit). `demolish`: a player's blast tears at the building it goes off
-- in (Career/Grenades' GRENADES_DEMOLISH, on master; nothing reads it before that's merged).
local function plasmaBlast(player: Player, at: Vector3, scale: number)
	local Grenades = sibling("Grenades")
	if not Grenades then
		return
	end
	Grenades.explode(at, player, {
		scale = scale,
		demolish = true,
		-- (A town brawl's table, Shared.Brawl.Blast: the grenade's, or one of its cluster's charges'.)
		brawl = if NADE and scale < NADE.Scale then "PlasmaCharge" else "PlasmaGrenade",
	})
	Net.Event:FireAllClients("CareerEnergy", "plasma", at, (Grenades.PlayerRadius or 12) * scale)
end

-- A throw, checked as the grenade's is (Career/Grenades): on a job, on your feet, it's in your
-- hand and there's one left.
local function throw(player: Player, start: any, look: any): boolean
	local Items = Game and Game.Items
	local Grenades = sibling("Grenades")
	if not NADE or not Items or not Grenades or not heist() then
		return false
	end
	if not Items.canAct(player) or Items.equipped(player) ~= NADE.item then
		return false
	end
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local head = c and (c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart"))
	if
		not (h and head and head:IsA("BasePart"))
		or h.SeatPart
		or player:GetAttribute("Ragdoll")
		or player:GetAttribute("CareerDowned")
	then
		return false
	end
	local t = os.clock()
	if (lastThrow[player] or 0) + THROW_GAP > t then
		return false
	end
	if typeof(look) ~= "Vector3" or look.Magnitude < 0.5 or look.Magnitude > 1.5 then
		return false
	end
	look = look.Unit
	if not Storage.hasGear(player, NADE.id) or not Storage.spendGear(player, NADE.id, 1) then
		return false
	end
	lastThrow[player] = t
	local r = c and c:FindFirstChild("HumanoidRootPart")
	local vel = if r and r:IsA("BasePart") then r.AssemblyLinearVelocity else Vector3.zero
	local from = head.Position + look * (G.Forward or 1.6)
	if typeof(start) == "Vector3" and (start - head.Position).Magnitude <= START_SLACK + vel.Magnitude * 0.35 then
		from = start
	end
	player:SetAttribute("Swings", (player:GetAttribute("Swings") or 0) + 1)
	used("plasma grenades thrown")
	local mine = job
	local toss = {
		by = player,
		look = "plasma",
		blast = function(at: Vector3)
			if mine ~= job or not heist() then
				return
			end
			used("plasma grenades gone off")
			plasmaBlast(player, at, NADE.Scale)
			Split.charges(player, at)
		end,
	}
	Grenades.toss(from, look * (G.Speed or 85) + Vector3.new(0, G.Loft or 12, 0) + vel, toss)
	Clones.again(player, NADE.item, from, look, function(f: Vector3, l: Vector3)
		Grenades.toss(f, l * (G.Speed or 85) + Vector3.new(0, G.Loft or 12, 0) + vel, toss)
	end, { lob = true })
	return true
end

-- (ARSENAL_SPLIT: a fragment lands through the code its parent does: Career/ArsenalSplit is handed it.)
Split.bind({
	game = function(): any
		return Game
	end,
	named = named,
	used = used,
	heist = heist,
	launch = launch,
	burst = burst,
	goOff = goOff,
	blast = plasmaBlast,
	shock = shockOne,
	walled = walled,
	nearOn = nearOn,
	targets = targets,
	bodies = bodies,
})

-- API ----------------------------------------------------------------------------------------------------

function Arsenal.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" then
		return nil
	end
	if value.career == "Arsenal" then
		local ch = charges[player]
		-- (The Tesla gun's hold, TESLA_TAP: the button's stayed down, or come up with the coil full.)
		if value.hold == true then
			holding(player)
			return true
		elseif value.burst == true then
			discharge(player, value.look, value.origin)
			return true
		end
		-- (The button let go before a held charge was done, the row's ChargeHold: the bomb
		-- launcher's, Shared's BOMB_CHARGE_HOLD. Called off: no bomb, the bomb kept. The Tesla
		-- gun's, let go before it was full: its blue goes out, and nothing more.)
		if value.release == true then
			local h = holds[player]
			if h then
				holdOver(player, h)
			end
			if ch and ch.row.ChargeHold then
				callOff(player, ch)
			end
			return true
		end
		-- (Where they're looking as a charge ends.)
		local look = value.look
		if ch and typeof(look) == "Vector3" and look.Magnitude > 0.5 and look.Magnitude < 1.5 then
			ch.look = look.Unit
			ch.origin = if typeof(value.origin) == "Vector3" then value.origin else nil
		end
		return true
	elseif value.career == "Grenade" and NADE and value.kind == NADE.id then
		throw(player, value.start, value.look)
		return true
	end
	return nil
end

local function drop()
	job += 1
	for id, s in shots do
		shots[id] = nil
		Net.Event:FireAllClients("CareerEnergy", "shotEnd", id, s.pos)
	end
	for p, ch in charges do
		charges[p] = nil
		Net.Event:FireAllClients("CareerArsenal", "chargeEnd", p, ch.row.Id)
	end
	for p, h in holds do
		holdOver(p, h)
	end
end

-- (Career/BrawlGarage, 2026-12-16: the brawl helicopter's rockets. The launcher's own rocket,
-- `by`'s, from `from` along `look` (unit): its flight, its blast and what it does to a car are
-- the row's. False when there's no such row or no game yet.)
function Arsenal.rocketFrom(by: Player, from: Vector3, look: Vector3): boolean
	for _, row in GUNS do
		if row.Id == "RocketLauncher" and Game then
			rocket(by, row, from, look, true)
			return true
		end
	end
	return false
end

function Arsenal.start(_out: any?)
	drop()
end

function Arsenal.clear()
	drop()
end

function Arsenal.stop()
	drop()
end

function Arsenal.init(game_: any, _out: any?, _ctx: any?)
	if inited or not A then
		return
	end
	inited = true
	Game = game_
	publish()
	if Game.Gun then
		Game.Gun.arsenal = fire
	end
	local Items = Game.Items
	for _, row in GUNS do
		Items.registerProp(row.Id, function(character: Model, hand: BasePart, isR6: boolean)
			hold(character, hand, isR6, row)
		end)
	end
	if NADE then
		Items.registerProp(NADE.item, holdGrenade)
		Items.registerUse(NADE.item, function(player: Player, look: Vector3)
			throw(player, nil, look)
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p)
		charges[p] = nil
		holds[p] = nil
		lastThrow[p] = nil
	end)
	-- (The laser guns' red is named once the police's laser guns are set up: the pictures then.)
	workspace:GetAttributeChangedSignal("PoliceLaserColor"):Connect(function()
		local folder = ReplicatedStorage:FindFirstChild("ItemModels")
		for _, row in GUNS do
			local m = folder and folder:FindFirstChild(row.Id)
			if m and row.Arsenal == "Laser" then
				redden(m)
			end
		end
	end)
end

-- Debug --------------------------------------------------------------------------------------------------
--   night career arsenal            what's yours, each cell and magazine, and what's been fired and struck
--   night career arsenal give       every one of them yours and brought, every cell full, the grenades too
--   night career arsenal cells      every cell and magazine full again
--   night career arsenal numbers    every row's numbers, as the shared file has them
--   night career arsenal "fire <id> [officer | person | creature | car | copcar | heli] [studs]"   one shot of
--                                   that gun from where you stand, the cooldown and the cell aside: down
--                                   your look, or at the nearest of those (a charge takes its time
--                                   first); with `studs`, as if you stood that close to it
--   night career arsenal "frag <id> [target] [studs]"   ARSENAL_SPLIT: one fragment of that weapon's
--                                   shot and nothing of its parent's (Career/ArsenalSplit's debug);
--                                   <id> plasmagrenade: the grenade, for either
--   night career arsenal near       what's within 90 studs that these can strike, and a creature's health
--   night career arsenal fires      the game's fire patches burning now, and how many are plasma's

local function nearest(player: Player, what: string): Vector3?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if not (r and r:IsA("BasePart")) then
		return nil
	end
	local best, bestD = nil, math.huge
	local function try(at: Vector3)
		local d = (at - r.Position).Magnitude
		if d < bestD then
			best, bestD = at, d
		end
	end
	if what == "officer" or what == "person" then
		local Cops = Game.Cops or sibling("Cops")
		for _, t in targets() do
			local officer = Cops and Cops.isOfficer(t.model)
			if
				t.kind == "Bystander"
				and (officer == true) == (what == "officer")
				and not Game.Bystanders.isDown(t.model)
			then
				try(t.part.Position)
			end
		end
	elseif what == "creature" then
		for _, t in targets() do
			if t.kind ~= "Bystander" then
				try(t.part.Position)
			end
		end
	elseif what == "car" or what == "copcar" then
		for _, tag in if what == "copcar" then { "CareerPoliceCar" } else { "CareerPoliceCar", "FreeCar" } do
			for _, m in CollectionService:GetTagged(tag) do
				if m:IsA("Model") and m:IsDescendantOf(workspace) then
					-- (Its middle, not its pivot: a police car's is under the road.)
					try(m:GetBoundingBox().Position)
				end
			end
		end
	elseif what == "heli" then
		local H = sibling("Helicopter")
		local m = H and typeof(H.model) == "function" and H.model()
		if m then
			try(m:GetPivot().Position)
		end
	end
	return best
end

function Arsenal.debug(d: { [string]: any })
	d.arsenal = function(player: Player, arg: any): string
		if not A or not Game then
			return "ARSENAL is off"
		end
		local a = tostring(arg or "")
		local word = string.lower(string.match(a, "^(%a+)") or "")
		if word == "give" then
			for _, row in GUNS do
				Game.Gun.grant(player, row.Id)
				player:SetAttribute(Shared.kitAttr(row.Id), true)
				player:SetAttribute(Config.magAttr(row), nil)
			end
			local n = if NADE then Storage.giveGear(player, NADE.id, NADE.cap) else 0
			return string.format("all %d guns yours and brought, cells full, %d plasma grenades more", #GUNS, n)
		elseif word == "cells" then
			Game.Gun.fillBelts(player)
			for _, row in GUNS do
				player:SetAttribute(Config.magAttr(row), nil)
			end
			return "every cell and magazine full"
		elseif word == "numbers" then
			local out = {}
			for _, row in GUNS do
				table.insert(
					out,
					string.format(
						"%s $%d dmg %g car %s cd %g%s%s mag %s reload %s cell %d range %g noise %g%s",
						row.Id,
						row.Price,
						row.Damage,
						tostring(row.CarDamage or (row.Damage * 4)),
						row.Cooldown,
						if row.Pellets then string.format(" x%d", row.Pellets) else "",
						if row.Charge then string.format(" charge %g", row.Charge) else "",
						tostring(row.Mag or "-"),
						tostring(row.Reload or "-"),
						row.Belt,
						row.Range,
						row.Noise,
						if row.Slow then string.format(" slow %g", row.Slow) else ""
					)
				)
			end
			if NADE then
				table.insert(
					out,
					string.format(
						"%s $%d for %d (cap %d) scale %g",
						NADE.id,
						NADE.price,
						NADE.pack,
						NADE.cap,
						NADE.Scale
					)
				)
			end
			table.insert(out, Split.describe())
			return table.concat(out, " · ")
		elseif word == "near" then
			local c = player.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if not (r and r:IsA("BasePart")) then
				return "no character"
			end
			local Cops = Game.Cops or sibling("Cops")
			local out = {}
			for _, t in targets() do
				local dist = (t.part.Position - r.Position).Magnitude
				if dist < 90 then
					local hp = if t.kind == "Minion"
						then Game.Minions.healthOf(t.model)
						elseif t.kind == "Monster" then Game.Monster.health(t.model)
						else nil
					local what = if t.kind == "Bystander"
						then (if Cops and Cops.isOfficer(t.model) then "officer" else "person")
							.. (if Game.Bystanders.isDown(t.model) then " (down)" else "")
						else tostring(t.model:GetAttribute("Minion") or t.kind)
					table.insert(
						out,
						string.format("%s %.0f studs%s", what, dist, if hp then string.format(" hp %g", hp) else "")
					)
				end
			end
			return if #out > 0 then table.concat(out, " · ") else "nothing within 90 studs"
		elseif word == "fires" then
			local flames = workspace:FindFirstChild("Flames")
			local all, green = 0, 0
			for _, p in if flames then flames:GetChildren() else {} do
				all += 1
				if p:GetAttribute("Plasma") then
					green += 1
				end
			end
			return string.format("%d fire patches burning, %d of them plasma's", all, green)
		elseif word == "fire" or word == "frag" then
			local id, what, studs = string.match(a, "^%a+%s+(%w+)%s*(%a*)%s*(%d*)")
			local row = nil
			for _, r in GUNS do
				if id and string.lower(r.Id) == string.lower(id) then
					row = r
				end
			end
			if not row and NADE and id and string.lower(id) == string.lower(NADE.id) then
				row = { Id = NADE.id, Arsenal = "Grenade" } -- (the plasma grenade: its blast, where a gun's shot would land)
			end
			local c = player.Character
			local head = c and c:FindFirstChild("Head")
			if not row or not (head and head:IsA("BasePart")) then
				return "fire <id> [officer | person | creature | car | copcar | heli]: no such gun, or no character"
			end
			local from = head.Position
			local look = head.CFrame.LookVector
			local goal = if what and what ~= "" then nearest(player, string.lower(what)) else nil
			if what and what ~= "" and not goal then
				return "nothing of that kind out"
			end
			if goal then
				local near = tonumber(studs)
				if near and (goal - from).Magnitude > near then
					-- (As if you stood that close to it: the same line, a little above its middle.)
					local back = flat(from - goal)
					back = if back.Magnitude > 0.1 then back.Unit else Vector3.zAxis
					from = goal + back * near + Vector3.new(0, 1.5, 0)
				end
				look = (goal - from).Unit
			end
			local live = heist()
			local kind = row.Arsenal
			if word == "frag" then
				return Split.debug(player, row, from, look, goal, live)
			elseif kind == "Grenade" then
				local at = goal or (from + look * 30)
				if live then
					plasmaBlast(player, at, NADE.Scale)
					Split.charges(player, at)
				end
			elseif SHOTS[kind] then
				task.delay(row.Charge, function()
					pcall(SHOTS[kind], player, row, from, look, live)
				end)
			elseif kind == "Laser" then
				lasers(player, row, from, look, live, row.Pellets or 1)
			elseif kind == "Prism" then
				prism(player, row, from, look, live)
			elseif kind == "Caster" then
				caster(player, row, from, look, true)
			elseif kind == "Rocket" then
				rocket(player, row, from, look, true)
			end
			return string.format(
				"%s fired%s%s",
				row.Id,
				if goal
					then string.format(" at the nearest %s, %.0f studs off", what, (goal - from).Magnitude)
					else " down your look",
				if live then "" else " (off a job: its look only)"
			)
		end
		local mine = {}
		for _, row in GUNS do
			if Game.Data.ownsGear(player, row.Id) then
				table.insert(
					mine,
					string.format(
						"%s %s/%s",
						row.Id,
						tostring(Config.magRounds(player, row) or "-"),
						tostring(player:GetAttribute(row.AmmoAttr))
					)
				)
			end
		end
		local counts = {}
		for k, v in tally do
			table.insert(counts, string.format("%s %g", k, v))
		end
		table.sort(counts)
		local flying = 0
		for _ in shots do
			flying += 1
		end
		return string.format(
			"yours: %s · plasma grenades %d · in the air %d · %s",
			if #mine > 0 then table.concat(mine, ", ") else "none",
			if NADE then Shared.count(player, NADE.id) else 0,
			flying,
			if #counts > 0 then table.concat(counts, ", ") else "nothing fired yet"
		)
	end
end

return Arsenal
