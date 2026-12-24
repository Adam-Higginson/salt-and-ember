shader_type canvas_item;

// How bright the thin places are.
uniform float glint = 0.08;

// The last arm's length of mist sweeps across the lens from Clem's side.
// Continuous curls keep the near veil free of tile seams even in half precision.
float cloud(vec2 p) {
	p += 0.58 * sin(p.yx * 1.65 + vec2(0.7, 2.6));
	return 0.5 + 0.25 * sin(p.x * 2.2 + p.y) + 0.25 * cos(p.y * 2.6 - p.x);
}

void fragment() {
	vec2 p = UV * vec2(5.0, 3.0) + vec2(-TIME * 1.35, TIME * 0.27);
	float billow = 0.56 * cloud(p) + 0.28 * cloud(2.1 * p) + 0.16 * cloud(4.3 * p);
	float stripe = UV.y - .46 + (billow - .5) * .32;
	float thread = 1. - smoothstep(.01, .22, abs(stripe));
	float front = (1. - UV.x) * .52 + (1. - billow) * .48 - .21 * thread;
	float veil = smoothstep(front - 0.22, front + 0.22, COLOR.a * 1.44 - 0.22);
	COLOR.rgb = mix(vec3(.082, .075, .16), vec3(.39, .31, .59), billow);
	COLOR.rgb += glint * smoothstep(.6, .88, cloud(p * 2. + billow));
	COLOR.a = max(COLOR.a * 0.25, veil);
}
