"""Review renders for the NPC roster (Cycles).

Run:  python3 blender/render_characters.py
Out:  renders/characters_lineup.png   (all characters, idle pose, front 3/4)
      renders/characters_faces.png    (head close-ups)
      renders/characters_poses.png    (walk · 앉아서 타이핑 · 호출 · 먹기 · 결제 · 대화)
"""
import json, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "lib"), HERE]
import bpy
from mathutils import Vector
from PIL import Image, ImageDraw
import bl
from texlib import font

OUT = os.path.join(bl.ROOT, "renders")


def setup(res=(1800, 760), samples=48):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, "source", "characters.blend"))
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    s.render.resolution_x, s.render.resolution_y = res
    s.view_settings.view_transform = "AgX"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.33, 0.35, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    floor = bl.box("floor", (60, 60, 0.01), (0, 0, -0.005), bl.mat("rv_floor", color=(0.3, 0.3, 0.31), rough=0.8))
    for nm, loc, e, sz in (("key", (-3, -5, 5), 1400, 4), ("fill", (5, -4, 2.5), 450, 5), ("rim", (0, 5, 4), 700, 3)):
        L = bpy.data.objects.new(nm, bpy.data.lights.new(nm, "AREA")); s.collection.objects.link(L)
        L.data.energy = e; L.data.size = sz; L.location = loc
        L.rotation_euler = (Vector((0, 0, 1)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); s.collection.objects.link(cam); s.camera = cam
    return s, cam


def rigs():
    return sorted([o for o in bpy.data.objects if o.type == "ARMATURE"], key=lambda o: o.location.x)


def pose(rig, anim, frame):
    ad = rig.animation_data
    act = bpy.data.actions.get(f"{rig.name}|{anim}")
    for tr in ad.nla_tracks:
        tr.mute = True
    ad.action = act
    if hasattr(ad, "action_slot") and act.slots:
        ad.action_slot = act.slots[0]
    bpy.context.scene.frame_set(frame)


def look(cam, target, frm, lens=50):
    cam.location = frm
    cam.rotation_euler = (Vector(target) - Vector(frm)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens


def label(path, names, xs):
    """xs: world positions → labels centred under each figure (projected through the camera)."""
    from bpy_extras.object_utils import world_to_camera_view
    s = bpy.context.scene
    im = Image.open(path).convert("RGB")
    d = ImageDraw.Draw(im)
    f = font(26, True)
    for n, p in zip(names, xs):
        u = world_to_camera_view(s, s.camera, Vector(p)).x * im.width
        tw = d.textlength(n, font=f)
        d.text((u - tw / 2, im.height - 46), n, font=f, fill=(235, 235, 230))
    im.save(path)


def main():
    meta = json.load(open(os.path.join(bl.ROOT, "game", "assets", "models", "characters", "characters.json")))
    s, cam = setup()
    rs = rigs()
    n = len(rs)
    gap = 0.85
    for i, r in enumerate(rs):
        r.location = (i * gap - (n - 1) * gap / 2, 0, 0)
        pose(r, "idle", 12)
    look(cam, (0, 0, 0.92), (0, -1.2 * n, 1.3), 42)
    p = os.path.join(OUT, "characters_lineup.png")
    s.render.filepath = p
    bpy.ops.render.render(write_still=True)
    label(p, [meta[r.name[:-4]]["label"] for r in rs], [r.location for r in rs])
    # faces
    s.render.resolution_x, s.render.resolution_y = 1800, 520
    for i, r in enumerate(rs):
        r.location = (i * 0.32 - (n - 1) * 0.32 / 2, 0, -meta[r.name[:-4]]["height"] + 1.72)
    look(cam, (0, 0, 1.66), (0, -2.9, 1.7), 50)
    p = os.path.join(OUT, "characters_faces.png")
    s.render.filepath = p
    bpy.ops.render.render(write_still=True)
    # poses
    s.render.resolution_x, s.render.resolution_y = 1800, 700
    chair = bl.mat("rv_chair", color=(0.03, 0.03, 0.035), rough=0.5)
    shown = [("cust_office", "walk", 6, "걷기"), ("cust_hoodie_f", "sit_type", 10, "앉아서 게임"), ("cust_puffer", "sit_call", 20, "손 들어 호출"),
             ("cust_heavy", "sit_eat", 36, "먹기"), ("cust_glasses", "pay", 30, "카운터 결제"), ("boss_kim", "talk", 20, "대화")]
    byname = {r.name[:-4]: r for r in rs}
    for r in rs:
        r.location = (100, 100, 0)
    for i, (cid, anim, fr, _) in enumerate(shown):
        r = byname[cid]
        x = i * 1.1 - 2.75
        r.location = (x, 0, 0)
        r.rotation_euler = (0, 0, math.radians(-35))
        pose(r, anim, fr)
        if anim.startswith("sit"):
            seat = Vector((x, 0, 0)) + Vector((math.sin(math.radians(-35)), math.cos(math.radians(-35)), 0)) * -0.0
            # a simple seat block under the pelvis for context
            off = Vector((0, 0.42, 0))
            off.rotate(r.rotation_euler)
            bl.box(f"seat_{i}", (0.45, 0.45, 0.44), (x + off.x, off.y, 0), chair, origin="bottom")
    look(cam, (0, 0, 0.85), (0, -8.4, 1.6), 40)
    p = os.path.join(OUT, "characters_poses.png")
    s.render.filepath = p
    bpy.ops.render.render(write_still=True)
    label(p, [x[3] for x in shown], [byname[x[0]].location for x in shown])
    print("rendered character sheets")


if __name__ == "__main__":
    main()
