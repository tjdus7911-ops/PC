class_name CookingSystem
extends Node
## Kitchen rules. "Hold A, press E/left-click on B":
##   냄비/컵 + 싱크대 → 물 받기 / (익은 면) 물 버리기      냄비·팬 + 인덕션·조리기 → 올리기
##   재료 + 냄비/팬/그릇/컵 → 넣기 (소스·케첩·마요·분말은 도구라 줄지 않음)
##   냄비·팬 + 그릇·접시 → 담기 (반대로 들어도 됨)         냉동식품 + 튀김기 → 넣기, 접시 + 튀김기 → 건지기
##   즉석밥·핫도그 + 전자레인지 → 데우기                     컵 + 제빙기 → 얼음, 컵 + 커피머신 → 추출
##   음식 + 쟁반 / 쟁반 + 음식 → 쟁반에 담기                쟁반 + 좌석 → 배달      무엇이든 + 쓰레기통 → 버리기
## Empty hands: E on a pot/pan on a hot burner → 젓기/볶기 (empty pan → 기름 두르기),
##              E on a burner → 전원, E on fridge/freezer → 꺼내기, E on microwave → 꺼내기.

const RESTOCK := ["rice", "spam_slice", "dumpling", "hotdog_frozen",                # prep table: a fresh one comes back
	"ramen_pack", "ramen_noodle", "jjapa_pack", "buldak_pack", "soup_packet", "jjapa_sauce",
	"buldak_sauce", "tteok_sauce", "ramen_bowl", "plate", "plastic_cup",
	"spare_mouse", "spare_keyboard", "spare_headset", "toilet_roll"]   # counter / storage stock
const STATIONS := [
	# prop name, type, label, guide id
	["sink_unit_01", "sink", "싱크대", "sink"],
	["induction_01", "burner", "인덕션", "induction"],
	["induction_b", "burner", "인덕션", "induction_b"],
	["ramen_cooker_01", "cooker", "라면 조리기", "ramen_cooker"],
	["deep_fryer_01", "fryer", "튀김기", "fryer"],
	["microwave_01", "microwave", "전자레인지", "microwave"],
	["ice_maker_01", "ice_maker", "제빙기", "ice_maker"],
	["coffee_machine_01", "coffee", "커피머신", "coffee_machine"],
	["fridge_01", "source", "냉장고", "fridge"],
	["freezer_01", "source", "냉동고", "freezer"],
	["drink_fridge_01", "source", "음료 냉장고", "drink_fridge"],
	["drink_fridge_b", "source", "음료 냉장고", "drink_fridge_b"],
	["ingr_egg_tray_01", "source", "계란 보관함", "egg_tray"],
]
const SOURCE_OPTIONS := {
	"fridge": ["kimchi", "spam_slice", "cheese", "green_onion", "rice", "tteok", "fishcake"],
	"freezer": ["fries_frozen", "nugget_frozen", "hotdog_frozen", "dumpling"],
	"drink_fridge": ["soda_can"], "drink_fridge_b": ["soda_can"], "egg_tray": ["egg"],
}

var level: Node
var player: Node
var hud: HUD
var orders: OrderManager
var service: ServiceSystem              ## hall jobs (장비 교체·좌석 정리·휴지) — asked first
var stations: Array[Station] = []
var vessels: Array[Vessel] = []
var deliveries: Dictionary = {}        ## seat → DeliveryPoint
var _restock_q: Array = []
var _spawn_n := 0


func setup(lvl: Node) -> void:
	level = lvl
	_spawn_oil()
	for p in level.pickables:
		_register_pickable(p)
	for row in STATIONS:
		var prop := level.scene.find_child(row[0], true, false) as Node3D
		if prop == null:
			push_warning("station prop missing: " + row[0])
			continue
		var st := Station.make(prop, row[1], row[2], row[3])
		_make_snaps(st, prop)
		for k in SOURCE_OPTIONS.get(row[3], []):
			st.options.append(k)
		stations.append(st)
	for t in level.scene.find_children("trash_can_*", "MeshInstance3D", true, false):
		var p3: Vector3 = (t as Node3D).global_position
		if p3.x > 11.5 and p3.z > -3.6:    # counter & kitchen bins
			stations.append(Station.make(t, "trash", "쓰레기통", "trash_kitchen" if p3.x > 13 else "trash_counter"))
	for num in level.seats:
		var sp: Node3D = level.seats[num]
		var top: Vector3 = sp.global_position + Vector3(0, 0.27, -0.45)
		deliveries[num] = DeliveryPoint.make(self, num, top, 0.0)


