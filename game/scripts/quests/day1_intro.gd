extends Node
## DAY 1 — the whole first night (Phase 7).
##   타이틀 → DAY 1 카드 → 출근(계단·출입문) → 김 사장 브리핑 → 업무수첩·매뉴얼·관리 PC
##   → 첫 주문(12번 계란라면, 튜토리얼) → 근무 시작: 22:00부터 시계가 흐름
##   → 주문·요청·새 손님·퇴실·좌석 정리가 게임 시각에 맞춰 들어옴 (할 일이 없으면 시계 ×3)
##   → 02:00 화장실 점검 (3번 칸 노크) → 03:00 27번 좌석 주문 알림 (업무수첩엔 없는 주문, 곧 사라짐)
##   → 06:00 마감 정산 → 하루 결산(★) → 다음 날 / 다시 하기
## Horror is ~10 % of the night, as in the design doc (DAY 1: 화장실 노크, 27번 주문 알림).
## The static task_* builders are kept for the guide-system tests.

signal day_finished(stats: Dictionary)

var hud: HUD
var orders: OrderManager
var requests: RequestManager
var seats: SeatSystem
var npcs: NPCDirector
var level: Node
var skip_title := false
var fast_tutorial := false           ## tests: skip the briefing dialogue
var test_mode := false               ## tests: never reload the scene
## [minutes after 22:00, event, args...]
const EVENTS := [
	[4, "order", 5, "kimchi_rice", []], [10, "order", 16, "jjapaghetti", ["cheese"]],
	[30, "request", "mouse", 8], [50, "request", "topup", 33],
	[70, "order", 19, "hotdog", []], [71, "order", 19, "icetea", []],
	[95, "request", "reboot", 19], [110, "walkin", "cust_late_m", 3],
	[135, "request", "toilet_paper", 23], [150, "logout", 15],
	[175, "request", "move", 5], [195, "order", 23, "americano", []],
	[215, "walkin", "cust_late_f", 2], [240, "toilet_check"],
	[270, "order_walkin", "egg_ramen"], [300, "ghost27"],
	[330, "logout", 33], [360, "request", "headset", 23],
	[390, "order", 8, "soda", []], [440, "logout", 12], [480, "close"],
]
## v0.12 간단 버전: 손님 몇 명, 이상한 손님(27번 주문) 하나, 자리 치우기 하나.
const EVENTS_SIMPLE := [
	[6, "order", 16, "hotdog", []], [30, "memo"], [60, "logout", 8], [120, "order", 12, "kimchi_rice", []],
	[180, "order", 26, "soda", []], [230, "monitors"], [270, "chat27"], [300, "ghost27"],
	[360, "order", 12, "soda", []], [440, "logout", 16], [480, "close"],
]
var events: Array = EVENTS          ## nights 2~5 replace this table
var day := 1
const IDLE_SPEEDUP := 3.0
const IDLE_JUMP := 2.5               ## 간단 버전: 할 일을 다 끝내고 이만큼 지나면 다음 일이 바로 온다
var _idle_t := 0.0
var scene_lock := false              ## 연출 장면 도중: 시간을 건너뛰지도, 다음 일을 내지도 않는다
var jump_ahead := true               ## tests that drive the night by hand turn it off
## Pacing: new work (orders, requests, walk-ins, check-outs) only comes in when the player has
## room — at most MAX_OPEN jobs open at once, and at least MIN_GAP real seconds after the last
## new job. Story / horror beats are never held back except by a job waiting before them.
const JOB_EVENTS := ["order", "request", "walkin", "order_walkin", "logout"]
var pacing := true                   ## tests that drive the clock by hand turn it off
var _job_gap := 999.0                ## real seconds since the last new job
var _last_job: Array = []
var _held_s := 0.0                   ## (debug) how long jobs were held back


func max_open() -> int:
	if GameState.simple:
		return 1 if day <= 3 else 2     # 간단 버전: DAY 4~5는 한 번에 두 개까지 — 갈수록 바빠진다
	return 1 if day == 1 else 2


func min_gap() -> float:
	if GameState.simple:
		return 3.0          # 간단 버전: 일은 한 번에 하나씩, 끝내면 곧바로 다음 일
	return 35.0 if day == 1 else 25.0


func open_jobs() -> int:
	var n := 0
	for t in GuideManager.tasks:
		if t.category in ["order", "request"] and not t.is_done():
			n += 1
	if npcs:
		for w in npcs.walkers:             # a walk-in still on the way (its check-in task comes on arrival)
			if is_instance_valid(w) and w.has_meta("hours") and not w.has_meta("task"):
				n += 1
	return n


