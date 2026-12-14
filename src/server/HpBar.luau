-- ModuleScript → Server.HpBar
-- What's left of something's health, said on its model for the bar clients draw over it while
-- it's being hurt (client HealthBars). 2026-12-14, the owner: "when i shoot at cops they should
-- also have an hp bar, security too, and monsters". Whoever keeps a thing's health calls set as
-- it drops: an officer (Career/Cops' hurt), a security guard (Career/Guards), a creature
-- (server/Minions), the teacher (server/Monster). The police helicopter says its own (attrs Hp
-- and MaxHp: Career/Helicopter) and cars theirs (CarHP: client CarHealth).
-- The model gets the tag HpBar and the attribute HpBar, 0..1 of its health. Nothing here draws
-- anything: the switch is the client's (HealthBars' HP_BARS).
--
--   HpBar.set(model, hp, max)    its health dropped (or was set): the share that's left
--   HpBar.mend(model, hp, max)   it healed: said only for something that has been hurt (no tag
--                                and no attribute for the whole and let be)

local CollectionService = game:GetService("CollectionService")

local HpBar = {}

local TAG = "HpBar"
local ATTR = "HpBar"
local STEP = 200 -- of the bar's length: no attribute sent for less than a two-hundredth

function HpBar.set(model: Instance?, hp: number, max: number)
	if not model or not model.Parent or not (max > 0) then
		return
	end
	local k = math.floor(math.clamp(hp / max, 0, 1) * STEP + 0.5) / STEP
	if model:GetAttribute(ATTR) ~= k then
		model:SetAttribute(ATTR, k)
	end
	if not CollectionService:HasTag(model, TAG) then
		CollectionService:AddTag(model, TAG)
	end
end

function HpBar.mend(model: Instance?, hp: number, max: number)
	if model and model:GetAttribute(ATTR) ~= nil then
		HpBar.set(model, hp, max)
	end
end

return HpBar
