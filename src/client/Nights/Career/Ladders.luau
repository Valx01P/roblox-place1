-- ModuleScript → Client.Nights.Career.Ladders
-- A ladder a player climbs (2026-12-16, the owner: "also the ladder in the scare crow field has
-- no collision"). The server builds a ladder as trim and marks where it's climbed: a part
-- tagged "CareerLadder", unseen and solid to nothing, whose place and size are a truss's (the
-- field's lean-to: server Career/Neighborhood/Field's LADDER_CLIMBS). Here, on this screen only,
-- a truss is stood in that place: the part every humanoid climbs by itself, whatever is steering
-- it (the keyboard, a gamepad's stick, a touch screen's), with nothing of ours in the way.
--
-- Why here and not on the server: your own body is moved by your own machine, so a truss that
-- only this screen has is climbed like any other. Nothing the server moves ever meets it: a
-- creature, an officer or a resident can't walk into it, climb it or get stuck on it, paths are
-- planned as if it weren't there, and a car goes through the ladder as it always did (the
-- lean-to behind it is the wall). A fall is still the server's to judge (Career/Body, from how
-- the body moves): a climb is slow, so it's no fall.
--
-- The truss is unseen, casts nothing and isn't found by rays (a shot, a look, a reach go
-- through it as they go through the ladder's rungs). No mark, no truss: with the server's
-- switch off nothing here does anything.

local CollectionService = game:GetService("CollectionService")

local Ladders = {}

local TAG = "CareerLadder"

local made: { [Instance]: TrussPart } = {}
local folder: Folder? = nil

local function holder(): Folder
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "CareerLadders"
		f.Parent = workspace
		folder = f
	end
	return folder :: Folder
end

local function place(mark: BasePart, truss: TrussPart)
	truss.Size = mark.Size
	truss.CFrame = mark.CFrame
end

local function add(mark: Instance)
	if not mark:IsA("BasePart") or made[mark] then
		return
	end
	local truss = Instance.new("TrussPart")
	truss.Name = "LadderClimb"
	truss.Anchored = true
	truss.Transparency = 1
	truss.CastShadow = false
	truss.CanCollide = true
	truss.CanQuery = false
	truss.CanTouch = false
	place(mark, truss)
	truss.Parent = holder()
	made[mark] = truss
	-- (A mark that's moved or resized takes its truss with it.)
	mark:GetPropertyChangedSignal("CFrame"):Connect(function()
		place(mark, truss)
	end)
	mark:GetPropertyChangedSignal("Size"):Connect(function()
		place(mark, truss)
	end)
end

local function remove(mark: Instance)
	local truss = made[mark]
	made[mark] = nil
	if truss then
		truss:Destroy()
	end
end

function Ladders.init(_ctx: any)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, mark in CollectionService:GetTagged(TAG) do
		add(mark)
	end
end

return Ladders
