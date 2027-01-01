shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

void vertex() {
	float pulse = sin(TIME * 10.0 + MODEL_MATRIX[3].x * 3.0 + VERTEX.y * 9.0);
	VERTEX *= vec3(1.0 + pulse * 0.044, 1.0 - pulse * 0.06, 1.0 + pulse * 0.02);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 1.55);
	float film = 0.5 + 0.5 * sin(7.0 * n.y + 2.0 * n.x + TIME * 2.0);
	vec3 tint = mix(vec3(0.19, 0.86, 0.98), vec3(1.0, 0.54, 0.79), film);
	float arc = smoothstep(0.94, 0.99, dot(n, normalize(vec3(-0.46, 0.64, 0.6))));
	float glint = smoothstep(0.983, 0.999, dot(n, normalize(vec3(0.54, -0.63, 0.55))));
	ALBEDO = mix(vec3(0.07, 0.46, 0.66), tint * 1.65, smoothstep(0.04, 0.55, rim))
			+ vec3(1.6) * (arc + glint);
	ALPHA = clamp(0.17 + rim * 1.32 + arc + glint, 0.0, 0.96);
}
