shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform bool pool = false;
varying vec3 point;
varying float height;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = VERTEX.y / 4.28 + 0.5;
}

void fragment() {
	// Long ribbons of green water break into white spray at the stone sill.
	float u = point.x + point.z * 0.6;
	float y = point.y;
	float spread = point.z + 3.84;
	if (pool) {
		y = -spread;
		u += sin(spread * 8.0 + point.x * 9.0 + TIME * 3.5) * 0.044;
	}
	float t = TIME;
	float sheet = texture(wash, vec2(u * 0.23, y * 0.013 + t * 0.033)).r;
	float silk = texture(wash, vec2(u * 0.71 + sheet * 0.07, y * 0.046 + t * 0.18)).r;
	float thread = texture(wash, vec2(u * 1.56 + silk * 0.045, y * 0.12 + t * 0.52)).r;
	float froth = texture(wash, vec2(u * 0.49, y * 0.4 - t * 0.23)).r;
	float impact = 1.0 - smoothstep(0.02, 0.20, height + (froth - 0.5) * 0.21);
	if (pool) {
		impact = 1.0 - smoothstep(0.0, 1.28, spread + (froth - 0.5) * 0.69);
		silk = texture(wash, point.xz * vec2(0.37, 0.69) - vec2(0.0, t * 0.52)).r;
	}
	float foam = smoothstep(0.66, 1.04, silk * 0.46 + thread * 0.54 + impact * 0.36);
	vec3 deep = vec3(0.003, 0.085, 0.087);
	vec3 water = mix(deep, vec3(0.018, 0.32, 0.31), sheet * 1.18 + silk * 0.28 - 0.21);
	water *= 0.58 + smoothstep(0.0, 0.85, 1.0 - height) * 0.66;
	if (pool) {
		water *= 0.67;
		foam += smoothstep(0.56, 0.89, silk + impact * 0.19) * 0.63;
	}
	ALBEDO = water + vec3(0.6, 0.93, 1.0) * (foam + impact * 0.12);
}
