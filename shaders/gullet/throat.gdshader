shader_type spatial;
render_mode cull_disabled;
// Down its throat: wet rings going back and back to one cold light. v is metres from the lip.
uniform float lit : hint_range(0.0, 4.0) = 1.0;
uniform float depth = 15.0;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;

void fragment() {
	// The model file counts v from the other end.
	float far = clamp((1.0 - UV.y) / depth, 0.0, 1.0);
	float n = texture(grain, UV * vec2(4.0, 0.3)).r;
	ALBEDO = mix(vec3(0.03, 0.045, 0.055), vec3(0.09, 0.12, 0.14), n) * (1.0 - far * 0.5);
	ROUGHNESS = 0.35;
	// The side of each ring that looks back at the light.
	float back = clamp(-dot(NORMAL, normalize((VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz)) + 0.35, 0.0, 1.0);
	EMISSION = vec3(0.07, 0.42, 0.5) * lit * (pow(far, 2.6) * 1.1 + 0.02) * (0.3 + back) * (0.6 + n * 0.8);
	// From outside, through a gap by the arch, it is only dark.
	if (!FRONT_FACING) {
		ALBEDO = vec3(0.01, 0.015, 0.02);
		EMISSION = vec3(0.0);
	}
}