func _make_snaps(st: Station, prop: Node3D) -> void:
	var meshes: Array = prop.find_children("*", "MeshInstance3D", true, false)
	if prop is MeshInstance3D:
		meshes.append(prop)
	var bb := AABB()
	var first := true
	for m in meshes:
		var g := (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		bb = g if first else bb.merge(g)
		first = false
	match st.stype:
		"cooker":
			for x in [-0.15, 0.15]:
				st.snaps.append(prop.global_transform * Vector3(x, 0.208, 0.02))
		"burner":
			st.snaps.append(prop.global_transform * Vector3(0, 0.066, -0.035))
		_:
			st.snaps.append(Vector3(bb.get_center().x, bb.end.y, bb.get_center().z))


## 식용유: a bottle beside the induction (Blender (15.88, 3.02) on the cooker counter, top 0.86).
## Hold it and E on the pan to oil it (empty-handed E on a hot pan still works too). A tool: it
## is not used up. Built here so the kitchen props / Blender scene stay as they are.
const OIL_SPOT := Vector3(15.88, 0.86, -3.02)       # Godot coords


func _spawn_oil() -> void:
	if level == null or level.get_pickable("cooking_oil_01") != null:
		return
	var root := Node3D.new()
	root.name = "cooking_oil_01"
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.032; cyl.bottom_radius = 0.036; cyl.height = 0.22
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.93, 0.72, 0.18)
	m.roughness = 0.25
	m.metallic_specular = 0.8
	cyl.material = m
	body.mesh = cyl
	body.position = Vector3(0, 0.11, 0)
	body.name = "bottle"
	root.add_child(body)
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.0365; bm.bottom_radius = 0.0365; bm.height = 0.07
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.95, 0.95, 0.9)
	bm.material = lm
	band.mesh = bm
	band.position = Vector3(0, 0.1, 0)
	band.name = "label"
	root.add_child(band)
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.014; cm.bottom_radius = 0.02; cm.height = 0.04
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.8, 0.12, 0.1)
	cm.material = rm
	cap.mesh = cm
	cap.position = Vector3(0, 0.24, 0)
	cap.name = "cap"
	root.add_child(cap)
	level.scene.add_child(root)
	root.global_position = OIL_SPOT
	var p := Pickable.attach(root, "cooking_oil", "식용유", "cooking_oil", "pickup")
	level.pickables.append(p)
	GuideManager.register_target("cooking_oil", p, {"label": "식용유"})


func _register_pickable(p: Pickable) -> void:
	if Vessel.TYPE_OF_KIND.has(p.kind) and not p.item.has_meta("vessel"):
		vessels.append(Vessel.attach(p))
	if p.kind in RESTOCK and not p.has_meta("restock_hooked"):
		p.set_meta("restock_hooked", true)
		p.set_meta("home_xf", p.item.global_transform)
		p.picked.connect(_on_restock_pick, CONNECT_ONE_SHOT)


# ------------------------------------------------------------------ frame
func _process(delta: float) -> void:
	for st in stations:
		st.tick(delta)
	for v in vessels:
		if not is_instance_valid(v) or v.item == null:
			continue
		var on: Station = null
		if not v.pickable.held and v.is_cookware():
			on = _station_under(v.item.global_position)
		if on != null and v.on_station == null:
			GuideManager.notify("heat:" + v.vtype)   # set on a burner, by E or by right click
		if on != null and on.powered:
			_warn_burning(v)
		v.on_station = on
		v.tick(delta, on != null and on.powered)
	for r in _restock_q.duplicate():
		r["t"] -= delta
		if r["t"] <= 0.0:
			_restock_q.erase(r)
			_respawn(r)


func _station_under(pos: Vector3) -> Station:
	for st in stations:
		if st.stype != "burner" and st.stype != "cooker":
			continue
		for s in st.snaps:
			if Vector2(pos.x - s.x, pos.z - s.z).length() < 0.16 and absf(pos.y - s.y) < 0.12:
				return st
	return null


