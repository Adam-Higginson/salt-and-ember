// The water in the air in one of the home stream's falls (Waterfall,
// scripts/terrain/waterfall.gd): three curtains, one before another, each
// more torn than the one behind it.
//
// UV.x is metres across from the fall's middle and UV.y how long the water
// there has been falling, in seconds. The pattern slides along that time, not
// along the distance, so it gathers speed and draws out as it drops, as
// falling water does. UV2 is across (0 to 1) and how far down (0 to 1).
// COLOR.r is which curtain (0 the back one, 1 the front), COLOR.g how much
// water runs down here (the fall leaves its lip in a few thick tongues),
// COLOR.b how tall the fall is (1 at five metres and over).
shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;

uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

// Clear water at the lip, the water in the shadows between the strands, and
// the white it breaks into.
uniform vec4 clear_colour : source_color = vec4(0.05, 0.31, 0.36, 1.0);
uniform vec4 shade_colour : source_color = vec4(0.17, 0.40, 0.52, 1.0);
uniform vec4 white_colour : source_color = vec4(0.80, 0.88, 0.93, 1.0);
// How fast it falls: 1 is as fast as real water would.
uniform float fall_rate : hint_range(0.1, 2.0) = 0.8;
// How soon it breaks into white, and how ragged it is by the bottom.
uniform float break_at : hint_range(0.0, 1.0) = 0.22;
uniform float tearing : hint_range(0.0, 1.0) = 0.55;
// How much light comes through it from behind, and how much it always has.
uniform float through_light : hint_range(0.0, 2.0) = 0.7;
uniform float own_light : hint_range(0.0, 1.0) = 0.10;

varying float away;


void vertex() {
	// Bulges run down it with the water, and it swings a little, more the
	// further it has fallen.
	float down = UV2.y;
	float phase = UV.y - TIME * fall_rate;
	float bulge = sin(phase * 13.0 + UV.x * 2.3) * 0.6 + sin(phase * 21.0 - UV.x * 4.1) * 0.4;
	float swing = sin(TIME * 0.9 + UV.x * 0.8 + COLOR.r * 2.0) * 0.5
			+ sin(TIME * 1.7 + UV.x * 1.9) * 0.3;
	VERTEX += NORMAL * (bulge * 0.035 + swing * 0.05) * down * COLOR.b;
}


void fragment() {
	float down = UV2.y;
	float curtain = COLOR.r;
	float phase = UV.y - TIME * fall_rate * (1.0 + 0.12 * curtain);
	// Everything is bent by the same slow lumps, so the strands sway together.
	float lumps = texture(strands, vec2(UV.x * 0.21 + curtain * 0.4, phase * 0.55)).b;
	float x = UV.x + (lumps - 0.5) * 0.22 * down;
	vec2 broad = vec2(x * 0.42 + curtain * 0.37, phase * 0.85);
	vec2 fine = vec2(x * 0.62 + curtain * 0.61, phase * 1.35);
	float rope = texture(strands, broad).r;
	float thread = texture(strands, fine).g;

	// How much water is at this pixel.
	float body = COLOR.g * 0.5 + rope * 0.55 + thread * 0.22 + (lumps - 0.5) * 0.35;
	// It breaks into spray as it falls: froth eats its thin parts.
	float eaten = texture(foam, vec2(x * 0.55, phase * 1.1 + curtain * 0.3)).g;
	float torn = tearing * smoothstep(0.1, 1.0, down) * COLOR.b;
	body -= torn * (1.0 - eaten) * 0.75;

	// The edges fray: a long tooth of water here, a gap there.
	float edge = 1.0 - abs(UV2.x * 2.0 - 1.0);
	float fray = smoothstep(0.0, 0.30, edge - (1.0 - rope) * 0.20 + 0.03);
	// Whole across the lip, before it has had time to tear.
	fray = mix(smoothstep(0.0, 0.05, edge), fray, smoothstep(0.0, 0.10, down));
	float need = mix(0.12, 0.80, curtain);
	float cover = smoothstep(need, need + mix(0.24, 0.20, curtain), body
			+ (1.0 - curtain) * 0.4 * (1.0 - smoothstep(0.0, 0.05, down))) * fray;

	// White where it is aerated: more the further it falls, and first along
	// the crests of the strands.
	float broken = smoothstep(break_at - 0.2, break_at + 0.35, down + (rope - 0.5) * 0.35);
	float crest = smoothstep(0.42, 0.80, rope * 0.62 + thread * 0.42 + COLOR.g * 0.08);
	float white = clamp(mix(crest * 0.40, 0.16 + crest * 0.82, broken), 0.0, 1.0);
	white = max(white, curtain * 0.62 * smoothstep(0.35, 0.6, rope + 0.2 * broken));
	// Air and spray whiten the last of it.
	white = max(white, smoothstep(0.72, 1.05, down) * (0.5 + 0.4 * eaten));
	vec3 water = mix(clear_colour.rgb, shade_colour.rgb, broken);
	// In three steps of paint, soft between.
	water = mix(water, mix(shade_colour.rgb, white_colour.rgb, 0.45), smoothstep(0.12, 0.42, white));
	water = mix(water, white_colour.rgb, smoothstep(0.46, 0.78, white));
	ALBEDO = water;

	// The strands stand out from the curtain: light catches their sides.
	float right = texture(strands, broad + vec2(0.012, 0.0)).r;
	float below = texture(strands, broad + vec2(0.0, 0.03)).r;
	vec2 slope = vec2(rope - right, rope - below) * mix(1.8, 3.2, broken);
	vec3 face = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(face + TANGENT * slope.x + BINORMAL * slope.y * 0.5);

	// Smooth glass over the lip, froth below.
	ROUGHNESS = mix(0.08, 0.75, clamp(broken + white * 0.5, 0.0, 1.0));
	SPECULAR = mix(0.7, 0.25, broken);
	EMISSION = water * own_light;

	// Soft where it comes off the lip, where it meets the pool and where it
	// lies against the rock.
	float raw = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	// It bursts white where it strikes a rock standing in its way.
	float burst = (1.0 - smoothstep(0.02, 0.24, gap + (eaten - 0.5) * 0.16))
			* smoothstep(0.08, 0.3, down) * COLOR.b;
	ALBEDO = mix(ALBEDO, white_colour.rgb, burst * 0.9);
	cover = max(cover, burst * smoothstep(0.35, 0.65, eaten + thread * 0.3) * fray * 0.8);
	ALPHA = cover * mix(0.93, 0.88, curtain) * smoothstep(0.0, 0.003, UV2.y)
			* smoothstep(0.0, 0.06, gap);
}


void light() {
	// Water lets light through, so it is bright all round, and brightest with
	// the sun behind it.
	float facing = clamp(dot(NORMAL, LIGHT) * 0.6 + 0.4, 0.0, 1.0);
	float through = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 4.0) * through_light;
	DIFFUSE_LIGHT += (facing + through) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	float shine = pow(max(dot(NORMAL, half_way), 0.0), mix(180.0, 12.0, ROUGHNESS));
	SPECULAR_LIGHT += shine * SPECULAR_AMOUNT * (1.0 - ROUGHNESS) * ATTENUATION * LIGHT_COLOR * 0.6;
}
