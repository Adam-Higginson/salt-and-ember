// The great chains of the Grave and the home waters: wet, weathered iron
// that catches the low sun along its top edges. The Meshy link's painted
// texture is orange rust, which turns to red meat when the sun is behind
// the chain and its near face falls into shadow; this reads only how light
// each part of that texture is, and paints it dark blue-grey iron with a
// little rust left in the hollows.
//
// Like island_leaf.gdshader it lifts the shaded side (a small emission and
// the built-in RIM) and adds BACKLIGHT; the sunset glow is a Fresnel edge
// that is strongest on surfaces facing up, as the sun is low and the top
// edges of the links are what it touches.
shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 iron_dark : source_color = vec3(0.045, 0.05, 0.065);
uniform vec3 iron_light : source_color = vec3(0.2, 0.23, 0.3);
// The rust that stays, in the darker pits of the texture.
uniform vec3 rust : source_color = vec3(0.22, 0.10, 0.06);
uniform float rust_amount : hint_range(0.0, 1.0) = 0.1;
// The sunset on the top edges.
uniform vec3 sun_rim : source_color = vec3(1.0, 0.55, 0.22);
uniform float rim_strength : hint_range(0.0, 8.0) = 1.4;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;

void fragment() {
	vec3 t = texture(albedo_texture, UV).rgb;
	float light = dot(t, vec3(0.3, 0.59, 0.11));
	vec3 iron = mix(iron_dark, iron_light, smoothstep(0.1, 0.65, light));
	// Rust where the texture is its most orange and not its brightest.
	float orange = smoothstep(0.05, 0.35, t.r - t.b) * (1.0 - smoothstep(0.55, 0.9, light));
	vec3 colour = mix(iron, rust, orange * rust_amount);
	ALBEDO = colour;
	METALLIC = 0.3;
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
	RIM = 0.0;
	RIM_TINT = 0.6;
	BACKLIGHT = sun_rim * 0.04;
	// How much this face looks up, and how much it grazes the eye.
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float top = clamp(dot(NORMAL, up) * 0.5 + 0.5, 0.0, 1.0);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION = colour * 0.1 + sun_rim * rim_strength * edge * pow(top, 3.0);
}
