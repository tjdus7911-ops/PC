class_name GuidePointer
extends Control
## Draws the world pointer for the selected guide step.
## On screen  : small ivory down-arrow above objects, diamond + remaining distance for destinations.
## Off screen : small chevron on the screen edge pointing toward the target.
## Chase mode : chevron/diamond only, no label or distance.
## Fades in/out (no blinking).

const IVORY := Color(0.95, 0.92, 0.82)
const SHADOW := Color(0, 0, 0, 0.55)
const EDGE_MARGIN := 46.0
const NEAR_LABEL_DIST := 2.4   ## within this range show the object name under the pointer

var camera: Camera3D
var alpha := 0.0
var font: Font
## last computed state, exposed for tests
var state := {"visible": false, "onscreen": false, "screen": Vector2.ZERO, "edge_angle": 0.0, "distance": 0.0}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = get_theme_default_font()


func _process(delta: float) -> void:
	var d := GuideManager.get_display()
	var want: bool = d["pointer"] and d["world"] != Vector3.INF and camera != null
	alpha = move_toward(alpha, 1.0 if want else 0.0, delta * 3.0)
	state["visible"] = want
	if want:
		_compute(d)
	queue_redraw()


func _compute(d: Dictionary) -> void:
	var w: Vector3 = d["world"]
	var vp := get_viewport_rect().size
	var cam_pos := camera.global_position
	state["distance"] = Vector2(cam_pos.x, cam_pos.z).distance_to(Vector2(w.x, w.z))
	var behind := camera.is_position_behind(w)
	var sp := camera.unproject_position(w)
	var inner := Rect2(Vector2.ONE * EDGE_MARGIN, vp - Vector2.ONE * EDGE_MARGIN * 2)
	if not behind and inner.has_point(sp):
		state["onscreen"] = true
		state["screen"] = sp
		return
	state["onscreen"] = false
	var c := vp * 0.5
	var dir := sp - c
	if behind:
		dir = -dir
		if dir.length() < 1.0:
			dir = Vector2(0, 1)
	var half := c - Vector2.ONE * EDGE_MARGIN
	var k := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	state["screen"] = c + dir * k
	state["edge_angle"] = dir.angle()


func _draw() -> void:
	if alpha <= 0.01 or camera == null:
		return
	var d := GuideManager.get_display()
	var col := Color(IVORY, 0.9 * alpha)
	var sh := Color(SHADOW, SHADOW.a * alpha)
	var p: Vector2 = state["screen"]
	if not state["onscreen"]:
		_chevron(p, state["edge_angle"], col, sh)
		return
	if d["kind"] == "destination" or d["minimal"]:
		_diamond(p, 7.0, col, sh)
		if not d["minimal"]:
			var txt := "%dm" % roundi(state["distance"])
			_text(p + Vector2(0, 22), txt, 14, col, sh)
	else:
		_arrow(p, col, sh)
		if not d["minimal"] and state["distance"] <= NEAR_LABEL_DIST:
			pass  # name + key are shown by the interaction prompt when in range


func _arrow(p: Vector2, col: Color, sh: Color) -> void:
	# small down arrow whose tip sits just above the target
	var pts := PackedVector2Array([p + Vector2(-5, -22), p + Vector2(5, -22), p + Vector2(5, -12),
		p + Vector2(10, -12), p + Vector2(0, -2), p + Vector2(-10, -12), p + Vector2(-5, -12)])
	var off := PackedVector2Array()
	for q in pts:
		off.append(q + Vector2(1.5, 1.5))
	draw_colored_polygon(off, sh)
	draw_colored_polygon(pts, col)


func _diamond(p: Vector2, r: float, col: Color, sh: Color) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	var off := PackedVector2Array()
	for q in pts:
		off.append(q + Vector2(1.5, 1.5))
	draw_colored_polygon(off, sh)
	draw_colored_polygon(pts, col)


func _chevron(p: Vector2, ang: float, col: Color, sh: Color) -> void:
	var xf := Transform2D(ang, p)
	var pts := PackedVector2Array([Vector2(-6, -9), Vector2(4, 0), Vector2(-6, 9), Vector2(-3, 0)])
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for q in pts:
		a.append(xf * q)
		b.append(xf * q + Vector2(1.5, 1.5))
	draw_colored_polygon(b, sh)
	draw_colored_polygon(a, col)


func _text(center: Vector2, s: String, size: int, col: Color, sh: Color) -> void:
	if font == null:
		return
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := center - Vector2(w * 0.5, -size * 0.35)
	draw_string(font, pos + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, sh)
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
