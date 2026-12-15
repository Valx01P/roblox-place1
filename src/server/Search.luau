-- ModuleScript → ServerScriptService.Server.Search
-- Rummaging, keys and locks: the "search the room" layer every night shares.
--
--   Containers: drawers, lockers, crates, chests, coffins, bags. Hold E to search (it makes a
--     little noise). Each round a night scatters its loot across its containers at random with
--     Search.fill, so a key is never in the same place twice. Searching is shared: whoever
--     opens it first takes what's inside.
--   Locks: a prompt that needs a key item (Search.lock). Doors: hinged parts that swing open,
--     optionally locked (Search.door).
--
-- Everything is grouped (usually by night id) so Search.reset(group) puts a night back the way
-- it started at round reset.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)
local Motion = require(script.Parent.Motion)

local Search = {}

local Game
type Loot = { [string]: any }
-- Loot entry: { item = "Key_Office", n = 1 } · { battery = 35 } · { coins = 3 } ·
--             { ammo = 6 } (a box of rounds for either gun: server/Gun) ·
--             { minion = "Crawler" } (something was inside!) · { fn = function(player, handle) end }
--             · { text = "..." } (flavour only). Any entry may add `text` to override the line.
export type Container = {
	group: string,
	part: BasePart,
	prompt: ProximityPrompt,
	label: string,
	contents: Loot?,
	searched: boolean,
	lid: BasePart?,
	lidHome: CFrame?,
	lidOpen: CFrame?,
}

local containers: { [string]: { Container } } = {}
local nextSearchId = 0 -- keys each container's rummage sound (see Search.container)
local resetters: { [string]: { () -> () } } = {}
local owners: { [() -> ()]: Instance } = {} -- (each lock's / door's resetter: its part, for Search.prune)

-- A door's latch (Search.door's `inside`): how far past the door's line, on the side it guards,
-- somebody's middle has to be to turn it. (A body is a stud from a wall at the nearest.)
local INSIDE_MIN = 0.6

