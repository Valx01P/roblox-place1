-- lune run tools/check/compile.luau [dir ...]
-- Compiles every .luau file under the given folders (default: src) with Luau's own compiler and
-- prints what it refuses. This catches what selene can't: "Out of local registers ... exceeded
-- limit 200", too many upvalues, too many constants. Exit code 1 if anything failed.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local roots = if #process.args > 0 then process.args else { "src" }
local failed, count = 0, 0

local function walk(dir: string)
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			walk(path)
		elseif string.sub(name, -5) == ".luau" or string.sub(name, -4) == ".lua" then
			count += 1
			local ok, err = pcall(luau.compile, fs.readFile(path), { optimizationLevel = 1, debugLevel = 1 })
			if not ok then
				failed += 1
				print(path .. ": " .. (string.match(tostring(err), "^[^\n]*") or tostring(err)))
			end
		end
	end
end

for _, root in roots do
	walk(root)
end
print(string.format("%d files, %d failed to compile", count, failed))
if failed > 0 then
	process.exit(1)
end
