shader_type spatial;
render_mode cull_disabled;

void fragment() {
	// Three strands, with fine fibres following the twist of each strand.
	float phase = TAU * (UV.y * 3.0 - UV.x * 18.0);
	float crown = smoothstep(-1.0, 0.55, cos(phase));
	float fibre = sin(phase * 6.0) * (1.0 - smoothstep(0.08, 0.6, fwidth(phase)));
	ALBEDO = mix(vec3(0.15, 0.069, 0.027), vec3(0.56, 0.335, 0.15), crown);
	ALBEDO *= 1.0 + fibre * 0.1;
	ROUGHNESS = 0.94;
}
