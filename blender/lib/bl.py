"""Shared Blender (bpy) helpers for the 심야 PC방 asset pipeline.

Conventions
- Units: metres, Z up (Blender). Exported glTF is Y up (Godot converts).
- Asset pivot: bottom-centre on the floor. The "front" (side facing a user)
  points to -Y. Seat rows face +Y (monitor north of the chair).
- Collision: objects whose name ends in "-colonly" become StaticBody3D
  collision shapes on Godot import and are invisible.
- Guide markers: empties named "GT_<id>" are picked up by the game's
  GuideTarget registry.
"""
import math, os
import bpy, bmesh
from mathutils import Vector, Matrix

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(ROOT, "blender", "build", "textures")


# ------------------------------------------------------------- scene
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _MATS.clear()
    s = bpy.context.scene
    s.unit_settings.system = "METRIC"
    return s


def collection(name, parent=None):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in (parent or bpy.context.scene.collection).children:
        (parent or bpy.context.scene.collection).children.link(c)
    return c


def link(obj, coll=None):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    (coll or bpy.context.scene.collection).objects.link(obj)
    return obj


# ------------------------------------------------------------- materials
_MATS = {}


def _img(path, noncolor=False):
    if not os.path.exists(path):
        return None
    im = bpy.data.images.load(path, check_existing=True)
    if noncolor:
        im.colorspace_settings.name = "Non-Color"
    return im


def mat(name, tex=None, color=(0.8, 0.8, 0.8), rough=0.6, metal=0.0, size=1.0,
        emission=None, strength=1.0, alpha=1.0, transmission=0.0, image=None, normal_strength=1.0):
    """Create/reuse a Principled material.

    tex   : texture set name under textures/surfaces (or 'food/xxx') -> albedo/rough/normal
    image : single colour image (signs, screens) relative to textures/
    size  : real-world metres covered by one texture tile (box UV density)
    """
    if name in _MATS:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    m["tex_size"] = size
    base = None
    if tex:
        folder = "surfaces" if "/" not in tex else ""
        stem = os.path.join(TEX, folder, tex)
        a = _img(stem + "_albedo.png")
        if a:
            n = nt.nodes.new("ShaderNodeTexImage"); n.image = a
            nt.links.new(n.outputs["Color"], bsdf.inputs["Base Color"]); base = n
        r = _img(stem + "_rough.png", True)
        if r:
            n = nt.nodes.new("ShaderNodeTexImage"); n.image = r
            nt.links.new(n.outputs["Color"], bsdf.inputs["Roughness"])
        nm = _img(stem + "_normal.png", True)
        if nm:
            n = nt.nodes.new("ShaderNodeTexImage"); n.image = nm
            nn = nt.nodes.new("ShaderNodeNormalMap"); nn.inputs["Strength"].default_value = normal_strength
            nt.links.new(n.outputs["Color"], nn.inputs["Color"])
            nt.links.new(nn.outputs["Normal"], bsdf.inputs["Normal"])
        mt = _img(stem + "_metal.png", True)
        if mt:
            n = nt.nodes.new("ShaderNodeTexImage"); n.image = mt
            nt.links.new(n.outputs["Color"], bsdf.inputs["Metallic"])
    if image:
        a = _img(os.path.join(TEX, image))
        if a:
            n = nt.nodes.new("ShaderNodeTexImage"); n.image = a
            nt.links.new(n.outputs["Color"], bsdf.inputs["Base Color"]); base = n
        m["decal"] = True
    if emission is not None:
        if emission == "image" and base is not None:
            nt.links.new(base.outputs["Color"], bsdf.inputs["Emission Color"])
        else:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1)
        bsdf.inputs["Emission Strength"].default_value = strength
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            m.blend_method = "BLEND"
    if transmission:
        bsdf.inputs["Transmission Weight"].default_value = transmission
    _MATS[name] = m
    return m


