// The painted deep of the Grave of the Lanterns. Everything down there is
// coloured by these sums, so whatever fades with distance fades into exactly
// the water painted behind it. The Deep (scripts/intro/deep_sea.gd) sets them.

// Where the lantern is, and how strongly he lights what's near him.
uniform vec4 spirit = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec3 spirit_colour : source_color = vec3(1.0, 0.62, 0.26);
// How high the sea's surface is, and how bright it is up there.
uniform float surface_y = 0.0;
uniform float surface_glow = 1.0;
// A flash of lightning coming down through the water, 0 to 1.
uniform float deep_flash = 0.0;
// How far you can see: bigger is clearer.
uniform float clarity = 15.0;
// The nearest living lights (jellyfish): where, and how strong. Set by DeepSea.
const int LAMPS = 24;
uniform vec4 lamps[LAMPS];
uniform vec3 lamp_colours[LAMPS];

// Whole numbers all the way: worked out in fractions, neighbouring cells can
// disagree about a corner they share, and it shows as a hard edge.
float deep_hash(vec3 p) {
	uvec3 q = uvec3(ivec3(p)) * uvec3(1597334673u, 3812015801u, 2798796415u);
	return float((q.x ^ q.y ^ q.z) * 1597334673u) / 4294967295.0;
}

float deep_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(mix(deep_hash(i), deep_hash(i + vec3(1, 0, 0)), f.x),
				mix(deep_hash(i + vec3(0, 1, 0)), deep_hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(deep_hash(i + vec3(0, 0, 1)), deep_hash(i + vec3(1, 0, 1)), f.x),
				mix(deep_hash(i + vec3(0, 1, 1)), deep_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Dabs of a loaded brush: noise dragged sideways, 0 to 1.
float brushed(vec3 p) {
	vec3 drag = p + vec3(deep_noise(p * 0.7) * 1.3, 0.0, 0.0);
	return deep_noise(drag * vec3(1.0, 2.6, 1.0)) * 0.62 + deep_noise(drag * vec3(2.3, 6.0, 2.3)) * 0.38;
}

// The water itself, looking along [sight] from [eye]: black below, the least
// blue level with you, and a breath of teal where the sky would be.
vec3 deep_water(vec3 sight, vec3 eye) {
	float sunk = clamp((surface_y - eye.y) / 46.0, 0.0, 1.0);
	float wash = brushed(sight * 3.1 + vec3(0.0, TIME * 0.006, 0.0)) - 0.5;
	float up = sight.y + wash * 0.30;
	vec3 below = vec3(0.0012, 0.0016, 0.006);
	vec3 level = mix(vec3(0.0030, 0.0120, 0.0230), vec3(0.0022, 0.0060, 0.0150), sunk);
	vec3 above = mix(vec3(0.050, 0.27, 0.35), vec3(0.022, 0.105, 0.20), sunk) * surface_glow;
	vec3 c = mix(below, level, smoothstep(-0.75, 0.02, up));
	c = mix(c, above, smoothstep(0.0, 0.85, up));
	// Slow clouds of violet and green, as a wet wash leaves them.
	float cloud = brushed(sight * 1.6 + vec3(4.0, TIME * 0.004, 2.0));
	c += vec3(0.0060, 0.0022, 0.0120) * smoothstep(0.50, 0.85, cloud) * (1.0 - smoothstep(0.1, 0.7, up));
	c += vec3(0.0, 0.0045, 0.0052) * smoothstep(0.50, 0.24, cloud);
	return c + vec3(0.10, 0.17, 0.30) * deep_flash * smoothstep(-0.6, 0.9, up);
}

// What's left of [colour] by the time it reaches your eye: red goes first,
// then everything, into the water.
vec3 through_water(vec3 colour, vec3 at, vec3 eye) {
	vec3 way = at - eye;
	float far = length(way);
	vec3 left = exp(-far * vec3(1.9, 1.15, 0.92) / clarity);
	return mix(deep_water(way / max(far, 0.001), eye), colour, left);
}

// How much of a light's own glow gets this far. It carries further than the
// things it lights.
float glow_through(float far) {
	return exp(-far / (clarity * 1.15));
}

// What the jellyfish near [at] give something facing [normal]. For vertices:
// there are too many to ask about at every pixel.
vec3 lamp_light(vec3 at, vec3 normal) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < LAMPS; i++) {
		vec3 to = lamps[i].xyz - at;
		float far = length(to);
		sum += lamp_colours[i] * lamps[i].w * 0.7 * (0.35 + 0.65 * max(dot(normal, to / max(far, 0.01)), 0.0))
				/ (1.0 + far * far * 0.30);
	}
	return sum;
}

// Light through a moving surface, sharp near it and soft far down.
float caustics(vec3 at) {
	float down = max(surface_y - at.y, 0.0);
	vec2 spot = at.xz * mix(0.55, 0.16, clamp(down / 30.0, 0.0, 1.0));
	float bend = deep_noise(vec3(spot * 0.6, TIME * 0.12)) * 2.4;
	float a = abs(deep_noise(vec3(spot + bend, TIME * 0.24)) - 0.5);
	float b = abs(deep_noise(vec3(spot * 1.7 - bend * 0.7, TIME * 0.31 + 9.0)) - 0.5);
	return pow(1.0 - clamp(min(a, b) * 5.0, 0.0, 1.0), 3.0) * exp(-down / 22.0);
}

// How a thing at [at] facing [normal] is lit: cool light from the surface with
// caustics in it, violet from the deep, and him, each laid on in dabs.
vec3 deep_light(vec3 at, vec3 normal, vec3 sight, vec3 paint) {
	float dab = brushed(at * 5.0) - 0.5;
	float down = clamp((surface_y - at.y) / 50.0, 0.0, 1.0);
	float top = smoothstep(-0.55, 0.85, normal.y + dab * 0.55);
	vec3 light = mix(vec3(0.020, 0.022, 0.050), mix(vec3(0.34, 0.74, 0.86),
			vec3(0.13, 0.30, 0.48), down) * surface_glow, top);
	light += vec3(0.42, 0.86, 0.86) * caustics(at) * smoothstep(0.0, 0.7, normal.y) * 1.3 * surface_glow;
	light += vec3(0.9, 1.1, 1.5) * deep_flash * top;
	vec3 to_him = spirit.xyz - at;
	float far = length(to_him);
	float facing = dot(normal, to_him / max(far, 0.01));
	float lit = smoothstep(-0.35, 0.65, facing + dab * 0.5);
	light += spirit_colour * spirit.w * lit * 6.5 / (1.0 + far * far * 0.26);
	vec3 c = paint * light;
	// A thin cold edge, so shapes read against the dark.
	float edge = pow(1.0 - clamp(dot(normal, -sight), 0.0, 1.0), 3.0);
	return c + vec3(0.014, 0.044, 0.064) * edge * (0.35 + top) * (1.0 - down * 0.4);
}
