-- Tiny event bus for sounds the monster can hear.
-- Noise.emit(position, radius, kind, sourcePlayer?)

local Noise = {}

local listeners: { (Vector3, number, string, Player?) -> () } = {}

function Noise.emit(position: Vector3, radius: number, kind: string, source: Player?)
	for _, fn in listeners do
		task.spawn(fn, position, radius, kind, source)
	end
end

function Noise.listen(fn: (Vector3, number, string, Player?) -> ())
	table.insert(listeners, fn)
end

return Noise
