-- ModuleScript → Server.Nights.Night4.Gnomes
-- The director's lawn gnomes (Game.Minions kind "Gnome", EnemyRig body "Gnome", 2.5 tall): a few
-- grinning ornaments on Walt Pruitt's front lawn and a couple more along the cabin row. They
-- stand there like the ornaments they are until something wakes them:
--   Lawn    the director's office is disturbed (his wall safe opens, or his PA goes dead)
--   Cabins  someone reads a colour-war banner
-- After that they move only while nobody is looking at them. A gnome inside any survivor's view
-- (where their character faces, pitched by the LookPitch attribute, roughly the screen; light on
-- or off) with a clear line to it stops dead, mid-step (Frozen). Four bat hits shatter one. Ankle
-- bites. Silent (no shriek): what you hear is a ceramic base scraping on the path behind you.
--   Co-op: one keeps them in view while another walks past or bats them.
--   Solo:  walk backwards and keep them in front of you; or smash the ornaments before they wake.
--
-- Gnomes.build(root, out)  keeps trees off their spots (before World.finish)
-- Gnomes.define(game)      the Minions kind;  Gnomes.reset(diff) per round
-- Gnomes.spawnAll()        stands them out (once a round: Objectives, when Part 2 starts)
-- Gnomes.wake(group)       "Lawn" | "Cabins"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Kit = require(script.Parent.Kit)
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)

local Gnomes = {}

local KIND = "Gnome"
Gnomes.KIND = KIND

local V2 = Vector2.new
local V3 = Vector3.new

