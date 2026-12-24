// The storm's fog bank (#747): real volumetric fog, rolling in from the beacon
// in drifting billows like the banks round the horizon, so thick inside that
// only a few metres can be seen, and lit from within by whatever burns in it
// (the lamps, the lantern). IslandStorm stands the box with its front at the
// fog's front and sets the density, colour and glow.
shader_type fog;

// A nonzero radius opens a pocket of clear air around the relit beacon.
uniform vec4 beacon_front = vec4(0.0);

// How thick it is at most, per metre (IslandStorm sets it).
uniform float density = 0.0;
#include "res://shaders/lantern_mist.gdshaderinc"
uniform vec4 albedo : source_color = vec4(0.6, 0.66, 0.74, 1.0);
// Its own faint light, linear (not a picked colour), so it reads as pale murk.
uniform vec4 emission = vec4(0.0, 0.0, 0.0, 1.0);
// How much brighter than that it glows, inside the bank.
uniform float glow_gain = 4.0;
uniform float night = 0.;
uniform float flash = 0.;
// What a lantern's light turns the edge of the air it keeps clear.
uniform vec3 rim_glow = vec3(.075, .032, .009);
uniform vec3 eye;
// How much brighter its leading billows glow, so the bank shows as a pale
// wall coming over the dark sea.
uniform float front_glow = 3.0;
// The billows: how big (metres across), how fast they drift and which way.
uniform sampler3D billows : repeat_enable;
uniform float billow_size = 22.0;
uniform vec3 drift = vec3(0.6, 0.05, 0.35);
// How much the billows thin it between them (0 even, 1 clear gaps).
uniform float breakup : hint_range(0.0, 1.0) = 0.55;
// Thickest at the ground and sea, thinning out above this height (metres
// over the box's floor) and gone at the top.
uniform float low_height = 24.0;
// How far in from the box's front and sides it takes to thicken, as a share.
uniform float soft_front : hint_range(0.0, 0.5) = 0.12;
// Up to two rooms it seeps into but doesn't fill: their corners in the world, and how
// much of it gets in. A room with no size is no room.
uniform vec3 room_from[2];
uniform vec3 room_to[2];
uniform float room_share : hint_range(0.0, 1.0) = 1.0;


void fog() {
	vec3 p = WORLD_POSITION / billow_size + drift * TIME / billow_size;
	float big = texture(billows, p).r;
	// The high folds travel with the wind. Shear the underside back across
	// them and let it tear into finer strands as it passes the viewer.
	vec3 warp = vec3(big - .5, .5 - big, big * .5);
	vec3 crosswind = vec3(-.063, .008, .025) * TIME;
	float roll = texture(billows, p * vec3(1.8, 2.5, 1.8) + crosswind + warp * .6).r;
	float close = 1. - smoothstep(12., 32., distance(WORLD_POSITION, eye));
	float silk = .5;
	if (close > 0.) {
		vec3 fine = p * vec3(3., 8., 3.) + .39 * warp + .23 * roll;
		silk = texture(billows, fine - crosswind * 2.6).r;
	}
	float billow = big * .52 + roll * .48 + (silk - .5) * close * .22;
	float body = mix(1.0, smoothstep(0.25, 0.75, billow) * 1.6, breakup);
	float fold = smoothstep(.37, .64, billow);
	float lace = smoothstep(.39, .73, silk) * close;
	body *= mix(1., .35 + fold * 1.25 + lace * .45, night);
	float over = (UVW.y) * SIZE.y;
	float low = 1.0 - smoothstep(low_height * 0.4, low_height * 2.5, over + (billow - 0.5) * 8.0);
	low = mix(low, 1.0, 0.25) * (1.0 - smoothstep(0.85, 1.0, UVW.y));
	vec3 inside = min(UVW, 1.0 - UVW);
	// The front of the box is its -z face in its own space.
	float front = smoothstep(0.0, soft_front, UVW.z + (billow - 0.5) * 0.06);
	float sides = smoothstep(0.0, 0.08, min(inside.x, 1.0 - UVW.z));
	vec2 rim = lantern_mist(WORLD_POSITION, billow, TIME);
	float mist = mix(.1, 1., rim.x);
	DENSITY = density * body * low * front * sides * mist;
	if (beacon_front.w > 0.0) {
		float d = distance(WORLD_POSITION, beacon_front.xyz) - beacon_front.w;
		DENSITY *= smoothstep(-4.0, 4.0, d + (billow - 0.5) * 4.0);
	}
	ALBEDO = albedo.rgb;
	float leading = 1.0 - smoothstep(0.0, 0.3, UVW.z);
	// A slow pulse moves across the storm. A strike catches the edges
	// first, with pockets of darkness between the lit folds.
	float edge = 4. * fold * (1. - fold);
	float surge = sin(dot(WORLD_POSITION, vec3(.19, .1, -.14)) + TIME * .82 + big * 5.);
	float stirring = smoothstep(.22, 1., surge);
	vec3 under = vec3(.20, .10, .45) * (edge * (.48 + stirring) + lace * .32);
	vec3 lit = vec3(.92, .66, 1.65) * flash * (.28 + edge + stirring);
	vec3 hue = mix(vec3(1.), vec3(.81, .69, .82) + under + lit, night);
	ALBEDO *= mix(vec3(1.), vec3(1., .94, 1.), night);
	EMISSION = emission.rgb * hue * glow_gain * (1. + front_glow * leading * billow) * mist;
	float seeps = 1.0;
	for (int i = 0; i < 2; i++) {
		vec3 in_ = step(room_from[i], WORLD_POSITION) * step(WORLD_POSITION, room_to[i]);
		seeps = mix(seeps, room_share, in_.x * in_.y * in_.z);
	}
	DENSITY *= seeps;
	EMISSION *= seeps;
	EMISSION += rim_glow * rim.y * seeps * (.16 + lace)
			* smoothstep(1.6, 4.5, distance(eye, WORLD_POSITION));
}
