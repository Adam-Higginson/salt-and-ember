// The body of the sea shaders: water.gdshader (opaque, the night seas) and
// water_clear.gdshader (see-through near the surface, home waters' dusk).
// Everything is shared; the see-through part is only compiled in when the
// shader defines CLEAR_WATER.
//
// water_passing.gdshader defines PASSING_WATER too, for a ship that never moves
// (the reimagined Salt and Ember): the sea slides past her instead. Its
// patterns are looked up at SEA_AT, a spot on the water, rather than a spot in
// the world; for every other sea the two are the same.
#ifdef PASSING_WATER
// How far the water has slid, in metres (x and z).
uniform vec2 gone_by = vec2(0.0);
#define SEA_AT(spot) ((spot) - gone_by)
#else
#define SEA_AT(spot) (spot)
#endif


// --- Waves (set by Sea from a WaveSettings resource) ----------------------
uniform int wave_count = 0;
// Per layer: direction x, direction z, wave number, speed.
uniform vec4 wave_a[4];
// Per layer: amplitude, sideways push, unused, unused.
uniform vec4 wave_b[4];
// Seconds, already multiplied by the settings' time scale.
uniform float wave_time = 0.0;
// Sheltered water (#905): x and z of its middle, how far out it's calm, and how far out
// the waves are whole again. 0 is none. [Sea] works out heights with the same sum.
uniform vec4 calm_pools[4];
const float CALM_LEFT = 0.06;

float calm_at(vec2 spot) {
	float calm = 0.0;
	for (int i = 0; i < calm_pools.length(); i++) {
		if (calm_pools[i].w > 0.0) {
			calm = max(calm, 1.0 - smoothstep(calm_pools[i].z, calm_pools[i].w,
					distance(spot, calm_pools[i].xy)));
		}
	}
	return calm;
}

// --- The ship (for the hull cut-out, the hull foam and the wake) ----------
uniform mat4 hull_inverse = mat4(1.0);
// Half the hull's width (x) and length (y), in metres: the box from the
// stern to where the bow starts.
uniform vec2 hull_half = vec2(6.0, 15.0);
// How far the pointed bow reaches forward of the box, at the waterline.
uniform float bow_reach = 0.0;
// How strong the wake is: 0 moored, 1 at full sail.
uniform float wake = 0.0;
// How far astern the wake's foam lasts before it's all broken up, in metres.
uniform float wake_length = 42.0;

// --- Weather ---------------------------------------------------------------
// Rain intensity, 0 to 1: how many rain rings dimple the surface.
uniform float rain = 0.0;
// How the rain marks the water (#747). Close by, each drop spreads a ring
// that tilts the water, breaking up whatever it mirrors, and is painted pale
// on the side the light catches, with a fleck where it struck: how strongly
// it's painted, how far apart the drops are (metres) and how much the rings
// tilt the water. Further off, where a ring would be smaller than a pixel,
// the strikes shimmer as a fine speckle ([rain_speckle]) in squalls that
// drift with the wind, and the water's mirror dulls ([rain_dulling]).
uniform float rain_marks = 0.75;
uniform float rain_ring_size = 0.28;
uniform float rain_ring_tilt : hint_range(0.0, 2.0) = 0.35;
uniform float rain_speckle : hint_range(0.0, 2.0) = 1.0;
uniform float rain_dulling : hint_range(0.0, 1.0) = 0.5;
// Further off, rings a few metres across ([rain_wide_size] metres a cell) so
// they still show at play distance, and a fine broken shimmer that grows with
// distance ([rain_glitter]) so the far water reads evenly beaten by the rain.
uniform float rain_wide_size = 1.7;
uniform float rain_wide_tilt : hint_range(0.0, 2.0) = 0.6;
uniform float rain_glitter : hint_range(0.0, 2.0) = 1.0;
global uniform vec2 wind_direction;
global uniform float wind_strength;
// How far the wind has carried things, in strength-seconds: a change of
// strength speeds what rides on it rather than jumping it.
global uniform vec2 wind_travel;

// --- Look ------------------------------------------------------------------
uniform vec4 deep_color : source_color = vec4(0.025, 0.06, 0.075, 1.0);
uniform vec4 crest_color : source_color = vec4(0.07, 0.22, 0.23, 1.0);
uniform vec4 foam_color : source_color = vec4(0.62, 0.68, 0.7, 1.0);
uniform float roughness_water : hint_range(0.0, 1.0) = 0.04;
// Seamless normal maps scrolled against each other for the fine chop.
uniform sampler2D detail_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float detail_scale = 0.06;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.5;
// A seamless noise for breaking up foam.
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
// How pointed a crest must be before it foams.
uniform float crest_foam_from : hint_range(0.0, 1.0) = 0.55;
uniform float hull_foam_width = 1.4;
// How much wider the foam at the bow grows while the ship is under way.
uniform float bow_wave = 1.6;
// Pale glowing plankton stirred up in the foam along the hull and the wake.
uniform vec4 glimmer_color : source_color = vec4(0.25, 0.85, 0.8, 1.0);
uniform float glimmer : hint_range(0.0, 4.0) = 1.2;
// How much crests and foam glow by themselves at night.
uniform float night_glow : hint_range(0.0, 2.0) = 0.6;
// The misty sky the surface mirrors at glancing angles.
uniform vec4 sky_reflection : source_color = vec4(0.2, 0.24, 0.28, 1.0);

// The Grave of the Lanterns far below (#182): a few faint warm lights deep
// under the surface. grave is how much shows, 0 (the open sea) to 1; set by
// the Sea from a cutscene's @grave cue.
uniform float grave = 0.0;
uniform vec4 grave_color : source_color = vec4(1.0, 0.55, 0.2, 1.0);
uniform float grave_energy = 0.45;
// What share of the places one could be actually has a light.
uniform float grave_share : hint_range(0.0, 1.0) = 0.06;

// --- Dusk (home waters) ---------------------------------------------------
// Everything below defaults to "off", so the night sea (the Grave, the ship's
// sea) looks exactly as before. Home waters' own material turns it on.
// How much the surface mirrors the dusk sky below instead of the flat
// [sky_reflection] colour: 0 is the night sea, 1 the dusk sky.
uniform float reflect_sky : hint_range(0.0, 1.0) = 0.0;
// The dusk sky as the water sees it: the horizon, the rosy middle, overhead.
// Match these to the sky shader's colours.
uniform vec4 sky_horizon : source_color = vec4(1.0, 0.42, 0.16, 1.0);
uniform vec4 sky_mid : source_color = vec4(0.66, 0.34, 0.55, 1.0);
uniform vec4 sky_zenith : source_color = vec4(0.1, 0.07, 0.27, 1.0);
// The direction towards the sun (world space) and its colour. Match the Sun
// node's direction (the sky shader reads the light itself; a surface
// shader can't, so it's set here).
uniform vec3 sky_sun_direction = vec3(-0.37, 0.055, -0.93);
uniform vec4 sky_sun_color : source_color = vec4(1.0, 0.66, 0.34, 1.0);
// How sharply the water turns reflective at a glancing angle (the Fresnel
// power: smaller reflects more, from nearer).
uniform float fresnel_power : hint_range(1.0, 8.0) = 4.0;
// Broken painted streaks of sunlight on the swell, towards the sun: how
// strong (0 is none), how wide the streak is, and its colour. Pinned to the
// world, so it doesn't swim as the camera moves.
uniform float glitter : hint_range(0.0, 8.0) = 0.0;
uniform float glitter_width : hint_range(0.0, 1.0) = 0.5;
uniform vec4 glitter_color : source_color = vec4(1.0, 0.78, 0.5, 1.0);
// Far water melts into [far_color] between [far_start] and [far_end] metres
// from the camera, as much as [far_blend] (0 is none).
uniform float far_blend : hint_range(0.0, 1.0) = 0.0;
uniform vec4 far_color : source_color = vec4(0.5, 0.34, 0.52, 1.0);
uniform float far_start = 40.0;
uniform float far_end = 260.0;
// The horizon's haze (#318): the far water melts into the sky just over the
// horizon that way, warm towards the sun and rose away, between
// [horizon_haze_start] and [horizon_haze_end] metres from the camera, as much
// as [horizon_haze] (0 is none), so the sea meets the sky softly, as a real
// horizon does.
uniform float horizon_haze : hint_range(0.0, 1.0) = 0.0;
// The sky's colour over the horizon, towards the sun and away from it. These
// are the sky shader's horizon_color and horizon_away_color (a test keeps them
// the same at every step of the evening), kept apart from the [sky_horizon]
// the water mirrors, so the near sea stays navy (#542).
uniform vec4 horizon_haze_color : source_color = vec4(1.0, 0.42, 0.16, 1.0);
uniform vec4 horizon_haze_color_away : source_color = vec4(1.0, 0.42, 0.16, 1.0);
// Multiplies them: white is the sky's own colour.
uniform vec4 horizon_haze_tint : source_color = vec4(1.0);
uniform float horizon_haze_start = 450.0;
uniform float horizon_haze_end = 1150.0;
// The very edge (#542): between [horizon_fade_start] and [horizon_fade_end]
// metres the see-through water fades out altogether, so the sky itself shows
// there and the two meet with no line. Haze alone can't do it: the fog cools
// the far water after it's painted, but never the sky behind. Only the clear
// water fades, and only where [horizon_haze] is on.
uniform float horizon_fade_start = 350.0;
uniform float horizon_fade_end = 1100.0;
// 0 is soft foam; towards 1 it's cut into crisp painted shapes.
uniform float foam_crisp : hint_range(0.0, 1.0) = 0.0;
// Painted wave shapes: a few short peaked waves (a few metres long) worked
// into the surface's slope per pixel, on top of the swell that moves the
// mesh. How strong (0 is none), the longest one's length in metres, and how
// fast they run.
uniform float paint_waves : hint_range(0.0, 2.0) = 0.0;
uniform float paint_wave_length : hint_range(1.0, 40.0) = 7.0;
uniform float paint_wave_speed : hint_range(0.0, 3.0) = 1.0;
// Cuts the mirrored sky into this many flat steps of brightness, so wave
// faces read as painted strokes (0 is smooth, off).
uniform float reflection_bands : hint_range(0.0, 8.0) = 0.0;
// The least share of the sky the water mirrors, even looking straight
// down, so near wave faces still catch the sky (0 is physical, the night sea).
uniform float reflection_floor : hint_range(0.0, 1.0) = 0.0;
// The long column of sun on the water: its strength (0 is none) and how wide
// it is (as a sideways angle from the camera).
uniform float sun_path : hint_range(0.0, 4.0) = 0.0;
uniform float sun_path_width : hint_range(0.005, 0.3) = 0.06;
// Painted clouds in the mirrored sky (the sky's own clouds can't be read by
// a surface shader): how much, how big, and their lit and shaded colours.
uniform float sky_clouds : hint_range(0.0, 1.0) = 0.0;
uniform float sky_cloud_scale : hint_range(0.05, 4.0) = 0.6;
uniform vec4 sky_cloud_lit : source_color = vec4(0.95, 0.5, 0.33, 1.0);
uniform vec4 sky_cloud_shade : source_color = vec4(0.4, 0.27, 0.5, 1.0);
// The engine's own specular reflection (sun highlight and the blurred sky
// cube map). 0.5 is Godot's default.
uniform float sky_specular : hint_range(0.0, 1.0) = 0.5;
// Painted foam caps on the peaked crests (see WaveLayer.peak): how much (0 is
// none, the night sea, which keeps the older crest foam), and how soft the
// cap's edge is. Pinned to the water, broken by a brush-like noise and
// drawn out along the crest.
uniform float crest_paint : hint_range(0.0, 1.0) = 0.0;
uniform float crest_softness : hint_range(0.01, 0.5) = 0.12;
// How much of the sun's colour the foam caps catch on the side facing it.
uniform float crest_sun : hint_range(0.0, 4.0) = 0.0;
// With the dusk sky mirrored (reflect_sky), how much a wave face that bounces
// the view down into the sea mirrors dark water instead of the sky: 0 mirrors
// the sky as before; towards 1, steep waves' backs stop glaring pale.
uniform float self_shade : hint_range(0.0, 1.0) = 0.0;

