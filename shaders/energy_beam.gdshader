shader_type canvas_item;
render_mode blend_add;
// Horizontal energy beam (UV.x along the beam). HDR output feeds the 2D glow.

uniform vec4 beam_color : source_color = vec4(1.0, 0.75, 0.2, 1.0);
uniform float intensity = 1.5;
uniform float scroll = 6.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float y = abs(UV.y - 0.5) * 2.0;
	float wob = noise(vec2(UV.x * 8.0 - TIME * scroll, TIME * 3.0)) * 0.25;
	float core = 1.0 - smoothstep(0.0, 0.3 + wob * 0.3, y);
	float glow = 1.0 - smoothstep(0.15, 1.0, y + wob * 0.2);
	float streak = noise(vec2(UV.x * 30.0 - TIME * scroll * 4.0, UV.y * 6.0));
	vec3 col = beam_color.rgb * glow * (0.55 + 0.7 * streak) + vec3(1.0) * core * 1.2;
	float tip = smoothstep(1.0, 0.94, UV.x) * smoothstep(0.0, 0.03, UV.x);
	COLOR = vec4(col * intensity * tip, clamp(glow + core, 0.0, 1.0) * tip);
}
