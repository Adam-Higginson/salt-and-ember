// The watch house's panes: you look in from the garden and out to sea from the desk. Once the
// lamps are lit each pane seen from outside holds some of the room's warmth, never evenly. The
// panes face out of doors, so the front of one is its outside.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;

// How much of the lamplight is in the glass, 0 by day.
uniform float glow : hint_range(0.0, 2.0) = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.61, 0.13);
uniform vec3 cool : source_color = vec3(0.62, 0.74, 0.86);
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float outside = FRONT_FACING ? 1.0 : 0.0;
	vec2 cell = floor(vec2(at.x * 3.1, at.y * 2.4));
	float own = fract(sin(dot(cell, vec2(12.98, 78.23))) * 43758.5);
	float wavy = sin(at.x * 31.0 + sin(at.y * 23.0 + own * 6.0) * 1.4) * 0.5 + 0.5;
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float lit = glow * outside * (0.75 + 0.3 * own);
	// From the jetty it is a lit window. Up close it is one you look in at.
	float far_off = smoothstep(5.0, 15.0, length(VERTEX));
	ALBEDO = cool * 0.25 * (1.0 - min(lit, 1.0));
	EMISSION = warm * lit * mix(1.3, 2.4, far_off);
	ALPHA = clamp(0.03 + 0.025 * wavy + edge * 0.25 + lit * mix(0.16, 0.6, far_off), 0.0, 0.8);
}
