extends Node
## Screenshot helper (needs a display, e.g. xvfb-run):
##   godot --path game --rendering-driver opengl3 res://tools/capture.tscn -- --no-quest
## Sets up a few Phase 5 situations and saves PNGs to renders/godot_*.png.

var main: Node3D


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--looks="):
			await _looks(a.trim_prefix("--looks="))
			get_tree().quit()
			return
	if "--tape" in OS.get_cmdline_user_args():
		while not main.npcs.ready_done:
			await get_tree().process_frame
		main.seats.running = false
		var o := ProjectSettings.globalize_path("res://").path_join("../renders")
		main.hud.cctv.open(false)
		await _wait(1.0)
		await _shot(o.path_join("v0133_cctv_grid.png"))
		main.hud.cctv.close()
		main.hud.cctv.open(true)
		await _wait(1.5)
		await _shot(o.path_join("v0137_tape_0302.png"))
		await _wait(5.0)
		await _shot(o.path_join("v01312_tape_walk1.png"))
		await _wait(4.0)
		await _shot(o.path_join("v01312_tape_arrive.png"))
		await _wait(2.6)
		await _shot(o.path_join("v01312_tape_serve.png"))
		get_tree().quit()
		return
		await _wait(1.0)
		for a in main.hud.cctv._staged:
			print("staged ", a.global_position, " layers ", a.model.find_children("*", "MeshInstance3D", true, false).map(func(m): return m.layers).slice(0, 2))
		var cam0: Camera3D = main.hud.cctv.cameras[0]
		for a in main.hud.cctv._staged:
			print("proj ", cam0.unproject_position(a.global_position + Vector3.UP), " behind ", cam0.is_position_behind(a.global_position), " vis ", a.visible, " model ", a.model != null)
		print("cam ", main.hud.cctv.cameras[0].global_position, " seat27 ", main.npcs.seat_point(27), " path ", main.npcs.graph.path("counter_front", "seat_27").size())
		await _shot(o.path_join("v0133_cctv_tape1.png"))
		await _wait(2.0)
		await _shot(o.path_join("v0137_tape_0313.png"))
		await _wait(3.4)
		await _shot(o.path_join("v0137_tape_0314.png"))
		get_tree().quit()
		return
	if "--blackout" in OS.get_cmdline_user_args():
		GameState.simple = true
		var q4 := await _night(4)
		main.horror.power_cut()
		var pp: Player = main.player
		_place(pp, Vector3(12.0, 0.0, -4.6), 0.0, -6.0)
		pp.flashlight.visible = true
		main.hud.visible = false
		await _wait(1.0)
		await _shot(ProjectSettings.globalize_path("res://").path_join("../renders/v01310_blackout.png"))
		get_tree().quit()
		return
	if "--ending" in OS.get_cmdline_user_args():
		GameState.simple = true
		var q5e := await _night(5)
		var pp: Player = main.player
		await main.horror.reveal_hidden_exit()
		q5e.setup_exit()
		var door: Door = main.level.doors.get("door_emergency")
		print("leaf ", door.leaf.global_position, " basis z ", door.leaf.global_transform.basis.z)
		_place(pp, Vector3(15.7, 0.0, -14.2), 0.0, -2.0)
		pp.look_at_point(door.leaf.global_position) if pp.has_method("look_at_point") else null
		main.hud.visible = false
		q5e.test_mode = true
		q5e.play_ending("true_open")
		for i in 6:
			await _wait(0.8)
			await _shot(ProjectSettings.globalize_path("res://").path_join("../renders/end_%d.png" % i))
		get_tree().quit()
		return
	if "--toilet" in OS.get_cmdline_user_args():
		GameState.simple = true
		var q2t := await _night(2)
		var pt: Player = main.player
		q2t.phase = "work"
		q2t._start_toilet_check()
		_place(pt, Vector3(3.9, 0.0, -14.4), PI * 0.82, -6.0)
		pt.current_zone = "toilet"
		main.hud.visible = true
		await _wait(0.8)
		await _shot(ProjectSettings.globalize_path("res://").path_join("../renders/v01312_toilet_stalls.png"))
		(Interactable.by_target["stall_1"] as Door).use()
		await _wait(1.2)
		await _shot(ProjectSettings.globalize_path("res://").path_join("../renders/v01312_toilet_open1.png"))
		_place(pt, Vector3(1.8, 0.0, -15.3), 0.0, -4.0)
		await _wait(0.6)
		await _shot(ProjectSettings.globalize_path("res://").path_join("../renders/v01312_toilet_mirror.png"))
		print("stall3 locked=", (Interactable.by_target["stall_3"] as Door).locked)
		get_tree().quit()
		return
	if "--chase" in OS.get_cmdline_user_args():
		GameState.simple = true
		var q5c := await _night(5)
		var pp: Player = main.player
		_place(pp, Vector3(6.6, 0.0, -12.9), PI / 2.0, -4.0)
		pp.current_zone = "corridor"
		main.hud.visible = true
		main.horror.chase("toilet_in")
		for i in 5:
			await _wait(0.9)
			await _shot(ProjectSettings.globalize_path("res://").path_join("../renders/chase_%d.png" % i))
			print("chaser ", main.horror._chaser.global_position if is_instance_valid(main.horror._chaser) else "-")
		get_tree().quit()
		return
	if "--stare" in OS.get_cmdline_user_args():
		GameState.simple = true
		var q5 := await _night(5)
		var pp: Player = main.player
		_place(pp, Vector3(11.6, 0.0, -5.3), 0.15, -6.0)
		main.hud.visible = true
		main.hud.visible = false
		await _wait(0.5)
		for n in main.npcs.seated.values():
			print("seated ", n.seat, " ", n.global_position)
		q5._all_stare()
		await _wait(3.2)
		await _shot(ProjectSettings.globalize_path("res://").path_join("../renders/v0139_stare.png"))
		get_tree().quit()
		return
	if "--jjapa" in OS.get_cmdline_user_args():
		while not main.npcs.ready_done:
			await get_tree().process_frame
		main.seats.running = false
		var dp: DeliveryPoint = main.level.cooking.deliveries[5]
		var top: Vector3 = dp.desk_top
		var cv := []
		for k in 2:
			var bw: Pickable = null
			for pk in main.level.pickables:
				if pk.kind == "ramen_bowl" and not pk in cv:
					bw = pk
					break
			cv.append(bw)
			bw.drop_at(top + Vector3(-0.12 + 0.24 * k, 0.0, 0.05), 0.0)
			var v := Vessel.of(bw)
			v.add("noodle_jjapa")
			v.contents[0]["cook"] = 60.0
			if k == 1:
				v.add("jjapa_sauce")
			v._refresh()
		var pp: Player = main.player
		pp.global_position = Vector3(top.x, top.y - 1.35, top.z + 0.7)
		pp.set_facing(0.0)
		pp._pitch = deg_to_rad(-30)
		pp.head.rotation.x = pp._pitch
		main.hud.visible = false
		await _wait(1.0)
		await _shot(ProjectSettings.globalize_path("res://").path_join("../renders/v0139_jjapa.png"))
		get_tree().quit()
		return
	if "--scare" in OS.get_cmdline_user_args():
		while not main.npcs.ready_done:
			await get_tree().process_frame
		main.seats.running = false
		var pp: Player = main.player
		_place(pp, Vector3(9.0, 0.0, -1.95), 0.35, -5.0)
		main.hud.visible = false
		await _wait(0.8)
		main.horror.face_scare()
		await _wait(0.35)
		await _shot(ProjectSettings.globalize_path("res://").path_join("../renders/v0137_face_scare.png"))
		get_tree().quit()
		return
	if "--title" in OS.get_cmdline_user_args():
		main.hud.screens.show_title({"day": 2})
		await _wait(0.8)
		await _shot(ProjectSettings.globalize_path("res://").path_join("../renders/v0133_title.png"))
		get_tree().quit()
		return
	if "--memos" in OS.get_cmdline_user_args():
		await _memos()
		get_tree().quit()
		return
	if "--targets" in OS.get_cmdline_user_args():
		while not main.npcs.ready_done:
			await get_tree().process_frame
		for t in ["counter_pc", "ramen_shelf", "cctv", "storage", "desk_phone", "door_storage", "counter", "work_notebook", "bowl_shelf", "trash_counter", "egg_tray"]:
			print("T ", t, " ", GuideManager.target_position(t) if GuideManager.has_target(t) else "none")
		get_tree().quit()
		return
	if "--drinks" in OS.get_cmdline_user_args():
		await _drinks()
		get_tree().quit()
		return
	if "--commute" in OS.get_cmdline_user_args():
		await _commute()
		get_tree().quit()
		return
	if "--steam" in OS.get_cmdline_user_args():
		await _steam()
		get_tree().quit()
		return
	if "--fixes" in OS.get_cmdline_user_args():
		await _fixes()
		get_tree().quit()
		return
	if "--phase9" in OS.get_cmdline_user_args():
		await _phase9()
		get_tree().quit()
		return
	if "--phase8" in OS.get_cmdline_user_args():
		await _phase8()
		get_tree().quit()
		return
	if "--phase7" in OS.get_cmdline_user_args():
		await _phase7()
		get_tree().quit()
		return
	main.seats.running = false
	while not main.npcs.ready_done:
		await get_tree().process_frame
	main.npcs.spawn_boss()
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	DirAccess.make_dir_recursive_absolute(out)
	var p: Player = main.player
	GuideManager.set_tutorial(true)
	# a busy moment of the first night
	main.seats.seats[33]["remain"] = 6.0
	main.seats.advance(0.0)
	main.orders.create(12, "egg_ramen", [], "no_break", true)
	main.orders.create(16, "jjapaghetti", ["cheese"])
	var rm: Dictionary = main.requests.create("mouse", 8)
	main.requests.create("topup", 33)
	main.requests.reply(rm, 0)
	main.requests.create("reboot", 19)
	# 1) counter view in the hall (3D)
	_place(p, Vector3(9.6, 0.0, -1.95), 0.0, -14.0)
	await _wait(1.2)
	await _shot(out.path_join("godot_01_counter_view.png"))
	# 2) program: seats
	main.hud.program.open()
	main.hud.program.selected_seat = 33
	main.hud.program.show_tab("seats")
	await _wait(0.6)
	await _shot(out.path_join("godot_02_program_seats.png"))
	GuideManager.select_task(main.orders.orders[0]["id"])
	main.hud.program.show_tab("orders")
	await _wait(0.4)
	await _shot(out.path_join("godot_03_program_orders.png"))
	var rt: Dictionary = main.requests.find("topup", 33)
	GuideManager.select_task(rt["id"])
	main.hud.program.chat_seat = 33
	main.hud.program.show_tab("chat")
	await _wait(0.4)
	await _shot(out.path_join("godot_04_program_chat.png"))
	main.hud.program.show_tab("sales")
	await _wait(0.3)
	await _shot(out.path_join("godot_04b_program_sales.png"))
	main.hud.program.close()
	# 3) at seat 08 with the spare mouse in hand, guide pointing at the broken mouse
	GuideManager.select_task(rm["id"])
	var spare: Pickable = main.level.get_pickable("spare_mouse")
	p.held = spare
	spare.take(p.hand)
	var m8: Vector3 = main.level.scene.find_child("mouse_08", true, false).global_position
	_place(p, m8 + Vector3(-0.3, -0.75, 1.15), deg_to_rad(-10.0), -38.0)
	await _wait(1.0)
	await _shot(out.path_join("godot_05_mouse_swap.png"))
	# 4) a customer left seat 15: trash on the desk, clean job guided
	p.held = null
	spare.drop_at(spare.home_parent.global_position if false else main.level.cooking.deliveries[30].desk_top, 0.0)
	main.seats.logout(15)
	GuideManager.select_task(main.requests.find("clean", 15)["id"])
	GuideManager.notify("pickup:serving_tray")
	var d15: Vector3 = main.level.cooking.deliveries[15].desk_top
	_place(p, d15 + Vector3(0.0, -0.75, 0.95), 0.0, -45.0)
	p.flashlight.visible = true
	await _wait(1.0)
	await _shot(out.path_join("godot_06_seat_cleaning.png"))
	# 5) Phase 6 — people: seated customers, a walk-in at the counter, 김 사장
	p.flashlight.visible = false
	var walker: NPC = await main.npcs.walk_in("cust_late_m", 3)
	_place(p, Vector3(9.6, 0.0, -1.8), 0.0, -6.0)
	await _wait(1.0)
	await _shot(out.path_join("godot_07_walkin_counter.png"))
	_place(p, Vector3(9.35, 0.0, -8.35), deg_to_rad(68.0), -12.0)
	main.npcs.npc_at(12).say("여기 라면 진짜 맛있어요.", 30.0)
	await _wait(1.0)
	await _shot(out.path_join("godot_08_seated_customers.png"))
	var s8: Vector3 = main.npcs.seat_point(8)
	main.requests.create("keyboard", 8)
	_place(p, Vector3(s8.x + 1.3, 0.0, s8.z + 1.3), deg_to_rad(40.0), -14.0)
	await _wait(1.2)
	await _shot(out.path_join("godot_09_customer_calls.png"))
	var boss: NPC = main.npcs.boss
	_place(p, Vector3(9.0, 0.0, -4.3), deg_to_rad(180.0), -9.0)
	boss.face(p.global_position - boss.global_position, true)
	boss.play("talk", 0.0)
	boss.say("27번은 건드리지 마. 고장이라니까.", 30.0)
	await _wait(0.8)
	await _shot(out.path_join("godot_10_boss.png"))
	get_tree().quit()


