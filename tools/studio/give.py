#!/usr/bin/env python3
"""give.py stage|check|upload|list|status [Key ...]   — the models we give away on the Creator Store.

The owner, 2026-12-15: "i wanna give back to the community, so for all the assets we made and have
in the game ... you can upload them and list them for free in the creator store". SHELVED the same
day, before anything was uploaded: "forget about the give away, since this is a moderation risk,
i'll do more research on my own", "keep it in the footnotes in case i do decide and we come back".
stage and check have been run (82 models); upload and list have never run and are untested.
What goes, under what name, and what is held back and why: assets/give/manifest.json. Only things
this project made itself are in it; the free models other creators made (most of
ServerStorage.CreatorStore) are not ours to list and never go.

  stage    In YOUR OWN Studio window (Edit mode, STUDIO_ID set, a place built with `rojo build`):
           copy each model out of ServerStorage.CreatorStore into ServerStorage.Give under its
           store name, with the game's own attributes taken off, and have Studio write each one
           to OUT/<Key>.rbxm (tools/studio/rbxm_export.py). Writes OUT/staged.json.
  check    Read every staged file back (lune) and say what is in it: one root, no scripts.
  upload   Send each staged file that has no asset id yet to the owner's inventory (Open Cloud
           Assets API through the Studio bridge's open_cloud_invoke: it runs as the signed-in
           creator, with the scopes and the upload folder they approved in Studio: Assistant
           Settings -> MCP Permissions). Records ids in assets/give/published.json.
  list     Put each uploaded model on the Creator Store, free (creator-store-products API).
  status   What is staged, uploaded, listed, held.

Entries with "hold" in the manifest are staged but never uploaded or listed unless named on the
command line together with --held (the owner's decision, not the tool's).
OUT is $GIVE_OUT, or <repo>/build/give. Nothing here publishes a place or touches a game.
"""
import json, os, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
OUT = os.environ.get("GIVE_OUT") or os.path.join(REPO, "build", "give")
MANIFEST = os.path.join(REPO, "assets", "give", "manifest.json")
PUBLISHED = os.path.join(REPO, "assets", "give", "published.json")
LUNE = os.path.expanduser("~/.rokit/bin/lune")


def studio(tool, args, timeout=300):
    env = dict(os.environ, STUDIO_TIMEOUT=str(timeout))
    p = subprocess.run([sys.executable, os.path.join(HERE, "studio.py"), tool, json.dumps(args)], capture_output=True, text=True, env=env)
    return (p.stdout + p.stderr).strip()


def lua(code, timeout=300):
    return studio("execute_luau", {"datamodel_type": "Edit", "code": code}, timeout)


def load(path, default):
    return json.load(open(path)) if os.path.exists(path) else default


