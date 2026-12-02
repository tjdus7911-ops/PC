class_name HUD
extends CanvasLayer
## Minimal in-game UI.
##   top-left      : current objective + concrete next action (+ step n/m)
##   centre        : small crosshair dot, object name under it when aiming at an interactable
##   bottom-right  : interaction key hint
##   bottom-centre : NPC dialogue + choices
##   top-right     : order / chat notifications (distinct styles)
##   Tab           : work notebook (pick which job the guide follows)
##   Esc           : settings (guide display: 항상 표시 / 필요할 때 표시 / 끄기)

signal dialogue_choice(index: int)

const IVORY := Color(0.95, 0.92, 0.82)
var player: Node3D
var pointer: GuidePointer
var _obj_title: Label
var _obj_step: Label
var _obj_wait: Label
var _obj_panel: PanelContainer
var _cross: Control
var _aim_name: Label
var _key_hint: Label
var _dlg: PanelContainer
var _dlg_name: Label
var _dlg_text: Label
var _dlg_choices: GridContainer
var _toasts: VBoxContainer
var _notebook: PanelContainer
var _notebook_list: VBoxContainer
var _pause: PanelContainer
var _guide_opt: OptionButton
var _hold: Label
var _flash: Label
var program: CounterProgram
var screens: DayScreens
var cctv: CctvView
var doc: DocumentView
var _clock: Label


func _ready() -> void:
	add_to_group("hud")
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	pointer = GuidePointer.new()
	root.add_child(pointer)
	_build_objective(root)
	_build_center(root)
	_build_dialogue(root)
	_hold = Label.new()
	_hold.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hold.position = Vector2(-420, -110)
	_hold.size = Vector2(390, 30)
	_hold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hold.add_theme_font_size_override("font_size", 16)
	_hold.add_theme_color_override("font_color", Color(0.85, 0.84, 0.8))
	root.add_child(_hold)
	_self = Label.new()                  # v0.13.9 알바생의 혼잣말 (속마음 자막)
	_self.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_self.offset_left = -520; _self.offset_right = 520; _self.offset_top = -168; _self.offset_bottom = -128
	_self.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_self.add_theme_font_size_override("font_size", 21)
	_self.add_theme_color_override("font_color", Color(0.86, 0.85, 0.8))
	_self.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_self.add_theme_constant_override("outline_size", 6)
	_self.modulate.a = 0.0
	_self.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_self)
	_flash = Label.new()
	_flash.set_anchors_preset(Control.PRESET_CENTER)
	_flash.position = Vector2(-200, 80)
	_flash.size = Vector2(400, 30)
	_flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flash.add_theme_font_size_override("font_size", 17)
	_flash.modulate.a = 0.0
	root.add_child(_flash)
	_build_toasts(root)
	_build_notebook(root)
	_build_pause(root)
	program = CounterProgram.new()
	program.name = "CounterProgram"
	root.add_child(program)
	program.visible = false
	_clock = Label.new()
	_clock.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_clock.offset_left = -80; _clock.offset_right = 80; _clock.offset_top = 22; _clock.offset_bottom = 50
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.add_theme_font_size_override("font_size", 17)
	_clock.add_theme_color_override("font_color", Color(0.82, 0.8, 0.74, 0.85))
	_clock.visible = false
	root.add_child(_clock)
	cctv = CctvView.new()
	cctv.name = "Cctv"
	root.add_child(cctv)
	doc = DocumentView.new()
	doc.name = "Document"
	root.add_child(doc)
	screens = DayScreens.new()
	screens.name = "DayScreens"
	root.add_child(screens)
	GuideManager.objective_changed.connect(_refresh_objective)
	Loc.language_changed.connect(func(_l): _refresh_objective())
	_refresh_objective()


func set_camera(cam: Camera3D) -> void:
	pointer.camera = cam


# ------------------------------------------------------------------ objective
func _panel_style(alpha := 0.62) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.05, alpha)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14; sb.content_margin_right = 14
	sb.content_margin_top = 8; sb.content_margin_bottom = 9
	return sb


