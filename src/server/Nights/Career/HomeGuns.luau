-- ModuleScript → Server.Nights.Career.HomeGuns
-- Homeowners with a gun, for Career/Residents (its helper, as Armed is the guards': not one of
-- Career/init's parts). 2026-12-18, the owner: "make it so some home owners have weapons, like a
-- pistol or shotgun and can deal serious damage to the player without one shotting them, if they
-- get enough time to shoot them, though ideally players should be able to have enough time to
-- attack".
--   Which houses   Luck, new every night (NIGHT_DICE; 2026-12-18, the owner: "whether an npc has
--                  a gun or not should just be random, maybe some nights you'll get lucky and
--                  not encounter many ... or you'll get bad rng and lots though, and if you get
--                  even worse rng those guns will be a shotgun"). Each town built rolls its own
--                  two shares (HomeGuns.night): the share of homes that are armed, anywhere from
--                  none to NIGHT_MOST (about one in four on an average night), the same for
--                  every kind of home; and the share of those guns that are shotguns, from none
--                  to NIGHT_SHOTGUNS (most nights pistols mostly; a bad night, shotguns mostly).
--                  Then each home is a roll of plain dice against them. Never the party house,
--                  the apartments, the mansion (it has its guards) or a shop.
--                  NIGHT_DICE = false: as it was first: about one in four by the house's own
--                  dice (its lot's seed, so a town's seed gives the same armed houses every
--                  time), SHARE by the kind of place and SHOTGUN of those a shotgun.
--   Telling        Two ways, both before you're in: a small sign on a stake by the mailbox
--                  ("WARNING · ARMED OWNER"), and the owner wears it: the pistol in a holster on
--                  the right hip, the shotgun slung across the chest (seen through a window).
--                  Only "the homeowner" has one; whoever else lives there runs and phones as ever.
--   Seeing you     Plainly, in or at their home (Residents' own rule, the one that has anyone
--                  else cry out and run): the cry, and instead of running they stand where they
--                  are and the gun comes up, with its action worked (a click and a clack at
--                  them). That's the tell, and DRAW seconds pass from it to the first shot:
--                  time to hit them, tase them, or be gone.
--   Shooting       While they can see you on their property within RANGE: a pistol round every
--                  GAP.Pistol seconds, a shotgun's every GAP.Shotgun. A round's chance is a
--                  guard's (Wounds.hitChance: 0.30, ×1.3 within 15 studs, ×0.7 at a sprint, ×0.2
--                  through smoke); a shotgun's is SPREAD times that, capped. Mid dodge roll it
--                  goes by. Never at someone down, hidden or sat in a car.
--   What it does   Health, as a share of the body's own (100 to start, 175 with Conditioning):
--                  a pistol round PISTOL of it; a shotgun's blast by how near (BLAST: close up
--                  the most, less with every band, little far off). Always under half: nobody
--                  is killed from full health by one shot. An armour plate stops one whole, as
--                  it does a police round. The shot that would take the last of their health
--                  puts them down as a police round does (Wounds: wounded, then down and
--                  bleeding, a friend's medkit away from up again), not dead outright.
--   Losing you     Out of their sight or off their property for LOSE seconds: the gun goes
--                  away and they're as anyone who's seen an intruder: to a corner, and the phone.
--                  Seen again from there, it comes up again (DRAW again).
--   Stopping them  As any resident: the bat's first blow knocks them over (up again, the gun
--                  comes up again: DRAW), a second soon after knocks them out; the axe, a rock,
--                  a car at once; a round kills. Knocked out or tied, they don't shoot, and
--                  once they've been out cold they've had enough: they hide and phone. A gun
--                  or an axe held close to one who's hiding has their hands up, as anyone's.
--   The gun        Stays on them, in the hand or where it's worn, as a guard's does. It is never
--                  loot: nothing of a resident's or a guard's is.
-- HomeGuns.ON = false: nobody is armed and no sign is stood: every home as it was.
--
--   HomeGuns.roll(seed, kind) -> "Pistol" | "Shotgun" | nil    that lot's, by its own dice
--   HomeGuns.sign(parent, cf)          the yard sign, its foot at cf, facing cf's -Z
--   HomeGuns.bind(kit, hooks)          Residents' kit and its own `releaseCorner`
--   HomeGuns.arm(r, gun)               that resident wears it from now (r.gun)
--   HomeGuns.confront(r, p, t)         it comes up at `p`: r.state = "Armed"
--   HomeGuns.step(r, t) -> string?     the Armed state's tick; "lost": they've given up
--   HomeGuns.holster(r)                away, where it's worn
--   HomeGuns.shaken(r)                 they've been out cold: no more of it tonight
--   HomeGuns.describe(people) / HomeGuns.debug(d, people)   night career homeguns [...]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: what Armor leaves of this)
local Server = script.Parent.Parent.Parent
local Dodge = require(Server.Dodge)
local Armed = require(script.Parent.Armed)

