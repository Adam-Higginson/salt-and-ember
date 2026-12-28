// Sprays of oak leaves laid over a tree's canopy (#1154): deep blue-green where they are turned
// from the sun, gold where it catches them or shines through. Red in the picture is each leaf's
// own shade and green its lit half and veins.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D spray : filter_linear_mipmap, repeat_disable;
uniform vec4 shade_color : source_color = vec4(0.04, 0.13, 0.11, 1.0);
uniform vec4 leaf_color : source_color = vec4(0.15, 0.31, 0.11, 1.0);
uniform vec4 gold_color : source_color = vec4(0.6, 0.6, 0.1, 1.0);
// How much of the tree has turned gold in the light.
uniform float gold : hint_range(0.0, 1.0) = 0.6;
// How strongly the low sun shines through the gold ones.
uniform float shine : hint_range(0.0, 1.0) = 0.3;
// A sunlit opening in one crown. Other trees keep their normal autumn colours.
uniform vec3 light_gap;
uniform float light_through = 0.0;
global uniform float wind_strength;
global uniform vec2 wind_direction;

varying vec3 crown;
varying float own;
varying float caught;

void vertex() {
	own = fract(float(INSTANCE_ID) * 0.6180339);
	crown = normalize(INSTANCE_CUSTOM.xyz * 2.0 - 1.0);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 offset = (at - light_gap) * vec3(0.32, 0.38, 0.27);
	caught = light_through * max(0.0, 1.0 - dot(offset, offset));
	float sway = sin(TIME * (1.3 + own) + at.x * 0.7 + at.z * 0.5) * (0.25 + wind_strength * 0.5);
	VERTEX.xy += VERTEX.yx * vec2(-1.0, 1.0) * sway * 0.12;
	// A gust crosses the crown and the boughs ride it.
	float gust = sin(dot(at.xz, wind_direction) * 0.42 - TIME * 1.7) * 0.5 + 0.5;
	vec3 ride = vec3(wind_direction.x, 0.25 * sin(TIME * 2.1 + own * 6.0), wind_direction.y)
			* gust * wind_strength * 0.16;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * ride;
	// The whole canopy takes the light as one round shape, not as cards.
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * crown);
}

void fragment() {
	vec4 leaf = texture(spray, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	vec3 up_view = normalize((VIEW_MATRIX * vec4(crown, 0.0)).xyz);
	NORMAL = up_view;
	float top = smoothstep(-0.5, 0.9, crown.y);
	vec3 colour = mix(shade_color.rgb, leaf_color.rgb, clamp(top * 0.7 + leaf.r * 0.5, 0.0, 1.0));
	float turned = smoothstep(0.7, 0.95, leaf.r * 0.5 + own * 0.5 + top * 0.12 + gold * 0.16);
	colour = mix(colour, gold_color.rgb, turned * gold);
	ALBEDO = colour * (0.72 + leaf.g * 0.5);
	BACKLIGHT = mix(leaf_color.rgb, gold_color.rgb, 0.4 + 0.6 * turned) * 0.55 * (0.4 + leaf.g * 0.6);
	EMISSION = vec3(1.0, 0.5, 0.0) * turned * shine * shine * (0.1 + leaf.g * 0.5);
	// Only the leaf blades facing the opening pick up the bright rim.
	EMISSION += vec3(1.0, 0.41, 0.065) * caught * caught * (0.08 + leaf.g * 1.6) * (0.3 + own);
	ROUGHNESS = 1.0;
}
