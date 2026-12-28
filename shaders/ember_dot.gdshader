shader_type spatial;
// One ember of the arc a throw will follow (#873), always facing you. It heats from a
// dull coal to bright gold as the throw builds up (#1142).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;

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
	vec3 glow = mix(vec3(0.3, 0.035, 0.005), vec3(1.0, 0.55, 0.02), heat * heat);
	vec3 heart = mix(vec3(0.8, 0.22, 0.04), vec3(1.0, 0.95, 0.6), heat);
	vec3 lit = mix(mix(vec3(0.05, 0.012, 0.01), glow, warm), heart, core);
	ALBEDO = mix(lit, vec3(1.0, 0.98, 0.85), flash * warm);
	ALPHA = max(warm, ink * 0.8);
}
