shader_type canvas_item;
void fragment() {
	float gradient = 1.0 - smoothstep(0.18, 0.62, UV.x);
	float edge = smoothstep(0.26, 0.54, abs(UV.y - 0.48));
	COLOR = vec4(0.024, 0.067, 0.075, clamp(gradient * 0.96 + edge * 0.45, 0.0, 1.0));
}