## Snap a pot/pan put down near a burner onto the burner.
## A resting tray whose top is under `point` (right-click put-down aims there), or null.
func tray_at(point: Vector3, exclude: Pickable = null) -> Vessel:
	for v in vessels:
		if not is_instance_valid(v) or v.vtype != "tray" or v.pickable.held or v.pickable == exclude:
			continue
		var r := DeliveryPoint.xz_rect(v.item)
		var dy := point.y - v.item.global_position.y      # level colliders are boxes: the hit can be above the real top
		if r.grow(0.02).has_point(Vector2(point.x, point.z)) and dy > -0.06 and dy < 0.4:
			return v
	return null


func adjust_drop(p: Pickable, point: Vector3) -> Vector3:
	var v := Vessel.of(p)
	if v == null or not v.is_cookware():
		return point
	var best := point
	var bd := 0.32
	for st in stations:
		if st.stype != "burner" and st.stype != "cooker":
			continue
		for s in st.snaps:
			var d := Vector2(point.x - s.x, point.z - s.z).length()
			if d < bd and absf(point.y - s.y) < 0.25 and _snap_free(s, v):
				bd = d
				best = s
	return best


func _snap_free(s: Vector3, me: Vessel) -> bool:
	for v in vessels:
		if v != me and is_instance_valid(v) and not v.pickable.held and v.item.global_position.distance_to(s) < 0.1:
			return false
	return true


# ------------------------------------------------------------------ verbs
## Prompt text for using `held` on `target` ("" = no combination).
func verb_for(held: Pickable, target: Interactable) -> String:
	if service:
		var sv := service.verb_for(held, target)
		if sv != "":
			return sv
		if target is DeviceSpot:
			return ""
	var hv := Vessel.of(held) if held else null
	var ing := _ingredient_of(held) if held else ""
	if held == null:
		if target is Station:
			var pv := _pan_on(target as Station)
			if pv:                               # E on the burner under a hot pan works the pan
				if not pv.oil:
					return "기름 두르기"
				if not pv.contents.is_empty():
					return "볶기"
			return (target as Station).verb
		var tv0 := Vessel.of(target)
		if tv0 and tv0.vtype == "pan" and tv0.heating and not tv0.oil:
			return "기름 두르기"
		if tv0 and tv0.wants_stir():
			return "볶기" if tv0.vtype == "pan" else "젓기"
		var burner := _burner_under(tv0)
		if burner:
			# a pot sitting on the burner covers it: E works the burner, left click lifts the pot
			return "전원 끄기" if burner.powered else "전원 켜기"
		return ""
	if target is DeliveryPoint:
		if hv and hv.vtype == "tray":
			return "배달하기"
		return "내려놓기 (배달)" if _servable(hv) else ""
	if target is Station:
		var st := target as Station
		match st.stype:
			"sink":
				if hv and hv.vtype == "pot":
					return "물 버리기" if hv.water and _any_cooked(hv) else ("물 받기" if not hv.water else "")
				return "물 받기" if hv and hv.vtype == "cup" and hv.liquid == "" else ""
			"burner", "cooker":
				if hv and hv.is_cookware():
					return "올리기"
				if st.stype == "cooker" and held.kind in COOKER_PACKS:
					return "조리기에 넣기"
				var pv0 := _vessel_on(st)
				if hv and hv.vtype in ["bowl", "plate"] and pv0 and not pv0.contents.is_empty():
					return "담기"
				var uv := _vessel_on(st)
				if ing != "" and uv and FoodDB.TOOL_ADDS.has(held.kind) and uv.has(ing) and uv.wants_stir():
					return "볶기" if uv.vtype == "pan" else "젓기"
				return "넣기" if ing != "" and uv != null else ""
			"fryer":
				if ing in ["fries", "nugget"]:
					return "튀김기에 넣기"
				return "건지기" if hv and hv.vtype == "plate" and not st.fry.is_empty() else ""
			"microwave":
				return "데우기" if st.micro_item == null and held.kind in ["rice", "hotdog_frozen"] else ""
			"ice_maker":
				return "얼음 담기" if hv and hv.vtype == "cup" and not hv.ice else ""
			"coffee":
				return "커피 추출" if hv and hv.vtype == "cup" and hv.liquid == "" else ""
			"trash":
				return "버리기"
		return ""
	var tv := Vessel.of(target)
	if tv == null:
		if hv and hv.vtype == "cup" and target is Pickable and (target as Pickable).kind == "icetea_powder":
			return "분말 넣기"
		if hv and hv.vtype == "bowl" and target is Pickable and _bowl_sauce(hv) == (target as Pickable).kind:
			return "소스 넣기"
		return ""
	if held.kind == "ladle" and tv.vtype == "pot" and not tv.contents.is_empty():
		return "국자로 젓기" + (" (계란이 터져요)" if tv.has("egg") else "")
	if held.kind == "cooking_oil":
		return "기름 두르기" if tv.vtype == "pan" and not tv.oil else ""
	if tv.vtype == "tray" and hv and hv.vtype in ["bowl", "plate", "cup", "can"] and not hv.is_empty():
		return "쟁반에 담기"
	if hv and hv.vtype == "tray" and tv.vtype in ["bowl", "plate", "cup", "can"] and not tv.is_empty():
		return "쟁반에 담기"
	if hv and hv.is_cookware() and tv.vtype in ["bowl", "plate"]:
		return "담기"
	if hv and hv.vtype in ["bowl", "plate"] and tv.is_cookware():
		return "담기"
	if ing != "" and FoodDB.TOOL_ADDS.has(held.kind) and tv.has(ing) and tv.wants_stir():
		return "볶기" if tv.vtype == "pan" else "젓기"     # already in: E stirs, not a second helping
	if ing != "" and tv.vtype != "tray" and tv.vtype != "can":
		return "넣기"
	return ""


