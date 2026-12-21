// The fog that closes round the twins at the old stone: a rolling wall seen
// from inside its ring, or the low bank along its foot. The lantern's light
// catches the folds nearest to it.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;

uniform float radius = 4.;
uniform float thick : hint_range(0., 1.) = 0.;
uniform float seed = 0.;
uniform float glow = 0.;
uniform vec3 lamp = vec3(0.);
uniform bool flat_bank = false;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 dark : source_color = vec3(.012, .05, .075);
uniform vec3 pale : source_color = vec3(.13, .36, .4);
uniform vec3 warm : source_color = vec3(1., .62, .25);
varying vec3 place;
varying vec3 local;

float hash(vec3 p) {
	p = fract(p * .3183099 + .1);
	p *= 17.;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3. - 2. * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float folds(vec3 p) {
	return noise(p) * .53 + noise(p * 2.1 + 3.7) * .27 + noise(p * 4.3 + 9.1) * .2;
}

void vertex() {
	if (!flat_bank) {
		// It leans in over them at the top, and never stands still.
		float lean = 1. - .16 * smoothstep(.35, 1., UV.y < .5 ? 1. - UV.y : .5);
		float swell = 1. + .07 * sin(VERTEX.x * 5. + TIME * .9 + seed) * sin(VERTEX.z * 4. - TIME * .7);
		VERTEX.xz *= radius * swell * lean;
	}
	local = VERTEX;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	vec3 q = place * vec3(.8, 1.5, .8) + vec3(TIME * .2, -TIME * .13, seed);
	float curl = folds(q);
	float body = folds(q * 1.35 + vec3(curl * .9, TIME * -.16, curl * .7));
	float a;
	float rim = 0.;
	if (flat_bank) {
		float edge = length(local.xz) - radius * .93 + (body - .5) * 1.1;
		a = smoothstep(-.12, .55, edge) * (1. - smoothstep(6.5, 9., length(local.xz)));
		a *= .45 + .75 * body;
		// Where his light stops: a bright lip of mist along the grass.
		rim = exp(-pow((edge - .3) / .26, 2.)) * smoothstep(0., .5, glow);
		a = max(a, rim * .8);
	} else {
		float up = local.y;
		float top = 1. - smoothstep(1.7, 4.1, up + (curl - .5) * 2.6);
		a = (.34 + .66 * smoothstep(.3, .66, body)) * top;
	}
	float off = dot(place - lamp, place - lamp);
	float near = 1. / (1. + (flat_bank ? .35 : 3.) * off);
	float fold = smoothstep(.34, .78, body);
	vec3 shade = mix(dark, pale, .16 + .5 * fold);
	// Only the folds nearest his light catch it: the rest stays cold.
	shade += warm * glow * near * (.1 + fold * fold) * (flat_bank ? .5 : .8);
	shade += mix(pale, warm, .75) * rim * (.6 + .9 * glow * near);
	// Melts into whatever it touches, and into the lens, with no cut edge.
	vec4 behind = INV_PROJECTION_MATRIX
			* vec4(SCREEN_UV * 2. - 1., texture(depth_map, SCREEN_UV).r, 1.);
	float gap = -behind.z / behind.w + VERTEX.z;
	a *= smoothstep(0., flat_bank ? .35 : .9, gap) * smoothstep(.2, 1.1, -VERTEX.z);
	ALBEDO = shade;
	ALPHA = clamp(a * thick, 0., .96);
}
