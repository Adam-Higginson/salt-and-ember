// The sea's surface, for shaders drawn on or over the water that aren't the
// water itself: the spray (sea_spray.gdshader) and the boat's wake
// (wake_foam.gdshader). The same Gerstner maths as the water
// (water.gdshaderinc) and Waves (scripts/sea/waves.gd). Sea.apply_waves_to
// sets the wave uniforms; the script that owns the material sets sea_level.

// The waves, as the Sea hands them to the water (Sea.apply_waves_to).
uniform int wave_count = 0;
uniform vec4 wave_a[4];
uniform vec4 wave_b[4];
uniform float wave_time = 0.0;
// The sea's still level (its node's height).
uniform float sea_level = 0.0;

// The surface point the still-water point [still] is carried to, and how
// pointed the crest is there (in .w).
vec4 surface(vec2 still) {
	vec3 moved = vec3(0.0);
	float crest = 0.0;
	for (int i = 0; i < wave_count; i++) {
		vec2 dir = wave_a[i].xy;
		float k = wave_a[i].z;
		float phase = k * (dot(dir, still) - wave_a[i].w * wave_time);
		float amp = wave_b[i].x;
		float side = wave_b[i].y;
		moved += vec3(dir.x * side * amp * cos(phase), amp * sin(phase), dir.y * side * amp * cos(phase));
		crest += side * k * amp * sin(phase);
	}
	return vec4(still.x + moved.x, sea_level + moved.y, still.y + moved.z, crest);
}

// The still-water point the waves carry to the world spot [spot] (x, z):
// the waves push points sideways, so to find the surface at a fixed world
// spot (beside a post, under the wake) we search back for where it started.
// Newton's method, the same as Waves.still_point (scripts/sea/waves.gd).
vec2 still_point(vec2 spot) {
	vec2 still = spot;
	for (int step = 0; step < 5; step++) {
		vec2 miss = still - spot;
		float xx = 1.0;
		float xz = 0.0;
		float zz = 1.0;
		for (int i = 0; i < wave_count; i++) {
			vec2 dir = wave_a[i].xy;
			float k = wave_a[i].z;
			float phase = k * (dot(dir, still) - wave_a[i].w * wave_time);
			float push = wave_b[i].y * wave_b[i].x;
			miss += dir * push * cos(phase);
			float bend = -push * k * sin(phase);
			xx += bend * dir.x * dir.x;
			xz += bend * dir.x * dir.y;
			zz += bend * dir.y * dir.y;
		}
		float det = xx * zz - xz * xz;
		if (abs(det) < 0.001) {
			still -= miss;
		} else {
			still -= vec2(zz * miss.x - xz * miss.y, xx * miss.y - xz * miss.x) / det;
		}
	}
	return still;
}

// The way the most peaked layer rolls: the way spray is blown off it.
vec2 blown() {
	vec2 dir = vec2(0.0, -1.0);
	float most = -1.0;
	for (int i = 0; i < wave_count; i++) {
		float peak = wave_b[i].y * wave_a[i].z * wave_b[i].x;
		if (peak > most) {
			most = peak;
			dir = wave_a[i].xy;
		}
	}
	return dir;
}
