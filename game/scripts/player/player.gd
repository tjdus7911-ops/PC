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
		elif event.is_action_pressed("pause") and hud.is_dialogue_open():
			hud.cancel_dialogue()
		elif event.is_action_pressed("pause"):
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
		_put_t = Time.get_ticks_msec()
		if not _throwable(held):
			put_down()                   # food etc.: placed at once (never thrown)
			_put_t = -1
	elif event.is_action_released("put_down") and _put_t >= 0:
		var hold_ms := Time.get_ticks_msec() - _put_t
		_put_t = -1
		if held != null:
			if hold_ms >= THROW_HOLD_MS:
				throw_held()
			else:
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
			if focused is Station and (focused as Station).stype == "source":
				hud.flash_hint("손에 든 것을 먼저 내려놓으세요 (우클릭)")
			else:
				hud.flash_hint("함께 사용할 수 없어요")
			last_fail = "들고 있는 %s(으)로 %s에서 할 수 있는 일이 없음" % [held.display_name, focused.display_name]
		elif focused == null:
			last_fail = String(focus_info.get("why", "대상 없음"))
		return
	if focused == null:
		last_fail = String(focus_info.get("why", "대상 없음"))
		return
	last_fail = ""
	# kitchen stations, props and seat devices (frozen PC → 전원 버튼) go through the rules first
	if ck and (focused is Station or focused is Pickable or focused is DeviceSpot) and ck.empty_use(focused):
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
		hud.show_hold_hint(held.display_name, _throwable(held))
	return true


const THROW_HOLD_MS := 350          ## 우클릭을 이만큼 누르고 있다 놓으면 던진다
var _put_t := -1


## 던질 수 있는 것: 빈 봉지·빈 컵·캔·행주·쓰레기 — 음식이 든 그릇, 쟁반, 단서는 안 던진다
func _throwable(p: Pickable) -> bool:
	if p == null or p.kind in ["serving_tray", "cleaning_rag"] or p.kind.begins_with("clue_") or p.has_meta("clue"):
		return false
	var v := Vessel.of(p)
	if v and not v.contents.is_empty():
		return false
	if v and v.vtype == "tray":
		return false
	return true


## 우클릭 길게 → 바라보는 쪽으로 던진다. 쓰레기통 가까이 떨어지면 쏙.
func throw_held() -> bool:
	if held == null or not _throwable(held):
		return put_down()
	var fwd := -camera.global_transform.basis.z
	var from := camera.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * 5.0, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var land: Vector3
	if not hit.is_empty() and (hit["normal"] as Vector3).y >= 0.6:
		land = hit["position"]
	else:
		var end: Vector3 = (hit["position"] as Vector3) - fwd * 0.25 if not hit.is_empty() else from + fwd * 4.0
		end.y = from.y                   # look down from eye height (a far point can be below the floor)
		var dq := PhysicsRayQueryParameters3D.create(end, end + Vector3.DOWN * 4.0, 1)
		dq.exclude = [get_rid()]
		var dh := get_world_3d().direct_space_state.intersect_ray(dq)
		if dh.is_empty():
			return put_down()
		land = dh["position"]
	var item := held
	held = null
	if hud:
		hud.show_hold_hint("")
	var ck := _cooking()
	var bin: Station = null
	if ck:
		for st in ck.stations:
			if st.stype == "trash" and Vector2(st.global_position.x - land.x, st.global_position.z - land.z).length() < 0.7:
				bin = st
	if bin:
		item.thrown_away.connect(func(p): _on_thrown_in(p), CONNECT_ONE_SHOT)
		item.throw_to(bin.global_position + Vector3.UP * 0.25, randf() * TAU, true)
		if hud:
			hud.flash_hint("쏙!")
	else:
		item.throw_to(land + Vector3.UP * 0.002, randf() * TAU, false)
	return true