func _place(p: Player, pos: Vector3, yaw: float, pitch_deg: float) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.set_facing(yaw)
	p._pitch = deg_to_rad(pitch_deg)
	p.head.rotation.x = p._pitch


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


## DAY 1 screens: title, day card, 27번 order in the program, toilet stalls, day summary.
func _phase7() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	while not main.npcs.ready_done:
		await get_tree().process_frame
	main.seats.running = false
	var p: Player = main.player
	var hud: HUD = main.hud
	_place(p, Vector3(1.5, 3.4, 8.2), deg_to_rad(180.0), 4.0)    # street, looking at the sign & stairs
	hud.screens.show_title()
	await _wait(1.5)
	await _shot(out.path_join("godot_11_title.png"))
	hud.screens.buttons["start"].pressed.emit()
	hud.screens.show_day_card("DAY 1", "11월 28일 금요일 · 밤 9시 55분 · 비", 30.0)
	await _wait(0.8)
	await _shot(out.path_join("godot_12_day_card.png"))
	hud.screens._card.visible = false
	var q: Node = preload("res://scripts/quests/day1_intro.gd").new()
	q.hud = hud; q.orders = main.orders; q.requests = main.requests; q.seats = main.seats; q.npcs = main.npcs; q.level = main.level
	q.skip_title = true
	q.fast_tutorial = true
	main.add_child(q)
	q.start()
	await _wait(0.3)
	q.phase = "work"
	main.seats.clock = float(SeatSystem.SHIFT_START + 299)
	for i in q.EVENTS.size():
		if q.EVENTS[i][0] < 300:
			q.fired.append(i)
	main.seats.clock += 1.0
	await _wait(0.5)
	_place(p, Vector3(9.6, 0.0, -1.95), 0.0, -14.0)
	hud.program.open()
	hud.program.show_tab("orders")
	await _wait(1.0)
	await _shot(out.path_join("godot_13_ghost_order.png"))
	hud.program.close()
	# toilet round at 02:00
	var st3: Node3D = Interactable.by_target["stall_3"]
	_place(p, Vector3(1.6, 0.0, -14.05), 0.0, -4.0)
	p.flashlight.visible = true
	GuideManager.add_task(q.task_toilet_check(), true)
	GuideManager.notify("zone:toilet")
	GuideManager.notify("interact:stall_1")
	GuideManager.notify("interact:stall_2")
	await _wait(1.0)
	await _shot(out.path_join("godot_14_toilet_round.png"))
	p.flashlight.visible = false
	# 06:00 close and summary
	q._begin_closing()
	hud.program.open()
	await _wait(0.6)
	await _shot(out.path_join("godot_15_close_day.png"))
	hud.program.buttons["close_day"].pressed.emit()
	await _wait(1.0)
	await _shot(out.path_join("godot_16_day_summary.png"))


