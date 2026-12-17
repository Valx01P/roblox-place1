-- ModuleScript → Client.Nights.Career.Clones
-- The town brawl's clone ring, client side (shared BrawlClones: the switch, the numbers, the square;
-- server Career/Clones keeps who wears it and fires the clones' shots).
--   • The switch: its hotbar square (a switch square: UI/Hotbar.addSwitch, as a ride's). A press
--     the server won't take blinks the square red (no words).
--   • The bodies: for every player whose clones are out (shared BrawlClones' `out`: the ring on,
--     a fighter on their feet or in the air), two copies of their body as this client has it:
--     the avatar, what's in their hand, a pack on their back, the broom or carpet under them.
--     Made here and seen only here; nothing of one is solid, in a shot's way or in a touch's. A
--     copy is every part of the body moved as one step to the side (shared BrawlClones' `offset`
--     off their root) each frame, after everything else has posed the body: so a clone runs, aims,
--     swings, rolls, leans on the broom and ripples the carpet exactly as its wearer does, at any
--     speed, and is never a frame behind. Sparks and lights on what's copied are kept as the
--     wearer's are. One colour's sheen (a Highlight a wearer) says they're clones.
--   • The copy is made again when what the body's made of changes (another thing in the hand, a
--     ride got on or off, a pack put on: looked for a few times a second).
--   • A clone's shot: the server says whose clone the shots that follow are (Event "BrawlClone",
--     player, index; then with nothing), and shared BrawlClones' `firing` and `held` give the
--     modules that draw a shot from its shooter that clone's body in the shooter's place.
--   • What's at a wearer's gun for many frames and is no part of their body (a held beam, a
--     charge's glow: Career/BrawlGuns', Career/BrawlWeird's): shared BrawlClones' `twins` gives
--     the module that draws it a copy to draw for each clone on show, with where that clone is
--     from its wearer this frame.
--
-- workspace.BrawlClones (this client's): attributes Wearers (bodies on show for), Builds (copies
-- made so far), Parts (parts moved a frame) for a look from Studio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local C = require(ReplicatedStorage.Shared.BrawlClones)

local Clones = {}

local player = Players.LocalPlayer
local gs = Net.gameState()

local LOOK_EVERY = 0.3 -- s between looks at what a wearer's body is made of
local FAR = 900 -- studs from the camera: further off, a wearer's clones aren't shown
local FILL = 0.62 -- the sheen: how clear its fill is (1: none)...
local EDGE = 0.1 -- ...and its outline
local SPARK = "rbxasset://textures/particles/sparkles_main.dds" -- (built in)
-- What isn't taken into a copy: anything that would move it, run in it, sound from it or hang a
-- sign over it.
local LEFT_OUT = {
	"JointInstance",
	"Constraint",
	"WeldConstraint",
	"NoCollisionConstraint",
	"BodyMover",
	"LuaSourceContainer",
	"Sound",
	"BillboardGui",
	"ProximityPrompt",
	"ClickDetector",
	"Humanoid",
	"Animator",
	"AnimationController",
	"Highlight",
	"ForceField",
	"TouchTransmitter",
}
-- What's counted to tell that a body has changed (what can be seen of it).
local SEEN = { "BasePart", "ParticleEmitter", "Beam", "Trail", "Light", "Decal" }

type Lit = { from: Instance, to: Instance, kind: string }
type Body = { model: Model, src: { BasePart }, dst: { BasePart }, cfs: { CFrame }, lit: { Lit } }
type View = {
	p: Player,
	char: Model,
	root: BasePart,
	holder: Model,
	bodies: { Body },
	sig: string,
	lookAt: number,
	shown: boolean,
}

local ctx: any = nil
local inited = false
local folder: Folder? = nil
local views: { [Player]: View } = {}
local builds = 0
local STALE = 0.5 -- s: a word of whose clone is firing that's older than this is nobody's
local firing: { p: Player, i: number, quiet: boolean, at: number }? = nil
local NONE: { any } = table.freeze({})
local frame = 0

-- The switch ---------------------------------------------------------------------------------------

local function canPress(): boolean
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	local Ctl = ctx and ctx.Controls
	if Ctl and ((Ctl.inScene and Ctl.inScene()) or (Ctl.isMenuOpen and Ctl.isMenuOpen())) then
		return false
	end
	return not player:GetAttribute("AtComputer")
end

local function press()
	local A = ctx and ctx.Audio
	if A and typeof(A.play) == "function" then
		pcall(A.play, "Click", { Volume = 0.3, PlaybackSpeed = 0.7 })
	end
	Net.Request:FireServer("Drive", { career = "BrawlClones", act = "toggle" })
end

-- The bodies ---------------------------------------------------------------------------------------

local function home(): Folder
	local f = folder
	if not f or f.Parent ~= workspace then
		f = Instance.new("Folder")
		f.Name = "BrawlClones"
		f.Parent = workspace
		folder = f
	end
	return f
end

local function isA(inst: Instance, classes: { string }): boolean
	for _, class in classes do
		if inst:IsA(class) then
			return true
		end
	end
	return false
end

-- What of `char` a copy is made of: the body's own parts (not the root: nothing to see), what's
-- worn, the one thing in the hand (the other held props are there too, unseen: client Avatar),
-- and whatever else is on it (a pack, a ride). And what dresses it (`wear`).
local function pieces(p: Player, char: Model): ({ Instance }, { Instance })
	local held = "Held" .. tostring(p:GetAttribute("Equipped") or "Flashlight")
	local list: { Instance } = {}
	local wear: { Instance } = {}
	for _, ch in char:GetChildren() do
		if ch:IsA("BasePart") then
			if ch.Name ~= "HumanoidRootPart" then
				table.insert(list, ch)
			end
		elseif ch:IsA("Accoutrement") then
			table.insert(list, ch)
		elseif ch:IsA("Model") then
			if string.sub(ch.Name, 1, 4) ~= "Held" or ch.Name == held then
				table.insert(list, ch)
			end
		elseif ch:IsA("Clothing") or ch:IsA("ShirtGraphic") or ch:IsA("CharacterMesh") then
			table.insert(wear, ch)
		end
	end
	return list, wear
end

-- What `p`'s body is made of right now, as a word: another word, another copy.
local function signature(p: Player, char: Model): string
	local list, wear = pieces(p, char)
	local n = #wear
	for _, ch in list do
		n += 1
		for _, d in ch:GetDescendants() do
			if isA(d, SEEN) then
				n += 1
			end
		end
	end
	return tostring(p:GetAttribute("Equipped")) .. ":" .. tostring(#list) .. ":" .. tostring(n)
end

-- One part of a copy: there to be seen and nothing else.
local function ghost(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.LocalTransparencyModifier = 0
	pcall(function()
		part.CollisionGroup = C.Group -- (server Career/Clones': it meets nothing)
	end)
end

-- A copy of `char` as it stands: every piece cloned whole (so a trail keeps its own ends), each
-- part matched to the one it's a copy of.
local function copyOf(p: Player, char: Model, hum: Humanoid?): Body?
	local list, wear = pieces(p, char)
	local model = Instance.new("Model")
	model.Name = "Clone"
	local body: Body = { model = model, src = {}, dst = {}, cfs = {}, lit = {} }
	local dressed = #wear > 0
	for _, ch in list do
		local ok, twin = pcall(function()
			return ch:Clone()
		end)
		if not ok or not twin then
			continue -- (not to be copied: left out)
		end
		local a, b = ch:GetDescendants(), twin:GetDescendants()
		table.insert(a, 1, ch)
		table.insert(b, 1, twin)
		local same = #a == #b
		for k = 1, if same then #a else 0 do
			if a[k].ClassName ~= b[k].ClassName or a[k].Name ~= b[k].Name then
				same = false
				break
			end
		end
		if not same then
			twin:Destroy() -- (something in it wouldn't copy: the piece is left out whole)
			continue
		end
		local out: { Instance } = {}
		for k, d in b do
			local s = a[k]
			if d:IsA("BasePart") then
				ghost(d)
				table.insert(body.src, s :: BasePart)
				table.insert(body.dst, d)
			elseif isA(d, LEFT_OUT) then
				table.insert(out, d)
			elseif d:IsA("ParticleEmitter") then
				table.insert(body.lit, { from = s, to = d, kind = "sparks" })
			elseif d:IsA("Light") then
				table.insert(body.lit, { from = s, to = d, kind = "light" })
			elseif d:IsA("Beam") or d:IsA("Trail") then
				table.insert(body.lit, { from = s, to = d, kind = "line" })
			elseif d:IsA("WrapLayer") then
				dressed = true
			end
		end
		for _, d in out do
			d:Destroy()
		end
		twin.Parent = model
	end
	-- (Anything that went with something left out.)
	for k = #body.dst, 1, -1 do
		if not body.dst[k]:IsDescendantOf(model) then
			table.remove(body.dst, k)
			table.remove(body.src, k)
		end
	end
	for k = #body.lit, 1, -1 do
		if not body.lit[k].to:IsDescendantOf(model) then
			table.remove(body.lit, k)
		end
	end
	if #body.dst == 0 then
		model:Destroy()
		return nil
	end
	-- (A shirt, trousers and layered clothes show only on a body with a Humanoid: one that does
	-- nothing else. No name over it, no state, no scaling, nothing it holds together.)
	if dressed then
		for _, w in wear do
			local ok, twin = pcall(function()
				return w:Clone()
			end)
			if ok and twin then
				twin.Parent = model
			end
		end
		local h = Instance.new("Humanoid")
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		h.NameOcclusion = Enum.NameOcclusion.OccludeAll
		h.RequiresNeck = false
		h.BreakJointsOnDeath = false
		h.EvaluateStateMachine = false
		h.AutomaticScalingEnabled = false
		if hum then
			h.RigType = hum.RigType
		end
		h.Parent = model
	end
	return body
end

-- A puff of the sheen's colour where a clone comes or goes.
local function puff(at: Vector3)
	local part = Instance.new("Part")
	part.Name = "ClonePuff"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(2, 4, 2)
	part.CFrame = CFrame.new(at)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARK
	e.Color = ColorSequence.new(C.Tint)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.3, 0.7)
	e.Speed = NumberRange.new(3, 9)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Drag = 3
	e.Rate = 0
	e.Parent = part
	part.Parent = home()
	e:Emit(26)
	task.delay(1, function()
		part:Destroy()
	end)
end

local function puffs(v: View)
	if not v.root.Parent then
		return
	end
	local cf = v.root.CFrame
	for i = 1, C.Count do
		puff(cf.Position + C.offset(cf, i))
	end
end

local function drop(p: Player, quiet: boolean?)
	local v = views[p]
	if not v then
		return
	end
	views[p] = nil
	if v.shown and not quiet then
		puffs(v)
	end
	v.holder:Destroy()
end

-- `v`'s bodies made (again) from the body as it stands.
local function make(v: View)
	for _, b in v.bodies do
		b.model:Destroy()
	end
	table.clear(v.bodies)
	local hum = v.char:FindFirstChildOfClass("Humanoid")
	for i = 1, C.Count do
		local ok, body = pcall(copyOf, v.p, v.char, hum)
		if ok and body then
			body.model.Name = "Clone" .. tostring(i)
			body.model.Parent = v.holder
			v.bodies[i] = body
			builds += 1
		elseif not ok then
			warn("[Career/Clones] a copy failed:", body)
		end
	end
	v.sig = signature(v.p, v.char)
end

local function view(p: Player, char: Model, root: BasePart): View
	local holder = Instance.new("Model")
	holder.Name = "Clones_" .. tostring(p.UserId)
	local hl = Instance.new("Highlight")
	hl.Name = "Sheen"
	hl.FillColor = C.Tint
	hl.OutlineColor = C.Tint
	hl.FillTransparency = FILL
	hl.OutlineTransparency = EDGE
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Adornee = holder
	hl.Parent = holder
	local v: View = {
		p = p,
		char = char,
		root = root,
		holder = holder,
		bodies = {},
		sig = "",
		lookAt = 0,
		shown = false,
	}
	views[p] = v
	return v
end

-- Who has clones on show, and whether what each is a copy of has changed.
local function look(now: number)
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	local shown = 0
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local out = char ~= nil
			and root ~= nil
			and root:IsA("BasePart")
			and C.out(p)
			and (root.Position - eye).Magnitude <= FAR
		local v = views[p]
		if not out then
			if v then
				drop(p)
			end
			continue
		end
		if v and (v.char ~= char or v.root ~= root) then
			drop(p, true)
			v = nil
		end
		local fresh = v == nil
		local w = v or view(p, char :: Model, root :: BasePart)
		if fresh or (now - w.lookAt >= LOOK_EVERY and signature(p, w.char) ~= w.sig) then
			make(w)
		end
		if now - w.lookAt >= LOOK_EVERY then
			w.lookAt = now
		end
		if not w.shown then
			w.shown = true
			w.holder.Parent = home()
			puffs(w)
		end
		shown += 1
	end
	for p in views do
		if p.Parent ~= Players then
			drop(p, true)
		end
	end
	local f = home()
	f:SetAttribute("Wearers", shown)
	f:SetAttribute("Builds", builds)
end

-- The sparks and lights of what's copied, as the wearer's are now.
local function light(b: Body)
	for _, l in b.lit do
		local from, to = l.from :: any, l.to :: any
		if to.Enabled ~= from.Enabled then
			to.Enabled = from.Enabled
		end
		if l.kind == "sparks" then
			if to.Rate ~= from.Rate then
				to.Rate = from.Rate
			end
		elseif l.kind == "light" then
			if to.Brightness ~= from.Brightness then
				to.Brightness = from.Brightness
			end
		end
	end
end

-- Every copy to where its wearer's body is this frame, a step to the side.
local function move()
	frame += 1
	local moved = 0
	for _, v in views do
		if not v.shown or not v.root.Parent then
			continue
		end
		local cf = v.root.CFrame
		for i, b in v.bodies do
			local off = C.offset(cf, i)
			local src, cfs = b.src, b.cfs
			for k = 1, #src do
				cfs[k] = src[k].CFrame + off
			end
			workspace:BulkMoveTo(b.dst, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			moved += #src
			if frame % 3 == 0 then
				light(b)
			end
		end
	end
	if frame % 30 == 0 and folder then
		folder:SetAttribute("Parts", moved)
	end
end

-- Whose shot is being drawn ------------------------------------------------------------------------

-- shared BrawlClones' `drawn`: is the shot being drawn now one of `shooter`'s clones' (nil:
-- anybody's), that clone's body when it's on show here, and whether its gunshot makes no sound.
local function drawn(shooter: any): (boolean, Model?, boolean?)
	local f = firing
	if not f or (shooter ~= nil and f.p ~= shooter) or os.clock() - f.at > STALE then
		return false, nil, nil
	end
	local v = views[f.p]
	local b = v and v.shown and v.bodies[f.i]
	return true, if b then b.model else nil, f.quiet
end

-- shared BrawlClones' `copies`: the copies of `k` (something drawn at `shooter`'s gun every frame)
-- to draw this frame, one a clone of theirs on show here. Made with `rigFor()`'s rig the first frame
-- its clone's there, handed to `done` the first frame it isn't.
local function twins(k: any, shooter: any, rigFor: () -> any?, done: (any) -> ()): { any }
	local v: View? = if typeof(shooter) == "Instance" then views[shooter :: Player] else nil
	local list: { [number]: any }? = rawget(k, "twins")
	local on = v ~= nil and v.shown and v.root.Parent ~= nil
	for i, t in list or NONE do
		if not (on and v and v.bodies[i]) then
			(list :: any)[i] = nil
			done(t)
		end
	end
	if not on or not v then
		return NONE
	end
	if not list then
		list = {}
		k.twins = list
	end
	local out = {}
	local cf = v.root.CFrame
	for i in v.bodies do
		local t = list[i]
		if not t then
			local rig = rigFor()
			if rig then
				t = setmetatable({ rig = rig, clone = i }, { __index = k })
				list[i] = t
			end
		end
		if t then
			t.twin = C.offset(cf, i)
			table.insert(out, t)
		end
	end
	return out
end

function Clones.init(c: any)
	if inited then
		return
	end
	inited = true
	ctx = c or {}
	if not C.On then
		return -- (BRAWL_CLONES is off, or there's no brawl in this build: nothing here)
	end
	local hotbar = ctx.Hotbar
	if hotbar and typeof(hotbar.addSwitch) == "function" then
		hotbar.addSwitch(C.Item, function()
			if canPress() then
				press()
			end
		end, function(): boolean
			return C.worn(player)
		end)
	end
	player:GetAttributeChangedSignal(C.Denied):Connect(function()
		if hotbar and typeof(hotbar.blink) == "function" then
			hotbar.blink(C.Item)
		end
	end)
	C.drawn = drawn
	C.copies = twins
	-- (shared BrawlClones' `later`: a drawing put off keeps whose shot it was when its word came.)
	C.wrap = function(fn: () -> ()): () -> ()
		local f = firing
		if f and os.clock() - f.at > STALE then
			f = nil -- (a word that old is nobody's by now: it isn't brought back)
		end
		return function()
			local was = firing
			firing = if f then { p = f.p, i = f.i, quiet = f.quiet, at = os.clock() } else nil
			local ok, err = pcall(fn)
			firing = was
			if not ok then
				error(err, 0)
			end
		end
	end
	Net.Event.OnClientEvent:Connect(function(kind: any, who: any, i: any, quiet: any)
		if kind ~= C.Event then
			return
		end
		firing = if typeof(who) == "Instance"
				and who:IsA("Player")
				and typeof(i) == "number"
			then { p = who, i = i, quiet = quiet == true, at = os.clock() }
			else nil
	end)
	Players.PlayerRemoving:Connect(function(p)
		drop(p, true)
	end)
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(look, os.clock())
		if not ok then
			warn("[Career/Clones] look:", err)
		end
	end)
	-- (Last of all in the frame: after the camera, client Avatar's own step and a ride's, so a
	-- copy is of the body as it's about to be drawn.)
	RunService:BindToRenderStep("BrawlClones", Enum.RenderPriority.Last.Value, function()
		local ok, err = pcall(move)
		if not ok then
			warn("[Career/Clones] move:", err)
		end
	end)
end

return Clones
