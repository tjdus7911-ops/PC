class_name AutoPilot
extends Node
## Full-play test: plays the real game from the title screen to an ending, through every night,
## with the real scene reloads, autosaves, a quit-and-continue, day summaries and the ending.
##
##   godot --headless --fixed-fps 60 --path game -- --autoplay [--ending=A|B|C] [--speed=8]
##
## The pilot is a "perfect but lazy" player: it does whatever the guide asks — uses the
## interactable the step names (phone, stalls, breaker, iron door …), walks (teleports) into
## the zone a step asks for, answers dialogue with the first choice — and simply ticks off the
## steps it cannot act out (cooking and delivering are covered by the unit tests). On DAY 5 it
## runs into the storage room and shuts the door when the burnt figure comes.
## For ending A it picks up the four clues (DAY 2) and watches the 2016 recording (DAY 3).
## It persists across reload_current_scene() (child of the root) and writes
## renders/fullplay_<ending>.json, then quits with 0 when the whole game was played.

const TICK := 0.25                     ## game seconds between decisions

var want := "A"
var speed := 8.0
var report := {"days": {}, "continue_tested": false, "ending": "", "errors": []}
var _t := 0.0
var _day_t0 := 0
var _day_game_s := 0.0
var _stuck := {}                       # "task|step" -> ticks seen
var _continue_done := false
var _pending_continue := false
var _clues_done := false
var _recording_done := false
var _cur_day := 0
var _max_nodes := 0
var _proc_sum := 0.0
var _proc_n := 0
var _start_msec := 0
var _finished := false
var _hb := 0


func _ready() -> void:
	name = "AutoPilot"
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ending="):
			want = a.trim_prefix("--ending=").to_upper()
		elif a.begins_with("--speed="):
			speed = float(a.trim_prefix("--speed="))
	GameState.save_path = "user://autoplay_save.json"
	GameState.endings_path = "user://autoplay_endings.json"
	GameState.delete_save()
	GameState.reset()
	_start_msec = Time.get_ticks_msec()
	print("[autoplay] ending %s, speed ×%.0f" % [want, speed])


func _main() -> Node:
	return get_tree().current_scene


