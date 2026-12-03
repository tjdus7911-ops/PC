extends "res://scripts/quests/day1_intro.gd"
## DAY 2 ~ DAY 5 (Phase 8). Same shift as DAY 1 (orders, requests, walk-ins, 06:00 마감) with the
## tutorial gone and the horror growing night by night (설계 비율 일상:공포 = 75:25 → 55:45 → 35:65 → 20:80).
##   DAY 2  사장님 전화 · 뒤따라오는 발걸음 · 흡연실 유리 두드림 · 화장실 거울 · 27번 주문
##   DAY 3  끊기는 전화 · CCTV에만 보이는 27번 손님 · 빈 27번 타이핑 · 헤드셋 숨소리 · 라면 끓이는 중(scene A) · 귓가 속삭임
##   DAY 4  전원이 카운터를 본다(scene B) · 주문 알림 폭주(scene C) → 정전 → 전기실 차단기 · 비명
##   DAY 5  아무도 받지 않는 전화 · 연기 냄새 · 비상구 철문 두드림 · 손님이 모두 사라진다 · 화재 경보
##          → 전기실 연기 확인 → 복도 추격(scene D) → 창고에 숨기 → 선반이 밀려나고 비상구 → (엔딩은 Phase 9)

const NIGHTS := {
	2: [
		[0, "phone", "d2"], [8, "order", 4, "icetea", []], [15, "order", 22, "egg_ramen", []],
		[30, "request", "mouse", 14], [45, "walkin", "cust_late_m", 4], [60, "follow_steps"],
		[80, "order", 9, "fries_nugget", []], [100, "request", "topup", 35], [120, "glass_tap"],
		[150, "logout", 22], [175, "order", 18, "buldak", []], [200, "request", "reboot", 18],
		[240, "toilet_mirror"], [270, "order", 14, "spam_mayo", []], [300, "ghost27"],
		[340, "request", "headset", 31], [370, "logout", 35], [400, "order", 9, "soda", []],
		[440, "logout", 14], [480, "close"],
	],
	3: [
		[0, "phone", "d3"], [10, "order", 6, "americano", []], [20, "order", 24, "kimchi_rice", []],
		[40, "cctv27"], [70, "request", "headset", 11], [100, "typing27"],
		[130, "scene_a", 18, "egg_ramen"], [180, "logout", 24], [210, "whisper"],
		[240, "toilet_check"], [300, "ghost27"], [330, "request", "topup", 33],
		[380, "order", 11, "hotdog", []], [430, "logout", 6], [480, "close"],
	],
	4: [
		[0, "phone", "d4"], [10, "order", 8, "egg_ramen", []], [40, "request", "keyboard", 13],
		[70, "stare"], [110, "order", 21, "tteokbokki", []], [180, "whisper"],
		[240, "toilet_check"], [300, "flood"], [400, "order", 33, "icetea", []], [480, "close"],
	],
	5: [
		[0, "phone_static"], [10, "order", 12, "egg_ramen", []], [40, "smoke"],
		[90, "door_bang"], [120, "follow_steps"], [150, "order", 26, "icetea", []],
		[240, "toilet_check"], [280, "vanish_all"], [315, "finale"],
	],
}

## v0.13 간단 버전 DAY 2~5 — 메뉴 5종, 일은 '자리 치우기'만, 하루에 이상한 손님 하나와 큰 사건 하나.
##   DAY 2  사장 전화 · 젖은 손님이 27번을 원한다(수칙 1) → 앉히면 CCTV에서 사라짐
##   DAY 3  끊기는 전화 · 빈 27번 타이핑 · 윤서가 27번 모니터에 말을 건다 · 03시 '불어 터진 라면'(수칙 2)
##   DAY 4  "창고는 건드리지 마" · 앞치마 청년 "선반 뒤에 제 물건이"(수칙 3) · 주문 폭주 → 정전
##   DAY 5  숨소리 전화 · 연기 · 선반 뒤 벽 두드림(수칙 3) · 손님이 모두 사라짐 → 03:15 추격 → 철문
const NIGHTS_SIMPLE := {
	# v0.13.13 날마다 메뉴가 조금씩 바뀌고(기본: 계란라면·핫도그·음료), DAY 2부터 사건이 더 촘촘하다
	2: [
		[0, "phone", "d2"], [5, "order", 12, "egg_ramen", []], [25, "order", 16, "hotdog", []],
		[40, "chat27"], [50, "walkin", "cust_puffer", 3], [75, "order", 8, "americano", []], [95, "logout", 20],
		[100, "glass_tap"], [115, "order", 26, "soda", []], [125, "say", 12, "사장님… 27번 의자 누가 자꾸 돌려 놔요. 아까는 이쪽 보고 있었는데."],
		[140, "wet27"], [170, "order", 16, "icetea", []],
		[180, "toilet_check"], [200, "logout", 8], [215, "memo"], [230, "order", 12, "kimchi_rice", []], [250, "cctv27"], [270, "vanish27"],
		[290, "receipt"], [300, "follow_steps"], [330, "order", 26, "americano", []], [380, "logout", 16], [420, "order", 12, "fries_nugget", []], [480, "close"],
	],
	3: [
		[0, "phone", "d3"], [5, "order", 12, "egg_ramen", []], [30, "order", 19, "hotdog", []],
		[45, "monitors"], [55, "typing27"], [70, "order", 6, "icetea", []], [90, "memo"], [100, "logout", 33],
		[120, "order", 26, "soda", []], [140, "yunseo27"], [160, "walkin", "cust_late_f", 3],
		[175, "phone_static"], [190, "scene_a", 19, "egg_ramen"], [205, "toilet_mirror"], [220, "order", 12, "buldak", []], [250, "logout", 6],
		[255, "say", 26, "…방금 27번 모니터 켜졌던 거 보셨어요? 누가 라면 시키는 화면이었는데."],
		[270, "chat27"], [300, "ghost27", "soggy"], [340, "order", 26, "jjapaghetti", []], [380, "whisper"],
		[420, "logout", 19], [480, "close"],
	],
	4: [
		[0, "phone", "d4"], [5, "order", 8, "egg_ramen", []], [20, "order", 13, "fries_nugget", []],
		[35, "lights"], [45, "order", 26, "soda", []], [60, "stare"], [70, "logout", 21], [100, "apron"], [115, "memo"],
		[130, "order", 13, "icetea", []], [150, "order", 8, "kimchi_rice", []], [175, "chat27"],
		[200, "order", 26, "buldak", []], [215, "follow_steps"], [230, "order", 13, "soda", []],
		[245, "say", 13, "알바님 뒤에 누구 서 있어요? …아, 아니에요. 잘못 봤나 봐요."], [260, "monitors"], [300, "flood"],
		[360, "order", 8, "americano", []], [380, "order", 26, "hotdog", []], [430, "logout", 8], [480, "close"],
	],
	5: [
		[0, "phone_static"], [5, "order", 9, "egg_ramen", []], [20, "order", 15, "hotdog", []],
		[35, "memo"], [50, "smoke"], [60, "order", 26, "icetea", []], [70, "chat27"], [80, "order", 30, "americano", []],
		[100, "wall_knock"], [115, "lights"], [130, "order", 9, "fries_nugget", []], [150, "order", 15, "soda", []],
		[160, "say", 15, "여기 원래 이렇게 추웠어요? 숨이 하얗게 나와요."], [175, "receipt"],
		[190, "door_bang"], [210, "order", 26, "buldak", []], [250, "logout", 30],
		[262, "all_stare"], [280, "vanish_all"], [315, "finale"],
	],
}
const DANGER_S := {"27": 25.0, "storage": 12.0}   ## 수칙을 어긴 뒤 경고가 이어지는 시간
const DANGER_GRACE := {"27": 3.0, "storage": 6.0}  ## 경고가 시작되고 피할 시간

