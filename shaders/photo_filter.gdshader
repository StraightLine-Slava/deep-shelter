shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform float ev = 0.0;
uniform int preset = 0;

void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	c *= exp2(ev / 2.2);
	float gray = dot(c, vec3(0.299, 0.587, 0.114));
	if (preset == 1) {
		c = mix(vec3(gray), c, 0.72) * vec3(1.13, 1.0, 0.81) + vec3(0.035, 0.02, 0.025);
	} else if (preset == 2) {
		c = (c - 0.45) * 1.12 + 0.45;
		c = c * vec3(0.82, 1.01, 1.1) + vec3(0.0, 0.035, 0.05);
	} else if (preset == 3) {
		c = vec3((gray - 0.43) * 1.22 + 0.43);
	}
	COLOR = vec4(c, 1.0);
}
