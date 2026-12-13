-- ModuleScript → Server.Nights.Night1.Footlocker
-- Coach Rourke's footlocker in the gym: an army-green steel trunk with a brass COMBINATION
-- padlock (server/Combo). He kept the spare FUSE in it, "where HE can't get it", and he could
-- never remember the number, so he wrote it down: each round a new code, chalked small in the
-- corner of one classroom's chalkboard, or on a slip of paper in one of the staff desks.
-- Guessing works too, eventually, but every wrong try rattles the shackle in the dark gym.
-- Night1 (init.luau) calls build / reset (before fillRound) and reads deskClue in fillRound.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Build = require(script.Parent.Parent.Parent.Map.Build)
local Story = require(script.Parent.Story)

local Footlocker = {}

local FLOOR = 0.6
local OLIVE = Color3.fromRGB(70, 76, 50)
local OLIVE_DARK = Color3.fromRGB(52, 56, 38)
local BRASS = Color3.fromRGB(168, 138, 74)
local IRON = Color3.fromRGB(58, 56, 54)
local WARN = Color3.fromRGB(255, 220, 150)

local Game
local group = "Night1"
local lock = nil
local container = nil
local padlock: { { part: BasePart, home: CFrame } } = {}
local boards: { BasePart } = {}
local clueGui: BasePart? = nil
local deskClue = nil
local clueWhere = ""

local function part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): BasePart
	local p = Build.part({
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material or Enum.Material.Metal,
		Parent = parent,
	})
	for k, v in props or {} do
		(p :: any)[k] = v
	end
	return p
end

local function build(parent: Instance)
	local m = Build.model("CoachFootlocker", parent)
	-- Against the gym's west wall, facing the court: in the free stretch between the ball rack
	-- (z ~24..32) and a hide locker (z 38..42), south of the door to 2B (wall x -40, z 42..48).
	-- (It used to half block that door; z 53 sits in the next hide locker.)
	local base = CFrame.new(-38.3, FLOOR, 35) * CFrame.Angles(0, -math.pi / 2, 0)
	local body = part(m, Vector3.new(3.6, 1.6, 2), base * CFrame.new(0, 0.82, 0), OLIVE, Enum.Material.Metal, {
		Name = "Body",
	})
	for _, y in { 0.36, 1.24 } do
		part(m, Vector3.new(3.64, 0.12, 2.04), base * CFrame.new(0, y, 0), OLIVE_DARK, nil, { CanCollide = false })
	end
	for _, x in { -1.74, 1.74 } do
		for _, z in { -0.94, 0.94 } do
			part(m, Vector3.new(0.24, 0.24, 0.24), base * CFrame.new(x, 0.14, z), BRASS, nil, { CanCollide = false })
			part(m, Vector3.new(0.24, 0.24, 0.24), base * CFrame.new(x, 1.52, z), BRASS, nil, { CanCollide = false })
		end
		-- Carry handles on the ends.
		part(m, Vector3.new(0.1, 0.16, 0.8), base * CFrame.new(x * 1.07, 1.02, 0), IRON, nil, { CanCollide = false })
	end
	local plate = part(m, Vector3.new(2.4, 0.5, 0.02), base * CFrame.new(0, 0.82, -1.02), OLIVE, nil, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Name = "Stencil",
	})
	Build.label(plate, "COACH R.", {
		Font = Enum.Font.SpecialElite,
		TextColor3 = Color3.fromRGB(206, 200, 172),
		TextTransparency = 0.15,
	})
	-- The lid, hinged along the back top edge.
	local lid = part(m, Vector3.new(3.68, 0.34, 2.08), base * CFrame.new(0, 1.79, 0), OLIVE, nil, { Name = "Lid" })
	local hinge = base * CFrame.new(0, 1.62, 1.04)
	local lidOpen = hinge * CFrame.Angles(math.rad(104), 0, 0) * hinge:Inverse() * lid.CFrame
	-- The hasp on the front, and the brass padlock hanging through it.
	part(m, Vector3.new(0.42, 0.5, 0.06), base * CFrame.new(0, 1.42, -1.04), IRON, nil, { CanCollide = false })
	local lp = base * CFrame.new(0, 1.0, -1.17)
	local lockBody = part(m, Vector3.new(0.5, 0.56, 0.22), lp, BRASS, Enum.Material.Metal, {
		Name = "Padlock",
		CanCollide = false,
		Reflectance = 0.15,
	})
	local pieces = { lockBody }
	for _, x in { -0.15, 0.15 } do
		table.insert(
			pieces,
			part(
				m,
				Vector3.new(0.07, 0.34, 0.07),
				lp * CFrame.new(x, 0.44, 0),
				Color3.fromRGB(150, 150, 146),
				nil,
				{ CanCollide = false }
			)
		)
	end
	table.insert(
		pieces,
		part(
			m,
			Vector3.new(0.37, 0.07, 0.07),
			lp * CFrame.new(0, 0.6, 0),
			Color3.fromRGB(150, 150, 146),
			nil,
			{ CanCollide = false }
		)
	)
	for i = -1, 1 do
		-- The three number wheels.
		table.insert(
			pieces,
			part(
				m,
				Vector3.new(0.11, 0.18, 0.04),
				lp * CFrame.new(i * 0.14, -0.04, -0.12),
				Color3.fromRGB(34, 30, 24),
				nil,
				{ CanCollide = false }
			)
		)
	end
	for _, p in pieces do
		table.insert(padlock, { part = p, home = p.CFrame })
	end
	return m, body, lid, lidOpen, lockBody
