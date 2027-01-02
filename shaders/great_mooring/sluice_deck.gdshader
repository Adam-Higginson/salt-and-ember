shader_type spatial;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform float plank = 0.0;
uniform float crossing = 0.0;
uniform float spill = 1.0;
varying vec3 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Runoff pools in shallow hollows across the planks, breaking the reflections.
	float stain = texture(wash, point.xz * vec2(0.047, 0.18)).r;
	float ridge = texture(wash, point.xz * vec2(0.21, 1.34)).r;
	float wet = smoothstep(0.31, 0.68, stain * 0.64 + ridge * 0.36);
	vec3 grain = texture(paint, UV).rgb;
	// Recover the wet oak midtones under the boots without lifting the pier highlights.
	grain += plank * 0.19 * grain * (1.0 - grain);
	ALBEDO = grain * vec3(0.32, 0.41, 0.54) * (1.0 - 0.44 * wet);
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = 0.76;
	ROUGHNESS = mix(0.64, 0.22 + 0.12 * crossing, wet);
	SPECULAR = mix(0.26, 0.62 - 0.24 * crossing, wet);
	// The cool spill from the trough lights the wet wood between the lamps.
	float reach = 1.0 - smoothstep(-2.5, 4.0, point.z);
	EMISSION = vec3(0.018, 0.06, 0.077) * wet * reach * spill;
}
