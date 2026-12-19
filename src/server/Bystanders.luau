-- ModuleScript → ServerScriptService.Server.Bystanders
-- Harmless people to knock over with the bat (or a car), for fun: a night's locals and strays.
-- A hit drops them in a limp ragdoll for a few seconds; they get up grumbling and carry on.
-- They never die, the monster and the minions ignore them, and in a round the bonk is as loud
-- as bonking a friend (the monster hears it).
--
-- Bodies are standard R15 avatars built from free Roblox-made catalog items (shirts, pants,
-- hair, faces), with whatever extra bits a night welds on (`dress`). The first spawn of a look
-- loads its items; later ones clone a cached template.
--
--   Bystanders.spawn(cf, opts) -> Model?   cf: where the feet go, facing the way they look
--     opts = {
--       group = "Night4",            -- Bystanders.clear(group) removes them (round reset/stop)
--       name = "Earl",               -- for the kill feed ("X bonked Earl with a bat!")
--       parent = Instance?,          -- default workspace
--       look = { shirt, pants, hair, face, skin = Color3, hairColor = Color3?, torso = Color3?,
--                legs = Color3?, sleeves = Color3? },   -- sleeves: upper and lower arms in it (long
--                                    -- sleeves wherever the shirt doesn't cover); the hands stay skin
--       pose = "stand" | "sit" | "wander",   -- sit needs `seat` (a Seat part; floor-level works)
--       seat = Seat?, wander = studs (wander radius; default 8),
--       within = (Vector3) -> boolean,   -- wander only to floor points this says yes to (a house's rooms)
--       lines = { near = { ... }, bonk = { ... }, again = { ... } },  -- spoken in a bubble
--       dress = (model) -> (),       -- weld on night-specific bits (caps, lanyards, sacks...)
--       onBonk = (player?, count, out: boolean, how: string?) -> (),   -- out false: only staggered
--                                    -- (`stagger`), or a punch that only made them flinch; how
--                                    -- "punch": bare hands (Bystanders.punch), else nil
--       downTime = seconds,          -- how long a bonk keeps them down (default DOWN_TIME)
--       stagger = seconds,           -- a bat blow (a bonk with no impulse: Items' swing) first only
--                                    -- knocks them over this long; a second within STAGGER_WINDOW
--                                    -- knocks them out (downTime). Without it every bonk knocks out.
--       tough = true,                -- (with `stagger`) any blow on their feet only knocks them
--                                    -- over, whatever it was (a throw, a car, the axe): only a blow
--                                    -- while they're still on the floor knocks them out
--       scripted = true,             -- a night's own code moves them: no wandering, no turning to
--                                    -- face whoever walks up (still bonkable, shootable, animated)
--       onShot = (player?, from, impulse) -> boolean,  -- a bullet hit them (server/Gun): true =
--                                    -- handled here (else it's a bonk, as before)
--       mood = "calm" | "stern" | "scared",   -- the face they start with (Faces; setMood changes it)
--       quiet = true,                -- a bonk is a dull thud: no "BONK!" pop, no slap, no feed line
--                                    -- (the default for every "Career..." group: serious tone)
--     }
--   Bystanders.inFront(from, look, range) -> (Model?, distance)   standing ones (and staggered)
--   Bystanders.bonk(model, from: Vector3, by: Player?, impulse: Vector3?) -> boolean   (a staggered
--                                        one on the floor still: out)
--   Bystanders.punch(model, from, by?, need, window) -> (landed, out)   bare hands (server/Items):
--                                        the `need`th within `window` s of the one before is the
--                                        bat's knockout; the ones before only make them flinch
--   Bystanders.punched(model) -> (count, secondsLeft)   the punches on them that still count
--                                        (model attribute Punches too, while there are any)
--   Bystanders.say(model, text, seconds?)
--   Bystanders.setMood(model, mood)   the face they wear: "calm" | "stern" | "scared" (see Faces;
--                                        opts.mood at spawn, else stern for guards and officers)
--   Bystanders.setPose(model, pose, seat?) · setHome(model, pos, wander?) · setLines(model, lines)
--   Bystanders.walkTo(model, pos)
--   Bystanders.roots() -> { [Model]: BasePart }   (cars check these)
--   Bystanders.shootable() -> { [Model]: BasePart }   (server/Gun: down ones too)
--   Bystanders.shot(model, from, by?, impulse?)   (server/Gun: onShot, else a bonk)
--   Bystanders.kill(model, from, by?, impulse?)   down for good; the body stays until clear(group)
--   Bystanders.isDown(model) -> boolean · Bystanders.isDead(model) -> boolean
--   Bystanders.isStaggered(model) -> boolean   down from a first bat blow: up again in a moment
--   Bystanders.clear(group?)
--   Bystanders.onKilled(fn(model, by: Player?))   every death, once each (Career counts them)
--   Bystanders.setScripted(model, on)   a night's own code takes over moving them (or hands back)
--   Bystanders.wallRoom(feet, margin, params) -> (number, Vector3)   the nearest wall within margin
--                                        of a floor point (math.huge: none) and the way out from them
--   Bystanders.easeOff(feet, margin, params, within?) -> Vector3?   that point moved out from the
--                                        walls until it's margin clear (nil: no room near it)
--   Bystanders.clearWalk(from, to, params, lift?) -> boolean   a body (root at `from`, `lift` above
--                                        its feet) walks straight to `to` touching nothing
--   Bystanders.hold(model, pose?) -> boolean   pose { [joint]: Transform }: those joints held still
--                                        in it whatever the animations do (a Weld at the joint's rig
--                                        attachments stands in for it, switched off); nil lets go.
--                                        Never while down. (Career/Armed: a gun up in both hands.)
--   Bystanders.holding(model) -> boolean · Bystanders.rigFrames(model, joint) -> (CFrame?, CFrame?)
--                                        (the joint's rig attachments: Part1 = Part0 * f0 * T * f1⁻¹)
-- Down (knocked over, out cold or dead) they're limp on ball sockets: R15 Motor6D rigs get sockets
-- of ours, avatar AnimationConstraint rigs use the sockets beside their joints. Out cold, the body
-- is anchored once it's at rest on solid ground, until it gets up. Model attribute BystanderDown.
-- A fall lets go of anything held first, so the ragdoll finds every joint as it always is; up
-- again, nothing's held till the night's code holds it again.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)

local Bystanders = {}

local ANIM = {
	-- (the classic Animate script's own R15 set: the 2019 "R15Idle" reads as a T-pose on these bodies)
	idle = "rbxassetid://507766388", -- R15Idle (Roblox)
	walk = "rbxassetid://507777826", -- R15Walk (Roblox)
	run = "rbxassetid://507767714", -- R15Run (Roblox) · only someone a night moves fast (Career's police)
	sit = "rbxassetid://2506281703", -- SitV2 (Roblox)
}
local DOWN_TIME = 2.8 -- limp on the ground
-- (2026-12-14, the owner: "when an npc is knocked out, there should be a timer like number count
-- down of when they'll wake back up".) Out cold for WAKE_SHOWN seconds or more, the model carries
-- the tag WakeTimer and the attributes WakeAt (the server's clock, workspace:GetServerTimeNow(),
-- at which they start to get up) and WakeFor (how long they're out in all): client WakeTimers
-- counts it down over them. Its switch is the client's (WakeTimers' KO_TIMERS); a shorter fall
-- (an officer staggered a moment) carries nothing.
local WAKE_TAG = "WakeTimer"
local WAKE_SHOWN = 3
-- (2026-12-16, the owner: "when an npc is zip tied or knocked out with a bat, the time they are
-- knocked out, the number, should be floating directly above them in a more obvious way".) A
-- bat's first blow only knocks someone over (opts.stagger: a resident 2.4 s, a guard 2 s), and
-- that fall carried no number: hit once with the bat, they lay there with nothing over them.
-- Knocked over for STAGGER_SHOWN seconds or more, they carry the same marks for that fall (the
-- count over them: 3, 2, 1, up). An officer's moment on the ground (under 2 s) still carries
-- nothing. math.huge: no number over someone only knocked over, as it was.
local STAGGER_SHOWN = 2
local STAGGER_WINDOW = 25 -- (opts.stagger) a second bat blow this soon after the first knocks them out
local WALL_MARGIN = 1.6 -- a wander goal's middle stays this far off any wall
local NEAR = 11 -- a "near" line when someone walks up this close
local NEAR_AGAIN = 45 -- seconds before the same person gets another
local TALK_GAP = 7 -- seconds between any two lines from one bystander
-- (Items' group while limp: solid against the world, not itself, or the limbs would shove each
-- other apart at the joints.)
local RAGDOLL_GROUP = "Ragdoll"
-- Players walk through someone lying down (2026-12-18, the owner: "the collision for knocked out
-- bodies of npcs should not interfere with the player, so they wont block doorways for instance
-- to players"). true: a body on the floor (knocked out, tied, dead: a resident, a guard, an
-- officer) is in DOWN_GROUP and every player's body in CREW_GROUP, and those two don't meet: a
-- player walks through it. Everything else is as it was: the body lies on the floor, a car, a
-- thrown thing, a blast, a ray and anyone else on their feet still meet it (DOWN_GROUP is the
-- limp group to all but players), and a player's body meets whatever it met in Default
-- (CREW_GROUP is squared with Default against every other group, again every few seconds for a
-- group made later). `false`: a body is in Items' limp group and players stay in Default, as
-- it was: a body in a doorway is a wall.
local BODIES_PASS = true
local DOWN_GROUP = "DownBody"
local CREW_GROUP = "CrewBody"
local downGroup: () -> string?

type Look = {
	shirt: number?,
	pants: number?,
	hair: number?,
	face: number?,
	skin: Color3?,
	hairColor: Color3?,
	torso: Color3?, -- (bare bodies: a smock's colour on the torso, legs on the legs)
	legs: Color3?,
	sleeves: Color3?, -- (upper and lower arms: long sleeves; the hands keep the skin)
}

type Limp = {
	joints: { Instance }, -- (switched off: back on to stand)
	sockets: { BallSocketConstraint }, -- (ours: gone again)
	woken: { BallSocketConstraint }, -- (an avatar's own, switched on: off again)
	anchored: { BasePart }, -- (out cold, at rest: loose again to stand)
}

type Hold = {
	joint: Instance, -- Motor6D | AnimationConstraint (off while held)
	weld: Weld, -- (on while held)
	f0: CFrame,
}

type B = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	group: string,
	name: string,
	home: Vector3,
	pose: string,
	seat: Seat?,
	wander: number,
	lines: { [string]: { string } },
	onBonk: ((Player?, number, boolean) -> ())?,
	onShot: ((Player?, Vector3, Vector3?) -> boolean)?,
	downTime: number,
	stagger: number?,
	tough: boolean,
	staggeredAt: number,
	within: ((Vector3) -> boolean)?,
	scripted: boolean,
	quiet: boolean,
	dead: boolean,
	down: boolean,
	out: boolean, -- (down from a knockout, not a stagger)
	downToken: number,
	limp: Limp?,
	bonks: number,
	punches: number, -- (bare hands, Bystanders.punch: the ones that still count toward a knockout)
	punchedUntil: number, -- (os.clock() till when they do)
	nextMove: number,
	moveUntil: number,
	lastLine: number,
	heard: { [Player]: number },
	tracks: { [string]: AnimationTrack },
	bubble: BillboardGui?,
	bubbleToken: number,
	rng: Random,
	mood: string, -- (the face asked for: Bystanders.setMood)
	face: string?, -- (the one drawn now)
	joints: { [string]: Instance }?, -- (by name, found once: hold's)
	holds: { [string]: Hold }, -- (every weld made, kept for the next time)
	held: { [string]: Hold }, -- (the ones on now)
}

local list: { [Model]: B } = {}
local deadBodies: { [Model]: string } = {} -- (killed: lying where they fell, by group, until clear)
local killedHooks: { (Model, Player?) -> () } = {}
local templates: { [string]: Model } = {}
local pending: { [string]: boolean } = {}

local function keyOf(look: Look): string
	return table.concat({
		tostring(look.shirt or 0),
		tostring(look.pants or 0),
		tostring(look.hair or 0),
		tostring(look.face or 0),
		if look.skin then look.skin:ToHex() else "-",
		if look.hairColor then look.hairColor:ToHex() else "-",
		if look.torso then look.torso:ToHex() else "-",
		if look.legs then look.legs:ToHex() else "-",
		if look.sleeves then look.sleeves:ToHex() else "-",
	}, "/")
end

-- Skin that still reads as skin under a torch, the sun and the bloom. A pale tone washes out to a
-- blank white there (a helmeted officer looked like a mannequin), and a greyish one never looked
-- alive. So whatever a look asks for is pulled into pink-peach through to dark brown: a warm hue,
-- at least SKIN_SAT saturated, no brighter than SKIN_BRIGHT. Every body built here goes through
-- it: no night's list can put a grey or white face on anyone.
local SKIN_DEFAULT = Color3.fromRGB(186, 116, 88)
local SKIN_HUE = { 8 / 360, 28 / 360 }
local SKIN_SAT = { 0.46, 0.62 }
local SKIN_BRIGHT = { 0.26, 0.81 }
local function humanSkin(c: Color3?): Color3
	local h, s, v = (c or SKIN_DEFAULT):ToHSV()
	if h > 0.5 then
		h = 0 -- (a red just under the wrap-around: the pink end)
	end
	return Color3.fromHSV(
		math.clamp(h, SKIN_HUE[1], SKIN_HUE[2]),
		math.clamp(s, SKIN_SAT[1], SKIN_SAT[2]),
		math.clamp(v, SKIN_BRIGHT[1], SKIN_BRIGHT[2])
	)
end
Bystanders.humanSkin = humanSkin

-- Hair nobody here wears (the free "Pal Hair": it reads as a default avatar, not a person in this
-- town) → what they get instead.
local HAIR_SWAP = { [63690008] = 4637254498 }

local function strip(m: Instance)
	for _, d in m:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") or d:IsA("RemoteEvent") or d:IsA("BindableEvent") then
			d:Destroy()
		end
	end
end

-- Faces -----------------------------------------------------------------------------------------------
-- (2026-12-14, the owner: "the npcs eyes are way too high above their head, it looks goofy, is
-- there any way we can have better npc faces".) The head these bodies come with has its face in
-- its texture: two dots a third of the way down, right under the hair, and a line at the chin.
-- So that texture comes off (`template`) and a face is drawn on the front of the head, the way
-- the dead's crosses always were: nothing to upload, and it's lit as the head is. Eyes just above
-- the middle, with whites, a coloured iris and a lid; brows; the shadow under a nose; a mouth.
-- Each body has its own (model attribute FaceSeed: the eyes' colour, the brows' colour and set,
-- the mouth's), and it changes with what they're going through:
--   calm     as they are
--   stern    brows down at the middle, eyes narrowed (guards and officers: STERN)
--   scared   eyes wide, brows up at the middle, mouth open (Bystanders.setMood; knocked over)
--   out      eyes shut (knocked out)
--   dead     crosses and the tongue out (deadFace)
-- DRAWN_FACES = false: the head's own face again, and the dead's crosses over it as before.
local DRAWN_FACES = true
local FACE_EYE = { dx = 0.17, y = 0.47 }
local FACE_MOUTH_Y = 0.775
local FACE_FAR = 140 -- studs past which a face isn't drawn (it's a couple of pixels by then)
local FACE_INK = Color3.fromRGB(34, 26, 24)
-- (Whites well short of white: a torch on them and the bloom made a pure white glow.)
local FACE_WHITE = Color3.fromRGB(198, 194, 188)
local FACE_GLINT = Color3.fromRGB(226, 224, 220)
local FACE_LIPS = Color3.fromRGB(96, 44, 42)
local FACE_OPEN = Color3.fromRGB(58, 22, 24)
local FACE_TONGUE = Color3.fromRGB(196, 92, 104) -- (the old one glowed under a torch)
local FACE_IRIS = { -- (brown twice: most of them)
	Color3.fromRGB(86, 54, 34),
	Color3.fromRGB(58, 38, 26),
	Color3.fromRGB(86, 54, 34),
	Color3.fromRGB(112, 88, 48),
	Color3.fromRGB(64, 104, 146),
	Color3.fromRGB(70, 108, 76),
	Color3.fromRGB(96, 106, 114),
}
local FACE_BROW = { Color3.fromRGB(48, 34, 26), Color3.fromRGB(70, 48, 32), Color3.fromRGB(30, 24, 22) }
local FACE_MOUTHS = { 0, 0, 9, 14, -8 } -- (degrees the corners turn up; 0: a straight line)
local STERN = { CareerGuards = true, CareerCops = true } -- (groups whose calm is stern)

local function drawFace(model: Model, mood: string)
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	for _, name in { "Face", "DeadFace" } do
		local old = head:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	-- (Theirs, the same in every mood: drawn from the seed in one order.)
	local rng = Random.new(tonumber(model:GetAttribute("FaceSeed")) or 1)
	local iris = FACE_IRIS[rng:NextInteger(1, #FACE_IRIS)]
	local brow = FACE_BROW[rng:NextInteger(1, #FACE_BROW)]
	local set = rng:NextNumber(-3, 5)
	local curve = FACE_MOUTHS[rng:NextInteger(1, #FACE_MOUTHS)]
	for _, d in model:GetChildren() do
		-- (Hair dyed here, `template`'s hairColor: brows of it, darker.)
		local handle = if d:IsA("Accessory") then d:FindFirstChild("Handle") else nil
		if handle and handle:IsA("MeshPart") and handle.TextureID == "" then
			brow = handle.Color:Lerp(Color3.new(0, 0, 0), 0.4)
			break
		end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = if mood == "dead" then "DeadFace" else "Face"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 200
	gui.LightInfluence = 1
	gui.MaxDistance = FACE_FAR
	-- (Scale throughout: whatever the head's size.)
	local function mark(x: number, y: number, w: number, h: number, color: Color3, turn: number, z: number)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.Rotation = turn
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.ZIndex = z
		f.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = f
	end
	local wide, shut, dead, stern = mood == "scared", mood == "out", mood == "dead", mood == "stern"
	local ey = FACE_EYE.y
	for _, side in { -1, 1 } do
		local x = 0.5 + side * FACE_EYE.dx
		if dead then
			mark(x, ey, 0.15, 0.042, FACE_INK, 45, 2)
			mark(x, ey, 0.15, 0.042, FACE_INK, -45, 2)
		elseif shut then
			mark(x, ey + 0.012, 0.16, 0.028, FACE_INK, side * 4, 2)
		else
			local eh = if wide then 0.125 elseif stern then 0.074 else 0.086
			local ir = if wide then 0.062 elseif stern then 0.072 else 0.078
			mark(x, ey - 0.012, 0.165, eh + 0.006, FACE_INK, 0, 1) -- (the upper lid's line)
			mark(x, ey, 0.15, eh, FACE_WHITE, 0, 2)
			mark(x, ey, ir, ir, iris, 0, 3)
			mark(x, ey, ir * 0.46, ir * 0.46, FACE_INK, 0, 4)
			mark(x - 0.014, ey - 0.016, 0.016, 0.016, FACE_GLINT, 0, 5)
		end
		-- (Turned so the end at the middle of the face goes up: worried. Down: stern.)
		local tilt = if wide then 13 elseif stern then -9 else set
		local by = if wide then 0.305 elseif stern then 0.357 elseif shut or dead then 0.355 else 0.345
		mark(x, by, 0.19, 0.036, brow, side * tilt, 2)
	end
	mark(0.5, 0.635, 0.075, 0.024, head.Color:Lerp(Color3.new(0.1, 0.03, 0.02), 0.3), 0, 1) -- (under the nose)
	local my = FACE_MOUTH_Y
	if wide then
		mark(0.5, my, 0.11, 0.1, FACE_OPEN, 0, 2)
	elseif dead then
		mark(0.5, my, 0.26, 0.034, FACE_INK, 0, 2)
		mark(0.6, my + 0.058, 0.095, 0.125, FACE_TONGUE, -14, 3)
	else
		local turn = if shut then 0 elseif stern then math.min(curve, 0) - 5 else curve
		if turn == 0 then
			mark(0.5, my, 0.2, 0.03, FACE_LIPS, 0, 2)
		else
			local r = math.rad(turn)
			mark(0.5, my, 0.15, 0.03, FACE_LIPS, 0, 2)
			for _, side in { -1, 1 } do
				local x = 0.5 + side * (0.07 + 0.03 * math.cos(r))
				mark(x, my - 0.03 * math.sin(r), 0.075, 0.03, FACE_LIPS, side * -turn, 2)
			end
		end
	end
	gui.Parent = head
end

-- The face for how they are now: out cold, knocked over (it hurt), or the mood asked for.
local function showFace(b: B)
	if not DRAWN_FACES or b.dead then
		return
	end
	local want = if not b.down then b.mood elseif b.out then "out" else "scared"
	if want ~= b.face then
		b.face = want
		drawFace(b.model, want)
	end
end

function Bystanders.setMood(model: Model, mood: string)
	local b = list[model]
	if b and b.mood ~= mood then
		b.mood = mood
		showFace(b)
	end
end

-- An R15 body in these clothes (cached per look). Yields the first time.
local function template(look: Look): Model?
	local key = keyOf(look)
	while pending[key] do
		task.wait(0.1)
	end
	if templates[key] then
		return templates[key]
	end
	pending[key] = true
	local desc = Instance.new("HumanoidDescription")
	desc.Shirt = look.shirt or 0
	desc.Pants = look.pants or 0
	desc.HairAccessory = if look.hair then tostring(HAIR_SWAP[look.hair] or look.hair) else ""
	desc.Face = look.face or 0
	local skin = humanSkin(look.skin)
	desc.HeadColor, desc.TorsoColor = skin, look.torso or skin
	desc.LeftArmColor, desc.RightArmColor = skin, skin
	desc.LeftLegColor, desc.RightLegColor = look.legs or skin, look.legs or skin
	local ok, m = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or typeof(m) ~= "Instance" then
		-- (an item failed to load: try once more bare, so there's still somebody there)
		warn("[Bystanders] avatar build failed:", m)
		local bare = Instance.new("HumanoidDescription")
		bare.HeadColor, bare.TorsoColor = skin, skin
		bare.LeftArmColor, bare.RightArmColor = skin, skin
		bare.LeftLegColor, bare.RightLegColor = skin, skin
		ok, m = pcall(function()
			return Players:CreateHumanoidModelFromDescription(bare, Enum.HumanoidRigType.R15)
		end)
	end
	pending[key] = nil
	if not ok or typeof(m) ~= "Instance" then
		return nil
	end
	local model = m :: Model
	strip(model)
	if DRAWN_FACES then
		-- (The head's own face off: drawFace draws theirs, at spawn.)
		local head = model:FindFirstChild("Head")
		if head and head:IsA("MeshPart") then
			head.TextureID = ""
		end
		for _, d in if head then head:GetChildren() else {} do
			if d:IsA("Decal") then
				d.Transparency = 1 -- (a classic head's)
			end
		end
	end
	if look.sleeves then
		-- Long sleeves: the arm's colour shows wherever a classic shirt doesn't cover it, so the
		-- upper and lower arms take the sleeves' and only the hands are skin. (BodyColors would put
		-- the whole arm back to skin.)
		for _, name in { "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm" } do
			local p = model:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				p.Color = look.sleeves
			end
		end
		local bc = model:FindFirstChildOfClass("BodyColors")
		if bc then
			bc:Destroy()
		end
	end
	if look.hairColor then
		for _, d in model:GetDescendants() do
			if d:IsA("Accessory") then
				local h = d:FindFirstChild("Handle")
				if h and h:IsA("MeshPart") then
					h.TextureID = ""
					h.Color = look.hairColor
				end
			end
		end
	end
	templates[key] = model
	return model
end

-- Speech ----------------------------------------------------------------------------------------------

function Bystanders.say(model: Model, text: string, seconds: number?)
	local b = list[model]
	local head = model:FindFirstChild("Head") :: BasePart?
	if not b or not head then
		return
	end
	b.lastLine = os.clock()
	b.bubbleToken += 1
	local token = b.bubbleToken
	local gui = b.bubble
	if not gui or not gui.Parent then
		local g = Instance.new("BillboardGui")
		g.Name = "Speech"
		g.Size = UDim2.fromOffset(300, 64)
		g.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
		g.MaxDistance = 45
		g.LightInfluence = 0
		g.AlwaysOnTop = false
		g.Adornee = head
		local l = Instance.new("TextLabel")
		l.Name = "Line"
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.SpecialElite
		l.TextSize = 17
		l.TextWrapped = true
		l.TextYAlignment = Enum.TextYAlignment.Bottom
		l.TextColor3 = Color3.fromRGB(236, 226, 206)
		l.TextStrokeTransparency = 0.35
		l.TextStrokeColor3 = Color3.new(0, 0, 0)
		l.Parent = g
		g.Parent = head
		b.bubble = g
		gui = g
	end
	local label = (gui :: BillboardGui):FindFirstChild("Line") :: TextLabel
	label.Text = text
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0.35
	task.delay(seconds or math.clamp(#text / 14, 2.6, 6), function()
		if b.bubbleToken == token and label.Parent then
			label.Text = ""
		end
	end)
end

local function pick(b: B, kind: string): string?
	local l = b.lines[kind]
	if not l or #l == 0 then
		return nil
	end
	return l[b.rng:NextInteger(1, #l)]
end

-- Animation -------------------------------------------------------------------------------------------

local function track(b: B, name: string): AnimationTrack?
	local t = b.tracks[name]
	if t then
		return t
	end
	local animator = b.humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = b.humanoid
	end
	local a = Instance.new("Animation")
	a.AnimationId = ANIM[name]
	local ok, loaded = pcall(function()
		return (animator :: Animator):LoadAnimation(a)
	end)
	if not ok then
		return nil
	end
	loaded.Looped = true
	loaded.Priority = if name == "idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Movement
	b.tracks[name] = loaded
	return loaded
end

local function play(b: B, name: string, speed: number?)
	for n, t in b.tracks do
		if n ~= name and n ~= "idle" and t.IsPlaying then
			t:Stop(0.2)
		end
	end
	local idle = track(b, "idle")
	if idle and not idle.IsPlaying then
		idle:Play(0.3)
	end
	if name ~= "idle" then
		local t = track(b, name)
		if t then
			if not t.IsPlaying then
				t:Play(0.2)
			end
			t:AdjustSpeed(speed or 1)
		end
	end
end

local function stopAll(b: B)
	for _, t in b.tracks do
		t:Stop(0.1)
	end
end

-- Poses ----------------------------------------------------------------------------------------------

local function unseat(b: B)
	local h = b.humanoid
	if h.SeatPart then
		local w = h.SeatPart:FindFirstChild("SeatWeld")
		if w then
			w:Destroy()
		end
		h.Sit = false
	end
end

function Bystanders.setPose(model: Model, pose: string, seat: Seat?)
	local b = list[model]
	if not b then
		return
	end
	b.pose = pose
	b.seat = seat or b.seat
	if pose == "sit" and b.seat and not b.down then
		b.seat:Sit(b.humanoid)
		play(b, "sit")
	else
		unseat(b)
		play(b, "idle")
	end
end

-- Held still -------------------------------------------------------------------------------------------
-- A held joint: the rig's own switched off and a Weld at its two rig attachments in its place, so
-- no animation moves it. Both joint types (Motor6D, AnimationConstraint) have the same attachments.

local function findJoint(b: B, name: string): Instance?
	local joints = b.joints
	if not joints then
		local found: { [string]: Instance } = {}
		for _, d in b.model:GetDescendants() do
			if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
				found[d.Name] = found[d.Name] or d
			end
		end
		b.joints = found
		joints = found
	end
	local j = (joints :: { [string]: Instance })[name]
	return if j and j.Parent then j else nil
end

local function jointParts(j: Instance): (BasePart?, BasePart?)
	if j:IsA("Motor6D") then
		return j.Part0, j.Part1
	elseif j:IsA("AnimationConstraint") then
		local p0 = j.Attachment0 and j.Attachment0.Parent
		local p1 = j.Attachment1 and j.Attachment1.Parent
		return if p0 and p0:IsA("BasePart") then p0 else nil, if p1 and p1:IsA("BasePart") then p1 else nil
	end
	return nil, nil
end

-- The joint's frame on each side: its rig attachments (a Motor6D's C0/C1 when they're missing).
local function framesOf(j: Instance): (CFrame?, CFrame?)
	local p0, p1 = jointParts(j)
	local a0 = p0 and p0:FindFirstChild(j.Name .. "RigAttachment")
	local a1 = p1 and p1:FindFirstChild(j.Name .. "RigAttachment")
	if a0 and a0:IsA("Attachment") and a1 and a1:IsA("Attachment") then
		return a0.CFrame, a1.CFrame
	elseif j:IsA("Motor6D") then
		return j.C0, j.C1
	elseif j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
		return j.Attachment0.CFrame, j.Attachment1.CFrame
	end
	return nil, nil
end

function Bystanders.rigFrames(model: Model, joint: string): (CFrame?, CFrame?)
	local b = list[model]
	local j = b and findJoint(b, joint)
	if not j then
		return nil, nil
	end
	return framesOf(j)
end

local function holdOf(b: B, name: string): Hold?
	local h = b.holds[name]
	if h and h.weld.Parent and h.joint.Parent then
		return h
	end
	local j = findJoint(b, name)
	if not j then
		return nil
	end
	local p0, p1 = jointParts(j)
	local f0, f1 = framesOf(j)
	if not (p0 and p1 and f0 and f1) then
		return nil
	end
	local w = Instance.new("Weld")
	w.Name = "Held" .. name
	w.Enabled = false
	w.Part0 = p0
	w.Part1 = p1
	w.C0 = f0
	w.C1 = f1
	w.Parent = p1
	local made: Hold = { joint = j, weld = w, f0 = f0 }
	b.holds[name] = made
	return made
end

-- A held joint let go: its weld off, the joint back on.
local function release(h: Hold)
	h.weld.Enabled = false
	local j: any = h.joint
	if j.Parent then
		j.Enabled = true
	end
end

-- Everything held let go.
local function letGo(b: B)
	for name, h in b.held do
		release(h)
		b.held[name] = nil
	end
end

function Bystanders.hold(model: Model, pose: { [string]: CFrame }?): boolean
	local b = list[model]
	if not b then
		return false
	end
	if not pose then
		letGo(b)
		return true
	end
	if b.down then
		return false -- (limp: nothing's held)
	end
	for name, h in b.held do
		if not pose[name] then
			release(h)
			b.held[name] = nil
		end
	end
	for name, t in pose do
		local h = b.held[name] or holdOf(b, name)
		if h then
			h.weld.C0 = h.f0 * t
			h.weld.Enabled = true -- (the weld on before the joint's off: never a frame with neither)
			local j: any = h.joint
			j.Enabled = false
			b.held[name] = h
		end
	end
	return next(b.held) ~= nil
end

function Bystanders.holding(model: Model): boolean
	local b = list[model]
	return b ~= nil and next(b.held) ~= nil
end

-- Knocked over -------------------------------------------------------------------------------------

-- Lying still on something that stays put: not on a car (FreeCar), someone, or a loose part.
local function onMover(part: BasePart): boolean
	if not part:IsGrounded() then
		return true
	end
	local m = part:FindFirstAncestorOfClass("Model")
	while m do
		if CollectionService:HasTag(m, "FreeCar") or m:FindFirstChildOfClass("Humanoid") then
			return true
		end
		m = m:FindFirstAncestorOfClass("Model")
	end
	return false
end

local function resting(model: Model): boolean
	local q = RaycastParams.new()
	q.FilterType = Enum.RaycastFilterType.Exclude
	q.FilterDescendantsInstances = { model }
	q.RespectCanCollide = true
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			if p.AssemblyLinearVelocity.Magnitude > 2 then
				return false
			end
			local hit = workspace:Raycast(p.Position, Vector3.new(0, -(p.Size.Magnitude / 2 + 1.5), 0), q)
			if hit and onMover(hit.Instance :: BasePart) then
				return false
			end
		end
	end
	return true
end

local function sfx(name: string, at: Vector3, props: { [string]: any })
	Net.Event:FireAllClients("Sfx", name, at, props)
end

-- Dead, not knocked out: crosses for eyes and the tongue out at the side of the mouth (2026-12-13,
-- the owner: "when they're dead, their eyes will become x's, so players can distinguish that
-- difference instead of just thinking they're knocked out, maybe ... their tongue out on the
-- side of their mouth"). Drawn on the front of the head: no picture to upload, and it's lit as
-- the head is. These bodies' heads are the animated kind, with eyes and a mouth of their own in
-- the head's texture (and its FaceControls did nothing set from here, tried that day), so a patch
-- of the head's own colour goes over each first. The places are that head's: its eyes a tenth
-- of its width either side of the middle, a third of the way down; its mouth four fifths down.
local DEAD_INK = Color3.fromRGB(22, 20, 22)
local DEAD_TONGUE = Color3.fromRGB(226, 104, 118)
local DEAD_EYE = { dx = 0.1, y = 0.317 }
local DEAD_MOUTH_Y = 0.79
local function deadFace(model: Model)
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") or head:FindFirstChild("DeadFace") then
		return
	end
	if DRAWN_FACES then
		drawFace(model, "dead") -- (their own brows and nose still; the crosses where their eyes are)
		return
	end
	for _, d in head:GetChildren() do
		if d:IsA("Decal") then
			d.Transparency = 1 -- (a classic head's face)
		end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "DeadFace"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 160
	gui.LightInfluence = 1
	-- (Scale throughout: whatever the head's size.)
	local function mark(x: number, y: number, w: number, h: number, color: Color3, turn: number, round: number?)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.Rotation = turn
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.Parent = gui
		if round then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(round, 0)
			corner.Parent = f
		end
	end
	local skin = head.Color
	for _, side in { -1, 1 } do
		local x = 0.5 + side * DEAD_EYE.dx
		mark(x, DEAD_EYE.y, 0.13, 0.19, skin, 0, 0.5)
		mark(x, DEAD_EYE.y, 0.145, 0.05, DEAD_INK, 45)
		mark(x, DEAD_EYE.y, 0.145, 0.05, DEAD_INK, -45)
	end
	mark(0.5, DEAD_MOUTH_Y, 0.38, 0.11, skin, 0, 0.4)
	mark(0.5, DEAD_MOUTH_Y, 0.3, 0.04, DEAD_INK, 0, 0.5)
	mark(0.62, DEAD_MOUTH_Y + 0.065, 0.105, 0.14, DEAD_TONGUE, -14, 0.5)
	gui.Parent = head
end

-- A blow landing on someone (quiet: the serious tone): a heavy body impact with a low thump under
-- it, then the body meeting the floor. Knocked out, it's heavier. The bat (`bat`) has its own
-- crack on top (2026-12-13, the owner: "when we hit an npc with our bat it should make like a
-- more smack sound effect"): the hand slap, pitched down.
local function smack(b: B, out: boolean, bat: boolean?)
	local torso = b.model:FindFirstChild("UpperTorso") :: BasePart?
	local at = (torso or b.root).Position
	if bat then
		sfx("Slap", at, {
			Volume = if out then 1.15 else 0.95,
			PlaybackSpeed = if out then 0.66 else 0.76,
			RollOffMinDistance = 6,
			RollOffMaxDistance = 90,
		})
	end
	sfx("N1RatHit", at, { -- (Body Impact 1)
		Volume = if out then 1.25 else 1,
		PlaybackSpeed = if out then 0.7 else 0.82,
		RollOffMinDistance = 6,
		RollOffMaxDistance = 90,
	})
	sfx("CareerThud", at, { -- (Gym Bag Thudding: the weight behind it)
		Volume = if out then 1 else 0.7,
		PlaybackSpeed = if out then 0.58 else 0.68,
		RollOffMinDistance = 5,
		RollOffMaxDistance = 70,
	})
	task.delay(if out then 0.55 else 0.45, function()
		if b.model.Parent then
			sfx("PropBump", b.root.Position, { -- (Body Fall Thud: on the floor)
				Volume = if out then 0.95 else 0.75,
				PlaybackSpeed = if out then 0.7 else 0.8,
				RollOffMinDistance = 5,
				RollOffMaxDistance = 70,
			})
		end
	end)
end

-- The joints let go. A Motor6D rig hangs on ball sockets of ours at its rig attachments; an
-- avatar's AnimationConstraints switch off onto the sockets beside them (ours where there are
-- none). The Root stays: the root box rides the lower torso.
local function goLimp(b: B): Limp
	local model = b.model
	local limp: Limp = { joints = {}, sockets = {}, woken = {}, anchored = {} }
	local own: { [Attachment]: { BallSocketConstraint } } = {}
	for _, s in model:GetDescendants() do
		if s:IsA("BallSocketConstraint") then
			for _, a in { s.Attachment0, s.Attachment1 } do
				if a then
					own[a] = own[a] or {}
					table.insert(own[a], s)
				end
			end
		end
	end
	for _, j in model:GetDescendants() do
		if j.Name == "Root" or j.Name == "RootJoint" then
			continue
		end
		local a0: Instance?, a1: Instance? = nil, nil
		if j:IsA("Motor6D") then
			if j.Enabled and j.Part0 and j.Part1 then
				a0 = j.Part0:FindFirstChild(j.Name .. "RigAttachment")
				a1 = j.Part1:FindFirstChild(j.Name .. "RigAttachment")
			end
		elseif j:IsA("AnimationConstraint") then
			if j.Enabled and j.Attachment0 and j.Attachment1 then
				-- (Posed, its Attachment0 is a copy: the socket goes on the rig's own.)
				local p0 = j.Attachment0.Parent
				a0 = (p0 and p0:FindFirstChild(j.Name .. "RigAttachment")) or j.Attachment0
				a1 = j.Attachment1
			end
		end
		if not (a0 and a0:IsA("Attachment") and a1 and a1:IsA("Attachment")) then
			continue -- (no socket to hang it on: it stays as it is)
		end
		local found: BallSocketConstraint? = nil
		for _, s in own[a0] or {} do
			if s.Attachment0 == a1 or s.Attachment1 == a1 then
				found = s
				break
			end
		end
		if found then
			if not found.Enabled then
				found.Enabled = true
				table.insert(limp.woken, found)
			end
		else
			local s = Instance.new("BallSocketConstraint")
			s.Name = "BystanderRagdoll"
			s.Attachment0 = a0
			s.Attachment1 = a1
			s.LimitsEnabled = true
			s.UpperAngle = 70
			s.TwistLimitsEnabled = true
			s.TwistLowerAngle = -40
			s.TwistUpperAngle = 40
			s.Parent = a1.Parent
			table.insert(limp.sockets, s)
		end
		(j :: any).Enabled = false
		table.insert(limp.joints, j)
	end
	return limp
end

-- Up off the floor: loose again (if it was settled), the joints back on, the sockets put away.
local function unLimp(b: B)
	local limp = b.limp
	b.limp = nil
	if not limp then
		return
	end
	for _, p in limp.anchored do
		if p.Parent then
			p.Anchored = false
		end
	end
	for _, j in limp.joints do
		if j.Parent then
			(j :: any).Enabled = true
		end
	end
	for _, s in limp.sockets do
		s:Destroy()
	end
	for _, s in limp.woken do
		if s.Parent then
			s.Enabled = false
		end
	end
end

-- When they come round, for whoever watches (client WakeTimers): `seconds` from now, or nil for
-- no longer out (up, dead, or down too short a time to count: under `least`, WAKE_SHOWN unless given).
local function waking(model: Model, seconds: number?, least: number?)
	if seconds and seconds >= (least or WAKE_SHOWN) then
		model:SetAttribute("WakeFor", seconds)
		model:SetAttribute("WakeAt", workspace:GetServerTimeNow() + seconds)
		CollectionService:AddTag(model, WAKE_TAG)
	elseif model:GetAttribute("WakeAt") ~= nil then
		CollectionService:RemoveTag(model, WAKE_TAG)
		model:SetAttribute("WakeAt", nil)
		model:SetAttribute("WakeFor", nil)
	end
end

local function getUp(b: B, by: Player?, token: number)
	local m = b.model
	if not m.Parent or b.dead or token ~= b.downToken then
		return
	end
	waking(m, nil)
	unLimp(b)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("BystanderCollide") ~= nil then
			p.CanCollide = p:GetAttribute("BystanderCollide") == true
			p:SetAttribute("BystanderCollide", nil)
			local was = p:GetAttribute("BystanderGroup")
			if typeof(was) == "string" then
				p.CollisionGroup = was
			end
			p:SetAttribute("BystanderGroup", nil)
		end
	end
	b.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	task.wait(0.9)
	if not m.Parent or b.dead or token ~= b.downToken then
		return
	end
	b.down = false
	b.out = false
	m:SetAttribute("BystanderDown", nil)
	showFace(b)
	-- (Sitting ones don't sit back down: they stand there and complain.)
	if b.pose == "sit" then
		b.pose = "stand"
	end
	play(b, "idle")
	local who = by and by.Character and by.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if who and not b.scripted then
		local p = b.root.Position
		local flat = Vector3.new(who.Position.X, p.Y, who.Position.Z)
		if (flat - p).Magnitude > 0.5 then
			b.root.CFrame = CFrame.lookAt(p, flat)
		end
	end
	local line = if b.bonks >= 3 then pick(b, "again") or pick(b, "bonk") else pick(b, "bonk")
	if line then
		Bystanders.say(m, line)
	end
	b.nextMove = os.clock() + b.rng:NextNumber(3, 6)
end

-- BODIES_PASS ---------------------------------------------------------------------------------
-- The two groups, made and squared: DOWN_GROUP as the limp group is (not itself, not a limp
-- player) and not CREW_GROUP; CREW_GROUP against every other group as Default is. False: they
-- couldn't be (bodies go in the limp group and players stay in Default, as before).
local passOk = false
local function passSync(): boolean
	if not BODIES_PASS then
		return false
	end
	passOk = (
		pcall(function()
			for _, name in { DOWN_GROUP, CREW_GROUP } do
				if not PhysicsService:IsCollisionGroupRegistered(name) then
					PhysicsService:RegisterCollisionGroup(name)
				end
			end
			for _, g in PhysicsService:GetRegisteredCollisionGroups() do
				if g.name ~= DOWN_GROUP and g.name ~= CREW_GROUP then
					local with = PhysicsService:CollisionGroupsAreCollidable("Default", g.name)
					if PhysicsService:CollisionGroupsAreCollidable(CREW_GROUP, g.name) ~= with then
						PhysicsService:CollisionGroupSetCollidable(CREW_GROUP, g.name, with)
					end
				end
			end
			local function unmet(a: string, b: string)
				if
					PhysicsService:IsCollisionGroupRegistered(b)
					and PhysicsService:CollisionGroupsAreCollidable(a, b)
				then
					PhysicsService:CollisionGroupSetCollidable(a, b, false)
				end
			end
			unmet(DOWN_GROUP, DOWN_GROUP)
			unmet(DOWN_GROUP, RAGDOLL_GROUP)
			unmet(DOWN_GROUP, CREW_GROUP)
		end)
	)
	return passOk
end

-- The group a body lies in: DOWN_GROUP, or Items' limp group (the switch off, or no groups).
function downGroup(): string?
	if BODIES_PASS and (passOk or passSync()) then
		return DOWN_GROUP
	end
	return if PhysicsService:IsCollisionGroupRegistered(RAGDOLL_GROUP) then RAGDOLL_GROUP else nil
end

-- Someone on their feet (well, sat) that players walk through all the same: Career/ZipTies' tied
-- (2026-12-18, the owner: "tied npcs should be walkable as well, as well as knocked out and dead
-- ones"). On: their parts are in DOWN_GROUP (and that's what they get back when they come round
-- from a knock); off: Default again. Nothing without BODIES_PASS.
function Bystanders.pass(model: Model, on: boolean)
	local b = list[model]
	if not b or downGroup() ~= DOWN_GROUP then
		return
	end
	local group = if on then DOWN_GROUP else "Default"
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Parent == model then
			if p:GetAttribute("BystanderGroup") ~= nil then
				p:SetAttribute("BystanderGroup", group) -- (limp now: what getUp hands back)
			elseif on or p.CollisionGroup == DOWN_GROUP then
				p.CollisionGroup = group
			end
		end
	end
end

-- A player's body is in CREW_GROUP whenever it would be in Default: every part it has and gets,
-- and again when something that borrowed a part (a limp fall, a seat in the helicopter) hands it
-- back to Default.
local function crewPart(p: Instance)
	if not p:IsA("BasePart") then
		return
	end
	local function own()
		if passOk and p.CollisionGroup == "Default" then
			p.CollisionGroup = CREW_GROUP
		end
	end
	p:GetPropertyChangedSignal("CollisionGroup"):Connect(own)
	own()
end

local function crewBody(c: Model)
	if not passSync() then
		return
	end
	c.DescendantAdded:Connect(crewPart)
	for _, d in c:GetDescendants() do
		crewPart(d)
	end
end

local function crewWatch(player: Player)
	player.CharacterAdded:Connect(crewBody)
	if player.Character then
		crewBody(player.Character)
	end
end

-- Limp where they stood. Anything that comes with an impulse (a car, a blast, a throw, a bullet's
-- knock) throws them by it; a blow without one (the bat) folds them over where they stand, the
-- top of them pushed `push` studs/s away from the hit (a fun night's locals: knocked flying).
local function fall(b: B, from: Vector3, impulse: Vector3?, push: number)
	local model = b.model
	b.down = true
	b.downToken += 1
	b.moveUntil = 0
	model:SetAttribute("BystanderDown", true)
	showFace(b)
	unseat(b)
	stopAll(b)
	letGo(b) -- (the joints as they always are, for the sockets)
	local h = b.humanoid
	h:Move(Vector3.zero)
	b.limp = goLimp(b)
	local group = downGroup()
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Parent == model then
			p:SetAttribute("BystanderCollide", p.CanCollide)
			p.CanCollide = p ~= b.root
			if group then
				p:SetAttribute("BystanderGroup", p.CollisionGroup)
				p.CollisionGroup = group
			end
			-- (Every limb its own assembly now: all the server's, or a socket stretches between
			-- two owners and the body jitters.)
			pcall(p.SetNetworkOwner, p, nil)
		end
	end
	h:ChangeState(Enum.HumanoidStateType.Physics)
	local away = b.root.Position - from
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude > 0.1 then away.Unit else b.root.CFrame.LookVector * -1
	local kick = impulse or (if b.quiet then nil else away * 30 + Vector3.new(0, 24, 0))
	if kick then
		b.root:ApplyImpulse(kick * b.root.AssemblyMass)
		local torso = model:FindFirstChild("UpperTorso") :: BasePart?
		if torso then
			torso:ApplyAngularImpulse(Vector3.new(away.Z, 0, -away.X) * torso.AssemblyMass * 6)
		end
		return
	end
	-- (Each piece pushed at itself, harder the higher it is: the legs give, the body tips over
	-- backwards from the blow and drops. No throw, no lift.)
	local feet = b.root.Position.Y - (h.HipHeight + b.root.Size.Y / 2)
	local tall = math.max((h.HipHeight + b.root.Size.Y / 2) * 1.8, 3)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= b.root then
			local k = math.clamp((p.Position.Y - feet) / tall, 0, 1)
			p:ApplyImpulseAtPosition(away * (push * k * k) * p:GetMass(), p.Position)
		end
	end
end

-- Out cold and lying still on solid ground: anchored where it lies (no twitching, no sliding off),
-- loose again to get up. Asked each second while it's still moving or on something that can move.
local function settleOut(b: B, token: number, tries: number)
	local m = b.model
	local limp = b.limp
	if not m.Parent or b.dead or not b.down or not b.out or token ~= b.downToken or not limp then
		return
	end
	if not resting(m) then
		if tries > 0 then
			task.delay(1, settleOut, b, token, tries - 1)
		end
		return
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and not p.Anchored then
			p.Anchored = true
			table.insert(limp.anchored, p)
		end
	end
end

function Bystanders.bonk(model: Model, from: Vector3, by: Player?, impulse: Vector3?, how: string?): boolean
	local b = list[model]
	if not b or not model.Parent then
		return false
	end
	-- (With `stagger`, a bat blow, the one bonk with no impulse, first only knocks them over; one
	-- more within STAGGER_WINDOW and they're out, on the floor still or up again. A car, a throw,
	-- the axe, a blast: out at once.)
	local finish = b.down and not b.out and b.stagger ~= nil
	if b.down and not finish then
		return false
	end
	local now = os.clock()
	local soft = not finish
		and b.stagger ~= nil
		and (b.tough or (impulse == nil and now - b.staggeredAt > STAGGER_WINDOW))
	b.staggeredAt = if soft then now else -math.huge
	b.bonks += 1
	b.out = not soft
	if finish and b.limp then
		b.downToken += 1 -- (still limp from the first: the getting up's off, they stay down)
		if impulse then
			b.root:ApplyImpulse(impulse * b.root.AssemblyMass)
		end
	else
		fall(b, from, impulse, if soft then 7 else 9)
	end
	showFace(b) -- (out now, if they were only knocked over)
	if b.quiet then
		smack(b, not soft, impulse == nil) -- (no impulse: the bat, Items' swing)
	else
		Net.Event:FireAllClients("BonkFx", b.root.Position, if by then by.DisplayName else "Someone", b.name)
	end
	if b.onBonk then
		task.spawn(b.onBonk, by, b.bonks, not soft, how) -- (`how`: "punch" from Bystanders.punch)
	end
	local token = b.downToken
	if soft then
		task.delay(b.stagger, getUp, b, by, token)
		waking(model, b.stagger, STAGGER_SHOWN) -- (only knocked over: the count for that, if it's long enough)
	else
		task.delay(b.downTime, getUp, b, by, token)
		waking(model, b.downTime)
		if b.downTime > 4 then
			task.delay(2, settleOut, b, token, 8)
		end
	end
	return true
end

-- How long the next knock-down keeps them down, from now on (their spawn's downTime otherwise).
-- 2026-12-14, Career/CopTiers: an elite officer's moment on the ground between his two lives.
function Bystanders.setDownTime(model: Model, seconds: number)
	local b = list[model]
	if b and typeof(seconds) == "number" and seconds > 0 then
		b.downTime = seconds
	end
end

-- A punch (server/Items' bare hands; Config.Punch has `need` and `window`): a blow, but a light
-- one. The `need`th to land on them, each within `window` seconds of the one before, is the bat's
-- blow that knocks out (the bonk above, without a first blow that only knocks them over), and
-- their onBonk is told as for that one, with how "punch". The punches before it only make them
-- flinch: the hand's slap, a shove back, still on their feet. Each of those is a blow all the
-- same to whoever watches for one: onBonk(by, count, false, "punch"), as for the bat's first, so
-- the night's own code (the witnesses, the alarm, who they're after) sees an attack. Someone the
-- bat has knocked over already is finished by the next punch, as by the bat's second.
-- Returns (it landed, it knocked them out). Model attribute Punches: how many count so far.
local FLINCH_PUSH = 8 -- studs/s a punch that doesn't knock out shoves them back
function Bystanders.punch(model: Model, from: Vector3, by: Player?, need: number, window: number): (boolean, boolean)
	local b = list[model]
	if not b or not model.Parent or (b.down and (b.out or b.stagger == nil)) then
		return false, false
	end
	local now = os.clock()
	local n = (if now < b.punchedUntil then b.punches else 0) + 1
	if n >= need or b.down then
		b.punches, b.punchedUntil = 0, 0
		model:SetAttribute("Punches", nil)
		b.staggeredAt = now -- (as if the bat's first blow had landed: this one's the one that puts them out)
		local hit = Bystanders.bonk(model, from, by, nil, "punch")
		return hit, hit
	end
	b.punches, b.punchedUntil = n, now + window
	model:SetAttribute("Punches", n)
	b.bonks += 1
	if not b.scripted then
		b.humanoid:Move(Vector3.zero)
		b.moveUntil = 0
		b.nextMove = math.max(b.nextMove, now + 1.5)
	end
	local away = b.root.Position - from
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude > 0.1 then away.Unit else b.root.CFrame.LookVector * -1
	b.root:ApplyImpulse(away * FLINCH_PUSH * b.root.AssemblyMass)
	-- (The hand's slap as it is, lighter and sharper than the bat's crack, and a soft body impact.)
	local torso = model:FindFirstChild("UpperTorso") :: BasePart?
	local at = (torso or b.root).Position
	sfx("Slap", at, { Volume = 0.7, PlaybackSpeed = 1.05, RollOffMinDistance = 5, RollOffMaxDistance = 70 })
	sfx("N1RatHit", at, { Volume = 0.55, PlaybackSpeed = 1, RollOffMinDistance = 5, RollOffMaxDistance = 70 })
	if b.onBonk then
		task.spawn(b.onBonk, by, b.bonks, false, "punch")
	end
	return true, false
end

-- The punches on them that still count toward a knockout, and the seconds till they don't.
function Bystanders.punched(model: Model): (number, number)
	local b = list[model]
	local left = if b then b.punchedUntil - os.clock() else 0
	if not b or left <= 0 then
		return 0, 0
	end
	return b.punches, left
end

-- Down for good (a night's own say: Career's residents and police take a bullet this way). The
-- body stays where it falls, settled after a few seconds, until Bystanders.clear(its group).
function Bystanders.kill(model: Model, from: Vector3, by: Player?, impulse: Vector3?): boolean
	local b = list[model]
	if not b or b.dead or not model.Parent then
		return false
	end
	if not b.down then
		fall(b, from, impulse, 9)
	elseif impulse and b.limp and #b.limp.anchored > 0 then
		-- (Out cold and settled: loose for this blow, and settled again below.)
		for _, p in b.limp.anchored do
			if p.Parent then
				p.Anchored = false
			end
		end
		table.clear(b.limp.anchored)
		b.root:ApplyImpulse(impulse * b.root.AssemblyMass)
	end
	b.dead = true
	waking(model, nil)
	for _, fn in killedHooks do
		task.spawn(fn, model, by)
	end
	b.bubbleToken += 1
	if b.bubble then
		b.bubble:Destroy()
		b.bubble = nil
	end
	list[model] = nil
	deadBodies[model] = b.group
	model:SetAttribute("BystanderDead", true)
	deadFace(model)
	-- Settled: anchored where it lies, so it never twitches or slides off later. Not while it's
	-- still moving or lying on something that can (a car, someone, a loose part): it'd hang in
	-- the air when that went. Asked again a few times; never settled, it stays loose.
	local function settle(tries: number)
		if not model.Parent then
			return
		end
		if not resting(model) then
			if tries > 0 then
				task.delay(3, settle, tries - 1)
			end
			return
		end
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
			end
		end
	end
	task.delay(4, settle, 5)
	return true
end

-- A bullet hit them (server/Gun): the night's onShot if it has one, else knocked flat as before.
function Bystanders.shot(model: Model, from: Vector3, by: Player?, impulse: Vector3?, head: boolean?): boolean
	local b = list[model]
	if not b or not model.Parent then
		return false
	end
	if b.onShot then
		local ok, handled = pcall(b.onShot, by, from, impulse, head == true)
		if not ok then
			warn("[Bystanders] onShot:", handled)
		elseif handled then
			return true
		end
	end
	return Bystanders.bonk(model, from, by, impulse)
end

function Bystanders.isDown(model: Model): boolean
	local b = list[model]
	return b == nil or b.down
end

function Bystanders.isDead(model: Model): boolean
	return deadBodies[model] ~= nil
end

-- Down from a first bat blow (spawn opt `stagger`): up again in a moment, not out cold.
function Bystanders.isStaggered(model: Model): boolean
	local b = list[model]
	return b ~= nil and b.down and not b.out
end

-- Every death (Bystanders.kill, whoever calls it: a night's onShot, a car, a grenade), once each:
-- fn(model, by) with the killer when there was one. The body's model still has its attributes.
function Bystanders.onKilled(fn: (Model, Player?) -> ())
	table.insert(killedHooks, fn)
end

-- A night's own code moves them from now on (no wandering, no turning to whoever walks up), or
-- hands them back (`on` false): the same as spawning with `scripted`.
function Bystanders.setScripted(model: Model, on: boolean)
	local b = list[model]
	if b then
		b.scripted = on
		if on then
			b.moveUntil = 0
		else
			b.nextMove = os.clock() + b.rng:NextNumber(1, 3)
		end
	end
end

-- Spawning -------------------------------------------------------------------------------------------

function Bystanders.spawn(cf: CFrame, opts: { [string]: any }): Model?
	local look: Look = opts.look or {}
	local tpl = template(look)
	if not tpl then
		return nil
	end
	local model = tpl:Clone()
	model.Name = "Bystander_" .. tostring(opts.name or "Someone")
	local h = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	if not h or not root then
		model:Destroy()
		return nil
	end
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	h.BreakJointsOnDeath = false
	h.RequiresNeck = false
	h:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	h:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	h.WalkSpeed = opts.speed or 6
	h.UseJumpPower = true
	h.JumpPower = 0
	model:SetAttribute("Bystander", opts.name or "Someone")
	model:SetAttribute("FaceSeed", math.random(1, 1000000))
	model:SetAttribute("Floating", true) -- (the nothing-floats check skips people)
	if opts.dress then
		pcall(opts.dress, model)
	end
	local up = h.HipHeight + root.Size.Y / 2
	model:PivotTo(cf * CFrame.new(0, up, 0))
	model.Parent = opts.parent or workspace
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and not p.Anchored then
			pcall(p.SetNetworkOwner, p, nil)
		end
	end
	local b: B = {
		model = model,
		humanoid = h,
		root = root,
		group = opts.group or "",
		name = opts.name or "Someone",
		home = cf.Position,
		pose = opts.pose or "stand",
		seat = opts.seat,
		wander = opts.wander or 8,
		lines = opts.lines or {},
		onBonk = opts.onBonk,
		onShot = opts.onShot,
		downTime = opts.downTime or DOWN_TIME,
		stagger = if type(opts.stagger) == "number" then opts.stagger else nil,
		tough = opts.tough == true,
		staggeredAt = -math.huge,
		within = if type(opts.within) == "function" then opts.within else nil,
		scripted = opts.scripted == true,
		quiet = opts.quiet == true or string.sub(tostring(opts.group or ""), 1, 6) == "Career",
		dead = false,
		down = false,
		out = false,
		downToken = 0,
		limp = nil,
		bonks = 0,
		punches = 0,
		punchedUntil = 0,
		nextMove = os.clock() + 2 + math.random() * 4,
		moveUntil = 0,
		lastLine = -100,
		heard = setmetatable({}, { __mode = "k" }) :: any,
		tracks = {},
		bubble = nil,
		bubbleToken = 0,
		rng = Random.new(),
		mood = if type(opts.mood) == "string"
			then opts.mood
			elseif STERN[tostring(opts.group or "")] then "stern"
			else "calm",
		face = nil,
		joints = nil,
		holds = {},
		held = {},
	}
	list[model] = b
	showFace(b)
	h.Running:Connect(function(speed)
		if b.down or b.pose == "sit" then
			return
		end
		if speed > 11 then
			play(b, "run", math.clamp(speed / 16, 0.7, 1.3))
		elseif speed > 0.5 then
			play(b, "walk", math.clamp(speed / 10, 0.5, 1.4))
		else
			play(b, "idle")
		end
	end)
	model.Destroying:Connect(function()
		list[model] = nil
		deadBodies[model] = nil
	end)
	Bystanders.setPose(model, b.pose, b.seat)
	return model
end

-- Where they amble about (and get sent back to if they fall out of the world).
function Bystanders.setHome(model: Model, pos: Vector3, wander: number?)
	local b = list[model]
	if b then
		b.home = pos
		b.wander = wander or b.wander
	end
end

function Bystanders.setLines(model: Model, lines: { [string]: { string } })
	local b = list[model]
	if b then
		for k, v in lines do
			b.lines[k] = v
		end
	end
end

-- Walk to a spot now (e.g. out of an opened cage).
function Bystanders.walkTo(model: Model, pos: Vector3)
	local b = list[model]
	if b and not b.down then
		b.humanoid:MoveTo(pos)
		b.moveUntil = os.clock() + 4
		b.nextMove = os.clock() + 5
	end
end

function Bystanders.clear(group: string?)
	for m, b in list do
		if group == nil or b.group == group then
			list[m] = nil
			m:Destroy()
		end
	end
	for m, g in deadBodies do
		if group == nil or g == group then
			deadBodies[m] = nil
			m:Destroy()
		end
	end
end

function Bystanders.roots(): { [Model]: BasePart }
	local out = {}
	for m, b in list do
		if not b.down and m.Parent then
			out[m] = b.root
		end
	end
	return out
end

-- Everyone a bullet can hit: down ones too (a body on the floor still takes it).
function Bystanders.shootable(): { [Model]: BasePart }
	local out = {}
	for m, b in list do
		if m.Parent then
			out[m] = b.root
		end
	end
	return out
end

function Bystanders.inFront(from: BasePart, look: Vector3, range: number): (Model?, number)
	local best, bestD = nil, range + 1
	for m, b in list do
		if (b.down and (b.out or b.stagger == nil)) or not m.Parent then
			continue -- (down, but knocked over by a first bat blow: one more puts them out)
		end
		local offset = b.root.Position - from.Position
		local d = offset.Magnitude
		local flat = Vector3.new(offset.X, 0, offset.Z)
		local facing = if flat.Magnitude > 0.1 then look:Dot(flat.Unit) else 1
		if d < bestD and facing > 0.3 and math.abs(offset.Y) < 5 then
			best, bestD = m, d
		end
	end
	return best, bestD
end

-- Room to stand -----------------------------------------------------------------------------------

local ROOM_DIRS: { Vector3 } = {}
for i = 0, 7 do
	local a = i * math.pi / 4
	table.insert(ROOM_DIRS, Vector3.new(math.cos(a), 0, math.sin(a)))
end

-- The nearest wall (or cupboard, or sofa) within `margin` of a floor point, out at knee and
-- chest height eight ways round (math.huge: none), and the way out from them.
function Bystanders.wallRoom(feet: Vector3, margin: number, params: RaycastParams): (number, Vector3)
	local near, push = math.huge, Vector3.zero
	for _, up in { 1, 2.6 } do
		local o = feet + Vector3.new(0, up, 0)
		for _, dir in ROOM_DIRS do
			local hit = workspace:Raycast(o, dir * margin, params)
			if hit and math.abs(hit.Normal.Y) < 0.7 then
				local d = (hit.Position - o).Magnitude
				near = math.min(near, d)
				push -= dir * (margin - d)
			end
		end
	end
	return near, push
end

-- A floor point moved out from the walls until it's `margin` clear of them: never through one,
-- never up onto anything, never where `within` says no. Nil if there's no such room near it.
function Bystanders.easeOff(
	feet: Vector3,
	margin: number,
	params: RaycastParams,
	within: ((Vector3) -> boolean)?
): Vector3?
	local p = feet
	for _ = 1, 6 do
		local near, push = Bystanders.wallRoom(p, margin, params)
		if near >= margin then
			return p
		end
		if push.Magnitude < 0.01 then
			return nil -- (boxed in)
		end
		local step = push.Unit * (margin - near + 0.15)
		local knee = p + Vector3.new(0, 1, 0)
		if workspace:Raycast(knee, step, params) then
			return nil
		end
		local floor = workspace:Raycast(knee + step + Vector3.new(0, 1.5, 0), Vector3.new(0, -4, 0), params)
		if not floor or floor.Normal.Y < 0.7 or math.abs(floor.Position.Y - p.Y) > 1.2 then
			return nil
		end
		p = floor.Position
		if within and not within(p) then
			return nil
		end
	end
	return nil
end

-- A body whose root is at `from` (`lift` above its feet) can walk straight to `to` without
-- brushing anything: a sphere its width at the chest, a smaller one at the knees. (A ray down the
-- middle let a shoulder through door frames and wall ends.)
function Bystanders.clearWalk(from: Vector3, to: Vector3, params: RaycastParams, lift: number?): boolean
	local dir = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if dir.Magnitude < 0.2 then
		return true
	end
	local knee = from - Vector3.new(0, math.max((lift or 3) - 1.25, 0.8), 0)
	return workspace:Spherecast(from, 0.95, dir, params) == nil and workspace:Spherecast(knee, 0.7, dir, params) == nil
end

-- The tick ---------------------------------------------------------------------------------------------

local wanderRay = RaycastParams.new()
wanderRay.FilterType = Enum.RaycastFilterType.Exclude
wanderRay.IgnoreWater = false

local function nearestPlayer(pos: Vector3): (Player?, number)
	local best, bestD = nil, math.huge
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 then
			local d = (r.Position - pos).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best, bestD
end

local function tick(b: B, now: number)
	if b.down or b.scripted then
		return
	end
	local m, root, h = b.model, b.root, b.humanoid
	-- Fell out of the world (shoved off a dock, through a gap): home again.
	if root.Position.Y < b.home.Y - 60 then
		m:PivotTo(CFrame.new(b.home + Vector3.new(0, h.HipHeight + root.Size.Y / 2, 0)))
		root.AssemblyLinearVelocity = Vector3.zero
	end
	local p, d = nearestPlayer(root.Position)
	if p and d < NEAR and now - b.lastLine > TALK_GAP and now - (b.heard[p] or -100) > NEAR_AGAIN then
		b.heard[p] = now
		local line = pick(b, "near")
		if line then
			Bystanders.say(m, line)
		end
		if b.pose ~= "sit" and now > b.moveUntil then
			local pr = (p.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
			local at = Vector3.new(pr.Position.X, root.Position.Y, pr.Position.Z)
			if (at - root.Position).Magnitude > 0.5 then
				root.CFrame = CFrame.lookAt(root.Position, at)
			end
			b.nextMove = now + 6
		end
	end
	if b.pose ~= "wander" or now < b.nextMove then
		return
	end
	b.nextMove = now + b.rng:NextNumber(5, 11)
	-- Amble somewhere nearby: clear, solid floor on their own level (`within`, if a night gave
	-- one), WALL_MARGIN off any wall, and a straight way there that a whole body fits through.
	wanderRay.FilterDescendantsInstances = { m }
	local lift = h.HipHeight + root.Size.Y / 2
	local waist = root.Position
	for _ = 1, 6 do
		local a = b.rng:NextNumber(0, math.pi * 2)
		local r = b.rng:NextNumber(2, b.wander)
		local goal = b.home + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local dir = Vector3.new(goal.X - waist.X, 0, goal.Z - waist.Z)
		if dir.Magnitude < 1.5 then
			continue
		end
		local floor =
			workspace:Raycast(Vector3.new(goal.X, waist.Y + 1, goal.Z), Vector3.new(0, -(lift + 4), 0), wanderRay)
		if not floor or floor.Material == Enum.Material.Water or floor.Normal.Y < 0.7 then
			continue
		end
		local at = floor.Position
		if math.abs(at.Y - (waist.Y - lift)) > 1.2 then
			continue -- (up on a table, down a step)
		end
		if b.within and not b.within(at) then
			continue -- (out of the house)
		end
		if Bystanders.wallRoom(at, WALL_MARGIN, wanderRay) < WALL_MARGIN then
			continue -- (against a wall or the furniture)
		end
		if not Bystanders.clearWalk(waist, at, wanderRay, lift) then
			continue -- (a wall, a car, a tree in the way)
		end
		h:MoveTo(at)
		b.moveUntil = now + dir.Magnitude / math.max(h.WalkSpeed, 1) + 1.5
		return
	end
end

function Bystanders.init(_game)
	local acc = 0
	local synced = 0
	if BODIES_PASS then
		passSync()
		Players.PlayerAdded:Connect(crewWatch)
		for _, p in Players:GetPlayers() do
			crewWatch(p)
		end
	end
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.3 then
			return
		end
		acc = 0
		if BODIES_PASS and os.clock() - synced > 3 then
			synced = os.clock()
			passSync() -- (a group made since: CREW_GROUP meets it as Default does)
		end
		local now = os.clock()
		for _, b in list do
			local ok, err = pcall(tick, b, now)
			if not ok then
				warn("[Bystanders]", err)
			end
		end
	end)
end

-- Builds (and caches) a look's body ahead of time, so a round's first spawn doesn't wait on it.
function Bystanders.preload(looks: { Look })
	for _, look in looks do
		task.spawn(template, look)
	end
end

return Bystanders
