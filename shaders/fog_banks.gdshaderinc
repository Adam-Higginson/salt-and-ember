// Shared by the island map and the approaching storm at the beacon.
float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	vec2 i = floor(p);
	return mix(mix(grain(i), grain(i + vec2(1,0)), f.x),
			mix(grain(i + vec2(0,1)), grain(i + 1.), f.x), f.y);
}

float billows(vec2 p) {
	return noise(p) * .5 + noise(p * 2.1 + 7.3) * .3 + noise(p * 4.3 + 1.7) * .2;
}

// A thin, broken bolt from a to b. Scale the coordinates to set its width.
float bolt(vec2 p, vec2 a, vec2 b, float seed) {
	vec2 dir = b - a;
	float u = clamp(dot(p - a, dir) / dot(dir, dir), 0., 1.);
	float offset = (noise(vec2(u * 7., seed)) - .5) * .35 * length(dir);
	vec2 d = p - mix(a, b, u) - normalize(vec2(-dir.y, dir.x)) * offset * sin(PI * u);
	float dist = length(d);
	return .9 * exp(-dist * 900.) + .25 * exp(-dist * 160.) + .12 * exp(-dist * 48.);
}
