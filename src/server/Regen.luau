-- ModuleScript → ServerScriptService.Server.Regen
-- Health that comes back to a monster left alone a while (Career: docs/CAREER.md, "Monsters
-- heal"). A Minions def's `regen`, or a killable Monster profile's (`killable.regen`): true for the
-- defaults below, or a table overriding some of them. Nothing else has one: the police, guards
-- and residents never heal.
--   Regen.step(cfg, hp, max, hurtAt, t, dt) -> number
--       its health `dt` seconds on: unchanged within `after` seconds of its last hurt (hurtAt, an
--       os.clock() like t), at 0 or below (dead stays dead) and at max or over; else `rate` of
--       max a second more, up to max. Callers leave out the times it's down or stunned.

local Regen = {}

local DEFAULTS = {
	after = 8, -- seconds since the last hurt before it starts (any new hurt starts the wait over)
	rate = 0.1, -- of its full health a second (nothing to full in 10 s)
}
Regen.DEFAULTS = DEFAULTS

function Regen.step(cfg: any, hp: number, max: number, hurtAt: number, t: number, dt: number): number
	if not cfg or hp <= 0 or hp >= max or not (dt > 0) then
		return hp
	end
	local c = if type(cfg) == "table" then cfg else DEFAULTS
	if t - hurtAt < (c.after or DEFAULTS.after) then
		return hp
	end
	return math.min(max, hp + max * (c.rate or DEFAULTS.rate) * dt)
end

return Regen