# ------------------------------------------------------------------ actions
## Empty-handed use. Returns true if something happened (otherwise the caller picks up).
func empty_use(target: Interactable) -> bool:
	if service and service.empty_use(target):
		return true
	if target is Station:
		var st := target as Station
		match st.stype:
			"burner", "cooker":
				var pv := _pan_on(st)
				if pv and not pv.oil:
					return pv.add_oil()
				if pv and not pv.contents.is_empty():
					return _stir(pv)
				var pot := _vessel_on(st)
				if st.stype == "cooker" and pot and not pot.contents.is_empty() and pot.vtype == "pot":
					# 그릇을 먼저 내려놓고 빈손으로 조리기에 E → 옆에 놓인 빈 그릇에 담는다 (불은 그대로)
					if _raw_on_cooker(pot):      # 아직 익는 중 (힌트만, 불은 그대로)
						return true
					var bowl := _empty_dish_near(st.global_position)
					if bowl and pot.pour_into(bowl):
						return true
					if hud:
						hud.flash_hint("그릇을 들고 E를 누르거나, 빈 그릇을 조리기 옆에 놓으세요")
					return true
				st.set_power(not st.powered)
				return true
			"source":
				if st.options.size() == 1 or hud == null:
					take_from_source(st, st.options[0])
				else:
					_choose_source(st)
				return true
			"microwave":
				if st.micro_item:
					var p := st.microwave_take()
					_give(p)
				return true
		if hud:
			hud.flash_hint(_hint_for(st))
		return true
	var v := Vessel.of(target)
	if v:
		if v.vtype == "pan" and v.heating and not v.oil:
			return v.add_oil()
		if v.wants_stir():
			return _stir(v)
		var burner := _burner_under(v)
		if burner and burner.stype == "cooker":
			return empty_use(burner)      # 조리기 위 냄비에 빈손 E = 조리기에 E (옆 그릇에 담기)
		if burner:
			burner.set_power(not burner.powered)
			return true
	return false


## The burner / ramen cooker a pot or pan is standing on (if any).
func _burner_under(v: Vessel) -> Station:
	if v == null or not (v.vtype in ["pot", "pan"]) or v.pickable == null or v.pickable.held:
		return null
	var st = v.on_station
	if st is Station and is_instance_valid(st) and (st as Station).stype in ["burner", "cooker"]:
		return st
	return null


func _hint_for(st: Station) -> String:
	match st.stype:
		"sink": return "냄비나 컵을 들고 사용하세요"
		"fryer": return "냉동식품이나 접시를 들고 사용하세요"
		"ice_maker", "coffee": return "컵을 들고 사용하세요"
		"trash": return "버릴 것을 들고 사용하세요"
	return ""


func _choose_source(st: Station) -> void:
	var labels: Array = []
	for k in st.options:
		labels.append(FoodDB.SPAWN[k][1])
	labels.append("닫기")
	hud.show_dialogue(st.display_name, "무엇을 꺼낼까요?", labels)
	var i: int = await hud.dialogue_choice
	if i < st.options.size():
		take_from_source(st, st.options[i])


