class_name Vessel
extends Node
## Contents & state of a cooking/serving container: pot, pan, bowl, plate, cup, tray, can.
## Heat comes from the station it sits on (CookingSystem calls tick()).
## Visuals swap with state: water/broth disc, raw → cooked models, steam, finished dish model.

signal changed(v: Vessel)

const TYPE_OF_KIND := {"ramen_pot": "pot", "frying_pan": "pan", "ramen_bowl": "bowl", "plate": "plate",
	"plastic_cup": "cup", "serving_tray": "tray", "soda_can": "can"}

var vtype := "bowl"
var item: Node3D
var pickable: Pickable
var contents: Array = []        ## [{id, cook}]
var water := false              ## pot water / bowl broth source
var broth := false              ## bowl/plate: soup liquid kept (ramen)
var ice := false
var liquid := ""                ## cup: "", "water", "coffee"
var oil := false
var heat := 0.0                 ## 0 cold … 1 boiling / sizzling
var stirs := 0
var fry_stirs := 0
var yolk_broken := false
var dish: Dictionary = {}       ## RecipeBook.identify() result
var on_station: Node = null     ## Station it is heating on
var heating := false
var tray_items: Array = []      ## tray: Pickables of dishes on it (each keeps its own slot)
const TRAY_SLOTS := [Vector3(-0.12, 0.01, 0.0), Vector3(0.0, 0.01, -0.03), Vector3(0.12, 0.01, 0.0)]

var _holder: Node3D
var _base_mesh: Mesh
var _steam: GPUParticles3D
var _loop: AudioStreamPlayer3D
var _last_menu := ""
var _states: Dictionary = {}    ## id → last state (for cooked:<id> events)


static func attach(p: Pickable) -> Vessel:
	var v := Vessel.new()
	v.name = "Vessel"
	v.vtype = TYPE_OF_KIND.get(p.kind, "bowl")
	v.pickable = p
	v.item = p.item
	p.item.add_child(v)
	p.item.set_meta("vessel", v)
	if p.item is MeshInstance3D:
		v._base_mesh = (p.item as MeshInstance3D).mesh
	v._holder = Node3D.new()
	v._holder.name = "Contents"
	p.item.add_child(v._holder)
	if v.vtype == "can":
		v.dish = RecipeBook.identify(v)
	return v


static func of(n: Node) -> Vessel:
	if n == null:
		return null
	if n is Pickable:
		n = (n as Pickable).item
	return n.get_meta("vessel") if n and n.has_meta("vessel") else null


# ------------------------------------------------------------------ queries
func content_ids() -> Array:
	var ids: Array = []
	for c in contents:
		ids.append(c["id"])
	return ids


func has(id: String) -> bool:
	return id in content_ids()


func cook_seconds(id: String) -> float:
	for c in contents:
		if c["id"] == id:
			return float(c["cook"])
	return 0.0


func is_empty() -> bool:
	if vtype == "tray":
		return tray_items.is_empty()
	if vtype == "can":
		return false        # a can is always a served drink
	return contents.is_empty() and not water and not ice and liquid == "" and not oil


func is_cookware() -> bool:
	return vtype == "pot" or vtype == "pan"


func is_dish() -> bool:
	return vtype in ["bowl", "plate", "cup", "can"] and dish.get("menu", "") != ""


func wants_stir() -> bool:
	if vtype == "pan" and heating:
		return true
	# a pot with an egg is never stirred by hand (it would break the yolk by accident when you
	# only meant to press E on the pot / burner) — stir it on purpose with the ladle
	if vtype == "pot" and heating and not contents.is_empty() and not has("egg"):
		return true
	if vtype == "cup" and has("icetea_powder") and liquid == "water":
		return true
	if vtype == "pot" and not water and (has("jjapa_sauce") or has("buldak_sauce")):
		return true
	return false


