shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float age = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float r = length(p);
	float curl = sin(4.0 * a + 16.0 * r - age * 9.0);
	float billow = r + 0.065 * curl + 0.07 * sin(a * 7.0 - age * 4.0);
	float edge = smoothstep(0.18, 0.48, billow) * (1.0 - smoothstep(0.48, 0.85, billow));
	ALBEDO = mix(vec3(0.11, 0.27, 0.31), vec3(0.58, 1.1, 0.84), edge);
	ALPHA = (0.15 + 0.42 * edge) * (1.0 - smoothstep(0.6, 0.98, r))
			* smoothstep(0.0, 0.24, age) * (1.0 - smoothstep(0.32, 1.0, age));
}
