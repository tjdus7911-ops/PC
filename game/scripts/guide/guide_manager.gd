extends Node
## Dynamic action guide (autoload "GuideManager").
##
## - Keeps a registry of guide targets (level GT_ markers + any live Node3D, e.g. a pot or an NPC).
## - Holds the player's jobs (GuideTask). Only the *selected* task drives the pointer.
## - Advances steps from gameplay triggers: notify("interact:sink"), notify("zone:kitchen"),
##   "reach" (distance check here), notify("event:order_accepted") ...
## - Applies the display policy (Settings.guide_mode, tutorial, idle timer, suppressions,
##   hidden clue / scare targets, chase = minimal direction only).
## The HUD (guide_hud.gd) only *reads* get_display() every frame.

signal objective_changed
signal task_added(task: GuideTask)
signal task_finished(task: GuideTask)

const DEFAULT_OBJECT_LIFT := 0.22      ## arrow floats this far above an object marker
const DEFAULT_DEST_LIFT := 1.85        ## diamond height above a floor destination
const DEFAULT_REACH := 1.3

var targets: Dictionary = {}           ## id -> {node: WeakRef, label, kind, hidden, lift}
var tasks: Array[GuideTask] = []
var selected_id: String = ""
var tutorial_active := false           ## Day 1 tutorial: point actively
var chase_mode := false                ## minimal escape direction only
var player: Node3D
var idle_time := 0.0                   ## seconds since the last progress on the selected task
var program_idle := 0.0                ## seconds spent in the counter program without progress
var _suppress: Dictionary = {}         ## reason -> count  (dialogue, cutscene, pre_scare, menu, notebook)


# ------------------------------------------------------------------ targets
func register_target(id: String, node: Node3D, info: Dictionary = {}) -> void:
	var kind: String = info.get("kind", "object")
	targets[id] = {
		"node": weakref(node),
		"label": info.get("label", id),
		"kind": kind,
		"hidden": bool(info.get("hidden_from_guide", info.get("hidden", false))),
		"lift": float(info.get("lift", DEFAULT_DEST_LIFT if kind == "destination" else DEFAULT_OBJECT_LIFT)),
	}


func unregister_target(id: String) -> void:
	targets.erase(id)


func has_target(id: String) -> bool:
	return targets.has(id) and targets[id]["node"].get_ref() != null


func target_position(id: String) -> Vector3:
	var t: Dictionary = targets.get(id, {})
	if t.is_empty():
		return Vector3.INF
	var n: Node3D = t["node"].get_ref()
	if n == null or not n.is_inside_tree():
		return Vector3.INF
	return n.global_position   # live: follows moving targets every frame


# ------------------------------------------------------------------ tasks
func add_task(task: GuideTask, select := false) -> GuideTask:
	tasks.append(task)
	task.started_msec = Time.get_ticks_msec()
	task.step_changed.connect(_on_step_changed)
	task.finished.connect(_on_task_finished)
	if select or selected_id == "":
		select_task(task.id)
	task_added.emit(task)
	objective_changed.emit()
	return task


func select_task(task_id: String) -> void:
	if selected_id != task_id:
		selected_id = task_id
		idle_time = 0.0
		program_idle = 0.0
		objective_changed.emit()


func selected_task() -> GuideTask:
	for t in tasks:
		if t.id == selected_id:
			return t
	return null


func get_task(task_id: String) -> GuideTask:
	for t in tasks:
		if t.id == task_id:
			return t
	return null


func remove_task(task_id: String) -> void:
	for t in tasks.duplicate():
		if t.id == task_id:
			tasks.erase(t)
	if selected_id == task_id:
		selected_id = tasks[0].id if not tasks.is_empty() else ""
	objective_changed.emit()


func clear() -> void:
	tasks.clear()
	selected_id = ""
	_suppress.clear()
	chase_mode = false
	idle_time = 0.0
	program_idle = 0.0
	objective_changed.emit()


## Report a gameplay trigger. Every open task may advance (work done for another order counts),
## but only the selected task is guided.
func notify(trigger: String) -> bool:
	var progressed := false
	for t in tasks.duplicate():
		if t.try_complete(trigger):
			progressed = true
	return progressed


