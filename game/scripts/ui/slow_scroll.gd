class_name SlowScroll
extends ScrollContainer
## ScrollContainer with a fixed, gentler mouse-wheel step. Godot's default scrolls 1/8 of the
## visible page per notch — on the counter program's tall lists that jumped ~70 px at a time.

const STEP := 32.0      ## px per wheel notch


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	var f := mb.factor if mb.factor > 0.0 else 1.0
	match mb.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			scroll_vertical -= int(STEP * f)
		MOUSE_BUTTON_WHEEL_DOWN:
			scroll_vertical += int(STEP * f)
		MOUSE_BUTTON_WHEEL_LEFT:
			scroll_horizontal -= int(STEP * f)
		MOUSE_BUTTON_WHEEL_RIGHT:
			scroll_horizontal += int(STEP * f)
		_:
			return
	accept_event()
