class_name LevelOptimizer
extends RefCounted
## Runtime rendering optimisations for the Blender-built level (Phase 10).
##
##  1. Static batching   — the 40 hall seats are built from ~600 small meshes (desk, chair,
##                         partitions, power strip, mouse pad …). Those never move or change, so
##                         they are merged per material into one mesh per hall cell (16 cells).
##                         Everything gameplay touches (monitors, devices, pickables, doors,
##                         guide visuals, lights) is left alone.
##  2. Occlusion culling — box occluders built from the wall colliders, so rooms behind walls
##                         (corridor, toilet, storage, kitchen …) are not drawn from the hall.
##  3. Visibility ranges — small props stop drawing beyond a distance (dark room, fog), tiny
##                         ones also stop casting shadows.
##  4. Light fade        — lights / shadows fade out with distance (Forward+ cost per light).
##  5. Light zones       — static props of the hall and of the back rooms go on their own render
##                         layers; back-room lights skip the hall layer and hall lights skip the
##                         back layer. Omni lights have no walls, so this stops light leaking
##                         through walls AND stops the shadowed corridor lights from rendering
##                         the hall's 40 seats into their shadow maps.

## top-level props safe to merge (static furniture, never referenced by gameplay code)
const BATCH_PREFIXES := ["desk_", "chair_", "partition_front", "partition_side", "multitap_", "mousepad_",
	"column", "wire_bundle", "ceiling_vent", "stand_aircon", "skirt"]
## wall colliders (Blender wall_x / wall_y names) → occluders. Doors, glass and the shelf are not walls.
const OCCLUDER_PREFIXES := ["ext_", "vest_", "kit_", "cor_s", "smk_e", "rooms_s", "room_div", "stair_", "smk_s_low"]
## hall area (Godot x, z) split into 4.5 × 2.2 m cells for batching, so frustum, occlusion and shadow-range culling still work
const CELL_X := [0.0, 4.5, 9.0, 13.5, 18.0]
const CELL_Z := [-12.1, -9.9, -7.7, -5.5, -3.3]

const HALL_LAYER := 11        ## render layer of static hall props
const BACK_LAYER := 12        ## render layer of static corridor / back-room props
const HALL_LIGHT_ZONES := ["hall", "counter", "vestibule"]
const BACK_LIGHT_ZONES := ["corridor", "toilet", "electrical", "storage", "kitchen", "stairwell"]

const SEAT_DEVICE := 0.75     ## diagonal (m): keyboards, mice, headsets, power strips, plates

const SMALL := 0.35          ## longest side (m) — "small" prop
const TINY := 0.15
const SMALL_RANGE := 11.0    ## visibility end distance for small props
const TINY_RANGE := 7.0

static var stats := {}


static func optimize(level: Level) -> Dictionary:
	stats = {"hall_props": 0, "back_props": 0, "batched_meshes": 0, "batched_surfaces": 0, "batches": 0, "occluders": 0, "ranged": 0, "no_shadow": 0}
	var keep := _protected(level)
	_batch(level, keep)
	_occluders(level)
	_ranges(level, keep)
	_light_fade(level)
	_light_zones(level, keep)
	return stats


## Nodes gameplay touches: interactable visuals, pickables, doors, devices, monitors, stalls …
static func _protected(level: Level) -> Dictionary:
	var keep := {}
	for it in level.get_tree().get_nodes_in_group("interactable") if level.is_inside_tree() else []:
		if it.get("visual") is Node3D:
			keep[it.visual] = true
	for p in level.pickables:
		keep[p] = true
	return keep


static func _top(scene: Node, n: Node) -> Node:
	while n.get_parent() != scene and n.get_parent() != null:
		n = n.get_parent()
	return n


static func _is_kept(n: Node, keep: Dictionary) -> bool:
	while n != null:
		if keep.has(n):
			return true
		n = n.get_parent()
	return false


