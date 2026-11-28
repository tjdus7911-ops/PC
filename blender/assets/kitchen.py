"""주방 에셋: 싱크대, 라면 조리기, 인덕션, 냄비, 프라이팬, 전자레인지, 튀김기, 냉장고, 냉동고,
제빙기, 커피머신, 식재료 선반, 조리대, 쟁반, 그릇, 컵, 조리도구, 벽면 조리 매뉴얼."""
import math
from bl import *  # noqa
from kit import asset


def _ss_counter(p, m, W, D, H=0.86):
    p.append(box("cab", (W, D - 0.04, H - 0.04), (0, 0.02, 0), m["steel"], bevel=0.004, origin="bottom"))
    p.append(box("toe", (W - 0.04, 0.05, 0.1), (0, -D / 2 + 0.06, 0), m["mdark"], origin="bottom"))


@asset("kitchen", col=[((1.2, 0.6, 0.9), (0, 0, 0.45))], interact={"name": "싱크대"})
def sink_unit():
    """스테인리스 싱크대 (개수대 1조, 수전, 배수구, 수세미)."""
    m = M()
    W, D, H = 1.2, 0.6, 0.86
    p = []
    _ss_counter(p, m, W, D, H)
    # top with basin opening (4 slabs around a basin)
    bw, bd = 0.55, 0.42
    p.append(box("top_l", ((W - bw) / 2 - 0.05, D, 0.04), (-(W + bw) / 4 - 0.025, 0, H - 0.04), m["steel"], origin="bottom"))
    p.append(box("top_r", ((W - bw) / 2 + 0.05, D, 0.04), ((W + bw) / 4 - 0.025, 0, H - 0.04), m["steel"], origin="bottom"))
    p.append(box("top_b", (bw, (D - bd) / 2 + 0.03, 0.04), (-0.05, D / 2 - ((D - bd) / 2 + 0.03) / 2, H - 0.04), m["steel"], origin="bottom"))
    p.append(box("top_f", (bw, (D - bd) / 2 - 0.03, 0.04), (-0.05, -D / 2 + ((D - bd) / 2 - 0.03) / 2, H - 0.04), m["steel"], origin="bottom"))
    basin = lathe("basin", [(0.0, -0.22), (0.02, -0.22), (0.02, -0.215), (0.0, -0.215)], (-0.05, 0.03, H), m["steel"], 16)
    p.append(basin)
    for sx, sy, sz, lx, ly in [(bw, 0.01, 0.22, -0.05, 0.03 - bd / 2), (bw, 0.01, 0.22, -0.05, 0.03 + bd / 2),
                               (0.01, bd, 0.22, -0.05 - bw / 2, 0.03), (0.01, bd, 0.22, -0.05 + bw / 2, 0.03)]:
        p.append(box("basin_wall", (sx, sy, sz), (lx, ly, H - 0.22), m["steel"], origin="bottom"))
    p.append(box("basin_floor", (bw, bd, 0.01), (-0.05, 0.03, H - 0.22), m["steel"], origin="bottom"))
    p.append(cyl("drain", 0.04, 0.004, (-0.05, 0.03, H - 0.21), m["mdark"], 16))
    p.append(box("splash", (W, 0.02, 0.15), (0, D / 2 - 0.01, H), m["steel"], origin="bottom"))
    # faucet
    p.append(cyl("faucet_base", 0.025, 0.06, (-0.05, D / 2 - 0.06, H), m["steel"], 16))
    p.append(tube_path("spout", [(-0.05, D / 2 - 0.06, H + 0.05), (-0.05, D / 2 - 0.06, H + 0.32), (-0.05, D / 2 - 0.16, H + 0.38), (-0.05, D / 2 - 0.25, H + 0.30)], 0.012, m["steel"]))
    p.append(box("lever", (0.02, 0.12, 0.012), (-0.05, D / 2 - 0.1, H + 0.1), m["steel"], bevel=0.004, rot=(math.radians(10), 0, 0)))
    p.append(box("sponge", (0.09, 0.06, 0.035), (0.33, 0.12, H), mat("sponge", color=(0.85, 0.7, 0.2), rough=0.95), bevel=0.008, origin="bottom"))
    p.append(box("sponge_pad", (0.09, 0.06, 0.008), (0.33, 0.12, H + 0.035), mat("scrub_green", color=(0.15, 0.4, 0.15), rough=0.95), origin="bottom"))
    p.append(box("door_l", (W / 2 - 0.02, 0.015, H - 0.2), (-W / 4, -D / 2 + 0.03, 0.12), m["steel"], origin="bottom"))
    p.append(box("door_r", (W / 2 - 0.02, 0.015, H - 0.2), (W / 4, -D / 2 + 0.03, 0.12), m["steel"], origin="bottom"))
    return join("sink_unit", p)