func _gated(ev: Array) -> bool:
	if not (String(ev[1]) in JOB_EVENTS):
		return false
	# the second half of one customer's order (핫도그 + 아이스티) comes with the first
	if not _last_job.is_empty() and String(_last_job[1]) == "order" and String(ev[1]) == "order" \
			and ev[2] == _last_job[2] and float(ev[0]) - float(_last_job[0]) <= 2.0:
		return false
	if String(ev[1]) == "logout":
		return open_jobs() >= max_open() + 1     # leaving is not a job yet; the mess it leaves is
	return open_jobs() >= max_open() or _job_gap < min_gap()
const GHOST_LIFETIME := 90.0
const GHOST_LIFETIME_SIMPLE := 240.0
var phase := "title"                 ## title | commute | tutorial | work | closing | done
var fired: Array = []                ## event indices already run
var log_lines: Array = []            ## what happened, in order (tests / debugging)
var ghost: Dictionary = {}
var _ghost_t := 0.0
var briefing_done := false
var _brief_i := 0                    ## next briefing line (resumes there if Esc closed it)
var _brief_running := false
var _brief_auto := false             ## walked up to him once: started without pressing E
const BRIEF_AUTO_RADIUS := 2.3
const BRIEFING := [
	["오늘부터 일하기로 한 친구지? 어려운 건 없어. 주문 들어오면 만들어 주고, 손님 나가면 자리 치워 주면 돼.", "네. 알겠습니다."],
	["주문은 카운터 관리 프로그램으로 들어와. 라면은 조리기에 넣으면 알아서 끓으니까 쉬워.", "네."],
	["대신 수칙 세 개는 꼭 지켜. 업무수첩 첫 장에 적어 놨어.", "네."],
	["…특히 27번. 거긴 고장이야. 새벽 3시에 주문이 떠도 그냥 둬.", "…네."],
]
var _knocked := false
var _stalls_checked: Dictionary = {}


static func task_commute() -> GuideTask:
	return GuideTask.make("commute", "PC방으로 출근하세요.", [
		{"id": "stairs", "text": "지하 계단으로 내려가세요.", "target": "stairs_top", "kind": "destination", "complete_on": "reach", "reach_radius": 1.4, "point": true},
		{"id": "enter", "text": "출입문을 열고 PC방으로 들어가세요.", "target": "entrance_door", "kind": "destination", "complete_on": "zone:counter", "point": true},
		{"id": "boss", "text": "카운터 안쪽의 김 사장님에게 말을 거세요. (E)", "target": "boss", "complete_on": "event:briefing_done"},
		{"id": "notebook", "text": "카운터 위 업무수첩을 집으세요.", "target": "work_notebook"},
		{"id": "manual", "text": "주방 벽면 조리 매뉴얼을 확인하세요.", "target": "cooking_manual"},
		{"id": "seats", "text": "관리 PC에서 좌석 현황을 확인하세요.", "target": "counter_pc"},
	], "tutorial")


static func task_egg_ramen(seat := 12) -> GuideTask:
	var seat_id := "seat_%02d" % seat
	return GuideTask.make("order_egg_ramen_%d" % seat, "%02d번 좌석 · 계란라면을 조리하세요." % seat, [
		{"id": "accept", "text": "관리 PC에서 주문을 접수하세요.", "target": "counter_pc"},
		{"id": "kitchen", "text": "주방으로 가세요.", "target": "kitchen", "kind": "destination", "complete_on": "zone:kitchen"},
		{"id": "pot", "text": "냄비 보관대에서 냄비를 집으세요.", "target": "pot_storage"},
		{"id": "water", "text": "싱크대에서 물을 받으세요.", "target": "sink"},
		{"id": "noodle", "text": "선반에서 라면을 가져오세요.", "target": "ramen_shelf"},
		{"id": "soup", "text": "스프를 넣으세요.", "target": "soup"},
		{"id": "egg", "text": "계란 보관함에서 계란을 넣으세요.", "target": "egg_tray"},
		{"id": "heat", "text": "인덕션에서 끓이세요.", "target": "induction"},
		{"id": "tray", "text": "완성된 라면을 쟁반에 담으세요.", "target": "tray"},
		{"id": "deliver", "text": "%02d번 좌석으로 배달하세요." % seat, "target": seat_id, "kind": "destination", "complete_on": "reach", "reach_radius": 0.9},
		{"id": "return", "text": "카운터로 돌아가세요.", "target": "counter", "kind": "destination", "complete_on": "reach", "reach_radius": 1.2},
	], "order")


