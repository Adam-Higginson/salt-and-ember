// Banks of the storm's own fog sliding aft past a ship that never moves
// (passing_by.gd). Each is a soft card facing you, curling over on itself like the
// storm in the spyglass. It thins where it meets the ship, the sea or you.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled,
		skip_vertex_transform;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 colour : source_color = vec4(0.33, 0.28, 0.47, 1.0);
uniform float thickness : hint_range(0.0, 1.0) = 0.5;
// How bright the lightning in the storm is now.
uniform float flash = 0.0;
// How many times further from the ship the banks have drawn back.
uniform float apart = 1.0;
uniform float travel = 0.0;
// The stretch of sea the banks go round and round in, in metres.
uniform float stretch = 170.0;

varying float ends;
varying float seed;
varying float over_sea;

#include "res://shaders/spyglass_clouds.gdshaderinc"

float puffs(vec2 p) {
	return noise(p) * 0.56 + noise(p * 2.13 + 14.7) * 0.28 + noise(p * 4.4 + 2.3) * 0.16;
}

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	float along = mod(middle.z + travel, stretch) / stretch;
	middle.z = (along - 0.55) * stretch;
	middle.x *= apart;
	ends = smoothstep(0.0, 0.2, along) * (1.0 - smoothstep(0.8, 1.0, along));
	seed = float(INSTANCE_ID) * 7.3;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	VERTEX = (VIEW_MATRIX * vec4(middle, 1.0)).xyz + vec3(VERTEX.xy * size, 0.0);
	over_sea = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec2 from = (UV - 0.5) * 2.0;
	float soft = 1.0 - smoothstep(0.15, 1.0, length(from));
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float room = clamp((VERTEX.z - behind.z / behind.w) / 6.0, 0.0, 1.0);
	float near = smoothstep(5.0, 18.0, -VERTEX.z);
	float most = soft * thickness * ends * room * near * smoothstep(-0.2, 4.0, over_sea);
	if (most < 0.004) {
		discard;
	}
	// Two slow eddies turn the bank over on itself.
	vec2 at = UV * vec2(3.2, 1.7);
	at = curl(at, vec2(1.0, 0.75), 0.55, 1.5 + 0.5 * sin(TIME * 0.21 + seed));
	at = curl(at, vec2(2.25, 0.95), 0.5, -1.2 - 0.5 * sin(TIME * 0.17 + seed * 1.7));
	at += seed;
	float body = puffs(at + TIME * 0.03);
	float fine = puffs(at * 3.1 + body * 1.6 - TIME * 0.05);
	float puff = body * 0.65 + fine * 0.35;
	float fold = smoothstep(0.3, 0.72, puff);
	ALBEDO = colour.rgb * mix(0.5, 1.35, fold) + vec3(0.1, 0.06, 0.26) * flash * fold;
	ALPHA = smoothstep(0.28, 0.66, puff) * most;
}