@asset("kitchen", col="bbox", interact={"name": "라면 조리기"})
def ramen_cooker():
    """PC방 라면 조리기 (2구 인덕션, 자동 급수, 버튼 패널)."""
    m = M()
    red = mat("cooker_red", color=(0.55, 0.06, 0.08), rough=0.35)
    p = [box("body", (0.62, 0.46, 0.20), (0, 0, 0), red, bevel=0.02, segs=3, origin="bottom"),
         box("top_glass", (0.58, 0.40, 0.008), (0, -0.01, 0.20), m["black"], origin="bottom")]
    for x in (-0.15, 0.15):
        p.append(cyl("ring", 0.11, 0.002, (x, -0.02, 0.208), mat("ring_grey", color=(0.25, 0.25, 0.25), rough=0.3), 32))
    tower = box("tower", (0.62, 0.20, 0.55), (0, 0.15, 0.20), red, bevel=0.02, segs=3, origin="bottom")
    p.append(tower)
    p.append(box("panel", (0.56, 0.01, 0.20), (0, 0.045, 0.52), m["pwhite"], origin="bottom"))
    btn_cols = [(0.9, 0.2, 0.2), (0.95, 0.7, 0.2), (0.2, 0.5, 0.9), (0.3, 0.75, 0.3)]
    for i in range(2):
        for j in range(6):
            c = btn_cols[(i + j) % 4]
            p.append(cyl("btn", 0.016, 0.008, (-0.21 + j * 0.084, 0.04, 0.58 + i * 0.07), mat(f"btn_{c}", color=c, rough=0.4), 16, rot=(math.pi / 2, 0, 0)))
    for x in (-0.15, 0.15):
        p.append(box("lcd", (0.10, 0.008, 0.035), (x, 0.042, 0.68), mat("lcd_blue", color=(0.3, 0.6, 1.0), emission=(0.2, 0.5, 1.0), strength=2.5)))
        p.append(cyl("spout", 0.012, 0.08, (x, 0.04, 0.40), m["steel"], 12, rot=(math.radians(-90), 0, 0)))
        p.append(cyl("nozzle", 0.008, 0.03, (x, -0.04, 0.37), m["steel"], 10))
    p.append(box("water_tank", (0.30, 0.15, 0.25), (0, 0.15, 0.75), mat("tank_clear", color=(0.8, 0.9, 0.95), rough=0.1, alpha=0.5), bevel=0.01, origin="bottom"))
    return join("ramen_cooker", p)


@asset("kitchen", col="bbox", interact={"name": "인덕션"})
def induction():
    """1구 휴대용 인덕션 (검은 상판, 터치 버튼)."""
    m = M()
    p = [box("body", (0.29, 0.36, 0.06), (0, 0, 0), m["pblack"], bevel=0.01, origin="bottom"),
         box("glass", (0.28, 0.28, 0.006), (0, 0.035, 0.06), mat("ceran", color=(0.02, 0.02, 0.02), rough=0.08), bevel=0.003, origin="bottom"),
         cyl("ring", 0.09, 0.001, (0, 0.035, 0.066), mat("ring_grey", color=(0.25, 0.25, 0.25)), 32),
         box("panel", (0.27, 0.06, 0.006), (0, -0.14, 0.06), m["pgrey"], origin="bottom"),
         box("disp", (0.04, 0.02, 0.002), (0, -0.14, 0.066), mat("led_red_seg", color=(1, 0.2, 0.1), emission=(1, 0.2, 0.1), strength=3))]
    for x in (-0.09, -0.05, 0.05, 0.09):
        p.append(cyl("touch", 0.008, 0.001, (x, -0.14, 0.066), m["pwhite"], 12))
    return join("induction", p)


