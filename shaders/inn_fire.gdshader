// The fire in the Needle & Net (#1154), walked through rather than painted on cards: a box with
// flames standing in it, so they wrap the logs, part round the kettle and look right from
// anywhere in the room. Each tongue has its own height, wavering; noise climbing through them
// bends them and frays their tips.
shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_premul_alpha,
		fog_disabled, shadows_disabled;

uniform vec3 half_extents = vec3(0.3, 0.575, 0.44);
uniform float burning : hint_range(0.0, 1.0) = 1.0;
uniform float speed = 1.0;
uniform vec4 core : source_color = vec4(1.0, 0.86, 0.46, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.47, 0.07, 1.0);
uniform vec4 edge : source_color = vec4(0.94, 0.2, 0.02, 1.0);
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 v_local;
varying vec3 v_camera;

const int STEPS = 26;
const int TONGUES = 8;
const float TALLER = 1.22;
const float BROADER = 1.12;
// Where each stands (back to front, along the grate), how tall and how thick, in metres.
const vec4 STANDING[TONGUES] = vec4[](
		vec4(-0.09, 0.02, 0.66, 0.122), vec4(0.01, -0.165, 0.80, 0.106),
		vec4(-0.03, 0.17, 0.76, 0.104), vec4(0.08, 0.05, 0.42, 0.062),
		vec4(-0.08, -0.29, 0.50, 0.076), vec4(-0.05, 0.30, 0.54, 0.076),
		vec4(0.12, -0.12, 0.26, 0.034), vec4(0.11, 0.24, 0.28, 0.036));

float hash(vec3 p) {
	uvec3 v = uvec3(ivec3(p) + 32768) * 1664525u + 1013904223u;
	v.x += v.y * v.z;
	v.y += v.z * v.x;
	v.z += v.x * v.y;
	v ^= v >> 16u;
	v.x += v.y * v.z;
	return float(v.x & 65535u) / 65535.0;
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
				mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
				mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	v_local = VERTEX;
	v_camera = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 way = v_local - v_camera;
	float far_t = length(way);
	way /= max(far_t, 1e-4);
	vec3 inv = 1.0 / (way + vec3(sign(way.x + 1e-5), sign(way.y + 1e-5), sign(way.z + 1e-5)) * 1e-5);
	vec3 a = (-half_extents - v_camera) * inv;
	vec3 b = (half_extents - v_camera) * inv;
	float near_t = max(max(max(min(a.x, b.x), min(a.y, b.y)), min(a.z, b.z)), 0.0);
	vec4 seen = INV_PROJECTION_MATRIX
			* vec4(vec3(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).x), 1.0);
	vec3 solid = (INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz;
	far_t = min(far_t, distance(CAMERA_POSITION_WORLD, solid));
	if (far_t <= near_t) {
		discard;
	}
	float t = TIME * speed;
	float stride = (far_t - near_t) / float(STEPS);
	float start = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 fire = vec3(0.0);
	float cover = 0.0;
	float heights[TONGUES];
	for (int i = 0; i < TONGUES; i++) {
		float beat = noise(vec3(float(i) * 7.3, t * 3.1, 3.0));
		heights[i] = TALLER * STANDING[i].z * (0.86 + 0.34 * beat) * mix(0.55, 1.0, burning);
	}
	for (int s = 0; s < STEPS; s++) {
		vec3 p = v_camera + way * (near_t + (float(s) + start) * stride);
		float y = p.y + half_extents.y;
		// The draught climbs, slower where it is wide, and carries the flame's edge with it.
		vec3 flow = vec3(p.x * 7.0, y * 4.6 - t * 4.2, p.z * 7.0);
		float n = noise(flow);
		float m = noise(flow * 2.1 + vec3(5.2, -t * 1.6, 1.7));
		vec2 bent = p.xz;
		bent += (vec2(noise(flow * 0.55 + 11.0), noise(flow * 0.55 + 47.0)) - 0.5) * 0.44 * y;
		float inside = -1.0;
		for (int i = 0; i < TONGUES; i++) {
			float up = y / heights[i];
			if (up >= 1.0) {
				continue;
			}
			float wide = BROADER * STANDING[i].w * (1.0 - pow(up, 1.7)) * (0.72 + 0.9 * up * (1.0 - up) * 2.0);
			// A waist climbs each tongue and pinches it, without letting go of what is above.
			float waist = noise(vec3(float(i) * 3.7, y * 9.5 - t * 8.0, t * 0.6));
			wide -= smoothstep(0.34, 0.78, up) * smoothstep(0.46, 0.72, waist) * STANDING[i].w * 0.5;
			wide *= 1.0 - 0.3 * smoothstep(0.6, 0.95, up);
			inside = max(inside, wide - distance(bent, STANDING[i].xy));
		}
		// Torn: more of it goes the higher it gets.
		inside -= (0.62 * n + 0.38 * m - 0.36) * (0.045 + 0.24 * y);
		float here = smoothstep(0.0, 0.016, inside);
		if (here <= 0.0) {
			continue;
		}
		float heat = clamp(inside / 0.076, 0.0, 1.0) * (1.0 - smoothstep(0.42, 1.0, y))
				+ 0.1 * (m - 0.5);
		vec3 colour = mix(edge.rgb * 1.2, body.rgb * 1.35, smoothstep(0.05, 0.42, heat));
		colour = mix(colour, core.rgb * 1.6, smoothstep(0.46, 0.82, heat));
		float some = 1.0 - exp(-here * stride * mix(15.0, 34.0, clamp(heat, 0.0, 1.0))
				* (1.0 - smoothstep(0.42, 0.9, y))
				* (1.0 - 0.6 * smoothstep(0.03, 0.11, p.x)));
		// Torn-off tips burn out before they part: a red scrap on its own reads as a petal.
		some *= smoothstep(0.0, mix(0.012, 0.055, smoothstep(0.38, 0.75, y)), inside);
		fire += (1.0 - cover) * some * colour;
		cover += (1.0 - cover) * some;
	}
	float side = min(half_extents.y - abs(v_local.y), 1.0);
	ALBEDO = fire * mix(0.75, 1.0, burning) * step(-1.0, side);
	ALPHA = cover * 0.88;
}
