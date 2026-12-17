-- ModuleScript → Client.Nights.Career.BrawlWeather
-- The town brawl's weather on screen and in the ears (Shared.Nights.Career's BRAWL_WEATHER;
-- 2026-12-17, the owner: "you can customize if you want the map to be night, day, noon, foggy,
-- rainy, thunderstorm, or hurricane ... a night time rainy hurricane battle for instance and that
-- would just be epic"). The numbers are Shared.BrawlWeather's; the pick and the lightning's
-- timing are server Career/BrawlWeather's. Everything here is this client's own picture of what
-- the server says the match has: nothing is sent, and nothing reaches a shot or a hit.
--   • The look (BrawlWeather.look): this match's time and weather together, from GameState
--     BrawlDay, BrawlTime and BrawlWeatherOn. Client Career/Session holds its sky (the sun, the
--     clouds, the stars) and client Career/World wears its grade (the air, the light), both by
--     the ways they already had for a day brawl, so both are put back by those ways too.
--   • The card (BrawlWeather.card, from Session's job board): the weather's row, under the count
--     and the time of day, the three in one column over START. The arrows are the host's.
--   • The board (BrawlWeather.words, from client Career/Brawl): "NIGHT · HURRICANE".
--   • The effects, only while a weather is on and you're in the brawl (nothing runs otherwise,
--     and it all goes the moment either stops being so):
--       rain    streaks from plates riding over the camera, a grid of tiles fixed to the ground
--               so each can be shut where there's a roof over it: none falls indoors, and from
--               a window you see it falling outside. Slanted with the wind. Splashes on the
--               ground by you. Its sound out of doors, a muffled drumming under a roof.
--       wind    a gale's loop that swells and drops, leaves and sheets of spray going by on it,
--               and (Shared.BrawlWeather's WIND_PUSH) a little carry on whoever is flying, with
--               an arrow on the brawl's board for which way.
--       lightning  the server's bolt, drawn where it says at the moment it says: the whole town
--               lit (client/Atmosphere's own strike), a jagged bolt down to the ground there,
--               and the thunder as much later as the bolt is far.
--     Fog has no effect of its own: it is all in the grade (the air's thickness and the ground
--     mist that client/Atmosphere already runs).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local W = require(ReplicatedStorage.Shared.BrawlWeather)
local Atmosphere = require(script.Parent.Parent.Parent.Atmosphere)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)
local Flight = require(script.Parent.Flight)

local Weather = {}

local player = Players.LocalPlayer
local gs = Net.gameState()
local Audio: any = nil

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FLAME = "rbxasset://textures/particles/fire_main.dds"

-- The rain's grid: GRID × GRID tiles of TILE studs, fixed to the ground and kept round the camera
-- (a tile left behind is moved ahead). LIFT studs over the camera, falling BELOW under it.
local TILE = 12
local GRID = 7
local HALF = (GRID - 1) / 2
local LIFT = 30
local BELOW = 24
local LEAD = 10 -- studs ahead of the camera the grid is centred (what you look at is what's seen)
local RECHECK = 1.5 -- seconds between two looks at whether a tile is under a roof
local SMALL = 24 -- square studs: something overhead with less of a footprint is no roof (a lamp's arm, a wire)
local ROOF = 110 -- studs up that a roof is looked for
local SPLASH_BOX = 52 -- studs: the splashes' square of ground by you
local DEBRIS_BACK = 48 -- studs upwind of the camera that leaves and spray set off from
local SOUND = 320 -- studs a second the thunder covers
local BOLT_TOP = 460 -- studs up a bolt starts
-- The Career box and a brim past it (client Career/Session's BOX and BRAWL_BRIM: where a brawl's
-- sky is held).
local BOX = {
	x0 = Shared.Origin.X - 1400,
	x1 = Shared.Origin.X + 1400,
	z0 = Shared.Origin.Z - 1400,
	z1 = Shared.Origin.Z + 1400,
}

-- The look -------------------------------------------------------------------------------------------

local current: any = nil -- this match's look (Shared.BrawlWeather's), nil for a plain night or day
local listeners: { () -> () } = {}

local function refresh()
	local time = if gs:GetAttribute("BrawlDay") == true then gs:GetAttribute("BrawlTime") else "Night"
	local look = W.look(time, gs:GetAttribute(W.Now))
	if look ~= current then
		current = look
		for _, fn in listeners do
			task.spawn(fn)
		end
	end
end

-- This match's time and weather together, or nil (Shared.BrawlWeather's look). Kept as the
-- server's attributes change: asking costs nothing.
function Weather.look(): any
	return current
end

-- What the brawl's board says of them: "NIGHT  ·  HURRICANE". Nil with the switch off.
function Weather.words(): string?
	if not W.On then
		return nil
	end
	local time = if gs:GetAttribute("BrawlDay") == true then gs:GetAttribute("BrawlTime") else "Night"
	local kind = gs:GetAttribute(W.Now)
	return string.upper(tostring(time or "Night")) .. "  ·  " .. string.upper(tostring(kind or "Clear"))
end

-- The host's pick as the server has it, for the card and the start.
function Weather.picked(): string
	local v = gs:GetAttribute(W.Pick)
	return if typeof(v) == "string" and table.find(W.Kinds, v) then v else "Clear"
end

if W.On then
	for _, name in { "BrawlDay", "BrawlTime", W.Now } do
		gs:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
end

-- The card -------------------------------------------------------------------------------------------

-- The brawl's card on the job board (client Career/Session's buildJobs), laid out for three
-- picks: the count, the time of day and the weather in one column on the right, each a word
-- between two arrows, and START under them. `o`: Session's own button maker, its click, its
-- request, the card's START and its lines, and the table its debug presses go by (`brawl "press
-- fog"`). The weather's arrows are the host's alone and each press asks the server ("Drive"
-- { career = "BrawlWeather", weather }); what's written is GameState BrawlWeather.
function Weather.card(card: Frame, o: { [string]: any })
	if not W.On then
		return
	end
	local kinds = W.Kinds
	local COL = 172 -- (wide enough for THUNDERSTORM between its arrows)
	local count, time = card:FindFirstChild("Count"), card:FindFirstChild("Time")
	local y = 0
	if count and count:IsA("GuiObject") then
		count.Size = UDim2.fromOffset(COL, 30)
		y += 34
	end
	if time and time:IsA("GuiObject") then
		time.AnchorPoint = Vector2.new(1, 0)
		time.Position = UDim2.new(1, 0, 0, y)
		time.Size = UDim2.fromOffset(COL, 30)
		y += 34
	end
	local row = Theme.new("Frame", {
		Name = "Weather",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, y),
		Size = UDim2.fromOffset(COL, 30),
		BackgroundTransparency = 1,
		Parent = card,
	})
	y += 34
	-- (The card and its panel that much taller: the column, a gap, the button.)
	local extra = math.max(0, y + 2 + 34 - (card.Size.Y.Offset - 24))
	card.Size = UDim2.new(card.Size.X.Scale, card.Size.X.Offset, 0, card.Size.Y.Offset + extra)
	local panel = card.Parent
	if panel and panel:IsA("GuiObject") then
		panel.Size = UDim2.fromOffset(panel.Size.X.Offset, panel.Size.Y.Offset + extra)
	end
	if o.go then
		o.go.Size = UDim2.fromOffset(COL, 34)
	end
	if o.blurb then
		o.blurb.Size = UDim2.new(1, -(COL + 20), 0, 50 + extra)
	end
	local label = Theme.label({
		Size = UDim2.fromScale(1, 1),
		Font = Theme.Title,
		TextSize = 18,
		Text = "",
		Parent = row,
	})
	local less = o.button(row, "<", { Name = "Less", Size = UDim2.fromOffset(26, 30) })
	local more = o.button(row, ">", {
		Name = "More",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(26, 30),
	})
	local function mine(): boolean
		return gs:GetAttribute("BrawlHost") == player.UserId
	end
	local function at(): number
		return table.find(kinds, Weather.picked()) or 1
	end
	local function draw()
		local i = at()
		label.Text = string.upper(kinds[i])
		less.Visible = mine() and i > 1
		more.Visible = mine() and i < #kinds
	end
	local function ask(to: string?)
		if to and to ~= Weather.picked() and table.find(kinds, to) and mine() then
			o.click()
			o.send("Drive", { career = "BrawlWeather", weather = to })
		end
	end
	for _, name in kinds do
		o.keys[string.lower(name)] = function()
			ask(name)
		end
	end
	less.MouseButton1Click:Connect(function()
		ask(kinds[at() - 1])
	end)
	more.MouseButton1Click:Connect(function()
		ask(kinds[at() + 1])
	end)
	gs:GetAttributeChangedSignal(W.Pick):Connect(draw)
	gs:GetAttributeChangedSignal("BrawlHost"):Connect(draw)
	draw()
