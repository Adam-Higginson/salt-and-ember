shader_type spatial;
render_mode cull_disabled;

uniform float sun_bleached = 0.0;
uniform float radius = 0.038;
uniform bool moving = false;
uniform vec3 centres[17];
uniform vec3 side;

void vertex() {
	if (moving) {
		int i = int(round(VERTEX.x));
		vec3 axis = normalize(centres[min(i + 1, 16)] - centres[max(i - 1, 0)]);
		vec3 up = normalize(cross(side, axis));
		NORMAL = up * VERTEX.y + cross(axis, up) * VERTEX.z;
		VERTEX = centres[i] + NORMAL * radius;
	}
}

void fragment() {
	// Three strands, with fine fibres following the twist of each strand.
	float phase = TAU * (UV.y * 3.0 - UV.x * 18.0);
	float detail = 1.0 - smoothstep(1.0, 4.0, fwidth(phase));
	float crown = mix(0.6, smoothstep(-1.0, 0.55, cos(phase)), detail);
	float fibre = sin(phase * 6.0) * (1.0 - smoothstep(0.08, 0.6, fwidth(phase)));
	ALBEDO = mix(vec3(0.15, 0.069, 0.027), vec3(0.56, 0.335, 0.15), crown);
	ALBEDO *= 1.0 + fibre * 0.1;
	ALBEDO *= 1.0 + sun_bleached * vec3(0.37, 0.47, 0.58);
	EMISSION = ALBEDO * sun_bleached * 0.12;
	ROUGHNESS = 0.94;
}