#ifdef PASSING_WATER
// How much of a light reaches a spot on the water past her, 0 to 1: the more of
// her hull the line between them crosses, the less, so her shadow has a soft edge.
float past_her(vec2 spot, vec2 lamp) {
	vec2 way = lamp - spot + vec2(0.0001);
	vec2 a = (vec2(-6.0, -10.0) - spot) / way;
	vec2 b = (vec2(6.0, 12.0) - spot) / way;
	vec2 near = min(a, b);
	vec2 far = max(a, b);
	float crossed = min(min(far.x, far.y), 1.0) - max(max(near.x, near.y), 0.0);
	return 1.0 - smoothstep(0.0, 5.0, crossed * length(way));
}
#else
// The other seas have no ship to shade them.
#define past_her(spot, lamp) 1.0
#endif

#ifdef CLEAR_WATER
// --- See-through (water_clear.gdshader only) -------------------------------
// What's under the surface, read back from the screen, and how deep it is.
uniform sampler2D under_screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D under_depth : hint_depth_texture, filter_nearest, repeat_disable;
// How see-through the water is right at the surface, looking down, 0 to 1.
uniform float clarity : hint_range(0.0, 1.0) = 0.0;
// Beer-Lambert absorption: after [clear_depth] metres of water, light is
// tinted by [clear_tint] (red goes first, then green: deep water turns blue).
// Twice as deep, twice over.
uniform float clear_depth : hint_range(0.1, 10.0) = 1.5;
uniform vec4 clear_tint : source_color = vec4(0.25, 0.4, 0.6, 1.0);
// How far the waves bend what's seen through them, as a share of the screen.
uniform float refraction : hint_range(0.0, 0.1) = 0.02;
// Over the shallows of sheltered water the bed shows bright and plain, for seeing fish:
// [shallows] is how much of this it takes, down to [shallows_deep] metres. There the
// water takes [shallows_depth] and [shallows_tint] for its clear_depth and clear_tint,
// lies stiller and mirrors less, and its foam is a thin line.
uniform float shallows : hint_range(0.0, 1.0) = 1.0;
uniform float shallows_deep : hint_range(0.1, 5.0) = 1.2;
uniform float shallows_depth : hint_range(0.1, 10.0) = 1.5;
uniform vec4 shallows_tint : source_color = vec4(0.36, 0.90, 0.86, 1.0);
uniform float shallows_foam : hint_range(0.02, 1.0) = 0.12;
// How broad the line of foam is where sheltered water runs out on a beach (1 is a thread).
uniform float lapping_width : hint_range(0.5, 5.0) = 1.0;
// Contact foam (#259): a painted band of foam wherever the water meets
// something (a pile, the boat, a rock, the shore), found from the depth
// texture. How much (0 is off), how far out it reaches (in metres of water
// between the surface and what's behind it), how much wider it swells as a
// wave lifts the water, and how much of the sun's colour it catches on the
// side facing the sun.
uniform float edge_foam : hint_range(0.0, 1.0) = 0.0;
uniform float edge_foam_width : hint_range(0.05, 3.0) = 0.6;
uniform float edge_foam_swell : hint_range(0.0, 2.0) = 0.6;
uniform float edge_foam_sun : hint_range(0.0, 4.0) = 0.0;

// What lies behind the water at screen spot [uv], as a world-space point.
vec3 behind_water(vec2 uv, mat4 inv_projection, mat4 inv_view) {
	float depth_at = texture(under_depth, uv).r;
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, depth_at, 1.0);
	view.xyz /= view.w;
	return (inv_view * vec4(view.xyz, 1.0)).xyz;
}

// About how far the water at [world] (seen at screen spot [uv], [eye_dist]
// metres from the camera) is from the nearest solid thing: the least
// distance to what's behind the water at the spot itself and at six spots
// round it, [reach] metres apart. A spot that sees something nearer the
// camera than the water (the boat's side in front of it) is skipped, so
// things in front don't throw a halo of foam on the water behind them.
float contact_gap(vec3 world, vec2 uv, float eye_dist, float reach, float turn,
		mat4 projection, mat4 inv_projection, mat4 inv_view, vec3 eye) {
	vec2 tap = vec2(reach * projection[0][0], reach * projection[1][1]) / max(eye_dist, 0.1) * 0.5;
	tap = min(tap, vec2(0.04));
	float gap = 1e4;
	for (int i = 0; i < 7; i++) {
		vec2 offset = vec2(0.0);
		if (i > 0) {
			float angle = float(i) * 1.0472 + turn;
			offset = vec2(cos(angle), sin(angle)) * tap;
		}
		vec3 hit = behind_water(uv + offset, inv_projection, inv_view);
		if (length(hit - eye) < eye_dist - 0.3) {
			continue;
		}
		gap = min(gap, length(hit - world));
	}
	return gap;
}

// Warm light on the water (#274): the long, wobbly streak each lit lamp and
// window lays on the sea, set every frame by LampReflections
// (scripts/sea/lamp_reflections.gd). How many are lit (never more than
// LAMP_LIMIT), where each one is (xyz) and how bright (w), and its colour
// (linear, already warmed).
#define LAMP_LIMIT 16
uniform int lamp_count = 0;
uniform vec4 lamp_spot[LAMP_LIMIT];
uniform vec4 lamp_color[LAMP_LIMIT];
// How strong the streaks are (0 is none). How far a wave face may be tilted
// from the perfect mirror and still catch a lamp, across the streak (its
// width) and along it (its length), as a slope. How far from its lamp a
// streak reaches before it's half as bright, in metres. How much the
// ripples break it into dashes: 0 is a smooth column on the swell, 1 only
// the faces that catch it.
uniform float lamp_streaks : hint_range(0.0, 8.0) = 0.0;
uniform float lamp_streak_width : hint_range(0.01, 1.0) = 0.06;
uniform float lamp_streak_length : hint_range(0.01, 1.0) = 0.3;
uniform float lamp_reach : hint_range(1.0, 200.0) = 30.0;
uniform float lamp_break : hint_range(0.0, 1.0) = 0.8;

// The lamps' light on the water at [world], seen from [eye]. Every wave face
// is a little mirror: for each lamp, the slope a face here would need to
// bounce its light to the eye is set against the slope it has. [n] has
// every ripple, for the broken dashes; [n_swell] only the big waves, for
// the softer column the dashes sit in. Seen low across the water, faces a
// long way nearer or further along the line to the lamp need only a little
// more tilt, but a step sideways needs a lot: so each reflection draws out
// into a long thin column towards the eye, and the waves make it wobble.
vec3 lamp_light(vec3 world, vec3 eye, vec3 n, vec3 n_swell) {
	vec3 lit = vec3(0.0);
	vec3 to_eye = normalize(eye - world);
	vec2 have = n.xz / max(n.y, 0.1);
	vec2 have_swell = n_swell.xz / max(n_swell.y, 0.1);
	float inv_reach = 1.0 / (lamp_reach * lamp_reach);
	for (int i = 0; i < min(lamp_count, LAMP_LIMIT); i++) {
		vec3 to_lamp = lamp_spot[i].xyz - world;
		// Cheap ways out first (most water is far from most lamps): too far
		// for the light to reach, or the lamp is on the eye's side of this
		// spot, so no face here could turn its light back to the eye.
		float dist_sq = dot(to_lamp, to_lamp);
		float reach = 1.0 / (1.0 + dist_sq * inv_reach);
		if (reach < 0.02 || dot(to_lamp.xz, to_eye.xz) > 0.0) {
			continue;
		}
		reach *= past_her(world.xz, lamp_spot[i].xz);
		vec3 half_way = normalize(to_lamp * inversesqrt(dist_sq) + to_eye);
		vec2 need = half_way.xz / max(half_way.y, 0.1);
		vec2 along = normalize(eye.xz - lamp_spot[i].xz + vec2(0.0001));
		vec2 across = vec2(-along.y, along.x);
		// The column: where the big waves alone would carry the light, long
		// and thin, a soft glow. The dabs: the faces that, with every ripple,
		// really catch it. Their tolerance along the streak is tight, so only
		// the faces turned just right light up, in bands across it (the
		// painted dabs, one per wave face, with dark water between); across
		// it, it's loose, so each dab is wider than the column and tips from
		// side to side with the ripples: the streak wobbles.
		vec2 miss_swell = need - have_swell;
		vec2 off_swell = vec2(dot(miss_swell, along), dot(miss_swell, across))
				/ vec2(lamp_streak_length, lamp_streak_width);
		float lengthwise = exp(-off_swell.x * off_swell.x);
		if (lengthwise < 0.01) {
			continue;
		}
		// Softer and wider than the dabs, so it reads as a glow round them,
		// and shorter, so it doesn't run on as a pole where the dabs thin out.
		float column = exp(-off_swell.x * off_swell.x * 3.0 - off_swell.y * off_swell.y * 0.25);
		vec2 miss = need - have;
		vec2 off = vec2(dot(miss, along), dot(miss, across))
				/ vec2(lamp_streak_length * 0.2, lamp_streak_width * 4.0);
		float dabs = lengthwise * exp(-dot(off, off));
		float streak = mix(column, dabs * 1.5, lamp_break) * reach * lamp_spot[i].w;
		lit += lamp_color[i].rgb * streak;
	}
	return lit * lamp_streaks;
}
#endif