func _on_thrown_in(p: Pickable) -> void:
	if level:
		level.pickables.erase(p)
	if is_instance_valid(p) and p.item:
		p.item.queue_free()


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
	# right click on a tray that is set down: the dish / drink goes onto the tray
	var ck := _cooking()
	if ck:
		var hv := Vessel.of(item)
		var tv := ck.tray_at(hit["position"], item)
		if tv == null and focused is Pickable and is_instance_valid(focused):
			var fp := focused as Pickable
			var host := fp if fp.kind == "serving_tray" else fp.on_tray
			if host and not host.held:
				tv = Vessel.of(host)          # aiming at the tray (or a dish on it)
		if tv and hv and hv.vtype in ["bowl", "plate", "cup", "can"]:
			held = null
			if ck.put_on_tray(item, tv):
				if hud:
					hud.show_hold_hint("")
				return true
			held = item
			return false
	held = null
	var flat := -camera.global_transform.basis.z
	var yaw := atan2(flat.x, flat.z)   # front (+Z of the prop) faces the player
	var at: Vector3 = hit["position"] + Vector3.UP * 0.002
	if _cooking():
		at = _cooking().adjust_drop(item, at)
	item.drop_at(at, yaw, true)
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
	var hit: Interactable = pick_focus()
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


# ------------------------------------------------------------------ aim → interaction target
## Before: one thin ray against world colliders AND trigger boxes; the first thing hit won.
## Small food on a shelf / counter sat inside the furniture's own box collider, so the ray
## stopped on the shelf and the soup packet could never be focused unless its trigger box
## happened to poke out; tiny items also needed pixel-exact aim.
## Now: every trigger box near the aim line is a candidate (aim assist cone, a few cm around
## the crosshair), visibility is checked separately (walls and other furniture block, but not
## the shelf / counter the item stands in), and the best candidate wins:
## on the crosshair > a little off it; small things over the big box they sit in;
## what the current guide step asks for over its neighbours.

const ASSIST_PER_M := 0.05      ## aim tolerance: metres per metre of distance …
const ASSIST_MIN := 0.035       ## … at least 3.5 cm
const ASSIST_MAX := 0.09        ## … at most 9 cm
var focus_info := {}            ## last decision (debug overlay / tests)
var last_fail := ""             ## why the last E / click did nothing (debug overlay)


func pick_focus() -> Interactable:
	var info := {"candidates": [], "blocked": [], "ray_hit": "", "why": ""}
	focus_info = info
	if camera == null or not is_inside_tree():
		return null
	var o := camera.global_position
	var dir := -camera.global_transform.basis.z
	var space := get_world_3d().direct_space_state
	# what the plain crosshair ray touches first (debug only)
	var rq := PhysicsRayQueryParameters3D.create(o, o + dir * REACH, 1 | Interactable.LAYER_INTERACT)
	rq.collide_with_areas = true
	rq.exclude = [get_rid()]
	var rh := space.intersect_ray(rq)
	if not rh.is_empty() and is_instance_valid(rh["collider"]):
		info["ray_hit"] = _label_of(rh["collider"])
	# every trigger box around the aim line
	var sq := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = REACH * 0.5 + ASSIST_MAX + 0.7      # NPCs are reachable a bit farther (reach_bonus)
	sq.shape = sph
	sq.transform = Transform3D(Basis(), o + dir * REACH * 0.5)
	sq.collision_mask = Interactable.LAYER_INTERACT
	sq.collide_with_areas = true
	sq.collide_with_bodies = false
	var step_target := ""
	var step_on := ""
	var t := GuideManager.selected_task()
	if t and not t.current().is_empty():
		step_target = String(t.current().get("target", ""))
		step_on = String(t.current().get("complete_on", ""))
	var best: Interactable = null
	var best_score := INF
	var picks: Array = []             # [it, score, tight_lateral]
	for r in space.intersect_shape(sq, 256):
		var c = r["collider"]
		if not (is_instance_valid(c) and c is Interactable) or c == held or (c is Pickable and (c as Pickable).held):
			continue
		var it := c as Interactable
		if it is DeliveryPoint and not (is_instance_valid(held) and (held.kind in ["serving_tray", "cleaning_rag"] \
				or (_cooking() and _cooking()._servable(Vessel.of(held))))):
			continue                      # a desk is a target only when you bring a tray
		var near := _closest_on_box(it, o, dir, it.box_size)
		var along: float = near[0]
		var lateral: float = near[1]
		var allowed := clampf(along * ASSIST_PER_M, ASSIST_MIN, ASSIST_MAX) + (0.02 if it == focused else 0.0)
		if along < 0.0 or along > REACH + 0.2 + it.reach_bonus or lateral > allowed:
			continue
		# rank by the object's real size, not the inflated trigger box: of two neighbours on a
		# shelf, the one actually under the crosshair wins (and the nearer if both are)
		var tsz := it.tight_size if it.tight_size != Vector3.ZERO else it.box_size
		var tight := _closest_on_box(it, o, dir, tsz)
		var t_lat: float = tight[1]
		# visible if the camera sees the aimed part, the middle or the top of it
		_through_container = false
		var blocker := _blocked(it, near[2], space)
		var side_view := false            # the crosshair's own line is blocked, another part shows
		if blocker != "":
			for pt in [it.global_position, it.global_transform * Vector3(0, it.box_size.y * 0.4, 0)]:
				if _blocked(it, pt, space) == "":
					blocker = ""
					side_view = true
					break
		if blocker != "":
			info["blocked"].append("%s ← %s" % [_label_of(it), blocker])
			continue
		var vol := tsz.x * tsz.y * tsz.z
		var entry: float = tight[3]
		var score := t_lat / ASSIST_MAX + 0.5 * lateral / allowed + 0.4 * entry / REACH + 0.03 * clampf(vol / 0.6, 0.0, 1.0)
		var wanted := (step_target != "" and it.target_id == step_target) \
			or (it is Pickable and step_on == "pickup:" + (it as Pickable).kind)
		if wanted:
			score -= 0.3
		# holding something: what it can be used on comes first (a tray → the seat's desk,
		# not the keyboard on it; a pot → the sink, not the cup beside it)
		if is_instance_valid(held) and _cooking() and _cooking().verb_for(held, it) != "":
			score -= 0.5
		# inside a desk / counter: still reachable (spare parts shelf, PC under the desk) but
		# never ahead of something lying openly on top
		if _through_container:
			score += 0.2
		if side_view:
			score += 0.3
		picks.append([it, score, t_lat])
	# a box that merely encloses another candidate (a desk around its keyboard, a seat's space
	# around a customer) loses to the thing inside it
	for a in picks:
		for b in picks:
			if a == b or a[2] > 0.001 or b[2] > 0.001:
				continue
			var A: Interactable = a[0]
			var B: Interactable = b[0]
			var la := A.global_transform.affine_inverse() * B.global_position
			if AABB(-A.box_size / 2.0, A.box_size).has_point(la) and A.box_size.length() > B.box_size.length() * 1.3:
				a[1] += 0.3
	for c in picks:
		info["candidates"].append([_label_of(c[0]), snappedf(c[2], 0.001), snappedf(c[1], 0.01)])
		if c[1] < best_score:
			best_score = c[1]
			best = c[0]
	if best == null:
		info["why"] = ("가려짐: " + str(info["blocked"][0])) if not info["blocked"].is_empty() else "조준 범위 안에 상호작용 대상 없음"
	info["focus"] = _label_of(best) if best else ""
	return best