func take_from_source(st: Station, kind: String) -> Pickable:
	if player.held != null:
		return null
	AudioDirector.play("door_metal" if st.stype == "source" and kind != "egg" else "pickup", st.global_position, -10.0)
	var p := spawn(kind, st.top_point())
	_give(p)
	return p


func spawn(kind: String, at: Vector3) -> Pickable:
	var spec: Array = FoodDB.SPAWN[kind]
	var root := Models.visual(spec[0])
	_spawn_n += 1
	root.name = "%s_spawn%d" % [kind, _spawn_n]
	level.scene.add_child(root)
	root.global_position = at
	var p := Pickable.attach(root, kind, spec[1], "", spec[2])
	p.set_meta("restock_hooked", true)    # taken from the fridge: nothing to put back in its place
	level.pickables.append(p)
	_register_pickable(p)
	return p


func _give(p: Pickable) -> void:
	if p == null:
		return
	player.held = p
	p.take(player.hand)
	if hud:
		hud.show_hold_hint(p.display_name)


func _consume_held() -> void:
	var p: Pickable = player.held
	player.held = null
	if hud:
		hud.show_hold_hint("")
	level.pickables.erase(p)
	p.item.queue_free()


func _ingredient_of(p: Pickable) -> String:
	if p == null:
		return ""
	if FoodDB.TOOL_ADDS.has(p.kind):
		return FoodDB.TOOL_ADDS[p.kind]
	return FoodDB.INGREDIENT_OF_KIND.get(p.kind, "")


## 간단 버전: 그릇을 미리 들고 와도 라면 조리기의 덜 익은 라면은 담지 않는다.
func _raw_on_cooker(src: Vessel) -> bool:
	var st := _burner_under(src)
	if not (RecipeBook.QUICK and st and st.stype == "cooker"):
		return false
	var raw := false
	for c in src.contents:
		if String(c["id"]).begins_with("noodle") and FoodDB.state_of(c["id"], c["cook"]) == "raw":
			raw = true
	if not raw:
		return false
	if hud:
		hud.flash_hint("아직 익는 중이에요 — 익으면 그대로 E를 누르세요")
	return true


## An empty bowl / plate set down near `at` (not in a hand, not on a tray, not on a shelf stack).
func _empty_dish_near(at: Vector3, radius := 1.8) -> Vessel:
	var best: Vessel = null
	var bd := radius
	for p in level.pickables:
		if not is_instance_valid(p) or p.held or p.on_tray != null or p.has_meta("served"):
			continue
		if p.has_meta("home_xf") and p.item.global_position.distance_to((p.get_meta("home_xf") as Transform3D).origin) < 0.05:
			continue                      # still in the stack on the shelf
		var v := Vessel.of(p)
		if v == null or not v.vtype in ["bowl", "plate"] or not v.contents.is_empty():
			continue
		var d: float = p.item.global_position.distance_to(at)
		if d < bd:
			bd = d
			best = v
	return best


func _any_cooked(v: Vessel) -> bool:
	for c in v.contents:
		if FoodDB.state_of(c["id"], c["cook"]) != "raw":
			return true
	return false


## About to burn / go soggy on the heat: one warning per item, ~10 s before it turns.
func _warn_burning(v: Vessel) -> void:
	if hud == null or not v.is_cookware():
		return
	for c in v.contents:
		var id := String(c["id"])
		if not FoodDB.COOK_WINDOW.has(id):
			continue
		var hi: float = FoodDB.COOK_WINDOW[id][1]
		var t: float = c["cook"]
		var key := "warned_" + id
		if t > hi - 10.0 and t <= hi and not v.has_meta(key):
			v.set_meta(key, true)
			hud.flash_hint("곧 타요! 불을 끄거나 접시에 담으세요" if v.vtype == "pan" else "면이 곧 불어요! 그릇에 담으세요")
		elif t <= hi - 10.0 and v.has_meta(key):
			v.remove_meta(key)


## Plating something still raw is allowed (the customer judges it), but say so.
func _warn_raw(v: Vessel) -> void:
	if hud == null:
		return
	for c in v.contents:
		if FoodDB.state_of(c["id"], c["cook"]) == "raw":
			hud.flash_hint("아직 덜 익었어요 — 손님이 돌려보낼 수 있어요")
			return


## A dish / drink in the hand that can be served at a seat.
func _servable(v: Vessel) -> bool:
	return v != null and v.vtype in ["bowl", "plate", "cup", "can"] and not v.is_empty() and v.dish.get("menu", "") != ""


