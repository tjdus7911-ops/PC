class_name CounterPhone
extends Node
## The counter's desk phone. ring() rings until the player answers (E on the phone) or gives
## up after `timeout` seconds (부재중). A call is a list of [speaker, text] lines shown as dialogue;
## static=true plays only interference and breathing — nobody speaks.

signal answered(call_id: String)
signal missed(call_id: String)

var hud: HUD
var phone: Interactable
var ringing := ""
var _lines: Array = []
var _static := false
var _loop: AudioStreamPlayer3D
var _t := 0.0
var _timeout := 30.0
var log_lines: Array = []


func setup(h: HUD) -> void:
	hud = h
	phone = Interactable.by_target.get("desk_phone")
	if phone:
		phone.verb = "전화 받기"
		phone.used.connect(func(_id): answer())


func ring(call_id: String, lines: Array, is_static := false, timeout := 30.0) -> void:
	if phone == null:
		return
	ringing = call_id
	_lines = lines
	_static = is_static
	_timeout = timeout
	_t = 0.0
	_ring_loop()
	hud.toast("chat", "카운터", "전화가 울립니다.", 4.0)
	GuideManager.add_task(GuideTask.make("call_" + call_id, "전화 받기", [
		{"id": "answer", "text": "카운터 전화를 받으세요.", "target": "desk_phone", "complete_on": "answer:" + call_id},
	], "work"), false)


func _ring_loop() -> void:
	while ringing != "":
		AudioDirector.play("phone_ring", phone.global_position, 0.0)
		await get_tree().create_timer(3.0).timeout


func answer() -> void:
	if ringing == "":
		return
	var id := ringing
	ringing = ""
	log_lines.append("answered:" + id)
	GuideManager.notify("answer:" + id)
	AudioDirector.play("pickup", phone.global_position)
	if _static:
		_loop = AudioDirector.add_loop("phone_static", phone, phone.global_position, 3.0)
		AudioDirector.play("breath_close", phone.global_position + Vector3.UP * 0.4, -2.0)
		hud.show_dialogue("수화기", "(지직거리는 소리… 그 너머로 누군가 숨을 쉰다.)", ["…여보세요?"])
		await hud.dialogue_choice
		hud.show_dialogue("수화기", "(뚝.)", ["(내려놓는다)"])
		await hud.dialogue_choice
		if is_instance_valid(_loop):
			_loop.queue_free()
	else:
		for l in _lines:
			hud.show_dialogue(l[0], l[1], [l[2] if l.size() > 2 else "(계속)"])
			await hud.dialogue_choice
	answered.emit(id)


func _process(delta: float) -> void:
	if ringing == "":
		return
	_t += delta
	if _t > _timeout:
		var id := ringing
		ringing = ""
		log_lines.append("missed:" + id)
		GuideManager.remove_task("call_" + id)
		hud.toast("chat", "카운터", "부재중 전화 1통")
		missed.emit(id)
