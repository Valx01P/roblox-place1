-- SNAPSHOT ONLY: editing this file does NOT change your game.
-- The real Script lives inside a model in Studio at:
--   Workspace.Structures.Smithy.Bellows.FirePart.Script
-- (the template copies it into every matching model)

local sparks = script.Parent:WaitForChild("Sparks")
while wait() do
	sparks.Acceleration = Vector3.new(math.random(-10,10),math.random(-10,5),math.random(-10,10))
end