shader_type spatial;
render_mode cull_back;
// The Gullet's basalt (#1180): the creature, its armour, the pillars and the cistern are all cut
// from this, so that a sleeping arch and a waking animal are plainly the same stone.
// Dark slate with flecks of rust, wet where the water has been, with thin bright veins of light
// thrown up off the pool.

uniform sampler2D sculpt : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D sculpt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float has_sculpt = 0.0;
// On: the stone's grain is laid on from UV2, which stays put on something that moves.
uniform float moves = 0.0;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D cells : filter_linear_mipmap, repeat_enable;
uniform vec3 dark : source_color = vec3(0.075, 0.1, 0.122);
uniform vec3 pale : source_color = vec3(0.4, 0.49, 0.54);
uniform vec3 rust : source_color = vec3(0.42, 0.29, 0.13);
uniform vec3 glint : source_color = vec3(0.25, 0.78, 0.82);
uniform float veins : hint_range(0.0, 3.0) = 1.0;
// Goes to 0 when the light over the pool goes out.
uniform float lights : hint_range(0.0, 1.0) = 1.0;
// The floor is never a mirror: the spotlight would burn a white patch in it.
// How far all of it has given way, where GIVES_WAY is on.
uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform float least_rough : hint_range(0.0, 1.0) = 0.0;
uniform float water_level = -0.1;
// Standing wet all over, whatever its height.
uniform float wet : hint_range(0.0, 1.0) = 0.0;
// 1 while it sleeps: the teeth hide in the dark of the arch.
uniform float asleep : hint_range(0.0, 1.0) = 0.0;

varying vec3 world;
varying vec2 flat_at;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
#ifdef GIVES_WAY
	// Gone in a fine grid where it would stand between the lens and whoever hangs from it.
	float close = length(VERTEX);
	float grid = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (grid > smoothstep(2.2, 4.4, close) * (1.0 - gone * 0.9) + 0.02) {
		discard;
	}
#endif
	vec3 n = normalize(facing);
	// Laid on from the side it faces most. Where two sides meet the edge wanders, so that no straight
	// seam runs over a rounded stone.
	vec3 faces = abs(n) + (texture(grain, (world.xy + world.zz) * 0.31).r - 0.5) * vec3(0.5, 0.4, -0.5);
	bool on_top = faces.y > 0.7;
	bool on_front = faces.z > faces.x;
	vec2 on = on_top ? world.xz : vec2(on_front ? world.x : world.z, world.y);
	on = mix(on, UV2 * vec2(1.0, -1.0), moves);
	// How fast each is crossed, taken before choosing between them: across the edge itself it would
	// come out huge, and leave a line of blur.
	vec3 over = dFdx(world);
	vec3 down = dFdy(world);
	vec2 ox = mix(on_top ? over.xz : vec2(on_front ? over.x : over.z, over.y), dFdx(UV2), moves);
	vec2 oy = mix(on_top ? down.xz : vec2(on_front ? down.x : down.z, down.y), dFdy(UV2), moves);
	vec4 wide = textureGrad(grain, on * 0.055, ox * 0.055, oy * 0.055);
	vec4 fine = textureGrad(grain, on * 0.37 + wide.r * 0.08, ox * 0.37, oy * 0.37);
	vec4 grit = textureGrad(grain, on * 1.9, ox * 1.9, oy * 1.9);

	vec3 skin = texture(sculpt, UV).rgb;
	float light = dot(skin, vec3(0.3, 0.5, 0.2));
	float warm = clamp((skin.r - skin.b) * 4.0, 0.0, 1.0);
	float tooth = smoothstep(0.24, 0.5, light) * smoothstep(0.16, 0.02, max(skin.r, max(skin.g, skin.b)) - min(skin.r, min(skin.g, skin.b)));
	float shade = mix(COLOR.r * 0.34 + fine.r * 0.3 + grit.r * 0.14, smoothstep(0.02, 0.42, light) * 0.8 + (fine.r - 0.5) * 0.25, has_sculpt);
	// Worn pale along the edges of each block.
	shade += mix((1.0 - COLOR.b) * 0.16 * COLOR.g, 0.0, has_sculpt);
	vec3 stone = mix(dark, pale, clamp(shade * shade * 1.25, 0.0, 1.0));
	stone = mix(stone, mix(stone, skin, 0.3), has_sculpt * 0.5);
	stone = mix(stone, rust * (0.5 + shade), smoothstep(0.62, 0.8, fine.r * 0.6 + grit.r * 0.5) * mix(0.3, 0.55, has_sculpt));
	stone = mix(stone, skin * vec3(0.95, 0.9, 0.8), has_sculpt * warm * 0.8);
	vec3 ivory = mix(vec3(0.2, 0.19, 0.17), vec3(0.62, 0.58, 0.5), smoothstep(0.25, 0.75, light));
	stone = mix(stone, ivory * mix(1.0, 0.07, asleep), has_sculpt * tooth);

	// Light off the water: the thin edges between drifting cells, in patches.
	float t = TIME * 0.035;
	vec2 drift = on * 0.21 + (wide.rg - 0.5) * 0.35;
	float web = texture(cells, drift + vec2(t, t * 0.6)).r;
	float web_b = texture(cells, drift * 1.7 - vec2(t * 0.8, t)).r;
	float thin = smoothstep(0.045, 0.0, web) * 0.8 + smoothstep(0.03, 0.0, web_b) * 0.35;
	float patchy = smoothstep(0.56, 0.74, texture(grain, on * 0.043 + 0.37).r + 0.03 * n.y);
	float low = exp(-max(world.y - water_level, 0.0) * 0.9);
	float caught = thin * clamp(patchy + low * 0.22, 0.0, 1.0) * veins * (1.0 - tooth * has_sculpt);

	float soaked = clamp(0.45 + wet + 0.55 * low + (wide.g - 0.5), 0.0, 1.0);
	float hidden = asleep * has_sculpt * (1.0 - COLOR.g);
	ALBEDO = stone * mix(1.0, 0.62, soaked) * mix(1.0, 0.04, hidden);
	ROUGHNESS = max(mix(0.78, 0.3 - wet * 0.3, soaked) + (fine.r - 0.5) * 0.2, least_rough);
	SPECULAR = 0.55 * (1.0 - hidden);
	NORMAL_MAP = mix(vec3(0.5 + (fine.r - 0.5) * 0.4, 0.5 + (grit.r - 0.5) * 0.35, 1.0), texture(sculpt_normal, UV).rgb, has_sculpt);
	NORMAL_MAP_DEPTH = mix(0.55, 1.15, has_sculpt);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = glint * (caught * 0.34 + edge * mix(0.03, 0.11, has_sculpt) * soaked) * (1.0 - hidden) * lights;
}
