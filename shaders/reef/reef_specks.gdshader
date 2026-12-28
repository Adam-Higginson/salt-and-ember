// The specks that hang in the water (#1143): dust in the sun near the top, falling snow in the deep.
// They fill a box that goes with the camera, each wrapping round to the other side, so there are
// always the same few wherever you look. Solid, so the lens lights and dims them.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 middle;
uniform vec3 drift;
uniform float deep = 0.0;
uniform float box = 22.0;
// How the water moves, in metres a second: in a strong current they are drawn out along it.
uniform vec3 pull = vec3(0.0);
varying float shown;
varying float hue;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	vec3 sway = vec3(sin(TIME * 0.31 + own.x * 40.0), sin(TIME * 0.23 + own.y * 50.0), cos(TIME * 0.27 + own.z * 45.0)) * 0.22;
	float snow = smoothstep(9.0, 20.0, deep);
	vec3 falls = vec3(drift.x, drift.y * mix(0.4, 3.2, snow) * (0.6 + own.w), drift.z);
	vec3 at = (fract(own.xyz + (falls + sway - middle) / box) - 0.5) * box;
	float far = length(at);
	float size = mix(0.0035, 0.011, own.w * own.w) * mix(1.0, 1.7, snow);
	// Never a blob in the eye, and never a flicker thinner than a pixel.
	size = max(size, far * 0.0011);
	shown = smoothstep(0.5, 1.4, far) * (1.0 - smoothstep(box * 0.34, box * 0.48, far));
	shown *= 1.0 - smoothstep(-0.05, 0.05, middle.y + at.y);
	size *= shown;
	hue = own.w;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float strong = smoothstep(1.0, 5.0, length(pull));
	if (strong > 0.0) {
		vec3 along = normalize(pull);
		vec3 across = cross(along, at / max(far, 0.001));
		if (length(across) > 0.05) {
			right = along * mix(1.0, 26.0, strong);
			up = normalize(across);
		}
	}
	VERTEX = middle + at + (right * VERTEX.x + up * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	if (length(UV * 2.0 - 1.0) > 1.0 || shown < 0.02) {
		discard;
	}
	ALBEDO = mix(vec3(0.80, 0.86, 0.78), vec3(1.0, 0.94, 0.8), hue);
}
