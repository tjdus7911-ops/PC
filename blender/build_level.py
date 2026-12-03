"""Assemble the full 심야 PC방 level from structure + asset library.

Run:  python3 blender/build_level.py
Out:  blender/source/pcbang_level.blend
      game/assets/level/pcbang_level.gltf (+ .bin, shared textures)
      game/assets/level/level_markers.json

Coordinates (Blender): metres, X east, Y north, Z up.
Basement footprint x 0..18, y 0..16, floor z 0, ceiling 2.6.
Street level z 3.4 (south, y < -5.6).
"""
import json, math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "lib")]
import bpy, bmesh
from mathutils import Vector, Matrix
import bl
from bl import box, mat, M, collider, empty, plane, cyl, tube_path, sign_mat

R = random.Random(2016)
H = 2.6            # ceiling height
STREET = 3.4       # street level
WT = 0.15          # interior wall thickness
ET = 0.30          # exterior wall thickness

# ------------------------------------------------------------------ key lines
Y_FRONT = 3.4      # counter/kitchen/vestibule north line = hall south edge
Y_HALL_N = 12.05   # hall north face (corridor wall south face)
Y_COR0, Y_COR1 = 12.2, 13.6     # corridor clear (1.4 m)
Y_ROOM0 = 13.75    # back rooms south face
Y_TOILET_N = 18.0  # v0.13.12 화장실만 북쪽으로 2m 더 깊다 (칸 앞이 너무 좁았음)
X_VEST = 4.4       # vestibule east wall centre
X_KIT = 12.4       # kitchen west wall centre
ROOMS_X = [0.0, 5.4, 9.4, 13.8, 18.0]   # toilet | electrical | storage | hidden exit
SEAT_W = 1.2
BLOCK_A_X0, BLOCK_B_X0 = 1.95, 10.05
ROW_DESK_FRONT = {1: 11.35, 2: 9.2, 3: 7.05, 4: 4.9}   # desk front edge (south) per row; desk depth 0.7, pitch 2.15
OCCUPIED = {8: 4, 12: 1, 15: 2, 19: 3, 23: 1, 5: 2, 33: 4}       # seat -> game screen variant (Day 1 customers)