#ifdef REEF_WATER
// World XZ and strength. Only the chalk cove in the first voyage sets this.
uniform vec3 chalk_shore = vec3(0.0);
// XZ of the outer bank. Only the twins' first crossing turns this on.
instance uniform vec3 outer_bank = vec3(0.0);
instance uniform float homeward_light = 0.0;
// The reef's sea only (#1143): shaders/reef/reef_sea.gdshader. Nothing else defines it.
#include "res://shaders/reef/reef_optics.gdshaderinc"
uniform sampler2D bed_map : repeat_disable, filter_linear;
#include "res://shaders/reef/reef_surf.gdshaderinc"
varying vec2 v_surf_at;
// A light close under the surface, seen from the air: where, and how strong.
uniform vec4 glow_below = vec4(0.0, -1000.0, 0.0, 0.0);
uniform sampler2D bed_facings : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec4 swim_rings[12];
// 1 while whoever is looking is under the water: the top of the sea is not drawn then.
uniform float eye_under = 0.0;
uniform float from_air = 1.0;
// The height fog the land's air has, painted on the sea here so there is none under it.
uniform vec4 sea_mist : source_color = vec4(0.32, 0.28, 0.5, 0.0);
// How much of the reef shows from the air, and how fast that goes as you look further off.
uniform float reef_shows : hint_range(0.0, 1.0) = 1.0;
float bed_share(vec2 spot) {
	vec2 uv = (spot + vec2(128.5)) / vec2(256.0, 384.0);
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return 1.0;
	}
	return mix(1.0, 0.22, textureLod(bed_map, uv, 0.0).g);
}
#endif

varying vec3 v_world;
varying vec3 v_normal;
varying float v_height;
varying float v_crest;
// The way the most peaked layer rolls (x, z), to draw foam along its crests.
varying vec2 v_wave_dir;

// Signed distance from the hull's waterline outline (negative inside), in
// metres: a box from the stern forward, then a pointed bow. The outline is a
// polygon, and this is the usual signed distance to a polygon: the nearest
// edge gives the distance, and counting edge crossings gives the sign.
#ifdef PASSING_WATER
// The new ship's real waterline: how far aft, and half her breadth there
// (skin() at y 0 in tools/ship/make_salt_and_ember.py).
const vec2 WATERLINE[12] = { vec2(0.0, -16.4), vec2(0.97, -15.09), vec2(1.98, -13.76), vec2(3.51, -11.91),
		vec2(4.89, -9.99), vec2(6.11, -7.0), vec2(6.68, -4.0), vec2(6.95, -1.0), vec2(6.95, 6.0),
		vec2(6.66, 9.0), vec2(5.8, 12.0), vec2(0.0, 12.4) };

float hull_distance(vec3 world) {
	vec2 p = (hull_inverse * vec4(world, 1.0)).xz;
	p.x = abs(p.x);
	float d = 1e6;
	bool inside = false;
	for (int i = 0; i < 11; i++) {
		vec2 e = WATERLINE[i + 1] - WATERLINE[i];
		vec2 w = p - WATERLINE[i];
		vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
		d = min(d, dot(b, b));
		if (p.y >= WATERLINE[i].y && p.y < WATERLINE[i + 1].y) {
			inside = p.x < WATERLINE[i].x + e.x * w.y / e.y;
		}
	}
	// Drawn in a little: she is narrower lower down, where a trough bares her.
	return (inside ? -sqrt(d) : sqrt(d)) + 0.35;
}
#else
float hull_distance(vec3 world) {
	vec2 p = (hull_inverse * vec4(world, 1.0)).xz;
	float hx = hull_half.x;
	float hz = hull_half.y;
	vec2 v[9] = {
		vec2(hx, hz), vec2(-hx, hz), vec2(-hx, -hz),
		vec2(-hx * 0.87, -hz - bow_reach * 0.48), vec2(-hx * 0.53, -hz - bow_reach * 0.83),
		vec2(0.0, -hz - bow_reach),
		vec2(hx * 0.53, -hz - bow_reach * 0.83), vec2(hx * 0.87, -hz - bow_reach * 0.48),
		vec2(hx, -hz)
	};
	float d = dot(p - v[0], p - v[0]);
	float s = 1.0;
	for (int i = 0; i < 9; i++) {
		int j = (i + 8) % 9;
		vec2 e = v[j] - v[i];
		vec2 w = p - v[i];
		vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
		d = min(d, dot(b, b));
		bvec3 c = bvec3(p.y >= v[i].y, p.y < v[j].y, e.x * w.y > e.y * w.x);
		if (all(c) || all(not(c))) {
			s *= -1.0;
		}
	}
	return s * sqrt(d);
}
#endif

// Centre (world XZ), strength and clock of the thing that passes under
// the chain. Only the surface in TheBreak ever receives this parameter.
#include "res://shaders/sounding.gdshaderinc"
instance uniform vec4 undertow = vec4(0.0);

instance uniform vec4 beacon_front = vec4(0.0);
instance uniform vec4 break_far = vec4(0.0);
instance uniform vec4 break_mid = vec4(0.0);
instance uniform vec4 break_near = vec4(0.0);
varying float v_break_foam;

// Height, radial derivative and aerated wake. Same wave as Sea.impact_height.
void surge(vec4 hit, vec2 point, inout float height, inout vec2 slope, inout float froth) {
	if (hit.w <= 0.0) { return; }
	vec2 p = point - hit.xy;
	float r = length(p);
	float age = hit.z;
	float d = r - age * 10.0;
	float amp = hit.w * smoothstep(0.0, 0.18, age) * (1.0 - smoothstep(3.0, 7.0, age)) / (1.0 + age);
	float crest = exp(-d*d / 16.0) * smoothstep(0.1, 0.45, age);
	float rear = 0.5 * exp(-(d+5.5)*(d+5.5) / 22.0) * smoothstep(0.1, 0.45, age);
	float hole = exp(-r*r / 35.0) * (1.0 - smoothstep(0.0, 0.6, age));
	height += amp * (crest - rear - hole);
	slope += amp * (rear*(d+5.5)/11.0 - crest*d/8.0 + hole*r/17.5) * p/max(r, 0.01);
	froth += (crest + 0.65 * exp(-r*r / 140.0)) * (1.0 - smoothstep(2.0, 7.0, age));
}

float pressure_front(vec2 p) {
	return length(vec2(max(p.x + 23.0, 0.0), p.y)) - 13.0 + max(-p.x - 23.0, 0.0) * 0.24;
}

#ifdef CLEAR_WATER
#include "res://shaders/starback.gdshaderinc"
#endif

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 still = SEA_AT(world.xz);
	vec3 moved = vec3(0.0);
	// Slopes of the surface along x (binormal) and z (tangent).
	vec3 binormal = vec3(1.0, 0.0, 0.0);
	vec3 tangent = vec3(0.0, 0.0, 1.0);
	float crest = 0.0;
	float most_peaked = -1.0;
	v_wave_dir = vec2(0.0, -1.0);
	// How much wave this point has: its colour's alpha. A mesh without
	// colours reads 1 (full waves); the far sea's skirt (SeaSkirt,
	// scripts/sea/sea_skirt.gd) fades its waves out, as its points are too far
	// apart to show them.
	float wave_share = COLOR.a * mix(1.0, CALM_LEFT, calm_at(still));
#ifdef REEF_WATER
	wave_share *= bed_share(still);
#endif
	for (int i = 0; i < wave_count; i++) {
		vec2 dir = wave_a[i].xy;
		float k = wave_a[i].z;
		float phase = k * (dot(dir, still) - wave_a[i].w * wave_time);
		float amp = wave_b[i].x * wave_share;
		float side = wave_b[i].y;
		float s = sin(phase);
		float c = cos(phase);
		moved += vec3(dir.x * side * amp * c, amp * s, dir.y * side * amp * c);
		float ka = k * amp;
		binormal += vec3(-side * dir.x * dir.x * ka * s, dir.x * ka * c, -side * dir.x * dir.y * ka * s);
		tangent += vec3(-side * dir.x * dir.y * ka * s, dir.y * ka * c, -side * dir.y * dir.y * ka * s);
		crest += side * ka * s;
		if (side * ka > most_peaked) {
			most_peaked = side * ka;
			v_wave_dir = dir;
		}
	}
#ifdef REEF_WATER
	v_surf_at = world.xz;
	Surf rolling = surf_at(world.xz);
	moved += vec3(rolling.way.x * rolling.lean, rolling.level, rolling.way.y * rolling.lean);
#endif
	// The mesh is only ever moved, never turned, so a world offset is a local one.
	if (sounding.w > 0.) {
		float radial = length(below(world.xz));
		moved.y += sounding.w * (.25 * (1. - smoothstep(.0, .95, radial))
				- .11 * (1. - smoothstep(.0, .23, abs(radial - 1.05))));
	}
	if (undertow.z > 0.0) {
		vec2 p = world.xz - undertow.xy;
		float front = pressure_front(p);
		float ridge = 1.0 - smoothstep(0.0, 4.5, abs(front));
		moved.y += undertow.z * (ridge * 0.7 - 0.14 * (1.0 - smoothstep(-7.0, 0.0, front)));
	}
#ifdef CLEAR_WATER
	if (starback_time >= 0.0) {
		moved.y += starback_lift(world.xz, starback_time);
	}
#endif
	vec2 gradient = vec2(0.0);
	float froth = 0.0;
	surge(break_far, world.xz + moved.xz, moved.y, gradient, froth);
	surge(break_mid, world.xz + moved.xz, moved.y, gradient, froth);
	surge(break_near, world.xz + moved.xz, moved.y, gradient, froth);
	binormal.y += gradient.x;
	tangent.y += gradient.y;
	v_break_foam = froth;
	VERTEX += moved;
	v_world = world + moved;
	v_normal = normalize(cross(tangent, binormal));
	v_height = moved.y;
	v_crest = crest;
}

// A small random number for a grid cell.
float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

