shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_test_disabled;
uniform sampler2D geometry_table : filter_nearest, repeat_disable;
uniform vec4 outline_color : source_color = vec4(0.95, 0.72, 0.32, 1.0);
uniform float width = 0.004;
varying float scan;
varying float hover;
void vertex() {
 int row = int(INSTANCE_CUSTOM.r + 0.5) * 3;
 vec3 position = texelFetch(geometry_table, ivec2(VERTEX_ID, row), 0).xyz;
 vec3 normal = texelFetch(geometry_table, ivec2(VERTEX_ID, row + 1), 0).xyz;
 scan = INSTANCE_CUSTOM.b;
 hover = INSTANCE_CUSTOM.g;
 VERTEX = (hover > 0.5 || scan > 0.0) ? position + normal * width : vec3(0.0);
}
void fragment() {
 float pulse = 0.7 + 0.3 * sin(TIME * 6.0);
 ALBEDO = hover > 0.5 ? outline_color.rgb : vec3(0.4,0.85,0.7) * pulse;
 ALPHA = hover > 0.5 ? 1.0 : 0.75;
}
