// Our own modelled props (tools/props), painted like the models we bought: brush
// strokes from a painted picture, laid from three sides in each part's own space
// so they never swim or smear, over the colours, worn edges and dark corners kept
// in the vertex colours. tools/props/kit.py writes each part's own space into the
// two UVs, with the grain (its longest side) up the picture.
//
// Nets and cloth can blow in the island's shared wind (the Wind autoload). The
// spare half of the second UV says how far below what holds it a point hangs, in
// metres: nothing for a pole, a knot or a tabletop. Below nothing means it hangs
// against something, like a cloth over a table's edge, and only blows outwards.
shader_type spatial;

// The strokes, evened out so that they average mid grey (tools/props/paints.py).
uniform sampler2D strokes : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// How many times the picture repeats in a metre.
uniform float repeats = 1.2;
uniform float strength : hint_range(0.0, 1.5) = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
// Light of its own, for something that has to be found against a dark sky.
uniform vec4 glow_colour : source_color = vec4(1.0, 0.45, 0.10, 1.0);
uniform float glow : hint_range(0.0, 2.0) = 0.0;

// How much of the wind it takes: none indoors, 1 out in the open.
uniform float wind_scale = 0.0;
group_uniforms wind;
// How far it leans in the usual breeze, how much further in a gust, and how far
// it swings about that, all in radians. A gale (strength 3) is three times these.
uniform float bend = 0.1;
uniform float gust_bend = 0.07;
uniform float swing = 0.055;
// The most it ever leans, in radians.
uniform float most = 0.62;
// How far ripples lift it, in metres in the usual breeze.
uniform float ripple = 0.018;
group_uniforms;
global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;

varying vec3 part;

// Where a point hanging [hangs] metres down is blown to, in the model's own
// space, whose front and back are its Z. It never blows sideways, into its posts.
vec3 blown(vec3 at, float hangs, float phase, float across) {
	float wind = wind_strength * wind_scale;
	float drop = abs(hangs);
	// Three ripples running down and along it. The quick one is only for a gale.
	float gale = smoothstep(1.2, 3.0, wind);
	float wave = sin(TIME * 2.3 + phase - drop * 5.0 + at.x * 3.1) * 0.6
			+ sin(TIME * 3.7 + phase * 1.7 - drop * 8.0 - at.x * 5.3) * 0.4;
	float snap = sin(TIME * 11.0 + phase - drop * 13.0 + at.x * 7.0);
	float lift = ripple * wind * (wave + snap * gale * 0.45) * smoothstep(0.0, 0.35, drop);
	float beat = sin(TIME * 1.3 + phase) * 0.6 + sin(TIME * 2.9 + phase * 1.9 + at.x) * 0.4;
	float lean = wind * (across * (bend + gust_bend * wind_gust) + swing * beat);
	float side = 1.0;
	if (hangs < 0.0) {
		side = at.z < 0.0 ? -1.0 : 1.0;
		// The wind behind it presses it flat, and what gets under it lifts it.
		lean = wind * (max(across * side, 0.0) * (bend + gust_bend * wind_gust)
				+ (swing + 0.03 * wind) * (0.5 + 0.5 * beat));
		lift = abs(lift);
	}
	lean = most * tanh(lean / most);
	return at + vec3(0.0, drop * (1.0 - cos(lean)), side * (drop * sin(lean) + lift));
}

void vertex() {
	part = vec3(UV, UV2.x);
	float hangs = 1.0 - UV2.y;
	if (wind_scale > 0.0 && abs(hangs) > 0.0005) {
		vec3 forward = normalize(MODEL_MATRIX[2].xyz);
		vec3 origin = MODEL_MATRIX[3].xyz;
		float phase = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453) * TAU;
		float across = dot(wind_direction, forward.xz);
		vec3 at = VERTEX;
		VERTEX = blown(at, hangs, phase, across);
		// Turn the light with it: how the push changes along it and down it.
		vec3 along = blown(at + vec3(0.02, 0.0, 0.0), hangs, phase, across) - VERTEX;
		vec3 down = blown(at + vec3(0.0, -0.02, 0.0), hangs + 0.02 * sign(hangs), phase, across)
				- VERTEX;
		vec3 leant = normalize(cross(down, along));
		NORMAL = normalize(NORMAL + (leant - vec3(0.0, 0.0, 1.0)) * NORMAL.z);
	}
}

void fragment() {
	// The way each face looks in its part's own space.
	vec3 across = dFdx(part);
	vec3 up = dFdy(part);
	vec3 facing = abs(cross(across, up));
	vec3 share = pow(facing / max(facing.x + facing.y + facing.z, 1e-12), vec3(5.0));
	share /= max(share.x + share.y + share.z, 1e-5);
	vec3 p = part * repeats;
	vec3 paint = textureGrad(strokes, p.yz, across.yz * repeats, up.yz * repeats).rgb * share.x
			+ textureGrad(strokes, p.xz, across.xz * repeats, up.xz * repeats).rgb * share.y
			+ textureGrad(strokes, p.xy, across.xy * repeats, up.xy * repeats).rgb * share.z;
	vec3 base = pow(COLOR.rgb, vec3(2.2)) * tint.rgb;
	float light = dot(paint, vec3(0.3, 0.6, 0.1)) * 2.0;
	ALBEDO = base * mix(vec3(1.0), paint * 2.0, strength);
	ROUGHNESS = clamp(roughness + (1.0 - light) * 0.12, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.3;
	EMISSION = glow_colour.rgb * glow * mix(vec3(1.0), paint * 2.0, strength);
}