var horror: HorrorDirector
var phone: CounterPhone
var _pending: Dictionary = {}          ## beats waiting for the right moment (player in the right place)
var _headset_done := false
var _scene_a_seat := 0
var _chase_tries := 0
var danger := ""                       ## "" | "27" | "storage" — 수칙을 어긴 뒤의 경고
var _danger_t := 0.0
var _danger_age := 0.0
var caught := false
var wet: NPC                           ## DAY 2 젖은 손님
var _wet_talked := false
var apron: Apparition                  ## DAY 4 앞치마 청년
var _apron_spot: Interactable
var _apron_talked := false
var shelf_spot: Interactable           ## 창고 선반 (DAY 4~5, 수칙 3)
var _knock_loop: Node


func start() -> void:
	day = GameState.day
	events = (NIGHTS_SIMPLE if GameState.simple else NIGHTS).get(day, [])
	if GameState.simple:
		events = with_voices(events, day)
	phase = "commute"
	seats.running = false
	var card: Array = Story.DAY_CARDS[day]
	await hud.screens.show_day_card(card[0], card[1])
	_autosave()
	hud.set_clock("21:55")
	GuideManager.set_tutorial(false)
	GuideManager.add_task(GuideTask.make("commute", "출근하기", [
		{"id": "stairs", "text": "지하 계단으로 내려가세요.", "target": "stairs_top", "kind": "destination", "complete_on": "reach", "reach_radius": 1.4, "point": true},
		{"id": "enter", "text": "PC방으로 들어가세요.", "target": "entrance_door", "kind": "destination", "complete_on": "zone:counter", "point": true},
		{"id": "counter", "text": "카운터로 가세요.", "target": "counter", "kind": "destination", "complete_on": "reach", "reach_radius": 1.4},
	], "work"), true)
	GuideManager.task_finished.connect(_on_finished)
	hud.program.day_closed.connect(_on_day_closed)
	var dist: Interactable = Interactable.by_target.get("distribution_board")
	if dist:
		dist.verb = "차단기 올리기"
		dist.used.connect(func(_id): _on_board_used())
	horror.power_restored.connect(_on_power_restored)
	horror.scare.connect(_after_scare)
	if GameState.simple:
		npcs.walkin_ready.connect(_on_walkin_ready)
		npcs.talk_hooks.append(_talk_hook)
		if day >= 4:
			_setup_shelf()
		if GameState.flag("fed_27_day%d" % (day - 1)):
			_empty_bowl_27()
	_note("start_day%d" % day)


func _on_finished(task: GuideTask) -> void:
	if task.id == "commute":
		phase = "work"
		seats.clock = float(SeatSystem.SHIFT_START)
		seats.running = true
		hud.toast("chat", "근무 시작", "오전 6시까지. 할 일은 업무수첩(Tab)에.")
		_note("work")
	elif task.id == "toilet_check":
		_note("toilet_checked")
	elif task.id == "receipt":
		_read_receipt()


