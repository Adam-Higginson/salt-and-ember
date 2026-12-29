// The Starback asleep in the Dark Cut (#1143): her own skin, and gold specks the water doesn't redden
// or drown as you come up to her, so that far off they could be stars.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D embers : source_color, filter_linear_mipmap_anisotropic;
// How bright the specks are now. She breathes, and they swell and sink with it.
uniform float shine = 2.0;
// Too far to make out from the first of these: from the ravine, only the lantern shows.
uniform vec2 lost = vec2(21.0, 15.0);
uniform vec3 gold : source_color = vec3(1.0, 0.80, 0.42);

void fragment() {
	float far = length(VERTEX);
	float speck = smoothstep(0.35, 0.75, max(texture(embers, UV).r, texture(embers, UV).g));
	ALBEDO = texture(skin, UV).rgb;
	ROUGHNESS = 0.9;
	// By night the picture has too little light in it for a lantern to find her: this much is her own.
	vec3 hide = ALBEDO * 0.38;
	// What the water between will take, given back beforehand: most of it, so distance still tells.
	EMISSION = hide + gold * speck * shine * (1.0 - smoothstep(lost.y, lost.x, far)) * exp(vec3(0.15, 0.052, 0.045) * min(far, 26.0));
}
