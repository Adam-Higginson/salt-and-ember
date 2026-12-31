shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// A hard rope of water along a cylinder's length, fraying at its edges. Turned flat it
// is the foam it leaves on the floor.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 body : source_color = vec3(0.12, 0.42, 0.55);
uniform vec3 froth : source_color = vec3(0.5, 0.68, 0.75);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform bool foam = false;

void fragment() {
	if (foam) {
		vec2 at = (UV - 0.5) * 2.0;
		float out_by = length(at);
		// Drawn outwards from where it hit, so it is water running away and not a spotted disc.
		float round_it = atan(at.y, at.x) / TAU;
		float flung = out_by * 0.45 - TIME * 0.7;
		float grain = texture(noise, vec2(round_it * 3.0, flung)).r * 0.55
				+ texture(noise, vec2(round_it * 7.0 + 0.3, flung * 1.7)).r * 0.45;
		grain = mix(texture(noise, at * 0.5 + TIME * 0.2).r, grain, smoothstep(0.1, 0.4, out_by));
		ALBEDO = mix(body, froth, smoothstep(0.38, 0.7, grain));
		ALPHA = 0.6 * strength * smoothstep(1.0, 0.35, out_by + (grain - 0.5) * 0.9)
				* mix(0.45, 1.0, smoothstep(0.36, 0.6, grain));
	} else {
		float grain = texture(noise, vec2(UV.x * 1.5, UV.y * 0.5 - TIME * 3.4)).r * 0.6
				+ texture(noise, vec2(UV.x * 3.0 + 0.3, UV.y * 0.9 - TIME * 4.6)).r * 0.4;
		float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		ALBEDO = mix(body, froth, smoothstep(0.38, 0.62, grain + (1.0 - face) * 0.15));
		// Torn at the edges, and gone to spray at the lips and on the floor.
		float torn = smoothstep(0.1, 0.8, face + (grain - 0.5) * 1.3);
		ALPHA = 0.85 * strength * torn * smoothstep(0.0, 0.1, UV.y) * smoothstep(1.0, 0.84, UV.y);
		// Thin where it goes by the lens, or it is hard stripes over half the view.
		ALPHA *= smoothstep(0.7, 2.8, length(VERTEX));
	}
}
