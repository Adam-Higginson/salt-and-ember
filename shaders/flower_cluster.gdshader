// Wild flowers in one-colour clusters (see FlowerCluster): heather, foxglove
// and white daisies, modelled there petal by petal and painted here, so a
// clump of flowers is one draw call with no textures.
//
// It uses the island's shared wind (the Wind autoload's global uniforms): the
// whole flower leans downwind, more the higher up a point is, so its foot
// never moves; each flower sways to its own beat (from where it stands) and
// the head flutters a little. A little of the low sun comes through the petals
// (BACKLIGHT).
//
// Mesh layout (built by FlowerCluster): COLOR.r is the part (0 a stem or leaf,
// 0.5 a daisy's eye, 1 a petal) and COLOR.g how deep in shade the point is.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 head_colour : source_color = vec3(0.55, 0.28, 0.62);
// A darker shade for the base of the head, the throat, the shadow side.
uniform vec3 head_deep : source_color = vec3(0.34, 0.15, 0.42);
uniform vec3 stem_colour : source_color = vec3(0.3, 0.38, 0.17);
uniform vec3 centre_colour : source_color = vec3(0.95, 0.72, 0.2);
// How much of the wind they take, 1 is the island's wind.
uniform float wind_scale = 1.0;
// How far the top leans downwind per metre of height in a breeze, and the sway.
uniform float bend = 0.1;
uniform float gust_bend = 0.1;
uniform float swing = 0.05;
uniform float swing_speed = 1.3;
uniform float flutter = 0.03;
// The glow from the sun through the petals, 0 to 1.
// Low, because the island's low sun bloomed pale petals into white lamps.
uniform float translucency = 0.25;

global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;

varying float v_part;
varying float v_deep;
varying vec3 v_normal;
varying float v_shade;


void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	v_part = COLOR.r;
	v_deep = COLOR.g;
	v_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float height = clamp(VERTEX.y, 0.0, 1.0);
	float beat = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	v_shade = INSTANCE_CUSTOM.x;
	float tall = length(MODEL_MATRIX[1].xyz);
	float wind = wind_strength * wind_scale;
	float phase = beat * TAU;
	float wave = sin(TIME * swing_speed + phase) * 0.65
			+ sin(TIME * swing_speed * 0.47 + phase * 1.9) * 0.35;
	float lean = wind * (bend + gust_bend * wind_gust + swing * wave * (0.6 + wind_gust));
	float shape = height * height;
	vec2 push = wind_direction * lean * tall * shape * 2.0;
	float flick = sin(TIME * 6.0 + phase * 3.0 + VERTEX.x * 11.0) * flutter * wind
			* smoothstep(0.5, 1.0, height) * tall;
	vec3 moved = vec3(push.x - wind_direction.y * flick, -dot(push, push) * 0.5 / max(tall, 0.2),
			push.y + wind_direction.x * flick);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * moved;
}


void fragment() {
	vec3 colour;
	if (v_part > 0.75) {
		// A petal or bell: deep where it tucks in, its full colour at the tip,
		// and no two flowers quite the same.
		colour = mix(head_colour, head_deep, v_deep * 0.85);
		colour *= mix(0.86, 1.08, v_shade);
		BACKLIGHT = colour * translucency;
	} else if (v_part > 0.25) {
		// A daisy's eye.
		colour = mix(centre_colour, centre_colour * vec3(0.75, 0.5, 0.3), v_deep);
	} else {
		// A stem or leaf: paler towards the top where it catches the light.
		colour = mix(stem_colour * 1.25, stem_colour * 0.6, v_deep) * mix(0.8, 1.15, v_shade);
		BACKLIGHT = colour * 0.2;
	}
	ALBEDO = colour;
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
	// Halfway between the petal's own shape and the ground's: enough to see it
	// is round, and still sitting in its meadow's light. Both faces alike.
	NORMAL = normalize(mix(v_normal, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.45));
}
