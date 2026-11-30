class_name GuideTask
extends RefCounted
## A multi-step job (order, request, story beat) the guide can point through.
##
## Each step is a Dictionary:
##   id          : String  unique within the task
##   text        : String  "선반에서 라면을 가져오세요."
##   target      : String  guide target id (GT_ marker id without prefix, or a dynamic id)
##   kind        : "object" | "destination"   (arrow above object / diamond + distance)
##   complete_on : "interact:<target>" | "reach" | "zone:<zone_id>" | "event:<name>"
##   reach_radius: float (optional, metres, for "reach")
##   hidden      : bool (optional) never point at this target (clues, scare actors)

signal step_changed(task: GuideTask)
signal finished(task: GuideTask)

var id: String
var title: String
var category: String = "work"      ## work | order | request | story | tutorial
var steps: Array[Dictionary] = []
var index: int = 0
var completed: Dictionary = {}      ## step id -> true (never re-guided)
var started_msec: int = 0


static func make(task_id: String, task_title: String, step_list: Array, cat := "work") -> GuideTask:
	var t := GuideTask.new()
	t.id = task_id
	t.title = task_title
	t.category = cat
	for s in step_list:
		var d: Dictionary = s.duplicate()
		d["kind"] = d.get("kind", "object")
		d["complete_on"] = d.get("complete_on", "interact:" + String(d.get("target", "")))
		t.steps.append(d)
	return t


func current() -> Dictionary:
	return steps[index] if index < steps.size() else {}


func is_done() -> bool:
	return index >= steps.size()


func progress_text() -> String:
	return "(%d/%d)" % [mini(index + 1, steps.size()), steps.size()]


## Complete the current step if `trigger` matches it. Returns true when progress was made.
func try_complete(trigger: String) -> bool:
	if is_done():
		return false
	var cur := current()
	if String(cur.get("complete_on", "")) != trigger:
		# an action done ahead of time is remembered so that step is never guided later
		if trigger != "reach" and not trigger.begins_with("zone:"):
			for i in range(index + 1, steps.size()):
				if steps[i].get("complete_on", "") == trigger and not completed.has(steps[i].get("id")):
					completed[steps[i].get("id")] = true
					break
		return false
	_advance()
	return true


## Mark a step done by id (e.g. player did it out of order). Skips already-finished steps.
func complete_step(step_id: String) -> void:
	for i in steps.size():
		if steps[i].get("id") == step_id:
			completed[step_id] = true
	while not is_done() and completed.has(current().get("id")):
		index += 1
	step_changed.emit(self)
	if is_done():
		finished.emit(self)


## Go back to `step_id` (a dish was rejected: cook it again). Steps from there on are undone.
func restart_from(step_id: String) -> void:
	for i in steps.size():
		if steps[i].get("id") == step_id:
			index = i
			for j in range(i, steps.size()):
				completed.erase(steps[j].get("id"))
			step_changed.emit(self)
			return


func _advance() -> void:
	completed[current().get("id")] = true
	index += 1
	while not is_done() and completed.has(current().get("id")):
		index += 1   # skip steps already done out of order: never guide them again
	step_changed.emit(self)
	if is_done():
		finished.emit(self)
