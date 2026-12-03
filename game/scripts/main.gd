extends Node3D
## Entry point: level + player + HUD + Day 1 intro slice.
## Pass `-- --no-quest` to skip the quest (used by automated tests).

var level: Level
var player: Player
var hud: HUD
var quest: Node
var orders: OrderManager
var seats: SeatSystem
var requests: RequestManager
var service: ServiceSystem
var npcs: NPCDirector
var horror: HorrorDirector
var phone: CounterPhone


func _ready() -> void:
	if "--autoplay" in OS.get_cmdline_user_args() and get_tree().root.get_node_or_null("AutoPilot") == null:
		get_tree().root.add_child.call_deferred(preload("res://tools/autoplay.gd").new())
		await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--day=") and not GameState.has_meta("cli_day"):
			GameState.set_meta("cli_day", true)     # only once: later reloads follow the story
			GameState.day = clampi(int(a.trim_prefix("--day=")), 1, GameState.LAST_DAY)
			GameState.skip_title = true
	# v0.13.12 밤을 다시 시작할 때(잡힌 뒤 "이 밤 다시 하기") 지난 판의 할 일이 남아 있으면
	# 끝나지 않은 주문이 계속 '진행 중'으로 세어져 시계가 멈췄다 — 새 장면은 깨끗하게 시작한다
	GuideManager.clear()
	GuideManager.targets.clear()
	GuideManager.set_tutorial(false)
	Interactable.by_target.clear()
	AudioDirector.set_snapshot("normal")
	level = Level.new()
	level.name = "Level"
	add_child(level)
	level.day = GameState.day
	level.load_level()
	level.apply_day(GameState.day)
	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)
	player = Player.new()
	player.name = "Player"
	player.level = level
	player.hud = hud
	add_child(player)
	player.global_transform = level.spawn
	player.set_facing(level.spawn.basis.get_euler().y)
	hud.set_camera(player.camera)
	if DebugOverlay.enabled():
		var dbg := DebugOverlay.new()
		dbg.name = "DebugOverlay"
		dbg.player = player
		dbg.pointer = hud.pointer
		add_child(dbg)
	orders = OrderManager.new()
	orders.name = "Orders"
	orders.hud = hud
	add_child(orders)
	level.cooking.player = player
	level.cooking.hud = hud
	level.cooking.orders = orders
	orders.cooking = level.cooking
	# counter: seats & clock, customer requests, hall-side jobs, management program
	seats = SeatSystem.new()
	seats.name = "Seats"
	add_child(seats)
	seats.setup(level)
	requests = RequestManager.new()
	requests.name = "Requests"
	requests.seats = seats
	requests.hud = hud
	add_child(requests)
	service = ServiceSystem.new()
	service.name = "Service"
	service.player = player
	service.hud = hud
	add_child(service)
	service.setup(level, seats, requests, orders)
	requests.service = service
	orders.requests = requests
	level.cooking.service = service
	hud.program.setup(seats, orders, requests)
	var pc: Interactable = Interactable.by_target.get("counter_pc")
	if pc:
		pc.verb = "관리 프로그램 열기"
		pc.used.connect(func(_id): hud.program.open())
	seats.time_warning.connect(func(n): hud.toast("chat", "관리 프로그램 · %02d번 좌석" % n, "남은 시간 10분 이하"))
	seats.start_day(level.day)
	npcs = NPCDirector.new()
	npcs.name = "NPCs"
	npcs.hud = hud
	npcs.player = player
	add_child(npcs)
	npcs.setup(level, seats, requests, orders)
	horror = HorrorDirector.new()
	horror.name = "Horror"
	add_child(horror)
	horror.setup(level, player, hud, npcs, seats, orders, requests)
	hud.cctv.horror = horror
	hud.cctv.npcs = npcs
	phone = CounterPhone.new()
	phone.name = "Phone"
	add_child(phone)
	phone.setup(hud)
	var cctv: Interactable = Interactable.by_target.get("cctv")
	if cctv:
		cctv.verb = "CCTV 보기"
		cctv.used.connect(func(_id): hud.cctv.open(false))
	for p in level.pickables:
		if p.kind.begins_with("clue_"):
			p.picked.connect(_on_clue)
	GuideManager.player = player
	if not "--no-quest" in OS.get_cmdline_user_args():
		if not GameState.skip_title:
			# 타이틀: 새 근무 / 이어하기 (저장된 밤의 처음부터)
			hud.screens.show_title(GameState.peek_save())
			var mode: String = await hud.screens.started
			if mode == "continue" and GameState.load_game():
				GameState.skip_title = true
				get_tree().reload_current_scene()
				return
			GameState.reset()
			if mode.begins_with("day:"):
				# 테스트용 날짜 선택: 그 날 밤의 처음부터 (수칙 기록은 0에서)
				GameState.day = clampi(int(mode.trim_prefix("day:")), 1, GameState.LAST_DAY)
				if GameState.day > 1:
					GameState.skip_title = true
					get_tree().reload_current_scene()
					return
		GameState.skip_title = false
		var night := GameState.day > 1
		quest = (preload("res://scripts/quests/night.gd") if night else preload("res://scripts/quests/day1_intro.gd")).new()
		if night:
			quest.horror = horror
			quest.phone = phone
		quest.hud = hud
		quest.orders = orders
		quest.requests = requests
		quest.seats = seats
		quest.npcs = npcs
		quest.level = level
		quest.skip_title = "--skip-title" in OS.get_cmdline_user_args()
		add_child(quest)
		quest.start()


## A story document was picked up: read it (it stays in your hand afterwards).
func _on_clue(p: Pickable) -> void:
	var c: Array = Story.CLUES.get(p.kind, [])
	if c.is_empty():
		return
	GameState.set_flag(p.kind)
	hud.doc.show_doc(c[0], c[1])
