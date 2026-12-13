shader_type spatial;
render_mode cull_disabled;

global uniform float wind_strength;
global uniform float wind_gust;
uniform bool streamer = false;
uniform float length_m = 30.0;
varying vec2 cloth;

void vertex() {
	// FarShip's untextured pennant is centred on the local XY plane.
	cloth = VERTEX.xy / (length_m * 0.035);
	if (streamer) {
		// Painted hulls use hull lengths, with the hoist at local Z zero.
		cloth = vec2((VERTEX.z - 0.06) * 28.0, VERTEX.y * 24.0);
		float gust = min(wind_strength, 1.45) * (0.55 + 0.45 * wind_gust);
		float phase = TIME * 2.4 + MODEL_MATRIX[3].x * 0.12 + VERTEX.y * 17.0;
		VERTEX.x += 0.024 * sin(phase * 2.9 - 8.6 * UV.x) * UV.x * gust;
		VERTEX.y += UV.x * (0.018 * sin(phase * 1.4 - 6.5 * UV.x) * gust - 0.018);
	}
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
