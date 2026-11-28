class_name Player
extends CharacterBody3D
## First-person controller: walk / run / crouch, mouse look, subtle head bob, flashlight,
## interaction raycast (E), footstep events by floor surface (for the audio system).
## `autopilot` lets automated tests drive the same physics the player uses.

signal footstep(surface: String, running: bool)
signal interacted(target_id: String)
signal focus_changed(item: Interactable)

const WALK := 2.3
const RUN := 4.2
const CROUCH := 1.2
const ACCEL := 14.0
const EYE := 1.62
const EYE_CROUCH := 1.05
const REACH := 2.1
const STEP_HEIGHT := 0.22   ## curbs, thresholds, low lips (not chairs/desks)

var level: Node   ## level.gd (surface_at / zone_at)
var hud: HUD
var head: Node3D
var camera: Camera3D
var ray: RayCast3D
var flashlight: SpotLight3D
var focused: Interactable
var hand: Node3D
var held: Pickable
var last_place_hit: Dictionary = {}
var autopilot := false
var autopilot_target := Vector3.INF
var autopilot_run := false
var current_zone := ""
var _yaw := 0.0
var _pitch := 0.0
var _bob_t := 0.0
var _step_dist := 0.0
var _crouching := false


func _ready() -> void:
	collision_layer = 1 << 1
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.45
	floor_constant_speed = true
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.26
	cap.height = 1.72
	cs.shape = cap
	cs.position.y = 0.86
	add_child(cs)
	head = Node3D.new()
	head.position.y = EYE
	add_child(head)
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.03
	camera.current = true
	head.add_child(camera)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.collision_mask = 1 | Interactable.LAYER_INTERACT
	ray.collide_with_areas = true
	ray.add_exception(self)
	camera.add_child(ray)
	hand = Node3D.new()
	hand.name = "Hand"
	hand.position = Vector3(0.26, -0.26, -0.55)
	camera.add_child(hand)
	flashlight = SpotLight3D.new()
	flashlight.light_energy = 4.0          # bright enough to work through the DAY 4 blackout
	flashlight.spot_range = 16.0
	flashlight.spot_angle = 30.0
	flashlight.spot_attenuation = 0.85
	flashlight.light_color = Color(1.0, 0.95, 0.85)
	flashlight.shadow_enabled = true
	flashlight.visible = false
	flashlight.position = Vector3(0.18, -0.15, 0)
	camera.add_child(flashlight)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_facing(yaw: float) -> void:
	_yaw = yaw
	rotation.y = _yaw


func _unhandled_input(event: InputEvent) -> void:
	if hud and hud.is_menu_open():
		if event.is_action_pressed("pause") and hud.is_program_open():
			hud.program.close()
		elif event.is_action_pressed("pause") and not hud.is_dialogue_open():
			hud.toggle_pause()
		elif event.is_action_pressed("notebook"):
			hud.toggle_notebook()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * Settings.mouse_sensitivity
		_pitch = clampf(_pitch - event.relative.y * Settings.mouse_sensitivity, deg_to_rad(-85), deg_to_rad(85))
		rotation.y = _yaw
		head.rotation.x = _pitch
	elif event.is_action_pressed("interact"):
		use_focused()
	elif event.is_action_pressed("pick_up"):
		if held != null:
			use_focused()        # left click also "uses" the held item on the target
		elif not pick_up():
			use_focused()
	elif event.is_action_pressed("put_down"):
		put_down()
	elif event.is_action_pressed("flashlight"):
		flashlight.visible = not flashlight.visible
		AudioDirector.play("flashlight_click")
	elif event.is_action_pressed("notebook") and hud:
		hud.toggle_notebook()
	elif event.is_action_pressed("pause") and hud:
		hud.toggle_pause()


func _cooking() -> CookingSystem:
	return level.cooking if level and level.get("cooking") else null


func use_focused() -> void:
	var ck := _cooking()
	if held != null:
		if focused and ck and ck.use_with(held, focused):
			interacted.emit(focused.target_id)
			if hud and held:
				hud.show_hold_hint(held.display_name)
		elif focused and hud:
			hud.flash_hint("함께 사용할 수 없어요")
		return
	if focused == null:
		return
	if ck and (focused is Station or focused is Pickable) and ck.empty_use(focused):
		interacted.emit(focused.target_id)
		return
	if focused is Pickable:
		pick_up()
	else:
		focused.use()
		interacted.emit(focused.target_id)


## Pick up the aimed-at prop (hands must be empty).
func pick_up() -> bool:
	if held != null or not (focused is Pickable):
		return false
	held = focused as Pickable
	focused = null
	held.take(hand)
	if hud:
		hud.show_hold_hint(held.display_name)
	return true


