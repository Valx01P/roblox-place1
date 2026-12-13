#!/usr/bin/env python3
# r15bend.py <in_R15.glb> <in.joints.json> <out.glb> <out.joints.json> <deg> [preview_dir]
# Takes a T-posed R15 cut from r15split.py and bends the arms DOWN by <deg> in the mesh itself,
# smoothly across the shoulder (torso and arm vertices near the seam turn part of the way, so the
# shoulder stays closed instead of the rigid arm leaving the torso's cut open), then caps every
# open cut so a bent joint shows no see-through slit. Rewrites the joints file (shoulder = the
# pivot used, elbow/wrist turned with the arm, "armDown" = deg so build_r15.lua adds no turn).
# glTF axes: x = the character's left, y up, z its front. Pure numpy + PIL (no Blender needed).
import json, struct, sys, os
import numpy as np
from PIL import Image, ImageDraw

src, jsrc, dst, jdst, deg = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], float(sys.argv[5])
prev = sys.argv[6] if len(sys.argv) > 6 else None

COMP = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: '<u1'}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
raw = open(src, 'rb').read()
jl = struct.unpack('<I', raw[12:16])[0]
G = json.loads(raw[20:20 + jl])
o = 20 + jl
bl = struct.unpack('<I', raw[o:o + 4])[0]
BIN = raw[o + 8:o + 8 + bl]


def get(i):
    a = G['accessors'][i]
    bv = G['bufferViews'][a['bufferView']]
    n = NC[a['type']]
    start = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    arr = np.frombuffer(BIN, dtype=COMP[a['componentType']], count=a['count'] * n, offset=start)
    return arr.reshape(a['count'], n).copy() if n > 1 else arr.copy()


new_data = {}  # accessor index -> np array (replaces its bufferView's bytes)


def put(i, arr):
    a = G['accessors'][i]
    arr = np.ascontiguousarray(arr.astype(COMP[a['componentType']]))
    new_data[i] = arr
    a['count'] = int(arr.shape[0])
    if 'min' in a or a['type'] == 'VEC3':  # (POSITION must carry its bounds)
        if arr.ndim == 2:
            a['min'] = [float(v) for v in arr.min(axis=0)]
            a['max'] = [float(v) for v in arr.max(axis=0)]
        else:
            a['min'], a['max'] = [int(arr.min())], [int(arr.max())]


parts = {}
for mi, m in enumerate(G['meshes']):
    assert len(m['primitives']) == 1, m['name']
    p = m['primitives'][0]
    at = p['attributes']
    parts[m['name']] = {
        'prim': p, 'P': get(at['POSITION']).astype(np.float64), 'N': get(at['NORMAL']).astype(np.float64),
        'UV': get(at['TEXCOORD_0']), 'I': get(p['indices']).reshape(-1, 3).astype(np.int64),
    }
J = json.load(open(jsrc))
joints = J['joints']
neck_y = joints['Neck'][1]


