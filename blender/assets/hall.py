"""메인 홀 에셋: PC방 의자, 책상, 모니터, 본체, 키보드, 마우스, 헤드셋, 칸막이, 조명 등."""
import math, random
import bmesh
from mathutils import Vector
from bl import *  # noqa
from bl import _new_obj
from kit import asset

R = random.Random(27)


def _chair_back(m):
    """Curved high back with headrest: bmesh grid bent in X, solidified."""
    bm = bmesh.new()
    nx, nz = 10, 14
    W, H = 0.52, 0.78
    verts = []
    for j in range(nz + 1):
        row = []
        z = H * j / nz
        # taper: wider at shoulders, narrower at headrest neck
        t = z / H
        w = W * (1.0 - 0.18 * max(0, (t - 0.72)) / 0.28 * (1 if t < 0.86 else 0.6)) * (0.92 + 0.08 * math.sin(t * math.pi))
        for i in range(nx + 1):
            x = (i / nx - 0.5) * w
            y = -(x / (W / 2)) ** 2 * 0.07  # wings forward (-Y)
            y += 0.02 * math.sin(t * math.pi * 0.9)  # lumbar
            row.append(bm.verts.new((x, y, z)))
        verts.append(row)
    for j in range(nz):
        for i in range(nx):
            bm.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]))
    ob = _new_obj("chair_back", bm, m["leather"])
    sol = ob.modifiers.new("solid", "SOLIDIFY"); sol.thickness = 0.085; sol.offset = 1
    subsurf(ob, 1)
    return ob


@asset("hall", col=[((0.62, 0.62, 0.55), (0, 0, 0.275)), ((0.55, 0.14, 0.75), (0, 0.24, 0.9))],
       interact={"name": "PC방 의자"})
def pc_chair():
    """가죽이 벗겨진 검은색 PC방 의자 (팔걸이, 5발 베이스, 캐스터)."""
    m = M()
    parts = []
    # 5-star base
    for k in range(5):
        a = k * 2 * math.pi / 5 + math.pi / 2
        leg = box("leg", (0.30, 0.05, 0.035), (math.cos(a) * 0.15, math.sin(a) * 0.15, 0.085), m["pblack"], bevel=0.008,
                  rot=(0, -0.10, a))
        parts.append(leg)
        cx, cy = math.cos(a) * 0.30, math.sin(a) * 0.30
        parts.append(cyl("caster", 0.028, 0.025, (cx, cy + 0.0125, 0.028), m["pblack"], 16, rot=(math.pi / 2, 0, a)))
        parts.append(box("caster_fork", (0.03, 0.04, 0.03), (cx, cy, 0.06), m["pgrey"], bevel=0.005))
    parts.append(cyl("hub", 0.05, 0.06, (0, 0, 0.07), m["pblack"], 20))
    parts.append(cyl("gas_lift", 0.025, 0.24, (0, 0, 0.12), m["mdark"], 16))
    parts.append(cyl("gas_cover", 0.035, 0.12, (0, 0, 0.12), m["pblack"], 16, r2=0.03))
    parts.append(box("mech", (0.22, 0.20, 0.04), (0, 0, 0.37), m["mdark"], bevel=0.006))
    # seat cushion
    seat = box("seat", (0.52, 0.50, 0.10), (0, 0, 0.43), m["leather"], origin="bottom")
    subsurf(seat, 2)
    parts.append(seat)
    parts.append(box("seat_pan", (0.48, 0.46, 0.03), (0, 0, 0.405), m["pblack"], bevel=0.01, origin="bottom"))
    # back
    back = _chair_back(m)
    back.location = (0, 0.25, 0.50)
    back.rotation_euler = (math.radians(-12), 0, 0)
    parts.append(back)
    parts.append(box("back_bracket", (0.06, 0.20, 0.03), (0, 0.17, 0.42), m["mdark"], bevel=0.005, rot=(math.radians(-20), 0, 0)))
    # armrests
    for sx in (-1, 1):
        parts.append(box("arm_post", (0.035, 0.05, 0.22), (sx * 0.27, 0.02, 0.44), m["pblack"], bevel=0.008, origin="bottom"))
        pad = box("arm_pad", (0.075, 0.28, 0.035), (sx * 0.27, 0.0, 0.66), m["pblack"], bevel=0.015, segs=3, origin="bottom")
        parts.append(pad)
    ob = join("pc_chair", parts)
    return ob


