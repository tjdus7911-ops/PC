"""화장실·흡연실·창고·전기실·출입구 에셋 + 문."""
import math, random
from bl import *  # noqa
from kit import asset
import hall

R = random.Random(41)


# ---------------------------------------------------------------- toilet / smoking
@asset("rooms", col="bbox", interact={"name": "세면대"})
def wash_basin():
    """벽걸이 도기 세면대 (물때, 수전, 배수 트랩)."""
    m = M()
    cer = mat("ceramic_stained", "ceramic_white", size=0.5, rough=0.15)
    body = box("body", (0.55, 0.42, 0.16), (0, 0, 0.66), cer, bevel=0.04, segs=4, origin="bottom")
    bowl = sphere("bowl", 0.17, (0, -0.02, 0.83), M()["black"], 20, 10, (1.2, 0.95, 0.55))
    bowl.data.materials.clear(); bowl.data.materials.append(cer)
    for v in bowl.data.vertices:
        if v.co.z > 0:
            v.co.z = 0
    p = [body, bowl]
    p.append(cyl("faucet", 0.018, 0.10, (0, 0.15, 0.82), m["steel"], 14))
    p.append(cyl("spout", 0.01, 0.10, (0, 0.15, 0.91), m["steel"], 10, rot=(math.pi / 2, 0, 0)))
    p.append(cyl("handle", 0.022, 0.02, (0, 0.15, 0.92), m["steel"], 12))
    p.append(cyl("trap", 0.02, 0.5, (0, 0.05, 0.18), m["steel"], 12))
    p.append(box("stain", (0.25, 0.01, 0.08), (0, -0.213, 0.72), mat("rust_stain", color=(0.55, 0.35, 0.15), rough=0.5, alpha=0.45)))
    return join("wash_basin", p)


@asset("rooms", col="bbox", interact={"name": "거울"})
def mirror():
    """화장실 거울 (실제 반사 재질, 가장자리 산화)."""
    m = M()
    fr = box("frame", (0.62, 0.02, 0.82), (0, 0.01, 0), m["alu"], bevel=0.005, origin="bottom")
    gl = plane("glass", 0.58, 0.78, (0, -0.001, 0.41), m["mirror"])
    gl["mirror"] = True
    sp = box("spots", (0.58, 0.002, 0.10), (0, -0.003, 0.03), mat("mirror_rot", color=(0.2, 0.18, 0.15), rough=0.6, alpha=0.4), origin="bottom")
    return join("mirror", [fr, gl, sp])


@asset("rooms", col="bbox", interact={"name": "변기"})
def toilet():
    """양변기 (물탱크, 시트, 커버)."""
    m = M()
    cer = mat("ceramic_stained", "ceramic_white", size=0.5, rough=0.15)
    base = lathe("base", [(0.0, 0), (0.13, 0), (0.12, 0.25), (0.19, 0.38), (0.0, 0.38)], (0, -0.05, 0), cer, 28)
    base.scale = (1.0, 1.35, 1)
    seat = torus("seat", 0.15, 0.022, (0, -0.07, 0.40), mat("seat_white", color=(0.92, 0.9, 0.86), rough=0.4), 28, 8)
    seat.scale = (1, 1.3, 0.6)
    lid = box("lid", (0.36, 0.06, 0.40), (0, 0.17, 0.42), mat("seat_white", color=(0.92, 0.9, 0.86), rough=0.4), bevel=0.03, segs=3, origin="bottom", rot=(math.radians(-10), 0, 0))
    tank = box("tank", (0.42, 0.18, 0.36), (0, 0.24, 0.40), cer, bevel=0.03, segs=3, origin="bottom")
    tlid = box("tank_lid", (0.44, 0.20, 0.03), (0, 0.24, 0.76), cer, bevel=0.01, origin="bottom")
    btn = box("flush", (0.05, 0.02, 0.02), (0.14, 0.14, 0.7), m["steel"], bevel=0.004)
    return join("toilet", [base, seat, lid, tank, tlid, btn])


@asset("rooms", col=None, interact={"name": "화장실 칸"})
def toilet_stall():
    """화장실 칸막이 1칸 (측판, 기둥, 상부 레일, 경첩). 폭 0.9m, 깊이 1.4m. 문은 toilet_stall_door (따로 여닫음)."""
    m = M()
    pm = mat("stall_panel", "formica_white", size=1.0, color=(0.75, 0.72, 0.66), rough=0.45)
    p = [box("side", (0.03, 1.4, 1.85), (0.45, 0, 0.15), pm, bevel=0.004, origin="bottom"),
         box("leg", (0.04, 0.04, 0.15), (0.45, -0.68, 0), m["steel"], origin="bottom"),
         box("pilaster", (0.15, 0.03, 1.85), (0.37, -0.7, 0.15), pm, origin="bottom"),
         box("headrail", (0.9, 0.04, 0.04), (0, -0.7, 2.0), m["alu"], origin="bottom")]
    for z in (0.4, 1.6):
        p.append(box("hinge", (0.02, 0.04, 0.08), (-0.43, -0.7, z), m["steel"]))
    p.append(box("hook", (0.02, 0.04, 0.05), (0.43, 0.2, 1.6), m["steel"]))
    p.append(box("graffiti", (0.002, 0.35, 0.15), (0.433, 0.1, 1.2), mat("pen_marks", color=(0.15, 0.15, 0.25), rough=0.7, alpha=0.35)))
    return join("toilet_stall", p)


