-- Everything that happens *to* you: the intro, jumpscares, getting caught, getting slapped,
-- hiding in a locker, the phone call, escaping, and the results screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Theme)
local Cutscene = require(script.Parent.Parent.Cutscene)

local Scares = {}

local player = Players.LocalPlayer
local deps
local gui: ScreenGui
local faceRoot: Frame
local blackout: Frame
local blackoutText: TextLabel
local blackoutSub: TextLabel
local dialog: Frame
local dialogText: TextLabel
local results: Frame
local resultsTitle: TextLabel
local resultsSub: TextLabel
local resultsList: Frame
local hiddenConn: RBXScriptConnection? = nil
-- The intro card is holding black for a night's opening cutscene (Config OpensWithCutscene).
local introToken = 0
local holdingIntro = false
local cameraLocked = false

-- The jumpscare: the teacher's face, right up against yours ------------------------------------
-- A local copy of the teacher's still figure (ReplicatedStorage.LobbyWatcher, server Map) held in
-- front of the camera for a moment, lit from below, with a line in his low voice.

-- His voice (the same as server TeacherRig.attributes).
local LOW_VOICE = { Pitch = 0.72, Speed = 0.82, Deep = 0.72, Grit = 0.4, Volume = 3 }
local faceCaption: TextLabel

local function buildFace()
	faceRoot = Theme.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 50,
		Parent = gui,
	})
	-- (His line as a plain subtitle: the face is the scare, not the lettering.)
	faceCaption = Theme.label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -48),
		Size = UDim2.new(0.8, 0, 0, 30),
		Font = Theme.Title,
		TextSize = 24,
		TextColor3 = Theme.Colors.Text,
		TextStrokeTransparency = 0.6,
		Text = "",
		ZIndex = 60,
		Parent = faceRoot,
	})
end

local function showFace(duration: number, caption: string?)
	local text = caption or "I SEE YOU."
	faceCaption.Text = text
	faceRoot.Visible = true
	deps.Audio.play("Scream", { Volume = 1.2, PlaybackSpeed = 0.7 })
	deps.Audio.speak(text, nil, LOW_VOICE)
	deps.HUD.flashRed(0.8)
	local cam = workspace.CurrentCamera
	local tpl = ReplicatedStorage:FindFirstChild("LobbyWatcher")
	local m: Model? = nil
	local headOff = Vector3.new(0, 7.6, 0)
	if cam and tpl and tpl:IsA("Model") then
		local copy = tpl:Clone()
		copy.Name = "JumpscareFace"
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = false
			elseif d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") then
				d:Destroy()
			end
		end
		local head = copy:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			headOff = copy:GetPivot():PointToObjectSpace(head.Position)
			-- Lit from under the chin, warm and close.
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 170, 130)
			light.Range = 7
			light.Brightness = 2.2
			light.Shadows = false
			local holder = Instance.new("Attachment")
			holder.Position = Vector3.new(0, -1.4, -1.6)
			holder.Parent = head
			light.Parent = holder
		end
		copy.Parent = workspace
		m = copy
	end
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		local c = workspace.CurrentCamera
		if m and c then
			-- Lunges in, then holds a hand's width from your face, shaking.
			local dist = 3.4 - math.min(t / 0.12, 1) * 1.5
			local k = 0.05
			local jitter = Vector3.new(math.noise(t * 25, 1) * k, math.noise(t * 25, 2) * k, 0)
			local at = c.CFrame * CFrame.new(jitter + Vector3.new(0, -0.15, -dist))
			local facing = CFrame.lookAt(at.Position, c.CFrame.Position)
			m:PivotTo(facing * CFrame.new(-headOff))
		end
		if t > duration then
			conn:Disconnect()
			faceRoot.Visible = false
			if m then
				m:Destroy()
			end
		end
	end)
end

