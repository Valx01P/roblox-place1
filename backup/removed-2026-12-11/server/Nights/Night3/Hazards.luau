-- ModuleScript → Server.Nights.Night3.Hazards
-- Blackwick's hazards: things that punish not paying attention. Each one is telegraphed (you can
-- see it, hear it or both before it gets you), each has a careful way past, none of them kills
-- you on its own, and what they cost is noise (the Unlit comes to see), time, light or health.
-- Which ones are out (and how many, by mode) is re-rolled every round.
--
--   • BONE CHIMES strung across the catacomb passages and the temple's side doors at head height:
--     finger bones and a little bell on a cord, clicking in the draught. Crouch under them. Walk
--     into one upright and it clatters down: the whole basement hears it, and it comes.
--   • LOOSE STONES in the vaults. Walk under one and grit trickles down first; a second later the
--     block comes down where you were. Keep moving and it misses (loud anyway). Stand there and
--     it knocks you flat: it hurts, the flashlight goes out and you limp for a while.
--   • ROTTEN BOARDS: dark, sagging planks in the robing room floor and on the dock. They creak
--     every time you step on them; stand on one, run on it, or cross it once too often and your
--     leg goes through (loud, it hurts, you're stuck a moment and limp after). Crouched, you can
--     ease across.
--   • WET STONE under the temple's broken roof and where the catacombs weep: running on it is
--     loud, and you can go down.
--   • THE SEA: the surf's no refuge. Out past your depth the undertow drags at you (it drains
--     your health down to a sliver, soaks your light, and it waits for you on the beach), and on
--     the island's beaches a big set comes in now and then: you hear it build before it breaks,
--     and anyone caught in the wash is knocked about, soaked and loud.
--   • BLACKTHORN in the jungle, off the paths: you can't run through it, it tears at you, and it
--     rustles for anything to hear.
-- Night3 (init.luau) calls build / init / reset / start / stop / onPlayerDied / onPlayerRespawned.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(ReplicatedStorage.Shared.Nights.Night3)
local Kit = require(script.Parent.Kit)
local Demon = require(script.Parent.Demon)
local Wards = require(script.Parent.Wards)

local Hazards = {}

local BF, TF = Data.Layout.BF, Data.Layout.TF
local O = Data.Layout.Origin
local C = Kit.C
local W = Kit.W
local M = Enum.Material

local Game
local data: { [string]: any }
local env: any = nil -- the island's ground/field helpers (Hides.env)
local folder: Folder
local token = 0
local mode = "Medium"