def smooth(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


th = np.radians(deg)
report = []
for side, s in (('Left', 1.0), ('Right', -1.0)):
    sx = abs(joints[side + 'Shoulder'][0])
    ua = parts[side + 'UpperArm']['P']
    hand = parts[side + 'Hand']['P']
    tip = float((s * hand[:, 0]).max())
    L = tip - sx
    root = ua[(s * ua[:, 0] >= sx) & (s * ua[:, 0] < sx + 0.08 * L)]
    top, bot = float(root[:, 1].max()), float(root[:, 1].min())
    cy, cz = (top + bot) / 2, float(root[:, 2].mean())
    r = (top - bot) / 2
    piv = np.array([s * (sx - 0.5 * r), cy, cz])

    def weight(P):
        u = s * P[:, 0]
        y = P[:, 1]
        wx = smooth((u - (sx - 1.2 * r)) / (2.7 * r))
        far = smooth((u - (sx + 1.5 * r)) / (1.5 * r))
        wy = np.maximum(smooth((y - (bot - 0.4 * r)) / (0.8 * r)), far)
        wn = np.maximum(1 - smooth((y - (neck_y - r)) / r), far)
        return wx * wy * wn

    def turn(P, phi):
        a = -s * phi
        c, sn = np.cos(a), np.sin(a)
        d = P - piv
        out = P.copy()
        out[:, 0] = piv[0] + d[:, 0] * c - d[:, 1] * sn
        out[:, 1] = piv[1] + d[:, 0] * sn + d[:, 1] * c
        return out

    for name in ('UpperTorso', side + 'UpperArm', side + 'LowerArm', side + 'Hand'):
        q = parts[name]
        w = weight(q['P'])
        if name == 'UpperTorso':
            w = np.where(s * q['P'][:, 0] > 0, w, 0.0)
        phi = th * w
        # (one angle per vertex: rotate each about the pivot by its own share of the turn)
        a = -s * phi
        c, sn = np.cos(a), np.sin(a)
        d = q['P'] - piv
        P2 = q['P'].copy()
        P2[:, 0] = piv[0] + d[:, 0] * c - d[:, 1] * sn
        P2[:, 1] = piv[1] + d[:, 0] * sn + d[:, 1] * c
        N2 = q['N'].copy()
        N2[:, 0] = q['N'][:, 0] * c - q['N'][:, 1] * sn
        N2[:, 1] = q['N'][:, 0] * sn + q['N'][:, 1] * c
        q['P'], q['N'] = P2, N2
    for jn in ('Elbow', 'Wrist'):
        joints[side + jn] = [float(v) for v in turn(np.array([joints[side + jn]]), th)[0]]
    joints[side + 'Shoulder'] = [float(v) for v in piv]
    report.append('%s pivot (%.3f, %.3f, %.3f) arm r %.3f len %.3f' % (side, *piv, r, L))

# Caps: every open boundary loop (vertices welded by position) gets a fan from its centroid.
caps = 0
for name, q in parts.items():
    P, I = q['P'], q['I']
    key = np.round(P / 1e-5).astype(np.int64)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    rep = {}
    for vi, wi in enumerate(inv):
        rep.setdefault(int(wi), vi)
    W = inv[I]
    e = np.concatenate([W[:, [0, 1]], W[:, [1, 2]], W[:, [2, 0]]])
    und = np.sort(e, axis=1)
    uniq, cnt = np.unique(und, axis=0, return_counts=True)
    once = {tuple(x) for x in uniq[cnt == 1]}
    nxt = {}
    for a, b in e:
        if (min(a, b), max(a, b)) in once:
            nxt.setdefault(int(a), int(b))
    seen = set()
    newP, newN, newUV, newT = [], [], [], []
    base = len(P)
    for start in list(nxt):
        if start in seen:
            continue
        loop = [start]
        seen.add(start)
        cur = nxt[start]
        ok = True
        while cur != start:
            if cur in seen or cur not in nxt or len(loop) > 5000:
                ok = False
                break
            loop.append(cur)
            seen.add(cur)
            cur = nxt[cur]
        if not ok or len(loop) < 3:
            continue
        pts = np.array([P[rep[v]] for v in loop])
        cen = pts.mean(axis=0)
        # Newell normal of the reversed loop (the cap faces out of the part).
        rev = pts[::-1]
        nrm = np.zeros(3)
        for k in range(len(rev)):
            p0, p1 = rev[k], rev[(k + 1) % len(rev)]
            nrm += np.array([(p0[1] - p1[1]) * (p0[2] + p1[2]), (p0[2] - p1[2]) * (p0[0] + p1[0]), (p0[0] - p1[0]) * (p0[1] + p1[1])])
        nrm /= (np.linalg.norm(nrm) or 1)
        ci = base + len(newP)
        newP.append(cen)
        newN.append(nrm)
        newUV.append(q['UV'][rep[loop[0]]])
        for k in range(len(loop)):
            u, v = loop[k], loop[(k + 1) % len(loop)]
            newT.append([rep[v], rep[u], ci])
        caps += 1
    if newP:
        q['P'] = np.vstack([P, np.array(newP)])
        q['N'] = np.vstack([q['N'], np.array(newN)])
        q['UV'] = np.vstack([q['UV'], np.array(newUV, dtype=q['UV'].dtype)])
        q['I'] = np.vstack([I, np.array(newT, dtype=np.int64)])
    at = q['prim']['attributes']
    put(at['POSITION'], q['P'].astype(np.float32))
    put(at['NORMAL'], (q['N'] / np.maximum(np.linalg.norm(q['N'], axis=1, keepdims=True), 1e-9)).astype(np.float32))
    put(at['TEXCOORD_0'], q['UV'])
    ia = G['accessors'][q['prim']['indices']]
    if q['I'].max() > 65535:
        ia['componentType'] = 5125
    put(q['prim']['indices'], q['I'].reshape(-1))

# Re-pack the binary chunk: each replaced accessor's bufferView gets its new bytes.
by_view = {G['accessors'][i]['bufferView']: arr for i, arr in new_data.items()}
out = bytearray()
for k, bv in enumerate(G['bufferViews']):
    data = by_view[k].tobytes() if k in by_view else BIN[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']]
    while len(out) % 4:
        out.append(0)
    bv['byteOffset'] = len(out)
    bv['byteLength'] = len(data)
    out += data
while len(out) % 4:
    out.append(0)
G['buffers'][0]['byteLength'] = len(out)
js = json.dumps(G, separators=(',', ':')).encode()
js += b' ' * ((4 - len(js) % 4) % 4)
total = 12 + 8 + len(js) + 8 + len(out)
with open(dst, 'wb') as fh:
    fh.write(struct.pack('<4sII', b'glTF', 2, total))
    fh.write(struct.pack('<I4s', len(js), b'JSON'))
    fh.write(js)
    fh.write(struct.pack('<I4s', len(out), b'BIN\x00'))
    fh.write(out)

centres = {}
for name, q in parts.items():
    centres[name] = [float(v) for v in (q['P'].min(axis=0) + q['P'].max(axis=0)) / 2]
J['joints'] = joints
J['centres'] = centres
J['armDown'] = deg
json.dump(J, open(jdst, 'w'), indent=1)
print('\n'.join(report))
print('caps', caps, '->', dst)

# Previews: flat-shaded painter's render, front (from +z) and side (from +x), one tint per part.
if prev:
    pal = [(220, 90, 90), (90, 200, 90), (90, 110, 230), (230, 200, 60), (200, 90, 220), (60, 200, 200)]
    allP = np.vstack([q['P'] for q in parts.values()])
    lo, hi = allP.min(axis=0), allP.max(axis=0)
    for view, (ax_h, ax_d, flip) in {'front': (0, 2, 1), 'side': (2, 0, -1)}.items():
        S = 760
        span = max(hi[ax_h] - lo[ax_h], hi[1] - lo[1]) * 1.08
        mid_h, mid_v = (hi[ax_h] + lo[ax_h]) / 2, (hi[1] + lo[1]) / 2
        img = Image.new('RGB', (S, S), (40, 40, 44))
        dr = ImageDraw.Draw(img)
        tris = []
        for k, (name, q) in enumerate(parts.items()):
            T = q['P'][q['I']]
            n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
            n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
            view_dir = np.zeros(3); view_dir[ax_d] = 1.0
            light = np.array([0.4, 0.6, 0.7]); light /= np.linalg.norm(light)
            shade = 0.35 + 0.65 * np.abs(n @ light)
            depth = T[:, :, ax_d].mean(axis=1)
            for t in range(len(T)):
                tris.append((depth[t], T[t], shade[t], pal[k % len(pal)]))
        tris.sort(key=lambda x: x[0])
        for _, T, sh, col in tris:
            pts = [(S / 2 + flip * (p[ax_h] - mid_h) / span * S, S / 2 - (p[1] - mid_v) / span * S) for p in T]
            dr.polygon(pts, fill=tuple(int(c * sh) for c in col))
        img.save(os.path.join(prev, 'bend_%s.png' % view))
    print('previews in', prev)
