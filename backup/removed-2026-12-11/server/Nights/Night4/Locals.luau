-- ModuleScript → Server.Nights.Night4.Locals
-- The people still out on Route 9 tonight, and the two counselors-in-training who showed up for
-- the reopening: harmless bystanders (server/Bystanders) to talk to, or to knock flat with the
-- bat (or the wagon) for fun. None of them will come with you, and none of them is quite right.
--
--   EARL  the gas station's night man, by the pumps
--   DOT   the diner's waitress, out front of the motel
--   WADE and LORNA, retirees at the Mirror Lake RV park
--   BECCA and TODD, CITs at the camp's flagpole, cheerfully reciting the counselor's rules. Bonk one
--   often enough and they call for him (a loud noise at the flagpole: he comes to look).
--
--   Locals.preload(Game)          at build: their bodies load in the background
--   Locals.spawn(Game, parent)    every round reset (parent: the round folder, cleared on reset)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage.Shared.Nights.Night4)
local Kit = require(script.Parent.Kit)

local Locals = {}

local L = Shared.Layout
local GROUP = "Night4"
local token = 0

-- Free Roblox-made catalog items (verified with MarketplaceService:GetProductInfo).
local SHIRT = {
	Denim = 144076436, -- Grey Striped Shirt with Denim Jacket
	Teal = 382537702, -- Teal Shirt
	Guitar = 382538295, -- Guitar Tee with Black Jacket
	Hoodie = 398633584, -- Denim Jacket with White Hoodie
	Jersey = 382538059, -- Green Jersey
}
local PANTS = {
	Black = 382537569, -- Black Jeans
	WhiteShoes = 398633812, -- Black Jeans with White Shoes
	Green = 144076760, -- Dark Green Jeans
	Sneakers = 382538503, -- Black Jeans with Sneakers
}
local HAIR = {
	Pal = 63690008,
	Bun = 62724852,
	Charmer = 376548738,
	Updo = 451220849,
	ClassicM = 4637254498,
	ClassicF = 4637267557,
}
local FACE = { Smile = 144075659, Chill = 7074764 }

-- Little welded extras ---------------------------------------------------------------------------------