func _night(d: int) -> Node:
	if is_instance_valid(main):
		main.queue_free()
	await _wait(0.3)
	GuideManager.clear()
	GameState.reset()
	GameState.day = d
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	while not main.npcs.ready_done:
		await get_tree().process_frame
	main.seats.running = false
	var q: Node = preload("res://scripts/quests/night.gd").new()
	q.hud = main.hud; q.orders = main.orders; q.requests = main.requests; q.seats = main.seats
	q.npcs = main.npcs; q.level = main.level; q.horror = main.horror; q.phone = main.phone
	q.test_mode = true
	main.add_child(q)
	q.start()
	main.hud.screens._card.visible = false
	await _wait(0.2)
	q.phase = "work"
	GuideManager.clear()
	return q


## DAY 2~5 moments.
func _phase8() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	# DAY 2 — figure behind the smoking-room glass, seen from the hall
	await _night(2)
	var p: Player = main.player
	main.horror.glass_tap()
	_place(p, Vector3(2.6, 0.0, -10.6), 0.0, -4.0)
	p.flashlight.visible = true
	await _wait(1.2)
	await _shot(out.path_join("godot_17_smoking_glass.png"))
	# DAY 2 — the mirror
	var m: Node3D = main.level.scene.find_child("mirror_01", true, false)
	main.horror.arm_mirror()
	_place(p, Vector3(m.global_position.x + 0.25, 0.0, m.global_position.z - 1.0), PI + 0.2, -6.0)
	var back := p.camera.global_basis.z
	back.y = 0
	var g: Apparition = main.horror.spawn("ghost_worker", p.global_position + back.normalized() * 0.8 + Vector3(0.3, 0, 0), {"anim": "idle"})
	g.face_point(p.global_position)
	main.horror._mirror_armed = false
	await _wait(1.5)
	await _shot(out.path_join("godot_18_mirror.png"))
	main.horror.remove(g)
	p.flashlight.visible = false
	# DAY 3 — CCTV: someone at 27 only the cameras see
	await _night(3)
	p = main.player
	main.horror.cctv_sitter()
	main.hud.cctv.noise_level = 0.3
	_place(p, Vector3(9.0, 0.0, -1.9), 0.0, -10.0)
	main.hud.cctv.open(false)
	await _wait(1.5)
	await _shot(out.path_join("godot_19_cctv_27.png"))
	main.hud.cctv.close()
	# a clue
	main.hud.doc.show_doc(Story.CLUES["clue_old_notebook"][0], Story.CLUES["clue_old_notebook"][1])
	await _wait(0.6)
	await _shot(out.path_join("godot_20_clue_notebook.png"))
	main.hud.doc.close()
	# DAY 4 — everyone looks at the counter
	await _night(4)
	p = main.player
	main.horror.arm_stare()
	_place(p, Vector3(9.6, 0.0, -1.95), 0.0, -4.0)
	main.hud.program.open()
	await _wait(4.5)
	main.hud.program.close()
	await _wait(0.6)
	await _shot(out.path_join("godot_21_everyone_stares.png"))
	await _wait(6.0)
	# DAY 4 — blackout, electrical room by flashlight
	main.horror.power_cut()
	_place(p, Vector3(6.6, 0.0, -14.1), deg_to_rad(-35.0), -8.0)
	p.flashlight.visible = true
	await _wait(1.0)
	await _shot(out.path_join("godot_22_blackout.png"))
	main.horror.restore_power()
	p.flashlight.visible = false
	# DAY 5 — smoke, the corridor, the burnt figure
	await _night(5)
	p = main.player
	main.horror.smoke(1.4)
	await _wait(0.5)
	main.level.environment.fog_density = 0.06
	main.level.environment.fog_light_color = Color(0.16, 0.08, 0.04)
	var c: Apparition = main.horror.spawn("burnt_figure", main.npcs.graph.pos["c_elec"], {"anim": "walk"})
	_place(p, Vector3(10.2, 0.0, -12.9), deg_to_rad(90.0), -3.0)
	c.face_point(p.global_position)
	p.flashlight.visible = true
	await _wait(1.2)
	await _shot(out.path_join("godot_23_chase.png"))
	main.horror.remove(c)
	# DAY 5 — behind the shelf
	await main.horror.reveal_hidden_exit()
	_place(p, Vector3(12.3, 0.0, -14.6), deg_to_rad(-90.0), -4.0)
	await _wait(1.2)
	await _shot(out.path_join("godot_24_hidden_exit.png"))


