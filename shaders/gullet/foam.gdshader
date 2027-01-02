shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
// Foam lying on the water round whatever stands in it: broken rings with scalloped edges, drifting
// outwards. Laid on a flat sheet whose middle is hidden by what it goes round.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D cells : repeat_enable, filter_linear_mipmap;
// Where the foam begins, as a share of the way out.
uniform float inner : hint_range(0.0, 1.0) = 0.62;
// 0 still water, 1 churned white.
uniform float much : hint_range(0.0, 1.0) = 0.0;
// On: nothing hides the middle, so that is broken up as well.
uniform float bare : hint_range(0.0, 1.0) = 0.0;
uniform float lights : hint_range(0.0, 1.0) = 1.0;
uniform vec3 tint : source_color = vec3(0.812, 0.894, 0.918);
varying vec2 on;

void vertex() {
	on = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float wander = texture(grain, on * 0.045).r - 0.5;
	float out_by = length(at) + wander * 0.22;
	float run = (out_by - inner) / (1.0 - inner);
	// Three rings, each breaking up as it goes.
	float ring = fract(run * 2.6 - TIME * 0.16);
	float lace = texture(cells, on * 0.21 + wander).r;
	float scallop = smoothstep(0.34, 0.0, abs(ring - 0.45 + (lace - 0.25) * 0.9));
	float web = smoothstep(0.1, 0.02, lace) * 0.55;
	float near = smoothstep(0.34, 0.0, run);
	float spun = texture(grain, on * 0.62 + vec2(wander, TIME * 0.3)).r;
	near *= mix(1.0, smoothstep(0.4, 0.62, spun + (0.3 - lace) * 0.3), bare);
	float foam = max(max(scallop, web) * mix(0.85, 0.5, run), near * smoothstep(0.02, 0.12, lace + near * 0.16));
	ALBEDO = tint * mix(0.6, 1.0, foam);
	EMISSION = tint * 0.05 * foam * lights;
	ROUGHNESS = 0.9;
	// Thin at its edges and broken by what is under it, not painted on.
	foam *= mix(0.45, 1.0, texture(grain, on * 0.19 + 0.4).r * 1.5 - 0.2);
	ALPHA = clamp(foam, 0.0, 0.9) * much * smoothstep(1.0, 0.5, run) * smoothstep(-0.5, -0.1, run);
}
