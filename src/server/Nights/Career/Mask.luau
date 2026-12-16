-- ModuleScript → Server.Nights.Career.Mask
-- The monster mask, worn (2026-12-16, shared Nights/Career's MONSTER_MASK; the owner: "add another
-- wearable item to the game, a monster mask, when you were this, all monsters are passive to you
-- and wont attack unless you attack first ... you can wear it at all times in your inventory like
-- how you attach the jetpack or helicopter"). Server Career/MaskLooks builds it; client
-- Career/Mask has the square and keeps it out of the wearer's own first-person view.
--   • Its hotbar square is a switch (UI/Hotbar.addSwitch, as a pack's): a press asks here ("Drive"
--     { career = "Mask", act = "toggle" }) and nothing changes hands. On: player attr CareerMask
--     true (Shared.maskOn: what everything else asks), and the model CareerMaskWorn welded to the
--     head of the body they have, for everyone to see. Off: both gone.
--   • Put on and taken off anywhere in a Career round, base camp too, by anyone who brings it
--     (Shared.brings: owned, and not left at base). Refused, with the square's blink and no words,
--     when it isn't on you, you're not alive in the round, or your hands aren't free (BLOCKERS).
--   • It stays on: through whatever you hold, a pack on your back, a new body (it's put on the
--     new head) and from one job to the next. It comes off by itself only when it's not on you
--     any more (left at base, lost, a brawl: Shared.Brawl.Leave) or you're out of the career
--     session (the lobby). Never saved: a new session starts with it off.
--   • What it does is not here. Server Career/Creatures asks Shared.maskOn for every creature
--     (Creatures.letsBe, its "The monster mask" block) and server/Minions asks Creatures.
-- Studio: `night career mask [state | on | off]`: the first player's mask (owned, on them, worn)
-- and every creature near them: passive to them or not, and why. on / off: put on and taken off
-- from here, by the square's own rule.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local MaskLooks = require(script.Parent.MaskLooks)

local Mask = {}

local M: any = Shared.Mask -- (nil: MONSTER_MASK is off, and this part isn't listed)
local DRESS_EVERY = 0.5 -- s between looks at what's on everyone's face
local TOGGLE_GAP = 0.3 -- s between one player's presses
local BLOCKERS = { "CareerDowned", "CareerCuffing", "Grabbed", "InCutscene" } -- (your hands aren't free)
local NEAR = 250 -- studs: `career mask` lists the creatures this close
local ROWS = 14 -- ...and this many of them, the nearest

type Worn = { char: Model, head: BasePart, size: Vector3, model: Model, weld: Weld }

local Game: any = nil
local ctx: any = nil
local inited = false
local worn: { [Player]: Worn } = {}
local since: { [Player]: number } = {}
local lastAct: { [Player]: number } = {}
local lastWhat: { [Player]: string } = {}
local denied: { [Player]: number } = {}

-- Helpers ------------------------------------------------------------------------------------------

local function phase(): string?
	if ctx and typeof(ctx.phase) == "function" then
		local ok, p = pcall(ctx.phase)
		return if ok then p else nil
	end
	return Net.gameState():GetAttribute("CareerPhase")
end

local function bodyOf(p: Player): (Model?, Humanoid?, BasePart?)
	local c = p.Character
	if not c then
		return nil, nil, nil
	end
	return c, c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Why `p` can't have it on at all right now (nil: they can): the rule that takes it off, too.
local function unfit(p: Player): string?
	if Net.gameState():GetAttribute("Mode") ~= "Career" or phase() == nil or not Shared.inRound(p) then
		return "not in a career session"
	elseif not Shared.owns(p, M.id) then
		return "not owned"
	elseif not Shared.brings(p, M.id) then
		return "not on you (left at base, or lost)"
	end
	return nil
end

-- ...and why its switch won't take this moment (nil: it will).
local function blocked(p: Player): string?
	local why = unfit(p)
	if why then
		return why
	end
	local _, h = bodyOf(p)
	if p:GetAttribute("Status") ~= "Alive" or not h or h.Health <= 0 then
		return "not alive in the round"
	end
	for _, a in BLOCKERS do
		if p:GetAttribute(a) then
			return a
		end
	end
	return nil
end

-- On your face -------------------------------------------------------------------------------------

local function undress(p: Player)
	local w = worn[p]
	if not w then
		return
	end
	worn[p] = nil
	w.model:Destroy()
end

-- What's on `p`'s face made what it should be: the mask while it's on, built to the head they have.
local function dress(p: Player)
	local c, h = bodyOf(p)
	local want = c ~= nil and Shared.maskOn(p)
	local w = worn[p]
	if
		w
		and (
			not want
			or w.char ~= c
			or w.model.Parent ~= c
			or w.head.Parent ~= c
			or w.weld.Parent == nil
			or w.weld.Part0 ~= w.head
			or (h ~= nil and h.Health > 0 and w.head.Size ~= w.size) -- (the avatar's own scale, loaded late)
		)
	then
		undress(p)
		w = nil
	end
	if w or not want or not c or not h or h.Health <= 0 then
		return
	end
	local stale = c:FindFirstChild(M.Worn)
	if stale then
		stale:Destroy()
	end
	local fit, head = MaskLooks.fitOf(c)
	if not fit or not head then
		return
	end
	local ok, model, mount = pcall(MaskLooks.build, fit)
	if not ok or not model or not mount then
		warn("[Career/Mask] build failed:", model)
		return
	end
	model.Name = M.Worn
	model:PivotTo(head.CFrame)
	local weld = Instance.new("Weld")
	weld.Name = "AccessoryWeld" -- (torn apart, it stays on the head: Survivors.ripApart spares these)
	weld.Part0 = head
	weld.Part1 = mount
	weld.Parent = mount
	model.Parent = c
	worn[p] = { char = c, head = head, size = head.Size, model = model, weld = weld }
end

-- A still copy, for the pictures (the hotbar's square, the store, the inventory, the bag: client
-- UI/ItemView shows ReplicatedStorage.ItemModels.<id>, seen from its +X side) and for one that's
-- dropped (Career/Storage.gearModel): under its hotbar id and its gear id, its face turned to the
-- view and a little aside.
local function publish()
	local folder = ReplicatedStorage:FindFirstChild("ItemModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ItemModels"
		folder.Parent = ReplicatedStorage
	end
	for _, name in { M.id, M.item } do
		if folder:FindFirstChild(name) then
			continue
		end
		local ok, model = pcall(MaskLooks.build, nil)
		if not ok or not model then
			warn("[Career/Mask] no picture of the mask:", model)
			break
		end
		model.Name = name
		model:PivotTo(CFrame.Angles(0, math.rad(-62), 0))
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		model.Parent = folder
	end
end

-- On and off ---------------------------------------------------------------------------------------

local function set(p: Player, on: boolean, why: string)
	if Shared.maskOn(p) == on then
		return
	end
	lastWhat[p] = why
	since[p] = if on then os.clock() else nil
	p:SetAttribute(M.Attr, if on then true else nil)
	local _, _, root = bodyOf(p)
	if root then
		-- (cloth and a strap: quiet, heard from close by)
		Net.Event:FireAllClients(
			"Sfx",
			"Pickup",
			root,
			{ Volume = 0.3, PlaybackSpeed = if on then 0.85 else 1.1, RollOffMaxDistance = 30 }
		)
	end
	local ok, err = pcall(dress, p)
	if not ok then
		warn("[Career/Mask] dress:", err)
	end
end

-- A press that didn't take: no words, a dull click and the square's blink (the client's).
local function deny(p: Player, why: string)
	lastWhat[p] = "refused: " .. why
	denied[p] = (denied[p] or 0) + 1
	p:SetAttribute(M.Denied, denied[p])
	local _, _, root = bodyOf(p)
	if root then
		Net.Event:FireClient(p, "Sfx", "Click", root, { Volume = 0.4, PlaybackSpeed = 0.45 })
	end
end

-- The square pressed (or `to`: on or off, from the debug command).
local function toggle(p: Player, to: boolean?): (boolean, string)
	local on = Shared.maskOn(p)
	local want = if to == nil then not on else to
	if want == on then
		return true, if on then "on already" else "off already"
	end
	local why = blocked(p)
	if why then
		deny(p, why)
		return false, why
	end
	set(p, want, if want then "on" else "off")
	return true, if want then "on" else "off"
end

function Mask.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "Mask" then
		return nil
	end
	if value.act == "toggle" then
		local t = os.clock()
		if t - (lastAct[player] or -99) < TOGGLE_GAP then
			return true
		end
		lastAct[player] = t
		toggle(player, nil)
	end
	return true
end

-- Contract ------------------------------------------------------------------------------------------

function Mask.init(game_: any, _out: any?, context: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	ctx = context
	if not M then
		return -- (MONSTER_MASK is off: nothing to wear)
	end
	publish()
	Players.PlayerRemoving:Connect(function(p)
		undress(p)
		since[p], lastAct[p], lastWhat[p], denied[p] = nil, nil, nil, nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < DRESS_EVERY then
			return
		end
		acc = 0
		for _, p in Players:GetPlayers() do
			if Shared.maskOn(p) then
				local why = unfit(p)
				if why then
					set(p, false, "off: " .. why)
				end
			end
			local ok, err = pcall(dress, p)
			if not ok then
				warn("[Career/Mask] dress:", err)
			end
		end
	end)
end

-- (No `stop` and no `clear`: Career/Session calls those at every 7 AM, and the mask stays on from
-- one job to the next. The session's end is the keeper's, above: nobody's in a career round.)

function Mask.onPlayerRespawned(player: Player)
	undress(player) -- (the old body's; the new head gets its own at the next look)
end

-- Studio -------------------------------------------------------------------------------------------

local function yn(v: boolean): string
	return if v then "yes" else "no"
end

-- `p`'s mask, and the creatures near them: which let them be, and why the others don't.
local function report(p: Player): string
	local on = Shared.maskOn(p)
	local lines = {
		string.format(
			"mask (%s): owned %s · on them %s · worn %s%s · model on the head %s · last: %s",
			p.Name,
			yn(Shared.owns(p, M.id)),
			yn(Shared.brings(p, M.id)),
			yn(on),
			if on and since[p] then string.format(" (%d s)", os.clock() - since[p]) else "",
			yn(worn[p] ~= nil),
			lastWhat[p] or "nothing yet"
		),
	}
	local mod = script.Parent:FindFirstChild("Creatures")
	local ok, creatures = pcall(function()
		return if mod then require(mod) :: any else nil
	end)
	local _, _, root = bodyOf(p)
	if not ok or typeof(creatures) ~= "table" or typeof(creatures.maskWhy) ~= "function" or not root then
		table.insert(lines, "no creatures to ask (no body, or Career/Creatures isn't loaded)")
		return table.concat(lines, "\n")
	end
	local rows: { { d: number, s: string } } = {}
	local passive, total = 0, 0
	for model, info in creatures.tracked() do
		local at = model.Parent and model.PrimaryPart
		if not at or model:GetAttribute("MinionState") == "Dead" then
			continue
		end
		local d = (at.Position - root.Position).Magnitude
		if d > NEAR then
			continue
		end
		total += 1
		local lets, why = creatures.maskWhy(model, p)
		if lets then
			passive += 1
		end
		local doing = if Game and Game.Minions then Game.Minions.describe(model) else nil
		table.insert(rows, {
			d = d,
			s = string.format(
				"  %-12s %4d studs · %s · %s: %s",
				tostring(info.key),
				d,
				doing or tostring(model:GetAttribute("MinionState")),
				if lets then "PASSIVE" else "NOT passive",
				why
			),
		})
	end
	table.sort(rows, function(a, b)
		return a.d < b.d
	end)
	table.insert(lines, string.format("creatures within %d studs: %d, passive to them %d", NEAR, total, passive))
	for i = 1, math.min(#rows, ROWS) do
		table.insert(lines, rows[i].s)
	end
	if #rows > ROWS then
		table.insert(lines, string.format("  ... and %d more, farther off", #rows - ROWS))
	end
	return table.concat(lines, "\n")
end

function Mask.debug(d: { [string]: any })
	d.mask = function(player: Player, arg: any): string
		if not M then
			return "no mask in this build (MONSTER_MASK is off: shared Nights/Career)"
		end
		local what = string.lower(string.match(tostring(arg or ""), "^%s*(%a*)") or "")
		if what == "on" or what == "off" then
			local ok, why = toggle(player, what == "on")
			return (if ok then why else "can't: " .. why) .. "\n" .. report(player)
		elseif what == "" or what == "state" then
			return report(player)
		end
		return "career mask [state | on | off]"
	end
end

return Mask
