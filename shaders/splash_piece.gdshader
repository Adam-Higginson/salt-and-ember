// One shaped piece of a splash (SeaSplashes, scripts/sea/sea_splashes.gd): a
// crown, a sheet or a curling lip of water (scripts/sea/splash_meshes.gd).
//
// It wears away as it ages by alpha erosion: a noise is compared with the
// piece's age, and wherever the noise is lower than the age the piece is cut
// away. Young, only the darkest specks of noise are gone; old, only the
// brightest scraps are left, so it breaks up into ragged holes and tatters
// rather than fading. The top goes first. The cut is crisp (alpha scissor),
// so it's drawn with the solid things and the see-through water covers its
// foot properly.
//
// INSTANCE_CUSTOM (from the MultiMesh): x its age (0 to 1), y a random seed.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// The water's lit face, its shaded face, and the sun's colour it catches.
uniform vec4 lit_color : source_color = vec4(0.82, 0.84, 0.96, 1.0);
uniform vec4 shade_color : source_color = vec4(0.45, 0.45, 0.7, 1.0);
uniform vec4 warm_color : source_color = vec4(1.0, 0.7, 0.42, 1.0);
// The direction towards the sun, as in the water's material.
uniform vec3 sun_direction = vec3(-0.37, 0.055, -0.93);
// How much brighter the edge being eaten away is: a rim of foam.
uniform float rim : hint_range(0.0, 1.0) = 0.25;
// The noise the piece wears away through, and how much the top goes first.
uniform sampler2D erode_noise : filter_linear_mipmap, repeat_enable;
uniform float erode_scale = 1.6;
uniform float top_first : hint_range(0.0, 1.0) = 0.4;
// How bright it is overall.
uniform float brightness : hint_range(0.0, 2.0) = 1.0;

varying float v_age;
varying float v_seed;
varying vec3 v_normal_world;
varying float v_sunward;

void vertex() {
	v_age = INSTANCE_CUSTOM.x;
	v_seed = INSTANCE_CUSTOM.y;
	v_normal_world = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 from_eye = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	v_sunward = max(dot(normalize(from_eye.xz + vec2(0.0001)),
			normalize(sun_direction.xz + vec2(0.0001))), 0.0);
}

void fragment() {
	vec2 nuv = vec2(UV.x * 2.0, UV.y) * erode_scale + vec2(v_seed * 7.31, v_seed * 3.17);
	float noise = texture(erode_noise, nuv).r * 0.65 + texture(erode_noise, nuv * 2.7 + 0.4).r * 0.35;
	// Eats in from the top, and from the ragged edges, as it ages.
	float wear = v_age * 1.15 - 0.12 + UV.y * top_first * (0.3 + v_age);
	float body = noise - wear;
	ALPHA = smoothstep(0.0, 0.04, body);
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	// Painted in two tones: the face turned to the sun, and the face away.
	vec3 n = normalize(v_normal_world) * (FRONT_FACING ? 1.0 : -1.0);
	float lit = smoothstep(-0.1, 0.1, dot(n, normalize(sun_direction)) + 0.15);
	vec3 colour = mix(shade_color.rgb, lit_color.rgb, lit);
	// Seen against the low sun, it glows warm.
	colour = mix(colour, warm_color.rgb, v_sunward * v_sunward * 0.6);
	float edge = 1.0 - smoothstep(0.0, 0.08, body);
	ALBEDO = (colour + edge * rim) * brightness;
}
