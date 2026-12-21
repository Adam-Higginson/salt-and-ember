// One dark interruption in the lit fog. Opaque scenery always hides it,
// and the translucent storm folds are painted in front.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, fog_disabled, shadows_disabled;

uniform float offshore = 0.;
uniform float age = 0.;
uniform float visibility = 0.;
uniform float haze = 1.;
uniform float bend = 0.;
varying vec3 place;

void vertex() {
	float free = UV.x * UV.x;
	VERTEX.x += bend * free * sin(1.73 * age - 5.1 * UV.x + UV.y);
	VERTEX.z += bend * free * cos(age * 1.27 + UV.y * .61) * .62;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	float ridge = sin(place.x * .85 + place.z * .62 + age);
	float billow = .5 + .5 * sin(place.y * 1.6 + ridge * 2.7 - age * 1.17);
	float d = distance(CAMERA_POSITION_WORLD, place);
	float range = smoothstep(.58, 2.7, d) * (1. - smoothstep(19., 44., d));
	float edge = pow(1. - min(1., abs(dot(NORMAL, VIEW))), 2.);
	float rim = smoothstep(4., 12., d) * edge * billow;
	ALBEDO = vec3(.006, .005, .02) + vec3(.15, .081, .33) * rim;
	ALBEDO += offshore * vec3(.32, .16, .7) * edge * billow;
	ALPHA = mix(1., .52 + .36 * offshore, step(.01, offshore)) * visibility * range * haze * (.56 + .43 * billow) * (1. - .43 * edge);
}
