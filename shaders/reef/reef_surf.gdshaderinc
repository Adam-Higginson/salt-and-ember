// Waves that come in to the shore, stand up, break and run up the sand (#1143). The same sums as
// ReefSurf (scripts/reef/reef_surf.gd), so you float on the wave you see: change both together.
// Needs bed_map first. surf_map is baked by tools/terrain/reef/surf_map.py: seconds until a wave
// gets here, and to the nearest waterline; how open this is to the sea; the way it goes (x).
uniform sampler2D surf_map : repeat_disable, filter_linear;
uniform float surf_time = 0.0;
// How tall the biggest wave of a set is out at sea, in metres. 0 is none.
uniform float surf_height = 0.0;
const float SURF_EVERY = 6.5;

struct Surf {
	float level;   // how far it lifts the water
	float lean;    // how far its crest is thrown forward
	float steep;   // 0 rolling, 1 about to fall
	float broken;  // 0 whole, 1 white water
	float behind;  // metres since the crest went by (less than 0: still to come)
	float since;   // seconds since
	float front;   // how long its face is, in metres
	float tall;
	float sheet;   // how high the water is up the sand
	float ran;     // seconds since it began to run up
	float deep;    // still water here
	vec2 way;
};

float surf_size(float number, vec2 spot) {
	float in_set = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(number * 0.8976), 1.4);
	float along = 0.8 + 0.2 * sin(spot.x * 0.17 + number * 2.3) + 0.14 * sin(spot.x * 0.41 - spot.y * 0.13 + number * 4.1);
	return in_set * along;
}

Surf surf_at(vec2 spot) {
	Surf s = Surf(0.0, 0.0, 0.0, 0.0, 99.0, 99.0, 1.0, 0.0, 0.0, 99.0, 99.0, vec2(0.0, 1.0));
	vec2 uv = (spot + vec2(128.5)) / vec2(256.0, 384.0);
	if (surf_height <= 0.0 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return s;
	}
	vec4 map = textureLod(surf_map, uv, 0.0);
	float open = map.b * smoothstep(0.0, 0.12, uv.x) * smoothstep(1.0, 0.88, uv.x) * smoothstep(0.14, 0.2, uv.y);
	if (open < 0.01) {
		return s;
	}
	s.deep = -textureLod(bed_map, uv, 0.0).r;
	s.way = vec2(map.a, sqrt(max(1.0 - map.a * map.a, 0.0)));
	float wander = 0.45 * sin(spot.x * 0.11 + 1.0) + 0.3 * sin(spot.x * 0.27 - spot.y * 0.13);
	float turn = (surf_time - map.r - wander) / SURF_EVERY;
	float number = floor(turn);
	s.since = (turn - number - 0.5) * SURF_EVERY;
	float deep = max(s.deep, 0.0);
	float pace = clamp(1.5 + 1.8 * sqrt(deep), 1.6, 4.4);
	float grown = surf_height * surf_size(number, spot) * open * clamp(pow(1.6 / max(deep, 0.2), 0.3), 0.7, 1.6);
	float most = 0.78 * deep + 0.09;
	float strain = grown / most;
	s.steep = smoothstep(0.35, 1.0, strain);
	s.broken = smoothstep(0.85, 1.35, strain);
	s.tall = min(grown, most);
	s.behind = s.since * pace;
	s.front = mix(3.2, 0.7, s.steep);
	float back = mix(4.2, 2.8, s.steep);
	float along = s.behind < 0.0 ? s.behind / s.front : s.behind / back;
	float hump = exp(-along * along);
	float dip = (s.behind + s.front * 2.1) / (s.front * 1.2);
	s.level = s.tall * (hump - 0.16 * exp(-dip * dip));
	s.lean = s.tall * s.steep * hump * hump * 0.7;
	// Up the sand: the last of each wave, spread thin, there and back.
	float up = (surf_time - map.g - wander) / SURF_EVERY - 0.5;
	float which = floor(up);
	s.ran = (up - which) * SURF_EVERY;
	float climbs = s.ran < 1.5 ? sin(1.5708 * s.ran / 1.5) : 1.0 - smoothstep(1.5, 5.6, s.ran);
	s.sheet = surf_height * 0.8 * surf_size(which, spot) * open * climbs * (1.0 - smoothstep(0.1, 0.9, s.deep));
	s.level += s.sheet;
	return s;
}

// How high up the sand is still wet from this wave and the one before it.
float surf_wets(vec2 spot) {
	vec2 uv = (spot + vec2(128.5)) / vec2(256.0, 384.0);
	if (surf_height <= 0.0 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return -1.0;
	}
	vec4 map = textureLod(surf_map, uv, 0.0);
	float wander = 0.45 * sin(spot.x * 0.11 + 1.0) + 0.3 * sin(spot.x * 0.27 - spot.y * 0.13);
	float up = (surf_time - map.g - wander) / SURF_EVERY - 0.5;
	float which = floor(up);
	float ran = (up - which) * SURF_EVERY;
	float now = surf_size(which, spot) * sin(1.5708 * min(ran / 1.5, 1.0));
	float before = surf_size(which - 1.0, spot) * (1.0 - 0.35 * (up - which));
	return surf_height * 0.8 * map.b * max(now, before);
}

// How the surf's surface tilts at [spot], where [here] is how high it is.
vec2 surf_slope(vec2 spot, float here) {
	return vec2(surf_at(spot + vec2(0.18, 0.0)).level - here, surf_at(spot + vec2(0.0, 0.18)).level - here) / 0.18;
}
