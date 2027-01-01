shader_type spatial;
// The feelers: slick, violet-grey, with the sheen of something that has never been in daylight.
// u runs round them and v along them, in metres.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D cells : repeat_enable, filter_linear_mipmap;
uniform float raw = 0.0;

void fragment() {
	float n = texture(grain, UV * vec2(1.0, 0.11)).r;
	float fine = texture(grain, UV * vec2(3.0, 0.6)).r;
	float spots = smoothstep(0.14, 0.02, texture(cells, UV * vec2(1.0, 0.16)).r) * smoothstep(0.45, 0.65, n);
	vec3 skin = mix(vec3(0.1, 0.1, 0.16), vec3(0.34, 0.31, 0.42), n * 0.7 + fine * 0.3);
	// Ringed, faintly.
	skin *= 0.86 + 0.14 * sin(UV.y * 22.0 + n * 3.0);
	skin = mix(skin, mix(vec3(0.07, 0.025, 0.045), vec3(0.27, 0.11, 0.15), fine * 0.6 + n * 0.4), raw);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = skin;
	ROUGHNESS = 0.24 + fine * 0.2;
	SPECULAR = 0.6;
	EMISSION = vec3(0.16, 0.55, 0.62) * (spots * 0.14 * (1.0 - raw) + edge * 0.16)
			+ raw * vec3(0.2, 0.03, 0.05) * (0.14 + 0.1 * sin(TIME * 2.6 - UV.y * 3.0));
}
