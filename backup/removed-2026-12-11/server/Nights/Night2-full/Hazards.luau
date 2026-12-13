-- ModuleScript → Server.Nights.Night2.Hazards
-- The mine itself, out to get you. Every hazard warns you first and none of them kills outright:
-- each one costs noise, time, light or health, and the noise feeds the teacher and the
-- blindlings like any other (Game.Noise).
--
--   Loose roof     a pale, cracked slab under the rock with grit sifting off it and old rubble
--                  beneath. Any racket close by (running counts) cracks it: a groan and a burst
--                  of dust, then a second later it comes down. It hurts, floors you, and the
--                  crash carries a long way.
--   Rotten boards  the old plank walks over the Black Pool are quiet where wading is loud, but
--                  some boards are rotten: darker, sagging, a board missing. They creak as you
--                  step on; stop on one, or run onto it, and you're in the black water with a
--                  splash, candle out.
--   Bad air        two pockets where a candle won't burn: a dead canary in its cage at the
--                  mouth, chalk warnings, the flame shrinking as you go in (client). Linger and
--                  you start to choke.
--   Tin cans       Tom strung wires across some passages with old tins on them. Walk through one
--                  and they clatter (it hears); crouch to step over. They rattle when IT passes
--                  too, which is the point.
--
-- Which slabs are loose, which boards are rotten and which wires are strung is dealt afresh every
-- round (Hazards.reset). Map.luau builds it all (before the hides, which keep clear of it);
-- Objectives ticks it and hands it its helpers (snuff, knockdown, notify...).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Night2)
local Props = require(script.Parent.Props)

local Hazards = {}

local O = Shared.Layout.Origin
local UP = Vector3.yAxis
local C = Props.C
local R = Props.rand

export type Helpers = {
	L: (number, number, number) -> Vector3,
	floorAt: (number, number, boolean?) -> Vector3,
}
export type Hooks = {
	sfx: (string, Vector3, { [string]: any }?) -> (),
	notify: (Player?, string, Color3?) -> (),
	say: (string, number, Player?, string, Color3?) -> (),
	snuff: (Player, string?) -> (),
	knockdown: (Player, Vector3, number, string) -> (),
	live: () -> boolean, -- the round's on (not between rounds)
}

local Game
local hooks: Hooks
local token = 0

local AMBER = Color3.fromRGB(255, 196, 120)
local COLD = Color3.fromRGB(170, 200, 255)
local RED = Color3.fromRGB(236, 206, 190) -- (an alarm: warm off-white, never a red shout)

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.zAxis
end

local function part(parent: Instance, props: { [string]: any }): Part
	return Props.part(parent, props)
end

local function clearBox(cf: CFrame, size: Vector3): boolean
	overlap.FilterDescendantsInstances = { workspace.Terrain }
	return #workspace:GetPartBoundsInBox(cf, size, overlap) == 0
end

-- Damage that goes through the normal death flow (Survivors → Round), with its own card.
local function hurt(p: Player, dmg: number, title: string, text: string, cause: string, feed: string): boolean
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return false
	end
	local lethal = h.Health - dmg <= 0
	if lethal then
		Net.Event:FireClient(p, "Card", title, text, 3)
		Net.Event:FireAllClients("Feed", p.DisplayName .. " " .. feed .. ".")
		p:SetAttribute("DeathCause", cause)
	end
	h:TakeDamage(dmg)
	return lethal
end

-- Loose roof ---------------------------------------------------------------------------------------

type Piece = { part: BasePart, home: CFrame, collide: boolean }
type Roof = {
	model: Model,
	pieces: { Piece },
	crack: BasePart,
	dust: ParticleEmitter,
	at: Vector3, -- the slab
	floor: Vector3, -- where it lands
	live: boolean,
	state: string, -- "Up" | "Cracking" | "Down"
}
local roofs: { Roof } = {}
local ROOFS_LIVE = 5

-- Unshored rock (no timbering in these): natural passages, the junction's roof, the Warrens.
local ROOF_TRIES = {
	{ -61, 24 }, -- the passage down to the Teeth
	{ -60, 46 },
	{ -177, 30 }, -- the camp passage
	{ 79, 52 }, -- the passage from the pool up to the junction
	{ -108, -108 }, -- the Warrens
	{ -110, -54 },
	{ 106, -26 }, -- the grotto passage
	{ 84, 4 }, -- the junction
	{ 128, 126 }, -- the chapel passage
}

