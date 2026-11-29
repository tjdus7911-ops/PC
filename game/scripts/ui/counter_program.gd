class_name CounterProgram
extends Control
## "세븐 PC방 관리 프로그램" — the counter's management program (opened at the 관리 PC).
##   좌석 현황 : hall-shaped map of 40 seats (status colour, nickname, time left) + detail panel
##               (시간 추가, 좌석 이동, 강제 종료)
##   주문      : incoming food orders → [접수] starts the cooking job
##   메시지    : chat threads per seat, answer with a reply option
##   요청      : every customer request and its state
##   정산      : today's PC fees / food sales / service record
## The guide continues inside the program: the button the current step needs gets a thin ivory
## frame (no blinking), following the same display policy as the 3D pointer.

signal closed
signal opened
signal day_closed

var can_close_day := false            ## quest: true from 06:00
var unprocessed_override := -1         ## horror: show a number that cannot be right

const IVORY := Color(0.95, 0.92, 0.82)
const C_BG := Color(0.11, 0.13, 0.16)
const C_PANEL := Color(0.15, 0.17, 0.21)
const C_TITLE := Color(0.16, 0.22, 0.32)
const C_TEXT := Color(0.84, 0.86, 0.88)
const C_DIM := Color(0.56, 0.6, 0.64)
const STATUS_COL := {
	"empty": Color(0.2, 0.23, 0.27), "in_use": Color(0.19, 0.33, 0.3), "warn": Color(0.42, 0.34, 0.16),
	"call": Color(0.44, 0.2, 0.19), "cleaning": Color(0.3, 0.26, 0.36), "broken": Color(0.09, 0.09, 0.1),
}
const TABS := ["seats", "orders", "chat", "requests", "sales"]
const TAB_NAMES := {"seats": "좌석 현황", "orders": "주문", "chat": "메시지", "requests": "요청", "sales": "정산"}

var seats: SeatSystem
var orders: OrderManager
var requests: RequestManager
var tab := "seats"
var selected_seat := 0
var chat_seat := 0
var move_from := 0
var _win: PanelContainer
var _clock: Label
var _status: Label
var _nav: Dictionary = {}               ## tab → Button
var _pages: Dictionary = {}             ## tab → Control
var _tiles: Dictionary = {}             ## seat → Button
var _detail: VBoxContainer
var _order_list: VBoxContainer
var _thread_list: VBoxContainer
var _chat_log: VBoxContainer
var _chat_scroll: ScrollContainer
var _reply_box: VBoxContainer
var _req_list: VBoxContainer
var _sales: Label
var _hl_buttons: Array = []             ## buttons framed for the current guide step
var _dirty := true
var _t := 0.0
var buttons: Dictionary = {}            ## stable ids → Button (tests press these)


func setup(seat_sys: SeatSystem, om: OrderManager, req: RequestManager) -> void:
	seats = seat_sys
	orders = om
	requests = req
	seats.changed.connect(func(_n): _dirty = true)
	orders.orders_changed.connect(func(): _dirty = true)
	requests.chat_changed.connect(func(_s): _dirty = true)
	requests.request_added.connect(func(_r): _dirty = true)
	requests.request_done.connect(func(_r): _dirty = true)
	GuideManager.objective_changed.connect(func(): _dirty = true)
	_build()
	visible = false


func open() -> void:
	if visible:
		return
	visible = true
	GuideManager.push_suppress("program")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioDirector.play("ui_click")
	_auto_tab()
	_dirty = true
	_refresh()
	opened.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	move_from = 0
	GuideManager.pop_suppress("program")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


## Open on the tab the current job needs (a new order → 주문, a new message → 메시지).
func _auto_tab() -> void:
	var need := _step_need()
	if need == "close_day":
		show_tab("sales")
	elif need.begins_with("accept:"):
		show_tab("orders")
	elif need.begins_with("reply:"):
		var r := _req_by_id(need.trim_prefix("reply:"))
		if not r.is_empty():
			chat_seat = r["seat"]
		show_tab("chat")
	elif need.begins_with("topup:") or need.begins_with("move:"):
		selected_seat = int(need.get_slice(":", 1))
		show_tab("seats")


