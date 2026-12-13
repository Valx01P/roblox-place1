-- ModuleScript → Client.Nights.Career.SpellBook
-- The spell book's click (server Career/SpellBook; docs/CAREER.md). With the book in hand:
--   a click aimed at someone (a resident, a guest, a guard, the police: anyone with the Bystander
--   attribute, standing, up to AIM studs off) while any of yours are up (player attr
--   CareerSummons) sends them all at that person: a "Drive" { career = "Spell", target };
--   any other click is the hotbar's own Use, and the server calls one more up out of the ash.
-- Holding the click down never calls up a row of them (the repeats are swallowed).
-- It takes the hotbar's click after client Carry (UI/Hotbar.addIntercept: holding and throwing come
-- first), and takes its place again if a part sets that later.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local SpellBook = {}

local ITEM = "CareerSpellBook"
local AIM = 150 -- studs past you
local RADIUS = 1.5 -- (a near miss still counts: a sphere along the aim when the ray finds nobody)
local GAP = 0.1 -- seconds between sends

local player = Players.LocalPlayer
local hotbar: any = nil
local lastSend = 0

local function personOf(inst: Instance?): Model?
	local node = inst
	while node and node ~= workspace do
		if node:IsA("Model") and node:GetAttribute("Bystander") ~= nil then
			return if node:GetAttribute("BystanderDead") then nil else node
		end
		node = node.Parent
	end
	return nil
end

-- Whoever's under the crosshair (the screen's middle), if anyone.
local function aimed(): Model?
	local cam = workspace.CurrentCamera
	local c = player.Character
	local hd = c and c:FindFirstChild("Head") :: BasePart?
	if not cam or not c or not hd then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filter: { Instance } = { c }
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(filter, minions)
	end
	params.FilterDescendantsInstances = filter
	local origin = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	local length = (origin - hd.Position).Magnitude + AIM -- (third person: the camera's behind you)
	-- (Through glass and the like: up to a few see-through things on the way.)
	for _ = 1, 4 do
		local hit = workspace:Raycast(origin, look * length, params)
		if not hit then
			break
		end
		local who = personOf(hit.Instance)
		if who then
			return who
		end
		local part = hit.Instance
		if part:IsA("BasePart") and part.Transparency > 0.3 then
			table.insert(filter, part)
			params.FilterDescendantsInstances = filter
		else
			break
		end
	end
	local ok, hit = pcall(function()
		return workspace:Spherecast(origin, RADIUS, look * length, params)
	end)
	return if ok and hit then personOf(hit.Instance) else nil
end

local function mine(repeated: boolean): boolean
	if not hotbar or typeof(hotbar.equipped) ~= "function" or hotbar.equipped() ~= ITEM then
		return false
	end
	if repeated then
		return true -- (held down: one click, one thing)
	end
	if (player:GetAttribute("CareerSummons") or 0) < 1 then
		return false
	end
	local who = aimed()
	if not who then
		return false
	end
	local t = os.clock()
	if t - lastSend >= GAP then
		lastSend = t
		Net.Request:FireServer("Drive", { career = "Spell", target = who })
	end
	return true
end

function SpellBook.init(ctx: any)
	hotbar = ctx and ctx.Hotbar
	if not hotbar then
		return
	end
	hotbar.addIntercept(mine, 2) -- (after client Carry: holding and throwing come first)
end

return SpellBook
