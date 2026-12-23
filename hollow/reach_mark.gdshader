// Where a blow that no pan can stop will land: the water shivers in broken rings, closing in
// as it gathers. A ring all round, or a lane.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec2 half_size = vec2(2.9);
uniform bool lane = false;
uniform float gathered : hint_range(0.0, 1.0) = 0.0;
uniform vec3 cold : source_color = vec3(0.42, 0.62, 0.8);

void fragment() {
	vec2 at = (UV * 2.0 - 1.0) * half_size;
	// How far inside the edge, in metres.
	float inside;
	float along;
	if (lane) {
		vec2 corner = abs(at) - half_size + 0.6;
		inside = 0.6 - length(max(corner, 0.0)) - min(max(corner.x, corner.y), 0.0);
		along = at.y;
	} else {
		inside = half_size.x - length(at);
		along = atan(at.y, at.x) * half_size.x;
	}
	float broken = 0.55 + 0.45 * sin(along * 5.0 + sin(along * 1.7 + TIME * 3.0) * 2.0 + TIME * 5.0);
	float rim = smoothstep(0.0, 0.03, inside) * smoothstep(0.16, 0.04, inside) * mix(broken * broken, 0.8, gathered);
	float shiver = 0.5 + 0.5 * sin(inside * 26.0 - TIME * 16.0);
	float body = smoothstep(0.0, 0.1, inside) * (0.05 + 0.13 * shiver * smoothstep(1.4, 0.0, inside));
	ALBEDO = cold;
	ALPHA = (rim * 0.17 + body * 0.13) * smoothstep(0.0, 0.3, gathered) * (0.4 + 0.6 * gathered);
}
