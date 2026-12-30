shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Foam running out over black water, laid on with a dry brush: soft at both edges, broken
// along its length, gone well before it stops.

uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform vec4 colour : source_color = vec4(0.56, 0.78, 0.82, 1.0);
// 0 just begun, 1 spent. WaterSplash sets it.
uniform float spread = 0.0;

float band(float out_here, float middle, float wide) {
	return smoothstep(wide, 0.0, abs(out_here - middle));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float out_here = length(p);
	float turn = atan(p.y, p.x) / TAU;
	float dabs = texture(brush, vec2(turn * 3.0, out_here * 0.6 - spread * 0.3)).r;
	float drift = texture(brush, p * 0.35 + spread * 0.05).r;
	float middle = mix(0.08, 0.8, 1.0 - pow(1.0 - spread, 1.7)) + (drift - 0.5) * 0.12;
	float foam = band(out_here, middle, mix(0.1, 0.17, spread))
			+ 0.45 * band(out_here, middle * 0.62, 0.12) * (1.0 - spread);
	foam *= smoothstep(0.34 + 0.24 * spread, 0.72, dabs + 0.18);
	float churn = smoothstep(middle, 0.0, out_here) * dabs * max(1.0 - spread * 2.4, 0.0) * 0.6;
	ALBEDO = colour.rgb;
	ALPHA = clamp(foam + churn, 0.0, 1.0) * 0.55 * pow(max(1.0 - spread, 0.0), 1.2)
			* step(0.001, spread) * smoothstep(1.0, 0.86, out_here);
}
