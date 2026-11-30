class_name Pickable
extends Interactable
## A prop the player can pick up (left click or E) and put down (right click).
## The trigger box lives under the prop, so it moves with it. While held, the prop's own
## colliders and trigger are disabled. Putting down only succeeds on a valid surface — an
## item can never vanish or fall through the world.

signal picked(item: Pickable)
signal placed(item: Pickable)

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
func drop_at(point: Vector3, yaw: float) -> void:
	held = false
	item.reparent(home_parent, false)
	item.global_position = point
	item.global_rotation = Vector3(0, yaw, 0)
	_set_physics(true)
	_sync_tray(true)
	AudioDirector.play("putdown", point)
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
