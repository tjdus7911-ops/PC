"""카운터 에셋: 카운터 데스크, 관리 PC, CCTV 모니터, 유선전화, 영수증 프린터, 계산기, 업무수첩, 서랍,
과자 진열대, 음료 냉장고, 시계, 달력, 메뉴판."""
import math, random
from bl import *  # noqa
from bl import _new_obj
from kit import asset
import hall

R = random.Random(11)


@asset("counter", col=[((4.8, 0.62, 0.795), (0, 0, 0.3975)), ((4.84, 0.30, 0.26), (0, 0.18, 0.925))], interact={"name": "카운터"})   # staff work top 0.795 · customer ledge 1.055
def counter_desk():
    """4.8m 카운터: 손님 쪽 높은 선반, 직원 쪽 작업대, 하부 수납."""
    m = M()
    p = []
    L = 4.8
    p.append(box("front_panel", (L, 0.04, 1.02), (0, 0.29, 0), m["pblack"], bevel=0.006, origin="bottom"))
    p.append(box("front_trim", (L, 0.05, 0.06), (0, 0.29, 0.0), m["alu"], origin="bottom"))
    p.append(box("high_top", (L + 0.04, 0.30, 0.035), (0, 0.18, 1.02), m["wood"], bevel=0.01, origin="bottom"))
    p.append(box("work_top", (L, 0.60, 0.035), (0, -0.02, 0.76), m["formica"], bevel=0.006, origin="bottom"))
    for x in (-L / 2 + 0.02, -0.8, 0.8, L / 2 - 0.02):
        p.append(box("divider", (0.03, 0.56, 0.76), (x, -0.02, 0), m["formica"], origin="bottom"))
    p.append(box("shelf", (L - 0.05, 0.55, 0.02), (0, -0.02, 0.32), m["formica"], origin="bottom"))
    p.append(box("kick", (L, 0.03, 0.08), (0, -0.30, 0), m["pblack"], origin="bottom"))
    # LED strip on customer side (dim, old)
    p.append(box("led_strip", (L - 0.1, 0.01, 0.01), (0, 0.312, 0.95), mat("led_white_dim", color=(0.9, 0.9, 1), emission=(0.8, 0.85, 1.0), strength=1.5)))
    return join("counter_desk", p)


@asset("counter", col="bbox", interact={"name": "관리 PC 모니터"})
def admin_monitor():
    """카운터 관리 프로그램 모니터."""
    return hall._monitor("admin_monitor", mat("screen_counter", image="screens/counter_program.png", rough=0.15, emission="image", strength=1.4))


@asset("counter", col="bbox", interact={"name": "CCTV 모니터"})
def cctv_monitor():
    """4분할 CCTV 모니터 (구형 4:3)."""
    return hall._monitor("cctv_monitor", mat("screen_cctv", image="screens/cctv.png", rough=0.15, emission="image", strength=1.2), crt=True)


@asset("counter", col="bbox", interact={"name": "유선전화"})
def desk_phone():
    """사무용 유선전화 (수화기, 꼬인 코드, 키패드, 단축버튼)."""
    m = M()
    p = [profile_extrude("base", [(-0.1, 0), (0.1, 0), (0.1, 0.05), (-0.1, 0.075)], 0.20, (0, 0, 0), m["pbeige"], bevel=0.008)]
    p[0].rotation_euler = (0, 0, math.pi / 2)
    for i in range(4):
        for j in range(3):
            p.append(box("key", (0.018, 0.014, 0.008), (-0.02 + j * 0.024, -0.06 + i * 0.02, 0.06 + i * 0.004), m["pwhite"], bevel=0.002, rot=(math.radians(-12), 0, 0)))
    hand = box("handset", (0.05, 0.21, 0.035), (0.055, 0.0, 0.075), m["pbeige"], bevel=0.015, segs=3)
    p.append(hand)
    for y in (-0.08, 0.08):
        p.append(box("earpiece", (0.055, 0.05, 0.03), (0.055, y, 0.08), m["pbeige"], bevel=0.012, segs=3))
    pts = []
    for i in range(40):
        a = i * 0.9
        pts.append((0.1 + 0.008 * math.cos(a), -0.08 - i * 0.004, 0.02 + 0.008 * math.sin(a)))
    p.append(tube_path("cord", pts, 0.002, m["pbeige"], res=2))
    p.append(box("lcd", (0.06, 0.003, 0.02), (-0.04, 0.07, 0.075), mat("lcd_green", color=(0.5, 0.7, 0.4), emission=(0.4, 0.6, 0.3), strength=0.8), rot=(math.radians(-20), 0, 0)))
    ob = join("desk_phone", p)
    set_origin_bottom(ob)
    return ob


