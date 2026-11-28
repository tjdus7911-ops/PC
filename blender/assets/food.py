"""식재료 (개별 상호작용 오브젝트) + 조리 상태별 모델.

Raw ingredients: 라면 사리, 라면 스프, 계란, 치즈, 대파, 만두, 김치, 쌀밥, 스팸, 소스, 떡, 어묵,
감자튀김, 너겟, 핫도그, 탄산음료, 얼음, 커피, 아이스티 분말.
States: 생면→익은 면, 생계란→익은 계란, 냉동→가열, 빈 컵→얼음→음료, 빈 접시→완성 음식.
"""
import math, random
from bl import *  # noqa
from kit import asset

R = random.Random(5)


def F(name, rough=0.5, alpha=1.0):
    return mat("food_" + name, f"food/{name}", size=0.15, rough=rough, alpha=alpha)


def P(name, rough=0.45, metal=0.0):
    return mat("pkg_" + name, image=f"food/{name}.png", rough=rough, metal=metal)


def _wavy_block(name, w, d, h, m_, amp=0.004):
    b = box(name, (w, d, h), (0, 0, 0), m_, origin="bottom")
    sub = b.modifiers.new("sub", "SUBSURF"); sub.levels = 2; sub.subdivision_type = "SIMPLE"
    apply_mods(b)
    for v in b.data.vertices:
        v.co.z += math.sin(v.co.x * 260) * math.cos(v.co.y * 240) * amp * (1 if v.co.z > h * 0.5 else 0.3)
    smooth(b)
    return b


# ---------------------------------------------------------------- raw
@asset("food", col="bbox", interact={"name": "라면 사리", "item": "noodle_raw"})
def ingr_ramen_noodle():
    """라면 사리 (건면 블록, 꼬불꼬불 표면)."""
    return join("ingr_ramen_noodle", [_wavy_block("noodle", 0.11, 0.11, 0.035, F("noodle_dry"))])


@asset("food", col="bbox", interact={"name": "라면 봉지", "item": "ramen_pack"})
def ingr_ramen_pack():
    """얼큰라면 봉지 (포장)."""
    b = box("pack", (0.17, 0.13, 0.045), (0, 0, 0), P("pkg_ramen"), bevel=0.02, segs=3, origin="bottom")
    decal_uv(b, axis="Z")
    return join("ingr_ramen_pack", [b])


@asset("food", col="bbox", interact={"name": "라면 스프", "item": "soup_packet"})
def ingr_soup_packet():
    """분말 스프 봉지."""
    b = box("soup", (0.06, 0.08, 0.006), (0, 0, 0), P("pkg_soup"), bevel=0.002, origin="bottom")
    decal_uv(b, axis="Z")
    return join("ingr_soup_packet", [b])


@asset("food", col="bbox", interact={"name": "계란", "item": "egg_raw"})
def ingr_egg():
    """생계란 (달걀형)."""
    e = sphere("egg", 0.022, (0, 0, 0.028), F("egg_shell"), 20, 12, (1, 1, 1.28))
    for v in e.data.vertices:
        if v.co.z > 0:
            v.co.x *= 0.9; v.co.y *= 0.9
    return join("ingr_egg", [e])


@asset("food", col="bbox", interact={"name": "계란판", "item": "egg_tray"})
def ingr_egg_tray():
    """계란판 (30구 중 일부)."""
    m = M()
    pm = mat("pulp_tray", color=(0.72, 0.66, 0.55), rough=0.95)
    p = [box("tray", (0.30, 0.30, 0.02), (0, 0, 0), pm, bevel=0.005, origin="bottom")]
    eggm = F("egg_shell")
    for i in range(5):
        for j in range(5):
            if R.random() < 0.7:
                e = sphere("egg", 0.022, (-0.12 + i * 0.06, -0.12 + j * 0.06, 0.045), eggm, 14, 8, (1, 1, 1.28))
                p.append(e)
    return join("ingr_egg_tray", p)


@asset("food", col="bbox", interact={"name": "치즈", "item": "cheese"})
def ingr_cheese():
    """슬라이스 치즈 1장 (비닐 포장)."""
    c = box("cheese", (0.085, 0.085, 0.003), (0, 0, 0), F("cheese", 0.3), origin="bottom")
    w = box("wrap", (0.09, 0.09, 0.001), (0, 0, 0.003), mat("wrap_film", color=(0.95, 0.95, 0.95), rough=0.1, alpha=0.25), origin="bottom")
    return join("ingr_cheese", [c, w])


