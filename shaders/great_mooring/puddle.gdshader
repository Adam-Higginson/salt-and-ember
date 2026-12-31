shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Water lying on stone where a trickle comes down: no edge a compass could draw, the stone
// dark and wet round it, foam only where the water lands and rings running out from there.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.012, 0.045, 0.062);
uniform vec3 shallow : source_color = vec3(0.05, 0.16, 0.18);
uniform vec3 foam : source_color = vec3(0.62, 0.78, 0.8);
// Half its size in metres, and where the water comes down on it, in metres from the middle.
uniform vec2 half_size = vec2(1.0);
uniform vec2 lands = vec2(0.0);
// How far the splash reaches.
uniform float splash = 0.4;

void fragment() {
	vec2 at = (UV * 2.0 - 1.0) * half_size;
	float ragged = (texture(noise, at * 0.11 + 0.37).r - 0.5) * 0.9
			+ (texture(noise, at * 0.33).r - 0.5) * 0.35;
	float out_here = length(at / half_size) + ragged;
	float wet = smoothstep(0.92, 0.72, out_here);
	float water = smoothstep(0.7, 0.6, out_here);
	float r = length(at - lands);
	float ring = sin(r * 17.0 - TIME * 6.5 + 2.0 * texture(noise, at * 0.4).r)
			* exp(-r * 1.6) * smoothstep(splash * 0.4, splash, r);
	float slow = texture(noise, at * 0.12 + TIME * 0.013).r - 0.5;
	float churn = texture(noise, at * 0.9 + vec2(TIME * 0.11, -TIME * 0.07)).r
			+ 0.4 * (texture(noise, at * 2.1 - TIME * 0.09).r - 0.5);
	float froth = smoothstep(splash * 1.5, splash * 0.2, r + (churn - 0.5) * splash * 1.6);
	vec3 body = mix(shallow, deep, smoothstep(0.62, 0.1, out_here));
	body += shallow * 0.8 * max(ring, 0.0);
	ALBEDO = mix(vec3(0.02, 0.022, 0.03), mix(body, foam, froth * 0.75), water);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(ring * 0.22 + slow * 0.12, 0.0, slow * 0.14, 0.0)).xyz * water);
	ROUGHNESS = mix(0.35, mix(0.1, 0.7, froth), water);
	SPECULAR = 0.5;
	ALPHA = mix(wet * 0.55, 0.94, water);
}
