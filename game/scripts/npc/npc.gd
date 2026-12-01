class_name NPC
extends Node3D
## One character in the world: Blender-built skinned model + its AnimationPlayer, a body the
## player bumps into, an "말 걸기" interaction, a speech bubble (text only, no voice) and simple
## locomotion along NavGraph paths (no physics: speed-matched walk cycle, smooth turning).
##   state: idle | walking | sitting | seated | standing_up | at_counter | gone

signal arrived
signal sat_down
signal talked(npc: NPC)

const WALK_SPEED := 1.25            ## walk clip covers ≈1.35 m per 1.08 s cycle
const LOOPS := ["idle", "walk", "talk", "sit", "sit_type", "sit_eat", "sit_call"]
const SIT_BACK := 0.42              ## pelvis sits this far behind the feet (rig units × height)

var char_id := ""
var label := ""                     ## nickname / name shown on the prompt
var persona: Dictionary = {}
var height := 1.72
var state := "idle"
var seat := 0
var anim: AnimationPlayer
var model: Node3D
var body: AnimatableBody3D
var talk_spot: Interactable
var bubble: Label3D
var _path: PackedVector3Array = PackedVector3Array()
var _pi := 0
var _speed := WALK_SPEED
var _yaw_target := 0.0
var _step_t := 0.0
var _bubble_t := 0.0
var _cur_anim := ""
var surface_at: Callable            ## Level.surface_at


static func make(id: String, info: Dictionary) -> NPC:
	var n := NPC.new()
	n.char_id = id
	n.name = "NPC_" + id
	n.label = info.get("label", id)
	n.height = float(info.get("height", 1.72))
	n.persona = info
	return n


func _ready() -> void:
	var ps: PackedScene = load("res://assets/models/characters/%s.gltf" % char_id)
	model = ps.instantiate()
	add_child(model)
	anim = model.find_children("*", "AnimationPlayer", true, false).front()
	for a in anim.get_animation_list():
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR if a in LOOPS else Animation.LOOP_NONE
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# body: the player bumps into people (follows the pelvis when seated)
	body = AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.22
	cap.height = 1.5 * height / 1.72
	cs.shape = cap
	body.add_child(cs)
	add_child(body)
	# talk target (layer 4, same as every interactable)
	talk_spot = Interactable.new()
	talk_spot.display_name = label
	talk_spot.verb = "말 걸기"
	talk_spot.target_id = "npc_" + char_id
	talk_spot.box_size = Vector3(0.5, 1.5, 0.5)
	talk_spot.reach_bonus = 0.5          # talk from 1.5–2.5 m, not nose to nose
	talk_spot.visual = model
	add_child(talk_spot)
	talk_spot.used.connect(func(_id): talked.emit(self))
	# speech bubble (text-only dialogue)
	bubble = Label3D.new()
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.no_depth_test = false
	bubble.font_size = 40
	bubble.pixel_size = 0.0022
	bubble.outline_size = 10
	bubble.modulate = Color(0.96, 0.94, 0.88)
	bubble.outline_modulate = Color(0.05, 0.05, 0.05, 0.9)
	bubble.width = 520
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.visible = false
	add_child(bubble)
	_place_body()
	play("idle")


func play(name: String, blend := 0.25, speed := 1.0) -> void:
	if not anim.has_animation(name):
		return
	if _cur_anim == name and anim.is_playing():
		anim.speed_scale = speed
		return
	_cur_anim = name
	anim.play(name, blend)
	anim.speed_scale = speed


func current_anim() -> String:
	return _cur_anim


func say(text: String, seconds := 4.0) -> void:
	bubble.text = Loc.t(text)
	bubble.visible = true
	_bubble_t = seconds
	AudioDirector.play("npc_hmm", global_position + Vector3.UP * 1.5, -8.0)


## Face a world direction (model front is +Z).
func face(dir: Vector3, instant := false) -> void:
	if Vector2(dir.x, dir.z).length() < 0.001:
		return
	_yaw_target = atan2(dir.x, dir.z)
	if instant:
		rotation.y = _yaw_target