@asset("counter", col="bbox", interact={"name": "영수증 프린터"})
def receipt_printer():
    """감열식 영수증 프린터 (용지 출력)."""
    m = M()
    p = [box("body", (0.14, 0.19, 0.12), (0, 0, 0), m["pgrey"], bevel=0.015, segs=3, origin="bottom"),
         box("lid", (0.13, 0.12, 0.012), (0, 0.03, 0.12), m["pblack"], bevel=0.005, origin="bottom"),
         box("slot", (0.09, 0.006, 0.004), (0, -0.03, 0.125), m["black"]),
         box("receipt", (0.08, 0.002, 0.07), (0, -0.032, 0.125), m["paper"], rot=(math.radians(15), 0, 0), origin="bottom"),
         box("led", (0.006, 0.003, 0.004), (0.05, -0.096, 0.09), m["led_green"])]
    return join("receipt_printer", p)


@asset("counter", col="bbox", interact={"name": "계산기"})
def calculator():
    """탁상용 계산기."""
    m = M()
    p = [profile_extrude("body", [(-0.09, 0), (0.09, 0), (0.09, 0.03), (-0.09, 0.012)], 0.13, (0, 0, 0), m["pgrey"], bevel=0.004)]
    p[0].rotation_euler = (0, 0, math.pi / 2)
    p.append(box("display", (0.10, 0.03, 0.004), (0, 0.06, 0.03), mat("lcd_grey", color=(0.55, 0.6, 0.5), rough=0.2), rot=(math.radians(-10), 0, 0)))
    for i in range(5):
        for j in range(4):
            p.append(box("key", (0.022, 0.016, 0.006), (-0.035 + j * 0.024, -0.07 + i * 0.024, 0.014 + i * 0.003), m["pblack"], bevel=0.002))
    return join("calculator", p)


@asset("counter", col="bbox", interact={"name": "업무수첩"})
def work_notebook():
    """업무수첩 (닫힌 상태, 표지 데칼, 손때 묻은 종이)."""
    m = M()
    cover = mat("notebook_cover", image="signs/notebook_cover.png", rough=0.7)
    pages = box("pages", (0.145, 0.205, 0.012), (0.003, 0, 0.003), m["paper"], origin="bottom")
    top = box("cover_top", (0.15, 0.21, 0.003), (0, 0, 0.015), cover, origin="bottom")
    decal_uv(top, axis="Z")
    bot = box("cover_bot", (0.15, 0.21, 0.003), (0, 0, 0), cover, origin="bottom")
    spine = cyl("spine", 0.009, 0.21, (-0.075, 0.105, 0.009), cover, 10, rot=(math.pi / 2, 0, 0), origin="bottom")
    return join("work_notebook", [top, pages, bot, spine])


@asset("counter", col="bbox", interact={"name": "볼펜"})
def ballpen():
    """볼펜."""
    m = M()
    b = cyl("pen", 0.004, 0.14, (0, -0.07, 0.004), m["pwhite"], 8, rot=(-math.pi / 2, 0, 0), origin="bottom")
    t = cyl("tip", 0.004, 0.02, (0, -0.07, 0.004), m["fabric_b"], 8, r2=0.001, rot=(math.pi / 2, 0, 0), origin="bottom")
    return join("ballpen", [b, t])


