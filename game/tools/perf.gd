extends Node
## Rendering / frame-cost probe (needs a display, e.g. xvfb-run):
##   godot --path game --rendering-driver opengl3 --resolution 1600x900 res://tools/perf.tscn -- --no-quest [--label=before]
## Puts the player at fixed viewpoints and samples draw calls, objects, primitives and frame
## time. Writes ../renders/perf_<label>.json. (Under llvmpipe the absolute ms are software
## rendering times — compare runs with each other, not with real GPUs.)

const VIEWS := [
	["street", Vector3(1.5, 3.4, 8.2), 180.0, 4.0],
	["vestibule_to_hall", Vector3(2.2, 0.0, -2.5), -45.0, -4.0],
	["counter_to_hall", Vector3(9.6, 0.0, -1.95), 0.0, -8.0],
	["hall_back_to_counter", Vector3(16.5, 0.0, -11.5), 135.0, -6.0],
	["kitchen", Vector3(13.0, 0.0, -1.7), -90.0, -10.0],
	["corridor", Vector3(5.0, 0.0, -12.9), -90.0, -2.0],
	["toilet", Vector3(1.6, 0.0, -14.05), 0.0, -4.0],
	["storage", Vector3(11.4, 0.0, -14.3), 0.0, -4.0],
]
const SAMPLES := 6

var main: Node3D


func _ready() -> void:
	var label := "run"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--label="):
			label = a.trim_prefix("--label=")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.npcs.ready_done:
		await get_tree().process_frame
	main.seats.running = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			Settings.graphics_quality = int(a.trim_prefix("--quality="))
			Settings.apply_graphics()
			main.level.apply_graphics()
	await get_tree().create_timer(1.0).timeout
	var p: Player = main.player
	var vp := get_viewport()
	vp.get_camera_3d()
	var report := {"label": label, "quality": Settings.graphics_quality, "optimizer": main.level.optimize_stats, "renderer": RenderingServer.get_video_adapter_name(),
		"lights": main.level.find_children("*", "Light3D", true, false).size(),
		"shadow_lights": main.level.find_children("*", "Light3D", true, false).filter(func(l): return l.shadow_enabled).size(),
		"mesh_instances": main.find_children("*", "MeshInstance3D", true, false).size(),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"views": {}}
	if "--shadow-census" in OS.get_cmdline_user_args():
		for l in main.find_children("*", "Light3D", true, false):
			if not l.shadow_enabled or l == p.flashlight:
				continue
			var r: float = l.omni_range if l is OmniLight3D else l.spot_range
			var n := 0; var sf := 0
			for mi in main.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				if m.mesh == null or not m.is_visible_in_tree() or m.cast_shadow == 0:
					continue
				var bb := m.global_transform * m.get_aabb()
				var c := bb.get_center()
				var closest: Vector3 = (l.global_position as Vector3).clamp(bb.position, bb.end)
				if closest.distance_to(l.global_position) <= r:
					n += 1; sf += m.mesh.get_surface_count()
			print("shadow light %s range %.1f : %d casters, %d surfaces" % [l.name, r, n, sf])
	var tot := 0.0
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--views="):
			only = a.trim_prefix("--views=")
	if "--no-shadows" in OS.get_cmdline_user_args():
		for l in main.find_children("*", "Light3D", true, false):
			l.shadow_enabled = false
	if "--no-lights" in OS.get_cmdline_user_args():
		for l in main.find_children("*", "Light3D", true, false):
			l.visible = false
	for v in VIEWS:
		if only != "" and not v[0] in only.split(","):
			continue
		p.global_position = v[1]
		p.velocity = Vector3.ZERO
		p.set_facing(deg_to_rad(v[2]))
		p._pitch = deg_to_rad(v[3])
		p.head.rotation.x = p._pitch
		for i in 4:
			await RenderingServer.frame_post_draw
		var dc := 0.0; var ob := 0.0; var pr := 0.0
		var t0 := Time.get_ticks_usec()
		for i in SAMPLES:
			await RenderingServer.frame_post_draw
			dc += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			ob += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
			pr += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / SAMPLES
		if "--shots" in OS.get_cmdline_user_args():
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://").path_join("../renders/perf_%s_%s.png" % [label, v[0]]))
		if "--census" in OS.get_cmdline_user_args():
			_census(p.camera)
		tot += ms
		report["views"][v[0]] = {"frame_ms": snappedf(ms, 0.01), "draw_calls": roundi(dc / SAMPLES),
			"objects": roundi(ob / SAMPLES), "primitives": roundi(pr / SAMPLES)}
		print("%-22s %8.2f ms  draw %5d  obj %5d  prim %8d" % [v[0], ms, roundi(dc / SAMPLES), roundi(ob / SAMPLES), roundi(pr / SAMPLES)])
	report["avg_frame_ms"] = snappedf(tot / VIEWS.size(), 0.01)
	report["process_ms"] = snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01)
	report["physics_ms"] = snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01)
	report["video_mem_mb"] = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)
	report["static_mem_mb"] = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)
	print(JSON.stringify(report, "  "))
	var out := ProjectSettings.globalize_path("res://").path_join("../renders/perf_%s.json" % label)
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	get_tree().quit()


## Surfaces inside the camera frustum by top-level prop (ignores occlusion and light passes).
func _census(cam: Camera3D) -> void:
	var planes := cam.get_frustum()
	var by := {}
	var total := 0
	for mi in main.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var bb := m.global_transform * m.get_aabb()
		var c := bb.get_center()
		if m.visibility_range_end > 0.0 and c.distance_to(cam.global_position) > m.visibility_range_end:
			continue
		var inside := true
		for pl in planes:
			var ext := bb.size / 2.0
			var r := absf(pl.normal.x) * ext.x + absf(pl.normal.y) * ext.y + absf(pl.normal.z) * ext.z
			if pl.distance_to(c) > r:
				inside = false
				break
		if not inside:
			continue
		var n: Node = m
		while n.get_parent() != null and n.get_parent() != main.level.scene and n.get_parent() != main.level and n.get_parent() != main:
			n = n.get_parent()
		var k := String(n.name).rstrip("0123456789_")
		by[k] = by.get(k, 0) + m.mesh.get_surface_count()
		total += m.mesh.get_surface_count()
	var ks := by.keys()
	ks.sort_custom(func(a, b): return by[a] > by[b])
	print("   census total %d: %s" % [total, ", ".join(ks.slice(0, 14).map(func(k): return "%s %d" % [k, by[k]]))])