@asset("food", col="bbox", interact={"name": "대파", "item": "green_onion"})
def ingr_green_onion():
    """송송 썬 대파 통 (반찬통)."""
    tub = lathe("tub", [(0, 0), (0.06, 0), (0.065, 0.06), (0.062, 0.06), (0.056, 0.004), (0, 0.004)], (0, 0, 0),
                mat("tub_clear", color=(0.9, 0.92, 0.95), rough=0.15, alpha=0.4), 20)
    p = [tub]
    gm = F("green_onion", 0.4)
    for k in range(40):
        a = R.uniform(0, 6.28); r = R.uniform(0, 0.05)
        p.append(cyl("ring", 0.006, 0.004, (math.cos(a) * r, math.sin(a) * r, 0.04 + R.uniform(0, 0.012)), gm, 8,
                     rot=(R.uniform(0, 1), R.uniform(0, 1), 0)))
    return join("ingr_green_onion", p)


@asset("food", col="bbox", interact={"name": "만두", "item": "dumpling"})
def ingr_dumpling():
    """냉동 고기만두 1개 (주름)."""
    d = sphere("dumpling", 0.03, (0, 0, 0.015), F("dumpling"), 16, 10, (1.25, 0.8, 0.6))
    for v in d.data.vertices:
        if v.co.z > 0.005:
            v.co.y *= 0.5
            v.co.z += 0.004 * math.sin(v.co.x * 300)
    return join("ingr_dumpling", [d])


@asset("food", col="bbox", interact={"name": "김치", "item": "kimchi"})
def ingr_kimchi():
    """김치 통 (반쯤 찬 투명 용기)."""
    tub = box("tub", (0.20, 0.14, 0.10), (0, 0, 0), mat("tub_clear", color=(0.9, 0.92, 0.95), rough=0.15, alpha=0.4), bevel=0.012, origin="bottom")
    k = _wavy_block("kim", 0.18, 0.12, 0.06, F("kimchi", 0.35), 0.006)
    k.location.z = 0.005
    lid = box("lid", (0.205, 0.145, 0.015), (0, 0, 0.10), mat("lid_red", color=(0.7, 0.1, 0.08), rough=0.4), bevel=0.005, origin="bottom")
    return join("ingr_kimchi", [tub, k, lid])


@asset("food", col="bbox", interact={"name": "공깃밥", "item": "rice"})
def ingr_rice():
    """즉석밥 용기 (뚜껑 반쯤 벗김)."""
    c = box("cont", (0.13, 0.11, 0.04), (0, 0, 0), mat("pp_white", color=(0.92, 0.92, 0.9), rough=0.35), bevel=0.008, origin="bottom")
    r = sphere("rice", 0.06, (0, 0, 0.036), F("rice", 0.6), 16, 8, (1.0, 0.85, 0.25))
    film = box("film", (0.13, 0.06, 0.001), (0, 0.035, 0.041), mat("film_print", color=(0.9, 0.2, 0.15), rough=0.3), origin="bottom")
    return join("ingr_rice", [c, r, film])


@asset("food", col="bbox", interact={"name": "스팸", "item": "spam"})
def ingr_spam():
    """런천미트 캔 (따지 않은 상태)."""
    m = M()
    c = box("can", (0.10, 0.06, 0.055), (0, 0, 0), P("can_spam", 0.3, 0.6), bevel=0.01, segs=3, origin="bottom")
    lid = box("lid", (0.095, 0.055, 0.003), (0, 0, 0.055), m["alu"], bevel=0.004, origin="bottom")
    return join("ingr_spam", [c, lid])


