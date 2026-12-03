class_name HorrorDirector
extends Node
## Building blocks for DAY 2~5. Each beat is self-contained, logs what happened (log_lines,
## for tests) and keeps the guide rules: the pointer is suppressed right before a scare
## ("pre_scare"), clues and scare actors are never guide targets, chase = minimal direction.
## Flashing is replaced by slow dimming when Settings.reduce_flashing is on.
##
##   follow_steps()     뒤따라오는 발걸음 — stops a step or two after you stop
##   glass_tap()        흡연실 유리 두드림 + 간유리 너머 실루엣
##   arm_mirror()       화장실 거울: 뒤에 누가 서 있다 (stinger)
##   cctv_sitter()      CCTV에만 보이는 27번 손님
##   arm_typing27()     빈 27번에서 타이핑 — 다가가면 멈춤
##   arm_scene_a()      라면 끓이는 중: 정적 → 접시 깨짐 → 일그러진 얼굴
##   arm_stare()        관리 프로그램을 여는 순간 홀 전체가 카운터를 본다 (scene B)
##   order_flood()      주문 알림 폭주 → 등 뒤 마지막 알림 → 정전 (scene C)
##   power_cut / restore_power   전기실 차단기
##   smoke(), door_bang(), vanish_all(), chase()   DAY 5

signal power_restored
signal chase_done(success: bool)
signal scare(kind: String)

var level: Node
var player: Player
var hud: HUD
var npcs: NPCDirector
var seats: SeatSystem
var orders: OrderManager
var requests: RequestManager
var log_lines: Array = []
var power_on := true
var apparitions: Array = []
var _follow := 0.0                     ## seconds of "someone behind you" left
var _follow_moving := false
var _follow_t := 0.0
var _follow_tail := 0
var _mirror_armed := false
var _typing_loop: AudioStreamPlayer3D
var _scene_a := false
var _stare_armed := false
var _chaser: Apparition
var _chase_t := 0.0
var _rng := RandomNumberGenerator.new()
var _base_energy: Dictionary = {}


func setup(lvl: Node, p: Player, h: HUD, nd: NPCDirector, ss: SeatSystem, om: OrderManager, rq: RequestManager) -> void:
	level = lvl
	player = p
	hud = h
	npcs = nd
	seats = ss
	orders = om
	requests = rq
	_rng.seed = 202
	# the player's eyes never see layer 2 (CCTV-only figures)
	player.camera.cull_mask &= ~(1 << (Apparition.LAYER_CCTV - 1))
	hud.program.opened.connect(_on_program_opened)


func _note(s: String) -> void:
	log_lines.append(s)


func _sfx_at_player(id: String, back := 1.6, side := 0.0, vol := 0.0) -> void:
	var b := player.camera.global_basis
	var at := player.global_position + Vector3.UP * 1.5 + b.z * back + b.x * side   # +z = behind the camera
	AudioDirector.play(id, at, vol)


func spawn(id: String, at: Vector3, opts: Dictionary = {}) -> Apparition:
	var a := Apparition.make(id, opts)
	if opts.get("warp_face", false) or opts.get("big_face", false):
		a.process_priority = 100        # after the AnimationPlayer: the wrong face wins
	level.add_child(a)
	a.global_position = at
	apparitions.append(a)
	return a


func remove(a: Apparition) -> void:
	apparitions.erase(a)
	if is_instance_valid(a):
		a.queue_free()


func clear_all() -> void:
	for a in apparitions.duplicate():
		remove(a)


## Looking at a point (0..1, 1 = dead centre).
func gaze(at: Vector3) -> float:
	var fwd := -player.camera.global_basis.z
	return fwd.dot((at - player.camera.global_position).normalized())


func _pre_scare(on: bool) -> void:
	if on:
		GuideManager.push_suppress("pre_scare")
	else:
		GuideManager.pop_suppress("pre_scare")


func _jolt() -> void:
	## small involuntary head jerk instead of a screen flash
	var tw := create_tween()
	tw.tween_property(player.head, "rotation:z", 0.05, 0.05)
	tw.tween_property(player.head, "rotation:z", 0.0, 0.35)


