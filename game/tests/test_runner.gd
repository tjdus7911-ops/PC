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
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	player = main.player
	level = main.level
	player.hud = main.hud
	await _frames(30)
	_test_level()
	await _test_walkthrough()
	await _test_wall_block()
	await _test_guide_sequence()
	await _test_policy()
	await _test_multitask_and_moving()
	await _test_pointer_screen()
	await _test_pickup()
	await _test_doors_extra()
	await _test_audio()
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
	c.complete_step("stairs"); c.complete_step("enter"); c.complete_step("counter")
	player.global_position = b(10.1, 1.7, 0.05)
	await _frames(15)
	var nb: Pickable = level.get_pickable("work_notebook")
	await _aim_at(nb.item.global_position)
	check("guide: picking 업무수첩 completes the step", player.pick_up() and c.current()["id"] == "manual", c.current().get("id", "done"))
	await _aim_at(b(10.1, 2.25, 0.8))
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