## Phase 9: title in Japanese with a save, the program in English, the iron-door choice, ending A.
func _phase9() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	GameState.save_path = "user://capture_save.json"
	GameState.endings_path = "user://capture_endings.json"
	while not main.npcs.ready_done:
		await get_tree().process_frame
	main.seats.running = false
	var p: Player = main.player
	var hud: HUD = main.hud
	_place(p, Vector3(1.5, 3.4, 8.2), deg_to_rad(180.0), 4.0)
	GameState.day = 4
	GameState.save_game()
	Loc.set_language("ja")
	hud.screens.show_title(GameState.peek_save())
	await _wait(1.5)
	await _shot(out.path_join("godot_25_title_ja.png"))
	hud.screens.buttons["start"].pressed.emit()
	# English: the counter program with orders and the HUD
	Loc.set_language("en")
	main.npcs.spawn_boss()
	_place(p, Vector3(9.6, 0.0, -1.95), 0.0, -14.0)
	main.orders.create(12, "egg_ramen")
	GuideManager.add_task(GuideTask.make("t_en", "카운터 손님 응대", [
		{"id": "a", "text": "관리 PC에서 주문을 접수하세요.", "target": "counter_pc", "complete_on": "never"}], "work"), true)
	hud.program.open()
	hud.program.show_tab("orders")
	await _wait(1.0)
	await _shot(out.path_join("godot_26_program_en.png"))
	hud.program.close()
	Loc.set_language("ko")
	# DAY 5: the iron door choice, then ending A
	var q: Node = await _night(5)
	p = main.player
	await main.horror.reveal_hidden_exit()
	q.setup_exit()
	_place(p, Vector3(13.0, 0.0, -15.3), deg_to_rad(-80.0), -2.0)
	p.flashlight.visible = true
	GuideManager.clear()
	for t in main.hud._toasts.get_children():
		t.queue_free()
	q.exit_spot.use()
	await _wait(1.2)
	await _shot(out.path_join("godot_27_door_choice.png"))
	main.hud.close_dialogue()
	for c in ["clue_old_notebook", "clue_documents", "clue_old_photo"]:
		GameState.set_flag(c)
	GameState.set_flag("watched_recording")
	GameState.set_flag("fed_27_day2")
	q.play_ending("true_open")
	await _wait(9.0)
	await _shot(out.path_join("godot_28_ending_a.png"))
	GameState.delete_save()


