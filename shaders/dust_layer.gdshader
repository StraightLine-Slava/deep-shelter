shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.35,0.43,0.33,1.0);
uniform vec4 dust_color : source_color = vec4(0.55,0.49,0.36,1.0);
uniform sampler2D grain_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform float dust_amount : hint_range(0.0,1.0) = 0.4;
uniform float wetness : hint_range(0.0,1.0) = 0.0;
uniform float texel_scale = 1.0;
varying vec3 world_pos;
varying vec3 world_normal;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
 vec3 weights = pow(abs(world_normal),vec3(4.0)); weights /= max(dot(weights,vec3(1.0)),0.001);
 vec3 grain = texture(grain_texture,world_pos.yz*texel_scale).rgb*weights.x + texture(grain_texture,world_pos.xz*texel_scale).rgb*weights.y + texture(grain_texture,world_pos.xy*texel_scale).rgb*weights.z;
 float layer = smoothstep(0.2,0.85,world_normal.y)*dust_amount;
 ALBEDO = mix(base_color.rgb, dust_color.rgb, layer)*(0.85+grain*0.25)*(1.0-wetness*0.18);
 ROUGHNESS = mix(0.88,0.22,wetness); METALLIC = 0.05;
}
