class_name NavGraph
extends RefCounted
## Walking graph for NPCs (customers, 김 사장). Hand-placed corridors of the PC방 plus one
## approach per seat, checked against the level's colliders when built: an edge a capsule
## cannot pass (e.g. the row-3 lane cut by the column next to seat 27) is dropped, so A* routes
## around it (seats 28~30 are reached from the east aisle).
##
## Key points (Blender plan coordinates, converted with Level.b2g):
##   street → stairs → vestibule → entrance door → hall south edge → counter front
##   central walkway x = 9.6 (east of the two centre columns), west aisle x = 1.3, east aisle x = 16.6
##   row lanes run behind each row of chairs; "seat_N" = standing spot at the chair

const STREET := 3.4
const LANE_Y := {1: 10.32, 2: 8.17, 3: 6.02, 4: 3.82}
const X_WEST := 1.3
const X_MID := 9.6
const X_EAST := 16.6
const CLEAR_RADIUS := 0.17

var astar := AStar3D.new()
var ids: Dictionary = {}          ## name → id
var pos: Dictionary = {}          ## name → Vector3 (Godot)
var dropped: Array = []           ## [a, b] edges removed by the clearance check
var _next := 0


static func p(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x, z, -y)


func add(name: String, at: Vector3) -> void:
	ids[name] = _next
	pos[name] = at
	astar.add_point(_next, at)
	_next += 1


func link(a: String, b: String) -> void:
	astar.connect_points(ids[a], ids[b])


func build(level: Node) -> void:
	# entry: street → stairs → vestibule → door → hall
	add("street", p(1.5, -7.2, STREET))
	add("stairs_top", p(1.5, -4.9, STREET))
	add("stairs_bottom", p(1.5, -0.25))
	add("vestibule", p(1.7, 1.2))
	add("door_out", p(3.7, 1.62))
	add("door_in", p(5.1, 1.62))
	add("counter_west", p(5.9, 2.9))
	add("hall_sw", p(6.6, LANE_Y[4]))
	add("counter_front", p(9.6, 3.62))
	add("staff", p(9.3, 1.75))           # behind the counter (김 사장)
	add("staff_west", p(6.4, 1.7))
	for a in [["street", "stairs_top"], ["stairs_top", "stairs_bottom"], ["stairs_bottom", "vestibule"], ["vestibule", "door_out"],
			["door_out", "door_in"], ["door_in", "counter_west"], ["counter_west", "hall_sw"], ["door_in", "staff_west"], ["staff_west", "staff"]]:
		link(a[0], a[1])
	# aisles & lanes
	for r in LANE_Y:
		var y: float = LANE_Y[r]
		add("w%d" % r, p(X_WEST, y))
		add("m%d" % r, p(X_MID, y))
		add("e%d" % r, p(X_EAST, y))
	for r in [1, 2, 3]:
		link("w%d" % r, "w%d" % (r + 1))
		link("m%d" % r, "m%d" % (r + 1))
		link("e%d" % r, "e%d" % (r + 1))
	link("hall_sw", "m4")
	link("counter_front", "m4")
	link("hall_sw", "counter_front")
	# one lane node per seat (behind its chair) + the chair spot
	var lanes: Dictionary = {}       ## row → [[x, name], ...]
	for num in level.seats:
		var sp: Node3D = level.seats[num]
		var row := (int(num) - 1) / 10 + 1
		var lane := "lane_%02d" % num
		add(lane, Vector3(sp.global_position.x, 0.0, -LANE_Y[row]))
		add("seat_%02d" % num, Vector3(sp.global_position.x, 0.0, sp.global_position.z))
		link(lane, "seat_%02d" % num)
		lanes.get_or_add(row, []).append([sp.global_position.x, lane])
	for row in lanes:
		var row_nodes: Array = lanes[row]
		row_nodes.append([pos["w%d" % row].x, "w%d" % row])
		row_nodes.append([pos["m%d" % row].x, "m%d" % row])
		row_nodes.append([pos["e%d" % row].x, "e%d" % row])
		if row == 4:
			row_nodes.append([pos["hall_sw"].x, "hall_sw"])
			row_nodes.append([pos["counter_front"].x, "counter_front"])
		row_nodes.sort_custom(func(a, b): return a[0] < b[0])
		for i in row_nodes.size() - 1:
			if row == 4 and "counter_front" in [row_nodes[i][1], row_nodes[i + 1][1]]:
				continue
			link(row_nodes[i][1], row_nodes[i + 1][1])