## Playtest fixes: kitchen corner (fridge / sink / manual), kitchen door, a desk with food + trash.
func _fixes() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	while not main.npcs.ready_done:
		await get_tree().process_frame
	main.seats.running = false
	var p: Player = main.player
	p.flashlight.visible = true
	_place(p, Vector3(15.6, 0.0, -0.9), deg_to_rad(52.0), -6.0)
	await _wait(1.0)
	await _shot(out.path_join("godot_30_kitchen_corner.png"))
	main.level.doors["door_kitchen"].set_open(true, true)
	_place(p, Vector3(14.6, 0.0, -0.55), deg_to_rad(80.0), -8.0)
	await _wait(1.0)
	await _shot(out.path_join("godot_31_kitchen_door.png"))
	# desk 12: a ramen set served, then the customer leaves trash
	var dp: DeliveryPoint = main.level.cooking.deliveries[12]
	for n in ["bowl_0", "bowl_1", "plate_0"]:
		var pk: Pickable = null
		for q in main.level.pickables:
			if String(q.item.name) == n:
				pk = q
		if pk:
			pk.item.global_position = dp.free_spot(pk.item, main.level.scene)
	main.service._on_logout(12)
	_place(p, Vector3(3.75, 0.0, -8.45), 0.0, -42.0)
	await _wait(1.0)
	await _shot(out.path_join("godot_32_desk_items.png"))


