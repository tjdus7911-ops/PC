class_name OrderManager
extends Node
## Food orders. Each order generates a GuideTask from its recipe, so the guide pointer walks
## the player through 냄비 → 싱크대 → … → 좌석. Delivery is judged dish by dish.

signal order_created(order: Dictionary)
signal order_served(order: Dictionary)
signal delivery_result(seat: int, ok: bool, line: String)
signal orders_changed

const REQUEST_TEXT := {"no_break": "계란은 터뜨리지 말아주세요.", "late": "늦지 않게 와 주세요.",
	"soggy": "불어 터진 라면이요. 그날처럼.", "": ""}

var hud: HUD
var orders: Array = []        ## open orders
var served: Array = []
var revenue := 0
var _next := 1
var last_line := ""
var last_ok := false
var requests: Node                     ## RequestManager (late-order chat)
var late_orders := 0
var failed := 0
var meh := 0                  ## 간단 버전: 맞는 메뉴인데 탔거나 덜 익은 것 — 손님은 투덜대며 받는다
var ghost_log: Array = []              ## orders that should not exist (27번)
const LATE_AFTER := 150.0              ## seconds before the customer asks where the food is
const LATE_LINES := ["제 주문 아직이에요?", "음식 언제 나와요?", "주문한 거 들어갔죠?"]


## 27번 좌석의 주문: 업무수첩(가이드)에는 없고, 관리 프로그램에만 잠깐 떴다가 사라진다.
func create_ghost(seat: int, menu: String, request := "late") -> Dictionary:
	var info: Dictionary = RecipeBook.MENUS[menu]
	var o := {"id": "order_%d" % _next, "seat": seat, "menu": menu, "extras": [], "request": request,
		"items": info.get("items", [menu]), "status": "pending", "price": 0, "ghost": true, "age": 0.0}
	_next += 1
	orders.append(o)
	ghost_log.append(o)
	AudioDirector.play("ui_order_alert_distorted")
	if hud:
		hud.toast("order", "신규 주문 · %02d번 좌석" % seat, info["name"] + " ×1 · 요청: " + REQUEST_TEXT.get(request, ""))
	order_created.emit(o)
	orders_changed.emit()
	return o


## 간단 버전: 27번 주문도 [접수]할 수 있다 — 접수하면 평소처럼 라면 만들기가 가이드에 뜬다 (수칙 2를 어기는 길).
func accept_ghost(o: Dictionary) -> bool:
	if o.get("status", "") != "pending" or not GameState.simple:
		AudioDirector.play("ui_order_alert_distorted", null, -8.0)
		return false
	o["status"] = "accepted"
	AudioDirector.play("ui_order_alert_distorted", null, -10.0)
	var steps: Array = RecipeBook.quick_steps(String(o["menu"]), int(o["seat"]), [])
	steps.remove_at(0)                 # already accepted
	var task := GuideTask.make(String(o["id"]), "%02d번 좌석 · %s" % [o["seat"], RecipeBook.MENUS[o["menu"]]["name"]], steps, "order")
	o["task"] = task
	GuideManager.add_task(task, true)
	GuideManager.notify("accept:" + String(o["id"]))
	if hud:
		hud.toast("order", "주문 접수 · 27번 좌석", "…기다릴게요.", 4.0)
	orders_changed.emit()
	return true


## The ghost order leaves no record.
func vanish(o: Dictionary) -> void:
	if o.has("task"):
		GuideManager.remove_task(String(o["id"]))
	if o in orders:
		orders.erase(o)
		o["status"] = "vanished"
		orders_changed.emit()


func _process(delta: float) -> void:
	for o in orders:
		o["age"] = float(o.get("age", 0.0)) + delta
		if o.get("ghost", false) or o.get("late", false):
			continue
		if float(o["age"]) > LATE_AFTER:
			o["late"] = true
			late_orders += 1
			if requests:
				requests.post(o["seat"], "customer", LATE_LINES[late_orders % LATE_LINES.size()])


