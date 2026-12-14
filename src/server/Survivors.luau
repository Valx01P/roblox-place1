-- Server side of each player: characters, flashlight battery, sprint/crouch state, hiding in
-- lockers and bushes, crawling through vents, footstep noise, and the gruesome "ripped apart" death.
--
-- Replicated player attributes (UI + other systems read these):
--   Status: "Lobby" | "Alive" | "Dead" | "Escaped"
--   Battery (0-100), FlashlightOn, Winding, Sprinting, Crouching, Hidden, InBush
--   Fuses (count carried), HasCutters, Equipped (hotbar item in hand), Ragdoll
--   Crawling (the vent's name while in one; Hidden is set too)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Survivors = {}
Survivors.deathPositions = {} :: { [Player]: Vector3? }

local Game -- set in init: shared table of server systems
local lockerByModel: { [Model]: any } = {}
local hiddenIn: { [Player]: any } = {}
local crawling: { [Player]: any } = {} -- in a vent (Survivors.crawl)

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function humanoidOf(player: Player): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

function Survivors.root(player: Player): BasePart?
	return rootOf(player)
end

function Survivors.isAlive(player: Player): boolean
	if player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	local h = humanoidOf(player)
	return h ~= nil and h.Health > 0
end

function Survivors.alivePlayers(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if Survivors.isAlive(p) then
			table.insert(list, p)
		end
	end
	return list
end

function Survivors.inMatch(player: Player): boolean
	local s = player:GetAttribute("Status")
	return s == "Alive" or s == "Dead" or s == "Escaped"
end

local function resetAttributes(player: Player)
	player:SetAttribute("Battery", Config.BatteryMax)
	player:SetAttribute("FlashlightOn", false)
	player:SetAttribute("Winding", false)
	player:SetAttribute("Sprinting", false)
	player:SetAttribute("Crouching", false)
	player:SetAttribute("Hidden", false)
	player:SetAttribute("InBush", false)
	player:SetAttribute("Fuses", 0)
	player:SetAttribute("HasCutters", false)
	player:SetAttribute("Equipped", "Flashlight")
	player:SetAttribute("Ragdoll", false)
	player:SetAttribute("Crawling", nil)
	player:SetAttribute("DeathCause", nil) -- results card line ("Ripped apart", "Overwhelmed"...)
	player:SetAttribute("Attacked", nil) -- (it was something that got them: Round)
end

-- Character setup -------------------------------------------------------------------

-- A real flashlight held in the character's left hand. Its lights start disabled; every
-- client turns them on/off locally from the owner's attributes (see client/Avatar.luau).
local function buildFlashlight(hand: BasePart, isR6: boolean): Model
	local model = Instance.new("Model")
	model.Name = "HeldFlashlight"
	-- Grip frame F in hand space: F's look (-Z) points down the arm (hand -Y), F's up is the
	-- back of the hand (hand -Z), so it points wherever the arm points.
	local gripPos = if isR6 then Vector3.new(0, -1.05, -0.1) else Vector3.new(0, -0.18, -0.12)
	local F = CFrame.lookAt(gripPos, gripPos + Vector3.new(0, -1, 0), Vector3.new(0, 0, -1))
	local function piece(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		-- The bulb sits millimetres from the bezel; any flashlight part casting a shadow would
		-- swallow the whole beam (Future lighting shadow maps), so none of them do.
		p.CastShadow = false
		p.CFrame = hand.CFrame * F * offset
		local w = Instance.new("Weld")
		w.Name = "FlashlightGrip"
		w.Part0 = hand
		w.Part1 = p
		w.C0 = F * offset
		w.Parent = p
		p.Parent = model
		return p
	end
	-- Cylinders run along their local X; rotate so X follows F's look direction.
	local alongLook = CFrame.Angles(0, math.rad(90), 0)
	local body = Color3.fromRGB(28, 28, 30)
	piece(
		"Body",
		Vector3.new(1.15, 0.3, 0.3),
		CFrame.new(0, 0, 0.05) * alongLook,
		body,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	piece(
		"Grip",
		Vector3.new(0.55, 0.33, 0.33),
		CFrame.new(0, 0, 0.2) * alongLook,
		Color3.fromRGB(18, 18, 18),
		Enum.Material.Rubber,
		Enum.PartType.Cylinder
	)
	piece(
		"Bezel",
		Vector3.new(0.34, 0.46, 0.46),
		CFrame.new(0, 0, -0.62) * alongLook,
		Color3.fromRGB(70, 70, 74),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	piece(
		"Switch",
		Vector3.new(0.12, 0.08, 0.2),
		CFrame.new(0, 0.17, -0.15),
		Color3.fromRGB(150, 30, 30),
		Enum.Material.SmoothPlastic
	)
	local lens = piece(
		"Lens",
		Vector3.new(0.04, 0.38, 0.38),
		CFrame.new(0, 0, -0.8) * alongLook,
		Color3.fromRGB(255, 214, 160),
		Enum.Material.Glass,
		Enum.PartType.Cylinder
	)
	lens.CastShadow = false
	local emitter = piece(
		"Emitter",
		Vector3.new(0.1, 0.1, 0.1),
		CFrame.new(0, 0, -0.86),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic
	)
	emitter.Transparency = 1
	emitter.CastShadow = false

	local main = Instance.new("SpotLight")
	main.Name = "Beam"
	main.Face = Enum.NormalId.Front
	main.Range = Config.FlashlightRange
	main.Angle = Config.FlashlightAngle
	main.Brightness = Config.FlashlightBrightness
	main.Color = Color3.fromRGB(255, 206, 150) -- tungsten (matches Avatar LIGHT_COLOR)
	main.Shadows = true
	main.Enabled = false
	main.Parent = emitter
	local spill = Instance.new("SpotLight")
	spill.Name = "Spill"
	spill.Face = Enum.NormalId.Front
	spill.Range = 12
	spill.Angle = 140
	spill.Brightness = 1.2
	spill.Color = Color3.fromRGB(255, 202, 146)
	spill.Shadows = false
	spill.Enabled = false
	spill.Parent = emitter
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Range = 5
	glow.Brightness = 0.5
	glow.Color = Color3.fromRGB(255, 202, 146)
	glow.Shadows = false
	glow.Enabled = false
	glow.Parent = emitter
	-- Faint "volumetric" cone through the fog.
	local a0 = Instance.new("Attachment")
	a0.Name = "BeamStart"
	a0.Parent = emitter
	local a1 = Instance.new("Attachment")
	a1.Name = "BeamEnd"
	a1.Position = Vector3.new(0, 0, -16)
	a1.Parent = emitter
	local cone = Instance.new("Beam")
	cone.Name = "Haze"
	cone.Attachment0 = a0
	cone.Attachment1 = a1
	cone.Width0 = 0.25
	cone.Width1 = 10
	cone.FaceCamera = true
	cone.LightEmission = 1
	cone.LightInfluence = 0
	cone.Segments = 1
	cone.Color = ColorSequence.new(Color3.fromRGB(255, 210, 160))
	cone.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.08, 0.95),
		NumberSequenceKeypoint.new(0.45, 0.965),
		NumberSequenceKeypoint.new(1, 1),
	})
	cone.Enabled = false
	cone.Parent = emitter
	model.PrimaryPart = emitter
	model.Parent = hand.Parent
	return model
end

local function setupCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	humanoid.BreakJointsOnDeath = false
	humanoid.WalkSpeed = Config.WalkSpeed
	local isR6 = humanoid.RigType == Enum.HumanoidRigType.R6
	local handName = if isR6 then "Left Arm" else "LeftHand"
	local rightName = if isR6 then "Right Arm" else "RightHand"
	player:SetAttribute("Equipped", "Flashlight")
	player:SetAttribute("Ragdoll", false)
	-- The player's avatar appearance can finish loading after spawn and swap the body parts,
	-- which would leave the flashlight welded to a destroyed hand; rebuild it on the new one.
	local function equipFlashlight()
		local hand = character:FindFirstChild(handName) :: BasePart?
		if not hand or not character.Parent then
			return
		end
		local old = character:FindFirstChild("HeldFlashlight")
		if old then
			local grip = old:FindFirstChild("Emitter")
			local weld = grip and grip:FindFirstChild("FlashlightGrip") :: Weld?
			if weld and weld.Part0 == hand then
				return
			end
			old:Destroy()
		end
		buildFlashlight(hand, isR6)
	end
	-- Bat, bolt cutters, fuse and slap hand ride the right hand (rebuilt the same way).
	local function equipProps()
		local hand = character:FindFirstChild(rightName) :: BasePart?
		if not hand or not character.Parent then
			return
		end
		local bat = character:FindFirstChild("HeldBat")
		local grip = bat and bat:FindFirstChild("Handle")
		local weld = grip and grip:FindFirstChild("HeldGrip") :: Weld?
		if weld and weld.Part0 == hand then
			return
		end
		Game.Items.buildProps(character, isR6)
	end
	character:WaitForChild(handName, 10)
	equipFlashlight()
	character:WaitForChild(rightName, 10)
	equipProps()
	-- (CharacterAdded can come before the character is in the world, and both of those only build
	-- on one that is. The avatar's own body parts arriving a moment later used to be what got them
	-- built, by the ChildAdded below. With no avatar to arrive (it failed to load: Studio signed
	-- out on 2026-12-14, a bad day at Roblox) nothing did, and every hand stayed empty: no
	-- flashlight, no bat, no tool. So: once more when it is put in the world.)
	if not character.Parent then
		local placed: RBXScriptConnection? = nil
		placed = character.AncestryChanged:Connect(function()
			if character.Parent then
				if placed then
					placed:Disconnect()
				end
				equipFlashlight()
				equipProps()
			end
		end)
	end
	local pending, pendingRight = false, false
	character.ChildAdded:Connect(function(child)
		if child.Name == handName and not pending then
			pending = true
			task.defer(function()
				pending = false
				equipFlashlight()
			end)
		elseif child.Name == rightName and not pendingRight then
			pendingRight = true
			task.defer(function()
				pendingRight = false
				equipProps()
			end)
		end
	end)

	humanoid.Died:Connect(function()
		-- However they died, a hiding spot they were in is free again (or it stays taken, and
		-- they could never hide anywhere after getting back up).
		if hiddenIn[player] or crawling[player] then
			Survivors.unhide(player, true)
		end
		if player:GetAttribute("Status") == "Alive" then
			player:SetAttribute("Status", "Dead")
			Game.Round.onPlayerDied(player)
		end
	end)
end

function Survivors.resetAttributes(player: Player)
	-- A round can end with someone still in a locker: free it (and them) for the next round.
	if hiddenIn[player] or crawling[player] then
		Survivors.unhide(player, true)
	end
	resetAttributes(player)
	if Game and Game.Items then
		Game.Items.clearInventory(player)
	end
end

-- Hiding in lockers -------------------------------------------------------------------

function Survivors.registerLockers(lockers)
	for _, info in lockers do
		lockerByModel[info.Model] = info
		info.Prompt.Triggered:Connect(function(player)
			Survivors.hide(player, info)
		end)
	end
end

function Survivors.hide(player: Player, info)
	if
		not Survivors.isAlive(player)
		or hiddenIn[player]
		or crawling[player]
		or info.Occupant
		or player:GetAttribute("InCutscene")
		or player:GetAttribute("Ragdoll")
		or player:GetAttribute("Grabbed")
	then
		return
	end
	local root = rootOf(player)
	if not root or (root.Position - info.Inside.Position).Magnitude > 10 then
		return
	end
	info.Occupant = player
	info.Model:SetAttribute("Occupied", true)
	info.Prompt.Enabled = false
	hiddenIn[player] = info
	player:SetAttribute("Hidden", true)
	player:SetAttribute("Crouching", false)
	root.Anchored = true
	player.Character:PivotTo(info.Inside)
	Game.Noise.emit(info.Inside.Position, Config.Noise.Locker, "Locker", player)
	Game.Monster.onPlayerHid(player, info)
	Net.Event:FireClient(player, "Hidden", info.Eye, info.Model)
end

function Survivors.unhide(player: Player, force: boolean?)
	if crawling[player] then
		Survivors.leaveVent(player, force)
		return
	end
	local info = hiddenIn[player]
	if not info then
		return
	end
	hiddenIn[player] = nil
	info.Occupant = nil
	info.Model:SetAttribute("Occupied", false)
	info.Prompt.Enabled = true
	player:SetAttribute("Hidden", false)
	local root = rootOf(player)
	if root and not force then
		player.Character:PivotTo(info.Exit)
		root.Anchored = false
	elseif root then
		root.Anchored = false
	end
	Net.Event:FireClient(player, "Unhidden")
end

function Survivors.lockerOf(player: Player)
	return hiddenIn[player]
end

-- Crawling through vents ------------------------------------------------------------------------
-- Map/School builds each vent: a path (down through a grate, along a duct, out at the far end),
-- the stretch you crawl yourself (Hold), where the body lies (Body) and both ends. Every avatar
-- fits: the crawl is scripted. The body lies flat in the duct, anchored and Hidden (nothing sees,
-- hears or grabs it), while client/Crawl drives the camera along the path and reports how far
-- along you are; the server keeps that honest (speed) and decides when you're out. Inside, it's
-- silent; the grate clanks going in and out. The teacher can't follow, but if he was chasing you
-- when you went in, he may well head round to the other end and wait there.

local CRAWL_SPEED = 4.6 -- studs/s (client/Crawl's pace; a little more is allowed for lag)
local HEAD_ROUND = 0.6 -- chance he heads for the far end when he watched you go in

local lifting: { [Instance]: boolean } = {}

-- Where along the vent's path distance `s` is, and that segment's direction.
local function pathPoint(v, s: number): (Vector3, Vector3)
	local path, cum = v.Path, v.Cum
	for i = 2, #path do
		if s <= cum[i] or i == #path then
			local seg = cum[i] - cum[i - 1]
			local k = if seg > 0 then math.clamp((s - cum[i - 1]) / seg, 0, 1) else 0
			return path[i - 1]:Lerp(path[i], k), (path[i] - path[i - 1]).Unit
		end
	end
	return path[1], Vector3.zAxis
end

local function holdRange(v): (number, number)
	return v.Cum[v.Hold[1]], v.Cum[v.Hold[2]]
end

-- Lay the body flat in the duct, head the way it last crawled, never under an open end.
local function crawlBody(player: Player, c)
	local character = player.Character
	if not character then
		return
	end
	local v = c.vent
	local pos = pathPoint(v, math.clamp(c.s, v.Body[1], v.Body[2]))
	local axis = (v.Path[v.Hold[2]] - v.Path[v.Hold[1]]).Unit
	pos -= Vector3.new(0, 0.9, 0) -- (the eye line is 1.5 above the duct floor)
	character:PivotTo(CFrame.lookAt(pos, pos + axis * c.facing) * CFrame.Angles(-math.pi / 2, 0, 0))
end

-- A floor grate swings up on its far hinge (away from whoever's at the open end), then drops
-- back with a clank.
local function liftGrate(e)
	local g = e.Grate
	if not g or not g.Parent or lifting[g] then
		return
	end
	lifting[g] = true
	task.spawn(function()
		local function at(a: number)
			if g.Parent then
				g:PivotTo(e.Home * e.Hinge * CFrame.Angles(a, 0, 0) * e.Hinge:Inverse())
			end
		end
		local open = math.rad(70)
		for i = 1, 5 do
			at(open * i / 5)
			task.wait(0.04)
		end
		task.wait(1.1)
		for i = 4, 0, -1 do
			at(open * i / 5)
			task.wait(0.05)
		end
		Net.Event:FireAllClients("Sfx", "Locker", e.Sound, { Volume = 0.28, PlaybackSpeed = 1.7 })
		lifting[g] = nil
	end)
end

-- Going through an end: the grate (or the loose grille), a little noise.
local function ventEnd(player: Player, e)
	liftGrate(e)
	Net.Event:FireAllClients("Sfx", "Locker", e.Sound, { Volume = 0.45, PlaybackSpeed = 1.35 })
	Game.Noise.emit(e.Sound, Config.Noise.Walk, "Vent", player)
end

function Survivors.registerVents(vents)
	for _, v in vents do
		for i, e in v.Ends do
			e.Prompt.Triggered:Connect(function(player)
				Survivors.crawl(player, v, i)
			end)
		end
	end
end

-- Into `vent` from its end `from` (1 or 2).
function Survivors.crawl(player: Player, vent, from: number)
	local humanoid = humanoidOf(player)
	if
		not Survivors.isAlive(player)
		or hiddenIn[player]
		or crawling[player]
		or player:GetAttribute("InCutscene")
		or player:GetAttribute("Ragdoll")
		or player:GetAttribute("Grabbed")
		or player:GetAttribute("Riding")
		or (humanoid and humanoid.SeatPart)
	then
		return
	end
	local e = vent.Ends[from]
	local root = rootOf(player)
	if not e or not root or (root.Position - e.Exit.Position).Magnitude > 10 then
		return
	end
	-- Was he right behind you? (Checked before you vanish: hiding ends his chase.)
	local watchers = {}
	for _, inst in Game.Monster.all() do
		local _, _, mr = inst.parts()
		if
			inst.target() == player
			and inst.state() == "Chase"
			and mr
			and (mr.Position - root.Position).Magnitude < 80
		then
			table.insert(watchers, inst)
		end
	end
	local lo, hi = holdRange(vent)
	local c = { vent = vent, s = if from == 1 then lo else hi, at = os.clock(), facing = if from == 1 then 1 else -1 }
	crawling[player] = c
	-- The flashlight's the one thing you can use in there (client/Crawl lights your way).
	if Game.Items.equipped(player) ~= "Flashlight" then
		Game.Items.equip(player, "Flashlight")
	end
	player:SetAttribute("Winding", false)
	player:SetAttribute("Sprinting", false)
	player:SetAttribute("Crouching", false)
	player:SetAttribute("InBush", false)
	player:SetAttribute("Hidden", true)
	player:SetAttribute("Crawling", vent.Name)
	root.Anchored = true
	crawlBody(player, c)
	ventEnd(player, e)
	Net.Event:FireClient(player, "Crawl", {
		Name = vent.Name,
		Path = vent.Path,
		Hold = { lo, hi },
		From = from,
		Exits = { vent.Ends[1].Exit, vent.Ends[2].Exit },
	})
	-- He saw you go in. He can't fit; he knows where it comes out.
	local far = vent.Ends[3 - from]
	for _, inst in watchers do
		if math.random() < HEAD_ROUND then
			task.delay(1.2 + math.random() * 1.3, function()
				local s = inst.state()
				if
					crawling[player] == c
					and s ~= "Chase"
					and s ~= "Hunt"
					and s ~= "Kill"
					and s ~= "Inactive"
					and s ~= "Stunned"
				then
					inst.investigate(far.Exit.Position)
				end
			end)
		end
	end
end

-- Out at end `which`. `quiet`: pulled out by the game (round over, died): no grate, no noise.
local function endCrawl(player: Player, which: number, quiet: boolean)
	local c = crawling[player]
	if not c then
		return
	end
	crawling[player] = nil
	local e = c.vent.Ends[which]
	player:SetAttribute("Hidden", false)
	player:SetAttribute("Crawling", nil)
	local root = rootOf(player)
	if root and player.Character then
		player.Character:PivotTo(e.Exit)
		root.Anchored = false
	end
	if not quiet then
		ventEnd(player, e)
	end
	Net.Event:FireClient(player, "CrawlEnd", which, e.Exit, quiet)
end

-- The client's progress along the duct (studs along the path), kept to a crawling pace.
local function crawlMove(player: Player, s: any)
	local c = crawling[player]
	if not c or typeof(s) ~= "number" or s ~= s then
		return
	end
	local lo, hi = holdRange(c.vent)
	local t = os.clock()
	local step = CRAWL_SPEED * 1.35 * (t - c.at) + 0.75
	c.at = t
	local new = math.clamp(math.clamp(s, lo, hi), c.s - step, c.s + step)
	if math.abs(new - c.s) > 0.01 then
		c.facing = if new > c.s then 1 else -1
	end
	c.s = new
	crawlBody(player, c)
end

-- "Let me out" at end 1 or 2: only from there (or the client's ahead of us: resync it).
local function crawlExit(player: Player, which: any)
	local c = crawling[player]
	if not c or (which ~= 1 and which ~= 2) then
		return
	end
	local lo, hi = holdRange(c.vent)
	local goal = if which == 1 then lo else hi
	if math.abs(c.s - goal) > 1.5 then
		crawlMove(player, goal) -- (its last move may not have arrived)
	end
	if math.abs(c.s - goal) > 1.5 then
		Net.Event:FireClient(player, "CrawlSync", c.s)
		return
	end
	endCrawl(player, which, false)
end

-- Out of the vent by the nearer end. Forced (died, round over): at once, wherever you were;
-- otherwise only from an end (the client crawls you there first).
function Survivors.leaveVent(player: Player, force: boolean?)
	local c = crawling[player]
	if not c then
		return
	end
	local lo, hi = holdRange(c.vent)
	local which = if c.s - lo <= hi - c.s then 1 else 2
	if force then
		endCrawl(player, which, true)
	else
		crawlExit(player, which)
	end
end

-- The vent someone's crawling through (Studio debug), or nil.
function Survivors.crawlOf(player: Player)
	return crawling[player]
end

-- Death: the monster rips you apart ---------------------------------------------------------

function Survivors.ripApart(player: Player, fromPosition: Vector3?)
	local character = player.Character
	if not character then
		return
	end
	if hiddenIn[player] or crawling[player] then
		Survivors.unhide(player, true)
	end
	local humanoid = humanoidOf(player)
	local root = rootOf(player)
	if root then
		root.Anchored = false
	end
	local origin = fromPosition or (root and root.Position) or Vector3.zero
	Survivors.deathPositions[player] = if root then root.Position else nil
	-- Break every body joint. Newer avatars use AnimationConstraint + BallSocketConstraint
	-- joints instead of Motor6Ds; accessories (AccessoryWeld / RigidConstraint) stay attached
	-- to their part, and the flashlight stays in its hand.
	for _, d in character:GetDescendants() do
		if
			d:IsA("Motor6D")
			or d:IsA("AnimationConstraint")
			or d:IsA("BallSocketConstraint")
			or (d:IsA("Weld") and d.Name ~= "AccessoryWeld" and d.Name ~= "FlashlightGrip")
		then
			d:Destroy()
		end
	end
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = part.Name ~= "HumanoidRootPart"
			pcall(function()
				part:SetNetworkOwner(nil)
			end)
			local away = (part.Position - origin)
			away = if away.Magnitude > 0.01
				then away.Unit
				else Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
			part.AssemblyLinearVelocity = away * math.random(25, 55) + Vector3.new(0, math.random(25, 50), 0)
			part.AssemblyAngularVelocity = Vector3.new(math.random(-20, 20), math.random(-20, 20), math.random(-20, 20))
		end
	end
	-- A puff of dark "stuffing" where they were. (Kept bloodless on purpose.)
	if root then
		local puff = Instance.new("Attachment")
		puff.Parent = root
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(Color3.fromRGB(40, 10, 14))
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
		emitter.Speed = NumberRange.new(10, 22)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Lifetime = NumberRange.new(0.5, 1.1)
		emitter.Rate = 0
		emitter.Drag = 3
		emitter.Parent = puff
		emitter:Emit(45)
	end
	if humanoid then
		humanoid.Health = 0
	end
end

-- Pose players for a cutscene/intro -------------------------------------------------------
function Survivors.freeze(player: Player, frozen: boolean)
	local root = rootOf(player)
	-- (Not someone riding in a car: their root is welded into it, and anchoring it would stop
	-- the car dead. Nor letting go of someone hidden: the hiding spot holds them, not us.)
	if
		root
		and not (frozen and player:GetAttribute("Riding"))
		and not (not frozen and (hiddenIn[player] or crawling[player]))
	then
		root.Anchored = frozen
	end
end

-- Requests from clients ----------------------------------------------------------------------

function Survivors.onRequest(player: Player, action: string, value: any)
	local holdingLight = Game.Items.equipped(player) == "Flashlight" -- (winding needs the torch itself)
	if action == "Flashlight" then
		local status = player:GetAttribute("Status")
		local on = value == true
			and Config.lightSource(player, Game.Items.equipped(player)) -- (or a gun with the gun light)
			and (status == "Alive" or status == "Lobby") -- (not a spectator's dead body)
			and not player:GetAttribute("Ragdoll")
			and player:GetAttribute("FreeCarSeat") ~= 1 -- (not while driving)
		if on and (player:GetAttribute("Battery") or 0) <= 0 then
			on = false
		end
		player:SetAttribute("FlashlightOn", on)
		-- (Career's headlamp comes on by itself until you switch it off: your say, kept for the
		-- night; Career/Body reads it.)
		if player:GetAttribute("CareerHeadlamp") == true then
			player:SetAttribute("CareerHeadlampOff", if value == true then nil else true)
		end
	elseif action == "Wind" then
		local canWind = Game.Round.difficulty().WindEnabled ~= false
		player:SetAttribute(
			"Winding",
			value == true
				and canWind
				and holdingLight
				and Survivors.isAlive(player)
				and not player:GetAttribute("Hidden")
		)
	elseif action == "Sprint" then
		player:SetAttribute("Sprinting", value == true)
	elseif action == "Crouch" then
		local crouching = value == true and not player:GetAttribute("Hidden")
		player:SetAttribute("Crouching", crouching)
	elseif action == "Look" then
		-- Where this player is looking (pitch, radians) so others see their arm/flashlight aim.
		if typeof(value) == "number" and value == value then
			player:SetAttribute("LookPitch", math.floor(math.clamp(value, -1.4, 1.4) * 20 + 0.5) / 20)
		end
	elseif action == "Unhide" then
		Survivors.unhide(player)
	elseif action == "CrawlMove" then
		crawlMove(player, value)
	elseif action == "CrawlExit" then
		crawlExit(player, value)
	end
end

-- Ticking: battery, noise, bushes -----------------------------------------------------------

-- × this player's footstep noise: 1, or Career's soft soles (CareerNoiseMult, 0.4 at best).
-- Monster.heardMoving hears footsteps through it too.
function Survivors.stepNoise(player: Player): number
	local m = player:GetAttribute("CareerNoiseMult")
	return if typeof(m) == "number" and m == m then math.clamp(m, 0, 1) else 1
end

local bushParts: { BasePart } = {}
local function indexBushes()
	table.clear(bushParts)
	for _, bush in CollectionService:GetTagged(Config.Tags.Bush) do
		for _, p in bush:GetChildren() do
			if p:IsA("BasePart") then
				p.CanQuery = false
				table.insert(bushParts, p)
			end
		end
	end
end

local function insideBush(position: Vector3): boolean
	for _, p in bushParts do
		-- (One taken out since the list was made hides nobody: Career's Parts.standClear removes
		-- a bush it finds no room for.)
		if p.Parent then
			local r = p:GetAttribute("Radius") or p.Size.X / 2
			if (p.Position - position).Magnitude < r * 0.95 then
				return true
			end
		end
	end
	return false
end

function Survivors.onPlayerAdded(player: Player)
	player:SetAttribute("Status", "Lobby")
	resetAttributes(player)
	player.CharacterAdded:Connect(function(character)
		setupCharacter(player, character)
	end)
	if player.Character then
		task.spawn(setupCharacter, player, player.Character)
	end
end

function Survivors.init(game_)
	Game = game_
	indexBushes()
	CollectionService:GetInstanceAddedSignal(Config.Tags.Bush):Connect(indexBushes)

	Players.PlayerRemoving:Connect(function(player)
		if hiddenIn[player] or crawling[player] then
			Survivors.unhide(player, true)
		end
	end)
	-- (Vents: a night that builds any registers them with Survivors.registerVents. The horror
	-- game's school had three; nothing here has one, and the client's half, Crawl, went with it.)

	local noiseClock = 0
	local bushClock = 0
	RunService.Heartbeat:Connect(function(dt)
		noiseClock += dt
		bushClock += dt
		local emitNoise = noiseClock >= 0.5
		local checkBush = bushClock >= 0.25
		if emitNoise then
			noiseClock = 0
		end
		if checkBush then
			bushClock = 0
		end
		local mode = Game.Round.difficulty() -- (this round's copy: what the night tuned mid-round)
		for _, player in Players:GetPlayers() do
			if not Survivors.isAlive(player) then
				continue
			end
			-- Battery.
			local battery = player:GetAttribute("Battery") or 0
			local on = player:GetAttribute("FlashlightOn")
			local winding = player:GetAttribute("Winding")
			local newBattery = battery
			if winding then
				newBattery = math.min(Config.BatteryMax, battery + Config.WindRatePerSec * dt)
			elseif on then
				newBattery = math.max(0, battery - mode.BatteryDrainPerSec * dt)
			end
			if math.abs(newBattery - battery) > 0.05 or (newBattery == 0 and battery ~= 0) then
				player:SetAttribute("Battery", math.floor(newBattery * 10 + 0.5) / 10)
			end
			if on and newBattery <= 0 then
				player:SetAttribute("FlashlightOn", false)
			end

			local root = rootOf(player)
			if not root or player:GetAttribute("Hidden") then
				continue
			end
			if checkBush then
				local inBush = player:GetAttribute("Crouching") == true and insideBush(root.Position)
				if player:GetAttribute("InBush") ~= inBush then
					player:SetAttribute("InBush", inBush)
				end
			end
			if emitNoise then
				local v = root.AssemblyLinearVelocity
				local speed = Vector3.new(v.X, 0, v.Z).Magnitude
				if winding then
					Game.Noise.emit(root.Position, Config.Noise.Wind, "Wind", player)
				end
				-- (Career's soft soles carry less: CareerNoiseMult, set only in a career session.)
				local soles = Survivors.stepNoise(player)
				if speed > Config.WalkSpeed + 2 then
					Game.Noise.emit(root.Position, Config.Noise.Sprint * soles, "Sprint", player)
				elseif speed > 3 and not player:GetAttribute("Crouching") then
					Game.Noise.emit(root.Position, Config.Noise.Walk * soles, "Walk", player)
				end
			end
		end
	end)
end

return Survivors