func show_tab(t: String) -> void:
	tab = t
	for k in _pages:
		_pages[k].visible = k == t
	if t == "chat" and chat_seat > 0:
		requests.mark_read(chat_seat)
	_dirty = true


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if _dirty or _t > 0.5:
		_t = 0.0
		_refresh()


func _gui_input(_e: InputEvent) -> void:
	pass


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ build
func _sb(c: Color, border := 0, bc := Color.TRANSPARENT, radius := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = bc
	s.content_margin_left = 8; s.content_margin_right = 8
	s.content_margin_top = 4; s.content_margin_bottom = 4
	return s


func _label(text: String, size := 16, col := C_TEXT) -> Label:
	var l := Label.new()
	l.text = Loc.t(text)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _button(text: String, cb: Callable, id := "", size := 15) -> Button:
	var b := Button.new()
	b.text = Loc.t(text)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", _sb(Color(0.23, 0.27, 0.33)))
	b.add_theme_stylebox_override("hover", _sb(Color(0.29, 0.34, 0.41)))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.18, 0.21, 0.26)))
	b.add_theme_stylebox_override("disabled", _sb(Color(0.17, 0.19, 0.22)))
	b.add_theme_color_override("font_color", C_TEXT)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	if id != "":
		buttons[id] = b
	return b


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_win = PanelContainer.new()
	_win.add_theme_stylebox_override("panel", _sb(C_BG, 1, Color(0.3, 0.34, 0.4), 3))
	_win.custom_minimum_size = Vector2(1240, 720)
	_win.set_anchors_preset(Control.PRESET_CENTER)
	_win.offset_left = -620; _win.offset_right = 620      # offsets from the screen centre
	_win.offset_top = -360; _win.offset_bottom = 360
	add_child(_win)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	_win.add_child(root)
	# title bar
	var tb := PanelContainer.new()
	tb.add_theme_stylebox_override("panel", _sb(C_TITLE))
	var th := HBoxContainer.new()
	tb.add_child(th)
	th.add_child(_label("세븐 PC방 관리 프로그램  ·  카운터", 17, Color(0.9, 0.92, 0.95)))
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(sp)
	_clock = _label("22:00", 17, Color(0.9, 0.92, 0.95))
	th.add_child(_clock)
	th.add_child(_button("닫기 (Esc)", close, "close"))
	root.add_child(tb)
	# body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	root.add_child(body)
	var nav := PanelContainer.new()
	nav.add_theme_stylebox_override("panel", _sb(Color(0.13, 0.15, 0.18)))
	nav.custom_minimum_size.x = 150
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 6)
	nav.add_child(nv)
	for t in TABS:
		var b := _button(TAB_NAMES[t], show_tab.bind(t), "tab_" + t, 17)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 44
		_nav[t] = b
		nv.add_child(b)
	body.add_child(nav)
	var content := PanelContainer.new()
	content.add_theme_stylebox_override("panel", _sb(C_PANEL))
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(content)
	var stack := Control.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(stack)
	_pages["seats"] = _build_seats()
	_pages["orders"] = _build_list_page("주문 목록", "orders")
	_pages["chat"] = _build_chat()
	_pages["requests"] = _build_list_page("고객 요청", "requests")
	_pages["sales"] = _build_sales()
	for k in _pages:
		var pg: Control = _pages[k]
		pg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.add_child(pg)
	# status bar
	var sbar := PanelContainer.new()
	sbar.add_theme_stylebox_override("panel", _sb(Color(0.09, 0.1, 0.12)))
	_status = _label("", 14, C_DIM)
	sbar.add_child(_status)
	root.add_child(sbar)
	show_tab("seats")