func create(seat: int, menu: String, extras: Array = [], request := "", select := false) -> Dictionary:
	var info: Dictionary = RecipeBook.MENUS[menu]
	var o := {"id": "order_%d" % _next, "seat": seat, "menu": menu, "extras": extras, "request": request,
		"items": info.get("items", [menu]), "status": "pending", "price": info["price"], "age": 0.0}
	_next += 1
	var title := "%02d번 좌석 · %s" % [seat, info["name"]]
	if not extras.is_empty():
		title += " (+%s)" % ", ".join(extras.map(func(e): return RecipeBook.TOPPING_NAMES.get(e, e)))
	var steps: Array = RecipeBook.steps_for(menu, seat, extras)
	steps[0]["complete_on"] = "accept:" + String(o["id"])     # 관리 프로그램 주문 탭의 [접수] 버튼
	var task := GuideTask.make(o["id"], title, steps, "order")
	o["task"] = task
	orders.append(o)
	GuideManager.add_task(task, select)
	if hud:
		var body: String = info["name"] + " ×1"
		if REQUEST_TEXT.get(request, "") != "":
			body += " · 요청: " + REQUEST_TEXT[request]
		hud.toast("order", "신규 주문 · %02d번 좌석" % seat, body)
	order_created.emit(o)
	orders_changed.emit()
	return o


## The player presses [접수] in the counter program.
func accept(order_id: String) -> bool:
	for o in orders:
		if o["id"] == order_id and o["status"] == "pending":
			o["status"] = "accepted"
			o["accepted_at"] = Time.get_ticks_msec()
			AudioDirector.play("ui_click")
			GuideManager.notify("accept:" + order_id)
			GuideManager.select_task(order_id)
			orders_changed.emit()
			return true
	return false


func open_for_seat(seat: int) -> Array:
	return orders.filter(func(o): return o["seat"] == seat)


var cooking: Node                      ## CookingSystem (desk free-spot lookup)


## Where a served dish goes on the seat's desk: a free place, never on the keyboard.
func _spot(seat: int, item: Node3D, fallback: Vector3) -> Vector3:
	var dp: DeliveryPoint = cooking.deliveries.get(seat) if cooking else null
	if dp == null:
		return fallback
	return dp.free_spot(item, cooking.level.scene)


