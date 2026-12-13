-- ModuleScript → Server.Nights.Night2.Bats
-- Bat colonies roosting high in the mine's tallest chambers (body: EnemyRig "Bat", in pieces;
-- client/EnemyFX flaps it). One bat hit kills one (Game.Minions kind "CaveBat").
--
--   • A roost hangs in the dark of the roof: you can see them in a beam, hear them chittering
--     (client/Nights/Night2/Roosts) and the guano on the floor gives it away.
--   • Disturb it and the whole colony drops on you: a noise close below (walking right under
--     it, running nearby, a search, wading, prying, the blast) or a flashlight shone up at it.
--     Crouch past with your beam down and they sleep on.
--   • Awake, they swarm: fast, erratic, small bites, and they find you in the dark (they don't
--     need your light). They won't follow you far from the roost (leash), and after a while
--     they peel off back up into the roof. The survivors re-roost and can be woken again later;
--     the dead stay dead where they fell.
-- Solo: they're small and die to one swing, or you get clear and wait for them to go back up.
-- Co-op: back to back, or one keeps them busy while the others sneak through.
--
-- Roosts: the Teeth's high vault (the big colony: "DONT LOOK UP" at the way in), and the roof
-- of the miners' camp (a small one, chalked at the camp passage).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage.Shared.Nights.Night2)
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)
local Beam = require(script.Parent.Beam)
local Miners = require(script.Parent.Miners)
local Props = require(script.Parent.Props)

local Bats = {}

Bats.KIND = "CaveBat"
local KIND = Bats.KIND
local O = Shared.Layout.Origin
local UP = Vector3.yAxis

local SWARM_TIME = { 15, 21 } -- seconds a woken bat stays down before it goes back up
local REARM = 25 -- seconds after the last one's back before the roost can be woken again
local MAX_AWAKE = 60 -- (safety: everyone goes back up by then)
local LIGHT_RANGE = 75
local LIGHT_COS = math.cos(math.rad(16))
local LIGHT_WAKE = 0.45 -- seconds of beam on the roost before it bursts
local HINT_RANGE = 28
local SIZE = Vector3.new(1.4, 1.2, 1.4) -- (spawn clearance)

local AMBER = Color3.fromRGB(255, 196, 120)
local RED = Color3.fromRGB(236, 206, 190) -- (an alarm: warm off-white, never a red shout)

export type Hooks = {
	notify: (Player?, string, Color3?) -> (),
	sfx: (string, Vector3, { [string]: any }?) -> (),
	live: () -> boolean,
	group: () -> number, -- survivors still in it
}

type Slot = { floor: Vector3, ceil: Vector3 }
type Roost = {
	name: string,
	center: Vector3, -- the floor under it
	hang: Vector3, -- the roof it hangs from
	ear: number, -- wakes to a noise within radius * ear of `center`
	full: { number }, -- colony size by group size (1..4)
	slots: { Slot },
	state: string, -- "Dormant" | "Awake"
	sleepers: number,
	rearmAt: number,
	awakeAt: number,
	wakes: number,
	toSpawn: number,
	out: { [Model]: boolean },
	returned: number,
	decor: { Model },
	anchor: BasePart,
	lit: { [Player]: number },
}
type BatState = {
	roost: Roost?,
	leaveAt: number,
	nextJink: number,
	nextFlit: number,
	descending: boolean,
	leaving: boolean,
	home: Vector3,
}

local Game
local hooks: Hooks
local roosts: { Roost } = {}
local bats: { [Model]: BatState } = {}
local hinted: { [Player]: boolean } = {}
local toldWake = false
local folder: Folder
local token = 0
local rng = Random.new()