@asset("counter", col="bbox", interact={"name": "서랍"})
def drawer_unit():
    """3단 철제 서랍장 (손잡이, 라벨 홀더)."""
    m = M()
    p = [box("carcass", (0.40, 0.50, 0.62), (0, 0, 0), m["mgrey"], bevel=0.006, origin="bottom")]
    for i in range(3):
        z = 0.03 + i * 0.198
        p.append(box("front", (0.37, 0.015, 0.185), (0, -0.254, z), m["mgrey"], bevel=0.004, origin="bottom"))
        p.append(box("handle", (0.14, 0.02, 0.018), (0, -0.268, z + 0.14), m["alu"], bevel=0.005))
        p.append(box("label", (0.06, 0.004, 0.025), (0, -0.263, z + 0.105), m["paper"]))
    for sx in (-0.17, 0.17):
        for sy in (-0.21, 0.21):
            p.append(cyl("wheel", 0.022, 0.02, (sx, sy, 0.022), m["rubber"], 12, rot=(0, math.pi / 2, 0), origin="center"))
    ob = join("drawer_unit", p)
    set_origin_bottom(ob)
    return ob


def _snack(name, w, h, d, pm):
    s = box(name, (w, d, h), (0, 0, 0), pm, bevel=min(w, d) * 0.35, segs=3, origin="bottom")
    return s


@asset("counter", col="bbox", interact={"name": "과자 진열대"})
def snack_rack():
    """3단 철제 과자 진열대 (봉지과자·컵라면 진열)."""
    m = M()
    p = []
    W, D, H = 0.9, 0.38, 1.35
    for sx in (-W / 2, W / 2):
        for sy in (-D / 2, D / 2):
            p.append(box("post", (0.025, 0.025, H), (sx, sy, 0), m["alu"], origin="bottom"))
    pk = [mat("pk_ramen", image="food/pkg_ramen.png", rough=0.4), mat("pk_buldak", image="food/pkg_buldak.png", rough=0.4),
          mat("pk_jjapa", image="food/pkg_jjapa.png", rough=0.4), mat("pk_fries", image="food/bag_fries.png", rough=0.4),
          mat("pk_nug", image="food/bag_nugget.png", rough=0.4)]
    for i, z in enumerate((0.1, 0.55, 1.0)):
        p.append(box("shelf", (W, D, 0.02), (0, 0, z), m["mgrey"], origin="bottom"))
        p.append(box("lip", (W, 0.01, 0.06), (0, -D / 2, z), m["alu"], origin="bottom"))
        for k in range(7):
            pm = pk[R.randrange(len(pk))]
            if i == 2:
                c = cyl("cupramen", 0.05, 0.10, (-0.36 + k * 0.12, -0.05, z + 0.02), pm, 14, r2=0.06)
                p.append(c)
                p.append(cyl("cupramen_b", 0.05, 0.10, (-0.36 + k * 0.12, 0.08, z + 0.02), pm, 14, r2=0.06))
            else:
                s = _snack("snack", 0.11, R.uniform(0.18, 0.26), 0.07, pm)
                s.location = (-0.38 + k * 0.125, -0.06, z + 0.02)
                s.rotation_euler = (math.radians(R.uniform(-12, 2)), 0, R.uniform(-0.1, 0.1))
                p.append(s)
                s2 = s.copy(); s2.data = s.data.copy(); bpy.context.scene.collection.objects.link(s2)
                s2.location = (s.location.x, 0.06, s.location.z)
                p.append(s2)
    return join("snack_rack", p)


