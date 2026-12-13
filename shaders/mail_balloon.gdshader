shader_type spatial;
// No fog: it took half their colour. The painted filter's far haze sinks them
// into the air instead (#542).
render_mode cull_disabled, specular_disabled, fog_disabled;

// The mail balloon's cloth in weathered ochre, cream and burgundy (brief
// section 18), recoloured from the model's own vertex colours. It takes the
// evening's light and fog like everything else out at sea: only the burner
// shines by itself.
uniform float offset;
// Which of the two the big gores are: burgundy with ochre, or ochre with
// burgundy, so the two balloons aren't twins.
uniform bool ochre_led;
varying float height;

const vec3 BURGUNDY = vec3(0.17, 0.028, 0.042);
const vec3 OCHRE = vec3(0.46, 0.215, 0.038);
const vec3 CREAM = vec3(0.74, 0.58, 0.34);

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	vec3 dye = COLOR.rgb;
	// Above the burner only: the cane basket and the ropes keep their colours.
	if (height > -10.0) {
		if (dye.r > 0.38 && dye.g < 0.1) {
			// Scarlet gores.
			dye = ochre_led ? OCHRE : BURGUNDY;
		} else if (dye.b > dye.r) {
			// Blue gores and bands.
			dye = ochre_led ? BURGUNDY : OCHRE;
		} else if (dye.g > 0.6) {
			// Linen.
			dye = CREAM;
		} else if (dye.r > 0.8 && dye.g > 0.3) {
			// Gold bands.
			dye = OCHRE * 0.8;
		}
	}
	float pulse = smoothstep(0.92, 0.996, cos((TIME + offset) * 0.34));
	float fire = pulse * (1.0 - smoothstep(0.2, 8.2, abs(height + 10.1)));
	ALBEDO = dye;
	EMISSION = vec3(1.0, 0.36, 0.055) * fire * 0.7 + ALBEDO * 0.1;
}
