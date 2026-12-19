-- ModuleScript → Server.Nights.Career.RoomLights
-- The town's room lights at night, and the switches on its walls (2026-12-15, the owner: "by
-- default, only the gas station is lit up at night, the apartment hallways ... and the police
-- station ... all other houses will have their lights turned off, since people are trying to
-- sleep, except for the party house, and each house will have a light switch in each room").
--
-- One registry owns every indoor light. The builders (Neighborhood/Houses, LandmarkKit and the
-- landmarks on it) say what a building's rooms are while they build it; when it's done
-- (`finish`) this module looks through the building once and takes every lamp that stands in
-- one of those rooms: a ceiling "Fixture" and its PointLight, a floor lamp, a display strip. From
-- then on a room's light is one thing: `on` or not, set here and nowhere else.
--   • What's lit by default goes by the building's kind (POLICY): homes and the estate dark, the
--     party house lit, the apartments' shared core lit and its units dark, the three shops
--     closed and dark, the gas station and the police station lit, the abandoned house with no
--     lights at all. Lamps outside any room (a porch lamp, a shop's sign, a flood, a street
--     light) aren't in the registry: they stay as they were built.
--   • A room with lights gets a switch plate on a wall beside its door (`place`): a
--     ProximityPrompt like every other thing you use, a rocker that tips, a click. No text.
--   • Someone up and about puts the light on where they are (`person`): a resident on edge or
--     running, a guard who has heard or seen something (on his round he leaves the lights be), an
--     officer in a dark room (Residents calls for its own people; guards and officers are found
--     here, `watch`). A room its own people lit goes dark again a minute after they've settled;
--     one an officer lit stays on.
--   • What's dark is really dark to those who look (`litAt`, `darkFor`): Residents' kit.lit asks
--     here first, and a room with its light off halves how far anyone sees you (DARK_ROOM_SIGHT).
--   • A wall that goes takes its plate (it's hidden and its prompt is off until the wall's back);
--     a lamp that falls or is hidden is dead until the morning, whatever the switch says
--     (Career/Demolish puts its Light out; nothing here puts it on again while it's off its
--     ceiling). A new town registers afresh; the old one's buildings are dropped (`prune`).
--
-- The switches (each one alone):
--   NIGHT_LIGHTS     false: no registry, no plates; every building is lit by its own dice, as
--                    it was before 2026-12-15 (the builders' old paths, untouched).
--   SWITCHES         false: no plates and no prompts (the lights still follow the policy).
--   PEOPLE           false: nobody but a player puts a light on.
--   TRUE_LIT         false: "lit" is what it was (inside any building counts as lit), and a dark
--                    room hides nobody.
--   DARK_ROOM_SIGHT  1: a dark room doesn't shorten anyone's sight (TRUE_LIT's own effect stays).
--   APARTMENT_OPEN   false: the apartments' lobby door is locked again and a tenant minds
--                    someone in the shared hall as before. (The fire exit is as it always was,
--                    either way: locked from outside, open from inside by Search.door's latch.)
--
-- Debug: `night career lights [state | list <id> | on <id> | off <id> | all on|off | default |
-- room <id> <n> [on|off] | here | near [studs] | audit [id] | sight | noise [kind] [radius]]`.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)

local Server = script.Parent.Parent.Parent

local RoomLights = {}

-- Switches ---------------------------------------------------------------------------------------------

RoomLights.NIGHT_LIGHTS = true
RoomLights.SWITCHES = true
RoomLights.PEOPLE = true
RoomLights.TRUE_LIT = true
RoomLights.DARK_ROOM_SIGHT = 0.5
RoomLights.APARTMENT_OPEN = true

-- Tunables ---------------------------------------------------------------------------------------------

-- By the building's kind: are its rooms lit by default, do they get plates, are its lamps taken
-- at all. (A room may say otherwise for itself: the apartments' core.)
type Policy = { on: boolean, plates: boolean, adopt: boolean }
local DARK_HOME: Policy = { on = false, plates = true, adopt = true }
local OPEN_ALL_NIGHT: Policy = { on = true, plates = false, adopt = true } -- (staff's switches aren't yours)
local POLICY: { [string]: Policy } = {
	Home = DARK_HOME,
	Hood = DARK_HOME,
	Rich = DARK_HOME,
	Mansion = DARK_HOME,
	Apartment = DARK_HOME, -- (its units; the core's rooms are declared lit, with no plate)
	Party = { on = true, plates = true, adopt = true },
	TechShop = DARK_HOME, -- (closed: dark inside, its sign still lit outside)
	JewelryStore = DARK_HOME,
	Boutique = DARK_HOME,
	Bank = DARK_HOME, -- (Neighborhood/Bank: shut for the night)
	Dealership = DARK_HOME, -- (Neighborhood/Dealership, 2026-12-18: closed, its signs and its lot lit)
	GasStation = OPEN_ALL_NIGHT,
	TruckStop = OPEN_ALL_NIGHT, -- (Neighborhood/TruckStop, 2026-12-18)
	Hotel = DARK_HOME, -- (Neighborhood/Hotel: its rooms; the lobby, the lounge and the halls are declared lit)
	Motel = DARK_HOME, -- (Neighborhood/Motel: its rooms; the office is declared lit, with no plate)
	BurgerPlace = OPEN_ALL_NIGHT, -- (Neighborhood/BurgerPlace, 2026-12-18: open at night, as the gas station)
	Casino = OPEN_ALL_NIGHT, -- (Neighborhood/Casino: open all night, every room lit)
	Police = OPEN_ALL_NIGHT,
	Abandoned = { on = false, plates = false, adopt = false }, -- (no power: its rooms are only known to be dark)
}

local TAG = "CareerLightSwitch" -- (a plate's model: Career/Demolish leaves anything tagged alone; `watch` hides it)
local PLATE = {
	height = 3.7, -- its middle, over the floor (a hand's height)
	w = 0.52,
	h = 0.86,
	reach = 5, -- the prompt's
	sight = true, -- the prompt needs a clear line (not from the far side of its wall)
	tilt = 10, -- degrees the rocker tips
}
-- Studs past a doorway's edge a plate is tried at. (Not nearer: a prompt goes to whichever of
-- two things with the same key is nearer you, a door's measured to its leaf's nearest point, so a
-- plate hard by the frame would take the E meant for the door from anyone not square in front of it.)
local OFFSETS = { 1.3, 1.8, 2.4, 3.1, 3.9 }
local STEP = 0.5 -- ...and along any wall, when there's no room beside a door
local BESIDE = 4 -- (the audit: a plate within this of its doorway's edge is "beside" it)
local FACE_OUT, FACE_IN = 1.0, 2.8 -- a wall's face is this far outside / inside a room's line at the most
local SWING = 0.45 -- a plate keeps this clear of a door's swing
local OFF_FIXTURE = Color3.fromRGB(150, 146, 136) -- (a dull lamp, as the builders' own unlit one)
local OFF_GLOW = Color3.fromRGB(70, 70, 72)
local KEEP_GLOW = { Screen = true, Led = true, Glow = true } -- (a monitor, an LED, a flame: not the room's)
local GLOW_MIN = 0.3 -- studs: a neon part smaller than this is a detail, not a light
local REACT = 0.6 -- seconds from someone's wanting the light to the click
local PEOPLE_OFF_AFTER = 60 -- seconds after the last of them was up in it, a room a resident lit goes dark again (0: never)
local NEAR_ROOM = 1.0 -- studs outside a room's rectangle that are still that room (a doorway's sill)
local TICK = 0.5
local CACHE = 0.25 -- seconds a player's "in the dark" answer is kept

-- State ------------------------------------------------------------------------------------------------

type Item = {
	part: BasePart,
	light: Light?,
	pos: Vector3,
	look: boolean, -- a glowing part: it's dull when off
	onColor: Color3,
	onMaterial: Enum.Material,
	offColor: Color3,
}
type Pane = { pane: BasePart, on: Color3, off: Color3 }
type Plate = {
	model: Model,
	back: BasePart,
	rocker: BasePart,
	led: BasePart,
	base: CFrame, -- the rocker's, flat
	prompt: ProximityPrompt,
	parts: { BasePart },
	wall: BasePart,
	wallPos: Vector3,
	out: Vector3, -- world: out of the wall, into the room
	alive: boolean,
	room: any,
}
type Room = {
	b: any,
	index: number,
	name: string,
	floor: any,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	y0: number,
	y1: number,
	default: boolean,
	on: boolean,
	wantPlate: boolean,
	-- (how far along the walls its plate is from the nearest doorway; nil: it has no doorway)
	fromDoor: number?,
	openings: { any }?,
	items: { Item },
	lights: number, -- how many of `items` are lamps (have a Light)
	panes: { Pane },
	plates: { Plate },
	by: string?, -- who last set it: "player" | "person" | "officer" | nil (as built)
	offAt: number?,
	pending: boolean?,
}
type Building = {
	id: string,
	kind: string,
	model: Model,
	frame: CFrame,
	shell: Instance?,
	policy: Policy,
	rooms: { Room },
	hinges: { { x: number, y: number, z: number, r: number, dx: number, dz: number } }, -- (dx, dz: from the hinge along the shut leaf)
	tint: { on: Color3, off: Color3 }?,
	center: Vector3,
	reach: number,
	done: boolean,
	noSpot: number, -- rooms that wanted a plate and found no wall for one
}
type Box = { part: BasePart, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, wall: boolean }

local buildings: { Building } = {}
local byId: { [string]: Building } = {}
local inited = false
local token = 0 -- (a heist's: a click still on its way when the heist ends does nothing)
local Game: any = nil
local darkCache: { [Player]: { t: number, at: Vector3, dark: boolean } } = setmetatable({}, { __mode = "k" }) :: any

-- Helpers ----------------------------------------------------------------------------------------------

local function survivors(): any
	if Game and Game.Survivors then
		return Game.Survivors
	end
	local ok, s = pcall(require, Server.Survivors)
	return if ok then s else nil
end

-- The old town's buildings go (their models are destroyed with it).
local function prune()
	for i = #buildings, 1, -1 do
		local b = buildings[i]
		if b.model.Parent == nil or not b.model:IsDescendantOf(game) then
			table.remove(buildings, i)
			if byId[b.id] == b then
				byId[b.id] = nil
			end
		end
	end
end

local function kindOf(b: Building): string
	local k = b.model:GetAttribute("HouseKind")
	return if typeof(k) == "string" then k else b.kind
end

-- Still up where it was built, and to be seen: a lamp that fell with its ceiling (loose, or lying
-- in the rubble) or was hidden with it is not, till Demolish puts the house back.
local function alive(it: Item): boolean
	local p = it.part
	return p.Parent ~= nil and p.Anchored and p.Transparency < 0.98 and (p.Position - it.pos).Magnitude < 0.3
end

local function applyItem(it: Item, on: boolean)
	local ok = alive(it)
	local want = on and ok
	local l = it.light
	if l and l.Enabled ~= want then
		l.Enabled = want
	end
	if it.look and ok then
		local p = it.part
		local m = if want then it.onMaterial else Enum.Material.SmoothPlastic
		if p.Material ~= m then
			p.Material = m
			p.Color = if want then it.onColor else it.offColor
		end
	end
end

-- Is there light in it: switched on, and a lamp still up (a room that never had one is as its
-- building is by default).
local function isLit(room: Room): boolean
	if not room.on then
		return false
	end
	if room.lights == 0 then
		return room.default
	end
	for _, it in room.items do
		if it.light and alive(it) then
			return true
		end
	end
	return false
end

-- A window's glass from the street: warm with the room's light behind it. (Not one that's
-- broken or cracked: Career/Handling's look, and its to put back.)
local function tint(w: Pane, on: boolean)
	local p = w.pane
	if p.Parent == nil or p.Transparency >= 0.9 or p:GetAttribute("Broken") == true or p:FindFirstChild("Cracks") then
		return
	end
	local c = if on then w.on else w.off
	if p.Color ~= c then
		p.Color = c
	end
	local tr = if on then 0.45 else 0.55
	if math.abs(p.Transparency - tr) > 0.005 then
		p.Transparency = tr
	end
end

local function plateLook(pl: Plate)
	local on = pl.room.on
	local a = math.rad(if on then -PLATE.tilt else PLATE.tilt)
	pl.rocker.CFrame = pl.base * CFrame.Angles(a, 0, 0)
	-- (A locator: a dot of amber while the room's dark, so the switch can be found.)
	pl.led.Material = if on then Enum.Material.SmoothPlastic else Enum.Material.Neon
	pl.led.Color = if on then Color3.fromRGB(96, 78, 58) else Color3.fromRGB(255, 176, 72)
	pl.prompt.ActionText = if on then "Turn off" else "Turn on"
end

local function setRoom(room: Room, on: boolean, by: string?)
	room.on = on
	room.by = by
	room.offAt = nil
	for _, it in room.items do
		applyItem(it, on)
	end
	local glow = isLit(room)
	for _, w in room.panes do
		tint(w, glow)
	end
	for _, pl in room.plates do
		if pl.model.Parent then
			plateLook(pl)
		end
	end
end

local function click(at: Vector3)
	Net.Event:FireAllClients("Sfx", "Click", at, { Volume = 0.6, PlaybackSpeed = 0.85, RollOffMaxDistance = 45 })
end

-- Where a room's switch is heard: a plate that's still on its wall, else the room's middle.
local function clickAt(room: Room): Vector3
	for _, pl in room.plates do
		if pl.alive and pl.model.Parent then
			return pl.back.Position
		end
	end
	local b = room.b
	return b.frame:PointToWorldSpace(
		Vector3.new((room.x0 + room.x1) / 2, room.y0 + PLATE.height, (room.z0 + room.z1) / 2)
	)
end

-- The room of building-local (x, y, z), if any. (From just under its floor to just over its
-- ceiling: a lamp hangs under its own room's ceiling, never in the room over it.)
local function roomOf(b: Building, x: number, y: number, z: number, slack: number?): Room?
	local s = slack or 0
	for _, r in b.rooms do
		if
			x >= r.x0 - s
			and x <= r.x1 + s
			and z >= r.z0 - s
			and z <= r.z1 + s
			and y >= r.y0 - 0.2
			and y <= r.y1 + 0.3
		then
			return r
		end
	end
	return nil
end

-- The room a world point is in: its own rectangle, else the nearest within NEAR_ROOM (a sill).
local function roomAt(pos: Vector3): Room?
	for _, b in buildings do
		local c = b.center
		if math.abs(pos.X - c.X) < b.reach and math.abs(pos.Z - c.Z) < b.reach then
			local l = b.frame:PointToObjectSpace(pos)
			local r = roomOf(b, l.X, l.Y, l.Z) or roomOf(b, l.X, l.Y, l.Z, NEAR_ROOM)
			if r then
				return r
			end
		end
	end
	return nil
end

-- Building ---------------------------------------------------------------------------------------------

-- A building's start: nil with NIGHT_LIGHTS off (every call below takes nil and does nothing).
-- opts: { id, kind (a POLICY key), frame, shell (where its walls are), tint? ({ on, off }: its
-- windows' glass lit and unlit) }.
function RoomLights.begin(model: Model, opts: { [string]: any }): Building?
	if not RoomLights.NIGHT_LIGHTS then
		return nil
	end
	prune()
	local kind = tostring(opts.kind or "Home")
	local b: Building = {
		id = tostring(opts.id),
		kind = kind,
		model = model,
		frame = opts.frame,
		shell = opts.shell,
		policy = POLICY[kind] or DARK_HOME,
		rooms = {},
		hinges = {},
		tint = opts.tint,
		center = (opts.frame :: CFrame).Position,
		reach = 0,
		done = false,
		noSpot = 0,
	}
	table.insert(buildings, b)
	byId[b.id] = b
	return b
end

-- Are this building's lamps the registry's (every fixture is built whole, whatever its dice)?
function RoomLights.wired(b: Building?): boolean
	return b ~= nil and b.policy.adopt
end

-- One room: a rectangle on its walls' lines, building-local, y0 its floor and y1 its ceiling.
-- spec: { name, floor (the key its openings are listed under), x0, x1, z0, z1, y0, y1, on?
-- (lit by default, whatever the building's kind), plate? (false: no switch), openings? (its own
-- list, where the building's doesn't have them: a garage) }.
function RoomLights.room(b: Building?, spec: { [string]: any }): Room?
	if not b then
		return nil
	end
	local on = b.policy.on
	if spec.on ~= nil then
		on = spec.on == true
	end
	local plate = b.policy.plates
	if spec.plate ~= nil then
		plate = spec.plate == true
	end
	local room: Room = {
		b = b,
		index = #b.rooms + 1,
		name = tostring(spec.name or "room"),
		floor = spec.floor,
		x0 = math.min(spec.x0, spec.x1),
		x1 = math.max(spec.x0, spec.x1),
		z0 = math.min(spec.z0, spec.z1),
		z1 = math.max(spec.z0, spec.z1),
		y0 = spec.y0,
		y1 = spec.y1,
		default = on,
		on = on,
		wantPlate = plate,
		openings = spec.openings,
		items = {},
		lights = 0,
		panes = {},
		plates = {},
	}
	table.insert(b.rooms, room)
	return room
end

-- A hinged door: where its hinge is and its leaf's middle (world), and how wide the leaf. No
-- plate goes where it swings (`swept`).
function RoomLights.door(b: Building?, hinge: Vector3, leafW: number, leaf: Vector3)
	if not b then
		return
	end
	local l = b.frame:PointToObjectSpace(hinge)
	local c = b.frame:PointToObjectSpace(leaf)
	local dx, dz = c.X - l.X, c.Z - l.Z
	local len = math.max(math.sqrt(dx * dx + dz * dz), 1e-3)
	table.insert(b.hinges, { x = l.X, y = l.Y, z = l.Z, r = leafW, dx = dx / len, dz = dz / len })
end

-- Is building-local (x, z) where a door of this floor swings, or behind it when it stands open?
-- A door opens away from whoever opens it, to either side of its wall, a little past square: so
-- it's everywhere within the leaf's reach of the hinge but the wall running on behind the hinge
-- (a plate there is beside the open door, never behind it).
local function swept(b: Building, x: number, z: number, floorY: number, margin: number): boolean
	for _, h in b.hinges do
		if math.abs(h.y - floorY) < 4 then
			local dx, dz = x - h.x, z - h.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < h.r + margin and (d < 0.9 or (dx * h.dx + dz * h.dz) / d > -0.3) then
				return true
			end
		end
	end
	return false
end

-- A part's box in the building's frame.
local function boxOf(frame: CFrame, d: BasePart, shell: Instance?): Box
	local rel = frame:ToObjectSpace(d.CFrame)
	local s = d.Size / 2
	local rx, ry, rz = rel.XVector, rel.YVector, rel.ZVector
	local ex = math.abs(rx.X) * s.X + math.abs(ry.X) * s.Y + math.abs(rz.X) * s.Z
	local ey = math.abs(rx.Y) * s.X + math.abs(ry.Y) * s.Y + math.abs(rz.Y) * s.Z
	local ez = math.abs(rx.Z) * s.X + math.abs(ry.Z) * s.Y + math.abs(rz.Z) * s.Z
	-- A wall: a solid, upright, square-on block of the shell.
	local wall = shell ~= nil
		and d.CanCollide
		and d.Anchored
		and d.Transparency < 0.5
		and d:IsA("Part")
		and (d :: Part).Shape == Enum.PartType.Block
		and math.abs(ry.Y) > 0.999
		and (math.abs(rx.X) > 0.999 or math.abs(rx.Z) > 0.999)
		and d:IsDescendantOf(shell :: Instance)
	return {
		part = d,
		x0 = rel.X - ex,
		x1 = rel.X + ex,
		y0 = rel.Y - ey,
		y1 = rel.Y + ey,
		z0 = rel.Z - ez,
		z1 = rel.Z + ez,
		wall = wall,
	}
end

-- One look through the building: every part's box (for the plates), and every lamp and glowing
-- thing that stands in one of its rooms taken into that room.
local function scan(b: Building): { Box }
	local frame = b.frame
	local boxes: { Box } = {}
	for _, d in b.model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Transparency >= 0.98 then
				continue
			end
			local box = boxOf(frame, d, b.shell)
			table.insert(boxes, box)
			if d.Material == Enum.Material.Neon and not d:FindFirstChildWhichIsA("Light") then
				local s = d.Size
				if math.max(s.X, s.Y, s.Z) >= GLOW_MIN and not KEEP_GLOW[d.Name] then
					local l = frame:PointToObjectSpace(d.Position)
					local room = roomOf(b, l.X, l.Y, l.Z)
					if room then
						table.insert(room.items, {
							part = d,
							pos = d.Position,
							look = true,
							onColor = d.Color,
							onMaterial = d.Material,
							offColor = d.Color:Lerp(OFF_GLOW, 0.72),
						})
					end
				end
			end
		elseif d:IsA("Light") then
			local p = d.Parent
			if p and p:IsA("BasePart") then
				local l = frame:PointToObjectSpace(p.Position)
				local room = roomOf(b, l.X, l.Y, l.Z)
				if room then
					local neon = p.Material == Enum.Material.Neon
					table.insert(room.items, {
						part = p,
						light = d,
						pos = p.Position,
						look = neon,
						onColor = p.Color,
						onMaterial = p.Material,
						offColor = if p.Name == "Fixture" then OFF_FIXTURE else p.Color:Lerp(OFF_GLOW, 0.72),
					})
					room.lights += 1
				end
			end
		end
	end
	return boxes
end

-- Plates -----------------------------------------------------------------------------------------------

local SIDES = {
	{ axis = "z", edge = "z0", n = 1 }, -- the wall along X at the room's z0, the room on its +z side
	{ axis = "z", edge = "z1", n = -1 },
	{ axis = "x", edge = "x0", n = 1 },
	{ axis = "x", edge = "x1", n = -1 },
}

-- A box's span along a wall of `axis` and across it.
local function spans(bx: Box, axis: string): (number, number, number, number)
	if axis == "z" then
		return bx.x0, bx.x1, bx.z0, bx.z1
	end
	return bx.z0, bx.z1, bx.x0, bx.x1
end

local function canUse(player: Player, part: BasePart): boolean
	local s = survivors()
	return s ~= nil
		and s.isAlive(player)
		and not player:GetAttribute("Hidden")
		and Seated.canReach(player.Character, part)
end

local function use(pl: Plate, player: Player)
	if not pl.alive or pl.model.Parent == nil or not canUse(player, pl.back) then
		return
	end
	-- (From the room's side of its wall only.)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or (root.Position - pl.back.Position):Dot(pl.out) < 0 then
		return
	end
	local room: Room = pl.room
	setRoom(room, not room.on, "player")
	click(pl.back.Position)
end

-- The plate itself, at building-local (x, y, z) on a wall's face, `nx, nz` out of the wall.
local function buildPlate(
	b: Building,
	room: Room,
	x: number,
	y: number,
	z: number,
	nx: number,
	nz: number,
	wall: BasePart
)
	local frame = b.frame
	local pos = frame:PointToWorldSpace(Vector3.new(x, y, z))
	local out = frame:VectorToWorldSpace(Vector3.new(nx, 0, nz))
	-- (X along the wall, Y up, Z out of it.)
	local up = Vector3.new(0, 1, 0)
	local cf = CFrame.fromMatrix(pos, up:Cross(out), up, out)
	local m = Instance.new("Model")
	m.Name = "LightSwitch"
	m:SetAttribute("HouseId", b.id)
	m:SetAttribute("Room", room.index)
	CollectionService:AddTag(m, TAG)
	local parts: { BasePart } = {}
	local function piece(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Size = size
		p.CFrame = cf * at
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Parent = m
		table.insert(parts, p)
		return p
	end
	local ivory = Color3.fromRGB(232, 228, 216)
	local back = piece("Plate", Vector3.new(PLATE.w, PLATE.h, 0.05), CFrame.new(0, 0, 0.025), ivory)
	piece(
		"Bevel",
		Vector3.new(PLATE.w - 0.08, PLATE.h - 0.08, 0.03),
		CFrame.new(0, 0, 0.062),
		Color3.fromRGB(240, 237, 227)
	)
	piece("Well", Vector3.new(0.24, 0.48, 0.02), CFrame.new(0, 0.02, 0.082), Color3.fromRGB(196, 192, 181))
	local base = cf * CFrame.new(0, 0.02, 0.1)
	local rocker =
		piece("Rocker", Vector3.new(0.18, 0.4, 0.07), CFrame.new(0, 0.02, 0.1), Color3.fromRGB(246, 244, 236))
	for _, sy in { -1, 1 } do
		local screw = piece(
			"Screw",
			Vector3.new(0.02, 0.07, 0.07),
			CFrame.new(0, sy * 0.355, 0.078) * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(158, 160, 162),
			Enum.Material.Metal
		)
		screw.Shape = Enum.PartType.Cylinder
	end
	local led = piece("Led", Vector3.new(0.06, 0.035, 0.02), CFrame.new(0, -0.265, 0.082), Color3.fromRGB(255, 176, 72))
	m.PrimaryPart = back
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Light switch"
	prompt.ActionText = "Turn on"
	prompt.HoldDuration = 0
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = PLATE.reach
	prompt.RequiresLineOfSight = PLATE.sight
	prompt.Parent = back
	local pl: Plate = {
		model = m,
		back = back,
		rocker = rocker,
		led = led,
		base = base,
		prompt = prompt,
		parts = parts,
		wall = wall,
		wallPos = wall.Position,
		out = out,
		alive = true,
		room = room,
	}
	prompt.Triggered:Connect(function(player: Player)
		use(pl, player)
	end)
	table.insert(room.plates, pl)
	plateLook(pl)
	m.Parent = b.model
end

-- Finds a room's plate a place and builds it there: on a wall of the shell beside one of its
-- doorways (a door before an open arch), a hand's height up, with nothing on the wall there,
-- nothing standing in front of it, a floor to stand on and no door swinging across it; failing
-- that, the nearest such place along any of its walls. `boxes` is the building's (scan);
-- `spots` are where its big loot stands (world). True if it has one.
local function place(
	b: Building,
	room: Room,
	boxes: { Box },
	floorOpenings: { [any]: { any } }?,
	spots: { CFrame }?
): boolean
	local py = room.y0 + PLATE.height
	local hw, hh = PLATE.w / 2, PLATE.h / 2
	-- What's near enough to matter.
	local near: { Box } = {}
	for _, bx in boxes do
		if
			bx.x1 > room.x0 - FACE_OUT - 0.5
			and bx.x0 < room.x1 + FACE_OUT + 0.5
			and bx.z1 > room.z0 - FACE_OUT - 0.5
			and bx.z0 < room.z1 + FACE_OUT + 0.5
			and bx.y1 > room.y0 - 1
			and bx.y0 < room.y0 + 6
		then
			table.insert(near, bx)
		end
	end
	local taken: { Vector3 } = {}
	for _, cf in spots or {} do
		local l = b.frame:PointToObjectSpace(cf.Position)
		if math.abs(l.Y - py) < 4.5 then
			table.insert(taken, l)
		end
	end
	-- The face a plate at `s` along `side` would sit on, and its wall: nil if it can't go there.
	local function tryAt(side: any, s: number, relaxed: boolean): (number?, BasePart?)
		local axis, n = side.axis, side.n
		local c = (room :: any)[side.edge]
		local face: number? = nil
		local wall: BasePart? = nil
		for _, bx in near do
			if bx.wall and bx.y0 <= py - hh - 0.05 and bx.y1 >= py + hh + 0.05 then
				local a0, a1, n0, n1 = spans(bx, axis)
				if a0 <= s - hw - 0.05 and a1 >= s + hw + 0.05 and a1 - a0 >= 1.2 and n1 - n0 <= 3.2 then
					local f = if n > 0 then n1 else n0
					local inward = (f - c) * n
					if inward >= -FACE_OUT and inward <= FACE_IN and (face == nil or (f - face) * n > 0) then
						face, wall = f, bx.part
					end
				end
			end
		end
		if not face or not wall then
			return nil
		end
		local wide = if relaxed then 0.45 else 0.7
		local deep = if relaxed then 1.0 else 1.7
		local stand = face + n * 0.8
		local floor = false
		for _, bx in near do
			if bx.part == wall then
				continue
			end
			local a0, a1, n0, n1 = spans(bx, axis)
			-- (how far out of the face it starts and ends)
			local d0, d1 = (n0 - face) * n, (n1 - face) * n
			if d0 > d1 then
				d0, d1 = d1, d0
			end
			if d1 > 0.02 then
				-- On the wall where the plate would be (a casing, a picture, a shelf, a curtain).
				if
					d0 < 0.24
					and a1 > s - hw - 0.16
					and a0 < s + hw + 0.16
					and bx.y1 > py - hh - 0.18
					and bx.y0 < py + hh + 0.18
				then
					return nil
				end
				-- Standing in front of it.
				if
					d0 < deep
					and d1 > 0.24
					and a1 > s - wide
					and a0 < s + wide
					and bx.y1 > room.y0 + 0.45
					and bx.y0 < room.y0 + 5.2
				then
					return nil
				end
			end
			if
				not floor
				and bx.part.CanCollide
				and bx.y1 <= room.y0 + 0.4
				and bx.y1 >= room.y0 - 0.9
				and a0 <= s
				and a1 >= s
				and math.min(n0, n1) <= stand
				and math.max(n0, n1) >= stand
			then
				floor = true
			end
		end
		if not floor then
			return nil -- (a stairwell's hole)
		end
		local x, z = s, face
		if axis == "x" then
			x, z = face, s
		end
		if swept(b, x, z, room.y0, SWING) then
			return nil
		end
		for _, l in taken do
			local dx, dz = l.X - x, l.Z - z
			if dx * dx + dz * dz < 2.2 * 2.2 then
				return nil
			end
		end
		return face, wall
	end
	-- Its doorways, on its own walls.
	local entries: { { side: any, a0: number, a1: number, door: boolean } } = {}
	local openings = room.openings or (floorOpenings and floorOpenings[room.floor]) or {}
	for _, o in openings do
		if o.kind ~= "door" and o.kind ~= "arch" then
			continue
		end
		for _, side in SIDES do
			if o.axis == side.axis and math.abs(o.c - (room :: any)[side.edge]) < 1.0 then
				local lo = if side.axis == "z" then room.x0 else room.z0
				local hi = if side.axis == "z" then room.x1 else room.z1
				if o.a1 > lo + 0.3 and o.a0 < hi - 0.3 then
					table.insert(entries, { side = side, a0 = o.a0, a1 = o.a1, door = o.kind == "door" })
				end
			end
		end
	end
	-- Where to try, in order.
	local first: { { side: any, s: number, d: number } } = {}
	for _, wantDoor in { true, false } do
		for _, e in entries do
			if e.door == wantDoor then
				for _, off in OFFSETS do
					table.insert(first, { side = e.side, s = e.a1 + off, d = off })
					table.insert(first, { side = e.side, s = e.a0 - off, d = off })
				end
			end
		end
	end
	local rest: { { side: any, s: number, d: number } } = {}
	for _, side in SIDES do
		local lo = if side.axis == "z" then room.x0 else room.z0
		local hi = if side.axis == "z" then room.x1 else room.z1
		local c = (room :: any)[side.edge]
		local s = lo + 0.7
		while s <= hi - 0.7 do
			-- (how far from the nearest doorway; none: from the room's middle)
			local best = math.huge
			for _, e in entries do
				local es = math.clamp(s, e.a0, e.a1)
				local d
				if e.side == side then
					d = math.abs(s - es)
				elseif e.side.axis == side.axis then
					d = math.abs(s - es) + math.abs(c - (room :: any)[e.side.edge])
				else
					-- (round the corner: along this wall to that one's line, then along that one)
					local ec = (room :: any)[e.side.edge]
					local mid = (e.a0 + e.a1) / 2
					d = math.abs(s - ec) + math.abs(c - mid)
				end
				best = math.min(best, d)
			end
			if best == math.huge then
				best = math.abs(s - (lo + hi) / 2)
			end
			table.insert(rest, { side = side, s = s, d = best })
			s += STEP
		end
	end
	table.sort(rest, function(p, q)
		if p.d ~= q.d then
			return p.d < q.d
		elseif p.s ~= q.s then
			return p.s < q.s
		end
		return p.side.edge < q.side.edge
	end)
	for _, relaxed in { false, true } do
		for _, list in { first :: { any }, rest :: { any } } do
			for _, cand in list do
				local side = cand.side
				local lo = if side.axis == "z" then room.x0 else room.z0
				local hi = if side.axis == "z" then room.x1 else room.z1
				if cand.s < lo + 0.5 or cand.s > hi - 0.5 then
					continue
				end
				local face, wall = tryAt(side, cand.s, relaxed)
				if face and wall then
					if side.axis == "z" then
						buildPlate(b, room, cand.s, py, face, 0, side.n, wall)
					else
						buildPlate(b, room, face, py, cand.s, side.n, 0, wall)
					end
					room.fromDoor = if #entries > 0 then cand.d else nil
					return true
				end
			end
		end
	end
	return false
end

-- A building's end: its lamps are taken, its rooms set as its kind has them, its plates put up.
-- opts: { openings? ({ [floor] = { Furniture.Opening } }), windows? (its panes: the registry tints
-- them), spots? (where its big loot stands), boxes? (rooms for a building that declared none:
-- { name?, floor, x0, x1, y0, y1, z0, z1 }) }.
function RoomLights.finish(b: Building?, opts: { [string]: any }?)
	if not b or b.done then
		return
	end
	b.done = true
	local o = opts or {}
	if #b.rooms == 0 then
		for i, bx in o.boxes or {} do
			RoomLights.room(b, {
				name = bx.name or ("room " .. i),
				floor = bx.floor,
				x0 = bx.x0,
				x1 = bx.x1,
				z0 = bx.z0,
				z1 = bx.z1,
				y0 = bx.y0,
				y1 = bx.y1,
			})
		end
	end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, r in b.rooms do
		x0, x1 = math.min(x0, r.x0), math.max(x1, r.x1)
		z0, z1 = math.min(z0, r.z0), math.max(z1, r.z1)
	end
	if #b.rooms > 0 then
		b.center = b.frame:PointToWorldSpace(Vector3.new((x0 + x1) / 2, 0, (z0 + z1) / 2))
		b.reach = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) / 2 + NEAR_ROOM + 1
	end
	if not b.policy.adopt then
		return
	end
	local boxes = scan(b)
	local tints = b.tint
	if tints then
		for _, pane in o.windows or {} do
			local inward = pane:GetAttribute("Inward")
			if typeof(inward) == "Vector3" then
				local l = b.frame:PointToObjectSpace(pane.Position + inward * 1.5)
				local room = roomOf(b, l.X, l.Y, l.Z)
				if room then
					table.insert(room.panes, { pane = pane, on = tints.on, off = tints.off })
				end
			end
		end
	end
	for _, room in b.rooms do
		setRoom(room, room.default, nil)
	end
	if RoomLights.SWITCHES then
		for _, room in b.rooms do
			if room.wantPlate and room.lights > 0 and not place(b, room, boxes, o.openings, o.spots) then
				b.noSpot += 1
			end
		end
	end
end

-- Asking ------------------------------------------------------------------------------------------------

-- Is there light where `pos` is: true / false in a room of the registry, nil anywhere else
-- (outdoors, or with TRUE_LIT off: the caller's own rule then).
function RoomLights.litAt(pos: Vector3): boolean?
	if not (RoomLights.NIGHT_LIGHTS and RoomLights.TRUE_LIT) then
		return nil
	end
	local room = roomAt(pos)
	if not room then
		return nil
	end
	return isLit(room)
end

-- In a room whose light is off (DARK_ROOM_SIGHT's rule).
function RoomLights.dark(pos: Vector3): boolean
	return RoomLights.litAt(pos) == false
end

-- The same for a player at `pos`, kept a moment (everyone who looks asks, many times a second).
function RoomLights.darkFor(player: Player, pos: Vector3): boolean
	if not (RoomLights.NIGHT_LIGHTS and RoomLights.TRUE_LIT) then
		return false
	end
	local now = os.clock()
	local c = darkCache[player]
	if c and now - c.t < CACHE and (c.at - pos).Magnitude < 1.5 then
		return c.dark
	end
	local dark = RoomLights.dark(pos)
	darkCache[player] = { t = now, at = pos, dark = dark }
	return dark
end

-- People ------------------------------------------------------------------------------------------------

-- Someone up and about at `pos` wants light: the room they're in comes on a moment later, with
-- the click. `by`: "person" (a resident, a guard: it goes dark again PEOPLE_OFF_AFTER after the
-- last of them was up in it, in a building that's dark by default) or "officer" (it stays on).
-- Nothing where the room is lit, has no lamp, or had a plate and has lost it. True if it will.
function RoomLights.person(pos: Vector3, by: string?): boolean
	if not (RoomLights.NIGHT_LIGHTS and RoomLights.PEOPLE) then
		return false
	end
	local room = roomAt(pos)
	if not room or not room.b.policy.adopt then
		return false
	end
	local who = by or "person"
	local timed = who == "person" and not room.default and PEOPLE_OFF_AFTER > 0
	if room.on then
		if room.by == "person" then
			if timed then
				room.offAt = os.clock() + PEOPLE_OFF_AFTER
			elseif who == "officer" then
				room.by, room.offAt = "officer", nil -- (the police are in it now: it stays on)
			end
		end
		return false
	end
	if room.lights == 0 or room.pending then
		return false
	end
	if #room.plates > 0 then
		local any = false
		for _, pl in room.plates do
			any = any or pl.alive
		end
		if not any then
			return false
		end
	end
	room.pending = true
	local tk = token
	task.delay(REACT, function()
		room.pending = nil
		if tk ~= token or room.on or room.b.model.Parent == nil then
			return
		end
		setRoom(room, true, who)
		if timed then
			room.offAt = os.clock() + PEOPLE_OFF_AFTER
		end
		click(clickAt(room))
	end)
	return true
end

-- Officers on a call, and guards who've heard or seen something (on his round a guard leaves the
-- lights as they are: the house is asleep, the shop is closed): whoever of them is in a dark room.
local OFFICER_UP = { Walk = true, Look = true, Pursue = true, Hunt = true, Return = true, Post = true }
local GUARD_UP = { Investigate = true, Search = true, Watch = true, Fight = true }
local function watchFolder(name: string, attr: string, stateAttr: string, up: { [string]: boolean }, by: string)
	local f = workspace:FindFirstChild(name)
	if not f then
		return
	end
	for _, m in f:GetChildren() do
		if m:IsA("Model") and m:GetAttribute(attr) ~= nil and up[tostring(m:GetAttribute(stateAttr))] then
			local root = m:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				RoomLights.person(root.Position, by)
			end
		end
	end
end

-- Twice a second: a plate goes with its wall and comes back with it; a lamp that's off its
-- ceiling is dark and one that's back is as its room is; a room its people have left goes dark.
local acc = 0
-- (what a pass costs, for `lights state`: the last 20's mean and the worst since the town was built, ms)
local cost = { mean = 0, worst = 0 }
local function watch(dt: number)
	acc += dt
	if acc < TICK then
		return
	end
	acc = 0
	if #buildings == 0 then
		return
	end
	local now = os.clock()
	for _, b in buildings do
		if b.model.Parent == nil then
			continue
		end
		for _, room in b.rooms do
			if room.offAt and now >= room.offAt then
				if room.by == "person" and room.on then
					setRoom(room, false, nil)
					click(clickAt(room))
				else
					room.offAt = nil
				end
			end
			for _, it in room.items do
				applyItem(it, room.on)
			end
			if #room.panes > 0 then
				local glow = isLit(room)
				for _, w in room.panes do
					tint(w, glow)
				end
			end
			for _, pl in room.plates do
				local w = pl.wall
				local ok = w.Parent ~= nil
					and w.Anchored
					and w.CanCollide
					and w.Transparency < 0.9
					and (w.Position - pl.wallPos).Magnitude < 0.1
				if ok ~= pl.alive and pl.model.Parent then
					pl.alive = ok
					for _, p in pl.parts do
						p.Transparency = if ok then 0 else 1
					end
					pl.prompt.Enabled = ok
					if ok then
						plateLook(pl)
					end
				end
			end
		end
	end
	if RoomLights.PEOPLE then
		watchFolder("CareerPolice", "Officer", "CopState", OFFICER_UP, "officer")
		watchFolder("CareerResidents", "Guard", "GuardState", GUARD_UP, "person")
	end
	local ms = (os.clock() - now) * 1000
	cost.mean += (ms - cost.mean) / 20
	cost.worst = math.max(cost.worst, ms)
end

-- Every room as its building has it by default.
local function defaults()
	token += 1
	table.clear(darkCache)
	prune()
	for _, b in buildings do
		for _, room in b.rooms do
			room.pending = nil
			setRoom(room, room.default, nil)
		end
	end
end

-- Hooks -------------------------------------------------------------------------------------------------

function RoomLights.init(game_: any, _out: any?, _ctx: any?)
	Game = game_ or Game
	if inited then
		return
	end
	inited = true
	RunService.Heartbeat:Connect(watch)
end

-- A heist's start, its end, a session's end: the town's lights as they are by default. (After
-- Demolish in Career's PARTS: its pieces are back first.)
function RoomLights.start(_out: any?)
	defaults()
end

function RoomLights.clear()
	defaults()
end

function RoomLights.stop()
	defaults()
end

function RoomLights.rebuild(_out: any?)
	token += 1
	table.clear(darkCache)
	prune()
	cost.mean, cost.worst = 0, 0
end

-- Debug -------------------------------------------------------------------------------------------------

type Tally = {
	buildings: number,
	rooms: number,
	on: number,
	lampsOn: number,
	lampsOff: number,
	dead: number,
	plates: number,
	gone: number,
	none: number,
}

local function tally(): ({ [string]: Tally }, { string })
	local by: { [string]: Tally } = {}
	local order: { string } = {}
	for _, b in buildings do
		local k = kindOf(b)
		local t = by[k]
		if not t then
			t = {
				buildings = 0,
				rooms = 0,
				on = 0,
				lampsOn = 0,
				lampsOff = 0,
				dead = 0,
				plates = 0,
				gone = 0,
				none = 0,
			}
			by[k] = t
			table.insert(order, k)
		end
		t.buildings += 1
		for _, room in b.rooms do
			t.rooms += 1
			if room.on then
				t.on += 1
			end
			for _, it in room.items do
				local l = it.light
				if l then
					if not alive(it) then
						t.dead += 1
					elseif l.Enabled then
						t.lampsOn += 1
					else
						t.lampsOff += 1
					end
				end
			end
			for _, pl in room.plates do
				if pl.alive then
					t.plates += 1
				else
					t.gone += 1
				end
			end
			if room.wantPlate and room.lights > 0 and #room.plates == 0 then
				t.none += 1
			end
		end
	end
	table.sort(order)
	return by, order
end

local function describe(room: Room): string
	local lamps, up, glow = 0, 0, 0
	for _, it in room.items do
		if it.light then
			lamps += 1
			if alive(it) then
				up += 1
			end
		else
			glow += 1
		end
	end
	local plates = {}
	for _, pl in room.plates do
		local p = pl.back.Position
		table.insert(plates, string.format("%s(%.1f, %.1f, %.1f)", if pl.alive then "" else "GONE ", p.X, p.Y, p.Z))
	end
	return string.format(
		"%d %s [floor %s] %s%s · lamps %d (up %d), glow %d, panes %d · plate %s%s",
		room.index,
		room.name,
		tostring(room.floor),
		if room.on then "ON" else "off",
		if room.on and not isLit(room) then " (no light)" elseif room.by then " by " .. room.by else "",
		lamps,
		up,
		glow,
		#room.panes,
		if #plates > 0 then table.concat(plates, " ") elseif room.wantPlate then "NONE" else "-",
		if #plates > 0 and room.fromDoor then string.format(", %.1f from its doorway", room.fromDoor) else ""
	)
end

-- Do two boxes meet (each a CFrame and a size)? By their separating axes: exact for boxes however
-- they're turned.
local function boxesMeet(a: CFrame, as: Vector3, b: CFrame, bs: Vector3): boolean
	local t = b.Position - a.Position
	if t.Magnitude > (as.Magnitude + bs.Magnitude) / 2 then
		return false
	end
	local A = { a.XVector, a.YVector, a.ZVector }
	local B = { b.XVector, b.YVector, b.ZVector }
	local ea = { as.X / 2, as.Y / 2, as.Z / 2 }
	local eb = { bs.X / 2, bs.Y / 2, bs.Z / 2 }
	local function apart(axis: Vector3): boolean
		if axis.Magnitude < 1e-4 then
			return false
		end
		local ra, rb = 0, 0
		for i = 1, 3 do
			ra += ea[i] * math.abs(A[i]:Dot(axis))
			rb += eb[i] * math.abs(B[i]:Dot(axis))
		end
		return math.abs(t:Dot(axis)) > ra + rb
	end
	for i = 1, 3 do
		if apart(A[i]) or apart(B[i]) then
			return false
		end
	end
	for i = 1, 3 do
		for k = 1, 3 do
			if apart(A[i]:Cross(B[k])) then
				return false
			end
		end
	end
	return true
end

-- Every plate looked at again, as it stands now, against the building as it stands now (not the
-- boxes it was placed by): in a part, off its wall, in a door's swing, something in front of it,
-- no floor under whoever would use it, outside its room. And every room that should have one
-- and hasn't.
local function audit(only: string?): string
	local lines: { string } = {}
	local counts: { [string]: { [string]: number } } = {}
	local kinds: { string } = {}
	local shown = 0
	local furthest: { [string]: number } = {}
	local function note(b: Building, what: string, text: string)
		local k = kindOf(b)
		local c = counts[k]
		if not c then
			c = {}
			counts[k] = c
			table.insert(kinds, k)
		end
		c[what] = (c[what] or 0) + 1
		if text ~= "" and shown < 24 then
			shown += 1
			table.insert(lines, string.format("  %s %s: %s", b.id, what, text))
		end
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	for _, b in buildings do
		if (only and b.id ~= only) or b.model.Parent == nil then
			continue
		end
		local k = kindOf(b)
		if not counts[k] then
			counts[k] = {}
			table.insert(kinds, k)
		end
		local parts: { BasePart }? = nil
		ray.FilterDescendantsInstances = { b.model }
		for _, room in b.rooms do
			if room.wantPlate and room.lights > 0 and #room.plates == 0 then
				note(b, "noPlate", room.index .. " " .. room.name)
			end
			for _, pl in room.plates do
				note(b, "plates", "")
				if not pl.alive or pl.model.Parent == nil then
					note(b, "gone", room.index .. " " .. room.name)
					continue
				end
				if not parts then
					parts = {}
					local yard = b.model:FindFirstChild("Yard") or b.model:FindFirstChild("Grounds")
					for _, d in b.model:GetDescendants() do
						-- (Not the plates themselves, and nothing out in the yard: a tree's mesh has a
						-- box as wide as its crown, which reaches through the wall where the tree doesn't.)
						if
							d:IsA("BasePart")
							and d.Transparency < 0.98
							and not CollectionService:HasTag(d.Parent :: Instance, TAG)
							and not (yard and d:IsDescendantOf(yard))
						then
							table.insert(parts :: { BasePart }, d)
						end
					end
				end
				local bad = false
				local at = pl.back.Position
				local l = b.frame:PointToObjectSpace(at)
				-- (the plate's own box, and the space a hand comes through to it: true boxes, turned
				-- as the parts are)
				local function hits(zone: CFrame, size: Vector3): BasePart?
					for _, d in parts :: { BasePart } do
						if d ~= pl.wall and boxesMeet(zone, size, d.CFrame, d.Size) then
							return d
						end
					end
					return nil
				end
				local inPart = hits(pl.back.CFrame * CFrame.new(0, 0, 0.04), Vector3.new(PLATE.w, PLATE.h, 0.11))
				if inPart then
					bad = true
					note(b, "inPart", string.format("%d %s: %s", room.index, room.name, inPart:GetFullName():sub(-40)))
				end
				local front = hits(pl.back.CFrame * CFrame.new(0, -0.3, 0.7), Vector3.new(0.6, 1.8, 0.8))
				if front then
					bad = true
					note(b, "blocked", string.format("%d %s: %s", room.index, room.name, front:GetFullName():sub(-40)))
				end
				local hit = workspace:Raycast(at + pl.out * 0.5, -pl.out * 1.2, ray)
				if not hit or (hit.Position - at).Magnitude > 0.2 or not hit.Instance.Anchored then
					bad = true
					note(b, "offWall", string.format("%d %s", room.index, room.name))
				end
				local down = workspace:Raycast(at + pl.out * 0.9, Vector3.new(0, -8, 0), ray)
				local high = if down then at.Y - down.Position.Y else math.huge
				if high < 3.0 or high > 4.6 then
					bad = true
					note(b, "height", string.format("%d %s: %.1f over the floor", room.index, room.name, high))
				end
				if swept(b, l.X, l.Z, room.y0, 0.3) then
					bad = true
					note(b, "inSwing", string.format("%d %s", room.index, room.name))
				end
				local inFront = b.frame:PointToObjectSpace(at + pl.out * 0.9)
				if roomOf(b, inFront.X, inFront.Y, inFront.Z) ~= room then
					bad = true
					note(b, "outside", string.format("%d %s", room.index, room.name))
				end
				if not bad then
					note(b, "ok", "")
				end
				-- (how near its doorway it ended up: beside it, or along the wall where there was room)
				local far = room.fromDoor
				if far then
					note(b, if far <= BESIDE then "beside" else "further", "")
					furthest[k] = math.max(furthest[k] or 0, far)
				end
			end
		end
	end
	table.sort(kinds)
	local head: { string } = {}
	for _, k in kinds do
		local c = counts[k]
		local parts: { string } = {}
		for _, what in
			{
				"plates",
				"ok",
				"noPlate",
				"gone",
				"inPart",
				"blocked",
				"offWall",
				"height",
				"inSwing",
				"outside",
				"beside",
				"further",
			}
		do
			if c[what] or what == "plates" or what == "ok" then
				table.insert(parts, what .. " " .. (c[what] or 0))
			end
		end
		if furthest[k] then
			table.insert(parts, string.format("furthest from its doorway %.1f", furthest[k]))
		end
		table.insert(head, k .. ": " .. table.concat(parts, ", "))
	end
	return "audit\n" .. table.concat(head, "\n") .. (if #lines > 0 then "\n" .. table.concat(lines, "\n") else "")
end

function RoomLights.debug(d: { [string]: any })
	d.lights = function(player: Player, what: any): string
		local words: { string } = {}
		for w in string.gmatch(tostring(what or ""), "%S+") do
			table.insert(words, w)
		end
		local cmd = string.lower(words[1] or "state")
		-- (`near`, `sight` and `noise` ask the place itself, so they answer with the switch off too:
		-- that's how the before and after were measured.)
		if not RoomLights.NIGHT_LIGHTS and cmd ~= "near" and cmd ~= "sight" and cmd ~= "noise" then
			return "NIGHT_LIGHTS is off: every building is lit by its own dice, and there is no registry"
		end
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if cmd == "on" or cmd == "off" then
			local b = byId[words[2] or ""]
			if not b then
				return "no building " .. tostring(words[2])
			end
			for _, room in b.rooms do
				setRoom(room, cmd == "on", "player")
			end
			return string.format("%s (%s): %d rooms %s", b.id, kindOf(b), #b.rooms, cmd)
		elseif cmd == "all" then
			local on = string.lower(words[2] or "") == "on"
			local n = 0
			for _, b in buildings do
				if b.policy.adopt then
					for _, room in b.rooms do
						setRoom(room, on, "player")
						n += 1
					end
				end
			end
			return string.format("%d rooms %s", n, if on then "on" else "off")
		elseif cmd == "default" then
			defaults()
			return "every room as its building has it by default"
		elseif cmd == "room" then
			local b = byId[words[2] or ""]
			local room = b and b.rooms[tonumber(words[3]) or 0]
			if not b or not room then
				return "no such room"
			end
			local on = not room.on
			if words[4] then
				on = string.lower(words[4]) == "on"
			end
			setRoom(room, on, "player")
			click(clickAt(room))
			return b.id .. " " .. describe(room)
		elseif cmd == "list" then
			local b = byId[words[2] or ""]
			if not b then
				return "no building " .. tostring(words[2])
			end
			local lines = { string.format("%s (%s), %d hinges", b.id, kindOf(b), #b.hinges) }
			for _, room in b.rooms do
				table.insert(lines, describe(room))
			end
			return table.concat(lines, "\n")
		elseif cmd == "here" then
			if not root then
				return "no character"
			end
			local room = roomAt(root.Position)
			if not room then
				return "not in a room of the registry (lit: the old rule)"
			end
			return string.format(
				"%s (%s) %s · lit %s, dark for you %s",
				room.b.id,
				kindOf(room.b),
				describe(room),
				tostring(isLit(room)),
				tostring(RoomLights.dark(root.Position))
			)
		elseif cmd == "near" then
			if not root then
				return "no character"
			end
			local r = tonumber(words[2]) or 80
			local at = root.Position
			local on, shadows, all = 0, 0, 0
			for _, x in workspace:GetDescendants() do
				if x:IsA("Light") then
					local p = x.Parent
					if p and p:IsA("BasePart") and (p.Position - at).Magnitude <= r then
						all += 1
						if x.Enabled then
							on += 1
							if x.Shadows then
								shadows += 1
							end
						end
					end
				end
			end
			return string.format("within %d studs: %d lights, %d on, %d on and casting shadows", r, all, on, shadows)
		elseif cmd == "audit" then
			return audit(words[2])
		elseif cmd == "noise" then
			-- (A loud noise where you stand, on the bus everyone listens to: `noise [kind] [radius]`.)
			local noise = (Game and Game.Noise) or select(2, pcall(require, Server.Noise))
			if not root or type(noise) ~= "table" then
				return "no character, or no noise bus"
			end
			local kind = words[2] or "Crash"
			local radius = tonumber(words[3]) or 60
			noise.emit(root.Position, radius, kind, player)
			return string.format(
				"a %s heard %d studs off, at (%.0f, %.0f, %.0f)",
				kind,
				radius,
				root.Position.X,
				root.Position.Y,
				root.Position.Z
			)
		elseif cmd == "sight" then
			-- (How far you'd be seen where you stand and as you are, by the game's own rules: a
			-- resident's is Residents' kit.personSight, a guard's its kit.sightRange on his 24, an
			-- officer's Cops.sightRange.)
			if not root then
				return "no character"
			end
			local at = root.Position
			local room = roomAt(at)
			local function part(name: string): any
				local mod = script.Parent:FindFirstChild(name)
				local ok, m = pcall(require, mod)
				return if ok and type(m) == "table" then m else nil
			end
			local residents, cops = part("Residents"), part("Cops")
			local guard = residents and residents.kit and residents.kit.sightRange(player, at, 24)
			local person = residents
				and residents.kit
				and residents.kit.personSight
				and residents.kit.personSight(player, at)
			local officer = cops and cops.sightRange and cops.sightRange(player, at)
			return string.format(
				"%s · crouching %s, flashlight %s · a resident sees you at %s, a guard at %s, an officer at %s",
				if room
					then string.format("%s %s, lit %s", room.b.id, room.name, tostring(isLit(room)))
					else "in no room of the registry",
				tostring(player:GetAttribute("Crouching") == true),
				tostring(player:GetAttribute("FlashlightOn") == true),
				if person then string.format("%.1f", person) else "?",
				if guard then string.format("%.1f", guard) else "?",
				if officer then string.format("%.1f", officer) else "?"
			)
		end
		local by, order = tally()
		local lines = {
			string.format(
				"lights: %d buildings · switches %s, people %s, true lit %s, dark room sight %.2f · the pass every %.1f s takes %.2f ms (worst %.2f)",
				#buildings,
				tostring(RoomLights.SWITCHES),
				tostring(RoomLights.PEOPLE),
				tostring(RoomLights.TRUE_LIT),
				RoomLights.DARK_ROOM_SIGHT,
				TICK,
				cost.mean,
				cost.worst
			),
		}
		for _, k in order do
			local t = by[k]
			table.insert(
				lines,
				string.format(
					"%s ×%d: rooms %d (on %d) · lamps on %d, off %d, fallen %d · plates %d (gone %d), rooms with no plate %d",
					k,
					t.buildings,
					t.rooms,
					t.on,
					t.lampsOn,
					t.lampsOff,
					t.dead,
					t.plates,
					t.gone,
					t.none
				)
			)
		end
		return table.concat(lines, "\n")
	end
end

-- Everything the registry holds: each room's lamps (the Light, and the part it's on) and its
-- glowing parts. (Career/Brawl's day: every lamp in town that isn't one of these is put out, and
-- these are left to their rooms.) Empty with NIGHT_LIGHTS off.
function RoomLights.owned(): { [Instance]: boolean }
	local set: { [Instance]: boolean } = {}
	for _, b in buildings do
		for _, room in b.rooms do
			for _, it in room.items do
				set[it.part] = true
				if it.light then
					set[it.light] = true
				end
			end
		end
	end
	return set
end

-- (For a test: the room at a point, as `describe` has it.)
function RoomLights.describeAt(pos: Vector3): string?
	local room = roomAt(pos)
	return if room then room.b.id .. " " .. describe(room) else nil
end

return RoomLights
