class_name SeatSystem
extends Node
## 40 seats of the hall as the counter program sees them: who is logged in, prepaid time left,
## fee, screen. Owns the in-game clock (night shift 22:00 → 06:00).
##   status: empty | in_use | cleaning (customer left, desk not tidied yet) | broken (27번)
## Every state change goes through here so the program UI, the monitors in the hall and the
## guide triggers (topup:/move:/logout:/reboot:) stay in sync.

signal changed(seat: int)
signal clock_tick(minute: int)
signal time_warning(seat: int)          ## 10 minutes left
signal logged_out(seat: int)
signal kicked(seat: int, was: Dictionary)   ## 알바가 시간 남은 손님 PC를 꺼 버림 (before logged_out)
signal moved(from: int, to: int)

const PRICE_PER_HOUR := 1200
const SHIFT_START := 22 * 60            ## 22:00
const MINUTES_PER_SECOND := 0.5         ## 8 h shift ≈ 16 real minutes
const SCREEN_GAMES := ["monitor_game1", "monitor_game2", "monitor_game3", "monitor_game4"]
const BROKEN := [27]

## Day 1 regulars already playing when the shift starts. seat → [닉네임, 남은 분, 화면 1~4, 회원, 캐릭터]
## (night packages: long enough to last the shift; the quest decides who leaves or runs low)
const DAY1_START := {
	5: ["새벽감성", 420, 2, true, "cust_hoodie_f"], 8: ["롤하는직장인", 380, 4, true, "cust_office"],
	12: ["막차놓침", 480, 1, false, "cust_puffer"], 15: ["dkdlel", 300, 2, true, "cust_glasses"],
	19: ["치킨은사랑", 400, 3, true, "cust_heavy"], 23: ["광부123", 460, 1, true, "cust_jacket"],
	33: ["ㅇㅇ", 360, 4, false, "cust_mask_f"],
}
## v0.12 간단 버전 DAY 1: 단골 광부123(12번)·윤서(26번, 27번 옆자리) + 일반 손님 2명.
const DAY1_SIMPLE := {
	8: ["롤하는직장인", 380, 4, true, "cust_office"], 12: ["광부123", 480, 1, true, "cust_jacket"],
	16: ["치킨은사랑", 420, 3, true, "cust_heavy"], 26: ["윤서", 480, 2, true, "cust_hoodie_f"],
}

## v0.13 간단 버전 DAY 2~5: 단골 윤서(26번)는 매일, 광부123(12번)은 DAY 3까지. 손님은 날마다 조금씩 바뀐다.
const DAY_STARTS_SIMPLE := {
	2: {8: ["롤하는직장인", 400, 4, true, "cust_office"], 12: ["광부123", 480, 1, true, "cust_jacket"],
		16: ["치킨은사랑", 420, 3, true, "cust_heavy"], 20: ["dkdlel", 300, 2, true, "cust_glasses"],
		26: ["윤서", 480, 2, true, "cust_hoodie_f"]},
	3: {6: ["dkdlel", 330, 2, true, "cust_glasses"], 12: ["광부123", 480, 1, true, "cust_jacket"],
		19: ["치킨은사랑", 460, 3, true, "cust_heavy"], 26: ["윤서", 480, 2, true, "cust_hoodie_f"],
		33: ["ㅇㅇ", 300, 4, false, "cust_mask_f"]},
	4: {8: ["롤하는직장인", 470, 4, true, "cust_office"], 13: ["막차놓침", 480, 1, false, "cust_puffer"],
		21: ["ㅇㅇ", 300, 4, false, "cust_mask_f"], 26: ["윤서", 480, 2, true, "cust_hoodie_f"]},
	5: {9: ["롤하는직장인", 470, 4, true, "cust_office"], 15: ["dkdlel", 470, 2, true, "cust_glasses"],
		26: ["윤서", 480, 2, true, "cust_hoodie_f"], 30: ["ㅇㅇ", 300, 4, false, "cust_mask_f"]},
}

var level: Node
var seats: Dictionary = {}              ## num → Dictionary (see _blank)
var clock := float(SHIFT_START)         ## minutes since 00:00 of the shift's first day (may pass 1440)
var running := true
var time_scale := 1.0                  ## quest: ×3 while the player has nothing to do
var pc_revenue := 0
var _last_min := -1
var _screens: Dictionary = {}           ## model name → Mesh


static func _blank(num: int) -> Dictionary:
	return {"num": num, "status": "empty", "nick": "", "member": false, "start": 0.0, "remain": 0.0,
		"paid": 0, "screen": 0, "warned": false, "frozen": false, "call": "", "char": ""}


func setup(lvl: Node) -> void:
	level = lvl
	for num in level.seats:
		seats[num] = _blank(num)
	for b in BROKEN:
		if seats.has(b):
			seats[b]["status"] = "broken"


