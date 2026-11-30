class_name OutlineHull
extends RefCounted
## Builds and toggles outline hulls for an object (replaces the old material_overlay outline).
##
## Why: the old outline put a semi-transparent inverted hull on *every* surface through
## material_overlay. Drawn in the transparent pass it (1) filled transparent parts solid white
## (the ramen cooker's water tank, glass doors, partitions), (2) cracked open along hard edges
## (split normals), showing white lines across counters and inside sinks, and (3) stayed on
## props that were swapped while focused (seat devices).
##
## Now: one hull MeshInstance3D per visible mesh, created once and cached, child of that mesh:
##   · only the opaque surfaces (transparent ones are skipped)
##   · smoothed normals (positions welded), so the hull is closed — only the silhouette shows
##   · opaque outline shader, depth tested → hidden by walls / the object itself
##   · no shadows, not in reflections/CCTV layers

const HULL_NAME := "__outline_hull"
static var _mesh_cache: Dictionary = {}      # mesh RID → ArrayMesh (opaque surfaces, smooth normals) or null
static var _mat: ShaderMaterial
static var live: Array = []                  # hull nodes currently shown (debug overlay / tests)


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/outline.gdshader")
	return _mat


static func meshes_of(visual: Node) -> Array:
	var out: Array = []
	if visual == null or not is_instance_valid(visual):
		return out
	if visual is MeshInstance3D:
		out.append(visual)
	for m in visual.find_children("*", "MeshInstance3D", true, false):
		if String(m.name) != HULL_NAME:
			out.append(m)
	return out


## Show (or hide) hulls on every mesh under `visual`. Returns the hull nodes shown.
static func show(visual: Node, on: bool) -> Array:
	var shown: Array = []
	for m in meshes_of(visual):
		var mi := m as MeshInstance3D
		var h := mi.get_node_or_null(HULL_NAME) as MeshInstance3D
		if on:
			if not mi.is_visible_in_tree() or mi.layers == 0 or mi.mesh == null or mi.skin != null:
				continue
			if h == null:
				var hm := hull_mesh(mi)
				if hm == null:
					continue
				h = MeshInstance3D.new()
				h.name = HULL_NAME
				h.mesh = hm
				h.material_override = material()
				h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				h.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				h.layers = 1
				mi.add_child(h)
			h.visible = true
			shown.append(h)
			if not h in live:
				live.append(h)
		elif h:
			h.visible = false
			live.erase(h)
	live = live.filter(func(x): return is_instance_valid(x) and x.visible)
	return shown


static func hide_nodes(hulls: Array) -> void:
	for h in hulls:
		if is_instance_valid(h):
			h.visible = false
			live.erase(h)


static func _transparent(mat: Material) -> bool:
	if mat is BaseMaterial3D:
		return (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	return mat is ShaderMaterial


static func hull_mesh(mi: MeshInstance3D) -> ArrayMesh:
	var src: Mesh = mi.mesh
	var key := src.get_rid()
	if _mesh_cache.has(key) and _mesh_cache[key] != null and is_instance_valid(_mesh_cache[key]):
		return _mesh_cache[key]
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		if _transparent(mi.get_active_material(s)):
			continue
		var arr := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		if verts.is_empty():
			continue
		if norms.size() != verts.size():
			norms.resize(verts.size())
		# weld by position: average the normals of coincident vertices → closed hull
		var acc := {}
		for i in verts.size():
			var k := Vector3i(roundi(verts[i].x * 2000.0), roundi(verts[i].y * 2000.0), roundi(verts[i].z * 2000.0))
			acc[k] = acc.get(k, Vector3.ZERO) + norms[i]
		var smooth := PackedVector3Array()
		smooth.resize(verts.size())
		for i in verts.size():
			var k := Vector3i(roundi(verts[i].x * 2000.0), roundi(verts[i].y * 2000.0), roundi(verts[i].z * 2000.0))
			var n: Vector3 = acc[k]
			smooth[i] = n.normalized() if n.length() > 1e-5 else norms[i]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = verts
		a[Mesh.ARRAY_NORMAL] = smooth
		if arr[Mesh.ARRAY_INDEX] != null:
			a[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		var prim := (src as ArrayMesh).surface_get_primitive_type(s) if src is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES
		out.add_surface_from_arrays(prim, a)
	if out.get_surface_count() == 0:
		_mesh_cache[key] = null
		return null
	_mesh_cache[key] = out
	return out