@asset("counter", col="bbox", interact={"name": "음료 냉장고"})
def drink_fridge():
    """유리문 음료 냉장고 (내부 조명, 캔·페트병 진열)."""
    m = M()
    W, D, H = 0.62, 0.62, 1.85
    p = [box("cabinet", (W, D, H), (0, 0, 0), m["pwhite"], bevel=0.012, origin="bottom")]
    p.append(box("header", (W - 0.02, 0.01, 0.16), (0, -D / 2 - 0.004, H - 0.18), mat("fridge_header", color=(0.1, 0.25, 0.6), emission=(0.2, 0.35, 0.8), strength=1.2), origin="bottom"))
    p.append(box("door_frame", (W - 0.02, 0.03, H - 0.30), (0, -D / 2 - 0.01, 0.10), m["pblack"], origin="bottom"))
    p.append(box("glass", (W - 0.08, 0.01, H - 0.36), (0, -D / 2 - 0.028, 0.13), m["glass"], origin="bottom"))
    p.append(box("handle", (0.02, 0.03, 0.5), (W / 2 - 0.06, -D / 2 - 0.05, 0.8), m["alu"], bevel=0.006, origin="bottom"))
    p.append(box("interior_light", (0.02, 0.02, H - 0.45), (-W / 2 + 0.05, -D / 2 + 0.05, 0.15), m["tube"], origin="bottom"))
    can_m = [mat("pk_cola", image="food/can_cola.png", rough=0.3, metal=0.5), mat("pk_cider", image="food/can_cider.png", rough=0.3, metal=0.5)]
    for s, z in enumerate([0.18, 0.55, 0.92, 1.29]):
        p.append(box("wire_shelf", (W - 0.08, D - 0.1, 0.012), (0, 0, z - 0.012), m["alu"], origin="bottom"))
        for k in range(5):
            if s % 2 == 0:
                p.append(cyl("can", 0.033, 0.122, (-0.2 + k * 0.1, -0.18, z), can_m[(k + s) % 2], 14))
                p.append(cyl("can2", 0.033, 0.122, (-0.2 + k * 0.1, -0.08, z), can_m[(k + s) % 2], 14))
            else:
                b = lathe("pet", [(0.0, 0), (0.035, 0), (0.035, 0.18), (0.015, 0.22), (0.012, 0.24), (0.0, 0.24)], (-0.2 + k * 0.1, -0.15, z),
                          mat("pet_bottle", color=(0.55, 0.35, 0.15), rough=0.1, alpha=0.7), 12)
                p.append(b)
    p.append(box("grille", (W - 0.06, 0.01, 0.08), (0, -D / 2 - 0.004, 0.01), m["pgrey"], origin="bottom"))
    return join("drink_fridge", p)


@asset("counter", col="bbox", interact={"name": "벽시계"})
def wall_clock():
    """벽시계 (문자판 데칼, 시침·분침)."""
    m = M()
    face = mat("clock_face", image="signs/clock_face.png", rough=0.4)
    rim = cyl("rim", 0.16, 0.045, (0, 0, 0), m["pblack"], 32, rot=(math.pi / 2, 0, 0))
    disc = cyl("face", 0.15, 0.002, (0, -0.046, 0), face, 32, rot=(math.pi / 2, 0, 0))
    decal_uv(disc)
    glass = cyl("glass", 0.152, 0.004, (0, -0.05, 0), m["glass"], 32, rot=(math.pi / 2, 0, 0))
    hh = box("hour", (0.008, 0.003, 0.07), (0, -0.05, 0.03), m["black"], rot=(0, math.radians(30), 0))
    mm = box("minute", (0.006, 0.003, 0.11), (0, -0.052, 0.05), m["black"], rot=(0, math.radians(-60), 0))
    ob = join("wall_clock", [rim, disc, glass, hh, mm])
    return ob


@asset("counter", col="bbox")
def wall_calendar():
    """벽걸이 달력 (2026년 11월)."""
    cm = mat("calendar", image="signs/calendar.png", rough=0.7)
    pl = plane("calendar", 0.30, 0.40, (0, 0, 0.2), cm)
    return join("wall_calendar", [pl])


@asset("counter", col="bbox", interact={"name": "메뉴판"})
def menu_board():
    """카운터 상단 라이트박스 메뉴판."""
    m = M()
    mm = mat("menu_board", image="signs/menu_board.png", rough=0.3, emission="image", strength=0.9)
    p = [box("box", (1.6, 0.08, 1.0), (0, 0.04, 0), m["pblack"], bevel=0.01, origin="bottom"),
         plane("face", 1.54, 0.96, (0, -0.002, 0.5), mm)]
    return join("menu_board", p)


@asset("counter", col="bbox")
def money_tray():
    """현금 트레이 (금고 서랍)."""
    m = M()
    p = [box("tray", (0.40, 0.42, 0.10), (0, 0, 0), m["pblack"], bevel=0.006, origin="bottom")]
    for i in range(4):
        p.append(box("div", (0.005, 0.38, 0.07), (-0.15 + i * 0.1, 0, 0.02), m["pblack"], origin="bottom"))
    for i in range(3):
        p.append(box("bills", (0.08, 0.15, 0.02), (-0.1 + i * 0.1, 0.08, 0.02), mat("won_bills", color=(0.55, 0.6, 0.45), rough=0.8), origin="bottom"))
    return join("money_tray", p)
