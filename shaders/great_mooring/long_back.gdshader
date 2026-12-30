shader_type spatial;
// The long back that goes by at the foot of the black stair. A slow wave runs down it, and
// the tail feels it last.

uniform vec3 hide : source_color = vec3(0.03, 0.035, 0.055);

void vertex() {
	float wave = sin(VERTEX.x * 1.15 + TIME * 5.0);
	VERTEX.y += wave * 0.10;
	VERTEX.z += sin(VERTEX.x * 0.8 + TIME * 3.6) * 0.08;
}

void fragment() {
	ALBEDO = hide;
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
}
