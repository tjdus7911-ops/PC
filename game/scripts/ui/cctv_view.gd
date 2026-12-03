class_name CctvView
extends Control
## The counter's 4-split CCTV monitor, rendered live from four ceiling cameras (only while open).
## The cameras also see visual layer 2 — figures the player's own eyes never draw.
## With the 2016 hard disk connected it plays back the night of the fire instead (text over noise).

signal closed

const CAMS := [
	# label, Blender position, Blender look-at
	["CAM1 홀", Vector3(17.5, 3.7, 2.4), Vector3(11.0, 7.4, 0.6)],
	["CAM2 입구", Vector3(4.2, 0.2, 2.35), Vector3(1.2, 1.6, 0.8)],
	["CAM3 카운터", Vector3(12.2, 3.6, 2.4), Vector3(9.4, 2.0, 0.9)],
	["CAM4 복도", Vector3(17.7, 12.9, 2.35), Vector3(5.0, 12.9, 0.9)],
]

const TAPE_FROM := Vector3(14.3, 2.45, -9.2)
const TAPE_AT := Vector3(11.0, 0.75, -5.6)

var viewports: Array[SubViewport] = []
var cameras: Array[Camera3D] = []
var _noise: ShaderMaterial
var _playback: Label
var _rec_lines: Array = []
var noise_level := 0.12
var horror: Node                       ## HorrorDirector — stages the 2016 night for the recording (CCTV-only figures)
var npcs: Node                         ## NPCDirector — nav graph for the staged walk
var boxes: Array = []
var _big: TextureRect                  ## one camera full screen (click a tile; recordings open here)
var _big_label: Label
var _rec: Label
var big_cam := -1
var _staged: Array = []


static func b2g(v: Vector3) -> Vector3:
	return Vector3(v.x, v.z, -v.y)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grid.offset_left = -620; grid.offset_right = 620; grid.offset_top = -350; grid.offset_bottom = 350
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	add_child(grid)
	_noise = ShaderMaterial.new()
	_noise.shader = load("res://shaders/cctv_noise.gdshader")
	for c in CAMS:
		var box := SubViewportContainer.new()
		box.stretch = true
		box.custom_minimum_size = Vector2(610, 343)
		box.material = _noise
		var vp := SubViewport.new()
		vp.size = Vector2i(480, 270)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var cam := Camera3D.new()
		cam.fov = 78.0
		cam.cull_mask = 0xFFFFF        # includes layer 2
		vp.add_child(cam)
		box.add_child(vp)
		var lab := Label.new()
		lab.text = c[0]
		lab.add_theme_font_size_override("font_size", 16)
		lab.add_theme_color_override("font_color", Color(0.85, 0.9, 0.85))
		lab.position = Vector2(10, 6)
		box.add_child(lab)
		var idx := boxes.size()
		box.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				focus_cam(idx))
		box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		boxes.append(box)
		grid.add_child(box)
		viewports.append(vp)
		cameras.append(cam)
	_grid = grid
	_big = TextureRect.new()
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big.offset_left = 20; _big.offset_right = -20; _big.offset_top = 20; _big.offset_bottom = -60
	_big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_big.material = _noise
	_big.visible = false
	_big.mouse_filter = Control.MOUSE_FILTER_STOP
	_big.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not _recording:
			unfocus())
	add_child(_big)
	_big_label = Label.new()
	_big_label.add_theme_font_size_override("font_size", 22)
	_big_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.85))
	_big_label.position = Vector2(48, 36)
	_big.add_child(_big_label)
	_rec = Label.new()
	_rec.add_theme_font_size_override("font_size", 24)
	_rec.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))
	_rec.add_theme_color_override("font_outline_color", Color.BLACK)
	_rec.add_theme_constant_override("outline_size", 6)
	_rec.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_rec.offset_left = -380; _rec.offset_top = 36; _rec.offset_right = -48
	_rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_big.add_child(_rec)
	var hint := Label.new()
	_hint = hint
	hint.text = "Esc  닫기"
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_top = -40; hint.offset_left = -300; hint.offset_right = 300
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)
	_playback = Label.new()
	_playback.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_playback.offset_left = -600; _playback.offset_right = 600; _playback.offset_top = -170; _playback.offset_bottom = -70
	_playback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_playback.add_theme_font_size_override("font_size", 24)
	_playback.add_theme_color_override("font_color", Color(0.92, 0.9, 0.84))
	_playback.add_theme_color_override("font_outline_color", Color.BLACK)
	_playback.add_theme_constant_override("outline_size", 8)
	_playback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_playback)
	visible = false


