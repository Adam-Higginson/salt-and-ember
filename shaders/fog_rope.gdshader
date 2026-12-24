// The fog that has hold of Clem: torn wisps drawn out along a line, each a
// ribbon turned to the camera. fog_rope.gd says where the lines run.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, world_vertex_coords;

uniform vec3 elbow;
uniform vec3 hand;
uniform vec3 far;
uniform vec3 shoulder;
uniform float reach = 1.;
uniform float coil = 0.;
uniform float thick = 1.;
uniform float tight = 0.;
uniform float grab = 0.;
uniform float snap = 0.;
uniform vec3 pale : source_color = vec3(.52, .66, .72);
uniform vec3 dark : source_color = vec3(.16, .34, .4);
varying float along;
varying flat vec4 kind;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n ^= n >> 15u;
	return float(n) / 4294967295.;
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3. - 2. * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Twisting round a line that runs `way`, `wide` from it.
vec3 twisted(vec3 way, float turn, float wide) {
	vec3 side = normalize(cross(way, vec3(.02, 1., .03)));
	return (side * cos(turn) + cross(side, way) * sin(turn)) * wide;
}

vec3 path(float u, float what, float phase) {
	if (what > .75) {
		// On up the same arm from the elbow, close about the sleeve and never even.
		vec3 way = normalize(shoulder - elbow);
		float uneven = sin(u * 7. + phase * 19. + TIME * .7);
		return mix(elbow, shoulder, u) + twisted(way, u * mix(5., 10., phase) + phase * TAU - TIME * .8
				+ uneven * .7, .056 + .008 * uneven);
	}
	if (what > .25) {
		vec3 way = normalize(hand - elbow);
		return mix(elbow, hand, mix(.12, 1.08, u))
				+ twisted(way, u * TAU * 1.7 + phase * TAU + TIME * .8, mix(.046, .038, tight));
	}
	float shrunk = u + snap * (1. - u) * .6;
	vec3 spot = mix(hand, far, shrunk);
	spot.y -= sin(PI * u) * mix(.15, 0., tight);
	// It whips as it lets go.
	float wide = mix(.018, .16, u) * mix(1.3, .65, tight)
			+ snap * .16 * exp(-u * 3.) * sin(u * 24. - TIME * 18.);
	return spot + twisted(normalize(far - hand), u * 6. - TIME * 1.7 + phase * TAU, wide);
}

void vertex() {
	kind = INSTANCE_CUSTOM;
	along = UV.x;
	vec3 here = path(along, kind.x, kind.y);
	vec3 way = path(along + .01, kind.x, kind.y) - here;
	// Round an arm it lies along it: turned to the camera there, it fans out in spikes.
	vec3 side = normalize(cross(way, CAMERA_POSITION_WORLD - here));
	if (kind.x > .75) {
		side = normalize(shoulder - elbow);
	} else if (kind.x > .25) {
		side = normalize(hand - elbow);
	}
	float wide = kind.x > .25 ? .095 : mix(.06, .36, along) * mix(1.15, .8, tight);
	// It swells and thins as it goes, and comes to nothing at both ends.
	float phase = kind.y * 37.;
	wide *= 1. + .4 * sin(along * 11. - TIME * 3.1 + phase) * sin(along * 5. + TIME * 1.7 + phase);
	wide *= mix(.25, 1., smoothstep(0., .25, along) * smoothstep(1., .7, along));
	// Never holding still: each wisp lifts and curls about its line.
	vec3 curl = vec3(sin(along * 9. - TIME * 2.6 + phase), sin(along * 7. - TIME * 3.3 + phase * 2.),
			cos(along * 8. - TIME * 2.2 + phase)) * (kind.x > .25 ? .014 : .03) * along;
	VERTEX = here + curl + side * (UV.y - .5) * 2. * wide * kind.z;
}

void fragment() {
	float over = abs(UV.y - .5) * 2.;
	float length_of = kind.x > .25 ? 5. : 9.;
	vec2 q = vec2(along * length_of - TIME * (kind.x > .25 ? 2.2 : 2.6),
			UV.y * 2.2 + kind.y * 31. + TIME * .45);
	float warp = noise(q * .8 + 5.);
	float body = noise(q + vec2(0., warp * 1.4)) * .55 + noise(q * vec2(2.3, 2.7) + warp) * .3
			+ noise(q * vec2(4.5, 6.) + 9.) * .15;
	// Thick in the middle and nothing at the edge, with holes drifting through it.
	float soft = (1. - over * over) * (1. - over * over);
	float a = smoothstep(.22, .82, body + .08) * soft;
	// About the arm it is only haze, holed all over, so no band has an edge.
	if (kind.x > .25) {
		float holes = noise(vec2(along * 9. - TIME * 1.9, UV.y * 4. + kind.y * 17. + TIME * .8));
		a *= smoothstep(.05, .7, holes) * 1.35;
	}
	// The ends of every wisp can be seen through.
	float ends = smoothstep(0., .3, along) * smoothstep(1., .62, along);
	if (kind.x > .75) {
		a *= (1. - smoothstep(grab - .3, grab, along)) * smoothstep(0., .1, grab) * .85 * ends
				* (1. - snap);
	} else if (kind.x > .25) {
		a *= smoothstep(.9 - coil, 1.05 - coil, along) * ends * thick * 1.35 * (1. - snap);
	} else {
		a *= smoothstep(1. - reach, 1.08 - reach, along + .08) * smoothstep(1., .6, along) * mix(.95, .5, along)
				* smoothstep(0., .035 + .05 * noise(vec2(UV.y * 5., kind.y * 20.)), along);
		// Each tug runs down it.
		a *= 1. + .5 * tight * sin(along * 11. + TIME * 9.);
		a *= mix(1., smoothstep(0., .5, along) * .8, snap);
	}
	ALBEDO = mix(dark, pale, smoothstep(.25, .75, body));
	ALPHA = clamp(a, 0., .78) * smoothstep(.05, .3, -VERTEX.z);
}
