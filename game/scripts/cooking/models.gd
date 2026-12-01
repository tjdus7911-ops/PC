class_name Models
extends RefCounted
## Loads Blender-exported asset scenes for use as visuals (colliders stripped).

static var _cache: Dictionary = {}
const DIRS := ["food", "kitchen", "counter", "hall", "rooms", "characters"]


static func scene_for(model: String) -> PackedScene:
	if _cache.has(model):
		return _cache[model]
	for d in DIRS:
		var path := "res://assets/models/%s/%s.gltf" % [d, model]
		if ResourceLoader.exists(path):
			var ps: PackedScene = load(path)
			_cache[model] = ps
			return ps
	push_warning("model not found: " + model)
	_cache[model] = null
	return null


## Visual-only instance: physics bodies removed so held/placed food never blocks the player.
static func visual(model: String) -> Node3D:
	var ps := scene_for(model)
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	for b in n.find_children("*", "CollisionObject3D", true, false):
		b.get_parent().remove_child(b)
		b.queue_free()
	n.name = "VIS_" + model
	if model.begins_with("drink_") or model == "state_cup_ice":
		_fix_drink(n, model)
	return n


## Iced drinks: a thin clear cup over a solid drink (two see-through layers drew as a milky white cup),
## ice in between, and a straw — so an iced americano reads as one from across the counter.
static func _fix_drink(n: Node3D, model: String) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for s in m3.mesh.get_surface_count():
			var src := m3.get_active_material(s) as StandardMaterial3D
			if src == null:
				continue
			var mat := src.duplicate() as StandardMaterial3D
			match src.resource_name:
				"cup_clear":
					mat.albedo_color = Color(0.92, 0.95, 1.0, 0.13)
					mat.roughness = 0.05
					mat.metallic_specular = 0.8
					mat.render_priority = 2
				"americano":
					mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					mat.albedo_color = Color(0.1, 0.055, 0.03)
					mat.roughness = 0.12
				"icetea_liq":
					mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					mat.albedo_color = Color(0.8, 0.42, 0.12)
					mat.roughness = 0.15
				"ice":
					mat.albedo_color = Color(0.9, 0.95, 1.0, 0.5)
					mat.render_priority = 1
			m3.set_surface_override_material(s, mat)
	if model.begins_with("drink_"):
		var straw := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0035
		cm.bottom_radius = 0.0035
		cm.height = 0.2
		cm.radial_segments = 8
		straw.mesh = cm
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.08, 0.08, 0.08) if model == "drink_americano" else Color(0.85, 0.2, 0.2)
		sm.roughness = 0.4
		straw.material_override = sm
		straw.name = "straw"
		n.add_child(straw)
		straw.position = Vector3(0.012, 0.12, 0.0)
		straw.rotation = Vector3(0.0, 0.0, deg_to_rad(-12.0))


static func heap(color: Color, radius := 0.05, height := 0.025) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = height * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.55
	mi.material_override = mat
	return mi


static func disc(color: Color, radius: float, alpha := 1.0, rough := 0.1) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.004
	cm.radial_segments = 28
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color, alpha)
	mat.roughness = rough
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	return mi


## Tint every mesh under `n` (used for "heated / golden" without a separate model).
static func tint(n: Node, color: Color) -> void:
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for m in meshes:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.5
		(m as MeshInstance3D).material_override = mat
