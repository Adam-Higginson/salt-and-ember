shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Two depths, behind the iron and in the shaft below the jaws.
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform float density;

void fragment() {
	vec2 drift = TIME * vec2(0.003, 0.016);
	float curl = texture(brush, UV * vec2(0.42, 0.26) + drift).r;
	float smoke = texture(brush, UV * vec2(1.6, 0.69) + drift * 1.64 + curl * 0.06).r;
	float filaments = texture(brush, UV * vec2(3.1, 1.72) + drift * 2.4 + smoke * 0.086).r;
	float mask = length((UV - vec2(0.5, 0.63)) * vec2(1.98, 1.6));
	float shape = 1.0 - smoothstep(0.08, 0.99, mask);
	float cloud = 0.38 * smoke + 0.42 * curl + 0.2 * filaments;
	float heat = smoothstep(0.06, 0.99, shape * (0.59 + 0.9 * cloud));
	ALBEDO = mix(vec3(0.005, 0.067, 0.102), vec3(0.014, 0.51, 0.53), heat) * (0.58 + cloud);
	ALPHA = clamp((0.45 + cloud) * density * shape * 1.34, 0.0, 0.96);
}