# ------------------------------------------------------------------ 발걸음
func follow_steps(seconds := 25.0) -> void:
	_follow = seconds
	_note("follow_steps")


func _update_follow(delta: float) -> void:
	if _follow <= 0.0:
		return
	_follow -= delta
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.6
	if moving:
		_follow_tail = 1 + _rng.randi_range(0, 1)
	_follow_t -= delta
	if _follow_t <= 0.0 and (moving or _follow_tail > 0):
		_follow_t = 0.58
		if not moving:
			_follow_tail -= 1            # one or two more steps after you stop
		var surf: String = level.surface_at(player.global_position)
		_sfx_at_player("step_" + surf, 2.4, 0.0, -3.0)


# ------------------------------------------------------------------ 속삭임 · 숨소리
func whisper() -> void:
	_sfx_at_player("whisper", -0.05, 0.35, 0.0)    # right at the ear
	_note("whisper")


# ------------------------------------------------------------------ 흡연실
func glass_tap() -> void:
	var glass := Vector3(2.9, 0.0, -12.45)            # inside the smoking room, behind the frosted glass
	var a := spawn("ghost_worker", glass, {"dark": true, "anim": "idle"})
	a.face_point(Vector3(2.9, 0, -10.0))
	_note("glass_tap")
	for i in 3:
		if player.global_position.distance_to(glass) < 3.2:
			break
		for k in 3:
			AudioDirector.play("glass_tap", glass + Vector3(0, 1.4, 0.35))
			await get_tree().create_timer(0.28).timeout
		await get_tree().create_timer(1.8).timeout
		if not is_instance_valid(a):
			return
	# it stays behind the glass until someone comes to look
	while is_instance_valid(a) and player.global_position.distance_to(glass) > 3.2:
		await get_tree().create_timer(0.2).timeout
	remove(a)
	_note("glass_gone")


# ------------------------------------------------------------------ 거울
func arm_mirror() -> void:
	_mirror_armed = true
	var probe := ReflectionProbe.new()
	probe.name = "MirrorProbe"
	probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
	probe.size = Vector3(5.4, 2.6, 2.3)
	level.add_child(probe)
	var m: Node3D = level.scene.find_child("mirror_01", true, false)
	probe.global_position = Vector3(2.7, 1.3, m.global_position.z + 1.1) if m else Vector3(2.7, 1.3, -14.8)
	_note("mirror_armed")


func _check_mirror() -> void:
	if not _mirror_armed:
		return
	var m: Node3D = level.scene.find_child("mirror_01", true, false)
	if m == null:
		return
	var mp := m.global_position + Vector3(0, 0.3, 0)
	if player.global_position.distance_to(Vector3(mp.x, 0, mp.z)) > 1.4 or gaze(mp) < 0.85:
		return
	_mirror_armed = false
	_mirror_scare()


func _mirror_scare() -> void:
	_pre_scare(true)
	var back := player.camera.global_basis.z
	back.y = 0
	var a := spawn("ghost_worker", player.global_position + back.normalized() * 0.75, {"anim": "idle"})
	a.face_point(player.global_position)
	await get_tree().create_timer(0.45).timeout
	AudioDirector.play("hor_stinger")
	_jolt()
	scare.emit("mirror")
	_note("mirror_scare")
	await get_tree().create_timer(0.55).timeout
	remove(a)
	_pre_scare(false)
	GameState.set_flag("saw_minjae")