## v0.12 ramen cooker: a ramen pack goes in → a pot (the one already there, or a free one from
## the storage) gets water, noodles and soup, and the cooker switches on. Then egg, wait, bowl.
const COOKER_PACKS := ["ramen_pack", "jjapa_pack", "buldak_pack"]
## 비빔면: 면만 끓이고 소스는 그릇에서 (봉지 → 면, 그릇에 넣는 소스)
const DRY_NOODLE := {"jjapa_pack": "noodle_jjapa", "buldak_pack": "noodle_buldak"}
const SAUCE_FOR := {"noodle_jjapa": "jjapa_sauce", "noodle_buldak": "buldak_sauce"}
const PACK_NAME := {"ramen_pack": "라면", "jjapa_pack": "짜파게티", "buldak_pack": "불꽃볶음면"}
const PACK_FOR := {"egg_ramen": "ramen_pack", "ramen": "ramen_pack", "jjapaghetti": "jjapa_pack", "buldak": "buldak_pack"}


## 간단 버전: 지금 주문에 안 맞는 봉지는 조리기가 받지 않는다 (짜파게티 주문에 라면 봉지 → 안내가 영영 안 넘어가던 문제)
func _pack_needed(kind: String) -> String:
	if not GameState.simple or orders == null:
		return ""
	var need: Array = []
	for o in orders.orders:
		if o.get("ghost", false) or not o.get("status", "") in ["pending", "accepted"]:
			continue
		var pk: String = PACK_FOR.get(String(o["menu"]), "")
		if pk != "" and not need.has(pk):
			need.append(pk)
	if need.is_empty() or kind in need:
		return ""
	return String(need[0])


func _cooker_start(st: Station, held: Pickable) -> bool:
	var want := _pack_needed(held.kind)
	if want != "":
		if hud:
			hud.flash_hint(Loc.t("지금 주문에는 {0} 봉지가 필요해요.").format([Loc.t(PACK_NAME.get(want, "라면"))]))
		return true                      # the pack stays in the hand
	var pot := _vessel_on(st)
	if pot and not pot.contents.is_empty():
		if hud:
			hud.flash_hint("조리기에 이미 라면이 끓고 있어요")
		return false
	if pot == null:
		for v in vessels:
			if is_instance_valid(v) and v.vtype == "pot" and not v.pickable.held and v.on_station == null and v.is_empty():
				pot = v
				break
		if pot == null:
			if hud:
				hud.flash_hint("빈 냄비가 없어요")
			return false
		var snap: Vector3 = st.snaps[0]
		for sn in st.snaps:
			if _snap_free(sn, pot):
				snap = sn
				break
		pot.pickable.drop_at(snap, st.global_rotation.y)
		pot.on_station = st
	pot.water = true
	if DRY_NOODLE.has(held.kind):
		pot.add(DRY_NOODLE[held.kind])   # 짜파게티·불닭: 면만 (소스는 그릇에)
	else:
		pot.add("noodle_ramen")
		pot.add("soup")
	if not st.powered:
		st.set_power(true)
	_consume_held()
	GuideManager.notify("heat:pot")
	return true


## A frying pan heating on this burner (the burner is on), else null.
func _pan_on(st: Station) -> Vessel:
	if st.stype != "burner" or not st.powered:
		return null
	var v := _vessel_on(st)
	return v if v and v.vtype == "pan" else null


## Stir / fry with feedback: a pan only counts once it is hot, and says so.
func _stir(v: Vessel) -> bool:
	var before := v.fry_stirs
	var ok := v.stir()
	if ok and v.vtype == "pan" and hud:
		if v.fry_stirs == before:
			hud.flash_hint("팬이 아직 덜 달궈졌어요. 잠깐 뒤에 볶으세요")
		elif v.fry_stirs <= 3:
			hud.flash_hint("볶기 %d / 3" % v.fry_stirs)
	return ok


func _vessel_on(st: Station) -> Vessel:
	for v in vessels:
		if is_instance_valid(v) and v.on_station == st:
			return v
	return null


## 그릇의 면에 아직 안 넣은 소스 (없으면 "")
func _bowl_sauce(v: Vessel) -> String:
	for n in SAUCE_FOR:
		if v.has(n) and not v.has(SAUCE_FOR[n]):
			return String(SAUCE_FOR[n])
	return ""


