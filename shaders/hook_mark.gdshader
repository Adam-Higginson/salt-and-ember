shader_type spatial;
// Where the hook will catch (#873): an ember in a brass ring, always facing you,
// the same size on screen however far off, and never hidden.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_test_disabled;

uniform vec3 ember : source_color = vec3(1.0, 0.42, 0.06);
uniform float size = 0.075;
// 1 when it will hold there, 0 for an empty ring.
uniform float holds = 1.0;
// The claws' own marks (#1141), all off for the hook: a ring in four pieces, a peak over
// it, and a stroke through it.
uniform float broken = 0.0;
uniform float peak = 0.0;
uniform float struck = 0.0;

const float ROOM = 1.5;

void vertex() {
	vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	middle.xy += VERTEX.xy * size * ROOM * -middle.z;
	POSITION = PROJECTION_MATRIX * middle;
}

float band(float at, float from, float to) {
	return smoothstep(from - 0.05, from + 0.05, at) * (1.0 - smoothstep(to - 0.05, to + 0.05, at));
}

void fragment() {
	// Drawn a third smaller in its square, to leave room for the peak.
	vec2 spot = (UV * 2.0 - 1.0) * ROOM;
	float at = length(spot);
	float core = (1.0 - smoothstep(0.24, 0.34, at)) * holds;
	float ring = band(at, 0.58, 0.8);
	float ink = max((1.0 - smoothstep(0.38, 0.46, at)) * holds, band(at, 0.48, 0.92));
	float gap = mix(1.0, smoothstep(0.1, 0.18, min(abs(spot.x), abs(spot.y))), broken);
	ring *= gap;
	ink = max((1.0 - smoothstep(0.38, 0.46, at)) * holds, band(at, 0.48, 0.92) * mix(1.0, smoothstep(0.02, 0.1, min(abs(spot.x), abs(spot.y))), broken));
	// How far below the point of the peak, measured down its sides.
	float down = spot.y + 1.36 - abs(spot.x) * 0.75;
	float sides = 1.0 - smoothstep(0.4, 0.46, abs(spot.x));
	ring = max(ring, band(down, 0.05, 0.23) * sides * peak);
	ink = max(ink, band(down, -0.04, 0.32) * (1.0 - smoothstep(0.48, 0.54, abs(spot.x))) * peak);
	float stroke = abs(spot.x + spot.y) * 0.7071;
	float along = 1.0 - smoothstep(0.86, 0.92, at);
	ring = max(ring, (1.0 - smoothstep(0.05, 0.1, stroke)) * along * struck);
	ink = max(ink, (1.0 - smoothstep(0.14, 0.2, stroke)) * along * struck);
	// A pin prick, so an empty ring still says exactly where.
	float pin = 1.0 - smoothstep(0.06, 0.12, at);
	vec3 light = mix(ember, vec3(1.0, 0.92, 0.7), 1.0 - smoothstep(0.0, 0.2, at));
	ALBEDO = mix(mix(vec3(0.01, 0.007, 0.012), mix(vec3(0.42, 0.38, 0.34), vec3(0.62, 0.32, 0.12), holds), max(ring, pin)), light, core);
	ALPHA = max(max(core, max(ring, pin)), ink * 0.85) * mix(0.75, 1.0, holds);
}
