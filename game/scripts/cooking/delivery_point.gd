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


# ------------------------------------------------------------------ free spots on the desk
## Things standing on this desk (keyboard, mouse, headset, monitor, partitions) as XZ rects,
## found once from the level. Food and trash are put only where nothing else is.
var _blockers: Array[Rect2] = []
var _desk := Rect2()
var _ready_spots := false
var placed: Array[Node3D] = []        ## food / trash put on this desk
var blocker_names: Array[String] = []
var last_clean := true                ## the last free_spot found a place touching nothing

const STEP := 0.02
const MARGIN := 0.004
const FRONT_OVERHANG := 0.035


static func xz_rect(n: Node3D) -> Rect2:
	var bb := world_aabb(n)
	return Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z)


static func world_aabb(n: Node3D) -> AABB:
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.push_front(n)
	var out := AABB(n.global_position, Vector3.ZERO)
	var first := true
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var g := mi.global_transform * mi.get_aabb()
		out = g if first else out.merge(g)
		first = false
	return out


func _scan(scene: Node, skip: Node) -> void:
	_ready_spots = true
	var desk := scene.find_child("desk_%02d" % seat, true, false) as Node3D
	if desk == null:
		return
	var db := world_aabb(desk)
	desk_top.y = db.end.y
	_desk = Rect2(db.position.x, db.position.z, db.size.x, db.size.z).grow(-0.015)
	# a dish's rim may reach a little past the front edge (its base is narrower than the rim)
	_desk.size.y += FRONT_OVERHANG + 0.015
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m == desk or desk.is_ancestor_of(m) or m == skip or skip.is_ancestor_of(m):
			continue
		var nm := String(m.name)
		if nm.begins_with("chair") or nm.begins_with("mess_"):
			continue
		var bb := m.global_transform * m.get_aabb()
		if bb.size.x > 3.0 or bb.size.z > 3.0:
			continue                          # merged room structure (walls, floor) spans the level
		if bb.end.y < desk_top.y + 0.005 or bb.position.y > desk_top.y + 0.5:
			continue                          # under the desk (PC tower) or high above
		var r := Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z)
		if r.intersects(_desk):
			_blockers.append(r)
			blocker_names.append(nm)


## A free place on the desk for `item` (origin at its base), nearest to the right of the
## keyboard. Falls back to the old fixed spot when the desk is full.
func free_spot(item: Node3D, scene: Node, prefer := Vector2(0.3, -0.1)) -> Vector3:
	if not _ready_spots:
		_scan(scene, item)
	placed = placed.filter(func(p): return is_instance_valid(p) and p.is_inside_tree() \
		and p.global_position.distance_to(desk_top) < 0.9 and p != item)
	var ib := world_aabb(item)
	var off := Vector2(ib.get_center().x - item.global_position.x, ib.get_center().z - item.global_position.z)
	var half := Vector2(ib.size.x, ib.size.z) / 2.0 + Vector2.ONE * MARGIN
	var taken: Array[Rect2] = _blockers.duplicate()
	for p in placed:
		taken.append(xz_rect(p).grow(0.01))
	var want := Vector2(_desk.get_center().x + prefer.x, _desk.get_center().y + prefer.y)
	var best := Vector2.INF
	var best_d := INF
	var least := Vector2.INF             # desk full: the place that overlaps least
	var least_a := INF
	var x := _desk.position.x + half.x
	while x <= _desk.end.x - half.x:
		var z := _desk.position.y + half.y
		while z <= _desk.end.y - half.y:
			var r := Rect2(x - half.x, z - half.y, half.x * 2.0, half.y * 2.0)
			var ok := true
			var area := 0.0
			for t in taken:
				if r.intersects(t):
					ok = false
					area += r.intersection(t).get_area()
			if not ok and area < least_a:
				least_a = area
				least = Vector2(x, z)
			if ok:
				# near the wanted spot, and snug against the desk edge or other things, so the
				# next dish still finds room (simple corner packing)
				var d := Vector2(x, z).distance_to(want) - 0.12 * _contacts(r, taken)
				if d < best_d:
					best_d = d
					best = Vector2(x, z)
			z += STEP
		x += STEP
	placed.append(item)
	last_clean = best != Vector2.INF
	if best == Vector2.INF:
		best = least
	if best == Vector2.INF:
		return desk_top + Vector3(0, 0.002, 0.05)
	return Vector3(best.x - off.x, desk_top.y + 0.002, best.y - off.y)


func _contacts(r: Rect2, taken: Array[Rect2]) -> int:
	const GAP := 0.02
	var n := 0
	if r.position.x - _desk.position.x < GAP: n += 1
	if _desk.end.x - r.end.x < GAP: n += 1
	if r.position.y - _desk.position.y < GAP: n += 1
	if _desk.end.y - r.end.y < GAP: n += 1
	for t in taken:
		var ox := r.position.x < t.end.x and t.position.x < r.end.x
		var oz := r.position.y < t.end.y and t.position.y < r.end.y
		if oz and (absf(r.position.x - t.end.x) < GAP or absf(t.position.x - r.end.x) < GAP): n += 1
		if ox and (absf(r.position.y - t.end.y) < GAP or absf(t.position.y - r.end.y) < GAP): n += 1
	return n
