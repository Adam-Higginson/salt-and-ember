// Tess's rich, dark earth (#1154): crumbs and brush strokes from the island's earth, and low sun
// that has come through leaves lying on it in soft, warm pools. The pools are paint, not light, so
// they are gentle: they give the ground its dapple even where the real shadows run together.
shader_type spatial;
render_mode diffuse_lambert_wrap;

uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sunlit : source_color = vec3(0.86, 0.62, 0.44);
uniform float dapple : hint_range(0.0, 1.0) = 0.60;

varying vec3 v_local;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float soft(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	vec3 grain = texture(earth, v_local.xz * 0.56).rgb;
	vec3 crumbs = texture(earth, v_local.zx * 1.9).rgb;
	float worn = mix(1.0, dot(grain, vec3(0.333)) * 5.6, 0.7) * mix(1.0, dot(crumbs, vec3(0.333)) * 5.6, 0.5);
	// The pools lie across the garden, as the low sun throws them.
	vec2 p = v_local.xz * vec2(3.8, 4.8) + 0.9 * vec2(soft(v_local.xz * 1.3), soft(v_local.zx * 1.7));
	// Each layer is turned against the last, so that no squares show.
	float pool = soft(p) * 0.5 + soft(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 1.9 + 7.1) * 0.3
			+ soft(mat2(vec2(0.3, 0.95), vec2(-0.95, 0.3)) * p * 4.3 + 3.7) * 0.2;
	pool = smoothstep(0.50, 0.62, pool);
	vec3 base = COLOR.rgb * worn;
	ALBEDO = mix(base, sunlit * worn * 0.80, pool * dapple * smoothstep(0.03, 0.09, COLOR.r));
	ROUGHNESS = 0.95;
	SPECULAR = 0.10;
}
