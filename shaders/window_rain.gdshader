shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Rain running down the outside of a pane, seen from the room (#834).

uniform float brightness = 0.25;
uniform vec2 pane = vec2(1.0, 1.0);

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// One sheet of drops, each sliding down its own lane and dragging a trail.
float sheet(vec2 at, float lanes, float seed) {
	float lane = floor(at.x * lanes);
	float r = hash(lane + seed);
	float wander = sin(at.y * 13.0 + r * 40.0) * 0.16;
	float x = fract(at.x * lanes) - 0.5 + wander;
	// It sticks, then runs.
	float t = TIME * (0.10 + 0.22 * r) + r * 9.0;
	float fall = fract(t + 0.10 * sin(t * 17.0));
	float gap = at.y - fall * 1.5 + 0.25;
	float thin = 0.09 + 0.1 * r;
	float head = smoothstep(thin * 1.6, 0.0, length(vec2(x, gap * lanes * 0.55)));
	float trail = smoothstep(thin * 0.6, 0.0, abs(x)) * smoothstep(-0.55, 0.0, gap)
			* step(gap, 0.0) * 0.35;
	return (head + trail) * step(0.35, hash(lane * 3.7 + seed));
}

void fragment() {
	vec2 at = UV * pane;
	float water = sheet(at, 17.0, 1.0) + 0.7 * sheet(at + 0.31, 31.0, 7.0);
	ALBEDO = vec3(0.62, 0.76, 1.0) * water * brightness;
}
