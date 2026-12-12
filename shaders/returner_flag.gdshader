shader_type spatial;
render_mode cull_disabled;

uniform float length_m = 30.0;
varying vec2 cloth;

void vertex() {
	// FarShip's untextured pennant is centred on the local XY plane.
	cloth = VERTEX.xy / (length_m * 0.035);
}

void fragment() {
	vec2 arch = cloth * vec2(1.5 / 2.7, 1.0);
	arch.y = max(0.0, arch.y + 0.02);
	float distance_to_band = abs(length(arch) - 0.30) - 0.075;
	float edge = max(0.001, fwidth(distance_to_band));
	float stripe = 1.0 - smoothstep(-edge, edge, distance_to_band);
	ALBEDO = mix(vec3(0.01, 0.085, 0.26), vec3(1.0, 0.96, 0.82), stripe);
	EMISSION = ALBEDO * 0.45;
	ROUGHNESS = 1.0;
}
