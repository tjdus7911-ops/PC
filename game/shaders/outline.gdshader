// Thin ivory inverted-hull outline used for focused / guided objects (material_overlay).
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

uniform vec4 outline_color : source_color = vec4(0.95, 0.92, 0.82, 0.85);
uniform float width = 0.006; // metres

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
	ALPHA = outline_color.a;
}
