-- ModuleScript → Server.Nights.Night3.Captives
-- The Choir's captives: iron cages in the basement, each with someone hooded in burlap sitting in
-- the straw. Their locks rusted through long ago, but the doors are stiff: wrenching one open is
-- loud (the basement hears it). Let someone out and they press whatever they kept hidden into
-- your hand, say what they know, and shuffle about outside the cage: a harmless bystander
-- (server/Bystanders) to talk to or, if you must, to knock over with the bat.
--
--   Captives.build(Game, root)   once: up to three cages where the floor is clear
--   Captives.reset(rng)          every round: doors shut, someone back inside each
--   Captives.stop()
--   Captives.onRelease           set by the night: (cage position, player) when a cage is wrenched
--                                open (the first one brings one of the Choir down: Cultists.cage)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(ReplicatedStorage.Shared.Nights.Night3)
local Net = require(ReplicatedStorage.Shared.Net)
local Kit = require(script.Parent.Kit)
local Motion = require(script.Parent.Parent.Parent.Motion)

local Captives = {}
Captives.onRelease = nil :: ((Vector3, Player) -> ())?

local BF = Data.Layout.BF
local GROUP = "Night3"
local W, D, H = 5, 4.6, 6.6 -- cage outside: width, depth, height
local IRON = Color3.fromRGB(46, 42, 40)
local RUST = Color3.fromRGB(92, 58, 40)
local STRAW = Color3.fromRGB(150, 124, 70)
local BURLAP = Color3.fromRGB(124, 100, 70)
local PALE = Color3.fromRGB(214, 206, 186)
local OPEN_ANGLE = math.rad(105) -- (swings out, away from the straw)

local Game
local root: Instance
local cages: { any } = {}
local token = 0

