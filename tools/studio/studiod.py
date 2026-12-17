#!/usr/bin/env python3
"""Keeps one Roblox Studio MCP proxy alive and serves tool calls over a unix socket.

Run:   python3 studiod.py            (stays in the foreground)
Call:  python3 studio.py <tool> '<json args>'
"""
import json, os, queue, socket, subprocess, sys, threading, time

BIN = "/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP"
SOCK = os.environ.get("STUDIO_SOCK", "/tmp/studio-mcp-%d.sock" % os.getuid())

class Bridge:
    def __init__(self):
        self.lock = threading.Lock()
        self.waiters = {}
        self.next_id = 100
        self.proc = None
        self.studio_id = None
        self.want = None      # the window name last asked for with __studio__ (None: whichever is first)
        self.picked = False   # a window has been picked with __studio__ since the daemon started
        self.missing = None   # that name, while no open window has it: calls are refused, not re-aimed
        self.needs_id = set()
        self.start()

    def start(self):
        self.proc = subprocess.Popen([BIN, "--stdio"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        threading.Thread(target=self.reader, args=(self.proc,), daemon=True).start()
        self.rpc("initialize", {"protocolVersion": "2024-11-05", "capabilities": {}, "clientInfo": {"name": "studiod", "version": "0.1"}}, 20)
        self.send({"jsonrpc": "2.0", "method": "notifications/initialized"})
        r = self.rpc("tools/list", {}, 20)
        for t in (r or {}).get("result", {}).get("tools", []):
            if "studio_id" in (t.get("inputSchema", {}).get("properties") or {}):
                self.needs_id.add(t["name"])
        self.studio_id = None

    def send(self, o):
        self.proc.stdin.write((json.dumps(o) + "\n").encode())
        self.proc.stdin.flush()

    def reader(self, proc):
        for line in proc.stdout:
            try:
                o = json.loads(line)
            except Exception:
                continue
            q = self.waiters.pop(o.get("id"), None)
            if q:
                q.put(o)

    def rpc(self, method, params, timeout):
        with self.lock:
            self.next_id += 1
            i = self.next_id
            q = queue.Queue()
            self.waiters[i] = q
            self.send({"jsonrpc": "2.0", "id": i, "method": method, "params": params})
        try:
            return q.get(timeout=timeout)
        except queue.Empty:
            self.waiters.pop(i, None)
            return None

    def find_studio(self, want=None):
        """The open window whose name holds `want`; with no `want`, the first one listed.

        A named window that is not open gives None, never another window in its place. Until
        2026-12-14 it fell back to the first window: a "stop the playtest" meant for a test
        window that was not open yet went to the owner's own playtest and stopped it.
        """
        end = time.time() + 25
        while time.time() < end:
            r = self.rpc("tools/call", {"name": "list_roblox_studios", "arguments": {}}, 15)
            try:
                studios = json.loads(r["result"]["content"][0]["text"]).get("studios", [])
            except Exception:
                studios = []
            if studios:
                pick = None
                for s in studios:
                    if want and want.lower() in s.get("name", "").lower():
                        pick = s
                if not want:
                    pick = studios[0]
                if pick:
                    self.studio_id = pick["id"]
                    self.missing = None
                    return pick
                if want:
                    break  # windows are open, none by that name: say so now
            time.sleep(1)
        if want:
            self.missing = want
        return None

    def call(self, tool, args, timeout):
        if self.proc.poll() is not None:
            self.start()
        ours = tool in self.needs_id and "studio_id" not in args
        if ours:
            # A call that names no window (no STUDIO_ID) goes nowhere until a window has been
            # picked with __studio__. Until 2026-12-17 it went to the first window listed, which
            # is whatever the owner has open: a helper that forgot STUDIO_ID read that window's
            # console.
            if not self.picked:
                return {"error": {"message": "no window named: nothing was sent. Pass STUDIO_ID=<id from list_roblox_studios>, or pick the daemon's own window with __studio__"}}
            if self.missing and not self.find_studio(self.missing):
                return {"error": {"message": "no Studio window named %r is open; nothing was sent (pick one with __studio__)" % self.missing}}
            if not self.studio_id and not self.find_studio(self.want):
                return {"error": {"message": "no Roblox Studio instance connected"}}
            args = dict(args, studio_id=self.studio_id)
        r = self.rpc("tools/call", {"name": tool, "arguments": args}, timeout)
        if r is None:
            return {"error": {"message": "timeout after %ss" % timeout}}
        # a stale studio id (Studio restarted): look the same window up again once. Only for the
        # daemon's own window: a call that named its window (STUDIO_ID) is never sent to another.
        txt = json.dumps(r)
        if ours and ("studio" in txt.lower() and any(k in txt.lower() for k in ("not found", "no studio", "invalid studio", "is not connected"))):
            if self.find_studio(self.want):
                args = dict(args, studio_id=self.studio_id)
                r = self.rpc("tools/call", {"name": tool, "arguments": args}, timeout) or {"error": {"message": "timeout"}}
        return r

def serve():
    b = Bridge()
    if os.path.exists(SOCK):
        os.unlink(SOCK)
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.bind(SOCK)
    os.chmod(SOCK, 0o600)
    s.listen(8)
    print("studiod listening on", SOCK, flush=True)
    def handle(c):
        try:
            buf = b""
            while not buf.endswith(b"\n"):
                d = c.recv(1 << 20)
                if not d:
                    break
                buf += d
            req = json.loads(buf)
            if req.get("tool") == "__studio__":
                b.picked = True
                b.studio_id = None
                b.want = req.get("args", {}).get("name") or None
                b.missing = None
                pick = b.find_studio(b.want)
                if pick is None and b.want:
                    res = {"error": {"message": "no Studio window named %r is open; calls are refused until one is picked" % b.want}}
                else:
                    res = {"result": {"content": [{"type": "text", "text": json.dumps(pick)}]}}
            else:
                res = b.call(req["tool"], req.get("args", {}), req.get("timeout", 180))
            c.sendall((json.dumps(res) + "\n").encode())
        except Exception as e:
            try:
                c.sendall((json.dumps({"error": {"message": "studiod: %r" % (e,)}}) + "\n").encode())
            except Exception:
                pass
        finally:
            c.close()
    while True:
        c, _ = s.accept()
        threading.Thread(target=handle, args=(c,), daemon=True).start()

if __name__ == "__main__":
    serve()