static func task_mouse_request(seat := 8) -> GuideTask:
	return GuideTask.make("req_mouse_%d" % seat, "%02d번 좌석 · 마우스가 안 돼요" % seat, [
		{"id": "spare", "text": "카운터 아래에서 여분 마우스를 꺼내세요.", "target": "spare_mouse"},
		{"id": "go", "text": "%02d번 좌석으로 가세요." % seat, "target": "seat_%02d" % seat, "kind": "destination", "complete_on": "reach", "reach_radius": 0.9},
	], "request")


func start() -> void:
	if GameState.simple and day == 1 and events == EVENTS:
		events = with_voices(EVENTS_SIMPLE, 1)
	seats.running = false
	hud.set_clock("")
	if not skip_title:
		await hud.screens.show_day_card("DAY 1", "11월 28일 금요일 · 밤 9시 55분 · 비")
		_autosave()
	phase = "commute"
	hud.set_clock("21:55")
	if npcs:
		npcs.spawn_boss()
		GuideManager.register_target("boss", npcs.boss.talk_spot, {"label": "김 사장"})
		npcs.boss.talk_spot.verb = "말 걸기 (인수인계)"
		npcs.talk_hooks.append(_story_talk)
	GuideManager.set_tutorial(true)
	var commute := task_commute()
	if GameState.simple:                 # the cooking manual is not needed any more: the guide cooks with you
		commute.steps = commute.steps.filter(func(s): return s.get("id", "") != "manual")
	GuideManager.add_task(commute, true)
	if orders and not orders.delivery_result.is_connected(_on_delivered):
		orders.delivery_result.connect(_on_delivered)
	var nb: Pickable = level.get_pickable("work_notebook") if level and level.has_method("get_pickable") else null
	if nb and not nb.picked.is_connected(_on_notebook):
		nb.picked.connect(_on_notebook)
	GuideManager.objective_changed.connect(_on_objective)
	GuideManager.task_finished.connect(_on_finished)
	hud.program.day_closed.connect(_on_day_closed)
	_note("start")


func _note(s: String) -> void:
	log_lines.append(s)


## Checkpoint: the start of every night.
func _autosave() -> void:
	if test_mode:
		return
	GameState.day = day
	if GameState.save_game():
		hud.toast("chat", "저장됨", "DAY %d 시작 지점" % day, 3.0)


func _on_objective() -> void:
	pass


## 김 사장's hand-over. Required story first: until it is done, talking to him (from any
## distance the talk prompt shows) runs the briefing, never his everyday lines. Esc closes it;
## talking to him again resumes at the line where it stopped.
func _story_talk(n: NPC) -> bool:
	if npcs == null or n != npcs.boss or briefing_done:
		return false
	if not _brief_running:
		_run_briefing()
	return true


func _boss_step_current() -> bool:
	var t := GuideManager.get_task("commute")
	return t != null and t.current().get("id", "") == "boss"


func _run_briefing() -> void:
	if briefing_done or _brief_running:
		return
	_brief_running = true
	_note("briefing")
	if fast_tutorial:
		_brief_i = BRIEFING.size()
	var boss: NPC = npcs.boss if npcs else null
	while _brief_i < BRIEFING.size():
		if boss and is_instance_valid(boss) and npcs.player:
			boss.face(npcs.player.global_position - boss.global_position)
			boss.play("talk")
		var line: Array = BRIEFING[_brief_i]
		hud.show_dialogue("김 사장", line[0], [line[1]], true)
		var c: int = await hud.dialogue_choice
		if c < 0:                       # Esc: stop here, resume later
			_brief_running = false
			if boss and is_instance_valid(boss):
				boss.play("idle")
			hud.toast("chat", "김 사장", "사장님에게 다시 말을 걸면 이어서 들을 수 있습니다.", 4.0)
			_note("briefing_paused_%d" % _brief_i)
			return
		_brief_i += 1
	_brief_running = false
	briefing_done = true
	_note("briefing_done")
	_end_briefing()


## Hand-over finished (or skipped by a test / an old save): the boss's ordinary talk again, no
## guide target, he goes home.
func _end_briefing() -> void:
	briefing_done = true
	if npcs and npcs.boss and is_instance_valid(npcs.boss):
		npcs.boss.talk_spot.verb = "말 걸기"
	GuideManager.unregister_target("boss")
	GuideManager.notify("event:briefing_done")
	if npcs:
		npcs.boss_leave()


func _on_finished(task: GuideTask) -> void:
	if task.id == "commute":
		if not briefing_done:
			_end_briefing()
			if npcs:
				npcs.boss_leave()
		phase = "tutorial"
		hud.set_clock("22:00")
		var first := orders.create(12, "egg_ramen", [], "no_break", true)
		first["late"] = true            # learning the kitchen: the first customer doesn't chase
		first["task"].finished.connect(_on_first_order_done, CONNECT_ONE_SHOT)
		_note("first_order")
	elif task.id == "toilet_check":
		_note("toilet_checked")


