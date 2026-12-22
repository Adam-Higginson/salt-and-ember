shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// A lamp on the far side of a shut door: what comes in under it across the
// floor, with the shadows of whoever is standing there (scripts/night/night_visitor.gd).
// UV.y runs from the door (0) into the room (1).

uniform vec4 colour : source_color = vec4(1.0, 0.62, 0.28, 1.0);
// 0 dark, 1 the lamp right outside.
uniform float light = 0.0;
// Where the lamp and the two feet are across the doorway, 0 to 1.
uniform float lamp = 0.5;
uniform vec2 feet = vec2(0.42, 0.58);
uniform float standing = 0.0;

float foot(float at, vec2 uv) {
	// A foot's shadow spreads and softens as it leaves the door.
	float across = lamp + (uv.x - lamp) / (1.0 + uv.y * 0.9);
	return 1.0 - smoothstep(0.032, 0.05 + uv.y * 0.03, abs(across - at));
}

void fragment() {
	float away = pow(1.0 - UV.y, 1.9);
	float beside = exp(-pow((UV.x - lamp) * 1.7, 2.0));
	float ends = smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.95, UV.x);
	float shade = max(foot(feet.x, UV), foot(feet.y, UV)) * standing;
	ALBEDO = colour.rgb * light * away * beside * ends * (1.0 - 0.93 * shade);
}
