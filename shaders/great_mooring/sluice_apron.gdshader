shader_type spatial;
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
varying vec2 cloth;

void vertex() {
	cloth = VERTEX.xy + vec2(MODEL_MATRIX[3].x, 0.0);
}

void fragment() {
	float crease = texture(wash, cloth * vec2(0.67, 0.034)).r;
	float weave = texture(wash, cloth * 3.1).r;
	float edge = smoothstep(0.53, 0.61, abs(cloth.y));
	float damp = smoothstep(0.16, 0.61, -cloth.y + (crease - 0.5) * 0.32);
	ALBEDO = mix(vec3(0.17, 0.15, 0.104), vec3(0.064, 0.077, 0.055), damp)
			* (0.46 + 0.71 * crease + 0.34 * weave) * (1.0 - 0.52 * edge);
	ROUGHNESS = 0.91;
}
