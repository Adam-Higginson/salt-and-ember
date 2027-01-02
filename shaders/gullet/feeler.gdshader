shader_type spatial;
// The feelers: slick, violet-grey, with the sheen of something that has never been in daylight.
// u runs round them and v along them, in metres.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D cells : repeat_enable, filter_linear_mipmap;
uniform float raw = 0.0;

void fragment() {
	float n = texture(grain, UV * vec2(1.0, 0.11)).r;
	float fine = texture(grain, UV * vec2(3.0, 0.6)).r;
	float spots = smoothstep(0.14, 0.02, texture(cells, UV * vec2(1.0, 0.16)).r) * smoothstep(0.45, 0.65, n);
	vec3 skin = mix(vec3(0.075, 0.06, 0.125), vec3(0.31, 0.25, 0.4), smoothstep(0.3, 0.68, n * 0.7 + fine * 0.3));
	// Blotches with a hard edge, as an octopus has, and a pale belly set with suckers.
	skin = mix(skin, vec3(0.05, 0.035, 0.085), smoothstep(0.5, 0.56, texture(grain, UV * vec2(2.0, 0.28) + 0.31).r) * 0.75);
	float under = smoothstep(0.25, 0.75, -(INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y) * (1.0 - raw);
	vec2 cup = (fract(vec2(UV.x * 10.0, UV.y * 2.6)) - 0.5) * 2.0;
	float rim = smoothstep(0.34, 0.16, abs(length(cup) - 0.56));
	skin = mix(skin, vec3(0.27, 0.235, 0.28) * (0.7 + 0.5 * rim), under);
	// Ringed, faintly.
	skin *= 0.86 + 0.14 * sin(UV.y * 22.0 + n * 3.0);
	skin = mix(skin, mix(vec3(0.035, 0.012, 0.022), vec3(0.17, 0.055, 0.075), fine * 0.6 + n * 0.4), raw);
	// Fibres, wet, with dark between them.
	float fibre = texture(cells, vec2(UV.x * 2.6 + n * 0.5, UV.y * 0.42 + fine * 0.05)).r;
	skin = mix(skin, mix(vec3(0.02, 0.008, 0.014), vec3(0.092, 0.04, 0.054) * (0.6 + 0.8 * fine), smoothstep(0.0, 0.42, fibre)), raw);
	// A wound is darkest round its edge, where it goes in under the stone.
	float deep = smoothstep(1.0, 0.35, length(UV - 0.5) * 2.0 + (n - 0.5) * 1.3 + (fine - 0.5) * 0.5);
	skin *= mix(1.0, 0.25 + 0.75 * deep, raw);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = skin;
	// Gone in a fine grid close to the lens, rather than over whoever you are playing.
	float close = length(VERTEX);
	float grid = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (grid > smoothstep(1.0, 2.5, close) + 0.02) {
		discard;
	}
	ROUGHNESS = mix(0.48 + fine * 0.14, 0.5, raw);
	SPECULAR = 0.35;
	EMISSION = vec3(0.16, 0.55, 0.62) * (spots * 0.14 * (1.0 - raw) + edge * 0.05)
			+ raw * deep * vec3(0.12, 0.018, 0.03) * (0.05 + 0.04 * sin(TIME * 2.6 - UV.y * 3.0));
}
