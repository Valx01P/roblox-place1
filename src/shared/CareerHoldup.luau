-- ModuleScript → ReplicatedStorage.Shared.CareerHoldup
-- Holding up a shop's cashier (server Career/Holdup; the prompt's showing, client Career/People).
-- 2026-12-18, the owner: "in the gas station or fast food place, if you pull a gun on the
-- cashier, or any projectile weapon, you can rob press e or something to rob them and they'll
-- give you money from the register".

local Config = require(script.Parent.Config)

local CareerHoldup = {}

-- THE SWITCH. false: as it was: a calm clerk takes no notice of a gun in a customer's hand, and
-- the register's money is only had by taking the register.
CareerHoldup.ROB_CASHIER = true

CareerHoldup.PROMPT_TAG = "CareerRobPrompt" -- (the prompt on a cashier with their hands up)
CareerHoldup.HOLD = 1.5 -- seconds the prompt is held to have the register's money handed over

-- What's thrown rather than fired, and still nothing to argue with.
local THROWN = { CareerGrenade = true, CareerPlasmaGrenade = true, CareerMolotov = true }

-- Whether what's in a hand (the player's `Equipped`) is a weapon to hold a shop up with: any
-- gun (every Config.Guns row: the pistol, the rifle, the flamethrower, the launcher, the
-- minigun, the fire staff, the arsenal's), a grenade, a plasma grenade, a molotov. Not the bat,
-- the axe, a rock or a smoke bomb.
function CareerHoldup.ranged(item: any): boolean
	return typeof(item) == "string" and (Config.Guns[item] ~= nil or THROWN[item] == true)
end

return CareerHoldup