-- How many of each are out, by mode (of however many were built).
local COUNTS = {
	Easy = { chimes = 4, stones = 2, boards = 3, thorns = 6 },
	Medium = { chimes = 6, stones = 3, boards = 4, thorns = 9 },
	Hard = { chimes = 8, stones = 5, boards = 5, thorns = 12 },
}
-- Studs the Unlit hears each from (scaled by the mode's hearing).
local NOISE = {
	Chime = 170,
	ChimeBrush = 12,
	StoneFall = 170,
	Creak = 28,
	CreakSoft = 10,
	Crack = 130,
	SlickRun = 80,
	Slip = 95,
	Undertow = 50,
	Wave = 60,
	Thorns = 55,
}
local WAVE_GAP = { 45, 80 } -- seconds between big sets
local WAVE_WARN = 2.6 -- from the roar building to the wave breaking

local lastPos: { [Player]: Vector3 } = {}

local GOLD = Color3.fromRGB(255, 204, 110)
local PALE = Color3.fromRGB(226, 222, 206)

local function sfx(name: string, pos: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, pos, props)
end

local function fx(kind: string, pos: Vector3, amount: number?)
	Net.Event:FireAllClients("Night3", kind, pos, amount)
end

local hinted: { [Player]: { [string]: boolean } } = {}
local function hint(p: Player, key: string, text: string, color: Color3?)
	local h = hinted[p]
	if not h then
		h = {}
		hinted[p] = h
	end
	if h[key] then
		return
	end
	h[key] = true
	Game.Nights.notify(p, text, color or GOLD)
end

local function alive(p: Player): boolean
	return Game.Survivors.isAlive(p) and not p:GetAttribute("Hidden") and not p:GetAttribute("InCutscene")
end

local function humanoidOf(p: Player): Humanoid?
	local c = p.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

-- Hurts, but never below `floor` health: a hazard alone doesn't kill.
local function hurt(p: Player, amount: number, floor: number)
	local h = humanoidOf(p)
	if h and h.Health > floor then
		h.Health = math.max(floor, h.Health - amount)
	end
end

-- Held fast a moment (Snared: Controls stops you), then limping (no running) for a while.
local stumbleSerial: { [Player]: number } = {}
local limpUntil: { [Player]: number } = {}
local thornLimp: { [Player]: number } = {} -- in blackthorn (until when it lets go)
local function stumble(p: Player, held: number, limp: number)
	local n = (stumbleSerial[p] or 0) + 1
	stumbleSerial[p] = n
	limpUntil[p] = os.clock() + held + limp
	local my = token
	if held > 0 then
		p:SetAttribute("Snared", true)
	end
	p:SetAttribute("Limping", true)
	task.delay(held, function()
		if stumbleSerial[p] == n and my == token and p.Parent then
			p:SetAttribute("Snared", nil)
		end
	end)
	task.delay(held + limp, function()
		-- (Still in blackthorn: that keeps them limping until they're out.)
		if stumbleSerial[p] == n and my == token and p.Parent and not thornLimp[p] then
			p:SetAttribute("Limping", nil)
		end
	end)
end

local function douse(p: Player)
	if p:GetAttribute("FlashlightOn") then
		p:SetAttribute("FlashlightOn", false)
	end
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function shuffled(list: { any }, roll: Random): { any }
	local t = table.clone(list)
	for i = #t, 2, -1 do
		local j = roll:NextInteger(1, i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end

-- Bone chimes ---------------------------------------------------------------------------------------

type Chime = {
	a: Vector3,
	b: Vector3,
	floor: number,
	model: Model,
	parts: { BasePart },
	homes: { CFrame },
	armed: boolean,
	down: boolean,
	nextClink: number, -- (the idle clicking in the draught)
	nextBrush: number, -- (someone crouching under it)
}
local chimes: { Chime } = {}

-- Across a passage at head height: (x0, z0) → (x1, z1) night-local, on floor `y`.
local CHIME_SPOTS = {
	{ -4, 53, 4, 53, BF }, -- south passage, chamber → refectory
	{ -78, 94, -78, 102, BF }, -- west passage (crypt end: the rockfall's at x -61)
	{ 78, 94, 78, 102, BF }, -- east passage (ossuary end)
	{ -110, 47, -102, 47, BF }, -- south-west corridor
	{ 102, 47, 110, 47, BF }, -- south-east corridor
	{ -91, 22, -91, 30, BF }, -- by the cistern
	{ 91, 22, 91, 30, BF }, -- by the robing room
	{ -30, 56, -22, 56, TF }, -- the temple's west aisle door (tied off in the jambs)
	{ 22, 56, 30, 56, TF }, -- the east aisle door
	{ 37.5, 71, 37.5, 81, TF }, -- the scriptorium's door
}

local function buildChime(spec): Chime
	local m = Instance.new("Model")
	m.Name = "BoneChimes"
	local y = spec[5] + 4.6
	local a, b = W(spec[1], y, spec[2]), W(spec[3], y, spec[4])
	local mid = (a + b) / 2 - Vector3.new(0, 0.35, 0)
	local parts = {}
	local cordProps = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	table.insert(parts, Kit.limb(m, a, mid, 0.08, C.Rope, M.Fabric, cordProps))
	table.insert(parts, Kit.limb(m, mid, b, 0.08, C.Rope, M.Fabric, cordProps))
	-- Finger bones and one little bell hanging off it.
	local n = 5
	for i = 1, n do
		local t = i / (n + 1)
		local at = if t < 0.5 then a:Lerp(mid, t * 2) else mid:Lerp(b, (t - 0.5) * 2)
		local bell = i == 3
		local len = if bell then 0.5 else 0.55 + (i % 2) * 0.25
		local p = Kit.part(
			m,
			if bell then Vector3.new(0.34, 0.34, 0.34) else Vector3.new(len, 0.13, 0.13),
			CFrame.new(at - Vector3.new(0, len / 2 + 0.05, 0)) * CFrame.Angles(0, i * 1.3, math.rad(90)),
			if bell then Color3.fromRGB(120, 96, 52) else (if i % 2 == 0 then C.Bone else C.BoneDark),
			if bell then M.Metal else M.SmoothPlastic,
			cordProps
		)
		p.Shape = if bell then Enum.PartType.Ball else Enum.PartType.Cylinder
		table.insert(parts, p)
	end
	m.Parent = folder
	local homes = {}
	for i, p in parts do
		homes[i] = p.CFrame
	end
	return {
		a = a,
		b = b,
		floor = spec[5],
		model = m,
		parts = parts,
		homes = homes,
		armed = false,
		down = false,
		nextClink = 0,
		nextBrush = 0,
	}
end

-- Closest distance (XZ) between segments p→q and a→b; 0 when they cross.
local function segSeg(p: Vector3, q: Vector3, a: Vector3, b: Vector3): number
	local function cross(u: Vector3, v: Vector3): number
		return u.X * v.Z - u.Z * v.X
	end
	local r, s = flat(q - p), flat(b - a)
	local denom = cross(r, s)
	local ap = flat(a - p)
	if math.abs(denom) > 1e-6 then
		local t = cross(ap, s) / denom
		local u = cross(ap, r) / denom
		if t >= 0 and t <= 1 and u >= 0 and u <= 1 then
			return 0
		end
	end
	local function pointSeg(x: Vector3, s0: Vector3, s1: Vector3): number
		local d = flat(s1 - s0)
		local len2 = d:Dot(d)
		local k = if len2 > 0 then math.clamp(flat(x - s0):Dot(d) / len2, 0, 1) else 0
		return (flat(x - s0) - d * k).Magnitude
	end
	return math.min(pointSeg(q, a, b), pointSeg(p, a, b), pointSeg(a, p, q), pointSeg(b, p, q))
end

local function dropChime(c: Chime, by: Player)
	c.down = true
	local mid = (c.a + c.b) / 2
	sfx("N3Bones", mid, { Volume = 1.8, PlaybackSpeed = 1.25, RollOffMaxDistance = 260 })
	sfx("N3Bell", mid, { Volume = 0.5, PlaybackSpeed = 2.6, RollOffMaxDistance = 220 })
	Game.Noise.emit(mid, NOISE.Chime, "Chime", by)
	Demon.drawTo(mid)
	-- Down it comes, cord and bones lying in a heap on the floor.
	local floorY = O.Y + c.floor
	for i, p in c.parts do
		local home = c.homes[i]
		local goal = CFrame.new(home.Position.X, floorY + p.Size.Y / 2 + 0.01, home.Position.Z)
			* CFrame.Angles(0, i * 0.9, 0)
		TweenService:Create(p, TweenInfo.new(0.32 + i * 0.03, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = goal,
		}):Play()
	end
	hint(by, "ChimeDown", "You hit a line of bones. Everything heard that. HIDE.", GOLD)
end

local function checkChimes(p: Player, last: Vector3, now: Vector3, t: number)
	for _, c in chimes do
		if not c.armed or c.down then
			continue
		end
		local y = now.Y - (O.Y + c.floor)
		if y < 0.5 or y > 6.5 then
			continue
		end
		local d = segSeg(last, now, c.a, c.b)
		if d < 0.9 then
			if p:GetAttribute("Crouching") then
				-- Under it, carefully: a bone brushes your hair and clicks.
				if t > c.nextBrush then
					c.nextBrush = t + 1.5
					sfx("N3Bones", (c.a + c.b) / 2, { Volume = 0.3, PlaybackSpeed = 2.3, RollOffMaxDistance = 40 })
					Game.Noise.emit(now, NOISE.ChimeBrush, "Chime", p)
				end
			else
				dropChime(c, p)
			end
		elseif d < 16 then
			hint(p, "Chimes", "Bones strung at head height. CROUCH (C) to slip under quietly.", GOLD)
		end
	end
end

-- Loose stones ----------------------------------------------------------------------------------------

type Stone = {
	pos: Vector3, -- where it hangs (world, its centre)
	floor: number, -- world y of the floor under it
	part: BasePart,
	home: CFrame,
	armed: boolean,
	state: string, -- Hanging | Trickling | Down
}
local stones: { Stone } = {}

-- (x, z, ceiling height above BF) night-local: vault ceilings over the ways people walk.
local STONE_SPOTS = {
	{ -107, 92, 15 }, -- west crypt, between the sarcophagi
	{ -107, 106, 15 },
	{ 100, 92, 15 }, -- ossuary
	{ -46, 98, 13 }, -- west passage
	{ 48, 98, 13 }, -- east passage
	{ 0, 44, 13 }, -- south passage
	{ -106, 62, 13 }, -- south-west corridor
	{ 106, 34, 13 }, -- south-east corridor
}

local function buildStone(spec): Stone
	local ceil = BF + spec[3]
	local pos = W(spec[1], ceil - 0.65, spec[2])
	local cf = CFrame.new(pos) * CFrame.Angles(0.06, 0.4, -0.05)
	local part = Kit.part(folder, Vector3.new(3, 1.3, 2.6), cf, C.CryptStone:Lerp(C.CryptDark, 0.35), M.Slate, {
		CanCollide = false,
		Name = "LooseStone",
	})
	-- Dark cracks round it in the vault.
	for _, s in { -1, 1 } do
		Kit.deco(
			folder,
			Vector3.new(0.12, 0.05, 3.4),
			CFrame.new(pos + Vector3.new(s * 1.6, 0.62, 0)) * CFrame.Angles(0, 0.4 + s * 0.1, 0),
			C.Niche,
			M.SmoothPlastic
		)
	end
	return { pos = pos, floor = O.Y + BF, part = part, home = cf, armed = false, state = "Hanging" }
end

local function stoneFall(s: Stone)
	s.state = "Trickling"
	local my = token
	sfx("N3Rocks", s.pos, { Volume = 0.55, PlaybackSpeed = 1.6, RollOffMaxDistance = 60 })
	fx("Dust", s.pos - Vector3.new(0, 0.8, 0), 1)
	task.delay(1.3, function()
		if my ~= token then
			return
		end
		-- (Tipped on the flags where it lands, one corner bedded in the grit.)
		local landAt = Vector3.new(s.pos.X, s.floor + 0.85, s.pos.Z)
		local goal = CFrame.new(landAt) * CFrame.Angles(0.12, 0.9, 0.08)
		TweenService:Create(s.part, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = goal,
		}):Play()
		task.wait(0.32)
		if my ~= token then
			return
		end
		s.state = "Down"
		local clear = true
		fx("Dust", landAt + Vector3.new(0, 1, 0), 3)
		Game.Noise.emit(landAt, NOISE.StoneFall, "Stone")
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if r and flat(r.Position - landAt).Magnitude < 2.9 and math.abs(r.Position.Y - landAt.Y) < 5 then
				clear = false
				hurt(p, 30, 10)
				douse(p)
				stumble(p, 1, 6)
				Game.Nights.notify(p, "A block of the vault hits you. Your light's out.", PALE)
			end
		end
		-- It's in the way now (unless it came down on someone: then it's rubble you step over).
		s.part.CanCollide = clear
		sfx("N3RockDrop", landAt, { Volume = 2.2, PlaybackSpeed = 0.75, RollOffMaxDistance = 320 })
	end)
end

local function checkStones(p: Player, now: Vector3)
	for _, s in stones do
		if s.armed and s.state == "Hanging" then
			local d = flat(now - s.pos).Magnitude
			local below = now.Y < s.pos.Y and now.Y > s.floor
			if d < 3.4 and below then
				stoneFall(s)
				hint(p, "Stone", "Grit is trickling down from the vault. MOVE.", GOLD)
			end
		end
	end
end

-- Rotten boards ------------------------------------------------------------------------------------------

type Board = {
	part: BasePart,
	home: CFrame,
	homeColor: Color3,
	size: Vector3,
	strain: number,
	armed: boolean,
	broken: boolean,
	on: { [Player]: boolean },
	overlay: boolean, -- a sagging board laid over the floor (vs. one of the dock's own planks)
	rotColor: Color3,
	bits: { BasePart }, -- the two broken halves (hidden until it goes)
	material: Enum.Material,
}
local boards: { Board } = {}

local ROT = Color3.fromRGB(46, 36, 28)

-- Robing room (wooden floor): boards laid in the aisle between the beds.
local BOARD_SPOTS = {
	{ 41, 17.5, 0.2 },
	{ 53, 15.5, -0.15 },
	{ 66, 19.5, 0.1 },
	{ 74, 14, -0.1 },
}

-- The board's two broken halves, hidden until it gives. Over a floor: a black hole with the
-- splintered ends levered up out of it. On the dock: the halves see-saw on the stringers, the
-- broken ends hanging down toward the water.
local function halves(part: BasePart, overlay: boolean): { BasePart }
	local bits = {}
	local L, T, D = part.Size.X, part.Size.Y, part.Size.Z
	local len = L * 0.42
	for _, sgn in { -1, 1 } do
		local cf
		if overlay then
			-- Outer end bedded in the floor, inner end lifted.
			local outer = part.CFrame * CFrame.new(sgn * (L / 2 - 0.1), 0, 0)
			cf = outer * CFrame.Angles(0, 0, sgn * math.rad(-11)) * CFrame.new(-sgn * len / 2, T * 0.5, 0)
		else
			-- Pivoting on the stringer (0.8 in from the end): the broken end dips.
			local pivot = part.CFrame * CFrame.new(sgn * (L / 2 - 0.8), -T / 2, 0)
			cf = pivot * CFrame.Angles(0, 0, sgn * math.rad(13)) * CFrame.new(sgn * 0.8 - sgn * len / 2, T / 2, 0)
		end
		local b = Kit.part(
			part.Parent :: Instance,
			Vector3.new(len, T, D * 0.92),
			cf,
			part.Color:Lerp(ROT, 0.5),
			M.WoodPlanks,
			{ CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Name = "BrokenBoard" }
		)
		table.insert(bits, b)
	end
	return bits
end

local function addBoard(part: BasePart, overlay: boolean)
	table.insert(boards, {
		bits = halves(part, overlay),
		material = part.Material,
		part = part,
		home = part.CFrame,
		homeColor = part.Color,
		size = part.Size,
		strain = 0,
		armed = false,
		broken = false,
		on = {},
		overlay = overlay,
		rotColor = if overlay then part.Color else part.Color:Lerp(ROT, 0.75),
	})
end

local function buildBoards(root: Instance)
	for _, s in BOARD_SPOTS do
		local cf = Kit.CF(s[1], BF + 0.03, s[2]) * CFrame.Angles(0, s[3], math.rad(-1.2))
		local b = Kit.part(folder, Vector3.new(4.2, 0.08, 1.6), cf, ROT, M.WoodPlanks, {
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Name = "RottenBoard",
		})
		Kit.deco(folder, Vector3.new(3.6, 0.09, 0.08), cf * CFrame.new(0.1, 0, 0.25), C.Niche, M.SmoothPlastic)
		addBoard(b, true)
	end
	-- Two of the dock's own planks have gone soft (away from where you get in the boat).
	local dock = root:FindFirstChild("Dock", true)
	local land = data.Dock and data.Dock.Land
	if dock and land then
		local planks = {}
		for _, p in dock:GetChildren() do
			if p:IsA("BasePart") and math.abs(p.Size.X - 8) < 0.01 and math.abs(p.Size.Z - 1.8) < 0.01 then
				local dz = land.Z - p.Position.Z
				if dz > 10 and dz < 46 then
					table.insert(planks, p)
				end
			end
		end
		table.sort(planks, function(a, b)
			return a.Position.Z > b.Position.Z
		end)
		for _, k in { 3, 9, 15 } do
			if planks[k] then
				addBoard(planks[k], false)
			end
		end
	end
end

local function onBoard(b: Board, pos: Vector3): boolean
	local l = b.home:PointToObjectSpace(pos)
	return math.abs(l.X) < b.size.X / 2 + 0.3 and math.abs(l.Z) < b.size.Z / 2 + 0.4 and l.Y > 1.5 and l.Y < 4.6
end

local function showBoard(b: Board, armed: boolean, broken: boolean)
	for _, bit in b.bits do
		bit.Transparency = if broken then 0 else 1
	end
	if b.overlay then
		-- (Broken: what's left is the hole, black.)
		b.part.Transparency = if armed then 0 else 1
		b.part.Color = if broken then C.Niche else b.rotColor
		b.part.Material = if broken then M.SmoothPlastic else b.material
	else
		-- A dock plank: gone from the deck (the hidden board under it still holds you).
		b.part.Transparency = if broken then 1 else 0
		b.part.CanCollide = not broken
		b.part.Color = if armed then b.rotColor else b.homeColor
	end
end

local function breakBoard(b: Board, p: Player)
	b.broken = true
	local pos = b.home.Position
	sfx("N3Splinter", pos, { Volume = 1.8, PlaybackSpeed = 1.1, RollOffMaxDistance = 260 })
	sfx("N3Plank", pos, { Volume = 1.2, PlaybackSpeed = 0.7, RollOffMaxDistance = 200 })
	Game.Noise.emit(pos, NOISE.Crack, "Crack", p)
	showBoard(b, true, true)
	hurt(p, 12, 20)
	stumble(p, 1.1, 6)
	Game.Nights.notify(p, "The rotten board gives way. Your leg goes through.", PALE)
end

local function checkBoards(p: Player, now: Vector3, dt: number)
	local sprinting = p:GetAttribute("Sprinting") == true
	local crouching = p:GetAttribute("Crouching") == true
	for _, b in boards do
		if not b.armed or b.broken then
			continue
		end
		local isOn = onBoard(b, now)
		if isOn and not b.on[p] then
			-- Stepping on: it creaks (the warning), louder the more it's been strained.
			sfx(
				"N3Creak",
				b.home.Position,
				{ Volume = 0.6 + b.strain * 0.8, PlaybackSpeed = 0.9 + math.random() * 0.2, RollOffMaxDistance = 70 }
			)
			Game.Noise.emit(now, if crouching then NOISE.CreakSoft else NOISE.Creak, "Creak", p)
			if b.strain > 0.45 then
				hint(p, "Board", "The board groans under you. It won't take much more.", PALE)
			end
		end
		b.on[p] = isOn or nil
		if isOn then
			local k = if crouching then 0.15 elseif sprinting then 2.6 else 1
			b.strain += dt * k
			if b.strain >= 1 then
				breakBoard(b, p)
			end
		end
	end
end

local function decayBoards(dt: number)
	for _, b in boards do
		if not b.broken and next(b.on) == nil then
			b.strain = math.max(0, b.strain - dt * 0.04)
		end
	end
end

-- Wet stone -------------------------------------------------------------------------------------------------

type Slick = { x0: number, z0: number, x1: number, z1: number, y: number }
local slicks: { Slick } = {}
local slickCd: { [Player]: number } = {}
local slickTick: { [Player]: number } = {}

-- (x0, z0, x1, z1, floor) night-local.
local SLICK_SPOTS = {
	{ -10, 81, 10, 101, TF }, -- under the temple's broken roof
	{ -95, 22.5, -84, 29.5, BF }, -- weeping walls by the cistern
	{ -66, 30, -44, 34.5, BF }, -- where the cistern's slopped over
	{ -3.5, 58, 3.5, 66, BF }, -- the south passage, below a drip
	{ 102.5, 52, 109.5, 60, BF }, -- the south-east corridor
}

local function buildSlicks()
	for i, s in SLICK_SPOTS do
		table.insert(slicks, { x0 = s[1], z0 = s[2], x1 = s[3], z1 = s[4], y = s[5] })
		if i > 1 then
			-- A sheen of standing water (the temple's pool is already there).
			Kit.deco(
				folder,
				Vector3.new(s[3] - s[1] - 0.6, 0.04, s[4] - s[2] - 0.6),
				Kit.CF((s[1] + s[3]) / 2, s[5] + 0.025, (s[2] + s[4]) / 2),
				Color3.fromRGB(14, 18, 20),
				M.Glass,
				{ Reflectance = 0.28, Transparency = 0.12 }
			)
		end
	end
end

local function inSlick(pos: Vector3): boolean
	local l = pos - O
	for _, s in slicks do
		if l.X > s.x0 and l.X < s.x1 and l.Z > s.z0 and l.Z < s.z1 and l.Y > s.y and l.Y < s.y + 5 then
			return true
		end
	end
	return false
end

local function checkSlick(p: Player, now: Vector3, speed: number, t: number)
	if not inSlick(now) then
		return
	end
	local running = p:GetAttribute("Sprinting") == true and speed > 14
	if not running then
		return
	end
	hint(p, "Slick", "Wet stone. Running is loud, and you could slip.", GOLD)
	if t < (slickTick[p] or 0) then
		return
	end
	slickTick[p] = t + 0.5
	sfx("N3Splash", now - Vector3.new(0, 2.6, 0), { Volume = 0.9, PlaybackSpeed = 1.1, RollOffMaxDistance = 90 })
	Game.Noise.emit(now, NOISE.SlickRun, "Splash", p)
	if t > (slickCd[p] or 0) and math.random() < 0.2 then
		slickCd[p] = t + 6
		sfx("PropBump", now, { Volume = 1.2, PlaybackSpeed = 0.7, RollOffMaxDistance = 120 })
		Game.Noise.emit(now, NOISE.Slip, "Slip", p)
		hurt(p, 5, 30)
		stumble(p, 0.6, 2.5)
		Game.Nights.notify(p, "You slip on the wet stone.", PALE)
	end
end

-- The sea ------------------------------------------------------------------------------------------------------

local seaTime: { [Player]: number } = {}
local seaTick: { [Player]: number } = {}
local lastDraw = 0
local nextWave = math.huge
local waveAt: { pos: Vector3, at: number }? = nil

-- Island-local terrain facts at a world point (nil off the island).
local function fieldAt(pos: Vector3): (number?, number?)
	if not env then
		return nil, nil
	end
	local h, e = env.field(pos.X - O.X, pos.Z - O.Z)
	return h, e
end

local function nearBoat(pos: Vector3): boolean
	local b = data.Boat
	local d = data.Dock
	if b and (b.Model:GetPivot().Position - pos).Magnitude < 22 then
		return true
	end
	if d then
		local l = pos - d.Land
		return math.abs(l.X) < 9 and l.Z < 8 and l.Z > -70
	end
	return false
end

-- Somewhere on the sand inland of `pos`.
local function shoreFrom(pos: Vector3): Vector3
	local ic = data.IslandCenter or Data.Layout.IslandCenter
	local dir = flat(ic - pos)
	if dir.Magnitude < 1 then
		return pos
	end
	dir = dir.Unit
	for d = 4, 80, 4 do
		local q = pos + dir * d
		local h = fieldAt(q)
		if h and h > 1.6 then
			return Vector3.new(q.X, O.Y + h, q.Z)
		end
	end
	return pos
end

local function checkSea(p: Player, now: Vector3, t: number)
	local h = fieldAt(now)
	-- Out of your depth: the sea floor well under, you down at the waterline (not on the dock).
	local deep = h ~= nil and h < -2.2 and now.Y - O.Y < 2.6 and not nearBoat(now)
	if not deep then
		seaTime[p] = nil
		return
	end
	seaTime[p] = (seaTime[p] or 0) + 0.25
	hint(p, "Undertow", "The undertow and the cold drag at you. GET BACK TO THE BEACH.", GOLD)
	if t < (seaTick[p] or 0) then
		return
	end
	seaTick[p] = t + 0.5
	douse(p)
	-- (A couple of seconds to turn back before the cold starts to tell.)
	if (seaTime[p] or 0) > 2 then
		hurt(p, 3, 20)
	end
	if (seaTime[p] or 0) % 2 < 0.5 then
		sfx("N3Splash", now, { Volume = 0.8, PlaybackSpeed = 0.8, RollOffMaxDistance = 90 })
		Game.Noise.emit(now, NOISE.Undertow, "Splash", p)
	end
	-- It can't come in after you. It waits on the sand.
	if (seaTime[p] or 0) > 6 and t - lastDraw > 20 then
		lastDraw = t
		Demon.drawTo(shoreFrom(now))
	end
end

-- On the wet beach, where the big sets wash up.
local function inSwash(pos: Vector3): boolean
	local h, e = fieldAt(pos)
	return h ~= nil and e ~= nil and h < 1.4 and h > -1.6 and e > 0.86 and pos.Y - O.Y < 5.5 and not nearBoat(pos)
end

local function waves(t: number)
	if waveAt then
		if t >= waveAt.at then
			local at = waveAt.pos
			waveAt = nil
			sfx("N3Splash", at, { Volume = 2, PlaybackSpeed = 0.55, RollOffMaxDistance = 200 })
			fx("Wave", at, 2)
			for _, p in Game.Survivors.alivePlayers() do
				local r = Game.Survivors.root(p)
				if r and alive(p) and inSwash(r.Position) and (r.Position - at).Magnitude < 90 then
					hurt(p, 5, 25)
					douse(p)
					stumble(p, 0.5, 2.5)
					Game.Noise.emit(r.Position, NOISE.Wave, "Splash", p)
					Game.Nights.notify(p, "The wave knocks you sideways. Soaked through.", PALE)
				end
			end
		end
		return
	end
	if t < nextWave then
		return
	end
	-- A set builds wherever someone's down on the wet sand (else it breaks unwatched).
	nextWave = t + math.random(WAVE_GAP[1], WAVE_GAP[2])
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r and alive(p) and inSwash(r.Position) then
			local ic = data.IslandCenter or Data.Layout.IslandCenter
			local out = flat(r.Position - ic)
			local seaward = if out.Magnitude > 1 then r.Position + out.Unit * 18 else r.Position
			-- The roar of it building (a few seconds of the surf, loud and low), then the break.
			Net.Event:FireAllClients(
				"SfxStart",
				"N3Wave",
				"N3Surf",
				seaward,
				{ Volume = 2.6, PlaybackSpeed = 0.62, RollOffMaxDistance = 170 }
			)
			task.delay(WAVE_WARN + 1.2, function()
				Net.Event:FireAllClients("SfxStop", "N3Wave")
			end)
			hint(p, "Wave", "A big wave is building. Get up the beach!", GOLD)
			waveAt = { pos = r.Position, at = t + WAVE_WARN }
			return
		end
	end
end

-- Blackthorn -------------------------------------------------------------------------------------------------------

type Thorn = { pos: Vector3, r: number, model: Model, armed: boolean }
local thorns: { Thorn } = {}
local thornTick: { [Player]: number } = {}

local THORN = Color3.fromRGB(46, 36, 30)
local THORN_LEAF = Color3.fromRGB(30, 38, 26)

local function buildThorn(pos: Vector3, rng: Random): Thorn
	local m = Instance.new("Model")
	m.Name = "Blackthorn"
	local r = rng:NextNumber(3.2, 4.2)
	local deco = { CanCollide = false, CanQuery = false, CanTouch = false }
	-- (Each clump and cane sits on the ground where it is: these are on slopes.)
	local function at(dx: number, dz: number): Vector3
		return env.ground(pos.X - O.X + dx, pos.Z - O.Z + dz)
	end
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2 + rng:NextNumber()
		local d = rng:NextNumber(2.4, 3.2)
		local c = at(math.cos(a) * r * 0.45, math.sin(a) * r * 0.45) + Vector3.new(0, d * 0.32, 0)
		local clump = Kit.part(m, Vector3.one * d, CFrame.new(c), THORN_LEAF, M.Grass, deco)
		clump.Shape = Enum.PartType.Ball
	end
	-- Long black thorned canes arching out of it.
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local base = at(math.cos(a) * 0.6, math.sin(a) * 0.6) + Vector3.new(0, 0.3, 0)
		local tip = at(math.cos(a) * r, math.sin(a) * r) + Vector3.new(0, rng:NextNumber(1.2, 2.8), 0)
		Kit.limb(m, base, tip, 0.14, THORN, M.Wood, deco)
	end
	m.Parent = folder
	return { pos = pos, r = r, model = m, armed = false }
end

local function buildThorns(out)
	if not env then
		return
	end
	local rng = Random.new(6060)
	local avoid: { { p: Vector3, r: number } } = {}
	for _, w in Wards.list do
		table.insert(avoid, { p = w.pos, r = w.radius + 6 })
	end
	for _, l in out.Lockers do
		table.insert(avoid, { p = l.Exit.Position, r = 7 })
		table.insert(avoid, { p = l.Inside.Position, r = 5 })
	end
	for _, s in out.FuelSpots do
		table.insert(avoid, { p = s.CFrame.Position, r = 8 })
	end
	for _, spec in out.Containers do
		if spec.part then
			table.insert(avoid, { p = spec.part.Position, r = 6 })
		end
	end
	for _, c in out.IslandCoins do
		table.insert(avoid, { p = c, r = 3 })
	end
	local solid = OverlapParams.new()
	solid.FilterType = Enum.RaycastFilterType.Exclude
	solid.FilterDescendantsInstances = { workspace.Terrain }
	solid.RespectCanCollide = true
	local function clear(p: Vector3, r: number): boolean
		for _, a in avoid do
			if flat(a.p - p).Magnitude < a.r + r then
				return false
			end
		end
		-- Nothing solid in it (a trunk, a rock, a wall): it's a thicket on open ground.
		return #workspace:GetPartBoundsInBox(
			CFrame.new(p + Vector3.new(0, 3, 0)),
			Vector3.new(r * 2, 4.5, r * 2),
			solid
		) == 0
	end
	local tries = 0
	while #thorns < 12 and tries < 900 do
		tries += 1
		local a = rng:NextNumber() * math.pi * 2
		local d = 40 + math.sqrt(rng:NextNumber()) * 230
		local x, z = env.IC.X + math.cos(a) * d, env.IC.Y + math.sin(a) * d
		local h, e = env.field(x, z)
		local pd = env.pathDist(x, z)
		-- In the trees beside a path (where you'd cut a corner), never on it or by the temple.
		if
			e < 0.8
			and h > 3
			and pd > 6.5
			and pd < 15
			and env.rectDist(x, z, -48, -6, 48, 206) > 12
			and env.rectDist(x, z, -70, 50, 70, 110) > 12
		then
			local g = env.ground(x, z)
			if clear(g, 4.5) then
				table.insert(thorns, buildThorn(g, rng))
				table.insert(avoid, { p = g, r = 22 })
			end
		end
	end
end

local function checkThorns(p: Player, now: Vector3, speed: number, t: number)
	local inside = false
	for _, th in thorns do
		if th.armed and flat(now - th.pos).Magnitude < th.r * 0.9 and math.abs(now.Y - th.pos.Y) < 6 then
			inside = true
			break
		end
	end
	if inside then
		thornLimp[p] = t + 1.2
		if not p:GetAttribute("Limping") then
			p:SetAttribute("Limping", true)
		end
		hint(p, "Thorns", "BLACKTHORN. It tears, slows you and rustles. Go round.", GOLD)
		if speed > 2 and t >= (thornTick[p] or 0) then
			thornTick[p] = t + 0.5
			sfx(
				"N3Struggle",
				now,
				{ Volume = 0.55, PlaybackSpeed = 1.6 + math.random() * 0.3, RollOffMaxDistance = 80 }
			)
			Game.Noise.emit(now, NOISE.Thorns, "Thorns", p)
			hurt(p, 2, 35)
		end
	elseif thornLimp[p] and t > thornLimp[p] then
		thornLimp[p] = nil
		-- (Not while a stumble still has them limping: that has its own timer.)
		if t >= (limpUntil[p] or 0) then
			p:SetAttribute("Limping", nil)
		end
	end
end

-- Lifecycle ---------------------------------------------------------------------------------------------------

function Hazards.build(root: Instance, out: { [string]: any }, islandEnv)
	data = out
	env = islandEnv
	folder = Instance.new("Folder")
	folder.Name = "Hazards"
	folder.Parent = root
	for _, s in CHIME_SPOTS do
		table.insert(chimes, buildChime(s))
	end
	for _, s in STONE_SPOTS do
		table.insert(stones, buildStone(s))
	end
	buildBoards(root)
	buildSlicks()
	buildThorns(out)
	print(
		string.format(
			"[Night3] hazards built: %d chime lines, %d loose stones, %d rotten boards, %d wet patches, %d blackthorn",
			#chimes,
			#stones,
			#boards,
			#slicks,
			#thorns
		)
	)
end

function Hazards.init(game_)
	Game = game_
end

-- Back as built, out (armed) or not.
local APPLY = {
	chimes = function(c: Chime, on: boolean)
		c.down = false
		c.nextClink = 0
		c.nextBrush = 0
		for i, p in c.parts do
			p.CFrame = c.homes[i]
		end
		c.model.Parent = if on then folder else nil
	end,
	stones = function(s: Stone, on: boolean)
		s.state = "Hanging"
		s.part.CFrame = s.home
		s.part.CanCollide = false
		-- (The loose ones are a shade darker than sound stone: a tell, for anyone who looks up.)
		s.part.Color = if on then C.CryptStone:Lerp(C.CryptDark, 0.35) else C.CryptStone
	end,
	boards = function(b: Board, on: boolean)
		b.strain = 0
		b.broken = false
		table.clear(b.on)
		showBoard(b, on, false)
	end,
	thorns = function(th: Thorn, on: boolean)
		th.model.Parent = if on then folder else nil
	end,
}

local function arm(kind: string, list: { any }, n: number, roll: Random)
	local order = shuffled(list, roll)
	for i, item in order do
		item.armed = i <= n
		APPLY[kind](item, item.armed)
	end
end

-- New round: everything back where it was, and a fresh pick of what's out.
function Hazards.reset(difficulty: { [string]: any }, roll: Random)
	token += 1
	mode = if difficulty and COUNTS[difficulty.Mode] then difficulty.Mode else "Medium"
	local n = COUNTS[mode]
	table.clear(hinted)
	table.clear(seaTime)
	table.clear(seaTick)
	table.clear(slickCd)
	table.clear(slickTick)
	table.clear(thornTick)
	table.clear(thornLimp)
	table.clear(lastPos)
	waveAt = nil
	nextWave = math.huge
	lastDraw = 0
	arm("chimes", chimes, n.chimes, roll)
	arm("stones", stones, n.stones, roll)
	arm("boards", boards, n.boards, roll)
	arm("thorns", thorns, n.thorns, roll)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("Snared", nil)
		p:SetAttribute("Limping", nil)
	end
end

local function loop(my: number)
	local last = os.clock()
	while my == token do
		task.wait(0.25)
		local t = os.clock()
		local dt = math.min(0.5, t - last)
		last = t
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if not r or not alive(p) then
				lastPos[p] = nil
				continue
			end
			local now = r.Position
			local prev = lastPos[p] or now
			lastPos[p] = now
			if (now - prev).Magnitude > 40 then
				prev = now -- (a teleport: a respawn, a debug jump)
			end
			local speed = flat(now - prev).Magnitude / math.max(dt, 0.05)
			local zone = Demon.zoneOf(now)
			if zone == "Island" then
				checkSea(p, now, t)
				checkThorns(p, now, speed, t)
				checkBoards(p, now, dt)
			else
				checkChimes(p, prev, now, t)
				checkStones(p, now)
				checkBoards(p, now, dt)
				checkSlick(p, now, speed, t)
			end
		end
		decayBoards(dt)
		waves(t)
		-- The chimes click in the draught when someone's close.
		for _, c in chimes do
			if c.armed and not c.down and t > c.nextClink then
				local mid = (c.a + c.b) / 2
				for _, p in Game.Survivors.alivePlayers() do
					local r = Game.Survivors.root(p)
					if r and (r.Position - mid).Magnitude < 22 then
						c.nextClink = t + 3 + math.random() * 4
						sfx("N3Bones", mid, { Volume = 0.16, PlaybackSpeed = 2.4, RollOffMaxDistance = 34 })
						break
					end
				end
			end
		end
	end
end

function Hazards.start()
	nextWave = os.clock() + math.random(WAVE_GAP[1], WAVE_GAP[2])
	task.spawn(loop, token)
end

function Hazards.stop()
	token += 1
	for _, p in Players:GetPlayers() do
		p:SetAttribute("Snared", nil)
		p:SetAttribute("Limping", nil)
	end
	table.clear(lastPos)
	waveAt = nil
end

local function clearPlayer(p: Player)
	stumbleSerial[p] = nil
	lastPos[p] = nil
	seaTime[p] = nil
	thornLimp[p] = nil
	for _, b in boards do
		b.on[p] = nil
	end
	if p.Parent then
		p:SetAttribute("Snared", nil)
		p:SetAttribute("Limping", nil)
	end
end

function Hazards.onPlayerDied(p: Player)
	clearPlayer(p)
end

function Hazards.onPlayerRespawned(p: Player)
	clearPlayer(p)
end

Players.PlayerRemoving:Connect(function(p)
	clearPlayer(p)
	hinted[p] = nil
	slickCd[p] = nil
	slickTick[p] = nil
	seaTick[p] = nil
	thornTick[p] = nil
end)

-- Studio: everything out at once (and reset), to walk round and try them all.
function Hazards.armAll()
	for kind, list in { chimes = chimes, stones = stones, boards = boards, thorns = thorns } do
		for _, item in list do
			item.armed = true
			APPLY[kind](item, true)
		end
	end
end

-- Studio: what's out this round.
function Hazards.describe(): { string }
	local out = { "mode " .. mode }
	for _, c in chimes do
		if c.armed then
			local l = (c.a + c.b) / 2 - O
			table.insert(
				out,
				string.format("chimes%s (%.0f, %.0f, %.0f)", if c.down then " DOWN" else "", l.X, l.Y, l.Z)
			)
		end
	end
	for _, s in stones do
		if s.armed then
			local l = s.pos - O
			table.insert(out, string.format("stone %s (%.0f, %.0f)", s.state, l.X, l.Z))
		end
	end
	for _, b in boards do
		if b.armed then
			local l = b.home.Position - O
			table.insert(out, string.format("board%s (%.0f, %.0f)", if b.broken then " BROKEN" else "", l.X, l.Z))
		end
	end
	local n = 0
	for _, th in thorns do
		if th.armed then
			n += 1
		end
	end
	table.insert(out, n .. " blackthorn")
	return out
end

return Hazards
