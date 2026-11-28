shader_type canvas_item;
// Sprite hit flash + HDR tint (golden awakening glow, enrage red, armor steel).

uniform float flash = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_glow = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.8, 0.2, 1.0);

void fragment() {
	vec4 c = COLOR;
	c.rgb *= tint.rgb;
	if (outline_glow > 0.0 && c.a < 0.5) {
		float a = 0.0;
		vec2 px = TEXTURE_PIXEL_SIZE;
		a += texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
		a += texture(TEXTURE, UV - vec2(px.x, 0.0)).a;
		a += texture(TEXTURE, UV + vec2(0.0, px.y)).a;
		a += texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		if (a > 0.0) {
			c = vec4(glow_color.rgb * (1.5 + outline_glow), min(1.0, a) * outline_glow);
		}
	}
	c.rgb = mix(c.rgb, flash_color.rgb, flash * c.a);
	COLOR = c;
}
