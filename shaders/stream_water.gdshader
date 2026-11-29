// The home island's stream (#316): a ribbon of shallow running water over a
// pebble bed. The sea's shader is made for waves and a hull; this one runs
// one way. UV.x goes across the stream (0 and 1 at its banks), UV.y is
// metres along it from the spring. COLOR.r is how steep the bed is there
// (0 level, 1 a fall), COLOR.a how much of the water shows (it fades in at
// the spring and out where it goes under a path).
// - Ripples and streaks slide downstream, faster where it's steep.
// - It is clear at its edges and over the shallows, so the bed's pebbles
//   show through, and deeper in colour down its middle.
// - White water where it falls, and a thin broken line of foam at the banks.
// - It mirrors the sky where you look along it.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_opaque;

uniform vec4 shallow_colour : source_color = vec4(0.50, 0.72, 0.74, 1.0);
uniform vec4 deep_colour : source_color = vec4(0.16, 0.40, 0.48, 1.0);
uniform vec4 foam_colour : source_color = vec4(0.93, 0.96, 0.97, 1.0);
// The sky the surface mirrors, added where you look along it.
uniform vec4 sky_colour : source_color = vec4(0.75, 0.62, 0.66, 1.0);
// How fast the water runs on level ground, and how much faster on a fall
// (metres a second).
uniform float flow_speed = 0.9;
uniform float fall_speed = 2.6;
// How see-through it is at its middle (its edges are always clearer).
uniform float opacity : hint_range(0.0, 1.0) = 0.82;
// The ripples: how many span a metre across and along, and how much they
// tilt the surface.
uniform vec2 ripple_scale = vec2(5.0, 1.6);
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.35;
// How much white water there is on level ground and on a fall.
uniform float foam_level : hint_range(0.0, 1.0) = 0.12;
uniform float foam_fall : hint_range(0.0, 1.0) = 0.85;

varying float steep;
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


void vertex() {
	steep = COLOR.r;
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
	NORMAL = normalize(NORMAL + (TANGENT * across + BINORMAL * along) * ripple_strength * 6.0);

	// 0 at the banks, 1 down the middle.
	float middle = 1.0 - abs(UV.x * 2.0 - 1.0);
	float depth = smoothstep(0.0, 0.75, middle);
	vec3 colour = mix(shallow_colour.rgb, deep_colour.rgb, depth * 0.85);
	// Brighter along the streaks' crests.
	colour += vec3(0.07) * smoothstep(0.55, 0.85, here);

	// White water: on a fall, and a broken thread of it at the banks.
	float fall_foam = smoothstep(1.0 - mix(foam_level, foam_fall, steep), 1.0, here + steep * 0.25);
	float bank_noise = noise(vec2(UV.x * 3.0, (UV.y - slide * 0.4) * 3.5));
	float bank_foam = smoothstep(0.22, 0.05, middle) * smoothstep(0.45, 0.7, bank_noise);
	float foam = clamp(max(fall_foam, bank_foam * 0.8), 0.0, 1.0);
	colour = mix(colour, foam_colour.rgb, foam);

	// The sky, mirrored where you look along the water.
	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	colour = mix(colour, sky_colour.rgb, glance * 0.45 * (1.0 - foam));

	ALBEDO = colour;
	ROUGHNESS = mix(0.06, 0.6, foam);
	SPECULAR = 0.6;
	// Clear at the very edge, so it meets the pebbles softly.
	float edge = smoothstep(0.0, 0.2, middle);
	ALPHA = clamp(mix(opacity * mix(0.55, 1.0, depth), 1.0, foam) * edge * shows, 0.0, 1.0);
}
