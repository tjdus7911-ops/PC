class_name ServiceSystem
extends Node
## Hall-side jobs (everything that is not cooking). CookingSystem asks this first.
##   여분 장비 + 좌석 장비      → 교체 (고장 난 장비가 손에 들림)
##   고장 장비 + 수거함         → 넣기
##   빈손 + 멈춘 PC 본체        → 전원 버튼 길게 누르기 (재부팅)
##   점보롤 휴지 + 휴지걸이     → 채우기
##   쟁반 + 손님이 떠난 책상    → 쓰레기·그릇 담기
##   쟁반(쓰레기) + 쓰레기통    → 버리기      쟁반(그릇) + 싱크대 → 설거지통에 넣기
##   행주 + 치운 책상           → 닦기 (좌석이 다시 '빈자리'가 됨)

const MESS_MODELS := [["cupnoodle_empty", "빈 컵라면 용기"], ["floor_can", "빈 캔"], ["tissue_crumpled", "구겨진 휴지"],
	["snack_wrapper", "과자 봉지"]]
const SPARE_KIND := {"mouse": "spare_mouse", "keyboard": "spare_keyboard", "headset": "spare_headset"}

var level: Node
var player: Node
var hud: HUD
var seats: SeatSystem
var requests: RequestManager
var orders: OrderManager
var spots: Dictionary = {}              ## target id → DeviceSpot
var mess: Dictionary = {}               ## seat → Array[Pickable] left on the desk
var tray_load: Dictionary = {}          ## tray Pickable → {seat, trash: Array[Pickable], dishes: Array[Pickable]}
var collected: Dictionary = {}          ## seat → true once its mess is off the desk
var tray_rag: Dictionary = {}           ## tray Pickable → [rag Pickable, rag home Transform3D] (간단 버전)
var toilet_empty := false
var _n := 0
var _rng := RandomNumberGenerator.new()


func setup(lvl: Node, seat_sys: SeatSystem, req: RequestManager, om: OrderManager) -> void:
	level = lvl
	seats = seat_sys
	requests = req
	orders = om
	_rng.seed = 2011
	seats.logged_out.connect(_on_logout)
	# trash bins are guide targets for 좌석 정리
	for st in level.cooking.stations:
		if st.stype == "trash" and not GuideManager.has_target(st.target_id):
			GuideManager.register_target(st.target_id, st, {"label": "쓰레기통"})


# ------------------------------------------------------------------ request prep
## Make sure every target the request's guide steps point at exists.
func prepare_request(r: Dictionary) -> void:
	var seat: int = r["seat"]
	match r["type"]:
		"mouse", "keyboard", "headset":
			spot(r["dev"], seat)
		"reboot":
			spot("pc", seat)
		"toilet_paper":
			toilet_empty = true
		"clean":
			var dishes := 0
			for p in mess.get(seat, []):
				if Vessel.of(p):
					dishes += 1
			r["dishes"] = dishes


func spot(dev: String, seat: int) -> DeviceSpot:
	var tid := "pc_%02d" % seat if dev == "pc" else "dev_%s_%02d" % [dev, seat]
	if spots.has(tid) and is_instance_valid(spots[tid]):
		return spots[tid]
	var prop := level.scene.find_child("%s_%02d" % [dev, seat], true, false) as Node3D
	if prop == null:
		push_warning("device prop missing: %s_%02d" % [dev, seat])
		return null
	var d := DeviceSpot.make(prop, seat, dev)
	spots[tid] = d
	GuideManager.register_target(tid, d, {"label": d.display_name})
	return d


# ------------------------------------------------------------------ verbs
func verb_for(held: Pickable, target: Interactable) -> String:
	if held == null:
		if target is DeviceSpot and (target as DeviceSpot).dev == "pc":
			return "전원 버튼 누르기 (재부팅)" if seats.seats[(target as DeviceSpot).seat]["frozen"] else ""
		return ""
	if target is DeviceSpot:
		var d := target as DeviceSpot
		return "교체하기" if d.dev != "pc" and held.kind == SPARE_KIND.get(d.dev, "-") and _broken(d) else ""
	if target.target_id == "broken_box":
		return "넣기" if held.kind.begins_with("broken_") else ""
	if target.target_id == "cctv":
		return "하드디스크 연결" if held.kind == "clue_hard_disk" else ""
	if target.target_id == "toilet_paper":
		return "휴지 채우기" if held.kind == "toilet_roll" else ""
	if held.kind == "serving_tray" and target is Pickable and (target as Pickable).kind == "cleaning_rag" \
			and not tray_rag.has(held):
		return "쟁반에 행주 올리기"
	if target is DeliveryPoint:
		var seat := (target as DeliveryPoint).seat
		if held.kind == "serving_tray" and GameState.simple and tray_rag.has(held) \
				and seats.seats[seat]["status"] == "cleaning" and not _has_mess(seat):
			return "책상 닦기"
		if held.kind == "serving_tray" and _has_mess(seat) and orders.open_for_seat(seat).is_empty():
			if GameState.simple:
				return "쓰레기 담고 책상 닦기" if tray_rag.has(held) else "쓰레기 담기"
			return "쓰레기·그릇 담기"
		if held.kind == "cleaning_rag" and seats.seats[seat]["status"] == "cleaning" and not _has_mess(seat):
			return "책상 닦기"
	if tray_load.has(held):
		if target is Station and (target as Station).stype == "trash" and (not tray_load[held]["trash"].is_empty() \
				or (GameState.simple and not tray_load[held]["dishes"].is_empty())):
			return "쓰레기 버리기"
		if target is Station and (target as Station).stype == "sink" and not tray_load[held]["dishes"].is_empty():
			return "그릇 넣기"
	return ""