func _build_seats() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var map := Control.new()
	map.custom_minimum_size = Vector2(720, 600)
	h.add_child(map)
	# lay the tiles out like the hall itself (north = top, counter = bottom)
	var pos: Dictionary = {}
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for num in seats.level.seats:
		var p: Vector3 = (seats.level.seats[num] as Node3D).global_position
		var v := Vector2(p.x, p.z)
		pos[num] = v
		mn = mn.min(v); mx = mx.max(v)
	var tile := Vector2(64, 92)
	var area := Vector2(700, 470)
	for num in pos:
		var v: Vector2 = pos[num]
		var f := (v - mn) / (mx - mn).max(Vector2(0.01, 0.01))
		var b := _button("", _on_tile.bind(num), "seat_%02d" % num, 12)
		b.custom_minimum_size = tile
		b.size = tile
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.position = Vector2(10 + f.x * (area.x - tile.x), 10 + f.y * (area.y - tile.y))
		map.add_child(b)
		_tiles[num] = b
	var counter := _label("▼ 카운터 · 출입구", 14, C_DIM)
	counter.position = Vector2(270, area.y + 40)
	map.add_child(counter)
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 6)
	legend.position = Vector2(10, area.y + 70)
	for k in [["in_use", "이용 중"], ["warn", "10분 이하"], ["call", "호출·응답 대기"], ["cleaning", "정리 필요"], ["empty", "빈자리"], ["broken", "점검"]]:
		var chip := ColorRect.new()
		chip.color = STATUS_COL[k[0]].lightened(0.1)
		chip.custom_minimum_size = Vector2(14, 14)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		legend.add_child(chip)
		legend.add_child(_label(k[1] + "   ", 13, C_DIM))
	map.add_child(legend)
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", _sb(Color(0.12, 0.14, 0.17)))
	dp.custom_minimum_size = Vector2(320, 0)
	dp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 8)
	dp.add_child(_detail)
	h.add_child(dp)
	return h


func _build_list_page(title: String, which: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.add_child(_label(title, 20))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	sc.add_child(list)
	v.add_child(sc)
	if which == "orders":
		_order_list = list
	else:
		_req_list = list
	return v


func _build_chat() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 220
	left.add_child(_label("대화 목록", 18))
	_thread_list = VBoxContainer.new()
	_thread_list.add_theme_constant_override("separation", 4)
	left.add_child(_thread_list)
	h.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_scroll = ScrollContainer.new()
	_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_log = VBoxContainer.new()
	_chat_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_log.add_theme_constant_override("separation", 6)
	_chat_scroll.add_child(_chat_log)
	right.add_child(_chat_scroll)
	_reply_box = VBoxContainer.new()
	_reply_box.add_theme_constant_override("separation", 4)
	right.add_child(_reply_box)
	h.add_child(right)
	return h


func _build_sales() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.add_child(_label("오늘 정산", 20))
	_sales = _label("", 18)
	v.add_child(_sales)
	var b := _button("마감 정산 (근무 종료)", _on_close_day, "close_day", 17)
	b.custom_minimum_size = Vector2(300, 46)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)
	_close_hint = _label("오전 6시가 되면 마감할 수 있습니다.", 14, C_DIM)
	v.add_child(_close_hint)
	return v


var _close_hint: Label


func _on_close_day() -> void:
	if not can_close_day:
		return
	AudioDirector.play("ui_click")
	GuideManager.notify("close_day")
	close()
	day_closed.emit()


# ------------------------------------------------------------------ refresh
func _refresh() -> void:
	_dirty = false
	for b in _hl_buttons:
		if is_instance_valid(b):
			_frame(b, false)
	_hl_buttons.clear()
	_clock.text = Loc.t("현재 시각 ") + seats.clock_text()
	var pend := orders.orders.filter(func(o): return o["status"] == "pending").size()
	var unread := requests.unread_total()
	var open_req := requests.open_requests().size()
	if unprocessed_override >= 0:
		pend = unprocessed_override
	(_nav["orders"] as Button).text = Loc.t("주문") + (" (%d)" % pend if pend > 0 else "")
	(_nav["chat"] as Button).text = Loc.t("메시지") + (" (%d)" % unread if unread > 0 else "")
	(_nav["requests"] as Button).text = Loc.t("요청") + (" (%d)" % open_req if open_req > 0 else "")
	for t in _nav:
		var b: Button = _nav[t]
		b.add_theme_stylebox_override("normal", _sb(Color(0.25, 0.31, 0.4) if t == tab else Color(0.2, 0.23, 0.28)))
	_status.text = Loc.t(("미처리 주문 %d건   ·   " % unprocessed_override if unprocessed_override >= 0 else "") + "이용 중 %d / %d석   ·   대기 주문 %d   ·   안 읽은 메시지 %d   ·   오늘 매출 %s원" % [
		seats.in_use_count(), seats.seats.size(), pend, unread, _won(seats.pc_revenue + orders.revenue)])
	match tab:
		"seats": _refresh_seats()
		"orders": _refresh_orders()
		"chat": _refresh_chat()
		"requests": _refresh_requests()
		"sales": _refresh_sales()
	_apply_guide()