func _build_objective(root: Control) -> void:
	_obj_panel = PanelContainer.new()
	_obj_panel.add_theme_stylebox_override("panel", _panel_style())
	_obj_panel.position = Vector2(28, 24)
	_obj_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_obj_panel.add_child(v)
	_obj_title = Label.new()
	_obj_title.add_theme_font_size_override("font_size", 22)
	_obj_title.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
	_obj_step = Label.new()
	_obj_step.add_theme_font_size_override("font_size", 17)
	_obj_step.add_theme_color_override("font_color", Color(0.85, 0.84, 0.80))
	_obj_wait = Label.new()
	_obj_wait.add_theme_font_size_override("font_size", 13)
	_obj_wait.add_theme_color_override("font_color", Color(0.7, 0.68, 0.62))
	v.add_child(_obj_title); v.add_child(_obj_step); v.add_child(_obj_wait)
	root.add_child(_obj_panel)


func _refresh_objective() -> void:
	var d := GuideManager.get_display()
	_obj_panel.visible = d["has_task"]
	_obj_title.text = Loc.t(d["title"])
	_obj_step.text = "%s %s" % [Loc.t(d["step"]), d["progress"]]
	_obj_wait.visible = d["waiting"] > 0
	_obj_wait.text = Loc.t("대기 중인 업무 %d건 · Tab 업무수첩" % d["waiting"])
	if _notebook and _notebook.visible:
		_fill_notebook()


# ------------------------------------------------------------------ centre / prompt
func _build_center(root: Control) -> void:
	_cross = Control.new()
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(func(): _cross.draw_circle(Vector2.ZERO, 2.2, Color(1, 1, 1, 0.85)))
	root.add_child(_cross)
	_aim_name = Label.new()
	_aim_name.set_anchors_preset(Control.PRESET_CENTER)
	_aim_name.position = Vector2(-150, 40)
	_aim_name.size = Vector2(300, 30)
	_aim_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aim_name.add_theme_font_size_override("font_size", 18)
	_aim_name.add_theme_stylebox_override("normal", _panel_style(0.7))
	_aim_name.visible = false
	root.add_child(_aim_name)
	_key_hint = Label.new()
	_key_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_key_hint.position = Vector2(-220, -70)
	_key_hint.size = Vector2(190, 30)
	_key_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_key_hint.add_theme_font_size_override("font_size", 18)
	_key_hint.add_theme_color_override("font_color", IVORY)
	_key_hint.visible = false
	root.add_child(_key_hint)


func show_prompt(name_text: String, verb: String) -> void:
	_aim_name.text = Loc.t(name_text)
	_aim_name.visible = name_text != ""
	_key_hint.text = Loc.t(verb)
	_key_hint.visible = name_text != ""


func show_hold_hint(item_name: String, throwable := false) -> void:
	if item_name == "":
		_hold.text = ""
	elif throwable:
		_hold.text = Loc.t("들고 있음: %s   ·   우클릭  내려놓기 (길게: 던지기)" % item_name)
	else:
		_hold.text = Loc.t("들고 있음: %s   ·   우클릭  내려놓기" % item_name)


var _self: Label
var _self_tw: Tween
var last_self_line := ""


## 알바생의 혼잣말: 화면 아래 괄호 자막으로 잠깐
func say_self(text: String, seconds := 4.0) -> void:
	last_self_line = text
	_self.text = "(" + Loc.t(text) + ")"
	if _self_tw and _self_tw.is_valid():
		_self_tw.kill()
	_self_tw = create_tween()
	_self_tw.tween_property(_self, "modulate:a", 1.0, 0.35)
	_self_tw.tween_interval(seconds)
	_self_tw.tween_property(_self, "modulate:a", 0.0, 0.8)


func flash_hint(text: String) -> void:
	_flash.text = Loc.t(text)
	_flash.modulate.a = 1.0
	create_tween().tween_property(_flash, "modulate:a", 0.0, 1.6).set_delay(0.6)


