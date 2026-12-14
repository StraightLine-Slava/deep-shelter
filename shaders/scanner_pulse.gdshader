shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_test_disabled;
uniform vec4 color : source_color = vec4(0.3, 0.8, 0.65, 1.0);
uniform float strength = 0.0;
void fragment() {
 float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
 ALBEDO = color.rgb;
 ALPHA = strength * (0.2 + rim * 0.5) * (0.7 + 0.3 * sin(TIME * 5.0));
}
