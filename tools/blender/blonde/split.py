"""Takes her.blend's one mesh apart: her (head, hair, neck, arms, hands), linen_shirt, linen_trousers, linen_shoes. blender -b -P split.py -- <her.blend> <parts.npz>"""
import bpy, sys, os; a = sys.argv[sys.argv.index("--") + 1:]; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh, numpy as np
bpy.ops.wm.open_mainfile(filepath=os.path.abspath(a[0])); o = bpy.data.objects["her"]; me = o.data
nl = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get("vector", nl); nl = nl.reshape(-1, 3)
n = len(me.vertices); P = np.empty(n * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3); me.calc_loop_triangles(); T = np.array([t.loops[:] for t in me.loop_triangles]); mi = np.array([t.material_index for t in me.loop_triangles])
lv = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", lv); uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
W = np.zeros((n, len(o.vertex_groups)), np.float32)
for v in me.vertices:
    for g in v.groups: W[v.index, g.group] = g.weight
im = bpy.data.images["body_color.png"]; w, h = im.size; px = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(px); px = px.reshape(h, w, 4)[..., :3]
B = T[mi == 0]; F = lv[B]; acc = np.zeros((n, 3)); cnt = np.zeros(n)
for k in range(3):   # the colour near each corner, from inside every triangle that meets there
    for t in (.75, .9):
        q = uv[B[:, k]] * t + uv[B].mean(1) * (1 - t); c = px[(q[:, 1] * h).astype(int).clip(0, h - 1), (q[:, 0] * w).astype(int).clip(0, w - 1)]; np.add.at(acc, F[:, k], c); np.add.at(cnt, F[:, k], 1)
C = acc / np.maximum(cnt, 1)[:, None]; r, g, b = C.T; z = P[:, 2]; blue = b > r * 1.25 + .02; white = (C.max(1) - C.min(1) < .16) & (C.min(1) > .45) & ~blue; low = z < 1.43
lab = np.zeros(n, int)                                                             # 0 her, 1 shirt, 2 trousers, 3 shoes, 4 ankles
lab[low & blue & (z > 1.045)] = 1; lab[low & white & (z > .915)] = 1; lab[low & blue & (z <= 1.045)] = 2; lab[(z < .90) & (z > .30)] = 2; lab[(z < .235)] = 4; lab[(z < .235) & blue & (z > .19)] = 2; lab[(z < .235) & white] = 3; lab[z < .075] = 3; lab[(z >= .235) & (z <= .30)] = 2
lab[(z < 1.02) & (z > .5) & (lab == 0)] = 2
e = np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0); u = np.eye(5)[lab]
def near(u, k):
    for _ in range(k):
        s = np.zeros_like(u); c = np.zeros(n); np.add.at(s, e[:, 0], u[e[:, 1]]); np.add.at(s, e[:, 1], u[e[:, 0]]); np.add.at(c, e[:, 0], 1); np.add.at(c, e[:, 1], 1); u = .4 * u + .6 * s / np.maximum(c, 1)[:, None]
    return u
lab = near(u, 2).argmax(1); u = np.eye(5)[lab]
# loose bits of one kind inside another join what is round them
for _ in range(4):
    par = np.arange(n); same = e[lab[e[:, 0]] == lab[e[:, 1]]]
    def f(i):
        while par[i] != i: par[i] = par[par[i]]; i = par[i]
        return i
    for i, j in same: par[f(i)] = f(j)
    root = np.array([f(i) for i in range(n)]); ids, inv, c = np.unique(root, return_inverse=True, return_counts=True); small = c[inv] < 90; edge = e[lab[e[:, 0]] != lab[e[:, 1]]]; new = lab.copy()
    for i, j in np.concatenate([edge, edge[:, ::-1]]):
        if small[i] and not small[j]: new[small & (inv == inv[i])] = lab[j]
    lab = new
ids_, inv_, c_ = np.unique(np.array([f(i) for i in range(n)]), return_inverse=True, return_counts=True); k = np.zeros(n, bool); k[np.unique(F)] = True; k &= (c_[inv_] < 90) & (lab != 1) & (z > 1.0) & (z < 1.36) & (np.abs(P[:, 0]) < .2) & (P[:, 1] < .06) & blue; lab[k] = 1  # the little patches behind holes in the shirt
print("LAB", k.sum()) or print("LAB", np.bincount(lab), "small left", [(lab[i], c_, P[i].round(3).tolist()) for i, c_ in zip(ids, c) if c_ < 90 and lab[i]])
k = np.zeros(n, bool); k[np.unique(F)] = True; k &= low & (z > 1.05) & (P[:, 1] < .125) & (np.abs(P[:, 0]) < .25); print("FIX", (k & (lab != 1) & (blue | white & (z < 1.3))).sum()); lab[k & (blue | white & (z < 1.3))] = 1
u = near(np.eye(5)[lab], 1); soft = near(np.eye(5)[lab], 5); k = ((z > .93) & (z < 1.07)) | ((z > 1.34) & (z < 1.43)); u[k] = soft[k]; k = (z > .95) & (z < 1.06) & (P[:, 1] > .02); u[k] = near(np.eye(5)[lab], 14)[k]
np.savez(a[1], P=P, T=T, mi=mi, lv=lv, uv=uv, nl=nl, W=W, u=u, lab=lab, groups=[g.name for g in o.vertex_groups])
im2 = np.array([(.9, .7, .2), (.1, .3, .9), (.05, .1, .3), (.9, .9, .9), (.9, .4, .3)])
from img import save
M = P; pic = np.full((900, 1500, 3), .5, np.float32); k0 = np.unique(F)
for j, sg in enumerate((-1, 1)):
    k = k0[M[k0, 1] * sg > 0]; k = k[M[k, 2] < 1.5]; U = ((M[k, 0] * (-sg) + .25) * 1400).astype(int) + j * 750; Vv = ((1.5 - M[k, 2]) * 590).astype(int); ok = (U >= 1) & (U < 1498) & (Vv >= 1) & (Vv < 898)
    for x in range(3):
        for y in range(3): pic[Vv[ok] + x, U[ok] + y] = im2[lab[k][ok]]
save(pic, os.path.abspath("lab.png"))
