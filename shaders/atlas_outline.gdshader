shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform sampler2D geometry_table : filter_nearest, repeat_disable;
uniform vec4 outline_color : source_color = vec4(0.95, 0.72, 0.32, 1.0);
uniform float width = 0.004;
void vertex() {
 int row = int(INSTANCE_CUSTOM.r + 0.5) * 3;
 vec3 position = texelFetch(geometry_table, ivec2(VERTEX_ID, row), 0).xyz;
 vec3 normal = texelFetch(geometry_table, ivec2(VERTEX_ID, row + 1), 0).xyz;
 VERTEX = INSTANCE_CUSTOM.g > 0.5 ? position + normal * width : vec3(0.0);
}
void fragment() { ALBEDO = outline_color.rgb; }
