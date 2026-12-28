shader_type spatial;
render_mode cull_disabled;

// The outer flap is cut from the twins' old sail. The other two pieces use
// the same weave and a tighter hem. Stitch widths are in cloth space.
uniform sampler2D canvas : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crest : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int panel = 0;
global uniform float wind_strength;
global uniform float wind_gust;

void vertex() {
	float phase = TIME * 2.7 - UV.x * 8.0;
	float air = 0.32 + wind_strength * (0.65 + wind_gust * 0.4);
	if (panel == 2) {
		VERTEX.z += UV.x * air * (sin(phase) * 0.12 + cos(phase * 2.4 + UV.y) * 0.035);
		VERTEX.y += UV.x * air * 0.045 * sin(phase + 0.7);
	} else if (panel == 1) {
		VERTEX.z += UV.y * air * 0.035 * sin(phase);
	}
}

float thread(float d, float w) {
	float aa = max(0.0001, fwidth(d));
	return 1.0 - smoothstep(w - aa, w + aa, abs(d));
}

void fragment() {
	vec2 extent = panel == 0 ? vec2(2.1, 2.6) : vec2(2.1, 0.77);
	vec2 p = UV * extent;
	// Reuse the ship's packed cloth paint at over 4K texels across the canopy.
	float grain = 0.27 + 1.18 * texture(canvas, p * 2.0).r;
	vec3 tint = panel == 2 ? vec3(0.58, 0.049, 0.025) : vec3(0.025, 0.173, 0.17);
	vec3 flax = vec3(0.95, 0.71, 0.4);
	if (panel == 1) {
		vec2 patch = vec2(p.x - 0.54, p.y - 0.475);
		float rim = max(abs(patch.x + 0.31 * patch.y) - 0.26, abs(patch.y) - 0.104);
		tint = mix(tint, vec3(0.54, 0.26, 0.105), 1.0 - smoothstep(-0.004, 0.004, rim));
		tint = mix(tint, flax, thread(rim, 0.021) * step(0.6, fract(dot(p, vec2(15.0, 18.0)))));
		vec2 uv = (p - vec2(1.50, 0.37)) / vec2(1.16, 0.77) + 0.5;
		vec4 print_ink = texture(crest, clamp(uv, 0.0, 1.0));
		tint = mix(tint, flax, smoothstep(0.32, 0.54, print_ink.r) * print_ink.a);
		tint = mix(tint, flax * 0.78, smoothstep(2.39, 2.41, p.x + p.y));
	}
	vec2 edges = min(UV, vec2(1.0) - UV) * extent;
	float hem = min(edges.x, edges.y);
	tint *= 0.69 + 0.31 * smoothstep(0.032, 0.041, hem);
	tint = mix(tint, flax, 0.86 * thread(hem - 0.026, 0.005)
			* step(0.35, fract(18.0 * (p.x + p.y))));
	float seam = abs(fract(p.x * 1.5) - 0.5);
	tint *= 1.0 - 0.34 * thread(seam, 0.008);
	ALBEDO = tint * grain;
	ROUGHNESS = 0.92;
	BACKLIGHT = ALBEDO * 0.53;
}
