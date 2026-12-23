shader_type spatial;
// One ember of the arc a throw will follow (#873), always facing you.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	float out_from = length(UV * 2.0 - 1.0);
	float core = 1.0 - smoothstep(0.2, 0.36, out_from);
	float warm = 1.0 - smoothstep(0.5, 0.6, out_from);
	// An inked edge, so it shows on pale sand as well as in the dark.
	float ink = 1.0 - smoothstep(0.72, 0.86, out_from);
	ALBEDO = mix(mix(vec3(0.05, 0.012, 0.01), vec3(0.95, 0.2, 0.015), warm), vec3(1.0, 0.85, 0.5), core);
	ALPHA = max(warm, ink * 0.8);
}
