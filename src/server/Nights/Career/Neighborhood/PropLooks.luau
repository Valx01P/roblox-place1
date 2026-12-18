-- ModuleScript → Server.Nights.Career.Neighborhood.PropLooks
-- The new looks of the furniture and fittings in the houses (2026-12-17). The owner: "in the
-- basements and other parts of the house, the assets need to be more refined, like i dont like
-- generic shapes, that looks bad, update them all to be better, or make custom better ones with
-- blender or something". The bar is the loot's (docs/LOOT-MODELS.md): a silhouette no box has,
-- and the small true details a hand would find on the real thing.
--
-- THE SWITCH is Shared.CareerLooks' NEW_HOUSE_PROPS (false: nothing here builds anything, and
-- every piece is the build it was); a kind in its OLD_PROPS keeps its old build on its own.
--
-- A look takes the place of the furniture builder of the same name (Neighborhood/Furniture's B,
-- after FurnitureDetail's have taken theirs: `install`), and is handed the builder it replaces.
-- Two ways:
--   • a generated mesh, a template in ServerStorage.CreatorStore.Props (assets/props/prompts.json,
--     made with tools/studio/loot_gen.py --set props, as the loot's are). One MeshPart, fitted
--     to the box the old build filled; how high it stands where loot is set down was measured on
--     the mesh and is kept on the template (Top1, Top2...), so loot rests on it, not in it.
--     Without its template a look hands the job back to the old builder: a place whose store
--     wasn't stocked is just furnished as it was.
--   • a finer build from parts, where a mesh would be wrong: what's made to a length (a rack, a
--     kitchen counter's worktop), what loot stands inside (a bookcase), what hangs on a wall.
-- The rules every look keeps:
--   • the footprint and the height of the old build (rooms are laid out by them);
--   • the same loot spots, in the same order (a spot is as high as the new top there);
--   • THE SAME DRAWS from the room's dice, in the same order, before anything else: a room's
--     pieces share one stream, so one draw more or less would move every later piece of the room
--     (and its loot). A look that wants dice of its own takes Parts.own(cf);
--   • one Model a piece, its PrimaryPart the mesh (or the body), nothing invisible in it and no
--     tag on it: Career/Demolish takes a furniture Model as one rigid piece, leaves an invisible
--     part where it stood and never moves a tagged one. What hangs on the wall over a piece is its
--     own Model, as in FurnitureDetail;
--   • nothing here is loot, and nothing here is named "Inside".
-- A mesh is textured, so Map/Albedo and a part's Color leave it alone: where the old build drew a
-- colour (an armchair's fabric), the look tints the mesh through its SurfaceAppearance when the
-- template has one (`tint`), and is the template's own colour when it has none.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.CareerLooks)
local Parts = require(script.Parent.Parts)

type Spots = { loot: { CFrame }, big: { CFrame }, safe: Model?, speaker: BasePart? }
type Builder = (parent: Instance, cf: CFrame, rng: Random, o: { [string]: any }) -> Spots
type Look = (old: Builder, parent: Instance, cf: CFrame, rng: Random, o: { [string]: any }) -> Spots

local PropLooks = {}

-- The templates --------------------------------------------------------------------------------------------

local function templateOf(id: string): (Model?, MeshPart?)
	local t = Parts.template("Props/" .. id)
	if t and t:IsA("Model") then
		local mesh = t:FindFirstChildWhichIsA("MeshPart", true)
		if mesh then
			return t, mesh
		end
	end
	return nil, nil
end

local function has(...: string): boolean
	for _, id in { ... } do
		if not templateOf(id) then
			return false
		end
	end
	return true
end
PropLooks.has = has

local NEW: { [string]: Look } = {}

-- Install ------------------------------------------------------------------------------------------------------

-- Each kind of `B` (Furniture's builders) that has a look here and isn't kept old wears it: the
-- look is handed the builder it replaces. Furniture.luau calls this once, before it wraps its
-- builders for the loot's marks.
function PropLooks.install(B: { [string]: Builder })
	if not Looks.NEW_HOUSE_PROPS then
		return
	end
	for kind, look in NEW do
		local old = B[kind]
		if old and Looks.prop(kind) then
			B[kind] = function(p, cf, rng, o)
				return look(old, p, cf, rng, o or {})
			end
		end
	end
end

return PropLooks