## Remove edges a capsule can't walk along (call once colliders are in the physics space).
func validate(space: PhysicsDirectSpaceState3D) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = CLEAR_RADIUS
	shape.height = 1.1
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	for a in ids:
		if String(a).begins_with("seat_"):
			continue                 # the last step onto a chair goes through the chair on purpose
		for bid in astar.get_point_connections(ids[a]):
			var b := _name_of(bid)
			if b.begins_with("seat_") or ids[a] > bid:
				continue
			if a in ["street", "stairs_top", "stairs_bottom"] and b in ["street", "stairs_top", "stairs_bottom", "vestibule"]:
				continue             # stair ramp collider sits under the feet
			if [a, b] in [["door_out", "door_in"], ["door_in", "door_out"]] or a.begins_with("c_") and b.ends_with("_in") \
					or b.begins_with("c_") and a.ends_with("_in") or "smoke" in a or "smoke" in b:
				continue             # doors (entrance, back rooms, smoking room) are opened by the walker
			var pa: Vector3 = pos[a]
			var pb: Vector3 = pos[b]
			var n := maxi(2, int(pa.distance_to(pb) / 0.2))
			var blocked := false
			for i in n + 1:
				var c := pa.lerp(pb, float(i) / n) + Vector3.UP * 0.9
				q.transform = Transform3D(Basis.IDENTITY, c)
				if not space.intersect_shape(q, 1).is_empty():
					blocked = true
					break
			if blocked:
				astar.disconnect_points(ids[a], bid)
				dropped.append([a, b])


## Hall north → corridor → back rooms (used by apparitions and the DAY 5 chase).
func build_back(level: Node) -> void:
	add("hall_n1", p(9.6, 11.45))
	add("hall_n2", p(9.0, 11.85))
	add("c_mid", p(9.0, 12.9))
	for n in [["c_toilet", 4.92], ["c_elec", 6.45], ["c_storage", 10.75], ["c_e1", 13.3], ["c_e2", 15.7], ["c_end", 17.3]]:
		add(n[0], p(n[1], 12.9))
	add("toilet_in", p(4.3, 14.35))
	add("elec_in", p(7.2, 14.45))
	add("storage_in", p(11.5, 14.3))
	add("storage_gap", p(13.0, 14.8))
	add("hidden_in", p(14.6, 14.8))
	add("exit_door", p(15.7, 15.45))
	add("smoke_out", p(0.9, 11.55))
	add("smoke_in", p(2.3, 13.0))
	for e in [["m1", "hall_n1"], ["hall_n1", "hall_n2"], ["hall_n2", "c_mid"], ["c_toilet", "c_elec"], ["c_elec", "c_mid"],
			["c_mid", "c_storage"], ["c_storage", "c_e1"], ["c_e1", "c_e2"], ["c_e2", "c_end"], ["c_toilet", "toilet_in"],
			["c_elec", "elec_in"], ["c_storage", "storage_in"], ["storage_in", "storage_gap"], ["w1", "smoke_out"], ["smoke_out", "smoke_in"]]:
		link(e[0], e[1])
	_hidden_edges = [["storage_gap", "hidden_in"], ["hidden_in", "exit_door"]]


var _hidden_edges: Array = []


## DAY 5: the shelf is gone — the sealed room joins the graph.
func unlock_hidden() -> void:
	for e in _hidden_edges:
		link(e[0], e[1])


func _name_of(id: int) -> String:
	for k in ids:
		if ids[k] == id:
			return k
	return ""


func path(from: String, to: String) -> PackedVector3Array:
	if not ids.has(from) or not ids.has(to):
		return PackedVector3Array()
	return astar.get_point_path(ids[from], ids[to])


func nearest(at: Vector3) -> String:
	var id := astar.get_closest_point(at)
	return _name_of(id)
