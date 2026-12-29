// The home island's stream (#316): a ribbon of shallow running water over a
// pebble bed. The sea's shader is made for waves and a hull; this one runs
// one way. UV.x goes across the stream (0 and 1 at its banks), UV.y is
// metres along it from the spring. COLOR.r is how steep the water is there
// (0 a level pool, 1 a fall), COLOR.g how churned it is (1 at a fall's foot,
// fading downstream), COLOR.a how much of it shows (it fades in at the
// spring). CUSTOM0 is x how far across it is (metres), y how far below the
// foot of the last fall (less than 0 in under it) and z how much of a tall
// fall that was; w is 1, and up to 2 where it spills into the sea.
// - Ripples and streaks slide downstream, faster where it falls.
// - How deep the water is under each pixel is read from the depth of what's
//   behind it: where it is thin (at the banks, round a stone, over the
//   shallows) it thins out to nothing and gets a line of foam, and where it
//   is deeper it takes its own colour.
// - The bed seen through it bends a little with the ripples.
// - Where it falls it is white, in streaks running down it with the water's
//   own blue in the shadows between them, and at a fall's foot it boils
//   white and breaks up into drifting patches of foam.
// - It mirrors the sky where you look along it.
// - While it rains (the wetness global) drops ring its pools and runs, not
//   its falls (#747).
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

#include "res://shaders/rain_rings.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
// Braided water and foam (Waterfall's pictures).
uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform bool woodland_pool = false;
uniform sampler2D pool_net : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 shallow_colour : source_color = vec4(0.39, 0.72, 0.70, 1.0);
uniform vec4 deep_colour : source_color = vec4(0.13, 0.42, 0.49, 1.0);
uniform vec4 foam_colour : source_color = vec4(0.94, 0.97, 0.98, 1.0);
// The sky the surface mirrors, added where you look along it.
uniform vec4 sky_colour : source_color = vec4(0.72, 0.62, 0.86, 1.0);
// How fast the water runs in a pool and down a fall (metres a second).
uniform float flow_speed = 0.55;
uniform float fall_speed = 3.2;
// Water this deep (metres, along your line of sight) has its full colour;
// thinner than [member foam_depth] it foams against what it touches.
uniform float full_depth = 0.3;
uniform float foam_depth = 0.035;
// How strongly the water's own colour covers the bed at full depth.
uniform float opacity : hint_range(0.0, 1.0) = 0.81;
// The ripples: how many span a metre across and along, how much they tilt
// the surface, and how far they bend the bed seen through them.
uniform vec2 ripple_scale = vec2(5.0, 1.7);
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.11;
uniform float refraction : hint_range(0.0, 0.1) = 0.008;
// Rain rings: drops a metre each way, how long a ring lasts, how strong.
uniform float drop_cells = 5.0;
uniform float drop_life = 0.8;
uniform float ring_strength : hint_range(0.0, 2.0) = 0.8;
// And the pale ring each drop draws on the quiet runs, as on the sea: how
// strong, and how far apart (metres).
uniform float ring_paint : hint_range(0.0, 1.0) = 0.6;
uniform float ring_size = 0.35;

varying float sheet;
varying float steep;
varying float shows;
varying vec2 ground;
varying vec4 struck;


float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}


float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(cell);
	float b = hash(cell + vec2(1.0, 0.0));
	float c = hash(cell + vec2(0.0, 1.0));
	float d = hash(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}


// Streaky running water at [param uv] (across, along), [param slide] metres
// further downstream than it started: two layers at different speeds.
float flow(vec2 uv, float slide) {
	float first = noise(vec2(uv.x * ripple_scale.x, (uv.y - slide) * ripple_scale.y));
	float second = noise(vec2(uv.x * ripple_scale.x * 2.3 + 7.0,
			(uv.y - slide * 1.6) * ripple_scale.y * 2.1));
	return first * 0.62 + second * 0.38;
}


// How far in front of the camera whatever is drawn at [param screen] is.
float distance_behind(vec2 screen, mat4 inverse_projection) {
	float raw = textureLod(depth_texture, screen, 0.0).r;
	vec4 view = inverse_projection * vec4(screen * 2.0 - 1.0, raw, 1.0);
	return -view.z / view.w;
}


