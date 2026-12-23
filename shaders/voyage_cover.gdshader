// The painting from the title, with its lights out (#903). The fog closes over the
// game, the lantern is down to an ember, and as [light] grows he lights the harbour
// again: the boat, then the windows, then the lighthouse.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D painting : source_color, filter_linear, repeat_disable;
// How far the fog has closed over the game.
uniform float closed : hint_range(0.0, 1.0) = 1.0;
// How far the painting has come out of the fog.
uniform float shown : hint_range(0.0, 1.0) = 1.0;
uniform float light : hint_range(0.0, 1.0) = 0.0;
// How far his eyes are shut.
uniform float lids : hint_range(0.0, 1.0) = 0.0;
// How far it has cleared, to show the game again.
uniform float lifted : hint_range(0.0, 1.0) = 0.0;
// Width over height of what it covers.
uniform float aspect = 1.7778;
uniform float painting_aspect = 1.7778;
uniform bool still = false;

const vec2 LANTERN = vec2(0.793, 0.455);
const vec2 EYE_LEFT = vec2(0.7791, 0.4224);
const vec2 EYE_RIGHT = vec2(0.8090, 0.4362);
// Half an eye's width and height, in heights of the painting.
const vec2 EYE = vec2(0.0118, 0.0185);
// How far he hangs from upright, and his eyes with him.
const float TILT = 0.25;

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
	mat2 turn = mat2(vec2(cos(TILT), sin(TILT)), vec2(-sin(TILT), cos(TILT)));
	vec2 from = ((at - eye) * vec2(painting_aspect, 1.0)) * turn;
	if (abs(from.x) > EYE.x * 1.5 || abs(from.y) > EYE.y * 1.5) {
		return at;
	}
	float open = mix(1.0, 0.13, lids);
	from.y = clamp(from.y / open, -EYE.y * 1.5, EYE.y * 1.5);
	return eye + (turn * from) / vec2(painting_aspect, 1.0);
}

void fragment() {
	float clock = still ? 0.0 : TIME;
	vec2 across = vec2(UV.x * aspect, UV.y);
	// Fill the area and keep the painting's shape, as the boot splash does.
	vec2 fit = aspect > painting_aspect ? vec2(1.0, painting_aspect / aspect)
			: vec2(aspect / painting_aspect, 1.0);
	// On a wide screen more of the foot is lost than of the top, where the lighthouse is.
	vec2 at = vec2((UV.x - 0.5) * fit.x + 0.5, UV.y * fit.y + (1.0 - fit.y) * 0.2);
	vec3 paint = texture(painting, shut(shut(at, EYE_LEFT), EYE_RIGHT)).rgb;

	vec2 from = (at - LANTERN) * vec2(painting_aspect, 1.0);
	float far = length(from);
	// The windows, the lamps and what they lay on the water: out until he lights them,
	// and the first to catch.
	float lamps = smoothstep(0.12, 0.4, paint.r - paint.b) * smoothstep(0.5, 0.85, paint.r)
			* smoothstep(0.3, 0.45, far) * (1.0 - smoothstep(0.42, 0.5, at.x));
	// Held down to what's round them, not blacked out, or each leaves a dark ring.
	float grey = dot(paint, vec3(0.299, 0.587, 0.114));
	grey = mix(grey, min(grey, 0.2), lamps);
	// The lighthouse's glare is painted into the sky round it: the sky's own shade there.
	float glare = 1.0 - smoothstep(0.035, 0.12, length((at - vec2(0.193, 0.135)) * vec2(painting_aspect, 1.0)));
	grey = mix(grey, min(grey, 0.15), glare);
	vec3 night = pow(grey, 1.3) * vec3(0.24, 0.36, 0.56) + vec3(0.006, 0.013, 0.027);
	float flicker = 1.0 + (still ? 0.0 : 0.09 * sin(clock * 7.3) * sin(clock * 3.1 + 1.0));
	// The light goes out over the painting from him, uneven at its edge.
	float reach = light * 1.5 + pow(light, 6.0) * 0.6 - 0.22 * cloud(across * 3.1) * (1.0 - light);
	float lit = clamp(1.0 - smoothstep(reach - 0.5, reach + 0.02, far - 0.18 * lamps), 0.0, 1.0);
	// Never quite out: an ember low behind the glass, and a little of it on the rail.
	vec2 low_in = (at - vec2(0.7945, 0.495)) * vec2(painting_aspect, 1.0);
	float core = exp(-dot(low_in * vec2(13.0, 15.0), low_in * vec2(13.0, 15.0)));
	float round_it = exp(-dot(from * vec2(8.5, 8.0), from * vec2(8.5, 8.0)));
	vec2 below = (at - vec2(0.79, 0.665)) * vec2(painting_aspect, 1.0);
	float spill = exp(-dot(below * vec2(5.0, 15.0), below * vec2(5.0, 15.0)));
	// The glass is dark round it: orange over the blue of the night would be pink.
	night *= 1.0 - 0.8 * round_it;
	vec3 scene = mix(night, paint, lit);
	vec3 ember = paint * vec3(1.2, 0.56, 0.1) * (core * 1.1 + round_it * 0.24 + spill * 0.24);
	scene = mix(scene + ember * flicker, scene, lit);
	float halo = exp(-far * mix(8.0, 3.4, light)) * mix(0.1, 0.2, light) * flicker;
	scene += vec3(1.0, 0.45, 0.12) * halo;

	float low = cloud(across * vec2(1.7, 3.2) + vec2(clock * 0.035, 0.0));
	float high = cloud(across * vec2(2.9, 4.4) - vec2(clock * 0.055, low));
	float bank = smoothstep(0.34, 0.86, low * 0.65 + high * 0.5);
	float level = 0.38 + 0.62 * smoothstep(0.16, 0.62, at.y) * (1.0 - 0.45 * smoothstep(0.72, 1.0, at.y));
	vec3 mist = vec3(0.105, 0.165, 0.245) + vec3(0.5, 0.25, 0.09) * exp(-far * 5.0) * (0.4 + light);
	scene = mix(scene, mist, bank * level * 0.72 * (1.0 - 0.9 * clamp(lit, 0.0, 1.0)) * (1.0 - 0.55 * light));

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
