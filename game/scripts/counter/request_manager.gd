class_name RequestManager
extends Node
## Customer requests that arrive as chat messages in the counter program (or, for 좌석 정리,
## automatically when a customer logs out). Each request owns a GuideTask whose steps finish on
## real gameplay triggers, and a chat thread the player answers from the program.
##
##   mouse / keyboard / headset : 답장 → 여분 장비 집기 → 좌석 장비에 사용(교체) → 고장 장비 수거함
##   reboot                     : 답장 → 좌석 본체 전원 버튼 (멈춘 PC 재부팅)
##   topup                      : 답장 → 관리 프로그램에서 시간 추가
##   move                       : 답장 → 관리 프로그램에서 좌석 이동
##   toilet_paper               : 답장 → 창고 → 점보롤 휴지 → 화장실 휴지걸이
##   clean (자동)               : 쟁반 → 좌석 쓰레기·그릇 담기 → 쓰레기통 → (그릇) 싱크대 → 행주 → 책상 닦기

signal request_added(req: Dictionary)
signal request_done(req: Dictionary)
signal chat_changed(seat: int)

const PATIENCE := 75.0          ## seconds before an unanswered customer pings again

const TYPES := {
	"mouse": {"title": "%02d번 좌석 · 마우스 교체",
		"msg": "알바님 마우스가 자꾸 끊겨요. 바꿔주실 수 있어요?",
		"replies": ["네, 바로 바꿔 드릴게요.", "잠시만 기다려 주세요."], "dev": "mouse"},
	"keyboard": {"title": "%02d번 좌석 · 키보드 교체",
		"msg": "키보드 스페이스바가 안 눌려요ㅠ",
		"replies": ["네, 새 키보드 가져다드릴게요.", "잠시만 기다려 주세요."], "dev": "keyboard"},
	"headset": {"title": "%02d번 좌석 · 헤드셋 교체",
		"msg": "헤드셋 한쪽에서 소리가 안 나와요.",
		"replies": ["네, 바꿔 드릴게요.", "잠시만 기다려 주세요."], "dev": "headset"},
	"reboot": {"title": "%02d번 좌석 · PC 재부팅",
		"msg": "컴퓨터가 멈췄어요. 아무것도 안 눌려요.",
		"replies": ["확인하러 갈게요.", "잠시만 기다려 주세요."]},
	"topup": {"title": "%02d번 좌석 · 시간 충전",
		"msg": "1시간만 충전해 주세요. 나갈 때 계산할게요.",
		"replies": ["네, 1시간 충전해 드릴게요.", "잠시만요."]},
	"move": {"title": "%02d번 좌석 · 좌석 이동",
		"msg": "옆자리가 너무 시끄러워서요… 자리 좀 옮겨 주실 수 있어요?",
		"replies": ["네, 빈자리로 옮겨 드릴게요.", "잠시만요."]},
	"toilet_paper": {"title": "화장실 휴지 보충",
		"msg": "화장실에 휴지가 하나도 없어요.",
		"replies": ["죄송합니다, 바로 채울게요.", "잠시만 기다려 주세요."]},
	"clean": {"title": "%02d번 좌석 정리"},
}
const PINGS := ["알바님…?", "저기요 답장 좀 해주세요.", "아직이에요?"]
const THANKS := ["감사합니다!", "오 됐다. 감사해요.", "ㄳㄳ", "빠르시네요 ㅎㅎ"]

var seats: SeatSystem
var service: Node                       ## ServiceSystem (creates device spots / guide targets)
var hud: HUD
var requests: Array = []                ## open + done
var chats: Dictionary = {}              ## seat → [{from: "customer"/"staff"/"system", text, time}]
var unread: Dictionary = {}             ## seat → count
var late := 0
var done_count := 0
var _next := 1


func create(type: String, seat: int, select := false) -> Dictionary:
	var info: Dictionary = TYPES[type]
	var r := {"id": "req_%d" % _next, "type": type, "seat": seat, "status": "unread", "age": 0.0,
		"pinged": 0, "replies": info.get("replies", []), "dev": info.get("dev", "")}
	_next += 1
	var title: String = info["title"] % seat if "%02d" in info["title"] else info["title"]
	r["title"] = title
	if type == "clean":
		r["status"] = "accepted"
	if service:
		service.prepare_request(r)
	var task := GuideTask.make(r["id"], title, steps_for(r), "request")
	r["task"] = task
	task.finished.connect(func(_t): _on_task_done(r), CONNECT_ONE_SHOT)
	requests.append(r)
	GuideManager.add_task(task, select)
	if type == "reboot":
		seats.freeze(seat)
	if info.has("msg"):
		post(seat, "customer", info["msg"])
	request_added.emit(r)
	return r


