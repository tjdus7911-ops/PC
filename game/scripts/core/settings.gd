extends Node
## Global settings (autoload "Settings"): guide display mode, accessibility, controls.
## Persisted to user://settings.cfg. Also registers the input map at startup.

signal changed(key: String, value)

enum GuideMode { ALWAYS, WHEN_NEEDED, OFF }

const PATH := "user://settings.cfg"

var guide_mode: int = GuideMode.WHEN_NEEDED
## Seconds without progress before the pointer appears in WHEN_NEEDED mode.
var guide_idle_seconds: float = 20.0
## Photosensitivity: dampens flicker / flash effects game-wide.
var reduce_flashing: bool = false
var mouse_sensitivity: float = 0.0022
var head_bob: bool = true
var subtitle_language: String = "ko"

const INPUTS := {
	"move_forward": [KEY_W], "move_back": [KEY_S], "move_left": [KEY_A], "move_right": [KEY_D],
	"run": [KEY_SHIFT], "crouch": [KEY_CTRL], "interact": [KEY_E], "flashlight": [KEY_F],
	"notebook": [KEY_TAB], "pause": [KEY_ESCAPE],
}


func _ready() -> void:
	_register_inputs()
	load_settings()


func _register_inputs() -> void:
	for action in INPUTS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in INPUTS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for pair in [["pick_up", MOUSE_BUTTON_LEFT], ["put_down", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
			var mb := InputEventMouseButton.new()
			mb.button_index = pair[1]
			InputMap.action_add_event(pair[0], mb)


func set_value(key: String, value) -> void:
	set(key, value)
	changed.emit(key, value)
	save_settings()


func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in ["guide_mode", "guide_idle_seconds", "reduce_flashing", "mouse_sensitivity", "head_bob", "subtitle_language"]:
		cf.set_value("game", k, get(k))
	cf.save(PATH)


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for k in cf.get_section_keys("game"):
		set(k, cf.get_value("game", k))


## Flicker/flash scaler used by lights and post effects.
func flash_scale() -> float:
	return 0.25 if reduce_flashing else 1.0