## Hold `held`, use on `target`. Returns true when handled.
func use_with(held: Pickable, target: Interactable) -> bool:
	if held == null or target == null:
		return false
	if service and service.use_with(held, target):
		return true
	# 간단 버전: 짜파게티 그릇을 든 채 짜장 스프에 E → 그릇에 스프 (스프를 들고 그릇에 E도 됨)
	var hb := Vessel.of(held)
	if hb and hb.vtype == "bowl" and target is Pickable and _bowl_sauce(hb) != "" and (target as Pickable).kind == _bowl_sauce(hb):
		var sp := target as Pickable
		if hb.add(sp.kind):
			if sp.has_meta("restock_hooked") and sp.picked.is_connected(_on_restock_pick):
				sp.picked.disconnect(_on_restock_pick)
				_on_restock_pick(sp)
			level.pickables.erase(sp)
			sp.item.queue_free()
			return true
		return false
	if target is DeviceSpot:
		return false
	var hv := Vessel.of(held)
	var ing := _ingredient_of(held)
	var tool := FoodDB.TOOL_ADDS.has(held.kind)
	if target is DeliveryPoint:
		var dp := target as DeliveryPoint
		if _servable(hv) and orders:
			var r: Dictionary = orders.deliver(dp.seat, null, dp.desk_top, [held])
			if r.get("ok", false) and player.held == held and held.has_meta("served"):
				player.held = null
				if hud:
					hud.show_hold_hint("")
			return true
		if hv and hv.vtype == "tray" and not hv.tray_items.is_empty():
			orders.deliver(dp.seat, hv, dp.desk_top)
			return true
		return false                     # an empty tray, a rag, raw food: nothing to hand over here
	if target is Station:
		return _use_station(held, hv, ing, tool, target as Station)
	var tv := Vessel.of(target)
	if tv == null:
		if hv and hv.vtype == "cup" and target is Pickable and (target as Pickable).kind == "icetea_powder":
			return hv.add("icetea_powder")
		return false
	if held.kind == "ladle" and tv.vtype == "pot":
		return tv.stir()
	if held.kind == "cooking_oil":
		return tv.vtype == "pan" and tv.add_oil()
	if tv.vtype == "tray" and hv and hv.vtype in ["bowl", "plate", "cup", "can"] and not hv.is_empty():
		player.held = null
		if hud:
			hud.show_hold_hint("")
		return put_on_tray(held, tv)
	if hv and hv.vtype == "tray" and tv.vtype in ["bowl", "plate", "cup", "can"] and not tv.is_empty():
		return put_on_tray(target as Pickable, hv)
	if hv and hv.is_cookware() and tv.vtype in ["bowl", "plate"]:
		_warn_raw(hv)
		return hv.pour_into(tv)
	if hv and hv.vtype in ["bowl", "plate"] and tv.is_cookware():
		if _raw_on_cooker(tv):
			return true
		_warn_raw(tv)
		return tv.pour_into(hv)
	if ing != "" and tool and tv.has(ing) and tv.wants_stir():
		return _stir(tv)                  # e.g. still holding the kimchi: E fries, no second helping
	if ing != "" and tv.vtype != "tray" and tv.vtype != "can":
		var cook: float = held.item.get_meta("cook", 0.0)
		if tv.add(ing, cook):
			if not tool:
				_consume_held()
			return true
	return false


