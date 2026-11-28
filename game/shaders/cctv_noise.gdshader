shader_type canvas_item;
// Old CCTV look: greyscale, scanlines, rolling band, grain. `amount` = how much interference.
uniform float amount : hint_range(0.0, 1.0) = 0.12;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float g = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	g = pow(g, 0.6) * 2.2;          // low-light gain: old night-mode cameras see more than eyes do
	float grain = hash(UV * vec2(640.0, 360.0) + TIME * 37.0) - 0.5;
	float scan = 0.92 + 0.08 * sin(UV.y * 540.0);
	float band = smoothstep(0.0, 0.06, abs(fract(UV.y + TIME * 0.07) - 0.5) - 0.44);
	g = g * scan + grain * (0.08 + amount * 0.6);
	g = mix(g, g + 0.25 * (1.0 - band), amount);
	COLOR = vec4(vec3(g) * vec3(0.86, 0.95, 0.88), 1.0);
}