@asset("rooms", col="bbox", interact={"name": "화장실 칸 문"})
def toilet_stall_door():
    """화장실 칸 문 (원점 = 경첩). 닫힌 상태에서 +X 로 0.72m, 잠금 표시창(빨강/초록)."""
    m = M()
    pm = mat("stall_panel", "formica_white", size=1.0, color=(0.75, 0.72, 0.66), rough=0.45)
    p = [box("door", (0.72, 0.025, 1.65), (0.36, 0, 0.25), pm, bevel=0.004, origin="bottom"),
         box("lock", (0.05, 0.03, 0.04), (0.64, -0.02, 1.03), m["steel"]),
         box("lock_in", (0.05, 0.03, 0.04), (0.64, 0.02, 1.03), m["steel"]),
         box("scuff", (0.5, 0.002, 0.2), (0.36, -0.014, 0.3), mat("stall_scuff", color=(0.3, 0.27, 0.22), rough=0.8, alpha=0.3), origin="bottom")]
    return join("toilet_stall_door", p)


@asset("rooms", col="bbox", interact={"name": "휴지통"})
def toilet_bin():
    """화장실 페달 휴지통."""
    m = M()
    b = lathe("bin", [(0, 0), (0.12, 0), (0.125, 0.33), (0, 0.33)], (0, 0, 0), m["steel"], 20)
    lid = lathe("lid", [(0.127, 0.33), (0.127, 0.35), (0.1, 0.37), (0, 0.37)], (0, 0, 0), m["steel"], 20, close_bottom=False)
    ped = box("pedal", (0.08, 0.06, 0.015), (0, -0.14, 0.02), m["pblack"], bevel=0.004)
    return join("toilet_bin", [b, lid, ped])


@asset("rooms", col="bbox", interact={"name": "재떨이"})
def standing_ashtray():
    """흡연실 스탠드 재떨이 (원통 + 상부 모래 접시, 꽁초)."""
    m = M()
    p = [cyl("body", 0.13, 0.78, (0, 0, 0.02), m["pblack"], 24, r2=0.11),
         cyl("foot", 0.16, 0.02, (0, 0, 0), m["mdark"], 24),
         cyl("dish", 0.13, 0.03, (0, 0, 0.80), m["steel"], 24),
         cyl("sand", 0.12, 0.005, (0, 0, 0.825), mat("ash_sand", color=(0.45, 0.42, 0.38), rough=0.95), 24)]
    bm_ = mat("butt", color=(0.9, 0.85, 0.75), rough=0.8)
    for k in range(12):
        a = R.uniform(0, 6.28); r = R.uniform(0, 0.1)
        p.append(cyl("butt", 0.004, 0.03, (math.cos(a) * r, math.sin(a) * r, 0.832), bm_, 8, rot=(R.uniform(1.2, 1.6), 0, R.uniform(0, 3)), origin="center"))
    return join("standing_ashtray", p)


@asset("rooms", col=None, interact={"name": "환풍기"})
def exhaust_fan():
    """벽 매립 환풍기 (그릴, 날개, 기름때)."""
    m = M()
    p = [box("frame", (0.32, 0.12, 0.32), (0, 0.06, 0), m["pbeige"], bevel=0.01, origin="bottom"),
         cyl("hub", 0.03, 0.04, (0, 0.03, 0.16), m["pgrey"], 16, rot=(math.pi / 2, 0, 0), origin="center")]
    for k in range(5):
        p.append(box("blade", (0.05, 0.005, 0.12), (math.cos(k * 1.256) * 0.06, 0.02, 0.16 + math.sin(k * 1.256) * 0.06), m["pgrey"],
                     rot=(0, k * 1.256 + 1.57, 0)))
    for i in range(9):
        p.append(box("grille", (0.3, 0.008, 0.006), (0, -0.002, 0.02 + i * 0.035), mat("grease_grey", color=(0.45, 0.42, 0.36), rough=0.6)))
    return join("exhaust_fan", p)


@asset("rooms", col="bbox", interact={"name": "핸드 드라이어"})
def hand_dryer():
    """핸드 드라이어."""
    m = M()
    return join("hand_dryer", [box("body", (0.26, 0.17, 0.30), (0, 0, 0), m["pwhite"], bevel=0.04, segs=3, origin="bottom"),
                                box("nozzle", (0.10, 0.08, 0.04), (0, -0.04, -0.03), m["pgrey"], bevel=0.01, origin="bottom")])


