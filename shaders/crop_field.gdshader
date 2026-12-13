shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap;
global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform vec2 wind_travel;
instance uniform float barley_sway = 0.0;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
	// The cut strip holds the tied sheaves. Leave them and the stubble still.
	if (barley_sway > 0.0 && VERTEX.y > 0.27 && (VERTEX.z < 0.0 || VERTEX.x > -0.55)) {
		vec2 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
		float gust = 0.68 + 0.32 * sin(dot(at - wind_travel * 3.5, vec2(0.72, 0.52)));
		float tip = smoothstep(0.27, 1.12, VERTEX.y);
		VERTEX.xz += wind_direction * wind_strength * barley_sway * gust * tip;
	}
}

void fragment() {
	vec3 pigment = COLOR.rgb;
	float ground = 1.0 - smoothstep(0.07, 0.17, local_point.y);
	vec3 soil = texture(earth, local_point.xz * 0.56).rgb;
	vec3 tint = mix(vec3(1.0), clamp(soil * 5.2, vec3(0.53), vec3(1.45)), ground);
	ALBEDO = pigment * tint;
	ROUGHNESS = 0.94;
	SPECULAR = 0.12;
}
