// Cut, sun-bleached oak above a permanently water-darkened bucket band.
// The Studio wheel turns about its local X axis. Keep wear in that space.
shader_type spatial;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D finish_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;

varying vec3 timber;
varying float level;

void vertex() {
	timber = VERTEX;
	float radius = length(VERTEX.yz);
	// A few centimetres of uneven wear at the lip, fading out before the spokes.
	float edge = smoothstep(0.42, 0.5, radius);
	float curl = textureLod(wash, VERTEX.yz * 3.7, 0.0).r - 0.5;
	VERTEX.yz *= 1.0 + edge * 0.012 * curl;
	level = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 base = texture(paint, UV).rgb;
	vec3 finish = texture(finish_map, UV).rgb;
	vec2 wood = timber.yz + timber.x * vec2(0.87, -0.62);
	float radius = length(timber.yz);
	float patch = texture(wash, wood * 1.45).r;
	float grain = texture(wash, wood * 8.2).r;
	float fleck = texture(wash, wood * 26.0).r;
	float oak = smoothstep(0.01, 0.085, base.r - base.b);
	float rim = smoothstep(0.36, 0.47, radius + 0.07 * (patch - 0.5));
	float lips = smoothstep(0.484, 0.502, radius + 0.015 * (grain - 0.5));
	float soaked = 1.0 - smoothstep(-2.35, -1.35, level + grain * 0.4);
	float stain = smoothstep(0.47, 0.73, patch * 0.6 + grain * 0.4);
	float salt = smoothstep(0.57, 0.77, grain * 0.44 + fleck * 0.56);
	// A broken line of verdigris and mineral residue gathers in the inner seam.
	float seam = 1.0 - smoothstep(0.0, 0.016, abs(radius - 0.442 + (fleck - 0.5) * 0.01));
	float growth = smoothstep(0.53, 0.71, patch * 0.52 + fleck * 0.48);
	float pitting = smoothstep(0.55, 0.73, grain * 0.6 + fleck * 0.4) * rim;
	vec3 aged = mix(base, vec3(dot(base, vec3(0.36, 0.51, 0.13))), 0.20 * oak);
	aged *= mix(vec3(1.0), vec3(0.48, 0.58, 0.57), stain * (0.48 + rim * 0.52));
	aged += vec3(0.22, 0.155, 0.083) * salt * (lips + 0.34 * oak);
	aged = mix(aged, vec3(0.057, 0.082, 0.036), rim * stain * grain * 0.65);
	aged = mix(aged, vec3(0.075, 0.115, 0.041), growth * (0.42 * rim + 0.43 * seam));
	aged += vec3(0.13, 0.115, 0.075) * seam * salt;
	ALBEDO = aged * (1.0 - 0.37 * soaked);
	NORMAL_MAP = texture(relief, UV).rgb;
	METALLIC = finish.b * 0.62;
	ROUGHNESS = mix(clamp(finish.g + 0.08 + pitting * 0.25, 0.43, 0.92), 0.24, soaked);
}
