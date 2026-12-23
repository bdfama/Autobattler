shader_type canvas_item;
// Watercolor sky of the main menu: baked washes (art/backgrounds/menu_wash_*.png), tinted here
// so the mood can change, each drifting at its own speed.

uniform sampler2D washes : filter_linear, repeat_disable; // R far, G middle, B near.
uniform sampler2D shapes : filter_linear, repeat_disable; // R foreground wash, G and B far islands that bob apart.
uniform sampler2D paper : filter_linear, repeat_enable; // Tiling grain.
uniform vec3 sky_top;
uniform vec3 sky_low;
uniform vec3 far_wash;
uniform vec3 middle_wash;
uniform vec3 near_wash;
uniform vec3 front_wash;
uniform float time = 0.0;
uniform vec2 pointer = vec2(0.0); // -1..1, shifts the near layers most.

// The washes keep a margin around the screen, so drifting never shows their border.
vec2 place(vec2 uv, float depth, float phase) {
	vec2 drift = vec2(sin(time * 0.05 + phase), cos(time * 0.037 + phase * 1.7)) * 0.016;
	return uv * 0.92 + 0.04 + drift - pointer * 0.008 * depth;
}

void fragment() {
	vec3 grain = texture(paper, UV * vec2(5.0, 2.8125)).rgb;
	float bleed = (grain.g - 0.5) * 0.12;
	vec3 color = mix(sky_top, sky_low, smoothstep(0.0, 0.85, UV.y + bleed));
	color = mix(color, far_wash, texture(washes, place(UV, 0.4, 0.0)).r * 0.85);
	vec3 haze = mix(far_wash, middle_wash, 0.6) * 0.8;
	vec2 bob = vec2(sin(time * 0.21), sin(time * 0.52)) * vec2(0.004, 0.009);
	color = mix(color, haze, texture(shapes, place(UV, 0.7, 4.0) + bob).g * 0.7);
	color = mix(color, middle_wash, texture(washes, place(UV, 0.9, 2.0)).g * 0.8);
	bob = vec2(sin(time * 0.17 + 1.0), sin(time * 0.43 + 2.5)) * vec2(0.005, 0.011);
	color = mix(color, haze * 0.85, texture(shapes, place(UV, 1.0, 1.0) + bob).b * 0.7);
	color = mix(color, near_wash, texture(washes, place(UV, 1.3, 5.0)).b * 0.95);
	color = mix(color, front_wash, texture(shapes, place(UV, 2.0, 3.0)).r * 0.95);
	float bloom = texture(paper, UV * vec2(1.0, 0.5625) + vec2(time * 0.002, 0.0)).b - 0.5;
	color = mix(color, vec3(1.0), clamp(bloom * 0.22, 0.0, 0.10));
	color *= 1.0 + bloom * 0.22 + (grain.r - 0.5) * 0.10 + (grain.g - 0.5) * 0.07;
	vec2 away = UV - 0.5;
	color *= 0.93 - dot(away, away) * 0.3; // A little darker, for the white text.
	COLOR = vec4(color, 1.0);
}
