"""Render one thumbnail per asset and compose labelled contact sheets per category.

Run: python3 blender/render_catalog.py [category]
Out: renders/catalog_<category>.png
"""
import json, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "lib")]
import bpy
from mathutils import Vector
from PIL import Image, ImageDraw
import bl
from texlib import font

ROOT = bl.ROOT
TMP = "/tmp/catalog"
os.makedirs(TMP, exist_ok=True)


def setup():
    bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, "source", "assets_library.blend"))
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 24
    s.cycles.use_denoising = True
    s.render.resolution_x = s.render.resolution_y = 320
    s.render.film_transparent = False
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.55, 0.56, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    s.view_settings.view_transform = "AgX"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); s.collection.objects.link(cam); s.camera = cam
    cam.data.lens = 50
    key = bpy.data.objects.new("key", bpy.data.lights.new("key", "AREA")); s.collection.objects.link(key)
    key.data.energy = 300; key.data.size = 3
    fill = bpy.data.objects.new("fill", bpy.data.lights.new("fill", "AREA")); s.collection.objects.link(fill)
    fill.data.energy = 80; fill.data.size = 4
    floor = bl.box("floor", (40, 40, 0.01), (0, 0, -0.005), bl.mat("cat_floor", color=(0.62, 0.62, 0.62), rough=0.8))
    return s, cam, key, fill


def main(only_cat=None, only_names=None):
    s, cam, key, fill = setup()
    man = json.load(open(os.path.join(ROOT, "game", "assets", "models", "asset_manifest.json")))
    root = bpy.data.collections["ASSETS"]
    for c in root.children:
        c.hide_render = True
    done = {}
    for coll in root.children:
        name = coll.name[2:]
        if name not in man or (only_cat and man[name]["category"] != only_cat) or (only_names and name not in only_names):
            continue
        coll.hide_render = False
        obs = [o for o in coll.objects if not o.name.endswith("-colonly") and o.type == "MESH"]
        pts = [o.matrix_world @ Vector(c) for o in obs for c in o.bound_box]
        mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        if mn.z < 0:  # ceiling-mounted items hang below their pivot: lift for the thumbnail
            for o in obs:
                o.location.z -= mn.z
            mx.z -= mn.z; mn.z = 0
        ctr = (mn + mx) / 2
        rad = max((mx - mn).length / 2, 0.03)
        d = rad / math.tan(math.radians(18)) * 1.05
        dirv = Vector((0.55, -1.0, 0.55)).normalized()
        cam.location = ctr + dirv * d
        cam.rotation_euler = (-dirv).to_track_quat("-Z", "Y").to_euler()
        cam.data.clip_start = d * 0.02
        key.location = ctr + Vector((-1.2, -1.5, 2.0)) * rad * 2.5
        key.rotation_euler = (ctr - key.location).to_track_quat("-Z", "Y").to_euler()
        key.data.energy = 300 * (rad * 2.5) ** 2
        fill.location = ctr + Vector((2, -0.5, 0.6)) * rad * 2.5
        fill.rotation_euler = (ctr - fill.location).to_track_quat("-Z", "Y").to_euler()
        fill.data.energy = 90 * (rad * 2.5) ** 2
        s.render.filepath = os.path.join(TMP, name + ".png")
        bpy.ops.render.render(write_still=True)
        coll.hide_render = True
        done.setdefault(man[name]["category"], []).append(name)
        print("rendered", name, flush=True)
    if only_names:      # thumbnails only, keep the existing sheets
        return
    for cat, names in done.items():
        cols = 6
        rows = (len(names) + cols - 1) // cols
        T = 320
        sheet = Image.new("RGB", (cols * T, rows * (T + 44) + 60), (30, 30, 32))
        dr = ImageDraw.Draw(sheet)
        dr.text((16, 12), f"심야 PC방 — 에셋 카탈로그: {cat} ({len(names)})", font=font(30, True), fill=(235, 235, 235))
        for i, n in enumerate(names):
            im = Image.open(os.path.join(TMP, n + ".png")).convert("RGB")
            x, y = (i % cols) * T, 60 + (i // cols) * (T + 44)
            sheet.paste(im, (x, y))
            sz = man[n]["size"]
            dr.text((x + 8, y + T + 4), n, font=font(17, True), fill=(230, 230, 230))
            dr.text((x + 8, y + T + 24), f"{sz[0]:.2f}×{sz[1]:.2f}×{sz[2]:.2f}m · {man[n]['tris']} tris", font=font(14), fill=(170, 170, 170))
        os.makedirs(os.path.join(ROOT, "renders"), exist_ok=True)
        sheet.save(os.path.join(ROOT, "renders", f"catalog_{cat}.png"))
        print("sheet", cat)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else None, sys.argv[2].split(",") if len(sys.argv) > 2 else None)
