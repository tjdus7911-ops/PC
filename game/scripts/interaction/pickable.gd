class_name Pickable
extends Interactable
## A prop the player can pick up (left click or E) and put down (right click).
## The trigger box lives under the prop, so it moves with it. While held, the prop's own
## colliders and trigger are disabled. Putting down only succeeds on a valid surface — an
## item can never vanish or fall through the world.

signal picked(item: Pickable)
signal placed(item: Pickable)
signal thrown_away(p: Pickable)   ## v0.13.9 쓰레기통에 던져 넣음

@export var kind: String = ""          ## e.g. "ramen_pot", "soup_packet"
@export var sound: String = "pickup"   ## pickup / pickup_metal / plastic_bag / paper_flip
var item: Node3D                       ## the prop node that moves
var held := false
var home_parent: Node
var on_tray: Pickable = null           ## the serving tray this dish / drink sits on (rides along)


static func attach(prop: Node3D, item_kind: String, label: String, guide_alias := "", snd := "pickup") -> Pickable:
	var p := Pickable.new()
	p.name = "PICK_" + String(prop.name)
	p.kind = item_kind
	p.display_name = label
	p.target_id = guide_alias
	p.sound = snd
	p.verb = "집기"
	p.item = prop
	p.visual = prop
	prop.set_meta("pickable", p)
	prop.add_child(p)
	p.fit_to(prop)
	return p


func _ready() -> void:
	super._ready()
	home_parent = item.get_parent() if item else null


func use() -> void:
	pass   # handled by Player.pick_up / put_down


func _set_physics(on: bool) -> void:
	set_enabled(on)
	for b in item.find_children("*", "CollisionObject3D", true, false):
		if b == self:
			continue
		var co := b as CollisionObject3D
		if on:
			co.collision_layer = int(co.get_meta("layer", co.collision_layer))
		else:
			co.set_meta("layer", co.collision_layer)
			co.collision_layer = 0


func take(hand: Node3D) -> void:
	if _arc_tw and _arc_tw.is_valid():
		_arc_tw.kill()
		_arc_reset()
	if on_tray != null:                  # lifted off a tray: it is its own thing again
		var tv := Vessel.of(on_tray)
		if tv:
			tv.tray_remove(self)
	held = true
	set_focused(false)
	_set_physics(false)
	LevelOptimizer.unzone(item)
	item.reparent(hand, false)
	item.position = Vector3(0, -0.06, 0)
	item.rotation = Vector3.ZERO
	AudioDirector.play(sound, hand.global_position)
	_sync_tray(false)
	if target_id != "":
		GuideManager.notify("interact:" + target_id)
	GuideManager.notify("pickup:" + kind)
	picked.emit(self)


## Place at a world point on a surface, turned to face `yaw` (radians).
func drop_at(point: Vector3, yaw: float, soft := false) -> void:
	held = false
	var start := item.global_position
	var start_rot := item.global_rotation
	item.reparent(home_parent, false)
	item.global_position = point
	item.global_rotation = Vector3(0, yaw, 0)
	if soft:
		_arc(start, start_rot, point, yaw, 0.2, 0.07, 0.0)
	_set_physics(true)
	_sync_tray(true)
	AudioDirector.play("putdown", point)
	GuideManager.notify("place:" + kind)
	placed.emit(self)


## v0.13.9 손맛: 손에서 놓인 자리까지 짧은 포물선 → 톡, 살짝 통 튐. 놓인 자리(게임 로직)는 즉시 정해지고, 보이는 것만 따라간다.
var _arc_tw: Tween


func _arc(from: Vector3, from_rot: Vector3, to: Vector3, yaw: float, dur: float, height: float, spin: float) -> void:
	# the prop itself is already where it lands (logic, colliders); only its look travels there
	if _arc_tw and _arc_tw.is_valid():
		_arc_tw.kill()
		_arc_reset()
	_arc_vis.clear()
	for c in item.get_children():
		if c is Node3D and not (c is CollisionObject3D) and c != self:
			_arc_vis[c] = [(c as Node3D).position, (c as Node3D).rotation]
	if _arc_vis.is_empty():
		return
	var inv := item.global_basis.inverse()
	_arc_tw = item.create_tween()
	_arc_tw.tween_method(func(t: float):
		if not is_instance_valid(item) or held:
			return
		var off: Vector3 = inv * ((from.lerp(to, t) + Vector3.UP * sin(t * PI) * height) - to)
		for v in _arc_vis:
			if is_instance_valid(v):
				(v as Node3D).position = _arc_vis[v][0] + off
				(v as Node3D).rotation = _arc_vis[v][1] + Vector3(spin * (1.0 - t), 0, spin * 0.6 * (1.0 - t)),
		0.0, 1.0, dur)
	_arc_tw.tween_method(func(t: float):
		if not is_instance_valid(item) or held:
			return
		for v in _arc_vis:
			if is_instance_valid(v):
				(v as Node3D).position = _arc_vis[v][0] + Vector3.UP * sin(t * PI) * minf(0.02, height * 0.25)
				(v as Node3D).rotation = _arc_vis[v][1],
		0.0, 1.0, 0.13)
	_arc_tw.tween_callback(_arc_reset)


var _arc_vis: Dictionary = {}


func _arc_reset() -> void:
	for v in _arc_vis:
		if is_instance_valid(v):
			(v as Node3D).position = _arc_vis[v][0]
			(v as Node3D).rotation = _arc_vis[v][1]


## 던지기: 더 높은 포물선 + 빙글. into_trash면 쓰레기통 속으로 쏙 사라진다.
func throw_to(point: Vector3, yaw: float, into_trash: bool) -> void:
	var start := item.global_position
	var start_rot := item.global_rotation
	held = false
	item.reparent(home_parent, false)
	var d := start.distance_to(point)
	var dur := clampf(0.25 + d * 0.09, 0.3, 0.7)
	if into_trash:
		_set_physics(false)
		item.global_position = point
		_arc(start, start_rot, point, yaw, dur, 0.35 + d * 0.12, 4.0)
		await get_tree().create_timer(dur + 0.1).timeout
		AudioDirector.play("putdown", point, -2.0)
		GuideManager.notify("throw:trash")
		thrown_away.emit(self)
		return
	item.global_position = point
	item.global_rotation = Vector3(0, yaw, 0)
	_set_physics(true)
	_sync_tray(true)
	_arc(start, start_rot, point, yaw, dur, 0.35 + d * 0.12, 6.0)
	await get_tree().create_timer(dur).timeout
	AudioDirector.play("putdown", point, 2.0)
	GuideManager.notify("place:" + kind)
	placed.emit(self)


## A tray carries its dishes: while it is in the hand they ride along and can't be aimed at;
## once it is put down each one can be picked off again (left click / E on the dish).
func _sync_tray(enabled: bool) -> void:
	var v := Vessel.of(self)
	if v == null or v.vtype != "tray":
		return
	for p in v.tray_items:
		if is_instance_valid(p):
			p.set_enabled(enabled)
