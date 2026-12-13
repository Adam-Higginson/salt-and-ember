shader_type spatial;
render_mode cull_disabled, specular_disabled;

void vertex() {
	float phase = float(INSTANCE_ID) * 2.4;
	float beat = TIME * (39.0 + 5.0 * cos(phase)) + phase + sin(TIME * 3.7 + phase);
	float fold = 0.36 + 0.84 * sin(beat);
	if (UV.x >= 0.0) {
		float side = sign(VERTEX.x);
		VERTEX.y = abs(VERTEX.x) * sin(fold);
		VERTEX.x *= cos(fold);
		NORMAL = vec3(-side * sin(fold), cos(fold), 0.0);
	}
}

void fragment() {
	float pigment = smoothstep(0.032, 0.065, UV.x);
	vec3 wing = mix(vec3(1.0, 0.78, 0.46), vec3(0.62, 0.3, 0.07), pigment);
	float spot = distance(UV, vec2(0.047, -0.021));
	wing *= 0.24 + 0.76 * smoothstep(0.004, 0.009, spot);
	ALBEDO = UV.x < 0.0 ? vec3(0.21, 0.08, 0.03) : wing;
	EMISSION = ALBEDO * 0.29;
}
