class_name Level
extends Node3D
## Loads the Blender-built PC방 level and wires it into gameplay:
## guide targets (GT_*), interactables, lights (LIGHT_*), seats (SEAT_*), zones/surfaces,
## positional sound emitters (SND_*) for the audio system.

const LEVEL_SCENE := "res://assets/level/pcbang_level.gltf"
const MARKERS := "res://assets/level/level_markers.json"

## guide target -> prop node whose meshes are outlined and whose bounds size the trigger
const OBJ_VISUAL := {
	"counter_pc": "admin_monitor_01", "work_notebook": "work_notebook", "desk_phone": "desk_phone_01",
	"cctv": "cctv_monitor_01", "spare_mouse": "spare_mouse", "spare_headset": "spare_headset",
	"drink_fridge": "drink_fridge_01", "cooking_manual": "cooking_manual_01", "pot_storage": "pot_01",
	"sink": "sink_unit_01", "ramen_shelf": "ramen_pack_0", "soup": "soup_0", "egg_tray": "ingr_egg_tray_01",
	"induction": "induction_01", "ramen_cooker": "ramen_cooker_01", "tray": "tray_0", "fridge": "fridge_01",
	"freezer": "freezer_01", "fryer": "deep_fryer_01", "microwave": "microwave_01",
	"coffee_machine": "coffee_machine_01", "ice_maker": "ice_maker_01", "toilet_basin": "wash_basin_01",
	"distribution_board": "distribution_board_01", "broken_box": "broken_parts_box",
	"spare_keyboard": "spare_keyboard", "rag": "cleaning_rag_01", "toilet_roll": "toilet_roll_02",
	"toilet_paper": "toilet_paper_holder_01",
}

## prop name prefix → [kind, 표시 이름, guide target alias, pickup sound]
const PICKABLES := [
	["pot_", "ramen_pot", "냄비", "pot_storage", "pickup_metal"],
	["frying_pan_", "frying_pan", "프라이팬", "", "pickup_metal"],
	["ramen_pack_", "ramen_pack", "라면 봉지", "ramen_shelf", "plastic_bag"],
	["noodle_", "ramen_noodle", "라면 사리", "ramen_shelf", "plastic_bag"],
	["soup_", "soup_packet", "라면 스프", "soup", "plastic_bag"],
	["jjapa_pack_", "jjapa_pack", "짜파게티 봉지", "noodle_shelf", "plastic_bag"],
	["buldak_pack_", "buldak_pack", "불꽃볶음면 봉지", "noodle_shelf", "plastic_bag"],
	["jjapa_sauce_", "jjapa_sauce", "짜장소스", "sauce_shelf", "plastic_bag"],
	["buldak_sauce_", "buldak_sauce", "불꽃소스", "sauce_shelf", "plastic_bag"],
	["tteok_sauce_", "tteok_sauce", "떡볶이소스", "sauce_shelf", "plastic_bag"],
	["ketchup_", "ketchup", "케첩", "ketchup", "pickup"],
	["ingr_cheese", "cheese", "슬라이스 치즈", "", "plastic_bag"],
	["ingr_fries_frozen", "fries_frozen", "냉동 감자튀김", "", "plastic_bag"],
	["ingr_nugget_frozen", "nugget_frozen", "냉동 치킨너겟", "", "plastic_bag"],
	["ingr_coffee", "coffee_beans", "원두커피", "", "plastic_bag"],
	["ingr_icetea_powder", "icetea_powder", "아이스티 분말", "", "pickup"],
	["ingr_spam_slice", "spam_slice", "스팸 조각", "", "pickup"],
	["ingr_spam", "spam_can", "스팸 캔", "", "pickup_metal"],
	["ingr_tteok", "tteok", "떡볶이떡", "", "plastic_bag"],
	["ingr_fishcake", "fishcake", "어묵", "", "plastic_bag"],
	["ingr_kimchi", "kimchi", "김치", "", "pickup"],
	["ingr_green_onion", "green_onion", "대파", "", "pickup"],
	["ingr_rice", "rice", "즉석밥", "", "pickup"],
	["ingr_sauce", "sauce_mayo", "마요 소스", "", "pickup"],
	["ingr_dumpling", "dumpling", "만두", "", "pickup"],
	["ingr_hotdog_frozen", "hotdog_frozen", "냉동 핫도그", "", "plastic_bag"],
	["ingr_ice_scoop", "ice_scoop", "얼음 스쿱", "", "pickup_metal"],
	["ingr_soda_can", "soda_can", "콜라", "", "pickup_metal"],
	["tray_", "serving_tray", "쟁반", "tray", "pickup"],
	["bowl_", "ramen_bowl", "그릇", "", "pickup"],
	["plate_", "plate", "접시", "", "pickup"],
	["cup_", "plastic_cup", "플라스틱 컵", "", "pickup"],
	["ladle_", "ladle", "국자", "", "pickup_metal"],
	["chopsticks_", "chopsticks", "젓가락", "", "pickup_metal"],
	["spare_mouse", "spare_mouse", "여분 마우스", "spare_mouse", "pickup"],
	["spare_keyboard", "spare_keyboard", "여분 키보드", "spare_keyboard", "pickup"],
	["toilet_roll_", "toilet_roll", "점보롤 휴지", "toilet_roll", "plastic_bag"],
	["cleaning_rag_", "cleaning_rag", "행주", "rag", "plastic_bag"],
	["spare_headset", "spare_headset", "여분 헤드셋", "spare_headset", "pickup"],
	["work_notebook", "work_notebook", "업무수첩", "work_notebook", "paper_flip"],
	["ballpen_", "ballpen", "볼펜", "", "pickup"],
	["flashlight_", "flashlight", "손전등", "", "pickup_metal"],
	["floor_can_", "trash_can", "빈 캔", "", "pickup_metal"],
	["tissue_crumpled_", "trash_tissue", "구겨진 휴지", "", "plastic_bag"],
	["CLUE_hard_disk", "clue_hard_disk", "하드디스크", "", "pickup_metal"],
	["CLUE_old_notebook", "clue_old_notebook", "낡은 업무수첩", "", "paper_flip"],
	["CLUE_old_photo", "clue_old_photo", "사진", "", "pickup"],
	["CLUE_documents", "clue_documents", "서류 더미", "", "paper_flip"],
]

