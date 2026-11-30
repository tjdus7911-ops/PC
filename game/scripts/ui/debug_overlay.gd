class_name DebugOverlay
extends CanvasLayer
## Developer overlay (F3) — only when the game is started with `--dev` (or NIGHTSHIFT_DEV=1).
## Never created in normal play.
##   · what the crosshair ray touches, the interaction target the game picked and why
##   · every candidate near the crosshair (real-size distance, score), what is blocked by what
##   · why the last E / click did nothing
##   · current guide task / step (= the cooking step), its target and completion trigger
##   · guide pointers alive / shown, outline hulls shown, task + pointer events
##   · 3D: trigger boxes within 3.5 m (green = target, yellow = candidate, grey = others)

var player: Player
var pointer: GuidePointer
var _label: Label
var _boxes: MeshInstance3D
var _im: ImmediateMesh
var _events: Array = []
var _last_ptr := ""


static func enabled() -> bool:
	return "--dev" in OS.get_cmdline_user_args() or OS.get_environment("NIGHTSHIFT_DEV") == "1"


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.72)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(16, 140)
	panel.custom_minimum_size = Vector2(620, 0)
	_label = Label.new()
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.75))
	panel.add_child(_label)
	add_child(panel)
	GuideManager.task_added.connect(func(t): _event("+ task %s" % t.id))
	GuideManager.task_finished.connect(func(t): _event("- task %s" % t.id))


func _event(s: String) -> void:
	_events.append("%6.1fs  %s" % [Time.get_ticks_msec() / 1000.0, s])
	if _events.size() > 6:
		_events.pop_front()


func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_F3:
		visible = not visible
		if _boxes:
			_boxes.visible = visible
		get_viewport().set_input_as_handled()


func _process(_d: float) -> void:
	if not visible or player == null or not is_instance_valid(player):
		return
	var fi: Dictionary = player.focus_info
	var lines: Array[String] = ["[DEV · F3]"]
	lines.append("조준 광선 첫 충돌 : %s" % fi.get("ray_hit", ""))
	var f := player.focused
	lines.append("상호작용 대상     : %s" % (("%s  [%s]  verb=%s" % [f.display_name, f.name, f.verb]) if f else "없음 — " + String(fi.get("why", ""))))
	var cands: Array = fi.get("candidates", []).duplicate()
	cands.sort_custom(func(a, b): return a[2] < b[2])
	lines.append("후보 %d개 (실제크기 거리 m / 점수):" % cands.size())
	for c in cands.slice(0, 5):
		lines.append("   %s   %.3f / %.2f" % [c[0], c[1], c[2]])
	for b in fi.get("blocked", []).slice(0, 3):
		lines.append("   가려짐: " + str(b))
	lines.append("마지막 실패 사유   : %s" % (player.last_fail if player.last_fail != "" else "-"))
	lines.append("들고 있음         : %s" % (("%s (%s)" % [player.held.display_name, player.held.kind]) if is_instance_valid(player.held) else "-"))
	var t := GuideManager.selected_task()
	if t:
		var st := t.current()
		lines.append("현재 업무/조리 단계: %s · %s  (%s)" % [t.title, st.get("id", ""), t.progress_text()])
		lines.append("   %s" % st.get("text", ""))
		lines.append("   대상 %s · 완료 조건 %s" % [st.get("target", ""), st.get("complete_on", "")])
	else:
		lines.append("현재 업무/조리 단계: -")
	var ptrs := get_tree().root.find_children("*", "GuidePointer", true, false).size()
	var ps: Dictionary = pointer.state if pointer else {}
	var d := GuideManager.get_display()
	var ptr_now := "%s/%s" % [str(d.get("target", "")), str(ps.get("visible", false))]
	if ptr_now != _last_ptr:
		_event("pointer → %s" % ptr_now)
		_last_ptr = ptr_now
	lines.append("가이드 포인터     : %d개 · 표시 %s · 화면 안 %s · 거리 %.1f m" % [ptrs, ps.get("visible", false), ps.get("onscreen", false), ps.get("distance", 0.0)])
	lines.append("외곽선 표시 중    : %d" % OutlineHull.live.size())
	lines.append("이벤트:")
	for ev in _events:
		lines.append("   " + ev)
	_label.text = "\n".join(lines)
	_draw_boxes(cands)


func _draw_boxes(cands: Array) -> void:
	if _boxes == null:
		_im = ImmediateMesh.new()
		_boxes = MeshInstance3D.new()
		_boxes.mesh = _im
		_boxes.top_level = true
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.no_depth_test = true
		_boxes.material_override = m
		_boxes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.get_parent().add_child(_boxes)
	_im.clear_surfaces()
	var names := {}
	for c in cands:
		names[c[0]] = true
	var any := false
	for n in get_tree().get_nodes_in_group("interactable"):
		var it := n as Interactable
		if it == null or not it.is_inside_tree() or it.collision_layer == 0:
			continue
		if it.global_position.distance_to(player.global_position) > 3.5:
			continue
		var col := Color(0.55, 0.55, 0.55)
		if it == player.focused:
			col = Color(0.2, 1.0, 0.3)
		elif names.has(Player._label_of(it)):
			col = Color(1.0, 0.85, 0.2)
		if not any:
			_im.surface_begin(Mesh.PRIMITIVE_LINES)
			any = true
		_box(it.global_transform, it.box_size, col)
	if any:
		_im.surface_end()


func _box(xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var p := []
	for i in 8:
		p.append(xf * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	for e in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]:
		_im.surface_set_color(col)
		_im.surface_add_vertex(p[e[0]])
		_im.surface_set_color(col)
		_im.surface_add_vertex(p[e[1]])
