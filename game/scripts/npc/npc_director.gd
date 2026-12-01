class_name NPCDirector
extends Node
## Puts people in the PC방 and keeps them in step with the systems:
##   SeatSystem   login/logout/move   → customers sit down, leave through the door, change seats
##   RequestManager                    → the caller raises a hand (or slumps at a frozen PC)
##   OrderManager.delivery_result      → speech bubble with the reaction, nod, then eats
##   walk_in()                         → a new customer comes down the stairs, rings the door bell,
##                                       waits at the counter; talking to them = 결제 + 자리 안내
##   김 사장 (boss)                    → waits behind the counter on Day 1, leaves after the briefing
## Seated customers idle on their own: mostly playing, sometimes leaning back, coughs, creaks.

signal walkin_ready(npc: NPC)
signal checked_in(npc: NPC, seat: int)
signal npc_left(npc: NPC)

const DOOR_POINT := Vector3(4.4, 0.0, -1.62)
const DESK_DIR := Vector3(0, 0, -1)          # every desk faces north
const PRICE := SeatSystem.PRICE_PER_HOUR

var level: Node
var seats: SeatSystem
var requests: RequestManager
var orders: OrderManager
var hud: HUD
var player: Node3D
var graph := NavGraph.new()
var seated: Dictionary = {}                   ## seat → NPC
var walkers: Array = []                       ## NPCs on their way / at the counter
var boss: NPC
var ready_done := false
var _door: Door
var _door_by_npc := false
var _door_close_t := 0.0
var _rng := RandomNumberGenerator.new()
var _mood_t: Dictionary = {}                  ## NPC → seconds until the next idle change
var _hold_anim: Dictionary = {}               ## NPC → [anim, seconds] temporary override
var _sound_t := 6.0
var _walkin_n := 0


func setup(lvl: Node, seat_sys: SeatSystem, req: RequestManager, om: OrderManager) -> void:
	level = lvl
	seats = seat_sys
	requests = req
	orders = om
	_rng.seed = 1127
	_door = level.doors.get("door_entrance")
	graph.build(level)
	graph.build_back(level)
	await get_tree().physics_frame
	await get_tree().physics_frame
	graph.validate(get_viewport().get_world_3d().direct_space_state)
	seats.logged_out.connect(_on_logout)
	seats.kicked.connect(_on_kicked)
	seats.moved.connect(_on_move)
	requests.request_added.connect(_on_request)
	requests.request_done.connect(_on_request_done)
	orders.delivery_result.connect(_on_delivery)
	# whoever is already logged in at the start of the shift is sitting there
	for num in seats.seats:
		var s: Dictionary = seats.seats[num]
		if s["status"] == "in_use" and s.get("char", "") != "":
			spawn_seated(num, s["char"])
	ready_done = true


func _make(id: String) -> NPC:
	var info: Dictionary = Roster.PEOPLE.get(id, {"label": id}).duplicate()
	var meta: Dictionary = _meta().get(id, {})
	info["height"] = meta.get("height", 1.72)
	var n := NPC.make(id, info)
	n.surface_at = level.surface_at
	level.add_child(n)
	n.talked.connect(_on_talk)
	return n


static var _meta_cache: Dictionary = {}


static func _meta() -> Dictionary:
	if _meta_cache.is_empty():
		_meta_cache = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/characters/characters.json"))
	return _meta_cache


func seat_point(num: int) -> Vector3:
	return (level.seats[num] as Node3D).global_position


func spawn_seated(num: int, id: String) -> NPC:
	var n := _make(id)
	n.seat = num
	n.place_seated(seat_point(num), DESK_DIR)
	seated[num] = n
	_mood_t[n] = _rng.randf_range(8.0, 25.0)
	return n


func npc_at(num: int) -> NPC:
	return seated.get(num)


# ------------------------------------------------------------------ walking helpers
func _walk(n: NPC, from: String, to: String) -> void:
	var pts := graph.path(from, to)
	n.walk_path(pts)
	if not pts.is_empty():
		await n.arrived


func _leave(n: NPC, from: String) -> void:
	walkers.append(n)
	await _walk(n, from, "street")
	walkers.erase(n)
	npc_left.emit(n)
	n.state = "gone"
	n.queue_free()