## door leaf → [표시 이름, closed yaw (deg), start open, sound, locked, rings bell]
const DOORS := {
	"door_entrance": ["출입문", 90.0, false, "door_glass", false, true],
	"door_kitchen": ["주방 문", -90.0, true, "door_wood", false, false],
	"door_toilet": ["화장실 문", 0.0, false, "door_wood", false, false],
	"door_smoking": ["흡연실 문", 0.0, false, "door_glass", false, false],
	"door_electric": ["전기실 문", 0.0, false, "door_metal", false, false],
	"door_storage": ["창고 문", 0.0, false, "door_metal", false, false],
	"door_emergency": ["비상구 철문", 0.0, false, "door_metal", true, false],
	"stall_door_1": ["화장실 1번 칸", 0.0, false, "door_wood", false, false],
	"stall_door_2": ["화장실 2번 칸", 0.0, false, "door_wood", false, false],
	"stall_door_3": ["화장실 3번 칸", 0.0, false, "door_wood", false, false],
}
const DAY1_CUSTOMERS := 7

var scene: Node3D
var pickables: Array[Pickable] = []
var doors: Dictionary = {}       ## leaf name → Door
var cooking: CookingSystem
var markers: Dictionary = {}
var zones: Array = []            ## [{id, surface, aabb}]
var lights_by_zone: Dictionary = {}
var sound_emitters: Array = []   ## [{id, kind, position}]
var seats: Dictionary = {}       ## seat number -> Node3D (SEAT_xx sit point)
var spawn := Transform3D.IDENTITY
var environment: Environment
var day := 1

## Each night the PC방 gets darker: light power and ambient fall, fog thickens.
const DAY_LIGHT := {1: 1.0, 2: 0.85, 3: 0.68, 4: 0.5, 5: 0.35}


static func b2g(v: Array) -> Vector3:
	## Blender (x, y, z) Z-up -> Godot (x, z, -y) Y-up
	return Vector3(float(v[0]), float(v[2]), -float(v[1]))