-- Blackout text cards --------------------------------------------------------------------------
-- Quiet on purpose: a small plain title in off-white over one short line, a thin dim accent
-- between them, fading in. Death cards (a monster's CaughtTitle, a minion's killTitle, a night's
-- "Card") keep their words, just not shouted. Only a night's intro card (`intro`) is larger, in
-- the night's colour; elsewhere `color` only tints the accent.
local CARD_TEXT = Color3.fromRGB(226, 218, 204)
local CARD_SUB = Color3.fromRGB(176, 167, 156)
local CARD_ACCENT = Theme.Colors.Accent
local GOT_OUT = Color3.fromRGB(120, 156, 128) -- (the escape card's accent)
local blackoutRule: Frame
local cardToken = 0

local function card(title: string, sub: string?, duration: number?, color: Color3?, intro: boolean?)
	cardToken += 1
	local mine = cardToken
	local fadeIn = if intro then 0 else 0.6
	blackout.Visible = true
	blackout.BackgroundTransparency = 0
	Theme.tween(blackout, 0, { BackgroundTransparency = 0 }) -- (cancels a fade-out still running)
	blackoutText.Text = title
	blackoutText.TextSize = if intro then 40 else 22
	blackoutText.TextColor3 = if intro then (color or CARD_TEXT) else CARD_TEXT
	blackoutText.TextTransparency = if intro then 0 else 1
	blackoutSub.Text = sub or ""
	blackoutSub.TextSize = if intro then 20 else 18
	blackoutSub.TextTransparency = if intro then 0 else 1
	blackoutRule.Visible = not intro
	blackoutRule.BackgroundColor3 = color or CARD_ACCENT
	blackoutRule.BackgroundTransparency = 1
	Theme.tween(blackoutText, fadeIn, { TextTransparency = 0 })
	Theme.tween(blackoutSub, fadeIn, { TextTransparency = 0 })
	Theme.tween(blackoutRule, fadeIn, { BackgroundTransparency = 0.3 })
	if duration then
		task.delay(duration, function()
			if cardToken ~= mine then
				return
			end
			Theme.tween(blackout, 0.8, { BackgroundTransparency = 1 })
			Theme.tween(blackoutText, 0.8, { TextTransparency = 1 })
			Theme.tween(blackoutSub, 0.8, { TextTransparency = 1 })
			Theme.tween(blackoutRule, 0.8, { BackgroundTransparency = 1 })
			task.wait(0.85)
			if cardToken == mine then
				blackout.Visible = false
			end
		end)
	end
end

-- Camera helpers ---------------------------------------------------------------------------------
local function restoreCamera()
	local cam = workspace.CurrentCamera
	cameraLocked = false
	if hiddenConn then
		hiddenConn:Disconnect()
		hiddenConn = nil
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if h then
			cam.CameraSubject = h
		end
	end
end
Scares.restoreCamera = restoreCamera

local function setCharacterVisible(visible: boolean)
	local c = player.Character
	if not c then
		return
	end
	for _, d in c:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = if visible then 0 else 1
		end
	end
end

local hideSound = "Locker"
local function enterHidden(eye: Attachment, spot: Instance?)
	local cam = workspace.CurrentCamera
	if not cam or not eye then
		return
	end
	-- (A hiding place names its own door sound: an outhouse creaks, a car door thunks.)
	local named = spot and spot:GetAttribute("HideSound")
	hideSound = if typeof(named) == "string" then named else "Locker"
	deps.Controls.setHiddenMode(true)
	cameraLocked = true
	cam.CameraType = Enum.CameraType.Scriptable
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	local yaw, pitch = 0, 0
	if hiddenConn then
		hiddenConn:Disconnect()
	end
	deps.Audio.playAt(hideSound, eye.WorldPosition)
	hiddenConn = RunService.RenderStepped:Connect(function()
		local delta = UserInputService:GetMouseDelta()
		yaw = math.clamp(yaw - delta.X * 0.004, -0.6, 0.6)
		pitch = math.clamp(pitch - delta.Y * 0.004, -0.35, 0.35)
		cam.CFrame = eye.WorldCFrame * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
		cam.FieldOfView = 60
	end)
end

local function exitHidden()
	if hiddenConn then
		local cam = workspace.CurrentCamera
		if cam then
			deps.Audio.playAt(hideSound, cam.CFrame.Position, { PlaybackSpeed = 1.08 })
		end
	end
	deps.Controls.setHiddenMode(false)
	restoreCamera()
end

-- Being caught.
local function caught(head: BasePart?)
	exitHidden()
	local cam = workspace.CurrentCamera
	if head and cam then
		cameraLocked = true
		cam.CameraType = Enum.CameraType.Scriptable
		local start = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			if not head.Parent then
				conn:Disconnect()
				return
			end
			local t = os.clock() - start
			local front = head.CFrame * CFrame.new(0, -0.2, -(3.4 - math.min(t, 1) * 1.4))
			local k = 0.02 + t * 0.03
			cam.CFrame = CFrame.lookAt(front.Position, head.Position)
				* CFrame.Angles(math.noise(t * 20, 1) * k, math.noise(t * 20, 2) * k, math.noise(t * 20, 3) * k)
			cam.FieldOfView = 55 - math.min(t, 1.2) * 12
			if t > 1.25 then
				conn:Disconnect()
			end
		end)
		-- Each night's monster words its own death card (model attributes, see server/Monster).
		local m = head:FindFirstAncestorWhichIsA("Model")
		local function attr(name: string, default: string): string
			local v = m and m:GetAttribute(name)
			return if typeof(v) == "string" then v else default
		end
		local face = m and m:GetAttribute("CaughtFace")
		task.delay(0.95, function()
			if typeof(face) == "string" then
				showFace(0.6, face)
			else
				deps.Audio.play("Scream", { Volume = 1.2, PlaybackSpeed = 0.7 })
				deps.HUD.flashRed(0.8)
			end
		end)
		task.delay(1.6, function()
			card(attr("CaughtTitle", "YOU WERE RIPPED APART"), attr("CaughtText", "Nobody heard you scream."), 3)
			task.delay(1.2, restoreCamera)
		end)
	else
		card("LEFT BEHIND", "The rescue van drove off without you...", 3.5)
		task.delay(1.2, restoreCamera)
	end