@asset("kitchen", col="bbox", interact={"name": "냄비"})
def ramen_pot():
    """양은 라면 냄비 (손잡이 2개, 찌그러짐)."""
    gold = mat("yangeun", color=(0.85, 0.66, 0.30), rough=0.3, metal=1.0)
    m = M()
    body = lathe("pot", [(0.0, 0.0), (0.085, 0.0), (0.09, 0.005), (0.095, 0.085), (0.1, 0.09), (0.096, 0.091), (0.091, 0.087), (0.086, 0.006), (0.0, 0.006)], (0, 0, 0), gold, 32)
    for v in body.data.vertices:
        if v.co.x > 0.05 and v.co.y > 0:
            v.co.x *= 0.98
    p = [body]
    for s in (-1, 1):
        p.append(torus("handle", 0.022, 0.004, (s * 0.115, 0, 0.075), m["pblack"], 16, 6, (math.pi / 2, 0, 0), arc=0.5))
    return join("ramen_pot", p)


@asset("kitchen", col="bbox", interact={"name": "프라이팬"})
def frying_pan():
    """코팅 벗겨진 프라이팬."""
    m = M()
    pan = lathe("pan", [(0.0, 0), (0.10, 0), (0.12, 0.04), (0.125, 0.045), (0.12, 0.046), (0.097, 0.006), (0.0, 0.006)], (0, 0, 0), mat("pan_coat", color=(0.05, 0.05, 0.055), rough=0.35, metal=0.3), 32)
    handle = box("handle", (0.03, 0.20, 0.022), (0, -0.22, 0.035), m["pblack"], bevel=0.008, rot=(math.radians(8), 0, 0))
    return join("frying_pan", [pan, handle])


@asset("kitchen", col="bbox", interact={"name": "전자레인지"})
def microwave():
    """전자레인지 (유리창 도어, 다이얼, 회전 접시)."""
    m = M()
    p = [box("body", (0.48, 0.36, 0.28), (0, 0, 0), m["pwhite"], bevel=0.012, origin="bottom"),
         box("door", (0.34, 0.015, 0.24), (-0.06, -0.185, 0.02), m["pgrey"], bevel=0.005, origin="bottom"),
         box("window", (0.26, 0.004, 0.16), (-0.07, -0.193, 0.06), mat("mw_window", color=(0.05, 0.05, 0.05), rough=0.1), origin="bottom"),
         box("panel", (0.11, 0.01, 0.24), (0.175, -0.182, 0.02), m["pblack"], origin="bottom"),
         box("disp", (0.07, 0.004, 0.025), (0.175, -0.188, 0.2), mat("led_green_seg", color=(0.3, 1, 0.4), emission=(0.3, 1, 0.4), strength=2.5)),
         cyl("dial", 0.025, 0.02, (0.175, -0.19, 0.12), m["pgrey"], 16, rot=(math.pi / 2, 0, 0)),
         cyl("dial2", 0.025, 0.02, (0.175, -0.19, 0.06), m["pgrey"], 16, rot=(math.pi / 2, 0, 0)),
         box("handle", (0.02, 0.025, 0.18), (0.10, -0.2, 0.05), m["pgrey"], bevel=0.006, origin="bottom")]
    return join("microwave", p)


@asset("kitchen", col="bbox", interact={"name": "튀김기"})
def deep_fryer():
    """업소용 전기 튀김기 (기름통, 바스켓, 온도조절)."""
    m = M()
    oil = mat("fry_oil", color=(0.55, 0.38, 0.08), rough=0.05, alpha=0.85)
    p = [box("body", (0.30, 0.45, 0.30), (0, 0, 0), m["steel"], bevel=0.008, origin="bottom"),
         box("oil", (0.26, 0.30, 0.005), (0, 0.04, 0.27), oil, origin="bottom"),
         box("head", (0.30, 0.10, 0.12), (0, -0.17, 0.30), m["steel"], bevel=0.008, origin="bottom"),
         cyl("knob", 0.02, 0.02, (0.06, -0.225, 0.36), m["pblack"], 16, rot=(math.pi / 2, 0, 0)),
         box("lamp", (0.012, 0.005, 0.012), (-0.06, -0.222, 0.36), m["led_red"])]
    bas = box("basket", (0.22, 0.24, 0.12), (0, 0.05, 0.22), mat("basket_wire", color=(0.6, 0.6, 0.6), rough=0.4, metal=1, alpha=0.6), origin="bottom")
    p.append(bas)
    p.append(box("basket_handle", (0.025, 0.26, 0.02), (0, -0.14, 0.38), m["pblack"], bevel=0.006, rot=(math.radians(25), 0, 0)))
    return join("deep_fryer", p)