## 썸네일감 점프스케어: 녹화본이 꺼지는 순간, 코앞에 그날의 알바생 얼굴 (머리가 부푼 채, 아래서 비추는 초록 빛)
## line: 그 순간 귀신이 하는 말 (녹화본 뒤: "살려줘…")
func face_scare(line := "") -> void:
	_note("face_scare")
	_pre_scare(true)
	var cam := player.camera
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var at := Vector3(player.global_position.x, player.global_position.y - 0.2, player.global_position.z) + fwd * 0.4
	var a := spawn("ghost_worker", at, {"big_face": true})
	# 그 순간 불이 나간다: 얼굴만, 아래에서
	var lit: Array = []
	for z in level.lights_by_zone:
		for l in level.lights_by_zone[z]:
			if is_instance_valid(l) and (l as Light3D).visible:
				(l as Light3D).visible = false
				lit.append(l)
	var amb: float = level.environment.ambient_light_energy if level.environment else 0.0
	if level.environment:
		level.environment.ambient_light_energy = 0.05
	a.face_point(player.global_position)
	a.play("idle", 0.0)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.5, 0.95, 0.55)
	glow.light_energy = 3.5
	glow.omni_range = 1.3
	glow.shadow_enabled = true
	level.add_child(glow)
	glow.global_position = at + Vector3(0, 1.2, 0) - fwd * 0.22
	_jolt()
	AudioDirector.play("hor_stinger", cam.global_position, 6.0)
	AudioDirector.play("scream_distant", at + Vector3.UP * 1.5, 4.0)
	scare.emit("face")
	if line != "" and hud:
		whisper()
		hud.flash_hint("「%s」" % Loc.t(line))
	await get_tree().create_timer(1.6 if line != "" else 1.15).timeout
	remove(a)
	glow.queue_free()
	for l in lit:
		if is_instance_valid(l) and power_on:
			(l as Light3D).visible = true
	if level.environment:
		level.environment.ambient_light_energy = amb
	_pre_scare(false)
	GameState.set_flag("saw_minjae")


# ------------------------------------------------------------------ CCTV / 27번
func cctv_sitter() -> Apparition:
	var a := spawn("ghost_worker", npcs.seat_point(27), {"cctv_only": true})
	a.seat_at(npcs.seat_point(27), npcs.seat_point(27) + Vector3(0, 0, -1))
	_note("cctv_sitter")
	return a


func arm_typing27() -> void:
	_typing_loop = AudioDirector.add_loop("typing_ghost", level, npcs.seat_point(27) + Vector3(0, 0.75, -0.5), 9.0, 2.0)
	_note("typing27")


func _check_typing() -> void:
	if _typing_loop == null:
		return
	if player.global_position.distance_to(npcs.seat_point(27)) < 2.6:
		_typing_loop.queue_free()        # it stops the moment you come close
		_typing_loop = null
		AudioDirector.play("chair_creak", npcs.seat_point(27) + Vector3(0, 0.6, 0), -2.0)
		_note("typing27_stopped")


# ------------------------------------------------------------------ scene A (라면)
func arm_scene_a() -> void:
	_scene_a = true
	_note("scene_a_armed")


func _check_scene_a() -> void:
	if not _scene_a or player.current_zone != "kitchen":
		return
	for v in level.cooking.vessels:
		if is_instance_valid(v) and v.vtype == "pot" and v.water and v.heat > 0.9:
			_scene_a = false
			_run_scene_a()
			return


func _run_scene_a() -> void:
	_note("scene_a")
	_pre_scare(true)
	AudioDirector.set_snapshot("silence")       # only the boiling pot remains
	await get_tree().create_timer(2.4).timeout
	_sfx_at_player("plate_break", 1.8, 0.4)
	var door := Vector3(12.0, 0.0, -0.85)          # just inside the kitchen door
	var a := spawn("cust_office", door, {"warp_face": true, "anim": "idle"})
	a.face_point(player.global_position)
	var t := 0.0
	while t < 6.0 and gaze(a.global_position + Vector3.UP * 1.6) < 0.8:
		await get_tree().process_frame
		t += get_process_delta_time()
	AudioDirector.play("hor_stinger")
	_jolt()
	scare.emit("scene_a")
	await get_tree().create_timer(0.5).timeout
	remove(a)
	AudioDirector.set_snapshot("normal")
	_pre_scare(false)


# ------------------------------------------------------------------ scene B (전원이 카운터를 본다)
func arm_stare() -> void:
	_stare_armed = true
	_note("stare_armed")


