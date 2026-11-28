extends Node
## Phase 1 playable slice of DAY 1 that exercises the guide system end to end:
##   1) 출근하기 (tutorial, active pointers)
##   2) 계란라면 조리 → 12번 좌석 배달 (pointer moves 냄비→싱크대→라면→스프→계란→인덕션→쟁반→좌석)
##   3) 08번 좌석 마우스 교체 요청 (arrives mid-order: pick it in the notebook to switch guidance)
## Cooking interactions are single E presses here; real ingredient handling arrives in Phase 4.

var hud: HUD
var orders: OrderManager
var _boss_spoken := false


static func task_commute() -> GuideTask:
	return GuideTask.make("commute", "PC방으로 출근하세요.", [
		{"id": "stairs", "text": "지하 계단으로 내려가세요.", "target": "stairs_top", "kind": "destination", "complete_on": "reach", "reach_radius": 1.4},
		{"id": "enter", "text": "출입문을 열고 PC방으로 들어가세요.", "target": "entrance_door", "kind": "destination", "complete_on": "zone:counter"},
		{"id": "counter", "text": "카운터로 가서 사장님을 만나세요.", "target": "counter", "kind": "destination", "complete_on": "reach", "reach_radius": 1.2},
		{"id": "notebook", "text": "카운터 위 업무수첩을 집으세요.", "target": "work_notebook"},
		{"id": "manual", "text": "주방 벽면 조리 매뉴얼을 확인하세요.", "target": "cooking_manual"},
		{"id": "seats", "text": "관리 PC에서 좌석 현황을 확인하세요.", "target": "counter_pc"},
	], "tutorial")


static func task_egg_ramen(seat := 12) -> GuideTask:
	var seat_id := "seat_%02d" % seat
	return GuideTask.make("order_egg_ramen_%d" % seat, "%02d번 좌석 · 계란라면을 조리하세요." % seat, [
		{"id": "accept", "text": "관리 PC에서 주문을 접수하세요.", "target": "counter_pc"},
		{"id": "kitchen", "text": "주방으로 가세요.", "target": "kitchen", "kind": "destination", "complete_on": "zone:kitchen"},
		{"id": "pot", "text": "냄비 보관대에서 냄비를 집으세요.", "target": "pot_storage"},
		{"id": "water", "text": "싱크대에서 물을 받으세요.", "target": "sink"},
		{"id": "noodle", "text": "선반에서 라면을 가져오세요.", "target": "ramen_shelf"},
		{"id": "soup", "text": "스프를 넣으세요.", "target": "soup"},
		{"id": "egg", "text": "계란 보관함에서 계란을 넣으세요.", "target": "egg_tray"},
		{"id": "heat", "text": "인덕션에서 끓이세요.", "target": "induction"},
		{"id": "tray", "text": "완성된 라면을 쟁반에 담으세요.", "target": "tray"},
		{"id": "deliver", "text": "%02d번 좌석으로 배달하세요." % seat, "target": seat_id, "kind": "destination", "complete_on": "reach", "reach_radius": 0.9},
		{"id": "return", "text": "카운터로 돌아가세요.", "target": "counter", "kind": "destination", "complete_on": "reach", "reach_radius": 1.2},
	], "order")


static func task_mouse_request(seat := 8) -> GuideTask:
	return GuideTask.make("req_mouse_%d" % seat, "%02d번 좌석 · 마우스가 안 돼요" % seat, [
		{"id": "spare", "text": "카운터 아래에서 여분 마우스를 꺼내세요.", "target": "spare_mouse"},
		{"id": "go", "text": "%02d번 좌석으로 가세요." % seat, "target": "seat_%02d" % seat, "kind": "destination", "complete_on": "reach", "reach_radius": 0.9},
	], "request")


func start() -> void:
	GuideManager.set_tutorial(true)
	GuideManager.add_task(task_commute(), true)
	GuideManager.objective_changed.connect(_on_objective)
	GuideManager.task_finished.connect(_on_finished)


func _on_objective() -> void:
	var t := GuideManager.get_task("commute")
	if t and not _boss_spoken and t.completed.has("counter"):
		_boss_spoken = true
		hud.show_dialogue("김 사장", "오늘부터 일하기로 한 친구지? 어려운 건 없어. 주문 들어오면 음식 만들어주고, 손님 나가면 자리 치워주면 돼.",
			["네. 알겠습니다."])
		await hud.dialogue_choice
		hud.show_dialogue("김 사장", "조리법은 주방 벽에 붙여놨어. 아, 그리고 27번 컴퓨터는 고장이니까 손님 받지 말고.", ["네."])


func _on_finished(task: GuideTask) -> void:
	match task.id:
		"commute":
			var first := orders.create(12, "egg_ramen", [], "no_break", true)
			first["task"].finished.connect(_on_first_order_done, CONNECT_ONE_SHOT)
			await get_tree().create_timer(40.0).timeout
			hud.toast("chat", "고객 채팅 · 08번 좌석", "아니 알바님. 여기 마우스가 왜 이래요?")
			GuideManager.add_task(task_mouse_request(8), false)


func _on_first_order_done(_t) -> void:
	GuideManager.set_tutorial(false)   # after the first order: pointers only when needed
	# SCENE 05: 본격적인 음식 주문 — several orders at once, pick one in the notebook
	orders.create(5, "kimchi_rice")
	orders.create(16, "jjapaghetti", ["cheese"])
	orders.create(21, "hotdog")
	orders.create(21, "icetea")