@asset("rooms", col="bbox", interact={"name": "물비누"})
def soap_dispenser():
    """벽걸이 물비누 디스펜서."""
    m = M()
    return join("soap_dispenser", [box("body", (0.11, 0.09, 0.2), (0, 0, 0), m["pwhite"], bevel=0.02, origin="bottom"),
                                   box("window", (0.06, 0.005, 0.08), (0, -0.046, 0.08), mat("soap_pink", color=(0.9, 0.55, 0.6), rough=0.2, alpha=0.7), origin="bottom"),
                                   box("push", (0.07, 0.03, 0.03), (0, -0.04, 0.02), m["pgrey"], bevel=0.008)])


@asset("rooms", col="bbox", interact={"name": "대걸레"})
def mop_bucket():
    """청소용 대걸레 + 짤순이 양동이."""
    m = M()
    bucket = box("bucket", (0.42, 0.28, 0.32), (0, 0, 0.05), mat("bucket_yellow", color=(0.85, 0.65, 0.1), rough=0.5), bevel=0.04, segs=3, origin="bottom")
    wr = box("wringer", (0.2, 0.26, 0.12), (0.1, 0, 0.36), m["pgrey"], bevel=0.02, origin="bottom")
    water = box("water", (0.36, 0.22, 0.005), (0, 0, 0.3), mat("dirty_water", color=(0.35, 0.32, 0.25), rough=0.05, alpha=0.8), origin="bottom")
    stick = cyl("stick", 0.012, 1.3, (-0.08, 0, 0.12), m["alu"], 10, rot=(0, math.radians(8), 0))
    head = box("mop", (0.12, 0.12, 0.15), (-0.08, 0, 0.1), mat("mop_cotton", color=(0.7, 0.68, 0.62), rough=0.95), bevel=0.03, segs=2, origin="bottom")
    wheels = [cyl("w", 0.025, 0.02, (sx, sy, 0.025), m["pblack"], 10, rot=(0, math.pi / 2, 0), origin="center") for sx in (-0.17, 0.17) for sy in (-0.1, 0.1)]
    return join("mop_bucket", [bucket, wr, water, stick, head] + wheels)


@asset("rooms", col="bbox", interact={"name": "세정제"})
def spray_bottle():
    """락스/세정제 스프레이 병."""
    m = M()
    b = lathe("bottle", [(0, 0), (0.04, 0), (0.042, 0.18), (0.02, 0.21), (0, 0.21)], (0, 0, 0), mat("pe_blue", color=(0.2, 0.4, 0.75), rough=0.3), 18)
    h = box("trigger", (0.03, 0.07, 0.06), (0, -0.02, 0.21), m["pwhite"], bevel=0.01, origin="bottom")
    return join("spray_bottle", [b, h])


@asset("rooms", col="bbox", interact={"name": "휴지걸이"})
def toilet_paper_holder():
    """점보롤 휴지걸이."""
    m = M()
    return join("toilet_paper_holder", [box("case", (0.30, 0.13, 0.30), (0, 0, 0), m["pgrey"], bevel=0.03, origin="bottom"),
                                        cyl("roll", 0.12, 0.09, (0, -0.0, 0.15), m["pwhite"], 24, rot=(0, math.pi / 2, 0), origin="center")])


@asset("rooms", col="bbox", interact={"name": "점보롤 휴지"})
def toilet_roll():
    """비닐 포장된 점보롤 휴지 (창고 보관분)."""
    m = M()
    paper = mat("roll_paper", color=(0.9, 0.89, 0.85), rough=0.9)
    outer = cyl("roll", 0.12, 0.09, (0, 0, 0), paper, 28)
    core = cyl("core", 0.035, 0.092, (0, 0, -0.001), mat("roll_core", color=(0.55, 0.42, 0.28), rough=0.85), 14)
    wrap = cyl("wrap", 0.123, 0.07, (0, 0, 0.01), mat("roll_wrap", color=(0.85, 0.9, 0.95), rough=0.2, alpha=0.35), 28)
    return join("toilet_roll", [outer, core, wrap])