// The rain's drops around [world]: a ring spreading from each, thinning and
// fading as it goes, now and then a fainter one inside it, and a fleck where
// it struck. Drops differ in size, life and strength. Gives the slope the
// rings tilt the water by (xy), how much of a ring's lit side is here, lit
// from [toward] (z), and the strike's fleck (w).
vec4 rain_drops(vec2 world, float time, vec2 toward) {
	vec4 got = vec4(0.0);
	float cell_size = rain_ring_size;
	vec2 base = floor(world / cell_size);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 cell = base + vec2(float(x), float(y));
			float seed = hash(cell);
			// Fewer drops land when the rain is lighter.
			if (seed > rain) {
				continue;
			}
			// Mostly small, now and then a big one.
			float grow = hash(cell + 1.7);
			float size = mix(0.3, 1.5, grow * grow * grow);
			float clock = time / mix(0.6, 1.2, hash(cell + 5.3)) + seed * 13.0;
			float age = fract(clock);
			// Somewhere new in the cell for each drop.
			float turn = floor(clock);
			vec2 centre = (cell + 0.15 + 0.7 * vec2(hash(cell + turn * 0.37 + 3.1),
					hash(cell - turn * 0.53 + 7.7))) * cell_size;
			vec2 away = world - centre;
			float dist = length(away);
			vec2 dir = away / max(dist, 0.0001);
			float reach = cell_size * 0.8 * size;
			float width = mix(0.05, 0.015, age) * reach;
			float strength = (1.0 - age) * (1.0 - age) * mix(0.5, 1.0, hash(cell + 2.9));
			float facing = smoothstep(-0.3, 0.7, dot(dir, toward));
			// A ridge: the water rises on its inner side and falls on its outer.
			float d = (dist - age * reach) / width;
			float band = exp(-d * d);
			got.xy += dir * (-2.0 * d * band) * strength;
			got.z += band * strength * facing;
			if (hash(cell + 9.1) > 0.8) {
				float d2 = (dist - age * reach * 0.55) / (width * 0.8);
				float band2 = exp(-d2 * d2);
				got.xy += dir * (-2.0 * d2 * band2) * strength * 0.45;
				got.z += band2 * strength * 0.45 * facing;
			}
			got.w = max(got.w, (1.0 - smoothstep(0.0, 0.025 * size + 0.012, dist))
					* (1.0 - smoothstep(0.0, 0.08, age)));
		}
	}
	return got;
}

// A strike far off, in cells of [cell_size] metres: a speck that flashes and
// fades, in [share] of the cells at a time.
float rain_speck(vec2 world, float time, float cell_size, float share) {
	vec2 cell = floor(world / cell_size);
	float seed = hash(cell);
	if (seed > share) {
		return 0.0;
	}
	float clock = time * 2.3 + seed * 17.0;
	float turn = floor(clock);
	vec2 at = (cell + 0.2 + 0.6 * vec2(hash(cell + turn * 0.41 + 1.3), hash(cell - turn * 0.29 + 4.1))) * cell_size;
	float speck = 1.0 - smoothstep(0.05, 0.13, distance(world, at) / cell_size);
	return speck * (1.0 - fract(clock));
}

// The rain's rings further off, in cells of [rain_wide_size] metres: fewer and
// broader than [rain_drops], one ring a drop, so a ring is still wider than a
// pixel where the near ones have thinned away. Gives the slope (xy) and how
// much of a ring's lit side is here, lit from [toward] (z).
vec3 rain_wide_rings(vec2 world, float time, vec2 toward) {
	vec3 got = vec3(0.0);
	vec2 base = floor(world / rain_wide_size);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 cell = base + vec2(float(x), float(y));
			float seed = hash(cell + 31.7);
			if (seed > rain) {
				continue;
			}
			float clock = time / mix(0.9, 1.6, hash(cell + 12.1)) + seed * 11.0;
			float age = fract(clock);
			float turn = floor(clock);
			vec2 centre = (cell + 0.2 + 0.6 * vec2(hash(cell + turn * 0.31 + 2.3),
					hash(cell - turn * 0.47 + 6.1))) * rain_wide_size;
			vec2 away = world - centre;
			float dist = length(away);
			vec2 dir = away / max(dist, 0.0001);
			float reach = rain_wide_size * mix(0.35, 0.6, hash(cell + 4.4));
			float width = mix(0.09, 0.045, age) * reach;
			float strength = (1.0 - age) * (1.0 - age);
			float d = (dist - age * reach) / width;
			float band = exp(-d * d);
			got.xy += dir * (-2.0 * d * band) * strength;
			got.z += band * strength * smoothstep(-0.3, 0.7, dot(dir, toward));
		}
	}
	return got;
}

// How much light from the Grave of the Lanterns reaches the surface at
// [world], seen from [eye]. The view ray carries on down through the surface
// to three depths, and at each a few seeded spots hold a dying light. Because
// each is found where the ray reaches its depth, the lights sit under the
// water and slide past each other as the camera moves, as deep things do.
float grave_lights(vec3 world, vec3 eye, float time) {
	vec3 ray = normalize(world - eye);
	// Looking flat across the water, nothing below can be seen.
	if (ray.y > -0.08) {
		return 0.0;
	}
	float lit = 0.0;
	for (int layer = 0; layer < 3; layer++) {
		float depth = 5.0 + float(layer) * 7.0;
		vec2 at = world.xz + ray.xz / -ray.y * depth;
		float cell_size = 4.0 + float(layer) * 2.5;
		vec2 base = floor(at / cell_size);
		for (int x = -1; x <= 1; x++) {
			for (int y = -1; y <= 1; y++) {
				vec2 cell = base + vec2(float(x), float(y)) + float(layer) * 31.0;
				float seed = hash(cell);
				if (seed > grave_share) {
					continue;
				}
				vec2 centre = (cell - float(layer) * 31.0
						+ vec2(hash(cell + 1.3), hash(cell + 5.1)) * 0.6 + 0.2) * cell_size;
				float d = length(at - centre);
				float radius = 0.25 + 0.2 * hash(cell + 9.9);
				// A small core, and a wider faint halo from the water around it.
				float glow = exp(-d * d / (radius * radius))
						+ 0.2 * exp(-d * d / (radius * radius * 9.0));
				float gutter = 0.7 + 0.3 * sin(time * (0.8 + seed * 3.0) + seed * 40.0);
				lit += glow * gutter * (1.0 - float(layer) * 0.3);
			}
		}
	}
	return lit;
}

// The dusk sky in direction [r] (world space, unit): the same gradient and
// sun glow as shaders/painted_sky.gdshader, with painted stand-in clouds
// (coral towards the sun, violet away) when [sky_clouds] is on.
vec3 dusk_sky(vec3 r) {
	float h = clamp(r.y, 0.0, 1.0);
	vec3 c = mix(sky_horizon.rgb, sky_mid.rgb, smoothstep(0.0, 0.12, h));
	c = mix(c, sky_zenith.rgb, smoothstep(0.1, 0.7, h));
	float toward = max(dot(r, normalize(sky_sun_direction)), 0.0);
	c += sky_sun_color.rgb * (pow(toward, 24.0) * 0.35 + pow(toward, 120.0) * 1.0);
	if (sky_clouds > 0.0) {
		vec2 plane = r.xz / (h + 0.25) * sky_cloud_scale;
		float blob = texture(foam_noise, plane * 0.15 + vec2(0.3, 0.1)).r * 0.65
				+ texture(foam_noise, plane * 0.4).r * 0.35;
		float cloud = smoothstep(0.5, 0.6, blob) * smoothstep(0.0, 0.08, h);
		vec3 cloud_col = mix(sky_cloud_shade.rgb, sky_cloud_lit.rgb, smoothstep(0.3, 0.9, toward));
		c = mix(c, cloud_col, cloud * sky_clouds);
	}
	return c;
}

// The sky just over the horizon in the level direction [level] (unit), sun
// glow and all, as shaders/painted_sky.gdshader draws it there.
vec3 horizon_sky(vec3 level) {
	float toward = max(dot(level, normalize(sky_sun_direction)), 0.0);
	vec3 c = mix(horizon_haze_color_away.rgb, horizon_haze_color.rgb,
			smoothstep(0.0, 0.9, toward));
	return c + sky_sun_color.rgb * (pow(toward, 24.0) * 0.35 + pow(toward, 120.0) * 1.0);
}

// The slope (x, z) of the painted waves at [p]: five short waves with peaked
// crests (exp(sin) makes the crest narrow and the trough broad), their
// positions bent by [warp] so the shapes look drawn rather than ruled.
vec2 painted_wave_slope(vec2 p, vec2 warp, float time) {
	vec2 slope = vec2(0.0);
	float angles[5] = {0.15, -0.3, 0.5, -0.65, 0.02};
	float lengths[5] = {1.0, 0.63, 0.42, 0.31, 0.21};
	float steep[5] = {0.4, 0.3, 0.22, 0.16, 0.1};
	for (int i = 0; i < 5; i++) {
		vec2 dir = vec2(sin(angles[i]), -cos(angles[i]));
		float k = 6.2832 / (paint_wave_length * lengths[i]);
		float phase = k * dot(dir, p + warp * (1.0 + float(i) * 0.4))
				- sqrt(9.8 * k) * time * paint_wave_speed;
		float peak = exp(sin(phase) - 1.0);
		slope += dir * steep[i] * peak * cos(phase);
	}
	return slope;
}

