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
#include "res://shaders/lantern_mist.gdshaderinc"
uniform bool storm = false;
uniform bool wisps = false;
uniform sampler2D billows : filter_linear_mipmap, repeat_enable;
uniform sampler2D footsteps : filter_linear, repeat_disable, hint_default_black;
uniform vec3 trail_uv;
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
	float light = 0.0;
	float amber = 0.;
	for (int i = 0; i < STEPS; i++) {
		vec3 p = v_camera + dir * (near_t + (float(i) + 0.5) * step_len);
		vec3 inside = half_extents - abs(p);
		float edge = clamp(min(inside.x, min(inside.y, inside.z)) / max(edge_falloff, 0.001), 0.0, 1.0);
		edge = edge * edge * (3.0 - 2.0 * edge);
		float up = clamp((p.y + half_extents.y) / (2.0 * half_extents.y), 0.0, 1.0);
		vec3 world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
		if (storm) {
			float ridge = sin(dot(world, vec3(1.25, .84, .63)) + TIME * .89);
			vec2 rim = lantern_mist(world, .5 + .5 * ridge, TIME);
			edge *= mix(.08, 1., rim.x);
			amber += edge * rim.y * step_len * density;
		}
		if (wisps) {
			// The cove fog bank's two counter-moving cloud layers, seen from inside.
			vec2 uv = world.xz * vec2(0.055, 0.085) + vec2(-0.022, 0.008) * TIME;
			float lump = textureLod(billows, uv + world.y * 0.065, 1.0).r;
			float wisp = textureLod(billows, uv * 2.3 + vec2(0.074, -0.012) * TIME
					+ vec2(lump * 0.14, world.y * 0.25), 1.0).r;
			vec2 trail = (world.xz - trail_uv.xy) * trail_uv.z;
			float part = textureLod(footsteps, trail + (wisp - 0.5) * 0.012, 0.0).r;
			float crest = up + (0.5 - lump) * 0.8 + (0.5 - wisp) * 0.42;
			float cloud = smoothstep(0.31, 0.69, mix(lump, wisp, 0.36));
			edge *= (1.0 - smoothstep(0.45, 0.87, crest)) * cloud;
			// A little vapour piles up along the outside of a moving foot.
			edge *= (1.0 - part) * (1.0 + 2.4 * part * (1.0 - part));
			light += edge * smoothstep(0.4, 0.8, lump) * density * step_len;
		}
		optical += edge * (1.0 - height_falloff * up) * density * step_len;
	}
	ALBEDO = haze_color.rgb * luminosity;
	if (wisps) {
		ALBEDO = mix(ALBEDO, vec3(0.91, 0.86, 0.71), 0.32 * light / max(0.001, optical));
	}
	if (storm) {
		ALBEDO = wisps ? vec3(.14, .11, .29) : vec3(.058, .05, .12);
		ALBEDO += vec3(.43, .155, .045) * min(1., amber / max(.001, optical));
	}
	ALPHA = (1.0 - exp(-optical)) * max_opacity * haze_color.a;
}
