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

var horror: HorrorDirector
var phone: CounterPhone
var _pending: Dictionary = {}          ## beats waiting for the right moment (player in the right place)
var _headset_done := false
var _scene_a_seat := 0
var _chase_tries := 0


func start() -> void:
	day = GameState.day
	events = NIGHTS.get(day, [])
	phase = "commute"
	seats.running = false
	var card: Array = Story.DAY_CARDS[day]
	await hud.screens.show_day_card(card[0], card[1])
	_autosave()
	hud.set_clock("21:55")
	GuideManager.set_tutorial(false)
	GuideManager.add_task(GuideTask.make("commute", "출근하기", [
		{"id": "stairs", "text": "지하 계단으로 내려가세요.", "target": "stairs_top", "kind": "destination", "complete_on": "reach", "reach_radius": 1.4},
		{"id": "enter", "text": "PC방으로 들어가세요.", "target": "entrance_door", "kind": "destination", "complete_on": "zone:counter"},
		{"id": "counter", "text": "카운터로 가세요.", "target": "counter", "kind": "destination", "complete_on": "reach", "reach_radius": 1.4},
	], "work"), true)
	GuideManager.task_finished.connect(_on_finished)
	hud.program.day_closed.connect(_on_day_closed)
	var dist: Interactable = Interactable.by_target.get("distribution_board")
	if dist:
		dist.verb = "차단기 올리기"
		dist.used.connect(func(_id): if horror and not horror.power_on: horror.restore_power())
	horror.power_restored.connect(_on_power_restored)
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


func _run(ev: Array) -> void:
	match ev[1]:
		"phone":
			_note("phone:" + String(ev[2]))
			phone.ring(ev[2], Story.CALLS[ev[2]])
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
			horror.cctv_sitter()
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
		_:
			super._run(ev)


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
	GuideManager.add_task(GuideTask.make("power", "정전 — 전기실 차단기", [
		{"id": "go", "text": "손전등(F)을 켜고 전기실로 가세요.", "target": "electrical_room", "kind": "destination", "complete_on": "zone:electrical_room"},
		{"id": "board", "text": "배전반의 차단기를 올리세요.", "target": "distribution_board", "complete_on": "interact:distribution_board"},
	], "work"), true)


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
		{"id": "hide", "text": "창고에 숨어 문을 닫으세요.", "target": "storage", "kind": "destination", "complete_on": "chase:hidden"},
	], "story"), true)
	horror.chase("c_toilet")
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
	hud.show_dialogue("비상구 철문", "철문 너머에서 누군가 두드린다. 손잡이가 차갑다.", ["문을 연다.", "돌아선다."])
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
		door.set_open(true)
		AudioDirector.set_snapshot("silence")
		if code == "true_open":
			# 민재 walks past you and out of the door
			var m := horror.spawn("ghost_worker", npcs.player.global_position + Vector3(-0.8, 0.0, 0.3), {"anim": "idle"})
			m.face_point(npcs.player.global_position)
			await get_tree().create_timer(1.6).timeout
			m.walk(PackedVector3Array([door.leaf.global_position + Vector3(0.5, -door.leaf.global_position.y, -1.2)]), 1.0)
			await get_tree().create_timer(3.0).timeout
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
