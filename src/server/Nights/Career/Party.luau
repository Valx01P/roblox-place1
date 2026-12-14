-- ModuleScript → Server.Nights.Career.Party
-- The party house (kind "Party"; docs/CAREER.md "P"). Its 12–18 guests are Residents' (role
-- "guest"): this file plays the party around them. Music comes from its speakers (tagged
-- "CareerSpeaker": diegetic, positional and muffled through walls on each client, the only music
-- in the game), and the guests on the dance floor dance while the rest stand about.
--   Whoever walks in is one more guest, whatever they look at or carry out (the lead, 2026-12-13:
--   "if you go inside the party house, no one should call the cops, as, well, come on, it's a
--   party, they should all keep having a good time"; Residents' kit.suspicion), until they hit
--   someone there or fire on its ground: from then on they're to it what they'd be to any house.
--   "You can ruin their fun." The party panics on a gunshot or an explosion on its own property,
--   a car through its wall, a speaker broken (shoot it, bat it, throw something at it), or a
--   guest seeing violence: someone shooting, a blast's thrower, a guest knocked down in view
--   (Residents watch for those). Then the music cuts, there's screaming and the guests scatter to
--   the corners; and for what one of them saw, two or three of them dial 911 at once, each one to
--   be stopped (Residents.scatter). For what they only heard, or the music cut, nobody dials
--   until they see who did it.
--   If nobody died, a speaker still works and nobody's inside any more, after RESUME_AFTER
--   seconds they put the music back on and carry on.
-- No speaker in the map: one is set up at the dance floor (CreatorStore.Career.PartySpeaker if
-- the lead has stocked it, else a plain one).
--
--   Party.init(Game, out) · Party.start(out?) (heist start) · Party.clear() / stop()
--   Party.panic(house?, at?, by?, why?)   ruin it (house: the first party when nil)
--   Party.breakSpeaker(part, by?) -> boolean
--   Party.onRequest(player, { career = "PHit", part, how }) -> boolean?   a shot / swing at a speaker
--   Party.debug(d)                        night debug: party [panic|resume]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Residents = require(script.Parent.Residents)
local kit = Residents.kit

local Party = {}

local TAG = "CareerSpeaker"
local MUSIC = { "CareerParty1", "CareerParty2" }
local RESUME_AFTER = 150
local BREAK_THROWN = 14 -- studs/s
local BLAST = 12
-- The classic R15 emote dances (Roblox's own Animate set, as Bystanders' idle and walk).
local DANCES = { "rbxassetid://507771019", "rbxassetid://507776043", "rbxassetid://507777268" }
local DANCE_SHARE = 0.55 -- guests off the dance floor who dance anyway
-- You on the dance floor (2026-12-14, the owner: "when you're in the party house, you should be
-- able to do some kind of party dance by pressing e to dance on the dance floor"): a "Dance"
-- prompt over the floor while the party's on. E starts one of the guests' dances on you (an R6
-- body gets the R6 set); E again, a step, a jump, leaving the floor or the party breaking up
-- stops it. PLAYER_DANCE false: no prompt, as before.
local PLAYER_DANCE = true
local DANCES_R6 = { "rbxassetid://182435998", "rbxassetid://182491277", "rbxassetid://182491423" }
local DANCE_GRACE = 0.6 -- seconds a dance holds before a step can end it (the E press, the last step in)

type Speaker = { part: BasePart, broken: boolean, touch: RBXScriptConnection? }
type Bash = {
	house: any,
	speakers: { Speaker },
	panicked: boolean,
	panicAt: number,
	music: string,
	tracks: { [Model]: AnimationTrack },
	dances: { [Model]: boolean },
	faced: { [Model]: boolean },
	dancers: { [Player]: { track: AnimationTrack, at: number } }, -- (players dancing: PLAYER_DANCE)
	prompt: ProximityPrompt?,
}

local Game: any = nil
local started = false
local map: any = nil
local bashes: { Bash } = {}
local built: { Instance } = {}
local rng = Random.new()

local function bashOf(house: any): Bash?
	if house == nil then
		return bashes[1]
	end
	for _, b in bashes do
		if b.house == house or (type(house) == "string" and b.house.id == house) then
			return b
		end
	end
	return nil
end

local function speakerOf(part: Instance): (Bash?, Speaker?)
	for _, b in bashes do
		for _, s in b.speakers do
			if s.part == part or part:IsDescendantOf(s.part) then
				return b, s
			end
		end
	end
	return nil, nil
end

-- The music -----------------------------------------------------------------------------------------

local function setMusic(b: Bash, on: boolean)
	local t0 = workspace:GetServerTimeNow()
	for _, s in b.speakers do
		local play = on and not s.broken
		if s.part:GetAttribute("Playing") ~= play then
			s.part:SetAttribute("Playing", play)
			if play then
				s.part:SetAttribute("MusicT0", t0)
			end
		end
	end
end

local function stopDancer(b: Bash, p: Player)
	local d = b.dancers[p]
	if d then
		b.dancers[p] = nil
		d.track:Stop(0.25)
		d.track:Destroy()
	end
end

local function stopDances(b: Bash)
	for m, tr in b.tracks do
		tr:Stop(0.25)
		b.tracks[m] = nil
	end
	for p in b.dancers do
		stopDancer(b, p)
	end
end

-- Ruined: the music cuts and everyone scatters (once; Residents tell the rest).
function Party.panic(house: any?, at: Vector3?, by: Player?, why: string?)
	local b = bashOf(house)
	if not b or b.panicked then
		return
	end
	b.panicked = true
	b.panicAt = os.clock()
	setMusic(b, false)
	stopDances(b)
	Residents.scatter(b.house, at, by, why or "panic")
end

local function resume(b: Bash)
	b.panicked = false
	Residents.calmHouse(b.house)
	setMusic(b, true)
end

-- Speakers -----------------------------------------------------------------------------------------

function Party.breakSpeaker(part: Instance, by: Player?): boolean
	local b, s = speakerOf(part)
	if not b or not s or s.broken then
		return false
	end
	s.broken = true
	s.part:SetAttribute("Broken", true)
	s.part:SetAttribute("Playing", false)
	local pos = s.part.Position
	kit.sfx(
		"CareerSpark",
		s.part,
		{ Volume = 0.9, PlaybackSpeed = 0.85, RollOffMinDistance = 5, RollOffMaxDistance = 70 }
	)
	kit.sfx("PropBump", s.part, { Volume = 0.8, PlaybackSpeed = 0.6, RollOffMaxDistance = 60 })
	Party.panic(b.house, pos, by, "speaker")
	return true
end

function Party.onRequest(player: Player, value: any): boolean?
	if type(value) ~= "table" or value.career ~= "PHit" then
		return nil
	end
	local part = value.part
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or not CollectionService:HasTag(part, TAG) then
		return nil
	end
	local how = if value.how == "melee" then "melee" else "shot"
	if kit.validHit(player, part, how) then
		Party.breakSpeaker(part, player)
	end
	return true
end

-- A stand-in speaker when the map has none: the lead's model if it's in, else a plain cabinet.
local function fit(model: Model, height: number)
	local size = model:GetExtentsSize()
	if size.Y > 0.1 then
		pcall(function()
			model:ScaleTo(model:GetScale() * height / size.Y)
		end)
	end
end

local function buildSpeaker(house: any): BasePart?
	local f = house.partyFloor
	local at: CFrame? = nil
	if type(f) == "table" and typeof(f.center) == "Vector3" and typeof(f.size) == "Vector3" then
		local edge = f.center + Vector3.new(f.size.X * 0.45, math.max(f.size.Y, 4) / 2, 0)
		local floor = kit.floorAt(edge, math.max(f.size.Y, 4) + 6)
		if floor then
			at = CFrame.lookAt(floor, Vector3.new(f.center.X, floor.Y, f.center.Z))
		end
	end
	if not at then
		for _, room in house.rooms or {} do
			local cf = room.people and room.people[1]
			if typeof(cf) == "CFrame" then
				at = cf * CFrame.new(0, 0, -3)
				break
			end
		end
	end
	if not at then
		return nil
	end
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local career = store and store:FindFirstChild("Career")
	local tpl = career and career:FindFirstChild("PartySpeaker")
	if tpl and tpl:IsA("Model") then
		local m = tpl:Clone()
		for _, d in m:GetDescendants() do
			if d:IsA("BaseScript") or d:IsA("ModuleScript") or d:IsA("RemoteEvent") or d:IsA("BindableEvent") then
				d:Destroy()
			end
		end
		fit(m, 4.2)
		local size = m:GetExtentsSize()
		m:PivotTo(at * CFrame.new(0, size.Y / 2, 0))
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		m.Parent = workspace
		table.insert(built, m)
		local main = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
		return main
	end
	local cab = Instance.new("Part")
	cab.Name = "PartySpeaker"
	cab.Size = Vector3.new(2.2, 4, 1.8)
	cab.Color = Color3.fromRGB(22, 22, 24)
	cab.Material = Enum.Material.SmoothPlastic
	cab.Anchored = true
	cab.CFrame = at * CFrame.new(0, 2, 0)
	cab.Parent = workspace
	for i, y in { 0.9, -0.7 } do
		local cone = Instance.new("Part")
		cone.Name = "Cone"
		cone.Shape = Enum.PartType.Cylinder
		local d = if i == 1 then 1.1 else 1.6
		cone.Size = Vector3.new(0.12, d, d)
		cone.Color = Color3.fromRGB(46, 46, 50)
		cone.Material = Enum.Material.Fabric
		cone.Anchored = true
		cone.CanCollide = false
		cone.CFrame = cab.CFrame * CFrame.new(0, y, -0.92) * CFrame.Angles(0, math.rad(90), 0)
		cone.Parent = cab
	end
	table.insert(built, cab)
	return cab
end

local function addSpeaker(b: Bash, part: BasePart)
	for _, s in b.speakers do
		if s.part == part then
			return
		end
	end
	local s: Speaker = { part = part, broken = false, touch = nil }
	table.insert(b.speakers, s)
	if not CollectionService:HasTag(part, TAG) then
		CollectionService:AddTag(part, TAG)
	end
	part:SetAttribute("HouseId", b.house.id)
	part:SetAttribute("Music", b.music)
	part:SetAttribute("Broken", false)
	part:SetAttribute("Playing", false)
	part.CanTouch = true
	s.touch = part.Touched:Connect(function(hit)
		if s.broken then
			return
		end
		local speed, by = kit.thrown(hit)
		if speed and speed >= BREAK_THROWN then
			Party.breakSpeaker(part, by)
		end
	end)
end

-- You dancing (PLAYER_DANCE) ------------------------------------------------------------------------

local function floorOf(house: any): (Vector3?, Vector3?)
	local f = house.partyFloor
	if type(f) == "table" and typeof(f.center) == "Vector3" and typeof(f.size) == "Vector3" then
		return f.center, f.size
	end
	return nil, nil
end

local function onDanceFloor(house: any, p: Vector3): boolean
	local c, size = floorOf(house)
	if not c or not size then
		return false
	end
	local o = p - c
	return math.abs(o.X) <= size.X / 2 + 1 and math.abs(o.Z) <= size.Z / 2 + 1 and math.abs(o.Y) <= 8
end

local function startDancer(b: Bash, p: Player)
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if
		not h
		or not root
		or h.Health <= 0
		or b.panicked
		or p:GetAttribute("Status") ~= "Alive"
		or p:GetAttribute("Ragdoll")
		or p:GetAttribute("CareerDowned")
		or not onDanceFloor(b.house, root.Position)
	then
		return
	end
	local animator = h:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local set = if h.RigType == Enum.HumanoidRigType.R6 then DANCES_R6 else DANCES
	local a = Instance.new("Animation")
	a.AnimationId = set[rng:NextInteger(1, #set)]
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(a)
	end)
	if not ok or not track then
		return
	end
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Action
	track:Play(0.3)
	b.dancers[p] = { track = track, at = os.clock() }
end

-- A step, a jump, off the floor, down, gone: the dance is over.
local function dancersTick(b: Bash, t: number)
	for p, d in b.dancers do
		local c = p.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local still = p.Parent ~= nil
			and h ~= nil
			and root ~= nil
			and h.Health > 0
			and not b.panicked
			and not p:GetAttribute("Ragdoll")
			and not p:GetAttribute("CareerDowned")
			and onDanceFloor(b.house, root.Position)
		if still and h and t - d.at > DANCE_GRACE then
			still = h.MoveDirection.Magnitude < 0.1 and h.FloorMaterial ~= Enum.Material.Air
		end
		if not still then
			stopDancer(b, p)
		end
	end
end

local function dancePrompt(b: Bash)
	local c, size = floorOf(b.house)
	if not PLAYER_DANCE or not c or not size then
		return
	end
	local spot = Instance.new("Part")
	spot.Name = "DanceFloorSpot"
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.CanTouch = false
	spot.Transparency = 1
	spot.Size = Vector3.new(1, 1, 1)
	spot.CFrame = CFrame.new(c + Vector3.new(0, 3, 0))
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DancePrompt"
	prompt.ActionText = "Dance"
	prompt.ObjectText = "Dance floor"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = math.max(size.X, size.Z) / 2 + 3
	prompt.Enabled = not b.panicked
	prompt.Parent = spot
	prompt.Triggered:Connect(function(p: Player)
		if b.dancers[p] then
			stopDancer(b, p)
		else
			startDancer(b, p)
		end
	end)
	spot.Parent = b.house.model or workspace
	table.insert(built, spot)
	b.prompt = prompt
end

-- Heist start / end -----------------------------------------------------------------------------------

function Party.start(out: any?)
	if out then
		map = out
	end
	Party.clear()
	for _, house in (map and map.Houses) or {} do
		if house.kind ~= "Party" then
			continue
		end
		local b: Bash = {
			house = house,
			speakers = {},
			panicked = false,
			panicAt = -math.huge,
			music = MUSIC[rng:NextInteger(1, #MUSIC)],
			tracks = {},
			dances = {},
			faced = {},
			dancers = {},
			prompt = nil,
		}
		table.insert(bashes, b)
		dancePrompt(b)
		for _, sp in (if type(house.speakers) == "table" then house.speakers else {}) :: { any } do
			if typeof(sp) == "Instance" and sp:IsA("BasePart") then
				addSpeaker(b, sp)
			end
		end
		for _, sp in CollectionService:GetTagged(TAG) do
			if sp:IsA("BasePart") and sp:GetAttribute("HouseId") == house.id and sp:IsDescendantOf(workspace) then
				addSpeaker(b, sp)
			end
		end
		if #b.speakers == 0 then
			local sp = buildSpeaker(house)
			if sp then
				addSpeaker(b, sp)
			end
		end
		setMusic(b, true)
	end
end

function Party.clear()
	for _, b in bashes do
		stopDances(b)
		for _, s in b.speakers do
			if s.touch then
				s.touch:Disconnect()
			end
			if s.part.Parent then
				s.part:SetAttribute("Playing", false)
				s.part:SetAttribute("Broken", false)
			end
		end
	end
	table.clear(bashes)
	for _, m in built do
		m:Destroy()
	end
	table.clear(built)
end

function Party.stop()
	Party.clear()
end

-- The party itself ------------------------------------------------------------------------------------

local function onFloor(house: any, p: Vector3): boolean
	local f = house.partyFloor
	if type(f) ~= "table" or typeof(f.center) ~= "Vector3" or typeof(f.size) ~= "Vector3" then
		return false
	end
	local o = p - f.center
	return math.abs(o.X) <= f.size.X / 2 + 1 and math.abs(o.Z) <= f.size.Z / 2 + 1 and math.abs(o.Y) <= 8
end

local function dance(b: Bash, model: Model, humanoid: Humanoid)
	if b.tracks[model] then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local a = Instance.new("Animation")
	a.AnimationId = DANCES[rng:NextInteger(1, #DANCES)]
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(a)
	end)
	if not ok or not track then
		return
	end
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Action
	track:Play(0.4)
	track:AdjustSpeed(rng:NextNumber(0.9, 1.1))
	b.tracks[model] = track
end

local function bashTick(b: Bash, t: number)
	local people = Residents.peopleOf(b.house)
	local music = not b.panicked and #b.speakers > 0
	dancersTick(b, t)
	if b.prompt and b.prompt.Enabled ~= music then
		b.prompt.Enabled = music -- (no music, no dancing)
	end
	local dead = 0
	for _, r in people do
		local m = r.model
		if r.state == "Dead" then
			dead += 1
		end
		local tr = b.tracks[m]
		local wants = music and r.role == "guest" and r.state == "Calm" and m.Parent ~= nil
		if wants and b.dances[m] == nil then
			b.dances[m] = onFloor(b.house, r.root.Position) or rng:NextNumber() < DANCE_SHARE
		end
		if wants and b.dances[m] then
			dance(b, m, r.humanoid)
		elseif tr and not wants then
			tr:Stop(0.25)
			b.tracks[m] = nil
		end
		-- (The ones standing about turn to whoever's beside them.)
		if wants and not b.dances[m] and not b.faced[m] then
			b.faced[m] = true
			local best, bestD = nil, 9
			for _, o in people do
				local d = (o.root.Position - r.root.Position).Magnitude
				if o ~= r and d < bestD then
					best, bestD = o, d
				end
			end
			if best then
				kit.face(r.root, best.root.Position)
			end
		end
	end
	-- Picked back up: nobody died, the music still works, and the intruders are gone.
	if b.panicked and t - b.panicAt > RESUME_AFTER and dead == 0 then
		local working = false
		for _, s in b.speakers do
			working = working or not s.broken
		end
		local anyoneIn = false
		for _, p in kit.survivors() do
			local pr = kit.rootOf(p)
			if pr and kit.nearHouse(b.house, pr.Position) < 30 then
				anyoneIn = true
			end
		end
		if working and not anyoneIn then
			resume(b)
		else
			b.panicAt = t - RESUME_AFTER + 20 -- (look again in a bit)
		end
	end
end

-- Things that end a party, by ear: a shot or a blast on its own property (kit.onTheirs: another
-- house's trouble isn't theirs), or a car come through the wall. The music cuts and they run and
-- scream; nobody dials for a sound (Residents.scatter: only for what one of them saw).
-- (It was a shot within 70 studs of the front door, a blast within 120, glass within 35 or an
-- axe within 30, each with its two or three calls. The lead, 2026-12-13: "if im at one house and
-- start shooting in it, the other houses shouldnt be able to hear that going on"; glass and an
-- axe now turn a few heads: Residents' `heard`.)
local function heard(pos: Vector3, _radius: number, kind: string, source: Player?)
	for _, b in bashes do
		if b.panicked then
			continue
		end
		if
			((kind == "Gunshot" or kind == "Explosion") and kit.onTheirs(b.house, pos, source))
			or (kind == "Crash" and kit.inHouse(b.house, pos))
		then
			Party.panic(b.house, pos, source, kind)
		end
		if kind == "Explosion" then
			for _, s in b.speakers do
				if not s.broken and (s.part.Position - pos).Magnitude <= BLAST then
					Party.breakSpeaker(s.part, source)
				end
			end
		end
	end
end

function Party.describe(): string
	if #bashes == 0 then
		return "no party house"
	end
	local lines = {}
	for _, b in bashes do
		local guests, calm = 0, 0
		for _, r in Residents.peopleOf(b.house) do
			guests += 1
			if r.state == "Calm" then
				calm += 1
			end
		end
		local broken = 0
		for _, s in b.speakers do
			if s.broken then
				broken += 1
			end
		end
		local danced = 0
		for _ in b.tracks do
			danced += 1
		end
		table.insert(
			lines,
			string.format(
				"%s: %s · %d guests (%d calm, %d dancing) · %d speakers (%d broken) · %s",
				tostring(b.house.id),
				if b.panicked then "PANIC" else "partying",
				guests,
				calm,
				danced,
				#b.speakers,
				broken,
				b.music
			)
		)
	end
	return table.concat(lines, " · ")
end

-- Night debug: `career party` reports; `career party panic` ruins it; `career party resume`.
function Party.debug(d: { [string]: any })
	d.party = function(player: Player?, arg: any): string
		local a = string.lower(tostring(arg or ""))
		local b = bashes[1]
		if a == "panic" then
			if not b then
				return "no party house"
			end
			local r = player and kit.rootOf(player)
			Party.panic(b.house, if r then r.Position else nil, player, "debug")
			return "the party's ruined: " .. Party.describe()
		elseif a == "resume" then
			if not b then
				return "no party house"
			end
			resume(b)
			return "back on: " .. Party.describe()
		end
		return Party.describe()
	end
end

function Party.init(a: any, bb: any?)
	if bb ~= nil then
		Game, map = a, bb
	elseif type(a) == "table" and a.Houses ~= nil then
		map = a
	else
		Game = a
	end
	if started then
		return
	end
	started = true
	if Game and Game.Noise then
		Game.Noise.listen(function(pos: Vector3, radius: number, kind: string, source: Player?)
			if #bashes > 0 then
				heard(pos, radius, kind, source)
			end
		end)
	end
	-- The guests panicked on their own (a shooting seen, someone knocked down): the music stops too.
	Residents.onScatter(function(house: any)
		local b = bashOf(house)
		if b and not b.panicked then
			b.panicked = true
			b.panicAt = os.clock()
			setMusic(b, false)
			stopDances(b)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.5 or #bashes == 0 then
			return
		end
		acc = 0
		local t = os.clock()
		for _, b in bashes do
			local ok, err = pcall(bashTick, b, t)
			if not ok then
				warn("[Party]", err)
			end
		end
	end)
end

return Party