def M():
    """Common material palette (lazy)."""
    return dict(
        wall=mat("wallpaper_old", "wallpaper_old", size=1.6),
        floor=mat("floor_vinyl", "floor_vinyl", size=1.2),
        concrete=mat("concrete", "concrete", size=2.0),
        brick=mat("brick_painted", "brick_painted", size=1.0),
        ceiling=mat("ceiling_tile", "ceiling_tile", size=1.2),
        tile_w=mat("tile_wall_white", "tile_wall_white", size=1.2, rough=0.3),
        tile_f=mat("tile_floor_grey", "tile_floor_grey", size=1.2),
        tile_k=mat("tile_kitchen", "tile_kitchen", size=1.2),
        corridor=mat("corridor_paint", "corridor_paint", size=2.6),
        leather=mat("leather_black_worn", "leather_black_worn", size=0.6, normal_strength=0.3),
        wood=mat("wood_laminate", "wood_laminate", size=1.2),
        pblack=mat("plastic_black", "plastic_black", size=0.4),
        pbeige=mat("plastic_beige", "plastic_beige", size=0.4),
        pwhite=mat("plastic_white", "plastic_white", size=0.5),
        pgrey=mat("plastic_grey", "plastic_grey", size=0.4),
        formica=mat("formica_white", "formica_white", size=1.0),
        ceramic=mat("ceramic_white", "ceramic_white", size=0.6),
        steel=mat("stainless", "stainless", size=0.8, metal=1.0),
        mgrey=mat("metal_painted_grey", "metal_painted_grey", size=1.0),
        mdark=mat("metal_dark", "metal_dark", size=0.5, metal=1.0),
        alu=mat("aluminium", "aluminium", size=0.6, metal=1.0),
        rusty=mat("metal_rusty", "metal_rusty", size=1.0),
        fabric=mat("fabric_dark", "fabric_dark", size=0.2),
        fabric_b=mat("fabric_blue", "fabric_blue", size=0.3),
        asphalt=mat("asphalt", "asphalt", size=3.0),
        granite=mat("granite", "granite", size=0.8),
        facade=mat("facade_tile", "facade_tile", size=1.8),
        shutter=mat("shutter", "shutter", size=1.5),
        cardboard=mat("cardboard", "cardboard", size=0.6),
        paper=mat("paper_old", "paper_old", size=0.5),
        rubber=mat("rubber", "rubber", size=0.5),
        door_green=mat("door_green", "door_green", size=1.0),
        door_grey=mat("door_grey", "door_grey", size=1.0),
        door_wood=mat("door_wood", "door_wood", size=1.0),
        glass=mat("glass_clear", color=(0.75, 0.82, 0.80), rough=0.05, alpha=0.18),
        glass_frost=mat("glass_frosted", color=(0.66, 0.71, 0.70), rough=0.3, alpha=0.32),
        smoked=mat("acrylic_smoked", color=(0.10, 0.11, 0.12), rough=0.15, alpha=0.6),
        mirror=mat("mirror", color=(0.9, 0.9, 0.9), rough=0.03, metal=1.0),
        tube=mat("fluorescent_tube", color=(0.95, 0.97, 1.0), emission=(0.93, 0.97, 1.0), strength=6.0),
        led_green=mat("led_green", color=(0.1, 0.9, 0.3), emission=(0.1, 1.0, 0.3), strength=4.0),
        led_red=mat("led_red", color=(0.9, 0.1, 0.1), emission=(1.0, 0.1, 0.1), strength=4.0),
        black=mat("matte_black", color=(0.02, 0.02, 0.02), rough=0.8),
        water=mat("water", color=(0.6, 0.7, 0.72), rough=0.02, alpha=0.35),
        ice=mat("ice", color=(0.85, 0.92, 0.95), rough=0.05, alpha=0.6),
        copper=mat("copper", color=(0.72, 0.42, 0.25), rough=0.35, metal=1.0),
        cable=mat("cable_black", color=(0.015, 0.015, 0.015), rough=0.55),
        cable_grey=mat("cable_grey", color=(0.55, 0.55, 0.53), rough=0.6),
    )


