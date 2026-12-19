-- ModuleScript → Client.Nights.Career.Carry
-- Holding and throwing things on a heist (server Career/Handling; docs/CAREER.md, part C).
--
--   • Aim at anything tagged "CareerHoldable" within reach (loot, a rock, a loose prop) and click
--     (gamepad R2 / the touch Use button): it's in your hands. It takes the click before your
--     item only while you're aiming at something holdable or holding (UI/Hotbar.addIntercept).
--   • Held, it floats in front of you: this client owns its physics and steers the server's
--     AlignPosition / AlignOrientation ("CareerHoldPos" / "CareerHoldRot"), kept upright, turning
--     with you, pulled in short of walls. Click again to throw it (out of a window, into the
--     crate); right-click / R / L2 sets it down gently.
--     2026-12-15 (Shared.CareerCarry's CLICK_DROPS, the owner: "you should have to right click to
--     throw, and the regular left click will just drop it, so vice verse of what it's doing
--     now"): the two have changed places. The click (R2, the Use button, and E) sets it down at
--     your feet; right-click / R / L2 (the touch button reads "Throw") throws it.
--     2026-12-16 (E_THROWS off): E no longer sets it down; the click, R2 and the Use button do.
--     2026-12-16 (Shared.CareerCarry's SMOOTH, where the owner's words are): the throw is made
--     here, on the press: the hold let go, its collisions on, the throw's velocity set (launch),
--     and the server told. It goes on flying on this machine till it lies still (fly: the lob's
--     landing, a pane in its way, the truck's box, by the server's own numbers), so it leaves
--     the hand at once and flies in one path. The server watches it and can take it back ("took").
--     2026-12-16 (Shared.CareerCarry's ARC): while something's in your hands a faint arc runs
--     from it to where it'd first come down, thrown now (arc: the grenade's line, Career/
--     Throw's; its ring too with Feel.ARC_RING, off since 2026-12-18). It's there the whole
--     time, so the throw stays one press.
--     What you hold is part see-through on your own screen meanwhile (see), or it hides its arc.
--   • "climb" from the server: a short lift over a broken window's sill to the other side.
--   • The bag prompts ("CareerBagPrompt": the trunk's "Load bag", the truck's "Unload bag") read
--     "(n)" with what's in your bag, and hide while it's empty.
--   • A quiet hint under the aim dot: "Click · pick up", "Click · throw   R · put down"
--     (CLICK_DROPS: "Click · put down     Right-click / R · throw"; "Click / E" with E_THROWS).
--   • Phase 2: a press that isn't Carry's goes on to Career/Throw (the grenade's aim). The tool
--     prompts ("CareerToolPrompt", server Career/Tools and Handling) follow what you brought:
--     shown while On and you have the Tool; without it, shown only if it has a Need (no hold: E
--     says what it takes); hidden if you have its Unless tool. One with Over, while it's yours,
--     takes its part's other prompts out of reach (the pick over the door's "Open"), unless one of
--     them Needs an item you have (your key's quicker). A prompt's hold is its Hold attribute, set
--     on this screen; the lockpick's is Shared.pickTime's (the Locksmith perk: half, then a press).
--   • Heavy (Size L): held low in both hands. On a job it takes Shared.heavyLevel >= 1 to lift (the
--     Heavy lifting upgrade, or the nitrogen): the hint says so ("Too heavy to lift"). While the
--     server's CarryingHeavy is on: the bag, trunk, truck, tool and loot "Take" prompts are out of
--     reach, and a hotbar key gets a quiet "Hands full" (UI/Hotbar.onHandsFull).
--   • The nitrogen: running into a whole pane at Tonic.Smash, it lets the glass go on this screen
--     at once (no stopping dead against it mid-jump) and asks the server to break it ("smash"); the
--     server then puts you through the hole ("dive", a short move from where you are on this screen).
-- Inert unless GameState.Mode == "Career".

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Reach = require(script.Parent.Parent.Parent.Reach)
local Config = require(ReplicatedStorage.Shared.Config)
local Feel = require(ReplicatedStorage.Shared.CareerCarry) -- (2026-12-15: which button throws)
local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Truck = require(ReplicatedStorage.Shared.CareerTruck) -- (2026-12-16: its box slows what flies in, here too)

local Carry = {}

local HOLD_TAG = "CareerHoldable"
local ROCK_TAG = "CareerRock"
local LOOT_TAG = "CareerLoot"
local WINDOW_TAG = "CareerWindow"
local PROMPT_TAG = "CareerBagPrompt"
local TOOL_TAG = "CareerToolPrompt"
local LOCKSMITH_ATTR = Shared.upgradeAttr("Locksmith") -- (the perk's level: the lockpick's hold follows it)
local REACH = 9 -- studs, head to where the aim ray meets it
-- A click picks up the loot the "E" is on, aimed square at it or not (2026-12-14, the owner: "if
-- you see it says e on an object to pick it up, then you can also grab it at that point, you dont
-- have to be hovering directly on top of it, as long as it says e you're good to go"). What the
-- aim dot is on still comes first. false: only what the aim dot's on, the day before.
local GRAB_ON_PROMPT = true
-- Loot the other side of a wall has no "E" (Shared.walled, the server's rule too; its switch is
-- there, WALLS_STOP_HANDS): loot within WALL_RANGE of your head is looked at every WALL_EVERY s.
local TAKE_REACH = 6 -- (the "Take" prompt's own reach: server Career/Loot)
local WALL_RANGE = 12
local WALL_EVERY = 0.2
local TRUCK_TAG = "CareerTruck"
local UNBUMP_MAX = 6 -- seconds at most a thing let go inside you stays out of your way (the server's)
local THROW_ACTION = "CareerThrow"
-- E throws what you hold, as the click does (2026-12-14, the owner: "i just grab and hold it until
-- i press e again to throw it or click and such"), unless E has something else to do just then:
-- a prompt in reach (a door to open, more loot) or one a moment ago (client/Reach.busy: the press
-- that picked it up never throws it). false: E is only the prompts' key, as before.
-- (2026-12-15, Shared.CareerCarry's CLICK_DROPS: E still does what the click does, which is now
-- to set the thing down.)
-- (2026-12-16, the owner: "also make it so you cant press e to drop stuff, as that can be
-- annoying if someone is picking up and dropping stuff". Off: with something in your hands E is
-- only the prompts' key; the click sets it down and right-click / R throws it, and the hint no
-- longer names E. `true`: E does what the click does, as it did.)
local E_THROWS = false
local THROW_KEY_ACTION = "CareerThrowKey"
-- How far in front of the camera, and how low, by what it is.
local HOLD = {
	Rock = { 2.8, -0.75 },
	S = { 3.0, -0.8 },
	M = { 3.6, -0.9 },
	L = { 3.8, -1.8 }, -- (heavy: low, in both arms)
	Prop = { 4.0, -1.0 },
}
local HINT_COLOR = Color3.fromRGB(226, 218, 204)
local FULL_HINT = 1.4 -- seconds "Hands full" stays under the aim dot
local SMASH_RAYS = { 0, 1.8, -1.6 } -- (the tonic: root, head and knee height, along your way)

local player = Players.LocalPlayer
local gs = Net.gameState()
local remote: RemoteEvent? = nil

local held: Instance? = nil
local heldKind = "Prop"
local heldRadius = 0.5
local heldSince = 0
local audio: any = nil -- (the night's Audio: the throw's swing and its thud, here at once)
local relYaw = 0
local pending: Instance? = nil
local pendingT = 0
local aimed: Instance? = nil
local actedPress = false
local climbing = false
local hint: TextLabel? = nil
local fullUntil = 0
local smashed: { [BasePart]: boolean } = {}
local shownTake: { [ProximityPrompt]: boolean } = {} -- the loot "Take" prompts on screen now
local loots: { [Instance]: boolean } = {}
local walledOff: { [ProximityPrompt]: number } = {} -- a "Take" behind a wall → its own reach
local wallT = 0
local smashParams = RaycastParams.new()
smashParams.FilterType = Enum.RaycastFilterType.Exclude

local function here(): boolean
	return gs:GetAttribute("Mode") == "Career"
end

local function humanoid(): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function alive(): boolean
	local s = player:GetAttribute("Status")
	local h = humanoid()
	return (s == "Alive" or s == "Lobby")
		and h ~= nil
		and h.Health > 0
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("Ragdoll")
		and Seated.vehicle(player.Character) == nil
end

local function holdableOf(inst: Instance?): Instance?
	local x = inst
	while x and x ~= workspace and x ~= game do
		if CollectionService:HasTag(x, HOLD_TAG) then
			return x
		end
		x = x.Parent
	end
	return nil
end

local function handleOf(obj: Instance): BasePart?
	if obj:IsA("BasePart") then
		return obj
	end
	if obj:IsA("Model") and obj.PrimaryPart then
		return obj.PrimaryPart
	end
	local h = obj:FindFirstChild("Handle")
	return if h and h:IsA("BasePart") then h else nil
end

local function kindOf(obj: Instance): string
	if CollectionService:HasTag(obj, ROCK_TAG) then
		return "Rock"
	end
	local s = obj:GetAttribute("Size")
	return if s == "S" or s == "M" or s == "L" then s else "Prop"
end

-- On a job a heavy thing (Size L) takes heavy level 1 (Shared.heavyLevel: Heavy lifting, the
-- tonic); at base anyone lifts it. (The server's Handling.canLift decides; this is the hint.)
local function canLift(obj: Instance): boolean
	return kindOf(obj) ~= "L" or gs:GetAttribute("CareerPhase") ~= "Heist" or Shared.heavyLevel(player) >= 1
end

local function handsFull(): boolean
	return player:GetAttribute("CarryingHeavy") == true
end

-- No hands for a prompt: full (the heavy carry), or down (knocked over: Ragdoll; bleeding out:
-- CareerDowned). The loot's, the bag's and the tools' prompts go out of reach meanwhile.
local function handsOff(): boolean
	return handsFull() or player:GetAttribute("Ragdoll") == true or player:GetAttribute("CareerDowned") ~= nil
end

local function yawOf(cf: CFrame): number
	local l = cf.LookVector
	return math.atan2(-l.X, -l.Z)
end

local function head(): BasePart?
	local c = player.Character
	return c and (c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")) :: BasePart?
end

local function touch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- What you're aiming at, if it's holdable and in reach.
local function aim(): Instance?
	local cam = workspace.CurrentCamera
	local hd = head()
	if not cam or not hd then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local origin = cam.CFrame.Position
	local back = (origin - hd.Position).Magnitude -- (third person: the camera's behind you)
	local hit = workspace:Raycast(origin, cam.CFrame.LookVector * (back + REACH + 3), params)
	local obj = if hit then holdableOf(hit.Instance) else nil
	if hit and obj and not obj:GetAttribute("HeldBy") and (hit.Position - hd.Position).Magnitude <= REACH then
		return obj
	end
	-- (Not on anything: what the "E" is on, if that's loot. One "Take" shows at a time.)
	if GRAB_ON_PROMPT then
		for p in shownTake do
			local on = if p.Parent and p.Enabled and p.MaxActivationDistance > 0 then holdableOf(p.Parent) else nil
			if on and not on:GetAttribute("HeldBy") then
				return on
			end
		end
	end
	return nil
end

-- Holding ------------------------------------------------------------------------------------------

-- (Feel.SMOOTH) A thing this machine threw and is flying still: what server Career/Handling's
-- step keeps of one in the air, here.
type Flight = {
	obj: Instance,
	h: BasePart,
	kind: string,
	t0: number,
	lastPos: Vector3,
	lastVel: Vector3,
	speed: number,
	lob: boolean, -- (Feel.LOB) not come down yet: the first thing it strikes takes most of its pace
	swept: number, -- when it last went through a pane
	hits: number,
	panes: { BasePart }, -- the whole panes about, and the look for one in its way
	paneParams: RaycastParams?,
	zone: BasePart?, -- the truck's cargo box, if it's loot (the box slows loot alone)
	box: { t: number, vel: Vector3, struck: boolean }?, -- (server Career/TruckLoad's Flight)
}
local flying: { [Instance]: Flight } = {}
local rng = Random.new()
-- (Feel.ARC) The line: its points, what its look passes, and whether it's drawn.
local arcOn = false
local arcPath: { Vector3 } = {}
local arcSkip: { Instance } = {}
local arcDirty = false
local arcParams = RaycastParams.new()
arcParams.FilterType = Enum.RaycastFilterType.Exclude
arcParams.RespectCanCollide = true
local arcCost: { n: number, sum: number, max: number }? = nil -- (`career flown probe`: what the line costs a frame)
local seeThrough: { Instance } = {} -- (Feel.Arc.See: the parts of what you hold that are see-through here)
local seeMore: RBXScriptConnection? = nil

-- What's in your hands (`obj`) part see-through on this screen alone, so its arc shows through it;
-- nil, or the arc off: whatever was is solid again.
local function see(obj: Instance?)
	if seeMore then
		seeMore:Disconnect()
		seeMore = nil
	end
	for _, p in seeThrough do
		if p.Parent then
			(p :: any).LocalTransparencyModifier = 0
		end
	end
	table.clear(seeThrough)
	local by = Feel.Arc.See
	if not obj or not Feel.ARC or by <= 0 then
		return
	end
	local function one(d: Instance)
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = by
			table.insert(seeThrough, d)
		end
	end
	one(obj)
	for _, d in obj:GetDescendants() do
		one(d)
	end
	-- (a thing handed to you the moment it's made, out of the bag: its parts get here after it)
	seeMore = obj.DescendantAdded:Connect(one)
end

-- (Right-click, R, L2, the touch button. Feel.CLICK_DROPS: the throw. Before: the gentle one,
-- the click threw.)
local function throwInput(_, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin then
		if Feel.CLICK_DROPS then
			Carry.throw()
		else
			Carry.drop()
		end
	end
	return Enum.ContextActionResult.Sink
end

-- (E does what the click does: Feel.CLICK_DROPS, it sets the thing down.)
local function throwKey(_, state: Enum.UserInputState)
	if state ~= Enum.UserInputState.Begin or not held or Reach.busy(Enum.KeyCode.E) then
		return Enum.ContextActionResult.Pass
	end
	if Feel.CLICK_DROPS then
		Carry.drop()
	else
		Carry.throw()
	end
	return Enum.ContextActionResult.Sink
end

local function startHolding(obj: Instance)
	if held == obj then
		return
	end
	held = obj
	pending = nil
	heldSince = os.clock()
	flying[obj] = nil -- (caught again: it isn't flying)
	arcSkip = { obj } -- (what the arc's look passes: the thing, you, the camera's own parts)
	if player.Character then
		table.insert(arcSkip, player.Character)
	end
	if workspace.CurrentCamera then
		table.insert(arcSkip, workspace.CurrentCamera)
	end
	arcDirty = true
	see(obj)
	heldKind = kindOf(obj)
	local size = if obj:IsA("Model") then obj:GetExtentsSize() elseif obj:IsA("BasePart") then obj.Size else Vector3.one
	heldRadius = math.clamp(math.max(size.X, size.Y, size.Z) / 2, 0.3, 2.5)
	local cam = workspace.CurrentCamera
	local pivot = if obj:IsA("Model") then obj:GetPivot() else (obj :: BasePart).CFrame
	relYaw = yawOf(pivot) - (if cam then yawOf(cam.CFrame) else 0)
	ContextActionService:BindActionAtPriority(
		THROW_ACTION,
		throwInput,
		true,
		Enum.ContextActionPriority.High.Value + 20,
		Enum.KeyCode.R,
		Enum.UserInputType.MouseButton2,
		Enum.KeyCode.ButtonL2
	)
	ContextActionService:SetTitle(THROW_ACTION, if Feel.CLICK_DROPS then "Throw" else "Put down")
	ContextActionService:SetPosition(THROW_ACTION, UDim2.new(1, -310, 1, -170))
	if E_THROWS then
		ContextActionService:BindActionAtPriority(
			THROW_KEY_ACTION,
			throwKey,
			false,
			Enum.ContextActionPriority.High.Value + 20,
			Enum.KeyCode.E
		)
	end
end

local function stopHolding()
	held = nil
	see(nil)
	ContextActionService:UnbindAction(THROW_ACTION)
	ContextActionService:UnbindAction(THROW_KEY_ACTION)
end

function Carry.drop()
	local obj = held
	if not obj then
		return
	end
	local h = handleOf(obj)
	stopHolding()
	if remote then
		remote:FireServer("drop", h and h.CFrame)
	end
end

-- The throw from this machine (Feel.SMOOTH) ---------------------------------------------------------

local function sound(name: string, at: Vector3, props: { [string]: any })
	if audio and typeof(audio.playAt) == "function" then
		audio.playAt(name, at, props)
	end
end

local function sizeOf(obj: Instance): Vector3
	if obj:IsA("Model") then
		local _, size = obj:GetBoundingBox()
		return size
	end
	return if obj:IsA("BasePart") then obj.Size else Vector3.one
end

-- The thing and everyone's bodies.
local function bodiesAnd(obj: Instance): { Instance }
	local list: { Instance } = { obj }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- Somewhere it isn't inside anything solid, on the line back toward `from` (your head): the
-- server's unstick, done here first so the throw starts where the server would start it.
local function unstick(obj: Instance, h: BasePart, from: Vector3)
	local size = sizeOf(obj)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = bodiesAnd(obj)
	params.RespectCanCollide = true
	for _ = 1, 4 do
		local cf = h.CFrame
		if #workspace:GetPartBoundsInBox(cf, size * 0.8, params) == 0 then
			return
		end
		local toward = from - cf.Position
		if toward.Magnitude < 0.5 then
			return
		end
		h.CFrame = cf + toward.Unit * math.min(1, toward.Magnitude)
	end
end

-- Its parts that collide when it isn't held (the server marks them as it's taken up).
local function solidsOf(obj: Instance): { BasePart }
	local list = {}
	if obj:IsA("BasePart") and obj:GetAttribute("CareerSolid") == true then
		table.insert(list, obj)
	end
	for _, d in obj:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("CareerSolid") == true then
			table.insert(list, d)
		end
	end
	return list
end

-- Let go inside your own body, its collisions back on would shove you or fling it: it and you
-- don't collide till it's clear of you (the server's unbump, which gets here a round trip late).
local function unbump(obj: Instance, solid: { BasePart })
	local char = player.Character
	if not char then
		return
	end
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Include
	over.FilterDescendantsInstances = { char }
	local function inside(): boolean
		local cf: CFrame, size: Vector3
		if obj:IsA("Model") then
			cf, size = obj:GetBoundingBox()
		elseif obj:IsA("BasePart") then
			cf, size = obj.CFrame, obj.Size
		else
			return false
		end
		return #workspace:GetPartBoundsInBox(cf, size + Vector3.new(0.4, 0.4, 0.4), over) > 0
	end
	if not inside() then
		return
	end
	local made: { Instance } = {}
	for _, p in solid do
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

-- Is `pane` whole glass a thrown thing breaks (not broken or cut out, not boarded over)? The
-- server's cut prompt on it is On for exactly those.
local function wholePane(pane: Instance): boolean
	if not pane:IsA("BasePart") or pane:GetAttribute("Broken") then
		return false
	end
	local cut = pane:FindFirstChild("CutPrompt")
	return cut == nil or cut:GetAttribute("On") ~= false
end

-- This machine throws what it holds, now: the hold let go, its collisions on, the throw's velocity
-- set, the server told (with your own velocity: that says it's thrown already). False: not from
-- here (hardly in your hands yet, no body): the server's asked to throw it, as before.
local function launch(obj: Instance, h: BasePart, look: Vector3): boolean
	local F = Feel.Fly
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hd = head()
	local ap = h:FindFirstChild("CareerHoldPos")
	local ao = h:FindFirstChild("CareerHoldRot")
	if
		not remote
		or not root
		or not hd
		or not ap
		or not ap:IsA("AlignPosition")
		or h.Anchored
		or look.Magnitude < 0.1
		or os.clock() - heldSince < F.Held
	then
		return false
	end
	local own = root.AssemblyLinearVelocity
	local solid = solidsOf(obj)
	-- (a thing that isn't following the hold isn't this machine's to move yet; none of its parts
	-- marked: the server has SMOOTH off)
	local on = ap.Attachment0
	if own.Magnitude > F.OwnMax or #solid == 0 or not on or (on.WorldPosition - ap.Position).Magnitude > 12 then
		return false
	end
	unstick(obj, h, hd.Position)
	if (h.Position - hd.Position).Magnitude >= F.Reach then
		return false -- (the server wouldn't start it from there)
	end
	ap.Enabled = false
	if ao and ao:IsA("AlignOrientation") then
		ao.Enabled = false
	end
	for _, p in solid do
		p.CanCollide = true
	end
	unbump(obj, solid)
	local v = Feel.velocity(heldKind, look.Unit, own)
	h.AssemblyLinearVelocity = v
	h.AssemblyAngularVelocity = Feel.spin(heldKind, rng)
	remote:FireServer("throw", h.CFrame, look, own)
	-- What it may meet on its way: the whole panes about, and the truck's box if it's loot.
	local panes: { BasePart } = {}
	for _, pane in CollectionService:GetTagged(WINDOW_TAG) do
		if pane:IsA("BasePart") and (pane.Position - h.Position).Magnitude <= F.Panes and wholePane(pane) then
			table.insert(panes, pane)
		end
	end
	local paneParams: RaycastParams? = nil
	if #panes > 0 then
		paneParams = RaycastParams.new()
		paneParams.FilterType = Enum.RaycastFilterType.Include
		paneParams.FilterDescendantsInstances = panes
	end
	local zone: Instance? = nil
	if Truck.PHYSICAL and obj:IsA("Model") and CollectionService:HasTag(obj, LOOT_TAG) then
		local truck = CollectionService:GetTagged(TRUCK_TAG)[1]
		zone = truck and truck:FindFirstChild("LoadZone", true)
	end
	flying[obj] = {
		obj = obj,
		h = h,
		kind = heldKind,
		t0 = os.clock(),
		lastPos = h.Position,
		lastVel = v,
		speed = v.Magnitude,
		lob = Feel.LOB,
		swept = 0,
		hits = 0,
		panes = panes,
		paneParams = paneParams,
		zone = if zone and zone:IsA("BasePart") then zone else nil,
	}
	sound("Swing", h.Position, { Volume = 0.35, PlaybackSpeed = if heldKind == "L" then 0.75 else 1 })
	return true
end

-- The first whole pane in `f`'s way this frame, a little ahead too (the server's sweep).
local function paneAhead(f: Flight, pos: Vector3, vel: Vector3): BasePart?
	local q = f.paneParams
	if not q then
		return nil
	end
	local ahead = if vel.Magnitude > 0.1 then vel.Unit * math.min(vel.Magnitude / Feel.Air.Ahead, 3) else Vector3.zero
	local d = pos + ahead - f.lastPos
	if d.Magnitude < 0.05 then
		return nil
	end
	local hit = workspace:Raycast(f.lastPos, d, q)
	local pane = hit and hit.Instance
	if not pane or not pane:IsA("BasePart") or not wholePane(pane) then
		return nil
	end
	-- (once: it's out of this flight's way from here)
	local i = table.find(f.panes, pane)
	if i then
		table.remove(f.panes, i)
		q.FilterDescendantsInstances = f.panes
	end
	return pane
end

-- Loot flying in the truck's box (server Career/TruckLoad.entering, by Shared.CareerTruck's
-- numbers: change both together): no faster than Load.EnterMax as it comes in, the first thing it
-- strikes in there takes most of its pace, and never faster than Load.BoxMax. So it stays in.
local function entering(f: Flight, h: BasePart, now: number)
	local L = Truck.Load
	local vel = h.AssemblyLinearVelocity
	local b = f.box
	if not b or now - b.t > 0.3 then
		b = { t = now, vel = vel, struck = false }
		f.box = b
		if vel.Magnitude > L.EnterMax then
			vel = vel.Unit * L.EnterMax
			h.AssemblyLinearVelocity = vel
		end
	elseif not b.struck then
		local change = vel - b.vel + Vector3.new(0, workspace.Gravity * (now - b.t), 0)
		if change.Magnitude > L.Hit and change:Dot(b.vel) < 0 then
			b.struck = true
			vel = Vector3.new(vel.X * L.Keep, if vel.Y > 0 then vel.Y * L.Hop else vel.Y, vel.Z * L.Keep)
			h.AssemblyLinearVelocity = vel
			h.AssemblyAngularVelocity *= L.Roll
		end
	end
	if vel.Magnitude > L.BoxMax then
		vel = vel.Unit * L.BoxMax
		h.AssemblyLinearVelocity = vel
	end
	b.t, b.vel = now, vel
end

-- Is `pos` in the truck's cargo box (server Career/Storage's inside)?
local function inZone(zone: BasePart, pos: Vector3): boolean
	local p = zone.CFrame:PointToObjectSpace(pos)
	local half = zone.Size / 2 + Vector3.new(0.5, 0.5, 0.5)
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

-- Every frame after the physics: each thing this machine threw, till it's anchored where it
-- lies (the server does that) or the server has it back. What server Career/Handling's step does
-- with one in the air, in its order, by the same numbers (Feel.Air, Feel.Lob).
local function fly(dt: number)
	if next(flying) == nil or dt <= 0 then
		return
	end
	local A = Feel.Air
	local now = os.clock()
	for obj, f in flying do
		local h = f.h
		if not obj.Parent or not h.Parent or h.Anchored or now - f.t0 > Feel.Fly.Max + 1 then
			flying[obj] = nil
			continue
		end
		local pos, vel = h.Position, h.AssemblyLinearVelocity
		local speed = vel.Magnitude
		local pane = if f.speed >= A.Break then paneAhead(f, pos, vel) else nil
		if pane then
			-- (through the glass, not off it: out of its way here at once. The server breaks it
			-- when it sees the thing go through; if it doesn't, the glass is back.)
			local was = pane.CanCollide
			pane.CanCollide = false
			task.delay(Feel.Fly.Glass, function()
				if pane.Parent and not pane:GetAttribute("Broken") then
					pane.CanCollide = was
				end
			end)
			vel = f.lastVel * A.Through
			speed = vel.Magnitude
			h.AssemblyLinearVelocity = vel
			f.swept = now
		elseif
			now - f.t0 > A.Wait
			and f.hits < A.Hits
			and (f.speed - speed > A.Drop or (f.lob and now - f.swept > 0.2 and Feel.struck(f.lastVel, vel, dt)))
		then
			-- It hit something: the thud here at once; the server makes it for everyone else, and
			-- its noise ("struck").
			f.hits += 1
			local loud = math.clamp(f.speed / 60, 0.3, 1)
			if f.kind == "Rock" then
				sound("CareerRockHit", pos, { Volume = 0.8 * loud, PlaybackSpeed = rng:NextNumber(0.9, 1.1) })
			else
				sound("CareerThud", pos, { Volume = 0.7 * loud, PlaybackSpeed = if f.kind == "L" then 0.8 else 1 })
			end
			if remote then
				remote:FireServer("struck", obj, pos)
			end
			if f.lob then
				-- (a lob comes down and stays: most of its pace is gone into what it struck)
				f.lob = false
				vel = Feel.land(vel)
				speed = vel.Magnitude
				h.AssemblyLinearVelocity = vel
				h.AssemblyAngularVelocity *= Feel.Lob.Roll
			end
		end
		f.speed = speed
		f.lastVel = vel
		local zone = f.zone
		if zone and zone.Parent and gs:GetAttribute("CareerPhase") == "Heist" and inZone(zone, pos) then
			entering(f, h, now)
		end
		f.lastPos = pos
	end
end

function Carry.throw()
	local obj = held
	local cam = workspace.CurrentCamera
	if not obj or not cam then
		return
	end
	local h = handleOf(obj)
	local look = cam.CFrame.LookVector
	stopHolding()
	if Feel.SMOOTH and h and launch(obj, h, look) then
		return -- (it's on its way on this screen, and the server's been told)
	end
	if remote then
		remote:FireServer("throw", h and h.CFrame, look)
	end
end

local function requestHold(obj: Instance)
	if not remote then
		return
	end
	pending = obj
	pendingT = os.clock()
	remote:FireServer("hold", obj)
end

function Carry.isHolding(): boolean
	return held ~= nil
end

-- The grenade's aim (Career/Throw): the press is its own when it isn't Carry's.
local throwMod: any = nil
local function throwModule(): any
	if throwMod == nil then
		local mod = script.Parent:FindFirstChild("Throw")
		local ok, m = pcall(function()
			return if mod then require(mod) :: any else false
		end)
		throwMod = if ok and typeof(m) == "table" then m else false
	end
	return throwMod
end

local function throwIntercept(repeated: boolean): boolean
	local mod = throwModule()
	if mod and typeof(mod.intercept) == "function" then
		local ok, res = pcall(mod.intercept, repeated)
		return ok and res == true
	end
	return false
end

-- The arc (Feel.ARC) --------------------------------------------------------------------------------

-- (Feel.path's: a whole pane it's fast enough to break, it goes through, slower, as the real one
-- does. The rest of the line looks past that pane: the filter's set afresh the next frame.)
local function arcThrough(part: BasePart, speed: number): number?
	if speed >= Feel.Air.Break and CollectionService:HasTag(part, WINDOW_TAG) and wholePane(part) then
		arcDirty = true
		return Feel.Air.Through
	end
	return nil
end

-- Where what you hold would go, thrown now along `look` with you moving at `own`: its middle's
-- path up to the first thing it'd touch (into arcPath), then where the ring goes on that and
-- which way that faces (nil: nothing within Arc.Time). The throw's own numbers: Feel.velocity,
-- the world's gravity, and through a whole pane as the real one goes (Feel.path).
local function trace(h: BasePart, look: Vector3, own: Vector3): (Vector3?, Vector3?)
	if arcDirty then
		arcDirty = false
		arcParams.FilterDescendantsInstances = arcSkip
	end
	table.clear(arcPath)
	local vel = Feel.velocity(heldKind, look, own)
	local mid, hit = Feel.path(h.Position, h.CFrame.Rotation, h.Size, vel, arcParams, arcThrough, arcPath)
	if not hit then
		return nil, nil
	end
	-- (the ring under its middle, on what it touches: a box touches with a corner, off to one side)
	return mid - hit.Normal * (mid - hit.Position):Dot(hit.Normal), hit.Normal
end

local function arcOff()
	if arcOn then
		arcOn = false
		local mod = throwModule()
		if mod and typeof(mod.lineOff) == "function" then
			mod.lineOff()
		end
	end
end

-- Each frame, after the camera: the line for what's in your hands. Nothing held (hands empty,
-- down, seated: steer has let go of it by now), no line.
local function arc()
	local obj = held
	local mod = if Feel.ARC and obj and not climbing then throwModule() else nil
	local h = if obj then handleOf(obj) else nil
	local cam = workspace.CurrentCamera
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not mod or typeof(mod.line) ~= "function" or not h or h.Anchored or not cam or not root then
		arcOff()
		return
	end
	local cost = arcCost
	local t0 = if cost then os.clock() else 0
	local at, normal = trace(h, cam.CFrame.LookVector, root.AssemblyLinearVelocity)
	if not Feel.ARC_RING then
		at, normal = nil, nil -- (the line alone: Shared.CareerCarry, where the owner's words are)
	end
	if mod.line(arcPath, at, normal, Feel.Arc.Faint) == true then
		arcOn = true
	else
		arcOff()
	end
	if cost then
		-- (`career flown probe`: the line's cost a frame, on the hint's gui every 120 frames)
		local ms = (os.clock() - t0) * 1000
		cost.n += 1
		cost.sum += ms
		cost.max = math.max(cost.max, ms)
		if cost.n >= 120 and hint and hint.Parent then
			hint.Parent:SetAttribute("ArcMs", cost.sum / cost.n)
			hint.Parent:SetAttribute("ArcMsMax", cost.max)
			hint.Parent:SetAttribute("ArcPoints", #arcPath)
			cost.n, cost.sum, cost.max = 0, 0, 0
		end
	end
end

-- Hotbar.addIntercept: the click is ours while holding or aiming at something holdable.
local function ownIntercept(repeated: boolean): boolean
	if not here() then
		return false
	end
	if climbing then
		return true
	end
	if repeated then
		return actedPress or held ~= nil -- (a held-down trigger never toggles it back and forth)
	end
	if held then
		if Feel.CLICK_DROPS then
			Carry.drop() -- (2026-12-15: the click sets it down; right-click throws, throwInput)
		else
			Carry.throw()
		end
		actedPress = true
		return true
	end
	if pending and os.clock() - pendingT < 0.6 then
		return true
	end
	if not alive() then
		return false
	end
	local target = aim()
	if target then
		requestHold(target)
		actedPress = true
		return true
	end
	return false
end

local function intercept(repeated: boolean): boolean
	if ownIntercept(repeated) then
		return true
	end
	return here() and throwIntercept(repeated)
end

-- Each frame: steer what you hold; what you're aiming at; the hint.
local function steer()
	local obj = held
	if not obj then
		return
	end
	if not obj.Parent or not alive() or climbing then
		if obj.Parent and not climbing then
			Carry.drop()
		else
			stopHolding()
		end
		return
	end
	local h = handleOf(obj)
	local ap = h and h:FindFirstChild("CareerHoldPos") :: AlignPosition?
	local ao = h and h:FindFirstChild("CareerHoldRot") :: AlignOrientation?
	local cam = workspace.CurrentCamera
	local hd = head()
	if not ap or not ao or not cam or not hd then
		return
	end
	local spec = HOLD[heldKind] or HOLD.Prop
	local camCF = cam.CFrame
	local origin = camCF.Position
	local look = camCF.LookVector
	if (origin - hd.Position).Magnitude > 2.5 then
		origin = hd.Position -- (third person: out in front of you, not the camera)
	end
	local want = origin + look * spec[1] + camCF.UpVector * spec[2]
	-- Short of walls (the thing itself doesn't collide while held).
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance, obj }
	params.RespectCanCollide = true
	local d = want - origin
	local hit = workspace:Raycast(origin, d.Unit * (d.Magnitude + heldRadius), params)
	if hit then
		local room = (hit.Position - origin).Magnitude - heldRadius
		want = origin + d.Unit * math.max(0.8, math.min(d.Magnitude, room))
	end
	ap.Position = want
	ao.CFrame = CFrame.Angles(0, yawOf(camCF) + relYaw, 0)
end

local function refreshHint()
	local label = hint
	if not label then
		return
	end
	local click = if touch() then "Use" else "Click"
	if held and os.clock() < fullUntil then
		label.Text = "Hands full"
	elseif held and Feel.CLICK_DROPS then
		label.Text = string.format(
			"%s · put down     %s · throw",
			if E_THROWS and not touch() then click .. " / E" else click,
			if touch() then "Throw" else "Right-click / R"
		)
	elseif held then
		label.Text = string.format(
			"%s · throw     %s · put down",
			if E_THROWS and not touch() then click .. " / E" else click,
			if touch() then "Put down" else "R"
		)
	elseif aimed and not canLift(aimed) then
		label.Text = "Too heavy to lift · Heavy lifting, at the base computer"
	elseif aimed then
		label.Text = click .. " · pick up"
	else
		label.Text = ""
	end
end

-- The nitrogen: flying into a whole pane fast enough, the glass is out of the way here at once
-- and the server's asked to break it (it checks what it saw of you; nothing comes of it otherwise
-- and the glass is back).
local function tonicSmash(dt: number)
	if not remote or climbing or not Shared.tonicActive(player) or not alive() then
		return
	end
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not c or not root then
		return
	end
	local v = root.AssemblyLinearVelocity
	local speed = v.Magnitude
	local need = Shared.Tonic.Smash
	if speed < need then
		return
	end
	local reach = speed * math.max(dt, 1 / 60) * 2 + 2.2
	smashParams.FilterDescendantsInstances = { c }
	for _, dy in SMASH_RAYS do
		local hit = workspace:Raycast(root.Position + Vector3.new(0, dy, 0), v.Unit * reach, smashParams)
		local pane = hit and hit.Instance
		if
			hit
			and pane
			and pane:IsA("BasePart")
			and not smashed[pane]
			and CollectionService:HasTag(pane, WINDOW_TAG)
			and not pane:GetAttribute("Broken")
			and -v:Dot(hit.Normal) >= need
		then
			smashed[pane] = true
			local was = pane.CanCollide
			pane.CanCollide = false
			remote:FireServer("smash", pane, v)
			task.delay(0.8, function()
				smashed[pane] = nil
				if pane.Parent and not pane:GetAttribute("Broken") then
					pane.CanCollide = was -- (the server didn't have it)
				end
			end)
			return
		end
	end
end

local wallWatch: () -> () -- (below, with the prompts)

local function frame(dt: number)
	if not here() then
		if held then
			stopHolding()
		end
		aimed = nil
		arcOff()
		refreshHint()
		return
	end
	steer()
	arc()
	tonicSmash(dt)
	wallT += dt
	if wallT >= WALL_EVERY then
		wallT = 0
		wallWatch()
	end
	aimed = if not held and not climbing and alive() then aim() else nil
	if pending and os.clock() - pendingT > 1 then
		pending = nil
	end
	refreshHint()
end

-- The server says who holds what (HeldBy); it can also put a thing in your hands itself (E on
-- something big, "Take out" of a full bag).
local function track(inst: Instance)
	inst:GetAttributeChangedSignal("HeldBy"):Connect(function()
		local by = inst:GetAttribute("HeldBy")
		if by ~= nil then
			flying[inst] = nil -- (someone has it: this machine isn't flying it any more)
		end
		if by == player.UserId then
			startHolding(inst)
		elseif held == inst then
			stopHolding()
		elseif pending == inst then
			pending = nil
		end
	end)
	if inst:GetAttribute("HeldBy") == player.UserId then
		startHolding(inst)
	end
end

-- Climbing -----------------------------------------------------------------------------------------

local function climb(from: CFrame, to: CFrame, dur: number)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	climbing = true
	if held then
		stopHolding()
	end
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - t0) / dur, 0, 1)
		local e = a * a * (3 - 2 * a)
		if not root.Parent then
			conn:Disconnect()
			climbing = false
			return
		end
		root.CFrame = from:Lerp(to, e) + Vector3.new(0, math.sin(a * math.pi) * 1.2, 0)
		root.AssemblyLinearVelocity = Vector3.zero
		if a >= 1 then
			conn:Disconnect()
			climbing = false
		end
	end)
end

-- Bag prompts --------------------------------------------------------------------------------------

local function bagCount(): number
	local raw = player:GetAttribute("Bag")
	if typeof(raw) ~= "string" or raw == "" then
		return 0
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(list) == "table" then #list else 0
end

local function fixPrompt(p: Instance)
	if not p:IsA("ProximityPrompt") then
		return
	end
	local n = bagCount()
	local base = p:GetAttribute("Base")
	if typeof(base) == "string" then
		p.ActionText = if n > 0 then string.format("%s (%d)", base, n) else base
	end
	p.Enabled = p:GetAttribute("On") == true and n > 0 and not handsOff()
end

local function fixPrompts()
	for _, p in CollectionService:GetTagged(PROMPT_TAG) do
		fixPrompt(p)
	end
end

-- Tool prompts -------------------------------------------------------------------------------------

local toolPrompts: { [ProximityPrompt]: boolean } = {}
local away: { [ProximityPrompt]: number } = {} -- a prompt an Over one stepped over → its own reach
local overBy: { [ProximityPrompt]: ProximityPrompt } = {}

-- You brought it tonight (A's gear: a tool or ability that's yours and not left at base, or a
-- consumable you've some of).
local function hasTool(id: any): boolean
	if typeof(id) ~= "string" or id == "" then
		return false
	end
	local f = Shared.has
	if typeof(f) == "function" then
		local ok, r = pcall(f, player, id)
		if ok then
			return r == true
		end
	end
	if player:GetAttribute("CareerKit_" .. id) == false then
		return false
	end
	if player:GetAttribute("CareerTool_" .. id) == true then
		return true
	end
	local n = player:GetAttribute("CareerCount_" .. id)
	return typeof(n) == "number" and n > 0
end

local function stepBack(p: ProximityPrompt)
	local reach = away[p]
	if reach ~= nil then
		away[p] = nil
		overBy[p] = nil
		if p.Parent then
			p.MaxActivationDistance = reach
		end
	end
end

-- Are you on the side a door guards (the server's Search.door: the door's own prompt carries
-- `Inside`, a world direction into what it guards, and `InsideAt`, a point on its line)? There the
-- latch opens it: no pick, no torch.
local function onInside(q: ProximityPrompt): boolean
	local inside, at = q:GetAttribute("Inside"), q:GetAttribute("InsideAt")
	if typeof(inside) ~= "Vector3" or typeof(at) ~= "Vector3" then
		return false
	end
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root:IsA("BasePart") and (root.Position - at):Dot(inside) > 0.6
end

local function fixTool(p: Instance)
	if not p:IsA("ProximityPrompt") then
		return
	end
	if not p.Parent then
		toolPrompts[p] = nil
		return
	end
	local on = here() and p:GetAttribute("On") == true
	local have = hasTool(p:GetAttribute("Tool"))
	if not have and p:GetAttribute("Tool") == "Blowtorch" then
		have = Shared.hotCuts(player) -- (a flame or a beam in your hands cuts as it does)
	end
	local need = p:GetAttribute("Need")
	local unless = p:GetAttribute("Unless")
	local show = on and (have or typeof(need) == "string") and not handsOff()
	if show and typeof(unless) == "string" and hasTool(unless) then
		show = false
	end
	local own = tonumber(p:GetAttribute("Hold"))
	local hold = own or p.HoldDuration
	-- (The lockpick's is your own: less with the Locksmith perk, none at its top, a press. Set
	-- here it's this screen's only, so the ring fills in your time; the server checks the same.)
	if own and p:GetAttribute("Tool") == "Lockpick" then
		hold = Shared.pickTime(player, own)
	end
	p.HoldDuration = if have then hold else 0
	-- Over: the part's other prompts step aside while this one's yours (and you're on your feet,
	-- not holding one of theirs' keys).
	local over = show and have and p:GetAttribute("Over") == true and Seated.vehicle(player.Character) == nil
	local siblings = {}
	if p.Parent then
		for _, q in p.Parent:GetChildren() do
			if q ~= p and q:IsA("ProximityPrompt") then
				table.insert(siblings, q)
				local needs = q:GetAttribute("Needs")
				if over and typeof(needs) == "string" and Config.has(player, needs) then
					over = false
					show = false -- (the key: the door's own prompt, at once)
				end
				if show and p:GetAttribute("Over") == true and onInside(q) then
					over = false
					show = false -- (inside what it guards: the latch, the door's own prompt)
				end
			end
		end
	end
	p.Enabled = show
	for _, q in siblings do
		-- (another Over prompt steps aside too, unless it's yours as well: then either will do)
		local mine = toolPrompts[q] and q:GetAttribute("Over") == true and hasTool(q:GetAttribute("Tool"))
		if over and not mine then
			if away[q] == nil then
				away[q] = q.MaxActivationDistance
				q.MaxActivationDistance = 0
			end
			overBy[q] = p
		elseif overBy[q] == p then
			stepBack(q)
		end
	end
end

local function fixTools()
	for p in toolPrompts do
		fixTool(p)
	end
	for q, by in overBy do
		if not by.Parent or not toolPrompts[by] then
			stepBack(q)
		end
	end
end

local function trackTool(p: Instance)
	if not p:IsA("ProximityPrompt") or toolPrompts[p] then
		return
	end
	toolPrompts[p] = true
	p.AttributeChanged:Connect(function()
		fixTool(p)
	end)
	p.AncestryChanged:Connect(function()
		if not p:IsDescendantOf(game) then
			toolPrompts[p] = nil
			fixTools()
		end
	end)
	fixTool(p)
end

-- Hands full -------------------------------------------------------------------------------------
-- (Both hands on something heavy: the loot's "Take" and the trunk's / truck's other prompts out of
-- reach here, their own reach back after. The bag and tool prompts: fixPrompt / fixTool.)

local stashed: { [ProximityPrompt]: number } = {}

local function stash(p: Instance?)
	if p and p:IsA("ProximityPrompt") and stashed[p] == nil and away[p] == nil then
		stashed[p] = walledOff[p] or p.MaxActivationDistance -- (behind a wall it's at 0 already)
		p.MaxActivationDistance = 0
	end
end

local function stashLoot(m: Instance)
	local h = m:IsA("Model") and m.PrimaryPart
	stash(h and h:FindFirstChild("TakePrompt"))
end

local function setStash(on: boolean)
	if not on then
		for p, reach in stashed do
			if p.Parent and walledOff[p] == nil then
				p.MaxActivationDistance = reach -- (one behind a wall stays out: wallWatch's)
			end
		end
		table.clear(stashed)
		return
	end
	for _, m in CollectionService:GetTagged(LOOT_TAG) do
		stashLoot(m)
	end
	for _, p in CollectionService:GetTagged(PROMPT_TAG) do
		for _, q in (p.Parent and p.Parent:GetChildren()) or {} do
			if q ~= p and q:GetAttribute("Base") ~= nil then
				stash(q) -- ("Take out", "Unload car")
			end
		end
	end
end

local function onHandsChanged()
	setStash(handsOff() and here())
	fixPrompts()
	fixTools()
end

-- Walls ------------------------------------------------------------------------------------------
-- Loot with a building between it and your head (Shared.walled: a wall, a floor, a shut door, a
-- whole pane; never furniture) has its "Take" out of reach on this screen: no "E" through the
-- side of a house. Through a broken pane or an open door it's yours to reach for. The server
-- refuses the same (Career/Loot's take, Career/Handling's grab). Seated, down or hidden nothing's
-- held back here: those are client/Reach's and the hands-full stash's, and they keep a prompt's
-- reach by what it reads at the time.

local function takeOf(m: Instance): ProximityPrompt?
	local h = m:IsA("Model") and m.PrimaryPart
	local p = h and h:FindFirstChild("TakePrompt")
	return if p and p:IsA("ProximityPrompt") then p else nil
end

local function wallOff(p: ProximityPrompt)
	if walledOff[p] == nil then
		walledOff[p] = stashed[p] or (if p.MaxActivationDistance > 0 then p.MaxActivationDistance else TAKE_REACH)
	end
	if p.MaxActivationDistance ~= 0 then
		p.MaxActivationDistance = 0 -- (and again if anything put it back meanwhile)
	end
end

local function wallOn(p: ProximityPrompt)
	local reach = walledOff[p]
	if reach ~= nil then
		walledOff[p] = nil
		if p.Parent and stashed[p] == nil then
			p.MaxActivationDistance = reach
		end
	end
end

function wallWatch()
	local hd = head()
	local c = player.Character
	if not hd or not c or not Shared.WallsStopHands or not alive() then
		for p in walledOff do
			wallOn(p)
		end
		return
	end
	local at = hd.Position
	for m in loots do
		local h = m:IsA("Model") and m.PrimaryPart
		local p = if h then takeOf(m) else nil
		if not h or not p then
			continue
		end
		local near = (h.Position - at).Magnitude <= WALL_RANGE and m:GetAttribute("HeldBy") == nil
		if near and Shared.walled(at, (m :: Model):GetBoundingBox().Position, { c, m }) then
			wallOff(p)
		else
			wallOn(p)
		end
	end
	for p in walledOff do
		if not p.Parent then
			walledOff[p] = nil
		end
	end
end

-- Init ---------------------------------------------------------------------------------------------

local function makeHint()
	local gui = Instance.new("ScreenGui")
	gui.Name = "CareerCarry"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 3
	local label = Instance.new("TextLabel")
	label.Name = "Hint"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0.5, 42) -- (under the aim dot and the stamina line)
	label.Size = UDim2.fromOffset(360, 18)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Gotham
	label.TextSize = 13
	label.TextColor3 = HINT_COLOR
	label.TextTransparency = 0.3
	label.TextStrokeTransparency = 0.85
	label.Text = ""
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	hint = label
end

function Carry.init(ctx: any)
	audio = ctx and ctx.Audio
	if ctx and ctx.Hotbar then
		ctx.Hotbar.addIntercept(intercept, 1) -- (first: holding, aiming at something, a throw)
		ctx.Hotbar.onHandsFull = function()
			fullUntil = os.clock() + FULL_HINT
		end
	end
	makeHint()
	for _, inst in CollectionService:GetTagged(HOLD_TAG) do
		track(inst)
	end
	CollectionService:GetInstanceAddedSignal(HOLD_TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(HOLD_TAG):Connect(function(inst)
		if held == inst then
			stopHolding()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if
			t == Enum.UserInputType.MouseButton1
			or t == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.ButtonR2
		then
			actedPress = false
		end
	end)
	-- Bag prompts.
	for _, p in CollectionService:GetTagged(PROMPT_TAG) do
		fixPrompt(p)
		p:GetAttributeChangedSignal("On"):Connect(function()
			fixPrompt(p)
		end)
	end
	CollectionService:GetInstanceAddedSignal(PROMPT_TAG):Connect(function(p)
		fixPrompt(p)
		p:GetAttributeChangedSignal("On"):Connect(function()
			fixPrompt(p)
		end)
	end)
	player:GetAttributeChangedSignal("Bag"):Connect(fixPrompts)
	-- Hands full (server Career/Handling's CarryingHeavy): prompts out of reach till they're free.
	player:GetAttributeChangedSignal("CarryingHeavy"):Connect(onHandsChanged)
	player:GetAttributeChangedSignal("Ragdoll"):Connect(onHandsChanged)
	player:GetAttributeChangedSignal("CareerDowned"):Connect(onHandsChanged)
	for _, m in CollectionService:GetTagged(LOOT_TAG) do
		loots[m] = true
	end
	CollectionService:GetInstanceAddedSignal(LOOT_TAG):Connect(function(m)
		loots[m] = true
		if handsOff() and here() then
			stashLoot(m)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(LOOT_TAG):Connect(function(m)
		loots[m] = nil
		local h = m:IsA("Model") and m.PrimaryPart
		local take = h and h:FindFirstChild("TakePrompt")
		if take and take:IsA("ProximityPrompt") then
			stashed[take] = nil
			walledOff[take] = nil
		end
	end)
	-- The loot "Take" on screen now: a click takes what it's on (aim, GRAB_ON_PROMPT).
	ProximityPromptService.PromptShown:Connect(function(p)
		if p.Name == "TakePrompt" then
			shownTake[p] = true
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(p)
		shownTake[p] = nil
	end)
	-- Tool prompts: what you brought, and where you sit.
	for _, p in CollectionService:GetTagged(TOOL_TAG) do
		trackTool(p)
	end
	CollectionService:GetInstanceAddedSignal(TOOL_TAG):Connect(trackTool)
	player.AttributeChanged:Connect(function(attr: string)
		if
			attr:sub(1, 11) == "CareerTool_"
			or attr:sub(1, 12) == "CareerCount_"
			or attr:sub(1, 10) == "CareerKit_"
			or attr == LOCKSMITH_ATTR
			or Config.Items[attr] ~= nil
		then
			fixTools()
		end
	end)
	gs:GetAttributeChangedSignal("Mode"):Connect(fixTools)
	task.spawn(function()
		-- (seated or not: an Over prompt only steps over the others on foot)
		while true do
			task.wait(0.5)
			if here() then
				fixTools()
			end
		end
	end)
	player.CharacterAdded:Connect(function()
		stopHolding()
		climbing = false
	end)
	RunService:BindToRenderStep("CareerCarry", Enum.RenderPriority.Camera.Value + 1, frame)
	RunService.Heartbeat:Connect(fly) -- (Feel.SMOOTH: what this machine threw, after each physics step)
	-- (a test's hand on the other buttons, the server's debug `career hotbarkey`: "rclick" is the
	-- right-click / R / L2, "ekey" is E while something's held. The click itself is its "use".)
	Net.Event.OnClientEvent:Connect(function(kind: string, a: any)
		if kind == "HotbarKey" and held and (a == "rclick" or a == "ekey") then
			(if a == "rclick" then throwInput else throwKey)(nil, Enum.UserInputState.Begin)
		end
	end)
	task.spawn(function()
		local r = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CareerCarry", math.huge) :: RemoteEvent
		remote = r
		r.OnClientEvent:Connect(function(what: any, a: any, b: any, c: any)
			if what == "climb" and typeof(a) == "CFrame" and typeof(b) == "CFrame" then
				climb(a, b, if typeof(c) == "number" then c else 0.7)
			elseif what == "dive" and typeof(a) == "CFrame" then
				-- (the tonic, through glass you broke: from where you are now on this screen)
				local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if me then
					climb(me.CFrame, a, if typeof(b) == "number" then b else 0.32)
				end
			elseif what == "took" then
				-- (Feel.SMOOTH: the server has the thing this machine threw, or wouldn't have
				-- that throw at all: it's the server's to move from here)
				if typeof(a) == "Instance" then
					flying[a] = nil
				else
					table.clear(flying)
				end
			elseif what == "smooth" then
				Feel.SMOOTH = a == true -- (the server's debug, `career flown on|off`)
			elseif what == "arc" then
				Feel.ARC = a == true -- (`career flown "arc on|off"`)
				see(held)
			elseif what == "probe" then
				arcCost = if a == true then { n = 0, sum = 0, max = 0 } else nil
			end
		end)
	end)
end

return Carry
