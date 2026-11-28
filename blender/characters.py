"""NPC roster and body builder (Day 1 regulars + 김 사장).

Each character = one shared humanoid rig (charkit.BONES scaled to height/build) + one skinned
mesh built from lofted parts (skin, clothing layers, hair, accessories) + the shared animation
set (built by animations.py). Realistic low/mid-poly, muted 2010s Korean night-time clothes.
"""
import math
from mathutils import Vector
import bpy
from bl import mat
from charkit import Part, loft, blob, boxy, make_mesh, build_armature

# ------------------------------------------------------------------ roster
# top: (kind, fabric, sleeves) kind: tee|shirt|hoodie|fleece|cardigan|puffer|jacket
# outer: optional (kind, fabric) vest|apron drawn over the top
CHARACTERS = [
    dict(id="boss_kim", label="김 사장", sex="m", h=1.70, w=1.12, skin="tan",
         top=("shirt", "cl_shirt_check", "long"), outer=("vest", "cl_vest_navy"), pants="cl_slacks_grey",
         shoes=(40, 34, 30), hair=("balding", "hair_grey"), glasses=True,
         face=dict(brow=((90, 86, 80), 1.1), eye=(0.04, 0.6), lips=(150, 95, 85), stubble=0.6, wrinkles=True, scalp=(120, 115, 110))),
    dict(id="cust_office", label="롤하는직장인", sex="m", h=1.75, w=1.0, skin="light",
         top=("shirt", "cl_shirt_white", "long"), pants="cl_slacks_charcoal", shoes=(20, 18, 18),
         hair=("short", "hair_black"), face=dict(brow=((30, 24, 22), 1.0), eye=(0.044, 0.8), lips=(165, 100, 90), stubble=0.35)),
    dict(id="cust_hoodie_f", label="새벽감성", sex="f", h=1.62, w=0.92, skin="pale",
         top=("hoodie", "cl_hoodie_beige", "long"), pants="cl_leggings_black", shoes=(225, 222, 215),
         hair=("long", "hair_darkbrown"), face=dict(brow=((55, 40, 32), 0.8), eye=(0.046, 0.2), lips=(190, 105, 105), blush=True, scalp=(48, 34, 26))),
    dict(id="cust_puffer", label="막차놓침", sex="m", h=1.78, w=1.0, skin="medium",
         top=("puffer", "cl_puffer_black", "long"), pants="cl_jeans_blue", shoes=(200, 200, 196),
         hair=("cap", "hair_black"), face=dict(brow=((28, 22, 20), 1.1), eye=(0.043, 0.3), lips=(160, 95, 85), stubble=0.2)),
    dict(id="cust_glasses", label="dkdlel", sex="m", h=1.71, w=0.9, skin="light",
         top=("hoodie", "cl_hoodie_grey", "long"), pants="cl_training_black", shoes=(60, 60, 64),
         hair=("messy", "hair_black"), glasses=True, face=dict(brow=((30, 24, 22), 0.9), eye=(0.042, 0.5), lips=(170, 105, 95))),
    dict(id="cust_heavy", label="치킨은사랑", sex="m", h=1.74, w=1.25, skin="medium",
         top=("fleece", "cl_fleece_maroon", "long"), pants="cl_training_black", shoes=(30, 30, 32),
         hair=("short", "hair_black"), face=dict(brow=((26, 22, 20), 1.2), eye=(0.04, 0.4), lips=(160, 95, 85), stubble=0.5)),
    dict(id="cust_jacket", label="광부123", sex="m", h=1.76, w=1.02, skin="tan",
         top=("jacket", "cl_jacket_olive", "long"), pants="cl_jeans_black", shoes=(70, 52, 38),
         hair=("buzz", "hair_black"), face=dict(brow=((26, 22, 20), 1.0), eye=(0.043, 0.2), lips=(155, 95, 85), stubble=0.25)),
    dict(id="cust_mask_f", label="ㅇㅇ", sex="f", h=1.6, w=0.9, skin="light",
         top=("cardigan", "cl_cardigan_navy", "long"), inner="cl_tee_black", pants="cl_jeans_blue", shoes=(30, 30, 32),
         hair=("bob", "hair_black"), mask=True, face=dict(brow=((30, 24, 22), 0.8), eye=(0.046, 0.4), lips=(185, 110, 105), blush=True)),
    # walk-in customers (arrive during the night)
    dict(id="cust_late_m", label="새벽 손님", sex="m", h=1.73, w=0.98, skin="medium",
         top=("hoodie", "cl_hoodie_black", "long"), pants="cl_jeans_black", shoes=(210, 205, 200),
         hair=("messy", "hair_brown"), face=dict(brow=((50, 36, 28), 1.0), eye=(0.043, 0.7), lips=(160, 95, 88), stubble=0.3, scalp=(86, 58, 40))),
    # the night of 2016-12-02 (DAY 2~5)
    dict(id="ghost_worker", label="민재", sex="m", h=1.74, w=0.95, skin="pale",
         top=("tee", "cl_shirt_white", "short"), outer=("vest", "cl_apron_black"), pants="cl_slacks_charcoal", shoes=(24, 24, 26),
         hair=("short", "hair_black"), face=dict(hollow=True, eye=(0.05, 0.0), scalp=(22, 20, 20))),
    dict(id="burnt_figure", label="???", sex="m", h=1.8, w=0.92, skin="charred",
         top=("tee", "cl_charred", "short"), outer=("vest", "cl_charred"), pants="cl_charred", shoes=(14, 12, 12),
         hair=("buzz", "cl_charred"), face=dict(charred=True, eye=(0.05, 0.0))),
    dict(id="cust_late_f", label="롱패딩 손님", sex="f", h=1.65, w=0.95, skin="light",
         top=("puffer", "cl_puffer_black", "long"), pants="cl_leggings_black", shoes=(225, 222, 215),
         hair=("long", "hair_black"), face=dict(brow=((30, 24, 22), 0.8), eye=(0.046, 0.5), lips=(180, 100, 100), blush=True)),
]

