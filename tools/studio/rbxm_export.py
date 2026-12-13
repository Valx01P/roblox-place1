#!/usr/bin/env python3
"""rbxm_export.py <instance path> <out.rbxm>   — save one instance of the open place (Edit DataModel) as a
binary model file, e.g.  rbxm_export.py ServerStorage.CreatorStore ../../assets/CreatorStore.rbxm
Uses SerializationService in Studio; the bytes come back base64 in chunks through the MCP bridge."""
import base64, json, os, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
def lua(code, timeout=300):
    env = dict(os.environ, STUDIO_TIMEOUT=str(timeout))
    p = subprocess.run([sys.executable, os.path.join(here, "studio.py"), "execute_luau", json.dumps({"datamodel_type": "Edit", "code": code})], capture_output=True, text=True, env=env)
    if p.returncode != 0:
        sys.exit("studio call failed: " + (p.stdout + p.stderr)[:600])
    return p.stdout.rstrip("\n")
path, out = sys.argv[1], sys.argv[2]
n = lua("""
local inst = game
for seg in ("%s"):gmatch("[^%%.]+") do
	inst = if seg == "Workspace" then workspace else inst:FindFirstChild(seg)
	assert(inst, "no " .. seg)
end
local buf = game:GetService("SerializationService"):SerializeInstancesAsync({ inst })
local enc = game:GetService("EncodingService"):Base64Encode(buf)
shared.__rbxm = buffer.tostring(enc)
return tostring(buffer.len(buf)) .. " " .. tostring(#shared.__rbxm) .. " " .. tostring(#inst:GetDescendants())
""" % path)
raw_len, b64_len, desc = (int(x) for x in n.split())
CH = 60000  # (the bridge cuts a reply off at 100,000 characters)
parts = []
for a in range(1, b64_len + 1, CH):
    b = min(b64_len, a + CH - 1)
    piece = lua("return string.sub(shared.__rbxm, %d, %d)" % (a, b))
    assert len(piece) == b - a + 1, "chunk at %d came back %d long, wanted %d" % (a, len(piece), b - a + 1)
    parts.append(piece)
lua("shared.__rbxm = nil return 'ok'")
data = base64.b64decode("".join(parts))
assert len(data) == raw_len, (len(data), raw_len)
assert data[:8] == b"<roblox!", data[:8]
tmp = out + ".tmp"
open(tmp, "wb").write(data)
os.replace(tmp, out)
print("wrote %s: %d bytes, %d descendants" % (out, raw_len, desc))
