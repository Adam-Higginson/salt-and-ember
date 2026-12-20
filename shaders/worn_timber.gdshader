shader_type spatial;

// The long UV axis follows each cut of timber. The atlas packs tangent-space
// normal XY in red/green and the painted value in blue, all linear data.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying float centre;

void vertex() {
	centre = abs(VERTEX.z);
}

void fragment() {
	vec3 wood = texture(grain, UV).rgb;
	float timber = step(0.0, UV.x);
	float worn = step(5.0, UV.x) * (1.0 - smoothstep(0.12, 0.73, centre));
	float cut = wood.b - 0.53;
	vec3 pigment = COLOR.rgb;
	vec3 fade = mix(vec3(1.0), vec3(1.22, 1.31, 1.44), worn);
	ALBEDO = pigment * fade * (1.0 + cut * (1.21 - 0.39 * worn) * timber);
	NORMAL_MAP = vec3(wood.rg, 1.0);
	NORMAL_MAP_DEPTH = timber * (0.78 - 0.31 * worn);
	ROUGHNESS = clamp(0.89 - 0.19 * worn - cut * 0.23 * timber, 0.58, 1.0);
	SPECULAR = 0.18;
}