SEG = 14


def _m(name):
    if name.startswith(("cl_", "hair_", "skin_")):
        return mat(name, tex=name, rough=0.8)
    return mat(name)


def _flat(name, rgb, rough=0.6, metal=0.0):
    return mat(name, color=tuple((c / 255.0) ** 2.2 for c in rgb), rough=rough, metal=metal)


def build(spec, coll):
    """Build rig + skinned mesh for one roster entry. Returns (rig, mesh)."""
    k = spec["h"] / 1.72
    w = spec["w"]
    f = spec["sex"] == "f"
    rig = build_armature(spec["id"], k, 1.0 + (w - 1.0) * 0.5, coll)
    skin = _m("skin_" + spec["skin"])
    face = mat("face_" + spec["id"], image=f"characters/face_{spec['id']}.png", rough=0.55)
    top_kind, top_fab, sleeves = spec["top"]
    top = _m(top_fab)
    inner = _m(spec["inner"]) if spec.get("inner") else top
    pants = _m(spec["pants"])
    shoes = _flat(f"shoe_{spec['id']}", spec["shoes"], 0.55)
    hairm = _m(spec["hair"][1])
    dark = _flat("acc_black", (18, 18, 20), 0.35)
    white = _flat("acc_mask_white", (228, 228, 224), 0.8)

    def P(v):
        return Vector((v[0] * k * (1 + (w - 1) * 0.5), v[1] * k, v[2] * k))
    parts = []

    # ---------------- torso (top + belt line into pants)
    hem = {"puffer": 0.84, "jacket": 0.86, "hoodie": 0.88, "fleece": 0.9, "cardigan": 0.86}.get(top_kind, 0.95)
    if f:
        prof = [(0.82, 0.07, 0.055), (0.86, 0.158, 0.1), (0.91, 0.172, 0.108), (0.97, 0.165, 0.104), (1.05, 0.138, 0.092), (1.12, 0.135, 0.092),
                (1.2, 0.15, 0.108), (1.27, 0.158, 0.118), (1.34, 0.162, 0.1), (1.39, 0.163, 0.092), (1.43, 0.14, 0.08), (1.47, 0.095, 0.064), (1.51, 0.058, 0.05)]
    else:
        prof = [(0.82, 0.07, 0.055), (0.86, 0.15, 0.095), (0.91, 0.166, 0.102), (0.97, 0.166, 0.102), (1.04, 0.158, 0.1), (1.12, 0.156, 0.102),
                (1.24, 0.172, 0.114), (1.33, 0.184, 0.11), (1.39, 0.186, 0.1), (1.43, 0.16, 0.086), (1.47, 0.105, 0.068), (1.51, 0.062, 0.052)]
    puff = 0.025 if top_kind == "puffer" else (0.012 if top_kind in ("jacket", "fleece", "hoodie") else 0.0)
    belly = max(0.0, w - 1.0)
    rings = []
    for z, rx, ry in prof:
        extra = (puff + 0.007) if hem - 0.01 <= z <= 1.46 else 0.0      # cloth sits just outside the waistband
        b = belly * (0.11 if 0.95 < z < 1.25 else 0.05)
        rings.append(((z - 0.82) / (1.51 - 0.82), (rx * w + extra) * k, (ry * (1 + belly * 0.6) + extra + b) * k))
    zs = [z for z, _, _ in prof]
    torso = Part("torso", ["hips", "spine", "chest", "neck", "shoulder.L", "shoulder.R", "thigh.L", "thigh.R"],
                 [pants, top, inner])
    torso.bone_bias = {"thigh.L": 0.35, "thigh.R": 0.35, "shoulder.L": 0.7, "shoulder.R": 0.7}
    loft(torso, P((0, 0, 0.82)), P((0, 0, 1.51)), rings, seg=SEG + 2, offsets=[(0, -0.004 * k if z > 1.2 else 0) for z in zs],
         mat_of=lambda i: 0 if zs[i] < hem - 0.01 else 1)
    parts.append(torso)

    # ---------------- outer layer (vest)
    if spec.get("outer"):
        kind, fab = spec["outer"]
        om = _m(fab)
        vest = Part("outer", torso.bones, [om])
        vest.bone_bias = dict(torso.bone_bias)
        vr = [((z - 0.9) / (1.44 - 0.9), (rx * w + 0.022) * k, (ry * (1 + belly * 0.6) + 0.024 + belly * 0.1) * k) for z, rx, ry in prof if 0.9 <= z <= 1.44]
        loft(vest, P((0, 0, 0.9)), P((0, 0, 1.44)), vr, seg=SEG + 2, cap0=False, cap1=False,
             keep=lambda c: not (abs(c.x) < 0.035 * k and c.y < 0))      # open zip line
        parts.append(vest)

    # ---------------- hood (down, behind the neck) + drawstrings
    if top_kind == "hoodie":
        hood = Part("hood", ["chest", "neck"], [top])
        blob(hood, P((0, 0.07, 1.47)), 0.085 * k, seg=12, rings=6, squash=(1.25, 0.6, 0.65))
        for s in (-1, 1):
            loft(hood, P((s * 0.04, -0.112, 1.44)), P((s * 0.046, -0.12, 1.29)), [(0, 0.004, 0.004), (1, 0.004, 0.004)], seg=5)
        parts.append(hood)
    if top_kind == "puffer":
        collar = Part("collar", ["chest", "neck"], [top])
        loft(collar, P((0, 0, 1.43)), P((0, 0, 1.53)), [(0, 0.085 * k, 0.07 * k), (1, 0.075 * k, 0.065 * k)], seg=SEG, cap0=False, cap1=False)
        parts.append(collar)

    # ---------------- neck & head
    neck = Part("neck", ["chest", "neck", "head"], [skin])
    loft(neck, P((0, -0.004, 1.44)), P((0, -0.012, 1.575)), [(0, 0.056 * k, 0.05 * k), (1, 0.05 * k, 0.052 * k)], seg=12, cap0=False, cap1=False)
    parts.append(neck)
    head = Part("head", ["neck", "head"], [face, skin])
    head.bone_bias = {"neck": 0.15}
    hz0, hz1 = 1.535, 1.805
    hp = [(1.535, 0.044, 0.05, 0.0), (1.565, 0.062, 0.075, -0.012), (1.6, 0.072, 0.089, -0.012), (1.64, 0.078, 0.097, -0.008),
          (1.68, 0.082, 0.1, -0.004), (1.72, 0.083, 0.1, 0.0), (1.755, 0.077, 0.094, 0.004), (1.785, 0.058, 0.074, 0.006),
          (1.8, 0.03, 0.04, 0.006), (1.805, 0.0, 0.0, 0.006)]
    if f:
        hp = [(z, rx * 0.95, ry * 0.96, oy) for z, rx, ry, oy in hp]
    loft(head, P((0, -0.012, hz0)), P((0, -0.012, hz1)), [((z - hz0) / (hz1 - hz0), rx * k, ry * k) for z, rx, ry, oy in hp],
         seg=18, head_uv=(0.0, 1.0), offsets=[(0, oy * k) for z, rx, ry, oy in hp], cap1=False)
    blob(head, P((0, -0.108 if not f else -0.104, 1.655)), 0.019 * k, seg=8, rings=5, mat=1, squash=(0.7, 1.0, 1.25))   # nose
    for s in (-1, 1):
        blob(head, P((s * 0.083 * (0.95 if f else 1), -0.004, 1.67)), 0.024 * k, seg=8, rings=5, mat=1, squash=(0.35, 0.65, 1.15))  # ears
    parts.append(head)

    # ---------------- hair & headwear
    style, _ = spec["hair"]
    hair = Part("hair", ["neck", "head"], [hairm, dark])
    hair.bone_bias = {"neck": 0.05}
    grow = {"buzz": 0.004, "balding": 0.006, "short": 0.012, "messy": 0.016, "cap": 0.012, "long": 0.014, "bob": 0.016}[style]

    def hair_keep(c):
        z = c.z / k
        front = c.y < -0.045 * k
        if style == "balding":
            if z > 1.76:
                return False
            return not front and z > 1.6
        line = {"buzz": 1.745, "short": 1.75, "messy": 1.735, "cap": 1.74, "long": 1.75, "bob": 1.722}[style]
        if front:
            return z > line
        if abs(c.x) > 0.06 * k and c.y < 0.0:       # temples / sideburns
            return z > (1.67 if style in ("long", "bob") else 1.69)
        return z > (1.6 if style != "bob" else 1.56)
    hr = [((z - hz0) / (hz1 - hz0), rx * k + grow * k, ry * k + grow * k) for z, rx, ry, oy in hp]
    hr[-1] = (1.0, 0.0, 0.0)
    hr[-2] = (hr[-2][0], hr[-2][1] + grow * 0.6 * k, hr[-2][2] + grow * 0.6 * k)
    loft(hair, P((0, -0.012, hz0)), P((0, -0.012, hz1 + grow)), hr, seg=18, offsets=[(0, oy * k) for z, rx, ry, oy in hp],
         keep=hair_keep, cap0=False, cap1=False, tile=0.12)
    if style == "messy":
        import random
        rr = random.Random(5)
        for i, v in enumerate(hair.verts):
            if v.z > 1.7 * k:
                hair.verts[i] = v + Vector((rr.uniform(-0.006, 0.006), rr.uniform(-0.006, 0.006), rr.uniform(0, 0.01)))
    if style == "long":
        hair.bones = ["neck", "head", "chest"]
        hair.bone_bias = {"chest": 0.25, "neck": 0.3}
        loft(hair, P((0, 0.065, 1.74)), P((0, 0.075, 1.3)), [(0, 0.085 * k, 0.04 * k), (0.4, 0.1 * k, 0.035 * k), (1, 0.085 * k, 0.018 * k)],
             seg=12, tile=0.12)
    if style == "bob":
        loft(hair, P((0, 0.0, 1.7)), P((0, 0.0, 1.565)), [(0, 0.092 * k, 0.105 * k), (1, 0.098 * k, 0.108 * k)], seg=18,
             cap0=False, cap1=False, tile=0.12, keep=lambda c: c.y > -0.06 * k)
    if style == "cap":
        loft(hair, P((0, -0.012, 1.7)), P((0, -0.012, 1.83)), [(0, 0.092 * k, 0.108 * k), (0.5, 0.088 * k, 0.102 * k), (0.85, 0.06 * k, 0.07 * k), (1, 0.0, 0.0)],
             seg=18, mat_of=lambda i: 1, cap0=False, tile=0.12)
        boxy(hair, P((0, -0.13, 1.715)), (0.15 * k, 0.09 * k, 0.012 * k), mat=1, rot_x=math.radians(-8))
    parts.append(hair)

    if spec.get("glasses"):
        g = Part("glasses", ["head"], [dark])
        for s in (-1, 1):
            loft(g, P((s * 0.036, -0.103, 1.695)), P((s * 0.036, -0.107, 1.695)), [(0, 0.024 * k, 0.017 * k), (1, 0.024 * k, 0.017 * k)],
                 seg=10, cap0=False, cap1=False)
            loft(g, P((s * 0.06, -0.104, 1.7)), P((s * 0.084, 0.0, 1.698)), [(0, 0.0025, 0.0025), (1, 0.0025, 0.0025)], seg=4)
        loft(g, P((-0.012, -0.106, 1.7)), P((0.012, -0.106, 1.7)), [(0, 0.0025, 0.0025), (1, 0.0025, 0.0025)], seg=4)
        parts.append(g)
    if spec.get("mask"):
        mk = Part("mask", ["head"], [white])
        mr = [((z - 1.565) / (1.68 - 1.565), rx * k + 0.006, ry * k + 0.008) for z, rx, ry, oy in hp if 1.565 <= z <= 1.68]
        loft(mk, P((0, -0.02, 1.565)), P((0, -0.02, 1.68)), mr, seg=18, cap0=False, cap1=False, keep=lambda c: c.y < -0.035 * k)
        for s in (-1, 1):
            loft(mk, P((s * 0.07, -0.05, 1.64)), P((s * 0.083, 0.0, 1.67)), [(0, 0.002, 0.002), (1, 0.002, 0.002)], seg=4)
        parts.append(mk)

    # ---------------- arms & hands
    long_sleeve = sleeves == "long"
    for s, X in ((1, "L"), (-1, "R")):
        b = lambda n: f"{n}.{X}"
        sh, el, wr, tip = P((s * 0.185, 0.01, 1.415)), P((s * 0.235, 0.01, 1.135)), P((s * 0.27, -0.01, 0.885)), P((s * 0.284, -0.016, 0.74))
        ar = 1.0 + belly * 0.35 + (0.12 if top_kind == "puffer" else 0) + (-0.08 if f else 0)
        up = Part("upper_arm", ["chest", b("shoulder"), b("upper_arm"), b("forearm")], [top, skin])
        up.bone_bias = {"chest": 0.25}
        loft(up, P((s * 0.165, 0.01, 1.455)), el, [(0, 0.012 * k, 0.014 * k), (0.06, 0.04 * ar * k, 0.046 * ar * k), (0.14, 0.053 * ar * k, 0.056 * ar * k),
                                                (0.3, 0.052 * ar * k, 0.052 * ar * k), (0.7, 0.045 * ar * k, 0.046 * ar * k), (1, 0.042 * ar * k, 0.043 * ar * k)],
             seg=12, mat_of=lambda i: 0 if long_sleeve or i < 2 else 1, cap0=False)
        parts.append(up)
        fo = Part("forearm", [b("upper_arm"), b("forearm"), b("hand")], [top, skin])
        cuff = 0.035 if top_kind in ("puffer", "jacket", "fleece") else 0.0
        loft(fo, el + (el - wr).normalized() * 0.02 * k, wr, [(0, 0.043 * ar * k, 0.044 * ar * k), (0.45, 0.041 * ar * k, 0.04 * ar * k),
                                                           (0.85, 0.034 * ar * k + cuff * 0.3, 0.034 * ar * k + cuff * 0.3), (0.97, 0.033 * k + cuff * 0.3, 0.033 * k + cuff * 0.3), (1.0, 0.024 * k, 0.026 * k)],
             seg=12, mat_of=lambda i: 0 if long_sleeve and i < 3 else 1, cap1=False)
        parts.append(fo)
        hd = Part("hand", [b("forearm"), b("hand")], [skin])
        hd.bone_bias = {b("forearm"): 0.3}
        loft(hd, wr + (wr - tip).normalized() * 0.01, tip, [(0, 0.017 * k, 0.025 * k), (0.2, 0.019 * k, 0.038 * k), (0.55, 0.017 * k, 0.043 * k),
                                                         (0.8, 0.014 * k, 0.038 * k), (1, 0.006 * k, 0.018 * k)], seg=10)
        loft(hd, P((s * 0.262, -0.03, 0.87)), P((s * 0.262, -0.052, 0.812)), [(0, 0.011 * k, 0.011 * k), (1, 0.007 * k, 0.007 * k)], seg=6)
        parts.append(hd)

        # ---------------- legs & shoes
        lg = Part("leg", ["hips", b("thigh"), b("shin"), b("foot")], [pants])
        lg.bone_bias = {"hips": 0.5, b("foot"): 0.4}
        lw = 1.0 + belly * 0.45 + (0.06 if f else 0)
        flare = 0.012 if spec["pants"].startswith(("cl_slacks", "cl_jeans")) else 0.0
        # starts inside the hips (below the shirt hem) so it can never poke through the top
        loft(lg, P((s * 0.084, 0.0, 0.93)), P((s * 0.1, 0.01, 0.075)),
             [(0, 0.06 * lw * k, 0.07 * lw * k), (0.06, 0.088 * lw * k, 0.094 * lw * k), (0.14, 0.088 * lw * k, 0.092 * lw * k), (0.32, 0.074 * lw * k, 0.077 * lw * k),
              (0.5, 0.058 * k, 0.062 * k), (0.56, 0.056 * k, 0.06 * k), (0.67, 0.056 * k, 0.062 * k), (0.88, 0.044 * k + flare, 0.046 * k + flare),
              (1.0, 0.045 * k + flare, 0.048 * k + flare)], seg=12, cap0=False)
        parts.append(lg)
        sho = Part("shoe", [b("shin"), b("foot")], [shoes])
        sho.bone_bias = {b("shin"): 0.2}
        boxy(sho, P((s * 0.1, -0.035, 0.045)), (0.1 * k, 0.27 * k, 0.09 * k))
        parts.append(sho)
    mesh = make_mesh(spec["id"], parts, rig, coll)
    mesh["character"] = spec["id"]
    return rig, mesh
