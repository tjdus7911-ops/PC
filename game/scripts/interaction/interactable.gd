class_name Interactable
extends Area3D
## Anything the player can aim at and use with E.
## Creates its own trigger box on the "interact" physics layer (layer 4) and can outline a
## visual node with a thin ivory hull (material_overlay) when focused or guided.

signal used(target_id: String)

const LAYER_INTERACT := 1 << 3
static var by_target: Dictionary = {}   ## guide target id -> Interactable

@export var target_id: String = ""
@export var display_name: String = ""
@export var verb: String = "상호작용"
@export var box_size := Vector3(0.35, 0.35, 0.35)
@export var visual: Node3D            ## node whose meshes get the outline (optional)

var _focus := false
var _guide := false
static var _outline_mat: ShaderMaterial


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	monitorable = true
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_size
	cs.shape = bs
	add_child(cs)
	if target_id != "":
		by_target[target_id] = self


## Size/position the trigger box to a mesh's local bounds (call after adding as its child).
func fit_to(node: Node3D, margin := 0.06) -> void:
	var bb := AABB()
	var first := true
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.push_front(node)
	var inv := node.global_transform.affine_inverse()
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var local := (inv * mi.global_transform) * mi.get_aabb()
		bb = local if first else bb.merge(local)
		first = false
	if first:
		bb = AABB(Vector3(-0.1, 0, -0.1), Vector3(0.2, 0.2, 0.2))
	position = bb.get_center()
	box_size = (bb.size + Vector3.ONE * margin).max(Vector3.ONE * 0.16)
	for c in get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			(c.shape as BoxShape3D).size = box_size


func set_enabled(on: bool) -> void:
	collision_layer = LAYER_INTERACT if on else 0


func _exit_tree() -> void:
	if by_target.get(target_id) == self:
		by_target.erase(target_id)


func use() -> void:
	used.emit(target_id)
	GuideManager.notify("interact:" + target_id)


func set_focused(on: bool) -> void:
	_focus = on
	_apply()


func set_guided(on: bool) -> void:
	_guide = on
	_apply()


func _apply() -> void:
	if visual == null:
		return
	var mat: Material = _get_outline() if (_focus or _guide) else null
	for m in visual.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_overlay = mat
	if visual is MeshInstance3D:
		(visual as MeshInstance3D).material_overlay = mat


static func _get_outline() -> ShaderMaterial:
	if _outline_mat == null:
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = load("res://shaders/outline.gdshader")
	return _outline_mat
