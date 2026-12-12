// Wild flowers in readable one-colour clusters (see FlowerCluster): heather,
// foxglove and white daisies, drawn as crossed cards and cut into their shapes
// here, so a hundred flowers are one draw call with no textures.
//
// It borrows island_leaf.gdshader's approach and the same shared wind (the
// Wind autoload's global uniforms): the whole flower leans downwind, more the
// higher up a point is, so its foot never moves; each flower sways to its own
// beat (from where it stands) and the head flutters a little. The light is
// taken the same way too: a golden rim and the low sun glowing through the
// petals (BACKLIGHT), which is what makes the cluster glow against the sunset.
//
// Mesh layout (built by FlowerCluster): COLOR.r is 0 for the stem and 1 for
// a head; UV is the head card's own 0 to 1 square (UV.y up its length, 0 at
// the base). The foxglove's bells and the heather's florets are drawn here.
shader_type spatial;
render_mode cull_disabled;

// 0 heather, 1 foxglove, 2 daisy.
uniform int kind = 0;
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
uniform float translucency = 0.55;

global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;

varying float v_head;
varying float v_height;
varying float v_shade;
varying float v_rand;


float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}


void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	v_head = COLOR.r;
	v_height = clamp(VERTEX.y, 0.0, 1.0);
	v_rand = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	v_shade = INSTANCE_CUSTOM.x;
	float tall = length(MODEL_MATRIX[1].xyz);
	float wind = wind_strength * wind_scale;
	float phase = v_rand * TAU;
	float wave = sin(TIME * swing_speed + phase) * 0.65
			+ sin(TIME * swing_speed * 0.47 + phase * 1.9) * 0.35;
	float lean = wind * (bend + gust_bend * wind_gust + swing * wave * (0.6 + wind_gust));
	float shape = v_height * v_height;
	vec2 push = wind_direction * lean * tall * shape * 2.0;
	float flick = sin(TIME * 6.0 + phase * 3.0 + VERTEX.x * 11.0) * flutter * wind
			* smoothstep(0.5, 1.0, v_height) * tall;
	vec3 moved = vec3(push.x - wind_direction.y * flick, -dot(push, push) * 0.5 / max(tall, 0.2),
			push.y + wind_direction.x * flick);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * moved;
}


void fragment() {
	vec2 uv = UV;
	vec3 colour = stem_colour * mix(0.8, 1.15, v_shade);
	float alpha = 1.0;
	float deep = 0.0;
	if (v_head > 0.5) {
		if (kind == 0) {
			// Heather: a spike of tiny florets, a ragged edge that narrows to
			// a tip, flecked with deeper and lighter bells.
			float width = mix(0.5, 0.12, uv.y);
			float side = abs(uv.x - 0.5);
			float floret = hash(floor(vec2(uv.x * 7.0, uv.y * 14.0)) + v_rand * 9.0);
			alpha = step(side, width * (0.55 + 0.6 * floret));
			deep = floret;
			colour = mix(head_deep, head_colour, 0.35 + 0.65 * floret);
		} else if (kind == 1) {
			// Foxglove: bells hanging from a tall spike, big at the base and
			// small at the top, alternate sides, speckled in the throat.
			float cells = 6.0;
			float row = floor(uv.y * cells);
			float local = fract(uv.y * cells);
			float side_swing = mod(row, 2.0) * 2.0 - 1.0;
			float size = mix(0.42, 0.16, uv.y);
			vec2 centre = vec2(0.5 + side_swing * 0.1 * (1.0 - uv.y), 0.5);
			vec2 d = vec2((uv.x - centre.x) / size, (local - centre.y) / 0.55);
			float bell = length(d);
			alpha = step(bell, 1.0);
			// The bell's mouth (the lower part) is paler, its throat deep.
			deep = smoothstep(0.3, -0.7, d.y) * 0.8;
			colour = mix(head_colour, head_deep, deep * 0.9);
			float speck = hash(floor(uv * vec2(40.0, 70.0)));
			colour = mix(colour, head_deep, step(0.93, speck) * (1.0 - deep));
			// Unopened buds at the very tip.
			alpha = max(alpha, step(0.9, uv.y) * step(abs(uv.x - 0.5), 0.07 * (1.0 - uv.y) * 9.0));
		} else {
			// Daisy: petals round a yellow eye.
			vec2 p = uv * 2.0 - 1.0;
			float r = length(p);
			float a = atan(p.y, p.x);
			float petals = 0.75 + 0.25 * cos(a * 9.0);
			alpha = step(r, petals);
			colour = mix(head_deep, head_colour, smoothstep(0.1, 0.7, r));
			colour = mix(colour, centre_colour, step(r, 0.26));
		}
		colour *= mix(0.9, 1.1, v_shade);
		EMISSION = colour * 0.05;
		BACKLIGHT = colour * translucency;
	} else {
		// A stem: paler towards the top where it catches the light.
		colour = mix(stem_colour * 0.7, stem_colour * 1.2, v_height);
		BACKLIGHT = colour * 0.3;
	}
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = colour;
	RIM = 0.25;
	RIM_TINT = 0.5;
	ROUGHNESS = 0.8;
	SPECULAR = 0.1;
	// Both faces lit as the ground is (facing up): the side of a card away
	// from the light isn't dark, and the flower melts into its meadow.
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}