end

-- The effects ----------------------------------------------------------------------------------------

type Tile = {
	part: Part,
	rain: ParticleEmitter,
	key: number?, -- which square of the ground it's over (nil: free)
	x: number,
	z: number,
	open: boolean, -- nothing overhead: it rains here
	checkAt: number,
}

local running = false
local row: any = nil -- the weather's row while running (Shared.BrawlWeather's)
local mood = 0
local step: RBXScriptConnection? = nil
local folder: Folder? = nil
local tiles: { Tile } = {}
local byKey: { [number]: Tile } = {}
local gridX, gridZ, gridY = math.huge, math.huge, math.huge
local cursor = 0
local perTile = 0
local splash: ParticleEmitter? = nil
local splashPart: Part? = nil
local leaves: ParticleEmitter? = nil
local scraps: ParticleEmitter? = nil
local sheets: ParticleEmitter? = nil
local debrisPart: Part? = nil
local sounds: { [string]: Sound } = {}
local levels: { [string]: number } = {}
local arrow: TextLabel? = nil
local windFlat = Vector3.xAxis -- the way the wind blows, flat
local fall = -Vector3.yAxis -- the way the rain falls
local under = 0 -- 0..1: the camera's under a roof
local isUnder = false
local coverAt, groundAt, statsAt, pingAt = 0, 0, 0, 0
local groundY: number? = nil
local lastPos: Vector3? = nil
local camVel = Vector3.zero
local live = false -- the camera's in the town: there's something to draw
local strikeSeen = 0
local tuned = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function ignore()
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	if folder then
		table.insert(list, folder)
	end
	local cam = workspace.CurrentCamera
	if cam then
		table.insert(list, cam)
	end
	rayParams.FilterDescendantsInstances = list
