shader_type spatial;

varying float twist;

void vertex() {
	// Keep the braid pitch constant as the hoist pays out more line.
	float metres = (VERTEX.y + 0.5) * length(MODEL_MATRIX[1].xyz);
	twist = UV.x * TAU * 3.0 + metres * 58.0;
}

void fragment() {
	float detail = 1.0 - smoothstep(1.0, 4.5, fwidth(twist));
	float braid = 0.5 + 0.5 * cos(twist) * detail;
	ALBEDO = mix(vec3(0.24, 0.108, 0.025), vec3(0.91, 0.56, 0.21), braid);
	ROUGHNESS = 0.84;
}