class Level:
    def __init__(self):
        bl.reset()
        self.m = M()
        self.c_struct = bl.collection("STRUCTURE")
        self.c_props = bl.collection("PROPS")
        self.c_col = bl.collection("COLLISION")
        self.c_mark = bl.collection("MARKERS")
        self.c_light = bl.collection("RENDER_LIGHTS")
        self.lib = {}
        self.lib_cols = {}
        self.count = {}
        self.markers = {"guide": [], "guide_info": {}, "lights": [], "seats": [], "spawn": None, "zones": []}
        self.struct_objs = []

    # ------------------------------------------------------------ library
    def load_library(self):
        path = os.path.join(HERE, "source", "assets_library.blend")
        with bpy.data.libraries.load(path, link=False) as (src, dst):
            dst.objects = list(src.objects)
        for o in dst.objects:
            if o is None:
                continue
            if o.name.endswith("-colonly"):
                continue
            if o.get("asset"):
                self.lib[o["asset"]] = o
                o.name = "TEMPLATE_" + o["asset"]   # free the plain name for placed instances
        for o in dst.objects:
            if o and o.name.endswith("-colonly") and o.parent and o.parent.get("asset"):
                self.lib_cols.setdefault(o.parent["asset"], []).append(o)

    def place(self, asset, loc, rz=0.0, coll=True, name=None, scale=1.0, rx=0.0, ry=0.0):
        t = self.lib[asset]
        n = self.count.get(asset, 0) + 1
        self.count[asset] = n
        ob = t.copy()   # shares mesh data -> instanced in glTF/Godot
        ob.name = name or f"{asset}_{n:02d}"
        for k in list(ob.keys()):
            pass
        self.c_props.objects.link(ob)
        ob.parent = None
        ob.location = loc
        ob.rotation_euler = (rx, ry, rz)
        ob.scale = (scale, scale, scale)
        if coll:
            for i, c in enumerate(self.lib_cols.get(asset, [])):
                cc = c.copy()
                cc.name = f"{ob.name}_c{i}-colonly"
                self.c_col.objects.link(cc)
                cc.parent = ob
                cc.matrix_parent_inverse = Matrix.Identity(4)
                cc.location = c.location
                cc.rotation_euler = c.rotation_euler
        return ob

    # ------------------------------------------------------------ structure
    def slab(self, name, x0, y0, x1, y1, z0, z1, m_, col=True):
        ob = box(name, (x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), m_, coll=self.c_struct)
        self.struct_objs.append(ob)
        if col:
            collider(name, (x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), self.c_col)
        return ob

    def wall_x(self, name, y, x0, x1, m_neg, m_pos=None, t=WT, z0=0.0, z1=H, openings=(), col=True):
        """Wall along X centred on y. m_neg faces -Y, m_pos faces +Y. openings: (a, b, top)."""
        m_pos = m_pos or m_neg
        cuts = sorted(openings)
        segs, cur = [], x0
        for a, b, top in cuts:
            if a > cur:
                segs.append((cur, a, z0, z1))
            if top < z1:
                segs.append((a, b, top, z1))
            cur = b
        if cur < x1:
            segs.append((cur, x1, z0, z1))
        for i, (a, b, za, zb) in enumerate(segs):
            if b - a < 1e-3:
                continue
            self.slab(f"{name}_{i}n", a, y - t / 2, b, y, za, zb, m_neg, col=False)
            self.slab(f"{name}_{i}p", a, y, b, y + t / 2, za, zb, m_pos, col=False)
            if col:
                collider(f"{name}_{i}", (b - a, t, zb - za), ((a + b) / 2, y, (za + zb) / 2), self.c_col)

    def wall_y(self, name, x, y0, y1, m_neg, m_pos=None, t=WT, z0=0.0, z1=H, openings=(), col=True):
        """Wall along Y centred on x. m_neg faces -X, m_pos faces +X."""
        m_pos = m_pos or m_neg
        segs, cur = [], y0
        for a, b, top in sorted(openings):
            if a > cur:
                segs.append((cur, a, z0, z1))
            if top < z1:
                segs.append((a, b, top, z1))
            cur = b
        if cur < y1:
            segs.append((cur, y1, z0, z1))
        for i, (a, b, za, zb) in enumerate(segs):
            if b - a < 1e-3:
                continue
            self.slab(f"{name}_{i}n", x - t / 2, a, x, b, za, zb, m_neg, col=False)
            self.slab(f"{name}_{i}p", x, a, x + t / 2, b, za, zb, m_pos, col=False)
            if col:
                collider(f"{name}_{i}", (t, b - a, zb - za), (x, (a + b) / 2, (za + zb) / 2), self.c_col)

    def skirting(self, x0, y0, x1, y1, side):
        """Dark vinyl skirting board along a wall face. side: 'n','s','e','w' = which face of the room."""
        m = self.m["pblack"]
        if side in "ns":
            y = y0
            ob = box("skirt", (x1 - x0, 0.012, 0.08), ((x0 + x1) / 2, y, 0.0), m, origin="bottom", coll=self.c_struct)
        else:
            x = x0
            ob = box("skirt", (0.012, y1 - y0, 0.08), (x, (y0 + y1) / 2, 0.0), m, origin="bottom", coll=self.c_struct)
        self.struct_objs.append(ob)

    def build_structure(self):
        m = self.m
        # ---------------- floors
        self.slab("floor_hall", 0, Y_FRONT, 18, Y_HALL_N, -0.2, 0, m["floor"])
        self.slab("floor_counter", X_VEST, 0, X_KIT, Y_FRONT, -0.2, 0, m["floor"])
        self.slab("floor_vestibule", 0, 0, X_VEST, Y_FRONT, -0.2, 0, m["granite"])
        self.slab("floor_kitchen", X_KIT, 0, 18, Y_FRONT, -0.2, 0, m["tile_f"])
        self.slab("floor_corridor", 0, Y_HALL_N, 18, Y_ROOM0, -0.2, 0, m["concrete"])
        self.slab("floor_toilet", 0, Y_ROOM0, ROOMS_X[1], Y_TOILET_N, -0.2, 0, m["tile_f"])
        self.slab("floor_back", ROOMS_X[1], Y_ROOM0, 18, 16, -0.2, 0, m["concrete"])
        # ---------------- ceilings (tiles in public areas, concrete in back rooms)
        self.slab("ceil_main", 0, 0, 18, Y_HALL_N, H, H + 0.2, m["ceiling"], col=False)
        self.slab("ceil_corr", 0, Y_HALL_N, 18, Y_ROOM0, H, H + 0.2, m["ceiling"], col=False)
        self.slab("ceil_toilet", 0, Y_ROOM0, ROOMS_X[1], Y_TOILET_N, H, H + 0.2, m["ceiling"], col=False)
        self.slab("ceil_back", ROOMS_X[1], Y_ROOM0, 18, 16, H, H + 0.2, m["concrete"], col=False)
        # ---------------- exterior walls
        self.wall_y("ext_w", -ET / 2, 0, Y_TOILET_N, m["concrete"], m["brick"], t=ET)
        self.wall_y("ext_e", 18 + ET / 2, 0, 16, m["wall"], m["concrete"], t=ET)
        self.wall_x("ext_n_toilet", Y_TOILET_N + ET / 2, -ET, ROOMS_X[1] + WT / 2, m["tile_w"], m["concrete"], t=ET)
        self.wall_x("ext_n_back", 16 + ET / 2, ROOMS_X[1], 18 + ET, m["concrete"], m["concrete"], t=ET)
        self.wall_x("ext_s", -ET / 2, -ET, 18 + ET, m["concrete"], m["wall"], t=ET, openings=[(0.6, 2.4, H)])
        # ---------------- vestibule
        self.wall_y("vest_e", X_VEST, 0, Y_FRONT, m["wall"], m["wall"], openings=[(1.1, 2.15, 2.15)])
        self.wall_x("vest_n", Y_FRONT, 0, X_VEST + WT / 2, m["wall"], m["brick"])
        # ---------------- kitchen
        self.wall_y("kit_w", X_KIT, 0, Y_FRONT + WT / 2, m["wall"], m["tile_k"], openings=[(0.35, 1.3, 2.1)])
        self.wall_x("kit_n", Y_FRONT, X_KIT, 18, m["tile_k"], m["wall"])
        # ---------------- hall north / smoking room glass wall / corridor
        cy = (Y_HALL_N + Y_COR0) / 2
        self.wall_x("cor_s", cy, X_VEST, 18, m["wall"], m["corridor"], openings=[(8.45, 9.55, 2.15)])
        # smoking room: low wall + glass to the hall, door
        self.wall_x("smk_s_low", cy, 0, X_VEST, m["wall"], m["wall"], z1=0.9, openings=[(0.45, 1.35, 0.9)])
        g = self.slab("smk_glass_a", 1.35, cy - 0.01, X_VEST, cy + 0.01, 0.9, 2.3, m["glass_frost"], col=False)
        collider("smk_glass_a", (X_VEST - 1.35, 0.06, 1.4), ((1.35 + X_VEST) / 2, cy, 1.6), self.c_col)
        self.slab("smk_glass_b", 0.0, cy - 0.01, 0.45, cy + 0.01, 0.9, 2.3, m["glass_frost"])
        self.slab("smk_header", 0, cy - WT / 2, X_VEST, cy + WT / 2, 2.3, H, m["wall"], col=False)
        for x in (0.45, 1.35, X_VEST - 0.03):
            self.slab(f"smk_mullion_{x}", x - 0.025, cy - 0.03, x + 0.025, cy + 0.03, 0.0, 2.3, m["mdark"])
        self.slab("smk_transom", 1.35, cy - 0.03, X_VEST, cy + 0.03, 0.88, 0.92, m["mdark"], col=False)
        self.wall_y("smk_e", X_VEST, Y_COR0 - WT / 2, Y_ROOM0, m["wall"], m["corridor"])
        # rooms wall (toilet / electrical / storage / hidden exit)
        ry = (Y_COR1 + Y_ROOM0) / 2
        self.wall_x("rooms_s", ry, 0, 18, m["corridor"], m["tile_w"],
                    openings=[(4.55, 5.3, 2.05), (6.0, 6.9, 2.05), (10.3, 11.2, 2.05)])
        self.wall_y("room_div1", ROOMS_X[1], Y_ROOM0 - WT / 2, Y_TOILET_N, m["tile_w"], m["concrete"])
        self.wall_y("room_div2", ROOMS_X[2], Y_ROOM0 - WT / 2, 16, m["concrete"], m["concrete"])
        # gap to the sealed emergency-exit room, hidden behind the storage steel shelf (DAY 5)
        self.wall_y("room_div3", ROOMS_X[3], Y_ROOM0 - WT / 2, 16, m["concrete"], m["concrete"], openings=[(14.38, 15.22, 1.95)])
        self.wall_y("cor_e_cap", 18 - 0.02, Y_COR0, Y_COR1, m["corridor"], m["corridor"], t=0.04, col=False)
        # skirting boards (hall)
        self.skirting(0.01, Y_FRONT, 0.01, Y_HALL_N, "w")
        self.skirting(17.99, Y_FRONT, 17.99, Y_HALL_N, "e")
        # ---------------- hall columns (structural, plan's grey squares in the centre aisle)
        for (x, y) in [(9.0, 10.75), (9.0, 6.4)]:
            self.place("column", (x, y, 0), 0)
        # extra column beside seat 27 that blocks the counter's view
        self.place("column", (12.45, ROW_DESK_FRONT[3] - 0.95, 0), 0, name="column_27")
        # ---------------- stairwell (street -> basement)
        sx0, sx1 = 0.6, 2.4
        self.wall_y("stair_w", sx0 - ET / 2, -5.6, 0, m["concrete"], m["wall"], t=ET, z1=STREET + 2.9)
        self.wall_y("stair_e", sx1 + ET / 2, -5.6, 0, m["wall"], m["concrete"], t=ET, z1=STREET + 2.9)
        self.slab("stair_top_landing", sx0, -5.6, sx1, -4.6, STREET - 0.2, STREET, m["granite"])
        self.slab("stair_bottom", sx0, -0.4, sx1, 0.0, -0.2, 0.0, m["granite"])
        self.slab("stair_ceiling", sx0 - ET, -5.6, sx1 + ET, 0, STREET + 2.6, STREET + 2.9, m["concrete"], col=False)
        self.slab("stair_end_header", sx0 - ET, -ET, sx1 + ET, 0.0, H, STREET + 2.9, m["wall"], col=False)  # closes the void above the basement ceiling
        n = 16
        run = 4.2 / n
        rise = STREET / n
        for i in range(n):
            y0 = -4.6 + i * run
            top = STREET - (i + 1) * rise
            st = self.slab(f"step_{i:02d}", sx0, y0, sx1, y0 + run, max(-0.2, top - 0.5), top, m["granite"], col=False)
            nos = box("nosing", (sx1 - sx0, 0.03, 0.012), ((sx0 + sx1) / 2, y0 + 0.015, top), m["rubber"], coll=self.c_struct)
            self.struct_objs.append(nos)
        # smooth ramp collider along the nosings
        L = math.hypot(4.2, STREET)
        ang = math.atan2(STREET, 4.2)
        ramp = collider("stair_ramp", (sx1 - sx0, L, 0.1), ((sx0 + sx1) / 2, -2.5, STREET / 2 - 0.05), self.c_col, rot=(-ang, 0, 0))
        # handrail
        pts = [(sx1 - 0.06, -4.6 + 0.1, STREET + 0.9), (sx1 - 0.06, -0.3, 0.9)]
        self.struct_objs.append(tube_path("handrail", pts, 0.022, m["mdark"]))
        bl.link(self.struct_objs[-1], self.c_struct)
        # ---------------- street
        self.slab("street", -12, -16, 24, -6.8, STREET - 0.3, STREET - 0.12, m["asphalt"])
        self.slab("sidewalk", -12, -6.8, 24, -5.6, STREET - 0.3, STREET, m["facade"])
        self.slab("curb", -12, -6.85, 24, -6.75, STREET - 0.3, STREET - 0.02, m["concrete"], col=False)
        # facade (building above the basement) with the stair entrance opening
        self.wall_x("facade", -5.6 - 0.2, -12, 24, m["facade"], m["concrete"], t=0.4, z0=STREET, z1=STREET + 7.0,
                    openings=[(sx0, sx1, STREET + 2.4)])
        self.wall_x("opp_facade", -16.2, -12, 24, m["concrete"], m["facade"], t=0.4, z0=STREET - 0.3, z1=STREET + 8.0)
        self.slab("street_end_w", -12.4, -16, -12, -5.6, STREET - 0.3, STREET + 8, m["facade"])
        self.slab("street_end_e", 24, -16, 24.4, -5.6, STREET - 0.3, STREET + 8, m["facade"])
        self.slab("entrance_canopy", sx0 - 0.3, -6.3, sx1 + 0.3, -5.6, STREET + 2.55, STREET + 2.65, m["mdark"], col=False)

    # ------------------------------------------------------------ seats
    def seat_xy(self, num):
        row = (num - 1) // 10 + 1
        k = (num - 1) % 10
        x0 = BLOCK_A_X0 if k < 5 else BLOCK_B_X0
        cx = x0 + (k % 5) * SEAT_W + SEAT_W / 2
        front = ROW_DESK_FRONT[row]
        return row, cx, front

    def seat_plate_mesh(self, num, loc, rz):
        """Seat number plate with UVs pointing at its atlas cell (8 x 5 grid)."""
        sm = mat("seat_numbers", image="signs/seat_numbers.png", rough=0.5)
        i = num - 1
        u0, v1 = (i % 8) / 8, 1 - (i // 8) / 5
        u1, v0 = u0 + 1 / 8, v1 - 1 / 5
        ob = box(f"seat_plate_{num:02d}", (0.16, 0.012, 0.08), loc, sm, coll=self.c_props, rot=(0, 0, rz))
        bl.decal_uv(ob, (u0 + 0.004, v0 + 0.006, u1 - 0.004, v1 - 0.006))
        # back side mirrored
        me = ob.data
        for p in me.polygons:
            if p.normal.y > 0.5:
                for li in p.loop_indices:
                    pass
        return ob

    def build_seats(self):
        for num in range(1, 41):
            row, cx, front = self.seat_xy(num)
            dy = front + 0.35          # desk centre
            self.place("pc_desk", (cx, dy, 0), 0, name=f"desk_{num:02d}")
            ch_y = front - 0.32
            chair = self.place("pc_chair", (cx + R.uniform(-0.06, 0.06), ch_y + R.uniform(-0.05, 0.08), 0),
                               math.pi + R.uniform(-0.25, 0.25), name=f"chair_{num:02d}")
            mon = "monitor_off" if num == 27 else (f"monitor_game{OCCUPIED[num]}" if num in OCCUPIED else "monitor_login")
            self.place(mon, (cx, front + 0.48, 0.74), 0, name=f"monitor_{num:02d}")
            self.place("keyboard", (cx - 0.03, front + 0.17, 0.74), R.uniform(-0.05, 0.05), coll=False, name=f"keyboard_{num:02d}")
            self.place("mousepad", (cx + 0.33, front + 0.2, 0.74), R.uniform(-0.1, 0.1), coll=False, name=f"mousepad_{num:02d}")
            self.place("mouse", (cx + 0.33 + R.uniform(-0.03, 0.03), front + 0.2, 0.743), R.uniform(-0.3, 0.3), coll=False, name=f"mouse_{num:02d}")
            self.place("headset", (cx - 0.44, front + 0.535, 0.74), R.uniform(-0.15, 0.15), coll=False, name=f"headset_{num:02d}")   # back-left corner: room for food
            self.place("pc_tower", (cx + 0.38, front + 0.32, 0), math.pi * 0, name=f"pc_{num:02d}")
            self.place("multitap", (cx - 0.2, front + 0.55, 0), 0, coll=False, name=f"multitap_{num:02d}")
            # partitions: front panel (behind monitor) and side panels at seat boundaries
            back = front + 0.65
            if num == 37 or num == 36 or num == 38:
                self.place("partition_tall", (cx, back + 0.04, 0), 0, name=f"partition_front_{num:02d}")
            else:
                self.place("partition_front", (cx, back - 0.02, 0.74), 0, name=f"partition_front_{num:02d}")
            k = (num - 1) % 10
            if k % 5 != 0:
                if num == 27:
                    self.place("partition_tall", (cx - SEAT_W / 2, front - 0.25, 0), math.pi / 2, name="partition_27_w")
                else:
                    self.place("partition_side", (cx - SEAT_W / 2, front + 0.32, 0.74), 0, name=f"partition_side_{num:02d}")
            self.seat_plate_mesh(num, (cx - 0.38, back - 0.02, 1.33), 0)
            # NPC sit/stand points and guide target
            sp = empty(f"SEAT_{num:02d}", (cx, ch_y, 0.47), self.c_mark)
            sp.rotation_euler = (0, 0, 0)
            sp["seat"] = num
            gt = empty(f"GT_seat_{num:02d}", (cx, ch_y - 0.55, 0.0), self.c_mark)
            gt["label"] = f"{num:02d}번 좌석"
            gt["kind"] = "destination"
            gt["focus_height"] = 1.2
            self.markers["guide_info"][gt.name] = dict(label=gt["label"], kind="destination", focus_height=1.2)
            self.markers["seats"].append(dict(num=num, chair=[cx, ch_y], desk=[cx, dy], row=row))
            self.markers["guide"].append(gt.name)

    # ------------------------------------------------------------ rooms dressing
    def dress(self):
        m = self.m
        P = self.place
        # ---------------- hall extras
        P("stand_aircon", (0.42, 6.2, 0), -math.pi / 2)
        P("stand_aircon", (17.58, 9.0, 0), math.pi / 2)
        P("wall_ac_indoor", (17.84, 5.2, 2.05), math.pi / 2, coll=False)
        for i, (x, y) in enumerate([(0.3, 3.75), (17.7, 3.75), (8.3, 11.8), (17.7, 11.75)]):
            P("trash_can", (x, y, 0), R.uniform(0, 6))
        for i in range(10):
            x, y = R.choice([(R.uniform(0.3, 1.7), R.uniform(4, 11)), (R.uniform(16.3, 17.7), R.uniform(4, 11)), (R.uniform(8.1, 8.4), R.uniform(4, 11))])
            P(R.choice(["floor_can", "tissue_crumpled", "tissue_crumpled"]), (x, y, 0), R.uniform(0, 6), coll=False)
        # posters on the brick west wall and east wall
        for i, y in enumerate([4.6, 6.0, 7.4, 8.8, 10.2]):
            pm = sign_mat(f"poster_{i % 6 + 1:02d}", f"signs/poster_{i % 6 + 1:02d}.png", rough=0.5)
            pl = plane(f"poster_w{i}", 0.5, 0.7, (0.02, y, 1.55), pm, rot=(math.pi / 2, 0, math.pi / 2), coll=self.c_props)
        for i, y in enumerate([4.4, 7.0, 10.4]):
            pm = sign_mat(f"poster_{(i + 3) % 6 + 1:02d}", f"signs/poster_{(i + 3) % 6 + 1:02d}.png", rough=0.5)
            plane(f"poster_e{i}", 0.5, 0.7, (17.98, y, 1.55), pm, rot=(math.pi / 2, 0, -math.pi / 2), coll=self.c_props)
        plane("no_smoking_hall", 0.22, 0.22, (17.98, 8.2, 1.7), sign_mat("no_smoking", "signs/no_smoking.png"), rot=(math.pi / 2, 0, -math.pi / 2), coll=self.c_props)
        # ceiling: fluorescent fixtures + vents, recorded as LIGHT markers
        li = 0
        for y in (4.7, 6.7, 8.7, 10.7):
            for x in (1.2, 4.2, 7.2, 10.8, 13.8, 16.8):
                self.light_fixture((x, y), "hall")
        for (x, y) in [(3.0, 5.7), (15.0, 9.7), (9.0, 8.2)]:
            P("ceiling_vent", (x, y, H), 0, coll=False)
        # ---------------- vestibule (bottom of stairs)
        P("door_leaf_entrance", (X_VEST + 0.06, 1.12, 0), math.radians(-82), name="door_entrance")
        self.light_fixture((2.2, 1.8), "vestibule", rot=math.pi / 2)
        for nm, (x, y, z), rz, w, h in [("rates", (0.02, 2.0, 1.45), math.pi / 2, 0.42, 0.59),
                                        ("recruit", (0.02, 2.75, 1.45), math.pi / 2, 0.35, 0.49),
                                        ("no_smoking", (X_VEST - 0.08, 2.6, 1.6), -math.pi / 2, 0.22, 0.22),
                                        ("shop_name", (2.2, Y_FRONT - 0.08, 2.15), 0.0, 1.2, 0.3)]:
            plane(f"sign_{nm}_vest", w, h, (x, y, z), sign_mat(nm, f"signs/{nm}.png"), rot=(math.pi / 2, 0, rz), coll=self.c_props)
        pm = sign_mat("poster_05", "signs/poster_05.png")
        plane("poster_vest", 0.5, 0.7, (1.2, Y_FRONT - 0.08, 1.5), pm, rot=(math.pi / 2, 0, 0.0), coll=self.c_props)
        P("exit_sign", (X_VEST - 0.09, 1.62, 2.25), -math.pi / 2, coll=False)
        P("trash_can", (3.9, 0.4, 0), 0.3)
        # ---------------- counter
        P("counter_desk", (9.7, 2.8, 0), 0)
        P("admin_monitor", (9.6, 2.69, 0.795), -0.08)   # counter work surface: y 2.50–2.82, z 0.795
        P("cctv_monitor", (8.75, 2.75, 0.795), 0.35)
        P("keyboard", (9.6, 2.58, 0.795), 0, coll=False, name="counter_keyboard")
        P("mouse", (9.96, 2.585, 0.795), 0, coll=False, name="counter_mouse")
        P("desk_phone", (8.2, 2.64, 0.795), 0.3)
        P("receipt_printer", (10.5, 2.65, 0.795), 0)
        P("calculator", (10.85, 2.62, 0.795), -0.2, coll=False)
        nb = P("work_notebook", (10.14, 2.655, 0.795), -0.25, coll=False, name="work_notebook")
        P("ballpen", (10.32, 2.56, 0.795), 1.2, coll=False)
        P("money_tray", (11.4, 2.62, 0.795), 0, coll=False)
        # spare equipment on the under-shelf
        P("mouse", (8.6, 2.75, 0.34), 0.4, coll=False, name="spare_mouse")
        P("keyboard", (9.4, 2.75, 0.34), 0, coll=False, name="spare_keyboard")
        P("headset", (10.6, 2.75, 0.34), 0.2, coll=False, name="spare_headset")
        P("drawer_unit", (7.0, 2.2, 0), math.pi / 2)
        P("broken_parts_box", (11.55, 2.75, 0.34), 0, coll=False, name="broken_parts_box")
        P("cleaning_rag", (11.75, 2.61, 0.795), 0.2, coll=False, name="cleaning_rag_01")
        P("cleaning_rag", (11.75, 2.61, 0.812), -0.1, coll=False, name="cleaning_rag_02")
        P("menu_board", (9.7, 3.22, 1.98), math.pi, coll=False, scale=0.85)
        P("drink_fridge", (7.5, 0.38, 0), math.pi)
        P("drink_fridge", (8.2, 0.38, 0), math.pi, name="drink_fridge_b")
        P("snack_rack", (9.5, 0.3, 0), math.pi)
        P("wall_clock", (11.0, 0.03, 1.95), math.pi, coll=False)
        P("wall_calendar", (11.7, 0.02, 1.3), math.pi, coll=False)
        plane("work_rules", 0.36, 0.5, (10.4, 0.02, 1.45), sign_mat("work_rules", "signs/work_rules.png"), rot=(math.pi / 2, 0, math.pi), coll=self.c_props)
        P("trash_can", (12.0, 0.4, 0), 0)
        for x in (8.0, 11.0):
            self.light_fixture((x, 1.6), "counter", rot=math.pi / 2)
        # ---------------- kitchen
        kx0, kx1 = X_KIT + WT / 2, 18.0
        ky1 = Y_FRONT - WT / 2
        # north counters: sink | cooker base | induction base
        P("sink_unit", (13.85, ky1 - 0.3, 0), 0)      # clear of the fridge in the corner
        self.base_counter((15.1, ky1 - 0.3), 1.3)
        P("ramen_cooker", (15.1, ky1 - 0.26, 0.86), 0)
        self.base_counter((16.4, ky1 - 0.3), 1.3)
        P("induction", (16.15, ky1 - 0.33, 0.86), 0)
        P("induction", (16.6, ky1 - 0.33, 0.86), 0, name="induction_b")
        P("exhaust_hood", (15.8, ky1 - 0.3, 2.05), 0, coll=False)
        P("cooking_manual", (13.85, ky1 - 0.005, 1.4), 0, coll=False)   # above the sink, not behind the fridge
        P("kitchen_ticket_rail", (16.9, ky1 - 0.03, 2.2), 0, coll=False)
        P("cooking_manual_all", (17.1, ky1 - 0.005, 1.05), 0, coll=False)
        P("drink_manual", (kx0 + 0.005, 1.66, 1.5), math.pi / 2, coll=False)   # sheet faces the kitchen (was turned to the wall)
        # east wall: microwave + fryer on counter, freezer
        self.base_counter((kx1 - 0.3, 2.3), 1.2, rot=True)
        P("microwave", (kx1 - 0.3, 2.6, 0.86), math.pi / 2)
        P("deep_fryer", (kx1 - 0.28, 1.95, 0.86), math.pi / 2)
        P("freezer", (kx1 - 0.37, 0.95, 0), math.pi / 2)
        # west wall: ice maker + coffee machine + fridge
        P("fridge", (kx0 + 0.37, 2.85, 0), -math.pi / 2)
        P("ice_maker", (kx0 + 0.33, 2.13, 0), -math.pi / 2)
        self.base_counter((kx0 + 0.3, 1.6), 0.55, rot=True)
        P("coffee_machine", (kx0 + 0.25, 1.72, 0.86), -math.pi / 2)
        # south wall: ingredient shelf + tray stack
        P("steel_shelf", (14.6, 0.3, 0), math.pi)
        P("steel_shelf", (15.55, 0.3, 0), math.pi, name="steel_shelf_b")
        # centre prep table
        P("prep_table", (15.2, 1.55, 0), 0)
        # cookware & ingredients (each an independent interactable)
        P("ramen_pot", (14.3, 0.25, 0.17), 0, coll=False, name="pot_01")      # bottom shelf (was overlapping the noodle packs)
        P("ramen_pot", (14.6, 0.25, 0.17), math.pi / 2, coll=False, name="pot_02")
        P("ramen_pot", (14.3, 0.25, 0.27), 0.1, coll=False, name="pot_03")
        P("frying_pan", (15.22, 0.32, 1.07), 1.6, coll=False)
        for i in range(6):
            P("ingr_ramen_pack", (14.25 + (i % 3) * 0.18, 0.28 + (i // 3) * 0.1, 0.62 + (i // 3) * 0.045), R.uniform(-0.1, 0.1), coll=False, name=f"ramen_pack_{i}")
        for i in range(4):
            P("ingr_ramen_noodle", (14.85 + (i % 2) * 0.13, 0.28, 0.17 + 0.035 * (i // 2)), 0, coll=False, name=f"noodle_{i}")
        for i in range(5):
            P("ingr_soup_packet", (14.8 + i * 0.05, 0.4, 0.62), R.uniform(-0.3, 0.3), coll=False, name=f"soup_{i}")
        for i in range(3):
            P("ingr_jjapa_pack", (14.25 + i * 0.18, 0.28, 1.07), R.uniform(-0.1, 0.1), coll=False, name=f"jjapa_pack_{i}")
            P("ingr_buldak_pack", (14.25 + i * 0.18, 0.28, 1.52), R.uniform(-0.1, 0.1), coll=False, name=f"buldak_pack_{i}")
        for i in range(3):
            P("ingr_jjapa_sauce", (14.8 + i * 0.07, 0.42, 0.17), R.uniform(-0.3, 0.3), coll=False, name=f"jjapa_sauce_{i}")
            P("ingr_buldak_sauce", (15.05 + i * 0.07, 0.42, 0.17), R.uniform(-0.3, 0.3), coll=False, name=f"buldak_sauce_{i}")
            P("ingr_tteok_sauce", (15.3 + i * 0.07, 0.42, 0.17) if False else (14.75 + i * 0.07, 0.42, 1.08), R.uniform(-0.3, 0.3), coll=False, name=f"tteok_sauce_{i}")
        P("ingr_ketchup", (15.75, 1.78, 0.86), 0, coll=False, name="ketchup_01")
        P("ingr_egg_tray", (15.55, 0.3, 0.62), 0, coll=False)
        P("ingr_cheese", (15.25, 0.35, 0.62), 0, coll=False)
        P("ingr_fries_frozen", (15.4, 0.3, 1.52), math.pi, coll=False)
        P("ingr_nugget_frozen", (15.65, 0.3, 1.52), math.pi, coll=False)
        P("ingr_coffee", (14.82, 0.3, 1.52), math.pi, coll=False)
        P("ingr_icetea_powder", (14.98, 0.3, 1.52), math.pi, coll=False)
        P("ingr_spam", (15.85, 0.3, 1.07), 0, coll=False)
        P("ingr_tteok", (15.5, 0.35, 0.17), 0, coll=False)
        P("ingr_fishcake", (15.75, 0.32, 0.17), 0, coll=False)
        P("ingr_kimchi", (14.91, 1.6, 0.88), 0, coll=False)
        P("ingr_green_onion", (15.45, 1.7, 0.86), 0, coll=False)
        P("ingr_rice", (14.72, 1.6, 0.88), 0.0, coll=False)
        P("ingr_sauce", (15.3, 1.45, 0.86), 0, coll=False)
        P("ingr_dumpling", (14.9, 1.8, 0.86), 0.5, coll=False)
        P("ingr_spam_slice", (14.65, 1.5, 0.86), 0, coll=False)
        P("ingr_hotdog_frozen", (15.25, 1.75, 0.86), 1.2, coll=False)
        P("ingr_ice_scoop", (kx0 + 0.33, 2.13, 0.88), -math.pi / 2, coll=False)
        P("ingr_soda_can", (kx0 + 0.5, 1.4, 0.86), 0, coll=False)
        for i in range(4):
            P("serving_tray", (15.63, 1.46, 0.86 + i * 0.012), R.uniform(-0.05, 0.05), coll=False, name=f"tray_{i}")
        for i in range(3):
            P("ramen_bowl", (16.55, 0.3, 0.62 + i * 0.03), 0, coll=False, name=f"bowl_{i}") if False else None
        for i in range(5):
            P("ramen_bowl", (15.9, 0.3, 0.62 + i * 0.075), 0, coll=False, name=f"bowl_{i}")   # one nested stack on the shelf end
        for i in range(3):
            P("plate", (15.63, 0.3, 1.075 + i * 0.012), 0, coll=False, name=f"plate_{i}")   # beside the pan, not on it
        for i in range(4):
            P("plastic_cup", (kx0 + 0.25 + (i % 2) * 0.1, 1.35 + (i // 2) * 0.1, 0.86), 0, coll=False, name=f"cup_{i}")
        P("ladle", (14.95, 1.3, 0.86), 0.5, coll=False)
        P("chopsticks", (14.6, 1.3, 0.86), 0.2, coll=False)
        P("trash_can", (17.6, 0.35, 0), 0)
        P("door_leaf_kitchen", (X_KIT + 0.07, 1.3, 0), math.radians(-6), name="door_kitchen")   # open into the kitchen, clear of the coffee counter
        for x in (13.8, 16.4):
            self.light_fixture((x, 1.8), "kitchen", rot=math.pi / 2)
        # ---------------- smoking room
        cy = (Y_HALL_N + Y_COR0) / 2
        P("door_leaf_glass", (0.45, cy, 0), math.radians(-100), name="door_smoking")
        P("standing_ashtray", (1.6, 13.1, 0), 0)
        P("standing_ashtray", (3.3, 13.15, 0), 0)
        P("exhaust_fan", (0.0, 12.9, 1.95), -math.pi / 2, coll=False)
        plane("sign_smk_in", 0.42, 0.13, (2.4, Y_COR1 - 0.02, 2.0), sign_mat("smoking_room", "signs/smoking_room.png"), rot=(math.pi / 2, 0, 0.0), coll=self.c_props)
        self.light_fixture((2.2, 12.9), "smoking", rot=0)
        # ---------------- corridor
        for x in (5.6, 8.4, 11.2, 14.0, 16.8):
            self.light_fixture((x, (Y_COR0 + Y_COR1) / 2), "corridor", rot=0)
        P("wire_bundle", (5.0, 13.4, 2.45), 0, coll=False)
        P("wire_bundle", (9.0, 13.4, 2.48), 0.02, coll=False)
        P("wire_bundle", (13.0, 13.4, 2.45), -0.02, coll=False)
        P("mop_bucket", (17.5, 12.6, 0), 0.4)
        P("cardboard_box", (17.55, 13.25, 0), 0.1)
        P("cardboard_box_small", (17.5, 13.25, 0.34), 0.4)
        P("exit_sign", (9.0, Y_COR0 + 0.0, 2.25), math.pi, coll=False, name="exit_sign_corridor")
        plane("staff_only_cor", 0.3, 0.15, (10.75, Y_COR1 - 0.01, 2.15), sign_mat("staff_only", "signs/staff_only.png"), rot=(math.pi / 2, 0, math.pi), coll=self.c_props)
        # ---------------- toilet
        ry = (Y_COR1 + Y_ROOM0) / 2
        P("door_leaf_toilet", (4.55, ry + 0.09, 0), math.radians(178), name="door_toilet")
        sy = Y_TOILET_N - 0.7            # stall centre line (doors face the basins, 2.4 m away)
        for i in range(3):
            sx = 0.45 + i * 0.95
            P("toilet_stall", (sx, sy, 0), 0, coll=False, name=f"toilet_stall_{i}")
            collider(f"stall_side_{i}", (0.03, 1.4, 1.85), (sx + 0.45, sy, 1.075), self.c_col)
            # door placed OPEN (into the stall); the game closes them all and opens one at a time
            P("toilet_stall_door", (sx - 0.43, sy - 0.7, 0), math.radians(100), name=f"stall_door_{i + 1}")
            P("toilet", (sx, sy + 0.45, 0), math.pi)
            P("toilet_paper_holder", (sx + 0.42, sy + 0.3, 0.7), -math.pi / 2, coll=False)
        P("wash_basin", (1.2, Y_ROOM0 + 0.22, 0), math.pi)
        P("wash_basin", (2.4, Y_ROOM0 + 0.22, 0), math.pi)
        mi = P("mirror", (1.2, Y_ROOM0 + 0.01, 1.05), math.pi, coll=False, name="mirror_01")
        P("mirror", (2.4, Y_ROOM0 + 0.01, 1.05), math.pi, coll=False, name="mirror_02")
        P("soap_dispenser", (1.8, Y_ROOM0 + 0.05, 1.05), math.pi, coll=False)
        P("hand_dryer", (3.4, Y_ROOM0 + 0.08, 1.1), math.pi, coll=False)
        P("toilet_bin", (3.4, Y_ROOM0 + 0.3, 0), 0.3)
        P("spray_bottle", (4.9, Y_TOILET_N - 0.2, 0), 0.5, coll=False)
        P("mop_bucket", (4.6, Y_TOILET_N - 0.5, 0), 1.2, name="mop_bucket_toilet")
        P("exhaust_fan", (2.0, Y_TOILET_N - 0.02, 2.1), math.pi, coll=False, name="exhaust_fan_toilet")
        plane("handwash_sign", 0.3, 0.15, (1.8, Y_ROOM0 + 0.01, 1.85), sign_mat("handwashing", "signs/handwashing.png"), rot=(math.pi / 2, 0, math.pi), coll=self.c_props)
        plane("cleaning_log", 0.2, 0.27, (5.32, 14.2, 1.4), sign_mat("cleaning_log", "signs/cleaning_log.png"), rot=(math.pi / 2, 0, -math.pi / 2), coll=self.c_props)
        self.light_fixture((2.4, 14.4), "toilet", rot=0)
        self.light_fixture((2.4, 16.5), "toilet", rot=0)
        # ---------------- electrical room
        P("door_leaf_electric", (6.0, ry, 0), math.radians(100), name="door_electric")
        P("distribution_board", (7.4, 15.88, 0.6), math.pi)
        P("distribution_board", (8.4, 15.88, 0.6), math.pi, name="distribution_board_b")
        P("wire_bundle", (5.6, 15.8, 2.3), 0, coll=False, name="wire_elec_a")
        P("wire_bundle", (7.5, 15.9, 1.6), math.pi / 2 - 0.1, coll=False, name="wire_elec_b", rx=0, ry=math.pi / 2)
        P("step_ladder", (5.65, 14.6, 0), math.pi / 2, ry=0.12)
        P("flashlight", (9.0, 14.3, 0.0), 0.6, coll=False)
        self.bulb((7.4, 14.8), "electrical")
        # ---------------- storage
        P("door_leaf_storage", (10.3, ry, 0), math.radians(100), name="door_storage")
        P("metal_shelf", (10.2, 15.7, 0), math.pi)
        P("metal_shelf", (11.6, 15.7, 0), math.pi, name="metal_shelf_b")
        P("steel_shelf", (13.4, 14.8, 0), math.pi / 2, name="steel_shelf_storage")
        for (x, z) in [(10.0, 0.12), (10.45, 0.12), (11.4, 0.62), (11.85, 1.12), (10.2, 1.62)]:
            P("cardboard_box", (x, 15.72, z), R.uniform(-0.1, 0.1))
        P("old_crt_monitor", (11.4, 15.72, 0.12), math.pi + 0.2)
        P("old_crt_monitor", (11.9, 15.72, 0.12), math.pi - 0.1, name="old_crt_monitor_b")
        P("old_pc_case", (10.2, 15.72, 0.62), math.pi)
        P("old_pc_case", (10.25, 15.72, 0.77), math.pi + 0.05, name="old_pc_case_b")
        P("old_crt_monitor", (9.75, 14.55, 0), 2.6, name="old_crt_floor")
        for (x, y) in [(12.9, 14.15), (12.4, 14.3), (13.0, 14.65)]:
            P("cardboard_box", (x, y, 0), R.uniform(-0.5, 0.5))
        P("cardboard_box_small", (12.85, 14.15, 0.34), 0.3)
        for i, ty in enumerate((14.5, 14.78, 15.06)):      # jumbo toilet rolls on the steel shelf
            P("toilet_roll", (13.4, ty, 0.62), R.uniform(0, 3), coll=False, name=f"toilet_roll_{i + 1:02d}")
        # story clues (NOT guide targets: hidden-clue policy)
        P("hard_disk", (11.45, 15.62, 1.12), 0.3, coll=False, name="CLUE_hard_disk")
        P("old_notebook", (10.6, 15.62, 1.12), -0.2, coll=False, name="CLUE_old_notebook")
        P("old_photo", (11.95, 15.6, 1.62), math.pi, coll=False, name="CLUE_old_photo")
        P("document_stack", (10.64, 15.62, 0.62), 0.1, coll=False, name="CLUE_documents")
        self.bulb((11.6, 14.8), "storage")
        # ---------------- hidden emergency exit (behind a false wall panel)
        hx0, hx1 = 15.2, 16.2
        P("door_leaf_emergency", (hx0, 15.95, 0), 0, name="door_emergency")
        self.slab("hidden_exit_panel", hx0 - 0.1, ry - WT / 2 - 0.01, hx1 + 0.1, ry + WT / 2 + 0.01, 0, 2.2, m["corridor"])
        P("exit_sign", (15.7, 15.98, 2.25), 0.0, coll=False, name="exit_sign_hidden")
        for i in range(4):
            P("cardboard_box", (14.3 + i * 0.7, 14.4 + (i % 2) * 0.6, 0), R.uniform(-0.6, 0.6), name=f"hidden_debris_{i}")
        # ---------------- street & stairwell
        P("pc_sign_lightbox", (2.9, -5.95, STREET + 2.8), 0, coll=False)
        P("a_frame_sign", (3.3, -6.5, STREET), 0.25)
        for i, x in enumerate([-8.5, 5.5, 8.6, 11.7, 15.8, 19.5]):
            P("shop_shutter", (x, -5.95, STREET), 0, coll=False, name=f"shutter_n{i}")
        for i, x in enumerate([-7.0, -3.8, 0.0, 6.0, 10.0, 14.0, 18.0]):
            P("shop_shutter", (x, -15.95, STREET - 0.12), math.pi, coll=False, name=f"shutter_s{i}")
        P("trash_can", (-0.5, -6.2, STREET), 0)
        self.street_lamp((-4.0, -7.0))
        self.street_lamp((10.0, -15.6), flip=True)
        self.light_fixture((1.5, -2.5), "stairwell", rot=math.pi / 2, z=STREET + 2.6)
        plane("poster_stair_a", 0.5, 0.7, (sx_ := 0.62, -3.0, 2.6), sign_mat("poster_02", "signs/poster_02.png"), rot=(math.pi / 2, 0, math.pi / 2), coll=self.c_props)
        plane("poster_stair_b", 0.5, 0.7, (0.62, -1.4, 1.5), sign_mat("poster_04", "signs/poster_04.png"), rot=(math.pi / 2, 0, math.pi / 2), coll=self.c_props)
        plane("rates_stair", 0.42, 0.59, (2.38, -2.2, 2.2), sign_mat("rates", "signs/rates.png"), rot=(math.pi / 2, 0, math.pi / 2), coll=self.c_props)

    # ------------------------------------------------------------ helpers
    def base_counter(self, xy, w, rot=False):
        m = self.m
        x, y = xy
        sz = (0.6, w, 0.86) if rot else (w, 0.6, 0.86)
        b = box("base_counter", sz, (x, y, 0), m["steel"], origin="bottom", coll=self.c_struct, bevel=0.004)
        self.struct_objs.append(b)
        collider("base_counter", sz, (x, y, 0.43), self.c_col)

    # Day 1 lighting: an operating but neglected PC방 — many tubes dimmed, a few dead.
    LIGHT_PATTERN = {
        "hall":      ["on", "dim", "on", "dead", "dim", "on", "dim", "on", "dim", "on", "dead", "dim",
                      "on", "dim", "dead", "on", "dim", "on", "dim", "on", "dim", "dead", "on", "dim"],
        "counter":   ["on", "on"],
        "kitchen":   ["on", "dim"],
        "corridor":  ["dim", "dead", "dim", "dim", "dead"],
        "toilet":    ["dim", "dim"],
        "smoking":   ["dim"],
        "vestibule": ["dim"],
        "stairwell": ["dim"],
    }
    ENERGY = {"on": 26.0, "dim": 9.0, "dead": 0.0}

    def light_fixture(self, xy, zone, rot=0.0, z=H):
        x, y = xy
        self._zone_i = getattr(self, "_zone_i", {})
        i = self._zone_i.get(zone, 0)
        self._zone_i[zone] = i + 1
        pat = self.LIGHT_PATTERN.get(zone, ["on"])
        state = pat[i % len(pat)]
        idx = len(self.markers['lights'])
        fx = self.place("fluorescent_light", (x, y, z), rot, coll=False, name=f"fluo_{zone}_{idx:02d}")
        if state != "on":
            tube_name = "fluorescent_tube"
            alt = mat("fluorescent_tube_" + state, color=(0.75, 0.78, 0.76) if state == "dead" else (0.9, 0.97, 0.92),
                      emission=None if state == "dead" else (0.85, 0.97, 0.9), strength=1.6, rough=0.3)
            for slot in fx.material_slots:
                if slot.material and slot.material.name == tube_name:
                    slot.link = "OBJECT"
                    slot.material = alt
        lm = empty(f"LIGHT_fluo_{zone}_{idx:02d}", (x, y, z - 0.08), self.c_mark)
        lm["light"] = "fluorescent"
        lm["zone"] = zone
        lm["state"] = state
        self.markers["lights"].append(dict(name=lm.name, pos=[x, y, z - 0.08], kind="fluorescent", zone=zone, rot=rot, state=state))
        if state == "dead":
            return
        # Cycles area light for preview renders only (not exported)
        ld = bpy.data.lights.new(lm.name + "_area", "AREA")
        ld.shape = "RECTANGLE"; ld.size = 1.15; ld.size_y = 0.25
        ld.energy = self.ENERGY[state] * (0.8 if zone in ("vestibule", "stairwell") else 1.0)
        ld.color = (0.86, 0.97, 0.92)   # aged fluorescent: slightly green-blue
        lo = bpy.data.objects.new(lm.name + "_area", ld)
        lo.location = (x, y, z - 0.09)
        lo.rotation_euler = (0, 0, rot)
        self.c_light.objects.link(lo)

    def bulb(self, xy, zone):
        x, y = xy
        m = self.m
        b = bl.sphere("bulb_" + zone, 0.04, (x, y, H - 0.35), mat("bulb_warm", color=(1, 0.85, 0.6), emission=(1, 0.8, 0.5), strength=8), 12, 8, (1, 1, 1.3), coll=self.c_props)
        c = cyl("bulb_cord_" + zone, 0.004, 0.3, (x, y, H - 0.3), m["cable"], 6, coll=self.c_props)
        lm = empty(f"LIGHT_bulb_{zone}", (x, y, H - 0.35), self.c_mark)
        lm["light"] = "bulb"; lm["zone"] = zone
        self.markers["lights"].append(dict(name=lm.name, pos=[x, y, H - 0.35], kind="bulb", zone=zone))
        ld = bpy.data.lights.new(lm.name + "_pt", "POINT"); ld.energy = 22; ld.color = (1.0, 0.78, 0.5); ld.shadow_soft_size = 0.05
        lo = bpy.data.objects.new(lm.name + "_pt", ld); lo.location = (x, y, H - 0.42); self.c_light.objects.link(lo)

    def street_lamp(self, xy, flip=False):
        x, y = xy
        m = self.m
        pole = cyl("lamp_pole", 0.07, 6.0, (x, y, STREET), m["mgrey"], 12, coll=self.c_props)
        arm = box("lamp_arm", (0.08, 1.4, 0.08), (x, y + (0.7 if flip else -0.7) * -1 + 0.0, STREET + 6.0), m["mgrey"], coll=self.c_props)
        hy = y + (0.7 if flip else -0.7) * -1 * 2
        head = box("lamp_head", (0.35, 0.6, 0.12), (x, y - 1.3 if not flip else y + 1.3, STREET + 5.95), m["mgrey"], coll=self.c_props)
        lens = box("lamp_lens", (0.3, 0.5, 0.01), (x, (y - 1.3 if not flip else y + 1.3), STREET + 5.88), mat("sodium", color=(1, .7, .4), emission=(1.0, 0.62, 0.3), strength=12), coll=self.c_props)
        ly = y - 1.3 if not flip else y + 1.3
        lm = empty(f"LIGHT_street_{len(self.markers['lights']):02d}", (x, ly, STREET + 5.8), self.c_mark)
        lm["light"] = "street"
        self.markers["lights"].append(dict(name=lm.name, pos=[x, ly, STREET + 5.8], kind="street", zone="street"))
        ld = bpy.data.lights.new(lm.name + "_spot", "SPOT"); ld.energy = 1300; ld.color = (1.0, 0.68, 0.40); ld.spot_size = math.radians(110)
        lo = bpy.data.objects.new(lm.name + "_spot", ld); lo.location = (x, ly, STREET + 5.8); self.c_light.objects.link(lo)
        collider("lamp_pole", (0.15, 0.15, 6.0), (x, y, STREET + 3.0), self.c_col)

    # ------------------------------------------------------------ markers
    def build_markers(self):
        g = self.markers["guide"]
        def gt(name, loc, label, kind="object", **kw):
            e = empty("GT_" + name, loc, self.c_mark)
            e["label"] = label; e["kind"] = kind
            for k, v in kw.items():
                e[k] = v
            g.append(e.name)
            self.markers["guide_info"][e.name] = dict(label=label, kind=kind, **kw)
        sp = empty("SPAWN_player", (1.5, -8.2, STREET), self.c_mark)
        sp.rotation_euler = (0, 0, 0)  # facing +Y (towards the stairs)
        self.markers["spawn"] = [1.5, -8.2, STREET, 0.0]
        gt("stairs_top", (1.5, -5.2, STREET), "지하 계단", "destination")
        gt("entrance_door", (X_VEST - 0.3, 1.62, 1.0), "PC방 출입문", "destination")
        gt("counter", (9.7, 1.7, 0.0), "카운터", "destination")
        gt("counter_pc", (9.6, 2.6, 1.05), "관리 PC")
        gt("work_notebook", (10.14, 2.655, 0.82), "업무수첩")
        gt("desk_phone", (8.2, 2.5, 0.85), "유선전화")
        gt("cctv", (8.75, 2.75, 1.05), "CCTV 모니터")
        gt("spare_mouse", (8.6, 2.75, 0.36), "여분 마우스")
        gt("spare_headset", (10.6, 2.75, 0.38), "여분 헤드셋")
        gt("spare_keyboard", (9.4, 2.75, 0.36), "여분 키보드")
        gt("broken_box", (11.55, 2.75, 0.45), "고장 장비 수거함")
        gt("rag", (11.75, 2.42, 0.82), "행주")
        gt("toilet_roll", (13.4, 14.78, 0.7), "점보롤 휴지")
        gt("toilet_paper", (0.87, Y_TOILET_N - 0.4, 0.85), "휴지걸이")
        gt("drink_fridge", (7.5, 0.6, 1.2), "음료 냉장고")
        gt("kitchen", (14.6, 1.6, 0.0), "주방", "destination")
        gt("cooking_manual", (13.85, Y_FRONT - 0.1, 1.7), "조리 매뉴얼")
        gt("pot_storage", (14.45, 0.3, 0.35), "냄비 보관대")
        gt("sink", (13.85, Y_FRONT - 0.5, 0.95), "싱크대")
        gt("ramen_shelf", (14.4, 0.3, 0.7), "라면 선반")
        gt("soup", (14.9, 0.4, 0.65), "라면 스프")
        gt("egg_tray", (15.55, 0.3, 0.7), "계란 보관함")
        gt("induction", (16.15, Y_FRONT - 0.45, 0.95), "인덕션")
        gt("ramen_cooker", (15.1, Y_FRONT - 0.45, 1.0), "라면 조리기")
        gt("tray", (15.63, 1.46, 0.92), "쟁반")
        gt("fridge", (12.9, 2.85, 1.2), "냉장고")
        gt("freezer", (17.6, 0.95, 1.2), "냉동고")
        gt("fryer", (17.7, 1.95, 1.1), "튀김기")
        gt("microwave", (17.7, 2.6, 1.0), "전자레인지")
        gt("coffee_machine", (12.8, 1.72, 1.1), "커피머신")
        gt("pan", (15.22, 0.3, 1.12), "프라이팬")
        gt("bowl_shelf", (15.9, 0.3, 0.75), "그릇")
        gt("plate_shelf", (15.63, 0.3, 1.12), "접시")
        gt("cup_stack", (12.85, 1.4, 0.95), "플라스틱 컵")
        gt("drink_fridge_kitchen", (7.5, 0.6, 1.2), "음료 냉장고")
        gt("noodle_shelf", (14.4, 0.3, 1.1), "라면 선반")
        gt("sauce_shelf", (14.9, 0.42, 0.25), "소스 선반")
        gt("trash_kitchen", (17.6, 0.35, 0.6), "음식물 쓰레기통")
        gt("ice_maker", (12.83, 2.13, 0.9), "제빙기")
        gt("smoking_room", (1.0, cy := (Y_HALL_N + Y_COR0) / 2 - 0.5, 0.0), "흡연실", "destination")
        gt("corridor", (9.0, 12.9, 0.0), "후면 복도", "destination")
        gt("toilet", (4.9, 13.2, 0.0), "화장실", "destination")
        gt("toilet_basin", (1.2, Y_ROOM0 + 0.3, 0.85), "세면대")
        gt("electrical_room", (6.45, 13.2, 0.0), "전기실", "destination")
        gt("distribution_board", (7.4, 15.7, 1.3), "배전반")
        gt("storage", (10.75, 13.2, 0.0), "창고", "destination")
        gt("seat27_view", (self.seat_xy(27)[1], self.seat_xy(27)[2] - 0.9, 0.0), "27번 좌석", "destination", hidden_from_guide=True)
        # zones (axis-aligned) for "player is in <room>" checks
        # zones: room id + floor surface (footstep sound set)
        self.markers["zones"] = [
            dict(id="street", surface="concrete", min=[-12, -16, 2.0], max=[24, -5.6, 12]),
            dict(id="stairs", surface="stairs", min=[0.6, -5.6, -0.5], max=[2.4, 0, 7]),
            dict(id="vestibule", surface="tile", min=[0, 0, -0.5], max=[X_VEST, Y_FRONT, H]),
            dict(id="counter", surface="vinyl", min=[X_VEST, 0, -0.5], max=[X_KIT, Y_FRONT, H]),
            dict(id="kitchen", surface="tile", min=[X_KIT, 0, -0.5], max=[18, Y_FRONT, H]),
            dict(id="hall", surface="vinyl", min=[0, Y_FRONT, -0.5], max=[18, Y_HALL_N, H]),
            dict(id="smoking_room", surface="concrete", min=[0, Y_HALL_N, -0.5], max=[X_VEST, Y_ROOM0, H]),
            dict(id="corridor", surface="concrete", min=[X_VEST, Y_HALL_N, -0.5], max=[18, Y_ROOM0, H]),
            dict(id="toilet", surface="tile", min=[0, Y_ROOM0, -0.5], max=[ROOMS_X[1], Y_TOILET_N, H]),
            dict(id="electrical_room", surface="concrete", min=[ROOMS_X[1], Y_ROOM0, -0.5], max=[ROOMS_X[2], 16, H]),
            dict(id="storage", surface="concrete", min=[ROOMS_X[2], Y_ROOM0, -0.5], max=[ROOMS_X[3], 16, H]),
            dict(id="hidden_exit", surface="concrete", min=[ROOMS_X[3], Y_ROOM0, -0.5], max=[18, 16, H]),
        ]
        # positional sound emitters for the audio system (SOUND_DESIGN.md)
        snd = self.markers["sound"] = []
        def se(sid, loc, kind):
            e = empty("SND_" + sid, loc, self.c_mark); e["sound"] = kind
            snd.append(dict(id=sid, pos=list(loc), kind=kind))
        se("fridge_drink_a", (7.5, 0.4, 0.3), "fridge_hum")
        se("fridge_drink_b", (8.2, 0.4, 0.3), "fridge_hum")
        se("fridge_kitchen", (12.9, 2.85, 0.3), "fridge_hum")
        se("freezer_kitchen", (17.6, 0.95, 0.3), "fridge_hum")
        se("wall_clock", (11.0, 0.05, 1.95), "clock_tick")
        se("desk_phone", (8.2, 2.5, 0.85), "phone")
        se("aircon_w", (0.42, 6.2, 1.2), "aircon")
        se("aircon_e", (17.58, 9.0, 1.2), "aircon")
        se("fan_smoking", (0.1, 12.9, 2.0), "exhaust_fan")
        se("fan_toilet", (2.0, Y_TOILET_N - 0.1, 2.1), "exhaust_fan")
        se("drip_toilet", (1.2, Y_ROOM0 + 0.25, 0.8), "water_drip")
        se("entrance_bell", (X_VEST, 1.6, 2.1), "door_bell")
        se("street_rain", (1.5, -7.0, STREET + 1.0), "rain")
        se("street_traffic", (6.0, -12.0, STREET + 1.0), "traffic")
        se("stair_rain", (1.5, -4.8, STREET + 0.5), "rain_muffled")
        se("distribution_board", (7.4, 15.8, 1.2), "electric_hum")
        se("kitchen_hood", (15.8, Y_FRONT - 0.4, 2.0), "hood_fan")

    # ------------------------------------------------------------ finalize
    def finalize(self):
        bpy.context.view_layer.update()
        for o in self.struct_objs:
            if o.name in bpy.data.objects:
                bl.apply_mods(o)
                bl.box_uv(o, world=True)
        for o in self.c_col.objects:
            o.hide_render = True
            o.display_type = "WIRE"
        # join structure per material into a few meshes (fewer draw calls)
        by_mat = {}
        for o in list(self.c_struct.objects):
            if o.type != "MESH":
                continue
            key = o.data.materials[0].name if o.data.materials else "none"
            zs = [(o.matrix_world @ Vector(c)).z for c in o.bound_box]
            if o.name.startswith(("ceil_", "stair_ceiling")):
                key = "ceiling_" + key
            elif min(zs) >= STREET - 0.35:
                key = "street_" + key
            elif max(zs) > H + 0.5:
                key = "tall_" + key
            by_mat.setdefault(key, []).append(o)
        joined = []
        for key, objs in by_mat.items():
            j = bl.join(f"struct_{key}", objs, self.c_struct)
            joined.append(j)
        self.struct_objs = joined

    def world(self):
        s = bpy.context.scene
        w = bpy.data.worlds.new("night"); s.world = w; w.use_nodes = True
        bg = w.node_tree.nodes["Background"]
        bg.inputs[0].default_value = (0.006, 0.008, 0.016, 1); bg.inputs[1].default_value = 1.0

    def los_check_27(self):
        """Ray test from counter eye positions to seat 27. Transparent materials let rays through."""
        dg = bpy.context.evaluated_depsgraph_get()
        s = bpy.context.scene
        _, cx, front = self.seat_xy(27)
        targets = [Vector((cx, front - 0.38, 1.0)), Vector((cx, front - 0.38, 1.2)), Vector((cx, front + 0.48, 1.0))]
        seen = total = 0
        for ex in [7.4 + i * 0.5 for i in range(10)]:
            for ey in (1.4, 1.9, 2.4):
                eye = Vector((ex, ey, 1.6))
                for t in targets:
                    total += 1
                    o = eye.copy(); d = (t - eye); dist = d.length; d.normalize()
                    blocked = False
                    travelled = 0.0
                    for _ in range(8):
                        hit, loc, nrm, idx, ob, mtx = s.ray_cast(dg, o, d, distance=dist - travelled - 0.05)
                        if not hit:
                            break
                        mt = ob.material_slots[ob.data.polygons[idx].material_index].material if ob.material_slots else None
                        alpha = mt.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value if mt and mt.node_tree else 1
                        if ob.name.startswith(("chair_27", "desk_27", "monitor_27")):
                            break
                        if alpha < 0.5:
                            travelled += (loc - o).length + 0.01
                            o = loc + d * 0.01
                            continue
                        blocked = True
                        break
                    seen += 0 if blocked else 1
        return seen, total


def main():
    L = Level()
    L.load_library()
    L.build_structure()
    L.build_seats()
    L.dress()
    L.build_markers()
    L.world()
    L.finalize()
    # hide library templates (they were appended but not linked)
    seen, total = L.los_check_27()
    L.markers["seat27_counter_visibility"] = dict(clear_rays=seen, total_rays=total)
    print(f"LOS counter->seat27: {seen}/{total} rays unobstructed")
    os.makedirs(os.path.join(HERE, "source"), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "source", "pcbang_level.blend"), compress=True)
    out_dir = os.path.join(bl.ROOT, "game", "assets", "level")
    export = [o for c in (L.c_struct, L.c_props, L.c_col, L.c_mark) for o in c.objects]
    path = bl.export_glb(os.path.join(out_dir, "pcbang_level.gltf"), export)
    json.dump(L.markers, open(os.path.join(out_dir, "level_markers.json"), "w"), ensure_ascii=False, indent=1)
    n_props = len(L.c_props.objects); n_col = len(L.c_col.objects)
    print(f"level: {len(L.struct_objs)} structure meshes, {n_props} props, {n_col} colliders, {len(L.c_mark.objects)} markers -> {path}")


if __name__ == "__main__":
    main()
