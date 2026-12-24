// The advancing rim and its amber fringe belong to the same eddies in
// the volume, the distant folds and the fine streamers at ankle height.
// Up to three lights can hold the fog off at once.
uniform vec4 sanctuary = vec4(0.);
uniform vec4 sanctuary_b = vec4(0.);
uniform vec4 sanctuary_c = vec4(0.);
// How torn the edge of the clear air is, and how the light catches it.
uniform float ragged = .14;
uniform float rim_light = 1.;
// Something the fog draws aside to show you: where it is, and how far aside (0 to 1).
uniform vec4 parting = vec4(0.);

vec2 lantern_mist_round(vec4 held, vec3 p, float grain, float time) {
	if (held.w <= 0.) {
		return vec2(1., 0.);
	}
	vec3 offset = p - held.xyz;
	float swell = sin(time * 2.3 + offset.z * 1.7 + sin(offset.x * 1.4 - time));
	float radius = held.w * (.93 + .068 * swell + ragged * (grain - .5));
	float edge = length(offset) / max(.01, radius);
	float scatter = 1. - smoothstep(.05, .42, abs(edge - .84));
	return vec2(smoothstep(.52, 1.1, edge), scatter * smoothstep(0., 1., radius) * rim_light);
}

vec2 lantern_mist(vec3 p, float grain, float time) {
	vec2 a = lantern_mist_round(sanctuary, p, grain, time);
	if (sanctuary.w > 0. && parting.w > 0.) {
		// A ragged lane from the lantern to the thing at the end of it.
		vec3 offset = p - sanctuary.xyz;
		vec3 way = parting.xyz - sanctuary.xyz;
		float along = clamp(dot(offset, way) / max(.01, dot(way, way)), 0., 1.);
		float aside = length(offset - way * along) + .9 * (grain - .5);
		a.x *= 1. - parting.w * (1. - smoothstep(1.2, 3.1, aside));
	}
	if (sanctuary_b.w <= 0.) {
		return a;
	}
	vec2 b = lantern_mist_round(sanctuary_b, p, grain, time);
	vec2 c = lantern_mist_round(sanctuary_c, p, grain, time);
	// Where two meet there's no rim between them.
	return vec2(a.x * b.x * c.x, max(a.y * b.x * c.x, max(b.y * a.x * c.x, c.y * a.x * b.x)));
}
