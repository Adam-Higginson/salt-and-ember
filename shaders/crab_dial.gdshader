shader_type spatial;
// The dial over the test beach's crab (#873): a ring that runs down.
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float out_from = length(at);
	float edge = fwidth(out_from);
	float ring = smoothstep(0.45 - edge, 0.45, out_from) - smoothstep(0.92, 0.92 + edge, out_from);
	float disc = 1.0 - smoothstep(1.0 - edge, 1.0, out_from);
	// Runs down clockwise from the top.
	float round_it = fract(atan(at.x, -at.y) / TAU + 1.0);
	float lit = ring * step(1.0 - fill, round_it);
	ALBEDO = mix(vec3(0.01, 0.012, 0.02), tint.rgb, lit);
	ALPHA = max(disc * 0.85, lit);
}