func _run(ev: Array) -> void:
	match ev[1]:
		"phone":
			_note("phone:" + String(ev[2]))
			var calls: Dictionary = Story.CALLS_SIMPLE if GameState.simple and Story.CALLS_SIMPLE.has(ev[2]) else Story.CALLS
			phone.ring(ev[2], calls[ev[2]])
		"phone_static":
			_note("phone_static")
			phone.ring("static", [], true)
		"follow_steps":
			_note("follow_armed")
			_pending["follow"] = true
		"whisper":
			_note("whisper_armed")
			_pending["whisper"] = true
		"glass_tap":
			_note("glass_tap")
			horror.glass_tap()
			var who := _any_customer()
			if who > 0:
				requests.post(who, "customer", "흡연실에서 누가 계속 유리를 두드려요. 좀 무서운데…")
			GuideManager.add_task(GuideTask.make("check_smoking", "흡연실 확인", [
				{"id": "go", "text": "흡연실에 가 보세요.", "target": "smoking_room", "kind": "destination", "complete_on": "zone:smoking_room"},
			], "request"), false)
		"toilet_mirror":
			_note("toilet_mirror")
			_start_toilet_check()
			var t: GuideTask = GuideManager.get_task("toilet_check")
			if t:
				t.steps.append({"id": "basin", "text": "세면대와 거울을 확인하세요.", "target": "toilet_basin", "kind": "object", "complete_on": "interact:toilet_basin"})
			horror.arm_mirror()
		"cctv27":
			_note("cctv27")
			var sitter := horror.cctv_sitter()
			if GameState.simple:              # 간단 버전: 잠시 뒤 CCTV에서도 사라진다
				get_tree().create_timer(70.0).timeout.connect(func():
					horror.remove(sitter)
					hud.cctv.noise_level = 0.0)
			hud.cctv.noise_level = 0.35
			AudioDirector.play("cctv_static", Vector3(8.75, 1.0, -2.75), -6.0)
			hud.toast("chat", "카운터", "CCTV 화면에 잡음이 낀다.")
			GuideManager.add_task(GuideTask.make("check_cctv", "CCTV 확인", [
				{"id": "look", "text": "카운터 CCTV 모니터를 확인하세요.", "target": "cctv", "complete_on": "interact:cctv"},
			], "work"), false)
		"typing27":
			horror.arm_typing27()
		"scene_a":
			_note("scene_a_order")
			_scene_a_seat = ev[2]
			if seats.seats.get(ev[2], {}).get("status", "") == "in_use":
				orders.create(ev[2], ev[3], [])
			horror.arm_scene_a()
		"stare":
			horror.arm_stare()
		"flood":
			_flood()
		"smoke":
			horror.smoke()
		"door_bang":
			horror.door_bang()
		"vanish_all":
			horror.vanish_all()
		"finale":
			_finale()
		"wet27":
			_note("wet27")
			npcs.walk_in("cust_late_m", 4)
			_wet_pending = true
		"vanish27":
			_vanish27()
		"yunseo27":
			_yunseo27()
		"apron":
			_spawn_apron()
		"wall_knock":
			_wall_knock()
		"lights":
			_lights_blink()
		"all_stare":
			_all_stare()
		"say":
			var who: int = int(ev[2]) if seats.seats.get(ev[2], {}).get("status", "") == "in_use" else _any_customer()
			if who > 0:
				_note("say:%d" % who)
				requests.post(who, "customer", String(ev[3]))
		"receipt":
			_receipt()
		_:
			super._run(ev)


var _wet_pending := false


func _any_customer() -> int:
	for num in seats.seats:
		if seats.seats[num]["status"] == "in_use":
			return num
	return 0


func _process(delta: float) -> void:
	super._process(delta)
	if horror == null or npcs == null or npcs.player == null:
		return
	var zone: String = npcs.player.current_zone
	if _pending.get("follow", false) and zone in ["hall", "corridor"]:
		_pending.erase("follow")
		horror.follow_steps(28.0)
	if _pending.get("whisper", false) and zone in ["corridor", "toilet", "storage", "electrical_room", "smoking_room"]:
		_pending.erase("whisper")
		horror.whisper()
	# DAY 3+: the broken headset breathes in your hand
	if GameState.simple:
		_simple_process(delta)
	var held: Pickable = npcs.player.held
	if day >= 3 and not _headset_done and is_instance_valid(held) and held.kind == "broken_headset":
		_headset_done = true
		_headset_breath()


func _headset_breath() -> void:
	_note("headset_breath")
	AudioDirector.play("headset_breath", npcs.player.hand.global_position, 0.0)
	await get_tree().create_timer(2.2).timeout
	horror.whisper()


func _on_stall(id: String) -> void:
	super._on_stall(id)


# ------------------------------------------------------------------ DAY 4: flood → blackout
func _flood() -> void:
	_note("flood")
	await horror.order_flood()
	if GameState.simple:
		_fuse_state = 0
		GuideManager.add_task(GuideTask.make("power", "정전 — 전기실 차단기", [
			{"id": "go", "text": "손전등(F)을 켜고 전기실로 가세요.", "target": "electrical_room", "kind": "destination", "complete_on": "zone:electrical_room", "point": true},
			{"id": "board", "text": "배전반의 차단기를 올리세요.", "target": "distribution_board", "complete_on": "board:tried", "point": true},
			{"id": "fuse", "text": "퓨즈가 나갔다. 창고 공구함에서 예비 퓨즈를 찾으세요.", "target": "fuse_box", "complete_on": "fuse:taken", "point": true},
			{"id": "board2", "text": "전기실로 돌아가 퓨즈를 갈고 차단기를 올리세요.", "target": "distribution_board", "complete_on": "board:fixed", "point": true},
		], "story"), true)
		_setup_fuse_box()
		return
	GuideManager.add_task(GuideTask.make("power", "정전 — 전기실 차단기", [
		{"id": "go", "text": "손전등(F)을 켜고 전기실로 가세요.", "target": "electrical_room", "kind": "destination", "complete_on": "zone:electrical_room"},
		{"id": "board", "text": "배전반의 차단기를 올리세요.", "target": "distribution_board", "complete_on": "interact:distribution_board"},
	], "work"), true)


# ------------------------------------------------------------------ v0.13.7 간단 버전 정전: 한 번에 안 끝난다
var _fuse_state := 0                   ## 0 처음 · 1 차단기가 다시 떨어짐(퓨즈 필요) · 2 퓨즈를 챙김 · 3 복구
var _fuse_spot: Interactable
var _fuse_mesh: MeshInstance3D
var _corridor_figure: Apparition


func _on_board_used() -> void:
	if horror == null or horror.power_on:
		return
	if not GameState.simple or day != 4:
		horror.restore_power()
		return
	match _fuse_state:
		0:
			_fuse_state = 1
			_note("board_tripped")
			AudioDirector.play("power_up", npcs.player.global_position, -6.0)
			_flash_power()
			GuideManager.notify("board:tried")
		1:
			hud.flash_hint("퓨즈가 나가서 올라가지 않아요. 창고에서 예비 퓨즈를 찾으세요.")
			AudioDirector.play("power_down", npcs.player.global_position, -10.0)
		2:
			_fuse_state = 3
			_note("board_fixed")
			GuideManager.notify("board:fixed")
			horror.restore_power()


