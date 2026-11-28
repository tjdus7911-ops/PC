extends Node
## Screenshot helper (needs a display, e.g. xvfb-run):
##   godot --path game --rendering-driver opengl3 res://tools/capture.tscn -- --no-quest
## Sets up a few Phase 5 situations and saves PNGs to renders/godot_*.png.

var main: Node3D


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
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
