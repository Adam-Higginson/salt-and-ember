// The reef's fish (see ReefSchool). Colour is in the vertex colours; their alpha says how much
// of the tail's wag reaches each point. Opaque, so the water's lens colours it like the rocks.
// INSTANCE_CUSTOM: tail phase, speed in metres a second, how hard it's turning, silver flash.
shader_type spatial;
render_mode cull_disabled;

// The fish's length, and how far the tail swings as a part of it.
uniform float body_length = 0.25;
uniform float wag = 0.09;
// Waves along the body at once: under one for a fish, two or three for an eel.
uniform float waves = 0.8;
// Beats a second: standing still, and more for every metre a second.
uniform float beat_rest = 1.2;
uniform float beat_speed = 2.2;
// The size each instance is drawn at.
uniform float model_scale = 1.0;
// A little light of their own on the pale parts (the lantern fish's stripe).
uniform float glow = 0.0;
// The colour that light is, on top of the fish's own.
uniform vec3 glow_colour : source_color = vec3(1.0);
// How much of it the whole body gives, from every side, and more from further off, where the
// water takes the warmth out of it first.
uniform float glow_body = 0.0;
// How bright the silver flash is. It is the daylight on them, so there is less of it at night.
uniform float flash_light = 1.0;
// Seconds since each slice of the shoal was last moved by the game: they coast on until then.
uniform float ages[24];
uniform int slices = 1;

varying float flash;

void vertex() {
	float age = ages[INSTANCE_ID % max(slices, 1)];
	float phase = INSTANCE_CUSTOM.x
			+ age * 6.28318 * (beat_rest + beat_speed * INSTANCE_CUSTOM.y / max(body_length * 4.0, 0.4));
	float along = VERTEX.z / body_length + 0.5;
	float reach = COLOR.a;
	float swing = sin(phase - along * waves * 6.28318) * wag * body_length * reach * reach;
	swing += INSTANCE_CUSTOM.z * reach * reach * body_length * 0.22;
	float slope = cos(phase - along * waves * 6.28318) * wag * waves * 6.28318 * reach;
	VERTEX.x += swing;
	NORMAL = normalize(vec3(NORMAL.x, NORMAL.y, NORMAL.z + NORMAL.x * slope));
	VERTEX.z -= INSTANCE_CUSTOM.y * age / model_scale;
	flash = INSTANCE_CUSTOM.w;
}

void fragment() {
	// One that shines all over has its colour in the scales too, or the moon bleaches that side.
	float gilt = clamp(glow_body * 2.0, 0.0, 1.0);
	vec3 tint = mix(vec3(1.0), glow_colour * 0.45, gilt);
	ALBEDO = COLOR.rgb * tint;
	ROUGHNESS = 0.38;
	SPECULAR = 0.55 * (1.0 - 0.8 * gilt);
	float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	// The flank catching the light as they bank.
	float side = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	vec3 shine = vec3(0.75, 0.88, 0.92) * flash * side * side * smoothstep(0.12, 0.55, luma) * 0.55 * flash_light * tint;
	EMISSION = COLOR.rgb * glow_colour * glow * smoothstep(0.3, 0.65, luma) + shine;
	vec3 carries = mix(vec3(0.7), vec3(3.0, 1.6, 0.8), smoothstep(2.0, 14.0, length(VERTEX)));
	EMISSION += glow_colour * glow_body * carries;
	EMISSION += vec3(1.0, 0.46, 0.10) * glow * flash * 0.95 * flash_light;
}

void light() {
	// Soft light that wraps a little way round, so their undersides never go black.
	float wrapped = clamp((dot(NORMAL, LIGHT) + 0.45) / 1.45, 0.0, 1.0);
	DIFFUSE_LIGHT += wrapped * ATTENUATION * LIGHT_COLOR / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	float glint = pow(clamp(dot(NORMAL, half_way), 0.0, 1.0), 40.0);
	SPECULAR_LIGHT += glint * ATTENUATION * LIGHT_COLOR * 0.12;
}