## 잠깐 불이 들어왔다가 — 지직, 다시 꺼진다. 그 사이 복도 끝에 누가 서 있었다.
func _flash_power() -> void:
	var ls: Array = []
	for z in level.lights_by_zone:
		ls += level.lights_by_zone[z]
	for l in ls:
		if is_instance_valid(l):
			(l as Light3D).visible = true
			(l as Light3D).light_energy = float((l as Light3D).get_meta("base_energy", 0.5))
	await get_tree().create_timer(0.7).timeout
	AudioDirector.play("power_down", npcs.player.global_position, 0.0)
	for l in ls:
		if is_instance_valid(l):
			(l as Light3D).visible = false
	hud.toast("chat", "", "불이 들어왔다가 다시 나갔다. 타는 냄새… 퓨즈가 나갔다.", 5.0)
	horror.whisper()
	horror.follow_steps(30.0)
	_corridor_figure = horror.spawn("ghost_worker", npcs.graph.pos["c_e1"] + Vector3(0, 0, 0), {})
	_corridor_figure.face_point(npcs.graph.pos["c_storage"])


func _setup_fuse_box() -> void:
	var at: Vector3 = npcs.graph.pos["storage_in"] + Vector3(0.55, 0.0, -0.45)
	var space: PhysicsDirectSpaceState3D = (level as Node3D).get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.2, 0), at - Vector3(0, 0.3, 0), 0xFFFFFFFF & ~Interactable.LAYER_INTERACT)
	var hit: Dictionary = space.intersect_ray(rq)
	if not hit.is_empty():
		at = hit["position"]
	_fuse_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.32, 0.16, 0.2)
	_fuse_mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.12, 0.08)
	mat.roughness = 0.5
	_fuse_mesh.material_override = mat
	level.add_child(_fuse_mesh)
	_fuse_mesh.global_position = at + Vector3(0, 0.08, 0)
	_fuse_spot = Interactable.new()
	_fuse_spot.name = "INT_fuse_box"
	_fuse_spot.target_id = "fuse_box"
	_fuse_spot.display_name = "공구함"
	_fuse_spot.verb = "예비 퓨즈 꺼내기"
	_fuse_spot.box_size = Vector3(0.5, 0.4, 0.4)
	level.add_child(_fuse_spot)
	_fuse_spot.global_position = at + Vector3(0, 0.12, 0)
	_fuse_spot.used.connect(func(_id): _take_fuse())
	GuideManager.register_target("fuse_box", _fuse_spot, {"label": "공구함"})


func _take_fuse() -> void:
	if _fuse_state != 1:
		return
	_fuse_state = 2
	_note("fuse_taken")
	AudioDirector.play("pickup_metal", _fuse_spot.global_position)
	GuideManager.notify("fuse:taken")
	GuideManager.unregister_target("fuse_box")
	hud.toast("chat", "", "예비 퓨즈를 챙겼다.", 3.0)
	if is_instance_valid(_corridor_figure):
		horror.remove(_corridor_figure)
	# 창고를 나서는 순간: 등 뒤 선반 쪽에서 쿵.
	await get_tree().create_timer(1.6).timeout
	_knock_at(3, Vector3(13.4, 1.0, -14.8))
	await get_tree().create_timer(1.8).timeout
	horror._sfx_at_player("breath_close", 0.5, 0.0, 0.0)


func _on_power_restored() -> void:
	_note("power_restored")
	if day == 4:
		await get_tree().create_timer(2.5).timeout
		phone.ring("d4_power", Story.CALLS["d4_power"])


# ------------------------------------------------------------------ DAY 5 finale
func _finale() -> void:
	_note("finale")
	phase = "finale"
	seats.running = false
	hud.set_clock("03:15")
	hud.toast("chat", "", "전기실 쪽에서 타는 냄새가 난다.")
	GuideManager.add_task(GuideTask.make("smoke_check", "전기실 연기 확인", [
		{"id": "go", "text": "전기실을 확인하세요.", "target": "electrical_room", "kind": "destination", "complete_on": "zone:electrical_room"},
	], "work"), true)
	while npcs.player.current_zone != "electrical_room":
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(2.0).timeout
	while npcs.player.current_zone == "electrical_room":
		await get_tree().create_timer(0.2).timeout
	await _run_chase()


func _run_chase() -> void:
	_chase_tries += 1
	GuideManager.add_task(GuideTask.make("escape", "도망치세요", [
		{"id": "hide", "text": "복도의 창고로 뛰어 들어가세요. 안쪽까지 들어가면 문을 닫고 숨어요.", "target": "storage", "kind": "destination", "complete_on": "chase:hidden"},
	], "story"), true)
	horror.chase("toilet_in" if GameState.simple else "c_toilet")   # 간단 버전: 화장실 안쪽에서 — 숨을 틈이 있게
	var ok: bool = await horror.chase_done
	if not ok:
		# caught: black, then back in the corridor's far end to try again
		GuideManager.remove_task("escape")
		await hud.screens.show_day_card("", "…", 1.2)
		npcs.player.global_position = npcs.graph.pos["c_end"] + Vector3(0, 0.05, 0)
		await get_tree().create_timer(1.5).timeout
		await _run_chase()
		return
	GuideManager.notify("chase:hidden")
	_note("hid")
	await get_tree().create_timer(1.5).timeout
	await horror.reveal_hidden_exit()
	setup_exit()


## The iron door behind the shelf: a choice spot instead of a plain door.
func setup_exit() -> void:
	var door: Door = level.doors.get("door_emergency")
	door.locked = true            # the choice comes first
	door._update_verb()
	exit_spot = Interactable.new()
	exit_spot.name = "INT_exit_choice"
	exit_spot.target_id = "emergency_exit"
	exit_spot.display_name = "비상구 철문"
	exit_spot.verb = "손잡이를 잡는다"
	exit_spot.box_size = Vector3(1.2, 2.0, 0.5)
	level.add_child(exit_spot)
	exit_spot.global_position = door.leaf.global_position + Vector3(0.5, 1.0, 0.25)
	exit_spot.used.connect(func(_id): _exit_choice())
	GuideManager.register_target("emergency_exit", exit_spot, {"label": "비상구"})
	GuideManager.add_task(GuideTask.make("exit", "선반 뒤", [
		{"id": "gap", "text": "선반이 있던 자리의 틈으로 들어가세요.", "target": "emergency_exit", "kind": "object", "complete_on": "interact:emergency_exit"},
	], "story"), true)


var exit_spot: Interactable
var ending := ""