## 업무수첩 첫 장: 근무 수칙 세 개 (picked up on the commute).
func _on_notebook(_p) -> void:
	if not GameState.simple or _rules_shown:
		return
	_rules_shown = true
	var body := ""
	for i in GameState.RULES.size():
		body += "%d. %s\n\n" % [i + 1, GameState.RULES[i]]
	body += "그 외엔 편하게 해도 돼.  — 사장"
	await get_tree().process_frame
	hud.doc.show_doc("근무 수칙", body)


var _rules_shown := false
var _talked_first: Dictionary = {}


## A regular's first delivery of the night: they say one more thing (the story, a line at a time).
## Food left at 27 for the 03:00 order breaks rule 2.
func _on_delivered(seat: int, ok: bool, _line: String) -> void:
	if not ok or not GameState.simple or npcs == null or _talked_first.has(seat):
		return
	var n: NPC = npcs.npc_at(seat)
	if n == null:
		return
	var line := ""
	if day == 1:
		var lines: Array = Story.TALK.get(day, {}).get(n.char_id, [])
		if lines.is_empty():
			return
		line = lines[0] if n.char_id != "cust_hoodie_f" else "…고마워요."
	else:
		line = String(Story.TALK_SIMPLE.get(day, {}).get(n.char_id, ""))
		if line == "":
			return
	_talked_first[seat] = true
	await get_tree().create_timer(2.6).timeout
	if is_instance_valid(n):
		n.say(line, 5.0)
		if n.char_id == "cust_hoodie_f":
			n.glance(npcs.seat_point(27), 5.0)


func _on_first_order_done(_t) -> void:
	GuideManager.set_tutorial(false)   # after the first order: pointers only when needed
	phase = "work"
	seats.clock = float(SeatSystem.SHIFT_START)
	seats.running = true
	hud.toast("chat", "근무 시작", "오전 6시까지 혼자 근무합니다. 할 일은 업무수첩(Tab)에.")
	_note("work")


# ------------------------------------------------------------------ the night
func _process(delta: float) -> void:
	if phase == "commute" and not briefing_done and not _brief_running and not _brief_auto and _boss_step_current() \
			and npcs and npcs.boss and npcs.player and not hud.is_menu_open():
		var d: Vector3 = npcs.player.global_position - npcs.boss.global_position
		d.y = 0.0
		if d.length() < BRIEF_AUTO_RADIUS:
			_brief_auto = true            # walking up to him starts it once; after Esc, E resumes
			_run_briefing()
	if phase == "work":
		var m := seats.shift_minutes()
		hud.set_clock(seats.clock_text())
		# nothing to do → the night moves on faster
		var busy := GuideManager.tasks.size() > 0 or (npcs and not npcs.walkers.is_empty())
		if GameState.simple:
			# 나가는 손님·자리로 돌아가는 손님은 일이 아니다: 할 일(주문·요청)이나 응대할 손님만 센다
			busy = scene_lock or open_jobs() > 0 or GuideManager.tasks.any(func(x): return not x.is_done() and x.category in ["order", "request", "story"])
			if npcs:
				for w in npcs.walkers:
					if is_instance_valid(w) and w.state in ["at_counter", "complaining", "arguing"]:
						busy = true
		seats.time_scale = 0.0 if scene_lock else (1.0 if busy else IDLE_SPEEDUP)
		# 간단 버전: 시간표대로 오되, 다 해 버렸으면 기다리지 않고 다음 일의 시각으로 바로 넘어간다
		_idle_t = 0.0 if busy or not GameState.simple or (not ghost.is_empty() and ghost.get("status", "") == "pending") else _idle_t + delta
		if _idle_t > IDLE_JUMP and jump_ahead:
			_idle_t = 0.0
			for i in events.size():
				if i in fired:
					continue
				var jump := float(events[i][0]) - m
				if jump > 0.5:
					seats.clock += jump
					if String(events[i][1]) != "close":   # skipping to 06:00 doesn't use up anyone's time
						seats.advance(jump)
					m = seats.shift_minutes()
					hud.set_clock(seats.clock_text())
					_note("jump:%d" % int(jump))
				break
		# the breather counts from the moment the player is free again, not from the last job
		_job_gap = 0.0 if open_jobs() >= max_open() else _job_gap + delta
		for i in events.size():
			if i in fired or m < float(events[i][0]):
				continue
			if pacing and _gated(events[i]):
				# the player is still busy: hold this job (and the clock) until there is room —
				# the night's order of events stays the same, it just waits for you
				seats.time_scale = 0.0
				_held_s += delta
				break
			fired.append(i)
			if String(events[i][1]) in JOB_EVENTS:
				_job_gap = 0.0
				_last_job = events[i]
			_run(events[i])
		if not ghost.is_empty() and ghost.get("status", "") == "delivered_nobody" and not ghost.get("rule_noted", false):
			ghost["rule_noted"] = true       # food left at 27 for the 03:00 order: 수칙 2 broken
			GameState.break_rule(1)
			_on_rule_broken(1)
			_note("rule2_broken")
		if not ghost.is_empty() and ghost["status"] in ["pending", "accepted"]:
			_ghost_t += delta
			var near := npcs and npcs.player and npcs.player.global_position.distance_to(npcs.seat_point(27)) < 2.2
			if GameState.simple:
				# v0.12: bringing food to 27 is a choice (수칙 2) — the order waits for you
				var carrying: bool = npcs != null and npcs.player and npcs.player.held != null and Vessel.of(npcs.player.held) != null \
					and not Vessel.of(npcs.player.held).is_empty()
				near = near and not carrying
				if (_ghost_t > GHOST_LIFETIME_SIMPLE and ghost.get("status", "") != "accepted") or near:
					_vanish_ghost()
			elif _ghost_t > GHOST_LIFETIME or near:
				_vanish_ghost()