def _upright(name, W, D, H, doors, m, glass=False):
    p = [box("body", (W, D, H), (0, 0, 0), m["steel"], bevel=0.01, origin="bottom")]
    dh = (H - 0.12) / len(doors)
    for i, dw in enumerate(doors):
        z = 0.1 + i * dh
        p.append(box("door", (W - 0.02, 0.03, dh - 0.02), (0, -D / 2 - 0.012, z), m["steel"], bevel=0.006, origin="bottom"))
        p.append(box("gasket", (W - 0.03, 0.01, 0.01), (0, -D / 2 - 0.028, z + dh - 0.03), m["rubber"]))
        p.append(box("handle", (W * 0.6, 0.03, 0.025), (0, -D / 2 - 0.045, z + dh - 0.12), m["alu"], bevel=0.008))
    p.append(box("thermo", (0.09, 0.01, 0.035), (W / 2 - 0.1, -D / 2 - 0.03, H - 0.06), mat("led_red_seg", color=(1, .2, .1), emission=(1, .2, .1), strength=3)))
    for sx in (-W / 2 + 0.06, W / 2 - 0.06):
        for sy in (-D / 2 + 0.06, D / 2 - 0.06):
            p.append(cyl("foot", 0.025, 0.06, (sx, sy, -0.06), m["steel"], 12))
    ob = join(name, p)
    set_origin_bottom(ob)
    return ob


@asset("kitchen", col="bbox", interact={"name": "냉장고"})
def fridge():
    """업소용 스테인리스 냉장고 (상하 2도어)."""
    return _upright("fridge", 0.70, 0.70, 1.85, [0, 1], M())


@asset("kitchen", col="bbox", interact={"name": "냉동고"})
def freezer():
    """업소용 냉동고 (상하 2도어, 성에)."""
    return _upright("freezer", 0.65, 0.70, 1.85, [0, 1], M())


@asset("kitchen", col="bbox", interact={"name": "제빙기"})
def ice_maker():
    """언더카운터 제빙기 (얼음 투입구 도어, 스쿱)."""
    m = M()
    p = [box("body", (0.50, 0.58, 0.82), (0, 0, 0.05), m["steel"], bevel=0.008, origin="bottom"),
         box("door", (0.44, 0.03, 0.30), (0, -0.30, 0.42), m["steel"], bevel=0.006, origin="bottom", rot=(math.radians(-8), 0, 0)),
         box("handle", (0.30, 0.03, 0.025), (0, -0.33, 0.68), m["alu"], bevel=0.008),
         box("grille", (0.44, 0.01, 0.15), (0, -0.295, 0.08), m["mdark"], origin="bottom"),
         box("panel", (0.44, 0.01, 0.06), (0, -0.295, 0.78), m["pblack"], origin="bottom"),
         box("led", (0.01, 0.004, 0.01), (0.15, -0.302, 0.81), m["led_green"])]
    for sx in (-0.2, 0.2):
        for sy in (-0.25, 0.25):
            p.append(cyl("foot", 0.02, 0.05, (sx, sy, 0), m["steel"], 10))
    return join("ice_maker", p)


@asset("kitchen", col="bbox", interact={"name": "커피머신"})
def coffee_machine():
    """전자동 커피머신 (원두 호퍼, 추출구, 드립 트레이, 버튼)."""
    m = M()
    p = [box("body", (0.30, 0.42, 0.45), (0, 0, 0), m["pblack"], bevel=0.02, segs=3, origin="bottom"),
         box("hopper", (0.14, 0.14, 0.08), (0.05, 0.08, 0.45), mat("hopper", color=(0.1, 0.08, 0.06), rough=0.2, alpha=0.7), bevel=0.01, origin="bottom"),
         box("spout_head", (0.12, 0.08, 0.05), (0, -0.20, 0.25), m["alu"], bevel=0.01, origin="bottom"),
         cyl("nozzle_l", 0.006, 0.025, (-0.02, -0.21, 0.225), m["steel"], 8),
         cyl("nozzle_r", 0.006, 0.025, (0.02, -0.21, 0.225), m["steel"], 8),
         box("tray", (0.26, 0.14, 0.03), (0, -0.19, 0.02), m["steel"], bevel=0.004, origin="bottom"),
         box("grid", (0.24, 0.12, 0.004), (0, -0.19, 0.05), m["mdark"], origin="bottom"),
         box("display", (0.10, 0.006, 0.05), (0, -0.211, 0.37), mat("lcd_blue", color=(0.3, .6, 1), emission=(.2, .5, 1), strength=2.5), origin="bottom")]
    for i in range(4):
        p.append(cyl("btn", 0.009, 0.006, (-0.09 + i * 0.06, -0.212, 0.34), m["pwhite"], 12, rot=(math.pi / 2, 0, 0)))
    return join("coffee_machine", p)


