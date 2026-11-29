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
## Graphics: 0 낮음 · 1 보통 · 2 높음 (see apply_graphics / Level.apply_graphics)
var graphics_quality: int = 2
var fullscreen: bool = false
var vsync: bool = true
var max_fps: int = 0                  ## 0 = unlimited (vsync still caps)

const QUALITY := {
	0: {"scale": 0.75, "msaa": Viewport.MSAA_DISABLED, "shadow_lights": 0, "atlas": 1024, "ssao": false, "glow": false},
	1: {"scale": 1.0, "msaa": Viewport.MSAA_DISABLED, "shadow_lights": 4, "atlas": 2048, "ssao": true, "glow": true},
	2: {"scale": 1.0, "msaa": Viewport.MSAA_2X, "shadow_lights": 99, "atlas": 2048, "ssao": true, "glow": true},
}

const INPUTS := {
	"move_forward": [KEY_W], "move_back": [KEY_S], "move_left": [KEY_A], "move_right": [KEY_D],
	"run": [KEY_SHIFT], "crouch": [KEY_CTRL], "interact": [KEY_E], "flashlight": [KEY_F],
	"notebook": [KEY_TAB], "pause": [KEY_ESCAPE],
}


func _ready() -> void:
	_register_inputs()
	load_settings()
	apply_display()
	apply_graphics()
	changed.connect(func(k, _v):
		if k in ["fullscreen", "vsync", "max_fps"]:
			apply_display()
		elif k == "graphics_quality":
			apply_graphics())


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
	for k in ["guide_mode", "guide_idle_seconds", "reduce_flashing", "mouse_sensitivity", "head_bob", "subtitle_language",
			"graphics_quality", "fullscreen", "vsync", "max_fps"]:
		cf.set_value("game", k, get(k))
	cf.save(PATH)


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for k in cf.get_section_keys("game"):
		set(k, cf.get_value("game", k))


func quality() -> Dictionary:
	return QUALITY[clampi(graphics_quality, 0, 2)]


func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = max_fps


## Viewport side of the preset (render scale, MSAA, shadow atlas). The level applies the rest
## (which lights cast shadows, SSAO, glow) through Level.apply_graphics.
func apply_graphics() -> void:
	var q := quality()
	var vp := get_tree().root
	# render scale only with FSR (Forward+); the Compatibility fallback renders at full size
	vp.scaling_3d_scale = 1.0 if _is_compatibility() else q["scale"]
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q["scale"] < 1.0 and not _is_compatibility() \
		else Viewport.SCALING_3D_MODE_BILINEAR
	vp.msaa_3d = q["msaa"]
	vp.positional_shadow_atlas_size = q["atlas"]


func _is_compatibility() -> bool:
	if OS.has_method("get_current_rendering_driver_name"):
		return String(OS.call("get_current_rendering_driver_name")).begins_with("opengl")
	return true


## Flicker/flash scaler used by lights and post effects.
func flash_scale() -> float:
	return 0.25 if reduce_flashing else 1.0