@asset("rooms", col="bbox", interact={"name": "고장 장비 수거함"})
def broken_parts_box():
    """카운터 하부 선반의 고장 장비 수거 상자 (라벨 부착, 뚜껑 없음)."""
    m = M()
    W, D, H = 0.34, 0.26, 0.2
    p = [box("bottom", (W, D, 0.006), (0, 0, 0), m["cardboard"], origin="bottom")]
    for sx in (-1, 1):
        p.append(box("side", (0.006, D, H), (sx * W / 2, 0, 0), m["cardboard"], origin="bottom"))
    for sy in (-1, 1):
        p.append(box("end", (W, 0.006, H), (0, sy * D / 2, 0), m["cardboard"], origin="bottom"))
    p.append(plane("label", 0.22, 0.11, (0, -D / 2 - 0.004, 0.11), mat("label_broken", image="food/label_broken.png", rough=0.7), rot=(math.pi / 2, 0, 0)))
    # a tangle of dead cables inside
    p.append(tube_path("dead_cable", [(-0.1, -0.05, 0.03), (0.0, 0.06, 0.05), (0.09, -0.03, 0.04), (0.05, 0.08, 0.08)], 0.004, m["cable"]))
    return join("broken_parts_box", p)


@asset("rooms", col="bbox", interact={"name": "행주"})
def cleaning_rag():
    """접힌 극세사 행주 (좌석 정리용)."""
    cloth = mat("rag_microfiber", color=(0.2, 0.38, 0.58), rough=0.98)
    rr = random.Random(9)
    layers = []
    for i in range(3):          # folded in three: thin layers, slightly offset, wrinkled
        l = box("rag_%d" % i, (0.2 - 0.004 * i, 0.135, 0.004), (rr.uniform(-0.004, 0.004), rr.uniform(-0.003, 0.003), 0.0045 * i), cloth, bevel=0.0018, segs=1, origin="bottom")
        sub = l.modifiers.new("s", "SUBSURF"); sub.levels = 3; sub.subdivision_type = "SIMPLE"   # keep the corners square
        bpy.context.view_layer.objects.active = l
        bpy.ops.object.modifier_apply(modifier="s")
        for v in l.data.vertices:
            v.co.z += 0.0015 * math.sin(v.co.x * 55 + i) * math.cos(v.co.y * 40) + rr.uniform(-0.0006, 0.0006)
        layers.append(l)
    fold = cyl("fold", 0.0065, 0.196, (0, 0.0665, 0.0068), cloth, 12, rot=(0, math.pi / 2, 0), origin="center")   # rounded folded edge
    return join("cleaning_rag", layers + [fold])


# ---------------------------------------------------------------- storage / electrical
@asset("rooms", col="bbox", interact={"name": "종이상자"})
def cardboard_box():
    """종이 상자 (테이프, 약간 찌그러짐)."""
    m = M()
    b = box("box", (0.45, 0.35, 0.32), (0, 0, 0), m["cardboard"], bevel=0.004, origin="bottom")
    for v in b.data.vertices:
        if v.co.z > 0.3:
            v.co.x *= R.uniform(0.97, 1.0)
    flap = box("flap", (0.45, 0.17, 0.004), (0, -0.25, 0.30), m["cardboard"], rot=(math.radians(-30), 0, 0))
    return join("cardboard_box", [b, flap])


@asset("rooms", col="bbox", interact={"name": "종이상자"})
def cardboard_box_small():
    """작은 종이 상자 (닫힘)."""
    m = M()
    return join("cardboard_box_small", [box("box", (0.32, 0.25, 0.22), (0, 0, 0), m["cardboard"], bevel=0.004, origin="bottom")])


@asset("rooms", col="bbox", interact={"name": "고장 난 컴퓨터"})
def old_crt_monitor():
    """오래된 CRT 모니터 (누렇게 변색, 깨진 화면)."""
    m = M()
    p = [box("front", (0.40, 0.08, 0.36), (0, -0.16, 0.02), m["pbeige"], bevel=0.02, origin="bottom"),
         box("tube", (0.34, 0.30, 0.30), (0, 0.02, 0.05), m["pbeige"], bevel=0.05, segs=3, origin="bottom"),
         box("screen", (0.31, 0.01, 0.24), (0, -0.20, 0.08), mat("crt_glass", color=(0.07, 0.08, 0.08), rough=0.08), origin="bottom"),
         box("crack", (0.12, 0.002, 0.004), (0.03, -0.206, 0.2), mat("crack_white", color=(.8, .8, .8)), rot=(0, 0.6, 0)),
         box("stand", (0.24, 0.24, 0.02), (0, -0.02, 0), m["pbeige"], bevel=0.01, origin="bottom")]
    return join("old_crt_monitor", p)


@asset("rooms", col="bbox", interact={"name": "고장 난 본체"})
def old_pc_case():
    """구형 베이지 데스크톱 본체 (가로형)."""
    m = M()
    p = [box("case", (0.42, 0.42, 0.15), (0, 0, 0), m["pbeige"], bevel=0.008, origin="bottom"),
         box("bay1", (0.15, 0.005, 0.04), (-0.08, -0.212, 0.09), m["pbeige"], origin="bottom"),
         box("bay2", (0.10, 0.005, 0.025), (-0.08, -0.212, 0.04), m["pgrey"], origin="bottom"),
         box("btn", (0.03, 0.005, 0.02), (0.15, -0.212, 0.06), m["pgrey"], origin="bottom")]
    return join("old_pc_case", p)