func _on_program_opened() -> void:
	if _stare_armed:
		_stare_armed = false
		_run_stare()


func _run_stare() -> void:
	_note("stare")
	_pre_scare(true)
	AudioDirector.set_snapshot("silence")         # every keyboard stops at once
	var counter := Vector3(9.6, 0.0, -2.0)
	# empty seats fill with dark sitters, already turned — the regulars swivel one by one
	var fillers: Array = []
	for num in seats.seats:
		if seats.is_free(num) and num != 27 and _rng.randf() < 0.75:
			var f := spawn(["cust_office", "cust_jacket", "cust_puffer", "cust_glasses", "cust_heavy", "cust_late_m"][num % 6], npcs.seat_point(num), {})
			f.seat_at(npcs.seat_point(num), counter)
			fillers.append(f)
	for n in npcs.seated.values():
		await get_tree().create_timer(0.7).timeout
		if not is_instance_valid(n):
			continue
		AudioDirector.play("chair_creak", n.global_position + Vector3.UP * 0.6, 2.0)
		n.play("sit", 0.4)
		var d: Vector3 = counter - n.global_position
		n._yaw_target = atan2(d.x, d.z)
	# they stay turned until you look away from the hall (or close the program and look)
	await get_tree().create_timer(1.5).timeout
	while hud.program.visible:
		await get_tree().create_timer(0.2).timeout
	var t := 0.0
	while t < 5.0:
		t += 0.1
		await get_tree().create_timer(0.1).timeout
	for f in fillers:
		remove(f)
	for n in npcs.seated.values():
		if is_instance_valid(n):
			n._yaw_target = PI
			n.play("sit_type", 0.3)
	AudioDirector.set_snapshot("normal")
	_pre_scare(false)
	scare.emit("stare")
	_note("stare_end")


# ------------------------------------------------------------------ scene C (주문 폭주) + 정전
func order_flood() -> void:
	_note("flood")
	var gap := 1.3
	var flood: Array = []
	for i in 18:
		var o := orders.create_ghost(27, "egg_ramen", "late")
		flood.append(o)
		await get_tree().create_timer(gap).timeout
		gap = maxf(0.25, gap * 0.82)
	hud.program.unprocessed_override = 127          # "미처리 주문 127건"
	await get_tree().create_timer(2.5).timeout
	_pre_scare(true)
	_sfx_at_player("ui_order_alert_distorted", 0.7, 0.0, 6.0)   # the last one, right behind you
	await get_tree().create_timer(1.2).timeout
	for o in flood:
		orders.vanish(o)
	hud.program.unprocessed_override = -1
	if hud.program.visible:
		hud.program.close()
	power_cut()
	await get_tree().create_timer(1.8).timeout
	AudioDirector.play("scream_distant", Vector3(6.5, 1.5, -15.0))
	_pre_scare(false)


func power_cut() -> void:
	if not power_on:
		return
	power_on = false
	_note("power_cut")
	AudioDirector.play("power_down")
	AudioDirector.set_snapshot("silence")
	for z in level.lights_by_zone:
		for l in level.lights_by_zone[z]:
			var L := l as Light3D
			_base_energy[L] = L.light_energy
			L.light_energy = 0.0
			L.visible = false            # off, not just black: frees the per-object light budget for the flashlight
	if level.environment:
		_base_energy["ambient"] = level.environment.ambient_light_energy
		level.environment.ambient_light_energy = 0.004
	for num in seats.seats:
		seats.set_screen(num, "monitor_off")
	_set_tubes(false)


func restore_power() -> void:
	if power_on:
		return
	power_on = true
	_note("power_restored")
	AudioDirector.play("power_up")
	for L in _base_energy:
		if L is Light3D and is_instance_valid(L):
			(L as Light3D).light_energy = _base_energy[L]
			(L as Light3D).visible = true
	if level.environment and _base_energy.has("ambient"):
		level.environment.ambient_light_energy = _base_energy["ambient"]
	for num in seats.seats:
		var s: Dictionary = seats.seats[num]
		seats.set_screen(num, "monitor_off" if num == 27 else (SeatSystem.SCREEN_GAMES[int(s["screen"]) - 1] if s["status"] == "in_use" else "monitor_login"))
	_set_tubes(true)
	AudioDirector.set_snapshot("normal")
	power_restored.emit()