@asset("kitchen", col="bbox", interact={"name": "식재료 선반"})
def steel_shelf():
    """4단 스테인리스 선반 (주방·창고 공용)."""
    m = M()
    W, D, H = 0.9, 0.45, 1.8
    p = []
    for sx in (-W / 2 + 0.015, W / 2 - 0.015):
        for sy in (-D / 2 + 0.015, D / 2 - 0.015):
            p.append(cyl("post", 0.015, H, (sx, sy, 0), m["steel"], 12))
    for z in (0.15, 0.6, 1.05, 1.5):
        p.append(box("shelf", (W, D, 0.02), (0, 0, z), m["steel"], bevel=0.004, origin="bottom"))
        p.append(box("lip", (W, 0.02, 0.035), (0, -D / 2, z - 0.01), m["steel"], origin="bottom"))
    return join("steel_shelf", p)


@asset("kitchen", col="bbox", interact={"name": "조리대"})
def prep_table():
    """중앙 스테인리스 작업대 (하부 선반, 도마)."""
    m = M()
    W, D, H = 1.4, 0.7, 0.86
    p = [box("top", (W, D, 0.04), (0, 0, H - 0.04), m["steel"], bevel=0.006, origin="bottom"),
         box("under", (W - 0.06, D - 0.06, 0.02), (0, 0, 0.18), m["steel"], origin="bottom"),
         box("board", (0.42, 0.28, 0.02), (-0.3, 0.05, H), mat("cutting_board", color=(0.88, 0.86, 0.80), rough=0.7), bevel=0.005, origin="bottom")]
    for sx in (-W / 2 + 0.03, W / 2 - 0.03):
        for sy in (-D / 2 + 0.03, D / 2 - 0.03):
            p.append(cyl("leg", 0.02, H - 0.04, (sx, sy, 0), m["steel"], 12))
    return join("prep_table", p)


@asset("kitchen", col="bbox", interact={"name": "쟁반"})
def serving_tray():
    """갈색 플라스틱 배달 쟁반."""
    tm = mat("tray_brown", color=(0.28, 0.16, 0.08), rough=0.45)
    p = [box("base", (0.42, 0.32, 0.008), (0, 0, 0), tm, bevel=0.02, segs=4, origin="bottom")]
    for sx, sy, lx, ly in [(0.42, 0.012, 0, -0.155), (0.42, 0.012, 0, 0.155), (0.012, 0.32, -0.205, 0), (0.012, 0.32, 0.205, 0)]:
        p.append(box("rim", (sx, sy, 0.025), (lx, ly, 0), tm, bevel=0.004, origin="bottom"))
    return join("serving_tray", p)


@asset("kitchen", col="bbox", interact={"name": "그릇"})
def ramen_bowl():
    """멜라민 라면 그릇."""
    bm_ = mat("melamine_white", color=(0.9, 0.89, 0.85), rough=0.25)
    b = lathe("bowl", [(0.0, 0), (0.045, 0), (0.05, 0.008), (0.095, 0.075), (0.1, 0.08), (0.096, 0.082), (0.09, 0.078), (0.045, 0.014), (0.0, 0.014)], (0, 0, 0), bm_, 32)
    return join("ramen_bowl", [b])


@asset("kitchen", col="bbox", interact={"name": "접시"})
def plate():
    """덮밥·볶음밥용 접시."""
    pm = mat("melamine_white", color=(0.9, 0.89, 0.85), rough=0.25)
    b = lathe("plate", [(0.0, 0), (0.07, 0), (0.075, 0.006), (0.12, 0.022), (0.124, 0.026), (0.118, 0.026), (0.07, 0.012), (0.0, 0.012)], (0, 0, 0), pm, 32)
    return join("plate", [b])


@asset("kitchen", col="bbox", interact={"name": "플라스틱 컵"})
def plastic_cup():
    """일회용 투명 컵 (빈 컵)."""
    cm = mat("cup_clear", color=(0.9, 0.92, 0.95), rough=0.1, alpha=0.35)
    c = lathe("cup", [(0.0, 0), (0.032, 0), (0.046, 0.13), (0.047, 0.132), (0.045, 0.131), (0.03, 0.002), (0.0, 0.002)], (0, 0, 0), cm, 24)
    return join("plastic_cup", [c])