## Who is already playing when the shift starts, DAY 2~5 (fewer people as the week goes on).
const DAY_STARTS := {
	2: {4: ["새벽감성", 440, 2, true, "cust_hoodie_f"], 9: ["치킨은사랑", 420, 3, true, "cust_heavy"],
		14: ["dkdlel", 460, 2, true, "cust_glasses"], 18: ["광부123", 470, 1, true, "cust_jacket"],
		22: ["롤하는직장인", 300, 4, true, "cust_office"], 31: ["ㅇㅇ", 470, 4, false, "cust_mask_f"],
		35: ["막차놓침", 400, 1, false, "cust_puffer"]},
	3: {6: ["새벽감성", 470, 2, true, "cust_hoodie_f"], 11: ["dkdlel", 470, 2, true, "cust_glasses"],
		18: ["광부123", 470, 1, true, "cust_jacket"], 24: ["치킨은사랑", 300, 3, true, "cust_heavy"],
		33: ["ㅇㅇ", 470, 4, false, "cust_mask_f"]},
	4: {8: ["롤하는직장인", 470, 4, true, "cust_office"], 13: ["광부123", 470, 1, true, "cust_jacket"],
		21: ["막차놓침", 470, 1, false, "cust_puffer"], 33: ["ㅇㅇ", 470, 4, false, "cust_mask_f"]},
	5: {12: ["막차놓침", 470, 1, false, "cust_puffer"], 26: ["ㅇㅇ", 470, 4, false, "cust_mask_f"],
		28: ["광부123", 470, 1, true, "cust_jacket"]},
}


func start_day(day: int) -> void:
	clock = float(SHIFT_START)
	var table: Dictionary = (DAY1_SIMPLE if GameState.simple else DAY1_START) if day == 1 \
		else (DAY_STARTS_SIMPLE if GameState.simple else DAY_STARTS).get(day, {})
	for num in table:
		var c: Array = table[num]
		login(num, c[0], float(c[1]), int(c[2]), c[3], true, c[4])


# ------------------------------------------------------------------ clock
func _process(delta: float) -> void:
	if not running:
		return
	clock += delta * MINUTES_PER_SECOND * time_scale
	advance(delta * MINUTES_PER_SECOND * time_scale)


## Spend `minutes` of game time on every logged-in seat (tests call this directly).
func advance(minutes: float) -> void:
	for num in seats:
		var s: Dictionary = seats[num]
		if s["status"] != "in_use":
			continue
		s["remain"] = maxf(0.0, float(s["remain"]) - minutes)
		if s["remain"] <= 10.0 and not s["warned"]:
			s["warned"] = true
			time_warning.emit(num)
			changed.emit(num)
		if s["remain"] <= 0.0:
			logout(num)
	var m := int(clock)
	if m != _last_min:
		_last_min = m
		clock_tick.emit(m)


## Minutes since the shift started (22:00 → 0, 06:00 → 480).
func shift_minutes() -> float:
	return clock - SHIFT_START


func clock_text() -> String:
	var m := int(clock) % 1440
	return "%02d:%02d" % [m / 60, m % 60]


static func fmt_minutes(mins: float) -> String:
	var m := int(ceil(mins))
	return "%d:%02d" % [m / 60, m % 60]


# ------------------------------------------------------------------ sessions
func is_free(num: int) -> bool:
	return seats.has(num) and seats[num]["status"] == "empty"


func in_use_count() -> int:
	var n := 0
	for num in seats:
		if seats[num]["status"] == "in_use":
			n += 1
	return n


func login(num: int, nick: String, minutes: float, screen := 0, member := true, prepaid_before_shift := false, character := "") -> bool:
	if not is_free(num):
		return false
	var s: Dictionary = seats[num]
	s["status"] = "in_use"
	s["nick"] = nick
	s["member"] = member
	s["start"] = clock - (60.0 if prepaid_before_shift else 0.0)
	s["remain"] = minutes
	s["warned"] = minutes <= 10.0
	s["screen"] = screen if screen > 0 else 1 + (num % 4)
	s["frozen"] = false
	s["char"] = character
	if not prepaid_before_shift:
		_charge(minutes)
	set_screen(num, SCREEN_GAMES[int(s["screen"]) - 1])
	changed.emit(num)
	AudioDirector.set_crowd(in_use_count())
	return true


func logout(num: int, leave_mess := true) -> void:
	var s: Dictionary = seats[num]
	if s["status"] != "in_use":
		return
	s["status"] = "cleaning" if leave_mess else "empty"
	s["nick"] = ""
	s["remain"] = 0.0
	s["call"] = ""
	s["char"] = ""
	set_screen(num, "monitor_login")
	changed.emit(num)
	logged_out.emit(num)
	GuideManager.notify("logout:%d" % num)
	AudioDirector.set_crowd(in_use_count())


## 카운터 프로그램 "사용 종료" — 시간이 남은 손님이면 화가 나서 카운터로 온다.
func kick(num: int) -> void:
	var s: Dictionary = seats[num]
	if s["status"] != "in_use":
		return
	if float(s["remain"]) > 5.0 and String(s.get("char", "")) != "":
		kicked.emit(num, s.duplicate())
		logout(num, false)               # 쓰레기 치울 틈도 없이 일어난다
	else:
		logout(num)


