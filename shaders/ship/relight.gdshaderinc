// The light spreading from the great lantern, turning the ghost into the ship
// she was. Its edge is a ragged sphere, worked by ship_state.gd.

// Past this many metres the light has reached all of her.
const float WHOLE = 200.0;
// Where the light starts, and how far it has got, in metres.
instance uniform vec3 source = vec3(0.0, 6.6, -25.0);
instance uniform float reach = 0.0;
// 1 for a piece only the ghost has, 2 for one only the kept ship has.
instance uniform float only = 0.0;
// How she is rolling: turns rolled through, the widest swing in radians, and how
// hard the wind blows, 0 to 1 (ship_state.gd).
instance uniform vec4 swing = vec4(0.0);
uniform vec4 ember : source_color = vec4(1.0, 0.5, 0.14, 1.0);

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
	float off = distance(at, source) - reach;
	if (abs(off) > 6.0) {
		return off;
	}
	return off + (cloud(at * 1.3) - 0.5) * 2.4 + (cloud(at * 5.0) - 0.5) * 0.7;
}
