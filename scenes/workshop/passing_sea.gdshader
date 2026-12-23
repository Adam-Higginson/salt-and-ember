// A painted sea sliding aft past a ship that never moves (passing_by.gd).
shader_type spatial;

uniform vec4 deep : source_color = vec4(0.03, 0.08, 0.11, 1.0);
uniform vec4 crest : source_color = vec4(0.13, 0.23, 0.27, 1.0);
uniform vec4 foam : source_color = vec4(0.66, 0.74, 0.74, 1.0);
// Metres of sea gone by, and how fast it is going, 0 to 1.
uniform float travel = 0.0;
uniform float hurry : hint_range(0.0, 1.0) = 0.0;

varying vec3 spot;

// Whole-number noise: the usual sin() kind leaves square patches here.
float speck(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + 32768) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n ^= n >> 15u;
	return float(n & 0xffffu) / 65535.0;
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(speck(i), speck(i + vec2(1, 0)), f.x),
			mix(speck(i + vec2(0, 1)), speck(i + vec2(1, 1)), f.x), f.y);
}

float swell(vec2 p) {
	float t = TIME * 0.35;
	return cloud(p * vec2(0.12, 0.3) + t * 0.6) * 0.62
			+ cloud(p * vec2(0.34, 0.8) - vec2(t, t * 0.7)) * 0.27
			+ cloud(p * vec2(1.1, 2.3) + vec2(-t, t)) * 0.11;
}

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = spot.xz - vec2(0.0, travel);
	float far = 1.0 - smoothstep(30.0, 160.0, -VERTEX.z);
	float h = swell(p);
	vec2 slope = vec2(swell(p + vec2(0.35, 0.0)) - h, swell(p + vec2(0.0, 0.35)) - h) / 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x * 1.5 * far, 1.0, -slope.y * 1.5 * far)), 0.0)).xyz);
	vec3 colour = mix(deep.rgb, crest.rgb, smoothstep(0.45, 0.62, h) * 0.7 * far + 0.12);
	// Her wash: broken water along her sides, trailing out behind her.
	float along = clamp((spot.z + 16.5) / 28.5, 0.0, 1.0);
	float side = 6.3 * pow(along, 0.42);
	float astern = max(spot.z - 12.0, 0.0);
	float off = abs(abs(spot.x) - side - astern * 0.14);
	float wide = 0.35 + 1.1 * hurry + astern * 0.07;
	float wash = (1.0 - smoothstep(0.0, wide, off)) * smoothstep(-17.6, -15.5, spot.z)
			* exp(-astern * 0.035);
	float lace = cloud(p * vec2(1.6, 0.8)) * 0.6 + cloud(p * vec2(4.2, 2.4)) * 0.4;
	float white = smoothstep(0.62, 0.7, lace + wash * 0.4) * wash * mix(0.35, 0.95, hurry);
	ALBEDO = mix(colour, foam.rgb, white);
	ROUGHNESS = mix(0.32, 0.9, white);
	SPECULAR = 0.4;
}
