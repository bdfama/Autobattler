shader_type canvas_item;
render_mode blend_add;
// Additive glow halo around a sprite: blurred alpha tinted with glow_color, plus a hot core.

uniform vec4 glow_color : source_color = vec4(1.0, 0.55, 0.15, 1.0);
uniform float intensity = 1.4;
uniform float radius = 3.0;
uniform float flicker = 0.15;

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * radius;
	float halo = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			halo += texture(TEXTURE, UV + vec2(float(x), float(y)) * px).a;
		}
	}
	halo /= 25.0;
	vec4 base = texture(TEXTURE, UV);
	float wobble = 1.0 + flicker * sin(TIME * 23.0 + UV.x * 9.0);
	vec3 core = base.rgb * base.a * 0.6;
	COLOR = vec4((glow_color.rgb * halo * intensity * wobble) + core, 1.0) * COLOR.a;
}