@asset("rooms", col="bbox", interact={"name": "하드디스크", "clue": True})
def hard_disk():
    """3.5인치 하드디스크 (스토리 단서: 화재 당시 원본 이용 기록)."""
    m = M()
    p = [box("body", (0.102, 0.147, 0.026), (0, 0, 0), m["alu"], bevel=0.003, origin="bottom"),
         box("label", (0.08, 0.09, 0.001), (0, 0.01, 0.026), mat("hdd_label", color=(0.85, 0.85, 0.8), rough=0.5), origin="bottom"),
         box("pcb", (0.09, 0.12, 0.004), (0, 0, -0.004), mat("pcb_green", color=(0.05, 0.25, 0.12), rough=0.5), origin="bottom"),
         box("soot", (0.06, 0.05, 0.0012), (0.02, -0.04, 0.026), mat("soot", color=(0.05, 0.05, 0.05), rough=0.9, alpha=0.7), origin="bottom")]
    ob = join("hard_disk", p)
    set_origin_bottom(ob)
    return ob


@asset("rooms", col="bbox", interact={"name": "낡은 업무수첩", "clue": True})
def old_notebook():
    """그을린 낡은 업무수첩 (과거 알바생 기록)."""
    m = M()
    cv = mat("old_cover", color=(0.22, 0.16, 0.12), rough=0.85)
    p = [box("cover", (0.15, 0.21, 0.018), (0, 0, 0), cv, bevel=0.004, origin="bottom"),
         box("pages", (0.142, 0.2, 0.012), (0.003, 0, 0.003), m["paper"], origin="bottom"),
         box("burn", (0.05, 0.06, 0.0015), (0.05, 0.07, 0.018), mat("soot", color=(0.05, 0.05, 0.05), rough=0.9, alpha=0.7), origin="bottom")]
    return join("old_notebook", p)


@asset("rooms", col="bbox", interact={"name": "사진", "clue": True})
def old_photo():
    """액자에 든 단체 사진 (2016년 손님들 — 얼굴은 게임에서 텍스처 교체)."""
    m = M()
    ph = mat("photo_faded", color=(0.62, 0.55, 0.45), rough=0.3)
    p = [box("frame", (0.20, 0.015, 0.15), (0, 0, 0), mat("frame_brown", color=(0.28, 0.2, 0.13), rough=0.6), bevel=0.004, origin="bottom"),
         box("photo", (0.17, 0.003, 0.12), (0, -0.008, 0.015), ph, origin="bottom"),
         box("glass", (0.17, 0.002, 0.12), (0, -0.011, 0.015), m["glass"], origin="bottom"),
         box("stand", (0.03, 0.08, 0.10), (0, 0.04, 0), mat("frame_brown", color=(0.28, 0.2, 0.13)), rot=(math.radians(20), 0, 0), origin="bottom")]
    return join("old_photo", p)


@asset("rooms", col="bbox", interact={"name": "서류 더미", "clue": True})
def document_stack():
    """서류 더미 + 클립보드 (화재 관련 서류 포함)."""
    m = M()
    p = []
    for i in range(14):
        p.append(box("sheet", (0.21, 0.297, 0.0015), (R.uniform(-0.008, 0.008), R.uniform(-0.008, 0.008), i * 0.0018), m["paper"], origin="bottom", rot=(0, 0, R.uniform(-0.06, 0.06))))
    p.append(box("folder", (0.23, 0.31, 0.003), (0.01, 0, 0.026), mat("folder_blue", color=(0.2, 0.3, 0.5), rough=0.6), origin="bottom", rot=(0, 0, 0.08)))
    return join("document_stack", p)


@asset("rooms", col="bbox", interact={"name": "손전등", "item": "flashlight"})
def flashlight():
    """손전등 (고무 그립, 렌즈)."""
    m = M()
    body = lathe("fl", [(0, 0), (0.016, 0), (0.017, 0.12), (0.025, 0.15), (0.026, 0.19), (0, 0.19)], (0, 0, 0), m["pblack"], 20, close_top=True)
    body.rotation_euler = (math.pi / 2, 0, 0)
    body.location = (0, 0.095, 0.026)
    lens = cyl("lens", 0.022, 0.003, (0, -0.096, 0.026), mat("lens", color=(0.9, 0.9, 0.85), rough=0.05, emission=(0.6, 0.6, 0.5), strength=0.3), 20, rot=(math.pi / 2, 0, 0), origin="center")
    sw = box("switch", (0.012, 0.02, 0.008), (0, 0.02, 0.043), m["rubber"], bevel=0.003)
    return join("flashlight", [body, lens, sw])


