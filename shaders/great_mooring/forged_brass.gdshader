shader_type spatial;

uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform float phase;
varying vec3 local;
varying float bore;

void vertex() {
	vec2 radial = normalize(VERTEX.xz);
	float a = atan(radial.y, radial.x);
	// A slightly drawn-out loop with shallow flats left by the hammer.
	float warp = 0.027 * sin(2.0 * a + phase) + 0.016 * sin(3.0 * a - phase);
	float dent = 0.009 * sin(9.0 * a + phase) - 0.006 * cos(15.0 * a);
	bore = -dot(NORMAL.xz, radial);
	VERTEX.xz += radial * warp;
	VERTEX += NORMAL * (dent + 0.013 * sin(5.0 * a + phase));
	local = VERTEX;
}

void fragment() {
	vec2 p = local.xz + vec2(local.y * 0.41, phase);
	float blotch = texture(wash, p * 0.16).r;
	float grain = texture(wash, p * 1.75).r;
	float pits = texture(wash, p * 6.0).r;
	float rub = smoothstep(0.12, 0.88, bore);
	float oxide = smoothstep(0.49, 0.82, blotch + (grain - 0.5) * 0.36 - rub * 0.08);
	float patina = smoothstep(0.64, 0.79, grain + (pits - 0.5) * 0.6) * oxide;
	vec3 gold = mix(vec3(0.74, 0.32, 0.056), vec3(1.0, 0.48, 0.14), rub);
	vec3 aged = mix(vec3(0.24, 0.082, 0.024), vec3(0.05, 0.16, 0.13), patina);
	ALBEDO = mix(gold, aged, oxide) * (0.79 + grain * 0.32);
	METALLIC = mix(0.54, 0.17, oxide);
	ROUGHNESS = mix(0.48 - rub * 0.035, 0.71, oxide);
	vec3 r = reflect(-VIEW, NORMAL);
	float glint = smoothstep(0.66, 0.95, abs(r.y) + (grain - 0.5) * 0.27);
	EMISSION = vec3(0.53, 0.24, 0.054) * (0.19 + 0.62 * glint + 0.17 * rub)
			* (1.0 - oxide * 0.89);
}