# ------------------------------------------------------------------ actions
func add(id: String, cook := 0.0) -> bool:
	if vtype == "tray" or vtype == "can":
		return false
	if has(id) and id != "kimchi":
		return false
	contents.append({"id": id, "cook": cook})
	if id == "egg":
		AudioDirector.play("egg_crack", item.global_position)
	elif id in ["soup", "jjapa_sauce", "buldak_sauce", "tteok_sauce", "icetea_powder"]:
		AudioDirector.play("plastic_bag", item.global_position)
	else:
		AudioDirector.play("putdown", item.global_position, -6.0)
	_emit("add:" + id)
	_refresh()
	return true


func fill_water() -> bool:
	if vtype == "pot" and not water:
		water = true
		_emit("fill:pot")
	elif vtype == "cup" and liquid == "":
		liquid = "water"
		_emit("fill:cup")
	else:
		return false
	AudioDirector.play("water_fill", item.global_position)
	_refresh()
	return true


func drain() -> bool:
	if vtype != "pot" or not water:
		return false
	water = false
	AudioDirector.play("pour_liquid", item.global_position)
	_emit("drain:pot")
	_refresh()
	return true


func add_oil() -> bool:
	if vtype != "pan" or oil:
		return false
	oil = true
	AudioDirector.play("pour_liquid", item.global_position, -8.0)
	_emit("oil:pan")
	_refresh()
	return true


func add_ice() -> bool:
	if vtype != "cup" or ice:
		return false
	ice = true
	AudioDirector.play("ice_cup", item.global_position)
	_emit("ice:cup")
	_refresh()
	return true


func add_coffee() -> bool:
	if vtype != "cup" or liquid != "":
		return false
	liquid = "coffee"
	AudioDirector.play("coffee_brew", item.global_position)
	_emit("coffee:cup")
	_refresh()
	return true


func stir() -> bool:
	if contents.is_empty() and liquid == "":
		return false
	stirs += 1
	if vtype == "pan" and heat >= 0.95:
		fry_stirs += 1
		if fry_stirs == 3:
			_emit("fried:pan")
	if vtype == "pot" and has("egg"):
		yolk_broken = true
	AudioDirector.play("stir", item.global_position)
	_emit("stir:" + vtype)
	_refresh()
	return true


## Pour this pot/pan into a bowl/plate. Returns true on success.
func pour_into(dst: Vessel) -> bool:
	if not is_cookware() or contents.is_empty() or dst == null or not dst.vtype in ["bowl", "plate"]:
		return false
	if RecipeBook.QUICK and (has("noodle_jjapa") or has("noodle_buldak")):
		water = false                    # 간단 버전: 짜파게티 물은 조리기가 알아서 버린다
	for c in dst.contents:
		if c["id"] != "rice":
			return false   # only an empty dish or a bowl of rice (덮밥) can receive
	for c in contents:
		dst.contents.append(c.duplicate())
	dst.broth = water
	dst.yolk_broken = yolk_broken
	dst.fry_stirs = fry_stirs
	dst.oil = oil
	dst.stirs = stirs
	AudioDirector.play("pour_liquid" if water else "putdown", dst.item.global_position)
	clear()
	_emit("pour:" + vtype)
	dst._refresh()
	return true


func clear() -> void:
	contents.clear()
	water = false; broth = false; ice = false; liquid = ""; oil = false
	stirs = 0; fry_stirs = 0; yolk_broken = false; heat = 0.0
	_states.clear()
	_last_menu = ""
	_refresh()


## Called every frame by CookingSystem with whether the station under it is heating.
func tick(dt: float, is_heating: bool) -> void:
	heating = is_heating
	var rate := (1.0 / 6.0) if (vtype == "pot" and water) else (1.0 / 3.0)
	heat = move_toward(heat, 1.0 if is_heating else 0.0, dt * (rate if is_heating else 0.1))
	if heat >= 0.99 and (water or vtype == "pan"):
		for c in contents:
			c["cook"] = float(c["cook"]) + dt * (1.0 if (vtype == "pot" or oil) else 2.0)
			var st := FoodDB.state_of(c["id"], c["cook"])
			if st != _states.get(c["id"], "raw"):
				_states[c["id"]] = st
				if st == "ok":
					_emit("cooked:" + String(c["id"]))
				_refresh()
	_update_fx()