local function bit(
	model: Model,
	onto: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part?
	local base = model:FindFirstChild(onto) :: BasePart?
	if not base then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = "Dress"
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.Color = color
	p.Material = material or Enum.Material.Fabric
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = base.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = base
	w.Part1 = p
	w.Parent = p
	p.Parent = model
	return p
end

local function nameTag(model: Model, text: string, color: Color3)
	local tag = bit(
		model,
		"UpperTorso",
		Vector3.new(0.62, 0.3, 0.04),
		CFrame.new(0.38, 0.22, -0.52),
		Color3.fromRGB(232, 226, 210),
		Enum.Material.SmoothPlastic
	)
	if not tag then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(124, 60)
	gui.LightInfluence = 1
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.SpecialElite
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = text
	l.Parent = gui
	gui.Parent = tag
end

local function cap(model: Model, color: Color3)
	bit(
		model,
		"Head",
		Vector3.new(0.5, 1.32, 1.32),
		CFrame.new(0, 0.5, 0.02) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	bit(
		model,
		"Head",
		Vector3.new(1.05, 0.08, 0.62),
		CFrame.new(0, 0.3, -0.8) * CFrame.Angles(math.rad(-8), 0, 0),
		color:Lerp(Color3.new(0, 0, 0), 0.25)
	)
end

local function whistle(model: Model)
	-- a red lanyard and the camp's tin whistle (the counselor wears the same one)
	bit(
		model,
		"UpperTorso",
		Vector3.new(0.06, 0.9, 0.06),
		CFrame.new(-0.28, 0.18, -0.5) * CFrame.Angles(0, 0, math.rad(-18)),
		Color3.fromRGB(150, 34, 30)
	)
	bit(
		model,
		"UpperTorso",
		Vector3.new(0.06, 0.9, 0.06),
		CFrame.new(0.28, 0.18, -0.5) * CFrame.Angles(0, 0, math.rad(18)),
		Color3.fromRGB(150, 34, 30)
	)
	bit(
		model,
		"UpperTorso",
		Vector3.new(0.34, 0.16, 0.16),
		CFrame.new(0, -0.3, -0.56),
		Color3.fromRGB(176, 176, 170),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
end

local function apron(model: Model)
	bit(model, "LowerTorso", Vector3.new(1.5, 1.5, 0.05), CFrame.new(0, -0.45, -0.52), Color3.fromRGB(226, 222, 208))
	bit(model, "UpperTorso", Vector3.new(1.95, 0.08, 0.05), CFrame.new(0, -0.6, -0.5), Color3.fromRGB(226, 222, 208))
end

-- The cast ---------------------------------------------------------------------------------------------

local BONK = {
	"Hey! What's wrong with you?",
	"Ow! That's going to bruise.",
	"Kids. Every summer, the same.",
}

local CAST = {
	{
		name = "Earl",
		at = "Gas",
		off = Vector2.new(6, -4),
		wander = 7,
		look = { shirt = SHIRT.Denim, pants = PANTS.Black, face = FACE.Chill, skin = Color3.fromRGB(196, 150, 120) },
		dress = function(m)
			cap(m, Color3.fromRGB(58, 74, 52))
			nameTag(m, "EARL", Color3.fromRGB(150, 34, 30))
		end,
		lines = {
			near = {
				"Camp Sundown? That road's been shut since '79. You sure?",
				"Fill up here. There's nothing open past the bridge.",
				"Hear a whistle by the lake, you keep driving. Don't stop.",
				"The dogs don't like the night shift either.",
			},
			bonk = {
				"Hey! What in the—",
				"That's coming out of your change, kid.",
				"You camp folks are all the same.",
			},
			again = { "Keep that up and I'll let the dogs out.", "I've had worse nights. Not many." },
		},
	},
	{
		name = "Dot",
		at = "Motel",
		off = Vector2.new(-8, 6),
		wander = 6,
		look = {
			shirt = SHIRT.Teal,
			pants = PANTS.Sneakers,
			hair = HAIR.Bun,
			face = FACE.Smile,
			skin = Color3.fromRGB(226, 182, 150),
		},
		dress = function(m)
			apron(m)
			nameTag(m, "DOT", Color3.fromRGB(46, 76, 140))
		end,
		lines = {
			near = {
				"Kitchen's closed, hon. The cook went up the lake road in '86.",
				"Coffee's cold. It's been cold all night.",
				"Up to the camp? Lights on. Or off. I can never remember which.",
				"Room six is free. Don't take room six.",
			},
			bonk = { "Ow! You're not getting a tip either.", "Well, I never.", "Not on my clean apron!" },
			again = { "I worked the '79 reunion, sweetie. You don't scare me." },
		},
	},
	{
		name = "Wade",
		at = "RV",
		off = Vector2.new(-14, 10),
		wander = 5,
		look = {
			shirt = SHIRT.Guitar,
			pants = PANTS.WhiteShoes,
			hair = HAIR.Pal,
			hairColor = Color3.fromRGB(170, 168, 160),
			face = FACE.Chill,
			skin = Color3.fromRGB(214, 170, 140),
		},
		dress = function(m)
			cap(m, Color3.fromRGB(150, 130, 90))
		end,
		lines = {
			near = {
				"Every night around two, that whistle. Three short, one long.",
				"We came for the fishing. We stayed for... I don't recall why.",
				"Don't swim in Mirror Lake. Nobody comes back up the same.",
			},
			bonk = {
				"Lorna! Lorna, they hit me!",
				"My back! I just had it done!",
				"Is this what they teach at that camp?",
			},
			again = { "Go on, then. Get it out of your system." },
		},
	},
	{
		name = "Lorna",
		at = "RV",
		off = Vector2.new(-9, 13),
		wander = 5,
		look = {
			shirt = SHIRT.Hoodie,
			pants = PANTS.Green,
			hair = HAIR.Updo,
			hairColor = Color3.fromRGB(214, 206, 190),
			face = FACE.Smile,
			skin = Color3.fromRGB(232, 196, 170),
		},
		lines = {
			near = {
				"Wade, there's children out here again. You lost, sweetheart?",
				"They reopened the camp? Oh, they shouldn't have done that.",
				"Sun's going down. It's always going down, out here.",
			},
			bonk = { "Oh! Oh, you little—", "I'll tell your counselor!", "Wade, do something!" },
			again = { "Your mother would be ashamed." },
		},
	},
	{
		name = "Becca",
		at = "Parade",
		off = Vector2.new(-5, 7),
		wander = 4,
		cit = true,
		look = {
			shirt = SHIRT.Jersey,
			pants = PANTS.Green,
			hair = HAIR.ClassicF,
			face = FACE.Smile,
			skin = Color3.fromRGB(230, 190, 160),
		},
		dress = function(m)
			whistle(m)
			nameTag(m, "CIT BECCA", Color3.fromRGB(52, 110, 60))
		end,
		lines = {
			near = {
				"Welcome to Camp Sundown! Did you sign in? The new counselor insists.",
				"Rule one: lights out means lights out!",
				"Buddy system! Nobody walks alone. It makes him so upset.",
				"The others went to the lake hours ago. They're having so much fun.",
			},
			bonk = { "Ow! Rule four: no roughhousing!", "That's a demerit.", "I'm telling on you." },
			again = { "He's coming. He's coming. He's coming.", "Three demerits. You know what that means." },
		},
	},
	{
		name = "Todd",
		at = "Parade",
		off = Vector2.new(5, 8),
		wander = 4,
		cit = true,
		look = {
			shirt = SHIRT.Jersey,
			pants = PANTS.Black,
			hair = HAIR.Charmer,
			face = FACE.Smile,
			skin = Color3.fromRGB(176, 130, 100),
		},
		dress = function(m)
			whistle(m)
			nameTag(m, "CIT TODD", Color3.fromRGB(52, 110, 60))
		end,
		lines = {
			near = {
				"Shh. If you hear the whistle, stand still and smile.",
				"Curfew's at nine. It's always nine.",
				"I've been a CIT since '79. He says I'm almost ready.",
				"Don't swim after dark. The new counselor's lifeguarding. He's strict.",
			},
			bonk = { "Ow! Not cool, camper.", "Demerit! That's a demerit!", "He saw that. He sees everything." },
			again = { "SIR! SIR, OVER HERE!", "You shouldn't have done that." },
		},
	},
}

-- Somewhere to stand ------------------------------------------------------------------------------------

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.IgnoreWater = false
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude

local function standable(x: number, z: number): Vector3?
	-- (down from just above the ground, so a canopy or a roof doesn't count)
	local g = Kit.ground(x, z)
	local hit = workspace:Raycast(g + Vector3.new(0, 7, 0), Vector3.new(0, -14, 0), ray)
	if not hit or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.85 then
		return nil
	end
	local p = hit.Position
	overlap.FilterDescendantsInstances = { workspace.Terrain }
	for _, q in workspace:GetPartBoundsInBox(CFrame.new(p + Vector3.new(0, 3.2, 0)), Vector3.new(2.8, 5, 2.8), overlap) do
		if q.CanCollide then
			return nil
		end
	end
	return p
end

local function findSpot(cx: number, cz: number, rng: Random): Vector3?
	for ring = 0, 9 do
		local r = ring * 3
		for _ = 1, math.max(1, ring * 4) do
			local a = rng:NextNumber(0, math.pi * 2)
			local p = standable(cx + math.cos(a) * r, cz + math.sin(a) * r)
			if p then
				return p
			end
		end
	end
	return nil
end

local function centreOf(at: string): Vector2?
	local s = L.Stops[at] or (L.Camp and L.Camp[at])
	return s and s.pos
end

function Locals.preload(Game)
	if not Game.Bystanders then
		return
	end
	local looks = {}
	for _, c in CAST do
		table.insert(looks, c.look)
	end
	Game.Bystanders.preload(looks)
end

function Locals.spawn(Game, parent: Instance)
	token += 1
	local mine = token
	if not Game.Bystanders then
		return
	end
	Game.Bystanders.clear(GROUP)
	local rng = Random.new()
	for _, c in CAST do
		task.spawn(function()
			local centre = centreOf(c.at)
			if not centre then
				return
			end
			local p = findSpot(centre.X + c.off.X, centre.Y + c.off.Y, rng)
			if not p then
				warn("[Night4] no room for", c.name)
				return
			end
			local mid = Kit.W(centre.X, p.Y - (L.Origin and L.Origin.Y or 0), centre.Y)
			local face = Vector3.new(mid.X, p.Y, mid.Z)
			if (face - p).Magnitude < 1 then
				face = p + Vector3.new(0, 0, -1)
			end
			local model = Game.Bystanders.spawn(CFrame.lookAt(p, face), {
				group = GROUP,
				name = c.name,
				parent = parent,
				look = c.look,
				pose = "wander",
				wander = c.wander,
				dress = c.dress,
				lines = { near = c.lines.near, bonk = c.lines.bonk or BONK, again = c.lines.again },
				onBonk = if c.cit
					then function(by: Player?, count: number)
						-- Bonk a CIT enough and they shout for him.
						if count >= 3 and Game.Noise and parent.Parent then
							local m = parent:FindFirstChild("Bystander_" .. c.name)
							local r = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
							if r then
								Game.Noise.emit(r.Position, 140, "Shout", by)
							end
						end
					end
					else nil,
			})
			if model and mine ~= token then
				model:Destroy() -- (another reset came while their clothes loaded)
			end
		end)
	end
end

function Locals.clear(Game)
	token += 1
	if Game.Bystanders then
		Game.Bystanders.clear(GROUP)
	end
end

return Locals