local function L(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rand(a: number, b: number): number
	return a + rng:NextNumber() * (b - a)
end

-- Roost decoration -----------------------------------------------------------------------------------

-- A sleeping bat hanging head-down from `ceil`, wings folded: the same body as a live one,
-- stripped to anchored pieces, pinned into the rock (it hangs; it doesn't float).
local function hangBat(parent: Instance, ceil: Vector3, yaw: number): Model?
	local ok, m = pcall(EnemyRig.build, "Bat", CFrame.new(ceil))
	if not ok or not m then
		return nil
	end
	local model = m :: Model
	local body = model:FindFirstChild("Body")
	if not body or not body:IsA("BasePart") then
		model:Destroy()
		return nil
	end
	-- Fold the wings down round the body (about the hinge, as client/EnemyFX beats them).
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and (d.Name == "WingL" or d.Name == "WingR") and d.Part1 then
			local side = d:GetAttribute("Side") or (if d.Name == "WingL" then 1 else -1)
			local p0 = d.Part0 :: BasePart
			d.Part1.CFrame = p0.CFrame * d.C0 * CFrame.Angles(0, 0, -side * math.rad(78)) * d.C1:Inverse()
		end
	end
	-- (Posed for good: nothing in it moves or thinks.)
	for _, d in model:GetDescendants() do
		if d:IsA("Humanoid") or d:IsA("JointInstance") then
			d:Destroy()
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	-- Head down, back to the room: forward (-Z) points at the floor.
	local len = body.Size.Z
	local want = CFrame.new(ceil - UP * (len / 2 + 0.1)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	local rel = model:GetPivot():ToObjectSpace(body.CFrame)
	model:PivotTo(want * rel:Inverse())
	model:SetAttribute("Enemy", nil)
	model:SetAttribute("AnimRig", nil)
	model.Name = "RoostingBat"
	model.Parent = parent
	Props.pin(model, ceil - UP * 0.05, UP)
	return model
end

local function clearDecor(r: Roost)
	for _, m in r.decor do
		m:Destroy()
	end
	table.clear(r.decor)
end

local function setDecor(r: Roost)
	clearDecor(r)
	if r.state ~= "Dormant" then
		return
	end
	for i = 1, math.min(r.sleepers, #r.slots) do
		local slot = r.slots[i]
		local m = hangBat(folder, slot.ceil, i * 2.1)
		if m then
			table.insert(r.decor, m)
		end
	end
end

local function syncAnchor(r: Roost)
	r.anchor:SetAttribute("Sleepers", r.sleepers)
	r.anchor:SetAttribute("Awake", r.state == "Awake")
end

-- Building (once, after the map) ---------------------------------------------------------------------

local function findSlots(cx: number, cz: number, need: number, seed: number): { Slot }
	local pick = Random.new(seed)
	local out: { Slot } = {}
	for k = 1, 60 do
		if #out >= need then
			break
		end
		local a = pick:NextNumber() * math.pi * 2
		local rad = if k == 1 then 0 else pick:NextNumber(0.6, 3.4)
		local f = Props.floor(L(cx + math.cos(a) * rad, 8, cz + math.sin(a) * rad), 6)
		local c = if f then Props.ceiling(f + UP * 2, 80) else nil
		if f and c and c.Y - f.Y > 12 and Props.solidDepth(c, UP) then
			local near = false
			for _, s in out do
				if (flat(s.ceil) - flat(c)).Magnitude < 1.2 then
					near = true
					break
				end
			end
			if not near then
				table.insert(out, { floor = f, ceil = c })
			end
		end
	end
	return out
end

-- Guano spattered on the floor under a roost.
local function guano(parent: Instance, center: Vector3, seed: number)
	local pick = Random.new(seed)
	for _ = 1, 9 do
		local a = pick:NextNumber() * math.pi * 2
		local rad = pick:NextNumber(0, 4.5)
		local f = Props.floor(center + Vector3.new(math.cos(a) * rad, 0, math.sin(a) * rad), 3)
		if f then
			local d = pick:NextNumber(0.9, 2.6)
			Props.part(parent, {
				Name = "Guano",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.06, d, d),
				CFrame = CFrame.new(f + UP * 0.03) * CFrame.Angles(0, pick:NextNumber() * 6.28, math.rad(90)),
				Color = Color3.fromRGB(58, 52, 42):Lerp(Color3.fromRGB(92, 84, 66), pick:NextNumber()),
				Material = Enum.Material.Mud,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
			})
		end
	end
end

-- (ear 0.38: walking wakes them within ~5 studs of the spot under them, running within ~17, so
-- running off from the Teeth / camp respawn points, ~19 studs away, doesn't.)
local ROOSTS = {
	-- The Teeth's high vault, off the line across it (and "DONT LOOK UP" at its mouth).
	{ name = "Teeth", x = -66, z = 114, ear = 0.38, full = { 3, 4, 5, 6 } },
	-- The camp hall's roof, between the bunks and the stove.
	{ name = "Camp", x = -182, z = 92, ear = 0.38, full = { 2, 3, 3, 3 } },
}

function Bats.build(root: Instance)
	folder = Instance.new("Folder")
	folder.Name = "Roosts"
	folder.Parent = root
	for i, def in ROOSTS do
		local slots = findSlots(def.x, def.z, 6, 100 + i)
		if #slots == 0 then
			warn("[Night2] no roof to roost on at " .. def.name)
			continue
		end
		local hang = Vector3.zero
		for _, s in slots do
			hang += s.ceil
		end
		hang /= #slots
		local center = slots[1].floor
		local anchor = Props.part(folder, {
			Name = "Roost_" .. def.name,
			Size = Vector3.new(1, 1, 1),
			CFrame = CFrame.new(hang - UP * 1.5),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
		CollectionService:AddTag(anchor, "N2Roost")
		guano(folder, center, 200 + i)
		local r: Roost = {
			name = def.name,
			center = center,
			hang = hang,
			ear = def.ear,
			full = def.full,
			slots = slots,
			state = "Dormant",
			sleepers = 0,
			rearmAt = 0,
			awakeAt = 0,
			wakes = 0,
			toSpawn = 0,
			out = {},
			returned = 0,
			decor = {},
			anchor = anchor,
			lit = {},
		}
		table.insert(roosts, r)
		syncAnchor(r)
	end
	-- The camp's warning, on the passage wall on the way in.
	local writing = root:FindFirstChild("Writing")
	if writing then
		Props.writing(
			writing,
			L(-177, 5, 60),
			Vector3.new(1, 0, 0),
			"BATS IN THE ROOF\nKEEP IT DOWN",
			6,
			2.4,
			{ rotation = 4 }
		)
	end
	print(string.format("[Night2] %d bat roosts", #roosts))
end

-- Live bats -------------------------------------------------------------------------------------------

local function newState(home: Vector3): BatState
	local t = os.clock()
	return {
		roost = nil,
		leaveAt = t + rand(SWARM_TIME[1], SWARM_TIME[2]),
		nextJink = t + rand(0.3, 0.8),
		nextFlit = t,
		descending = false,
		leaving = false,
		home = home,
	}
end

local function targetRoot(model: Model): BasePart?
	local id = model:GetAttribute("TargetId")
	local p = if typeof(id) == "number" and id ~= 0 then game:GetService("Players"):GetPlayerByUserId(id) else nil
	return p and Game.Survivors.root(p)
end

-- Drops from the roof to its flying height (the root walks the floor below it).
local function descend(model: Model, s: BatState, ceilY: number)
	local root = model.PrimaryPart
	local body = model:FindFirstChild("Body")
	if not root or not body or not body:IsA("BasePart") then
		return
	end
	s.descending = true
	local to = model:GetPivot()
	local bodyUp = body.Position.Y - to.Position.Y
	local rise = math.max(0, (ceilY - 1.2) - (to.Position.Y + bodyUp))
	local from = to + UP * rise
	root.Anchored = true
	model:PivotTo(from)
	local dur = rand(0.55, 0.9)
	task.spawn(function()
		local t0 = os.clock()
		while model.Parent and model:GetAttribute("MinionState") ~= "Dead" do
			local a = math.min(1, (os.clock() - t0) / dur)
			model:PivotTo(from:Lerp(to, 1 - (1 - a) * (1 - a)))
			if a >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
		if model.Parent then
			root.Anchored = false
			pcall(function()
				root:SetNetworkOwner(nil)
			end)
		end
		s.descending = false
	end)
end

-- Its time's up: it flutters up into the dark of the roof and is gone (back to the roost).
local function leave(model: Model, s: BatState)
	local root = model.PrimaryPart
	if not root or s.leaving then
		return
	end
	s.leaving = true
	root.Anchored = true
	local from = model:GetPivot()
	local ceil = Props.ceiling(root.Position + UP * 1, 60)
	local rise = if ceil then math.clamp(ceil.Y - root.Position.Y - 6, 3, 24) else 12
	local toward = if s.roost then flat(s.roost.center - root.Position) else Vector3.zero
	if toward.Magnitude > 8 then
		toward = toward.Unit * 8
	end
	local goal = from + UP * rise + toward
	local fade: { { part: BasePart, t: number } } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(fade, { part = d, t = d.Transparency })
		end
	end
	local dur = rand(1.2, 1.8)
	task.spawn(function()
		local t0 = os.clock()
		while true do
			if not model.Parent then
				return
			end
			if model:GetAttribute("MinionState") == "Dead" then
				-- Batted down on its way up: it drops (Minions let its body go) where you can see it.
				for _, f in fade do
					f.part.Transparency = f.t
				end
				root.Anchored = false
				return
			end
			local a = math.min(1, (os.clock() - t0) / dur)
			model:PivotTo(from:Lerp(goal, a * a * (3 - 2 * a)))
			if a > 0.55 then
				local k = (a - 0.55) / 0.45
				for _, f in fade do
					f.part.Transparency = f.t + (1 - f.t) * k
				end
			end
			if a >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
		if s.roost then
			s.roost.returned += 1
		end
		bats[model] = nil
		model:Destroy() -- (Minions drops it on its next tick)
	end)
end

-- Minions' hold: true = no moving or biting this tick.
local function hold(model: Model, t: number): boolean
	local s = bats[model]
	if not s then
		return false
	end
	if s.descending or s.leaving then
		return true
	end
	local root = model.PrimaryPart
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return false
	end
	local state = model:GetAttribute("MinionState")
	if state == "Chase" and t >= s.nextJink then
		-- Erratic: a skip to one side and a little up, every half second or so.
		s.nextJink = t + rand(0.45, 0.95)
		local tr = targetRoot(model)
		local dir = if tr then flat(tr.Position - root.Position) else flat(root.CFrame.LookVector)
		dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.xAxis
		local side = Vector3.new(-dir.Z, 0, dir.X) * (if rng:NextNumber() < 0.5 then -1 else 1)
		root.AssemblyLinearVelocity = root.AssemblyLinearVelocity * 0.4 + side * rand(9, 15) + UP * rand(12, 20)
	elseif state == "Idle" and t >= s.nextFlit then
		-- Nobody to go for: they flit about under the roost.
		s.nextFlit = t + rand(0.7, 1.5)
		local a = rng:NextNumber() * math.pi * 2
		local rad = rand(2, 9)
		hum.WalkSpeed = 12
		hum:MoveTo(s.home + Vector3.new(math.cos(a) * rad, 0, math.sin(a) * rad))
	end
	return false
end

-- Waking a roost ----------------------------------------------------------------------------------------

local spawnBat: (r: Roost, k: number, wake: number) -> ()

local function wake(r: Roost, by: Player?)
	local t = os.clock()
	if not hooks.live() or r.state ~= "Dormant" or r.sleepers <= 0 or t < r.rearmAt then
		return
	end
	r.state = "Awake"
	r.awakeAt = t
	r.wakes += 1
	r.returned = 0
	table.clear(r.lit)
	local n = r.sleepers
	r.sleepers = 0
	r.toSpawn = n
	clearDecor(r)
	syncAnchor(r)
	hooks.sfx("N2BatWake", r.hang - UP * 2, { Volume = 1.4, RollOffMaxDistance = 140 })
	hooks.sfx("N2BatSwarm", r.hang - UP * 4, { Volume = 0.9, RollOffMaxDistance = 110 })
	-- The racket carries (the teacher may come to look; the others down here don't care).
	Game.Noise.emit(r.center, 45, "Shriek", by)
	local my = token
	local wakeNo = r.wakes
	for k = 1, n do
		task.delay((k - 1) * rand(0.08, 0.22), function()
			if my ~= token then
				return -- (a new round: reset has put the roost back)
			end
			local ok, err = pcall(spawnBat, r, k, wakeNo)
			if not ok then
				warn("[Night2] bat spawn:", err)
			end
			r.toSpawn -= 1
		end)
	end
	if not toldWake then
		toldWake = true
		task.delay(0.8, function()
			if my == token then
				hooks.notify(nil, "Bats! One swing drops one. They won't follow far.", RED)
			end
		end)
	end
end

spawnBat = function(r: Roost, k: number, wakeNo: number)
	local slot = r.slots[(k - 1) % #r.slots + 1]
	local a = rng:NextNumber() * math.pi * 2
	local at = slot.floor + Vector3.new(math.cos(a), 0, math.sin(a)) * rand(0.5, 3)
	local g = Miners.clearSpot(at, SIZE)
	local cf = CFrame.lookAt(g, g + Vector3.new(math.cos(a + 1.3), 0, math.sin(a + 1.3)))
	local m = Game.Minions.spawnOnce(string.format("N2Bat:%s:%d:%d", r.name, wakeNo, k), KIND, cf)
	if not m then
		return
	end
	local s = bats[m] or newState(g)
	bats[m] = s
	s.roost = r
	s.home = g
	r.out[m] = true
	descend(m, s, slot.ceil.Y)
end

-- Every one from this waking is back up in the roof or dead: it's a roost again.
local function settleRoost(r: Roost, t: number)
	r.state = "Dormant"
	r.sleepers = r.returned
	r.returned = 0
	r.rearmAt = t + REARM
	setDecor(r)
	syncAnchor(r)
end

local function tick(dt: number)
	local t = os.clock()
	local live = hooks.live()
	for _, r in roosts do
		if r.state == "Awake" then
			for m in r.out do
				local s = bats[m]
				if not m.Parent or m:GetAttribute("MinionState") == "Dead" or not s then
					r.out[m] = nil
				elseif not s.leaving and not s.descending and (t >= s.leaveAt or t - r.awakeAt > MAX_AWAKE) then
					leave(m, s)
				end
			end
			if r.toSpawn <= 0 and next(r.out) == nil then
				settleRoost(r, t)
			end
		elseif live and r.sleepers > 0 then
			for _, p in Game.Survivors.alivePlayers() do
				if not Beam.exposed(p) then
					continue
				end
				local pr = Game.Survivors.root(p)
				if not pr then
					continue
				end
				-- A beam shone up at them.
				if
					t >= r.rearmAt
					and Beam.torch(p)
					and Beam.aimedAt(p, { r.hang - UP * 1.5 }, LIGHT_RANGE, LIGHT_COS, { folder })
				then
					r.lit[p] = (r.lit[p] or 0) + dt
					if r.lit[p] >= LIGHT_WAKE then
						wake(r, p)
						break
					end
				else
					r.lit[p] = 0
				end
				-- The first time you come near one, you're told what's up there.
				if
					not hinted[p]
					and (flat(pr.Position) - flat(r.center)).Magnitude < HINT_RANGE
					and math.abs(pr.Position.Y - r.center.Y) < 12
				then
					hinted[p] = true
					hooks.notify(p, "Something chitters, high in the dark of the roof.", AMBER)
				end
			end
		end
	end
	-- Debug spawns (no roost) still go back up when their time's up.
	for m, s in bats do
		if not s.roost and m.Parent and not s.leaving and not s.descending and t >= s.leaveAt then
			leave(m, s)
		end
	end
end

-- Definition ------------------------------------------------------------------------------------------

function Bats.define(game_, h: Hooks)
	Game = game_
	hooks = h
	Game.Minions.define(KIND, {
		build = EnemyRig.builder("Bat"),
		onSpawn = function(m: Model)
			bats[m] = bats[m] or newState(m:GetPivot().Position)
		end,
		health = 1,
		speed = 19, -- nearly as quick as you can run
		wander = 7,
		sight = 34, -- (they find you in the dark: they don't need your light)
		stealthSight = false, -- (by echo: crouching in the dark or behind them doesn't hide you)
		hearing = 0.12,
		reach = 4.2, -- (its root is on the floor under it; yours is at your hips)
		damage = 5,
		biteCooldown = 1,
		knock = 0,
		knockback = 1.2,
		shriek = 0, -- (the roost bursting is the noise: see wake)
		leash = 50,
		-- (no `drops`: a bat has nothing on it)
		sounds = { Alert = "N2BatAlert", Bite = "N2BatBite", Hit = "N2BatHit", Die = "N2BatDie" },
		killTitle = "SWARMED",
		killText = "A hundred little bites in the dark. You never saw most of them.",
		feedText = "was swarmed by bats",
		resultText = "Swarmed by bats",
		rewardName = "bat",
		agent = { AgentRadius = 0.8, AgentHeight = 2, AgentCanJump = false },
		hold = hold,
		onDeath = function(m: Model)
			bats[m] = nil
		end,
	})

	-- A racket close under a roost wakes it (crouching makes none; running, searching, wading,
	-- prying and the blast all do).
	Game.Noise.listen(function(pos: Vector3, radius: number, kind: string, by: Player?)
		if kind == "Phone" or kind == "Shriek" or kind == Miners.SETTLE then
			return
		end
		-- (Running from something isn't a call to the roof as well.)
		if by and kind == "Sprint" and Miners.fleeing(by) then
			return
		end
		local t = os.clock()
		for _, r in roosts do
			if
				r.state == "Dormant"
				and r.sleepers > 0
				and t >= r.rearmAt
				and (pos - r.center).Magnitude < radius * r.ear
			then
				wake(r, by)
			end
		end
	end)
end

-- Round lifecycle ---------------------------------------------------------------------------------------

function Bats.reset(group: number)
	token += 1
	table.clear(bats)
	table.clear(hinted)
	toldWake = false
	local g = math.clamp(group, 1, 4)
	for _, r in roosts do
		r.state = "Dormant"
		r.sleepers = r.full[g] or r.full[#r.full]
		r.rearmAt = 0
		r.awakeAt = 0
		r.wakes = 0
		r.toSpawn = 0
		r.returned = 0
		table.clear(r.out)
		table.clear(r.lit)
		setDecor(r)
		syncAnchor(r)
	end
end

-- (Not a new token: a roost woken between reset and start keeps its bats coming.)
function Bats.start()
	local my = token
	task.spawn(function()
		local last = os.clock()
		while my == token do
			task.wait(0.2)
			local t = os.clock()
			local ok, err = pcall(tick, t - last)
			last = t
			if not ok then
				warn("[Night2] bats:", err)
			end
		end
	end)
end

function Bats.stop()
	token += 1
end

-- Studio --------------------------------------------------------------------------------------------------

-- `n` bats a few studs in front of `at` (they go back up after their time like any others).
function Bats.spawnAt(at: Vector3, n: number): number
	local made = 0
	for _ = 1, n do
		local a = rng:NextNumber() * math.pi * 2
		local g = Miners.clearSpot(at + Vector3.new(math.cos(a), 0, math.sin(a)) * rand(0, 2.5), SIZE)
		local m = Game.Minions.spawn(KIND, CFrame.lookAt(g, g + Vector3.new(math.cos(a), 0, math.sin(a))))
		if m then
			made += 1
		end
	end
	return made
end

-- Wake the roost nearest `from` (ignores the rearm wait).
function Bats.wakeNearest(from: Vector3, by: Player?): string?
	local best, bestD = nil, math.huge
	for _, r in roosts do
		local d = (r.center - from).Magnitude
		if d < bestD then
			best, bestD = r, d
		end
	end
	if not best then
		return nil
	end
	best.rearmAt = 0
	wake(best, by)
	return best.name
end

function Bats.debugState(): { string }
	local out = {}
	local t = os.clock()
	for _, r in roosts do
		local n = 0
		for _ in r.out do
			n += 1
		end
		table.insert(
			out,
			string.format(
				"%s: %s sleepers=%d out=%d slots=%d rearm=%.0fs wakes=%d @%d,%d (roof %.0f up)",
				r.name,
				r.state,
				r.sleepers,
				n,
				#r.slots,
				math.max(0, r.rearmAt - t),
				r.wakes,
				r.center.X - O.X,
				r.center.Z - O.Z,
				r.hang.Y - r.center.Y
			)
		)
	end
	return out
end

-- Where the roosts are (for teleporting there in Studio).
function Bats.places(): { [string]: Vector3 }
	local out = {}
	for _, r in roosts do
		out[r.name] = r.center
	end
	return out
end

return Bats