local HomeGuns = {}

-- The switch (the header). false: no armed homeowners, no signs.
HomeGuns.ON = true

-- Tunables ---------------------------------------------------------------------------------------------

-- The share of each kind of home that's armed: about one in four of a town's homes.
local SHARE: { [string]: number } = { Home = 0.25, Hood = 0.2, Rich = 0.4 }
-- ...and of those, the share with a shotgun (the rest: a pistol).
local SHOTGUN: { [string]: number } = { Home = 0.5, Hood = 0.6, Rich = 0.3 }
-- NIGHT_DICE (the header): the night's own luck instead of those two tables.
local NIGHT_DICE = true
local NIGHT_MOST = 0.6 -- the most of a town's homes that are armed, on the worst night...
local NIGHT_BEND = 1.5 -- ...and how far the roll leans to few (a mean of NIGHT_MOST / (BEND + 1): 0.24)
local NIGHT_SHOTGUNS = 0.85 -- the most of those that are shotguns...
local NIGHT_SHOTGUN_BEND = 2 -- ...leaning harder to few (a mean of 0.28)
local DICE = 4409 -- (added to the lot's seed: dice of its own, so the house builds as it did)
local DRAW = 1.8 -- seconds from the gun coming up to the first shot
local RANGE = 45 -- studs they'll shoot across (they see you plainly at 12, and know you to 22)
local LOSE = 5 -- seconds out of sight or off the property before they give up
local GAP: { [string]: { number } } = { Pistol = { 1.1, 1.5 }, Shotgun = { 2.0, 2.6 } }
-- A pistol round: this share of the body's MaxHealth (30 of a new player's 100).
local PISTOL = 0.30
-- A shotgun's blast, by how far: { within this many studs, this share }. 45 of 100 close up, 30
-- across a room, 15 beyond.
local BLAST: { { number } } = { { 10, 0.45 }, { 18, 0.30 }, { math.huge, 0.15 } }
local SPREAD = 1.6 -- × a round's chance, for a shotgun's pattern...
local SPREAD_CAP = 0.65 -- ...and never more than this
local PELLETS = 4 -- lines drawn besides the first (looks only)
local FIRE_REACH = 60 -- studs a miss flies on