func empty_use(target: Interactable) -> bool:
	if target is DeviceSpot and (target as DeviceSpot).dev == "pc":
		var d := target as DeviceSpot
		if seats.seats[d.seat]["frozen"]:
			seats.reboot(d.seat)
		elif hud:
			hud.flash_hint("정상 작동 중인 컴퓨터예요")
		return true
	if target is DeviceSpot:
		if hud:
			hud.flash_hint("여분 장비를 들고 사용하세요")
		return true
	return false


func use_with(held: Pickable, target: Interactable) -> bool:
	if verb_for(held, target) == "":
		return false
	if target is DeviceSpot:
		return _swap(held, target as DeviceSpot)
	if held.kind == "serving_tray" and target is Pickable and (target as Pickable).kind == "cleaning_rag":
		_rag_onto_tray(held, target as Pickable)
		return true
	if target.target_id == "cctv":
		hud.cctv.open(true)
		GuideManager.notify("interact:cctv")
		return true
	if target.target_id == "broken_box":
		var dev := held.kind.trim_prefix("broken_")
		_consume_held()
		AudioDirector.play("putdown", target.global_position)
		GuideManager.notify("bin:" + dev)
		return true
	if target.target_id == "toilet_paper":
		_consume_held()
		toilet_empty = false
		AudioDirector.play("plastic_bag", target.global_position)
		GuideManager.notify("refill:toilet")
		return true
	if target is DeliveryPoint:
		var seat := (target as DeliveryPoint).seat
		if held.kind == "serving_tray":
			var done := true
			if _has_mess(seat):
				done = _collect(held, seat)
			elif hud and not tray_rag.has(held):
				hud.flash_hint("행주를 쟁반에 올려야 닦을 수 있어요")
			if done and GameState.simple and tray_rag.has(held):   # 쟁반 위 행주로 담기 + 닦기를 한 번에
				AudioDirector.play("rag_wipe", target.global_position)
				collected.erase(seat)
				seats.mark_clean(seat)
			return done
		if held.kind == "cleaning_rag":
			AudioDirector.play("rag_wipe", target.global_position)
			collected.erase(seat)
			seats.mark_clean(seat)
			return true
	if tray_load.has(held):
		var load: Dictionary = tray_load[held]
		if target is Station and (target as Station).stype == "trash":
			for p in load["trash"]:
				_free(p)
			load["trash"] = []
			if GameState.simple:               # dishes go to the sink by themselves; the rag goes home
				for p in load["dishes"]:
					_free(p)
				load["dishes"] = []
				_rag_home(held)
			AudioDirector.play("trash_dump", target.global_position)
			GuideManager.notify("dump:%d" % int(load["seat"]))
		elif target is Station and (target as Station).stype == "sink":
			for p in load["dishes"]:
				_free(p)
			load["dishes"] = []
			AudioDirector.play("water_fill", target.global_position)
			GuideManager.notify("wash:%d" % int(load["seat"]))
		if load["trash"].is_empty() and load["dishes"].is_empty():
			tray_load.erase(held)
		return true
	return false


func _broken(d: DeviceSpot) -> bool:
	return not requests.find(d.dev, d.seat).is_empty()


# ------------------------------------------------------------------ device swap
func _swap(spare: Pickable, d: DeviceSpot) -> bool:
	var old: Node3D = d.prop
	var xf := old.global_transform
	# the spare becomes the seat's device …
	player.held = null
	spare.held = false
	spare.item.reparent(level.scene, false)
	spare.item.global_transform = xf
	spare._set_physics(false)
	spare.set_enabled(false)
	spare.set_meta("installed", d.seat)
	spare.item.name = "%s_%02d_new%d" % [d.dev, d.seat, _n]
	_n += 1
	level.pickables.erase(spare)
	d.rebind(spare.item)
	# … and the broken one goes into your hand
	old.name = "broken_%s_%02d" % [d.dev, d.seat]
	var bp := Pickable.attach(old, "broken_" + d.dev, "고장 난 " + DeviceSpot.LABELS[d.dev], "", "pickup")
	level.pickables.append(bp)
	player.held = bp
	bp.home_parent = level.scene
	bp.take(player.hand)
	if hud:
		hud.show_hold_hint(bp.display_name)
	AudioDirector.play("pickup", xf.origin)
	GuideManager.notify("swap:%s:%d" % [d.dev, d.seat])
	return true


