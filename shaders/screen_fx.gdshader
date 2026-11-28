shader_type canvas_item;
// Full-screen post effect: expanding shockwave distortion, chromatic aberration, heat haze.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 wave_center = vec2(0.5);
uniform float wave_radius = -1.0;
uniform float wave_strength = 0.03;
uniform float wave_width = 0.07;
uniform float aberration = 0.0;
uniform float heat = 0.0;
uniform vec4 heat_rect = vec4(0.0, 0.0, 0.0, 0.0);
uniform float aspect = 1.7778;

void fragment() {
	vec2 uv = SCREEN_UV;
	if (wave_radius > 0.0) {
		vec2 d = uv - wave_center;
		d.x *= aspect;
		float dist = length(d);
		float band = 1.0 - smoothstep(0.0, wave_width, abs(dist - wave_radius));
		vec2 n = d / max(dist, 0.0001);
		uv -= vec2(n.x / aspect, n.y) * band * wave_strength;
	}
	if (heat > 0.0 && uv.x > heat_rect.x && uv.x < heat_rect.z && uv.y > heat_rect.y && uv.y < heat_rect.w) {
		uv.x += sin(uv.y * 90.0 + TIME * 14.0) * 0.0025 * heat;
		uv.y += cos(uv.x * 70.0 + TIME * 11.0) * 0.0015 * heat;
	}
	vec3 col;
	if (aberration > 0.0) {
		vec2 off = (uv - 0.5) * aberration;
		col.r = texture(screen_tex, uv + off).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - off).b;
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	COLOR = vec4(col, 1.0);
}
