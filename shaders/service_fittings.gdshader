shader_type spatial;
varying float power;

void vertex() {
	power = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		paint = pow(paint, vec3(2.2));
	}
	ALBEDO = paint;
	ROUGHNESS = 0.48;
	METALLIC = 0.26;
	EMISSION = paint * (power + 0.055);
}
