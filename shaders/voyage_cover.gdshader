// The voyage print by night, with its lights out (#903, #1115). The fog closes over
// the game, the lantern is down to an ember, and as [light] grows his rays cut their
// way out over the picture: the boat, then the beacon, then the island and its houses.
// Everything in it has a cut edge, as ink does, and nothing fades from tone to tone.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D print : source_color, filter_linear_mipmap, repeat_disable;
// White where a light falls on the print, which isn't there while it's out.
uniform sampler2D lights : filter_linear_mipmap, repeat_disable;
// How far the fog has closed over the game.
uniform float closed : hint_range(0.0, 1.0) = 1.0;
// How far the print has come out of the fog.
uniform float shown : hint_range(0.0, 1.0) = 1.0;
uniform float light : hint_range(0.0, 1.0) = 0.0;
// How far his eyes are shut.
uniform float lids : hint_range(0.0, 1.0) = 0.0;
// How far it has cleared, to show the game again.
uniform float lifted : hint_range(0.0, 1.0) = 0.0;
// Width over height of what it covers.
uniform float aspect = 1.7778;
uniform float print_aspect = 1.7778;
uniform bool still = false;

const vec2 LANTERN = vec2(0.7888, 0.49);
const vec2 EYE_LEFT = vec2(0.7772, 0.4843);
const vec2 EYE_RIGHT = vec2(0.8012, 0.4843);
// Half an eye's width and height, in heights of the print.
const vec2 EYE = vec2(0.0078, 0.0140);
// Where the sea begins.
const float HORIZON = 0.682;
// The print's paper and its darkest ink, as shades of grey.
const float PAPER = 0.87;
const float INK = 0.16;
// How many rays he throws.
const float RAYS = 44.0;

// Whole-number mixing: one made of fractions rounds differently from one side of a
// cell to the other, which shows as straight edges in fog this dark.
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	return float((q.x ^ q.y) * 1597334673u) / 4294967295.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float cloud(vec2 p) {
	float sum = 0.0;
	float size = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += noise(p) * size;
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 7.3;
		size *= 0.5;
	}
	return sum / 0.9375;
}

// Squashes an eye towards a line. The glass round it is smooth, so it closes over.
vec2 shut(vec2 at, vec2 eye) {
	vec2 from = (at - eye) * vec2(print_aspect, 1.0);
	if (abs(from.x) > EYE.x * 1.5 || abs(from.y) > EYE.y * 1.5) {
		return at;
	}
	float open = mix(1.0, 0.13, lids);
	from.y = clamp(from.y / open, -EYE.y * 1.5, EYE.y * 1.5);
	return eye + from / vec2(print_aspect, 1.0);
}

// A step from 0 to 1 as sharp as the edge of a cut, however large it's drawn.
float cut(float value, float at) {
	float soft = max(fwidth(value), 0.0005);
	return smoothstep(at - soft, at + soft, value);
}

// How far out the light is at a place round him: thin rays, every other one shorter.
float rays(float turn) {
	float ray = 1.0 - abs(fract(turn) - 0.5) * 2.0;
	return pow(ray, 2.8) * (1.0 - 0.5 * mod(floor(turn), 2.0));
}