void fragment() {
#ifdef REEF_WATER
	if (eye_under > 0.5) {
		discard;
	}
#endif
	vec2 sea_at = SEA_AT(v_world.xz);
	float hull_d = hull_distance(v_world);
	// The hull hides the water inside it; cut it out so it can't show
	// through the galley floor as the swell passes.
	if (hull_d < 0.0) {
		discard;
	}

	float bare = 0.0;
	float glare = 1.0;
	float shore_depth = 1000.0;
#ifdef CLEAR_WATER
	float calm = calm_at(v_world.xz) * shallows;
	if (calm > 0.0) {
		vec3 bed = behind_water(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
		bare = calm * (1.0 - smoothstep(0.0, shallows_deep, v_world.y - bed.y));
		shore_depth = v_world.y - bed.y;
		// No sun on water you can see the bottom of.
		glare = 1.0 - clamp(calm * 1.5, 0.0, 1.0) * (1.0 - smoothstep(0.5, 2.5, shore_depth));
	}
#endif
	float mirror = 1.0 - 0.6 * bare;

	// The fine chop, from two normal maps drifting different ways.
	vec2 uv = sea_at * detail_scale;
	vec3 na = texture(detail_a, uv + vec2(0.02, 0.013) * TIME).xyz * 2.0 - 1.0;
	vec3 nb = texture(detail_b, uv * 1.7 - vec2(0.017, 0.022) * TIME).xyz * 2.0 - 1.0;
	vec2 detail = (na.xy + nb.xy) * detail_strength;
	vec4 drops = vec4(0.0);
	float rain_far = 0.0;
	float wide_lit = 0.0;
	vec2 rings = vec2(0.0);
	if (rain > 0.0) {
		float eye_distance = distance(v_world, CAMERA_POSITION_WORLD);
		// Up close the rings; further off a ring is thinner than a pixel.
		float rain_near = 1.0 - smoothstep(12.0, 35.0, eye_distance);
		rain_far = smoothstep(10.0, 30.0, eye_distance) * rain;
		if (rain_near > 0.0) {
			vec2 toward = normalize(v_world.xz - CAMERA_POSITION_WORLD.xz + vec2(0.0001));
			drops = rain_drops(sea_at, TIME, toward) * rain_near;
		}
		// Past the near rings, broader ones, until they too are too small to see.
		float rain_mid = smoothstep(5.0, 14.0, eye_distance) * (1.0 - smoothstep(70.0, 130.0, eye_distance));
		if (rain_mid > 0.0) {
			vec2 toward = normalize(v_world.xz - CAMERA_POSITION_WORLD.xz + vec2(0.0001));
			vec3 wide = rain_wide_rings(sea_at, TIME, toward) * rain_mid;
			rings += wide.xy * rain_wide_tilt;
			wide_lit = wide.z;
		}
		// Heavy rain beats the fine chop flat; far off the drops roughen it
		// into a dull, broken mirror, finely stippled, which breaks what it
		// mirrors (the moon's glow, the lamps) into flecks.
		detail *= 1.0 - 0.4 * rain;
		vec2 fine = (texture(detail_b, uv * 7.0 + vec2(0.31, -0.27) * TIME).xy * 2.0 - 1.0)
				* smoothstep(12.0, 60.0, eye_distance) * rain * rain_glitter * 0.6;
		rings += drops.xy * rain_ring_tilt + nb.yx * rain_far * rain_dulling * 0.5 + fine;
	}
	vec3 n = normalize(v_normal + vec3(detail.x + rings.x, 0.0, detail.y + rings.y));
	if (paint_waves > 0.0) {
		vec2 warp = vec2(texture(foam_noise, sea_at * 0.02).r,
				texture(foam_noise, sea_at * 0.02 + 0.5).r) * 1.5;
		vec2 waves = painted_wave_slope(sea_at, warp, TIME);
		n = normalize(n - vec3(waves.x, 0.0, waves.y) * paint_waves * mirror);
	}
#ifdef REEF_WATER
	float ring_foam = 0.0;
	Surf surf = surf_at(v_surf_at);
	if (surf.tall > 0.0 || surf.sheet > 0.0) {
		vec2 tilt = surf_slope(v_surf_at, surf.level);
		n = normalize(n - vec3(tilt.x, 0.0, tilt.y) * 0.9);
	}
	// By the eye one ring fills the picture, and would lie across it like a ribbon.
	float ring_tilt = 0.5 * mix(0.25, 1.0, smoothstep(3.0, 11.0, length(v_world - CAMERA_POSITION_WORLD)));
	for (int i = 0; i < 12; i++) {
		if (swim_rings[i].w > 0.0) {
			vec2 off = v_world.xz - swim_rings[i].xy;
			float out_by = length(off);
			float edge = out_by - swim_rings[i].z * 1.7;
			float ring = exp(-edge * edge * 5.0) * swim_rings[i].w * exp(-swim_rings[i].z * 1.5);
			n = normalize(n + vec3(off.x, 0.0, off.y) / max(out_by, 0.05) * sin(edge * 9.0) * ring * ring_tilt);
			ring_foam += exp(-edge * edge * 60.0) * ring * 1.8;
		}
	}
	// A thin line of foam, broken up, and not a hoop.
	ring_foam *= smoothstep(0.38, 0.62, texture(foam_noise, v_world.xz * 0.55).r);

	vec2 cove = v_world.xz - chalk_shore.xy;
	float reach = chalk_shore.z * (1.0 - smoothstep(16.0, 23.0, length(cove)));
	if (reach > 0.0) {
		vec2 grain = texture(detail_b, sea_at * vec2(0.29, 0.78) + vec2(0.021, 0.13) * surf_time).xy - 0.5;
		n = normalize(n + vec3(grain.x, 0.0, grain.y) * reach * 0.35);
	}
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	// Light glows through the wave where the surface is high and thin.
	float glow = clamp(v_height * 0.35 + 0.2, 0.0, 1.0) * clamp(v_crest * 2.0 + 0.4, 0.0, 1.0);
	vec3 water = mix(deep_color.rgb, crest_color.rgb, glow);

#ifdef REEF_WATER
	// The face of a wave about to break is thin, and the light comes through it.
	float face = surf.steep * smoothstep(-surf.front * 1.6, -surf.front * 0.3, surf.behind)
			* (1.0 - smoothstep(0.0, 0.8, surf.behind));
	water = mix(water, crest_color.rgb * 1.25, face * 0.7);
#endif

	// Foam: on sharp crests, hugging the hull, and trailing behind the ship.
	float noise = texture(foam_noise, sea_at * 0.08 + vec2(0.0, TIME * 0.03)).r;
	float foam = smoothstep(crest_foam_from, 1.0, v_crest + noise * 0.25);
	foam = max(foam, smoothstep(0.16, 0.76, v_break_foam * (noise + 0.42)));
	if (crest_paint > 0.0) {
		// Painted caps instead: only at the tips, where the crest is pointed
		// enough, and there broken into a few brush strokes (a noise
		// stretched along the crest), so the cap reads as strokes of paint,
		// not a ruled line or a speckled field.
		vec2 along = vec2(v_wave_dir.y, -v_wave_dir.x);
		vec2 brush_uv = vec2(dot(sea_at, along) * 0.3, dot(sea_at, v_wave_dir) * 0.8);
		float brush = texture(foam_noise, brush_uv + vec2(TIME * 0.01, 0.0)).r;
		float fine = texture(foam_noise, brush_uv * 3.1 + 0.37).r;
		float tip = smoothstep(crest_foam_from, crest_foam_from + crest_softness,
				v_crest + (brush - 0.5) * 0.2);
		float strokes = smoothstep(0.6, 0.7, brush * 0.6 + fine * 0.4);
		foam = tip * strokes;
		foam *= crest_paint;
	}
#ifdef REEF_WATER
	float surf_foam = 0.0;
	float surf_lit = 1.0;
	if (surf.tall > 0.02 || surf.sheet > 0.01) {
		vec2 along_it = vec2(surf.way.y, -surf.way.x);
		// Marks that go with the wave, and marks it leaves lying on the water.
		vec2 riding = vec2(dot(v_surf_at, along_it) * 0.16, surf.behind * 0.22 + surf_time * 0.10);
		float torn = texture(foam_noise, riding).r * 0.65 + texture(foam_noise, riding * 3.1 + 0.4).r * 0.35;
		float lying = texture(foam_noise, v_surf_at * 0.21 + 0.02 * surf_time).r * 0.6
				+ texture(foam_noise, v_surf_at * 0.53).r * 0.4;
		float worth = smoothstep(0.03, 0.16, surf.tall);
		// The tumbling front, whole and white, ragged where it ends.
		float roller = smoothstep(-surf.front * 1.5, -surf.front * 0.5, surf.behind)
				* (1.0 - smoothstep(-0.1, 1.7, surf.behind)) * surf.broken * worth;
		surf_foam = smoothstep(0.42, 0.56, roller * 0.86 + (torn - 0.5) * 1.5);
		// Lumps of it, lit on top and blue underneath, darkest down its front.
		float lumps = texture(foam_noise, riding * 1.7 + 0.21).r * 0.6 + texture(foam_noise, riding * 5.3).r * 0.4;
		float down_front = 1.0 - smoothstep(-surf.front * 1.2, -surf.front * 0.15, surf.behind);
		surf_lit = clamp(smoothstep(0.34, 0.58, lumps + 0.10) - down_front * 0.75, 0.0, 1.0);
		surf_lit = mix(1.0, surf_lit, clamp(roller * 1.6, 0.0, 1.0));
		// The lip, catching the light just before it goes.
		float lip = smoothstep(-0.55, -0.1, surf.behind) * (1.0 - smoothstep(0.1, 0.45, surf.behind))
				* smoothstep(0.65, 1.0, surf.steep) * worth;
		surf_foam = max(surf_foam, smoothstep(0.45, 0.6, lip + (torn - 0.5) * 0.9));
		// Lace left behind it, opening into holes as it dies.
		float dying = surf.broken * worth * smoothstep(0.0, 0.5, surf.since) * exp(-max(surf.since, 0.0) / 1.5);
		surf_foam = max(surf_foam, (1.0 - smoothstep(0.045 * dying, 0.045 * dying + 0.02, abs(lying - 0.5)))
				* smoothstep(0.05, 0.3, dying) * 0.85);
		// And on the sheet that runs up the sand and drains off it.
		float thin = surf.sheet * (1.0 - smoothstep(0.2, 0.7, surf.deep));
		float lace = 0.035 * (1.0 - smoothstep(0.8, 5.0, surf.ran));
		surf_foam = max(surf_foam, (1.0 - smoothstep(lace, lace + 0.018, abs(lying - 0.5)))
				* smoothstep(0.02, 0.1, thin) * 0.9);
	}
	foam *= 1.0 - surf_foam;
#endif
	vec2 local = (hull_inverse * vec4(v_world, 1.0)).xz;
	// Under way, the bow shoulders the water aside in a wider wave of foam.
	float at_bow = smoothstep(-hull_half.y + 3.0, -hull_half.y - bow_reach, local.y);
	float band_width = hull_foam_width * (1.0 + bow_wave * wake * at_bow);
	float hull_band = 1.0 - smoothstep(0.0, band_width, hull_d);
	foam = max(foam, hull_band * smoothstep(0.25, 0.75, noise + 0.25));
	float stirred = hull_band;
	float behind = local.y - hull_half.y;
	if (behind > -1.0 && wake > 0.0) {
		// The wake (#203). Its foam is laid on the water where the ship
		// passed, so it's patterned in the world's space, not the ship's: it
		// stays where it fell and the ship draws away from it, instead of
		// dragging the same stripes along behind her. The newest is a churned
		// band straight astern; it widens, thins and breaks into patches as
		// it ages, and two faint arms spread out at an angle either side.
		float aft = max(behind, 0.0);
		float age = clamp(aft / wake_length, 0.0, 1.0);
		float coarse = texture(foam_noise, sea_at * 0.09 + vec2(TIME * 0.006, 0.0)).r;
		float fine = texture(foam_noise, sea_at * 0.31 - vec2(0.0, TIME * 0.015)).r;
		float churn = coarse * 0.6 + fine * 0.4;
#ifdef PASSING_WATER
		churn = churn * 0.78 + texture(foam_noise, sea_at * 0.55).r * 0.22;
#endif
		float half_width = hull_half.x * (0.45 + aft * 0.045);
		float across = 1.0 - smoothstep(half_width * 0.3, half_width, abs(local.x));
		float band = across * smoothstep(0.38 + age * 0.3, 0.64 + age * 0.3, churn) * 0.8
				* (1.0 - smoothstep(0.55, 1.0, age));
		float arm_out = hull_half.x * 0.75 + aft * 0.34;
#ifdef PASSING_WATER
		arm_out += (coarse - 0.5) * 7.0;  // never a ruled line
#endif
		float arm_off = abs(abs(local.x) - arm_out);
		float arm = (1.0 - smoothstep(0.0, 0.35 + aft * 0.02, arm_off))
				* smoothstep(0.4, 0.7, fine + 0.1) * (1.0 - smoothstep(0.15, 0.9, age)) * 0.4;
		float from_stern = smoothstep(-1.0, 1.5, behind);
		float wake_foam = max(band, arm) * wake * from_stern;
		foam = max(foam, wake_foam);
		stirred = max(stirred, across * (1.0 - age) * wake * from_stern);
	}
	// Painted foam: the soft edge is cut to a narrow one.
	foam = mix(foam, smoothstep(0.42, 0.5, foam), foam_crisp * (1.0 - crest_paint));
#ifdef CLEAR_WATER
	float edge_sunlit = 0.0;
	float edge_band = 0.0;
	if (edge_foam > 0.0) {
		// Contact foam. The gap to the nearest solid thing comes from the
		// depth texture; the band is wider where a wave has lifted the water
		// (it swells up the pile as the crest passes and falls back), its
		// edge broken by a noise drifting on the water, and a second thin
		// line pulses out from it and fades.
		float eye_dist = length(VERTEX);
		float foam_width = mix(edge_foam_width, shallows_foam, calm);
		// Right up close the taps can't reach that far, and foam wider than they do ends
		// in a straight cut.
		float reached = 0.08 * max(eye_dist, 0.1) / max(foam_width * 0.7 * PROJECTION_MATRIX[0][0], 0.01);
		foam_width *= mix(clamp(reached, 0.2, 1.0), 1.0, smoothstep(1.8, 3.2, eye_dist));
		// The taps turn slowly across the water, so their pattern never shows,
		// but neighbouring pixels share it (a fast turn would speckle).
		float turn = texture(foam_noise, sea_at * 0.05).r * 6.2832;
		float gap = contact_gap(v_world, SCREEN_UV, eye_dist, foam_width * 0.7, turn,
				PROJECTION_MATRIX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, CAMERA_POSITION_WORLD);
		float lifted = clamp(v_height * 0.6 + 0.5, 0.0, 1.0);
		float width = foam_width * (1.0 + edge_foam_swell * (lifted - 0.5) * 2.0);
		float broken = texture(foam_noise, sea_at * 0.16 + vec2(TIME * 0.02, -TIME * 0.015)).r;
		float fine = texture(foam_noise, sea_at * 0.42 - vec2(0.0, TIME * 0.04)).r;
		float ragged = (broken * 0.75 + fine * 0.25 - 0.5) * width * 0.7;
		float core = 1.0 - smoothstep(width * 0.55, width * 0.7, gap + ragged);
		float travel = fract(TIME * 0.35 + broken * 0.4);
		float ring_at = width * (0.8 + travel * 0.9);
		float ring = (1.0 - smoothstep(width * 0.06, width * 0.14, abs(gap + ragged * 0.5 - ring_at)))
				* (1.0 - travel) * smoothstep(0.35, 0.5, fine);
		edge_band = max(core, ring * 0.8);
		if (calm > 0.0) {
			// On a sheltered beach it goes by how deep the water is, which is smooth where the
			// gap is dotted: a broken line where it runs out, and none round the fish.
			float broke = (broken * 0.6 + fine * 0.4 - 0.5) * 0.07;
			// It thins out before the very edge, which is as straight as the ground's triangles.
			float thins = (texture(foam_noise, v_world.xz * 0.9).r - 0.5) * 0.04;
			float lapping = (1.0 - smoothstep(0.02, 0.036, shore_depth / lapping_width + broke)) * 0.75
					* smoothstep(0.004, 0.016, shore_depth + thins);
			edge_band = mix(edge_band, lapping, calm);
		}
		edge_band *= edge_foam;
#ifdef REEF_WATER
		// Keep the hull's contact line broken instead of painting a white
		// plinth under the transom when seen close up from the rowing seat.
		if (outer_bank.z > 0.0 && calm < 0.85) {
			edge_band *= mix(0.15 + 0.68 * smoothstep(0.46, 0.73, fine), 1.0,
					smoothstep(6.0, 9.0, eye_dist));
		}
#endif
		// Which side of the thing this is: the gap grows away from it, so its
		// slope across the water points out from it. Brighter where that
		// points at the sun (the foam on the thing's sunny side).
		vec2 ddx_world = dFdx(v_world.xz);
		vec2 ddy_world = dFdy(v_world.xz);
		float det = ddx_world.x * ddy_world.y - ddx_world.y * ddy_world.x;
		vec2 slope = vec2(0.0);
		if (abs(det) > 1e-8) {
			float gx = dFdx(gap);
			float gy = dFdy(gap);
			slope = vec2(gx * ddy_world.y - gy * ddx_world.y, gy * ddx_world.x - gx * ddy_world.x) / det;
		}
		vec2 sun_flat_edge = normalize(sky_sun_direction.xz + vec2(0.0001));
		edge_sunlit = smoothstep(0.0, 0.6, dot(normalize(slope + vec2(0.0001)), sun_flat_edge));
		foam = max(foam, edge_band);
	}
#endif
	// Where the water's been stirred, tiny specks glint and fade.
	float specks = texture(foam_noise, sea_at * 1.3 + vec2(TIME * 0.11, -TIME * 0.07)).r;
	float twinkle = smoothstep(0.7, 0.78, specks) * (0.6 + 0.4 * sin(TIME * 3.0 + specks * 40.0));
	float glints = twinkle * stirred * foam;

#ifdef CLEAR_WATER
	if (starback_time >= 0.0 && distance(v_world.xz, starback_route.xy) < 30.0) {
		foam = max(foam, starback_foam(v_world.xz, starback_time, specks));
	}
#endif
	if (rain > 0.0) {
		// Where each drop strikes.
		foam = max(foam, drops.w * rain_marks);
	}
#ifdef REEF_WATER
	float shelf_light = 0.0;
	float outer_cove = 0.0;
	vec3 chalk_sheen = vec3(0.0);
	// Lace across the shallow shelf. Keep the displacement shared with swimmers.
	if (reach > 0.0) {
		float depth_here = shore_depth;
		if (calm <= 0.0) {
			depth_here = v_world.y - behind_water(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX).y;
		}
		vec2 spray_uv = v_world.xz * vec2(0.32, 0.58);
		float thread = texture(foam_noise, spray_uv + vec2(0.027, 0.074) * surf_time).r;
		float fleck = texture(foam_noise, spray_uv * 2.83 - vec2(0.051, 0.043) * surf_time).r;
		float tear = (thread - 0.5) * 0.62 + (fleck - 0.5) * 0.38;
		// The bright band is light returned by the pale shelf under the water.
		float shelf_sun = smoothstep(0.65, 1.24, daylight) * smoothstep(0.01, 0.35, sky_sun_direction.y) * (1.0 - rain);
		float chalk_bounce = smoothstep(0.02, 0.24, depth_here)
				* (1.0 - smoothstep(0.27, 1.38, depth_here + tear * 0.6));
		shelf_light = reach * shelf_sun * chalk_bounce * (0.70 + tear);
		outer_cove = reach * smoothstep(11.6, 16.4, length(cove) + 2.0 * tear) * shelf_sun;
		// Break the reflected light into narrow strokes across the swell.
		float rake = texture(foam_noise, v_world.xz * vec2(0.18, 1.81)
				+ vec2(0.035, -0.094) * surf_time + 0.18 * n.xz).r;
		float brush = smoothstep(0.645, 0.79, rake + tear * 0.45);
		float facing_sun = smoothstep(-0.11, 0.18, dot(n.xz, sky_sun_direction.xz));
		float ridge_light = smoothstep(0.04, 0.26, v_height - n.z + tear * 0.22);
		vec3 reflected_light = mix(vec3(0.067, 0.205, 0.24), vec3(0.91, 0.75, 0.59), facing_sun);
		chalk_sheen = reach * shelf_sun * brush * reflected_light * (0.047 + 0.94 * ridge_light + 0.35 * chalk_bounce);
		float swell = 0.5 + 0.5 * sin(surf_time * 1.72 + cove.x * 0.69 + noise * 4.0);
		float line = 0.042 + swell * 0.068 + tear * 0.082;
		float wash = 1.0 - smoothstep(0.009, 0.035, abs(depth_here - line));
		float lace = 1.0 - smoothstep(0.004, 0.031, abs(tear + 0.06));
		float shelf_mask = 1.0 - smoothstep(0.05, 0.44, depth_here);
		float froth = max(wash * smoothstep(0.20, 0.46, thread), lace * shelf_mask * smoothstep(0.3, 0.58, noise));
		float tilt = -n.z + 0.36 * v_height + tear * 0.10;
		float crest = smoothstep(0.074, 0.146, tilt) * (1.0 - smoothstep(0.154, 0.236, tilt));
		float chop = crest * smoothstep(0.33, 0.65, noise) * smoothstep(0.35, 0.69, fleck);
		foam *= 1.0 - reach * edge_band * 0.52 * (1.0 - lace);
		surf_foam = max(surf_foam, reach * max(froth, chop));
		water *= mix(vec3(1.0), vec3(0.26, 0.81, 0.73), reach * clamp(0.91 + tear, 0.0, 1.0));
	}
#endif
	ALBEDO = mix(water, foam_color.rgb, foam);
#ifdef REEF_WATER
	// White water has its own white: the island's foam is dimmed at noon, down to the sand's colour.
	vec3 white = foam_color.rgb / max(max(foam_color.r, foam_color.g), max(foam_color.b, 0.01));
	white = mix(white, vec3(0.86, 0.95, 1.0), 0.5);
	ALBEDO = mix(ALBEDO, mix(white * vec3(0.30, 0.44, 0.54), white * 0.62, surf_lit), surf_foam);
	foam = max(foam, surf_foam);
#endif
	// A night sea has almost no light on it, so crests and foam glow a
	// little on their own, the way painted night seas do; otherwise the swell
	// would vanish into black.
	// Water mirrors the sky at a glancing angle and looks dark head-on. The
	// night sky is nearly black, so the misty sky colour is added by hand,
	// which is what lets the swell's shape read against the fog.
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);
	fresnel = mix(reflection_floor, 1.0, fresnel) * mirror;
	if (reflection_bands > 0.0) {
		// Painted: a few flat steps, each edge softened a touch.
		float x = fresnel * reflection_bands;
		fresnel = (floor(x) + smoothstep(0.35, 0.65, fract(x))) / reflection_bands;
	}
	vec3 to_surface = normalize(v_world - CAMERA_POSITION_WORLD);
	vec3 mirrored = reflect(to_surface, n);
	// On the back of a steep wave the view bounces down, into the next wave,
	// not up to the sky: that face mirrors dark water ([self_shade] of it).
	float into_sea = smoothstep(0.0, -0.12, mirrored.y) * self_shade;
	mirrored.y = abs(mirrored.y);
	vec3 dusk_mirror = mix(dusk_sky(mirrored), deep_color.rgb, into_sea);
	vec3 sky_colour = mix(sky_reflection.rgb, dusk_mirror, reflect_sky);
#ifdef REEF_WATER
	// The chalk shelf breaks the reflected sky into warm and cool strokes.
	if (reach > 0.0) {
		float sheen = smoothstep(0.035, 0.25, mirrored.y);
		float silver = smoothstep(0.62, 0.81, specks * 0.7 + noise * 0.3 - n.z * 0.23);
		float sunward = smoothstep(-0.23, 0.44, dot(mirrored.xz, sky_sun_direction.xz));
		vec3 reflected = sky_colour * mix(vec3(0.215, 0.51, 0.61), vec3(0.79, 0.89, 0.98), sheen);
		reflected += glitter_color.rgb * silver * (0.14 + 0.41 * sunward) * clamp(glitter, 0.0, 1.0) * (1.0 - rain);
		sky_colour = mix(sky_colour, reflected, reach);
		ALBEDO *= mix(vec3(1.0), vec3(0.31, 0.50, 0.48), reach * (1.0 - foam));
	}
#endif
	vec3 sky = sky_colour * fresnel * (1.0 - foam);
	EMISSION = sky + crest_color.rgb * glow * night_glow
			+ foam_color.rgb * foam * night_glow * 0.35
			+ glimmer_color.rgb * glints * glimmer;
	// The rings' lit sides, in two flat painted steps.
	float caught = 0.0;
	if (rain > 0.0) {
		caught = smoothstep(0.18, 0.3, drops.z) * 0.6 + smoothstep(0.55, 0.67, drops.z) * 0.4
				+ smoothstep(0.1, 0.45, wide_lit) * 0.6;
		vec3 pale = mix(sky_reflection.rgb, foam_color.rgb, 0.55);
		EMISSION += pale * caught * rain_marks * 1.3 * (1.0 - foam);
		// A fresh strike, brighter than the ring it starts.
		EMISSION += pale * drops.w * rain_marks * 2.0;
		if (rain_far > 0.0 && rain_speckle > 0.0) {
			// Squalls: the speckle comes and goes in patches the wind carries.
			vec2 drift = wind_travel * 1.2;
			float squall = smoothstep(0.3, 0.7, texture(foam_noise, (sea_at - drift) * 0.012).r);
			float share = rain * mix(0.4, 0.9, squall);
			float specks = max(rain_speck(sea_at, TIME, 0.35, share),
					rain_speck(sea_at + 17.0, TIME * 0.8, 1.3, share));
			EMISSION += pale * specks * rain_far * rain_speckle * 0.8 * (1.0 - foam);
			// Countless splashes too small to see one by one pale the water
			// a little, thickest in the squalls.
			EMISSION += pale * rain_far * rain * mix(0.01, 0.2, squall * squall) * rain_speckle * (1.0 - foam);
		}
	}
	vec3 sun_toward = normalize(sky_sun_direction);
	if (crest_sun > 0.0) {
		// Foam caps catch the sun's colour, most where the camera looks
		// towards the sun.
		float toward_sun = max(dot(normalize(to_surface.xz + vec2(0.0001)),
				normalize(sun_toward.xz + vec2(0.0001))), 0.0);
		EMISSION += glitter_color.rgb * foam * crest_sun * (0.25 + 0.75 * toward_sun * toward_sun) * (1.0 - 0.85 * rain);
	}
#ifdef CLEAR_WATER
	EMISSION += glitter_color.rgb * edge_band * edge_foam_sun * (0.2 + 0.8 * edge_sunlit);
#endif
#ifdef CLEAR_WATER
	if (clarity > 0.0) {
		// What's under the surface: read back from the screen where the view
		// ray, bent a little by the waves, meets something below. The water
		// in between dims and tints it (Beer-Lambert: each metre takes the
		// same share). If the bent spot is above the surface (the boat's
		// side), look straight through instead.
		vec2 bent = SCREEN_UV + n.xz * refraction * mirror;
		float depth_at = texture(under_depth, bent).r;
		vec4 far_view = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, depth_at, 1.0);
		far_view.xyz /= far_view.w;
		if (far_view.z > VERTEX.z) {
			bent = SCREEN_UV;
			depth_at = texture(under_depth, bent).r;
			far_view = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, depth_at, 1.0);
			far_view.xyz /= far_view.w;
		}
		float thickness = max(length(far_view.xyz) - length(VERTEX), 0.0);
		vec3 kept = exp(mix(log(max(clear_tint.rgb, vec3(0.001))) / clear_depth,
				log(max(shallows_tint.rgb, vec3(0.001))) / shallows_depth, bare) * thickness);