-- Which way a door opens (Motion's DOORS_NO_SHOVE; the owner, 2026-12-15: "and yeah, maybe you can
-- make indoor rooms a big bigger so im not always pushed by inside doors when i open them"). Every
-- door opened one way, the way it was built to: into the room, so at whoever opened it from
-- inside. Now it opens away from whoever opens it, to the far side from where they stand, when
-- the leaf has the room to go round that way (no wall, counter, rail or other door in its arc);
-- else the way it was built to, through them (Motion: it's a ghost while it moves).
local SWING = {
	steps = { 0.3, 0.44, 0.58, 0.72, 0.86, 1 }, -- the far side is clear when the leaf is, at each of these shares of its swing...
	thick = 0.9, -- ...as a slab this thick: the six of them leave no gap out at its free end, a post in its arc is met
	hinge = 0.8, -- not measured this close to the hinge (its own jamb and frame)
	lift = 0.6, -- nor this far off the floor (a sill, a step, a rug)...
	drop = 0.4, -- ...nor this far under the leaf's top (the frame's head)
	near = 8, -- state.set with no `from`: the nearest player this close is taken for whoever opened it
}

local EMPTY_LINES = {
	"Nothing. Just dust.",
	"Empty.",
	"Mouse droppings and old paper.",
	"Nothing useful...",
	"Something already took what was here.",
	"Cold. Damp. Empty.",
}

local function notify(player: Player, text: string, color: Color3?)
	Net.Event:FireClient(player, "Notify", text, color)
end

local function prompt(parent: Instance, action: string, object: string, hold: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.MaxActivationDistance = 7
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- Alive, not hiding, and (sitting in a car) only what's in it: Shared.Seated.
local function canUse(player: Player, part: Instance): boolean
	return Game.Survivors.isAlive(player)
		and not player:GetAttribute("Hidden")
		and Seated.canReach(player.Character, part)
end

local function onReset(group: string, fn: () -> (), owner: Instance?)
	local list = resetters[group]
	if not list then
		list = {}
		resetters[group] = list
	end
	table.insert(list, fn)
	if owner then
		owners[fn] = owner
	end
end

local function itemName(item: string): string
	local info = Config.Items[item]
	return if info then info.Icon .. " " .. info.Name else item
end

-- Containers ------------------------------------------------------------------------------------

-- Make `part` searchable. opts: { group, label = "Drawer", time = 1.5 (hold seconds),
--   noise = 12, lid = BasePart?, lidOpen = CFrame? (world CFrame the lid tweens to),
--   sound = "Rummage" (Sounds name), canSearch = function(player): boolean? (from where they
--   are: a car's glovebox only from a seat in that car), reach = 7 (studs the prompt works
--   from: more for one down a hole or up a ladder) }
function Search.container(part: BasePart, opts: { [string]: any }): Container
	local group = opts.group or "default"
	local label = opts.label or "Container"
	local c: Container = {
		group = group,
		part = part,
		prompt = prompt(part, "Search", label, opts.time or 1.5),
		label = label,
		contents = nil,
		searched = false,
		lid = opts.lid,
		lidHome = if opts.lid then opts.lid.CFrame else nil,
		lidOpen = opts.lidOpen,
	}
	if typeof(opts.reach) == "number" then
		c.prompt.MaxActivationDistance = opts.reach
	end
	local list = containers[group]
	if not list then
		list = {}
		containers[group] = list
	end
	table.insert(list, c)
	part:SetAttribute("Searchable", true)

	-- The rummaging runs while the button is held and fades the moment it's released or the
	-- search completes (the clip is 15 s long; played after the hold it ran on long past the
	-- result). Each hold starts somewhere random in it, so no two searches sound the same.
	nextSearchId += 1
	local searchId = nextSearchId
	local sound = opts.sound or "Rummage"
	-- Only that long clip is held; a container's own one-shot (a locker's slam, the sandbox's
	-- scoop) plays once, when the search completes.
	local held = sound == "Rummage"
	local function key(player: Player): string
		return "search" .. searchId .. ":" .. player.UserId
	end
	local function allowed(player: Player): boolean
		return canUse(player, part) and (opts.canSearch == nil or opts.canSearch(player) == true)
	end
	c.prompt.PromptButtonHoldBegan:Connect(function(player)
		if not held or c.searched or not allowed(player) then
			return
		end
		Net.Event:FireAllClients(
			"SfxStart",
			key(player),
			sound,
			part.Position,
			{ Volume = 0.6, TimePosition = math.random() * 11 }
		)
	end)
	c.prompt.PromptButtonHoldEnded:Connect(function(player)
		Net.Event:FireAllClients("SfxStop", key(player))
	end)

	c.prompt.Triggered:Connect(function(player)
		Net.Event:FireAllClients("SfxStop", key(player))
		if c.searched or not allowed(player) then
			return
		end
		c.searched = true
		c.prompt.Enabled = false
		part:SetAttribute("Searched", true)
		if not held then
			Net.Event:FireAllClients("Sfx", sound, part.Position, { Volume = 0.6 })
		end
		Game.Noise.emit(part.Position, opts.noise or 12, "Search", player)
		if c.lid and c.lidOpen then
			Motion.move(c.lid, c.lidOpen, 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
		local loot = c.contents
		c.contents = nil
		if not loot then
			notify(player, EMPTY_LINES[math.random(1, #EMPTY_LINES)], Color3.fromRGB(170, 170, 170))
			return
		end
		if loot.item then
			Game.Items.give(player, loot.item, loot.n or 1)
			local n = loot.n or 1
			notify(
				player,
				loot.text or ("Found " .. itemName(loot.item) .. (if n > 1 then " x" .. n else "")),
				Color3.fromRGB(255, 220, 150)
			)
			local isKey = string.find(string.lower(loot.item), "key") ~= nil
			Net.Event:FireAllClients("Sfx", if isKey then "KeyJingle" else "Pickup", part.Position, { Volume = 0.5 })
		elseif loot.battery then
			local b = player:GetAttribute("Battery") or 0
			player:SetAttribute("Battery", math.min(Config.BatteryMax, b + loot.battery))
			notify(
				player,
				loot.text or "Found a battery. The flashlight flickers back to life.",
				Color3.fromRGB(200, 255, 170)
			)
		elseif loot.coins then
			Game.Round.reward(player, loot.coins, "Loose change")
		elseif loot.ammo and Game.Gun then
			Game.Gun.foundAmmo(player, loot.ammo, loot.text, part.Position)
		elseif loot.minion and Game.Minions then
			notify(player, loot.text or "Something was IN there!", Color3.fromRGB(255, 80, 70))
			local at = part.CFrame * CFrame.new(0, part.Size.Y / 2 + 1, 0)
			Game.Minions.spawn(loot.minion, at)
		elseif loot.text then
			notify(player, loot.text, Color3.fromRGB(200, 200, 200))
		end
		if loot.fn then
			task.spawn(loot.fn, player, c)
		end
	end)
	return c
end

-- Scatter `entries` across a group's containers at random (one entry per container); the rest
-- are empty. Call at round reset after Search.reset. `rng` defaults to a fresh Random.
function Search.fill(group: string, entries: { Loot }, rng: Random?)
	local list = containers[group] or {}
	local free = {}
	for _, c in list do
		if not c.contents and not c.searched then
			table.insert(free, c)
		end
	end
	rng = rng or Random.new()
	for _, entry in entries do
		if #free == 0 then
			warn("[Search] not enough containers in", group, "for all loot")
			return
		end
		local i = rng:NextInteger(1, #free)
		free[i].contents = entry
		table.remove(free, i)
	end
end

-- Like fill, but only into these specific containers (e.g. "the key is in one of the three
-- desks in the office").
function Search.fillAmong(list: { Container }, entries: { Loot }, rng: Random?)
	local free = {}
	for _, c in list do
		if not c.contents and not c.searched then
			table.insert(free, c)
		end
	end
	rng = rng or Random.new()
	for _, entry in entries do
		if #free == 0 then
			return
		end
		local i = rng:NextInteger(1, #free)
		free[i].contents = entry
		table.remove(free, i)
	end
end

function Search.containers(group: string): { Container }
	return containers[group] or {}
end

-- Locks + doors -------------------------------------------------------------------------------

-- A keyed lock on `part`. opts: { group, key = "Key_Office", label = "Office door",
--   consume = true, lockedText = "...", onUnlock = function(player) end, hold = 0.6 }
-- Returns { unlocked: boolean, prompt }.
function Search.lock(part: BasePart, opts: { [string]: any })
	local group = opts.group or "default"
	local state = { unlocked = false, prompt = prompt(part, "Unlock", opts.label or "Lock", opts.hold or 0.6) }
	local p = state.prompt
	p:SetAttribute("Needs", opts.key) -- (without it, E says so at once: client/Needs)
	p.Triggered:Connect(function(player)
		if state.unlocked or not canUse(player, part) then
			return
		end
		if opts.key and not Game.Items.has(player, opts.key) then
			notify(
				player,
				opts.lockedText or ("Locked. It needs " .. itemName(opts.key) .. "."),
				Color3.fromRGB(255, 200, 120)
			)
			Net.Event:FireAllClients("Sfx", "LockRattle", part.Position, { Volume = 0.6 })
			return
		end
		if opts.key and opts.consume ~= false then
			Game.Items.take(player, opts.key)
		end
		state.unlocked = true
		p.Enabled = false
		Net.Event:FireAllClients("Sfx", "Unlock", part.Position, { Volume = 0.7 })
		Game.Noise.emit(part.Position, 14, "Unlock", player)
		if opts.onUnlock then
			task.spawn(opts.onUnlock, player)
		end
	end)
	onReset(group, function()
		state.unlocked = false
		p.Enabled = true
		if opts.onReset then
			opts.onReset()
		end
	end, part)
	return state
end

-- A hinged door. `door` is a BasePart or Model (anchored); `hinge` is the world CFrame it turns
-- around (Y axis). opts: { group, angle = 100 (degrees), time = 0.9, label = "Door",
--   key = "Key_X"? (locked until used), lockedText?, consume?, startOpen = false, noise = 16,
--   oneWay = false (can't be closed again),
--   inside = Vector3? (a world direction from the door into what it guards: a locked door
--   opens from that side with no key, the latch's on the inside) }
-- Returns its state: open, locked, busy, prompt, part (the leaf), model, unlock(), onReset?,
--   set(open, from: Vector3?) (`from`: where whoever's opening it stands: it opens away from
--   there; none given, from the nearest player close by), use(player) (as their E on its prompt), and side
--   (1: open the way it was built to; -1: the other way).
function Search.door(door: Instance, hinge: CFrame, opts: { [string]: any })
	local group = opts.group or "default"
	local pivotPart = if door:IsA("BasePart") then door else (door :: Model).PrimaryPart
	assert(pivotPart, "Search.door needs a BasePart or a Model with a PrimaryPart")
	local angle = math.rad(opts.angle or 100)
	-- Swung by every client locally (server/Motion): smooth, and the leaf's window, knob and
	-- kick plate never drift apart mid-swing.
	local swingH = Motion.hinge(door :: any, hinge)
	local state = { open = false, locked = opts.key ~= nil, busy = false }
	local swingSeq = 0
	local p = prompt(pivotPart, "Open", opts.label or "Door", opts.hold or 0)
	-- (For a night's own tools, Career's lockpick and axe: the door's E prompt, its parts, a way to
	-- drop the lock without a key, and `state.onReset` (when a night sets it) run after a reset.)
	local doorState = state :: any
	doorState.prompt = p
	doorState.part = pivotPart
	doorState.model = door
	-- The latch (the owner, 2026-12-14: "if there's a door, and we get inside were the door was
	-- guarding, then we can open it from the inside, any door, either from a house, a room, etc").
	-- A door built with `inside` is unlocked by whoever stands on that side of it: through a
	-- window, a hole in the wall, another door. The prompt carries the side for the client (a
	-- night's own prompt over the door's, Career's lockpick, steps aside there: client Carry).
	local inside: Vector3? = if typeof(opts.inside) == "Vector3" then opts.inside else nil
	if inside then
		p:SetAttribute("Inside", inside)
		p:SetAttribute("InsideAt", hinge.Position)
	end
	local function onInside(player: Player): boolean
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		return inside ~= nil
			and root ~= nil
			and root:IsA("BasePart")
			and (root.Position - hinge.Position):Dot(inside) > INSIDE_MIN
	end
	function doorState.unlock()
		state.locked = false
		p:SetAttribute("Needs", nil)
	end
	-- Which way it opens for somebody at `from` (SWING): 1 as built, -1 the other way.
	doorState.side = 1
	local leafRel = hinge:ToObjectSpace(pivotPart.CFrame)
	local function sideFor(from: Vector3?): number
		local at = from
		if not at then
			local best = SWING.near
			for _, pl in Players:GetPlayers() do
				local c = pl.Character
				local root = c and c:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					local d = (root.Position - pivotPart.Position).Magnitude
					if d < best then
						best, at = d, root.Position
					end
				end
			end
		end
		local arm = Vector3.new(leafRel.Position.X, 0, leafRel.Position.Z)
		if not at or arm.Magnitude < 0.05 then
			return 1
		end
		-- (In the hinge's own space: the leaf runs out along `arm`, `normal` is the door's face.)
		local normal = arm.Unit:Cross(Vector3.yAxis)
		local built = (CFrame.Angles(0, angle, 0) * leafRel.Position):Dot(normal)
		local stood = hinge:PointToObjectSpace(at):Dot(normal)
		if math.abs(stood) < 0.05 or (stood > 0) ~= (built > 0) then
			return 1 -- (it's built to open away from them)
		end
		-- The other way: is the leaf's arc clear of everything that stands still?
		local size = pivotPart.Size
		local alongX = size.X >= size.Z
		local wide = if alongX then size.X else size.Z
		local toHinge = leafRel:Inverse().Position
		local far = if (if alongX then toHinge.X else toHinge.Z) > 0 then -1 else 1 -- (the leaf's free end)
		local span = wide - SWING.hinge
		local tall = size.Y - SWING.lift - SWING.drop
		if span < 0.5 or tall < 0.5 then
			return 1
		end
		local mid = far * (wide / 2 - span / 2)
		local thick = math.max(SWING.thick, math.min(size.X, size.Z))
		local box = if alongX then Vector3.new(span, tall, thick) else Vector3.new(thick, tall, span)
		local shift = CFrame.new(if alongX then mid else 0, (SWING.lift - SWING.drop) / 2, if alongX then 0 else mid)
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { door }
		params.RespectCanCollide = true
		for _, share in SWING.steps do
			local cf = hinge * CFrame.Angles(0, -angle * share, 0) * leafRel * shift
			for _, q in workspace:GetPartBoundsInBox(cf, box, params) do
				if q.Anchored then
					return 1
				end
			end
		end
		return -1
	end
	local function swing(open: boolean, player: Player?, from: Vector3?)
		state.open = open
		state.busy = true
		p.ActionText = if open then "Close" else "Open"
		if open and opts.oneWay then
			p.Enabled = false
		end
		local time = opts.time or 0.9
		local goal = 0
		if open then
			if Motion.NO_SHOVE then
				local c = player and player.Character
				local root = c and c:FindFirstChild("HumanoidRootPart")
				doorState.side = sideFor(from or (if root and root:IsA("BasePart") then root.Position else nil))
			end
			goal = angle * doorState.side
		end
		swingH.to(goal, time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local my = swingSeq + 1
		swingSeq = my
		task.delay(time, function()
			if swingSeq == my then
				state.busy = false
			end
		end)
		Net.Event:FireAllClients("Sfx", opts.sound or "DoorCreak", pivotPart.Position, { Volume = 0.7 })
		if player then
			Game.Noise.emit(pivotPart.Position, opts.noise or 16, "Door", player)
		end
	end
	local function use(player: Player)
		if state.busy or not canUse(player, pivotPart) then
			return
		end
		if state.locked then
			if onInside(player) then
				state.locked = false
				p:SetAttribute("Needs", nil)
				Net.Event:FireAllClients("Sfx", "Unlock", pivotPart.Position, { Volume = 0.5 })
			elseif opts.key and Game.Items.has(player, opts.key) then
				if opts.consume ~= false then
					Game.Items.take(player, opts.key)
				end
				state.locked = false
				p:SetAttribute("Needs", nil)
				Net.Event:FireAllClients("Sfx", "Unlock", pivotPart.Position, { Volume = 0.7 })
				if opts.onUnlock then
					task.spawn(opts.onUnlock, player)
				end
			else
				notify(
					player,
					opts.lockedText or ("Locked. It needs " .. itemName(opts.key) .. "."),
					Color3.fromRGB(255, 200, 120)
				)
				Net.Event:FireAllClients("Sfx", "LockRattle", pivotPart.Position, { Volume = 0.6 })
				return
			end
		end
		swing(not state.open, player)
	end
	p.Triggered:Connect(use)
	doorState.use = use
	function state.set(open: boolean, from: Vector3?)
		if state.open ~= open then
			swing(open, nil, from)
		end
	end
	p:SetAttribute("Needs", opts.key) -- (locked: E says what it needs at once, client/Needs)
	onReset(group, function()
		state.locked = opts.key ~= nil
		p:SetAttribute("Needs", opts.key)
		state.busy = false
		state.open = opts.startOpen == true
		p.Enabled = true
		p.ActionText = if state.open then "Close" else "Open"
		swingSeq += 1
		doorState.side = 1
		swingH.set(if state.open then angle else 0)
		if typeof(doorState.onReset) == "function" then
			local ok, err = pcall(doorState.onReset)
			if not ok then
				warn("[Search] door onReset:", err)
			end
		end
		swingH.rest() -- (after onReset: a leaf broken mid-swing was hidden as the ghost it was then)
	end, door)
	if opts.startOpen then
		swingH.set(angle)
		state.open = true
		p.ActionText = "Close"
	end
	return state
end

-- Put a group back to its round-start state: containers closed and empty (call fill after),
-- locks locked, doors shut.
function Search.reset(group: string)
	for _, c in containers[group] or {} do
		c.searched = false
		c.contents = nil
		c.prompt.Enabled = true
		c.part:SetAttribute("Searched", false)
		if c.lid and c.lidHome then
			Motion.snap(c.lid, c.lidHome)
		end
	end
	for _, fn in resetters[group] or {} do
		fn()
	end
end

-- Forget a group's containers, locks and doors whose part (or door model) has been destroyed: a
-- night that rebuilds its map (Career's town, a new one every heist) calls this between tearing
-- the old one down and building the next, so Search.reset never reaches for dead doors. Live ones
-- stay. Returns how many went.
function Search.prune(group: string): number
	local n = 0
	local list = containers[group]
	if list then
		for i = #list, 1, -1 do
			if not list[i].part:IsDescendantOf(game) then
				table.remove(list, i)
				n += 1
			end
		end
	end
	local fns = resetters[group]
	if fns then
		for i = #fns, 1, -1 do
			local owner = owners[fns[i]]
			if owner and not owner:IsDescendantOf(game) then
				owners[fns[i]] = nil
				table.remove(fns, i)
				n += 1
			end
		end
	end
	return n
end

function Search.init(game_)
	Game = game_
end

return Search
