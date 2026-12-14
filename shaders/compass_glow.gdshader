shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(0.3, 0.8, 0.65, 0.14);
void fragment() { ALBEDO = color.rgb; ALPHA = color.a; }
