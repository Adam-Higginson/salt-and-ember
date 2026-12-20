shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D ink : source_color, filter_linear;
uniform sampler2D reverse_ink : source_color, filter_linear;
uniform float side = 1.0;
uniform float turn = 0.0;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(43.3, 91.7))) * 1672.5);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(grain(cell), grain(cell+vec2(1.,0.)), f.x),
		mix(grain(cell+vec2(0.,1.)), grain(cell+1.), f.x), f.y);
}

void vertex() {
	float u = side > 0.0 ? UV.x : 1.0 - UV.x;
	float rise = .095 * sin(u * PI) + .034 * smoothstep(.0, .17, u);
	float arc = turn * PI - sin(turn * PI) * (.53 * u + .12 * UV.y);
	VERTEX.x = side * 1.58 * u * cos(arc);
	VERTEX.z = rise + sin(arc) * 1.58 * u;
	VERTEX.y += .018 * sin(u * 5.0 + side) + .042 * sin(turn * PI) * u;
}

void fragment() {
	vec2 p = UV;
	float u = side > 0.0 ? p.x : 1.0 - p.x;
	vec3 face = texture(ink, p).rgb;
	if (!FRONT_FACING) {
		face = texture(reverse_ink, vec2(1.0-p.x,p.y)).rgb;
	}
	// Keep fine pencil marks distinct when a scan shrinks to reading size.
	face *= 0.78 + 0.22 * smoothstep(0.08, 0.60, face.r);
	float edge = min(min(p.x, 1.0-p.x), min(p.y, 1.0-p.y));
	float shade = 1.0 - .49 * exp(-u * 14.0) - .12 * u;
	shade += .08 * sin(5.5*u) + .055 * side * (p.x-.5);
	float mottling = noise(p*7.)*.07 + noise(p*33.)*.04 + noise(p*vec2(420.,590.))*.09;
	float wear = (1.0-smoothstep(.0,.066,edge)) * (.55 + noise(p*45.)*.45);
	face *= shade * (.91 + mottling) * (1.0-.25*sin(PI*turn));
	ALBEDO = face * (vec3(1.) - wear * vec3(.13,.24,.39));
}