func load_level() -> void:
	var packed: PackedScene = load(LEVEL_SCENE)
	scene = packed.instantiate()
	add_child(scene)
	markers = JSON.parse_string(FileAccess.get_file_as_string(MARKERS))
	_build_zones()
	_setup_pickables()
	_setup_doors()
	_collect_seats_and_sounds()
	cooking = CookingSystem.new()
	cooking.name = "Cooking"
	add_child(cooking)
	cooking.setup(self)
	_register_guide_targets()
	_setup_stalls()
	_build_lights()
	var s: Array = markers.get("spawn", [1.5, -8.2, 3.4, 0.0])
	spawn = Transform3D(Basis(Vector3.UP, float(s[3])), b2g(s))
	_build_environment()
	_setup_audio()
	if not "--no-optimize" in OS.get_cmdline_user_args():
		optimize_stats = LevelOptimizer.optimize(self)
	apply_graphics()
	Settings.changed.connect(func(k, _v):
		if k == "graphics_quality" and is_inside_tree():
			apply_graphics())


var optimize_stats := {}


# ------------------------------------------------------------------ interaction
func _setup_pickables() -> void:
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name)
		for row in PICKABLES:
			if nm.begins_with(row[0]):
				pickables.append(Pickable.attach(n, row[1], row[2], row[3], row[4]))
				break


func _setup_doors() -> void:
	for leaf_name in DOORS:
		var leaf := scene.find_child(leaf_name, true, false) as MeshInstance3D
		if leaf == null:
			push_warning("door not found: " + leaf_name)
			continue
		var c: Array = DOORS[leaf_name]
		doors[leaf_name] = Door.attach(leaf, c[0], c[1], c[2], c[3], c[4], c[5])


## Toilet stalls 1~3: 칸마다 닫힌 문 — 하나씩 열어 봐야 안이 보인다 (v0.13.12).
## 문 자체가 "stall_N" 대상이라 점검 일·노크·DAY 1 이야기는 그대로 이어진다.
func _setup_stalls() -> void:
	for i in 3:
		var d: Door = doors.get("stall_door_%d" % (i + 1))
		if d == null:
			continue
		d.target_id = "stall_%d" % (i + 1)
		Interactable.by_target[d.target_id] = d
		GuideManager.register_target(d.target_id, d, {"label": d.display_name})
	_fog_mirrors()


## 세면대 거울은 오래돼서 뿌옇다: 비치는 건 형체뿐
func _fog_mirrors() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.noise = noise
	tex.seamless = true
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.albedo_color = Color(0.78, 0.8, 0.76, 0.62)
	mat.albedo_texture = tex
	mat.roughness = 1.0
	for n in ["mirror_01", "mirror_02"]:
		var m := scene.find_child(n, true, false) as Node3D
		if m == null:
			continue
		var q := MeshInstance3D.new()
		q.name = "MirrorFog"
		var qm := QuadMesh.new()
		qm.size = Vector2(0.58, 0.78)
		q.mesh = qm
		q.material_override = mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(q)
		# 거울 유리 바로 앞 (방 쪽으로 1cm)
		q.global_position = m.global_position + Vector3(0, 0.41, -0.012)
		q.global_rotation = Vector3(0, PI, 0)        # 방 안(북쪽, -Z)을 본다


func get_pickable(prop_name: String) -> Pickable:
	for p in pickables:
		if p.item and String(p.item.name) == prop_name:
			return p
	return null


# ------------------------------------------------------------------ audio
func _setup_audio() -> void:
	AudioDirector.reset()
	for e in sound_emitters:
		var kind: String = e["kind"]
		if AudioDirector.EMITTER_LOOPS.has(kind):
			var far := 25.0 if kind in ["rain", "traffic"] else 10.0
			AudioDirector.add_loop(AudioDirector.EMITTER_LOOPS[kind], self, e["position"], far)
		elif kind == "clock_tick":
			AudioDirector.schedule("clock_tick", e["position"], 1.0, 1.0)
		elif kind == "water_drip":
			AudioDirector.schedule("water_drip", e["position"], 2.0, 6.5)
	for z in lights_by_zone:   # every lit fluorescent tube hums faintly
		for l in lights_by_zone[z]:
			if l is OmniLight3D and l.get_meta("state", "") != "" and z != "street":
				AudioDirector.add_loop("amb_fluorescent_buzz", l, l.global_position, 3.5, 0.0 if l.get_meta("state") == "on" else -6.0)
	for z in zones:   # room acoustics
		if AudioDirector.REVERBS.has(z["id"]):
			var a := Area3D.new()
			a.name = "REVERB_" + z["id"]
			a.collision_layer = 1 << 5
			a.collision_mask = 0
			a.monitoring = false
			a.reverb_bus_enabled = true
			a.reverb_bus_name = "Reverb_" + z["id"]
			a.reverb_bus_amount = 0.7
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			var bb: AABB = z["aabb"]
			bs.size = bb.size
			cs.shape = bs
			a.add_child(cs)
			add_child(a)
			a.global_position = bb.get_center()
	AudioDirector.set_crowd(DAY1_CUSTOMERS)


