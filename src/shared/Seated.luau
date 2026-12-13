-- ModuleScript → ReplicatedStorage.Shared.Seated
-- Sitting in a vehicle (Night 1's family car: a model with the "Vehicle" attribute; any FreeCar:
-- the "FreeCar" tag), you can only reach what's in it: the glovebox, the key, the radio. The world
-- outside the windows (a bag on the ground, a crate, a door) waits until you get out: server/Search
-- refuses it, and client/Reach takes those prompts out of reach on your screen meanwhile.

local CollectionService = game:GetService("CollectionService")

local Seated = {}

-- The vehicle `character` is sitting in, or nil (on foot, or on a bench: a seat that isn't one).
function Seated.vehicle(character: Model?): Model?
	local h = character and character:FindFirstChildOfClass("Humanoid")
	local seat = h and h.SeatPart
	if not seat then
		return nil
	end
	local m = seat:FindFirstAncestorWhichIsA("Model")
	while m do
		if m:GetAttribute("Vehicle") == true or CollectionService:HasTag(m, "FreeCar") then
			return m
		end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

-- Can `character` reach `inst` from where it is? (Always on foot; from a vehicle's seat, only
-- what's part of that vehicle.)
function Seated.canReach(character: Model?, inst: Instance): boolean
	local v = Seated.vehicle(character)
	return v == nil or inst:IsDescendantOf(v)
end

return Seated