func _process(delta: float) -> void:
	if _finished:
		return
	var m := _main()
	if m == null or not m.has_method("_on_clue") or m.hud == null:
		return
	_day_game_s += delta
	_proc_sum += Performance.get_monitor(Performance.TIME_PROCESS)
	_proc_n += 1
	_max_nodes = maxi(_max_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	_t += delta
	if _t < TICK:
		return
	_t = 0.0
	_decide(m)


func _decide(m: Node) -> void:
	var hud: HUD = m.hud
	var sc: DayScreens = hud.screens
	# ---------------- screens
	if sc.is_ending_open():
		var b: Button = sc.buttons["ending_done"]
		if not b.disabled:
			report["ending"] = (m.quest.ending if m.quest else "")
			report["ending_lines"] = sc._end_lines.get_child_count()
			_end_day(m, true)
			b.pressed.emit()
		return
	if sc.is_title_open():
		if report["ending"] != "":
			_finish(true)
			return
		if _pending_continue:
			var c: Button = sc.buttons["continue"]
			report["continue_tested"] = c.visible and ("DAY %d" % GameState.peek_save().get("day", 0)) in c.text
			_pending_continue = false
			_continue_done = true
			c.pressed.emit()
		else:
			sc.buttons["start"].pressed.emit()
		return
	if sc.is_summary_open():
		_end_day(m, false)
		sc.buttons["next"].pressed.emit()
		return
	if sc.is_card_open():
		return
	if hud.doc.visible:
		hud.doc.close()
		return
	if hud.is_dialogue_open():
		var txt := String(hud._dlg_text.text)
		var pick := 0
		if "철문" in txt and hud._dlg_choices.get_child_count() == 2:
			pick = 1 if want == "C" else 0
		# 간단 버전: 엔딩 A는 수칙을 3번 어긴다 (27번에 손님 · 창고 선반 ×2), B·C는 수칙을 지킨다
		elif want == "A" and ("거기 앉을게요" in txt or "속이 빈 소리" in txt):
			pick = 1
		hud._on_choice(pick)
		return
	var q: Node = m.quest
	if q == null:
		return
	_hb += 1
	if _hb % 120 == 0:
		print("[autoplay] … day %d phase %s clock %s tasks %s busy %s cctv %s" % [GameState.day, q.phase, m.seats.clock_text(),
			str(GuideManager.tasks.map(func(t): return t.id)), _busy, hud.cctv.visible])
		if q.get("pacing") != null:
			print("    pacing: open %d gap %.1f walkers %s held %.1f s scale %.1f" % [q.open_jobs(), q._job_gap, str(m.npcs.walkers.map(func(w): return "%s:%s" % [w.char_id, w.state])), q._held_s, m.seats.time_scale])
	if _cur_day != GameState.day:
		_begin_day(m)
	Engine.time_scale = speed if q.phase in ["work", "commute", "tutorial", "closing"] else 1.0
	# ---------------- quit and continue (DAY 3, right after its autosave)
	if GameState.day == 3 and not _continue_done and not _pending_continue and q.phase == "work" and GameState.has_save():
		print("[autoplay] DAY 3 started — quitting to the title to test 이어하기")
		_pending_continue = true
		_cur_day = 0
		GameState.reset()
		GameState.skip_title = false
		get_tree().reload_current_scene()
		return
	# ---------------- story extras for ending A
	if want == "A" and not GameState.simple and GameState.day == 2 and not _clues_done and q.phase == "work":
		_collect_clues(m)
		return
	if want == "A" and not GameState.simple and GameState.day == 3 and not _recording_done and q.phase == "work":
		_watch_recording(m)
		return
	# 간단 버전: 수칙을 어긴 뒤의 경고 — 그쪽에서 떨어진다
	if q.get("danger") != null and q.danger != "":
		_go_zone(m, "counter")
		return
	if want == "A" and GameState.simple and GameState.day >= 4 and q.phase == "work" and q.get("shelf_spot") != null \
			and is_instance_valid(q.shelf_spot) and not GameState.flag("rule3_broken_day%d" % GameState.day):
		_go(m, q.shelf_spot.global_position)
		q.shelf_spot.use()
		return
	if hud.cctv.visible:
		if not _busy:
			hud.cctv.close()            # had a look at the cameras
		return
	# ---------------- closing
	if q.phase == "closing":
		var pg: CounterProgram = hud.program
		if not pg.visible:
			pg.open()
		pg.show_tab("sales")
		var cb: Button = pg.buttons.get("close_day")
		if cb and not cb.disabled:
			cb.pressed.emit()
		return
	if hud.program.visible:
		hud.program.close()
	# ---------------- DAY 5 finale
	if q.phase == "finale":
		_finale(m)
		return
	_work_tasks(m)


# ------------------------------------------------------------------ tasks
func _work_tasks(m: Node) -> void:
	for t in GuideManager.tasks.duplicate():
		var task := t as GuideTask
		if task == null or task.is_done():
			continue
		var st := task.current()
		if st.is_empty():
			continue
		var key := "%s|%s" % [task.id, st.get("id", "")]
		_stuck[key] = _stuck.get(key, 0) + 1
		var on: String = st.get("complete_on", "")
		if on.begins_with("chase:"):
			continue
		if on.begins_with("interact:"):
			var it: Interactable = Interactable.by_target.get(on.trim_prefix("interact:"))
			if it and is_instance_valid(it) and _stuck[key] <= 2:
				_go(m, it.global_position)
				it.use()
				return
		elif on.begins_with("zone:") and _stuck[key] <= 2:
			_go_zone(m, on.trim_prefix("zone:"))
			return
		elif on.begins_with("event:") and GuideManager.has_target(String(st.get("target", ""))) and _stuck[key] <= 2:
			# a person to talk to (김 사장's hand-over): walk up to them — it starts by itself
			_go(m, GuideManager.target_position(String(st.get("target", ""))))
			return
		elif (on.begins_with("board:") or on.begins_with("fuse:")) and _stuck[key] <= 2:
			var bt: Interactable = Interactable.by_target.get(String(st.get("target", "")))
			if bt and is_instance_valid(bt):
				_go(m, bt.global_position)
				bt.use()
				return
		elif on.begins_with("answer:"):
			var ph: Interactable = Interactable.by_target.get("desk_phone")
			if ph and _stuck[key] <= 3:
				ph.use()
				return
		# cannot act it out (cooking, carrying …) — tick it off like a perfect player would
		if _stuck[key] >= 3:
			task.complete_step(st["id"])
			report["days"][str(GameState.day)]["steps_simulated"] = int(report["days"][str(GameState.day)].get("steps_simulated", 0)) + 1
			return


func _go(m: Node, p: Vector3) -> void:
	var pl: Player = m.player
	var to := p
	to.y = 0.05
	pl.global_position = to + (pl.global_position - to).normalized() * 0.6 if pl.global_position.distance_to(to) > 0.7 else pl.global_position


const ZONE_NODE := {"electrical_room": "elec_in", "storage": "storage_in", "toilet": "toilet_in", "corridor": "c_mid",
	"smoking_room": "smoke_in", "hidden_exit": "hidden_in", "counter": "counter_front"}


func _go_zone(m: Node, z: String) -> void:
	var pl: Player = m.player
	var g: NavGraph = m.npcs.graph
	if ZONE_NODE.has(z) and g.pos.has(ZONE_NODE[z]):
		pl.global_position = g.pos[ZONE_NODE[z]] + Vector3(0, 0.05, 0)
	else:
		for zz in m.level.zones:
			if zz["id"] == z:
				var c: Vector3 = (zz["aabb"] as AABB).get_center()
				pl.global_position = Vector3(c.x, (zz["aabb"] as AABB).position.y + 0.55, c.z)
	pl.velocity = Vector3.ZERO


func _finale(m: Node) -> void:
	var pl: Player = m.player
	if GuideManager.get_task("smoke_check") != null:
		_go_zone(m, "electrical_room")
		return
	if GuideManager.chase_mode or GuideManager.get_task("escape") != null:
		var d: Door = m.level.doors["door_storage"]
		if pl.current_zone != "storage":
			d.set_open(true, true)
			_go_zone(m, "storage")
		elif d.is_open:
			d.set_open(false, true)
		return
	if pl.current_zone == "electrical_room":
		_go_zone(m, "corridor")         # leaving the room starts the chase
		return
	_work_tasks(m)


# ------------------------------------------------------------------ ending A extras
var _busy := false


func _collect_clues(m: Node) -> void:
	if _busy:
		return
	for p in m.level.pickables:
		var pk := p as Pickable
		if pk.kind.begins_with("clue_") and not GameState.flag(pk.kind) and not pk.held:
			_busy = true
			var home := pk.item.global_position
			pk.take(m.player.hand)
			await get_tree().create_timer(0.3).timeout
			m.hud.doc.close()
			pk.drop_at(home, 0.0)
			_busy = false
			return
	_clues_done = true
	report["clues"] = GameState.clues_found()


func _watch_recording(m: Node) -> void:
	if _busy:
		return
	_busy = true
	_recording_done = true
	m.hud.cctv.open(true)
	var until := Time.get_ticks_msec() + 120000
	while not GameState.flag("watched_recording") and Time.get_ticks_msec() < until:
		await get_tree().create_timer(0.5).timeout
	m.hud.cctv.close()
	_busy = false
	report["watched_recording"] = GameState.flag("watched_recording")


# ------------------------------------------------------------------ bookkeeping
func _begin_day(m: Node) -> void:
	_cur_day = GameState.day
	_day_t0 = Time.get_ticks_msec()
	_day_game_s = 0.0
	_proc_sum = 0.0
	_proc_n = 0
	_max_nodes = 0
	_stuck.clear()
	report["days"][str(_cur_day)] = {"steps_simulated": 0}
	print("[autoplay] DAY %d" % _cur_day)


func _end_day(m: Node, ending: bool) -> void:
	var d: Dictionary = report["days"].get(str(_cur_day), {})
	var q: Node = m.quest
	d["real_ms"] = Time.get_ticks_msec() - _day_t0
	d["game_minutes_equiv"] = snappedf(_day_game_s / 60.0, 0.1)
	d["events"] = "%d/%d" % [q.fired.size(), q.events.size()] if q else "-"
	d["all_events"] = q != null and q.fired.size() == q.events.size()
	d["max_nodes"] = _max_nodes
	d["rules_broken"] = GameState.rules_broken()
	d["caught"] = q != null and q.get("caught") == true
	d["static_mem_mb"] = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)
	d["orders_open"] = m.orders.orders.size()
	d["orders_late"] = m.orders.late_orders
	d["ending"] = ending
	if not ending and m.quest:
		var st: Dictionary = m.quest.day_stats()
		d["stars"] = st.get("stars", 0)
	report["days"][str(_cur_day)] = d
	print("[autoplay] DAY %d done: %s" % [_cur_day, JSON.stringify(d)])


func _finish(ok: bool) -> void:
	_finished = true
	Engine.time_scale = 1.0
	report["wall_seconds"] = (Time.get_ticks_msec() - _start_msec) / 1000.0
	report["endings_seen"] = GameState.endings_seen()
	report["save_cleared"] = not GameState.has_save()
	var days_ok := true
	for d in range(1, 6):
		days_ok = days_ok and report["days"].has(str(d)) and report["days"][str(d)].get("all_events", false)
	var expect: String = {"A": "true_open", "B": "escape", "C": "stay"}[want]
	report["ok"] = ok and days_ok and report["ending"] == expect and report["continue_tested"] and report["save_cleared"]
	var txt := JSON.stringify(report, "  ")
	print("[autoplay] REPORT ", txt)
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../renders/fullplay_%s.json" % want), FileAccess.WRITE)
	if f:
		f.store_string(txt)
	GameState.delete_save()
	get_tree().quit(0 if report["ok"] else 1)