## At the iron door: open it, or turn back. Decides the ending.
func _exit_choice() -> void:
	if ending != "":
		return
	AudioDirector.play("metal_door_bang", exit_spot.global_position, -6.0)
	var knock := "철문 너머에서 누군가 두드린다. 손잡이가 차갑다."
	if GameState.simple and GameState.rules_broken() >= 3:
		knock = "철문 너머에서 누군가 두드린다. 27번에서, 새벽 3시에, 선반 뒤에서 — 일주일 내내 나를 부르던 그 소리다."
	hud.show_dialogue("비상구 철문", knock, ["문을 연다.", "돌아선다."])
	var c: int = await hud.dialogue_choice
	await play_ending(GameState.ending_for(c == 0))


func play_ending(code: String) -> void:
	ending = code
	phase = "done"
	_note("ending:" + code)
	GameState.set_flag("opened_exit", code != "stay")
	var door: Door = level.doors.get("door_emergency")
	if code != "stay":
		door.locked = false
		if absf(door.open_yaw - door.closed_yaw) < 0.1:
			door.open_yaw = door.closed_yaw + deg_to_rad(100.0)   # 열린 각도가 없어 문이 안 움직였다 — 밖으로 연다
		door.set_open(true)
		AudioDirector.set_snapshot("silence")
		# 문 너머에서 새벽빛이 들어온다 — 이게 없으면 마지막 장면이 깜깜해서 아무것도 안 보였다
		var gate: Vector3 = door.leaf.global_position
		gate.y = 0.0
		var dawn := OmniLight3D.new()
		dawn.light_color = Color(0.72, 0.8, 0.95)
		dawn.omni_range = 6.0
		dawn.light_energy = 0.0
		level.add_child(dawn)
		dawn.global_position = gate + Vector3(0.5, 1.7, 0.35)
		create_tween().tween_property(dawn, "light_energy", 1.4, 1.2)
		var glow := MeshInstance3D.new()          # 문틈 너머가 하얗게 밝다
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 2.1)
		glow.mesh = qm
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = Color(0.0, 0.0, 0.0)
		glow.material_override = gm
		level.add_child(glow)
		glow.global_position = gate + Vector3(0.5, 1.05, 0.04)
		create_tween().tween_property(gm, "albedo_color", Color(0.78, 0.84, 0.95), 1.4)
		if code == "true_open":
			# 그 알바생이 문 앞에 서서 나를 본다 — 그리고 돌아서서 문 밖으로 걸어 나간다
			var m := horror.spawn("ghost_worker", gate + Vector3(0.5, 0.0, 0.45), {"anim": "idle"})
			m.face_point(npcs.player.global_position)
			var rim := OmniLight3D.new()
			rim.light_color = Color(0.8, 0.85, 0.9)
			rim.omni_range = 2.2
			rim.light_energy = 0.7
			m.add_child(rim)
			rim.position = Vector3(0, 1.5, 0.9)
			await get_tree().create_timer(2.4).timeout
			hud.say_self("…이제, 가는 거야?", 2.5)
			await get_tree().create_timer(1.2).timeout
			rim.light_energy = 0.45
			m.walk(PackedVector3Array([gate + Vector3(0.5, 0.0, 0.1)]), 0.6)
			await get_tree().create_timer(2.6).timeout
			horror.remove(m)                      # 빛 속으로
			await get_tree().create_timer(1.4).timeout
		else:
			await get_tree().create_timer(2.0).timeout
		dawn.queue_free()
		glow.queue_free()
	else:
		AudioDirector.set_snapshot("silence")
		await get_tree().create_timer(1.5).timeout
	horror.clear_all()
	GameState.record_ending(code)
	day_finished.emit({"day": 5, "ending": code})
	hud.screens.show_ending(Endings.heading(code), Endings.lines(code), 0.05 if test_mode else 2.4)
	if test_mode:
		return
	await hud.screens.ending_done
	GameState.reset()
	GameState.delete_save()
	get_tree().reload_current_scene()


# ================================================================== v0.13 간단 버전 DAY 2~5
func _simple_process(delta: float) -> void:
	var pl: Player = npcs.player
	# 정전 중엔 차단기 미션이 늘 맨 앞 (주문 폭주·자리 정리에 묻혀 '사라진' 것처럼 보이던 문제)
	if not horror.power_on and GuideManager.get_task("power") != null and GuideManager.selected_id != "power":
		GuideManager.select_task("power")
	# 정전 중 복도 끝의 사람: 손전등으로 비추면 사라진다
	if is_instance_valid(_corridor_figure) and horror.gaze(_corridor_figure.global_position + Vector3.UP * 1.4) > 0.97 \
			and pl.global_position.distance_to(_corridor_figure.global_position) < 9.0 and pl.flashlight.visible:
		AudioDirector.play("hor_stinger", pl.global_position, -2.0)
		horror._jolt()
		horror.remove(_corridor_figure)
		_corridor_figure = null
		_note("corridor_figure_gone")
		_after_scare("corridor")
	# 젖은 손님 / 앞치마 청년: 다가가면 말을 건다 (Esc로 닫았으면 E로 다시)
	if is_instance_valid(wet) and wet.state == "at_counter" and not _wet_talked and not hud.is_dialogue_open() \
			and pl.global_position.distance_to(wet.global_position) < 2.2:
		_wet_dialogue()
	if is_instance_valid(apron) and not _apron_talked and not hud.is_dialogue_open() \
			and pl.global_position.distance_to(apron.global_position) < 2.2:
		_apron_dialogue()
	# 수칙을 어긴 뒤의 경고: 그쪽으로 가면 잡힌다
	if danger != "" and not caught:
		_danger_t -= delta
		_danger_age += delta
		var near := false
		if danger == "27":
			near = pl.global_position.distance_to(npcs.seat_point(27)) < 2.0
		elif danger == "storage":
			near = pl.current_zone == "storage"
		if near and _danger_age > float(DANGER_GRACE.get(danger, 3.0)):
			_caught(danger)
		elif _danger_t <= 0.0:
			_note("danger_over:" + danger)
			danger = ""
			hud.toast("chat", "", "…조용해졌다.", 3.0)


