// The home island's stream (#316): a ribbon of shallow running water over a
// pebble bed. The sea's shader is made for waves and a hull; this one runs
// one way. UV.x goes across the stream (0 and 1 at its banks), UV.y is
// metres along it from the spring. COLOR.r is how steep the water is there
// (0 a level pool, 1 a fall), COLOR.g how churned it is (1 at a fall's foot,
// fading downstream), COLOR.a how much of it shows (it fades in at the
// spring).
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
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform vec4 shallow_colour : source_color = vec4(0.42, 0.55, 0.88, 1.0);
uniform vec4 deep_colour : source_color = vec4(0.24, 0.31, 0.74, 1.0);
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
uniform float opacity : hint_range(0.0, 1.0) = 0.93;
// The ripples: how many span a metre across and along, how much they tilt
// the surface, and how far they bend the bed seen through them.
uniform vec2 ripple_scale = vec2(5.0, 1.7);
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.18;
uniform float refraction : hint_range(0.0, 0.1) = 0.008;

varying float steep;
varying float churn;
varying float shows;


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


void vertex() {
	steep = COLOR.r;
	churn = COLOR.g;
	shows = COLOR.a;
}


void fragment() {
	float speed = mix(flow_speed, fall_speed, steep);
	float slide = TIME * speed;
	float here = flow(UV, slide);
	// The surface's tilt from the ripples: how the streaks change across and
	// along.
	float across = flow(UV + vec2(0.04, 0.0), slide) - here;
	float along = flow(UV + vec2(0.0, 0.08), slide) - here;
	vec2 tilt = vec2(across, along) * ripple_strength * 6.0;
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
	vec3 colour = mix(shallow_colour.rgb, deep_colour.rgb, depth);
	// Brighter along the streaks' crests.
	// A pool is calm: only faint lighter lines drawn along the flow.
	colour += vec3(0.07, 0.08, 0.10) * smoothstep(0.62, 0.82, here) * (1.0 - steep);

	// White water. Down a fall: streaks, finer than the ripples, sliding
	// fast. At its foot: boiling white that breaks into drifting patches.
	// And a broken line of foam wherever the water is thin against a bank
	// or a stone.
	float streaks = noise(vec2(UV.x * 16.0, (UV.y - slide) * 0.8)) * 0.65
			+ noise(vec2(UV.x * 31.0 + 3.0, (UV.y - slide * 1.3) * 1.7)) * 0.35;
	float fall_foam = steep * mix(0.7, 1.0, smoothstep(0.3, 0.7, streaks));
	float patches = noise(vec2(UV.x * 4.5, (UV.y - slide * 0.35) * 3.2)) * 0.6 + here * 0.5;
	float churn_foam = smoothstep(1.0 - churn * 0.95, 1.15 - churn * 0.75, patches + churn * 0.45);
	float contact = smoothstep(foam_depth, 0.0, thick)
			* smoothstep(0.3, 0.6, noise(vec2(UV.x * 6.0, (UV.y - slide * 0.5) * 4.0)));
	// White only where the water breaks: over a lip, down a fall and where
	// it strikes the pool below; barely a thread of it along the banks.
	float foam = clamp(max(max(fall_foam, churn_foam), contact * 0.3), 0.0, 1.0);
	// A fall's white has the water's blue in the shadows between its streaks.
	vec3 white = mix(foam_colour.rgb, mix(shallow_colour.rgb, foam_colour.rgb, 0.45),
			steep * (1.0 - smoothstep(0.3, 0.75, streaks)));

	// The sky, mirrored where you look along the water.
	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	colour = mix(colour, sky_colour.rgb, glance * 0.3);
	colour = mix(colour, white, foam);

	// The water's own colour over the bed, by how deep it is; the bed is put
	// through as light, so the sun isn't laid on it twice.
	float cover = clamp(max(opacity * mix(0.72, 1.0, depth), foam), 0.0, 1.0);
	ALBEDO = colour * cover;
	EMISSION = bed * (1.0 - cover);
	ROUGHNESS = mix(0.05, 0.6, foam);
	SPECULAR = 0.6 * cover;
	// Thinning to nothing at its very edge.
	ALPHA = clamp(smoothstep(0.0, 0.05, thick) * shows, 0.0, 1.0);
}
