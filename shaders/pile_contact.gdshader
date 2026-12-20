shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float distance_squared = dot(centered, centered);
	ALBEDO = vec3(.008, .012, .013);
	ALPHA = (1.0 - smoothstep(.025, .94, distance_squared)) * .42;
}
