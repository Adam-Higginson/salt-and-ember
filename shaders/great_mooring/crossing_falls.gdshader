shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform float side = 1.0;
varying vec3 point;

void vertex() {
	// The lower edge spreads inward as the water breaks into spray.
	float drop = clamp((9.5 - VERTEX.y) / 17.0, 0.0, 1.0);
	float lip = sin(VERTEX.x * 2.3 + side) * 0.18 + sin(VERTEX.x * 4.5) * 0.09;
	VERTEX.z += drop * (1.8 + lip) + lip;
	VERTEX.x += lip * 0.34 + sin(VERTEX.y * 1.6 + TIME * 2.3) * 0.042;
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float y = point.y;
	float u = point.z + 4.0 * side + y * 0.12 + 0.09 * sin(y * 0.63 + side);
	float t = TIME;
	float current = texture(wash, vec2(u * 0.042, y * 0.006 + t * 0.026)).r;
	float ripple = texture(wash, vec2(u * 0.17 + current * 0.08, y * 0.026 + t * 0.13)).r;
	float lace = texture(wash, vec2(u * 0.53 + ripple * 0.09, y * 0.083 + t * 0.49)).r;
	float bead = texture(wash, vec2(u * 1.44, y * 0.52 - t * 0.49)).r;
	float spray = 1.0 - smoothstep(-5.2, 1.25, y + (ripple - 0.5) * 3.6);
	float stream = current * 0.42 + ripple * 0.34 + lace * 0.24;
	float foam = smoothstep(0.59, 0.9, stream + spray * 0.23 + (bead - 0.5) * 0.1);
	vec3 water = mix(vec3(0.004, 0.048, 0.076), vec3(0.035, 0.23, 0.27),
			smoothstep(0.28, 0.75, stream));
	water += spray * vec3(0.02, 0.095, 0.16);
	ALBEDO = water + foam * vec3(0.58, 0.74, 0.76);
}
