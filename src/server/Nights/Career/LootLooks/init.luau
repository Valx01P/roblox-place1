-- ModuleScript → Server.Nights.Career.LootLooks (folder-module)
-- The new looks of loot (docs/LOOT-MODELS.md). Career/Loot asks here first for a kind's model, and
-- builds its own old one (its `parts`, or its Creator Store model) when this has none.
--
--   • LootLooks.build(id) → Model?, BasePart?   a fresh model of kind `id`, its base centre on its
--     pivot (front -Z), and the part to be its Handle. Career/Loot finishes it (welds, prompt,
--     tags) as it does its own builds. Nil when the kind has no new look, or the switch
--     (Shared.CareerLooks) says the old one: NEW_LOOT_MODELS off, or the kind listed in OLD.
--   • LootLooks.kindOf(id) → "mesh" | "build" | nil   which of the two it would be.
--   • The looks come in packs, the child modules here, each `{ builds = { [id] = function },
--     meshes = { id, ... }, tints = { [id] = Color3 } }` (any may be missing). One pack came with
--     each commit (Safe, Framed, Small, Showpieces; then Household, Heirlooms, Shops, Flat;
--     then Jewels), so `git revert` of one takes its file away and nothing else changes. Kit is
--     not a pack: it's what the builds are put together with.
--       builds   parts put together in code, for what the generator does badly: flat things (a
--                phone, a television, a framed painting) and the small safe.
--       meshes   kinds whose template is in ServerStorage.CreatorStore.Loot.<id>: made with
--                Studio's mesh generator by tools/studio/loot_gen.py from the prompt in
--                assets/loot/prompts.json (one MeshPart with its own texture), kept in
--                assets/CreatorStore.rbxm. A template no pack lists is never used.
--     A build wins over a mesh of the same id.
--       tints    { [id] = Color3 } for a mesh that came out pale (a gold bracelet the colour of
--                butter): its texture is multiplied by that colour, through the SurfaceAppearance
--                named Tint its template was given ("tint": true in the prompt file).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Looks = require(ReplicatedStorage.Shared.CareerLooks)

local LootLooks = {}

local BUILDS: { [string]: () -> (Model, BasePart) } = {}
local MESHES: { [string]: boolean } = {}
local TINTS: { [string]: Color3 } = {}

for _, mod in script:GetChildren() do
	if mod:IsA("ModuleScript") and mod.Name ~= "Kit" then
		local ok, pack = pcall(require, mod)
		if ok and typeof(pack) == "table" then
			for id, fn in pack.builds or {} do
				BUILDS[id] = fn
			end
			for _, id in pack.meshes or {} do
				MESHES[id] = true
			end
			for id, c in pack.tints or {} do
				TINTS[id] = c
			end
		else
			warn("[Career] loot looks: " .. mod.Name .. " failed:", pack)
		end
	end
end

local function meshOf(id: string): Model?
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local f = MESHES[id] and store and store:FindFirstChild("Loot")
	local t = f and f:FindFirstChild(id)
	return if t and t:IsA("Model") then t else nil
end

function LootLooks.kindOf(id: string): string?
	if not Looks.on(id) then
		return nil
	end
	return if BUILDS[id] then "build" elseif meshOf(id) then "mesh" else nil
end

function LootLooks.build(id: string): (Model?, BasePart?)
	local how = LootLooks.kindOf(id)
	if how == "build" then
		return BUILDS[id]()
	elseif how == "mesh" then
		local m = (meshOf(id) :: Model):Clone()
		local main: BasePart? = nil
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				if not main or d.Size.Magnitude > main.Size.Magnitude then
					main = d
				end
			end
		end
		if main then
			local c = TINTS[id]
			local sa = if c then main:FindFirstChildWhichIsA("SurfaceAppearance") else nil
			if c and sa then
				sa.Color = c
			end
			return m, main
		end
		m:Destroy()
	end
	return nil, nil
end

return LootLooks
