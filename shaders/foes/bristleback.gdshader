shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
instance uniform float alert : hint_range(0, 1);

// Keep the wet glints on blue armour, the amber on the eyes and the kelp matte.
void fragment() {
	vec3 ink = texture(paint, UV).rgb;
	float plate = smoothstep(0.002, 0.048, ink.b - ink.r);
	float gold = smoothstep(0.4, 0.87, ink.r) * smoothstep(0.13, 0.39, ink.g)
			* (1.0 - smoothstep(0.09, 0.3, ink.b));
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = ink;
	ROUGHNESS = mix(0.86, 0.36, plate);
	SPECULAR = mix(0.13, 0.46, plate);
	EMISSION = ink * (0.2 + gold * (0.38 + alert * 1.6))
			+ edge * plate * vec3(0.08, 0.18, 0.24);
}