## [distance along the aim ray, lateral distance to the trigger box, closest point on the box]
func _closest_on_box(it: Interactable, o: Vector3, dir: Vector3, size: Vector3) -> Array:
	var xf := it.global_transform
	var inv := xf.affine_inverse()
	var h := size * 0.5
	var lo := 0.0
	var hi := REACH + 0.9
	for i in 28:                      # distance to a convex box along a line is convex in t
		var m1 := lo + (hi - lo) / 3.0
		var m2 := hi - (hi - lo) / 3.0
		if _box_dist(xf, inv, h, o + dir * m1) <= _box_dist(xf, inv, h, o + dir * m2):
			hi = m2
		else:
			lo = m1
	var tt := (lo + hi) * 0.5
	var p := o + dir * tt
	var q := (inv * p).clamp(-h, h)
	var d := (xf * q - p).length()
	var entry := tt
	if d < 0.001:                     # on the box: where the line enters it (what you see first)
		var a := 0.0
		var b := tt
		if _box_dist(xf, inv, h, o) < 0.001:
			b = 0.0
		for i in 20:
			var m := (a + b) * 0.5
			if _box_dist(xf, inv, h, o + dir * m) < 0.001:
				b = m
			else:
				a = m
		entry = b
	return [tt, d, xf * (q * 0.8), entry]


static func _box_dist(xf: Transform3D, inv: Transform3D, h: Vector3, p: Vector3) -> float:
	return (xf * (inv * p).clamp(-h, h) - p).length()