-- (night-local x, z, facing x, z): against a wall, facing into the room
local CANDIDATES = {
	-- (in order: the first three that fit and sit 14+ apart; the crypt's walls are all sarcophagi)
	{ 120.6, 86, -1, 0 }, -- ossuary, east wall
	{ -6, 3.4, 0, 1 }, -- south hall, south wall
	{ -36, 3.4, 0, 1 }, -- cistern, south wall by the hall door
	{ 60, 14, 0, 1 }, -- robing room, between the cots
	{ 120.6, 110, -1, 0 },
	{ 12, 32.6, 0, -1 }, -- south hall, north wall
}

local LOOK = {
	-- (grimy, not mannequin-pale: the flashlight washes light colours out to white)
	skin = Color3.fromRGB(128, 112, 98),
	torso = Color3.fromRGB(78, 64, 48),
	legs = Color3.fromRGB(64, 54, 42),
}

local LINES = {
	caged = {
		"Please. Before they come back to sing.",
		"Is it day yet? They took my candle.",
		"Don't look into the pit. It looks back.",
		"Shh. If you're quiet it thinks you're one of them.",
		"Gold masks come down to pray. Keep your light off their faces.",
	},
	free = {
		"They count the candles. When the last one's lit, it wakes.",
		"I can't leave. It knows my name now. You still can.",
		"Go. I'll stay quiet. I'm good at being quiet now.",
		"The boat. If it's still there, take it. Don't look back.",
	},
	bonk = {
		"Why?! I thought you came to help!",
		"Ah! Please, please, no more—",
		"I deserved that. I sang with them, once.",
	},
	again = {
		"Again, then. It's quieter than the singing.",
		"You sound just like them.",
	},
}

local GIFTS = {
	{ battery = 30, text = 'They press a battery into your hand. "You\'ll need it more than me."' },
	{ coins = 6, text = 'They tip coins into your palm. "For the ferryman."' },
	{ battery = 20, text = '"Here." A battery, still warm from their hand.' },
}

-- The cage ----------------------------------------------------------------------------------------------

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude

local function clearAt(base: CFrame): boolean
	-- Floor under it, nothing solid in its box, no prompt or writing close by.
	local hit = workspace:Raycast(base.Position + Vector3.new(0, 2, 0), Vector3.new(0, -4, 0), ray)
	if not hit or math.abs(hit.Position.Y - base.Position.Y) > 0.6 then
		return false
	end
	overlap.FilterDescendantsInstances = { workspace.Terrain }
	local box = base * CFrame.new(0, H / 2 + 0.25, -0.6)
	for _, q in workspace:GetPartBoundsInBox(box, Vector3.new(W + 0.4, H - 0.4, D + 1.6), overlap) do
		if q.CanCollide or q.Name == "Writing" or q:FindFirstChildWhichIsA("ProximityPrompt") then
			return false
		end
	end
	local around = workspace:GetPartBoundsInRadius(base.Position, 6, overlap)
	for _, q in around do
		if q:FindFirstChildWhichIsA("ProximityPrompt") or q.Name == "Writing" then
			return false
		end
	end
	return true
end

local function bars(parent: Instance, from: CFrame, n: number, step: number, height: number)
	for i = 0, n - 1 do
		Kit.part(
			parent,
			Vector3.new(0.14, height, 0.14),
			from * CFrame.new(i * step, height / 2, 0),
			IRON,
			Enum.Material.CorrodedMetal,
			{ Name = "Bar", CastShadow = true }
		)
	end
end

local function buildCage(parent: Instance, base: CFrame, rng: Random): any
	local m = Instance.new("Model")
	m.Name = "Cage"
	m.Parent = parent
	local hw, hd = W / 2, D / 2
	-- Base plate, roof frame, corner posts.
	Kit.part(m, Vector3.new(W, 0.3, D), base * CFrame.new(0, 0.15, 0), IRON, Enum.Material.CorrodedMetal)
	Kit.part(m, Vector3.new(W, 0.25, D), base * CFrame.new(0, H - 0.12, 0), IRON, Enum.Material.CorrodedMetal)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		Kit.part(
			m,
			Vector3.new(0.36, H, 0.36),
			base * CFrame.new(c[1] * (hw - 0.18), H / 2, c[2] * (hd - 0.18)),
			RUST,
			Enum.Material.CorrodedMetal
		)
	end
	-- Bars: back and both sides, with a rusted band round the middle.
	local barH = H - 0.55
	bars(m, base * CFrame.new(-hw + 0.6, 0.3, hd - 0.18), 8, (W - 1.2) / 7, barH)
	for _, sx in { -1, 1 } do
		-- (Turned the same way on both sides, so each row runs front to back along its wall.)
		local side = base * CFrame.new(sx * (hw - 0.18), 0.3, -hd + 0.6) * CFrame.Angles(0, math.rad(-90), 0)
		bars(m, side, 7, (D - 1.2) / 6, barH)
		Kit.part(
			m,
			Vector3.new(0.12, 0.22, D),
			base * CFrame.new(sx * (hw - 0.18), H * 0.48, 0),
			RUST,
			Enum.Material.CorrodedMetal
		)
	end
	Kit.part(
		m,
		Vector3.new(W, 0.22, 0.12),
		base * CFrame.new(0, H * 0.48, hd - 0.18),
		RUST,
		Enum.Material.CorrodedMetal
	)
	-- Inside: straw, a tin bowl, a chain off the back.
	for _ = 1, 9 do
		Kit.part(
			m,
			Vector3.new(rng:NextNumber(0.8, 1.8), 0.08, rng:NextNumber(0.3, 0.7)),
			base
				* CFrame.new(rng:NextNumber(-1.8, 1.8), 0.34, rng:NextNumber(-1.4, 1.6))
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
			STRAW:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.35)),
			Enum.Material.Grass,
			{ CanCollide = false, CastShadow = false }
		)
	end
	local bowl = Kit.part(
		m,
		Vector3.new(0.3, 0.9, 0.9),
		base * CFrame.new(1.6, 0.45, 1.4) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(110, 108, 100),
		Enum.Material.Metal,
		{ CanCollide = false }
	)
	bowl.Shape = Enum.PartType.Cylinder
	for i = 0, 5 do
		Kit.part(
			m,
			Vector3.new(0.16, 0.34, 0.1),
			base
				* CFrame.new(-1.2, 4.6 - i * 0.32, hd - 0.4)
				* CFrame.Angles(0, if i % 2 == 0 then 0 else math.rad(90), 0),
			IRON,
			Enum.Material.Metal,
			{ CanCollide = false }
		)
	end
	-- The door: hinged on the left post, a broken hasp on the right.
	local door = Instance.new("Model")
	door.Name = "CageDoor"
	door.Parent = m
	local dw = W - 0.72
	local doorCF = base * CFrame.new(0, 0, -hd + 0.18)
	Kit.part(door, Vector3.new(dw, 0.2, 0.16), doorCF * CFrame.new(0, 0.45, 0), RUST, Enum.Material.CorrodedMetal)
	Kit.part(door, Vector3.new(dw, 0.2, 0.16), doorCF * CFrame.new(0, H - 0.5, 0), RUST, Enum.Material.CorrodedMetal)
	Kit.part(door, Vector3.new(dw, 0.18, 0.14), doorCF * CFrame.new(0, H * 0.48, 0), RUST, Enum.Material.CorrodedMetal)
	bars(door, doorCF * CFrame.new(-dw / 2 + 0.3, 0.45, 0), 7, (dw - 0.6) / 6, H - 0.95)
	local hasp = Kit.part(
		door,
		Vector3.new(0.3, 0.5, 0.3),
		doorCF * CFrame.new(dw / 2 - 0.15, H * 0.5, -0.12),
		RUST,
		Enum.Material.CorrodedMetal,
		{ Name = "Hasp" }
	)
	-- (the padlock rusted through: it hangs off the post by its shackle)
	Kit.part(
		m,
		Vector3.new(0.5, 0.6, 0.22),
		doorCF * CFrame.new(dw / 2 + 0.05, H * 0.44 - 0.5, -0.3) * CFrame.Angles(0, 0, math.rad(25)),
		RUST,
		Enum.Material.CorrodedMetal,
		{ Name = "BrokenLock", CanCollide = false }
	)
	for _, d in door:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = true
		end
	end
	local hinge = Motion.hinge(door, doorCF * CFrame.new(-dw / 2 - 0.18, 0, 0))
	local prompt = Kit.prompt(hasp, "Wrench open", "Cage", 1.6, 7)
	-- Where they sit (on the straw) and where they step out to.
	local seat = Instance.new("Seat")
	seat.Name = "CaptiveSeat"
	seat.Size = Vector3.new(1.6, 0.2, 1.6)
	seat.CFrame = base * CFrame.new(0, 0.3, 0.6) -- (facing the door)
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	seat.Transparency = 1
	seat:SetAttribute("Floating", true)
	seat.Parent = m
	return {
		model = m,
		base = base,
		hinge = hinge,
		prompt = prompt,
		seat = seat,
		outside = (base * CFrame.new(0, 0, -hd - 3)).Position,
		open = false,
		who = nil :: Model?,
	}