# ------------------------------------------------------------------ walk-in customers
## A new customer arrives from the street and waits at the counter.
func walk_in(id: String, hours := 3) -> NPC:
	var n := _make(id)
	n.global_position = graph.pos["street"]
	n.set_meta("hours", hours)
	walkers.append(n)
	_walkin_n += 1
	var tid := "walkin_%d" % _walkin_n
	n.set_meta("guide_id", tid)
	n.talk_spot.target_id = tid
	GuideManager.register_target(tid, n.talk_spot, {"label": "손님"})
	await _walk(n, "street", "counter_front")
	n.state = "at_counter"
	n.face(Vector3(0, 0, 1))
	n.play("idle")
	n.say(Roster.WALKIN_ASK[_walkin_n % Roster.WALKIN_ASK.size()] % hours, 5.0)
	var task := GuideTask.make("checkin_" + tid, "카운터 손님 응대", [
		{"id": "talk", "text": "카운터 앞 손님에게 말을 걸어 결제하고 자리를 안내하세요.", "target": tid, "complete_on": "checkin:" + tid},
	], "request")
	n.set_meta("task", task)
	GuideManager.add_task(task, false)
	if hud:
		hud.toast("chat", "카운터", "손님이 기다리고 있어요.")
	walkin_ready.emit(n)
	return n


## Free seats to offer, nearest to the counter first (27번 is never offered).
func offer_seats(count := 3) -> Array:
	var free: Array = []
	for num in seats.seats:
		if seats.is_free(num) and num not in SeatSystem.BROKEN:
			free.append(num)
	var cf: Vector3 = graph.pos["counter_front"]
	free.sort_custom(func(a, b): return seat_point(a).distance_to(cf) < seat_point(b).distance_to(cf))
	return free.slice(0, count)


## 결제 + 자리 안내 (called by the dialogue, or directly by tests). seat = 0 → customer picks.
func check_in(n: NPC, seat := 0) -> int:
	if n.state != "at_counter":
		return 0
	var hours: int = n.get_meta("hours", 3)
	if seat == 0 or not seats.is_free(seat):
		var opts := offer_seats(8)
		seat = opts[_rng.randi_range(0, opts.size() - 1)] if not opts.is_empty() else 0
	if seat == 0:
		return 0
	seats.login(seat, n.label, hours * 60.0, 0, true, false, n.char_id)
	n.play("pay", 0.2)
	n.say(Roster.PAY_LINES[seat % Roster.PAY_LINES.size()], 2.5)
	AudioDirector.play("pickup", n.global_position + Vector3.UP, -6.0)
	GuideManager.notify("checkin:" + String(n.get_meta("guide_id", "")))
	GuideManager.unregister_target(String(n.get_meta("guide_id", "")))
	n.talk_spot.target_id = "npc_" + n.char_id
	checked_in.emit(n, seat)
	_go_sit(n, seat)
	return seat


func _go_sit(n: NPC, seat: int) -> void:
	n.state = "paying"
	await get_tree().create_timer(1.2).timeout
	await _walk(n, graph.nearest(n.global_position), "seat_%02d" % seat)
	walkers.erase(n)
	if seats.seats[seat]["status"] != "in_use":     # logged out while walking over
		await _leave(n, "seat_%02d" % seat)
		return
	n.seat = seat
	seated[seat] = n
	_mood_t[n] = _rng.randf_range(10.0, 25.0)
	await n.sit_at(seat_point(seat), DESK_DIR)


# ------------------------------------------------------------------ boss
func spawn_boss() -> NPC:
	boss = _make("boss_kim")
	boss.global_position = graph.pos["staff"]
	boss.face(Vector3(0, 0, -1), true)
	boss.play("idle", 0.0)
	return boss


func boss_leave() -> void:
	if boss == null or boss.state == "gone":
		return
	boss.say("그럼 수고해. 난 먼저 들어간다.", 3.5)
	await get_tree().create_timer(1.5).timeout
	await _leave(boss, "staff")


# ------------------------------------------------------------------ system hooks
func _on_logout(num: int) -> void:
	var n: NPC = seated.get(num)
	if n == null or n.has_meta("kicked"):
		return
	seated.erase(num)
	_mood_t.erase(n)
	await n.stand_up_to(seat_point(num))
	await _leave(n, "seat_%02d" % num)


