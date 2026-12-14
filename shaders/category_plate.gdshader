shader_type spatial;
uniform vec4 category_color : source_color = vec4(0.7,0.5,0.2,1.0);
uniform float complete : hint_range(0.0,1.0) = 0.0;
void fragment() {
 vec3 color = mix(category_color.rgb,vec3(0.5,0.8,0.35),complete);
 ALBEDO = color; ROUGHNESS = 0.5; METALLIC = 0.15;
 EMISSION = color * complete * 0.8;
}
