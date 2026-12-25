// The torn wall of black water a blow of the Hollow's throws up. The mesh is a flat grid (UV: how
// far round, how far up); this stands it round the blow, flings it out and tears it to fingers.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform float age = 9.0;
uniform float radius = 0.8;
uniform float height = 1.5;
uniform float arc = 6.2832;
uniform float stretch = 1.0;
uniform float trail = 0.0;
uniform vec3 body : source_color = vec3(0.05, 0.065, 0.1);
uniform vec3 lip : source_color = vec3(0.62, 0.75, 0.88);

varying float through;
varying float tall;

const float LIFE = 0.6;

void vertex() {
	float turn = (UV.x - 0.5) * arc;
	// Whole tongues of water, some twice as tall as their neighbours.
	float tongue = 0.5 + 0.28 * sin(turn * 5.0 + 1.0) + 0.22 * sin(turn * 11.0 + 4.0)
			+ 0.14 * sin(turn * 23.0);
	tall = 0.45 + 0.6 * clamp(tongue, 0.0, 1.1);
	through = clamp((age - UV.x * trail) / LIFE, 0.0, 1.0);
	float q = through * 2.0;
	float up = height * tall * max(q * (2.0 - q), 0.0) * step(0.001, through);
	float out_far = radius * (0.75 + 0.35 * sqrt(through))
			+ pow(UV.y, 1.5) * height * tall * (0.12 + 0.95 * through);
	vec3 way = vec3(sin(turn), 0.0, -cos(turn) * stretch);
	VERTEX = way * out_far + vec3(0.0, up * UV.y, 0.0);
	// An open end thins away.
	float ends = arc > 6.0 ? 1.0 : smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	VERTEX.y *= ends;
}

void fragment() {
	float round_ = UV.x * max(1.0, floor(arc * radius * 0.7 + 1.0));
	float grain = texture(field, vec2(round_ * 0.55, UV.y * 0.16 - age * 0.12)).r;
	grain = mix(grain, texture(field, vec2(round_ * 1.7, UV.y * 0.5 - age * 0.3) + 0.4).r, 0.4);
	// Holes open in it from the top down as it goes.
	float hold = grain - mix(0.24, 0.62, clamp(UV.y * 0.55 + through * 0.75, 0.0, 1.0));
	float there = smoothstep(0.0, 0.035, hold) * smoothstep(1.0, 0.7, through) * step(0.001, through);
	float edge = smoothstep(0.1, 0.02, hold);
	ALBEDO = mix(body, lip, clamp(edge * 0.75 + UV.y * UV.y * 0.25, 0.0, 1.0) * 0.8);
	ALPHA = there * mix(0.62, 0.95, edge);
}
