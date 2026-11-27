"""Render the bird's-eye cutaway and first-person previews of every space (Cycles).

Run: python3 blender/render_previews.py [view ...] [--quick]
Out: renders/level_<view>.png
"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "lib")]
import bpy
from mathutils import Vector, Euler

EYE = 1.62
ST = 3.4
# name: (eye position, look-at point, lens mm)
VIEWS = {
    "01_street":      ((1.5, -9.4, ST + EYE), (1.5, -5.0, ST + 1.0), 22),
    "02_stairs":      ((1.5, -5.3, ST + EYE), (1.5, -1.0, 0.8), 20),
    "03_vestibule":   ((1.2, 0.4, EYE), (4.6, 1.7, 1.2), 20),
    "04_counter":     ((9.0, 1.4, EYE), (9.4, 8.0, 1.0), 20),
    "05_hall":        ((9.0, 3.9, EYE), (9.0, 11.5, 1.1), 20),
    "06_hall_side":   ((0.9, 4.1, EYE), (12.0, 10.5, 0.9), 20),
    "07_seat27":      ((11.85, 5.95, EYE), (11.6, 7.9, 0.9), 22),
    "08_kitchen":     ((13.0, 0.75, EYE), (16.5, 2.6, 1.0), 18),
    "09_toilet":      ((4.7, 15.2, EYE), (1.0, 13.9, 1.2), 20),
    "10_smoking":     ((2.6, 10.6, EYE), (2.0, 13.3, 1.2), 22),
    "11_corridor":    ((5.0, 12.9, EYE), (18.0, 12.9, 1.3), 22),
    "12_storage":     ((10.6, 14.1, EYE), (11.2, 15.9, 0.9), 18),
    "13_electrical":  ((6.4, 14.1, EYE), (7.8, 15.9, 1.1), 18),
}


def look(cam, eye, tgt):
    cam.location = eye
    d = Vector(tgt) - Vector(eye)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def setup(quick):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, "source", "pcbang_level.blend"))
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 16 if quick else 40
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 4
    s.cycles.light_sampling_threshold = 0.02
    s.render.resolution_x, s.render.resolution_y = (640, 360) if quick else (1280, 720)
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Medium High Contrast"
    s.view_settings.exposure = -0.35
    for c in ("COLLISION", "MARKERS"):
        bpy.data.collections[c].hide_render = True
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    s.collection.objects.link(cam)
    s.camera = cam
    cam.data.clip_start = 0.05
    # film grain-ish: keep it clean; grain is a game post effect
    return s, cam


def birdseye(s, cam, out, quick):
    hide = []
    for o in bpy.data.objects:
        if o.type != "MESH" or o.hide_render:
            continue
        if o.name.startswith(("struct_ceiling", "struct_street", "struct_tall", "shutter_", "a_frame", "trash_can_1")) or o.name.startswith("fluo_") or o.name.startswith(("ceiling_vent", "exhaust_hood", "wire_", "menu_board", "bulb_", "pc_sign", "lamp_", "poster_stair", "rates_stair")):
            hide.append(o)
            continue
        zs = [(o.matrix_world @ Vector(c)).z for c in o.bound_box]
        if min(zs) > 2.55:
            hide.append(o)
    for o in hide:
        o.hide_render = True
    for o in bpy.data.objects:
        if o.name.startswith(("struct_facade", "struct_asphalt", "struct_concrete")) and False:
            o.hide_render = True
    w = s.world.node_tree.nodes["Background"]
    w.inputs[1].default_value = 12.0
    w.inputs[0].default_value = (0.25, 0.25, 0.27, 1)
    cam.data.type = "PERSP"
    cam.data.lens = 26
    look(cam, (9.0, -5.5, 17.0), (9.0, 7.6, 0.0))
    s.render.resolution_x, s.render.resolution_y = (800, 800) if quick else (1600, 1600)
    s.render.filepath = out
    bpy.ops.render.render(write_still=True)
    for o in hide:
        o.hide_render = False
    w.inputs[1].default_value = 1.0
    w.inputs[0].default_value = (0.012, 0.016, 0.03, 1)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    quick = "--quick" in sys.argv
    s, cam = setup(quick)
    outdir = os.path.join(os.path.dirname(HERE), "renders")
    os.makedirs(outdir, exist_ok=True)
    if not args or "00_birdseye" in args:
        birdseye(s, cam, os.path.join(outdir, "level_00_birdseye.png"), quick)
        print("rendered birdseye", flush=True)
    for name, (eye, tgt, lens) in VIEWS.items():
        if args and name not in args:
            continue
        cam.data.type = "PERSP"
        cam.data.lens = lens
        look(cam, eye, tgt)
        s.render.resolution_x, s.render.resolution_y = (640, 360) if quick else (1280, 720)
        s.render.filepath = os.path.join(outdir, f"level_{name}.png")
        bpy.ops.render.render(write_still=True)
        print("rendered", name, flush=True)


if __name__ == "__main__":
    main()