-- Night-local spots. Lawn: either side of the porch and out on the grass between the two paths
-- that fan out from the director's front steps (door at (-504, -410)). Cabins: in the gaps
-- between the team cabins, by the path.
local SPOTS = {
	Lawn = {
		focus = V2(-504, -410), -- (when they wake they turn to the front door)
		face = V2(0, -1),
		list = { V2(-504, -425), V2(-516, -413), V2(-492, -413), V2(-512, -431), V2(-496, -431) },
	},
	Cabins = {
		focus = nil, -- (they turn to whoever's nearest)
		face = V2(0, -1),
		list = { V2(115, -391), V2(255, -391) },
	},
}
local COUNT = {
	Easy = { Lawn = 3, Cabins = 1 },
	Medium = { Lawn = 4, Cabins = 2 },
	Hard = { Lawn = 5, Cabins = 2 },
}

-- What counts as "looking at it": inside the view (about a 16:9 screen at the default field of
-- view), close enough to make out, with a clear line from the eyes.
local TAN_H = math.tan(math.rad(50))
local TAN_V = math.tan(math.rad(36))
local VIEW_RANGE = 110

local Game: any = nil
local counts = COUNT.Medium
local spawned = false
local woke: { [string]: boolean } = {}
type Gnome = { group: string, awake: boolean, frozen: boolean }
local gnomes: { [Model]: Gnome } = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function sfx(name: string, pos: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, pos, props)
end

local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end

-- Is anyone looking at it?
local function watched(m: Model, root: BasePart): boolean
	local head = m:FindFirstChild("Head")
	local top = if head and head:IsA("BasePart") then head.Position else root.Position + V3(0, 1, 0)
	local mid = root.Position
	local minions = workspace:FindFirstChild("Minions")
	for _, p in Game.Survivors.alivePlayers() do
		if p:GetAttribute("Hidden") then
			continue
		end
		local c = p.Character
		local eye = c and c:FindFirstChild("Head")
		local r = Game.Survivors.root(p)
		if not eye or not eye:IsA("BasePart") or not r then
			continue
		end
		local from = eye.Position
		if (top - from).Magnitude > VIEW_RANGE then
			continue
		end
		-- The view: facing (flat) pitched by LookPitch.
		local h = flat(r.CFrame.LookVector)
		h = if h.Magnitude > 0.01 then h.Unit else Vector3.zAxis
		local pitch = p:GetAttribute("LookPitch")
		pitch = if typeof(pitch) == "number" then pitch else 0
		local f = (h * math.cos(pitch) + V3(0, math.sin(pitch), 0)).Unit
		local right = h:Cross(Vector3.yAxis).Unit
		local up = right:Cross(f).Unit
		local filter: { Instance } = { c }
		if minions then
			table.insert(filter, minions)
		end
		rayParams.FilterDescendantsInstances = filter
		for _, target in { top, mid } do
			local to = target - from
			local z = to:Dot(f)
			if
				z > 0.3
				and math.abs(to:Dot(right)) < z * TAN_H
				and math.abs(to:Dot(up)) < z * TAN_V
				and workspace:Raycast(from, to, rayParams) == nil
			then
				return true
			end
		end
	end
	return false
end

local function setFrozen(m: Model, g: Gnome, on: boolean, root: BasePart)
	if g.frozen == on and m:GetAttribute("Frozen") == on then
		return
	end
	g.frozen = on
	m:SetAttribute("Frozen", on)
	if on then
		-- Dead still, not a skid to a stop.
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = V3(0, math.min(v.Y, 0), 0)
	end
end

local function riding(p: Player): boolean
	if p:GetAttribute("Riding") then
		return true
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

-- Minions' hold: true = it stands still this tick (no moving, no biting).
local function hold(m: Model, _t: number): boolean
	local root = m.PrimaryPart
	if not root or not Game then
		return false
	end
	local g = gnomes[m]
	if not g then
		g = { group = "Loose", awake = true, frozen = false }
		gnomes[m] = g
	end
	if not g.awake then
		-- Just a lawn ornament.
		setFrozen(m, g, true, root)
		return true
	end
	local ok, seen = pcall(watched, m, root)
	seen = ok and seen == true
	setFrozen(m, g, seen, root)
	if seen then
		return true
	end
	-- (Nobody in a car: it waits by the door instead.)
	local id = m:GetAttribute("TargetId")
	local tp = if typeof(id) == "number" and id ~= 0 then Players:GetPlayerByUserId(id) else nil
	return tp ~= nil and riding(tp)
end

function Gnomes.define(game_)
	Game = game_
	Game.Minions.define(KIND, {
		build = EnemyRig.builder(KIND),
		onSpawn = EnemyRig.animate,
		health = 4, -- (fired clay: they take some breaking)
		speed = 17, -- (faster than a walk: turn your back and they close in)
		wander = 5,
		sight = 40,
		stealthSight = false, -- (what counts with them is whether you're watching them)
		hearing = 0.4,
		reach = 3.4,
		damage = 12,
		biteCooldown = 1.0,
		knock = 0.1,
		knockback = 0.5,
		stagger = 0.4,
		poise = 0.9,
		shriek = 0, -- (silent: no cry for the teacher to hear)
		drops = { coins = { 0.35, 1, 3 }, ammo = { 0.08, 2, 2 } }, -- (what rattles about inside the clay)
		leash = 80,
		voice = 0.88, -- (deep: Minions plays its sounds lower)
		sounds = { Alert = "N4GnomeWobble", Bite = "N4GnomeBite", Hit = "N4GnomeHit", Die = "N4GnomeBreak" },
		killTitle = "YOU LOOKED AWAY",
		killText = "Fifty summers on his lawn. They never watched the house.",
		feedText = "was dragged down by lawn gnomes",
		resultText = "Looked away",
		rewardName = "gnome",
		agent = { AgentRadius = 0.8, AgentHeight = 2.6, AgentCanJump = false },
		hold = hold,
	})
end

function Gnomes.build(_root: Instance, out)
	for _, group in SPOTS do
		for _, q in group.list do
			Kit.footprint(out, q, 2.5)
		end
	end
end

function Gnomes.reset(difficulty)
	counts = COUNT[difficulty and difficulty.Mode] or COUNT.Medium
	spawned = false
	table.clear(woke)
	table.clear(gnomes)
end

local function track(m: Model, group: string, awake: boolean)
	gnomes[m] = { group = group, awake = awake, frozen = false }
	m.Destroying:Connect(function()
		gnomes[m] = nil
	end)
end

-- Stand this round's gnomes out on the lawn and by the cabins (dormant).
function Gnomes.spawnAll()
	if spawned or not Game then
		return
	end
	spawned = true
	for name, group in SPOTS do
		local n = math.min(counts[name] or 0, #group.list)
		for i = 1, n do
			local q = group.list[i]
			local g = Kit.ground(q.X, q.Y)
			local yaw = math.rad(math.random(-22, 22))
			local look = CFrame.lookAt(g, g + V3(group.face.X, 0, group.face.Y)) * CFrame.Angles(0, yaw, 0)
			local m = Game.Minions.spawnOnce("N4Gnome:" .. name .. ":" .. i, KIND, look)
			if m then
				track(m, name, woke[name] == true)
			end
		end
	end
end

-- Something has woken one group: from now on they move whenever nobody's looking. The ones
-- nobody's looking at turn, right away, to face the house (or whoever's nearest).
function Gnomes.wake(group: string)
	if woke[group] or not Game then
		return
	end
	woke[group] = true
	local spot = SPOTS[group]
	local focus = spot and spot.focus and Kit.ground(spot.focus.X, spot.focus.Y)
	for m, g in gnomes do
		local root = m.PrimaryPart
		if g.group ~= group or not root or not m.Parent then
			continue
		end
		g.awake = true
		local ok, seen = pcall(watched, m, root)
		if ok and not seen then
			local at = focus
			if not at then
				local best = math.huge
				for _, p in Game.Survivors.alivePlayers() do
					local r = Game.Survivors.root(p)
					if r and (r.Position - root.Position).Magnitude < best then
						best = (r.Position - root.Position).Magnitude
						at = r.Position
					end
				end
			end
			if at then
				local to = flat(at - root.Position)
				if to.Magnitude > 0.5 then
					root.CFrame = CFrame.lookAt(root.Position, root.Position + to.Unit)
				end
			end
			sfx("N4GnomeScrape", root.Position, {
				Volume = 0.45,
				PlaybackSpeed = 1.3 + math.random() * 0.3,
				RollOffMinDistance = 4,
				RollOffMaxDistance = 45,
			})
		end
	end
end

-- Debug: one standing at `cf` (awake unless `dormant`).
function Gnomes.spawnAt(cf: CFrame, dormant: boolean?): Model?
	if not Game then
		return nil
	end
	local m = Game.Minions.spawn(KIND, cf)
	if m then
		track(m, "Debug", not dormant)
	end
	return m
end

function Gnomes.describe(): string
	local awake, frozen, n = 0, 0, 0
	for m, g in gnomes do
		if m.Parent and m:GetAttribute("MinionState") ~= "Dead" then
			n += 1
			if g.awake then
				awake += 1
			end
			if g.frozen then
				frozen += 1
			end
		end
	end
	local groups = {}
	for k in woke do
		table.insert(groups, k)
	end
	return string.format(
		"%d gnomes standing (%d awake, %d frozen right now); woken: %s; spawned=%s",
		n,
		awake,
		frozen,
		if #groups > 0 then table.concat(groups, ", ") else "none",
		tostring(spawned)
	)
end

return Gnomes
