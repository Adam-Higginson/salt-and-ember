// A puff of mist or a big drop from a splash (SeaSplashes,
// scripts/sea/sea_splashes.gd): a quad that always faces the camera, drawn
// from the MultiMesh's custom data. One shader for both; the materials set
// how soft it is: mist is a wide, soft, ragged cloud that fades away, a drop
// a small crisp blob with a bright spot.
//
// INSTANCE_CUSTOM: x its age (0 to 1), y a random seed, z its size in metres,
// w the water's height where it was thrown up. A quad crossing the water would
// be cut off in a hard line, so it fades out towards that height.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform vec4 cool_color : source_color = vec4(0.72, 0.72, 0.9, 1.0);
uniform vec4 warm_color : source_color = vec4(1.0, 0.68, 0.4, 1.0);
// The direction towards the sun, as in the water's material.
uniform vec3 sun_direction = vec3(-0.37, 0.055, -0.93);
// How strong it is overall, and how soft its edge (0.05 crisp, 0.5 a cloud).
uniform float strength : hint_range(0.0, 2.0) = 0.6;
uniform float softness : hint_range(0.01, 0.5) = 0.4;
// How taller than wide it's drawn (a falling drop is a little long).
uniform float stretch : hint_range(0.5, 2.0) = 1.0;
// From what age it fades out (a drop stays whole until it falls in).
uniform float fade_from : hint_range(0.0, 1.0) = 0.3;
// A bright spot towards the top (a drop catching the light); 0 for mist.
uniform float glint : hint_range(0.0, 1.0) = 0.0;
// The noise that roughens the edge.
uniform sampler2D edge_noise : filter_linear_mipmap, repeat_enable;

varying float v_age;
varying float v_seed;
varying float v_sunward;
varying float v_floor;
varying float v_size;
varying float v_height;

void vertex() {
	float size = INSTANCE_CUSTOM.z;
	mat4 facing = mat4(
		vec4(normalize(INV_VIEW_MATRIX[0].xyz) * size, 0.0),
		vec4(normalize(INV_VIEW_MATRIX[1].xyz) * size * stretch, 0.0),
		vec4(normalize(INV_VIEW_MATRIX[2].xyz) * size, 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	v_age = INSTANCE_CUSTOM.x;
	v_floor = INSTANCE_CUSTOM.w;
	v_size = size;
	v_height = (facing * vec4(VERTEX, 1.0)).y;
	v_seed = INSTANCE_CUSTOM.y;
	vec3 from_eye = MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD;
	v_sunward = max(dot(normalize(from_eye.xz + vec2(0.0001)),
			normalize(sun_direction.xz + vec2(0.0001))), 0.0);
}

void fragment() {
	vec2 p = UV - 0.5;
	float ragged = texture(edge_noise, p * 0.7 + vec2(v_seed * 5.3, v_age * 0.4)).r;
	float d = length(p) + (ragged - 0.5) * softness * 0.6;
	float shape = 1.0 - smoothstep(0.5 - softness, 0.48, d);
	float fade = smoothstep(0.0, 0.08, v_age) * (1.0 - smoothstep(fade_from, 1.0, v_age));
	vec3 colour = mix(cool_color.rgb, warm_color.rgb, v_sunward * v_sunward);
	float spot = glint * (1.0 - smoothstep(0.0, 0.14, length(p - vec2(-0.08, -0.12))));
	ALBEDO = colour * (0.85 + 0.5 * v_sunward * v_sunward) + spot;
	float above = smoothstep(v_floor, v_floor + 0.25 + 0.25 * v_size, v_height);
	ALPHA = shape * fade * strength * above;
}
