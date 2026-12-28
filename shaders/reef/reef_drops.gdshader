// Water running off your eyes as you come up (#1143): a sheet that pulls apart into beads, each
// bending what's behind it, and gone in a couple of seconds.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D picture : hint_screen_texture, filter_linear, repeat_disable;
uniform float wet = 0.0;

vec2 hash2(vec2 at) {
	return fract(sin(vec2(dot(at, vec2(127.1, 311.7)), dot(at, vec2(269.5, 183.3)))) * 43758.5453);
}

// A bead's slope (xy) and how much of it is here (z).
vec3 beads(vec2 uv, float many, float falls, float keep) {
	uv.y -= falls;
	vec2 cell = floor(uv * many);
	vec2 at = fract(uv * many) - 0.5;
	vec2 own = hash2(cell);
	if (own.x > keep) {
		return vec3(0.0);
	}
	vec2 off = at - (own - 0.5) * 0.45;
	off.y *= 0.72;
	float size = 0.09 + 0.20 * own.y * keep;
	float in_it = 1.0 - smoothstep(size * 0.75, size, length(off));
	return vec3(off / size * in_it, in_it);
}

void fragment() {
	vec2 uv = UV * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float gone = 1.0 - wet;
	float sheet = smoothstep(0.78, 1.0, wet);
	vec2 bend = sheet * vec2(sin(uv.y * 14.0 + uv.x * 5.0 - gone * 30.0), sin(uv.x * 11.0 + gone * 24.0)) * 0.020;
	float keep = wet * 0.55;
	vec3 big = beads(uv, 7.0, gone * 0.30, keep * 0.55);
	vec3 small = beads(uv + 3.7, 17.0, gone * 0.06, keep);
	bend -= (big.xy * 0.045 + small.xy * 0.016) * smoothstep(0.0, 0.35, wet);
	vec3 seen = texture(picture, SCREEN_UV + bend).rgb;
	float edge = max(big.z * smoothstep(0.55, 1.0, length(big.xy)), small.z * smoothstep(0.55, 1.0, length(small.xy)));
	float glint = smoothstep(0.35, 0.8, -big.y - big.x * 0.6) + smoothstep(0.4, 0.9, -small.y - small.x * 0.6) * 0.7;
	seen *= 1.0 - edge * 0.22;
	seen += vec3(0.95, 1.0, 1.0) * (glint * 0.18 + sheet * 0.05);
	COLOR = vec4(seen, 1.0);
}
