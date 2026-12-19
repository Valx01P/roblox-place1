-- ModuleScript → Server.Nights.Career.Spikes
-- Spike strips (2026-12-18, the owner: "there should be more ways to get defenses over the
-- cops"). Shared.CareerDefenses' SPIKE_STRIP and its Strip numbers; the store's row is Shared.
-- Nights.Career's GEAR "SpikeStrip", its hotbar square "CareerSpikeStrip".
--   Laying one: on a job, a click (a tap on a phone) with the square in hand lays a strip on the
--   ground Strip.Ahead studs in front of you, square to the way you face, Strip.Length studs
--   across: stand in a road facing along it and it lies across the road. It needs ground there.
--   A player has Strip.Out down at most: one more takes up their oldest.
--   What it does: the next police car that drives over it on its way to a call (not one going
--   home, nor one backing out of a bay) stops dead where it is, its tyres gone, and stands there Strip.Stall seconds;
--   then it drives the rest of its way. The countdown on the HUD is that much longer. Its crew
--   stays in the car unless the car is attacked (Career/CopAnswer's, as ever). The strip is
--   spent by the one car. Nobody on foot, no crew car and no scooter is hurt by one.
--   A strip is an anchored thing nobody collides with; it goes at 7 AM with the rest.
-- Cops owns the cars: it binds its helpers here (Spikes.bind) and asks Spikes.watch(u) each tick
-- for a car that's driving, which answers true while that car is held.
--
-- SPIKE_STRIP = false: nothing is laid and Spikes.watch is always false.
--
--   Spikes.init(Game, out) · Spikes.clear() / stop()
--   Spikes.bind(kit)                 Cops' { serverNow, along, poseAt, cut }
--   Spikes.watch(u) -> boolean       true: this car is standing on its rims, don't drive it
--   Spikes.debug(d)                  night career spikes [lay | give [n] | clear]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Defenses = require(ReplicatedStorage.Shared.CareerDefenses)
local Net = require(ReplicatedStorage.Shared.Net)

local Spikes = {}

Spikes.ON = Defenses.SPIKE_STRIP

local S = Defenses.Strip
local REACH = 6 -- studs either side of the strip's line that a car's middle counts as on it
local HIGH = 8 -- studs above or below it that still counts (a hill's road)
local STEEL = Color3.fromRGB(58, 60, 66)
local POINT = Color3.fromRGB(196, 200, 208)
local QUIET = Color3.fromRGB(220, 212, 196) -- (a line told to one player, as Career/Oxygen's)

type Strip = { model: Model, at: CFrame, by: Player?, t: number }

local Game: any = nil
local K: any = nil -- Cops' helpers (Spikes.bind)
local gs = Net.gameState()
local folder: Folder? = nil
local strips: { Strip } = {}
local held: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any -- [unit] = os.clock() it drives on
local tally = { laid = 0, stopped = 0 }
local last = "" -- the last car stopped, for the debug word
local inited = false

local function say(p: Player, text: string)
	Net.Event:FireClient(p, "Notify", text, QUIET)
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return if r and r:IsA("BasePart") and h and h.Health > 0 then r else nil
end

local function home(): Folder
	local f = folder
	if not f or not f.Parent then
		f = Instance.new("Folder")
		f.Name = "CareerSpikes"
		f.Parent = workspace
		folder = f
	end
	return f :: Folder
end

local function piece(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	wedge: boolean?
): BasePart
	local p: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.Metal
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- The strip, lying along `at`'s X with its middle at `at` (on the ground, Y up): a flat hinged
-- band in six plates, a rail down each edge, and two rows of steel points leaning the way a car
-- comes from either side.
local function build(at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "SpikeStrip"
	local plates = 6
	local w = S.Length / plates
	for i = 1, plates do
		local x = -S.Length / 2 + (i - 0.5) * w
		piece(m, "Plate", Vector3.new(w - 0.18, 0.1, 1.5), at * CFrame.new(x, 0.05, 0), STEEL)
		if i < plates then
			piece(m, "Hinge", Vector3.new(0.18, 0.16, 1.3), at * CFrame.new(x + w / 2, 0.08, 0), POINT)
		end
	end
	for _, z in { -0.82, 0.82 } do
		piece(m, "Rail", Vector3.new(S.Length, 0.14, 0.14), at * CFrame.new(0, 0.07, z), POINT)
	end
	local n = math.floor(S.Length / 0.9)
	for i = 1, n do
		local x = -S.Length / 2 + (i - 0.5) * (S.Length / n)
		local side = if i % 2 == 0 then 1 else -1
		piece(
			m,
			"Point",
			Vector3.new(0.14, 0.62, 0.3),
			at * CFrame.new(x, 0.4, 0.38 * side) * CFrame.Angles(0, if side > 0 then 0 else math.pi, 0),
			POINT,
			true
		)
	end
	local base = piece(m, "Base", Vector3.new(S.Length, 0.04, 1.7), at * CFrame.new(0, 0.02, 0), STEEL)
	base.Transparency = 1
	m.PrimaryPart = base
	m.Parent = home()
	return m
end

local function take(i: number)
	local s = table.remove(strips, i)
	if s and s.model then
		s.model:Destroy()
	end
end

-- A strip on the ground `ahead` of `from`, square to `look`. Nil with no ground there.
local function lay(by: Player?, from: Vector3, look: Vector3): Strip?
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { home() }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local over = from + flat * S.Ahead + Vector3.new(0, 3, 0)
	local hit = workspace:Raycast(over, Vector3.new(0, -14, 0), params)
	if not hit or hit.Normal.Y < 0.6 then
		return nil
	end
	-- (X along the strip: square to the way they face.)
	local right = flat:Cross(Vector3.yAxis).Unit
	local at = CFrame.fromMatrix(hit.Position, right, Vector3.yAxis)
	if by then
		local mine, oldest = 0, 0
		for i, s in strips do
			if s.by == by then
				mine += 1
				if oldest == 0 then
					oldest = i
				end
			end
		end
		if mine >= S.Out and oldest > 0 then
			take(oldest)
		end
	end
	local strip: Strip = { model = build(at), at = at, by = by, t = os.clock() }
	table.insert(strips, strip)
	tally.laid += 1
	Net.Event:FireAllClients("Sfx", "CareerClank", hit.Position, { Volume = 0.5, PlaybackSpeed = 0.8 })
	return strip
end

-- The hotbar's square clicked (server Items' use).
local function use(player: Player, look: Vector3)
	if not Spikes.ON or gs:GetAttribute("Mode") ~= "Career" then
		return
	end
	if gs:GetAttribute("CareerPhase") ~= "Heist" or gs:GetAttribute("CareerBrawl") then
		say(player, "Save it for a job: there are no police here.")
		return
	end
	local r = rootOf(player)
	if not r then
		return
	end
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if h and h.SeatPart then
		say(player, "Get out to lay it.")
		return
	end
	local gear = Game and Game.CareerGear
	if not gear or typeof(gear.spend) ~= "function" then
		return
	end
	if gear.count and gear.count(player, S.Gear) <= 0 then
		say(player, "No spike strips left.")
		return
	end
	-- (Laid first: a strip that has nowhere to lie costs nothing.)
	local feet = r.Position - Vector3.new(0, 2, 0)
	local strip = lay(player, feet, if look.Magnitude > 0.05 then look else r.CFrame.LookVector)
	if not strip then
		say(player, "No flat ground there to lay it on.")
		return
	end
	if not gear.spend(player, S.Gear) then
		take(table.find(strips, strip) or 0)
		say(player, "No spike strips left.")
		return
	end
	say(player, string.format("Spike strip laid. The next police car over it stops for %d seconds.", S.Stall))
end

function Spikes.bind(kit: any)
	K = kit
end

-- Cops, each tick for a car that's driving (before it's moved): true while it's held here.
function Spikes.watch(u: any): boolean
	if not Spikes.ON or not K then
		return false
	end
	local untilT = held[u]
	if untilT then
		if os.clock() < untilT then
			return true
		end
		held[u] = nil
		return false
	end
	if #strips == 0 then
		return false
	end
	local car, pts, cum = u.car, u.route, u.cum
	if not car or not u.root or not pts or not cum or #pts < 2 or u.reverse then
		return false
	end
	local st = K.serverNow()
	local s = K.along(u.length, st - u.t0, u.speed, u.accel)
	if s < 0.5 or s > u.length - 0.5 then
		return false
	end
	local pose: CFrame = K.poseAt(pts, cum, s, u.length, false)
	for i, strip in strips do
		local rel = strip.at:PointToObjectSpace(pose.Position)
		if math.abs(rel.X) <= S.Length / 2 + 1 and math.abs(rel.Z) <= REACH and math.abs(rel.Y) <= HIGH then
			K.cut(u, s, s, st) -- (its leg ends here, now; the rest of its way is its next leg)
			held[u] = os.clock() + S.Stall
			if u.eta then
				u.eta += S.Stall
			end
			tally.stopped += 1
			last = string.format("#%s stopped %.0f studs into its leg, held %d s", tostring(u.id), s, S.Stall)
			local at = pose.Position
			Net.Event:FireAllClients("Sfx", "CareerSmokeHiss", at, { Volume = 0.5, PlaybackSpeed = 1.6 })
			Net.Event:FireAllClients("Sfx", "CareerClank", at, { Volume = 0.6, PlaybackSpeed = 0.6 })
			local by = strip.by
			take(i)
			if by and by.Parent then
				say(by, string.format("A police car hit your spike strip: stopped for %d seconds.", S.Stall))
			end
			return true
		end
	end
	return false
end

function Spikes.clear()
	for i = #strips, 1, -1 do
		take(i)
	end
	table.clear(held)
end

function Spikes.stop()
	Spikes.clear()
end

function Spikes.describe(): string
	if not Spikes.ON then
		return "spike strips are off (Shared.CareerDefenses' SPIKE_STRIP)"
	end
	local waiting = 0
	local t = os.clock()
	for _, untilT in held do
		if untilT > t then
			waiting += 1
		end
	end
	return string.format(
		"%d down (%d laid, %d cars stopped, %d standing now; a stop is %d s)%s",
		#strips,
		tally.laid,
		tally.stopped,
		waiting,
		S.Stall,
		if last ~= "" then " · last: " .. last else ""
	)
end

-- night career spikes [lay | give [n] | clear]. `lay`: a strip in front of you, free. `give`: n
-- (2) in your pocket, as bought. `clear`: every strip up.
function Spikes.debug(d: { [string]: any })
	d.spikes = function(player: Player?, arg: any): string
		local words = string.split(string.lower(tostring(arg or "")), " ")
		local a = words[1]
		if a == "lay" and player then
			local r = rootOf(player)
			if not r then
				return "you aren't up"
			end
			local strip = lay(player, r.Position - Vector3.new(0, 2, 0), r.CFrame.LookVector)
			return if strip then "laid · " .. Spikes.describe() else "no ground there"
		elseif a == "give" and player then
			local gear = Game and Game.CareerGear
			if gear and gear.give then
				gear.give(player, S.Gear, tonumber(words[2]) or 2)
			end
			return string.format("%s strips in your pocket", tostring(player:GetAttribute("CareerCount_" .. S.Gear)))
		elseif a == "clear" then
			Spikes.clear()
		elseif a ~= "" then
			return "spikes [lay | give [n] | clear]"
		end
		return Spikes.describe()
	end
end

function Spikes.init(game_: any, _out: any?, _ctx: any?)
	if inited or not Spikes.ON then
		return
	end
	inited = true
	Game = game_
	local items = Game and Game.Items
	if items and items.registerUse then
		items.registerUse(S.Item, use)
	end
	Players.PlayerRemoving:Connect(function(p)
		for _, s in strips do
			if s.by == p then
				s.by = nil
			end
		end
	end)
end

return Spikes