# ------------------------------------------------------------------ 손님 PC를 꺼 버렸을 때
var kick_wait := 70.0          ## 이만큼 기다려도 아무도 안 오면 화내며 나간다
const FIRED_AT := 3              ## 하룻밤에 화나서 나간 손님이 이만큼이면 해고 (게임오버)
const QUEUE_X := [0.0, 0.8, -0.8, 1.6, -1.6, 2.4]
var angry_left := 0              ## 오늘 밤 화나서 나간 손님 수 (씬을 다시 불러오면 0)
var fired := false
const KICK_SHOUT := ["어? 뭐야?! 왜 꺼져?", "아 잠깐만, 한 판 하던 중인데?!", "저기요!! 컴퓨터 꺼졌는데요?!"]

func _on_kicked(num: int, was: Dictionary) -> void:
	var n: NPC = seated.get(num)
	if n == null:
		return
	n.set_meta("kicked", was)
	n.set_meta("kick_seat", num)
	seated.erase(num)
	_mood_t.erase(n)
	_hold_anim.erase(n)
	n.say(KICK_SHOUT[num % KICK_SHOUT.size()], 3.0)
	AudioDirector.play("npc_hmm", n.global_position + Vector3.UP * 1.3)
	await n.stand_up_to(seat_point(num))
	walkers.append(n)
	await _walk(n, "seat_%02d" % num, "counter_front")
	if not is_instance_valid(n):
		return
	# 여러 명이 한꺼번에 오면 카운터 앞에 옆으로 나란히 선다
	var k := 0
	for w in walkers:
		if w != n and is_instance_valid(w) and w.state in ["complaining", "arguing"]:
			k += 1
	if k > 0:
		n.walk_path([graph.pos["counter_front"] + Vector3(QUEUE_X[mini(k, QUEUE_X.size() - 1)], 0, 0)])
		await n.arrived
	n.state = "complaining"
	n.face(Vector3(0, 0, 1))
	n.play("idle")
	n.say("저기요, 알바생! 제 컴퓨터 왜 꺼요?", 4.0)
	var tid := "kicked_%02d" % num
	n.talk_spot.target_id = tid
	GuideManager.register_target(tid, n.talk_spot, {"label": "화난 손님"})
	var task := GuideTask.make("kick_" + tid, "화난 손님 응대", [
		{"id": "talk", "text": "카운터 앞 화난 손님(%02d번)에게 말을 거세요." % num, "target": tid, "complete_on": "kick_done:%d" % num},
	], "request")
	n.set_meta("task", task)
	GuideManager.add_task(task, true)
	if hud:
		hud.toast("chat", "카운터", "%02d번 손님이 화가 나서 카운터로 왔어요." % num)
	await get_tree().create_timer(kick_wait).timeout
	if is_instance_valid(n) and n.state == "complaining":
		n.say("…됐어요. 여기 다신 안 와요.", 3.0)
		_kick_over(n, false)


func _complaint_dialogue(n: NPC) -> void:
	var was: Dictionary = n.get_meta("kicked")
	var num: int = n.get_meta("kick_seat")
	n.state = "arguing"
	n.play("talk")
	var m := int(ceil(float(was["remain"])))
	var left := ("%d시간 %d분" % [m / 60, m % 60]) if m >= 60 else ("%d분" % m)
	hud.show_dialogue(n.label, "아니, 시간 아직 %s이나 남았는데 컴퓨터가 갑자기 꺼졌어요. 한창 하고 있었는데!" % left, [
		"죄송합니다, 제가 잘못 눌렀어요. 바로 다시 켜 드릴게요.",
		"시간 다 되신 걸로 나오는데요?",
	])
	var c: int = await hud.dialogue_choice
	if c == 0:
		hud.show_dialogue(n.label, "…아 진짜. 다음부턴 조심 좀 해 주세요.", ["네, 정말 죄송합니다."])
		await hud.dialogue_choice
		_kick_over(n, true)
	else:
		hud.show_dialogue(n.label, "무슨 소리예요, 방금까지 하고 있었는데? …됐어요, 사장님한테 얘기할 거예요.", ["(…)"])
		await hud.dialogue_choice
		_kick_over(n, false)