## --looks=name:x,z,yaw,pitch;name2:… — quick screenshots from given spots (flashlight on).
func _looks(spec: String) -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	while not main.npcs.ready_done:
		await get_tree().process_frame
	main.seats.running = false
	var p: Player = main.player
	p.flashlight.visible = true
	for item in spec.split(";"):
		var nm := item.get_slice(":", 0)
		var v := item.get_slice(":", 1).split(",")
		_place(p, Vector3(float(v[0]), 0.0, float(v[1])), deg_to_rad(float(v[2])), float(v[3]))
		await _wait(0.8)
		await _shot(out.path_join("look_%s.png" % nm))


## Boiling pot on the ramen cooker, seen from the sink (the playtest's white smear report).
func _steam() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	while not main.npcs.ready_done:
		await get_tree().process_frame
	main.seats.running = false
	var p: Player = main.player
	var ck: CookingSystem = main.level.cooking
	var cooker: Station = null
	for st in ck.stations:
		if st.stype == "ramen_cooker" or String(st.name).contains("ramen_cooker"):
			cooker = st
	var pot: Pickable = null
	for q in main.level.pickables:
		if q.kind == "ramen_pot":
			pot = q
			break
	var v := Vessel.of(pot)
	pot.item.global_position = cooker.snaps[0] if cooker and not cooker.snaps.is_empty() else Vector3(15.1, 0.95, -3.0)
	v.water = true
	v.heat = 1.0
	if cooker:
		cooker.set_power(true)                # keep it boiling (steam)
	v._refresh()
	v._update_fx()
	print("steam: ", v._steam != null, " at ", pot.item.global_position)
	var tag := "hi"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			tag = a.trim_prefix("--tag=")
	if "--closeup" in OS.get_cmdline_user_args():
		var pp: Vector3 = pot.item.global_position
		for i in 3:
			_place(p, Vector3(pp.x - 0.35, 0.0, pp.z + 0.75 - i * 0.2), deg_to_rad(20.0), -30.0 - i * 10.0)
			await _wait(3.0 if i == 0 else 1.0)
			await _shot(out.path_join("steam_%s_close%d.png" % [tag, i]))
		return
	var views := [[Vector3(14.2, 0.0, -2.35), -62.0, -22.0], [Vector3(13.7, 0.0, -2.25), -35.0, -30.0], [Vector3(14.0, 0.0, -2.2), -15.0, -38.0], [Vector3(14.4, 0.0, -2.3), -45.0, -10.0]]
	for i in views.size():
		_place(p, views[i][0], deg_to_rad(views[i][1]), views[i][2])
		await _wait(2.0 if i == 0 else 0.8)
		await _shot(out.path_join("steam_%s_%d.png" % [tag, i]))
	# a fast turn: shots while the camera sweeps (after-images?)
	for k in 3:
		p.set_facing(deg_to_rad(-15.0 - 25.0 * k))
		await RenderingServer.frame_post_draw
	await _shot(out.path_join("steam_%s_turn.png" % tag))


