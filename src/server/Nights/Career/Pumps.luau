-- ModuleScript → Server.Nights.Career.Pumps
-- The gas station's fuel pumps going up (docs/CAREER.md). Neighborhood/GasStation builds each pump
-- as one Model tagged "CareerPump" (the stocked Career/GasPump, or its own parts); the pumps under
-- one parent are one forecourt (four, on two islands).
--   • What sets one off, on a job: a player's rounds (any gun), a fire staff's bolts, napalm
--     globs, the flamethrower's stream, a fireball, all through server/Gun's carTarget: the tag
--     makes a pump a "Car" to Gun.cast, and Gun.carHit lands here. Not the first one (2026-12-13,
--     the owner: "gas station pumps shouldnt explode in one bullet, maybe 3 to 5"): each pump
--     takes HITS of them, its own number picked at its first, and says how it stands in the attr
--     CarHP (1 down to 0: client/CarHealth's bar over it, as over a car). A hit worth AT_ONCE or
--     more (a fireball) is all it takes. Never a blow
--     by hand: the bat's and the axe's reach it the same way, and are told by what's in the
--     attacker's hands (Items.equipped). A blast within BLAST_REACH of one (Grenades.onExplode: a
--     grenade, a car going up, a fireball beside it) lights it too: it goes a CHAIN later.
--   • The blast, whoever set it off's: Grenades.explode × BLAST (people dead close and flat further
--     out, the crew thrown, creatures and the teacher hurt, glass out, the cars round it by
--     Career/Wrecks, Noise "Explosion", the police alerted), a fireball's look on top of the
--     blast's own ("FireBlast": client/Flame), the canopy and what stands under it torn loose
--     (Career/Demolish: put back in the morning, as all it tears), and burning fuel FIRE_RADIUS
--     round its foot for FIRE_TIME (a pool of fire, Flame.spill: creatures alight, never the crew).
--   • What's left: a black husk where it stood (no texture, nothing lit), burning FIRE_TIME
--     (Flame.burn), attr Blown. A pump blows once.
--   • The chain: the rest of the forecourt goes up in turn, nearest first, each CHAIN (0.25-0.6 s)
--     after the one before. One chain is one hit on a player: whoever an earlier blast of it caught
--     is spared by the rest (Grenades' opts.spare; its own BlastAt grace is 1.5 s).
--   • Whole again: every heist's town is a new one (Session's rebuild), pumps and all. A town
--     that's kept (a session ended on a job, a rebuild that failed) gets them back at 7 AM and at
--     the next job's start: each husk swapped for the copy taken as it blew (clear() runs before
--     any teardown, so no copy outlives its town).
--   Pumps.blow(model, by?) -> went up · Debug: `night pump` (the nearest: how far, whole / lit /
--   blown, how its forecourt stands) · `night pump boom` (the nearest whole one, as if you'd shot it).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Pumps = {}

local TAG = "CareerPump" -- (Neighborhood/GasStation's)
local BLAST = 2.5 -- × a grenade's radii (a car going up is 2.2, a fireball 2.5)
local BLAST_REACH = 10 -- studs from its middle: another blast this near lights it
local HITS = { 3, 5 } -- rounds (bolts, globs, ticks of the stream) a pump takes before it goes up
local AT_ONCE = 30 -- what a hit's worth (Gun.carHit's amount) from which one's enough: a fireball's 45
local CHAIN = { 0.25, 0.6 } -- seconds from one pump to the next
local CAUGHT_SLACK = 0.25 -- s: whoever the blast that lit a pump caught counts as caught by its chain
local FIRE_RADIUS = 12 -- studs of burning fuel round its foot, and the fireball's look
local FIRE_TIME = 60 -- seconds the fuel and the husk burn
local IGNITE_DAMAGE = 2 -- to a creature in the fire, before the burn
-- The forecourt torn loose (Demolish.blast): centred this far over the pump's foot, just under the
-- canopy (a part that long only goes from close in: Demolish's BIG_REACH) with the island still in
-- reach, and short of the shop.
local DEMOLISH_UP = 12
local DEMOLISH_RADIUS = 15
local DEMOLISH_PARTS = 40 -- a pump, at the most (0: nothing's torn loose)
local MELEE = { Bat = true, CareerAxe = true } -- (Items.equipped: a blow by hand)
local CHAR = Color3.fromRGB(30, 25, 22) -- (server/Flame's)

local Game: any = nil
local Flame: any = nil
local inited = false
local gs = Net.gameState()
local rng = Random.new()
local job = 0 -- (a job's start and end: no fuse still burning goes off)
local lit: { [Model]: number } = {} -- its turn's coming (when its chain began, server time)
local spares: { [Model]: Model } = {} -- a blown pump's copy, as it was (restore)
local struck: { [Model]: { n: number, need: number } } = {} -- the hits it's taken, of those it takes

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

-- Every pump out there.
local function pumps(): { Model }
	local list: { Model } = {}
	for _, m in CollectionService:GetTagged(TAG) do
		if m:IsA("Model") and m:IsDescendantOf(workspace) then
			table.insert(list, m)
		end
	end
	return list
end

-- The pumps on `model`'s forecourt (itself too): those under the same parent.
local function forecourt(model: Model): { Model }
	local list: { Model } = {}
	for _, m in pumps() do
		if m.Parent == model.Parent then
			table.insert(list, m)
		end
	end
	return list
end

local function isBlown(model: Model): boolean
	return model:GetAttribute("Blown") == true
end

local function whole(model: Model): boolean
	return model.Parent ~= nil and lit[model] == nil and not isBlown(model)
end

-- A pump's middle, and its foot (where it stands).
local function where(model: Model): (Vector3, Vector3)
	local box, size = model:GetBoundingBox()
	return box.Position, box.Position - Vector3.new(0, size.Y / 2, 0)
end

-- A blow by hand (the bat, the axe) is no spark.
local function byHand(by: Player?): boolean
	local Items = Game and Game.Items
	if not by or not Items or typeof(Items.equipped) ~= "function" then
		return false
	end
	local ok, id = pcall(Items.equipped, by)
	return ok and MELEE[id] == true
end

-- What's left of it: black all over, its texture and its screens gone.
local function husk(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			if d:IsA("MeshPart") then
				pcall(function()
					(d :: MeshPart).TextureID = ""
				end)
			end
			d.Color = CHAR
			d.Material = Enum.Material.Slate
		end
	end
end

-- The blast ------------------------------------------------------------------------------------------

local blow: (model: Model, by: Player?, t0: number?) -> ()

-- `model`'s turn comes `after` seconds from now, `by`'s doing (unless the job's over by then, or a
-- round gets to it first). `t0`: when its chain began (server time).
local function light(model: Model, by: Player?, after: number, t0: number)
	if not whole(model) then
		return
	end
	lit[model] = t0
	local mine = job
	task.delay(after, function()
		if mine ~= job or lit[model] == nil then
			return
		end
		local ok, err = pcall(blow, model, by, t0)
		if not ok then
			warn("[Career/Pumps] a pump's blast failed:", err)
		end
	end)
end

-- `model` goes up, `by`'s doing. `t0`: when its chain began, for one lit by another pump or by a
-- blast (nil: its own fuse's, if a round got to it first; else it's the first of a chain, now).
blow = function(model: Model, by: Player?, t0: number?)
	if isBlown(model) or not model.Parent then
		return
	end
	local chain = t0 or lit[model]
	lit[model] = nil
	struck[model] = nil
	model:SetAttribute("CarHP", nil) -- (whole, for the copy below; and no bar over a husk)
	local began = chain or workspace:GetServerTimeNow()
	local at, foot = where(model)
	-- (As it was, for a town that's kept: restore.)
	local okC, copy = pcall(model.Clone, model)
	if okC and typeof(copy) == "Instance" then
		spares[model] = copy
	end
	model:SetAttribute("Blown", true)
	husk(model)
	-- The rest of the forecourt, in turn, nearest first. (Lit before the blast: what it sets off
	-- below finds none of them whole.)
	local rest: { { m: Model, d: number } } = {}
	for _, m in forecourt(model) do
		if whole(m) then
			table.insert(rest, { m = m, d = ((where(m)) - at).Magnitude })
		end
	end
	table.sort(rest, function(a, b)
		return a.d < b.d
	end)
	local after = 0
	for _, e in rest do
		after += rng:NextNumber(CHAIN[1], CHAIN[2])
		light(e.m, by, after, began)
	end
	-- One chain, one hit: whoever an earlier blast of it caught is spared by this one.
	local spare: { Player } = {}
	if chain then
		for _, p in Players:GetPlayers() do
			local last = p:GetAttribute("BlastAt")
			if typeof(last) == "number" and last >= chain then
				table.insert(spare, p)
			end
		end
	end
	-- (Its own body is no wall to its blast, or to the fuel running out from under it: their rays
	-- skip what doesn't collide.)
	local solid: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then
			d.CanCollide = false
			table.insert(solid, d)
		end
	end
	local Grenades = sibling("Grenades")
	if Grenades and typeof(Grenades.explode) == "function" then
		local ok, err = pcall(Grenades.explode, at, by, { scale = BLAST, spare = spare })
		if not ok then
			warn("[Career/Pumps] the blast failed:", err)
		end
	end
	Net.Event:FireAllClients("FireBlast", foot + Vector3.new(0, 0.6, 0), FIRE_RADIUS, Vector3.yAxis, true)
	local F = Flame
	if F and typeof(F.spill) == "function" then
		pcall(F.spill, foot, by, { radius = FIRE_RADIUS, life = FIRE_TIME })
	end
	for _, d in solid do
		d.CanCollide = true
	end
	if F and typeof(F.igniteNear) == "function" then
		pcall(F.igniteNear, at, FIRE_RADIUS, by, { damage = IGNITE_DAMAGE })
	end
	if F and typeof(F.burn) == "function" then
		pcall(F.burn, model, FIRE_TIME, { count = 2, rate = 40, size = 4, range = 36, smoke = true })
	end
	local Demolish = sibling("Demolish")
	if DEMOLISH_PARTS > 0 and Demolish and typeof(Demolish.blast) == "function" then
		local ok, err = pcall(
			Demolish.blast,
			foot + Vector3.new(0, DEMOLISH_UP, 0),
			by,
			{ radius = DEMOLISH_RADIUS, cap = DEMOLISH_PARTS }
		)
		if not ok then
			warn("[Career/Pumps] the demolition failed:", err)
		end
	end
end

-- A player's weapon on a pump (server/Gun's carTarget: a round, a bolt, a glob, the stream, a
-- fireball; the bat and the axe too, which do nothing).
local function onHit(model: Model, amount: number, by: Player?)
	if not heist() or isBlown(model) or byHand(by) then
		return
	end
	local s = struck[model]
	if not s then
		s = { n = 0, need = rng:NextInteger(HITS[1], HITS[2]) }
		struck[model] = s
	end
	s.n += 1
	if s.n >= s.need or amount >= AT_ONCE then
		blow(model, by)
	else
		model:SetAttribute("CarHP", math.floor((1 - s.n / s.need) * 100 + 0.5) / 100)
	end
end

-- A blast (a grenade, a car going up, a fireball) at `pos`: the pumps beside it are lit.
local function onBlast(pos: Vector3, by: Player?)
	if not heist() then
		return
	end
	local t0 = workspace:GetServerTimeNow() - CAUGHT_SLACK
	for _, m in pumps() do
		if whole(m) and ((where(m)) - pos).Magnitude <= BLAST_REACH then
			light(m, by, rng:NextNumber(CHAIN[1], CHAIN[2]), t0)
		end
	end
end

-- Every blown pump whole again (a town that's kept): each husk swapped for the copy taken as it
-- blew; and no fuse still burning goes off.
local function restore()
	job += 1
	for model, copy in spares do
		if model.Parent then
			copy.Parent = model.Parent
			model:Destroy()
		else
			copy:Destroy() -- (its town's gone)
		end
	end
	table.clear(spares)
	table.clear(lit)
	-- (And the ones only shot at are as good as new.)
	for model in struck do
		if model.Parent then
			model:SetAttribute("CarHP", nil)
		end
	end
	table.clear(struck)
end

-- API ------------------------------------------------------------------------------------------------

-- `model` (a pump) goes up now, `by`'s doing, and its forecourt after it. False off a job, or for
-- one that's blown already.
function Pumps.blow(model: Model, by: Player?): boolean
	if
		typeof(model) ~= "Instance"
		or not model:IsA("Model")
		or not CollectionService:HasTag(model, TAG)
		or not model.Parent
		or isBlown(model)
		or not heist()
	then
		return false
	end
	blow(model, by)
	return isBlown(model)
end

function Pumps.init(game_: any, _out: any?, _ctx: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	local Server = script.Parent.Parent.Parent
	Flame = Game and Game.Flame
	if not Flame then
		local okF, f = pcall(require, Server.Flame)
		Flame = if okF and typeof(f) == "table" then f else nil
	end
	local Gun = Game and Game.Gun
	if not Gun then
		local okG, g = pcall(require, Server.Gun)
		Gun = if okG and typeof(g) == "table" then g else nil
	end
	if Gun and typeof(Gun.carTarget) == "function" then
		Gun.carTarget(TAG, onHit)
	else
		warn("[Career/Pumps] no Gun.carTarget: the pumps can't be shot")
	end
	local Grenades = sibling("Grenades")
	if Grenades and typeof(Grenades.onExplode) == "function" then
		Grenades.onExplode(onBlast)
	end
end

-- A job's start: the pumps as built.
function Pumps.start(_out: any?)
	restore()
end

-- 7 AM and a session's end (twice is fine), and before the town's torn down for the next.
function Pumps.clear()
	restore()
end

-- Studio helpers -------------------------------------------------------------------------------------

function Pumps.debug(d: { [string]: any })
	-- `night pump`: the nearest pump (how far; whole, lit or blown) and how its forecourt stands ·
	-- `night pump boom`: the nearest whole one goes up as if you'd shot it, whatever's in your hands
	-- (on a job), and the rest after it.
	d.pump = function(player: Player, arg: any): string
		local c = player.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r then
			return "no character"
		end
		local boom = string.lower(tostring(arg or "")) == "boom"
		local near: Model?, nearD = nil, math.huge
		for _, m in pumps() do
			local dist = ((where(m)) - r.Position).Magnitude
			if dist < nearD and (not boom or whole(m)) then
				near, nearD = m, dist
			end
		end
		if not near then
			return if boom then "no whole pump to blow" else "no pumps (no gas station in this town?)"
		end
		if boom then
			if not heist() then
				return "only on a job (career phase Heist)"
			elseif not Pumps.blow(near, player) then
				return "it wouldn't go up"
			end
		end
		local n, wholeN, litN, blownN = 0, 0, 0, 0
		for _, m in forecourt(near) do
			n += 1
			if isBlown(m) then
				blownN += 1
			elseif lit[m] ~= nil then
				litN += 1
			else
				wholeN += 1
			end
		end
		local hit = struck[near]
		return string.format(
			"%snearest pump %.0f studs off: %s · %d on its forecourt (%d whole, %d lit, %d blown)",
			if boom then "boom · " else "",
			nearD,
			if isBlown(near)
				then "blown"
				elseif lit[near] ~= nil then "lit"
				elseif hit then string.format("whole, hit %d of %d", hit.n, hit.need)
				else "whole",
			n,
			wholeN,
			litN,
			blownN
		)
	end
end

return Pumps
