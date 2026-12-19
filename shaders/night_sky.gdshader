shader_type sky;

void sky() {
	vec3 d = normalize(EYEDIR);
	float height = smoothstep(-0.05, 0.58, d.y);
	vec3 sky = mix(vec3(0.19, 0.34, 0.39), vec3(0.016, 0.04, 0.095), height);
	float dist = distance(d, normalize(vec3(0.285, 0.305, -1.0)));
	vec2 stars = d.xy * 175.0;
	float chance = fract(sin(dot(floor(stars), vec2(16.163, 21.017))) * 18473.46);
	sky += step(0.984, chance) * (1.0 - smoothstep(0.04, 0.2, length(fract(stars)-0.5))) * height;
	sky += vec3(0.32, 0.42, 0.44) * exp(-dist * 13.0);
	COLOR = mix(sky, vec3(1.0, 0.93, 0.74), 1.0 - smoothstep(0.043, 0.044, dist));
}
