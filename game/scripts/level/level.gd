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
	"distribution_board": "distribution_board_01",
}

var scene: Node3D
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
	_register_guide_targets()
	_build_lights()
	_collect_seats_and_sounds()
	var s: Array = markers.get("spawn", [1.5, -8.2, 3.4, 0.0])
	spawn = Transform3D(Basis(Vector3.UP, float(s[3])), b2g(s))
	_build_environment()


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


func _make_interactable(gid: String, marker: Node3D, meta: Dictionary) -> void:
	var it := Interactable.new()
	it.name = "INT_" + gid
	it.target_id = gid
	it.display_name = meta.get("label", gid)
	var vis_name: String = OBJ_VISUAL.get(gid, "")
	var vis: Node3D = scene.find_child(vis_name, true, false) as Node3D if vis_name != "" else null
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
			shadow_budget -= 1
		add_child(light)
		light.global_position = pos
		lights_by_zone.get_or_add(zone, []).append(light)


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