@asset("hall", col=[((1.2, 0.7, 0.04), (0, 0, 0.71)), ((1.2, 0.04, 0.7), (0, 0.33, 0.35))], interact={"name": "책상"})
def pc_desk():
    """좌석 1칸 책상 (라미네이트 상판, 철제 다리, 전면 가림판, 케이블 트레이)."""
    m = M()
    p = []
    top = box("top", (1.2, 0.70, 0.03), (0, 0, 0.71), m["wood"], bevel=0.008, origin="bottom")
    p.append(top)
    p.append(box("edge_band", (1.2, 0.012, 0.03), (0, -0.354, 0.725), m["pblack"], bevel=0.003))
    for sx in (-0.58, 0.58):
        p.append(box("side_leg", (0.03, 0.62, 0.71), (sx, 0.0, 0), m["mgrey"], bevel=0.004, origin="bottom"))
        p.append(box("foot", (0.05, 0.66, 0.03), (sx, 0.0, 0), m["mdark"], bevel=0.005, origin="bottom"))
    p.append(box("modesty", (1.14, 0.015, 0.45), (0, 0.33, 0.22), m["mgrey"], bevel=0.003, origin="bottom"))
    p.append(box("cable_tray", (0.9, 0.12, 0.06), (0, 0.27, 0.62), m["mdark"], bevel=0.003, origin="bottom"))
    p.append(cyl("grommet", 0.03, 0.032, (0.42, 0.25, 0.71), m["pblack"], 16))
    return join("pc_desk", p)


@asset("hall", col="bbox", interact={"name": "칸막이"})
def partition_side():
    """좌석 사이 칸막이: 알루미늄 프레임 + 반투명 스모크 아크릴."""
    m = M()
    p = [box("frame_l", (0.03, 0.03, 0.45), (0, -0.28, 0), m["alu"], bevel=0.004, origin="bottom"),
         box("frame_r", (0.03, 0.03, 0.45), (0, 0.28, 0), m["alu"], bevel=0.004, origin="bottom"),
         box("frame_t", (0.03, 0.59, 0.03), (0, 0, 0.44), m["alu"], bevel=0.004, origin="bottom"),
         box("panel", (0.008, 0.54, 0.40), (0, 0, 0.03), m["smoked"], origin="bottom")]
    return join("partition_side", p)


@asset("hall", col="bbox", interact={"name": "칸막이"})
def partition_front():
    """모니터 뒤 전면 칸막이 (좌석 폭 1.2m)."""
    m = M()
    p = [box("frame_b", (1.2, 0.03, 0.03), (0, 0, 0), m["alu"], bevel=0.004, origin="bottom"),
         box("frame_t", (1.2, 0.03, 0.03), (0, 0, 0.52), m["alu"], bevel=0.004, origin="bottom"),
         box("panel", (1.16, 0.008, 0.49), (0, 0, 0.03), m["smoked"], origin="bottom")]
    for x in (-0.585, 0.585):
        p.append(box("post", (0.03, 0.03, 0.55), (x, 0, 0), m["alu"], bevel=0.004, origin="bottom"))
    return join("partition_front", p)


