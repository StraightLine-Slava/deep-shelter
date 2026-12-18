shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

float random_height(float x) {
	return fract(sin(x * 52.73) * 271.15);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.4, 0.8 - UV.y);
	float sun = length(p - vec2(0.14, 0.117));
	vec3 sky = mix(vec3(1.0, 0.61, 0.28), vec3(0.12, 0.46, 0.65), smoothstep(0.0, 0.4, p.y));
	sky += vec3(1.0, 0.72, 0.33) * (0.34 * exp(-sun * 6.0) + 2.0 * (1.0 - smoothstep(0.037, 0.039, sun)));
	float ridge = 0.02 + 0.038 * sin(15.0 * p.x + 2.0) + 0.012 * sin(61.0 * p.x);
	if (p.y < ridge) {
		sky = vec3(0.43, 0.39, 0.39);
	}
	float hill = -0.046 + 0.025 * sin(12.0 * p.x - 0.6) + 0.018 * cos(24.0 * p.x);
	if (p.y < hill) {
		sky = vec3(0.16, 0.24, 0.25);
	}
	float tree = p.x * 62.0;
	float pine = (0.024 + 0.051 * random_height(floor(tree))) * (1.0 - abs(fract(tree) * 2.0 - 1.0));
	if (p.y < -0.085 + 0.018 * cos(p.x * 25.0) + pine) {
		sky = vec3(0.047, 0.115, 0.095);
	}
	ALBEDO = sky;
}