## "" if the camera sees `target`, else the name of what is in the way. The item's own
## colliders and open shelving don't count, nor the desk / counter whose (box) collider holds
## the item — level colliders are box-shaped, so the PC under a desk or the spare parts on the
## shelf under the counter sit "inside" them (flagged, and ranked after open things).
func _blocked(it: Interactable, target: Vector3, space: PhysicsDirectSpaceState3D) -> String:
	var o := camera.global_position
	var owner_node: Node = it.visual if it.visual else it.get_parent()
	var center := it.global_position
	var ex: Array[RID] = [get_rid()]
	for i in 6:
		var q := PhysicsRayQueryParameters3D.create(o, target, 1)
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return ""
		var col = hit["collider"]
		var own: bool = is_instance_valid(col) and owner_node != null and (col == owner_node or owner_node.is_ancestor_of(col) \
			or (col as Node).is_ancestor_of(it))
		var npc := _npc_of(it)
		if npc and is_instance_valid(col) and npc.is_ancestor_of(col):
			own = true                       # a customer's own body doesn't hide them
		if it is DeviceSpot and is_instance_valid(col) and _npc_of_body(col) != null:
			own = true                       # reaching past the seated customer to their PC / mouse
		if own or _see_through(col):
			ex.append(hit["rid"])
			continue
		if _contains(col, hit["shape"], center):
			# a wall (structure, not a prop's collider) holds wall-mounted things: they are seen
			# only from the side they stick out of — never through the wall from the next room
			if not _is_prop_collider(col) and not _sticks_out(it, hit["position"], hit["normal"]):
				return _label_of(col)
			_through_container = true      # seen only "through" the furniture it stands in
			ex.append(hit["rid"])
			continue
		return _label_of(col)
	return ""


var _through_container := false


static func _npc_of_body(col: Object) -> Node:
	if not (col is Node):
		return null
	var p := (col as Node)
	for i in 5:
		if p == null:
			return null
		if p is NPC or p is Apparition:
			return p
		p = p.get_parent()
	return null


static func _npc_of(n: Node) -> Node:
	var p := n.get_parent()
	for i in 4:
		if p == null:
			return null
		if p is NPC or p is Apparition:
			return p
		p = p.get_parent()
	return null


## Open shelving / racks have one box collider for the whole frame, but you see (and reach)
## between the boards — they never hide what is on them or next to them.
static func _see_through(col: Object) -> bool:
	if not (col is Node):
		return false
	var n := String((col as Node).name)
	# office chairs are a coarse box around an open frame: you see (and reach) past them
	return n.contains("shelf") or n.contains("rack") or n.begins_with("chair_")


## Does the collider's shape (as a box) hold `p`? (the shelf / counter an item stands in or on)
## Level colliders of props are named "<prop>_c<n>"; walls / floors are not.
static func _is_prop_collider(col: Object) -> bool:
	if not (col is Node):
		return false
	var n := String((col as Node).name)
	var i := n.rfind("_c")
	return i > 0 and n.substr(i + 2).is_valid_int()


## Does the item reach out of the surface that was hit (toward the camera)?
static func _sticks_out(it: Interactable, at: Vector3, normal: Vector3) -> bool:
	var sz := it.tight_size if it.tight_size != Vector3.ZERO else it.box_size
	var h := sz * 0.5
	var best := -INF
	for c in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1),
			Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(-1, 1, 1), Vector3(1, 1, 1)]:
		best = maxf(best, (it.global_transform * (h * c)).dot(normal))
	return best > at.dot(normal) + 0.002


static func _contains(col: Object, shape_idx: int, p: Vector3) -> bool:
	if not (col is CollisionObject3D):
		return false
	var co := col as CollisionObject3D
	var owner_id := co.shape_find_owner(shape_idx)
	if owner_id < 0:
		return false
	var sh := co.shape_owner_get_shape(owner_id, 0)
	var xf := co.global_transform * co.shape_owner_get_transform(owner_id)
	var bb := LevelOptimizer._shape_aabb(sh)
	if bb.size == Vector3.ZERO:
		return false
	return bb.grow(0.03).has_point(xf.affine_inverse() * p)


static func _label_of(n: Object) -> String:
	if n == null or not is_instance_valid(n):
		return ""
	if n is Interactable and (n as Interactable).display_name != "":
		return "%s (%s)" % [(n as Interactable).display_name, String((n as Node).name)]
	return String((n as Node).name) if n is Node else str(n)


func _update_zone() -> void:
	if level == null:
		return
	var z: String = level.zone_at(global_position)
	if z != current_zone:
		current_zone = z
		if z != "":
			GuideManager.notify("zone:" + z)