## a rule broken → a warning; ignore it and you are caught (a game over — the night starts again)
func _on_rule_broken(idx: int) -> void:
	_note("rule%d_broken" % (idx + 1))
	if idx in [0, 1]:
		start_danger("27")
	else:
		start_danger("storage")


func start_danger(kind: String) -> void:
	if phase == "finale":
		return                     # 마지막 추격 중에는 수칙 경고로 잡히지 않는다
	danger = kind
	_danger_t = float(DANGER_S.get(kind, 20.0))
	_danger_age = 0.0
	_note("danger:" + kind)
	horror.whisper()
	AudioDirector.play("hor_stinger", npcs.player.global_position, -8.0)
	if kind == "27":
		hud.toast("chat", "", "27번 쪽 불이 깜빡인다. …지금은 27번 가까이 가지 않는 게 좋겠다.", 6.0)
		_flicker("hall", _danger_t)
	else:
		_knock_at(6, npcs.graph.pos["storage_gap"] + Vector3(0.6, 1.0, 0))
		hud.toast("chat", "", "벽 너머에서 누가 두드린다. …창고에서 나가야 한다.", 6.0)
		_flicker("storage", _danger_t)


func _flicker(zone: String, seconds: float) -> void:
	var ls: Array = level.lights_by_zone.get(zone, [])
	if ls.is_empty():
		for z in level.lights_by_zone:
			ls += level.lights_by_zone[z]
	var t := 0.0
	while t < seconds and danger != "" and not caught and horror.power_on:
		for l in ls:
			if is_instance_valid(l):
				(l as Light3D).visible = randf() > 0.35
		var w := randf_range(0.06, 0.4)
		await get_tree().create_timer(w).timeout
		t += w
	for l in ls:
		if is_instance_valid(l) and horror.power_on:
			(l as Light3D).visible = true


func _knock_at(times: int, at: Vector3) -> void:
	for i in times:
		AudioDirector.play("knock", at, 2.0)
		await get_tree().create_timer(0.55 + randf() * 0.4).timeout


## 잡혔다: 그을린 형체가 눈앞에 → 화면이 꺼지고 이 밤을 처음부터 다시
func _caught(kind: String) -> void:
	caught = true
	danger = ""
	_note("caught:" + kind)
	GuideManager.notify("caught")
	seats.running = false
	var pl: Player = npcs.player
	var fwd := -pl.camera.global_basis.z
	fwd.y = 0.0
	var a := horror.spawn("ghost_worker", pl.global_position + fwd.normalized() * 0.55, {"big_face": true})
	a.face_point(pl.global_position)
	horror._jolt()
	AudioDirector.play("hor_stinger", pl.global_position, 4.0)
	AudioDirector.play("scream_distant", pl.global_position + fwd, 0.0)
	while hud.is_dialogue_open():
		if hud.dialogue_cancellable:
			hud.cancel_dialogue()
		else:
			hud._on_choice(0)
		await get_tree().process_frame
	await get_tree().create_timer(0.05 if test_mode else 1.3).timeout
	horror.clear_all()
	var lines := ["경고를 무시했다.", "27번 쪽에서 무언가가 기다리고 있었다." if kind == "27" else "선반 뒤 벽 너머의 무언가가 나를 붙잡았다.",
		"…다시, 그날 밤 10시."]
	hud.screens.show_ending("잡혔다", lines, 0.05 if test_mode else 1.8, "이 밤 다시 하기")
	if test_mode:
		return
	await hud.screens.ending_done
	if not GameState.load_game():
		GameState.reset()
	GameState.skip_title = true
	get_tree().reload_current_scene()


# ------------------------------------------------------------------ DAY 2 젖은 손님 (수칙 1)
func _on_walkin_ready(n: NPC) -> void:
	if not _wet_pending or n.char_id != "cust_late_m":
		return
	_wet_pending = false
	wet = n
	n.label = "젖은 손님"
	n.set_meta("wet27", true)
	n.say("(머리카락에서 물이 뚝뚝 떨어진다)", 4.0)
	var task: GuideTask = n.get_meta("task", null)
	if task:
		task.title = "젖은 손님"
		task.steps[0]["text"] = "카운터 앞 젖은 손님에게 가 보세요."
		task.steps[0]["complete_on"] = "event:wet27_done"


func _talk_hook(n: NPC) -> bool:
	if n == wet and n.state == "at_counter" and not hud.is_dialogue_open():
		_wet_dialogue()
		return true
	return false


func _wet_dialogue() -> void:
	if _wet_talked:
		return
	_wet_talked = true
	var n := wet
	n.face(npcs.player.global_position - n.global_position)
	AudioDirector.play("water_drip", n.global_position + Vector3.UP, -4.0)
	hud.show_dialogue("젖은 손님", "…27번 자리, 비어 있죠?", ["네? 27번은…"])
	await hud.dialogue_choice
	hud.show_dialogue("젖은 손님", "거기 앉을게요. 거기여야 해요. 누가 기다리고 있어서.", [
		"27번은 고장이라 안 돼요. 다른 자리 드릴게요.",
		"…네, 27번에 앉으세요.",
	])
	var c: int = await hud.dialogue_choice
	var tid := String(n.get_meta("guide_id", ""))
	GuideManager.notify("event:wet27_done")
	GuideManager.unregister_target(tid)
	n.talk_spot.target_id = "npc_" + n.char_id
	if c == 1:
		GameState.break_rule(0)
		_note("wet_seated_27")
		seats.sit_at_27("젖은 손님", n.char_id)
		n.say("…고마워요.", 2.5)
		npcs._go_sit(n, 27)
		hud.toast("chat", "", "27번 의자에 앉자, 바닥에 물이 고인다.", 4.0)
	else:
		_note("wet_refused")
		n.say("…거기 아니면 의미 없는데.", 3.0)
		npcs.walkers.erase(n)           # _leave adds it back while it walks out
		npcs._leave(n, "counter_front")


