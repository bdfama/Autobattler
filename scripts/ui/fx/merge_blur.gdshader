shader_type canvas_item;
render_mode blend_premul_alpha;
// Soft 13-tap blur and darkening of a transparent viewport (its colors are premultiplied).

uniform float radius = 1.1; // In texels of the viewport.
uniform float darken = 0.05;

void fragment() {
	vec2 r = TEXTURE_PIXEL_SIZE * radius;
	vec4 sum = texture(TEXTURE, UV) * 4.0;
	sum += (texture(TEXTURE, UV + vec2(r.x, 0.0)) + texture(TEXTURE, UV - vec2(r.x, 0.0))
			+ texture(TEXTURE, UV + vec2(0.0, r.y)) + texture(TEXTURE, UV - vec2(0.0, r.y))) * 2.0;
	sum += texture(TEXTURE, UV + r) + texture(TEXTURE, UV - r)
			+ texture(TEXTURE, UV + vec2(r.x, -r.y)) + texture(TEXTURE, UV + vec2(-r.x, r.y));
	sum += (texture(TEXTURE, UV + vec2(2.0 * r.x, 0.0)) + texture(TEXTURE, UV - vec2(2.0 * r.x, 0.0))
			+ texture(TEXTURE, UV + vec2(0.0, 2.0 * r.y)) + texture(TEXTURE, UV - vec2(0.0, 2.0 * r.y))) * 0.5;
	sum /= 18.0;
	COLOR = vec4(sum.rgb * (1.0 - darken), sum.a);
}
