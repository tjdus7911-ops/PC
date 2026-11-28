class_name DeliveryPoint
extends Interactable
## A seat's desk: hold a tray here and press E to serve.

var seat := 0
var desk_top := Vector3.ZERO


static func make(parent: Node, seat_num: int, top: Vector3, yaw: float) -> DeliveryPoint:
	var d := DeliveryPoint.new()
	d.name = "DELIVER_%02d" % seat_num
	d.seat = seat_num
	d.display_name = "%02d번 좌석" % seat_num
	d.verb = "배달하기"
	d.target_id = "deliver_%02d" % seat_num
	d.desk_top = top
	d.box_size = Vector3(0.9, 0.3, 0.5)
	parent.add_child(d)
	d.global_position = top + Vector3.UP * 0.15
	d.rotation.y = yaw
	return d


func use() -> void:
	pass   # needs a tray: handled by CookingSystem.use_with