func _won(n: int) -> String:
	var s := str(n)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out


func _seat_status_key(s: Dictionary) -> String:
	if s["status"] == "in_use":
		if s["frozen"] or not requests.pending_for(s["num"]).is_empty():
			return "call"
		return "warn" if float(s["remain"]) <= 10.0 else "in_use"
	return s["status"]


func _refresh_seats() -> void:
	for num in _tiles:
		var s: Dictionary = seats.seats[num]
		var b: Button = _tiles[num]
		var key := _seat_status_key(s)
		var txt := "%02d" % num
		match s["status"]:
			"in_use": txt += "\n%s\n%s" % [s["nick"], SeatSystem.fmt_minutes(s["remain"])]
			"cleaning": txt += "\n정리 필요"
			"broken": txt += "\n점검중"
			_: txt += "\n빈자리"
		b.text = Loc.t(txt)
		var bc := IVORY if num == selected_seat else (Color(0.85, 0.75, 0.45) if num == move_from else Color.TRANSPARENT)
		b.add_theme_stylebox_override("normal", _sb(STATUS_COL[key], 2 if bc != Color.TRANSPARENT else 0, bc))
		b.add_theme_stylebox_override("hover", _sb(STATUS_COL[key].lightened(0.12), 2 if bc != Color.TRANSPARENT else 0, bc))
		b.add_theme_color_override("font_color", C_DIM if key in ["broken", "empty"] else C_TEXT)
	for c in _detail.get_children():
		c.queue_free()
	for k in ["topup", "move", "logout", "msg"]:
		buttons.erase(k)
	if move_from > 0:
		_detail.add_child(_label("좌석 이동", 20))
		_detail.add_child(_label("%02d번 손님을 옮길 빈자리를 고르세요." % move_from, 15, C_DIM))
		_detail.add_child(_button("이동 취소", func(): move_from = 0; _dirty = true, "move_cancel"))
		return
	if selected_seat == 0:
		_detail.add_child(_label("좌석을 선택하세요.", 16, C_DIM))
		return
	var s: Dictionary = seats.seats[selected_seat]
	_detail.add_child(_label("%02d번 좌석" % selected_seat, 22))
	var st_name := {"in_use": "이용 중", "empty": "빈자리", "cleaning": "정리 필요 (손님 퇴실)", "broken": "점검중 — 손님 받지 말 것"}
	_detail.add_child(_label("상태  " + st_name.get(s["status"], s["status"]) + ("  · PC 응답 없음" if s["frozen"] else ""), 16))
	if s["status"] == "in_use":
		_detail.add_child(_label("이용자  %s (%s)" % [s["nick"], "회원" if s["member"] else "비회원"], 16))
		var start_m := int(s["start"]) % 1440
		_detail.add_child(_label("시작  %02d:%02d" % [start_m / 60, start_m % 60], 16))
		_detail.add_child(_label("남은 시간  " + SeatSystem.fmt_minutes(s["remain"]), 16))
		_detail.add_child(_label("이용 요금  %s원" % _won(seats.fee_so_far(selected_seat)), 16))
		_detail.add_child(_button("시간 추가  +1시간 (1,200원)", _on_topup, "topup"))
		_detail.add_child(_button("좌석 이동", func(): move_from = selected_seat; _dirty = true, "move"))
		_detail.add_child(_button("메시지 보내기", func(): chat_seat = selected_seat; show_tab("chat"), "msg"))
		_detail.add_child(_button("사용 종료 (로그아웃)", func(): seats.logout(selected_seat), "logout"))


