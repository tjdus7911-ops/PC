class_name Apparition
extends Node3D
## Something that should not be there: a Blender character (민재, the burnt figure, a customer
## with a wrong face, rows of dark sitters) that never takes part in the systems.
##   cctv_only  : rendered on visual layer 2 only — the player camera does not draw it, the
##                CCTV cameras do ("CCTV에만 보이는 사람")
##   dark       : near-black silhouette (behind frosted glass, rows of staring customers)
##   warp_face  : head bone squashed and twisted (scene A)
##   solid      : a body the player cannot pass (the chaser)

const LAYER_CCTV := 2

var char_id := ""
var anim: AnimationPlayer
var skel: Skeleton3D
var model: Node3D
var body: AnimatableBody3D
var speed := 0.0
var _path: PackedVector3Array = PackedVector3Array()
var _pi := 0
var _warp := false
var _head := -1
var _step_t := 0.0


static func make(id: String, opts: Dictionary = {}) -> Apparition:
	var a := Apparition.new()
	a.char_id = id
	a.name = "APP_" + id
	a.set_meta("opts", opts)
	return a


func _ready() -> void:
	var opts: Dictionary = get_meta("opts", {})
	model = (load("res://assets/models/characters/%s.gltf" % char_id) as PackedScene).instantiate()
	add_child(model)
	anim = model.find_children("*", "AnimationPlayer", true, false).front()
	skel = model.find_children("*", "Skeleton3D", true, false).front()
	for a in anim.get_animation_list():
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR if a in NPC.LOOPS else Animation.LOOP_NONE
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if opts.get("cctv_only", false):
			m.layers = LAYER_CCTV
		if opts.get("dark", false):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.012, 0.011, 0.012)
			mat.roughness = 1.0
			m.material_override = mat
	if opts.get("warp_face", false):
		_warp = true
		_head = skel.find_bone("head")
	if opts.get("big_face", false):
		_big = true
		_head = skel.find_bone("head")
	if opts.get("solid", false):
		body = AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.25
		cap.height = 1.7
		cs.shape = cap
		cs.position.y = 0.88
		body.add_child(cs)
		add_child(body)
	play(opts.get("anim", "idle"))


func play(n: String, blend := 0.2, spd := 1.0) -> void:
	if anim.has_animation(n):
		anim.play(n, blend)
		anim.speed_scale = spd


func face_point(p: Vector3) -> void:
	var d := p - global_position
	rotation.y = atan2(d.x, d.z)


func seat_at(seat_point: Vector3, toward: Vector3) -> void:
	## seated like NPC.place_seated, but facing `toward` (a swivelled chair)
	var dir := Vector3(toward.x - seat_point.x, 0, toward.z - seat_point.z).normalized()
	rotation.y = atan2(dir.x, dir.z)
	global_position = Vector3(seat_point.x, 0.0, seat_point.z) + dir * NPC.SIT_BACK
	play("sit", 0.0)
	anim.seek(randf() * 3.0, true)


func walk(points: PackedVector3Array, spd: float) -> void:
	_path = points
	_pi = 0
	speed = spd
	var was := _walking
	_walking = points.size() > 0
	if _walking and not (was and anim.current_animation == "walk"):
		play("walk", 0.2, spd / NPC.WALK_SPEED)   # re-paths keep the stride going instead of restarting it


func stop() -> void:
	_path = PackedVector3Array()
	speed = 0.0
	play("idle", 0.2)


func is_moving() -> bool:
	return _pi < _path.size()


var _big := false
var _walking := false


func _process(delta: float) -> void:
	if _big and _head >= 0:
		# 코앞의 얼굴: 머리가 부풀고, 고개가 꺾인 채 덜덜 떤다
		var j := sin(Time.get_ticks_msec() * 0.09) * 0.05
		skel.set_bone_pose_scale(_head, Vector3(1.75, 1.45, 1.6))
		skel.set_bone_pose_rotation(_head, Quaternion(Vector3(0, 0, 1), 0.32 + j) * Quaternion(Vector3(1, 0, 0), -0.18))
		return
	if _warp and _head >= 0:
		# a face that is wrong: squashed, stretched, tilted
		skel.set_bone_pose_scale(_head, Vector3(1.25, 0.72, 1.45))
		skel.set_bone_pose_rotation(_head, Quaternion(Vector3(0, 0, 1), 0.6) * Quaternion(Vector3(1, 0, 0), -0.35))
	if _pi >= _path.size():
		if _walking:
			_walking = false             # arrived: stand still (no walking on the spot)
			play("idle", 0.25)
			if has_meta("face_at_end"):
				face_point(get_meta("face_at_end"))
		return
	var target := _path[_pi]
	var to := target - global_position
	var step := speed * delta
	if to.length() <= step:
		global_position = target
		_pi += 1
	else:
		global_position += to.normalized() * step
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(1.0, delta * 10.0))
	_step_t -= delta
	if _step_t <= 0.0:
		_step_t = 0.38 if speed > 2.0 else 0.55
		AudioDirector.play("chase_step" if speed > 2.0 else "step_concrete", global_position, 0.0 if speed > 2.0 else -6.0)
