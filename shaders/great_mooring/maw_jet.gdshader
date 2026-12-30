shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// A hard rope of water along a cylinder's length, fraying at its edges. Turned flat it
// is the foam it leaves on the floor.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 body : source_color = vec3(0.12, 0.42, 0.55);
uniform vec3 froth : source_color = vec3(0.82, 0.95, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform bool foam = false;

void fragment() {
	if (foam) {
		vec2 at = (UV - 0.5) * 2.0;
		float out_by = length(at);
		float grain = texture(noise, at * 0.3 + TIME * 0.2).r * 0.6
				+ texture(noise, at * 0.75 - TIME * 0.15).r * 0.4;
		ALBEDO = mix(body, froth, smoothstep(0.35, 0.65, grain));
		ALPHA = strength * smoothstep(1.0, 0.45, out_by + (grain - 0.5) * 0.7);
	} else {
		float grain = texture(noise, vec2(UV.x * 1.5, UV.y * 0.5 - TIME * 3.4)).r * 0.6
				+ texture(noise, vec2(UV.x * 3.0 + 0.3, UV.y * 0.9 - TIME * 4.6)).r * 0.4;
		float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		ALBEDO = mix(body, froth, smoothstep(0.38, 0.62, grain + (1.0 - face) * 0.15));
		ALPHA = strength * smoothstep(0.02, 0.55, face + (grain - 0.5) * 0.5);
	}
}