var _tube_mat: StandardMaterial3D


func _set_tubes(on: bool) -> void:
	## the fluorescent tubes' glowing material goes dark with the lights
	if _tube_mat == null:
		_tube_mat = StandardMaterial3D.new()
		_tube_mat.albedo_color = Color(0.25, 0.26, 0.26)
	for n in level.scene.find_children("fluorescent_light*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = null if on else _tube_mat


# ------------------------------------------------------------------ DAY 5
func smoke(amount := 1.0) -> void:
	_note("smoke")
	if level.environment:
		var e: Environment = level.environment
		var tw := create_tween()
		tw.tween_property(e, "fog_density", 0.05 * amount, 20.0)
		tw.parallel().tween_property(e, "fog_light_color", Color(0.16, 0.08, 0.04), 20.0)
	AudioDirector.add_loop("fire_crackle", level, Vector3(7.4, 1.2, -15.0), 9.0)


func door_bang(times := 6) -> void:
	_note("door_bang")
	var door := Vector3(15.7, 1.2, -15.9)
	for i in times:
		AudioDirector.play("metal_door_bang", door, 2.0 - i * 0.5)
		await get_tree().create_timer(_rng.randf_range(0.45, 1.1)).timeout


func vanish_all() -> void:
	## every customer is simply gone; the monitors die one by one; the alarm starts
	_note("vanish_all")
	AudioDirector.set_snapshot("silence")
	for num in npcs.seated.keys():
		var n: NPC = npcs.seated[num]
		npcs.seated.erase(num)
		if is_instance_valid(n):
			n.queue_free()
		seats.logout(num, false)
	for num in seats.seats:
		seats.set_screen(num, "monitor_off")
		AudioDirector.play("mouse_click", npcs.seat_point(num) + Vector3(0, 0.8, 0), -6.0)
		await get_tree().create_timer(0.08).timeout
	AudioDirector.add_loop("fire_alarm", level, Vector3(9.0, 2.4, -6.0), 30.0)
	AudioDirector.set_crowd(0)


## The burnt figure comes up the back corridor. Hide in the storage room and shut the door.
## 처음엔 걷듯이, 점점 빨라진다 (간단 버전)
func _chase_speed() -> float:
	return minf(2.8, 2.0 + _chase_t * 0.12) if GameState.simple else 2.8


func chase(from_node := "c_toilet") -> void:
	_note("chase")
	GuideManager.set_chase(true)
	# DAY 4 복도 끝에 서 있던, 녹화본 끝에 코앞에 있던 — 그 알바생이 쫓아온다
	_chaser = spawn("ghost_worker", npcs.graph.pos[from_node], {"solid": true, "anim": "idle", "warp_face": true})
	_chaser.face_point(player.global_position)
	await get_tree().create_timer(1.0).timeout
	AudioDirector.play("hor_stinger", null, -4.0)
	var heart := AudioDirector.add_loop("heartbeat", player, player.global_position, 3.0)
	var pant := AudioDirector.add_loop("panting", player, player.global_position, 3.0)
	_chase_t = 0.0
	var result := false
	if GameState.simple:
		await get_tree().create_timer(1.6).timeout       # 먼저 모습만 — 뛸 틈을 준다
	while true:
		await get_tree().create_timer(0.25).timeout
		_chase_t += 0.25
		if not is_instance_valid(_chaser):
			break
		var storage_door: Door = level.doors.get("door_storage")
		# v0.13.13 창고 안쪽까지 뛰어 들어가면 문을 쾅 닫는다 (무엇을 눌러야 할지 몰라 계속 잡혔다)
		if GameState.simple and player.current_zone == "storage" and storage_door and storage_door.is_open \
				and player.global_position.z < -14.15 and is_instance_valid(_chaser) and not _in_storage(_chaser.global_position):
			storage_door.set_open(false)
			AudioDirector.play("door_metal", storage_door.leaf.global_position, 2.0)
			if hud:
				hud.flash_hint("문을 닫았다. …숨죽인다.")
		var hidden := player.current_zone == "storage" and storage_door and not storage_door.is_open
		if hidden:
			result = true
			break
		var d := _chaser.global_position.distance_to(player.global_position)
		if d < 0.85:
			result = false
			break
		# re-path toward the player (straight line when close)
		if d < 3.0 and _clear_line(_chaser, player.global_position):
			_chaser.walk(PackedVector3Array([Vector3(player.global_position.x, 0, player.global_position.z)]), _chase_speed())
		else:
			var from := npcs.graph.nearest(_chaser.global_position)
			var to := npcs.graph.nearest(player.global_position)
			var pts := npcs.graph.path(from, to)
			pts.append(Vector3(player.global_position.x, 0, player.global_position.z))
			# don't walk back to a waypoint it has already passed (that was the walking-on-the-spot)
			var here := _chaser.global_position
			while pts.size() >= 2 and here.distance_to(pts[1]) <= pts[0].distance_to(pts[1]) + 0.05:
				pts.remove_at(0)
			_chaser.walk(pts, _chase_speed())
		if _chase_t > 90.0:
			result = true          # it gives up eventually (accessibility: no endless chase)
			break
	if is_instance_valid(heart):
		heart.queue_free()
	if is_instance_valid(pant):
		pant.queue_free()
	if result:
		# it stops right at the door; the handle turns slowly … then nothing
		if is_instance_valid(_chaser):
			_chaser.walk(PackedVector3Array([npcs.graph.pos["c_storage"]]), 2.0)
			await get_tree().create_timer(1.6).timeout
			_chaser.stop()
		AudioDirector.play("door_handle", Vector3(10.75, 1.0, -13.75), 2.0)
		await get_tree().create_timer(2.6).timeout
		AudioDirector.play("door_handle", Vector3(10.75, 1.0, -13.75), -2.0)
		await get_tree().create_timer(2.0).timeout
		remove(_chaser)
		_note("chase_survived")
	else:
		_note("chase_caught")
		AudioDirector.play("hor_stinger")
		remove(_chaser)
	GuideManager.set_chase(false)
	chase_done.emit(result)


## The steel shelf in the storage room tips over and shows the gap to the sealed exit room.
func _in_storage(p: Vector3) -> bool:
	return p.x > 9.4 and p.x < 13.8 and p.z < -13.75


## Straight at the player only when nothing is in between — otherwise it went through walls.
func _clear_line(a: Apparition, to: Vector3) -> bool:
	var space := player.get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(a.global_position + Vector3(0, 1.2, 0), to + Vector3(0, 1.2, 0), 1)
	if a.body:
		rq.exclude = [a.body.get_rid()]
	return space.intersect_ray(rq).is_empty()


func reveal_hidden_exit() -> void:
	_note("reveal")
	var shelf: Node3D = level.scene.find_child("steel_shelf_storage", true, false)
	AudioDirector.play("shelf_fall", Vector3(13.4, 1.0, -14.8))
	if shelf:
		# it swings away from the wall around its north end, scraping, and stops crooked
		var base := shelf.global_transform
		var pivot := Vector3(13.4, 0.0, -15.25)
		var tw := create_tween()
		tw.tween_method(func(a: float):
			var r := Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
			shelf.global_transform = Transform3D(Basis(), pivot) * r * Transform3D(Basis(), -pivot) * base,
			0.0, deg_to_rad(-72.0), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw.finished
	npcs.graph.unlock_hidden()
	var door: Door = level.doors.get("door_emergency")
	if door:
		door.locked = false
		door._update_verb()


# ------------------------------------------------------------------ frame
func _process(delta: float) -> void:
	if player == null:
		return
	_update_follow(delta)
	_check_mirror()
	_check_typing()
	_check_scene_a()
