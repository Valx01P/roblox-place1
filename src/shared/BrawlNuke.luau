-- ModuleScript → ReplicatedStorage.Shared.BrawlNuke
-- The town brawl's nuke: its switch, its two squares and every number.
-- Requires nothing (Shared.Config requires it).
--
-- 2026-12-17, the owner: "and then one more weapon, which is a nuke, which explodes literally
-- everything, players only have one, it's just for the meme, it kills everyone and destroys
-- everything in the map, just obliterated, in theory it could be used strategically if say i had
-- two lives and my oppenent had one and i just wanted to get it over with and win". And then: "it
-- drops a massive bomb slowly from the sky that explodes everything when it touches the ground".
--
-- The one switch. `false`: the brawl exactly as it was: no square, nothing lent, the server part
-- not listed (Server.Nights.Career's PARTS), the client part inert, and none of Career/Brawl's
-- fellAll and Career/Demolish's raze and hide is ever called.
local BRAWL_NUKE = true

-- What it is:
--   • One a fighter, a brawl. The square NUKE is on every fighter's hotbar from the brawl's start
--     (the player attribute Attr, set and cleared by server Career/BrawlNuke with the brawl's own
--     "Brawl" attribute). A click with it in hand spends it: Attr goes and SpentAttr comes, so the
--     square in its place reads NUKE USED for the rest of that brawl, falls and all. Nothing of
--     either is saved, and neither is on anybody outside a brawl.
--   • The click drops one massive bomb: it appears Height studs over the middle of the town and
--     comes straight down, nose first, at one pace for Fall seconds, in plain sight of everyone
--     (the clients draw it off the server's clock; it's no part on the server, so nothing can be
--     shot at, stood on or stopped). Only one is ever in the sky: a click while one is falling
--     does nothing and spends nothing.
--   • When its nose is at the ground (the ground under it: a roof in the way doesn't hold it up,
--     and the house it stands in is the first to go), server Career/BrawlNuke:
--       - fells every fighter on their feet, wherever they are and whatever protects them
--         (Career/Brawl.fellAll): each of the others a kill for whoever dropped it, their own fall
--         a death and nobody's kill. The brawl has no lives: a match is first to its count of
--         kills (or the clock), so a fighter that many kills short of the count ends the match
--         with it, and one further behind is that many kills nearer. A match it wins ends
--         Encore seconds later, not at once: the truck waits for the blast to be seen.
--       - breaks every turret, whoever's;
--       - then, as the shockwave runs out from there at Wave studs a second, nearest first:
--         throws a little of every building and hides the rest of it down to its floor
--         (Career/Demolish.blast, then its raze), knocks down every lamp post, mailbox, sign and
--         bin (Career/Ram.knock), blows every car, pump and helicopter (server/Gun.carHit),
--         lays every tree and power pole in town flat, pointing away from the blast, and hides
--         what else stands (hedges, bushes, the field's fence and bales, the farm's lean-to, the
--         park's benches, swings and fountain: Demolish.hide).
--     What's left: the ground, the roads and the railway, floors and foundations, the rubble,
--     rocks, stumps, the mopeds (nothing in the game breaks one), the truck, and everything
--     outside the town. Everyone is back on their feet as after any fall, in a town that's flat
--     till the brawl ends (the town is built again on the way home, as after every job).
--   • What it looks and sounds like: client Career/BrawlNuke, off the one event below.

local N = {
	Item = "BrawlNuke", -- the square that drops it
	SpentItem = "BrawlNukeSpent", -- ...and the one in its place once it's used
	Attr = "BrawlNuke", -- player attribute: true while their one is still theirs
	SpentAttr = "BrawlNukeSpent", -- ...and true from its use to the brawl's end
	Fighter = "Brawl", -- the brawl's own attribute (Shared.Brawl.Attr): true while you're a fighter
	Event = "BrawlNuke", -- Net.Event's kind: "drop" | "boom" | "clear"

	-- The fall.
	Height = 900, -- studs over the ground its nose starts (the tallest roof in town is 74)
	Fall = 14, -- seconds to the ground: 64 studs a second, a third of its own length
	Long = 220, -- studs, nose to tail: four houses end to end
	Wide = 79, -- studs across its body (a house is 50 to 100 wide; the shape's own 0.36 of Long)

	-- The blast.
	Wave = 220, -- studs a second the shockwave runs: the furthest building (850 studs) in 3.9 s
	Reach = 1020, -- studs it runs to (the town's far corner is 1,042 from its middle)
	Ball = 260, -- studs: the fireball's radius at its widest
	Cloud = 520, -- studs: how high the mushroom cloud's cap stands
	CloudFor = 34, -- seconds it stands before it thins away
	Encore = 4, -- seconds a match it wins goes on for, so the blast is seen (a fall lasts 5)

	-- What the shockwave does to the town (server).
	Debris = 12, -- parts of a building thrown, at the most: the rest of it is hidden where it stands
	DebrisReach = 22, -- studs round the face that meets the wave those parts are taken from
	Chunk = 450, -- parts of one building hidden a frame, at the most
	Budget = 0.005, -- seconds of a frame the breaking may take before the rest waits for the next
	Trees = 6, -- trees laid flat a frame, at the most
	Stray = 45, -- studs a building's box may stand off its foundation (27 at the most, as built)...
	Widest = 260, -- ...and across (the mansion's 181) before it's taken for thrown out of shape: boxOf
	Knock = 70, -- studs a second a lamp post is hit at (Career/Ram's own least is 8)
	CarDamage = 1000000, -- off every car, pump and helicopter: past any of their healths
	TurretDamage = 1000000,
}

-- The squares (Config takes them in as its own: Config.Items, Config.ItemOrder; Only keeps them to
-- a Career round, and their attributes to a fighter). One line each over the hotbar.
local Items: { [string]: any } = {
	[N.Item] = {
		Icon = "💣",
		Name = "NUKE",
		Hint = "Click: drop your one nuke. It kills everyone, you too",
		Attr = N.Attr,
		Only = "Career",
		Use = true,
		Cooldown = 1,
	},
	[N.SpentItem] = {
		Icon = "💥",
		Name = "NUKE USED",
		Hint = "You've dropped your nuke: one a brawl",
		Attr = N.SpentAttr,
		Only = "Career",
	},
}

-- The bomb's shape, once, for whoever builds one (the clients' in the sky, Long studs of it; server
-- Career/BrawlNuke's small still one for the hotbar's picture). Each piece: its name, shape, size
-- and where its middle is, all for a bomb 1 stud long standing on its nose at the origin with its
-- tail up +Y (a cylinder's own axis is its X: `up` stands it on end), its colour, and whether it
-- glows. A fat cream body with a red nose, a yellow band between two black ones, a dark tail with
-- four red fins and a lamp on the end: nobody's bomb, no letter or sign on it.
local CREAM = Color3.fromRGB(226, 220, 204)
local RED = Color3.fromRGB(198, 44, 38)
local YELLOW = Color3.fromRGB(238, 190, 44)
local BLACK = Color3.fromRGB(28, 28, 30)
local DARK = Color3.fromRGB(62, 64, 70)
local LAMP = Color3.fromRGB(255, 70, 50)
local Shape: { { [string]: any } } = {
	{ name = "Nose", shape = "Ball", size = Vector3.new(0.36, 0.36, 0.36), at = Vector3.new(0, 0.18, 0), color = RED },
	{
		name = "Body",
		shape = "Cylinder",
		up = true,
		size = Vector3.new(0.46, 0.36, 0.36),
		at = Vector3.new(0, 0.41, 0),
		color = CREAM,
	},
	{
		name = "Band",
		shape = "Cylinder",
		up = true,
		size = Vector3.new(0.08, 0.372, 0.372),
		at = Vector3.new(0, 0.4, 0),
		color = YELLOW,
	},
	{
		name = "Edge",
		shape = "Cylinder",
		up = true,
		size = Vector3.new(0.022, 0.374, 0.374),
		at = Vector3.new(0, 0.349, 0),
		color = BLACK,
	},
	{
		name = "Edge",
		shape = "Cylinder",
		up = true,
		size = Vector3.new(0.022, 0.374, 0.374),
		at = Vector3.new(0, 0.451, 0),
		color = BLACK,
	},
	{
		name = "Shoulder",
		shape = "Ball",
		size = Vector3.new(0.36, 0.36, 0.36),
		at = Vector3.new(0, 0.64, 0),
		color = CREAM,
	},
	{
		name = "Tail",
		shape = "Cylinder",
		up = true,
		size = Vector3.new(0.24, 0.16, 0.16),
		at = Vector3.new(0, 0.86, 0),
		color = DARK,
	},
	{ name = "Fin", shape = "Block", size = Vector3.new(0.5, 0.2, 0.014), at = Vector3.new(0, 0.88, 0), color = RED },
	{
		name = "Fin",
		shape = "Block",
		size = Vector3.new(0.014, 0.2, 0.5),
		at = Vector3.new(0, 0.88, 0),
		color = RED,
	},
	{
		name = "Lamp",
		shape = "Ball",
		size = Vector3.new(0.07, 0.07, 0.07),
		at = Vector3.new(0, 0.995, 0),
		color = LAMP,
		glows = true,
	},
}

local Nuke = {}

Nuke.On = BRAWL_NUKE
Nuke.Shape = Shape
Nuke.N = N
Nuke.Items = if BRAWL_NUKE then Items else {}
Nuke.ItemOrder = if BRAWL_NUKE then { N.Item, N.SpentItem } else {}

-- A bomb `long` studs long, as parts under `parent`, still and touched by nothing: the parts, and
-- each one's place in the bomb's own frame (its nose at the origin, its tail up +Y), for whoever
-- stands or moves it.
local UP = CFrame.Angles(0, 0, math.rad(90))
function Nuke.build(long: number, parent: Instance): ({ BasePart }, { CFrame })
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	for _, piece in Shape do
		local p = Instance.new("Part")
		p.Name = piece.name
		p.Shape = (Enum.PartType :: any)[piece.shape]
		p.Size = piece.size * long
		p.Color = piece.color
		p.Material = if piece.glows then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		local cf = CFrame.new(piece.at * long) * (if piece.up then UP else CFrame.identity)
		p.CFrame = cf
		p.Parent = parent
		table.insert(parts, p)
		table.insert(frames, cf)
	end
	return parts, frames
end

-- Where the bomb's nose is `t` seconds after it was dropped, over `ground` (server and clients).
function Nuke.noseAt(ground: Vector3, t: number, fall: number?): Vector3
	local k = math.clamp(t / (fall or N.Fall), 0, 1)
	return ground + Vector3.new(0, N.Height * (1 - k), 0)
end

-- A building's box (server and clients: when the shockwave reaches it, and where its face is). A
-- model's own takes in every part of it wherever that's got to, and a blast throws parts: after
-- one nuke a house's box was 446 studs across, and one fence rail was found 4 million studs off
-- (2026-12-17: the engine's own doing with a thin part let go inside another), which put its
-- house half an hour behind the shockwave of the next. So a box that has plainly left its
-- building (N.Stray, N.Widest) is its foundation's footprint instead, a storey high.
function Nuke.boxOf(model: Model): (CFrame, Vector3)
	local cf, size = model:GetBoundingBox()
	local pivot = model:GetPivot().Position
	local off = Vector3.new(cf.Position.X - pivot.X, 0, cf.Position.Z - pivot.Z).Magnitude
	if off <= N.Stray and math.max(size.X, size.Z) <= N.Widest then
		return cf, size
	end
	local x, z = 60, 60
	local base = model.PrimaryPart
	if base then
		local b, half = base.CFrame, base.Size / 2
		x = 2
			* (math.abs(b.RightVector.X) * half.X + math.abs(b.UpVector.X) * half.Y + math.abs(b.LookVector.X) * half.Z)
		z = 2
			* (math.abs(b.RightVector.Z) * half.X + math.abs(b.UpVector.Z) * half.Y + math.abs(b.LookVector.Z) * half.Z)
	end
	local tall = math.clamp(size.Y, 12, 30)
	return CFrame.new(pivot.X, pivot.Y + tall / 2, pivot.Z), Vector3.new(x, tall, z)
end

return Nuke
