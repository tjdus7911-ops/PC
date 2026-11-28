"""Character toolkit: lofted body parts, a shared humanoid rig, distance-based skin weights,
and pose / keyframe helpers. Blender Z-up, character faces -Y, origin between the feet.

Everything is procedural (no external meshes): parts are lofted tubes (rings of ellipses along a
straight axis), UV-mapped in real metres (u = arc length, v = length) so tiling fabric textures
keep their density, except heads, whose u runs once around the head so a painted face texture
(front at u = 0.5) wraps correctly.
"""
import math
import bpy, bmesh
from mathutils import Vector, Matrix, Euler, Quaternion

# ------------------------------------------------------------------ rig (1.72 m reference)
# name: (head, tail, parent)   — A-pose arms (≈10° out), legs straight
BONES = {
    "root": ((0, 0, 0), (0, 0.25, 0), None),
    "hips": ((0, 0, 0.94), (0, 0, 1.04), "root"),
    "spine": ((0, 0, 1.04), (0, 0.005, 1.22), "hips"),
    "chest": ((0, 0.005, 1.22), (0, 0, 1.44), "spine"),
    "neck": ((0, 0, 1.44), (0, -0.01, 1.555), "chest"),
    "head": ((0, -0.01, 1.555), (0, -0.01, 1.78), "neck"),
    "shoulder.L": ((0.03, 0, 1.415), (0.175, 0.01, 1.42), "chest"),
    "upper_arm.L": ((0.185, 0.01, 1.415), (0.235, 0.01, 1.135), "shoulder.L"),
    "forearm.L": ((0.235, 0.01, 1.135), (0.27, -0.01, 0.885), "upper_arm.L"),
    "hand.L": ((0.27, -0.01, 0.885), (0.282, -0.015, 0.775), "forearm.L"),
    "thigh.L": ((0.092, 0, 0.93), (0.096, -0.01, 0.5), "hips"),
    "shin.L": ((0.096, -0.01, 0.5), (0.1, 0.01, 0.085), "thigh.L"),
    "foot.L": ((0.1, 0.01, 0.085), (0.105, -0.13, 0.02), "shin.L"),
}
for _n in list(BONES):
    if _n.endswith(".L"):
        h, t, p = BONES[_n]
        BONES[_n[:-2] + ".R"] = ((-h[0], h[1], h[2]), (-t[0], t[1], t[2]), p[:-2] + ".R" if p.endswith(".L") else p)


def scaled(p, k, wk=1.0):
    """Scale a rest point by height factor k (and width factor wk on X)."""
    return Vector((p[0] * k * wk, p[1] * k, p[2] * k))


def build_armature(name, k=1.0, wk=1.0, coll=None):
    arm = bpy.data.armatures.new(name + "_rig")
    ob = bpy.data.objects.new(name + "_rig", arm)
    (coll or bpy.context.scene.collection).objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for n, (h, t, p) in BONES.items():
        b = arm.edit_bones.new(n)
        b.head = scaled(h, k, wk)
        b.tail = scaled(t, k, wk)
        b.roll = 0.0
        eb[n] = b
    for n, (h, t, p) in BONES.items():
        if p:
            eb[n].parent = eb[p]
            eb[n].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in ob.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return ob


# ------------------------------------------------------------------ loft
def _frame(d):
    d = d.normalized()
    ref = Vector((0, 1, 0)) if abs(d.dot(Vector((0, 1, 0)))) < 0.9 else Vector((0, 0, 1))
    x = ref.cross(d).normalized()        # lateral
    y = d.cross(x).normalized()          # front/back (≈ world Y for vertical parts)
    return x, y


class Part:
    """A lofted part: verts, faces, per-face material slot, per-loop UVs, skinning candidates."""
    def __init__(self, name, bones, mats):
        self.name, self.bones, self.mats = name, bones, mats
        self.verts, self.faces, self.fmat, self.uvs = [], [], [], []
        self.bone_bias = {}