@asset("rooms", col="bbox", interact={"name": "배전반"})
def distribution_board():
    """벽부형 배전반 (차단기 열, 반쯤 열린 문, 경고 표지)."""
    m = M()
    W, D, H = 0.6, 0.2, 0.9
    p = [box("cab", (W, D, H), (0, 0, 0), m["mgrey"], bevel=0.006, origin="bottom"),
         box("inner", (W - 0.06, 0.01, H - 0.06), (0, -D / 2 + 0.002, 0.03), m["mdark"], origin="bottom")]
    for r in range(4):
        for c in range(10):
            p.append(box("breaker", (0.04, 0.05, 0.09), (-0.22 + c * 0.049, -D / 2 - 0.02, 0.10 + r * 0.19), m["pblack"], bevel=0.003, origin="bottom"))
            p.append(box("toggle", (0.012, 0.025, 0.02), (-0.22 + c * 0.049, -D / 2 - 0.05, 0.14 + r * 0.19), m["pwhite"] if (r * 10 + c) % 7 else m["led_red"], bevel=0.002))
    door = box("door", (W, 0.02, H), (0, 0, 0), m["mgrey"], bevel=0.006, origin="bottom")
    door.location = (W / 2 + 0.01, -D / 2 - 0.02 - W / 2 * 0, 0)
    door.rotation_euler = (0, 0, math.radians(-110))
    door.location = (W / 2 + math.cos(math.radians(-110)) * -W / 2 * 0, -D / 2, 0)
    for v in door.data.vertices:
        v.co.x += W / 2
    door.location = (-W / 2, -D / 2 - 0.01, 0)
    door.rotation_euler = (0, 0, math.radians(110))
    p.append(door)
    warn = mat("sign_electric_small", image="signs/electric.png", rough=0.5)
    p.append(plane("warn", 0.18, 0.12, (0.2, -D / 2 - 0.001, H - 0.12), warn))
    return join("distribution_board", p)


@asset("rooms", col=None)
def wire_bundle():
    """천장·벽을 타는 낡은 전선 다발."""
    m = M()
    p = []
    for k in range(5):
        pts = [(0, k * 0.012, 0), (0.6, k * 0.012, 0.05 + R.uniform(-0.03, 0.03)), (1.2, k * 0.012, -0.08 + R.uniform(-0.05, 0.05)), (1.8, k * 0.012, 0.0)]
        p.append(tube_path("wire", pts, 0.005, m["cable"] if k % 2 else m["cable_grey"]))
    for x in (0.3, 0.9, 1.5):
        p.append(box("clip", (0.03, 0.08, 0.02), (x, 0.025, 0.04), m["pwhite"]))
    return join("wire_bundle", p)


@asset("rooms", col="bbox", interact={"name": "철제 선반"})
def metal_shelf():
    """녹슨 앵글 철제 선반 (창고)."""
    m = M()
    W, D, H = 1.2, 0.5, 2.0
    p = []
    for sx in (-W / 2, W / 2):
        for sy in (-D / 2, D / 2):
            p.append(box("angle", (0.04, 0.04, H), (sx, sy, 0), m["rusty"], origin="bottom"))
    for z in (0.1, 0.6, 1.1, 1.6):
        p.append(box("board", (W, D, 0.02), (0, 0, z), m["mgrey"], origin="bottom"))
    return join("metal_shelf", p)


@asset("rooms", col="bbox", interact={"name": "사다리"})
def step_ladder():
    """알루미늄 A형 사다리 (접힌 상태, 벽 기댐)."""
    m = M()
    p = []
    for sx in (-0.2, 0.2):
        p.append(box("rail", (0.04, 0.03, 1.6), (sx, 0, 0), m["alu"], origin="bottom"))
    for i in range(5):
        p.append(box("step", (0.4, 0.08, 0.02), (0, -0.01, 0.25 + i * 0.3), m["alu"], origin="bottom"))
    ob = join("step_ladder", p)
    return ob


# ---------------------------------------------------------------- doors / entrance
def _door(name, w, h, leaf_m, frame_m, glass=None, push_bar=False, sign=None, louver=False):
    m = M()
    p = [box("frame_l", (0.05, 0.12, h + 0.05), (-w / 2 - 0.025, 0, 0), frame_m, origin="bottom"),
         box("frame_r", (0.05, 0.12, h + 0.05), (w / 2 + 0.025, 0, 0), frame_m, origin="bottom"),
         box("frame_t", (w + 0.1, 0.12, 0.05), (0, 0, h), frame_m, origin="bottom")]
    return p


@asset("rooms", col=None, interact={"name": "문틀"})
def door_frame_std():
    """표준 문틀 0.9 x 2.05 m (문짝은 별도)."""
    m = M()
    return join("door_frame_std", _door("f", 0.9, 2.05, None, m["mgrey"]))


