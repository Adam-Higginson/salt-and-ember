shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_opaque;

uniform float flash = 0.0;
uniform float elapsed = 0.0;
uniform vec3 mist : source_color = vec3(0.2, 0.27, 0.34);
varying float altitude;
varying float above_sea;

void vertex() {
	altitude = VERTEX.y;
	float free_end = UV.x * UV.x;
	VERTEX.x += free_end * sin(UV.y + elapsed * 1.9 + VERTEX.y * 0.36) * 1.45;
	VERTEX.z += free_end * cos(UV.y + elapsed * 1.2) * 0.75;
	above_sea = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	// Keep depth and coverage solid. As the flash dies, the silhouette
	// returns to the colour of the surrounding murk.
	float low = 1.0 - smoothstep(0.0, 6.0, altitude);
	vec3 shadow = mix(vec3(0.004, 0.009, 0.021), vec3(0.042, 0.078, 0.12), low);
	// Lost in the murk where it meets the water, or its cut edge shows as a line.
	ALBEDO = mix(mist, shadow, flash * smoothstep(0.5, 4.5, above_sea));
}
