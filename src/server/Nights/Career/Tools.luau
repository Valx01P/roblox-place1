-- ModuleScript → Server.Nights.Career.Tools
-- The heist tools (docs/CAREER.md, phase 2, part C): what you bring from the board, and what it
-- opens. The gear itself is A's (attributes CareerTool_<Id> / CareerCount_<Id> / CareerKit_<Id>);
-- Storage.hasGear says whether you brought it tonight.
--
--   • Doors come in three grades: wood; "metal" (a steel or barred leaf that isn't a vault: the
--     police evidence room's); "vault" (Kind "Vault" / VaultDoor: the mansion's). Nothing gives
--     out their Key_Career* keys, so the tools are the way in. The cultists' cell (CareerCell,
--     M's) gets nothing.
--   • Lockpick (an ability, no slot): hold E 2 s on a locked door ("Pick the lock"), 4 s on a
--     metal one, never on a vault. Silent: no Noise, and in your own ears only a soft tick as each
--     pin sets and one low click as it gives (Tools.pickStart / pickStop / pickGave; a parked
--     car's lock, Career/Parked, sounds the same). The door's then unlocked; E opens it as usual.
--     The Locksmith perk (Shared.pickTime) shortens the hold for whoever has it: half at level 1,
--     none at level 2 (a press). The prompt's own hold stays 2 s / 4 s for everyone else: client
--     Career/Carry sets each player's on their own screen, and the check here goes by theirs.
--   • Blowtorch on a metal door: hold E 8 s ("Cut the lock", "You need a BLOWTORCH." without it),
--     Noise "Torch" 70 every second; a vault's 15 s and 90 (the mansion's guards come). The lock's
--     cut out and the door swings open. Sparks at the lock (model attr TorchAt, client Throw).
--   • Axe (the hotbar's CareerAxe): click. One blow takes a door off its hinges (an open doorway
--     till the morning), wood or steel, locked or not, open or shut: the axe never just opens one.
--     Only a vault's rings (AXE_BREAKS). The blow is Noise "Axe" (90). A car takes it as the bat's
--     (a locked parked one: the glass in, open, the alarm). As a weapon it's the bat, a beat
--     slower: creatures, the teacher (killable in Career) and police officers take 2; residents,
--     guests and guards are knocked out, never killed; a friend is knocked flat (only with
--     friendly fire on: server/Harm's NO_FRIENDLY_FIRE; off, nothing). Glass breaks (a
--     storefront's pane at the second blow: Handling.strikeWindow); a safe only rings. A mailbox
--     or a bin on a job takes it as the bat's (Career/Ram.blow: thrown, and heard). A blow that
--     meets none of those but plain building (a wall, a roof's edge, a fence, furniture), on a job,
--     knocks a bite out of it where the edge lands (2026-12-13; Career/Demolish, opts.bite: what's
--     within AXE_BITE_RADIUS, AXE_BITE_PARTS parts at the most, put back at 7 AM as all it
--     tears), Noise "Axe" (90) again: blow by blow a hole through a wall, and the house apart.
--   • Blowtorch: hold E 6 s on a safe ("Torch the safe"): sparks and a hard white flicker (client
--     Throw, from the safe's "Torching" attribute), a hiss, Noise "Torch" (40) every second. The
--     door swings open and its premium loot spills out in front (Loot.spawnPremium "safe").
--   • Window cutter: Handling's "Cut the glass" on every whole pane; Tools sets Handling.canCut.
--   • Crowbar: hold E 2.5 s on boards (the abandoned house's: models tagged "CareerBoards", attr
--     HouseId) to "Pry the boards": a creak, Noise "Pry" (60), and the planks drop to the floor.
--     The axe chops them too ("Chop the boards", hold E 4 s, or three swings, each taking planks
--     off), much louder (Noise "Axe" 110). A fireball or a fire bolt takes them off with the wall
--     (Tools.blowBoards, from Career/Demolish), and since 2026-12-14 so does a player's grenade,
--     rocket or plasma bomb (Career/Grenades' GRENADES_DEMOLISH). Panes behind boards stay shut
--     (Handling.setBoarded) until they're off.
--   • Safes: models tagged "CareerSafe" (attr HouseId) or in house.safes; PrimaryPart "Body", a
--     hinged part "Door", an optional "Interior" part the loot goes in. Tools.blowSafe (a
--     grenade, Rich / Mansion homes only) blows the door off instead.
--   Tool prompts are tagged "CareerToolPrompt" with attributes Tool (the gear id), Action, Hold,
--   On (usable now), Need (shown to those without the tool, with no hold: E says what it takes),
--   Unless (hidden from whoever has that other tool), Over (while it's yours, the other prompts on
--   its part step aside: the lockpick over the door's own "Open"). Client Carry applies them.
--   Doors, safes and boards opened by force or skill fire Tools.onForced(fn(what, model, house,
--   by, how)): what "door" | "safe" | "boards", how "pick" | "axe" | "torch" | "blast" | "pry".
--   Grenades open no door (a vault's neither).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Handling = require(script.Parent.Handling)
local Storage = require(script.Parent.Storage)
local Motion = require(ServerScriptService.Server.Motion)
local Harm = require(ServerScriptService.Server.Harm) -- (whose blow lands on a player: friendly fire)

local Tools = {}

local PROMPT_TAG = "CareerToolPrompt"
local SAFE_TAG = "CareerSafe"
local BOARDS_TAG = "CareerBoards"
local WINDOW_TAG = "CareerWindow"
local AXE_ITEM = "CareerAxe"
local PICK_TIME = 2 -- (4 till 2026-12-13: the lead wanted it half as long)
local PICK_METAL_TIME = 4 -- (a steel door's lock: slower; 8 till then)
local DOOR_TORCH_TIME = 8 -- the blowtorch through a steel door's lock
local VAULT_TORCH_TIME = 15 -- ...and a vault's
local DOOR_TORCH_NOISE = 70
local VAULT_TORCH_NOISE = 90 -- (the mansion's guards hear it)
local CELL_TAG = "CareerCell" -- (the cultists' cell: M's door, nothing of ours on it)
local TORCHABLE_TAG = "CareerTorchable" -- a door the blowtorch is at (client Throw's sparks)
local TORCH_TIME = 6
local PRY_TIME = 2.5
local CHOP_TIME = 4
-- The door grades one blow of the axe takes off the hinges (the owner's rule: it breaks a door
-- down, it never opens one). A vault's is the one it rings off: the torch's job, the mansion's prize.
local AXE_BREAKS = { wood = true, metal = true, vault = false }
local AXE_CAR = 12 -- hp off a car a blow (the bat's: Shared Vehicles.Wreck.Bat)
local DEBUG_DOOR_GAP = 5 -- studs back from a door `career door` stands you (inside the axe's reach)
local AXE_BOARD_HITS = 3
local AXE_COOLDOWN = 0.18 -- (Shared Items.CareerAxe.Cooldown, 0.3 a tap, less the network's slack: Config.serverGap)
local AXE_LAND = 0.16 -- seconds from the click to the blow landing
local AXE_RANGE = 7
local AXE_REACH = 8 -- the ray at doors, glass and safes, from the head
local AXE_DAMAGE = 2
local AXE_NOISE = 90
-- A blow on plain building (Career/Demolish, on a job): a bite out of it where the edge lands. No
-- budget but the swing's own pace (a blow every AXE_COOLDOWN at the most: under thirty parts a second).
local AXE_BITE_RADIUS = 3 -- studs round the edge
local AXE_BITE_PARTS = 5 -- parts a blow knocks out, at the most
local AXE_BITE_FORCE = 0.6 -- of a fireball's fling (about as hard as a door goes off its hinges)
local AXE_BITE_OFF = 0.3 -- studs off the face struck, your side of it: the pieces go in, away from you
local CHOP_NOISE = 110
local PRY_NOISE = 60
local TORCH_NOISE = 40
local QUIET = Color3.fromRGB(220, 212, 196)

type Door = {
	house: any?,
	model: Instance,
	state: any, -- Search.door's
	leaf: BasePart,
	hits: number,
	broken: boolean,
	grade: string, -- "wood" | "metal" | "vault" (see the header)
	saved: { [BasePart]: { any } }?,
	debris: Instance?,
	pick: ProximityPrompt,
	torch: ProximityPrompt?, -- (metal and vault doors: the blowtorch cuts the lock out)
	torchTime: number,
	torchers: { [Player]: number },
}
type Safe = {
	model: Model,
	body: BasePart,
	door: PVInstance?,
	house: any?,
	opened: boolean,
	prompt: ProximityPrompt,
	hinge: Motion.Hinge?,
	openAngle: number,
	saved: { [BasePart]: { any } }?,
	debris: Instance?,
	torchers: { [Player]: number },
}
type Boards = {
	model: Instance,
	house: any?,
	parts: { BasePart },
	open: boolean,
	hits: number,
	saved: { [BasePart]: { any } },
	joints: { Instance },
	gone: { [BasePart]: boolean }, -- (planks an axe has knocked off already: axeBoards)
	cf: CFrame, -- (its box as nailed up: boardsAlong)
	size: Vector3,
	panes: { BasePart },
	pry: ProximityPrompt,
	chop: ProximityPrompt,
}

local Game: any = nil
local out: any = nil
local root: Instance? = nil
local rng = Random.new()
local gs = Net.gameState()
local doors: { Door } = {}
local doorByPart: { [BasePart]: Door } = {}
local safes: { [Model]: Safe } = {}
local boards: { [Instance]: Boards } = {}
local houseById: { [string]: any } = {}
local holdStart: { [Player]: number } = {}
local chopping: { [Player]: number } = {} -- (an axe on boards, held: when it began)
local lastSwing: { [Player]: number } = {}
local lastLine: { [Player]: { [string]: number } } = {}
local forcedFns: { (string, Instance, any?, Player?, string) -> () } = {}
local inited = false

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function notify(player: Player, text: string, key: string?, gap: number?)
	if key then
		local seen = lastLine[player]
		if not seen then
			seen = {}
			lastLine[player] = seen
		end
		local t = os.clock()
		if t - (seen[key] or -math.huge) < (gap or 4) then
			return
		end
		seen[key] = t
	end
	Net.Event:FireClient(player, "Notify", text, QUIET)
end

local function sfx(name: string, at: Vector3 | Instance, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function noise(at: Vector3, radius: number, kind: string, by: Player?)
	if Game and Game.Noise then
		Game.Noise.emit(at, radius, kind, by)
	end
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function headOf(player: Player): BasePart?
	local c = player.Character
	return c and (c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")) :: BasePart?
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- On your feet, in the heist, not hiding, hands free (not both on something heavy: Handling's
-- CarryingHeavy), and (seated) only what's in your car: nothing here.
local function canUse(player: Player, inst: Instance): boolean
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return heist()
		and player:GetAttribute("Status") == "Alive"
		and h ~= nil
		and h.Health > 0
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("Ragdoll")
		and not player:GetAttribute("CareerDowned")
		and not player:GetAttribute("CarryingHeavy")
		and Seated.canReach(c, inst)
end

local function near(player: Player, pos: Vector3, within: number): boolean
	local r = rootOf(player)
	return r ~= nil and (r.Position - pos).Magnitude <= within
end

-- The hold really lasted (the prompt's HoldBegan, this player's latest). A hold of no seconds (the
-- lockpick's, with the Locksmith perk at its top) is a press: there was nothing to last.
local function held(player: Player, seconds: number): boolean
	local t0 = holdStart[player]
	holdStart[player] = nil
	if seconds <= 0 then
		return true
	end
	return t0 ~= nil and os.clock() - t0 >= seconds * 0.8
end

-- The axe is in their hands (a door's prompts are then its blow, never the pick: addDoor).
local function axeInHand(player: Player): boolean
	local Items = Game and Game.Items
	return Items ~= nil and Items.equipped(player) == AXE_ITEM
end

-- A lock being worked with the pick (a door's: addDoor; a parked car's: Career/Parked), in the
-- picker's own ears only, as ever (picking is silent to everything else): a soft tick as each pin
-- sets, a beat apart, till the hold ends, then one low click as the cylinder turns. Both are
-- "Click", the flashlight's switch: 0.4 s, small and dry. (Till 2026-12-13 it was CareerPick, a
-- ratchet's one-second burst looped fast, and at the end "Unlock": 1.9 s of a key pushed into a
-- lock, the bolt and the keys' jingle. The owner: "when i unlock a door it sounds so violent".)
local PICK_TICK_GAP = { 0.4, 0.65 } -- seconds from one tick to the next
local picking: { [Player]: number } = {} -- (whose ticks are going: when that hold began)

-- `seconds`: the hold (the ticks stop by themselves just past it, should its end never come).
-- `pitch`: the ticks' PlaybackSpeed, 1.9 unless given (lower: a heavier lock).
function Tools.pickStart(player: Player, at: Vector3, seconds: number, pitch: number?)
	local t0 = os.clock()
	picking[player] = t0
	task.spawn(function()
		task.wait(0.15)
		while picking[player] == t0 and player.Parent and os.clock() - t0 < seconds + 0.5 do
			Net.Event:FireClient(player, "Sfx", "Click", at, {
				Volume = rng:NextNumber(0.12, 0.17),
				PlaybackSpeed = (pitch or 1.9) + rng:NextNumber(-0.2, 0.2),
				RollOffMaxDistance = 20,
			})
			task.wait(rng:NextNumber(PICK_TICK_GAP[1], PICK_TICK_GAP[2]))
		end
		if picking[player] == t0 then
			picking[player] = nil
		end
	end)
end

function Tools.pickStop(player: Player)
	picking[player] = nil
end

-- It gives: the ticks stop, and the one low click.
function Tools.pickGave(player: Player, at: Vector3)
	picking[player] = nil
	Net.Event:FireClient(player, "Sfx", "Click", at, { Volume = 0.22, PlaybackSpeed = 0.7, RollOffMaxDistance = 20 })
end

local function forced(what: string, model: Instance, house: any?, by: Player?, how: string)
	for _, fn in forcedFns do
		task.spawn(fn, what, model, house, by, how)
	end
end

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function debrisFolder(): Folder
	local parent = root or workspace
	local f = parent:FindFirstChild("CareerDebris")
	if not f then
		f = Instance.new("Folder")
		f.Name = "CareerDebris"
		f.Parent = parent
	end
	return f :: Folder
end

local function partsOf(inst: Instance): { BasePart }
	if inst:IsA("BasePart") then
		return { inst }
	end
	local list = {}
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function boxOf(inst: Instance): (CFrame, Vector3)
	if inst:IsA("Model") then
		return inst:GetBoundingBox()
	end
	local p = inst :: BasePart
	return p.CFrame, p.Size
end

-- See-through and out of the way (a door blown off, a safe door gone): saved for the morning.
local function hide(parts: { BasePart }): { [BasePart]: { any } }
	local saved = {}
	for _, p in parts do
		saved[p] = { p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch }
		p.Transparency = 1
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
	end
	return saved
end

local function unhide(saved: { [BasePart]: { any } }?)
	for p, v in saved or {} do
		if p.Parent then
			p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch = v[1], v[2], v[3], v[4]
		end
	end
end

-- A loose copy of `inst` flung along `vel` (a door off its hinges): one rigid piece, no prompts or
-- scripts, settled (anchored) where it lands after a few seconds. Gone at the morning's reset.
local function fling(inst: Instance, vel: Vector3, spin: Vector3): Instance?
	local copy = inst:Clone()
	-- (just wood now: nothing indexes it as a door, a safe or a prompt)
	for _, x in copy:GetDescendants() do
		for _, tag in CollectionService:GetTags(x) do
			CollectionService:RemoveTag(x, tag)
		end
	end
	for _, tag in CollectionService:GetTags(copy) do
		CollectionService:RemoveTag(copy, tag)
	end
	for _, d in copy:GetDescendants() do
		if
			d:IsA("ProximityPrompt")
			or d:IsA("LuaSourceContainer")
			or d:IsA("JointInstance")
			or d:IsA("Constraint")
			or d:IsA("ParticleEmitter")
			or d:IsA("Light")
		then
			d:Destroy()
		end
	end
	local parts = partsOf(copy)
	local main: BasePart? = nil
	for _, p in parts do
		if not main or p.Size.Magnitude > main.Size.Magnitude then
			main = p
		end
	end
	if not main then
		copy:Destroy()
		return nil
	end
	for _, p in parts do
		p.Anchored = false
		p.CanQuery = false
		p.CanTouch = false
		p.CanCollide = p == main
		if p ~= main then
			p.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = main
			w.Part1 = p
			w.Parent = p
		end
	end
	copy.Parent = debrisFolder()
	pcall(function()
		main:SetNetworkOwner(nil)
	end)
	main.AssemblyLinearVelocity = vel
	main.AssemblyAngularVelocity = spin
	task.delay(5, function()
		if main.Parent then
			for _, p in parts do
				if p.Parent then
					p.Anchored = true
				end
			end
		end
	end)
	return copy
end

-- A door smashed apart (the axe, a blast), not pushed through whole: the leaf splits into loose
-- planks (shards, if it's glass), each panel, rail and handle is its own piece, and a ragged stub
-- stays on the hinge side. Every piece goes its own way into the room, away from the blow at `at`
-- (the nearest go hardest), and after a few seconds lies where it fell: anchored, and nothing you
-- can trip on or a path has to go round. One container, so the morning's reset takes it whole.
-- Nil for a leaf that isn't a plain block (the caller flings it in one piece).
local SHATTER_SETTLE = 5
local SHATTER_MAX = 26 -- (pieces a door, the stub's not counted)
local function shatter(model: Instance, leaf: BasePart, away: Vector3, at: Vector3): Instance?
	if not leaf:IsA("Part") or leaf.Shape ~= Enum.PartType.Block then
		return nil
	end
	local cf, size = leaf.CFrame, leaf.Size
	local axes = { cf.RightVector, cf.UpVector, cf.LookVector }
	local dims = { size.X, size.Y, size.Z }
	-- Which of the leaf's own axes is its height, its width and its thickness.
	local hi = 1
	for i = 2, 3 do
		if math.abs(axes[i].Y) > math.abs(axes[hi].Y) then
			hi = i
		end
	end
	local a, b = hi % 3 + 1, (hi + 1) % 3 + 1
	local wi, ti = a, b
	if dims[a] < dims[b] then
		wi, ti = b, a
	end
	local W, H, T = dims[wi], dims[hi], dims[ti]
	if W < 1 or H < 2 then
		return nil
	end
	local function vec(w: number, h: number, t: number): Vector3
		local v = { 0, 0, 0 }
		v[wi], v[hi], v[ti] = w, h, t
		return Vector3.new(v[1], v[2], v[3])
	end

	local box = Instance.new("Model")
	box.Name = "DoorWreck"
	local loose: { BasePart } = {}
	local function dress(p: BasePart, anchored: boolean)
		p.Anchored = anchored
		p.CanCollide = not anchored
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = false
		p.Parent = box
		if not anchored then
			table.insert(loose, p)
		end
	end
	-- A slab of the leaf: `w0..w1` across, `h0..h1` up (both from its middle).
	local function slab(w0: number, w1: number, h0: number, h1: number, anchored: boolean)
		local p = Instance.new("Part")
		p.Name = if anchored then "Stub" else "Plank"
		p.Material = leaf.Material
		p.Color = leaf.Color
		p.Transparency = leaf.Transparency
		p.Reflectance = leaf.Reflectance
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CastShadow = (w1 - w0) * (h1 - h0) > 2
		p.Size = vec(w1 - w0, h1 - h0, T)
		p.CFrame = cf * CFrame.new(vec((w0 + w1) / 2, (h0 + h1) / 2, 0))
		dress(p, anchored)
	end

	-- The hinge side: the far one from the handle (a guess when it has none).
	local hinge = if rng:NextNumber() < 0.5 then -1 else 1
	local others: { BasePart } = {}
	for _, p in partsOf(model) do
		if p ~= leaf and p.Transparency < 1 then
			table.insert(others, p)
			local rel = cf:PointToObjectSpace(p.Position)
			local across = (if wi == 1 then rel.X elseif wi == 2 then rel.Y else rel.Z)
			if math.max(p.Size.X, p.Size.Y, p.Size.Z) < 0.8 and math.abs(across) > W * 0.25 then
				hinge = if across > 0 then -1 else 1
			end
		end
	end

	-- What's left on the hinges: a few ragged lengths of the edge, not all the way up.
	local glass = leaf.Material == Enum.Material.Glass
	local stub = if glass then 0 else math.min(0.55, W * 0.14)
	if stub > 0 then
		local y = -H / 2
		while y < H / 2 - 0.2 do
			local len = math.min(H / 2 - y, rng:NextNumber(0.9, 2.2))
			if rng:NextNumber() < 0.72 then
				local w = stub * rng:NextNumber(0.4, 1)
				if hinge > 0 then
					slab(W / 2 - w, W / 2, y, y + len, true)
				else
					slab(-W / 2, -W / 2 + w, y, y + len, true)
				end
			end
			y += len
		end
	end

	-- The rest of it: three to five planks across (a pane: squares), each broken in two or three
	-- lengths (a pane's: three or four): never fewer than six pieces of a door.
	local w0, w1 = -W / 2, W / 2
	if hinge > 0 then
		w1 -= stub
	else
		w0 += stub
	end
	local span = w1 - w0
	local n = math.clamp(math.floor(span / (if glass then 0.95 else 1.05) + 0.5), 3, 5)
	local edges = { w0 }
	for i = 1, n - 1 do
		edges[i + 1] = w0 + span * (i + rng:NextNumber(-0.22, 0.22)) / n
	end
	edges[n + 1] = w1
	for i = 1, n do
		local cuts = if glass then rng:NextInteger(2, 3) else rng:NextInteger(1, 2)
		local hs = { -H / 2 }
		for c = 1, cuts do
			hs[c + 1] = -H / 2 + H * (c + rng:NextNumber(-0.3, 0.3)) / (cuts + 1)
		end
		hs[cuts + 2] = H / 2
		for c = 1, cuts + 1 do
			if #loose < SHATTER_MAX then
				slab(edges[i], edges[i + 1], hs[c], hs[c + 1], false)
			end
		end
	end

	-- Its panels, rails, plates and handles: each its own piece (a long one snaps in two).
	for _, p in others do
		if #loose >= SHATTER_MAX then
			break
		end
		local longest = math.max(p.Size.X, p.Size.Y, p.Size.Z)
		if p:IsA("Part") and p.Shape == Enum.PartType.Block and longest > 3 then
			local k = if p.Size.X == longest then 1 elseif p.Size.Y == longest then 2 else 3
			local at0 = rng:NextNumber(0.35, 0.65)
			for half = 1, 2 do
				local c = p:Clone()
				c:ClearAllChildren()
				local len = longest * (if half == 1 then at0 else 1 - at0)
				local mid = if half == 1 then -longest / 2 + len / 2 else longest / 2 - len / 2
				local sz = { p.Size.X, p.Size.Y, p.Size.Z }
				local off = { 0, 0, 0 }
				sz[k], off[k] = len, mid
				c.Size = Vector3.new(sz[1], sz[2], sz[3])
				c.CFrame = p.CFrame * CFrame.new(off[1], off[2], off[3])
				dress(c, false)
			end
		else
			local c = p:Clone()
			for _, d in c:GetDescendants() do
				if not (d:IsA("DataModelMesh") or d:IsA("SurfaceAppearance") or d:IsA("Decal")) then
					d:Destroy()
				end
			end
			dress(c, false)
		end
	end
	for _, p in box:GetDescendants() do
		for _, tag in CollectionService:GetTags(p) do
			CollectionService:RemoveTag(p, tag)
		end
	end

	box.Parent = debrisFolder()
	local across = axes[wi]
	for _, p in loose do
		pcall(function()
			p:SetNetworkOwner(nil)
		end)
		local off = p.Position - at
		local push = 1.3 - math.clamp(off.Magnitude / H, 0, 0.7)
		local burst = off - away * off:Dot(away)
		burst = if burst.Magnitude > 0.05 then burst.Unit else Vector3.zero
		p.AssemblyLinearVelocity = away * rng:NextNumber(20, 38) * push
			+ burst * rng:NextNumber(3, 11)
			+ across * rng:NextNumber(-5, 5)
			+ Vector3.new(0, rng:NextNumber(5, 15), 0)
		p.AssemblyAngularVelocity =
			Vector3.new(rng:NextNumber(-12, 12), rng:NextNumber(-12, 12), rng:NextNumber(-12, 12))
	end
	task.delay(SHATTER_SETTLE, function()
		if not box.Parent then
			return
		end
		for _, p in loose do
			if p.Parent then
				p.Anchored = true
				p.CanCollide = false
			end
		end
	end)
	return box
end

-- Splinters off a hit (wood) or a few sparks (metal): small loose bits, gone in a few seconds.
local function chips(at: Vector3, away: Vector3, color: Color3, material: Enum.Material, n: number)
	for _ = 1, n do
		local c = Instance.new("Part")
		c.Name = "Chip"
		c.Size = Vector3.new(rng:NextNumber(0.1, 0.3), rng:NextNumber(0.05, 0.12), rng:NextNumber(0.2, 0.5))
		c.CFrame = CFrame.new(at) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), 0)
		c.Color = color
		c.Material = material
		c.CanCollide = true
		c.CanQuery = false
		c.CanTouch = false
		c.CastShadow = false
		c.Parent = workspace
		c.AssemblyLinearVelocity = away * rng:NextNumber(6, 14)
			+ Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(2, 8), rng:NextNumber(-4, 4))
		game:GetService("Debris"):AddItem(c, rng:NextNumber(3, 5))
	end
end

-- A tool prompt (see the header): `opts` = { action, object, hold, tool, need?, unless?, over? }.
-- The blowtorch, or a flame or a beam in their hands (Shared.hotCuts).
local function canTorch(player: Player): boolean
	return Storage.hasGear(player, "Blowtorch") or Shared.hotCuts(player)
end

local function toolPrompt(parent: Instance, opts: { [string]: any }): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = opts.tool .. "Prompt"
	p.ActionText = opts.action
	p.ObjectText = opts.object or ""
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = opts.hold
	p.MaxActivationDistance = opts.reach or 7
	p.RequiresLineOfSight = false
	p:SetAttribute("Tool", opts.tool)
	p:SetAttribute("Action", opts.action)
	p:SetAttribute("Hold", opts.hold)
	p:SetAttribute("On", true)
	if opts.need then
		p:SetAttribute("Need", opts.need)
	end
	if opts.unless then
		p:SetAttribute("Unless", opts.unless)
	end
	if opts.over then
		p:SetAttribute("Over", true)
	end
	p.Parent = parent
	CollectionService:AddTag(p, PROMPT_TAG)
	p.PromptButtonHoldBegan:Connect(function(player)
		holdStart[player] = os.clock()
	end)
	return p
end

-- An attachment at `inst`'s middle, on its biggest part (a prompt's place on a model).
local function middleOf(inst: Instance, name: string): Attachment?
	local parts = partsOf(inst)
	local main: BasePart? = nil
	for _, p in parts do
		if not main or p.Size.Magnitude > main.Size.Magnitude then
			main = p
		end
	end
	if not main then
		return nil
	end
	local cf = boxOf(inst)
	local att = Instance.new("Attachment")
	att.Name = name
	att.Parent = main
	att.WorldPosition = cf.Position -- (after the parent: unparented, it's taken as a local offset)
	return att
end

-- Doors (Search.door, the houses') -----------------------------------------------------------------

local function doorRestore(e: Door)
	unhide(e.saved)
	e.saved = nil
	if e.debris then
		e.debris:Destroy()
		e.debris = nil
	end
	e.broken = false
	e.hits = 0
	e.model:SetAttribute("Forced", nil)
	e.model:SetAttribute("Picked", nil)
	local p = e.state.prompt
	if p and p:IsA("ProximityPrompt") then
		p.Enabled = true
	end
end

local function doorUnlock(e: Door)
	local state = e.state
	if typeof(state.unlock) == "function" then
		state.unlock()
	else
		state.locked = false
		local p = state.prompt
		if p then
			p:SetAttribute("Needs", nil)
		end
	end
end

-- Smashed in: the door comes apart and its pieces fly into the room, away from whoever swung (the
-- blow landed at `at`), and the gap's open. (A leaf that can't be cut up goes in one piece.)
local function breakOff(e: Door, by: Player?, from: Vector3, at: Vector3?)
	if e.broken then
		return
	end
	e.broken = true
	doorUnlock(e)
	e.state.open = true
	local p = e.state.prompt
	if p and p:IsA("ProximityPrompt") then
		p.Enabled = false
	end
	local away = flat(e.leaf.Position - from)
	away = if away.Magnitude > 0.1 then away.Unit else e.leaf.CFrame.LookVector
	local lp = e.leaf.Position
	local blow = at or Vector3.new(lp.X, math.clamp(from.Y + 1, lp.Y - 2.5, lp.Y + 2.5), lp.Z)
	e.debris = shatter(e.model, e.leaf, away, blow)
		or fling(
			e.model,
			away * rng:NextNumber(24, 32) + Vector3.new(0, rng:NextNumber(6, 10), 0),
			Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-5, 5), rng:NextNumber(-3, 3))
		)
	e.saved = hide(partsOf(e.model))
	chips(
		blow,
		away,
		e.leaf.Color,
		if e.leaf.Material == Enum.Material.Glass then Enum.Material.Glass else e.leaf.Material,
		8
	)
	if e.leaf.Material == Enum.Material.Glass then
		sfx("CareerGlass" .. rng:NextInteger(1, 3), lp, { Volume = 1, RollOffMaxDistance = 200 })
	end
	e.model:SetAttribute("Forced", "axe")
	sfx("CareerDoorBreak", e.leaf.Position, { Volume = 1.3, RollOffMaxDistance = 260 })
	forced("door", e.model, e.house, by, "axe")
end

-- The axe into a door: true if it was one (the blow's spent on it). One blow and it's off its
-- hinges, locked or not, open or shut (it never just opens one); only a vault's rings.
local function axeDoor(e: Door, by: Player, from: Vector3, at: Vector3?)
	if e.broken then
		return false
	end
	local pos = e.leaf.Position
	if not AXE_BREAKS[e.grade] then
		sfx("CareerClank", pos, { Volume = 0.8, PlaybackSpeed = 0.75 })
		noise(pos, AXE_NOISE * 0.6, "Axe", by)
		notify(by, "It's a vault door. The axe won't get through.", "steeldoor", 6)
		return true
	end
	local wood = e.grade == "wood"
	noise(pos, AXE_NOISE, "Axe", by)
	if wood then
		local pitch = rng:NextNumber(0.92, 1.06)
		sfx("CareerAxeDoor", pos, { Volume = 1.1, PlaybackSpeed = pitch, RollOffMaxDistance = 220 })
	else
		sfx("CareerClank", pos, { Volume = 1, PlaybackSpeed = 0.75, RollOffMaxDistance = 220 })
	end
	local back = flat(from - pos)
	chips(
		pos + Vector3.new(0, rng:NextNumber(-0.5, 0.8), 0),
		if back.Magnitude > 0.1 then back.Unit else Vector3.yAxis,
		e.leaf.Color,
		if wood then Enum.Material.Wood else Enum.Material.Metal,
		if wood then 6 else 4
	)
	-- (A friend's torch on its lock: there's no lock left to cut.)
	for p in e.torchers do
		e.torchers[p] = nil
		Net.Event:FireAllClients("SfxStop", "torch" .. p.UserId)
	end
	e.model:SetAttribute("Torching", nil)
	breakOff(e, by, from, at)
	return true
end

-- The cultists' cell, or anything inside it (M's: never ours to open).
local function inCell(inst: Instance): boolean
	local x: Instance? = inst
	while x and x ~= workspace and x ~= game do
		if CollectionService:HasTag(x, CELL_TAG) then
			return true
		end
		x = x.Parent
	end
	return false
end

-- What a door's made of: "vault" (Kind Vault / VaultDoor: no pick, a long torch), "metal" (any
-- other steel or barred leaf, the evidence room's: a slow pick or the torch), else "wood".
local function gradeOf(model: Instance, leaf: BasePart): string
	if model:GetAttribute("Kind") == "Vault" or model.Name == "VaultDoor" then
		return "vault"
	end
	local mat = leaf.Material
	if mat == Enum.Material.Metal or mat == Enum.Material.DiamondPlate or mat == Enum.Material.CorrodedMetal then
		return "metal"
	end
	return "wood"
end

-- Where the flame goes: the lock (by the knob, if it has one) on the torcher's face of the leaf,
-- facing out at them (model attr TorchAt, for client Throw's sparks).
local function lockSpot(e: Door, from: Vector3): CFrame
	local leaf = e.leaf
	local cf, size = leaf.CFrame, leaf.Size
	local x, y = 0, 0
	for _, p in partsOf(e.model) do
		if p ~= leaf and p.Size.Magnitude < 0.8 then
			local lp = cf:PointToObjectSpace(p.Position) -- (the knob: the lock's by it)
			x, y = lp.X, lp.Y + 0.45
			break
		end
	end
	local side = if cf:PointToObjectSpace(from).Z >= 0 then 1 else -1
	local spot = cf * Vector3.new(x, y, side * (size.Z / 2 + 0.05))
	local face = cf:VectorToWorldSpace(Vector3.new(0, 0, side))
	return CFrame.lookAt(spot, spot + face)
end

local function stopDoorTorch(e: Door, player: Player)
	if e.torchers[player] then
		e.torchers[player] = nil
		Net.Event:FireAllClients("SfxStop", "torch" .. player.UserId)
	end
	if next(e.torchers) == nil then
		e.model:SetAttribute("Torching", nil)
	end
end

-- The blowtorch through a steel door's lock (an evidence room's, a vault's): unlocked, and it
-- swings open.
local function torchDoor(e: Door)
	local p = e.torch
	if not p then
		return
	end
	local noiseRadius = if e.grade == "vault" then VAULT_TORCH_NOISE else DOOR_TORCH_NOISE
	local leaf = e.leaf
	CollectionService:AddTag(e.model, TORCHABLE_TAG)
	p.PromptButtonHoldBegan:Connect(function(player)
		if not e.state.locked or e.broken or not canUse(player, leaf) or not canTorch(player) then
			return
		end
		local t0 = os.clock()
		e.torchers[player] = t0
		local r = rootOf(player)
		e.model:SetAttribute("TorchAt", lockSpot(e, if r then r.Position else leaf.Position))
		e.model:SetAttribute("Torching", true)
		Net.Event:FireAllClients("SfxStart", "torch" .. player.UserId, "CareerTorch", leaf, {
			Volume = if e.grade == "vault" then 0.8 else 0.65,
			PlaybackSpeed = 1.7,
			Looped = true,
			MaxTime = e.torchTime + 2,
			RollOffMaxDistance = if e.grade == "vault" then 140 else 110,
		})
		task.spawn(function()
			while e.torchers[player] == t0 and os.clock() - t0 < e.torchTime + 1 do
				noise(leaf.Position, noiseRadius, "Torch", player)
				task.wait(1)
			end
			if e.torchers[player] == t0 then
				stopDoorTorch(e, player)
			end
		end)
	end)
	p.PromptButtonHoldEnded:Connect(function(player)
		stopDoorTorch(e, player)
	end)
	p.Triggered:Connect(function(player)
		stopDoorTorch(e, player)
		if not e.state.locked or e.broken or not canUse(player, leaf) then
			return
		end
		if not canTorch(player) then
			notify(player, "You need a BLOWTORCH.", "doortorch")
			return
		end
		if not held(player, e.torchTime) or not near(player, leaf.Position, 10) then
			return
		end
		doorUnlock(e)
		p:SetAttribute("On", false)
		e.pick:SetAttribute("On", false)
		e.model:SetAttribute("Forced", "torch")
		sfx("CareerSafeOpen", leaf.Position, { Volume = 0.9, PlaybackSpeed = 0.7, RollOffMaxDistance = 120 })
		if typeof(e.state.set) == "function" and not e.state.open then
			task.delay(0.4, function()
				if not e.state.open then
					e.state.set(true)
				end
			end)
		end
		forced("door", e.model, e.house, player, "torch")
	end)
end

local function addDoor(house: any?, model: Instance, state: any)
	if typeof(state) ~= "table" or typeof(model) ~= "Instance" or inCell(model) then
		return
	end
	local leaf = (typeof(state.part) == "Instance" and state.part)
		or (if model:IsA("BasePart") then model else (model :: Model).PrimaryPart)
	if not leaf or not leaf:IsA("BasePart") or doorByPart[leaf] or inCell(leaf) then
		return
	end
	local label = if state.prompt and state.prompt:IsA("ProximityPrompt") then state.prompt.ObjectText else "Door"
	local grade = gradeOf(model, leaf)
	local pickTime = if grade == "metal" then PICK_METAL_TIME else PICK_TIME
	local pick = toolPrompt(leaf, {
		action = "Pick the lock",
		object = label,
		hold = pickTime,
		tool = "Lockpick",
		over = true,
	})
	pick:SetAttribute("On", state.locked == true and grade ~= "vault")
	local e: Door = {
		house = house,
		model = model,
		state = state,
		leaf = leaf,
		hits = 0,
		broken = false,
		grade = grade,
		pick = pick,
		torch = nil,
		torchTime = if grade == "vault" then VAULT_TORCH_TIME else DOOR_TORCH_TIME,
		torchers = {},
	}
	if grade ~= "wood" then
		e.torch = toolPrompt(leaf, {
			action = "Cut the lock",
			object = label,
			hold = e.torchTime,
			tool = "Blowtorch",
			need = "You need a BLOWTORCH.",
			over = true,
		})
		e.torch:SetAttribute("On", state.locked == true)
		torchDoor(e)
	end
	table.insert(doors, e)
	for _, p in partsOf(model) do
		doorByPart[p] = e
	end
	-- (soft ticks in your own ears only, a steel door's a little lower: picking is silent to
	-- everything else. Tools.pickStart, above. `pickTime` is the lock's own hold; each player's is
	-- Shared.pickTime's, less with the Locksmith perk: `mine`.)
	pick.PromptButtonHoldBegan:Connect(function(player)
		local mine = Shared.pickTime(player, pickTime)
		if mine > 0 and state.locked and grade ~= "vault" and Storage.hasGear(player, "Lockpick") then
			Tools.pickStart(player, leaf.Position, mine, if grade == "metal" then 1.5 else nil)
		end
	end)
	pick.PromptButtonHoldEnded:Connect(function(player)
		Tools.pickStop(player)
	end)
	pick.Triggered:Connect(function(player)
		Tools.pickStop(player)
		local mine = Shared.pickTime(player, pickTime)
		-- (A press with no hold, the axe in your hands: the axe's blow, below, never the pick.)
		if mine <= 0 and axeInHand(player) and AXE_BREAKS[grade] then
			holdStart[player] = nil
			return
		end
		if
			not held(player, mine)
			or not state.locked
			or e.broken
			or grade == "vault"
			or not canUse(player, leaf)
			or not near(player, leaf.Position, 10)
			or not Storage.hasGear(player, "Lockpick")
		then
			return
		end
		doorUnlock(e)
		pick:SetAttribute("On", false)
		if e.torch then
			e.torch:SetAttribute("On", false)
		end
		model:SetAttribute("Picked", true)
		Tools.pickGave(player, leaf.Position)
		forced("door", model, house, player, "pick")
	end)
	-- With the axe in your hands a door's prompts are the axe's: its own E (or a click on the
	-- prompt), "Pick the lock" and "Cut the lock" are all the same blow. The axe never just opens
	-- a door, and with a prompt in reach E (a weapon's key too) is the prompt's, so it did. Put the
	-- axe away to open or pick one quietly. (Not a vault's: its prompts are as ever.)
	local function axeBlow(player: Player)
		local Items = Game and Game.Items
		if
			e.broken
			or not AXE_BREAKS[grade]
			or not Items
			or Items.equipped(player) ~= AXE_ITEM
			or not canUse(player, leaf)
			or not near(player, leaf.Position, 12)
		then
			return
		end
		-- (Marked busy at once, so Search's own handler leaves the door be when it runs after ours;
		-- the blow lands once both have run.)
		local was = state.busy
		state.busy = true
		task.defer(function()
			state.busy = was
			local r = rootOf(player)
			if r and not e.broken then
				lastSwing[player] = os.clock()
				sfx("Swing", r.Position, { Volume = 0.35, PlaybackSpeed = 0.78 })
				axeDoor(e, player, r.Position)
			end
		end)
	end
	local own = state.prompt
	if typeof(own) == "Instance" and own:IsA("ProximityPrompt") then
		own.Triggered:Connect(axeBlow)
	end
	pick.PromptButtonHoldBegan:Connect(axeBlow)
	-- (The Locksmith perk at its top: the pick's prompt is a press on that player's screen, and a
	-- press has no HoldBegan, so the blow comes from the press itself. `busy`: a HoldBegan did
	-- come with it, and the blow's already on its way.)
	pick.Triggered:Connect(function(player)
		if Shared.pickTime(player, pickTime) <= 0 and not state.busy then
			axeBlow(player)
		end
	end)
	if e.torch then
		e.torch.PromptButtonHoldBegan:Connect(axeBlow)
	end
	-- Search.reset (each heist's start): whole again, after it's shut and locked.
	state.onReset = function()
		for p in e.torchers do
			stopDoorTorch(e, p)
		end
		doorRestore(e)
		model:SetAttribute("TorchAt", nil)
		pick:SetAttribute("On", state.locked == true and grade ~= "vault")
		if e.torch then
			e.torch:SetAttribute("On", state.locked == true)
		end
	end
end

-- (The door prompts follow each lock: a key, a pick, a torch, a reset.)
local function syncDoors()
	for _, e in doors do
		local locked = e.state.locked == true and not e.broken
		local on = locked and e.grade ~= "vault"
		if e.pick:GetAttribute("On") ~= on then
			e.pick:SetAttribute("On", on)
		end
		if e.torch and e.torch:GetAttribute("On") ~= locked then
			e.torch:SetAttribute("On", locked)
		end
	end
end

-- Safes --------------------------------------------------------------------------------------------

local function safeHouse(model: Model): any?
	local id = model:GetAttribute("HouseId")
	return if typeof(id) == "string" then houseById[id] else nil
end

local function safeTier(s: Safe): number
	s.house = s.house or safeHouse(s.model)
	local Loot = sibling("Loot")
	if s.house and Loot then
		return Loot.tierOf(s.house)
	end
	return tonumber(s.model:GetAttribute("Tier")) or 2
end

local function safeKind(s: Safe): string
	s.house = s.house or safeHouse(s.model)
	local h = s.house
	if h and typeof(h.kind) == "string" then
		return h.kind
	end
	local k = s.model:GetAttribute("Kind")
	return if typeof(k) == "string" then k else "Home"
end

-- Which way the safe faces: from its body toward its door.
local function safeFront(s: Safe): Vector3
	local body = s.body
	local d = if s.door then flat(s.door:GetPivot().Position - body.Position) else Vector3.zero
	if d.Magnitude < 0.05 then
		d = flat(body.CFrame.LookVector)
	end
	return if d.Magnitude > 0.05 then d.Unit else Vector3.zAxis
end

-- The door's hinge: its vertical edge, swinging out (away from the body).
local function hingeOf(s: Safe): (Motion.Hinge?, number)
	local door = s.door
	if not door then
		return nil, 0
	end
	local hingeCF: CFrame
	local given = door:GetAttribute("Hinge")
	if typeof(given) == "CFrame" then
		hingeCF = CFrame.new(given.Position) * door:GetPivot().Rotation -- (the edge the builder marked)
	else
		local cf, size = boxOf(door)
		local alongX = size.X >= size.Z
		local w = if alongX then size.X else size.Z
		local axis = if alongX then cf.RightVector else cf.LookVector
		hingeCF = CFrame.fromMatrix(cf.Position - axis * (w / 2), axis, cf.UpVector)
	end
	local rel = hingeCF:ToObjectSpace(door:GetPivot())
	-- (whichever way takes the door's middle further from the body)
	local function farAt(a: number): number
		local p = (hingeCF * CFrame.Angles(0, a, 0) * rel).Position
		return (p - s.body.Position).Magnitude
	end
	local angle = math.rad(105)
	if farAt(-angle) > farAt(angle) then
		angle = -angle
	end
	return Motion.hinge(door, hingeCF), angle
end

-- The door and what rides on it (the dial, the handle: welded to it).
local function safeDoorParts(door: PVInstance): { BasePart }
	local list = partsOf(door)
	if door:IsA("BasePart") then
		for _, p in door:GetConnectedParts(true) do
			if p ~= door and not p.Anchored and not table.find(list, p) then
				table.insert(list, p)
			end
		end
	end
	return list
end

-- Where its loot goes: in its Interior part, else on the floor in front of the door.
local function spillSpots(s: Safe, n: number): { CFrame }
	local spots = {}
	local front = safeFront(s)
	local right = front:Cross(Vector3.yAxis)
	-- The cavity floor the builder marked (model attr Inside, or Body's attachment "Loot").
	local inside = s.model:GetAttribute("Inside")
	local mark = s.body:FindFirstChild("Loot")
	local floorCF = if typeof(inside) == "CFrame"
		then inside
		elseif mark and mark:IsA("Attachment") then mark.WorldCFrame
		else nil
	if floorCF then
		local _, size = s.model:GetBoundingBox()
		local width = math.max(1, math.min(size.X, size.Z) - 1.2)
		for i = 1, n do
			local off = (i - (n + 1) / 2) * (width / math.max(1, n))
			local back = if i % 2 == 0 then 0.35 else -0.1
			table.insert(spots, CFrame.lookAlong(floorCF.Position + right * off - front * back, front))
		end
		return spots
	end
	local interior = s.model:FindFirstChild("Interior", true)
	if interior and interior:IsA("BasePart") then
		local floor = interior.Position - Vector3.new(0, interior.Size.Y / 2 - 0.05, 0)
		local span = math.min(interior.Size.X, interior.Size.Z) * 0.8
		for i = 1, n do
			local off = (i - (n + 1) / 2) * (span / math.max(1, n))
			table.insert(spots, CFrame.lookAlong(floor + right * off, front))
		end
		return spots
	end
	local cf, size = s.model:GetBoundingBox()
	local lf = cf:VectorToObjectSpace(front)
	local depth = math.abs(lf.X) * size.X / 2 + math.abs(lf.Y) * size.Y / 2 + math.abs(lf.Z) * size.Z / 2
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { s.model }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	for i = 1, n do
		local off = (i - (n + 1) / 2) * 1.1
		local at = s.body.Position + front * (depth + 1.0 + rng:NextNumber(0, 0.6)) + right * off
		local hit = workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
		local floor = if hit then hit.Position else at - Vector3.new(0, size.Y / 2, 0)
		table.insert(spots, CFrame.lookAlong(floor, front) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0))
	end
	return spots
end

local function spill(s: Safe)
	local Loot = sibling("Loot")
	if not Loot then
		return
	end
	local tier = safeTier(s)
	local n = math.clamp(2 + math.floor(tier / 2), 2, 5)
	local id = s.house and s.house.id or s.model:GetAttribute("HouseId")
	for _, cf in spillSpots(s, n) do
		pcall(Loot.spawnPremium, "safe", cf, { house = id, tier = tier, kind = safeKind(s) })
	end
end

local function stopTorch(s: Safe, player: Player)
	if s.torchers[player] then
		s.torchers[player] = nil
		Net.Event:FireAllClients("SfxStop", "torch" .. player.UserId)
	end
	local n = 0
	for _ in s.torchers do
		n += 1
	end
	s.model:SetAttribute("Torching", if n > 0 then n else nil)
end

local function openSafe(s: Safe, by: Player?, how: string)
	if s.opened then
		return
	end
	s.opened = true
	s.prompt:SetAttribute("On", false)
	for p in s.torchers do
		stopTorch(s, p)
	end
	s.model:SetAttribute("Opened", how)
	if how == "torch" and s.hinge then
		s.hinge.to(s.openAngle, 1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		sfx("CareerSafeOpen", s.body.Position, { Volume = 0.8, PlaybackSpeed = 0.8 })
	elseif s.door then
		-- Blown off: it flies out the way the safe faces.
		local away = safeFront(s)
		s.debris = fling(
			s.door,
			away * rng:NextNumber(28, 40) + Vector3.new(0, rng:NextNumber(8, 14), 0),
			Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
		)
		s.saved = hide(safeDoorParts(s.door))
		sfx("CareerSafeBlown", s.body.Position, { Volume = 1.2, RollOffMaxDistance = 300 })
	end
	task.delay(if how == "torch" then 0.6 else 0.1, spill, s)
	forced("safe", s.model, s.house, by, how)
end

local function resetSafe(s: Safe)
	for p in s.torchers do
		stopTorch(s, p)
	end
	s.opened = false
	s.prompt:SetAttribute("On", true)
	s.model:SetAttribute("Opened", nil)
	if s.hinge then
		s.hinge.set(0)
	end
	unhide(s.saved)
	s.saved = nil
	if s.debris then
		s.debris:Destroy()
		s.debris = nil
	end
end

local function addSafe(model: Instance)
	if not model:IsA("Model") or safes[model] then
		return
	end
	local body = model.PrimaryPart or model:FindFirstChild("Body", true)
	if not body or not body:IsA("BasePart") then
		local best: BasePart? = nil
		for _, p in partsOf(model) do
			if not best or p.Size.Magnitude > best.Size.Magnitude then
				best = p
			end
		end
		body = best
	end
	if not body or not body:IsA("BasePart") then
		return
	end
	local door = model:FindFirstChild("Door", true)
	local prompt = toolPrompt(body, {
		action = "Torch the safe",
		object = "Safe",
		hold = TORCH_TIME,
		tool = "Blowtorch",
		need = "You need a BLOWTORCH.",
	})
	local s: Safe = {
		model = model,
		body = body,
		door = if door and (door:IsA("BasePart") or door:IsA("Model")) then door else nil,
		house = safeHouse(model),
		opened = false,
		prompt = prompt,
		hinge = nil,
		openAngle = 0,
		torchers = {},
	}
	local ok, h, a = pcall(hingeOf, s)
	if ok then
		s.hinge, s.openAngle = h, a
	end
	safes[model] = s
	-- The flame: a hiss everyone near hears, sparks and a flicker (client Throw), noise each second.
	prompt.PromptButtonHoldBegan:Connect(function(player)
		if s.opened or not canUse(player, body) or not canTorch(player) then
			return
		end
		local t0 = os.clock()
		s.torchers[player] = t0
		s.model:SetAttribute("Torching", (s.model:GetAttribute("Torching") or 0) + 1)
		Net.Event:FireAllClients("SfxStart", "torch" .. player.UserId, "CareerTorch", body, {
			Volume = 0.6,
			PlaybackSpeed = 1.7,
			Looped = true,
			MaxTime = TORCH_TIME + 2,
			RollOffMaxDistance = 90,
		})
		task.spawn(function()
			while s.torchers[player] == t0 and os.clock() - t0 < TORCH_TIME + 1 do
				noise(body.Position, TORCH_NOISE, "Torch", player)
				task.wait(1)
			end
			if s.torchers[player] == t0 then
				stopTorch(s, player)
			end
		end)
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		stopTorch(s, player)
	end)
	prompt.Triggered:Connect(function(player)
		stopTorch(s, player)
		if s.opened or not canUse(player, body) then
			return
		end
		if not canTorch(player) then
			notify(player, "You need a BLOWTORCH.", "safe")
			sfx("CareerClank", body.Position, { Volume = 0.3, PlaybackSpeed = 1.3, RollOffMaxDistance = 30 })
			return
		end
		if held(player, TORCH_TIME) and near(player, body.Position, 10) then
			openSafe(s, player, "torch")
		end
	end)
end

-- Boards (the abandoned house) ---------------------------------------------------------------------

local function boardsOf(inst: Instance?): Boards?
	local x = inst
	while x and x ~= workspace and x ~= game do
		local b = boards[x]
		if b then
			return b
		end
		x = x.Parent
	end
	return nil
end

-- The planks come away and drop, pulled toward `from` (whoever pried them).
local function dropBoards(b: Boards, by: Player?, how: string, from: Vector3?)
	if b.open then
		return
	end
	b.open = true
	b.pry:SetAttribute("On", false)
	b.chop:SetAttribute("On", false)
	b.model:SetAttribute("Open", how)
	local cf = boxOf(b.model)
	local toward = if from then flat(from - cf.Position) else Vector3.zero
	toward = if toward.Magnitude > 0.1 then toward.Unit else Vector3.zero
	-- (what nails them to the house lets go)
	local inside: { [BasePart]: boolean } = {}
	for _, p in b.parts do
		inside[p] = true
	end
	b.joints = {}
	for _, p in b.parts do
		for _, j in p:GetJoints() do
			local p0 = if j:IsA("Constraint")
				then (j.Attachment0 and j.Attachment0.Parent)
				elseif j:IsA("WeldConstraint") or j:IsA("JointInstance") then (j :: any).Part0
				else nil
			local p1 = if j:IsA("Constraint")
				then (j.Attachment1 and j.Attachment1.Parent)
				elseif j:IsA("WeldConstraint") or j:IsA("JointInstance") then (j :: any).Part1
				else nil
			local outside = (p0 and not inside[p0]) or (p1 and not inside[p1])
			if outside and (j :: any).Enabled ~= false then
				(j :: any).Enabled = false
				table.insert(b.joints, j)
			end
		end
	end
	for _, p in b.parts do
		if b.gone[p] then
			continue -- (on the floor already: an axe's earlier blow)
		end
		p.Anchored = false
		p.CanCollide = true
		pcall(function()
			p:SetNetworkOwner(nil)
		end)
		p.AssemblyLinearVelocity = toward * rng:NextNumber(3, 7)
			+ Vector3.new(rng:NextNumber(-1.5, 1.5), rng:NextNumber(0, 3), rng:NextNumber(-1.5, 1.5))
		p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-2, 2), rng:NextNumber(-3, 3))
	end
	task.delay(4, function()
		if b.open then
			for _, p in b.parts do
				if p.Parent then
					p.Anchored = true
				end
			end
		end
	end)
	for _, pane in b.panes do
		Handling.setBoarded(pane, false)
	end
	sfx("CareerThud", cf.Position, { Volume = 0.8, PlaybackSpeed = 0.8 })
	forced("boards", b.model, b.house, by, how)
end

local function resetBoards(b: Boards)
	for _, p in b.parts do
		local v = b.saved[p]
		if p.Parent and v then
			p.Anchored = true
			p.AssemblyLinearVelocity = Vector3.zero
			p.AssemblyAngularVelocity = Vector3.zero
			p.CFrame = v[1]
			p.CanCollide = v[2]
		end
	end
	for _, j in b.joints do
		if j.Parent then
			(j :: any).Enabled = true
		end
	end
	b.joints = {}
	b.gone = {}
	b.open = false
	b.hits = 0
	b.model:SetAttribute("Open", nil)
	b.pry:SetAttribute("On", true)
	b.chop:SetAttribute("On", true)
	for _, pane in b.panes do
		Handling.setBoarded(pane, true)
	end
end

-- An axe's blow takes planks off: the ones nearest `at` (where the blade landed), `n` of them,
-- let go of by whatever nails them (to the house, to each other) and dropped toward `toward`. They
-- lie where they fall, as the rest will (dropBoards skips them).
local function knockPlanks(b: Boards, at: Vector3, n: number, toward: Vector3)
	local left: { BasePart } = {}
	for _, p in b.parts do
		if not b.gone[p] and p.Parent then
			table.insert(left, p)
		end
	end
	table.sort(left, function(x, y)
		return (x.Position - at).Magnitude < (y.Position - at).Magnitude
	end)
	for i = 1, math.min(n, #left) do
		local p = left[i]
		b.gone[p] = true
		for _, j in p:GetJoints() do
			if (j :: any).Enabled ~= false then
				(j :: any).Enabled = false
				table.insert(b.joints, j) -- (put back by resetBoards)
			end
		end
		p.Anchored = false
		p.CanCollide = true
		pcall(function()
			p:SetNetworkOwner(nil)
		end)
		p.AssemblyLinearVelocity = toward * rng:NextNumber(4, 8)
			+ Vector3.new(rng:NextNumber(-1.5, 1.5), rng:NextNumber(1, 4), rng:NextNumber(-1.5, 1.5))
		p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(-2, 2), rng:NextNumber(-4, 4))
		task.delay(4, function()
			if b.gone[p] and p.Parent then
				p.Anchored = true
			end
		end)
	end
end

-- The axe on boards: AXE_BOARD_HITS blows and they're off (or the prompt's held chop), and every
-- blow before the last takes its share of the planks with it, the ones round where it landed
-- (`at`). (Five blows with nothing to show for the first four read as an axe that couldn't: lead,
-- 2026-12-13, "the axe should break the boards on the abandoned house".)
local function axeBoards(b: Boards, by: Player, from: Vector3, at: Vector3?): boolean
	if b.open then
		return false
	end
	local cf = boxOf(b.model)
	noise(cf.Position, CHOP_NOISE, "Axe", by)
	sfx(
		"CareerAxeDoor",
		cf.Position,
		{ Volume = 1.2, PlaybackSpeed = rng:NextNumber(1.0, 1.15), RollOffMaxDistance = 260 }
	)
	local back = flat(from - cf.Position)
	chips(
		cf.Position,
		if back.Magnitude > 0.1 then back.Unit else Vector3.yAxis,
		Color3.fromRGB(96, 80, 62),
		Enum.Material.WoodPlanks,
		4
	)
	b.hits += 1
	if b.hits >= AXE_BOARD_HITS then
		sfx("CareerDoorBreak", cf.Position, { Volume = 1.3, RollOffMaxDistance = 260 })
		dropBoards(b, by, "axe", from)
	else
		knockPlanks(
			b,
			at or cf.Position,
			math.max(1, math.floor(#b.parts / AXE_BOARD_HITS)),
			if back.Magnitude > 0.1 then back.Unit else Vector3.zero
		)
	end
	return true
end

-- The boards still up that a swing from `origin` along `dir` (unit) crosses within `reach`, and
-- how far along: the ray against each set's box as it was nailed up (a little over: the planks
-- have gaps a blade's line goes through).
local function boardsAlong(origin: Vector3, dir: Vector3, reach: number): (Boards?, number?)
	local best: Boards?, bestT: number? = nil, nil
	for _, b in boards do
		if not b.open and b.model.Parent then
			local o = b.cf:PointToObjectSpace(origin)
			local d = b.cf:VectorToObjectSpace(dir)
			local h = b.size / 2 + Vector3.new(0.3, 0.3, 0.3)
			local t0, t1 = 0, reach
			local hit = true
			for _, ax in { { o.X, d.X, h.X }, { o.Y, d.Y, h.Y }, { o.Z, d.Z, h.Z } } do
				if math.abs(ax[2]) < 1e-6 then
					if math.abs(ax[1]) > ax[3] then
						hit = false
						break
					end
				else
					local a, c = (-ax[3] - ax[1]) / ax[2], (ax[3] - ax[1]) / ax[2]
					if a > c then
						a, c = c, a
					end
					t0, t1 = math.max(t0, a), math.min(t1, c)
					if t0 > t1 then
						hit = false
						break
					end
				end
			end
			if hit and (not bestT or t0 < bestT) then
				best, bestT = b, t0
			end
		end
	end
	return best, bestT
end

local function addBoards(model: Instance)
	if boards[model] or not (model:IsA("Model") or model:IsA("BasePart")) then
		return
	end
	local parts = partsOf(model)
	if #parts == 0 then
		return
	end
	local att = middleOf(model, "CareerBoardsPrompt")
	if not att then
		return
	end
	local id = model:GetAttribute("HouseId")
	local house = if typeof(id) == "string" then houseById[id] else nil
	local saved = {}
	for _, p in parts do
		saved[p] = { p.CFrame, p.CanCollide }
	end
	local pry = toolPrompt(att, {
		action = "Pry the boards",
		object = "Boards",
		hold = PRY_TIME,
		tool = "Crowbar",
		need = "You need a CROWBAR.",
	})
	local chop = toolPrompt(att, {
		action = "Chop the boards",
		object = "Boards",
		hold = CHOP_TIME,
		tool = "Axe",
		unless = "Crowbar",
		over = true,
	})
	-- The panes it covers: shut till it's off.
	local cf, size = boxOf(model)
	local panes = {}
	for _, pane in CollectionService:GetTagged(WINDOW_TAG) do
		if pane:IsA("BasePart") then
			local lp = cf:PointToObjectSpace(pane.Position)
			local h = size / 2 + Vector3.new(1.5, 1.5, 1.5)
			if math.abs(lp.X) <= h.X and math.abs(lp.Y) <= h.Y and math.abs(lp.Z) <= h.Z then
				table.insert(panes, pane)
				Handling.setBoarded(pane, true)
			end
		end
	end
	local b: Boards = {
		model = model,
		house = house,
		parts = parts,
		open = false,
		hits = 0,
		saved = saved,
		joints = {},
		gone = {},
		cf = cf,
		size = size,
		panes = panes,
		pry = pry,
		chop = chop,
	}
	boards[model] = b
	local key = "boards"
		.. tostring(#parts)
		.. "_"
		.. tostring(math.floor(cf.Position.X))
		.. "_"
		.. tostring(math.floor(cf.Position.Z))
	-- Prying: the wood groans as it comes (heard: Noise "Pry").
	pry.PromptButtonHoldBegan:Connect(function(player)
		if b.open or not canUse(player, att) or not Storage.hasGear(player, "Crowbar") then
			return
		end
		Net.Event:FireAllClients("SfxStart", key .. player.UserId, "CareerPry", att.WorldPosition, {
			Volume = 0.8,
			PlaybackSpeed = rng:NextNumber(0.85, 1),
			MaxTime = PRY_TIME + 1,
			RollOffMaxDistance = 120,
		})
		noise(att.WorldPosition, PRY_NOISE, "Pry", player)
	end)
	pry.PromptButtonHoldEnded:Connect(function(player)
		Net.Event:FireAllClients("SfxStop", key .. player.UserId)
	end)
	pry.Triggered:Connect(function(player)
		Net.Event:FireAllClients("SfxStop", key .. player.UserId)
		if b.open or not canUse(player, att) then
			return
		end
		if not Storage.hasGear(player, "Crowbar") then
			notify(player, "You need a CROWBAR.", "boards")
			return
		end
		if held(player, PRY_TIME) and near(player, att.WorldPosition, 10) then
			noise(att.WorldPosition, PRY_NOISE, "Pry", player)
			sfx("CareerDoorBreak", att.WorldPosition, { Volume = 0.9, PlaybackSpeed = 1.1, RollOffMaxDistance = 160 })
			local r = rootOf(player)
			dropBoards(b, player, "pry", r and r.Position)
		end
	end)
	-- Chopping (the axe, held): a blow every 0.7 s, very loud.
	chop.PromptButtonHoldBegan:Connect(function(player)
		if b.open or not canUse(player, att) or not Storage.hasGear(player, "Axe") then
			return
		end
		local t0 = os.clock()
		chopping[player] = t0
		task.spawn(function()
			while not b.open and chopping[player] == t0 and os.clock() - t0 < CHOP_TIME + 0.5 do
				player:SetAttribute("Swings", (player:GetAttribute("Swings") or 0) + 1)
				noise(att.WorldPosition, CHOP_NOISE, "Axe", player)
				sfx("CareerAxeDoor", att.WorldPosition, {
					Volume = 1.1,
					PlaybackSpeed = rng:NextNumber(1.0, 1.15),
					RollOffMaxDistance = 260,
				})
				task.wait(0.7)
			end
		end)
	end)
	chop.PromptButtonHoldEnded:Connect(function(player)
		chopping[player] = nil -- (let go: the chopping stops)
	end)
	chop.Triggered:Connect(function(player)
		chopping[player] = nil
		if b.open or not canUse(player, att) or not Storage.hasGear(player, "Axe") then
			holdStart[player] = nil
			return
		end
		if held(player, CHOP_TIME) and near(player, att.WorldPosition, 10) then
			sfx("CareerDoorBreak", att.WorldPosition, { Volume = 1.3, RollOffMaxDistance = 260 })
			local r = rootOf(player)
			dropBoards(b, player, "axe", r and r.Position)
		end
	end)
end

-- The axe ----------------------------------------------------------------------------------------

-- Officers take the axe as wounds (their onShot counts them: K's Cops). Anyone else it kills
-- (2026-12-13, the owner: "if we hit them with our axe it should be like a kill instead, not a
-- knockout"; until then it knocked them out): the kill a bullet is, so the night's hooks see who
-- did it (the witnesses, the police, the count), and it finishes someone already knocked out. A
-- guard's partners see the blow first (Guards' onBonk), as with the tonic's bat (server/Items).
local function hitPerson(model: Model, from: Vector3, by: Player, push: Vector3)
	local B = Game and Game.Bystanders
	if not B then
		return
	end
	if model:GetAttribute("Officer") then
		for _ = 1, AXE_DAMAGE do
			if B.isDead(model) or not B.shot(model, from, by, push) then
				break
			end
		end
		return
	end
	local body = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local at = if body then body.Position else from
	local blow = model:GetAttribute("Guard") ~= nil and B.bonk(model, from, by, push)
	local killed = B.kill(model, from, by, push)
	if killed and not blow then
		-- (The blow's own sound: a bonk plays it, a kill alone falls silent.)
		sfx("N1RatHit", at, { Volume = 1.25, PlaybackSpeed = 0.7, RollOffMinDistance = 6, RollOffMaxDistance = 90 })
		sfx("CareerThud", at, { Volume = 1, PlaybackSpeed = 0.58, RollOffMinDistance = 5, RollOffMaxDistance = 70 })
	end
	if killed or blow then
		noise(from, Config.Noise.Slap, "Bonk", by)
	end
end

-- (A player the axe would land on: server/Harm. With friendly fire off, nobody.)
local function playerInFront(player: Player, from: BasePart, look: Vector3, range: number): (Player?, number)
	local best, bestD = nil, range
	if Game and Game.Brawl and Game.Brawl.on() then
		return nil, bestD -- (a town brawl: the axe on a rival is Career/Brawl's to count, Brawl.melee)
	end
	for _, other in Players:GetPlayers() do
		if
			other ~= player
			and other:GetAttribute("Status") == "Alive"
			and not other:GetAttribute("Hidden")
			and not Harm.spares(player, other)
		then
			local r = rootOf(other)
			local h = other.Character and other.Character:FindFirstChildOfClass("Humanoid")
			if r and h and h.Health > 0 then
				local offset = r.Position - from.Position
				local f = flat(offset)
				local facing = if f.Magnitude > 0.1 then look:Dot(f.Unit) else 1
				if offset.Magnitude < bestD and facing > 0.35 then
					best, bestD = other, offset.Magnitude
				end
			end
		end
	end
	return best, bestD
end

-- The teacher within reach in front, if he's out (killable here: Monster.damage).
local function monsterInFront(from: BasePart, look: Vector3, range: number): (Model?, number)
	local M = Game and Game.Monster
	if not M or typeof(M.models) ~= "function" then
		return nil, math.huge
	end
	local best, bestD = nil, range + 2
	for _, m in M.models() do
		local r = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") then
			local offset = r.Position - from.Position
			local f = flat(offset)
			local facing = if f.Magnitude > 0.1 then look:Dot(f.Unit) else 1
			if offset.Magnitude < bestD and facing > 0.3 then
				best, bestD = m, offset.Magnitude
			end
		end
	end
	return best, bestD
end

-- The axe into plain building at `hit` (the swing's ray: no door, glass, safe, boards, car or body
-- took the blow): a bite out of it there, on a job (Career/Demolish: the town's buildings only),
-- flung in away from `from`. Returns the parts knocked out: 0, and nothing heard, where nothing
-- comes loose (the ground, a tree, a floor on the ground, a building's that never moves).
local function axeBite(by: Player, from: Vector3, hit: RaycastResult): number
	local Demolish = sibling("Demolish")
	if not heist() or not Demolish or typeof(Demolish.blast) ~= "function" then
		return 0
	end
	local at = hit.Position + hit.Normal * AXE_BITE_OFF
	local inst = hit.Instance
	local color = if inst:IsA("Terrain") then nil else inst.Color -- (as it was: what goes is charred)
	local ok, n = pcall(
		Demolish.blast,
		at,
		by,
		{ radius = AXE_BITE_RADIUS, cap = AXE_BITE_PARTS, force = AXE_BITE_FORCE, bite = true }
	)
	if not ok then
		warn("[Career/Tools] the axe's bite failed:", n)
		return 0
	elseif typeof(n) ~= "number" or n <= 0 then
		return 0
	end
	noise(at, AXE_NOISE, "Axe", by)
	sfx("CareerAxeDoor", at, { Volume = 1, PlaybackSpeed = rng:NextNumber(0.92, 1.06), RollOffMaxDistance = 220 })
	if color then
		local back = flat(from - at)
		chips(at, if back.Magnitude > 0.1 then back.Unit else Vector3.yAxis, color, hit.Material, 4)
	end
	return n
end

local function swingAxe(player: Player, look: Vector3)
	local t = os.clock()
	if (lastSwing[player] or 0) + AXE_COOLDOWN > t then
		return
	end
	lastSwing[player] = t
	local r0 = rootOf(player)
	if not r0 then
		return
	end
	sfx("Swing", r0.Position, { Volume = 0.35, PlaybackSpeed = 0.78 })
	task.delay(AXE_LAND, function()
		if
			not (Game and Game.Items and Game.Items.canAct(player))
			or player:GetAttribute("Ragdoll")
			or Game.Items.equipped(player) ~= AXE_ITEM
		then
			return
		end
		local r = rootOf(player)
		local head = headOf(player)
		if not r or not head then
			return
		end
		local flatLook = flat(look)
		flatLook = if flatLook.Magnitude > 0.1 then flatLook.Unit else flat(r.CFrame.LookVector).Unit
		-- (A town brawl, Career/Brawl: the axe is a rival's to take, off their health.)
		if Game.Brawl and Game.Brawl.melee(player, "Axe", r, flatLook, AXE_RANGE) then
			return
		end
		local inRound = player:GetAttribute("Status") == "Alive"
		-- What's in reach, nearest first: a door, glass, a safe or boards along the look; a creature,
		-- the teacher, a person, a friend in front.
		local best, bestD, what = nil :: any, math.huge, nil :: string?
		local function consider(x: any, d: number, kind: string)
			if x ~= nil and d < bestD then
				best, bestD, what = x, d, kind
			end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character :: Instance }
		local hit = workspace:Raycast(head.Position, look * AXE_REACH, params)
		local Ram = sibling("Ram")
		if hit then
			local d = (hit.Position - head.Position).Magnitude
			local inst = hit.Instance
			local door = doorByPart[inst :: BasePart]
			local b = boardsOf(inst)
			if not b and not door then
				-- (Through a gap between two planks, onto the pane or the wall behind: the boards
				-- all the same, where the blade crossed them.)
				local through, at = boardsAlong(head.Position, look, d + 0.5)
				if through and at then
					b, d = through, at
				end
			end
			local safe = inst:FindFirstAncestorWhichIsA("Model")
			while safe and not CollectionService:HasTag(safe, SAFE_TAG) do
				safe = safe:FindFirstAncestorWhichIsA("Model")
			end
			if door and not door.broken then
				consider(door, d, "door")
			elseif b and not b.open then
				consider(b, d, "boards")
			elseif CollectionService:HasTag(inst, WINDOW_TAG) and not Handling.isBroken(inst :: BasePart) then
				consider(inst, d, "pane")
			elseif safe then
				consider(safe, d, "safe")
			elseif
				inRound
				and Game.Gun
				and typeof(Game.Gun.carAt) == "function"
				and Game.Gun.carAt(inst)
				and not Seated.vehicle(player.Character) -- (not the one you're sitting in)
			then
				consider(inst, d, "car")
			elseif Ram and typeof(Ram.blowable) == "function" and Ram.blowable(inst) then
				consider(inst, d, "prop") -- (a mailbox or a bin, standing: Career/Ram)
			end
		end
		-- (A body only in the open: nothing solid between your eyes and it, server Items.clearReach.)
		local clear = Game.Items and Game.Items.clearReach
		local function inReach(model: Instance?): boolean
			if not model or typeof(clear) ~= "function" then
				return model ~= nil
			end
			local at: BasePart? = nil
			if model:IsA("Player") then
				at = model.Character and model.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				model = model.Character
			elseif model:IsA("Model") then
				local p = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
				at = if p and p:IsA("BasePart") then p else model:FindFirstChildWhichIsA("BasePart", true)
			end
			return at ~= nil and clear(player, head.Position, model, at.Position)
		end
		if inRound and Game.Minions then
			local m, md = Game.Minions.inFront(r, flatLook, AXE_RANGE)
			if inReach(m) then
				consider(m, md, "minion")
			end
		end
		if inRound then
			local mm, mmd = monsterInFront(r, flatLook, AXE_RANGE)
			if mm and typeof(mm) == "Instance" and not inReach(mm) then
				mm = nil
			end
			consider(mm, mmd, "monster")
		end
		if Game.Bystanders then
			local npc, nd = Game.Bystanders.inFront(r, flatLook, AXE_RANGE)
			if inReach(npc) then
				consider(npc, nd, "person")
			end
		end
		local victim, vd = playerInFront(player, r, flatLook, AXE_RANGE)
		if inReach(victim) then
			consider(victim, vd, "player")
		end
		if not what and Game.Minions and Game.Minions.bodyInFront then
			local body, bd = Game.Minions.bodyInFront(r, flatLook, AXE_RANGE)
			if inReach(body) then
				consider(body, bd, "body")
			end
		end
		local from = r.Position
		if what == "door" then
			axeDoor(best, player, from, hit and hit.Position)
		elseif what == "boards" then
			axeBoards(best, player, from, head.Position + look * bestD)
		elseif what == "pane" then
			-- (a storefront's pane takes two: Handling.strikeWindow)
			Handling.strikeWindow(best, player, look * 30, hit and hit.Position)
		elseif what == "safe" then
			sfx("CareerClank", hit and hit.Position or from, { Volume = 0.7, PlaybackSpeed = 0.8 })
			noise(from, 30, "Axe", player)
			notify(player, "The axe just rings off the steel.", "safeaxe", 6)
		elseif what == "car" then
			-- (As the bat's blow, Items.batCar: it dents it; a locked parked car's glass goes in, it's
			-- open and its alarm goes, Parked.forceIn.)
			sfx("Slap", hit and hit.Position or from, { PlaybackSpeed = 0.45, Volume = 0.8 })
			pcall(Game.Gun.carHit, best, AXE_CAR, player)
		elseif what == "prop" then
			-- (As the bat's blow: a mailbox goes flying, down for the night; a bin's a bin still.)
			Ram.blow(best, player, from, look)
		elseif what == "minion" then
			Game.Minions.damage(best, from, AXE_DAMAGE, player, { source = "Axe" })
			noise(from, Config.Noise.Slap * 0.6, "Bonk", player)
		elseif what == "monster" then
			local took = false
			if typeof(Game.Monster.damage) == "function" then
				local ok, res = pcall(Game.Monster.damage, best, AXE_DAMAGE, player, "Axe", from)
				took = ok and res == true
			end
			if not took then
				-- (not hurtable now: he knows where you are, at least)
				sfx("Slap", best.PrimaryPart or from, { PlaybackSpeed = 0.32, Volume = 0.55 })
			end
			noise(from, Config.Noise.Slap, "Bonk", player)
		elseif what == "person" then
			local npcRoot = (best :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
			local away = if npcRoot then flat(npcRoot.Position - from) else flatLook
			away = if away.Magnitude > 0.1 then away.Unit else flatLook
			hitPerson(best, from, player, away * 34 + Vector3.new(0, 22, 0))
		elseif what == "player" then
			local vr = rootOf(best) :: BasePart
			local push = flat(vr.Position - from)
			push = if push.Magnitude > 0.1 then push.Unit else flatLook
			if
				Game.Items.ragdoll(
					best,
					push * Config.BatForce + Vector3.new(0, 26, 0),
					Config.BatRagdollTime,
					player.DisplayName,
					"Car"
				) and inRound
			then
				noise(vr.Position, Config.Noise.Slap, "Bonk", player)
			end
		elseif what == "body" then
			Game.Minions.smackBody(best, from, player)
		elseif not what and hit and inRound then
			-- (Nothing of those: plain building, if it's a building's. A bite out of it.)
			axeBite(player, from, hit)
		end
	end)
end

-- The axe in your hand: a fire axe (ServerStorage.CreatorStore.Career.Axe: a red head with a pick,
-- a bright edge, a wooden haft, a black grip), one mesh on the hand. Items' prop frame: the haft
-- out of the fist along the hand's -Z, the blade forward along -Y, like the bat. The mesh's own
-- frame: the haft along Y (the head at +Y), the edge at +X; the fist closes round the grip 0.62
-- up from its end, and the axe is turned in the fist (40 about the haft, tipped 15 forward) so your
-- own view shows the head's face and its edge, not a red sliver seen from behind. (No such model
-- in the store: the plain one built of parts, below.)
local AXE_MESH_SCALE = 1.1 -- (3.3 long, the head 1.07 across)
local AXE_MESH_HOLD = CFrame.Angles(math.rad(40), 0, math.rad(-15)) -- (see below)
	* CFrame.new(1.03, 0.05, 0)
	* CFrame.Angles(0, 0, -math.pi / 2)
local function axeMesh(): MeshPart?
	local store = game:GetService("ServerStorage"):FindFirstChild("CreatorStore")
	local career = store and store:FindFirstChild("Career")
	local m = career and career:FindFirstChild("Axe")
	if m and m:IsA("MeshPart") then
		return m
	end
	return m and m:FindFirstChildWhichIsA("MeshPart", true)
end

local function buildAxe(character: Model, hand: BasePart, isR6: boolean)
	local Items = Game and Game.Items
	if not Items then
		return
	end
	local old = character:FindFirstChild("Held" .. AXE_ITEM)
	if old then
		old:Destroy()
	end
	local grip = if isR6 then CFrame.new(0, -0.95, 0) else CFrame.new(0, -0.2, 0)
	local model, piece = Items.prop(character, AXE_ITEM, hand, grip * Items.UP)
	local tpl = axeMesh()
	if tpl then
		local p = tpl:Clone()
		p.Name = "Axe"
		p.Size = tpl.Size * AXE_MESH_SCALE
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		local c0 = grip * Items.UP * AXE_MESH_HOLD
		p.CFrame = hand.CFrame * c0
		local w = Instance.new("Weld")
		w.Name = "HeldGrip"
		w.Part0 = hand
		w.Part1 = p
		w.C0 = c0
		w.Parent = p
		p.Parent = model
		return
	end
	local cyl = Enum.PartType.Cylinder
	piece(
		"Knob",
		Vector3.new(0.14, 0.26, 0.26),
		CFrame.new(-0.55, 0, 0),
		Color3.fromRGB(40, 30, 24),
		Enum.Material.Wood,
		cyl
	)
	piece(
		"Haft",
		Vector3.new(2.9, 0.2, 0.2),
		CFrame.new(0.9, 0, 0),
		Color3.fromRGB(176, 136, 90),
		Enum.Material.Wood,
		cyl
	)
	piece(
		"Grip",
		Vector3.new(0.7, 0.23, 0.23),
		CFrame.new(-0.1, 0, 0),
		Color3.fromRGB(34, 32, 32),
		Enum.Material.Fabric,
		cyl
	)
	piece(
		"Head",
		Vector3.new(0.5, 1.0, 0.16),
		CFrame.new(2.15, -0.22, 0),
		Color3.fromRGB(150, 32, 28),
		Enum.Material.Metal
	)
	piece(
		"Poll",
		Vector3.new(0.4, 0.3, 0.2),
		CFrame.new(2.15, 0.36, 0),
		Color3.fromRGB(60, 60, 64),
		Enum.Material.Metal
	)
	piece(
		"Edge",
		Vector3.new(0.62, 0.12, 0.1),
		CFrame.new(2.15, -0.76, 0),
		Color3.fromRGB(205, 205, 210),
		Enum.Material.Metal
	)
end

-- API ----------------------------------------------------------------------------------------------

-- fn(what, model, house, by, how) whenever a door, a safe or boards are opened by tool or force.
function Tools.onForced(fn: (string, Instance, any?, Player?, string) -> ())
	table.insert(forcedFns, fn)
end

-- Safes within `radius` of `pos` (a grenade's): { Model }.
function Tools.safesNear(pos: Vector3, radius: number): { Model }
	local list = {}
	for model, s in safes do
		if model.Parent and not s.opened and (s.body.Position - pos).Magnitude <= radius then
			table.insert(list, model)
		end
	end
	return list
end

-- A grenade at `from`: the safe's door comes off, if it's a rich home's or the mansion's (or the
-- safe says Blastable). True if it did.
function Tools.blowSafe(model: Model, by: Player?, _from: Vector3?): boolean
	local s = safes[model]
	if not s or s.opened then
		return false
	end
	local kind = safeKind(s)
	if kind ~= "Rich" and kind ~= "Mansion" and model:GetAttribute("Blastable") ~= true then
		return false
	end
	openSafe(s, by, "blast")
	return true
end

-- (Career/Demolish: a fireball, a fire bolt.) Every set of boards still up within `radius` of
-- `pos` comes off, as pried: the wall they're nailed to is going, or burning. How many.
function Tools.blowBoards(pos: Vector3, radius: number, by: Player?): number
	local n = 0
	for _, b in boards do
		if not b.open and b.model.Parent then
			local cf = boxOf(b.model)
			if (cf.Position - pos).Magnitude <= radius then
				dropBoards(b, by, "blast", cf.Position + (cf.Position - pos))
				n += 1
			end
		end
	end
	return n
end

-- (Career/Demolish: a fireball tearing a house apart.) The wooden door `part` is of comes off its
-- hinges as at the axe's last blow, flung away from `from`: an open doorway till the morning.
-- Steel and vault doors hold. True if it went.
function Tools.blowDoor(part: Instance, by: Player?, from: Vector3): boolean
	local e = if part:IsA("BasePart") then doorByPart[part] else nil
	if not e or e.broken or e.grade ~= "wood" or not e.leaf.Parent then
		return false
	end
	breakOff(e, by, from)
	e.model:SetAttribute("Forced", "blast")
	return true
end

function Tools.isLocked(door: Instance): boolean
	for _, e in doors do
		if e.model == door then
			return e.state.locked == true and not e.broken
		end
	end
	return false
end

-- A heist's start (Session, after Loot.spawnHeist): every safe shut, every board back up, every
-- door whole (the doors are also put back by Search.reset's onReset).
function Tools.start(_out: any?)
	Tools.clear()
end

-- 7 AM: the same (nothing of tonight's left lying about).
function Tools.clear()
	for _, s in safes do
		resetSafe(s)
	end
	for _, b in boards do
		resetBoards(b)
	end
	for _, e in doors do
		for p in e.torchers do
			stopDoorTorch(e, p)
		end
		if e.broken then
			doorRestore(e)
		end
	end
	local f = (root or workspace):FindFirstChild("CareerDebris")
	if f then
		f:ClearAllChildren()
	end
end

function Tools.stop()
	for _, s in safes do
		for p in s.torchers do
			stopTorch(s, p)
		end
	end
	for _, e in doors do
		for p in e.torchers do
			stopDoorTorch(e, p)
		end
	end
end

-- The town's doors, safes and boards, from `out` (Neighborhood's map) and the tags. Idempotent: a
-- door, safe or set of boards already known is skipped.
local function scan()
	table.clear(houseById)
	for _, house in (out and out.Houses) or {} do
		if typeof(house) == "table" and typeof(house.id) == "string" then
			houseById[house.id] = house
		end
	end
	-- Doors: each house's doors and their Search.door states (aligned lists).
	for _, house in (out and out.Houses) or {} do
		local states = house.doorStates or {}
		for i, model in house.doors or {} do
			pcall(addDoor, house, model, states[i])
		end
	end
	-- Safes and boards: the houses' lists and their tags.
	for _, house in (out and out.Houses) or {} do
		for _, s in house.safes or {} do
			pcall(addSafe, s)
		end
	end
	for _, tag in { SAFE_TAG, BOARDS_TAG } do
		for _, inst in CollectionService:GetTagged(tag) do
			pcall(if tag == SAFE_TAG then addSafe else addBoards, inst)
		end
	end
end

-- A new town (docs/CAREER.md, phase 2d; after clear(), the old town destroyed, `out` refilled in
-- place): everything of the old one's is dropped (its parts are gone with it: a debug test safe
-- still standing stays), then the new one's doors, safes and boards are taken from `out`.
function Tools.rebuild(out_: any?)
	if typeof(out_) == "table" then
		out = out_
	end
	Tools.stop()
	for i = #doors, 1, -1 do
		local e = doors[i]
		if not e.model:IsDescendantOf(game) then
			if e.debris then
				e.debris:Destroy()
			end
			table.remove(doors, i)
		end
	end
	for part in doorByPart do
		if not part:IsDescendantOf(game) then
			doorByPart[part] = nil
		end
	end
	for model in safes do
		if not model:IsDescendantOf(game) then
			safes[model] = nil
		end
	end
	for model in boards do
		if not model:IsDescendantOf(game) then
			boards[model] = nil
		end
	end
	table.clear(holdStart)
	table.clear(chopping)
	scan()
end

function Tools.init(game_: any, out_: any, ctx: any)
	if inited then
		return
	end
	inited = true
	Game = game_
	out = if typeof(out_) == "table" then out_ elseif typeof(ctx) == "table" then ctx.out else nil
	root = if typeof(ctx) == "table" then ctx.root else nil
	scan()
	-- Safes and boards added later (as the map builds them). Not while a new town's going up: its
	-- windows may not be there yet for the boards to cover, and rebuild() scans it once it's done.
	local function tagged(tag: string, fn: (Instance) -> ())
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst)
			task.defer(function()
				if not gs:GetAttribute("CareerTownBuilding") then
					pcall(fn, inst)
				end
			end)
		end)
	end
	tagged(SAFE_TAG, addSafe)
	tagged(BOARDS_TAG, addBoards)
	-- The window cutter.
	Handling.canCut = function(player: Player): boolean
		return Storage.hasGear(player, "WindowCutter")
	end
	-- The axe: its swing and the thing in your hands.
	if Game and Game.Items then
		Game.Items.registerUse(AXE_ITEM, swingAxe)
		Game.Items.registerProp(AXE_ITEM, buildAxe)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.5 then
			acc = 0
			syncDoors()
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		holdStart[p] = nil
		picking[p] = nil
		chopping[p] = nil
		lastSwing[p] = nil
		lastLine[p] = nil
		for _, s in safes do
			s.torchers[p] = nil
		end
		for _, e in doors do
			if e.torchers[p] then
				stopDoorTorch(e, p)
			end
		end
	end)
end

-- Studio helpers: `career safe [open|list]` (none: a test safe in front of you), `career doors
-- [unlock]` (the locked ones, nearest first), `career boards [open|close]`, `career axe` (the
-- axe's bite out of the building in front of you).
local function testSafe(at: CFrame): Model
	-- (the new look, Career/SafeLook, unless Shared.CareerLooks says the old one: then as before)
	local SafeLook = sibling("SafeLook")
	local new = SafeLook and SafeLook.build(debrisFolder().Parent, at, Vector3.new(3, 3.6, 2.6), 0.4, "home")
	if new then
		new.Name = "TestSafe"
		new:SetAttribute("HouseId", "Debug")
		new:SetAttribute("Kind", "Rich")
		CollectionService:AddTag(new, SAFE_TAG)
		return new
	end
	local m = Instance.new("Model")
	m.Name = "TestSafe"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(3, 3.4, 2.6)
	body.CFrame = at * CFrame.new(0, 1.7, 0)
	body.Color = Color3.fromRGB(58, 62, 66)
	body.Material = Enum.Material.Metal
	body.Anchored = true
	body.Parent = m
	local door = Instance.new("Part")
	door.Name = "Door"
	door.Size = Vector3.new(2.6, 3.0, 0.2)
	door.CFrame = body.CFrame * CFrame.new(0, 0, -1.4)
	door.Color = Color3.fromRGB(72, 76, 80)
	door.Material = Enum.Material.Metal
	door.Anchored = true
	door.Parent = m
	local dial = Instance.new("Part")
	dial.Name = "Dial"
	dial.Shape = Enum.PartType.Cylinder
	dial.Size = Vector3.new(0.12, 0.6, 0.6)
	dial.CFrame = door.CFrame * CFrame.new(0.5, 0.3, -0.15) * CFrame.Angles(0, math.rad(90), 0)
	dial.Color = Color3.fromRGB(182, 182, 186)
	dial.Material = Enum.Material.Metal
	dial.Anchored = true
	dial.Parent = door
	m.PrimaryPart = body
	m:SetAttribute("HouseId", "Debug")
	m:SetAttribute("Kind", "Rich")
	m.Parent = debrisFolder().Parent
	CollectionService:AddTag(m, SAFE_TAG)
	return m
end

function Tools.debug(d: { [string]: any })
	d.safe = function(player: Player, what: any)
		local r = rootOf(player)
		if what == "list" or not r then
			local n, open = 0, 0
			for _, s in safes do
				n += 1
				if s.opened then
					open += 1
				end
			end
			return string.format("%d safes, %d open", n, open)
		elseif what == "can" then
			-- (what cuts for you now: the blowtorch you brought, or a flame or a beam in your hands)
			return string.format(
				"can cut: %s · blowtorch %s · in hand %s (hot: %s)",
				tostring(canTorch(player)),
				tostring(Storage.hasGear(player, "Blowtorch")),
				tostring(player:GetAttribute("Equipped")),
				tostring(Shared.hotCuts(player))
			)
		elseif what == "open" then
			local best, bestD = nil, math.huge
			for _, s in safes do
				local dd = (s.body.Position - r.Position).Magnitude
				if not s.opened and dd < bestD then
					best, bestD = s, dd
				end
			end
			if not best then
				return "no shut safe"
			end
			openSafe(best, player, "torch")
			return string.format("opened one %.0f studs off", bestD)
		end
		local at = r.CFrame * CFrame.new(0, -r.Size.Y / 2 - 2, -6) * CFrame.Angles(0, math.pi, 0)
		local m = testSafe(CFrame.new(at.Position) * at.Rotation)
		addSafe(m)
		return "a test safe in front of you (Rich: a grenade opens it too)"
	end
	d.doors = function(player: Player, what: any)
		local r = rootOf(player)
		local rows = {}
		for _, e in doors do
			if e.state.locked and not e.broken then
				if what == "unlock" then
					doorUnlock(e)
				end
				local dd = if r then (e.leaf.Position - r.Position).Magnitude else 0
				table.insert(rows, {
					dd,
					string.format(
						"%s %s (%s) %.0f",
						tostring(e.house and e.house.id or "?"),
						tostring(e.model:GetAttribute("Kind") or e.model.Name),
						e.grade,
						dd
					),
				})
			end
		end
		table.sort(rows, function(a, b)
			return a[1] < b[1]
		end)
		local list = {}
		for i = 1, math.min(#rows, 20) do
			list[i] = rows[i][2]
		end
		return string.format(
			"%d locked of %d%s · %s",
			#rows,
			#doors,
			if what == "unlock" then " (unlocked)" else "",
			table.concat(list, " | ")
		)
	end
	-- `career door [locked | unlocked | metal | vault | info | hit]`: stands you in front of the
	-- nearest whole door of that sort, facing it, the axe in your hand if you've brought it
	-- ("locked", the default, and "unlocked": wooden ones); "info" says what the nearest door is
	-- (broken ones too); "hit" lands the axe's blow on it with no click, and says what it is now.
	d.door = function(player: Player, what: any)
		local r = rootOf(player)
		local c = player.Character
		if not r or not c then
			return "no character"
		end
		local want = string.lower(tostring(what or "locked"))
		local best: Door?, bestD = nil, math.huge
		for _, e in doors do
			local ok = e.leaf.Parent ~= nil
			if want == "locked" or want == "unlocked" then
				ok = ok and not e.broken and e.grade == "wood" and (e.state.locked == true) == (want == "locked")
			elseif want == "metal" or want == "vault" then
				ok = ok and not e.broken and e.grade == want
			elseif want == "hit" then
				ok = ok and not e.broken
			end
			local dd = (e.leaf.Position - r.Position).Magnitude
			if ok and dd < bestD then
				best, bestD = e, dd
			end
		end
		if not best then
			return "no such door (career doors lists the locked ones)"
		end
		local e = best
		local function describe(): string
			return string.format(
				"%s %s (%s) %.0f studs off · locked %s · open %s · broken %s · forced %s",
				tostring(e.house and e.house.id or "?"),
				tostring(e.model:GetAttribute("Kind") or e.model.Name),
				e.grade,
				bestD,
				tostring(e.state.locked == true),
				tostring(e.state.open == true),
				tostring(e.broken),
				tostring(e.model:GetAttribute("Forced"))
			)
		end
		if want == "info" then
			return describe()
		elseif want == "hit" then
			axeDoor(e, player, r.Position)
			return describe()
		end
		-- (On your side of it, DEBUG_DOOR_GAP studs back along the leaf's thin axis, feet on its sill.)
		local cf, size = boxOf(e.model)
		local axis = flat(if size.X < size.Z then cf.RightVector else cf.LookVector)
		axis = if axis.Magnitude > 0.1 then axis.Unit else Vector3.zAxis
		local side = if (r.Position - cf.Position):Dot(axis) >= 0 then 1 else -1
		local spot = Vector3.new(cf.Position.X, cf.Position.Y - size.Y / 2 + 3.2, cf.Position.Z)
			+ axis * side * DEBUG_DOOR_GAP
		c:PivotTo(CFrame.lookAt(spot, Vector3.new(cf.Position.X, spot.Y, cf.Position.Z)))
		local Items = Game and Game.Items
		local armed = false
		if Items and Items.has(player, AXE_ITEM) then
			Items.equip(player, AXE_ITEM)
			armed = true
		end
		return describe() .. if armed then " · axe in hand" else " · no axe (career gear all)"
	end
	-- `career axe`: the axe's bite at the first thing in front of you (the swing's own ray, from
	-- your head the way you face, but 250 studs long), as a blow on plain building lands it: no axe
	-- needed, no swing, and nothing else the axe does (a door, glass, a body there are left alone).
	-- Says what came loose, off what and how far off, and how the debris stands (Demolish.stats).
	d.axe = function(player: Player): string
		local r = rootOf(player)
		local head = headOf(player)
		if not r or not head then
			return "no character"
		end
		if not heist() then
			return "only on a job (career phase Heist)"
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character :: Instance }
		local hit = workspace:Raycast(head.Position, r.CFrame.LookVector * 250, params)
		if not hit then
			return "nothing in front of you (250 studs)"
		end
		local n = axeBite(player, r.Position, hit)
		local off = (hit.Position - head.Position).Magnitude
		local Demolish = sibling("Demolish")
		local inAir, settled, moved = 0, 0, 0
		if Demolish and typeof(Demolish.stats) == "function" then
			inAir, settled, moved = Demolish.stats()
		end
		return string.format(
			"%d parts loose (%d studs round, %d at the most) at %s, %.0f studs off (the axe reaches %d)"
				.. " · in the air %d, come down %d, pieces moved %d",
			n,
			AXE_BITE_RADIUS,
			AXE_BITE_PARTS,
			hit.Instance:GetFullName():sub(-48),
			off,
			AXE_REACH,
			inAir,
			settled,
			moved
		)
	end
	d.boards = function(player: Player, what: any)
		local n = 0
		for _, b in boards do
			n += 1
			if what == "open" then
				local r = rootOf(player)
				dropBoards(b, player, "pry", r and r.Position)
			elseif what == "close" then
				resetBoards(b)
			end
		end
		return string.format("%d sets of boards%s", n, if what then " " .. tostring(what) else "")
	end
end

return Tools
