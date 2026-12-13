shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float offset;
uniform bool indigo;
varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	vec3 dye = COLOR.rgb;
	if (indigo && height > -10.0 && dye.r > 0.38 && dye.g < 0.13) {
		dye = vec3(0.035, 0.26, 0.37);
	}
	float pulse = smoothstep(0.92, 0.996, cos((TIME + offset) * 0.34));
	float fire = pulse * (1.0 - smoothstep(0.2, 8.2, abs(height + 10.1)));
	ALBEDO = dye;
	EMISSION = dye * 0.33 + vec3(1.0, 0.36, 0.055) * fire * 1.8;
}
