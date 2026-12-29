shader_type spatial;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
void fragment() {
	vec3 col = texture(paint, UV).rgb;
	float glass = smoothstep(0.24,0.55,col.r) * smoothstep(0.055,0.17,col.g);
	vec3 sky = mix(vec3(0.075,0.15,0.18),vec3(0.39,0.53,0.53),col.g);
	ALBEDO = mix(col * vec3(1.6,1.25,1.04), sky, glass);
	ROUGHNESS = mix(0.48,0.18,glass);
	METALLIC = 0.35 * (1.0-glass);
}
