#!/usr/bin/env python3
"""dbg.py <cmd> [a] [b] [c]  — ServerStorage.GigglesDebug:Invoke(cmd, a, b, c) in the running playtest's server.
Arguments: numbers and true/false are passed as such, everything else as a string. Prints the result as JSON."""
import json, subprocess, sys, os
def lit(s):
    if s in ("true", "false", "nil"):
        return s
    try:
        float(s); return s
    except ValueError:
        return json.dumps(s)
args = ", ".join(lit(a) for a in sys.argv[1:])
code = """
local H = game:GetService("HttpService")
local function plain(v, depth)
	depth = depth or 0
	local t = typeof(v)
	if t == "table" then
		if depth > 5 then return "<deep>" end
		local out = {}
		for k, x in v do out[tostring(k)] = plain(x, depth + 1) end
		return out
	elseif t == "number" or t == "boolean" or t == "string" or t == "nil" then
		return v
	end
	return tostring(v)
end
local ok, res = pcall(function() return game.ServerStorage.GigglesDebug:Invoke(%s) end)
if not ok then return "ERROR: " .. tostring(res) end
local ok2, js = pcall(function() return H:JSONEncode(plain(res)) end)
return if ok2 then js else tostring(res)
""" % args
here = os.path.dirname(os.path.abspath(__file__))
p = subprocess.run([sys.executable, os.path.join(here, "studio.py"), "execute_luau", json.dumps({"datamodel_type": "Server", "code": code})], capture_output=True, text=True)
print((p.stdout or p.stderr).strip())