var _grid: GridContainer
var _hint: Label
var _recording := false


## One camera, full screen (sharper: its viewport renders at 1280×720 while shown big).
func focus_cam(i: int) -> void:
	if big_cam >= 0 and big_cam != i:
		unfocus()
	big_cam = i
	(boxes[i] as SubViewportContainer).stretch = false   # else the tile shrinks it back to 610×343
	viewports[i].size = Vector2i(1280, 720)
	_big.texture = viewports[i].get_texture()
	_big_label.text = Loc.t(CAMS[i][0])
	_big.visible = true
	_grid.modulate.a = 0.0                # hidden containers stop rendering their cameras: keep it, just unseen
	_hint.text = Loc.t("Esc  닫기") if _recording else Loc.t("클릭 / Esc  4분할로")
	AudioDirector.play("ui_click")


func unfocus() -> void:
	if big_cam >= 0:
		(boxes[big_cam] as SubViewportContainer).stretch = true
		viewports[big_cam].size = Vector2i(480, 270)
	big_cam = -1
	_big.visible = false
	_big.modulate = Color.WHITE
	_grid.modulate.a = 1.0
	_rec.text = ""
	_hint.text = Loc.t("화면을 클릭하면 크게 · Esc  닫기")


func open(recording := false) -> void:
	visible = true
	unfocus()
	GuideManager.push_suppress("cctv")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in CAMS.size():
		var cam: Camera3D = cameras[i]
		var from := b2g(CAMS[i][1])
		cam.look_at_from_position(from, b2g(CAMS[i][2]), Vector3.UP)
		viewports[i].render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_noise.set_shader_parameter("amount", 0.28 if recording else noise_level)
	_playback.text = ""
	AudioDirector.play("ui_click")
	if recording:
		_play_recording()


func close() -> void:
	if not visible:
		return
	_play_id += 1
	_recording = false
	_clear_staged()
	unfocus()
	visible = false
	for vp in viewports:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	GuideManager.pop_suppress("cctv")
	get_tree().call_group("hud", "release_mouse")
	closed.emit()


## The 2016 tape: CAM1 full screen, REC + time, and the night replayed by a figure only the
## cameras can see (the part-timer carries ramen to 27, then runs for the back corridor).
var _play_id := 0


