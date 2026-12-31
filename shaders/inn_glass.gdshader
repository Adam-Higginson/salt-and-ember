// The Needle & Net's old glass (#1154). It is a real window: you see out over the sea from the
// tables and in at the tables from the quay. Seen from outside once the lamps are lit, each pane
// also holds some of the room's warm light, never evenly, thickest low down where the lamps are.
// No highlights: a lamp near the glass slid over it as a white ball when you walked past.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;

// How much of the lamplight is in the glass, 0 by day.
uniform float glow : hint_range(0.0, 2.0) = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.61, 0.11);
uniform vec3 cool : source_color = vec3(0.62, 0.74, 0.86);
varying vec3 at;
varying vec3 out_there;

void vertex() {
	at = VERTEX;
	// Seaward is -Z in the house's own space.
	out_there = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	float outside = step(out_there.z, at.z);
	vec2 cell = floor(vec2((at.x + at.z) * 3.0, at.y * 2.05));
	float own = fract(sin(dot(cell, vec2(12.98, 78.23))) * 43758.5);
	float wavy = sin(at.x * 31.0 + sin(at.y * 23.0 + own * 6.0) * 1.4) * 0.5 + 0.5;
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float lit = glow * outside * (0.75 + 0.3 * own);
	ALBEDO = cool * 0.25 * (1.0 - min(lit, 1.0));
	// From the water it is a lit window. Up close it is one you look in at.
	float far_off = smoothstep(5.0, 13.0, length(VERTEX));
	// The bay is brightest round the lamp on its table, and dims towards its corners.
	vec2 off = (vec2(at.x, at.y) - vec2(-0.5, 1.25)) * vec2(0.8, 1.15);
	float spot = mix(1.0, 0.62 + 1.5 * exp(-2.6 * dot(off, off)), far_off);
	EMISSION = warm * lit * mix(1.7, 2.8, far_off) * spot;
	ALPHA = clamp(0.035 + 0.025 * wavy + edge * 0.3 + lit * mix(0.17, 0.34, far_off), 0.0, 0.6);
}