#ifdef REEF_WATER
		vec3 bed = (INV_VIEW_MATRIX * vec4(far_view.xyz, 1.0)).xyz;
		bed.y -= v_world.y;
		vec3 bed_facing = normalize((INV_VIEW_MATRIX * vec4(
				texture(bed_facings, bent).xyz * 2.0 - 1.0, 0.0)).xyz + vec3(0.0, 0.0001, 0.0));
		vec3 down_ray = normalize(bed - vec3(CAMERA_POSITION_WORLD.x, CAMERA_POSITION_WORLD.y - v_world.y,
				CAMERA_POSITION_WORLD.z));
		vec3 left_of_it = exp(-(soak + murk) * thickness);
		vec3 shown = textureLod(under_screen, bent, 0.0).rgb
				* light_under(bed, bed_facing, thickness + length(VERTEX) * 0.25, TIME) * left_of_it
				* mix(1.0, from_air, smoothstep(0.0, 0.5, -bed.y));
		float clear = dot(left_of_it, vec3(0.1, 0.5, 0.4));
		// What stands just under the top never outshines the sun on the land.
		shown /= 1.0 + max(dot(shown, vec3(0.3, 0.5, 0.2)) - 0.45, 0.0) * 0.9;
		shown += haze(vec3(v_world.x, -0.02, v_world.z), down_ray, thickness) * clear;
		// Clear at your feet; far off, the sea keeps the look it always had from the land.
		float open_to = reef_shows * (1.0 - fresnel) * (1.0 - foam)
				* (1.0 - 0.92 * smoothstep(18.0, 58.0, length(VERTEX)));
		// Wind across the shallow sand tongue outside the jetty puts a veil
		// of reflected sky back over it before the bottom falls away.
		if (outer_bank.z > 0.0) {
			float tongue = 1.0 - smoothstep(12.0, 19.0, distance(bed.xz, vec2(-90.0, 67.0)));
			float inland = min(bed.x + 97.0, dot(bed.xz - vec2(-91.0, 60.0), vec2(0.70, 0.714)));
			float veil = 1.0 - smoothstep(4.0, 17.0, inland + noise * 1.5);
			open_to *= 1.0 - tongue * veil * smoothstep(0.0, 0.75, -bed.y);
		}
		EMISSION += shown * open_to;
		EMISSION += vec3(0.021, 0.142, 0.065) * shelf_light * (1.0 - foam);
		ALBEDO *= 1.0 - clear * open_to;
		// Looking down over the gunwale, the pale bottom gives way to a
		// blue trench. Preserve the skim of light and the real refracted bed.
		if (outer_bank.z > 0.0) {
			float bank = 1.0 - smoothstep(19.0, 41.0, distance(v_world.xz, outer_bank.xy));
			float below = smoothstep(3.15, 6.7, thickness * max(0.0, -down_ray.y));
			float peek = bank * smoothstep(0.33, 0.85, -down_ray.y) * (1.0 - foam);
			vec3 blue = mix(vec3(0.56, 0.96, 1.0), vec3(0.025, 0.095, 0.19), below);
			ALBEDO *= mix(vec3(1.0), blue, peek);
			EMISSION *= mix(vec3(1.0), mix(vec3(0.84, 0.99, 1.06), vec3(0.19, 0.29, 0.43), below), peek);
		}
