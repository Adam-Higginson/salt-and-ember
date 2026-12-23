shader_type spatial;
// One modelled bee (BeeLine, #792). Close to she is a furry bee with beating
// wings and, on the way home, pollen on her legs. From across the field she is
// drawn larger than life and catches the last of the light, so you can still
// follow the line in the dusk.
render_mode cull_disabled, shadows_disabled;

uniform vec3 pollen : source_color = vec3(0.93, 0.86, 0.62);
/** How brightly she catches the light from across the field, in the dusk. */
uniform float glow : hint_range(0.0, 4.0) = 1.1;
/** The light she stands in: a crowd of them glows amber, not white. */
uniform vec3 glow_tint : source_color = vec3(1.0);
uniform float glow_from = 5.0;
uniform float glow_full = 14.0;
/** Beyond this many metres she is drawn larger than life, up to this much. */
uniform float grow_from = 5.0;
uniform float grow_most = 3.0;
/** Where her wings are hinged, and how far they beat, in bee lengths. */
uniform vec2 hinge = vec2(0.07, 0.20);
uniform float beat_height : hint_range(0.0, 1.5) = 0.75;

varying float far;
varying float wing;
varying float dab;

void vertex() {
	wing = step(0.75, UV.x);
	dab = step(0.25, UV.x) * (1.0 - wing);
	float side = sign(VERTEX.x);
	float lift = wing * beat_height * sin(TIME * 52.0 + INSTANCE_CUSTOM.w * 40.0);
	vec2 arm = vec2(abs(VERTEX.x) - hinge.x, VERTEX.y - hinge.y);
	arm = mat2(vec2(cos(lift), sin(lift)), vec2(-sin(lift), cos(lift))) * arm;
	VERTEX.xy = mix(VERTEX.xy, vec2(side * (arm.x + hinge.x), arm.y + hinge.y), wing);
	// Only the ones coming home are carrying any.
	VERTEX *= 1.0 - dab * (1.0 - INSTANCE_CUSTOM.x);
	float away = -(MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).z;
	VERTEX *= clamp(away / grow_from, 1.0, grow_most);
	far = smoothstep(glow_from, glow_full, away);
}

void fragment() {
	vec3 paint = mix(COLOR.rgb, pollen, dab);
	// The picked colours are how she should look, so they are read as sRGB.
	paint = pow(paint, vec3(2.2));
	paint *= glow_tint;
	ALBEDO = paint;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	// Fur and wings let some of the low sun through.
	BACKLIGHT = paint * (0.35 + 0.4 * wing);
	EMISSION = paint * (0.12 + glow * far);
	ALPHA_HASH_SCALE = 1.0;
	ALPHA = mix(1.0, 0.72, wing);
}