## 사과하고 다시 켜 줌: 남은 시간 그대로, 요금은 이미 냈으니 다시 받지 않는다.
func restore(num: int, was: Dictionary) -> bool:
	if not is_free(num):
		return false
	login(num, String(was["nick"]), float(was["remain"]), int(was.get("screen", 0)), bool(was.get("member", true)), true, String(was.get("char", "")))
	seats[num]["start"] = was.get("start", clock)
	changed.emit(num)
	return true


## 간단 버전: 27번(점검중)에 손님을 앉힌다 — 수칙 1을 어김. 요금은 받지 않는다.
func sit_at_27(nick: String, character: String) -> void:
	var s: Dictionary = seats[27]
	s["status"] = "in_use"
	s["nick"] = nick
	s["member"] = false
	s["start"] = clock
	s["remain"] = 240.0
	s["char"] = character
	s["frozen"] = false
	set_screen(27, "monitor_login")
	changed.emit(27)


## …and the seat goes back to '점검중' as if nobody had been there.
func empty_27() -> void:
	seats[27] = _blank(27)
	seats[27]["status"] = "broken"
	set_screen(27, "monitor_off")
	changed.emit(27)


func mark_clean(num: int) -> void:
	if seats[num]["status"] == "cleaning":
		seats[num]["status"] = "empty"
		changed.emit(num)
	GuideManager.notify("cleaned:%d" % num)


## Prepaid time top-up from the program (+1h = 1,200원).
func add_time(num: int, minutes: float) -> bool:
	var s: Dictionary = seats[num]
	if s["status"] != "in_use":
		return false
	s["remain"] = float(s["remain"]) + minutes
	s["warned"] = float(s["remain"]) <= 10.0
	_charge(minutes)
	changed.emit(num)
	AudioDirector.play("ui_click")
	GuideManager.notify("topup:%d" % num)
	return true


## Move a running session to another free seat (remaining time carries over).
func move(from: int, to: int) -> bool:
	if not seats.has(from) or seats[from]["status"] != "in_use" or not is_free(to):
		return false
	var a: Dictionary = seats[from]
	var b: Dictionary = seats[to]
	for k in ["nick", "member", "start", "remain", "screen", "warned", "paid", "char"]:
		b[k] = a[k]
	b["status"] = "in_use"
	seats[from] = _blank(from)
	set_screen(from, "monitor_login")
	set_screen(to, SCREEN_GAMES[int(b["screen"]) - 1])
	changed.emit(from)
	changed.emit(to)
	moved.emit(from, to)
	AudioDirector.play("ui_click")
	GuideManager.notify("move:%d" % from)
	return true


## A frozen PC (request "컴퓨터가 멈췄어요") until its power button is held.
func freeze(num: int) -> void:
	seats[num]["frozen"] = true
	changed.emit(num)


func reboot(num: int) -> void:
	var s: Dictionary = seats[num]
	s["frozen"] = false
	set_screen(num, "monitor_off")
	AudioDirector.play("pc_power", _seat_pos(num))
	changed.emit(num)
	await get_tree().create_timer(2.0).timeout
	set_screen(num, "monitor_login")
	AudioDirector.play("pc_boot", _seat_pos(num))
	await get_tree().create_timer(1.5).timeout
	if s["status"] == "in_use":
		set_screen(num, SCREEN_GAMES[int(s["screen"]) - 1])
	GuideManager.notify("reboot:%d" % num)


func _charge(minutes: float) -> void:
	pc_revenue += int(round(minutes / 60.0 * PRICE_PER_HOUR / 100.0)) * 100


func fee_so_far(num: int) -> int:
	var s: Dictionary = seats[num]
	if s["status"] != "in_use":
		return 0
	return int(round((clock - float(s["start"])) / 60.0 * PRICE_PER_HOUR / 10.0)) * 10


func _seat_pos(num: int) -> Vector3:
	var n: Node3D = level.seats.get(num)
	return n.global_position if n else Vector3.ZERO


# ------------------------------------------------------------------ hall monitors
## Swap the screen of seat `num`'s monitor to another monitor model's screen.
func set_screen(num: int, model: String) -> void:
	if level == null or level.scene == null:
		return
	var mon: Node = level.scene.find_child("monitor_%02d" % num, true, false)
	var mi: MeshInstance3D = mon as MeshInstance3D
	if mi == null and mon:
		mi = mon.find_child("*", true, false) as MeshInstance3D
	var mesh := _screen_mesh(model)
	if mi and mesh:
		mi.mesh = mesh
		mi.set_meta("screen", model)


func screen_of(num: int) -> String:
	var mon: Node = level.scene.find_child("monitor_%02d" % num, true, false)
	return String(mon.get_meta("screen", "")) if mon else ""


func _screen_mesh(model: String) -> Mesh:
	if _screens.has(model):
		return _screens[model]
	var v := Models.visual(model)
	var mesh: Mesh = null
	if v:
		var mi: MeshInstance3D = v as MeshInstance3D
		if mi == null:
			mi = v.find_children("*", "MeshInstance3D", true, false).front() if not v.find_children("*", "MeshInstance3D", true, false).is_empty() else null
		if mi:
			mesh = mi.mesh
		v.free()
	_screens[model] = mesh
	return mesh
