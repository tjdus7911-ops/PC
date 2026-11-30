// Ivory outline for the object you can interact with (drawn by a hull copy, see OutlineHull).
// Opaque: writes depth like any solid, so it is hidden by walls and by the object itself
// (no transparent-pass sorting, no fill through glass / water tanks).
// The hull is pushed out along *smoothed* normals by a screen-space width (~2 px) that is
// clamped in metres, so it never balloons up close and never vanishes far away.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, skip_vertex_transform, depth_draw_opaque;

uniform vec4 outline_color : source_color = vec4(0.95, 0.92, 0.82, 1.0);
uniform float px_width = 2.5;
uniform float min_width = 0.002;    // metres
uniform float max_width = 0.010;    // metres

void vertex() {
	vec3 vpos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 vn = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float dist = max(-vpos.z, 0.05);
	float m_per_px = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float w = clamp(px_width * m_per_px, min_width, max_width);
	VERTEX = vpos + vn * w;
	NORMAL = vn;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