@asset("hall", col="bbox", interact={"name": "칸막이 (높음)"})
def partition_tall():
    """27번 좌석 주변 시야 차단용 높은 칸막이 (불투명 하판 + 간유리)."""
    m = M()
    p = [box("lower", (1.2, 0.04, 0.9), (0, 0, 0), m["formica"], bevel=0.006, origin="bottom"),
         box("frame", (1.2, 0.05, 0.04), (0, 0, 0.9), m["alu"], bevel=0.004, origin="bottom"),
         box("upper", (1.16, 0.01, 0.75), (0, 0, 0.94), m["glass_frost"], origin="bottom"),
         box("frame_t", (1.2, 0.05, 0.04), (0, 0, 1.69), m["alu"], bevel=0.004, origin="bottom")]
    for x in (-0.6, 0.6):
        p.append(box("post", (0.04, 0.05, 1.73), (x, 0, 0), m["alu"], bevel=0.004, origin="bottom"))
    return join("partition_tall", p)


def _monitor(name, screen_mat, w=0.545, h=0.315, crt=False):
    m = M()
    p = []
    z0 = 0.11
    if crt:
        # old 4:3 LCD for counter CCTV (boxier, thicker bezel)
        w, h = 0.38, 0.30
    panel = box("bezel", (w + 0.03, 0.028, h + 0.035), (0, 0, z0), m["pblack"], bevel=0.008, origin="bottom")
    p.append(panel)
    scr = plane("screen", w, h, (0, -0.0145, z0 + 0.02 + h / 2), screen_mat)
    p.append(scr)
    back = box("back_housing", (w * 0.7, 0.05, h * 0.6), (0, 0.035, z0 + h * 0.18), m["pblack"], bevel=0.015, origin="bottom")
    p.append(back)
    p.append(box("neck", (0.05, 0.03, 0.16), (0, 0.06, 0.012), m["pblack"], bevel=0.006, origin="bottom",
                 rot=(math.radians(-6), 0, 0)))
    base = box("base", (0.24, 0.18, 0.014), (0, 0.04, 0), m["pblack"], bevel=0.006, segs=3, origin="bottom")
    p.append(base)
    p.append(box("led", (0.006, 0.004, 0.004), (w / 2 - 0.02, -0.015, z0 + 0.008), m["led_green"]))
    p.append(box("brand_strip", (0.06, 0.002, 0.006), (0, -0.0145, z0 + 0.008), m["pgrey"]))
    return join(name, p)


def _screen(name, img, strength=1.6):
    return mat("screen_" + name, image=f"screens/{img}.png", rough=0.15, emission="image", strength=strength)


for _k in range(1, 5):
    def _mk(k=_k):
        def f():
            return _monitor(f"monitor_game{k}", _screen(f"game{k}", f"game_{k}"))
        f.__name__ = f"monitor_game{k}"
        f.__doc__ = "24인치 LCD 모니터 (게임 화면)"
        return f
    asset("hall", col="bbox", interact={"name": "모니터"})(_mk())


@asset("hall", col="bbox", interact={"name": "모니터"})
def monitor_off():
    """꺼진 LCD 모니터."""
    return _monitor("monitor_off", mat("screen_off", image="screens/off.png", rough=0.08))


@asset("hall", col="bbox", interact={"name": "모니터"})
def monitor_login():
    """로그인 대기 화면 모니터."""
    return _monitor("monitor_login", _screen("login", "login", 1.2))


