// Rain rings on still or slow water (#204, #747): where each drop lands a
// ring spreads and fades. Shared by the water butt's still water and the
// home island's stream; the sea has its own (water.gdshaderinc). Driven by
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
