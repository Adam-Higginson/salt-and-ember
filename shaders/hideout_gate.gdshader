shader_type spatial;

// The uninterrupted rail and its centre post are baked into the same
// textured mesh as the roof. Open the gangplank in shelter coordinates.
uniform mat4 frame_to_hut;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic;
varying vec3 hut;

void vertex() {
	hut = (frame_to_hut * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (hut.x < -2.3 && hut.z > 1.61 && hut.z < 3.59 && hut.y < 1.1) {
		discard;
	}
	ALBEDO = texture(timber, UV).rgb;
	ROUGHNESS = 1.0;
}
