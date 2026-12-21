// Rain rings on still or slow water (#204, #747): where each drop lands a
// ring spreads and fades. Shared by the water butt's still water, the
// home island's stream and the tide pools at the back landing; the sea has
// its own (water.gdshaderinc). Driven by
// the wetness global, so whatever the weather is, the water shows it.

global uniform float wetness;


float rain_ring_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}


// The slope a rain ring gives the surface at [param p] (in metres): each of
// [param cells] cells a metre has one drop at a time, landing somewhere
// random in it and spreading for [param life] seconds.
vec2 rain_ring_slope(vec2 p, float cells, float life) {
	vec2 slope = vec2(0.0);
	vec2 cell = floor(p * cells);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 here = cell + vec2(float(x), float(y));
			float offset = rain_ring_hash(here);
			float age = fract(TIME / life + offset);
			// A new place for each drop.
			float turn = floor(TIME / life + offset);
			vec2 at = (here + vec2(rain_ring_hash(here + turn), rain_ring_hash(here - turn))) / cells;
			vec2 away = p - at;
			float far = length(away);
			float radius = age * 1.6 / cells;
			float band = far - radius;
			float wave = sin(band * 90.0) * exp(-band * band * 4000.0);
			slope += away / max(far, 0.0001) * wave * (1.0 - age) * (1.0 - age);
		}
	}
	return slope;
}


// A painted ring line where each drop lands, as the sea draws them
// (water.gdshaderinc's rain_mark): a thin hard ring that spreads over
// [param size] metres and fades, and a dot where the drop strikes. One drop
// at a time in each cell of [param size] metres, in [param share] of them.
// 0 to 1, for blending in a pale colour.
float rain_ring_line(vec2 p, float size, float share) {
	float mark = 0.0;
	vec2 base = floor(p / size);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = base + vec2(float(x), float(y));
			float seed = rain_ring_hash(cell);
			if (seed > share) {
				continue;
			}
			vec2 centre = (cell + vec2(rain_ring_hash(cell + 3.1), rain_ring_hash(cell + 7.7))) * size;
			float age = fract(TIME * 1.4 + seed * 13.0);
			float far = distance(p, centre);
			float ring = age * size * 0.55;
			float line = 1.0 - smoothstep(size * 0.015, size * 0.04, abs(far - ring));
			float splash = (1.0 - smoothstep(size * 0.04, size * 0.08, far))
					* (1.0 - smoothstep(0.0, 0.1, age));
			mark = max(mark, max(line * (1.0 - age) * (1.0 - age), splash));
		}
	}
	return mark;
}
