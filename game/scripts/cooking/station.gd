class_name Station
extends Interactable
## Kitchen appliance / source. Types:
##   sink, burner (induction: E toggles power), cooker (ramen cooker: 2 burners, E toggles),
##   fryer (internal basket), microwave (holds one item), ice_maker, coffee,
##   source (fridge / freezer / drink fridge / egg tray: hands empty → take an item), trash

var stype := "sink"
var snaps: Array[Vector3] = []          ## global snap points for pots/pans
var powered := false
var options: Array = []                 ## source: [[kind, label], ...]
var fry: Array = []                     ## fryer: [{id, cook}]
var micro_item: Pickable                ## microwave content
var micro_cook := 0.0
var _hum: AudioStreamPlayer3D
var _fry_vis: Node3D
var _states: Dictionary = {}


static func make(prop: Node3D, kind: String, label: String, gid: String) -> Station:
	var s := Station.new()
	s.name = "STATION_" + String(prop.name)
	s.stype = kind
	s.display_name = label
	s.target_id = gid
	s.visual = prop
	prop.set_meta("station", s)
	prop.add_child(s)
	s.fit_to(prop, 0.06)
	s._update_verb()
	return s


func _update_verb() -> void:
	match stype:
		"burner", "cooker":
			verb = "전원 끄기" if powered else "전원 켜기"
		"source":
			verb = "꺼내기"
		"microwave":
			verb = "꺼내기" if micro_item else "데우기"
		"trash":
			verb = "버리기"
		"fryer":
			verb = "튀기기"
		_:
			verb = "사용"


func top_point() -> Vector3:
	return snaps[0] if not snaps.is_empty() else global_position


func set_power(on: bool) -> void:
	powered = on
	AudioDirector.play("flashlight_click", global_position, 4.0)
	if on:
		GuideManager.notify("power:" + target_id)
	_update_verb()


## Called every frame by CookingSystem.
func tick(dt: float) -> void:
	if stype == "fryer":
		var any := not fry.is_empty()
		for c in fry:
			c["cook"] = float(c["cook"]) + dt
			var st := FoodDB.state_of(c["id"], c["cook"])
			if st != _states.get(c["id"], "raw"):
				_states[c["id"]] = st
				if st == "ok":
					GuideManager.notify("cooked:" + String(c["id"]))
				_rebuild_fry()
		_set_hum("cook_fryer", any)
	elif stype == "microwave":
		if micro_item:
			micro_cook += dt
			var kind: String = micro_item.kind
			var id: String = FoodDB.INGREDIENT_OF_KIND.get(kind, kind)
			var st := FoodDB.state_of(id, micro_cook)
			if st != _states.get("m", "raw"):
				_states["m"] = st
				if st == "ok":
					AudioDirector.play("microwave_ding", global_position)
					GuideManager.notify("heated:" + id)
		_set_hum("microwave_hum", micro_item != null)


func _set_hum(id: String, on: bool) -> void:
	if on and _hum == null:
		_hum = AudioDirector.add_loop(id, self, global_position, 8.0)
	if _hum:
		if on and not _hum.playing:
			_hum.play()
		elif not on and _hum.playing:
			_hum.stop()


func fryer_add(id: String) -> bool:
	for c in fry:
		if c["id"] == id:
			return false
	fry.append({"id": id, "cook": 0.0})
	AudioDirector.play("pour_liquid", global_position, -4.0)
	GuideManager.notify("fry:" + id)
	_rebuild_fry()
	return true


func _rebuild_fry() -> void:
	if _fry_vis:
		remove_child(_fry_vis)
		_fry_vis.queue_free()
	_fry_vis = Node3D.new()
	add_child(_fry_vis)
	_fry_vis.global_position = top_point() + Vector3(0, -0.04, 0)
	var i := 0
	for c in fry:
		var st := FoodDB.state_of(c["id"], c["cook"])
		var col: Color = FoodDB.CONTENT_COLOR[c["id"]]
		col = col.lightened(0.25) if st == "raw" else (col.darkened(0.55) if st == "over" else col)
		var h := Models.heap(col, 0.06, 0.03)
		h.position = Vector3(-0.04 + 0.08 * i, 0, 0)
		_fry_vis.add_child(h)
		i += 1


func microwave_put(p: Pickable, cook: float) -> void:
	micro_item = p
	micro_cook = cook
	_states["m"] = FoodDB.state_of(FoodDB.INGREDIENT_OF_KIND.get(p.kind, p.kind), cook)
	p.item.visible = false
	AudioDirector.play("door_metal", global_position, -10.0)
	_update_verb()


func microwave_take() -> Pickable:
	var p := micro_item
	if p:
		p.item.set_meta("cook", micro_cook)
		p.item.visible = true
		var id: String = FoodDB.INGREDIENT_OF_KIND.get(p.kind, p.kind)
		var st := FoodDB.state_of(id, micro_cook)
		if id == "hotdog" and st != "raw":
			Models.tint(p.item, Color(0.86, 0.62, 0.28) if st == "ok" else Color(0.4, 0.24, 0.1))
	micro_item = null
	micro_cook = 0.0
	_states.erase("m")
	AudioDirector.play("door_metal", global_position, -10.0)
	_update_verb()
	return p
