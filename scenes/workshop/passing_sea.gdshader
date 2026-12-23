// A painted sea sliding aft past a ship that never moves (passing_by.gd). Long
// swells lift the surface itself; smaller waves only turn the light.
shader_type spatial;

uniform vec4 deep : source_color = vec4(0.03, 0.08, 0.11, 1.0);
uniform vec4 crest : source_color = vec4(0.13, 0.23, 0.27, 1.0);
uniform vec4 foam : source_color = vec4(0.66, 0.74, 0.74, 1.0);
// Metres of sea gone by, and how fast it is going, 0 to 1.
uniform float travel = 0.0;
uniform float hurry : hint_range(0.0, 1.0) = 0.0;
// Height of the swell, in metres.
uniform float heave = 0.32;
// How dark a shadow falls on the water: it is never as black as on land.
uniform float shade_kept : hint_range(0.0, 1.0) = 0.3;

// Her waterline: how far aft, and half her breadth there (skin() at y 0 in
// tools/ship/make_salt_and_ember.py).
const float AFT[11] = { -16.30, -15.09, -13.76, -11.91, -9.99, -7.00, -4.00, -1.00, 6.00, 9.00, 12.00 };
const float WIDE[11] = { 0.14, 0.97, 1.98, 3.51, 4.89, 6.11, 6.68, 6.95, 6.95, 6.66, 5.80 };

varying vec3 spot;
varying vec2 flat_spot;
varying float far_enough;

// Whole-number noise: the usual sin() kind leaves square patches here.
float speck(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + 32768) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n ^= n >> 15u;
	return float(n & 0xffffu) / 65535.0;
}

// Smooth noise and its slope together: (height, slope along x, slope along y).
vec3 ripple(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = speck(i);
	float b = speck(i + vec2(1, 0));
	float c = speck(i + vec2(0, 1));
	float d = speck(i + vec2(1, 1));
	float k = a - b - c + d;
	return vec3(a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y,
			du * (vec2(b - a, c - a) + k * u.yx));
}

// One long swell, sharper at its crest than in its trough.
vec3 roller(vec2 p, vec2 way, float length_, float high, float pace) {
	float k = TAU / length_;
	float a = dot(p, way) * k + TIME * pace;
	float s = sin(a) * 0.5 + 0.5;
	return vec3(pow(s, 1.6) * high, way * k * high * 0.8 * pow(max(s, 0.001), 0.6) * cos(a));
}

vec3 swells(vec2 p) {
	return roller(p, vec2(0.28, 0.96), 13.0, heave, 0.75)
			+ roller(p, vec2(-0.5, 0.866), 8.3, heave * 0.6, 0.95)
			+ roller(p, vec2(0.82, 0.57), 19.0, heave * 0.75, 0.55);
}

float half_breadth(float z) {
	for (int i = 0; i < 10; i++) {
		if (z < AFT[i + 1]) {
			return mix(WIDE[i], WIDE[i + 1], clamp((z - AFT[i]) / (AFT[i + 1] - AFT[i]), 0.0, 1.0));
		}
	}
	return WIDE[10];
}

vec3 turned(vec2 p, float by, float scale) {
	float c = cos(by);
	float s = sin(by);
	mat2 m = mat2(vec2(c, s), vec2(-s, c));
	vec3 r = ripple(m * p * scale);
	return vec3(r.x, transpose(m) * r.yz * scale);
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flat_spot = world.xz - vec2(0.0, travel);
	float still = 1.0 - smoothstep(60.0, 130.0, length(world.xz));
	VERTEX.y += (swells(flat_spot).x - heave) * still;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Glints too near the camera turn into blobs.
	far_enough = smoothstep(8.0, 28.0, distance(spot, CAMERA_POSITION_WORLD));
}