local function buildRoof(h: Helpers, folder: Instance, x: number, z: number): Roof?
	local size = Vector3.new(3.4, 0.9, 2.8)
	for _, off in
		{
			Vector3.zero,
			Vector3.new(1.5, 0, 0),
			Vector3.new(-1.5, 0, 0),
			Vector3.new(0, 0, 1.5),
			Vector3.new(0, 0, -1.5),
			Vector3.new(3, 0, 0),
			Vector3.new(-3, 0, 0),
		}
	do
		local f = Props.floor(h.floorAt(x, z) + off + UP * 2, 4)
		local cc = f and Props.ceiling(f + UP * 2, 30)
		if not f or not cc or cc.Y - f.Y < 6 then
			continue
		end
		-- Nothing between the slab and the floor (no beam, lantern or stalactite in its way).
		local column = CFrame.new(Vector3.new(f.X, (f.Y + cc.Y) / 2, f.Z))
		if not clearBox(column, Vector3.new(4.4, cc.Y - f.Y - 0.8, 4.4)) then
			continue
		end
		local m = Instance.new("Model")
		m.Name = "LooseRoof"
		m.Parent = folder
		local yaw = CFrame.Angles(0, R(0, 6.28), 0)
		local cf = CFrame.new(cc - UP * (size.Y / 2 - 0.25)) * yaw
		local slab = part(m, {
			Name = "LooseSlab",
			Size = size,
			CFrame = cf * CFrame.Angles(math.rad(R(-5, 5)), 0, math.rad(R(-5, 5))),
			Color = C.StonePale:Lerp(C.Stone, R(0, 0.4)),
			Material = Enum.Material.Slate,
			CanCollide = false,
		})
		local crack = part(m, {
			Name = "Crack",
			Size = Vector3.new(size.X * 0.8, 0.06, 0.14),
			CFrame = slab.CFrame * CFrame.new(0, -size.Y / 2 - 0.02, R(-0.4, 0.4)) * CFrame.Angles(0, R(-0.4, 0.4), 0),
			Color = Color3.fromRGB(24, 20, 18),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
		local pieces: { Piece } = { { part = slab, home = slab.CFrame, collide = false } }
		for _, sx in { -1, 1 } do
			local s = R(0.7, 1.1)
			local chunk = part(m, {
				Name = "LooseChunk",
				Size = Vector3.new(s * 1.2, s * 0.7, s),
				CFrame = cf
					* CFrame.new(sx * (size.X / 2 + s * 0.4), size.Y / 2 - s * 0.3, R(-0.6, 0.6))
					* CFrame.Angles(R(-0.4, 0.4), R(0, 6), R(-0.4, 0.4)),
				Color = C.Stone:Lerp(C.StoneDark, R()),
				Material = Enum.Material.Rock,
				CanCollide = false,
			})
			table.insert(pieces, { part = chunk, home = chunk.CFrame, collide = false })
		end
		table.insert(pieces, { part = crack, home = crack.CFrame, collide = false })
		-- What's holding it up (for now).
		Props.pin(m, cc - UP * 0.1, UP)
		-- Grit sifting off it, faint enough to miss if you're not looking up (lit by nothing:
		-- particles ignore local lights, so it carries its own dim colour).
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, -size.Y / 2, 0)
		att.Parent = slab
		local dust = Instance.new("ParticleEmitter")
		dust.Name = "Grit"
		dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
		dust.Color = ColorSequence.new(Color3.fromRGB(96, 90, 82))
		dust.LightInfluence = 0
		dust.LightEmission = 0
		dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0.4) })
		dust.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		dust.Lifetime = NumberRange.new(1.4, 2.4)
		dust.Speed = NumberRange.new(0, 0.6)
		dust.Acceleration = Vector3.new(0, -7, 0)
		dust.SpreadAngle = Vector2.new(25, 25)
		dust.EmissionDirection = Enum.NormalId.Bottom
		dust.Rate = 2.5
		dust.Parent = att
		-- It's come down here before.
		Props.rubble(folder, f, 5, 1.4, 0.55)
		return {
			model = m,
			pieces = pieces,
			crack = crack,
			dust = dust,
			at = slab.Position,
			floor = f,
			live = true,
			state = "Up",
		}
	end
	return nil
end

local function resetRoof(r: Roof)
	for _, pc in r.pieces do
		pc.part.Anchored = true
		pc.part.CanCollide = pc.collide
		pc.part.CFrame = pc.home
		pc.part.AssemblyLinearVelocity = Vector3.zero
		pc.part.AssemblyAngularVelocity = Vector3.zero
	end
	r.crack.Transparency = 0
	r.dust.Rate = 2.5
	r.dust.Enabled = true
	r.state = "Up"
end