# ------------------------------------------------------------------ dialogue
func _build_dialogue(root: Control) -> void:
	_dlg = PanelContainer.new()
	_dlg.add_theme_stylebox_override("panel", _panel_style(0.78))
	# bottom-centre, 40 px above the screen edge; a long list of choices grows the box UPWARD
	_dlg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dlg.offset_left = -430
	_dlg.offset_right = 430
	_dlg.offset_bottom = -40
	_dlg.offset_top = -190
	_dlg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dlg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dlg.custom_minimum_size = Vector2(860, 150)
	var v := VBoxContainer.new()
	_dlg.add_child(v)
	_dlg_name = Label.new()
	_dlg_name.add_theme_color_override("font_color", Color(0.95, 0.80, 0.55))
	_dlg_name.add_theme_font_size_override("font_size", 18)
	_dlg_text = Label.new()
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_text.add_theme_font_size_override("font_size", 20)
	_dlg_choices = GridContainer.new()       # 1 column for a few answers, 2–3 for long lists
	_dlg_choices.add_theme_constant_override("h_separation", 10)
	_dlg_choices.add_theme_constant_override("v_separation", 6)
	v.add_child(_dlg_name); v.add_child(_dlg_text); v.add_child(_dlg_choices)
	_dlg.visible = false
	root.add_child(_dlg)


## Show a line of dialogue. Guide pointers are hidden while it is open.
## cancellable: Esc closes it and dialogue_choice emits -1 (story conversations that can be
## resumed later); other dialogue waits for an answer.
var dialogue_cancellable := false


func show_dialogue(speaker: String, text: String, choices: Array = [], cancellable := false) -> void:
	dialogue_cancellable = cancellable
	if not _dlg.visible:
		GuideManager.push_suppress("dialogue")
		AudioDirector.duck(true)
	_dlg.visible = true
	_dlg_name.text = Loc.t(speaker)
	_dlg_text.text = Loc.t(text)
	for c in _dlg_choices.get_children():
		_dlg_choices.remove_child(c)
		c.queue_free()
	var labels: Array = choices if not choices.is_empty() else ["(계속)"]
	_dlg_choices.columns = 1 if labels.size() <= 4 else (2 if labels.size() <= 8 else 3)
	for i in labels.size():
		var b := Button.new()
		b.text = Loc.t(labels[i])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.pressed.connect(_on_choice.bind(i))
		_dlg_choices.add_child(b)
	_fit_dialogue()
	_fit_dialogue.call_deferred()           # again once the new buttons know their size
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Keep the box's bottom 40 px above the screen edge and its height = what it holds (a long
## list of choices grows it upward, a one-line answer shrinks it back).
func _fit_dialogue() -> void:
	var h := maxf(150.0, _dlg.get_combined_minimum_size().y)
	_dlg.offset_bottom = -40.0
	_dlg.offset_top = -40.0 - h


func close_dialogue() -> void:
	if _dlg.visible:
		_dlg.visible = false
		GuideManager.pop_suppress("dialogue")
		AudioDirector.duck(false)
		release_mouse()


## Esc on a cancellable conversation: close it, the waiting story code gets -1.
func cancel_dialogue() -> bool:
	if not (_dlg.visible and dialogue_cancellable):
		return false
	close_dialogue()
	dialogue_choice.emit(-1)
	return true


func is_dialogue_open() -> bool:
	return _dlg.visible


func _on_choice(i: int) -> void:
	close_dialogue()
	dialogue_choice.emit(i)


# ------------------------------------------------------------------ notifications
func _build_toasts(root: Control) -> void:
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toasts.position = Vector2(-380, 24)
	_toasts.custom_minimum_size = Vector2(350, 0)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toasts)


## kind: "order" (amber accent) or "chat" (blue accent) — visually and (later) audibly distinct.
func toast(kind: String, title: String, body: String, seconds := 5.0) -> void:
	if kind == "order":
		AudioDirector.play("ui_order_alert")
	elif kind == "chat":
		AudioDirector.play("ui_chat_alert")
	while _toasts.get_child_count() >= 4:      # keep the corner readable: oldest goes first
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var p := PanelContainer.new()
	var sb := _panel_style(0.8)
	sb.border_width_left = 4
	sb.border_color = Color(0.95, 0.7, 0.3) if kind == "order" else (Color(0.45, 0.7, 0.95) if kind == "chat" else Color(0.75, 0.73, 0.68))
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	var t := Label.new(); t.text = Loc.t(title); t.add_theme_font_size_override("font_size", 17)
	var b := Label.new(); b.text = Loc.t(body); b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(0.85, 0.84, 0.8))
	v.add_child(t); v.add_child(b); p.add_child(v)
	_toasts.add_child(p)
	var wp: WeakRef = weakref(p)        # the panel may already be gone (oldest toasts are dropped first)
	get_tree().create_timer(seconds).timeout.connect(func(): if wp.get_ref(): wp.get_ref().queue_free())