static func _cell_of(p: Vector3) -> Vector2i:
	var cx := 0
	for i in range(1, CELL_X.size() - 1):
		if p.x >= CELL_X[i]:
			cx = i
	var cz := 0
	for i in range(1, CELL_Z.size()):
		if p.z >= CELL_Z[i]:
			cz = i
	return Vector2i(cx, cz)


# ------------------------------------------------------------------ 1. static batching
static func _batch(level: Level, keep: Dictionary) -> void:
	var scene: Node3D = level.scene
	var groups := {}        # "cx,cz|mat_id" -> {tool, mat, cell}
	var merged: Array = []
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.visible or _is_kept(m, keep):
			continue
		var top := String(_top(scene, m).name)
		var ok := false
		for pre in BATCH_PREFIXES:
			if top.begins_with(pre):
				ok = true
				break
		if not ok or m.skeleton != NodePath("") and m.get_node_or_null(m.skeleton) is Skeleton3D:
			continue
		var cell := _cell_of(m.global_position)
		for s in m.mesh.get_surface_count():
			var mat: Material = m.get_active_material(s)
			var key := "%d,%d|%d" % [cell.x, cell.y, mat.get_instance_id() if mat else 0]
			if not groups.has(key):
				groups[key] = {"st": SurfaceTool.new(), "mat": mat, "cell": cell, "n": 0}
			var g: Dictionary = groups[key]
			(g["st"] as SurfaceTool).append_from(m.mesh, s, m.global_transform)
			g["n"] += 1
			stats["batched_surfaces"] += 1
		merged.append(m)
	var root := Node3D.new()
	root.name = "StaticBatches"
	level.add_child(root)
	for key in groups:
		var g: Dictionary = groups[key]
		var st: SurfaceTool = g["st"]
		var mesh := st.commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var out := MeshInstance3D.new()
		out.name = "batch_%d_%d_%d" % [g["cell"].x, g["cell"].y, root.get_child_count()]
		out.mesh = mesh
		out.set_surface_override_material(0, g["mat"])
		# desks & chairs still cast shadows (the flashlight in the DAY 4 blackout)
		root.add_child(out)
		stats["batches"] += 1
	for m in merged:
		m.visible = false
		m.set_meta("batched", true)
	stats["batched_meshes"] = merged.size()


# ------------------------------------------------------------------ 2. occlusion culling
static func _occluders(level: Level) -> void:
	var root := Node3D.new()
	root.name = "Occluders"
	level.add_child(root)
	for cs in level.scene.find_children("*", "CollisionShape3D", true, false):
		var body := cs.get_parent()
		if body == null or cs.shape == null:
			continue
		var nm := String(body.name)
		var ok := false
		for pre in OCCLUDER_PREFIXES:
			if nm.begins_with(pre):
				ok = true
				break
		if not ok:
			continue
		var bb := _shape_aabb(cs.shape)
		var size := bb.size
		if size.y < 1.0:            # low walls / headers hide little
			continue
		var oc := OccluderInstance3D.new()
		var box := BoxOccluder3D.new()
		# slightly smaller than the wall so nothing visible at its edges is culled
		box.size = Vector3(maxf(size.x - 0.06, 0.01), size.y - 0.06, maxf(size.z - 0.06, 0.01))
		oc.occluder = box
		root.add_child(oc)
		oc.global_transform = (cs as Node3D).global_transform * Transform3D(Basis.IDENTITY, bb.get_center())
		stats["occluders"] += 1


