shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, skip_vertex_transform;
// White water thrown up where something stands in the sea. Each card turns about its own foot to
// face you. The water leaps, tears, and falls back, each card in its own time.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D cells : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform float much : hint_range(0.0, 1.0) = 0.0;
// 0 when the lights are out.
uniform float lights : hint_range(0.0, 1.0) = 1.0;
varying float seed;

void vertex() {
	seed = fract(float(INSTANCE_ID) * 0.6180339);
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 to_eye = INV_VIEW_MATRIX[3].xyz - foot;
	vec3 right = normalize(vec3(to_eye.z, 0.0, -to_eye.x));
	vec3 at = foot + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	float high = 1.0 - UV.y;
	float beat = fract(TIME * (0.42 + 0.3 * seed) + seed * 7.0);
	// Up fast, and down again slowly.
	float leap = smoothstep(0.0, 0.2, beat) * (1.0 - smoothstep(0.35, 1.0, beat));
	float across = UV.x * 2.0 - 1.0;
	// Tongues of it, leaning outwards, with an edge of their own.
	float lean = UV.x + across * high * -0.25;
	float tongues = texture(grain, vec2(lean * 0.55 + seed * 3.1, seed + beat * 0.12)).r * 0.7
			+ texture(grain, vec2(lean * 1.7 + seed, high * 0.35 - beat * 0.6)).r * 0.5;
	float top = (0.16 + 0.95 * leap) * (1.0 - across * across) * smoothstep(0.25, 0.85, tongues);
	float body = smoothstep(0.0, 0.16, top - high);
	// Holes in it, more the higher it gets, and flecks thrown clear.
	float lace = texture(cells, vec2(lean * 0.8 + seed, high * 0.6 - beat * 0.9)).r;
	float fine = texture(grain, vec2(lean * 4.2 + seed, high * 1.3 - beat * 1.5)).r;
	float torn = smoothstep(0.1, 0.34, lace * 0.6 + fine * 0.3 - 0.1 + (1.0 - high / max(top, 0.05)) * 0.16);
	float fleck = smoothstep(0.6, 0.72, texture(grain, vec2(UV.x * 5.0 + seed * 2.0, high * 3.6 - beat * 2.2)).r)
			* smoothstep(0.45, 0.0, abs(high - top - 0.08)) * leap * (1.0 - abs(across));
	float foam = clamp(body * torn + fleck * 0.8, 0.0, 1.0);
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float soft = clamp((VERTEX.z - behind.z / behind.w) * 1.1, 0.0, 1.0);
	// White only where it is thickest and newest. The rest is water with the cold light in it.
	float shade = smoothstep(0.38, 0.66, fine * 0.75 + lace * 0.4 + high * 0.1);
	ALBEDO = mix(vec3(0.13, 0.27, 0.33), vec3(0.62, 0.75, 0.8), shade);
	EMISSION = ALBEDO * vec3(0.5, 0.68, 0.74) * 0.14 * lights;
	ROUGHNESS = 0.9;
	ALPHA = foam * much * soft * mix(0.6, 0.95, shade) * smoothstep(1.0, 3.0, -VERTEX.z) 
			// Ragged at the sides and the foot, so that a card's own straight edges never show.
			* smoothstep(1.0, 0.62, abs(across) + (fine - 0.5) * 0.5)
			* smoothstep(0.02, 0.2, high - (tongues - 0.5) * 0.22);
}
