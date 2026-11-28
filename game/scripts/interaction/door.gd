class_name Door
extends Interactable
## Hinged door leaf. The leaf node (with its own collider child) rotates around its hinge.
## Glass / wood / metal sound; the entrance rings the shop bell; locked doors only rattle.

signal toggled(door: Door, open: bool)

var leaf: Node3D
var open_yaw := 0.0
var closed_yaw := 0.0
var is_open := false
var locked := false
var material := "door_wood"
var bell := false
var _tween: Tween


static func attach(leaf_node: MeshInstance3D, label: String, closed_deg: float, start_open: bool, snd: String, is_locked := false, rings := false) -> Door:
	var d := Door.new()
	d.name = "DOOR_" + String(leaf_node.name)
	d.leaf = leaf_node
	d.display_name = label
	d.visual = leaf_node
	d.open_yaw = leaf_node.rotation.y          # as placed in Blender (open)
	d.closed_yaw = deg_to_rad(closed_deg)
	d.material = snd
	d.locked = is_locked
	d.bell = rings
	leaf_node.add_child(d)
	d.fit_to(leaf_node, 0.08)
	d.is_open = start_open and not is_locked
	leaf_node.rotation.y = d.open_yaw if d.is_open else d.closed_yaw
	d._update_verb()
	return d


func _update_verb() -> void:
	verb = "잠겨 있음" if locked else ("닫기" if is_open else "열기")


func use() -> void:
	if locked:
		AudioDirector.play("door_metal", leaf.global_position, -8.0)
		return
	set_open(not is_open)
	super.use()


func set_open(on: bool, instant := false) -> void:
	if locked and on:
		return
	is_open = on
	_update_verb()
	var target := open_yaw if on else closed_yaw
	if _tween:
		_tween.kill()
	if instant:
		leaf.rotation.y = target
	else:
		_tween = create_tween()
		_tween.tween_property(leaf, "rotation:y", target, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		AudioDirector.play(material, leaf.global_position)
		if bell and on:
			AudioDirector.play("door_bell", leaf.global_position)
	toggled.emit(self, on)