def _leaf(name, w, h, m_, glass=None, handle=True, kick=True, louver=False, sign=None):
    m = M()
    p = [box("leaf", (w, 0.04, h), (w / 2, 0, 0), m_, bevel=0.004, origin="bottom")]
    if glass:
        p.append(box("glass", (w - 0.2, 0.045, h * 0.45), (w / 2, 0, h * 0.42), glass, origin="bottom"))
    if handle:
        p.append(box("lever_l", (0.12, 0.02, 0.02), (w - 0.12, -0.04, 1.0), m["alu"], bevel=0.006))
        p.append(box("lever_r", (0.12, 0.02, 0.02), (w - 0.12, 0.04, 1.0), m["alu"], bevel=0.006))
        p.append(cyl("rose", 0.03, 0.09, (w - 0.07, 0.045, 1.0), m["alu"], 12, rot=(math.pi / 2, 0, 0)))
    if kick:
        p.append(box("kick", (w - 0.04, 0.045, 0.18), (w / 2, 0, 0.02), m["alu"], origin="bottom"))
    if louver:
        for i in range(8):
            p.append(box("louver", (w * 0.5, 0.05, 0.015), (w / 2, 0, 0.15 + i * 0.03), m["mdark"], rot=(0.6, 0, 0)))
    if sign:
        p.append(plane("sign", 0.30, 0.13, (w / 2, -0.022, 1.55), sign))
    return p


@asset("rooms", col=[((0.9, 0.04, 2.05), (0.45, 0, 1.025))], interact={"name": "문"})
def door_leaf_toilet():
    """화장실 문짝 (경첩 기준 피벗, 문패)."""
    return join("door_leaf_toilet", _leaf("t", 0.9, 2.05, M()["door_green"], sign=sign_mat("toilet", "signs/toilet.png")))


@asset("rooms", col=[((0.9, 0.04, 2.05), (0.45, 0, 1.025))], interact={"name": "창고 문"})
def door_leaf_storage():
    """창고 철문 (관계자 외 출입금지)."""
    return join("door_leaf_storage", _leaf("s", 0.9, 2.05, M()["door_grey"], sign=sign_mat("storage", "signs/staff_only.png")))


@asset("rooms", col=[((0.9, 0.04, 2.05), (0.45, 0, 1.025))], interact={"name": "전기실 문"})
def door_leaf_electric():
    """전기실 철문 (고압 위험, 하부 루버)."""
    return join("door_leaf_electric", _leaf("e", 0.9, 2.05, M()["door_grey"], louver=True, sign=sign_mat("electric", "signs/electric.png")))


@asset("rooms", col=[((0.9, 0.04, 2.05), (0.45, 0, 1.025))], interact={"name": "주방 문"})
def door_leaf_kitchen():
    """주방 스윙 도어 (원형 창)."""
    m = M()
    p = _leaf("k", 0.9, 2.05, m["steel"], handle=False)
    p.append(cyl("porthole", 0.14, 0.05, (0.45, 0, 1.45), m["glass"], 24, rot=(math.pi / 2, 0, 0), origin="center"))
    p.append(torus("ring", 0.14, 0.012, (0.45, 0, 1.45), m["rubber"], 24, 6, (math.pi / 2, 0, 0)))
    return join("door_leaf_kitchen", p)


@asset("rooms", col=[((1.0, 0.04, 2.1), (0.5, 0, 1.05))], interact={"name": "출입문"})
def door_leaf_entrance():
    """PC방 출입 유리문 (알루미늄 프레임, 세로 손잡이, 영업시간 스티커)."""
    m = M()
    w, h = 1.0, 2.1
    p = [box("stile_l", (0.06, 0.05, h), (0.03, 0, 0), m["alu"], origin="bottom"),
         box("stile_r", (0.06, 0.05, h), (w - 0.03, 0, 0), m["alu"], origin="bottom"),
         box("rail_t", (w, 0.05, 0.08), (w / 2, 0, h - 0.08), m["alu"], origin="bottom"),
         box("rail_b", (w, 0.05, 0.15), (w / 2, 0, 0), m["alu"], origin="bottom"),
         box("glass", (w - 0.12, 0.012, h - 0.23), (w / 2, 0, 0.15), m["glass"], origin="bottom"),
         cyl("pull", 0.014, 0.6, (w - 0.12, -0.07, 0.75), m["steel"], 12),
         cyl("pull_b", 0.014, 0.6, (w - 0.12, 0.07, 0.75), m["steel"], 12),
         plane("sticker", 0.28, 0.28, (w / 2, -0.008, 1.35), sign_mat("no_smoking", "signs/no_smoking.png")),
         plane("shop", 0.6, 0.15, (w / 2, -0.008, 1.7), sign_mat("shop_name", "signs/shop_name.png"))]
    return join("door_leaf_entrance", p)


