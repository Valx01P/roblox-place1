-- ModuleScript → Server.Nights.Career.Packs
-- The flying packs (docs/CAREER.md; shared Nights/Career's PACKS and their switches): bought gear
-- like the scooter (a tool: bought once, saved, in the kit, the bring toggle, droppable), worn on
-- your back, never held. What each looks like is Career/PackLooks; the flight is your own client's
-- (client Career/Packs, on Career/Flight: the oxygen's flight with the pack's numbers).
--
-- Worn: in a Career session, the pack you bring is on your back (the model CareerPackWorn in your
-- character, built to your body and welded to your torso; with two brought, the one you last
-- switched on, else the better one). Left at base, dropped or lost: off your back.
--   On and off: its hotbar square (a switch: it never goes into your hands, so what you hold stays
-- there) or J / a pad's d-pad left, on your client, which asks here ("Drive" { career = "Pack",
-- act = "toggle", id? }). On: player attrs CareerPack = its gear id and CareerPackAt = the server
-- time; your client spins it up and flies you. On a job only (or a test: `career pack fly`).
--   Off at once whenever you can't be flying: into a seat (a car), hidden, grabbed, downed, cuffed,
-- in a cutscene, crawling, at the computer, held still, on 100% oxygen (its own flight), dead, a
-- new body, out of the heist (CareerPhase), the pack left, dropped or lost, gone. Off in the air,
-- you fall, and that fall counts (Career/Body). Shot, you fly on. Knocked limp (Ragdoll), it stays
-- on and has you again when you come round (as the oxygen does).
--   A scooter under you folds as it starts (Career/Scooter's own rule: Shared.packOn).
-- Noise (server Noise): the motor, kind "Scooter" (a motor's), its Noise studs every NOISE_EVERY
-- in the air, IDLE of that on your feet.
-- A switch that's refused says nothing on the screen: a dull click, the square blinks red (player
-- attr CareerPackDenied, a count), and `career pack info` has the reason.
--   Into things (shared Nights/Career's PACKS_RAM, 2026-12-14, the owner: "actually, make it so you
-- can bust thru buildings with the propeller backpack also LOL"). On a job, going your pack's Ram
-- studs/s or more, your client says what your body's about to meet ("Drive" { career = "Pack", act
-- = "ram", part, at, vel, normal }); its speed never counts past the best the server saw of you in
-- the last second (PackCrash.Slack), nor the place past PackCrash.Far of your body. By what it is:
--     a person (a resident, a guard, the police: Bystanders.bonk; a player: Items.ragdoll, only
--            with friendly fire on: server/Harm's NO_FRIENDLY_FIRE and RAMS_TOO) is
--            knocked flat and thrown on; a creature takes the scooter's blow and is floored
--            (Scooter.knockCreature: its rules, never the big one). You pay PackCrash.Person.
--     a pane breaks (Handling.breakWindow) and you're through it: PackCrash.Light.
--     a slab (a floor, a ceiling, a flat roof, a footing: flat and wide) is never asked about:
--            no bite takes one, and it stops you for nothing.
--     anything else is asked of Career/Ram as a car's body would ask it (Ram.knock: the same
--            answers; the body it's told of is yours alone, PackCrash.Body, not the blades). A
--            lamp, a mailbox, a sign, a bin, a barrel, a crate goes down and a fence, a hedge or
--            a little thing in a yard breaks: PackCrash.Light (a lamp post: the car's own share
--            of your speed). A building's wall, pitched roof or door breaks, Demolish's bite,
--            round your body: PackCrash.Wall, a thud, and it's heard (Noise "Crash"); a second
--            thing met inside Knock.Again of the first is the same hit, and free, as a car's is.
--            What Ram says is a wall still (a tree, a rock, a safe, steel) stops you as it always
--            did, for nothing.
--   What it costs is told to your client (Event "PackCrash", slow, stagger, who, through: client
-- Career/Packs takes that share off your speed and carries you on, wobbling); the hp is taken
-- here, never the last one. `who` and `through` are what a car would simply drive through and a
-- body on real physics would be stopped dead by: whoever you knocked, and the pieces of the
-- building still in your way for PackCrash.Ahead studs on (what the bite left standing, what it
-- threw loose). Your own client lets your body through them for a moment (PackCrash.Through);
-- nobody else's game is touched.
--   A town brawl's broom and carpet go into things by this same path (2026-12-17, shared
-- BrawlRides' RIDE_RAM, the owner: "they both should also break thru houses and whatever else
-- like the jetpack and rotor pack do"): Career/BrawlRides keeps its rider as a Flyer (below) and
-- hands the rider's client's word to Packs.crash with the ride's own Ram and top speed.
--
--   The rockets (a jetpack's: Shared's Boost, Fuel, Refill). Its wearer's client says when Sprint
-- is held in the air ("Drive" { career = "Pack", act = "boost", on }); lit, player attr
-- CareerPackBoost is true (everyone's client lights the flames by it) and the tank runs down here,
-- a second a second; dry, or let go, they're out, and RefillWait later it fills. CareerPackFuel is
-- the tank at each light and cut, for the wearer's bar. A switch off and on again fills nothing:
-- the tank's kept. The noise carries to BoostNoise; a crash's speed is taken up to Boost only
-- while they're lit.
--
-- Studio: `night career pack [rotor|jet]` (every pack, or that one, yours and brought) · `career
-- pack take` · `career pack on [rotor|jet]` / `off` (as the square does) · `career pack fly
-- [rotor|jet]` (on now, anywhere in a career session: a test) · `career pack fuel [seconds]` (the
-- tank of the jetpack that's on) · `career pack info` (the numbers, the rockets and the tank, and
-- the last things you flew into: what, how fast, what it cost). From tools/studio/dbg.py the words
-- after `pack` are one argument: `dbg.py night career pack "fuel 0"`, `... pack "fly jet"`.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local PackLooks = require(script.Parent.PackLooks)
local Harm = require(script.Parent.Parent.Parent.Harm) -- (who it knocks flat: friendly fire)

local Packs = {}

local WORN = "CareerPackWorn" -- (the model in your character: client Career/Packs finds it)
local ON = "CareerPack" -- player attr: the gear id of the pack that's on (Shared.packOn)
local AT = "CareerPackAt" -- ...and the server time it was switched on (Shared.packFlying)
local DENIED = "CareerPackDenied" -- ...and a count of the switches refused (the square's blink)
local BOOST = "CareerPackBoost" -- ...true while a jetpack's rockets are lit (everyone's flames: client Career/Packs)
local FUEL = "CareerPackFuel" -- ...and the seconds of burn in its tank, as of the last light or cut (the wearer's bar)
local PICK = "CareerPackPick" -- ...and the pack J switches on, while none's on your back to say it (WORN_ONLY_ON)
-- 2026-12-14, the owner: "for some reason, my character has the jetpack on by default even when
-- not actually equipped, but its on the avatar, weird". A pack is on your back only while it's
-- switched on: its square or J puts it there and starts it, and off takes it off again. (PICK
-- tells your client which pack J means while there's none on you to see.) false: the pack you
-- bring rides on your back the whole job, on or off, as it did.
local WORN_ONLY_ON = true
local TICK = 0.1
local DRESS_EVERY = 0.5 -- s between looks at what's on everyone's back
local TOGGLE_GAP = 0.3 -- s between one player's switches
local NOISE_EVERY = 0.5
local IDLE = 0.5 -- of a pack's Noise, on your feet with it running
local PEAK_FALL = 30 -- studs/s a second: how fast the best speed seen is forgotten
local BLOCKERS = { "Hidden", "CareerDowned", "CareerCuffing", "Grabbed", "Crawling", "InCutscene", "AtComputer" }
local C = Shared.PackCrash -- (into things: the header)
local CRASH_LOG = 6 -- of the things a player flew into, kept for `career pack info`

type Worn = { id: string, char: Model, torso: BasePart, size: Vector3, model: Model, weld: Weld }
-- What flies into things (the header's "Into things"): a pack's Flight below is one, and so is a
-- town brawl's rider on a broom or a carpet (Career/BrawlRides' own record: Packs.crash).
export type Flyer = {
	id: string, -- (a pack's gear id, or a ride's)
	char: Model,
	hum: Humanoid,
	root: BasePart,
	peak: number, -- studs/s: the best the server saw of the body in the last second
	ramAt: number, -- (when its client last said it flew into something)
	body: Model, -- (what Career/Ram takes for the car: Packs.bodyFor)
	crashes: number, -- things that gave to it
	let: number, -- ...and the standing pieces its client was told to let it through
}
type Flight = {
	id: string,
	char: Model,
	hum: Humanoid,
	root: BasePart,
	since: number,
	speed: number, -- studs/s, as the server sees the body go
	peak: number, -- the best of the last second
	best: number, -- ...and of this flight
	noiseAt: number,
	ramAt: number, -- (when the client last said it flew into something)
	body: Model, -- (what Career/Ram takes for the car: PackCrash.Body, put where you are at each crash)
	boost: boolean, -- a jetpack's rockets are lit
	fuel: number, -- seconds of burn in its tank (a pack with no Boost: 0)
	boostEnd: number, -- when they last went out
	burns: number, -- times they were lit, this flight
	crashes: number, -- things that gave to it, this flight
	let: number, -- ...and the standing pieces its client was told to let it through
}

local Game: any = nil
local ctx: any = nil
local inited = false
local worn: { [Player]: Worn } = {}
local on: { [Player]: Flight } = {}
local choice: { [Player]: string } = {} -- (the pack last switched on: the one worn when two are brought)
local pending: { [Player]: string } = {} -- (the pack being switched on this moment: WORN_ONLY_ON's dress)
local anywhere: { [Player]: boolean } = {} -- (`career pack fly`: a test flight out of a heist)
local lastAct: { [Player]: number } = {}
local lastWhat: { [Player]: string } = {}
local tank: { [Player]: { fuel: number, at: number } } = {} -- (a jetpack's fuel as it was switched off: no fill by the switch)
local crashLog: { [Player]: { string } } = {} -- (the last CRASH_LOG things each flew into: `career pack info`)
local denied: { [Player]: number } = {}
local siblings: { [string]: any } = {}

-- Helpers ------------------------------------------------------------------------------------------

local function phase(): string?
	if ctx and typeof(ctx.phase) == "function" then
		local ok, p = pcall(ctx.phase)
		return if ok then p else nil
	end
	return Net.gameState():GetAttribute("CareerPhase")
end

local function inCareer(): boolean
	return Net.gameState():GetAttribute("Mode") == "Career"
end

-- Switched on allowed here: a heist (or a test flight from `career pack fly`, anywhere in the session).
local function allowed(p: Player): boolean
	if not inCareer() then
		return false
	end
	local ph = phase()
	return ph == "Heist" or (anywhere[p] == true and ph ~= nil)
end

local function bodyOf(p: Player): (Model?, Humanoid?, BasePart?)
	local c = p.Character
	if not c then
		return nil, nil, nil
	end
	return c, c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Another of Career's parts (Ram, Scooter, Handling), asked for when it's first needed.
local function sibling(name: string): any
	local m = siblings[name]
	if m == nil then
		local mod = script.Parent:FindFirstChild(name)
		local ok, got = pcall(function()
			return if mod then require(mod) :: any else false
		end)
		m = if ok and typeof(got) == "table" then got else false
		siblings[name] = m
	end
	return m or nil
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.05 then f.Unit else nil
end

local function sfx(name: string, at: Vector3 | BasePart, props: { [string]: any })
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function noise(pos: Vector3, radius: number, kind: string, p: Player?)
	if Game and Game.Noise then
		Game.Noise.emit(pos, radius, kind, p)
	end
end

-- What Career/Ram is given in a car's place when `p` flies into something: a box the size of a
-- body (PackCrash.Body) by their name, in no world (it's only measured: GetBoundingBox, GetPivot).
local function bodyFor(p: Player): Model
	local m = Instance.new("Model")
	m.Name = p.Name
	local part = Instance.new("Part")
	part.Name = "Body"
	part.Size = C.Body
	part.Anchored = true
	part.Parent = m
	m.PrimaryPart = part
	return m
end

-- Why `p` can't be flying right now (nil: nothing stops it).
local function blocked(p: Player, h: Humanoid, root: BasePart): string?
	if p:GetAttribute("Status") ~= "Alive" then
		return "not alive in the round"
	elseif h.SeatPart or h.Sit or p:GetAttribute("FreeCarSeat") or p:GetAttribute("Riding") then
		return "seated"
	end
	for _, a in BLOCKERS do
		if p:GetAttribute(a) then
			return a
		end
	end
	if root.Anchored then
		return "held still"
	elseif Shared.oxygenActive(p) then
		return "on oxygen" -- (its own flight has you)
	end
	return nil
end

-- The pack on `p`'s back: of the ones they bring, the one they last switched on, else the last in
-- Shared.PackOrder (the better one).
local function wearing(p: Player): string?
	local pick: string? = nil
	for _, id in Shared.PackOrder do
		if Shared.brings(p, id) then
			if choice[p] == id then
				return id
			end
			pick = id
		end
	end
	return pick
end

-- On your back -------------------------------------------------------------------------------------

local function undress(p: Player)
	local w = worn[p]
	if not w then
		return
	end
	worn[p] = nil
	w.model:Destroy()
end

-- What's on `p`'s back made what it should be: the pack they bring (WORN_ONLY_ON: the one that's
-- on, or being switched on), built to the body they have.
local function dress(p: Player)
	local c, h = bodyOf(p)
	local want = if c and inCareer() then wearing(p) else nil
	if WORN_ONLY_ON then
		if p:GetAttribute(PICK) ~= want then
			p:SetAttribute(PICK, want)
		end
		local f = on[p]
		want = if not want then nil elseif f then f.id else pending[p]
	end
	local w = worn[p]
	if
		w
		and (
			w.id ~= want
			or w.char ~= c
			or w.model.Parent ~= c
			or w.torso.Parent ~= c
			or w.weld.Parent == nil
			or w.weld.Part0 ~= w.torso
			or (h ~= nil and h.Health > 0 and w.torso.Size ~= w.size) -- (the avatar's own scale, loaded late)
		)
	then
		undress(p)
		w = nil
	end
	if w or not want or not c or not h or h.Health <= 0 then
		return
	end
	local stale = c:FindFirstChild(WORN)
	if stale then
		stale:Destroy()
	end
	local fit, torso = PackLooks.fitOf(c)
	if not fit or not torso then
		return
	end
	local ok, model, mount = pcall(PackLooks.build, want, fit)
	if not ok or not model or not mount then
		warn("[Career/Packs] build failed:", model)
		return
	end
	local seat = PackLooks.seat(torso)
	model.Name = WORN
	model:SetAttribute("Pack", want)
	model:PivotTo(torso.CFrame * seat)
	local weld = Instance.new("Weld")
	weld.Name = "AccessoryWeld" -- (torn apart, it stays on the torso: Survivors.ripApart spares these)
	weld.Part0 = torso
	weld.Part1 = mount
	weld.C0 = seat
	weld.Parent = mount
	model:SetAttribute("Count", #model:GetDescendants()) -- (the client waits for all of it)
	model.Parent = c
	worn[p] = { id = want, char = c, torso = torso, size = torso.Size, model = model, weld = weld }
end

-- A still copy of every pack, for the pictures (the hotbar's square, the store, the inventory,
-- the bag: client UI/ItemView shows ReplicatedStorage.ItemModels.<id>, seen from its +X side) and
-- for one that's dropped (Career/Storage.gearModel): under its hotbar id and its gear id, turned
-- so the view's of its back and one side.
local function publish()
	local folder = ReplicatedStorage:FindFirstChild("ItemModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ItemModels"
		folder.Parent = ReplicatedStorage
	end
	for _, id in Shared.PackOrder do
		for _, name in { id, Shared.Packs[id].item } do
			if folder:FindFirstChild(name) then
				continue
			end
			local ok, model = pcall(PackLooks.build, id, nil)
			if not ok or not model then
				warn("[Career/Packs] no picture of", id, model)
				break
			end
			model.Name = name
			model:PivotTo(CFrame.Angles(0, math.rad(55), 0))
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			model.Parent = folder
		end
	end
end

-- On and off ---------------------------------------------------------------------------------------

local function switchOff(p: Player, why: string)
	local f = on[p]
	if not f then
		return
	end
	on[p] = nil
	anywhere[p] = nil
	lastWhat[p] = "off: " .. why
	if Shared.Packs[f.id].Boost then
		tank[p] = { fuel = f.fuel, at = os.clock() }
	end
	if p.Parent then
		p:SetAttribute(ON, nil)
		p:SetAttribute(AT, nil)
		p:SetAttribute(BOOST, nil)
		p:SetAttribute(FUEL, nil)
	end
	if f.root.Parent then
		sfx("CareerLever", f.root, { Volume = 0.28, PlaybackSpeed = 0.9, RollOffMaxDistance = 40 })
	end
	if WORN_ONLY_ON then
		undress(p) -- (off your back with the switch)
	end
end

local function switchOffAll(why: string)
	for p in table.clone(on) do
		switchOff(p, why)
	end
end

local function switchOn(p: Player, id: string): (boolean, string)
	local c, h, root = bodyOf(p)
	if not c or not h or not root or h.Health <= 0 then
		return false, "no body"
	elseif not Shared.Packs[id] then
		return false, "no such pack"
	elseif not Shared.brings(p, id) then
		return false, "not on you (left at base, dropped, or not yours)"
	elseif not allowed(p) then
		return false, "not on a heist (career phase Heist first, or `career pack fly`)"
	end
	local why = blocked(p, h, root)
	if why then
		return false, why
	end
	local was = on[p]
	if was and was.id == id then
		return true, "already on"
	elseif was then
		switchOff(p, "the other pack")
	end
	choice[p] = id
	pending[p] = id
	dress(p)
	pending[p] = nil
	local w = worn[p]
	if not w or w.id ~= id then
		return false, "no back to wear it on"
	end
	local P = Shared.Packs[id]
	local fuel = 0
	if P.Boost then
		local left = tank[p]
		fuel = P.Fuel
		if left then
			local filled = math.max(0, os.clock() - left.at - P.RefillWait) * P.Fuel / P.Refill
			fuel = math.min(P.Fuel, left.fuel + filled)
		end
	end
	on[p] = {
		id = id,
		char = c,
		hum = h,
		root = root,
		since = os.clock(),
		speed = 0,
		peak = 0,
		best = 0,
		noiseAt = 0,
		ramAt = 0,
		body = bodyFor(p),
		boost = false,
		fuel = fuel,
		boostEnd = -99,
		burns = 0,
		crashes = 0,
		let = 0,
	}
	lastWhat[p] = "on"
	p:SetAttribute(AT, workspace:GetServerTimeNow())
	p:SetAttribute(FUEL, if P.Boost then math.floor(fuel * 100 + 0.5) / 100 else nil)
	p:SetAttribute(ON, id)
	sfx("CareerLever", root, { Volume = 0.3, PlaybackSpeed = 1.2, RollOffMaxDistance = 40 })
	return true, "on"
end

-- A switch that didn't take: no words, a dull click and the square's blink (the client's).
local function deny(p: Player, why: string)
	lastWhat[p] = "refused: " .. why
	denied[p] = (denied[p] or 0) + 1
	p:SetAttribute(DENIED, denied[p])
	local _, _, root = bodyOf(p)
	if root then
		Net.Event:FireClient(p, "Sfx", "Click", root, { Volume = 0.4, PlaybackSpeed = 0.45 })
	end
end

-- The square (or the key) pressed. `id`: the square's pack; none: the one on your back.
local function toggle(p: Player, id: string?): (boolean, string)
	local f = on[p]
	if f and (id == nil or id == f.id) then
		switchOff(p, "off")
		return true, "off"
	end
	local want = id or wearing(p)
	if not want then
		return false, "no pack on you"
	end
	local ok, why = switchOn(p, want)
	if not ok then
		deny(p, why)
	end
	return ok, why
end

-- The rockets (a jetpack's: shared Nights/Career's Boost and Fuel) --------------------------------

-- Lit, or out. The tank's here (the keeper runs it down and fills it); the wearer's client keeps
-- its own count for the bar and is put right by FUEL at every light and cut.
local function setBoost(p: Player, f: Flight, lit: boolean)
	if f.boost == lit then
		return
	end
	f.boost = lit
	if lit then
		f.burns += 1
	else
		f.boostEnd = os.clock()
	end
	p:SetAttribute(FUEL, math.floor(f.fuel * 100 + 0.5) / 100)
	p:SetAttribute(BOOST, if lit then true else nil)
end

-- The wearer's client: Sprint held in the air (`lit`), or let go.
local function onBoost(p: Player, lit: boolean)
	local f = on[p]
	local P = f and Shared.Packs[f.id]
	if not f or not P or not P.Boost then
		return
	elseif not lit then
		setBoost(p, f, false)
	elseif Shared.packFlying(p) and f.fuel >= P.FuelMin * 0.8 then -- (a little give: its client's count runs a tick ahead)
		setBoost(p, f, true)
	end
end

-- Into things (the header) -------------------------------------------------------------------------

-- Who `part` is of: "person" (Bystanders'), "player" (another's body), "creature" (a Minion), and
-- the model. Nil: a thing.
local function whoOf(part: Instance, own: Model): (string?, Model?)
	local node: Instance? = part
	while node and node ~= workspace do
		if node:IsA("Model") then
			if node:GetAttribute("Bystander") ~= nil then
				return "person", node
			elseif Players:GetPlayerFromCharacter(node) then
				return if node ~= own then "player" else nil, node
			elseif node:GetAttribute("Minion") ~= nil then
				return "creature", node
			end
		end
		node = node.Parent
	end
	return nil, nil
end

-- One of the town's buildings' (Career/Ram's inBuilding: Neighborhood.Houses and Landmarks)?
local town: { houses: Instance?, marks: Instance? } = {}
local function inBuilding(part: Instance): boolean
	local houses, marks = town.houses, town.marks
	if not (houses and houses.Parent) or not (marks and marks.Parent) then
		local root = ctx and ctx.root
		local hood = root and root:FindFirstChild("Neighborhood")
		houses = hood and hood:FindFirstChild("Houses")
		marks = root and root:FindFirstChild("Landmarks")
		town.houses, town.marks = houses, marks
	end
	return (houses ~= nil and part:IsDescendantOf(houses)) or (marks ~= nil and part:IsDescendantOf(marks))
end

-- A floor, a ceiling, a flat roof, a footing: flat and wide (PackCrash.SlabThick tall at the most,
-- SlabWide across both ways at the least). No bite takes one, and no flyer's let through one.
local function slab(d: BasePart): boolean
	local s, cf = d.Size, d.CFrame
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	if math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z > C.SlabThick then
		return false
	end
	local x = math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z
	local z = math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
	return math.min(x, z) >= C.SlabWide
end

-- What Career/Ram lets a car through, a flyer's client is told to let its body through (a car's
-- is steered by code and simply ignores it; a body on real physics would be stopped dead by it).
-- `part`, if Ram's answer left it there, with the rest of the prop it's a piece of (a lamp, a
-- mailbox, a bin goes down as one welded piece: its box would stop you though its post gave);
-- and, of a building (`wall`), whatever else of the town's buildings is in the body's way for
-- PackCrash.Ahead studs on: the bite's leavings, a strip of the wall, the lining behind it,
-- what's in the room, standing or thrown loose (a wardrobe in the air is as good as a wall).
-- Never a slab, nor a pane (broken, or a wall).
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.MaxParts = 80
local function standing(f: Flyer, part: BasePart, at: Vector3, dir: Vector3, wall: boolean): { BasePart }
	local out: { BasePart } = {}
	local function take(d: Instance)
		if
			#out < C.ThroughMax
			and d:IsA("BasePart")
			and not d:IsA("Terrain")
			and d.Parent
			and d.CanCollide
			and not slab(d)
			and not CollectionService:HasTag(d, "CareerWindow")
			and not d:GetAttribute("CarSmash")
			and not table.find(out, d)
		then
			table.insert(out, d)
		end
	end
	take(part)
	local node = part.Parent
	while node and node ~= workspace do
		if node:IsA("Model") and CollectionService:HasTag(node, "CareerBreakProp") then
			for _, d in node:GetDescendants() do
				take(d)
			end
			break
		end
		node = node.Parent
	end
	if wall then
		local root = f.root.Position
		local from = root + dir * math.max((at - root):Dot(dir), 0)
		local up = if math.abs(dir.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
		local box = CFrame.lookAt(from, from + dir, up) * CFrame.new(0, 0, -(C.Ahead / 2 - 1))
		overlap.FilterDescendantsInstances = { f.char }
		local size = Vector3.new(C.Body.X + 1.6, C.Body.Y + 1, C.Ahead)
		for _, d in workspace:GetPartBoundsInBox(box, size, overlap) do
			if inBuilding(d) then
				take(d)
			end
		end
	end
	return out
end

-- What it cost `p` (`cost`: one of PackCrash's, `slow` of the speed): the hp here, the rest to
-- their client. `who`: the body knocked out of their way; `through`: what still stands in it
-- (theirs goes through both: PackCrash.Through).
local function pay(
	p: Player,
	f: Flyer,
	cost: any,
	slow: number,
	speed: number,
	what: string,
	who: Model?,
	through: { BasePart }?
)
	local hurt = math.floor(math.min(cost.hurt * speed / 100, f.hum.Health - 1))
	if hurt >= 1 then
		f.hum:TakeDamage(hurt)
	end
	f.crashes += 1
	local log = crashLog[p] or {}
	crashLog[p] = log
	table.insert(
		log,
		string.format(
			"%s at %.0f studs/s (%.0f mph): %d%% of the speed, %.2f s carried on, %d hp",
			what,
			speed,
			speed * Vehicles.SpeedScale,
			math.floor(slow * 100 + 0.5),
			cost.stagger,
			math.max(hurt, 0)
		)
	)
	while #log > CRASH_LOG do
		table.remove(log, 1)
	end
	Net.Event:FireClient(p, "PackCrash", slow, cost.stagger, who, through)
end

-- Somebody in the way: flat, and thrown on. True if they went down.
local function knockWho(p: Player, f: Flyer, kind: string, who: Model, part: BasePart, at: Vector3, v: Vector3): boolean
	local root = f.root
	local speed = v.Magnitude
	if kind == "creature" then
		local S = sibling("Scooter")
		if not S or typeof(S.knockCreature) ~= "function" or who:GetAttribute("MinionState") == "Dead" then
			return false
		end
		S.knockCreature(p, at, part, speed)
		return true
	end
	local way = flat(v) or flat(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	local reach = C.Far + speed * 0.25
	local throw = math.min(speed * C.Throw, C.ThrowMax)
	if kind == "person" then
		local B = Game.Bystanders
		local theirs = B and B.roots()[who]
		if not theirs or (theirs.Position - root.Position).Magnitude > reach then
			return false
		end
		local away = flat(theirs.Position - root.Position) or way
		local impulse = way * throw + away * 10 + Vector3.new(0, 18 + throw * 0.25, 0)
		if B.bonk(who, root.Position, p, impulse) ~= true then
			return false
		end
		noise(theirs.Position, 50, "Bonk", p)
		return true
	end
	local victim = Players:GetPlayerFromCharacter(who)
	local vr = who:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not victim or victim == p or not vr or (vr.Position - root.Position).Magnitude > reach or not Game.Items then
		return false
	end
	local away = flat(vr.Position - root.Position) or way
	local impulse = way * throw + away * 10 + Vector3.new(0, 18 + throw * 0.25, 0)
	if Game.Brawl and Game.Brawl.on() then
		return Game.Brawl.ram(p, victim, "Pack") -- (a town brawl: flown into, it's off their health)
	end
	if Harm.spares(p, victim, "ram") then
		return false -- (friendly fire off, server/Harm: a crew mate flown into stays on their feet)
	end
	local gear = Shared.GearById and Shared.GearById[f.id]
	local name = string.lower((gear and gear.name) or "pack")
	return Game.Items.ragdoll(victim, impulse, 1.4, p.DisplayName .. "'s " .. name, "Car") == true
end

-- `f` flew into what its client says (`value`: part, at, vel, normal), the header's "Into
-- things". `ram`: the studs/s it takes (nil: it breaks nothing); `top`: the fastest `f` flies
-- right now (a pack's Speed, or its Boost with the rockets lit; a ride's the same way).
local function crash(p: Player, f: Flyer, value: any, ram: number?, top: number)
	local t = os.clock()
	if t - f.ramAt < C.Gap * 0.5 then
		return
	end
	local part, at, vel, normal = value.part, value.at, value.vel, value.normal
	if
		not ram
		or typeof(part) ~= "Instance"
		or not part:IsA("BasePart")
		or not part:IsDescendantOf(workspace)
		or part:IsDescendantOf(f.char)
		or typeof(at) ~= "Vector3"
		or typeof(vel) ~= "Vector3"
		or at ~= at
		or vel ~= vel
		or vel.Magnitude < 1
	then
		return
	end
	f.ramAt = t
	-- (No faster than the server saw of you, about; no farther off than a body could have met.)
	local root = f.root
	local speed = math.min(vel.Magnitude, f.peak + C.Slack, top + C.Slack)
	if speed < ram or (at - root.Position).Magnitude > C.Far + speed * 0.25 then
		return
	end
	local v = vel.Unit * speed
	local into = speed
	if typeof(normal) == "Vector3" and normal.Magnitude > 0.5 and normal.Magnitude < 1.5 then
		into = math.clamp(-normal.Unit:Dot(v), 0, speed)
	end
	local kind, who = whoOf(part, f.char)
	if kind and who then
		if knockWho(p, f, kind, who, part :: BasePart, at, v) then
			local what = if kind == "creature" then "a creature" else "somebody"
			pay(p, f, C.Person, C.Person.slow, speed, what, who)
		end
		return
	end
	if CollectionService:HasTag(part, "CareerWindow") or CollectionService:HasTag(part, "CarSmash") then
		local H = sibling("Handling")
		if H and typeof(H.breakWindow) == "function" and typeof(H.isBroken) == "function" and not H.isBroken(part) then
			pcall(H.breakWindow, part, p, v * 0.6)
			pay(p, f, C.Light, C.Light.slow, speed, "a pane")
		end
		return
	end
	local Ram = sibling("Ram")
	if not Ram or typeof(Ram.knock) ~= "function" or slab(part) then
		return -- (a slab: no bite takes a floor, and it stops you for nothing)
	end
	local way = flat(v) or flat(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	f.body:PivotTo(CFrame.lookAt(root.Position, root.Position + way))
	local ok, slow, _, _, wall, light = pcall(Ram.knock, part, f.body, v, at, into, p)
	if not ok then
		warn("[Career/Packs] Ram.knock:", slow)
		return
	elseif typeof(slow) ~= "number" then
		return -- (nil: a wall as ever, and it stops you)
	end
	-- (A number: a car's through it, and whatever of it the bite left standing. So is a flyer.)
	local through = standing(f, part, at, v.Unit, wall == true)
	f.let += #through
	if slow <= 0 then
		-- (0: debris, something down already, the rest of a wall just paid for: through it for
		-- nothing.)
		if #through > 0 then
			Net.Event:FireClient(p, "PackCrash", 0, 0, nil, through)
		end
		return
	end
	if light or not wall then
		pay(p, f, C.Light, math.max(C.Light.slow, slow), speed, "something light (" .. part.Name .. ")", nil, through)
	else
		pay(p, f, C.Wall, C.Wall.slow, speed, "a building (" .. part.Name .. ")", nil, through)
		sfx("CareerThud", root.Position, { Volume = 0.6, RollOffMaxDistance = 70 })
		noise(root.Position, C.Noise, "Crash", p)
	end
end

-- A pack's wearer's client: it's about to meet something, going its pack's Ram or more.
local function onRam(p: Player, value: any)
	local f = on[p]
	if not f or phase() ~= "Heist" or not Shared.packFlying(p) then
		return
	end
	local P = Shared.Packs[f.id]
	local top = if P.Boost and (f.boost or os.clock() - f.boostEnd < 0.6) then P.Boost else P.Speed -- (rockets lit, or only just out)
	crash(p, f, value, P.Ram, top)
end

-- Something else of the game's that flies a body into things as a pack does (a town brawl's broom
-- or carpet: Career/BrawlRides, shared BrawlRides' RIDE_RAM): `f` is its own record of the flyer
-- (a Flyer: its `body` from Packs.bodyFor, its `peak` kept as a pack's is), `ram` and `top` its
-- own numbers. Judged, broken, paid for and logged exactly as a pack's is (`career pack info` and
-- Packs.crashes have what it met). On a job only, as a pack.
function Packs.crash(p: Player, f: Flyer, value: any, ram: number?, top: number)
	if typeof(value) ~= "table" or phase() ~= "Heist" then
		return
	end
	local ok, err = pcall(crash, p, f, value, ram, top)
	if not ok then
		warn("[Career/Packs] crash:", err)
	end
end
Packs.bodyFor = bodyFor

-- The last things `p` flew into, oldest first (a pack's or a ride's: `career pack info`'s lines).
function Packs.crashes(p: Player): { string }
	return crashLog[p] or {}
end

function Packs.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "Pack" then
		return nil
	end
	local t = os.clock()
	local act = value.act
	if act == "ram" then
		local ok, err = pcall(onRam, player, value)
		if not ok then
			warn("[Career/Packs] ram:", err)
		end
	elseif act == "boost" then
		onBoost(player, value.on == true)
	elseif act == "toggle" then
		if t - (lastAct[player] or -99) < TOGGLE_GAP then
			return true
		end
		lastAct[player] = t
		local id = value.id
		toggle(player, if typeof(id) == "string" and Shared.Packs[id] then id else nil)
	elseif act == "off" then
		switchOff(player, "off")
	end
	return true
end

-- The keeper ----------------------------------------------------------------------------------------

local function keep(f: Flight, p: Player, t: number, dt: number)
	local c, h, root = bodyOf(p)
	local why: string? = nil
	if not c or c ~= f.char or not h or h ~= f.hum or h.Health <= 0 or not root or root ~= f.root then
		why = "a new body"
	elseif not allowed(p) then
		why = "out of the heist"
	elseif not Shared.brings(p, f.id) then
		why = "not on you any more"
	else
		why = blocked(p, h, root)
	end
	if why then
		switchOff(p, why)
		return
	end
	local body = root :: BasePart
	local s = body.AssemblyLinearVelocity.Magnitude
	f.speed = s
	f.peak = math.max(s, f.peak - dt * PEAK_FALL)
	f.best = math.max(f.best, s)
	local P = Shared.Packs[f.id]
	if P.Boost then
		-- (The tank: down a second a second lit, and out when it's dry; up again RefillWait after.)
		if f.boost then
			f.fuel = math.max(0, f.fuel - dt)
			if f.fuel <= 0 or not Shared.packFlying(p) then
				setBoost(p, f, false)
			end
		elseif f.fuel < P.Fuel and os.clock() - f.boostEnd >= P.RefillWait then
			f.fuel = math.min(P.Fuel, f.fuel + dt * P.Fuel / P.Refill)
		end
	end
	if t >= f.noiseAt then
		f.noiseAt = t + NOISE_EVERY
		local up = Shared.packFlying(p) and (h :: Humanoid).FloorMaterial == Enum.Material.Air
		local far = if f.boost then P.BoostNoise else P.Noise * (if up then 1 else IDLE)
		noise(body.Position, far, "Scooter", p)
	end
end

-- Contract ------------------------------------------------------------------------------------------

function Packs.init(game_: any, _out: any?, context: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	ctx = context
	Players.PlayerRemoving:Connect(function(p)
		crashLog[p] = nil -- (a ride's crashes are logged here too, with every pack's switch off)
	end)
	if #Shared.PackOrder == 0 then
		return -- (every pack's switch is off: nothing to wear, nothing to keep)
	end
	publish()
	Net.gameState():GetAttributeChangedSignal("CareerPhase"):Connect(function()
		for p in table.clone(on) do
			if not allowed(p) then
				switchOff(p, "out of the heist")
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		switchOff(p, "gone")
		undress(p)
		choice[p], anywhere[p], lastAct[p], lastWhat[p], denied[p] = nil, nil, nil, nil, nil
		pending[p] = nil
		crashLog[p] = nil
		tank[p] = nil
	end)
	local acc, dressAt = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < TICK then
			return
		end
		local span = acc
		acc = 0
		local t = os.clock()
		for p, f in table.clone(on) do
			local ok, err = pcall(keep, f, p, t, span)
			if not ok then
				warn("[Career/Packs] keeper:", err)
				switchOff(p, "error")
			end
		end
		if t >= dressAt then
			dressAt = t + DRESS_EVERY
			for _, p in Players:GetPlayers() do
				local ok, err = pcall(dress, p)
				if not ok then
					warn("[Career/Packs] dress:", err)
				end
			end
		end
	end)
end

function Packs.start(_out: any?)
	switchOffAll("a new heist")
end

function Packs.clear()
	switchOffAll("7 AM")
end

function Packs.stop()
	switchOffAll("the session's over")
	table.clear(anywhere)
	for p in table.clone(worn) do
		undress(p)
	end
end

function Packs.rebuild(_out: any?)
	switchOffAll("a new town")
end

function Packs.onPlayerDied(player: Player, _pos: any?)
	switchOff(player, "died")
end

function Packs.onPlayerRespawned(player: Player)
	switchOff(player, "a new body")
	undress(player)
end

-- The pack `player` has switched on (its gear id), or nil. Other parts may ask.
function Packs.flying(player: Player): string?
	local f = on[player]
	return if f then f.id else nil
end

-- Studio -------------------------------------------------------------------------------------------

local function mph(studs: number): number
	return math.floor(studs * Vehicles.SpeedScale + 0.5)
end

local function info(p: Player): string
	local lines = {}
	for _, id in Shared.PackOrder do
		local P = Shared.Packs[id]
		table.insert(
			lines,
			string.format(
				"%s: owned %s · brought %s · %d studs/s (%d mph) flat out, %d up and down, %.2f s to speed, off the ground %.1f s after the switch, ceiling %d, noise %d, %s",
				id,
				tostring(Shared.owns(p, id)),
				tostring(Shared.brings(p, id)),
				P.Speed,
				mph(P.Speed),
				P.Rise,
				P.Ramp,
				P.SpinUp,
				P.Ceiling,
				P.Noise,
				if P.Ram
					then string.format("through things at %d studs/s (%d mph) or more", P.Ram, mph(P.Ram))
					else "breaks nothing"
			)
				.. (
					if P.Boost
						then string.format(
							" · rockets (Sprint held): %d studs/s (%d mph), %.2f s to get there, a tank of %.1f s, %.1f s to fill from dry (after %.1f s), %.1f s of it for a new burn, noise %d",
							P.Boost,
							mph(P.Boost),
							P.BoostRamp,
							P.Fuel,
							P.Refill,
							P.RefillWait,
							P.FuelMin,
							P.BoostNoise
						)
						else ""
				)
		)
	end
	local w = worn[p]
	table.insert(lines, "on your back: " .. (if w then w.id else "nothing"))
	local f = on[p]
	if f then
		table.insert(
			lines,
			string.format(
				"%s on for %.0fs%s: %.0f studs/s (%d mph), best of the last second %.0f, best this flight %.0f (%d mph) · counted as flying (no fall): %s",
				f.id,
				os.clock() - f.since,
				if anywhere[p] then " (a test, anywhere)" else "",
				f.speed,
				mph(f.speed),
				f.peak,
				f.best,
				mph(f.best),
				tostring(Shared.flying(p))
			)
				.. (
					if Shared.Packs[f.id].Boost
						then string.format(
							" · rockets %s, %.2f s of fuel, lit %d time%s this flight",
							if f.boost then "LIT" else "out",
							f.fuel,
							f.burns,
							if f.burns == 1 then "" else "s"
						)
						else ""
				)
		)
	else
		table.insert(lines, "off" .. (if allowed(p) then "" else " (not allowed here: a heist, or `career pack fly`)"))
	end
	table.insert(lines, "last: " .. (lastWhat[p] or "nothing yet"))
	table.insert(
		lines,
		string.format(
			"flew into (the last %d, oldest first): %s%s",
			CRASH_LOG,
			if crashLog[p] and #crashLog[p] > 0 then table.concat(crashLog[p], " | ") else "nothing yet",
			if f then string.format(" · %d this flight, %d standing pieces let through", f.crashes, f.let) else ""
		)
	)
	local rockets = false
	for _, id in Shared.PackOrder do
		rockets = rockets or Shared.Packs[id].Boost ~= nil
	end
	table.insert(
		lines,
		"keys: its hotbar square, or J (pad: d-pad left) on and off · W where you look · Space up · C down"
			.. (if rockets then " · a jetpack: Sprint held, the rockets" else "")
	)
	return table.concat(lines, "\n")
end

-- "rotor" → RotorPack: a pack's id from a word of it, any case. Nil: no such pack.
local function packNamed(word: string?): string?
	if not word or word == "" then
		return nil
	end
	for _, id in Shared.PackOrder do
		if string.find(string.lower(id), string.lower(word), 1, true) then
			return id
		end
	end
	return nil
end

function Packs.debug(d: { [string]: any })
	d.pack = function(player: Player, arg: any): string
		if #Shared.PackOrder == 0 then
			return "no packs in this build (their switches are off: shared Nights/Career)"
		end
		local what, rest = string.match(string.lower(tostring(arg or "")), "^(%a*)%s*(.-)%s*$")
		local named = packNamed(rest)
		if what == "info" then
			return info(player)
		elseif what == "take" then
			switchOff(player, "taken")
			for _, id in Shared.PackOrder do
				player:SetAttribute(Shared.toolAttr(id), nil)
				player:SetAttribute(Shared.kitAttr(id), nil)
			end
			return "packs taken"
		elseif what == "off" then
			if not on[player] then
				return "not on"
			end
			switchOff(player, "off")
			return "off"
		elseif what == "fuel" then
			-- (`career pack fuel [seconds]`: the tank of the jetpack that's on, full by default)
			local f = on[player]
			local P = f and Shared.Packs[f.id]
			if not f or not P or not P.Boost then
				return "no jetpack on"
			end
			f.fuel = math.clamp(tonumber(rest) or P.Fuel, 0, P.Fuel)
			player:SetAttribute(FUEL, f.fuel + 0.0001 * math.random(1, 9)) -- (always a change: its client takes it)
			return string.format("fuel %.2f s of %.1f", f.fuel, P.Fuel)
		elseif what == "on" or what == "fly" then
			local id = named or wearing(player) or Shared.PackOrder[#Shared.PackOrder]
			if what == "fly" then
				if not inCareer() or phase() == nil then
					return "not in a career session"
				end
				if not Shared.owns(player, id) and Game.CareerGear then
					Game.CareerGear.give(player, id)
				end
				player:SetAttribute(Shared.kitAttr(id), true)
				player:SetAttribute(Shared.outAttr(id), nil)
				anywhere[player] = true
			end
			local ok, why = switchOn(player, id)
			if not ok then
				anywhere[player] = nil
				return "can't: " .. why
			end
			return id .. " on" .. (if what == "fly" then " (anywhere this time, a test)" else "") .. ": " .. why
		end
		if not Game.CareerGear then
			return "no Game.CareerGear"
		end
		named = named or packNamed(what) -- (`career pack rotor`: that one alone)
		local given = {}
		for _, id in Shared.PackOrder do
			if named == nil or named == id then
				Game.CareerGear.give(player, id)
				player:SetAttribute(Shared.kitAttr(id), true)
				player:SetAttribute(Shared.outAttr(id), nil)
				table.insert(given, id)
			end
		end
		return table.concat(given, ", ")
			.. ": yours and brought. Its hotbar square or J switches it on, on a heist (or `career pack fly`)"
	end
end

return Packs