def sign_mat(name, image, emissive=0.0, rough=0.6):
    return mat("sign_" + name, image=image, rough=rough,
               emission="image" if emissive else None, strength=emissive)


# ------------------------------------------------------------- geometry
def _new_obj(name, bm, mats, coll=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    for m in (mats if isinstance(mats, (list, tuple)) else [mats]):
        if m:
            me.materials.append(m)
    (coll or bpy.context.scene.collection).objects.link(ob)
    return ob


def box(name, size, loc=(0, 0, 0), mat_=None, bevel=0.0, segs=2, coll=None, rot=(0, 0, 0), origin="center"):
    """Axis box. origin='bottom' puts loc at bottom-centre."""
    sx, sy, sz = size
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((sx, sy, sz)), verts=bm.verts)
    if origin == "bottom":
        bmesh.ops.translate(bm, vec=Vector((0, 0, sz / 2)), verts=bm.verts)
    ob = _new_obj(name, bm, mat_, coll)
    ob.location = loc
    ob.rotation_euler = rot
    if bevel > 0:
        md = ob.modifiers.new("bevel", "BEVEL")
        md.width = bevel
        md.segments = segs
        md.limit_method = "ANGLE"
        md.harden_normals = False
    return ob


def cyl(name, r, h, loc=(0, 0, 0), mat_=None, verts=24, r2=None, coll=None, rot=(0, 0, 0), cap=True, bevel=0.0, origin="bottom"):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=verts,
                          radius1=r, radius2=r if r2 is None else r2, depth=h)
    if origin == "bottom":
        bmesh.ops.translate(bm, vec=Vector((0, 0, h / 2)), verts=bm.verts)
    ob = _new_obj(name, bm, mat_, coll)
    ob.location = loc
    ob.rotation_euler = rot
    if bevel > 0:
        md = ob.modifiers.new("bevel", "BEVEL"); md.width = bevel; md.segments = 2
        md.limit_method = "ANGLE"
    smooth(ob)
    for p_ in ob.data.polygons:  # flat caps (avoid dome-like shading)
        if abs(p_.normal.z) > 0.9:
            p_.use_smooth = False
    return ob


