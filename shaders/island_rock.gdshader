// The home island's cliff pieces (the Meshy cliff kit, drawn through
// MultiMeshes by IslandPlants). The kit's texture is orange-brown; the painting's
// rock is muted purple-grey, so this keeps only how light each part of the
// texture is and maps it onto a ramp from the shaded rock to the lit rock,
// with a little of the original colour left in so it isn't flat.
shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 shade_rock : source_color = vec3(0.36, 0.32, 0.43);
uniform vec3 lit_rock : source_color = vec3(0.76, 0.69, 0.70);
// How much of the texture's own colour is kept.
uniform float keep = 0.12;

void fragment() {
	vec3 t = texture(albedo_texture, UV).rgb;
	float light = dot(t, vec3(0.3, 0.59, 0.11));
	vec3 ramp = mix(shade_rock, lit_rock, smoothstep(0.03, 0.42, light));
	ALBEDO = mix(ramp, ramp * (t / max(light, 0.05)), keep);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