end

-- The captive -------------------------------------------------------------------------------------------

local function sack(model: Model)
	local head = model:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local function weld(p: BasePart, onto: BasePart?)
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = onto or head, p
		w.Parent = p
		p.Parent = model
	end
	-- A ragged smock hem and rope round the wrists.
	local hips = model:FindFirstChild("LowerTorso") :: BasePart?
	if hips then
		local rng = Random.new()
		for i = 0, 6 do
			local strip = Instance.new("Part")
			strip.Name = "Rag"
			strip.Size = Vector3.new(0.3, rng:NextNumber(0.7, 1.3), 0.06)
			strip.Color = LOOK.torso:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.3))
			strip.Material = Enum.Material.Fabric
			local a = i / 7 * math.pi * 2
			strip.CFrame = hips.CFrame
				* CFrame.Angles(0, a, 0)
				* CFrame.new(0, -0.55, -0.55)
				* CFrame.Angles(math.rad(rng:NextNumber(-12, 4)), 0, math.rad(rng:NextNumber(-8, 8)))
			weld(strip, hips)
		end
	end
	for _, side in { "LeftLowerArm", "RightLowerArm" } do
		local arm = model:FindFirstChild(side) :: BasePart?
		if arm then
			local rope = Instance.new("Part")
			rope.Name = "Rope"
			rope.Shape = Enum.PartType.Cylinder
			rope.Size = Vector3.new(0.16, 0.78, 0.78)
			rope.Color = Color3.fromRGB(150, 128, 90)
			rope.Material = Enum.Material.Fabric
			rope.CFrame = arm.CFrame * CFrame.new(0, -0.35, 0) * CFrame.Angles(0, 0, math.rad(90))
			weld(rope, arm)
		end
	end
	local bag = Instance.new("Part")
	bag.Name = "Sack"
	bag.Size = Vector3.new(1.42, 1.62, 1.42)
	bag.Color = BURLAP
	bag.Material = Enum.Material.Fabric
	bag.CFrame = head.CFrame * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(4))
	weld(bag)
	for _, x in { -0.28, 0.28 } do
		local hole = Instance.new("Part")
		hole.Name = "EyeHole"
		hole.Size = Vector3.new(0.2, 0.14, 0.04)
		hole.Color = Color3.fromRGB(8, 6, 5)
		hole.Material = Enum.Material.SmoothPlastic
		hole.CFrame = bag.CFrame * CFrame.new(x, 0.08, -0.72)
		weld(hole)
	end
	local tie = Instance.new("Part")
	tie.Name = "Rope"
	tie.Shape = Enum.PartType.Cylinder
	tie.Size = Vector3.new(0.18, 1.2, 1.2)
	tie.Color = Color3.fromRGB(150, 128, 90)
	tie.Material = Enum.Material.Fabric
	tie.CFrame = head.CFrame * CFrame.new(0, -0.6, 0) * CFrame.Angles(0, 0, math.rad(90))
	weld(tie)