func _play_recording() -> void:
	_play_id += 1
	var my_id := _play_id                # 닫았다 다시 열면 이전 재생은 그만둔다 (두 개가 겹쳐 돌던 문제)
	_recording = true
	_hide_now(true)                     # 2016: tonight's customers aren't on the tape
	cameras[0].look_at_from_position(TAPE_FROM, TAPE_AT, Vector3.UP)   # the 2016 camera angle: over 27 toward the counter
	cameras[0].fov = 52.0
	focus_cam(0)
	_big.modulate = Color(0.82, 0.82, 0.82)
	# [시각, 자막, 이 장면 길이(초)] — v0.13.12 라면을 들고 27번까지 실제로 걸어가 내려놓을 시간을 준다
	var lines := [
		["03:02", "27번 좌석 손님이 손을 든다. 카운터의 알바생이 고개를 끄덕인다.", 3.4],
		["03:09", "알바생이 쟁반에 라면을 담아 27번으로 간다.", 7.5],
		["03:10", "라면을 27번 책상에 내려놓는다. 손님이 고개를 숙인다.", 3.0],
		["03:11", "화면 왼쪽, 전기실 문틈으로 연기.", 3.4],
		["03:13", "사람들이 출입문 쪽으로 몰린다. 알바생은 반대로 뛴다 — 복도 끝 비상구로.", 3.4],
		["03:14", "알바생이 철문을 두드린다. 문이 열리지 않는다.", 3.4],
		["03:15", "화면이 검게 변한다.", 3.4],
	]
	_stage(0)
	for i in lines.size():
		if not visible or my_id != _play_id:
			return
		_rec.text = "● REC  2016-12-02  %s" % lines[i][0]
		_playback.text = Loc.t(String(lines[i][1]))
		_stage([1, 2, 6, 3, 4, 5, 7][i])
		if i == 3:
			_noise.set_shader_parameter("amount", 0.38)
		if i == lines.size() - 1:
			_big.modulate = Color(0.12, 0.12, 0.12)
		await get_tree().create_timer(float(lines[i][2])).timeout
		if my_id != _play_id:
			return
	GameState.set_flag("watched_recording")
	if horror and not GameState.flag("tape_scare"):
		# 화면이 꺼지고 — 모니터에서 눈을 떼는 순간, 코앞에
		GameState.set_flag("tape_scare")
		close()
		await get_tree().create_timer(0.35).timeout
		horror.face_scare("살려줘…")
		return
	_big.modulate = Color.WHITE
	_playback.text = ""
	_rec.text = ""
	_recording = false
	_clear_staged()
	_noise.set_shader_parameter("amount", 0.45)
	_hint.text = Loc.t("클릭 / Esc  4분할로")


func _stage(step: int) -> void:
	if horror == null or npcs == null:
		return
	var g = npcs.graph
	var p27: Vector3 = npcs.seat_point(27)
	var desk := Vector3(0, 0, -1)
	match step:
		0:   # 03:02 — 27번 손님이 손을 들고, 카운터의 알바생이 고개를 끄덕인다. 2016년의 손님들.
			_worker = horror.spawn("ghost_worker", g.pos["counter_front"] + Vector3(0.3, 0, -0.9), {"cctv_only": true})
			_worker.face_point(p27)
			_worker.play("talk")
			_staged.append(_worker)
			var c27 = horror.spawn("cust_jacket", p27, {"cctv_only": true})
			c27.seat_at(p27, p27 + desk)
			c27.play("sit_call")
			_staged.append(c27)
			_c27 = c27
			_crowd.clear()
			var i := 0
			for num in [20, 21, 25, 26, 33]:
				if not npcs.level.seats.has(num):
					continue
				var ids := ["cust_office", "cust_glasses", "cust_heavy", "cust_hoodie_f", "cust_puffer"]
				var c = horror.spawn(ids[i % ids.size()], npcs.seat_point(num), {"cctv_only": true})
				c.seat_at(npcs.seat_point(num), npcs.seat_point(num) + desk)
				c.play("sit_type")
				_staged.append(c)
				_crowd.append([c, num])
				i += 1
		2:   # 03:09 — 쟁반에 라면을 담아 27번으로
			if is_instance_valid(_worker):
				var tray := Models.visual("serving_tray")
				var bowl := Models.visual("dish_egg_ramen")
				for v in [tray, bowl]:
					if v == null:
						continue
					_worker.add_child(v)
					v.position = Vector3(0, 1.02, 0.32) + (Vector3(0, 0.015, 0) if v == bowl else Vector3.ZERO)
					for m in v.find_children("*", "MeshInstance3D", true, false):
						(m as MeshInstance3D).layers = 2
				# 카운터 앞 → 가운데 통로(기둥 줄)로 올라가 → 27번 의자 뒤 통로로. 책상 줄을 뚫고 가지 않게.
				var stand := Vector3(p27.x - 0.35, 0.0, p27.z + 0.45)   # 의자 뒤 왼쪽: CCTV 각도에서 칸막이에 안 가린다
				var pts := PackedVector3Array([
					Vector3(9.35, 0.0, -4.3), Vector3(9.35, 0.0, stand.z), stand])
				_worker.walk(pts, 1.0)
				_worker.set_meta("face_at_end", p27)
		6:   # 03:10 — 27번 책상에 라면을 내려놓는다
			if is_instance_valid(_worker):
				_worker.walk(PackedVector3Array(), 0.0)
				_worker.face_point(p27)
				_worker.play("talk", 0.2)
				var dp = npcs.level.cooking.deliveries.get(27)
				for ch in _worker.get_children():
					if ch is Node3D and String(ch.name).contains("ramen"):
						var gp: Vector3 = (dp.desk_top + Vector3(0.0, 0.01, 0.05)) if dp else (ch as Node3D).global_position
						ch.reparent(npcs.level)
						(ch as Node3D).global_position = gp
						_staged.append(ch)
			if is_instance_valid(_c27):
				_c27.play("sit_eat")      # 손을 내리고 고개를 숙인다
		3:   # 03:11 — 연기
			var e: Environment = npcs.level.environment
			if e:
				_fog = [e.fog_enabled, e.fog_density, e.fog_light_color]
				e.fog_enabled = true
				_fog_tw = create_tween()
				_fog_tw.tween_property(e, "fog_density", 0.045, 3.0)
				_fog_tw.parallel().tween_property(e, "fog_light_color", Color(0.09, 0.085, 0.08), 3.0)
			for c in _crowd:
				if is_instance_valid(c[0]):
					c[0].play("sit_nod")
		4:   # 03:13 — 손님들은 출입문으로, 알바생은 반대로 복도 끝 비상구로
			for c in _crowd:
				if is_instance_valid(c[0]):
					var from: String = g.nearest(c[0].global_position)
					c[0].walk(g.path(from, "door_in"), 2.6)
			if is_instance_valid(_worker):
				for ch in _worker.get_children():
					if ch is Node3D and String(ch.name).begins_with("VIS_"):
						ch.queue_free()        # the tray is dropped
				_worker.walk(g.path(g.nearest(_worker.global_position), "c_e1"), 3.2)
		5:   # 03:14 — 복도 카메라: 철문을 두드린다
			if is_instance_valid(_worker):
				_worker.walk(PackedVector3Array(), 0.0)
				_worker.global_position = g.pos["c_e1"] + Vector3(0, 0, -0.55)   # where the emergency door was, before the wall
				_worker.face_point(g.pos["c_e1"] + Vector3(0, 0, -3.0))
				_worker.play("talk", 0.1, 2.2)
			focus_cam(3)
			_big.modulate = Color(0.82, 0.82, 0.82)
			_bang()


