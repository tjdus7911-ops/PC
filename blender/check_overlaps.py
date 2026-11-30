"""Find props that intersect each other or stick into walls in the built level.

    python3 blender/check_overlaps.py [--min-depth 0.012] [--json out.json]

Mesh–mesh: world-space BVH triangle overlap between props whose bounding boxes overlap,
reported with the penetration depth (smallest side of the boxes' intersection).
Prop–wall: prop bounding box against the wall collision boxes.
Touching (things standing on a counter, posters flat on a wall) stays under the depth threshold.
"""
import bpy, os, sys, json, math
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
args = sys.argv[1:]
MIN_DEPTH = float(args[args.index("--min-depth") + 1]) if "--min-depth" in args else 0.012
OUT = args[args.index("--json") + 1] if "--json" in args else None

bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, "source", "pcbang_level.blend"))
dg = bpy.context.evaluated_depsgraph_get()

props = [o for o in bpy.data.collections["PROPS"].all_objects if o.type == "MESH" and not o.name.endswith("-colonly")]
walls = [o for o in bpy.data.collections["COLLISION"].all_objects if o.parent is None and o.type == "MESH"]


def wbox(o):
    cs = [o.matrix_world @ Vector(c) for c in o.bound_box]
    lo = Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs)))
    hi = Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs)))
    return lo, hi


def inter(a, b):
    lo = Vector((max(a[0].x, b[0].x), max(a[0].y, b[0].y), max(a[0].z, b[0].z)))
    hi = Vector((min(a[1].x, b[1].x), min(a[1].y, b[1].y), min(a[1].z, b[1].z)))
    d = hi - lo
    if d.x <= 0 or d.y <= 0 or d.z <= 0:
        return None
    return d


_bvh = {}
_verts = {}