## v0.13.3: what you see when a night starts (지하 계단 안내) and the iced americano.
func _commute() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	GameState.simple = true
	var dd := 2
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--day="):
			dd = int(a.trim_prefix("--day="))
	var q := await _night(dd)
	main.level.apply_day(dd)
	GuideManager.clear()
	q.phase = "commute"
	GuideManager.add_task(GuideTask.make("commute", "출근하기", [
		{"id": "stairs", "text": "지하 계단으로 내려가세요.", "target": "stairs_top", "kind": "destination", "complete_on": "reach", "reach_radius": 1.4, "point": true},
	], "work"), true)
	var p: Player = main.player
	p.global_transform = main.level.spawn
	p.set_facing(main.level.spawn.basis.get_euler().y)
	p._pitch = 0.0
	p.head.rotation.x = 0.0
	await _wait(1.5)
	await _shot(out.path_join("v0133_commute_start_d%d.png" % dd))
	p.set_facing(main.level.spawn.basis.get_euler().y + PI)
	await _wait(0.8)
	await _shot(out.path_join("v0133_commute_back.png"))
	for i in 4:
		p.set_facing(main.level.spawn.basis.get_euler().y + PI * 0.5 * i)
		await _wait(0.6)
		await _shot(out.path_join("v0133_commute_dir%d.png" % i))
	print("spawn ", p.global_position, " stairs ", GuideManager.target_position("stairs_top"))


