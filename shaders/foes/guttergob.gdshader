shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Soft wet sheen on the dark back, waxy gold on stretched cheek skin.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform float breath : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;

uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
varying vec3 skin_position;

void vertex() {
	skin_position = VERTEX;
}

void fragment() {
	vec3 pigment = texture(paint, UV).rgb;
	float gold = smoothstep(0.08, 0.35, pigment.r - pigment.g)
			* smoothstep(0.03, 0.16, pigment.g - pigment.b);
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = pigment;
	ROUGHNESS = mix(0.39, 0.26, gold * breath);
	SPECULAR = 0.32;
	EMISSION = 0.12 * grazing * vec3(0.36, 0.63, 0.69)
			+ pigment * gold * breath * 0.52 + flash * vec3(0.85, 0.54, 0.28);
	if (dissolve > 0.0) {
		// A scalloped waterline rolls from the webs up to the brow.
		vec2 folds = sin(skin_position.xz * 28.0 + skin_position.y * 11.0);
		float edge = skin_position.y + 0.046 * folds.x * folds.y - mix(-0.06, 0.9, dissolve);
		if (edge < 0.0) {
			discard;
		}
		EMISSION += vec3(0.34, 0.88, 0.92) * (1.0 - smoothstep(0.0, 0.055, edge));
	}
}