local function dropRoof(r: Roof)
	if r.state ~= "Cracking" then
		return
	end
	r.state = "Down"
	r.dust.Enabled = false
	r.crack.Transparency = 1
	local my = token
	for _, pc in r.pieces do
		if pc.part ~= r.crack then
			pc.part.Anchored = false
			pc.part.CanCollide = true
			pc.part.AssemblyLinearVelocity = Vector3.new(R(-3, 3), -8, R(-3, 3))
			pc.part.AssemblyAngularVelocity = Vector3.new(R(-4, 4), R(-4, 4), R(-4, 4))
		end
	end
	local fall = math.sqrt(2 * math.max(1, r.at.Y - r.floor.Y) / workspace.Gravity)
	task.delay(fall, function()
		if my ~= token then
			return
		end
		hooks.sfx("N2RockDrop", r.floor, { Volume = 1.7, RollOffMaxDistance = 260 })
		hooks.sfx("N2Rocks", r.floor + UP * 2, { Volume = 1.2, PlaybackSpeed = 0.8 })
		Net.Event:FireAllClients("N2Rockfall", r.floor)
		Game.Noise.emit(r.floor, 80, "Rockfall")
		for _, p in Game.Survivors.alivePlayers() do
			local root = Game.Survivors.root(p)
			if root and not p:GetAttribute("Hidden") then
				local d = root.Position - r.floor
				if Vector3.new(d.X, 0, d.Z).Magnitude < 4.6 and d.Y < 8 then
					local died = hurt(
						p,
						28,
						"CRUSHED",
						"The roof had warned you.",
						"Crushed by the roof",
						"was crushed by falling rock"
					)
					if not died then
						hooks.knockdown(
							p,
							flat(d) * 18 + UP * 8,
							1.6,
							"The roof came down on you! Get up and get clear."
						)
					end
				end
			end
		end
		-- Anything small underneath is under it now.
		local minions = workspace:FindFirstChild("Minions")
		if minions and Game.Minions then
			for _, m in minions:GetChildren() do
				local mr = m:IsA("Model") and m.PrimaryPart
				if mr and m:GetAttribute("MinionState") ~= "Dead" then
					local d = mr.Position - r.floor
					if Vector3.new(d.X, 0, d.Z).Magnitude < 4 and math.abs(d.Y) < 6 then
						Game.Minions.damage(m, r.at, 5)
					end
				end
			end
		end
	end)
	-- Settled: it stays where it fell, walk-through, for the rest of the round.
	task.delay(3, function()
		if my ~= token then
			return
		end
		for _, pc in r.pieces do
			if pc.part ~= r.crack then
				pc.part.Anchored = true
				pc.part.CanCollide = false
			end
		end
	end)
end

local function crackRoof(r: Roof)
	if not r.live or r.state ~= "Up" then
		return
	end
	r.state = "Cracking"
	local my = token
	hooks.sfx("N2Creak", r.at, { Volume = 1.4, PlaybackSpeed = 0.42, RollOffMaxDistance = 90 })
	hooks.sfx("N2Rocks", r.at, { Volume = 0.5, PlaybackSpeed = 1.6 })
	Net.Event:FireAllClients("N2Crack", r.at)
	r.dust.Rate = 45
	task.delay(1.15, function()
		if my == token then
			dropRoof(r)
		end
	end)
end

-- Rotten boards over the Black Pool ----------------------------------------------------------------