end

-- Is there a roof over `p`: something broad overhead within ROOF studs (the ground itself, for
-- a cellar or a cave). A lamp's arm, a wire or a sign is passed by, and looked past.
local function covered(p: Vector3): boolean
	local from = p
	for _ = 1, 3 do
		local hit = workspace:Raycast(from, Vector3.new(0, ROOF - (from.Y - p.Y), 0), rayParams)
		if not hit then
			return false
		end
		local part = hit.Instance
		if part:IsA("Terrain") or not part:IsA("BasePart") or part.Size.X * part.Size.Z >= SMALL then
			return true
		end
		from = hit.Position + Vector3.new(0, 0.2, 0)
	end
	return false
end

-- Open sky over the whole of a tile at the camera's height: its middle and a point toward each
-- corner. A tile that's partly under a roof is shut, so no rain comes in past a wall (and a
-- strip outside the wall, a few studs, is dry: the eaves).
local OFFS = { { 0, 0 }, { 0.35, 0.35 }, { -0.35, 0.35 }, { 0.35, -0.35 }, { -0.35, -0.35 } }
local function openSky(x: number, y: number, z: number): boolean
	for _, o in OFFS do
		if covered(Vector3.new(x + o[1] * TILE, y, z + o[2] * TILE)) then
			return false
		end
	end
	return true
end

