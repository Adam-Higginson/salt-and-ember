// The fog closed over the lens, and the lantern burning a hole in it: black
// everywhere but round his flame ([centre], a place on the screen), with a
// torn, swirling edge that glows amber where his light catches it.
shader_type canvas_item;

uniform vec2 centre = vec2(0.5);
// How far his light has got, in screen heights. 0: nothing shows.
uniform float radius = 0.0;
uniform float aspect = 1.7778;
// How hot the edge glows.
uniform float heat = 1.0;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	return float((q.x ^ q.y) * 1597334673u) / 4294967295.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float folds(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 5.0) * 0.3 + noise(p * 4.3 - 3.0) * 0.2;
}

void fragment() {
	vec2 way = (UV - centre) * vec2(aspect, 1.0);
	float far = length(way);
	// Folds that wind round him and press inwards.
	float turn = 0.7 / (0.25 + far) + TIME * 0.10;
	vec2 wound = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * way;
	vec2 bend = vec2(folds(wound * 2.2 + TIME * 0.13), folds(wound * 2.2 + 9.0 - TIME * 0.11));
	float fog = folds(wound * 3.4 + bend * 1.9 + vec2(TIME * 0.06, -TIME * 0.09));
	float edge = far - (fog - 0.5) * (0.22 + radius * 0.75);
	float dark = smoothstep(radius * 0.45, radius * 1.05 + 0.015, edge);
	dark = radius <= 0.0005 ? 1.0 : dark;
	float lit = exp(-max(edge - radius * 0.55, 0.0) * 3.6 / (0.10 + radius)) * dark
			* smoothstep(0.0, 0.03, radius);
	vec3 amber = mix(vec3(0.55, 0.16, 0.05), vec3(1.0, 0.62, 0.25), lit);
	vec3 violet = vec3(0.13, 0.09, 0.19) * fog * smoothstep(0.05, 0.6, radius);
	COLOR = vec4((amber * lit * lit * (0.15 + fog * fog * 2.4) * 0.85 + violet * lit) * heat, dark);
}