# ------------------------------------------------------------------ seat mess
func _on_logout(seat: int) -> void:
	# a customer who leaves takes their unserved orders with them (otherwise the seat could never be cleaned)
	var gone: Array = orders.open_for_seat(seat).filter(func(o): return not o.get("ghost", false))
	for o in gone:
		orders.vanish(o)
	if not gone.is_empty() and hud:
		hud.toast("order", "주문 취소 · %02d번 좌석" % seat, "손님이 나가서 주문이 취소됐어요.", 4.0)
	if seats.seats[seat]["status"] != "cleaning":     # logout(num, false): nothing left behind
		return
	var items: Array = []
	for p in level.pickables:
		if is_instance_valid(p) and p.get_meta("served", -1) is int and int(p.get_meta("served", -1)) == seat:
			items.append(p)
	var dp: DeliveryPoint = level.cooking.deliveries.get(seat)
	if dp == null:
		return
	var count := 2 + _rng.randi_range(0, 1)
	for i in count:
		var m: Array = MESS_MODELS[_rng.randi_range(0, MESS_MODELS.size() - 1)]
		var root := Models.visual(m[0])
		if root == null:
			continue
		_n += 1
		root.name = "mess_%02d_%d" % [seat, _n]
		level.scene.add_child(root)
		root.rotation.y = _rng.randf() * TAU
		root.global_position = dp.desk_top
		var spot := dp.free_spot(root, level.scene, Vector2(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.15, 0.1)))
		if not dp.last_clean:
			dp.placed.erase(root)          # the desk is full: leave no more trash than fits
			root.queue_free()
			break
		root.global_position = spot + Vector3(0, 0.002, 0)
		var p := Pickable.attach(root, "trash_" + m[0], m[1], "", "plastic_bag")
		p.set_enabled(false)           # cleared with a tray, not one by one
		level.pickables.append(p)
		items.append(p)
	mess[seat] = items
	requests.create("clean", seat)


func _has_mess(seat: int) -> bool:
	return not mess.get(seat, []).is_empty()


func _collect(tray: Pickable, seat: int) -> bool:
	var load: Dictionary = tray_load.get(tray, {"seat": seat, "trash": [], "dishes": []})
	var i := 0
	for p in mess[seat]:
		if not is_instance_valid(p):
			continue
		p.item.reparent(tray.item, false)
		p.item.position = Vector3(-0.15 + 0.1 * (i % 4), 0.012 + 0.03 * (i / 4), -0.06 + 0.12 * (i % 2))
		p.item.rotation = Vector3(0, i * 0.7, 0)
		p.set_enabled(false)
		if Vessel.of(p):
			load["dishes"].append(p)
		else:
			load["trash"].append(p)
		i += 1
	mess.erase(seat)
	tray_load[tray] = load
	collected[seat] = true
	AudioDirector.play("tray_set", tray.item.global_position)
	GuideManager.notify("collect:%d" % seat)
	return true


## 간단 버전: 쟁반을 든 채 행주에 E → 행주가 쟁반 위로.
func _rag_onto_tray(tray: Pickable, rag: Pickable) -> void:
	tray_rag[tray] = [rag, rag.item.global_transform]
	rag.item.reparent(tray.item, false)
	rag.item.position = Vector3(0.14, 0.015, 0.08)
	rag.item.rotation = Vector3.ZERO
	rag.set_enabled(false)
	rag._set_physics(false)
	AudioDirector.play("tray_set", tray.item.global_position)
	GuideManager.notify("pickup:cleaning_rag")


## The rag goes back to its spot on the counter after the trash is emptied.
func _rag_home(tray: Pickable) -> void:
	if not tray_rag.has(tray):
		return
	var rag: Pickable = tray_rag[tray][0]
	var home: Transform3D = tray_rag[tray][1]
	tray_rag.erase(tray)
	if not is_instance_valid(rag):
		return
	rag.item.reparent(rag.home_parent, false)
	rag.item.global_transform = home
	rag._set_physics(true)
	rag.set_enabled(true)


func _free(p: Pickable) -> void:
	level.pickables.erase(p)
	if is_instance_valid(p) and p.item:
		p.item.queue_free()


func _consume_held() -> void:
	var p: Pickable = player.held
	player.held = null
	if hud:
		hud.show_hold_hint("")
	_free(p)