# ------------------------------------------------------------------ identification & visuals
func _refresh() -> void:
	if vtype in ["bowl", "plate", "cup", "can"]:
		dish = RecipeBook.identify(self)
		var m: String = dish.get("menu", "")
		if m != _last_menu:
			_last_menu = m
			if m != "":
				_emit("dish:" + m)
	_rebuild_visual()
	changed.emit(self)


func _emit(trigger: String) -> void:
	GuideManager.notify(trigger)


func _rebuild_visual() -> void:
	for c in _holder.get_children():
		_holder.remove_child(c)   # remove now: queued nodes would steal the new visuals' names
		c.queue_free()
	var mi := item as MeshInstance3D
	var show_base := true
	match vtype:
		"pot":
			if water:
				var col := Color(0.62, 0.2, 0.08) if (has("soup") or has("tteok_sauce")) else Color(0.55, 0.62, 0.62)
				var d := Models.disc(col, 0.086, 0.8, 0.05)
				d.position.y = 0.062
				_holder.add_child(d)
			elif has("jjapa_sauce") or has("buldak_sauce"):
				var d2 := Models.disc(FoodDB.CONTENT_COLOR["jjapa_sauce" if has("jjapa_sauce") else "buldak_sauce"], 0.07, 1.0, 0.3)
				d2.position.y = 0.035
				_holder.add_child(d2)
			_place_contents(0.012, 0.05)
		"pan":
			if oil:
				var o := Models.disc(Color(0.75, 0.6, 0.2), 0.095, 0.55, 0.02)
				o.position.y = 0.008
				_holder.add_child(o)
			_place_contents(0.008, 0.06)
		"bowl", "plate":
			var model: String = RecipeBook.MENUS.get(dish.get("menu", ""), {}).get("model", "")
			if (dish.get("menu", "") == "jjapaghetti" and not has("jjapa_sauce")) or (dish.get("menu", "") == "buldak" and not has("buldak_sauce")):
				# 스프 넣기 전: 그릇에 하얀 면만 (짜장 그릇 모델은 스프를 넣은 뒤)
				var plain := Models.visual("state_noodle_cooked")
				if plain:
					_holder.add_child(plain)
					plain.position.y = 0.025
					plain.scale = Vector3.ONE * 0.9
				model = ""
			if model != "":
				var vis := Models.visual(model)
				if vis:
					_holder.add_child(vis)
					show_base = false
					if "raw_noodle" in dish.get("problems", []):
						Models.tint(vis, Color(0.86, 0.72, 0.4))   # pale, uncooked look
					elif "over_noodle" in dish.get("problems", []) or "over" in dish.get("problems", []):
						Models.tint(vis, Color(0.45, 0.28, 0.12))   # bloated / burnt look
			else:
				_place_contents(0.012 if vtype == "bowl" else 0.01, 0.06)
		"cup":
			var cm := ""
			if liquid == "coffee":
				cm = "drink_americano"
			elif has("icetea_powder") and liquid == "water":
				cm = "drink_icetea"
			elif ice:
				cm = "state_cup_ice"
			if cm != "":
				var cv := Models.visual(cm)
				if cv:
					_holder.add_child(cv)
					show_base = false
			elif liquid == "water":
				var w := Models.disc(Color(0.7, 0.8, 0.82), 0.036, 0.4)
				w.position.y = 0.08
				_holder.add_child(w)
	if mi:
		mi.layers = 1 if show_base else 0      # hide the empty bowl/cup under the finished dish model


func _place_contents(y0: float, spread: float) -> void:
	var i := 0
	for c in contents:
		var id: String = c["id"]
		var st := FoodDB.state_of(id, c["cook"])
		var n: Node3D = null
		if FoodDB.CONTENT_MODEL.has(id):
			var pair: Array = FoodDB.CONTENT_MODEL[id]
			n = Models.visual(pair[1] if st != "raw" else pair[0])
			if n and st == "over":
				Models.tint(n, Color(0.35, 0.22, 0.1))
		elif FoodDB.CONTENT_COLOR.has(id):
			var col: Color = FoodDB.CONTENT_COLOR[id]
			if st == "over":
				col = col.darkened(0.6)
			n = Models.heap(col, 0.045 if id in ["rice", "kimchi"] else 0.03, 0.022)
		if n == null:
			continue
		var a := float(i) * 2.4
		var r := 0.0 if i == 0 else spread * 0.45
		n.position = Vector3(cos(a) * r, y0 + 0.006 * i, sin(a) * r)
		_holder.add_child(n)
		i += 1