void fragment() {
	float clock = still ? 0.0 : TIME;
	vec2 across = vec2(UV.x * aspect, UV.y);
	// Fill the area and keep the print's shape, as the boot splash does.
	vec2 fit = aspect > print_aspect ? vec2(1.0, print_aspect / aspect)
			: vec2(aspect / print_aspect, 1.0);
	// On a wide screen more of the top is lost than of the foot, where the words go.
	vec2 at = vec2((UV.x - 0.5) * fit.x + 0.5, UV.y * fit.y + (1.0 - fit.y) * 0.6);
	vec3 day = texture(print, shut(shut(at, EYE_LEFT), EYE_RIGHT)).rgb;

	vec2 from = (at - LANTERN) * vec2(print_aspect, 1.0);
	float far = length(from);
	// By night: the same cut lines, all in blues. Where a light would fall there's only
	// what's behind it, the sky or the water.
	float grey = dot(day, vec3(0.299, 0.587, 0.114));
	grey = mix(grey, at.y < HORIZON ? PAPER : INK, texture(lights, at).r);
	vec3 night = mix(vec3(0.012, 0.028, 0.062), vec3(0.085, 0.145, 0.262),
			smoothstep(INK, PAPER, grey));
	float flicker = 1.0 + (still ? 0.0 : 0.09 * sin(clock * 7.3) * sin(clock * 3.1 + 1.0));

	// The light goes out over the print from him in rays, every other one shorter.
	// They split as they grow, or by the island they'd be as broad as it is.
	float turn = atan(from.y, from.x) / TAU;
	float reach = light * 1.5 + pow(light, 6.0) * 1.2 - 0.06;
	float ray = mix(rays(turn * RAYS), rays(turn * RAYS * 2.0), smoothstep(0.25, 0.5, reach));
	float spread = far - min(far * 0.4, 0.15) * ray;
	float lit = 1.0 - cut(spread, reach);
	// Just ahead of it runs an amber edge, as round everything alight in the legend.
	float ahead = 1.0 - cut(spread, reach * 1.02 + 0.012);
	vec3 scene = mix(night, vec3(0.9, 0.53, 0.05), ahead * smoothstep(0.03, 0.12, reach));
	scene = mix(scene, day, lit);

	// Never quite out: his glass is an ember, brightest low down, until the light is up.
	float glass = smoothstep(0.62, 0.82, grey) * step(abs(from.x), 0.075) * step(-0.06, from.y)
			* step(from.y, 0.075);
	float low_in = length((from - vec2(0.0, 0.055)) * vec2(1.0, 1.25));
	vec3 ember = mix(vec3(0.42, 0.15, 0.05), vec3(0.93, 0.5, 0.09),
			1.0 - cut(low_in, 0.062 * flicker));
	ember = mix(ember, vec3(1.0, 0.8, 0.42), 1.0 - cut(low_in, 0.03 * flicker));
	float waking = smoothstep(0.02, 0.16, light);
	scene = mix(scene, mix(ember, day, waking), glass);
	scene += vec3(1.0, 0.45, 0.12) * exp(-far * 7.0) * 0.12 * flicker * (1.0 - lit);

	// Ribbons of fog low over the water, cut flat like the legend's, that give way to
	// the light.
	float low = cloud(across * vec2(1.7, 3.2) + vec2(clock * 0.035, 0.0));
	float high = cloud(across * vec2(2.9, 4.4) - vec2(clock * 0.055, low));
	float ribbon = noise(vec2(across.x * 1.1 + clock * 0.05, across.y * 27.0 + low * 6.0));
	float level = smoothstep(0.56, 0.7, at.y) * (1.0 - smoothstep(0.7, 0.86, at.y));
	vec3 mist = mix(scene, vec3(0.115, 0.11, 0.225), cut(ribbon * level, 0.42));
	mist = mix(mist, vec3(0.165, 0.15, 0.29), cut(ribbon * level, 0.56));
	scene = mix(mist, scene, max(lit, ahead));

	// The game, going cold as the fog comes in from the edges.
	vec3 game = texture(screen, SCREEN_UV).rgb;
	float cold = dot(game, vec3(0.299, 0.587, 0.114));
	game = mix(game, vec3(cold) * vec3(0.72, 0.88, 1.08), smoothstep(0.0, 0.45, closed));
	game *= 1.0 - 0.5 * closed;
	float edge = length((UV - 0.5) * vec2(1.25, 1.35));
	float front = edge + (low - 0.5) * 0.5 + (high - 0.5) * 0.22;
	float gap = mix(1.25, -0.75, closed);
	float over = still ? closed : smoothstep(gap, gap + 0.36, front);
	vec3 fog = mix(vec3(0.21, 0.29, 0.38), vec3(0.07, 0.11, 0.165), smoothstep(0.4, 1.0, closed));
	fog *= 0.8 + 0.5 * high;
	vec3 result = mix(mix(game, fog, over), scene, smoothstep(0.0, 1.0, shown));

	// It clears from him outwards, as his light did.
	// He flares first, and it opens inside the flare, so he's never seen through.
	float opening = clamp((lifted - 0.2) / 0.8, 0.0, 1.0);
	float hole = opening * 2.7 - 0.3 + (low - 0.5) * 0.5 * opening;
	float clear = opening <= 0.0 ? 0.0 : 1.0 - smoothstep(hole - 0.4, hole, far);
	float rim = 0.0;
	if (still) {
		clear = lifted;
	} else {
		float flare = smoothstep(0.0, 0.2, lifted) * (1.0 - smoothstep(0.55, 1.0, lifted));
		float shine = exp(-far * far * mix(60.0, 9.0, smoothstep(0.0, 0.3, lifted)));
		result = mix(result, vec3(1.0, 0.86, 0.56), shine * flare);
		rim = clear * (1.0 - clear) * 4.0 * (1.0 - opening);
		result = mix(result, vec3(1.0, 0.8, 0.46), rim * 0.85);
	}
	// The dark parts step from one shade to the next without a little grain.
	result += (hash(FRAGCOORD.xy) - 0.5) / 255.0;
	COLOR = vec4(result, max(1.0 - max(clear, smoothstep(0.85, 1.0, lifted)), rim * 0.6));
}
