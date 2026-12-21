shader_type spatial;
// A local, luminous haze inside a box (#631). The box is drawn from the
// inside (its far faces); for each pixel the shader walks the part of the view
// ray that is inside the box and in front of whatever is drawn there, and adds
// up the haze along it. So it needs no volumetric fog in the environment, is
// cut off by trees and ground in front of it, and thins towards the box's
// sides, top and ends.
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform vec3 half_extents = vec3(10.0, 4.0, 10.0);
uniform vec4 haze_color : source_color = vec4(0.93, 0.9, 0.76, 1.0);
// Haze per metre of view ray, in the box's middle.
uniform bool wisps = false;
uniform float density = 0.05;
// How many metres in from a face the haze fades to nothing.
uniform float edge_falloff = 4.0;
// 0: the same at every height; 1: thick at the bottom, none at the top.
uniform float height_falloff = 0.5;
// Brightens the colour past white so it glows (the island's glow picks it up).
uniform float luminosity = 1.0;
uniform float max_opacity = 0.85;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 v_local;
varying vec3 v_camera;

const int STEPS = 10;

// Bilinear value noise stretched along the breeze. Sample in world space
// so the two currents flow continuously through neighbouring pools.
float hash_cell(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vapour(vec2 at) {
	vec2 cell = floor(at);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	return mix(mix(hash_cell(cell), hash_cell(cell + vec2(1, 0)), f.x),
			mix(hash_cell(cell + vec2(0, 1)), hash_cell(cell + vec2(1)), f.x), f.y);
}

void vertex() {
	v_local = VERTEX;
	v_camera = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 to_far = v_local - v_camera;
	float far_t = length(to_far);
	vec3 dir = to_far / max(far_t, 0.0001);
	// Where the ray enters the box (0 when the camera is already inside).
	vec3 inv = 1.0 / (dir + vec3(sign(dir.x + 0.00001) * 0.00001));
	vec3 t_a = (-half_extents - v_camera) * inv;
	vec3 t_b = (half_extents - v_camera) * inv;
	float near_t = max(max(min(t_a.x, t_b.x), min(t_a.y, t_b.y)), min(t_a.z, t_b.z));
	near_t = max(near_t, 0.0);
	// Stop at whatever is drawn in front of the box's far side.
	float depth = texture(depth_tex, SCREEN_UV).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV * 2.0 - 1.0, depth), 1.0);
	view.xyz /= view.w;
	vec3 scene_world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	float scene_t = distance(CAMERA_POSITION_WORLD, scene_world);
	float end_t = min(far_t, scene_t);
	float length_in = end_t - near_t;
	if (length_in <= 0.0) {
		discard;
	}
	float step_len = length_in / float(STEPS);
	float optical = 0.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 p = v_camera + dir * (near_t + (float(i) + 0.5) * step_len);
		vec3 inside = half_extents - abs(p);
		float edge = clamp(min(inside.x, min(inside.y, inside.z)) / max(edge_falloff, 0.001), 0.0, 1.0);
		edge = edge * edge * (3.0 - 2.0 * edge);
		float up = clamp((p.y + half_extents.y) / (2.0 * half_extents.y), 0.0, 1.0);
		if (wisps) {
			vec3 world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
			vec2 drift = world.xz + vec2(-0.23, 0.053) * TIME;
			float curl = vapour(drift * vec2(0.54, 1.23));
			float wisp = vapour(drift * vec2(0.87, 2.7) + curl + world.y * 1.7
					+ vec2(0.08, 0.0) * TIME);
			edge *= smoothstep(0.28, 0.76, mix(curl, wisp, 0.45));
			edge *= 1.0 - smoothstep(0.42, 0.86, up + (wisp - 0.5) * 0.38);
		}
		optical += edge * (1.0 - height_falloff * up) * density * step_len;
	}
	ALBEDO = haze_color.rgb * luminosity;
	ALPHA = (1.0 - exp(-optical)) * max_opacity * haze_color.a;
}
