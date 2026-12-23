shader_type spatial;
// A brushed ring of light on the ground (#873): where a throw will land, or how
// far a smell has drifted. Lay it on a flat square mesh.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0, 0.45, 0.08, 1.0);
// All in metres, but strength.
uniform float half_size = 1.0;
uniform float radius = 0.6;
uniform float width = 0.1;
// How far it trails off inwards, like smoke behind a front.
uniform float trail = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// How broken the brush stroke is.
uniform float ragged : hint_range(0.0, 1.0) = 0.4;
// How dark an inked edge it has, to show on pale sand.
uniform float ink : hint_range(0.0, 1.0) = 0.0;
// An ember in the middle.
uniform bool ember = false;
// Lies on whatever ground is under it instead of flat, and stops where that's lower than
// dry_above, so it never crosses water.
uniform bool drape = false;
uniform float dry_above = -10000.0;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = fract(p);
	part = part * part * (3.0 - 2.0 * part);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void fragment() {
	vec2 at = (UV * 2.0 - 1.0) * half_size;
	float dry = 1.0;
	if (drape) {
		vec4 view = INV_PROJECTION_MATRIX
				* vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_texture, SCREEN_UV, 0.0).r, 1.0);
		vec3 ground = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
		at = ground.xz - NODE_POSITION_WORLD.xz;
		// Not up walls and heads, but well below, for food held or hung over the ground.
		float over = ground.y - NODE_POSITION_WORLD.y;
		dry = smoothstep(dry_above, dry_above + 0.06, ground.y)
				* (1.0 - smoothstep(0.7, 1.0, over)) * smoothstep(-3.0, -2.4, over);
	}
	float out_from = length(at);
	vec2 way = at / max(out_from, 0.001);
	float brush = noise(way * 3.0 + 7.0) * 0.6 + noise(way * 11.0 + 3.0) * 0.4;
	float thick = width * mix(1.0, 0.25 + 1.4 * brush, ragged);
	float off = out_from - radius - (brush - 0.5) * width * ragged;
	float edge = max(fwidth(out_from), width * 0.15);
	float line = 1.0 - smoothstep(thick * 0.5 - edge * 0.5, thick * 0.5 + edge, abs(off));
	line *= mix(1.0, smoothstep(0.18, 0.42, brush), ragged);
	float smoke = 0.0;
	if (trail > 0.0 && off < 0.0) {
		float wisps = noise(at * 0.9 + way * radius * 0.4) * 0.65 + noise(at * 2.3) * 0.35;
		smoke = (1.0 - smoothstep(0.0, trail, -off)) * smoothstep(0.35, 0.8, wisps) * 0.55;
	}
	float heart = ember ? 1.0 - smoothstep(0.1, 0.17, out_from) : 0.0;
	float edging = (1.0 - smoothstep(thick * 0.5 + width * 0.12, thick * 0.5 + width * 0.45, abs(off))) * ink;
	edging = max(edging, ember ? (1.0 - smoothstep(0.17, 0.23, out_from)) * ink : 0.0);
	float core = max(1.0 - smoothstep(0.0, thick * 0.4, abs(off)), 0.0) * line;
	float shown = max(max(line, smoke), heart);
	vec3 light = mix(tint.rgb, vec3(1.0, 0.85, 0.5), max(core * 0.35, heart * 0.6));
	ALBEDO = mix(vec3(0.05, 0.012, 0.01), light, clamp(shown / max(max(shown, edging), 0.001), 0.0, 1.0));
	ALPHA = clamp(max(shown, edging) * strength, 0.0, 1.0) * tint.a * dry;
}
