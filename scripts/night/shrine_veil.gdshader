shader_type canvas_item;

// The last arm's length of mist sweeps across the lens from Clem's side.
// Continuous curls keep the near veil free of tile seams even in half precision.
float cloud(vec2 p) {
	p += 0.58 * sin(p.yx * 1.65 + vec2(0.7, 2.6));
	return 0.5 + 0.25 * sin(p.x * 2.2 + p.y) + 0.25 * cos(p.y * 2.6 - p.x);
}

void fragment() {
	vec2 p = UV * vec2(5.0, 3.0) + vec2(-TIME * 1.35, TIME * 0.27);
	float billow = 0.56 * cloud(p) + 0.28 * cloud(2.1 * p) + 0.16 * cloud(4.3 * p);
	float front = UV.x * 0.53 + (1.0 - billow) * 0.47;
	float veil = smoothstep(front - 0.22, front + 0.22, COLOR.a * 1.44 - 0.22);
	COLOR.rgb *= 0.72 + billow * 0.36;
	COLOR.a = max(COLOR.a * 0.25, veil);
}
