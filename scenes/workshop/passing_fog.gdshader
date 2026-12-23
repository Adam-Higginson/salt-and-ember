// Banks of fog sliding aft past a ship that never moves (passing_by.gd). Each
// is a soft card facing you. It thins where it meets the ship, the sea or you.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled,
		skip_vertex_transform;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 colour : source_color = vec4(0.4, 0.49, 0.53, 1.0);
uniform float thickness : hint_range(0.0, 1.0) = 0.5;
// How many times further from the ship the banks have drawn back.
uniform float apart = 1.0;
uniform float travel = 0.0;
// The stretch of sea the banks go round and round in, in metres.
uniform float stretch = 170.0;

varying float ends;
varying float seed;
varying float over_sea;

// Whole-number noise: the usual sin() kind leaves square patches here.
float speck(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + 32768) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n ^= n >> 15u;
	return float(n & 0xffffu) / 65535.0;
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(speck(i), speck(i + vec2(1, 0)), f.x),
			mix(speck(i + vec2(0, 1)), speck(i + vec2(1, 1)), f.x), f.y);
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
	vec2 p = UV * vec2(3.2, 1.7) + seed;
	float puff = cloud(p + TIME * 0.03) * 0.6 + cloud(p * 2.3 - TIME * 0.05) * 0.4;
	vec2 from = (UV - 0.5) * 2.0;
	float soft = 1.0 - smoothstep(0.15, 1.0, length(from));
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float room = clamp((VERTEX.z - behind.z / behind.w) / 6.0, 0.0, 1.0);
	float near = smoothstep(5.0, 18.0, -VERTEX.z);
	ALBEDO = colour.rgb;
	ALPHA = soft * smoothstep(0.2, 0.75, puff) * thickness * ends * room * near
			* smoothstep(-0.2, 4.0, over_sea);
}
