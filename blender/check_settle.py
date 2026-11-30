"""Find props that float above, or sink into, whatever they stand on.

    python3 blender/check_settle.py [--tol 0.012] [--json out.json]

For each small prop (PROPS collection), rays are cast straight down from inside its own
bounding box (centre + four inner points) against every other mesh in the level. The first
upward-facing surface below each point is the support; the highest support is the surface the
prop stands on. gap = prop bottom − support:
    gap >  tol  → floating (air under it)
    gap < −tol  → sunk into the surface
Wall-mounted things (signs, posters, lights, clocks …) and big furniture are skipped.
"""
import bpy, os, sys, json
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
args = sys.argv[1:]
TOL = float(args[args.index("--tol") + 1]) if "--tol" in args else 0.012
OUT = args[args.index("--json") + 1] if "--json" in args else None

bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, "source", "pcbang_level.blend"))
dg = bpy.context.evaluated_depsgraph_get()

SKIP = ("sign", "poster", "manual", "menu", "calendar", "clock", "rules", "notice", "board", "light",
        "lamp", "cctv_cam", "speaker_wall", "ac_", "vent", "door", "window", "smoking_sign", "neon",
        "pipe", "cable", "frame", "mirror", "flyer", "fan_", "exit_sign", "curtain", "blind", "hook",
        "towel", "dispenser", "hand_dryer", "breaker", "distribution", "fire_ext_box", "shelf_bracket")
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.name.endswith("-colonly")]
props = [o for o in bpy.data.collections["PROPS"].all_objects if o.type == "MESH" and not o.name.endswith("-colonly")]


def wbox(o):
    cs = [o.matrix_world @ Vector(c) for c in o.bound_box]
    return (Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs))),
            Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs))))


boxes = {o.name: wbox(o) for o in meshes}
_bvh = {}


def bvh(o):
    if o.name not in _bvh:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        mw = o.matrix_world
        _bvh[o.name] = BVHTree.FromPolygons([mw @ v.co for v in me.vertices], [list(p.vertices) for p in me.polygons])
        ev.to_mesh_clear()
    return _bvh[o.name]


def support_under(o, pt, max_drop=2.0):
    """Highest upward-facing surface under pt (any mesh but o)."""
    best = None
    for m in meshes:
        if m is o:
            continue
        lo, hi = boxes[m.name]
        if not (lo.x - 1e-3 <= pt.x <= hi.x + 1e-3 and lo.y - 1e-3 <= pt.y <= hi.y + 1e-3) or lo.z > pt.z or hi.z < pt.z - max_drop:
            continue
        t = bvh(m)
        orig = pt.copy()
        for _ in range(8):
            h = t.ray_cast(orig, Vector((0, 0, -1)), max_drop)
            if h[0] is None:
                break
            if h[1].z > 0.2:
                if best is None or h[0].z > best[0]:
                    best = (h[0].z, m.name)
                break
            orig = h[0] + Vector((0, 0, -1e-4))
    return best


report = []
for o in props:
    if any(k in o.name.replace("keyboard", "kb") for k in SKIP):
        continue
    lo, hi = boxes[o.name]
    size = hi - lo
    if size.z > 1.3 or size.x * size.y > 1.2 or size.z < 1e-4:
        continue          # furniture / floor-standing big items
    top = lo.z + min(size.z * 0.9, 0.25)
    c = (lo + hi) / 2
    sup = None
    for fx, fy in ((0, 0), (0.3, 0.3), (-0.3, 0.3), (0.3, -0.3), (-0.3, -0.3)):
        s = support_under(o, Vector((c.x + size.x * fx, c.y + size.y * fy, top)))
        if s and (sup is None or s[0] > sup[0]):
            sup = s
    if sup is None:
        report.append({"prop": o.name, "gap_m": None, "on": None, "at": [round(v, 2) for v in c]})
        continue
    gap = lo.z - sup[0]
    if abs(gap) > TOL:
        report.append({"prop": o.name, "gap_m": round(gap, 3), "on": sup[1], "at": [round(v, 2) for v in c]})

report.sort(key=lambda r: -(abs(r["gap_m"]) if r["gap_m"] is not None else 9))
print("checked %d props, %d off (tol %.3f m)" % (len(props), len(report), TOL))
for r in report:
    g = "  none " if r["gap_m"] is None else "%+.3f" % r["gap_m"]
    print("%s m  %-30s on %-28s at %s" % (g, r["prop"], r["on"], r["at"]))
if OUT:
    json.dump(report, open(OUT, "w"), indent=1)
