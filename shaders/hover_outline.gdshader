shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 outline_color : source_color = vec4(0.95, 0.72, 0.32, 1.0);
uniform float width = 0.003;
void vertex() { VERTEX += NORMAL * width; }
void fragment() { ALBEDO = outline_color.rgb; }
