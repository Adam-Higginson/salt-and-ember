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
// The Guardian opens a small pocket in the bank, leaving distant fog intact.
uniform vec3 flame;
uniform float shelter = 0.0;
uniform vec4 albedo : source_color = vec4(0.6, 0.66, 0.74, 1.0);
// Its own faint light, linear (not a picked colour), so it reads as pale murk.
uniform vec4 emission = vec4(0.0, 0.0, 0.0, 1.0);
// How much brighter than that it glows, inside the bank.
uniform float glow_gain = 4.0;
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


void fog() {
	vec3 p = WORLD_POSITION / billow_size + drift * TIME / billow_size;
	float big = texture(billows, p).r;
	float small = texture(billows, p * 2.7 + vec3(0.37, 0.11, 0.53) - drift * TIME * 0.02).r;
	float billow = clamp(big * 0.7 + small * 0.3, 0.0, 1.0);
	float body = mix(1.0, smoothstep(0.25, 0.75, billow) * 1.6, breakup);
	float over = (UVW.y) * SIZE.y;
	float low = 1.0 - smoothstep(low_height * 0.4, low_height * 2.5, over + (billow - 0.5) * 8.0);
	low = mix(low, 1.0, 0.25) * (1.0 - smoothstep(0.85, 1.0, UVW.y));
	vec3 inside = min(UVW, 1.0 - UVW);
	// The front of the box is its -z face in its own space.
	float front = smoothstep(0.0, soft_front, UVW.z + (billow - 0.5) * 0.06);
	float sides = smoothstep(0.0, 0.08, min(inside.x, 1.0 - UVW.z));
	float mist = 1.0;
	if (shelter > 0.0) {
		mist = mix(0.12, 1.0, smoothstep(shelter * 0.53, shelter, distance(WORLD_POSITION, flame)));
	}
	DENSITY = density * body * low * front * sides * mist;
	if (beacon_front.w > 0.0) {
		float d = distance(WORLD_POSITION, beacon_front.xyz) - beacon_front.w;
		DENSITY *= smoothstep(-4.0, 4.0, d + (billow - 0.5) * 4.0);
	}
	ALBEDO = albedo.rgb;
	float leading = 1.0 - smoothstep(0.0, 0.3, UVW.z);
	EMISSION = emission.rgb * glow_gain * (1.0 + front_glow * leading * billow) * mist;
}