@asset("hall", col="bbox", interact={"name": "컴퓨터 본체"})
def pc_tower():
    """미들타워 본체: 전면 베젤, 전원 LED, 흡기 슬롯, 측면 패널."""
    m = M()
    p = [box("case", (0.20, 0.44, 0.43), (0, 0, 0.02), m["pblack"], bevel=0.006, origin="bottom")]
    p.append(box("front_bezel", (0.19, 0.02, 0.41), (0, -0.225, 0.03), m["pgrey"], bevel=0.01, origin="bottom"))
    for i in range(9):
        p.append(box("slot", (0.13, 0.004, 0.008), (0, -0.236, 0.08 + i * 0.022), m["black"]))
    p.append(cyl("power_btn", 0.012, 0.006, (0, -0.236, 0.38), m["led_green"] if False else m["pgrey"], 16, rot=(math.pi / 2, 0, 0)))
    p.append(box("power_led", (0.006, 0.003, 0.003), (0.03, -0.237, 0.38), mat("led_blue", color=(0.1, 0.3, 1), emission=(0.2, 0.4, 1.0), strength=6)))
    p.append(box("usb", (0.012, 0.004, 0.005), (-0.03, -0.237, 0.35), m["black"]))
    p.append(box("usb2", (0.012, 0.004, 0.005), (-0.05, -0.237, 0.35), m["black"]))
    for sx in (-0.07, 0.07):
        for sy in (-0.17, 0.17):
            p.append(cyl("foot", 0.012, 0.02, (sx, sy, 0), m["rubber"], 10))
    p.append(box("side_vent", (0.004, 0.12, 0.12), (0.101, 0.05, 0.25), m["black"]))
    return join("pc_tower", p)


@asset("hall", col="bbox", interact={"name": "키보드"})
def keyboard():
    """풀배열 키보드 (키캡 개별 형상)."""
    m = M()
    p = []
    base = box("kb_base", (0.44, 0.145, 0.022), (0, 0, 0), m["pblack"], bevel=0.006, origin="bottom")
    p.append(base)
    rows = [(14, 0.0), (14, 0.0), (13, 0.009), (12, 0.014), (11, 0.02)]
    key = 0.0175
    pitch = 0.0195
    for r, (n, off) in enumerate(rows):
        y = 0.045 - r * pitch
        for i in range(n):
            x = -0.205 + off + i * pitch + key / 2
            if x > 0.08:
                continue
            p.append(box("key", (key, key, 0.008), (x, y, 0.022), m["pgrey"] if (r == 0) else m["pblack"], bevel=0.002, origin="bottom"))
    p.append(box("space", (0.11, key, 0.008), (-0.08, 0.045 - 5 * pitch, 0.022), m["pblack"], bevel=0.002, origin="bottom"))
    for i in range(3):
        for j in range(5):
            p.append(box("numkey", (key, key, 0.008), (0.135 + i * pitch, 0.045 - j * pitch, 0.022), m["pblack"], bevel=0.002, origin="bottom"))
    for i in range(3):
        for j in range(2):
            p.append(box("navkey", (key, key, 0.008), (0.095 + i * 0.0 + (i - 1) * 0.0, 0.045 - j * pitch, 0.022), m["pblack"], bevel=0.002, origin="bottom"))
    p.append(box("ledbar", (0.03, 0.006, 0.002), (0.17, 0.066, 0.022), m["led_green"]))
    ob = join("keyboard", p)
    return ob


@asset("hall", col="bbox", interact={"name": "마우스"})
def mouse():
    """게이밍 마우스 (뒤가 높은 곡면 쉘, 좌우 버튼, 휠, 측면 그립)."""
    m = M()
    pts = []
    import bmesh as _bm
    bm = _bm.new()
    rings = []
    N, S = 16, 20
    for i in range(N + 1):
        t = i / N  # 0 front -> 1 back
        y = -0.06 + t * 0.12
        w = 0.026 + 0.008 * math.sin(t * math.pi) + 0.004 * t
        h = 0.018 + 0.02 * math.sin(min(1, t * 1.25) * math.pi * 0.62)
        ring = []
        for j in range(S):
            a = math.pi * j / (S - 1)
            ring.append(bm.verts.new((math.cos(a) * w, y, math.sin(a) * h)))
        rings.append(ring)
    for i in range(N):
        for j in range(S - 1):
            bm.faces.new((rings[i][j], rings[i + 1][j], rings[i + 1][j + 1], rings[i][j + 1]))
    bm.faces.new(rings[0]); bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    sh = _new_obj("shell", bm, m["pblack"])
    smooth(sh)
    sh.location = (0, 0, 0.003)
    base = box("sole", (0.056, 0.11, 0.004), (0, 0.002, 0), m["pgrey"], bevel=0.002, origin="bottom")
    wheel = cyl("wheel", 0.008, 0.007, (-0.0035, -0.03, 0.022), m["rubber"], 16, rot=(0, math.pi / 2, 0), origin="bottom")
    split = box("split", (0.0012, 0.05, 0.003), (0, -0.035, 0.024), m["black"])
    grips = [box("grip", (0.003, 0.05, 0.012), (sx * 0.031, 0.01, 0.012), m["rubber"], bevel=0.001) for sx in (-1, 1)]
    return join("mouse", [sh, base, wheel, split] + grips)


