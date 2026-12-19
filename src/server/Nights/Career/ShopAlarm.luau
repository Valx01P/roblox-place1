-- ModuleScript → Server.Nights.Career.ShopAlarm
-- The shops' burglar alarm (2026-12-18, the owner: "some houses should have alarms that go off
-- regardless of if anyone calls 911, like the tech/jewelry/clothes store"). The tech shop, the
-- jeweller's and the boutique are shut for the night and nobody lives there to phone: each has
-- an alarm box on its front wall, beside the door, that brings the police by itself.
--   Set off by: anyone inside the shop on a job (however they got in: a picked lock, a cut
--   pane, a hole in the wall), or one of the break-in noises on its own property (glass put in,
--   an axe through the door, boards pried, a blast, a car through the wall).
--   The entry delay: ENTRY seconds from that, the box chirps (quicker over the last three) and
--   its lens blinks amber. Nothing has been called yet.
--   Dealing with it, before or during the delay:
--     • cut it: hold E on the box CUT seconds ("Cut the alarm"; the same prompt on a touch
--       screen). Quiet. A box that's cut is dead for the night: walk in as you like.
--     • smash it: a rock (anything thrown at THROWN studs/s or faster) or a blast within BLAST
--       studs. Dead for the night too.
--   Left alone, it goes off: a siren at the box (modest: a third of a police car's, heard to
--   about a block) and a red strobe for RING seconds, the police called at once
--   (Cops.dispatch(house, "alarm", who): nobody phones, nothing is said on screen; the HUD's
--   "Police on the way" is the police's own) and the shop's guards sent to where the intruder
--   stands. Cutting or smashing the box then stops the noise; the car is already coming.
--   It sets itself again REARM seconds after it stops ringing, once nobody is inside.
-- The guards and the cameras are as they were: this is one more thing, not instead of them.
-- Ordinary houses have none.
-- The bank (2026-12-18, the owner: "some bank in town that you can break into, but doing so
-- instantly triggers alarms and so you have to be quick, since police will come"): its box is
-- KINDS.Bank's. No entry delay: the moment anyone is inside, a break-in noise is made on its
-- property or one of its doors is forced (a pick, a torch, an axe: Tools.onForced), it rings and
-- the police are called. And it is wired in: no "Cut the alarm", a rock does nothing to it and a
-- blast doesn't quiet it. ShopAlarm.BANK_AT_ONCE = false: the bank's box is a shop's (8 s, and
-- it can be cut or smashed).
--
-- ShopAlarm.ON = false: no box is stood and nothing here runs: the shops as they were.
--
--   ShopAlarm.init(Game, out) · ShopAlarm.start(out?) (a heist's start: the boxes, set) ·
--   ShopAlarm.clear() / stop() (7 AM: the boxes gone)
--   ShopAlarm.state(house) -> string?    "Set" | "Entry" | "Ringing" | "Rung" | "Cut"
--   ShopAlarm.debug(d)                   night career alarm [go | trip | cut | fix | ring]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Residents = require(script.Parent.Residents)
local kit = Residents.kit

local ShopAlarm = {}

-- The switch (the header). false: the shops have no alarm, as before 2026-12-18.
ShopAlarm.ON = true
-- The bank's alarm rings at once and can't be cut (the header). false: as a shop's.
ShopAlarm.BANK_AT_ONCE = true

-- Tunables ---------------------------------------------------------------------------------------------

local ENTRY = 8 -- seconds from the break-in to the alarm going off
-- Whose front wall has a box, by the building's kind. `entry`: its own delay (ENTRY); `fixed`:
-- it can't be cut or smashed; `what`: how the crime reads.
local KINDS: { [string]: { entry: number?, fixed: boolean?, what: string? } } = {
	TechShop = {},
	JewelryStore = {},
	Boutique = {},
	Bank = { entry = 0, fixed = true, what = "set off the bank's alarm" },
	Lab = { what = "set off the lab's alarm" }, -- (a shop's box: 8 s, and it can be cut)
	Dealership = { what = "set off the dealership's alarm" }, -- (Neighborhood/Dealership: a shop's box)
}
local CUT = 3 -- seconds of E on the box
local RING = 40 -- seconds the siren and the strobe go
local REARM = 90 -- seconds after that before it's set again
local THROWN = 16 -- studs/s: a thrown thing this fast smashes the box (a camera's)
local BLAST = 12 -- a blast this close does
local REACH = 9 -- the prompt's
-- The siren: the game's own (Sounds.Siren, a police car's at 0.9 from 30 to 700 studs), a third as
-- loud, pitched up so it isn't taken for a car, and gone by about a block. The owner takes
-- meetings and has had other sounds halved: it starts modest.
local SIREN = {
	Volume = 0.3,
	PlaybackSpeed = 1.3,
	Looped = true,
	RollOffMode = Enum.RollOffMode.InverseTapered,
	RollOffMinDistance = 14,
	RollOffMaxDistance = 220,
}
local SIREN_CHUNK = 28 -- seconds a keyed sound may run (client UI/Scares: 30 at the most), then it's started again
local CHIRP = { Volume = 0.5, PlaybackSpeed = 1.5, RollOffMinDistance = 6, RollOffMaxDistance = 60 }
local NOISES: { [string]: boolean } = { Glass = true, Axe = true, Pry = true, Explosion = true, Crash = true }

local HOUSING = Color3.fromRGB(226, 222, 210)
local TRIM = Color3.fromRGB(52, 54, 58)
local AMBER = Color3.fromRGB(255, 170, 40)
local RED = Color3.fromRGB(255, 50, 40)
local IDLE = Color3.fromRGB(120, 34, 30)
local GREEN = Color3.fromRGB(60, 220, 110)
local DEAD = Color3.fromRGB(46, 44, 44)

-- State ----------------------------------------------------------------------------------------------

type Box = {
	house: any,
	model: Model,
	body: BasePart,
	lens: BasePart,
	led: BasePart,
	light: PointLight,
	prompt: ProximityPrompt,
	state: string, -- Set | Entry | Ringing | Rung | Cut
	at: number, -- os.clock() the state began
	who: Player?, -- whoever set it off
	where: Vector3?,
	why: string?, -- what set it off, for `career alarm`
	nextChirp: number,
	nextSiren: number,
	how: string?, -- "cut" | "smashed"
	touch: RBXScriptConnection?,
	entry: number, -- seconds from the break-in to its ringing (ENTRY; the bank's 0)
	fixed: boolean, -- wired in: no cutting it, no smashing it (the bank's)
	what: string, -- the crime it is to set it off
}

local Game: any = nil
local map: any = nil
local started = false
local hooked = false -- (Tools.onForced is listened to)
local live = false
local boxes: { Box } = {}
local folder: Folder? = nil
local gs = Net.gameState()

-- The box ----------------------------------------------------------------------------------------------

local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.IgnoreWater = true

-- Where on the shop's front wall the box goes: beside the door, at a hand's height. house.front
-- stands a few studs out from the wall's middle, looking at it; a ray from a little to one side
-- finds the wall's face (a pane is passed over for a solid stretch when there is one).
local function mount(house: any): CFrame?
	local front = house.front
	if typeof(front) ~= "CFrame" then
		return nil
	end
	wallParams.FilterDescendantsInstances = { kit.folder(), folder :: any }
	local firstHit: RaycastResult? = nil
	for _, side in { 4.5, -4.5, 6.5, -6.5, 3, -3, 8.5, -8.5 } do
		local from = (front * CFrame.new(side, 4.6, 0)).Position
		local hit = workspace:Raycast(from, front.LookVector * 12, wallParams)
		if hit and hit.Instance and math.abs(hit.Normal.Y) < 0.3 then
			local glass = hit.Instance.Material == Enum.Material.Glass or hit.Instance.Transparency > 0.2
			if not glass then
				return CFrame.lookAt(hit.Position, hit.Position + hit.Normal)
			end
			firstHit = firstHit or hit
		end
	end
	if firstHit then
		return CFrame.lookAt(firstHit.Position, firstHit.Position + firstHit.Normal)
	end
	return nil
end

local function piece(
	model: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- A wall bell box: a pale steel housing with a lid seam, a louvred sounder, a domed strobe lens on
-- top, a small status lamp, a keyswitch and the conduit its wires leave by. `at`: on the wall's
-- face, -Z out of the wall (CFrame.lookAt(face, face + normal)).
local function build(house: any, at: CFrame): Box
	local model = Instance.new("Model")
	model.Name = "ShopAlarmBox"
	model:SetAttribute("HouseId", house.id)
	local out = at * CFrame.new(0, 0, -0.2) -- (the housing's middle, 0.2 out of the wall)
	local body = piece(model, "Housing", Vector3.new(1.5, 1.9, 0.4), out, HOUSING, Enum.Material.Metal)
	piece(model, "Lid", Vector3.new(1.36, 1.76, 0.08), out * CFrame.new(0, 0, -0.22), HOUSING, Enum.Material.Metal)
	piece(model, "Seam", Vector3.new(1.52, 0.05, 0.42), out * CFrame.new(0, 0.55, 0), TRIM, Enum.Material.Metal)
	for i = 0, 4 do -- (the sounder's louvres)
		piece(
			model,
			"Louvre",
			Vector3.new(0.9, 0.06, 0.06),
			out * CFrame.new(0, -0.1 - i * 0.14, -0.27) * CFrame.Angles(math.rad(-25), 0, 0),
			TRIM,
			Enum.Material.Metal
		)
	end
	piece(
		model,
		"Collar",
		Vector3.new(0.12, 0.62, 0.62),
		out * CFrame.new(0, 1.0, -0.02) * CFrame.Angles(0, 0, math.rad(90)),
		TRIM,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	local lens = piece(
		model,
		"LightBox", -- (a lit shape's name: a day brawl dulls it, Career/Brawl's LENSES)
		Vector3.new(0.5, 0.5, 0.5),
		out * CFrame.new(0, 1.22, -0.02),
		IDLE,
		Enum.Material.Glass,
		Enum.PartType.Ball
	)
	lens.Transparency = 0.15
	local led = piece(
		model,
		"StatusLamp",
		Vector3.new(0.05, 0.12, 0.12),
		out * CFrame.new(-0.5, 0.74, -0.25) * CFrame.Angles(0, math.rad(90), 0),
		GREEN,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	piece(
		model,
		"Keyswitch",
		Vector3.new(0.06, 0.16, 0.16),
		out * CFrame.new(0.5, 0.74, -0.25) * CFrame.Angles(0, math.rad(90), 0),
		TRIM,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	piece(
		model,
		"Conduit",
		Vector3.new(1.6, 0.14, 0.14),
		out * CFrame.new(0.45, -1.75, 0.08) * CFrame.Angles(0, 0, math.rad(90)),
		TRIM,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	piece(model, "Gland", Vector3.new(0.24, 0.12, 0.24), out * CFrame.new(0.45, -0.98, 0.08), TRIM, Enum.Material.Metal)
	local light = Instance.new("PointLight")
	light.Name = "Strobe"
	light.Color = RED
	light.Range = 26
	light.Brightness = 0
	light.Enabled = false
	light.Parent = lens
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CutPrompt"
	prompt.ActionText = "Cut the alarm"
	prompt.ObjectText = "Alarm box"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = CUT
	prompt.MaxActivationDistance = REACH
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	model.PrimaryPart = body
	model.Parent = folder
	return {
		house = house,
		model = model,
		body = body,
		lens = lens,
		led = led,
		light = light,
		prompt = prompt,
		state = "Set",
		at = os.clock(),
		who = nil,
		where = nil,
		why = nil,
		nextChirp = 0,
		nextSiren = 0,
		how = nil,
		touch = nil,
		entry = ENTRY,
		fixed = false,
		what = "set off a shop's alarm",
	}
end

-- States ------------------------------------------------------------------------------------------------

local function sirenKey(b: Box): string
	return "ShopAlarm" .. tostring(b.house.id)
end

local function quiet(b: Box)
	Net.Event:FireAllClients("SfxStop", sirenKey(b))
	b.light.Enabled = false
	b.light.Brightness = 0
end

local function look(b: Box)
	local s = b.state
	b.model:SetAttribute("AlarmState", s)
	if s == "Cut" then
		b.lens.Color, b.lens.Material = DEAD, Enum.Material.Glass
		b.led.Color, b.led.Material = DEAD, Enum.Material.Metal
		b.prompt.Enabled = false
	elseif s == "Set" or s == "Rung" then
		b.lens.Color, b.lens.Material = IDLE, Enum.Material.Glass
		b.led.Color, b.led.Material = if s == "Set" then GREEN else AMBER, Enum.Material.Neon
		b.prompt.Enabled = not b.fixed
	else
		b.led.Color, b.led.Material = RED, Enum.Material.Neon
		b.prompt.Enabled = not b.fixed
	end
end

local function set(b: Box, s: string)
	b.state = s
	b.at = os.clock()
	look(b)
end

-- Dead for the night (cut: quiet; smashed: its own crack).
local function kill(b: Box, how: string, by: Player?)
	if b.state == "Cut" or b.fixed then
		return -- (dead already, or the bank's: wired in)
	end
	quiet(b)
	b.how = how
	set(b, "Cut")
	if how == "smashed" then
		kit.sfx("CareerSpark", b.body, { Volume = 0.8, RollOffMaxDistance = 70 })
		kit.crime(by, "smashed an alarm box", false, b.house)
	else
		kit.sfx("CareerKeyBeep", b.body, { Volume = 0.4, PlaybackSpeed = 0.7, RollOffMaxDistance = 30 })
		kit.crime(by, "cut an alarm", false, b.house)
	end
end

-- It goes off: the siren, the strobe, the police and the guards.
local function ring(b: Box)
	set(b, "Ringing")
	b.nextSiren = 0
	b.light.Enabled = true
	local who = if b.who and b.who.Parent then b.who else nil
	local where = b.where
	local r = who and kit.rootOf(who)
	if r then
		where = r.Position
	end
	kit.crime(who, b.what, false, b.house)
	kit.dispatch(b.house, "alarm", who)
	local guards = kit.part("Guards")
	if guards and type(guards.alert) == "function" and where then
		pcall(guards.alert, b.house, where, who, "alarm")
	end
end

-- The break-in's begun: the entry delay (none at the bank: it rings now).
local function trip(b: Box, who: Player?, where: Vector3?, why: string)
	if b.state ~= "Set" then
		if b.state == "Entry" and who and not b.who then
			b.who, b.where = who, where
		end
		return
	end
	b.who, b.where, b.why = who, where, why
	b.nextChirp = 0
	set(b, "Entry")
	if b.entry <= 0 then
		ring(b)
	end
end

local function someoneInside(b: Box): (Player?, Vector3?)
	for _, p in kit.survivors() do
		local r = kit.rootOf(p)
		if r and p:GetAttribute("Status") == "Alive" and not p:GetAttribute("InCutscene") then
			if kit.inHouse(b.house, r.Position) then
				return p, r.Position
			end
		end
	end
	return nil, nil
end

local function tick(b: Box, t: number)
	local s = b.state
	if s == "Cut" or not b.model.Parent then
		return
	end
	if s == "Set" then
		local p, at = someoneInside(b)
		if p then
			trip(b, p, at, "someone inside")
		end
	elseif s == "Entry" then
		local left = b.entry - (t - b.at)
		if left <= 0 then
			ring(b)
			return
		end
		if t >= b.nextChirp then
			b.nextChirp = t + (if left <= 3 then 0.33 else 1)
			kit.sfx("CareerKeyBeep", b.body, CHIRP)
		end
		-- (The lens blinks amber, twice a second.)
		local on = (t - b.at) % 0.5 < 0.25
		b.lens.Color = if on then AMBER else IDLE
		b.lens.Material = if on then Enum.Material.Neon else Enum.Material.Glass
	elseif s == "Ringing" then
		if t - b.at >= RING then
			quiet(b)
			set(b, "Rung")
			return
		end
		if t >= b.nextSiren then
			b.nextSiren = t + SIREN_CHUNK
			local props: { [string]: any } = table.clone(SIREN)
			props.MaxTime = math.min(SIREN_CHUNK + 1, RING - (t - b.at) + 0.5)
			Net.Event:FireAllClients("SfxStart", sirenKey(b), "Siren", b.body, props)
		end
		-- (The strobe: red, about three flashes a second.)
		local on = (t - b.at) % 0.34 < 0.17
		b.lens.Color = if on then RED else IDLE
		b.lens.Material = if on then Enum.Material.Neon else Enum.Material.Glass
		b.light.Brightness = if on then 2.2 else 0
	elseif s == "Rung" then
		if t - b.at >= REARM and not someoneInside(b) then
			b.who, b.where, b.why = nil, nil, nil
			set(b, "Set")
		end
	end
end

-- Public -------------------------------------------------------------------------------------------------

local function boxOf(house: any): Box?
	for _, b in boxes do
		if b.house == house then
			return b
		end
	end
	return nil
end

function ShopAlarm.state(house: any): string?
	local b = boxOf(house)
	return if b then b.state else nil
end

function ShopAlarm.clear()
	live = false
	for _, b in boxes do
		quiet(b)
		if b.touch then
			b.touch:Disconnect()
		end
		b.model:Destroy()
	end
	table.clear(boxes)
end

function ShopAlarm.stop()
	ShopAlarm.clear()
end

function ShopAlarm.start(out: any?)
	if out then
		map = out
	end
	ShopAlarm.clear()
	if not ShopAlarm.ON or gs:GetAttribute("CareerBrawl") then
		return -- (off, or a town brawl: nobody's coming, Cops.dispatch)
	end
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "CareerShopAlarms"
		f.Parent = workspace
		folder = f
	end
	for _, house in (map and map.Houses) or {} do
		if type(house) == "table" and KINDS[house.kind] then
			local at = mount(house)
			if at then
				local b = build(house, at)
				local rule = KINDS[house.kind]
				if rule.what then
					b.what = rule.what
				end
				if ShopAlarm.BANK_AT_ONCE then
					b.entry = rule.entry or ENTRY
					b.fixed = rule.fixed == true
				end
				b.model:SetAttribute("Fixed", b.fixed)
				b.prompt.Triggered:Connect(function(p: Player)
					kill(b, "cut", p)
				end)
				-- (A thrown thing: the body alone takes a touch, for this.)
				b.body.CanTouch = true
				b.touch = b.body.Touched:Connect(function(hit: BasePart)
					if b.state == "Cut" then
						return
					end
					local speed, by = kit.thrown(hit)
					if speed and speed >= THROWN then
						kill(b, "smashed", by)
					end
				end)
				look(b)
				table.insert(boxes, b)
			else
				warn("[ShopAlarm] no wall found for " .. tostring(house.id))
			end
		end
	end
	live = #boxes > 0
end

function ShopAlarm.describe(): string
	if not ShopAlarm.ON then
		return "the shops' alarm is off (ShopAlarm.ON)"
	end
	if #boxes == 0 then
		return "no alarm box (no job on, or this town's shop has no front wall to hang one on)"
	end
	local t = os.clock()
	local rows = {}
	for _, b in boxes do
		local s = b.state
		local more = ""
		if s == "Entry" then
			more = string.format(" %.1f s left of %d (%s)", b.entry - (t - b.at), b.entry, tostring(b.why))
		elseif s == "Ringing" then
			more = string.format(" %.0f s left of %d (%s)", RING - (t - b.at), RING, tostring(b.why))
		elseif s == "Rung" then
			more = string.format(" set again in %.0f s", math.max(0, REARM - (t - b.at)))
		elseif s == "Cut" then
			more = " (" .. tostring(b.how) .. ")"
		end
		if b.fixed then
			more ..= " [no delay, can't be cut]"
		end
		table.insert(rows, string.format("%s %s: %s%s", tostring(b.house.kind), tostring(b.house.id), s, more))
	end
	return table.concat(rows, " · ")
end

-- night career bank [go | door | hall | tellers | vaultdoor | vault | office | counting | back]:
-- no word, where the bank is and how it stands (its rooms' loot spots, its doors, its safes, its
-- alarm); a word, you stood there (Neighborhood/Bank's house.stand). Here because the alarm is
-- the bank's own rule; the building is Neighborhood/Bank.
local function bankDebug(player: Player?, arg: any): string
	local bank: any = nil
	for _, house in (map and map.Houses) or {} do
		if type(house) == "table" and house.kind == "Bank" then
			bank = house
			break
		end
	end
	if not bank then
		return "no bank in this town (Layout.BANK, or no site fitted)"
	end
	local a = string.lower(tostring(arg or ""))
	local stand = type(bank.stand) == "table" and bank.stand[a]
	if a ~= "" then
		if typeof(stand) ~= "CFrame" or not (player and player.Character) then
			return "bank [go | door | hall | tellers | vaultdoor | vault | office | counting | back]"
		end
		player.Character:PivotTo(stand)
		return "at the bank: " .. a .. " · alarm " .. tostring(ShopAlarm.state(bank) or "none")
	end
	local rooms = {}
	for _, r in bank.rooms or {} do
		table.insert(rooms, string.format("%s %d", tostring(r.name), #(r.loot or {})))
	end
	local locked, open = 0, 0
	for _, s in bank.doorStates or {} do
		if type(s) == "table" then
			locked += if s.locked then 1 else 0
			open += if s.open then 1 else 0
		end
	end
	local f = bank.front
	local parts = 0
	if typeof(bank.model) == "Instance" then
		for _, x in bank.model:GetDescendants() do
			parts += if x:IsA("BasePart") then 1 else 0
		end
	end
	return string.format(
		"the bank at %.0f, %.0f (tier %s, %d parts) · loot spots: %s · doors %d (%d locked, %d open) · windows %d · safes %d · cameras %d · guard routes %d · alarm %s",
		if typeof(f) == "CFrame" then f.Position.X else 0,
		if typeof(f) == "CFrame" then f.Position.Z else 0,
		tostring(bank.tier),
		parts,
		table.concat(rooms, ", "),
		#(bank.doors or {}),
		locked,
		open,
		#(bank.windows or {}),
		#(bank.safes or {}),
		#(bank.cameras or {}),
		#(bank.guardRoutes or {}),
		tostring(ShopAlarm.state(bank) or "none")
	)
end

-- night career alarm: every box and how it stands. `go`: stands you in front of the nearest box.
-- `trip`: its entry delay starts as if you'd broken in. `ring`: it goes off now. `cut`: as the
-- prompt. `fix`: every box new and set.
function ShopAlarm.debug(d: { [string]: any })
	d.bank = bankDebug
	d.alarm = function(player: Player?, arg: any): string
		local a = string.lower(tostring(arg or ""))
		if a == "fix" then
			ShopAlarm.start()
			return "set again: " .. ShopAlarm.describe()
		end
		local r = player and (kit.rootOf(player) or (player.Character and player.Character.PrimaryPart))
		local best, bestD = nil, math.huge
		for _, b in boxes do
			local dd = if r then (b.body.Position - r.Position).Magnitude else 0
			if dd < bestD then
				best, bestD = b, dd
			end
		end
		if a == "" or not best then
			return ShopAlarm.describe()
		end
		local b = best :: Box
		if a == "go" and player and player.Character then
			local face = b.body.CFrame -- (-Z out of the wall)
			local stand = face.Position + face.LookVector * 4 - Vector3.new(0, 1.6, 0)
			player.Character:PivotTo(CFrame.lookAt(stand, Vector3.new(face.Position.X, stand.Y, face.Position.Z)))
			return string.format("at the %s's alarm box · %s", tostring(b.house.kind), ShopAlarm.describe())
		elseif a == "trip" then
			trip(b, player, if r then r.Position else nil, "debug")
		elseif a == "ring" then
			b.who, b.where, b.why = player, if r then r.Position else nil, "debug"
			if b.state ~= "Cut" then
				ring(b)
			end
		elseif a == "cut" then
			kill(b, "cut", player)
		elseif a == "smash" then
			kill(b, "smashed", player)
		else
			return "alarm [go | trip | ring | cut | smash | fix]"
		end
		return ShopAlarm.describe()
	end
end

function ShopAlarm.init(a: any, o: any?)
	if o ~= nil then
		Game, map = a, o
	elseif type(a) == "table" and a.Houses ~= nil then
		map = a
	else
		Game = a
	end
	if started or not ShopAlarm.ON then
		return
	end
	started = true
	if Game and Game.Noise then
		Game.Noise.listen(function(pos: Vector3, _radius: number, kind: string, source: Player?)
			if not live or not NOISES[kind] then
				return
			end
			for _, b in boxes do
				if b.state == "Cut" then
					continue
				end
				if kind == "Explosion" and (b.body.Position - pos).Magnitude <= BLAST and not b.fixed then
					kill(b, "smashed", source)
				elseif b.state == "Set" and (kit.inHouse(b.house, pos) or kit.atBuilding(b.house, pos, 3)) then
					trip(b, source, pos, string.lower(kind))
				end
			end
		end)
	end
	-- (A door of the bank's forced, quietly or not: Career/Tools tells. A shop's lock picked is
	-- still nothing until someone is inside.)
	local tools = kit.part("Tools")
	if not hooked and tools and type(tools.onForced) == "function" then
		hooked = true
		tools.onForced(function(what: string, model: Instance, house: any, by: Player?, how: string)
			if not live or what ~= "door" then
				return
			end
			for _, b in boxes do
				local same = b.house == house or (type(house) == "table" and house.id == b.house.id)
				if b.entry <= 0 and b.state == "Set" and same then
					local at = if model:IsA("PVInstance") then model:GetPivot().Position else nil
					trip(b, by, at, "a door forced (" .. tostring(how) .. ")")
				end
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		for _, b in boxes do
			if b.who == p then
				b.who = nil
			end
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.08 or not live then
			return
		end
		acc = 0
		if gs:GetAttribute("CareerPhase") ~= "Heist" or gs:GetAttribute("CareerBrawl") then
			return
		end
		local t = os.clock()
		for _, b in boxes do
			local ok, err = pcall(tick, b, t)
			if not ok then
				warn("[ShopAlarm]", err)
			end
		end
	end)
end

return ShopAlarm
