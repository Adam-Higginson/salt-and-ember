shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D feathers : source_color, filter_linear_mipmap_anisotropic;

void fragment() {
	vec3 plumage = texture(feathers, UV).rgb;
	float value = dot(plumage, vec3(.3,.6,.1));
	float white = smoothstep(.08,.56,value);
	ALBEDO = mix(plumage, vec3(1.,.97,.9), .15*white);
	ROUGHNESS = .85;
}

void light() {
	float face = max(dot(NORMAL, LIGHT), 0.);
	float sky = (INV_VIEW_MATRIX * vec4(NORMAL, 0.)).y;
	float bounce = LIGHT_IS_DIRECTIONAL ? .22 + .08 * sky : 0.;
	DIFFUSE_LIGHT += LIGHT_COLOR * (face * ATTENUATION + bounce * vec3(1.,.98,.94)) / PI;
}