var _worker: Node3D
var _c27: Node3D
var _crowd: Array = []
var _fog: Array = []
var _fog_tw: Tween


func _bang() -> void:
	for i in 6:
		if not _recording:
			return
		AudioDirector.play("metal_door_bang", null, -6.0)
		await get_tree().create_timer(0.45).timeout


var _hidden_now: Array = []


func _hide_now(on: bool) -> void:
	if on and npcs:
		for n in npcs.seated.values() + npcs.walkers:
			if is_instance_valid(n) and n.visible:
				n.visible = false
				_hidden_now.append(n)
	else:
		for n in _hidden_now:
			if is_instance_valid(n):
				n.visible = true
		_hidden_now.clear()


func _clear_staged() -> void:
	_hide_now(false)
	if not cameras.is_empty():
		cameras[0].fov = 78.0
	if _fog_tw and _fog_tw.is_valid():
		_fog_tw.kill()
	if not _fog.is_empty() and npcs and npcs.level.environment:
		var e: Environment = npcs.level.environment
		e.fog_enabled = _fog[0]; e.fog_density = _fog[1]; e.fog_light_color = _fog[2]
		_fog = []
	if horror:
		for a in _staged:
			if is_instance_valid(a):
				if a is Apparition:
					horror.remove(a)
				else:
					a.queue_free()          # 27번 책상에 내려놓은 그릇
	_staged.clear()


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("pause"):
		if big_cam >= 0 and not _recording:
			unfocus()
		else:
			close()
		get_viewport().set_input_as_handled()