#else
		// Seen most clearly looking down; at a glance the surface is a mirror.
		vec3 through = kept * mix(clarity, 1.0, bare) * (1.0 - fresnel) * (1.0 - foam);
		EMISSION += textureLod(under_screen, bent, 0.0).rgb * through;
		ALBEDO *= 1.0 - dot(through, vec3(0.333));
#endif
	}
#endif
#ifdef REEF_WATER
	// Past the chalk shelf the troughs deepen, leaving the sunlit crests and foam clear.
	float trough = outer_cove * (1.0 - foam) * (1.0 - smoothstep(0.04, 0.42, v_height + 0.3 * n.z));
	vec3 tint = mix(vec3(1.0), vec3(0.19, 0.38, 0.43), trough);
	ALBEDO *= tint;
	EMISSION *= tint;
	EMISSION += chalk_sheen * (1.0 - foam);

	// On the twins' way home, low views catch the long warm underside of the
	// cloud bank. Keep the view straight down through the reef unobstructed.
	if (homeward_light > 0.0) {
		float evening = homeward_light * (1.0 - smoothstep(.30, .74, -to_surface.y))
				* (1.0 - .6 * smoothstep(35., 100., length(VERTEX))) * (1.0 - rain) * (1.0 - foam);
		float glow_side = smoothstep(.26, .99, mirrored.x);
		float band = 1.0 - smoothstep(.04, .31, mirrored.y);
		vec3 lilac = mix(vec3(.025, .038, .09), vec3(.26, .135, .18), band);
		vec3 copper = mix(vec3(.051, .042, .11), vec3(.75, .295, .105), band);
		vec3 sunset = mix(lilac, copper, glow_side);
		float glint = smoothstep(.53, .66, noise * .6 + specks * .4 + n.z * .46) * band * band;
		sunset += vec3(1., .53, .14) * glow_side * glint * 1.35;
		ALBEDO *= 1.0 - .83 * evening;
		EMISSION = mix(EMISSION, sunset * (.62 + .51 * specks + glint), .79 * evening);
	}
