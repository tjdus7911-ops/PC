class_name OrderManager
extends Node
## Food orders. Each order generates a GuideTask from its recipe, so the guide pointer walks
## the player through 냄비 → 싱크대 → … → 좌석. Delivery is judged dish by dish.

signal order_created(order: Dictionary)
signal order_served(order: Dictionary)
signal delivery_result(seat: int, ok: bool, line: String)
signal orders_changed

const REQUEST_TEXT := {"no_break": "계란은 터뜨리지 말아주세요.", "": ""}

var hud: HUD
var orders: Array = []        ## open orders
var served: Array = []
var revenue := 0
var _next := 1
var last_line := ""
var last_ok := false


func create(seat: int, menu: String, extras: Array = [], request := "", select := false) -> Dictionary:
	var info: Dictionary = RecipeBook.MENUS[menu]
	var o := {"id": "order_%d" % _next, "seat": seat, "menu": menu, "extras": extras, "request": request,
		"items": info.get("items", [menu]), "status": "pending", "price": info["price"]}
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


## Serve whatever is on `tray` (a Vessel of type tray) to `seat`.
## Returns {ok, line, served: Array[order], delivered: Array[Pickable]}.
func deliver(seat: int, tray: Vessel, desk_top: Vector3) -> Dictionary:
	var res := {"ok": false, "line": "", "served": [], "delivered": []}
	var mine := open_for_seat(seat)
	if tray == null or tray.tray_items.is_empty():
		res["line"] = RecipeBook.line("no_tray")
		return _finish(seat, res)
	if mine.is_empty():
		res["line"] = RecipeBook.line("wrong_seat")
		return _finish(seat, res)
	var used: Array = []
	var fail_line := ""
	for o in mine:
		var picks: Array = []
		var ok_all := true
		for need in o["items"]:
			var best: Pickable = null
			var best_j: Array = [false, "wrong_menu", ""]
			for p in tray.tray_items:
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
		return _finish(seat, res)
	# success: dishes leave the tray and sit on the desk
	var i := 0
	for p in used:
		tray.tray_items.erase(p)
		var item: Node3D = p.item
		item.reparent(p.home_parent, true)
		item.global_position = desk_top + Vector3(-0.2 + 0.2 * i, 0.002, 0.05)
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
	AudioDirector.play("putdown", desk_top)
	res["ok"] = true
	res["line"] = RecipeBook.line("ok")
	return _finish(seat, res)


func _finish(seat: int, res: Dictionary) -> Dictionary:
	last_line = res["line"]
	last_ok = res["ok"]
	if hud:
		hud.toast("talk", "%02d번 손님" % seat, res["line"], 4.0)
	delivery_result.emit(seat, res["ok"], res["line"])
	return res
