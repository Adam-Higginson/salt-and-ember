shader_type spatial;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec3 paint = texture(albedo_texture, UV).rgb;
	float paper = smoothstep(0.18, 0.64, dot(paint, vec3(0.3, 0.6, 0.1)));
	ALBEDO = mix(paint, paint * tint.rgb, paper);
	EMISSION = tint.rgb * paper * (0.46 + paint.g * 1.13);
	ROUGHNESS = 0.86;
}