def save(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        json.dump(data, f, indent=1, sort_keys=True)
        f.write("\n")
    os.replace(tmp, path)


def entries(keys, held):
    all_ = load(MANIFEST, {"models": []})["models"]
    if keys:
        unknown = [k for k in keys if k not in {e["key"] for e in all_}]
        if unknown:
            sys.exit("not in the manifest: " + ", ".join(unknown))
        all_ = [e for e in all_ if e["key"] in keys]
    return [e for e in all_ if held or not e.get("hold")]


STAGE = """
local SS = game:GetService("ServerStorage")
local store = SS:FindFirstChild("CreatorStore")
assert(store, "no ServerStorage.CreatorStore: open a place built with rojo build")
local give = SS:FindFirstChild("Give") or Instance.new("Folder")
give.Name = "Give"
give.Parent = SS
local list = game:GetService("HttpService"):JSONDecode([==[%s]==])
local out = {}
for _, e in list do
	local at = store
	for seg in string.gmatch(e.from, "[^/]+") do
		at = at and at:FindFirstChild(seg)
	end
	if not at then
		out[e.key] = { error = "no " .. e.from }
		continue
	end
	local old = give:FindFirstChild(e.name)
	if old then
		old:Destroy()
	end
	local m = at:Clone()
	local tris = m:GetAttribute("Triangles")
	for k in m:GetAttributes() do
		m:SetAttribute(k, nil) -- (the game's own notes: where it came from, how it was turned)
	end
	m.Name = e.name
	local parts, meshes, scripts, biggest, size = 0, 0, 0, nil, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > size then
				biggest, size = d, v
			end
			if d:IsA("MeshPart") then
				meshes += 1
			end
		elseif d:IsA("LuaSourceContainer") then
			scripts += 1
		end
	end
	local root = m:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		m.PrimaryPart = root
	elseif not m.PrimaryPart then
		m.PrimaryPart = biggest
	end
	if parts == 1 and biggest then
		biggest.Name = e.name -- (a one-piece prop: the piece is named as the prop is)
	end
	m.Parent = give
	local ext = m:GetExtentsSize()
	out[e.key] = {
		name = m.Name,
		parts = parts,
		meshes = meshes,
		scripts = scripts,
		triangles = tris,
		instances = #m:GetDescendants() + 1,
		humanoid = m:FindFirstChildOfClass("Humanoid") ~= nil,
		size = { math.round(ext.X * 100) / 100, math.round(ext.Y * 100) / 100, math.round(ext.Z * 100) / 100 },
	}
end
return game:GetService("HttpService"):JSONEncode(out)
"""


def stage(keys, held):
    es = entries(keys, True)  # (held ones are staged too: staging publishes nothing)
    os.makedirs(OUT, exist_ok=True)
    staged = load(os.path.join(OUT, "staged.json"), {})
    for i in range(0, len(es), 20):
        chunk = [{"key": e["key"], "from": e["from"], "name": e["name"]} for e in es[i : i + 20]]
        raw = lua(STAGE % json.dumps(chunk))
        try:
            info = json.loads(raw)
        except Exception:
            sys.exit("stage failed: " + raw[:800])
        for e in es[i : i + 20]:
            got = info.get(e["key"], {"error": "no answer"})
            if got.get("error"):
                print("  %-22s %s" % (e["key"], got["error"]))
                continue
            if got["scripts"]:
                print("  %-22s has %d scripts: not exported" % (e["key"], got["scripts"]))
                continue
            path = os.path.join(OUT, e["key"] + ".rbxm")
            p = subprocess.run([sys.executable, os.path.join(HERE, "rbxm_export.py"), "ServerStorage.Give." + e["name"], path], capture_output=True, text=True)
            if p.returncode != 0:
                print("  %-22s export failed: %s" % (e["key"], (p.stdout + p.stderr)[:200]))
                continue
            got["file"] = path
            got["bytes"] = os.path.getsize(path)
            staged[e["key"]] = got
            print("  %-22s %-28s %3d parts %6s tris %7d bytes  %s" % (e["key"], got["name"], got["parts"], got.get("triangles") or "-", got["bytes"], "x".join(str(v) for v in got["size"])))
        save(os.path.join(OUT, "staged.json"), staged)
    print("staged %d of %d in %s" % (sum(1 for e in es if e["key"] in staged), len(es), OUT))


CHECK = """
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local bad = 0
for _, path in process.args do
	local roots = roblox.deserializeModel(fs.readFile(path))
	local scripts, n = 0, 0
	for _, r in roots do
		for _, d in r:GetDescendants() do
			n += 1
			if d.ClassName == "Script" or d.ClassName == "LocalScript" or d.ClassName == "ModuleScript" then
				scripts += 1
			end
		end
	end
	local ok = #roots == 1 and scripts == 0
	if not ok then
		bad += 1
	end
	print(string.format("%s  %s  roots=%d  %s '%s'  descendants=%d  scripts=%d", if ok then "ok " else "BAD", path:match("[^/]+$"), #roots, roots[1] and roots[1].ClassName or "?", roots[1] and roots[1].Name or "?", n, scripts))
end
print(bad == 0 and "all ok" or (bad .. " bad"))
"""


def check(keys, held):
    staged = load(os.path.join(OUT, "staged.json"), {})
    files = [staged[e["key"]]["file"] for e in entries(keys, True) if e["key"] in staged]
    script = os.path.join(OUT, "_check.luau")
    open(script, "w").write(CHECK)
    for i in range(0, len(files), 40):
        p = subprocess.run([LUNE, "run", script] + files[i : i + 40], capture_output=True, text=True)
        print((p.stdout + p.stderr).strip())
    os.remove(script)


def cloud(method, endpoint, body=None, files=None, scopes=None, multipart=False):
    args = {"method": method, "endpoint": endpoint}
    if body is not None:
        args["body"] = json.dumps(body)
    if files:
        args["files"] = files
    if multipart:
        args["bodyEncoding"] = "multipart"
    if scopes:
        args["scopes"] = scopes
    raw = studio("open_cloud_invoke", args, 180)
    try:
        return json.loads(raw), raw
    except Exception:
        return None, raw


def body_of(answer):
    """The response body of an open_cloud_invoke answer, as a dict if it is JSON."""
    if not isinstance(answer, dict):
        return {}
    b = answer.get("body", answer.get("responseBody", answer))
    if isinstance(b, str):
        try:
            b = json.loads(b)
        except Exception:
            b = {"text": b}
    return b if isinstance(b, dict) else {}


def user_id():
    raw = lua('return tostring(game:GetService("StudioService"):GetUserId())', 60)
    digits = "".join(c for c in raw if c.isdigit())
    if not digits:
        sys.exit("could not read the signed-in user's id: " + raw[:200])
    return digits


def upload(keys, held):
    staged = load(os.path.join(OUT, "staged.json"), {})
    pub = load(PUBLISHED, {})
    uid = user_id()
    for e in entries(keys, held):
        k = e["key"]
        if pub.get(k, {}).get("assetId"):
            continue
        if k not in staged:
            print("  %-22s not staged" % k)
            continue
        tris = staged[k].get("triangles")
        text = e["description"].replace("{triangles}", "{:,}".format(int(tris)) if tris else "a few thousand")
        request = {"assetType": "Model", "displayName": e["title"][:50], "description": text[:1000], "creationContext": {"creator": {"userId": uid}}}
        ans, raw = cloud("POST", "/assets/v1/assets", {"request": request}, [{"name": "fileContent", "path": staged[k]["file"], "contentType": "model/x-rbxm"}], ["asset:read", "asset:write"])
        b = body_of(ans)
        op = b.get("operationId") or (b.get("path", "").split("/")[-1] if b.get("path") else None)
        if not op:
            print("  %-22s upload refused: %s" % (k, raw[:400]))
            if "granted" in raw or "approve" in raw or "MCP Permissions" in raw:
                sys.exit("stopped: the creator has to allow this in Studio (Assistant Settings -> MCP Permissions)")
            continue
        asset = None
        for _ in range(30):
            time.sleep(2)
            ans2, raw2 = cloud("GET", "/assets/v1/operations/" + op, scopes=["asset:read"])
            b2 = body_of(ans2)
            if b2.get("done"):
                asset = (b2.get("response") or {}).get("assetId")
                if not asset:
                    print("  %-22s finished without an id: %s" % (k, raw2[:400]))
                break
        if asset:
            pub[k] = {"assetId": str(asset), "title": e["title"], "uploaded": time.strftime("%Y-%m-%d"), "listed": False}
            save(PUBLISHED, pub)
            print("  %-22s uploaded: %s" % (k, asset))
        time.sleep(1)


def list_(keys, held):
    pub = load(PUBLISHED, {})
    for e in entries(keys, held):
        k = e["key"]
        rec = pub.get(k)
        if not rec or not rec.get("assetId") or rec.get("listed"):
            continue
        free = {"currencyCode": "USD", "quantity": {"significand": 0, "exponent": 0}}
        ans, raw = cloud("POST", "/cloud/v2/creator-store-products", {"basePrice": free, "published": True, "modelAssetId": rec["assetId"]}, scopes=["creator-store-product:write"])
        b = body_of(ans)
        if b.get("published") is True:
            rec["listed"] = True
            rec["purchasable"] = b.get("purchasable")
            rec["restrictions"] = b.get("restrictions") or []
            save(PUBLISHED, pub)
            print("  %-22s listed free (obtainable=%s%s)" % (k, b.get("purchasable"), ", restrictions: " + ",".join(rec["restrictions"]) if rec["restrictions"] else ""))
        else:
            print("  %-22s not listed: %s" % (k, raw[:400]))
            if "granted" in raw or "MCP Permissions" in raw:
                sys.exit("stopped: the creator has to allow this in Studio (Assistant Settings -> MCP Permissions)")
        time.sleep(2.2)  # (the API allows 30 a minute)


def status(keys, held):
    staged = load(os.path.join(OUT, "staged.json"), {})
    pub = load(PUBLISHED, {})
    n = {"staged": 0, "uploaded": 0, "listed": 0, "held": 0}
    for e in entries(keys, True):
        k = e["key"]
        rec = pub.get(k, {})
        state = "listed" if rec.get("listed") else "uploaded" if rec.get("assetId") else "staged" if k in staged else "-"
        if e.get("hold"):
            n["held"] += 1
        if state in n:
            n[state] += 1
        print("  %-22s %-9s %-16s %-44s %s" % (k, state, rec.get("assetId", ""), e["title"], ("HELD: " + e["hold"]) if e.get("hold") else ""))
    print(", ".join("%d %s" % (v, k) for k, v in n.items()))


def main():
    a = [x for x in sys.argv[1:] if x != "--held"]
    held = "--held" in sys.argv
    if not a or a[0] not in ("stage", "check", "upload", "list", "status"):
        print(__doc__)
        sys.exit(1)
    if held and len(a) < 2 and a[0] in ("upload", "list"):
        sys.exit("--held needs the keys named: it is never the whole held set at once")
    {"stage": stage, "check": check, "upload": upload, "list": list_, "status": status}[a[0]](a[1:], held)


if __name__ == "__main__":
    main()
