// Keep the centre of the fight and the HUD clear.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform bool still = false;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float fog : hint_range(0.0, 1.0) = 0.0;
uniform float drain : hint_range(0.0, 1.0) = 0.0;
uniform vec3 mist : source_color = vec3(0.43, 0.58, 0.68);

void fragment() {
	vec3 scene = texture(screen, SCREEN_UV).rgb;
	vec2 p = UV * 2.0 - 1.0;
	float edge = length(p);
	float clock = still ? 0.0 : TIME;
	float curl = sin(p.y * 14.0 + clock * 0.65 + 2.0 * sin(p.x * 9.0));
	float fold = sin(edge * 34.0 + 2.8 * curl - clock * 0.84);
	float veil = smoothstep(0.80, 1.38, edge + 0.052 * curl + 0.025 * fold);
	float grey = dot(scene, vec3(0.299, 0.587, 0.114));
	scene = mix(scene, vec3(grey), drain * veil * 0.55);
	float weight = max(fog, drain * 0.86) * veil * (0.48 + 0.12 * fold);
	scene = mix(scene, mist, weight);
	scene = mix(scene, vec3(1.0, 0.88, 0.67), flash * veil * 0.32);
	COLOR = vec4(scene, 1.0);
}
