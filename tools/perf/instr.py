#!/usr/bin/env python3
"""instr.py SRC_TREE OUT_TREE   — a copy of the tree with a timer round every per-frame connection.

For measuring only: OUT_TREE is never the game's own build and nothing in it is committed. It
copies SRC_TREE's src and default.project.json (assets is linked) and rewrites, in the copy,
every `X.Heartbeat:Connect(` (and Stepped, RenderStepped, PreSimulation, PostSimulation,
PreRender, PreAnimation), every `RunService:BindToRenderStep(` and the two 10 Hz walker loops
(server/Minions, server/Monster) so that each one's time is added up by os.clock(). Every three
seconds the sums become milliseconds a frame by "Module:line":

  server:  python3 tools/studio/dbg.py night career perf      (its `script` field; Career/Perf)
  client:  python3 tools/studio/studio.py lua Client tools/perf/client.luau   (its `script` field)

Build and open the copy as any local place file (tools/studio/README.md, "A playtest that leaves
the owner's Studio window alone"):

  python3 tools/perf/instr.py . /tmp/instr && rojo build /tmp/instr/default.project.json -o build/perf.rbxl

A handler that yields is timed up to its first yield. The timers cost two os.clock() calls and a
coroutine a call, so the copy's own frame time is a little worse than the game's: compare a
connection with another, or with itself before and after a change, not with the frame.
"""
import os, re, shutil, sys

if len(sys.argv) != 3:
    print(__doc__)
    sys.exit(1)
src, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
if os.path.exists(out):
    shutil.rmtree(out)
os.makedirs(out)
shutil.copytree(os.path.join(src, "src"), os.path.join(out, "src"))
shutil.copy(os.path.join(src, "default.project.json"), out)
os.symlink(os.path.join(src, "assets"), os.path.join(out, "assets"))

PRELUDE = r'''
do
	local RunService = game:GetService("RunService")
	local HttpService = game:GetService("HttpService")
	local acc: { [string]: number } = {}
	local started: { [string]: number } = {}
	local function run(tag: string, fn: any, ...)
		local co = coroutine.create(fn)
		local t0 = os.clock()
		local ok, err = coroutine.resume(co, ...)
		acc[tag] = (acc[tag] or 0) + (os.clock() - t0)
		if not ok then
			warn("[perf] " .. tag .. ": " .. tostring(err) .. "\n" .. debug.traceback(co))
		end
	end
	local S = shared :: any
	S.__perf = function(tag: string, signal: RBXScriptSignal, fn: any)
		acc[tag] = acc[tag] or 0
		return signal:Connect(function(...)
			run(tag, fn, ...)
		end)
	end
	S.__perfBind = function(tag: string, name: string, prio: number, fn: any)
		acc[tag] = acc[tag] or 0
		RunService:BindToRenderStep(name, prio, function(...)
			local t0 = os.clock()
			fn(...)
			acc[tag] = (acc[tag] or 0) + (os.clock() - t0)
		end)
	end
	S.__perfWait = function(tag: string, secs: number)
		local s = started[tag]
		if s then
			acc[tag] = (acc[tag] or 0) + (os.clock() - s)
		end
		local r = task.wait(secs)
		started[tag] = os.clock()
		return r
	end
	local holder: StringValue? = nil
	if __HOLDER__ then
		local h = Instance.new("StringValue")
		h.Name = "__Perf"
		h.Parent = __HOLDER__
		holder = h
	end
	local frames, t0 = 0, os.clock()
	RunService.Heartbeat:Connect(function()
		frames += 1
		local now = os.clock()
		if now - t0 >= 3 then
			local rep = { frames = frames, secs = math.floor((now - t0) * 100 + 0.5) / 100, ms = {} }
			for tag, v in acc do
				rep.ms[tag] = math.floor(v / frames * 1e6 + 0.5) / 1000
				acc[tag] = 0
			end
			if holder then
				holder.Value = HttpService:JSONEncode(rep)
			end
			frames, t0 = 0, now
		end
	end)
end
'''

CONNECT = re.compile(
    r'([A-Za-z_][A-Za-z0-9_\.]*)\.(Heartbeat|Stepped|RenderStepped|PreSimulation|PostSimulation|PreRender|PreAnimation):Connect\('
)
BIND = re.compile(r'RunService:BindToRenderStep\(')
LOOP = re.compile(r'(while true do\n\s*)task\.wait\(0\.1\)')
n = 0
for root, _, files in os.walk(os.path.join(out, "src")):
    for f in files:
        if not f.endswith(".luau"):
            continue
        p = os.path.join(root, f)
        rel = os.path.relpath(p, os.path.join(out, "src"))
        side = rel.split(os.sep)[0]
        if side not in ("server", "client"):
            continue
        name = rel[len(side) + 1:-5].replace(os.sep, ".")
        lines = open(p).read().split("\n")
        changed = False
        for i, line in enumerate(lines):
            if line.lstrip().startswith("--"):
                continue
            tag = "%s:%d" % (name, i + 1)
            new = CONNECT.sub(lambda m: 'shared.__perf("%s", %s.%s, ' % (tag, m.group(1), m.group(2)), line)
            new = BIND.sub('shared.__perfBind("%s", ' % tag, new)
            if new != line:
                lines[i] = new
                changed = True
                n += 1
        text = "\n".join(lines)
        if rel in ("server/Minions.luau", "server/Monster.luau"):
            text2 = LOOP.sub(lambda m: m.group(1) + 'shared.__perfWait("%s:loop", 0.1)' % name, text)
            if text2 != text:
                text = text2
                changed = True
                n += 1
        if f == "Main.server.luau":
            text = PRELUDE.replace("__HOLDER__", 'game:GetService("ServerStorage")') + text
            changed = True
        if f == "Main.client.luau":
            text = PRELUDE.replace("__HOLDER__", 'game:GetService("Players").LocalPlayer') + text
            changed = True
        if changed:
            open(p, "w").write(text)
print("instr.py: %d connections timed -> %s" % (n, out))
