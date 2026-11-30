class_name DocumentView
extends Control
## Reading a found paper (clues): title + text on an old sheet. Esc / [닫기] closes.

signal closed

var _title: Label
var _body: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.83, 0.79, 0.68)
	sb.content_margin_left = 44; sb.content_margin_right = 44; sb.content_margin_top = 30; sb.content_margin_bottom = 26
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 18
	p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.offset_left = -400; p.offset_right = 400; p.offset_top = -330; p.offset_bottom = 330
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color(0.16, 0.12, 0.1))
	v.add_child(_title)
	_body = Label.new()
	_body.add_theme_font_size_override("font_size", 19)
	_body.add_theme_color_override("font_color", Color(0.2, 0.16, 0.13))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_body)
	var b := Button.new()
	b.text = "닫기 (Esc)"
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.pressed.connect(close)
	v.add_child(b)
	visible = false


func show_doc(title: String, body: String) -> void:
	_title.text = Loc.t(title)
	_body.text = Loc.t(body)
	visible = true
	GuideManager.push_suppress("document")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioDirector.play("paper_flip")


func close() -> void:
	if not visible:
		return
	visible = false
	GuideManager.pop_suppress("document")
	get_tree().call_group("hud", "release_mouse")
	closed.emit()


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
