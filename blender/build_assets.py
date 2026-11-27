"""Build every asset, save the source .blend and export one GLB per asset.

Run:  python3 blender/build_assets.py [name ...]
Out:  blender/source/assets_library.blend
      game/assets/models/<category>/<name>.glb
      game/assets/models/asset_manifest.json
"""
import importlib, json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "lib"), os.path.join(HERE, "assets")]
import bpy
from mathutils import Vector
import bl
from kit import ASSETS

MODULES = ["hall", "counter", "kitchen", "food", "rooms"]


def load_modules():
    for m in MODULES:
        if os.path.exists(os.path.join(HERE, "assets", m + ".py")):
            importlib.import_module(m)


def bbox_local(ob):
    xs = [v.co.x for v in ob.data.vertices]; ys = [v.co.y for v in ob.data.vertices]; zs = [v.co.z for v in ob.data.vertices]
    return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))


def build_one(name, spec, coll):
    ob = spec["fn"]()
    bl.link(ob, coll)
    ob.location = (0, 0, 0)
    cols = []
    col = spec["col"]
    if col == "bbox":
        (x0, y0, z0), (x1, y1, z1) = bbox_local(ob)
        col = [((x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))]
    for i, (size, loc) in enumerate(col or []):
        c = bl.collider(f"{name}_col{i}", size, loc, coll)
        c.parent = ob
        cols.append(c)
    ob["asset"] = name
    ob["category"] = spec["cat"]
    if spec["interact"]:
        for k, v in spec["interact"].items():
            ob[k] = v
    return ob, cols


def main(only=None):
    load_modules()
    bl.reset()
    root = bl.collection("ASSETS")
    manifest = {}
    t0 = time.time()
    for name, spec in ASSETS.items():
        if only and name not in only:
            continue
        coll = bl.collection("A_" + name, root)
        try:
            ob, cols = build_one(name, spec, coll)
        except Exception as e:
            import traceback; traceback.print_exc()
            print("FAILED", name, e)
            continue
        out = bl.export_glb(os.path.join(bl.ROOT, "game", "assets", "models", spec["cat"], name + ".gltf"), [ob] + cols)
        (x0, y0, z0), (x1, y1, z1) = bbox_local(ob)
        manifest[name] = dict(category=spec["cat"], glb=os.path.relpath(out, os.path.join(bl.ROOT, "game")),
                              size=[round(x1 - x0, 3), round(y1 - y0, 3), round(z1 - z0, 3)],
                              tris=sum(len(p.vertices) - 2 for p in ob.data.polygons),
                              materials=[m.name for m in ob.data.materials], desc=spec["desc"].strip(),
                              interact=spec["interact"] or {})
        print(f"ok {name:28s} tris={manifest[name]['tris']:6d} size={manifest[name]['size']}")
    os.makedirs(os.path.join(HERE, "source"), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "source", "assets_library.blend"), compress=True)
    mpath = os.path.join(bl.ROOT, "game", "assets", "models", "asset_manifest.json")
    old = json.load(open(mpath)) if (only and os.path.exists(mpath)) else {}
    old.update(manifest)
    json.dump(old, open(mpath, "w"), ensure_ascii=False, indent=1)
    print(f"built {len(manifest)} assets in {time.time() - t0:.1f}s")


if __name__ == "__main__":
    main(sys.argv[1:] or None)
