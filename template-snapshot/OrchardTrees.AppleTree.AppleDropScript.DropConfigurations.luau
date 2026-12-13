-- SNAPSHOT ONLY: editing this file does NOT change your game.
-- The real ModuleScript lives inside a model in Studio at:
--   Workspace.Orchard Trees.AppleTree.AppleDropScript.DropConfigurations
-- (the template copies it into every matching model)

local Configurations = {}

Configurations.MaxApplesAtATime = 5 -- the maximum amount of apples that can be on the ground at one time
Configurations.MaxWaitForApple = 30	-- the maximum amount of time that can pass before an apple will fall from the tree
Configurations.MinWaitForApple = 10	-- the minimum amount of time that can pass before an apple will fall from the tree

return Configurations
