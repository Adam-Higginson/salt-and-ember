shader_type spatial;
// The room behind an open cottage door, drawn on a flat pane over the painted door: walls, a
// boarded floor and firelight from one side, with real parallax as you walk past.
render_mode unshaded, shadows_disabled, fog_disabled;

uniform vec2 opening = vec2(1.08, 2.1);
// How far the fire and the lamps are lit, 0 a shady room by day to 1 at night.
uniform float lit : hint_range(0.0, 1.0) = 1.0;
// How far back the pane counts as being, in metres, so somebody in the doorway is drawn whole.
uniform float set_back = 1.6;
uniform vec3 room = vec3(3.4, 2.5, 3.0);
uniform vec3 plaster : source_color = vec3(0.72, 0.52, 0.36);
uniform vec3 boards : source_color = vec3(0.40, 0.23, 0.14);

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	// The room runs back from the pane, its floor at the foot of the opening.
	vec3 low = vec3(-room.x * 0.62, -opening.y * 0.5, -room.z);
	vec3 high = vec3(room.x * 0.38, room.y - opening.y * 0.5, 0.0);
	vec3 dir = normalize(way);
	dir.z = min(dir.z, -0.02);
	vec3 reach = (mix(low, high, step(0.0, dir)) - at) / (dir + vec3(1e-5));
	float hit = min(reach.x, min(reach.y, reach.z));
	vec3 spot = at + dir * hit;
	bool is_floor = hit == reach.y && dir.y < 0.0;
	vec3 tint = plaster;
	if (is_floor) {
		tint = boards * (0.82 + 0.18 * step(0.06, fract(spot.x * 4.0)));
	} else if (hit == reach.y) {
		tint = boards * 0.7;
	} else if (hit == reach.z) {
		// A dresser against the back wall.
		float dresser = step(abs(spot.x + 0.35), 0.62) * step(spot.y, 0.72);
		float shelf = step(0.09, fract(spot.y * 2.6));
		tint = mix(tint, boards * (0.55 + 0.4 * shelf), dresser);
	}
	// Painted in soft patches, like the walls outside.
	tint *= 0.93 + 0.07 * sin(spot.x * 9.0 + sin(spot.y * 7.0) * 1.7) * sin(spot.z * 6.0);
	vec3 fire = vec3(low.x + 0.3, low.y + 0.55, -1.7);
	float near = 1.0 / (1.0 + 0.62 * dot(spot - fire, spot - fire));
	float waver = 1.0 + 0.05 * sin(TIME * 7.3) * sin(TIME * 3.1);
	vec3 warm = vec3(1.0, 0.58, 0.25) * (0.30 + 1.9 * near) * waver;
	vec3 shady = vec3(0.30, 0.27, 0.30) * (0.5 + 0.9 * smoothstep(-room.z, 0.0, spot.z));
	// Darker overhead and down the jambs, so it is a room to look into and not a lit card.
	float high_up = smoothstep(-0.15, 0.4, at.y / opening.y);
	float jamb = smoothstep(0.3, 0.5, abs(at.x) / opening.x);
	warm *= mix(1.0, 0.2, high_up) * mix(1.0, 0.6, jamb);
	vec3 along = normalize(VERTEX);
	vec4 there = PROJECTION_MATRIX * vec4(
			VERTEX + along * set_back / max(-dir.z, 0.3), 1.0);
	DEPTH = there.z / there.w;
	ALBEDO = tint * mix(shady + warm * 0.16, warm, lit);
}
