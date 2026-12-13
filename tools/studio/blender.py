#!/usr/bin/env python3
"""blender.py <command> ['<json params>']   — one command to the Blender MCP add-on (localhost:9876).
   blender.py code <file.py | ->                 — run Python inside the open Blender."""
import json, socket, sys
def call(cmd, params, timeout=300):
    s = socket.create_connection(("127.0.0.1", 9876), timeout=10)
    s.settimeout(timeout)
    s.sendall(json.dumps({"type": cmd, "params": params}).encode())
    buf = b""
    while True:
        d = s.recv(1 << 16)
        if not d:
            break
        buf += d
        try:
            return json.loads(buf)
        except Exception:
            continue
    return {"status": "error", "message": "no reply", "raw": buf[:300].decode(errors="replace")}
a = sys.argv[1:]
if a[0] == "code":
    code = sys.stdin.read() if a[1] == "-" else open(a[1]).read()
    r = call("execute_code", {"code": code})
else:
    r = call(a[0], json.loads(a[1]) if len(a) > 1 else {})
print(json.dumps(r, indent=1)[:6000])
