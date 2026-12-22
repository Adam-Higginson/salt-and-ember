// Painted leaves on cards, for a bush you walk up to (#840; the mesh comes from
// tools/props/forage_props.py). It follows leaf_card.gdshader, which draws the
// trees' crowns: the normals point out of the whole bush, so it shades as one
// soft mass, cool and dark within and warm on the lit outside, and light comes
// through the leaves from behind. Here the leaves keep their own paint.
// COLOR.r is how far out in the bush a leaf is, .g how much that end of it
// moves, .b its own random number.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cutoff : hint_range(0.0, 1.0) = 0.5;
uniform vec3 under_tint : source_color = vec3(0.42, 0.47, 0.6);
uniform vec3 top_tint : source_color = vec3(1.0, 0.98, 0.9);
uniform vec3 through_color : source_color = vec3(0.3, 0.34, 0.1);
uniform float sway = 0.02;
uniform float flutter = 0.012;

global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform float wind_gust;

varying vec3 paint;


void vertex() {
	paint = COLOR.rgb;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float beat = TIME * 1.3 + origin.x * 0.7 + origin.z * 0.4;
	float wave = sin(beat) * 0.65 + sin(beat * 0.47 + 1.9) * 0.35;
	float tall = clamp(VERTEX.y, 0.0, 1.2);
	vec2 push = wind_direction * wind_strength * sway * tall * (1.0 + wind_gust + wave);
	float flick = sin(TIME * 5.0 + paint.b * TAU) * flutter * wind_strength * paint.g;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(push.x, flick, push.y);
}


void fragment() {
	vec4 leaf = texture(leaves, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	vec3 tint = mix(under_tint, top_tint, smoothstep(0.1, 0.75, paint.r));
	ALBEDO = leaf.rgb * tint * mix(0.88, 1.08, paint.b);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = through_color * paint.r;
	// Both sides are lit as the outside of the bush.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