func _run(ev: Array) -> void:
	_note(String(ev[1]) + ("" if ev.size() < 3 else ":" + str(ev[2])))
	match ev[1]:
		"order":
			if seats.seats.get(ev[2], {}).get("status", "") == "in_use":
				_menu_intro(String(ev[3]))
				orders.create(ev[2], ev[3], ev[4])
		"order_walkin":
			for num in seats.seats:
				if seats.seats[num].get("char", "").begins_with("cust_late"):
					orders.create(num, ev[2], [])
					break
		"request":
			if seats.seats.get(ev[3], {}).get("status", "") == "in_use":
				if ev[2] == "topup":      # the customer asks because the time is nearly up
					seats.seats[ev[3]]["remain"] = minf(float(seats.seats[ev[3]]["remain"]), 8.0)
					seats.advance(0.0)
				requests.create(ev[2], ev[3])
		"logout":
			seats.logout(ev[2])
		"walkin":
			if npcs:
				npcs.walk_in(ev[2], ev[3])
		"toilet_check":
			_start_toilet_check()
		"ghost27":
			_ghost_order(String(ev[2]) if ev.size() > 2 else "late")
		"memo":
			_memo()
		"self":
			hud.say_self(String(ev[2]))
		"mutter":
			_mutter()
		"chat27":
			_chat27()
		"monitors":
			_monitors()
		"close":
			_begin_closing()


# ------------------------------------------------------------------ 02:00 화장실 점검
static func task_toilet_check() -> GuideTask:
	return GuideTask.make("toilet_check", "화장실 점검 (02:00)", [
		{"id": "go", "text": "화장실로 가세요.", "target": "toilet", "kind": "destination", "complete_on": "zone:toilet"},
		{"id": "s1", "text": "1번 칸을 확인하세요.", "target": "stall_1", "complete_on": "interact:stall_1"},
		{"id": "s2", "text": "2번 칸을 확인하세요.", "target": "stall_2", "complete_on": "interact:stall_2"},
		{"id": "s3", "text": "3번 칸을 확인하세요.", "target": "stall_3", "complete_on": "interact:stall_3"},
	], "work")


## v0.13.13 날마다 메뉴가 조금씩 다르다: 처음 나오는 메뉴는 한 번 알려 준다
func _menu_intro(menu: String) -> void:
	if not GameState.simple:
		return
	var key := "menu_seen_" + menu
	if day >= 2 and not GameState.flag(key) and RecipeBook.MENUS.has(menu):
		hud.toast("chat", "새 메뉴", Loc.t("처음 들어온 메뉴예요: {0}. 업무수첩 안내를 따라 하면 돼요.").format([Loc.t(RecipeBook.MENUS[menu]["name"])]), 6.0)
	GameState.set_flag(key)


func _start_toilet_check() -> void:
	if GameState.simple:
		# 간단 버전: 수칙이 아니라 손님 채팅으로 — "맨 끝 칸이 잠겨 있어요"
		var t := task_toilet_check()
		t.title = "화장실 확인"
		t.category = "request"
		GuideManager.add_task(t, true)
		var who := 0
		for num in seats.seats:
			if seats.seats[num]["status"] == "in_use":
				who = num
				break
		if who > 0:
			requests.post(who, "customer", "화장실 맨 끝 칸 계속 잠겨 있는데요… 안에서 아무 소리도 안 나요.")
		hud.toast("chat", "%02d번 좌석" % who if who > 0 else "카운터", "화장실 맨 끝 칸이 잠겨 있대요.")
	else:
		GuideManager.add_task(task_toilet_check(), false)
		hud.toast("chat", "야간 근무 수칙 3", "화장실 2시간마다 점검")
	for i in [1, 2, 3]:
		var it: Interactable = Interactable.by_target.get("stall_%d" % i)
		if it and not it.used.is_connected(_on_stall):
			it.used.connect(_on_stall)
		# 칸 문은 전부 닫혀 있고, 맨 끝 칸은 안에서 잠겨 있다
		var d := it as Door
		if d:
			d.set_open(false, true)
			d.locked = i == 3
			d._update_verb()