type Seg = {
	cf: CFrame, -- deck centre, LookVector along the walk
	len: number,
	planks: { { part: BasePart, home: CFrame } },
	rotten: boolean,
	broken: boolean,
	on: { [Player]: number },
	bed: number, -- the pool floor under it
}
type Walk = { segs: { Seg } }
local walks: { Walk } = {}
local SEG = 4 -- about this long a span (each walk's spans divide it evenly)
local DECK = 3.1
local ROT = Color3.fromRGB(38, 34, 28)

-- A plank walk from the dry shore at local `a` out to local `b` (an island, the far shore).
-- Its deck sits level with the passage floor (`level`); posts stand on the pool's bed.
local function buildWalk(h: Helpers, folder: Instance, rock: Instance?, a: Vector2, b: Vector2, level: Vector2): Walk
	local walk: Walk = { segs = {} }
	local fa = h.floorAt(a.X, a.Y)
	local A = Vector3.new(fa.X, 0, fa.Z)
	local B = O + Vector3.new(b.X, 0, b.Y)
	local along = flat(B - A)
	local total = (B - A).Magnitude
	local n = math.max(1, math.floor(total / SEG + 0.5))
	local len = total / n
	local top = h.floorAt(level.X, level.Y).Y + 0.22
	-- Formations in the way come out (a stalagmite through the planks; one hanging into your face).
	if rock then
		for _, d in rock:GetDescendants() do
			if d:IsA("BasePart") then
				local rel = d.Position - A
				local t = rel:Dot(along)
				local side = (rel - along * t)
				side = Vector3.new(side.X, 0, side.Z)
				if t > -2 and t < total + 2 and side.Magnitude < DECK / 2 + 1.6 + d.Size.X / 2 then
					local lo, hi = d.Position.Y - d.Size.Y / 2, d.Position.Y + d.Size.Y / 2
					if hi > top - 3 and lo < top + 7.5 then
						d:Destroy()
					end
				end
			end
		end
	end
	local m = Instance.new("Model")
	m.Name = "PlankWalk"
	m.Parent = folder
	for i = 0, n - 1 do
		local c = A + along * (i * len + len / 2)
		c = Vector3.new(c.X, top, c.Z)
		local cf = CFrame.lookAt(c, c + along) * CFrame.Angles(0, math.rad(R(-2, 2)), 0)
		local bedHit = Props.floor(c, 2)
		local bed = if bedHit then bedHit.Y else top - 4
		-- Two stringers along, on posts at the near end (and the far end of the last span).
		for _, sx in { -DECK / 2 + 0.3, DECK / 2 - 0.3 } do
			part(m, {
				Name = "Stringer",
				Size = Vector3.new(0.35, 0.4, len + 0.1),
				CFrame = cf * CFrame.new(sx, -0.42, 0),
				Color = C.TimberWet,
				Material = Enum.Material.Wood,
			})
			for _, ez in if i == n - 1 then { len / 2 - 0.2, -len / 2 + 0.2 } else { len / 2 - 0.2 } do
				local topPt = (cf * CFrame.new(sx, -0.62, ez)).Position
				local g = Props.floor(topPt, 0.5)
				if g and topPt.Y - g.Y > 0.25 then
					part(m, {
						Name = "Post",
						Size = Vector3.new(0.4, topPt.Y - g.Y + 0.3, 0.4),
						CFrame = CFrame.new((topPt + g) / 2 - UP * 0.15) * CFrame.Angles(0, R(0, 6), 0),
						Color = C.TimberWet:Lerp(C.TimberDark, R()),
						Material = Enum.Material.Wood,
					})
				end
			end
		end
		local seg: Seg = { cf = cf, len = len, planks = {}, rotten = false, broken = false, on = {}, bed = bed }
		for k = 0, 4 do
			local pl = part(m, {
				Name = "Plank",
				Size = Vector3.new(DECK, 0.22, len / 5 - 0.12),
				CFrame = cf
					* CFrame.new(R(-0.06, 0.06), -0.11, -len / 2 + len * (k + 0.5) / 5)
					* CFrame.Angles(0, math.rad(R(-2, 2)), 0),
				Color = C.Timber:Lerp(C.TimberWet, R()),
				Material = Enum.Material.WoodPlanks,
			})
			table.insert(seg.planks, { part = pl, home = pl.CFrame })
		end
		table.insert(walk.segs, seg)
	end
	return walk
end

local PLANK_GOOD: { [BasePart]: Color3 } = {}

-- This round's rotten boards: they look it (darker, sagging, one board gone) and creak.
local function dealWalk(w: Walk, rng: Random)
	for _, s in w.segs do
		s.rotten, s.broken = false, false
		table.clear(s.on)
		for _, pl in s.planks do
			local p = pl.part
			PLANK_GOOD[p] = PLANK_GOOD[p] or p.Color
			p.Anchored = true
			p.CanCollide = true
			p.Transparency = 0
			p.CFrame = pl.home
			p.Color = PLANK_GOOD[p]
		end
	end
	-- Two rotten spans, never the first or the last, never side by side.
	local picks = {}
	for i = 2, #w.segs - 1 do
		table.insert(picks, i)
	end
	local chosen = {}
	while #chosen < 2 and #picks > 0 do
		local i = table.remove(picks, rng:NextInteger(1, #picks)) :: number
		if not table.find(chosen, i - 1) and not table.find(chosen, i + 1) then
			table.insert(chosen, i)
		end
	end
	for _, i in chosen do
		local s = w.segs[i]
		s.rotten = true
		for k, pl in s.planks do
			local p = pl.part
			p.Color = ROT:Lerp(C.TimberWet, rng:NextNumber() * 0.4)
			p.CFrame = pl.home * CFrame.new(0, -0.07, 0) * CFrame.Angles(math.rad(rng:NextNumber() * 6 - 3), 0, 0)
			if k == 3 then
				-- a board already gone: the black water shows through
				p.Transparency = 1
				p.CanCollide = false
			end
		end
	end
end

local function inWater(p: Vector3): boolean
	for _, w in Shared.Layout.Water do
		if Vector2.new(p.X - w.Center.X, p.Z - w.Center.Z).Magnitude < w.Radius and p.Y < w.Top + 2.5 then
			return true
		end
	end
	return false
end

local function breakSeg(s: Seg, p: Player)
	if s.broken then
		return
	end
	s.broken = true
	local at = s.cf.Position
	hooks.sfx("N2Splinter", at, { Volume = 1.4 })
	hooks.sfx("N2Boards", at, { Volume = 0.9, PlaybackSpeed = 0.8 })
	Game.Noise.emit(at, 45, "Boards", p)
	local my = token
	-- The boards go into the water (tweened: loose physics would sink them through the bed).
	for _, pl in s.planks do
		local part0 = pl.part
		part0.CanCollide = false
		local to = CFrame.new(
			Vector3.new(part0.Position.X + R(-0.6, 0.6), s.bed + 0.14, part0.Position.Z + R(-0.6, 0.6))
		) * CFrame.Angles(0, R(0, 6.28), 0) * CFrame.Angles(math.rad(R(-8, 8)), 0, math.rad(R(-8, 8)))
		TweenService:Create(part0, TweenInfo.new(R(0.35, 0.6), Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = to,
		}):Play()
	end
	task.delay(0.6, function()
		if my ~= token then
			return
		end
		local root = Game.Survivors.root(p)
		if root and inWater(root.Position) and Game.Survivors.isAlive(p) then
			hooks.sfx("N2Splash", root.Position, { Volume = 1.6 })
			hooks.sfx("N2Wade", root.Position, { Volume = 1.1, PlaybackSpeed = 0.8 })
			Game.Noise.emit(root.Position, 75, "Splash", p)
			hooks.snuff(p, "water")
			hooks.notify(p, "The board gives way! You're in the black water. IT hears it.", RED)
		end
	end)
end

-- Bad air ----------------------------------------------------------------------------------------------

function Hazards.inBadAir(p: Vector3): boolean
	for _, z in Shared.Layout.BadAir do
		local d = p - z.Center
		if Vector3.new(d.X, 0, d.Z).Magnitude < z.Radius and math.abs(d.Y) < 9 then
			return true
		end
	end
	return false
end

local airFor: { [Player]: number } = {}
local chokeAt: { [Player]: number } = {}

-- A miner's canary cage dropped at the mouth (the bird's on its back), and the warning in chalk.
local function buildCanary(folder: Instance, writing: Instance, zone: any)
	local mouth = zone.Mouth :: Vector3
	local inward = flat(zone.Center - mouth)
	local f = Props.floor(mouth + UP * 2, 4) or mouth
	local m = Instance.new("Model")
	m.Name = "CanaryCage"
	m.Parent = folder
	local side = Vector3.new(-inward.Z, 0, inward.X)
	local c = f + side * 2.2
	local brass = Color3.fromRGB(150, 116, 56)
	part(m, {
		Name = "Base",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.12, 1.1, 1.1),
		CFrame = CFrame.new(c + UP * 0.06) * CFrame.Angles(0, 0, math.rad(90)),
		Color = brass,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	for i = 0, 7 do
		local a = i * math.pi / 4
		part(m, {
			Name = "Bar",
			Size = Vector3.new(0.05, 1.2, 0.05),
			CFrame = CFrame.new(c + Vector3.new(math.cos(a) * 0.5, 0.72, math.sin(a) * 0.5)),
			Color = brass,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
		})
	end
	part(m, {
		Name = "Top",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, 1.1, 1.1),
		CFrame = CFrame.new(c + UP * 1.36) * CFrame.Angles(0, 0, math.rad(90)),
		Color = brass,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	part(m, {
		Name = "Ring",
		Size = Vector3.new(0.06, 0.5, 0.06),
		CFrame = CFrame.new(c + UP * 1.62),
		Color = brass,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = false,
	})
	local bird = Props.egg(
		m,
		Vector3.new(0.34, 0.26, 0.5),
		CFrame.new(c + UP * 0.25) * CFrame.Angles(0, R(0, 6), math.rad(160)),
		Color3.fromRGB(196, 170, 70),
		Enum.Material.Fabric
	)
	bird.Name = "Canary"
	bird.CanCollide = false
	Props.writing(writing, f + UP * 3.6, side, zone.Sign or "BAD AIR", 5, 1.8)
	Props.writing(writing, f + UP * 2.2, -side, "NO FLAME\nPAST HERE", 5, 2.2, { scratched = true })
end

-- Tin-can wires ------------------------------------------------------------------------------------

type Wire = {
	model: Model,
	a: Vector3,
	b: Vector3,
	floorY: number,
	cans: { { part: BasePart, home: CFrame } },
	live: boolean,
	last: number,
}
local wires: { Wire } = {}
local WIRES_LIVE = 4
-- { local x, z, across the passage }
local WIRE_TRIES = {
	{ -109, -18, Vector3.new(1, 0, 0.06) }, -- into the Warrens
	{ -61, 36, Vector3.new(1, 0, -0.04) }, -- the passage to the Teeth
	{ 78, -46, Vector3.new(1, 0, 0) }, -- the powder store's drift
	{ 162, -2, Vector3.new(0, 0, 1) }, -- the shaft drift, past the cave-in
	{ -177, 22, Vector3.new(1, 0, 0) }, -- the camp passage
	{ 104, -18, Vector3.new(0.96, 0, 0.29) }, -- the grotto passage
	{ 120, 125.5, Vector3.new(0.08, 0, 1) }, -- the chapel passage
	{ 79, 60, Vector3.new(1, 0, 0.03) }, -- the pool to the junction
}

local function buildWire(h: Helpers, folder: Instance, x: number, z: number, across: Vector3): Wire?
	local dir = flat(across)
	local travel = Vector3.new(-dir.Z, 0, dir.X)
	for _, shift in { 0, 1.5, -1.5, 3, -3, 4.5, -4.5 } do
		local f = Props.floor(h.floorAt(x, z) + travel * shift + UP * 2, 4)
		if not f then
			continue
		end
		local mid = f + UP * 0.85
		local ha = Props.cast(mid, dir * 14)
		local hb = Props.cast(mid, -dir * 14)
		if not ha or not hb then
			continue
		end
		local a, b = ha.Position, hb.Position
		local span = (a - b).Magnitude
		if span < 4 or span > 22 then
			continue
		end
		local cf = CFrame.lookAt((a + b) / 2, a)
		if not clearBox(cf, Vector3.new(0.8, 1.2, span - 1)) then
			continue
		end
		local m = Instance.new("Model")
		m.Name = "TinWire"
		m.Parent = folder
		part(m, {
			Name = "Wire",
			Size = Vector3.new(0.05, 0.05, span + 0.4),
			CFrame = cf,
			Color = Color3.fromRGB(88, 84, 78),
			Material = Enum.Material.Metal,
			Reflectance = 0.25,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
		Props.pin(m, a - dir * 0.1, dir, 1.6)
		Props.pin(m, b + dir * 0.1, -dir, 1.6)
		local w: Wire = { model = m, a = a, b = b, floorY = f.Y, cans = {}, live = true, last = 0 }
		for _, t in { 0.32, 0.46, 0.55, 0.7 } do
			local hang = b:Lerp(a, t + R(-0.03, 0.03))
			local drop = R(0.25, 0.4)
			part(m, {
				Name = "String",
				Size = Vector3.new(0.03, drop, 0.03),
				CFrame = CFrame.new(hang - UP * drop / 2),
				Color = C.Rope,
				Material = Enum.Material.Fabric,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
			})
			local can = part(m, {
				Name = "Tin",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.48, 0.34, 0.34),
				CFrame = CFrame.new(hang - UP * (drop + 0.23)) * CFrame.Angles(0, R(0, 6), math.rad(90)),
				Color = Color3.fromRGB(120, 112, 98):Lerp(C.Rust, R()),
				Material = Enum.Material.CorrodedMetal,
				Reflectance = 0.12,
				CanCollide = false,
				CanQuery = false,
			})
			table.insert(w.cans, { part = can, home = can.CFrame })
		end
		return w
	end
	return nil
end

local function rattle(w: Wire, p: Player?)
	local t = os.clock()
	if t - w.last < 3 then
		return
	end
	w.last = t
	local mid = (w.a + w.b) / 2
	hooks.sfx("N2Clank", mid, { Volume = 0.9, PlaybackSpeed = 1.9, RollOffMaxDistance = 140 })
	hooks.sfx("N2Click2", mid, { Volume = 0.8, PlaybackSpeed = 0.75 })
	if p then
		Game.Noise.emit(mid, 65, "Tins", p)
		hooks.say("tins" .. p.UserId, 60, p, "Tins on a wire! Everything heard that. (Crouch to step over.)", RED)
	end
	local my = token
	task.spawn(function()
		for i = 1, 9 do
			if my ~= token then
				return
			end
			local k = (1 - i / 10) * 0.6
			for _, c in w.cans do
				c.part.CFrame = c.home * CFrame.Angles(R(-k, k), 0, R(-k, k))
			end
			task.wait(0.07)
		end
		for _, c in w.cans do
			c.part.CFrame = c.home
		end
	end)
end

-- Did a step from p0 to p1 cross the wire (on the ground plane)?
local function crosses(p0: Vector3, p1: Vector3, a: Vector3, b: Vector3): boolean
	local function orient(ax: number, az: number, bx: number, bz: number, cx: number, cz: number): number
		return (bx - ax) * (cz - az) - (bz - az) * (cx - ax)
	end
	local d1 = orient(a.X, a.Z, b.X, b.Z, p0.X, p0.Z)
	local d2 = orient(a.X, a.Z, b.X, b.Z, p1.X, p1.Z)
	local d3 = orient(p0.X, p0.Z, p1.X, p1.Z, a.X, a.Z)
	local d4 = orient(p0.X, p0.Z, p1.X, p1.Z, b.X, b.Z)
	return d1 * d2 < 0 and d3 * d4 < 0
end

-- Build ------------------------------------------------------------------------------------------------

-- Everything at server boot (Map.build, before the hides). Returns points the hides keep clear of.
function Hazards.build(h: Helpers, folder: Instance, writing: Instance, rock: Instance?): { Vector3 }
	local keep: { Vector3 } = {}
	table.clear(roofs)
	table.clear(walks)
	table.clear(wires)
	for _, t in ROOF_TRIES do
		local r = buildRoof(h, folder, t[1], t[2])
		if r then
			table.insert(roofs, r)
			table.insert(keep, r.floor)
		end
	end
	-- The plank walks: the Teeth shore out to the island, and the junction shore out to it.
	for _, w in
		{
			-- (short of the island's toolbox, which faces the first one)
			{ Vector2.new(33, 105.5), Vector2.new(67.8, 112.5) },
			{ Vector2.new(77, 76), Vector2.new(72.6, 110.6) },
		}
	do
		local walk = buildWalk(h, folder, rock, w[1], w[2], Vector2.new(28, 106))
		table.insert(walks, walk)
		for _, s in walk.segs do
			table.insert(keep, s.cf.Position)
		end
	end
	for _, z in Shared.Layout.BadAir do
		buildCanary(folder, writing, z)
		table.insert(keep, z.Mouth)
	end
	for _, t in WIRE_TRIES do
		local w = buildWire(h, folder, t[1], t[2], t[3])
		if w then
			table.insert(wires, w)
			table.insert(keep, (w.a + w.b) / 2)
		end
	end
	print(
		string.format(
			"[Night2] hazards: %d loose roofs, %d plank walks, %d tin wires, %d bad-air pockets",
			#roofs,
			#walks,
			#wires,
			#Shared.Layout.BadAir
		)
	)
	return keep
end

function Hazards.init(game_, h: Hooks)
	Game = game_
	hooks = h
	-- A racket close to a loose slab brings it down (running counts: Survivors' sprint noise).
	Game.Noise.listen(function(pos: Vector3, radius: number, kind: string)
		if not hooks.live() or radius < 40 or kind == "Rockfall" or kind == "Phone" then
			return
		end
		for _, r in roofs do
			if r.live and r.state == "Up" and (pos - r.floor).Magnitude < 24 then
				crackRoof(r)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		airFor[p] = nil
		chokeAt[p] = nil
		for _, w in walks do
			for _, s in w.segs do
				s.on[p] = nil
			end
		end
	end)
end

-- A fresh deal: which slabs are loose, which boards rotten, which wires strung.
function Hazards.reset(rng: Random)
	token += 1
	table.clear(airFor)
	table.clear(chokeAt)
	local order = {}
	for i in roofs do
		table.insert(order, i)
	end
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	for k, i in order do
		local r = roofs[i]
		resetRoof(r)
		r.live = k <= ROOFS_LIVE
		for _, pc in r.pieces do
			pc.part.Transparency = if r.live then 0 else 1
		end
		r.crack.Transparency = if r.live then 0 else 1
		r.dust.Enabled = r.live
	end
	for _, w in walks do
		dealWalk(w, rng)
	end
	local wo = {}
	for i in wires do
		table.insert(wo, i)
	end
	for i = #wo, 2, -1 do
		local j = rng:NextInteger(1, i)
		wo[i], wo[j] = wo[j], wo[i]
	end
	for k, i in wo do
		local w = wires[i]
		w.live = k <= WIRES_LIVE
		w.last = 0
		for _, d in w.model:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Pin" then
				d.Transparency = if w.live then 0 else 1
			end
		end
		for _, c in w.cans do
			c.part.CFrame = c.home
		end
	end
end

function Hazards.stop()
	token += 1
	table.clear(airFor)
	table.clear(chokeAt)
end

local lastAt: { [any]: Vector3 } = {}

-- Every Objectives tick (~4 Hz) while the round runs.
function Hazards.tick(dt: number)
	local t = os.clock()
	local alive = Game.Survivors.alivePlayers()
	for _, p in alive do
		local root = Game.Survivors.root(p)
		if not root then
			continue
		end
		local pos = root.Position
		local hidden = p:GetAttribute("Hidden") == true
		-- Loose roof: walking under it, you hear (and see) it.
		if not hidden then
			for _, r in roofs do
				if r.live and r.state == "Up" then
					local d = pos - r.floor
					if Vector3.new(d.X, 0, d.Z).Magnitude < 6 and d.Y < 8 then
						hooks.say(
							"roof" .. p.UserId,
							120,
							p,
							"Grit sifts from the roof. It's loose: stay quiet under it.",
							AMBER
						)
					end
				end
			end
		end
		-- Rotten boards.
		for _, w in walks do
			for _, s in w.segs do
				if not s.rotten or s.broken then
					continue
				end
				local lp = s.cf:PointToObjectSpace(pos)
				local onIt = not hidden
					and math.abs(lp.X) < DECK / 2 + 0.2
					and math.abs(lp.Z) < s.len / 2 + 0.1
					and lp.Y > 1
					and lp.Y < 4.6
				if onIt then
					if not s.on[p] then
						s.on[p] = t
						hooks.sfx("N2Creak", s.cf.Position, { Volume = 1, PlaybackSpeed = 1.1 + math.random() * 0.3 })
						Game.Noise.emit(s.cf.Position, 16, "Creak", p)
						hooks.say(
							"rot" .. p.UserId,
							90,
							p,
							"The board sags under you. It's rotten: keep moving, don't run.",
							AMBER
						)
						if p:GetAttribute("Sprinting") then
							breakSeg(s, p)
						end
					elseif p:GetAttribute("Sprinting") or t - s.on[p] > 0.9 then
						breakSeg(s, p)
					end
				else
					s.on[p] = nil
				end
			end
		end
		-- Bad air.
		if Hazards.inBadAir(pos) then
			airFor[p] = (airFor[p] or 0) + dt
			if p:GetAttribute("CandleLit") and airFor[p] > 1.4 then
				hooks.snuff(p, "air")
			end
			if airFor[p] > 8 and not hidden and t - (chokeAt[p] or 0) > 2.5 then
				chokeAt[p] = t
				Net.Event:FireClient(p, "N2Choke")
				hooks.say("choke" .. p.UserId, 30, p, "You can't get your breath. Get out of the bad air!", RED)
				hurt(
					p,
					3,
					"BAD AIR",
					"The candle went out to warn you. You stayed anyway.",
					"Choked on bad air",
					"choked on the bad air"
				)
			end
		else
			airFor[p] = math.max(0, (airFor[p] or 0) - dt * 2)
		end
		-- Tin wires.
		local prev = lastAt[p]
		lastAt[p] = pos
		if prev and not hidden then
			for _, w in wires do
				if w.live and crosses(prev, pos, w.a, w.b) then
					local up = pos.Y - w.floorY
					if up > 0.5 and up < 6.5 then
						if p:GetAttribute("Crouching") then
							hooks.say(
								"stepover" .. p.UserId,
								120,
								p,
								"You step carefully over a wire of old tins.",
								COLD
							)
						else
							rattle(w, p)
						end
					end
				end
			end
		end
	end
	-- It sets the tins off too (no noise for it to hear: the warning's for you).
	local _, _, mr = Game.Monster.parts()
	if mr then
		local prev = lastAt[Game.Monster]
		lastAt[Game.Monster] = mr.Position
		if prev then
			for _, w in wires do
				if w.live and crosses(prev, mr.Position, w.a, w.b) then
					rattle(w, nil)
				end
			end
		end
	end
	for k in lastAt do
		if typeof(k) == "Instance" and k:IsA("Player") and k.Parent == nil then
			lastAt[k] = nil
		end
	end
end

-- Studio: set off the nearest of something (GigglesDebug "night", "hazard", what).
function Hazards.debug(p: Player, what: string?): string
	local root = Game.Survivors.root(p)
	if not root then
		return "no character"
	end
	local pos = root.Position
	if what == "roof" then
		local best, bd = nil, math.huge
		for _, r in roofs do
			if r.live and r.state == "Up" and (r.floor - pos).Magnitude < bd then
				best, bd = r, (r.floor - pos).Magnitude
			end
		end
		if best then
			crackRoof(best)
			return string.format("cracked a roof %.0f studs away", bd)
		end
		return "no loose roof left"
	elseif what == "tins" then
		local best, bd = nil, math.huge
		for _, w in wires do
			local mid = (w.a + w.b) / 2
			if w.live and (mid - pos).Magnitude < bd then
				best, bd = w, (mid - pos).Magnitude
			end
		end
		if best then
			best.last = 0
			rattle(best, p)
			return string.format("rattled tins %.0f studs away", bd)
		end
		return "no tin wire strung"
	end
	local lines = {}
	for _, r in roofs do
		if r.live then
			local l = r.floor - O
			table.insert(lines, string.format("roof (%d, %d) %s", l.X, l.Z, r.state))
		end
	end
	for _, w in wires do
		if w.live then
			local l = (w.a + w.b) / 2 - O
			table.insert(lines, string.format("tins (%d, %d)", l.X, l.Z))
		end
	end
	for wi, w in walks do
		for i, s in w.segs do
			if s.rotten then
				table.insert(lines, string.format("walk %d board %d%s", wi, i, if s.broken then " (broken)" else ""))
			end
		end
	end
	return table.concat(lines, "; ")
end

return Hazards
