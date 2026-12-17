-- ModuleScript → Server.Nights.Career.Handling
-- Picking things up, throwing them, and windows (docs/CAREER.md, part C).
--
--   • Anything tagged "CareerHoldable" (a Model or a BasePart: loot, rocks, a loose prop the map
--     tags) can be held: the client clicks it (client/Nights/Career/Carry → the "CareerCarry"
--     remote: "hold" / "drop" / "throw"). The server checks reach and sight, unanchors it, welds
--     it together if it isn't, turns its collisions off and gives it to the holder's physics with
--     an AlignPosition + AlignOrientation ("CareerHoldPos" / "CareerHoldRot" in its handle) that
--     the holder's client points in front of the camera. Attribute HeldBy = the holder's UserId.
--   • Let go, it falls (server physics again); thrown, it flies (rocks hardest, big loot barely).
--     A thrown thing that lands thuds (noise). Once still it's anchored where it lies (not on a car,
--     a body or anything loose: watched till it's off it). Dropped or thrown into the car's trunk
--     or the truck's back (on a heist), it's stowed (Storage.tryStore).
--     2026-12-16 (Shared.CareerCarry's SMOOTH, where the owner's words are): a throw is made on the
--     thrower's own machine, on the press, and flies there (it had the thing's physics already)
--     till it lies still; the server takes it back then and anchors it as ever. What the server
--     still does: refuses what it refused, checks the throw (canFly: the start near the thrower
--     and not inside anything, their own velocity one it saw them move at) and watches the flight
--     (flightOk: no further than that throw could carry it), breaks the panes in its way, makes
--     the thud and its noise when that machine says it struck ("struck", and once it's at rest
--     if it never said), and counts what lies in the truck. `career flown` tells the last throw.
--   • Windows: B tags the panes "CareerWindow". A rock or held / thrown thing going through one
--     fast enough breaks it: shards, a crash (noise for the monsters and the residents), jagged
--     slivers left in the frame, and an E "Climb through" prompt that lifts you to the other side
--     (not on the scooter). Handling.breakWindow(pane, by) for anything else that should (a gunshot...).
--   • Phase 2: every whole pane also has a "Cut the glass" prompt (hold E 2.5 s, tagged
--     "CareerToolPrompt", Tool "WindowCutter": client Carry shows it only to whoever brought the
--     cutter; Tools sets Handling.canCut). The pane comes out clean: no shards, no glass noise,
--     and "Climb through" works as for a broken one (Handling.cutWindow).
--   • The heist car drives through glass (FreeCar.onSmash: any CareerWindow or CarSmash part),
--     pushed along the car's way. Grenades find panes with Handling.panesNear and break panes in
--     their path with Handling.sweepPanes.
--   • Phase 2d: glass takes rounds (server Gun.glassHit → Handling.shootWindow). A pane has
--     health by what it is (2026-12-13: one or two rounds, no more): a house window or a display
--     case lid (attr Case) 1, a storefront or station pane (CarSmash, or 30 sq studs and up) 2
--     (attr GlassHealth overrides, never past GLASS_MAX). Each round that doesn't break it leaves
--     a hole on both faces with a tink and goes on through; at half health and below the pane
--     shows cracks on both faces and goes a touch whiter; at 0 it shatters as before.
--     A car at speed, a grenade's blast, a thrown thing and an axe still break it at once (the
--     axe takes two on a big pane: Handling.strikeWindow). Holes and cracks go with the pane
--     at a heist's start (resetWindows) and at a rebuild.
--   • Heavy (Size L loot): two hands. While you hold one, player attribute CarryingHeavy = true
--     (cleared by every way it leaves your hands: put down, thrown, stowed, too far, dead, a new
--     body, a window climbed, the phase changing, leaving). Meanwhile: no hotbar (server Items,
--     client Hotbar), the light off unless CareerHeadlamp, no E "Take" (Loot), no tool prompts
--     (Tools), no bag / trunk / truck prompts (Storage), no other grab (refused, not swapped).
--     Click throws it, R sets it down. On a job lifting one takes Shared.heavyLevel >= 1 (the
--     Heavy lifting upgrade's CareerHeavy, or the tonic); at base anyone lifts (Handling.canLift).
--     The walk (client Controls): level 1 slow and no running, level 2 full pace.
--   • The nitrogen (the hotbar's CareerNebulaTonic, Shared.Tonic): a click on a job takes a
--     breath: CareerTonicUntil = server time + Tonic.Time (another breath starts the time again). While
--     it's on: heavy level 2, faster running and very high jumps (client Controls), half the
--     rounds shrugged off (Wounds), the bat kills (server Items). A body flying into a whole pane
--     at Tonic.Smash breaks it and goes through: the client asks first ("smash", so the glass is
--     out of its way at once) and the server checks it; the server also sweeps each tonic body.
--     Then a short dive through the hole the way you were going ("dive": a body doesn't fit a
--     window's hole by itself mid-jump), so a first-floor window from the lawn is a way in.
--     It wears off back to normal (a heavy thing you can't lift without it drops).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Feel = require(ReplicatedStorage.Shared.CareerCarry) -- (2026-12-15: which button throws, and the lob)

local Handling = {}
-- (Tools: who can cut glass, i.e. brought the window cutter. Nil: nobody.)
Handling.canCut = nil :: ((Player) -> boolean)?

local HOLD_TAG = "CareerHoldable"
local TOOL_PROMPT_TAG = "CareerToolPrompt" -- (client Carry: shown only to whoever has the tool)
local CUT_TIME = 2.5
local HOLE_IMAGE = "rbxassetid://109253863923026" -- (the lead's: white on transparent)
local CRACK_IMAGE = "rbxassetid://131075339803570"
local HOLE_SIZE = 0.6
local GLASS_SEE = 0.22 -- (no pane clearer than this: you can see it's there, and whether it's gone; Glass at 0.38 still read as an empty frame at night)
local GLASS_SHEEN = 0.16
local GLASS_TINT = Color3.fromRGB(176, 198, 194)
local MAX_HOLES = 14
local ROCK_TAG = "CareerRock"
local WINDOW_TAG = "CareerWindow"
local REACH = 10 -- studs, head to the thing (the client asks from 9)
local KEEP = 18 -- a held thing further than this from your head is let go
local KEEP_UP = 40 -- studs/s over the holder's own speed a held thing may move (flying, falling)
local FALL_OUT = 60 -- studs under the ground it was over: fallen out of the world
local FALL_LOOK = 1500 -- studs down a ray looks for that ground
local UNBUMP_MAX = 6 -- seconds at most a thing let go inside you stays out of your way
local BREAK_THROWN = Feel.Air.Break -- studs/s: a thrown thing through a pane breaks it
local BREAK_HELD = 24 -- swung while held
local THROW = Feel.Flat.Speed -- (the throw as it was till 2026-12-15; the lob's are Feel.Lob's)
local SETTLE_STILL = 0.8 -- seconds under 0.7 studs/s: anchored where it lies
local SETTLE_MAX = 10
local CLIMB_TIME = 0.7
local DIVE_TIME = 0.32 -- (the tonic: through a pane you broke flying into it)
local TONIC = Shared.Tonic
local TONIC_ITEM = "CareerNebulaTonic"
local TONIC_GEAR = "NebulaTonic"
local PEAK_KEEP = 0.45 -- seconds a tonic body's fastest is remembered (the glass stops it first)
local SMASH_BOX = Vector3.new(3.6, 6, 3.6) -- around a tonic body's root: panes it's up against
local SMASH_REACH = 6.5 -- studs, root to the pane's nearest point (a client's "smash")
local TOO_HEAVY = "Too heavy to lift. Heavy lifting: an upgrade at the base computer."
local HANDS_FULL = "Your hands are full."

type Thing = {
	obj: Instance,
	handle: BasePart,
	parts: { BasePart },
	collide: { [BasePart]: boolean },
	mode: string, -- "held" | "flying" | "settle"
	holder: Player?,
	by: Player?,
	att: Attachment?,
	ap: AlignPosition?,
	ao: AlignOrientation?,
	lastPos: Vector3,
	lastVel: Vector3,
	speed: number,
	t0: number,
	still: number,
	hits: number,
	home: Vector3,
	floor: number, -- (the ground's height under it, as far as it's known: FALL_OUT under it is out)
	kind: string, -- "Rock" | "S" | "M" | "L" | "Prop"
	gone: RBXScriptConnection?,
	lob: boolean?, -- (Feel.LOB) thrown as a lob and not come down yet: the first thing it strikes stops it
	swept: number?, -- when it last went through a pane (its own slowing there is no strike)
	set: boolean?, -- (Feel.CLICK_DROPS) put down, not thrown: held to Feel.Set's pace till it lies still
	-- (Feel.SMOOTH) thrown from its thrower's own machine and flying there still:
	own: Player?, -- whose machine has its physics (nil: the server's, as ever)
	start: Vector3?, -- where that throw began
	launch: Vector3?, -- the velocity it began at
	reach: number?, -- how far along the ground that throw carries it, to the first thing sure to stop it
	top: number?, -- and how high over its start
	good: CFrame?, -- where it last was within what that throw allows (it's put back there otherwise)
	seen: { Vector3 }?, -- while held: its holder's velocity over the last Feel.Fly.Back frames
	seenI: number?,
	went: boolean?, -- the server has seen it on its way (it sees it late: at rest in its thrower's hands at first)
	thudT: number?,
	paced: number?, -- (the pace last noted in `career flown` as what it touched someone at)
	log: { string }?, -- (`career flown`)
}
type Pane = {
	pane: BasePart,
	broken: boolean,
	orig: { [string]: any },
	extras: { Instance },
	cut: ProximityPrompt?, -- "Cut the glass" (On while it's whole)
	boarded: boolean?, -- boards over it (Tools: the abandoned house): no cutting, climbing or breaking
	health: number?, -- (phase 2d) rounds it takes yet; nil while untouched
	base: { [string]: any }?, -- its look before it cracked (Transparency, Color)
	marks: { Instance }?, -- holes and cracks on it
}

local K: any = nil
local gs = Net.gameState()
local remote: RemoteEvent
local active: { [Instance]: Thing } = {}
local holding: { [Player]: Thing } = {}
local panes: { [BasePart]: Pane } = {}
local paneList: { BasePart } = {}
local paneParams = RaycastParams.new()
paneParams.FilterType = Enum.RaycastFilterType.Include
local paneOverlap = OverlapParams.new() -- (the same whole panes: a tonic body's sweep)
paneOverlap.FilterType = Enum.RaycastFilterType.Include
local brokenFns: { (BasePart, Player?) -> () } = {}
local climbing: { [Player]: boolean } = {}
local cutStart: { [Player]: number } = {}
local noted: { [Player]: { [string]: number } } = {}
local tonicTrack: { [Player]: { pos: Vector3, peak: Vector3, peakT: number } } = {}
local rng = Random.new()

local function here(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") ~= "Return"
end

local function notify(player: Player, text: string)
	Net.Event:FireClient(player, "Notify", text, Color3.fromRGB(220, 212, 196))
end

-- The same line at most once every `gap` seconds (a held click, a prompt mashed).
local function noteOnce(player: Player, key: string, text: string, gap: number?)
	local seen = noted[player]
	if not seen then
		seen = {}
		noted[player] = seen
	end
	local t = os.clock()
	if t - (seen[key] or -math.huge) < (gap or 3) then
		return
	end
	seen[key] = t
	notify(player, text)
end

local function sfx(name: string, at: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

-- The same to everyone but `but` (Feel.SMOOTH: a thrower's own machine has played it already).
local function sfxBut(but: Player?, name: string, at: Vector3, props: { [string]: any }?)
	if not but then
		sfx(name, at, props)
		return
	end
	for _, p in Players:GetPlayers() do
		if p ~= but then
			Net.Event:FireClient(p, "Sfx", name, at, props)
		end
	end
end

local function noise(at: Vector3, radius: number, kind: string, by: Player?)
	local game_ = K and K.Game
	if game_ and game_.Noise then
		game_.Noise.emit(at, radius, kind, by)
	end
end

local function headOf(player: Player): BasePart?
	local c = player.Character
	return c and (c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")) :: BasePart?
end

local function canAct(player: Player): boolean
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local s = player:GetAttribute("Status")
	return (s == "Alive" or s == "Lobby")
		and h ~= nil
		and h.Health > 0
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("Ragdoll")
		and Seated.vehicle(c) == nil
end

-- The holdable `inst` belongs to (itself or an ancestor tagged "CareerHoldable").
function Handling.holdableOf(inst: Instance?): Instance?
	local x = inst
	while x and x ~= workspace and x ~= game do
		if CollectionService:HasTag(x, HOLD_TAG) then
			return x
		end
		x = x.Parent
	end
	return nil
end

local function partsOf(obj: Instance): { BasePart }
	if obj:IsA("BasePart") then
		return { obj }
	end
	local list = {}
	for _, d in obj:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function handleOf(obj: Instance, parts: { BasePart }): BasePart?
	if obj:IsA("BasePart") then
		return obj
	end
	if obj:IsA("Model") and obj.PrimaryPart then
		return obj.PrimaryPart
	end
	local h = obj:FindFirstChild("Handle")
	if h and h:IsA("BasePart") then
		return h
	end
	local best: BasePart? = nil
	for _, p in parts do
		if not best or p.Size.Magnitude > best.Size.Magnitude then
			best = p
		end
	end
	return best
end

local function kindOf(obj: Instance): string
	if CollectionService:HasTag(obj, ROCK_TAG) then
		return "Rock"
	end
	local s = obj:GetAttribute("Size")
	return if s == "S" or s == "M" or s == "L" then s else "Prop"
end

-- Heavy things ------------------------------------------------------------------------------------

-- Can `player` lift something heavy (`obj`, if given: only a Size L one asks)? Anyone at base; on a
-- job, Shared.heavyLevel >= 1 (the Heavy lifting upgrade, or the tonic).
function Handling.canLift(player: Player, obj: Instance?): boolean
	if obj then
		local h = Handling.holdableOf(obj) or obj
		if kindOf(h) ~= "L" then
			return true
		end
	end
	if gs:GetAttribute("CareerPhase") ~= "Heist" then
		return true
	end
	return Shared.heavyLevel(player) >= 1
end

-- Both hands on something heavy (CarryingHeavy): nothing else for them.
function Handling.handsFull(player: Player): boolean
	return player:GetAttribute("CarryingHeavy") == true
end

function Handling.noteTooHeavy(player: Player)
	noteOnce(player, "heavy", TOO_HEAVY)
end

function Handling.noteHandsFull(player: Player)
	noteOnce(player, "full", HANDS_FULL, 2.5)
end

-- No hand free for the flashlight (the headlamp's on your head: that stays).
local function lightsOff(player: Player)
	if player:GetAttribute("FlashlightOn") and player:GetAttribute("CareerHeadlamp") ~= true then
		player:SetAttribute("FlashlightOn", false)
	end
end

-- The nitrogen: on now (Shared.tonicActive).
function Handling.tonicActive(player: Player): boolean
	return Shared.tonicActive(player)
end

local function pivotOf(obj: Instance): CFrame
	return if obj:IsA("Model") then obj:GetPivot() else (obj :: BasePart).CFrame
end

local function centerOf(obj: Instance): (Vector3, Vector3)
	if obj:IsA("Model") then
		local cf, size = obj:GetBoundingBox()
		return cf.Position, size
	end
	local p = obj :: BasePart
	return p.Position, p.Size
end

-- Everything welded to the handle (a map prop may be loose parts in a model).
local function weld(t: Thing)
	if t.obj:GetAttribute("CareerWelded") then
		return
	end
	local connected = {}
	for _, p in t.handle:GetConnectedParts(true) do
		connected[p] = true
	end
	for _, p in t.parts do
		if p ~= t.handle and not connected[p] then
			local w = Instance.new("WeldConstraint")
			w.Part0 = t.handle
			w.Part1 = p
			w.Parent = p
		end
		if p ~= t.handle then
			p.Massless = true
		end
	end
	t.obj:SetAttribute("CareerWelded", true)
end

local function thingOf(obj: Instance): Thing?
	local t = active[obj]
	if t then
		return t
	end
	local parts = partsOf(obj)
	local handle = handleOf(obj, parts)
	if not handle then
		return nil
	end
	local collide = {}
	for _, p in parts do
		collide[p] = p.CanCollide
	end
	local pos = handle.Position
	t = {
		obj = obj,
		handle = handle,
		parts = parts,
		collide = collide,
		mode = "settle",
		lastPos = pos,
		lastVel = Vector3.zero,
		speed = 0,
		t0 = os.clock(),
		still = 0,
		hits = 0,
		home = pos,
		floor = pos.Y,
		kind = kindOf(obj),
	}
	return t
end

-- How fast its hold moves it on its own (the holder's speed raises it: step).
local function holdPace(kind: string): number
	return if kind == "L" then 40 else 70
end

local function clearHold(t: Thing)
	for _, x in { t.ap, t.ao, t.att } do
		if x then
			x:Destroy()
		end
	end
	t.ap, t.ao, t.att = nil, nil, nil
	if t.holder then
		if holding[t.holder] == t then
			holding[t.holder] = nil
			if t.holder:GetAttribute("CarryingHeavy") ~= nil then
				t.holder:SetAttribute("CarryingHeavy", nil) -- (hands free again)
			end
		end
		t.holder = nil
	end
	if t.obj.Parent then
		t.obj:SetAttribute("HeldBy", nil)
		local take = t.handle:FindFirstChild("TakePrompt")
		if take and take:IsA("ProximityPrompt") then
			take.Enabled = true
		end
	end
end

local function forget(t: Thing)
	clearHold(t)
	if t.gone then
		t.gone:Disconnect()
		t.gone = nil
	end
	active[t.obj] = nil
end

-- Its box: the middle, and its half extents along the world's axes (nil: neither model nor part).
local function boxOf(obj: Instance): (Vector3?, Vector3?)
	local cf: CFrame, size: Vector3
	if obj:IsA("Model") then
		cf, size = obj:GetBoundingBox()
	elseif obj:IsA("BasePart") then
		cf, size = obj.CFrame, obj.Size
	else
		return nil, nil
	end
	local r, u, l, h = cf.RightVector, cf.UpVector, cf.LookVector, size / 2
	return cf.Position,
		Vector3.new(
			math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
			math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
			math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
		)
end

-- The thing and everyone's bodies: what a ray for its floor looks past.
local function skipFor(obj: Instance): { Instance }
	local skip: { Instance } = { obj }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(skip, pl.Character)
		end
	end
	return skip
end

-- (A thin thing thrown hard can come to rest part-way into a floor: its top under the surface, the
-- aim ray finds the floor first and it's never picked up again. Lift it back onto what it's in.)
local unsinkParams = RaycastParams.new()
unsinkParams.FilterType = Enum.RaycastFilterType.Exclude
unsinkParams.RespectCanCollide = true
local function unsink(t: Thing)
	local obj = t.obj
	local c, h = boxOf(obj)
	if not c or not h then
		return
	end
	local bottom, top = c.Y - h.Y, c.Y + h.Y
	unsinkParams.FilterDescendantsInstances = skipFor(obj)
	local from = Vector3.new(c.X, top + 0.6, c.Z)
	local r = workspace:Raycast(from, Vector3.new(0, -(top - bottom + 1.2), 0), unsinkParams)
	if r and r.Normal.Y > 0.7 and r.Position.Y > bottom + 0.02 and r.Position.Y - bottom < 1 then
		local lift = r.Position.Y - bottom + 0.03
		if obj:IsA("Model") then
			obj:PivotTo(obj:GetPivot() + Vector3.new(0, lift, 0))
		else
			(obj :: BasePart).CFrame += Vector3.new(0, lift, 0)
		end
	end
end

-- The ground's height straight under `at` (no water), or nil: nothing down there at all.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = true
local function groundUnder(obj: Instance, at: Vector3): number?
	groundParams.FilterDescendantsInstances = skipFor(obj)
	local r = workspace:Raycast(at, Vector3.new(0, -FALL_LOOK, 0), groundParams)
	return if r then r.Position.Y else nil
end

-- Is it lying on something that can go from under it: a car (parked, it's anchored too), a body,
-- anything not fixed in place (loose debris, another thing still settling)? Not anchored there.
local moverOverlap = OverlapParams.new()
moverOverlap.FilterType = Enum.RaycastFilterType.Exclude
moverOverlap.RespectCanCollide = true
local function onMover(t: Thing): boolean
	local c, h = boxOf(t.obj)
	if not c or not h then
		return false
	end
	moverOverlap.FilterDescendantsInstances = { t.obj }
	local under = CFrame.new(c.X, c.Y - h.Y, c.Z)
	for _, p in workspace:GetPartBoundsInBox(under, Vector3.new(h.X * 1.8, 0.5, h.Z * 1.8), moverOverlap) do
		if p ~= workspace.Terrain and not p:IsGrounded() then
			return true
		end
		local m = p:FindFirstAncestorWhichIsA("Model")
		while m and m ~= workspace do
			if
				m:GetAttribute("Vehicle") == true
				or CollectionService:HasTag(m, "FreeCar")
				or m:FindFirstChildOfClass("Humanoid")
			then
				return true
			end
			m = m:FindFirstAncestorWhichIsA("Model")
		end
	end
	return false
end

local function anchor(t: Thing)
	if t.mode ~= "held" then
		pcall(unsink, t)
	end
	for _, p in t.parts do
		if p.Parent then
			p.AssemblyLinearVelocity = Vector3.zero
			p.Anchored = true
		end
	end
	forget(t)
end

local function restoreCollide(t: Thing)
	for p, c in t.collide do
		if p.Parent then
			p.CanCollide = c
		end
	end
end

-- Is one of the town's buildings between `player`'s head and `obj` (Shared.walled: a wall, a floor,
-- a shut door, a whole pane)? The loot's "Take" asks (Career/Loot); the grab below does its own.
function Handling.walled(player: Player, obj: Instance): boolean
	local head = headOf(player)
	if not head then
		return false
	end
	local center = centerOf(obj)
	return Shared.walled(head.Position, center, { player.Character :: Instance, obj })
end

-- Grab ---------------------------------------------------------------------------------------------

-- `player` takes hold of `obj` (a holdable). `force`: skip the reach / sight checks (Storage's
-- "Take out" puts a big thing straight into your hands). True if they're holding it now.
function Handling.grab(player: Player, obj: Instance, force: boolean?): boolean
	if not here() or not canAct(player) or climbing[player] then
		return false
	end
	obj = Handling.holdableOf(obj) or obj
	if not CollectionService:HasTag(obj, HOLD_TAG) or not obj:IsDescendantOf(workspace) then
		return false
	end
	local held = obj:GetAttribute("HeldBy")
	if held and held ~= player.UserId then
		return false
	end
	local mine = holding[player]
	if mine and mine.obj == obj then
		return true
	end
	-- (both hands on a heavy thing: no swapping it for another; and a heavy one you can't lift
	-- doesn't cost you what you hold)
	if mine and mine.kind == "L" then
		Handling.noteHandsFull(player)
		return false
	end
	if kindOf(obj) == "L" and not Handling.canLift(player) then
		Handling.noteTooHeavy(player)
		return false
	end
	if mine then
		Handling.release(player)
	end
	local head = headOf(player)
	if not head then
		return false
	end
	local center, size = centerOf(obj)
	if not force then
		if (center - head.Position).Magnitude > REACH + size.Magnitude / 2 then
			return false
		end
		if Shared.WallsStopHands then
			-- (not through a building: the loot's "E" rule, Shared.walled. Furniture in the way
			-- doesn't stop a hand: a click takes whatever the "E" is on, client Career/Carry.)
			if Shared.walled(head.Position, center, { player.Character :: Instance, obj }) then
				return false
			end
		else
			-- (not through a wall: the first thing on the line, till 2026-12-14)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { player.Character :: Instance, obj }
			params.RespectCanCollide = true
			local hit = workspace:Raycast(head.Position, center - head.Position, params)
			if
				hit
				and hit.Instance.Transparency < 0.5
				and (hit.Position - center).Magnitude > size.Magnitude / 2 + 0.5
			then
				return false
			end
		end
	end
	local t = thingOf(obj)
	if not t then
		return false
	end
	weld(t)
	for _, p in t.parts do
		-- (Feel.SMOOTH: which of its parts collide, for the holder's machine: it turns them on
		-- again itself the moment it throws the thing, client Career/Carry)
		if Feel.SMOOTH and t.collide[p] and p:GetAttribute("CareerSolid") ~= true then
			p:SetAttribute("CareerSolid", true)
		end
		p.Anchored = false
		p.CanCollide = false
	end
	t.own, t.seen, t.seenI = nil, nil, nil -- (caught in the air: whoever threw it has no more say)
	-- What the holder's client steers: the thing's middle, kept upright (its pivot's frame).
	local pivot = pivotOf(obj)
	local att = Instance.new("Attachment")
	att.Name = "CareerHoldAtt"
	att.CFrame = t.handle.CFrame:ToObjectSpace(CFrame.new(center) * pivot.Rotation)
	att.Parent = t.handle
	local ap = Instance.new("AlignPosition")
	ap.Name = "CareerHoldPos"
	ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = att
	ap.ApplyAtCenterOfMass = true
	ap.MaxForce = math.huge
	ap.MaxVelocity = holdPace(t.kind)
	ap.Responsiveness = if t.kind == "L" then 22 else 40
	ap.Position = center
	ap.Parent = t.handle
	local ao = Instance.new("AlignOrientation")
	ao.Name = "CareerHoldRot"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.MaxTorque = math.huge
	ao.MaxAngularVelocity = 25
	ao.Responsiveness = if t.kind == "L" then 18 else 30
	ao.CFrame = pivot.Rotation
	ao.Parent = t.handle
	t.att, t.ap, t.ao = att, ap, ao
	t.mode = "held"
	t.holder = player
	t.by = player
	t.lastPos = t.handle.Position
	t.lastVel = Vector3.zero
	active[obj] = t
	holding[player] = t
	if not t.gone then
		t.gone = obj.AncestryChanged:Connect(function()
			if not obj:IsDescendantOf(workspace) then
				forget(t)
			end
		end)
	end
	pcall(function()
		t.handle:SetNetworkOwner(player)
	end)
	obj:SetAttribute("HeldBy", player.UserId)
	if t.kind == "L" then
		player:SetAttribute("CarryingHeavy", true) -- (both hands: clearHold takes it off)
		lightsOff(player)
	end
	local take = t.handle:FindFirstChild("TakePrompt")
	if take and take:IsA("ProximityPrompt") then
		take.Enabled = false -- (it's in your hands: a click throws it, R sets it down)
	end
	sfx(if t.kind == "Rock" then "CareerRockDrop" else "CareerGrab", center, {
		Volume = 0.35,
		PlaybackSpeed = rng:NextNumber(0.9, 1.1),
	})
	return true
end

-- Somewhere it isn't inside anything solid, on the line back toward `from` (the holder's head).
local function unstick(t: Thing, from: Vector3)
	local _, size = centerOf(t.obj)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { t.obj }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	for _ = 1, 4 do
		local cf = t.handle.CFrame
		if #workspace:GetPartBoundsInBox(cf, size * 0.8, params) == 0 then
			return
		end
		local toward = from - cf.Position
		if toward.Magnitude < 0.5 then
			return
		end
		t.handle.CFrame = cf + toward.Unit * math.min(1, toward.Magnitude)
	end
end

-- Let go inside your own body (a heavy one held low, looking down; pulled back off a wall toward
-- your head), its collisions back on would shove you or fling it: it and you don't collide till
-- it's clear of you (UNBUMP_MAX at most).
local bodyOverlap = OverlapParams.new()
bodyOverlap.FilterType = Enum.RaycastFilterType.Include
local function unbump(t: Thing, player: Player)
	local char = player.Character
	local obj = t.obj
	if not char then
		return
	end
	local function inside(): boolean
		local cf: CFrame, size: Vector3
		if obj:IsA("Model") then
			cf, size = obj:GetBoundingBox()
		elseif obj:IsA("BasePart") then
			cf, size = obj.CFrame, obj.Size
		else
			return false
		end
		bodyOverlap.FilterDescendantsInstances = { char }
		return #workspace:GetPartBoundsInBox(cf, size + Vector3.new(0.4, 0.4, 0.4), bodyOverlap) > 0
	end
	if not inside() then
		return
	end
	local made: { Instance } = {}
	for p, c in t.collide do
		if c and p.Parent then
			for _, b in char:GetChildren() do
				if b:IsA("BasePart") then
					local nc = Instance.new("NoCollisionConstraint")
					nc.Name = "CareerUnbump"
					nc.Part0 = p
					nc.Part1 = b
					nc.Parent = p
					table.insert(made, nc)
				end
			end
		end
	end
	if #made == 0 then
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		repeat
			task.wait(0.1)
		until not obj.Parent or not char.Parent or os.clock() - t0 > UNBUMP_MAX or not inside()
		for _, nc in made do
			nc:Destroy()
		end
	end)
end

-- A throw from the thrower's own machine (Feel.SMOOTH) -------------------------------------------

local lastFlight: { [Player]: { string } } = {} -- (`career flown`: what became of each one's last throw)

local function note(t: Thing, text: string)
	local log = t.log
	if log and #log < 24 then
		table.insert(log, string.format("%.2f s: %s", os.clock() - t.t0, text))
	end
end

-- Is its box at `cf` in something solid (what unstick moves it out of)?
local function stuck(t: Thing, cf: CFrame): boolean
	local _, size = centerOf(t.obj)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skipFor(t.obj)
	params.RespectCanCollide = true
	return #workspace:GetPartBoundsInBox(cf, size * 0.8, params) > 0
end

-- What a thrown thing isn't sure to be stopped by (Feel.path, for how far the server lets a throw
-- flown on its thrower's own machine carry): a whole pane it's fast enough to break, and anything
-- loose or alive, which may not be in its way on that machine's screen, or gives way.
local function passes(part: BasePart, speed: number): number?
	local st = panes[part]
	if st then
		return if not st.broken and not st.boarded and speed >= BREAK_THROWN then Feel.Air.Through else nil
	end
	return if part.Anchored then nil else 1
end

-- Is `pos` somewhere a throw from `start` at velocity `v` couldn't have carried the thing, `age`
-- seconds on? Along the way it was thrown: no further than it has had the time to go (and
-- Fly.Lead more: its thrower's machine is ahead of what the server sees), nor than `reach`, where
-- that throw first strikes something sure to stop it, and Fly.Past on (it tumbles on, back or
-- aside); and no higher than `top`, the highest that throw goes. How far off, said; nil: it's
-- within that.
local function offPath(start: Vector3, v: Vector3, reach: number, top: number, pos: Vector3, age: number): string?
	local F = Feel.Fly
	local past = F.Room + F.Past * (if Feel.LOB then 1 else F.PastFlat)
	local d = pos - start
	local flat = Vector3.new(d.X, 0, d.Z)
	local way = Vector3.new(v.X, 0, v.Z)
	local dir = if way.Magnitude > 1e-3 then way.Unit else Vector3.zero
	local along = flat:Dot(dir)
	local aside = (flat - dir * along).Magnitude
	local far = math.min(way.Magnitude * (age + F.Lead) + F.Room, reach + past)
	if along > far or along < -past or aside > past or d.Y > top + F.Room then
		return string.format(
			"%.1f studs along (%.1f allowed), %.1f aside (%.1f) and %.1f up (%.1f)",
			along,
			far,
			aside,
			past,
			d.Y,
			top + F.Room
		)
	end
	return nil
end

-- Could `player` have been moving at `own` (their velocity on their own screen at the press)?
-- The server sees them a moment late, so `own` needn't be a velocity it has seen: along the
-- ground it's one near one of those (`t.seen`, and now), or no faster than anyone runs; up and
-- down it's no more than a jump of theirs over the highest of those, nor a short fall under the
-- lowest. So a cheat's `own` gives a throw nothing a run-up or a jump at the press wouldn't.
-- nil: yes. Else what's wrong with it.
local function ownOff(t: Thing, player: Player, own: Vector3, root: BasePart?): string?
	local F = Feel.Fly
	local seen = table.clone(t.seen or {})
	if root then
		table.insert(seen, root.AssemblyLinearVelocity)
	end
	local flat = Vector3.new(own.X, 0, own.Z)
	local near = flat.Magnitude <= F.OwnRun
	local low, high = 0, 0
	for _, v in seen do
		near = near or (Vector3.new(v.X, 0, v.Z) - flat).Magnitude <= F.OwnSlack
		low, high = math.min(low, v.Y), math.max(high, v.Y)
	end
	if not near then
		return string.format("%.0f studs/s along the ground, never seen near that", flat.Magnitude)
	end
	-- (their jump: client Controls' numbers; the nitrogen's and the spring heels' are the server's own)
	local jump = math.max(F.Jump, tonumber(player:GetAttribute("CareerJumpHeight")) or 0)
	if Shared.tonicActive(player) then
		jump = math.max(jump, Shared.Tonic.Jump)
	end
	local up = math.sqrt(2 * workspace.Gravity * jump)
	if own.Y > high + F.OwnSlack + up or own.Y < low - F.OwnSlack - F.OwnFall then
		return string.format("%.0f studs/s up, seen from %.0f to %.0f", own.Y, low, high)
	end
	return nil
end

-- May `player`'s own machine fly the thing it has just thrown from `at` along `throw`, itself
-- moving at `own`? Only from where the server would have thrown it from as well: a start near
-- the thrower (the same reach a throw's start always had), near where the server has the thing,
-- and not inside anything (the server moves such a start out: unstick); and only at a velocity
-- the server would have given it: its own numbers (Feel.velocity) with an `own` they could have
-- had (ownOff). False, and why: the throw is the server's own, as it was before Feel.SMOOTH.
local function canFly(
	t: Thing,
	player: Player,
	head: BasePart?,
	throw: Vector3?,
	at: CFrame?,
	own: Vector3
): (boolean, string)
	local F = Feel.Fly
	if not Feel.SMOOTH then
		return false, "SMOOTH is off"
	end
	if not throw or throw.Magnitude <= 0.1 or not at or not head or t.handle.Anchored then
		return false, "no look, no start or no body"
	end
	local pos = at.Position
	if pos ~= pos or at.LookVector ~= at.LookVector or own ~= own or own.Magnitude > F.OwnMax then
		return false, "not a throw the server can read"
	end
	if (pos - head.Position).Magnitude >= F.Reach then
		return false, string.format("its start is %.1f studs from its thrower", (pos - head.Position).Magnitude)
	end
	local root = head.Parent and head.Parent:FindFirstChild("HumanoidRootPart") :: BasePart?
	local wrong = ownOff(t, player, own, root)
	if wrong then
		return false, "its thrower moving at " .. wrong
	end
	if stuck(t, at) then
		return false, "its start is inside something"
	end
	-- (how far that throw carries, by the server's own numbers and its own look at the world; and
	-- where the server has the thing already: no further on than that throw has had the time for)
	local v = Feel.velocity(t.kind, throw.Unit, own)
	local q = RaycastParams.new()
	q.FilterType = Enum.RaycastFilterType.Exclude
	q.FilterDescendantsInstances = skipFor(t.obj)
	q.RespectCanCollide = true
	local stop, _, high = Feel.path(pos, at.Rotation, t.handle.Size, v, q, passes)
	local reach = Vector3.new(stop.X - pos.X, 0, stop.Z - pos.Z).Magnitude
	local top = high - pos.Y
	local off = offPath(pos, v, reach, top, t.handle.Position, 0)
	if off then
		return false, "the server has it " .. off .. " from that start"
	end
	t.start, t.launch, t.reach, t.top = pos, v, reach, top
	return true, ""
end

-- The server has its physics again, where it is ("keep": it lies still, or it's flown long
-- enough). "back": and it's put back where it last was within what its throw allowed, with nothing
-- of its pace left: it falls from there (it left that path).
local function takeBack(t: Thing, how: "keep" | "back", why: string)
	local p = t.own
	t.own = nil
	note(t, "the server's again: " .. why)
	pcall(function()
		t.handle:SetNetworkOwner(nil)
	end)
	local good = t.good
	if how == "back" and good and t.handle.Parent and not t.handle.Anchored then
		local function put()
			t.handle.CFrame = good
			t.handle.AssemblyLinearVelocity = Vector3.zero
			t.handle.AssemblyAngularVelocity = Vector3.zero
		end
		put()
		t.lob = nil
		t.lastPos = good.Position
		t.lastVel = Vector3.zero
		t.speed = 0
		task.spawn(function()
			RunService.Heartbeat:Wait() -- (what's set the frame it changes hands is lost: again)
			if
				active[t.obj] == t
				and t.mode == "flying"
				and not t.own
				and t.handle.Parent
				and not t.handle.Anchored
			then
				put()
				t.lastPos = good.Position
			end
		end)
	end
	if how == "back" and p and p.Parent then
		remote:FireClient(p, "took", t.obj) -- (its machine stops flying it)
	end
end

-- Is the thing where the throw it was given allows, this frame? False: no, and it's been taken
-- back (takeBack). Nothing its thrower's machine does with it past this counts.
local function flightOk(t: Thing, pos: Vector3, now: number): boolean
	local F = Feel.Fly
	local p = t.own
	local start, v = t.start, t.launch
	if not p or not p.Parent or not start or not v then
		takeBack(t, "keep", "its thrower's gone")
		return true
	end
	local age = now - t.t0
	local off = offPath(start, v, t.reach or 0, t.top or 0, pos, age)
	if off then
		takeBack(t, "back", off .. ": off the path its throw allows")
		return false
	end
	if age > F.Max then
		takeBack(t, "keep", "long enough in the air")
		return true
	end
	t.good = t.handle.CFrame
	return true
end

-- (Career/TruckLoad: is `obj` flying on its thrower's own machine just now? Its pace in the
-- truck's box is that machine's to take down then, with the same numbers: client Career/Carry.)
function Handling.flown(obj: Instance): boolean
	local t = active[obj]
	return t ~= nil and t.own ~= nil
end

-- (Career/Residents' kit.thrown: how fast `obj` is taken to be going as it touches a body, a
-- camera or a speaker, if it's flying on its thrower's own machine; nil: it isn't, read its
-- velocity as ever. The server sees such a thing late, at rest at first, so its velocity read at
-- the touch says nothing (measured 2026-12-16: 0 studs/s). What the server's own throw read at
-- its first touch was 0.6 of the pace it gave the throw (27 of 46 studs/s, twice: a toaster to a
-- head from 8 studs): Fly.Strike of this throw's, till it has struck something; after that what
-- a thing that has come down keeps.)
function Handling.pace(obj: Instance): number?
	local t = active[obj]
	local v = t and t.own and t.launch
	if not t or not v then
		return nil
	end
	local first = v.Magnitude * Feel.Fly.Strike
	-- (its first strike may be this very touch, told of a moment before it)
	local pace = if t.hits == 0 or (t.hits == 1 and os.clock() - (t.thudT or 0) < 0.3)
		then first
		else math.min(t.speed, first) * (if Feel.LOB then Feel.Lob.Keep else 1)
	if t.paced == nil or math.abs(t.paced - pace) > 1 then
		t.paced = pace
		note(t, string.format("touching a body, a camera or a speaker: taken as going %.1f studs/s", pace))
	end
	return pace
end

-- `player` lets go of what they hold. `throw`: the look direction to throw it along. `at`: the
-- handle's CFrame on the holder's screen (trusted only near them: no lag snap-back). `own`
-- (Feel.SMOOTH): the holder's own velocity on their screen at the press. Their machine has thrown
-- the thing already and goes on flying it, if the server will have that throw (canFly).
function Handling.release(player: Player, throw: Vector3?, at: CFrame?, own: Vector3?)
	local t = holding[player]
	if not t then
		return
	end
	local head = headOf(player)
	clearHold(t)
	local fly, why = false, "the server's own throw"
	if own then
		fly, why = canFly(t, player, head, throw, at, own)
	end
	if not fly then
		if at and head and (at.Position - head.Position).Magnitude < 9 then
			t.handle.CFrame = at
		end
		if head then
			unstick(t, head.Position)
		end
	end
	restoreCollide(t)
	unbump(t, player)
	if not fly then
		pcall(function()
			t.handle:SetNetworkOwner(nil)
		end)
	end
	t.own = nil
	t.mode = if throw then "flying" else "settle"
	t.by = player
	t.t0 = os.clock()
	t.still = 0
	t.hits = 0
	t.home = t.handle.Position
	t.floor = t.home.Y
	t.lastPos = t.handle.Position
	t.lob = nil
	t.set = if not throw and Feel.CLICK_DROPS then true else nil
	if throw and throw.Magnitude > 0.1 then
		local dir = (throw.Unit + Vector3.new(0, 0.12, 0)).Unit
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local carry = if root then root.AssemblyLinearVelocity * 0.5 else Vector3.zero
		local v = dir * (THROW[t.kind] or 40) + carry
		local spin = Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6), rng:NextNumber(-6, 6))
		-- (2026-12-15, the owner: "the throw is too aggressive, it should be less rangeed, like
		-- you're throwing a fat rock". Shared.CareerCarry's LOB: slower, tipped up into a low arc,
		-- hardly a spin, and what it first strikes stops it: step. false: the lines above alone.)
		if Feel.LOB then
			v = Feel.lob(t.kind, throw.Unit, if root then root.AssemblyLinearVelocity else Vector3.zero)
			spin *= Feel.Lob.Spin
			t.lob = true
		end
		local swing = { Volume = 0.35, PlaybackSpeed = if t.kind == "L" then 0.75 else 1 }
		if fly and own and at then
			-- (Feel.SMOOTH: it left its thrower's hands on their machine at the press, at this
			-- velocity, and flies there. Nothing is set here: the server watches it, step.)
			v = Feel.velocity(t.kind, throw.Unit, own)
			t.own = player
			t.start = at.Position
			t.home = at.Position
			t.floor = t.home.Y
			t.launch = v
			t.good = at
			t.went = nil
			t.thudT = nil
			t.paced = nil
			t.lastVel = v
			t.speed = v.Magnitude
			sfxBut(player, "Swing", t.handle.Position, swing) -- (the thrower heard it at the press)
		else
			t.lastVel = v
			t.speed = v.Magnitude
			sfx("Swing", t.handle.Position, swing)
			-- (a velocity set the frame it changes hands is lost: the next frame)
			task.spawn(function()
				RunService.Heartbeat:Wait()
				if t.handle.Parent and not t.handle.Anchored then
					t.handle.AssemblyLinearVelocity = v
					t.handle.AssemblyAngularVelocity = if t.kind == "L" then spin * 0.2 else spin
					if t.lob then
						-- (it's on its way from here: a slow frame mustn't read the start as a strike)
						t.lastVel = v
						t.t0 = os.clock()
					end
				end
			end)
		end
		t.log = {}
		lastFlight[player] = t.log
		note(
			t,
			string.format(
				"%s (%s) thrown at %.1f studs/s%s",
				t.obj.Name,
				t.kind,
				v.Magnitude,
				if t.own
					then ", on its thrower's machine"
					elseif own then ", by the server: " .. why
					else ", by the server"
			)
		)
	else
		t.lastVel = Vector3.zero
		t.speed = 0
		t.log = nil
	end
	t.seen, t.seenI = nil, nil
	active[t.obj] = t
	-- Dropped right into a trunk / the truck.
	if K.Storage.tryStore(t.obj, t.handle.Position, player) then
		forget(t)
	end
end

function Handling.releaseOf(player: Player)
	Handling.release(player)
	climbing[player] = nil
	cutStart[player] = nil
end

function Handling.releaseAll()
	for p in holding do
		Handling.release(p)
	end
	for _, t in active do
		anchor(t) -- (where it is: nothing left mid-fall)
	end
end

function Handling.isHeld(obj: Instance): boolean
	return obj:GetAttribute("HeldBy") ~= nil
end

function Handling.heldBy(player: Player): Instance?
	local t = holding[player]
	return t and t.obj
end

-- (Career/Demolish: a fireball's blast.) `obj`, a holdable nobody has in hand (loot, a rock), is
-- thrown along `vel` as if it had been: it tumbles, thuds, breaks glass it flies through and is
-- anchored where it comes to rest. True if it went.
function Handling.knock(obj: Instance, vel: Vector3, by: Player?): boolean
	obj = Handling.holdableOf(obj) or obj
	if not here() or not CollectionService:HasTag(obj, HOLD_TAG) or not obj:IsDescendantOf(workspace) then
		return false
	end
	local was = active[obj]
	if obj:GetAttribute("HeldBy") ~= nil or (was and was.mode == "held") then
		return false
	end
	local t = thingOf(obj)
	if not t then
		return false
	end
	weld(t)
	for _, p in t.parts do
		p.Anchored = false
	end
	pcall(function()
		t.handle:SetNetworkOwner(nil)
	end)
	t.own = nil -- (knocked on while it flew on its thrower's machine: the server's from here)
	t.mode = "flying"
	t.by = by
	t.t0 = os.clock()
	t.still = 0
	t.hits = 0
	t.home = t.handle.Position
	t.floor = t.home.Y
	t.lastPos = t.handle.Position
	t.lastVel = vel
	t.speed = vel.Magnitude
	active[obj] = t
	if not t.gone then
		t.gone = obj.AncestryChanged:Connect(function()
			if not obj:IsDescendantOf(workspace) then
				forget(t)
			end
		end)
	end
	t.handle.AssemblyLinearVelocity = vel
	t.handle.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-5, 5), rng:NextNumber(-5, 5), rng:NextNumber(-5, 5))
	return true
end

-- Windows ------------------------------------------------------------------------------------------

local clearMarks: (Pane) -> ()

local function rebuildPanes()
	paneList = {}
	for pane, s in panes do
		if not s.broken and not s.boarded and pane.Parent then
			table.insert(paneList, pane)
		end
	end
	paneParams.FilterDescendantsInstances = paneList
	paneOverlap.FilterDescendantsInstances = paneList
end

-- (Panes arriving or going in bulk, a town built or torn down, a few hundred in a frame: the list
-- is redone once, at the end of it.)
local panesDue = false
local function panesSoon()
	if not panesDue then
		panesDue = true
		task.defer(function()
			panesDue = false
			rebuildPanes()
		end)
	end
end

-- The pane's face normal (its thinnest axis).
local function normalOf(pane: BasePart): Vector3
	local s = pane.Size
	if s.X <= s.Y and s.X <= s.Z then
		return pane.CFrame.RightVector
	elseif s.Z <= s.Y then
		return pane.CFrame.LookVector
	end
	return pane.CFrame.UpVector
end

-- The pane's two face axes (unit vectors) and half-extents along them.
local function faceAxes(pane: BasePart): (Vector3, number, Vector3, number)
	local s, cf = pane.Size, pane.CFrame
	if s.X <= s.Y and s.X <= s.Z then
		return cf.UpVector, s.Y / 2, cf.LookVector, s.Z / 2
	elseif s.Z <= s.Y then
		return cf.RightVector, s.X / 2, cf.UpVector, s.Y / 2
	end
	return cf.RightVector, s.X / 2, cf.LookVector, s.Z / 2
end

-- Glass that takes rounds (phase 2d) -----------------------------------------------------------------

-- How many rounds it takes: a house window or a case's lid one, a storefront or station pane two
-- (the first cracks it right across). Never more than GLASS_MAX, whatever a pane's attr asks.
local GLASS_MAX = 2
local function maxHealth(pane: BasePart): number
	local given = tonumber(pane:GetAttribute("GlassHealth"))
	if given and given >= 1 then
		return math.min(math.floor(given), GLASS_MAX)
	end
	if pane:GetAttribute("Case") then
		return 1
	end
	local s = pane.Size
	local area = math.max(s.X * s.Y, s.Y * s.Z, s.X * s.Z)
	if pane:GetAttribute("CarSmash") or area >= 30 then
		return GLASS_MAX
	end
	return 1
end

-- No holes, no cracks, its own look back.
function clearMarks(state: Pane)
	for _, m in state.marks or {} do
		m:Destroy()
	end
	state.marks = nil
	local base = state.base
	if base and state.pane.Parent then
		state.pane.Transparency = base.Transparency
		state.pane.Color = base.Color
	end
	state.base = nil
	state.health = nil
end

-- The pane's thickness (along its normal).
local function thicknessOf(pane: BasePart): number
	local s = pane.Size
	return math.min(s.X, s.Y, s.Z)
end

-- A round's hole at `at`: a small see-through plate through the pane, the image on both faces.
local function addHole(state: Pane, at: Vector3)
	local marks = state.marks or {}
	state.marks = marks
	local holes = 0
	for _, m in marks do
		if m.Name == "Hole" then
			holes += 1
		end
	end
	if holes >= MAX_HOLES then
		return
	end
	local pane = state.pane
	local n = normalOf(pane)
	local u, hu, v, hv = faceAxes(pane)
	local rel = at - pane.Position
	local a = math.clamp(rel:Dot(u), -hu + HOLE_SIZE / 2, hu - HOLE_SIZE / 2)
	local b = math.clamp(rel:Dot(v), -hv + HOLE_SIZE / 2, hv - HOLE_SIZE / 2)
	local spot = pane.Position + u * a + v * b
	local up = if math.abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	local hole = Instance.new("Part")
	hole.Name = "Hole"
	hole.Anchored = true
	hole.CanCollide = false
	hole.CanQuery = false
	hole.CanTouch = false
	hole.CastShadow = false
	hole.Transparency = 1
	hole.Size = Vector3.new(HOLE_SIZE, HOLE_SIZE, thicknessOf(pane) + 0.03)
	hole.CFrame = CFrame.lookAt(spot, spot + n, up) * CFrame.Angles(0, 0, rng:NextNumber(0, math.pi * 2))
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local d = Instance.new("Decal")
		d.Texture = HOLE_IMAGE
		d.Face = face
		d.Parent = hole
	end
	hole.Parent = pane
	table.insert(marks, hole)
end

-- The cracks: the image over both faces, and the glass a touch whiter (its look saved first).
local function crack(state: Pane)
	local pane = state.pane
	local marks = state.marks or {}
	state.marks = marks
	for _, m in marks do
		if m.Name == "Cracks" then
			return
		end
	end
	if not state.base then
		state.base = { Transparency = pane.Transparency, Color = pane.Color }
	end
	local s = pane.Size
	local faces = if s.X <= s.Y and s.X <= s.Z
		then { Enum.NormalId.Right, Enum.NormalId.Left }
		elseif s.Z <= s.Y then { Enum.NormalId.Front, Enum.NormalId.Back }
		else { Enum.NormalId.Top, Enum.NormalId.Bottom }
	for _, face in faces do
		local d = Instance.new("Decal")
		d.Name = "Cracks"
		d.Texture = CRACK_IMAGE
		d.Face = face
		d.Transparency = 0.05
		d.Parent = pane
		table.insert(marks, d)
	end
	local base = state.base :: { [string]: any }
	pane.Transparency = math.max(0.06, base.Transparency - 0.12)
	pane.Color = (base.Color :: Color3):Lerp(Color3.new(1, 1, 1), 0.45) -- (crazed white: plainly hit)
end

-- Where to stand past `pane` going `toward` (flat, unit): a clear spot 2.8-4.6 on, on the floor
-- there (or at the root's height with none under it). Nil if there's no room.
local function otherSide(pane: BasePart, root: BasePart, hum: Humanoid, toward: Vector3): CFrame?
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = ignore
	over.RespectCanCollide = true
	local lift = hum.HipHeight + root.Size.Y / 2
	for _, d in { 2.8, 3.6, 4.6 } do
		local p = pane.Position + toward * d
		local hit = workspace:Raycast(p + Vector3.new(0, 1.5, 0), Vector3.new(0, -16, 0), params)
		local stand = if hit then hit.Position + Vector3.new(0, lift, 0) else Vector3.new(p.X, root.Position.Y, p.Z)
		local box = CFrame.new(stand + Vector3.new(0, 0.6, 0))
		if #workspace:GetPartBoundsInBox(box, Vector3.new(1.4, 3.2, 1.4), over) == 0 then
			return CFrame.lookAlong(stand, toward)
		end
	end
	return nil
end

-- The pane's face normal, flat (nil for a pane lying down).
local function flatNormal(pane: BasePart): Vector3?
	local n = normalOf(pane)
	n = Vector3.new(n.X, 0, n.Z)
	return if n.Magnitude >= 0.1 then n.Unit else nil
end

-- On the scooter (Career/Scooter's player attr): its ride moves you every frame, a climb can't too.
local function onScooter(player: Player): boolean
	return player:GetAttribute("CareerScooter") == true
end

-- Over the sill to `goal` in `secs` (the client moves you; the server puts you there if it didn't).
local function moveThrough(player: Player, root: BasePart, goal: CFrame, secs: number, from: CFrame?)
	climbing[player] = true
	Handling.release(player) -- (both hands on the sill)
	if from then
		remote:FireClient(player, "climb", from, goal, secs)
	else
		remote:FireClient(player, "dive", goal, secs) -- (from where you are on your own screen)
	end
	task.delay(secs + 0.5, function()
		climbing[player] = nil
		-- (the client didn't make it: put them there)
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and r == root and (r.Position - goal.Position).Magnitude > 4 and canAct(player) then
			(player.Character :: Model):PivotTo(goal)
		end
	end)
end

local function climbThrough(player: Player, state: Pane)
	if not here() or not canAct(player) or climbing[player] then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local pane = state.pane
	if state.boarded then
		notify(player, "It's boarded up.")
		return
	end
	if onScooter(player) then
		notify(player, "Get off the scooter first.")
		return
	end
	if not root or not hum or (root.Position - pane.Position).Magnitude > 8 then
		return
	end
	local n = flatNormal(pane)
	if not n then
		return
	end
	local side = if (root.Position - pane.Position):Dot(n) >= 0 then 1 else -1
	local goal = otherSide(pane, root, hum, -n * side)
	if not goal then
		notify(player, "No room on the other side.")
		return
	end
	moveThrough(player, root, goal, CLIMB_TIME, root.CFrame)
	noise(pane.Position, 10, "Climb", player)
	sfx("CareerThud", pane.Position, { Volume = 0.3, PlaybackSpeed = 1.2 })
end

-- The tonic (smashInto): through the glass you just broke, the way you were going, at once (a body
-- doesn't fit a window's hole by itself mid-jump). Not if you're already through, or there's no room.
local function diveThrough(player: Player, pane: BasePart, vel: Vector3)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local n = flatNormal(pane)
	if not root or not hum or not n or climbing[player] or not canAct(player) or onScooter(player) then
		return -- (on the scooter its own crash puts you through: Career/Scooter)
	end
	local dir = if vel:Dot(n) >= 0 then 1 else -1
	if (root.Position - pane.Position):Dot(n) * dir > 0.6 then
		return -- (through already)
	end
	local goal = otherSide(pane, root, hum, n * dir)
	if goal then
		moveThrough(player, root, goal, DIVE_TIME)
	end
end

-- The pane's gone (broken or cut out): saved for the morning, see-through, and climbable.
local function openPane(state: Pane): Attachment
	local pane = state.pane
	clearMarks(state) -- (the holes and cracks go with the glass; its own look is what's saved)
	state.broken = true
	state.orig = {
		Transparency = pane.Transparency,
		CanCollide = pane.CanCollide,
		CanQuery = pane.CanQuery,
		CanTouch = pane.CanTouch,
	}
	pane.Transparency = 1
	pane.CanCollide = false
	pane.CanQuery = false
	pane.CanTouch = false
	pane:SetAttribute("Broken", true)
	if state.cut then
		state.cut:SetAttribute("On", false)
	end
	local att = Instance.new("Attachment")
	att.Name = "CareerClimb"
	att.Parent = pane
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Climb through"
	prompt.ObjectText = if pane:GetAttribute("Cut") then "Open window" else "Broken window"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0 -- (a press: straight through)
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.Parent = att
	prompt.Triggered:Connect(function(player)
		climbThrough(player, state)
	end)
	return att
end

-- Break `pane` (a "CareerWindow"). `by`: who did it (the noise is theirs). `push`: which way the
-- glass goes (the thrown thing's velocity). opts.quiet: no crash of its own and no noise (a
-- grenade's blast takes out a row of them: it's loud enough already).
function Handling.breakWindow(pane: BasePart, by: Player?, push: Vector3?, opts: { quiet: boolean? }?)
	local state = panes[pane]
	if not state or state.broken or state.boarded then
		return
	end
	local orig = pane.Transparency
	local pos = pane.Position
	local n = normalOf(pane)
	local dir = if push and push.Magnitude > 1 then push.Unit else n
	local u, hu, v, hv = faceAxes(pane)
	-- Shards: big jagged wedges and plates flying with the hit, smaller bits showering down; they
	-- lie there a good while (you can see what you did).
	local area = (hu * 2) * (hv * 2)
	local count = math.clamp(math.floor(area * 0.9), 10, 22)
	for i = 1, count do
		local big = i <= math.ceil(count * 0.45)
		local s = Instance.new(if big and i % 2 == 0 then "WedgePart" else "Part") :: BasePart
		s.Name = "Shard"
		local w = if big then rng:NextNumber(0.6, 1.7) else rng:NextNumber(0.2, 0.55)
		local h = if big then rng:NextNumber(0.5, 1.4) else rng:NextNumber(0.2, 0.5)
		s.Size = if s:IsA("WedgePart") then Vector3.new(0.06, h, w) else Vector3.new(w, h, 0.06)
		s.CFrame = CFrame.new(pos + u * rng:NextNumber(-hu, hu) * 0.85 + v * rng:NextNumber(-hv, hv) * 0.85)
			* CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
		s.Color = pane.Color
		s.Material = Enum.Material.Glass
		s.Transparency = math.clamp(orig, 0.25, 0.45)
		s.Reflectance = GLASS_SHEEN
		s.CanQuery = false
		s.CanTouch = false
		s.CastShadow = false
		s.Parent = workspace
		s.AssemblyLinearVelocity = if i % 3 ~= 0
			then dir * rng:NextNumber(10, 24) + Vector3.new(
				rng:NextNumber(-4, 4),
				rng:NextNumber(1, 7),
				rng:NextNumber(-4, 4)
			)
			else Vector3.new(rng:NextNumber(-1, 1), -3, rng:NextNumber(-1, 1))
		s.AssemblyAngularVelocity =
			Vector3.new(rng:NextNumber(-12, 12), rng:NextNumber(-12, 12), rng:NextNumber(-12, 12))
		Debris:AddItem(s, rng:NextNumber(14, 22))
	end
	-- Jagged slivers left in the frame's corners.
	local slivers = Instance.new("Folder")
	slivers.Name = "CareerSlivers"
	for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 }, { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } } do
		if rng:NextNumber() < (if c[1] ~= 0 and c[2] ~= 0 then 0.9 else 0.55) then
			local k = rng:NextNumber(0.5, 1.4)
			local corner = pos + u * hu * c[1] + v * hv * c[2]
			local s = Instance.new("Part")
			s.Name = "Sliver"
			s.Anchored = true
			s.CanCollide = false
			s.CanQuery = false
			s.CanTouch = false
			s.CastShadow = false
			s.Size = Vector3.new(k, k, 0.04)
			s.CFrame = CFrame.fromMatrix(corner, u, v) * CFrame.Angles(0, 0, math.rad(45 + rng:NextNumber(-12, 12)))
			s.Color = pane.Color
			s.Material = Enum.Material.Glass
			s.Transparency = orig
			s.Parent = slivers
		end
	end
	slivers.Parent = pane
	local att = openPane(state)
	state.extras = { slivers, att }
	rebuildPanes()
	if not (opts and opts.quiet) then
		-- A violent crash: the break itself, a lower heavier one under it, then the shower of bits.
		local a = rng:NextInteger(1, 3)
		local b = a % 3 + 1
		sfx("CareerGlass" .. a, pos, {
			Volume = 1.6,
			PlaybackSpeed = rng:NextNumber(0.94, 1.04),
			RollOffMaxDistance = 280,
		})
		sfx(
			"CareerGlass" .. b,
			pos,
			{ Volume = 1.1, PlaybackSpeed = rng:NextNumber(0.72, 0.8), RollOffMaxDistance = 220 }
		)
		task.delay(0.16, function()
			sfx("CareerGlass" .. (b % 3 + 1), pos, {
				Volume = 0.7,
				PlaybackSpeed = rng:NextNumber(1.2, 1.32),
				RollOffMaxDistance = 120,
			})
		end)
		noise(pos, 70, "Glass", by)
	end
	for _, fn in brokenFns do
		task.spawn(fn, pane, by)
	end
end

-- The window cutter: `pane` comes out whole and silent (no shards, no crash, no noise, and no
-- onWindowBroken: nobody heard a thing). Then it's an open window you can climb through.
function Handling.cutWindow(pane: BasePart, by: Player?): boolean
	local state = panes[pane]
	if not state or state.broken or state.boarded or not pane.Parent then
		return false
	end
	pane:SetAttribute("Cut", true)
	state.extras = { openPane(state) }
	rebuildPanes()
	if by then
		-- (only the one cutting hears it: a squeak, a soft knock as it lifts out)
		Net.Event:FireClient(by, "Sfx", "CareerGlassCut", pane.Position, {
			Volume = 0.25,
			PlaybackSpeed = 1.5,
			RollOffMaxDistance = 30,
		})
	end
	return true
end

-- A round into `pane` at `at` going `dir` (server Gun.glassHit): a hole and a tink; cracks from
-- half health; at 0 the shatter. True if it's a pane of ours that was whole (the round goes on
-- through: Gun casts on past it).
function Handling.shootWindow(pane: BasePart, by: Player?, at: Vector3, dir: Vector3?): boolean
	local state = panes[pane]
	if not state or state.broken or not pane.Parent then
		return false
	end
	if state.boarded then
		return false -- (the boards stop it)
	end
	local max = maxHealth(pane)
	local health = (state.health or max) - 1
	state.health = health
	local push = if dir and dir.Magnitude > 0.1 then dir.Unit * 26 else nil
	if health <= 0 then
		Handling.breakWindow(pane, by, push)
		return true
	end
	addHole(state, at)
	sfx("CareerGlassHit", at, {
		Volume = 0.55,
		PlaybackSpeed = rng:NextNumber(1.6, 1.9),
		RollOffMaxDistance = 90,
	})
	if health <= max / 2 then
		local first = state.base == nil
		crack(state)
		if first then
			sfx("CareerGlassHit", pane.Position, { Volume = 0.8, PlaybackSpeed = 1.1, RollOffMaxDistance = 120 })
		end
	end
	return true
end

-- An axe (a heavy blow) into `pane`: a house window or a case breaks at once; a storefront or
-- station pane (two rounds) cracks right across first and goes at the second. True if it broke.
function Handling.strikeWindow(pane: BasePart, by: Player?, push: Vector3?, at: Vector3?): boolean
	local state = panes[pane]
	if not state or state.broken or state.boarded or not pane.Parent then
		return false
	end
	local max = maxHealth(pane)
	local health = state.health or max
	if max >= GLASS_MAX and health > max / 2 then
		state.health = math.floor(max / 2)
		addHole(state, at or pane.Position)
		crack(state)
		sfx("CareerGlassHit", at or pane.Position, { Volume = 1, PlaybackSpeed = 1.05, RollOffMaxDistance = 140 })
		noise(at or pane.Position, 40, "Glass", by)
		return false
	end
	Handling.breakWindow(pane, by, push)
	return true
end

-- D (residents) etc.: fn(pane, by) when a window breaks.
function Handling.onWindowBroken(fn: (BasePart, Player?) -> ())
	table.insert(brokenFns, fn)
end

function Handling.isBroken(pane: BasePart): boolean
	local s = panes[pane]
	return s ~= nil and s.broken
end

-- Every broken pane glass again (a new heist).
function Handling.resetWindows()
	for pane, s in panes do
		if s.broken and pane.Parent then
			for k, v in s.orig do
				(pane :: any)[k] = v
			end
			pane:SetAttribute("Broken", nil)
			pane:SetAttribute("Cut", nil)
		end
		for _, x in s.extras do
			x:Destroy()
		end
		s.extras = {}
		s.broken = false
		clearMarks(s) -- (shot holes and cracks: whole again)
		if s.cut then
			s.cut:SetAttribute("On", not s.boarded)
		end
	end
	rebuildPanes()
end

-- Boards nailed over `pane` (Tools: the abandoned house's): nothing gets through it, nobody cuts
-- it or climbs it, until they're off.
function Handling.setBoarded(pane: BasePart, on: boolean)
	local state = panes[pane]
	if not state or (state.boarded == true) == on then
		return
	end
	state.boarded = on
	if state.cut then
		state.cut:SetAttribute("On", not on and not state.broken)
	end
	for _, x in state.extras do
		local prompt = x:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.Enabled = not on
		end
	end
	rebuildPanes()
end

-- Every whole pane within `radius` of `pos` (a grenade's blast).
function Handling.panesNear(pos: Vector3, radius: number): { BasePart }
	local list = {}
	for _, pane in paneList do
		if
			pane.Parent
			and (pane.Position - pos).Magnitude <= radius + math.max(pane.Size.X, pane.Size.Y, pane.Size.Z) / 2
		then
			table.insert(list, pane)
		end
	end
	return list
end

-- Something fast (a grenade) going from `from` to `to` this frame: the first whole pane in its way
-- (a little ahead too) breaks, pushed along `vel`. Returns that pane.
function Handling.sweepPanes(from: Vector3, to: Vector3, vel: Vector3, by: Player?): BasePart?
	if #paneList == 0 then
		return nil
	end
	local ahead = if vel.Magnitude > 0.1 then vel.Unit * math.min(vel.Magnitude / 30, 3) else Vector3.zero
	local d = (to + ahead) - from
	if d.Magnitude < 0.05 then
		return nil
	end
	local hit = workspace:Raycast(from, d, paneParams)
	if hit and hit.Instance:IsA("BasePart") then
		Handling.breakWindow(hit.Instance, by, vel)
		return hit.Instance
	end
	return nil
end

-- How fast a thing in the air is going, for what it breaks. One flying on its thrower's own
-- machine (Feel.SMOOTH) is seen here a moment late, and at first still at rest in their hands
-- (measured 2026-12-16: 0 studs/s read for the first 0.2 s of a throw); so till it has struck
-- something that's the pace the server gave its throw, and the way it was thrown.
local function paceOf(t: Thing): number
	if t.own and t.launch and t.hits == 0 then
		return math.max(t.speed, t.launch.Magnitude)
	end
	return t.speed
end

local function wayOf(t: Thing, vel: Vector3): Vector3
	local v = t.launch
	if t.own and v and t.hits == 0 and vel.Magnitude < v.Magnitude * 0.5 then
		return v
	end
	return vel
end

local function addPane(inst: Instance)
	if not inst:IsA("BasePart") or panes[inst] then
		return
	end
	local state: Pane = { pane = inst, broken = false, orig = {}, extras = {} }
	panes[inst] = state
	-- Glass you can tell is there: a faint green-grey tint, a sheen, never clearer than GLASS_SEE.
	if not inst:GetAttribute("Broken") and inst.Transparency < 0.95 then
		inst.Transparency = math.min(inst.Transparency, GLASS_SEE)
		inst.Reflectance = math.max(inst.Reflectance, GLASS_SHEEN)
		inst.Color = inst.Color:Lerp(GLASS_TINT, 0.35)
	end
	-- The window cutter: on for everyone here; client Carry hides it from whoever didn't bring one.
	local cut = Instance.new("ProximityPrompt")
	cut.Name = "CutPrompt"
	cut.ActionText = "Cut the glass"
	cut.ObjectText = "Window"
	cut.KeyboardKeyCode = Enum.KeyCode.E
	cut.GamepadKeyCode = Enum.KeyCode.ButtonX
	cut.HoldDuration = CUT_TIME
	cut.MaxActivationDistance = 6
	cut.RequiresLineOfSight = false
	cut:SetAttribute("Tool", "WindowCutter")
	cut:SetAttribute("Action", "Cut the glass")
	cut:SetAttribute("Hold", CUT_TIME)
	cut:SetAttribute("On", not inst:GetAttribute("Broken"))
	cut.Parent = inst
	CollectionService:AddTag(cut, TOOL_PROMPT_TAG)
	state.cut = cut
	cut.PromptButtonHoldBegan:Connect(function(player)
		cutStart[player] = os.clock()
	end)
	cut.Triggered:Connect(function(player)
		local t0 = cutStart[player]
		cutStart[player] = nil
		local head = headOf(player)
		if
			state.broken
			or state.boarded
			or not here()
			or not canAct(player)
			or not (Handling.canCut and Handling.canCut(player))
			or not t0
			or os.clock() - t0 < CUT_TIME * 0.8 -- (the hold, really held)
			or not head
			or (head.Position - inst.Position).Magnitude > 10
		then
			return
		end
		Handling.cutWindow(inst, player)
	end)
	-- (a contact from something already flying fast: the sweep below usually gets there first)
	inst.Touched:Connect(function(hit)
		if state.broken then
			return
		end
		local obj = Handling.holdableOf(hit)
		local t = obj and active[obj]
		if t and t.mode == "flying" and paceOf(t) >= BREAK_THROWN then
			Handling.breakWindow(inst, t.by, wayOf(t, t.lastVel))
			if t.handle.Parent and not t.handle.Anchored and not t.own then
				t.handle.AssemblyLinearVelocity = t.lastVel * 0.7
			end
		end
	end)
	panesSoon()
end

-- Every frame ------------------------------------------------------------------------------------

local function sweep(t: Thing, from: Vector3, to: Vector3, vel: Vector3, threshold: number): boolean
	if #paneList == 0 or paceOf(t) < threshold then
		return false
	end
	local ahead = if vel.Magnitude > 0.1 then vel.Unit * math.min(vel.Magnitude / Feel.Air.Ahead, 3) else Vector3.zero
	local d = (to + ahead) - from
	if d.Magnitude < 0.05 then
		return false
	end
	local hit = workspace:Raycast(from, d, paneParams)
	if hit and hit.Instance:IsA("BasePart") then
		Handling.breakWindow(hit.Instance, t.by, vel)
		return true
	end
	return false
end

-- The nitrogen: a body into glass ------------------------------------------------------------

-- The point of `pane` nearest `pos`.
local function nearestOn(pane: BasePart, pos: Vector3): Vector3
	local rel = pane.CFrame:PointToObjectSpace(pos)
	local half = pane.Size / 2
	local clamped = Vector3.new(
		math.clamp(rel.X, -half.X, half.X),
		math.clamp(rel.Y, -half.Y, half.Y),
		math.clamp(rel.Z, -half.Z, half.Z)
	)
	return pane.CFrame:PointToWorldSpace(clamped)
end

-- `player` (on the tonic, at `pos`) going `vel` into `pane`: it breaks if they're coming at its face
-- (not along it) at Tonic.Smash or more. True if it broke.
local function smashInto(player: Player, pane: BasePart, pos: Vector3, vel: Vector3): boolean
	local state = panes[pane]
	if not state or state.broken or state.boarded or not pane.Parent then
		return false
	end
	local n = normalOf(pane)
	local into = vel:Dot(n)
	local side = (pane.Position - pos):Dot(n)
	if into * side <= 0 or math.abs(into) < TONIC.Smash then
		return false -- (moving away from it, or along it)
	end
	Handling.breakWindow(pane, player, vel)
	diveThrough(player, pane, vel)
	return true
end

-- Every frame, each body on the tonic: its fastest of the last moment (the glass stops it on its
-- own screen before the server sees it there), and any whole pane it's up against.
local function tonicStep(dt: number)
	if not here() then
		table.clear(tonicTrack)
		return
	end
	local now = os.clock()
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or not Shared.tonicActive(p) or not canAct(p) then
			tonicTrack[p] = nil
			continue
		end
		local pos = root.Position
		local v = root.AssemblyLinearVelocity
		local tr = tonicTrack[p]
		if tr then
			local moved = (pos - tr.pos) / dt
			if moved.Magnitude < 150 and moved.Magnitude > v.Magnitude then
				v = moved -- (a replicated body's velocity can read low)
			end
		else
			tr = { pos = pos, peak = Vector3.zero, peakT = 0 }
			tonicTrack[p] = tr
		end
		if v.Magnitude >= tr.peak.Magnitude or now - tr.peakT > PEAK_KEEP then
			tr.peak = v
			tr.peakT = now
		end
		tr.pos = pos
		if #paneList > 0 and tr.peak.Magnitude >= TONIC.Smash then
			for _, hit in workspace:GetPartBoundsInBox(CFrame.new(pos), SMASH_BOX, paneOverlap) do
				if hit:IsA("BasePart") and smashInto(p, hit, pos, tr.peak) then
					break
				end
			end
		end
	end
end

-- The client's "smash" (client Carry: it let the glass go on its own screen as it hit): checked
-- against what the server saw of the body, then broken for everyone.
local function tonicRequest(player: Player, pane: BasePart, vel: Vector3?)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not here() or not root or not panes[pane] or not Shared.tonicActive(player) or not canAct(player) then
		return
	end
	if (nearestOn(pane, root.Position) - root.Position).Magnitude > SMASH_REACH then
		return
	end
	local tr = tonicTrack[player]
	local seen = if tr then tr.peak else root.AssemblyLinearVelocity
	if seen.Magnitude < TONIC.Smash * 0.5 then
		return -- (the server never saw them moving that fast)
	end
	local v = if vel and vel.Magnitude <= math.max(seen.Magnitude * 1.6, 40) then vel else seen
	smashInto(player, pane, root.Position, v)
end

-- (Shared.CareerCarry's LOB.) Has a lobbed thing just struck something: its velocity changed by
-- more in this frame than falling changes it, and against the way it was going (so never the
-- throw's own start, which lands a frame late)?
local function struck(t: Thing, vel: Vector3, dt: number, now: number): boolean
	if not t.lob or now - (t.swept or 0) <= 0.2 then
		return false
	end
	return Feel.struck(t.lastVel, vel, dt)
end

-- It hit something: a thud, heard (by the people about as well). `speed`: how fast it was going.
-- `but`: who has heard it already (Feel.SMOOTH: on the thrower's machine it sounded as it struck).
local function thud(t: Thing, pos: Vector3, speed: number, but: Player?)
	t.hits += 1
	t.thudT = os.clock()
	local loud = math.clamp(speed / 60, 0.3, 1)
	if t.kind == "Rock" then
		sfxBut(but, "CareerRockHit", pos, { Volume = 0.8 * loud, PlaybackSpeed = rng:NextNumber(0.9, 1.1) })
	else
		sfxBut(but, "CareerThud", pos, { Volume = 0.7 * loud, PlaybackSpeed = if t.kind == "L" then 0.8 else 1 })
	end
	noise(pos, 14 + 16 * loud, "Prop", t.by)
	local d = pos - t.home
	note(t, string.format("thud %.1f studs along from where it was let go", Vector3.new(d.X, 0, d.Z).Magnitude))
end

local function step(dt: number)
	if dt <= 0 then
		return
	end
	local now = os.clock()
	for obj, t in active do
		if not obj.Parent or not t.handle.Parent then
			forget(t)
			continue
		end
		local pos = t.handle.Position
		if t.mode == "held" then
			local vel = (pos - t.lastPos) / dt
			t.speed = vel.Magnitude
			sweep(t, t.lastPos, pos, vel, BREAK_HELD)
			local h = t.holder
			local head = h and headOf(h)
			if not h or not head or not canAct(h) or not here() or (pos - head.Position).Magnitude > KEEP then
				if h then
					Handling.release(h)
				else
					forget(t)
				end
			elseif t.kind == "L" and not Handling.canLift(h) then
				-- (the tonic's worn off, and no Heavy lifting: it comes down)
				noteOnce(h, "slip", "It's too heavy. You set it down.")
				Handling.release(h)
			elseif t.kind == "L" then
				lightsOff(h) -- (a torch switched on again: no hand for it)
			end
			-- (flying on oxygen, falling, the tonic's run: the hold keeps up with you, past KEEP never)
			local ap = t.ap
			local root = h and h.Character and h.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if ap and root then
				local want = math.max(holdPace(t.kind), root.AssemblyLinearVelocity.Magnitude + KEEP_UP)
				if math.abs(ap.MaxVelocity - want) > 4 then
					ap.MaxVelocity = want
				end
			end
			if Feel.SMOOTH and root and t.mode == "held" then
				-- (how its holder has been moving: a throw from their machine says how they
				-- moved at the press, and it's looked for among these: ownOff)
				local seen = t.seen or {}
				t.seen = seen
				t.seenI = (t.seenI or 0) % Feel.Fly.Back + 1
				seen[t.seenI] = root.AssemblyLinearVelocity
			end
			t.lastVel = vel
		else
			local vel = t.handle.AssemblyLinearVelocity
			local speed = vel.Magnitude
			if t.own then
				-- (Feel.SMOOTH: flying on its thrower's machine. Only where that throw allows.)
				if not flightOk(t, pos, now) then
					pos = t.handle.Position
					vel = t.handle.AssemblyLinearVelocity
					speed = vel.Magnitude
				end
				if not t.went and (speed > 5 or now - t.t0 > 1 or (t.start and (pos - t.start).Magnitude > 1)) then
					t.went = true
				end
			end
			if t.set and t.mode == "settle" and not t.handle.Anchored then
				-- (put down, not thrown: it stays about where it was put. Slid under its holder's feet
				-- on a slope it was shot out from under them. Feel.Set)
				local flat = Vector3.new(vel.X, 0, vel.Z)
				if flat.Magnitude > Feel.Set.Flat or vel.Y > Feel.Set.Up then
					if flat.Magnitude > Feel.Set.Flat then
						flat = flat.Unit * Feel.Set.Flat
					end
					vel = Vector3.new(flat.X, math.min(vel.Y, Feel.Set.Up), flat.Z)
					speed = vel.Magnitude
					t.handle.AssemblyLinearVelocity = vel
				end
			end
			if t.mode == "flying" then
				local A = Feel.Air
				if
					sweep(t, t.lastPos, pos, wayOf(t, vel), BREAK_THROWN)
					and t.handle.Parent
					and not t.handle.Anchored
				then
					if not t.own then
						t.handle.AssemblyLinearVelocity = t.lastVel * A.Through -- (through the glass, not off it)
						speed = t.lastVel.Magnitude * A.Through
					end
					-- (on its thrower's machine that machine took the pace off it: client Career/Carry)
					t.swept = now
				elseif
					not t.own
					and now - t.t0 > A.Wait
					and (t.speed - speed > A.Drop or struck(t, vel, dt, now))
					and t.hits < A.Hits
				then
					-- (not the first frames: the throw's velocity lands a frame late)
					-- It hit something: a thud, heard. (On its thrower's machine that machine says
					-- when, "struck", and takes the lob's pace off it itself.)
					thud(t, pos, t.speed, nil)
					if t.lob then
						-- (a lob comes down and stays: most of its pace is gone into what it struck)
						t.lob = nil
						vel = Feel.land(vel)
						speed = vel.Magnitude
						t.handle.AssemblyLinearVelocity = vel
						t.handle.AssemblyAngularVelocity *= Feel.Lob.Roll
					end
				end
			end
			t.speed = speed
			t.lastVel = vel
			if K.Storage.tryStore(obj, pos, t.by) then
				forget(t)
				continue
			end
			-- (one on its thrower's machine is seen here late, at rest at first: that isn't lying still)
			if speed < 0.7 and (not t.own or t.went) then
				t.still += dt
			else
				t.still = 0
			end
			if pos.Y < t.floor - FALL_OUT then
				local c, half = boxOf(obj)
				local g = groundUnder(obj, pos)
				if g and c and g < c.Y - 0.1 then
					t.floor = g -- (let go high up: a long way down, but onto something under it)
				else
					-- (fell out of the world: back where it was let go, on the ground under that; nothing
					-- there either, at the feet of whoever let it go. Never left hanging in the air.)
					local lift = if c and half then pos.Y - (c.Y - half.Y) else 0 -- (handle over its bottom)
					local spot = t.home
					g = groundUnder(obj, spot)
					local by = t.by and t.by.Character
					local r = by and by:FindFirstChild("HumanoidRootPart") :: BasePart?
					if not g and r then
						spot = r.Position
						g = groundUnder(obj, spot)
					end
					local at = if g then Vector3.new(spot.X, g + lift + 0.05, spot.Z) else spot
					t.handle.CFrame = CFrame.new(at) * t.handle.CFrame.Rotation
					anchor(t)
					continue
				end
			end
			if t.still > SETTLE_STILL or now - t.t0 > SETTLE_MAX then
				if t.own then
					-- (Feel.SMOOTH: it lies still on its thrower's machine. The server's from here,
					-- where it is; and the thud it owes if that machine never said it struck anything.)
					if t.hits == 0 and t.launch then
						thud(t, pos, t.launch.Magnitude, nil)
					end
					takeBack(t, "keep", "it lies still")
				end
				if t.log then
					local d = pos - t.home
					note(t, string.format("at rest %.1f studs along", Vector3.new(d.X, 0, d.Z).Magnitude))
					t.log = nil
				end
				if not onMover(t) then
					anchor(t)
					continue
				end
				-- (on a car, a body, something loose: it'd hang there once that went. Watched again.)
				t.still = 0
				t.t0 = now
			end
		end
		t.lastPos = pos
	end
	tonicStep(dt)
end

-- Requests -----------------------------------------------------------------------------------------

-- (`career flown "lag <ms>"`, a test's: every request here waits that long before it's handled,
-- as on a slow connection. The delay the owner felt shows in Studio that way without Studio's own
-- network settings, which it saves for every window on the machine the moment they're changed.)
local debugLag = 0

local function onRequest(player: Player, what: any, a: any, b: any, c: any)
	if what == "hold" then
		if typeof(a) == "Instance" then
			Handling.grab(player, a)
		end
	elseif what == "drop" then
		Handling.release(player, nil, if typeof(a) == "CFrame" then a else nil)
	elseif what == "throw" then
		local look = if typeof(b) == "Vector3" and b.Magnitude > 0.1 then b.Unit else nil
		-- (Feel.SMOOTH: `c`, the thrower's own velocity at the press, says their machine has
		-- thrown it already. Told at once if the server won't have that: "took".)
		local own = if Feel.SMOOTH and typeof(c) == "Vector3" then c else nil
		local obj = Handling.heldBy(player)
		Handling.release(player, look, if typeof(a) == "CFrame" then a else nil, own)
		if typeof(c) == "Vector3" and not (obj and Handling.flown(obj)) then
			remote:FireClient(player, "took", obj)
		end
	elseif what == "struck" then
		-- (Feel.SMOOTH: a thing flying on its thrower's machine struck something there. The thud
		-- and its noise are made here, where the server has the thing.)
		local t = if typeof(a) == "Instance" then active[a] else nil
		if
			t
			and t.own == player
			and t.mode == "flying"
			and t.hits < Feel.Air.Hits
			and os.clock() - (t.thudT or 0) > 0.1
		then
			t.lob = nil
			-- (how loud: by the pace the server gave the throw, and what a lob keeps of it once
			-- it has come down. Where: on that machine, if that's somewhere its throw could have
			-- carried it by now; the server sees the thing a moment late, short of there)
			local v = t.launch or Vector3.zero
			local speed = if t.hits == 0 then v.Magnitude else v.Magnitude * (if Feel.LOB then Feel.Lob.Keep else 0.5)
			local at = if typeof(b) == "Vector3"
					and b == b
					and t.start
					and not offPath(t.start, v, t.reach or 0, t.top or 0, b, os.clock() - t.t0)
				then b
				else t.handle.Position
			thud(t, at, speed, player)
		end
	elseif what == "smash" then
		if typeof(a) == "Instance" and a:IsA("BasePart") then
			tonicRequest(player, a, if typeof(b) == "Vector3" and b == b then b else nil)
		end
	end
end

-- The nitrogen: a breath of it ----------------------------------------------------------------------

-- The hotbar's nitrogen clicked (server Items' use): a breath spent, its three minutes (again) from now.
local function drinkTonic(player: Player)
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("CareerDowned") then
		return
	end
	if gs:GetAttribute("CareerPhase") ~= "Heist" then
		noteOnce(player, "tonic", "Save it for a job.", 2.5) -- (at base anyone lifts anything anyway)
		return
	end
	local gear = K and K.Game and K.Game.CareerGear
	local spend = if gear and typeof(gear.spend) == "function" then gear.spend else Shared.spend
	if not spend(player, TONIC_GEAR) then
		notify(player, "No nitrogen left.")
		return
	end
	local ends = workspace:GetServerTimeNow() + TONIC.Time
	player:SetAttribute("CareerTonicUntil", ends)
	local head = headOf(player)
	if head then
		-- (the stopper, then a short cold hiss as it's breathed in: close by only)
		sfx("CareerTonicCap", head.Position, { Volume = 0.3, PlaybackSpeed = 1.7, RollOffMaxDistance = 30 })
		task.delay(0.3, function()
			if head.Parent then
				sfx("CareerOxygenHiss", head.Position, {
					Volume = 0.22,
					PlaybackSpeed = 1.6,
					RollOffMaxDistance = 25,
					PlaybackRegionsEnabled = true,
					PlaybackRegion = NumberRange.new(0, 0.8),
				})
			end
		end)
	end
	notify(player, string.format("100%% Nitrogen: %d s.", TONIC.Time))
	task.delay(TONIC.Time + 0.25, function()
		-- (worn off: the attribute goes; a later breath has its own end)
		if player.Parent and player:GetAttribute("CareerTonicUntil") == ends then
			player:SetAttribute("CareerTonicUntil", nil)
			notify(player, "The nitrogen wears off.")
		end
	end)
end

-- The vial in your hand: a little stoppered glass, the tonic glowing faintly in it.
local function buildVial(character: Model, hand: BasePart, isR6: boolean)
	local Items = K and K.Game and K.Game.Items
	if not Items or not Items.prop then
		return
	end
	local grip = if isR6 then CFrame.new(0, -1.05, -0.1) else CFrame.new(0, -0.3, -0.1)
	local _, piece = Items.prop(character, TONIC_ITEM, hand, grip)
	local up = Items.UP or CFrame.identity
	local glass = piece(
		"Vial",
		Vector3.new(0.62, 0.3, 0.3),
		up,
		Color3.fromRGB(206, 216, 230),
		Enum.Material.Glass,
		Enum.PartType.Cylinder
	)
	glass.Transparency = 0.55
	local tonic = piece(
		"Tonic",
		Vector3.new(0.44, 0.22, 0.22),
		up * CFrame.new(-0.07, 0, 0),
		Color3.fromRGB(128, 122, 255),
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	tonic.Transparency = 0.3
	piece(
		"Stopper",
		Vector3.new(0.14, 0.2, 0.2),
		up * CFrame.new(0.36, 0, 0),
		Color3.fromRGB(150, 112, 74),
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
end

-- A body gone (died, a new one, left): nothing in its hands, the tonic over.
local function handsOff(player: Player)
	Handling.release(player)
	climbing[player] = nil
	tonicTrack[player] = nil
	if player:GetAttribute("CarryingHeavy") ~= nil then
		player:SetAttribute("CarryingHeavy", nil)
	end
	if player:GetAttribute("CareerTonicUntil") ~= nil then
		player:SetAttribute("CareerTonicUntil", nil)
	end
end

-- Career's hooks: down for good or up again, it's all let go.
function Handling.onPlayerDied(player: Player)
	handsOff(player)
end

function Handling.onPlayerRespawned(player: Player)
	handsOff(player)
end

-- Career's stop hook: nobody's holding anything, nobody's on the tonic.
function Handling.stop()
	Handling.releaseAll()
	for _, p in Players:GetPlayers() do
		handsOff(p)
	end
end

-- A new town (docs/CAREER.md, phase 2d: after clear(), the old town destroyed and the new one
-- built): nothing held, and no pane of the old town's left. The tag's removal drops most; a
-- CarSmash pane taken on untagged (carSmash) has none. The new panes came in by the tag.
function Handling.rebuild(_out: any?)
	Handling.releaseAll()
	for pane, state in panes do
		if not pane:IsDescendantOf(game) then
			panes[pane] = nil
		elseif not state.broken then
			clearMarks(state) -- (a pane that stays: no shot holes from the last town)
		end
	end
	for _, inst in CollectionService:GetTagged(WINDOW_TAG) do
		addPane(inst)
	end
	table.clear(cutStart)
	rebuildPanes()
end

-- Loot.init calls this with { Game, root, Loot, Storage, Handling }.
function Handling.setup(k: any)
	K = k
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local r = remotes:FindFirstChild("CareerCarry")
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = "CareerCarry"
		r.Parent = remotes
	end
	remote = r :: RemoteEvent
	remote.OnServerEvent:Connect(function(player: Player, ...: any)
		if debugLag > 0 then
			task.delay(debugLag, onRequest, player, ...) -- (`career flown "lag <ms>"`)
		else
			onRequest(player, ...)
		end
	end)
	for _, inst in CollectionService:GetTagged(WINDOW_TAG) do
		addPane(inst)
	end
	CollectionService:GetInstanceAddedSignal(WINDOW_TAG):Connect(addPane)
	CollectionService:GetInstanceRemovedSignal(WINDOW_TAG):Connect(function(inst)
		if inst:IsA("BasePart") then
			panes[inst] = nil
			panesSoon()
		end
	end)
	RunService.Heartbeat:Connect(step)
	-- The nitrogen in the hotbar (server Items: the click, the vial in hand).
	local items = k.Game and k.Game.Items
	if items and items.registerUse then
		items.registerUse(TONIC_ITEM, drinkTonic)
	end
	if items and items.registerProp and items.prop then
		items.registerProp(TONIC_ITEM, buildVial)
	end
	-- The bat into a pane (server Items, nobody this side of it): a house window breaks, a
	-- storefront's cracks first and goes at the second (strikeWindow, as the axe). Nil: not ours.
	if items then
		items.batGlass = function(pane: BasePart, player: Player, push: Vector3, at: Vector3): boolean?
			local state = panes[pane]
			if not state or state.broken then
				return nil
			end
			return Handling.strikeWindow(pane, player, push, at)
		end
	end
	-- A new body has nothing in its hands and no tonic in it; a phase change (out, home) lets go.
	local function watch(p: Player)
		p.CharacterAdded:Connect(function()
			handsOff(p)
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p)
		handsOff(p)
		noted[p] = nil
		lastFlight[p] = nil
	end)
	gs:GetAttributeChangedSignal("CareerPhase"):Connect(function()
		for p in holding do
			Handling.release(p)
		end
	end)
	-- Rounds through glass (server Gun's cast asks; only in a heist town's panes).
	local gun = k.Game and k.Game.Gun
	if gun then
		gun.glassHit = function(part: BasePart, at: Vector3, _normal: Vector3, shooter: Player, dir: Vector3): boolean
			if not here() or not panes[part] then
				return false
			end
			return Handling.shootWindow(part, shooter, at, dir)
		end
	end
	-- The heist car through glass (the lead's FreeCar plays the crash itself; this is the pane).
	local fc = (k.Game and k.Game.FreeCar) or nil
	if not fc then
		local ok, m = pcall(function()
			return require(game:GetService("ServerScriptService").Server.Vehicles.FreeCar) :: any
		end)
		fc = if ok then m else nil
	end
	if fc and typeof(fc.onSmash) == "function" then
		fc.onSmash(function(part: BasePart, carModel: Model, speed: number, driver: Player?)
			Handling.carSmash(part, carModel, speed, driver, fc)
		end)
	end
end

-- A car (FreeCar.onSmash) at `speed` into `part` (a CareerWindow, or a storefront's CarSmash
-- glass): the pane breaks, its glass thrown along the car's way.
function Handling.carSmash(part: BasePart, carModel: Model, speed: number, driver: Player?, fc: any?)
	if not here() or not part:IsA("BasePart") then
		return
	end
	if not panes[part] and (part:GetAttribute("CarSmash") or CollectionService:HasTag(part, WINDOW_TAG)) then
		addPane(part)
	end
	local state = panes[part]
	if not state or state.broken or state.boarded then
		return
	end
	-- Which way: the car's own velocity (its body reads zero: rigid aligns), else car to pane.
	local push: Vector3? = nil
	if fc and driver and typeof(fc.carOf) == "function" then
		local ok, car = pcall(fc.carOf, driver)
		if ok and typeof(car) == "table" and typeof(car.velocity) == "function" then
			local ok2, v = pcall(car.velocity)
			if ok2 and typeof(v) == "Vector3" and v.Magnitude > 1 then
				push = v
			end
		end
	end
	if not push then
		local d = part.Position - carModel:GetPivot().Position
		d = Vector3.new(d.X, 0, d.Z)
		push = (if d.Magnitude > 0.1 then d.Unit else carModel:GetPivot().LookVector) * math.max(speed, 10)
	end
	Handling.breakWindow(part, driver, push * 0.8)
end

-- `career glass`: the panes within 16 of you (whole / broken / boarded / cut) and the nearest's state.
-- `career tonic [n]`: n breaths (default a pack) · `career tonic on` / `off`: its time starts / ends
-- now (no breath spent) · `career tonic`: where it stands. `career carry [0-2]`: tonight's Heavy
-- lifting level (CareerHeavy) · `career carry`: what you hold and can lift.
-- `career lob "<Rock|a loot id> [degrees up] [old]"`: one of those put in your hands and thrown the
-- way you face (the request's own path: grab, release), with the lob or, `old`, the throw as it
-- was: how far along the ground it first struck something and came to rest, how high it went.
-- `career flown`: what became of your last throw (who threw it, the server or your own machine,
-- and why; when the server saw your velocity; the thud; where it came to rest; when the server
-- took it back) · `career flown off` / `on`: Shared.CareerCarry's SMOOTH for this session, on the
-- server and on every client · `career flown "arc off"` / `"arc on"`: its ARC, on every client ·
-- `career flown probe` / `"probe off"`: every client measures what its arc costs a frame ·
-- `career flown "lag <ms>"`: this file's requests wait that long first, as on a slow connection
-- (0: off).
function Handling.debug(d: { [string]: any })
	d.flown = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		if what == "on" or what == "off" then
			Feel.SMOOTH = what == "on"
			remote:FireAllClients("smooth", Feel.SMOOTH)
		elseif what == "arc on" or what == "arc off" then
			remote:FireAllClients("arc", what == "arc on")
		elseif what == "probe" or what == "probe off" then
			-- (the client's CareerCarry gui then carries ArcMs / ArcMsMax / ArcPoints: what the
			-- arc costs a frame, in milliseconds, over each 120 frames)
			remote:FireAllClients("probe", what == "probe")
		elseif string.sub(what, 1, 3) == "lag" then
			debugLag = math.clamp(tonumber(string.sub(what, 5)) or 0, 0, 1000) / 1000
		end
		local log = lastFlight[player]
		local t = holding[player]
		return string.format(
			"SMOOTH %s%s · holding %s · last throw: %s",
			if Feel.SMOOTH then "on" else "off",
			if debugLag > 0 then string.format(" · requests held %d ms", debugLag * 1000) else "",
			if t then t.obj.Name else "nothing",
			if log and #log > 0 then table.concat(log, " | ") else "none"
		)
	end
	d.lob = function(player: Player, arg: any): string
		local words = string.split(tostring(arg or ""), " ")
		local what = if words[1] ~= "" then words[1] else "Toaster"
		local pitch = math.rad(tonumber(words[2]) or 0)
		local old = words[3] == "old" or words[2] == "old"
		local head = headOf(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not head or not root or holding[player] then
			return "no (no body, or your hands are full)"
		end
		local face = root.CFrame.LookVector
		face = Vector3.new(face.X, 0, face.Z).Unit
		local m: Model = if what == "Rock"
			then K.Loot.spawnRock(CFrame.new(head.Position + face * 3))
			else K.Loot.spawnAt(what, CFrame.new(head.Position + face * 3))
		local kind = kindOf(m)
		-- (where the client holds one: client Career/Carry's HOLD)
		local hold = ({ Rock = { 2.8, -0.75 }, S = { 3.0, -0.8 }, M = { 3.6, -0.9 }, L = { 3.8, -1.8 } })[kind]
			or { 4.0, -1.0 }
		local centre = m:GetBoundingBox().Position
		m:PivotTo(m:GetPivot() + (head.Position + face * hold[1] + Vector3.new(0, hold[2], 0) - centre))
		if not Handling.grab(player, m, true) then
			m:Destroy()
			return "no (couldn't take hold of it)"
		end
		local t = holding[player]
		local was = Feel.LOB
		Feel.LOB = not old
		Handling.release(player, face * math.cos(pitch) + Vector3.yAxis * math.sin(pitch))
		Feel.LOB = was
		local from = t.handle.Position
		local function along(): number
			local d2 = t.handle.Position - from
			return Vector3.new(d2.X, 0, d2.Z).Magnitude
		end
		local t0, first, firstT, peak, speed = os.clock(), nil, 0, 0, 0
		local last = t.handle.AssemblyLinearVelocity
		while os.clock() - t0 < 14 and m.Parent and active[m] == t do
			local dt = RunService.Heartbeat:Wait()
			local vel = t.handle.AssemblyLinearVelocity
			speed = math.max(speed, vel.Magnitude)
			peak = math.max(peak, t.handle.Position.Y - from.Y)
			local dv = (vel - last + Vector3.new(0, workspace.Gravity * dt, 0)).Magnitude
			if not first and os.clock() - t0 > 0.12 and dv > 9 then
				first, firstT = along(), os.clock() - t0
			end
			last = vel
		end
		local rest = if m.Parent then along() else -1
		local out = string.format(
			"%s (%s, %.1f mass) %s, %d deg up: struck at %.1f studs after %.2f s, at rest %.1f studs · peak +%.1f · left at %.0f studs/s · %.1f s to rest",
			m.Name,
			kind,
			t.handle.AssemblyMass,
			if old then "OLD throw" else "lob",
			math.floor(math.deg(pitch) + 0.5),
			first or -1,
			firstT,
			rest,
			peak,
			speed,
			os.clock() - t0
		)
		if words[#words] ~= "keep" then
			m:Destroy()
		end
		return out
	end
	d.tonic = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		if what == "on" then
			player:SetAttribute("CareerTonicUntil", workspace:GetServerTimeNow() + TONIC.Time)
		elseif what == "off" then
			player:SetAttribute("CareerTonicUntil", nil)
		elseif what ~= "" or arg == nil then
			local n = math.floor(tonumber(arg) or (Shared.GearById[TONIC_GEAR] or {}).pack or 5)
			player:SetAttribute(Shared.countAttr(TONIC_GEAR), nil)
			Shared.give(player, TONIC_GEAR, math.max(0, n))
		end
		local untilT = player:GetAttribute("CareerTonicUntil")
		local left = if typeof(untilT) == "number" then untilT - workspace:GetServerTimeNow() else 0
		return string.format(
			"nitrogen: %d breaths · %s",
			Shared.count(player, TONIC_GEAR),
			if left > 0 then string.format("on, %.0f s left", left) else "off"
		)
	end
	d.carry = function(player: Player, arg: any): string
		local n = tonumber(arg)
		if n then
			n = math.clamp(math.floor(n), 0, 2)
			player:SetAttribute("CareerHeavy", if n > 0 then n else nil)
		end
		local t = holding[player]
		return string.format(
			"heavy level %d (CareerHeavy %s) · can lift: %s · holding: %s%s",
			Shared.heavyLevel(player),
			tostring(player:GetAttribute("CareerHeavy")),
			tostring(Handling.canLift(player)),
			if t then t.obj.Name .. " (" .. t.kind .. ")" else "nothing",
			if Handling.handsFull(player) then " · CarryingHeavy" else ""
		)
	end
	d.glass = function(player: Player): string
		local c = player.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r then
			return "no character"
		end
		local whole, broken, boarded, near, nearD = 0, 0, 0, nil, math.huge
		for pane, st in panes do
			local dd = (pane.Position - r.Position).Magnitude
			if pane.Parent and dd <= 16 then
				if st.boarded then
					boarded += 1
				elseif st.broken then
					broken += 1
				else
					whole += 1
				end
				if dd < nearD then
					near, nearD = pane, dd
				end
			end
		end
		local listed = 0
		for _, pane in paneList do
			if (pane.Position - r.Position).Magnitude <= 16 then
				listed += 1
			end
		end
		return string.format(
			"within 16: %d whole, %d broken, %d boarded (%d in the blast list)%s",
			whole,
			broken,
			boarded,
			listed,
			if near then string.format(" · nearest %.1f away: %s", nearD, near:GetFullName():sub(-40)) else ""
		)
	end
end

return Handling
