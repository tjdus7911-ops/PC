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

var viewports: Array[SubViewport] = []
var cameras: Array[Camera3D] = []
var _noise: ShaderMaterial
var _playback: Label
var _rec_lines: Array = []
var noise_level := 0.12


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
		grid.add_child(box)
		viewports.append(vp)
		cameras.append(cam)
	var hint := Label.new()
	hint.text = "Esc  닫기"
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_top = -40; hint.offset_left = -60; hint.offset_right = 60
	add_child(hint)
	_playback = Label.new()
	_playback.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_playback.offset_left = -560; _playback.offset_right = 560; _playback.offset_top = -120; _playback.offset_bottom = 120
	_playback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_playback.add_theme_font_size_override("font_size", 24)
	_playback.add_theme_color_override("font_color", Color(0.92, 0.9, 0.84))
	_playback.add_theme_color_override("font_outline_color", Color.BLACK)
	_playback.add_theme_constant_override("outline_size", 8)
	_playback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_playback)
	visible = false


func open(recording := false) -> void:
	visible = true
	GuideManager.push_suppress("cctv")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in CAMS.size():
		var cam: Camera3D = cameras[i]
		var from := b2g(CAMS[i][1])
		cam.look_at_from_position(from, b2g(CAMS[i][2]), Vector3.UP)
		viewports[i].render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_noise.set_shader_parameter("amount", 0.45 if recording else noise_level)
	_playback.text = ""
	AudioDirector.play("ui_click")
	if recording:
		_play_recording()


func close() -> void:
	if not visible:
		return
	visible = false
	for vp in viewports:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	GuideManager.pop_suppress("cctv")
	get_tree().call_group("hud", "release_mouse")
	closed.emit()


func _play_recording() -> void:
	var lines := [
		"[녹화 2016-12-02  CAM1 홀]",
		"03:02  27번 좌석 손님이 손을 든다. 카운터의 알바생이 고개를 끄덕인다.",
		"03:09  알바생이 쟁반에 라면을 담아 27번으로 간다.",
		"03:11  화면 왼쪽, 전기실 문틈으로 연기.",
		"03:13  사람들이 출입문 쪽으로 몰린다. 알바생은 반대로 뛴다 — 복도 끝 비상구로.",
		"03:14  알바생이 철문을 두드린다. 문이 열리지 않는다.",
		"03:15  화면이 검게 변한다.",
	]
	for l in lines:
		if not visible:
			return
		_playback.text = Loc.t(l)
		await get_tree().create_timer(2.8).timeout
	_playback.text = ""
	GameState.set_flag("watched_recording")


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