func _on_tile(num: int) -> void:
	AudioDirector.play("ui_click")
	if move_from > 0:
		if seats.is_free(num) and seats.move(move_from, num):
			selected_seat = num
			move_from = 0
		_dirty = true
		return
	selected_seat = num
	_dirty = true


func _on_topup() -> void:
	seats.add_time(selected_seat, 60.0)


func _refresh_orders() -> void:
	for c in _order_list.get_children():
		c.queue_free()
	for k in buttons.keys():
		if String(k).begins_with("accept_"):
			buttons.erase(k)
	var rows: Array = orders.orders + orders.served.slice(maxi(0, orders.served.size() - 6))
	if rows.is_empty():
		_order_list.add_child(_label("들어온 주문이 없습니다.", 16, C_DIM))
	for o in rows:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _sb(Color(0.19, 0.22, 0.26)))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		row.add_child(h)
		var info: Dictionary = RecipeBook.MENUS[o["menu"]]
		var name: String = info["name"]
		if not o["extras"].is_empty():
			name += " (+%s)" % ", ".join(o["extras"].map(func(e): return RecipeBook.TOPPING_NAMES.get(e, e)))
		var ghost: bool = o.get("ghost", false)
		var l1 := _label("%02d번" % o["seat"], 17, Color(0.78, 0.62, 0.6) if ghost else C_TEXT); l1.custom_minimum_size.x = 60
		var l2 := _label(name, 17); l2.custom_minimum_size.x = 330
		var req: String = OrderManager.REQUEST_TEXT.get(o["request"], "")
		var l3 := _label(req if req != "" else "-", 15, C_DIM); l3.custom_minimum_size.x = 260
		var st := {"pending": "접수 대기", "accepted": "조리 중", "served": "배달 완료"}
		var l4 := _label(st.get(o["status"], o["status"]), 15, Color(0.85, 0.72, 0.4) if o["status"] == "pending" else C_DIM)
		l4.custom_minimum_size.x = 90
		h.add_child(l1); h.add_child(l2); h.add_child(l3); h.add_child(l4)
		if o["status"] == "pending" and not ghost:
			h.add_child(_button("접수", func(): orders.accept(o["id"]), "accept_" + String(o["id"])))
		elif ghost:
			h.add_child(_button("접수", func(): AudioDirector.play("ui_order_alert_distorted", null, -8.0), "accept_" + String(o["id"])))
		_order_list.add_child(row)


func _refresh_chat() -> void:
	for c in _thread_list.get_children():
		c.queue_free()
	var seat_keys: Array = requests.chats.keys()
	seat_keys.sort()
	if chat_seat == 0 and not seat_keys.is_empty():
		chat_seat = seat_keys[0]
	for k in buttons.keys():
		if String(k).begins_with("thread_") or String(k).begins_with("reply_"):
			buttons.erase(k)
	for seat in seat_keys:
		var n := int(requests.unread.get(seat, 0))
		var b := _button("%02d번 좌석%s" % [seat, "   ● %d" % n if n > 0 else ""], _on_thread.bind(seat), "thread_%02d" % seat)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if seat == chat_seat:
			b.add_theme_stylebox_override("normal", _sb(Color(0.27, 0.33, 0.42)))
		_thread_list.add_child(b)
	for c in _chat_log.get_children():
		c.queue_free()
	for c in _reply_box.get_children():
		c.queue_free()
	if chat_seat == 0:
		_chat_log.add_child(_label("메시지가 없습니다.", 16, C_DIM))
		return
	if visible and tab == "chat":
		requests.unread.erase(chat_seat)
	for m in requests.chats.get(chat_seat, []):
		var staff: bool = m["from"] == "staff"
		var line := PanelContainer.new()
		line.add_theme_stylebox_override("panel", _sb(Color(0.24, 0.3, 0.38) if staff else Color(0.2, 0.22, 0.25), 0, Color.TRANSPARENT, 4))
		line.size_flags_horizontal = Control.SIZE_SHRINK_END if staff else Control.SIZE_SHRINK_BEGIN
		var lb := _label("%s  %s" % [m["time"], m["text"]], 16)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.custom_minimum_size.x = 380
		line.add_child(lb)
		_chat_log.add_child(line)
	for r in requests.pending_for(chat_seat):
		_reply_box.add_child(_label("답장 선택", 14, C_DIM))
		for i in r["replies"].size():
			var b := _button(r["replies"][i], func(): requests.reply(r, i), "reply_%s_%d" % [r["id"], i])
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_reply_box.add_child(b)
	_chat_scroll.call_deferred("set_v_scroll", 100000)