func _on_stall(id: String) -> void:
	if phase != "work" or GuideManager.get_task("toilet_check") == null:
		return
	var door := Interactable.by_target.get(id) as Door
	if door and not door.is_open:
		return                      # 닫은 건 확인이 아니다
	_stalls_checked[id] = true
	if id == "stall_3":
		_knocked = true
		GameState.set_flag("opened_stall3")
		AudioDirector.set_snapshot("normal")
		hud.flash_hint("…아무도 없다.")
		hud.say_self("…아무도 없어. 분명히 안에서 잠겨 있었는데.", 3.5)
		AudioDirector.play("door_wood", (Interactable.by_target["stall_3"] as Node3D).global_position, -10.0)
		_note("stall3_empty")
		return
	hud.flash_hint("…비어 있다.")
	if _stalls_checked.size() == 2 and not _knocked:
		_knock()


func _knock() -> void:
	_note("knock")
	var at: Vector3 = (Interactable.by_target["stall_3"] as Node3D).global_position
	AudioDirector.set_snapshot("silence")
	for round in 2:
		await get_tree().create_timer(0.9 if round == 0 else 1.6).timeout
		if _knocked:
			break
		for k in 3:
			AudioDirector.play("knock", at, -2.0 - round * 4.0)
			await get_tree().create_timer(0.32).timeout
	# 노크가 멎으면 — 딸깍. 3번 칸 잠금이 안에서 풀린다
	await get_tree().create_timer(1.2).timeout
	var d3 := Interactable.by_target.get("stall_3") as Door
	if d3 and d3.locked:
		d3.locked = false
		d3._update_verb()
		AudioDirector.play("door_metal", at, -14.0)
		hud.flash_hint("…딸깍.")
	await get_tree().create_timer(4.8).timeout
	if not _knocked:
		AudioDirector.set_snapshot("normal")


# ------------------------------------------------------------------ 03:00 27번 주문 알림
func _ghost_order(request := "late") -> void:
	ghost = orders.create_ghost(27, "egg_ramen", request)
	_ghost_t = 0.0
	# every keyboard in the hall stops for a moment; the dead monitor at 27 lights up once
	AudioDirector.set_snapshot("silence")
	seats.set_screen(27, "monitor_login")
	await get_tree().create_timer(1.6).timeout
	seats.set_screen(27, "monitor_off")
	await get_tree().create_timer(1.2).timeout
	AudioDirector.set_snapshot("normal")


# ------------------------------------------------------------------ v0.13.3 미스터리 · 작은 공포
var memo_spot: Interactable


## 준호의 메모가 오늘 밤의 자리에 나타난다 — 읽으면 수첩처럼 열린다.
func _memo() -> void:
	var m: Array = Story.MEMOS.get(day, [])
	if m.is_empty() or is_instance_valid(memo_spot):
		return
	var at: Vector3 = m[2]
	if at == Vector3.ZERO and level.cooking.deliveries.has(27):
		at = (level.cooking.deliveries[27] as DeliveryPoint).desk_top + Vector3(-0.42, 0.0, 0.0)
	# settle on whatever is under it (desk, counter, floor)
	var space: PhysicsDirectSpaceState3D = (level as Node3D).get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.35, 0), at - Vector3(0, 0.8, 0), 0xFFFFFFFF & ~Interactable.LAYER_INTERACT)
	var hit: Dictionary = space.intersect_ray(rq)
	if absf(at.y - 0.797) < 0.01:
		at.y = 0.807                     # the counter top (its collider has a raised hidden lip)
	elif not hit.is_empty():
		at = hit["position"] + Vector3(0, 0.014, 0)   # colliders sit a little under the visible tops
	var note := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.095, 0.003, 0.095)
	note.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.98, 0.9, 0.42) if day < 5 else Color(0.78, 0.74, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.45, 0.4, 0.12)
	mat.roughness = 0.9
	note.material_override = mat
	note.name = "memo_day%d" % day
	level.add_child(note)
	note.global_position = at + Vector3(0, 0.001, 0)
	note.rotation.y = 0.3 * day
	var tid := "memo_d%d" % day
	memo_spot = Interactable.new()
	memo_spot.name = "INT_" + tid
	memo_spot.target_id = tid
	memo_spot.display_name = "메모지"
	memo_spot.verb = "읽기"
	memo_spot.box_size = Vector3(0.3, 0.2, 0.3)
	level.add_child(memo_spot)
	memo_spot.global_position = at + Vector3(0, 0.06, 0)
	memo_spot.used.connect(func(_id): _read_memo(note))
	GuideManager.register_target(tid, memo_spot, {"label": "메모지"})
	GuideManager.add_task(GuideTask.make("memo", "메모지", [
		{"id": "read", "text": String(m[3]), "target": tid, "complete_on": "memo:%d" % day},
	], "work"), false)
	AudioDirector.play("paper_flip", at, -4.0)
	hud.toast("chat", "", String(m[3]), 5.0)
	_note("memo")


