class_name Interactable
extends Area3D
## Anything the player can aim at and use with E.
## Creates its own trigger box on the "interact" physics layer (layer 4) and outlines its
## visual node (OutlineHull) while it is the current interaction target.

signal used(target_id: String)

const LAYER_INTERACT := 1 << 3
static var by_target: Dictionary = {}   ## guide target id -> Interactable

@export var target_id: String = ""
@export var display_name: String = ""
@export var verb: String = "상호작용"
@export var box_size := Vector3(0.35, 0.35, 0.35)
@export var visual: Node3D            ## node whose meshes get the outline (optional)

## The object's own size (local, centred on this node) — the trigger box above is inflated
## (margin, 16 cm minimum) so small things are easy to hit; aiming ranks by the real size.
var reach_bonus := 0.0                ## extra metres of reach (people: talk from a normal distance)
var tight_size := Vector3.ZERO
var _focus := false
var _guide := false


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
	tight_size = bb.size.max(Vector3.ONE * 0.02)
	box_size = (bb.size + Vector3.ONE * margin).max(Vector3.ONE * 0.16)
	for c in get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			(c.shape as BoxShape3D).size = box_size


func set_enabled(on: bool) -> void:
	collision_layer = LAYER_INTERACT if on else 0


func use() -> void:
	used.emit(target_id)
	GuideManager.notify("interact:" + target_id)


func set_focused(on: bool) -> void:
	_focus = on
	_apply()


func set_guided(on: bool) -> void:
	_guide = on
	_apply()


var _hulls: Array = []                ## outline hulls this interactable turned on


func _apply() -> void:
	# always clear exactly what we lit before (the visual may have been swapped meanwhile)
	OutlineHull.hide_nodes(_hulls)
	_hulls.clear()
	if visual == null or not is_instance_valid(visual):
		return
	if _focus or _guide:
		_hulls = OutlineHull.show(visual, true)


func _exit_tree() -> void:
	OutlineHull.hide_nodes(_hulls)
	_hulls.clear()
	if by_target.get(target_id) == self:
		by_target.erase(target_id)