local function seq(points: { { number } }): NumberSequence
	local kps = {}
	for _, p in points do
		table.insert(kps, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(kps)
end

local function plate(name: string, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = CFrame.new(0, -500, 0)
	p.Parent = parent
	return p
end

-- A tile's streaks. Bright on their own by night (a particle takes almost nothing from a lamp:
-- lit by the scene alone, rain vanished in the dark), paler and plainer under a day's sky.
local function drops(part: Part, R: any): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Rain"
	e.Texture = SPARK
	e.Color = ColorSequence.new(Color3.fromRGB(150, 164, 186):Lerp(Color3.fromRGB(214, 222, 232), mood))
	e.Transparency = NumberSequence.new(0.2 + 0.3 * mood)
	e.Size = NumberSequence.new(R.Size)
	e.Squash = NumberSequence.new(-R.Stretch) -- (under 0: drawn out along the way it falls)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	local life = (LIFT + BELOW) / math.cos(math.rad(R.Slant)) / (R.Speed * 1.05)
	e.Lifetime = NumberRange.new(life * 0.95, life * 1.05)
	e.Speed = NumberRange.new(R.Speed, R.Speed * 1.1)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(3, 3)
	e.LightInfluence = 0
	e.LightEmission = 1 - 0.45 * mood
	e.Rate = 0
	e.Parent = part
	return e
end

local function build(look: any)
	local R, Wi = row.Rain, row.Wind
	local f = Instance.new("Folder")
	f.Name = "BrawlWeatherFX"
	f.Parent = workspace
	folder = f
	mood = W.Times[look.time].Mood
	if R then
		perTile = R.Rate * TILE * TILE
		for i = 1, GRID * GRID do
			local part = plate("RainTile", Vector3.new(TILE, 1, TILE), f)
			tiles[i] = { part = part, rain = drops(part, R), key = nil, x = 0, z = 0, open = false, checkAt = 0 }
		end
		if R.Splash > 0 then
			local part = plate("RainSplash", Vector3.new(SPLASH_BOX, 0.2, SPLASH_BOX), f)
			local e = Instance.new("ParticleEmitter")
			e.Name = "Splash"
			e.Texture = SPARK
			e.Color = ColorSequence.new(Color3.fromRGB(130, 142, 160):Lerp(Color3.fromRGB(204, 212, 222), mood))
			e.Transparency = seq({ { 0, 0.3 + 0.2 * mood }, { 1, 1 } })
			e.Size = seq({ { 0, 0.22 }, { 1, 0.05 } })
			e.Lifetime = NumberRange.new(0.12, 0.24)
			e.Speed = NumberRange.new(3, 6)
			e.SpreadAngle = Vector2.new(60, 60)
			e.EmissionDirection = Enum.NormalId.Top
			e.Acceleration = Vector3.new(0, -60, 0)
			e.LightInfluence = 0
			e.LightEmission = 1 - 0.45 * mood
			e.Rate = 0
			e.Parent = part
			splash, splashPart = e, part
		end
		sounds.rain = Audio.loop("BrawlRain", { Volume = 0 })
		local roof = Audio.loop("BrawlRainRoof", { Volume = 0 })
		if roof then
			-- (Through a ceiling: the hiss gone, the drumming kept.)
			local eq = Instance.new("EqualizerSoundEffect")
			eq.LowGain = 2
			eq.MidGain = -4
			eq.HighGain = -16
			eq.Parent = roof
			sounds.roof = roof
		end
	end
	if Wi then
		if Wi.Leaves > 0 or Wi.Sheets > 0 then
			local part = plate("WindPlate", Vector3.new(76, 34, 1), f)
			debrisPart = part
			-- Leaves and scraps, tumbling by: slower than the spray, big enough to see go past.
			-- (The game has no leaf's picture and none was uploaded: the engine's own flame,
			-- squashed thin and dulled, reads as one; its sparkle, tried, read as a star.)
			local function tumbling(name: string, texture: string, color: Color3, size: number): ParticleEmitter
				local e = Instance.new("ParticleEmitter")
				e.Name = name
				e.Texture = texture
				e.Color = ColorSequence.new(color)
				e.Transparency = seq({ { 0, 1 }, { 0.08, 0.05 }, { 0.9, 0.1 }, { 1, 1 } })
				e.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, size, size * 0.3),
					NumberSequenceKeypoint.new(1, size, size * 0.3),
				})
				e.Squash = NumberSequence.new(0.8)
				e.Lifetime = NumberRange.new(1.6, 2.3)
				e.Speed = NumberRange.new(Wi.Speed * 0.42, Wi.Speed * 0.68)
				e.EmissionDirection = Enum.NormalId.Front
				e.SpreadAngle = Vector2.new(9, 9)
				e.Acceleration = Vector3.new(0, -5, 0)
				e.Rotation = NumberRange.new(0, 360)
				e.RotSpeed = NumberRange.new(-420, 420)
				e.LightInfluence = 0.35 + 0.65 * mood -- (by night something of their own, or they're black)
				e.LightEmission = 0
				e.Rate = 0
				e.Parent = part
				return e
			end
			leaves = tumbling("Leaves", FLAME, Color3.fromRGB(134, 150, 78), 1)
			scraps = tumbling("Scraps", FLAME, Color3.fromRGB(170, 130, 70), 0.85)
			-- Sheets of spray: the rain blown flat, pale, fast.
			local s = Instance.new("ParticleEmitter")
			s.Name = "Sheets"
			s.Texture = SMOKE
			s.Color = ColorSequence.new(Color3.fromRGB(118, 128, 146):Lerp(Color3.fromRGB(214, 220, 228), mood))
			s.Transparency = seq({ { 0, 1 }, { 0.2, 0.8 }, { 0.75, 0.86 }, { 1, 1 } })
			s.Size = seq({ { 0, 9 }, { 1, 17 } })
			s.Lifetime = NumberRange.new(1, 1.4)
			s.Speed = NumberRange.new(Wi.Speed * 0.6, Wi.Speed * 0.95)
			s.EmissionDirection = Enum.NormalId.Front
			s.SpreadAngle = Vector2.new(5, 5)
			s.Rotation = NumberRange.new(0, 360)
			s.RotSpeed = NumberRange.new(-20, 20)
			s.LightInfluence = 0.5
			s.LightEmission = 0.3 * (1 - mood)
			s.Rate = 0
			s.Parent = part
			sheets = s
		end
		sounds.gale = Audio.loop("BrawlGale", { Volume = 0, PlaybackSpeed = Wi.Pitch })
		if Wi.Roar > 0 then
			sounds.roar = Audio.loop("BrawlGaleRoar", { Volume = 0, PlaybackSpeed = 0.26 })
		end
	end
end

local function unbuild()
	for _, s in sounds do
		s:Stop()
		s:Destroy()
	end
	table.clear(sounds)
	table.clear(levels)
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(tiles)
	table.clear(byKey)
	gridX, gridZ, gridY = math.huge, math.huge, math.huge
	splash, splashPart, leaves, scraps, sheets, debrisPart = nil, nil, nil, nil, nil, nil
	if arrow then
		arrow:Destroy()
		arrow = nil
	end
	Flight.drift = nil
	under, isUnder, groundY, lastPos = 0, false, nil, nil
	camVel = Vector3.zero
end

-- A sound's volume eased to `want` (paused at nothing: no loop runs unheard).
local function volume(name: string, want: number, dt: number)
	local s = sounds[name]
	if not s then
		return
	end
	local v = (levels[name] or 0) + (want - (levels[name] or 0)) * math.min(1, dt * 3)
	levels[name] = v
	s.Volume = v
	if v < 0.003 then
		if s.IsPlaying then
			s:Pause()
		end
	elseif not s.IsPlaying then
		s:Resume()
	end
end

-- Where a tile's plate rides: LIFT over the camera's height, upwind by as much as the rain will
-- drift on its way down to it, tipped so its underside faces the way the rain falls.
local function place(tile: Tile, camY: number)
	local back = -windFlat * (LIFT * math.tan(math.acos(math.clamp(-fall.Y, 0.2, 1))))
	local at = Vector3.new(tile.x, camY + LIFT, tile.z) + back
	local right = windFlat:Cross(Vector3.yAxis)
	tile.part.CFrame = CFrame.fromMatrix(at, right, -fall)
end

local function rate(tile: Tile)
	tile.rain.Rate = if live and tile.open then perTile else 0
end

-- The grid kept round `center`: tiles left behind are moved to the squares come into reach, each
-- looked at once as it lands and again every RECHECK seconds (a roof blown off, the camera gone
-- up past one).
local function grid(center: Vector3, camY: number, t: number)
	local cx, cz = math.floor(center.X / TILE + 0.5), math.floor(center.Z / TILE + 0.5)
	if cx ~= gridX or cz ~= gridZ then
		gridX, gridZ = cx, cz
		local want: { [number]: boolean } = {}
		for dx = -HALF, HALF do
			for dz = -HALF, HALF do
				want[(cx + dx + 4096) * 8192 + (cz + dz + 4096)] = true
			end
		end
		local free: { Tile } = {}
		for _, tile in tiles do
			if tile.key and not want[tile.key] then
				byKey[tile.key] = nil
				tile.key = nil
			end
			if not tile.key then
				table.insert(free, tile)
			end
		end
		ignore()
		for dx = -HALF, HALF do
			for dz = -HALF, HALF do
				local key = (cx + dx + 4096) * 8192 + (cz + dz + 4096)
				if not byKey[key] then
					local tile = table.remove(free)
					if not tile then
						break
					end
					tile.key = key
					tile.x, tile.z = (cx + dx) * TILE, (cz + dz) * TILE
					tile.open = openSky(tile.x, camY, tile.z)
					tile.checkAt = t + RECHECK * (0.5 + math.random())
					byKey[key] = tile
					place(tile, camY)
					rate(tile)
				end
			end
		end
	end
	if math.abs(camY - gridY) > 1.5 then
		gridY = camY
		for _, tile in tiles do
			if tile.key then
				place(tile, camY)
			end
		end
	end
	for _ = 1, 2 do
		cursor = cursor % #tiles + 1
		local tile = tiles[cursor]
		if tile.key and t >= tile.checkAt then
			tile.checkAt = t + RECHECK
			tile.open = openSky(tile.x, camY, tile.z)
		end
		rate(tile)
	end
end

-- The wind's arrow on the brawl's board (client Career/Brawl's panel), at the right of its line
-- for the time and the weather: which way the wind blows as you look, up being ahead.
local function arrowFor(): TextLabel?
	if arrow and arrow.Parent then
		return arrow
	end
	local gui = player:FindFirstChild("PlayerGui")
	local board = gui and gui:FindFirstChild("CareerBrawl")
	local panel = board and board:FindFirstChild("Board")
	if not panel then
		return nil
	end
	local a = Theme.label({
		Name = "Wind",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 27),
		Size = UDim2.fromOffset(64, 14),
		Font = Theme.Bold,
		TextSize = 11,
		TextColor3 = Theme.Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "WIND",
		Parent = panel,
	})
	Theme.label({
		Name = "Way",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		Font = Theme.Bold,
		TextSize = 15,
		TextColor3 = Theme.Colors.Text,
		Text = "↑",
		Parent = a,
	})
	arrow = a
	return a
end

-- A bolt from the cloud down to `foot`: a jagged line of bright blocks and a fork or two, there
-- for a third of a second with a stutter in it. Seen by whoever looks that way; it lights
-- nothing itself (the flash is the whole sky's) and it touches nothing.
local function bolt(foot: Vector3, seed: number, from: Vector3)
	local f = folder
	if not f then
		return
	end
	local rng = Random.new(seed)
	local model = Instance.new("Model")
	model.Name = "Bolt"
	local wide = math.clamp((foot - from).Magnitude / 150, 1.4, 7) -- (thicker far off: still a line)
	local function line(a: Vector3, b: Vector3, w: number)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(226, 234, 255)
		p.Size = Vector3.new(w, w, (b - a).Magnitude + w * 0.5)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
		p.Parent = model
	end
	local function run(a: Vector3, b: Vector3, n: number, sway: number, w: number): { Vector3 }
		local points = { a }
		for i = 1, n - 1 do
			local k = i / n
			local s = sway * (1 - k * 0.5)
			table.insert(points, a:Lerp(b, k) + Vector3.new(rng:NextNumber(-s, s), 0, rng:NextNumber(-s, s)))
		end
		table.insert(points, b)
		for i = 1, #points - 1 do
			line(points[i], points[i + 1], w)
		end
		return points
	end
	local top = foot + Vector3.new(rng:NextNumber(-70, 70), BOLT_TOP, rng:NextNumber(-70, 70))
	local spine = run(top, foot, 11, 26, wide)
	for _ = 1, 2 do
		local at = spine[rng:NextInteger(3, 7)]
		local out = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
		out = if out.Magnitude > 0.05 then out.Unit else Vector3.xAxis
		run(at, at + out * rng:NextNumber(50, 110) - Vector3.new(0, rng:NextNumber(70, 130), 0), 4, 12, wide * 0.55)
	end
	model.Parent = f
	local function show(k: number)
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				p.Transparency = k
			end
		end
	end
	task.delay(0.07, show, 1)
	task.delay(0.13, show, 0.15)
	task.delay(0.24, show, 0.6)
	task.delay(0.34, function()
		model:Destroy()
	end)
end

-- The server's next bolt (GameState BrawlStrike): at its moment the whole town is lit, the bolt
-- stands where it came down, and the thunder follows by how far off that is.
local function onStrike()
	local raw = gs:GetAttribute(W.Strike)
	if not running or typeof(raw) ~= "string" or not row or not row.Lightning then
		return
	end
	local n, when, x, z, power = string.match(raw, "^(%d+) ([%d%.]+) (%-?%d+) (%-?%d+) ([%d%.]+)$")
	local id = tonumber(n)
	if not id or id == strikeSeen then
		return
	end
	strikeSeen = id
	local wait = (tonumber(when) or 0) - workspace:GetServerTimeNow()
	if wait < -0.75 then
		return -- (read late, a joiner's: that one's gone)
	end
	local was = row
	task.delay(math.max(0, wait), function()
		local cam = workspace.CurrentCamera
		if not running or row ~= was or not cam or not live then
			return
		end
		local from = cam.CFrame.Position
		local foot = Vector3.new(tonumber(x) or from.X, groundY or 0, tonumber(z) or from.Z)
		local away = ((foot - from) * Vector3.new(1, 0, 1)).Magnitude
		local near = 1 - math.clamp(away / 900, 0, 1)
		Atmosphere.strike((tonumber(power) or 1) * (0.7 + 0.3 * near))
		pingAt = os.clock()
		bolt(foot, id, from)
		task.delay(math.clamp(away / SOUND, 0.25, 4.5), function()
			if running and Audio then
				Audio.play("Thunder", {
					Volume = (0.45 + 0.75 * near) * (1 - 0.35 * under),
					PlaybackSpeed = 0.82 + 0.26 * near,
				})
			end
		end)
	end)
end

local function inBox(p: Vector3): boolean
	return p.X > BOX.x0 and p.X < BOX.x1 and p.Z > BOX.z0 and p.Z < BOX.z1
end

local function frame(dt: number)
	local cam = workspace.CurrentCamera
	if not cam or not row then
		return
	end
	local t = os.clock()
	local pos = cam.CFrame.Position
	local R, Wi = row.Rain, row.Wind
	local was = live
	live = inBox(pos)
	if was ~= live then
		for _, tile in tiles do
			rate(tile)
		end
	end
	-- How fast the camera's going (the rain's laid where it will be, not where it was).
	if lastPos and dt > 0 then
		local v = (pos - lastPos) / dt
		if v.Magnitude < 400 then -- (a jump of the camera's is no speed)
			camVel += (v - camVel) * math.min(1, dt * 6)
		end
	end
	lastPos = pos
	-- Under a roof?
	if t >= coverAt then
		coverAt = t + 0.25
		ignore()
		isUnder = live and covered(pos)
	end
	under += ((if isUnder then 1 else 0) - under) * math.min(1, dt * 5)
	-- The wind's way and the rain's.
	local deg = tonumber(gs:GetAttribute(W.Wind)) or 0
	windFlat = Vector3.new(math.cos(math.rad(deg)), 0, math.sin(math.rad(deg)))
	local slant = math.rad(if R then R.Slant else 0)
	local newFall = -Vector3.yAxis * math.cos(slant) + windFlat * math.sin(slant)
	if (newFall - fall).Magnitude > 1e-3 then
		fall = newFall
		gridY = math.huge -- (every plate set again)
	end
	local ahead = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
	ahead = if ahead.Magnitude > 0.1 then ahead.Unit * LEAD else Vector3.zero
	if R then
		local drop = LIFT / (R.Speed * math.cos(slant)) -- (seconds from a plate down to the camera)
		grid(pos + ahead + camVel * Vector3.new(1, 0, 1) * drop, pos.Y, t)
		-- The ground by you, for the splashes.
		if t >= groundAt then
			groundAt = t + 0.25
			local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -60, 0), rayParams)
			groundY = if hit then hit.Position.Y else nil
		end
		if splash and splashPart then
			local gy = groundY
			local on = live and gy ~= nil and not isUnder and pos.Y - gy < 40
			if on and gy then
				splashPart.CFrame = CFrame.new(pos.X + ahead.X, gy + 0.15, pos.Z + ahead.Z)
			end
			splash.Rate = if on then R.Splash * SPLASH_BOX * SPLASH_BOX else 0
		end
		volume("rain", if live then R.Volume * (1 - under) else 0, dt)
		volume("roof", if live then R.Roof * under else 0, dt)
	end
	if Wi then
		-- The gale swells and drops; under a roof it's the same wind through the walls.
		local gust = math.clamp(0.8 + math.noise(t * 0.33, 3.1) * 0.7, 0.45, 1.25)
		local out = 1 - 0.55 * under
		volume("gale", if live then Wi.Volume * gust * out else 0, dt)
		volume("roar", if live then Wi.Roar * gust * out else 0, dt)
		local gale = sounds.gale
		if gale then
			gale.PlaybackSpeed = Wi.Pitch * (0.92 + 0.16 * gust)
		end
		if debrisPart and leaves and scraps and sheets then
			local at = pos + camVel * 0.4 - windFlat * DEBRIS_BACK + Vector3.new(0, 5, 0)
			debrisPart.CFrame = CFrame.lookAt(at, at + windFlat)
			local blowing = live and not isUnder
			leaves.Rate = if blowing then Wi.Leaves * gust * 0.6 else 0
			scraps.Rate = if blowing then Wi.Leaves * gust * 0.4 else 0
			sheets.Rate = if blowing then Wi.Sheets * gust else 0
		end
		if W.Push and Wi.Push > 0 then
			local a = arrowFor()
			local way = if a then a:FindFirstChild("Way") else nil
			if way and way:IsA("GuiObject") then
				local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
				local right = cam.CFrame.RightVector * Vector3.new(1, 0, 1)
				way.Rotation = math.deg(math.atan2(windFlat:Dot(right), windFlat:Dot(look)))
			end
		end
	end
	-- (client/Atmosphere has strikes of its own in a grade with lightning in it, at its own
	-- times: each of ours puts its next one off, and so does this, a strike of no strength.)
	if row.Lightning and t - pingAt > 12 then
		pingAt = t
		Atmosphere.strike(0)
	end
	if t >= statsAt and folder then
		statsAt = t + 0.5
		local open, held = 0, 0
		for _, tile in tiles do
			if tile.key then
				held += 1
				open += if tile.open then 1 else 0
			end
		end
		folder:SetAttribute("Look", current and current.key)
		folder:SetAttribute("Tiles", held)
		folder:SetAttribute("Open", open)
		folder:SetAttribute("Under", isUnder)
		folder:SetAttribute("Live", live)
	end