// Short local reflections only. Keep the sky at screen edges and where
// the depth buffer contains no bank, tree or building along the ray.
vec3 river_reflection(vec3 origin, vec3 ray, mat4 projection, mat4 inv_projection) {
	vec3 sky = sky_colour.rgb;
	float previous = 0.0;
	for (int i = 1; i <= 12; i++) {
		float reach = 0.06 * float(i * i);
		vec3 at = origin + ray * reach;
		if (at.z > -0.08) { break; }
		vec4 clip = projection * vec4(at, 1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		vec2 margin = min(uv, 1.0 - uv);
		float edge = smoothstep(0.0, 0.09, min(margin.x, margin.y));
		if (edge <= 0.0) { break; }
		float gap = -at.z - distance_behind(uv, inv_projection);
		if (gap > 0.0 && previous < 0.0) {
			float weight = edge * (1.0 - smoothstep(0.12, 1.1, gap));
			return mix(sky, textureLod(screen_texture, uv, 1.7).rgb, weight);
		}
		previous = gap;
	}
	return sky;
}


void vertex() {
	sheet = COLOR.b;
	steep = COLOR.r;
	shows = COLOR.a;
	struck = CUSTOM0;
	if (struck.w < 0.5) {
		// A narrow race says nothing of falls or its own width.
		struck = vec4((UV.x - 0.5) * 0.6, UV.y, 0.0, 0.0);
	}
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	// Small travelling folds on the curtains. Pools and ford stones stay level.
	float fold = sin(UV.x * 29.0 + UV.y * 1.4 - TIME * 4.3);
	VERTEX += cross(NORMAL, TANGENT) * (0.048 * fold * sheet);
}


void fragment() {
	float slide = TIME * flow_speed;
	// UV2 carries the sideways bend and lee of each stone, in course space.
	vec2 current = UV;
	current.x += UV2.x + 0.019 * sin(UV.y * 3.5 - slide * 3.1);
	current.y += 0.39 * abs(UV.x - 0.5) + 0.12 * sin(UV.x * 8.0 + UV.y);
	// Short, overlapping ripples inside the oak basin. The faster current
	// takes over at the sill. Use metres, independent of the changing width.
	float basin = woodland_pool ? smoothstep(0.5, 1.8, UV.y)
			* (1.0 - smoothstep(6.0, 7.1, UV.y)) : 0.0;
	vec2 water_uv = vec2(struck.x, UV.y);
	float here = flow(current, slide);
	// The surface's tilt from the ripples: how the streaks change across and
	// along.
	float across = flow(current + vec2(0.04, 0.0), slide) - here;
	float along = flow(current + vec2(0.0, 0.08), slide) - here;
	vec2 tilt = vec2(across, along) * ripple_strength * 6.0;
	if (basin > 0.0) {
		vec2 wobble = texture(foam, water_uv * vec2(0.42, 0.14) - vec2(0.019, 0.035) * TIME).gb;
		wobble += texture(foam, ground * 0.166 + vec2(0.031, 0.022) * TIME).bg;
		tilt = mix(tilt, (wobble - 1.0) * 0.115, basin);
	}
	// A fall is all white water: no ring would show on it.
	tilt += rain_ring_slope(ground, drop_cells, drop_life) * ring_strength
			* clamp(wetness, 0.0, 1.0) * (1.0 - steep) * 0.12;
	NORMAL = normalize(NORMAL + TANGENT * tilt.x + BINORMAL * tilt.y);

	// How much water there is under this pixel, along the line of sight.
	float surface = -VERTEX.z;
	float thick = max(distance_behind(SCREEN_UV, INV_PROJECTION_MATRIX) - surface, 0.0);
	// The bed, bent by the ripples (not where that would show something in
	// front of the water).
	vec2 bent = SCREEN_UV + tilt * refraction * clamp(thick * 3.0, 0.0, 1.0);
	if (distance_behind(bent, INV_PROJECTION_MATRIX) < surface) {
		bent = SCREEN_UV;
	}
	vec3 bed = textureLod(screen_texture, bent, 0.0).rgb;

	float depth = smoothstep(0.0, full_depth, thick);
	// Thin, wandering sunlit lines only on submerged, shallow stone.
	vec2 pool = current * vec2(7.5, 2.7);
	float caustic = abs(noise(pool + TIME * 0.27) - noise(pool.yx - TIME * 0.21));
	float line = 1.0 - smoothstep(0.012, 0.06, caustic);
	bed += (1.0 - basin) * line * vec3(0.33, 0.43, 0.28) * (1.0 - steep) * (1.0 - 0.7 * depth);
	vec3 colour = mix(shallow_colour.rgb, deep_colour.rgb, depth);
	// Brighter along the streaks' crests.
	// A pool is calm: only faint lighter lines drawn along the flow.
	colour += vec3(0.07, 0.08, 0.10) * smoothstep(0.62, 0.82, here) * (1.0 - steep);

	// White water. Down a fall: streaks, finer than the ripples, sliding
	// fast. At its foot: boiling white that breaks into drifting patches.
	// And a broken line of foam wherever the water is thin against a bank
	// or a stone.
	slide = TIME * fall_speed;
	float streaks = texture(strands, vec2(struck.x * 0.45, (UV.y - slide) * 0.22)).r;
	float threads = texture(strands, vec2(struck.x * 0.6 + 0.3, (UV.y - slide * 1.3) * 0.3)).g;
	float filaments = smoothstep(0.39, 0.68, streaks * 0.64 + threads * 0.36);
	float fold_wave = sin(UV.y * 2.4 - TIME * 6.0 + UV.x * 18.0);
	float runnel = texture(strands, vec2(struck.x * 0.3 + 0.01 * fold_wave, (UV.y - slide * 0.8) * 0.16 + 0.5)).r;
	float highlights = smoothstep(0.48, 0.67, streaks * 0.36 + runnel * 0.64);
	float fall_foam = steep * (0.14 + 0.49 * filaments + 0.36 * highlights);
	colour = mix(colour, vec3(0.085, 0.34, 0.40), sheet * 0.83);
	float patches = noise(vec2(UV.x * 4.5, (UV.y - slide * 0.35) * 3.2)) * 0.6 + here * 0.5;
	// Below a fall: close froth where it strikes, spreading downstream in
	// arcs, opening into lace, then the last threads of it.
	float below = max(struck.y, 0.0);
	float reach = mix(0.9, 3.4, struck.z);
	float fresh = exp(-below / reach * 1.6) * smoothstep(0.0, 0.05, struck.z);
	// And white again as it spills into the sea.
	fresh = max(fresh, 0.88 * clamp(struck.w - 1.0, 0.0, 1.0));
	float run = TIME * mix(0.35, 0.75, struck.z);
	vec2 raft = vec2(struck.x, struck.y + struck.x * struck.x * 0.22);
	raft += (texture(foam, raft * 0.13 - vec2(0.0, run * 0.05)).bg - 0.5) * 0.30;
	float lace = texture(foam, raft * vec2(0.40, 0.21) - vec2(0.0, run * 0.21)).r;
	float close = texture(foam, raft * vec2(0.50, 0.30) - vec2(0.0, run * 0.30)).g;
	float beat = 0.5 + 0.5 * sin(raft.y * 9.0 - TIME * 5.0 + close * 2.0);
	float solid = smoothstep(0.62, 0.92, fresh * 1.05 + close * 0.34 + beat * 0.08 * fresh);
	// The lace wears through in patches, and its threads are soft.
	float worn = texture(foam, raft * 0.17 - vec2(0.11, run * 0.17)).b;
	float net = smoothstep(0.58, 1.02, lace * 0.58 + close * 0.26 + fresh * 0.50 + (worn - 0.5) * 0.85)
			* smoothstep(0.03, 0.30, fresh);
	float churn_foam = max(solid * mix(0.80, 1.0, close), net * 0.72);
	float contact = (1.0 - smoothstep(0.0, foam_depth, thick))
			* smoothstep(0.3, 0.6, noise(vec2(UV.x * 6.0, (UV.y - slide * 0.5) * 4.0)));
	// White only where the water breaks: over a lip, down a fall and where
	// it strikes the pool below; barely a thread of it along the banks.
	float eddy = smoothstep(0.51, 0.65, patches) * UV2.y;
	contact = max(contact, 0.89 * eddy);
	// A broken line of froth hugs the bank, drifting along it.
	float hem = (1.0 - smoothstep(0.05, 0.15, thick + (lace - 0.5) * 0.10)) * smoothstep(0.30, 0.55, close + (worn - 0.5) * 0.4);
	contact = max(contact, hem * 0.8 * (1.0 - steep));
	float rim = smoothstep(0.46, 0.58, here) * (1.0 - smoothstep(0.03, 0.13, thick));
	float white_water = clamp(max(max(fall_foam, churn_foam), max(contact * 0.84, rim * 0.47)), 0.0, 1.0);
	// A fall's white has the water's blue in the shadows between its streaks.
	vec3 white = mix(foam_colour.rgb, mix(shallow_colour.rgb, foam_colour.rgb, 0.45),
			steep * (1.0 - smoothstep(0.3, 0.75, streaks)));

	// The sky, mirrored where you look along the water.
	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 reflected = sky_colour.rgb;
	if (steep < 0.08 && glance > 0.015) {
		reflected = river_reflection(VERTEX, reflect(-VIEW, NORMAL),
				PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	}
	float silver = smoothstep(0.67, 0.75, here) * smoothstep(0.04, 0.46, glance);
	float mirror = (1.0 - steep) * (0.56 * glance + 0.13 * silver);
	colour += vec3(0.15, 0.17, 0.16) * silver;
	float rain_here = clamp(wetness, 0.0, 1.0);
	white_water = max(white_water, rain_ring_line(ground, ring_size, rain_here) * ring_paint * rain_here
			* (1.0 - smoothstep(0.1, 0.4, steep)));
	colour = mix(colour, white, white_water);

	// The water's own colour over the bed, by how deep it is; the bed is put
	// through as light, so the sun isn't laid on it twice.
	float cover = clamp(max(opacity * mix(0.72, 1.0, depth), white_water), 0.0, 1.0);
	if (basin > 0.0) {
		// The reef's two moving caustic patterns meet on the stream bed.
		vec2 spot = ground / 1.78 + tilt * 0.23;
		float a = texture(pool_net, spot + vec2(0.021, 0.013) * TIME).r;
		float b = texture(pool_net, spot * 0.83 + vec2(0.37, 0.61) - vec2(0.017, 0.024) * TIME).g;
		float net = pow((a + b) * 1.28, 2.6);
		float shade = noise(ground * 1.26 + tilt * 0.4);
		float sun = smoothstep(0.23, 0.83, shade + 0.11 * noise(ground * 4.7));
		float weight = basin * (1.0 - white_water);
		float path = smoothstep(0.02, 1.1, thick);
		vec3 green = mix(vec3(0.02, 0.21, 0.155), vec3(0.004, 0.078, 0.071), path);
		colour = mix(colour, green * (0.55 + 0.6 * sun), weight);
		bed *= mix(vec3(1.0), exp(-vec3(3.95, 1.65, 1.8) * min(thick, 3.0)), weight);
		bed += weight * net * (0.003 + 0.04 * sun) * vec3(1.0, 0.94, 0.46);
		cover = mix(cover, 0.23 + path * 0.42, weight);
		// Reflected leaves interrupt the light. Reserve white for the highest crests.
		float spark = smoothstep(0.72, 0.94, tilt.x * 6.3 + sun * 0.2);
		reflected = mix(reflected, reflected * vec3(0.27, 0.48, 0.46), weight);
		mirror = mix(mirror, clamp(0.09 + glance * 0.29 + tilt.y, 0.0, 0.8), weight);
		bed += weight * spark * vec3(0.42, 0.38, 0.23);
	}
	mirror *= 1.0 - white_water;
	ALBEDO = colour * cover * (1.0 - 0.34 * sheet) * (1.0 - mirror);
	EMISSION = bed * (1.0 - cover) * (1.0 - mirror) + colour * sheet * 0.22;
	EMISSION += reflected * mirror + vec3(0.035, 0.045, 0.048) * white_water;
	ROUGHNESS = mix(0.05, 0.6, white_water);
	SPECULAR = 0.6 * cover;
	// Thinning to nothing at its very edge.
	ALPHA = clamp(smoothstep(0.0, 0.05, thick) * shows, 0.0, 1.0);
	// The froth eats the edges of a pool, so it never ends in a ruled line.
	ALPHA *= 1.0 - (1.0 - steep) * smoothstep(0.0, 0.035, abs(UV.x - 0.5) - 0.455 - (close - 0.5) * 0.07);
	// Its last edges are ragged foam, never a rim.
	float ending = clamp(struck.w - 1.0, 0.0, 1.0);
	ALPHA *= 1.0 - ending * smoothstep(0.24, 0.46, abs(UV.x - 0.5) + (1.0 - close) * 0.10);
	ALPHA *= mix(1.0, smoothstep(0.15, 0.55, white_water), ending * 0.75);
	float fringe = smoothstep(0.32, 0.50, abs(UV.x - 0.5));
	float split = smoothstep(0.10, 0.31, 0.55 * streaks + 0.45 * runnel - fringe * 0.45);
	float seam = smoothstep(0.027, 0.085, abs(UV.x - 0.27 + 0.034 * fold_wave));
	split *= mix(0.15 + 0.48 * highlights, 1.0, seam);
	ALPHA *= mix(1.0, (0.64 + filaments * 0.36) * split, sheet);
}