def bvh(o):
    if o.name not in _bvh:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        mw = o.matrix_world
        verts = [mw @ v.co for v in me.vertices]
        polys = [list(p.vertices) for p in me.polygons]
        _bvh[o.name] = BVHTree.FromPolygons(verts, polys)
        # face centres too, so big flat faces (a sign) count, not only their corners
        pts = verts + [sum((verts[i] for i in p), Vector()) / len(p) for p in polys]
        _verts[o.name] = pts[:: max(1, len(pts) // 3000)]
        ev.to_mesh_clear()
    return _bvh[o.name]


def penetration(a, b):
    """How deep b's points sit inside a's closed surface (m)."""
    t = bvh(a)
    bvh(b)
    lo, hi = boxes[a.name]
    deepest = 0.0
    for v in _verts[b.name]:
        if not (lo.x <= v.x <= hi.x and lo.y <= v.y <= hi.y and lo.z <= v.z <= hi.z):
            continue
        loc, nrm, idx, dist = t.find_nearest(v)
        if loc is None:
            continue
        if (v - loc).dot(nrm) < -1e-4:
            # confirm with a ray along -normal-free axis: odd hits = inside
            hits, o, d = 0, v.copy(), Vector((0.0013, 0.0007, 1.0)).normalized()
            for _ in range(32):
                h = t.ray_cast(o, d)
                if h[0] is None:
                    break
                hits += 1
                o = h[0] + d * 1e-4
            if hits % 2 == 1:
                deepest = max(deepest, dist)
    return deepest


boxes = {o.name: wbox(o) for o in props}
order = sorted(props, key=lambda o: boxes[o.name][0].x)
pairs = []
for i, a in enumerate(order):
    ba = boxes[a.name]
    for b in order[i + 1:]:
        bb = boxes[b.name]
        if bb[0].x > ba[1].x:
            break
        if inter(ba, bb) is None:
            continue
        pen = max(penetration(a, b), penetration(b, a))
        if pen >= MIN_DEPTH:
            pairs.append({"a": a.name, "b": b.name, "depth_m": round(pen, 3),
                          "at": [round(v, 2) for v in ((ba[0] + ba[1]) / 2 + (bb[0] + bb[1]) / 2) / 2]})

wall_hits = []
for o in props:
    bo = boxes[o.name]
    bvh(o)
    for w in walls:
        if inter(bo, wbox(w)) is None:
            continue
        inv = w.matrix_world.inverted()
        half = Vector([abs(c) for c in w.dimensions]) / 2.0
        lo_l = Vector([min(c[i] for c in w.bound_box) for i in range(3)])
        hi_l = Vector([max(c[i] for c in w.bound_box) for i in range(3)])
        deepest = 0.0
        for v in _verts[o.name]:
            l = inv @ v
            if lo_l.x < l.x < hi_l.x and lo_l.y < l.y < hi_l.y and lo_l.z < l.z < hi_l.z:
                # distance to the nearest side face (scaled to world by the wall's scale)
                sc = w.matrix_world.to_scale()
                d = min((l.x - lo_l.x) * sc.x, (hi_l.x - l.x) * sc.x, (l.y - lo_l.y) * sc.y, (hi_l.y - l.y) * sc.y,
                        (l.z - lo_l.z) * sc.z, (hi_l.z - l.z) * sc.z)
                deepest = max(deepest, d)
        if deepest >= MIN_DEPTH:
            wall_hits.append({"prop": o.name, "wall": w.name.replace("-colonly", ""), "depth_m": round(deepest, 3)})

pairs.sort(key=lambda p: -p["depth_m"])
wall_hits.sort(key=lambda p: -p["depth_m"])
print("props %d, walls %d" % (len(props), len(walls)))
print("\n== prop × prop (%d) ==" % len(pairs))
for p in pairs:
    print("%6.3f m  %-28s × %-28s at %s" % (p["depth_m"], p["a"], p["b"], p["at"]))
print("\n== prop × wall (%d) ==" % len(wall_hits))
for p in wall_hits:
    print("%6.3f m  %-28s → %s" % (p["depth_m"], p["prop"], p["wall"]))
if OUT:
    json.dump({"pairs": pairs, "walls": wall_hits}, open(OUT, "w"), indent=1)

# ---------------------------------------------------------------- wall signs facing the wall
# For flat wall-mounted props (signs, manuals, posters, clocks …): the biggest vertical face,
# cast forward along its normal — if a wall is right there, the printed side faces the wall.
wall_bvh = []
for w in walls:
    me = w.evaluated_get(dg).to_mesh()
    wall_bvh.append((w.name, BVHTree.FromPolygons([w.matrix_world @ v.co for v in me.vertices], [list(p.vertices) for p in me.polygons])))
    w.evaluated_get(dg).to_mesh_clear()
FLAT = ("sign", "manual", "poster", "menu", "calendar", "clock", "rules", "notice", "board", "smoking")
backwards = []
for o in props:
    if not any(k in o.name for k in FLAT) or o.name.startswith(("distribution", "door_")):
        continue
    me = o.evaluated_get(dg).to_mesh()
    mw = o.matrix_world
    best = None
    printed = set()
    for i, ms in enumerate(o.material_slots):
        m_ = ms.material
        if m_ and m_.use_nodes and any(nd.type == "TEX_IMAGE" for nd in m_.node_tree.nodes):
            printed.add(i)
    for p in me.polygons:
        n = (mw.to_3x3() @ p.normal).normalized()
        if abs(n.z) > 0.3 or (printed and p.material_index not in printed):
            continue
        a = p.area * mw.to_scale().x * mw.to_scale().z
        if best is None or a > best[0]:
            best = (a, mw @ p.center, n)
    o.evaluated_get(dg).to_mesh_clear()
    if best is None:
        continue
    _, c, n = best
    for name, t in wall_bvh:
        hit = t.ray_cast(c + n * 0.001, n, 0.08)
        if hit[0] is not None:
            backwards.append((o.name, name.replace("-colonly", ""), round(hit[3], 3)))
            break
print("\n== wall props facing the wall (%d) ==" % len(backwards))
for b in backwards:
    print("  %-28s faces %s (%.3f m)" % b)
