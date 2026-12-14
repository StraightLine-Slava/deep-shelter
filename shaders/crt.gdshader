shader_type spatial;
render_mode unshaded;
uniform sampler2D screen_texture : source_color, filter_linear;
uniform float power : hint_range(0.0, 1.0) = 0.0;
uniform float motion = 1.0;
void fragment() {
 vec2 p = UV * 2.0 - 1.0;
 vec2 uv = (p * (1.0 + 0.075 * dot(p,p))) * 0.5 + 0.5;
 float inside = step(0.0,uv.x)*step(uv.x,1.0)*step(0.0,uv.y)*step(uv.y,1.0);
 float scan = 0.85 + 0.15 * sin(uv.y * 850.0);
 float flicker = 1.0 - motion * 0.015 * sin(TIME * 29.0);
 vec3 color = texture(screen_texture,uv).rgb * scan * flicker * inside * power;
 ALBEDO = vec3(0.015,0.025,0.022) + color * 1.4;
}