# ------------------------------------------------------------------ zones
func _build_zones() -> void:
	for z in markers.get("zones", []):
		var a := b2g(z["min"])
		var b := b2g(z["max"])
		var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
		var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
		zones.append({"id": z["id"], "surface": z.get("surface", "vinyl"), "aabb": AABB(lo, hi - lo)})


func zone_at(p: Vector3) -> String:
	for z in zones:
		if (z["aabb"] as AABB).has_point(p + Vector3.UP * 0.3):
			return z["id"]
	return ""


func surface_at(p: Vector3) -> String:
	for z in zones:
		if (z["aabb"] as AABB).has_point(p + Vector3.UP * 0.3):
			return z["surface"]
	return "concrete"


# ------------------------------------------------------------------ guide targets
func _register_guide_targets() -> void:
	var info: Dictionary = markers.get("guide_info", {})
	for n in scene.find_children("GT_*", "", true, false):
		var node := n as Node3D
		if node == null:
			continue
		var gid := String(node.name).trim_prefix("GT_")
		var meta: Dictionary = info.get(String(node.name), {})
		GuideManager.register_target(gid, node, meta)
		if meta.get("kind", "object") == "object":
			_make_interactable(gid, node, meta)


## Guide targets that only anchor the pointer over a group of things you pick up one by one
## (shelves, stacks). They used to be invisible 35 cm "use" boxes that did nothing on E and
## stole the aim from the bowls / cups / packets inside them.
const GUIDE_ANCHORS := ["noodle_shelf", "sauce_shelf", "bowl_shelf", "plate_shelf", "cup_stack", "pan",
	"trash_kitchen", "trash_counter", "drink_fridge_kitchen"]


func _make_interactable(gid: String, marker: Node3D, meta: Dictionary) -> void:
	if gid in GUIDE_ANCHORS:
		return
	var it := Interactable.new()
	it.name = "INT_" + gid
	it.target_id = gid
	it.display_name = meta.get("label", gid)
	var vis_name: String = OBJ_VISUAL.get(gid, "")
	var vis: Node3D = scene.find_child(vis_name, true, false) as Node3D if vis_name != "" else null
	if vis and (vis.has_meta("pickable") or vis.has_meta("station")):
		it.free()
		return   # the prop itself is a Pickable carrying this guide target
	it.visual = vis
	var center := marker.global_position
	var size := Vector3(0.35, 0.35, 0.35)
	if vis:
		var bb := _global_aabb(vis)
		if bb.size != Vector3.ZERO:
			center = bb.get_center()
			size = (bb.size + Vector3.ONE * 0.08).max(Vector3.ONE * 0.22)
	it.box_size = size
	add_child(it)
	it.global_position = center


func _global_aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for m in meshes:
		var mi := m as MeshInstance3D
		var bb := mi.global_transform * mi.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out


# ------------------------------------------------------------------ lights
func _build_lights() -> void:
	var shadow_zones := {"corridor": true, "toilet": true, "storage": true, "electrical": true, "stairwell": true, "kitchen": true}
	var shadow_budget := 10
	for l in markers.get("lights", []):
		var pos := b2g(l["pos"])
		var kind: String = l["kind"]
		var zone: String = l.get("zone", "")
		var state: String = l.get("state", "on")
		if state == "dead":
			continue          # tube is dark in the model too
		var light: Light3D
		match kind:
			"fluorescent":
				var o := OmniLight3D.new()
				o.light_color = Color(0.86, 0.97, 0.92)   # aged tube, faint green-blue
				o.light_energy = 0.55 if state == "on" else 0.2
				o.omni_range = 4.2 if state == "on" else 3.2
				o.omni_attenuation = 1.4
				light = o
			"bulb":
				var o := OmniLight3D.new()
				o.light_color = Color(1.0, 0.78, 0.52)
				o.light_energy = 0.7
				o.omni_range = 4.5
				light = o
			"street":
				var s := SpotLight3D.new()
				s.light_color = Color(1.0, 0.7, 0.42)
				s.light_energy = 3.5
				s.spot_range = 10.0
				s.spot_angle = 55.0
				s.rotation_degrees = Vector3(-90, 0, 0)
				light = s
		if light == null:
			continue
		light.name = l["name"]
		light.set_meta("base_energy", light.light_energy)
		light.set_meta("state", state)
		if shadow_zones.has(zone) and shadow_budget > 0:
			light.shadow_enabled = true
			light.set_meta("shadow_rank", SHADOW_RANK.get(zone, 9) * 10 + 10 - shadow_budget)
			shadow_budget -= 1
		add_child(light)
		light.global_position = pos
		lights_by_zone.get_or_add(zone, []).append(light)


