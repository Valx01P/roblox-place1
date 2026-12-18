-- ModuleScript → Client.CineView
-- The cinematic view: a third stop on the view key (client/Avatar.toggleView: first person, third
-- person, cinematic, back to first). 2026-12-17, the owner, of the town brawl and its big guns:
-- "ideally, we can change the camera angle to a version where in third person we can see
-- ourselves from a distance shooting at an angle, so we can see the lasers we're shooting, like
-- it'd be a cool angle", and "maybe make that some button, like the one we use to go into third
-- person, it has to toggle thru this mode as well, some cinematic mode".
--
--   • The lens stands DIST studs from you, off to your right and a little behind and above, and
--     looks ACROSS your aim (TURN): you stand in the left of the picture (AT), seen from the side
--     and behind, and the line you fire down runs away across the middle of it to the right. Its
--     place is worked out whole from where you are and where you aim in this frame, with nothing
--     trailing behind, so it keeps up at any speed (a broom's 212 studs/s). Aim up or down and it
--     tips with you, by FOLLOW of the way.
--   • You still play in it. Underneath, the game's own camera is the over-the-shoulder one, never
--     drawn: the mouse turns it as ever, moving and flying go by it, and a click is aimed by it
--     exactly as in third person (client/Gun: from your head, the way it looks). So nothing a
--     click sends the server changes. Only the drawing does: the far lens is put into the camera
--     after every script has had its frame (RunService.PreRender, which fires after every render
--     step and every RenderStepped) and the game's own is put back once the frame is drawn
--     (PreAnimation, and a render step at First in case that never came). Seen 2026-12-17: a
--     camera left in place steers a flier by the lens, and the engine turns your body to face
--     the way the lens looks while it draws; so client/Avatar turns your body to your aim itself
--     while this is on.
--   • What still runs with the lens in the camera (seen 2026-12-17, in this order: the frame is
--     drawn, then what the server sent is handled, then PreAnimation): the handlers of the
--     server's events and of the attributes it changes. So the game's own camera is put back at
--     the first of those too: Net.Event's, the player's attributes, GameState's (the newest
--     connection runs first, and AttributeChanged before a named attribute's signal). A handler
--     of anything else the server changes (an instance added, a property) can still read the
--     lens in a frame where none of those came first: one that needs the game's own camera
--     calls CineView.back() (client/Avatar's limpView does).
--   • What you aim by: the middle of the screen is no longer your aim, so the crosshair is off
--     (client/Avatar's ShoulderView) and with a gun in hand there is a thin line from you down
--     your aim and a small ring where it ends: where a shot fired now would land (the same ray
--     client/Gun casts on a click, as far as the gun reaches).
--   • Walls and the ground: a ray from you to the lens; where something solid is in the way the
--     lens comes in along its own line to just short of it (at once; it eases back out), never
--     nearer than NEAR. A post, a trunk or a rail (narrower than THIN both ways across) and
--     anything that moves (a body, a car) is looked past. A second ray straight down from the
--     lens keeps it CLEAR over whatever is under it, unless that would put something solid
--     between you and it.
--   • Your own shots: with the lens far off, client Career/BrawlGuns and BrawlWeird draw your own
--     beams, flashes and charges whole, as anybody else's (Avatar.isCinematic).
--   • Marks on the screen (UI/Markers.project: the job's, the crew's) are placed through the lens
--     the frame is drawn from: CineView.toViewport.
-- A frame of it: a ray from you to the lens (up to three where posts stand between), one down
-- under it (and one more while it's raised), one down your aim with a gun in hand; a line's two
-- ends and a ring moved. Nothing runs, and nothing is connected, while it's off.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local CineView = {}

-- THE SWITCH (2026-12-17, the owner's words above). false: the view key flips first person and
-- third as it always did, your own shots are drawn as they always were, and nothing here runs.
local CINEMATIC_VIEW = true
-- Where the key stops on it. The owner asked for it for the brawl first, and then, the same day:
-- "cinematic view should also be allowed in the regular heist mode". true: wherever the view key
-- works (a heist, base camp, the lobby, a town brawl). Indoors a lens this far out is pulled in
-- by every wall, down to NEAR. `false`: a town brawl only (the player's Brawl attribute).
local CINEMATIC_ANYWHERE = true

local DIST = 30 -- studs from you to the lens
local NEAR = 2.2 -- ...and no nearer, whatever's in the way (client/Avatar's AIM_NEAR)
local TURN = math.rad(34) -- how far left of your aim the lens looks: your line of fire runs off to the right
local TILT = math.rad(-10) -- its pitch with your aim level (a little down on you)...
-- ...and how much of your aim's pitch it takes. (0.75: aimed 75 degrees up, where your aim ends is
-- still in the picture; at 0.5 it left the top of it past 40.)
local FOLLOW = 0.75
-- Where you stand in the picture: shares of half its width and half its height from the middle
-- (x to the right, y up).
local AT = Vector2.new(-0.36, -0.2)
local MARGIN = 1.2 -- studs it stops short of what's in the way
local CLEAR = 1.5 -- studs it keeps over what's under it
local EASE = 3 -- how fast it goes back out once the way is clear (a second; in, it's at once)
-- Studs: a thing in the way that's narrower than this both ways across is looked past. (The town's
-- trunks and posts are 1.4 across at the most; a house's wall is laid in strips 1.8 high and up.)
local THIN = 1.6
local REACH = 300 -- studs the aim line runs with something in hand that says no range of its own
local LINE_FROM = 3 -- studs out from your head that the aim line starts (clear of your arms)
local RING = 18 -- px across the ring where your aim ends
local COLOR = Color3.fromRGB(255, 244, 214)

local STUDIO = RunService:IsStudio()
local player = Players.LocalPlayer
local gs = Net.gameState()

-- The row for UI/KeyList (its one row for the view key): what the key does where you are.
CineView.KeyRow = { 1, "foot", "V / T", "D-pad up", "1st / 3rd person" }

local live = false -- this frame is drawn from the far lens
local drawn: CFrame? = nil -- the far lens for this frame, till it's been put in
local lensAt: Vector3? = nil -- where the far lens is, while the picture is drawn from it
local saved: CFrame? = nil -- the game's own camera, while the far lens is in it for the draw
local savedIn: Camera? = nil
local held = DIST -- studs out the lens is now
local lift = 0 -- ...and how far it's been raised off what's under it
local conns: { RBXScriptConnection } = {}
local bound = false
local BACK_STEP = "GigglesCineBack"

local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.IgnoreWater = true
sightParams.RespectCanCollide = true
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.IgnoreWater = true
local paramsFor: Model? = nil

-- What you aim by: made the first time the view is on, kept for the session.
local aim: { gui: ScreenGui, ring: Frame, part: Part, a0: Attachment, a1: Attachment, beam: Beam }? = nil

-- (Studio only: what a frame of it costs, for a test to read. Nothing outside Studio.)
local cost = { sum = 0, n = 0, at = 0 }

-- May the view key stop on it, here and now?
function CineView.offered(): boolean
	return CINEMATIC_VIEW and (CINEMATIC_ANYWHERE or player:GetAttribute("Brawl") == true)
end

-- Is this frame drawn from the far lens?
function CineView.live(): boolean
	return live
end

-- Where the picture is looked at from: the far lens while it's on (whichever of the two is in
-- the camera at this moment), `cam`'s own place otherwise. For what's sized by how far it is
-- from the eye (client/Trails: a shot's line is a few pixels wide from wherever it's seen).
function CineView.eye(cam: Camera): Vector3
	local at = lensAt
	return if live and at then at else cam.CFrame.Position
end

-- Where a world point is on the screen, as Camera:WorldToViewportPoint says it (x and y in px,
-- z studs ahead; and whether that's in the picture), through the lens this frame is drawn from:
-- the far one while it's on, `cam`'s own otherwise.
function CineView.toViewport(cam: Camera, at: Vector3): (Vector3, boolean)
	local lens = drawn
	if not lens then
		return cam:WorldToViewportPoint(at)
	end
	local view = cam.ViewportSize
	local p = lens:PointToObjectSpace(at)
	local ahead = -p.Z
	local depth = if math.abs(ahead) < 1e-3 then 1e-3 else ahead
	local ty = math.tan(math.rad(cam.FieldOfView) / 2)
	local tx = ty * view.X / math.max(view.Y, 1)
	local x = view.X / 2 * (1 + p.X / (depth * tx))
	local y = view.Y / 2 * (1 - p.Y / (depth * ty))
	return Vector3.new(x, y, ahead), ahead > 0 and x >= 0 and x <= view.X and y >= 0 and y <= view.Y
end

-- Something a ray met between you and the lens: does it stop the lens (the ground, a wall, a
-- roof), or is it looked past (a post, a trunk, a rail; anything that moves)?
local function solid(part: Instance): boolean
	if part:IsA("Terrain") then
		return true
	end
	if not part:IsA("BasePart") or not part.Anchored then
		return false
	end
	local s = part.Size
	local least = math.min(s.X, s.Y, s.Z)
	local mid = s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) - least
	-- (Looked past: narrow both ways across, and about as deep as it's wide. A flat strip of a
	-- wall, 0.4 by 1, is not a post.)
	return mid >= THIN or mid > least * 2
end

local function swapIn()
	local lens = drawn
	drawn = nil
	local cam = workspace.CurrentCamera
	if lens and cam and live then
		saved, savedIn = cam.CFrame, cam
		cam.CFrame = lens
	end
end

local function swapOut()
	local back, cam = saved, savedIn
	saved, savedIn = nil, nil
	if back and cam and cam.Parent then
		cam.CFrame = back
	end
end

-- The game's own camera, back in the camera now if the far lens is still in it (the frame's
-- drawn by then): for anything that reads the camera between the draw and PreAnimation.
function CineView.back()
	swapOut()
end

local function build()
	local into = player:FindFirstChildOfClass("PlayerGui")
	local cam = workspace.CurrentCamera
	if not into or not cam then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "CineAim"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Size = UDim2.fromOffset(RING, RING)
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.Visible = false
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = ring
	local edge = Instance.new("UIStroke")
	edge.Color = COLOR
	edge.Thickness = 1.5
	edge.Transparency = 0.1
	edge.Parent = ring
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(3, 3)
	dot.BackgroundColor3 = COLOR
	dot.BorderSizePixel = 0
	dot.Parent = ring
	-- (A dark rim round both, so they read over a lit street and a white beam alike.)
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.new(0, 0, 0)
	rim.Thickness = 1
	rim.Transparency = 0.45
	rim.Parent = dot
	ring.Parent = gui
	gui.Parent = into
	-- The line down your aim: yours alone (under the camera: never seen by anyone else).
	local part = Instance.new("Part")
	part.Name = "CineAimLine"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = CFrame.new(0, 30000, 0)
	local a0 = Instance.new("Attachment")
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Parent = part
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Color = ColorSequence.new(COLOR)
	beam.LightEmission = 0.4
	beam.LightInfluence = 0
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.02, 0.4),
		NumberSequenceKeypoint.new(1, 0.6),
	})
	beam.Width0 = 0.1
	beam.Width1 = 0.1
	beam.Enabled = false
	beam.Parent = part
	part.Parent = cam
	aim = { gui = gui, ring = ring, part = part, a0 = a0, a1 = a1, beam = beam }
	return aim