## Seated: turn only a little in the chair toward `point` (no twisting out of the seat), then back.
func glance(point: Vector3, seconds := 4.0, max_turn := 0.45) -> void:
	var d := point - global_position
	if Vector2(d.x, d.z).length() < 0.001:
		return
	var base := rotation.y
	var want := atan2(d.x, d.z)
	_yaw_target = base + clampf(wrapf(want - base, -PI, PI), -max_turn, max_turn)
	await get_tree().create_timer(seconds).timeout
	if is_instance_valid(self) and state == "seated":
		_yaw_target = base


func walk_path(points: PackedVector3Array, speed := WALK_SPEED) -> void:
	_path = points
	_pi = 0
	_speed = speed
	if _path.is_empty():
		arrived.emit()
		return
	state = "walking"
	play("walk", 0.3, speed / WALK_SPEED)


func is_walking() -> bool:
	return state == "walking"


## Sit on the chair whose seat point is `seat_point` (feet slide under the desk, pelvis stays
## over the seat). The NPC must already stand at the chair spot facing the desk.
func sit_at(seat_point: Vector3, desk_dir: Vector3) -> void:
	state = "sitting"
	face(desk_dir, true)
	var root := Vector3(seat_point.x, 0.0, seat_point.z) + desk_dir.normalized() * SIT_BACK * height / 1.72
	play("sit_down", 0.2)
	var tw := create_tween()
	tw.tween_property(self, "global_position", root, anim.get_animation("sit_down").length)
	await tw.finished
	state = "seated"
	_place_body()
	play("sit_type", 0.3)
	sat_down.emit()


func stand_up_to(spot: Vector3) -> void:
	state = "standing_up"
	play("stand_up", 0.15)
	var tw := create_tween()
	tw.tween_property(self, "global_position", Vector3(spot.x, 0.0, spot.z), anim.get_animation("stand_up").length)
	await tw.finished
	state = "idle"
	_place_body()
	play("idle", 0.2)


## Seated from the start of the shift (no transition).
func place_seated(seat_point: Vector3, desk_dir: Vector3) -> void:
	face(desk_dir, true)
	global_position = Vector3(seat_point.x, 0.0, seat_point.z) + desk_dir.normalized() * SIT_BACK * height / 1.72
	state = "seated"
	_place_body()
	play("sit_type", 0.0)
	anim.seek(randf() * anim.current_animation_length, true)


func _place_body() -> void:
	if body == null:
		return
	var k := height / 1.72
	if state in ["seated", "sitting"]:
		body.position = Vector3(0, 0.8 * k, -SIT_BACK * k)        # over the chair (model back = -Z)
		talk_spot.position = Vector3(0, 0.95 * k, -0.25 * k)
	else:
		body.position = Vector3(0, 0.85 * k, 0)
		talk_spot.position = Vector3(0, 0.95 * k, 0)
	bubble.position = Vector3(0, (1.95 if state != "seated" else 1.55) * k, -0.2 * k if state == "seated" else 0.0)


func _process(delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, _yaw_target, minf(1.0, delta * 8.0))
	if _bubble_t > 0.0:
		_bubble_t -= delta
		if _bubble_t <= 0.0:
			bubble.visible = false
	if state != "walking" or _pi >= _path.size():
		return
	var target := _path[_pi]
	var to := target - global_position
	var step := _speed * delta
	if to.length() <= step:
		global_position = target
		_pi += 1
		if _pi >= _path.size():
			state = "idle"
			play("idle", 0.25)
			arrived.emit()
			return
	else:
		global_position += to.normalized() * step
		face(Vector3(to.x, 0, to.z))
	_step_t -= delta
	if _step_t <= 0.0:
		_step_t = 0.54 / maxf(0.5, _speed / WALK_SPEED)
		var surf: String = surface_at.call(global_position) if surface_at.is_valid() else "vinyl"
		var id := "step_stairs" if absf(to.y) > 0.05 else "step_" + surf
		AudioDirector.play(id, global_position, -7.0)