@asset("food", col="bbox", interact={"name": "스팸 조각", "item": "spam_slice"})
def ingr_spam_slice():
    """스팸 깍둑썰기 4조각."""
    sm = F("spam", 0.5)
    p = [box("cube", (0.018, 0.018, 0.012), (-0.015 + (i % 2) * 0.025, -0.012 + (i // 2) * 0.025, 0), sm, bevel=0.002, origin="bottom") for i in range(4)]
    return join("ingr_spam_slice", p)


@asset("food", col="bbox", interact={"name": "마요 소스", "item": "sauce_mayo"})
def ingr_sauce():
    """마요네즈 소스통 (튜브형)."""
    b = lathe("bottle", [(0, 0), (0.03, 0), (0.032, 0.14), (0.02, 0.17), (0.008, 0.18), (0.003, 0.2), (0, 0.2)], (0, 0, 0),
              mat("pe_white", color=(0.95, 0.95, 0.9), rough=0.3), 20)
    cap = cyl("cap", 0.021, 0.025, (0, 0, 0.155), mat("cap_red", color=(0.8, 0.15, 0.1), rough=0.4), 16)
    lab = cyl("label", 0.0315, 0.07, (0, 0, 0.04), P("bottle_sauce"), 20, cap=False)
    return join("ingr_sauce", [b, cap, lab])


@asset("food", col="bbox", interact={"name": "떡", "item": "tteok"})
def ingr_tteok():
    """떡볶이떡 한 줌 (원통형 쌀떡)."""
    tm = F("tteok", 0.3)
    p = [cyl("tt", 0.007, 0.06, (R.uniform(-0.03, 0.03), R.uniform(-0.03, 0.03), 0.007), tm, 10,
             rot=(math.pi / 2, 0, R.uniform(0, 3)), origin="center") for _ in range(9)]
    return join("ingr_tteok", p)


@asset("food", col="bbox", interact={"name": "어묵", "item": "fishcake"})
def ingr_fishcake():
    """사각 어묵 2장."""
    fm = F("fishcake", 0.6)
    a = box("fc1", (0.12, 0.08, 0.004), (0, 0, 0), fm, bevel=0.001, origin="bottom")
    b = box("fc2", (0.12, 0.08, 0.004), (0.01, 0.01, 0.004), fm, bevel=0.001, origin="bottom", rot=(0, 0, 0.2))
    return join("ingr_fishcake", [a, b])


@asset("food", col="bbox", interact={"name": "냉동 감자튀김", "item": "fries_frozen"})
def ingr_fries_frozen():
    """냉동 감자튀김 봉지."""
    b = box("bag", (0.20, 0.07, 0.28), (0, 0, 0), P("bag_fries"), bevel=0.03, segs=3, origin="bottom")
    return join("ingr_fries_frozen", [b])


@asset("food", col="bbox", interact={"name": "냉동 너겟", "item": "nugget_frozen"})
def ingr_nugget_frozen():
    """냉동 치킨너겟 봉지."""
    b = box("bag", (0.20, 0.07, 0.28), (0, 0, 0), P("bag_nugget"), bevel=0.03, segs=3, origin="bottom")
    return join("ingr_nugget_frozen", [b])


@asset("food", col="bbox", interact={"name": "냉동 핫도그", "item": "hotdog_frozen"})
def ingr_hotdog_frozen():
    """냉동 모짜 핫도그 (막대, 서리)."""
    m = M()
    body = sphere("dough", 0.03, (0, 0, 0.03), F("frozen_raw", 0.7), 16, 10, (1, 3.6, 1))
    stick = cyl("stick", 0.004, 0.08, (0, -0.1, 0.03), mat("wood_stick", color=(0.8, 0.7, 0.5), rough=0.8), 8, rot=(math.pi / 2, 0, 0), origin="center")
    return join("ingr_hotdog_frozen", [body, stick])


@asset("food", col="bbox", interact={"name": "콜라", "item": "soda_can"})
def ingr_soda_can():
    """콜라 캔 355ml."""
    m = M()
    c = cyl("can", 0.033, 0.115, (0, 0, 0.004), P("can_cola", 0.3, 0.5), 24, cap=False)
    top = cyl("top", 0.03, 0.004, (0, 0, 0.119), m["alu"], 24)
    bot = cyl("bot", 0.03, 0.004, (0, 0, 0.0), m["alu"], 24)
    tab = box("tab", (0.012, 0.02, 0.001), (0, 0.008, 0.123), m["alu"])
    return join("ingr_soda_can", [c, top, bot, tab])


@asset("food", col="bbox", interact={"name": "얼음", "item": "ice"})
def ingr_ice_scoop():
    """얼음 스쿱 (얼음 몇 조각)."""
    m = M()
    sc = lathe("scoop", [(0, 0), (0.04, 0.0), (0.045, 0.05), (0.043, 0.05), (0.038, 0.004), (0, 0.004)], (0, 0, 0), m["alu"], 16)
    sc.rotation_euler = (math.pi / 2, 0, 0)
    sc.location = (0, 0, 0.045)
    h = cyl("h", 0.012, 0.09, (0, -0.0, 0.045), m["pblack"], 10, rot=(math.pi / 2, 0, 0), origin="bottom")
    p = [sc, h]
    for k in range(5):
        p.append(box("ice", (0.022, 0.022, 0.022), (R.uniform(-0.02, 0.02), 0.025 + R.uniform(0, 0.02), 0.03 + R.uniform(-0.01, 0.01)), M()["ice"], bevel=0.004))
    return join("ingr_ice_scoop", p)


@asset("food", col="bbox", interact={"name": "원두커피", "item": "coffee_beans"})
def ingr_coffee():
    """원두 봉투."""
    b = box("bag", (0.15, 0.08, 0.24), (0, 0, 0), P("bag_coffee"), bevel=0.025, segs=3, origin="bottom")
    return join("ingr_coffee", [b])


@asset("food", col="bbox", interact={"name": "아이스티 분말", "item": "icetea_powder"})
def ingr_icetea_powder():
    """복숭아 아이스티 분말 박스."""
    b = box("box", (0.12, 0.08, 0.17), (0, 0, 0), P("box_icetea"), bevel=0.004, origin="bottom")
    return join("ingr_icetea_powder", [b])


# ---------------------------------------------------------------- cooked / state models
def _noodle_nest(m_, r=0.085, z=0.03, n=70):
    p = []
    for k in range(n):
        a = R.uniform(0, 6.28); rr = R.uniform(0.0, r)
        pts = []
        for t in range(6):
            pts.append((math.cos(a + t * 0.5) * (rr + 0.01 * math.sin(t * 2)), math.sin(a + t * 0.5) * (rr + 0.01 * math.sin(t * 2)), z + R.uniform(0, 0.015)))
        p.append(tube_path("strand", pts, 0.0022, m_, res=3))
    return p


@asset("food", col="bbox", interact={"name": "익은 면", "item": "noodle_cooked"})
def state_noodle_cooked():
    """조리 상태: 익은 면 (풀어진 면발)."""
    return join("state_noodle_cooked", _noodle_nest(F("noodle_cooked", 0.3), 0.06, 0.005, 45))


@asset("food", col="bbox", interact={"name": "반숙 계란", "item": "egg_cooked"})
def state_egg_cooked():
    """조리 상태: 익은 계란 (프라이/수란)."""
    em = mat("fried_egg", image="food/fried_egg_albedo.png", rough=0.4)
    d = cyl("egg", 0.05, 0.006, (0, 0, 0), em, 24)
    decal_uv(d, axis="Z")
    y = sphere("yolk", 0.017, (0, 0, 0.006), mat("yolk", color=(0.98, 0.6, 0.08), rough=0.2), 14, 8, (1, 1, 0.6))
    return join("state_egg_cooked", [d, y])


@asset("food", col="bbox", interact={"name": "계란라면", "item": "dish_egg_ramen"})
def dish_egg_ramen():
    """완성: 계란라면 (그릇 + 국물 + 면 + 계란 + 대파)."""
    import kitchen
    bowl = kitchen.ramen_bowl()
    broth = cyl("broth", 0.088, 0.004, (0, 0, 0.062), F("broth", 0.08), 28)
    p = [bowl, broth] + _noodle_nest(F("noodle_cooked", 0.3), 0.07, 0.06, 40)
    p.append(sphere("egg_white", 0.03, (0.025, -0.02, 0.066), mat("egg_white", color=(0.96, 0.95, 0.9), rough=0.3), 14, 8, (1.3, 1.1, 0.35)))
    p.append(sphere("yolk", 0.014, (0.025, -0.02, 0.07), mat("yolk", color=(0.98, 0.6, 0.08), rough=0.2), 12, 8, (1, 1, 0.6)))
    gm = F("green_onion", 0.4)
    for k in range(10):
        p.append(cyl("pa", 0.005, 0.003, (R.uniform(-0.05, 0.05), R.uniform(-0.05, 0.05), 0.066), gm, 8))
    return join("dish_egg_ramen", p)


@asset("food", col="bbox", interact={"name": "짜파게티", "item": "dish_jjapaghetti"})
def dish_jjapaghetti():
    """완성: 짜파게티."""
    import kitchen
    bowl = kitchen.ramen_bowl()
    return join("dish_jjapaghetti", [bowl] + _noodle_nest(F("jjajang_noodle", 0.3), 0.07, 0.035, 60))


@asset("food", col="bbox", interact={"name": "치즈 불닭볶음면", "item": "dish_buldak"})
def dish_buldak():
    """완성: 치즈 불닭볶음면."""
    import kitchen
    bowl = kitchen.ramen_bowl()
    p = [bowl] + _noodle_nest(F("buldak_noodle", 0.3), 0.07, 0.035, 60)
    p.append(box("cheese_melt", (0.07, 0.07, 0.004), (0, 0, 0.07), F("cheese", 0.3), bevel=0.01, rot=(0.1, 0.05, 0.5)))
    return join("dish_buldak", p)


@asset("food", col="bbox", interact={"name": "김치볶음밥", "item": "dish_kimchi_rice"})
def dish_kimchi_rice():
    """완성: 김치볶음밥 + 계란 프라이."""
    import kitchen
    pl = kitchen.plate()
    mound = sphere("rice", 0.08, (0, 0, 0.01), F("kimchi_rice", 0.5), 20, 10, (1, 1, 0.45))
    egg = state_egg_cooked(); egg.location = (0.005, 0, 0.042)
    return join("dish_kimchi_rice", [pl, mound, egg])


@asset("food", col="bbox", interact={"name": "스팸마요덮밥", "item": "dish_spam_mayo"})
def dish_spam_mayo():
    """완성: 스팸마요덮밥."""
    import kitchen
    bowl = kitchen.ramen_bowl()
    rice = sphere("rice", 0.08, (0, 0, 0.05), F("rice", 0.6), 20, 10, (1, 1, 0.3))
    p = [bowl, rice]
    sm = F("spam", 0.5)
    for k in range(10):
        p.append(box("sp", (0.016, 0.016, 0.012), (R.uniform(-0.05, 0.05), R.uniform(-0.05, 0.05), 0.068), sm, bevel=0.002))
    p.append(sphere("egg_scr", 0.04, (0.02, 0.01, 0.07), mat("scrambled", color=(0.98, 0.82, 0.3), rough=0.6), 12, 8, (1.4, 1, 0.25)))
    p.append(tube_path("mayo", [(-0.06, -0.03, 0.08), (-0.02, 0.02, 0.082), (0.02, -0.03, 0.082), (0.06, 0.02, 0.08)], 0.003, mat("mayo", color=(0.97, 0.95, 0.85), rough=0.3)))
    return join("dish_spam_mayo", p)


@asset("food", col="bbox", interact={"name": "떡볶이", "item": "dish_tteokbokki"})
def dish_tteokbokki():
    """완성: 떡볶이."""
    import kitchen
    pl = kitchen.plate()
    sauce = cyl("sauce", 0.1, 0.006, (0, 0, 0.012), F("tteokbokki_sauce", 0.15), 24)
    p = [pl, sauce]
    tm = F("tteok", 0.25)
    for k in range(12):
        p.append(cyl("tt", 0.008, 0.06, (R.uniform(-0.06, 0.06), R.uniform(-0.06, 0.06), 0.022), tm, 10, rot=(math.pi / 2, 0, R.uniform(0, 3)), origin="center"))
    p.append(box("fc", (0.06, 0.03, 0.004), (0.02, 0.03, 0.025), F("fishcake", 0.4), rot=(0.2, 0.1, 0.6)))
    return join("dish_tteokbokki", p)


@asset("food", col="bbox", interact={"name": "감자튀김·너겟", "item": "dish_fries_nugget"})
def dish_fries_nugget():
    """완성(가열): 감자튀김 + 너겟 + 소스."""
    import kitchen
    pl = kitchen.plate()
    gm = F("fried_golden", 0.55)
    p = [pl]
    for k in range(22):
        p.append(box("fry", (0.009, 0.06, 0.009), (R.uniform(-0.06, 0.02), R.uniform(-0.05, 0.05), 0.02 + R.uniform(0, 0.02)), gm, rot=(R.uniform(-.3, .3), R.uniform(-.3, .3), R.uniform(0, 3))))
    for k in range(5):
        n_ = sphere("nug", 0.02, (0.05 + R.uniform(-0.01, 0.02), R.uniform(-0.05, 0.05), 0.022), gm, 10, 6, (1.3, 1, 0.55))
        for v in n_.data.vertices:
            v.co *= R.uniform(0.85, 1.1)
        p.append(n_)
    p.append(cyl("ketchup_cup", 0.02, 0.02, (0.07, 0.07, 0.012), mat("cup_white", color=(.95, .95, .95), rough=.3), 14))
    p.append(cyl("ketchup", 0.018, 0.004, (0.07, 0.07, 0.03), F("ketchup", 0.2), 14))
    return join("dish_fries_nugget", p)


@asset("food", col="bbox", interact={"name": "핫도그", "item": "dish_hotdog"})
def dish_hotdog():
    """완성(가열): 핫도그 + 케첩."""
    m = M()
    body = sphere("dough", 0.032, (0, 0, 0.032), F("fried_golden", 0.55), 16, 10, (1, 3.6, 1))
    stick = cyl("stick", 0.004, 0.08, (0, -0.1, 0.032), mat("wood_stick", color=(0.8, 0.7, 0.5), rough=0.8), 8, rot=(math.pi / 2, 0, 0), origin="center")
    k = tube_path("ketchup", [(0.0, -0.09, 0.064), (0.012, -0.04, 0.066), (-0.012, 0.0, 0.066), (0.012, 0.04, 0.066), (0, 0.09, 0.064)], 0.003, F("ketchup", 0.2))
    paper = box("paper", (0.09, 0.24, 0.001), (0, 0, 0), m["paper"], origin="bottom")
    return join("dish_hotdog", [paper, body, stick, k])


def _cup_drink(name, liquid_m, ice=True, fill=0.11):
    import kitchen
    cup = kitchen.plastic_cup()
    p = [cup]
    if liquid_m is not None:
        p.append(lathe("liquid", [(0, 0.003), (0.031, 0.003), (0.031 + 0.014 * fill / 0.13, fill), (0, fill)], (0, 0, 0), liquid_m, 20, close_top=True))
    if ice:
        for k in range(6):
            p.append(box("ice", (0.022, 0.022, 0.022), (R.uniform(-0.02, 0.02), R.uniform(-0.02, 0.02), (fill or 0.06) - 0.015 + R.uniform(-0.02, 0.01)), M()["ice"], bevel=0.004, rot=(R.uniform(0, 1), R.uniform(0, 1), 0)))
    return join(name, p)


@asset("food", col="bbox", interact={"name": "얼음 컵", "item": "cup_ice"})
def state_cup_ice():
    """조리 상태: 빈 컵 → 얼음 컵."""
    return _cup_drink("state_cup_ice", None, True, 0.07)


@asset("food", col="bbox", interact={"name": "아이스 아메리카노", "item": "drink_americano"})
def drink_americano():
    """완성: 아이스 아메리카노."""
    return _cup_drink("drink_americano", mat("americano", color=(0.08, 0.04, 0.02), rough=0.05, alpha=0.9), True, 0.11)


@asset("food", col="bbox", interact={"name": "복숭아 아이스티", "item": "drink_icetea"})
def drink_icetea():
    """완성: 복숭아 아이스티."""
    return _cup_drink("drink_icetea", mat("icetea_liq", color=(0.75, 0.35, 0.08), rough=0.05, alpha=0.8), True, 0.11)


@asset("food", col="bbox", interact={"name": "라면 정식", "item": "dish_ramen_set"})
def dish_ramen_set():
    """완성: 라면 정식 (계란라면 + 공깃밥 + 김치)."""
    import kitchen
    r = dish_egg_ramen(); r.location = (-0.07, 0, 0)
    rb = lathe("rice_bowl", [(0, 0), (0.03, 0), (0.055, 0.05), (0.052, 0.05), (0.028, 0.006), (0, 0.006)], (0.12, 0.02, 0), mat("melamine_white", color=(.9, .89, .85), rough=.25), 24)
    rice = sphere("rice", 0.05, (0.12, 0.02, 0.045), F("rice", 0.6), 16, 8, (1, 1, 0.4))
    kd = lathe("kimchi_dish", [(0, 0), (0.035, 0), (0.045, 0.015), (0.042, 0.016), (0.033, 0.004), (0, 0.004)], (0.12, -0.09, 0), mat("melamine_white", color=(.9, .89, .85), rough=.25), 20)
    km = sphere("kimchi", 0.032, (0.12, -0.09, 0.012), F("kimchi", 0.35), 12, 6, (1, 1, 0.4))
    return join("dish_ramen_set", [r, rb, rice, kd, km])


@asset("food", col="bbox", interact={"name": "끓는 냄비", "item": "pot_boiling"})
def state_pot_boiling():
    """조리 상태: 냄비 속 끓는 물 + 면 (수증기는 게임에서 파티클)."""
    import kitchen
    pot = kitchen.ramen_pot()
    water = cyl("water", 0.088, 0.003, (0, 0, 0.06), F("broth", 0.05), 28)
    bub = [sphere("bubble", 0.006, (R.uniform(-0.06, 0.06), R.uniform(-0.06, 0.06), 0.064), M()["water"], 8, 6, (1, 1, 0.5)) for _ in range(14)]
    return join("state_pot_boiling", [pot, water] + _noodle_nest(F("noodle_cooked", 0.3), 0.06, 0.05, 30) + bub)


# ---------------------------------------------------------------- Phase 4 extra ingredients
@asset("food", col="bbox", interact={"name": "짜장라면 봉지", "item": "noodle_jjapa"})
def ingr_jjapa_pack():
    """짜장라면 봉지."""
    b = box("pack", (0.17, 0.13, 0.045), (0, 0, 0), P("pkg_jjapa"), bevel=0.02, segs=3, origin="bottom")
    decal_uv(b, axis="Z")
    return join("ingr_jjapa_pack", [b])


@asset("food", col="bbox", interact={"name": "불꽃볶음면 봉지", "item": "noodle_buldak"})
def ingr_buldak_pack():
    """불꽃볶음면 봉지."""
    b = box("pack", (0.17, 0.13, 0.045), (0, 0, 0), P("pkg_buldak"), bevel=0.02, segs=3, origin="bottom")
    decal_uv(b, axis="Z")
    return join("ingr_buldak_pack", [b])


def _sachet(name, tex):
    b = box("sachet", (0.06, 0.08, 0.008), (0, 0, 0), P(tex), bevel=0.002, origin="bottom")
    decal_uv(b, axis="Z")
    return join(name, [b])


@asset("food", col="bbox", interact={"name": "짜장소스", "item": "jjapa_sauce"})
def ingr_jjapa_sauce():
    """짜장 분말소스 봉지."""
    return _sachet("ingr_jjapa_sauce", "pkg_jjapa_sauce")


@asset("food", col="bbox", interact={"name": "불꽃소스", "item": "buldak_sauce"})
def ingr_buldak_sauce():
    """불닭 액상소스 봉지."""
    return _sachet("ingr_buldak_sauce", "pkg_buldak_sauce")


@asset("food", col="bbox", interact={"name": "떡볶이소스", "item": "tteok_sauce"})
def ingr_tteok_sauce():
    """떡볶이 고추장 소스 봉지."""
    return _sachet("ingr_tteok_sauce", "pkg_tteok_sauce")


@asset("food", col="bbox", interact={"name": "케첩", "item": "ketchup"})
def ingr_ketchup():
    """케첩 튜브 병."""
    b = lathe("bottle", [(0, 0), (0.03, 0), (0.032, 0.14), (0.02, 0.17), (0.008, 0.18), (0.003, 0.2), (0, 0.2)], (0, 0, 0),
              mat("pe_red", color=(0.72, 0.08, 0.06), rough=0.3), 20)
    cap = cyl("cap", 0.021, 0.025, (0, 0, 0.155), mat("cap_white", color=(0.92, 0.92, 0.9), rough=0.4), 16)
    lab = cyl("label", 0.0315, 0.07, (0, 0, 0.04), P("bottle_ketchup"), 20, cap=False)
    return join("ingr_ketchup", [b, cap, lab])