local HOLSTER_TURN = CFrame.Angles(-math.pi / 2, 0, 0) -- (Guards': barrel down, the grip out the back)
-- Across the chest, muzzle down to the left hip (CopTiers' SLING_SHIRT: no vest under it).
local SLING = CFrame.fromMatrix(Vector3.new(0.48, -0.36, -0.7), Vector3.new(0, 0, -1), Vector3.new(0.643, 0.766, 0))

-- State ----------------------------------------------------------------------------------------------

type Own = {
	target: Player?,
	drawn: boolean,
	drawAt: number, -- os.clock() it came up
	fireAt: number,
	lastSeen: number,
	shaken: boolean,
	-- (for `career homeguns`)
	draws: number,
	firstShotAfter: number?, -- seconds from the last draw to its first shot
	shots: number,
	hits: number,
	last: string?,
}

local kit: any = nil
local hooks: any = nil
local own: { [any]: Own } = setmetatable({}, { __mode = "k" }) :: any
local rng = Random.new()

local function stateOf(r: any): Own
	local s = own[r]
	if not s then
		s = {
			target = nil,
			drawn = false,
			drawAt = 0,
			fireAt = 0,
			lastSeen = 0,
			shaken = false,
			draws = 0,
			firstShotAfter = nil,
			shots = 0,
			hits = 0,
			last = nil,
		}
		own[r] = s
	end
	return s
end

-- Which houses -----------------------------------------------------------------------------------------

-- Tonight's luck (NIGHT_DICE): rolled again for every town built (Neighborhood.build), before its lots.
local night = { armed = 0.25, shotguns = 0.3 }
function HomeGuns.night()
	night.armed = NIGHT_MOST * rng:NextNumber() ^ NIGHT_BEND
	night.shotguns = NIGHT_SHOTGUNS * rng:NextNumber() ^ NIGHT_SHOTGUN_BEND
end

function HomeGuns.roll(seed: any, kind: any): string?
	if not HomeGuns.ON or typeof(seed) ~= "number" or type(kind) ~= "string" or not SHARE[kind] then
		return nil
	end
	if NIGHT_DICE then
		if rng:NextNumber() >= night.armed then
			return nil
		end
		return if rng:NextNumber() < night.shotguns then "Shotgun" else "Pistol"
	end
	local dice = Random.new(seed + DICE)
	if dice:NextNumber() >= SHARE[kind] then
		return nil
	end
	return if dice:NextNumber() < (SHOTGUN[kind] or 0.5) then "Shotgun" else "Pistol"
end

-- The yard sign: a stake, a board with a frame and two bolts, the words on both faces. Nothing of
-- it collides or takes a ray (a car goes through it, a round past it).
function HomeGuns.sign(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "ArmedOwnerSign"
	local function piece(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf * at
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local wood = Color3.fromRGB(92, 70, 48)
	local steel = Color3.fromRGB(60, 62, 66)
	piece("Stake", Vector3.new(0.16, 2.9, 0.12), CFrame.new(0, 1.3, 0.06), wood, Enum.Material.Wood)
	piece(
		"StakeTip",
		Vector3.new(0.16, 0.3, 0.12),
		CFrame.new(0, -0.2, 0.06) * CFrame.Angles(0, 0, math.rad(45)),
		wood,
		Enum.Material.Wood
	)
	local board = piece(
		"Board",
		Vector3.new(1.7, 1.1, 0.06),
		CFrame.new(0, 2.25, -0.03),
		Color3.fromRGB(234, 196, 40),
		Enum.Material.Metal
	)
	piece("FrameTop", Vector3.new(1.78, 0.07, 0.09), CFrame.new(0, 2.82, -0.03), steel, Enum.Material.Metal)
	piece("FrameBottom", Vector3.new(1.78, 0.07, 0.09), CFrame.new(0, 1.68, -0.03), steel, Enum.Material.Metal)
	piece("FrameLeft", Vector3.new(0.07, 1.2, 0.09), CFrame.new(-0.87, 2.25, -0.03), steel, Enum.Material.Metal)
	piece("FrameRight", Vector3.new(0.07, 1.2, 0.09), CFrame.new(0.87, 2.25, -0.03), steel, Enum.Material.Metal)
	for _, y in { 2.55, 1.95 } do
		local bolt = piece("Bolt", Vector3.new(0.05, 0.1, 0.1), CFrame.new(0, y, -0.08), steel, Enum.Material.Metal)
		bolt.Shape = Enum.PartType.Cylinder
		bolt.CFrame = cf * CFrame.new(0, y, -0.08) * CFrame.Angles(0, math.rad(90), 0)
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.LightInfluence = 1
		gui.Parent = board
		local top = Instance.new("TextLabel")
		top.Size = UDim2.fromScale(1, 0.42)
		top.BackgroundColor3 = Color3.fromRGB(26, 24, 22)
		top.BorderSizePixel = 0
		top.Font = Enum.Font.GothamBlack
		top.Text = "WARNING"
		top.TextColor3 = Color3.fromRGB(234, 196, 40)
		top.TextScaled = true
		top.Parent = gui
		local words = Instance.new("TextLabel")
		words.Position = UDim2.fromScale(0.04, 0.46)
		words.Size = UDim2.fromScale(0.92, 0.5)
		words.BackgroundTransparency = 1
		words.Font = Enum.Font.GothamBold
		words.Text = "ARMED OWNER"
		words.TextColor3 = Color3.fromRGB(26, 24, 22)
		words.TextScaled = true
		words.Parent = gui
	end
	m.PrimaryPart = board
	m.Parent = parent
	return m
end

-- Wearing it -------------------------------------------------------------------------------------------

function HomeGuns.bind(k: any, h: any)
	kit, hooks = k, h
end

function HomeGuns.arm(r: any, gun: string): boolean
	if not HomeGuns.ON then
		return false
	end
	local model: Model = r.model
	local ok: boolean
	if gun == "Shotgun" then
		ok = Armed.equip(model, "Shotgun", { part = "UpperTorso", at = SLING })
	else
		local lt = model:FindFirstChild("LowerTorso")
		local half = if lt and lt:IsA("BasePart") then lt.Size.X / 2 else 1
		ok = Armed.equip(model, "Pistol", { part = "LowerTorso", at = CFrame.new(half, 0.3, 0.42) * HOLSTER_TURN })
	end
	if not ok then
		return false
	end
	r.gun = gun
	model:SetAttribute("ArmedOwner", gun)
	stateOf(r)
	return true
end

function HomeGuns.holster(r: any)
	local s = own[r]
	if s and s.drawn then
		s.drawn = false
		Armed.aim(r.model, false)
	end
end

function HomeGuns.shaken(r: any)
	local s = own[r]
	if s then
		s.shaken = true
		s.target = nil
	end
end

-- Whether it would come up for someone they've just seen.
function HomeGuns.ready(r: any): boolean
	local s = own[r]
	return HomeGuns.ON and r.gun ~= nil and s ~= nil and not s.shaken
end

-- Shooting ---------------------------------------------------------------------------------------------

local function humanoidOf(p: Player): Humanoid?
	local c = p.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

-- Whether `p` is someone to shoot at all right now.
local function fair(p: Player?): boolean
	if not p or not p.Parent then
		return false
	end
	local h = humanoidOf(p)
	return h ~= nil
		and h.Health > 0
		and p:GetAttribute("Status") == "Alive"
		and not p:GetAttribute("Hidden")
		and not p:GetAttribute("InCutscene")
		and not p:GetAttribute("CareerDowned")
end

local function share(gun: string, dist: number): number
	if gun ~= "Shotgun" then
		return PISTOL
	end
	for _, band in BLAST do
		if dist <= band[1] then
			return band[2]
		end
	end
	return BLAST[#BLAST][2]
end

local function chance(gun: string, from: Vector3, p: Player): number
	local c = 0.3
	local wounds = kit.part("Wounds")
	if wounds and type(wounds.hitChance) == "function" then
		local ok, v = pcall(wounds.hitChance, from, p, "Guard")
		if ok and type(v) == "number" then
			c = v
		end
	end
	if gun == "Shotgun" then
		c = math.min(c * SPREAD, SPREAD_CAP)
	end
	return c
end

-- A round that landed. What became of it: "Dodged" | "Armor" | "Hurt <n>" | "Downed" | "Dead" |
-- "None".
local function land(p: Player, from: Vector3, gun: string, dist: number): string
	local h = humanoidOf(p)
	if not h or not fair(p) then
		return "None"
	end
	if Dodge.refuse(p, "Round") then
		return "Dodged" -- (mid dodge roll, server/Dodge: it went by)
	end
	local root = kit.rootOf(p)
	local plates = p:GetAttribute("CareerArmor")
	if typeof(plates) == "number" and plates > 0 then
		-- (A plate stops it whole, as it does a police round: Career/Wounds.)
		p:SetAttribute("CareerArmor", plates - 1)
		Net.Event:FireAllClients("Sfx", "CareerThud", if root then root.Position else from, {
			Volume = 0.8,
			PlaybackSpeed = 0.55,
			RollOffMaxDistance = 60,
		})
		Net.Event:FireClient(p, "CareerWounds", "plate", from)
		return "Armor"
	end
	-- (Shared.CareerPerks: Health's extra isn't counted in the share, and Armor's comes off.)
	local dmg = Perks.takenOfMax(p, h.MaxHealth * share(gun, dist))
	if h.Health - dmg > 1 then
		Net.Event:FireClient(p, "Bitten", from, 30)
		h:TakeDamage(dmg)
		return string.format("Hurt %.0f", dmg)
	end
	-- (The last of their health: down as a police round puts them, wounded first if they
	-- weren't, so a friend can still get them up.)
	local cause = "Shot by a homeowner"
	local wounds = kit.part("Wounds")
	if wounds and type(wounds.shot) == "function" then
		for _ = 1, 3 do
			local ok, res = pcall(wounds.shot, p, from, cause)
			if not ok then
				break
			end
			if res == "Downed" or res == "Dead" then
				return res
			elseif res ~= "Wounded" and res ~= "Bar" then
				return tostring(res)
			end
		end
		return "Hurt (held)"
	end
	p:SetAttribute("DeathCause", cause)
	Net.Event:FireAllClients("Feed", p.DisplayName .. " was shot by a homeowner.")
	Net.Event:FireClient(p, "Bitten", from, 30)
	h.Health = 0
	return "Dead"
end

local fireParams = RaycastParams.new()
fireParams.FilterType = Enum.RaycastFilterType.Exclude
fireParams.IgnoreWater = true

local function muzzleOf(r: any, at: Vector3): Vector3
	Armed.aim(r.model, true, at)
	local eye = (r.head or r.root).Position
	local tip = Armed.muzzle(r.model)
	if tip and kit.clearLine(eye, tip, { r.model }) then
		return tip
	end
	return eye + r.root.CFrame.LookVector * 0.8
end

local function fire(r: any, s: Own, p: Player, t: number, sure: boolean?): string
	local pr = kit.rootOf(p)
	if not pr then
		return "None"
	end
	local gun: string = r.gun
	local aim = pr.Position + Vector3.new(0, 0.8, 0)
	local from = muzzleOf(r, aim)
	local dist = (aim - from).Magnitude
	local seen = kit.clearLine(from, aim, { r.model })
	local hit = seen and (sure == true or rng:NextNumber() < chance(gun, from, p))
	local function wide(k: number): Vector3
		local spread = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.4, 1), rng:NextNumber(-1, 1))
			* (k + dist * 0.06)
		local dir = (aim + spread - from).Unit
		fireParams.FilterDescendantsInstances = kit.blockers({ r.model })
		local ray = workspace:Raycast(from, dir * FIRE_REACH, fireParams)
		return if ray then ray.Position else from + dir * FIRE_REACH
	end
	local to = if hit then aim else wide(2)
	local extra: { [string]: any }? = nil
	if gun == "Shotgun" then
		local more = {}
		for _ = 1, PELLETS do
			table.insert(more, wide(1.2))
		end
		extra = { Speed = 0.72, More = more } -- (client Career/People: a lower report, the pattern's lines)
	end
	Net.Event:FireAllClients("CareerPeople", "shot", from, to, hit, extra)
	local G = kit.game()
	if G and G.Noise then
		G.Noise.emit(from, 220, "Gunshot", nil)
	end
	s.shots += 1
	if s.firstShotAfter == nil then
		s.firstShotAfter = t - s.drawAt
	end
	local what = "Missed"
	if hit then
		what = land(p, from, gun, dist)
		if what ~= "Dodged" and what ~= "None" then
			s.hits += 1
		end
	end
	s.last = string.format("%s at %.0f studs: %s", gun, dist, what)
	return what
end

-- The state -----------------------------------------------------------------------------------------

-- It comes up at `p`: the tell, and DRAW seconds to the first shot.
function HomeGuns.confront(r: any, p: Player, t: number)
	local s = stateOf(r)
	if hooks and hooks.releaseCorner then
		hooks.releaseCorner(r)
	end
	r.corner = nil
	r.state = "Armed"
	r.intruder = p
	kit.halt(r.walker)
	kit.pose(r.model, {})
	s.target = p
	s.drawn = true
	s.drawAt = t
	s.fireAt = t + DRAW
	s.lastSeen = t
	s.draws += 1
	s.firstShotAfter = nil
	local pr = kit.rootOf(p)
	local at = if pr then pr.Position + Vector3.new(0, 0.8, 0) else nil
	if pr then
		kit.face(r.root, pr.Position)
	end
	Armed.aim(r.model, true, at)
	-- (Its action worked: a click, and a beat later the clack home. The game's own handling sound.)
	local speed = if r.gun == "Shotgun" then 0.62 else 0.95
	kit.sfx(
		"CareerPin",
		r.root,
		{ Volume = 0.9, PlaybackSpeed = speed, RollOffMinDistance = 8, RollOffMaxDistance = 70 }
	)
	task.delay(0.42, function()
		if r.state == "Armed" and s.drawAt == t then
			kit.sfx("CareerClank", r.root, {
				Volume = 0.45,
				PlaybackSpeed = if r.gun == "Shotgun" then 1.5 else 2.1,
				RollOffMinDistance = 8,
				RollOffMaxDistance = 70,
			})
		end
	end)
end

-- The Armed state's tick (ten a second). "lost": they've given up on it (Residents: a corner,
-- the phone); nil: still at it.
function HomeGuns.step(r: any, t: number): string?
	local s = stateOf(r)
	local house = r.home.house
	-- (Whoever they can plainly see now, if the one it came up for is gone: Residents' r.seen.)
	if not fair(s.target) then
		s.target = if r.seen and fair(r.seen) then r.seen else nil
		if s.target then
			s.fireAt = math.max(s.fireAt, t + 0.6)
		end
	end
	local p = s.target
	local pr = p and kit.rootOf(p)
	local can = false
	if p and pr then
		local at = pr.Position
		local eye = (r.head or r.root).Position
		can = (at - eye).Magnitude <= RANGE
			and not kit.vehicleOf(p)
			and (kit.inHouse(house, at) or kit.onPlot(house, at))
			and kit.clearLine(eye, at + Vector3.new(0, 0.8, 0), { r.model })
		if can then
			s.lastSeen = t
			r.intruder = p
			r.threatAt = at
			kit.face(r.root, at)
			Armed.aim(r.model, true, at + Vector3.new(0, 0.8, 0))
			kit.point(house, at, p) -- (the police already out hear where: Residents' tip)
			if t >= s.fireAt then
				local gap = GAP[r.gun] or GAP.Pistol
				s.fireAt = t + rng:NextNumber(gap[1], gap[2])
				fire(r, s, p :: Player, t)
			end
		end
	end
	if not can and t - s.lastSeen > LOSE then
		s.target = nil
		HomeGuns.holster(r)
		return "lost"
	end
	return nil
end

-- Debug --------------------------------------------------------------------------------------------

function HomeGuns.describe(people: { any }): string
	if not HomeGuns.ON then
		return "armed homeowners are off (HomeGuns.ON)"
	end
	local rows = {}
	for _, r in people do
		if r.gun then
			local s = stateOf(r)
			table.insert(
				rows,
				string.format(
					"%s %s %s: %s%s · draws %d%s · shots %d, landed %d%s",
					tostring(r.home.house.id),
					tostring(r.home.kind),
					r.gun,
					r.state,
					if s.shaken then " (shaken)" else "",
					s.draws,
					if s.firstShotAfter
						then string.format(", first shot %.2f s after the draw", s.firstShotAfter)
						else "",
					s.shots,
					s.hits,
					if s.last then " · last: " .. s.last else ""
				)
			)
		end
	end
	if #rows == 0 then
		return string.format(
			"no armed homeowner in this town tonight (luck: %d%% of homes, %d%% shotguns)",
			night.armed * 100,
			night.shotguns * 100
		)
	end
	return string.format(
		"%s%d armed (draw %.1f s, pistol %d%% of health, shotgun %d/%d/%d%% by range) · %s",
		if NIGHT_DICE
			then string.format(
				"tonight's luck: %d%% of homes armed, %d%% of those shotguns · ",
				night.armed * 100,
				night.shotguns * 100
			)
			else "",
		#rows,
		DRAW,
		PISTOL * 100,
		BLAST[1][2] * 100,
		BLAST[2][2] * 100,
		BLAST[3][2] * 100,
		table.concat(rows, " | ")
	)
end

-- night career homeguns: who's armed and what they've done. `go`: stands you 9 studs in front of
-- the nearest armed owner (in their sight). `draw`: theirs comes up at you now. `hit [n]`: n
-- rounds of theirs that land (no roll), from where they stand, and what each did. `calm`: away.
function HomeGuns.debug(d: { [string]: any }, people: () -> { any })
	d.homeguns = function(player: Player?, arg: any): string
		local list = people()
		local a = string.lower(tostring(arg or ""))
		local word, n = string.match(a, "^(%a*)%s*(%d*)")
		local r0 = player and (kit.rootOf(player) or (player.Character and player.Character.PrimaryPart))
		local best, bestD = nil, math.huge
		for _, r in list do
			if r.gun and r.state ~= "Dead" and r.model.Parent then
				local dd = if r0 then (r.root.Position - r0.Position).Magnitude else 0
				if dd < bestD then
					best, bestD = r, dd
				end
			end
		end
		if word == "" or not best or not player then
			return HomeGuns.describe(list)
		end
		local r = best
		local s = stateOf(r)
		local t = os.clock()
		if word == "go" and player.Character then
			local look = r.root.CFrame.LookVector * Vector3.new(1, 0, 1)
			local dist = tonumber(n) or 9
			local stand = r.root.Position + (if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis) * dist
			player.Character:PivotTo(CFrame.lookAt(stand, r.root.Position))
			return string.format("%.0f studs in front of %s's owner (%s)", dist, tostring(r.home.house.id), r.gun)
		elseif word == "draw" then
			HomeGuns.confront(r, player, t)
			return string.format(
				"%s's %s is coming up at you: first shot in %.1f s",
				tostring(r.home.house.id),
				r.gun,
				DRAW
			)
		elseif word == "hit" then
			local out = {}
			local h = humanoidOf(player)
			for _ = 1, math.clamp(tonumber(n) or 1, 1, 20) do
				local before = if h then h.Health else 0
				local what = fire(r, s, player, t, true)
				table.insert(
					out,
					string.format(
						"%s (health %.0f → %.0f of %.0f)",
						what,
						before,
						if h then h.Health else 0,
						if h then h.MaxHealth else 0
					)
				)
			end
			return string.format("%s at %.0f studs: %s", r.gun, bestD, table.concat(out, "; "))
		elseif word == "calm" then
			HomeGuns.holster(r)
			s.target = nil
			return "away"
		end
		return "homeguns [go [studs] | draw | hit [n] | calm]"
	end
end

return HomeGuns