func _use_station(held: Pickable, hv: Vessel, ing: String, tool: bool, st: Station) -> bool:
	if st.stype == "cooker" and held.kind in COOKER_PACKS:
		return _cooker_start(st, held)
	if st.stype in ["burner", "cooker"] and hv and hv.vtype in ["bowl", "plate"]:
		var src := _vessel_on(st)
		if src and not src.contents.is_empty():
			if _raw_on_cooker(src):
				return true
			_warn_raw(src)
			return src.pour_into(hv)
	match st.stype:
		"sink":
			if hv and hv.vtype == "pot":
				return hv.drain() if hv.water and _any_cooked(hv) else hv.fill_water()
			if hv and hv.vtype == "cup":
				return hv.fill_water()
		"burner", "cooker":
			if hv and hv.is_cookware():
				for s in st.snaps:
					if _snap_free(s, hv):
						player.held = null
						held.drop_at(s, st.global_rotation.y)
						if hud:
							hud.show_hold_hint("")
						GuideManager.notify("heat:" + hv.vtype)
						return true
				return false
			var under := _vessel_on(st)
			if ing != "" and under and tool and under.has(ing) and under.wants_stir():
				return _stir(under)
			if ing != "" and under:
				var cook: float = held.item.get_meta("cook", 0.0)
				if under.add(ing, cook):
					if not tool:
						_consume_held()
					return true
		"fryer":
			if ing in ["fries", "nugget"]:
				if st.fryer_add(ing):
					_consume_held()
					return true
			elif hv and hv.vtype == "plate" and not st.fry.is_empty():
				for c in st.fry:
					hv.contents.append(c.duplicate())
				st.fry.clear()
				st._rebuild_fry()
				AudioDirector.play("putdown", st.global_position)
				hv._refresh()
				return true
		"microwave":
			if st.micro_item == null and held.kind in ["rice", "hotdog_frozen"]:
				player.held = null
				if hud:
					hud.show_hold_hint("")
				held.held = false
				held.item.reparent(held.home_parent, false)
				held.item.global_position = st.top_point()
				held._set_physics(false)
				st.microwave_put(held, float(held.item.get_meta("cook", 0.0)))
				return true
		"ice_maker":
			if hv and hv.vtype == "cup":
				return hv.add_ice()
		"coffee":
			if hv and hv.vtype == "cup":
				return hv.add_coffee()
		"trash":
			AudioDirector.play("trash_dump", st.global_position)
			if hv:
				if hv.vtype == "tray":
					for p in hv.tray_items:
						var dv := Vessel.of(p)
						if dv:
							dv.clear()
				else:
					hv.clear()
				GuideManager.notify("trash")
				return true
			_consume_held()
			GuideManager.notify("trash")
			return true
	return false


## A dish / drink goes onto a tray: it becomes the tray's child (moves with it) but stays its
## own pickable — on a tray that is set down it can be lifted off again, swapped, put back.
func put_on_tray(dish: Pickable, tray: Vessel) -> bool:
	if dish in tray.tray_items or dish == tray.pickable:
		return false
	var slot := tray.tray_free_slot()
	if slot < 0:
		if hud:
			hud.flash_hint("쟁반이 꽉 찼어요 (3개까지)")
		return false
	if dish.on_tray and Vessel.of(dish.on_tray):
		Vessel.of(dish.on_tray).tray_remove(dish)
	tray.tray_items.append(dish)
	dish.held = false
	dish.on_tray = tray.pickable
	dish.set_meta("tray_slot", slot)
	dish._set_physics(false)
	dish.item.reparent(tray.item, false)
	dish.item.position = Vessel.TRAY_SLOTS[slot]
	dish.item.rotation = Vector3.ZERO
	dish.set_enabled(not tray.pickable.held)     # resting tray: each dish can be picked off
	AudioDirector.play("tray_set", tray.item.global_position)
	var dv := Vessel.of(dish)
	if dv and dv.dish.get("menu", "") != "":
		GuideManager.notify("tray:" + String(dv.dish["menu"]))
	var menus: Array = tray.tray_items.map(func(p): return Vessel.of(p).dish.get("menu", "") if Vessel.of(p) else "")
	if "egg_ramen" in menus and "rice_bowl" in menus and "kimchi_side" in menus:
		GuideManager.notify("tray:ramen_set")
	return true


# ------------------------------------------------------------------ restock
func _on_restock_pick(p: Pickable) -> void:
	_restock_q.append({"t": 2.0, "xf": p.get_meta("home_xf"), "mesh": (p.item as MeshInstance3D).mesh if p.item is MeshInstance3D else null,
		"kind": p.kind, "label": p.display_name, "alias": p.target_id, "sound": p.sound, "name": String(p.item.name)})


func _respawn(r: Dictionary) -> void:
	if r["mesh"] == null:
		return
	var xf: Transform3D = r["xf"]
	for p in level.pickables:
		if is_instance_valid(p) and not p.held and p.item.global_position.distance_to(xf.origin) < 0.06:
			_restock_q.append(r.merged({"t": 2.0}, true))   # spot still occupied: try later
			return
	var mi := MeshInstance3D.new()
	mi.mesh = r["mesh"]
	_spawn_n += 1
	mi.name = "%s_r%d" % [r["name"], _spawn_n]
	level.scene.add_child(mi)
	mi.global_transform = xf
	var np := Pickable.attach(mi, r["kind"], r["label"], r["alias"], r["sound"])
	np.set_meta("home_xf", xf)
	level.pickables.append(np)
	_register_pickable(np)