## true → 같은 자리에 다시 켜 주고 돌아가 앉음 / false → 화내며 나가고 사장님이 문자
func _kick_over(n: NPC, back: bool) -> void:
	var was: Dictionary = n.get_meta("kicked")
	var num: int = n.get_meta("kick_seat")
	GuideManager.notify("kick_done:%d" % num)
	GuideManager.unregister_target("kicked_%02d" % num)
	n.talk_spot.target_id = "npc_" + n.char_id
	n.remove_meta("kicked")
	if back and seats.restore(num, was):
		n.state = "paying"
		await get_tree().create_timer(0.8).timeout
		await _walk(n, graph.nearest(n.global_position), "seat_%02d" % num)
		walkers.erase(n)
		if seats.seats[num]["status"] != "in_use":
			await _leave(n, "seat_%02d" % num)
			return
		n.seat = num
		seated[num] = n
		_mood_t[n] = _rng.randf_range(10.0, 25.0)
		await n.sit_at(seat_point(num), DESK_DIR)
		return
	angry_left += 1
	var count := angry_left
	n.state = "leaving"
	walkers.erase(n)
	_leave(n, graph.nearest(n.global_position))
	await get_tree().create_timer(6.0).timeout
	if hud == null or fired:
		return
	if count >= FIRED_AT:
		_fired()
	elif count == FIRED_AT - 1:
		hud.toast("chat", "김 사장", "손님이 또 전화했다. 손님 컴퓨터 함부로 끄지 마. 한 번만 더 이러면 그만둬.", 8.0)
	else:
		hud.toast("chat", "김 사장", "방금 나간 손님이 전화했다. 멀쩡히 게임하는 사람 컴퓨터를 왜 꺼? 정신 차려라.", 7.0)


## 게임오버: 손님을 줄줄이 쫓아내서 해고. 이 밤을 처음부터 다시 한다.
func _fired() -> void:
	fired = true
	GuideManager.notify("fired")
	while hud.is_dialogue_open():
		await hud.dialogue_choice
	AudioDirector.play("ui_chat_alert")
	hud.show_dialogue("김 사장 (전화)", "야. 손님들이 줄줄이 전화한다. 멀쩡히 게임하는 사람들 컴퓨터를 왜 다 꺼?", ["…죄송합니다."])
	await hud.dialogue_choice
	hud.show_dialogue("김 사장 (전화)", "됐고. 오늘까지만 해. 내일부터 안 나와도 된다.", ["……"])
	await hud.dialogue_choice
	var test := "--no-quest" in OS.get_cmdline_user_args()
	hud.screens.show_ending("해고", ["손님 %d명이 화가 나서 가게를 나갔다." % angry_left,
		"김 사장은 다음 날 새 알바를 구했다.", "27번 자리의 비밀은 끝내 알지 못한 채."], 0.05 if test else 2.0, "이 밤 다시 하기")
	if test:
		return
	await hud.screens.ending_done
	if not GameState.load_game():       # 저장된 밤의 처음으로 (DAY 1이면 처음부터)
		GameState.reset()
	GameState.skip_title = true
	get_tree().reload_current_scene()


func _on_move(from: int, to: int) -> void:
	var n: NPC = seated.get(from)
	if n == null:
		return
	seated.erase(from)
	await n.stand_up_to(seat_point(from))
	walkers.append(n)
	await _walk(n, "seat_%02d" % from, "seat_%02d" % to)
	walkers.erase(n)
	if seats.seats[to]["status"] != "in_use":
		await _leave(n, "seat_%02d" % to)
		return
	n.seat = to
	seated[to] = n
	await n.sit_at(seat_point(to), DESK_DIR)


func _on_request(r: Dictionary) -> void:
	var n: NPC = seated.get(r["seat"])
	if n == null or n.state != "seated":
		return
	if r["type"] == "reboot":
		_hold_anim[n] = ["sit", 9999.0]
		n.play("sit", 0.4)
		n.say(Roster.REQUEST_MOOD["reboot"], 3.0)
	elif r["type"] in ["mouse", "keyboard", "headset", "topup", "move", "toilet_paper"]:
		_hold_anim[n] = ["sit_call", 3.5]
		n.play("sit_call", 0.3)
		if Roster.REQUEST_MOOD.has(r["type"]):
			n.say(Roster.REQUEST_MOOD[r["type"]], 3.0)


func _on_request_done(r: Dictionary) -> void:
	var n: NPC = seated.get(r["seat"])
	if n and _hold_anim.has(n):
		_hold_anim.erase(n)
		n.play("sit_type", 0.4)


func _on_delivery(seat: int, ok: bool, line: String) -> void:
	var n: NPC = seated.get(seat)
	if n == null or n.state != "seated":
		return
	n.say(line, 4.0)
	if ok:
		_hold_anim[n] = ["sit_nod", 1.3]
		n.play("sit_nod", 0.2)
		await get_tree().create_timer(1.3).timeout
		if is_instance_valid(n) and n.state == "seated":
			_hold_anim[n] = ["sit_eat", 40.0]
			n.play("sit_eat", 0.3)
	else:
		_hold_anim[n] = ["sit", 4.0]
		n.play("sit", 0.3)
		AudioDirector.play("npc_sigh", n.global_position + Vector3.UP, -4.0)


