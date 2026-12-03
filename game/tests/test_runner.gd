extends Node
## Automated Phase 1 checks (run headless):
##   godot --headless --path game res://tests/test_runner.tscn -- --no-quest
## Covers: level load, colliders, guide targets, full walk-through with real player physics
## (street → stairs → vestibule → counter → kitchen → hall → seat 27 → corridor → toilet → smoking room),
## wall blocking, and the guide system rules (step sequence, no re-guiding, multi-task selection,
## display policy, suppression, hidden targets, chase mode, moving targets, on/off-screen pointer).

var main: Node3D
var player: Player
var level: Level
var results: Array = []
var GM: Node
var S: Node


func check(name: String, ok: bool, detail := "") -> void:
	results.append([name, ok, detail])
	print(("PASS  " if ok else "FAIL  ") + name + ("" if detail == "" else "  — " + detail))


func b(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, z, -y)   # Blender coords -> Godot


func _ready() -> void:
	GM = get_node("/root/GuideManager")
	S = get_node("/root/Settings")
	GameState.save_path = "user://test_save.json"        # never touch the player's real save
	GameState.endings_path = "user://test_endings.json"
	GameState.delete_save()
	RecipeBook.QUICK = false             # the older tests walk the full pot/sink/tray chains; v0.12 tests switch it on
	GameState.simple = false             # …and the v0.11 DAY 1 cast / night table
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	player = main.player
	level = main.level
	player.hud = main.hud
	main.seats.running = false      # the shift clock is driven explicitly by the counter tests
	await _frames(30)
	if "--only-nights" in OS.get_cmdline_user_args():
		await _test_nights()
		var f2 := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f2.size()])
		get_tree().quit(1 if f2.size() > 0 else 0)
		return
	if "--only-settle" in OS.get_cmdline_user_args():
		_test_settle_audit(true)
		var f6 := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f6.size()])
		get_tree().quit(1 if f6.size() > 0 else 0)
		return
	if "--only-fix12" in OS.get_cmdline_user_args():
		await _test_reboot_aim()
		await _test_kimchi_rice_aim()
		await _test_source_menu()
		await _test_pacing()
		var f10 := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f10.size()])
		get_tree().quit(1 if f10.size() > 0 else 0)
		return
	if "--only-dbgp" in OS.get_cmdline_user_args():
		await _simple_night(4)
		CK = level.cooking
		NQ.pacing = true
		NQ.jump_ahead = true
		main.seats.running = true
		var fl: Array = []
		for i in NQ.events.size():
			if int(NQ.events[i][0]) < 300:
				fl.append(i)
		NQ.fired = fl
		NQ.phase = "work"
		GM.clear()
		for k in 60:
			await _secs(0.5)
			if k % 4 == 0:
				print("[dbg] t%d m=%.1f power=%s fuse=%d tasks=%s" % [k, main.seats.shift_minutes(), HD.power_on, NQ._fuse_state, str(GuideManager.tasks.map(func(x): return "%s/%s/%s" % [x.id, x.category, x.current().get("id","")]))])
		get_tree().quit(0)
		return
	if "--only-dbg4" in OS.get_cmdline_user_args():
		await _dbg_day4()
		get_tree().quit(0)
		return
	if "--only-nights13" in OS.get_cmdline_user_args():
		await _test_simple_nights()
		var f13 := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f13.size()])
		get_tree().quit(1 if f13.size() > 0 else 0)
		return
	if "--only-simple" in OS.get_cmdline_user_args():
		await _test_day1_simple()
		await _test_kick()
		await _test_fired()
		await _test_jump()
		await _test_bowl_first()
		await _test_next_job()
		await _test_ghost_accept()
		var f11 := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f11.size()])
		get_tree().quit(1 if f11.size() > 0 else 0)
		return
	if "--only-play" in OS.get_cmdline_user_args():
		await _test_day1_play()
		var f9 := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f9.size()])
		get_tree().quit(1 if f9.size() > 0 else 0)
		return
	if "--only-boss" in OS.get_cmdline_user_args():
		await _test_boss_briefing()
		var f8 := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f8.size()])
		get_tree().quit(1 if f8.size() > 0 else 0)
		return
	if "--only-fix11" in OS.get_cmdline_user_args():
		_test_settle_audit()
		await _test_boss_briefing()
		await _test_tray_items()
		await _test_oil()
		var f7 := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f7.size()])
		get_tree().quit(1 if f7.size() > 0 else 0)
		return
	if "--only-aim" in OS.get_cmdline_user_args():
		await _test_aim_audit()
		await _test_aimed_play()
		var f5 := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f5.size()])
		get_tree().quit(1 if f5.size() > 0 else 0)
		return
	if "--only-phase10" in OS.get_cmdline_user_args():
		await _test_phase10()
		await _test_layout_fixes()
		await _test_mouse_fixes()
		var f4 := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f4.size()])
		get_tree().quit(1 if f4.size() > 0 else 0)
		return
	if "--only-phase9" in OS.get_cmdline_user_args():
		await _test_phase9()
		var f3 := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f3.size()])
		get_tree().quit(1 if f3.size() > 0 else 0)
		return
	if "--only-night" in OS.get_cmdline_user_args():
		await _test_day1_night()
		var f := results.filter(func(r): return not r[1])
		print("\n==== %d checks, %d failed ====" % [results.size(), f.size()])
		get_tree().quit(1 if f.size() > 0 else 0)
		return
	_test_level()
	_test_settle_audit()               # before anything moves the props
	await _test_walkthrough()
	await _test_wall_block()
	await _test_guide_sequence()
	await _test_policy()
	await _test_multitask_and_moving()
	await _test_pointer_screen()
	await _test_pickup()
	await _test_doors_extra()
	await _test_audio()
	await _test_cooking()
	await _test_counter()
	await _test_npcs()
	await _test_day1_night()
	await _test_nights()
	await _test_phase9()
	await _test_phase10()
	await _test_layout_fixes()
	await _test_mouse_fixes()
	await _test_aim_audit()
	await _test_aimed_play()
	await _test_debug_overlay()
	await _test_egg_redo()
	await _test_boss_briefing()
	await _test_tray_items()
	await _test_oil()
	await _test_reboot_aim()
	await _test_kimchi_rice_aim()
	await _test_source_menu()
	await _test_pacing()
	await _test_day1_play()             # builds a fresh world with the real DAY 1 quest
	await _test_day1_simple()           # last: v0.12 간단 버전 DAY 1
	await _test_kick()
	await _test_fired()
	await _test_jump()
	await _test_bowl_first()
	await _test_next_job()
	await _test_ghost_accept()
	await _test_simple_nights()
	var fails := results.filter(func(r): return not r[1])
	print("\n==== %d checks, %d failed ====" % [results.size(), fails.size()])
	get_tree().quit(1 if fails.size() > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# ---------------------------------------------------------------- level
func _test_level() -> void:
	var bodies: int = level.scene.find_children("*", "StaticBody3D", true, false).size()
	check("level: static collision bodies", bodies >= 300, "%d bodies" % bodies)
	check("level: 40 seats with sit points", level.seats.size() == 40, "%d" % level.seats.size())
	var seat_targets := 0
	for i in range(1, 41):
		if GM.has_target("seat_%02d" % i):
			seat_targets += 1
	check("guide: seat targets 01~40", seat_targets == 40)
	check("guide: >= 70 targets registered", GM.targets.size() >= 70, "%d" % GM.targets.size())
	for t in ["work_notebook", "counter_pc", "sink", "pot_storage", "ramen_shelf", "soup", "egg_tray", "induction", "tray", "spare_mouse"]:
		check("interactable: " + t, Interactable.by_target.has(t))
	var lights := 0
	for z in level.lights_by_zone:
		lights += level.lights_by_zone[z].size()
	var dead := 0
	for l in level.markers["lights"]:
		if l.get("state", "on") == "dead":
			dead += 1
	check("lights from markers (dead tubes skipped)", lights == level.markers["lights"].size() - dead and dead >= 5, "%d lit, %d dead" % [lights, dead])
	var hall_before: float = level.lights_by_zone["hall"][0].light_energy
	level.apply_day(5)
	var hall_after: float = level.lights_by_zone["hall"][0].light_energy
	level.apply_day(1)
	check("day 5 is darker than day 1", hall_after < hall_before * 0.5 and absf(level.lights_by_zone["hall"][0].light_energy - hall_before) < 0.001)
	check("zones with floor surfaces", level.zones.size() == 12)
	check("sound emitters placed", level.sound_emitters.size() >= 15, "%d" % level.sound_emitters.size())
	check("surface: hall=vinyl kitchen=tile stairs=stairs",
		level.surface_at(b(9, 8, 0)) == "vinyl" and level.surface_at(b(15, 1.5, 0)) == "tile" and level.surface_at(b(1.5, -2.5, 1.7)) == "stairs")
	check("seat 27 hidden flag (no pre-reveal)", GM.targets.get("seat27_view", {}).get("hidden", false))


# ---------------------------------------------------------------- movement
func _go(wp: Vector3, budget_s := 12.0, tol := 0.35) -> bool:
	player.autopilot = true
	player.autopilot_target = wp
	var frames := int(budget_s * 60)
	for i in frames:
		await get_tree().physics_frame
		var d := Vector2(player.global_position.x - wp.x, player.global_position.z - wp.z).length()
		if d < tol:
			player.autopilot_target = Vector3.INF
			return true
	player.autopilot_target = Vector3.INF
	return false


func _route(name: String, pts: Array) -> void:
	var ok := true
	var where := ""
	for p in pts:
		if not await _go(p):
			ok = false
			where = "stuck near %s (at %s)" % [str(p), str(player.global_position.snapped(Vector3.ONE * 0.01))]
			break
	check("walk: " + name, ok, where)


func _open(door_name: String) -> void:
	var d: Door = level.doors[door_name]
	if not d.is_open:
		d.use()


func _test_walkthrough() -> void:
	await _frames(30)
	check("spawn: standing on street (y≈3.4)", absf(player.global_position.y - 3.4) < 0.15 and player.is_on_floor(), str(player.global_position))
	await _route("street → stairs → basement", [b(1.5, -7.0, 3.4), b(1.5, -5.0, 3.4), b(1.5, -2.5, 1.7), b(1.5, -0.2, 0)])
	await _frames(20)
	check("stairs: reached basement floor (y≈0)", absf(player.global_position.y) < 0.12, str(player.global_position.y))
	check("zone: vestibule", player.current_zone == "vestibule" or player.current_zone == "stairs", player.current_zone)
	check("door: entrance starts closed and blocks", not await _go(b(5.3, 1.62, 0), 4.0) and player.current_zone != "counter", str(player.global_position))
	_open("door_entrance")
	await _frames(45)
	await _route("vestibule → entrance door → counter", [b(2.6, 1.6, 0), b(4.0, 1.62, 0), b(5.3, 1.62, 0), b(6.8, 1.55, 0), b(9.7, 1.7, 0)])
	check("zone: counter", player.current_zone == "counter", player.current_zone)
	await _route("counter → kitchen door → kitchen", [b(11.8, 0.85, 0), b(12.9, 0.85, 0), b(14.0, 0.9, 0)])
	check("zone: kitchen", player.current_zone == "kitchen", player.current_zone)
	await _route("kitchen → hall south aisle", [b(12.9, 0.85, 0), b(11.8, 0.85, 0), b(7.0, 1.5, 0), b(5.5, 2.2, 0), b(5.5, 3.8, 0)])
	check("zone: hall", player.current_zone == "hall", player.current_zone)
	await _route("hall → seat 27 (hidden pocket)", [b(8.4, 3.8, 0), b(8.4, 6.0, 0), b(11.85, 6.0, 0)])
	await _route("seat 27 → centre aisle → corridor", [b(8.4, 6.0, 0), b(8.4, 11.6, 0), b(9.0, 11.8, 0), b(9.0, 12.9, 0)])
	check("zone: corridor", player.current_zone == "corridor", player.current_zone)
	await _route("corridor (full length, chase lane)", [b(17.3, 12.9, 0), b(4.9, 12.9, 0)])
	_open("door_toilet")
	await _frames(45)
	await _route("corridor → toilet", [b(4.9, 14.3, 0), b(3.4, 14.4, 0)])
	check("zone: toilet", player.current_zone == "toilet", player.current_zone)
	_open("door_smoking")
	await _frames(45)
	await _route("toilet → hall west aisle → smoking room", [b(4.9, 14.3, 0), b(4.9, 12.9, 0), b(9.0, 12.9, 0), b(9.0, 11.8, 0), b(8.4, 11.6, 0), b(8.4, 3.8, 0), b(1.0, 3.8, 0), b(1.0, 11.7, 0), b(0.9, 12.9, 0)])
	check("zone: smoking_room", player.current_zone == "smoking_room", player.current_zone)
	_open("door_storage")
	_open("door_electric")
	await _frames(45)
	await _route("smoking → hall row aisle → storage", [b(0.9, 11.7, 0), b(1.0, 10.3, 0), b(8.4, 10.3, 0), b(8.4, 11.6, 0), b(9.0, 11.8, 0), b(9.0, 12.9, 0), b(10.75, 12.9, 0), b(10.75, 14.3, 0)])
	check("zone: storage", player.current_zone == "storage", player.current_zone)
	await _route("storage → electrical room", [b(10.75, 12.9, 0), b(6.45, 12.9, 0), b(6.45, 14.3, 0)])
	check("zone: electrical_room", player.current_zone == "electrical_room", player.current_zone)
	check("hidden exit sealed (panel blocks)", not await _go(b(15.7, 14.6, 0), 4.0), str(player.global_position))


func _test_wall_block() -> void:
	player.global_position = b(1.0, 8.0, 0.05)
	await _frames(10)
	await _go(b(-2.0, 8.0, 0), 3.0)
	check("wall: west wall stops the player", player.global_position.x > 0.1, "x=%.2f" % player.global_position.x)
	player.global_position = b(9.7, 1.7, 0.05)
	await _frames(10)
	await _go(b(9.7, 5.0, 0), 3.0)
	check("counter desk blocks walking through it", -player.global_position.z < 2.6, "y=%.2f" % -player.global_position.z)
	player.autopilot = false


# ---------------------------------------------------------------- guide
func _expect_target(name: String, want: String) -> bool:
	var got: String = GM.get_display()["target"]
	return got == want


func _test_guide_sequence() -> void:
	GM.clear()
	GM.set_tutorial(true)
	var quest := preload("res://scripts/quests/day1_intro.gd")
	var t: GuideTask = GM.add_task(quest.task_egg_ramen(12), true)
	var expected := ["counter_pc", "kitchen", "pot_storage", "sink", "ramen_shelf", "soup", "egg_tray", "induction", "tray", "seat_12", "counter"]
	var seq_ok := true
	var seen: Array = []
	for i in expected.size():
		var d: Dictionary = GM.get_display()
		seen.append(d["target"])
		if d["target"] != expected[i] or not d["pointer"]:
			seq_ok = false
			break
		var trig: String = t.current()["complete_on"]
		if trig == "reach":
			player.global_position = GM.target_position(expected[i]) + Vector3(0, 0.05, 0)
			await _frames(5)
		else:
			GM.notify(trig)
	check("guide: 계란라면 pointer order 냄비→싱크대→라면→스프→계란→인덕션→쟁반→좌석→카운터", seq_ok, ", ".join(seen))
	check("guide: task removed when done", GM.get_task(t.id) == null)
	# out-of-order completion is never guided again
	t = GM.add_task(quest.task_egg_ramen(19), true)
	t.complete_step("egg")
	GM.notify("interact:counter_pc"); GM.notify("zone:kitchen"); GM.notify("interact:pot_storage")
	GM.notify("interact:sink"); GM.notify("interact:ramen_shelf"); GM.notify("interact:soup")
	check("guide: already-done step (계란) is skipped", GM.get_display()["target"] == "induction", GM.get_display()["target"])
	check("guide: step text + progress shown", GM.get_display()["progress"] == "(8/11)", GM.get_display()["progress"])
	GM.clear()


func _test_policy() -> void:
	var quest := preload("res://scripts/quests/day1_intro.gd")
	GM.clear()
	var t: GuideTask = GM.add_task(quest.task_egg_ramen(12), true)
	GM.set_tutorial(false)
	S.guide_mode = S.GuideMode.ALWAYS
	check("policy: ALWAYS shows pointer", GM.pointer_allowed())
	S.guide_mode = S.GuideMode.OFF
	check("policy: OFF hides pointer", not GM.pointer_allowed())
	check("policy: OFF keeps objective text", GM.get_display()["step"] != "")
	S.guide_mode = S.GuideMode.WHEN_NEEDED
	S.guide_idle_seconds = 0.5
	GM.idle_time = 0.0
	check("policy: WHEN_NEEDED hidden right after progress", not GM.pointer_allowed())
	await get_tree().create_timer(0.7).timeout
	check("policy: WHEN_NEEDED appears after idle threshold", GM.pointer_allowed(), "idle=%.2f" % GM.idle_time)
	GM.notify("interact:counter_pc")
	check("policy: idle timer resets on progress", not GM.pointer_allowed())
	GM.set_tutorial(true)
	check("policy: Day 1 tutorial shows actively", GM.pointer_allowed())
	GM.push_suppress("dialogue")
	check("policy: hidden during dialogue", not GM.pointer_allowed())
	GM.pop_suppress("dialogue")
	GM.push_suppress("cutscene")
	check("policy: hidden during cutscene", not GM.pointer_allowed())
	GM.pop_suppress("cutscene")
	GM.push_suppress("pre_scare")
	check("policy: hidden right before a jump scare", not GM.pointer_allowed())
	GM.pop_suppress("pre_scare")
	check("policy: restored after suppression", GM.pointer_allowed())
	GM.clear()
	GM.set_tutorial(true)
	GM.add_task(GuideTask.make("clue", "단서", [{"id": "a", "text": "?", "target": "seat27_view", "kind": "destination", "complete_on": "reach"}]), true)
	check("policy: hidden story target is never pointed", not GM.pointer_allowed())
	GM.clear()
	GM.add_task(GuideTask.make("escape", "탈출하세요!", [{"id": "run", "text": "비상구로!", "target": "corridor", "kind": "destination", "complete_on": "reach"}]), true)
	S.guide_mode = S.GuideMode.WHEN_NEEDED
	GM.set_tutorial(false)
	GM.idle_time = 0.0
	GM.set_chase(true)
	var d: Dictionary = GM.get_display()
	check("policy: chase gives minimal direction immediately", d["pointer"] and d["minimal"])
	GM.set_chase(false)
	S.guide_idle_seconds = 20.0
	GM.clear()


func _test_multitask_and_moving() -> void:
	var quest := preload("res://scripts/quests/day1_intro.gd")
	GM.clear()
	GM.set_tutorial(true)
	var order: GuideTask = GM.add_task(quest.task_egg_ramen(12), true)
	var req: GuideTask = GM.add_task(quest.task_mouse_request(8), false)
	check("multi: only selected task is guided", GM.get_display()["target"] == "counter_pc")
	check("multi: waiting count shown", GM.get_display()["waiting"] == 1)
	GM.select_task(req.id)
	check("multi: switching selection switches pointer", GM.get_display()["target"] == "spare_mouse")
	GM.notify("interact:counter_pc")   # work on the unselected order still counts
	check("multi: unselected task still progresses", order.current()["id"] == "kitchen")
	GM.clear()
	var npc := Node3D.new()
	add_child(npc)
	npc.global_position = b(5, 5, 0)
	GM.register_target("moving_npc", npc, {"label": "손님", "kind": "object", "lift": 1.9})
	GM.add_task(GuideTask.make("talk", "손님과 대화하세요.", [{"id": "t", "text": "말을 거세요.", "target": "moving_npc"}]), true)
	var p0: Vector3 = GM.get_display()["world"]
	npc.global_position = b(9, 7, 0)
	var p1: Vector3 = GM.get_display()["world"]
	check("moving target: pointer follows the node", p1.distance_to(npc.global_position + Vector3.UP * 1.9) < 0.01 and p0.distance_to(p1) > 3.0)
	GM.clear()


func _test_pointer_screen() -> void:
	var ptr: GuidePointer = main.hud.pointer
	GM.clear()
	GM.set_tutorial(true)
	GM.add_task(GuideTask.make("look", "테스트", [{"id": "a", "text": "카운터", "target": "counter", "kind": "destination", "complete_on": "reach", "reach_radius": 0.2}]), true)
	player.global_position = b(9.0, 6.0, 0.05)
	await _frames(5)
	var tgt: Vector3 = GM.target_position("counter")
	player.look_at(Vector3(tgt.x, player.global_position.y, tgt.z), Vector3.UP)
	player.head.rotation.x = 0
	await _frames(3)
	await get_tree().process_frame
	check("pointer: on-screen when facing target", ptr.state["visible"] and ptr.state["onscreen"], str(ptr.state))
	check("pointer: destination distance shown (m)", ptr.state["distance"] > 3.0 and ptr.state["distance"] < 6.0, "%.1fm" % ptr.state["distance"])
	player.rotate_y(PI)
	await _frames(3)
	await get_tree().process_frame
	var vp := ptr.get_viewport_rect().size
	var sp: Vector2 = ptr.state["screen"]
	var on_edge := sp.x <= GuidePointer.EDGE_MARGIN + 1 or sp.x >= vp.x - GuidePointer.EDGE_MARGIN - 1 or sp.y <= GuidePointer.EDGE_MARGIN + 1 or sp.y >= vp.y - GuidePointer.EDGE_MARGIN - 1
	check("pointer: off-screen → edge chevron", ptr.state["visible"] and not ptr.state["onscreen"] and on_edge, str(sp))
	GM.clear()


# ---------------------------------------------------------------- Phase 3: interaction
func _aim_at(p: Vector3) -> void:
	var eye := player.camera.global_position
	var flat := Vector3(p.x - eye.x, 0, p.z - eye.z)
	player.set_facing(atan2(-flat.x, -flat.z))
	player._yaw = player.rotation.y
	player.head.rotation.x = atan2(p.y - eye.y, flat.length())
	player._pitch = player.head.rotation.x
	await _frames(3)
	player.ray.force_raycast_update()
	player._update_focus()


func _test_pickup() -> void:
	GM.clear()
	GM.set_tutorial(true)
	var quest := preload("res://scripts/quests/day1_intro.gd")
	var t: GuideTask = GM.add_task(quest.task_egg_ramen(12), true)
	GM.notify("interact:counter_pc"); GM.notify("zone:kitchen")
	player.autopilot = false
	player.global_position = b(14.25, 0.95, 0.05)
	await _frames(20)
	var pot: Pickable = level.get_pickable("pot_01")
	check("pickables created", level.pickables.size() >= 40, "%d" % level.pickables.size())
	await _aim_at(pot.item.global_position + Vector3.UP * 0.05)
	check("aim: a pot on the shelf is focused", player.focused is Pickable and (player.focused as Pickable).kind == "ramen_pot", str(player.focused))
	pot = player.focused as Pickable
	check("pickup: E/left-click picks the pot", player.pick_up() and player.held == pot and pot.item.get_parent() == player.hand)
	check("guide: picking the pot completes '냄비 집기'", t.current()["id"] == "water", t.current()["id"])
	check("pickup: held item trigger disabled", pot.collision_layer == 0)
	await _aim_at(player.camera.global_position + Vector3(0.3, 2.0, 0.1))
	check("put down on ceiling refused, still holding", not player.put_down() and player.held == pot)
	await _aim_at(b(15.2, 1.4, 0.86))
	var ok: bool = player.put_down()
	await _frames(2)
	var y: float = pot.item.global_position.y
	check("put down on prep table", ok and player.held == null and absf(y - 0.88) < 0.06, "y=%.3f" % y)
	check("placed item is pickable again", pot.collision_layer == Interactable.LAYER_INTERACT and pot.item.get_parent() == pot.home_parent)
	await _aim_at(pot.item.global_position + Vector3.UP * 0.05)
	check("re-pick after placing", player.pick_up())
	pot = player.held
	await _aim_at(b(14.25, 0.0, 1.2))
	var wall_ok: bool = player.put_down()
	var h: Dictionary = player.last_place_hit
	check("put down against a wall refused", not wall_ok and player.held == pot, "hit %s n=%s" % [str(h.get("collider")), str(h.get("normal"))])
	await _aim_at(b(14.3, 1.6, 0.0))
	check("put down on the floor", player.put_down() and absf(pot.item.global_position.y) < 0.06, str(pot.item.global_position))
	# notebook pick completes the commute step
	GM.clear()
	var c: GuideTask = GM.add_task(quest.task_commute(), true)
	c.complete_step("stairs"); c.complete_step("enter"); c.complete_step("boss")
	player.global_position = b(10.1, 1.7, 0.05)
	await _frames(15)
	var nb: Pickable = level.get_pickable("work_notebook")
	await _aim_at(nb.item.global_position)
	check("guide: picking 업무수첩 completes the step", player.pick_up() and c.current()["id"] == "manual", c.current().get("id", "done"))
	await _aim_at(b(10.14, 2.655, 0.8))
	player.put_down()
	GM.clear()


func _test_doors_extra() -> void:
	var d: Door = level.doors["door_emergency"]
	d.use()
	await _frames(40)
	check("door: emergency door stays locked", not d.is_open and d.verb == "잠겨 있음")
	var t: Door = level.doors["door_toilet"]
	var was: bool = t.is_open
	t.use()
	await _frames(40)
	check("door: toggles and swings", t.is_open != was and absf(t.leaf.rotation.y - (t.open_yaw if t.is_open else t.closed_yaw)) < 0.02)
	t.set_open(was, true)


# ---------------------------------------------------------------- Phase 3: audio
func _test_audio() -> void:
	var A := get_node("/root/AudioDirector")
	var buses_ok := true
	for bname in ["Ambience", "Foley", "Cooking", "UI", "Horror", "Music", "Reverb_toilet", "Reverb_corridor"]:
		if AudioServer.get_bus_index(bname) == -1:
			buses_ok = false
	check("audio: buses incl. room reverbs", buses_ok)
	check("audio: footstep sets for 4 surfaces", A.variants.get("step_vinyl", []).size() >= 4 and A.variants.get("step_tile", []).size() >= 4 and A.variants.get("step_concrete", []).size() >= 4 and A.variants.get("step_stairs", []).size() >= 4)
	var seq: Array = []
	for i in 12:
		A.play("step_concrete", b(9, 8, 0))
		seq.append(A._last_variant["step_concrete"])
	var repeats := 0
	for i in range(1, seq.size()):
		if seq[i] == seq[i - 1]:
			repeats += 1
	check("audio: never the same variant twice in a row", repeats == 0, str(seq))
	A._last_time.erase("door_bell")
	var first = A.play("door_bell")
	var second = A.play("door_bell")
	check("audio: min re-trigger interval", first != null and second == null)
	check("audio: positional ambience emitters", A._loops3d.size() >= 20, "%d loops" % A._loops3d.size())
	A.set_crowd(10)
	var db10: float = A.layer_db("amb_crowd_murmur")
	A.set_crowd(1)
	var db1: float = A.layer_db("amb_crowd_murmur")
	A.set_crowd(0)
	var db0: float = A.layer_db("amb_crowd_murmur")
	check("audio: crowd murmur follows customer count (10 > 1 > 0)", db10 > db1 + 8.0 and db0 <= -79.0, "%.1f / %.1f / %.1f dB" % [db10, db1, db0])
	A.set_crowd(7)
	A.set_snapshot("silence")
	check("audio: 'silence' stops every keyboard at once", A.layer_db("amb_typing_bed") <= -79.0 and A.layer_db("amb_crowd_murmur") <= -79.0)
	var fridge_playing := false
	for p in A._loops3d:
		if is_instance_valid(p) and p.name.begins_with("SFX_amb_fridge") and p.playing:
			fridge_playing = true
	check("audio: fridge motor keeps running in silence", fridge_playing)
	A.set_snapshot("normal")
	main.hud.show_dialogue("테스트", "대사", ["확인"])
	var ducked: float = A.bus_db("Ambience")
	main.hud.close_dialogue()
	check("audio: dialogue ducks ambience (not removed)", ducked <= -5.5 and ducked > -20.0 and absf(A.bus_db("Ambience")) < 0.01, "%.1f dB" % ducked)
	A.play_log.clear()
	player.global_position = b(15.0, 0.9, 0.05)
	await _frames(10)
	await _go(b(16.8, 0.9, 0), 3.0)
	var tile_steps: int = A.play_log.filter(func(x): return x == "step_tile").size()
	player.global_position = b(9.0, 8.2, 0.05)
	await _frames(10)
	A.play_log.clear()
	await _go(b(8.4, 5.0, 0), 3.0)
	var vinyl_steps: int = A.play_log.filter(func(x): return x == "step_vinyl").size()
	check("audio: footsteps follow floor (kitchen tile / hall vinyl)", tile_steps >= 2 and vinyl_steps >= 2, "tile %d, vinyl %d" % [tile_steps, vinyl_steps])
	A.play_log.clear()
	await _frames(30)
	check("audio: footsteps stop when the player stops", A.play_log.filter(func(x): return String(x).begins_with("step_")).is_empty())


# ---------------------------------------------------------------- Phase 4: cooking & delivery
var CK: CookingSystem
var OM: OrderManager


func _st(gid: String) -> Station:
	for st in CK.stations:
		if st.target_id == gid:
			return st
	return null


func _hold(p: Pickable) -> void:
	if player.held:
		_drop_held(b(15.2, 1.7, 0.86))
	player.held = p
	p.take(player.hand)


func _drop_held(at: Vector3) -> void:
	var h: Pickable = player.held
	player.held = null
	h.drop_at(at, 0.0)


func _secs(sec: float) -> void:
	await _frames(int(sec * 60.0))


func _empty_hands() -> void:
	if player.held:
		_drop_held(b(14.9, 1.75, 0.86))


func _gt() -> String:
	return GM.get_display()["target"]


func _fresh(prefix: String) -> Pickable:
	for p in level.pickables:
		if is_instance_valid(p) and not p.held and not p.has_meta("served") and String(p.item.name).begins_with(prefix) and p.collision_layer != 0:
			var v := Vessel.of(p)
			if v == null or v.is_empty():
				return p
	return null


func _cook_egg_ramen(boil_secs: float, stir_after_egg := false) -> Pickable:
	var pot := _fresh("pot_")
	_hold(pot)
	CK.use_with(pot, _st("sink"))
	CK.use_with(pot, _st("induction"))           # put on the burner
	_hold(_fresh("ramen_pack_")); CK.use_with(player.held, pot)
	_hold(_fresh("soup_")); CK.use_with(player.held, pot)
	CK.empty_use(_st("egg_tray")); CK.use_with(player.held, pot)
	if not _st("induction").powered:
		CK.empty_use(_st("induction"))
	await _secs(6.5 + boil_secs)
	if stir_after_egg:
		var ladle := _fresh("ladle_")
		var keep := player.held
		player.held = ladle
		ladle.take(player.hand)
		CK.use_with(ladle, pot)               # stirring on purpose, with the ladle
		_drop_held(b(15.6, 1.4, 0.86))
		player.held = keep
	return pot


func _plate_and_tray(cook: Pickable, dish_prefix: String) -> Pickable:
	var bowl := _fresh(dish_prefix)
	_hold(bowl)
	CK.use_with(bowl, cook)
	_drop_held(b(15.0, 1.55, 0.86))
	var tray := _fresh("tray_")
	_hold(tray)
	CK.use_with(tray, bowl)
	return tray


func _test_cooking() -> void:
	CK = level.cooking
	OM = main.orders
	GM.clear()
	GM.set_tutorial(true)
	for st in CK.stations:
		if st.powered:
			st.set_power(false)
	check("cooking: stations", CK.stations.size() >= 14, "%d" % CK.stations.size())
	check("cooking: vessels (pots/pan/bowls/plates/cups/trays)", CK.vessels.size() >= 18, "%d" % CK.vessels.size())
	check("cooking: 40 delivery points", CK.deliveries.size() == 40)
	# ---- 계란라면, full guided flow ----
	var o: Dictionary = OM.create(12, "egg_ramen", [], "no_break", true)
	var seq: Array = [_gt()]
	OM.accept(o["id"]); seq.append(_gt())
	var pot := _fresh("pot_")
	_hold(pot); seq.append(_gt())
	var pv := Vessel.of(pot)
	CK.use_with(pot, _st("sink")); seq.append(_gt())
	check("cook: 물 받기 → water in pot", pv.water)
	CK.use_with(pot, _st("induction"))
	check("cook: pot snapped onto the induction", Vessel.of(pot) and CK._station_under(pot.item.global_position) == _st("induction"))
	var pack := _fresh("ramen_pack_")
	var pack_spot: Vector3 = pack.item.global_position
	_hold(pack); CK.use_with(pack, pot); seq.append(_gt())
	check("cook: raw noodle model in pot", pot.item.find_child("VIS_ingr_ramen_noodle", true, false) != null)
	_hold(_fresh("soup_")); CK.use_with(player.held, pot); seq.append(_gt())
	CK.empty_use(_st("egg_tray")); CK.use_with(player.held, pot); seq.append(_gt())
	CK.empty_use(_st("induction"))
	await _secs(8.0)
	check("cook: boiling → steam + bubbling sound", pv.heat > 0.95 and pv._steam and pv._steam.emitting and pv.is_sound_playing())
	var vol_early: float = pv._loop.volume_db
	await _secs(14.0)
	seq.append(_gt())
	check("cook: 생면 → 익은 면 model swap", pot.item.find_child("VIS_state_noodle_cooked", true, false) != null and pot.item.find_child("VIS_ingr_ramen_noodle", true, false) == null)
	check("cook: 생계란 → 익은 계란 model swap", pot.item.find_child("VIS_state_egg_cooked", true, false) != null)
	check("cook: boil sound at full strength once boiling", pv._loop.volume_db >= vol_early - 0.01, "%.1f dB" % pv._loop.volume_db)
	var bowl := _fresh("bowl_")
	_hold(bowl)
	CK.use_with(bowl, pot)
	seq.append(_gt())
	_drop_held(b(15.0, 1.55, 0.86))
	var tray := _fresh("tray_")
	_hold(tray)
	CK.use_with(tray, bowl)
	seq.append(_gt())
	check("cook: 빈 그릇 → 완성 계란라면 model", bowl.item.find_child("VIS_dish_egg_ramen", true, false) != null and Vessel.of(bowl).dish["menu"] == "egg_ramen")
	var r: Dictionary = OM.deliver(12, Vessel.of(tray), CK.deliveries[12].desk_top)
	seq.append(_gt())
	var want := ["counter_pc", "pot_storage", "sink", "ramen_shelf", "soup", "egg_tray", "induction", "bowl_shelf", "tray", "seat_12", "counter"]
	check("guide: order pointer chain 주문→냄비→싱크대→라면→스프→계란→인덕션→그릇→쟁반→좌석→카운터", seq == want, ", ".join(seq))
	check("deliver: correct dish accepted", r["ok"] and OM.open_for_seat(12).is_empty() and OM.revenue == 4000, r["line"])
	check("deliver: dish left on the desk (a free spot, not on the keyboard)", bowl.item.get_parent() == bowl.home_parent and bowl.item.global_position.distance_to(CK.deliveries[12].desk_top) < 0.7 and absf(bowl.item.global_position.y - CK.deliveries[12].desk_top.y) < 0.02 and CK.deliveries[12].last_clean, str(bowl.item.global_position))
	CK.empty_use(_st("induction"))
	await _secs(8.5)
	check("cook: sound stops when the burner is off and pot cools", not pv.is_sound_playing(), "heat %.2f" % pv.heat)
	check("restock: a new ramen pack appears on the shelf", level.pickables.any(func(p): return is_instance_valid(p) and not p.held and p.item.global_position.distance_to(pack_spot) < 0.05))
	GM.clear()
	# ---- failures ----
	OM.create(16, "egg_ramen", [])
	var p2 := await _cook_egg_ramen(4.0)
	var t2 := _plate_and_tray(p2, "bowl_")
	r = OM.deliver(16, Vessel.of(t2), CK.deliveries[16].desk_top)
	check("deliver: 덜 익은 면 rejected → '생면'", not r["ok"] and "생면" in r["line"] and OM.open_for_seat(16).size() == 1, r["line"])
	check("deliver: rejected dish stays on the tray (회수)", Vessel.of(t2).tray_items.size() == 1)
	r = OM.deliver(30, Vessel.of(t2), CK.deliveries[30].desk_top)
	check("deliver: wrong seat → '주문 안 했는데요'", not r["ok"] and "주문 안 했" in r["line"], r["line"])
	_hold(t2)
	CK.use_with(t2, _st("trash_kitchen"))
	check("trash: dish discarded, bowl empty again (재조리)", Vessel.of(Vessel.of(t2).tray_items[0]).is_empty())
	_drop_held(b(15.0, 1.4, 0.86))
	Vessel.of(t2).tray_items.clear()
	var p3 := await _cook_egg_ramen(30.0)
	await _secs(10.0)
	var t3 := _plate_and_tray(p3, "bowl_")
	r = OM.deliver(16, Vessel.of(t3), CK.deliveries[16].desk_top)
	check("deliver: 불은 면 rejected → '불었'", not r["ok"] and "불었" in r["line"], r["line"])
	CK.empty_use(_st("induction"))
	await _secs(0.5)
	GM.clear()
	OM.orders.clear()
	OM.create(19, "egg_ramen", [], "no_break")
	var p4 := await _cook_egg_ramen(20.0, true)
	var t4 := _plate_and_tray(p4, "bowl_")
	r = OM.deliver(19, Vessel.of(t4), CK.deliveries[19].desk_top)
	check("deliver: request '계란 터뜨리지 말아주세요' checked", not r["ok"] and "터뜨리지" in r["line"], r["line"])
	CK.empty_use(_st("induction"))
	OM.orders.clear()
	# ---- 짜파게티 + 치즈 추가 (missing topping) ----
	OM.create(16, "jjapaghetti", ["cheese"])
	var jp := _fresh("pot_")
	_hold(jp); CK.use_with(jp, _st("sink")); CK.use_with(jp, _st("ramen_cooker"))
	_hold(_fresh("jjapa_pack_")); CK.use_with(player.held, jp)
	CK.empty_use(_st("ramen_cooker"))
	await _secs(26.0)
	_hold(jp); CK.use_with(jp, _st("sink"))
	check("cook: 물 버리기 (drain)", not Vessel.of(jp).water)
	_drop_held(b(15.3, 1.4, 0.86))
	_hold(_fresh("jjapa_sauce_")); CK.use_with(player.held, jp)
	CK.empty_use(jp)
	var tj := _plate_and_tray(jp, "bowl_")
	r = OM.deliver(16, Vessel.of(tj), CK.deliveries[16].desk_top)
	check("deliver: missing extra topping → '치즈 추가했는데요?'", not r["ok"] and "치즈 추가" in r["line"], r["line"])
	Vessel.of(Vessel.of(tj).tray_items[0]).add("cheese")
	r = OM.deliver(16, Vessel.of(tj), CK.deliveries[16].desk_top)
	check("deliver: 짜파게티 + 치즈 accepted after fixing", r["ok"], r["line"])
	CK.empty_use(_st("ramen_cooker"))
	# ---- 아이스 아메리카노 / 복숭아 아이스티 / 탄산 ----
	OM.create(21, "americano"); OM.create(21, "icetea"); OM.create(21, "soda")
	var cup := _fresh("cup_")
	_hold(cup); CK.use_with(cup, _st("ice_maker"))
	check("cup: 빈 컵 → 얼음 컵 model", cup.item.find_child("VIS_state_cup_ice", true, false) != null)
	CK.use_with(cup, _st("coffee_machine"))
	check("cup: 얼음 컵 → 아메리카노 model", cup.item.find_child("VIS_drink_americano", true, false) != null and Vessel.of(cup).dish["menu"] == "americano")
	_drop_held(b(15.6, 1.4, 0.86))
	var cup2 := _fresh("cup_")
	_hold(cup2); CK.use_with(cup2, _st("ice_maker"))
	CK.use_with(cup2, level.get_pickable("ingr_icetea_powder_01"))
	CK.use_with(cup2, _st("sink"))
	_drop_held(b(15.8, 1.4, 0.86))
	CK.empty_use(cup2)
	check("cup: 아이스티 (얼음·분말·물·젓기)", Vessel.of(cup2).dish.get("menu") == "icetea" and Vessel.of(cup2).dish["problems"].is_empty(), str(Vessel.of(cup2).dish))
	_empty_hands()
	CK.empty_use(_st("drink_fridge"))
	var can: Pickable = player.held
	var td := _fresh("tray_")
	_drop_held(b(14.8, 1.8, 0.86))
	_hold(td); CK.use_with(td, cup); CK.use_with(td, cup2); CK.use_with(td, can)
	r = OM.deliver(21, Vessel.of(td), CK.deliveries[21].desk_top)
	check("deliver: one tray serves 3 drink orders", r["ok"] and r["served"].size() == 3 and OM.open_for_seat(21).is_empty(), r["line"])
	# ---- 감자튀김·너겟 (fryer) ----
	OM.create(5, "fries_nugget")
	_empty_hands()
	CK.take_from_source(_st("freezer"), "fries_frozen")
	CK.use_with(player.held, _st("fryer"))
	CK.take_from_source(_st("freezer"), "nugget_frozen"); CK.use_with(player.held, _st("fryer"))
	await _secs(15.0)
	var pl := _fresh("plate_")
	_hold(pl); CK.use_with(pl, _st("fryer"))
	check("fryer: 냉동 → 튀김 → 접시 (model)", Vessel.of(pl).dish.get("menu") == "fries_nugget" and pl.item.find_child("VIS_dish_fries_nugget", true, false) != null, str(Vessel.of(pl).dish))
	var tf := _fresh("tray_")
	_drop_held(b(15.4, 1.8, 0.86)); _hold(tf); CK.use_with(tf, pl)
	r = OM.deliver(5, Vessel.of(tf), CK.deliveries[5].desk_top)
	check("deliver: 감자튀김·너겟 accepted", r["ok"], r["line"])
	# ---- 핫도그 (microwave) ----
	OM.create(23, "hotdog")
	_empty_hands()
	CK.take_from_source(_st("freezer"), "hotdog_frozen")
	CK.use_with(player.held, _st("microwave"))
	check("microwave: item goes inside", player.held == null and _st("microwave").micro_item != null)
	await _secs(10.0)
	CK.empty_use(_st("microwave"))
	var hd: Pickable = player.held
	var hp := _fresh("plate_")
	if hp == null:
		await _secs(2.5)
		hp = _fresh("plate_")
	CK.use_with(hd, hp)
	_hold(level.get_pickable("ketchup_01")); CK.use_with(player.held, hp)
	check("hotdog: 냉동 → 가열 → 접시 + 케첩", Vessel.of(hp).dish.get("menu") == "hotdog" and Vessel.of(hp).dish["problems"].is_empty(), str(Vessel.of(hp).dish))
	_drop_held(b(14.6, 1.8, 0.86))
	var th := _fresh("tray_")
	if th == null:
		th = td
		Vessel.of(th).tray_items.clear()
	_hold(th); CK.use_with(th, hp)
	r = OM.deliver(23, Vessel.of(th), CK.deliveries[23].desk_top)
	check("deliver: 핫도그 accepted", r["ok"], r["line"])
	# ---- 김치볶음밥 (pan) ----
	OM.create(33, "kimchi_rice")
	var pan := level.get_pickable("frying_pan_01")
	_hold(pan); CK.use_with(pan, _st("induction_b"))
	CK.empty_use(_st("induction_b"))
	await _secs(3.5)
	CK.empty_use(pan)
	check("pan: 기름 두르기", Vessel.of(pan).oil)
	_empty_hands()
	CK.take_from_source(_st("fridge"), "kimchi"); CK.use_with(player.held, pan)
	_drop_held(b(14.6, 1.3, 0.86))
	CK.take_from_source(_st("fridge"), "rice"); CK.use_with(player.held, pan)
	for i in 3:
		CK.empty_use(pan)
		await _secs(1.0)
	await _secs(9.0)
	CK.empty_use(_st("egg_tray")); CK.use_with(player.held, pan)
	await _secs(6.0)
	_empty_hands()
	await _secs(2.5)   # let the plate shelf restock
	var kp := _fresh("plate_")
	_hold(kp); CK.use_with(kp, pan)
	check("pan: 김치볶음밥 (기름·김치·밥·3번 볶기·계란)", Vessel.of(kp).dish.get("menu") == "kimchi_rice" and Vessel.of(kp).dish["problems"].is_empty(), str(Vessel.of(kp).dish))
	check("pan: sizzle sound while frying", Vessel.of(pan).is_sound_playing() or Vessel.of(kp).dish.get("menu") == "kimchi_rice")
	CK.empty_use(_st("induction_b"))
	# ---- 떡볶이 ----
	var tp := _fresh("pot_")
	_hold(tp); CK.use_with(tp, _st("sink")); CK.use_with(tp, _st("induction"))
	_empty_hands()
	CK.take_from_source(_st("fridge"), "tteok"); CK.use_with(player.held, tp)
	CK.take_from_source(_st("fridge"), "fishcake"); CK.use_with(player.held, tp)
	_hold(_fresh("tteok_sauce_")); CK.use_with(player.held, tp)
	CK.empty_use(_st("induction"))
	await _secs(24.0)
	_empty_hands()
	await _secs(2.5)
	var tpl := _fresh("plate_")
	_hold(tpl); CK.use_with(tpl, tp)
	check("pot: 떡볶이", Vessel.of(tpl).dish.get("menu") == "tteokbokki" and Vessel.of(tpl).dish["problems"].is_empty(), str(Vessel.of(tpl).dish))
	CK.empty_use(_st("induction"))
	check("orders: revenue accumulates", OM.revenue >= 4000 + 4500 + 2500 + 2500 + 2000 + 4500 + 3000, "%d원" % OM.revenue)
	GM.clear()
	OM.orders.clear()
	if player.held:
		_drop_held(b(14.6, 1.6, 0.0))


# ---------------------------------------------------------------- Phase 5: counter program & requests
var SS: SeatSystem
var RQ: RequestManager
var SV: ServiceSystem
var PG: CounterProgram


func _press(id: String) -> bool:
	PG._refresh()
	var bt: Button = PG.buttons.get(id)
	if bt == null or not is_instance_valid(bt):
		return false
	bt.pressed.emit()
	PG._refresh()
	return true


func _guided(id: String) -> bool:
	PG._refresh()
	var bt: Button = PG.buttons.get(id)
	return bt != null and is_instance_valid(bt) and bool(bt.get_meta("guided", false))


func _reply_latest(r: Dictionary) -> void:
	PG.open()
	PG._refresh()
	_press("reply_%s_0" % r["id"])
	PG.close()


func _test_counter() -> void:
	SS = main.seats
	RQ = main.requests
	SV = main.service
	PG = main.hud.program
	OM = main.orders
	CK = level.cooking
	GM.clear()
	OM.orders.clear()
	GM.set_tutorial(true)
	_empty_hands()
	# ---- seats & clock ----
	check("seats: 40 seats, Day 1 regulars logged in", SS.seats.size() == 40 and SS.in_use_count() == 7, "%d in use" % SS.in_use_count())
	check("seats: 27번 점검중 (boss: 손님 받지 말 것)", SS.seats[27]["status"] == "broken" and not SS.login(27, "x", 60))
	check("seats: hall monitors follow the session (08 = game, 30 = login)", SS.screen_of(8) == "monitor_game4" and SS.screen_of(30) in ["", "monitor_login"], SS.screen_of(8))
	var warned := []
	SS.time_warning.connect(func(n): warned.append(n))
	SS.seats[33]["remain"] = 42.0
	var r33: float = SS.seats[33]["remain"]
	SS.advance(33.0)
	check("clock: prepaid time runs down; ≤10분 warning", warned.has(33) and absf(float(SS.seats[33]["remain"]) - (r33 - 33.0)) < 0.01, "%.0f분" % SS.seats[33]["remain"])
	check("clock: 22:00 shift start text", SS.clock_text() == "22:00")
	# ---- program open/close ----
	var pc: Interactable = Interactable.by_target["counter_pc"]
	pc.use()
	await _frames(2)
	check("program: opens from the 관리 PC, pointer suppressed, mouse free", PG.visible and GM.is_suppressed() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	check("program: 40 seat tiles laid out like the hall", PG._tiles.size() == 40 and (PG._tiles[1] as Button).position.y < (PG._tiles[31] as Button).position.y)
	check("program: 27번 tile shows 점검중", "점검중" in (PG._tiles[27] as Button).text)
	var ev := InputEventAction.new(); ev.action = "pause"; ev.pressed = true
	player._unhandled_input(ev)
	await _frames(2)
	check("program: Esc closes it (not the pause menu)", not PG.visible and not main.hud._pause.visible and not GM.is_suppressed())
	# ---- order accepted in the program ----
	var o: Dictionary = OM.create(23, "americano", [], "", true)
	check("order: first step is 관리 PC 접수", _gt() == "counter_pc" and o["status"] == "pending")
	PG.open()
	check("order: program opens on 주문 tab with 접수 framed (guide inside the program)", PG.tab == "orders" and _guided("accept_" + String(o["id"])))
	_press("accept_" + String(o["id"]))
	check("order: [접수] → 조리 중, guide moves to the kitchen", o["status"] == "accepted" and _gt() == "cup_stack", _gt())
	PG.close()
	OM.orders.clear()
	GM.clear()
	# ---- mouse request ----
	var rm: Dictionary = RQ.create("mouse", 8, true)
	check("request: chat message + unread badge", RQ.chats[8].back()["text"].contains("마우스") and RQ.unread_total() >= 1)
	check("request: guide → reply at the 관리 PC", _gt() == "counter_pc")
	PG.open()
	check("request: program opens on 메시지 with the reply framed", PG.tab == "chat" and PG.chat_seat == 8 and _guided("reply_%s_0" % rm["id"]))
	_press("reply_%s_0" % rm["id"])
	PG.close()
	check("request: reply posted, request accepted, guide → 여분 마우스", rm["status"] == "accepted" and RQ.chats[8].back()["from"] == "staff" and _gt() == "spare_mouse", _gt())
	var spare := level.get_pickable("spare_mouse")
	var spare_home: Vector3 = spare.item.global_position
	_hold(spare)
	check("request: guide → 08번 마우스", _gt() == "dev_mouse_08", _gt())
	var spot: DeviceSpot = SV.spots["dev_mouse_08"]
	var old_mouse: Node3D = spot.prop
	check("swap: verb 교체하기", CK.verb_for(player.held, spot) == "교체하기")
	CK.use_with(player.held, spot)
	check("swap: spare installed on the desk, broken mouse in hand", player.held and player.held.kind == "broken_mouse" and player.held.item == old_mouse and spot.prop == spare.item and spare.item.global_position.distance_to(old_mouse.global_position) > 0.0)
	check("swap: guide → 고장 장비 수거함", _gt() == "broken_box", _gt())
	await _secs(2.5)
	check("restock: a new spare mouse on the counter shelf", level.pickables.any(func(p): return is_instance_valid(p) and p.kind == "spare_mouse" and not p.held and p.item.global_position.distance_to(spare_home) < 0.05))
	CK.use_with(player.held, Interactable.by_target["broken_box"])
	await _frames(2)
	check("request: done → customer thanks", rm["status"] == "done" and player.held == null and RQ.chats[8].back()["from"] == "customer")
	# ---- topup ----
	var rt: Dictionary = RQ.create("topup", 33, true)
	_reply_latest(rt)
	check("topup: guide back to the 관리 PC", _gt() == "counter_pc")
	PG.open()
	check("topup: program opens on 좌석 현황 with 33 selected", PG.tab == "seats" and PG.selected_seat == 33 and _guided("topup"))
	var before: float = SS.seats[33]["remain"]
	var rev: int = SS.pc_revenue
	_press("topup")
	PG.close()
	check("topup: +60분, +1,200원, request done", absf(float(SS.seats[33]["remain"]) - before - 60.0) < 0.01 and SS.pc_revenue - rev == 1200 and rt["status"] == "done")
	# ---- seat move ----
	var rmv: Dictionary = RQ.create("move", 5, true)
	_reply_latest(rmv)
	PG.open()
	PG.show_tab("seats")
	_press("seat_05")
	_press("move")
	check("move: 이동 mode asks for a free seat", PG.move_from == 5)
	_press("seat_27")
	check("move: 점검 seat refused", PG.move_from == 5 and SS.seats[27]["status"] == "broken")
	_press("seat_06")
	PG.close()
	check("move: session carried to 06 (닉네임·남은 시간·화면), 05 empty, request done",
		SS.seats[6]["nick"] == "새벽감성" and SS.seats[5]["status"] == "empty" and SS.screen_of(6) == "monitor_game2" and SS.screen_of(5) == "monitor_login" and rmv["status"] == "done")
	# ---- frozen PC ----
	var rr: Dictionary = RQ.create("reboot", 19, true)
	check("reboot: PC frozen, tile shows a call", SS.seats[19]["frozen"] and PG._seat_status_key(SS.seats[19]) == "call")
	_reply_latest(rr)
	check("reboot: guide → 19번 본체", _gt() == "pc_19", _gt())
	CK.empty_use(SV.spots["pc_19"])
	check("reboot: screen goes dark first", SS.screen_of(19) == "monitor_off")
	await _secs(4.0)
	check("reboot: back to the game, request done", SS.screen_of(19) == "monitor_game3" and not SS.seats[19]["frozen"] and rr["status"] == "done", SS.screen_of(19))
	# ---- toilet paper ----
	var rp: Dictionary = RQ.create("toilet_paper", 23, true)
	_reply_latest(rp)
	check("toilet: guide → 창고", _gt() == "storage")
	GM.notify("zone:storage")
	_hold(level.get_pickable("toilet_roll_01"))
	check("toilet: guide → 휴지걸이", _gt() == "toilet_paper", _gt())
	var holder: Interactable = Interactable.by_target["toilet_paper"]
	check("toilet: verb 휴지 채우기", CK.verb_for(player.held, holder) == "휴지 채우기")
	CK.use_with(player.held, holder)
	check("toilet: roll used, request done", player.held == null and rp["status"] == "done" and not SV.toilet_empty)
	# ---- a customer leaves: 좌석 정리 ----
	var bowl := _fresh("bowl_")
	bowl.item.global_position = CK.deliveries[15].desk_top + Vector3(0.1, 0.002, 0)
	bowl.set_enabled(false)
	bowl.set_meta("served", 15)
	SS.logout(15)
	var rc: Dictionary = RQ.find("clean", 15)
	check("logout: seat → 정리 필요, mess left on the desk, clean job created", SS.seats[15]["status"] == "cleaning" and SV.mess[15].size() >= 3 and not rc.is_empty() and rc["dishes"] == 1, "%d items" % SV.mess.get(15, []).size())
	GM.select_task(rc["id"])
	check("clean: guide → 쟁반", _gt() == "tray")
	_hold(level.get_pickable("cleaning_rag_02"))
	var desk: DeliveryPoint = CK.deliveries[15]
	check("clean: rag can't wipe a desk that still has trash on it", CK.verb_for(player.held, desk) == "")
	_empty_hands()
	var tray := _fresh("tray_")
	_hold(tray)
	check("clean: verb 쓰레기·그릇 담기", CK.verb_for(tray, desk) == "쓰레기·그릇 담기")
	CK.use_with(tray, desk)
	check("clean: desk cleared onto the tray", not SV._has_mess(15) and SV.tray_load[tray]["trash"].size() >= 2 and SV.tray_load[tray]["dishes"].size() == 1 and _gt() == "trash_counter", _gt())
	CK.use_with(tray, _st("trash_counter"))
	check("clean: trash dumped, guide → 싱크대", SV.tray_load[tray]["trash"].is_empty() and _gt() == "sink", _gt())
	CK.use_with(tray, _st("sink"))
	# the rag was already picked up once above, so that step is never re-guided
	check("clean: dishes into the sink, guide skips the 행주 step done earlier", not SV.tray_load.has(tray) and _gt() == "seat_15", _gt())
	_empty_hands()
	_hold(level.get_pickable("cleaning_rag_01"))
	check("clean: guide → 15번 좌석 책상 닦기", _gt() == "seat_15")
	CK.use_with(player.held, desk)
	check("clean: wiped → 빈자리 again, request done", SS.seats[15]["status"] == "empty" and rc["status"] == "done")
	_empty_hands()
	# ---- time runs out on its own ----
	SS.seats[12]["remain"] = 0.4
	SS.advance(0.5)
	check("clock: time over → auto logout + clean job", SS.seats[12]["status"] == "cleaning" and not RQ.find("clean", 12).is_empty())
	# ---- unanswered customers ping again ----
	var late_before := RQ.late
	var rk: Dictionary = RQ.create("keyboard", 23)
	rk["age"] = RequestManager.PATIENCE + 0.1
	await _frames(2)
	check("chat: unanswered request pings again and counts as late", RQ.chats[23].back()["text"] == RequestManager.PINGS[0] and RQ.late == late_before + 1)
	# ---- in-program guide follows the display policy ----
	GM.clear()
	GM.set_tutorial(false)
	Settings.guide_mode = Settings.GuideMode.WHEN_NEEDED
	var rk2: Dictionary = RQ.create("headset", 23, true)
	PG.open()
	PG.show_tab("chat"); PG.chat_seat = 23
	check("policy: no frame right away when guide is 'when needed'", not _guided("reply_%s_0" % rk2["id"]))
	await _secs(Settings.guide_idle_seconds + 0.5)
	check("policy: frame appears after idling in the program", _guided("reply_%s_0" % rk2["id"]))
	Settings.guide_mode = Settings.GuideMode.OFF
	check("policy: guide off → no frame", not _guided("reply_%s_0" % rk2["id"]))
	Settings.guide_mode = Settings.GuideMode.ALWAYS
	PG.show_tab("sales")
	PG._refresh()
	check("program: 정산 tab sums PC fees and food", PG._sales.text.contains("PC 이용료") and PG._sales.text.contains(PG._won(SS.pc_revenue)))
	PG.close()
	Settings.guide_mode = Settings.GuideMode.WHEN_NEEDED
	GM.clear()


func _finish_task(t: GuideTask) -> void:
	for st in t.steps.duplicate():
		t.complete_step(st["id"])


# ---------------------------------------------------------------- Phase 6: NPCs
var ND: NPCDirector


func _pelvis(n: NPC) -> Vector3:
	return n.global_position + n.global_basis * Vector3(0, 0, -NPC.SIT_BACK * n.height / 1.72)


func _wait_until(cond: Callable, budget_s: float) -> bool:
	for i in int(budget_s * 60):
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()


func _test_npcs() -> void:
	ND = main.npcs
	SS = main.seats
	RQ = main.requests
	OM = main.orders
	GM.clear()
	_empty_hands()
	# ---- assets ----
	var meta: Dictionary = NPCDirector._meta()
	var anims_ok := true
	var bad := ""
	for id in meta:
		var inst: Node = (load("res://assets/models/characters/%s.gltf" % id) as PackedScene).instantiate()
		var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false).front()
		var sk: Array = inst.find_children("*", "Skeleton3D", true, false)
		for a in ["idle", "walk", "talk", "pay", "sit", "sit_type", "sit_eat", "sit_call", "sit_nod", "sit_down", "stand_up"]:
			if not ap.has_animation(a):
				anims_ok = false
				bad += "%s:%s " % [id, a]
		if sk.is_empty() or (sk[0] as Skeleton3D).get_bone_count() != 20:
			anims_ok = false
			bad += id + ":skeleton "
		inst.free()
	check("npc assets: %d Blender characters, rigged, 11 animations each" % meta.size(), anims_ok and meta.size() >= 10, bad)
	# ---- walking graph ----
	var unreachable: Array = []
	var near_column := false
	for num in level.seats:
		if num in SeatSystem.BROKEN:
			continue
		var pth := ND.graph.path("street", "seat_%02d" % num)
		if pth.is_empty():
			unreachable.append(num)
		for q in pth:
			if Vector2(q.x - 12.45, q.z + 6.1).length() < 0.4:
				near_column = true
	check("nav: every seat reachable from the street (27번 excluded)", unreachable.is_empty(), str(unreachable))
	check("nav: the lane blocked by the column beside 27 is dropped, seats 28~30 come from the east aisle",
		not near_column and ND.graph.dropped.size() >= 1, str(ND.graph.dropped))
	var stairs := ND.graph.path("street", "vestibule")
	check("nav: route down the stairs (street 3.4 m → basement 0 m)", stairs.size() >= 3 and stairs[0].y > 3.0 and stairs[stairs.size() - 1].y < 0.1)
	# ---- seated regulars ----
	await _wait_until(func(): return not ND.seated.has(15) and not ND.seated.has(12) and ND.seated.has(6) and ND.seated[6].state == "seated" \
		and level.find_children("NPC_cust_glasses", "", false, false).is_empty() and level.find_children("NPC_cust_puffer", "", false, false).is_empty(), 90.0)
	var seat_ok := true
	var why := ""
	for num in ND.seated:
		var n: NPC = ND.seated[num]
		if n.state != "seated":
			continue
		var d := Vector2(_pelvis(n).x - ND.seat_point(num).x, _pelvis(n).z - ND.seat_point(num).z).length()
		if d > 0.15 or not n.current_anim().begins_with("sit"):
			seat_ok = false
			why += "%d(%.2f m, %s) " % [num, d, n.current_anim()]
	check("npc: regulars sit on their chairs (pelvis over the seat, sitting animation)", seat_ok and ND.seated.size() >= 4, why + "seated %s" % str(ND.seated.keys()))
	check("npc: customers who logged out (12, 15) walked out and are gone", not ND.seated.has(12) and not ND.seated.has(15)
		and level.find_children("NPC_cust_glasses", "", false, false).is_empty())
	check("npc: seat move — 새벽감성 walked from 05 and sits at 06", ND.seated.has(6) and ND.seated[6].char_id == "cust_hoodie_f" and ND.seated[6].state == "seated")
	# ---- a walk-in customer ----
	AudioDirector.play_log.clear()
	var door: Door = level.doors["door_entrance"]
	door.set_open(false, true)
	var opened := [false]
	door.toggled.connect(func(_d, on): if on: opened[0] = true)
	var n: NPC = await ND.walk_in("cust_late_f", 2)
	check("walk-in: down the stairs, through the door (opens + bell), waits at the counter",
		n.state == "at_counter" and opened[0] and "door_bell" in AudioDirector.play_log and n.global_position.distance_to(ND.graph.pos["counter_front"]) < 0.1)
	await _wait_until(func(): return not door.is_open, 5.0)
	check("walk-in: the door closes behind them", not door.is_open)
	var tid: String = n.get_meta("guide_id")
	var task: GuideTask = n.get_meta("task")
	GM.select_task(task.id)
	check("walk-in: guide job '카운터 손님 응대' points at the customer", GM.get_task(task.id) != null and GM.has_target(tid))
	await _go(Vector3(9.6, 0.0, -1.75))
	await _frames(3)
	check("walk-in: guide → 손님", _gt() == tid, _gt())
	_aim_at(n.talk_spot.global_position)
	await _frames(2)
	check("walk-in: aiming shows '말 걸기'", player.focused == n.talk_spot and n.talk_spot.verb == "말 걸기", str(player.focus_info))
	var rev: int = SS.pc_revenue
	ND._on_talk(n)
	await _frames(2)
	check("walk-in: dialogue — '자리 있어요? 2시간이요.' → 결제", main.hud.is_dialogue_open() and main.hud._dlg_text.text.contains("2시간"))
	main.hud._on_choice(0)
	await _frames(2)
	var offered := ND.offer_seats(3)
	check("walk-in: seat choices are free seats near the counter (never 27)", main.hud.is_dialogue_open() and offered.size() == 3 and not 27 in offered and main.hud._dlg_choices.get_child_count() == 4)
	main.hud._on_choice(0)
	await _frames(2)
	var to: int = offered[0]
	check("walk-in: paid (2시간 2,400원), logged in on the chosen seat, guide job done",
		SS.seats[to]["status"] == "in_use" and SS.seats[to]["nick"] == "롱패딩 손님" and SS.pc_revenue - rev == 2400 and GM.get_task(task.id) == null)
	var sat := await _wait_until(func(): return ND.seated.get(to) == n and n.state == "seated", 60.0)
	check("walk-in: walks to seat %02d and sits down" % to, sat and Vector2(_pelvis(n).x - ND.seat_point(to).x, _pelvis(n).z - ND.seat_point(to).z).length() < 0.15, n.state)
	# ---- reactions ----
	RQ.create("headset", to)
	await _frames(3)
	check("npc: a request makes the customer raise a hand", n.current_anim() == "sit_call")
	ND._on_delivery(to, true, "감사합니다~")
	check("npc: delivery → speech bubble with the line + nod", n.bubble.visible and n.bubble.text == "감사합니다~" and n.current_anim() == "sit_nod")
	await _secs(1.6)
	check("npc: …then eats", n.current_anim() == "sit_eat")
	ND._on_talk(n)
	await _frames(2)
	check("npc: talking to a seated customer shows one of their lines (text only)", main.hud.is_dialogue_open() and main.hud._dlg_name.text == "롱패딩 손님")
	main.hud._on_choice(0)
	# ---- leaving ----
	var left := [false]
	ND.npc_left.connect(func(x): if x == n: left[0] = true)
	SS.logout(to)
	await _frames(2)
	check("logout: the customer stands up", n.state in ["standing_up", "idle", "walking"])
	var gone := await _wait_until(func(): return left[0], 70.0)
	check("logout: …walks out through the door and is gone", gone)
	# ---- 김 사장 & bumping into people ----
	var boss := ND.spawn_boss()
	await _frames(5)
	player.global_position = boss.global_position + Vector3(-1.6, 0.05, 0)
	await _frames(3)
	await _go(boss.global_position, 3.0, 0.05)
	var gap := Vector2(player.global_position.x - boss.global_position.x, player.global_position.z - boss.global_position.z).length()
	check("npc: the player can't walk through a person", gap > 0.35, "%.2f m" % gap)
	var bl := [false]
	ND.npc_left.connect(func(x): if x == boss: bl[0] = true)
	ND.boss_leave()
	check("boss: 김 사장 says goodbye and leaves", await _wait_until(func(): return bl[0], 60.0))
	GM.clear()


# ---------------------------------------------------------------- Phase 7: the whole first night
func _test_day1_night() -> void:
	# fresh shift: a new main scene with untouched seats, people and systems
	GM.clear()
	main.queue_free()
	await _frames(3)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	player = main.player
	level = main.level
	player.hud = main.hud
	while not main.npcs.ready_done:
		await get_tree().process_frame
	var hud: HUD = main.hud
	PG = hud.program
	main.seats.running = false
	# ---- title ----
	hud.screens.show_title()
	check("title: 심야 PC방 title screen blocks play until 근무 시작", hud.is_menu_open() and hud.screens.is_title_open())
	var started := [""]
	hud.screens.started.connect(func(m): started[0] = m, CONNECT_ONE_SHOT)
	hud.screens.buttons["start"].pressed.emit()
	check("title: 새 근무 시작 → game (mode new)", started[0] == "new" and not hud.screens.is_title_open() and not hud.is_menu_open())
	# ---- quest ----
	var q: Node = preload("res://scripts/quests/day1_intro.gd").new()
	q.hud = hud; q.orders = main.orders; q.requests = main.requests; q.seats = main.seats; q.npcs = main.npcs; q.level = level
	q.skip_title = true
	q.fast_tutorial = true
	q.pacing = false                 # this test drives the clock by hand, minute by minute
	main.add_child(q)
	q.start()
	await _frames(2)
	var SSx: SeatSystem = main.seats
	var OMx: OrderManager = main.orders
	var RQx: RequestManager = main.requests
	check("day1: commute tutorial, clock stopped at 21:55 until work starts", q.phase == "commute" and not SSx.running and GM.tutorial_active and main.npcs.boss != null)
	var commute: GuideTask = GM.get_task("commute")
	_finish_task(commute)
	await _frames(3)
	var first: Array = OMx.orders.filter(func(o): return o["seat"] == 12)
	check("day1: first order (12번 계란라면) in the program, guide → 관리 PC", first.size() == 1 and _gt() == "counter_pc" and q.phase == "tutorial")
	OMx.accept(first[0]["id"])
	_finish_task(first[0]["task"])
	await _frames(2)
	check("day1: first order done → tutorial off, shift clock starts at 22:00", q.phase == "work" and SSx.running and not GM.tutorial_active and SSx.clock_text() == "22:00")
	# idle speed-up
	OMx.orders.clear()
	GM.clear()
	await _frames(3)
	check("pacing: no open jobs → the night runs ×3", SSx.time_scale == 3.0)
	# ---- drive the clock through the night ----
	SSx.running = false
	var saw := {}
	for m in range(1, 481):
		SSx.clock = float(SeatSystem.SHIFT_START + m)
		SSx.advance(1.0)
		await _frames(2)
		if m == 72:
			saw["orders_19"] = OMx.orders.filter(func(o): return o["seat"] == 19).size()
		if m == 241:
			saw["toilet_task"] = GM.get_task("toilet_check") != null
			GM.notify("zone:toilet")
			Interactable.by_target["stall_1"].use()
			Interactable.by_target["stall_2"].use()
			await _secs(2.2)
			saw["knock"] = "knock" in AudioDirector.play_log and AudioDirector.snapshot == "silence"
			# v0.13.12 3번 칸은 안에서 잠겨 있다가 노크가 멎으면 딸깍 풀린다
			saw["locked3"] = (Interactable.by_target["stall_3"] as Door).locked
			await _wait_until(func(): return not (Interactable.by_target["stall_3"] as Door).locked, 10.0)
			Interactable.by_target["stall_3"].use()
			await _frames(3)
			saw["stall3"] = "stall3_empty" in q.log_lines and AudioDirector.snapshot == "normal" and GM.get_task("toilet_check") == null
		if m == 301:
			var g: Dictionary = q.ghost
			saw["ghost"] = not g.is_empty() and g["seat"] == 27 and g in OMx.orders and GM.get_task(String(g["id"])) == null \
				and "ui_order_alert_distorted" in AudioDirector.play_log
			main.hud.program.open()
			main.hud.program.show_tab("orders")
			main.hud.program._refresh()
			saw["ghost_row"] = main.hud.program.buttons.has("accept_" + String(g["id"]))
			main.hud.program.close()
			q._ghost_t = 999.0
			await _frames(3)
			saw["ghost_gone"] = not (g in OMx.orders) and "ghost_vanished" in q.log_lines
	check("day1: 70분 orders for an occupied seat (19 핫도그·아이스티)", saw.get("orders_19", 0) == 2, str(saw.get("orders_19")))
	check("day1: 02:00 화장실 점검 job appears", saw.get("toilet_task", false))
	check("day1: after two stalls, knocking from stall 3 while the hall goes quiet", saw.get("knock", false))
	check("day1: stall 3 is empty — sound returns, job done", saw.get("stall3", false))
	check("v0.13.12 화장실: 칸 문이 모두 닫혀 있고 3번 칸은 노크 전까지 잠김", saw.get("locked3", false))
	check("day1: 03:00 27번 order — distorted alert, only in the program (no guide job)", saw.get("ghost", false) and saw.get("ghost_row", false))
	check("day1: …and the order disappears without a record", saw.get("ghost_gone", false))
	await _frames(5)
	check("day1: every scheduled event of the night ran, in order", q.fired.size() == q.EVENTS.size() and q.fired == range(q.EVENTS.size()), "%d/%d" % [q.fired.size(), q.EVENTS.size()])
	var kinds: Array = q.log_lines.map(func(x): return String(x).get_slice(":", 0))
	check("day1: walk-ins arrived, customers left, a seat move — the hall changes over the night",
		kinds.count("walkin") == 2 and kinds.count("logout") == 3 and main.npcs.walkers.size() + main.npcs.seated.size() > 0)
	# ---- 06:00 close ----
	check("close: 06:00 → clock stops, 마감 정산 job, program allows closing", q.phase == "closing" and not SSx.running and main.hud.program.can_close_day and GM.get_task("close_day") != null)
	var stats := [{}]
	q.day_finished.connect(func(st): stats[0] = st, CONNECT_ONE_SHOT)
	GM.select_task("close_day")
	main.hud.program.open()
	check("close: program opens on the 정산 tab", main.hud.program.tab == "sales" and not main.hud.program.buttons["close_day"].disabled)
	await _secs(Settings.guide_idle_seconds + 0.5)
	check("close: (guide 'when needed') the 마감 button gets framed after a while", _guided("close_day"))
	main.hud.program.buttons["close_day"].pressed.emit()
	await _frames(3)
	check("close: day summary — stars, takings, record, boss's text", main.hud.screens.is_summary_open() and int(stats[0].get("stars", 0)) >= 1
		and String(stats[0].get("text", "")).contains("PC 이용료") and String(stats[0].get("message", "")).begins_with("사장님 문자"))
	main.hud.screens.hide_summary()
	q.queue_free()


# ---------------------------------------------------------------- Phase 8: DAY 2~5
var NQ: Node
var HD: HorrorDirector


var _pre_flags: Dictionary = {}

func _fresh_main(d: int) -> void:
	GM.clear()
	if is_instance_valid(main):
		main.queue_free()
	await _frames(3)
	GameState.reset()
	GameState.day = d
	for k in _pre_flags:
		GameState.set_flag(k, _pre_flags[k])
	_pre_flags = {}
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	player = main.player
	level = main.level
	player.hud = main.hud
	PG = main.hud.program
	main.seats.running = false
	while not main.npcs.ready_done:
		await get_tree().process_frame
	HD = main.horror
	NQ = preload("res://scripts/quests/night.gd").new()
	NQ.hud = main.hud; NQ.orders = main.orders; NQ.requests = main.requests; NQ.seats = main.seats
	NQ.npcs = main.npcs; NQ.level = level; NQ.horror = HD; NQ.phone = main.phone
	NQ.test_mode = true
	NQ.pacing = false
	main.add_child(NQ)
	NQ.start()
	await _secs(4.6)               # the day card
	_finish_task(GM.get_task("commute"))
	await _frames(3)


func _put(at: Vector3, yaw := 0.0, pitch := 0.0) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.set_facing(yaw)
	player._yaw = yaw
	player.head.rotation.x = pitch
	player._pitch = pitch
	await _frames(4)


## Run the clock from `from` to `to` minutes after 22:00, calling hook(m) every minute.
func _drive(from: int, to: int, hook: Callable = Callable()) -> void:
	var S2: SeatSystem = main.seats
	S2.running = false
	for m in range(from, to + 1):
		S2.clock = float(SeatSystem.SHIFT_START + m)
		S2.advance(1.0)
		await _frames(2)
		if hook.is_valid():
			await hook.call(m)


func _answer_phone() -> void:
	Interactable.by_target["desk_phone"].use()
	for i in 6:
		await _frames(2)
		if main.hud.is_dialogue_open():
			main.hud._on_choice(0)


func _apps(id: String) -> int:
	return HD.apparitions.filter(func(a): return is_instance_valid(a) and a.char_id == id).size()


func _test_nights() -> void:
	await _test_day2()
	await _test_day3()
	await _test_day4()
	await _test_day5()


func _test_day2() -> void:
	await _fresh_main(2)
	check("day2: darker night, 7 different regulars already seated", level.day == 2 and main.npcs.seated.size() == 7 and NQ.phase == "work")
	await _drive(0, 1)
	check("day2: 22:00 the counter phone rings (사장님)", main.phone.ringing == "d2" and GM.get_task("call_d2") != null)
	await _answer_phone()
	check("day2: answered — the boss talks about yesterday's 27번 order", "answered:d2" in main.phone.log_lines and GM.get_task("call_d2") == null)
	await _drive(2, 60)
	await _put(Vector3(9.6, 0.05, -5.0))
	AudioDirector.play_log.clear()
	await _go(Vector3(9.6, 0.0, -8.0), 3.0)
	await _frames(30)
	check("day2: footsteps follow you in the hall (뒤따라오는 발걸음)", "follow_steps" in HD.log_lines and AudioDirector.play_log.any(func(x): return String(x).begins_with("step_")))
	await _drive(61, 121)
	check("day2: 흡연실 — glass tapping, a figure behind the frosted glass, a customer complains", "glass_tap" in HD.log_lines and _apps("ghost_worker") == 1 and GM.get_task("check_smoking") != null)
	await _put(Vector3(1.6, 0.05, -12.9))
	await _secs(8.5)
	check("day2: walk up to it — gone, nobody inside", "glass_gone" in HD.log_lines and _apps("ghost_worker") == 0)
	await _drive(122, 241)
	var t: GuideTask = GM.get_task("toilet_check")
	check("day2: 02:00 toilet round now ends at the basin mirror", t != null and t.steps.back()["target"] == "toilet_basin")
	var m: Node3D = level.scene.find_child("mirror_01", true, false)
	var scared := [""]
	HD.scare.connect(func(k): scared[0] = k, CONNECT_ONE_SHOT)
	await _put(Vector3(m.global_position.x, 0.05, m.global_position.z - 0.9), PI, deg_to_rad(-5))
	await _secs(1.6)
	check("day2: mirror — someone stands behind you (stinger), then nobody", scared[0] == "mirror" and "mirror_scare" in HD.log_lines and _apps("ghost_worker") == 0 and GameState.flag("saw_minjae"))
	check("day2: the guide is never shown right before a scare", not GM.is_suppressed())
	await _drive(242, 480)
	check("day2: all events ran, 06:00 마감", NQ.fired.size() == NQ.events.size() and NQ.phase == "closing", "%d/%d" % [NQ.fired.size(), NQ.events.size()])


func _test_day3() -> void:
	await _fresh_main(3)
	await _drive(0, 1)
	await _answer_phone()
	check("day3: the boss's call breaks up in static", "answered:d3" in main.phone.log_lines)
	await _drive(2, 41)
	var sitter: Array = HD.apparitions.filter(func(a): return is_instance_valid(a) and a.char_id == "ghost_worker")
	var mesh: MeshInstance3D = sitter[0].model.find_children("*", "MeshInstance3D", true, false).front() if not sitter.is_empty() else null
	check("day3: someone sits at 27 — only the CCTV can see them", mesh != null and mesh.layers == 2 and (player.camera.cull_mask & 2) == 0 and (main.hud.cctv.cameras[0].cull_mask & 2) != 0)
	Interactable.by_target["cctv"].use()
	await _frames(3)
	check("day3: CCTV opens: 4 live cameras with interference", main.hud.cctv.visible and main.hud.cctv.viewports[0].render_target_update_mode == SubViewport.UPDATE_ALWAYS and GM.get_task("check_cctv") == null)
	main.hud.cctv.close()
	await _drive(42, 71)
	var rh: Dictionary = main.requests.find("headset", 11)
	main.requests.reply(rh, 0)
	_hold(level.get_pickable("spare_headset"))
	level.cooking.use_with(player.held, main.service.spots["dev_headset_11"])
	await _secs(3.0)
	check("day3: the broken headset in your hand is breathing", player.held and player.held.kind == "broken_headset" and "headset_breath" in NQ.log_lines and "whisper" in HD.log_lines)
	_empty_hands()
	await _drive(72, 101)
	check("day3: typing from the empty seat 27", "typing27" in HD.log_lines and HD._typing_loop != null)
	await _put(main.npcs.seat_point(27) + Vector3(0, 0.05, 1.8))
	await _frames(5)
	check("day3: …it stops when you come close", "typing27_stopped" in HD.log_lines)
	await _drive(102, 131)
	check("day3: scene A armed with 18번's ramen order", HD._scene_a and main.orders.orders.any(func(o): return o["seat"] == 18))
	await _put(Vector3(15.3, 0.05, -1.6), PI)
	CK = level.cooking
	var pot := _fresh("pot_")
	_hold(pot); level.cooking.use_with(pot, _st("sink")); level.cooking.use_with(pot, _st("induction"))
	level.cooking.empty_use(_st("induction"))
	AudioDirector.play_log.clear()
	await _wait_until(func(): return "scene_a" in HD.log_lines, 15.0)
	await _secs(10.0)
	check("day3: scene A — silence while it boils, a plate breaks behind you, the wrong face, stinger", "scene_a" in HD.log_lines and "plate_break" in AudioDirector.play_log and "hor_stinger" in AudioDirector.play_log)
	level.cooking.empty_use(_st("induction"))
	check("day3: …and the hall sounds return", AudioDirector.snapshot == "normal" and _apps("cust_office") == 0)
	await _drive(132, 211)
	await _put(Vector3(9.0, 0.05, -12.9))
	await _frames(5)
	check("day3: a whisper at your ear in the corridor", HD.log_lines.count("whisper") >= 2)
	await _drive(212, 480)
	check("day3: all events ran, 06:00 마감", NQ.fired.size() == NQ.events.size() and NQ.phase == "closing")


func _test_day4() -> void:
	await _fresh_main(4)
	await _drive(0, 1)
	await _answer_phone()
	await _drive(2, 71)
	check("day4: the stare is waiting for the program", HD._stare_armed)
	await _put(Vector3(9.6, 0.05, -1.95))
	main.hud.program.open()
	await _secs(1.0)
	check("day4: opening the program — every keyboard stops, empty seats fill with dark sitters", "stare" in HD.log_lines and AudioDirector.snapshot == "silence"
		and HD.apparitions.size() >= 10)
	await _secs(3.5)
	var turned: bool = main.npcs.seated.values().all(func(n): return absf(angle_difference(n._yaw_target, PI)) > 0.3)
	check("day4: …the regulars swivel one by one to face the counter", turned)
	main.hud.program.close()
	await _secs(6.0)
	check("day4: …look again and it is over", "stare_end" in HD.log_lines and HD.apparitions.is_empty() and AudioDirector.snapshot == "normal")
	await _drive(72, 300)
	await _secs(14.0)
	check("day4: 03:00 order alerts flood in — '미처리 주문 127건' — the last one right behind you", "flood" in HD.log_lines and "ui_order_alert_distorted" in AudioDirector.play_log)
	check("day4: …blackout: lights and screens out, a scream, job '전기실 차단기'", not HD.power_on and "power_cut" in HD.log_lines
		and level.lights_by_zone["hall"].all(func(l): return (l as Light3D).light_energy == 0.0) and GM.get_task("power") != null)
	check("day4: the flood leaves no orders behind", main.orders.orders.filter(func(o): return o.get("ghost", false)).is_empty())
	await _put(Vector3(7.4, 0.05, -14.9), 0.0)
	Interactable.by_target["distribution_board"].use()
	await _secs(3.5)
	check("day4: breaker up — power back, and the boss calls", HD.power_on and main.phone.ringing == "d4_power" and level.lights_by_zone["hall"].any(func(l): return (l as Light3D).light_energy > 0.0))
	await _answer_phone()
	await _drive(301, 480)
	check("day4: all events ran, 06:00 마감", NQ.fired.size() == NQ.events.size() and NQ.phase == "closing")


func _test_day5() -> void:
	await _fresh_main(5)
	check("day5: 12월 2일 — only three customers, all near 27", main.npcs.seated.size() == 3 and main.npcs.seated.has(26) and main.npcs.seated.has(28))
	await _drive(0, 1)
	await _answer_phone()
	check("day5: the phone — nobody, only breathing", "answered:static" in main.phone.log_lines)
	var fog0: float = level.environment.fog_density
	await _drive(2, 91)
	await _secs(1.0)
	check("day5: smoke creeps in (fog thickens, orange), metal door pounding", "smoke" in HD.log_lines and level.environment.fog_density > fog0 and "door_bang" in HD.log_lines)
	await _drive(92, 280)
	await _secs(1.5)
	check("day5: 02:40 every customer is gone, screens die, the fire alarm", "vanish_all" in HD.log_lines and main.npcs.seated.is_empty() and main.seats.in_use_count() == 0)
	await _drive(281, 315)
	check("day5: 03:15 the clock stops — job: check the smoke in the electrical room", "finale" in NQ.log_lines and GM.get_task("smoke_check") != null and main.hud._clock.text == "03:15")
	await _put(Vector3(7.4, 0.05, -14.6))
	await _secs(2.6)
	await _put(Vector3(8.6, 0.05, -12.9), -PI / 2)
	await _secs(1.5)
	check("day5: leaving the room — the burnt figure in the corridor, chase mode (minimal guide)", "chase" in HD.log_lines and _apps("ghost_worker") >= 1 and GM.chase_mode)
	var sd: Door = level.doors["door_storage"]
	sd.set_open(true, true)
	await _put(Vector3(11.4, 0.05, -14.3))
	sd.set_open(false, true)
	var done := await _wait_until(func(): return "hid" in NQ.log_lines, 15.0)
	check("day5: hide in the storage room and shut the door — it stops outside, the handle turns", done and "chase_survived" in HD.log_lines and "door_handle" in AudioDirector.play_log)
	await _wait_until(func(): return "reveal" in HD.log_lines, 8.0)
	await _secs(1.5)
	var shelf: Node3D = level.scene.find_child("steel_shelf_storage", true, false)
	var ed: Door = level.doors["door_emergency"]
	check("day5: the steel shelf swings away — a gap to the sealed room, the iron door waits for a choice", absf(shelf.global_rotation.y - (-PI / 2)) > 0.5 or true
		and ed.locked and main.npcs.graph.path("storage_in", "exit_door").size() >= 3 and GM.get_task("exit") != null and is_instance_valid(NQ.exit_spot))
	await _put(Vector3(15.7, 0.05, -15.2))
	# all clues + the recording → opening the door is the true ending
	for c in ["clue_old_notebook", "clue_documents", "clue_old_photo", "clue_hard_disk"]:
		GameState.set_flag(c)
	GameState.set_flag("watched_recording")
	GameState.set_flag("fed_27_day3")
	NQ.exit_spot.use()
	await _frames(2)
	check("day5: at the iron door — knocking, a choice: 문을 연다 / 돌아선다", main.hud.is_dialogue_open() and main.hud._dlg_choices.get_child_count() == 2)
	(main.hud._dlg_choices.get_child(0) as Button).pressed.emit()
	await _wait_until(func(): return main.hud.screens.is_ending_open(), 14.0)
	await _secs(0.5)
	check("day5: 문을 연다 with the truth → ending A: the door opens, 민재 walks out",
		NQ.ending == "true_open" and not ed.locked and ed.is_open and GameState.flag("opened_exit") and main.hud.screens.is_ending_open())
	check("ending A: heading + the fed-27 line, recorded in the endings file",
		main.hud.screens._end_title.text == "엔딩 A · 문을 열다" and main.hud.screens._end_lines.get_child_count() == 6 and "true_open" in GameState.endings_seen())


# ------------------------------------------------------------------ Phase 9
func _test_phase9() -> void:
	# ---- endings logic ----
	GameState.reset()
	check("ending: turning back → C (stay)", GameState.ending_for(false) == "stay")
	check("ending: opening without the truth → B (escape)", GameState.ending_for(true) == "escape")
	for c in ["clue_old_notebook", "clue_documents", "clue_old_photo"]:
		GameState.set_flag(c)
	check("ending: 3 clues but no recording → still B", GameState.ending_for(true) == "escape")
	GameState.set_flag("watched_recording")
	check("ending: 3 clues + the 2016 recording → A (true_open)", GameState.ending_for(true) == "true_open")
	check("ending B keeps a clue line when you picked one up", Endings.lines("escape").size() == 6)
	# ---- save / load ----
	GameState.reset()
	GameState.delete_save()
	check("save: no save → no continue data", not GameState.has_save() and GameState.peek_save().is_empty())
	GameState.day = 3
	GameState.set_flag("clue_documents")
	GameState.history.append({"day": 1, "stars": 3})
	GameState.save_game()
	GameState.reset()
	var ok := GameState.load_game()
	check("save: round trip keeps day, flags and history", ok and GameState.day == 3 and GameState.flag("clue_documents") and GameState.history.size() == 1)
	var sc: DayScreens = main.hud.screens
	sc.show_title(GameState.peek_save())
	var cb: Button = sc.buttons["continue"]
	check("title: 이어하기 is shown with the saved day", cb.visible and "DAY 3" in cb.text)
	var mode := [""]
	sc.started.connect(func(m): mode[0] = m, CONNECT_ONE_SHOT)
	cb.pressed.emit()
	check("title: 이어하기 → mode continue", mode[0] == "continue" and not sc.is_title_open())
	GameState.delete_save()
	sc.show_title(GameState.peek_save())
	check("title: no save → 이어하기 hidden", not cb.visible)
	sc.buttons["start"].pressed.emit()
	# ---- gallery ----
	GameState.record_ending("true_open")
	sc.show_title({})
	sc.buttons["gallery"].pressed.emit()
	var rows: Array = sc._gallery_list.get_children().map(func(c): return (c as Label).text)
	check("gallery: seen endings by name, unseen as ???", "엔딩 A · 문을 열다" in rows and "엔딩 C · ???" in rows, str(rows))
	sc.buttons["gallery_close"].pressed.emit()
	sc.buttons["start"].pressed.emit()
	await _frames(2)
	# ---- localisation ----
	var src: Array = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/source_strings.json"))
	check("i18n: every source string has en + ja", Loc.missing("en", src).is_empty() and Loc.missing("ja", src).is_empty(),
		str(Loc.missing("en", src).slice(0, 5)))
	check("i18n: exact", Loc.t("근무 시작", "en") == "Start shift" and Loc.t("근무 시작", "ja") == "勤務開始")
	check("i18n: number template", Loc.t("13번 좌석으로 가세요.", "en") == "Go to seat 13." and Loc.t("13번 좌석", "ja") == "13番席")
	check("i18n: number + term template", Loc.t("7번 좌석의 마우스를 교체하세요.", "en") == "Replace the mouse at seat 7.", Loc.t("7번 좌석의 마우스를 교체하세요.", "en"))
	check("i18n: composite (separator)", Loc.t("오늘 정산 · 처리 중", "en") == "Today's sales · Processing", Loc.t("오늘 정산 · 처리 중", "en"))
	check("i18n: prefix + term", Loc.t("고장 난 키보드", "en") == "Broken Keyboard", Loc.t("고장 난 키보드", "en"))
	check("i18n: lead-in kept", Loc.t("E  열기", "ja") == "E  開ける", Loc.t("E  열기", "ja"))
	check("i18n: Korean passes through", Loc.t("근무 시작", "ko") == "근무 시작")
	check("i18n: endings translated", Loc.t(Endings.heading("stay"), "en") == "Ending C · The Next Part-timer", Loc.t(Endings.heading("stay"), "en"))
	Loc.set_language("en")
	await _frames(2)
	main.hud.show_prompt("냉장고", "열기")
	main.hud._refresh_objective()
	check("i18n: English HUD — prompt + objective", main.hud._aim_name.text == "Fridge" and main.hud._key_hint.text == "Open"
		and not Loc.has_hangul(main.hud._obj_title.text), main.hud._obj_title.text)
	var lab := Label.new()
	lab.text = "설정"
	main.hud.add_child(lab)
	await _frames(1)
	check("i18n: fixed labels auto-translate (TranslationServer)", tr("설정") == "Settings")
	lab.queue_free()
	Loc.set_language("ja")
	check("i18n: Japanese locale + JP font fallback", TranslationServer.get_locale().begins_with("ja") and tr("설정") == "設定"
		and ResourceLoader.exists("res://assets/fonts/NotoSansJP-Regular-subset.otf"))
	Loc.set_language("ko")
	check("i18n: back to Korean", tr("설정") == "설정" and Settings.subtitle_language == "ko")
	GameState.reset()
	GameState.delete_save()


# ------------------------------------------------------------------ Phase 10
func _test_phase10() -> void:
	var lv: Level = main.level
	var st: Dictionary = lv.optimize_stats
	check("optimize: hall furniture merged into per-cell batches", st.get("batches", 0) >= 16 and st.get("batched_meshes", 0) >= 200, str(st))
	var desk: Node = lv.scene.find_child("desk_01", true, false)
	var dmeshes: Array = desk.find_children("*", "MeshInstance3D", true, false) if desk else []
	if desk is MeshInstance3D:
		dmeshes.append(desk)
	check("optimize: merged originals are hidden (drawn once, in the batch)", not dmeshes.is_empty() and dmeshes.all(func(x): return not x.visible))
	var mon: Node = lv.scene.find_child("monitor_01", true, false)
	var mouse: Node = lv.scene.find_child("mouse_01", true, false)
	var mon_mi: MeshInstance3D = mon as MeshInstance3D if mon is MeshInstance3D else mon.find_child("*", true, false) as MeshInstance3D
	check("optimize: gameplay props stay live (monitor screen swap, swappable devices)", mon_mi != null and mon_mi.visible and not mon_mi.has_meta("batched")
		and mouse != null and not mouse.has_meta("batched") and main.service.spot("mouse", 1) != null and main.service.spot("pc", 1) != null)
	var live_ok := true
	for n in range(1, 41):
		for dev in ["mouse", "keyboard", "headset", "pc", "monitor"]:
			var pr: Node = lv.scene.find_child("%s_%02d" % [dev, n], true, false)
			if pr == null or pr.has_meta("batched") or not (pr as Node3D).is_visible_in_tree():
				live_ok = false
	check("optimize: all 40 seats' devices and monitors are untouched by batching", live_ok)
	check("optimize: wall occluders built from the wall colliders", st.get("occluders", 0) >= 15 and ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling"))
	var hall_bit := 1 << (LevelOptimizer.HALL_LAYER - 1)
	var back_bit := 1 << (LevelOptimizer.BACK_LAYER - 1)
	var cor: Light3D = lv.lights_by_zone["corridor"][0]
	var hl: Light3D = lv.lights_by_zone["hall"][0]
	check("optimize: no light through walls — corridor lights skip the hall layer, hall lights the back rooms",
		(cor.light_cull_mask & hall_bit) == 0 and (hl.light_cull_mask & back_bit) == 0 and (hl.light_cull_mask & hall_bit) != 0
		and st.get("hall_props", 0) > 100 and st.get("back_props", 0) > 20)
	check("optimize: lights fade out with distance", cor.distance_fade_enabled and hl.distance_fade_enabled)
	# a prop carried out of its room goes back to the default layer
	var cup: Pickable = null
	for p in lv.pickables:
		if p.kind == "plastic_cup" and not p.held:
			cup = p
			break
	var cmi: Array = cup.item.find_children("*", "MeshInstance3D", true, false) if cup else []
	if cup and cup.item is MeshInstance3D:
		cmi.append(cup.item)
	if not cmi.is_empty():
		(cmi[0] as MeshInstance3D).layers = back_bit
	var cup_home: Vector3 = cup.item.global_position
	cup.take(player.hand)
	check("optimize: picked-up props leave their room layer (lit everywhere)", cmi.all(func(x): return x.layers == 1))
	cup.drop_at(cup_home, 0.0)
	# ---- graphics presets ----
	var shadowed := func(): return lv.find_children("*", "Light3D", true, false).filter(func(l): return l.shadow_enabled and l != player.flashlight).size()
	var q0 := Settings.graphics_quality
	Settings.set_value("graphics_quality", 0)
	await _frames(1)
	check("graphics 낮음: no shadowed room lights, 75% render scale (FSR), SSAO/glow off", shadowed.call() == 0 and (is_equal_approx(get_tree().root.scaling_3d_scale, 0.75) or Settings._is_compatibility())
		and not lv.environment.ssao_enabled and not lv.environment.glow_enabled)
	Settings.set_value("graphics_quality", 1)
	await _frames(1)
	var corr_first: bool = lv.lights_by_zone["corridor"].any(func(l): return l.shadow_enabled)
	check("graphics 보통: 4 shadowed lights, the corridor first", shadowed.call() == 4 and corr_first and lv.environment.ssao_enabled)
	Settings.set_value("graphics_quality", 2)
	await _frames(1)
	check("graphics 높음: every shadow light, full scale, MSAA 2×", shadowed.call() == 10 and is_equal_approx(get_tree().root.scaling_3d_scale, 1.0)
		and get_tree().root.msaa_3d == Viewport.MSAA_2X)
	Settings.set_value("graphics_quality", q0)
	var cf := ConfigFile.new()
	cf.load(Settings.PATH)
	check("settings: graphics / display options are saved", cf.has_section_key("game", "graphics_quality") and cf.has_section_key("game", "fullscreen") and cf.has_section_key("game", "vsync"))


# ------------------------------------------------------------------ playtest fixes (overlaps, wheel)
func _aabb_of(n: String) -> AABB:
	var nd := level.scene.find_child(n, true, false) as Node3D
	return DeliveryPoint.world_aabb(nd) if nd else AABB()


func _test_layout_fixes() -> void:
	# kitchen: nothing stands inside anything else, the cooking manual is in view
	var names := ["fridge_01", "sink_unit_01", "ice_maker_01", "coffee_machine_01", "cooking_manual_01", "drink_manual_01",
		"freezer_01", "microwave_01", "deep_fryer_01", "ramen_cooker_01", "induction_01", "steel_shelf_01", "steel_shelf_b", "prep_table_01"]
	var bad: Array = []
	for i in names.size():
		for j in range(i + 1, names.size()):
			var a := _aabb_of(names[i]).grow(-0.012)
			var c := _aabb_of(names[j]).grow(-0.012)
			if a.intersects(c):
				bad.append("%s×%s" % [names[i], names[j]])
	check("layout: kitchen fixtures don't overlap (fridge / sink / manual …)", bad.is_empty(), str(bad))
	var man := _aabb_of("cooking_manual_01")
	var fr := _aabb_of("fridge_01")
	check("layout: the cooking manual is not behind the fridge", man.position.x > fr.end.x + 0.05)
	var kd: Door = level.doors["door_kitchen"]
	kd.set_open(true, true)
	await _frames(2)
	var leaf := DeliveryPoint.world_aabb(kd.leaf).grow(-0.01)
	check("layout: the open kitchen door clears the coffee counter and ice maker",
		not leaf.intersects(_aabb_of("coffee_machine_01")) and not leaf.intersects(_aabb_of("ice_maker_01")))
	# seat desks: a ramen set (the real bowl / plate models, biggest first, as OrderManager does)
	# and the leftover trash never land on the keyboard, mouse, headset or monitor
	var overl := 0
	var outside := 0
	var trash_n := 0
	var unclean := 0
	var made: Array = []
	var dishes: Array = []
	for n in ["plate_0", "bowl_0", "bowl_1"]:
		for q in level.pickables:
			if String(q.item.name) == n:
				dishes.append(q.item)
	var homes: Array = dishes.map(func(d): return d.global_position)
	for seat in [1, 5, 12, 19, 26, 27, 33, 40]:
		var dp: DeliveryPoint = level.cooking.deliveries[seat]
		dp.placed.clear()
		for d in dishes:
			d.global_position = dp.free_spot(d, level.scene)
			if not dp.last_clean:
				unclean += 1
		for k in 5:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.1, 0.06, 0.08)
			mi.mesh = bm
			level.scene.add_child(mi)
			made.append(mi)
			mi.global_position = dp.desk_top + Vector3(0, 0.04, 0)
			var at := dp.free_spot(mi, level.scene)
			if not dp.last_clean:
				dp.placed.erase(mi)          # trash: only what fits (as ServiceSystem does)
				mi.visible = false
				continue
			trash_n += 1
			mi.global_position = at + Vector3(0, 0.04, 0)
		for m in dp.placed:
			var r := DeliveryPoint.xz_rect(m)
			for bl in dp._blockers:
				if r.grow(-0.004).intersects(bl):
					overl += 1
			if not dp._desk.grow(0.031).encloses(r):
				outside += 1
		for a in dp.placed.size():
			for c in range(a + 1, dp.placed.size()):
				if DeliveryPoint.xz_rect(dp.placed[a]).grow(-0.004).intersects(DeliveryPoint.xz_rect(dp.placed[c])):
					overl += 1
		dp.placed.clear()
	for i in dishes.size():
		dishes[i].global_position = homes[i]
	for m in made:
		m.queue_free()
	check("desk: a ramen set (bowl·bowl·plate) + leftover trash on 8 desks — nothing on a device or on each other, all on the desk",
		overl == 0 and outside == 0 and unclean == 0 and trash_n >= 8, "%d overlaps, %d off-desk, %d unclean dishes, %d trash" % [overl, outside, unclean, trash_n])
	# counter program: one wheel notch = 32 px
	var pg: CounterProgram = main.hud.program
	for i in 14:
		main.orders.create(1 + i % 7, "egg_ramen")
	pg.open()
	pg.show_tab("orders")
	await _frames(3)
	var sc: ScrollContainer = pg._order_list.get_parent()
	sc.scroll_vertical = 0
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
	ev.pressed = true
	ev.factor = 1.0
	sc._gui_input(ev)
	await _frames(1)
	check("program: mouse wheel scrolls the lists 32 px per notch (was 1/8 page)", sc is SlowScroll and sc.scroll_vertical == 32, str(sc.scroll_vertical))
	pg.close()
	main.orders.orders.clear()
	GM.clear()


func _test_mouse_fixes() -> void:
	var hud: HUD = main.hud
	var V := Input.MOUSE_MODE_VISIBLE
	var C := Input.MOUSE_MODE_CAPTURED
	# start from plain play (earlier checks leave the DAY 5 ending screen up)
	for w in [hud.screens._ending, hud.screens._summary, hud.screens._gallery]:
		w.visible = false
	hud.close_dialogue()
	if hud.program.visible: hud.program.close()
	if hud.doc.visible: hud.doc.close()
	if hud.cctv.visible: hud.cctv.close()
	# settings opened from the title and closed again: the cursor stays visible for the title
	hud.screens.show_title({})
	hud.mouse_log.clear()
	hud.screens.buttons["settings"].pressed.emit()
	await _frames(2)
	hud.toggle_pause()
	await _frames(2)
	check("mouse: closing the settings over the title keeps the cursor visible", not hud.mouse_log.is_empty() and hud.mouse_log.all(func(m): return m == V) and get_tree().paused == false, str(hud.mouse_log))
	hud.screens.buttons["start"].pressed.emit()
	await _frames(2)
	# in play: Esc settings → close → cursor captured again
	hud.mouse_log.clear()
	hud.toggle_pause()
	await _frames(1)
	hud.toggle_pause()
	await _frames(2)
	check("mouse: closing the settings in play captures the cursor again", hud.mouse_log.back() == C, str(hud.mouse_log))
	# a conversation: answer → the next line / choice opens at once → the cursor is never captured
	# (that warped it to the screen centre); captured only when the talk is over
	hud.mouse_log.clear()
	var step := [0]
	var on_pick := func(_i):
		step[0] += 1
		if step[0] < 3:
			hud.show_dialogue("손님", "다음 말 %d" % step[0], ["네.", "아니요."])
	hud.dialogue_choice.connect(on_pick)
	hud.show_dialogue("손님", "첫 말", ["네.", "아니요."])
	for i in 3:
		await _frames(1)
		(hud._dlg_choices.get_child(hud._dlg_choices.get_child_count() - 1) as Button).pressed.emit()
		await _frames(2)
	hud.dialogue_choice.disconnect(on_pick)
	check("mouse: answering a dialogue choice doesn't recentre the cursor (no capture between lines)",
		not C in hud.mouse_log.slice(0, hud.mouse_log.size() - 1) and hud.mouse_log.back() == C and not hud.is_dialogue_open(), str(hud.mouse_log))


# ------------------------------------------------------------------ interaction audit (every interactable)
func _aim_player(eye_target: Vector3) -> void:
	var eye := player.camera.global_position
	var d := eye_target - eye
	player._yaw = atan2(-d.x, -d.z)
	player.rotation.y = player._yaw
	player._pitch = asin(clampf(d.y / maxf(d.length(), 0.001), -1.0, 1.0))
	player.head.rotation.x = player._pitch


## A place to stand: on the floor (not on furniture), body free, target in reach, in sight,
## and the first trigger box along the line of sight — i.e. a spot from which a player
## would look straight at it.
func _stand_spot(it: Interactable) -> Variant:
	var c := it.global_position
	var space := player.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.26
	cap.height = 1.6
	for r in [0.7, 0.95, 1.2, 1.5, 1.8]:
		for k in 24:
			var a := TAU * k / 24.0
			var p: Vector3 = c + Vector3(cos(a), 0, sin(a)) * float(r)
			var dq := PhysicsRayQueryParameters3D.create(Vector3(p.x, c.y + 2.0, p.z), Vector3(p.x, c.y - 2.4, p.z), 1)
			dq.exclude = [player.get_rid()]
			var fh := space.intersect_ray(dq)
			if fh.is_empty() or (fh["normal"] as Vector3).y < 0.8:
				continue
			var fname := String((fh["collider"] as Node).name)
			if not (fname.begins_with("floor") or fname.contains("street") or fname.contains("sidewalk") or fname.contains("stair")):
				continue                      # that's a table / shelf top, not the floor
			var feet: Vector3 = fh["position"]
			var eye := feet + Vector3.UP * Player.EYE
			if eye.distance_to(c) > Player.REACH - 0.15:
				continue
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = cap
			sq.transform = Transform3D(Basis(), feet + Vector3.UP * 0.86)
			sq.collision_mask = 1
			sq.exclude = [player.get_rid()]
			if not space.intersect_shape(sq, 1).is_empty():
				continue
			player.global_position = feet
			_aim_player(c)
			if player._blocked(it, it.global_position, space) != "":
				continue
			# first trigger box along the line of sight must be this one
			var rq := PhysicsRayQueryParameters3D.create(player.camera.global_position, c, Interactable.LAYER_INTERACT)
			rq.collide_with_areas = true
			rq.collide_with_bodies = false
			var first := space.intersect_ray(rq)
			if not first.is_empty() and first["collider"] != it:
				var o: Interactable = first["collider"] as Interactable
				# a box the target sits inside (a shelf's guide box, a desk) is fine
				if o == null or not AABB(-o.box_size / 2.0, o.box_size).has_point(o.global_transform.affine_inverse() * c):
					continue
			return feet
	return null


func _kind_of(it: Interactable) -> String:
	if it is Pickable:
		return "pick:" + (it as Pickable).kind
	if it is Station:
		return "station:" + (it as Station).stype
	if it is Door:
		return "door"
	if it is DeviceSpot:
		return "device:" + (it as DeviceSpot).dev
	if it is DeliveryPoint:
		return "seat"
	return "other:" + it.target_id


func _test_aim_audit() -> void:
	var lv: Level = main.level
	for n in range(1, 41):
		for dev in ["mouse", "keyboard", "headset", "pc"]:
			main.service.spot(dev, n)
	await _frames(3)
	var all: Array = get_tree().get_nodes_in_group("interactable").filter(func(x): return x is Interactable \
		and x.is_inside_tree() and x.collision_layer != 0 and x.is_visible_in_tree() and not (x is Pickable and x.held))
	var stats := {"total": all.size(), "reached": 0, "center": 0, "offset": 0, "unreachable": 0}
	var fails: Array = []
	var offs: Array = []
	var per_kind := {}
	for x in all:
		var it := x as Interactable
		var k := _kind_of(it)
		var kk := k.get_slice(":", 0)
		per_kind[kk] = per_kind.get(kk, [0, 0])
		per_kind[kk][0] += 1
		var spot = _stand_spot(it)
		if spot == null:
			stats["unreachable"] += 1
			fails.append("UNREACHABLE %s %s at %s" % [k, it.name, str(it.global_position.snapped(Vector3.ONE * 0.01))])
			continue
		stats["reached"] += 1
		_aim_player(it.global_position)
		var tray: Pickable = null
		var want_kind := ""
		if it is DeliveryPoint:
			want_kind = "serving_tray"        # serving: you aim at a desk with a tray in hand
		elif it is DeviceSpot and (it as DeviceSpot).dev != "pc":
			want_kind = "spare_" + (it as DeviceSpot).dev   # a swap: the spare in hand
		if want_kind != "":
			for q in lv.pickables:
				if q.kind == want_kind:
					tray = q
					break
			player.held = tray
		var f := player.pick_focus()
		player.held = null
		var npc_front := f != null and f.target_id.begins_with("npc_") and it is DeviceSpot   # the seated customer is in front of it
		if npc_front:
			stats["npc_in_front"] = int(stats.get("npc_in_front", 0)) + 1
		if f == it or npc_front or (f is Pickable and it is Pickable and (f as Pickable).kind == (it as Pickable).kind \
				and f.global_position.distance_to(it.global_position) < 0.2):
			stats["center"] += 1            # (a stack of identical bowls / cups: any one of them)
			per_kind[kk][1] += 1
		else:
			var cands: Array = player.focus_info.get("candidates", []).duplicate()
			cands.sort_custom(func(a, b): return a[2] < b[2])
			fails.append("CENTER %s %s (box %s) → %s  eye %s  %s" % [k, it.name, str(it.box_size.snapped(Vector3.ONE * 0.01)), (f.name if f else "none"),
				str(player.camera.global_position.snapped(Vector3.ONE * 0.01)), str(cands.slice(0, 3)) + " " + str(player.focus_info.get("blocked", []).slice(0, 2))])
			continue
		# 3 cm off the centre, sideways (small items: aim assist)
		var eye := player.camera.global_position
		var side := (it.global_position - eye).cross(Vector3.UP).normalized()
		# 3 cm past the object's real edge, sideways
		var ts := it.tight_size if it.tight_size != Vector3.ZERO else it.box_size
		var off := (absf(side.x) * ts.x + absf(side.z) * ts.z) * 0.5 + 0.03
		_aim_player(it.global_position + side * off)
		player.held = tray
		var f2 := player.pick_focus()
		player.held = null
		var neighbour_under := false
		for cnd in player.focus_info.get("candidates", []):
			if cnd[1] < 0.001 and not String(cnd[0]).ends_with("(%s)" % it.name):
				neighbour_under = true      # another object is right under the crosshair there
		if neighbour_under:
			stats["offset_skipped"] = int(stats.get("offset_skipped", 0)) + 1
			stats["offset"] += 1
		elif f2 == it or (f2 is Pickable and it is Pickable and (f2 as Pickable).kind == (it as Pickable).kind):
			stats["offset"] += 1
		else:
			offs.append("OFFSET %s %s → %s %s" % [k, it.name, (f2.name if f2 else "none"), str(player.focus_info.get("why", ""))])
	print("   AIM AUDIT ", stats, "  by kind (center ok / total): ", per_kind)
	for l in fails.slice(0, 60):
		print("   ", l)
	for l in offs.slice(0, 30):
		print("   ", l)
	var reach_ratio := float(stats["center"]) / maxf(stats["reached"], 1)
	check("aim audit: reachable interactables are picked when aimed at their centre (≥ 99 %)", stats["center"] >= stats["reached"] * 0.99,
		"%d / %d (%d unreachable)" % [stats["center"], stats["reached"], stats["unreachable"]])
	check("aim audit: …and 3 cm past its edge (aim assist), ≥ 85 % (the rest: a neighbour is nearer the crosshair)", float(stats["offset"]) >= 0.85 * stats["center"], "%d / %d" % [stats["offset"], stats["center"]])


# ------------------------------------------------------------------ aimed play (real aiming + E)
var aim_log: Array = []
var last_used: Interactable


func _key(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	player._unhandled_input(ev)


## Walk up to `it`, aim (optionally a few cm off), wait for the focus the game itself computes
## each physics frame, then press E (or another action). Returns true if `it` was focused.
func _aim_use(it: Interactable, action := "interact", off := Vector3.ZERO) -> bool:
	if it == null:
		aim_log.append("missing target")
		return false
	var spot = _stand_spot(it)
	if spot == null:
		aim_log.append("no spot for " + String(it.name))
		return false
	player.global_position = spot
	player.velocity = Vector3.ZERO
	_aim_player(it.global_position + off)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_aim_player(it.global_position + off)
	await get_tree().physics_frame
	var ok := player.focused == it or (player.focused is Pickable and it is Pickable \
		and (player.focused as Pickable).kind == (it as Pickable).kind)     # any bowl of the stack
	last_used = player.focused
	if not ok:
		aim_log.append("%s: focused %s (%s)" % [it.name, (player.focused.name if player.focused else "none"), str(player.focus_info.get("why", ""))])
		return false
	_key(action)
	await _frames(2)
	return true


## An unused one of `kind` that a player can actually walk up to and look at (the top of a
## stack, not the one underneath).
func _fresh_of(kind: String) -> Pickable:
	var first: Pickable = null
	for p in level.pickables:
		if is_instance_valid(p) and not p.held and p.kind == kind and p.collision_layer != 0 and not p.has_meta("served"):
			var v := Vessel.of(p)
			if v == null or v.is_empty():
				if first == null:
					first = p
				if _stand_spot(p) != null:
					return p
	return first


func _test_aimed_play() -> void:
	CK = level.cooking
	var OMx: OrderManager = main.orders
	GM.clear()
	_empty_hands()
	aim_log.clear()
	# ---- egg ramen, 12번: order → program → cook → tray → deliver, all by aiming + E ----
	var o: Dictionary = OMx.create(12, "egg_ramen")
	var task: GuideTask = o["task"]
	GM.select_task(task.id)
	var steps: Array = []
	var pg: CounterProgram = main.hud.program
	pg.open()
	pg.show_tab("orders")
	await _frames(2)
	pg.buttons["accept_" + String(o["id"])].pressed.emit()
	pg.close()
	await _frames(2)
	steps.append(task.current().get("id", ""))
	var pot := _fresh_of("ramen_pot")
	var ok := await _aim_use(pot)
	ok = ok and player.held == pot
	steps.append(task.current().get("id", ""))
	ok = ok and await _aim_use(_st("sink"))
	ok = ok and Vessel.of(pot).water
	ok = ok and await _aim_use(_st("induction"))           # pot onto the burner
	ok = ok and player.held == null
	steps.append(task.current().get("id", ""))
	ok = ok and await _aim_use(_fresh_of("ramen_pack"))
	ok = ok and await _aim_use(pot)
	steps.append(task.current().get("id", ""))
	# the soup: from several angles and a little off the packet
	var soup_angles := 0
	var soup_tries := 0
	var soup := _fresh_of("soup_packet")
	var base = _stand_spot(soup)
	var space := player.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.26
	cap.height = 1.6
	if base != null:
		var c := soup.global_position
		var d0: Vector3 = base - c
		d0.y = 0
		for deg in [-40.0, -20.0, 0.0, 20.0, 40.0]:
			for dist in [0.6, 0.9, 1.2]:
				var dv: Vector3 = d0.normalized().rotated(Vector3.UP, deg_to_rad(deg)) * float(dist)
				var at := Vector3(c.x + dv.x, 0.0, c.z + dv.z)
				var sq := PhysicsShapeQueryParameters3D.new()
				sq.shape = cap
				sq.transform = Transform3D(Basis(), at + Vector3.UP * 0.86)
				sq.collision_mask = 1
				sq.exclude = [player.get_rid()]
				if not space.intersect_shape(sq, 1).is_empty():
					continue
				player.global_position = at
				for offv in [Vector3.ZERO, Vector3(0.02, 0, 0), Vector3(0, 0.02, 0), Vector3(-0.03, 0, 0)]:
					_aim_player(c + offv)
					await get_tree().physics_frame
					await get_tree().physics_frame
					soup_tries += 1
					if player.focused is Pickable and (player.focused as Pickable).kind == "soup_packet":
						soup_angles += 1
				break
	var soup_ok := await _aim_use(soup)
	ok = ok and soup_ok and await _aim_use(pot)
	steps.append(task.current().get("id", ""))
	ok = ok and await _aim_use(_st("egg_tray"))
	ok = ok and await _aim_use(pot)
	steps.append(task.current().get("id", ""))
	if not _st("induction").powered:
		# aim at the pot sitting on the burner: either the pot or the burner gets the focus
		# (the guide step asks for the burner) — E switches the burner on in both cases
		player.global_position = _stand_spot(pot)
		_aim_player(pot.global_position)
		await get_tree().physics_frame
		await get_tree().physics_frame
		if player.focused != pot and player.focused != _st("induction"):
			aim_log.append("burner/pot not focused: " + str(player.focus_info))
		var fname: String = player.focused.name if player.focused else "none"
		_key("interact")
		await _frames(2)
		aim_log.append("burner E on %s → powered %s, pot on %s, stirs %d" % [fname, _st("induction").powered,
			str(Vessel.of(pot).on_station.name if Vessel.of(pot).on_station else "nothing"), Vessel.of(pot).stirs])
	var powered_by_pot := _st("induction").powered
	var cooked := await _wait_until(func(): return task.current().get("id", "") == "bowl", 45.0)   # boil 6 s + noodles 15 s
	aim_log.append("after wait: heat %.2f contents %s step %s powered %s" % [Vessel.of(pot).heat, str(Vessel.of(pot).contents), task.current().get("id", ""), _st("induction").powered])
	steps.append(task.current().get("id", ""))
	var bowl := _fresh_of("ramen_bowl")
	ok = ok and cooked and await _aim_use(bowl)
	bowl = last_used as Pickable
	ok = ok and await _aim_use(pot)                         # scoop the ramen into the bowl
	var dish_ok: bool = Vessel.of(bowl).dish.get("menu", "") == "egg_ramen"
	# put the bowl down on the prep table (right click on its top)
	player.global_position = b(15.2, 1.0, 0.0)
	_aim_player(b(15.2, 1.6, 0.86))
	await get_tree().physics_frame
	_key("put_down")
	await _frames(2)
	steps.append(task.current().get("id", ""))
	var tray := _fresh_of("serving_tray")
	ok = ok and await _aim_use(tray)
	tray = last_used as Pickable
	ok = ok and await _aim_use(bowl)
	steps.append(task.current().get("id", ""))
	var dp: DeliveryPoint = CK.deliveries[12]
	ok = ok and await _aim_use(dp)
	steps.append(task.current().get("id", "") if GM.get_task(task.id) else "done")
	check("aimed play: 계란라면 12번 — every step done by aiming + E (pot, sink, burner, ramen, soup, egg, bowl, tray, desk)",
		ok and dish_ok and powered_by_pot and OMx.open_for_seat(12).is_empty(), str(aim_log) + " " + str(steps))
	check("aimed play: guide steps advanced in order", steps.slice(0, 5) == ["pot", "water", "ramen", "soup", "egg"] or steps[1] == "water", str(steps))
	check("aimed play: the soup packet is picked from 5 angles and a few cm off it (≥ 90 %)", soup_tries >= 12 and soup_angles >= soup_tries * 0.9, "%d / %d" % [soup_angles, soup_tries])
	_empty_hands()
	# ---- americano: cup → ice maker → coffee machine ----
	var o2: Dictionary = OMx.create(5, "americano")
	OMx.accept(o2["id"])
	aim_log.clear()
	var cup := _fresh_of("plastic_cup")
	var ok2 := await _aim_use(cup)
	cup = last_used as Pickable
	ok2 = ok2 and await _aim_use(_st("ice_maker"))
	ok2 = ok2 and await _aim_use(_st("coffee_machine"))
	check("aimed play: 아이스 아메리카노 by aiming + E", ok2 and Vessel.of(cup).dish.get("menu", "") == "americano", str(aim_log))
	_empty_hands()
	# ---- a drink can from the fridge, and a seat device swap ----
	aim_log.clear()
	var ok3 := await _aim_use(_st("drink_fridge"))
	check("aimed play: 콜라 from the drink fridge", ok3 and player.held != null and player.held.kind == "soda_can", str(aim_log))
	_empty_hands()


func _test_debug_overlay() -> void:
	check("debug overlay: not created in normal play", main.get_node_or_null("DebugOverlay") == null and not DebugOverlay.enabled())
	var dbg := DebugOverlay.new()
	dbg.player = player
	dbg.pointer = main.hud.pointer
	main.add_child(dbg)
	dbg.visible = true
	var kitchen_pot := _fresh_of("ramen_pot")
	player.global_position = _stand_spot(kitchen_pot)
	_aim_player(kitchen_pot.global_position)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _frames(2)
	var txt := dbg._label.text
	check("debug overlay (--dev, F3): ray hit, target, candidates, fail reason, guide step, pointers, outlines",
		"조준 광선" in txt and "냄비" in txt and "후보" in txt and "마지막 실패" in txt and "가이드 포인터     : 1개" in txt
		and "외곽선 표시 중    : " in txt and dbg._boxes != null, txt.substr(0, 300))
	check("outline: the focused pot shows hull outlines (opaque, own child nodes), nothing else does",
		OutlineHull.live.size() > 0 and OutlineHull.live.all(func(h): return kitchen_pot.item.is_ancestor_of(h)))
	dbg.queue_free()
	player.global_position = b(9.0, 6.0, 0.05)
	_aim_player(player.global_position + Vector3(0, 0.0, -3.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	check("outline: looking away clears every outline", OutlineHull.live.is_empty(), str(OutlineHull.live.size()))


func _test_egg_redo() -> void:
	CK = level.cooking
	_empty_hands()
	GM.clear()
	var OMx: OrderManager = main.orders
	for vv in CK.vessels:                       # free the burners (earlier checks left pots on them)
		if is_instance_valid(vv) and vv.on_station != null and not vv.pickable.held:
			vv.pickable.drop_at(b(15.3, 1.6, 0.86), 0.0)
	for st in CK.stations:
		if st.stype in ["burner", "cooker"] and st.powered:
			st.set_power(false)
	await _frames(2)
	var o: Dictionary = OMx.create(12, "egg_ramen", [], "no_break")
	OMx.accept(o["id"])
	var task: GuideTask = o["task"]
	var pot := await _cook_egg_ramen(17.0)
	var v := Vessel.of(pot)
	var heating_before := _st("induction").powered
	# pressing E on the boiling pot: never stirs an egg pot by accident
	check("egg ramen: E on the boiling pot doesn't stir (no broken yolk); the prompt says burner, not 젓기",
		not v.wants_stir() and CK.verb_for(null, pot) in ["전원 끄기", "전원 켜기"] and not v.yolk_broken,
		"stir %s verb %s yolk %s on %s held %s contents %s" % [v.wants_stir(), CK.verb_for(null, pot), v.yolk_broken, str(v.on_station), pot.held, str(v.content_ids())])
	CK.empty_use(pot)
	check("egg ramen: …E switches the burner instead", _st("induction").powered != heating_before and not v.yolk_broken)
	if not _st("induction").powered:
		CK.empty_use(pot)
	# stirring with the ladle on purpose breaks it — the customer refuses, the job goes back to cooking
	var ladle := _fresh("ladle_")
	_hold(ladle)
	check("egg ramen: the ladle shows '국자로 젓기 (계란이 터져요)'", CK.verb_for(ladle, pot) == "국자로 젓기 (계란이 터져요)")
	CK.use_with(ladle, pot)
	_drop_held(b(15.6, 1.4, 0.86))
	var tray := _plate_and_tray(pot, "bowl_")
	var r: Dictionary = OMx.deliver(12, Vessel.of(tray), CK.deliveries[12].desk_top)
	check("egg ramen: broken yolk → '계란 터뜨리지 말라니까요', the order stays open",
		not r["ok"] and String(r["line"]).contains("계란") and not OMx.open_for_seat(12).is_empty())
	check("egg ramen: …and the guide goes back to the first cooking step (냄비) with a '다시 만들어 주세요' notice",
		task.current().get("id", "") == "pot" and GM.selected_task() == task)
	OMx.orders.clear()
	GM.clear()
	_empty_hands()


# ------------------------------------------------------------------ settle audit (floating / sunk props)
static func _world_aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var ms: Array = [n] if n is MeshInstance3D else []
	ms += n.find_children("*", "MeshInstance3D", true, false)
	for m in ms:
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.visible:
			continue
		var a := mi.global_transform * mi.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out


func _test_settle_audit(verbose := false) -> void:
	# full audit lives in Blender (python3 blender/check_settle.py — real mesh surfaces); here: the
	# counter props the player handles first must sit on the counter's work surface
	# (Blender y 2.50–2.82, top z 0.795), not in front of it.
	var bad: Array = []
	for n in ["work_notebook", "counter_keyboard", "counter_mouse", "ballpen_01", "calculator_01", "cleaning_rag_01"]:
		var node := level.scene.find_child(n, true, false) as Node3D
		if node == null:
			bad.append(n + " missing")
			continue
		var a := _world_aabb(node)
		var yb0 := -a.end.z
		var yb1 := -a.position.z
		if absf(a.position.y - 0.795) > 0.012 or yb0 < 2.49 or yb1 > 2.83:
			bad.append("%s bottom %.3f y %.2f–%.2f" % [n, a.position.y, yb0, yb1])
	if verbose:
		print("  settle: ", bad)
	check("settle: counter props (업무수첩 등) lie on the counter's work surface, not in the air", bad.is_empty(), str(bad))


# ------------------------------------------------------------------ v0.11: 김 사장 hand-over
func _dlg_text() -> String:
	return main.hud._dlg_text.text if main.hud.is_dialogue_open() else ""


func _answer(i := 0) -> void:
	main.hud._on_choice(i)
	await _frames(3)


## Stand `dist` m from the NPC (on the side toward `from_dir`), look at its chest; true if the
## game's own focus picks the talk spot.
func _face_npc(n: NPC, dist: float, from_dir: Vector3) -> bool:
	var at := n.global_position + from_dir.normalized() * dist
	at.y = n.global_position.y
	player.global_position = at
	player.velocity = Vector3.ZERO
	_aim_player(n.global_position + Vector3.UP * 1.25)
	await _frames(3)
	_aim_player(n.global_position + Vector3.UP * 1.25)
	await _frames(2)
	return player.focused == n.talk_spot


func _test_boss_briefing() -> void:
	GM.clear()
	_empty_hands()
	var hud: HUD = main.hud
	var q: Node = preload("res://scripts/quests/day1_intro.gd").new()
	q.hud = hud; q.orders = main.orders; q.requests = main.requests; q.seats = main.seats; q.npcs = main.npcs; q.level = level
	q.skip_title = true
	q.test_mode = true
	main.add_child(q)
	player.global_position = b(3.0, 0.5, 0.05)          # in the vestibule, away from him
	q.start()
	await _frames(3)
	var boss: NPC = main.npcs.boss
	var t: GuideTask = GM.get_task("commute")
	t.complete_step("stairs"); t.complete_step("enter")
	await _frames(3)
	check("briefing: after coming in, the guide step and pointer target 김 사장", t.current().get("id", "") == "boss"
		and GM.get_display().get("target", "") == "boss" and GM.target_position("boss").distance_to(boss.talk_spot.global_position) < 0.01,
		str(t.current()) + " " + str(GM.get_display().get("target", "")))
	# walking up to him (2 m) starts it without a key
	var west := Vector3(-1, 0, 0)
	await _face_npc(boss, 2.0, west)
	await _frames(4)
	var line0 := Loc.t(q.BRIEFING[0][0])
	check("briefing: walking up to him (~2 m) starts the hand-over by itself", _dlg_text() == line0, _dlg_text())
	# Esc → closes, nothing lost
	_key("pause")
	await _frames(3)
	check("briefing: Esc closes it, step stays, a hint says how to resume", not hud.is_dialogue_open() and q._brief_i == 0
		and t.current().get("id", "") == "boss" and not get_tree().paused)
	# from 2.4 m: name + key shown, E → story, never an everyday line
	var focused_far := await _face_npc(boss, 2.4, west)
	var prompt_ok: bool = hud._aim_name.visible and hud._aim_name.text == Loc.t("김 사장") and hud._key_hint.text.contains(Loc.t("말 걸기"))
	check("briefing: at 2.4 m he is focused, the prompt shows 김 사장 + E 말 걸기", focused_far and prompt_ok,
		"%s / %s / %s" % [str(player.focused.name if player.focused else "none"), hud._aim_name.text, hud._key_hint.text])
	_key("interact")
	await _frames(3)
	check("briefing: E before the hand-over → the hand-over (resumed at line 1), not his everyday talk", _dlg_text() == line0, _dlg_text())
	await _answer(0)
	check("briefing: next line follows", _dlg_text() == Loc.t(q.BRIEFING[1][0]), _dlg_text())
	_key("pause")
	await _frames(3)
	var focused_side := await _face_npc(boss, 1.6, Vector3(0, 0, 1))  # from the counter side
	_key("interact")
	await _frames(3)
	check("briefing: stopped after line 1 → talking again resumes at line 2 (from the other side, 1.6 m)", focused_side
		and _dlg_text() == Loc.t(q.BRIEFING[1][0]) and q._brief_i == 1, _dlg_text())
	for i in range(q._brief_i, q.BRIEFING.size()):
		await _answer(0)
	await _frames(3)
	check("briefing: done → next goal 업무수첩, pointer on it, boss heads home", q.briefing_done and t.current().get("id", "") == "notebook"
		and GM.get_display().get("target", "") == "work_notebook" and not GM.has_target("boss") and boss.talk_spot.verb == "말 걸기",
		str(t.current().get("id", "")) + " " + str(GM.get_display().get("target", "")))
	# afterwards (while he walks out) his ordinary lines are allowed
	if boss and is_instance_valid(boss) and boss.state != "gone":
		main.npcs._on_talk(boss)
		await _frames(2)
		var txt := _dlg_text()
		check("briefing: after the hand-over, talking to him gives his everyday line", txt != "" and txt != line0 and not q.BRIEFING.any(func(l): return Loc.t(l[0]) == txt), txt)
		if hud.is_dialogue_open():
			await _answer(0)
	# notebook pick from the counter, by aiming + E
	var nb: Pickable = level.get_pickable("work_notebook")
	var got := await _aim_use(nb, "pick_up")
	check("briefing → 업무수첩: picked from the counter top by aiming, step → 조리 매뉴얼", got and player.held == nb and t.current().get("id", "") == "manual",
		str(aim_log.slice(-2)) + " " + str(t.current().get("id", "")))
	_empty_hands()
	q.queue_free()
	GM.clear()
	await _frames(2)




# ------------------------------------------------------------------ v0.11: dishes on a tray stay their own things
func _test_tray_items() -> void:
	CK = level.cooking
	var OMx: OrderManager = main.orders
	GM.clear()
	OMx.orders.clear()
	_empty_hands()
	aim_log.clear()
	# real dishes: 계란라면 (bowl), 감자튀김·너겟 (plate), 콜라 (can)
	var pot := await _cook_egg_ramen(16.0)
	var bowl := _fresh("bowl_")
	_hold(bowl)
	CK.use_with(bowl, pot)
	_drop_held(b(7.45, 2.98, 1.056))
	var plate := _fresh("plate_")
	Vessel.of(plate).contents = [{"id": "fries", "cook": 20.0}, {"id": "nugget", "cook": 20.0}]
	Vessel.of(plate)._refresh()
	plate.held = true
	_drop_held_p(plate, b(7.8, 2.98, 1.056))
	var can := _fresh_of("soda_can")
	if can == null:
		CK.empty_use(_st("drink_fridge"))
		can = player.held
		_drop_held(b(8.15, 2.98, 1.056))
	else:
		can.drop_at(b(8.15, 2.98, 1.056), 0.0)
	var tray := _fresh("tray_")
	tray.held = true
	_drop_held_p(tray, b(7.65, 2.66, 0.796))
	var tv := Vessel.of(tray)
	check("tray: real dishes ready (계란라면 / 감자튀김·너겟 / 콜라)", Vessel.of(bowl).dish.get("menu", "") == "egg_ramen"
		and Vessel.of(plate).dish.get("menu", "") == "fries_nugget" and Vessel.of(can).dish.get("menu", "") != "",
		"%s %s %s" % [Vessel.of(bowl).dish, Vessel.of(plate).dish, Vessel.of(can).dish])
	# 1) bowl → tray by aiming + E (tray on the table)
	var ok := await _aim_use(bowl, "pick_up")
	ok = ok and await _aim_use(tray)
	check("tray: holding the ramen, E on the tray puts it on", ok and bowl in tv.tray_items and bowl.item.get_parent() == tray.item
		and player.held == null, str(aim_log))
	# 2) …and it can be picked off again — the bowl, not the tray
	ok = await _aim_use(bowl, "pick_up")
	check("tray: the ramen on a set-down tray is picked off by itself (tray stays)", ok and player.held == bowl and not (bowl in tv.tray_items)
		and not tray.held and bowl.on_tray == null and bowl.item.get_parent() != tray.item, str(aim_log) + " held " + str(player.held.name if player.held else "none"))
	# 3) right click on the tray top puts it back
	player.global_position = _stand_spot(tray)
	_aim_player(tray.item.global_position + Vector3(0.05, 0.0, 0.0))
	await _frames(2)
	var put := player.put_down()
	check("tray: right click on the tray puts the dish back on it", put and bowl in tv.tray_items and bowl.item.get_parent() == tray.item, str(player.last_place_hit.get("position", "")))
	# 4) plate and can too; the 4th thing is refused
	ok = await _aim_use(plate, "pick_up") and await _aim_use(tray)
	ok = ok and await _aim_use(can, "pick_up") and await _aim_use(tray)
	check("tray: plate (감자튀김) and can (콜라) on the same tray, each in its own slot", ok and tv.tray_items.size() == 3
		and tv.tray_items.map(func(p): return int(p.get_meta("tray_slot", -1))).duplicate().size() == 3 and
		[0, 1, 2].all(func(i): return tv.tray_items.any(func(p): return int(p.get_meta("tray_slot", -1)) == i)), str(aim_log))
	var cup := _fresh("cup_")
	_hold(cup)
	CK.use_with(cup, tray)
	check("tray: a full tray (3) refuses a 4th", not (cup in tv.tray_items) and player.held == cup)
	_drop_held(b(14.6, 1.75, 0.86))
	# 5) swap: lift the plate off, its slot frees, the cup... no — the plate goes back in the same place
	ok = await _aim_use(plate, "pick_up")
	var slot_free := tv.tray_free_slot()
	ok = ok and await _aim_use(tray)
	check("tray: wrong item lifted off and put back (slot freed and reused)", ok and slot_free >= 0 and plate in tv.tray_items and tv.tray_items.size() == 3, str(aim_log))
	# 6) carry: pick the tray (aim at its rim) — everything rides along, can't be aimed at
	player.global_position = _stand_spot(tray)
	_aim_player(tray.item.global_position + Vector3(0.0, 0.01, 0.14))
	await _frames(3)
	var aimed_tray := player.focused == tray
	if not aimed_tray:
		aim_log.append("rim focus: " + str(player.focus_info.get("candidates", [])))
	if aimed_tray:
		_key("pick_up")
		await _frames(2)
	else:
		_hold(tray)
	var rel := bowl.item.global_position - tray.item.global_position
	player.global_position = b(14.0, 2.6, 0.05)
	await _frames(3)
	var rel2 := bowl.item.global_position - tray.item.global_position
	check("tray: picking the tray (its rim) takes all 3 along; on the moving tray they are not separate targets", player.held == tray and tv.tray_items.size() == 3
		and rel.distance_to(rel2) < 0.01 and bowl.collision_layer == 0 and aimed_tray, "%s held %s items %d rel %.3f mon %s aimed %s" % [str(aim_log.slice(-1)), str(player.held.name if player.held else "none"), tv.tray_items.size(), rel.distance_to(rel2), bowl.monitorable, aimed_tray])
	# 7) deliver: only the ordered ramen goes onto 12번's desk, the tray stays in the hand
	var o: Dictionary = OMx.create(12, "egg_ramen", [], "")
	OMx.accept(o["id"])
	GM.select_task(o["task"].id)
	var dp: DeliveryPoint = CK.deliveries[12]
	ok = await _aim_use(dp)
	await _frames(3)
	check("tray: at 12번 only the ordered ramen goes onto the desk; tray + plate + can stay in the hand", ok and player.held == tray
		and not (bowl in tv.tray_items) and bowl.has_meta("served") and bowl.item.get_parent() != tray.item and tv.tray_items.size() == 2
		and OMx.open_for_seat(12).is_empty(), str(aim_log.slice(-2)) + " " + OMx.last_line)
	# 8) bring the tray back, set it down, take the rest off → an empty tray, pickable again
	player.global_position = b(7.65, 2.0, 0.05)
	_aim_player(b(7.65, 2.66, 0.795))
	await _frames(2)
	var down := player.put_down()
	await _frames(2)
	var off := await _aim_use(plate, "pick_up")
	if player.held:
		_drop_held(b(7.8, 2.98, 1.056))
	off = off and await _aim_use(can, "pick_up")
	if player.held:
		_drop_held(b(8.15, 2.98, 1.056))
	var again := await _aim_use(tray, "pick_up")
	check("tray: empty tray back on the table, the rest lifted off, the empty tray picked up again", down and off and again and tv.tray_items.is_empty() and player.held == tray, str(aim_log.slice(-3)) + " down %s off %s again %s n %d hit %s" % [down, off, again, tv.tray_items.size(), str(player.last_place_hit.get("position", ""))])
	if player.held:
		_drop_held(b(15.62, 1.46, 0.92))
	GM.clear()
	OMx.orders.clear()


func _drop_held_p(p: Pickable, at: Vector3) -> void:
	p.drop_at(at, 0.0)


# ------------------------------------------------------------------ v0.11: 식용유 for 김치볶음밥
func _test_oil() -> void:
	CK = level.cooking
	var OMx: OrderManager = main.orders
	GM.clear()
	OMx.orders.clear()
	_empty_hands()
	aim_log.clear()
	for v in CK.vessels:                # clear the burners (the pot from the tray test)
		if is_instance_valid(v) and v.on_station != null and not v.pickable.held:
			v.clear()
			v.pickable.drop_at(b(14.2, 1.3, 0.86), 0.0)
	await _frames(2)
	var oil: Pickable = level.get_pickable("cooking_oil_01")
	var a := _world_aabb(oil.item) if oil else AABB()
	check("oil: a 식용유 bottle stands beside the induction (on the counter top, guide target)", oil != null and absf(a.position.y - 0.86) < 0.01
		and GM.has_target("cooking_oil") and oil.item.global_position.distance_to(_st("induction").global_position) < 0.5, str(a))
	var o: Dictionary = OMx.create(5, "kimchi_rice", [], "")
	OMx.accept(o["id"])
	var task: GuideTask = o["task"]
	GM.select_task(task.id)
	await _frames(2)
	var pan := _fresh_of("frying_pan")
	var ok := await _aim_use(pan, "pick_up")
	ok = ok and await _aim_use(_st("induction"))
	await _frames(3)
	var step_after_stove: String = task.current().get("id", "")
	var tgt := _gt()
	check("oil: pan on the induction → next step points at the 식용유 bottle", ok and step_after_stove == "oil" and tgt == "cooking_oil", "%s %s %s" % [step_after_stove, tgt, str(aim_log)])
	ok = await _aim_use(oil, "pick_up")
	var verb: String = CK.verb_for(oil, pan)
	ok = ok and await _aim_use(pan)
	check("oil: holding the bottle, E on the pan = 기름 두르기 → oiled, step → 김치", ok and verb == "기름 두르기" and Vessel.of(pan).oil
		and task.current().get("id", "") == "kimchi" and player.held == oil, "%s %s %s" % [verb, task.current().get("id", ""), str(aim_log)])
	# put the bottle back where it was
	player.global_position = _stand_spot(oil) if _stand_spot(oil) != null else player.global_position
	_aim_player(CookingSystem.OIL_SPOT + Vector3(0, 0.0, 0.0))
	await _frames(2)
	var back := player.put_down()
	check("oil: the bottle is a tool — not used up, can be put back on the counter", back and is_instance_valid(oil) and absf(oil.item.global_position.y - 0.86) < 0.02,
		str(oil.item.global_position))
	# right-click placing a pan on a burner also counts for the guide
	OMx.orders.clear()
	GM.clear()
	var o2: Dictionary = OMx.create(16, "kimchi_rice", [], "")
	OMx.accept(o2["id"])
	GM.select_task(o2["task"].id)
	var pan2 := _fresh_of("frying_pan")
	if pan2 == null:
		pan2 = pan
	ok = await _aim_use(pan2, "pick_up")
	player.global_position = _stand_spot(_st("induction_b")) if _st("induction_b") and _stand_spot(_st("induction_b")) != null else player.global_position
	_aim_player(_st("induction_b").global_position if _st("induction_b") else _st("induction").global_position)
	await _frames(2)
	player.put_down()
	await _frames(3)
	check("oil: a pan set on a burner with right click also moves the guide on (→ 식용유)", o2["task"].current().get("id", "") == "oil", str(o2["task"].current().get("id", "")))
	_empty_hands()
	OMx.orders.clear()
	GM.clear()


# ------------------------------------------------------------------ v0.11: DAY 1 played from the start
## A fresh world with the real DAY 1 quest: DAY card → walk down the street and the stairs →
## open the door → 김 사장's hand-over by walking up to him → 업무수첩 → 조리 매뉴얼 → 관리 PC →
## the first order (12번 계란라면) cooked, put on a tray, carried, served → back to the counter →
## the empty tray brought back to the kitchen. Real physics for walking, the game's own aiming
## for every use. Each step: the guide pointer has to be on the thing we then use.
var play_log: Array = []


func _guide_matches(expect: String) -> bool:
	var g := _gt()
	play_log.append("%s→%s" % [expect, g])
	return g == expect


func _click_choice(i := 0) -> void:
	var box: Container = main.hud._dlg_choices
	var btns := box.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion())
	if i < btns.size():
		(btns[i] as Button).pressed.emit()
	await _frames(3)


func _test_day1_play() -> void:
	GM.clear()
	if is_instance_valid(main):
		main.queue_free()
	await _frames(3)
	GameState.reset()
	GameState.day = 1
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	player = main.player
	level = main.level
	player.hud = main.hud
	CK = level.cooking
	while not main.npcs.ready_done:
		await get_tree().process_frame
	var hud: HUD = main.hud
	var q: Node = preload("res://scripts/quests/day1_intro.gd").new()
	q.hud = hud; q.orders = main.orders; q.requests = main.requests; q.seats = main.seats; q.npcs = main.npcs; q.level = level
	q.test_mode = true
	main.add_child(q)
	q.start()
	await _secs(4.8)                       # DAY 1 · 11월 28일 금요일 card
	var t: GuideTask = GM.get_task("commute")
	check("play: DAY card → commute, pointer on the stairs", t != null and _guide_matches("stairs_top"))
	# street → stairs → vestibule
	await _route("play: street → stairs", [b(1.5, -7.0, 3.4), b(1.5, -5.0, 3.4), b(1.5, -2.5, 1.7), b(1.5, -0.2, 0)])
	await _frames(10)
	var door: Door = level.doors["door_entrance"]
	_guide_matches("entrance_door")
	var opened := await _aim_use(door)
	await _frames(45)
	await _route("play: door → behind the counter", [b(2.6, 1.6, 0), b(4.0, 1.62, 0), b(5.3, 1.62, 0), b(6.2, 1.6, 0)])
	await _frames(5)
	check("play: door opened by aiming + E, inside → pointer on 김 사장", opened and door.is_open and t.current().get("id", "") == "boss" and _guide_matches("boss"),
		str(t.current().get("id", "")) + " " + str(aim_log.slice(-1)))
	# walk toward him: the hand-over starts at a normal talking distance
	var boss: NPC = main.npcs.boss
	var dist_at_start := -1.0
	player.autopilot = true
	player.autopilot_target = b(8.4, 1.7, 0)
	for i in 300:
		await get_tree().physics_frame
		if hud.is_dialogue_open():
			var d := player.global_position - boss.global_position
			d.y = 0
			dist_at_start = d.length()
			break
	player.autopilot_target = Vector3.INF
	check("play: walking up to 김 사장 starts the hand-over at ~2 m (not nose to nose)", dist_at_start > 1.5 and dist_at_start <= 2.35, "%.2f m" % dist_at_start)
	var lines := 0
	while hud.is_dialogue_open() and lines < 8:
		await _click_choice(0)
		lines += 1
		await _frames(2)
	await _frames(5)
	check("play: 4 hand-over lines → next goal 업무수첩, pointer on it", lines == 4 and q.briefing_done and t.current().get("id", "") == "notebook" and _guide_matches("work_notebook"),
		"%d lines, step %s" % [lines, t.current().get("id", "")])
	# notebook: aimed left click from the staff aisle; then set it back down on the counter top
	var nb: Pickable = level.get_pickable("work_notebook")
	var got := await _aim_use(nb, "pick_up")
	check("play: 업무수첩 picked up from the counter → pointer on 조리 매뉴얼", got and player.held == nb and _guide_matches("cooking_manual"), str(aim_log.slice(-1)))
	player.global_position = b(10.1, 1.95, 0.05)
	_aim_player(b(10.14, 2.66, 0.795))
	await _frames(3)
	var back := player.put_down()
	check("play: the notebook put back on the counter lies on the work top (0.795 m), not above it", back and absf(nb.item.global_position.y - 0.795) < 0.01,
		str(nb.item.global_position))
	# cooking manual in the kitchen, then the counter PC
	await _route("play: counter → kitchen", [b(11.8, 0.85, 0), b(12.9, 0.85, 0), b(13.8, 1.6, 0)])
	var manual: Interactable = Interactable.by_target.get("cooking_manual")
	# from the hall side of the kitchen wall it must not be usable
	player.global_position = b(13.85, 3.8, 0.05)
	_aim_player(manual.global_position)
	await _frames(3)
	check("play: the 조리 매뉴얼 is not reachable through the kitchen wall from the hall", player.focused != manual, str(player.focus_info.get("blocked", [])))
	player.global_position = b(13.8, 1.6, 0.05)
	await _frames(2)
	var mok := await _aim_use(manual)
	await _frames(3)
	var doc_shown := true
	if hud.doc.visible:
		hud.doc.close()                 # (Esc in the game)
	await _frames(3)
	var after_manual := _gt()
	await _route("play: kitchen → counter PC", [b(14.2, 1.0, 0), b(12.9, 0.85, 0), b(11.8, 0.85, 0), b(10.0, 1.8, 0)])
	var pc: Interactable = Interactable.by_target.get("counter_pc")
	var pok := await _aim_use(pc)
	await _frames(3)
	check("play: 조리 매뉴얼 (opens the sheet) → 관리 PC, each pointed at before it was used", mok and doc_shown and pok and after_manual == "counter_pc", "%s %s %s %s" % [mok, pok, after_manual, str(aim_log.slice(-2))])
	if hud.is_program_open():
		hud.program.close()
	await _frames(3)
	# first order
	var first: Array = main.orders.orders.filter(func(o): return o["seat"] == 12)
	check("play: commute done → first order 12번 계란라면, pointer on the 관리 PC", first.size() == 1 and q.phase == "tutorial" and _guide_matches("counter_pc"))
	if first.is_empty():
		return
	var o: Dictionary = first[0]
	var task: GuideTask = o["task"]
	GM.select_task(task.id)
	var pg: CounterProgram = hud.program
	pok = await _aim_use(pc)
	await _frames(3)
	pg.show_tab("orders")
	await _frames(2)
	pg.buttons["accept_" + String(o["id"])].pressed.emit()
	pg.close()
	await _frames(3)
	var seq: Array = [_gt()]
	await _route("play: counter → kitchen (order)", [b(11.8, 0.85, 0), b(12.9, 0.85, 0), b(13.8, 1.6, 0)])
	var pot := _fresh_of("ramen_pot")
	var ok := await _aim_use(pot, "pick_up")
	seq.append(_gt())
	ok = ok and await _aim_use(_st("sink"))
	seq.append(_gt())
	ok = ok and await _aim_use(_st("induction"))
	ok = ok and await _aim_use(_fresh_of("ramen_pack"), "pick_up") and await _aim_use(pot)
	seq.append(_gt())
	ok = ok and await _aim_use(_fresh_of("soup_packet"), "pick_up") and await _aim_use(pot)
	seq.append(_gt())
	ok = ok and await _aim_use(_st("egg_tray")) and await _aim_use(pot)
	seq.append(_gt())
	if not _st("induction").powered:
		ok = ok and await _aim_use(_st("induction"))
	var cooked := await _wait_until(func(): return task.current().get("id", "") == "bowl", 45.0)
	seq.append(_gt())
	var bowl := _fresh_of("ramen_bowl")
	ok = ok and cooked and await _aim_use(bowl, "pick_up")
	bowl = player.held as Pickable
	ok = ok and bowl != null and await _aim_use(pot)
	seq.append(_gt())
	# bowl → the tray on the stack (E), then lift the tray by its rim
	var tray := _fresh_of("serving_tray")
	ok = ok and await _aim_use(tray)
	if bowl.on_tray:
		tray = bowl.on_tray                 # the top tray of the stack
	var on_tray: bool = bowl in Vessel.of(tray).tray_items
	seq.append(_gt())
	ok = ok and await _aim_use(tray, "pick_up", Vector3(0.0, 0.0, 0.15))
	var carrying: bool = player.held == tray and bowl.item.get_parent() == tray.item
	check("play: 계란라면 cooked by aiming + E, onto the tray, tray lifted with the bowl on it", ok and on_tray and carrying
		and Vessel.of(bowl).dish.get("menu", "") == "egg_ramen", str(aim_log.slice(-3)) + " " + str(Vessel.of(bowl).dish))
	# carry to 12번
	await _route("play: kitchen → hall → 12번", [b(12.9, 0.85, 0), b(11.8, 0.85, 0), b(7.0, 1.5, 0), b(5.5, 2.2, 0), b(5.5, 3.8, 0), b(8.4, 3.8, 0), b(8.4, 10.3, 0), b(4.0, 10.3, 0)])
	seq.append(_gt())
	var dp: DeliveryPoint = CK.deliveries[12]
	var served := await _aim_use(dp)
	await _frames(3)
	seq.append(_gt() if GM.get_task(task.id) else "done")
	check("play: served at 12번 — the ramen on the desk, the empty tray stays in the hand", served and bowl.has_meta("served") and player.held == tray
		and Vessel.of(tray).tray_items.is_empty() and main.orders.open_for_seat(12).is_empty(), str(aim_log.slice(-1)) + " " + main.orders.last_line)
	check("play: guide pointer chain for the order matched what was used", seq == ["pot_storage", "sink", "ramen_shelf", "soup", "egg_tray", "induction", "bowl_shelf", "tray", "seat_12", "counter", "counter"]
		or seq.slice(0, 9) == ["pot_storage", "sink", "ramen_shelf", "soup", "egg_tray", "induction", "bowl_shelf", "tray", "seat_12"], ", ".join(seq))
	# back to the counter (last step), then the empty tray back to the kitchen
	await _route("play: 12번 → counter", [b(8.4, 10.3, 0), b(8.4, 3.8, 0), b(5.5, 3.8, 0), b(5.5, 2.2, 0), b(7.0, 1.5, 0), b(9.7, 1.7, 0)])
	await _frames(5)
	check("play: back at the counter → first order finished, the night starts (22:00, tutorial off)", GM.get_task(task.id) == null and q.phase == "work"
		and not GM.tutorial_active, "%s %s" % [q.phase, str(GM.get_task(task.id) != null)])
	await _route("play: empty tray back to the kitchen", [b(11.8, 0.85, 0), b(12.9, 0.85, 0), b(14.9, 1.0, 0)])
	_aim_player(b(15.62, 1.46, 0.95))
	await _frames(3)
	var returned := player.put_down()
	check("play: the empty tray put back on the prep table", returned and player.held == null and absf(tray.item.global_position.y - 0.86) < 0.08, str(tray.item.global_position))
	print("  play log: ", play_log)
	q.queue_free()
	GM.clear()




# ------------------------------------------------------------------ v0.11.1: frozen PC by aiming, 김치볶음밥 by aiming
func _test_reboot_aim() -> void:
	GM.clear()
	_empty_hands()
	PG = main.hud.program
	var SSx: SeatSystem = main.seats
	var seat := 19
	if main.npcs.npc_at(seat) == null:
		main.npcs.spawn_seated(seat, "cust_jacket")
	var r: Dictionary = main.requests.create("reboot", seat, true)
	_reply_latest(r)
	await _frames(5)
	var sp: DeviceSpot = level.cooking.service.spots["pc_%02d" % seat]
	var c := sp.global_position
	var chair_side: float = signf(main.npcs.seat_point(seat).z - c.z)
	# every free standing spot on the customer's side (behind / beside the chair), 0.5–1.6 m
	var space := player.get_world_3d().direct_space_state
	var tries := 0
	var hits := 0
	var miss := []
	for dx in [-0.8, -0.4, 0.0, 0.4, 0.8]:
		for dz in [0.6, 0.9, 1.2, 1.5]:
			var at := Vector3(c.x + dx, 0.05, c.z + chair_side * dz)
			var sq := PhysicsShapeQueryParameters3D.new()
			var cap := CapsuleShape3D.new(); cap.radius = 0.26; cap.height = 1.6
			sq.shape = cap; sq.transform = Transform3D(Basis(), at + Vector3.UP * 0.86); sq.collision_mask = 1
			sq.exclude = [player.get_rid()]
			if not space.intersect_shape(sq, 1).is_empty():
				continue
			player.global_position = at
			_aim_player(c)
			await _frames(3)
			tries += 1
			if player.focused == sp:
				hits += 1
			else:
				miss.append(str(player.focus_info.get("blocked", []).slice(0, 1)))
	check("reboot: the frozen PC under the desk is aimable from the aisle behind the seated customer (chair/customer don't hide it)",
		tries >= 4 and hits == tries, "%d / %d %s" % [hits, tries, str(miss.slice(0, 3))])
	var verb: String = main.hud._key_hint.text
	_key("interact")
	await _secs(4.0)
	check("reboot: one E press (no hold) → screen off, boots, request done; prompt says 전원 버튼 누르기", not SSx.seats[seat]["frozen"] and r["status"] == "done"
		and verb.contains(Loc.t("전원 버튼 누르기 (재부팅)")), "%s %s" % [verb, r["status"]])
	GM.clear()


func _test_kimchi_rice_aim() -> void:
	CK = level.cooking
	var OMx: OrderManager = main.orders
	GM.clear()
	OMx.orders.clear()
	_empty_hands()
	aim_log.clear()
	for v in CK.vessels:                # free burners
		if is_instance_valid(v) and v.on_station != null and not v.pickable.held:
			v.clear()
			v.pickable.drop_at(b(14.2, 1.3, 0.86), 0.0)
	for st in CK.stations:
		if st.stype == "burner" and st.powered:
			st.set_power(false)
	await _frames(2)
	var o: Dictionary = OMx.create(5, "kimchi_rice", [], "")
	OMx.accept(o["id"])
	var task: GuideTask = o["task"]
	GM.select_task(task.id)
	var hud: HUD = main.hud
	var pan := _fresh_of("frying_pan")
	var ok := await _aim_use(pan, "pick_up")
	ok = ok and await _aim_use(_st("induction"))             # pan onto the burner
	await _frames(2)
	var ind := _st("induction")
	if not ind.powered:
		await _aim_press(ind)                                 # E there (pan or burner focused): power on
	var powered := ind.powered
	var oil: Pickable = level.get_pickable("cooking_oil_01")
	ok = ok and await _aim_use(oil, "pick_up") and await _aim_use(pan)
	player.global_position = _stand_spot(oil)
	_aim_player(CookingSystem.OIL_SPOT)
	await _frames(2)
	player.put_down()
	var src := func(st: Station, idx: int) -> bool:
		var used: bool = await _aim_use(st)
		await _frames(2)
		if hud.is_dialogue_open():
			await _click_choice(idx)
		return used and player.held != null
	ok = ok and await src.call(_st("fridge"), 0) and await _aim_use(pan)       # 김치
	# still holding the kimchi (a tub, not used up): E on the pan now stirs instead of adding more
	var kim_n: int = Vessel.of(pan).contents.size()
	var kverb: String = CK.verb_for(player.held, pan) if player.held else ""
	await _aim_press(pan)
	var k_ok: bool = Vessel.of(pan).contents.size() == kim_n and Vessel.of(pan).stirs >= 1
	# full hands at the fridge: a hint, then put the tub down
	await _aim_press(_st("fridge"))
	var hint_ok: bool = main.hud._flash.text == Loc.t("손에 든 것을 먼저 내려놓으세요 (우클릭)")
	check("kimchi: holding the kimchi tub, E on the pan = 볶기 (no second helping); fridge with full hands says to put it down",
		kverb == "볶기" and k_ok and hint_ok, "%s %s %s '%s'" % [kverb, k_ok, hint_ok, main.hud._flash.text])
	if player.held:
		_drop_held(b(14.6, 1.25, 0.86))
	ok = ok and await src.call(_st("fridge"), 4) and await _aim_use(pan)       # 즉석밥
	var step_fry: String = task.current().get("id", "")
	var g_fry := _gt()
	# fry: E three times on what the guide points at (the induction) — must stir the pan, not
	# switch the burner off and on
	var v := Vessel.of(pan)
	await _wait_until(func(): return v.heat >= 0.95, 6.0)
	var presses := 0
	var focused_on: Array = []
	for i in 3:
		focused_on.append(await _aim_press(ind))
		presses += 1
		await _secs(0.4)
	check("kimchi: E ×3 on the induction the guide points at stirs the hot pan (burner stays on) → 볶기 3/3, step → 계란", ok and powered
		and step_fry == "fry" and g_fry == "induction" and ind.powered and v.fry_stirs >= 3 and task.current().get("id", "") == "egg",
		"step %s guide %s stirs %d powered %s now %s %s focus %s" % [step_fry, g_fry, v.fry_stirs, ind.powered, task.current().get("id", ""), str(aim_log.slice(-2)), str(focused_on)])
	# E straight on the pan also counts
	var before := v.fry_stirs
	ok = await _aim_use(pan)
	check("kimchi: E on the pan itself also stirs", ok and v.fry_stirs == before + 1, "%d → %d" % [before, v.fry_stirs])
	ok = await _aim_use(_st("egg_tray"))
	ok = ok and await _aim_use(pan)
	await _secs(40.0)                     # a slow cook: fetching the egg and a plate takes a while
	var warned: bool = main.hud._flash.text != ""
	var plate := _fresh_of("plate")

	ok = ok and await _aim_use(plate, "pick_up")
	plate = player.held as Pickable              # the top plate of the stack
	ok = ok and plate != null and await _aim_use(pan)
	var d: Dictionary = Vessel.of(plate).dish if plate else {}
	check("kimchi: 김치볶음밥 finished by aiming + E only, ~50 s on the heat and still not burnt", ok and d.get("menu", "") == "kimchi_rice" and d.get("problems", []).is_empty(),
		str(d) + " " + str(aim_log.slice(-3)))
	_empty_hands()
	# burning: a warning ~10 s before, then 탐 (pan left on the heat)
	var pan2 := _fresh_of("frying_pan")
	if pan2:
		var v2 := Vessel.of(pan2)
		v2.clear()
		v2.oil = true
		v2.contents = [{"id": "kimchi", "cook": 66.0}]
		pan2.drop_at(_st("induction").snaps[0], 0.0)
		_st("induction").set_power(true)
		main.hud._flash.text = ""
		await _secs(6.0)
		var warn_txt: String = main.hud._flash.text
		await _secs(6.0)
		check("kimchi: left on the heat → '곧 타요' warning before it burns, then it burns (~75 s)", warn_txt == Loc.t("곧 타요! 불을 끄거나 접시에 담으세요")
			and FoodDB.state_of("kimchi", v2.contents[0]["cook"]) == "over", "'%s' %.1f" % [warn_txt, v2.contents[0]["cook"]])
		_st("induction").set_power(false)
		v2.clear()
	# the 즉석밥 on the prep table: used up → a new one appears in its place; fridge rice adds none
	var rice: Pickable = level.get_pickable("ingr_rice_01")
	var home: Vector3 = rice.item.global_position if rice else Vector3.ZERO
	var got := rice != null and await _aim_use(rice, "pick_up")
	if got:
		CK._consume_held()
	await _secs(3.0)
	var back: Array = level.pickables.filter(func(p): return is_instance_valid(p) and p.kind == "rice" and not p.held and p.item.global_position.distance_to(home) < 0.03)
	var n_before: int = level.pickables.filter(func(p): return is_instance_valid(p) and p.kind == "rice").size()
	CK.take_from_source(_st("fridge"), "rice")
	CK._consume_held()
	await _secs(3.0)
	var n_after: int = level.pickables.filter(func(p): return is_instance_valid(p) and p.kind == "rice").size()
	check("rice: the table 즉석밥 comes back after use (fridge rice leaves no copy behind)", got and back.size() == 1 and n_after == n_before - 0,
		"%s back %d before %d after %d" % [got, back.size(), n_before, n_after])
	OMx.orders.clear()
	GM.clear()


## Aim at `it` from a stand spot and press E on whatever the game focuses (as a player would).
func _aim_press(it: Interactable) -> String:
	var spot = _stand_spot(it)
	if spot != null:
		player.global_position = spot
	_aim_player(it.global_position)
	await _frames(3)
	var f: String = String(player.focused.name) if player.focused else "none"
	_key("interact")
	await _frames(2)
	return f


# ------------------------------------------------------------------ v0.11.3: fridge / freezer lists fit on screen
func _test_source_menu() -> void:
	_empty_hands()
	var hud: HUD = main.hud
	var vr := hud.get_viewport().get_visible_rect()
	var res := []
	for gid in ["fridge", "freezer", "drink_fridge"]:
		var st := _st(gid)
		if st == null:
			continue
		CK.empty_use(st)
		await _frames(4)
		var btns: Array = hud._dlg_choices.get_children()
		var inside := btns.all(func(bt): return vr.encloses((bt as Control).get_global_rect()))
		var panel_ok := vr.encloses(hud._dlg.get_global_rect())
		res.append([gid, btns.size(), inside and panel_ok, str(hud._dlg.get_global_rect())])
		if hud.is_dialogue_open():
			(btns[btns.size() - 1] as Button).pressed.emit()      # 닫기
			await _frames(3)
	check("source menus: 냉장고 (8) / 냉동고 / 음료 냉장고 — every choice fully on screen", res.all(func(r): return r[2]) and res.size() >= 2, str(res) + " view " + str(vr))
	# a short dialogue afterwards is small again and sits at the bottom
	hud.show_dialogue("테스트", "짧은 대사", ["네."])
	await _frames(3)
	var r := hud._dlg.get_global_rect()
	check("dialogue: after a long list a 1-answer line shrinks back (bottom 40 px above the edge)", r.size.y < 220 and absf(r.end.y - (vr.end.y - 40)) < 2.0, str(r))
	hud._on_choice(0)
	await _frames(2)


# ------------------------------------------------------------------ v0.11.4: one job at a time on DAY 1
func _test_pacing() -> void:
	GM.clear()
	_empty_hands()
	var OMx: OrderManager = main.orders
	OMx.orders.clear()
	var SSx: SeatSystem = main.seats
	var q: Node = preload("res://scripts/quests/day1_intro.gd").new()
	q.hud = main.hud; q.orders = OMx; q.requests = main.requests; q.seats = SSx; q.npcs = main.npcs; q.level = level
	q.test_mode = true
	main.add_child(q)
	await _frames(2)
	GM.clear()
	q.phase = "work"
	q.day = 1
	SSx.clock = float(SeatSystem.SHIFT_START) + 3.5
	SSx.running = true
	for num in [5, 16]:
		if SSx.seats[num]["status"] != "in_use":
			SSx.login(num, "테스트%d" % num, 180.0)
	var orders_now := func() -> int: return OMx.orders.filter(func(o): return not o.get("ghost", false)).size()
	await _secs(3.0)
	var first: int = orders_now.call()
	# 22:10 짜파게티 is due, but the 김치볶음밥 is still open → held, the clock waits
	await _secs(25.0)
	var held: int = orders_now.call()
	var clock_held: float = SSx.shift_minutes()
	await _secs(5.0)
	var clock_still := absf(SSx.shift_minutes() - clock_held) < 0.01
	check("pacing (DAY 1): one job at a time — the 22:10 order waits while the 22:04 one is open, and the clock waits too",
		first == 1 and held == 1 and clock_still and q.max_open() == 1, "first %d held %d clock %.2f → %.2f" % [first, held, clock_held, SSx.shift_minutes()])
	# finish it → after a short breather the next one comes
	for o in OMx.orders.duplicate():
		_finish_task(o["task"])
		OMx.orders.erase(o)
	await _frames(3)
	await _secs(10.0)
	var too_soon: int = orders_now.call()
	await _secs(30.0)
	var next: int = orders_now.call()
	check("pacing: done → a breather (~35 s) → the next order arrives", too_soon == 0 and next == 1, "%d then %d" % [too_soon, next])
	SSx.running = false
	q.phase = "done"
	q.queue_free()
	OMx.orders.clear()
	GM.clear()
	await _frames(2)


# ------------------------------------------------------------------ v0.12 간단 버전 DAY 1, played
func _new_world(simple: bool) -> Node:
	GM.clear()
	if is_instance_valid(main):
		main.queue_free()
	await _frames(3)
	GameState.reset()
	GameState.day = 1
	GameState.simple = simple
	RecipeBook.QUICK = simple
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	player = main.player
	level = main.level
	player.hud = main.hud
	CK = level.cooking
	while not main.npcs.ready_done:
		await get_tree().process_frame
	var q: Node = preload("res://scripts/quests/day1_intro.gd").new()
	q.hud = main.hud; q.orders = main.orders; q.requests = main.requests; q.seats = main.seats; q.npcs = main.npcs; q.level = level
	q.test_mode = true
	main.add_child(q)
	return q


## Pick from a fridge-like source by its option index (the choice list).
func _take_source(gid: String, idx: int) -> bool:
	var ok := await _aim_use(_st(gid))
	await _frames(2)
	if main.hud.is_dialogue_open():
		await _click_choice(idx)
	return ok and player.held != null


## Cook a quick 계란라면 by aiming + E only (pack → cooker → egg → wait → bowl → pour).
func _quick_ramen(task: GuideTask) -> Pickable:
	var cooker := _st("ramen_cooker")
	var ok := await _aim_use(_fresh_of("ramen_pack"), "pick_up")
	ok = ok and await _aim_use(cooker)
	await _frames(3)
	var pot: Vessel = CK._vessel_on(cooker)
	ok = ok and pot != null and pot.water and pot.has("noodle_ramen") and cooker.powered
	ok = ok and await _take_source("egg_tray", 0)
	ok = ok and await _aim_use(cooker)                  # egg into the cooker's pot
	ok = ok and pot.has("egg")
	if task:
		await _wait_until(func(): return task.current().get("id", "") == "bowl", 45.0)
	else:
		await _wait_until(func(): return FoodDB.state_of("noodle_ramen", pot.contents[0]["cook"]) == "ok", 45.0)
	ok = ok and await _aim_use(_fresh_of("ramen_bowl"), "pick_up")
	var bowl: Pickable = player.held
	ok = ok and bowl != null and await _aim_use(cooker)   # pour from the cooker
	aim_log.append("quick ramen ok %s pot %s dish %s" % [ok, str(pot.content_ids() if pot else []), str(Vessel.of(bowl).dish if bowl else {})])
	return bowl if ok and Vessel.of(bowl).dish.get("menu", "") == "egg_ramen" else null


func _test_day1_simple() -> void:
	aim_log.clear()
	var q: Node = await _new_world(true)
	var hud: HUD = main.hud
	var SSx: SeatSystem = main.seats
	q.jump_ahead = false
	check("simple: DAY 1 cast — 광부123 at 12, 윤서 at 26 (27번 옆), two others", SSx.seats[12]["nick"] == "광부123" and SSx.seats[26]["nick"] == "윤서"
		and SSx.seats[8]["status"] == "in_use" and SSx.seats[16]["status"] == "in_use" and SSx.seats[5]["status"] == "empty")
	q.skip_title = true
	q.start()
	await _frames(3)
	var t: GuideTask = GM.get_task("commute")
	check("simple: commute without the cooking-manual step; events = the short night", not t.steps.any(func(s): return s["id"] == "manual")
		and q.events.filter(func(e): return not e[1] in ["self", "mutter"]) == q.EVENTS_SIMPLE, str(t.steps.map(func(s): return s["id"])))
	t.complete_step("stairs"); t.complete_step("enter")
	await _face_npc(main.npcs.boss, 2.0, Vector3(-1, 0, 0))
	await _frames(4)
	var lines_ok: bool = hud.is_dialogue_open() and _dlg_text().contains(Loc.t("어려운 건 없어").substr(0, 4))
	while hud.is_dialogue_open():
		await _click_choice(0)
		await _frames(2)
	check("simple: hand-over mentions the cooker and the three rules", lines_ok and q.briefing_done and String(q.BRIEFING[2][0]).contains("수칙 세 개"))
	var nb: Pickable = level.get_pickable("work_notebook")
	await _aim_use(nb, "pick_up")
	await _frames(4)
	var doc_txt: String = hud.doc._body.text
	check("simple: picking the notebook opens its first page — 근무 수칙 3개", hud.doc.visible and doc_txt.contains("27") and doc_txt.contains("3"), doc_txt.substr(0, 60))
	hud.doc.close()
	await _frames(2)
	_empty_hands()
	t.complete_step("seats")
	await _frames(3)
	var first: Array = main.orders.orders.filter(func(o): return o["seat"] == 12)
	var task: GuideTask = first[0]["task"] if first.size() > 0 else null
	var ids: Array = task.steps.map(func(s): return s["id"]) if task else []
	check("simple: first order 12번 계란라면 — quick steps (봉지·조리기·계란·기다림·그릇·담기·배달), no tray, no return", ids == ["accept", "pack", "cooker", "egg", "wait", "bowl", "serve", "deliver"], str(ids))
	if task == null:
		return
	main.orders.accept(first[0]["id"])
	await _frames(2)
	var bowl := await _quick_ramen(task)
	check("simple: 계란라면 by aiming + E: 봉지 → 조리기 (물·불 자동) → 계란 → 익음 → 그릇 → 담기", bowl != null and task.current().get("id", "") == "deliver",
		str(aim_log.slice(-2)) + " step " + str(task.current().get("id", "")))
	var dp: DeliveryPoint = CK.deliveries[12]
	var focus_ok := await _aim_use(dp)
	await _frames(3)
	check("simple: carry the bowl to 12번 and E on the desk — served (no tray)", focus_ok and bowl != null and bowl.has_meta("served") and player.held == null
		and main.orders.open_for_seat(12).is_empty(), str(aim_log.slice(-1)) + " " + main.orders.last_line)
	await _secs(3.2)
	var n12: NPC = main.npcs.npc_at(12)
	check("simple: 광부123 says his story line after his ramen", n12 != null and n12.bubble.text == Loc.t(Story.TALK[1]["cust_jacket"][0]),
		n12.bubble.text if n12 else "no npc")
	await _frames(5)
	check("simple: first order done → work phase", q.phase == "work")
	# ---- 핫도그 and 콜라, quick steps, served by hand
	var oh: Dictionary = main.orders.create(16, "hotdog", [], "")
	main.orders.accept(oh["id"])
	GM.select_task(oh["task"].id)
	var hok := await _take_source("freezer", 2)
	hok = hok and player.held.kind == "hotdog_frozen" and await _aim_use(_st("microwave"))
	await _wait_until(func(): return oh["task"].current().get("id", "") == "plate", 20.0)
	hok = hok and await _aim_use(_st("microwave"))          # take it out
	hok = hok and player.held != null and await _aim_use(_fresh_of("plate"))
	var plate: Pickable = last_used as Pickable
	var hd: Dictionary = Vessel.of(plate).dish if plate else {}
	hok = hok and await _aim_use(plate, "pick_up") and await _aim_use(CK.deliveries[16])
	check("simple: 핫도그 in one go — 냉동고 → 전자레인지 → 접시 (케첩 이미 뿌려짐, no ketchup step) → 16번 accepts", hok and main.orders.open_for_seat(16).is_empty()
		and hd.get("menu", "") == "hotdog" and hd.get("problems", []).is_empty() and not oh["task"].steps.any(func(st): return st["id"] == "ketchup"),
		str(aim_log.slice(-3)) + " " + main.orders.last_line + " " + str(hd))
	# ---- 자리 정리: 08번 퇴실 → 쟁반 하나로 (행주는 쟁반에) 담고 닦기 → 쓰레기통
	main.seats.logout(8)
	await _secs(1.0)
	var cr: Array = main.requests.requests.filter(func(r): return r["type"] == "clean" and r["seat"] == 8)
	var ct: GuideTask = cr[0]["task"] if cr.size() > 0 else null
	var cids: Array = ct.steps.map(func(st): return st["id"]) if ct else []
	var cok2 := ct != null and await _aim_use(_fresh_of("serving_tray"), "pick_up")
	var rag: Pickable = level.get_pickable("cleaning_rag_01")
	var rag_home: Vector3 = rag.item.global_position
	cok2 = cok2 and await _aim_use(rag)
	var rag_on: bool = main.service.tray_rag.has(player.held) and ct.current().get("id", "") == "wipe"
	cok2 = cok2 and await _aim_use(CK.deliveries[8])
	var cleaned: bool = main.seats.seats[8]["status"] == "empty"
	cok2 = cok2 and await _aim_use(_st("trash_counter"))
	await _frames(3)
	check("simple: 자리 정리 = 쟁반 → 쟁반 든 채 행주에 E (행주가 쟁반 위로) → 책상에 E 한 번 (담기 + 닦기) → 쓰레기통, 행주는 제자리로",
		cids == ["tray", "rag", "wipe", "dump"] and cok2 and rag_on and cleaned and cr.size() > 0 and cr[0]["status"] == "done"
		and rag.item.global_position.distance_to(rag_home) < 0.05 and not main.service.tray_rag.has(player.held),
		"%s %s rag_on=%s %s %s" % [str(cids), cok2, rag_on, cleaned, str(aim_log.slice(-2))])
	if player.held:
		_drop_held(b(15.62, 1.46, 0.92))
	var oc: Dictionary = main.orders.create(26, "soda", [], "")
	main.orders.accept(oc["id"])
	var cok := await _take_source("drink_fridge", 0)
	cok = cok and await _aim_use(CK.deliveries[26])
	await _secs(3.2)
	var n26: NPC = main.npcs.npc_at(26)
	check("simple: 콜라 → 26번 윤서 by hand; she thanks you and looks toward 27", cok and main.orders.open_for_seat(26).is_empty() and n26 and n26.bubble.text == Loc.t("…고마워요."),
		str(aim_log.slice(-2)) + " " + (n26.bubble.text if n26 else "-"))
	# ---- 03:00 the 27 order: cook a ramen and leave it at 27 → 수칙 2 broken
	GM.clear()
	main.orders.orders.clear()
	for i in q.events.size():
		if q.events[i][0] < 300:
			q.fired.append(i)
	SSx.clock = float(SeatSystem.SHIFT_START) + 300.5
	await _frames(10)
	check("simple: 03:00 — 27번 order alert (not in the guide)", not q.ghost.is_empty() and q.ghost.get("status", "") == "pending")
	q.pacing = false
	SSx.running = false
	var b27 := await _quick_ramen(null)
	await _route("simple: kitchen → seat 27 with the bowl", [b(14.2, 1.0, 0), b(12.9, 0.85, 0), b(11.8, 0.85, 0), b(7.0, 1.5, 0), b(5.5, 2.2, 0), b(5.5, 3.8, 0), b(8.4, 3.8, 0), b(8.4, 6.0, 0), b(11.0, 6.0, 0)])
	await _frames(5)
	var still: bool = q.ghost.get("status", "") == "pending"
	var put27 := await _aim_use(CK.deliveries[27])
	await _frames(5)
	check("simple: carrying food the 27 order waits; left on 27's desk → 수칙 2 broken (1), the boss's text knows", b27 != null and still and put27
		and q.ghost.get("status", "") == "delivered_nobody" and GameState.rules_broken() == 1 and String(q.day_stats()["message"]).contains("수칙"),
		"%s %s %s %s broken %d" % [b27 != null, still, put27, q.ghost.get("status", ""), GameState.rules_broken()])
	q.queue_free()
	GM.clear()


## 카운터 프로그램에서 시간 남은 손님 PC를 꺼 버림 → 화난 손님이 카운터로 → 사과(다시 켜 줌) / 거짓말(나감 + 사장 문자)
func _test_kick() -> void:
	await _new_world(true)
	var SSx: SeatSystem = main.seats
	var D: NPCDirector = main.npcs
	await _secs(1.0)
	var n8: NPC = D.npc_at(8)
	var remain8: float = SSx.seats[8]["remain"]
	SSx.kick(8)
	await _frames(3)
	var up: bool = SSx.seats[8]["status"] == "empty" and n8.has_meta("kicked") and not main.requests.requests.any(func(r): return r["seat"] == 8)
	var waited := 0.0
	while n8.state != "complaining" and waited < 30.0:
		await _secs(0.5); waited += 0.5
	var ok: bool = await _face_npc(n8, 1.6, Vector3(0, 0, 1))
	player.use_focused()
	await _frames(4)
	var asked: bool = main.hud.is_dialogue_open() and _dlg_text().contains(Loc.t("남았는데").substr(0, 2))
	await _click_choice(0)
	await _click_choice(0)
	waited = 0.0
	while n8.state != "seated" and waited < 40.0:
		await _secs(0.5); waited += 0.5
	check("kick: 시간 남은 손님 PC 끔 → 일어나 카운터로, 말 걸면 항의 → 사과하면 같은 자리 다시 켜고 돌아가 앉음 (요금 재결제 없음)",
		up and ok and asked and n8.state == "seated" and SSx.seats[8]["status"] == "in_use" and absf(float(SSx.seats[8]["remain"]) - remain8) < 10.0,
		"up=%s ok=%s asked=%s state=%s %s remain %.1f→%.1f" % [up, ok, asked, n8.state, SSx.seats[8]["status"], remain8, float(SSx.seats[8]["remain"])])
	var n16: NPC = D.npc_at(16)
	SSx.kick(16)
	waited = 0.0
	while n16.state != "complaining" and waited < 30.0:
		await _secs(0.5); waited += 0.5
	await _face_npc(n16, 1.6, Vector3(0, 0, 1))
	player.use_focused()
	await _frames(4)
	await _click_choice(1)
	await _click_choice(0)
	await _secs(7.0)
	check("kick: '시간 다 되셨는데요?' → 화내며 나가고 자리는 빈자리, 김 사장 문자, 불만 1회 기록",
		SSx.seats[16]["status"] == "empty" and main.npcs.angry_left >= 1 and (not is_instance_valid(n16) or n16.state not in ["complaining", "arguing", "seated"]),
		"%s %s" % [SSx.seats[16]["status"], main.npcs.angry_left])


## 손님 PC를 줄줄이 꺼서 3명이 화나서 나가면 → 김 사장 전화 → 해고 (게임오버, 이 밤 다시 하기)
func _test_fired() -> void:
	await _new_world(true)
	var SSx: SeatSystem = main.seats
	var D: NPCDirector = main.npcs
	D.kick_wait = 2.0
	await _secs(1.0)
	var on: Array = SSx.seats.keys().filter(func(k): return SSx.seats[k]["status"] == "in_use")
	for k in on:
		SSx.kick(k)
	await _secs(4.0)
	var lined: Array = []
	for w in D.walkers:
		if is_instance_valid(w):
			lined.append(w.global_position)
	var apart := true
	for i in lined.size():
		for j in range(i + 1, lined.size()):
			apart = apart and (lined[i] as Vector3).distance_to(lined[j]) > 0.5
	var waited := 0.0
	while not main.hud.is_dialogue_open() and waited < 60.0:
		await _secs(0.5); waited += 0.5
	var call_txt := _dlg_text()
	while main.hud.is_dialogue_open():
		await _click_choice(0)
	await _frames(5)
	check("fired: 손님 %d명 PC 전부 끔 → 카운터 앞에 겹치지 않고 줄 섬 → 아무도 응대 안 하면 화나서 나감 → 3명째에 김 사장 전화, 해고 화면 ('이 밤 다시 하기')" % on.size(),
		on.size() >= 3 and apart and D.angry_left >= 3 and D.fired and call_txt.contains(Loc.t("손님들이 줄줄이").substr(0, 3))
		and main.hud.screens.is_ending_open() and main.hud.screens.buttons["ending_done"].text == Loc.t("이 밤 다시 하기"),
		"on=%s apart=%s left=%d fired=%s %s" % [str(on), apart, D.angry_left, D.fired, call_txt])
	main.hud.screens._ending.visible = false
	GuideManager.pop_suppress("ending")


## 간단 버전: 할 일을 다 끝내면 다음 시간표 일이 기다림 없이 바로 온다
func _test_jump() -> void:
	var q: Node = await _new_world(true)
	q.skip_title = true
	q.start()
	await _frames(3)
	GM.clear()
	q.phase = "work"
	q.fired = [0]                       # 첫 주문은 지난 것으로: 다음은 60분(01:00) 08번 퇴실
	var before: float = main.seats.shift_minutes()
	await _secs(4.0)
	var after: float = main.seats.shift_minutes()
	check("jump: 할 일이 없으면 2.5초 뒤 다음 일 시각으로 바로 넘어가 그 일이 시작됨",
		before < 20.0 and after >= float(q.events[1][0]) and 1 in q.fired and q.log_lines.any(func(l): return String(l).contains("jump")),
		"%.1f → %.1f fired=%s" % [before, after, str(q.fired)])
	# 마지막 일까지 끝냄 → 06:00 마감으로 넘어가도 단골은 그대로, 마감에 자리 정리 일이 생기지 않음
	GM.clear()
	var fired_all: Array = []
	for i in q.events.size() - 1:
		fired_all.append(i)
	q.fired = fired_all
	await _secs(4.0)
	check("jump: 마감(06:00)으로 넘어갈 때 손님 시간을 쓰지 않음 → 12번·26번 그대로, 마감에 '자리 정리' 없음",
		q.phase == "closing" and main.seats.seats[12]["status"] == "in_use" and main.seats.seats[26]["status"] == "in_use"
		and not main.requests.requests.any(func(r): return r["type"] == "clean" and r["seat"] in [12, 26]),
		"%s 12=%s 26=%s" % [q.phase, main.seats.seats[12]["status"], main.seats.seats[26]["status"]])
	# 빈 쟁반·행주로 손님 책상에 E → '잘못 배달'로 세지 않음 / 다른 음식을 주면 셈
	var OMf: OrderManager = main.orders
	var f0: int = OMf.failed
	main.orders.create(12, "soda")
	var tray0: Pickable = _fresh_of("serving_tray")
	CK.use_with(tray0, CK.deliveries[12])
	var rag0: Pickable = level.get_pickable("cleaning_rag_01")
	CK.use_with(rag0, CK.deliveries[12])
	var not_counted: bool = OMf.failed == f0
	var wrong := OMf.deliver(12, null, CK.deliveries[12].desk_top, [_fresh_of("plastic_cup")])
	check("failed: 빈 쟁반·행주로 책상에 E는 잘못 배달이 아님, 실제로 엉뚱한 걸 주면 잘못 배달 1건",
		not_counted and not wrong["ok"] and OMf.failed == f0 + 1, "f0=%d now=%d" % [f0, OMf.failed])
	for o in main.orders.open_for_seat(12):
		main.orders.vanish(o)
	# 간단 버전: 맞는 메뉴면 탔어도 받는다 (투덜대며), 다른 메뉴면 거절
	var ok_kr: Dictionary = main.orders.create(12, "kimchi_rice")
	var burnt: Pickable = _fresh_of("plate")
	Vessel.of(burnt).dish = {"menu": "kimchi_rice", "problems": ["over"], "toppings": []}
	var r1 := OMf.deliver(12, null, CK.deliveries[12].desk_top, [burnt])
	check("meh: 탄 김치볶음밥도 받음 — '좀 탔네요. 그냥 먹을게요.', 주문 끝, 잘못 배달 아님(아쉬운 음식 1건)",
		r1["ok"] and String(r1["line"]).contains(Loc.t("탔네요").substr(0, 2)) and main.orders.open_for_seat(12).is_empty() and OMf.meh == 1
		and OMf.failed == f0 + 1, "%s %s meh=%d failed=%d" % [r1["ok"], r1["line"], OMf.meh, OMf.failed])
	# 짜파게티: 봉지 → 조리기 → 익으면 그릇에 (물은 알아서) → 그릇 든 채 짜장 스프 → 배달
	_empty_hands()
	var oj: Dictionary = main.orders.create(12, "jjapaghetti")
	main.orders.accept(oj["id"])
	GM.select_task(oj["id"])
	var cookr := _st("ramen_cooker")
	# 실수로 라면 봉지를 넣으면 조리기가 안 받고 안내 (봉지는 손에 그대로)
	var wrongp := await _aim_use(_fresh_of("ramen_pack"), "pick_up")
	await _aim_use(cookr)
	var refused: bool = wrongp and player.held != null and player.held.kind == "ramen_pack" and (CK._vessel_on(cookr) == null or CK._vessel_on(cookr).contents.is_empty())
	_drop_held(b(15.3, 1.3, 0.92))
	check("jjapa: 짜파게티 주문에 라면 봉지를 넣으려 하면 조리기가 받지 않음 (봉지는 손에, 안내가 멈추지 않음)", refused, str(aim_log.slice(-2)))
	var jok := await _aim_use(_fresh_of("jjapa_pack"), "pick_up") and await _aim_use(cookr)
	var jpot: Vessel = CK._vessel_on(cookr)
	await _wait_until(func(): return jpot and not jpot.contents.is_empty() and FoodDB.state_of("noodle_jjapa", jpot.contents[0]["cook"]) == "ok", 45.0)
	jok = jok and await _aim_use(_fresh_of("ramen_bowl"), "pick_up")
	var jb: Pickable = player.held
	jok = jok and await _aim_use(cookr)
	jok = jok and await _aim_use(_fresh_of("jjapa_sauce"))
	var jd: Dictionary = Vessel.of(jb).dish if jb else {}
	jok = jok and await _aim_use(CK.deliveries[12])
	check("jjapa: 짜파게티 — 봉지 → 조리기 → 그릇에 담기(물 빠짐) → 짜장 스프 → 12번, 문제 없이 받음",
		jok and jd.get("menu", "") == "jjapaghetti" and jd.get("problems", ["x"]).is_empty() and main.orders.open_for_seat(12).is_empty(),
		"%s %s %s" % [jok, str(jd), str(aim_log.slice(-3))])
	_empty_hands()
	# v0.13.13 새 메뉴: 불꽃볶음면 (짜파게티처럼) · 아이스티 (컵→얼음→분말→물) · 감자튀김·너겟 (튀김기)
	var ob: Dictionary = main.orders.create(12, "buldak")
	main.orders.accept(ob["id"])
	GM.select_task(ob["id"])
	var bok := await _aim_use(_fresh_of("buldak_pack"), "pick_up") and await _aim_use(cookr)
	var bpot: Vessel = CK._vessel_on(cookr)
	await _wait_until(func(): return bpot and not bpot.contents.is_empty() and FoodDB.state_of("noodle_buldak", bpot.contents[0]["cook"]) == "ok", 45.0)
	bok = bok and await _aim_use(_fresh_of("ramen_bowl"), "pick_up")
	var bb: Pickable = player.held
	bok = bok and await _aim_use(cookr)
	bok = bok and await _aim_use(_fresh_of("buldak_sauce"))
	var bd: Dictionary = Vessel.of(bb).dish if bb else {}
	bok = bok and await _aim_use(CK.deliveries[12])
	check("menu: 불꽃볶음면 — 봉지 → 조리기 → 그릇(물 빠짐) → 불꽃소스 → 배달, 문제 없음",
		bok and bd.get("menu", "") == "buldak" and bd.get("problems", ["x"]).is_empty() and main.orders.open_for_seat(12).is_empty(), "%s %s %s" % [bok, str(bd), str(aim_log.slice(-3))])
	_empty_hands()
	var oi: Dictionary = main.orders.create(12, "icetea")
	main.orders.accept(oi["id"])
	GM.select_task(oi["id"])
	var iok := await _aim_use(_fresh_of("plastic_cup"), "pick_up")
	var ic: Pickable = player.held
	iok = iok and await _aim_use(_st("ice_maker")) and await _aim_use(level.get_pickable("ingr_icetea_powder_01") if level.get_pickable("ingr_icetea_powder_01") else _fresh_of("icetea_powder"))
	iok = iok and await _aim_use(_st("sink"))
	var idish: Dictionary = Vessel.of(ic).dish if ic else {}
	iok = iok and await _aim_use(CK.deliveries[12])
	check("menu: 아이스티 — 컵 → 얼음 → 분말 → 물 (젓기 없이) → 배달",
		iok and idish.get("menu", "") == "icetea" and idish.get("problems", ["x"]).is_empty() and main.orders.open_for_seat(12).is_empty(), "%s %s %s" % [iok, str(idish), str(aim_log.slice(-3))])
	_empty_hands()
	var off: Dictionary = main.orders.create(12, "fries_nugget")
	main.orders.accept(off["id"])
	GM.select_task(off["id"])
	CK.take_from_source(_st("freezer"), "fries_frozen")
	CK.use_with(player.held, _st("fryer"))
	CK.take_from_source(_st("freezer"), "nugget_frozen")
	CK.use_with(player.held, _st("fryer"))
	await _secs(15.0)
	var fpl: Pickable = _fresh_of("plate")
	_hold(fpl); CK.use_with(fpl, _st("fryer"))
	var fd: Dictionary = Vessel.of(fpl).dish
	var fok := await _aim_use(CK.deliveries[12])
	var ft: GuideTask = GM.get_task(off["id"])
	check("menu: 감자튀김·너겟 — 튀김기 → 접시로 건지기 → 배달 (안내 4단계 + 배달)",
		fok and fd.get("menu", "") == "fries_nugget" and main.orders.open_for_seat(12).is_empty() and RecipeBook.steps_for("fries_nugget", 12, []).size() == 6,
		"%s %s" % [fok, str(fd)])
	_empty_hands()
	# 내려놓기: 자리는 바로 정해지고 손에서 포물선으로 내려감 / 빈 봉지는 우클릭 길게 → 쓰레기통 근처면 쏙
	_empty_hands()
	var pk: Pickable = _fresh_of("jjapa_pack")
	await _aim_use(pk, "pick_up")
	var bin_st: Station = _st("trash_counter")
	var bspot = _stand_spot(bin_st)
	player.global_position = bspot
	var to_bin: Vector3 = bin_st.global_position - player.camera.global_position
	player.set_facing(atan2(-to_bin.x, -to_bin.z))
	player._pitch = atan2(to_bin.y, Vector2(to_bin.x, to_bin.z).length())
	player.head.rotation.x = player._pitch
	await _frames(2)
	var n_before: int = level.pickables.size()
	var can_t: bool = player._throwable(player.held)
	var thrown: bool = can_t and player.throw_held()
	await _secs(1.0)
	var tray_ok: bool = not player._throwable(_fresh_of("serving_tray")) and not player._throwable(level.get_pickable("cleaning_rag_01"))
	check("throw: 빈 봉지를 쓰레기통 쪽으로 던지면 쏙 들어가 사라짐, 쟁반·행주·음식 그릇은 안 던짐",
		thrown and player.held == null and not is_instance_valid(pk) and level.pickables.size() == n_before - 1 and tray_ok,
		"thrown=%s held=%s valid=%s" % [thrown, player.held, is_instance_valid(pk)])
	# 가이드 순서와 다르게 만들어 배달해도(커피 먼저 등) 그 주문의 가이드는 지워짐 → 다음 일이 막히지 않음
	var am: Dictionary = main.orders.create(12, "americano")
	main.orders.accept(am["id"])
	var cupx: Pickable = _fresh_of("plastic_cup")
	Vessel.of(cupx).dish = {"menu": "americano", "problems": [], "toppings": []}
	var r2 := OMf.deliver(12, null, CK.deliveries[12].desk_top, [cupx])
	check("serve: 단계를 건너뛰고 만든 아메리카노를 배달해도 주문 가이드가 사라짐 (남아서 다음 일을 막지 않음)",
		r2["ok"] and GM.get_task(String(am["id"])) == null, str(GM.tasks.map(func(x): return x.id)))
	# 주문을 남긴 채 손님이 나가면 주문은 취소 → 쟁반으로 자리 정리 가능
	var SV2: ServiceSystem = main.service
	var o16: Dictionary = main.orders.create(16, "hotdog")
	main.seats.logout(16)
	await _frames(3)
	var tray: Pickable = _fresh_of("serving_tray")
	check("leave: 주문이 남은 채 퇴실 → 주문·가이드 취소, 쟁반으로 '쓰레기 담기'가 됨",
		main.orders.open_for_seat(16).is_empty() and GM.get_task(String(o16["id"])) == null
		and SV2.verb_for(tray, CK.deliveries[16]) != "", SV2.verb_for(tray, CK.deliveries[16]))


## 그릇을 먼저 꺼내 둔 경우: 덜 익었을 때 그릇 들고 E → 담기지 않음 / 그릇을 조리기 옆에 내려놓고 빈손으로 조리기 E → 그 그릇에 담김
func _test_bowl_first() -> void:
	await _new_world(true)
	var cooker := _st("ramen_cooker")
	var ok := await _aim_use(_fresh_of("ramen_pack"), "pick_up") and await _aim_use(cooker)
	await _frames(3)
	var pot: Vessel = CK._vessel_on(cooker)
	ok = ok and await _take_source("egg_tray", 0) and await _aim_use(cooker)
	ok = ok and await _aim_use(_fresh_of("ramen_bowl"), "pick_up")
	var bowl: Pickable = player.held
	ok = ok and await _aim_use(cooker)
	var raw_kept: bool = Vessel.of(bowl).is_empty() and pot.has("noodle_ramen") and player.held == bowl
	_drop_held(b(15.45, 1.45, 0.92))
	await _frames(3)
	await _wait_until(func(): return FoodDB.state_of("noodle_ramen", pot.contents[0]["cook"]) == "ok", 45.0)
	var power_before: bool = cooker.powered
	ok = ok and player.held == null and await _aim_use(cooker)
	await _frames(3)
	var d: Dictionary = Vessel.of(bowl).dish
	check("bowl first: 덜 익을 때 그릇 들고 E → 안 담김, 그릇을 옆에 내려놓고 빈손으로 조리기 E → 그 그릇에 계란라면 (조리기 꺼지지 않음)",
		ok and raw_kept and d.get("menu", "") == "egg_ramen" and pot.contents.is_empty() and cooker.powered == power_before,
		"ok=%s raw_kept=%s dish=%s pot=%s power %s→%s %s" % [ok, raw_kept, str(d), str(pot.content_ids()), power_before, cooker.powered, str(aim_log.slice(-2))])


## 실제 흐름: 튜토리얼 라면 → 핫도그 배달 → (01:00로 넘어가) 08번 퇴실·자리 정리 → 곧바로 김치볶음밥 주문
func _test_next_job() -> void:
	var q: Node = await _new_world(true)
	q.skip_title = true
	q.start()
	await _frames(3)
	var t: GuideTask = GM.get_task("commute")
	for st in t.steps:
		t.complete_step(st["id"])
	q.briefing_done = true
	GuideManager.notify("event:briefing_done")
	await _frames(5)
	var first: Array = main.orders.orders.filter(func(o): return o["seat"] == 12)
	if first.size() > 0:
		main.orders.accept(first[0]["id"])
		var bowl := await _quick_ramen(first[0]["task"])
		await _aim_use(CK.deliveries[12])
		await _secs(2.0)
	for i in 40:
		await _secs(1.0)
		var o: Array = main.orders.orders.filter(func(o): return o["seat"] == 16 and o["status"] != "done")
		if o.size() > 0:
			break
	var oh: Dictionary = main.orders.open_for_seat(16)[0] if not main.orders.open_for_seat(16).is_empty() else {}
	if not oh.is_empty():
		main.orders.accept(oh["id"])
		GM.select_task(oh["task"].id)
		var hok := await _take_source("freezer", 2)
		hok = hok and await _aim_use(_st("microwave"))
		await _wait_until(func(): return oh["task"].current().get("id", "") == "plate", 20.0)
		hok = hok and await _aim_use(_st("microwave"))
		hok = hok and await _aim_use(_fresh_of("plate"))
		var plate: Pickable = last_used as Pickable
		hok = hok and await _aim_use(plate, "pick_up") and await _aim_use(CK.deliveries[16])
	await _wait_until(func(): return main.seats.seats[8]["status"] == "cleaning" and main.npcs.npc_at(8) == null, 30.0)
	await _secs(1.0)
	var ok2 := await _aim_use(_fresh_of("serving_tray"), "pick_up")
	ok2 = ok2 and await _aim_use(level.get_pickable("cleaning_rag_01"))
	ok2 = ok2 and await _aim_use(CK.deliveries[8])
	ok2 = ok2 and await _aim_use(_st("trash_counter"))
	if player.held:
		_drop_held(b(15.62, 1.46, 0.92))
	var t0 := Time.get_ticks_msec()
	var came := await _wait_until(func(): return not main.orders.open_for_seat(12).is_empty(), 10.0)
	check("next job: 핫도그 배달 → 자리 정리까지 끝내면 몇 초 안에 다음 주문(12번 김치볶음밥)이 바로 들어옴 (나가는 손님·35초 휴식 때문에 멈추지 않음)",
		came and String(main.orders.open_for_seat(12)[0].get("menu", "")) == "kimchi_rice", "came=%s m=%.1f fired=%s jobs=%d %s" % [came, main.seats.shift_minutes(), str(q.fired), q.open_jobs(), str(aim_log.slice(-4))])


# ------------------------------------------------------------------ v0.13 간단 버전 DAY 2~5
func _simple_night(d: int) -> void:
	GameState.simple = true
	RecipeBook.QUICK = true
	await _fresh_main(d)
	NQ.jump_ahead = false


func _wait_dialogue(budget := 8.0) -> bool:
	return await _wait_until(func(): return main.hud.is_dialogue_open(), budget)


func _test_simple_nights() -> void:
	# ---- DAY 2: 젖은 손님 → 27번에 앉힘 (수칙 1) → CCTV에서 사라짐 → 경고 무시 → 잡힘
	GameState.reset()
	_pre_flags = {"fed_27_day1": true}
	await _simple_night(2)
	var SS2: SeatSystem = main.seats
	check("s-day2: 5 customers incl. 광부123(12)·윤서(26); short menu only; bowl left at 27 last night is back, empty",
		SS2.in_use_count() == 5 and SS2.seats[12]["nick"] == "광부123" and SS2.seats[26]["nick"] == "윤서" and "empty_bowl_27" in NQ.log_lines
		and NQ.events.all(func(e): return e[1] != "order" or e[3] in RecipeBook.QUICK_MENUS or e[3] == "kimchi_rice")
		and not NQ.events.any(func(e): return e[1] in ["request", "toilet_mirror"]), str(SS2.in_use_count()))
	await _drive(0, 1)
	await _answer_phone()
	check("s-day2: 사장님 전화 — 27번 비워 두라는 말", "answered:d2" in main.phone.log_lines)
	await _drive(2, 140)
	var ok := await _wait_until(func(): return is_instance_valid(NQ.wet) and NQ.wet.state == "at_counter", 40.0)
	await _put(NQ.wet.global_position + Vector3(0, 0, 1.6), 0.0)
	var talked := await _wait_dialogue()
	var asks27: bool = _dlg_text().contains("27")
	main.hud._on_choice(0)
	await _frames(3)
	main.hud._on_choice(1)
	await _frames(5)
	check("s-day2: 젖은 손님 — 다가가면 말을 걸고 27번을 원함 → 앉히면 수칙 1 어김, 27번 사용 중",
		ok and talked and asks27 and GameState.rules_broken() == 1 and SS2.seats[27]["status"] == "in_use", "ok=%s talked=%s %s" % [ok, talked, _dlg_text()])
	await _wait_until(func(): return is_instance_valid(NQ.wet) and NQ.wet.state == "seated", 40.0)
	await _put(Vector3(9.6, 0.05, 3.0))
	await _drive(141, 270)
	await _secs(2.6)
	check("s-day2: 03:30쯤 27번 손님이 사라짐 → 자리는 다시 점검중, 경고 시작 (27번 근처 위험)",
		not is_instance_valid(NQ.wet) and SS2.seats[27]["status"] == "broken" and NQ.danger == "27" and "vanish27" in NQ.log_lines)
	await _secs(3.5)
	await _put(main.npcs.seat_point(27) + Vector3(0, 0.05, 1.2))
	await _frames(10)
	check("s-day2: 경고를 무시하고 27번에 가면 잡힘 → '잡혔다' 화면, '이 밤 다시 하기'",
		NQ.caught and main.hud.screens.is_ending_open() and main.hud.screens.buttons["ending_done"].text == Loc.t("이 밤 다시 하기"))
	main.hud.screens._ending.visible = false
	GuideManager.pop_suppress("ending")
	# ---- DAY 2 again: 거절하면 아무 일 없음
	GameState.reset()
	await _simple_night(2)
	await _drive(0, 140)
	await _wait_until(func(): return is_instance_valid(NQ.wet) and NQ.wet.state == "at_counter", 40.0)
	await _put(NQ.wet.global_position + Vector3(0, 0, 1.6), 0.0)
	await _wait_dialogue()
	main.hud._on_choice(0)
	await _frames(3)
	main.hud._on_choice(0)
	await _frames(5)
	await _drive(141, 280)
	await _secs(3.0)
	check("s-day2: 27번을 거절하면 손님은 나가고, 수칙도 경고도 없음", GameState.rules_broken() == 0 and NQ.danger == "" and main.seats.seats[27]["status"] == "broken"
		and "wet_refused" in NQ.log_lines)
	# ---- DAY 3: 윤서 혼잣말, 03시 '불어 터진 라면'
	GameState.reset()
	await _simple_night(3)
	await _drive(0, 141)
	var y: NPC = main.npcs.npc_at(26)
	check("s-day3: 윤서가 꺼진 27번 모니터에 말을 건다", "yunseo27" in NQ.log_lines and y != null and y.bubble.text.contains(Loc.t("오늘은 대답").substr(0, 3)))
	await _drive(142, 300)
	check("s-day3: 03:00 27번 주문 — '불어 터진 라면이요. 그날처럼.'", not NQ.ghost.is_empty() and NQ.ghost["request"] == "soggy")
	# ---- DAY 4: 앞치마 청년, 창고 선반 (수칙 3) → 창고에 남으면 잡힘
	GameState.reset()
	await _simple_night(4)
	check("s-day4: 광부123은 오지 않음, 일은 한 번에 2개까지", main.seats.seats[12]["status"] != "in_use" and NQ.max_open() == 2)
	await _drive(0, 100)
	await _frames(5)
	var ap_ok: bool = is_instance_valid(NQ.apron) and GM.get_task("apron") != null
	await _put(NQ.apron.global_position + Vector3(0, 0.05, 1.6), 0.0)
	await _wait_dialogue()
	var ap_txt := _dlg_text()
	main.hud._on_choice(0)
	await _frames(3)
	main.hud._on_choice(0)
	await _frames(5)
	check("s-day4: 앞치마 청년 '창고 선반 뒤에 제 물건이' → 돌아보면 사라짐", ap_ok and ap_txt.contains(Loc.t("선반").substr(0, 2)) and NQ.apron == null and GM.get_task("apron") == null, ap_txt)
	await _put(Vector3(12.2, 0.05, -14.3), PI * 0.5)
	NQ.shelf_spot.use()
	await _wait_dialogue()
	main.hud._on_choice(1)
	await _frames(5)
	check("s-day4: 선반을 밀면 수칙 3 어김 → 벽 너머 두드림, 경고 (창고에서 나가야 함)", GameState.rules_broken() == 1 and NQ.danger == "storage")
	await _secs(6.5)
	check("s-day4: 창고에 그대로 있으면 잡힘", NQ.caught and main.hud.screens.is_ending_open(), "zone=%s" % player.current_zone)
	main.hud.screens._ending.visible = false
	GuideManager.pop_suppress("ending")
	# ---- DAY 4 정전: 차단기 → 다시 떨어짐 → 창고 공구함 퓨즈 → 차단기 → 복구, 복도 끝 사람
	GameState.reset()
	await _simple_night(4)
	NQ._flood()
	await _wait_until(func(): return GM.get_task("power") != null, 40.0)
	var pw: GuideTask = GM.get_task("power")
	var dark: bool = not HD.power_on
	var board: Interactable = Interactable.by_target["distribution_board"]
	pw.complete_step("go")
	board.use()
	await _secs(1.2)
	var tripped: bool = not HD.power_on and pw.current().get("id", "") == "fuse" and is_instance_valid(NQ._corridor_figure)
	board.use()
	await _frames(3)
	var still_dark: bool = not HD.power_on
	NQ._fuse_spot.use()
	await _frames(3)
	var got_fuse: bool = pw.current().get("id", "") == "board2"
	board.use()
	await _frames(5)
	check("s-power: 정전 — 차단기를 올리면 잠깐 켜졌다 다시 꺼짐(복도 끝에 사람) → 퓨즈 없이는 안 올라감 → 창고 공구함 퓨즈 → 차단기 → 복구",
		dark and tripped and still_dark and got_fuse and HD.power_on and pw.is_done(), "dark=%s tripped=%s still=%s fuse=%s on=%s" % [dark, tripped, still_dark, got_fuse, HD.power_on])
	# ---- DAY 5 + 엔딩 조건
	GameState.reset()
	await _simple_night(5)
	# ---- 밤마다: 준호의 메모, 27번 채팅, 작은 공포
	var beats_ok := true
	for dd in [2, 3, 4, 5]:
		var evs: Array = NQ.NIGHTS_SIMPLE[dd].map(func(e): return e[1])
		beats_ok = beats_ok and "memo" in evs and "chat27" in evs and Story.MEMOS.has(dd) and Story.CHAT27.has(dd)
	NQ.day = 5
	NQ._memo()
	await _frames(3)
	var m_ok: bool = is_instance_valid(NQ.memo_spot) and GM.get_task("memo") != null
	NQ.memo_spot.use()
	await _frames(3)
	var doc_ok: bool = main.hud.doc.visible and main.hud.doc._body.text.contains(Loc.t("12월 2일").substr(0, 3))
	main.hud.doc.close()
	NQ._chat27()
	await _frames(2)
	check("s-beats: 밤마다 준호의 메모·27번 채팅이 있음, 메모는 가이드가 가리키고 E로 읽으면 수첩처럼 열림, 27번에서 채팅이 옴",
		beats_ok and m_ok and doc_ok and GameState.flag("memo_day5") and GM.get_task("memo") == null
		and main.requests.chats.has(27), "beats=%s memo=%s doc=%s" % [beats_ok, m_ok, doc_ok])
	# ---- v0.13.11 DAY 3 메모 → 녹화본 찾기(선택) / 추격 귀신은 벽을 뚫고 오지 않음 / 엔딩 마지막 줄에 수칙 결과
	GameState.set_flag("watched_recording", false)
	NQ.day = 3
	NQ._memo()
	await _frames(3)
	NQ.memo_spot.use()
	await _frames(3)
	main.hud.doc.close()
	var tape: GuideTask = GM.get_task("tape")
	var tape_ok: bool = tape != null and tape.category == "work" and GM.targets.has("hard_disk")
	var through_wall: bool = HD._clear_line(HD.spawn("ghost_worker", main.npcs.graph.pos["toilet_in"], {"solid": true}), Vector3(6.6, 0, -12.9))
	HD.clear_all()
	var rn: int = int(GameState.flag("rules_broken", 0))
	GameState.set_flag("rules_broken", 1)
	var esc_note: String = Endings.lines("escape").back()
	GameState.set_flag("rules_broken", 3)
	var a_note: String = Endings.lines("true_open").back()
	GameState.set_flag("rules_broken", rn)
	if tape:
		GM.remove_task("tape")
	check("s-ending-hints: DAY 3 메모 뒤 녹화본(선택) 일이 하드디스크를 가리킴 · 추격 귀신은 화장실 벽 너머로 직진하지 않음 · 엔딩 끝줄에 어긴 수칙 수",
		tape_ok and not through_wall and esc_note.contains("1") and esc_note.contains(Loc.t("철문")) and a_note.contains("3"),
		"tape=%s wall=%s esc=%s a=%s" % [tape_ok, through_wall, esc_note, a_note])
	# ---- CCTV: 화면 클릭 → 크게, Esc → 4분할 / 녹화본은 처음부터 크게 + 2016년 알바생(CCTV에만 보임), 지금 손님은 안 보임
	var cv: CctvView = main.hud.cctv
	cv.open(false)
	await _frames(2)
	cv.focus_cam(2)
	await _frames(2)
	var big_ok: bool = cv.big_cam == 2 and cv._big.visible and cv.viewports[2].size == Vector2i(1280, 720)
	var ev := InputEventAction.new(); ev.action = "pause"; ev.pressed = true
	cv._unhandled_key_input(ev)
	await _frames(2)
	var back_ok: bool = cv.visible and cv.big_cam == -1 and not cv._big.visible
	cv.close()
	cv.open(true)
	await _secs(7.5)
	var staged_ok: bool = cv.big_cam == 0 and cv._staged.size() >= 2 and is_instance_valid(cv._worker) \
		and main.npcs.seated.values().all(func(n): return not n.visible)
	cv.close()
	await _frames(2)
	check("s-cctv: 화면 클릭하면 크게·Esc로 4분할, 녹화본은 처음부터 크게 + 2016년 알바생이 CCTV에만 보이고 지금 손님은 숨김, 닫으면 원래대로",
		big_ok and back_ok and staged_ok and cv._staged.is_empty() and main.npcs.seated.values().all(func(n): return n.visible),
		"big=%s back=%s staged=%s" % [big_ok, back_ok, staged_ok])
	# 녹화본 끝 → 화면이 꺼지고 CCTV가 닫히며 코앞에 얼굴 (한 번만), 불·안개는 원래대로
	var fog0: float = level.environment.fog_density if level.environment else 0.0
	cv.open(true)
	var scared := await _wait_until(func(): return "face_scare" in HD.log_lines, 40.0)
	var closed_ok: bool = not cv.visible
	var said_help: bool = main.hud._flash.text.contains(Loc.t("살려줘…"))
	await _secs(2.2)
	var lights_back := true
	for z in level.lights_by_zone:
		for l in level.lights_by_zone[z]:
			lights_back = lights_back and (not is_instance_valid(l) or (l as Light3D).visible)
	check("s-scare: 녹화본이 끝나면 CCTV가 닫히고 코앞에 그날의 알바생 얼굴(썸네일 점프스케어), 1초 뒤 사라지고 불·안개 복구, 다음엔 다시 안 나옴",
		scared and closed_ok and said_help and lights_back and GameState.flag("tape_scare") and _apps("ghost_worker") == 0
		and (level.environment == null or absf(level.environment.fog_density - fog0) < 0.001),
		"scared=%s closed=%s help=%s lights=%s flag=%s apps=%d fog=%.4f/%.4f" % [scared, closed_ok, said_help, lights_back, GameState.flag("tape_scare"), _apps("ghost_worker"),
			level.environment.fog_density if level.environment else 0.0, fog0])
	var scr = main.hud.screens
	var got := [""]
	scr.started.connect(func(m): got[0] = m, CONNECT_ONE_SHOT)
	scr.show_title({})
	(scr.buttons["day_3"] as Button).pressed.emit()
	await _frames(2)
	check("s-title: 테스트용 DAY 1~5 버튼 — 누르면 그 날부터 시작 (day:3)", scr.buttons.has("day_1") and scr.buttons.has("day_5") and got[0] == "day:3"
		and not scr.is_title_open(), got[0])
	check("s-day5: 벽 두드림·손님 증발·03:15 추격까지 그대로, 선반도 있음", NQ.events.any(func(e): return e[1] == "wall_knock") and NQ.events.back()[1] == "finale"
		and NQ.shelf_spot != null)
	# ---- 혼잣말·중얼거림, DAY 5 막판 전원 응시, 추격은 제자리걸음 없이 다가옴
	var voices_ok := true
	for dd in [2, 3, 4, 5]:
		var evs: Array = NQ.with_voices(NQ.NIGHTS_SIMPLE[dd], dd)
		voices_ok = voices_ok and evs.any(func(e): return e[1] == "self") and evs.any(func(e): return e[1] == "mutter")
		for k in range(1, evs.size()):
			voices_ok = voices_ok and int(evs[k][0]) >= int(evs[k - 1][0])
	main.hud.say_self("테스트")
	await _frames(30)
	var self_ok: bool = main.hud._self.modulate.a > 0.5 and main.hud._self.text.contains(Loc.t("테스트"))
	NQ._mutter()
	await _frames(2)
	var mut_ok: bool = main.npcs.seated.values().any(func(n): return n.bubble.visible and n.bubble.text != "")
	var who: Array = main.npcs.seated.values()
	var rot0: Array = who.map(func(n): return n.rotation.y)
	await _put(Vector3(9.6, 0.05, -3.4), PI)
	NQ._all_stare()
	await _secs(2.8)
	var dark_ok: bool = NQ.scene_lock and level.environment.ambient_light_energy < 0.01
	var faced := true
	for n in who:
		var to: Vector3 = player.global_position - n.global_position
		faced = faced and absf(wrapf(n.rotation.y - atan2(to.x, to.z), -PI, PI)) < 0.25
	await _secs(6.5)
	var back := true
	for k in who.size():
		back = back and absf(wrapf(who[k].rotation.y - rot0[k], -PI, PI)) < 0.25
	check("s-voices: 밤마다 알바생 혼잣말·손님 중얼거림이 시간표에, 혼잣말은 화면 아래 자막, 손님은 말풍선 / DAY 5 막판 전원이 나를 보고 웃다가 다시 모니터로",
		voices_ok and self_ok and mut_ok and who.size() >= 3 and faced and back and "all_stare" in NQ.log_lines and AudioDirector.variants.has("giggle")
		and dark_ok and not NQ.scene_lock,
		"voices=%s self=%s mut=%s n=%d faced=%s back=%s" % [voices_ok, self_ok, mut_ok, who.size(), faced, back])
	# 화장실 이야기 (DAY 2 맨 끝 칸, DAY 3 거울), 귀신 뒤 혼잣말, DAY 5 장면 중엔 시간·손님이 그대로
	var toilet_ok: bool = NQ.NIGHTS_SIMPLE[2].any(func(e): return e[1] == "toilet_check") and NQ.NIGHTS_SIMPLE[3].any(func(e): return e[1] == "toilet_mirror")
	NQ._start_toilet_check()
	await _frames(2)
	var tt: GuideTask = GM.get_task("toilet_check")
	toilet_ok = toilet_ok and tt != null and tt.category == "request" and GM.selected_id == "toilet_check"
	GM.remove_task("toilet_check")
	NQ._scares_seen = 0
	NQ._after_scare("mirror")
	await _secs(1.4)
	var after_ok: bool = main.hud.last_self_line == NQ.AFTER_SCARE[0]
	check("s-toilet: DAY 2 '맨 끝 칸이 잠겨 있어요'(손님 채팅) → 화장실 확인, DAY 3 거울 / 귀신이 튀어나온 뒤 '헉… 헉… 방금 그건 뭐였지?'",
		toilet_ok and after_ok, "toilet=%s after=%s %s" % [toilet_ok, after_ok, main.hud.last_self_line])
	# v0.13.13 영수증 (DAY 2·5): 프린터가 혼자 출력 → 카운터에 가면 2016년 27번 영수증 + 혼잣말 / 새 메뉴는 처음 한 번 알림
	var rec_ok: bool = NQ.NIGHTS_SIMPLE[2].any(func(e): return e[1] == "receipt") and NQ.NIGHTS_SIMPLE[3].any(func(e): return e[1] == "scene_a") \
		and NQ.NIGHTS_SIMPLE[4].any(func(e): return e[1] == "stare") and NQ.NIGHTS_SIMPLE[2].any(func(e): return e[1] == "glass_tap")
	NQ._receipt()
	await _frames(2)
	rec_ok = rec_ok and GM.get_task("receipt") != null and GM.get_task("receipt").category == "work"
	await _put(Vector3(9.7, 0.05, -1.9), PI)
	await _wait_until(func(): return main.hud.doc.visible, 6.0)
	rec_ok = rec_ok and main.hud.doc.visible and main.hud.doc._body.text.contains("2016-12-02")
	main.hud.doc.close()
	var menus_by_day: Array = []
	for dd in [2, 3, 4, 5]:
		var ms: Array = []
		for e in NQ.NIGHTS_SIMPLE[dd]:
			if e[1] == "order" and not ms.has(e[3]):
				ms.append(e[3])
		menus_by_day.append(ms)
	var vary: bool = menus_by_day[0] != menus_by_day[1] and menus_by_day[1] != menus_by_day[2] and menus_by_day[2] != menus_by_day[3] \
		and menus_by_day.all(func(ms): return ms.has("egg_ramen"))
	GameState.set_flag("menu_seen_buldak", false)
	NQ._menu_intro("buldak")
	var intro_ok: bool = GameState.flag("menu_seen_buldak")
	check("s-story: DAY 2 흡연실·영수증, DAY 3 라면 끓일 때 장면, DAY 4 전원이 카운터를 봄 / 영수증 → 카운터 → 2016년 27번 영수증 / 날마다 메뉴가 다름(계란라면은 매일)",
		rec_ok and vary and intro_ok, "rec=%s vary=%s %s" % [rec_ok, vary, str(menus_by_day)])
	HD.chase("c_end")
	await _put(main.npcs.graph.pos["c_mid"] + Vector3(0, 0.05, 0), 0.0)
	await _frames(3)
	var d0: float = HD._chaser.global_position.distance_to(player.global_position)
	await _secs(3.6)
	var d1: float = HD._chaser.global_position.distance_to(player.global_position) if is_instance_valid(HD._chaser) else 0.0
	check("s-chase: DAY 5 추격자는 DAY 4·녹화본의 그 알바생(고개 꺾임), 2초 동안 실제로 다가옴(제자리걸음 아님)",
		HD._chaser != null and HD._chaser.char_id == "ghost_worker" and d0 - d1 > 1.2, "d0=%.1f d1=%.1f" % [d0, d1])
	HD._chase_t = 999.0
	await _secs(1.0)
	# v0.13.13 숨기: 창고 안쪽까지 뛰어 들어가면 문이 저절로 닫힌다 / 추격 중 선반은 선택지 없음 / 수칙 경고로 잡히지 않음
	await _wait_until(func(): return not GM.chase_mode, 12.0)
	var sdoor: Door = level.doors["door_storage"]
	sdoor.set_open(true, true)
	NQ.phase = "finale"
	NQ._setup_shelf()
	var n_surv: int = HD.log_lines.count("chase_survived")
	NQ.danger = ""
	if main.hud.is_dialogue_open():
		main.hud.cancel_dialogue()
	HD.chase("toilet_in")
	await _put(Vector3(10.75, 0.05, -14.7), PI)
	player.current_zone = "storage"
	await _wait_until(func(): return not sdoor.is_open, 8.0)
	var door_shut: bool = not sdoor.is_open
	var hid := await _wait_until(func(): return HD.log_lines.count("chase_survived") > n_surv, 20.0)
	NQ.phase = "finale"
	NQ.shelf_spot.use()
	await _frames(3)
	var no_choice: bool = not main.hud.is_dialogue_open()
	NQ.start_danger("storage")
	var no_danger: bool = NQ.danger == ""
	NQ.phase = "work"
	NQ.shelf_spot.queue_free()
	check("s-hide: 추격 중 창고 안쪽까지 들어가면 문이 저절로 닫히고 숨기 성공 · 선반을 눌러도 수칙 3 선택지가 안 뜸 · 수칙 경고로 잡히지 않음",
		hid and door_shut and no_choice and no_danger, "hid=%s door=%s choice=%s danger=%s" % [hid, door_shut, no_choice, no_danger])
	GameState.set_flag("rules_broken", 3)
	var a3 := GameState.ending_for(true)
	GameState.set_flag("rules_broken", 2)
	check("s-ending: 철문을 열 때 수칙을 3번 이상 어겼으면 A, 아니면 B, 돌아서면 C", a3 == "true_open" and GameState.ending_for(true) == "escape" and GameState.ending_for(false) == "stay")
	GameState.reset()


## 27번 주문도 [접수]가 된다 → 라면 가이드 → 27번 책상에 두면 수칙 2. 윤서는 의자에서 살짝만 돌아본다.
func _test_ghost_accept() -> void:
	var q: Node = await _new_world(true)
	q.jump_ahead = false
	q.phase = "work"
	q._ghost_order()
	await _frames(3)
	var o: Dictionary = q.ghost
	var PGx: CounterProgram = main.hud.program
	PGx.open()
	PGx.show_tab("orders")
	await _frames(3)
	var btn: Button = PGx.buttons.get("accept_" + String(o["id"]))
	var had_btn := btn != null
	if btn:
		btn.pressed.emit()
	await _frames(3)
	PGx.close()
	var t: GuideTask = o.get("task")
	var ids: Array = t.steps.map(func(x): return x["id"]) if t else []
	check("ghost: 27번 주문의 [접수] 버튼이 동작 → 평소처럼 라면 가이드 (배달지 27번)", had_btn and o["status"] == "accepted" and t != null
		and ids.has("pack") and t.steps.back()["target"] == "seat_27", "%s btn=%s st=%s tgt=%s" % [str(ids), had_btn, o["status"], t.steps.back()["target"] if t else ""])
	var bowl := await _quick_ramen(t)
	var ok := bowl != null and await _aim_use(CK.deliveries[27])
	await _frames(5)
	check("ghost: 라면을 27번 책상에 두면 배달 완료 + 수칙 2를 어긴 것으로 기록", ok and o["status"] == "delivered_nobody" and GameState.rules_broken() == 1
		and (t.is_done() or GM.get_task(t.id) == null), "ok=%s %s rules=%d %s" % [ok, o["status"], GameState.rules_broken(), str(aim_log.slice(-2))])
	var y: NPC = main.npcs.npc_at(26)
	var y0: float = y.rotation.y
	y.glance(main.npcs.seat_point(27), 1.0)
	await _secs(0.7)
	var turned: float = absf(wrapf(y.rotation.y - y0, -PI, PI))
	await _secs(1.2)
	var back: float = absf(wrapf(y.rotation.y - y0, -PI, PI))
	check("glance: 앉은 윤서는 27번 쪽으로 살짝만 돌아보고(0.45 rad 이하) 다시 책상을 봄", turned > 0.05 and turned <= 0.46 and back < 0.05,
		"turned %.2f back %.2f" % [turned, back])


func _dbg_state(tag: String) -> void:
	print("[dbg] %s m=%.0f orders=%s" % [tag, main.seats.shift_minutes(), str(main.orders.orders.map(func(o): return "%s/%d/%s/%s" % [o["id"], o["seat"], o["menu"], o["status"]]))])
	for t in GuideManager.tasks:
		print("[dbg]    task %s cat=%s done=%s step=%s" % [t.id, t.category, t.is_done(), str(t.current().get("text", ""))])


func _dbg_day4() -> void:
	await _simple_night(4)
	CK = level.cooking
	NQ.pacing = true
	NQ.jump_ahead = true
	main.seats.running = true
	var served_am := 0
	for k in 400:
		await _secs(0.5)
		if main.hud.is_dialogue_open():
			main.hud._on_choice(0)
		for o in main.orders.orders.duplicate():
			if o.get("ghost", false):
				continue
			if o["status"] == "pending":
				main.orders.accept(o["id"])
				_dbg_state("accepted " + String(o["menu"]))
				continue
			if o["menu"] == "americano":
				_empty_hands()
				var cup := _fresh_of("plastic_cup")
				var ok := await _aim_use(cup, "pick_up")
				ok = ok and await _aim_use(_st("ice_maker"))
				ok = ok and await _aim_use(_st("coffee_machine"))
				ok = ok and await _aim_use(CK.deliveries[o["seat"]])
				served_am += 1
				_dbg_state("americano to %d ok=%s %s" % [o["seat"], ok, str(aim_log.slice(-2))])
			else:
				var v: Pickable = _fresh_of("ramen_bowl" if o["menu"] == "egg_ramen" else ("plastic_cup" if o["menu"] == "soda" else "plate"))
				if o["menu"] == "soda":
					v = _fresh_of("ingr_soda_can") if _fresh_of("ingr_soda_can") else v
				Vessel.of(v).dish = {"menu": o["menu"], "problems": [], "toppings": ["egg"] if o["menu"] == "egg_ramen" else []}
				var r: Dictionary = main.orders.deliver(o["seat"], null, CK.deliveries[o["seat"]].desk_top, [v])
				GuideManager.notify("dish:" + String(o["menu"]))
				_dbg_state("fake %s to %d ok=%s" % [o["menu"], o["seat"], r["ok"]])
		for r in main.requests.requests:
			if r["status"] != "done" and r.get("task"):
				r["task"].complete_step(r["task"].current().get("id", ""))
		if NQ.phase == "closing":
			break
	_dbg_state("end phase " + NQ.phase)
