// A streak of wind (see WindStreaks): a thin soft-white ribbon that draws
// itself along its path, curls, and fades out at both ends, the way a
// painted wind line does.
//
// The ribbon is a strip of points along the path; UV.x is how far along it
// each point is (0 to 1), UV.y is which side of the line it's on (-1 or 1),
// and NORMAL holds the path's direction there. The vertex function turns each
// point sideways to face the camera, so the line stays a line from any angle.
// A window slides along the path as `life` goes from 0 to 1: only the part of
// the ribbon inside it shows, thinning to nothing at both of its ends.

shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

// The streak's colour: soft white, a little warm.
uniform vec4 tint : source_color = vec4(1.0, 0.96, 0.88, 1.0);
// How wide the line is at its fullest, in metres.
uniform float width = 0.1;
// How much of the path shows at once, as a part of its length.
uniform float window_size = 0.5;
// Streaks drift round the camera, and one crossing the lens fogged the whole screen
// for a few frames. Nearer than this, in metres, there is none of it, and it is all
// there from the second distance on.
uniform float gone_within = 1.0;
uniform float whole_from = 3.0;
// How far through its life this streak is: 0 not yet drawn, 1 gone.
instance uniform float life : hint_range(0.0, 1.0) = 0.0;
// How solid the line is at its strongest.
instance uniform float opacity : hint_range(0.0, 1.0) = 0.5;

varying float shown;
varying float across;
varying float ahead;

float reveal(float along) {
	float head = life * (1.0 + window_size);
	float tail = head - window_size;
	float soft = window_size * 0.45;
	// The ribbon's own two ends thin away too, or it stops in a square cut once the
	// window has run off the end of it.
	float ends = smoothstep(0.0, 0.1, along) * (1.0 - smoothstep(0.85, 1.0, along));
	return ends * smoothstep(tail, tail + soft, along)
			* (1.0 - smoothstep(head - soft, head, along));
}

void vertex() {
	shown = reveal(UV.x);
	across = UV.y;
	vec3 point = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 along = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 side = cross(along, normalize(-point));
	side = length(side) > 0.001 ? normalize(side) : vec3(0.0, 1.0, 0.0);
	point += side * UV.y * width * shown;
	ahead = -point.z;
	POSITION = PROJECTION_MATRIX * vec4(point, 1.0);
}

void fragment() {
	float soft = 1.0 - across * across;
	ALBEDO = tint.rgb;
	ALPHA = shown * soft * opacity * tint.a * smoothstep(gone_within, whole_from, ahead);
}
