// The pots of hydrangeas (scenes/props/home/hydrangea_pots.tscn): the leaves and
// blooms sway in the island's shared wind (the Wind autoload), harder as a storm
// blows up, while the clay pots and the slab stay still. The model is one mesh
// with one picture, so what is clay or stone is told by its colour in the picture.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
// Where the plants begin and end, up the model, in metres.
uniform float soil = 0.42;
uniform float top = 1.07;
group_uniforms wind;
// How far the tops lean in the usual breeze, how much further in a gust and how
// far they sway about that, in metres; and how far the leaves flutter.
uniform float bend = 0.02;
uniform float gust_bend = 0.02;
uniform float swing = 0.02;
uniform float flutter = 0.006;
group_uniforms;
global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;

void vertex() {
	vec3 paint = textureLod(albedo_texture, UV, 3.0).rgb;
	// Clay is orange and stone is grey: leaves are greener than red, and blooms
	// are bluer than green.
	float plant = smoothstep(0.0, 0.05, max(paint.g - paint.r, paint.b - paint.g));
	mat3 turn = mat3(MODEL_MATRIX);
	vec3 raised = turn * VERTEX;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 at = raised + origin;
	float up = clamp((raised.y - soil) / (top - soil), 0.0, 1.0) * plant;
	float phase = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453) * TAU;
	float beat = sin(TIME * 1.7 + phase + at.x * 2.0) * 0.6
			+ sin(TIME * 3.1 + phase * 1.9 + at.z * 3.0) * 0.4;
	float lean = wind_strength * (bend + gust_bend * wind_gust + swing * beat) * up;
	float quick = sin(TIME * 9.0 + dot(at, vec3(17.0, 11.0, 13.0))) * flutter * wind_strength * up;
	vec3 push = vec3(wind_direction.x * lean, -lean * lean * 1.5 + quick, wind_direction.y * lean);
	VERTEX += inverse(turn) * push;
}

void fragment() {
	ALBEDO = texture(albedo_texture, UV).rgb * tint.rgb;
	ROUGHNESS = roughness;
}