def loft(part, p0, p1, rings, seg=12, mat_of=None, cap0=True, cap1=True, head_uv=None, offsets=None, tile=0.35, keep=None):
    """rings: [(t, rx, ry)] along p0→p1 (t in 0..1). rx lateral, ry front/back.
    offsets: optional [(dx, dy)] per ring (shift in lateral / front-back frame, e.g. a chin).
    mat_of(i) → slot index for the band between ring i and i+1 (default 0).
    head_uv=(v0, v1): u wraps once around (front at 0.5), v from ring t mapped to v0..v1."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    L = d.length
    fx, fy = _frame(d)
    base = len(part.verts)
    ring_ids = []
    for i, (t, rx, ry) in enumerate(rings):
        c = p0 + d * t
        if offsets:
            c = c + fx * offsets[i][0] + fy * offsets[i][1]
        ids = []
        for j in range(seg):
            a = -math.pi / 2 + 2 * math.pi * (j / seg - 0.5)
            v = c + fx * (rx * math.cos(a)) + fy * (ry * math.sin(a))
            ids.append(len(part.verts))
            part.verts.append(v)
        ring_ids.append(ids)

    def uv(i, j):
        t, rx, ry = rings[i]
        if head_uv:
            return (j / seg, head_uv[0] + (head_uv[1] - head_uv[0]) * t)
        circ = math.pi * (3 * (rx + ry) - math.sqrt((3 * rx + ry) * (rx + 3 * ry)))
        return (circ * j / seg / tile, L * t / tile)

    for i in range(len(rings) - 1):
        m = mat_of(i) if mat_of else 0
        for j in range(seg):
            j2 = (j + 1) % seg
            a, b_, c_, d_ = ring_ids[i][j], ring_ids[i][j2], ring_ids[i + 1][j2], ring_ids[i + 1][j]
            if keep and not keep((part.verts[a] + part.verts[b_] + part.verts[c_] + part.verts[d_]) / 4):
                continue
            part.faces.append((a, b_, c_, d_))
            part.fmat.append(m)
            part.uvs.append([uv(i, j), uv(i, j + 1), uv(i + 1, j + 1), uv(i + 1, j)])
    for cap, i, rev in ((cap0, 0, True), (cap1, len(rings) - 1, False)):
        if not cap or rings[i][1] < 1e-4:
            continue
        cid = len(part.verts)
        part.verts.append(sum((part.verts[k] for k in ring_ids[i]), Vector()) / seg)
        m = mat_of(min(i, len(rings) - 2)) if mat_of else 0
        for j in range(seg):
            j2 = (j + 1) % seg
            if rev:
                f, uvs = (ring_ids[i][j2], ring_ids[i][j], cid), [uv(i, j + 1), uv(i, j), (0.5, 0.5)]
            else:
                f, uvs = (ring_ids[i][j], ring_ids[i][j2], cid), [uv(i, j), uv(i, j + 1), (0.5, 0.5)]
            if head_uv:
                uvs[2] = ((j + 0.5) / seg, uvs[0][1])
            part.faces.append(f)
            part.fmat.append(m)
            part.uvs.append(uvs)
    return part


def blob(part, center, r, seg=8, rings=5, mat=0, squash=(1, 1, 1)):
    """Small ellipsoid (ears, nose tip, buttons)."""
    c = Vector(center)
    base = len(part.verts)
    for i in range(rings + 1):
        th = math.pi * i / rings
        for j in range(seg):
            ph = 2 * math.pi * j / seg
            part.verts.append(c + Vector((r * math.sin(th) * math.cos(ph) * squash[0],
                                          r * math.sin(th) * math.sin(ph) * squash[1],
                                          r * math.cos(th) * squash[2])))
    for i in range(rings):
        for j in range(seg):
            j2 = (j + 1) % seg
            a = base + i * seg + j
            part.faces.append((a, base + i * seg + j2, base + (i + 1) * seg + j2, base + (i + 1) * seg + j))
            part.fmat.append(mat)
            part.uvs.append([(0.5, 0.5)] * 4)


def boxy(part, center, size, mat=0, bevel_k=0.25, rot_x=0.0):
    """Rounded box built as a loft along Y (shoes, phone, bag)."""
    c = Vector(center)
    sx, sy, sz = size
    rings = [(0.0, sx * 0.35, sz * 0.35), (0.06, sx * 0.48, sz * 0.48), (0.2, sx * 0.5, sz * 0.5),
             (0.8, sx * 0.5, sz * 0.5), (0.94, sx * 0.46, sz * 0.44), (1.0, sx * 0.3, sz * 0.25)]
    p0 = c + Vector((0, sy / 2, 0))
    p1 = c + Vector((0, -sy / 2, 0))
    if rot_x:
        R = Matrix.Rotation(rot_x, 3, "X")
        p0 = c + R @ (p0 - c)
        p1 = c + R @ (p1 - c)
    loft(part, p0, p1, rings, seg=10, mat_of=lambda i: mat)


# ------------------------------------------------------------------ mesh + weights
def _seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (a + ab * t - p).length


def make_mesh(name, parts, rig, coll=None, power=4.0):
    """Join parts into one skinned mesh parented to `rig` (vertex groups by bone distance)."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    slots = []
    vg_rows = []
    heads = {b.name: rig.data.bones[b.name].head_local.copy() for b in rig.data.bones}
    tails = {b.name: rig.data.bones[b.name].tail_local.copy() for b in rig.data.bones}
    for part in parts:
        local = []
        for m in part.mats:
            if m not in slots:
                slots.append(m)
            local.append(slots.index(m))
        vmap = []
        used = set(i for f in part.faces for i in f)
        for vi, v in enumerate(part.verts):
            if vi not in used:          # filtered shells leave loose verts behind
                vmap.append(None)
                continue
            vmap.append(bm.verts.new(v))
            ws = []
            for bn in part.bones:
                dd = _seg_dist(v, heads[bn], tails[bn])
                ws.append((bn, part.bone_bias.get(bn, 1.0) / (dd + 0.012) ** power))
            tot = sum(w for _, w in ws)
            ws = sorted(((b, w / tot) for b, w in ws), key=lambda x: -x[1])[:3]
            tot = sum(w for _, w in ws)
            vg_rows.append([(b, w / tot) for b, w in ws if w / tot > 0.01])
        for f, m, uvs in zip(part.faces, part.fmat, part.uvs):
            try:
                face = bm.faces.new([vmap[i] for i in f])
            except ValueError:
                continue
            face.material_index = local[m]
            face.smooth = True
            for lp, u in zip(face.loops, uvs):
                lp[uvl].uv = u
    bm.verts.index_update()
    bm.to_mesh(me)
    bm.free()
    for m in slots:
        me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    (coll or bpy.context.scene.collection).objects.link(ob)
    groups = {}
    for i, row in enumerate(vg_rows):
        for b, w in row:
            g = groups.get(b) or ob.vertex_groups.new(name=b)
            groups[b] = g
            g.add([i], w, "REPLACE")
    ob.parent = rig
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    return ob


