-- ModuleScript → ServerScriptService.Server.Combo
-- Combination padlocks: a puzzle lock instead of a key. Its prompt opens the dial on that
-- player's screen (client UI/Combo); they roll the wheels and try a number. A wrong try rattles
-- the shackle (a little noise, so guessing at random is risky); the right one springs it.
-- The night picks this round's code (lock.set) and leaves the clue somewhere to be found.
--   local lock = Game.Combo.lock(part, { group = "Night1", label = "Coach's padlock", digits = 3,
--                                        hint = "Somebody wrote it down...", onOpen = fn(player, lock),
--                                        right = "Click...", wrong = "It doesn't give..." })
--   (`right` / `wrong`: the dial's line on a right / wrong try; a padlock's by default.)
--   lock.set("472")          (each round, after Game.Combo.reset(group))
-- Requests: "ComboTry" (id, code) from the client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Combo = {}

export type Lock = {
	id: number,
	part: BasePart,
	prompt: ProximityPrompt,
	group: string,
	label: string,
	digits: number,
	code: string,
	open: boolean,
	set: (code: string) -> (),
	reset: () -> (),
}

local REACH = 11 -- studs from the lock a try still counts from
local TRY_GAP = 0.7 -- seconds between tries
local WRONG_NOISE = 14

local Game
local locks: { [number]: Lock } = {}
local opts: { [number]: { [string]: any } } = {}
local lastTry: { [Player]: number } = {}
local nextId = 0

local function canUse(player: Player): boolean
	return Game.Survivors.isAlive(player)
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("InCutscene")
end

local function near(player: Player, part: BasePart): boolean
	local root = Game.Survivors.root(player)
	return root ~= nil and (root.Position - part.Position).Magnitude <= REACH
end

local function sfx(name: string, at: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

function Combo.lock(part: BasePart, o: { [string]: any }): Lock
	nextId += 1
	local id = nextId
	local digits = math.clamp(o.digits or 3, 1, 6)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ComboPrompt"
	prompt.ActionText = "Try the combination"
	prompt.ObjectText = o.label or "Combination lock"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = part
	local lock: Lock
	lock = {
		id = id,
		part = part,
		prompt = prompt,
		group = o.group or "default",
		label = o.label or "Combination lock",
		digits = digits,
		code = string.rep("0", digits),
		open = false,
		set = function(code: string)
			lock.code = string.sub(string.rep("0", digits) .. code, -digits)
		end,
		reset = function()
			lock.open = false
			prompt.Enabled = true
			part:SetAttribute("ComboOpen", nil)
		end,
	}
	locks[id] = lock
	opts[id] = o
	part:SetAttribute("ComboLock", id)
	prompt.Triggered:Connect(function(player)
		if lock.open or not canUse(player) then
			return
		end
		Net.Event:FireClient(player, "ComboOpen", id, lock.label, digits, o.hint or "", part)
	end)
	return lock
end

-- Every lock in the group closed again (the night sets new codes after).
function Combo.reset(group: string)
	for _, lock in locks do
		if lock.group == group then
			lock.reset()
		end
	end
end

-- Open it from code (a cutscene, a debug helper).
function Combo.force(lock: Lock, player: Player?)
	if lock.open then
		return
	end
	lock.open = true
	lock.prompt.Enabled = false
	lock.part:SetAttribute("ComboOpen", true)
	sfx("Unlock", lock.part.Position, { Volume = 0.8, PlaybackSpeed = 1.15 })
	local o = opts[lock.id]
	if o and o.onOpen then
		task.spawn(o.onOpen, player, lock)
	end
end

function Combo.onRequest(player: Player, action: string, id: any, code: any)
	if action ~= "ComboTry" then
		return
	end
	local lock = locks[tonumber(id) or -1]
	if not lock or lock.open or typeof(code) ~= "string" then
		return
	end
	if #code ~= lock.digits or not string.match(code, "^%d+$") then
		return
	end
	if not canUse(player) or not near(player, lock.part) then
		Net.Event:FireClient(player, "ComboResult", lock.id, false, true)
		return
	end
	local now = os.clock()
	if now - (lastTry[player] or 0) < TRY_GAP then
		return
	end
	lastTry[player] = now
	local o = opts[lock.id] or {}
	if code == lock.code then
		Net.Event:FireClient(player, "ComboResult", lock.id, true, false, o.right)
		Combo.force(lock, player)
	else
		Net.Event:FireClient(player, "ComboResult", lock.id, false, false, o.wrong)
		sfx("LockRattle", lock.part.Position, { Volume = 0.7, PlaybackSpeed = 1.1 + math.random() * 0.15 })
		Game.Noise.emit(lock.part.Position, WRONG_NOISE, "Lock", player)
	end
end

function Combo.init(game_)
	Game = game_
	Players.PlayerRemoving:Connect(function(player)
		lastTry[player] = nil
	end)
end

return Combo