@asset("kitchen", col="bbox", interact={"name": "국자"})
def ladle():
    """국자."""
    m = M()
    head = lathe("head", [(0.0, 0), (0.035, 0.01), (0.04, 0.03), (0.038, 0.03), (0.033, 0.012), (0.0, 0.003)], (0, 0, 0), m["steel"], 20)
    h = tube_path("handle", [(0.035, 0, 0.03), (0.12, 0, 0.09), (0.26, 0, 0.13)], 0.005, m["steel"])
    ob = join("ladle", [head, h])
    set_origin_bottom(ob)
    return ob


@asset("kitchen", col="bbox", interact={"name": "젓가락"})
def chopsticks():
    """스테인리스 젓가락 한 벌."""
    m = M()
    p = [cyl("c1", 0.003, 0.21, (-0.006, -0.1, 0.003), m["steel"], 8, r2=0.002, rot=(-math.pi / 2, 0, 0)),
         cyl("c2", 0.003, 0.21, (0.006, -0.1, 0.003), m["steel"], 8, r2=0.002, rot=(-math.pi / 2, 0, 0))]
    return join("chopsticks", p)


@asset("kitchen", col="bbox", interact={"name": "조리 매뉴얼"})
def cooking_manual():
    """주방 벽면 조리 매뉴얼 (코팅 종이 + 나무 액자)."""
    m = M()
    mm = mat("cooking_manual", image="signs/cooking_manual.png", rough=0.35)
    p = [box("frame", (0.92, 0.025, 0.66), (0, 0.0125, 0), mat("frame_brown", color=(0.28, 0.2, 0.13), rough=0.6), bevel=0.006, origin="bottom"),
         plane("sheet", 0.86, 0.60, (0, -0.002, 0.33), mm)]
    return join("cooking_manual", p)


@asset("kitchen", col="bbox", interact={"name": "주문 벨 프린터"})
def kitchen_ticket_rail():
    """주문서 꽂이 레일 + 주방 주문 알림 스피커."""
    m = M()
    p = [box("rail", (0.8, 0.04, 0.03), (0, 0, 0), m["steel"], bevel=0.004, origin="bottom"),
         box("speaker", (0.12, 0.06, 0.12), (0.5, 0.0, -0.04), m["pwhite"], bevel=0.01, origin="bottom")]
    for i in range(3):
        p.append(box("ticket", (0.08, 0.002, 0.12), (-0.25 + i * 0.2, -0.022, -0.09), m["paper"], origin="bottom"))
    return join("kitchen_ticket_rail", p)


@asset("kitchen", col=None)
def exhaust_hood():
    """조리기 위 후드."""
    m = M()
    p = [profile_extrude("hood", [(-0.7, 0), (0.7, 0), (0.6, 0.3), (-0.6, 0.3)], 0.55, (0, 0, 0), m["steel"])]
    p[0].rotation_euler = (0, 0, 0)
    p.append(box("filter", (1.2, 0.45, 0.01), (0, 0, 0.005), mat("grease_filter", color=(0.35, 0.33, 0.28), rough=0.6, metal=0.8)))
    return join("exhaust_hood", p)


@asset("kitchen", col="bbox", interact={"name": "메뉴별 조리법"})
def cooking_manual_all():
    """주방 벽면 메뉴별 조리법 (전 메뉴)."""
    m = M()
    mm = mat("cooking_manual_all", image="signs/cooking_manual_all.png", rough=0.35)
    p = [box("frame", (0.74, 0.025, 0.74), (0, 0.0125, 0), mat("frame_brown", color=(0.28, 0.2, 0.13), rough=0.6), bevel=0.006, origin="bottom"),
         plane("sheet", 0.70, 0.70, (0, -0.002, 0.37), mm)]
    return join("cooking_manual_all", p)


@asset("kitchen", col="bbox", interact={"name": "음료 매뉴얼"})
def drink_manual():
    """음료 코너 매뉴얼."""
    mm = mat("drink_manual", image="signs/drink_manual.png", rough=0.35)
    p = [box("frame", (0.56, 0.02, 0.43), (0, 0.01, 0), mat("frame_brown", color=(0.28, 0.2, 0.13), rough=0.6), bevel=0.005, origin="bottom"),
         plane("sheet", 0.53, 0.39, (0, -0.002, 0.215), mm)]
    return join("drink_manual", p)
