shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Continuous metre-space finish across the separate baked structural blocks.
uniform vec3 room_center;
uniform bool concourse = false;
uniform vec3 wall_paint : source_color = vec3(0.22, 0.42, 0.39);
uniform vec3 plaster : source_color = vec3(0.73, 0.71, 0.61);
uniform vec3 safety : source_color = vec3(0.94, 0.64, 0.20);
uniform vec3 floor_paint : source_color = vec3(0.43, 0.46, 0.44);
uniform float room_half_width = 8.0;
varying vec3 p;
varying vec3 n;

float hash(vec2 cell) {
	vec3 q = fract(cell.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 value) {
	vec2 i = floor(value);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(value));
	return mix(mix(hash(i), hash(i + vec2(1., 0.)), f.x),
		mix(hash(i + vec2(0., 1.)), hash(i + vec2(1., 1.)), f.x), f.y);
}

float band(float distance_to_line, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(distance_to_line));
}

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - room_center;
	n = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec2 plane = abs(n.y) > 0.5 ? p.xz : vec2(abs(n.x) > 0.5 ? p.z : p.x, p.y);
	float aa = clamp(length(fwidth(plane))*0.46, 0.0008, 0.035);
	float grain = noise(plane*68.) - 0.5;
	float wear = noise(plane*3.7)*0.65 + noise(plane*14.)*0.35;
	float slab = hash(floor(plane));
	float edge = concourse ? abs(6.0 - abs(p.x)) : room_half_width - max(abs(p.x), abs(p.z));
	vec2 seam = abs(fract(plane + 0.5) - 0.5);
	float joint = min(seam.x, seam.y);
	vec3 paint;
	float occlusion = 1.;
	float rough = 0.84;
	if (n.y > 0.5) {
		paint = floor_paint * (0.91 + slab * 0.16);
		occlusion *= mix(0.38, 1., smoothstep(0.35, 1.94, edge));
		// Worn perimeter markings, with short calibration bars at each metre.
		float marks = concourse ? 0. : max(band(edge - 2.15, .041, aa),
			band(edge - 2.02, .075, aa) * band(max(seam.x, seam.y) - .14, .04, aa));
		paint = mix(paint, safety, marks * smoothstep(.19, .48, wear + grain*.28)*.84);
		rough = .62 + .16 * wear;
		if (concourse) {
			// Recessed walkway borders and interrupted paint over the concrete.
			float track = abs(p.x);
			float scuff = smoothstep(.19, .43, wear + grain * .25);
			float dash = band(fract(p.z * .5)-.5, .37, aa);
			float paint_line = max(band(track-2.10, .042, aa), band(track-4.96, .032, aa)*dash);
			paint = mix(paint, safety, paint_line * scuff);
			paint *= 1. - .47 * band(track-2.0, .012, aa);
		}
	} else if (n.y < -0.5) {
		paint = plaster * .57;
		occlusion *= mix(.52, 1., smoothstep(.0, 1.2, edge));
	} else {
		paint = mix(wall_paint, plaster, smoothstep(1.396, 1.404, p.y + grain*.012));
		paint = mix(paint, wall_paint*.54, band(p.y-1.37,.04,aa));
		paint = mix(paint, safety, band(p.y-1.46,.016,aa)*.83);
		paint = mix(paint, wall_paint*.4, 1.-smoothstep(.10,.12,p.y));
		occlusion *= .44 + .56 * smoothstep(0., .76, min(p.y, 4.-p.y));
		joint = min(abs(fract(plane.x*.5 + .5) - .5)*2., abs(plane.y-2.75));
		float hole = length(abs(fract(plane)-.5)-vec2(.38,.32));
		occlusion *= 1. - .52 * band(hole, .016, aa);
	}
	occlusion *= 1. - .54 * band(joint, .007, aa) * (1.-smoothstep(.009, .04, aa));
	paint *= (0.89 + wear * .22 + grain * .13) * occlusion;
	ALBEDO = paint;
	if (concourse) {
		// Minimum diffuse return for static meshes in the baked stairwell.
		EMISSION = paint * vec3(.075, .099, .11);
	}
	ROUGHNESS = clamp(rough + grain * .12, 0., 1.);
}