#endif
	// Before the sun's light, so the sun path still reaches the horizon.
	if (far_blend > 0.0) {
		float far = smoothstep(far_start, far_end, length(v_world - CAMERA_POSITION_WORLD)) * far_blend;
		ALBEDO = mix(ALBEDO, far_color.rgb, far);
		EMISSION = mix(EMISSION, far_color.rgb * 0.7, far);
	}
	if (horizon_haze > 0.0) {
		vec3 away = v_world - CAMERA_POSITION_WORLD;
		float haze = smoothstep(horizon_haze_start, horizon_haze_end, length(away)) * horizon_haze;
		vec3 level = normalize(vec3(away.x, 0.0, away.z) + vec3(0.0001, 0.0, 0.0));
		ALBEDO = mix(ALBEDO, vec3(0.0), haze);
		EMISSION = mix(EMISSION, horizon_sky(level) * horizon_haze_tint.rgb, haze);
	}
#ifdef CLEAR_WATER
	float edge = smoothstep(horizon_fade_start, horizon_fade_end,
			length(v_world - CAMERA_POSITION_WORLD));
	ALPHA = 1.0 - edge * horizon_haze;
#endif
#ifdef REEF_WATER
	// An eye down at the water has a wave's face right against it, with no small faces on it to
	// break a light up: there the paths of the sun and the lamps thin out into flecks and go.
	float by_eye = length(v_world - CAMERA_POSITION_WORLD);
	float flecks = texture(foam_noise, sea_at * vec2(0.9, 0.5) + vec2(TIME * 0.03, 0.0)).r + detail.x * 0.4;
	by_eye = smoothstep(1.2, 5.0, by_eye) * mix(smoothstep(0.42, 0.62, flecks), 1.0, smoothstep(5.0, 22.0, by_eye));
#else
	const float by_eye = 1.0;
#endif
	vec3 sun_dir = sun_toward;
	vec2 sun_flat = normalize(sun_dir.xz + vec2(0.0001));
	float sunlit = 1.0;
#ifdef PASSING_WATER
	// She is about nine metres tall, and shades the water that far along the sun's slope.
	sunlit = past_her(v_world.xz, v_world.xz + sun_flat * 9.0 / max(sun_dir.y, 0.05));
#endif
	if (glitter > 0.0) {
		// The sun's glints. Each wave face is a little mirror; it flashes
		// when it throws the view towards the sun. The test is stretched
		// (anisotropic): tight sideways (the bearing must match the sun's),
		// loose up and down (any tilt along the line to the sun will do),
		// which draws the glitter out into a long column under a low sun.
		vec2 bounce_flat = normalize(mirrored.xz + vec2(0.0001));
		float sideways = abs(bounce_flat.x * sun_flat.y - bounce_flat.y * sun_flat.x);
		float facing = step(0.0, dot(bounce_flat, sun_flat));
		float upright = abs(mirrored.y - sun_dir.y);
		float side_tol = 0.03 + 0.12 * glitter_width;
		float streak = (1.0 - smoothstep(side_tol * 0.3, side_tol, sideways))
				* (1.0 - smoothstep(0.06, 0.3, upright)) * facing;
		float dashes = texture(foam_noise, sea_at * vec2(0.7, 0.22) + vec2(TIME * 0.02, 0.0)).r;
		float broken = smoothstep(0.4, 0.52, dashes + detail.x * 0.4);
		// Painted: two flat steps, not a smooth falloff.
		float steps = floor(streak * 3.0) / 3.0 + step(0.66, streak) * 0.34;
		// Rain comes from an overcast: little of the sun or moon gets through.
		EMISSION += glitter_color.rgb * glitter * by_eye * sunlit * glare * steps * broken * (1.0 - foam) * (1.0 - 0.85 * rain);
	}
	if (sun_path > 0.0) {
		// A softer sheen along the same column, so the dashes sit in a glow.
		// Measured from the camera's bearing to this spot, so it lies under
		// the sun whichever way the camera turns; the wave faces tilted
		// towards the sun catch more of it.
		vec2 look_flat = normalize(to_surface.xz + vec2(0.0001));
		float off = abs(look_flat.x * sun_flat.y - look_flat.y * sun_flat.x);
		float ahead = step(0.0, dot(look_flat, sun_flat));
		float column = exp(-pow(off / sun_path_width, 2.0)) * ahead;
		// Painted: the faces turned to the sun take it in two flat steps.
		// Far off the faces are too small to see apart, so the path there is
		// solid, and brighter, as a real one is towards the horizon.
		float dist = length(v_world - CAMERA_POSITION_WORLD);
		float far_path = smoothstep(30.0, 300.0, dist);
		float face = clamp(dot(n.xz, sun_flat) * 5.0 + 0.3, 0.0, 1.0);
		face = smoothstep(0.25, 0.35, face) * 0.4 + smoothstep(0.65, 0.75, face) * 0.6;
		face = mix(face, 1.0, far_path * 0.7);
		column *= 0.6 + far_path * 0.8;
		EMISSION += glitter_color.rgb * sun_path * by_eye * sunlit * glare * column * (0.1 + 0.9 * face) * (1.0 - foam) * (1.0 - 0.85 * rain);
	}
#ifdef CLEAR_WATER
	if (lamp_streaks > 0.0 && lamp_count > 0) {
		// The lamps' streaks, in a few flat painted steps of brightness. Foam
		// isn't a mirror, so it doesn't carry them.
		vec3 lamps = lamp_light(v_world, CAMERA_POSITION_WORLD, n, v_normal) * by_eye;
		float bright = max(lamps.r, max(lamps.g, lamps.b));
		float stepped = floor(bright * 3.0) / 3.0 + smoothstep(0.25, 0.75, fract(bright * 3.0)) / 3.0;
		// Kept short of white, so even the brightest dab stays golden.
		stepped = min(stepped, 1.4);
		// Laid on like paint: a lit dab covers the violet sky the water
		// mirrored there, rather than adding to it (which would turn pink).
		float cover = clamp(stepped, 0.0, 1.0) * (1.0 - foam);
		EMISSION = EMISSION * (1.0 - cover * 0.6) + lamps * (stepped / max(bright, 0.0001)) * (1.0 - foam);
		// Where a ring crosses a lamp's streak it catches the lamp's gold.
		EMISSION += lamps * caught * rain_marks * 0.8;
	}
#endif
	if (grave > 0.0) {
		// Seen through the water, so foam and the mirrored sky hide them.
		EMISSION += grave_color.rgb * grave_lights(v_world, CAMERA_POSITION_WORLD, TIME)
				* grave * grave_energy * (1.0 - foam) * (1.0 - fresnel);
	}
	if (undertow.z > 0.0) {
		vec2 p = v_world.xz - undertow.xy;
		float front = pressure_front(p) + (noise - 0.5) * 2.5;
		float shadow = undertow.z * (1.0 - smoothstep(-7.0, 0.0, front));
		float crest_line = 1.0 - smoothstep(0.0, 2.3, abs(front));
		float wash = crest_line * smoothstep(0.22, 0.62, noise) * undertow.z;
		// Several pale points travel with the shadow. They blink out before the impact.
		float row = abs(p.y) - 4.8 + 1.8 * sin(p.x * 0.18);
		vec2 light = vec2(mod(p.x + 4.0, 8.0) - 4.0, row);
		float glow = (1.0 - smoothstep(0.25, 1.65, length(light))) * shadow;
		ALBEDO *= 1.0 - shadow * 0.91;
		EMISSION *= 1.0 - shadow * 0.96;
		EMISSION += vec3(0.16, 0.81, 0.96) * glow * (1.0 - smoothstep(3.4, 3.75, undertow.w));
		EMISSION += foam_color.rgb * wash * 1.7;
	}
	if (pilot.w > 0.) {
		vec2 delta = v_world.xz - pilot.xz;
		vec2 aim = normalize(CAMERA_POSITION_WORLD.xz - pilot.xz + vec2(.001));
		float along = dot(delta, aim);
		float across = dot(delta, vec2(-aim.y, aim.x)) + n.x * 1.8;
		float path = exp(-abs(across) * 1.6 - abs(along - 1.) * .21);
		float glint = smoothstep(.24, .77, noise + abs(n.z) * .33);
		float bite = min(distance(v_world.xz, blades.xy), distance(v_world.xz, blades.zw));
		float ring = 1. - smoothstep(.02, .36, abs(bite - since_catch * 1.38));
		ring *= 1. - smoothstep(.05, .86, since_catch);
		EMISSION += vec3(.73, .31, .072) * pilot.w * (path * (.16 + glint * .77)
				+ .32 * ring * glint);
	}
	if (sounding.w > 0.) {
		vec2 back = below(v_world.xz);
		float radial = length(back) + (noise - .5) * .35;
		float shade = sounding.w * (1. - smoothstep(.65, 1.05, radial));
		float line = sounding.w * (1. - smoothstep(.0, .21, abs(radial - 1.)));
		ALBEDO *= 1. - .94 * shade;
		EMISSION *= 1. - .97 * shade;
		EMISSION += vec3(.18, .12, .39) * line * smoothstep(.3, .74, noise);
	}
	if (beacon_front.w > 0.0) {
		float radius = beacon_front.w;
		float d = distance(v_world, beacon_front.xyz) - radius + (noise - 0.5) * 1.8;
		float width = 0.8 + 0.018 * radius;
		float band = exp(-abs(d) / width) + 0.28 * exp(-abs(d) / (width * 3.5));
		float flecks = smoothstep(0.12, 0.8, noise + 0.4 * abs(n.x));
		EMISSION += vec3(1.0, 0.44, 0.105) * band * (0.4 + 2.1 * flecks)
				* (1.0 - smoothstep(235.0, 300.0, radius));
	}
#ifdef REEF_WATER
	if (glow_below.w > 0.0) {
		vec3 look_in = normalize(v_world - CAMERA_POSITION_WORLD);
		vec3 miss = cross(glow_below.xyz - v_world, look_in) + vec3(n.x, 0.0, n.z) * 1.1;
		float off = dot(miss, miss) * (0.7 + 0.6 * noise);
		EMISSION += vec3(1.0, 0.52, 0.16) * glow_below.w * (exp(-off * 9.0) * 1.1 + exp(-off * 1.1) * 0.22);
	}
	// Looking down through a few metres of air, there is far less mist
	// than along the horizon. Leave the other voyages' atmosphere intact.
	float veil = sea_mist.a;
	if (outer_bank.z > 0.0) {
		veil *= mix(0.08, 1.0, smoothstep(7.0, 28.0, length(VERTEX)));
	}
	EMISSION = mix(EMISSION, sea_mist.rgb, veil);
	ALBEDO *= 1.0 - veil;
#endif
	ROUGHNESS = mix(mix(roughness_water, 0.35, rain_far * rain_dulling), 0.85, foam);
	METALLIC = 0.0;
	SPECULAR = sky_specular;
}
