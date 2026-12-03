extends Node
## 잡힌 뒤 "이 밤 다시 하기" → 다시 출근 → 근무가 정상으로 흘러가는지 (헤드리스 점검)

var _done := false

func _ready() -> void:
	GameState.simple = true
	GameState.reset()
	GameState.day = 3
	GameState.skip_title = true
	_run.call_deferred()


func _main() -> Node:
	return get_tree().current_scene


func _work_ready() -> bool:
	var m := _main()
	return m != null and m.get("quest") != null and m.quest.get("phase") == "commute" and GuideManager.get_task("commute") != null


func _finish_commute() -> void:
	for i in 4:
		var t: GuideTask = GuideManager.get_task("commute")
		if t == null or t.is_done():
			return
		t.complete_step(String(t.current()["id"]))
		await get_tree().process_frame


func _run() -> void:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(m)
	get_tree().current_scene = m
	await _until(_work_ready, 30.0)
	await _finish_commute()
	await _until(func(): return _main().quest.phase == "work", 10.0)
	await get_tree().create_timer(20.0).timeout
	var q = _main().quest
	print("before caught: tasks=", GuideManager.tasks.size(), " open_jobs=", q.open_jobs())
	q._caught("27")
	await get_tree().create_timer(3.5).timeout
	_main().hud.screens.ending_done.emit()
	await get_tree().create_timer(1.0).timeout
	await _until(_work_ready, 30.0)
	print("after reload: tasks=", GuideManager.tasks.map(func(t): return t.id), " day=", GameState.day)
	await _finish_commute()
	await _until(func(): return _main().quest.phase == "work", 10.0)
	q = _main().quest
	var c0: float = _main().seats.clock
	await get_tree().create_timer(15.0).timeout
	var c1: float = _main().seats.clock
	print("RESULT phase=", q.phase, " clock ", c0, " -> ", c1, " open_jobs=", q.open_jobs(), " tasks=", GuideManager.tasks.map(func(t): return t.id))
	print("CAUGHT_OK" if c1 > c0 + 1.0 else "CAUGHT_FAIL")
	get_tree().quit()


func _until(f: Callable, secs: float) -> void:
	var t := 0.0
	while t < secs and not f.call():
		await get_tree().process_frame
		t += get_process_delta_time()
