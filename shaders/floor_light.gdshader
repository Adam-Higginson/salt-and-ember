shader_type spatial;
render_mode unshaded, shadows_disabled;
// Kitchen light through a gap in the cellar's ceiling boards, broken wherever
// somebody is standing on it (#834). Positions are along the gap, in metres.

uniform vec3 light : source_color = vec3(1.0, 0.62, 0.26);
uniform vec3 feet = vec3(50.0);
uniform float strength = 1.0;
varying float along;

void vertex() {
	along = (MODEL_MATRIX * vec4(VERTEX, 1.0)).x - NODE_POSITION_WORLD.x;
}

float standing(float foot) {
	// Two boots, close enough together to read as one person.
	return smoothstep(0.13, 0.17, abs(along - foot));
}

void fragment() {
	float open = standing(feet.x) * standing(feet.y) * standing(feet.z);
	float grain = 0.8 + 0.2 * sin(along * 7.3) * sin(along * 3.1 + 1.0);
	ALBEDO = light * (0.02 + open * grain * strength * 2.4);
}