## Put the held prop on the surface under the crosshair. Fails safely (keeps holding).
func put_down() -> bool:
	if held == null:
		return false
	var from := camera.global_position
	var to := from + -camera.global_transform.basis.z * (REACH + 0.4)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	last_place_hit = hit
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		if hud:
			hud.flash_hint("여기에는 놓을 수 없어요")
		return false
	var item := held
	held = null
	var flat := -camera.global_transform.basis.z
	var yaw := atan2(flat.x, flat.z)   # front (+Z of the prop) faces the player
	var at: Vector3 = hit["position"] + Vector3.UP * 0.002
	if _cooking():
		at = _cooking().adjust_drop(item, at)
	item.drop_at(at, yaw)
	if hud:
		hud.show_hold_hint("")
	return true


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	var running := false
	var blocked := hud != null and hud.is_menu_open()
	if autopilot and autopilot_target != Vector3.INF:
		var to := autopilot_target - global_position
		to.y = 0
		if to.length() > 0.15:
			var local := global_transform.basis.inverse() * to.normalized()
			input = Vector2(local.x, local.z)
		running = autopilot_run
	elif not blocked:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		running = Input.is_action_pressed("run")
		_crouching = Input.is_action_pressed("crouch")
	var speed := CROUCH if _crouching else (RUN if running else WALK)
	var dir := (global_transform.basis * Vector3(input.x, 0, input.y))
	dir.y = 0
	if dir.length() > 1.0:
		dir = dir.normalized()
	var target_v := dir * speed
	velocity.x = move_toward(velocity.x, target_v.x, ACCEL * delta)
	velocity.z = move_toward(velocity.z, target_v.z, ACCEL * delta)
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = minf(velocity.y, 0.0)
		_try_step_up(delta)
	move_and_slide()
	_update_head(delta, running)
	_update_focus()
	_update_zone()


## Climb small vertical lips: if the way ahead is blocked at foot height but free
## STEP_HEIGHT higher, lift the body; floor snapping settles it on the step.
func _try_step_up(delta: float) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z)
	if hv.length() < 0.2:
		return
	var ahead := hv.normalized() * maxf(hv.length() * delta, 0.06)
	var xf := global_transform
	if not test_move(xf, ahead):
		return
	var up := Vector3(0, STEP_HEIGHT, 0)
	if test_move(xf, up):
		return
	var raised := xf.translated(up)
	if test_move(raised, ahead):
		return            # a real wall/obstacle, not a step
	global_position += up


func _update_head(delta: float, running: bool) -> void:
	var hv := Vector2(velocity.x, velocity.z).length()
	var eye := EYE_CROUCH if _crouching else EYE
	if hv > 0.3 and is_on_floor():
		_bob_t += delta * (11.0 if running else 7.5)
		_step_dist += hv * delta
		var stride := 0.85 if running else 0.68
		if _step_dist >= stride:   # footsteps stop the instant movement stops
			_step_dist = 0.0
			var surf: String = level.surface_at(global_position) if level else "vinyl"
			footstep.emit(surf, running)
			AudioDirector.play("step_" + surf, global_position + Vector3.UP * 0.05, 3.0 if running else 0.0)
	else:
		_bob_t = 0.0
		_step_dist = 0.0
	var bob := sin(_bob_t) * 0.025 if (Settings.head_bob and hv > 0.3) else 0.0
	head.position.y = lerpf(head.position.y, eye + bob, minf(1.0, delta * 10.0))


func _update_focus() -> void:
	if not is_instance_valid(focused):
		focused = null                 # e.g. a customer who just walked out (freed refs aren't == null)
	var hit: Interactable = null
	if ray.is_colliding():
		var c := ray.get_collider()
		if is_instance_valid(c) and c is Interactable:
			hit = c
	if hit != focused:
		if focused:
			focused.set_focused(false)
		focused = hit
		if focused:
			focused.set_focused(true)
		focus_changed.emit(focused)
	if hud:
		var verb := ""
		var ck := _cooking()
		if not is_instance_valid(held):
			held = null                # the held prop was consumed / freed elsewhere
		if focused:
			var use := ck.verb_for(held, focused) if ck else ""
			if held != null:
				verb = ("E  " + use) if use != "" else ""
			elif use != "":
				verb = "E  " + use + ("   ·   좌클릭  집기" if focused is Pickable else "")
			else:
				verb = "좌클릭 · E  집기" if focused is Pickable else "E  " + focused.verb
		hud.show_prompt(focused.display_name if focused else "", verb)


func _update_zone() -> void:
	if level == null:
		return
	var z: String = level.zone_at(global_position)
	if z != current_zone:
		current_zone = z
		if z != "":
			GuideManager.notify("zone:" + z)