func _on_thread(seat: int) -> void:
	chat_seat = seat
	requests.mark_read(seat)
	_dirty = true


func _refresh_requests() -> void:
	for c in _req_list.get_children():
		c.queue_free()
	if requests.requests.is_empty():
		_req_list.add_child(_label("요청이 없습니다.", 16, C_DIM))
	var st := {"unread": "답장 필요", "accepted": "처리 중", "done": "완료"}
	for r in requests.requests:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var a := _label(r["title"], 17); a.custom_minimum_size.x = 380
		var b := _label(st[r["status"]], 15, Color(0.85, 0.72, 0.4) if r["status"] == "unread" else C_DIM)
		b.custom_minimum_size.x = 110
		var c := _label("%d초 경과" % int(r["age"]) if r["status"] != "done" else "", 14, C_DIM)
		row.add_child(a); row.add_child(b); row.add_child(c)
		_req_list.add_child(row)


func _refresh_sales() -> void:
	var cb: Button = buttons.get("close_day")
	if cb:
		cb.disabled = not can_close_day
		_close_hint.visible = not can_close_day
	_sales.text = Loc.t("PC 이용료        %s원\n음식 판매        %s원  (%d건 배달 · 잘못 배달 %d건 · 늦은 음식 %d건)\n합계               %s원\n\n처리한 요청      %d건\n늦은 답장         %d건" % [
		_won(seats.pc_revenue), _won(orders.revenue), orders.served.size(), orders.failed, orders.late_orders,
		_won(seats.pc_revenue + orders.revenue), requests.done_count, requests.late])


# ------------------------------------------------------------------ in-program guide
func _step_need() -> String:
	var t := GuideManager.selected_task()
	if t == null or t.is_done():
		return ""
	if t.current().get("target", "") != "counter_pc":
		return ""
	return String(t.current().get("complete_on", ""))


func _req_by_id(id: String) -> Dictionary:
	for r in requests.requests:
		if r["id"] == id:
			return r
	return {}


func _apply_guide() -> void:
	if not GuideManager.hint_allowed():
		return
	var need := _step_need()
	if need == "":
		return
	if need.begins_with("accept:"):
		_hl(_nav["orders"])
		_hl(buttons.get("accept_" + need.trim_prefix("accept:")))
	elif need.begins_with("reply:"):
		var r := _req_by_id(need.trim_prefix("reply:"))
		if r.is_empty():
			return
		_hl(_nav["chat"])
		_hl(buttons.get("thread_%02d" % int(r["seat"])))
		_hl(buttons.get("reply_%s_0" % r["id"]))
	elif need.begins_with("topup:") or need.begins_with("move:"):
		var seat := int(need.get_slice(":", 1))
		_hl(_nav["seats"])
		if move_from == 0:
			_hl(_tiles.get(seat))
		if selected_seat == seat and move_from == 0:
			_hl(buttons.get("topup" if need.begins_with("topup:") else "move"))
	elif need == "interact:counter_pc":
		_hl(_nav["seats"])
	elif need == "close_day":
		_hl(_nav["sales"])
		_hl(buttons.get("close_day"))


func _hl(b: Variant) -> void:
	if b == null or not is_instance_valid(b) or not (b is Button) or not (b as Button).is_inside_tree():
		return
	_frame(b, true)
	_hl_buttons.append(b)


func _frame(b: Button, on: bool) -> void:
	var sb: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
	sb.set_border_width_all(2 if on else 0)
	sb.border_color = IVORY
	b.add_theme_stylebox_override("normal", sb)
	b.set_meta("guided", on)
