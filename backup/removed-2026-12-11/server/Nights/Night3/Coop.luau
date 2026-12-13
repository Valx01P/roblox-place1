-- ModuleScript → Server.Nights.Night3.Coop
-- The plumbing behind Night 3's two-person obstacles, and handing things to a friend.
--
--   Coop.hold(prompt, opts)  a prompt you keep HELD (a winch, one end of a heavy bar, a primer
--                            bulb). It counts as "up" after `lift` seconds of holding and stays
--                            up while anyone keeps holding. Let go and it drops after `grace`
--                            seconds. Callers make the grace short when a friend is there to
--                            take over and long when you're on your own (the solo fallback:
--                            slower and riskier, never impossible).
--   Coop.alone(pos, me)      is nobody else alive within reach of this spot?
--   Coop.startHandover(...)  a prompt on every survivor: trigger it on a friend to give them
--                            whatever night item you're holding (the client only shows it to
--                            players holding one, and never on your own character).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Coop = {}

local Game
local HELP_RADIUS = 48

export type HoldOpts = {
	lift: number | (Player) -> number, -- seconds of holding before it counts as up
	grace: (Player) -> number, -- seconds it stays up after the last hand lets go
	canHold: ((Player) -> boolean)?,
	onBegin: ((Player, number) -> ())?, -- (player, lift seconds) someone took hold
	onEnd: ((Player, boolean) -> ())?, -- (player, still held by someone else) someone let go
	onUp: ((Player) -> ())?,
	onDown: (() -> ())?,
}

local handles: { any } = {}

-- True when no other living survivor is within `radius` of `pos`.
function Coop.alone(pos: Vector3, me: Player?, radius: number?): boolean
	for _, p in Game.Survivors.alivePlayers() do
		if p ~= me and not p:GetAttribute("Hidden") then -- a hiding friend can't help
			local r = Game.Survivors.root(p)
			if r and (r.Position - pos).Magnitude < (radius or HELP_RADIUS) then
				return false
			end
		end
	end
	return true
end

-- How many survivors are still alive.
function Coop.aliveCount(): number
	return #Game.Survivors.alivePlayers()
end

local function promptPos(prompt: ProximityPrompt): Vector3
	local parent = prompt.Parent
	if parent and parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent and parent:IsA("BasePart") then
		return parent.Position
	end
	return Vector3.zero
end

function Coop.hold(prompt: ProximityPrompt, opts: HoldOpts)
	-- It never "completes": it's held, not triggered.
	prompt.HoldDuration = 9999
	local h = {
		Prompt = prompt,
		up = false,
		holders = {} :: { [Player]: number },
		epoch = 0,
		by = nil :: Player?,
	}

	function h.count(): number
		local n = 0
		for _ in h.holders do
			n += 1
		end
		return n
	end

	function h.release(p: Player)
		if not h.holders[p] then
			return
		end
		h.holders[p] = nil
		local still = next(h.holders) ~= nil
		if opts.onEnd then
			opts.onEnd(p, still)
		end
		if not still and h.up then
			h.epoch += 1
			local my = h.epoch
			task.delay(opts.grace(p), function()
				if my == h.epoch and h.up and next(h.holders) == nil then
					h.up = false
					h.by = nil
					if opts.onDown then
						opts.onDown()
					end
				end
			end)
		end
	end

	function h.reset()
		h.epoch += 1
		table.clear(h.holders)
		h.up = false
		h.by = nil
	end

	-- Hands that died, left or walked off stop holding.
	function h.check()
		if next(h.holders) == nil then
			return
		end
		local at = promptPos(prompt)
		for p in table.clone(h.holders) do
			local r = p.Parent and Game.Survivors.isAlive(p) and Game.Survivors.root(p)
			if not r or (r.Position - at).Magnitude > prompt.MaxActivationDistance + 4 or not prompt.Enabled then
				h.release(p)
			end
		end
	end

	prompt.PromptButtonHoldBegan:Connect(function(p)
		if not prompt.Enabled or not Game.Survivors.isAlive(p) or (opts.canHold and not opts.canHold(p)) then
			return
		end
		local t = os.clock()
		h.holders[p] = t
		h.epoch += 1 -- a fresh hand cancels a pending drop
		local lift = if type(opts.lift) == "function" then opts.lift(p) else opts.lift
		if opts.onBegin then
			opts.onBegin(p, lift)
		end
		task.delay(lift, function()
			if h.holders[p] == t and not h.up then
				h.up = true
				h.by = p
				if opts.onUp then
					opts.onUp(p)
				end
			end
		end)
	end)
	prompt.PromptButtonHoldEnded:Connect(function(p)
		h.release(p)
	end)
	table.insert(handles, h)
	return h
end

-- Hand-over -------------------------------------------------------------------------------------

local handItems: { string } = {}
local handNames: { [string]: string } = {}
local handConns: { RBXScriptConnection } = {}
local handOn = false

local function attachHand(p: Player)
	local c = p.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if not root or root:FindFirstChild("N3Hand") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "N3Hand"
	prompt.ActionText = "Hand over"
	prompt.ObjectText = p.DisplayName
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.G
	prompt.GamepadKeyCode = Enum.KeyCode.DPadDown
	prompt.UIOffset = Vector2.new(0, -40)
	prompt.Parent = root
	CollectionService:AddTag(prompt, "N3Hand")
	prompt.Triggered:Connect(function(giver)
		if not handOn or giver == p or not Game.Survivors.isAlive(giver) or not Game.Survivors.isAlive(p) then
			return
		end
		local item = Game.Items.equipped(giver)
		if not table.find(handItems, item) or not Game.Items.has(giver, item) then
			Game.Nights.notify(giver, "Hold the item you want to give.")
			return
		end
		local n = Config.itemCount(giver, item)
		Game.Items.take(giver, item, n)
		Game.Items.give(p, item, n)
		local name = handNames[item] or item
		Game.Nights.notify(giver, "You gave " .. p.DisplayName .. " the " .. name .. ".")
		Game.Nights.notify(p, giver.DisplayName .. " handed you the " .. name .. ".")
		local r = Game.Survivors.root(p)
		if r then
			Net.Event:FireAllClients("Sfx", "N3Pickup", r.Position, { Volume = 0.8 })
		end
	end)
end

-- Turn hand-over on for this round: `items` are the night items that can change hands.
function Coop.startHandover(items: { string }, names: { [string]: string })
	Coop.stopHandover()
	handOn = true
	handItems = items
	handNames = names
	for _, p in Players:GetPlayers() do
		if Game.Survivors.isAlive(p) then
			attachHand(p)
		end
		table.insert(
			handConns,
			p.CharacterAdded:Connect(function()
				task.wait(0.5)
				if handOn and Game.Survivors.isAlive(p) then
					attachHand(p)
				end
			end)
		)
	end
end

-- A fresh body (back up after being caught): its own hand-over prompt, if it hasn't one yet.
function Coop.attach(p: Player)
	if handOn and Game.Survivors.isAlive(p) then
		attachHand(p)
	end
end

function Coop.stopHandover()
	handOn = false
	for _, c in handConns do
		c:Disconnect()
	end
	table.clear(handConns)
	for _, prompt in CollectionService:GetTagged("N3Hand") do
		prompt:Destroy()
	end
end

function Coop.reset()
	for _, h in handles do
		h.reset()
	end
end

function Coop.init(game_)
	Game = game_
	task.spawn(function()
		while true do
			task.wait(0.3)
			for _, h in handles do
				h.check()
			end
		end
	end)
end

return Coop