func _vanish27() -> void:
	if not (is_instance_valid(wet) and seats.seats[27]["status"] == "in_use"):
		return
	_note("vanish27")
	hud.cctv.noise_level = 0.45
	AudioDirector.play("cctv_static", npcs.seat_point(27) + Vector3.UP, -4.0)
	hud.toast("chat", "CCTV", "27번 화면에 잡음이 낀다…", 3.0)
	await get_tree().create_timer(2.0).timeout
	if is_instance_valid(wet):
		npcs.seated.erase(27)
		wet.queue_free()
	seats.empty_27()
	hud.cctv.noise_level = 0.0
	hud.toast("chat", "CCTV", "27번 자리에 아무도 없다. 의자만 젖어 있다.", 5.0)
	# 그 자리에 사진 한 장이 남는다 (아직 못 찾았으면)
	var photo: Pickable = level.get_pickable("CLUE_old_photo")
	if photo and not GameState.flag("clue_old_photo") and not photo.held:
		var dp: DeliveryPoint = level.cooking.deliveries.get(27)
		if dp:
			photo.drop_at(dp.desk_top + Vector3(0.1, 0.01, 0.05), 0.0)
	start_danger("27")


# ------------------------------------------------------------------ DAY 3 윤서
func _yunseo27() -> void:
	var y: NPC = npcs.npc_at(26)
	if y == null:
		return
	_note("yunseo27")
	y.glance(npcs.seat_point(27), 6.0)
	y.say("(꺼진 27번 모니터에 대고) …거기 있어? 오늘은 대답 좀 해.", 5.0)


# ------------------------------------------------------------------ 지난밤 27번에 둔 그릇
func _empty_bowl_27() -> void:
	var dp: DeliveryPoint = level.cooking.deliveries.get(27)
	var bowl := Models.visual("ramen_bowl")
	if dp == null or bowl == null:
		return
	level.add_child(bowl)
	bowl.global_position = dp.desk_top + Vector3(-0.15, 0.002, 0.0)
	_note("empty_bowl_27")


# ------------------------------------------------------------------ DAY 4 앞치마 청년 (수칙 3)
func _spawn_apron() -> void:
	_note("apron")
	var at: Vector3 = npcs.graph.pos["counter_front"] + Vector3(0.4, 0.0, 0.0)
	apron = horror.spawn("ghost_worker", at, {"anim": "idle"})
	apron.face_point(at + Vector3(0, 0, 1))
	AudioDirector.play("door_bell", Vector3(9.0, 1.5, 1.0), -6.0)
	_apron_spot = Interactable.new()
	_apron_spot.name = "INT_apron"
	_apron_spot.target_id = "apron"
	_apron_spot.display_name = "앞치마 청년"
	_apron_spot.verb = "말 걸기"
	_apron_spot.box_size = Vector3(0.8, 1.8, 0.8)
	level.add_child(_apron_spot)
	_apron_spot.global_position = at + Vector3(0, 0.9, 0)
	_apron_spot.used.connect(func(_id): _apron_dialogue())
	GuideManager.register_target("apron", _apron_spot, {"label": "손님"})
	GuideManager.add_task(GuideTask.make("apron", "카운터 손님", [
		{"id": "talk", "text": "카운터 앞에 누가 서 있어요.", "target": "apron", "complete_on": "event:apron_done"},
	], "request"), true)
	hud.toast("chat", "카운터", "카운터 앞에 누가 서 있다.", 4.0)


func _apron_dialogue() -> void:
	if _apron_talked:
		return
	_apron_talked = true
	if is_instance_valid(apron):
		apron.face_point(npcs.player.global_position)
	hud.show_dialogue("앞치마 청년", "(젖은 앞치마에서 탄내가 난다) …창고 선반 뒤에 제 물건이 있어요.", ["무슨 물건이요?"])
	await hud.dialogue_choice
	hud.show_dialogue("앞치마 청년", "꺼내 주세요. 거기 두고 왔어요. …그날.", ["(창고 쪽을 돌아본다)", "여기 직원은 저밖에 없는데요…?"])
	await hud.dialogue_choice
	horror.remove(apron)
	apron = null
	if is_instance_valid(_apron_spot):
		_apron_spot.queue_free()
	GuideManager.unregister_target("apron")
	GuideManager.notify("event:apron_done")
	AudioDirector.play("whisper", npcs.player.global_position + Vector3.UP * 1.5, -4.0)
	hud.toast("chat", "", "돌아보니 아무도 없다. 바닥에 그을린 발자국만 창고 쪽으로 나 있다.", 6.0)


# ------------------------------------------------------------------ 창고 선반 (수칙 3)
func _setup_shelf() -> void:
	shelf_spot = Interactable.new()
	shelf_spot.name = "INT_storage_shelf"
	shelf_spot.target_id = "storage_shelf"
	shelf_spot.display_name = "철제 선반"
	shelf_spot.verb = "살펴보기"
	shelf_spot.box_size = Vector3(0.7, 1.9, 1.5)
	level.add_child(shelf_spot)
	shelf_spot.global_position = Vector3(13.4, 1.0, -14.8)
	shelf_spot.used.connect(func(_id): _shelf_dialogue())


func _shelf_dialogue() -> void:
	if hud.is_dialogue_open() or caught:
		return
	if phase == "finale":
		hud.flash_hint("…지금은 선반이 아니야. 숨어야 해.")   # 추격 중엔 수칙 3 선택지가 나오지 않는다
		return
	if GameState.flag("rule3_broken_day%d" % day):
		hud.flash_hint("선반이 조금 비틀어져 있다.")
		return
	hud.show_dialogue("철제 선반", "선반 뒤 벽을 두드려 보니 속이 빈 소리가 난다. 바닥에 끌린 자국이 있다.",
		["그만둔다. (수칙 3)", "선반을 밀어 본다."])
	var c: int = await hud.dialogue_choice
	if c != 1:
		return
	AudioDirector.play("shelf_fall", shelf_spot.global_position, -8.0)
	GameState.break_rule(2)
	_on_rule_broken(2)


# ------------------------------------------------------------------ 영수증 (DAY 2·5)
const RECEIPT := "세븐 PC방\n2016-12-02  03:09\n\n27번 좌석\n계란라면 ×1 ······ 4,000\n\n결제: 미결제\n담당: 민재\n\n(영수증 아래쪽이 검게 그을려 있다)"


