// Small streaks of reflected sky, crescents and falling beads.
// UV.x spans the width, UV.y carries the falling glint or the drop height.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	vec2 p = UV;
	float edge = abs(p.x);
	float shine;
	float opacity;
	if (COLOR.r > 0.5) {
		// Fine highlights break along the ripple. Light catches only the crest.
		shine = 0.74 + 0.41 * cos(p.y);
		opacity = 0.47 + 0.39 * smoothstep(-0.3, 0.7, cos(p.y));
	} else if (COLOR.g > 0.5) {
		edge = length(p);
		shine = 0.08 + 0.65 * smoothstep(0.2, 0.9, edge)
				+ 1.8 * (1.0 - smoothstep(0.07, 0.48, length(p - vec2(-0.23, 0.28))));
		opacity = 0.83;
	} else {
		float glimmer = sin(p.y + p.x * 1.9) * 0.38 + 0.54;
		shine = 0.2 + 0.6 * edge + glimmer * (1.0 - smoothstep(0.0, 0.65, abs(p.x + 0.46)));
		opacity = 0.36 + 0.55 * edge + 0.17 * glimmer;
	}
	float feather = clamp(fwidth(edge), 0.15, 0.76);
	ALBEDO = mix(vec3(0.11, 0.46, 0.49), vec3(1.29, 1.38, 1.29), shine);
	ALPHA = COLOR.a * opacity * (1.0 - smoothstep(1.0 - feather, 1.0, edge));
}
