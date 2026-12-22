shader_type canvas_item;
// Turns a picture into a white-hot silhouette as `heat` goes to 1.

uniform float heat : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.97, 0.9), heat);
}
