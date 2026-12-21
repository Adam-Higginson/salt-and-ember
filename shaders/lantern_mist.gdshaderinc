// The advancing rim and its amber fringe belong to the same eddies in
// the volume, the distant folds and the fine streamers at ankle height.
uniform vec4 sanctuary = vec4(0.);

vec2 lantern_mist(vec3 p, float grain, float time) {
	if (sanctuary.w <= 0.) {
		return vec2(1., 0.);
	}
	vec3 offset = p - sanctuary.xyz;
	float swell = sin(time * 2.3 + offset.z * 1.7 + sin(offset.x * 1.4 - time));
	float radius = sanctuary.w * (.93 + .068 * swell + .14 * (grain - .5));
	float edge = length(offset) / max(.01, radius);
	float scatter = 1. - smoothstep(.05, .42, abs(edge - .84));
	return vec2(smoothstep(.52, 1.1, edge), scatter * smoothstep(0., 1., radius));
}
