shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 uv = vec2(point.x + point.z * 0.73, point.y + point.x * 0.47 + point.z * 0.31);
	vec3 pigment = texture(stone, uv * vec2(0.31, 0.46)).rgb;
	float moss = smoothstep(0.0, 0.05, COLOR.g - COLOR.r);
	vec3 variation = clamp(pigment * 5.4, vec3(0.58), vec3(1.28));
	ALBEDO = COLOR.rgb * mix(variation, vec3(1.0), 0.77 * moss);
	ROUGHNESS = mix(0.52, 0.95, moss);
	SPECULAR = 0.24;
}
