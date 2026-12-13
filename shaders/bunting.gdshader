// Handmade bunting (see Bunting): small cloth triangles hung on a string. The
// shape is built by the Bunting script (a catenary, each flag a little
// different); this file moves it in the shared wind and dresses the cloth.
// - The dye is in the mesh's vertex colour as the sRGB colour you picked, so it is
//   made linear here.
// - Each flag is pinned along its top edge on the string, free at the tip, so
//   the tip moves most (UV.y is 0 at the string, 1 at the tip).
// - Every flag has its place along the string in UV2.x (0 to 1), and the ripple
//   travels along the string, so the line undulates like a wave instead of
//   flapping as one piece.
// - The push is always downwind (the Wind autoload's global uniforms), with a
//   little gust lift, so every piece of cloth in the village agrees.
// - The cloth is a faded dye (pulled towards a bleached linen), woven (a fine
//   grid in the fragment), frayed at the edges, and lets the low sun through
//   (BACKLIGHT).
shader_type spatial;
render_mode cull_disabled;

// How much the wind moves it (set by Bunting.wind_strength): 1 is a breeze.
uniform float wind_scale = 1.0;
// How far the tip lifts and swings downwind at full wind, in metres.
uniform float swing_metres = 0.22;
// How far it flutters across the wind, in metres.
uniform float flutter_metres = 0.07;
// How fast the ripple runs, and how many ripples fit along the whole string.
uniform float ripple_speed = 2.6;
uniform float ripples = 5.0;
// How much of the dye the sun has taken, 0 (new) to 1 (bleached to linen).
uniform float fade = 0.16;
uniform vec3 linen : source_color = vec3(0.86, 0.8, 0.68);
// The fray at the cloth's edges and tip, and how coarse the weave is.
uniform float fray = 0.5;
uniform float weave = 90.0;
// How much of the sun shows through the cloth.
uniform float translucency = 0.2;

// The wind is shared with everything else (the Wind autoload).
global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;

varying vec3 v_dye;
varying float v_tip;
varying float v_rand;
varying vec2 v_cloth;


float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}


void vertex() {
	v_dye = pow(COLOR.rgb, vec3(2.2));
	v_tip = UV.y;
	v_rand = UV2.y;
	v_cloth = UV;
	float along = UV2.x;
	float wind = wind_strength * wind_scale;
	// The wave travels along the string; each flag keeps a little of its own.
	float phase = along * ripples * TAU - TIME * ripple_speed + v_rand * 2.0;
	float wave = sin(phase) * 0.6 + sin(phase * 0.43 + 1.7) * 0.4;
	// Free at the tip, pinned at the string; the curve (squared) keeps the
	// hem swinging more than the middle.
	float free_end = UV.y * UV.y;
	float gust = smoothstep(0.28, 0.9, wind_gust);
	float push = (0.24 + 0.76 * (0.5 + 0.5 * wave)) * min(wind, 1.5) * (0.92 + 0.78 * gust);
	vec2 downwind = wind_direction * swing_metres * push * free_end;
	// A flag lifts a little as it swings (the cloth is of fixed length).
	float lift = length(downwind) * (0.28 + 0.27 * gust);
	// Across the wind, a flutter that is quicker at the tip.
	vec2 across_dir = vec2(-wind_direction.y, wind_direction.x);
	float flick = sin(TIME * (5.0 + 3.0 * wind) + phase * 1.7 + v_rand * 6.0) * flutter_metres
			* wind * free_end;
	vec3 moved = vec3(downwind.x + across_dir.x * flick, lift, downwind.y + across_dir.y * flick);
	// Into the model's own frame (the bunting may be turned or stretched).
	VERTEX += inverse(mat3(MODEL_MATRIX)) * moved;
}


void fragment() {
	// Dye faded by the sun, unevenly: the tip, which hangs in the light, most.
	float patch = hash(floor(v_cloth * 6.0 + v_rand * 31.0));
	float bleach = clamp(fade * (0.7 + 0.6 * patch) + v_tip * 0.12, 0.0, 0.9);
	vec3 colour = mix(v_dye, linen, bleach);
	// Woven: faint threads in both directions.
	vec2 threads = v_cloth * weave;
	float cloth = 0.92 + 0.08 * (sin(threads.x * 3.1416) * sin(threads.y * 3.1416));
	cloth *= 0.94 + 0.06 * hash(floor(threads));
	colour *= cloth;
	// Frayed hem: ragged along the two slanting edges and the tip, thinned
	// where a noisy edge says so.
	float edge = min(v_cloth.x - 0.5 * v_cloth.y, 1.0 - v_cloth.x - 0.5 * v_cloth.y);
	float ragged = hash(floor(v_cloth * 40.0 + v_rand * 17.0));
	if (edge < 0.06 * fray && ragged < 0.5) {
		discard;
	}
	// Edges are darker and more worn where the dye has been washed away.
	colour *= mix(0.85, 1.0, smoothstep(0.0, 0.12, edge));
	ALBEDO = colour;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
	RIM = 0.25;
	RIM_TINT = 0.5;
	// The low sun glows through thin cloth.
	BACKLIGHT = colour * translucency;
	EMISSION = colour * 0.03;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