func steps_for(r: Dictionary) -> Array:
	var seat: int = r["seat"]
	var sid := "seat_%02d" % seat
	var s: Array = []
	if r["type"] != "clean":
		s.append({"id": "reply", "text": "관리 PC에서 %s 메시지에 답장하세요." % _who(seat), "target": "counter_pc",
			"complete_on": "reply:" + r["id"]})
	if r["type"] == "clean" and GameState.simple:
		# 간단 버전: 쟁반 → 행주를 쟁반에 → 책상에서 E 한 번(담고 닦기) → 쓰레기통에서 한 번에 비움
		return s + [{"id": "tray", "text": "쟁반을 챙기세요.", "target": "tray", "complete_on": "pickup:serving_tray"},
			{"id": "rag", "text": "쟁반을 든 채 행주를 쟁반에 올리세요. (E)", "target": "rag", "complete_on": "pickup:cleaning_rag"},
			{"id": "wipe", "text": "%02d번 좌석에서 쓰레기를 담고 책상을 닦으세요. (E)" % seat, "target": sid, "kind": "destination",
				"complete_on": "cleaned:%d" % seat},
			{"id": "dump", "text": "쓰레기통에 비우세요.", "target": "trash_counter", "complete_on": "dump:%d" % seat}]
	match r["type"]:
		"mouse", "keyboard", "headset":
			var dev: String = r["dev"]
			var name: String = DeviceSpot.LABELS[dev]
			s += [{"id": "spare", "text": "카운터 아래 선반에서 여분 %s를 꺼내세요." % name, "target": "spare_" + dev,
					"complete_on": "pickup:spare_" + dev},
				{"id": "swap", "text": "%02d번 좌석의 %s를 교체하세요." % [seat, name], "target": "dev_%s_%02d" % [dev, seat],
					"complete_on": "swap:%s:%d" % [dev, seat]},
				{"id": "bin", "text": "고장 난 %s를 카운터 수거함에 넣으세요." % name, "target": "broken_box",
					"complete_on": "bin:" + dev}]
		"reboot":
			s += [{"id": "power", "text": "%02d번 좌석 책상 아래 본체의 전원 버튼을 누르세요. (E)" % seat, "target": "pc_%02d" % seat,
				"complete_on": "reboot:%d" % seat}]
		"topup":
			s += [{"id": "topup", "text": "관리 프로그램에서 %02d번 좌석에 1시간을 추가하세요." % seat, "target": "counter_pc",
				"complete_on": "topup:%d" % seat}]
		"move":
			s += [{"id": "move", "text": "관리 프로그램에서 %02d번 손님을 빈자리로 옮기세요." % seat, "target": "counter_pc",
				"complete_on": "move:%d" % seat}]
		"toilet_paper":
			s += [{"id": "storage", "text": "창고로 가세요.", "target": "storage", "kind": "destination", "complete_on": "zone:storage"},
				{"id": "roll", "text": "선반에서 점보롤 휴지를 집으세요.", "target": "toilet_roll", "complete_on": "pickup:toilet_roll"},
				{"id": "refill", "text": "화장실 휴지걸이에 휴지를 채우세요.", "target": "toilet_paper", "complete_on": "refill:toilet"}]
		"clean":
			s += [{"id": "tray", "text": "쟁반을 챙기세요.", "target": "tray", "complete_on": "pickup:serving_tray"},
				{"id": "collect", "text": "%02d번 좌석의 쓰레기와 그릇을 쟁반에 담으세요." % seat, "target": sid, "kind": "destination",
					"complete_on": "collect:%d" % seat},
				{"id": "dump", "text": "쓰레기통에 쓰레기를 버리세요.", "target": "trash_counter", "complete_on": "dump:%d" % seat}]
			if r.get("dishes", 0) > 0:
				s.append({"id": "wash", "text": "다 먹은 그릇은 싱크대에 넣으세요.", "target": "sink", "complete_on": "wash:%d" % seat})
			s += [{"id": "rag", "text": "카운터에서 행주를 집으세요.", "target": "rag", "complete_on": "pickup:cleaning_rag"},
				{"id": "wipe", "text": "%02d번 좌석 책상을 닦으세요." % seat, "target": sid, "kind": "destination",
					"complete_on": "cleaned:%d" % seat}]
	return s


func _who(seat: int) -> String:
	return "%02d번 좌석" % seat


# ------------------------------------------------------------------ chat
func post(seat: int, from: String, text: String) -> void:
	chats.get_or_add(seat, []).append({"from": from, "text": text, "time": seats.clock_text() if seats else ""})
	if from == "customer":
		unread[seat] = int(unread.get(seat, 0)) + 1
		if hud:
			hud.toast("chat", "고객 채팅 · %02d번 좌석" % seat, text)
	chat_changed.emit(seat)


func mark_read(seat: int) -> void:
	unread.erase(seat)
	chat_changed.emit(seat)


func unread_total() -> int:
	var n := 0
	for k in unread:
		n += int(unread[k])
	return n


## Requests on this seat waiting for an answer.
func pending_for(seat: int) -> Array:
	return requests.filter(func(r): return r["seat"] == seat and r["status"] == "unread")


## Answer request `req` with reply option `i` from the program.
func reply(req: Dictionary, i := 0) -> void:
	if req["status"] != "unread":
		return
	var options: Array = req["replies"]
	post(req["seat"], "staff", options[clampi(i, 0, options.size() - 1)])
	req["status"] = "accepted"
	mark_read(req["seat"])
	AudioDirector.play("ui_click")
	GuideManager.notify("reply:" + String(req["id"]))
	GuideManager.select_task(req["id"])


func open_requests() -> Array:
	return requests.filter(func(r): return r["status"] != "done")


func find(type: String, seat: int) -> Dictionary:
	for r in requests:
		if r["type"] == type and r["seat"] == seat and r["status"] != "done":
			return r
	return {}


func _process(delta: float) -> void:
	for r in requests:
		if r["status"] == "done":
			continue
		r["age"] = float(r["age"]) + delta
		if r["status"] == "unread" and r["age"] > PATIENCE * (int(r["pinged"]) + 1) and int(r["pinged"]) < PINGS.size():
			post(r["seat"], "customer", PINGS[int(r["pinged"])])
			r["pinged"] = int(r["pinged"]) + 1
			if int(r["pinged"]) == 1:
				late += 1


func _on_task_done(r: Dictionary) -> void:
	r["status"] = "done"
	done_count += 1
	if r["type"] != "clean" and r["type"] != "toilet_paper" and seats and seats.seats.get(r["seat"], {}).get("status", "") == "in_use":
		post(r["seat"], "customer", THANKS[done_count % THANKS.size()])
	request_done.emit(r)
