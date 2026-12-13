shader_type canvas_item;
render_mode unshaded;

float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	vec2 i = floor(p);
	return mix(mix(grain(i), grain(i + vec2(1,0)), f.x),
			mix(grain(i + vec2(0,1)), grain(i + 1.), f.x), f.y);
}

void fragment() {
	float fleck = grain(floor(FRAGCOORD.xy)) - .5;
	vec2 edge = min(UV, 1. - UV);
	float vignette = smoothstep(0., .12, min(edge.x, edge.y));
	vec3 paper = mix(vec3(.85,.67,.44), vec3(.995,.912,.745), .6 + .4 * vignette);
	paper += .043 * (noise(UV * 16.) + noise(UV * 64.) - 1.);
	COLOR = vec4(paper + fleck * .045, 1.);
}