static func _shape_aabb(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		var sz: Vector3 = (shape as BoxShape3D).size
		return AABB(-sz / 2.0, sz)
	var pts: PackedVector3Array = PackedVector3Array()
	if shape is ConcavePolygonShape3D:
		pts = (shape as ConcavePolygonShape3D).get_faces()
	elif shape is ConvexPolygonShape3D:
		pts = (shape as ConvexPolygonShape3D).points
	if pts.is_empty():
		return AABB()
	var out := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		out = out.expand(p)
	return out


# ------------------------------------------------------------------ 3. visibility ranges
static func _ranges(level: Level, _keep: Dictionary) -> void:
	for mi in level.scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.has_meta("batched"):
			continue
		var size := (m.global_transform.basis * m.get_aabb().size).abs()
		var longest := maxf(size.x, maxf(size.y, size.z))
		var nm := String(m.name)
		if nm.begins_with("monitor") or nm.begins_with("fluo") or nm.begins_with("fluorescent"):
			continue                  # lit screens and tubes read from across the room
		if longest < TINY:
			m.visibility_range_end = TINY_RANGE
			m.visibility_range_end_margin = 1.0
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stats["ranged"] += 1
			stats["no_shadow"] += 1
		elif longest < SMALL:
			m.visibility_range_end = SMALL_RANGE
			m.visibility_range_end_margin = 1.5
			stats["ranged"] += 1


# ------------------------------------------------------------------ 4. lights
static func _light_fade(level: Level) -> void:
	for l in level.find_children("*", "Light3D", true, false):
		var light := l as Light3D
		if light is DirectionalLight3D:
			continue
		light.distance_fade_enabled = true
		light.distance_fade_begin = 16.0 if light is OmniLight3D else 30.0
		light.distance_fade_length = 4.0
		light.distance_fade_shadow = 9.0


# ------------------------------------------------------------------ 5. light zones
static func zone_of(p: Vector3) -> String:
	## Godot coords: hall z -3.4 … -12.05; back rooms beyond -12.05 (the smoking room, west of
	## x 4.4, looks into the hall through glass and stays neutral)
	if p.z < -3.4 and p.z > -12.05 and p.x > 0.0 and p.x < 18.0:
		return "hall"
	if p.z <= -12.05 and p.z > -16.0 and (p.x > 4.4 or p.z < -13.75):
		return "back"
	return ""


static func _light_zones(level: Level, _keep: Dictionary) -> void:
	var hall_bit := 1 << (HALL_LAYER - 1)
	var back_bit := 1 << (BACK_LAYER - 1)
	var movable := {}
	for p in level.pickables:
		movable[p.item] = true
	var nodes: Array = level.scene.find_children("*", "MeshInstance3D", true, false)
	var batches := level.get_node_or_null("StaticBatches")
	if batches:
		nodes += batches.get_children()
	for mi in nodes:
		var m := mi as MeshInstance3D
		if m.mesh == null or m.has_meta("batched") or _is_kept(m, movable):
			continue
		var bb := m.global_transform * m.get_aabb()
		if bb.size.length() > 6.0:
			continue                       # merged structure (walls, floors) spans several rooms
		match zone_of(bb.get_center()):
			"hall":
				m.layers = hall_bit
				stats["hall_props"] += 1
				# Godot 4.3 shadow maps ignore the light cull mask, so the shadowed corridor /
				# kitchen lights would still redraw every keyboard and headset near the walls:
				# the small seat devices cast no shadows (unnoticeable in the dim hall)
				if bb.size.length() < SEAT_DEVICE and m.get_parent() != batches:
					m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					stats["no_shadow"] += 1
			"back":
				m.layers = back_bit
				stats["back_props"] += 1
	for zone in level.lights_by_zone:
		for l in level.lights_by_zone[zone]:
			var light := l as Light3D
			if zone in HALL_LIGHT_ZONES:
				light.light_cull_mask &= ~back_bit
			elif zone in BACK_LIGHT_ZONES:
				light.light_cull_mask &= ~hall_bit


## A prop leaving its room (picked up, carried) goes back to the default layer.
static func unzone(item: Node) -> void:
	var list: Array = item.find_children("*", "MeshInstance3D", true, false)
	if item is MeshInstance3D:
		list.append(item)
	for m in list:
		(m as MeshInstance3D).layers = 1
