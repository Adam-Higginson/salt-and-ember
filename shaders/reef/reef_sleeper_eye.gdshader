// The Starback's eye in the Dark Cut (#1143): shut in a dark crease, and gold when it opens. A ball a
// little proud of the one modelled in her skin, which has no lid.
shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// 0 shut, 1 open.
uniform float open = 0.0;
uniform vec3 lid : source_color = vec3(0.10, 0.13, 0.24);
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.30);
varying vec3 ball;

void vertex() {
	ball = VERTEX;
}

void fragment() {
	// Along her, and up: the ball is one across before it is scaled.
	vec2 at = ball.zy;
	float far = length(VERTEX);
	vec3 given_back = exp(vec3(0.15, 0.052, 0.045) * min(far, 26.0));
	// The gap between the lids: a leaf shape, hanging a little low as a heavy lid does.
	float gap = 0.60 * open * sqrt(max(1.0 - at.x * at.x * 1.15, 0.0));
	float middle = -0.12 * (1.0 - open) - 0.04;
	float inside = smoothstep(0.0, 0.07, gap - abs(at.y - middle)) * step(0.01, open);
	float round_it = length(at * vec2(1.0, 1.1));
	float pupil = 1.0 - smoothstep(0.75, 1.12, length((at - vec2(0.0, -0.03)) / vec2(0.50, 0.36)));
	float ring = smoothstep(0.80, 0.60, round_it);
	// Amber, darkening to the rim, with only a breath of grain in it: a kind eye, not a hunter's.
	vec3 iris = gold * mix(0.10, 0.75, ring) * (0.94 + 0.06 * sin(atan(at.y, at.x) * 23.0 + round_it * 5.0));
	float wet = 1.0 - smoothstep(0.05, 0.12, distance(at, vec2(0.20, 0.24)));
	float crease = (1.0 - inside) * exp(-pow((at.y - middle) / 0.07, 2.0)) * (1.0 - open);
	vec3 skin = lid * (1.0 - 0.75 * crease);
	ALBEDO = mix(skin, iris * 0.4, inside);
	ROUGHNESS = 0.8;
	EMISSION = mix(skin * 0.38, (iris * (1.0 - pupil) * 2.2 + vec3(wet) * 0.9) * given_back, inside);
}