## 거리에서 지하로 내려가는 입구: 빛나는 간판 + 계단 위 전구 (출근할 때 어디로 갈지 바로 보이게)
func _build_entrance_sign() -> void:
	var top := Vector3(1.5, 3.4, 5.2)          # GT stairs_top (street level)
	var sign := Label3D.new()
	sign.name = "EntranceSign"
	sign.text = Loc.t("세븐 PC방") + "  B1 ↓"
	sign.font_size = 72
	sign.pixel_size = 0.0026
	sign.outline_size = 14
	sign.modulate = Color(1.0, 0.36, 0.3)
	sign.outline_modulate = Color(0.15, 0.0, 0.0, 0.85)
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.shaded = false
	add_child(sign)
	sign.global_position = top + Vector3(0.0, 2.2, 1.45)
	var glow := OmniLight3D.new()
	glow.name = "EntranceSignGlow"
	glow.light_color = Color(1.0, 0.35, 0.3)
	glow.light_energy = 0.55
	glow.omni_range = 3.5
	add_child(glow)
	glow.global_position = top + Vector3(0.0, 2.2, 1.9)
	var bulb := OmniLight3D.new()
	bulb.name = "StairwellBulb"
	bulb.light_color = Color(1.0, 0.8, 0.55)
	bulb.light_energy = 1.4
	bulb.omni_range = 5.0
	add_child(bulb)
	bulb.global_position = top + Vector3(0.0, 1.6, -1.6)


## Which shadowed lights stay shadowed at lower quality (lower rank first): the back rooms
## where the horror happens before the kitchen.
const SHADOW_RANK := {"corridor": 0, "storage": 1, "electrical": 2, "toilet": 3, "stairwell": 4, "kitchen": 5}


## Graphics preset (Settings.graphics_quality): shadowed-light budget, SSAO, glow.
func apply_graphics() -> void:
	var q := Settings.quality()
	var ranked: Array = []
	for zone in lights_by_zone:
		for l in lights_by_zone[zone]:
			if (l as Light3D).has_meta("shadow_rank"):
				ranked.append(l)
	ranked.sort_custom(func(a, b): return int(a.get_meta("shadow_rank")) < int(b.get_meta("shadow_rank")))
	for i in ranked.size():
		(ranked[i] as Light3D).shadow_enabled = i < int(q["shadow_lights"])
	if environment:
		environment.ssao_enabled = q["ssao"]
		environment.glow_enabled = q["glow"]


func apply_day(d: int) -> void:
	day = clampi(d, 1, 5)
	var k: float = DAY_LIGHT[day]
	for z in lights_by_zone:
		if z != "street":
			set_zone_power(z, k)
	if environment:
		environment.ambient_light_energy = 0.07 * k
		environment.fog_density = 0.018 + 0.012 * (1.0 - k)


## Light power per zone (Day 4 power cut, flicker events). Respects reduce-flashing.
func set_zone_power(zone: String, k: float) -> void:
	for l in lights_by_zone.get(zone, []):
		(l as Light3D).light_energy = float(l.get_meta("base_energy", 1.0)) * k


# ------------------------------------------------------------------ seats & sound
func _collect_seats_and_sounds() -> void:
	seats.clear()
	sound_emitters.clear()
	for n in scene.find_children("SEAT_*", "", true, false):
		seats[int(String(n.name).trim_prefix("SEAT_"))] = n
	for s in markers.get("sound", []):
		sound_emitters.append({"id": s["id"], "kind": s["kind"], "position": b2g(s["pos"])})


# ------------------------------------------------------------------ environment
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.008, 0.016)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.40, 0.42)
	env.ambient_light_energy = 0.07
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.04, 0.045, 0.05)
	env.fog_density = 0.018
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.88
	env.adjustment_contrast = 1.05
	environment = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