## Serve whatever is on `tray` (a Vessel of type tray) to `seat`.
## Returns {ok, line, served: Array[order], delivered: Array[Pickable]}.
## Serve at a seat: the dishes on a tray, or (v0.12) the dish / drink carried in the hand.
func deliver(seat: int, tray: Vessel, desk_top: Vector3, carried: Array = []) -> Dictionary:
	var res := {"ok": false, "line": "", "served": [], "delivered": []}
	var mine := open_for_seat(seat)
	var pool: Array = tray.tray_items.duplicate() if tray else carried.duplicate()
	if pool.is_empty():
		res["line"] = RecipeBook.line("no_tray")
		return _finish(seat, res, false)       # nothing was handed over: not a wrong delivery
	if mine.is_empty():
		res["line"] = RecipeBook.line("wrong_seat")
		return _finish(seat, res)
	if mine.any(func(o): return o.get("ghost", false)):
		# nobody answers at 27: the food just stays on the desk
		var p: Pickable = pool[0]
		_take_off(p, tray)
		p.item.global_position = _spot(seat, p.item, desk_top)
		p.set_enabled(false)
		p.set_meta("served", seat)
		for o in mine:
			o["status"] = "delivered_nobody"
			orders.erase(o)
		orders_changed.emit()
		GuideManager.notify("deliver:%d" % seat)
		for o in mine:
			_close_task(o)
		AudioDirector.play("putdown", desk_top)
		res["ok"] = true
		last_line = ""
		last_ok = true
		return res
	var used: Array = []
	var fail_line := ""
	for o in mine:
		var picks: Array = []
		var ok_all := true
		for need in o["items"]:
			var best: Pickable = null
			var best_j: Array = [false, "wrong_menu", ""]
			for p in pool:
				if p in used or p in picks:
					continue
				var v := Vessel.of(p)
				if v == null:
					continue
				var j := RecipeBook.judge(v.dish, need, o["extras"] if need == o["menu"] or (o["menu"] == "ramen_set" and need == "egg_ramen") else [], o["request"])
				if j[0]:
					best = p
					best_j = j
					break
				elif v.dish.get("menu", "") == need and GameState.simple:
					# 간단 버전: 실패는 가볍게 — 맞는 메뉴면 탔거나 덜 익어도 받는다 (다시 만들 필요 없음)
					best = p
					best_j = [true, "meh", String(j[1])]
					res["meh"] = String(j[1])
					break
				elif v.dish.get("menu", "") == need and best == null:
					best_j = j   # right dish, wrong quality: remember why
			if best == null:
				ok_all = false
				if fail_line == "":
					fail_line = RecipeBook.line(best_j[1], best_j[2])
				break
			picks.append(best)
		if ok_all:
			used += picks
			res["served"].append(o)
	if res["served"].is_empty():
		res["line"] = fail_line if fail_line != "" else RecipeBook.line("wrong_menu")
		_redo(mine)
		return _finish(seat, res)
	# success: dishes leave the tray and sit on the desk (biggest first, so they all fit)
	used.sort_custom(func(a, b):
		var ra := DeliveryPoint.xz_rect(a.item)
		var rb := DeliveryPoint.xz_rect(b.item)
		return ra.get_area() > rb.get_area())
	var i := 0
	for p in used:
		_take_off(p, tray)
		var item: Node3D = p.item
		item.global_position = _spot(seat, item, desk_top + Vector3(-0.2 + 0.2 * i, 0.002, 0.05))
		p.set_enabled(false)
		p.set_meta("served", seat)
		res["delivered"].append(p)
		i += 1
	for o in res["served"]:
		orders.erase(o)
		o["status"] = "served"
		served.append(o)
		revenue += int(o["price"])
		order_served.emit(o)
	orders_changed.emit()
	GuideManager.notify("deliver:%d" % seat)
	for o in res["served"]:
		_close_task(o)                   # after the notify, so 'task finished' hooks still run
	AudioDirector.play("putdown", desk_top)
	res["ok"] = true
	res["line"] = RecipeBook.line("ok")
	if res.has("meh"):
		meh += 1
		res["line"] = RecipeBook.MEH.get(String(res["meh"]), "…음, 그냥 먹을게요.")
	var ramen: bool = res["served"].any(func(o): return String(o.get("menu", "")).contains("ramen") or o.get("menu", "") in ["jjapaghetti", "buldak"])
	while not ramen and String(res["line"]).contains("라면"):     # "라면 맛있어요" only for noodles
		res["line"] = RecipeBook.line("ok")
	return _finish(seat, res)



## A served dish leaves the tray / the hand and becomes part of the desk.
func _take_off(p: Pickable, tray: Vessel) -> void:
	if tray:
		tray.tray_remove(p)
	else:
		p.held = false
		if p.item.get_parent() != p.home_parent:
			p.item.reparent(p.home_parent, true)
		p.item.rotation = Vector3(0, p.item.rotation.y, 0)

## The order is done: its guide task goes too, whatever steps were skipped or done out of order
## (coffee before ice, a cup taken early…). A leftover task used to block the next job.
func _close_task(o: Dictionary) -> void:
	if not GameState.simple:
		return                           # the old flow still has its back-to-the-counter step after delivering
	var t: GuideTask = o.get("task")
	if t and GuideManager.get_task(t.id) != null:
		GuideManager.remove_task(t.id)


func _finish(seat: int, res: Dictionary, count := true) -> Dictionary:
	if not res["ok"] and count:
		failed += 1
	last_line = res["line"]
	last_ok = res["ok"]
	if hud:
		hud.toast("talk", "%02d번 손님" % seat, res["line"], 4.0)
	delivery_result.emit(seat, res["ok"], res["line"])
	return res


## The customer refused the dish: the order's guide goes back to the first cooking step and
## says so — before, the job just stayed on "배달하세요" and nothing told you to cook again.
func _redo(mine: Array) -> void:
	for o in mine:
		var t: GuideTask = o.get("task")
		if t == null or t.steps.size() < 2:
			continue
		t.restart_from(String(t.steps[1].get("id")))
		GuideManager.select_task(t.id)
		if hud:
			hud.toast("order", "다시 만들어 주세요 · %02d번 %s" % [int(o["seat"]), RecipeBook.MENUS.get(o["menu"], {}).get("name", "")],
				"쟁반의 음식은 쓰레기통에 버리고 처음부터 다시 조리하세요.", 6.0)
