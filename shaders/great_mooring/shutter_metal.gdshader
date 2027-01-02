shader_type spatial;

uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform bool iron = false;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = vec2(local.y + local.x * 0.22, local.z + local.x * 0.72);
	float grain = texture(wash, p * 2.85).r;
	float pit = texture(wash, p * 14.6).r;
	float rim = 1.0 - abs(dot(VIEW, NORMAL));
	float rubbed = 1.0 - smoothstep(0.21, 0.42, abs(local.y));
	float oxide = smoothstep(0.44, 0.75, grain + 0.16 * pit - 0.12 * rubbed);
	vec3 brass = mix(vec3(0.51, 0.235, 0.044), vec3(0.11, 0.042, 0.014), oxide);
	vec3 dark = mix(vec3(0.035, 0.042, 0.049), vec3(0.11, 0.054, 0.02), oxide);
	ALBEDO = (iron ? dark : brass) * (0.71 + 0.46 * pit);
	METALLIC = 0.67 - 0.22 * oxide;
	ROUGHNESS = 0.36 + 0.23 * oxide + 0.08 * pit;
	EMISSION = (iron ? dark : brass) * (0.075 + rim * rim * 0.29);
}