## Story conversations come first: each hook gets the NPC and returns true if it handled the
## talk (e.g. 김 사장's briefing before the night starts). Only then the walk-in check-in, and
## only then the everyday lines.
var talk_hooks: Array[Callable] = []


func _on_talk(n: NPC) -> void:
	if hud and hud.is_dialogue_open():
		return
	for h in talk_hooks:
		if h.is_valid() and h.call(n):
			return
	if n.state == "at_counter":
		_checkin_dialogue(n)
		return
	if n.state == "complaining":
		_complaint_dialogue(n)
		return
	if hud == null:
		return
	if n == boss:
		boss.face(player.global_position - boss.global_position)
		boss.play("talk")
	var lines: Array = Story.TALK.get(GameState.day, {}).get(n.char_id, n.persona.get("talk", ["…"]))
	var i: int = int(n.get_meta("talk_i", 0))
	n.set_meta("talk_i", i + 1)
	AudioDirector.play("npc_hmm", n.global_position + Vector3.UP * 1.3, -6.0)
	hud.show_dialogue(n.label, lines[i % lines.size()], ["(계속)"])
	await hud.dialogue_choice
	if n == boss and is_instance_valid(boss) and boss.state == "idle":
		boss.play("idle")


func _checkin_dialogue(n: NPC) -> void:
	var hours: int = n.get_meta("hours", 3)
	hud.show_dialogue(n.label, Roster.WALKIN_ASK[0] % hours, ["네, %d시간 %s원입니다." % [hours, _won(hours * PRICE)]])
	await hud.dialogue_choice
	var opts := offer_seats(3)
	var labels: Array = opts.map(func(s): return "%d번 자리로 안내한다." % s)
	labels.append(Roster.SEAT_ANY)
	hud.show_dialogue(n.label, Roster.PAY_LINES[0] + " 자리는요?", labels)
	var c: int = await hud.dialogue_choice
	check_in(n, opts[c] if c < opts.size() else 0)


static func _won(v: int) -> String:
	var s := str(v)
	return s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3) if s.length() > 3 else s


# ------------------------------------------------------------------ frame
func _process(delta: float) -> void:
	if not ready_done:
		return
	_update_door(delta)
	for n in seated.values():
		if not is_instance_valid(n) or n.state != "seated":
			continue
		if _hold_anim.has(n):
			var h: Array = _hold_anim[n]
			h[1] = float(h[1]) - delta
			if h[1] <= 0.0:
				_hold_anim.erase(n)
				n.play("sit_type", 0.4)
			continue
		_mood_t[n] = float(_mood_t.get(n, 10.0)) - delta
		if _mood_t[n] <= 0.0:
			var lean: bool = _rng.randf() < 0.25 and n.current_anim() == "sit_type"
			n.play("sit" if lean else "sit_type", 0.5)
			_mood_t[n] = _rng.randf_range(6.0, 12.0) if lean else _rng.randf_range(15.0, 35.0)
	_sound_t -= delta
	if _sound_t <= 0.0 and not seated.is_empty():
		_sound_t = _rng.randf_range(5.0, 14.0)
		var n: NPC = seated.values()[_rng.randi_range(0, seated.size() - 1)]
		if is_instance_valid(n):
			var ids := ["npc_cough", "chair_creak", "mouse_click", "npc_sigh", "chair_creak"]
			AudioDirector.play(ids[_rng.randi_range(0, ids.size() - 1)], n.global_position + Vector3.UP * 0.9, -4.0)


## The entrance opens for anyone walking through it and closes behind them.
func _update_door(delta: float) -> void:
	if _door == null:
		return
	var near := false
	for n in walkers:
		if is_instance_valid(n) and n.is_walking() and Vector2(n.global_position.x - DOOR_POINT.x, n.global_position.z - DOOR_POINT.z).length() < 1.3:
			near = true
	if near:
		_door_close_t = 1.6
		if not _door.is_open:
			_door.set_open(true)
			_door_by_npc = true
	elif _door_by_npc:
		_door_close_t -= delta
		if _door_close_t <= 0.0:
			_door_by_npc = false
			if _door.is_open:
				_door.set_open(false)
