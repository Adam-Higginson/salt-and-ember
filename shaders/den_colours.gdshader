// Reclaimed sailcloth, with the twins' stitched emblem picked out in cream.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D emblem : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D canvas : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec4 dye = texture(emblem, UV);
	vec2 weave = UV * vec2(1.56, 1.0) + vec2(0.0, 0.126);
	vec3 fibre = texture(canvas, weave).rgb;
	float raised = smoothstep(0.28, 0.72, dye.r);
	float worn = smoothstep(0.50, 0.68, fibre.r) * 0.24 + fibre.b * 0.42;
	vec3 pigment = mix(dye.rgb, vec3(0.32, 0.51, 0.42), worn * (1.0 - raised));
	pigment *= 0.65 + 0.72 * fibre.r;
	ALBEDO = pigment * COLOR.rgb;
	ALPHA = dye.a;
	ALPHA_SCISSOR_THRESHOLD = 0.48;
	NORMAL_MAP = texture(relief, weave).rgb;
	NORMAL_MAP_DEPTH = 0.86;
	ROUGHNESS = 0.94;
	SPECULAR = 0.18;
	BACKLIGHT = pigment * 0.52;
	EMISSION = pigment * 0.19;
}
