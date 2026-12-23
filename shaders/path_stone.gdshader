// The paths' stones (#306): steps, stepping stones and pebbles built by
// StoneMesh. The island's rock texture projected from three sides in world
// space (so no UVs, and no stretching on any face), with its normal map, worn
// lighter and smoother on the tops where feet go, darker and damper down the
// sides into the ground. Each instance's colour (from the MultiMesh) varies
// its tone.
shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Metres per repeat of the rock texture.
uniform float tile = 1.6;
// The worn tops (#95848A on screen in the reference) and the shaded sides.
uniform vec3 top_color : source_color = vec3(0.66, 0.6, 0.6);
uniform vec3 side_color : source_color = vec3(0.56, 0.51, 0.53);
uniform vec3 foot_color : source_color = vec3(0.34, 0.3, 0.29);
// How much the texture's own tone shows through the painted colours.
uniform float texture_amount : hint_range(0.0, 1.0) = 0.65;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
// Moss in the gaps and on the north sides.
uniform vec3 moss_color : source_color = vec3(0.36, 0.4, 0.22);
uniform float moss_amount : hint_range(0.0, 1.0) = 0.35;
uniform bool sea_spray = false;
// In the rain (the wetness global the Weather sets) the stone darkens and
// shines, the tops most (#747).
global uniform float wetness;
uniform float wet_dark : hint_range(0.0, 1.0) = 0.55;
uniform float wet_roughness : hint_range(0.0, 1.0) = 0.25;
uniform bool quay_paving = false;
// Set for stones scaled differently each way, so their light falls right.
uniform bool squared_stones = false;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 stone_tint;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (quay_paving || sea_spray || squared_stones) {
		// The flattened stones are scaled independently on all three axes.
		world_normal = normalize(transpose(inverse(mat3(MODEL_MATRIX))) * NORMAL);
	}
	stone_tint = INSTANCE_CUSTOM.rgb;
}

vec3 blend_weights(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z);
}

void fragment() {
	if (quay_paving || sea_spray || squared_stones) {
		NORMAL = normalize(mat3(VIEW_MATRIX) * world_normal);
	}
	vec3 w = blend_weights(world_normal);
	vec2 uv_x = world_pos.zy / tile;
	vec2 uv_y = world_pos.xz / tile;
	vec2 uv_z = world_pos.xy / tile;
	vec3 tex = texture(rock_albedo, uv_x).rgb * w.x + texture(rock_albedo, uv_y).rgb * w.y
			+ texture(rock_albedo, uv_z).rgb * w.z;
	float tone = dot(tex, vec3(0.333)) * 2.0;
	// Top or side, then darker towards the foot (the mesh's vertex colour).
	float up = smoothstep(0.55, 0.9, world_normal.y);
	float depth = COLOR.r;
	// Wall blocks have exposed faces. Only the bevel meets the mortar.
	if (sea_spray) {
		depth = mix(0.76, 1.0, smoothstep(0.6, 0.95, depth));
	}
	vec3 base = mix(side_color, top_color, up);
	base = mix(foot_color, base, smoothstep(0.3, 0.95, depth));
	base *= mix(vec3(1.0), vec3(tone), texture_amount);
	// Each stone a little different.
	if (dot(stone_tint, stone_tint) > 0.0) {
		base *= stone_tint;
	}
	float moss = (1.0 - smoothstep(0.4, 0.75, depth)) * moss_amount * smoothstep(0.35, 0.6, tone * 0.5);
	base = mix(base, moss_color, moss);
	if (sea_spray) {
		// Rain leaves pale runs under the coping. Salt and yellow lichen
		// collect in patches, with a darker band where waves reach.
		vec2 shore = vec2(world_pos.x + world_pos.z, world_pos.y);
		float drip = texture(rock_albedo, shore * vec2(1.8, 0.21)).g;
		float grain = texture(rock_albedo, world_pos.xz * 0.53 + shore * 0.35).r;
		float crust = smoothstep(0.39, 0.58, grain + tone * 0.22);
		float streak = smoothstep(0.24, 0.52, drip) * (1.0 - up);
		base = mix(base, vec3(0.52, 0.48, 0.38), streak * 0.34);
		base = mix(base, vec3(0.4, 0.32, 0.095), crust * (0.3 + 0.34 * up));
		base *= mix(vec3(0.35, 0.51, 0.46), vec3(1.0),
				smoothstep(0.05, 0.58, world_pos.y - grain * 0.55));
	}
	if (quay_paving || sea_spray) {
		// Broad patches of damp run across joints. Keep the dry ridges
		// where the low sun catches them, and mute the surrounding stone.
		vec2 patch_uv = world_pos.xz * 0.13 + world_pos.y * vec2(0.02, 0.17);
		float patch_tone = texture(rock_albedo, patch_uv).g;
		float dry = smoothstep(0.21, 0.46, patch_tone * 0.8 + tone * 0.12);
		vec3 slate = mix(vec3(0.32, 0.39, 0.46), vec3(0.81, 0.82, 0.85), dry);
		base *= slate;
		if (sea_spray) {
			float wash = 1.0 - smoothstep(0.08, 1.22, world_pos.y - patch_tone);
			base *= mix(vec3(1.0), vec3(0.43, 0.6, 0.56), wash);
		}
	}

	float wet = clamp(wetness, 0.0, 1.0);
	base *= mix(1.0, wet_dark, wet * mix(0.7, 1.0, up));
	ALBEDO = base;
	// Worn smooth on top, rough on the sides; wet, glossy all over.
	ROUGHNESS = mix(mix(0.95, 0.7, up), mix(0.5, wet_roughness, up), wet);
	// The normal map, from whichever side faces most.
	vec3 nm = texture(rock_normal, uv_y).rgb * w.y + texture(rock_normal, uv_x).rgb * w.x
			+ texture(rock_normal, uv_z).rgb * w.z;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_strength;
	// The crevices round its foot catch no sky.
	AO = smoothstep(0.1, 0.8, depth);
	AO_LIGHT_AFFECT = 0.1;
}
