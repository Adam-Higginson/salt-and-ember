// The Salt and Ember changing from ghost to well-kept (great_lantern_relit.gd).
// Both ships are drawn at once, each cut away where the other shows. The line
// between them is a ragged sphere of light growing from the great lantern.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tone : source_color = vec4(1.0);
uniform float rough = 0.9;
uniform float metal = 0.0;
// Where the light starts, and how far it has got, in metres.
uniform vec3 source;
uniform float reach = 0.0;
// 1 for the well-kept ship, which shows inside the light; 0 for the ghost.
uniform float warmed = 0.0;
uniform vec4 ember : source_color = vec4(1.0, 0.5, 0.14, 1.0);
// How brightly this glows of itself once warmed (window panes).
uniform float lit_within = 0.0;

varying vec3 spot;

float speck(vec3 p) {
	uvec3 q = uvec3(ivec3(p) + 32768) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint n = (q.x ^ q.y ^ q.z) * 1597334673u;
	n ^= n >> 15u;
	return float(n & 0xffffu) / 65535.0;
}

float cloud(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(mix(speck(i), speck(i + vec3(1, 0, 0)), f.x),
				mix(speck(i + vec3(0, 1, 0)), speck(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(speck(i + vec3(0, 0, 1)), speck(i + vec3(1, 0, 1)), f.x),
				mix(speck(i + vec3(0, 1, 1)), speck(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Metres outside the light: below nought is inside it.
float beyond(vec3 at) {
	return distance(at, source) - reach + (cloud(at * 1.3) - 0.5) * 2.4 + (cloud(at * 5.0) - 0.5) * 0.7;
}
