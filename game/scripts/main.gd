extends Node3D
## Entry point: level + player + HUD + Day 1 intro slice.
## Pass `-- --no-quest` to skip the quest (used by automated tests).

var level: Level
var player: Player
var hud: HUD
var quest: Node
var orders: OrderManager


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
	GuideManager.player = player
	if not "--no-quest" in OS.get_cmdline_user_args():
		quest = preload("res://scripts/quests/day1_intro.gd").new()
		quest.hud = hud
		quest.orders = orders
		add_child(quest)
		quest.start()