func _receipt() -> void:
	_note("receipt")
	AudioDirector.play("ui_order_alert_distorted", Vector3(8.75, 1.0, -2.75), -4.0)
	hud.toast("chat", "카운터", "아무도 안 건드렸는데 영수증 프린터가 혼자 출력한다.", 5.0)
	GuideManager.add_task(GuideTask.make("receipt", "영수증", [
		{"id": "look", "text": "카운터로 가서 출력된 영수증을 보세요.", "target": "counter", "kind": "destination", "complete_on": "reach", "reach_radius": 1.5},
	], "work"), false)


func _read_receipt() -> void:
	_note("receipt_read")
	hud.doc.show_doc("영수증", RECEIPT)
	await get_tree().create_timer(1.2).timeout
	hud.say_self("…2016년? 이게 왜 지금 나와." if day < 5 else "…또 그 영수증이야. 오늘이 그날이라서?", 4.0)


# ------------------------------------------------------------------ DAY 5 벽 두드림
func _wall_knock() -> void:
	_note("wall_knock")
	hud.toast("chat", "", "창고 쪽에서 쿵, 쿵, 벽을 두드리는 소리가 난다.", 5.0)
	for i in 4:
		await _knock_at(5, Vector3(13.4, 1.0, -14.8))
		await get_tree().create_timer(6.0).timeout


## 홀 불이 몇 초 깜빡이다 돌아온다 (경고 없이, 분위기만)
func _lights_blink() -> void:
	_note("lights")
	var ls: Array = level.lights_by_zone.get("hall", [])
	AudioDirector.play("amb_electric_hum", npcs.player.global_position + Vector3.UP * 2.0, -2.0)
	for i in 10:
		if not horror.power_on:
			return
		for l in ls:
			if is_instance_valid(l):
				(l as Light3D).visible = randf() > 0.5
		await get_tree().create_timer(randf_range(0.08, 0.3)).timeout
	for l in ls:
		if is_instance_valid(l) and horror.power_on:
			(l as Light3D).visible = true


## v0.13.9 DAY 5 막판: 불이 어두워지고, 손님 전원이 의자째 돌아 나를 본다. 낄낄 웃고, 이상한 말을 하고 —
## 몇 초 뒤 아무 일 없었다는 듯 다시 모니터를 본다.
var face_lights: Array = []


func _all_stare() -> void:
	_note("all_stare")
	var pl: Player = npcs.player
	scene_lock = true                    # 다음 일·손님 증발이 이 장면 도중에 끼어들지 않게
	var who: Array = npcs.seated.values().filter(func(n): return is_instance_valid(n) and n.state == "seated")
	var energy: Dictionary = {}
	for z in level.lights_by_zone:
		for l in level.lights_by_zone[z]:
			if is_instance_valid(l) and (l as Light3D).visible:
				energy[l] = (l as Light3D).light_energy
				(l as Light3D).light_energy *= 0.12
	var amb: float = level.environment.ambient_light_energy if level.environment else 0.0
	if level.environment:
		level.environment.ambient_light_energy = 0.006
	AudioDirector.set_snapshot("silence")
	for num in seats.seats:
		if seats.seats[num]["status"] == "in_use":
			seats.set_screen(num, "monitor_off")
	await get_tree().create_timer(1.2).timeout
	var i := 0
	for n in who:
		if not is_instance_valid(n):
			continue
		n.face(pl.global_position - n.global_position)       # 의자째, 천천히가 아니라 한꺼번에
		var fl := OmniLight3D.new()                           # 꺼진 모니터 대신 얼굴만 희미하게
		fl.light_color = Color(0.75, 0.8, 0.9)
		fl.light_energy = 0.9
		fl.omni_range = 1.3
		level.add_child(fl)
		var tp: Vector3 = (pl.global_position - n.global_position)
		tp.y = 0.0
		fl.global_position = n.global_position + Vector3.UP * 1.25 + tp.normalized() * 0.55
		face_lights.append(fl)
		n.say(String(Story.STARE_LINES[i % Story.STARE_LINES.size()]), 5.5)
		AudioDirector.play("giggle", n.global_position + Vector3.UP * 1.2, 0.0)
		i += 1
		await get_tree().create_timer(0.18).timeout
	hud.say_self("왜… 다들 나를 보고 있어.", 3.5)
	await get_tree().create_timer(2.2).timeout
	for n in who:
		if is_instance_valid(n):
			AudioDirector.play("giggle", n.global_position + Vector3.UP * 1.2, 2.0)
	await get_tree().create_timer(3.2).timeout
	# 아무 일 없었다는 듯
	for fl in face_lights:
		if is_instance_valid(fl):
			fl.queue_free()
	face_lights.clear()
	for n in who:
		if is_instance_valid(n) and n.state == "seated":
			n.face(Vector3(0, 0, -1))
	for l in energy:
		if is_instance_valid(l):
			(l as Light3D).light_energy = energy[l]
	if level.environment:
		level.environment.ambient_light_energy = amb
	scene_lock = false
	for num in seats.seats:
		var s: Dictionary = seats.seats[num]
		if s["status"] == "in_use" and int(s.get("screen", 0)) > 0:
			seats.set_screen(num, SeatSystem.SCREEN_GAMES[int(s["screen"]) - 1])
	AudioDirector.set_snapshot("normal")
	hud.say_self("…방금 뭐였지.", 3.5)


## v0.13.10 귀신이 튀어나온 뒤: 숨을 몰아쉬며 혼잣말 (처음엔 "헉… 헉… 방금 그건 뭐였지?")
const AFTER_SCARE := ["헉… 헉… 방금 그건 뭐였지?", "…또야. 방금 분명히 있었어.", "숨이… 잘 안 쉬어져.", "보지 마. 아무것도 못 본 거야."]
var _scares_seen := 0


func _after_scare(kind: String) -> void:
	if not GameState.simple or kind in ["stare"]:
		return
	await get_tree().create_timer(1.0).timeout
	var pl: Player = npcs.player
	AudioDirector.play("breath_close", pl.global_position, -2.0)
	hud.say_self(AFTER_SCARE[mini(_scares_seen, AFTER_SCARE.size() - 1)], 3.5)
	_scares_seen += 1
	_note("after_scare:" + kind)
