-- ModuleScript → Server.Nights.Career.DropBoxes
-- The drop boxes along a job's roads (2026-12-16; Shared.CareerHaul's DROP_BOXES, where the
-- owner's words, the switch and every number are: Haul.Boxes).
--
--   • Who gets them. The perk "Drop boxes" (Shared.Nights.Career's UPGRADES, id Boxes.Perk; one
--     level, bought at the truck's computer like any upgrade and saved with them). When anybody
--     in the crew has it, the boxes stand in the job's town for the whole crew: looked for as the
--     job starts, and once a second after that while there are none, so one who joins out there
--     with it brings them at once. Once up they stay till the truck leaves. None in a town brawl.
--     The crew's told once: Boxes.Say seconds into a job that starts with them (its title card
--     has gone by then), at once when they come up later.
--   • Where. Career/BoxSites has the rule (the plan's roads, both shoulders; where the buildings
--     are; apart from each other and from the truck). Its last word on each spot is this part's
--     look at the ground itself (`survey`): there is ground under every corner and it's flat,
--     nothing solid stands in the box's space or a stud round it (a fence, a tree, a rock, a
--     parked car, a moped: whatever the other parts stood there first), and no front door is
--     within Boxes.Door. A spot that fails is passed over for the next best.
--   • What one is. A steel bin on a concrete foot, Boxes.Wide by Boxes.Deep by Boxes.High, its
--     open mouth and its hood to the road; DROP BOX and what's in it on a lit board on its roof
--     (both ways); a row of Boxes.Lamps green lamps on the hood's edge; a green beacon on a short
--     mast, and a lamp in the mouth. Built from parts here, anchored, in the heist's own folder:
--     not a building (so no blast or demolition has it), not a prop a car knocks down, and to a
--     car a soft wall (FreeCar.onSoft: stopped, no wear, no fire).
--   • Loot in. "Unload bag" (E, held 0.4 s, within Boxes.Prompt; the bag prompts' own tag, so it
--     shows the count and hides on an empty bag): the whole bag (Storage.bagOut). A loot model
--     let go, by hand or thrown, with its handle within Boxes.Reach of the box (3 over it): taken
--     as it's let go or as it flies (Storage.tryStore asks, after the truck and the trunks). And
--     at every beat any loot lying at rest in that space, however it came there. Each becomes the
--     entry it is ({ id, name, value, size }: Loot.entryOf) in that box's list and its model
--     goes; the board says how many and what they're worth, and parcels show in the mouth
--     (stand-ins: up to Boxes.Show). Dropped gear is never taken. Nothing comes back out.
--   • The beat. One clock for every box, Boxes.Beat seconds. The lamps count it up, one more
--     every Beat / Lamps seconds; on the beat every box's list goes into the truck at once
--     (Storage.stow: held for the truck as a trunk the bay emptied is, counted on the clock's
--     "Truck $..." line, stood in its cargo box by Career/TruckLoad), the lamps start again, the
--     board reads IN THE TRUCK a moment, a switch is heard at each box that had something and a
--     thud at the truck, and whoever put things in is told how many of theirs went and what
--     they're worth. An entry is a box's until it's the truck's, never both and never neither.
--     As the truck leaves (Session's 7 AM: `takeAll`) what's still in the boxes goes with it.
--   • The map: GameState's CareerDropBoxes (JSON, world [x, z] of each) for client Career/Map.
-- Studio: `night career boxes` (how many, where, what's in each, the beat, what the choice comes
-- to: nearest two, nearest to the truck, the building worst off) · `boxes beat` (the take, now) ·
-- `boxes sites` (the spots the plan gave, and each one the ground refused with why) ·
-- `boxes go <n>` (you, stood in front of box n and facing it; `go <n> <studs>`: that far back) ·
-- `boxes place` (taken down and put up again, as a job's start does) ·
-- `boxes check` (every box against the road, the driveways and what stands round it, now) ·
-- `boxes whole` (every box: standing, its parts, any loose, how far from where it was built) ·
-- `boxes ram <n> [studs/s]` (the crew's car, nobody in it, sent across the road into box n at
-- that pace, 40: what became of the car and of the box).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Haul = require(ReplicatedStorage.Shared.CareerHaul)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local BoxSites = require(script.Parent.BoxSites)
local Layout = require(script.Parent.Neighborhood.Layout)

local DropBoxes = {}

local B = Haul.Boxes
local QUIET = Color3.fromRGB(220, 212, 196)
local YELLOW = Color3.fromRGB(246, 198, 62)
local GREEN = Color3.fromRGB(92, 232, 150)
local DARK = Color3.fromRGB(44, 48, 52) -- (a lamp that's off)
local STEEL = Color3.fromRGB(46, 62, 74)
local LOOT_TAG = "CareerLoot"
local PROMPT_TAG = "CareerBagPrompt" -- (client Career/Carry: "(n)" after the action, hidden on an empty bag)
local TICK = 0.25
local SENT = 2.5 -- seconds the board reads IN THE TRUCK after a take

type Entry = { id: string, name: string, value: number, size: string }
type Site = BoxSites.Site
type Box = {
	n: number,
	cf: CFrame, -- on the ground under its middle, looking at the road
	site: Site,
	model: Model,
	items: { Entry },
	by: { [Player]: { n: number, value: number } }, -- who put what in since the last take
	prompt: ProximityPrompt,
	lamps: { BasePart },
	parcels: { BasePart },
	lines: { TextLabel }, -- the board's second line, both faces
	sentUntil: number,
	took: number, -- things it's sent to the truck tonight
	tookValue: number,
}

local Game: any = nil
local ctx: any = nil
local gs = Net.gameState()
local boxes: { Box } = {}
local armed = false -- (a job that may have boxes: from its start to the truck's leaving)
local gaveUp = false -- (looked, and no spot would do: not looked for again tonight)
local nextLook = 0
local sayAt: number? = nil -- (when the crew's told the boxes are out: never under a job's title card)
local beatAt = 0
local lit = -1
local tickConn: RBXScriptConnection? = nil
local softSet = false
local tonight = { n = 0, value = 0, beats = 0 }
local last = { secs = 0, spots = 0, why = "", refused = {} :: { string } }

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

local function sfx(name: string, at: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function things(n: number): string
	return if n == 1 then "thing" else "things"
end

local function total(list: { Entry }): number
	local v = 0
	for _, e in list do
		v += tonumber(e.value) or 0
	end
	return v
end

local function crew(): { Player }
	if Game and Game.Nights and typeof(Game.Nights.participants) == "function" then
		local ok, list = pcall(Game.Nights.participants)
		if ok and typeof(list) == "table" then
			return list
		end
	end
	return Players:GetPlayers()
end

-- Has `player` the perk?
local function has(player: Player): boolean
	return (tonumber(player:GetAttribute(Shared.upgradeAttr(B.Perk))) or 0) >= 1
end

local function crewHas(): Player?
	for _, p in crew() do
		if has(p) then
			return p
		end
	end
	return nil
end

local function tell(player: Player?, text: string)
	if Game and Game.Nights and typeof(Game.Nights.notify) == "function" then
		pcall(Game.Nights.notify, player, text, QUIET)
	end
end

local function part(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- The ground itself ----------------------------------------------------------------------------------

local function bodies(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- The floor straight down from `p` (nil over nothing), skipping `skip`.
local function groundAt(p: Vector3, skip: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local hit = workspace:Raycast(p + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), params)
	return hit and hit.Position
end

-- Whatever solid stands in a box's space at `cf` (and `room` studs round it), by name: nothing, {}.
local function standing(cf: CFrame, room: number, skip: { Instance }): { string }
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = skip
	over.RespectCanCollide = true
	local names: { string } = {}
	local seen: { [string]: boolean } = {}
	local size = Vector3.new(B.Wide + room * 2, B.High + 2.4, B.Deep + room * 2)
	for _, p in workspace:GetPartBoundsInBox(cf * CFrame.new(0, size.Y / 2 + 0.5, 0), size, over) do
		if p ~= workspace.Terrain then
			local m = p:FindFirstAncestorOfClass("Model")
			local name = if m then m.Name else p.Name
			if not seen[name] then
				seen[name] = true
				table.insert(names, name)
			end
		end
	end
	return names
end

-- Where a box would stand on `site` (on the ground, its look to the road), or nil and why not.
local function survey(out: any, site: Site): (CFrame?, string?)
	local O = Shared.Origin
	local grade = tonumber(out.Ground) or 0
	local mid = Vector3.new(O.X + site.p.X, grade, O.Z + site.p.Y)
	local toRoad = Vector3.new(site.toRoad.X, 0, site.toRoad.Y)
	local along = Vector3.new(-toRoad.Z, 0, toRoad.X)
	local skip = bodies()
	local low, high = math.huge, -math.huge
	for _, o in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local g = groundAt(mid + along * (o[1] * B.Wide / 2) + toRoad * (o[2] * B.Deep / 2), skip)
		if not g then
			return nil, "no ground under it"
		end
		low, high = math.min(low, g.Y), math.max(high, g.Y)
	end
	if high - low > 0.6 then
		return nil, string.format("the ground rises %.1f across it", high - low)
	end
	if math.abs(high - grade) > 3 then
		return nil, string.format("it lies %.1f off the street's grade", high - grade)
	end
	local at = Vector3.new(mid.X, high, mid.Z)
	local cf = CFrame.lookAt(at, at + toRoad)
	local there = standing(cf, 1, skip)
	if #there > 0 then
		return nil, table.concat(there, ", ") .. " in the way"
	end
	for _, h in if typeof(out.Houses) == "table" then out.Houses else {} do
		local f = typeof(h) == "table" and h.front
		if typeof(f) == "CFrame" and flat(f.Position - at).Magnitude < B.Door then
			return nil, "by a front door"
		end
	end
	return cf, nil
end

-- The box ----------------------------------------------------------------------------------------------

local function board(face: BasePart, side: Enum.NormalId): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = side
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.1 -- (it reads in the dark, as a lit sign does)
	gui.MaxDistance = 160
	gui.Parent = face
	local big = Instance.new("TextLabel")
	big.BackgroundTransparency = 1
	big.Size = UDim2.fromScale(0.94, 0.56)
	big.Position = UDim2.fromScale(0.03, 0.02)
	big.Font = Enum.Font.Oswald
	big.TextScaled = true
	big.Text = "DROP BOX"
	big.TextColor3 = YELLOW
	big.Parent = gui
	local small = Instance.new("TextLabel")
	small.BackgroundTransparency = 1
	small.Size = UDim2.fromScale(0.94, 0.36)
	small.Position = UDim2.fromScale(0.03, 0.6)
	small.Font = Enum.Font.Oswald
	small.TextScaled = true
	small.Text = ""
	small.TextColor3 = QUIET
	small.Parent = gui
	return small
end

-- What the box shows of what's in it: the board's line, the parcels in its mouth, the prompt.
local function show(b: Box)
	local n = #b.items
	local text, color = "E: UNLOAD YOUR BAG · OR DROP LOOT IN", QUIET
	if os.clock() < b.sentUntil then
		text, color = "IN THE TRUCK", GREEN
	elseif n > 0 then
		text = string.format("%d %s · %s", n, string.upper(things(n)), Config.money(total(b.items)))
		color = Color3.fromRGB(240, 236, 226)
	end
	for _, l in b.lines do
		l.Text = text
		l.TextColor3 = color
	end
	for i, p in b.parcels do
		p.Transparency = if i <= n then 0 else 1
	end
	b.prompt.ObjectText = if n > 0 then string.format("Drop box · %d in it", n) else "Drop box"
end

local function light(b: Box, n: number)
	for i, l in b.lamps do
		local on = i <= n
		l.Color = if on then GREEN else DARK
		l.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function build(n: number, site: Site, cf: CFrame): Box
	local W, D, H = B.Wide, B.Deep, B.High
	local sill = 2.45 -- (the mouth's floor: the body's top)
	local roofY = H - 0.25 -- (the roof's underside)
	local m = Instance.new("Model")
	m.Name = "DropBox"
	m:SetAttribute("DropBox", n)
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end
	-- (the foot goes a stud into the ground: a slope leaves no gap under it)
	part(m, {
		Name = "Foot",
		Size = Vector3.new(W + 0.4, 1.25, D + 0.4),
		CFrame = at(0, -0.375, 0),
		Color = Color3.fromRGB(96, 96, 94),
		Material = Enum.Material.Concrete,
	})
	local body = part(m, {
		Name = "Body",
		Size = Vector3.new(W, sill - 0.25, D),
		CFrame = at(0, (sill + 0.25) / 2, 0),
		Color = STEEL,
		Material = Enum.Material.DiamondPlate,
	})
	m.PrimaryPart = body
	for _, y in { 0.55, sill - 0.25 } do
		part(m, {
			Name = "Band",
			Size = Vector3.new(W + 0.08, 0.3, D + 0.08),
			CFrame = at(0, y, 0),
			Color = Color3.fromRGB(214, 172, 44),
			Material = Enum.Material.SmoothPlastic,
		})
	end
	part(m, {
		Name = "Back",
		Size = Vector3.new(W, roofY - sill, 0.3),
		CFrame = at(0, (sill + roofY) / 2, D / 2 - 0.15),
		Color = STEEL,
		Material = Enum.Material.DiamondPlate,
	})
	for _, side in { -1, 1 } do
		part(m, {
			Name = "Side",
			Size = Vector3.new(0.3, roofY - sill, D - 0.3),
			CFrame = at(side * (W / 2 - 0.15), (sill + roofY) / 2, -0.15),
			Color = STEEL,
			Material = Enum.Material.DiamondPlate,
		})
	end
	-- (the mouth's dark inside, so what's in it shows against something)
	part(m, {
		Name = "Lining",
		Size = Vector3.new(W - 0.6, roofY - sill, 0.05),
		CFrame = at(0, (sill + roofY) / 2, D / 2 - 0.33),
		Color = Color3.fromRGB(18, 20, 22),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CastShadow = false,
	})
	part(m, {
		Name = "Hood",
		Size = Vector3.new(W + 0.3, 0.25, D + 0.5),
		CFrame = at(0, H - 0.125, -0.25),
		Color = Color3.fromRGB(34, 44, 52),
		Material = Enum.Material.Metal,
	})
	-- The row of lamps on the hood's edge, over the mouth: the first is at the left as it's seen
	-- from the road (the box's own right).
	local lamps: { BasePart } = {}
	local gap = 0.62
	for i = 1, B.Lamps do
		lamps[i] = part(m, {
			Name = "Beat" .. i,
			Size = Vector3.new(0.42, 0.17, 0.08),
			CFrame = at(((B.Lamps + 1) / 2 - i) * gap, H - 0.125, -0.25 - (D + 0.5) / 2 - 0.04),
			Color = DARK,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CastShadow = false,
		})
	end
	-- The lamp in the mouth: what's in it is seen, and the box is, from the road.
	local glow = part(m, {
		Name = "MouthLamp",
		Size = Vector3.new(W - 1, 0.08, 0.22),
		CFrame = at(0, roofY - 0.04, -D / 2 + 0.35),
		Color = Color3.fromRGB(255, 236, 200),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
	})
	local inLight = Instance.new("PointLight")
	inLight.Range = 9
	inLight.Brightness = 0.9
	inLight.Color = Color3.fromRGB(255, 230, 190)
	inLight.Shadows = false
	inLight.Parent = glow
	-- The board on the roof: it reads from the road and from the houses.
	local sign = part(m, {
		Name = "Sign",
		Size = Vector3.new(W - 0.3, 1.25, 0.2),
		CFrame = at(0, H + 0.625, 0.15),
		Color = Color3.fromRGB(22, 24, 28),
		Material = Enum.Material.Metal,
	})
	local lines = { board(sign, Enum.NormalId.Front), board(sign, Enum.NormalId.Back) }
	-- The beacon: a green lamp on a short mast at its back corner, to be found by in the dark.
	part(m, {
		Name = "Mast",
		Size = Vector3.new(0.18, 2.1, 0.18),
		CFrame = at(W / 2 - 0.25, H + 1.05, D / 2 - 0.3),
		Color = Color3.fromRGB(58, 60, 64),
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	local beacon = part(m, {
		Name = "Beacon",
		Size = Vector3.new(0.6, 0.5, 0.6),
		CFrame = at(W / 2 - 0.25, H + 2.3, D / 2 - 0.3),
		Color = GREEN,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
	})
	local outLight = Instance.new("PointLight")
	outLight.Range = 16
	outLight.Brightness = 1.1
	outLight.Color = GREEN
	outLight.Shadows = false
	outLight.Parent = beacon
	-- What's in it, shown: parcels on the mouth's floor (stand-ins: the things themselves are
	-- entries by now). Two rows, the back one first.
	local parcels: { BasePart } = {}
	local LOOKS = {
		{ Vector3.new(0.95, 0.7, 0.8), Color3.fromRGB(150, 112, 70), Enum.Material.Cardboard },
		{ Vector3.new(0.8, 0.95, 0.7), Color3.fromRGB(112, 104, 88), Enum.Material.Fabric },
		{ Vector3.new(1.05, 0.55, 0.75), Color3.fromRGB(166, 128, 82), Enum.Material.Cardboard },
		{ Vector3.new(0.75, 0.6, 0.7), Color3.fromRGB(86, 92, 104), Enum.Material.Fabric },
		{ Vector3.new(0.9, 0.5, 0.65), Color3.fromRGB(140, 104, 64), Enum.Material.Cardboard },
		{ Vector3.new(0.7, 0.75, 0.6), Color3.fromRGB(124, 116, 96), Enum.Material.Fabric },
	}
	local pitch = (W - 1.7) / 2 -- (three across, clear of the mouth's sides)
	for i = 1, math.min(B.Show, #LOOKS) do
		local look = LOOKS[i]
		local row = if i <= 3 then 0 else 1
		local col = (i - 1) % 3
		local x = (col - 1) * pitch + (if row == 1 then 0.2 else -0.15)
		local z = if row == 0 then D / 2 - 0.85 else D / 2 - 1.75
		parcels[i] = part(m, {
			Name = "Parcel",
			Size = look[1],
			CFrame = at(x, sill + look[1].Y / 2, z) * CFrame.Angles(0, (i * 37 % 50 - 25) * math.pi / 180, 0),
			Color = look[2],
			Material = look[3],
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	end
	-- "Unload bag": at the mouth.
	local hang = Instance.new("Attachment")
	hang.Name = "DropBoxMouth"
	hang.Parent = body
	hang.WorldCFrame = at(0, sill + 0.6, -D / 2 - 0.2)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Unload bag"
	prompt.ObjectText = "Drop box"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = B.Prompt
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Base", "Unload bag")
	prompt:SetAttribute("On", true)
	prompt.Parent = hang
	CollectionService:AddTag(prompt, PROMPT_TAG)
	local top = ctx and ctx.root
	m.Parent = (top and top:FindFirstChild("Heist")) or top or workspace
	local Base = sibling("Base")
	if Base and typeof(Base.bareUnder) == "function" then
		pcall(Base.bareUnder, m, 0) -- (no grass up through its foot)
	end
	local b: Box = {
		n = n,
		cf = cf,
		site = site,
		model = m,
		items = {},
		by = {},
		prompt = prompt,
		lamps = lamps,
		parcels = parcels,
		lines = lines,
		sentUntil = 0,
		took = 0,
		tookValue = 0,
	}
	prompt.Triggered:Connect(function(player)
		DropBoxes.unloadBag(player, b)
	end)
	show(b)
	return b
end

-- Loot in ----------------------------------------------------------------------------------------------

-- Is `pos` at the box: in it, on it, or within Boxes.Reach of it?
local function inReach(b: Box, pos: Vector3): boolean
	local l = b.cf:PointToObjectSpace(pos)
	return math.abs(l.X) <= B.Wide / 2 + B.Reach
		and math.abs(l.Z) <= B.Deep / 2 + B.Reach
		and l.Y >= -1.5
		and l.Y <= B.High + 3
end

local function boxAt(pos: Vector3): Box?
	for _, b in boxes do
		if (pos - b.cf.Position).Magnitude < 14 and inReach(b, pos) then
			return b
		end
	end
	return nil
end

local function credit(b: Box, by: Player?, n: number, value: number)
	if by then
		local c = b.by[by] or { n = 0, value = 0 }
		c.n += n
		c.value += value
		b.by[by] = c
	end
end

-- Storage.tryStore's question: a loot model let go at `pos` (by hand, or flying), in neither the
-- truck nor a trunk. At a box: it's in it, and gone.
local function letGo(model: Model, pos: Vector3, by: Player?): boolean
	if #boxes == 0 or model:GetAttribute("GearId") ~= nil then
		return false
	end
	local b = boxAt(pos)
	local Loot = b and sibling("Loot")
	if not b or not Loot then
		return false
	end
	local e: Entry = Loot.entryOf(model)
	table.insert(b.items, e)
	credit(b, by, 1, tonumber(e.value) or 0)
	model:Destroy()
	show(b)
	sfx("CareerThud", pos, { Volume = 0.5, PlaybackSpeed = 0.9 })
	return true
end

-- "Unload bag": `player`'s whole bag into `b`.
function DropBoxes.unloadBag(player: Player, b: Box)
	local Storage = sibling("Storage")
	if not heist() or not b.model.Parent or not Storage or typeof(Storage.bagOut) ~= "function" then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or flat(root.Position - b.cf.Position).Magnitude > B.Prompt + 6 then
		return -- (the prompt's own reach, and a little: never from across town)
	end
	local bag: { Entry }? = Storage.bagOut(player)
	if not bag or #bag == 0 then
		return
	end
	for _, e in bag do
		table.insert(b.items, e)
	end
	local worth = total(bag)
	credit(b, player, #bag, worth)
	show(b)
	sfx("CareerCrateThud", (b.cf * CFrame.new(0, 3, 0)).Position, { Volume = 0.45 })
	local wait = math.max(1, math.ceil(B.Beat - (os.clock() - beatAt)))
	tell(
		player,
		string.format(
			"%d %s in the drop box · %s. In the truck in %d s.",
			#bag,
			things(#bag),
			Config.money(worth),
			wait
		)
	)
end

-- Loot lying at rest at a box (however it came there: taken out of a bag beside it, knocked
-- against it): in it. Not what's in a hand, nor still on its way (Handling's, till it's anchored).
local function sweep()
	local Loot = sibling("Loot")
	if not Loot or #boxes == 0 then
		return
	end
	for _, m in CollectionService:GetTagged(LOOT_TAG) do
		if not m:IsA("Model") or m:GetAttribute("HeldBy") ~= nil or m:GetAttribute("GearId") ~= nil then
			continue
		end
		local h = m.PrimaryPart
		if not h or not h.Anchored or not m:IsDescendantOf(workspace) then
			continue
		end
		local b = boxAt(h.Position)
		if b then
			local e: Entry = Loot.entryOf(m)
			table.insert(b.items, e)
			m:Destroy()
		end
	end
end

-- The take: everything in every box, into the truck. `stand` false: left held in it (the truck
-- that's leaving). How many went and what they're worth.
local function take(stand: boolean): (number, number)
	local okSweep, err = pcall(sweep)
	if not okSweep then
		warn("[Career/DropBoxes] sweep:", err)
	end
	local all: { Entry } = {}
	for _, b in boxes do
		for _, e in b.items do
			table.insert(all, e)
		end
	end
	if #all == 0 then
		return 0, 0
	end
	local Storage = sibling("Storage")
	if not Storage or typeof(Storage.stow) ~= "function" or Storage.stow(all, stand) ~= true then
		return 0, 0 -- (no truck to take them: they're the boxes' still, for the next beat)
	end
	local worth = total(all)
	local now = os.clock()
	local mine: { [Player]: { n: number, value: number } } = {}
	for _, b in boxes do
		if #b.items > 0 then
			b.took += #b.items
			b.tookValue += total(b.items)
			b.items = {}
			for p, c in b.by do
				local t = mine[p] or { n = 0, value = 0 }
				t.n += c.n
				t.value += c.value
				mine[p] = t
			end
			b.by = {}
			b.sentUntil = now + SENT
			show(b)
			if stand then
				sfx("CareerLever", (b.cf * CFrame.new(0, 3, 0)).Position, { Volume = 0.35 })
			end
		end
	end
	tonight.n += #all
	tonight.value += worth
	tonight.beats += 1
	if stand then
		local truck = ctx and typeof(ctx.truck) == "function" and ctx.truck() or nil
		if truck and truck.Parent then
			task.delay(0.3, sfx, "CareerThud", (truck:GetPivot() * CFrame.new(0, 5, 9)).Position, {
				Volume = 0.5,
				PlaybackSpeed = 0.85,
			})
		end
		for p, c in mine do
			if p.Parent then
				tell(
					p,
					string.format(
						"Drop box: your %d %s %s in the truck · %s.",
						c.n,
						things(c.n),
						if c.n == 1 then "is" else "are",
						Config.money(c.value)
					)
				)
			end
		end
	end
	return #all, worth
end

-- Session's 7 AM, before it takes up what the truck holds: what's still in the boxes goes with it.
function DropBoxes.takeAll(): (number, number)
	if #boxes == 0 then
		return 0, 0
	end
	return take(false)
end

-- Up and down ------------------------------------------------------------------------------------------

local function publish()
	if #boxes == 0 then
		gs:SetAttribute("CareerDropBoxes", nil)
		return
	end
	local rows = table.create(#boxes)
	for i, b in boxes do
		rows[i] = { math.floor(b.cf.Position.X + 0.5), math.floor(b.cf.Position.Z + 0.5) }
	end
	gs:SetAttribute("CareerDropBoxes", HttpService:JSONEncode(rows))
end

local function wipe()
	for _, b in boxes do
		b.model:Destroy()
	end
	table.clear(boxes)
	lit = -1
	sayAt = nil
	publish()
end

-- The town as BoxSites wants it: its buildings and its truck, the plan's own XZ.
local function townOf(out: any): ({ Vector2 }, Vector2?)
	local O = Shared.Origin
	local demand: { Vector2 } = {}
	for _, h in if typeof(out.Houses) == "table" then out.Houses else {} do
		local f = typeof(h) == "table" and h.front
		local m = typeof(h) == "table" and h.model
		local p: Vector3? = if typeof(f) == "CFrame"
			then f.Position
			elseif typeof(m) == "Instance" and m:IsA("Model") then m:GetPivot().Position
			else nil
		if p then
			table.insert(demand, Vector2.new(p.X - O.X, p.Z - O.Z))
		end
	end
	local spot = out.TruckSpot
	local truck = if typeof(spot) == "CFrame" then Vector2.new(spot.Position.X - O.X, spot.Position.Z - O.Z) else nil
	return demand, truck
end

-- The boxes, put up: every spot the plan gives, the choice, each one built. How many.
local function place(): number
	wipe()
	local out = ctx and ctx.out
	local plan = out and out.Plan
	last.refused = {}
	last.spots = 0
	if not out or typeof(plan) ~= "table" then
		last.why = "no town plan"
		return 0
	end
	local demand, truck = townOf(out)
	if not truck or #demand == 0 then
		last.why = "no truck spot, or no buildings, in this town"
		return 0
	end
	local t0 = os.clock()
	local spots = BoxSites.spots(Layout, plan, B)
	last.spots = #spots
	local frames: { [Site]: CFrame } = {}
	local picked = BoxSites.choose(spots, demand, truck, B, function(site: Site): boolean
		local cf, why = survey(out, site)
		if not cf then
			site.bad = why or "refused"
			table.insert(
				last.refused,
				string.format("(%.0f, %.0f) by %s: %s", site.p.X, site.p.Y, site.road, site.bad :: string)
			)
			return false
		end
		frames[site] = cf
		return true
	end)
	for i, site in picked do
		boxes[i] = build(i, site, frames[site])
	end
	last.secs = os.clock() - t0
	last.why = if #boxes > 0 then "" else "no spot would do"
	beatAt = os.clock()
	lit = -1
	publish()
	return #boxes
end

-- Looked for while a job that may have them has none: is the perk in the crew?
-- (`after`: seconds till the crew's told. A job's start: Boxes.Say, the title card's in the way.)
local function look(after: number)
	if not armed or gaveUp or #boxes > 0 then
		return
	end
	local owner = crewHas()
	if not owner then
		return
	end
	local ok, n = pcall(place)
	if not ok then
		warn("[Career/DropBoxes] place:", n)
		gaveUp = true
		wipe()
		return
	end
	if n == 0 then
		gaveUp = true
		warn("[Career/DropBoxes] no boxes in this town: " .. last.why)
		return
	end
	sayAt = os.clock() + after
end

local function step()
	if not armed or not heist() then
		return
	end
	local now = os.clock()
	if #boxes == 0 then
		if now >= nextLook then
			nextLook = now + 1
			look(0)
		end
		return
	end
	if sayAt and now >= sayAt then
		sayAt = nil
		tell(
			nil,
			string.format(
				"Drop boxes are out along the roads: %d of them, marked on your map. What's in them is in the truck every %d seconds.",
				#boxes,
				B.Beat
			)
		)
	end
	local phase = now - beatAt
	if phase >= B.Beat then
		beatAt = now
		phase = 0
		take(true)
	end
	local n = math.clamp(math.floor(phase / (B.Beat / B.Lamps)) + 1, 1, B.Lamps)
	if n ~= lit then
		lit = n
		for _, b in boxes do
			light(b, n)
		end
	end
	for _, b in boxes do
		if b.sentUntil > 0 and now >= b.sentUntil then
			b.sentUntil = 0
			show(b)
		end
	end
end

function DropBoxes.init(game_: any, _out: any?, ctx_: any?)
	Game = game_
	ctx = ctx_
	local Storage = sibling("Storage")
	if Storage and typeof(Storage.onLetGo) == "function" then
		Storage.onLetGo(letGo)
	end
	-- (to a car a box is a soft wall: it's stopped, with no wear and no fire. FreeCar.onSoft)
	if not softSet then
		softSet = true
		local mod = ServerScriptService.Server:FindFirstChild("Vehicles")
		mod = mod and mod:FindFirstChild("FreeCar")
		local ok, fc = pcall(require, mod)
		if ok and typeof(fc) == "table" and typeof(fc.onSoft) == "function" then
			fc.onSoft(function(p: BasePart): boolean
				local m = p.Parent
				return m ~= nil and m:GetAttribute("DropBox") ~= nil
			end)
		end
	end
	if not tickConn then
		local acc = 0
		tickConn = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc < TICK then
				return
			end
			acc = 0
			local ok, err = pcall(step)
			if not ok then
				warn("[Career/DropBoxes] step:", err)
			end
		end)
	end
end

local function down()
	armed = false
	gaveUp = false
	wipe()
end

function DropBoxes.start(_out: any?)
	down()
	tonight = { n = 0, value = 0, beats = 0 }
	if not Haul.DROP_BOXES or gs:GetAttribute("CareerBrawl") then
		return
	end
	armed = true
	nextLook = os.clock() + 1
	look(B.Say)
end

function DropBoxes.clear()
	down()
end

function DropBoxes.stop()
	down()
end

function DropBoxes.reset()
	down()
end

-- (Others: where each box stands, on the ground under its middle and looking at the road.)
function DropBoxes.all(): { CFrame }
	local list = table.create(#boxes)
	for i, b in boxes do
		list[i] = b.cf
	end
	return list
end

-- Studio -----------------------------------------------------------------------------------------------

-- The town's numbers for the boxes that stand: BoxSites.measure, and each box against the ground.
local function measured(): string
	local out = ctx and ctx.out
	if not out then
		return "no town"
	end
	local demand, truck = townOf(out)
	if not truck then
		return "no truck spot"
	end
	local picked = {}
	for i, b in boxes do
		picked[i] = b.site
	end
	local m = BoxSites.measure(picked, demand, truck, B)
	return string.format(
		"nearest two %.0f studs apart · nearest to the truck %.0f · %d buildings: the worst off is %.0f from a box or the truck (%.0f with none), %d further than %d (%d with none), %.0f on average",
		m.pair,
		m.truck,
		m.buildings,
		m.worst,
		m.worstBefore,
		m.far,
		B.Near,
		m.farBefore,
		m.mean
	)
end

function DropBoxes.debug(d: { [string]: any })
	d.boxes = function(player: Player, arg: any): string
		local words = string.split(string.lower(tostring(arg or "")), " ")
		local what = words[1]
		if not Haul.DROP_BOXES then
			return "DROP_BOXES is off: no boxes"
		end
		local out = ctx and ctx.out
		if what == "sites" then
			local rows = table.clone(last.refused)
			return string.format(
				"%d spots by the plan, %d boxes, %.0f ms · refused by the ground: %s",
				last.spots,
				#boxes,
				last.secs * 1000,
				if #rows > 0 then table.concat(rows, " | ") else "none"
			)
		elseif what == "place" then
			if not heist() then
				return "not on a job"
			end
			armed = true
			gaveUp = false
			local ok, n = pcall(place)
			return if ok
				then string.format(
					"%d boxes up in %.0f ms (%d spots) · %s",
					n,
					last.secs * 1000,
					last.spots,
					measured()
				)
				else "place failed: " .. tostring(n)
		elseif what == "beat" then
			if #boxes == 0 then
				return "no boxes"
			end
			beatAt = os.clock()
			local n, worth = take(true)
			return string.format("the take, now: %d %s, %s, into the truck", n, things(n), Config.money(worth))
		elseif what == "go" then
			local b = boxes[tonumber(words[2]) or 1]
			local c = player.Character
			if not b or not c then
				return "no such box, or nobody to move"
			end
			local back = tonumber(words[3]) or 3
			local feet = (b.cf * CFrame.new(0, 0, -(B.Deep / 2 + back))).Position
			local eye = feet + Vector3.new(0, 3, 0)
			c:PivotTo(CFrame.lookAt(eye, Vector3.new(b.cf.Position.X, eye.Y, b.cf.Position.Z)))
			return string.format(
				"in front of box %d, %.1f studs off its mouth (world %.0f, %.1f, %.0f)",
				b.n,
				back,
				eye.X,
				eye.Y,
				eye.Z
			)
		elseif what == "ram" then
			-- (the crew's car set down across the road from box n, nobody in it, and sent straight
			-- at its mouth at that pace, held there for two seconds: what it did to the car and
			-- to the box)
			local b = boxes[tonumber(words[2]) or 1]
			local car = ctx and typeof(ctx.car) == "function" and ctx.car() or nil
			if not b or not car or not car.Model or not car.Model.Parent then
				return "no such box, or no car on this job"
			end
			local speed = tonumber(words[3]) or 40
			for _, p in car.occupants() do
				pcall(car.unboard, p)
			end
			local body = b.model.PrimaryPart :: BasePart
			local was = body.CFrame
			local from = (b.cf * CFrame.new(0, 3, -(B.Deep / 2 + 26))).Position
			car.teleport(CFrame.lookAt(from, Vector3.new(b.cf.Position.X, from.Y, b.cf.Position.Z)))
			car.setEngine(true)
			task.wait(1.2) -- (settled on its wheels)
			local hp0 = car.hp()
			local t0 = os.clock()
			local fastest, nearest = 0, math.huge
			while os.clock() - t0 < 2 do
				car.push(speed)
				task.wait(0.05)
				fastest = math.max(fastest, car.speed())
				nearest = math.min(nearest, flat(car.position() - b.cf.Position).Magnitude)
			end
			car.push(0)
			task.wait(0.6)
			local loose = 0
			for _, x in b.model:GetDescendants() do
				if x:IsA("BasePart") and not x.Anchored then
					loose += 1
				end
			end
			local hp1 = car.hp()
			return string.format(
				"box %d rammed at %g studs/s (the car reached %.1f): the car's hp %s -> %s, %s, its middle came to %.1f studs from the box's and rests %.1f from it · the box moved %.3f studs, turned %.3f deg, %d of its parts loose, %s",
				b.n,
				speed,
				fastest,
				if hp0 then string.format("%.3f", hp0) else "none",
				if hp1 then string.format("%.3f", hp1) else "none",
				if car.isBurnt() then "BURNT" else "not burnt",
				nearest,
				flat(car.position() - b.cf.Position).Magnitude,
				(body.Position - was.Position).Magnitude,
				math.deg(math.acos(math.clamp(body.CFrame.LookVector:Dot(was.LookVector), -1, 1))),
				loose,
				if b.model.Parent then "still standing" else "GONE"
			)
		elseif what == "whole" then
			-- (every box: where it stands against where it was built, its parts, all anchored)
			local rows = {}
			for i, b in boxes do
				local body = b.model.PrimaryPart
				local parts, loose = 0, 0
				for _, x in b.model:GetDescendants() do
					if x:IsA("BasePart") then
						parts += 1
						if not x.Anchored then
							loose += 1
						end
					end
				end
				rows[i] = string.format(
					"%d: %s, %d parts, %d loose, %.3f studs from where it was built",
					b.n,
					if b.model.Parent then "standing" else "GONE",
					parts,
					loose,
					if body then flat(body.Position - b.cf.Position).Magnitude else -1
				)
			end
			return if #rows > 0 then table.concat(rows, " | ") else "no boxes"
		elseif what == "check" then
			if #boxes == 0 or not out then
				return "no boxes"
			end
			local rows = {}
			local plan = out.Plan
			for i, b in boxes do
				local skip = bodies()
				table.insert(skip, b.model)
				local road = if typeof(out.RoadDist) == "function" then out.RoadDist(b.cf.Position) else -1
				local front = (b.cf * CFrame.new(0, 0, -B.Deep / 2)).Position
				local edge = if typeof(out.RoadDist) == "function" then out.RoadDist(front) else -1
				local mouth = math.huge
				for _, mth in if typeof(plan) == "table" and plan.mouths then plan.mouths else {} do
					mouth = math.min(mouth, (mth - b.site.p).Magnitude)
				end
				local door = math.huge
				for _, h in if typeof(out.Houses) == "table" then out.Houses else {} do
					local f = typeof(h) == "table" and h.front
					if typeof(f) == "CFrame" then
						door = math.min(door, flat(f.Position - b.cf.Position).Magnitude)
					end
				end
				local there = standing(b.cf, 0.4, skip)
				local g = groundAt(b.cf.Position, skip)
				rows[i] = string.format(
					"%d: %.1f from the centre line, its front %.1f (the carriageway ends at %g) · nearest driveway or walk %.0f · nearest front door %.0f · the ground %.2f under its foot's top · %s",
					b.n,
					road,
					edge,
					tonumber(out.RoadHalf) or 11,
					mouth,
					door,
					if g then b.cf.Position.Y - g.Y else -1,
					if #there > 0 then "IN ITS SPACE: " .. table.concat(there, ", ") else "nothing in its space"
				)
			end
			return table.concat(rows, " | ")
		end
		if #boxes == 0 then
			local owner = crewHas()
			return string.format(
				"no boxes · %s · %s · the perk: %s",
				if gs:GetAttribute("CareerBrawl")
					then "a town brawl"
					elseif not heist() then "not on a job"
					elseif gaveUp then "none could be placed: " .. last.why
					else "armed",
				if armed then "looking once a second" else "not looking",
				if owner then owner.Name .. " has it" else "nobody in the crew has it"
			)
		end
		local rows = {}
		local held, heldValue = 0, 0
		for i, b in boxes do
			held += #b.items
			heldValue += total(b.items)
			rows[i] = string.format(
				"%d (%.0f, %.1f, %.0f) %s: %d in it %s, %d sent",
				b.n,
				b.cf.Position.X,
				b.cf.Position.Y,
				b.cf.Position.Z,
				b.site.road,
				#b.items,
				Config.money(total(b.items)),
				b.took
			)
		end
		local truck = ctx and typeof(ctx.truck) == "function" and ctx.truck() or nil
		local owner = crewHas()
		return string.format(
			"%d boxes, seed %s · in them now %d %s · next take in %.1f s (lamps %d of %d) · sent tonight %d %s in %d takes · the truck: %s things, $%s · %s · the perk: %s || %s",
			#boxes,
			tostring(out and out.Seed),
			held,
			Config.money(heldValue),
			math.max(0, B.Beat - (os.clock() - beatAt)),
			math.max(lit, 0),
			B.Lamps,
			tonight.n,
			Config.money(tonight.value),
			tonight.beats,
			tostring(truck and truck:GetAttribute("StoredCount")),
			tostring(truck and truck:GetAttribute("StoredValue")),
			measured(),
			if owner then owner.Name .. " has it" else "nobody has it now",
			table.concat(rows, " | ")
		)
	end
end

return DropBoxes