void fragment() {
	vec2 p = flat_spot;
	float away = -VERTEX.z;
	float fine = 1.0 - smoothstep(12.0, 60.0, away);
	float broad = 1.0 - smoothstep(60.0, 190.0, away);
	vec3 big = swells(p);
	vec2 t = vec2(TIME * 0.22, TIME * 0.35);
	vec3 mid = turned(p * vec2(0.8, 1.0) + t, 0.4, 0.42);
	vec3 low = turned(p - t.yx * 1.3, -0.7, 0.95);
	vec3 small = turned(p + t * 2.0, 1.1, 2.6);
	vec2 slope = big.yz * broad + (mid.yz * 0.2 + low.yz * 0.12) * mix(0.3, 1.0, broad) * broad
			+ small.yz * 0.045 * fine;
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);

	// Laid in with a broad brush: dark troughs, a few clear steps up to the crest.
	float high = big.x / (heave * 2.35) * 0.55 + mid.x * 0.3 + low.x * 0.15;
	float laid = smoothstep(0.34, 0.52, high) * 0.45 + smoothstep(0.5, 0.68, high) * 0.4
			+ smoothstep(0.7, 0.76, high) * 0.35;
	vec3 colour = mix(deep.rgb, crest.rgb, laid * mix(0.35, 0.8, broad) + 0.1);

	// Her wash: broken water along her sides, trailing out behind her.
	float side = half_breadth(spot.z);
	float astern = max(spot.z - 12.0, 0.0);
	float out_by = abs(spot.x) - side;
	float off = abs(out_by - astern * 0.14);
	float wide = 0.5 + 1.5 * hurry + astern * 0.07;
	float beside = smoothstep(-17.6, -15.8, spot.z);
	// She darkens the water beside her: her reflection, broken by the ripples.
	vec2 to_her = vec2(max(out_by, 0.0), max(max(-16.6 - spot.z, spot.z - 12.2), 0.0));
	float beneath = exp(-length(to_her) * 0.42 + (low.x - 0.5) * 1.6);
	colour = mix(colour, colour * vec3(0.4, 0.34, 0.34), clamp(beneath, 0.0, 1.0) * 0.8);
	float wash = (1.0 - smoothstep(0.0, wide, off)) * beside * exp(-astern * 0.035);
	// Under her stern, where the water closes up behind her.
	wash = max(wash, (1.0 - smoothstep(0.0, 6.0, abs(spot.x))) * smoothstep(11.5, 12.5, spot.z)
			* exp(-astern * 0.12) * 0.8 * hurry);
	float lace = turned(p, 0.3, 1.3).x * 0.55 + turned(p, 1.3, 3.1).x * 0.45;
	float white = smoothstep(0.6, 0.72, lace + wash * 0.45) * wash * mix(0.45, 0.95, hurry) * exp(-astern * mix(0.12, 0.0, hurry));
	// A thin bright line where the sea laps her planks.
	float lap = smoothstep(0.15 + lace * 0.75, 0.05 + lace * 0.45, out_by);
	white = max(white, lap * beside * (1.0 - step(0.01, astern)) * mix(0.35, 0.8, hurry));
	// Flecks where the swell is steepest.
	white = max(white, smoothstep(0.74, 0.84, high) * smoothstep(0.55, 0.72, lace) * 0.4
			* (1.0 - smoothstep(25.0, 80.0, away)));
	ALBEDO = mix(colour, foam.rgb, white);
	ROUGHNESS = mix(mix(0.45, 0.35, broad), 0.9, white);
	SPECULAR = 0.5;
}

void light() {
	float lit = mix(1.0, ATTENUATION, LIGHT_IS_DIRECTIONAL ? shade_kept : 1.0);
	float falls = clamp(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0, 1.0);
	// The lantern only touches the water: too much, and the sea turns to rust.
	DIFFUSE_LIGHT += LIGHT_COLOR * lit * falls / PI * (LIGHT_IS_DIRECTIONAL ? 1.0 : 0.3);
	// The path of light on the water, in dabs.
	vec3 between = normalize(LIGHT + VIEW);
	float shine = pow(max(dot(NORMAL, between), 0.0), 260.0);
	SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.08, 0.9, shine) * (LIGHT_IS_DIRECTIONAL ? 0.4 : 0.08) * far_enough * ATTENUATION
			* (1.0 - ROUGHNESS);
}