@asset("rooms", col=[((0.9, 0.04, 2.05), (0.45, 0, 1.025))], interact={"name": "흡연실 문"})
def door_leaf_glass():
    """흡연실 유리 도어 (검은 프레임)."""
    m = M()
    w, h = 0.9, 2.05
    p = [box("stile_l", (0.05, 0.04, h), (0.025, 0, 0), m["mdark"], origin="bottom"),
         box("stile_r", (0.05, 0.04, h), (w - 0.025, 0, 0), m["mdark"], origin="bottom"),
         box("rail_t", (w, 0.04, 0.05), (w / 2, 0, h - 0.05), m["mdark"], origin="bottom"),
         box("rail_b", (w, 0.04, 0.10), (w / 2, 0, 0), m["mdark"], origin="bottom"),
         box("glass", (w - 0.1, 0.01, h - 0.15), (w / 2, 0, 0.10), m["glass_frost"], origin="bottom"),
         box("handle", (0.02, 0.05, 0.35), (w - 0.1, -0.04, 0.85), m["steel"], origin="bottom"),
         plane("sign", 0.4, 0.125, (w / 2, -0.008, 1.6), sign_mat("smoking_room", "signs/smoking_room.png"))]
    return join("door_leaf_glass", p)


@asset("rooms", col=[((1.0, 0.06, 2.1), (0.5, 0, 1.05))], interact={"name": "비상구 철문"})
def door_leaf_emergency():
    """방화 철문 (녹, 패닉바, 그을음)."""
    m = M()
    w, h = 1.0, 2.1
    p = [box("leaf", (w, 0.06, h), (w / 2, 0, 0), m["rusty"], bevel=0.006, origin="bottom"),
         box("bar", (0.75, 0.05, 0.05), (w / 2, -0.06, 1.0), m["steel"], bevel=0.01),
         box("soot", (w * 0.8, 0.002, 0.9), (w / 2, -0.031, 1.0), mat("soot", color=(.05, .05, .05), rough=.9, alpha=.6), origin="bottom")]
    for z in (0.2, 0.8, 1.6, 1.9):
        p.append(box("hinge", (0.03, 0.07, 0.1), (0.01, 0, z), m["mdark"]))
    return join("door_leaf_emergency", p)


@asset("rooms", col="bbox", interact={"name": "비상구 표시등"})
def exit_sign():
    """비상구 유도등 (녹색, 약하게 발광)."""
    m = M()
    em = mat("exit_sign_glow", image="signs/exit_sign.png", rough=0.3, emission="image", strength=1.2)
    return join("exit_sign", [box("box", (0.42, 0.06, 0.16), (0, 0.03, 0), m["pwhite"], bevel=0.008, origin="bottom"),
                              plane("face", 0.40, 0.15, (0, -0.001, 0.08), em)])


@asset("rooms", col=None, interact={"name": "PC방 간판"})
def pc_sign_lightbox():
    """골목에 세워진 돌출 라이트박스 간판 (네온 과용 없이 오래된 아크릴 간판)."""
    m = M()
    em = mat("pc_lightbox", image="signs/pc_lightbox.png", rough=0.3, emission="image", strength=2.0)
    p = [box("box", (0.12, 0.7, 0.7), (0, 0, 0), m["pwhite"], bevel=0.01, origin="bottom"),
         plane("face_a", 0.66, 0.66, (0.061, 0, 0.35), em, rot=(math.pi / 2, 0, math.pi / 2)),
         plane("face_b", 0.66, 0.66, (-0.061, 0, 0.35), em, rot=(math.pi / 2, 0, -math.pi / 2)),
         box("bracket", (0.06, 0.06, 0.3), (0, 0.38, 0.2), m["mdark"], origin="bottom")]
    return join("pc_sign_lightbox", p)


@asset("rooms", col=None)
def shop_shutter():
    """이웃 상가의 내려진 셔터 (골목 배경)."""
    m = M()
    return join("shop_shutter", [box("shutter", (3.0, 0.08, 2.6), (0, 0, 0), m["shutter"], origin="bottom"),
                                 box("box", (3.1, 0.3, 0.35), (0, 0.05, 2.6), m["mgrey"], bevel=0.01, origin="bottom")])


@asset("rooms", col="bbox")
def a_frame_sign():
    """입구 앞 입간판 (알바 구인 전단 부착)."""
    m = M()
    w, h = 0.55, 1.0
    a = box("a", (w, 0.03, h), (0, -0.15, 0), m["pwhite"], origin="bottom", rot=(math.radians(10), 0, 0))
    b = box("b", (w, 0.03, h), (0, 0.15, 0), m["pwhite"], origin="bottom", rot=(math.radians(-10), 0, 0))
    f = plane("flyer", 0.40, 0.56, (0, -0.24, 0.55), sign_mat("recruit", "signs/recruit.png"), rot=(math.pi / 2 - math.radians(10), 0, 0))
    return join("a_frame_sign", [a, b, f])
