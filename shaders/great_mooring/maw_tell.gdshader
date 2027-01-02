shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Where the Maw is about to spit: water welling up through the floor. It churns out from
// the middle, and when it reaches the broken line of foam round the edge, the jet comes.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 body : source_color = vec3(0.10, 0.36, 0.46);
uniform vec3 froth : source_color = vec3(0.55, 0.76, 0.84);
// How much of the ring has filled.
uniform float share : hint_range(0.0, 1.0) = 0.0;
// 1 once it has stopped following them.
uniform float fixed : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// The sheet is a little wider than the ring, so the foam has room to break.
	vec2 at = (UV - 0.5) * 2.0 * 1.15;
	float out_by = length(at);
	float slow = texture(noise, at * 0.22 + vec2(0.0, TIME * 0.05)).r;
	float quick = texture(noise, at * 0.6 - vec2(TIME * 0.22, TIME * 0.13)).r;
	float grain = slow * 0.55 + quick * 0.45;
	float edge = out_by + (grain - 0.5) * 0.34;
	// The line it will reach: always there, brighter as the time runs out.
	float line = smoothstep(0.2, 0.0, abs(edge - 0.88)) * smoothstep(0.34, 0.62, grain + 0.2 * share);
	// The well itself, with a lip of foam pushing outwards.
	float inside = smoothstep(share + 0.04, share - 0.3, edge);
	float lip = smoothstep(0.24, 0.0, abs(edge - share)) * step(0.02, share);
	// Drawn outwards, so it reads as water spreading over the stone.
	float round_it = atan(at.y, at.x) / TAU;
	float drawn = texture(noise, vec2(round_it * 6.0, out_by * 0.5 - TIME * 0.45)).r * 0.6
			+ texture(noise, vec2(round_it * 13.0 + 0.4, out_by * 0.9 - TIME * 0.7)).r * 0.4;
	float churn = smoothstep(0.42, 0.68, mix(quick, drawn, smoothstep(0.08, 0.35, out_by)));
	ALBEDO = mix(body, froth, clamp(max(line, lip) + churn * 0.5, 0.0, 1.0));
	ALPHA = clamp(max(line * mix(0.35, 0.72, share), max(lip * 0.6 * smoothstep(0.35, 0.6, grain + 0.1), inside * mix(0.22, 0.42, churn))), 0.0, 1.0)
			* smoothstep(1.14, 0.92, out_by);
	ALBEDO = mix(ALBEDO, vec3(0.86, 0.97, 1.0), fixed * max(line, 0.35));
	ALPHA = clamp(ALPHA + line * fixed * 0.5, 0.0, 1.0);
}
