// Thins foliage out between the camera and the player, and right in front of
// the camera (#635), so the follow camera can see through a wood. Dithered:
// a fragment is dropped when a screen-space pattern falls below how faded it
// is, so there is nothing to sort and nothing pops, and it costs a few
// multiplies per fragment however many trees there are. Mirrors
// FoliageFade.amount_at() in scripts/terrain/foliage_fade.gd: change both
// together. FoliageFade sets these on every leaf material each frame.
uniform vec3 fade_camera = vec3(0.0);
uniform vec3 fade_focus = vec3(0.0);
// Radius of the tube from camera to player inside which leaves thin out;
// zero turns the fade off (any other camera than the follow camera).
uniform float fade_tube = 0.0;
// How far in front of the camera everything thins out.
uniform float fade_near = 3.0;
// How close to the player's end the tube stops, so the canopy over their
// head stays.
uniform float fade_clear = 2.5;
// Leaves below this height are left alone (grass, low bushes).
uniform float fade_floor = -1000.0;

// 0 is fully there, 1 fully gone.
float foliage_fade_amount(vec3 world) {
	if (fade_tube <= 0.0) {
		return 0.0;
	}
	vec3 ray = fade_focus - fade_camera;
	float span = max(length(ray), 0.001);
	vec3 dir = ray / span;
	vec3 rel = world - fade_camera;
	float along = dot(rel, dir);
	float off = length(rel - dir * along);
	float between = (1.0 - smoothstep(fade_tube * 0.55, fade_tube, off))
			* smoothstep(0.0, 1.0, along)
			* (1.0 - smoothstep(span - fade_clear, span - fade_clear * 0.45, along));
	float close = 1.0 - smoothstep(fade_near * 0.5, fade_near, length(rel));
	return max(between, close) * smoothstep(fade_floor, fade_floor + 0.8, world.y);
}

// Whether to drop this fragment (call discard when true).
bool foliage_fade_drops(vec3 world, vec2 frag) {
	float amount = foliage_fade_amount(world);
	if (amount <= 0.0) {
		return false;
	}
	float noise = fract(52.9829189 * fract(dot(frag, vec2(0.06711056, 0.00583715))));
	return noise < amount;
}
