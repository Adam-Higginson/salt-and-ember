// Soft noise for the drink's glow (#950). It counts in whole numbers: the usual
// sine sum comes out differently on each side of a cell, which shows as blocks in
// anything as smooth as a glow.
float hash(ivec3 cell) {
	uvec3 n = uvec3(cell) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint mixed = (n.x ^ n.y ^ n.z) * 1597334673u;
	mixed ^= mixed >> 15u;
	return float(mixed & 0xffffu) / 65535.0;
}

float noise(vec3 p) {
	ivec3 cell = ivec3(floor(p));
	vec3 part = fract(p);
	part = part * part * (3.0 - 2.0 * part);
	return mix(mix(mix(hash(cell), hash(cell + ivec3(1, 0, 0)), part.x),
			mix(hash(cell + ivec3(0, 1, 0)), hash(cell + ivec3(1, 1, 0)), part.x), part.y),
			mix(mix(hash(cell + ivec3(0, 0, 1)), hash(cell + ivec3(1, 0, 1)), part.x),
			mix(hash(cell + ivec3(0, 1, 1)), hash(cell + ivec3(1, 1, 1)), part.x), part.y), part.z);
}

float noise_flat(vec2 p) {
	ivec3 cell = ivec3(ivec2(floor(p)), 0);
	vec2 part = fract(p);
	part = part * part * (3.0 - 2.0 * part);
	return mix(mix(hash(cell), hash(cell + ivec3(1, 0, 0)), part.x),
			mix(hash(cell + ivec3(0, 1, 0)), hash(cell + ivec3(1, 1, 0)), part.x), part.y);
}