# ------------------------------------------------------------------ notebook (Tab)
func _build_notebook(root: Control) -> void:
	_notebook = PanelContainer.new()
	var sb := _panel_style(0.92)
	sb.bg_color = Color(0.86, 0.80, 0.66, 0.97)
	_notebook.add_theme_stylebox_override("panel", sb)
	_notebook.set_anchors_preset(Control.PRESET_CENTER)
	_notebook.position = Vector2(-300, -260)
	_notebook.custom_minimum_size = Vector2(600, 520)
	var v := VBoxContainer.new()
	_notebook.add_child(v)
	var h := Label.new(); h.text = "야간 근무 업무수첩"; h.add_theme_font_size_override("font_size", 26)
	h.add_theme_color_override("font_color", Color(0.2, 0.15, 0.1))
	v.add_child(h)
	var sub := Label.new(); sub.text = "따라갈 업무를 고르세요. 가이드는 선택한 업무만 안내합니다."
	sub.add_theme_color_override("font_color", Color(0.3, 0.25, 0.2)); sub.add_theme_font_size_override("font_size", 15)
	v.add_child(sub)
	_notebook_list = VBoxContainer.new()
	v.add_child(_notebook_list)
	_notebook.visible = false
	root.add_child(_notebook)


func toggle_notebook() -> void:
	if _dlg.visible or _pause.visible or is_program_open():
		return
	_notebook.visible = not _notebook.visible
	AudioDirector.play("paper_flip")
	if _notebook.visible:
		GuideManager.push_suppress("notebook")
		_fill_notebook()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		GuideManager.pop_suppress("notebook")
		release_mouse()


func _fill_notebook() -> void:
	for c in _notebook_list.get_children():
		c.queue_free()
	if GameState.simple:                 # 첫 장: 근무 수칙
		var r := Label.new()
		var txt := "근무 수칙\n"
		for i in GameState.RULES.size():
			txt += "  %d. %s\n" % [i + 1, Loc.t(GameState.RULES[i])]
		r.text = txt.replace("근무 수칙", Loc.t("근무 수칙"))
		r.add_theme_color_override("font_color", Color(0.45, 0.1, 0.08))
		r.add_theme_font_size_override("font_size", 16)
		_notebook_list.add_child(r)
	for t in GuideManager.tasks:
		var b := Button.new()
		var mark := "▶ " if t.id == GuideManager.selected_id else "   "
		b.text = "%s%s  — %s %s" % [mark, Loc.t(t.title), Loc.t(t.current().get("text", "")), t.progress_text()]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func(): GuideManager.select_task(t.id); _fill_notebook())
		_notebook_list.add_child(b)


