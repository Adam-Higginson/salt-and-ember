// Blades of grass (see GrassPatch and IslandGrass): coloured from root to tip,
// swaying in the wind, with the sun glowing through. UV.y is 0 at a blade's
// root and 1 at its tip.
//
// Three things are off unless a material turns them on, so the cove's grass
// is drawn as it always was:
// - fade_gone above 0: a carpet streamed round the camera (IslandGrass, #281)
//   thins out with distance. Each tuft has its own number (INSTANCE_CUSTOM.r,
//   0 to 1) and is drawn only where the carpet is still at least that dense:
//   full out to fade_full metres, none from fade_gone. A tuft near its limit
//   shrinks into the ground instead of popping out.
// - tint_from_instance: the blades take the ground's tint where they stand
//   (the instance colour, from the terrain's colour map), and each tuft's tips
//   lean from tip_color towards tip_green by its own share (INSTANCE_CUSTOM.g),
//   so some stretches are dry and golden and some still green.
// - flower_heads: the parts with UV.x over 0.75 are flower heads, painted the
//   instance colour; the stems keep the grass colours.
// - lit_as_ground: both faces of a blade are lit as the ground is (facing
//   up), so the side turned away from the light isn't drawn dark: a blade's
//   root then melts into the ground it grows from.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

uniform vec4 root_color : source_color = vec4(0.06, 0.13, 0.03, 1.0);
uniform vec4 tip_color : source_color = vec4(0.27, 0.42, 0.1, 1.0);
// How far a tip swings, in metres.
uniform float sway = 0.12;
// The wind is shared with everything else (the Wind autoload).
global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;
uniform float glow_through = 0.35;
group_uniforms carpet;
// Metres from the camera: full density out to fade_full, none from fade_gone
// (0 turns the fade off).
uniform float fade_full = 0.0;
uniform float fade_gone = 0.0;
// For a far layer (#281): none nearer than fade_in_from, full from fade_in_to
// (0 turns it off).
uniform float fade_in_from = 0.0;
uniform float fade_in_to = 0.0;
// How much of the density range a tuft takes to grow from nothing to full.
uniform float fade_grow = 0.12;
uniform bool tint_from_instance = false;
uniform vec4 tip_green : source_color = vec4(0.55, 0.62, 0.27, 1.0);
uniform bool flower_heads = false;
uniform bool lit_as_ground = false;
group_uniforms;

varying float v_shade;
varying float v_head;
varying float v_green;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	if (fade_gone > 0.0) {
		// Across the ground (x, z) only, as IslandGrass picks its squares by,
		// so looking down from a height can't fade grass the CPU still draws.
		float away = length(origin.xz - CAMERA_POSITION_WORLD.xz);
		float density = 1.0 - smoothstep(fade_full, fade_gone, away);
		// A far layer starts where the near carpet thins (fade_in_to above 0).
		if (fade_in_to > 0.0) {
			density *= smoothstep(fade_in_from, fade_in_to, away);
		}
		float grow = clamp((density - INSTANCE_CUSTOM.r) / fade_grow, 0.0, 1.0);
		// Shrunk to its root (a point: no triangles drawn) past its limit.
		VERTEX = origin + (VERTEX - origin) * grow;
	}
	float up = UV.y;
	// Gusts cross the patch as waves, so the grass moves in sweeps.
	// (The same slow waves that bow the palms, and quicker ones on top.)
	vec2 blowing = wind_direction;
	// A long, gentle swell of breeze crossing the island, and each tuft's
	// own slow sway: no gusts and no shivering.
	float big = sin(dot(VERTEX.xz, blowing) * 0.05 - TIME * 0.25) * 0.5 + 0.5;
	float gust = mix(sin(TIME * 0.6 + VERTEX.x * 0.35 + VERTEX.z * 0.27) * 0.6 + big * 0.5, wind_gust, 0.3);
	VERTEX.xz += blowing * (0.2 + gust * 0.45) * wind_strength * sway * up * up;
	// Tufts differ a little in colour, by where they stand.
	v_shade = 0.85 + 0.3 * fract(sin(origin.x * 12.9898 + origin.z * 78.233) * 43758.5453);
	v_head = step(0.75, UV.x);
	v_green = INSTANCE_CUSTOM.g;
}

void fragment() {
	vec3 colour = mix(root_color.rgb, tip_color.rgb, UV.y) * v_shade;
	if (tint_from_instance) {
		vec3 tip = mix(tip_color.rgb, tip_green.rgb, v_green);
		colour = mix(root_color.rgb, tip, UV.y) * v_shade * COLOR.rgb;
	}
	if (flower_heads && v_head > 0.5) {
		colour = COLOR.rgb * mix(0.9, 1.1, v_shade - 0.85);
	}
	ALBEDO = colour;
	if (lit_as_ground) {
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
	BACKLIGHT = vec3(0.5, 0.65, 0.15) * glow_through * UV.y;
}
