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
	return n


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
