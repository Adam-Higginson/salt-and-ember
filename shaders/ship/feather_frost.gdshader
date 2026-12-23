// Hoar frost lying over somebody who has sat too long in the cold: thickest on
// what faces up and along the edges of him, creeping back as it melts. Drawn over
// his own paint (a material overlay), so it goes on anyone.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform vec4 frost : source_color = vec4(0.8, 0.9, 0.97, 1.0);
// What the cold does to the rest of him: drains the colour, by this much.
uniform vec4 chill : source_color = vec4(0.2, 0.26, 0.36, 0.5);
// How much of him it has: 0 none, 1 all it will.
uniform float amount : hint_range(0.0, 1.0) = 1.0;
// Feathers of frost to the metre.
uniform float fine = 26.0;

varying vec3 at;
varying float up;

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

void vertex() {
	// The frost breathes with him: it keeps to where he is, not to his skin.
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float grain = cloud(at * fine) * 0.6 + cloud(at * fine * 2.7) * 0.4;
	float lies = smoothstep(-0.15, 0.95, up) * 0.95 + rim * 0.6 + (grain - 0.5) * 0.75;
	float edge = mix(1.45, 0.62, amount);
	float there = smoothstep(edge - 0.3, edge + 0.4, lies) * step(0.001, amount) * mix(0.55, 0.95, grain);
	float under = chill.a * amount;
	ALBEDO = mix(chill.rgb, frost.rgb * (0.8 + 0.25 * grain), there / max(there + under * (1.0 - there), 0.001));
	ROUGHNESS = 0.55;
	SPECULAR = 0.6;
	// A crystal here and there catches the light.
	EMISSION = frost.rgb * step(0.994, speck(floor(at * 420.0))) * there * 0.25;
	ALPHA = there + under * (1.0 - there);
}
