-- ModuleScript → StarterPlayerScripts.Client.Areas
-- Night maps tell the client's mood systems where they are. Atmosphere (colour grade, fog,
-- lightning) and World (Night 1's ambience beds, reverb) ask Areas.at(cameraPosition) first;
-- with no area there they fall back to Night 1's woods / school / lobby rules.
--
--   Areas.register({
--     name = "Mine",                       -- unique; also the Atmosphere grade's name
--     contains = function(p: Vector3): boolean,
--     grade = { ...Atmosphere Grade fields... }?,  -- see Atmosphere.luau `type Grade`; with none,
--                         -- the colour is the next area's down that has one (Areas.gradeAt)
--     woods = 0,          -- Night 1 crickets + wind volume multiplier here (default 0)
--     reverb = Enum.ReverbType.Cave?,
--     priority = 0?,      -- higher wins when areas overlap
--   })

local Areas = {}

export type Area = {
	name: string,
	contains: (Vector3) -> boolean,
	grade: { [string]: any }?,
	woods: number?,
	reverb: Enum.ReverbType?,
	priority: number?,
}

local list: { Area } = {}
local listeners: { (Area) -> () } = {}

function Areas.register(area: Area)
	for i, a in list do
		if a.name == area.name then
			table.remove(list, i)
			break
		end
	end
	table.insert(list, area)
	table.sort(list, function(a, b)
		return (a.priority or 0) > (b.priority or 0)
	end)
	for _, fn in listeners do
		task.spawn(fn, area)
	end
end

function Areas.at(p: Vector3): Area?
	for _, a in list do
		local ok, inside = pcall(a.contains, p)
		if ok and inside then
			return a
		end
	end
	return nil
end

-- The area whose colour grade applies at `p`: the first one there that has a grade. (An area with
-- none, like the Career truck's cargo box, keeps its sound and leaves the colour to whatever is
-- under it, so stepping into it changes nothing you see.)
function Areas.gradeAt(p: Vector3): Area?
	for _, a in list do
		if a.grade then
			local ok, inside = pcall(a.contains, p)
			if ok and inside then
				return a
			end
		end
	end
	return nil
end

function Areas.all(): { Area }
	return list
end

-- Called for every area registered (now and later); Atmosphere uses it to learn grades.
function Areas.onRegistered(fn: (Area) -> ())
	table.insert(listeners, fn)
	for _, a in list do
		task.spawn(fn, a)
	end
end

return Areas
