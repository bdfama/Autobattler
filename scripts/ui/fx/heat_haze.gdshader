shader_type canvas_item;
// Heat distortion: wobbles what is behind this rect, strongest in the middle.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 1.0;

void fragment() {
	float falloff = clamp(1.0 - length(UV - vec2(0.5)) * 2.0, 0.0, 1.0);
	vec2 wave = vec2(sin(UV.y * 38.0 + TIME * 19.0), cos(UV.x * 34.0 + TIME * 23.0));
	vec2 offset = wave * falloff * strength * SCREEN_PIXEL_SIZE * 5.0;
	COLOR = texture(screen_texture, SCREEN_UV + offset);
	COLOR.a = falloff > 0.0 ? 1.0 : 0.0;
}
