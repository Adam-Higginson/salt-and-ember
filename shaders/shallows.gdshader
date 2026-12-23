// Water you can see into (#873): clear over the sand, deepening to the sea's own dark,
// with a line of foam where it meets the shore.
shader_type spatial;
render_mode cull_back, depth_draw_always, specular_schlick_ggx;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 deep_colour : source_color = vec3(0.03, 0.16, 0.20);
uniform vec3 shallow_colour : source_color = vec3(0.55, 0.86, 0.82);
uniform vec3 sky_colour : source_color = vec3(0.60, 0.72, 0.78);
// How far you can see into it, in metres.
uniform float clear_metres = 4.0;

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float behind(vec2 uv, mat4 unproject) {
	vec4 seen = unproject * vec4(uv * 2.0 - 1.0, texture(depths, uv).r, 1.0);
	return -seen.z / seen.w;
}

void fragment() {
	vec2 slope = vec2(sin(place.x * 2.3 + TIME * 0.9) + sin(place.y * 3.1 - TIME * 0.7 + place.x),
			cos(place.y * 2.7 + TIME * 0.8) + cos(place.x * 1.9 - TIME * 0.6 + place.y)) * 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(slope.x * 0.06, 1.0, slope.y * 0.06)), 0.0)).xyz);
	float here = -VERTEX.z;
	vec2 bent = SCREEN_UV + slope * 0.004 / max(here * 0.15, 0.4);
	float water = behind(bent, INV_PROJECTION_MATRIX) - here;
	if (water < 0.0) {
		// Something in front of the water: don't smear it into it.
		bent = SCREEN_UV;
		water = max(behind(bent, INV_PROJECTION_MATRIX) - here, 0.0);
	}
	vec3 under = texture(screen, bent).rgb;
	float thick = 1.0 - exp(-water / clear_metres);
	vec3 seen = mix(under * mix(vec3(1.0), shallow_colour, clamp(water * 1.4, 0.0, 1.0)), deep_colour, thick);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	seen = mix(seen, sky_colour, pow(1.0 - facing, 5.0) * 0.5);
	float lap = 0.10 + 0.05 * sin(TIME * 1.1 + place.x * 0.8);
	float foam = (1.0 - smoothstep(lap * 0.4, lap, water)) * 0.7;
	ALBEDO = vec3(0.0);
	EMISSION = mix(seen, vec3(0.88, 0.94, 0.94), foam);
	ROUGHNESS = 0.08;
	SPECULAR = 0.5;
}