end

local function gift(player: Player, rng: Random)
	local g = GIFTS[rng:NextInteger(1, #GIFTS)]
	if g.battery then
		local b = player:GetAttribute("Battery") or 0
		player:SetAttribute("Battery", math.min(Config.BatteryMax, b + g.battery))
	end
	if g.coins and Game.Data and Game.Data.addCoins then
		pcall(Game.Data.addCoins, player, g.coins)
	end
	Net.Event:FireClient(player, "Notify", g.text, PALE)
end

local function fill(c: any)
	local mine = token
	task.spawn(function()
		local model = Game.Bystanders.spawn(c.seat.CFrame * CFrame.new(0, -0.1, 0), {
			group = GROUP,
			name = "a captive",
			parent = c.model,
			look = LOOK,
			pose = "sit",
			seat = c.seat,
			wander = 0,
			dress = sack,
			speed = 4,
			lines = { near = LINES.caged, bonk = LINES.bonk, again = LINES.again },
		})
		if not model then
			return
		end
		if mine ~= token then
			model:Destroy()
			return
		end
		c.who = model
	end)
end

local function release(c: any, player: Player, rng: Random)
	if c.open then
		return
	end
	c.open = true
	c.prompt.Enabled = false
	c.hinge.to(OPEN_ANGLE, 1.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	Net.Event:FireAllClients("Sfx", "DoorCreak", c.base.Position, { PlaybackSpeed = 0.7, Volume = 1.2 })
	if Game.Noise then
		Game.Noise.emit(c.base.Position, 60, "Creak", player)
	end
	if Captives.onRelease then
		task.spawn(Captives.onRelease, c.base.Position, player)
	end
	local who = c.who
	if who and who.Parent then
		local B = Game.Bystanders
		B.setLines(who, { near = LINES.free })
		B.setPose(who, "wander")
		B.setHome(who, c.outside, 6)
		task.delay(1.2, function()
			if who.Parent then
				B.walkTo(who, c.outside)
				B.say(who, "You... you opened it. Thank you. Thank you.")
			end
		end)
		task.delay(4.5, function()
			if player.Parent then
				gift(player, rng)
			end
		end)
	end
	if Game.Nights and Game.Nights.feed then
		pcall(Game.Nights.feed, player.DisplayName .. " freed a captive.")
	end
end

-- API -------------------------------------------------------------------------------------------------

function Captives.build(game_, parent: Instance)
	Game = game_
	root = Instance.new("Folder")
	root.Name = "Captives"
	root.Parent = parent
	ray.FilterDescendantsInstances = {}
	local rng = Random.new(6624)
	local picked = {}
	for _, c in CANDIDATES do
		if #picked >= 3 then
			break
		end
		local at = Kit.W(c[1], BF, c[2])
		-- (the door is the cage's front, -Z: lookAt points it into the room)
		local base = CFrame.lookAt(at, at + Vector3.new(c[3], 0, c[4]))
		local far = true
		for _, p in picked do
			if (p.Position - at).Magnitude < 14 then
				far = false
			end
		end
		if far and clearAt(base) then
			table.insert(picked, base)
		end
	end
	for _, base in picked do
		local c = buildCage(root, base, rng)
		c.prompt.Triggered:Connect(function(player)
			release(c, player, Random.new())
		end)
		table.insert(cages, c)
	end
	print(string.format("[Night3] %d captives' cages", #cages))
	if Game.Bystanders then
		Game.Bystanders.preload({ LOOK })
	end
end

function Captives.reset()
	token += 1
	if not Game or not Game.Bystanders then
		return
	end
	Game.Bystanders.clear(GROUP)
	for _, c in cages do
		c.open = false
		c.who = nil
		c.hinge.set(0)
		c.prompt.Enabled = true
		fill(c)
	end
end

function Captives.stop()
	token += 1
	if Game and Game.Bystanders then
		Game.Bystanders.clear(GROUP)
	end
end

return Captives