@asset("hall", col="bbox")
def mousepad():
    """얼룩진 천 마우스패드."""
    m = M()
    return join("mousepad", [box("pad", (0.32, 0.26, 0.003), (0, 0, 0), m["fabric"], bevel=0.001, origin="bottom")])


@asset("hall", col="bbox", interact={"name": "헤드셋"})
def headset():
    """오버이어 헤드셋 (헤드밴드, 이어컵, 쿠션, 케이블)."""
    m = M()
    p = []
    band = torus("band", 0.085, 0.009, (0, 0, 0.0), m["pblack"], 32, 8, (math.pi / 2, 0, 0), arc=0.5)
    band.scale = (1, 1, 1.15)
    p.append(band)
    for sx in (-1, 1):
        cup = cyl("cup", 0.045, 0.03, (sx * 0.085, 0, -0.04), m["pblack"], 24, rot=(0, math.pi / 2, 0), origin="center")
        p.append(cup)
        cush = torus("cushion", 0.036, 0.013, (sx * 0.068, 0, -0.04), m["fabric"], 24, 8, (0, math.pi / 2, 0))
        p.append(cush)
        p.append(box("yoke", (0.012, 0.012, 0.05), (sx * 0.088, 0, 0.0), m["alu"], bevel=0.003))
    p.append(tube_path("hs_cable", [(-0.1, 0, -0.07), (-0.11, 0.02, -0.15), (-0.06, 0.06, -0.2)], 0.0025, m["cable"]))
    ob = join("headset", p)
    set_origin_bottom(ob)
    return ob


@asset("hall", col="bbox")
def seat_plate():
    """좌석 번호판 (양면, UV는 레벨에서 번호별 지정)."""
    m = M()
    sm = mat("seat_numbers", image="signs/seat_numbers.png", rough=0.5)
    b = box("plate", (0.16, 0.012, 0.08), (0, 0, 0), m["pblack"], bevel=0.003, origin="bottom")
    return join("seat_plate", [b])


@asset("hall", col="bbox")
def multitap():
    """6구 멀티탭."""
    m = M()
    p = [box("body", (0.36, 0.06, 0.04), (0, 0, 0), m["pwhite"], bevel=0.008, origin="bottom")]
    for i in range(6):
        p.append(cyl("socket", 0.016, 0.003, (-0.14 + i * 0.05, 0, 0.04), m["pgrey"], 16))
    p.append(box("switch", (0.02, 0.025, 0.006), (0.17, 0, 0.04), m["led_red"], bevel=0.002))
    return join("multitap", p)


@asset("hall", col="bbox", interact={"name": "쓰레기통"})
def trash_can():
    """회전 뚜껑 플라스틱 쓰레기통."""
    m = M()
    body = lathe("body", [(0.0, 0), (0.15, 0), (0.17, 0.55), (0.175, 0.56)], (0, 0, 0), m["pgrey"], 28)
    lid = lathe("lid", [(0.18, 0.56), (0.18, 0.60), (0.12, 0.66), (0.0, 0.67)], (0, 0, 0), m["pgrey"], 28, close_bottom=False)
    flap = box("flap", (0.16, 0.01, 0.06), (0, -0.13, 0.62), m["pblack"], rot=(math.radians(-40), 0, 0))
    return join("trash_can", [body, lid, flap])


