// A low front of fog rolling over the ground: soft torn puffs, thickest at the
// lip and tumbling over it. fog_front.gd lays it out.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, world_vertex_coords;

uniform vec3 origin;
uniform vec3 heading = vec3(1., 0., 0.);
uniform float width = 8.;
uniform float tail = 7.;
uniform float come = 0.;
uniform float thick = 0.;
uniform float high = 1.;
// Ground heights over the whole way it can go: x along it, y across.
uniform sampler2D heights : filter_linear, repeat_disable;
uniform float run = 12.;
uniform vec3 lamp = vec3(0., -100., 0.);
uniform float glow = 0.;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 dark : source_color = vec3(.06, .13, .2);
uniform vec3 pale : source_color = vec3(.4, .54, .64);
uniform vec3 warm : source_color = vec3(1., .62, .25);
varying flat vec4 puff;
varying float seen;
varying vec3 place;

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

void vertex() {
	// Across it, how far behind the lip, a number of its own, and its size.
	puff = INSTANCE_CUSTOM;
	vec3 side = vec3(-heading.z, 0., heading.x);
	float across = (puff.x - .5) * width + sin(TIME * .5 + puff.z * 40.) * .15;
	float ragged = (noise(vec2(across * .9 + 60., TIME * .25)) - .5) * 1.5;
	float ahead = come + ragged - puff.y * tail;
	float lead = 1. - smoothstep(0., .16, puff.y);
	// The front of it climbs, topples and is run over by what's behind.
	float roll = fract(TIME * .42 + puff.z);
	ahead += lead * (roll - .5) * .7;
	float tall = puff.w * high * mix(1., 1.15, lead);
	vec3 at = origin + heading * ahead + side * across;
	at.y = textureLod(heights, vec2((ahead + tail) / (run + tail), across / width + .5), 0.).r
			+ tall * .22 + lead * sin(roll * PI) * .24 * high;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 over = normalize(mix(INV_VIEW_MATRIX[1].xyz, vec3(0., 1., 0.), .7));
	vec2 corner = (UV - .5) * tall;
	VERTEX = at + right * corner.x * 1.7 - over * corner.y;
	place = VERTEX;
	seen = mix(1., sin(roll * PI), lead) * (1. - smoothstep(.55, 1., puff.y))
			* smoothstep(0., .1, puff.x) * smoothstep(1., .9, puff.x);
}

void fragment() {
	vec2 spot = (UV - .5) * 2.;
	float r = length(spot);
	vec2 q = UV * vec2(4.6, 2.6) + puff.z * 90. + vec2(TIME * .22, TIME * .1);
	float warp = noise(q + 4.);
	float body = noise(q + warp * 1.3) * .6 + noise(q * 2.4 + warp) * .28 + noise(q * 5.1) * .12;
	float a = smoothstep(.2 + .6 * r, .66 + .6 * r, body + .2) * smoothstep(1., .55, r);
	vec4 behind = INV_PROJECTION_MATRIX
			* vec4(SCREEN_UV * 2. - 1., texture(depth_map, SCREEN_UV).r, 1.);
	float gap = -behind.z / behind.w + VERTEX.z;
	a *= smoothstep(0., .28, gap) * smoothstep(.6, 2.4, -VERTEX.z);
	// Paler along the top, where the sky finds it.
	vec3 shade = mix(dark, pale, clamp(smoothstep(.25, .75, body) * .75 + (.5 - UV.y) * .6, 0., 1.));
	shade += warm * glow * body / (1. + dot(place - lamp, place - lamp));
	ALBEDO = shade;
	ALPHA = clamp(a * seen * thick, 0., .7);
}