# ------------------------------------------------------------------ pause / settings
func _build_pause(root: Control) -> void:
	_pause = PanelContainer.new()
	_pause.add_theme_stylebox_override("panel", _panel_style(0.9))
	_pause.set_anchors_preset(Control.PRESET_CENTER)
	_pause.position = Vector2(-260, -290)
	_pause.custom_minimum_size = Vector2(520, 560)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_pause.add_child(v)
	var h := Label.new(); h.text = "일시정지 · 설정"; h.add_theme_font_size_override("font_size", 26)
	v.add_child(h)
	var row := HBoxContainer.new()
	var l := Label.new(); l.text = "행동 가이드 표시"; l.custom_minimum_size.x = 200
	_guide_opt = OptionButton.new()
	_guide_opt.add_item("항상 표시", Settings.GuideMode.ALWAYS)
	_guide_opt.add_item("필요할 때 표시", Settings.GuideMode.WHEN_NEEDED)
	_guide_opt.add_item("끄기", Settings.GuideMode.OFF)
	_guide_opt.select(_guide_opt.get_item_index(Settings.guide_mode))
	_guide_opt.item_selected.connect(func(i): Settings.set_value("guide_mode", _guide_opt.get_item_id(i)))
	row.add_child(l); row.add_child(_guide_opt)
	v.add_child(row)
	var flash := CheckBox.new(); flash.text = "섬광 효과 줄이기 (광과민성)"
	flash.button_pressed = Settings.reduce_flashing
	flash.toggled.connect(func(on): Settings.set_value("reduce_flashing", on))
	v.add_child(flash)
	var bob := CheckBox.new(); bob.text = "걷기 화면 흔들림"
	bob.button_pressed = Settings.head_bob
	bob.toggled.connect(func(on): Settings.set_value("head_bob", on))
	v.add_child(bob)
	var srow := HBoxContainer.new()
	var sl := Label.new(); sl.text = "마우스 감도"; sl.custom_minimum_size.x = 200
	var slider := HSlider.new(); slider.min_value = 0.0006; slider.max_value = 0.006; slider.step = 0.0002
	slider.value = Settings.mouse_sensitivity; slider.custom_minimum_size.x = 240
	slider.value_changed.connect(func(x): Settings.set_value("mouse_sensitivity", x))
	srow.add_child(sl); srow.add_child(slider)
	v.add_child(srow)
	var lrow := HBoxContainer.new()
	var ll := Label.new(); ll.text = "언어 (자막·화면)"; ll.custom_minimum_size.x = 200
	var lopt := OptionButton.new()
	lopt.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for i in Loc.LANGS.size():
		lopt.add_item(Loc.NAMES[Loc.LANGS[i]], i)
	lopt.select(Loc.LANGS.find(Loc.lang))
	lopt.item_selected.connect(func(i): Loc.set_language(Loc.LANGS[i]))
	lrow.add_child(ll); lrow.add_child(lopt)
	v.add_child(lrow)
	var grow := HBoxContainer.new()
	var gl := Label.new(); gl.text = "그래픽 품질"; gl.custom_minimum_size.x = 200
	var gopt := OptionButton.new()
	for t in ["낮음", "보통", "높음"]:
		gopt.add_item(t)
	gopt.select(clampi(Settings.graphics_quality, 0, 2))
	gopt.item_selected.connect(func(i): Settings.set_value("graphics_quality", i))
	grow.add_child(gl); grow.add_child(gopt)
	v.add_child(grow)
	var fs := CheckBox.new(); fs.text = "전체 화면"
	fs.button_pressed = Settings.fullscreen
	fs.toggled.connect(func(on): Settings.set_value("fullscreen", on))
	v.add_child(fs)
	var vs := CheckBox.new(); vs.text = "수직 동기화 (VSync)"
	vs.button_pressed = Settings.vsync
	vs.toggled.connect(func(on): Settings.set_value("vsync", on))
	v.add_child(vs)
	var resume := Button.new(); resume.text = "계속하기"; resume.pressed.connect(toggle_pause)
	var quit := Button.new(); quit.text = "게임 종료"; quit.pressed.connect(func(): get_tree().quit())
	v.add_child(resume); v.add_child(quit)
	_pause.visible = false
	root.add_child(_pause)


func toggle_pause() -> void:
	_pause.visible = not _pause.visible
	get_tree().paused = _pause.visible
	if _pause.visible:
		GuideManager.push_suppress("menu")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		GuideManager.pop_suppress("menu")
		release_mouse()


var _mouse_pending := false
var mouse_log: Array = []            ## cursor modes applied after a window closed (tests)


## A window closed: hide & capture the cursor again — unless another window is (or, in the same
## frame, becomes) open. Deferred, so going from one dialogue line / choice straight to the next
## never captures the cursor in between (that snapped it back to the screen centre), and closing
## the settings over the title or a summary keeps the cursor visible.
func release_mouse() -> void:
	if _mouse_pending:
		return
	_mouse_pending = true
	_apply_mouse.call_deferred()


func _apply_mouse() -> void:
	_mouse_pending = false
	var want := Input.MOUSE_MODE_VISIBLE if is_menu_open() else Input.MOUSE_MODE_CAPTURED
	mouse_log.append(want)
	if Input.mouse_mode != want:
		Input.mouse_mode = want


func is_menu_open() -> bool:
	return _pause.visible or _notebook.visible or _dlg.visible or (program != null and program.visible) \
		or (screens != null and screens.any_open()) or (cctv != null and cctv.visible) or (doc != null and doc.visible)


func _process(_d: float) -> void:
	# no crosshair over full-screen moments (title, day card, summary, program, menus)
	_cross.visible = not is_menu_open() and not (screens and screens.is_card_open())


## Small shift clock at the top centre ("" hides it).
func set_clock(text: String) -> void:
	_clock.visible = text != ""
	_clock.text = text


func is_program_open() -> bool:
	return program != null and program.visible