@asset("hall", col=None)
def fluorescent_light():
    """천장 매입형 형광등 (2등식, 반사갓, 그릴)."""
    m = M()
    p = [box("housing", (1.22, 0.32, 0.07), (0, 0, -0.07), m["pwhite"], bevel=0.006, origin="bottom")]
    p.append(box("reflector", (1.16, 0.27, 0.01), (0, 0, -0.065), m["alu"], origin="bottom"))
    for y in (-0.06, 0.06):
        p.append(cyl("tube", 0.013, 1.12, (-0.56, y, -0.04), m["tube"], 12, rot=(0, math.pi / 2, 0), origin="bottom"))
    for x in [(-0.4 + i * 0.1) for i in range(9)]:
        p.append(box("louver", (0.006, 0.27, 0.025), (x, 0, -0.07), m["alu"], origin="bottom"))
    ob = join("fluorescent_light", p)
    return ob


@asset("hall", col=None)
def ceiling_vent():
    """천장 사각 디퓨저 (먼지 낀 루버)."""
    m = M()
    p = [box("frame", (0.6, 0.6, 0.02), (0, 0, -0.02), m["pwhite"], bevel=0.004, origin="bottom")]
    for i in range(4):
        s = 0.5 - i * 0.11
        p.append(box(f"ring{i}", (s, s, 0.015), (0, 0, -0.035 - i * 0.008), m["pbeige"], bevel=0.003, origin="bottom"))
    return join("ceiling_vent", p)


@asset("hall", col="bbox", interact={"name": "스탠드 에어컨"})
def stand_aircon():
    """낡은 스탠드형 에어컨 (전면 그릴, 표시창)."""
    m = M()
    p = [box("body", (0.50, 0.33, 1.78), (0, 0, 0), m["pwhite"], bevel=0.03, segs=3, origin="bottom")]
    p.append(box("grille", (0.42, 0.01, 0.55), (0, -0.166, 1.05), m["pgrey"], bevel=0.005, origin="bottom"))
    for i in range(10):
        p.append(box("louver", (0.40, 0.03, 0.008), (0, -0.172, 1.08 + i * 0.05), m["pwhite"], rot=(math.radians(25), 0, 0)))
    p.append(box("display", (0.14, 0.006, 0.05), (0, -0.168, 0.86), m["black"]))
    p.append(box("display_num", (0.04, 0.004, 0.025), (0, -0.171, 0.865), mat("led_seg", color=(0.2, 0.9, 1), emission=(0.2, 0.9, 1.0), strength=3)))
    p.append(box("intake", (0.44, 0.01, 0.5), (0, -0.166, 0.12), m["pgrey"], origin="bottom"))
    p.append(box("base", (0.48, 0.31, 0.05), (0, 0, 0), m["pgrey"], bevel=0.008, origin="bottom"))
    return join("stand_aircon", p)


@asset("hall", col=None)
def wall_ac_indoor():
    """벽걸이 에어컨 실내기."""
    m = M()
    body = box("body", (0.9, 0.25, 0.30), (0, 0, 0), m["pwhite"], bevel=0.04, segs=4, origin="bottom")
    flap = box("flap", (0.8, 0.06, 0.01), (0, -0.12, 0.03), m["pbeige"], rot=(math.radians(30), 0, 0))
    vent = box("vent", (0.8, 0.02, 0.05), (0, -0.12, 0.01), m["black"])
    return join("wall_ac_indoor", [body, flap, vent])


@asset("hall", col="bbox")
def poster_frame():
    """게임 포스터용 얇은 판 (재질은 레벨에서 교체)."""
    m = M()
    return join("poster_frame", [box("board", (0.5, 0.004, 0.7), (0, 0, 0), m["paper"], origin="bottom")])


