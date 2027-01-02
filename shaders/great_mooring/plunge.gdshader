shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
varying vec3 point;

void vertex() {
	float drop = UV.y;
	VERTEX.y += (1.0 - drop) * (0.032 * sin(VERTEX.x * 13.0) + 0.014 * sin(TIME * 7.0 + VERTEX.x * 31.0));
	float side = smoothstep(0.32, 0.5, abs(UV.x - 0.5));
	VERTEX.x += side * (sin(drop * 44.0 + TIME * 7.1) * 0.047 + sin(drop * 92.0) * 0.025);
	float rim = sin(VERTEX.x * 13.0) + 0.45 * sin(VERTEX.x * 31.0);
	VERTEX.x += drop * (rim * 0.064 + sin(drop * 21.0 + TIME * 4.0) * 0.018);
	VERTEX.x *= 1.0 + drop * drop * 0.16;
	VERTEX.z += sqrt(drop) * 0.59 + rim * 0.045 + 0.02 * sin(TIME * 5.0 + drop * 12.0);
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float x = point.x + 0.014 * sin(point.y * 2.3 + TIME);
	float y = point.y;
	float flow = y * 0.048 + TIME * 0.28;
	float band = texture(wash, vec2(x * 0.11, flow * 0.13)).r;
	float thread = texture(wash, vec2(x * 0.71 + band * 0.066, flow)).r;
	float lace = texture(wash, vec2(x * 2.04, flow * 2.15)).r;
	float break_up = texture(wash, vec2(x * 1.3, flow * 5.1)).r;
	float jet = band * 0.26 + thread * 0.4 + lace * 0.21 + break_up * 0.13;
	// A few separated streams at the outer edges of the spill.
	float edge = smoothstep(0.39, 0.5, abs(UV.x - 0.5));
	if (jet + 0.085 * sin(220.0 * UV.x) < 0.54 * edge && y > 0.08) {
		discard;
	}
	float froth = 1.0 - smoothstep(-0.15, 1.25, y + thread - 0.5);
	float light = smoothstep(0.535, 0.821, jet + froth * 0.24 + pow(1.0 - UV.y, 45.0) * 0.2);
	ALBEDO = mix(vec3(0.008, 0.052, 0.089), vec3(0.07, 0.23, 0.32), jet * jet);
	ALBEDO += vec3(0.61, 0.77, 0.79) * light;
}
