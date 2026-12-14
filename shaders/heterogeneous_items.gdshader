shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D geometry_table : filter_nearest, repeat_disable;
uniform sampler2D albedo_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying float item_roughness;
varying float item_metallic;
varying float item_unlit;
varying float scan_strength;

void vertex() {
	int row = int(INSTANCE_CUSTOM.r + 0.5) * 3;
	vec4 position_data = texelFetch(geometry_table, ivec2(VERTEX_ID, row), 0);
	vec4 normal_data = texelFetch(geometry_table, ivec2(VERTEX_ID, row + 1), 0);
	vec4 uv_data = texelFetch(geometry_table, ivec2(VERTEX_ID, row + 2), 0);
	VERTEX = position_data.xyz;
	NORMAL = normal_data.xyz;
	UV = uv_data.xy;
	item_roughness = position_data.w;
	item_metallic = normal_data.w;
	item_unlit = uv_data.z;
	scan_strength = INSTANCE_CUSTOM.b;
}

void fragment() {
	vec3 color = texture(albedo_atlas, UV).rgb;
	ALBEDO = color * (1.0 - item_unlit);
	EMISSION = color * item_unlit + vec3(0.2,0.7,0.5) * scan_strength * (0.4 + 0.3 * sin(TIME * 5.0));
	ROUGHNESS = item_roughness;
	METALLIC = item_metallic;
}