end

local function stop()
	if not running then
		return
	end
	running = false
	row = nil
	if step then
		step:Disconnect()
		step = nil
	end
	unbuild()
end

local function start(look: any)
	stop()
	running = true
	row = look.row
	live = false
	coverAt, groundAt, statsAt = 0, 0, 0
	build(look)
	if row.Lightning then
		pingAt = os.clock()
		Atmosphere.strike(0) -- (see `frame`)
	end
	local Wi = row.Wind
	if W.Push and Wi and Wi.Push > 0 then
		-- Shared.BrawlWeather's WIND_PUSH: what the air adds to a flight's own speed (client
		-- Career/Flight), `above` studs over the ground. Nothing near the ground or under a roof.
		Flight.drift = function(above: number): Vector3
			return windFlat * (Wi.Push * math.clamp((above - 3) / 12, 0, 1) * (1 - under))
		end
	end
	step = RunService.RenderStepped:Connect(frame)
	onStrike()
end

-- Is there weather to draw, for you: a match with one that falls, blows or strikes (fog is all
-- in the grade: nothing runs here for it), and you in the Career round.
local function wanted(): any
	local look = current
	local status = player:GetAttribute("Status")
	if
		look
		and look.row
		and (look.row.Rain or look.row.Wind or look.row.Lightning)
		and gs:GetAttribute("Mode") == "Career"
		and status ~= nil
		and status ~= "Lobby"
	then
		return look
	end
	return nil
