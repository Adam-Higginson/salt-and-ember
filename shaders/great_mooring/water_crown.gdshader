shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// The ring of water thrown up round something heavy: one sheet, brushed upwards, with a torn
// rim. It leaps, thins from the rim down, and falls back. The mesh is an open cone a metre high.

uniform vec4 colour : source_color = vec4(0.62, 0.82, 0.88, 0.46);
// 0 just begun, 1 spent. Space.crown sets it.
uniform float spent = 0.0;

varying float high;
varying vec2 round_it;

float spot(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

// Smooth blotches. The first number goes round and joins up after [wrap].
float torn(vec2 at, float wrap) {
	vec2 cell = floor(at);
	vec2 f = smoothstep(0.0, 1.0, fract(at));
	float here = mod(cell.x, wrap);
	float next = mod(cell.x + 1.0, wrap);
	return mix(mix(spot(vec2(here, cell.y)), spot(vec2(next, cell.y)), f.x),
			mix(spot(vec2(here, cell.y + 1.0)), spot(vec2(next, cell.y + 1.0)), f.x), f.y);
}

void vertex() {
	high = VERTEX.y + 0.5;
	round_it = VERTEX.xz;
}

void fragment() {
	float turn = atan(round_it.y, round_it.x) / TAU + 0.5;
	// Tall tongues and short ones, with finer ones on their backs.
	float rim = 0.2 + 0.46 * torn(vec2(turn * 19.0, 1.0), 19.0) + 0.34 * torn(vec2(turn * 47.0, 4.0), 47.0);
	rim *= 1.0 - 0.35 * spent;
	float sheet = smoothstep(rim, rim - 0.16, high);
	// Brushed the way it flies, and coming apart along the strokes.
	float stroke = torn(vec2(turn * 58.0, high * 4.5 - spent * 3.0), 58.0) * 0.6
			+ torn(vec2(turn * 23.0, high * 1.6 - spent * 1.6), 23.0) * 0.4;
	float gone = spent * 1.1 + high * 0.5 - 0.02;
	sheet *= smoothstep(gone - 0.1, gone + 0.2, stroke + 0.1);
	ALBEDO = mix(colour.rgb * 0.62, colour.rgb, smoothstep(0.3, 0.75, stroke));
	ALPHA = colour.a * sheet * smoothstep(0.0, 0.06, high) * smoothstep(1.0, 0.7, spent);
}
