// Blades of grass (see GrassPatch): coloured from root to tip, swaying in
// the wind, with the sun glowing through. UV.y is 0 at a blade's root and 1
// at its tip.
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

varying float v_shade;

void vertex() {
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
	vec3 origin = MODEL_MATRIX[3].xyz;
	v_shade = 0.85 + 0.3 * fract(sin(origin.x * 12.9898 + origin.z * 78.233) * 43758.5453);
}

void fragment() {
	vec3 colour = mix(root_color.rgb, tip_color.rgb, UV.y) * v_shade;
	ALBEDO = colour;
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
	BACKLIGHT = vec3(0.5, 0.65, 0.15) * glow_through * UV.y;
}