def sphere(name, r, loc=(0, 0, 0), mat_=None, seg=24, rings=12, scale=(1, 1, 1), coll=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    bmesh.ops.scale(bm, vec=Vector(scale), verts=bm.verts)
    ob = _new_obj(name, bm, mat_, coll)
    ob.location = loc
    smooth(ob)
    return ob


def torus(name, R, r, loc=(0, 0, 0), mat_=None, maj=32, mnr=10, rot=(0, 0, 0), arc=1.0, coll=None):
    """Partial torus around Z (arc fraction of full circle)."""
    bm = bmesh.new()
    verts_rings = []
    steps = max(3, int(maj * arc)) + (0 if arc >= 1 else 1)
    for i in range(steps):
        a = 2 * math.pi * arc * i / (maj * arc if arc < 1 else maj)
        a = 2 * math.pi * arc * i / (steps - (0 if arc >= 1 else 1))
        c, s = math.cos(a), math.sin(a)
        ring = []
        for j in range(mnr):
            b = 2 * math.pi * j / mnr
            x = (R + r * math.cos(b)) * c
            y = (R + r * math.cos(b)) * s
            z = r * math.sin(b)
            ring.append(bm.verts.new((x, y, z)))
        verts_rings.append(ring)
    n = len(verts_rings)
    for i in range(n if arc >= 1 else n - 1):
        a, b = verts_rings[i], verts_rings[(i + 1) % n]
        for j in range(mnr):
            bm.faces.new((a[j], a[(j + 1) % mnr], b[(j + 1) % mnr], b[j]))
    if arc < 1:
        bm.faces.new(list(reversed(verts_rings[0])))
        bm.faces.new(verts_rings[-1])
    ob = _new_obj(name, bm, mat_, coll)
    ob.location = loc
    ob.rotation_euler = rot
    smooth(ob)
    return ob


def profile_extrude(name, pts2d, depth, loc=(0, 0, 0), mat_=None, axis="Y", coll=None, bevel=0.0):
    """Extrude a 2D polygon (x,z) along Y (centered)."""
    bm = bmesh.new()
    vs0 = [bm.verts.new((x, -depth / 2, z)) for x, z in pts2d]
    vs1 = [bm.verts.new((x, depth / 2, z)) for x, z in pts2d]
    n = len(pts2d)
    bm.faces.new(vs0[::-1] if True else vs0)
    bm.faces.new(vs1)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((vs0[i], vs0[j], vs1[j], vs1[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = _new_obj(name, bm, mat_, coll)
    ob.location = loc
    if axis == "X":
        ob.rotation_euler = (0, 0, math.pi / 2)
    if bevel:
        md = ob.modifiers.new("bevel", "BEVEL"); md.width = bevel; md.segments = 2; md.limit_method = "ANGLE"
    return ob


def lathe(name, pts, loc=(0, 0, 0), mat_=None, seg=32, coll=None, close_top=False, close_bottom=True):
    """Revolve (r, z) profile around Z."""
    bm = bmesh.new()
    rings = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        rings.append([bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for r, z in pts])
    for i in range(seg):
        A, B = rings[i], rings[(i + 1) % seg]
        for j in range(len(pts) - 1):
            bm.faces.new((A[j], B[j], B[j + 1], A[j + 1]))
    if close_bottom and pts[0][0] > 0:
        bm.faces.new([rings[i][0] for i in range(seg)][::-1])
    if close_top and pts[-1][0] > 0:
        bm.faces.new([rings[i][-1] for i in range(seg)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = _new_obj(name, bm, mat_, coll)
    ob.location = loc
    smooth(ob)
    return ob


def plane(name, w, h, loc=(0, 0, 0), mat_=None, rot=(math.pi / 2, 0, 0), coll=None, uv_full=True):
    """Vertical plane facing -Y by default (w along X, h along Z), UV 0..1."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    v = [bm.verts.new((-w / 2, -h / 2, 0)), bm.verts.new((w / 2, -h / 2, 0)),
         bm.verts.new((w / 2, h / 2, 0)), bm.verts.new((-w / 2, h / 2, 0))]
    f = bm.faces.new(v)
    for lp, c in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        lp[uv].uv = c
    ob = _new_obj(name, bm, mat_, coll)
    ob.location = loc
    ob.rotation_euler = rot
    ob["keep_uv"] = True
    return ob


def tube_path(name, points, r, mat_=None, coll=None, res=6):
    """Cable/pipe along a polyline using a bevelled curve -> mesh."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 2
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(points) - 1)
    for bp, p in zip(sp.bezier_points, points):
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = "AUTO"
    cu.resolution_u = res
    ob = bpy.data.objects.new(name, cu)
    (coll or bpy.context.scene.collection).objects.link(ob)
    if mat_:
        cu.materials.append(mat_)
    return to_mesh(ob)


def to_mesh(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    new = bpy.data.objects.new(ob.name, me)
    new.matrix_world = ob.matrix_world
    for c in ob.users_collection:
        c.objects.link(new)
    bpy.data.objects.remove(ob)
    new.name = me.name = new.name.split(".")[0]
    return new


def smooth(ob, angle=40):
    for p in ob.data.polygons:
        p.use_smooth = True
    try:
        md = ob.modifiers.new("autosmooth", "NODES")
        ob.modifiers.remove(md)
    except Exception:
        pass
    ob["smooth_angle"] = angle
    return ob


def subsurf(ob, levels=1):
    md = ob.modifiers.new("subsurf", "SUBSURF")
    md.levels = md.render_levels = levels
    smooth(ob)
    return ob


def array(ob, count, offset):
    md = ob.modifiers.new("array", "ARRAY")
    md.count = count
    md.use_relative_offset = False
    md.use_constant_offset = True
    md.constant_offset_displace = offset
    return ob


def apply_mods(ob):
    if ob.type != "MESH" or not ob.modifiers:
        return ob
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev)
    old = ob.data
    ob.modifiers.clear()
    ob.data = me
    if old.users == 0:
        bpy.data.meshes.remove(old)
    return ob


# ------------------------------------------------------------- UVs
def box_uv(ob, world=False):
    """Box projection per face using each material's tex_size.
    world=True projects in world space so adjacent architecture slabs line up seamlessly."""
    if ob.type != "MESH" or ob.get("keep_uv"):
        return
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    sx, sy, sz = ob.scale
    mw = ob.matrix_world.copy() if world else None
    sizes = [(m.get("tex_size", 1.0) if m else 1.0) for m in me.materials] or [1.0]
    decals = [bool(m.get("decal")) if m else False for m in me.materials] or [False]
    vs = [v.co for v in bm.verts]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    ext = Vector((max(hi.x - lo.x, 1e-6), max(hi.y - lo.y, 1e-6), max(hi.z - lo.z, 1e-6)))
    ctr = (lo + hi) / 2
    roundish = abs(ext.x - ext.y) < 0.15 * max(ext.x, ext.y) and len(bm.faces) > 20
    for f in bm.faces:
        mi = min(f.material_index, len(sizes) - 1)
        if decals[mi]:
            n = f.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            for lp in f.loops:
                c = lp.vert.co
                if ax == 2:
                    u, v = (c.x - lo.x) / ext.x, (c.y - lo.y) / ext.y
                elif roundish:
                    u, v = (math.atan2(c.y - ctr.y, c.x - ctr.x) / math.pi + 1) % 1.0 * 2 % 1.0, (c.z - lo.z) / ext.z
                elif ax == 1:
                    u, v = ((c.x - lo.x) / ext.x if n.y < 0 else 1 - (c.x - lo.x) / ext.x), (c.z - lo.z) / ext.z
                else:
                    u, v = ((c.y - lo.y) / ext.y if n.x > 0 else 1 - (c.y - lo.y) / ext.y), (c.z - lo.z) / ext.z
                lp[uv].uv = (u, v)
            continue
        s = sizes[mi]
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for lp in f.loops:
            co = lp.vert.co
            if mw is not None:
                w = mw @ co
                x, y, z = w.x, w.y, w.z
            else:
                x, y, z = co.x * sx, co.y * sy, co.z * sz
            if ax == 0:
                u, v = (y if n.x > 0 else -y), z
            elif ax == 1:
                u, v = (-x if n.y > 0 else x), z
            else:
                u, v = x, y
            lp[uv].uv = (u / s, v / s)
    bm.to_mesh(me)
    bm.free()


def decal_uv(ob, rect=(0, 0, 1, 1), axis="Y"):
    """Map the largest face(s) facing -Y (or +Z) to a UV rect; others collapse to a corner."""
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me)
    uv = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    xs = [v.co.x for v in bm.verts]; zs = [v.co.z for v in bm.verts]; ys = [v.co.y for v in bm.verts]
    u0, v0, u1, v1 = rect
    for f in bm.faces:
        front = (f.normal.y < -0.5) if axis == "Y" else (f.normal.z > 0.5)
        for lp in f.loops:
            co = lp.vert.co
            if front:
                if axis == "Y":
                    a = (co.x - min(xs)) / max(1e-6, max(xs) - min(xs)); b = (co.z - min(zs)) / max(1e-6, max(zs) - min(zs))
                else:
                    a = (co.x - min(xs)) / max(1e-6, max(xs) - min(xs)); b = (co.y - min(ys)) / max(1e-6, max(ys) - min(ys))
                lp[uv].uv = (u0 + a * (u1 - u0), v0 + b * (v1 - v0))
            else:
                lp[uv].uv = (u0 + 0.01, v0 + 0.01)
    bm.to_mesh(me); bm.free()
    ob["keep_uv"] = True


# ------------------------------------------------------------- assembly
def join(name, objs, coll=None):
    """Apply modifiers, box-UV, and join into one object named `name`."""
    objs = [o for o in objs if o is not None]
    for o in objs:
        apply_mods(o)
        box_uv(o)
        if o.get("smooth_angle") is None:
            for p in o.data.polygons:
                p.use_smooth = False
    ctx = bpy.context
    for o in ctx.view_layer.objects:
        o.select_set(False)
    for o in objs:
        if o.name not in ctx.view_layer.objects:
            ctx.scene.collection.objects.link(o)
        o.select_set(True)
    ctx.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    ob = ctx.view_layer.objects.active
    ctx.view_layer.update()
    # bake world transform so the asset origin is the world origin (parts keep their placement)
    ob.data.transform(ob.matrix_world)
    ob.matrix_world = Matrix.Identity(4)
    ob.name = name
    ob.data.name = name
    if coll:
        link(ob, coll)
    # merge duplicate material slots
    _dedupe_slots(ob)
    return ob


def _dedupe_slots(ob):
    me = ob.data
    names = [m.name if m else None for m in me.materials]
    if len(set(names)) == len(names):
        return
    first = {}
    remap = []
    for i, n in enumerate(names):
        first.setdefault(n, i)
        remap.append(first[n])
    for p in me.polygons:
        p.material_index = remap[p.material_index]
    uniq = sorted(set(remap))
    newidx = {o: i for i, o in enumerate(uniq)}
    for p in me.polygons:
        p.material_index = newidx[p.material_index]
    mats = [me.materials[i] for i in uniq]
    me.materials.clear()
    for m in mats:
        me.materials.append(m)


_COL_N = {}


def collider(name, size, loc, coll=None, rot=(0, 0, 0)):
    # names must stay unique AND end in "-colonly" (Blender's ".001" would break Godot's suffix rule)
    base = name.replace(".", "_")
    n = _COL_N.get(base, 0)
    _COL_N[base] = n + 1
    ob = box((base if n == 0 else f"{base}_{n}") + "-colonly", size, loc, None, coll=coll, rot=rot)
    ob.display_type = "WIRE"
    ob.hide_render = True
    return ob


def empty(name, loc, coll=None, size=0.2):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = size
    e.location = loc
    (coll or bpy.context.scene.collection).objects.link(e)
    return e


def set_origin_bottom(ob):
    """Move mesh so its bounding box bottom-centre sits at the object origin."""
    me = ob.data
    xs = [v.co.x for v in me.vertices]; ys = [v.co.y for v in me.vertices]; zs = [v.co.z for v in me.vertices]
    off = Vector(((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, min(zs)))
    for v in me.vertices:
        v.co -= off
    return ob


def dims(ob):
    me = ob.data
    xs = [v.co.x for v in me.vertices]; ys = [v.co.y for v in me.vertices]; zs = [v.co.z for v in me.vertices]
    return (max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs))


def export_glb(path, objects=None, selection=True):
    """Export glTF (separate .gltf/.bin) sharing one texture folder: game/assets/textures/gltf."""
    path = os.path.splitext(path)[0] + ".gltf"
    os.makedirs(os.path.dirname(path), exist_ok=True)
    texdir = os.path.join(ROOT, "game", "assets", "textures", "gltf")
    os.makedirs(texdir, exist_ok=True)
    ctx = bpy.context
    for o in ctx.view_layer.objects:
        o.select_set(False)
    if objects:
        for o in objects:
            o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE",
                              export_texture_dir=os.path.relpath(texdir, os.path.dirname(path)),
                              use_selection=bool(objects) and selection,
                              export_apply=True, export_yup=True, export_lights=False,
                              export_cameras=False, export_extras=True, export_image_format="AUTO")
    return path
