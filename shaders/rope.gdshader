shader_type spatial;
// A twisted rope between two points (#873), bent here and not by physics: it hangs,
// leans and shivers as [RopeLine] tells it each frame, so whatever rides it can be
// put in the same place. The mesh is only a grid: x of its UV runs along the rope
// and y around it.
render_mode cull_back;

uniform vec3 from_point = vec3(0.0);
uniform vec3 to_point = vec3(1.0, 0.0, 0.0);
// How far the middle is out of line: its sag and the wind.
uniform vec3 bow = vec3(0.0);
// A shiver running along it: how far, how many waves, and where it's got to.
uniform vec3 shiver = vec3(0.0);
uniform float waves = 3.0;
uniform float phase = 0.0;
// A weight pulling it down, and how far along.
uniform vec3 dip = vec3(0.0);
uniform float dip_at = 0.5;

uniform float radius = 0.035;
uniform float metres = 1.0;
// How long one turn of a strand is, in radii, and how many strands there are.
uniform float lay = 9.0;
uniform float strands = 3.0;
uniform vec3 light_fibre : source_color = vec3(0.80, 0.57, 0.40);
uniform vec3 dark_fibre : source_color = vec3(0.34, 0.18, 0.12);
uniform sampler2D fibre : hint_default_white, filter_linear_mipmap, repeat_enable;

varying vec2 along_round;
varying vec3 tangent_view;

vec3 line_at(float t) {
	float hang = 4.0 * t * (1.0 - t);
	float weight = t < dip_at ? t / max(dip_at, 0.001) : (1.0 - t) / max(1.0 - dip_at, 0.001);
	return mix(from_point, to_point, t) + bow * hang + dip * weight
			+ shiver * sin(t * waves * TAU + phase) * min(1.0, hang * 2.0);
}

void vertex() {
	float t = UV.x;
	vec3 way = normalize(line_at(min(t + 0.004, 1.0)) - line_at(max(t - 0.004, 0.0)));
	vec3 side = normalize(cross(way, abs(way.y) < 0.98 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 up = cross(side, way);
	float turn = UV.y * TAU;
	vec3 out_way = side * cos(turn) + up * sin(turn);
	VERTEX = line_at(t) + out_way * radius;
	NORMAL = out_way;
	TANGENT = way;
	BINORMAL = cross(out_way, way);
	along_round = vec2(t * metres, UV.y);
}

void fragment() {
	// Each strand is a fat round cord lying slantwise across the rope.
	float across = along_round.x / (radius * lay) * strands + along_round.y * strands;
	float strand = fract(across) * 2.0 - 1.0;
	// Too far off to see them, it's one even colour, not a shimmer.
	float seen = 1.0 - smoothstep(0.25, 0.7, fwidth(across));
	float height = sqrt(max(0.0, 1.0 - strand * strand));
	// Fibres twist the other way inside each strand.
	vec2 hair = vec2(across * 0.35 + along_round.x * 1.7, strand * 0.5 - along_round.x * 6.0);
	float grain = texture(fibre, hair).r;
	float wear = texture(fibre, vec2(along_round.x * 0.21, along_round.y)).r;
	float shade = mix(0.72, smoothstep(0.0, 0.85, height), seen);
	vec3 colour = mix(dark_fibre, light_fibre, shade);
	colour *= mix(1.0, 0.78 + 0.44 * grain, seen) * (0.86 + 0.28 * wear);
	ALBEDO = colour;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	// Lean the light over each strand's curve.
	NORMAL = normalize(NORMAL + normalize(TANGENT * 0.8 + BINORMAL * 0.6) * strand * 0.75 * seen);
}