end

-- A knock to the head: the view snaps into a tilt and shakes it off (applied after the camera
-- updates, like MonsterFX's shake). Mostly roll, which the camera rebuilds every frame, so it
-- never drags your aim.
local joltAt, joltTime, joltPower, joltSide = 0, 1, 0, 1
local function jolt(power: number, time: number)
	joltAt, joltTime, joltPower = os.clock(), time, power
	joltSide = if math.random() < 0.5 then -1 else 1
end

-- Slapped / bonked: tumble over for a moment.
local function slapped(impulse: Vector3, byName: string, kind: string?, duration: number?)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not h or not r or player:GetAttribute("Hidden") then
		return
	end
	-- The server has already let the joints go limp; tip over and take the knock.
	h:ChangeState(Enum.HumanoidStateType.Physics)
	r.AssemblyLinearVelocity = impulse
	r.AssemblyAngularVelocity = Vector3.new(math.random(-6, 6), math.random(-3, 3), math.random(-6, 6))
	-- (Felled in a town brawl, server Career/Brawl: limp like the rest, and not a word about it.
	-- Its scoreboard has the score. Tased by the police, server Career/Taser: no words either.)
	if kind ~= "Brawl" and kind ~= "Taser" then
		deps.HUD.notify(
			if kind == "Bat"
				then "🏏 BONKED by " .. byName .. "!"
				elseif kind == "Gun" then "🔫 SHOT by " .. byName .. "! Not a scratch."
				elseif kind == "Punch" then "👊 KNOCKED DOWN by " .. byName .. "!" -- (bare hands, the third)
				elseif kind == "Car" then "Knocked flat by " .. byName .. "."
				elseif kind == "Thrown" then "Thrown from the car." -- (FreeCar's hurl: never who did it)
				elseif kind == "Bail" then "You hit the road rolling." -- (FreeCar's bail: out of a moving car)
				elseif kind == "Bite" then (if byName ~= ""
					then "Knocked down by the " .. byName .. "."
					else "Knocked down.")
				else "🖐️ SLAPPED by " .. byName .. "!",
			Color3.fromRGB(255, 170, 210)
		)
	end
	deps.HUD.flashRed(0.25)
	jolt(if kind == "Slap" then 0.32 else 0.2, 0.55)
	task.delay(duration or 1.8, function()
		if h.Parent and h.Health > 0 then
			h:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

local function popText(at: Vector3 | Instance, text: string, color: Color3)
	local anchor: Instance
	if typeof(at) == "Vector3" then
		local att = Instance.new("Attachment")
		att.WorldPosition = at
		att.Parent = workspace.Terrain
		anchor = att
		task.delay(1.6, function()
			att:Destroy()
		end)
	else
		anchor = at
	end
	local bb = Theme.new("BillboardGui", {
		Size = UDim2.fromOffset(220, 70),
		StudsOffset = Vector3.new(0, 3, 0),
		AlwaysOnTop = true,
		MaxDistance = 120,
		Parent = anchor,
	})
	-- (The game's own scratchy title type and a plain ease, not cartoon lettering on a bounce:
	-- no arcade feedback, even for the pranks.)
	local l = Theme.label({
		Size = UDim2.fromScale(1, 1),
		Font = Theme.Title,
		TextScaled = true,
		TextColor3 = color,
		TextStrokeTransparency = 0,
		Text = text,
		Parent = bb,
	})
	local s = Theme.new("UIScale", { Scale = 0.6, Parent = l })
	Theme.tween(s, 0.25, { Scale = 1 }, Enum.EasingStyle.Quad)
	task.delay(1.2, function()
		Theme.tween(l, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
		task.wait(0.45)
		bb:Destroy()
	end)
end

-- Trolls are for the friends around you: the feed line only shows near where it happened (a
-- prank at the campfire isn't news to someone deep in a night, and the other way round).
local TROLL_NEWS_RANGE = 160
local function nearMe(at: any): boolean
	local cam = workspace.CurrentCamera
	local pos = if typeof(at) == "Vector3"
		then at
		elseif typeof(at) == "Instance" and at:IsA("BasePart") then at.Position
		else nil
	return cam ~= nil and pos ~= nil and (pos - cam.CFrame.Position).Magnitude < TROLL_NEWS_RANGE
end

-- Phone call dialogue.
local function phoneCall(callerName: string)
	local lines = {
		{ "📞 Dispatch", "911, what's your emergency?", "2", 1 },
		{ "📞 " .. callerName, "Trapped in Willow Creek Elementary! Something's hunting us!", nil, 0 },
		{ "📞 Dispatch", "Stay calm. A van's on its way. Hide. Stay quiet.", "2", 1 },
		{ "📞 Dispatch", "...Hello? Who's breathing on the line?", "2", 1 },
		{ "📞 ???", "NOBODY IS COMING FOR YOU.", "1", 0.72, true },
	}
	deps.Audio.play("PhoneRing")
	dialog.Visible = true
	task.spawn(function()
		for _, line in lines do
			dialogText.Text = string.format("<b>%s:</b> %s", line[1], line[2])
			if line[5] then
				-- (Him, on the line.)
				deps.Audio.speak(
					line[2],
					nil,
					{ Voice = line[3], Pitch = line[4], Speed = 0.82, Deep = 0.72, Grit = 0.4, Volume = 2 }
				)
			elseif line[3] then
				deps.Audio.speak(line[2], nil, { Voice = line[3], Pitch = line[4], Volume = 1.6 })
			end
			task.wait(2.6)
		end
		dialog.Visible = false
	end)
end

-- The results card: plain and quiet like the death cards (no big coloured title, no emoji).
local STATUS_TEXT = {
	Escaped = "Got out",
	Dead = "Caught",
	Alive = "Left behind",
}
local PLAIN = Enum.Font.Gotham
-- (It stays up until the party's pick closes it, "ResultsClose"; this only catches a lost one.
-- The longest pick, after a wipe, is 25 s.)
local RESULTS_MAX = 45
local resultsRule: Frame

local resultsShown = 0 -- (so an older card's timer never hides a newer one)
local function showResults(list, outcome: string, mode: string)
	resultsShown += 1
	local mine = resultsShown
	results.Visible = true
	-- `outcome` is "Escaped" when anyone got out; only they made it out themselves.
	local madeIt = false
	for _, r in list do
		if r.UserId == player.UserId and r.Status == "Escaped" then
			madeIt = true
		end
	end
	resultsTitle.Text = if madeIt
		then "You made it out"
		elseif outcome == "Escaped" then "They made it out"
		else "Nobody made it out"
	resultsRule.BackgroundColor3 = if outcome == "Escaped" then GOT_OUT else CARD_ACCENT
	-- (What happens next is picked just under this card: UI/NightEnd.)
	local d = Config.getDifficulty(mode)
	resultsSub.Text = string.format("%s · %s", d.Name or mode, d.Title or "")
	for _, c in resultsList:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for _, r in list do
		local row = Theme.new("Frame", {
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundTransparency = 1,
			ZIndex = 41,
			Parent = resultsList,
		})
		local status = if r.Status == "Dead" and typeof(r.Cause) == "string"
			then r.Cause
			else (STATUS_TEXT[r.Status] or tostring(r.Status))
		Theme.label({
			Size = UDim2.new(1, -90, 1, 0),
			Font = PLAIN,
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextWrapped = false,
			Text = string.format("%s   <font color='#968c82'>%s</font>", r.Name, status),
			ZIndex = 41,
			Parent = row,
		})
		Theme.label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 90, 1, 0),
			Font = PLAIN,
			TextSize = 15,
			TextColor3 = Color3.fromRGB(176, 154, 98),
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "+" .. Config.money(r.Coins),
			ZIndex = 41,
			Parent = row,
		})
	end
	task.delay(RESULTS_MAX, function()
		if resultsShown == mine then
			results.Visible = false
		end
	end)
end

local function intro(mode: string)
	local d = Config.getDifficulty(mode)
	introToken += 1
	local mine = introToken
	holdingIntro = false
	card(d.Place or string.upper(d.Title or ""), "", nil, Color3.fromRGB(220, 210, 190), true)
	local lines = d.Story or { d.Blurb or "" }
	-- (Paced to read: Config.introLineTimes / introNameTime, which the server waits out too.)
	local times = Config.introLineTimes(mode)
	task.spawn(function()
		for i in lines do
			if mine ~= introToken then
				return
			end
			blackoutSub.Text = table.concat(lines, "\n", 1, i)
			task.wait(times[i] or 3)
		end
		if mine ~= introToken then
			return
		end
		blackoutText.Text = string.upper(d.Name or mode)
		blackoutText.TextColor3 = d.Color
		-- (The controls under the mode's name, till 2026-12-16: with Config.ControlsList on they
		-- are UI/KeyList's, on screen the whole time you play, and the card has the name and
		-- the blurb alone.)
		blackoutSub.Text = if Config.ControlsList
			then d.Blurb
			else d.Blurb
				.. "\n\n"
				.. (
					d.Controls
					or "Click / F light · hold B wind · 1-0 items (Q: more) · Shift run · C crouch · E hide"
				)
		task.wait(Config.introNameTime(mode))
		if mine ~= introToken then
			return
		end
		if d.OpensWithCutscene then
			-- Straight from the card into the cutscene: no look at the start in between.
			if Cutscene.active() then
				blackout.Visible = false -- it beat the card here
				return
			end
			holdingIntro = true
			-- (No cutscene after all, e.g. a night hook failed: lift the card anyway.)
			task.delay(8, function()
				if holdingIntro and mine == introToken then
					holdingIntro = false
					card(string.upper(d.Name or mode), blackoutSub.Text, 0.01, d.Color, true)
				end
			end)
			return
		end
		card(string.upper(d.Name or mode), blackoutSub.Text, 0.01, d.Color, true)
	end)
end

-- Sounds that run for as long as something is happening (a search hold), keyed by the server.
local keyed: { [string]: Sound } = {}
local KEYED_MAX = 6 -- seconds; a lost "SfxStop" can't leave one running (props.MaxTime: up to 30)

local function stopKeyed(key: string)
	local s = keyed[key]
	if not s then
		return
	end
	keyed[key] = nil
	local fade = TweenService:Create(s, TweenInfo.new(0.18), { Volume = 0 })
	fade.Completed:Once(function()
		s:Destroy()
	end)
	fade:Play()
end

function Scares.onEvent(kind: string, a: any, b: any, c: any, d: any)
	if kind == "Jumpscare" then
		-- (byName, seconds) — a friend's troll (server/Trolls): on this screen only.
		local secs = if typeof(b) == "number" then b else 1.6
		showFace(secs, "I SEE YOU.")
		task.delay(secs, function()
			deps.HUD.notify("😱 " .. tostring(a) .. " jumpscared you!", Color3.fromRGB(255, 160, 210))
		end)
	elseif kind == "Caught" then
		caught(a)
	elseif kind == "Slapped" then
		slapped(a, b, c, d)
	elseif kind == "SlapFx" then
		popText(a, "SLAP!", Color3.fromRGB(255, 220, 60))
		deps.Audio.playAt("Slap", a, { Volume = 1 })
		if nearMe(a) then
			deps.HUD.feed(tostring(b) .. " slapped " .. tostring(c) .. "!")
		end
	elseif kind == "BonkFx" then
		-- (`d` "Punch": laid flat by bare hands, not the bat: server/Items' punch.)
		popText(a, if d == "Punch" then "POW!" else "BONK!", Color3.fromRGB(255, 200, 80))
		deps.Audio.playAt("Slap", a, { Volume = 0.5, PlaybackSpeed = 0.55 })
		if nearMe(a) then
			deps.HUD.feed(
				if d == "Punch"
					then tostring(b) .. " knocked " .. tostring(c) .. " down!"
					else tostring(b) .. " bonked " .. tostring(c) .. " with a bat!"
			)
		end
	elseif kind == "FartFx" then
		-- (part, byName, inRound) — the Fart troll. In a round the monster heard it too.
		if typeof(a) == "Instance" and a:IsA("BasePart") then
			popText(a, "💨 PFFFRRRT!", Color3.fromRGB(150, 230, 120))
			deps.Audio.playAt("Fart", a, { Volume = 1.3, RollOffMaxDistance = 160 })
		end
		if nearMe(a) then
			deps.HUD.feed(tostring(b) .. " farted." .. (if c then " Something heard that..." else ""))
		end
	elseif kind == "Hidden" then
		enterHidden(a, b)
	elseif kind == "Unhidden" then
		exitHidden()
	elseif kind == "Intro" then
		Cutscene.stop()
		exitHidden()
		results.Visible = false
		intro(a)
	elseif kind == "PhoneCall" then
		phoneCall(a)
	elseif kind == "Results" then
		Cutscene.stop()
		showResults(a, b, c)
	elseif kind == "ResultsClose" then
		-- The party picked what's next (server/Round): the card goes now, not on its timer.
		results.Visible = false
	elseif kind == "Escaped" then
		exitHidden()
		local van = a :: Model?
		local cam = workspace.CurrentCamera
		deps.Avatar.setFirstPerson(false)
		if van and van.PrimaryPart and cam then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = van.PrimaryPart
		end
		-- (subject, text?, sound?) — nights word their own ending (server Nights.escape).
		deps.Audio.play(if typeof(c) == "string" then c else "Van", { Volume = 0.7 })
		local text = if typeof(b) == "string" then b else "He'll be waiting next time."
		card("YOU ESCAPED", text, 2.5, GOT_OUT)
	elseif kind == "Sting" then
		-- (No musical stingers: the growl is the only cue that he's up.)
		if a == "Awake" then
			deps.Audio.play("MonsterGrowl", { Volume = 0.7 })
		elseif a == "PowerOn" then
			deps.Audio.play("Fuse", { Volume = 0.9, PlaybackSpeed = 0.7 }) -- heavy breaker clunk; World starts the engine + hum loops
		elseif a == "Rescue" and b then
			deps.Audio.playAt("Siren", (b :: Model).PrimaryPart :: BasePart, { Volume = 1.2, RollOffMaxDistance = 600 })
		end
	elseif kind == "Cutscene" then
		-- (shots) — see client/Cutscene; the server freezes everyone meanwhile.
		if typeof(a) == "table" then
			task.spawn(Cutscene.play, a, if typeof(b) == "table" then b else nil)
			-- (Cutscene.play opens on its own black before this frame renders.)
			if holdingIntro then
				holdingIntro = false
				blackout.Visible = false
			end
		end
	elseif kind == "CutsceneSkip" then
		Cutscene.skip(a) -- (everyone clicked Skip on the opening)
	elseif kind == "CutsceneSkipVotes" then
		Cutscene.skipVotes(tonumber(a) or 0, tonumber(b) or 1)
	elseif kind == "Card" then
		-- (title, subtitle, seconds?) — a night or a minion death words its own blackout card.
		card(tostring(a), if typeof(b) == "string" then b else "", if typeof(c) == "number" then c else 3)
	elseif kind == "Bitten" then
		-- (fromPosition, damage) — something small got its teeth in you.
		deps.HUD.flashRed(math.clamp((tonumber(b) or 10) / 30, 0.25, 0.6))
		local cam = workspace.CurrentCamera
		if cam and not cameraLocked then
			local k = 0.06
			cam.CFrame *= CFrame.Angles((math.random() - 0.5) * k, (math.random() - 0.5) * k, (math.random() - 0.5) * k)
		end
	elseif kind == "Sfx" then
		-- (name, position|part, props?) — props e.g. { Volume = 1, PlaybackSpeed = 0.8 }
		deps.Audio.playAt(a, b, if typeof(c) == "table" then c else nil)
	elseif kind == "SfxStart" then
		-- (key, name, position|part, props?) — plays until "SfxStop" with the same key.
		local key = tostring(a)
		stopKeyed(key)
		local props = if typeof(d) == "table" then table.clone(d) else nil
		local maxTime = KEYED_MAX
		if props and typeof(props.MaxTime) == "number" then
			maxTime = math.clamp(props.MaxTime, 0.5, 30)
			props.MaxTime = nil -- (not a Sound property)
		end
		local s = deps.Audio.playAt(b, c, props)
		if s then
			keyed[key] = s
			task.delay(maxTime, function()
				if keyed[key] == s then
					stopKeyed(key)
				end
			end)
		end
	elseif kind == "SfxStop" then
		stopKeyed(tostring(a))
	elseif kind == "Died" then
		setCharacterVisible(true)
	end
end

-- Another module holding the camera (UI/Struggle while a monster has you).
local externalLock = false
function Scares.setLocked(on: boolean)
	externalLock = on
end

function Scares.isCameraLocked(): boolean
	return cameraLocked or externalLock or Cutscene.active()
end

function Scares.init(dependencies)
	deps = dependencies
	RunService:BindToRenderStep("GigglesJolt", Enum.RenderPriority.Camera.Value + 1, function()
		local u = (os.clock() - joltAt) / joltTime
		local cam = workspace.CurrentCamera
		if u < 0 or u >= 1 or not cam or Scares.isCameraLocked() then
			return
		end
		local k = joltPower * (1 - u) * (1 - u)
		local n = os.clock() * 24
		cam.CFrame *= CFrame.Angles(
			math.noise(n, 2.5) * k * 0.12,
			math.noise(n, 6.5) * k * 0.12,
			(joltSide * 0.8 + math.noise(n, 9.5)) * k
		)
	end)
	gui = Theme.screen("Scares", 20)
	blackout = Theme.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 30,
		Parent = gui,
	})
	-- (Title above a thin rule at 45% height, the line under it; sizes are set per card.)
	blackoutText = Theme.label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.45, -10),
		Size = UDim2.new(0.9, 0, 0, 100),
		Font = Theme.Title,
		TextSize = 22,
		TextColor3 = CARD_TEXT,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Text = "",
		ZIndex = 31,
		Parent = blackout,
	})
	blackoutRule = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(36, 1),
		BackgroundColor3 = CARD_ACCENT,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 31,
		Parent = blackout,
	})
	blackoutSub = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.45, 12),
		Size = UDim2.fromScale(0.7, 0.3),
		TextSize = 18,
		TextColor3 = CARD_SUB,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
		ZIndex = 31,
		Parent = blackout,
	})
	buildFace()

	dialog = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -230),
		Size = UDim2.fromOffset(640, 70),
		Visible = false,
		Parent = gui,
	})
	Theme.padding(dialog, 10)
	dialogText = Theme.label({ Size = UDim2.fromScale(1, 1), TextSize = 19, Text = "", Parent = dialog })

	results = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(560, 380),
		Visible = false,
		ZIndex = 40,
		Parent = gui,
	})
	Theme.padding(results, 16)
	resultsTitle = Theme.label({
		Size = UDim2.new(1, 0, 0, 36),
		Font = Theme.Title,
		TextSize = 28,
		TextColor3 = CARD_TEXT,
		Text = "",
		ZIndex = 41,
		Parent = results,
	})
	resultsRule = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 42),
		Size = UDim2.fromOffset(36, 1),
		BackgroundColor3 = CARD_ACCENT,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		ZIndex = 41,
		Parent = results,
	})
	resultsSub = Theme.label({
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 0, 20),
		Font = PLAIN,
		TextSize = 14,
		TextColor3 = Theme.Colors.Muted,
		Text = "",
		ZIndex = 41,
		Parent = results,
	})
	resultsList = Theme.new("Frame", {
		Position = UDim2.fromOffset(0, 86),
		Size = UDim2.new(1, 0, 1, -86),
		BackgroundTransparency = 1,
		ZIndex = 41,
		Parent = results,
	})
	Theme.new("UIListLayout", { Padding = UDim.new(0, 4), Parent = resultsList })
end

return Scares
