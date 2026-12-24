// The advancing rim and its amber fringe belong to the same eddies in
// the volume, the distant folds and the fine streamers at ankle height.
uniform vec4 sanctuary = vec4(0.);
// Something the fog draws aside to show you: where it is, and how far aside (0 to 1).
uniform vec4 parting = vec4(0.);

vec2 lantern_mist(vec3 p, float grain, float time) {
	if (sanctuary.w <= 0.) {
		return vec2(1., 0.);
	}
	vec3 offset = p - sanctuary.xyz;
	float swell = sin(time * 2.3 + offset.z * 1.7 + sin(offset.x * 1.4 - time));
	float radius = sanctuary.w * (.93 + .068 * swell + .14 * (grain - .5));
	float edge = length(offset) / max(.01, radius);
	float scatter = 1. - smoothstep(.05, .42, abs(edge - .84));
	float thick = smoothstep(.52, 1.1, edge);
	if (parting.w > 0.) {
		// A ragged lane from the lantern to the thing at the end of it.
		vec3 way = parting.xyz - sanctuary.xyz;
		float along = clamp(dot(offset, way) / max(.01, dot(way, way)), 0., 1.);
		float aside = length(offset - way * along) + .9 * (grain - .5);
		thick *= 1. - parting.w * (1. - smoothstep(1.2, 3.1, aside));
	}
	return vec2(thick, scatter * smoothstep(0., 1., radius));
}
