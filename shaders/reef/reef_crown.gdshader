// One crown of water thrown up by a body going in or out (#1143): a thin wall that bursts up in
// uneven tongues, spreads, and falls back into the sea in tatters. The mesh is only a grid
// (UV.x round the ring, UV.y from foot to lip); the shape is made here.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform float age = 0.0;
uniform float seed = 0.0;
uniform float radius = 0.4;
uniform float tall = 0.9;
uniform vec3 lit : source_color = vec3(0.95, 0.95, 0.98);
uniform vec3 shade : source_color = vec3(0.45, 0.66, 0.76);
uniform vec3 sun_direction = vec3(-0.37, 0.25, -0.9);

varying float v_lip;
varying float v_facing_sun;

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

// Noise that joins up again after [param round] cells across, so the ring has no seam.
float ring_noise(vec2 at, float round) {
	vec2 cell = floor(at);
	vec2 in_it = smoothstep(0.0, 1.0, fract(at));
	float left = mod(cell.x, round);
	float right = mod(cell.x + 1.0, round);
	return mix(mix(hash(vec2(left, cell.y) + seed), hash(vec2(right, cell.y) + seed), in_it.x),
			mix(hash(vec2(left, cell.y + 1.0) + seed), hash(vec2(right, cell.y + 1.0) + seed), in_it.x),
			in_it.y);
}

void vertex() {
	float around = UV.x * TAU;
	float up = UV.y;
	// A few big tongues and many small ones, none the same height.
	float big = ring_noise(vec2(UV.x * 11.0, 3.0), 11.0);
	float small = ring_noise(vec2(UV.x * 27.0, 11.0), 27.0);
	float tongue = 0.42 + 0.34 * big * big + 0.34 * small * small * small;
	// Each comes up and drops back at its own speed.
	float own = clamp(age * (0.92 + 0.4 * ring_noise(vec2(UV.x * 11.0, 23.0), 11.0)), 0.0, 1.0);
	float burst = 1.0 - pow(1.0 - clamp(own / 0.34, 0.0, 1.0), 2.5);
	float fall = smoothstep(0.34, 1.0, own);
	float height = tall * tongue * burst * (1.0 - fall * fall);
	float lean = up * up * (0.5 + 0.9 * age) + 0.22 * (small - 0.5) * up;
	float reach = radius * (0.55 + 0.85 * sqrt(age) + lean * tongue);
	VERTEX = vec3(cos(around) * reach, up * height - 0.03, sin(around) * reach);
	v_lip = up;
	v_facing_sun = dot(vec2(cos(around), sin(around)), normalize(sun_direction.xz + vec2(0.0001)));
}

void fragment() {
	// Water drawn up into streaks, breaking into holes from the top as it ages.
	float streak = ring_noise(vec2(UV.x * 58.0, UV.y * 1.6 - age * 3.0), 58.0);
	float holes = ring_noise(vec2(UV.x * 29.0, UV.y * 4.0 - age * 5.0), 29.0);
	float body = holes * 0.5 + streak * 0.5;
	// Thin threads by the lip, whole by the foot.
	float eaten = UV.y * UV.y * (0.62 + 0.4 * age) + age * age * 0.62 - 0.08;
	float here = smoothstep(eaten - 0.04, eaten + 0.08, body);
	if (here <= 0.01) {
		discard;
	}
	float rim = 1.0 - smoothstep(0.02, 0.12, body - eaten);
	float foot = 1.0 - smoothstep(0.0, 0.22, UV.y);
	float white = clamp(max(rim * 0.9, foot * 0.7) + smoothstep(0.7, 0.95, streak) * 0.5, 0.0, 1.0);
	// The far side of the ring and the near side are not one flat tone.
	float sunny = clamp(0.35 + 0.45 * v_facing_sun + 0.3 * v_lip, 0.0, 1.0);
	vec3 water = mix(shade * 0.8, mix(shade, lit, 0.5), sunny);
	ALBEDO = mix(water, mix(mix(shade, lit, 0.6), lit * 1.1, sunny), white);
	// The foot is ragged where it leaves the sea, never a clean ring.
	float ragged = smoothstep(0.0, 0.05 + 0.3 * ring_noise(vec2(UV.x * 31.0, 41.0), 31.0), UV.y);
	ALPHA = here * ragged * mix(0.30, 0.92, white) * (1.0 - smoothstep(0.82, 1.0, age));
}
