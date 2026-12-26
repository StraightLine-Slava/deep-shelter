shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Shared material on the physical BoxMesh components. Local metre coordinates
// keep the hardware the same size on both the narrow racks and wide tool walls.
uniform vec3 steel : source_color = vec3(.35,.43,.41);
uniform vec3 enamel : source_color = vec3(.105,.18,.18);
uniform vec3 trim : source_color = vec3(.77,.63,.37);
uniform vec3 strip : source_color = vec3(1.,.84,.54);
uniform float lamp_power : hint_range(0.0, 2.0) = 0.87;

varying vec3 point;
varying vec3 half_box;

void vertex() {
	point = VERTEX;
	half_box = abs(VERTEX);
}

float line(float x, float width, float aa) {
	return 1. - smoothstep(width - aa, width + aa, abs(x));
}

void fragment() {
	float aa = clamp(length(fwidth(point)) * .44, .0007, .024);
	vec3 edge = half_box - abs(point);
	vec3 paint = steel;
	vec3 glow = vec3(0.);
	float metal = .26;
	float rough = .54;
	if (half_box.x > .5 && half_box.z < .05) {
		if (half_box.y > .32) {
			// Punched backing with a soft pool under each shelf lamp.
			float height = half_box.y - point.y;
			float down = mod(height, .36);
			float rib = abs(fract(point.x / .17 + .5)-.5) * .17;
			float along = smoothstep(.0, .35, edge.x);
			paint *= (.58 + .20 * along) * (1. - .45 * line(rib,.004,aa));
			glow = strip * (.041 + .17 * exp(-down*9.)) * (.32 + .68*along) * lamp_power;
		} else {
			// Counters have a recessed face and four brass fixings.
			float rim = min(edge.x, edge.y);
			paint = mix(enamel, steel, 1. - smoothstep(.009, .014, rim));
			paint = mix(paint, trim, line(rim-.024,.0025,aa)*.65);
			float pin = length(edge.xy - vec2(.051,.052));
			paint = mix(paint,trim,line(pin,.013,aa));
			glow = strip * line(edge.y-.009,.005,aa) * step(point.y,0.) * smoothstep(.06,.2,edge.x) * lamp_power;
		}
	} else if (half_box.x > .5) {
		// Folded front lip, recessed task strip and a dark rear edge.
		float front = half_box.z - point.z;
		float along = smoothstep(.05, .16, edge.x);
		float face = smoothstep(.014,.022,front);
		paint *= .69 + .31 * smoothstep(.0,.32,half_box.z + point.z);
		paint = mix(paint,enamel,(1.-face)*.62);
		glow = strip * lamp_power * along * max(line(front-.105,.038,aa)*step(point.y,0.),
			(1. - face) * line(point.y+.006,.004,aa)*.52);
		float bottom = 1. - smoothstep(.001, .009, edge.y + max(0., point.y));
		glow += steel * (.14 + bottom * .29);
		glow += strip * bottom * along * exp(-front * 5.) * .20 * lamp_power;
	} else {
		float slot = abs(fract(point.y * 10.)-.5);
		float punched = line(point.x,.005,aa) * line(slot,.105,aa*10.);
		paint *= .78 - .64*punched;
		glow = paint * .06;
	}
	ALBEDO = paint;
	EMISSION = glow;
	METALLIC = metal;
	ROUGHNESS = rough;
}