end

local function dropPadlock()
	local floorAt = padlock[1].home * CFrame.new(0, -1.0 + 0.11, -0.5)
	local landing = CFrame.new(floorAt.Position) * CFrame.Angles(math.pi / 2, math.random() * 6, 0)
	local delta = landing * padlock[1].home:Inverse()
	for _, p in padlock do
		TweenService:Create(
			p.part,
			TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ CFrame = delta * p.home }
		):Play()
	end
	-- (The floor's thud as it lands.)
	task.delay(0.35, function()
		Net.Event:FireAllClients("Sfx", "Click", floorAt.Position, { Volume = 0.6, PlaybackSpeed = 0.5 })
	end)
end

function Footlocker.build(game_, groupName: string)
	Game = game_
	group = groupName
	local school = Game.Map.School
	local parent = school and school.Model
	if not parent or not Game.Combo then
		return
	end
	local _, body, lid, lidOpen, lockBody = build(parent)
	container = Game.Search.container(body, {
		group = group,
		label = "Coach's footlocker",
		time = 1.6,
		noise = 16,
		lid = lid,
		lidOpen = lidOpen,
	})
	lock = Game.Combo.lock(lockBody, {
		group = group,
		label = "Coach's padlock",
		digits = 3,
		hint = "Stencilled on the lid: COACH R. He wrote the number down somewhere.",
		onOpen = function(player: Player?)
			dropPadlock()
			if container and not container.searched then
				container.prompt.Enabled = true
			end
			if player then
				Game.Nights.notify(player, "The padlock drops. The lid's free.", WARN)
			end
		end,
	})
	for _, d in parent:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Chalkboard" then
			table.insert(boards, d)
		end
	end
end

-- Round start (after Search.reset, before fillRound): a new number, written somewhere new.
function Footlocker.reset(rng: Random)
	if not lock or not container then
		return
	end
	for _, p in padlock do
		p.part.CFrame = p.home
	end
	Game.Combo.reset(group)
	-- (Three different digits: easier to read off a smudged board, and nothing like 000.)
	local pool = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 }
	local code = ""
	for _ = 1, 3 do
		code ..= tostring(table.remove(pool, rng:NextInteger(1, #pool)))
	end
	lock.set(code)
	local spaced =
		string.format("%s · %s · %s", string.sub(code, 1, 1), string.sub(code, 2, 2), string.sub(code, 3, 3))
	container.prompt.Enabled = false
	Game.Search.fillAmong({ container }, {
		{
			item = "Fuse",
			text = "Under a whistle and a jersey: a FUSE. And a photo, taped inside the lid.",
			fn = function(player: Player)
				local b = player:GetAttribute("Battery") or 0
				player:SetAttribute("Battery", math.min(Config.BatteryMax, b + 30))
				Game.Round.reward(player, 5, "The coach's footlocker")
				Story.show(player, "coach")
			end,
		},
	}, rng)
	if clueGui then
		clueGui:Destroy()
		clueGui = nil
	end
	deskClue = nil
	if #boards > 0 and rng:NextNumber() < 0.55 then
		local board = boards[rng:NextInteger(1, #boards)]
		-- A note taped to the brick just under the board, below one corner, in the coach's blocky
		-- capitals (on the slate itself it would cover the chalk message).
		local side = if rng:NextNumber() < 0.5 then 1 else -1
		local note = Build.part({
			Name = "ComboClue",
			Size = Vector3.new(2, 1.5, 0.04),
			CFrame = board.CFrame
				* CFrame.new(side * (board.Size.X / 2 - 1.6), -board.Size.Y / 2 - 1.2, board.Size.Z / 2 + 0.01)
				* CFrame.Angles(0, 0, math.rad(rng:NextNumber(-7, 7))),
			Color = Color3.fromRGB(228, 216, 162),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CastShadow = false,
			Parent = board.Parent,
		})
		Build.new("Part", {
			Name = "Tape",
			Size = Vector3.new(0.7, 0.22, 0.05),
			CFrame = note.CFrame * CFrame.new(0, 0.7, -0.01) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-10, 10))),
			Color = Color3.fromRGB(210, 206, 190),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.35,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = note,
		})
		Build.label(note, "COACH R.\nLOCKER\n" .. spaced, {
			Font = Enum.Font.PermanentMarker,
			TextColor3 = Color3.fromRGB(38, 34, 58),
		})
		clueGui = note
		clueWhere = "chalkboard @ " .. string.format("%.0f, %.0f", board.Position.X, board.Position.Z)
	else
		deskClue = {
			text = 'A slip of paper, in blocky capitals: "LOCKER ' .. spaced .. ". DON'T LOSE THIS AGAIN, ROURKE.\"",
		}
		clueWhere = "a staff desk"
	end
	if game:GetService("RunService"):IsStudio() then
		print("[Night1] coach's padlock: " .. code .. " (" .. clueWhere .. ")")
	end
end

-- fillRound: the slip goes in one of the staff desks this round (nil = it's on a chalkboard).
function Footlocker.deskClue()
	return deskClue
end

function Footlocker.debug(): string
	if not lock then
		return "no footlocker"
	end
	return string.format("code %s · clue: %s · open=%s", lock.code, clueWhere, tostring(lock.open))
end

-- Studio: spring it.
function Footlocker.open(player: Player?)
	if lock then
		Game.Combo.force(lock, player)
	end
end

return Footlocker