# ------------------------------------------------------------------ posing
def rot_local(rig, bone, ex=0.0, ey=0.0, ez=0.0):
    """Rotation given in armature axes (degrees, relative to the parent) → pose-bone quaternion."""
    R = Euler((math.radians(ex), math.radians(ey), math.radians(ez)), "XYZ").to_matrix()
    Rr = rig.data.bones[bone].matrix_local.to_3x3()
    return (Rr.inverted() @ R @ Rr).to_quaternion()


def loc_local(rig, bone, dx=0.0, dy=0.0, dz=0.0):
    Rr = rig.data.bones[bone].matrix_local.to_3x3()
    return Rr.inverted() @ Vector((dx, dy, dz))


def apply_pose(rig, pose):
    """pose: {bone: (ex, ey, ez)} plus optional 'hips_loc': (dx, dy, dz) in metres."""
    for pb in rig.pose.bones:
        pb.rotation_quaternion = Quaternion()
        pb.location = Vector()
    for bn, v in pose.items():
        if bn == "hips_loc":
            rig.pose.bones["hips"].location = loc_local(rig, "hips", *v)
        elif bn in rig.pose.bones:
            rig.pose.bones[bn].rotation_quaternion = rot_local(rig, bn, *v)


def key_all(rig, frame):
    for pb in rig.pose.bones:
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        if pb.name == "hips":
            pb.keyframe_insert("location", frame=frame)


def blend(a, b, t):
    """Blend two pose dicts (missing entries = rest)."""
    out = {}
    for k in set(a) | set(b):
        va = a.get(k, (0, 0, 0))
        vb = b.get(k, (0, 0, 0))
        out[k] = tuple(x + (y - x) * t for x, y in zip(va, vb))
    return out


def add(a, b):
    out = dict(a)
    for k, v in b.items():
        va = out.get(k, (0, 0, 0))
        out[k] = tuple(x + y for x, y in zip(va, v))
    return out
