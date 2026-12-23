// The pots of hydrangeas (scenes/props/home/hydrangea_pots.tscn): the leaves and
// blooms sway in the island's shared wind (the Wind autoload), harder as a storm
// blows up, while the clay pots and the slab stay still. The model is one mesh, so
// what is plant is told by where it is: above the rim of the pot it stands in.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
// All in the model's own units, about its middle. The big pot: its centre (x, z),
// and how far out its rim counts, fading to the small pots' lower one.
uniform vec2 big_pot = vec2(0.12, -0.03);
uniform vec2 big_reach = vec2(0.25, 0.31);
uniform float big_rim = 0.06;
uniform float small_rim = -0.08;
// The highest bloom.
uniform float top = 0.424;
group_uniforms wind;
// How far the tops lean in the usual breeze, how much further in a gust and how
// far they sway about that, as a part of the plant's height; and how far the leaves flutter.
uniform float bend = 0.028;
uniform float gust_bend = 0.028;
uniform float swing = 0.032;
uniform float flutter = 0.006;
group_uniforms;
global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;

void vertex() {
	float rim = mix(big_rim, small_rim,
			smoothstep(big_reach.x, big_reach.y, distance(VERTEX.xz, big_pot)));
	float up = clamp((VERTEX.y - rim) / (top - rim), 0.0, 1.0);
	mat3 turn = mat3(MODEL_MATRIX);
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 at = turn * VERTEX + origin;
	float tall = length(turn[1]);
	float phase = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453) * TAU;
	float beat = sin(TIME * 1.7 + phase + at.x * 2.0) * 0.6
			+ sin(TIME * 3.1 + phase * 1.9 + at.z * 3.0) * 0.4;
	float lean = wind_strength * (bend + gust_bend * wind_gust + swing * beat) * up;
	float quick = sin(TIME * 9.0 + dot(at, vec3(17.0, 11.0, 13.0))) * flutter * wind_strength * up;
	vec3 push = vec3(wind_direction.x * lean, -lean * lean * 1.5 + quick, wind_direction.y * lean);
	VERTEX += inverse(turn) * push * tall;
}

void fragment() {
	ALBEDO = texture(albedo_texture, UV).rgb * tint.rgb;
	ROUGHNESS = roughness;
}
