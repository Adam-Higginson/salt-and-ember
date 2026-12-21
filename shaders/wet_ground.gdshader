// The lanes' earth wet with rain (#747), a ribbon IslandPuddles lays along each
// walked path: darker and glossier than the dry ground, in soft patches, fading
// out at its sides. COLOR.g is how far across the lane a corner is (0 the
// middle, 1 the side). The terrain's own shader isn't ours, so the wet is laid
// over it rather than painted into it.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

// How wet the lanes are: 0 dry, 1 soaked (IslandPuddles sets it).
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform vec4 wet_colour : source_color = vec4(0.035, 0.028, 0.024, 1.0);
// How dark it gets at most, as a share of laying the wet colour over the ground.
uniform float darkening : hint_range(0.0, 1.0) = 0.5;
uniform float wet_roughness : hint_range(0.0, 1.0) = 0.3;

varying vec2 ground;
varying float across;


float wet_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}


float wet_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(wet_hash(i), wet_hash(i + vec2(1.0, 0.0)), u.x),
			mix(wet_hash(i + vec2(0.0, 1.0)), wet_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}


void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	across = COLOR.g;
}


void fragment() {
	// Wetter in the middle where feet wear it down, in soft patches.
	float patches = wet_noise(ground * 0.8) * 0.6 + wet_noise(ground * 2.9) * 0.4;
	float side = 1.0 - smoothstep(0.45, 1.0, across + (patches - 0.5) * 0.35);
	float amount = wet * side * mix(0.65, 1.0, patches);
	if (amount < 0.004) {
		discard;
	}
	ALBEDO = wet_colour.rgb;
	ROUGHNESS = wet_roughness;
	SPECULAR = 0.45;
	ALPHA = amount * darkening;
}