end

local shownFor: any = nil
local function update()
	local look = wanted()
	if look ~= shownFor then
		shownFor = look
		if look then
			start(look)
		else
			stop()
		end
	end
end

-- Studio's `weather tune`: the server's list of what was changed, applied here to this client's
-- own copy of the tables, in order, each once.
local function retune()
	local raw = gs:GetAttribute(W.Tune)
	if typeof(raw) ~= "string" or not RunService:IsStudio() then
		return
	end
	local list = string.split(raw, ";")
	for i = tuned + 1, #list do
		local path, value = string.match(list[i], "^(.-)=(.+)$")
		if path and value then
			W.tune(path, value)
		end
		tuned = i
	end
	tuned = math.max(0, #list - 1) -- (the last is empty: the list ends with a ";")
	current = nil
	refresh()
end

function Weather.init(ctx: any)
	if not W.On then
		return
	end
	Audio = ctx.Audio
	table.insert(listeners, update)
	gs:GetAttributeChangedSignal("Mode"):Connect(update)
	player:GetAttributeChangedSignal("Status"):Connect(update)
	gs:GetAttributeChangedSignal(W.Strike):Connect(onStrike)
	gs:GetAttributeChangedSignal(W.Tune):Connect(retune)
	retune()
	update()
end

return Weather