@asset("hall", col="bbox", interact={"name": "음료 캔"})
def floor_can():
    """바닥에 떨어진 찌그러진 음료 캔."""
    m = M()
    cm = mat("pkg_can_cola", image="food/can_cola.png", rough=0.3, metal=0.6)
    c = cyl("can", 0.033, 0.122, (0, 0, 0), cm, 20, rot=(0, 0, 0))
    c.data.materials.append(m["alu"])
    for v in c.data.vertices:
        if abs(v.co.z - 0.06) < 0.03:
            v.co.x *= 0.85
    c.rotation_euler = (math.pi / 2, 0, 0.6)
    c.location = (0, 0, 0.033)
    return join("floor_can", [c])


@asset("hall", col="bbox")
def tissue_crumpled():
    """구겨진 휴지 뭉치."""
    m = M()
    s = sphere("tissue", 0.03, (0, 0, 0.02), m["pwhite"], 10, 6)
    rr = random.Random(3)
    for v in s.data.vertices:
        v.co *= rr.uniform(0.7, 1.25)
    return join("tissue_crumpled", [s])


@asset("hall", col="bbox")
def cupnoodle_empty():
    """다 먹은 컵라면 용기 (뚜껑 반쯤 젖혀짐, 나무젓가락)."""
    m = M()
    cup = lathe("cup", [(0, 0), (0.038, 0), (0.048, 0.095), (0.05, 0.1), (0.046, 0.1), (0.036, 0.004), (0, 0.004)], (0, 0, 0),
                mat("pkg_cup_noodle", image="food/cup_noodle.png", rough=0.5), 22)
    # foil lid peeled back, still hinged on the rim
    lid = cyl("lid", 0.049, 0.0015, (0, 0.0563, 0.1473), mat("foil_lid", color=(0.5, 0.46, 0.4), rough=0.55, metal=0.5), 22, rot=(math.radians(-100), 0, 0), origin="center")
    broth = cyl("broth", 0.044, 0.004, (0, 0, 0.06), mat("broth_left", color=(0.55, 0.18, 0.06), rough=0.1), 18)
    sticks = [box("stick", (0.005, 0.2, 0.004), (0.01 + i * 0.008, 0.02, 0.1), m["wood"], rot=(math.radians(20), 0, 0.1)) for i in range(2)]
    return join("cupnoodle_empty", [cup, lid, broth] + sticks)


@asset("hall", col="bbox")
def snack_wrapper():
    """뜯어서 비운 과자 봉지 (구겨짐)."""
    b = box("bag", (0.14, 0.2, 0.012), (0, 0, 0), mat("pkg_bag_snack", image="food/bag_snack.png", rough=0.25, metal=0.3), bevel=0.004, segs=2, origin="bottom")
    sub = b.modifiers.new("s", "SUBSURF"); sub.levels = 1
    bpy.context.view_layer.objects.active = b
    bpy.ops.object.modifier_apply(modifier="s")
    rr = random.Random(17)
    for v in b.data.vertices:
        end = abs(v.co.y) / 0.1                      # crimped seals at both ends
        v.co.z = v.co.z * (1.0 - 0.8 * end ** 4) + rr.uniform(0.0, 0.006)
        v.co.x *= rr.uniform(0.9, 1.03) * (1.0 - 0.15 * end ** 6)
    return join("snack_wrapper", [b])


@asset("hall", col="bbox", interact={"name": "콘크리트 기둥"})
def column():
    """콘크리트 기둥 (모서리 보호대, 하단 걸레받이)."""
    m = M()
    p = [box("col", (0.45, 0.45, 2.6), (0, 0, 0), m["concrete"], bevel=0.01, origin="bottom")]
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.append(box("guard", (0.03, 0.03, 1.2), (sx * 0.222, sy * 0.222, 0), m["alu"], origin="bottom"))
    p.append(box("skirt", (0.47, 0.47, 0.1), (0, 0, 0), m["pblack"], origin="bottom"))
    return join("column", p)