end

local function hideAim()
	local a = aim
	if a then
		a.ring.Visible = false
		a.beam.Enabled = false
	end
end

-- A frame of it (client/Avatar's render step, after the game's own camera has moved): `cam` is
-- the game's own camera, over `character`'s shoulder; `head`: where a shot starts.
function CineView.step(cam: Camera, character: Model, head: BasePart?, dt: number)
	local t0 = os.clock()
	if not live then
		live = true
		held, lift = DIST, 0
		player:SetAttribute("CinematicView", true) -- (local only: never replicates)
	end
	if not bound then
		bound = true
		table.insert(conns, RunService.PreRender:Connect(swapIn))
		table.insert(conns, RunService.PreAnimation:Connect(swapOut))
		-- (Between those two the server's news is handled: back at the first of it. See the top.)
		table.insert(conns, Net.Event.OnClientEvent:Connect(swapOut))
		table.insert(conns, player.AttributeChanged:Connect(swapOut))
		table.insert(conns, gs.AttributeChanged:Connect(swapOut))
		RunService:BindToRenderStep(BACK_STEP, Enum.RenderPriority.First.Value, swapOut)
	end
	if paramsFor ~= character then
		paramsFor = character
		sightParams.FilterDescendantsInstances = { character }
		aimParams.FilterDescendantsInstances = { character }
	end
	local own = cam.CFrame
	local look = own.LookVector
	local focus = cam.Focus.Position
	local yaw = math.atan2(-look.X, -look.Z)
	local pitch = math.asin(math.clamp(look.Y, -1, 1))
	local rot = CFrame.Angles(0, yaw + TURN, 0) * CFrame.Angles(TILT + FOLLOW * pitch, 0, 0)
	local view = cam.ViewportSize
	local ty = math.tan(math.rad(cam.FieldOfView) / 2)
	local tx = ty * view.X / math.max(view.Y, 1)
	-- (From you out to the lens: back along the line through your place in the picture.)
	local out = -rot:VectorToWorldSpace(Vector3.new(AT.X * tx, AT.Y * ty, -1).Unit)
	-- What's in the way.
	local limit = DIST
	local from, left = focus, DIST
	for n = 1, 3 do
		local hit = workspace:Raycast(from, out * left, sightParams)
		if not hit then
			break
		end
		local gone = (hit.Position - from).Magnitude
		-- (Past two posts already: whatever the third ray meets stops it, so that nothing solid
		-- is ever left between you and the lens.)
		if n == 3 or solid(hit.Instance) then
			limit = math.max(DIST - left + gone - MARGIN, NEAR)
			break
		end
		left -= gone + 0.05
		if left <= 0.1 then
			break
		end
		from = hit.Position + out * 0.05
	end
	held = if limit <= held then limit else held + (limit - held) * math.min(1, dt * EASE)
	local at = focus + out * held
	-- What's under it. (Looked for from the lens itself, not from over it: a ray begun a stud
	-- higher found the roof the lens was UNDER, in the back of the truck or under a porch, and
	-- raised it through that roof to where you can't be seen: 2026-12-17, beside the truck.)
	local under = workspace:Raycast(at, Vector3.new(0, -CLEAR, 0), sightParams)
	local want = if under and solid(under.Instance) then math.max(0, under.Position.Y + CLEAR - at.Y) else 0
	lift = if want >= lift then want else lift + (want - lift) * math.min(1, dt * EASE)
	if lift > 0 then
		-- (...and never raised to where something solid stands between you and it.)
		local seen = workspace:Raycast(focus, at + Vector3.new(0, lift, 0) - focus, sightParams)
		if seen and solid(seen.Instance) then
			lift = 0
		end
	end
	local lens = rot + (at + Vector3.new(0, lift, 0))
	drawn = lens
	lensAt = lens.Position
	-- What you aim by.
	local id = player:GetAttribute("Equipped")
	local gun = if typeof(id) == "string" then Config.Guns[id] else nil
	local a = aim
	if a and not a.gui.Parent then
		a.part:Destroy() -- (the screen's been cleared from under it: made again)
		aim, a = nil, nil
	end
	if gun and head then
		a = a or build()
	else
		hideAim()
		a = nil
	end
	if a and head then
		if a.part.Parent ~= cam then
			a.part.Parent = cam -- (a new camera)
		end
		-- (client/Gun.fire's own line: the camera's, from where it passes your head.)
		local start = own.Position + look * math.max(0, (head.Position - own.Position):Dot(look))
		local reach = if gun and typeof(gun.Range) == "number" then gun.Range else REACH
		local hit = workspace:Raycast(start, look * reach, aimParams)
		local stop = if hit then hit.Position else start + look * reach
		local len = (stop - start).Magnitude
		a.a0.WorldPosition = start + look * math.min(LINE_FROM, len * 0.5)
		a.a1.WorldPosition = stop
		-- (As wide as a pixel or so wherever it ends, however far that is.)
		a.beam.Width1 = math.clamp((stop - lens.Position).Magnitude * 0.004, 0.1, 6)
		a.beam.Enabled = true
		local p, on = CineView.toViewport(cam, stop)
		a.ring.Visible = on
		if on then
			a.ring.Position = UDim2.fromOffset(p.X, p.Y)
		end
	end
	if STUDIO then
		-- (What a test reads: local attributes, never replicated.)
		cost.sum += os.clock() - t0
		cost.n += 1
		if t0 - cost.at >= 0.5 then
			player:SetAttribute("CineStepMicros", math.floor(cost.sum / cost.n * 1e6 + 0.5))
			player:SetAttribute("CineDist", math.floor(held * 10 + 0.5) / 10)
			player:SetAttribute("CineLift", math.floor(lift * 10 + 0.5) / 10)
			player:SetAttribute("CineLens", lens)
			cost.sum, cost.n, cost.at = 0, 0, t0
		end
	end
end

-- Not drawn from it any more (the key moved on, a seat, down, the brawl's over): the game's own
-- camera is the picture again, and nothing here runs till the next CineView.step.
function CineView.stop()
	if not live and not bound then
		return
	end
	live = false
	drawn = nil
	lensAt = nil
	swapOut()
	if bound then
		bound = false
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
		RunService:UnbindFromRenderStep(BACK_STEP)
	end
	hideAim()
	player:SetAttribute("CinematicView", nil)
end

if CINEMATIC_VIEW then
	-- (UI/KeyList reads its rows again when the Brawl attribute moves: the row says the third stop
	-- by then.)
	local function say()
		CineView.KeyRow[5] = if CineView.offered() then "1st / 3rd / cinematic" else "1st / 3rd person"
	end
	player:GetAttributeChangedSignal("Brawl"):Connect(say)
	say()
end

return CineView