func _read_memo(note: Node3D) -> void:
	var m: Array = Story.MEMOS.get(day, [])
	GameState.set_flag("memo_day%d" % day)
	GuideManager.notify("memo:%d" % day)
	GuideManager.unregister_target("memo_d%d" % day)
	AudioDirector.play("paper_flip", memo_spot.global_position)
	hud.doc.show_doc(String(m[0]), String(m[1]))
	if is_instance_valid(note):
		note.queue_free()
	memo_spot.queue_free()
	_note("memo_read")
	if GameState.simple and day == 3 and not GameState.flag("watched_recording"):
		_tape_task()


## v0.13.11 DAY 3 메모를 읽으면: 녹화본을 어디서 찾는지 알려 주는 (선택) 일 — 안 해도 밤은 계속된다
func _tape_task() -> void:
	var hd: Pickable = level.get_pickable("CLUE_hard_disk")
	if hd == null or GuideManager.get_task("tape") != null:
		return
	GuideManager.register_target("hard_disk", hd, {"label": "하드디스크"})
	GuideManager.add_task(GuideTask.make("tape", "2016년 녹화본 (선택)", [
		{"id": "find", "text": "창고 선반에서 CCTV 하드디스크를 찾으세요.", "target": "hard_disk", "kind": "object", "complete_on": "pickup:clue_hard_disk", "point": true},
		{"id": "play", "text": "하드디스크를 든 채 카운터 CCTV 모니터에 사용하세요 (E).", "target": "cctv", "complete_on": "interact:cctv"},
	], "work"), false)


const MUTTER_AT := {1: [90, 210], 2: [60, 190, 360], 3: [80, 230, 350], 4: [60, 160, 250], 5: [30, 90, 150, 230]}


## 시간표에 알바생 혼잣말과 손님 중얼거림을 끼워 넣는다 (시각 순)
static func with_voices(evs: Array, d: int) -> Array:
	var out: Array = evs.duplicate()
	for line in Story.SELF_TALK.get(d, []):
		out.append([int(line[0]), "self", String(line[1])])
	for m in MUTTER_AT.get(d, []):
		out.append([int(m), "mutter"])
	out.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	return out


## 앉아 있는 손님 한 명이 혼잣말 (오늘 밤의 목록에서)
func _mutter() -> void:
	var lines: Array = Story.MUTTER.get(day, [])
	if lines.is_empty() or npcs == null:
		return
	var who: Array = npcs.seated.values().filter(func(n): return is_instance_valid(n) and n.state == "seated")
	if who.is_empty():
		return
	var n: NPC = who[randi() % who.size()]
	_mutter_i += 1
	n.say(String(lines[_mutter_i % lines.size()]), 4.0)
	AudioDirector.play("npc_hmm", n.global_position + Vector3.UP * 1.2, -6.0)
	_note("mutter")


var _mutter_i := -1


## 빈 27번 좌석에서 채팅이 온다.
func _chat27() -> void:
	var t: String = Story.CHAT27.get(day, "")
	if t == "":
		return
	AudioDirector.play("ui_order_alert_distorted", null, -10.0)
	requests.post(27, "customer", t)
	_note("chat27")


## 홀의 모니터가 한꺼번에 같은 화면이 됐다가 돌아온다. 손님들은 아무도 모른다.
func _monitors() -> void:
	_note("monitors")
	var before: Dictionary = {}
	for num in seats.seats:
		before[num] = seats.seats[num]["status"]
		seats.set_screen(num, "monitor_login")
	AudioDirector.set_snapshot("silence")
	AudioDirector.play("pc_power", npcs.seat_point(27) + Vector3.UP if npcs else Vector3.ZERO, -4.0)
	await get_tree().create_timer(2.2).timeout
	for num in seats.seats:
		var s: Dictionary = seats.seats[num]
		if s["status"] == "in_use" and int(s.get("screen", 0)) > 0:
			seats.set_screen(num, SeatSystem.SCREEN_GAMES[int(s["screen"]) - 1])
		elif num == 27:
			seats.set_screen(num, "monitor_off")
	AudioDirector.set_snapshot("normal")


