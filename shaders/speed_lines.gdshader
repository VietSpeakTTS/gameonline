shader_type canvas_item;
// Radial anime speed lines, procedural.

uniform float intensity = 0.0;
uniform vec2 center = vec2(0.5);
uniform vec4 line_color : source_color = vec4(1.0, 0.95, 0.8, 1.0);

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec2 d = UV - center;
	d.x *= 1.7778;
	float ang = atan(d.y, d.x);
	float r = length(d);
	float cells = 160.0;
	float a01 = (ang + 3.14159) / 6.28318 * cells;
	float seg = floor(a01);
	float f = fract(a01);
	float t = floor(TIME * 20.0);
	float on = step(0.5, hash(seg * 13.7 + t));
	float thin = smoothstep(0.0, 0.15, f) * smoothstep(0.55, 0.35, f);
	float mask = smoothstep(0.28, 0.9, r + hash(seg + t) * 0.25);
	COLOR = vec4(line_color.rgb, on * thin * mask * intensity * line_color.a);
}
