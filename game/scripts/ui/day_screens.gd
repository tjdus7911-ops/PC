class_name DayScreens
extends Control
## Full-screen moments around a night of work:
##   title   : 심야 PC방 / Night Shift: PC Bang — [근무 시작] [설정] [종료]
##   day card: "DAY 1" + date/time, fades in and out over the street scene
##   summary : 마감 결산 — 매출, 배달·요청 기록, 평가(★), 사장님 문자 → [다음 날] [다시 하기]

signal started(mode: String)          ## "new" | "continue"
signal summary_choice(choice: String)
signal ending_done

const IVORY := Color(0.95, 0.92, 0.82)
var _title: Control
var _card: Control
var _card_big: Label
var _card_small: Label
var _summary: Control
var _sum_text: Label
var _sum_title: Label
var _sum_stars: Label
var _sum_msg: Label
var buttons: Dictionary = {}
var _ending: Control
var _end_title: Label
var _end_lines: VBoxContainer
var _gallery: Control
var _gallery_list: VBoxContainer
var _lang_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = _build_title()
	_card = _build_card()
	_summary = _build_summary()
	_ending = _build_ending()
	_gallery = _build_gallery()
	for c in [_title, _card, _summary, _ending, _gallery]:
		c.visible = false
		add_child(c)


func _lbl(t: String, size: int, col := IVORY, bold := false) -> Label:
	var l := Label.new()
	l.text = Loc.t(t)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", load("res://assets/fonts/NotoSansKR-Bold-subset.otf"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _btn(t: String, cb: Callable, id: String) -> Button:
	var b := Button.new()
	b.text = Loc.t(t)
	b.custom_minimum_size = Vector2(280, 48)
	b.add_theme_font_size_override("font_size", 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.11, 0.85)
	sb.set_border_width_all(1)
	sb.border_color = Color(IVORY, 0.35)
	sb.set_corner_radius_all(3)
	b.add_theme_stylebox_override("normal", sb)
	var hv: StyleBoxFlat = sb.duplicate()
	hv.border_color = IVORY
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_color_override("font_color", IVORY)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	buttons[id] = b
	return b


func _backdrop(alpha: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.0, 0.0, 0.0, alpha)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r


func _center_box() -> VBoxContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	cc.add_child(v)
	return v


# ------------------------------------------------------------------ title
func _build_title() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_backdrop(0.55))
	var v := _center_box()
	root.add_child(v.get_parent())
	v.add_child(_lbl("심야 PC방", 84, IVORY, true))
	v.add_child(_lbl("NIGHT SHIFT : PC BANG", 22, Color(0.7, 0.68, 0.62)))
	var gap := Control.new(); gap.custom_minimum_size.y = 50
	v.add_child(gap)
	_lang_btn = _btn("", _cycle_language, "language")
	for b in [_btn("이어하기", _on_continue, "continue"), _btn("새 근무 시작", _on_start, "start"), _btn("엔딩 기록", _show_gallery, "gallery"),
			_lang_btn, _btn("설정", _on_settings, "settings"), _btn("종료", func(): get_tree().quit(), "quit")]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(b)
	_update_lang_btn()
	# 테스트용: 원하는 날부터 바로 시작 (저장은 그 날 처음부터 새로)
	var test_lbl := _lbl("테스트 · 날짜 선택", 15, Color(0.6, 0.58, 0.54))
	var tg := Control.new(); tg.custom_minimum_size.y = 18
	v.add_child(tg)
	v.add_child(test_lbl)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for d in range(1, 6):
		var db := _btn("DAY %d" % d, _leave_title.bind("day:%d" % d), "day_%d" % d)
		db.custom_minimum_size = Vector2(96, 40)
		db.add_theme_font_size_override("font_size", 16)
		row.add_child(db)
	var foot := _lbl("헤드폰 착용을 권장합니다 · 광과민성 주의 옵션은 설정에서", 14, Color(0.6, 0.58, 0.54))
	foot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	foot.offset_top = -60
	foot.offset_left = -400
	foot.offset_right = 400
	root.add_child(foot)
	return root


var _save: Dictionary = {}


func show_title(save: Dictionary = {}) -> void:
	_save = save
	_update_lang_btn()
	var c: Button = buttons["continue"]
	c.visible = not save.is_empty()
	c.text = Loc.t("이어하기") + (" · DAY %d" % int(save.get("day", 1)) if not save.is_empty() else "")
	_title.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GuideManager.push_suppress("title")


func is_title_open() -> bool:
	return _title.visible


func _on_start() -> void:
	_leave_title("new")


func _on_continue() -> void:
	_leave_title("continue")


func _leave_title(mode: String) -> void:
	AudioDirector.play("ui_click")
	_title.visible = false
	GuideManager.pop_suppress("title")
	get_tree().call_group("hud", "release_mouse")
	started.emit(mode)


func _cycle_language() -> void:
	var i := (Loc.LANGS.find(Loc.lang) + 1) % Loc.LANGS.size()
	Loc.set_language(Loc.LANGS[i])
	_update_lang_btn()


func _update_lang_btn() -> void:
	if buttons.has("continue"):
		(buttons["continue"] as Button).text = Loc.t("이어하기") + (" · DAY %d" % int(_save.get("day", 1)) if not _save.is_empty() else "")
	if _lang_btn:
		_lang_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_lang_btn.text = "Language · 언어 · 言語 :  " + Loc.NAMES[Loc.lang]


func _on_settings() -> void:
	var hud := get_parent().get_parent() as HUD
	if hud:
		hud.toggle_pause()


