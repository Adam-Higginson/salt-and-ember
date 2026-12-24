shader_type spatial;

// Broad strokes of reflected sky and fire keep the metal readable even
// on a moonless deck. Preserve the copper repair and dark vent colours.
uniform vec4 pigment : source_color;
instance uniform vec3 firelight = vec3(1.0, 0.36, 0.05);
// The shine gone from it, 0 to 1, with the warmth.
instance uniform float dulled = 0.0;
varying vec3 point;

void vertex() {
	point = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz),
			length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	vec3 r = reflect(-VIEW, NORMAL);
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	float grain = sin(point.y*430.0 + sin(point.z*297.0) + sin(point.x*350.0));
	float sky = smoothstep(0.22, 0.95, r.y + 0.04*grain);
	float shine = smoothstep(0.87, 1.0, dot(r, normalize(vec3(0.46, 0.65, 0.61))));
	vec3 paint = pigment.rgb * (0.91 + grain*0.06);
	paint = mix(paint, vec3(dot(paint, vec3(0.3, 0.6, 0.1))) * vec3(0.62, 0.64, 0.7), 0.55 * dulled);
	ALBEDO = paint;
	METALLIC = 0.57;
	ROUGHNESS = 0.36 + 0.06*grain;
	SPECULAR = 0.28;
	EMISSION = paint * (vec3(0.13, 0.12, 0.14) + vec3(0.5, 0.65, 1.1) * sky
			+ firelight * (0.24 + 0.5 * rim) + vec3(1.9, 2.2, 2.6)*shine) * (1.0 - 0.72 * dulled);
}