## nights 2~5 answer a broken rule with a warning (night.gd)
func _on_rule_broken(_idx: int) -> void:
	pass


func _vanish_ghost() -> void:
	orders.vanish(ghost)
	_note("ghost_vanished")
	hud.toast("chat", "관리 프로그램", "주문 내역을 찾을 수 없습니다. (27번 좌석: 점검중)")


# ------------------------------------------------------------------ 06:00 마감
func _begin_closing() -> void:
	phase = "closing"
	seats.running = false
	seats.time_scale = 1.0
	hud.set_clock("06:00")
	hud.program.can_close_day = true
	GuideManager.add_task(GuideTask.make("close_day", "마감 정산 (06:00)", [
		{"id": "close", "text": "관리 PC 정산 탭에서 [마감 정산]을 누르세요.", "target": "counter_pc", "complete_on": "close_day"},
	], "work"), true)
	hud.toast("chat", "오전 6시", "근무가 끝났습니다. 관리 PC에서 마감 정산을 하세요.")


func day_stats() -> Dictionary:
	var open_orders := orders.orders.filter(func(o): return not o.get("ghost", false)).size()
	var open_req := requests.open_requests().size()
	var late := orders.late_orders + requests.late
	var stars := 5
	stars -= orders.failed
	stars -= orders.meh / 3              # 아쉬운 음식은 별점만 조금
	stars -= late / 2
	stars -= (open_orders + open_req) / 2
	stars = clampi(stars, 1, 5)
	var text := "근무          22:00 – 06:00\nPC 이용료     %s원\n음식 판매     %s원\n배달 완료     %d건   (잘못 배달 %d건 · 아쉬운 음식 %d건)\n요청 처리     %d건\n늦은 응대     %d건\n남은 업무     %d건" % [
		_won(seats.pc_revenue), _won(orders.revenue), orders.served.size(), orders.failed, orders.meh,
		requests.done_count, late, open_orders + open_req]
	var msg := ""
	if day > 1 and GameState.simple:
		msg = "사장님 문자: 수고했다. 내일도 10시." if stars >= 3 else "사장님 문자: …손님들이 늦는다고 하더라. 내일은 좀 빨리 하자."
	elif stars >= 4:
		msg = "사장님 문자: 첫날치곤 잘했네. 내일도 10시까지 와."
	elif stars >= 2:
		msg = "사장님 문자: 처음이니까 그럴 수 있어. 내일은 좀 더 빨리 하자."
	else:
		msg = "사장님 문자: …손님들 불만이 많더라. 내일 얘기 좀 하자."
	if ghost.get("status", "") == "delivered_nobody":
		if GameState.simple:
			msg += "\n사장님 문자: 27번에 라면 그릇은 뭐야? 수칙 읽었지? 3시 주문은 그냥 두라니까."
		else:
			msg += "\n사장님 문자: 근데 27번 자리에 라면 그릇은 뭐야? 거기 아무도 안 앉잖아."
		GameState.set_flag("fed_27_day%d" % day)
	if GameState.simple and GameState.flag("rule1_broken_day%d" % day):
		msg += "\n사장님 문자: 27번에 누가 앉았다며? …내가 받지 말랬지."
	if GameState.simple and GameState.flag("rule3_broken_day%d" % day):
		msg += "\n사장님 문자: 창고 선반 건드렸지. CCTV에 다 나와. …다시는 하지 마."
	var broke_any := false
	for r in 3:
		broke_any = broke_any or GameState.flag("rule%d_broken_day%d" % [r + 1, day])
	if GameState.simple and not broke_any and ghost.get("status", "") != "delivered_nobody":
		msg += "\n사장님 문자: 수칙도 잘 지켰고. 그렇게만 하면 돼."
	return {"stars": stars, "text": text, "message": msg, "late": late, "open": open_orders + open_req}


static func _won(v: int) -> String:
	var s := str(v)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out


func _on_day_closed() -> void:
	if phase != "closing":
		return
	phase = "done"
	var st := day_stats()
	_note("summary")
	hud.screens.show_summary(day, st)
	day_finished.emit(st)
	if test_mode:
		return
	var choice: String = await hud.screens.summary_choice
	hud.screens.hide_summary()
	if choice == "next":
		GameState.next_day(st)
		GameState.save_game()
	else:
		GameState.reset()
		GameState.delete_save()
	get_tree().reload_current_scene()
