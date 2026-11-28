class_name DeviceSpot
extends Interactable
## A seat's mouse / keyboard / headset / PC tower as a service target.
##   mouse·keyboard·headset : hold the matching spare and press E → 교체 (old one goes to your hand)
##   pc                     : empty hands, E → 전원 버튼 길게 누르기 (reboots a frozen PC)

var seat := 0
var dev := "mouse"
var prop: Node3D

const LABELS := {"mouse": "마우스", "keyboard": "키보드", "headset": "헤드셋", "pc": "본체"}


static func make(p: Node3D, seat_num: int, device: String) -> DeviceSpot:
	var d := DeviceSpot.new()
	d.name = "DEV_%s_%02d" % [device, seat_num]
	d.seat = seat_num
	d.dev = device
	d.display_name = "%02d번 %s" % [seat_num, LABELS[device]]
	d.target_id = "dev_%s_%02d" % [device, seat_num] if device != "pc" else "pc_%02d" % seat_num
	d.verb = "전원 버튼 누르기" if device == "pc" else "교체하기"
	d.prop = p
	d.visual = p
	p.get_parent().add_child(d)
	d._fit()
	return d


func _fit() -> void:
	# world-aligned trigger box around the prop's bounds (the spot is a sibling, not a child,
	# so it stays put when the old device is carried away)
	global_transform = Transform3D.IDENTITY
	var bb := _bounds()
	global_position = bb.get_center()
	box_size = (bb.size + Vector3.ONE * 0.08).max(Vector3.ONE * 0.16)
	for c in get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			(c.shape as BoxShape3D).size = box_size
			c.position = Vector3.ZERO


func _bounds() -> AABB:
	var out := AABB(prop.global_position, Vector3.ZERO)
	var meshes: Array = prop.find_children("*", "MeshInstance3D", true, false)
	if prop is MeshInstance3D:
		meshes.push_front(prop)
	var first := true
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var g := mi.global_transform * mi.get_aabb()
		out = g if first else out.merge(g)
		first = false
	return out


## Point this spot at a new prop (after a swap the spare becomes the seat's device).
func rebind(p: Node3D) -> void:
	prop = p
	visual = p
	_fit()


func use() -> void:
	pass   # handled by ServiceSystem