func _update_fx() -> void:
	var boiling := vtype == "pot" and water and heat > 0.85
	var sizzling := vtype == "pan" and heat > 0.6 and (oil or not contents.is_empty())
	if (boiling or sizzling) and _steam == null:
		_steam = _make_steam()
		item.add_child(_steam)
	if _steam:
		# carried pots don't steam: world-space puffs would be left behind as a trail
		_steam.emitting = (boiling or sizzling) and not (pickable != null and pickable.held)
	var want := ""
	if vtype == "pot" and water and heat > 0.25:
		want = "cook_boil"
	elif vtype == "pan" and heat > 0.3:
		want = "cook_sizzle"
	if want == "":
		if _loop and _loop.playing:
			_loop.stop()
		return
	if _loop == null or _loop.get_meta("id", "") != want:
		if _loop:
			_loop.queue_free()
		_loop = AudioDirector.add_loop(want, item, item.global_position, 8.0)
		if _loop:
			_loop.set_meta("id", want)
	if _loop:
		if not _loop.playing:
			_loop.play()
		_loop.volume_db = lerpf(-30.0, float(AudioDirector.bank.get(want, {}).get("vol", -8.0)), clampf(heat, 0.0, 1.0))   # bubbling grows with heat
		_loop.pitch_scale = 0.85 + 0.25 * heat


func is_sound_playing() -> bool:
	return _loop != null and _loop.playing


## Steam: soft round puffs (not flat squares) that fade out against nearby surfaces and when
## close to the camera — before, untextured square billboards stacked into big white slabs
## when you stood next to the cooker.
func _make_steam() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Steam"
	p.amount = 18
	p.lifetime = 1.6
	p.position.y = 0.09
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-0.4, -0.1, -0.4), Vector3(0.8, 0.9, 0.8))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 18.0
	pm.initial_velocity_min = 0.08
	pm.initial_velocity_max = 0.16
	pm.gravity = Vector3(0, 0.04, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.1
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.5))
	sc.add_point(Vector2(1.0, 1.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.05
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.add_point(0.15, Color(1, 1, 1, 0.16))
	grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	# the puff's size lives in the quad itself (8 cm): before, a 1 m quad relied on the particle
	# scale (0.04–0.09), which billboarded particle quads drop in Forward+ → metre-wide white
	# squares stacked over the cooker ("white after-images")
	var q := QuadMesh.new()
	q.size = Vector2(0.08, 0.08)
	q.material = steam_material()
	p.draw_pass_1 = q
	return p


static var _steam_mat: StandardMaterial3D


static func steam_material() -> StandardMaterial3D:
	if _steam_mat:
		return _steam_mat
	var puff := Gradient.new()
	puff.set_color(0, Color(1, 1, 1, 1))
	puff.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = puff
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.9, 0.92, 0.95, 0.7)
	m.albedo_texture = tex
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.proximity_fade_enabled = true          # soft where a puff meets the pot / wall
	m.proximity_fade_distance = 0.06
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 0.3       # invisible right in front of the camera
	m.distance_fade_max_distance = 0.8
	_steam_mat = m
	return m


## Tray: first free slot (0..2) or -1 when full.
func tray_free_slot() -> int:
	var used: Array = tray_items.map(func(p): return int(p.get_meta("tray_slot", -1)) if is_instance_valid(p) else -1)
	for i in TRAY_SLOTS.size():
		if not (i in used):
			return i
	return -1


## Tray: a dish leaves it (picked off, served, thrown out). It stays where it is in the world.
func tray_remove(p: Pickable) -> void:
	tray_items.erase(p)
	if is_instance_valid(p):
		p.on_tray = null
		p.remove_meta("tray_slot")
		if p.item and p.home_parent and p.item.get_parent() != p.home_parent and not p.held:
			p.item.reparent(p.home_parent, true)
