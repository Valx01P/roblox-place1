#!/usr/bin/env python3
"""studio.py <tool> ['<json args>' | @args.json]   — one Roblox Studio MCP call through studiod.

Shortcuts:
  studio.py lua <Edit|Server|Client> <file.luau | ->     run Luau (file, or stdin with -)
  studio.py shot <out.png> [x y z  lx ly lz]             screenshot
Env: STUDIO_TIMEOUT (seconds, default 180), STUDIO_IMG (where an image result is written),
     STUDIO_DM (the view `shot` takes: Client, Server or Edit; unset, the Client's in a playtest
     and Edit's otherwise),
     STUDIO_ID (a Studio window's id from list_roblox_studios: this call goes to that window,
     whatever window the daemon is on; two sessions can then each drive their own window)
"""
import base64, json, os, socket, sys

SOCK = os.environ.get("STUDIO_SOCK", "/tmp/studio-mcp-%d.sock" % os.getuid())

def call(tool, args, timeout):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.settimeout(timeout + 15)
    s.connect(SOCK)
    s.sendall((json.dumps({"tool": tool, "args": args, "timeout": timeout}) + "\n").encode())
    buf = b""
    while not buf.endswith(b"\n"):
        d = s.recv(1 << 20)
        if not d:
            break
        buf += d
    return json.loads(buf)

def main():
    a = sys.argv[1:]
    if not a:
        print(__doc__); sys.exit(1)
    timeout = float(os.environ.get("STUDIO_TIMEOUT", "180"))
    img = os.environ.get("STUDIO_IMG", "/tmp/studio-shot.png")
    if a[0] == "lua":
        code = sys.stdin.read() if a[2] == "-" else open(a[2]).read()
        tool, args = "execute_luau", {"datamodel_type": a[1], "code": code}
    elif a[0] == "shot":
        img = a[1]
        # (Since Studio's bridge of 2026-12-16 screen_capture must be told whose view it is.)
        tool, args = "screen_capture", {"capture_id": "ScreenCapture_1", "datamodel_type": os.environ.get("STUDIO_DM", "Client")}
        if len(a) >= 8:
            args["camera_position"] = [float(x) for x in a[2:5]]
            args["look_at_position"] = [float(x) for x in a[5:8]]
    else:
        raw = a[1] if len(a) > 1 else "{}"
        if raw.startswith("@"):
            raw = open(raw[1:]).read()
        tool, args = a[0], json.loads(raw)
    sid = os.environ.get("STUDIO_ID")
    if sid and tool not in ("list_roblox_studios", "__studio__") and "studio_id" not in args:
        args["studio_id"] = sid
    r = call(tool, args, timeout)
    if "error" in r:
        print("ERR:", json.dumps(r["error"])[:4000]); sys.exit(4)
    res = r.get("result", {})
    if a[0] == "shot" and "STUDIO_DM" not in os.environ and not any(c.get("type") == "image" for c in res.get("content", [])):
        # (no playtest running: there is no Client view, so take Edit's)
        args["datamodel_type"] = "Edit"
        r = call(tool, args, timeout)
        if "error" in r:
            print("ERR:", json.dumps(r["error"])[:4000]); sys.exit(4)
        res = r.get("result", {})
    n = 0
    for c in res.get("content", []):
        if c.get("type") == "text":
            print(c.get("text", ""))
        elif c.get("type") == "image":
            n += 1
            out = img if n == 1 else img.replace(".png", "_%d.png" % n)
            open(out, "wb").write(base64.b64decode(c.get("data", "")))
            print("[image saved: %s]" % out)
        else:
            print("[content]", json.dumps(c)[:500])
    if res.get("isError"):
        sys.exit(5)

main()
