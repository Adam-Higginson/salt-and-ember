shader_type spatial;
// The island's own chain: matte flaking rust with moss where the damp sits.
// The model's paint only says how light each patch is. A link's split glows
// once something below has pulled on it.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform vec3 pit : source_color = vec3(0.15, 0.115, 0.11);
uniform vec3 rust : source_color = vec3(0.37, 0.235, 0.17);
uniform vec3 flake : source_color = vec3(0.60, 0.37, 0.22);
uniform vec3 moss : source_color = vec3(0.29, 0.36, 0.13);
uniform vec3 salt : source_color = vec3(0.66, 0.60, 0.52);
uniform vec3 ember : source_color = vec3(1.0, 0.56, 0.2);
// 0 whole, 1 split and glowing. Only the link above the collar has one.
instance uniform float split : hint_range(0.0, 1.0) = 0.0;
// Different on every link, so no two wear the same paint.
instance uniform float seed = 0.0;

varying vec3 at;
varying vec3 facing;

float dab(vec2 p) {
	return texture(brush, p + seed * vec2(0.37, 0.61)).r;
}

// Paint pinned to the iron from three sides, so it never swims or stretches.
float wash(float scale) {
	vec3 w = pow(abs(facing), vec3(3.0));
	w /= w.x + w.y + w.z;
	return dab(at.zy * scale) * w.x + dab(at.xz * scale) * w.y + dab(at.xy * scale) * w.z;
}

void vertex() {
	vec3 metres = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz),
			length(MODEL_MATRIX[2].xyz));
	at = VERTEX * metres;
	facing = NORMAL;
}

void fragment() {
	float light = dot(texture(albedo_texture, UV).rgb, vec3(0.3, 0.59, 0.11));
	float broad = wash(0.03);
	float mid = wash(0.1);
	float fine = wash(0.34);
	float worn = smoothstep(0.02, 0.24, light) * 0.42 + broad * 0.52 + mid * 0.36 - 0.12;
	vec3 paint = mix(pit, rust, smoothstep(0.24, 0.66, worn));
	paint = mix(paint, flake, smoothstep(0.58, 0.86, worn + (fine - 0.5) * 0.18) * 0.6);
	paint *= 0.72 + 0.56 * mid;

	// Moss sits on what faces the sky and creeps down the damp side.
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float damp = smoothstep(0.1, 0.75, up + (broad - 0.5) * 1.6 + (fine - 0.5) * 0.7);
	paint = mix(paint, moss * (0.62 + 0.8 * fine), damp * 0.78);
	float crust = smoothstep(0.66, 0.76, mid + (fine - 0.5) * 0.45) * smoothstep(0.3, -0.5, up);
	paint = mix(paint, salt, crust * 0.22);

	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	ALBEDO = paint;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
	SPECULAR = 0.18;

	if (split > 0.001) {
		// One jagged line round the near bar, bright in the middle.
		float round_bar = at.x * 0.9 + 3.0;
		float jag = abs(fract(round_bar * 0.62) - 0.5) * 1.5
				+ abs(fract(round_bar * 1.9 + 0.3) - 0.5) * 0.34;
		float gap = abs(at.y + 3.0 - jag - at.x * 0.25);
		float side = smoothstep(0.25, 0.75, at.z);
		float line = (1.0 - smoothstep(0.01, 0.03 + 0.09 * fine * mid, gap)) * side;
		float halo = exp(-gap * 3.6) * side;
		float beat = 0.86 + 0.14 * sin(TIME * TAU / 1.6);
		ALBEDO = mix(ALBEDO, vec3(0.03, 0.01, 0.01), line * split);
		EMISSION = ember * split * beat * (line * 4.0 + halo * 0.4);
	}
}
