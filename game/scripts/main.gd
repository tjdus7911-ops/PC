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


func _ready() -> void:
	level = Level.new()
	level.name = "Level"
	add_child(level)
	level.load_level()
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
	orders = OrderManager.new()
	orders.name = "Orders"
	orders.hud = hud
	add_child(orders)
	level.cooking.player = player
	level.cooking.hud = hud
	level.cooking.orders = orders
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
	GuideManager.player = player
	if not "--no-quest" in OS.get_cmdline_user_args():
		quest = preload("res://scripts/quests/day1_intro.gd").new()
		quest.hud = hud
		quest.orders = orders
		quest.requests = requests
		quest.seats = seats
		quest.npcs = npcs
		quest.level = level
		quest.skip_title = "--skip-title" in OS.get_cmdline_user_args()
		add_child(quest)
		quest.start()