func _drinks() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	while not main.npcs.ready_done:
		await get_tree().process_frame
	main.seats.running = false
	var dp: DeliveryPoint = main.level.cooking.deliveries[5]
	var top: Vector3 = dp.desk_top
	var i := 0
	for m in ["drink_americano", "drink_icetea", "state_cup_ice", "ingr_soda_can"]:
		var v := Models.visual(m)
		if v:
			main.level.add_child(v)
			v.global_position = top + Vector3(-0.18 + 0.13 * i, 0.002, 0.05)
		i += 1
	var p: Player = main.player
	var cam_at := top + Vector3(0.0, 0.25, 0.75)
	p.global_position = Vector3(cam_at.x, top.y - 1.35, cam_at.z)
	p.set_facing(0.0)
	p._pitch = deg_to_rad(-22)
	p.head.rotation.x = p._pitch
	p.flashlight.visible = true
	await _wait(1.0)
	await _shot(out.path_join("v0133_drinks.png"))
	print("desk ", top)


func _memos() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	GameState.simple = true
	for d in [1, 3, 4]:
		var q := await _night(maxi(d, 2))
		q.day = d
		q._memo()
		var at: Vector3 = q.memo_spot.global_position
		var p: Player = main.player
		var from := at + Vector3(0.0, 0.0, 0.9) if d != 4 else at + Vector3(0.0, 0.0, -1.1)
		p.global_position = Vector3(from.x, at.y - 0.06 - (1.55 if d != 4 else 0.0) + (0.0 if d != 4 else 0.0), from.z)
		if d == 4:
			p.global_position.y = 0.0
		p.set_facing(0.0 if d != 4 else PI)
		p._pitch = deg_to_rad(-35 if d != 4 else -55)
		p.head.rotation.x = p._pitch
		p.flashlight.visible = true
		main.hud.visible = false
		await _wait(1.0)
		await _shot(out.path_join("v0133_memo_d%d.png" % d))
		print("memo d%d at %s" % [d, at])
		main.hud.visible = true