# ------------------------------------------------------------------ day card
func _build_card() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_backdrop(0.92))
	var v := _center_box()
	root.add_child(v.get_parent())
	_card_big = _lbl("DAY 1", 72, IVORY, true)
	_card_small = _lbl("", 22, Color(0.72, 0.7, 0.64))
	v.add_child(_card_big)
	v.add_child(_card_small)
	return root


func show_day_card(big: String, small: String, hold := 2.6) -> void:
	_card_big.text = Loc.t(big)
	_card_small.text = Loc.t(small)
	_card.visible = true
	_card.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(hold)
	tw.tween_property(_card, "modulate:a", 0.0, 1.6)
	await tw.finished
	_card.visible = false


func is_card_open() -> bool:
	return _card.visible


# ------------------------------------------------------------------ summary
func _build_summary() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_backdrop(0.9))
	var v := _center_box()
	root.add_child(v.get_parent())
	_sum_title = _lbl("DAY 1 마감", 46, IVORY, true)
	v.add_child(_sum_title)
	_sum_stars = _lbl("", 34, Color(0.95, 0.8, 0.45))
	v.add_child(_sum_stars)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.09, 0.95)
	sb.set_border_width_all(1)
	sb.border_color = Color(IVORY, 0.2)
	sb.content_margin_left = 30; sb.content_margin_right = 30; sb.content_margin_top = 18; sb.content_margin_bottom = 18
	p.add_theme_stylebox_override("panel", sb)
	_sum_text = _lbl("", 19, Color(0.86, 0.85, 0.8))
	_sum_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_sum_text.custom_minimum_size.x = 560
	p.add_child(_sum_text)
	v.add_child(p)
	_sum_msg = _lbl("", 18, Color(0.72, 0.78, 0.86))
	_sum_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sum_msg.custom_minimum_size.x = 620
	v.add_child(_sum_msg)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 16)
	h.add_child(_btn("다음 날로", func(): summary_choice.emit("next"), "next"))
	h.add_child(_btn("처음부터 다시", func(): summary_choice.emit("retry"), "retry"))
	v.add_child(h)
	return root


func show_summary(day: int, stats: Dictionary) -> void:
	_sum_title.text = Loc.t("DAY %d 마감 · 06:00" % day)
	var stars := int(stats.get("stars", 3))
	_sum_stars.text = "★".repeat(stars) + "☆".repeat(5 - stars)
	_sum_text.text = Loc.t(stats.get("text", ""))
	_sum_msg.text = Loc.t(stats.get("message", ""))
	_summary.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GuideManager.push_suppress("summary")


func hide_summary() -> void:
	_summary.visible = false
	GuideManager.pop_suppress("summary")


func is_summary_open() -> bool:
	return _summary.visible


func any_open() -> bool:
	return _title.visible or _summary.visible or _ending.visible or _gallery.visible


# ------------------------------------------------------------------ ending
func _build_ending() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_backdrop(1.0))
	var v := _center_box()
	root.add_child(v.get_parent())
	_end_title = _lbl("", 44, IVORY, true)
	v.add_child(_end_title)
	var gap := Control.new(); gap.custom_minimum_size.y = 24
	v.add_child(gap)
	_end_lines = VBoxContainer.new()
	_end_lines.add_theme_constant_override("separation", 16)
	_end_lines.custom_minimum_size.x = 900
	v.add_child(_end_lines)
	var gap2 := Control.new(); gap2.custom_minimum_size.y = 30
	v.add_child(gap2)
	var b := _btn("처음으로", func(): ending_done.emit(), "ending_done")
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.modulate.a = 0.0
	v.add_child(b)
	return root


## Black screen, the ending's lines appear one after another, then [처음으로].
func show_ending(heading: String, lines: Array, line_delay := 2.4, button_text := "처음으로") -> void:
	for c in _end_lines.get_children():
		c.queue_free()
	_end_title.text = Loc.t(heading)
	_ending.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GuideManager.push_suppress("ending")
	var b: Button = buttons["ending_done"]
	b.text = Loc.t(button_text)
	b.modulate.a = 0.0
	b.disabled = true
	for l in lines:
		var lab := _lbl(l, 21, Color(0.84, 0.83, 0.78))
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.modulate.a = 0.0
		_end_lines.add_child(lab)
		create_tween().tween_property(lab, "modulate:a", 1.0, 1.2)
		await get_tree().create_timer(line_delay).timeout
	b.disabled = false
	create_tween().tween_property(b, "modulate:a", 1.0, 0.8)


func is_ending_open() -> bool:
	return _ending.visible


# ------------------------------------------------------------------ endings gallery
func _build_gallery() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_backdrop(0.9))
	var v := _center_box()
	root.add_child(v.get_parent())
	v.add_child(_lbl("엔딩 기록", 36, IVORY, true))
	_gallery_list = VBoxContainer.new()
	_gallery_list.add_theme_constant_override("separation", 12)
	v.add_child(_gallery_list)
	var b := _btn("닫기", func(): _gallery.visible = false; _title.visible = true, "gallery_close")
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)
	return root


func _show_gallery() -> void:
	for c in _gallery_list.get_children():
		c.queue_free()
	var seen := GameState.endings_seen()
	for code in Endings.ORDER:
		var got: bool = code in seen
		var t := Endings.heading(code) if got else "엔딩 %s · ???" % Endings.DATA[code]["letter"]
		_gallery_list.add_child(_lbl(t, 22, IVORY if got else Color(0.5, 0.5, 0.48)))
	_gallery_list.add_child(_lbl("%d / %d" % [seen.size(), Endings.ORDER.size()], 16, Color(0.6, 0.58, 0.54)))
	_title.visible = false
	_gallery.visible = true
