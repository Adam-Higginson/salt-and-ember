// The foam where the home stream falls into the sea (StreamMouth,
// scripts/terrain/stream_mouth.gd): it spreads out from under the fall, close
// froth first, then lace, then nothing, and rides the swell.
// UV is where it is from the middle, 1 at the rim.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, specular_disabled, world_vertex_coords;

#include "res://shaders/wave_surface.gdshaderinc"

uniform sampler2D foam : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 colour : source_color = vec4(0.74, 0.80, 0.90, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.8;
uniform float spread_speed = 0.22;
uniform float lift = 0.05;
// How much of the swell it rides: less in sheltered water.
uniform float swell : hint_range(0.0, 1.0) = 1.0;
uniform float own_light : hint_range(0.0, 1.0) = 0.12;

varying vec2 spot;


// Foam sliding outwards: two pictures of it, each stretched from where it was
// a while ago, fading into one another before the stretch can show.
vec2 sliding(vec2 p, float share) {
	vec2 sum = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		float age = fract(TIME * spread_speed + float(i) * 0.5);
		float weight = 1.0 - abs(age * 2.0 - 1.0);
		vec2 from = p * (1.0 - age * 0.55) + float(i) * 0.37;
		sum += texture(foam, from * share).rg * weight;
	}
	return sum;
}


void vertex() {
	vec4 here = surface(still_point(VERTEX.xz));
	VERTEX.y = mix(sea_level, here.y, swell) + lift;
	spot = VERTEX.xz - NODE_POSITION_WORLD.xz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}


void fragment() {
	float far = length(UV);
	vec2 seen = sliding(spot, 0.42);
	float lace = seen.r;
	float froth = seen.g;
	// Rings run out from the fall as it beats on the water.
	// Its reach is ragged, and it opens into lace soon after it lands.
	vec2 cloud = texture(foam, spot * 0.09 + vec2(TIME * 0.012, 0.0)).bg;
	far += (cloud.x - 0.5) * 0.55;
	float ring = 0.5 + 0.5 * sin(far * 21.0 - TIME * 3.2 + froth * 2.5);
	float fresh = clamp(1.0 - far * 1.15 + 0.14 * ring, 0.0, 1.0);
	float solid = smoothstep(0.75, 1.15, fresh * 0.95 + froth * 0.42);
	float net = smoothstep(0.42, 0.95, lace * 0.62 + froth * 0.22 + fresh * 0.50) * smoothstep(0.0, 0.45, fresh);
	ALPHA = max(solid, net * 0.8) * opacity * smoothstep(1.0, 0.75, length(UV));
	ALBEDO = colour.rgb * (0.78 + 0.28 * froth);
	EMISSION = ALBEDO * own_light;
	ROUGHNESS = 1.0;
}


void light() {
	DIFFUSE_LIGHT += (clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * 0.6 + 0.35) * ATTENUATION * LIGHT_COLOR / PI;
}