func _on_step_changed(task: GuideTask) -> void:
	if task.id == selected_id:
		idle_time = 0.0
		program_idle = 0.0
	objective_changed.emit()


func _on_task_finished(task: GuideTask) -> void:
	task_finished.emit(task)
	tasks.erase(task)
	if selected_id == task.id:
		selected_id = ""
		for t in tasks:   # auto-select the oldest open job
			selected_id = t.id
			break
	idle_time = 0.0
	program_idle = 0.0
	objective_changed.emit()


# ------------------------------------------------------------------ policy
func push_suppress(reason: String) -> void:
	_suppress[reason] = _suppress.get(reason, 0) + 1


func pop_suppress(reason: String) -> void:
	if _suppress.has(reason):
		_suppress[reason] -= 1
		if _suppress[reason] <= 0:
			_suppress.erase(reason)


func is_suppressed() -> bool:
	return not _suppress.is_empty()


func set_chase(on: bool) -> void:
	chase_mode = on


func set_tutorial(on: bool) -> void:
	tutorial_active = on


## Same policy for guide hints inside 2D screens (counter program): menus suppress the 3D
## pointer, but the screen the player is using may still frame the button the step needs.
func hint_allowed() -> bool:
	return pointer_allowed(true)


## Pointer visibility from the policy alone (no camera checks).
func pointer_allowed(ignore_suppress := false) -> bool:
	var task := selected_task()
	if task == null or task.is_done():
		return false
	if Settings.guide_mode == Settings.GuideMode.OFF:
		return false
	if is_suppressed() and not (ignore_suppress and _suppress.keys() == ["program"]):
		return false          # dialogue, cutscene, pre-scare, menus
	var step := task.current()
	if step.get("hidden", false):
		return false
	var tid: String = step.get("target", "")
	if not has_target(tid) or targets[tid]["hidden"]:
		return false              # hidden clues / scare actors are never pre-revealed
	if chase_mode:
		return true               # minimal direction is always given while fleeing
	if step.get("point", false):
		return true               # 출근 길처럼 처음부터 바로 보여 줄 안내
	if tutorial_active or Settings.guide_mode == Settings.GuideMode.ALWAYS:
		return true
	if ignore_suppress and _suppress.has("program"):
		return program_idle >= Settings.guide_idle_seconds
	return idle_time >= Settings.guide_idle_seconds


## Everything the HUD needs this frame.
func get_display() -> Dictionary:
	var task := selected_task()
	var d := {
		"has_task": task != null and not task.is_done(),
		"title": "", "step": "", "progress": "", "pointer": false, "minimal": chase_mode,
		"target": "", "label": "", "kind": "object", "world": Vector3.INF, "waiting": maxi(0, tasks.size() - 1),
	}
	if not d["has_task"]:
		return d
	var step := task.current()
	d["title"] = task.title
	d["step"] = step.get("text", "")
	d["progress"] = task.progress_text()
	d["target"] = step.get("target", "")
	d["pointer"] = pointer_allowed()
	if has_target(d["target"]):
		var t: Dictionary = targets[d["target"]]
		d["label"] = t["label"]
		d["kind"] = step.get("kind", t["kind"])
		d["world"] = target_position(d["target"]) + Vector3.UP * t["lift"]
		d["anchor"] = target_position(d["target"])
	return d


# ------------------------------------------------------------------ per-frame
func _process(delta: float) -> void:
	if _suppress.has("program"):
		program_idle += delta
	else:
		program_idle = 0.0
	if is_suppressed():
		return               # dialogue/cutscene time does not count as being stuck
	idle_time += delta
	_check_reach()


func _check_reach() -> void:
	if player == null:
		return
	for t in tasks.duplicate():
		if t.is_done():
			continue
		var step: Dictionary = t.current()
		if step.get("complete_on", "") != "reach":
			continue
		var p := target_position(step.get("target", ""))
		if p == Vector3.INF:
			continue
		var a := Vector2(player.global_position.x, player.global_position.z)
		var b := Vector2(p.x, p.z)
		if a.distance_to(b) <= float(step.get("reach_radius", DEFAULT_REACH)) and absf(player.global_position.y - p.y) < 2.5:
			t.try_complete("reach")
